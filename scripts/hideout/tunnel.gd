class_name Tunnel extends Node3D
## The way down to the trains: a shelf in the new part that swings aside, a ramp that turns back under the building, a passage over the track,
## and a roll-up door in the wall on the side of the track where there is room to walk. Bought like everything else in the garage; until then
## there is only a wall. Heights and places are those of the city.
const DOOR := Vector3(-45.0, -10.4, 43.62)  # the roll-up door
const SPAN := 2.4
const TALL := 2.4
const X0 := 44.40                           # the hole in the wall, behind the shelf
const X1 := 46.46
const WALL := -3.70                         # the inside of the wall, in the new part
const DEPTH := 0.36                         # of the shelf
const HEAD := 2.20
const SHAFT := Rect2(44.3, -10.3, 10.9, 6.6)  # what is above the street of it, inside the house next door
const HOLE := Rect2(40.2, -10.5, 15.1, 6.5)   # and where the ground under the city is left out
const UP := 0.03
const TURN := -1.05
const MID := -5.4
const LOW := -10.4
const HIGH := 2.55
const PIECE := 136                          # the piece of the subway tunnel the door is in
const CORNER := Rect2(-19.9, -11.8, 4.3, 4.3) # wide enough to turn a motorcycle
const BEND := Rect2(-18.4, 45.6, 4.3, 4.3)
const WAY: Array[Vector3] = [Vector3(45.6, UP, -2.6), Vector3(45.7, UP, -5.8), Vector3(53.8, TURN, -5.8), Vector3(53.8, TURN, -8.9), Vector3(30.65, MID, -8.9),
	Vector3(-17.0, MID, -8.9), Vector3(-17.0, MID, 47.0), Vector3(-43.4, LOW, 47.0), Vector3(-45.0, LOW, 46.6), Vector3(-45.0, LOW, 42.2)]
const PARTS: Array[Rect2] = [Rect2(44.3, -7.2, 10.9, 3.5), Rect2(52.4, -10.3, 2.8, 5.9), Rect2(-18.4, -10.3, 70.8, 2.8), Rect2(-18.4, -7.5, 2.8, 53.1),
	Rect2(-47.0, 45.6, 31.4, 2.8), Rect2(-46.2, 43.62, 2.4, 2.0), CORNER, BEND]
const LAMPS: Array[Vector3] = [Vector3(46.2, 2.05, -7.12), Vector3(55.1, 1.0, -7.4), Vector3(44.0, -0.35, -10.22), Vector3(33.0, -2.5, -7.58), Vector3(20.0, -3.3, -10.22), Vector3(7.0, -3.3, -7.58),
	Vector3(-6.0, -3.3, -10.22), Vector3(-18.32, -3.3, -4.0), Vector3(-15.68, -3.3, 9.0), Vector3(-18.32, -3.3, 22.0), Vector3(-15.68, -3.3, 35.0), Vector3(-17.0, -3.3, 49.82), Vector3(-29.0, -5.4, 45.68), Vector3(-39.0, -7.4, 48.32), Vector3(-45.0, -8.2, 48.32)]
const WATCH := 150.0                        # how long they stand there
static var me: Tunnel
var h: Hideout
var root := Node3D.new()                    # what is only drawn when somebody may see it
var body: StaticBody3D
var k: Kit
var shelf := Node3D.new()
var leaf: CollisionShape3D
var door: RollDoor
var open := false
var amount := 0.0
var stay := 0.0
var beat := 0.0
var guards: Array[Npc] = []                 # police who saw the door open, and wait
var told := 0.0
var rumble := 0.0
var barred := false


static func built() -> bool:
	return is_instance_valid(me)


## In the passage, from the shelf to the roll-up door.
static func inside(p: Vector3) -> bool:
	if not built() or p.y > 2.6 or p.y < LOW - 0.8:
		return false
	var q := Vector2(p.x, p.z)
	for i in PARTS.size():
		if PARTS[i].has_point(q):
			var y := floor_at(i, q)
			return p.y > y - 0.9 and p.y < y + 2.7
	return false


## How high the floor is in one of the parts.
static func floor_at(i: int, q: Vector2) -> float:
	match i:
		0: return lerpf(UP, TURN, clampf((q.x - 47.0) / 5.4, 0.0, 1.0))
		1: return TURN
		2: return lerpf(TURN, MID, clampf((52.4 - q.x) / 21.75, 0.0, 1.0))
		3: return MID
		6, 7: return MID
		4: return lerpf(MID, LOW, clampf((-18.4 - q.x) / 25.0, 0.0, 1.0))
	return LOW


func _init(house: Hideout) -> void:
	h = house
	me = self


func _ready() -> void:
	add_child(root)
	body = UnderBuild.body(self)
	_dig()
	_shelf()
	_door()
	Game.world.city.warehouse.cork(false)
	if Under.up_and_running():
		Under.me.redo(PIECE)


func _exit_tree() -> void:
	if me == self:
		me = null
	var c := Game.world.city if is_instance_valid(Game.world) else null
	if is_instance_valid(c) and is_instance_valid(c.warehouse):
		c.warehouse.cork(true)
	if Under.up_and_running():
		Under.me.redo(PIECE)


static func book() -> Dictionary:
	var d := Hideout.data()
	if not d.has("tunnel"):
		d["tunnel"] = {"lock": false, "watch": 0.0}
	return d["tunnel"]


# ---------------------------------------------------------------- what it is made of

func _sheet(m: Material, a: Vector3, b: Vector3, n: Vector3, high: float) -> void:
	if (b - a).dot(Vector3.UP.cross(n)) < 0.0:
		var c := a
		a = b
		b = c
	k.quad(m, a, b, b + Vector3.UP * high, a + Vector3.UP * high)


func _flat(m: Material, r: Rect2, y: float, down := false) -> void:
	var a := r.position
	var e := r.end
	if down:
		k.quad(m, Vector3(a.x, y, a.y), Vector3(e.x, y, a.y), Vector3(e.x, y, e.y), Vector3(a.x, y, e.y))
	else:
		k.quad(m, Vector3(a.x, y, e.y), Vector3(e.x, y, e.y), Vector3(e.x, y, a.y), Vector3(a.x, y, a.y))


## A straight piece from one floor to another. half: half its width.
func _run(a: Vector3, c: Vector3, half := 1.4, high := HIGH) -> void:
	var fl := UnderBuild.rough(Color(0.27, 0.255, 0.24))
	var wall := UnderBuild.rough(Color(0.36, 0.34, 0.31))
	var way := ((c - a) * Vector3(1, 0, 1)).normalized()
	var side := way.cross(Vector3.UP) * half
	for s: float in [-1.0, 1.0]:
		_sheet(wall, a + side * s, c + side * s, -side.normalized() * s, high)
	var up := Vector3.UP * high
	k.quad(fl, a - side, a + side, c + side, c - side)
	k.quad(wall, a + side + up, a - side + up, c - side + up, c + side + up)
	# what one walks on and runs into
	var v := c - a
	for y: float in [-0.15, high + 0.15]:
		var cs := CollisionShape3D.new()
		var b := BoxShape3D.new()
		b.size = Vector3(half * 2.0 + 0.5, 0.3, v.length() + (0.06 if y < 0.0 else 0.0))
		cs.shape = b
		cs.basis = Basis.looking_at(v.normalized(), Vector3.UP)
		cs.position = (a + c) * 0.5 + cs.basis.y * y
		body.add_child(cs)
	var lo := minf(a.y, c.y) - 0.3
	var hi := maxf(a.y, c.y) + high + 0.2
	for s: float in [-1.0, 1.0]:
		var mid := (a + c) * 0.5 + side.normalized() * (half + 0.15) * s
		var z := (v * Vector3(1, 0, 1)).abs()
		var size_ := Vector3(maxf(z.x, 0.3), hi - lo, maxf(z.z, 0.3))
		UnderBuild.solid(body, Vector3(mid.x, (lo + hi) * 0.5, mid.z) - size_ * 0.5, size_)
	# pipes along the wall, and a cable
	for q: Array in [[high - 0.22, 0.075, Color(0.20, 0.09, 0.05)], [high - 0.42, 0.040, Color(0.13, 0.12, 0.11)], [high - 0.55, 0.018, Color(0.03, 0.03, 0.03)]]:
		var off := side.normalized() * (half - 0.11) + Vector3.UP * float(q[0])
		k.tube(UnderBuild.iron(q[2]), PackedVector3Array([a + off, c + off]), q[1], 8)
	var n := maxi(1, roundi(v.length() / 5.0))
	for i in n:
		var p := a.lerp(c, (i + 0.5) / n) + side.normalized() * (half - 0.10) + Vector3.UP * (high - 0.62)
		k.cbox(UnderBuild.iron(Color(0.16, 0.12, 0.09)), p + Vector3.UP * 0.25, Vector3(0.05, 0.62, 0.05) + way.abs() * 0.03)


## A corner. gaps: which sides are open, and from where to where: [side, from, to, top]; sides are x-, x+, z-, z+.
func _room(r: Rect2, y: float, gaps: Array) -> void:
	var wall := UnderBuild.rough(Color(0.36, 0.34, 0.31))
	_flat(UnderBuild.rough(Color(0.27, 0.255, 0.24)), r, y)
	_flat(wall, r, y + HIGH, true)
	UnderBuild.solid(body, Vector3(r.position.x - 0.3, y - 0.3, r.position.y - 0.3), Vector3(r.size.x + 0.6, 0.3, r.size.y + 0.6))
	UnderBuild.solid(body, Vector3(r.position.x - 0.3, y + HIGH, r.position.y - 0.3), Vector3(r.size.x + 0.6, 0.3, r.size.y + 0.6))
	for s in 4:
		var x := s < 2
		var at := [r.position.x, r.end.x, r.position.y, r.end.y][s] as float
		var from := r.position.y if x else r.position.x
		var to := r.end.y if x else r.end.x
		var n := [Vector3.RIGHT, Vector3.LEFT, Vector3.BACK, Vector3.FORWARD][s] as Vector3
		var mine := gaps.filter(func(g: Array) -> bool: return g[0] == s)
		mine.sort_custom(func(a: Array, b: Array) -> bool: return a[1] < b[1])
		for g: Array in mine + [[s, to, to, 9.0]]:
			_part(wall, x, at, from, g[1], y, HIGH, n)
			if float(g[3]) < HIGH:
				_part(wall, x, at, g[1], g[2], y + float(g[3]), HIGH - float(g[3]), n)
			from = g[2]


func _part(m: Material, x: bool, at: float, from: float, to: float, y: float, high: float, n: Vector3) -> void:
	if to - from < 0.01:
		return
	var a := Vector3(at, y, from) if x else Vector3(from, y, at)
	var b := Vector3(at, y, to) if x else Vector3(to, y, at)
	_sheet(m, a, b, n, high)
	var out := -n * 0.3
	var lo := Vector3(minf(a.x, b.x + out.x), y, minf(a.z, b.z + out.z))
	var hi := Vector3(maxf(b.x, a.x + out.x), y + high, maxf(b.z, a.z + out.z))
	UnderBuild.solid(body, lo, hi - lo)


func _dig() -> void:
	k = Kit.new()
	_room(Rect2(44.3, -7.2, 2.7, 2.8), UP, [[1, -7.2, -4.4, 9.0], [3, X0, X1, HEAD]])
	_run(Vector3(47.0, UP, -5.8), Vector3(52.4, TURN, -5.8))
	_room(Rect2(52.4, -10.3, 2.8, 5.9), TURN, [[0, -10.3, -7.5, 9.0], [0, -7.2, -4.4, 9.0]])
	_run(Vector3(52.4, TURN, -8.9), Vector3(30.65, MID, -8.9))
	_run(Vector3(30.65, MID, -8.9), Vector3(-15.6, MID, -8.9))
	_room(CORNER, MID, [[1, -10.3, -7.5, 9.0], [3, -18.4, -15.6, 9.0]])
	_run(Vector3(-17.0, MID, -7.5), Vector3(-17.0, MID, 45.6))
	_room(BEND, MID, [[2, -18.4, -15.6, 9.0], [0, 45.6, 48.4, 9.0]])
	_run(Vector3(-18.4, MID, 47.0), Vector3(-43.4, LOW, 47.0))
	_room(Rect2(-47.0, 45.6, 3.6, 2.8), LOW, [[1, 45.6, 48.4, 9.0], [2, -46.2, -43.8, TALL]])
	_run(Vector3(-45.0, LOW, 45.6), Vector3(-45.0, LOW, 43.45), SPAN * 0.5, TALL)
	# the hole in the wall
	var wall := UnderBuild.rough(Color(0.36, 0.34, 0.31))
	var con := Mat.surf("concreteDirty", 3.2, Color(0.40, 0.39, 0.38), {"expose": 0.0})
	_flat(con, Rect2(X0, -4.4, X1 - X0, 0.71), UP - 0.002)
	_flat(wall, Rect2(X0, -4.4, X1 - X0, 0.70), HEAD, true)
	_sheet(wall, Vector3(X0, UP, -4.4), Vector3(X0, UP, WALL), Vector3.RIGHT, HEAD - UP)
	_sheet(wall, Vector3(X1, UP, -4.4), Vector3(X1, UP, WALL), Vector3.LEFT, HEAD - UP)
	UnderBuild.solid(body, Vector3(X0 - 0.3, HEAD, -4.4), Vector3(X1 - X0 + 0.6, 0.5, 0.7))
	UnderBuild.solid(body, Vector3(X0 - 0.3, 0.0, -4.4), Vector3(0.3, HEAD, 0.68))
	UnderBuild.solid(body, Vector3(X1, 0.0, -4.4), Vector3(0.3, HEAD, 0.68))
	UnderBuild.solid(body, Vector3(X0, UP - 0.3, -4.5), Vector3(X1 - X0, 0.3, 0.8))
	# lamps in cages
	for i in LAMPS.size():
		var at := LAMPS[i]
		var out := Vector3.ZERO
		for r in PARTS:
			for q: Array in [[at.x - r.position.x, Vector3.RIGHT], [r.end.x - at.x, Vector3.LEFT], [at.z - r.position.y, Vector3.BACK], [r.end.y - at.z, Vector3.FORWARD]]:
				if r.has_point(Vector2(at.x, at.z)) and absf(q[0]) < 0.12:
					out = q[1]
		k.cbox(Mat.emissive(Color(1.0, 0.68, 0.34), 7.0), at + out * 0.05, Vector3(0.11, 0.17, 0.11))
		for y: float in [-0.10, 0.0, 0.10]:
			k.cbox(UnderBuild.iron(Color(0.12, 0.12, 0.11)), at + out * 0.05 + Vector3.UP * y, Vector3(0.17, 0.012, 0.17))
		k.cbox(UnderBuild.iron(Color(0.12, 0.12, 0.11)), at + Vector3.UP * 0.13, Vector3(0.20, 0.05, 0.20))
		var l := UnderBuild.light(root, at + out * 0.35, Color(1.0, 0.72, 0.42), 2.7 if i > 1 else 1.7, 8.5 if i > 1 else 4.6)
		if i in [6, 13]:
			l.add_to_group("underflicker")
	for q: Vector3 in [Vector3(24.0, MID, -9.3), Vector3(2.0, MID, -8.4), Vector3(-17.4, MID, 14.0), Vector3(-16.6, MID, 40.0), Vector3(-45.6, LOW, 46.9)]:
		UnderBuild.puddle(k, q + Vector3.UP * 0.012, 0.75)
	UnderBuild.scribble(k, Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(-18.385, MID + 1.35, 30.0)), 3, 1.3)
	UnderBuild.scribble(k, Transform3D(Basis.IDENTITY, Vector3(-3.0, MID + 1.3, -10.285)), 11, 1.2)
	k.commit(root, "tunnel", false, 0.0)


## An old steel shelf on a hidden hinge, with what collects on shelves.
func _shelf() -> void:
	add_child(shelf)
	shelf.position = Vector3(X0 + 0.01, UP, WALL - DEPTH)
	var q := Kit.new()
	var st := Furnish.iron(Color(0.20, 0.22, 0.23))
	var w := X1 - X0 - 0.02
	var tall := HEAD - UP - 0.02
	q.box(Furnish.wood(Color(0.16, 0.12, 0.09)), Vector3(0.0, 0.01, 0.0), Vector3(w, tall - 0.01, 0.03))
	for x: float in [0.0, w * 0.5 - 0.02, w - 0.04]:
		q.box(st, Vector3(x, 0.01, 0.03), Vector3(0.04, tall - 0.01, DEPTH - 0.04))
	for i in 5:
		q.box(st, Vector3(0.0, 0.06 + i * 0.52, 0.03), Vector3(w, 0.03, DEPTH - 0.035))
	var r := RandomNumberGenerator.new()
	r.seed = 12
	for i in 4:
		var x := 0.09
		while x < w - 0.24:
			var wide := r.randf_range(0.10, 0.30)
			var tint := [Color(0.34, 0.24, 0.15), Color(0.10, 0.16, 0.26), Color(0.38, 0.08, 0.05), Color(0.16, 0.22, 0.14), Color(0.42, 0.36, 0.12), Color(0.24, 0.24, 0.25)][r.randi() % 6] as Color
			var y := 0.09 + i * 0.52
			if absf(x + wide * 0.5 - w * 0.5) < wide * 0.5 + 0.03:
				x = w * 0.5 + 0.04
			if r.randf() < 0.4:
				q.lathe(Props.enamel(tint, 0.7), Vector3(x + 0.08, y, DEPTH * 0.55), PackedVector2Array([Vector2(0.075, 0.0), Vector2(0.075, 0.19), Vector2(0.08, 0.195), Vector2(0.0, 0.195)]), 14)
				x += 0.19
			elif r.randf() < 0.85:
				q.rbox(Furnish.paper(tint * 1.3), Vector3(x, y, 0.08), Vector3(wide, r.randf_range(0.12, 0.36), 0.22), 0.01)
				x += wide + r.randf_range(0.01, 0.12)
			else:
				x += 0.2
	q.commit(shelf, "shelf", false, 60.0)
	var b := StaticBody3D.new()
	b.collision_layer = 1
	b.collision_mask = 0
	shelf.add_child(b)
	leaf = UnderBuild.solid(b, Vector3(0.0, 0.0, 0.02), Vector3(w, tall, DEPTH - 0.02))


func _door() -> void:
	door = RollDoor.new()
	add_child(door)
	door.position = DOOR
	door.setup(SPAN, TALL)
	var q := Kit.new()
	var rust := Mat.surf("shutterRust", 1.5, Color(0.34, 0.31, 0.27), {"metal": 0.4, "grime": 1.0, "expose": 0.0})
	q.box(rust, Vector3(-SPAN * 0.5, 0.03, -0.055), Vector3(SPAN, TALL - 0.03, 0.025))
	UnderBuild.scribble(q, Transform3D(Basis(Vector3.UP, PI), Vector3(0.35, 0.85, -0.062)), 7, 1.1)
	q.commit(door.leaf, "dirt", false, 60.0)
	UnderBuild.text(door.leaf, Transform3D(Basis(Vector3.UP, PI), Vector3(-0.55, 1.62, -0.066)), "117", Color(0.42, 0.38, 0.28), 0.30, 0.6, "Oswald")
	UnderBuild.text(door.leaf, Transform3D(Basis(Vector3.UP, PI), Vector3(-0.55, 1.50, -0.066)), "SIGNALS", Color(0.36, 0.33, 0.25), 0.07, 0.6, "Oswald")
	door.add_lever(Vector3(-1.62, 1.25, 45.62 - DOOR.z))
	barred = bool(book().lock)
	door.pull(-1 if barred else 0)


# ---------------------------------------------------------------- who it opens for

func swing() -> void:
	if not open:
		Sfx.at("clank", shelf.global_position + Vector3(1.0, 1.0, 0.0), -9.0, 0.55, 5.0)
		Sfx.at("door_open", shelf.global_position + Vector3(1.0, 1.0, 0.0), -7.0, 0.6, 5.0)
	open = true
	stay = 1.4


func _swing() -> void:
	swing()
	if Net.me:
		Net.me.tell(0, "shelf", [])


## Somebody who is led through walls and doors is about to come through here.
func pass_(at: Vector3, to: Vector3) -> void:
	if absf(at.x - (X0 + X1) * 0.5) < 2.2 and absf(at.z - WALL) < 2.4 and absf(at.y) < 1.2 and (at.z > WALL) != (to.z > WALL) and to.x > 40.0:
		if not open:
			_swing()
		stay = 1.4


static func _by_shelf(p: Vector3) -> bool:
	return p.y > -1.0 and p.y < 1.4 and p.x > X0 - 0.4 and p.x < X1 + 0.4 and p.z > WALL - 2.8 and p.z < WALL + 1.0


## Everybody and everything the shelf or the door must not come down on.
func _in_way(near_: Callable) -> bool:
	var p := Game.world.player
	if near_.call(p.where()):
		return true
	if Net.me:
		for n: Nick in Net.me.nicks.values():
			if is_instance_valid(n) and near_.call(n.where()):
				return true
	for n: Variant in Game.world.crowd.npcs:
		if is_instance_valid(n) and n.is_inside_tree() and near_.call(n.lying_at() if n.state == Npc.S.DOWN else n.global_position):
			return true
	if Mutt.me and Mutt.me.is_inside_tree() and near_.call(Mutt.me.global_position):
		return true
	if is_instance_valid(Wagon.mine) and Wagon.mine.is_inside_tree() and near_.call(Wagon.mine.global_position):
		return true
	for v: Variant in Game.world.traffic.cars:
		if is_instance_valid(v) and near_.call(v.global_position):
			return true
	for j: Variant in Junk.all:
		if is_instance_valid(j) and j.is_inside_tree() and j.lies_in == null and near_.call(j.global_position):
			return true
	return false


## Somebody who comes along is still on the other side of it.
func _to_come(side: Callable) -> bool:
	var p := Game.world.player.where()
	var who: Array = []
	if Helper.me and Helper.me.side.out and is_instance_valid(Helper.me.man):
		who.append(Helper.me.man)
	if Mutt.me and Mutt.me.out:
		who.append(Mutt.me)
	return who.any(func(n: Node3D) -> bool: return n.is_inside_tree() and n.global_position.distance_to(p) < 13.0 and side.call(n.global_position) != side.call(p))


## What there is to do here for somebody on foot. True when it has the key.
func run(p: Player) -> bool:
	if not p.can_act() or p.action != "":
		return false
	var at := p.global_position
	var by := absf(at.x - (X0 + X1) * 0.5) < 1.5 and absf(at.y) < 1.2 and (at.z > WALL and at.z < WALL + 1.7 or at.z < WALL - DEPTH and at.z > WALL - 2.6)
	if by and not open and Vector3(0, 0, -1.0 if at.z > WALL else 1.0).dot(p.forward()) > 0.5:
		p.prompt = "Push the shelf aside"
		p.prompt_action = "interact"
		p.haul.shuts = true
		if Input.is_action_just_pressed("interact"):
			_swing()
		return true
	if not inside(at):
		return false
	if at.distance_to(DOOR + Vector3(-1.62, 0.0, 2.7)) < 1.25 and p.forward().z < -0.4 and p.haul.who == null and p.haul.thing == null:
		var on: bool = book().lock
		p.prompt = "Unlock the door to the trains" if on else "Lock the door to the trains"
		p.prompt_action = "shove"
		if Input.is_action_just_pressed("shove"):
			book().lock = not on
			Save.keep()
			Sfx.at("clank", DOOR + Vector3(-1.6, 1.2, 1.9), -8.0, 0.8, 5.0)
			Game.notice.emit("The door to the trains opens for you again" if on else "The door to the trains is locked")
		return true
	return is_instance_valid(Wagon.mine) and Wagon.mine.run(p)


# ---------------------------------------------------------------- every tick

func _physics_process(dt: float) -> void:
	if not is_instance_valid(Game.world) or not is_instance_valid(Game.world.player):
		return
	var p := Game.world.player
	var at := p.where()
	var gap := absf(at.x - (X0 + X1) * 0.5) + absf(at.z - WALL) if absf(at.y) < 2.0 else 1e9
	if gap < 6.0 and not open: # hands full, or on two wheels
		var to := Vector3((X0 + X1) * 0.5, at.y, WALL) - at
		if p.car is Bike and absf(p.car.speed) > 0.4 and to.normalized().dot(-p.car.global_basis.z) * signf(p.car.speed) > 0.75 and to.length() < 4.6 or is_instance_valid(Wagon.mine) and Wagon.mine.held and to.length() < 1.7 and to.normalized().dot(p.forward()) > 0.6:
			_swing()
	if open:
		stay -= dt
		if stay <= 0.0:
			if _in_way(_by_shelf) or _to_come(func(q: Vector3) -> bool: return inside(q)):
				stay = 0.5
			else:
				open = false
				Sfx.at("door_open", shelf.global_position + Vector3(1.0, 1.0, 0.0), -9.0, 0.55, 5.0)
	var goal := 1.0 if open else 0.0
	if amount != goal:
		amount = move_toward(amount, goal, dt / 0.9)
		shelf.rotation.y = PI * 0.5 * smoothstep(0.0, 1.0, amount)
		leaf.disabled = true
		if amount == 0.0:
			Sfx.at("clank", shelf.global_position + Vector3(1.0, 0.6, 0.0), -10.0, 0.5, 5.0)
	elif leaf.disabled and (amount == 0.0 or not _in_way(func(q: Vector3) -> bool: return absf(q.y) < 1.4 and q.x < X0 + 0.80 and q.x > X0 - 0.5 and q.z < WALL - 0.2 and q.z > WALL - 2.8)):
		leaf.disabled = false
	beat -= dt
	if beat <= 0.0:
		beat = 0.1
		_mind_door(at)
		_mind_police(p, at)
		_seen()
	if at.y < MID - 1.0 or rumble > 0.0:
		_shakes(dt, p, at)


func _seen() -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	var eye := cam.global_position
	var low := h.w.low.static_root.visible
	root.visible = inside(eye - Vector3.UP * 0.8) or amount > 0.0 and low or door.amount > 0.0 and eye.distance_to(DOOR) < 90.0
	shelf.visible = low or root.visible
	door.visible = eye.y < -4.0


func _mind_door(at: Vector3) -> void:
	var by := func(q: Vector3) -> bool: return absf(q.x - DOOR.x) < 1.75 and absf(q.z - DOOR.z) < 1.5 and absf(q.y - DOOR.y) < 1.8
	var want := at.distance_to(DOOR + Vector3.UP * (at.y - DOOR.y)) < (5.0 if Game.world.player.car else 3.2) and absf(at.y - DOOR.y) < 1.8 and absf(at.x - DOOR.x) < 3.2
	if Net.me and Share.near_others(DOOR, 3.0):
		want = true
	if not want and door.open and _to_come(func(q: Vector3) -> bool: return q.z > DOOR.z):
		want = true
	for n: Variant in Game.world.crowd.npcs:
		if not want and is_instance_valid(n) and n.led and n.role != "cop" and absf(n.global_position.y - DOOR.y) < 1.5 and n.global_position.distance_to(DOOR) < 1.9:
			want = true
	if bool(book().lock) != barred: # by whoever used the lever
		barred = bool(book().lock)
		door.pull(-1 if barred else 0)
	if book().lock:
		if want and at.z < DOOR.z and at.distance_to(DOOR) < 3.0 and told <= 0.0:
			told = 12.0
			Game.notice.emit("It's locked. The lever is inside")
		want = false
	told -= 0.1
	if door.open and not want and _in_way(by):
		return
	door.swing(want)


## Nobody knows about the door. Whoever sees it open for somebody stands in front of it for a while, and tells the others.
func _mind_police(p: Player, at: Vector3) -> void:
	var b := book()
	if float(b.watch) > 0.0 and Homes.keeper():
		b.watch = maxf(0.0, float(b.watch) - 0.1)
	guards = guards.filter(func(n: Variant) -> bool: return is_instance_valid(n) and n.state != Npc.S.DOWN)
	if door.amount > 0.25 and absf(at.y - LOW) < 1.6 and at.distance_to(DOOR) < 2.6:
		for n: Variant in Game.world.crowd.npcs:
			if is_instance_valid(n) and n.role == "cop" and not n.tied and not n.guest and not n.ghost and n.state != Npc.S.DOWN and n.global_position.y < -8.0 and n.global_position.z < DOOR.z and (n.led or n.state in [Npc.S.PURSUE, Npc.S.FIGHT]) \
					and Game.wanted > 0 and n.global_position.distance_to(at) < 26.0 and Game.world.police._sees(n.global_position, 26.0):
				_spotted()
				break
	if float(b.watch) <= 0.0:
		for n in guards:
			if n.dist_to_player() > 25.0:
				Game.world.crowd.npcs.erase(n)
				n.queue_free()
			else:
				n.led = false
				n.keep = false
				n.state = Npc.S.WALK
		guards.clear()
		return
	if guards.is_empty() and not (Net.guest() and Share.near_others(DOOR, 34.0)) and Game.wanted == 0 and at.y < -8.0 and at.distance_to(DOOR) < 34.0 and at.distance_to(DOOR) > 9.0:
		for i in 2: # they are still there
			guards.append(_guard(DOOR + Vector3(-1.1 + i * 2.2, 0.02, -1.0 - i * 0.2)))
	for i in guards.size():
		var n := guards[i]
		if n.ghost or Game.wanted > 0 and not inside(at):
			continue
		if not inside(at) and n.state == Npc.S.WAIT and n.global_position.distance_to(at) < 7.0 and Game.world.police._sees(n.global_position, 9.0) or door.amount > 0.6 and at.distance_to(DOOR) < 3.0 and n.global_position.distance_to(DOOR) < 6.0:
			Game.set_wanted(1)
			Game.shout(n, "You! Away from that door!", 2.2)
			n.led = false
			n.state = Npc.S.PURSUE
			continue
		stand(n, i, 0.1)


func _spotted() -> void:
	var b := book()
	if float(b.watch) < WATCH - 40.0:
		Hideout.data().trouble = minf(1.0, float(Hideout.data().trouble) + 0.16)
		Game.notice.emit("They saw that door open. They'll stand there for a while, and talk about it")
	b.watch = WATCH


func _guard(at: Vector3) -> Npc:
	var n := Game.world.crowd.spawn_at(Crowd.COP, "cop", at)
	n.keep = true
	n.led = true
	n.state = Npc.S.WAIT
	n.timer = 1e9
	return n


## In front of the door, on the side where there is room to walk. They never go in.
func stand(n: Npc, i: int, dt: float) -> void:
	var to := DOOR + Vector3(-1.1 + (i % 4) * 1.0, 0.02, -1.1 - (i % 2) * 0.5)
	if n.state != Npc.S.WAIT:
		n.led = true
		n.state = Npc.S.WAIT
		n.timer = 1e9
	if n.global_position.distance_to(to) > 0.5:
		n.march(to, dt, 3.6)
	else:
		n._turn_to(DOOR, dt)
		n.human.play("look")


## One of those who came down after the player. True when this decides what they do.
func keeps(n: Npc, i: int, dt: float) -> bool:
	if not inside(Game.player_pos()):
		return false
	if float(book().watch) <= 0.0 or n.global_position.y > LOW + 1.0:
		if n.state in [Npc.S.PURSUE, Npc.S.FIGHT]: # he was right behind them, and now there is a wall
			n.led = true
			n.state = Npc.S.WAIT
			n.timer = 1e9
		n.human.play("look")
		return true
	stand(n, i, dt)
	return true


## The player has gone up into the garage, and they still stand there. True when they stay.
func takes(n: Npc) -> bool:
	if float(book().watch) <= 0.0 or n.global_position.distance_to(DOOR) > 12.0:
		return false
	n.led = true
	n.keep = true
	guards.append(n)
	return true


## A train goes by on the other side of the wall.
func _shakes(dt: float, p: Player, at: Vector3) -> void:
	rumble = maxf(0.0, rumble - dt)
	if not Under.up_and_running() or not inside(at):
		return
	var s := Under.find(DOOR).x
	for t in Under.me.trains:
		var gap := Under.along(t.s, s)
		if gap > -60.0 and gap < 30.0 and t.speed > 3.0 and at.distance_to(DOOR) < 55.0:
			if rumble <= 0.0:
				rumble = 0.25
				p.cam.shake(0.10 * clampf(1.0 - at.distance_to(DOOR) / 55.0, 0.1, 1.0) * clampf(t.speed / Train.TOP, 0.2, 1.0))
			return


# ---------------------------------------------------------------- for those who walk by themselves

## The points from the floor of the new part down to a place in the passage, or out of the door.
static func way_to(at: Vector3) -> Array:
	var out: Array = []
	var best := 1
	var least := 1e9
	for i in range(1, WAY.size() - 1):
		var c := Geometry3D.get_closest_point_to_segment(at, WAY[i], WAY[i + 1])
		if c.distance_to(at) < least:
			least = c.distance_to(at)
			best = i
	for i in best + 1:
		out.append(WAY[i])
	out.append(at)
	return out


## Whether the way through the passage is the short one from here to the garage.
static func shorter(at: Vector3) -> bool:
	return built() and not book().lock and (inside(at) or at.y < -8.0 and at.distance_to(DOOR) < 95.0)
