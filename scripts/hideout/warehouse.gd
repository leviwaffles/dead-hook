class_name Warehouse extends Node3D
## The part of the garage that can be bought: more floor for cars and goods next to the hall, the rooms and the hideout upstairs, and the roof.
## Places inside are given as (u, v): metres from the east wall, and metres back from the wall on the yard. Everything in here is built in those
## (loc), and the whole of it is turned to face the yard (at). What stands in it is Furnish's job.
const X1 := 42.2                           # x where u begins
const FRONT := -4.0                        # z where v begins
const WIDE := 28.0
const DEEP := 26.0
const RECT := Rect2(X1 - WIDE, FRONT, WIDE, DEEP)
const LOW := 0.03                          # the ground floor
const HIGH := 4.56                         # the upper floor
const ROOF := 8.10
const SLAB := 0.30
const SKIN := 0.30                         # outer walls
const UNDER := 3.90                        # the ceiling downstairs, as in the hall
const LEFT := 38.2                         # u of the west end of the front, where there is nothing behind it
const BACKS := 18.0                        # from here on, taller houses stand over it
const FLOOR := Rect2(-13.1, 0.3, 15.3, 21.9) # the new part of the ground floor
const WING := Rect2(40.0, -3.7, 15.3, 21.9)
const GATE := Vector2(2.4, 2.65)           # the way through from the hall
const BAYS := 4
const HOLD := 10.0                         # the back part, from here on, belongs to the rooms
const VOID := Rect2(8.0, 5.4, 4.6, 4.6)    # the hole the office looks down through
const STAIR := Rect2(0.3, 5.2, 1.6, 6.9)   # climbs from the front to the back
const LIFT := Rect2(-12.95, 16.3, 4.4, 4.15) # where spaces 21 and 22 were; open towards the aisle downstairs and the bridge upstairs
const BRIDGE := Vector2(17.75, 20.25)       # v of the short passage from there to the rooms
const SHAFT := Rect2(42.2, 12.1, 13.1, 4.6)
const AIR := Rect2(14.2, 22.0, 28.0, 1.3)  # the air shaft behind the rooms
const CELL := Vector2(3.2, 4.0)
const CORRIDOR := Vector2(17.5, 20.4)      # v of the passage between the two rows
const SHAKE := Rect2(0.3, 20.5, 7.7, 5.2)
const ARMORY := Rect2(14.6, 5.2, 5.6, 4.7)
const OFFICE := Rect2(2.1, 4.9, 5.8, 5.0)
const BEDROOM := Rect2(20.5, 0.3, 7.2, 6.0)
const UP := Rect2(20.5, 6.4, 7.2, 3.5)     # the stair to the roof
const LANDING := 26.15                     # where it ends in a flat piece, inside the roof door
const LADDER := 14.0                       # u of the ladder down to the yard

var outer := Place.new()
var low := Place.new()
var high := Place.new()
var top := Place.new()
var gate: RollDoor
var doors := {}                            # name -> WalkDoor
var paint: Array[ShaderMaterial] = []      # walls that can be repainted: two downstairs, then the front rooms and the passages upstairs
var panels: Array[ShaderMaterial] = []     # the wood on the lower part of the walls upstairs
var trim: ShaderMaterial
var floors: Array[ShaderMaterial] = []     # wet while the roof leaks
var platform: Node3D                       # the freight elevator
var lift_solid: StaticBody3D
var panes := []                            # dark glass seen from the yard
var lid: MeshInstance3D                    # boards over the hole, until somebody owns what is above it
var sale: Node3D                           # what it says on the shutter until then
var fence: Node3D                          # shuts the elevator's opening upstairs while it is not there
var fence_solid: CollisionShape3D


## A place in here, as the city sees it.
static func at(u: float, v: float, y := LOW) -> Vector3:
	return Vector3(X1 - u, y, FRONT + v)


## The same place for what is built in here.
static func loc(u: float, v: float, y := LOW) -> Vector3:
	return Vector3(u, y, -v)


## The (u, v) of a place in the city.
static func uv(p: Vector3) -> Vector2:
	return Vector2(X1 - p.x, p.z - FRONT)


static func world(r: Rect2) -> Rect2:
	return Rect2(X1 - r.end.x, FRONT + r.position.y, r.size.x, r.size.y)


## In the new part downstairs, on the way up, or upstairs. The old hall is Garage.inside.
static func inside(p: Vector3) -> bool:
	var q := Vector2(p.x, p.z)
	return (WING.has_point(q) and p.y < UNDER and p.y > -1.5) or (RECT.grow(-0.05).has_point(q) and p.y > HIGH - 0.9 and p.y < ROOF - 0.2) or (SHAFT.has_point(q) and p.y < 7.7 and p.y > -1.5)


static func upstairs(p: Vector3) -> bool:
	return inside(p) and p.y > HIGH - 0.9


static func on_roof(p: Vector3) -> bool:
	return RECT.has_point(Vector2(p.x, p.z)) and p.y > ROOF - 0.6


## Four more in a row along the east wall.
static func bay(i: int) -> Vector3:
	return Vector3(WING.end.x - 0.1 - Garage.BAY.y * 0.5, 0.0, -3.45 + (i + 0.5) * Garage.BAY.x)


## Room i: the first five are along the back wall and have a window, the others back onto the hall.
static func cell(i: int) -> Rect2:
	if i < 5:
		return Rect2(8.2 + i * 3.9, 20.5, 3.8, 5.2)
	return Rect2(2.3 + (i - 5) * 2.95, 13.5, 2.85, 3.9) # after the last one, the way round to the front


## Where the door of a room is, and which way is out of it (+1 is towards the back wall).
static func cell_door(i: int) -> Array:
	var r := cell(i)
	return [Vector2(r.get_center().x, r.position.y if i < 5 else r.end.y), -1.0 if i < 5 else 1.0]


static func cell_mid(i: int) -> Vector3:
	var c := cell(i).get_center()
	return at(c.x, c.y, HIGH)


var faces := {}                             # where every flat face is, so that no two share a place


func build() -> void:
	transform = Transform3D(Basis(Vector3.UP, PI), Vector3(X1, 0.0, FRONT))
	for p: Place in [outer, low, high, top]:
		add_child(p)
		p.open_site(77)
		p.late.listing = true
	_shell()
	_ground_floor()
	_upper_floor()
	_roof()
	for p: Place in [outer, low, high, top]:
		p.late.apart(faces, str(p.get_instance_id()))
		p._flush()
	_doors()
	show_floors(false, false, false)


## The windows from the yard: dark, or lit behind the dirt. From inside these sheets are not there.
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
	for i in range(1, 8):
		var a := loc(_window_u(i) - 1.3, 0.05, HIGH + 0.9)
		var b := loc(_window_u(i) + 1.3, 0.05, HIGH + 0.9)
		k.quad(m, a, b, b + Vector3.UP * 1.75, a + Vector3.UP * 1.75)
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
	p.late.box(m, Vector3(u, y0, -v - d), Vector3(w, y1 - y0, d))
	if solid:
		p.add_box(Vector3(u + w * 0.5, (y0 + y1) * 0.5, -v - d * 0.5), Vector3(w, y1 - y0, d))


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
			var lo := Vector3(q.position.x, y - thick, -q.end.y)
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
	var city := get_parent()
	var brick: Material = city.get_meta("loft_brick") if city and city.has_meta("loft_brick") else Mat.surf("brickDark", 2.0, Color(0.66, 0.60, 0.56))
	var stone := Mat.surf("concrete", 2.5, Color(0.58, 0.55, 0.51), {"desat": 0.5})
	var foot := Building.GH                # where the garage's own walls end
	var y1 := ROOF + 0.95
	var east := X1 - 40.0
	# over the yard: tall factory windows. The last two have nothing behind them
	var high_holes: Array = []
	for i in range(1, 8):
		high_holes.append([_window_u(i) - 1.3 - east, _window_u(i) + 1.3 - east, 1.0 + HIGH - 0.1 - foot, 2.75 + HIGH - 0.1 - foot])
	_wall(outer, brick, Vector2(east, 0), LEFT - east, true, SKIN, foot, y1, high_holes)
	_wall(outer, brick, Vector2.ZERO, east, true, SKIN, UNDER, ROOF)
	_wall(outer, brick, Vector2(LEFT - SKIN, SKIN), BACKS - SKIN, false, SKIN, foot, y1)
	# the back, with a window on the air shaft for each of the five rooms there and one in the shakedown room
	var back: Array = [[3.0, 5.2, 0.95, 2.35]]
	for i in 5:
		var c := cell(i).get_center().x
		back.append([c - 0.55, c + 0.55, 1.45, 2.35])
	_wall(outer, brick, Vector2(0, DEEP - SKIN), WIDE, true, SKIN, UNDER, HIGH - 0.1)
	_wall(outer, brick, Vector2(0, DEEP - SKIN), WIDE, true, SKIN, HIGH - 0.1, ROOF, back)
	_wall(outer, brick, Vector2(0, SKIN), DEEP - SKIN * 2.0, false, SKIN, UNDER, ROOF, [[17.75 - SKIN, 20.25 - SKIN, HIGH - UNDER, HIGH - UNDER + 2.5]])
	_wall(outer, brick, Vector2(WIDE - SKIN, SKIN), DEEP - SKIN * 2.0, false, SKIN, UNDER, ROOF)
	var k := outer.late
	for i in range(1, 8):
		_factory_window(outer, _window_u(i), 0.12, HIGH - 0.1 + 1.0, 2.6, 1.75, 5, 3)
		k.box(stone, loc(_window_u(i) - 1.45, 0.02, HIGH + 0.76) + Vector3(0, 0, -0.1), Vector3(2.9, 0.14, 0.24))
	_factory_window(outer, 4.1, DEEP - 0.15, HIGH - 0.1 + 0.95, 2.2, 1.4, 4, 3)
	for i in 5:
		_factory_window(outer, cell(i).get_center().x, DEEP - 0.15, HIGH - 0.1 + 1.45, 1.1, 0.9, 3, 2, true)
	k.box(stone, Vector3(east, HIGH - 0.30, -0.02), Vector3(LEFT - east + 0.02, 0.26, 0.14))
	k.box(stone, Vector3(east, y1 - 0.02, -0.36), Vector3(LEFT - east + 0.05, 0.16, 0.52))
	k.box(stone, Vector3(LEFT - 0.36, y1 - 0.02, -BACKS), Vector3(0.46, 0.16, BACKS - 0.36))
	k.box(stone, Vector3(LEFT - 0.02, HIGH - 0.30, -BACKS), Vector3(0.12, 0.26, BACKS))
	for i in 4: # over the alley: ordinary windows
		var v := 2.2 + i * 4.5
		outer.add_window(Transform3D(Basis(Vector3.UP, PI * 0.5), loc(LEFT + 0.03, v, HIGH + 1.6)), 0.17 + i * 0.21, 0.0)
		k.box(stone, loc(LEFT - 0.02, v + 0.65, HIGH + 0.62), Vector3(0.14, 0.11, 1.3))
	outer.add_decal("leak_1", loc(9.6, 0.0, 6.0), Vector3(0, 0, 1), Vector2(3.0, 4.0), 0.8)
	outer.add_decal("leak_2", loc(27.7, 0.0, 6.2), Vector3(0, 0, 1), Vector2(3.0, 4.2), 0.8)
	outer.add_decal("leak_3", loc(LEFT, 9.0, 5.6), Vector3(1, 0, 0), Vector2(3.0, 4.6), 0.8)
	# the air shaft: brick close by, a little grey light from above, and rain
	var soot := _surf("brickDark", 2.0, Color(0.40, 0.38, 0.37))
	var a := loc(0.0, DEEP + 1.25, UNDER)
	var b := loc(WIDE, DEEP + 1.25, UNDER)
	high.late.quad(soot, a, b, b + Vector3.UP * (ROOF - UNDER), a + Vector3.UP * (ROOF - UNDER))
	for u: float in [4.1, 14.0, 24.0]:
		high.add_light(loc(u, DEEP + 0.7, 7.7), Color(0.55, 0.68, 0.90), 1.6, 5.5)
	# boards over the hole in the hall's ceiling, and the sign on the shutter
	var q := Kit.new()
	q.box(_surf("wood", 1.6, Color(0.30, 0.24, 0.18)), loc(VOID.position.x, VOID.end.y, Garage.CEIL + 0.01), Vector3(VOID.size.x, 0.06, VOID.size.y))
	lid = q.commit(self, "lid", false)
	for e: Array in [[VOID.position.x - 0.02, VOID.position.y, 0.02, VOID.size.y], [VOID.end.x, VOID.position.y, 0.02, VOID.size.y], [VOID.position.x, VOID.position.y - 0.02, VOID.size.x, 0.02], [VOID.position.x, VOID.end.y, VOID.size.x, 0.02]]:
		k.box(stone, loc(e[0], e[1] + e[3], Garage.CEIL), Vector3(e[2], HIGH - SLAB - Garage.CEIL, e[3]))
	sale = Node3D.new()
	add_child(sale)
	for e: Array in [["FOR SALE", 1.95, 0.52], ["the rest of the building", 1.55, 0.24]]:
		var l := Label3D.new()
		l.text = e[0]
		l.font = Style.font("Oswald")
		l.font_size = 96
		l.pixel_size = float(e[2]) / 96.0
		l.modulate = Color(0.80, 0.74, 0.58)
		l.outline_size = 0
		l.shaded = true
		l.double_sided = false
		l.transform = Transform3D(Basis(Vector3.UP, PI * 0.5), loc(GATE.x + 0.06, GATE.y, e[1]))
		sale.add_child(l)


## What is bought is open; what isn't says so.
func owned_look(own: bool) -> void:
	lid.visible = not own
	sale.visible = not own


static func _window_u(i: int) -> float:
	return 2.6 + i * 4.56


## Steel sash with small panes. The glass is dark and rough, so what stands behind it only shows as light.
func _factory_window(p: Place, u: float, v: float, y: float, w: float, h: float, nx: int, ny: int, bars := false) -> void:
	var st := Mat.surf("greenMetal", 1.0, Color(0.22, 0.24, 0.23), {"desat": 0.8})
	var c := loc(u - w * 0.5, v, y)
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
	var under := _surf("concrete", 2.4, Color(0.40, 0.40, 0.39))
	paint.append_array([wall])
	floors.append(con)
	var o := FLOOR.position
	var e := FLOOR.end
	k.quad(con, loc(o.x, o.y), loc(e.x, o.y), loc(e.x, e.y), loc(o.x, e.y))
	k.quad(con, loc(e.x, 0.53), loc(e.x + 0.62, 0.53), loc(e.x + 0.62, 4.77), loc(e.x, 4.77))
	var hole := Rect2(STAIR.position.x, STAIR.position.y + 0.6, STAIR.size.x, STAIR.size.y - 0.6)
	_slab(p, under, under, FLOOR, HIGH - SLAB, HIGH - SLAB - UNDER, [hole, LIFT] as Array[Rect2])
	# walls, and the way through from the hall
	for b: Array in [[hip, LOW, LOW + 1.25], [wall, LOW + 1.25, UNDER]]:
		var y0: float = b[1]
		var y1: float = b[2]
		_lining(p, b[0], o, FLOOR.size.x, true, y0, y1, [[X1 - Tunnel.X1 - o.x, X1 - Tunnel.X0 - o.x, 0.0, clampf(Tunnel.HEAD - y0, 0.0, y1 - y0)]])
		_lining(p, b[0], Vector2(o.x, e.y - 0.02), FLOOR.size.x, true, y0, y1, [])
		_lining(p, b[0], o, FLOOR.size.y, false, y0, y1, [])
		_lining(p, b[0], Vector2(e.x - 0.02, o.y), FLOOR.size.y, false, y0, y1, [[0.23, 4.47, 0.0, clampf(2.97 - y0, 0.0, y1 - y0)]])
	_plug(hip, wall)
	var frame := Mat.surf("paintedMetal", 1.5, Color(0.33, 0.33, 0.31), {"desat": 0.7})
	for v: float in [0.45, 4.71]: # its frame, seen from the hall as well
		outer.late.rbox(frame, loc(e.x - 0.04, v + 0.14, 0.02), Vector3(0.70, 3.05, 0.14), 0.015)
	outer.late.rbox(frame, loc(e.x - 0.04, 4.85, 2.95), Vector3(0.70, 0.14, 4.40), 0.015)
	var st := _surf("paintedMetal", 1.4, Color(0.27, 0.13, 0.10), {"desat": 0.4})
	for part: Array in [[4.9, o.x, e.x], [11.0, o.x, 0.1], [15.6, o.x, e.x]]:
		k.box(st, loc(part[1], float(part[0]) + 0.13, UNDER - 0.32), Vector3(float(part[2]) - float(part[1]), 0.32, 0.26))
	# spaces for cars along the east wall
	var line := _surf("plaster", 3.0, Color(0.72, 0.60, 0.16), {"desat": 0.5, "grime": 1.0})
	var f := Garage.BAY
	for i in BAYS + 1:
		k.box(line, loc(o.x + 0.1, 0.55 + i * f.x + 0.05), Vector3(f.y - 0.4, 0.006, 0.10))
	for i in BAYS:
		var v := 0.55 + (i + 0.5) * f.x
		k.rbox(_surf("concrete", 2.4, Color(0.40, 0.40, 0.39)), loc(o.x + 0.48, v + 0.85), Vector3(0.16, 0.12, 1.7), 0.03)
		p.add_box(loc(o.x + 0.56, v, 0.08), Vector3(0.16, 0.12, 1.7))
		p.add_text(Transform3D(Basis(Vector3.UP, PI * 0.5), loc(o.x + 0.04, v, 2.35)), str(Garage.SPACES + i + 1), Color(0.78, 0.76, 0.70), 0.55, 1.0, "Oswald")
		p.add_text(Transform3D(Basis(Vector3.UP, PI * 0.5) * Basis(Vector3.RIGHT, -PI * 0.5), loc(o.x + 6.3, v, 0.045)), str(Garage.SPACES + i + 1), Color(0.72, 0.60, 0.16), 0.62, 1.0, "Oswald")
	# the stair, boxed in, and open at its foot
	var step := _surf("concrete", 2.0, Color(0.46, 0.45, 0.43))
	var board := _surf("brickPainted", 2.0, Color(0.36, 0.38, 0.37))
	paint.append(board)
	var top_ := HIGH - SLAB
	_steps(p, step, STAIR.position.x, STAIR.position.y + 0.65, STAIR.size.x, LOW, HIGH, 25, 0.25, true)
	_wall(p, board, Vector2(STAIR.end.x, STAIR.position.y - 0.12), STAIR.size.y + 0.24, false, 0.12, LOW, top_)
	_wall(p, board, Vector2(STAIR.position.x - 0.12, STAIR.position.y - 0.12), STAIR.size.y + 0.24, false, 0.12, LOW, top_)
	_wall(p, board, Vector2(SKIN, STAIR.position.y - 0.12), STAIR.size.x, true, 0.12, LOW, top_, [[0.18, 1.42, 0.0, 2.2]])
	_wall(p, board, Vector2(SKIN, STAIR.end.y), STAIR.size.x, true, 0.12, LOW, top_)
	# the shaft of the freight elevator, against the east wall: open towards the aisle
	var mesh := Place._wire()
	for q: Array in [[LIFT.position.x, LIFT.position.y, LIFT.size.x, 0.0], [LIFT.position.x, LIFT.end.y, LIFT.size.x, 0.0]]:
		_cage(p, mesh, loc(q[0], q[1]), loc(q[0] + q[2], q[1] + q[3]), UNDER - LOW)


var plug: Node3D                           # the piece of wall that goes when somebody digs behind it
func _plug(hip: Material, wall: Material) -> void:
	plug = Node3D.new()
	low.static_root.add_child(plug)
	var q := Kit.new()
	var u := X1 - Tunnel.X1
	for b: Array in [[hip, LOW, LOW + 1.25], [wall, LOW + 1.25, Tunnel.HEAD]]:
		q.box(b[0], loc(u, FLOOR.position.y + 0.02, b[1]), Vector3(Tunnel.X1 - Tunnel.X0, float(b[2]) - float(b[1]), 0.02))
	q.commit(plug, "plug", false)
	var b := StaticBody3D.new()
	b.collision_layer = 1
	b.collision_mask = 0
	UnderBuild.solid(b, loc(u - 0.1, FLOOR.position.y, 0.0), Vector3(Tunnel.X1 - Tunnel.X0 + 0.2, Tunnel.HEAD + 0.1, 0.5))
	add_child(b)
	plug.set_meta("body", b)


func cork(on: bool) -> void:
	plug.visible = on
	(plug.get_meta("body") as StaticBody3D).collision_layer = 1 if on else 0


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
	var boards := _surf("wood", 1.7, Color(0.62, 0.44, 0.28), {"grime": 0.35, "normal_power": 0.35})
	var under := _surf("concrete", 2.4, Color(0.34, 0.34, 0.33))
	var smooth := {"even": 0.85, "grime": 0.2, "normal_power": 0.1, "desat": 1.0}
	var wall := _surf("concrete", 3.0, Color(0.60, 0.53, 0.42), smooth)
	var cold := _surf("concrete", 3.0, Color(0.55, 0.53, 0.45), smooth)
	var panel := _surf("wood", 1.1, Color(0.30, 0.46, 0.38), {"grime": 0.25, "normal_power": 0.6, "desat": 1.0})
	trim = _surf("wood", 1.6, Color(0.30, 0.19, 0.12), {"grime": 0.2, "normal_power": 0.3})
	panels.append(panel)
	paint.append_array([wall, cold])
	floors.append(boards)
	var holes: Array[Rect2] = [Rect2(STAIR.position.x, STAIR.position.y + 0.6, STAIR.size.x, STAIR.size.y - 0.6), VOID]
	_slab(p, boards, under, Rect2(0.05, 0.05, WIDE - 0.1, DEEP - 0.1), HIGH, SLAB, holes)
	# the inside of the outer walls
	var gaps: Array = []
	for i in range(1, 6):
		gaps.append([_window_u(i) - 1.3 - SKIN, _window_u(i) + 1.3 - SKIN, 0.9, 2.65])
	var y1 := ROOF - 0.2
	_lined(p, wall, panel, Vector2(SKIN, SKIN), WIDE - SKIN * 2.0, true, gaps)
	var back: Array = [[3.0 - SKIN, 5.2 - SKIN, 0.85, 2.25]]
	for i in 5:
		var c := cell(i).get_center().x - SKIN
		back.append([c - 0.55, c + 0.55, 1.35, 2.25])
	_lined(p, cold, panel, Vector2(SKIN, DEEP - SKIN - 0.02), WIDE - SKIN * 2.0, true, back)
	for u: float in [SKIN, WIDE - SKIN - 0.02]:
		_lined(p, wall, panel, Vector2(u, SKIN), HOLD - SKIN, false, [])
		_lined(p, cold, panel, Vector2(u, HOLD), DEEP - HOLD - SKIN, false, [[17.75 - HOLD, 20.25 - HOLD, 0.0, 2.5]] if u < 1.0 else [])
	# the wall between the hideout and the rooms, with the way through beside the hole
	var t := 0.14
	_walls(p, wall, panel, Vector2(2.1, HOLD - t), WIDE - SKIN - 2.1, true, t, [[4.3, 5.5, 0.0, 2.2], [6.2, 10.4, 1.10, 2.45], [10.9, 12.3, 0.0, 2.3], [18.4, 25.6, 0.0, 3.34]])
	_pane(p, Vector2(8.3, HOLD - t * 0.5), 4.2, true, HIGH + 1.10, 1.35)
	# the office: its window looks down through the hole
	_walls(p, wall, panel, Vector2(2.0, 4.8), 5.2, false, t)
	_walls(p, wall, panel, Vector2(2.0, 4.8), 6.0, true, t, [[4.3, 5.5, 0.0, 2.2]])
	_walls(p, wall, panel, Vector2(VOID.position.x - t, 4.8), 5.2, false, t, [[0.9, 4.4, 0.95, 2.35]])
	_pane(p, Vector2(VOID.position.x - t * 0.5, 5.7), 3.5, false, HIGH + 0.95, 1.4)
	_rail(p, loc(VOID.position.x, VOID.position.y, HIGH), loc(VOID.end.x, VOID.position.y, HIGH))
	_rail(p, loc(VOID.end.x, VOID.position.y, HIGH), loc(VOID.end.x, VOID.end.y - t, HIGH))
	_rail(p, loc(STAIR.end.x + 0.05, HOLD, HIGH), loc(STAIR.end.x + 0.05, STAIR.end.y - 0.1, HIGH))
	_rail(p, loc(STAIR.end.x, STAIR.position.y + 0.6, HIGH), loc(SKIN, STAIR.position.y + 0.6, HIGH))
	# the armory, behind steel
	var steel := _surf("paintedMetal", 1.6, Color(0.24, 0.27, 0.28), {"desat": 0.7})
	_wall(p, steel, ARMORY.position - Vector2(t, 0), ARMORY.size.y, false, t, HIGH, y1, [[2.0, 3.2, 0.0, 2.2]])
	_wall(p, steel, ARMORY.position - Vector2(t, t), ARMORY.size.x + t * 2.0, true, t, HIGH, y1)
	_wall(p, steel, Vector2(ARMORY.end.x, ARMORY.position.y), ARMORY.size.y, false, t, HIGH, y1)
	# Nick's room, and the stair to the roof behind it
	_walls(p, wall, panel, Vector2(BEDROOM.position.x - t, SKIN), BEDROOM.size.y, false, t, [[3.4, 4.6, 0.0, 2.2]])
	_walls(p, wall, panel, Vector2(BEDROOM.position.x - t, UP.position.y - 0.12), BEDROOM.size.x + t, true, t)
	var step := _surf("wood", 1.6, Color(0.44, 0.31, 0.21), {"grime": 0.3})
	var w0 := UP.position.y - 0.01        # from wall to wall
	var w1 := UP.position.y + 1.42
	var foot := UP.position.x + 1.0
	var run := (LANDING - foot) / 20.0
	for i in 20:
		var y := lerpf(HIGH, ROOF, (i + 1) / 20.0)
		_block(p, step, foot + i * run, w0, run + 0.02, w1 - w0, HIGH if i < 7 else y - 0.24, y)
	_block(p, step, LANDING, w0, UP.end.x - LANDING, w1 - w0, ROOF - 0.24, ROOF) # flat, with the door on it
	_walls(p, wall, panel, Vector2(foot + run * 5.0, w1), UP.end.x - foot - run * 5.0, true, 0.10)
	_rail(p, loc(foot + 0.05, w1 - 0.03, HIGH), loc(foot + run * 5.0, w1 - 0.03, HIGH + 0.75), false)
	p.add_light(loc(25.6, 7.1, ROOF + 1.7), Color(1.0, 0.84, 0.62), 2.4, 5.5)
	# rooms along the corridor, seven steps wide each
	for i in 13:
		_cell_walls(p, cold, i)
	_walls(p, cold, panel, Vector2(2.2, 13.4), 23.7, true, 0.10)
	_walls(p, cold, panel, Vector2(8.1, CORRIDOR.y), DEEP - SKIN - CORRIDOR.y, false, 0.10)
	_walls(p, cold, panel, Vector2(SKIN, CORRIDOR.y), 7.8, true, 0.10, [[5.7, 6.9, 0.0, 2.2]])
	# the top of the elevator shaft over the new part, and the passage from it to the rooms
	var raw := _surf("brickDark", 2.0, Color(0.42, 0.38, 0.36))
	var s := LIFT
	var t2 := 0.12
	_block(p, raw, s.position.x - t2, s.position.y - t2, t2, s.size.y + t2 * 2.0, UNDER, 7.7)
	_block(p, raw, s.position.x, s.position.y - t2, s.size.x, t2, UNDER, 7.7)
	_block(p, raw, s.position.x, s.end.y, s.size.x, t2, UNDER, 7.7)
	_block(p, raw, s.position.x - t2, s.position.y - t2, s.size.x + t2 * 2.0, s.size.y + t2 * 2.0, 7.55, 7.7)
	_wall(p, raw, Vector2(s.end.x, s.position.y - t2), s.size.y + t2 * 2.0, false, t2, UNDER, 7.7, [[BRIDGE.x - s.position.y + t2, BRIDGE.y - s.position.y + t2, HIGH - UNDER, HIGH - UNDER + 2.5]])
	var from := s.end.x + t2
	_block(p, boards, from, BRIDGE.x, SKIN - from, BRIDGE.y - BRIDGE.x, HIGH - SLAB, HIGH)
	for v: float in [BRIDGE.x - t2, BRIDGE.y]:
		_block(p, panel, from, v, -from, t2, HIGH - SLAB, HIGH + PANEL)
		_block(p, cold, from, v, -from, t2, HIGH + PANEL, 7.2)
		_trims(p, Vector2(from, v), -from, true, t2, [], 0.02)
	_block(p, under, from, BRIDGE.x - t2, -from, BRIDGE.y - BRIDGE.x + t2 * 2.0, HIGH + 2.5, 7.2)


## A wall with wood on its lower part, paint above that, a rail between them and a board along the floor. Openings down to the floor get a frame.
const PANEL := 1.05


static func _part(holes: Array, lo: float, hi: float) -> Array:
	return holes.map(func(h: Array) -> Array: return [h[0], h[1], clampf(h[2], lo, hi) - lo, clampf(h[3], lo, hi) - lo])


func _walls(p: Place, m: Material, wood: Material, a: Vector2, long: float, along_u: bool, thick: float, holes: Array = []) -> void:
	var top_ := ROOF - 0.2 - HIGH
	_wall(p, wood, a, long, along_u, thick, HIGH, HIGH + PANEL, _part(holes, 0.0, PANEL))
	_wall(p, m, a, long, along_u, thick, HIGH + PANEL, HIGH + top_, _part(holes, PANEL, top_))
	_trims(p, a, long, along_u, thick, holes, 0.02)


func _lined(p: Place, m: Material, wood: Material, a: Vector2, long: float, along_u: bool, holes: Array = []) -> void:
	var top_ := ROOF - 0.2 - HIGH
	_lining(p, wood, a, long, along_u, HIGH, HIGH + PANEL, _part(holes, 0.0, PANEL))
	_lining(p, m, a, long, along_u, HIGH + PANEL, HIGH + top_, _part(holes, PANEL, top_))
	_trims(p, a, long, along_u, 0.02, holes, 0.02)


func _trims(p: Place, a: Vector2, long: float, along_u: bool, thick: float, holes: Array, out: float) -> void:
	for e: Array in [[0.0, 0.14, out], [PANEL - 0.03, 0.06, out * 1.6]]:
		var from := 0.0
		for h: Array in holes + [[long, long, 0.0, 9.0]]:
			if float(h[2]) > float(e[0]) + 0.02 or float(h[3]) < float(e[0]): # it passes under or over this one
				continue
			_strip(p, a, from, h[0], along_u, thick, float(e[2]), HIGH + float(e[0]), HIGH + float(e[0]) + float(e[1]))
			from = h[1]
	for h: Array in holes:
		if float(h[2]) > 0.0 or float(h[3]) > 3.0:
			continue
		for x: float in [float(h[0]) - 0.09, float(h[1])]:
			_strip(p, a, x, x + 0.09, along_u, thick, 0.035, HIGH, HIGH + float(h[3]) + 0.09)
		_strip(p, a, h[0], h[1], along_u, thick, 0.035, HIGH + float(h[3]), HIGH + float(h[3]) + 0.09)


func _strip(p: Place, a: Vector2, s0: float, s1: float, along_u: bool, thick: float, out: float, y0: float, y1: float) -> void:
	if along_u:
		_block(p, trim, a.x + s0, a.y - out, s1 - s0, thick + out * 2.0, y0, y1, false)
	else:
		_block(p, trim, a.x - out, a.y + s0, thick + out * 2.0, s1 - s0, y0, y1, false)


func _pane(p: Place, a: Vector2, long: float, along_u: bool, y: float, h: float) -> void:
	var c := loc(a.x + (long * 0.5 if along_u else 0.0), a.y + (0.0 if along_u else long * 0.5), y + h * 0.5)
	p.add_glass(c, Basis.IDENTITY if along_u else Basis(Vector3.UP, PI * 0.5), Vector2(long, h))
	p.add_box(c, Vector3(long if along_u else 0.06, h, 0.06 if along_u else long))


## Front and side of one room. The door itself is a WalkDoor with a barred hatch.
func _cell_walls(p: Place, m: Material, i: int) -> void:
	var r := cell(i)
	var v := r.position.y - 0.10 if i < 5 else r.end.y
	var mid := r.size.x * 0.5
	var w := panels[0]
	_walls(p, m, w, Vector2(r.position.x - 0.10, v), r.size.x + 0.10, true, 0.10, [[mid - 0.45, mid + 0.65, 0.0, 2.15]])
	if i < 4 or i in range(5, 13):
		_walls(p, m, w, Vector2(r.end.x, r.position.y), r.size.y, false, 0.10)
	elif i == 4:
		_walls(p, m, w, Vector2(r.end.x, r.position.y - 0.10), r.size.y + 0.10, false, 0.10)
	if i == 5:
		_walls(p, m, w, Vector2(r.position.x - 0.10, r.position.y), r.size.y + 0.1, false, 0.10)


# ---------------------------------------------------------------- the roof

func _roof() -> void:
	var tar := Mat.surf("roof", 3.0, Color(0.55, 0.55, 0.57))
	var under := _surf("wood", 2.4, Color(0.30, 0.27, 0.24), {"grime": 1.0})
	var hole := Rect2(UP.position.x + 1.7, UP.position.y, UP.size.x - 1.7, 1.42)
	# the ceiling belongs to the rooms, the tar to the roof
	var ceil_ := _surf("concrete", 3.0, Color(0.46, 0.42, 0.36), {"even": 0.6, "grime": 0.2, "normal_power": 0.2, "desat": 1.0})
	_slab(high, ceil_, ceil_, Rect2(0.05, 0.05, WIDE - 0.1, DEEP - 0.1), ROOF - 0.02, 0.18, [hole] as Array[Rect2])
	for v: float in [2.4, 5.2, 7.9, 12.0, 15.4, 19.0, 23.0]:
		high.late.box(trim, loc(SKIN, v + 0.10, ROOF - 0.42), Vector3(WIDE - SKIN * 2.0, 0.24, 0.20))
	var e0 := X1 - 40.0
	var e1 := LEFT - SKIN
	for q: Rect2 in [Rect2(e0, SKIN, e1 - e0, hole.position.y - SKIN), Rect2(e0, hole.end.y, e1 - e0, BACKS - hole.end.y), Rect2(e0, hole.position.y, hole.position.x - e0, hole.size.y), Rect2(hole.end.x, hole.position.y, e1 - hole.end.x, hole.size.y)]:
		if q.size.x > 0.01 and q.size.y > 0.01:
			outer.late.box(tar, loc(q.position.x, q.end.y, ROOF - 0.01), Vector3(q.size.x, 0.02, q.size.y), Color.WHITE, 4)
	# the hut over the stair
	var brick := Mat.surf("brickDark", 2.0, Color(0.56, 0.52, 0.50))
	var h := ROOF + 2.5
	_wall(outer, brick, Vector2(hole.position.x - 0.2, hole.position.y - 0.2), hole.size.x + 0.2 + SKIN, true, 0.2, ROOF, h)
	_wall(outer, brick, Vector2(hole.position.x - 0.2, hole.end.y), hole.size.x + 0.2 + SKIN, true, 0.2, ROOF, h, [[4.3, 5.5, 0.0, 2.15]])
	_wall(outer, brick, Vector2(hole.position.x - 0.2, hole.position.y), hole.size.y, false, 0.2, ROOF, h)
	_wall(outer, brick, Vector2(hole.end.x, hole.position.y - 0.2), hole.size.y + 0.4, false, SKIN, ROOF, h)
	_block(outer, tar, hole.position.x - 0.3, hole.position.y - 0.3, hole.size.x + 0.3 + SKIN, hole.size.y + 0.6, h, h + 0.14)
	# things that stand on roofs
	outer.add_water_tower(loc(8.0, 14.2, ROOF), 1.0)
	outer.add_box(loc(8.0, 14.2, ROOF + 1.5), Vector3(2.6, 3.0, 2.6))
	outer.add_ac(Transform3D(Basis(Vector3.UP, 0.3), loc(17.0, 14.5, ROOF)), true)
	for q: Vector2 in [Vector2(12, 11), Vector2(30, 6), Vector2(33, 14)]:
		outer.late.tube(Mat.surf("rust", 1.0, Color(0.4, 0.38, 0.36)), PackedVector3Array([loc(q.x, q.y, ROOF), loc(q.x, q.y, ROOF + 1.1)]), 0.09, 8, Color.WHITE, -1.0, true)
	# the ladder down to the yard
	var iron := Mat.surf("rust", 1.0, Color(0.30, 0.27, 0.25))
	for du: float in [-0.24, 0.24]:
		outer.late.tube(iron, PackedVector3Array([loc(LADDER + du, -0.18, 0.4), loc(LADDER + du, -0.18, ROOF + 1.75), loc(LADDER + du, 0.6, ROOF + 1.75), loc(LADDER + du, 0.6, ROOF)]), 0.022, 6)
	for i in 30:
		outer.late.tube(iron, PackedVector3Array([loc(LADDER - 0.24, -0.18, 0.55 + i * 0.30), loc(LADDER + 0.24, -0.18, 0.55 + i * 0.30)]), 0.014, 5)


# ---------------------------------------------------------------- doors and the elevator

func _doors() -> void:
	gate = RollDoor.new()
	gate.position = loc(GATE.x, GATE.y, 0.0)
	gate.rotation.y = PI * 0.5
	add_child(gate)
	gate.setup(4.24, 2.97)
	var steel := Color(0.20, 0.24, 0.25)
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
	k.box(Mat.surf("shutterRust", 1.0, Color(0.34, 0.32, 0.30), {"expose": 0.0}), loc(LIFT.position.x + 0.05, LIFT.end.y - 0.05, -0.05), Vector3(LIFT.size.x - 0.05, 0.05, LIFT.size.y - 0.1))
	k.commit(platform, "platform", false)
	lift_solid = StaticBody3D.new()
	lift_solid.collision_layer = 1
	lift_solid.collision_mask = 0
	var cs := CollisionShape3D.new()
	var b := BoxShape3D.new()
	b.size = Vector3(LIFT.size.x, 0.14, LIFT.size.y)
	cs.shape = b
	cs.position = loc(LIFT.get_center().x, LIFT.get_center().y, -0.07)
	lift_solid.add_child(cs)
	platform.add_child(lift_solid)
	platform.position.y = HIGH
	# a folding gate across its opening upstairs
	fence = Node3D.new()
	add_child(fence)
	var q := Kit.new()
	for i in 14:
		q.tube(Props.steel(Color(0.30, 0.31, 0.32)), PackedVector3Array([loc(LIFT.end.x + 0.06, 17.8 + i * 0.184, HIGH), loc(LIFT.end.x + 0.06, 17.8 + i * 0.184, HIGH + 1.5)]), 0.011, 5)
	for y: float in [0.12, 0.75, 1.48]:
		q.box(Props.steel(Color(0.30, 0.31, 0.32)), loc(LIFT.end.x + 0.04, 20.25, HIGH + y), Vector3(0.04, 0.03, 2.5))
	q.commit(fence, "fence", false)
	var fb := StaticBody3D.new()
	fb.collision_layer = 1
	fb.collision_mask = 0
	fence_solid = CollisionShape3D.new()
	var fs := BoxShape3D.new()
	fs.size = Vector3(0.10, 2.2, 2.5)
	fence_solid.shape = fs
	fence_solid.position = loc(LIFT.end.x + 0.06, 19.0, HIGH + 1.1)
	fb.add_child(fence_solid)
	fence.add_child(fb)


func shut_fence(on: bool) -> void:
	fence.visible = on
	fence_solid.disabled = not on




## yaw: which way the door faces the one who comes in; 0 looks towards the street.
func _door(name_: String, c: Vector2, y: float, yaw: float, wide: float, tall: float, color: Color, lamp: bool, hatch := false) -> void:
	var d := WalkDoor.new()
	d.name = name_
	d.position = loc(c.x, c.y, y)
	d.rotation.y = yaw
	add_child(d)
	d.setup(name_, wide, tall, color, lamp, hatch)
	doors[name_] = d
