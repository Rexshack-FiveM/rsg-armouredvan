-- The armoured van job. The server owns all of it: it picks the load, watches where the van is and what state it is in, and pays.
-- The client only shows the route and the panel, and makes the robbers of an ambush.
local core = exports['rsg-core']
local shifts = {}              -- [src] = the shift
local busy, startedAt = {}, {} -- cleared on logout: Enhanced reuses server IDs

local function fail(err) return { ok = false, err = err } end
local function notify(src, key, kind, icon, ...) core:Notify(src, { description = L(key, ...), type = kind, icon = icon or 'car' }) end
local function flat(a, b) return #(vector2(a.x, a.y) - vector2(b.x, b.y)) end

local function pedOf(src)
    local ped = GetPlayerPed(src)
    if ped and ped ~= 0 then return ped end
end

-- The company whose door the player stands at, or nil.
local function atDoor(src)
    local ped = pedOf(src)
    if not ped or GetPlayerRoutingBucket(src) ~= 0 then return end
    local pos = GetEntityCoords(ped)
    for i, c in ipairs(Config.Companies) do
        if #(pos - c.door) <= Config.CounterDistance + 3.0 then return i end
    end
end

-- In police custody.
local function held(src)
    if GetResourceState('rsg-police') ~= 'started' then return false end
    local ok, yes = pcall(function() return exports['rsg-police']:IsCuffed(src) or exports['rsg-police']:IsJailed(src) end)
    return ok and yes == true
end

local function working(src)
    local job = core:GetJob(src)
    return type(job) == 'table' and job.name == Config.Job
end

-- True when the player sits at the wheel of their own van.
local function driving(src, s)
    local ped = pedOf(src)
    return ped ~= nil and DoesEntityExist(s.van) and GetPedInVehicleSeat(s.van, -1) == ped
end

local function send(src, s)
    TriggerClientEvent('rsg-armouredvan:client:shift', src, {
        stage = s.stage, load = s.load, van = s.net, company = s.company, goods = s.goods, stops = s.stops, left = s.left, count = #s.stops,
        intact = math.floor(s.intact), unload = s.unload and s.unload.n, earned = s.earned, done = s.done, total = s.total,
    })
end

-- Honest work: reputation through rsg-reputation when it runs. In its own thread, so the job never waits for it.
local function addReputation(src, points)
    Employment.Work(src, Config.Job, points) -- counts for the weekly job report of rsg-jobcentre
    local track = Config.Reputation and Config.Reputation.track
    if not track or (points or 0) <= 0 or GetResourceState('rsg-reputation') ~= 'started' then return end
    CreateThread(function()
        local ok, err = pcall(function() exports['rsg-reputation']:Add(src, track, points, 'job_armouredvan') end)
        if not ok then print(('^1[rsg-armouredvan] reputation failed: %s^0'):format(err)) end
    end)
end

---------------------------------------------------------------- robberies by players (rsg-securityvan)
local function guardVan(src, s, on)
    if not Config.Robbable or GetResourceState('rsg-securityvan') ~= 'started' then return end
    local ok, err = pcall(function()
        if on then exports['rsg-securityvan']:AddCrewVan(src, s.van) else exports['rsg-securityvan']:RemoveCrewVan(src) end
    end)
    if not ok then print(('^1[rsg-armouredvan] rsg-securityvan 1.1.0 or newer is needed for robberies: %s^0'):format(err)) end
end

---------------------------------------------------------------- a load
-- Length of the load in metres: always to the nearest stop that is left, then back to the depot.
local function measure(company, stops)
    local C = Config.Companies[company]
    local pos, open, total = C.door, {}, 0.0
    for i, stop in ipairs(stops) do open[i] = C.places[stop.id] end
    while #open > 0 do
        local best, gap
        for i, at in ipairs(open) do
            local d = flat(pos, at)
            if not gap or d < gap then best, gap = i, d end
        end
        pos, total = open[best], total + gap
        table.remove(open, best)
    end
    return total + flat(pos, C.door)
end

local function pickStops(company, last)
    local C, list, stops = Config.Companies[company], {}, {}
    for i in ipairs(C.places) do list[i] = { id = i, roll = math.random() + (last[i] and 1 or 0) } end -- places of the last load come last
    table.sort(list, function(a, b) return a.roll < b.roll end)
    for i = 1, math.min(C.stops, #list) do stops[i] = { id = list[i].id, done = false } end
    return stops
end

local function setFuel(van)
    if GetResourceState('rsg-fuel') == 'started' then exports['rsg-fuel']:SetFuel(van, Config.Fuel)
    else Entity(van).state:set('fuel', Config.Fuel, true) end
end

local function price(s) -- dollars for one stop of this load, before damage and the fare multiplier
    return Config.Pay.stop + Config.Pay.perKm * measure(s.company, s.stops) / 1000 / #s.stops
end

local function newLoad(src, s)
    local last = {}
    for _, stop in ipairs(s.stops or {}) do last[stop.id] = true end
    s.stops = pickStops(s.company, last)
    s.goods = Config.Goods[math.random(#Config.Goods)]
    s.load, s.left, s.earned, s.intact, s.body = s.load + 1, #s.stops, 0, 100, nil
    s.pay, s.unload, s.danger = price(s), nil, false
    s.stage, s.loadedAt = 'mount', os.time()
    s.ambush = math.random(100) <= Config.Ambush.chance and Config.Ambush.from + math.random() * (Config.Ambush.to - Config.Ambush.from) or nil
    setFuel(s.van)
    send(src, s)
    guardVan(src, s, true)
end

---------------------------------------------------------------- shifts
local function removeVan(van) if van and DoesEntityExist(van) then DeleteEntity(van) end end

-- now: the player is gone or the script stops, so nobody has to get out of the van first.
local function endShift(src, reason, now)
    local s = shifts[src]
    if not s then return false end
    shifts[src] = nil
    guardVan(src, s, false)
    TriggerClientEvent('rsg-armouredvan:client:shiftEnded', src) -- also at the character screen, where the player stays connected
    if now then
        removeVan(s.van)
    else
        notify(src, reason, reason == 'shift_ended' and 'success' or 'warn')
        if s.done > 0 then notify(src, 'shift_summary', 'info', 'money', s.done, s.total) end
        SetTimeout(6000, function() removeVan(s.van) end)
    end
    if Config.LogShift then
        core:Log('armouredvan', 'shift', { src = src, title = 'Armoured van shift ended', level = 'info', fields = {
            { name = 'Company', value = Config.Companies[s.company].name }, { name = 'Deliveries', value = tostring(s.done) }, { name = 'Earned', value = '$' .. s.total },
            { name = 'Minutes', value = tostring((os.time() - s.started) // 60) }, { name = 'End', value = reason } } })
    end
    return true
end

local function freeBay(company)
    local vehicles = GetAllVehicles()
    for _, bay in ipairs(Config.Companies[company].bays) do
        local clear = true
        for _, v in ipairs(vehicles) do
            if GetEntityRoutingBucket(v) == 0 and #(GetEntityCoords(v) - bay.xyz) < 4.0 then clear = false break end
        end
        if clear then return bay end
    end
end

Callback.register('hire', function(src)
    if not core:GetPlayerData(src) then return fail('err_generic') end
    if not Config.OpenHiring then return fail('err_closed') end
    if core:IsDead(src) or not atDoor(src) then return fail('err_counter') end
    if held(src) then return fail('err_cuffed') end
    if core:HasJob(src, Config.Job) then return fail('err_switch') end
    if Employment.Apply(src, Config.Job) then return { ok = true } end -- rsg-jobcentre decides who gets the job
    if core:JobLimitReached(src, Config.Job) then return fail('err_limit') end
    if not core:SetJob(src, Config.Job, Config.Grade) then return fail('err_generic') end
    if Config.LogHire then core:Log('armouredvan', 'hire', { src = src, title = 'Hired as an armoured van driver', level = 'info' }) end
    notify(src, 'hired', 'success', 'briefcase')
    return { ok = true }
end)

local function start(src)
    if shifts[src] then return fail('err_on_shift') end
    if not core:GetPlayerData(src) or core:IsDead(src) then return fail('err_generic') end
    if not working(src) then return fail(core:HasJob(src, Config.Job) and 'err_switch' or 'err_job') end
    if held(src) then return fail('err_cuffed') end
    local company = atDoor(src)
    if not company then return fail('err_counter') end
    if startedAt[src] and os.time() - startedAt[src] < Config.StartCooldown then return fail('err_shift_cooldown') end
    local bay = freeBay(company)
    if not bay then return fail('err_bays') end
    local C = Config.Companies[company]
    local van = CreateVehicleServerSetter(joaat(C.model), 'automobile', bay.x, bay.y, bay.z + 0.5, bay.w)
    local tries = 0
    while (not van or van == 0 or not DoesEntityExist(van)) and tries < 40 do Wait(50) tries = tries + 1 end
    if not van or van == 0 or not DoesEntityExist(van) then return fail('err_generic') end
    -- The player may have left or changed job while the van was being made.
    if not working(src) or atDoor(src) ~= company then removeVan(van) return fail('err_generic') end
    SetVehicleNumberPlateText(van, ('%s%04d'):format(C.plate:sub(1, 4), math.random(0, 9999)))
    SetVehicleDoorsLocked(van, 1)
    local now = os.time()
    startedAt[src] = now
    local s = { van = van, net = NetworkGetNetworkIdFromEntity(van), company = company, started = now, seen = now, load = 0, done = 0, total = 0 }
    shifts[src] = s
    newLoad(src, s)
    notify(src, 'shift_started', 'success')
    return { ok = true }
end

Callback.register('start', function(src)
    if busy[src] then return fail('err_generic') end
    busy[src] = true
    local ok, res = pcall(start, src)
    busy[src] = nil
    if not ok then print(('^1[rsg-armouredvan] start failed: %s^0'):format(res)) return fail('err_generic') end
    return res
end)

Callback.register('stop', function(src)
    if not endShift(src, 'shift_ended') then return fail('err_no_shift') end
    return { ok = true }
end)

---------------------------------------------------------------- a delivery
local function finish(src, s, key, kind)
    s.stage, s.loadedAt, s.unload = 'return', os.time(), nil
    guardVan(src, s, false) -- an empty van is not worth robbing
    notify(src, key, kind)
end

local function deliver(src, s, n, now)
    local stop = s.stops[n]
    local spot = Config.Companies[s.company].places[stop.id]
    s.unload = nil
    local dist, took = flat(s.lastPos, spot), now - s.lastAt
    if took + 1 < dist / Config.MaxSpeed then
        s.lastPos, s.lastAt = spot, now -- one report; from here on the clock is right again
        if GetResourceState('rsg-anticheat') == 'started' then
            exports['rsg-anticheat']:Flag(src, 'armouredvan_delivery', ('%dm in %ds'):format(math.floor(dist), took), 4)
        end
        return notify(src, 'err_generic', 'error')
    end
    local P, last = Config.Pay, s.left == 1
    local careful = last and s.intact >= P.careful
    local share = math.max(P.minimum, s.intact) / 100
    local pay = math.floor(Economy.Price('fare', s.pay * share + (s.danger and P.danger or 0)))
    local bonus = careful and math.floor(Economy.Price('fare', P.bonus)) or 0
    stop.done = true -- before paying, so one delivery can never be paid twice
    s.left, s.lastPos, s.lastAt, s.danger = s.left - 1, spot, now, false
    local sum = pay + bonus
    if sum > 0 and not core:AddMoney(src, Config.PayTo, sum, 'job:armouredvan') then
        sum = 0
        notify(src, 'err_generic', 'error')
    else
        notify(src, 'paid', 'success', 'money', pay, math.floor(s.intact))
        if bonus > 0 then notify(src, 'paid_bonus', 'success', 'money', bonus) end
        local rep = Config.Reputation
        addReputation(src, rep and rep.delivery + (careful and rep.careful or 0) or 1)
    end
    s.earned, s.done, s.total = s.earned + sum, s.done + 1, s.total + sum
    if last then
        finish(src, s, 'all_done', 'info')
        if Config.LogRuns then
            core:Log('armouredvan', 'load', { src = src, title = 'Armoured van load delivered', level = 'success', fields = {
                { name = 'Company', value = Config.Companies[s.company].name }, { name = 'Intact', value = math.floor(s.intact) .. '%' }, { name = 'Earned', value = '$' .. s.earned } } })
        end
    end
end

-- rsg-securityvan: somebody attacks the van of this driver, or has the doors open. Server only, so no client can say this.
AddEventHandler('rsg-securityvan:server:crewAttacked', function(src)
    if shifts[src] then notify(src, 'attacked', 'error', 'warn') end
end)
AddEventHandler('rsg-securityvan:server:crewRobbed', function(src)
    local s = shifts[src]
    if not s or s.stage == 'return' then return end
    finish(src, s, 'robbed', 'error')
    send(src, s)
    if Config.LogRobbed then
        core:Log('armouredvan', 'robbed', { src = src, title = 'Armoured van robbed', level = 'warn', fields = {
            { name = 'Company', value = Config.Companies[s.company].name }, { name = 'Deliveries lost', value = tostring(s.left) } } })
    end
end)
AddEventHandler('onResourceStart', function(res)
    if res ~= 'rsg-securityvan' then return end
    SetTimeout(2000, function() for src, s in pairs(shifts) do if s.stage ~= 'return' then guardVan(src, s, true) end end end)
end)

---------------------------------------------------------------- once a second
-- What the van lost on its body since the last look comes off the load. A repair on the way does not bring it back.
local function wear(src, s)
    local body = GetVehicleBodyHealth(s.van)
    if s.body and body < s.body then
        local before = math.floor(s.intact)
        s.intact = math.max(0, s.intact - (s.body - body) / 10 * Config.Fragile)
        if math.floor(s.intact) ~= before then send(src, s) end
    end
    s.body = body
end

local function startAmbush(src, s)
    s.ambush, s.danger = nil, true
    notify(src, 'ambush', 'error', 'warn')
    TriggerClientEvent('rsg-armouredvan:client:ambush', src, s.net)
end

local function tick(src, s, now)
    if not working(src) then return endShift(src, 'end_job') end
    if core:IsDead(src) then return endShift(src, 'end_dead') end
    if not DoesEntityExist(s.van) then return endShift(src, 'end_van') end
    local pos, ped = GetEntityCoords(s.van), pedOf(src)
    local onVan = driving(src, s)
    if onVan then s.driven = true end
    -- A driver who fights off robbers stays near the van, and that counts as being there.
    if onVan or s.driven and ped and #(GetEntityCoords(ped) - pos) < 60.0 then s.seen = now end
    -- Its health is only trusted once somebody's game has reported it, so not before the first drive.
    if s.driven and (GetVehicleEngineHealth(s.van) <= 0 or GetEntityHealth(s.van) <= 0) then return endShift(src, 'end_van') end
    if now - s.seen > Config.IdleSeconds then return endShift(src, 'end_idle') end
    if now - s.loadedAt > Config.RunTimeout then return endShift(src, 'end_timeout') end
    local C = Config.Companies[s.company]

    if s.stage == 'mount' then
        if onVan then
            s.stage, s.lastPos, s.lastAt, s.from = 'deliver', pos, now, pos
            send(src, s)
        end
    elseif s.stage == 'deliver' then
        wear(src, s)
        local n, gap
        for i, stop in ipairs(s.stops) do
            local d = not stop.done and flat(pos, C.places[stop.id])
            if d and (not gap or d < gap) then n, gap = i, d end
        end
        if s.ambush and s.left == #s.stops and gap > Config.Ambush.minLeft and flat(pos, s.from) > s.ambush * (gap + flat(pos, s.from)) then startAmbush(src, s) end
        if onVan and gap <= Config.StopRadius and math.abs(pos.z - C.places[s.stops[n].id].z) < 5.0 and GetEntitySpeed(s.van) < 0.5 then
            if not s.unload or s.unload.n ~= n then
                s.unload = { n = n, at = now }
                send(src, s)
            elseif now - s.unload.at >= Config.UnloadSeconds then
                deliver(src, s, n, now)
                send(src, s)
            end
        elseif s.unload then
            s.unload = nil
            send(src, s)
        end
    elseif s.stage == 'return' and onVan and GetEntitySpeed(s.van) < 1.0 and #(pos - C.door) <= Config.ReturnRadius then
        TriggerClientEvent('rsg-armouredvan:client:service', src, s.net)
        newLoad(src, s)
        notify(src, 'loaded', 'success')
    end
end

CreateThread(function()
    while true do
        Wait(1000)
        local now, list = os.time(), {}
        for src in pairs(shifts) do list[#list + 1] = src end -- a shift can end inside tick
        for _, src in ipairs(list) do
            if shifts[src] then
                local ok, err = pcall(tick, src, shifts[src], now)
                if not ok then print(('^1[rsg-armouredvan] %s^0'):format(err)) end
            end
        end
    end
end)

---------------------------------------------------------------- staff
if Config.TestCommand then
    RegisterCommand(Config.TestCommand, function(src, args)
        if src == 0 then return print('Use this command in game.') end
        if not IsPlayerAceAllowed(src, Config.Ace) then return notify(src, 'err_access', 'error') end
        local s = shifts[src]
        if not s then return notify(src, 'err_no_shift', 'error') end
        local places = Config.Companies[s.company].places
        local n = math.tointeger(tonumber(args[1]))
        if args[1] == 'ambush' and s.stage == 'deliver' then
            startAmbush(src, s)
        elseif n and places[n] then
            local was = s.stage
            s.stops, s.left, s.unload, s.ambush = { { id = n, done = false } }, 1, nil, nil
            s.pay, s.load, s.loadedAt = price(s), s.load + 1, os.time()
            s.lastPos, s.lastAt, s.from = GetEntityCoords(s.van), os.time(), GetEntityCoords(s.van)
            s.stage = driving(src, s) and 'deliver' or 'mount'
            if was == 'return' then s.intact, s.body, s.earned = 100, nil, 0 guardVan(src, s, true) end
            send(src, s)
        else
            return notify(src, 'usage', 'info', 'info', Config.TestCommand, #places)
        end
        core:Log('armouredvan', 'test', { src = src, title = 'Armoured van job tested by staff', level = 'admin', fields = { { name = 'Test', value = tostring(args[1]) } } })
    end, false)
end

AddEventHandler('rsg-core:server:jobChanged', function(src, job)
    if shifts[src] and (not job or job.name ~= Config.Job) then endShift(src, 'end_job') end
end)

local function gone(src)
    endShift(src, 'logout', true)
    busy[src], startedAt[src] = nil, nil
end
AddEventHandler('rsg-core:server:playerUnloaded', gone)
AddEventHandler('playerDropped', function() gone(source) end)
AddEventHandler('onResourceStop', function(res)
    if res ~= GetCurrentResourceName() then return end
    for src, s in pairs(shifts) do
        guardVan(src, s, false)
        removeVan(s.van)
    end
end)

exports('IsOnShift', function(src) return shifts[tonumber(src)] ~= nil end)
exports('GetDrivers', function()
    local out = {}
    for src in pairs(shifts) do out[#out + 1] = src end
    return out
end)
