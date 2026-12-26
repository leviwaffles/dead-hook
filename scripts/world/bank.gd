class_name Bank extends Node3D
## Everything in the Mercer Savings Bank that moves: doors, the vault, the skylight, cameras, and the people. The house itself is Halls.bank.
## In Free Roam it is open late, so anybody can walk in and look round. A job (CrimeBank) takes it over: its guards, its doors, its cameras.
## Places inside are u and v, as in Halls.
const FLOOR := Halls.FLOOR
const NEAR := 75.0
const CAMS := [[Vector2(17.2, 9.85), PI, "behind the counter"], [Vector2(0.75, 0.85), 0.5, "over the front door"], [Vector2(23.3, 5.6), PI * 1.12, "by the manager's office"]]
const POST := Vector2(10.0, 1.6)
const SAY := {
	"guard": ["Cameras are for insurance. I'm for show.", "Eleven years at this door. It's opened both ways the whole time.", "Don't lean on the ropes. Everybody leans on the ropes.", "If you see Carl in the back, he isn't asleep. He's listening."],
	"teller": ["We're open late on account of nobody coming in the day.", "The pens are on chains. People take the chains.", "Deposits here. Withdrawals there. Regrets, the manager.", "Next window, please. There's no one at it either."],
	"boss": ["Do you have an appointment? Nobody has an appointment.", "I go home at the same time every night. My wife calls it a schedule.", "The vault is from 1911. So is the lock. So is the man who fixes it."],
	"away": ["That's staff only, sir.", "Sir. Other side of the counter, please.", "Can I help you? Out there, I mean."],
}
static var me: Bank
var look_t := 0.0                          # how long the player has been standing about in there
var near := false
var doors := {}                            # name -> {leafs: [[node, way]], body, open, now, turn, axis}
var cams: Array[Dictionary] = []
var dark := false                          # the cameras are off
var men: Array[Npc] = []                   # guards
var folk: Array[Npc] = []                  # everybody else
var routes := {}                           # who walks: Npc -> {path, pace, beat, i, wait, look, then}
var job: Node                              # whose bank it is just now
var shut := false                          # closed tonight, story or not
var bags: Array[Node3D] = []
var said := 6.0
var stay := 0.0
var shoo := 0


func _init() -> void:
	me = self


func _exit_tree() -> void:
	if me == self:
		me = null


func _ready() -> void:
	global_transform = Transform3D(Basis(Vector3.UP, PI if City.turned(Halls.BANK) else 0.0), City.cell_pos(Halls.BANK))


## A place in there, in the city.
static func at(u: float, v: float, y := FLOOR) -> Vector3:
	return Badge.ground(Halls.BANK, Halls.bank(u, v, y))


static func way(u: float, v: float) -> Vector3:
	return (at(u, v) - at(0, 0)).normalized()


static func uv(p: Vector3) -> Vector2:
	var l := Transform3D(Basis(Vector3.UP, PI if City.turned(Halls.BANK) else 0.0), City.cell_pos(Halls.BANK)).affine_inverse() * p
	return Vector2(l.x - Halls.BANK_X, 30.0 - l.z)


## Which room a place is in: hall, desk (behind the counter), guard, vault, staff, or nothing.
static func room(q: Vector2) -> String:
	if q.x < 0.2 or q.x > Halls.WIDE - 0.2 or q.y < 0.2 or q.y > Halls.DEEP - 0.2:
		return ""
	if q.y < 7.45:
		return "hall"
	if q.y < 10.3:
		return "desk"
	return "guard" if q.x < 7.2 else "vault" if q.x < 16.7 else "staff"


static func inside(p: Vector3) -> String:
	return room(uv(p)) if p.y < 6.9 and p.y > -0.5 else ""


# ---------------------------------------------------------------- made when somebody comes near

func _physics_process(dt: float) -> void:
	if not Game.playing():
		return
	var gap := Game.player_pos().distance_to(at(12, 7))
	if gap < NEAR and not near:
		_make()
	elif gap > NEAR + 30.0 and near and (job == null or gap > 190.0):
		_unmake()
	for n: Variant in routes.keys():
		if not is_instance_valid(n):
			routes.erase(n)
		elif n.ghost:
			continue
		elif n.state != Npc.S.WAIT or n.grabbed():
			n.led = false
		elif n.led:
			_walk(n, dt)
	if not near:
		return
	_doors(dt)
	_cams(dt)
	if job == null:
		_public(dt)
		if is_open() and Game.world.mission.roaming() and Game.world.player.car == null and inside(Game.world.player.global_position) == "hall":
			look_t += dt
			if look_t > 5.0:
				look_t = -1e9
				CrimeBank.look()
		else:
			look_t = 0.0


func _make() -> void:
	near = true
	dark = false
	var wood := Mat.surf("wood", 1.2, Color(0.30, 0.17, 0.09), {"grime": 0.3})
	var brass := Props.steel(Color(0.62, 0.46, 0.20))
	var steel := Props.steel(Color(0.40, 0.42, 0.44))
	var dull := Mat.surf("paintedMetal", 1.2, Color(0.30, 0.32, 0.30), {"desat": 0.6})
	# the front: two leaves of wood with a window in each
	var leafs := []
	for s: float in [1.0, -1.0]:
		var n := _hinge(12.0 - s, 0.22)
		var k := Kit.new()
		k.box(wood, Vector3(0.0 if s > 0.0 else -0.99, 0, -0.03), Vector3(0.99, 1.0, 0.06))
		k.box(wood, Vector3(0.0 if s > 0.0 else -0.99, 2.6, -0.03), Vector3(0.99, 0.34, 0.06))
		for x: float in [0.0, 0.85]:
			k.box(wood, Vector3(s * x if s > 0.0 else -x - 0.14, 1.0, -0.03), Vector3(0.14, 1.6, 0.06))
		k.quad(Mat.glass(0.2), Vector3(s * 0.14, 1.0, 0), Vector3(s * 0.85, 1.0, 0), Vector3(s * 0.85, 2.6, 0), Vector3(s * 0.14, 2.6, 0))
		k.tube(brass, PackedVector3Array([Vector3(s * 0.92, 0.85, 0.07), Vector3(s * 0.92, 1.5, 0.07)]), 0.015, 6)
		k.commit(n, "leaf", false)
		leafs.append([n, s])
	_door("front", leafs, _wall(12.0, 0.22, Vector3(2.0, 3.0, 0.12)), 1.5)
	# the vault: a slab with a wheel on it
	var v := _hinge(Halls.PLATE - 1.05, 10.0)
	var plate := StandardMaterial3D.new() # plain brushed steel; a scanned texture made wood or stone of it
	plate.albedo_color = Color(0.20, 0.21, 0.22)
	plate.metallic = 0.7
	plate.roughness = 0.46
	var ring := plate.duplicate() as StandardMaterial3D
	ring.albedo_color = Color(0.48, 0.49, 0.50)
	ring.roughness = 0.32
	var kv := Kit.new()
	kv.rbox(plate, Vector3(0.02, 0, -0.16), Vector3(2.06, 2.28, 0.30), 0.02)
	for q: Array in [[0.92, 0.05], [0.72, 0.09]]:
		var disc := PackedVector2Array([Vector2(0, 0), Vector2(q[0], 0), Vector2(q[0], q[1]), Vector2(q[0] - 0.06, q[1] + 0.02), Vector2(0, q[1] + 0.02)])
		kv.xf = Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(1.05, 1.14, 0.13))
		kv.lathe(ring if q[0] > 0.8 else plate, Vector3.ZERO, disc, 32)
	for i in 5: # the wheel
		var a := i * TAU / 5.0
		kv.xf = Transform3D.IDENTITY
		kv.tube(brass, PackedVector3Array([Vector3(1.05, 1.14, 0.33), Vector3(1.05 + cos(a) * 0.30, 1.14 + sin(a) * 0.30, 0.33)]), 0.016, 6)
	var rim := PackedVector3Array()
	for i in 21:
		rim.append(Vector3(1.05 + cos(i * TAU / 20.0) * 0.30, 1.14 + sin(i * TAU / 20.0) * 0.30, 0.33))
	kv.tube(brass, rim, 0.018, 6)
	kv.cbox(brass, Vector3(1.05, 1.14, 0.28), Vector3(0.12, 0.12, 0.16))
	kv.cbox(Props.enamel(Color(0.03, 0.03, 0.03)), Vector3(1.05, 1.72, 0.25), Vector3(0.18, 0.18, 0.06))
	kv.commit(v, "leaf", true)
	_door("vault", [[v, -1.0]], _wall(Halls.PLATE, 10.15, Vector3(2.1, 2.3, 0.3)), 2.95)
	# the steel door to the yard
	var pl := _hinge(Halls.PLATE - 1.4, Halls.DEEP - 0.12)
	var kp := Kit.new()
	kp.box(dull, Vector3(0.01, 0.02, -0.08), Vector3(2.78, 2.76, 0.16))
	for x: float in [0.08, 1.33, 2.55]:
		kp.box(steel, Vector3(x, 0.02, -0.13), Vector3(0.14, 2.76, 0.05))
	for y: float in [0.6, 1.4, 2.2]:
		kp.box(steel, Vector3(0.02, y, -0.12), Vector3(2.76, 0.10, 0.04))
	kp.tube(brass, PackedVector3Array([Vector3(1.24, 1.15, -0.16), Vector3(1.24, 1.15, -0.26), Vector3(1.56, 1.15, -0.26), Vector3(1.56, 1.15, -0.16)]), 0.024, 6)
	kp.commit(pl, "leaf", true)
	_door("plate", [[pl, 1.0]], _wall(Halls.PLATE, Halls.DEEP - 0.12, Vector3(2.8, 2.8, 0.18)), 1.95)
	# the staff door, and the one to the guards' room
	var st := _hinge(Halls.BACK - 0.55, Halls.DEEP - 0.12)
	var ks := Kit.new()
	ks.box(dull, Vector3(0.01, 0.02, -0.03), Vector3(1.08, 2.31, 0.06))
	ks.cbox(brass, Vector3(0.98, 1.05, 0.0), Vector3(0.05, 0.14, 0.14))
	ks.commit(st, "leaf", true)
	_door("staff", [[st, 1.0]], _wall(Halls.BACK, Halls.DEEP - 0.12, Vector3(1.1, 2.35, 0.1)), 1.6)
	var gd := _hinge(4.4, 10.36)
	var kg := Kit.new()
	kg.box(wood, Vector3(0.01, 0.0, -0.03), Vector3(1.18, 2.38, 0.06))
	kg.box(Props.enamel(Color(0.75, 0.72, 0.62)), Vector3(0.40, 1.62, 0.032), Vector3(0.40, 0.12, 0.004))
	kg.cbox(brass, Vector3(1.08, 1.02, 0.0), Vector3(0.05, 0.12, 0.14))
	kg.commit(gd, "leaf", false)
	_door("guard", [[gd, 1.0]], _wall(5.0, 10.36, Vector3(1.2, 2.4, 0.1)), 1.5)
	doors.guard.open = true
	# the skylight
	var c := Halls.HOLE.get_center()
	var sk := Node3D.new()
	add_child(sk)
	sk.position = Halls.bank(c.x, Halls.HOLE.position.y, Halls.TOP + 0.12)
	var kk := Kit.new()
	var w := Halls.HOLE.size.x + 0.1
	var d := Halls.HOLE.size.y + 0.1
	for e: Array in [[-w * 0.5, 0.0, w, 0.07], [-w * 0.5, -d + 0.07, w, 0.07], [-w * 0.5, -d * 0.5, w, 0.05]]:
		kk.box(dull, Vector3(e[0], 0, float(e[1]) - 0.035), Vector3(e[2], 0.06, e[3]))
	for i in 4:
		kk.box(dull, Vector3(-w * 0.5 + i * (w - 0.06) / 3.0, 0, -d), Vector3(0.06, 0.06, d))
	kk.quad(Mat.glass(0.25), Vector3(-w * 0.5, 0.03, 0), Vector3(w * 0.5, 0.03, 0), Vector3(w * 0.5, 0.03, -d), Vector3(-w * 0.5, 0.03, -d))
	kk.commit(sk, "sky", false)
	var sb := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var bx := BoxShape3D.new()
	bx.size = Vector3(w, 0.2, d)
	cs.shape = bx
	sb.add_child(cs)
	add_child(sb)
	sb.position = Halls.bank(c.x, c.y, Halls.TOP + 0.05)
	doors.sky = {"leafs": [[sk, 1.0]], "body": sb, "open": false, "now": 0.0, "turn": 1.25, "axis": Vector3.RIGHT}
	for i in CAMS.size():
		_cam(i)
	if job == null and not shut and is_open():
		_people()


func _unmake() -> void:
	near = false
	for c in get_children():
		c.queue_free()
	doors.clear()
	cams.clear()
	bags.clear()
	for n: Variant in men + folk:
		if is_instance_valid(n) and n.ghost:
			continue
		if is_instance_valid(n) and n.state != Npc.S.DOWN and not n.held:
			Game.world.crowd.npcs.erase(n)
			n.queue_free()
	men.clear()
	folk.clear()
	routes.clear()


## Open to anybody: on a night that says so, and in Free Roam when nobody has just emptied it.
static func is_open() -> bool:
	if Game.world == null or Game.world.mission == null:
		return false
	return Game.world.mission.roaming() and CrimeBank.rested() and Game.wanted == 0


func _hinge(u: float, v: float) -> Node3D:
	var n := Node3D.new()
	add_child(n)
	n.position = Halls.bank(u, v, FLOOR)
	return n


func _wall(u: float, v: float, size: Vector3) -> StaticBody3D:
	var b := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var s := BoxShape3D.new()
	s.size = size
	cs.shape = s
	b.add_child(cs)
	add_child(b)
	b.position = Halls.bank(u, v, FLOOR + size.y * 0.5)
	return b


func _door(name_: String, leafs: Array, body: StaticBody3D, turn: float) -> void:
	doors[name_] = {"leafs": leafs, "body": body, "open": false, "now": 0.0, "turn": turn, "axis": Vector3.UP}


func open(name_: String, on := true, at_once := false) -> void:
	if not doors.has(name_):
		return
	var d: Dictionary = doors[name_]
	if d.open != on and not at_once:
		var p: Vector3 = d.body.global_position
		Sfx.at("clank" if name_ in ["vault", "plate"] else "door_open" if on else "door_close", p, 0.0 if name_ in ["vault", "plate"] else -8.0, 0.55 if name_ in ["vault", "plate"] else 0.95, 9.0)
	d.open = on
	if at_once:
		d.now = 1.0 if on else 0.0
		_pose(d)


func is_shut(name_: String) -> bool:
	return doors.has(name_) and doors[name_].now < 0.4


## The whole door is gone: somebody pulled it out.
func torn(name_: String) -> void:
	var d: Dictionary = doors[name_]
	d.open = true
	d.now = 1.0
	_pose(d)
	for l: Array in d.leafs:
		l[0].visible = false


func _pose(d: Dictionary) -> void:
	for l: Array in d.leafs:
		(l[0] as Node3D).rotation = (d.axis as Vector3) * float(l[1]) * float(d.turn) * smoothstep(0.0, 1.0, d.now)
	((d.body as StaticBody3D).get_child(0) as CollisionShape3D).disabled = d.now > 0.35


func _doors(dt: float) -> void:
	for id: String in doors:
		var d: Dictionary = doors[id]
		var want := 1.0 if d.open else 0.0
		if d.now != want:
			d.now = move_toward(d.now, want, dt * (0.55 if id in ["vault", "plate"] else 1.6))
			_pose(d)


# ---------------------------------------------------------------- cameras

func _cam(i: int) -> void:
	var c: Array = CAMS[i]
	var n := Node3D.new()
	add_child(n)
	n.position = Halls.bank(c[0].x, c[0].y, 3.05)
	var k := Kit.new()
	k.rbox(Props.enamel(Color(0.55, 0.53, 0.48), 0.5), Vector3(-0.07, -0.06, -0.30), Vector3(0.14, 0.13, 0.36), 0.015)
	k.lathe(Props.rubber(), Vector3(0, 0, -0.31), PackedVector2Array([Vector2(0, 0), Vector2(0.045, 0), Vector2(0.045, 0.03), Vector2(0, 0.03)]), 10)
	k.commit(n, "cam", false)
	var arm := Kit.new()
	arm.tube(Props.steel(), PackedVector3Array([Vector3(0, 0.07, 0), Vector3(0, 0.45, 0)]), 0.02, 6)
	arm.commit(n, "arm", false)
	var l := MeshInstance3D.new()
	var s := SphereMesh.new()
	s.radius = 0.014
	s.height = 0.028
	s.material = Mat.emissive(Color(1, 0.08, 0.04), 9.0)
	l.mesh = s
	l.position = Vector3(0.045, 0.045, -0.31)
	n.add_child(l)
	cams.append({"node": n, "uv": c[0], "yaw": c[1], "now": c[1], "on": true, "lamp": l, "t": randf() * TAU, "name": c[2], "seen": 0.0})


func _cams(dt: float) -> void:
	for c: Dictionary in cams:
		var live: bool = c.on and not dark
		c.lamp.visible = live
		if not live:
			continue
		c.t += dt * 0.45
		if c.seen <= 0.0:
			c.now = float(c.yaw) + sin(c.t) * 0.75
		c.seen = maxf(0.0, c.seen - dt)
		(c.node as Node3D).rotation = Vector3(-0.28, float(c.now) - PI * 0.5, 0) # u runs along x, v away from the street


## Whether something in here has a clear line from one place to another: only the walls round the back rooms are in the way.
func clear(a: Vector2, b: Vector2) -> bool:
	var ra := room(a)
	var rb := room(b)
	if ra == "" or rb == "":
		return false
	var fa := ra in ["hall", "desk"]
	var fb := rb in ["hall", "desk"]
	if fa and fb:
		return true
	if not fa and not fb:
		return ra == rb
	var back := rb if fa else ra
	var t := (10.3 - a.y) / (b.y - a.y) if absf(b.y - a.y) > 0.01 else 0.0
	var u := lerpf(a.x, b.x, clampf(t, 0.0, 1.0))
	match back:
		"guard": return u > 4.4 and u < 5.6 and not is_shut("guard")
		"vault": return u > Halls.PLATE - 1.05 and u < Halls.PLATE + 1.05 and not is_shut("vault")
	return u > 17.6 and u < 18.8


## How well the player can be seen by one camera or one person: 0 not at all, 1 right in front of them.
func eye_on(from: Vector2, dir: Vector2, reach: float, wide: float, who := Vector3.INF) -> float:
	var p := Game.world.player
	if who == Vector3.INF and (p.car or p.global_position.y > 2.6):
		return 0.0
	var q := uv(p.global_position if who == Vector3.INF else who)
	var gap := from.distance_to(q)
	if gap > reach or not clear(from, q):
		return 0.0
	if gap > 1.3 and (q - from).normalized().dot(dir) < wide:
		return 0.0
	return clampf(1.25 - gap / reach, 0.15, 1.0)


## By everybody and everything: the worst of it, and who.
func watched(who := Vector3.INF) -> Array:
	var best := 0.0
	var by: Variant = null
	for n in men:
		if is_instance_valid(n) and n.state == Npc.S.WAIT and not n.tied and not n.has_meta("dozes"):
			var f := -n.global_basis.z
			var e := eye_on(uv(n.global_position), (uv(n.global_position + f) - uv(n.global_position)).normalized(), 11.0, 0.42, who)
			if e > best:
				best = e
				by = n
	if not dark:
		for c: Dictionary in cams:
			if c.on:
				var e := eye_on(c.uv, Vector2(cos(c.now), sin(c.now)), 9.5, 0.86, who) * 0.7
				if e > 0.0:
					c.seen = 0.6
				if e > best:
					best = e
					by = c
	return [best, by]


# ---------------------------------------------------------------- people

func _person(look: Array, u: float, v: float, face: Vector2) -> Npc:
	var n := Game.world.crowd.spawn_at(look, "ped", at(u, v, FLOOR))
	n.global_position = at(u, v)
	n.floor_y = FLOOR
	n.keep = true
	n.state = Npc.S.WAIT
	n.timer = 1e9
	n.led = true
	n.courage = 0.2
	n.set_meta("regular", "bank")
	n.set_meta("stay", true)
	var d := way(face.x, face.y)
	n.facing = atan2(-d.x, -d.z)
	n.rotation.y = n.facing
	n.reset_physics_interpolation()
	n.human.play("idle")
	routes[n] = {"path": [], "pace": 1.25, "beat": [], "i": 0, "wait": 0.0, "look": face, "then": Callable()}
	return n


## A guard, and the places he walks past.
func guard(u: float, v: float, face: Vector2, beat := []) -> Npc:
	var n := _person(["guard", {}], u, v, face)
	n.courage = 1.0
	n.hp = 80.0
	n.might = 1.05
	routes[n].beat = beat
	routes[n].wait = randf_range(1.0, 4.0)
	men.append(n)
	return n


func up() -> Array[Npc]:
	return men.filter(func(n: Variant) -> bool: return is_instance_valid(n) and n.state != Npc.S.DOWN and not n.tied)


## From one place in here to another, by the doors.
static func path(a: Vector2, b: Vector2) -> Array:
	var gates := {"hall": [Vector2(17.4, 6.3), Vector2(17.4, 8.5)], "guard": [Vector2(5.0, 11.1), Vector2(5.0, 9.3)], "vault": [Vector2(12.0, 11.3), Vector2(12.0, 9.3)], "staff": [Vector2(18.2, 11.4), Vector2(18.2, 9.4)]}
	var ra := room(a)
	var rb := room(b)
	var out := []
	if ra != rb:
		if gates.has(ra):
			out.append_array(gates[ra])
		if gates.has(rb):
			out.append_array([gates[rb][1], gates[rb][0]])
	out.append(b)
	return out


func send(n: Npc, to: Vector2, pace := 1.4, then := Callable(), look := Vector2.ZERO) -> void:
	if not routes.has(n):
		routes[n] = {"path": [], "pace": pace, "beat": [], "i": 0, "wait": 0.0, "look": Vector2(0, -1), "then": Callable()}
	var r: Dictionary = routes[n]
	n.led = true
	n.remove_meta("dozes")
	r.path = path(uv(n.global_position), to)
	r.pace = pace
	r.then = then
	r.wait = 0.0
	if look != Vector2.ZERO:
		r.look = look


## Straight there, over open ground.
func lead(n: Npc, places: Array, pace := 1.4, then := Callable()) -> void:
	routes[n] = {"path": places, "pace": pace, "beat": [], "i": 0, "wait": 0.0, "look": Vector2.ZERO, "then": then}
	n.led = true
	n.state = Npc.S.WAIT
	n.timer = 1e9


func _walk(n: Npc, dt: float) -> void:
	var r: Dictionary = routes[n]
	if r.path.is_empty():
		if not r.has("still"):
			r.still = true
			n.human.play("idle")
		if (r.look as Vector2) != Vector2.ZERO:
			n._turn_to(n.global_position + way(r.look.x, r.look.y) * 3.0, dt * 0.4)
		if not r.beat.is_empty():
			r.wait -= dt
			if r.wait <= 0.0:
				r.i = (int(r.i) + 1) % r.beat.size()
				r.wait = randf_range(2.5, 5.0)
				r.path = path(uv(n.global_position), r.beat[r.i])
		return
	r.erase("still")
	var q: Variant = r.path[0]
	var to: Vector3 = at(q.x, q.y) if q is Vector2 else q
	if n.march(to, dt, r.pace):
		r.path.pop_front()
		if r.path.is_empty() and (r.then as Callable).is_valid():
			var f: Callable = r.then
			r.then = Callable()
			f.call()


## Evenings with the doors open.
func _people() -> void:
	if Net.me and Net.me.nicks.values().any(func(n: Nick) -> bool: return n.id < Net.me.id and not n.buf.is_empty() and n.where().distance_to(at(12, 7)) < NEAR + 25.0): # they are there already
		return
	guard(POST.x, POST.y, Vector2(0, -1))
	guard(20.0, 4.4, Vector2(-1, 0), [Vector2(20.0, 4.4), Vector2(4.0, 5.4), Vector2(4.0, 2.6)])
	var carl := guard(3.0, 12.6, Vector2(0, 1))
	carl.set_meta("dozes", true)
	folk.append(_person(["woman2", {}], 6.6, 8.3, Vector2(0, -1)))
	folk.append(_person(["coat", {}], 21.0, 8.6, Vector2(0, -1)))
	folk.append(_person(["brown", {}], 6.6, 6.3, Vector2(0, 1)))


func clear_people() -> void:
	for n: Variant in men + folk:
		if is_instance_valid(n) and n.ghost:
			routes.erase(n)
		elif is_instance_valid(n):
			routes.erase(n)
			Game.world.crowd.npcs.erase(n)
			n.queue_free()
	men.clear()
	folk.clear()


## Somebody walks in, looks round, and hears about it when they go where they shouldn't.
func _public(dt: float) -> void:
	var p := Game.world.player
	var open_ := is_open() and not shut and not men.is_empty()
	var gap := p.global_position.distance_to(at(12, 0)) if p.car == null else 99.0
	open("front", open_ and gap < 3.2)
	var here := inside(p.global_position) if p.car == null else ""
	if here == "":
		shoo = 0
		return
	said -= dt
	if here == "hall":
		stay = 0.0
		if said <= 0.0 and p.prompt == "":
			for q: Array in [[men, "guard"], [folk.slice(0, 1), "teller"], [folk.slice(1, 2), "boss"]]:
				for n: Variant in q[0]:
					if is_instance_valid(n) and n.state == Npc.S.WAIT and n.dist_to_player() < 3.4 and not n.has_meta("dozes") and said <= 0.0:
						said = 16.0
						Game.shout(n, SAY[q[1]].pick_random(), 3.2)
	elif open_ and Game.wanted == 0 and not Badge.uniform():
		stay += dt
		if stay > 2.5:
			stay = -5.0
			shoo += 1
			for n in men:
				if is_instance_valid(n) and n.state == Npc.S.WAIT and not n.has_meta("dozes"):
					send(n, uv(p.global_position).clamp(Vector2(1, 1), Vector2(23, 9.6)), 2.2)
					Game.shout(n, SAY.away.pick_random(), 2.4)
					break
			if shoo >= 3:
				shoo = 0
				Game.world.mission._alert(1)
