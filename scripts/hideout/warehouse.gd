class_name Warehouse extends Node3D
## The warehouse across W 94 St from the tow yard: a working floor for cars and goods, the rooms and the hideout over it, and a roof.
## Places inside are given as (u, v): metres from the west wall, and metres back from the street wall. What stands in it is Furnish's job.
const X0 := 0.6
const FRONT := -50.0
const WIDE := 28.0
const DEEP := 26.0
const RECT := Rect2(X0, FRONT - DEEP, WIDE, DEEP)
const LOW := 0.16                          # the ground floor
const HIGH := 4.56                         # the upper floor
const ROOF := 8.10
const SLAB := 0.30
const SKIN := 0.30                         # outer walls
const DOOR := 16.7                         # u of the middle of the big door
const GATE := 4.24
const SIDE := 20.35                        # u of the walk-in door
const BAY := Vector2(3.5, 7.2)
const BAYS := 6
const HOLD := 10.0                         # the back part, from here on, belongs to the rooms
const VOID := Rect2(8.0, 5.4, 4.6, 4.6)    # the hole the office looks down through
const STAIR := Rect2(0.3, 4.2, 1.6, 7.6)   # climbs from the front to the back
const LIFT := Rect2(24.6, 10.2, 3.1, 3.1)
const CELL := Vector2(3.2, 4.0)
const CORRIDOR := Vector2(17.5, 20.4)      # v of the passage between the two rows
const SHAKE := Rect2(0.3, 20.5, 7.7, 5.2)
const ARMORY := Rect2(14.6, 5.2, 5.6, 4.7)
const OFFICE := Rect2(2.1, 4.9, 5.8, 5.0)
const BEDROOM := Rect2(20.5, 0.3, 7.2, 6.0)
const UP := Rect2(20.5, 6.4, 7.2, 3.5)     # the stair to the roof

var outer := Place.new()
var low := Place.new()
var high := Place.new()
var top := Place.new()
var gate: RollDoor
var doors := {}                            # name -> WalkDoor
var paint: Array[ShaderMaterial] = []      # walls that can be repainted
var floors: Array[ShaderMaterial] = []     # wet while the roof leaks
var platform: Node3D                       # the freight elevator
var lift_solid: StaticBody3D
var panes := []                            # dark glass seen from the street


static func at(u: float, v: float, y := LOW) -> Vector3:
	return Vector3(X0 + u, y, FRONT - v)


## The (u, v) of a place in the city.
static func uv(p: Vector3) -> Vector2:
	return Vector2(p.x - X0, FRONT - p.z)


static func inside(p: Vector3) -> bool:
	return RECT.grow(-0.05).has_point(Vector2(p.x, p.z)) and p.y < ROOF - 0.2


static func upstairs(p: Vector3) -> bool:
	return inside(p) and p.y > HIGH - 0.9


static func on_roof(p: Vector3) -> bool:
	return RECT.has_point(Vector2(p.x, p.z)) and p.y > ROOF - 0.6


## Cars stand in a row along the back wall, nose to the door.
static func bay(i: int) -> Vector3:
	return at(3.55 + (i + 0.5) * BAY.x, DEEP - SKIN - BAY.y * 0.5, 0.0) + Vector3(0, LOW, 0)


## Room i: the first five are along the back wall and have a window, the others back onto the hall.
static func cell(i: int) -> Rect2:
	if i < 5:
		return Rect2(8.2 + i * 3.9, 20.5, 3.8, 5.2)
	return Rect2(2.3 + (i - 5) * 3.17, 13.5, 3.07, 3.9)


## Where the door of a room is, and which way is out of it (+1 is towards the back wall).
static func cell_door(i: int) -> Array:
	var r := cell(i)
	return [Vector2(r.get_center().x, r.position.y if i < 5 else r.end.y), -1.0 if i < 5 else 1.0]


static func cell_mid(i: int) -> Vector3:
	var c := cell(i).get_center()
	return at(c.x, c.y, HIGH)


func build() -> void:
	for p: Place in [outer, low, high, top]:
		add_child(p)
		p.open_site(77)
	_shell()
	_ground_floor()
	_upper_floor()
	_roof()
	for p: Place in [outer, low, high, top]:
		p._flush()
	_doors()
	show_floors(false, false, false)


## The windows from outside: dark, or lit behind the dirt. From inside these sheets are not there.
func blind(lit: bool) -> void:
	for p: MeshInstance3D in panes:
		p.queue_free()
	panes.clear()
	var k := Kit.new()
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.05, 0.055, 0.06)
	m.roughness = 0.22
	m.metallic_specular = 0.7
	if lit:
		m.emission_enabled = true
		m.emission = Color(1.0, 0.72, 0.40)
		m.emission_energy_multiplier = 0.55
	var one := func(u: float, y: float, w: float, h: float, front: bool) -> void:
		var v := 0.05 if front else DEEP - 0.05
		var a := at(u - w * 0.5, v, y)
		var b := at(u + w * 0.5, v, y)
		if not front:
			var c := a
			a = b
			b = c
		k.quad(m, a, b, b + Vector3.UP * h, a + Vector3.UP * h)
	for i in 6:
		one.call(_window_u(i), HIGH + 0.9, 2.6, 1.75, true)
	one.call(4.1, HIGH + 0.85, 2.2, 1.4, false)
	for i in 5:
		one.call(cell(i).get_center().x, HIGH + 1.35, 1.1, 0.9, false)
	panes.append(k.commit(self, "panes", false))


## Only what can be seen is drawn.
func show_floors(ground: bool, upper: bool, over: bool) -> void:
	low.static_root.visible = ground
	high.static_root.visible = upper
	top.static_root.visible = over


# ---------------------------------------------------------------- pieces

func _surf(kind: String, scale_: float, tint: Color, opts := {}) -> ShaderMaterial:
	var m := Mat.surf(kind, scale_, tint, opts.merged({"expose": 0.0})).duplicate() as ShaderMaterial
	return m


## A block given by its corner (u, v), its size, and from which height to which. solid: people and cars run into it.
func _block(p: Place, m: Material, u: float, v: float, w: float, d: float, y0: float, y1: float, solid := true) -> void:
	if w <= 0.001 or d <= 0.001 or y1 - y0 <= 0.001:
		return
	p.late.box(m, Vector3(X0 + u, y0, FRONT - v - d), Vector3(w, y1 - y0, d))
	if solid:
		p.add_box(Vector3(X0 + u + w * 0.5, (y0 + y1) * 0.5, FRONT - v - d * 0.5), Vector3(w, y1 - y0, d))


## A wall along u or along v, with openings: [from, to, bottom, top] measured from where the wall starts.
func _wall(p: Place, m: Material, a: Vector2, long: float, along_u: bool, thick: float, y0: float, y1: float, holes: Array = []) -> void:
	var from := 0.0
	for h: Array in holes + [[long, long, 0.0, 0.0]]:
		_piece(p, m, a, from, h[0], along_u, thick, y0, y1)
		if h[1] > h[0]:
			_piece(p, m, a, h[0], h[1], along_u, thick, y0, y0 + float(h[2]))
			_piece(p, m, a, h[0], h[1], along_u, thick, y0 + float(h[3]), y1)
		from = h[1]


func _piece(p: Place, m: Material, a: Vector2, s0: float, s1: float, along_u: bool, thick: float, y0: float, y1: float) -> void:
	if along_u:
		_block(p, m, a.x + s0, a.y, s1 - s0, thick, y0, y1)
	else:
		_block(p, m, a.x, a.y + s0, thick, s1 - s0, y0, y1)


## A slab with rectangular holes in it.
func _slab(p: Place, m: Material, under: Material, r: Rect2, y: float, thick: float, holes: Array[Rect2]) -> void:
	var us: Array[float] = [r.position.x, r.end.x]
	var vs: Array[float] = [r.position.y, r.end.y]
	for h in holes:
		us.append_array([h.position.x, h.end.x])
		vs.append_array([h.position.y, h.end.y])
	us.sort()
	vs.sort()
	for i in us.size() - 1:
		for k in vs.size() - 1:
			var q := Rect2(us[i], vs[k], us[i + 1] - us[i], vs[k + 1] - vs[k])
			if q.size.x < 0.01 or q.size.y < 0.01 or holes.any(func(h: Rect2) -> bool: return h.has_point(q.get_center())):
				continue
			var lo := Vector3(X0 + q.position.x, y - thick, FRONT - q.end.y)
			p.late.box(m, lo + Vector3(0, thick - 0.05, 0), Vector3(q.size.x, 0.05, q.size.y), Color.WHITE, 4 | 1 | 2 | 16 | 32)
			p.late.box(under, lo, Vector3(q.size.x, thick - 0.05, q.size.y), Color.WHITE, 8)
			p.add_box(lo + Vector3(q.size.x, thick, q.size.y) * 0.5, Vector3(q.size.x, thick, q.size.y))


## Stairs that climb along +v or +u, each step solid from the floor up when full is set.
func _steps(p: Place, m: Material, u: float, v: float, wide: float, y0: float, y1: float, n: int, run: float, along_v: bool) -> void:
	for i in n:
		var y := y0 + (y1 - y0) * (i + 1) / n
		if along_v:
			_block(p, m, u, v + i * run, wide, run + 0.02, y - 0.24, y)
		else:
			_block(p, m, u + i * run, v, run + 0.02, wide, y - 0.24, y)


func _rail(p: Place, a: Vector3, b: Vector3, solid := true) -> void:
	var st := Props.steel(Color(0.22, 0.23, 0.24))
	for y: float in [0.55, 1.05]:
		p.late.tube(st, PackedVector3Array([a + Vector3.UP * y, b + Vector3.UP * y]), 0.022, 6)
	var n := maxi(1, roundi(a.distance_to(b) / 1.3))
	for i in n + 1:
		var q := a.lerp(b, float(i) / n)
		p.late.tube(st, PackedVector3Array([q, q + Vector3.UP * 1.05]), 0.022, 6)
	if solid:
		var c := (a + b) * 0.5 + Vector3.UP * 0.55
		var s := (b - a).abs()
		p.add_box(c, Vector3(maxf(0.08, s.x), 1.1 + s.y, maxf(0.08, s.z)))


# ---------------------------------------------------------------- the outside

func _shell() -> void:
	var brick := Mat.surf("brickDark", 2.0, Color(0.66, 0.60, 0.56))
	var stone := Mat.surf("concrete", 2.5, Color(0.58, 0.55, 0.51), {"desat": 0.5})
	var frame := Mat.surf("paintedMetal", 1.4, Color(0.20, 0.24, 0.24), {"desat": 0.6})
	var g0 := DOOR - GATE * 0.5
	var s0 := SIDE - 0.62
	var y1 := ROOF + 0.95
	# the street front: doors below, six tall factory windows above
	var holes: Array = [[g0, g0 + GATE, 0.0, 3.62], [s0, s0 + 1.24, 0.0, 2.30]]
	_wall(outer, brick, Vector2.ZERO, WIDE, true, SKIN, 0.0, HIGH - 0.1, holes)
	var high_holes: Array = []
	for i in 6:
		high_holes.append([_window_u(i) - 1.3, _window_u(i) + 1.3, 1.0, 2.75])
	_wall(outer, brick, Vector2.ZERO, WIDE, true, SKIN, HIGH - 0.1, y1, high_holes)
	# the back, with a window for each of the five rooms there and one in the shakedown room
	var back: Array = [[3.0, 5.2, 0.95, 2.35]]
	for i in 5:
		var c := cell(i).get_center().x
		back.append([c - 0.55, c + 0.55, 1.45, 2.35])
	_wall(outer, brick, Vector2(0, DEEP - SKIN), WIDE, true, SKIN, 0.0, HIGH - 0.1)
	_wall(outer, brick, Vector2(0, DEEP - SKIN), WIDE, true, SKIN, HIGH - 0.1, y1, back)
	for u: float in [0.0, WIDE - SKIN]:
		_wall(outer, brick, Vector2(u, SKIN), DEEP - SKIN * 2.0, false, SKIN, 0.0, y1)
	var k := outer.late
	for i in 6:
		_factory_window(outer, _window_u(i), 0.12, HIGH - 0.1 + 1.0, 2.6, 1.75, 5, 3)
		k.box(stone, at(_window_u(i) - 1.45, 0.02, HIGH + 0.76) + Vector3(0, 0, -0.1), Vector3(2.9, 0.14, 0.24))
	_factory_window(outer, 4.1, DEEP - 0.15, HIGH - 0.1 + 0.95, 2.2, 1.4, 4, 3)
	for i in 5:
		_factory_window(outer, cell(i).get_center().x, DEEP - 0.15, HIGH - 0.1 + 1.45, 1.1, 0.9, 3, 2, true)
	k.box(stone, Vector3(X0 - 0.02, HIGH - 0.30, FRONT - 0.02), Vector3(WIDE + 0.04, 0.26, 0.14))
	k.box(stone, Vector3(X0 - 0.05, y1 - 0.02, FRONT - 0.36), Vector3(WIDE + 0.10, 0.16, 0.52))
	k.box(stone, Vector3(X0 - 0.05, y1 - 0.02, FRONT - DEEP - 0.10), Vector3(WIDE + 0.10, 0.12, 0.46))
	for sx: float in [g0 - 0.16, g0 + GATE]: # steel guards beside the door, and a lintel
		k.rbox(frame, at(sx, 0.0, 0.15) + Vector3(0, 0, -0.04), Vector3(0.16, 3.5, 0.18), 0.015)
	k.rbox(frame, at(g0 - 0.2, 0.0, 3.60) + Vector3(0, 0, -0.05), Vector3(GATE + 0.4, 0.36, 0.22), 0.02)
	for sx: float in [g0 - 0.42, g0 + GATE + 0.42]:
		Props.bollard(outer, at(sx, -0.35, 0.15))
	k.rbox(frame, at(s0 - 0.1, 0.0, 2.28) + Vector3(0, 0, -0.05), Vector3(1.44, 0.14, 0.18), 0.01)
	k.box(stone, at(g0, 0.0, 0.10) + Vector3(0, 0, -0.32), Vector3(GATE, 0.06, 0.36))
	# a ramp from the road, so a truck is not lifted over the kerb
	k.quad(Mat.surf("concreteDirty", 3.0, Color(0.42, 0.41, 0.40)), Vector3(X0 + g0 - 0.3, 0.02, -45.7), Vector3(X0 + g0 + GATE + 0.3, 0.02, -45.7), Vector3(X0 + g0 + GATE + 0.3, 0.162, -47.0), Vector3(X0 + g0 - 0.3, 0.162, -47.0))
	outer.add_text(Transform3D(Basis.IDENTITY, at(DOOR - 6.3, -0.012, 3.55)), "HALLORAN COLD STORAGE", Color(0.42, 0.40, 0.34), 0.46, 6.6, "Oswald")
	outer.add_decal("leak_1", at(3.6, 0.0, 4.6), Vector3(0, 0, 1), Vector2(3.0, 4.6), 0.8)
	outer.add_decal("leak_2", at(24.6, 0.0, 5.0), Vector3(0, 0, 1), Vector2(3.0, 5.0), 0.8)
	outer.add_decal("graffiti", at(9.0, 0.0, 1.5), Vector3(0, 0, 1), Vector2(2.6, 1.7), 0.9, 5)
	outer.add_decal("graffiti", at(25.4, 0.0, 1.5), Vector3(0, 0, 1), Vector2(2.4, 1.6), 0.9, 11)
	k.rbox(frame, at(DOOR - 0.15, -0.25, 4.05), Vector3(0.30, 0.10, 0.44), 0.02)
	k.box(Mat.emissive(Color(1.0, 0.74, 0.44), 7.0), at(DOOR - 0.11, -0.24, 4.03), Vector3(0.22, 0.03, 0.30))
	outer.add_light(at(DOOR, -0.9, 3.7), Color(1.0, 0.74, 0.44), 4.6, 9.0, "hum")


static func _window_u(i: int) -> float:
	return 2.6 + i * 4.56


## Steel sash with small panes. The glass is dark and rough, so what stands behind it only shows as light.
func _factory_window(p: Place, u: float, v: float, y: float, w: float, h: float, nx: int, ny: int, bars := false) -> void:
	var st := Mat.surf("greenMetal", 1.0, Color(0.22, 0.24, 0.23), {"desat": 0.8})
	var c := at(u - w * 0.5, v, y)
	for i in nx + 1:
		p.late.box(st, c + Vector3(w * i / nx - 0.02, 0, -0.03), Vector3(0.04, h, 0.06))
	for i in ny + 1:
		p.late.box(st, c + Vector3(0, h * i / ny - 0.02, -0.03), Vector3(w, 0.04, 0.06))
	p.add_glass(c + Vector3(w * 0.5, h * 0.5, 0), Basis.IDENTITY, Vector2(w, h))
	p.add_box(c + Vector3(w * 0.5, h * 0.5, 0), Vector3(w, h, 0.08))
	if bars:
		var iron := Mat.surf("rust", 1.0, Color(0.16, 0.16, 0.17))
		for i in 6:
			p.late.tube(iron, PackedVector3Array([c + Vector3(w * (i + 0.5) / 6.0, -0.05, 0.10), c + Vector3(w * (i + 0.5) / 6.0, h + 0.05, 0.10)]), 0.012, 6)


# ---------------------------------------------------------------- downstairs

func _ground_floor() -> void:
	var p := low
	var k := p.late
	var con := _surf("concreteDirty", 3.2, Color(0.40, 0.39, 0.38))
	var wall := _surf("brickPainted", 2.0, Color(0.44, 0.45, 0.43))
	var hip := _surf("brickPainted", 2.0, Color(0.15, 0.20, 0.20))
	paint.append_array([wall])
	floors.append(con)
	k.box(con, Vector3(X0 + 0.05, 0.02, FRONT - DEEP + 0.05), Vector3(WIDE - 0.1, LOW - 0.02, DEEP - 0.1), Color.WHITE, 4 | 1 | 2 | 16)
	p.add_box(Vector3(X0 + WIDE * 0.5, LOW * 0.5 - 0.2, FRONT - DEEP * 0.5), Vector3(WIDE, LOW + 0.4, DEEP))
	# the inside of the outer walls
	var g0 := DOOR - GATE * 0.5
	var s0 := SIDE - 0.62
	for b: Array in [[hip, LOW, LOW + 1.25], [wall, LOW + 1.25, HIGH - SLAB]]:
		var y0: float = b[1]
		var y1: float = b[2]
		var gaps: Array = [[g0 - SKIN, g0 + GATE - SKIN, 0.0, clampf(3.62 - y0, 0.0, y1 - y0)], [s0 - SKIN, s0 + 1.24 - SKIN, 0.0, clampf(2.30 - y0, 0.0, y1 - y0)]]
		_lining(p, b[0], Vector2(SKIN, SKIN), WIDE - SKIN * 2.0, true, y0, y1, gaps)
		_lining(p, b[0], Vector2(SKIN, DEEP - SKIN - 0.02), WIDE - SKIN * 2.0, true, y0, y1, [])
		for u: float in [SKIN, WIDE - SKIN - 0.02]:
			_lining(p, b[0], Vector2(u, SKIN), DEEP - SKIN * 2.0, false, y0, y1, [])
	# steel columns and beams, laid out clear of the lane from the door and of the bays
	var st := _surf("paintedMetal", 1.4, Color(0.27, 0.13, 0.10), {"desat": 0.4})
	var yl := _surf("plaster", 3.0, Color(0.62, 0.46, 0.08), {"desat": 0.3, "grime": 1.0})
	for q: Vector2 in [Vector2(7.6, 11.2), Vector2(13.0, 11.2), Vector2(21.4, 11.2), Vector2(3.5, 18.0), Vector2(24.6, 18.0)]:
		k.rbox(st, at(q.x - 0.13, q.y + 0.13, LOW), Vector3(0.26, HIGH - SLAB - LOW, 0.26), 0.02)
		k.rbox(yl, at(q.x - 0.17, q.y + 0.17, LOW + 0.2), Vector3(0.34, 0.9, 0.34), 0.03)
		p.add_box(at(q.x, q.y, 2.0), Vector3(0.34, 4.0, 0.34))
	for v: float in [4.6, 11.2, 18.0]:
		for part: Array in ([[0.3, 8.0], [12.6, 27.7]] if v < 11.0 and v > 5.0 else [[0.3, 27.7]]):
			k.box(st, at(part[0], v + 0.13, HIGH - SLAB - 0.34), Vector3(part[1] - part[0], 0.34, 0.26))
	# spaces for cars along the back wall
	var line := _surf("plaster", 3.0, Color(0.72, 0.60, 0.16), {"desat": 0.5, "grime": 1.0})
	for i in BAYS + 1:
		var u := 3.55 + i * BAY.x
		k.box(line, at(u - 0.05, DEEP - SKIN - 0.1, LOW), Vector3(0.10, 0.006, BAY.y - 0.2))
	for i in BAYS:
		var b := bay(i)
		k.rbox(_surf("concrete", 2.4, Color(0.40, 0.40, 0.39)), Vector3(b.x - 0.85, LOW, b.z - BAY.y * 0.5 + 0.40), Vector3(1.7, 0.12, 0.16), 0.03)
		p.add_box(Vector3(b.x, LOW + 0.05, b.z - BAY.y * 0.5 + 0.48), Vector3(1.7, 0.12, 0.16))
		p.add_text(Transform3D(Basis.IDENTITY, Vector3(b.x, 2.5, FRONT - DEEP + SKIN + 0.03)), str(Garage.SPACES + i + 1), Color(0.78, 0.76, 0.70), 0.55, 1.0, "Oswald")
	# the stair, boxed in, with a door at its foot
	var step := _surf("concrete", 2.0, Color(0.46, 0.45, 0.43))
	var board := _surf("brickPainted", 2.0, Color(0.36, 0.38, 0.37))
	paint.append(board)
	_steps(p, step, STAIR.position.x, STAIR.position.y + 0.55, STAIR.size.x, LOW, HIGH, 25, 0.282, true)
	_wall(p, board, Vector2(STAIR.end.x, STAIR.position.y), STAIR.size.y + 0.02, false, 0.12, LOW, HIGH - SLAB)
	_wall(p, board, Vector2(SKIN, STAIR.position.y - 0.12), STAIR.size.x + 0.12, true, 0.12, LOW, HIGH - SLAB, [[0.18, 1.42, 0.0, 2.2]])
	_wall(p, board, Vector2(SKIN, STAIR.end.y), STAIR.size.x + 0.12, true, 0.12, LOW, HIGH - SLAB)
	# the shaft of the freight elevator
	var mesh := Place._wire()
	for q: Array in [[LIFT.position.x, LIFT.position.y, 0.0, LIFT.size.y], [LIFT.position.x, LIFT.end.y, LIFT.size.x, 0.0]]:
		var a := at(q[0], q[1], LOW)
		var b := at(q[0] + q[2], q[1] + q[3], LOW)
		_cage(p, mesh, a, b, HIGH - SLAB - LOW)


## A thin sheet in front of a wall, with openings, that nobody can run into: the wall behind it is solid already.
func _lining(p: Place, m: Material, a: Vector2, long: float, along_u: bool, y0: float, y1: float, holes: Array) -> void:
	var from := 0.0
	for h: Array in holes + [[long, long, 0.0, 0.0]]:
		_sheet(p, m, a, from, h[0], along_u, y0, y1)
		if h[1] > h[0]:
			_sheet(p, m, a, h[0], h[1], along_u, y0 + float(h[3]), y1)
			if float(h[2]) > 0.0:
				_sheet(p, m, a, h[0], h[1], along_u, y0, y0 + float(h[2]))
		from = h[1]


func _sheet(p: Place, m: Material, a: Vector2, s0: float, s1: float, along_u: bool, y0: float, y1: float) -> void:
	if along_u:
		_block(p, m, a.x + s0, a.y, s1 - s0, 0.02, y0, y1, false)
	else:
		_block(p, m, a.x, a.y + s0, 0.02, s1 - s0, y0, y1, false)


func _cage(p: Place, mesh: Material, a: Vector3, b: Vector3, h: float) -> void:
	var st := Props.steel(Color(0.30, 0.31, 0.32))
	var n := maxi(1, roundi(a.distance_to(b) / 1.5))
	for i in n + 1:
		var q := a.lerp(b, float(i) / n)
		p.late.tube(st, PackedVector3Array([q, q + Vector3.UP * h]), 0.035, 6)
	for y: float in [0.05, h * 0.5, h - 0.05]:
		p.late.tube(st, PackedVector3Array([a + Vector3.UP * y, b + Vector3.UP * y]), 0.028, 6)
	p.late.quad(mesh, a, b, b + Vector3.UP * h, a + Vector3.UP * h, Color.WHITE, Rect2(0, 0, a.distance_to(b) / 0.32, h / 0.32))
	var s := (b - a).abs()
	p.add_box((a + b) * 0.5 + Vector3.UP * h * 0.5, Vector3(maxf(0.08, s.x), h, maxf(0.08, s.z)))


# ---------------------------------------------------------------- upstairs

func _upper_floor() -> void:
	var p := high
	var boards := _surf("wood", 2.2, Color(0.40, 0.31, 0.23), {"grime": 0.9})
	var under := _surf("concrete", 2.4, Color(0.34, 0.34, 0.33))
	var wall := _surf("plaster", 2.6, Color(0.50, 0.50, 0.45), {"grime": 0.9})
	var cold := _surf("brickPainted", 2.0, Color(0.42, 0.44, 0.42), {"grime": 0.9})
	paint.append_array([wall, cold])
	floors.append(boards)
	var holes: Array[Rect2] = [Rect2(STAIR.position.x, STAIR.position.y + 0.6, STAIR.size.x, STAIR.size.y - 0.6), VOID, LIFT]
	_slab(p, boards, under, Rect2(0.05, 0.05, WIDE - 0.1, DEEP - 0.1), HIGH, SLAB, holes)
	# the inside of the outer walls
	var gaps: Array = []
	for i in 6:
		gaps.append([_window_u(i) - 1.3 - SKIN, _window_u(i) + 1.3 - SKIN, 0.9, 2.65])
	var y1 := ROOF - 0.2
	_lining(p, wall, Vector2(SKIN, SKIN), WIDE - SKIN * 2.0, true, HIGH, y1, gaps)
	var back: Array = [[3.0 - SKIN, 5.2 - SKIN, 0.85, 2.25]]
	for i in 5:
		var c := cell(i).get_center().x - SKIN
		back.append([c - 0.55, c + 0.55, 1.35, 2.25])
	_lining(p, cold, Vector2(SKIN, DEEP - SKIN - 0.02), WIDE - SKIN * 2.0, true, HIGH, y1, back)
	for u: float in [SKIN, WIDE - SKIN - 0.02]:
		_lining(p, wall, Vector2(u, SKIN), HOLD - SKIN, false, HIGH, y1, [])
		_lining(p, cold, Vector2(u, HOLD), DEEP - HOLD - SKIN, false, HIGH, y1, [])
	# the wall between the hideout and the rooms, with the way through beside the hole
	var t := 0.14
	_wall(p, wall, Vector2(2.1, HOLD - t), WIDE - SKIN - 2.1, true, t, HIGH, y1, [[10.9, 12.3, 0.0, 2.3], [18.9, 20.1, 0.0, 2.2]])
	# the office: its window looks down through the hole
	_wall(p, wall, Vector2(2.0, 4.8), 5.2, false, t, HIGH, y1)
	_wall(p, wall, Vector2(2.0, 4.8), 6.0, true, t, HIGH, y1, [[4.3, 5.5, 0.0, 2.2]])
	_wall(p, wall, Vector2(VOID.position.x - t, 4.8), 5.2, false, t, HIGH, y1, [[0.9, 4.4, 0.95, 2.35]])
	_pane(p, Vector2(VOID.position.x - t * 0.5, 5.7), 3.5, false, HIGH + 0.95, 1.4)
	_rail(p, at(VOID.position.x, VOID.position.y, HIGH), at(VOID.end.x, VOID.position.y, HIGH))
	_rail(p, at(VOID.end.x, VOID.position.y, HIGH), at(VOID.end.x, VOID.end.y - t, HIGH))
	_rail(p, at(STAIR.end.x + 0.05, HOLD, HIGH), at(STAIR.end.x + 0.05, STAIR.end.y - 0.1, HIGH))
	_rail(p, at(STAIR.end.x, STAIR.position.y + 0.6, HIGH), at(SKIN, STAIR.position.y + 0.6, HIGH))
	# the armory, behind steel
	var steel := _surf("paintedMetal", 1.6, Color(0.24, 0.27, 0.28), {"desat": 0.7})
	_wall(p, steel, ARMORY.position - Vector2(t, 0), ARMORY.size.y, false, t, HIGH, y1, [[2.0, 3.2, 0.0, 2.2]])
	_wall(p, steel, ARMORY.position - Vector2(t, t), ARMORY.size.x + t * 2.0, true, t, HIGH, y1)
	_wall(p, steel, Vector2(ARMORY.end.x, ARMORY.position.y), ARMORY.size.y, false, t, HIGH, y1)
	# Nick's room, and the stair to the roof behind it
	_wall(p, wall, Vector2(BEDROOM.position.x - t, SKIN), BEDROOM.size.y, false, t, HIGH, y1, [[3.4, 4.6, 0.0, 2.2]])
	_wall(p, wall, Vector2(BEDROOM.position.x - t, UP.position.y - 0.12), BEDROOM.size.x + t, true, t, HIGH, y1)
	_steps(p, _surf("wood", 1.6, Color(0.36, 0.28, 0.21)), UP.position.x + 1.7, UP.position.y + 0.06, 1.3, HIGH, ROOF, 20, 0.262, false)
	_wall(p, wall, Vector2(UP.position.x + 1.7, UP.position.y + 1.36), UP.size.x - 1.7, true, 0.08, HIGH, HIGH + 1.0)
	# rooms along the corridor, seven steps wide each
	for i in 13:
		_cell_walls(p, cold, i)
	_wall(p, cold, Vector2(2.2, 13.4), WIDE - SKIN - 2.2, true, 0.10, HIGH, y1)
	_wall(p, cold, Vector2(8.1, CORRIDOR.y), DEEP - SKIN - CORRIDOR.y, false, 0.10, HIGH, y1)
	_wall(p, cold, Vector2(SKIN, CORRIDOR.y), 7.8, true, 0.10, HIGH, y1, [[5.7, 6.9, 0.0, 2.2]])
	_cage(p, Place._wire(), at(LIFT.position.x, LIFT.end.y, HIGH), at(LIFT.end.x, LIFT.end.y, HIGH), 2.6)


func _pane(p: Place, a: Vector2, long: float, along_u: bool, y: float, h: float) -> void:
	var c := at(a.x + (long * 0.5 if along_u else 0.0), a.y + (0.0 if along_u else long * 0.5), y + h * 0.5)
	p.add_glass(c, Basis.IDENTITY if along_u else Basis(Vector3.UP, PI * 0.5), Vector2(long, h))
	p.add_box(c, Vector3(long if along_u else 0.06, h, 0.06 if along_u else long))


## Front and side of one room. The door itself is a WalkDoor with a barred hatch.
func _cell_walls(p: Place, m: Material, i: int) -> void:
	var r := cell(i)
	var y1 := ROOF - 0.2
	var v := r.position.y - 0.10 if i < 5 else r.end.y
	var mid := r.size.x * 0.5
	_wall(p, m, Vector2(r.position.x - 0.10, v), r.size.x + 0.10, true, 0.10, HIGH, y1, [[mid - 0.45, mid + 0.65, 0.0, 2.15]])
	if i < 4 or i in range(5, 12):
		_wall(p, m, Vector2(r.end.x, r.position.y), r.size.y, false, 0.10, HIGH, y1)
	elif i == 4:
		_wall(p, m, Vector2(r.end.x, r.position.y - 0.10), r.size.y + 0.10, false, 0.10, HIGH, y1)
	if i == 5:
		_wall(p, m, Vector2(r.position.x - 0.10, r.position.y), r.size.y + 0.1, false, 0.10, HIGH, y1)


# ---------------------------------------------------------------- the roof

func _roof() -> void:
	var tar := Mat.surf("roof", 3.0, Color(0.55, 0.55, 0.57))
	var under := _surf("wood", 2.4, Color(0.30, 0.27, 0.24), {"grime": 1.0})
	var hole := Rect2(UP.position.x + 1.7, UP.position.y, UP.size.x - 1.7, 1.42)
	# the ceiling belongs to the rooms, the tar to the roof
	_slab(high, under, under, Rect2(0.05, 0.05, WIDE - 0.1, DEEP - 0.1), ROOF - 0.02, 0.18, [hole] as Array[Rect2])
	for v: float in [2.4, 5.2, 7.9, 12.0, 15.4, 19.0, 23.0]:
		high.late.box(under, at(SKIN, v + 0.10, ROOF - 0.42), Vector3(WIDE - SKIN * 2.0, 0.24, 0.20))
	for q: Rect2 in [Rect2(SKIN, SKIN, WIDE - SKIN * 2.0, hole.position.y - SKIN), Rect2(SKIN, hole.end.y, WIDE - SKIN * 2.0, DEEP - SKIN - hole.end.y), Rect2(SKIN, hole.position.y, hole.position.x - SKIN, hole.size.y), Rect2(hole.end.x, hole.position.y, maxf(0.0, WIDE - SKIN - hole.end.x), hole.size.y)]:
		if q.size.x > 0.01 and q.size.y > 0.01:
			outer.late.box(tar, at(q.position.x, q.end.y, ROOF - 0.01), Vector3(q.size.x, 0.02, q.size.y), Color.WHITE, 4)
	# the hut over the stair
	var brick := Mat.surf("brickDark", 2.0, Color(0.56, 0.52, 0.50))
	var h := ROOF + 2.5
	_wall(outer, brick, Vector2(hole.position.x - 0.2, hole.position.y - 0.2), hole.size.x + 0.2 + SKIN, true, 0.2, ROOF, h)
	_wall(outer, brick, Vector2(hole.position.x - 0.2, hole.end.y), hole.size.x + 0.2 + SKIN, true, 0.2, ROOF, h, [[4.3, 5.5, 0.0, 2.15]])
	_wall(outer, brick, Vector2(hole.position.x - 0.2, hole.position.y), hole.size.y, false, 0.2, ROOF, h)
	_block(outer, tar, hole.position.x - 0.3, hole.position.y - 0.3, hole.size.x + 0.3 + SKIN, hole.size.y + 0.6, h, h + 0.14)
	outer.add_box(at(WIDE * 0.5, 0.15, ROOF + 0.5), Vector3(WIDE, 1.3, 0.3))
	# things that stand on roofs
	outer.add_water_tower(at(7.0, 19.0, ROOF), 1.0)
	outer.add_box(at(7.0, 19.0, ROOF + 1.5), Vector3(2.6, 3.0, 2.6))
	outer.add_ac(Transform3D(Basis(Vector3.UP, 0.3), at(14.5, 16.0, ROOF)), true)
	for q: Vector2 in [Vector2(11, 22), Vector2(18, 20.5), Vector2(23, 23)]:
		outer.late.tube(Mat.surf("rust", 1.0, Color(0.4, 0.38, 0.36)), PackedVector3Array([at(q.x, q.y, ROOF), at(q.x, q.y, ROOF + 1.1)]), 0.09, 8, Color.WHITE, -1.0, true)
	# the ladder down the front, at the east end
	var iron := Mat.surf("rust", 1.0, Color(0.30, 0.27, 0.25))
	for du: float in [-0.24, 0.24]:
		outer.late.tube(iron, PackedVector3Array([at(27.0 + du, -0.16, 0.9), at(27.0 + du, -0.16, ROOF + 1.7), at(27.0 + du, 0.5, ROOF + 1.7)]), 0.022, 6)
	for i in 28:
		outer.late.tube(iron, PackedVector3Array([at(26.76, -0.16, 1.0 + i * 0.30), at(27.24, -0.16, 1.0 + i * 0.30)]), 0.014, 5)


# ---------------------------------------------------------------- doors and the elevator

func _doors() -> void:
	gate = RollDoor.new()
	gate.position = at(DOOR, 0.16, 0.13)
	add_child(gate)
	gate.setup(GATE, 3.5)
	var steel := Color(0.20, 0.24, 0.25)
	_door("front", Vector2(SIDE, 0.16), LOW, PI, 1.20, 2.26, steel, true)
	_door("stair", Vector2(1.10, STAIR.position.y - 0.06), LOW, PI, 1.20, 2.16, Color(0.24, 0.16, 0.12), false)
	_door("armory", Vector2(ARMORY.position.x - 0.07, ARMORY.position.y + 2.6), HIGH, PI * 0.5, 1.16, 2.16, Color(0.13, 0.15, 0.17), false)
	_door("shake", Vector2(6.6, CORRIDOR.y + 0.05), HIGH, PI, 1.16, 2.16, Color(0.20, 0.22, 0.21), false)
	_door("roof", Vector2(UP.position.x + 1.7 - 0.2 + 4.9, UP.position.y + 1.52), ROOF, 0.0, 1.16, 2.1, steel, false)
	for i in 13:
		var d: Array = cell_door(i)
		var c: Vector2 = d[0]
		_door("cell%d" % i, Vector2(c.x + 0.10, c.y - 0.05 if i < 5 else c.y + 0.05), HIGH, PI if i < 5 else 0.0, 1.06, 2.12, Color(0.26, 0.29, 0.28), false, true)
	platform = Node3D.new()
	add_child(platform)
	var k := Kit.new()
	k.box(Mat.surf("shutterRust", 1.0, Color(0.34, 0.32, 0.30), {"expose": 0.0}), at(LIFT.position.x + 0.05, LIFT.end.y - 0.05, -0.14), Vector3(LIFT.size.x - 0.1, 0.14, LIFT.size.y - 0.1))
	k.commit(platform, "platform", false)
	lift_solid = StaticBody3D.new()
	lift_solid.collision_layer = 1
	lift_solid.collision_mask = 0
	var cs := CollisionShape3D.new()
	var b := BoxShape3D.new()
	b.size = Vector3(LIFT.size.x, 0.14, LIFT.size.y)
	cs.shape = b
	cs.position = at(LIFT.get_center().x, LIFT.get_center().y, -0.07)
	lift_solid.add_child(cs)
	platform.add_child(lift_solid)
	platform.position.y = HIGH


## yaw: which way the door faces the one who comes in; 0 looks towards the street.
func _door(name_: String, c: Vector2, y: float, yaw: float, wide: float, tall: float, color: Color, lamp: bool, hatch := false) -> void:
	var d := WalkDoor.new()
	d.name = name_
	d.position = at(c.x, c.y, y)
	d.rotation.y = yaw
	add_child(d)
	d.setup(name_, wide, tall, color, lamp, hatch)
	doors[name_] = d
