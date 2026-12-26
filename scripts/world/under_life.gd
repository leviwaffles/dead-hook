class_name UnderLife extends Node3D
## The people below: the one in the booth, whoever waits, whoever rides, a man on two buckets, a preacher, a chess player, a hand in the wrong
## pocket, and those who live where no train stops. They walk along ways laid out for them; the street's own crowd knows nothing of them.
const SAY := {
	"jump": ["I saw that.", "It's a dollar. One dollar.", "The bar is not a suggestion."],
	"third": ["That's three. I'm picking up the phone.", "Three times, I count. I have nothing else to do in here."],
	"uniform": ["Go ahead, officer. Everybody else does.", "Evening, officer. The coffee's still bad."],
	"preacher": ["The end is coming. It's running eleven minutes late.", "He sees everything! Mostly He looks away!", "Repent! Or stand clear of the closing doors!", "I had a house. I had a boat. Now I have a crate."],
	"blessed": ["Bless you. I'm having soup."],
	"busker": ["Thank you. The left bucket is new.", "Same hands since nine.", "Requests are extra."],
	"chess": ["Sit. White goes first, and white is me.", "I play slow and I win slow."],
	"chess_win": ["Mate. It was mate four moves ago."],
	"chess_lose": ["Huh. I taught you that."],
	"dip": ["Easy. Easy! It fell into my hand."],
	"dip_half": ["Fine. Half. You drive a hard sleeve."],
	"robbed": ["My wallet! Thank you. I'd have noticed by Thursday."],
	"case": ["My case! You didn't open it? You didn't open it. Thank you."],
	"trader": ["Everything here fell off something.", "No refunds. No receipts. No daylight."],
	"home": ["You're letting the draft in.", "No train stops here. That's the point of it.", "Rent's fair.", "Keep your light down. People are asleep."],
	"wait": ["Eleven minutes, it said.", "You smell that? That's the good stairs.", "Is this the one that stops?", "I used to have a car."],
	"scared": ["Not on my train!", "Next stop. Please, next stop."],
	"money": ["This car's closed.", "Read the door. It says closed."],
}
const CLERK := ["woman", {"tint": Color(0.62, 0.64, 0.72)}]
const PREACHER := ["coat", {"tint": Color(0.30, 0.28, 0.24)}]
const BUSKER := ["denim", {"hood": true, "cloth": Color(0.16, 0.10, 0.05)}]
const PLAYER := ["brown", {"beanie": true, "tint": Color(0.55, 0.50, 0.42)}]
const DIP := ["jacket", {"hood": true, "cloth": Color(0.05, 0.05, 0.07)}]
const TRADER := ["woman2", {"hood": true, "cloth": Color(0.20, 0.14, 0.05)}]
const OWNER := ["coat", {"tint": Color(0.70, 0.66, 0.58)}]
const HOME := [["worker", {"beanie": true, "tint": Color(0.48, 0.44, 0.40)}], ["brown", {"tint": Color(0.44, 0.40, 0.36)}], ["denim", {"beanie": true, "tint": Color(0.46, 0.46, 0.44)}]]
const BELOW := [6, 10]                     # June Castile and Father Quill go all the way down
const WARES := ["bandage", "thermos", "flask", "jerky", "candy"]
var all: Array[Dictionary] = []            # {n, st, role, path, speed, train, at, yaw, pose, t}
var clerks := {}
var props := {}                            # station -> what was put there for them
var fill := 6.0
var talk := 5.0
var dip_t := 0.0
var case := {}                             # the briefcase: {node, train} while it lies there, {to} while the player has it
var rats: Array[Dictionary] = []
var looks := 0
var riders := {}                           # train -> true once it has its passengers


# ---------------------------------------------------------------- who is where

func _person(look: Array, at: Vector3, yaw: float, role: String, st: int, pose := "idle") -> Dictionary:
	var n := Game.world.crowd._new(look, "ped")
	n.keep = true
	n.led = true
	n.state = Npc.S.WAIT
	n.timer = 1e9
	n.global_position = at
	n.floor_y = at.y
	n.facing = yaw
	n.rotation.y = yaw
	n.reset_physics_interpolation()
	var e := {"n": n, "st": st, "role": role, "path": [], "speed": randf_range(1.25, 1.6), "train": null, "pose": "", "t": randf() * 8.0, "scare": 0.0}
	all.append(e)
	_pose(e, pose)
	return e


func _pose(e: Dictionary, pose: String) -> void:
	var h: Human = e.n.human
	if e.pose == pose:
		Below.note(e)
		return
	if e.pose == "sit":
		h.pose.sit = 0.0
		h.pose.lean = Vector3.ZERO
		h.position.y = 0.0
	if e.pose == "hang":
		h.free_arm("R")
	e.pose = pose
	Below.note(e)
	match pose:
		"sit":
			h.play("sit", 0.6, 0.0)
			h.ap.advance(0.0)
			h.pose.sit = 1.0
			h.position.y = -0.36
		"hang":
			h.play("idle")
			h.arm("R", Vector3(0.24, 1.90, -0.10), 1.0, {"fist": 0.9})
		"walk":
			pass
		_:
			h.play(pose)


func _look() -> Array:
	looks += 1
	return Crowd.LOOKS[(looks * 5 + 3) % Crowd.LOOKS.size()]


func _here(st: int, roles := []) -> Array:
	return all.filter(func(e: Dictionary) -> bool: return e.st == st and e.train == null and (roles.is_empty() or e.role in roles) and is_instance_valid(e.n) and e.n.alive())


static func way(st: int) -> float:
	return Under.at(Under.STATIONS[st].s).basis.get_euler().y


## A station has gone up: people for it.
func settle(st: int) -> void:
	var u := Under.me
	if not u.roots.has(st):
		return
	var root: Node3D = u.roots[st]
	var b := UnderBuild
	var r := RandomNumberGenerator.new()
	r.seed = st + 3
	var turn := way(st)
	var here := func(x: float, y: float, z: float) -> Vector3: return Under.spot(st, Vector3(x, y, z))
	var k := Kit.new()
	var body := UnderBuild.body(root)
	var wood := Mat.surf("wood", 1.2, Color(0.34, 0.24, 0.14), {"expose": 0.0, "grime": 0.6})
	props[st] = true
	var mine := not Below.theirs(root.global_position, -1, st)
	if Under.STATIONS[st].get("dead", false):
		if mine:
			people(st)
		return
	match st:
		0, 4:
			for i in 2: # the two buckets
				k.lathe(Props.enamel([Color(0.62, 0.60, 0.54), Color(0.55, 0.30, 0.05)][i], 0.7), Vector3(5.55 + i * 0.42, b.H, 12.1), PackedVector2Array([Vector2(0.0, 0.36), Vector2(0.135, 0.36), Vector2(0.14, 0.34), Vector2(0.165, 0.0)]), 16)
			k.box(wood, Vector3(5.5, b.H, 12.55), Vector3(0.5, 0.42, 0.42))
			k.lathe(Props.steel(), Vector3(6.5, b.H, 11.7), PackedVector2Array([Vector2(0.10, 0.0), Vector2(0.12, 0.12), Vector2(0.105, 0.12), Vector2(0.09, 0.02), Vector2(0.0, 0.02)]), 14)
			var drum := Node3D.new()
			root.add_child(drum)
			drum.position = Vector3(5.75, b.H + 0.5, 12.1)
			Sfx.loop3d("under_drum", drum, -5.0, 5.0, 34.0)
			UnderBuild.solid(body, Vector3(5.4, b.H, 11.95), Vector3(0.8, 0.4, 1.1))
		1:
			k.box(wood, Vector3(-12.3, b.P, 5.55), Vector3(0.6, 0.30, 0.5))
			k.box(Props.white(), Vector3(-11.45, b.P + 0.25, 6.45), Vector3(0.85, 0.75, 0.03))
			UnderBuild.text(root, Transform3D(Basis(Vector3.UP, PI), Vector3(-11.02, b.P + 0.78, 6.44)), "THE END", Color(0.5, 0.03, 0.02), 0.2, 0.7)
			UnderBuild.text(root, Transform3D(Basis(Vector3.UP, PI), Vector3(-11.02, b.P + 0.48, 6.44)), "IS DELAYED", Color(0.05, 0.05, 0.05), 0.14, 0.7)
			UnderBuild.solid(body, Vector3(-12.3, b.P, 5.55), Vector3(0.6, 0.30, 0.5))
		2:
			k.box(wood, Vector3(5.6, b.H, 11.6), Vector3(0.7, 0.55, 0.7))
			for i in 64:
				k.box(Props.white() if (i + i / 8) % 2 == 0 else Props.enamel(Color(0.04, 0.03, 0.03)), Vector3(5.67 + (i % 8) * 0.07, b.H + 0.55, 11.67 + (i / 8) * 0.07), Vector3(0.07, 0.012, 0.07), Color.WHITE, 4)
			for i in 15:
				k.lathe(Props.white() if i % 2 == 0 else Props.red(), Vector3(5.705 + (i * 5 % 8) * 0.07, b.H + 0.562, 11.705 + (i * 3 % 8) * 0.07), PackedVector2Array([Vector2(0.018, 0.0), Vector2(0.010, 0.02), Vector2(0.013, 0.05), Vector2(0.0, 0.06)]), 8)
			for z: float in [10.85, 12.5]:
				k.box(wood, Vector3(5.7, b.H, z), Vector3(0.5, 0.42, 0.42))
			UnderBuild.solid(body, Vector3(5.6, b.H, 11.6), Vector3(0.7, 0.55, 0.7))
	k.commit(root, "corner", false, 50.0)
	if mine:
		people(st)


## Everybody who belongs there.
func people(st: int) -> void:
	var u := Under.me
	if not u.roots.has(st):
		return
	var b := UnderBuild
	var r := RandomNumberGenerator.new()
	r.seed = st + 3
	var turn := way(st)
	var here := func(x: float, y: float, z: float) -> Vector3: return Under.spot(st, Vector3(x, y, z))
	if Under.STATIONS[st].get("dead", false):
		_person(TRADER, here.call(0.0, b.P, 6.15), turn + PI * 0.0, "trader", st)
		_person(HOME[0], here.call(-14.9, b.P, 5.75), turn + 0.5, "home", st)
		_person(HOME[1], here.call(11.4, b.P, 5.7), turn - 0.7, "home", st)
		_person(HOME[2], here.call(-9.9, b.P, 5.5), turn - PI * 0.4, "home", st, "crouch")
		return
	clerks[st] = _person(CLERK, here.call(b.BOOTH.x - 0.4, b.H, b.BOOTH.z + 0.1), turn + 0.35, "clerk", st)
	match st:
		0, 4:
			_person(BUSKER, here.call(5.75, b.H, 12.72), turn, "busker", st, "sit")
		1:
			_person(PREACHER, here.call(-12.0, b.P + 0.30, 5.8), turn, "preacher", st, "angry")
		2:
			_person(PLAYER, here.call(5.95, b.H, 12.7), turn, "chess", st, "sit")
	if case.has("to") and case.to == st:
		_person(OWNER, here.call(-6.0, b.P, 5.0), turn, "hollis", st, "look")
	var h := Regulars.hour()
	for id: int in BELOW:
		if st == 0 and not Regulars.missing(id) and Regulars.where(Regulars.card(id), h).place == "subway" and not (Regulars.me and Regulars.me.live.has(id)):
			var c := Regulars.card(id)
			var e := _person(c.look, here.call(-21.9 if id == 6 else 12.4, b.P, 5.98), turn, "regular", st, "sit")
			e.n.set_meta("who", id)
			Regulars.tag(e.n, c)
	for i in [3, 4, 6][Settings.quality]:
		var bench: bool = int(i) % 3 == 0
		var x: float = [-30.6, -22.8, -13.4, 20.8, 29.0, -5.0][i % 6] + r.randf_range(-0.5, 0.5)
		if bench:
			_person(_look(), here.call([-30.6, 21.0][i / 3 % 2] + 0.5, b.P, 5.98), turn, "wait", st, "sit")
		else:
			_person(_look(), here.call(x, b.P, r.randf_range(3.6, 5.2)), turn + r.randf_range(-0.6, 0.6), "wait", st, ["idle", "look", "phone"][0 if i % 2 == 0 else 1])


## Whether one of the regulars is somewhere below, or on the stairs.
func has(id: int) -> bool:
	return all.any(func(e: Dictionary) -> bool: return is_instance_valid(e.n) and int(e.n.get_meta("who", -1)) == id)


## One of those who come by here every night, down from the street and to a bench.
func take(n: Npc, id: int) -> void:
	n.keep = true
	n.led = true
	n.state = Npc.S.WAIT
	n.timer = 1e9
	n.set_meta("who", id)
	var g: float = UnderBuild.GATES[1 if id == 6 else 2]
	var x := -21.9 if id == 6 else 12.4
	var e := {"n": n, "st": 0, "role": "regular", "path": [], "speed": 1.35, "train": null, "pose": "", "t": 4.0, "scare": 0.0, "gate": g}
	e.path = [Vector3(-25.0, 0, 8.05), Vector3(-15.0, 0, 8.05), Vector3(-8.4, 0, g), Vector3(-5.6, 0, g), Vector3(-1.2, 0, 4.3), Vector3(8.0, 0, 4.3), Vector3(8.0, 0, 2.3), Vector3(x, 0, 2.3), Vector3(x, 0, 5.2)].map(func(q: Vector3) -> Vector3: return Under.spot(0, q))
	all.append(e)
	_pose(e, "walk")


func leave(st: int) -> void:
	for e in all.duplicate():
		if e.st == st and e.train == null:
			_gone(e)
	clerks.erase(st)
	props.erase(st)


func _gone(e: Dictionary) -> void:
	all.erase(e)
	var n: Variant = e.n
	if not is_instance_valid(n):
		return
	n.keep = false
	if n.ghost:
		return
	if n.held or n.tied or n.guest or n.grabbed():
		n.led = false
		return
	var to := Below.heir(n.global_position)
	var x := Net.me.share.ent(n) if to != 0 else null
	if x:
		n.keep = true
		Net.me.share.give(x, to, "under")
		return
	Game.world.crowd.npcs.erase(n)
	n.queue_free()


## Somebody who was in a fight down here and has nowhere to go.
func adopt(n: Npc) -> void:
	n.led = true
	n.keep = true
	n.role = "ped"
	n.gun = ""
	n.human.tool(false)
	n.state = Npc.S.WAIT
	n.timer = 1e9
	all.append({"n": n, "st": Under.station_of(n.global_position), "role": "ride", "path": [], "speed": 1.4, "train": Under.me.riding(), "pose": "?", "t": 0.0, "scare": 20.0})


## People for a train that comes out of the dark.
func board(t: Train) -> void:
	riders[t] = true
	if Below.theirs(t.cars[1].global_position, t.no, -1):
		return
	if t.money:
		for i in 2:
			var x := t.cars[3].global_transform
			var g := _person(Crowd.COP, x * Vector3([1.4, -1.0][i], 0.02, 0.0), x.basis.get_euler().y - PI * 0.5, "guard", -1, "look")
			g.train = t
			Below.note(g)
	for i in [5, 7, 9][Settings.quality]:
		var c: int = int(i) % (3 if t.money else 4)
		var x := t.cars[c].global_transform
		var side := 1.0 if randf() < 0.5 else -1.0
		if i % 3 != 2:
			var at: float = [-3.7, -1.9, 1.5, 3.3, -6.8, 6.9][(i * 5 + t.no) % 6]
			var e := _person(_look(), x * Vector3(at, 0.02, side * 1.10), x.basis.get_euler().y + (0.0 if side > 0.0 else PI), "ride", -1, "sit")
			e.train = t
			Below.note(e)
		else:
			var e := _person(_look(), x * Vector3([-4.4, 1.0, 4.2, -1.6][(i + c) % 4], 0.02, side * 0.55), x.basis.get_euler().y + (PI if side > 0.0 else 0.0), "ride", -1, "hang")
			e.train = t
			Below.note(e)
	if case.is_empty() and float(Under.own().case) <= 0.0 and randf() < 0.30:
		lay_case(t)


func lay_case(t: Train) -> void:
	var n := Node3D.new()
	t.cars[1].add_child(n)
	n.position = Vector3(-7.0, 0.455, 1.12)
	_case_mesh(n)
	case = {"node": n, "train": t}


func no_case() -> void:
	if case.has("node"):
		if is_instance_valid(case.node):
			case.node.queue_free()
		case = {}


static func _case_mesh(n: Node3D) -> void:
	var k := Kit.new()
	k.rbox(UnderBuild.plain("case", Color(0.12, 0.05, 0.025), 0.45), Vector3(-0.21, 0.0, -0.06), Vector3(0.42, 0.30, 0.12), 0.02)
	k.tube(UnderBuild.plain("dark", Color(0.035, 0.035, 0.04), 0.7), PackedVector3Array([Vector3(-0.06, 0.30, 0), Vector3(-0.05, 0.335, 0), Vector3(0.05, 0.335, 0), Vector3(0.06, 0.30, 0)]), 0.010, 6)
	for x: float in [-0.13, 0.13]:
		k.box(UnderBuild.plain("brass", Color(0.62, 0.46, 0.16), 0.3, 0.8), Vector3(x - 0.02, 0.24, -0.066), Vector3(0.04, 0.03, 0.01))
	k.commit(n, "case", false, 30.0)


func _empty(t: Train) -> void:
	riders.erase(t)
	for e in all.duplicate():
		if e.train == t:
			_gone(e)
	if case.has("node") and case.train == t:
		if is_instance_valid(case.node):
			case.node.queue_free()
		case = {}


# ---------------------------------------------------------------- every tick

func tick(dt: float) -> void:
	var u := Under.me
	var d := Under.own()
	if not Net.guest():
		d.case = maxf(0.0, float(d.case) - dt)
		d.rest = maxf(0.0, float(d.rest) - dt)
	_company(dt)
	var pos := Game.player_pos()
	var down := Under.below(pos)
	for t in u.trains:
		if t.live and not riders.has(t) and not t.cars.is_empty():
			board(t)
		elif not t.live and riders.has(t):
			_empty(t)
	if all.is_empty():
		return
	talk -= dt
	for e in all.duplicate():
		if not is_instance_valid(e.n):
			all.erase(e)
			continue
		_one(e, dt, pos)
		if e.train == null and Under.on_track(e.n.global_position) and e.n.state == Npc.S.WAIT:
			Under.me.law._edge(e.n, pos, true)
	if not down:
		return
	_boarding()
	_dip(dt)
	_rats(dt, pos)
	fill -= dt
	if fill <= 0.0:
		fill = randf_range(14.0, 26.0)
		var st := Under.station_of(pos)
		if st >= 0 and u.roots.has(st) and clerks.has(st) and _here(st, ["wait"]).size() < [3, 4, 6][Settings.quality]:
			_arrive(st)


## Somebody comes down from the street.
func _arrive(st: int) -> void:
	var e := _person(_look(), Under.spot(st, Vector3(UnderBuild.STAIR_END + 0.4, UnderBuild.H, 8.05)), way(st) - PI * 0.5, "wait", st, "walk")
	var g: float = UnderBuild.GATES.pick_random()
	e.gate = g
	e.path = [Vector3(-8.4, 0, g), Vector3(-5.6, 0, g), Vector3(-0.9, 0, 4.3), Vector3(7.5, 0, 4.3), Vector3(randf_range(9.0, 26.0) * [1.0, -1.0].pick_random(), 0, randf_range(3.4, 4.9))].map(func(q: Vector3) -> Vector3: return Under.spot(st, q))


## And somebody goes home.
func _go_up(e: Dictionary, st: int) -> void:
	var g: float = UnderBuild.GATES.pick_random()
	e.st = st
	e.role = "up"
	e.gate = g
	var l := Under.at(Under.STATIONS[st].s).affine_inverse() * (e.n as Npc).global_position
	var path := [Vector3(8.0, 0, 4.3), Vector3(-0.9, 0, 4.3), Vector3(-5.6, 0, g), Vector3(-8.4, 0, g), Vector3(-15.0, 0, 8.05), Vector3(-25.0, 0, 8.05)]
	if l.x < 7.0: # round the foot of the stairs
		path.push_front(Vector3(8.0, 0, 2.15))
		path.push_front(Vector3(l.x, 0, 2.15))
	e.path = path.map(func(q: Vector3) -> Vector3: return Under.spot(st, q))
	_pose(e, "walk")


func _one(e: Dictionary, dt: float, pos: Vector3) -> void:
	var n: Npc = e.n
	if n.ghost:
		return
	if n.state != Npc.S.WAIT or not n.led:
		if n.state == Npc.S.DOWN or n.held or n.grabbed() or n.stun > 0.0:
			return
		if n.state in [Npc.S.WALK, Npc.S.FLEE, Npc.S.REPORT] and n.global_position.y < -2.0: # nothing down here for the street's legs to follow
			n.led = true
			n.state = Npc.S.WAIT
			n.timer = 1e9
			n.reported_heat = 0.0
			e.scare = 6.0
			e.pose = "?"
			if e.train == null and Under.station_of(n.global_position) >= 0 and e.role != "clerk":
				_go_up(e, Under.station_of(n.global_position))
				e.speed = 3.6
		return
	if n.hp < 60.0 and e.role == "clerk":
		n.hp = 60.0
	var gap := n.global_position.distance_to(pos)
	if Game.world.player.car and gap < 2.6 and e.train == null and e.role != "clerk" and Game.world.player.car.linear_velocity.length() > 0.8: # a motorcycle, down here
		var v := Game.world.player.car.linear_velocity
		var side := v.cross(Vector3.UP).normalized()
		side *= 1.0 if side.dot(n.global_position - pos) >= 0.0 else -1.0
		if not n.test_move(n.global_transform.translated(Vector3.UP * 0.1), side * 0.3):
			n.global_position += side * dt * 2.6
		if talk <= 0.0:
			talk = 9.0
			Game.shout(n, SAY.scared.pick_random(), 2.0)
	if not e.path.is_empty():
		var to: Vector3 = e.path[0]
		if e.has("gate") and absf((Under.at(Under.STATIONS[e.st].s).affine_inverse() * n.global_position).x - UnderBuild.FARE) < 1.5 and absf(n.global_position.y - UnderBuild.H) < 0.5:
			Under.me.let(e.st, UnderBuild.GATES.find(e.gate), 1.0)
		if n.march(to, dt, e.speed):
			e.path.pop_front()
			if e.path.is_empty():
				_arrived(e)
		return
	e.t = float(e.t) - dt
	e.scare = float(e.scare) - dt
	if e.scare > 0.0:
		if e.pose != "sit":
			_pose(e, "crouch")
		return
	if e.pose == "crouch" and e.role != "home":
		_pose(e, "idle" if e.role != "ride" else "hang")
	if e.role == "regular" and e.t <= 0.0:
		e.t = 3.0
		var id := int(n.get_meta("who", 6))
		if Regulars.where(Regulars.card(id), Regulars.hour()).to != "subway": # due somewhere else
			_go_up(e, e.st)
			return
	var p := Game.world.player
	if gap < 7.0 and (p.action != "" and p.combat > 0.0 or p.weapon not in ["", "crowbar"] and p.action != "") and e.role != "clerk" and n.global_position.distance_to(pos) > 0.5:
		e.scare = 5.0
		if talk <= 0.0:
			talk = 7.0
			Game.shout(n, SAY.scared.pick_random(), 2.0)
	if e.train != null or e.pose == "sit":
		var l := n.to_local(pos + Vector3.UP * 1.5)
		n.human.pose.head_look = n.human.pose.head_look.lerp(Vector2(clampf(atan2(-l.x, -l.z), -0.9, 0.9), 0.0) if gap < 3.0 and l.z < 0.0 else Vector2.ZERO, 1.0 - exp(-dt * 3.0))
	match e.role:
		"preacher":
			if gap < 15.0 and e.t <= 0.0:
				e.t = randf_range(10.0, 17.0)
				Game.shout(n, SAY.preacher.pick_random(), 3.0)
		"busker":
			var beat := Time.get_ticks_msec() * 0.001 * TAU * 104.0 / 60.0
			for s: String in ["L", "R"]:
				var up := maxf(0.0, sin(beat + (0.0 if s == "L" else PI)))
				n.human.arm(s, Vector3(-0.17 if s == "L" else 0.17, 0.80 + up * 0.16, -0.50), 1.0, {"fist": 0.8})
		"wait", "home", "trader":
			if gap < 3.2 and talk <= 0.0 and e.t <= 0.0:
				talk = 16.0
				e.t = 60.0
				Game.shout(n, SAY[e.role].pick_random(), 2.6)


func _arrived(e: Dictionary) -> void:
	var n: Npc = e.n
	if e.role == "up" or e.role == "dip" and e.get("off", false):
		if Under.me.deep: # nobody up there to see it
			_gone(e)
			return
		all.erase(e)
		n.led = false
		if n.has_meta("who") and Regulars.me and not Regulars.me.live.has(int(n.get_meta("who"))): # on with their evening
			var id := int(n.get_meta("who"))
			Regulars.me._send(id, n, Regulars.where(Regulars.card(id), Regulars.hour()))
			return
		n.keep = false
		n.state = Npc.S.WALK
		n.floor_y = City.KERB
		Game.world.crowd.nearest_goal(n)
		return
	if e.has("in"): # aboard
		var t: Train = e.in
		e.erase("in")
		e.st = -1
		e.train = t
		e.role = "ride"
		_pose(e, "hang")
		return
	e.erase("gate")
	if e.role == "regular":
		n.global_position = Under.spot(0, Vector3(-21.9 if int(n.get_meta("who")) == 6 else 12.4, UnderBuild.P, 5.98))
		n.facing = way(0)
		n.rotation.y = n.facing
		_pose(e, "sit")
		return
	_pose(e, "idle")
	n.facing = way(e.st) + randf_range(-0.5, 0.5)
	n.rotation.y = n.facing


## Doors open: some get out, some get in.
func _boarding() -> void:
	for t in Under.me.trains:
		if not t.live or t.stop < 0:
			continue
		var st: int = Under.stops[t.stop].no
		if t.open > 0.95 and t.get_meta("at", -1) != t.stop:
			t.set_meta("at", t.stop)
			var out := all.filter(func(e: Dictionary) -> bool: return e.train == t and e.role == "ride" and e.scare <= 0.0 and is_instance_valid(e.n) and not e.n.ghost and e.n.state == Npc.S.WAIT)
			out.shuffle()
			var into := _here(st, ["wait"]).filter(func(e: Dictionary) -> bool: return e.path.is_empty() and not e.n.ghost and not e.get("robbed", false) and e.n.global_position.y < UnderBuild.P + 0.6)
			into.shuffle()
			for e: Dictionary in out.slice(0, 2):
				var l := _nearest_door(t, e.n.global_position)
				if l.is_empty():
					continue
				e.train = null
				e.st = st
				_go_up(e, st)
				e.path.push_front(l[1])
				e.path.push_front(l[0])
			for e: Dictionary in into.slice(0, 2):
				var l := _nearest_door(t, e.n.global_position)
				if l.is_empty() or e.n.global_position.distance_to(l[1]) > 9.0:
					continue
				e.path = [l[1], l[0]]
				e.in = t
				_pose(e, "walk")
		if t.into > Train.DWELL - 3.0: # too late
			for e in all:
				if e.get("in") == t and is_instance_valid(e.n) and t.holds(e.n.global_position) < 0:
					e.erase("in")
					e.path = []
					_pose(e, "idle")
				elif e.role == "up" and is_instance_valid(e.n) and t.holds(e.n.global_position) >= 0: # the doors were quicker
					e.role = "ride"
					e.train = t
					e.path = []
					_pose(e, "look")
				elif e.get("in") == t:
					e.path = []
					_arrived(e)


## The way through the nearest doorway: inside, and in front of it.
func _nearest_door(t: Train, p: Vector3) -> Array:
	var best := []
	var far := 1e9
	for i in (3 if t.money else 4):
		for x: float in UnderBuild.DOORS:
			var a: Vector3 = t.cars[i].global_transform * Vector3(x, 0.02, 0.55)
			if a.distance_to(p) < far:
				far = a.distance_to(p)
				best = [a, t.cars[i].global_transform * Vector3(x, -0.02, 2.2)]
	return best


## Danny tells the way, once. The dog has an opinion about the wind.
func _company(_dt: float) -> void:
	if not Under.below(Game.player_pos()):
		return
	if Sidekick.along() and is_instance_valid(Helper.me.man) and not Under.own().get("wrong", false) and Under.station_of(Game.player_pos()) < 0 and Game.player_pos().y < UnderBuild.P - 0.5 and Helper.me.man.dist_to_player() < 8.0:
		Under.own().wrong = true
		Game.shout(Helper.me.man, DANNY.way, 3.0)
	if is_instance_valid(Mutt.me) and Mutt.me.out:
		var windy := Under.me.blow > 0.45
		if windy and not gusty:
			Mutt.me.whine()
		gusty = windy
const DANNY := {"way": "Left. I know these tunnels. Definitely left."}
var gusty := false


# ---------------------------------------------------------------- the booth

func clerk_says(st: int, what: String) -> void:
	if clerks.has(st) and is_instance_valid(clerks[st].n) and clerks[st].n.alive():
		Game.shout(clerks[st].n, SAY[what].pick_random(), 2.4)


# ---------------------------------------------------------------- a hand in the wrong pocket

func _dip(dt: float) -> void:
	dip_t -= dt
	var them := all.filter(func(e: Dictionary) -> bool: return e.role == "dip")
	if them.is_empty():
		if dip_t <= 0.0:
			dip_t = randf_range(80.0, 170.0)
			var st := Under.station_of(Game.player_pos())
			var who := _here(st, ["wait"]).filter(func(e: Dictionary) -> bool: return e.pose == "idle" and not e.n.ghost and e.path.is_empty() and e.n.global_position.y < UnderBuild.P + 0.5) if st >= 0 and clerks.has(st) else []
			if not who.is_empty() and Game.wanted == 0:
				var v: Dictionary = who.pick_random()
				var l := Under.at(Under.STATIONS[st].s).affine_inverse() * (v.n as Npc).global_position
				var far_ := l.x + (13.0 if l.x > 7.0 or l.x < -14.0 else -13.0) # along the platform, not through the stairs
				var at := Under.spot(st, Vector3(clampf(far_, -34.0, 34.0), UnderBuild.P, clampf(l.z, 2.4, 5.8)))
				v.robbed = true
				var e := _person(DIP, at, way(st), "dip", st, "walk")
				e.victim = v
				e.path = [v.n.global_position - v.n.global_basis.z * -0.62 + v.n.global_basis.x * 0.25]
				v.t = 1e9
		return
	var e: Dictionary = them[0]
	if e.get("off", false) or not is_instance_valid(e.n) or not e.path.is_empty() or not e.n.led:
		return
	if not is_instance_valid(e.victim.n) or not e.victim.path.is_empty() or e.victim.n.global_position.distance_to(e.n.global_position) > 2.5:
		_off(e)
		return
	e.work = float(e.get("work", 0.0)) + dt
	e.n._turn_to(e.victim.n.global_position, dt)
	e.n.human.arm("R", Vector3(0.10, 1.02 + sin(e.work * 5.0) * 0.02, -0.52), minf(1.0, e.work), {"fist": 0.3})
	if e.work > 12.0:
		_off(e)


func _off(e: Dictionary) -> void:
	e.off = true
	e.victim.erase("robbed")
	e.victim.t = randf_range(40.0, 120.0)
	e.n.human.free_arm("R")
	e.speed = 2.0
	_go_up(e, e.st)
	e.role = "dip"


func _dip_page(e: Dictionary) -> void:
	var v: Dictionary = e.victim
	Hideout.page("A hand in the wrong pocket", "It isn't theirs. The pocket or the wallet", [
		["Grab the wrist", func() -> void:
			Game.set_mode(Game.Mode.PLAY)
			Game.shout(e.n, SAY.dip.pick_random(), 2.2)
			if is_instance_valid(v.n):
				Game.shout.call_deferred(v.n, SAY.robbed.pick_random(), 3.0)
			Save.earn(12)
			Game.notice.emit("They give you $12. It was in the wallet")
			e.speed = 3.8
			_off(e)],
		["Ask for half", func() -> void:
			Game.set_mode(Game.Mode.PLAY)
			Game.shout(e.n, SAY.dip_half.pick_random(), 2.4)
			Save.earn(20)
			Game.notice.emit("$20, and you saw nothing")
			_off(e)],
		["Look at the posters", func() -> void:
			Game.set_mode(Game.Mode.PLAY)
			_off(e)],
	])


# ---------------------------------------------------------------- prompts

## True when somebody or something down here has the key.
func run(p: Player, dt: float) -> bool:
	var pos := p.global_position
	var key := Input.is_action_just_pressed("interact")
	for t in Under.me.trains: # the end door, with a yellow one behind it
		if t.live and t.money and t.loose < 0.0 and not t.hatched and t.holds(pos) == 2 and (t.cars[2].global_transform.affine_inverse() * pos).x < -6.4:
			p.prompt = "Kick the door of the money car in"
			p.prompt_action = "shove"
			if Input.is_action_just_pressed("shove"):
				var c := Game.world.mission.crimes
				c.begin("money", {"train": t}, c.spots.filter(func(s: Dictionary) -> bool: return s.kind == "money")[0])
			return true
	if p.haul.who or p.haul.thing or p.grab.stage != "":
		return false
	if case.has("node") and is_instance_valid(case.node) and pos.distance_to(case.node.global_position) < 1.5:
		p.prompt = "Pick up the briefcase"
		if key:
			_take_case()
		return true
	var best := {}
	var far := 2.1
	for e in all:
		if e.role in ["busker", "preacher", "chess", "trader", "dip", "hollis", "regular"] and is_instance_valid(e.n) and e.n.state == Npc.S.WAIT and e.n.led and not (e.n.ghost and e.role == "dip") and not (e.role == "hollis" and not case.has("to")):
			var reach := 2.6 if e.role in ["trader", "chess", "busker"] else 2.1
			var gap := pos.distance_to(e.n.global_position)
			if gap < minf(reach, far + 0.5) and gap < best.get("gap", 99.0):
				best = {"e": e, "gap": gap}
	if best.is_empty():
		return _stores(p, dt)
	var e: Dictionary = best.e
	match e.role:
		"busker":
			p.prompt = "Drop a dollar in the can"
			if key and Save.cash > 0:
				Save.earn(-1)
				Sfx.at("under_click", pos + Vector3.UP * 0.5, -8.0, 1.7, 4.0)
				Game.shout(e.n, SAY.busker.pick_random(), 2.2)
		"preacher":
			p.prompt = "Give the preacher a dollar"
			if key and Save.cash > 0:
				Save.earn(-1)
				p.breath = maxf(p.breath, 45.0)
				Game.shout(e.n, SAY.blessed.pick_random(), 2.2)
				e.t = 20.0
		"chess":
			p.prompt = "Play a game of chess for money"
			if key:
				Game.shout(e.n, SAY.chess.pick_random(), 2.4)
				_chess()
		"trader":
			p.prompt = "See what is for sale"
			if key:
				Game.shout(e.n, SAY.trader.pick_random(), 2.4)
				_trade()
		"dip":
			if e.get("off", false) or not e.path.is_empty():
				return false
			p.prompt = "Say something about that hand"
			if key:
				_dip_page(e)
		"hollis":
			p.prompt = "Hand over the briefcase"
			if key:
				Game.shout(e.n, SAY.case.pick_random(), 3.0)
				Save.earn(65, "A briefcase")
				Game.notice.emit("$65 and a handshake")
				Under.own().case = 900.0
				case = {}
				if not e.n.ghost:
					_go_up(e, e.st)
		"regular":
			p.prompt = "Say good evening"
			if key:
				Game.shout(e.n, Regulars.TALK.hello.pick_random(), 2.2)
	return true


func _take_case() -> void:
	var stops := Under.stops.filter(func(s: Dictionary) -> bool: return s.no != Under.station_of(Game.player_pos()))
	var to: Dictionary = stops.pick_random()
	if is_instance_valid(case.node):
		case.node.queue_free()
	if Net.me:
		Net.me.tell(0, "case taken", [])
	case = {"to": to.no}
	Hideout.page("Somebody's briefcase", "The tag says R. Hollis, and to ask at %s" % to.name, [
		["Take it back", func() -> void:
			Game.set_mode(Game.Mode.PLAY)
			Game.notice.emit("Hollis waits on the platform at %s" % to.name)
			if Under.me.roots.has(to.no):
				_person(OWNER, Under.spot(to.no, Vector3(-6.0, UnderBuild.P, 5.0)), way(to.no), "hollis", to.no, "look")],
		["Force the locks", func() -> void:
			Game.set_mode(Game.Mode.PLAY)
			case = {}
			Under.own().case = 900.0
			Save.earn(30)
			Game.notice.emit("$30, a sandwich, and a very sad letter")],
	])


func _chess() -> void:
	var rows := []
	for bet: int in [5, 20, 50]:
		rows.append(["Play for $%d" % bet, (func() -> void:
			Game.set_mode(Game.Mode.PLAY)
			var won := randf() < 0.40
			Save.earn(bet if won else -bet, "Chess")
			for e in all:
				if e.role == "chess" and is_instance_valid(e.n):
					Game.shout(e.n, SAY["chess_lose" if won else "chess_win"].pick_random(), 2.6)
			Game.notice.emit("You win $%d" % bet if won else "You lose $%d" % bet)) if Save.cash >= bet else null])
	Hideout.page("Chess", "They have been sitting here for eleven years", rows)


func _trade() -> void:
	var rows: Array = Goods.pocket(WARES, _trade)
	var d := Under.own()
	rows.append(["Ten tokens. $8. You have %d" % int(d.tokens), (func() -> void:
		Save.earn(-8, "Tokens")
		d.tokens = int(d.tokens) + 10
		Save.keep()
		Goods._again(_trade)) if Save.cash >= 8 else null])
	var junk := {"soda": 1, "chips": 1, "donuts": 3, "slice": 4, "sub": 5}
	for id: String in junk:
		if int(Goods.own().pocket.get(id, 0)) > 0:
			rows.append(["Swap %s for %d tokens" % [str(Goods.POCKET[id][0]).to_lower(), junk[id] * 2], func() -> void:
				Goods.own().pocket[id] = int(Goods.own().pocket[id]) - 1
				if int(Goods.own().pocket[id]) <= 0:
					Goods.own().pocket.erase(id)
				d.tokens = int(d.tokens) + junk[id] * 2
				Save.keep()
				Goods._again(_trade)])
	Hideout.page("A door on two crates", Goods.purse(), rows)


## The lockers in the track men's rooms, each good for something once.
func _stores(p: Player, _dt: float) -> bool:
	var q := Under.find(p.global_position)
	if q.y > UnderBuild.OUT - 1.0 or p.global_position.y > UnderBuild.B + 1.0:
		return false
	for c in Under.me.pieces:
		if c.way.is_empty() or c.way.kind != "store" or c.node == null:
			continue
		var w: Dictionary = c.way
		var at := Under.at(c.s) * Vector3(-(w.end as Vector2).x * 0.5 + 0.6, UnderBuild.B, UnderBuild.OUT - float(w.deep) - (w.end as Vector2).y + 1.0)
		if p.global_position.distance_to(at) > 1.3:
			continue
		var no := Under.WAYS.find(w)
		var done: Array = Under.own().stores
		if no in done:
			return false
		p.prompt = "Look through the lockers"
		if Input.is_action_just_pressed("interact"):
			done.append(no)
			var n: int = [22, 35, 18][no % 3]
			Save.earn(n)
			Under.own().tokens = int(Under.own().tokens) + 4
			Save.keep()
			Sfx.at("clank", at + Vector3.UP, -8.0, 0.9, 5.0)
			Game.notice.emit("$%d in a coffee can, and four tokens" % n)
		return true
	return false


# ---------------------------------------------------------------- rats

func _rats(dt: float, pos: Vector3) -> void:
	var q := Under.find(pos)
	if rats.is_empty():
		var k := Kit.new()
		var fur := UnderBuild.plain("rat", Color(0.055, 0.045, 0.04), 0.9)
		k.xf = Transform3D(Basis(Vector3.RIGHT, -PI * 0.5), Vector3(0, 0.045, 0.10))
		k.lathe(fur, Vector3.ZERO, PackedVector2Array([Vector2(0.0, 0.0), Vector2(0.040, 0.03), Vector2(0.046, 0.09), Vector2(0.030, 0.16), Vector2(0.018, 0.20), Vector2(0.0, 0.235)]), 9)
		k.xf = Transform3D.IDENTITY
		k.tube(UnderBuild.plain("tail", Color(0.16, 0.09, 0.08), 0.7), PackedVector3Array([Vector3(0, 0.03, 0.09), Vector3(0.02, 0.015, 0.17), Vector3(-0.02, 0.01, 0.27)]), 0.006, 5)
		var mesh := k.mesh()
		for i in 3:
			var m := MeshInstance3D.new()
			m.mesh = mesh
			m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			m.visibility_range_end = 26.0
			m.visible = false
			add_child(m)
			rats.append({"m": m, "s": 0.0, "z": 0.0, "way": 1.0, "t": 2.0 + i * 5.0})
	for r in rats:
		r.t = float(r.t) - dt
		var m: MeshInstance3D = r.m
		if m.visible:
			r.s = float(r.s) + dt * 3.4 * float(r.way) * (1.0 if fposmod(float(r.t), 1.3) > 0.35 else 0.0)
			var x := Under.at(r.s)
			m.global_transform = Transform3D(x.basis * Basis(Vector3.UP, -PI * 0.5 * float(r.way)), x * Vector3(0, UnderBuild.B, r.z))
			if r.t <= 0.0:
				m.visible = false
				r.t = randf_range(8.0, 24.0)
		elif r.t <= 0.0 and pos.y < UnderBuild.P + 1.0 and absf(q.y) < 8.0:
			r.way = [1.0, -1.0].pick_random()
			r.s = q.x - float(r.way) * 7.0 + randf_range(-3.0, 3.0)
			r.z = [-2.05, -1.0, 1.1].pick_random()
			r.t = 5.0
			m.visible = true
			if randf() < 0.4:
				Sfx.at("under_rat", Under.at(r.s) * Vector3(0, UnderBuild.B, r.z), -14.0, randf_range(0.9, 1.1), 3.0)
