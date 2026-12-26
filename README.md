# Dead Hook

A rainy night in New York, sometime in the 1990s. You drive a tow truck on the night shift, your brother owes thirty-six thousand dollars, and the man he owes it to wants a red coupe. That's the first of forty-five nights.

A native game for Windows (Linux is prepared, but not released yet), made with Godot 4.8 (Vulkan). No browser needed.

## Install

Run `DeadHook-Setup-5.1.2.exe` and follow the steps. It adds Dead Hook to the Start menu, with an optional desktop shortcut, and doesn't need administrator rights. Uninstall it from Windows Settings, under Apps.

The game looks on GitHub for a newer version when it starts. If there is one, the title screen says so, and the game downloads it, checks it and installs it when you tell it to. Your saved progress stays. You can turn this off in the settings, or check by hand there.

 Your game settings stay in `%APPDATA%\DeadHook`.

**Linux:** there is no Linux download yet. The code and the export for it are ready, but it has not been built or run on Linux. Once `DeadHook-Linux-<version>.tar.gz` exists: unpack it anywhere and run `./play.sh`. `./add-to-menu.sh` puts it into the applications menu. It needs a 64-bit PC and a graphics card with Vulkan. To update, unpack the new version over the old folder. The save is in `~/.local/share/DeadHook`.

## Two ways to play

- **Story**: forty-five nights in four chapters. Ten to pay Sal, fifteen working for Costa, fifteen to get rid of him, and five to empty his bank. Each night turns on a different job, and halfway through, something goes wrong that nobody mentioned. Every hard part has a checkpoint: lose, and you wake up there with the same car, cargo and passengers. Progress saves at the end of each night, and you can replay any night you've reached. From night 26 the pay goes into your own pocket.
- **Free Roam**: the whole city with nobody calling. Drive any car into the alley by Delancey Auto Glass to sell it, or tow one back to the yard. Let it down there and you choose: keep it, part it out (yourself, or Danny does it) or sell it whole. For $400, the payphone calls off the police.

Eight kinds of crime and smuggling runs are on the map from the start, each with its own marker, and you can switch markers off by kind:

- **Tow scam**: tow legally parked cars, then name a price when the owners turn up.
- **Protection**: collect from the shops of a block, by talking or by breaking something. Blocks you look after keep paying.
- **Insurance**: wreck a car for its owner, make it look like an accident, and walk away unseen.
- **Chop shop**: take a stolen car apart in the garage, down to the bare shell, and sell the pieces: about 30 to 35 of them, from the plates and the radio to the hood, the glass, the engine and the gearbox. Small things go straight to the bench. Stop whenever you like and send the rest away. A car with wheels off can't be driven until they are back on.
- **Rip and run**: pull a cash machine or a store gate out of the wall with the tow truck. Too hard and the cable snaps.
- **Getaway**: drive for three men who all shout different directions.
- **Hijacking**: take a cargo truck. You find out what's in it when you open it.
- **Armored car**: ram it, hook it, bring it home and open it before the police arrive.
- **Smuggling**: a trunk, a van or a box truck full, past the police checkpoints.
- **The bank** (after night 45): look round inside, plan it on the wall in the office (the front door, the roof or the back wall, and what Danny and Ruth do), then come back and do it. Twelve bags at most, carried by hand. Afterward it rests for 45 minutes, and the next time the guards, cameras and lock are different.

- **The money train**: once in a while a yellow car collects the token money in the subway. Get on at one station and deal with two guards, then carry the six bags out or uncouple the car in the tunnel, before the next stop. It rests for 30 minutes.

They pay more the riskier they are, and less each time you repeat one too soon. If you do nothing about it, that wears off.

What the money is for: the garage in the tow yard. Drive up and its door opens. Inside are sixteen numbered spaces: whatever you park in one, or in the aisle between them, is yours and stands there next time you play exactly as you left it: dents, open doors, missing parts, and whatever lies in it. City buses and freight trucks included. The bench sells upgrades for the tow truck (engine, winch, armor, ram bar, and a snatch hook that grabs any car close by, parked, slow, or moving at your pace), a faster workbench, quieter tools, a police scanner that shows patrols and checkpoints on the map, and a second tow truck. The city knows each truck separately, and Danny brings back the one you leave behind. Cars you drive in and park in the tow yard stay there too, up to fourteen of them. Upgrades count in the story as well, and everything is saved.

Other things to do in Free Roam:

- Set a waypoint on the map and follow the arrows on the street.
- Open trunks, hatches, van doors, rear doors and dumpsters. Anyone who is out cold fits in there, and in truck beds, where they pile up as high as the bed allows. Box trucks fill up to the roof (56 people, the big cargo truck 96, or hundreds of things).
- Put people on the seats: two in front on the passenger side, and a pile in the back row. Open up again later and they are still there.
- Pick up trash bags, trash cans, boxes, crates and tires. Load them, or throw them at people and cars. Whoever is out cold can be thrown too, into a truck bed or an open trunk as well.
- At the fight ring you can fight, bet on others, get patched up, drink, ask around, or take on a man with a crowbar.
- City buses stop on every block, and cargo trucks do their rounds.

## Playing with friends on one network

Up to four players, each on their own PC, Windows and Linux mixed. Everybody is Nick. You share one garage, one pile of money and one Danny. It is for Free Roam and everything in it. The forty-five nights stay single player.

**Host:** choose *Host a LAN game* on the title screen, give it a name, and a password if you want one. Your own save is used. A copy of it is put aside before the first time (`progress_before_lan.cfg`).

**Join:** choose *Join a LAN game*. Games on your network show up by themselves. If yours doesn't, type the address the host sees on their screen. Your own save isn't touched.

**If it doesn't connect:**

- Everybody needs the same version of the game and the same network. Guest Wi-Fi often keeps PCs apart.
- The host's firewall has to let the game through: UDP port **24199** for playing, and **24198** for the list of games. When Windows asks the first time, allow private networks. On Linux with ufw: `sudo ufw allow 24198:24199/udp`.

**Good to know:**

- Enter opens the chat. The menu only stops the game for you.
- Get into any free seat of a friend's car, into the bed of the truck, or onto the back of a motorcycle.
- A friend who is down gets up again if you hold E beside them. You can also carry them to a car.
- The police only go after whoever did it. Hurting each other is off until the host turns it on.
- Whoever comes to a crime that a friend has started is in on it, and the parts that are free show up as prompts.
- The host is asked before a car marked "keep" is sold or taken apart, and before anybody spends more than $5,000 at once. The amount can be changed.
- If the host leaves, the game is saved and over for everybody. Anybody else can leave and come back.
- **Demolition derby:** a muddy lot on the map, for one to four players in borrowed cars. The last one moving wins. You can play it alone, too.

## The uniform, the roofs and the pier

- **Pass for a cop** (Free Roam): the uniform is in the laundry cart behind the 7th Precinct, or on an officer who is down. In uniform and in a police car nobody gives you a second look. Turn on the siren behind a car and it pulls over: check the papers, look in the trunk, take the bribe, let them go, or cuff them and put them in the back. Real officers up close wear the act down. Know the sergeant's name and the word of the night.
- **The rooftops**: fire escapes, ladders, planks and stair houses lead up, alleys can be jumped with a run, and a jump that falls short catches the edge. Somebody who is tied can be let down on a rope to Danny. A fall hurts, but never kills.
- **South Pier**: rent a container for 3, 5 or 8 cars, drive them in, shut the doors, and get paid when the ship sails. Each ship asks for three kinds and pays nearly double for them. Ship too much in a row and the price drops for a while. Customs and thieves come by. The crane is yours to use, and anything that rolls off the quay is gone.

## Motorcycles, a dog and the subway

All three are for Free Roam.

**Motorcycles.** A scooter, a courier bike, a cruiser, a sport bike and a police bike stand at curbs and in alleys. Hold E to break the lock, and you're gone in a second. They drive like cars on the same keys, but they lean. Wet paint and metal covers are slippery, and braking hard on them lays the bike down. A hard crash throws you off: it hurts, but never kills. E picks the bike up again.

- They fit through alleys, between cars, through a door (F pushes it open) and down the station stairs.
- Left mouse hits whoever is beside you, with a one-handed weapon if you carry one. F takes a bag in passing.
- Three fit in one garage space. Keep, repair, paint, sell, strip or ship them like cars. The tow truck lifts one, and F behind a truck or a van rolls one in.
- Danny sits behind you and complains. One tied person can lie across the back instead, for everybody to see.
- From two badges on, police riders follow you into alleys.

**The dog.** Once the garage expansion is yours, a wet stray sometimes sits by the yard gate. Give him food on three different nights and he moves in. Name him, pet him, feed him and throw a tire for him. E at the dog shows everything you can do.

- At home he barks before a raid, earlier than the usual warning, and growls at whoever sits in the chair. In a fight he holds one man by the trousers.
- Tell him "Come on" and he follows you, or rides along on a seat or in the truck bed. He stops people who run, finds people and cars you've seen before, and digs through trash.
- Nothing hurts him. If you forget him he sulks, but he never leaves.

**The subway.** Five stations on a loop: Mercer Street, Orchard Avenue, River Road, the docks and Columbia Avenue. The map shows the line and when the next train comes. Below the street, M opens a map of the subway instead: where you are, the trains, the next one at each station, and where to get off for your marker. V goes back and forth between that and the city.

- A token costs $1 at the booth. Put it in with E, or jump the turnstile with Space. In uniform nobody stops you. Push the service gate if you're carrying somebody or riding a motorcycle.
- The tunnels can be walked from end to end. When you hear a train, step into a niche: a blue lamp marks each one. Trains brake for you, but one can still knock you aside.
- Ladders lead up to the street. One comes out in the alley by the tow yard. A ladder shows on the map once you've used it.
- The police lose sight of you at the stairs, search the platform and wait at the other exits. If a train leaves with you on it and none of them, you're away.
- There are pickpockets, a busker, a preacher, a man who plays chess for money, a lost briefcase, and a station that closed long ago.

## The rest of the garage

In Free Roam, the rest of the garage's building is for sale for $5,000: at the shutter inside the hall, or on the garage page. Downstairs that adds four spaces for vehicles and shelves for stolen goods. Upstairs are the holding rooms, a chair under a lamp, and a place for Nick to live.

- **Take people**: come up behind somebody and hold E, then keep holding to tie them up. There is always rope, so there is no limit. Somebody tied is carried, thrown and loaded like anybody out cold, but is much quieter. A tarp hides whoever is in an open truck bed, until it blows off at high speed. If a witness sees any of it, that's a crime.
- **Take a hostage**: grab somebody, and once you have them, let go of E. They walk in front of you, and nobody on that side shoots, hits or arrests you, but your back is open. Now and then they try to pull loose: press E in time. Letting them go in front of the police gives you a few seconds' head start. Free Roam only, like the rest of it.
- **Keep them**: thirteen rooms, all open from the start. The board by the stairs says who is where and what they may still know. Feed them now and then. Nobody escapes from a room.
- **Give them back**: press F at somebody, or use the board or the phone. A cab takes them home for $40, one at a time or all at once. The board shows what each person is worth, and sends Danny to put everybody who lies tied up in the building into the empty rooms. Somebody can pick them up in your yard for less money and no risk, or you take them across town for the full price, which may be a trap.
- **The garage door** opens by itself. The lever on the inside, between it and the small door, is on F and keeps it open (amber lamp) or locks it (red lamp), whoever walks or drives up.
- **The wagon** stands by the bench downstairs. Pile up to thirteen people on it, press E at either end to pull it along, and E again to let go. To go back the way you came, walk past it. It rides the elevator: F calls it or sends it, whatever you have in your hands.
- **Ask them**: take somebody to the chair and talk, bluff, threaten, wait, break something or offer a deal. Everybody has a nerve, some money, a secret and a tell. Too little and they stall, too much and they lie. Some have friends who pay to have them back, and some of those meetings are a trap.
- **Mind the noise**: missing people and noise bring patrols, then a raid, with plenty of warning. The roof is the way out, with a ladder down to the yard. Knock out all four officers and nobody is freed. Otherwise the police free everybody, but your weapons, the safe, vehicles and upgrades stay.
- **Fix it up**: twenty-four things to buy, from better light to a freight elevator and a neon sign. Each shows up at once. The computer in the office ($2,500) finds where any type of car is parked and marks up to twelve of them on your map. One of them is Danny, who stands by the small door. Talk to him, pick who goes back, and he brings them all down to the yard and collects the money. He also puts loose people in rooms. Ask him along and he rides with you: stop near anybody you knocked out, and he ties them up and loads them. When there is a fight at the garage, he ties up whoever you put down, and brings in anybody who lies in the yard.
- **Danny works, too**: on his page, under Work, you give him a list. He takes up to eight cars apart one after another, brings every piece to your bench and has the rest hauled away. He repairs, washes and paints cars, changes plates, feeds the people upstairs, sells the parts, buys rounds, food and tarps up to a limit you set, fetches a car you left somewhere with the second tow truck, and drives one to the docks into your container. A fight, people you send him for and riding along come first; then he goes back to the same car. Two standing orders: take apart whatever you park in the spaces you choose, and sell the parts when there are many. He never touches your trucks or a car marked "keep" (on the garage page, or press F in front of the car), and he asks before he cuts one that is valuable, repaired or painted. He keeps 13%, is slower than you, and gets better at each kind of work. His list, half finished cars included, is saved.
- **Weapons**: the crowbar plus up to three more, from knuckles to a sledgehammer, and three guns. One hit from any gun knocks somebody out. Guns are loud: every shot that is heard brings two badges. Nick carries 60 shots at most, or 120 with a shell belt.

**Hold up a store** (Free Roam): walk in and point a weapon at whoever is behind the counter. Hold E to empty the register, or press F to get them out from behind it and take them hostage. Each store is different: the diner has customers with wallets and a cook who objects, the clothing store has something else to wear on the way out, the pawnshop locks its door, nobody at the Rookery calls the police but nobody sits still either, and the man in the gun store has a gun. A store you robbed won't serve you until the next night.

**Standoffs**: when the police stand in front of you and your hostage, one of them picks up a megaphone. Ask for a clear road, ask for time (twice at most), or let the hostage walk out. In a store there is a clock, and when it runs out they come in. If you get the road, let the hostage go within a minute, and you have twenty seconds before anyone looks for you.

**Cameras**: the monitors on the office wall show nine views, five of them outside. Press E to watch one full screen. During a raid they show where the police are.

Five places have an inside, each marked on the map: the Blue Comet Diner, The Rookery (a bar), the pawnshop, a clothing store, and the Suds-O-Mat, whose back room sells guns. Between them and the food carts there are more than a hundred things to buy: meals, first aid, shoes, a vest, lockpicks, a flashlight (L), clothes, weapons, junk for the truck and furniture for upstairs. What you carry is in your pockets: press G.

Twenty-one regulars live in the city, with homes, jobs, habits and friends. Follow one and the planning wall in the office fills with what you've seen. The wall also lists tips and work with their pay and distance. Press E at it, pick one, and it tells you where, how much and how, and blue arrows on the street lead you there.

After each night a newspaper reports what you really did.

## Seven more for the garage

On the garage page, Free Roam only. All seven cost $14,500, and there is no trace of one until you buy it.

- **Secret tunnel** ($6,500): a shelf in the new part of the hall swings aside (E), and a ramp goes down to a door in the subway tunnel. On foot, with the wagon, on a motorcycle, or with Danny and a line of people. The police don't know the door until they see you use it; then they stand there for a while. A lever on the inside locks it.
- **Bridges** ($900): a steel stairway to the roof next door and planks across the alley. E pulls one in or puts it out, from anywhere beside its lower end or from the roof on the other side. In a raid, officers come over one you left out.
- **Lookout post** ($700): binoculars on the roof. E on somebody marks them, and they stay on your map while they move. Danny can keep watch and calls out patrols, until he falls asleep.
- **Floodlights** ($1,100): four on the edge of the roof, with a switch by the roof door and one by the small door. Officers who storm the yard see nothing for about five seconds. They can be shot out ($45 to mend), and light all night annoys the neighbors.
- **Radio antenna** ($1,800, needs the office computer): the police radio, with a map, and a warning before a raid. You can also call something in yourself to send patrols elsewhere. They believe it less each time.
- **Roof hangout** ($1,300): twelve seats, a fire, a grill, a radio and lights. A hot dog off the grill heals you, people talk by the fire, and Danny and the dog come up on quiet evenings.
- **Raid switch** ($2,200): a big lever on the office wall under a cover. One pull locks both doors, puts out every light, turns the floodlights on, opens the shelf, pulls the bridges in and calls Danny off work: whatever of it you have. In the dark the police need longer. Pull again and everything is as it was.

## Police, Costa and the street

- One badge brings marked cars, two add unmarked cars and roadblocks, and three add a heavy truck that comes head-on.
- To hide, stop in an alley or yard and turn the headlights off, switch to another car while nobody is looking, or take the plates off a parked car (hold F behind it) and fit them to yours.
- The city remembers the tow truck. The more you do in it, the more people get out of the way or call the police, and now and then somebody shouts. Other plates or new paint help, and it fades with time.
- On some nights and corners the police run checkpoints. Out-cold passengers, hot plates and marked goods give you away; a closed trunk helps.
- People who are out cold wake up after a while. In a closed trunk they knock.
- After night 6, Costa sends two men with crowbars after you. He leaves you alone while you work for him, nights 13 to 24, and comes back harder after that.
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
| Jump | Space | A |
| Punch; keep clicking for a run of punches, elbows, knees and kicks | Left mouse | RT |
| Open or shut a car door or trunk: point at its handle, which lights up, and click | Left mouse | RT |
| Heavy hit, breaks a guard | Hold left mouse, then let go | Hold RT, then let go |
| Block, or counter just before a blow lands | Right mouse | LT |
| Crowbar out or away (you always have it; also opens cars faster) | X | D-pad down |
| Next weapon | Mouse wheel | |
| Pick a weapon from the wheel | Hold X, point, let go | Hold D-pad down, right stick, let go |
| Places on the map | Tab, with the map open | LB / RB |
| In a standoff: ask for the road / for time | 1 / 2 | LB / RB |
| In a standoff: let the hostage go | F | X |
| Guns: aim / fire / reload | Right mouse / left mouse / R | LT / RT / D-pad right |
| Grab somebody from behind, then tie them (keep holding) | Hold E | Hold Y |
| Take a hostage: grab somebody, and let go of the button once you're tying them | Hold E, let go | Hold Y, let go |
| With a hostage: tie them / let them go / knock them out | Hold E / F / left mouse | Hold Y / X / RT |
| Tie somebody who is out cold | Hold E | Hold Y |
| On the chair: choose what to say | 1 to 6, or W and S, then E | Left stick, then Y |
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
| Police car: headlights, then blue lights and siren, then off | L | D-pad left |
| On a roof: jump, climb down backward | Space, hold S at the edge | A, hold the left stick back |
| Motorcycle: lift the front wheel / slide the back out | Shift / Space while steering | Left stick click / A while steering |
| Motorcycle: hit whoever is beside you / grab a bag, push a door, roll it into a truck | Left mouse / F | RT / X |
| Subway: buy or use a token, climb over, use a ladder | E | Y |
| Subway: jump the turnstile | Space | A |
| Money train: kick the door in, uncouple the car | F | X |
| City map | M | D-pad up |
| Fold the list beside the map away | H, with the map open | Y |
| Headlights on or off | L | D-pad left |
| Horn | H | B |
| Camera on foot: first person, behind, over the shoulder | 1 to 3, or C for the next | View |
| Camera in a car: chase, far chase, driver, hood, bumper, wheel | 1 to 6, or C for the next | View |
| Radio | R | D-pad right |
| Look back | Q | Right stick click |
| Pause | Esc | Start |

Graphics presets (Low, Medium, High), full screen, vsync and volume are in Settings.

## Working on it

The engine lives in `.engine/` and is not in git: put `Godot_v4.8-stable_win64.exe` and its `_console.exe` there, and the release templates at `.engine/tpl/windows_release_x86_64.exe` and `.engine/tpl/linux_release.x86_64`. All come from the official Godot 4.8 downloads.

Run these in Git Bash. They all run off-screen.

- `tools/check.sh` checks every script for errors
- `tools/play.sh opening brawl chase` runs scripted playtests side by side
- `tools/shots.sh 2` renders the 8 fixed viewpoints on High
- `tools/export.sh` builds the game for both systems from the same code: `build/DeadHook.exe` and `build/DeadHook-Linux-<version>.tar.gz`. `tools/export.sh windows` or `linux` builds one. A system without its template is left out, and it says so
- `tools/installer.sh` packs that into `build/DeadHook-Setup-<version>.exe` (needs [Inno Setup 6](https://jrsoftware.org/isinfo.php))

See [DECISIONS.md](DECISIONS.md) for design choices and measurements, and [ASSETS.md](ASSETS.md) for sources and licences.
