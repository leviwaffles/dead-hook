class_name CrimeBank extends Crime
## The Mercer Savings Bank. Three ways in: through the front door in uniform, answering an alarm you set off yourself; down through the skylight on
## Danny's rope; or through the back wall, with the truck. Then the vault, the bags by hand, and a truck that gets slower with every one of them.
## The last night plays it in pieces, with a checkpoint before each (part: in, load, run, ship). Free Roam plays it in one go and brings the money home.
## Being noticed never ends it. It only makes it louder and shorter.
const REST := 2700.0                       # seconds before there is anything in it again
const BAGS := 12
const DECK := Vector2(0.98, 1.55)         # of the tow truck: how high its bed is, and where the heap begins
const WORTH := 430                         # a bag, in Free Roam
const WAYS := {"front": "The front door", "roof": "The roof", "wall": "The back wall"}
const SPOTS := [[8.0, 1.2, 11.0], [8.0, 1.2, 11.7], [8.0, 1.2, 12.5], [16.1, 1.2, 11.0], [16.1, 1.2, 11.7], [16.1, 1.2, 12.5], [8.0, 0.55, 11.0], [8.0, 0.55, 11.8], [16.1, 0.55, 11.0], [16.1, 0.55, 11.8], [12.4, 1.08, 12.6], [11.6, 1.08, 12.5]]
const ASK := [
	["That was quick. Who called it in?", ["The box did. It rings at our desk too", "I was in the neighborhood", "Nobody. I just like banks"]],
	["You want us out here with you?", ["In the back room, all of you. Until I say so", "Sure. Bring the vault", "Actually, could one of you hold the door?"]],
	["Funny. I don't know your face.", ["It's a wet night and a long shift. Neither do I", "I have one of those faces", "It's not mine"]],
]
const REAL := ["Dispatch says there's one car here. I'm the one car.", ["Then we're both on overtime. Go home, I'll write it up", "There's been a mistake. It's me", "What dispatch?"]]
const DANNY := {
	"front": "Uh, this is dispatch. This is the police dispatch. There's an alarm at the bank. One car is plenty. Over and out. Over.",
	"roof": "It's a good rope. It's most of a rope.",
	"wall": "I put the handbrake on for you. For safety.",
}
const LOUD := ["Hey! There's somebody in here!", "Hit the button! Hit the button!", "Hands where I can... where'd he go?"]
static var stock: Node3D                   # one bag, to copy
var way := "front"
var part := ""
var clock := -1.0                          # until the police are here
var cover := 1.0                           # how little anybody has noticed
var loud := false
var brake := false                         # Danny left it on
var bags := 0                              # on the truck
var left := BAGS                           # still in the vault
var plate: BankPlate
var unit: Vehicle
var crew: Array = []                       # {n, state, t, bag}
var roles := {}
var asked := 0
var real_: Npc
var wire := {}
var keys := false
var bell: Node3D
var block_cd := 25.0
var throw_cd := 0.0
var line_cd := 14.0
var line_i := 0
var guards := 3
var open_t := 0.0
var home_run := false
var box: Docks.Box
var sal_t := 0.0
var was_out := false                       # Danny came along with the player
var foes: Array = []
const PARTS := {"front": "at the front door", "roof": "on the roof", "truck": "with the truck", "vault": "in the vault", "crowd": "with the guards"}
var given := {}                            # bags in the hands of the others


# ---------------------------------------------------------------- what is known about it

static func data() -> Dictionary:
	var d := Hideout.data()
	if not d.has("bank") or not d.bank is Dictionary or d.bank.is_empty():
		d["bank"] = {"prep": {}, "way": "front", "seed": randi() % 9000, "until": 0.0, "danny": "carry", "ruth": "phone", "looked": {}, "done": 0}
	return d.bank


static func rested() -> bool:
	return float(data().until) <= 0.0


## How well one of the nights before went, 0 to 2. The best time counts.
static func prep(what: String) -> int:
	return int(Settings.user_args.get("prep", data().prep.get(what, 0)))


static func did(what: String, how_well: int) -> void:
	data().prep[what] = maxi(prep(what), how_well)
	Save.keep()


## Tonight's bank: another one each time.
static func tonight() -> Dictionary:
	var r := RandomNumberGenerator.new()
	r.seed = int(data().seed) * 71 + 5
	var g := r.randi_range(2, 4)
	return {"guards": g, "cams": r.randi_range(1, 3), "clock": 60.0 + r.randi_range(0, 3) * 12.0, "bags": 7 + g, "hour": ["after closing", "at the changing of the guard", "an hour before sunrise", "in the middle of the night"][r.randi() % 4], "real": r.randf() < 0.5, "lock": r.randi_range(0, 2)}


# ---------------------------------------------------------------- Free Roam: planning it

## It is on the wall once the last night is over.
static func known() -> bool:
	return Save.reached > 45 or Settings.user_args.has("bank")


static func wait(dt: float) -> void:
	if Net.guest():
		return
	var d := data()
	if float(d.until) > 0.0:
		d.until = maxf(0.0, float(d.until) - dt)
		if d.until <= 0.0:
			Game.notice.emit("The Mercer Savings Bank is open again. So is its vault, sort of")
			if is_instance_valid(Bank.me) and Bank.me.job == null:
				Bank.me.shut = false


## Been inside and looked round since the last time.
static func look() -> void:
	var d := data()
	if not known() or d.looked.has("in"):
		return
	d.looked = {"in": true}
	Save.keep()
	Game.notice.emit("You've seen enough. Plan the rest on the wall")


static func offer(c: Crimes, me: Player, s: Dictionary) -> bool:
	var d := data()
	if me.car:
		return false
	if not rested():
		return c._tell("They're counting what's left. Come back in %d minutes" % ceili(float(d.until) / 60.0))
	if not d.looked.has("in"):
		return c._tell("Have a look round inside first")
	if not d.get("set", false):
		return c._tell("Plan it first, on the planning wall")
	if d.way == "front" and not Badge.uniform():
		return c._tell("Not without the uniform. It has to be a clean one")
	if c._ask("Start the job: %s" % str(WAYS[d.way]).to_lower()):
		c.begin("bank", s.duplicate(), s)
	return true


## Its card on the planning wall.
static func on_wall(e: Dictionary) -> void:
	var d := data()
	e.act = page
	e.go = "Plan it"
	e.facts = e.facts.filter(func(f: Array) -> bool: return f[0] != "Heat")
	if not rested():
		e.steps = ["Wait %d minutes. They're still counting" % ceili(float(d.until) / 60.0)]
	elif not d.looked.has("in"):
		e.steps = ["Go inside and look round", "Come back here and choose how", "Do it from the front door"]
	else:
		var t := tonight()
		e.facts.append(["Guards", str(t.guards)])
		e.facts.append(["Cameras", str(t.cams)])
		e.facts.append(["Best time", t.hour])
		e.steps = ["Choose the way in, and who does what", "Go to the bank", "Press %s at the front door" % Controls.label("shove")]


## The way in, and who does what.
static func page() -> void:
	var d := data()
	var rows := []
	var pick := func(key: String, v: String) -> void:
		d[key] = v
		d["set"] = true
		Save.keep()
		page()
	if not rested():
		rows.append(["They're still counting. Come back in %d minutes" % ceili(float(d.until) / 60.0), null])
	elif not d.looked.has("in"):
		rows.append(["Nobody has been inside since the last time. Go and look round", null])
	else:
		var t := tonight()
		rows.append(["%d guards, %d camera%s. The police need about %d seconds" % [t.guards, t.cams, "" if t.cams == 1 else "s", t.clock], null])
		rows.append(["The vault has %s" % ["an old lock", "a good lock", "a new lock. It takes a while"][t.lock], null])
	if Net.me: # everybody picks his own part; what nobody takes is Danny's, or anybody's
		if not d.has("parts"):
			d["parts"] = {}
		rows.append(["Who does what. You choose for yourself", null, true])
		for q: String in PARTS:
			var who: Array = Net.me.cards.keys().filter(func(i: int) -> bool: return d.parts.get(Lobby.me.name_of(i), "") == q).map(func(i: int) -> String: return Lobby.me.name_of(i))
			rows.append(["%s%s" % [q.capitalize(), ".  %s" % ", ".join(who) if not who.is_empty() else ".  Nobody" + (". Danny helps with it" if Helper.hired() and q in ["truck", "vault"] else "")], func() -> void:
				var parts: Dictionary = d.parts.duplicate()
				var own: String = Lobby.me.name_of(Net.me.id)
				if parts.get(own, "") == q:
					parts.erase(own)
				else:
					parts[own] = q
				d.parts = parts
				Save.keep()
				page()])
	rows.append(["The way in", null, true])
	for w: String in WAYS:
		rows.append(["%s%s" % [WAYS[w], ".  This one" if d.way == w and d.get("set", false) else ""], pick.bind("way", w)])
	rows.append(["Danny", null, true])
	if Helper.hired():
		for q: Array in [["carry", "He carries bags"], ["engine", "He brings the truck round to the back"], ["watch", "He keeps watch, and buys you 30 seconds"]]:
			rows.append(["%s%s" % [q[1], ".  This one" if d.danny == q[0] else ""], pick.bind("danny", q[0])])
	else:
		rows.append(["He doesn't work here yet", null])
	rows.append(["Ruth", null, true])
	for q: Array in [["plans", "She gets the plans: one guard and one camera less, and the lock goes quicker"], ["phone", "She keeps the alarm company talking for 35 seconds"]]:
		rows.append(["%s%s" % [q[1], ".  This one" if d.ruth == q[0] else ""], pick.bind("ruth", q[0])])
	rows.append(["Show it on the map", func() -> void:
		Hideout.me.m.waypoint = Bank.at(12.0, -1.4) + Vector3.UP * 1.5
		Game.notice.emit("It's on the map")
		page()])
	Hideout.page("The Mercer Savings Bank", "It's on the wall. That doesn't mean it's a good idea", rows)


func start() -> void:
	part = o.get("part", "")
	way = o.get("way", m.tasks.made.get("way", Settings.user_args.get("way", data().way)) if story else data().way)
	home = Bank.at(12, 7)
	own_key = true
	Badge.lent = story and way == "front" and part in ["in", "load"]
	Rooftops.lent = story
	Docks.lent = Docks.lent or (story and part in ["run", "ship"])
	var b := Bank.me
	b.job = self
	b.shut = true
	if not b.near and part in ["", "in", "load"] and Game.player_pos().distance_to(home) < 100.0:
		b._make()
	match part:
		"in", "": _begin_in()
		"load": _begin_load()
		"run": _begin_run()
		"ship": _begin_ship()


# ---------------------------------------------------------------- with others

func _names() -> Dictionary:
	return data().get("parts", {}) if Net.me else {}


func shown() -> Dictionary:
	if story or not Bank.me.near:
		return {}
	var b := Bank.me
	var d := {"way": way, "doors": {}, "cams": b.cams.map(func(c: Dictionary) -> bool: return c.on), "vault": b.bags.size(), "truck": bags, "rope": not wire.is_empty(), "stage": stage, "loud": loud, "parts": _names(), "brake": brake}
	for id: String in b.doors:
		d.doors[id] = [b.doors[id].open, not b.doors[id].leafs.is_empty() and not b.doors[id].leafs[0][0].visible]
	if plate and is_instance_valid(plate.fixed):
		plate.story = false
		d.plate = plate.shown()
		plate.story = true
	return d


## The copy on another PC: the same doors, bags, rope and cable, and his own part of it in words.
func mirror(d: Dictionary, dt: float) -> void:
	var b := Bank.me
	if not is_instance_valid(b) or not b.near:
		return
	way = d.way
	if b.job == null:
		b.job = self
		b.shut = true
		b.clear_people()
	if b.job != self:
		return
	for id: String in d.doors:
		if b.doors.has(id):
			if d.doors[id][1] and b.doors[id].leafs[0][0].visible:
				b.torn(id)
			elif b.doors[id].open != d.doors[id][0]:
				b.open(id, d.doors[id][0])
	for i in mini(b.cams.size(), d.cams.size()):
		b.cams[i].on = d.cams[i]
	if b.bags.size() != d.vault:
		left = d.vault
		_bags_in()
	if bags != d.truck:
		bags = d.truck
		_show_bags()
	if d.rope and wire.is_empty():
		_wire_up()
	if d.loud and bell == null:
		bell = sound("car_alarm", Bank.at(12, 0, 5.0), 0.0, 160.0)
	if d.has("plate"):
		if plate == null:
			plate = BankPlate.new()
			plate.m = m
			plate.kind = "rip"
			plate.owner_ = self
			add_child(plate)
		plate.mirror(d.plate, dt)
	elif plate:
		plate.vanish()
		plate.queue_free()
		plate = null
	var v := Game.world.traffic.tow
	if p().car == v and p().rides <= 0 and d.stage in ["run", "home", "load"]:
		_weigh(v, dt)
	if v.speed > 5.0 and p().car == v:
		throw_cd -= dt


func vanish() -> void:
	_unwire()
	if plate:
		plate.vanish()
	super()
	_drop_bags()
	if is_instance_valid(Bank.me) and Bank.me.job == self:
		Bank.me.job = null
		Bank.me.shut = true


## The weight of it.
func _weigh(v: Vehicle, _dt: float) -> void:
	var f := v.linear_velocity * Vector3(1, 0, 1)
	if f.length() > 4.0:
		v.apply_central_force(-f.normalized() * bags * 330.0 * clampf(f.length() / 18.0, 0.0, 1.3))


## What somebody does goes quicker when it is his part.
func quick(what: String, seconds: float) -> float:
	return seconds * (0.75 if what in _names().values() else 1.0)


func joined(who: int) -> void:
	for n in Bank.me.up(): # a little more trouble for each
		n.hp = minf(140.0, n.hp + 12.0)
	var part_: String = _names().get(Lobby.me.name_of(who), "")
	if part_ != "":
		say("NICK", "%s is %s." % [Lobby.me.name_of(who), PARTS[part_]])


func quit() -> void:
	if over:
		return
	for j: Variant in given.values():
		if is_instance_valid(j):
			Joint.scrap(j)
	_unwire()
	if plate:
		plate.on = false
		plate._draw_line()
		bits.append_array(plate.bits)
		plate.queue_free()
	var go_on: bool = story and done
	if go_on: # the people stay for what comes next
		for e: Dictionary in crew:
			people.erase(e.n)
	else:
		_drop_bags()
	Badge.lent = false
	if is_instance_valid(Bank.me) and Bank.me.job == self:
		Bank.me.job = null
		if not story:
			Bank.me.shut = false
	if not story:
		data().until = REST if done else 240.0
		data().seed = randi() % 9000
		data().looked = {}
		if done:
			data().done = int(data().done) + 1
		if is_instance_valid(Bank.me):
			Bank.me.shut = true
		for e: Dictionary in crew:
			Bank.me.routes.erase(e.n)
		if Helper.me and Helper.me.side:
			Helper.me.side.lent = false
			if not was_out:
				Helper.me.side.home()
	super()


func bar() -> Array:
	if plate and plate.on:
		return plate.bar()
	if part == "run" or stage in ["run", "home"]:
		return [clampf(bags / float(BAGS), 0.0, 1.0), "Bags on the truck: %d" % bags]
	return [cover, "Unnoticed"] if stage in ["sneak", "keys", "herd", "real", "knock", "vault"] and not loud else []


# ---------------------------------------------------------------- every tick

func work(dt: float) -> void:
	if story:
		Badge.lent = way == "front" and part in ["in", "load"]
	line_cd -= dt
	throw_cd -= dt
	for id: String in ["danny", "sal"] if story else []: # these two stay where they are, whatever falls down
		var n: Variant = m.tasks.folk.get(id)
		if is_instance_valid(n) and n.state in [Npc.S.FLEE, Npc.S.WALK]:
			n.state = Npc.S.WAIT
			n.timer = 1e9
			n.human.play("idle")
	if story and Game.world.traffic.tow.hp <= 0.0: # without it nobody gets away
		fail("YOUR TRUCK IS DEAD")
		return
	if clock > 0.0:
		clock -= dt
		m.clock = clock
		if clock <= 0.0:
			clock = 0.0
			m.clock = -1.0
			say("RADIO", "All units, Mercer Savings Bank. All of them. The units, I mean.")
			alert(3 if story or home_run else 2)
	_crew(dt)
	match stage:
		"bell": _bell(dt)
		"drive": _drive_round()
		"knock": _knock(dt)
		"herd": _herd(dt)
		"real": _real(dt)
		"climb", "sky", "rope": _roof(dt)
		"sneak": _sneak(dt)
		"wall": _wall(dt)
		"fight": _fight(dt)
		"vault": _vault(dt)
		"load": _load(dt)
		"run": _run(dt)
		"home": _bring_home(dt)
		_: _ship(dt)


func _begin_in() -> void:
	var b := Bank.me
	var t := tonight()
	if story:
		guards = 3 - prep("eyes")
		clock = -1.0
	else:
		guards = t.guards
		left = t.bags
		roles = {"danny": data().danny if Helper.hired() else "", "ruth": data().ruth}
		if Helper.hired() and Helper.me.side:
			if Helper.busy():
				Helper.me.stop()
			was_out = Helper.me.side.out
			if Helper.me.side.out:
				Helper.me.side.lent = true
		if roles.ruth == "plans":
			guards = maxi(1, guards - 1)
	b.clear_people()
	for id in b.doors:
		b.open(id, false, true)
	for c in b.cams.size():
		b.cams[c].on = c < (2 - prep("plans") if story else maxi(0, int(t.cams) - (1 if roles.get("ruth") == "plans" else 0)))
	b.dark = story and prep("line") > 0
	if way != "wall":
		_guards()
	match way:
		"front":
			if story or Badge.owned():
				p().dress("cop", {})
			_bags_in()
			if not (p().car and p().car.is_police):
				unit = Game.world.police.make_unit("marked", Transform3D(Basis(Vector3.UP, PI * 0.5), Bank.at(3.0, 20.5, 0.05)))
				unit.keep = true
				unit.locked = false
				unit.hold()
				cars.append(unit)
			go("bell")
		"roof":
			_bags_in()
			go("climb")
		_:
			_bags_in()
			brake = true
			plate = BankPlate.new()
			plate.m = m
			plate.kind = "rip"
			plate.story = true # the cable running out is not the end of it
			plate.o = {"at": Bank.at(Halls.PLATE, Halls.DEEP, 0.0), "out": Bank.way(0, 1), "sort": "gate", "name": "the steel door", "worth": 1.0, "wanted": 1}
			plate.owner_ = self
			add_child(plate)
			plate.start()
			go("wall")


func _guards() -> void:
	var b := Bank.me
	b.open("guard", true, true)
	if guards > 0:
		b.guard(4.0, 12.3, Vector2(0, 1)).set_meta("dozes", way == "roof" and guards < 3)
	if guards > 1:
		b.guard(14.0, 9.0, Vector2(-1, 0), [Vector2(8.5, 9.0), Vector2(15.5, 8.8), Vector2(18.2, 11.4), Vector2(15.5, 8.8)])
	if guards > 2:
		b.guard(20.0, 3.4, Vector2(-1, 0), [Vector2(20.0, 4.6), Vector2(4.6, 4.6), Vector2(4.0, 2.2), Vector2(20.0, 2.2)])
	if guards > 3:
		b.guard(18.2, 11.6, Vector2(1, 0), [Vector2(20.5, 11.8), Vector2(18.2, 11.6)])


static func bag() -> Node3D:
	if not is_instance_valid(stock):
		stock = Node3D.new()
		var k := Kit.new()
		k.lathe(Mat.surf("denim", 3.0, Color(0.56, 0.48, 0.31), {"grime": 0.5, "expose": 0.0}), Vector3(0, -0.20, 0), PackedVector2Array([Vector2(0.0, 0.0), Vector2(0.18, 0.01), Vector2(0.215, 0.09), Vector2(0.20, 0.20), Vector2(0.12, 0.29), Vector2(0.05, 0.32), Vector2(0.085, 0.39), Vector2(0.0, 0.40)]), 12)
		k.lathe(Props.red(), Vector3(0, 0.105, 0), PackedVector2Array([Vector2(0.055, 0.0), Vector2(0.065, 0.012), Vector2(0.055, 0.024)]), 10)
		k.commit(stock, "bag", true)
	return stock.duplicate() as Node3D


func _bags_in() -> void:
	var b := Bank.me
	for q in b.bags:
		if is_instance_valid(q):
			q.queue_free()
	b.bags.clear()
	for i in mini(left, SPOTS.size()):
		var g := bag()
		b.add_child(g)
		g.position = Halls.bank(SPOTS[i][0], SPOTS[i][2], float(SPOTS[i][1]) + 0.22)
		g.rotation.y = i * 1.3
		b.bags.append(g)


# ---------------------------------------------------------------- being noticed

func _watch(dt: float) -> void:
	var b := Bank.me
	var w := b.watched()
	var calm := Badge.uniform() and way == "front"
	var rate: float = w[0]
	if calm and Bank.inside(p().global_position) in ["hall", ""]:
		rate = 0.0
	elif calm:
		rate = rate * 0.35 if w[1] is Npc else 0.0 # the cameras only see a policeman
	if p().grab.stage != "" and w[0] > 0.0:
		rate = 2.0
	for n in Joint.mates(): # the others are seen just as well
		if n.car == null and n.where().y < 2.6:
			var q := b.watched(n.where())
			var r: float = q[0]
			if n.worn == "uniform" and way == "front":
				r = 0.0 if Bank.inside(n.where()) in ["hall", ""] else r * 0.35 if q[1] is Npc else 0.0
			if r > rate:
				rate = r
				w = q
	cover = clampf(cover - rate * dt * 0.75 + (0.035 * dt if rate <= 0.0 else 0.0), 0.0, 1.0)
	if w[1] is Npc and rate > 0.0 and b.routes.has(w[1]): # he stops and looks
		var n: Npc = w[1]
		n._turn_to(p().global_position, dt * 0.6)
		b.routes[n].wait = 2.5
		if not n.has_meta("hm") and cover < 0.75:
			n.set_meta("hm", true)
			Game.shout(n, ["Carl? Is that you?", "Who's there? We're closed.", "Somebody there?"].pick_random(), 2.0)
	if cover <= 0.0:
		_alarm(w[1])
	for n in b.men:
		if is_instance_valid(n) and not loud and n.state == Npc.S.FIGHT:
			if not n.has_meta("scrap"):
				n.set_meta("scrap", age)
			elif age - float(n.get_meta("scrap")) > 3.5: # a scuffle can be heard
				_alarm(n)


## From here on everybody knows. It isn't over: there is a clock now.
func _alarm(by: Variant) -> void:
	if loud:
		return
	loud = true
	cover = 0.0
	if by is Npc and is_instance_valid(by):
		Game.shout(by, LOUD.pick_random(), 2.2)
	_ring()
	for n in Bank.me.up():
		n.led = false
		n.remove_meta("dozes")
		n.floor_y = Bank.FLOOR
		if n != p().grab.who:
			n._start_fight()
			n.timer = 1e9
	_clock_on(0.0)
	Game.notice.emit("They hit the alarm. The police will be here in %d seconds" % roundi(clock))


func _ring() -> void:
	if bell == null:
		bell = sound("car_alarm", Bank.at(12, 0, 5.0), 0.0, 160.0)


## How long there is, once somebody has noticed.
func _clock_on(more: float) -> void:
	if clock >= 0.0:
		return
	if story:
		clock = 95.0 + 20.0 * prep("line") + 15.0 * prep("plans") + more
	else:
		clock = maxf(40.0, float(tonight().clock) - 6.0 * Joint.extra()) + more + (30.0 if roles.get("danny") == "watch" else 0.0) + (35.0 if roles.get("ruth") == "phone" else 0.0)


## The ones who still have something to say about it.
func _awake() -> Array:
	return Bank.me.up().filter(func(n: Npc) -> bool: return not n.has_meta("away"))


# ---------------------------------------------------------------- in by the front door

func _bell(dt: float) -> void:
	var at := Bank.at(22.3, 14.4)
	goal("Set off the alarm: the red box by the back door", at)
	if p().car == null and flat(p().global_position, at) < 1.7 and keep_at("Hold to set off the alarm", 1.6, dt) or lend("bell", "Hold to set off the alarm", at, 1.7, 1.6):
		_ring()
		Bank.me.open("guard", true)
		if story:
			say("DANNY", DANNY.front)
		go("drive")


func _drive_round() -> void:
	var at := Bank.at(12.0, -6.0, 0.0)
	var v := p().car
	if v == null or not v.is_police:
		var u: Vehicle = unit if is_instance_valid(unit) else Badge.wheels()
		goal("Answer it. Get in the police car", u.global_position if u else at)
		if u == null or u.hp <= 0.0: # on foot it is, then
			goal("Answer it. Knock on the front door", at)
			if flat(p().global_position, Bank.at(12, -1.2)) < 2.0:
				go("knock")
		return
	goal("Answer the alarm. Stop in front of the bank", at)
	if flat(v.global_position, at) < 13.0 and absf(v.speed) < 1.5:
		go("knock")


func _knock(_dt: float) -> void:
	var at := Bank.at(12.0, -1.0)
	goal("Go to the front door", at)
	if asked < 0:
		return
	var b := Bank.me
	var n: Npc = b.up()[0] if not b.up().is_empty() else null
	if n == null: # nobody left to answer
		b.open("front")
		go("vault")
		return
	if t < 1.0:
		b.send(n, Vector2(12.0, 1.7), 2.0, Callable(), Vector2(0, -1))
	if p().car == null and flat(p().global_position, at) < 1.8 and flat(n.global_position, Bank.at(12, 1.7)) < 0.6 and p().can_act():
		b.open("front")
		asked = -1
		_question(n, 0)


func _question(n: Npc, i: int) -> void:
	Game.shout(n, ASK[i][0], 3.0, "GUARD")
	Badge.me.quiz_cd = 60.0
	var rows: Array = ASK[i][1].duplicate()
	var right: String = rows[0]
	rows.shuffle()
	Badge.me.put(n, rows, func(a: int) -> void:
		if a < 0:
			return
		var good: bool = rows[a] == right
		if not good:
			cover -= 0.42
			Game.shout(n, ["Huh.", "Is that a joke? It's late for a joke.", "...Right."].pick_random(), 2.0, "GUARD")
		if cover <= 0.0:
			_alarm(n)
			go("fight")
		elif i == 0:
			_question.call_deferred(n, 1)
		elif i == 1 and not good:
			_question.call_deferred(n, 2)
		else:
			_send_back())


func _send_back() -> void:
	var b := Bank.me
	var i := 0
	for n in b.up():
		b.routes[n].beat = []
		n.set_meta("away", true)
		b.send(n, [Vector2(2.2, 11.4), Vector2(3.4, 11.6), Vector2(2.0, 12.4), Vector2(3.0, 12.3)][i % 4], 2.3, Callable(), Vector2(0, 1))
		i += 1
	var first := b.up()[0]
	Game.shout(first, "You heard the officer. Carl, bring the cards.", 3.0, "GUARD")
	go("herd")


func _herd(_dt: float) -> void:
	var b := Bank.me
	var all := b.up().all(func(n: Npc) -> bool: return Bank.room(Bank.uv(n.global_position)) == "guard" and b.routes[n].path.is_empty())
	var at := Bank.at(5.0, 9.6)
	goal("Follow them to the back room" if not all else "Lock them in", at)
	if all and (flat(p().global_position, at) < 1.6 and ask("Shut the door and turn the key") or lend("lock", "Shut the door and turn the key", at, 1.6)):
		b.open("guard", false)
		Sfx.at("lock", at + Vector3.UP, 0.0, 0.8, 7.0)
		say("NICK", "It's for your own safety.")
		if o.get("real", true) if story else bool(tonight().real):
			_patrol()
			go("real")
		else:
			go("vault")


## The trouble with setting off an alarm: it is one.
func _patrol() -> void:
	real_ = man(["cop", {}], "mate", Bank.at(12.0, -7.0))
	Bank.me.lead(real_, [Bank.at(12.0, -2.5), Bank.at(12.0, 1.5), Bank.at(12.0, 3.6)], 1.7)
	Sfx.at("siren_yelp", Bank.at(4, -8, 1.0), -4.0, 1.0, 20.0)
	say("RADIO", "Car nine is at the bank. Car nine likes banks.")


func _real(_dt: float) -> void:
	if not is_instance_valid(real_) or real_.state != Npc.S.WAIT:
		if t > 2.0:
			_alarm(null)
			go("vault")
		return
	goal("That's a real one. Get rid of him", real_.global_position)
	if asked == -2:
		return
	if flat(p().global_position, real_.global_position) < 2.6 and Bank.me.routes.has(real_) and p().can_act() and t > 3.0:
		asked = -2
		Game.shout(real_, REAL[0], 3.0, "OFFICER")
		var rows: Array = REAL[1].duplicate()
		rows.shuffle()
		Badge.me.put(real_, rows, func(a: int) -> void:
			if a < 0:
				return
			if rows[a] == REAL[1][0]:
				Game.shout(real_, "You're a prince. I never saw the inside of it.", 2.6, "OFFICER")
				Bank.me.lead(real_, [Bank.at(12.0, 1.5), Bank.at(12.0, -4.0), Bank.at(-14.0, -4.0)], 1.6)
			else:
				Game.shout(real_, "I'm going to sit in my car and make a call.", 2.6, "OFFICER")
				Bank.me.lead(real_, [Bank.at(12.0, 1.5), Bank.at(12.0, -4.0), Bank.at(-14.0, -4.0)], 1.9)
				_clock_on(15.0)
				Game.notice.emit("He's making a call. The police will be here in %d seconds" % roundi(clock))
			go("vault"))


# ---------------------------------------------------------------- down from the roof

func _top() -> Vector3:
	var c := Halls.HOLE
	return Bank.at(c.get_center().x, c.position.y - 0.75, Halls.TOP)


func _wire_up() -> void:
	if not wire.is_empty() or Rooftops.me == null:
		return
	var c := Halls.HOLE.get_center()
	var path := PackedVector3Array([Bank.at(c.x, c.y, 2.35), Bank.at(c.x, c.y, Halls.TOP), _top()])
	wire = {"name": "Climb the rope", "back": "Slide down the rope", "path": path, "face": Bank.way(0, -1), "long": Rooftops._length(path), "kind": "ladder"}
	Rooftops.me.more.append(wire)
	var n := Node3D.new()
	var k := Kit.new()
	var hemp := Mat.surf("fabric", 0.6, Color(0.50, 0.40, 0.24))
	k.tube(hemp, PackedVector3Array([Bank.at(c.x, c.y, 2.3), Bank.at(c.x, c.y, Halls.TOP + 0.45), Bank.at(c.x, Halls.HOLE.position.y - 0.15, Halls.TOP + 0.45), Bank.at(4.6, 4.9, Halls.TOP + 0.5)]), 0.018, 6)
	k.commit(n, "rope", false)
	Game.world.add_child(n)
	bits.append(n)


func _unwire() -> void:
	if not wire.is_empty() and Rooftops.me:
		Rooftops.me.more.erase(wire)
	wire = {}


func _roof(dt: float) -> void:
	var up_there := p().global_position.y > 6.5 and Bank.room(Bank.uv(p().global_position)) != ""
	if stage == "climb" and lend("sky", "Hold to lift the skylight out", _top(), 1.5, 5.0): # he was up there first
		Bank.me.open("sky")
		_wire_up()
	if stage != "climb" and p().global_position.y < 6.5 and Bank.inside(p().global_position) == "" and p().car == null and p().grounded:
		go("climb")
	match stage:
		"climb":
			goal("Get onto the roof of the bank", _top())
			if up_there:
				go("rope" if Bank.me.doors.sky.open else "sky")
		"sky":
			goal("Open the skylight", _top())
			var long := 7.0 - 2.0 * prep("line") if story else 6.5 - 1.3 * Garage.level("tools")
			long = quick("roof", long)
			if flat(p().global_position, _top()) < 1.5 and up_there and keep_at("Hold to lift the skylight out", maxf(long, 2.5), dt) or lend("sky", "Hold to lift the skylight out", _top(), 1.5, maxf(long, 2.5)):
				Bank.me.open("sky")
				_wire_up()
				if story or roles.get("danny", "") != "":
					say("DANNY", DANNY.roof)
				go("rope")
		"rope":
			_wire_up()
			goal("Go down the rope. Quietly", _top())
			if Bank.inside(p().global_position) != "" and p().global_position.y < 2.5:
				if story:
					say("NICK", "Danny. It stops at two meters.")
					say("DANNY", "It's a metric rope.")
				Sfx.at("bodyfall_1", p().global_position, -8.0, 1.2, 5.0)
				for n in Bank.me.up(): # somebody comes and has a look
					if not n.has_meta("dozes") and flat(n.global_position, p().global_position) < 9.0:
						Bank.me.routes[n].wait = 1.5
						break
				go("sneak")


func _sneak(dt: float) -> void:
	_watch(dt)
	if loud:
		go("fight")
		return
	if not keys and lend("keys", "Take the vault keys", Bank.at(6.1, 13.0), 1.1):
		keys = true
		Sfx.at("lock", Bank.at(6.1, 13.0) + Vector3.UP * 1.4, -6.0, 1.6, 4.0)
		go("vault")
		return
	if Bank.inside(p().global_position) == "" and p().global_position.y < 3.0:
		goal("Go back in. Up the wall and down the rope", _top())
		return
	if not keys:
		var at := Bank.at(6.1, 13.0)
		goal("Take the vault keys from the guards' room. Grab people from behind", at)
		if flat(p().global_position, at) < 1.1 and ask("Take the vault keys"):
			keys = true
			Sfx.at("lock", at + Vector3.UP * 1.4, -6.0, 1.6, 4.0)
			go("vault")


# ---------------------------------------------------------------- through the wall

func _wall(dt: float) -> void:
	var v := Game.world.traffic.tow
	if v.hp <= 0.0:
		fail("YOUR TRUCK IS DEAD" if story else "Your truck is dead")
		return
	if plate.stage == "pull" and brake and p().car == v:
		v.hold()
		v.handbrake = true
		if not has_meta("told"):
			set_meta("told", true)
			if story:
				say("DANNY", DANNY.wall)
		goal("The handbrake is on. Of course it is")
		if keep_at("Hold to let off the handbrake", 0.9, dt):
			brake = false
			v.handbrake = false
			Sfx.at("clank", v.global_position + Vector3.UP, -6.0, 1.4)
		return
	if aboard(v) and p().car != v: # the one at the wheel has seen to it
		brake = false
	plate.run(dt)
	prompted = plate.prompted
	if plate.failed != "": # there is always more cable
		plate.failed = ""
		plate.cables = 1
		plate.go("hook")
		Game.notice.emit("You had one more in the toolbox")


func torn() -> void:
	Bank.me.torn("plate")
	left -= 0
	_ring()
	loud = true
	alert(1)
	_clock_on(10.0)
	_guards()
	Bank.me.open("vault", true, true) # they came to see what it was
	for n in Bank.me.up():
		n.remove_meta("dozes")
		Bank.me.send(n, Vector2(12.0 + randf_range(-0.7, 0.7), 11.4), 3.2, func() -> void:
			if is_instance_valid(n) and n.state == Npc.S.WAIT:
				n.led = false
				n._start_fight()
				n.timer = 1e9)
	if not Bank.me.up().is_empty():
		Game.shout(Bank.me.up()[0], "The wall! Somebody's got the WALL!", 2.6, "GUARD")
	go("fight")


func _fight(_dt: float) -> void:
	var on := _awake()
	spread(on)
	if on.is_empty():
		go("vault")
		return
	var near: Npc = on[0]
	for n: Npc in on:
		if n.dist_to_player() < near.dist_to_player():
			near = n
		if t > 6.0 and n.state in [Npc.S.WALK, Npc.S.WAIT, Npc.S.FLEE] and p().car == null and n.dist_to_player() < 16.0 and not n.grabbed() and not n.ghost:
			n.led = false
			n._start_fight()
			n.timer = 1e9
	goal("Put the guards to sleep", near.global_position)
	if clock == 0.0 and t > 60.0: # the money is what counts
		go("vault")


# ---------------------------------------------------------------- the vault

func _vault(dt: float) -> void:
	var b := Bank.me
	if not loud:
		_watch(dt)
		if loud:
			go("fight")
			return
	var here := Bank.inside(p().global_position)
	if way == "wall" or not b.is_shut("vault"):
		goal("Look in the vault", Bank.at(12.0, 11.0))
		if here == "vault" or Joint.mates().any(func(n: Nick) -> bool: return Bank.inside(n.where()) == "vault") or (story and flat(p().global_position, Bank.at(12.0, 9.6)) < 1.5):
			_in()
		return
	var at := Bank.at(12.0, 9.5)
	goal("Open the vault", at)
	var work_ := quick("vault", 5.0 + 4.0 * float(tonight().lock) + (0.0 if keys or way == "front" else 6.0))
	if lend("vault", "Hold to work the lock", at, 1.5, maxf(3.0, work_ * (0.7 if roles.get("ruth") == "plans" else 1.0) - 1.5 * Garage.level("tools"))):
		b.open("vault")
		return
	if here != "desk" or flat(p().global_position, at) > 1.5:
		return
	if story: # it swings by itself
		if ask("Turn the wheel"):
			b.open("vault")
			say("NICK", "It's open. It was already open.")
		return
	var long := work_
	if roles.get("ruth") == "plans":
		long *= 0.7
	if keep_at("Hold to work the lock", maxf(3.0, long - 1.5 * Garage.level("tools")), dt):
		b.open("vault")


func _in() -> void:
	if story:
		win(0, "")
		return
	_begin_load()


# ---------------------------------------------------------------- bags

func _begin_load() -> void:
	var b := Bank.me
	var v := Game.world.traffic.tow
	if not b.near:
		b._make()
	if story:
		left = BAGS
		bags = 0
		b.open("vault", true, true)
		if way == "wall":
			b.torn("plate")
		if o.get("clock", 0.0) > 0.0:
			clock = float(o.clock) + 12.0 * prep("line") + 8.0 * prep("plans")
	if b.bags.is_empty():
		_bags_in()
	if way != "wall":
		b.open("plate", true)
	if way != "wall" and (story or roles.get("danny") == "engine") and p().car != v:
		_truck_round(v)
	if story:
		_hire(m.tasks.who("danny", true), 2.5)
		_hire(m.tasks.who("sal", true), 4.0)
	elif roles.get("danny") == "carry" and Helper.hired() and is_instance_valid(Helper.me.man):
		var n := Helper.me.man
		if not Helper.me.side.out: # he came on foot
			Helper.me.side.start()
		Helper.me.side.lent = true
		if n.state == Npc.S.DRIVE:
			Helper.me.side._get_out()
		if n.state == Npc.S.WAIT:
			n.global_position = Bank.at(13.4, 15.6)
			n.floor_y = n.global_position.y
			n.reset_physics_interpolation()
			_hire(n, 2.0)
	if clock < 0.0:
		_clock_on(10.0)
	go("load")


## Danny has brought it round to the back.
func _truck_round(v: Vehicle) -> void:
	if v.hitch.load:
		v.hitch.release()
	m._move_car(v, Transform3D(Basis.looking_at(Bank.way(0, 1)), Bank.at(Halls.PLATE, Halls.DEEP + 2.0 + float(v.d.length) * 0.5, 0.05)))
	v.locked = false


func _hire(n: Npc, slow: float) -> void:
	if n == null:
		return
	n.keep = true
	n.state = Npc.S.WAIT
	n.timer = 1e9
	n.led = true
	crew.append({"n": n, "state": "go", "t": 0.0, "slow": slow, "bag": null})


## Where bags go on.
func _tail() -> Vector3:
	var v := Game.world.traffic.tow
	return v.to_global(Vector3(0, 0, float(v.d.length) * 0.5 + 0.5)) * Vector3(1, 0, 1)


func _shelf() -> Vector3:
	return Bank.at(12.0 + (-3.2 if left % 2 else 3.2), 11.4)


func _crew(dt: float) -> void:
	for e: Dictionary in crew:
		var n: Variant = e.n
		if not is_instance_valid(n) or n.state != Npc.S.WAIT or stage != "load":
			continue
		if Bank.me.routes.has(n) and not Bank.me.routes[n].path.is_empty():
			continue
		e.t += dt
		match e.state:
			"go":
				if e.t > e.slow:
					Bank.me.lead(n, [Bank.at(12.0, 15.0), Bank.at(12.0, 13.4) + Bank.way(1, 0) * (1.9 if left % 2 else -1.9), _shelf()], 1.9)
					e.state = "take"
					e.t = 0.0
			"take":
				if left <= 0:
					Bank.me.lead(n, [Bank.at(12.0, 13.4) + Bank.way(1, 0) * 1.9, Bank.at(12.0, 15.0), Bank.at(14.6, 16.2)], 1.9)
					e.state = "wait"
				elif e.t > 0.7:
					_take_out()
					e.bag = bag()
					n.human.add_child(e.bag)
					(e.bag as Node3D).position = Vector3(0, 1.05, 0.36)
					for s: String in ["L", "R"]:
						n.human.arm(s, Vector3(0.2 if s == "R" else -0.2, 0.98, -0.34), 1.0, {"fist": 0.4})
					var side := 1.9 if n.global_position.distance_to(Bank.at(16, 12)) < 5.0 else -1.9
					Bank.me.lead(n, [Bank.at(12.0, 13.4) + Bank.way(1, 0) * side, Bank.at(12.0, 15.0), _tail()], 1.5)
					e.state = "put"
					e.t = 0.0
			"put":
				if e.t > 0.4:
					if is_instance_valid(e.bag):
						e.bag.queue_free()
					n.human.free_arm("L")
					n.human.free_arm("R")
					_on_truck()
					e.state = "go"
					e.t = 0.0


func _take_out() -> void:
	left -= 1
	var g: Variant = Bank.me.bags.pop_back()
	if is_instance_valid(g):
		g.queue_free()
	Sfx.at("bodyfall_2", Bank.at(12, 12, 1.0), -12.0, 1.4, 4.0)


func _on_truck() -> void:
	bags += 1
	_show_bags()
	Sfx.at("bodyfall_1", _tail(), -9.0, 1.3, 5.0)


## In a heap behind the cab.
func _show_bags() -> void:
	var v := Game.world.traffic.tow
	var there := _shown(v)
	while there.size() > bags:
		there.pop_back().free()
	for i in range(there.size(), bags):
		var g := bag()
		g.set_meta("loot", true)
		v.visual.add_child(g)
		var row := i % 3
		var lay := i / 3
		g.position = Vector3((row - 1) * 0.46 + (0.12 if lay % 2 else 0.0), DECK.x + 0.22 + (lay / 2) * 0.30, DECK.y + (lay % 2) * 0.44)
		g.rotation = Vector3(0.1 * (i % 3), i * 1.7, 0.08 * (i % 2))


static func _shown(v: Vehicle) -> Array:
	return v.visual.get_children().filter(func(c: Node) -> bool: return c.has_meta("loot"))


func _drop_bags() -> void:
	bags = 0
	if Game.world and is_instance_valid(Game.world.traffic.tow):
		_show_bags()


func _load(_dt: float) -> void:
	var v := Game.world.traffic.tow
	var h := p().haul
	if v.hp <= 0.0:
		fail("YOUR TRUCK IS DEAD" if story else "Your truck is dead")
		return
	var here := p().global_position
	var need := 3
	if line_cd < 0.0 and story and line_i < 5:
		var q: Array = [["SAL", "Lift with your knees, kid. Mine are gone. I'll point."], ["DANNY", "He's not carrying anything! He's just pointing!"], ["SAL", "I carried this place for nine years."], ["NICK", "Less talk. More bags."], ["DANNY", "How many is enough? Is there an enough?"]][line_i]
		say(q[0], q[1])
		line_i += 1
		line_cd = 13.0
	if left > 0:
		for i in 3:
			var who := lend("take%d" % i, "Take a bag", [Bank.at(8.2, 11.8), Bank.at(15.8, 11.8), Bank.at(12.0, 12.5)][i], [2.0, 2.0, 1.4][i])
			if who != 0 and left > 0:
				_take_out()
				var j := Junk.treasure("bag", "bag of money", Bank.at(12.0, 12.0) + Vector3.UP)
				j.goods = "crime"
				j.set_meta("loot", true)
				bits.append(j)
				given[j.get_instance_id()] = j
				Joint.me.hand_to(j, who)
	if lend("put", "Put it on the truck", _tail(), 2.4, 0.0, 1):
		var j := Joint.me.thing
		if j == null or not given.has(j.get_instance_id()):
			j = null
			for q: Variant in given.values():
				if is_instance_valid(q) and flat(q.global_position, _tail()) < 4.0:
					j = q
		if j:
			given.erase(j.get_instance_id())
			bits.erase(j)
			Joint.scrap(j)
			_on_truck()
	if h.thing and h.thing.has_meta("loot"):
		goal("Put it on the truck (%d on it)" % bags, _tail())
		if p().car == null and flat(here, _tail()) < 2.4 and ask("Put it on the truck"):
			var j := h.thing
			h.drop()
			given.erase(j.get_instance_id())
			if j.body:
				j.body.queue_free()
			j.queue_free()
			_on_truck()
	elif way != "wall" and not story and flat(v.global_position, Bank.at(12.0, 17.0)) > 24.0:
		goal("Bring the truck round to the back", Bank.at(12.0, 20.0) if p().car == v else v.global_position)
	elif left > 0:
		goal("Carry the bags to the truck (%d on it, %d left)" % [bags, left], Bank.at(12.0, 12.4))
		if p().car == null and h.who == null and h.thing == null and Bank.inside(here) == "vault" and (flat(here, Bank.at(8.2, 11.8)) < 2.2 or flat(here, Bank.at(15.8, 11.8)) < 2.2 or flat(here, Bank.at(12.0, 12.5)) < 1.6) and ask("Take a bag"):
			_take_out()
			var j := Junk.treasure("bag", "bag of money", here + Vector3.UP * 1.0)
			j.set_meta("loot", true)
			j.goods = "crime"
			h.take(j)
			bits.append(j)
	else:
		goal("Get in the truck. That's all of it", v.global_position)
	if p().car == v:
		if bags < need:
			tell("Not for %d bag%s" % [bags, "" if bags == 1 else "s"])
		else:
			goal("Go, or get out and take some more. Every bag slows the truck down")
			if flat(v.global_position, Bank.at(12, 16)) > 16.0:
				_leave(v)
	elif aboard(v) and bags >= need and flat(v.global_position, Bank.at(12, 16)) > 16.0: # one of the others drives
		_leave(v)


func _leave(v: Vehicle) -> void:
	for e: Dictionary in crew:
		var n: Variant = e.n
		if not is_instance_valid(n):
			continue
		if is_instance_valid(e.bag):
			e.bag.queue_free()
		n.human.free_arm("L")
		n.human.free_arm("R")
		Bank.me.routes.erase(n)
		n.led = false
	if story:
		m.tasks.made["bags"] = bags
		_aboard(v)
		win(0, "")
		return
	if Helper.me and Helper.me.side: # he gets in by himself
		Helper.me.side.lent = false
	home_run = true
	if Game.wanted < 2:
		alert(2)
	clock = -1.0
	m.clock = -1.0
	go("run")


## Danny in front, Sal on top of the money.
func _aboard(v: Vehicle) -> void:
	var d := m.tasks.who("danny", true)
	if d and d.state != Npc.S.DRIVE:
		d.led = false
		d.ride(v, 1.0)
	m.mate = d
	var s := m.tasks.who("sal", true)
	if s and s.get_parent() != v:
		s.led = false
		s.state = Npc.S.DRIVE
		s.car = null
		s.collision_layer = 0
		s.collision_mask = 0
		s.reparent(v, false)
		s.set_meta("sits", true)
		s.transform = Transform3D(Basis(Vector3.UP, PI), Vector3(0.05, DECK.x + 0.42, DECK.y - 0.35))
		var u := s.human
		u.position = Vector3.ZERO
		u.play("sit", 0.8, 0.0)
		u.pose.sit = 1.0
		for q: String in ["L", "R"]:
			var k := 1.0 if q == "R" else -1.0
			u.arm(q, Vector3(k * 0.42, 0.35, -0.05), 1.0, {"fist": 0.7})
		s.reset_physics_interpolation()


## Off again.
static func get_down(n: Npc, at: Vector3) -> void:
	if n == null or not is_instance_valid(n):
		return
	if n.state == Npc.S.DRIVE and n.car:
		n.step_out(n.car, 1.0)
	elif n.has_meta("sits"):
		n.remove_meta("sits")
		n.reparent(Game.world.crowd, false)
		n.human.position = Vector3.ZERO
		n.human.pose.sit = 0.0
		n.human.pose.lean = Vector3.ZERO
		n.human.free_arm("L")
		n.human.free_arm("R")
		n.collision_layer = 4
		n.collision_mask = 1 | 2 | 4 | 8
	n.global_position = at
	n.floor_y = at.y
	n.rotation = Vector3.ZERO
	n.reset_physics_interpolation()
	n.state = Npc.S.WAIT
	n.timer = 1e9
	n.human.play("idle")


# ---------------------------------------------------------------- away with it

func _begin_run() -> void:
	var v := Game.world.traffic.tow
	bags = int(m.tasks.made.get("bags", 6))
	_drop_later(v)
	_aboard(v)
	_ring()
	alert(3)
	block_cd = 14.0 + 7.0 * prep("boat")
	go("run")


func _drop_later(_v: Vehicle) -> void:
	_show_bags()


func _run(dt: float) -> void:
	var v := Game.world.traffic.tow
	if v.hp <= 0.0:
		fail("YOUR TRUCK IS DEAD" if story else "Your truck is dead")
		return
	if bags <= 0:
		fail("THERE'S NO MONEY LEFT" if story else "There's no money left on the truck")
		return
	if not aboard(v):
		goal("Get back in the truck", v.global_position)
		return
	var f := v.linear_velocity * Vector3(1, 0, 1)
	if p().car == v and p().rides <= 0:
		_weigh(v, dt)
	block_cd -= dt
	if block_cd < 0.0 and f.length() > 8.0:
		block_cd = 26.0 + 8.0 * prep("boat") if Game.world.police.set_block() else 2.0
	var tail := _behind(v)
	if v.speed > 5.0 and Game.wanted > 0 and throw_cd <= 0.0 and bags > 2 and p().prompt == "" and tail != null:
		if ask("Throw a bag out behind you (%d left)" % bags):
			_throw(v, tail)
	if v.speed > 5.0 and chased() and throw_cd <= 0.0 and bags > 2 and tail != null and lend("throw", "Throw a bag out behind you", v.global_position, 6.0, 0.0, 2):
		_throw(v, tail)
	if story:
		if Game.wanted < 3:
			Game.set_wanted(3)
		if line_cd < 0.0 and line_i < 9:
			var q: Array = [["RADIO", "It's a tow truck. It's got a man sitting on it."], ["SAL", "Drive smoother! I'm sitting on eighty thousand dollars!"], ["DANNY", "Throw them one! Throw them a bag!"], ["SAL", "Don't you dare throw them a bag!"], ["RADIO", "They're closing the avenues. Most of the avenues."], ["DANNY", "Left! No. I don't know. Is it left?"], ["NICK", "I've lived here all my life, Danny."], ["RADIO", "Everybody except traffic. Fine. Traffic too."], ["DANNY", "I can smell the water. That's the water, right?"]][line_i]
			say(q[0], q[1])
			line_i += 1
			line_cd = 15.0
		goal("Three badges. Get the money to the pier", Waterfront.DROP)
		if v.global_position.z > Waterfront.WALL + 5.0 and absf(v.global_position.x - Waterfront.GATE) < 40.0:
			m.tasks.made["bags"] = bags
			Game.set_wanted(0)
			for u: Variant in Game.world.police.units.duplicate(): # the gate is down again before they get there
				if is_instance_valid(u) and u.global_position.distance_to(p().where()) < 90.0 and u.ai is PoliceDriver:
					u.ai.halt = 30.0
			win(0, "")
		return
	goal("Lose the police")
	if not chased() and t > 4.0:
		go("home")


func _bring_home(_dt: float) -> void:
	var v := Game.world.traffic.tow
	if chased():
		go("run")
		return
	if not aboard(v):
		goal("Get back in the truck", v.global_position)
		return
	goal("Bring the money to the yard (%d bags)" % bags, Mission.YARD)
	if flat(v.global_position, Mission.YARD) < 13.0 and absf(v.speed) < 1.6:
		win(bags * WORTH, "%d bags of Costa's money." % bags)


## The nearest police car behind the truck.
func _behind(v: Vehicle) -> Vehicle:
	var best: Vehicle = null
	for u: Variant in Game.world.police.units:
		if not is_instance_valid(u) or not u.ai is PoliceDriver or u.ai.halt > 0.0 or u.driver == null:
			continue
		var l := v.to_local(u.global_position)
		if l.z > 2.0 and l.length() < 48.0 and (best == null or l.length() < v.to_local(best.global_position).length()):
			best = u
	return best


## Nobody chases a truck with money lying in the street.
func _throw(v: Vehicle, tail: Vehicle) -> void:
	throw_cd = 3.5
	bags -= 1
	_show_bags()
	var at := v.to_global(Vector3(0, 0.6, float(v.d.length) * 0.5 + 0.6))
	var j := Junk.treasure("bag", "bag of money", at)
	j.release(v.linear_velocity * 0.45 + Vector3.UP * 2.0, Vector3(4, 1, 2), false)
	bits.append(j)
	var k := _paper()
	Game.world.add_child(k)
	k.global_position = at
	k.emitting = true
	bits.append(k)
	Sfx.at("whoosh", at, -4.0, 0.7)
	(tail.ai as PoliceDriver).halt = 14.0
	for u: Variant in Game.world.police.units: # and the one behind him runs into him
		if is_instance_valid(u) and u != tail and u.ai is PoliceDriver and u.global_position.distance_to(tail.global_position) < 16.0:
			u.ai.halt = 7.0
	if not has_meta("threw"):
		set_meta("threw", true)
		say("RADIO", "There's money on the road. I repeat, there's... I'm getting out.")
	Hints.tell("bag", true)


static func _paper() -> CPUParticles3D:
	var k := CPUParticles3D.new()
	var b := QuadMesh.new()
	b.size = Vector2(0.15, 0.065)
	var mt := StandardMaterial3D.new()
	mt.albedo_color = Color(0.30, 0.42, 0.28)
	mt.cull_mode = BaseMaterial3D.CULL_DISABLED
	mt.roughness = 0.9
	b.material = mt
	k.mesh = b
	k.amount = 90
	k.lifetime = 5.0
	k.one_shot = true
	k.explosiveness = 0.85
	k.spread = 70.0
	k.direction = Vector3.UP
	k.initial_velocity_min = 2.0
	k.initial_velocity_max = 6.0
	k.gravity = Vector3(0, -1.6, 0)
	k.damping_min = 0.6
	k.damping_max = 1.6
	k.angular_velocity_min = -300.0
	k.angular_velocity_max = 300.0
	k.angle_max = 360.0
	return k


# ---------------------------------------------------------------- the pier, and Sal

const PAD := Vector3(-30.0, 0.0, Waterfront.PAD_Z)

## The container that goes along with the ship.
static func put_box(shut_: float) -> Docks.Box:
	var b := Docks.Box.new(3, 1)
	Docks.me.add_child(b)
	b.global_position = PAD
	b.shut = shut_
	b._pose()
	Docks.me.boxes.append(b)
	return b


func _begin_ship() -> void:
	bags = int(m.tasks.made.get("bags", 6))
	Docks.me.sail = 500.0
	box = put_box(0.0)
	home = Vector3.INF
	_show_bags()
	_aboard(Game.world.traffic.tow)
	line_i = 0
	go("back")


func _mouth(out := 1.5) -> Vector3:
	return box.to_global(Vector3(0, 0, -box.size.z * 0.5 - out))


func _ship(dt: float) -> void:
	var v := Game.world.traffic.tow
	var sal := m.tasks.who("sal", true)
	match stage:
		"back":
			var at := _mouth(9.0)
			goal("Drive to the open container", at)
			if p().car == v and flat(v.global_position, _mouth(3.0)) < 14.0 and absf(v.speed) < 1.5:
				var side := v.global_basis.x * signf(v.to_local(_mouth()).x + 0.01) * 2.6
				get_down(m.tasks.who("danny", true), v.global_position + side)
				get_down(sal, v.global_position + side + v.global_basis.z * 1.5)
				say("DANNY", "Bags in the box. Then the box on the boat. I made a list.")
				_hire(m.tasks.who("danny", true), 0.0)
				go("fill")
		"fill":
			goal("Throw the bags in the container (%d left)" % (bags - 1), _mouth() if p().car == null else v.global_position)
			if p().car == null and flat(p().global_position, _mouth(0.5)) < 3.4 and keep_at("Hold to throw a bag in", 0.55, dt):
				bags -= 1
				_show_bags()
				var g := bag()
				box.add_child(g)
				var i := box.get_meta("n", 0) as int
				box.set_meta("n", i + 1)
				g.position = Vector3(-1.2 + (i % 4) * 0.75, 0.32 + (i / 8) * 0.38, box.size.z * 0.5 - 1.0 - (i / 4 % 2) * 0.6)
				Sfx.at("bodyfall_1", box.global_position, -6.0, 1.2, 7.0)
			if bags <= 1: # that one fell off the truck
				say("DANNY", "There's one left up here.")
				say("NICK", "Is there? I don't see one.")
				say("SAL", "That's far enough, boys. Stand over there. No. Over there.")
				say("SAL", "Nine years I waited. I'm not waiting for a list.")
				sal.led = false
				sal.gun = "revolver"
				sal.human.tool("revolver")
				line_cd = 6.0 # he talks first
				Bank.me.lead(sal, [_mouth(2.4)], 1.0)
				set_meta("wait", [_mouth(1.6), box.to_global(Vector3(0.3, 0, -box.size.z * 0.5 + 1.0))])
				go("trick")
		"trick":
			if has_meta("wait") and t > 9.0:
				Bank.me.lead(sal, get_meta("wait"), 1.5)
				remove_meta("wait")
			var l := box.to_local(sal.global_position)
			var in_ := l.z > -box.size.z * 0.5 + 0.6
			goal("He's going in to count it" if in_ else "Wait", _mouth())
			if in_ and line_i == 0:
				line_i = 1
				sal_t = 0.0
				say("SAL", "One. Two. Don't move. Three.")
				Bank.me.lead(sal, [box.to_global(Vector3(0, 0, box.size.z * 0.5 - 2.4))], 1.2)
			if line_i == 1:
				sal_t += dt
				if flat(p().global_position, _mouth(0.0)) < 3.6 and sal_t > 1.5 and ask("Shut the doors on him"):
					say("SAL", "Hey. Hey! Who turned off the... Nick? NICK!")
					_shut_in(sal)
				elif sal_t > 16.0: # he has counted them all
					say("SAL", "They're all here. You're not. Goodbye, Nick.")
					sal.led = false
					Bank.me.routes.erase(sal)
					sal.role = "thug"
					sal.gun = ""
					sal.human.tool("")
					sal.hp = 70.0
					sal.courage = 1.0
					sal.global_position = _mouth(0.6)
					sal._start_fight()
					sal.timer = 1e9
					say("NICK", "It isn't loaded, Sal. You sold me the bullets.")
					go("scrap")
		"scrap":
			goal("Settle it with Sal", sal.global_position)
			if sal.state == Npc.S.DOWN:
				if p().haul.who == sal:
					goal("Put Sal in the container", _mouth())
					if flat(p().global_position, _mouth(0.0)) < 3.0 and ask("Put him in with the money"):
						p().haul.drop()
						sal.global_position = box.to_global(Vector3(0, 0.2, 2.0))
						_shut_in(sal)
				else:
					goal("Pick Sal up", sal.lying_at())
					if flat(sal.lying_at(), _mouth(0.0)) < 3.4 and flat(p().global_position, _mouth()) < 3.0 and p().haul.who == null and t > 4.0 and p().prompt == "":
						if ask("Roll him in with the money"):
							_shut_in(sal)
			elif sal.state in [Npc.S.WALK, Npc.S.WAIT, Npc.S.FLEE] and p().car == null:
				sal._start_fight()
				sal.timer = 1e9
		"shut":
			box.swing(true, dt)
			goal("Signal the crane", _mouth(3.0))
			if box.shut >= 1.0 and flat(p().global_position, _mouth()) < 9.0 and p().car == null and ask("Wave to the crane man"):
				Crane.me.order(box, Docks.me.deck_spot(), func() -> void: go("sail"))
				say("CRANE MAN", "It's knocking. I do boxes. I don't do knocking. Fine.")
				go("lift")
		"lift":
			goal("Watch it go", box.global_position)
			if t > 70.0: # nobody waits longer than this for a crane
				Crane.me.job = {}
				Crane.me.carry_at_once(box, Docks.me.deck_spot())
				go("sail")
		"sail":
			goal("Watch it go", box.global_position)
			if t > 1.0 and not has_meta("horn"):
				set_meta("horn", true)
				Sfx.at("horn", Docks.me.ship.global_position + Vector3(0, 14, 0), 6.0, 0.28, 90.0)
				box.reparent(Docks.me.ship)
				Docks.me.sail = -1.0
			if t > 1.0:
				Docks.me.sail -= dt
			if t > 7.0:
				Docks.me.boxes.erase(box)
				win(0, "")


## He has the one place on the ship nobody can throw him out of.
func _shut_in(sal: Npc) -> void:
	Bank.me.routes.erase(sal)
	m.tasks.folk["sal"] = null
	Game.world.crowd.npcs.erase(sal)
	sal.queue_free()
	Sfx.at("door_close", _mouth(), 2.0, 0.5, 14.0)
	for i in 3:
		Sfx.at("bodyfall_%d" % (i % 3), _mouth(), -2.0, 0.7, 9.0, 1.0 + i * 0.4)
	if stage == "scrap":
		say("DANNY", "He wanted to be with the money.")
	else:
		say("DANNY", "He's in there. With all of it. He's got what he wanted!")
	go("shut")


# ---------------------------------------------------------------- the steel door on the cable

class BankPlate extends CrimeRip:
	var owner_: CrimeBank

	func _thing() -> Node3D: # it hangs there already: only something to hook on to
		return Node3D.new()

	func _hole() -> void:
		pass

	func _hook(v: Vehicle) -> void:
		bell = v if bell == null else bell # no alarm yet: the wire isn't on the door
		super(v)

	func anchor() -> Vector3:
		return super()

	func _out(v: Vehicle) -> void:
		for c in fixed.get_children():
			c.queue_free()
		var k := Kit.new()
		k.box(Mat.surf("paintedMetal", 1.2, Color(0.30, 0.32, 0.30), {"desat": 0.6}), Vector3(-1.4, 0.0, 0.0), Vector3(2.8, 2.72, 0.14))
		for x: float in [-1.32, -0.07, 1.18]:
			k.box(Props.steel(Color(0.40, 0.42, 0.44)), Vector3(x, 0.0, 0.12), Vector3(0.14, 2.72, 0.05))
		k.commit(fixed, "thing", true, 140.0)
		super(v)
		if body:
			body.linear_velocity = (hook_at() - anchor()).normalized() * 5.0 + Vector3.UP
		for j: Variant in goods:
			if is_instance_valid(j):
				bits.erase(j)
				if j.body:
					j.body.queue_free()
				j.queue_free()
		goods.clear()
		on = false
		_draw_line()
		owner_.torn()
