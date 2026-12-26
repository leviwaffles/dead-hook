class_name Bridges extends Node3D
## Two ways off our roof to the houses next door: a steel stairway along the taller one on the right, and planks over the alley on the left.
## Both can be pulled in from here, so that nobody follows. Which of them is out is kept in the book, so everybody sees the same.
const EAST := 39.1                         # x of the middle of the stairway, against the wall of the house next door
const FOOT := 10.2                         # z where it begins
const HEAD := -0.8                         # and where it ends
const TOP := 14.83                         # over the edge of that roof
const NEXT := 13.85                        # the roof there
const BACK := Vector3(0.0, -2.82, 4.61)    # how far the upper half slides down over the lower one
const GANG := -1.7                         # z of the middle of the gangway across the edge
const ALLEY := 4.0                         # z of the middle of the planks
const NEAR := Vector3(4.45, 9.16, 4.0)
const FAR := Vector3(-4.62, 11.02, 4.0)
const THERE := 10.60
const IN := [Vector3(13.8, 8.16, 5.35), Vector3(4.73, 8.16, 5.35)]
const LONG := 1.5                          # seconds to pull one in
static var me: Bridges
var h: Hideout
var slide := Node3D.new()
var flap := Node3D.new()
var board := Node3D.new()
var steel := 1.0                           # 1 when it is out
var planks := 1.0
var tick := 0.0
var k: Kit


static func built() -> bool:
	return is_instance_valid(me)


static func book() -> Dictionary:
	var d := Hideout.data()
	if not d.has("bridges"):
		d["bridges"] = {"steel": true, "planks": true}
	return d["bridges"]


func _init(house: Hideout) -> void:
	h = house
	me = self


func _exit_tree() -> void:
	if me == self:
		me = null


func _ready() -> void:
	_steel()
	_planks()
	for q: Vector3 in [Vector3(39.72, Warehouse.ROOF + 2.35, FOOT + 0.3), Vector3(EAST - 0.62, TOP + 1.0, HEAD + 0.1), Vector3(5.0, Warehouse.ROOF + 1.9, ALLEY - 1.0)]:
		_lamp(q)
	steel = 1.0 if book().steel else 0.0
	planks = 1.0 if book().planks else 0.0
	_pose()


# ---------------------------------------------------------------- what they are made of

static func _slab(b: StaticBody3D, a: Vector3, c: Vector3, half: float, thick := 0.12, lift := 0.0) -> void:
	var v := c - a
	var cs := CollisionShape3D.new()
	var s := BoxShape3D.new()
	s.size = Vector3(half * 2.0, thick, v.length())
	cs.shape = s
	cs.basis = Basis.looking_at(v.normalized(), Vector3.UP)
	cs.position = (a + c) * 0.5 + cs.basis.y * (lift - thick * 0.5)
	b.add_child(cs)


static func _iron() -> Material:
	return Mat.surf("paintedMetal", 1.4, Color(0.20, 0.22, 0.22), {"desat": 0.6})


## One flight with its steps, from a up to c, and a rail on the side where it is open.
func _flight(b: StaticBody3D, a: Vector3, c: Vector3, half: float) -> void:
	var st := _iron()
	var tread := Mat.surf("paintedMetal", 0.7, Color(0.30, 0.31, 0.31), {"desat": 0.7})
	for x: float in [-half, half]:
		k.tube(st, PackedVector3Array([a + Vector3(x, -0.10, 0), c + Vector3(x, -0.10, 0)]), 0.06, 4)
	var n := roundi((c.y - a.y) / 0.19)
	for i in n:
		var q := a.lerp(c, (i + 1.0) / n)
		k.cbox(tread, q + Vector3(0, -0.02, 0.12), Vector3(half * 2.0 - 0.04, 0.035, 0.27))
	_rail(b, a + Vector3(-half, 0, 0), c + Vector3(-half, 0, 0))
	k.tube(st, PackedVector3Array([a + Vector3(half, 0.95, 0), c + Vector3(half, 0.95, 0)]), 0.02, 6)
	_slab(b, a, c, half)


func _rail(b: StaticBody3D, a: Vector3, c: Vector3) -> void:
	var st := _iron()
	k.tube(st, PackedVector3Array([a + Vector3.UP * 1.0, c + Vector3.UP * 1.0]), 0.025, 7, Color.WHITE, -1.0, true)
	k.tube(st, PackedVector3Array([a + Vector3.UP * 0.52, c + Vector3.UP * 0.52]), 0.016, 5)
	var n := maxi(1, roundi(a.distance_to(c) / 1.3))
	for i in n + 1:
		var q := a.lerp(c, float(i) / n)
		k.tube(st, PackedVector3Array([q + Vector3.DOWN * 0.1, q + Vector3.UP * 1.0]), 0.02, 5)
	_slab(b, a, c, 0.03, 1.05, 1.05)


func _steel() -> void:
	var half := 0.66
	var foot := Vector3(EAST, Warehouse.ROOF, FOOT)
	var head := Vector3(EAST, TOP, HEAD)
	var way := (head - foot).normalized()
	k = Kit.new()
	var b := UnderBuild.body(self)
	var mid := foot + way * 6.75
	_flight(b, foot, mid, half)
	for q: float in [2.9, 5.9]: # legs
		var at := foot + way * q
		for x: float in [-half, half]:
			k.tube(_iron(), PackedVector3Array([Vector3(EAST + x, Warehouse.ROOF, at.z), at + Vector3(x, -0.1, 0)]), 0.04, 6)
		k.tube(_iron(), PackedVector3Array([Vector3(EAST - half, Warehouse.ROOF + 0.2, at.z), at + Vector3(half, -0.3, 0)]), 0.018, 5)
	k.commit(self, "low", false, 0.0)
	# the upper half
	add_child(slide)
	k = Kit.new()
	b = UnderBuild.body(slide)
	var lift := Vector3(0, 0.07, 0)
	_flight(b, foot + way * 6.35 + lift, head, half - 0.07)
	var tread := Mat.surf("paintedMetal", 0.7, Color(0.30, 0.31, 0.31), {"desat": 0.7})
	k.box(tread, Vector3(EAST - 0.66, TOP - 0.05, GANG - 0.9), Vector3(1.32, 0.05, HEAD - GANG + 0.9))
	_slab(b, Vector3(EAST, TOP, HEAD), Vector3(EAST, TOP, GANG - 0.9), 0.66)
	_rail(b, Vector3(EAST - 0.63, TOP, HEAD), Vector3(EAST - 0.63, TOP, GANG - 0.87))
	_rail(b, Vector3(EAST - 0.63, TOP, GANG - 0.87), Vector3(EAST + 0.63, TOP, GANG - 0.87))
	for z: float in [HEAD, GANG - 0.85]:
		k.tube(_iron(), PackedVector3Array([Vector3(EAST - 0.62, TOP - 0.08, z), Vector3(39.9, TOP - 1.1, z)]), 0.035, 6)
	k.commit(slide, "up", false, 0.0)
	# and what folds down over the edge
	slide.add_child(flap)
	flap.position = Vector3(39.74, TOP, GANG)
	k = Kit.new()
	b = UnderBuild.body(flap)
	var pts: Array[Vector3] = [Vector3(0, 0, 0), Vector3(0.62, 0, 0), Vector3(2.22, NEXT + 0.03 - TOP, 0)]
	for i in 2:
		_slab(b, pts[i], pts[i + 1], 0.84)
		var n := 2 if i == 0 else 6
		for j in n:
			var q := pts[i].lerp(pts[i + 1], (j + 0.5) / n)
			k.cbox(tread, q + Vector3(0, -0.02, 0), Vector3(0.29, 0.035, 1.68))
		for z: float in [-0.84, 0.84]:
			_rail(b, pts[i] + Vector3(0, 0, z), pts[i + 1] + Vector3(0, 0, z))
			k.tube(_iron(), PackedVector3Array([pts[i] + Vector3(0, -0.06, z), pts[i + 1] + Vector3(0, -0.06, z)]), 0.04, 4)
	k.commit(flap, "flap", false, 0.0)


## A caged work lamp, so that the way is found at night.
func _lamp(at: Vector3) -> void:
	k = Kit.new()
	var glow := StandardMaterial3D.new()
	glow.albedo_color = Color(1.0, 0.8, 0.5)
	glow.emission_enabled = true
	glow.emission = Color(1.0, 0.72, 0.38)
	glow.emission_energy_multiplier = 2.4
	k.cbox(glow, at + Vector3(0, 0.02, 0), Vector3(0.09, 0.13, 0.09))
	k.cbox(_iron(), at + Vector3(0, 0.11, 0), Vector3(0.14, 0.05, 0.14))
	for q: Vector3 in [Vector3(0.07, 0, 0.07), Vector3(-0.07, 0, 0.07), Vector3(0.07, 0, -0.07), Vector3(-0.07, 0, -0.07)]:
		k.tube(_iron(), PackedVector3Array([at + q + Vector3.UP * 0.1, at + q * 0.8 + Vector3.DOWN * 0.08]), 0.006, 4)
	if at.x < 10.0: # on a post of its own
		k.tube(_iron(), PackedVector3Array([Vector3(at.x, Warehouse.ROOF, at.z), at + Vector3.UP * 0.1]), 0.022, 6)
	k.commit(self if at.y < 12.0 else slide, "lamp", false, 0.0)
	var l := OmniLight3D.new()
	l.light_color = Color(1.0, 0.76, 0.46)
	l.light_energy = 1.5
	l.omni_range = 6.0
	l.omni_attenuation = 1.3
	l.shadow_enabled = false
	l.distance_fade_enabled = true
	l.distance_fade_begin = 45.0
	l.distance_fade_length = 15.0
	l.position = at + Vector3.DOWN * 0.05
	(self if at.y < 12.0 else slide).add_child(l)


func _planks() -> void:
	k = Kit.new()
	var b := UnderBuild.body(self)
	var wd := Mat.surf("wood", 1.4, Color(0.42, 0.33, 0.24))
	# a ramp of crates and boards up to the edge, on our side
	var a := Vector3(6.9, Warehouse.ROOF + 0.02, ALLEY)
	var c := Vector3(NEAR.x, NEAR.y - 0.03, ALLEY)
	_slab(b, a, c + Vector3(-0.1, 0, 0), 0.62)
	for z: float in [-0.41, 0.0, 0.41]:
		_board(wd, a + Vector3(0, 0, z), c + Vector3(0, 0, z), 0.38)
	for q: Array in [[5.55, 0.42], [4.85, 0.74]]:
		k.rbox(Mat.surf("wood", 1.2, Color(0.34, 0.26, 0.18)), Vector3(float(q[0]) - 0.25, Warehouse.ROOF, ALLEY - 0.5), Vector3(0.5, q[1], 1.0), 0.015)
	k.commit(self, "ramp", false, 0.0)
	# the planks themselves
	add_child(board)
	k = Kit.new()
	b = UnderBuild.body(board)
	var long := NEAR.distance_to(FAR)
	_slab(b, Vector3.ZERO, Vector3(0, 0, -long), 0.62, 0.07)
	for i in 3:
		_board(Mat.surf("wood", 1.4, [Color(0.42, 0.33, 0.24), Color(0.36, 0.29, 0.22), Color(0.46, 0.37, 0.26)][i]), Vector3((i - 1) * 0.41, 0, 0.12 * (i - 1)), Vector3((i - 1) * 0.41, 0, -long + 0.10 * (i % 2)), 0.38)
	for q: float in [0.8, long * 0.5, long - 0.8]:
		k.box(Mat.surf("wood", 1.4, Color(0.30, 0.23, 0.17)), Vector3(-0.60, -0.12, -q - 0.07), Vector3(1.20, 0.06, 0.14))
	k.commit(board, "planks", false, 0.0)
	# and down from the edge over there
	k = Kit.new()
	b = UnderBuild.body(self)
	_slab(b, FAR + Vector3(0.05, -0.02, 0), Vector3(-5.9, THERE + 0.02, ALLEY), 0.62)
	for z: float in [-0.41, 0.0, 0.41]:
		_board(wd, FAR + Vector3(0.05, -0.02, z), Vector3(-5.9, THERE + 0.02, ALLEY + z), 0.38)
	k.commit(self, "over", false, 0.0)


func _board(m: Material, a: Vector3, c: Vector3, wide: float) -> void:
	var v := c - a
	var side := v.normalized().cross(Vector3.UP).normalized() * wide * 0.5
	var up := side.normalized().cross(v.normalized()).abs() * Vector3(0, 0.05, 0)
	var q := [a - side, a + side, c + side, c - side]
	k.quad(m, q[0], q[1], q[2], q[3])
	k.quad(m, q[3] - up, q[2] - up, q[1] - up, q[0] - up)
	for i in 4:
		var o: Vector3 = q[(i + 1) % 4]
		k.quad(m, q[i] - up, o - up, o, q[i])


# ---------------------------------------------------------------- out and in

func _pose() -> void:
	flap.rotation.z = PI * 0.56 * (1.0 - smoothstep(0.5, 1.0, steel))
	slide.position = BACK * (1.0 - smoothstep(0.0, 0.55, steel))
	var f := smoothstep(0.0, 1.0, planks)
	var up := sin(f * PI) * 1.3
	var a: Vector3 = (IN[0] as Vector3).lerp(NEAR, f) + Vector3.UP * up
	var c: Vector3 = (IN[1] as Vector3).lerp(FAR, f) + Vector3.UP * up
	board.transform = Transform3D(Basis.looking_at((c - a).normalized(), Vector3.UP), a)


## Somebody is on it, or so close that it would hit them.
func busy(steel_one: bool) -> bool:
	var on := func(p: Vector3) -> bool:
		if steel_one:
			return p.x > 38.2 and p.x < 42.3 and p.z > -3.0 and p.z < 10.3 and p.y > Warehouse.ROOF + 0.25 and p.y < TOP + 0.8
		return p.x > -6.0 and p.x < 5.6 and absf(p.z - ALLEY) < 0.95 and p.y > 8.9 and p.y < 11.8
	if on.call(Game.world.player.where()):
		return true
	if Net.me:
		for n: Nick in Net.me.nicks.values():
			if is_instance_valid(n) and on.call(n.where()):
				return true
	for n: Variant in Game.world.crowd.npcs:
		if is_instance_valid(n) and n.is_inside_tree() and on.call(n.lying_at() if n.state == Npc.S.DOWN else n.global_position):
			return true
	return Mutt.me != null and Mutt.me.is_inside_tree() and on.call(Mutt.me.global_position)


## Pulls one of them in, or puts it back.
func set_out(what: String, on: bool) -> bool:
	if bool(book()[what]) == on:
		return true
	if busy(what == "steel"):
		return false
	book()[what] = on
	return true


func _process(dt: float) -> void:
	var b := book()
	for what: String in ["steel", "planks"]:
		var now: float = get(what)
		var goal := 1.0 if b[what] else 0.0
		if now == goal:
			continue
		if now == 1.0 - goal: # by whoever it was
			var at := Vector3(EAST, 12.0, 2.0) if what == "steel" else Vector3(5.0, 9.4, ALLEY)
			Sfx.at("winch" if what == "steel" else "clank", at, -5.0, 0.8 if what == "steel" else 0.55, 8.0)
		set(what, move_toward(now, goal, dt / LONG))
		_pose()
		if get(what) == goal:
			Sfx.at("clank", Vector3(EAST, 13.0, 0.0) if what == "steel" else Vector3(4.5, 9.1, ALLEY), -4.0, 0.6, 8.0)


func _physics_process(dt: float) -> void:
	tick -= dt
	if tick > 0.0 or not is_instance_valid(Game.world):
		return
	tick = 0.3
	var at := Game.player_pos()
	var close := at.distance_to(Vector3(22, 8, 5)) < 110.0 and at.y > -2.0
	visible = close
	if Rooftops.me and Warehouse.ROOF - 0.6 < at.y and _by(at): # what stands on the roofs next door is solid before anybody gets there
		Rooftops.me._look_up(at)
		Rooftops.me._make_solid()


static func _by(p: Vector3) -> bool:
	return p.x > -41.0 and p.x < 57.0 and p.z > -15.0 and p.z < 31.0


## Our roof, both bridges, and the one roof each of them leads to: as far as Danny goes.
static func near_(p: Vector3) -> bool:
	if p.y < Warehouse.ROOF - 0.5:
		return false
	if p.x > 2.0 and p.x < 40.3 and p.z > -4.2 and p.z < 14.2:
		return true
	return built() and (p.x >= 39.0 and p.x < 56.0 and p.z > -14.0 and p.z < 0.2 and p.y < 16.0 or p.x > -40.0 and p.x < 5.0 and absf(p.z) < 14.0 and p.y < 12.5)


static func on_one(p: Vector3) -> bool:
	return built() and p.y > Warehouse.ROOF + 0.4 and (p.x > 38.2 and p.x < 42.3 and p.z > -3.0 and p.z < 10.3 and p.y < 15.8 or p.x > -6.0 and p.x < 6.9 and absf(p.z - ALLEY) < 0.9 and p.y > 8.3 and p.y < 11.8)


## Where one can take hold of them: anywhere along the lower end on our roof, and from the roof at the other end.
const GRIPS := [
	["steel", Vector3(EAST, Warehouse.ROOF, FOOT + 0.75), Vector3(EAST, Warehouse.ROOF, 3.0)], ["steel", Vector3(42.6, NEXT, GANG), Vector3(42.6, NEXT, GANG)],
	["planks", Vector3(7.5, Warehouse.ROOF, ALLEY), Vector3(NEAR.x, Warehouse.ROOF, ALLEY)], ["planks", Vector3(-6.6, THERE, ALLEY), Vector3(-6.6, THERE, ALLEY)]]
const REACH := 3.0


## Which of them somebody at this place means, or "". Right beside it, it doesn't matter where they look.
static func meant(at: Vector3, look: Vector3) -> String:
	var best := ""
	var score := REACH
	for q: Array in GRIPS:
		var to: Vector3 = Geometry3D.get_closest_point_to_segment(at, q[1], q[2]) - at
		if absf(to.y) > 0.5:
			continue
		to.y = 0.0
		var far := to.length()
		if far < score and (far < 1.5 or look.dot(to / far) > 0.4):
			best = q[0]
			score = far
	return best


## What there is to do here for somebody on foot.
func run(p: Player) -> bool:
	if not p.can_act() or p.action != "" or p.haul.who or p.haul.thing or p.global_position.y < Warehouse.ROOF - 0.4:
		return false
	var what := meant(p.global_position, p.forward())
	if what == "":
		return false
	var out: bool = book()[what]
	p.prompt = ("Pull in %s" if out else "Put out %s") % ("the stairway" if what == "steel" else "the planks")
	p.prompt_action = "interact"
	if Input.is_action_just_pressed("interact") and get(what) in [0.0, 1.0] and not set_out(what, not out):
		Game.notice.emit("Not while somebody is on it")
	return true


# ---------------------------------------------------------------- those who come over them in a raid

## The way over one that was left out, down to the door of our roof and to the head of the stairs inside.
static func raid_way() -> Array:
	if not built():
		return []
	var b := book()
	if b.steel and me.steel == 1.0:
		return [Vector3(45.3, NEXT, -5.2), Vector3(45.0, NEXT, GANG), Vector3(41.95, NEXT, GANG), Vector3(EAST, TOP, GANG), Vector3(EAST, Warehouse.ROOF, FOOT + 0.7), Vector3(36.9, Warehouse.ROOF, 8.4), Vector3(31.0, Warehouse.ROOF, 5.3)]
	if b.planks and me.planks == 1.0:
		return [Vector3(-14.0, THERE, 3.0), Vector3(-6.4, THERE, ALLEY), Vector3(FAR.x, FAR.y, ALLEY), Vector3(NEAR.x, NEAR.y, ALLEY), Vector3(7.4, Warehouse.ROOF, ALLEY), Vector3(12.0, Warehouse.ROOF, 5.4)]
	return []
