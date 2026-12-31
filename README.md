# rsg-armouredvan

> **For FiveM for GTA V Enhanced only.** Not tested on a live server.

An armoured van job. Players drive valuables to their owners for **Gruppe Sechs** or **Bobcat Security**. Careful driving pays, and robbers may come for the van. Depots, parking bays, destinations and the ambush follow the game's own armoured van work.

1. Go to a depot (van icon on the map) and sign up. This makes armoured van driver your working job; switch between jobs with `/jobs`.
2. Choose **Start shift** at the door. A loaded van appears in the yard.
3. Drive to the stops in any order. The route goes to the nearest one.
4. Stop on the marker and wait 6 seconds while the van is unloaded. You are paid for every stop.
5. Drive back to the depot for the next load. The van is repaired and refuelled.
6. End the shift at the door, or anywhere with `/vanshift`.

| Company | Van | Load |
|---|---|---|
| Gruppe Sechs, city centre | Stockade | 3 stops in and around the city |
| Bobcat Security, port | Bobcat Stockade | 2 stops, longer drives into the county |

- **Damage:** every bump damages the load and lowers the pay, down to 40%. A load that arrives at least 90% intact earns a bonus.
- **Robbers:** about one load in three is ambushed by two armed men in a car. Fight them or outrun them. The next delivery then pays extra.
- **Players** can rob the van with a sticky bomb at the rear doors, just like the vans of rsg-securityvan. You lose the rest of the load, not your money.

## Install
1. Requires rsg-core 2.23.0 or newer (it adds the job and the Discord channel). Add `ensure rsg-armouredvan` to server.cfg after rsg-core.
2. Used when they run: rsg-target, rsg-fuel, rsg-economy 1.7.3, rsg-reputation 1.3.6, rsg-jobcentre 1.3.0, rsg-securityvan 1.1.0 (for robberies by players), rsg-police, rsg-anticheat.
3. No database tables and nothing to import.
4. The Bobcat van came with the Money Fronts update, so the server needs a game build that has it.

Settings: `shared/config.lua` (pay, damage, ambushes) and `shared/locations.lua` (companies, bays and destinations). Language: `setr rsg_locale "en"` (en, de, el, es, fr, ja, nl, pl, pt-br, ro).

See DOCS.md for details.

## Discord log
Uses the shared webhook system of rsg-core, channel `armouredvan`. Set `set rsg_webhook_armouredvan "https://discord.com/api/webhooks/..."` (or the default `set rsg_webhook`) in server.cfg. Nothing is sent until a webhook is set.
Logged: new drivers (`Config.LogHire`), the end of every shift with deliveries and earnings (`Config.LogShift`), vans robbed by players (`Config.LogRobbed`), the staff command and, off by default, every finished load (`Config.LogRuns`).

## Support
- https://buymeacoffee.com/rexshack
- https://rexshack.tebex.store

## License
Copyright (C) 2026 RexShack. Released under the [GNU General Public License v3.0](LICENSE) (GPLv3).
