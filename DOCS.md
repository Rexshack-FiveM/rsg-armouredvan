# rsg-armouredvan documentation

> **For FiveM for GTA V Enhanced only.** Not tested on a live server.

## Overview
Armoured van deliveries for two companies. The server makes the van, picks the stops, watches the position and the damage, and pays. The client shows the route and the panel, and makes the robbers of an ambush.

## Requirements
rsg-core 2.23.0 or newer (job and Discord channel `armouredvan`). Optional: rsg-target (without it a marker and the E key are used), rsg-fuel, rsg-economy, rsg-reputation, rsg-jobcentre, rsg-securityvan 1.1.0, rsg-police, rsg-anticheat.

## A shift
| Stage | What happens |
|---|---|
| `mount` | The van is loaded and waits for its driver |
| `deliver` | The stops can be served in any order. The van has to stand within `StopRadius` for `UnloadSeconds` with the driver at the wheel |
| `return` | The van is empty. Stopping within `ReturnRadius` of the depot door loads it again, repairs it and fills the tank |

A shift ends when the driver ends it, changes job, is knocked out, loses the van, is away from it for `IdleSeconds` or needs longer than `RunTimeout` for a load. The van is removed 6 seconds later (at once on logout). Every delivery is paid when it is made, so nothing earned is lost.

## Damage
What the body of the van loses comes off the load, times `Fragile`: with 2.0, 5% body damage costs 10% of the load. Repairing the van on the way does not bring it back. The van takes damage at `DamageScale`, like the vans of rsg-securityvan, and its tyres do not burst.

## Pay
- The whole load is measured: straight lines, always to the nearest stop, and back to the depot. Every stop pays `Pay.stop` ($12) plus an equal part of `Pay.perKm` ($15) for that distance, times the percentage intact (never below `Pay.minimum`, 40%).
- The last stop adds `Pay.bonus` ($20) when the load is at least `Pay.careful` (90) percent intact.
- The first delivery after an ambush adds `Pay.danger` ($40).
- rsg-economy's fare multiplier is applied to all of it. Ledger reason: `job:armouredvan`.
- In a simulation of the server code this came to about $960 an hour for Gruppe Sechs and $840 for Bobcat Security at a steady 12.4 m/s in a straight line, before mistakes. A delivery pays about $60 or $120. The wage per payday is set in rsg-economy `Config.Payroll.Wages.armouredvan`.

## Ambush
`Config.Ambush.chance` percent of the loads are ambushed once, on the way to the first stop, after 20 to 40% of the way as in the game. Nothing happens with less than `minLeft` metres to go. A car with `crew` robbers appears `behind` metres behind the van. They give up after `seconds`, or when the van is `lose` metres away. They are marked on the map.

The robbers are made by the driver's game. A modified client could leave them out and still get the extra $40.

## Robberies by players
With rsg-securityvan 1.1.0, a loaded van can be robbed like the vans that drive around by themselves: a sticky bomb at the rear doors, the case behind the van, and then away. What the robber gets, the police needed and the cooldowns are set in rsg-securityvan.
- The van is not on anybody's map. The driver is warned when it is attacked, and the police are told.
- The driver loses the deliveries that are left, keeps the money already earned and can drive back for the next load.
- After a robbery that driver's vans cannot be robbed for 30 minutes (`Config.CrewVans.driverMinutes` there).
- Whoever works as an armoured van driver cannot take a case.
- Turn it off with `Config.Robbable = false`.

## Reputation
Needs rsg-reputation (optional). The points go to its Citizen track: 1 per delivery, 1 extra for a load that earned the bonus. Change them in `Config.Reputation`, or set it to `false` for none.

## Configuration
`shared/config.lua`:
| Option | Purpose |
|---|---|
| `Job`, `Grade`, `OpenHiring` | Job name in rsg-core, grade for new drivers, and whether anyone may sign up |
| `CounterDistance`, `UseTarget`, `Command` | The depot door, rsg-target and the shift command |
| `TestCommand`, `Ace` | Staff command and the permission for it |
| `Fuel`, `DamageScale`, `Fragile` | The van and how easily the load is damaged |
| `StopRadius`, `UnloadSeconds`, `ReturnRadius` | Unloading and loading |
| `Pay`, `PayTo` | Pay (see above) and the account it goes to |
| `Ambush` | Chance, place, cars, people and how hard they are |
| `Robbable` | Players can rob the van (needs rsg-securityvan 1.1.0) |
| `Reputation` | Reputation points (see above) |
| `RunTimeout`, `IdleSeconds`, `StartCooldown` | Timers in seconds |
| `MaxSpeed` | Fastest believable speed between two deliveries in m/s |
| `PanelPosition` | `right`, `left`, `top-left` or `top` |
| `LogHire`, `LogShift`, `LogRuns`, `LogRobbed` | Discord log switches |

`shared/locations.lua`: the two companies with their van, colours, map icon, door, parking bays, number of stops and destinations. Do not change it while somebody is on a shift.

## Commands
- `/vanshift`: starts a shift at a depot, ends it anywhere.
- `/vanrun <1-10>` (staff, `rsg.admin`, on a shift): makes that destination the only stop left. `/vanrun ambush`: sends the robbers now.

## Exports
Server: `IsOnShift(src)`, `GetDrivers()` (list of server ids). Client: `IsOnShift()`.

## Database
None. A shift is not kept after a restart.

## Security
- The server makes the van and reads its position, speed and damage itself. The client never says that something was delivered.
- A delivery that was reached faster than `MaxSpeed` is refused and reported to rsg-anticheat (`armouredvan_delivery`).
- Job, distance, being alive and police custody are checked on the server. A stop is marked as delivered before it is paid.

## Check in game
- The depot doors, the five bays of each depot and whether the van stands freely in them.
- The 10 destinations of each company: can the van stop within 6 metres of the marker? `/vanrun 1` to `/vanrun 10` go through them.
- The rear doors opening while the van is unloaded.
- The ambush (`/vanrun ambush`): where the car appears, how hard the two robbers are, and what they do when you drive on.
- Whether the damage feels fair.
- A robbery with a second player: sticky bomb at the rear doors, the case behind the van, the message to the driver.

## Discord log
Uses the shared webhook system of rsg-core, channel `armouredvan`. Set `set rsg_webhook_armouredvan "https://discord.com/api/webhooks/..."` (or the default `set rsg_webhook`) in server.cfg. Nothing is sent until a webhook is set.
Events: `hire`, `shift`, `load`, `robbed`, `test`. Use `/webhooktest armouredvan` to check it.

## Support
- https://buymeacoffee.com/rexshack
- https://rexshack.tebex.store
