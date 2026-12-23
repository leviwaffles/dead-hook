# Dead Hook

A rainy night in New York, sometime in the 1990s. You drive a tow truck on the night shift, your brother owes thirty-six thousand dollars, and the man he owes it to wants a red coupe. That's the first of ten nights.

A native Windows game made with Godot 4.8 (Vulkan). No browser needed.

## Install

Run `DeadHook-Setup-1.7.0.exe` and follow the steps. It adds Dead Hook to the Start menu, with an optional desktop shortcut, and doesn't need administrator rights. Uninstall it from Windows Settings, under Apps. Your game settings stay in `%APPDATA%\DeadHook`.

## Two ways to play

- **Story**: ten nights of repossessions, thefts, tailing, collecting and one very bad idea, until the debt is paid. Progress saves at the end of each night, and you can replay any night you've reached.
- **Free Roam**: the whole city with nobody calling. Drive any car into the alley by Delancey Auto Glass to sell it, or tow one back to the yard for cash: let it down and the yard pays, then parks it with the others along the wall. For $400, the payphone calls off the police.

What the money is for: the garage in the tow yard. Drive up and its door opens. Inside are sixteen numbered spaces: whatever you park in one is yours and stands there next time you play. The bench sells upgrades for the tow truck (engine, winch, armor, ram bar, and a snatch hook that grabs any car close by, parked, slow, or moving at your pace). Cars you drive in and park in the tow yard stay there too, up to fourteen of them. Upgrades count in the story as well, and everything is saved.

Other things to do in Free Roam:

- Set a waypoint on the map and follow the arrows on the street.
- Open trunks, hatches, van doors, rear doors and dumpsters. Anyone who is out cold fits in there, and in truck beds, where they pile up as high as the bed allows. Box trucks fill up to the roof (56 people, the big cargo truck 96, or hundreds of things).
- Put people on the seats: two in front on the passenger side, and a pile in the back row. Open up again later and they are still there.
- Pick up trash bags, trash cans, boxes, crates and tires. Load them, or throw them at people and cars. Whoever is out cold can be thrown too, into a truck bed or an open trunk as well.
- At the fight ring you can fight, bet on others, get patched up, drink, ask around, or take on a man with a crowbar.
- City buses stop on every block, and cargo trucks do their rounds.

## Police, Costa and the street

- One badge brings marked cars, two add unmarked cars and roadblocks, and three add a heavy truck that comes head-on.
- To hide, stop in an alley or yard and turn the headlights off, switch to another car while nobody is looking, or take the plates off a parked car (hold F behind it) and fit them to yours.
- The city remembers the tow truck. The more you do in it, the more people get out of the way or call the police, and now and then somebody shouts. Other plates or new paint help, and it fades with time.
- After night 6, Costa sends two men with crowbars after you.
- In Free Roam, look for the white marker: a mugging, a car that won't start, street racers going by, or a stranger who needs a ride.

The weather changes with the night: rain, thunderstorms, drizzle, fog, wet streets after the rain, or a dry overcast sky. In Free Roam it also changes while you play.

## Run from this folder

```powershell
.\Play.cmd
```

The first run builds `build\DeadHook.exe` if it isn't there. That file is the whole game, and it can be copied anywhere and run on its own.

## Controls

| Action | Keyboard and mouse | Gamepad |
| --- | --- | --- |
| Move / steer | WASD or arrows | Left stick |
| Look | Mouse | Right stick |
| Sprint | Shift | Left stick click |
| Punch; keep clicking for a run of punches, elbows, knees and kicks | Left mouse | RT |
| Open or shut a car door or trunk: point at its handle, which lights up, and click | Left mouse | RT |
| Heavy hit, breaks a guard | Hold left mouse, then let go | Hold RT, then let go |
| Block, or counter just before a blow lands | Right mouse | LT |
| Crowbar out or away (you always have it; also opens cars faster) | X | D-pad down |
| Shove | F | X |
| Use, get in or out (at any speed), break in (hold) | E | Y |
| Pick up someone who is out cold, or trash; load it, or put it down | E | Y |
| Open a trunk, rear door or dumpster; take out who or what is inside | E | Y |
| Close it again; hold behind a car to take its plates | F | X |
| Throw the trash or the person you carry | Left mouse | RT |
| Free Roam: take a job, pay, sell a car | F | X |
| Accelerate / brake and reverse | W / S | RT / LT |
| Hard brake (add A or D to drift) | Space | A |
| Tow truck: hook a car, or drop it (even on the move; with the snatch hook, also grab a moving one) | F | X |
| City map | M | D-pad up |
| Headlights on or off | L | D-pad left |
| Horn | H | B |
| Camera on foot: first person, behind, over the shoulder with a crosshair | 1 to 3, or C for the next | View |
| Camera in a car: chase, far chase, driver, hood, bumper, wheel | 1 to 6, or C for the next | View |
| Radio | R | D-pad right |
| Look back | Q | Right stick click |
| Pause | Esc | Start |

Graphics presets (Low, Medium, High), full screen, vsync and volume are in Settings.

## Working on it

The engine lives in `.engine/` and is not in git: put `Godot_v4.8-stable_win64.exe` and its `_console.exe` there, and the Windows release template at `.engine/tpl/windows_release_x86_64.exe`. Both come from the official Godot 4.8 downloads.

Run these in Git Bash. They all run off-screen.

- `tools/check.sh` checks every script for errors
- `tools/play.sh opening brawl chase` runs scripted playtests side by side
- `tools/shots.sh 2` renders the 8 fixed viewpoints on High
- `tools/export.sh` builds `build/DeadHook.exe`
- `tools/installer.sh` packs that into `build/DeadHook-Setup-<version>.exe` (needs [Inno Setup 6](https://jrsoftware.org/isinfo.php))

See [DECISIONS.md](DECISIONS.md) for design choices and measurements, and [ASSETS.md](ASSETS.md) for sources and licences.
