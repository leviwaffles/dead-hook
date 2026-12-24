class_name Waterfront extends Place
## The south edge of the city: a quay along its whole length, black water beyond it, and in the middle the docks, with a wall and a gate,
## rows of containers, rails, a customs shed and floodlights. The ship, the crane and everything that moves belong to Docks.
const KERB_Z := City.EZ + 6.0              # the pavement of the outermost street begins here
const WALL := KERB_Z + 5.0                 # the wall between the street and the yard
const QUAY := WALL + 69.0                  # the edge of the water in the docks: 600
const BANK := WALL + 9.0                   # and everywhere else
const LEVEL := -1.6                        # the water
const WEST := -118.0
const EAST := 118.0
const GATE := City.CX                      # the avenue that goes in
const GAP := 5.0                           # half as wide as the gate
const HOLE := -97.0                        # in the fence at the west end
const OVER := 14.0                         # where crates are stacked against the wall
const ROWS := [-70.0, -30.0, 10.0]         # the pads for rented containers: row A, B and C
const DROP := Vector3(GATE, 0, WALL + 26.0)      # where goods for the ship are put down
const PAD_Z := WALL + 35.0
const RAIL_N := WALL + 21.0                # the crane runs on these
const RAIL_S := WALL + 66.0
const SHED := Rect2(82, WALL + 24, 28, 18) # customs, and the office
const DESK := Vector3(90.0, 0.15, WALL + 22.4)
const LADDERS := [-104.0, -52.0, 4.0, 60.0, 108.0]
const PAINTS := [Color(0.34, 0.075, 0.045), Color(0.055, 0.13, 0.23), Color(0.085, 0.20, 0.13), Color(0.40, 0.23, 0.05), Color(0.27, 0.27, 0.26), Color(0.20, 0.06, 0.09)]
static var paint: Array[Material] = []
var water: MeshInstance3D
var ways: Array[Dictionary] = []           # over the wall: see Rooftops
var masts: Array[Vector3] = []


static func in_yard(p: Vector3, slack := 0.0) -> bool:
	return p.x > WEST - slack and p.x < EAST + slack and p.z > WALL - slack and p.z < QUAY + slack


static func shore(x: float) -> float:
	return QUAY if x > WEST and x < EAST else BANK


static func coat(i: int) -> Material:
	if paint.is_empty():
		for c: Color in PAINTS:
			paint.append(Mat.surf("shutter", 0.55, c * 1.7, {"desat": 0.9, "rough_mul": 0.75, "grime": 0.5}))
	return paint[posmod(i, paint.size())]


## A steel container, standing on its place. Along x unless turned.
static func container(k: Kit, at: Vector3, size: Vector3, i: int) -> void:
	var m := coat(i)
	var dark := Mat.surf("paintedMetal", 1.0, Color(0.16, 0.16, 0.17), {"desat": 0.8})
	var h := size * 0.5
	k.box(m, at + Vector3(-h.x + 0.06, 0.12, -h.z + 0.05), Vector3(size.x - 0.12, size.y - 0.22, size.z - 0.10))
	for x: float in [-h.x, h.x - 0.14]: # the frame stands proud of the sheet
		for z: float in [-h.z, h.z - 0.14]:
			k.box(m, at + Vector3(x, 0, z), Vector3(0.14, size.y, 0.14))
	for z: float in [-h.z, h.z - 0.10]:
		k.box(m, at + Vector3(-h.x, size.y - 0.14, z), Vector3(size.x, 0.14, 0.10))
		k.box(dark, at + Vector3(-h.x, 0.0, z), Vector3(size.x, 0.16, 0.10))
	for s: float in [-0.75, -0.25, 0.25, 0.75]: # the bars on the doors
		k.tube(dark, PackedVector3Array([at + Vector3(h.x + 0.02, 0.2, s * h.z), at + Vector3(h.x + 0.02, size.y - 0.2, s * h.z)]), 0.025, 6)


func build() -> void:
	open_site(77)
	_ground()
	_water()
	_wall()
	_stacks()
	_rails()
	_shed()
	_lights()
	_flush()
	for n in static_root.get_children():
		if n is GeometryInstance3D and n.visibility_range_end == 0.0:
			n.visibility_range_end = 260.0


func _ground() -> void:
	var tar := Mat.ground()
	var con := Mat.surf("concrete", 3.0, Color(0.42, 0.42, 0.42), {"grime": 0.5})
	var far := City.EX + 70.0
	for q: Array in [[-far, GATE - GAP], [GATE + GAP, far]]:
		var x1: float = q[0]
		while x1 < q[1] - 0.1:
			_flat(con, x1, KERB_Z, minf(x1 + 40.0, q[1]), WALL, KERB)
			x1 += 40.0
		late.box(con, Vector3(q[0], 0, KERB_Z - 0.02), Vector3(q[1] - q[0], KERB, 0.2))
		add_box(Vector3((q[0] + q[1]) * 0.5, KERB * 0.5, (KERB_Z + WALL) * 0.5), Vector3(q[1] - q[0], KERB, WALL - KERB_Z))
	_flat(tar, GATE - GAP, KERB_Z, GATE + GAP, WALL, 0.012)
	for x0: float in range(-int(far), int(far), 44): # the bank behind it
		if x0 + 44.0 <= WEST or x0 >= EAST:
			_flat(tar, x0, WALL, x0 + 44.0, BANK, 0.02)
			late.box(con, Vector3(x0, LEVEL - 1.0, BANK - 0.5), Vector3(44.0, 1.0 - LEVEL + 0.35, 0.5))
	for i in 12: # the yard
		var x := WEST + i * (EAST - WEST) / 12.0
		for j in 3:
			_flat(tar, x, WALL + j * 22.0, x + (EAST - WEST) / 12.0, WALL + (j + 1) * 22.0, 0.012)
	late.box(con, Vector3(WEST, LEVEL - 1.5, QUAY - 3.0), Vector3(EAST - WEST, 1.52 - LEVEL, 3.0))
	late.box(con, Vector3(WEST, 0.0, QUAY - 0.45), Vector3(EAST - WEST, 0.22, 0.45)) # the edge, low enough to drive over
	add_box(Vector3(0, 0.11, QUAY - 0.22), Vector3(EAST - WEST, 0.22, 0.45))
	add_box(Vector3(0, -5.0, QUAY - 1.5), Vector3(EAST - WEST, 9.98, 3.0))
	for s: float in [-1.0, 1.0]: # the sides of the basin
		add_box(Vector3(s * (EAST + 0.5), 0, (BANK + QUAY) * 0.5 + 60.0), Vector3(1.0, 30, QUAY - BANK + 160.0))
	add_box(Vector3(0, 0, QUAY + 60.0), Vector3(EAST * 2.0 + 4.0, 40, 1.0)) # and as far as one can swim
	var iron := Mat.surf("rust", 1.4, Color(0.30, 0.25, 0.22))
	var x := WEST + 6.0
	while x < EAST - 4.0: # bollards
		late.lathe(iron, Vector3(x, 0.2, QUAY - 1.0), PackedVector2Array([Vector2(0.24, 0), Vector2(0.20, 0.10), Vector2(0.17, 0.45), Vector2(0.30, 0.55), Vector2(0.30, 0.66), Vector2(0, 0.72)]), 14)
		add_box(Vector3(x, 0.5, QUAY - 1.0), Vector3(0.5, 0.8, 0.5))
		x += 14.0
	for l: float in LADDERS:
		Roofs.rungs(late, Vector3(l, LEVEL - 1.6, QUAY + 0.12), Vector3(0, 0, -1), 0.5, -LEVEL + 2.3)
		var y := Props.yellow()
		late.box(y, Vector3(l - 0.5, 0.225, QUAY - 1.2), Vector3(1.0, 0.012, 1.0))


func _flat(m: Material, x0: float, z0: float, x1: float, z1: float, y: float) -> void:
	late.quad(m, Vector3(x0, y, z1), Vector3(x1, y, z1), Vector3(x1, y, z0), Vector3(x0, y, z0), Color(0.15, 1, 0) if m == Mat.ground() else Color.WHITE)


func _water() -> void:
	water = MeshInstance3D.new()
	var q := PlaneMesh.new()
	q.size = Vector2(1200, 420)
	water.mesh = q
	var s := ShaderMaterial.new()
	s.shader = load("res://shaders/harbor.gdshader")
	var n := NoiseTexture2D.new()
	n.width = 256
	n.height = 256
	n.seamless = true
	n.as_normal_map = true
	n.bump_strength = 5.0
	var f := FastNoiseLite.new()
	f.frequency = 0.02
	f.fractal_octaves = 3
	n.noise = f
	s.set_shader_parameter("ripples", n)
	water.material_override = s
	water.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	water.position = Vector3(0, LEVEL, BANK + 210.0)
	static_root.add_child(water)


## The wall to the street, with the gate in it, the fence with a hole, and the way over.
func _wall() -> void:
	var brick := Mat.surf("brick", 2.2, Color(0.42, 0.30, 0.26), {"grime": 0.5})
	var cap := Mat.surf("concrete", 1.6, Color(0.5, 0.5, 0.48))
	var far := City.EX + 70.0
	var piece := func(a: float, b: float, h: float) -> void:
		late.box(brick, Vector3(a, 0, WALL - 0.15), Vector3(b - a, h, 0.30))
		late.box(cap, Vector3(a, h, WALL - 0.21), Vector3(b - a, 0.10, 0.42))
	for x0: float in range(-int(far), int(far), 22): # a low wall to look over
		if x0 + 22.0 <= WEST or x0 >= EAST:
			piece.call(maxf(x0, EAST) if x0 > 0.0 else x0, minf(x0 + 22.0, WEST) if x0 < 0.0 else x0 + 22.0, 1.05)
	for s: float in [-1.0, 1.0]:
		add_box(Vector3(s * (EAST + far) * 0.5, 4.0, WALL), Vector3(far - EAST, 8.0, 0.4))
	var fence := [HOLE - 9.0, HOLE + 9.0]
	for q: Array in [[WEST, fence[0]], [fence[1], GATE - GAP], [GATE + GAP, EAST]]:
		var x: float = q[0]
		while x < q[1] - 0.1:
			var e := minf(x + 12.0, q[1])
			piece.call(x, e, 2.7)
			late.box(cap, Vector3(x - 0.2, 0, WALL - 0.28), Vector3(0.4, 2.95, 0.56))
			x = e
		add_box(Vector3((q[0] + q[1]) * 0.5, 1.4, WALL), Vector3(q[1] - q[0], 2.8, 0.32))
	add_fence(Vector3(fence[0], 0, WALL), Vector3(HOLE - 0.75, 0, WALL), 2.7)
	add_fence(Vector3(HOLE + 0.75, 0, WALL), Vector3(fence[1], 0, WALL), 2.7)
	var flap := Transform3D(Basis(Vector3.UP, 0.9) * Basis(Vector3.RIGHT, 0.35), Vector3(HOLE - 0.72, 1.55, WALL + 0.1)) # the corner somebody bent away
	late.xf = flap
	late.quad(Place._wire(), Vector3(0, -1.4, 0), Vector3(1.3, -1.2, 0), Vector3(1.1, 0.5, 0), Vector3(0, 1.0, 0))
	late.xf = Transform3D.IDENTITY
	add_box(Vector3(HOLE, 2.45, WALL), Vector3(1.6, 0.7, 0.1))
	for s: float in [-1.0, 1.0]: # the sides of the yard
		var x := WEST if s < 0.0 else EAST
		late.box(brick, Vector3(x - 0.15, 0, WALL), Vector3(0.3, 2.7, QUAY - WALL))
		add_box(Vector3(x, 5.0, (WALL + QUAY) * 0.5), Vector3(0.4, 10.0, QUAY - WALL))
	# the gate posts and a sign over the road
	var st := Props.steel(Color(0.3, 0.31, 0.32))
	for s: float in [-1.0, 1.0]:
		late.box(cap, Vector3(GATE + s * (GAP + 0.5) - 0.45, 0, WALL - 0.45), Vector3(0.9, 3.4, 0.9))
		late.tube(st, PackedVector3Array([Vector3(GATE + s * (GAP + 0.5), 3.4, WALL), Vector3(GATE + s * (GAP + 0.5), 6.0, WALL)]), 0.10, 8)
	late.box(st, Vector3(GATE - GAP - 0.6, 5.2, WALL - 0.06), Vector3(GAP * 2.0 + 1.2, 1.1, 0.12))
	for s: float in [-1.0, 1.0]:
		add_text(Transform3D(Basis(Vector3.UP, 0.0 if s > 0.0 else PI), Vector3(GATE, 5.74, WALL + s * 0.075)), "SOUTH PIER", Color(0.92, 0.90, 0.80), 0.62, 9.0, "Overpass")
	Props.booth(self, Props.at(Vector3(GATE + GAP + 2.6, 0, WALL + 4.0), -PI * 0.5))
	# crates against the wall, on both sides, and the way over
	for z: float in [WALL - 0.95, WALL + 0.95]:
		add_model("wooden_crate_01", Transform3D(Basis(Vector3.UP, 0.1).scaled(Vector3.ONE * 1.5), Vector3(OVER + 0.9, KERB if z < WALL else 0.0, z)))
		add_box(Vector3(OVER + 0.9, 0.5, z), Vector3(1.0, 1.0, 1.0))
	Roofs.rungs(late, Vector3(OVER, 0.15, WALL - 0.16), Vector3(0, 0, 1), 0.5, 3.0)
	Roofs.rungs(late, Vector3(OVER, 0.0, WALL + 0.16), Vector3(0, 0, -1), 0.5, 3.15)
	ways.append({"kind": "ladder", "name": "Climb over the wall", "back": "Climb back over the wall", "both": true, "low": -1, "high": -1, "face": Vector3(0, 0, 1), "path": PackedVector3Array([
		Vector3(OVER, 0.15, WALL - 1.0), Vector3(OVER, 0.2, WALL - 0.52), Vector3(OVER, 2.75, WALL - 0.52), Vector3(OVER, 2.85, WALL + 0.52), Vector3(OVER, 0.05, WALL + 0.52), Vector3(OVER, 0.02, WALL + 1.0)])})


## Rows of containers with lanes between them. The pads in between stay clear.
func _stacks() -> void:
	var r := RandomNumberGenerator.new()
	r.seed = 40
	for x: float in [-104.0, -96.5, -88.0, -50.0, -10.0, 30.5, 38.0]:
		for z: float in [PAD_Z - 4.0, PAD_Z + 11.0]:
			var high := r.randi_range(1, 3) if absf(x) > 49.0 or x > 20.0 else 1
			for i in high:
				var off := r.randf_range(-0.25, 0.25)
				late.xf = Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(x + off, 0.02 + i * 2.62, z + r.randf_range(-0.3, 0.3)))
				container(late, Vector3.ZERO, Vector3(12.2, 2.6, 2.44), r.randi())
				add_box(Vector3(x + off, 1.32 + i * 2.62, z), Vector3(2.44, 2.6, 12.2))
	late.xf = Transform3D.IDENTITY
	var y := Props.yellow()
	for i in 3: # the pads, marked
		for s: float in [-1.0, 1.0]:
			late.box(y, Vector3(ROWS[i] + s * 2.6 - 0.08, 0.02, PAD_Z - 10.5), Vector3(0.16, 0.01, 22.0))
		late.box(y, Vector3(ROWS[i] - 2.6, 0.02, PAD_Z + 11.4), Vector3(5.2, 0.01, 0.16))
		add_text(Transform3D(Basis(Vector3.RIGHT, -PI * 0.5) , Vector3(ROWS[i], 0.03, PAD_Z - 13.0)), "ABC"[i], Color(0.85, 0.62, 0.1), 2.4, 4.0, "Overpass")


func _rails() -> void:
	var iron := Mat.surf("paintedMetal", 1.5, Color(0.42, 0.40, 0.38), {"metal": 0.7})
	for z: float in [RAIL_N, RAIL_S]:
		for s: float in [-0.12, 0.12]:
			late.box(iron, Vector3(WEST + 2.0, 0.0, z + s - 0.03), Vector3(EAST - WEST - 4.0, 0.035, 0.06))
	for s: float in [-0.72, 0.72]: # a freight track across the yard, long out of use
		late.box(iron, Vector3(WEST + 1.0, 0.0, WALL + 58.0 + s - 0.03), Vector3(EAST - WEST - 2.0, 0.03, 0.06))


## Customs and the office: one corrugated shed with an awning in front of the counter.
func _shed() -> void:
	var tin := Mat.surf("shutter", 0.7, Color(0.42, 0.46, 0.46), {"desat": 0.7, "grime": 0.6})
	var q := SHED
	late.box(tin, Vector3(q.position.x, 0, q.position.y), Vector3(q.size.x, 4.6, q.size.y))
	add_box(Vector3(q.get_center().x, 2.3, q.get_center().y), Vector3(q.size.x, 4.6, q.size.y))
	var roof := Mat.surf("shutter", 0.8, Color(0.25, 0.26, 0.27), {"grime": 0.6})
	late.box(roof, Vector3(q.position.x - 0.5, 4.6, q.position.y - 0.5), Vector3(q.size.x + 1.0, 0.22, q.size.y + 1.0))
	late.box(roof, Vector3(DESK.x - 5.0, 3.1, q.position.y - 2.6), Vector3(13.0, 0.10, 2.6))
	var st := Props.steel()
	for x: float in [DESK.x - 4.8, DESK.x + 7.8]:
		late.tube(st, PackedVector3Array([Vector3(x, 0, q.position.y - 2.5), Vector3(x, 3.1, q.position.y - 2.5)]), 0.05, 8)
	var glow := Mat.emissive(Color(1, 0.84, 0.58), 1.6)
	late.box(glow, Vector3(DESK.x - 1.4, 1.15, q.position.y - 0.03), Vector3(2.8, 1.1, 0.04)) # the counter window
	late.box(Mat.surf("wood", 1.2, Color(0.4, 0.3, 0.2)), Vector3(DESK.x - 1.6, 1.02, q.position.y - 0.5), Vector3(3.2, 0.06, 0.5))
	late.box(Mat.surf("paintedMetal", 1.2, Color(0.12, 0.2, 0.2)), Vector3(DESK.x + 3.4, 0, q.position.y - 0.05), Vector3(1.0, 2.1, 0.06))
	add_text(Transform3D(Basis(Vector3.UP, PI), Vector3(DESK.x + 1.0, 3.75, q.position.y - 0.03)), "U.S. CUSTOMS   PIER OFFICE", Color(0.9, 0.9, 0.84), 0.42, 9.0, "Overpass")
	late.box(Mat.surf("wood", 1.2, Color(0.12, 0.12, 0.11)), Vector3(DESK.x + 5.0, 1.0, q.position.y - 0.08), Vector3(2.4, 1.5, 0.05)) # the board with the sailings
	add_light(Vector3(DESK.x + 1.0, 2.8, q.position.y - 1.4), Color(1, 0.82, 0.58), 5.0, 10.0)


func _lights() -> void:
	var st := Mat.surf("paintedMetal", 1.4, Color(0.35, 0.36, 0.36), {"desat": 0.7})
	var lamp := Mat.emissive(Color(1, 0.95, 0.84), 9.0)
	for q: Array in [[-84.0, WALL + 17.0], [-40.0, WALL + 17.0], [0.0, WALL + 17.0], [44.0, WALL + 17.0], [-60.0, WALL + 62.0], [-8.0, WALL + 62.0], [46.0, WALL + 62.0], [98.0, WALL + 60.0]]:
		var b := Vector3(q[0], 0, q[1])
		late.tube(st, PackedVector3Array([b, b + Vector3(0, 13.0, 0)]), 0.20, 10, Color.WHITE, 0.11)
		late.box(st, b + Vector3(-1.4, 12.9, -0.1), Vector3(2.8, 0.12, 0.2))
		for x: float in [-1.0, 0.0, 1.0]:
			late.box(st, b + Vector3(x - 0.36, 12.3, -0.24), Vector3(0.72, 0.62, 0.48))
			late.box(lamp, b + Vector3(x - 0.30, 12.27, -0.20), Vector3(0.60, 0.03, 0.40))
		add_box(b + Vector3(0, 3, 0), Vector3(0.45, 6, 0.45))
		masts.append(b + Vector3(0, 12.0, 0))
