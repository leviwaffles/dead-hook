class_name Under extends Node3D
## Everything below the street: five stations on one loop, the tunnels between them and the trains. Free Roam only. The street knows nothing
## of it but five stairs; the rest is put up when somebody comes near one of those, and while the player is down here the city above rests.
const LOOP := 1683.327                     # once round, along the track
const X := 158.0                           # the straight parts, and the corners at their ends
const Z0 := 80.0
const Z1 := 480.0
const R := 40.0
const TRAINS := 3
const DEEP := -6.0                         # with the feet below this nothing of the street can be seen
const STATIONS := [
	{"name": "MERCER ST", "s": 200.0, "tint": Color(0.13, 0.34, 0.28)},
	{"name": "ORCHARD AV", "s": 476.0, "tint": Color(0.40, 0.13, 0.08)},
	{"name": "RIVER ROAD", "s": 712.0, "tint": Color(0.12, 0.20, 0.42)},
	{"name": "THE DOCKS", "s": 1012.0, "tint": Color(0.42, 0.30, 0.07)},
	{"name": "COLUMBIA AV", "s": 1400.0, "tint": Color(0.26, 0.14, 0.34)},
	{"name": "CLAY ST", "s": 1545.0, "tint": Color(0.20, 0.22, 0.20), "dead": true},
]
## Ways out of the tunnel wall: ladders to a grate in the street, and rooms the track men used.
const WAYS := [
	{"kind": "ladder", "s": 152.0, "deep": 10.04, "end": Vector2(9.6, 2.6), "x": 4.0, "name": "the alley by the yard"},
	{"kind": "ladder", "s": 590.0, "deep": 4.74, "end": Vector2(1.8, 2.2), "x": 0.0, "name": "Orchard Avenue"},
	{"kind": "ladder", "s": 1470.0, "deep": 4.74, "end": Vector2(1.8, 2.2), "x": 0.0, "name": "Columbia Avenue"},
	{"kind": "store", "s": 545.0, "deep": 2.2, "end": Vector2(5.0, 4.2)},
	{"kind": "store", "s": 870.0, "deep": 2.2, "end": Vector2(5.0, 4.2)},
	{"kind": "store", "s": 1280.0, "deep": 2.2, "end": Vector2(5.0, 4.2)},
]
static var me: Under
static var stops: Array[Dictionary] = []   # the stations where trains stop, each with the way to the next
static var clock := 0.0
var trains: Array[Train] = []
var roots := {}                            # station number -> what is built of it
var jobs: Array[Callable] = []
var pieces: Array[Dictionary] = []         # the tunnel, ten metres at a time
var mouths: Array[Node3D] = []
var grates: Array[Dictionary] = []         # where a ladder comes up: {way, top, foot, yaw}
var opened := {}                           # pavements with a hole in them: node -> what to put back
var plates: Array[CollisionShape3D] = []   # the ground round the nearest stair
var plate_at := -2
var plate_dug := false
var climb := {}                            # on a ladder or over a turnstile: {from, to, t, long, up}
var gates := {}                            # turnstiles that are open: [station, no] -> seconds
var deep := false                          # the city above is at rest
var slept: Array = []                      # who and what lies still up there
var look := 0.0
var where := Vector2.ZERO                  # the player on the track: how far along, how far to the side
var life: UnderLife
var law: UnderLaw
var wind: AudioStreamPlayer
var old: Array = []                        # the barred stair of the story
var idle := 0.0


# ---------------------------------------------------------------- the line

## A place on the loop: x the way the trains go, z to the side of the platforms, at street level.
static func at(s: float) -> Transform3D:
	s = fposmod(s, LOOP)
	var p: Vector3
	var d: Vector3
	if s < 316.0:
		p = Vector3(-X + s, 0, Z0 - R)
		d = Vector3(1, 0, 0)
	elif s < 378.832:
		var a := (s - 316.0) / R
		p = Vector3(X + R * sin(a), 0, Z0 - R * cos(a))
		d = Vector3(cos(a), 0, sin(a))
	elif s < 778.832:
		p = Vector3(X + R, 0, Z0 + s - 378.832)
		d = Vector3(0, 0, 1)
	elif s < 841.664:
		var a := (s - 778.832) / R
		p = Vector3(X + R * cos(a), 0, Z1 + R * sin(a))
		d = Vector3(-sin(a), 0, cos(a))
	elif s < 1157.664:
		p = Vector3(X - (s - 841.664), 0, Z1 + R)
		d = Vector3(-1, 0, 0)
	elif s < 1220.496:
		var a := (s - 1157.664) / R
		p = Vector3(-X - R * sin(a), 0, Z1 + R * cos(a))
		d = Vector3(-cos(a), 0, -sin(a))
	elif s < 1620.496:
		p = Vector3(-X - R, 0, Z1 - (s - 1220.496))
		d = Vector3(0, 0, -1)
	else:
		var a := (s - 1620.496) / R
		p = Vector3(-X - R * cos(a), 0, Z0 - R * sin(a))
		d = Vector3(sin(a), 0, -cos(a))
	return Transform3D(Basis(d, Vector3.UP, d.cross(Vector3.UP)), p)


## The other way round: how far along the loop a point is, and how far to the inside of the rails.
static func find(p: Vector3) -> Vector2:
	var best := Vector2(0, 1e9)
	var x := clampf(p.x, -X, X)
	var z := clampf(p.z, Z0, Z1)
	for q: Vector2 in [Vector2(x + X, p.z - (Z0 - R)), Vector2(841.664 + X - x, Z1 + R - p.z), Vector2(378.832 + z - Z0, X + R - p.x), Vector2(1220.496 + Z1 - z, p.x + X + R)]:
		var off := Vector2(p.x - x, 0).length() if q == Vector2(x + X, p.z - (Z0 - R)) or q == Vector2(841.664 + X - x, Z1 + R - p.z) else absf(p.z - z)
		if off < 0.001 and absf(q.y) < absf(best.y):
			best = q
	if absf(p.x) > X and (p.z < Z0 or p.z > Z1):
		var c := Vector2(X * signf(p.x), Z0 if p.z < Z0 else Z1)
		var v := Vector2(p.x, p.z) - c
		var side := R - v.length()
		var a := 0.0
		if p.x > 0.0 and p.z < Z0:
			a = 316.0 + atan2(v.x, -v.y) * R
		elif p.x > 0.0:
			a = 778.832 + atan2(v.y, v.x) * R
		elif p.z > Z1:
			a = 1157.664 + atan2(-v.x, v.y) * R
		else:
			a = 1620.496 + atan2(-v.y, -v.x) * R
		if absf(side) < absf(best.y):
			best = Vector2(a, side)
	return best


static func round_time() -> float:
	if stops.is_empty():
		for i in STATIONS.size():
			if not STATIONS[i].get("dead", false):
				stops.append({"s": STATIONS[i].s, "no": i, "name": STATIONS[i].name})
		var all := 0.0
		for i in stops.size():
			var gap := fposmod(float(stops[(i + 1) % stops.size()].s) - float(stops[i].s), LOOP)
			stops[i].gap = gap
			stops[i].time = Train.run_time(gap)
			all += float(stops[i].time) + Train.DWELL
		stops[0].all = all
	return stops[0].all


## A place in a station, from its own measures.
static func spot(no: int, l: Vector3) -> Vector3:
	return at(STATIONS[no].s) * l


static func up_and_running() -> bool:
	return is_instance_valid(me)


## Below the pavement, in here.
static func below(p: Vector3) -> bool:
	return p.y < -0.9 and is_instance_valid(me)


## The player is so far down that the street is out of sight and hearing.
static func rests() -> bool:
	return is_instance_valid(me) and me.deep


static func busy() -> bool:
	return is_instance_valid(me) and not me.climb.is_empty()


## Whether a point is in a part of the city that lies under the road.
static func holds(p: Vector3) -> bool:
	if not is_instance_valid(me) or p.y < -12.5 or p.y > 0.4:
		return false
	if Tunnel.inside(p):
		return true
	var q := find(p)
	return q.y > -16.0 and q.y < 14.5


## Which station a point belongs to, or -1.
static func station_of(p: Vector3) -> int:
	var q := find(p)
	if absf(q.y) > 16.0:
		return -1
	for i in STATIONS.size():
		if absf(along(q.x, STATIONS[i].s)) < UnderBuild.HALF:
			return i
	return -1


## From one place on the loop to another, the short way: ahead is above zero.
static func along(s: float, from: float) -> float:
	return fposmod(s - from + LOOP * 0.5, LOOP) - LOOP * 0.5


static func own() -> Dictionary:
	var d: Dictionary = Hideout.data()
	if not d.has("under"):
		d["under"] = {}
	for q: Array in [["tokens", 0], ["jumps", 0], ["rest", 420.0], ["stores", []], ["case", 0.0]]:
		if not d["under"].has(q[0]):
			d["under"][q[0]] = q[1].duplicate() if q[1] is Array else q[1]
	return d["under"]


# ---------------------------------------------------------------- setting up

func _init() -> void:
	me = self
	process_physics_priority = -20


func _ready() -> void:
	round_time()
	if clock == 0.0:
		clock = randf() * round_time()
	_lay_out()
	var city := Game.world.city
	old = city.old_mouth
	for n: Variant in old:
		if is_instance_valid(n):
			if n is CollisionShape3D:
				n.disabled = true
			else:
				n.visible = false
	for i in STATIONS.size():
		var m := Node3D.new()
		add_child(m)
		mouths.append(m)
		m.transform = at(STATIONS[i].s)
		if not STATIONS[i].get("dead", false):
			UnderBuild.mouth(m, STATIONS[i].name)
	_open(city, city, Vector2i.ZERO)
	for k: Vector2i in city.cells:
		laid(k, city.cells[k].node)
	for w: Dictionary in WAYS:
		if w.kind == "ladder":
			_grate(w)
	for i in 8:
		var c := CollisionShape3D.new()
		c.shape = BoxShape3D.new()
		c.disabled = true
		city.floor_body.add_child(c)
		plates.append(c)
	life = UnderLife.new()
	add_child(life)
	law = UnderLaw.new()
	add_child(law)
	wind = AudioStreamPlayer.new()
	wind.stream = Sfx.stream("under_wind", true)
	wind.bus = "Sfx"
	wind.volume_db = -80.0
	add_child(wind)


func _exit_tree() -> void:
	if me == self:
		me = null
	_wake()
	var w := Game.world
	var city: City = w.city if is_instance_valid(w) else null
	for n: Variant in opened.keys():
		_shut(n)
	for n: Variant in old:
		if is_instance_valid(n):
			if n is CollisionShape3D:
				n.disabled = false
			else:
				n.visible = true
	for c in plates:
		if is_instance_valid(c):
			c.queue_free()
	if is_instance_valid(city):
		city.floor_body.get_child(0).disabled = false


## The tunnels in pieces of ten metres, five in the corners, and which of them have a way out in the wall.
func _lay_out() -> void:
	var order := STATIONS.duplicate()
	for i in order.size():
		var a := float(order[i].s) + UnderBuild.HALF
		var b := float(order[(i + 1) % order.size()].s) - UnderBuild.HALF
		if b < a:
			b += LOOP
		var s := a
		while s < b - 0.01:
			var long := 5.0 if _bends(s + 2.5) else 10.0
			if b - s < long * 1.5:
				long = b - s
			pieces.append({"s": fposmod(s + long * 0.5, LOOP), "long": long, "bend": _bends(s) or _bends(s + long), "way": {}, "no": pieces.size(), "node": null})
			s += long
	for w: Dictionary in WAYS:
		var best := {}
		for p in pieces:
			if not p.bend and p.way.is_empty() and (best.is_empty() or absf(along(p.s, w.s)) < absf(along(best.s, w.s))):
				best = p
		best.way = w


static func _bends(s: float) -> bool:
	s = fposmod(s, LOOP)
	return s > 316.0 and s < 378.832 or s > 778.832 and s < 841.664 or s > 1157.664 and s < 1220.496 or s > 1620.496


func _grate(w: Dictionary) -> void:
	var p: Dictionary = pieces.filter(func(q: Dictionary) -> bool: return q.way == w)[0]
	var t := at(p.s)
	var z: float = UnderBuild.OUT - float(w.deep) - (w.end as Vector2).y + 0.3
	var foot := t * Vector3(float(w.x), UnderBuild.B, z + 0.5)
	var top := t * Vector3(float(w.x), 0.0, z + 0.44)
	top.y = City.KERB if not City.by_hand(City.cell_of(top)) or absf(top.x) > 4.0 else 0.02
	var n := Node3D.new()
	add_child(n)
	n.global_position = top + Vector3.UP * 0.004
	n.rotation.y = t.basis.get_euler().y
	UnderBuild.grate(n)
	var face := t.basis * Vector3(0, 0, -1)
	grates.append({"way": w, "top": top, "foot": foot, "yaw": atan2(-face.x, -face.z), "s": p.s})


# ---------------------------------------------------------------- holes in the pavement

static func hole(no: int) -> Rect2:
	var t := at(STATIONS[no].s)
	var a := t * Vector3(UnderBuild.STAIR.position.x, 0, UnderBuild.STAIR.position.y)
	var b := t * Vector3(UnderBuild.STAIR.end.x, 0, UnderBuild.STAIR.end.y)
	return Rect2(minf(a.x, b.x), minf(a.z, b.z), absf(a.x - b.x), absf(a.z - b.z))


## A block of the city has been put in its place: if one of the stairs is in it, the pavement is cut open there.
func laid(k: Vector2i, node: Node3D) -> void:
	for i in range(1, STATIONS.size()):
		if not STATIONS[i].get("dead", false) and City.cell_of(Vector3(hole(i).get_center().x, 0, hole(i).get_center().y)) == k:
			_open(node, node, k, i)


func lifted(node: Node3D) -> void:
	if opened.has(node):
		_shut(node)


static var cuts := {}
func _open(node: Node3D, root: Node, k: Vector2i, no := 0) -> void:
	_shut(node)
	var h := hole(no)
	var inv: Transform3D = (root as Node3D).global_transform.affine_inverse()
	var a: Vector3 = inv * Vector3(h.position.x, 0, h.position.y)
	var b: Vector3 = inv * Vector3(h.end.x, 0, h.end.y)
	var l := Rect2(minf(a.x, b.x), minf(a.z, b.z), absf(a.x - b.x), absf(a.z - b.z))
	var back := {"meshes": [], "shapes": [], "added": []}
	if no > 0: # the hand-made pavement has its hole already
		for m: MeshInstance3D in node.find_children("details", "MeshInstance3D", true, false):
			var key := [k, m.mesh.get_rid()]
			if not cuts.has(key):
				cuts[key] = UnderBuild.cut(m.mesh, l, Mat.ground())
			back.meshes.append([m, m.mesh])
			m.mesh = cuts[key]
	for body: StaticBody3D in node.find_children("*", "StaticBody3D", true, false):
		if body == Game.world.city.floor_body:
			continue
		for c: Node in body.get_children():
			if not c is CollisionShape3D or not c.shape is BoxShape3D or c.disabled or absf(c.rotation.y) > 0.01:
				continue
			var z: Vector3 = c.shape.size
			var r := Rect2(c.position.x - z.x * 0.5, c.position.z - z.z * 0.5, z.x, z.z)
			if absf(c.position.y + z.y * 0.5 - City.KERB) > 0.03 or not r.intersects(l, false):
				continue
			c.disabled = true
			back.shapes.append(c)
			for q: Rect2 in around(r, l):
				var n := CollisionShape3D.new()
				var s := BoxShape3D.new()
				s.size = Vector3(q.size.x, z.y, q.size.y)
				n.shape = s
				n.position = Vector3(q.get_center().x, c.position.y, q.get_center().y)
				body.add_child(n)
				back.added.append(n)
	opened[node] = back


func _shut(node: Variant) -> void:
	if not opened.has(node):
		return
	var back: Dictionary = opened[node]
	opened.erase(node)
	for q: Array in back.meshes:
		if is_instance_valid(q[0]):
			q[0].mesh = q[1]
	for c: Variant in back.shapes:
		if is_instance_valid(c):
			c.disabled = false
	for c: Variant in back.added:
		if is_instance_valid(c):
			c.queue_free()


## What is left of a rectangle round a hole in it.
static func around(r: Rect2, h: Rect2) -> Array[Rect2]:
	var out: Array[Rect2] = []
	var a := h.intersection(r)
	for q: Rect2 in [Rect2(r.position.x, r.position.y, r.size.x, a.position.y - r.position.y), Rect2(r.position.x, a.end.y, r.size.x, r.end.y - a.end.y), Rect2(r.position.x, a.position.y, a.position.x - r.position.x, a.size.y), Rect2(a.end.x, a.position.y, r.end.x - a.end.x, a.size.y)]:
		if q.size.x > 0.001 and q.size.y > 0.001:
			out.append(q)
	return out


## The ground under all streets is one slab. Near a stair it is four, with the stair between them.
func _plate(p: Vector3) -> void:
	var body := Game.world.city.floor_body
	var best := -1
	for i in STATIONS.size():
		if STATIONS[i].get("dead", false):
			continue
		var c := hole(i).get_center()
		var gap := Vector2(p.x - c.x, p.z - c.y).length()
		if gap < 75.0:
			best = i
	var whole: CollisionShape3D = body.get_child(0)
	var dug := Tunnel.built()
	if best < 0 and not dug and plate_at != -1 or (best >= 0 or dug) and (plate_at != best or plate_dug != dug or plates[0].get_meta("at", Vector3.INF) != body.position):
		plate_at = best
		plate_dug = dug
		whole.disabled = best >= 0 or dug
		var at_ := body.global_position
		if best < 0 and not dug:
			for c in plates:
				c.disabled = true
			return
		var r := Rect2(at_.x - 450.0, at_.z - 450.0, 900.0, 900.0)
		var parts: Array[Rect2] = [r]
		if best >= 0:
			parts = around(r, hole(best))
		if dug:
			for q: Rect2 in parts.duplicate():
				if q.intersects(Tunnel.HOLE):
					parts.erase(q)
					parts.append_array(around(q, Tunnel.HOLE))
		for i in plates.size():
			var c := plates[i]
			c.disabled = i >= parts.size() # at the edge of it one side is missing
			if c.disabled:
				continue
			(c.shape as BoxShape3D).size = Vector3(parts[i].size.x, 1.0, parts[i].size.y)
			c.position = Vector3(parts[i].get_center().x - at_.x, -0.5, parts[i].get_center().y - at_.z)
		plates[0].set_meta("at", body.position)


# ---------------------------------------------------------------- putting it up and taking it down

func _stream(p: Vector3) -> void:
	where = find(p)
	_plate(p)
	var down := below(p)
	var near := absf(where.y) < 20.0
	for i in STATIONS.size():
		var dead: bool = STATIONS[i].get("dead", false)
		var gap := absf(along(where.x, STATIONS[i].s)) if near else 1e9
		var stair := 1e9 if dead else Vector2(p.x, p.z).distance_to(hole(i).get_center())
		var want := stair < 34.0 or down and gap < 190.0
		if want and not roots.has(i):
			var root := Node3D.new()
			add_child(root)
			root.transform = at(STATIONS[i].s)
			roots[i] = root
			for j in UnderBuild.station(root, STATIONS[i]):
				jobs.append(j)
			jobs.append(life.settle.bind(i))
		elif not want and roots.has(i) and stair > 60.0 and (not down or gap > 260.0) and jobs.is_empty():
			life.leave(i)
			roots[i].queue_free()
			roots.erase(i)
		if roots.has(i):
			roots[i].visible = down or stair < 14.0
	if trains.is_empty() and (down or range(STATIONS.size()).any(func(i: int) -> bool: return roots.has(i))):
		for i in TRAINS:
			var t := Train.new()
			t.no = i
			add_child(t)
			trains.append(t)
		for i in 4:
			jobs.append(UnderBuild.car_mesh.bind(i, false))
			for l in 2:
				jobs.append(UnderBuild.leaf_mesh.bind(i, l, false))
		for t in trains:
			jobs.append(t.build)
		jobs.append(UnderBuild.piece_mesh.bind(false))
		jobs.append(UnderBuild.piece_mesh.bind(true))
	var put := 0
	for q in pieces:
		var gap := absf(along(q.s, where.x)) if down and near else 1e9
		if gap < 130.0 and q.node == null and put < 3:
			put += 1
			_piece(q)
		elif gap > 175.0 and q.node != null:
			_rest_bikes(q.s, q.long)
			q.node.queue_free()
			q.node = null


func _piece(q: Dictionary) -> void:
	var n := UnderBuild.piece(float(q.long) * (1.08 if q.bend else 1.0), not q.way.is_empty(), int(q.no) % 3 == 0, int(q.no) == Tunnel.PIECE and Tunnel.built())
	n.transform = at(q.s)
	add_child(n)
	q.node = n
	if q.way.is_empty():
		return
	var w: Dictionary = q.way
	var way := UnderBuild.passage(w.deep, w.end, w.kind == "ladder")
	n.add_child(way)
	if w.kind == "ladder":
		UnderBuild.ladder(way, Vector3(float(w.x), UnderBuild.B, UnderBuild.OUT - float(w.deep) - (w.end as Vector2).y + 0.3))
	else:
		UnderBuild.store(way, WAYS.find(w), w.end, w.deep)


## One piece of the tunnel has got a door, or lost it.
func redo(no: int) -> void:
	for q in pieces:
		if int(q.no) == no and q.node != null:
			q.node.queue_free()
			q.node = null
			_piece(q)


## A motorcycle left in a tunnel stays where it is when the floor under it goes.
func _rest_bikes(s: float, long: float) -> void:
	for v: Variant in Game.world.traffic.cars:
		if is_instance_valid(v) and v is Bike and v.global_position.y < -2.0 and absf(along(find(v.global_position).x, s)) < long:
			v.freeze_mode = RigidBody3D.FREEZE_MODE_STATIC
			v.freeze = true


# ---------------------------------------------------------------- the city above

## Down where nothing of the street can be seen or heard, it stops. On the way up it goes on, with people in it again.
func _rest() -> void:
	deep = true
	var w := Game.world
	w.city.visible = false
	for v: Variant in w.traffic.cars:
		if is_instance_valid(v) and not v.is_player and v.global_position.y > -4.0 and not v.hitched:
			slept.append([v, v.linear_velocity, v.angular_velocity, v.visible])
			v.visible = false
			v.process_mode = Node.PROCESS_MODE_DISABLED
	for n: Variant in w.crowd.npcs:
		if is_instance_valid(n) and n.global_position.y > -4.0 and not n.keep and not n.held and not n.guest and not n.tied and n.state in [Npc.S.WALK, Npc.S.WAIT, Npc.S.FLEE, Npc.S.REPORT] and n.role in ["ped", "thug"]:
			slept.append([n, Vector3.ZERO, Vector3.ZERO, n.visible])
			n.visible = false
			n.process_mode = Node.PROCESS_MODE_DISABLED


func _wake() -> void:
	if not deep:
		return
	deep = false
	var w := Game.world
	if not is_instance_valid(w) or not is_instance_valid(w.city):
		return
	w.city.visible = true
	for q: Array in slept:
		if is_instance_valid(q[0]):
			q[0].process_mode = Node.PROCESS_MODE_INHERIT
			q[0].visible = q[3]
			if q[0] is RigidBody3D and not q[0].freeze:
				q[0].linear_velocity = q[1]
				q[0].angular_velocity = q[2]
	slept.clear()
	if is_instance_valid(w.crowd) and is_instance_valid(w.player):
		w.crowd.pp = w.player.where()
		var some := w.crowd.npcs.filter(func(n: Variant) -> bool: return is_instance_valid(n) and n.role == "ped" and n.global_position.y > -1.0 and n.global_position.distance_to(w.crowd.pp) < 90.0).size()
		for i in maxi(0, w.crowd.target_count() - some):
			w.crowd._spawn_ped(14.0)


## How much of the sky is shut out for the eye: 0 in the street, 1 in the hall.
static func dark(eye: Vector3) -> float:
	return clampf((0.6 - eye.y) / 3.2, 0.0, 1.0) if is_instance_valid(me) and eye.y < 0.6 else 0.0


# ---------------------------------------------------------------- every tick

func _physics_process(dt: float) -> void:
	if not Game.playing():
		return
	clock = clock + dt if Net.me == null else fposmod(Net.common() * 0.001, round_time() * 1000.0)
	var p := Game.world.player
	var pos := p.where()
	look -= dt
	if look <= 0.0:
		look = 0.2
		_stream(pos)
		_collect()
	if not jobs.is_empty() and (below(pos) or Engine.get_physics_frames() % 2 == 0):
		(jobs.pop_front() as Callable).call()
	if (pos.y < DEEP) != deep:
		if deep:
			_wake()
		else:
			_rest()
	for k: Array in gates.keys():
		gates[k] = float(gates[k]) - dt
		if gates[k] <= 0.0:
			gates.erase(k)
			_arm(k[0], k[1], true)
	_trains(dt, pos)
	life.tick(dt)
	law.tick(dt)


func _process(dt: float) -> void:
	var eye := get_viewport().get_camera_3d()
	if eye == null:
		return
	var down := below(Game.player_pos())
	var gust := 0.0
	if down:
		var t := Time.get_ticks_msec() * 0.001
		for l: OmniLight3D in get_tree().get_nodes_in_group("underflicker"):
			var s := float(l.get_instance_id() % 97)
			var n := sin(t * 23.0 + s) * sin(t * 7.3 + s * 2.0) * sin(t * 1.9 + s)
			l.light_energy = 0.5 if n > 0.22 else 1.9
		for l: OmniLight3D in get_tree().get_nodes_in_group("underfire"):
			l.light_energy = 4.6 + 1.1 * sin(t * 11.0 + l.position.x) * sin(t * 6.1) + 0.5 * sin(t * 23.0)
		for tr in trains: # it pushes the air along in front of it
			var gap := fposmod(where.x - tr.s, LOOP)
			if gap < 170.0 and tr.speed > 2.0:
				gust = maxf(gust, (1.0 - gap / 170.0) * tr.speed / Train.TOP)
	blow = move_toward(blow, gust, dt * 0.7)
	wind.volume_db = lerpf(-60.0, -7.0, sqrt(blow)) if down else -80.0
var blow := 0.0


## The yellow car goes on a train nobody is looking at, and comes off again the same way.
func _collect() -> void:
	var c := Game.world.mission.crimes.active if Game.world.mission and Game.world.mission.crimes else null
	var due: bool = float(own().rest) <= 0.0
	if Net.me and trains.any(func(t: Train) -> bool: return not t.cars.is_empty() and t.money and not Below.rules(t)):
		return
	for t in trains:
		if t.cars.is_empty() or t.live or not Below.rules(t) or c is CrimeMoney and (c as CrimeMoney).tr == t:
			continue
		if t.money and not due or t.loose >= 0.0 or t.money and t.hatched:
			t.set_money(false)
	if due and not trains.is_empty() and not trains.any(func(t: Train) -> bool: return t.money):
		var free := trains.filter(func(t: Train) -> bool: return Below.rules(t) and not t.live and not t.cars.is_empty())
		if not free.is_empty():
			free.pick_random().set_money(true)


func _trains(dt: float, pos: Vector3) -> void:
	var down := below(pos)
	for t in trains:
		if t.cars.is_empty():
			continue
		if not down:
			t.rate = 1.0
			t.late = move_toward(t.late, 0.0, dt)
			t.at_time(clock)
			if t.live:
				t.set_live(false)
			continue
		if Below.rules(t):
			_watch(t, dt)
		t.late += dt * (1.0 - t.rate)
		var was := t.s
		t.at_time(clock)
		var on := absf(along(t.s, where.x)) < 260.0 or t.loose >= 0.0 and absf(along(t.loose, where.x)) < 260.0
		if on != t.live:
			t.set_live(on)
		if not on:
			continue
		if absf(along(t.s, was)) > 30.0:
			t.move(dt)
			continue
		var before: Array[Transform3D] = []
		for c in t.cars:
			before.append(c.global_transform)
		var aboard := _aboard(t)
		t.move(dt)
		for q: Array in aboard:
			var by: Transform3D = t.cars[q[1]].global_transform * before[q[1]].affine_inverse()
			_carry(q[0], by)
		_knock(t)


## Everybody who stands in a car goes where it goes.
func _aboard(t: Train) -> Array:
	var out := []
	var p := Game.world.player
	if climb.is_empty():
		var i := t.holds(p.where())
		if i >= 0:
			out.append([p.car if p.car else p, i])
	for n: Variant in Game.world.crowd.npcs:
		if is_instance_valid(n) and n.global_position.y < -4.0 and not n.held and not n.ghost:
			var i := t.holds(n.lying_at() if n.state == Npc.S.DOWN and not n.human.rag.is_empty() else n.global_position)
			if i >= 0:
				out.append([n, i])
	if is_instance_valid(Mutt.me) and Mutt.me.global_position.y < -4.0:
		var i := t.holds(Mutt.me.global_position)
		if i >= 0:
			out.append([Mutt.me, i])
	for v: Variant in Game.world.traffic.cars:
		if is_instance_valid(v) and v is Bike and v != p.car and not v.ghost and v.global_position.y < -4.0:
			var i := t.holds(v.global_position)
			if i >= 0:
				out.append([v, i])
	return out


func _carry(n: Node3D, by: Transform3D) -> void:
	n.global_transform = by * n.global_transform
	var turn := by.basis.get_euler().y
	if n is Player:
		n.cam.yaw = wrapf(n.cam.yaw + turn, -PI, PI)
	elif n is Npc:
		n.facing += turn
		n.goal = by * n.goal
		if n.state == Npc.S.DOWN:
			for b: Variant in n.human.rag:
				if b is RigidBody3D:
					b.global_transform = by * b.global_transform
	elif n is RigidBody3D and n == Game.world.player.car:
		Game.world.player.cam.yaw = wrapf(Game.world.player.cam.yaw + turn, -PI, PI)


## Whoever could be standing on the rails.
func _bodies() -> Array:
	var out: Array = [Game.world.player.car if Game.world.player.car else Game.world.player]
	for n: Variant in Game.world.crowd.npcs:
		if is_instance_valid(n) and n.global_position.y < -8.0 and not n.held and not n.ghost:
			out.append(n)
	if is_instance_valid(Mutt.me) and Mutt.me.global_position.y < -8.0:
		out.append(Mutt.me)
	return out


static func on_track(p: Vector3) -> bool:
	return p.y < UnderBuild.B + 0.75 and p.y > UnderBuild.B - 1.0 and absf(find(p).y) < 1.72


## The driver looks ahead. He brakes for whoever is on the rails and leans on the horn, and he never drives into the train in front.
func _watch(t: Train, dt: float) -> void:
	var clear := 1e9
	t.held_by = null
	var nose := t.s + Train.LONG * 0.5
	for n: Node3D in _bodies():
		if on_track(n.global_position):
			var gap := along(find(n.global_position).x, nose)
			if gap > -4.0 and gap < 75.0 and gap < clear:
				clear = gap
				t.held_by = n
	for n: Nick in Net.me.nicks.values() if Net.me else []:
		if on_track(n.where()):
			var gap := along(find(n.where()).x, nose)
			if gap > -4.0 and gap < 75.0 and gap < clear:
				clear = gap
				t.held_by = n
	for o in trains:
		if o != t:
			var gap := fposmod(o.s - t.s, LOOP) - Train.LONG
			if gap < 60.0 and gap < clear:
				clear = gap
				t.held_by = null
		if o.loose >= 0.0 and o != t: # a car left standing in the tunnel
			var gap := along(o.loose, nose) - 9.0
			if gap > -4.0 and gap < 75.0 and gap < clear:
				clear = gap
				t.held_by = null
	var want := 1.0 if t.late < 0.5 or t.stop >= 0 else 1.12
	if clear < 75.0:
		var can := sqrt(maxf(0.0, 2.0 * 2.2 * (clear - 3.0))) # the speed it can still stop from
		var full := maxf(0.1, t.speed / maxf(0.05, t.rate))
		if t.stop < 0:
			want = clampf(can / full, 0.0, 1.0)
		elif t.into > Train.DWELL - 0.2:
			want = 0.0
		if t.held_by != null and (t.speed > 1.0 or t.rate < 0.2):
			t.horn()
	t.rate = move_toward(t.rate, want, dt * (0.24 if want < t.rate else 0.12))


## Hit all the same: out of the way and sore, never under it.
func _knock(t: Train) -> void:
	if t.speed < 0.6:
		return
	var x := t.cars[0].global_transform
	for n: Node3D in _bodies():
		var l := x.affine_inverse() * n.global_position
		if l.x < 7.4 or l.x > 9.0 + t.speed * 0.05 or absf(l.z) > 1.75 or l.y > 0.2 or l.y < -2.4:
			continue
		var hard := t.speed
		t.rate = minf(t.rate, 0.5)
		var aside := x.basis.z * (2.35 - l.z)
		var to := n.global_position + aside + x.basis.x * 0.8
		if n is Player:
			n.place(Vector3(to.x, UnderBuild.B + 0.02, to.z), n.cam.yaw)
			Sfx.at(Sfx.rand("punch", 10), n.global_position, 4.0, 0.6)
			n.cam.shake(1.0)
			n.cam.kick(Vector3(0.2, 0.25, 0.3))
			n.haul.drop()
			n.hurt(minf(clampf(hard * 2.4, 4.0, 26.0), maxf(0.0, n.hp - 6.0)))
			Game.notice.emit("The train knocks you against the wall")
		elif n is Bike:
			n.linear_velocity = x.basis.z * 3.0 + x.basis.x * hard * 0.5
			if n == Game.world.player.car:
				Game.world.player.hurt(minf(12.0, maxf(0.0, Game.world.player.hp - 6.0)))
		else:
			n.global_position = Vector3(to.x, UnderBuild.B + 0.02, to.z)
			if n is Npc and n.state != Npc.S.DOWN and not Sidekick.is_him(n):
				n.stagger(1.5)


# ---------------------------------------------------------------- the player

## Over a turnstile or up a ladder: the way is known, only the time runs.
func step(p: Player, dt: float) -> void:
	var c := climb
	c.t = float(c.t) + dt
	var k := clampf(float(c.t) / float(c.long), 0.0, 1.0)
	p.velocity = Vector3.ZERO
	p.fall = 0.0
	p.grounded = true
	if c.kind == "over":
		var q: Vector3 = (c.from as Vector3).lerp(c.to, smoothstep(0.1, 0.95, k))
		q.y += sin(k * PI) * 0.62
		p.global_position = q
	else:
		var a: Vector3 = c.from
		var b: Vector3 = c.to
		var up := smoothstep(0.0, 1.0, k)
		p.global_position = Vector3(lerpf(a.x, b.x, up), lerpf(a.y, b.y, k), lerpf(a.z, b.z, up))
		p.cam.yaw = lerp_angle(p.cam.yaw, float(c.yaw), 1.0 - exp(-dt * 4.0))
		var rung := int(absf(b.y - a.y) * k / 0.6)
		if rung != int(c.get("rung", -1)):
			c.rung = rung
			Sfx.at("clank", p.global_position, -20.0, randf_range(1.1, 1.4), 4.0)
			p.cam.step(1.4)
	if k >= 1.0:
		var end: Vector3 = c.to
		var turn: float = c.get("out", p.cam.yaw)
		climb = {}
		p.place(end, turn)
		if c.kind == "ladder":
			Sfx.at("clank", end, -8.0, 0.7, 6.0)
			_follow_up(p)
			var known: Array = own().get("ladders", [])
			for i in grates.size():
				if not known.has(i) and (end.distance_to(grates[i].top) < 1.0 or end.distance_to(grates[i].foot) < 1.0):
					known.append(i)
			own()["ladders"] = known


## Whoever came along is there too: nobody is left standing at the foot of a ladder.
func _follow_up(p: Player) -> void:
	var by := p.global_position - p.forward() * 0.2
	if Sidekick.along() and is_instance_valid(Helper.me.man):
		Helper.me.side.trail.clear()
		Helper.me.side._put(Helper.me.man, by + p.cam.global_basis.x * Vector3(1, 0, 1) * 0.9)
	if is_instance_valid(Mutt.me) and Mutt.me.out:
		Mutt.me.trail.clear()
		Mutt.me.put(by - p.cam.global_basis.x * Vector3(1, 0, 1) * 0.9, p.rotation.y)


func _arm(no: int, i: int, on: bool) -> void:
	if not roots.has(no):
		return
	if i == 9:
		var g := roots[no].get_node_or_null("gate") as Node3D
		if g:
			for c: Node in g.find_children("*", "CollisionShape3D", true, false):
				c.disabled = not on
			var tw := g.create_tween()
			tw.tween_property(g, "rotation:y", 0.0 if on else 1.45, 0.35)
		return
	for c: Node in roots[no].find_children("arm%d" % i, "CollisionShape3D", true, false):
		c.disabled = not on


func let(no: int, i: int, long := 3.0) -> void:
	if not gates.has([no, i]):
		_arm(no, i, false)
		Sfx.at("under_click" if i != 9 else "clank", spot(no, Vector3(UnderBuild.FARE, UnderBuild.H + 1.0, UnderBuild.GATES[i] if i != 9 else UnderBuild.SIDE)), -6.0, 1.0 if i != 9 else 0.8, 5.0)
	gates[[no, i]] = maxf(long, float(gates.get([no, i], 0.0)))


## What there is to do down here, for somebody on foot. True when it has the key.
func run(p: Player, dt: float) -> bool:
	if not p.can_act():
		return false
	var pos := p.global_position
	if pos.y > -1.0:
		return _down_a_grate(p)
	if life.run(p, dt):
		return true
	for g in grates:
		if pos.distance_to(g.foot) < 1.25:
			p.prompt = "Climb up to %s" % g.way.name
			if Input.is_action_just_pressed("interact"):
				_wake()
				p.velocity = Vector3.ZERO
				climb = {"kind": "ladder", "from": pos, "to": g.top + Vector3.UP * 0.02, "t": 0.0, "long": 6.5, "yaw": g.yaw, "out": g.yaw + PI}
			return true
	var no := station_of(pos)
	if no < 0 or pos.y < UnderBuild.H - 0.6:
		return false
	return _fare(p, no, (at(STATIONS[no].s).affine_inverse() * pos))


func _down_a_grate(p: Player) -> bool:
	if p.haul.thing:
		return false
	for g in grates:
		if p.global_position.distance_to(g.top) < 1.1:
			p.prompt = "Climb down into the tunnel"
			if Input.is_action_just_pressed("interact"):
				where = Vector2(g.s, 0)
				for q in pieces:
					if absf(along(q.s, g.s)) < 32.0 and q.node == null:
						_piece(q)
				climb = {"kind": "ladder", "from": g.top, "to": g.foot + Vector3.UP * 0.02, "t": 0.0, "long": 6.0, "yaw": g.yaw}
				Sfx.at("clank", g.top, -4.0, 0.7, 6.0)
			return true
	return false


func _fare(p: Player, no: int, l: Vector3) -> bool:
	var d := own()
	var x := l.x - UnderBuild.FARE
	if x > 0.0 and x < 1.5: # from inside they turn by themselves
		for i in UnderBuild.GATES.size():
			if absf(l.z - UnderBuild.GATES[i]) < 0.42:
				let(no, i, 1.2)
		if absf(l.z - UnderBuild.SIDE) < 0.6:
			let(no, 9, 2.0)
		return false
	if x < -2.6 or x >= 0.0:
		return false
	if x > -1.9:
		for i in UnderBuild.GATES.size():
			if absf(l.z - UnderBuild.GATES[i]) > 0.44 or gates.has([no, i]):
				continue
			if Badge.uniform():
				p.prompt = "Walk through. Nobody stops a uniform"
				if Input.is_action_just_pressed("interact"):
					let(no, i)
					life.clerk_says(no, "uniform")
				return true
			if p.haul.who:
				p.prompt = "Not with somebody on your shoulder. There is a gate beside it"
				p.prompt_action = ""
				return true
			var hop := Input.is_action_just_pressed("handbrake")
			if int(d.tokens) > 0:
				p.prompt = "Put a token in  (%d left)" % int(d.tokens)
				if Input.is_action_just_pressed("interact") and not hop:
					d.tokens = int(d.tokens) - 1
					let(no, i)
					Save.keep()
					return true
			else:
				p.prompt = "Climb over the turnstile"
				hop = hop or Input.is_action_just_pressed("interact")
			if hop:
				var t := at(STATIONS[no].s)
				climb = {"kind": "over", "from": p.global_position, "to": t * Vector3(UnderBuild.FARE + 1.0, UnderBuild.H, UnderBuild.GATES[i]), "t": 0.0, "long": 0.85}
				Sfx.voice("effort", Player.VOICE, p.global_position + Vector3.UP * 1.4, -12.0)
				jumped(no)
			return true
		if absf(l.z - UnderBuild.SIDE) < 0.62 and not gates.has([no, 9]):
			p.prompt = "Push the service gate open"
			if Input.is_action_just_pressed("interact"):
				let(no, 9, 3.5)
				if not Badge.uniform():
					jumped(no)
			return true
	if l.z > 10.9 and absf(l.x - (UnderBuild.BOOTH.x - 1.9)) < 1.3 or l.z > 11.9 and l.z < 12.0 and x > -1.6:
		p.prompt = "Buy a token for $1  (%d in the pocket)" % int(d.tokens)
		if Input.is_action_just_pressed("interact"):
			if Save.cash < 1:
				Game.notice.emit("Not even a dollar")
				return true
			Save.earn(-1)
			d.tokens = int(d.tokens) + 1
			Sfx.at("under_click", p.global_position + Vector3.UP, -6.0, 1.5, 4.0)
			Save.keep()
		return true
	return false


## In without paying. The one in the booth sees most of it.
func jumped(no: int) -> void:
	var d := own()
	d.jumps = int(d.jumps) + 1
	life.clerk_says(no, "third" if int(d.jumps) % 3 == 0 else "jump")
	if int(d.jumps) % 3 == 0 and Game.wanted == 0:
		law.call_in()


## On a motorcycle the gate beside the booth gives way.
func ride(b: Bike) -> void:
	var pos := b.global_position
	if pos.y > UnderBuild.H + 1.5 or pos.y < UnderBuild.H - 0.6:
		return
	var no := station_of(pos)
	if no < 0:
		return
	var l := at(STATIONS[no].s).affine_inverse() * pos
	if absf(l.z - UnderBuild.SIDE) < 0.9 and absf(l.x - UnderBuild.FARE) < 2.2:
		if not gates.has([no, 9]) and l.x < UnderBuild.FARE and not Badge.uniform():
			jumped(no)
		let(no, 9, 2.0)


# ---------------------------------------------------------------- for the map and the signs

## Seconds until the next train opens its doors at a stop.
static func wait_at(stop: int) -> float:
	var best := 1e9
	if is_instance_valid(me):
		for t in me.trains:
			if t.live or not t.cars.is_empty():
				best = minf(best, t.due(stop, clock))
	if best > 1e8: # nobody has been down yet, but the timetable is what it is
		var t := Train.new()
		for i in TRAINS:
			t.no = i
			best = minf(best, t.due(stop, clock))
		t.free()
	return best


## Whether a station is standing, with somebody in the booth.
func clerks_at(no: int) -> bool:
	return roots.has(no) and life.clerks.has(no)


## The train the player is in, or null.
func riding() -> Train:
	for t in trains:
		if t.live and t.holds(Game.player_pos()) >= 0:
			return t
	return null
