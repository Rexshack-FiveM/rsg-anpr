# rsg-anpr

> **For FiveM for GTA V Enhanced only.** Not tested on a live server.

Number plate recognition for the police: a plate reader in patrol cars, cameras along the main roads and a watch list that both of them check.

## For officers
1. Go on duty and sit in the front of a patrol car. The display shows the plate, the car and the registered owner of the vehicle in front of you and behind you.
2. A plate on the watch list turns orange with a "!" and beeps.
3. **K** switches the reader on and off. **I** holds what it shows, and lets go again. You can change both keys in the game's key settings.
4. The page opens with `/anpr`, or with **ANPR** in the police tablet (F6).
   - **Watch list**: put a plate on it (stolen, wanted, armed and dangerous, stop and check) with a note. The plates you read last are there to pick from.
   - **Cameras**: type a plate to see which cameras it went past in the last 24 hours, and put a route to that place on your map.
5. When a plate on the list passes one of the 18 cameras along the roads, every officer on duty gets the plate, the car, the place and the direction, and a mark on the map for a minute.

## What counts as a hit
- Plates that officers put on the list. They stay for 7 days.
- Cars whose owner is on the wanted list of rsg-police.
- Cars that rsg-cartheft (1.0.1) or rsg-getaway (1.0.2) reported to the police.

## Install
1. Requires oxmysql and rsg-core. rsg-core 2.23.3 adds the Discord channel. Add `ensure rsg-anpr` to server.cfg after rsg-police.
2. The three tables are created on the first start. To do it yourself, import `sql/rsg-anpr.sql` and set `Config.AutoDatabase = false`.
3. Used when they run: rsg-police 1.7.0 (duty, tablet page, wanted list) and rsg-dealership (owners).

Settings: `shared/config.lua`. Language: `setr rsg_locale "en"` (en, de, el, es, fr, ja, nl, pl, pt-br, ro).

See DOCS.md for details.

## Discord log
Uses the shared webhook system of rsg-core, channel `anpr`. Set `set rsg_webhook_anpr "https://discord.com/api/webhooks/..."` (or the default `set rsg_webhook`) in server.cfg. Nothing is sent until a webhook is set.
Logged: changes to the watch list (`Config.LogList`), hits at the cameras (`Config.LogHits`) and cameras added or removed by staff (`Config.LogAdmin`).

## 1.0.1: clean-up
Unused code is gone. Nothing works differently.

## 1.0.3: custom number plates
A car on the watch list that gets another number plate (rsg-dealership 1.15.0, rsg-mechanic 1.3.0) stays on it under the new plate, with the old one in the note. Cars that went past a camera before keep the plate that was seen.

## Support
- https://buymeacoffee.com/rexshack
- https://rexshack.tebex.store

## License
Copyright (C) 2026 RexShack. Released under the [GNU General Public License v3.0](LICENSE) (GPLv3).
