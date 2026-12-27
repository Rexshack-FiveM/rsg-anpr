# rsg-anpr documentation

> **For FiveM for GTA V Enhanced only.**

## Overview
The server reads every plate itself. In a patrol car the officer's game only says which vehicles are in front of and behind it. The cameras along the roads work on the server alone.

## The reader
- For the driver and the front passenger of a vehicle in `Config.Vehicles`, on duty. A new patrol car has to be added there.
- It looks up to `Reader.range` metres ahead and back, a little wider further away, and not through walls. The closest vehicle on each side is shown; one that is a hit goes first and stays on the display for `Reader.hold` seconds.
- Parked cars are read too. Traffic has no registered owner and shows "No entries".
- A plate is checked again after `Reader.remember` seconds, so a new entry on the list can take that long to show.
- Only the people in the patrol car see its hits.

## The cameras
- Every `Camera.every` ms the server looks at vehicles driven by players. Computer-controlled traffic, boats, aircraft and bicycles are not read, and neither are officers on duty.
- Each pass is saved for `Camera.keepHours` hours with the plate, model, place and direction. The driver is not saved. Searching needs at least `Camera.searchLength` characters; without a plate the page only shows hits.
- The point of a camera is in `Config.Cameras`. Every game puts the pole at the side of the nearest road by itself. It has no collision and cannot be broken.
- Officers on duty see the cameras on the map (`Config.CameraBlip`).

## Commands
| Command | Who | What |
|---|---|---|
| `/anpr` | Officers on duty | The page |
| `/anprtoggle` (K), `/anprlock` (I) | In a patrol car | Reader on or off, hold the display |
| `/anpradmin add [name]` | `rsg.admin` | A new camera where you stand. Stand on the road |
| `/anpradmin delete` | `rsg.admin` | Removes the nearest camera that was added this way. The others are in the config |
| `/anpradmin test` | `rsg.admin` | The next camera you drive past within 10 minutes reports you, also when you are on duty |

## Exports
Server:
- `Flag(plate, kind, note, minutes)`: puts a plate on the list for a time (20 minutes when left out). `kind` is one of `Config.Kinds`. Gone after a restart.
- `Unflag(plate)`: takes off what `Flag` put there. Entries of officers stay.
- `Check(plate)`: `{ kind, note }` or nil.

Client: `Open()` opens the page.

## Configuration
| Option | Purpose |
|---|---|
| `Job`, `Command`, `StaffCommand`, `Ace` | Who uses it, and the commands |
| `Keys`, `Reader`, `Vehicles` | The reader in patrol cars |
| `ListGrade`, `ListDays`, `ListMax`, `NoteLength`, `Kinds`, `WantedOwners` | The watch list. A new kind needs a text `kind_<id>` in every locale |
| `Camera`, `Cameras`, `Pole`, `CameraBlip`, `HitBlip`, `IgnoreModels` | The cameras along the roads |
| `Log...` | Discord log switches |

## Database
`rsg_anpr_plates`: the watch list. `rsg_anpr_passes`: cars that went past a camera. `rsg_anpr_cameras`: cameras added by staff.

## Security
- Every request checks the job, duty and rank on the server. A scan also checks the patrol car, the seat, the distance and the routing bucket, and is limited in speed.
- Text from players is cut to length and only shown as text.

## Discord log
Channel `anpr` (`set rsg_webhook_anpr`). Check it with `/webhooktest anpr`.
| Event | Switch | Default |
|---|---|---|
| `list_add`, `list_remove` | `LogList` | on |
| `hit` | `LogHits` | on |
| `admin` | `LogAdmin` | on |

## Check in game
None of this has been seen in the game yet.
- The place and direction of the poles, and whether each camera reads every lane of its road. Fort Zancudo and Pacific Bluffs are estimates.
- The width and range of the reader, and that the display does not cover other parts of the screen (`Reader.position`).
- The warning sound and the keys K and I.

## 1.0.1: clean-up
Unused code is gone. Nothing works differently.

## 1.0.3: custom number plates
A car on the watch list that gets another number plate (rsg-dealership 1.15.0, rsg-mechanic 1.3.0) stays on it under the new plate, with the old one in the note. Cars that went past a camera before keep the plate that was seen.

## Support
- https://buymeacoffee.com/rexshack
- https://rexshack.tebex.store
