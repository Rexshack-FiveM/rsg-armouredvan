-- Robbers who come for the van. The server says when; the driver's game makes them and runs what they do.
local A = Config.Ambush
local gang                     -- { car, peds, blips, till }
local group = select(2, AddRelationshipGroup('RSG_VAN_ROBBER'))
SetRelationshipBetweenGroups(1, group, group)

local function model(list)
    local hash = joaat(list[math.random(#list)])
    if not IsModelInCdimage(hash) then return end
    RequestModel(hash)
    local limit = GetGameTimer() + 8000
    while not HasModelLoaded(hash) and GetGameTimer() < limit do Wait(10) end
    return HasModelLoaded(hash) and hash or nil
end

local function drop(ent) if ent and ent ~= 0 and DoesEntityExist(ent) then DeleteEntity(ent) end end

-- They leave: drive off and are forgotten, so the game removes them when nobody looks. now: gone at once.
function Van.callOff(now)
    local g = gang
    gang = nil
    if not g then return end
    for _, b in ipairs(g.blips) do if DoesBlipExist(b) then RemoveBlip(b) end end
    if now then
        for _, p in ipairs(g.peds) do drop(p) end
        return drop(g.car)
    end
    for i, p in ipairs(g.peds) do
        if DoesEntityExist(p) then
            if not IsPedDeadOrDying(p, true) then
                ClearPedTasks(p)
                SetBlockingOfNonTemporaryEvents(p, true)
                if i == 1 and IsPedInVehicle(p, g.car, false) then TaskVehicleDriveWander(p, g.car, 22.0, 786468)
                elseif not IsPedInAnyVehicle(p, false) then TaskSmartFleePed(p, PlayerPedId(), 300.0, -1, false, false) end
                SetPedKeepTask(p, true)
            end
            SetPedAsNoLongerNeeded(p)
        end
    end
    if DoesEntityExist(g.car) then SetVehicleAsNoLongerNeeded(g.car) end
end

local function arm(ped)
    SetEntityAsMissionEntity(ped, true, true)
    SetPedRelationshipGroupHash(ped, group)
    SetPedDropsWeaponsWhenDead(ped, false)
    SetPedMoney(ped, 0)
    SetPedMaxHealth(ped, 200)
    SetEntityHealth(ped, A.health)
    GiveWeaponToPed(ped, joaat(A.weapon), 250, false, true)
    SetPedAccuracy(ped, A.accuracy)
    SetPedCombatAttributes(ped, 1, true)   -- uses the car
    SetPedCombatAttributes(ped, 2, true)   -- shoots from it
    SetPedCombatAttributes(ped, 3, true)   -- gets out when the van stands still
    SetPedCombatAttributes(ped, 5, true)   -- fights armed people
    SetPedCombatAttributes(ped, 46, true)  -- never gives up
    SetPedFleeAttributes(ped, 0, false)
end

local function make(van)
    local behind = GetOffsetFromEntityInWorldCoords(van, 0.0, -A.behind, 0.0)
    local found, at = GetClosestVehicleNode(behind.x, behind.y, behind.z, 1, 3.0, 0)
    local me = GetEntityCoords(van)
    if not found or #(at - me) < 50.0 then at = behind end -- never on top of the van
    local car, ped = model(A.cars), model(A.peds)
    if not car or not ped or not Van.state then return end
    local g = { peds = {}, blips = {}, till = GetGameTimer() + A.seconds * 1000 }
    RequestCollisionAtCoord(at.x, at.y, at.z)
    g.car = CreateVehicle(car, at.x, at.y, at.z + 0.5, GetHeadingFromVector_2d(me.x - at.x, me.y - at.y), true, true)
    SetModelAsNoLongerNeeded(car)
    if g.car == 0 then return SetModelAsNoLongerNeeded(ped) end
    SetEntityAsMissionEntity(g.car, true, true)
    SetVehicleOnGroundProperly(g.car)
    SetVehicleEngineOn(g.car, true, true, false)
    for i = 1, math.min(A.crew, GetVehicleModelNumberOfSeats(car)) do
        local p = CreatePedInsideVehicle(g.car, 26, ped, i - 2, true, true)
        if p ~= 0 then
            arm(p)
            g.peds[#g.peds + 1] = p
            TaskCombatPed(p, PlayerPedId(), 0, 16)
            local b = AddBlipForEntity(p)
            SetBlipSprite(b, 1)
            SetBlipColour(b, 47)
            SetBlipScale(b, 0.7)
            BeginTextCommandSetBlipName('STRING')
            AddTextComponentSubstringPlayerName(L('blip_robber'))
            EndTextCommandSetBlipName(b)
            g.blips[#g.blips + 1] = b
        end
    end
    SetModelAsNoLongerNeeded(ped)
    SetVehicleForwardSpeed(g.car, 15.0)
    gang = g
    return g
end

RegisterNetEvent('rsg-armouredvan:client:ambush', function()
    local van = Van.entity()
    if gang or not van then return end
    local g = make(van)
    if not g then return end
    while gang == g do
        Wait(1000)
        if gang ~= g then return end
        local alive, near = 0, false
        local me = GetEntityCoords(PlayerPedId())
        for i, p in ipairs(g.peds) do
            if DoesEntityExist(p) and not IsPedDeadOrDying(p, true) then
                alive = alive + 1
                near = near or #(GetEntityCoords(p) - me) < A.lose
                if not IsPedInCombat(p, 0) then TaskCombatPed(p, PlayerPedId(), 0, 16) end
            elseif g.blips[i] and DoesBlipExist(g.blips[i]) then RemoveBlip(g.blips[i]) end
        end
        if alive == 0 or not near or GetGameTimer() > g.till then
            Van.callOff()
            if Van.state then Van.notify('ambush_over', 'success') end
        end
    end
end)
