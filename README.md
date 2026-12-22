# Dead Hook

A rainy night on one New York block, sometime in the 1990s. You drive a tow truck on the night shift, your brother owes thirty-six thousand dollars, and the man he owes it to wants a red coupe.

A native Windows game made with Godot 4.8 (Vulkan). No browser needed.

## Install

Run `DeadHook-Setup-1.0.0.exe` and follow the steps. It adds Dead Hook to the Start menu, with an optional desktop shortcut, and doesn't need administrator rights. Uninstall it from Windows Settings, under Apps. Your game settings stay in `%APPDATA%\DeadHook`.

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
| Block | Right mouse | LT |
| Shove | F | X |
| Use, get in or out, break in (hold) | E | Y |
| Accelerate / brake and reverse | W / S | RT / LT |
| Handbrake | Space | A |
| Horn | H | B |
| Chase or dashboard camera | C | View |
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
