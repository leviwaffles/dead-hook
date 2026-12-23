# Dead Hook

A rainy night in New York, sometime in the 1990s. You drive a tow truck on the night shift, your brother owes thirty-six thousand dollars, and the man he owes it to wants a red coupe. That's the first of ten nights.

A native Windows game made with Godot 4.8 (Vulkan). No browser needed.

## Install

Run `DeadHook-Setup-1.5.0.exe` and follow the steps. It adds Dead Hook to the Start menu, with an optional desktop shortcut, and doesn't need administrator rights. Uninstall it from Windows Settings, under Apps. Your game settings stay in `%APPDATA%\DeadHook`.

## Two ways to play

- **Story**: ten nights of repossessions, thefts, tailing, collecting and one very bad idea, until the debt is paid. Progress saves at the end of each night, and you can replay any night you've reached.
- **Free Roam**: the whole city with nobody calling. Drive any car into the alley by Delancey Auto Glass to sell it, or tow one back to the yard for cash. For $400, the payphone calls off the police.

What the money is for: the garage in the tow yard sells upgrades for the tow truck (engine, winch, armor, ram bar) and keeps up to eight cars you steal. Upgrades count in the story too, and everything is saved.

## Police, Costa and the street

- One badge brings marked cars, two add unmarked cars and roadblocks, and three add a heavy truck that comes head-on.
- To hide, stop in an alley or yard and turn the headlights off, switch to another car while nobody is looking, or take the plates off a parked car (hold F behind it) and fit them to yours.
- The city remembers the tow truck. The more you do in it, the more people shout, get out of the way or call the police. Other plates or new paint help, and it fades with time.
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
| Punch | Left mouse | RT |
| Heavy hit, breaks a guard | Hold left mouse, then let go | Hold RT, then let go |
| Block, or counter just before a blow lands | Right mouse | LT |
| Crowbar out or away (also opens cars faster) | X | D-pad down |
| Shove | F | X |
| Use, get in or out (at any speed), break in (hold) | E | Y |
| Pick up someone who is out cold, lay them in a truck bed, trunk or van, put them down | E | Y |
| Free Roam: take a job, pay, sell a car | F | X |
| Accelerate / brake and reverse | W / S | RT / LT |
| Hard brake (add A or D to drift) | Space | A |
| Tow truck: hook a car, or drop it (even on the move) | F | X |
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
