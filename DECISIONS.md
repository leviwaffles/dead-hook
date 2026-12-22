# Decisions

## Changes to the brief

- **Native Windows game, not a browser game.** The brief asked for Three.js, WebGPU and Vite; you then asked for a real PC game. It uses Godot 4.8 (Forward+ renderer, Vulkan) with Jolt physics, written in GDScript.
- **Tuned for this PC**: GTX 1660 Ti 6 GB and Ryzen 7 5700X3D, not a Ryzen AI Max.
- **`reference.png` was missing**, so the look follows the written art direction. The final comparison with it has not been done.
- **The brief is cut off** at "I can walk, fight, steal a car, drive, hit". I read the rest as: hit pedestrians, be chased, be arrested or die, restart, and finish the mission.
- Screen-space global illumination is on for Medium and High and off on Low. Godot has no separate contact-shadow pass, so ambient occlusion and soft lamp shadows do that job.

## Game design

- The block is four streets around one city block, cut by an alley, with a tow yard inside. Fog hides the ends of the streets.
- The mission: a payphone call from Sal, find the coupe, break in, lose the police, deliver it to the chop shop. After the ending you can stay out and roam.
- Being arrested or killed restarts from the theft, not from the phone call, once the call is done.
- Crimes are only reported if somebody sees them. A witness runs clear, then phones; a patrol car is sent.
- Police don't give up until they have found you once (or 40 s pass). After that, staying out of sight for 5 s starts to cool the heat.
- Patrol cars arrive from behind a driver, out of sight, rather than head-on out of the fog.
- Nothing gory: people hit by cars ragdoll, with no blood.
- The 62/38 split of tension to chaos was a design guide for the mission's shape. The game counts calm and wanted time, but nobody has played it through to measure the split.

## Frame rate

Measured on this PC at 1080p with vsync off, during a level-3 police chase in the rain. Each preset ran alone for 26 s, with police within 45 m for 96% of the time.

| Preset | Target | Average | Slowest 1% | Worst single frame |
| --- | --- | --- | --- | --- |
| Medium | 60 fps | 81 fps | 14.8 ms (68 fps) | 30 ms |
| High | 30 fps | 54 fps | 21.9 ms (46 fps) | 50 ms |

Low averaged 98 fps in an earlier run where police stayed further away. The game renders below native resolution and upscales with FSR 2: 50%, 59% and 77% for Low, Medium and High. The test bot drove, off-screen.

## The 8 viewpoints

My own scores from the final High renders, 1 to 10. The images are in `docs/views`; `tools/shots.sh 2` renders them again.

| View | Lighting | Materials | Detail | Realism |
| --- | --- | --- | --- | --- |
| Diner corner | 8 | 8 | 8 | 7 |
| Main street | 8 | 8 | 8 | 7 |
| Alley | 8 | 8 | 7 | 8 |
| Tow yard | 8 | 7 | 7 | 7 |
| Subway | 9 | 8 | 8 | 8 |
| Scaffold | 8 | 8 | 8 | 8 |
| Avenue | 8 | 8 | 8 | 7 |
| Rooftop | 8 | 8 | 8 | 7 |

**The target of at least 8 everywhere is not met.** Lighting is there in all eight. What holds the others back is mostly the cars, which I generated because I had no licensed realistic ones: up close their shapes are simpler than the scanned surroundings. The tow yard's ground is also plain. Replacing the car models (see ASSETS.md) would help most.

## Tests

Scripted playtests drive the real game through its normal inputs: opening, fight, chase, arrest and death with restart, ending, running people over and carjacking, witness calls, and full escapes from theft to delivery without cheats. `tools/play.sh` runs them.

In the last three escape runs the bot lost the police after 28 s and 69 s, and was still being chased when the third ended.

## Not verified

- **Sound**: every sound plays from code, but I can't hear, so levels and quality are unchecked.
- **Gamepad**: bound, but never tried with a real one.
- **Feel**: a bot has played it, a person has not. Mouse sensitivity and difficulty may need adjusting.
- **Full screen on your monitor**: tests ran in a hidden window, so the normal start in full screen has not been seen.
