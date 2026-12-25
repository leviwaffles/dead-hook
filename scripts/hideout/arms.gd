class_name Arms extends Node
## What the player fights with besides fists and the crowbar. The crowbar is always there. Three more fit: one big, one small, and one more.
## Guns are loud and slow, and 60 shots is all anybody can carry, over every gun together, or 120 with a shell belt.
## time and hit are in seconds, hurt is a factor on a blow, far is how far off it lands, size decides what fits, two is where the left hand goes.
const LIST := {
	"crowbar": {"name": "Crowbar", "size": "", "hit": 0.23, "time": 0.62, "hurt": 1.75, "far": 2.05, "tire": 0.09, "open": 1.0},
	"knuckles": {"name": "Brass knuckles", "size": "small", "price": 60, "hit": 0.15, "time": 0.40, "hurt": 1.30, "far": 1.75, "tire": 0.045, "open": 2.1, "about": "Fast, and nobody sees them"},
	"iron": {"name": "Tire iron", "size": "small", "price": 80, "hit": 0.18, "time": 0.47, "hurt": 1.45, "far": 1.95, "tire": 0.07, "open": 0.6, "about": "Quick. Cars open for it"},
	"bat": {"name": "Baseball bat", "size": "big", "price": 90, "hit": 0.29, "time": 0.72, "hurt": 1.85, "far": 2.25, "tire": 0.10, "open": 1.4, "life": 45, "two": Vector3(0, -0.10, 0), "about": "Sends them backwards. Wood breaks"},
	"chain": {"name": "Tow chain", "size": "big", "price": 140, "hit": 0.40, "time": 1.10, "hurt": 1.25, "far": 3.1, "tire": 0.13, "open": 1.6, "about": "Hits everybody in front. Then you wait"},
	"sledge": {"name": "Sledgehammer", "size": "big", "price": 220, "hit": 0.56, "time": 1.35, "hurt": 3.2, "far": 2.15, "tire": 0.22, "open": 0.5, "two": Vector3(0, -0.34, 0), "about": "No guard holds against it, and few gates"},
	"pan": {"like": "iron", "name": "Frying pan", "size": "small", "price": 45, "hit": 0.20, "time": 0.52, "hurt": 1.40, "far": 1.85, "tire": 0.07, "open": 1.9, "about": "Cast iron. You hear it before you feel it"},
	"stick": {"like": "iron", "name": "Nightstick", "size": "small", "price": 95, "hit": 0.16, "time": 0.42, "hurt": 1.40, "far": 2.05, "tire": 0.055, "open": 1.8, "about": "Fast. Don't ask whose it was"},
	"wrench": {"like": "iron", "name": "Pipe wrench", "size": "small", "price": 130, "hit": 0.23, "time": 0.58, "hurt": 1.75, "far": 1.95, "tire": 0.09, "open": 0.9, "about": "Slower than a tire iron, and worse news"},
	"club": {"like": "bat", "name": "Golf club", "size": "big", "price": 70, "hit": 0.27, "time": 0.70, "hurt": 1.60, "far": 2.50, "tire": 0.09, "open": 1.6, "life": 30, "two": Vector3(0, -0.10, 0), "about": "Long reach. The shaft won't last"},
	"hockey": {"like": "bat", "name": "Hockey stick", "size": "big", "price": 75, "hit": 0.28, "time": 0.70, "hurt": 1.70, "far": 2.45, "tire": 0.10, "open": 1.6, "life": 40, "two": Vector3(0, -0.22, 0), "about": "Two minutes for this, at least"},
	"shovel": {"like": "bat", "name": "Shovel", "size": "big", "price": 130, "hit": 0.36, "time": 0.92, "hurt": 2.25, "far": 2.40, "tire": 0.14, "open": 1.2, "two": Vector3(0, -0.24, 0), "about": "Slow, flat and very loud"},
	"metal": {"like": "bat", "name": "Aluminum bat", "size": "big", "price": 260, "hit": 0.27, "time": 0.68, "hurt": 1.85, "far": 2.25, "tire": 0.09, "open": 1.4, "two": Vector3(0, -0.10, 0), "about": "The one that never breaks"},
	"revolver": {"name": "Revolver", "size": "small", "price": 600, "gun": true, "holds": 5, "gap": 0.55, "load": 3.4, "hurt": 40.0, "good": 22.0, "gone": 60.0, "sway": 0.017, "kick": 0.075, "two": Vector3(0.015, -0.035, 0.0), "shot": 4, "about": "Five shots, then a long wait"},
	"pump": {"name": "Pump shotgun", "size": "big", "price": 1100, "gun": true, "holds": 3, "gap": 1.05, "load": 0.95, "each": true, "hurt": 95.0, "good": 5.0, "gone": 14.0, "sway": 0.022, "kick": 0.15, "wide": 0.075, "two": Vector3(0, 0.035, -0.40), "shot": 7, "about": "Three shells. Useless across the street"},
	"beanbag": {"name": "Beanbag shotgun", "size": "big", "price": 900, "gun": true, "holds": 3, "gap": 1.05, "load": 0.95, "each": true, "hurt": 62.0, "good": 24.0, "gone": 40.0, "sway": 0.019, "kick": 0.11, "wide": 0.02, "two": Vector3(0, 0.035, -0.40), "shot": 5, "about": "Puts them to sleep from further off"},
}
const MOST := 60
const BELT := 120                          # with the shell belt
## Some are swung like another one: the blows, the stance and what they do to people are the same.
static func form(id: String) -> String:
	return LIST[id].get("like", id) if LIST.has(id) else id


static func most() -> int:
	return BELT if Goods.has("shells") else MOST


const LEVELS := 2                          # how often the workbench can make one better
## Blows of their own. R is the hand on it, S the way it points: right, up, ahead. See Brawler.
const MOVES := {
	"knuckles": [[.30, {"hip": -.50, "chest": -.30, "drop": .20, "lean": .24, "side": .05, "tilt": -.10, "R": Vector3(.30, 1.12, .20)}], [.5, {"hip": .36, "chest": .46, "drop": .10, "fwd": .16, "lean": .10, "heel": .7, "R": Vector3(.04, 1.42, .66), "wide": .45, "under": .35, "fl": .36}], [.64, {"hip": .44, "chest": .56, "drop": .09, "fwd": .16, "heel": .7, "R": Vector3(-.10, 1.56, .54), "wide": .5, "under": .35, "fl": .36}]],
	"knuckles2": [[.26, {"hip": .30, "chest": .50, "drop": .12, "fwd": .04, "R": Vector3(-.20, 1.42, .26), "wide": 1.}], [.5, {"hip": -.45, "chest": -.40, "drop": .10, "fwd": .16, "lean": .08, "R": Vector3(.12, 1.52, .72), "wide": .8, "fl": .34}], [.66, {"hip": -.62, "chest": -.58, "drop": .10, "fwd": .14, "R": Vector3(.40, 1.46, .46), "wide": .9, "fl": .34}]],
	"iron": [[.30, {"hip": -.45, "chest": -.36, "drop": .08, "fwd": .0, "lean": .04, "R": Vector3(.26, 1.66, .10), "S": Vector3(.12, .62, -.75)}], [.5, {"hip": .22, "chest": .34, "drop": .12, "fwd": .16, "lean": .22, "heel": .5, "R": Vector3(.05, 1.46, .72), "S": Vector3(-.12, .55, .80), "fl": .34}], [.62, {"hip": .30, "chest": .46, "drop": .14, "fwd": .16, "lean": .28, "heel": .5, "R": Vector3(-.10, 1.18, .58), "S": Vector3(-.25, -.10, .95), "fl": .34}]],
	"iron2": [[.28, {"hip": .18, "chest": .42, "drop": .16, "lean": .16, "R": Vector3(-.24, 1.16, .26), "S": Vector3(-.75, -.10, .35)}], [.5, {"hip": -.30, "chest": -.25, "drop": .08, "fwd": .16, "lean": .08, "R": Vector3(.10, 1.50, .70), "S": Vector3(.30, .62, .70), "fl": .36}], [.64, {"hip": -.45, "chest": -.45, "drop": .06, "fwd": .14, "R": Vector3(.38, 1.62, .38), "S": Vector3(.72, .66, .05), "fl": .36}]],
	"bat": [[.30, {"hip": -.95, "chest": -.75, "fwd": -.10, "drop": .13, "lean": .06, "tilt": -.08, "R": Vector3(.30, 1.46, .04), "S": Vector3(.12, .88, -.42)}], [.5, {"hip": .45, "chest": .50, "fwd": .22, "drop": .14, "lean": .20, "heel": .9, "R": Vector3(.0, 1.26, .60), "S": Vector3(-.30, .16, .92), "fl": .46}], [.68, {"hip": .85, "chest": .98, "fwd": .24, "drop": .12, "lean": .12, "tilt": .08, "heel": 1., "R": Vector3(-.36, 1.42, .28), "S": Vector3(-.80, .50, -.35), "fl": .46}]],
	"bat2": [[.30, {"hip": .60, "chest": .85, "fwd": .02, "drop": .13, "lean": .10, "R": Vector3(-.28, 1.44, .18), "S": Vector3(-.40, .84, -.35)}], [.5, {"hip": -.40, "chest": -.35, "fwd": .22, "drop": .14, "lean": .18, "R": Vector3(.06, 1.24, .60), "S": Vector3(.32, .10, .92), "fl": .44}], [.68, {"hip": -.85, "chest": -.80, "fwd": .20, "drop": .10, "lean": .08, "R": Vector3(.38, 1.46, .24), "S": Vector3(.80, .52, -.30), "fl": .44}]],
	"chain": [[.14, {"hip": -.60, "chest": -.50, "drop": .08, "lean": -.04, "R": Vector3(.38, 1.60, -.04), "S": Vector3(.50, .10, -.85)}], [.32, {"hip": -.20, "chest": .30, "drop": .08, "lean": -.06, "R": Vector3(-.06, 1.94, .06), "S": Vector3(-.90, .15, .10)}], [.5, {"hip": .20, "chest": .30, "drop": .15, "fwd": .20, "lean": .24, "heel": .8, "R": Vector3(.18, 1.46, .66), "S": Vector3(.10, .05, 1.), "fl": .46}], [.70, {"hip": .75, "chest": 1.05, "drop": .20, "fwd": .20, "lean": .38, "tilt": .16, "heel": .9, "R": Vector3(-.44, 1.10, .34), "S": Vector3(-.90, -.25, .10), "fl": .46}]],
	"chain2": [[.30, {"hip": .55, "chest": .95, "drop": .14, "lean": .14, "R": Vector3(-.42, 1.44, .08), "S": Vector3(-.70, .20, -.65)}], [.5, {"hip": -.30, "chest": -.20, "drop": .13, "fwd": .20, "lean": .18, "R": Vector3(-.02, 1.40, .68), "S": Vector3(-.10, .05, 1.), "fl": .44}], [.72, {"hip": -.85, "chest": -.95, "drop": .15, "fwd": .16, "lean": .10, "R": Vector3(.50, 1.30, .14), "S": Vector3(.85, .0, -.40), "fl": .44}]],
	"sledge": [[.30, {"hip": -.40, "chest": -.25, "fwd": -.08, "drop": .02, "lean": -.22, "R": Vector3(.16, 1.88, -.02), "S": Vector3(.05, .50, -.86)}], [.5, {"hip": .10, "chest": .16, "fwd": .22, "drop": .24, "lean": .52, "heel": .8, "R": Vector3(.02, 1.18, .62), "S": Vector3(.0, .12, 1.), "fl": .50}], [.70, {"hip": .12, "chest": .20, "fwd": .20, "drop": .32, "lean": .72, "heel": .8, "R": Vector3(.0, .74, .50), "S": Vector3(.0, -.45, .88), "fl": .50}]],
	"sledge2": [[.32, {"hip": -1.05, "chest": -.95, "fwd": -.10, "drop": .20, "lean": .16, "tilt": -.12, "R": Vector3(.40, 1.06, -.06), "S": Vector3(.80, .10, -.55)}], [.5, {"hip": .40, "chest": .50, "fwd": .24, "drop": .22, "lean": .26, "heel": 1., "R": Vector3(.02, 1.10, .60), "S": Vector3(-.10, .12, 1.), "fl": .50}], [.72, {"hip": 1.0, "chest": 1.2, "fwd": .22, "drop": .16, "lean": .16, "tilt": .14, "heel": 1., "R": Vector3(-.42, 1.30, .22), "S": Vector3(-.88, .35, -.25), "fl": .50}]],
}
## How each is held: ready for a fight, behind it as a guard, and carried along.
const HOLD := {
	"iron": [[Vector3(.18, 1.40, .32), Vector3(.05, .92, .35)], [Vector3(.02, 1.52, .36), Vector3(-.85, .45, .10)], [Vector3(.27, 1.06, .20), Vector3(-.10, .30, .95)]],
	"bat": [[Vector3(.24, 1.36, .16), Vector3(.10, .95, -.25)], [Vector3(.16, 1.46, .36), Vector3(-.92, .35, .12)], [Vector3(.24, 1.16, .26), Vector3(.18, .92, -.30)]],
	"chain": [[Vector3(.26, 1.36, .24), Vector3(.10, -1., .10)], [Vector3(.08, 1.56, .34), Vector3(-.60, -.70, .20)], [Vector3(.28, 1.04, .22), Vector3(.0, -1., .0)]],
	"sledge": [[Vector3(.20, 1.24, .30), Vector3(-.22, .88, .30)], [Vector3(.14, 1.40, .36), Vector3(-.90, .40, .10)], [Vector3(.20, 1.12, .30), Vector3(-.42, .85, .20)]],
	"revolver": [[Vector3(.10, 1.40, .50), Vector3.UP], [Vector3(.02, 1.50, .56), Vector3.UP], [Vector3(.20, 1.16, .30), Vector3(0, .80, .60)]],
	"pump": [[Vector3(.17, 1.30, .14), Vector3.UP], [Vector3(.08, 1.46, .16), Vector3.UP], [Vector3(.20, 1.10, .16), Vector3(-.10, .85, -.35)]],
	"beanbag": [[Vector3(.17, 1.30, .14), Vector3.UP], [Vector3(.08, 1.46, .16), Vector3.UP], [Vector3(.20, 1.10, .16), Vector3(-.10, .85, -.35)]],
}
const SEEN := {"bat": [Vector3(.25, 1.33, .46), Vector3(-.16, .92, .20)], "chain": [Vector3(.11, 1.70, .50), Vector3(.0, -1., .25)]}
## What a blow does to whoever gets it: twist and pitch of the body, how hard it throws, and how long until they are themselves again.
const TAKES := {
	"knuckles": [1.3, -.7, 2.4, .40], "knuckles2": [-1.7, -.2, 2.2, .40], "iron": [-1.2, -.6, 2.4, .42], "iron2": [1.4, -1.0, 2.6, .42], "bat": [2.4, -.3, 6.8, .70], "bat2": [-2.4, -.3, 6.4, .70],
	"chain": [2.8, .7, 3.2, .75], "chain2": [-2.6, .5, 3.2, .75], "sledge": [.2, 1.9, 5.4, 1.30], "sledge2": [2.9, .5, 8.0, 1.30], "shot": [.6, -1.1, 4.4, .90],
}
const FALLS := {"bat": [120., 90., 40.], "bat2": [120., -90., 40.], "chain": [40., 150., 10.], "chain2": [40., -150., 10.], "sledge": [70., 0., -60.], "sledge2": [150., 110., 30.], "shot": [130., 20., 25.]}
var p: Player
var last := "crowbar"
var aim := Vector2.ZERO                    # how far off the middle it points, in radians
var steady := 0.0                          # 0 from the hip, 1 along the barrel
var cool := 0.0
var loading := 0.0
var kick := 0.0
var held := 0.0                            # the key that changes weapons
var wheel := false                         # everything on the player is laid out in a ring: see WeaponWheel
var pick := ""                             # what is pointed at there
var point := Vector2.ZERO
var turn := 0                              # the mouse wheel, since the last frame
var seen := 0.0
var glance := 0.0
var clock := 0.0
var busy := 0.0                            # how far the blow has taken over from the way it is held
var shown := ""                            # what the screen says about it, and for how long
var show_for := 0.0


func _init(player: Player) -> void:
	p = player


# ---------------------------------------------------------------- what is owned

## Weapons belong to the player, not to the warehouse: a warehouse lent for one night has none.
static func own() -> Dictionary:
	var d := Save.house
	for q: String in ["arms", "carry", "shots", "stock", "gear"]:
		if not d.has(q):
			d[q] = Hideout.FRESH[q].duplicate(true)
	return d


static func has(id: String) -> bool:
	return id == "crowbar" or id in own().arms


static func gun(id: String) -> bool:
	return LIST.has(id) and LIST[id].has("gun")


static func level(id: String) -> int:
	return int(own().gear.get(id, {}).get("level", 0))


static func worn(id: String) -> int:
	return int(own().gear.get(id, {}).get("worn", 0))


static func _gear(id: String) -> Dictionary:
	var g: Dictionary = own().gear
	if not g.has(id):
		g[id] = {"level": 0, "worn": 0, "in": 0}
	return g[id]


## Everything on the player, loaded or loose, for all guns together.
static func shots() -> int:
	var n := 0
	for id: String in own().shots:
		n += int(own().shots[id])
	return n


static func loaded(id: String) -> int:
	return mini(int(_gear(id).get("in", 0)), int(own().shots.get(id, 0)))


static func fits(id: String) -> bool:
	var c: Array = own().carry
	return id not in c and c.size() < 3 and c.filter(func(q: String) -> bool: return LIST[q].size == LIST[id].size).size() < 2


static func give(id: String) -> void:
	var d := own()
	if id not in d.arms:
		d.arms.append(id)
	if fits(id):
		d.carry.append(id)
	Save.keep()


static func take_shots(id: String, n: int) -> int:
	var d := own()
	var got := clampi(mini(n, most() - shots()), 0, int(d.stock.get(id, 0)))
	d.stock[id] = int(d.stock.get(id, 0)) - got
	d.shots[id] = int(d.shots.get(id, 0)) + got
	Save.keep()
	return got


# ---------------------------------------------------------------- in the hand

## What there is to choose from, nothing at all included.
static func slots() -> Array:
	return ["crowbar"] + own().carry.filter(func(q: String) -> bool: return LIST.has(q)) + [""]


func _next(way: int) -> void:
	var all := slots()
	all.erase("")
	var i := all.find(p.weapon if p.weapon != "" else last)
	p.draw(all[posmod(i + (way if p.weapon != "" else 0), all.size())])


func _input(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.pressed and p.state == Player.State.FOOT and Game.playing():
		if e.button_index == MOUSE_BUTTON_WHEEL_UP:
			turn = -1
		elif e.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			turn = 1


## Something else is in the hand now.
func changed(id: String) -> void:
	if id != "":
		last = id
	loading = 0.0
	cool = 0.25
	steady = 0.0
	if id != "" and not own().carry.is_empty():
		shown = LIST[id].name
		show_for = 2.4


func _open_wheel(on: bool) -> void:
	if wheel == on:
		return
	wheel = on
	Game.slow_hand = on
	point = Vector2.ZERO
	pick = p.weapon
	Sfx.ui("ui", -16.0, 1.3 if on else 1.1)
	if on:
		Hints.done("wheel")


## The mouse moves what is pointed at while the wheel is open, not the head.
func steer(by: Vector2) -> void:
	point = (point + Vector2(-by.x, -by.y) * 5.5).limit_length(1.0)


func _aim_wheel() -> void:
	var pad := Input.get_vector("look_l", "look_r", "look_u", "look_d")
	if pad.length() > 0.5:
		point = pad.limit_length(1.0)
	if point.length() < 0.4:
		return
	var all := slots()
	var to: String = all[posmod(roundi((point.angle() + PI * 0.5) / (TAU / all.size())), all.size())]
	if to != pick:
		pick = to
		Sfx.ui("ui", -20.0, 1.6)


## One tap brings out the last one or puts it away. Held down, everything he has is laid out to choose from. The mouse wheel takes the next.
func choose(dt: float) -> void:
	show_for = maxf(0.0, show_for - dt)
	if not p.can_act() or p.action != "" or p.haul.who or p.haul.thing or p.grab.stage != "":
		turn = 0
		held = 0.0
		_open_wheel(false)
		return
	if turn != 0:
		_next(turn)
		turn = 0
	if Input.is_action_just_pressed("weapon"):
		held = 0.001
	elif held > 0.0:
		held += dt / maxf(0.05, Engine.time_scale)
		if Input.is_action_pressed("weapon"):
			if held > 0.22:
				_open_wheel(true)
				_aim_wheel()
			return
		if wheel:
			var to := pick
			_open_wheel(false)
			if to != p.weapon:
				p.draw(to)
		else:
			p.draw("" if p.weapon != "" else last if last == "crowbar" or last in own().carry else "crowbar")
		held = 0.0


## The gun, once a frame. True while one is in the hand, so nothing else is thrown.
func run(dt: float) -> bool:
	clock += dt
	cool = maxf(0.0, cool - dt)
	kick = move_toward(kick, 0.0, dt * 4.0)
	_suspicion(dt)
	if not gun(p.weapon):
		return false
	var g: Dictionary = LIST[p.weapon]
	p.blocking = false
	p.combat = maxf(p.combat, 0.4)
	steady = move_toward(steady, 1.0 if p.can_act() and Input.is_action_pressed("block") and loading <= 0.0 else 0.0, dt * 5.0)
	# out of breath, hurt or on the move, it points everywhere
	var bad: float = float(g.sway) * (1.0 - 0.18 * level(p.weapon)) * (1.0 + (1.0 - p.hp / 100.0) * 1.6 + (1.0 - p.stamina) * 1.8 + minf(1.6, Vector3(p.velocity.x, 0, p.velocity.z).length() * 0.35)) * lerpf(1.7, 1.0, steady)
	aim = Vector2(sin(clock * 1.7) + sin(clock * 2.9 + 1.0) * 0.6, sin(clock * 2.3 + 0.5) + sin(clock * 1.1) * 0.7) * bad * 0.62 + Vector2(0, -kick * 0.6)
	if loading > 0.0:
		loading -= dt
		if loading <= 0.0:
			_loaded(g)
	if not p.can_act():
		return true
	if Input.is_action_just_pressed("reload"):
		reload()
	if Input.is_action_just_pressed("shove") and not p.had_f:
		return false # a shove still works
	if Input.is_action_just_pressed("punch") and not p.click_used:
		pull()
	return p.action == ""


func reload() -> void:
	var id := p.weapon
	if not gun(id) or loading > 0.0 or loaded(id) >= int(LIST[id].holds) + (0 if id == "revolver" else level(id)):
		return
	if int(own().shots.get(id, 0)) <= loaded(id):
		Game.notice.emit("That was the last of it. There's more in the weapons room" if int(own().stock.get(id, 0)) > 0 else "Nothing left for this one")
		return
	loading = float(LIST[id].load) * (1.0 - 0.12 * level(id)) * (0.5 if id == "revolver" and Goods.has("loader") else 1.0)
	Sfx.at("gun_open", p.global_position, -10.0, 1.0, 4.0)


func _loaded(g: Dictionary) -> void:
	var id := p.weapon
	var e := _gear(id)
	var room := int(g.holds) + (0 if id == "revolver" else level(id))
	var have := int(own().shots.get(id, 0))
	e["in"] = mini(have, loaded(id) + 1 if g.has("each") else room)
	Sfx.at("gun_load", p.global_position, -10.0, randf_range(0.95, 1.05), 4.0)
	if g.has("each") and loaded(id) < mini(room, have): # shell after shell, until it is full or wanted
		loading = float(g.load) * (1.0 - 0.12 * level(id))


func pull() -> void:
	var id := p.weapon
	var g: Dictionary = LIST[id]
	if cool > 0.0 or (loading > 0.0 and not g.has("each")):
		return
	loading = 0.0
	if loaded(id) <= 0:
		cool = 0.3
		Sfx.at("gun_dry", p.global_position, -8.0, 1.0, 4.0)
		reload()
		return
	var e := _gear(id)
	e["in"] = loaded(id) - 1
	own().shots[id] = int(own().shots[id]) - 1
	cool = float(g.gap)
	var b := p.cam.eye.basis if not p.cam.outside() else p.cam.global_basis
	var from := p.cam.eye.origin
	var way := (b * Basis.from_euler(Vector3(aim.y, -aim.x, 0)) * Vector3.FORWARD).normalized()
	if p.cam.outside(): # what the middle of the screen is on, seen from his own eyes
		var far := p.cam.global_position + way * 60.0
		var q := PhysicsRayQueryParameters3D.create(p.cam.global_position, far, 1 | 2 | 4, [p.get_rid()])
		var h := p.get_world_3d().direct_space_state.intersect_ray(q)
		way = ((h.position if h else far) - from).normalized()
	kick = float(g.kick) * 3.0
	p.cam.kick(Vector3(float(g.kick) * 1.4, randf_range(-0.02, 0.02), randf_range(-0.02, 0.02)))
	p.cam.shake(0.25)
	flash(muzzle(p.body), way, id)
	_land(from, way, id)
	heard(p.global_position)
	if id != "revolver":
		Sfx.at("gun_pump", p.global_position, -9.0, 1.0, 5.0)


## Where the shot goes, and what it does there. Nobody dies of it: they go down, and wake up with a story.
func _land(from: Vector3, way: Vector3, id: String) -> void:
	var g: Dictionary = LIST[id]
	var space := p.get_world_3d().direct_space_state
	var h := space.intersect_ray(PhysicsRayQueryParameters3D.create(from, from + way * float(g.gone), 1 | 2, [p.get_rid()]))
	if h and h.collider.has_meta("bag") and is_instance_valid(PunchBag.me):
		PunchBag.me.push(way * 0.5, randf_range(-2.0, 2.0))
	var stop: float = from.distance_to(h.position) if h else float(g.gone)
	var best: Npc = null
	var at := stop
	for n in Game.world.crowd.npcs:
		if not is_instance_valid(n) or n.guest or n.state in [Npc.S.DOWN, Npc.S.DRIVE] or Sidekick.is_him(n):
			continue
		var c := n.global_position + Vector3.UP * 1.05
		var along := clampf((c - from).dot(way), 0.0, stop)
		if along <= 0.3 or along >= at:
			continue
		var off := from + way * along - c
		if Vector2(off.x, off.z).length() < 0.27 + along * float(g.get("wide", 0.0)) and absf(off.y) < 0.85 + along * float(g.get("wide", 0.0)):
			best = n
			at = along
	if best:
		best.take_hit(maxf(float(g.hurt), best.hp + 1.0), from, false, true, false, "shot") # one is enough, from any of them
		return
	if not h:
		return
	if h.collider is Vehicle:
		h.collider.vandalize(h.position, way, true, id != "revolver")
	elif not target(h.position, true):
		Sfx.at(Sfx.rand("block", 3), h.position, -6.0, 1.6)
		puff(h.position + h.normal * 0.04, h.normal)


## A post with a sandbag on it, in the weapons room. True when that was hit.
static func target(at: Vector3, shot := false) -> bool:
	var q := Warehouse.uv(at)
	if not Hideout.owned() or at.y < Warehouse.HIGH or q.distance_to(Vector2(14.95, 5.75)) > 0.7:
		return false
	var up := at.y - Warehouse.HIGH
	Sfx.at(Sfx.rand("punch", 10), at, -3.0, 0.7)
	if shot:
		var off := Vector2(q.distance_to(Vector2(14.95, 5.75)) - 0.13, up - 1.25).length()
		Game.notice.emit("Dead center" if off < 0.13 else ("On the bag" if off < 0.35 else "It noticed"))
	return true


static func heard(at: Vector3) -> void:
	if Warehouse.inside(at) and Hideout.owned(): # brick helps, and thick brick helps more
		if Hideout.fixed("walls") < 2:
			var d := Hideout.data()
			d.trouble = float(d.trouble) + (0.05 if Hideout.fixed("walls") == 0 else 0.02)
		return
	var w := Game.world
	w.mission._alert(maxi(Game.wanted, 2))
	Game.stats["shots"] = int(Game.stats.get("shots", 0)) + 1
	Newspaper.note("shots", {})
	w.city.rooms.shot(at)
	for n in w.crowd.npcs:
		if is_instance_valid(n) and not n.guest and n.state in [Npc.S.WALK, Npc.S.WAIT] and n.role not in ["cop", "thug"] and n.global_position.distance_to(at) < 80.0:
			n.panic(0.0)
			n.timer = maxf(n.timer, 9.0)


static func muzzle(h: Human) -> Vector3:
	var m: Node3D = h.bar.get_node_or_null("tool/muzzle") if h.bar else null
	return m.global_position if m else h.global_position + Vector3.UP * 1.4


static func flash(at: Vector3, way: Vector3, id: String) -> void:
	var w := Game.world
	Sfx.at("shot_" + id, at, 5.0, randf_range(0.96, 1.04), 30.0)
	var o := OmniLight3D.new()
	o.light_color = Color(1.0, 0.72, 0.36)
	o.light_energy = 7.0
	o.omni_range = 9.0
	var q := MeshInstance3D.new()
	var s := SphereMesh.new()
	s.radius = 0.035 if id == "revolver" else 0.06
	s.height = s.radius * 5.0
	s.radial_segments = 10
	s.rings = 6
	q.mesh = s
	q.material_override = Mat.emissive(Color(1.0, 0.74, 0.40), 14.0)
	q.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	w.add_child(o)
	o.add_child(q)
	o.global_position = at + way * 0.08
	q.quaternion = Quaternion(Vector3.UP, way)
	var tw := o.create_tween()
	tw.tween_interval(0.035)
	tw.tween_callback(q.hide)
	tw.tween_property(o, "light_energy", 0.0, 0.07)
	tw.tween_callback(o.queue_free)
	puff(at + way * 0.15, way, 0.5)


## Smoke at the barrel, dust off a wall.
static func puff(at: Vector3, way: Vector3, much := 1.0) -> void:
	var k := CPUParticles3D.new()
	var m := QuadMesh.new()
	m.size = Vector2.ONE * 0.16
	var mt := StandardMaterial3D.new()
	mt.albedo_color = Color(0.46, 0.45, 0.43, 0.34)
	mt.albedo_texture = Weather.puff_tex()
	mt.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mt.shading_mode = BaseMaterial3D.SHADING_MODE_PER_VERTEX
	mt.vertex_color_use_as_albedo = true
	mt.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	mt.billboard_keep_scale = true
	var fade := Gradient.new()
	fade.set_color(0, Color.WHITE)
	fade.set_color(1, Color(1, 1, 1, 0))
	k.color_ramp = fade
	var grow := Curve.new()
	grow.add_point(Vector2(0, 0.35))
	grow.add_point(Vector2(1, 1.0))
	k.scale_amount_curve = grow
	m.material = mt
	k.mesh = m
	k.amount = int(18 * much)
	k.one_shot = true
	k.explosiveness = 0.9
	k.lifetime = 0.9
	k.direction = way
	k.spread = 35.0
	k.initial_velocity_min = 0.4
	k.initial_velocity_max = 2.0
	k.damping_min = 2.0
	k.damping_max = 3.0
	k.gravity = Vector3(0, 0.25, 0)
	Game.world.add_child(k)
	k.global_position = at
	k.emitting = true
	Game.world.get_tree().create_timer(1.0).timeout.connect(k.queue_free)


## An officer who sees a weapon in somebody's hand looks twice, and then asks. In the story only the new ones count.
func _suspicion(dt: float) -> void:
	glance -= dt
	if glance > 0.0:
		return
	glance = 0.4
	if not showing() or Game.wanted > 0 or Game.quiet or (p.weapon == "crowbar" and Game.night != 0) or p.state != Player.State.FOOT:
		seen = maxf(0.0, seen - 0.15)
		return
	for n in Game.world.police.officers():
		var at := n.car.global_position if n.state == Npc.S.DRIVE and is_instance_valid(n.car) else n.global_position
		if Game.world.police._sees(at, 16.0):
			seen += 0.4
			if seen > 0.4 and seen < 0.9:
				Game.notice.emit("They're looking at your hands")
			if seen > 2.6:
				seen = 0.0
				Game.world.mission._alert(2 if gun(p.weapon) else 1)
			return
	seen = maxf(0.0, seen - 0.15)


## Something in the hand that an officer would mind.
func showing() -> bool:
	return p.weapon != "" and p.weapon != "knuckles"


# ---------------------------------------------------------------- blows

func stat(what: String) -> float:
	return float(LIST[p.weapon if LIST.has(p.weapon) else "crowbar"].get(what, 0.0))


## What the blow does, on top of what any blow does.
func power(heavy: bool) -> float:
	return stat("hurt") * (1.0 + 0.12 * level(p.weapon)) * (0.62 if heavy and p.weapon == "sledge" else 1.0)


## After it lands: its sound, and wood gives out.
func landed(at: Vector3) -> void:
	match p.weapon:
		"pan": Sfx.at("clank", at, -5.0, randf_range(0.80, 0.86), 6.0)
		"shovel": Sfx.at("clank", at, -4.0, randf_range(0.66, 0.72), 6.0)
		"metal": Sfx.at("clank", at, -8.0, randf_range(1.55, 1.70), 6.0)
		"wrench": Sfx.at("clank", at, -11.0, 1.4, 4.0)
		"club": Sfx.at("clank", at, -14.0, 2.6, 4.0)
		"stick", "hockey": Sfx.at("bat", at, -5.0, randf_range(1.2, 1.35), 4.0)
		"bat": Sfx.at("bat", at, -1.0, randf_range(0.92, 1.08), 5.0)
		"iron": Sfx.at("clank", at, -11.0, 2.1, 4.0)
		"chain": Sfx.at("chain", at, -2.0, randf_range(1.1, 1.3), 5.0)
		"sledge": Sfx.at("bodyfall_1", at, 3.0, 0.7, 6.0)
		"knuckles": Sfx.at("clank", at, -18.0, 2.8, 3.0)
	var id := p.weapon
	if not LIST[id].has("life"):
		return
	var e := _gear(id)
	e.worn = int(e.worn) + 1
	var lasts := int(LIST[id].life) * (1 + level(id))
	if int(e.worn) == lasts - 8:
		Game.notice.emit("The %s has a crack in it" % str(LIST[id].name).to_lower() if id != "bat" else "The bat has a crack in it")
	elif int(e.worn) >= lasts:
		Sfx.at("bat", at, 2.0, 0.6, 7.0)
		Game.notice.emit("The bat broke. Thirty-two ounces of ash, in two pieces" if id == "bat" else "The %s broke. Both halves are yours" % str(LIST[id].name).to_lower())
		own().arms.erase(id)
		own().carry.erase(id)
		own().gear.erase(id)
		p.draw("")
		Save.keep()


## Struck from the hand: it lands a few steps off, and can be picked up again.
func knocked() -> void:
	var id := p.weapon
	if not gun(id):
		return
	p.draw("")
	own().carry.erase(id)
	Dropped.new(id, p.global_position + p.forward().rotated(Vector3.UP, randf_range(-1.6, 1.6)) * 1.8)
	Game.notice.emit("They knocked it out of your hand")


## A weapon lying in the street.
class Dropped extends Node3D:
	var id := ""
	var age := 0.0
	func _init(what: String, at: Vector3) -> void:
		id = what
		Game.world.add_child(self)
		global_position = Vector3(at.x, at.y + 0.05, at.z)
		var m := Arms.build(id)
		add_child(m)
		m.rotation = Vector3(0, randf() * TAU, PI * 0.5)
		Sfx.at("clank", at, -6.0, 1.2, 5.0)
	func _physics_process(dt: float) -> void:
		age += dt
		var q := Game.world.player
		var gap := q.global_position.distance_to(global_position)
		if age > 0.9 and gap < 1.3 and q.state == Player.State.FOOT and q.action == "":
			Arms.own().carry.append(id)
			q.draw(id)
			queue_free()
		elif gap > 70.0 or (q.state == Player.State.DOWN and age > 1.0):
			Arms.own().arms.erase(id)
			queue_free()


## Puts both hands where they belong on the thing. Everything in the body's own frame.
static func hold(h: Human, id: String, at: Vector3, s: Vector3, f: Vector3, w: float, loose := false) -> void:
	s = s.normalized()
	f = f - s * f.dot(s)
	if f.length() < 0.2: # it points where the arm points
		f = Vector3.DOWN - s * Vector3.DOWN.dot(s)
	f = f.normalized()
	var x := s.cross(f)
	h.arm("R", at, w, {"fist": 0.95, "dir": f, "palm": x, "pole": Vector3(0.75, -1.0, 0.25), "loose": loose})
	if LIST[id].has("two"):
		var t: Vector3 = LIST[id].two
		h.arm("L", at + s * t.y - f * t.z + x * (t.x + 0.055), w, {"fist": 0.9, "dir": f, "palm": -x, "pole": Vector3(-0.75, -1.0, 0.25), "loose": loose})


## The player's hands seen through his own eyes. Follows the same blow the body makes.
func hands(dt: float) -> bool:
	var id := p.weapon
	var way_ := form(id)
	if not HOLD.has(way_) or p.haul.who or p.haul.thing or p.state != Player.State.FOOT:
		return false
	var view := p.cam.eye
	var inv := p.body.global_transform.basis.orthonormalized().inverse()
	var ready_ := clampf(p.combat * 1.4, 0.0, 1.0)
	var rows: Array = HOLD[form(id)]
	var r: Vector3 = (rows[2][0] as Vector3).lerp(rows[0][0], ready_)
	var s: Vector3 = (rows[2][1] as Vector3).lerp(rows[0][1], ready_)
	if SEEN.has(way_): # held where he can see it himself
		r = (rows[2][0] as Vector3).lerp(SEEN[way_][0], 1.0 if id == "chain" else 0.6 + 0.4 * ready_)
		s = SEEN[way_][1]
	var f := Vector3(-0.15, -0.25, 1.0)
	if gun(id):
		var small := id == "revolver"
		r = Vector3(0.11, 1.42, 0.42).lerp(Vector3(0.0, 1.475, 0.46), steady) if small else Vector3(0.14, 1.36, 0.16).lerp(Vector3(0.0, 1.475, 0.17), steady)
		r += Vector3(aim.x * 0.25, aim.y * 0.25 - (0.10 if loading > 0.0 else 0.0), -kick * 0.12)
		s = Vector3(0.0 if loading <= 0.0 else -0.35, 1.0, -kick * 0.5 + (0.35 if loading > 0.0 else 0.0))
		f = Vector3(aim.x, aim.y, 1.0)
	elif p.moves.w > 0.05:
		busy = move_toward(busy, 1.0 if p.action != "" or p.blocking or not SEEN.has(way_) else 0.0, dt * 9.0)
		r = r.lerp(p.moves.now.R, p.moves.w * busy)
		s = s.lerp(p.moves.now.get("S", s), p.moves.w * busy)
		r.z += 0.06
	else:
		r.y += sin(clock * 1.6) * 0.006
	r += p.gait()
	var v := func(q: Vector3) -> Vector3: return Vector3(q.x, q.y, -q.z)
	hold(p.body, id, p.body.to_local(view * (v.call(r - Vector3(0, 1.62, 0)) as Vector3)), inv * (view.basis * (v.call(s) as Vector3)), inv * (view.basis * (v.call(f) as Vector3)), 1.0, true)
	if not LIST[id].has("two"):
		if p.combat > 0.0 and p.moves.w > 0.05:
			p._hand("L", Vector3(-0.17, -0.22, -0.40), p.moves.w, 1.0)
		else:
			p.body.free_arm("L", dt * 3.0)
	return true


## The same, seen from outside: the stance has the arms unless it's a gun or a walk.
func carried(h: Human, id: String, fight: float) -> void:
	if not HOLD.has(form(id)):
		return
	var rows: Array = HOLD[form(id)]
	var r: Vector3 = (rows[2][0] as Vector3).lerp(rows[1 if steady > 0.5 else 0][0], fight)
	var s: Vector3 = (rows[2][1] as Vector3).lerp(rows[0][1], fight)
	var up := tan(clampf(p.cam.pitch, -0.9, 0.9)) if gun(id) and fight > 0.5 else 0.0
	hold(h, id, Vector3(r.x, r.y + up * r.z * 0.6, -r.z), Vector3(s.x, s.y, -s.z + up), Vector3(-0.1, up, -1.0), 1.0)


# ---------------------------------------------------------------- models

static func wood_() -> Material:
	return Mat.surf("wood", 5.0, Color(0.50, 0.34, 0.19), {"expose": 0.0, "grime": 0.3})


static func iron_(c := Color(0.12, 0.12, 0.13)) -> Material:
	return Mat.surf("shutter", 1.1, c, {"metal": 0.85, "expose": 0.0, "normal_power": 0.1})


## Grip at the origin, pointing up, front towards -Z. Nothing on any of them names a maker.
static func build(id: String) -> Node3D:
	var root := Node3D.new()
	root.name = "tool"
	if id == "chain":
		root.add_child(Links.new())
		return root
	var k := Kit.new()
	var steel := iron_()
	var wood := wood_()
	match id:
		"megaphone":
			var shell := Mat.surf("paintedMetal", 0.8, Color(0.80, 0.80, 0.76), {"expose": 0.0, "desat": 1.0})
			k.tube(iron_(), PackedVector3Array([Vector3(0, -0.05, 0.0), Vector3(0, 0.05, 0.0)]), 0.014, 8, Color.WHITE, -1.0, true)
			k.xf = Transform3D(Basis(Vector3.RIGHT, -PI * 0.5), Vector3(0, 0.075, 0.10))
			k.lathe(shell, Vector3.ZERO, PackedVector2Array([Vector2(0.0, 0.0), Vector2(0.045, 0.0), Vector2(0.048, 0.06), Vector2(0.040, 0.10), Vector2(0.055, 0.22), Vector2(0.115, 0.36), Vector2(0.122, 0.365), Vector2(0.112, 0.355), Vector2(0.02, 0.20)]), 18)
			k.xf = Transform3D.IDENTITY
		"knuckles":
			var brass := iron_(Color(0.62, 0.44, 0.14))
			for i in 4:
				var ring := PackedVector3Array()
				for j in 13:
					var t := TAU * j / 12.0
					ring.append(Vector3(cos(t) * 0.0135 - 0.002, 0.034 - i * 0.0228 + sin(t) * 0.0118, -0.012)) # around the finger, not along it
				k.tube(brass, ring, 0.0048, 6)
			k.tube(brass, PackedVector3Array([Vector3(0.022, 0.036, 0.004), Vector3(0.030, 0.0, 0.010), Vector3(0.022, -0.036, 0.004)]), 0.006, 6)
		"iron":
			k.tube(steel, PackedVector3Array([Vector3(0, -0.07, 0), Vector3(0, 0.27, 0), Vector3(0, 0.30, -0.01), Vector3(0, 0.32, -0.035), Vector3(0, 0.325, -0.075)]), 0.0105, 10, Color.WHITE, -1.0, true)
			k.tube(steel, PackedVector3Array([Vector3(0, 0.325, -0.07), Vector3(0, 0.325, -0.115)]), 0.018, 6, Color.WHITE, -1.0, true)
			k.rbox(steel, Vector3(-0.012, -0.12, -0.004), Vector3(0.024, 0.06, 0.008), 0.002)
		"bat":
			k.lathe(wood, Vector3.ZERO, PackedVector2Array([Vector2(0, -0.145), Vector2(0.024, -0.142), Vector2(0.025, -0.128), Vector2(0.0135, -0.118), Vector2(0.0130, 0.10), Vector2(0.0165, 0.24), Vector2(0.027, 0.42), Vector2(0.033, 0.56), Vector2(0.033, 0.66), Vector2(0.024, 0.685), Vector2(0, 0.69)]), 16)
			k.lathe(Props.rubber(), Vector3.ZERO, PackedVector2Array([Vector2(0.0142, -0.117), Vector2(0.0142, 0.09), Vector2(0.0125, 0.092)]), 12)
		"pan":
			var cast := iron_(Color(0.05, 0.05, 0.055))
			k.tube(cast, PackedVector3Array([Vector3(0, -0.08, 0), Vector3(0, 0.10, 0), Vector3(0, 0.15, -0.006)]), 0.011, 8, Color.WHITE, -1.0, true)
			k.xf = Transform3D(Basis(Vector3.RIGHT, -PI * 0.5), Vector3(0, 0.25, 0.0))
			k.lathe(cast, Vector3.ZERO, PackedVector2Array([Vector2(0.0, 0.0), Vector2(0.085, 0.0), Vector2(0.105, 0.040), Vector2(0.101, 0.040), Vector2(0.083, 0.008), Vector2(0.0, 0.008)]), 24)
			k.xf = Transform3D.IDENTITY
		"stick":
			k.lathe(Props.rubber(), Vector3.ZERO, PackedVector2Array([Vector2(0, -0.10), Vector2(0.017, -0.095), Vector2(0.017, 0.07), Vector2(0.021, 0.075), Vector2(0.018, 0.085), Vector2(0.017, 0.42), Vector2(0.012, 0.435), Vector2(0, 0.438)]), 14)
		"wrench":
			var red := Props.red()
			k.rbox(red, Vector3(-0.011, -0.10, -0.016), Vector3(0.022, 0.36, 0.032), 0.007)
			k.rbox(red, Vector3(-0.015, 0.25, -0.030), Vector3(0.030, 0.07, 0.065), 0.006)
			k.rbox(steel, Vector3(-0.012, 0.305, -0.085), Vector3(0.024, 0.026, 0.095), 0.003)
			k.rbox(steel, Vector3(-0.012, 0.355, -0.085), Vector3(0.024, 0.030, 0.105), 0.003)
			k.rbox(steel, Vector3(-0.009, 0.26, 0.004), Vector3(0.018, 0.12, 0.016), 0.002)
		"club":
			k.tube(iron_(Color(0.50, 0.50, 0.52)), PackedVector3Array([Vector3(0, 0.10, 0), Vector3(0, 0.80, 0)]), 0.0065, 8)
			k.tube(Props.rubber(), PackedVector3Array([Vector3(0, -0.16, 0), Vector3(0, 0.12, 0)]), 0.0135, 10, Color.WHITE, 0.010, true)
			k.xf = Transform3D(Basis(Vector3.RIGHT, -0.35), Vector3(0, 0.80, 0))
			k.rbox(iron_(Color(0.42, 0.42, 0.44)), Vector3(-0.009, -0.03, -0.085), Vector3(0.018, 0.055, 0.095), 0.005)
			k.xf = Transform3D.IDENTITY
		"hockey":
			k.rbox(wood, Vector3(-0.010, -0.30, -0.015), Vector3(0.020, 1.15, 0.030), 0.004)
			k.rbox(Props.rubber(), Vector3(-0.012, -0.305, -0.017), Vector3(0.024, 0.16, 0.034), 0.004)
			k.xf = Transform3D(Basis(Vector3.RIGHT, 0.42), Vector3(0, 0.83, 0.005))
			k.rbox(Props.rubber(), Vector3(-0.007, -0.02, -0.27), Vector3(0.014, 0.065, 0.28), 0.004)
			k.xf = Transform3D.IDENTITY
		"shovel":
			k.lathe(wood, Vector3.ZERO, PackedVector2Array([Vector2(0, -0.40), Vector2(0.017, -0.395), Vector2(0.016, 0.50), Vector2(0, 0.505)]), 12)
			k.tube(steel, PackedVector3Array([Vector3(0, 0.40, 0), Vector3(0, 0.58, 0)]), 0.021, 10, Color.WHITE, 0.016)
			k.rbox(steel, Vector3(-0.095, 0.56, -0.006), Vector3(0.19, 0.22, 0.008), 0.003)
			k.rbox(steel, Vector3(-0.065, 0.77, -0.006), Vector3(0.13, 0.05, 0.008), 0.003)
			for x: float in [-0.099, 0.091]:
				k.rbox(steel, Vector3(x, 0.56, -0.016), Vector3(0.008, 0.20, 0.018), 0.003)
		"metal":
			k.lathe(iron_(Color(0.46, 0.47, 0.50)), Vector3.ZERO, PackedVector2Array([Vector2(0, -0.145), Vector2(0.024, -0.142), Vector2(0.025, -0.128), Vector2(0.0135, -0.118), Vector2(0.0130, 0.10), Vector2(0.0165, 0.24), Vector2(0.029, 0.42), Vector2(0.034, 0.52), Vector2(0.034, 0.67), Vector2(0.026, 0.69), Vector2(0, 0.692)]), 18)
			k.lathe(Props.rubber(), Vector3.ZERO, PackedVector2Array([Vector2(0.0145, -0.117), Vector2(0.0145, 0.12), Vector2(0.0125, 0.122)]), 12)
		"sledge":
			k.lathe(wood, Vector3.ZERO, PackedVector2Array([Vector2(0, -0.44), Vector2(0.020, -0.435), Vector2(0.018, -0.2), Vector2(0.0165, 0.3), Vector2(0.018, 0.44), Vector2(0, 0.445)]), 12)
			k.rbox(steel, Vector3(-0.036, 0.35, -0.095), Vector3(0.072, 0.075, 0.19), 0.008)
		"revolver":
			k.tube(wood, PackedVector3Array([Vector3(0, 0.040, 0.004), Vector3(0, 0.012, 0.010), Vector3(0, -0.020, 0.016), Vector3(0, -0.052, 0.028), Vector3(0, -0.076, 0.040)]), 0.0165, 12, Color.WHITE, -1.0, true)
			k.rbox(steel, Vector3(-0.011, 0.018, -0.032), Vector3(0.022, 0.045, 0.042), 0.004)
			k.rbox(steel, Vector3(-0.010, 0.008, -0.092), Vector3(0.020, 0.012, 0.070), 0.003)
			k.rbox(steel, Vector3(-0.008, 0.058, -0.092), Vector3(0.016, 0.008, 0.070), 0.002)
			k.rbox(steel, Vector3(-0.011, 0.018, -0.098), Vector3(0.022, 0.045, 0.018), 0.003)
			for i in 6: # the flutes of the drum
				var turned := Vector2.from_angle(TAU * i / 6.0) * 0.0195
				k.tube(iron_(Color(0.055, 0.055, 0.06)), PackedVector3Array([Vector3(turned.x, 0.038 + turned.y, -0.050), Vector3(turned.x, 0.038 + turned.y, -0.0785)]), 0.0050, 8, Color.WHITE, -1.0, true)
			_pipe(k, steel, 0.050, -0.06, -0.235, 0.0085)
			_pipe(k, steel, 0.033, -0.09, -0.215, 0.0050)
			_pipe(k, iron_(Color(0.20, 0.20, 0.21)), 0.038, -0.032, -0.078, 0.0215)
			k.rbox(steel, Vector3(-0.002, 0.058, -0.232), Vector3(0.004, 0.012, 0.016), 0.001)
			k.rbox(steel, Vector3(-0.004, 0.052, 0.002), Vector3(0.008, 0.026, 0.012), 0.002)
			k.tube(steel, PackedVector3Array([Vector3(0, 0.018, -0.030), Vector3(0, -0.006, -0.036), Vector3(0, -0.010, -0.055), Vector3(0, 0.004, -0.072), Vector3(0, 0.020, -0.074)]), 0.0032, 6)
		"pump", "beanbag":
			var dress := wood if id == "pump" else Mat.surf("leather", 1.0, Color(0.70, 0.22, 0.03), {"expose": 0.0}) # the harmless one has an orange stock
			k.rbox(steel, Vector3(-0.016, 0.018, -0.155), Vector3(0.032, 0.062, 0.215), 0.005)
			_pipe(k, steel, 0.068, -0.14, -0.62, 0.0125)
			_pipe(k, steel, 0.040, -0.14, -0.57, 0.0120)
			_pipe(k, dress, 0.040, -0.32, -0.48, 0.0225)
			k.tube(dress, PackedVector3Array([Vector3(0, 0.040, 0.045), Vector3(0, 0.010, 0.10), Vector3(0, -0.005, 0.18), Vector3(0, -0.018, 0.33)]), 0.019, 10, Color.WHITE, 0.030, true)
			k.rbox(Props.rubber(), Vector3(-0.022, -0.080, 0.325), Vector3(0.044, 0.120, 0.018), 0.006)
			k.tube(steel, PackedVector3Array([Vector3(0, 0.020, -0.050), Vector3(0, -0.012, -0.056), Vector3(0, -0.014, -0.085), Vector3(0, 0.020, -0.100)]), 0.0035, 6)
	k.commit(root, "m", false)
	if gun(id):
		var m := Node3D.new()
		m.name = "muzzle"
		m.position = Vector3(0, 0.05, -0.24) if id == "revolver" else Vector3(0, 0.068, -0.63)
		root.add_child(m)
	return root


static func _pipe(k: Kit, m: Material, y: float, z0: float, z1: float, r: float) -> void:
	k.tube(m, PackedVector3Array([Vector3(0, y, z0), Vector3(0, y, z1)]), r, 14, Color.WHITE, -1.0, true)


## Sixteen links that hang, trail and whip on their own.
class Links extends Node3D:
	const N := 17
	const STEP := 0.052
	var at := PackedVector3Array()
	var was := PackedVector3Array()
	var mm := MultiMeshInstance3D.new()
	func _init() -> void:
		var k := Kit.new()
		var ring := PackedVector3Array()
		for j in 17:
			var t := TAU * j / 16.0
			ring.append(Vector3(cos(t) * 0.017, sin(t) * 0.022 + signf(sin(t)) * 0.012, 0))
		k.tube(Arms.iron_(Color(0.24, 0.23, 0.22)), ring, 0.0062, 6)
		var h := Node3D.new()
		k.commit(h, "m", false)
		var one := h.get_child(0) as MeshInstance3D
		mm.multimesh = MultiMesh.new()
		mm.multimesh.transform_format = MultiMesh.TRANSFORM_3D
		mm.multimesh.mesh = one.mesh
		mm.multimesh.instance_count = N - 1
		h.free()
		mm.top_level = true
		mm.custom_aabb = AABB(Vector3(-1.5, -1.5, -1.5), Vector3(3, 3, 3))
		add_child(mm)
	func _process(dt: float) -> void:
		var root := global_position
		var way := global_basis.y.normalized()
		if at.is_empty() or at[0].distance_to(root) > 2.0:
			at.resize(N)
			was.resize(N)
			for i in N:
				at[i] = root + Vector3.DOWN * STEP * i
				was[i] = at[i]
		dt = clampf(dt, 0.004, 0.033)
		for i in range(1, N):
			var v := (at[i] - was[i]) * 0.985
			was[i] = at[i]
			at[i] += v + Vector3.DOWN * 9.8 * dt * dt
		for round_ in 10:
			at[0] = root
			at[1] = at[1].lerp(root + way * STEP, 0.5) # the hand has some say in it
			for i in range(1, N):
				var d := at[i] - at[i - 1]
				var l := maxf(0.0001, d.length())
				var fix := d * (1.0 - STEP / l)
				if i == 1:
					at[i] -= fix
				else:
					at[i] -= fix * 0.5
					at[i - 1] += fix * 0.5
		mm.global_transform = Transform3D(Basis.IDENTITY, root)
		for i in N - 1:
			var y := (at[i + 1] - at[i]).normalized()
			var x := y.cross(Vector3(0.3, 0.1, 0.9)).normalized()
			var b := Basis(x, y, x.cross(y))
			mm.multimesh.set_instance_transform(i, Transform3D(b.rotated(y, PI * 0.5 * (i % 2)), (at[i] + at[i + 1]) * 0.5 - root))


# ---------------------------------------------------------------- the weapons room

static func things() -> Array[Dictionary]:
	return [
		{"at": Vector2(19.3, 7.5), "up": true, "r": 1.7, "words": func() -> String: return "The rack", "act": rack_page},
		{"at": Vector2(16.3, 8.6), "up": true, "r": 1.5, "words": func() -> String: return "Workbench", "act": bench_page},
	]


static func _refresh(then: Callable) -> void:
	Save.keep()
	show_rack()
	then.call()


static func rack_page() -> void:
	var d := own()
	var rows: Array = []
	for id: String in LIST:
		if id == "crowbar" or id not in d.arms:
			continue
		var n: String = LIST[id].name
		if id in d.carry:
			rows.append(["Hang up the %s" % n.to_lower(), (func() -> void:
				if Game.world.player.weapon == id:
					Game.world.player.draw("")
				own().carry.erase(id)
				_refresh(rack_page))])
		else:
			rows.append(["Take the %s. %s" % [n.to_lower(), LIST[id].about], (func() -> void:
				own().carry.append(id)
				_refresh(rack_page)) if fits(id) else null])
	for id: String in LIST:
		if gun(id) and id in d.arms:
			var left := int(d.stock.get(id, 0))
			rows.append(["%s: %d on you, %d here. Take %d" % [LIST[id].name, int(d.shots.get(id, 0)), left, clampi(mini(20, most() - shots()), 0, left)], (func() -> void:
				take_shots(id, 20)
				_refresh(rack_page)) if left > 0 and shots() < most() else null])
			if int(d.shots.get(id, 0)) > 0:
				rows.append(["Put the %s shells back" % LIST[id].name.to_lower() if id != "revolver" else "Put the bullets back", func() -> void:
					own().stock[id] = int(own().stock.get(id, 0)) + int(own().shots[id])
					own().shots[id] = 0
					_gear(id)["in"] = 0
					_refresh(rack_page)])
	Hideout.page("The rack", "One big, one small, and one more. %d of %d shots on you" % [shots(), most()] if not rows.is_empty() else "Empty hooks. The pawnshop has things to hang on them", rows)


static func bench_page() -> void:
	var rows: Array = []
	for id: String in LIST:
		if id == "crowbar" or not has(id):
			continue
		var n: String = LIST[id].name
		if worn(id) > 0:
			rows.append(["Tape up the %s. $20" % n.to_lower(), (func() -> void:
				Save.earn(-20)
				_gear(id).worn = 0
				Sfx.at("lock", Game.player_pos(), -6.0, 0.8)
				_refresh(bench_page)) if Save.cash >= 20 else null])
		var c := roundi(float(LIST[id].price) * 0.8 * pow(1.6, level(id)) / 10.0) * 10
		if level(id) >= LEVELS:
			rows.append(["%s, as good as it gets" % n, null])
		else:
			rows.append(["%s: %s. $%s" % [n, _better(id), Style.money(c)], (func() -> void:
				Save.earn(-c)
				_gear(id).level = level(id) + 1
				Sfx.at("winch", Game.player_pos(), -8.0, 1.6)
				_refresh(bench_page)) if Save.cash >= c else null])
	Hideout.page("The workbench", "$%s in your pocket" % Style.money(Save.cash) if not rows.is_empty() else "Nothing to work on yet", rows)


static func _better(id: String) -> String:
	if gun(id):
		return "steadier, and quicker to load" if id == "revolver" else "steadier, and one more shell"
	return {"bat": "a harder one that lasts twice as long", "knuckles": "heavier", "iron": "a better edge", "chain": "bigger links", "sledge": "a longer handle"}.get(id, "a harder one that lasts twice as long" if LIST[id].has("life") else "heavier")


## Rows for a counter that sells some of these.
static func for_sale(ids: Array, back: Callable) -> Array:
	var rows: Array = []
	for id: String in ids:
		var e: Dictionary = LIST[id]
		rows.append(["%s. %s. $%s" % [e.name, e.about, Style.money(int(e.price))] if not has(id) else "%s. You have one" % e.name, (func() -> void:
			Save.earn(-int(e.price))
			give(id)
			if gun(id):
				own().stock[id] = int(own().stock.get(id, 0)) + 10
				take_shots(id, int(e.holds))
			Game.notice.emit("%s. %s" % [e.name, "On your belt" if id in own().carry else "Your hands are full. It goes to the weapons room"])
			_refresh(back)) if not has(id) and Save.cash >= int(e.price) else null])
	for id: String in ids:
		if gun(id) and has(id):
			for q: Array in [["Ten", 10], ["Fifty", 50]]:
				var many: int = q[1]
				var c := int(LIST[id].shot) * many
				rows.append(["%s for the %s. $%s. %d on you, %d at home" % [q[0], LIST[id].name.to_lower(), Style.money(c), int(own().shots.get(id, 0)), int(own().stock.get(id, 0))], (func() -> void:
					Save.earn(-c)
					own().stock[id] = int(own().stock.get(id, 0)) + many
					take_shots(id, many)
					_refresh(back)) if Save.cash >= c else null])
	return rows


## Everything owned and not carried hangs on the wall, and the shells stand on the bench.
static func show_rack() -> void:
	if Hideout.me == null or not is_instance_valid(Hideout.me.stuff):
		return
	var stuff := Hideout.me.stuff
	var old := stuff.get_node_or_null("rack")
	if old:
		stuff.remove_child(old)
		old.queue_free()
	if not Hideout.owned():
		return
	var r := Node3D.new()
	r.name = "rack"
	stuff.add_child(r)
	stuff.sets["rack"] = r
	r.set_meta("up", true)
	r.visible = stuff.sets.armory.visible if stuff.sets.has("armory") else true
	var i := 0
	var more := 0
	for id: String in LIST:
		if id == "crowbar" or not has(id) or id in own().carry:
			continue
		var m: Node3D
		if id == "chain": # coiled on its hook
			m = Node3D.new()
			var k := Kit.new()
			for q in 3:
				var ring := PackedVector3Array()
				for j in 25:
					var t := TAU * j / 24.0
					ring.append(Vector3(cos(t) * (0.11 + q * 0.012), sin(t) * 0.16 - 0.1, q * 0.02 + (0.008 if j % 2 else 0.0)))
				k.tube(iron_(Color(0.24, 0.23, 0.22)), ring, 0.011, 6)
			k.commit(m, "m", false)
		else:
			m = build(id)
		r.add_child(m)
		var long: bool = LIST[id].size == "big" and id != "chain"
		if LIST[id].has("like"): # these hang in a row of their own, on the wall across
			m.global_position = Warehouse.at(16.2 + more * 0.42, Warehouse.ARMORY.position.y + 0.14, Warehouse.HIGH + (1.25 if long else 1.45))
			m.global_rotation = Vector3(0, PI, 0)
			more += 1
			continue
		m.global_position = Warehouse.at(Warehouse.ARMORY.end.x - 0.13, 5.85 + (i % 4) * 0.98, Warehouse.HIGH + (1.05 if i < 4 else 1.75) + (0.1 if long and not gun(id) else 0.35))
		m.global_rotation = Vector3(0, PI, 0) if gun(id) else Vector3(0, -PI * 0.5, 0)
		i += 1
	var n := 0
	for id: String in LIST:
		var left := int(own().stock.get(id, 0))
		if left > 0:
			var k := Kit.new()
			for j in mini(4, ceili(left / 10.0)):
				k.rbox(Mat.surf("plaster", 1.0, {"revolver": Color(0.42, 0.30, 0.10), "pump": Color(0.40, 0.07, 0.05), "beanbag": Color(0.62, 0.26, 0.05)}[id], {"expose": 0.0}), Vector3(-0.07, 0.066 * j, -0.05), Vector3(0.14, 0.06, 0.10), 0.004)
			var box := Node3D.new()
			r.add_child(box)
			k.commit(box, "m", false)
			box.global_position = Warehouse.at(15.8 + n * 0.28, 9.4, Warehouse.HIGH + 0.91)
			n += 1
