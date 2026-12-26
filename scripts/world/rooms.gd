class_name Rooms extends Node3D
## Five places on the story block with a way in: the diner, the bar, the pawnshop, a clothing store, and what is behind the laundromat.
## Walls, floor and one lamp are always there, so the windows look right from the street. Everything else, people included,
## is put together when the player comes near and taken away again when they leave.
const FLOOR := 0.16
const FRONT := 29.60                       # the inside of the shop window
const NEAR := 46.0
## x0 and x1 are the side walls, back the far one. door is where the way in begins, 1.15 m wide.
const LIST := {
	"diner": {"name": "Blue Comet Diner", "x0": -55.55, "x1": -44.45, "back": 19.6, "door": -45.80, "light": Color(1.0, 0.86, 0.66), "wall": Color(0.52, 0.66, 0.68), "floor": Color(0.62, 0.60, 0.55), "energy": 5.0, "who": 6},
	"clothes": {"name": "Dry Goods & Workwear", "x0": -43.55, "x1": -34.45, "back": 20.4, "door": -43.35, "light": Color(1.0, 0.92, 0.78), "wall": Color(0.62, 0.55, 0.42), "floor": Color(0.40, 0.30, 0.20), "energy": 5.6, "who": 1},
	"pawn": {"name": "Pawnshop", "x0": -13.55, "x1": -4.45, "back": 20.8, "door": -5.80, "light": Color(0.88, 0.96, 1.0), "wall": Color(0.44, 0.46, 0.40), "floor": Color(0.34, 0.34, 0.33), "energy": 4.8, "who": 1},
	"bar": {"name": "The Rookery", "x0": 26.45, "x1": 35.55, "back": 24.35, "door": 26.65, "light": Color(1.0, 0.52, 0.26), "wall": Color(0.30, 0.17, 0.12), "floor": Color(0.26, 0.17, 0.11), "energy": 2.6, "who": 6},
	"guns": {"name": "Suds-O-Mat", "x0": 46.45, "x1": 55.55, "back": 18.6, "door": 46.65, "light": Color(0.82, 0.95, 1.0), "wall": Color(0.66, 0.72, 0.68), "floor": Color(0.52, 0.55, 0.54), "energy": 4.4, "who": 3},
}
const HANDS := {                           # who stands behind each counter
	"diner": ["woman2", {"tint": Color(0.75, 0.82, 0.86)}], "clothes": ["brown", {}], "pawn": ["coat", {"tint": Color(0.62, 0.60, 0.52)}], "bar": ["denim", {"tint": Color(0.42, 0.40, 0.42)}], "guns": ["worker", {"beanie": true}],
}
const SAY := {
	"diner_hello": ["Sit anywhere that isn't wet.", "Kitchen's open. God knows why.", "You again. Coffee?"],
	"clothes_hello": ["Everything's cotton. Mostly.", "That's a good color on nobody.", "You break the zipper, you own the zipper."],
	"pawn_hello": ["Buying or crying?", "I don't ask. You don't answer.", "Everything in here has a story. Don't tell me."],
	"bar_hello": ["Tabs are for people I like.", "Somebody was asking for a driver.", "The floor's sticky on purpose."],
	"guns_hello": ["The dryers are out front.", "You're here about the lint, right?", "Wash and fold. Mostly fold."],
	"hurt": ["You're bleeding on my floor.", "Sit down before you fall down.", "I'm not mopping that."],
	"heat": ["There's a car out there with lights on it. We're closed.", "Not while they're looking for you."],
	"weapon": ["Put that away. Now.", "Not in here.", "Hey. Hands where I like them."],
	"run": ["I'm calling somebody!", "Everybody out!", "Take the pie! Take all of it!"],
	"patron": ["Do you mind?", "I come here for the quiet.", "They put something in this coffee.", "Rain's never going to stop.", "I'm waiting for somebody. Not you."],
	"dare": ["Say that again.", "You're standing on my night.", "Outside. No. Here. Here's fine."],
	"cheer": ["Finally. Entertainment.", "Five on the tow guy!", "Mind the jukebox!"],
}
static var me: Rooms
var here := ""                             # the one that is furnished now
var body: StaticBody3D
var k: Kit
var r: Dictionary
var people: Array = []                     # everybody inside; the first stands behind the counter
var seats: Array[Dictionary] = []
var door: Node3D
var hush := false                         # somebody else frightened them
var job: Robbery                           # a robbery that is on
var going: Array = []                      # whoever is on the way out of the door
var aimed := 0.0
var alarm := 0.0                           # how long a weapon has been out
var upset := false
var greeted := false
var brawl: Npc
var listen := 0.0
var chat := 8.0


func _enter_tree() -> void:
	me = self


func _exit_tree() -> void:
	if me == self:
		me = null


# ---------------------------------------------------------------- walls

static func box(id: String) -> Rect2:
	var q: Dictionary = LIST[id]
	return Rect2(q.x0, q.back, q.x1 - q.x0, FRONT - q.back)


static func inside(at: Vector3) -> String:
	if at.y > 3.4 or at.z > FRONT or at.z < 18.0:
		return ""
	for id: String in LIST:
		if box(id).has_point(Vector2(at.x, at.z)):
			return id
	return ""


## The part of a building's ground floor that a room takes up, or an empty one.
static func under(rect: Rect2) -> Rect2:
	for id: String in LIST:
		if box(id).intersects(rect):
			return box(id)
	return Rect2()


## The bare shells, built once with the block.
static func shells(c: City) -> void:
	for id: String in LIST:
		var q: Dictionary = LIST[id]
		var b := box(id)
		var u := c.late
		var h := 3.35
		var wall := Mat.surf("tiles" if id in ["diner", "guns"] else "interior", 1.4, q.wall, {"expose": 0.0, "grime": 0.55})
		var ground := Mat.surf("wood" if id in ["bar", "clothes"] else "tiles", 1.6, q.floor, {"expose": 0.0, "grime": 0.7})
		var top := Mat.surf("plaster", 2.0, Color(0.46, 0.44, 0.40) if id != "bar" else Color(0.12, 0.09, 0.08), {"expose": 0.0, "grime": 0.6})
		u.box(ground, Vector3(b.position.x, FLOOR - 0.1, b.position.y), Vector3(b.size.x, 0.1, b.size.y + 0.32), Color.WHITE, 4)
		u.box(top, Vector3(b.position.x, h, b.position.y), Vector3(b.size.x, 0.1, b.size.y + 0.2), Color.WHITE, 8)
		u.box(wall, Vector3(b.position.x - 0.1, 0.0, b.position.y - 0.1), Vector3(b.size.x + 0.2, h + 0.05, 0.1))
		for x: float in [b.position.x - 0.1, b.end.x]:
			if id == "diner" and x < b.position.x: # the corner: glass on that side too
				continue
			u.box(wall, Vector3(x, 0.0, b.position.y), Vector3(0.1, h + 0.05, b.size.y + 0.1))
		c.add_box(Vector3(b.get_center().x, FLOOR - 0.15, b.get_center().y + 0.15), Vector3(b.size.x, 0.3, b.size.y + 0.4))
		var tube := Mat.emissive(q.light, 6.0 if id != "bar" else 2.0)
		for i in 3:
			u.box(tube, Vector3(lerpf(b.position.x, b.end.x, 0.18), h - 0.06, lerpf(b.position.y, b.end.y, (i + 0.5) / 3.0)), Vector3(b.size.x * 0.64, 0.05, 0.09))
		c.add_light(Vector3(b.get_center().x, 2.7, b.end.y - 2.4), q.light, q.energy, 8.5)
		c.add_light(Vector3(b.get_center().x, 2.2, 31.4), q.light, float(q.energy) * 0.32, 8.0).light_specular = 0.06


# ---------------------------------------------------------------- near and far

func _physics_process(dt: float) -> void:
	var p := Game.world.player if Game.world else null
	if p == null or not is_instance_valid(p):
		return
	var at := p.where()
	var best := ""
	var gap := NEAR if here == "" else NEAR + 8.0
	for id: String in LIST:
		var b := box(id)
		var d := Vector2(at.x, at.z).distance_to(Vector2(b.get_center().x, FRONT)) - (2.0 if id == here else 0.0)
		if d < gap:
			gap = d
			best = id
	if inside(at) != "": # whatever stands nearest, the one he is in counts
		best = inside(at)
	if best != here:
		_clear()
		if best != "":
			_furnish(best)
	if here == "":
		return
	_door(dt, p)
	_folk(dt, p)
	_going(dt)
	if job:
		job.tick(dt, p)


func _clear() -> void:
	for n: Variant in people:
		if is_instance_valid(n) and n.guest:
			Game.world.crowd.npcs.erase(n)
			n.queue_free()
		elif is_instance_valid(n):
			n.keep = false
	for n: Variant in going:
		if is_instance_valid(n):
			n.led = false
			n.keep = false
	going.clear()
	job = null
	people.clear()
	seats.clear()
	for c in get_children():
		c.queue_free()
	door = null
	here = ""
	upset = false
	greeted = false
	alarm = 0.0
	brawl = null


## Metres from the west wall and from the window, and up from the floor.
func at(u: float, v: float, y := 0.0) -> Vector3:
	return Vector3(float(r.x0) + u, FLOOR + y, FRONT - v)


func wide() -> float:
	return float(r.x1) - float(r.x0)


func deep() -> float:
	return FRONT - float(r.back)


func b(m: Material, u: float, v: float, w: float, d: float, y0: float, h: float, solid := false, round_ := 0.012) -> void:
	k.rbox(m, at(u, v + d, y0), Vector3(w, h, d), minf(round_, minf(w, minf(d, h)) * 0.45))
	if solid:
		var cs := CollisionShape3D.new()
		var s := BoxShape3D.new()
		s.size = Vector3(w, h, d)
		cs.shape = s
		cs.position = at(u + w * 0.5, v + d * 0.5, y0 + h * 0.5)
		body.add_child(cs)


func pole(m: Material, a: Vector3, e: Vector3, rad := 0.02) -> void:
	k.tube(m, PackedVector3Array([at(a.x, a.y, a.z), at(e.x, e.y, e.z)]), rad, 8)


static func wood(c := Color(0.36, 0.24, 0.15)) -> Material:
	return Mat.surf("wood", 1.4, c, {"expose": 0.0, "grime": 0.3})


static func cloth(c: Color) -> Material:
	return Mat.surf("denim", 1.2, c * 1.8, {"expose": 0.0, "desat": 1.0, "grime": 0.3})


static func plain(c: Color) -> Material:
	return Mat.surf("plaster", 0.9, c, {"expose": 0.0, "grime": 0.25, "desat": 1.0})


static func hide_(c: Color) -> Material:
	return Mat.surf("leather", 0.8, c, {"expose": 0.0})


static func metal(c := Color(0.55, 0.56, 0.58)) -> Material:
	return Mat.surf("shutter", 1.1, c, {"metal": 0.85, "expose": 0.0, "normal_power": 0.1})


func text(s: String, u: float, v: float, y: float, yaw: float, h: float, c: Color, f := "Oswald", glow := 0.0) -> void:
	var l := Label3D.new()
	l.text = s
	l.font = Style.font(f)
	l.font_size = 96
	l.pixel_size = h / 96.0
	l.modulate = c
	l.shaded = glow <= 0.0
	l.double_sided = false
	l.outline_size = 0
	l.visibility_range_end = 40.0
	add_child(l)
	l.position = at(u, v, y)
	l.rotation.y = yaw


func lamp(u: float, v: float, y: float, c: Color, e: float, far: float) -> void:
	var l := OmniLight3D.new()
	l.light_color = c
	l.light_energy = e
	l.omni_range = far
	l.omni_attenuation = 1.3
	l.light_specular = 0.3
	add_child(l)
	l.position = at(u, v, y)


func stool(u: float, v: float, c: Color, yaw: float) -> void:
	pole(metal(), Vector3(u, v, 0.0), Vector3(u, v, 0.64), 0.03)
	k.lathe(metal(), at(u, v), PackedVector2Array([Vector2(0.0, 0.03), Vector2(0.17, 0.02), Vector2(0.18, 0.0)]), 14)
	k.lathe(hide_(c), at(u, v, 0.64), PackedVector2Array([Vector2(0.17, 0.0), Vector2(0.19, 0.05), Vector2(0.17, 0.10), Vector2(0.0, 0.115)]), 16)
	seats.append({"at": Vector2(u, v), "yaw": yaw, "h": 0.74, "stool": true})


func chair(u: float, v: float, yaw: float, c := Color(0.30, 0.19, 0.11)) -> void:
	var was := k.xf
	k.xf = Transform3D(Basis(Vector3.UP, yaw), at(u, v))
	var m := wood(c)
	k.rbox(m, Vector3(-0.21, 0.42, -0.21), Vector3(0.42, 0.04, 0.42), 0.01)
	for q: Vector2 in [Vector2(-0.19, -0.19), Vector2(0.16, -0.19), Vector2(-0.19, 0.16), Vector2(0.16, 0.16)]:
		k.rbox(m, Vector3(q.x, 0.0, q.y), Vector3(0.035, 0.92 if q.y > 0.0 else 0.42, 0.035), 0.006)
	for h: float in [0.60, 0.82]:
		k.rbox(m, Vector3(-0.19, h, 0.165), Vector3(0.38, 0.07, 0.02), 0.006)
	k.xf = was
	seats.append({"at": Vector2(u, v), "yaw": yaw, "h": 0.46, "stool": false})


func table(u: float, v: float, w: float, d: float, h: float, m: Material) -> void:
	b(m, u, v, w, d, h - 0.04, 0.04, true)
	pole(metal(Color(0.2, 0.2, 0.2)), Vector3(u + w * 0.5, v + d * 0.5, 0.0), Vector3(u + w * 0.5, v + d * 0.5, h - 0.04), 0.035)


## Two benches and a table between them, across the window.
func booth(u: float, v: float, c: Color) -> void:
	for q: Array in [[0.0, 0.0], [1.55, 1.0]]:
		b(hide_(c), u + q[0], v, 0.45, 1.15, 0.0, 0.46, true, 0.04)
		b(hide_(c), u + q[0] + (0.0 if q[1] == 0.0 else 0.33), v, 0.12, 1.15, 0.44, 0.62, true, 0.04)
	b(plain(Color(0.72, 0.72, 0.68)), u + 0.52, v + 0.02, 0.96, 1.1, 0.71, 0.04, true)
	b(metal(), u + 0.515, v + 0.015, 0.97, 1.11, 0.715, 0.025)
	pole(metal(), Vector3(u + 1.0, v + 0.55, 0.0), Vector3(u + 1.0, v + 0.55, 0.7), 0.035)
	b(plain(Color(0.55, 0.06, 0.04)), u + 0.9, v + 0.12, 0.05, 0.05, 0.75, 0.15)
	b(plain(Color(0.8, 0.8, 0.78)), u + 1.02, v + 0.10, 0.11, 0.09, 0.75, 0.09)
	seats.append({"at": Vector2(u + 0.27, v + 0.58), "yaw": -PI * 0.5, "h": 0.47, "stool": false})
	seats.append({"at": Vector2(u + 1.73, v + 0.58), "yaw": PI * 0.5, "h": 0.47, "stool": false})


func bottles(u0: float, u1: float, v: float, y0: float, seed_: int) -> void:
	var g := RandomNumberGenerator.new()
	g.seed = seed_
	var cols := [Color(0.10, 0.24, 0.12), Color(0.34, 0.18, 0.05), Color(0.50, 0.46, 0.36), Color(0.28, 0.05, 0.05)]
	var u := u0
	while u < u1:
		k.lathe(Mat.surf("tiles", 0.5, cols[g.randi() % 4], {"expose": 0.0, "normal_power": 0.0}), at(u, v, y0), PackedVector2Array([Vector2(0.0, 0.0), Vector2(0.036, 0.0), Vector2(0.038, 0.17), Vector2(0.014, 0.22), Vector2(0.014, 0.29), Vector2(0.0, 0.29)]), 8)
		u += g.randf_range(0.10, 0.17)


func _furnish(id: String) -> void:
	here = id
	r = LIST[id]
	k = Kit.new()
	body = StaticBody3D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	add_child(body)
	call("_" + id)
	k.commit(self, "room", false, 0.0)
	_hang_door()
	_people()


## The counter, where E does what the place is for: u, v and how close.
func counter() -> Vector3:
	return {"diner": Vector3(6.6, 5.4, 1.9), "clothes": Vector3(6.6, 5.6, 1.7), "pawn": Vector3(4.3, 4.3, 1.9), "bar": Vector3(5.4, 3.2, 1.9), "guns": Vector3(4.4, 7.9, 1.7)}[here]


func _diner() -> void:
	var red := Color(0.40, 0.05, 0.04)
	var chrome := metal(Color(0.80, 0.80, 0.80))
	for i in 22: # black and white, one tile in two
		for j in 20:
			if (i + j) % 2 == 0:
				k.box(Mat.surf("tiles", 1.0, Color(0.10, 0.10, 0.11), {"expose": 0.0}), at(i * 0.504, j * 0.5 + 0.5, 0.001), Vector3(0.504, 0.002, 0.5), Color.WHITE, 4)
	for i in 4:
		booth(0.35 + i * 2.32, 0.35, red)
	for i in 2: # along the side window
		booth(0.25, 2.7 + i * 1.75, red)
	b(plain(Color(0.60, 0.66, 0.66)), 3.2, 6.1, 6.6, 0.62, 0.0, 1.0, true, 0.03)
	b(chrome, 3.12, 6.0, 6.76, 0.80, 1.0, 0.05, false, 0.02)
	for h: float in [0.30, 0.42, 0.54]:
		b(chrome, 3.2, 6.085, 6.6, 0.02, h, 0.03)
	for i in 7:
		stool(3.7 + i * 0.86, 5.55, red, 0.0)
	# behind it: coffee, a hatch to the kitchen, pie
	b(metal(), 3.2, 8.9, 6.6, 0.6, 0.0, 0.92, true)
	b(chrome, 4.0, 8.95, 0.7, 0.45, 0.92, 0.62)
	b(Mat.emissive(Color(1.0, 0.25, 0.08), 3.0), 4.6, 8.93, 0.03, 0.02, 1.15, 0.03)
	b(metal(Color(0.16, 0.17, 0.17)), 5.6, 9.85, 2.6, 0.1, 1.15, 0.85)
	b(Mat.emissive(Color(1.0, 0.78, 0.50), 2.2), 5.7, 9.83, 2.4, 0.02, 1.25, 0.65)
	b(Mat.glass(0.2), 8.3, 6.12, 1.0, 0.5, 1.05, 0.42)
	for i in 3:
		k.lathe(plain(Color(0.52, 0.32, 0.14)), at(8.5 + i * 0.3, 6.36, 1.08), PackedVector2Array([Vector2(0.0, 0.0), Vector2(0.11, 0.0), Vector2(0.13, 0.05), Vector2(0.0, 0.075)]), 14)
	b(plain(Color(0.06, 0.09, 0.09)), 3.3, 9.88, 2.1, 0.03, 1.5, 1.0)
	text("EGGS & HASH  12\nPIE, TODAY'S  6\nCOFFEE  3\nNO CHECKS\nNO SINGING", 4.35, 9.86, 2.0, 0.0, 0.14, Color(0.86, 0.84, 0.74), "BarlowCond")
	# a jukebox that only plays one song
	b(wood(Color(0.30, 0.10, 0.06)), 0.35, 7.6, 0.55, 0.85, 0.0, 1.25, true, 0.08)
	b(Mat.emissive(Color(1.0, 0.45, 0.15), 3.0), 0.90, 7.68, 0.015, 0.69, 0.75, 0.38)
	b(Mat.emissive(Color(0.25, 0.75, 1.0), 2.6), 0.90, 7.62, 0.015, 0.05, 0.2, 0.95)
	b(Mat.emissive(Color(0.25, 0.75, 1.0), 2.6), 0.90, 8.38, 0.015, 0.05, 0.2, 0.95)
	lamp(1.4, 8.0, 1.0, Color(1.0, 0.5, 0.3), 1.0, 2.6)
	lamp(6.4, 7.6, 2.6, Color(1.0, 0.86, 0.66), 2.8, 6.5)
	b(chrome, 9.98, 8.2, 0.08, 0.9, 0.0, 2.05)
	text("RESTROOM\nFOR CUSTOMERS\nAND LIARS", 10.98, 8.6, 1.9, -PI * 0.5, 0.09, Color(0.75, 0.75, 0.7), "BarlowCond")


func _bar() -> void:
	var dark := wood(Color(0.20, 0.11, 0.07))
	b(dark, 2.0, 3.75, 6.2, 0.55, 0.0, 1.06, true, 0.03)
	b(wood(Color(0.32, 0.17, 0.09)), 1.92, 3.62, 6.36, 0.78, 1.06, 0.05, false, 0.02)
	pole(metal(Color(0.60, 0.42, 0.14)), Vector3(2.0, 3.55, 0.20), Vector3(8.2, 3.55, 0.20), 0.025)
	for i in 6:
		stool(2.5 + i * 0.98, 3.2, Color(0.12, 0.10, 0.09), 0.0)
	b(dark, 1.6, 4.95, 6.6, 0.28, 0.0, 0.9, true)
	for h: float in [1.25, 1.68, 2.11]:
		b(dark, 1.6, 5.0, 6.6, 0.22, h, 0.03)
		bottles(1.8, 8.0, 5.11, h + 0.03, int(h * 100.0))
	b(metal(Color(0.7, 0.7, 0.72)), 1.7, 5.215, 6.4, 0.01, 1.28, 1.15)
	b(Mat.emissive(Color(1.0, 0.22, 0.34), 3.5), 1.6, 5.0, 6.6, 0.02, 2.44, 0.02)
	lamp(5.0, 4.6, 2.2, Color(1.0, 0.36, 0.30), 1.6, 4.0)
	for i in 3: # pool lamps over the counter
		pole(metal(Color(0.1, 0.1, 0.1)), Vector3(3.2 + i * 2.0, 3.7, 3.3), Vector3(3.2 + i * 2.0, 3.7, 2.45), 0.008)
		k.lathe(plain(Color(0.07, 0.16, 0.10)), at(3.2 + i * 2.0, 3.7, 2.25), PackedVector2Array([Vector2(0.17, 0.0), Vector2(0.15, 0.05), Vector2(0.04, 0.17), Vector2(0.0, 0.18)]), 14)
		k.cbox(Mat.emissive(Color(1.0, 0.70, 0.36), 7.0), at(3.2 + i * 2.0, 3.7, 2.27), Vector3(0.10, 0.02, 0.10))
	lamp(5.2, 3.4, 2.1, Color(1.0, 0.66, 0.34), 1.5, 3.6)
	for i in 2: # two tables at the window
		table(3.6 + i * 2.9, 0.75, 0.8, 0.8, 0.76, dark)
		chair(3.3 + i * 2.9, 1.15, -PI * 0.5)
		chair(4.7 + i * 2.9, 1.15, PI * 0.5)
	k.lathe(plain(Color(0.09, 0.08, 0.07)), at(0.0, 0.0), PackedVector2Array([Vector2(0.0, 0.0), Vector2(0.001, 0.0)]), 4)
	b(plain(Color(0.05, 0.05, 0.05)), 0.02, 2.2, 0.04, 0.6, 1.40, 0.6) # darts
	b(plain(Color(0.55, 0.50, 0.38)), 0.06, 2.3, 0.01, 0.4, 1.50, 0.4)
	b(plain(Color(0.42, 0.05, 0.04)), 0.07, 2.42, 0.01, 0.16, 1.62, 0.16)
	text("NO DOGS\nNO DANCING\nNO COSTA", 9.08, 2.6, 1.9, -PI * 0.5, 0.13, Color(0.70, 0.60, 0.42), "BarlowCond")


func _pawn() -> void:
	var g := RandomNumberGenerator.new()
	g.seed = 77
	b(wood(Color(0.24, 0.16, 0.10)), 1.2, 4.95, 6.7, 0.62, 0.0, 0.62, true)
	b(Mat.glass(0.22), 1.22, 4.97, 6.66, 0.58, 0.62, 0.36)
	b(metal(), 1.15, 4.90, 6.8, 0.72, 0.98, 0.035)
	for i in 26: # rings, watches, one glass eye
		b(metal([Color(0.75, 0.55, 0.16), Color(0.7, 0.7, 0.72), Color(0.32, 0.10, 0.10)][i % 3]), 1.4 + i * 0.245, 5.1 + g.randf() * 0.25, 0.05, 0.05, 0.63, 0.03)
	for i in 15: # bars over the counter
		pole(metal(Color(0.16, 0.16, 0.17)), Vector3(1.2 + i * 0.478, 5.5, 1.02), Vector3(1.2 + i * 0.478, 5.5, 3.3), 0.009)
	for h: float in [0.35, 0.95, 1.55, 2.15]: # shelves with what people let go of
		for side in 2:
			var u := 0.05 if side == 0 else wide() - 0.50
			b(wood(), u, 0.9 if side == 0 else 1.7, 0.45, 3.7 if side == 0 else 2.9, h, 0.03, h < 1.0)
			var v := 1.0 if side == 0 else 1.8
			while v < 4.3:
				var w := g.randf_range(0.22, 0.52)
				var tall := g.randf_range(0.14, 0.42)
				b([plain(Color(0.10, 0.10, 0.11)), wood(Color(0.32, 0.18, 0.09)), metal(Color(0.42, 0.42, 0.44)), plain(Color(0.46, 0.40, 0.28))][g.randi() % 4], u + 0.06, v, 0.33, w, h + 0.03, tall)
				if tall > 0.26:
					b(Mat.surf("tiles", 0.5, Color(0.05, 0.08, 0.07), {"expose": 0.0}), u + (0.385 if side == 0 else 0.055), v + 0.04, 0.01, w - 0.12, h + 0.08, tall - 0.12)
				v += w + g.randf_range(0.05, 0.14)
	for i in 5: # guitars on the back wall
		var u := 2.1 + i * 1.1
		var c: Color = [Color(0.45, 0.16, 0.05), Color(0.08, 0.08, 0.09), Color(0.52, 0.34, 0.12), Color(0.36, 0.05, 0.05), Color(0.12, 0.20, 0.30)][i]
		k.lathe(wood(c), at(u, 8.68, 1.35), PackedVector2Array([Vector2(0.0, 0.0), Vector2(0.17, 0.05), Vector2(0.19, 0.16), Vector2(0.11, 0.28), Vector2(0.135, 0.40), Vector2(0.06, 0.48), Vector2(0.0, 0.49)]), 16)
		b(wood(Color(0.14, 0.09, 0.05)), u - 0.025, 8.58, 0.05, 0.03, 1.75, 0.72)
	b(metal(Color(0.20, 0.22, 0.22)), 6.9, 7.7, 0.9, 0.8, 0.0, 1.5, true)
	k.lathe(metal(), at(7.35, 7.66, 0.9), PackedVector2Array([Vector2(0.0, 0.0), Vector2(0.07, 0.0), Vector2(0.07, 0.03), Vector2(0.0, 0.03)]), 12)
	lamp(4.5, 7.0, 2.6, Color(0.88, 0.96, 1.0), 2.2, 6.0)
	text("ALL SALES FINAL\nSO ARE ALL PURCHASES", 4.5, 8.76, 2.75, 0.0, 0.16, Color(0.80, 0.62, 0.20))


func _clothes() -> void:
	var g := RandomNumberGenerator.new()
	g.seed = 12
	var cols := [Color(0.10, 0.11, 0.14), Color(0.20, 0.22, 0.26), Color(0.17, 0.20, 0.12), Color(0.24, 0.15, 0.09), Color(0.32, 0.29, 0.24), Color(0.10, 0.15, 0.22), Color(0.30, 0.09, 0.07)]
	for q: Array in [[2.4, 2.2], [2.4, 4.2], [5.4, 2.6]]: # rails
		var u: float = q[0]
		var v: float = q[1]
		for s: float in [0.0, 2.2]:
			pole(metal(), Vector3(u + s, v, 0.0), Vector3(u + s, v, 1.55), 0.016)
			pole(metal(), Vector3(u + s, v - 0.25, 0.03), Vector3(u + s, v + 0.25, 0.03), 0.016)
		pole(metal(), Vector3(u, v, 1.55), Vector3(u + 2.2, v, 1.55), 0.016)
		var x := u + 0.10
		while x < u + 2.1:
			var c: Color = cols[g.randi() % cols.size()]
			var long := g.randf_range(0.70, 1.02)
			b(cloth(c), x, v - 0.23, 0.05, 0.46, 1.44 - long, long, false, 0.02)
			b(cloth(c), x + 0.005, v - 0.12, 0.04, 0.24, 1.42, 0.09, false, 0.018)
			x += g.randf_range(0.065, 0.12)
		var cs := CollisionShape3D.new()
		var s_ := BoxShape3D.new()
		s_.size = Vector3(2.2, 1.6, 0.4)
		cs.shape = s_
		cs.position = at(u + 1.1, v, 0.8)
		body.add_child(cs)
	for h: float in [0.2, 0.7, 1.2, 1.7]: # folded on the shelves
		b(wood(Color(0.40, 0.28, 0.17)), 0.04, 1.8, 0.42, 6.6, h, 0.03, h < 1.0)
		var v := 1.9
		while v < 8.1:
			var c: Color = cols[g.randi() % cols.size()]
			for i in g.randi_range(2, 5):
				b(cloth(c * g.randf_range(0.8, 1.25)), 0.08, v, 0.34, 0.38, h + 0.03 + i * 0.065, 0.06, false, 0.02)
			v += 0.47
	b(wood(Color(0.34, 0.22, 0.13)), 5.0, 6.3, 3.4, 0.65, 0.0, 0.95, true)
	b(wood(Color(0.42, 0.28, 0.17)), 4.95, 6.25, 3.5, 0.75, 0.95, 0.04)
	b(plain(Color(0.16, 0.16, 0.15)), 7.5, 6.4, 0.42, 0.40, 0.99, 0.30) # the till
	b(metal(), 7.55, 6.38, 0.32, 0.03, 1.12, 0.12)
	for i in 14: # the fitting room is a curtain with ambition
		b(cloth(Color(0.30, 0.07, 0.06)), 1.3 + i * 0.10, 7.7 + (0.04 if i % 2 else 0.0), 0.10, 0.05, 0.15, 1.95, false, 0.02)
	pole(metal(), Vector3(1.2, 7.72, 2.14), Vector3(2.8, 7.72, 2.14), 0.015)
	b(metal(Color(0.85, 0.87, 0.88)), 3.4, 9.14, 0.8, 0.03, 0.3, 1.7)
	for i in 3: # boots
		b(hide_([Color(0.10, 0.07, 0.05), Color(0.24, 0.14, 0.07), Color(0.05, 0.05, 0.05)][i]), 8.55, 2.0 + i * 0.5, 0.30, 0.12, 0.5, 0.10, false, 0.03)
		b(hide_([Color(0.10, 0.07, 0.05), Color(0.24, 0.14, 0.07), Color(0.05, 0.05, 0.05)][i]), 8.71, 2.0 + i * 0.5, 0.13, 0.12, 0.5, 0.26, false, 0.03)
	b(wood(), 8.45, 1.8, 0.6, 1.7, 0.42, 0.06, true)
	lamp(5.0, 6.0, 2.6, Color(1.0, 0.90, 0.74), 2.4, 6.0)
	text("WORK SHIRTS  2 FOR 1\nTHE OTHER ONE IS THE SAME SHIRT", 6.7, 9.16, 2.3, 0.0, 0.13, Color(0.82, 0.76, 0.62))


func _guns() -> void:
	var white := Mat.surf("shutter", 3.0, Color(0.86, 0.87, 0.84), {"expose": 0.0, "metal": 0.2, "normal_power": 0.1})
	var glass := Mat.surf("tiles", 0.5, Color(0.06, 0.09, 0.10), {"expose": 0.0, "normal_power": 0.0})
	for i in 6: # washers down both sides
		for side in 2:
			if side == 0 and i == 0:
				continue # the way in
			var u := 0.05 if side == 0 else wide() - 0.75
			var v := 0.95 + i * 0.75
			b(white, u, v, 0.70, 0.70, 0.0, 1.02, true, 0.02)
			b(white, u + (0.0 if side == 0 else 0.55), v, 0.15, 0.70, 1.02, 0.16)
			var was := k.xf
			k.xf = Transform3D(Basis(Vector3.BACK, -PI * 0.5 if side == 0 else PI * 0.5), at(u + (0.70 if side == 0 else 0.0), v + 0.35, 0.52))
			k.lathe(metal(), Vector3.ZERO, PackedVector2Array([Vector2(0.24, 0.0), Vector2(0.24, 0.03), Vector2(0.18, 0.035), Vector2(0.17, 0.01)]), 18)
			k.lathe(glass, Vector3.ZERO, PackedVector2Array([Vector2(0.175, 0.012), Vector2(0.10, 0.04), Vector2(0.0, 0.05)]), 16)
			k.xf = was
	table(3.6, 2.6, 1.9, 0.8, 0.85, plain(Color(0.66, 0.66, 0.60)))
	for i in 4:
		b(cloth([Color(0.5, 0.5, 0.48), Color(0.16, 0.22, 0.32), Color(0.34, 0.10, 0.09), Color(0.42, 0.40, 0.30)][i]), 3.8 + i * 0.42, 2.8, 0.34, 0.30, 0.85, 0.08 + 0.05 * (i % 3), false, 0.03)
	chair(3.3, 4.3, 0.0, Color(0.55, 0.28, 0.08))
	chair(4.1, 4.3, 0.0, Color(0.55, 0.28, 0.08))
	chair(4.9, 4.3, 0.0, Color(0.55, 0.28, 0.08))
	# the wall at the back, and the room behind it
	var wall := Mat.surf("interior", 1.4, Color(0.50, 0.54, 0.50), {"expose": 0.0, "grime": 0.7})
	b(wall, 0.0, 5.75, 6.3, 0.10, 0.0, 3.35, true)
	b(wall, 7.6, 5.75, wide() - 7.6, 0.10, 0.0, 3.35, true)
	b(wall, 6.3, 5.75, 1.3, 0.10, 2.15, 1.20)
	for i in 13:
		b(plain(Color(0.30, 0.09, 0.07)), 6.34 + i * 0.096, 5.79, 0.07, 0.012, 0.25 if i % 3 else 0.5, 1.90 if i % 3 else 1.65)
	text("EMPLOYEES\nAND PEOPLE WHO KNOW\nWAYNE", 5.5, 5.74, 1.75, 0.0, 0.11, Color(0.20, 0.10, 0.08), "BarlowCondBold")
	b(metal(Color(0.20, 0.21, 0.20)), 2.4, 8.55, 4.2, 0.6, 0.0, 0.98, true)
	b(wood(Color(0.26, 0.18, 0.12)), 2.35, 8.50, 4.3, 0.7, 0.98, 0.04)
	b(wood(Color(0.36, 0.28, 0.19)), 1.8, 10.92, 5.6, 0.05, 1.05, 1.5) # pegboard
	var u := 2.3
	for id: String in ["pump", "beanbag", "pump"]: # not for show, except that they are
		var m := Arms.build(id)
		add_child(m)
		m.position = at(u + 0.75, 10.86, 2.25 - (u - 2.3) * 0.18)
		m.rotation.y = PI * 0.5
		u += 1.5
	for i in 3:
		var m := Arms.build("revolver")
		add_child(m)
		m.position = at(5.9 + (i % 2) * 0.5, 10.86, 2.2 - i * 0.28)
		m.rotation.y = PI * 0.5
	for i in 7:
		b(plain([Color(0.40, 0.07, 0.05), Color(0.42, 0.30, 0.10), Color(0.62, 0.26, 0.05)][i % 3]), 2.6 + i * 0.19, 8.95, 0.16, 0.10, 1.02, 0.07 + 0.07 * (i % 2))
	b(plain(Color(0.42, 0.36, 0.24)), 0.4, 9.6, 1.1, 0.9, 0.0, 0.75, true)
	b(plain(Color(0.42, 0.36, 0.24)), 0.5, 9.7, 0.8, 0.7, 0.75, 0.55)
	lamp(4.5, 8.2, 2.5, Color(1.0, 0.74, 0.44), 2.4, 5.0)
	lamp(4.5, 3.6, 2.7, Color(0.82, 0.95, 1.0), 1.6, 5.5)


# ---------------------------------------------------------------- the door

func _hang_door() -> void:
	door = Node3D.new()
	add_child(door)
	door.position = Vector3(float(r.door), FLOOR, FRONT + 0.27)
	var q := Kit.new()
	var fr := Mat.surf("greenMetal", 1.2, Color(0.35, 0.36, 0.38), {"desat": 0.8, "metal": 0.6})
	for e: Array in [[0.02, 0.0, 0.07, 2.75], [1.06, 0.0, 0.07, 2.75], [0.02, 0.0, 1.11, 0.12], [0.02, 2.65, 1.11, 0.10], [0.02, 1.02, 1.11, 0.05]]:
		q.rbox(fr, Vector3(e[0], e[1], -0.02), Vector3(e[2], e[3], 0.04), 0.006)
	q.quad(Mat.glass(0.16), Vector3(0.08, 0.1, 0.0), Vector3(1.07, 0.1, 0.0), Vector3(1.07, 2.66, 0.0), Vector3(0.08, 2.66, 0.0))
	q.commit(door, "leaf", false)


## Swings out of the way of whoever comes near it, and back.
func _door(dt: float, p: Player) -> void:
	var c := door.position + Vector3(0.57, 0, 0)
	var on := p.car == null and p.global_position.distance_to(c) < 1.9
	for n: Variant in people:
		on = on or (is_instance_valid(n) and n.is_inside_tree() and n.state != Npc.S.DRIVE and n.global_position.distance_to(c) < 1.5)
	var was := door.rotation.y
	door.rotation.y = move_toward(was, 1.75 if on else 0.0, dt * (6.0 if on else 2.2)) # inwards, so it never blocks the pavement
	if was == 0.0 and door.rotation.y > 0.0:
		Sfx.at("door_open", c, -16.0, 1.4, 4.0)
		if p.global_position.z > FRONT:
			Sfx.at("ui", c + Vector3.UP * 2.4, -12.0, 2.4, 5.0) # the little bell


# ---------------------------------------------------------------- people

## Puts somebody on a chair, a stool or a bench.
static func sit(n: Npc, spot: Vector3, yaw: float, high: float) -> void:
	n.guest = true
	n.keep = true
	n.state = Npc.S.DRIVE
	n.car = null
	n.collision_layer = 0
	n.collision_mask = 0
	n.facing = yaw
	n.rotation = Vector3(0, yaw, 0)
	n.global_position = spot
	var u := n.human
	u.position = Vector3.ZERO
	u.play("sit", 0.8, 0.0)
	u.ap.advance(randf())
	u.pose.sit = 1.0
	u.pose.lean = Vector3(randf_range(0.0, 0.16), 0, 0)
	var hip := u.to_local(u.bone_pos("Pelvis"))
	u.position = Vector3(0, high + 0.09, 0.0) - hip
	for s: String in ["L", "R"]:
		var o := 1.0 if s == "R" else -1.0
		u.arm(s, Vector3(o * randf_range(0.12, 0.22), high + 0.31, -0.40) - u.position, 1.0, {"fist": 0.4, "dir": Vector3(-o * 0.5, -0.1, -1), "palm": Vector3(0, -1, 0), "pole": Vector3(o * 0.8, -0.6, 0.4)})
	n.reset_physics_interpolation()


static func stand(n: Npc) -> void:
	n.guest = false
	n.human.position = Vector3.ZERO
	n.human.pose.sit = 0.0
	n.human.pose.lean = Vector3.ZERO
	n.human.free_arm("L")
	n.human.free_arm("R")
	n.collision_layer = 4
	n.collision_mask = 1 | 2 | 4 | 8
	n.state = Npc.S.WAIT
	n.timer = 1e9


func _people() -> void:
	var crowd := Game.world.crowd
	var g := RandomNumberGenerator.new()
	if Net.me: # the same people on the same chairs for everybody
		g.seed = hash([here, int(Hideout.data().get("night_no", 0))])
	else:
		g.randomize()
	var c := counter()
	var back := {"diner": Vector2(6.0, 7.6), "clothes": Vector2(6.7, 7.5), "pawn": Vector2(4.2, 6.5), "bar": Vector2(5.4, 4.62), "guns": Vector2(4.5, 9.8)}
	var q: Vector2 = back[here]
	var n := crowd.spawn_at(HANDS[here], "mate", at(q.x, q.y))
	n.guest = true
	n.keep = true
	n.state = Npc.S.WAIT
	n.timer = 1e9
	n.collision_layer = 0
	n.facing = PI
	n.rotation.y = PI
	people.append(n)
	if c == Vector3.ZERO or seats.is_empty():
		return
	var free := seats.duplicate()
	for i in range(free.size() - 1, 0, -1):
		var j := g.randi() % (i + 1)
		var w: Dictionary = free[i]
		free[i] = free[j]
		free[j] = w
	var most: int = maxi(0, int(r.who) - (2 if Settings.quality == 0 and Net.me == null else 0))
	for reg: Dictionary in Regulars.at_place(here): # their own stool, always the same one
		var s: Dictionary = seats[int(reg.id) * 3 % seats.size()]
		if s not in free:
			if free.is_empty():
				break
			s = free[0]
		free.erase(s)
		var m := crowd.spawn_at(reg.look, "ped", at(s.at.x, s.at.y))
		Regulars.tag(m, reg)
		sit(m, at(s.at.x, s.at.y), s.yaw, s.h)
		m.set_meta("seat", s)
		m.set_meta("no", people.size())
		people.append(m)
		most -= 1
	while most > 0 and not free.is_empty():
		most -= 1
		if g.randf() < 0.25:
			continue
		var s: Dictionary = free.pop_back()
		var look: Array = Crowd.LOOKS[g.randi() % Crowd.LOOKS.size()].duplicate(true)
		look[1].erase("umbrella")
		var m := crowd.spawn_at(look, "ped", at(s.at.x, s.at.y))
		sit(m, at(s.at.x, s.at.y), s.yaw, s.h)
		m.set_meta("seat", s)
		m.set_meta("no", people.size())
		people.append(m)


## Up from the chair, and standing next to it.
func rise(n: Npc) -> void:
	var s: Dictionary = n.get_meta("seat")
	stand(n)
	n.global_position = at(s.at.x + (0.0 if s.stool else sin(float(s.yaw)) * -0.75), s.at.y + (-0.6 if s.stool else 0.0))


## Out of the door as fast as they can.
func hurry(n: Npc) -> void:
	if going.has(n):
		return
	if n.guest and n.has_meta("seat"):
		rise(n)
	n.guest = false
	people.erase(n)
	going.append(n)
	n.collision_layer = 4
	n.led = true
	n.state = Npc.S.WAIT
	n.keep = true
	if randf() < 0.6:
		Sfx.voice("fear", n.voice, n.eye(), -5.0, randf() * 0.5)


func _going(dt: float) -> void:
	for n: Variant in going.duplicate():
		if not is_instance_valid(n) or n.state != Npc.S.WAIT:
			going.erase(n)
			continue
		if job and job.locked:
			n.human.play("look")
			continue
		var out: bool = n.global_position.z > FRONT + 1.4
		var to := Vector3(float(r.door) + 0.57, FLOOR, FRONT + 1.7) if n.global_position.z > FRONT - 1.5 or absf(n.global_position.x - float(r.door) - 0.57) < 0.5 else Vector3(float(r.door) + 0.57, FLOOR, FRONT - 1.4)
		if n.march(to, dt, 4.0) and out:
			going.erase(n)
			n.led = false
			n.keep = false
			n.collision_mask = 1 | 2 | 4 | 8
			Game.world.crowd.nearest_goal(n)
			n.state = Npc.S.WALK
			n.panic(0.0)


func wants_f() -> bool:
	return job != null and job.wants_f


## With somebody held in front: only what a robbery needs.
func run_held(p: Player, dt: float) -> bool:
	return job != null and job.run(p, dt)


func _voice(what: String, n: Variant = null, secs := 2.4) -> void:
	var who: Variant = n if n else (people[0] if not people.is_empty() else null)
	if is_instance_valid(who):
		Game.shout(who, SAY[what].pick_random(), secs)


## What the people in there make of the player.
func _folk(dt: float, p: Player) -> void:
	people = people.filter(func(n: Variant) -> bool: return is_instance_valid(n))
	if people.is_empty():
		return
	var in_ := p.car == null and inside(p.global_position) == here
	var clerk: Npc = people[0]
	if in_ and not upset:
		var to := p.global_position - clerk.global_position
		clerk.human.pose.head_look = Vector2(0, clampf(wrapf(atan2(-to.x, -to.z) - clerk.rotation.y, -PI, PI), -0.9, 0.9))
		if not greeted:
			greeted = true
			if Robbery.robbed(here):
				Game.shout(clerk, Robbery.SAY.nerve.pick_random(), 2.4)
			else:
				_voice("heat" if Game.wanted >= 2 else "hurt" if p.hp < 40.0 else here + "_hello")
		chat -= dt
		if chat <= 0.0:
			chat = randf_range(9.0, 20.0)
			if people.size() > 1:
				_voice("patron", people[randi_range(1, people.size() - 1)])
	elif not in_:
		greeted = greeted and p.global_position.distance_to(clerk.global_position) < 20.0
	# a weapon in the hand, or a fight nobody asked for
	var bad: bool = in_ and (p.arms.showing() or (p.action in ["punch", "heavy"] and here != "bar"))
	if bad and p.arms.showing() and Robbery.can(self):
		var to := (clerk.global_position - p.global_position) * Vector3(1, 0, 1)
		aimed = aimed + dt if to.length() < 8.0 and to.normalized().dot(p.forward()) > 0.55 else 0.0
		if aimed > 0.5:
			aimed = 0.0
			job = Robbery.new(self)
	if job:
		return
	if bad and not upset:
		if alarm == 0.0:
			_voice("weapon")
		alarm += dt * (3.0 if p.action in ["punch", "heavy"] else 1.0)
		if alarm > 4.0:
			panic()
	else:
		alarm = maxf(0.0, alarm - dt * 0.5)
	if brawl != null:
		if not is_instance_valid(brawl) or brawl.state == Npc.S.DOWN:
			brawl = null
			Save.earn(80, "Bets at the bar")
			Game.notice.emit("Somebody was holding the bets. $80")
			Newspaper.note("bar", {})
		elif not in_ and p.global_position.distance_to(clerk.global_position) > 25.0:
			brawl = null


## Everybody up and out. Whoever is behind the counter gets down behind it, and somebody phones.
func panic() -> void:
	if upset or people.is_empty():
		return
	upset = true
	if Net.me and not hush:
		Net.me.tell(0, "room run", [here])
	_voice("run")
	people[0].human.play("crouch")
	people[0].human.position.y = -0.35
	if not hush:
		Game.crime(0.8, Game.player_pos())
	Newspaper.note("panic", {"place": LIST[here].name})
	for i in range(1, people.size()):
		var n: Npc = people[i]
		if not n.guest:
			continue
		stand(n)
		var s: Dictionary = n.get_meta("seat")
		n.global_position = at(s.at.x + (0.0 if s.stool else sin(float(s.yaw)) * -0.75), s.at.y + (-0.6 if s.stool else 0.0))
		n.state = Npc.S.WALK
		n.pace = randf_range(2.6, 3.6)
		n.goal = Vector3(float(r.door) + 0.57, FLOOR, FRONT + 1.6)
		n.keep = false


## Finished, and out of the door like anybody.
func leave(n: Npc) -> void:
	people.erase(n)
	if not n.guest:
		return
	stand(n)
	n.global_position = Vector3(float(r.door) + 0.57, FLOOR, FRONT - 0.9)
	n.reset_physics_interpolation()


## Somebody who has come in finds a seat.
func join(n: Npc) -> void:
	var taken := people.map(func(q: Variant) -> Variant: return q.get_meta("seat") if is_instance_valid(q) and q.guest and q.has_meta("seat") else null)
	for s: Dictionary in seats:
		if s not in taken:
			n.set_meta("seat", s)
			sit(n, at(s.at.x, s.at.y), s.yaw, s.h)
			people.append(n)
			return
	n.keep = false


## A shot in or near the place.
func shot(at_: Vector3) -> void:
	if here != "" and at_.distance_to(at(wide() * 0.5, 2.0)) < 22.0:
		panic()


# ---------------------------------------------------------------- what can be done there

func run(p: Player, dt: float) -> bool:
	if job and here != "" and inside(p.global_position) == here:
		return p.grab._from_behind() == null and job.run(p, dt)
	if here == "" or upset or not p.can_act() or p.action != "" or inside(p.global_position) != here:
		listen = 0.0
		return false
	var roam := Game.world.mission.roaming()
	var c := counter()
	var d := Vector2(p.global_position.x - at(c.x, c.y).x, (p.global_position.z - at(c.x, c.y).z))
	var close: bool = absf(d.x) < (3.4 if here in ["diner", "bar", "pawn"] else 2.0) and absf(d.y) < 1.0 and p.forward().z < -0.2
	if p.haul.thing and here == "pawn" and close:
		return _sell(p)
	if p.haul.who or p.haul.thing:
		return false
	if close:
		if Robbery.robbed(here):
			p.prompt = "They won't serve you tonight"
			p.prompt_action = ""
			return true
		if Game.wanted >= 2:
			p.prompt = "They won't serve you with that outside"
			p.prompt_action = ""
			return true
		p.prompt = {"diner": "Order something", "clothes": "Look at clothes", "pawn": "Do business", "bar": "Talk to the bartender", "guns": "Ask about the lint"}[here]
		p.prompt_action = "interact"
		if Input.is_action_just_pressed("interact"):
			call("_page_" + here)
		return true
	if not roam:
		return false
	return _next_to(p, dt)


## Somebody on the next seat: a tip to overhear in the diner, a fight to be had in the bar.
func _next_to(p: Player, dt: float) -> bool:
	var best: Npc = null
	var gap := 1.7
	for i in range(1, people.size()):
		var n: Npc = people[i]
		var to := (n.global_position - p.global_position) * Vector3(1, 0, 1)
		if n.guest and to.length() < gap and (to.length() < 0.5 or to.normalized().dot(p.forward()) > 0.3):
			gap = to.length()
			best = n
	if best == null:
		listen = 0.0
		return false
	if best.has_meta("regular"):
		Regulars.met(best)
	if here == "bar" and brawl == null:
		p.prompt = "Say something about his mother"
		p.prompt_action = "shove"
		if Input.is_action_just_pressed("shove"):
			_dare(best)
		return true
	if here != "diner" or int(Hideout.data().get("heard", -1)) == int(Hideout.data().night_no):
		return false
	p.prompt = "Hold to listen in"
	p.prompt_action = "interact"
	if not Input.is_action_pressed("interact"):
		listen = 0.0
		return true
	listen += dt / 4.0
	p.progress = listen
	if listen >= 1.0:
		listen = 0.0
		p.progress = 0.0
		Hideout.data().heard = int(Hideout.data().night_no)
		var t := Tips.make({"secret": ["crime", "crime", "stash", "car"].pick_random(), "name": "Somebody at the Blue Comet", "id": -1}, randf() < 0.2)
		Tips.pin(t)
		Game.notice.emit("%s It's on the planning wall" % t.text)
	return true


func _dare(n: Npc) -> void:
	var s: Dictionary = n.get_meta("seat")
	stand(n)
	n.global_position = at(s.at.x + (0.0 if s.stool else sin(float(s.yaw)) * -0.75), s.at.y + (-0.5 if s.stool else 0.0))
	n.role = "thug"
	n.hp = randf_range(70.0, 95.0)
	n.might = 1.15
	n.courage = 1.0
	_voice("dare", n)
	n._start_fight()
	n.timer = 60.0
	brawl = n
	for m: Variant in people:
		if is_instance_valid(m) and m != n and randf() < 0.5:
			_voice("cheer", m)
			break


func _sell(p: Player) -> bool:
	var j := p.haul.thing
	if j.goods != "":
		return false
	var worth := price(j)
	p.prompt = "Sell the %s. $%d" % [j.tag if j.tag != "" else Junk.KINDS[j.id].name, worth] if worth > 0 else "He's looking at the %s, and then at you" % (j.tag if j.tag != "" else str(Junk.KINDS[j.id].name))
	p.prompt_action = "shove" if worth > 0 else ""
	if worth > 0 and Input.is_action_just_pressed("shove"):
		p.haul.thing = null
		p.haul.lift = 0.0
		j.queue_free()
		Save.earn(worth, "Sold something")
		Sfx.ui("ui", -8.0, 1.3)
		Game.notice.emit("$%d. He didn't ask" % worth)
		Newspaper.note("pawn", {"sum": worth})
	return true


## Half of what it says it is worth, less when the police know it.
static func price(j: Junk) -> int:
	if j.worth > 0:
		return roundi(j.worth * (0.45 if j.hot else 0.6) / 5.0) * 5
	return {"old_tyre": 5, "metal_trash_can": 5, "wooden_crate_01": 10, "part": 15}.get(j.id, 0)


## Whatever is for sale and has no place of its own on a page opens on another one.
func _more(words: String, page: Callable) -> Array:
	return [words, page]


func _page_diner() -> void:
	var rows := Goods.eat(["coffee", "cola", "shake", "soup", "pie", "cheese", "pancakes", "burger", "loaf", "eggs", "blue"], _page_diner)
	rows.push_front(_more("Something to take along", _page_road))
	Hideout.page("Blue Comet Diner", "%s. %d%% on your feet" % [Goods.purse(), roundi(Game.world.player.hp)], rows)


func _page_road() -> void:
	var rows := Goods.pocket(["thermos", "sub", "slice", "donuts", "candy", "gum"], _page_road)
	if Hideout.owned() and Game.world.mission.roaming():
		for q: Array in [["Six plates to go, for upstairs. $30", 6, 30], ["Twelve plates to go. $55", 12, 55]]:
			rows.append([q[0], (func() -> void:
				Save.earn(-int(q[2]), "Plates to go")
				Hideout.data().food = mini(13, int(Hideout.data().food) + int(q[1]))
				Save.keep()
				_page_road()) if Save.cash >= int(q[2]) and int(Hideout.data().food) < 13 else null])
	rows.append(_more("Back to the counter", _page_diner))
	Hideout.page("To go", Goods.pockets_sub(), rows)


func _page_bar() -> void:
	var d := Hideout.data()
	var rows := Goods.eat(["ginger", "beer", "whiskey", "boiler", "nuts", "egg", "chili"], _page_bar)
	rows.append_array(Goods.pocket(["flask", "jerky"], _page_bar))
	if Game.world.mission.roaming():
		rows.append(["Buy the room a round. $40. People forget things", (func() -> void:
			Save.earn(-40, "A round at the bar")
			d.trouble = maxf(0.0, float(d.trouble) - 0.12)
			Closet.fade(0.15)
			Save.keep()
			_page_bar()) if Save.cash >= 40 else null])
		if Hideout.owned() and not Hideout.lent:
			rows.append(["Ask what he heard tonight. $60. It goes on the planning wall", (func() -> void:
				Save.earn(-60, "A tip")
				var t := Tips.make({"secret": ["car", "stash", "stash", "crime"].pick_random(), "name": "the bartender"}, false)
				Tips.pin(t)
				Game.notice.emit("On the planning wall: %s" % t.text)
				_page_bar()) if Save.cash >= 60 else null])
		var seen := []
		for s: Dictionary in Game.world.mission.crimes.spots:
			if s.kind not in seen and s.kind != "bank" and seen.size() < 4 and Crimes.heat(s.kind) < 0.5:
				seen.append(s.kind)
				rows.append(["Somebody needs a hand: %s, by %s" % [str(Crime.KINDS[s.kind].name).to_lower(), Crime.where(s.at)], Tips.go_to.bind(s)])
	Hideout.page("The Rookery", "$%s in your pocket" % Style.money(Save.cash), rows)


func _page_pawn() -> void:
	var d := Hideout.data()
	var rows := []
	var buy := func(what: String, n: int, most: int, cost: int, words: String) -> void:
		rows.append(["%s. $%d. You have %d" % [words, cost, int(d[what])], (func() -> void:
			Save.earn(-cost)
			d[what] = mini(most, int(d[what]) + n)
			Save.keep()
			_page_pawn()) if Save.cash >= cost and int(d[what]) < most else null])
	buy.call("tarp", 1, 3, 35, "A blue tarp")
	rows.append(_more("Things to swing", _page_swing))
	rows.append(_more("For the truck", _page_truck))
	if Hideout.owned() and Game.world.mission.roaming() and not Hideout.lent:
		rows.append(_more("Furniture, for upstairs", _page_house))
	rows.append_array(Goods.kit(["torch", "picks", "ties", "grip"], _page_pawn))
	rows.append_array(Goods.pocket(["aid"], _page_pawn))
	Hideout.page("Pawnshop", "%s. Carry something in and he'll make an offer" % Goods.purse(), rows)


func _page_swing() -> void:
	var rows := Arms.for_sale(["pan", "knuckles", "club", "hockey", "iron", "bat", "stick", "shovel", "wrench", "chain", "sledge", "metal"], _page_swing)
	rows.append(_more("Back to the counter", _page_pawn))
	Hideout.page("Things to swing", "%s. You carry three, and the rest waits in the weapons room" % Goods.purse(), rows)


func _page_truck() -> void:
	var rows := Goods.truck(_page_truck)
	rows.append(_more("Back to the counter", _page_pawn))
	Hideout.page("For the truck", "%s. It is on the truck before you are back" % Goods.purse(), rows)


func _page_house() -> void:
	var rows := Goods.house(_page_house)
	rows.append(_more("Back to the counter", _page_pawn))
	Hideout.page("Furniture", "%s. Two men carry it up and don't ask about the numbers" % Goods.purse(), rows)


func _page_clothes() -> void:
	var d := Hideout.data()
	var rows := [_more("Shoes, gloves and what goes underneath", _page_wear)]
	for q: String in Closet.sold():
		if q in d.clothes:
			continue
		var o: Dictionary = Closet.OUTFITS[q]
		rows.append(["%s. $%d" % [o.name, o.price], (func() -> void:
			Closet.buy(q)
			if Game.world.mission.roaming():
				d.wear = q
				Closet.dress(Game.world.player, true)
			Save.keep()
			_page_clothes()) if Save.cash >= int(o.price) else null])
	if rows.size() == 1:
		rows.append(["You own the store, more or less", null])
	Hideout.page(LIST.clothes.name, "$%s in your pocket. What you buy, you wear out, and the rest hangs in the closet upstairs" % Style.money(Save.cash), rows)


func _page_wear() -> void:
	var rows := Goods.kit(["shoes", "boots", "gloves", "belt", "scarf", "padding", "pouch"], _page_wear)
	rows.append(_more("Back to the clothes", _page_clothes))
	Hideout.page("Shoes and the rest", "%s. Bought once, on you from then on, whatever you wear" % Goods.purse(), rows)


func _page_guns() -> void:
	var rows := [_more("The machine by the dryers", _page_machine)]
	var dirt := Closet.burnt()
	if dirt > 0.01 and Game.world.mission.roaming():
		rows.append(["Wash what you have on. $4. Witnesses remember it half as well", (func() -> void:
			Save.earn(-4)
			Hideout.data().seen_in[Closet.wear()] = dirt * 0.5
			Save.keep()
			_page_guns()) if Save.cash >= 4 else null])
	rows.append_array(Arms.for_sale(["revolver", "pump", "beanbag"], _page_guns))
	rows.append_array(Goods.kit(["vest", "shells", "loader"], _page_guns))
	Hideout.page("Wayne", "%s. Nothing here was ever here" % Goods.purse(), rows)


func _page_machine() -> void:
	var rows := Goods.pocket(["bandage", "aspirin", "chips", "candy", "soda", "gum"], _page_machine)
	rows.append(_more("Back to Wayne", _page_guns))
	Hideout.page("The machine", Goods.pockets_sub(), rows)
