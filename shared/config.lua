Config = {}

Config.Job = 'armouredvan' -- job name in rsg-core Config.Jobs
Config.Grade = 0           -- grade a new driver gets
Config.OpenHiring = true   -- anyone may sign up at a depot; false: only staff or a boss can give the job

Config.CounterDistance = 3.0 -- metres from the depot door to sign up and start or end a shift
Config.UseTarget = true      -- rsg-target at the door; without it a marker and the E key are used
Config.Command = 'vanshift'  -- starts a shift at a depot, ends it anywhere (false for none)
Config.TestCommand = 'vanrun' -- staff (Config.Ace), on a shift: /vanrun <1-10> makes that the only stop left, /vanrun ambush sends robbers (false for none)
Config.Ace = 'rsg.admin'

-- The companies themselves (vans, places, stops in a load) are in shared/locations.lua.
Config.Fuel = 100            -- the van is refuelled with every new load
Config.DamageScale = 0.3     -- how much damage the van takes, as the vans in rsg-securityvan. Keep both the same

Config.StopRadius = 6.0      -- stop the van this close to the marker
Config.UnloadSeconds = 6     -- it has to stand there this long
Config.ReturnRadius = 35.0   -- stop the van this close to the depot door for the next load

-- Pay in dollars. rsg-economy's fare multiplier is applied on top of all of it.
-- The whole load is measured (straight lines, to the nearest stop each time and back to the depot) and divided evenly over its stops.
Config.Pay = {
    stop = 12,               -- every delivery
    perKm = 15,              -- for every kilometre of the load
    bonus = 20,              -- the whole load delivered with at least `careful` percent intact
    careful = 90,
    minimum = 40,            -- badly damaged valuables still pay this percent
    danger = 40,             -- extra for a delivery after robbers came for the van
}
Config.PayTo = 'cash'        -- 'cash' or 'bank'
Config.Fragile = 2.0         -- percent of the load that is damaged for every percent of damage to the van's body

-- Robbers in a car who come for the van, at most once in a load.
Config.Ambush = {
    chance = 35,             -- percent of the loads (0: never)
    from = 0.2, to = 0.4,    -- after this part of the way to the first stop, as in the game
    minLeft = 500.0,         -- not with less than this many metres to go
    cars = { 'primo', 'emperor', 'asterope' },
    peds = { 'g_m_y_mexgoon_01', 'g_m_y_lost_01', 'g_m_y_ballaorig_01' },
    crew = 2,                -- people in the car (1 to 4)
    weapon = 'WEAPON_PISTOL',
    health = 150,            -- 100 is dead, 200 is a normal player at full health
    accuracy = 10,           -- percent
    behind = 110.0,          -- metres behind the van at which they appear
    seconds = 90,            -- they give up after this long,
    lose = 300.0,            -- or when the van is this far away
}

-- Players can rob the van with a sticky bomb at the rear doors, like the vans of rsg-securityvan (needs 1.1.0 of it). What the robber
-- gets, the police needed and the cooldowns are set there. The driver loses the load, not money. false: nobody can.
Config.Robbable = true

-- Reputation for honest work (needs rsg-reputation; its daily limits apply). false for none; 0 switches one part off.
Config.Reputation = {
    track = 'citizen',
    delivery = 1,            -- every delivery
    careful = 1,             -- extra for a whole load that earned the bonus
}

Config.RunTimeout = 2400     -- seconds for one load and the way back before the shift ends
Config.IdleSeconds = 300     -- away from the van this long: the shift ends
Config.StartCooldown = 60    -- seconds between the start of two shifts
Config.MaxSpeed = 60.0       -- m/s; a delivery faster than this allows is refused and reported to rsg-anticheat

Config.PanelPosition = 'right' -- the on-screen panel: 'right', 'left', 'top-left' or 'top'

-- Discord log (rsg-core webhook channel "armouredvan").
Config.LogHire = true
Config.LogShift = true   -- one entry when a shift ends: deliveries and earnings
Config.LogRuns = false   -- one entry for every finished load
Config.LogRobbed = true  -- a van that was robbed by players
