-- The armoured van job: the depots, the route, the van and the panel. The server decides everything.
Van = { state = nil } -- state: the shift as the server sees it
local player = GetResourceState('rsg-core') == 'started' and exports['rsg-core']:GetPlayerData() or nil
local run = 0         -- goes up whenever the stage or the load changes; old threads see it and stop
local blips, zones, panelOn = {}, {}, false

AddEventHandler('rsg-core:client:dataChanged', function(data) player = data end)

function Van.notify(key, kind) exports['rsg-core']:Notify({ description = L(key), type = kind, icon = 'car' }) end

local function help(key)
    BeginTextCommandDisplayHelp('STRING')
    AddTextComponentSubstringPlayerName(L(key))
    EndTextCommandDisplayHelp(0, false, true, -1)
end

local function hired() return player ~= nil and type(player.jobs) == 'table' and player.jobs[Config.Job] ~= nil end
local function working() return player ~= nil and player.job ~= nil and player.job.name == Config.Job end
local function flat(a, b) return #(vector2(a.x, a.y) - vector2(b.x, b.y)) end
local function company() return Config.Companies[Van.state.company] end

local function call(name)
    local res = Callback.await(name)
    if not res or not res.ok then Van.notify(res and res.err or 'err_generic', 'error') return false end
    return true
end

---------------------------------------------------------------- the van
function Van.entity()
    if Van.state and NetworkDoesNetworkIdExist(Van.state.van) then
        local veh = NetworkGetEntityFromNetworkId(Van.state.van)
        if veh ~= 0 and DoesEntityExist(veh) then return veh end
    end
end
local function atWheel(veh) return veh ~= nil and GetPedInVehicleSeat(veh, -1) == PlayerPedId() end

-- Number and distance of the nearest stop that is left.
local function nearestStop(pos)
    local best, gap
    for n, stop in ipairs(Van.state.stops) do
        local d = not stop.done and flat(pos, company().places[stop.id])
        if d and (not gap or d < gap) then best, gap = n, d end
    end
    return best, gap
end

---------------------------------------------------------------- panel
local function panel()
    local s = Van.state
    if not s or IsPauseMenuActive() then
        if panelOn then SendNUIMessage({ action = 'hide' }) panelOn = false end
        return
    end
    panelOn = true
    local d = { action = 'panel', position = Config.PanelPosition, title = company().name, status = L(s.unload and 'stage_unload' or 'stage_' .. s.stage), rows = {},
        foot = { { L('panel_done'), tostring(s.done) }, { L('panel_total'), '$' .. s.total } } }
    if s.stage ~= 'return' then
        d.bar = { label = L('panel_intact'), value = s.intact .. '%', share = s.intact / 100, low = s.intact < Config.Pay.careful }
        d.rows[1] = { L('panel_goods'), L('goods_' .. s.goods) }
        d.rows[2] = { L('panel_delivered'), ('%d / %d'):format(s.count - s.left, s.count) }
        local n = s.stage == 'deliver' and nearestStop(GetEntityCoords(PlayerPedId()))
        if n then
            local at = company().places[s.stops[n].id]
            d.rows[3] = { L('panel_next'), GetLabelText(GetNameOfZone(at.x, at.y, at.z)) }
        end
    end
    SendNUIMessage(d)
end

CreateThread(function() -- the next stop changes while driving, and the pause menu hides the panel
    while true do
        Wait(1000)
        if Van.state then panel() end
    end
end)

---------------------------------------------------------------- map
local function clearBlips()
    for _, b in ipairs(blips) do if DoesBlipExist(b) then RemoveBlip(b) end end
    blips = {}
end

local function addBlip(pos, key, routed)
    local b = AddBlipForCoord(pos.x, pos.y, pos.z)
    SetBlipSprite(b, 1)
    SetBlipColour(b, 5)
    SetBlipScale(b, 0.9)
    BeginTextCommandSetBlipName('STRING')
    AddTextComponentSubstringPlayerName(L(key))
    EndTextCommandSetBlipName(b)
    if routed then
        SetBlipRoute(b, true)
        SetBlipRouteColour(b, 5)
    end
    blips[#blips + 1] = b
end

-- Every stop that is left gets a blip, the nearest one the route. With an empty van: the depot.
local function drawRoute()
    clearBlips()
    local s = Van.state
    if not s then return end
    if s.stage == 'return' then return addBlip(company().door, 'blip_reload', true) end
    local near = nearestStop(GetEntityCoords(PlayerPedId()))
    for n, stop in ipairs(s.stops) do
        if not stop.done then addBlip(company().places[stop.id], 'blip_stop', n == near) end
    end
end

---------------------------------------------------------------- on the road
local function marker(at, size)
    DrawMarker(1, at.x, at.y, at.z - 0.4, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, size, size, 1.2, 245, 158, 11, 130, false, false, 2, false, nil, nil, false)
end

local function doors(veh, open)
    if not veh or not NetworkHasControlOfEntity(veh) then return end
    for door = 2, 3 do -- the two at the back
        if not IsVehicleDoorDamaged(veh, door) then
            if open then SetVehicleDoorOpen(veh, door, false, false) else SetVehicleDoorShut(veh, door, false) end
        end
    end
end

local function roadLoop(id)
    while run == id and Van.state do
        local wait, veh, s = 500, Van.entity(), Van.state
        if atWheel(veh) then
            local pos = GetEntityCoords(veh)
            if s.stage == 'deliver' then
                local n, gap = nearestStop(pos)
                if n and gap < 80.0 then
                    wait = 0
                    marker(company().places[s.stops[n].id], 5.0)
                    if s.unload then help('help_unload') elseif gap < Config.StopRadius then help('help_stop') end
                end
            elseif s.stage == 'return' then
                local gap = flat(pos, company().door)
                if gap < 90.0 then
                    wait = 0
                    marker(company().bays[1], 5.0)
                    if gap < Config.ReturnRadius and GetEntitySpeed(veh) >= 1.0 then help('help_reload') end
                end
            end
        end
        Wait(wait)
    end
end

---------------------------------------------------------------- server messages
RegisterNetEvent('rsg-armouredvan:client:shift', function(new)
    local old = Van.state
    Van.state = new
    panel()
    if old and old.unload ~= new.unload then
        doors(Van.entity(), new.unload ~= nil)
        if new.unload then PlaySoundFrontend(-1, 'SELECT', 'HUD_FRONTEND_DEFAULT_SOUNDSET', true) end
    end
    if old and old.stage == new.stage and old.load == new.load then
        if old.left ~= new.left then drawRoute() end
        return
    end
    run = run + 1
    local id = run
    drawRoute()
    if new.stage == 'deliver' then Van.notify('go_deliver', 'info') end
    if new.stage ~= 'mount' then CreateThread(function() roadLoop(id) end) end
end)

RegisterNetEvent('rsg-armouredvan:client:shiftEnded', function()
    local veh, ped = Van.entity(), PlayerPedId()
    run, Van.state = run + 1, nil
    clearBlips()
    panel()
    Van.callOff()
    if veh and IsPedInVehicle(ped, veh, false) then TaskLeaveVehicle(ped, veh, 0) end
end)

-- Back at the depot: the van is repaired with the new load.
RegisterNetEvent('rsg-armouredvan:client:service', function(net)
    local veh = NetworkDoesNetworkIdExist(net) and NetworkGetEntityFromNetworkId(net) or 0
    if veh == 0 or not NetworkHasControlOfEntity(veh) then return end
    SetVehicleFixed(veh)
    SetVehicleDirtLevel(veh, 0.0)
end)

---------------------------------------------------------------- engine and looks
-- The van is made by the server and the game does not always start its engine by itself, so it is started here: when the driver
-- sits down, and when they accelerate with the engine off. An empty or wrecked van stays off.
local function startEngine(veh)
    local fuel = tonumber(Entity(veh).state.fuel)
    if (fuel and fuel <= 0) or GetVehicleEngineHealth(veh) <= 0 then return end
    SetVehicleNeedsToBeHotwired(veh, false)
    SetVehicleUndriveable(veh, false)
    SetVehicleEngineOn(veh, true, false, false)
end

local dressed
local function dress(veh)
    if dressed == veh then return end
    dressed = veh
    SetVehicleTyresCanBurst(veh, false)
    SetVehicleStrong(veh, true)
    SetVehicleDamageScale(veh, Config.DamageScale)
    local c = company().colour
    if c then
        SetVehicleColours(veh, c[1], c[2])
        SetVehicleExtraColours(veh, c[3], c[4])
    end
end

CreateThread(function()
    local tries = 0
    while true do
        local wait, veh = 500, Van.entity()
        if atWheel(veh) then
            wait = 200
            dress(veh)
            if GetIsVehicleEngineRunning(veh) then
                tries = 15 -- started; from now on the driver may switch it off
            elseif tries < 15 or IsControlPressed(0, 71) then -- 71: accelerate
                tries = tries + 1
                startEngine(veh)
            end
        else
            tries = 0
            if not veh then dressed = nil end
        end
        Wait(wait)
    end
end)

---------------------------------------------------------------- depots
local function hire() call('hire') end
local function startShift() call('start') end
local function endShift() call('stop') end

local function action() -- what the E key does at the door
    if Van.state then endShift() elseif hired() then startShift() else hire() end
end

local function useTarget() return Config.UseTarget and GetResourceState('rsg-target') == 'started' end

local function removeZones()
    if GetResourceState('rsg-target') == 'started' then
        for _, z in ipairs(zones) do exports['rsg-target']:removeZone(z) end
    end
    zones = {}
end

local function registerTarget()
    if not useTarget() then return end
    removeZones()
    local dist = Config.CounterDistance
    for _, c in ipairs(Config.Companies) do
        zones[#zones + 1] = exports['rsg-target']:addSphereZone({ coords = c.door, radius = 1.5, name = 'rsg-armouredvan:' .. c.id, options = {
            { name = 'armouredvan_hire', label = L('target_hire'), icon = 'fa-solid fa-briefcase', distance = dist, canInteract = function() return Config.OpenHiring and not hired() end, onSelect = hire },
            { name = 'armouredvan_start', label = L('target_start'), icon = 'fa-solid fa-box-open', distance = dist, canInteract = function() return hired() and not Van.state end, onSelect = startShift },
            { name = 'armouredvan_stop', label = L('target_stop'), icon = 'fa-solid fa-flag-checkered', distance = dist, canInteract = function() return Van.state ~= nil end, onSelect = endShift },
        } })
    end
end
AddEventHandler('onClientResourceStart', function(res) if res == 'rsg-target' then zones = {} registerTarget() end end)

CreateThread(function()
    for _, c in ipairs(Config.Companies) do
        if c.blip then
            local b = AddBlipForCoord(c.door.x, c.door.y, c.door.z)
            SetBlipSprite(b, c.blip.sprite)
            SetBlipColour(b, c.blip.colour)
            SetBlipScale(b, c.blip.scale)
            SetBlipAsShortRange(b, true)
            BeginTextCommandSetBlipName('STRING')
            AddTextComponentSubstringPlayerName(c.name)
            EndTextCommandSetBlipName(b)
        end
    end
    local tries = 0
    while Config.UseTarget and GetResourceState('rsg-target') ~= 'started' and tries < 100 do Wait(100) tries = tries + 1 end
    if #zones == 0 then registerTarget() end
    while true do
        local wait, ped = 1000, PlayerPedId()
        if not useTarget() then
            local pos = GetEntityCoords(ped)
            for _, c in ipairs(Config.Companies) do
                local d, gap = c.door, #(pos - c.door)
                if gap < 20.0 then
                    wait = 0
                    DrawMarker(1, d.x, d.y, d.z - 1.2, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 1.2, 1.2, 0.6, 245, 158, 11, 140, false, false, 2, false, nil, nil, false)
                    if gap < Config.CounterDistance and not IsPedInAnyVehicle(ped, false) then
                        help(Van.state and 'prompt_stop' or working() and 'prompt_start' or hired() and 'err_switch' or 'prompt_hire')
                        if IsControlJustPressed(0, 38) then action() end
                    end
                end
            end
        end
        Wait(wait)
    end
end)

if Config.Command then
    RegisterCommand(Config.Command, function() if Van.state then endShift() else startShift() end end, false)
end

exports('IsOnShift', function() return Van.state ~= nil end)

AddEventHandler('onResourceStop', function(res)
    if res ~= GetCurrentResourceName() then return end
    Van.callOff(true)
    clearBlips()
    removeZones()
end)
