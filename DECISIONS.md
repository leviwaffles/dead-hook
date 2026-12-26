# Decisions

## Changes to the brief

- **Native Windows game, not a browser game.** The brief asked for Three.js, WebGPU and Vite; you then asked for a real PC game. It uses Godot 4.8 (Forward+ renderer, Vulkan) with Jolt physics, written in GDScript.
- **Tuned for this PC**: GTX 1660 Ti 6 GB and Ryzen 7 5700X3D, not a Ryzen AI Max.
- **`reference.png` was missing**, so the look follows the written art direction. The final comparison with it has not been done.
- **The brief is cut off** at "I can walk, fight, steal a car, drive, hit". I read the rest as: hit pedestrians, be chased, be arrested or die, restart, and finish the mission.
- Screen-space global illumination is on for Medium and High and off on Low. Godot has no separate contact-shadow pass, so ambient occlusion and soft lamp shadows do that job.

## Game design

- The city is 13 by 13 blocks, about 1.7 by 1 km (version 1.0 was one block). The story block and its two neighbours are built by hand. The rest use thirteen block types, such as shops, a neon strip, warehouses, a park, a gas station and housing towers, so the same types come round again.
- Only the 35 blocks nearest the player are loaded. They are reused as the player moves, so a bigger map costs little frame rate.
- The outer streets end in road closures: concrete barriers, a fence and a "Road closed" sign. More city stands behind them, so no street ends in nothing.
- Cars reach about 113 mph in the coupe. Police cars are faster than before too, and brake for corners.
- The chase camera drops back and widens with speed, swings out in slides and shakes slightly at high speed.
- A car that ends up on its roof is put back on its wheels after 2 seconds.
- The mission: a payphone call from Sal, find the coupe, break in, lose the police, deliver it to the chop shop. After the ending you can stay out and roam.
- Being arrested or killed restarts from the theft, not from the phone call, once the call is done.
- Crimes are only reported if somebody sees them. A witness runs clear, then phones; a patrol car is sent.
- Police don't give up until they have found you once (or 40 s pass). After that, staying out of sight for 5 s starts to cool the heat.
- Patrol cars arrive from behind a driver, out of sight, rather than head-on out of the fog.
- Nothing gory: people hit by cars ragdoll, with no blood.
- The 62/38 split of tension to chaos was a design guide for the mission's shape. The game counts calm and wanted time, but nobody has played it through to measure the split.

## Version 1.2

- **Story**: ten nights written as lists of steps in `scripts/story/nights.gd` and run by one engine, `mission.gd`. Each night starts with the payphone and has its own weather. Night 5 can't be failed by one bad corner: the car you follow slows when you drop back.
- **Free Roam** has its own small economy (sell, tow, bribe) and saves its cash with the story progress in `user://progress.cfg`.
- **Map**: drawn from the same boxes that hide what's behind buildings, so it always matches the streets. The route line follows streets with at most two corners; it doesn't know about traffic.
- **Weather** never turns to daylight or clear sky. Dry nights keep the fog and low cloud.
- **Leaving a moving car** hurts more the faster it goes. The car then coasts to a stop with the engine running.
- **People hit by a car** stop colliding with it 0.3 s later, so nobody is carried along.
- **Drifting**: the handbrake holds a steady angle set by the steering, tuned on `scenes/drift_lab.tscn`.

## Frame rate

Measured on this PC at 1080p with vsync off, during a level-3 police chase in the rain. Each preset ran alone for 20 to 30 s, with police within 45 m for at least 94% of the time. These are version 1.1 on the big map; the worst single frames include the pauses for taking test screenshots.

| Preset | Target | Average | Slowest 1% | Worst single frame |
| --- | --- | --- | --- | --- |
| Medium | 60 fps | 68 fps | 26.1 ms (38 fps) | 138 ms |
| High | 30 fps | 49 fps | 26.3 ms (38 fps) | 147 ms |

Driving flat out across the map on Medium, without police or traffic, averaged about 80 fps with a worst frame of 49 to 80 ms. Low averaged 98 fps in a version 1.0 run where police stayed further away. The game renders below native resolution and upscales with FSR 2: 50%, 59% and 77% for Low, Medium and High. The test bot drove, off-screen.

The heavy nights of 2.0.0 on Medium at 1080p, average (median frame): night 26 61 fps (13.4 ms), night 31 66 fps (14.7 ms), night 34 69 fps (13.4 ms), night 39 59 fps (15.5 ms, a ten-second run). The test player jumps from place to place, so blocks load more often than when driving.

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

## Version 1.3.0: the garage

- **45 vehicles instead of 15**, from a city car to a garbage truck. Each has its own weight, engine, top speed, grip, toughness and ramming strength in `scripts/cars/car_specs.gd`. A card with its name and four bars shows when you get in.
- **Shapes**: the generator now bends each finished body, with raked noses and tails, arched roofs, hips and tucked-in lower sides, so profiles differ the way real ones do. All makes are invented.
- **Ramming**: a heavy car throws lighter ones aside and loses less speed doing it. Parked cars used to be solid blocks while asleep; they now wake as you approach and get knocked away.
- **Damage**: lamps, grille, chrome, plate and glass bend with the panel they are fixed to. A smashed headlight goes out.
- **Tow truck**: rebuilt as a twin-boom wrecker with dual rear wheels, bull bar and stacks. It went from 2.9 to 4.6 tonnes, with an engine to match.
- **Chase camera** rests about half a metre higher, and further back and higher again behind trucks.
- **Wrecking the car fails the job**: every delivery now has a damage limit, shown as a condition bar. Night 3 ("keep it clean") fails after one hard crash, the others after about two to five. Damage from police ramming counts for about a third, or chases would fail through no fault of the player. A dead tow truck fails the towing nights instead of leaving them stuck.
- Long trucks only drive in traffic and mostly never park, because the kerb spaces are too short for them.
- `scenes/ram_lab.tscn` measures speed, cornering and ramming for every vehicle; `scenes/sleep_lab.tscn` checks they settle when parked.

## Version 1.4.0: requests from playing it

- **Towing** is a sequence now: cables run out, the hooks catch the car, the winch pulls it in, the lift slides under and the claws close. F drops the car at any speed. Dropped cars stay where they stop; the last twelve are kept.
- **Drifting** starts only with Space plus steering. Space alone is a hard straight brake, and outside a drift the car's tail is held in line at any speed.
- **Views**: 1 to 6 in a car. On foot 1 is first person, 2 behind, 3 over the shoulder with a crosshair that lights up when a punch would land.
- **Map**: the game photographs each of its own block types from above, and the map lays those out as the streets do, with live traffic on top.
- **Street props** (`scripts/world/props.gd`): gas pumps with hoses and nozzles, canopy, price board, ice box, vending machine, air machine, meters, mailboxes, newspaper boxes, signal hoods, booth, hoops.
- **Hoods**: the round balls on some heads were raincoat hoods modelled as a loose egg-shaped shell. They are fitted hoods now.
- **Glare**: glow and lamp haze cut by about half, with a slider in Settings.
- **Different cars every session**: parking places and traffic use a new random seed each time you play (fixed in tests), and a kind can't come up again until eleven others have. A test counted about 30 kinds among 60 parked cars.
- **Parking**: the lots had stalls 6 m wide. They are 2.75 by 5.2 m now, with driving aisles, wheel stops and a gate, and kerb spaces are marked, one meter each.
- **Blank ground filled**: behind the car park (more stalls), the ball court (playground), the building site (cabins, pipes, earth), the east corner of the tow yard (container, racks, tyres), and back yards inside every closed block.
- **Crew cab dually** with an 8-foot bed (`crewcab`). One is the player's own, at the kerb by the yard gate; it can't be sold.

## Version 1.5.0: requests from playing it

- **All 46 vehicles reworked** for proportion (wheel size and place, greenhouse, nose and tail lengths, lamps set into the body). The tow truck has a new wrecker body; the crew cab and stake-bed duallys have taller cabs, bigger tyres and fenders that hug the twin wheels. `scenes/lineup.tscn` photographs them side by side.
- **From the driver's seat**: no gaps round the windshield, side windows are clear, and all three mirrors show what is behind. One small extra camera feeds them every second frame, only in that view.
- **Punch, shove and block** have no swoosh or grunt any more, only the impact.
- **Carrying people** (`scripts/player/haul.gd`): E lifts someone who is out cold. Pickups and trucks take them in the open bed, where they lie on the floor and travel with the truck. Cars and vans take them in the trunk or the back, out of sight. The body is posed bone by bone at fixed lengths and drawn from the same moment as the shoulder or truck that holds it: joints and physics made limbs stretch and flicker. Being seen doing it is a crime.
- **Brakes** grow with top speed: up to 60 m/s a car brakes as before, the fastest stop in about two thirds of the distance.
- **Alleys** (`scripts/world/alleys.gd`): seven block types that were closed all round now have an alley from each street and lanes behind the houses, wide enough for the tow truck, each with its own character. People hang about there.
- **Things to do in Free Roam** (`scripts/story/jobs.gd`), shown on the map: tow orders, skipped bail, parcels against the clock, street races, a fight ring, dice, food, and a body shop that repairs, repaints and shakes off the police. The garage pays double for one kind of car at a time.
- **Steps** in front of the houses are solid: you can climb them from the front, and their railings stop you at the sides.
- **Garage** (`scripts/story/garage.gd`): twelve upgrades for 23,400 dollars in all, visible on the truck (plates, ram bar). A car that is out when the game closes is back inside next time, unless it was wrecked or sold.
- **Police** (`police.gd`): roadblocks are set 150 to 200 m ahead of a moving player, about every 40 s at two badges and 27 s at three. With one car the rest of the road is closed by light wooden barriers, so there is always a way through.
- **Hiding**: they look for one particular car with one particular set of plates. Sight distance is 44 m, 27 m with the lights off, 13 m in a car they don't know and 9 m when hidden, and they give up sooner in the last two.
- **Costa's men** (`hunter.gd`, `word.gd`) come every 4 to 7 minutes in Free Roam once night 7 is open, and once a night in nights 7 to 9.
- **Fighting**: swings are a little slower (0.78 s) so a counter can be read. A block started less than 0.3 s before the blow lands turns it aside and doubles the next hit.
- **Engines** are three recordings per type, each played at the speed that matches the engine's turns, so the pitch climbs evenly between them.
- **Radio** (`radio.gd`): the stations run on one clock, whether or not anybody listens.
- **Voices** are generated once, not while playing. Lines with a changing name or price in them are text only.

## Version 1.6.0: more requests from playing it

- **Engines** climb once per gear. The recordings used before had blips of the throttle in them; loops are now cut only from steady stretches, and the gearbox holds each gear until its shift point.
- **Openings** (`tools/car_openings.py`, `car_parts.gd`): lids, hatches, rear doors and the doors of vans and box trucks are cut out of the finished bodies as parts of their own, with an inside behind them. The whole car is swapped for its parts only while something is open.
- **Room** (`haul.gd`): places follow the real size of the bed or trunk. A sedan's trunk takes 2 people, a pickup bed 15, the dually 21, a box truck 56, the big cargo truck 96. A test packed 435 things into the box truck and 882 into the cargo truck. A small light comes on under an open lid.
- **Seats**: every car but the buses, garbage and step vans has a passenger door that opens. Two people go on the front seat; the back row takes two in the footwell and as many on the seat as the roof allows (4 to 7 in all). With two doors, the back is reached past the front seat. An empty passenger side still means getting in.
- **Trash** (`junk.gd`) is part of the street's instanced meshes until it is lifted; then that one instance is hidden and a loose object takes its place. A street gets its trash back once you have been far away.
- **Garage** (`garage.gd`, `roll_door.gd`): the hall is real space in the house at the south side of the yard. Anything up to 7 m fits. The door stays shut while the police are after you.
- **Yard**: cars driven in and parked stay, also after the game was closed. Past fourteen the oldest goes to the crusher. Cars let down off the tow truck are paid for (since 1.7.0) and taken away for good once nobody looks (3.3.2); garage cars and the crew cab are left alone and pay nothing. The yard starts empty but for the tow truck: the four impounded wrecks and the car under a tarp are gone.
- **Snatch hook**: needs a car going the same way, at most 6.5 m from the hook and within 5 m/s of the truck's speed. Its driver stays in until truck and car have stopped. Police cars are out of reach.
- **Fights** (`brawler.gd`): the whole body is posed by code. Feet are planted and step, hips and shoulders wind up and turn into each blow, and every hit throws the body its own way.
- **Buses and cargo trucks** go straight on where they can, as they take up too much of a crossing.
- **Voices**: shouts, cries and the ringside crowd are recordings. Story lines are computer speech from a better model, each checked by a speech recogniser.

## Version 1.7.0

- **Glass** (`carglass.gdshader`, `CarVisual.smash`): up to four separate cracks per car. Each starts where the blow landed and grows if the same spot is hit again. Crashes crack the pane nearest to the impact; people thrown over the hood, crowbars and thrown trash hit the exact spot.
- **Armor and ram bar** (`tools/build-rig.py`): modelled on real recovery-truck parts and fitted to the measured surface of the truck. Door plates carry the truck's own paint and dent with it. Run it again after rebuilding the tow truck.
- **Garage**: runs on under the shops behind it, 35 by 28 metres with 16 spaces round an open floor (28 by 17 metres and 8 before). Cars saved in the old one move back with the wall.
- **Things thrown into a truck bed** become cargo where there is room (`Haul.take_in`). They used to lie on the collision box at the height of the rim, where a truck on the hook shook them about.
- **Cars on the hook** can be opened and loaded like any other while the truck stands still. The **snatch hook** also takes cars that are parked or going under 7 m/s, from a truck that stands or passes at up to 13 m/s.
- **Getting into a car on the hook** sets it down first (`TowHitch.set_down`). Before, its own physics woke up while the gear still held it, which counted as a deadly crash.
- **Vandalizing** (`Vehicle.vandalize`): fists and the crowbar dent bodywork, break headlamps, and crack and knock out side and rear windows, on parked and passing cars. A windshield only cracks. It counts as a crime, and alarms, owners and drivers react.
- **Handles** (`handles.gd`, `grips()` in `tools/car_openings.py`): every door and tail has one, listed in `cars.json`. The one under the crosshair lights up and a click works it. Not with the crowbar out or in a fight, when a click is a blow.
- **Corners**: drivers choose their turn 34 m ahead, slow to 6 m/s and follow a true arc between lane centres. The player's tires hold up to a third better while turning at street speeds, fading out between 27 and 60 mph.
- **Livelier fights**: kicks, knees, elbows and overhands join the punches. A blow starts from the pose the last one left, clicks made during a blow are kept, and the player steps up to 1 m into it. Opponents duck now and then, step out after a flurry and go down the way they were hit.
- **Sold is sold** (3.3.2): towed-in cars used to be parked along the wall and saved, so they were there again next time. Now they leave, and old ones go from the save when it is loaded. A place at the kerb where the player took a car stays empty for 15 minutes, then gets another car.
- **Any weight on the hook**: buses and garbage trucks can be hooked and snatched. The gear moves them slower, down to 45 % of its pace, and the winch upgrade makes up for it.
- **Bodies stay inside** (`Limp.fit`, `Haul.room_of`): a pose is shifted and its limbs are turned until every joint is inside the walls of the seat, trunk or bed. The walls lean in above the belt line like the windows do.
- **Throwing people** (`Haul._fling`): from the shoulder at 7.6 m/s. They knock others over, dent cars and break windows, and become cargo in a bed, an open trunk or an open dumpster.
- **Doors take along what is on them**: lettering and armor plates move with an open door (`CarParts._share_out`). The trunk used to take the rear window with it and cut a slit through side windows; both came from one variable reused in `car_openings.py`.
- **Street talk** (`chatter.gd`): one voice every 9 to 18 seconds near the player, sometimes with an answer. Remarks about the truck come at most every three minutes.

## Version 2.0.0: forty nights

- **Three files of nights** (`chapter_one.gd`, `chapter_two.gd`, `chapter_three.gd`): cars, people, goods, checkpoints and steps of each night as data. `Mission` plays the steps, `Tasks` knows the new ones, and a crime is one step.
- **One main tool a night**, never the same one twice in a row, and one that helps. The surprise is an `on` entry in a step: after so many seconds, metres, or things loaded.
- **Checkpoints** (`Tasks.save_state`, `load_state`): a copy of every story car with its plate and damage, everybody's place and whether they are out cold, all goods, what is on the hook, the player's own car and the badges. A damaged car comes back with at least 62 %, or a checkpoint could be hopeless. Story cars far from the player are held still, since there is no street under them.
- **Nobody dies**: people are knocked out, and sleep for a while. In a trunk they knock, and get out if it is left open.
- **Lent snatch hook**: nights 7, 12, 23, 33 and 39 need one, so the night lends it. No night needs anything bought.
- **Eight crimes, one class each** (`scripts/crimes`): the story passes in its own people, place and lines, Free Roam picks at random. `Crime.quit` puts everything back. The story ends a failed crime with its own fail line, Free Roam with a sentence.
- **Pay ladder**: 150, 150 (plus a wage for each block), 250, 400, 490, 640, 880, 1500. That is 1.3 to 1.7 times from step to step. The armored car stops there and needs a quarter of an hour before the next.
- **Heat of a crime**: one job adds 40 %, which costs up to 65 % of the pay and brings more alarms. Gone after 35 minutes. First it was 34 % and 25 minutes, but then the simulation found a way to all twelve upgrades in 1.8 hours.
- **Economy** (`tools/economy.py`): a player who never fails and always takes the best job needs 2.2 hours for the twelve upgrades ($23,400), one who fails two in five 3.7 hours. Everything in the garage costs $47,400. The minutes per job in it are my estimates.
- **Second tow truck**: whichever one you sit in is the one that hooks, sells and gets recognised. It only exists in Free Roam.
- **Two debts in the menu**: $36,000 to Sal until night 10 and $55,000 to Costa from night 14 to 24. From night 26 the pay is the player's, once per night.
- **Old saves** keep their night. Someone who had finished night 10 can go on with night 11.

## Version 3.0.0: the warehouse

- The brief is in `.cache/BRIEF_3.0.md` (not in the repository). It is built on 2.0.0 (`bdffbe0`), part by part, one commit each.
- The warehouse stands across W 94 St from the yard gate, 28 x 26 m, two floors and a roof. Its big door lies between two parking meters and opposite the gate, so the tow truck drives straight across.
- Upstairs the back 16 of 26 m (61.5%) hold the 13 rooms, the shakedown room and their corridors; the front 10 m (38.5%) are the hideout.
- Its vehicle spaces are extra garage spaces, numbered after the sixteen in the yard, so parking, saving, repairs and wrecks work through the code that was already there.
- **The door problem**: E means one thing at a time. Handles, doors and people lying on the ground come first; grabbing needs a standing person with their back turned, close by, and nothing in Nick's hands.
- **Grabbing only works in Free Roam and on night 35.** The other nights were balanced without it.
- **Night 35** lends the warehouse and puts one of Costa's unpaid men on the chair. If he says nothing, Nick simply asks him again: the talk starts over until the secret is out.
- **The rooms are garage-style records.** A person in a room is a line in the save file (face, name, mood, money, secret, what they told). A body only exists while the player is near.
- **A lie costs the trip, not the game**: a false stash is empty, a bad meeting has men with crowbars.
- **Weapons**: melee hits harder per second than a gun up close, and a hit knocks the gun away. The bat breaks after 45 hits, the bench mends it.
- **The interiors stand in shop units that were already there**, so the street outside didn't change. They are built when the player comes near, and hidden when out of sight.
- **Regulars** run on a clock: one hour of theirs is three minutes. Far away each is a position in a timetable. Close by they take over an ordinary walker or driver.
- **Thirteen kinds of people** share 21 regulars and everybody else on the street, with hints in clothes and routine.
- **Money** (`tools/economy.py`): the warehouse after about 34 minutes of Free Roam, all its upgrades $24,250, every weapon $3,190. A shakedown brings about $6,800 an hour, between rip and run ($5,900) and the chop shop ($8,700). My first numbers gave half that, so what people carry was doubled and what buyers pay tripled. Doing one thing for two hours brings $8,000 an hour at best, mixing them $10,600. The minutes per job are estimates.

### Frame rate of 3.0.0

Medium, 1080p, off-screen, average:

| Where | 2.0.0 | 3.0.0 |
| --- | --- | --- |
| Driving flat out across the city | 67.1 fps | 67.5 fps |
| Walking by the yard | 78.5 fps | 78.8 fps |
| Warehouse, 13 people: rooms, hideout, ground floor, street | | 87, 83, 92, 81 fps |
| Diner, bar, gun counter | | 87, 83, 92 fps |
| Night 26, two runs | 68.8 and 66.6 fps | 65.5 and 64.9 fps |
| Night 31 | 70.3 fps | 70.2 fps |
| Night 34 | 74.4 fps | 74.5 fps |
| Night 39 | 61.5 fps | 64.3 fps |

Both versions were run one after the other on the same evening. On night 26 the median frame is the same (12.4 and 12.7 ms against 12.1 and 12.7 ms), but the average came out 2 to 3 fps lower both times.

## Version 3.1.0: one garage

- In 3.0.0 the warehouse was a building of its own across W 94 St. It was meant to be an expansion of the garage, so everything moved there, and the houses from 2.0.0 stand across the street again.
- **Ground floor**: the hall grew to the east, under the two houses beside it. Six spaces (17 to 22), the goods shelves, the bench, the stairs and the elevator are there. The first sixteen spaces did not move.
- **Upstairs**: the rooms kept their plan and lie over the hall, turned to face the yard. The house over the garage lost two of its three storeys for that. The five rooms at the back and the shakedown room look out on an air shaft, as they would in New York.
- **Houses with rooms through them** are cut by one list (`Building.rooms_through`): walls, collisions and what hides the street behind them all come from it.
- **Buying it** opens a shutter in the hall. It can be bought there or on the garage page, still for $5,000. After that the way through stays open.
- **The way out over the roof** is a ladder that can be used, with E at the top or the foot. In 3.0.0 it was only drawn.
- **Old saves**: cars and goods from across the street go to the matching new spaces and to the shelves.
- **Rope is free and never runs out**, because running out only stopped the fun. Whoever lies tied up in the garage stays there. Elsewhere somebody finds them once the player is 170 m away.
- **Whoever goes free is named in the corner**, with whether they will talk: let go by hand, sent home, paid for, found by a passerby, or freed by the police. Several at once share one line. People left tied up outside were meant to be found once the player is 170 m away, but without a second truck that never happened. It does now.
- **Stripping a car goes down to the shell** (`scripts/cars/car_strip.gd`). The pieces are cut out of the body by material and place, once per kind of car, which takes about a quarter of a second. The doors, lids, wheels, seats and engine are worth what they were; everything else comes on top, about half as much again, for about a third more time. The hood comes off before the battery, radiator and engine, and the engine before the gearbox. Painted bumpers leave painted metal behind them. The nights that ask for a car to be stripped still ask only for doors, wheels and engines.
- **A parked car no longer falls through the street** when the block under it is taken away while it is still settling. The tow truck could end up under the city after a checkpoint, and the night then failed.

### 3.1.1

- **No leaks**: drips, buckets and wet floors are gone, and so is the roof repair upgrade.
- **The wagon** counts as a dumpster without lids, so piling and unloading work through the code that was there. It carries thirteen, one for each room. It follows like a trailer and cannot be pushed. Its corners may brush the frame of the elevator, or it would not get round that corner.
- **The garage door** opens at 3.2 m on foot (was 7) and at 7 to 8 m in a car (was 10 to 13). The lever keeps it shut in Free Roam only, because the nights need it to open.
- **The freight elevator** stands where spaces 21 and 22 were, so the new part has four spaces, 17 to 20. It is twice as big, opens the same way on both floors, and a short passage leads from it to the rooms. Cars kept in 21 or 22 move to a free space, or to the yard if there is none. Five more chairs stand where it was, in two rows of five.
- **People left in the garage** stay where they lie, tied or out cold, also after closing the game, and the wagon stays where it was left. This only applies in Free Roam.
- **Limp people** collide with each other, but not with their own arms and legs, so they pile up. After five seconds or so they stop being simulated and carry whatever lands on them. Taking one out sets the ones against and above them moving again. Each part's place is saved, so a pile is the same after a restart.
- **Jumping** is about 0.8 m high. It doesn't work with somebody over the shoulder, with the wagon in hand, or in the middle of a punch.
- **The rain pipe** on the front is placed clear of the garage door by hand. Its place was random, and the lower house moved it in front of the door.

### 3.1.2

- **Upstairs is one loop**: the far end of the passage with the rooms opens to the hall, the stair to the roof lies open beside it, and the office has a second way out. The eight front rooms are 22 cm narrower to make space for the passage.
- **Every corner has a use**: a reading chair, a bench and coats by the stairs, a pool table, a punching bag and weights, a cola machine. These are there from the start, for free, and are only to look at.
- **Walls** are painted, over wood up to about a meter, instead of crumbling plaster and brick. Each paint job now has a color for the paint and one for the wood. Real lamps hang there from the start; the Lights upgrade makes them brighter.
- **Lifting somebody** no longer stalls next to a door.

### 3.2.0

- **The punching bag** swings, thuds and drops dust. It counts blows in a row, shows the best on the board beside it, and knocks you back if you stand in its way. Pushes, weapons and shots move it too.
- **Falling**: jumping and dropping have a pose of their own, a long drop has flailing arms, and landing bends the knees. A hard landing slows you for a moment.
- **The stair to the roof** goes from wall to wall and ends on a flat landing, where the door is.
- **Hostages**: letting go of E while tying somebody keeps them in front of you. Whoever stands on that side holds fire and keeps their distance; from behind you can still be hit and arrested. They try to pull loose every 8 to 15 seconds or so, and E holds on. Letting them go near the police gives 5 seconds in which nobody shoots or grabs. Before, letting go of E while tying meant they got away. Free Roam (and the one night the rooms are lent), as with tying people up.
- **Flickering surfaces**: about 800 places in the building had two different surfaces in exactly the same plane. `Kit.apart` now lifts the smaller one off by about a millimeter as the building and its furniture are put together, and the `h_clash` playtest finds any that are left.
- **The planning wall** was one long list of sentences, and random cards and string on the wall itself. Now both show the same: what is next on top, tips, work (the closest of each kind, with pay and distance) and people you followed. The menu keeps rows short and puts where, pay, risk and steps beside the one that is picked. Only one thing is planned at a time, and it can be taken off again.
- **No crosshair** over the shoulder any more. Guns still show theirs, since they need one to aim.

## Version 3.3.0

- **Updates**: the game asks GitHub for the newest release, without sending anything about the player. It downloads only when told to, compares the file with the checksum GitHub publishes for it, throws it away if they differ, and then starts the installer, which brings the game back afterwards. For this to work, a release needs a tag like `v3.3.0` and a file called `DeadHook-Setup-3.3.0.exe`. Versions before 3.3.0 can't update themselves.
- **Not signed**: the installer has no code signing certificate, so Windows may warn about it. A certificate costs money.
- **Robberies** are Free Roam only and never needed for a night. Nobody can be killed in them. Repeating them pays less and brings the police faster, like the other crimes.
- **Standoffs**: the police keep their word unless you hurt somebody or fire a shot. Carrying a weapon doesn't break the deal.
- **Rival tow company**: planned, then dropped at the player's request.
- **Cars**: same shapes as before. The renderer can only reflect what is on the screen, so paint, glass and chrome had almost nothing to reflect and went black. `street.gdshaderinc` now works out what they would see: lamps, lit windows, signs and the wet road. It isn't an exact picture of the street around the car.
- **Locks** are part of the door and move with it. The upgrade adds a deadlock, then a second one with a steel plate, then a double bar lock.
- **Garage door**: whoever is on foot gets under it from about a meter, stooping, and a car as soon as it fits.
- **Everything on wheels fits in the garage**: the big door is 3.7 m high now. A bus is longer than a space, so it sticks out into the aisle. The door to the four extra spaces stays 3 m high, so the tallest trucks belong in the first sixteen.
- **Giving people back**: a cab for $40 always works, one at a time or all at once, and counts as letting them go far away. A pickup in the yard pays 70% and is never a trap. The full price still means a drive and a risk.
- **All thirteen rooms** are open from the start, at the player's request. A save that had paid for more rooms gets that money back once.
- **Danny can't be hurt by the player** (3.3.3, `Sidekick.is_him`): blows, shots, thrown things and the player's car go past him, at his post, in the car and in the nights. Enemies can still knock him out, so a night can still fail on it.
- **The garage door** (3.3.3, "make the garage door taller so i can fit any vehicle"): the opening is 4.10 m instead of 3.70, and the ceiling behind it 4.20. The tallest thing in the city, the freight truck, is 3.62 on its own wheels and 3.99 hanging from the tow truck, which is what used to scrape.
- **Many more things to buy** (3.3.3, "add more things to buy at stores, many many more"): about 85 new ones, in `Goods` (`scripts/hideout/goods.gd`), as tables. Meals and drinks at the diner, the bar and the food carts; things for the pocket, used from a page on G; gear that works from then on; extras on the truck; furniture upstairs; 14 outfits and 7 weapons that are swung like an older one (`like` in `Arms.LIST`). Effects are small and no night needs any of it. The flashlight has no shadow, for the frame rate.
- **Lists stay where they were** (3.3.3, "make it so the list doesn't scroll up when i click to repair a car"): a list that is written again keeps its scroll and lands on the next row of the same kind, never on "Give it up" (`Menus._return_to`).
- **Danny ties people up in a fight at the garage** (3.3.3): from his post or out with the player, whoever the player puts down in the yard, the hall or upstairs, and the officers of a raid. He leaves them where they fell; the order to put them in rooms is still the player's.
- **Danny out with the player** (3.3.2, `Sidekick`): he only touches people the player put down, ties everybody before he carries the first, and leaves whoever has been in a car once alone. In the yard and the garage he leaves them where they are. If the player drives off, he is in the car anyway.
- **Danny** (3.3.1) does the walking: people he takes really walk through the building in single file. With nobody near, it takes 45 seconds and simply happens. He never brings anybody out while the police are after the player.
- **Held weapons** (3.3.1) shook because the hands followed the eyes of the picture before. The eyes are placed first now, and the shoulder gives way when the walk pulls it out of reach.
- **The wagon** has a grip at both ends. Whoever pulls it can walk past it, and its corners may scrape a wall when it hangs behind a corner.
- **The elevator** is on F, because E already lets go of the wagon or puts somebody down.

## Tests

Scripted playtests drive the real game through its normal inputs: opening, fight, chase, arrest and death with restart, ending, running people over and carjacking, witness calls, and full escapes from theft to delivery without cheats. `tools/play.sh` runs them.

In the last three escape runs the bot lost the police after 28 s and 69 s, and was still being chased when the third ended.

For the forty nights, a scripted player finished every night, came back from every checkpoint to compare it with what was saved, and failed in every way there is (`story`, `failures` and `roamcrime` in `autoplay.gd`). It skips the long drives and is never arrested, so it says nothing about how hard they are.

## Not verified

- **Try these first in 3.0.0**: grabbing somebody on a busy street (is the struggle too short or too long), a whole shakedown (can you read the tell), a raid with people upstairs, a gunfight at three badges, and night 35. The bot has grabbed, asked, raided, and fought an armed guard with every weapon, but it says nothing about how that feels, and at three badges it has only seen an officer draw, not fought it out.
- **Following a regular** for a whole evening has only been tested in pieces.
- **Play these nights first**: 15 (how hard to pull on the cable), 5 and 24 (how close to follow), 28 and 38 (how gentle is gentle), 30 (whether there is time before the garbage truck), 33 (the race), 34 (the armored car), 37 (three badges all night) and 39 (the convoy). These depend most on feel.
- **Length**: nights are meant to take 5 to 10 minutes. Nobody has timed them.

- **Installing an update from inside the game**: the check, the download and the checksum were tested against a small server on the same PC. The last step, Windows running the installer and starting the game again, can only be seen with a real release.
- **Sound**: every sound plays from code, but I can't hear, so levels and quality are unchecked.
- **Gamepad**: bound, but never tried with a real one.
- **Clocks, chases, mouse sensitivity and difficulty** may need adjusting.
- **Full screen on your monitor**: tests ran in a hidden window, so the normal start in full screen has not been seen.

## 4.0: The badge

- The uniform comes out of the laundry cart behind the 7th Precinct, or off an officer who is down. It hangs in the closet like any other set of clothes, only it can't be bought.
- Fifteen kinds of traffic stop. Half of them are nothing at all, on purpose: letting somebody go costs nothing and is what keeps the act up.
- The uniform and the police car each do half the job. The car alone draws a look; the uniform alone keeps a trunk shut at a checkpoint.
- Seen through once, the uniform is no use until the player has slept or put new plates on the car.
- An arrest is steel on the wrists and a seat in the back. In the garage they walk to a room by themselves, like everybody else who comes in through that door.
- Danny looks for a way round fences, walls and parked cars before he walks (`people/wayfinder.gd`). When there is none he climbs. He never walks through anything unless he has been stuck for a while.

## 4.0: The rooftops

- What stands on a roof is part of the shared block kinds (`roofs.gd`), so 169 blocks get stair houses, skylights, coops, washing, ladders and planks for the price of thirteen. It is solid only for the block the player is in, and only once somebody climbs there (`rooftops.gd`).
- Both houses next to an alley have the same number of floors now. An alley can then be jumped from either side: 8 m, with a run. A street is 20 m and can't be.
- Low walls are stepped over without a key. The wall to the street is never stepped over by itself, so holding W doesn't kill anybody.
- A jump that falls short catches the edge if his hands get to it. That costs breath, not health.
- A fall hurts from 4 m up. From higher it hurts a lot and lays him flat for a moment, but always leaves a little health: the street is the punishment, not the fall. Awnings, dumpsters, bags and other people soften it. What lands on somebody's head knocks them out and nothing worse.
- Only somebody who is tied goes down on the rope. Danny stays below and loads whoever comes down.
- Police lose sight of him quickly on a roof. After about fifteen seconds two officers come out of a stair house on the same row, and more follow while others wait in the street.
- Fire escapes that end inside the house behind can't be climbed. They were there before; nobody could see their feet.

## 4.0: The docks

- South Pier lies at the south edge of the city, where the fence used to be. The city block rows stop at the quay, so nothing extra is loaded.
- The gate opens for a paid pass (it lasts one ship), a uniform in a police car, or a crime that is meant to end there. Anybody can climb the wall for nothing.
- A ship is in port for fourteen minutes, away for a minute and a half, and sails with whatever is in the containers on it. The money comes when it sails.
- Containers: 250 for 3 lots, 450 for 5 lots with one car, 700 for 8 lots with three cars. Overseas pays 1.6 times the garage's price, and 1.9 times for what the ship is asking for.
- Risks are one roll each per ship: customs after eight minutes, thieves at night. The clerk tells when customs looks. Moving the container, or sixty dollars, makes them miss it.
- No people in containers in Free Roam: the crane man hears them. Sal, on night 45, is the exception, and he put himself there.
- The crane can be worked from its cabin by the player, or by the crane man for a fee.
- Water: a car floats for two seconds and is gone after eleven. Everybody in it comes up and drifts to the nearest ladder. Danny swims it himself and is not hurt. A lost garage car is gone for good; the tow truck comes back to the yard and costs up to 300.
- The city's own cars never knock Danny over any more. It could end night 24 for something the player hadn't done.

## 4.0: Nights 41 to 45 and the bank

- Night 40 ends as it did. Chapter four starts when Nick answers the phone, so a save that finished the game shows "Continue: Night 41".
- The bank and the precinct are two block kinds of their own (`halls.gd`), each in the city once. Their people, cameras and doors only exist when the player is near (`bank.gd`).
- Night 45 can be done through the front door, from the roof, or by pulling the steel door out of the back wall. What was done well on nights 41 to 44 gives time, fewer guards, a dark camera, a blocked street or a better container. All three ways can be finished with none of it, and with every answer wrong.
- Money is carried by hand and shows on the truck. Each bag makes the truck a little slower, and throwing one out behind makes the police nearest to it stop.
- Sal gets into the container by himself. Nobody hurts him. If he sees through it, he has to be knocked out first and is then rolled in.
- One bag never goes into the container. It fell off the truck.
- The payphone comes along at the end, still ringing. It is back on its corner every other night and in Free Roam.
- **The bank in Free Roam** has to be looked at from inside before each job, then planned on the wall, so that the planning costs time. It pays more than any other crime and then rests for 45 minutes. If Danny isn't bringing the truck round, the player parks it behind the bank.
- **Money** (`tools/economy.py`): traffic stops, ships and the bank are in the model now. A ship was the best job by the hour however often it was repeated, so the price overseas drops with every car sent and recovers in an hour and a half. With three more kinds of work, somebody who always takes the best paid one and never fails has the twelve truck upgrades after 1.8 hours instead of 2.1; with one failure in five it is still more than two.

## 4.0: Danny, as asked for

- **He fetches whoever the car hits** ("if i hit someone with my car and stop i want danny to get them for me"). He did before, but only within 28 m of where the car stopped, and the person was often gone from the street by then. Now it is 95 m, and nobody the player ran over disappears while the car is still braking or Danny is on his way.
- **Nothing knocks him out** ("i dont want danny to get knocked out ever"): not the player, the police, raiders, a shot or a car. One place decides that (`Npc.him`), so it also holds on nights with him in them and on his walk home. The one night he is found lying tied up stays as it was, because the story put him there.
- **He jumps clear of every car**, to whichever side has room, and behind it when there are walls on both.
- **He doesn't stay stuck**: after a second without getting anywhere he looks for another way, after two and a half he climbs over it, after five he is simply past it. Walking up and down counts as stuck too.
- **One hit from any gun is enough**, for everybody, whatever the distance, a raised guard or a dodge. What the guns still differ in is reach, spread, shells and how loud a mistake is.

- **More ammunition** ("i want to be able to hold more ammo"): 60 shots instead of 21, and 120 with the shell belt instead of 33. The rack hands out twenty at a time and the shops also sell fifty.
- **The crosshair stays put** ("make it so the gun crosshair dosent move with my guy"): it used to drift with every step, and more when Nick was hurt or out of breath. Now it is always in the middle and the shot goes there. The workbench makes a gun kick less instead of steadier.
- **The garage stays as it was left** ("make it so my garage stays the same even if i close the game and repoen it"; `car_state.gd`). Kept with every car now: dents where they really are, broken glass, dirt, lettering, open doors and lids, the tarp, loose things and people in it, and which pieces have been taken off. Also new: cars standing in the aisle (up to ten more than there are spaces), a car that is being stripped, which can be finished another day, things on the floor of the old hall, and where both tow trucks stand. Cars at the far end were moved to another space by an old rule; they aren't any more. A car with pieces missing brings less when it is sold.
- What isn't kept: loot of a job that isn't finished, and a car that hangs on the hook when the game is closed.

### Measured, and not verified, in 4.0

- Frame rate of the finished 4.0 on Medium at 1080p: walking 79, driving 66, night 26 87, night 39 57 to 59 (3.3.3 had 60), the night 45 chase 78, roofs 98, yard 92, quay 99.
- How anything new sounds: the ship, the crane, the vault and the voices were never listened to by a person.
- A real gamepad. The new actions have a button each, but only the keyboard was tried.
- The clock of a whole bank job played by a person. The test driver finishes all three ways in about four minutes.
- An update from inside the game to this version.
- A city bus on the snatch hook still doesn't hold.
- One old test run crashed inside the engine while somebody was being hit by a car. It was never seen again.

## 4.1: Danny's jobs

- **His own state** (`hideout/work.gd`). `Helper.busy()` and `stop()` are still only about people. The list waits while a fight, a trip with people or a ride with the player goes on, and he goes back to the car he was on.
- **One engine for near and away**: every job is a row of steps, each a walk and something to do. With the player near he does them; with nobody near the same steps take the same time.
- **The parts are `chop.gd`'s**: what comes off, what it is worth, how long it takes and how the rest is hauled off are the same functions for both. A piece is written down as missing from the car in the same moment it lands on the bench, so closing the game with one in his hands puts it back on the car.
- **A car on the road with him is in one place only**: his papers. If the game is closed then, it stands in the garage the next time.
- He asks before cutting a car that sells for $3,000 or more new, one that was ever repaired or painted, and the crew cab. The tow trucks aren't on any page of his.
- Taking a car apart himself warms the chop shop up half as much as when the player does it, because no player crime is running.
- When a hot car is being cut and the player is somewhere else, the call to the police makes the garage more suspicious instead of sending cars after the player.
- He drives cars out through the yard on a path round whatever is parked there. When there is no way through, he waits until nobody looks. Cars in the new part always go that way.
- What he brings comes to a free space, then the yard, then the curb. It is never refused at the last moment.
- His mistakes cost time, never money: the wrong can of paint is painted over for free.

## 4.1.1: Loading

- **The hook swings while the game loads** (`ui/swing.gd`). Loading is one long piece of work on the main thread, so an ordinary animation would stand still. Whatever builds something calls `Swing.beat()`, which draws a frame when the last one is 33 ms old. About 300 frames in the 13 seconds at the start, for 0.3 seconds more loading. One hitch of about 0.7 seconds is left, when the graphics card first draws everything.
- The 3D picture is off during that time: nothing of it would be seen.
- A restart that loads in less than a fifth of a second doesn't show it.
- The eye lies over the hook, also in the icon.
- Danny costs $5,000.

## 4.1.2: What becomes of a towed car

- **Letting a car down in the yard asks** ("i want an option to keep it or part it out"). It used to be sold on the spot. Selling it whole is still there, as the last row.
- Closing the page keeps the car: a wrong key never loses one.
- No question for tow orders and broken-down cars, which somebody is waiting for, for wrecks, for cars that are the player's already, and inside the garage, where whatever is let down is kept.
- A car can now be taken apart in the yard by the player too, not only by Danny. A hot one can bring a call to the police there as well.

## 4.1.2: The computer in the office

- **It finds cars by type** (`hideout/finder.gd`; "a computer where i can find where a certian type of car is located in the city, and i can mark multiple locations on my map"). $2,500, at the desk or on the bench's list.
- **What it says is true.** The streets far away hold no cars until somebody comes near, so a place it names is booked: `Traffic` puts exactly that kind there, and its neighbours make room.
- Three to nine places a type, more for common cars. Only parked cars: buses and heavy trucks are never parked, so they aren't listed.
- Twelve marks at once, of any types. They show on the map with the car's name, in its list at the right, and in the street within 70 m. A mark goes when its car is taken.
- Marks are saved, and the cars stand there again the next time.

## 4.1.2: The tarp

- **Nobody sticks out** ("make it so they dont srruckthrough the tarp"; `player/tarp.gd`). Who or what lies under it isn't drawn at all while it is on; the cloth follows where the bodies really lie, and hangs down behind the tailgate so the bed doesn't look empty with it open.
- **No hitch**: with a full garage and four people in the bed, putting it on held one frame up for 12 to 13 ms, twice its usual length. The shape is now worked out only around each body, the game is saved half a second later, and the material is drawn once while the game loads.

## 4.1.2: Upstairs and downstairs

- **No car can be reached through the floor** ("make it so i cvant interact with the cars downstairs while im upstairs"): beds, trunks, seats, handles, plates, Danny's mark, taking apart and the places where work starts all ask `Haul.same_floor` first. Throwing somebody down through the hole into a bed still works.

## 4.1.2: Menus

- Whatever row is picked, the page goes when the game goes on. Rows that only set the mode (Danny's "Come with me", and the new page in the yard) left it on the screen.

## 4.2.0: Small things first

- **Bought furniture keeps out of doorways** ("make it so futniture i buy dosen block doorways"): the record player and the rubber plant stood in the way from the lounge into the office, the globe in the way out of it. They stand along the lounge wall and under the map in the office now. `h_doorways` walks a person's width through all 26 openings with everything bought.
- **The list beside the map folds away** ("minimize the map key and it stays minimized"): H, Y on a gamepad, or a click on its title. Kept with the settings, so it is still folded another day.
- **The office computer is a flat screen** ("make the computer look more modern"), with the car finder on it, in the middle of the desk. The old papers lie beside it, and the lamp moved over.

## 4.2.0: Motorcycles

- **Their own class, not a narrow car** (`cars/bike.gd`, extends `Vehicle`). It has its own answers for wheels, doors, glass, trunk and seats, and stands up by balance: the bars set a turn, the turn sets the lean, and the lean turns it. How cars drive is untouched.
- **Their own table** (`CarSpecs.BIKES`). Whatever goes through `ALL` still sees only cars, so nothing in the story can pick a motorcycle.
- Models come from `tools/build-bikes.py`, sounds from `tools/build-bike-sounds.py`.
- The number of vehicles stays as it was. Bikes stand in gaps between parked cars and in alleys (`BikeSpots`).
- The mirrors on a motorcycle are plain chrome. A live picture in them would cost a second view of the street.
- `tools/economy.py` lists what they earn. They aren't the best way to make money by the hour.
- Danny follows in a car if somebody lies across the back.

## 4.2.0: The dog

- **Built here** (`tools/build-dog.py`), as the people and cars are. He is sculpted from smoothly joined shapes, with 31 bones, and his fur is a shell shader that gets wet. The walk is worked out from the ground under each paw.
- In the code he is `Mutt` (what he does) and `DogBody` (how he looks and moves).
- **Nothing can touch him**: he isn't on any collision layer, so no bullet, car or fist meets him, and nobody gets stuck behind him in a doorway. He still jumps clear of cars.
- Between garage and yard he takes the doors, as Danny does.
- On a motorcycle he stays home.

## 4.2.0: The subway

- **Everything below lies deeper than 4 m** and counts as its own floor. Whatever compares heights asks `Under.below` or `Haul.same_floor`.
- **The city above rests** while you're down there, and nothing below is built until you come near a stair. The tunnel is made of ten-metre pieces, a few at a time.
- **The timetable is arithmetic**: where a train is follows from the clock alone, so it keeps time while nobody looks. Three trains, one loop of 1.7 km, five stops.
- **Trains never run anybody over.** They brake and sound the horn. If that isn't enough, you're knocked aside. You wake up beside the track or on the platform.
- Going down the stairs costs the police more than half of what they can see, but not all of it: with full cover the chase was over after two seconds.
- The fare line stands seven metres from the stair, so a motorcycle can get round the corner.
- A ladder has to be used once before the map shows it.
- The graffiti is made by `tools/build-graffiti.py`, the sounds by `tools/build-under-sounds.py`.
- Blue lamps mark the niches, as in the real tunnels. Without them nobody could find one in time.
- **The money train** pays about $1,140, between hijacking and the armored car, and rests for 30 minutes.
- In the story the stair is barred, as before.
- Medium at 1080p: 144 fps on the platform, 153 in a train standing at a station, 154 in the tunnel, 78 in the street beside it.
- **The chase camera goes down with a motorcycle** (after 5.1.1): it was kept above the street everywhere, also when the street was the ceiling.
- **Not verified in 4.2.0**: the 135 new lines have no voice yet and show as subtitles. Nobody has listened to the sounds of the motorcycles, the dog and the trains, tried any of it on a gamepad, or played it by hand. The frame rate in a moving train wasn't measured. To try first: a motorcycle down the Mercer Street stairs and through the tunnel, the dog in the truck bed, and the money train.

## 5.0: playing on the local network

- **One owner for everything that moves.** Each PC runs the streets round its own player. A person or vehicle is worked out by one PC and shown on the others. What somebody is about to touch, drive into or fight is handed to their PC first. So the police, fighters and the crowd can go on looking for "the player": whoever they are after owns them.
- **Parked cars are not sent.** Every PC works out the same car for the same place from one number the host gives. A car is only talked about once somebody touches it.
- **Meeting:** when players come together, both streets stay as they are and everybody sees both. The one with the lowest number fills them up from then on. Nothing has to disappear.
- **Cars are shown where they are now**, worked out from where they were a moment ago. People on foot are shown about a tenth of a second late, so that a lost packet doesn't show.
- **A towed car** hangs on the hook on every screen by itself, so it can't lag behind the truck. Whoever sits in it stays there and gets the wheel back when it is let down.
- **The test of the idea (part 1)** passed with two copies on one PC, at 2.5 and at 30 ms each way with 1 percent loss: walking up, riding along, towing with somebody inside, carrying somebody to the other's truck, driving 700 m apart and back. A car driven by the other one is shown about 0.05 to 0.15 m from where it is in town, and 0.3 m at 40 mph. It takes 40 to 130 kbit/s for each player.
- **One wallet and one garage.** Every change to the shared save goes to the host as a package, with what it was before. He says yes to all of it or to nothing, and a no is undone. So the last dollar is spent once, and a car sold by two people is sold once.
- **The host keeps the garage**: Danny, the visitors, the clocks and the police at the door. People in the rooms do the same on every PC without a word about it, because everybody works it out from the same clock.
- **Loose things** (bags, boxes, parts, the wagon) have one owner, like cars. Whoever picks one up has it. If two do so at the same moment, the lower player number keeps it.
- What somebody carries when he leaves lies in the garage.
- **Locked means shut** (also when playing alone): the garage door pushes whatever stands in the doorway to the side it stands on more. A car that can't go that way is pushed the other way, and after 6.5 seconds it is put on a free spot in the yard. Only when Danny drives a car in or out does a locked door open, for him.
- **Danny clears the yard** (also when playing alone): whoever lies tied up there for four seconds is brought into an empty room, or onto the floor of the hall when all rooms are taken. Not while the police are after you, and he waits longer while you stand next to them.
- **No blows or arrests through floors and walls** (also when playing alone): a fist reaches somebody on the same floor with nothing solid in between. Before, only the distance on the map counted, so people in the hall or on the sidewalk could hit Nick in his room.
- **Between two parked cars** (also alone): a fall counts for the height it really was, never for the time spent wedged; and whoever stands where he doesn't fit slips out to the nearest free spot by himself.
- **Going down on the network:** the world goes on for the others. Hold E beside a friend to help them up (40 health), F to carry them, E at a car puts them in, and at the garage they get up by themselves. Left click changes whom you watch. Without the hurt switch, fists push, shots pass by and a friend's car only shoves.
- **Whose badges:** each PC runs the police after its own player; a crime worked out on another PC is reported to the one who did it, also when a witness phones later. Officers of a checkpoint, a raid or the street change over to the PC of whoever they are after. Parking across the nose of a police car that is after somebody gives a warning after 1.5 s and a badge after 5 s.
- **Crimes together.** Whoever starts one runs it on their own PC. Friends who come to the place are in on it by themselves; the pieces of work that are free show up for them as prompts. Each extra player adds a little pay and a little trouble. When the one who started it leaves the game, the job is off; a store that is being robbed is handed on to the next one instead. Two different crimes can run at once, but only one that needs the tow truck, and only one bank and one money train.

  | Crime | What each extra player can do |
  | --- | --- |
  | Tow scam | Tow one of the cars or drive it in, name the price or give the car back at the desk, stand there so that the owner thinks twice |
  | Protection | Take the shops on the other side of the block: knock, take the envelope, put a brick through the window; fight whoever turns up |
  | Insurance | Hit the car too, with their own car or a crowbar; look out for who is watching |
  | Chop shop | Take pieces off the same car at the same time, carry them to the bench, push the empty shell out |
  | Shakedown | Lean on somebody too: one is nice, the other isn't |
  | Rip and run | Hook the cable on while the other sits in the truck, load the goods into a car of their own |
  | Getaway | Sit in the car and shoot at who follows, or drive a second car and block the road |
  | Hijacking | Drive the truck or the car beside it, open the back, carry the goods in |
  | Armored car | Stop it with a second car, pry the doors open while the other keeps the guards busy, take bags |
  | Smuggling | Take part of the load in a second car, so that one checkpoint can't stop all of it; drive ahead and look |
  | The bank | Front: hold the people. Crowd: lock the door, keep hands off the alarm. Vault: keys and lock. Roof: lift the skylight. Truck: bags on, bags thrown at who follows. Everybody carries |
  | Money train | One uncouples the car while the other keeps the guards busy; everybody carries bags |
  | Robbing a store | One holds somebody, the other empties the drawer and the shelves |
  | Pier | One works the crane, the other drives cars into the container, a third keeps the thieves off |

- **Too many people in one place.** Together there is still one crowd and one traffic. When the picture of any of them gets near 60, fewer new cars and people come (down to a bit under half), and more again once there is room. Nobody disappears in view. Alone nothing of this runs.
- **The save is written whole** to a second file and then put in the place of the old one, so a crash or a power cut in the middle leaves the old one.
- **What somebody leaves behind:** everything the player had goes to the host. A person from the rooms goes back into a room, a car on the hook stays on the hook, the crane puts down what it holds, his badges are gone with him.
- **Linux** is built by the same script from the same code. It is a folder to unpack, not an installer: that needs no password and works on every system. It doesn't replace itself, because the folder may belong to somebody else or be on a disk that can't be written; the update page names the file and opens the place to get it.
- **Medium at 1080p with 5.0** (the host's PC, the others on the same one): alone 76, 74 and 70 fps in the yard, the street and at a corner; with one friend beside you 74, 72 and 69; with three friends beside you 72, 71 and 69. The host sends each of them about 18 kbit/s when they are apart and 91 to 149 kbit/s together.
- **An hour each with two, three and four copies** on one PC, all of them doing something else all the time and comparing what they see: differences that turned up were fixed. One 28 minute run with four players and a fifth who is turned away. A checkpoint two PCs put up at the same moment kept two crews; now the lower number's stays.

## 5.1: seven upgrades for the garage

- **Nothing of it is there until it is bought**, and nothing that was there before has moved. Each of the seven is one node of its own that reads its state from the shared save, so on the network every PC shows the same without a message of its own.
- **The tunnel** starts behind a shelf in the new part of the hall, goes down under the house next door and comes out at a steel door in the subway tunnel, 10.4 m below. Neither shelf nor door shuts on anybody. The police learn about the door only by seeing it used; then they stand there for 150 seconds.
- **Bridges**: an officer needs longer over the roofs than through the door, but comes in behind you. Pulled in, nobody comes. One that somebody stands on doesn't move. (after 5.1.1) E reaches 3 m along the lower end, from either roof, and it takes a second and a half; before, there was one spot to stand on and it had to be faced.
- **Lookout**: marks count against the same twelve as the office computer's. Danny lasts 260 seconds of quiet, then he sleeps.
- **Floodlights** blind each officer once, for about five seconds, on the way across the yard. They don't blind you.
- **Antenna**: false calls work 94, 62, 34 and 14 times in a hundred, and are forgotten after eight minutes each.
- **The hangout** takes 62 percent of the free roof. The way from the stairs to both bridges, the ladder and the lookout stays free.
- **The raid switch** hangs on the wall behind the desk, not on the big window. It remembers what both doors, the floodlights and the bridges were like, and restores that. A bridge with somebody on it follows as soon as they are off. Green exit lamps stay lit, and Nick can use a flashlight he never bought. Nobody is locked out: E at the small door always lets a player in.
- **What it does to a raid** (thirteen people in the rooms, nobody helping them): with nothing, or with any of tunnel, bridges pulled in, lookout, antenna and hangout alone, the first are freed after 63 seconds. With the floodlights after 69, with the switch after 86, with all seven after 92, and the raid is over after 136 instead of 89. They still free everybody if you do nothing. The rest is what you do with the time: the antenna warns before it starts, and the tunnel is a way out nobody watches.
- **$14,500** is about an hour and a half of work once the truck is finished (`tools/economy.py`), so no price was moved.
- **Medium at 1080p, garage as full as it gets** (20 cars, 13 people, all furniture, Danny and the dog), before and after buying all seven, floodlights on: hall 80 and 74 fps, upstairs 81 and 77, roof 92 and 80, over the yard 88 and 80, yard 74 and 68, in the tunnel 202. Driving through the city 65, no slower than 4.2.

- **Tests on the finished 5.1.0:** 132 runs alone (all story nights, every older playtest, each upgrade). The failures were two walking faults in the tunnel test itself, corrected since, and `h_load`, which fails the same way in 4.2 and 5.0. Every network test, 14 minutes with four players, and all seven upgrades with two, three and four players on a slow connection, two of them at the same lever and one leaving from inside the tunnel. A copy of a real save from 4.2 opens with everything in it.
- **Known and left:** a car in traffic about 70 m away or more can jump on the screen of whoever isn't running it, at the moment it is handed from one PC to another. In one run somebody who had just joined had such a car 47 m off for a moment, until the hand-over put it right.

- **Cars half taken apart (5.1.1):** the bench only offered the nearest car, so one begun further back could stay out of reach. Now one that was begun comes first, unless it is marked keep. "Give it up" hauls off a car with pieces missing instead of leaving it there. Towed into the yard it can be sold or parted out, and left in the street it is gone once everybody is 120 m away. What is sent away no longer stays for good when somebody stands and looks at it for two minutes.
- **Danny in the yard (5.1.1):** once everybody out there is tied he brings them in from where he stands, instead of going back to his post and out again. Whoever lies in the hall is tied before or after that. They are out for at least 90 seconds, and one trip takes about 40.

### Not verified in 5.0 and 5.1

**Linux (5.1.2)** was built with Godot's official export template and run in a virtual Ubuntu 24.04 on the Windows PC, without a picture: four playtests alone, the saves, the menu entry, and a network game with Linux hosting and Windows joining (39 checks). Nobody has started it on a real Linux PC, and drawing the city on the processor needs more than 12.5 GB of memory, so only the loading screen has been seen. Speed, the picture, real graphics drivers, sound and gamepads there are unknown.

All network tests of 5.0 and 5.1 ran with two to five copies on one Windows PC, with delay, jitter and lost packets added. No two real PCs have been connected. With real people on real PCs, in this order:

1. One hosts, one joins from the list. Does Windows Firewall ask, and does the list find the game? If not, join by address.
2. Walk, talk, and get into the same car: does riding along feel steady?
3. Tow a car with a friend sitting in it. Then race each other through the city.
4. A police chase with both of you wanted, one goes down, the other helps them up.
5. A crime together: first the tow scam, then the armored car, then the bank.
6. Over Wi-Fi instead of cable, and with three and four players for an hour.
7. Somebody closes the game in the middle of something, comes back, and looks whether everything is still there. Then the host does.
8. A Windows PC and a real Linux PC together.

Alone, for 5.1, in this order:

1. Buy the tunnel, go down it with a full wagon, and ride a motorcycle through it.
2. A raid with the raid switch, then one without. Does the dark help you, or only annoy you?
3. The bridges and the lookout: does marking from the roof feel useful?
4. A quiet evening on the roof with Danny and the dog.
5. Listen: the fire, the grill, the lever, the police radio and the 93 new lines. They were checked by a speech recogniser, not by an ear.
6. All of it on a gamepad. No button on a real one was pressed.

## 5.1.3: the ground, people in the road, cars written down twice
- **The ground lies still.** It was one slab of 900 m that moved along with the player, so whatever was more than 450 m off fell, and round the subway stairs it was in the wrong place for a moment after each move. Now it is one slab under the whole city (`City.FLOOR`), and only the holes at the stairs and the tunnel change.
- **Off the road.** Whoever is pushed or frightened into the road goes to the nearest pavement first, not straight to the far corner, and phones the police from there. Round an obstacle they take the side away from the road when there is one.
- **A car stays the same car over LAN.** When the host went more than 245 m away from the garage while a guest was there, the cars came back as new ones and were written down again. The host now finds them in the book (`Share._claim`), and puts back what only a guest could see when the last guest leaves.
- **Saves from 5.0 to 5.1.2 are put right on loading** (`Save._twins`): only a second entry with the same kind, color, seed and dents, whose health was rounded on its way over the network, is taken out.
