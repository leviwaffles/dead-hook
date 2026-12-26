class_name Derby extends Node3D
## The muddy lot: eight lent cars, one fence, and the last one that still moves has won. Alone in Free Roam the city's own drivers take the
## other places; with friends about, whoever signs up while the list is open gets one.
## In a LAN game it runs on the PC of whoever opened the list. Everybody drives and owns his own car; the drivers' cars are the opener's.
const CELL := Vector2i(-3, 3)
const DESK := Vector3(4.6, 0.15, 26.9)      # where one signs up, from the middle of the block
const HALF := Vector2(36.0, 19.0)           # the mud, each way
const FIELD := 8
const FEE := 100
const PURSE := 700
const SECOND := 250
const WRECK := 40                           # for each one that went out with your dent in it
const OPEN := 21.0                          # the list stays open this long with friends about
const IDLE := 30.0                          # whoever hits nobody for so long is out
const LONG := 300.0
const SHY := ["policebike", "sport", "cruiser", "courier", "scooter"]
const DRIVERS := ["Sal", "Dutch", "Mickey", "Tito", "Big Leon", "Cal", "Ox", "Jimmy", "Stan", "Rooster", "Preacher", "Vic", "Dolores", "Wanda"]
const FIELD_CARS := ["sedan", "yacht", "luxury", "midsize", "wagon", "personal", "coupe", "van", "pickup", "minivan", "muscle", "suv", "limo", "hearse"]
const HEAVY := ["tow", "boxtruck", "flatbed", "ambulance", "dually", "step", "bigsuv", "offroad"]
const GIANT := ["citybus", "bus", "garbage", "freight", "armored"]
static var me: Derby
var phase := ""                             # "", open, run, over
var boss := 0                               # who runs it
var list: Array[Dictionary] = []           # who, name, kind, color, car (number or 0), node, out, place, hits, last, by
var until := 0.0                            # open: when it starts. run: when it began. The common clock
var stats := {}
var told := {}
var roar := 0.0
var bed: AudioStreamPlayer3D
var stands: Array[MultiMeshInstance3D] = []
var seats: Array = []                       # [which mesh, number in it, place, how lively]
var beat := 0
var leave := -1.0                           # until I am taken out of my car
var asked := ""                             # the kind I want


func _enter_tree() -> void:
	me = self


func _exit_tree() -> void:
	if me == self:
		me = null


func _ready() -> void:
	name = "Derby"
	if Net.me:
		Net.me.told.connect(_told)
		Net.me.left.connect(_left)
		Net.me.tell(0, "derby?", [])


static func base() -> Transform3D:
	return Transform3D(Basis(Vector3.UP, PI if City.turned(CELL) else 0.0), City.cell_pos(CELL))


static func at(x: float, z: float, y := 0.15) -> Vector3:
	return base() * Vector3(x, y, z)


static func my_id() -> int:
	return Net.me.id if Net.me else 1


static func in_mud(p: Vector3) -> bool:
	var l := base().affine_inverse() * p
	return absf(l.x) < HALF.x + 1.0 and absf(l.z) < HALF.y + 1.0


## He sits in a lent car: nothing that happens there hurts him, and nobody calls the police.
static func riding(p: Player) -> bool:
	return is_instance_valid(p.car) and p.car.has_meta("derby")


var ticks := 0.0
## The clock it goes by: the common one with others about, alone one that stands still while the game does.
func now() -> float:
	return Net.common() if Net.me else ticks


func data() -> Dictionary:
	if not Save.house.has("derby"):
		Save.house.derby = {"won": 0, "wrecks": 0}
	return Save.house.derby


func runs() -> bool:
	return boss == my_id()


func mine() -> int:
	for i in list.size():
		if list[i].who == my_id():
			return i
	return -1


# ---------------------------------------------------------------- signing up

func offer(p: Player, jobs: Jobs) -> bool:
	if p.car:
		p.prompt = "Leave it outside. They lend you one"
		p.prompt_action = ""
		return true
	if phase in ["run", "over"]:
		p.prompt = "Wait till the mud settles"
		p.prompt_action = ""
		return true
	if phase == "open":
		var s := ceili((until - now()) * 0.001)
		if mine() >= 0:
			if runs():
				if jobs._ask(p, "Start now, with %d of you. By itself in %d" % [list.size(), s]):
					until = minf(until, now())
				return true
			p.prompt = "You're on the list. It starts in %d" % s
			p.prompt_action = ""
			return true
		if jobs._ask(p, "Sign up too: $%d. %d seconds left" % [FEE, s], FEE):
			_choose()
		return true
	if jobs._ask(p, "Demolition derby: $%d to enter, $%d to win" % [FEE, PURSE], FEE):
		_choose()
	return true


func _choose() -> void:
	var d := data()
	var rows: Array = [["Whatever they give me", _sign.bind("")]]
	for group: Array in [["Ordinary", FIELD_CARS], ["Heavy", HEAVY], ["Very heavy", GIANT]]:
		rows.append(["%s: %s" % [group[0], ", ".join((group[1] as Array).slice(0, 3).map(func(k: String) -> String: return str(CarSpecs.of(k).type).to_lower()))], _kinds.bind(group[1])])
	rows.append(["Everything else they have", _kinds.bind(CarSpecs.ALL.keys().filter(func(k: String) -> bool: return k not in FIELD_CARS + HEAVY + GIANT + SHY))])
	Hideout.page("Demolition derby", "Last one moving wins. Hit somebody every %d seconds. The others get cars of the same weight.%s" % [roundi(IDLE), " Won %d, most wrecked in one go %d" % [d.won, d.wrecks] if d.won + d.wrecks > 0 else ""], rows)


func _kinds(kinds: Array) -> void:
	var rows: Array = []
	for k: String in kinds:
		var s := CarSpecs.of(k)
		rows.append(["%s, %s" % [s.name, str(s.type).to_lower()], _sign.bind(k)])
	rows.append(["Back", _choose])
	Hideout.page("Take your pick", "They come out of the river, more or less", rows)


func _sign(kind: String) -> void:
	if Save.cash < FEE or phase not in ["", "open"] or mine() >= 0:
		return
	if kind == "":
		kind = (FIELD_CARS + HEAVY.slice(0, 3)).pick_random()
	Save.earn(-FEE, "Demolition derby")
	var c: Color = Traffic.COLORS.pick_random()
	var name_: String = Lobby.me.name_of(my_id()) if Net.me and Lobby.me else "Nick"
	if phase == "":
		boss = my_id()
		phase = "open"
		var friends := Net.me != null and not Net.me.nicks.is_empty()
		until = now() + (OPEN * 1000.0 if friends else 0.0)
		list = [_entry(boss, name_, kind, c)]
		if friends:
			Game.notice.emit("The others have %d seconds to sign up" % roundi(OPEN))
		_say(true)
	elif runs():
		list.append(_entry(my_id(), name_, kind, c))
	else:
		Net.me.tell(boss, "derby in", [name_, kind, c])


static func _entry(who: int, name_: String, kind: String, c: Color) -> Dictionary:
	return {"who": who, "name": name_, "kind": kind, "color": c, "car": 0, "out": false, "place": 0, "hits": 0, "last": 0.0, "by": -1, "made": false}


# ---------------------------------------------------------------- running it

func _physics_process(dt: float) -> void:
	beat += 1
	ticks += dt * 1000.0
	if Game.world == null or Game.world.player == null or Game.world.mission == null:
		return
	var near := Game.player_pos().distance_to(at(0, 0)) < 190.0
	if beat % 6 == 0:
		_people(near)
	if phase == "":
		return
	if runs():
		_lead(dt)
	_mine(dt)
	_sound(near, dt)


func _lead(_dt: float) -> void:
	var t := now()
	match phase:
		"open":
			if t >= until:
				_fill()
				phase = "run"
				until = t + 5000.0
				_say(true)
		"run":
			var moving := 0
			for i in list.size():
				var e := list[i]
				if e.out:
					continue
				var v := car(i)
				if v == null:
					if t > until + 6000.0:
						_fail(i, "gone")
					else:
						moving += 1
					continue
				if t < until:
					e.last = t
				if v.hp <= 0.0 or v.upside > 5.0:
					_fail(i, "wrecked")
				elif t - float(e.last) > IDLE * 1000.0:
					_fail(i, "idle")
				else:
					moving += 1
			if moving > 1 and t > until + LONG * 1000.0: # all night is not in it: the one in the best shape has it
				var best := -1
				for i in list.size():
					if not list[i].out and (best < 0 or car(i).hp > car(best).hp):
						best = i
				for i in list.size():
					if not list[i].out and i != best:
						_fail(i, "time")
				moving = 1
			if moving <= 1:
				for e in list:
					if not e.out:
						e.place = 1
				phase = "over"
				until = t + 9000.0
				_say(true)
		"over":
			if t > until:
				phase = ""
				_say(true)
				_clear()
	if beat % 10 == 0:
		_say()


func _left_in() -> int:
	return list.filter(func(e: Dictionary) -> bool: return not e.out).size()


func _fail(i: int, why: String) -> void:
	var e := list[i]
	if e.out:
		return
	e.place = _left_in()
	e.out = true
	e.why = why
	if e.by >= 0 and why == "wrecked" and now() - float(e.get("struck", 0.0)) < 25000.0:
		list[e.by].hits += 1
	_say(true)


## The game's own drivers take what is left, in cars about as heavy as those that are in already.
func _fill() -> void:
	var kg := 0.0
	for e in list:
		kg += float(CarSpecs.of(e.kind).kg) / list.size()
	var kinds: Array = CarSpecs.ALL.keys().filter(func(k: String) -> bool:
		var w := float(CarSpecs.of(k).kg)
		return k not in SHY and k != "limo" and w > kg * 0.72 and w < kg * 1.5)
	if kinds.size() < 3:
		kinds = GIANT + ["boxtruck"] if kg > 3000.0 else FIELD_CARS.duplicate()
	var names := DRIVERS.duplicate()
	names.shuffle()
	while list.size() < FIELD:
		list.append(_entry(0, names.pop_back(), kinds.pick_random(), Traffic.COLORS.pick_random()))
	var order := range(FIELD)
	order.shuffle()
	for i in list.size():
		list[i].slot = order[i]


## Where the one with this number stands at the start: against the fence, nose to the middle.
static func slot(n: int, kind: String) -> Transform3D:
	var a := TAU * (n + 0.5) / FIELD
	var d := Vector2(cos(a) * 1.7, sin(a)).normalized()
	var edge := minf((HALF.x - 1.4) / maxf(0.01, absf(d.x)), (HALF.y - 1.4) / maxf(0.01, absf(d.y)))
	var long: float = Mat.car_data[kind].length if Mat.car_data.has(kind) else 5.0
	var p := d * (edge - long * 0.5 - (1.5 if absf(d.x) > 0.3 and absf(d.y) > 0.3 else 0.0))
	return base() * Transform3D(Basis.looking_at(Vector3(-d.x, 0, -d.y)), Vector3(p.x, 0.25, p.y))


func car(i: int) -> Vehicle:
	var e := list[i]
	if is_instance_valid(e.get("node")):
		return e.node
	if Net.me and e.car != 0:
		var v := Net.me.share.vehicle(e.car)
		if v:
			v.set_meta("derby", i)
			v.keep = true
			e.node = v
			return v
	return null


func _make(i: int) -> Vehicle:
	var e := list[i]
	var tr := Game.world.traffic
	var v := tr.spawn(e.kind, slot(int(e.slot), e.kind), e.color, {"age": 0.75})
	v.keep = true
	v.locked = false
	v.has_alarm = false
	v.stolen = true
	v.engine_on = true
	v.lights_on = true
	v.mud = 0.74
	v.frail = clampf(0.95 / maxf(0.05, float(v.spec.hurt)), 0.55, 12.0) * maxf(1.0, sqrt(float(v.spec.kg) / 1700.0))
	e.frail = v.frail
	v.set_meta("derby", i)
	v.audio_on()
	v.make_spray()
	v.crashed.connect(func(f: float) -> void: _hit(i, v, f))
	e.node = v
	e.made = true
	if Net.me:
		e.car = Net.me.share.number(v)
		if not runs():
			Net.me.tell(boss, "derby car", [i, e.car])
	return v


## Two of them met. Only the owner of a car sees what it runs into.
func _hit(i: int, v: Vehicle, force: float) -> void:
	if phase != "run" or force < 2.0:
		return
	for b in v.get_colliding_bodies():
		if b is Vehicle and b.has_meta("derby"):
			if runs():
				_met(i, int(b.get_meta("derby")))
			else:
				Net.me.tell(boss, "derby hit", [i, int(b.get_meta("derby"))])
			if v.ai is DerbyDriver:
				v.ai.struck()
			if force > 5.0 and roar <= 0.0:
				roar = randf_range(1.6, 3.4)
				Sfx.at(Sfx.rand("crowd_cheer", 3) if randf() < 0.7 else Sfx.rand("crowd_gasp", 2), at(0, -25.0, 3.0), 2.0, randf_range(0.94, 1.05), 26.0)


func _met(i: int, j: int) -> void:
	if i >= list.size() or j >= list.size() or i == j or list[i].out or list[j].out:
		return
	var t := now()
	for q: Array in [[i, j], [j, i]]:
		list[q[0]].last = t
		list[q[0]].by = q[1]
		list[q[0]].struck = t


## Whom a driver goes for: somebody near, but never three after the same one.
func prey(v: Vehicle) -> Vehicle:
	var best: Vehicle = null
	var score := 1e9
	var after := {}
	for i in list.size():
		var o := car(i)
		if o and o != v and o.ai is DerbyDriver and is_instance_valid(o.ai.foe):
			after[o.ai.foe] = int(after.get(o.ai.foe, 0)) + 1
	for i in list.size():
		var o := car(i)
		if o == null or o == v or list[i].out:
			continue
		var s := o.global_position.distance_to(v.global_position) + randf() * 18.0 + float(after.get(o, 0)) * 16.0
		if s < score:
			score = s
			best = o
	return best


# ---------------------------------------------------------------- what this PC does for its own cars

func _mine(dt: float) -> void:
	var p := Game.world.player
	var t := now()
	var m := Game.world.mission
	for i in list.size():
		var e := list[i]
		var own: bool = e.who == my_id() or (e.who == 0 and runs())
		if not own:
			continue
		if phase == "run" and not e.made:
			var v := _make(i)
			if e.who == 0:
				Game.world.crowd.add_driver(v)
				v.driver.keep = true
				var a := DerbyDriver.new()
				a.v = v
				v.ai = a
				v.add_child(a)
			else:
				if p.state != Player.State.FOOT or p.car:
					v.hp = 0.0
				else:
					if p.haul.thing or p.haul.who:
						p.haul.drop()
					stats = {}
					m.jobs.quit()
					m.jobs.job = {"kind": "derby"}
					p._enter(v)
					v.engine_on = true
					v.lights_on = true
					p.hotwire = 0.0
		var v2 := car(i)
		if v2 == null:
			continue
		if phase == "run" and t < until:
			v2.hold()
		if e.has("frail"): # engines boil: from the second minute on they take less and less
			v2.frail = float(e.frail) * (1.0 + maxf(0.0, t - until - 45000.0) / 45000.0)
		if (e.out or phase == "over") and v2.ai is DerbyDriver:
			v2.ai.queue_free()
			v2.ai = null
			v2.hold()
		if e.out and v2.hp > 0.0 and e.who == 0:
			v2.hp = 0.0
			v2.engine_on = false
	var i := mine()
	if i < 0 or not list[i].made:
		return
	var e := list[i]
	var v := car(i)
	if v and p.car == v:
		p.arrest = 0.0
		if phase == "run" and t < until:
			v.hold()
			var s := ceili((until - t) * 0.001)
			if int(stats.get("count", 9)) != s and s <= 3:
				stats.count = s
				Sfx.ui("ui", -6.0, 0.8)
				Game.notice.emit(str(s))
			m._objective("They go when the count is out", Vector3.INF)
		elif phase == "run" and not e.out:
			if stats.get("count", 9) != 0:
				stats.count = 0
				Sfx.ui("ui", -2.0, 1.6)
				Game.notice.emit("Go")
			var idle := ceili(IDLE - (t - maxf(float(e.last), until)) * 0.001)
			m._objective("%d of %d still move%s" % [_left_in(), list.size(), ".  Hit somebody: %d" % idle if idle <= 15 else ("  You wrecked %d" % e.hits if e.hits > 0 else "")], Vector3.INF)
	elif phase == "run" and not e.out and not stats.has("quit"): # climbed out
		stats.quit = true
		if runs():
			_fail(i, "quit")
		else:
			Net.me.tell(boss, "derby quit", [i])
	if (e.out or phase == "over") and not stats.has("told"):
		stats.told = true
		leave = 2.6 if e.out else 5.0
		_result(e)
	if leave >= 0.0:
		leave -= dt
		if leave < 0.0:
			_step_out(p, v)


func _result(e: Dictionary) -> void:
	var sum: int = int(e.hits) * WRECK
	var place := int(e.place)
	var words: String = "You win" if place == 1 else ("Second" if place == 2 else ["You climbed out", "Nobody hit in %d seconds" % roundi(IDLE)][int(e.get("why", "") == "idle")] if e.get("why", "") in ["quit", "idle"] else "Out. %s of %d" % [["", "First", "Second", "Third", "Fourth", "Fifth", "Sixth", "Seventh", "Last"][clampi(place, 0, 8)], list.size()])
	if place == 1:
		sum += PURSE
	elif place == 2:
		sum += SECOND
	if sum > 0:
		Save.earn(sum, "Demolition derby")
	var d := data()
	if place == 1:
		d.won += 1
	d.wrecks = maxi(d.wrecks, e.hits)
	Save.keep()
	Sfx.ui("ui", -8.0, 1.3)
	Game.notice.emit("%s. %s" % [words, "$%d for %s. That makes $%s" % [sum, "it" if place <= 2 and e.hits == 0 else "%d wrecked" % e.hits if place > 2 else "that and %d wrecked" % e.hits, Style.money(Save.cash)] if sum > 0 else "Nothing for that"])


## Off the mud, to the fence beside the desk, where one can watch the rest.
func _step_out(p: Player, v: Vehicle) -> void:
	if Game.world.mission.jobs.job.get("kind", "") == "derby":
		Game.world.mission.jobs.quit()
	if is_instance_valid(v) and p.car == v:
		v.linear_velocity = Vector3.ZERO
		p._exit_car()
		v.stolen = true
		v.hold()
	if in_mud(p.global_position):
		p.place(at(DESK.x - 2.0, DESK.z - 1.4, 0.2), base().basis.get_euler().y)
		p.hp = maxf(p.hp, 40.0)


func _clear() -> void:
	var p := Game.world.player
	for i in list.size():
		var v := car(i)
		if v and p.car == v:
			_step_out(p, v)
		if v and not v.ghost:
			Game.world.traffic.remove(v)
	if Game.world.mission.jobs.job.get("kind", "") == "derby":
		Game.world.mission.jobs.quit()
	list.clear()
	stats = {}
	leave = -1.0
	boss = 0
	phase = ""
	told = {}


# ---------------------------------------------------------------- between the PCs

func _say(now_ := false) -> void:
	if Net.me == null:
		return
	var rows := list.map(func(e: Dictionary) -> Dictionary:
		var d := e.duplicate()
		d.erase("node")
		d.erase("made")
		d.erase("frail")
		return d)
	var d := {"phase": phase, "until": until, "list": rows}
	if now_ or d.hash() != told.get("hash", 0):
		told.hash = d.hash()
		Net.me.tell(0, "derby", [d])


func _told(from: int, what: String, a: Array) -> void:
	match what:
		"derby?":
			if phase != "" and runs():
				_say(true)
		"derby in":
			if phase == "open" and runs() and list.size() < FIELD:
				list.append(_entry(from, a[0], a[1], a[2]))
				Game.notice.emit("%s is on the list" % a[0])
				_say(true)
			else:
				Net.me.tell(from, "derby full", [])
		"derby full":
			Save.earn(FEE, "Demolition derby")
			Game.notice.emit("Too late. You get your $%d back" % FEE)
		"derby car":
			if runs() and a[0] < list.size():
				list[a[0]].car = a[1]
		"derby hit":
			if runs():
				_met(a[0], a[1])
		"derby quit":
			if runs() and a[0] < list.size():
				_fail(a[0], "quit")
		"derby":
			if runs() and from > my_id(): # both opened a list at the same moment: the lower number has it
				return
			_hear(from, a[0])


func _hear(from: int, d: Dictionary) -> void:
	if d.phase == "":
		if from == boss:
			_clear()
		return
	if boss != from:
		if runs() and phase == "open": # mine gives way, and I go on his list
			var e := list[mine()]
			list.clear()
			Net.me.tell(from, "derby in", [e.name, e.kind, e.color])
		boss = from
		if d.phase == "open":
			Game.notice.emit("%s opened the derby list. Sign up at the muddy lot, or watch" % Lobby.me.name_of(from))
	phase = d.phase
	until = d.until
	for i in (d.list as Array).size():
		if i < list.size() and list[i].who == d.list[i].who and list[i].name == d.list[i].name:
			var keep: int = list[i].car
			list[i].merge(d.list[i], true)
			if list[i].car == 0:
				list[i].car = keep
		elif i < list.size():
			list[i] = d.list[i]
			list[i].made = false
		else:
			var e: Dictionary = d.list[i]
			e.made = false
			list.append(e)


func _left(who: int) -> void:
	if phase == "":
		return
	if who == boss:
		Game.notice.emit("The derby went with %s" % Lobby.me.name_of(who))
		_clear()
	elif runs():
		for i in list.size():
			if list[i].who == who:
				if phase == "open":
					list.remove_at(i)
				else:
					_fail(i, "gone")
				return


# ---------------------------------------------------------------- the crowd on the benches

func _sound(near: bool, dt: float) -> void:
	roar -= dt
	if near and bed == null:
		bed = Sfx.loop3d("crowd_fight", self, -9.0, 30.0, 150.0)
		bed.global_position = at(0, -26.0, 3.0)
	if bed:
		bed.volume_db = lerpf(bed.volume_db, -4.0 if phase == "run" else -11.0, minf(1.0, dt * 2.0))
		if not near:
			bed.queue_free()
			bed = null


## A few dozen people cut out of two still poses each. They stand up and sit down again by themselves, which is all that is asked of them.
func _people(near: bool) -> void:
	var on := near and phase != ""
	if not on:
		if not stands.is_empty():
			for s in stands:
				s.queue_free()
			stands.clear()
			seats.clear()
			if bed:
				bed.queue_free()
				bed = null
		return
	if stands.is_empty():
		_sit_down()
	var t := Time.get_ticks_msec() * 0.001
	var wild := 1.0 if roar > 0.4 else 0.25
	for q: Array in seats:
		var s: Transform3D = q[2]
		var up: float = absf(sin(t * (2.0 + q[3] * 2.5) + q[3] * 40.0)) * 0.11 * wild * q[3]
		(q[0] as MultiMesh).set_instance_transform(q[1], s.translated(Vector3.UP * up).rotated_local(Vector3.UP, sin(t * 0.7 + q[3] * 30.0) * 0.25))


const FANS := ["denim", "jacket", "worker", "woman", "brown", "coat", "woman2", "hood"]
func _sit_down() -> void:
	var r := RandomNumberGenerator.new()
	r.seed = 21
	var places: Array[Transform3D] = []
	for side in 2:
		for row in 4:
			for i in 26:
				var x := -29.0 + i * 2.3 + r.randf_range(-0.5, 0.5)
				if side == 1 and absf(x) < 9.0:
					continue
				var z := (-23.4 - row * 1.35) if side == 0 else (23.2 + row * 1.35)
				places.append(base() * Transform3D(Basis(Vector3.UP, (PI if side == 0 else 0.0) + r.randf_range(-0.4, 0.4)), Vector3(x, 0.15 + 0.42 * (row + 1), z)))
	for i in range(places.size() - 1, 0, -1):
		var j := r.randi() % (i + 1)
		var q := places[i]
		places[i] = places[j]
		places[j] = q
	places.resize(mini(places.size(), [22, 44, 72][Settings.quality]))
	var kinds := FANS.size() * 2
	for k in kinds:
		var path := "res://assets/people/fans/%s_%d.res" % [FANS[k / 2], k % 2]
		if not ResourceLoader.exists(path):
			continue
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = load(path)
		var own: Array[Transform3D] = []
		for i in places.size():
			if i % kinds == k:
				own.append(places[i])
		if own.is_empty():
			continue
		mm.instance_count = own.size()
		for i in own.size():
			var tall := r.randf_range(0.95, 1.05)
			var f := own[i].scaled_local(Vector3.ONE * tall)
			mm.set_instance_transform(i, f)
			seats.append([mm, i, f, r.randf()])
		var n := MultiMeshInstance3D.new()
		n.multimesh = mm
		n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		n.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		var h: Array = Human.MODELS[FANS[k / 2]]
		for i in mm.mesh.get_surface_count():
			mm.mesh.surface_set_material(i, Human.cloth(h[0], str(mm.mesh.surface_get_name(i)), Color(0.8, 0.8, 0.8)))
		add_child(n)
		stands.append(n)
