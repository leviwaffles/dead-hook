class_name City extends Place
## A city of 13 x 13 blocks, about 1.7 by 1 km. The story block and its two neighbours are built by hand; every other block is
## one of thirteen block types that slide into place around the player. The outer streets end in road closures, and more city
## stands behind them, so the map never runs out into nothing.
const BX := 60.; const BZ := 34.; const RW := 12.; const SW := 4.  # inner kerb line, road width, sidewalk width
const CX := BX + RW * .5; const CZ := BZ + RW * .5                  # street centre lines around the story block
const PX := 132.; const PZ := 80.                                   # block spacing
const EDGE := 6                                                      # blocks each way from the story block that can be reached
const EX := CX + PX * EDGE; const EZ := CZ + PZ * EDGE              # centre lines of the outermost streets
## The ground under every street. It lies still: it used to move along with the player and end 450 m from them, and whatever was further away fell.
const FLOOR := Rect2(-EX - 420., -EZ - 420., EX * 2. + 840., EZ + 420. + Waterfront.QUAY)
const NX := 2; const NZ := 3                                        # blocks kept loaded each way
const AVENUES := ["PIKE ST", "ORCHARD AV", "LUDLOW AV", "CLINTON AV", "BAYARD AV", "DOYER AV", "TILLARY AV", "SUTTER AV", "RIDGE AV", "COLUMBIA AV", "MARKET AV", "HARLAN AV"]
var signals := {}; var signal_time := 0.; var spots := {}; var payphone_pos := Vector3.ZERO; var payphone: Node3D; var payphone_box: CollisionShape3D
var cells := {}; var pool := {}; var makers: Array[Block] = []; var tiles := {}; var spare_tiles: Array[Node3D] = []; var here := Vector2i(9999, 9999); var skyline: MeshInstance3D; var floor_body: StaticBody3D
var roaming: Array[ReflectionProbe] = []; var probe_at := {}; var probe_cd := 0.

static func avenue_x(x: float) -> float: return CX + PX * roundf((x - CX) / PX)
static func street_z(z: float) -> float: return CZ + PZ * roundf((z - CZ) / PZ)
static func cell_of(p: Vector3) -> Vector2i: return Vector2i(roundi(p.x / PX), roundi(p.z / PZ))
static func cell_pos(c: Vector2i) -> Vector3: return Vector3(c.x * PX, 0, c.y * PZ)
## True for places the player can get to.
static func inside(p: Vector3, slack := 8.) -> bool: return absf(p.x) < EX + slack and absf(p.z) < EZ + slack
static func held(p: Vector3) -> Vector3: return Vector3(clampf(p.x, -EX, EX), p.y, clampf(p.z, -EZ, EZ))
static func by_hand(c: Vector2i) -> bool: return c.x == 0 and absi(c.y) <= 1
static func street_name(j: int) -> String: return "MERCER ST" if j == 0 else "W %d ST" % posmod(93 - j, 200)

func build() -> void:
	open_site(1993); _signal_mats(); _floor(); _ground(); _inner(); _outer(); _street_lamps(); _furniture(); _scaffold(Vector3(-36, KERB, -51.6 + .1), 21.); _subway(); _wires(); _skyline(); _flush(); _probes()
	warehouse = Warehouse.new(); add_child(warehouse); warehouse.build()
	for d in drips: static_root.add_child(Weather.make_drip(d))
	for s in steam_spots: static_root.add_child(Weather.make_steam(s, 1.))
	for i in Block.ALL: var b := Block.new(); add_child(b); b.make(i); makers.append(b); remove_child(b)
	for m in makers: pool[m.kind] = []; for i in 3 if m.kind < Block.KINDS else 1: var n: Node3D = m.copy(); n.visible = false; add_child(n); n.position = Vector3(0, -400, 0); pool[m.kind].append(n)
	_closures(); pier = Waterfront.new(); add_child(pier); pier.build(); stream(Vector3.ZERO)

## Which block type stands where: a lattice, so equal blocks are never neighbours, with some turned round.
static func kind_at(c: Vector2i) -> int:
	if absi(c.x) > EDGE or absi(c.y) > EDGE: return [0, 2, 3, 10, 11, 12, 1][posmod(c.x * 3 + c.y * 2, 7)] # beyond the closures: unbroken fronts
	return 13 if c == Halls.STATION else 14 if c == Halls.BANK else 15 if c == Derby.CELL else posmod(c.x * 5 + c.y * 3, Block.KINDS)

func stream(p: Vector3) -> void:
	if skyline: skyline.position = Vector3(p.x, 0, p.z)
	var c := cell_of(p); if c == here: return
	if here.x != 9999 and absf(p.x / PX - here.x) < .56 and absf(p.z / PZ - here.y) < .56: return # no flapping on the line
	here = c
	for k: Vector2i in cells.keys():
		if absi(k.x - c.x) > NX or absi(k.y - c.y) > NZ:
			var e: Dictionary = cells[k]; e.node.visible = false; Dumpster.empty(e.node); Junk.restore(e.node); if Under.up_and_running(): Under.me.lifted(e.node)
			if not pool.has(e.kind): pool[e.kind] = []
			pool[e.kind].append(e.node); cells.erase(k)
	for k: Vector2i in tiles.keys(): if absi(k.x - c.x) > NX or absi(k.y - c.y) > NZ: spare_tiles.append(tiles[k]); tiles.erase(k)
	for i in range(c.x - NX, c.x + NX + 1): for j in range(c.y - NZ, c.y + NZ + 1):
		var k := Vector2i(i, j)
		if k.y > EDGE: continue # the water
		if not tiles.has(k): _lay_tile(k)
		if not by_hand(k) and not cells.has(k): _lay_block(k)

func _lay_block(k: Vector2i) -> void:
	var kind := kind_at(k); var n: Node3D
	if pool.has(kind) and not pool[kind].is_empty(): n = pool[kind].pop_back()
	else: n = makers[kind].copy(); add_child(n)
	n.transform = Transform3D(Basis(Vector3.UP, PI if turned(k) else 0.), cell_pos(k)); n.visible = true
	cells[k] = {"node": n, "kind": kind, "fx": n.get_meta("fx")}
	if Under.up_and_running(): Under.me.laid(k, n)

func _lay_tile(k: Vector2i) -> void:
	Swing.beat()
	var n: Node3D
	if not spare_tiles.is_empty(): n = spare_tiles.pop_back()
	elif tile_maker == null: tile_maker = _make_tile(); n = tile_maker; add_child(n)
	else: n = tile_maker.duplicate(); add_child(n)
	n.position = cell_pos(k); tiles[k] = n
	for l: Node in n.get_node("names").get_children(): (l as Label3D).text = AVENUES[posmod(k.x, AVENUES.size())] if l.name.begins_with("av") else street_name(k.y)

## Parking places of a loaded block, in world space.
func parking_in(k: Vector2i) -> Array[Transform3D]:
	if k == Vector2i.ZERO: return parking
	var out: Array[Transform3D] = []; if not cells.has(k): return out
	for t in makers[cells[k].kind].parking: var w: Transform3D = cells[k].node.transform * t; if inside(w.origin, 5.): out.append(w)
	return out

func _floor() -> void:
	floor_body = StaticBody3D.new(); floor_body.collision_layer = 1; floor_body.collision_mask = 0; var cs := CollisionShape3D.new(); var b := BoxShape3D.new(); b.size = Vector3(FLOOR.size.x, 1, FLOOR.size.y); cs.shape = b; cs.position = Vector3(FLOOR.get_center().x, -.5, FLOOR.get_center().y); floor_body.add_child(cs); add_child(floor_body)

## Where the reachable streets end: barriers, a fence from wall to wall, signs and flashing lamps.
func _closures() -> void:
	var p := Place.new(); add_child(p); p.open_site(12); var late := p.late; var wh := Mat.surf("plaster", 2., Color(.70, .70, .68), {"desat": .9}); var org := Mat.surf("plaster", 2., Color(.80, .22, .03), {"desat": .3}); var lamp := StandardMaterial3D.new(); lamp.albedo_color = Color(.3, .14, .02); lamp.emission_enabled = true; lamp.emission = Color(1, .5, .06); lamp.emission_energy_multiplier = 9.
	for i in 7: p.add_model("concrete_road_barrier", Transform3D(Basis.IDENTITY, Vector3(-5. + i * 1.67, 0, 0)))
	for x: float in [-7.9, 7.9]: for z: float in [0., .7]: p.add_model("concrete_road_barrier", Transform3D(Basis.IDENTITY, Vector3(x, KERB, z)))
	p.add_fence(Vector3(-10, 0, 1.6), Vector3(10, 0, 1.6), 2.8)
	for x: float in [-3.4, 3.4]: # striped trestle boards either side of the sign
		for y: float in [1.05, 1.42]: for k in 8: late.box(org if k % 2 == 0 else wh, Vector3(x - 1.2 + k * .3, y, -.52), Vector3(.3, .2, .03))
		for lx: float in [-1.1, 1.1]: late.box(wh, Vector3(x + lx - .03, 0, -.49), Vector3(.06, 1.7, .05))
	var sign := StandardMaterial3D.new(); sign.albedo_color = Color(.34, .11, .012); sign.roughness = .45; sign.emission_enabled = true; sign.emission = Color(1, .36, .04); sign.emission_energy_multiplier = .55 # reflective sheeting
	late.box(sign, Vector3(-1.5, 1.25, 1.42), Vector3(3., 1.2, .05)); p.add_text(Transform3D(Basis(Vector3.UP, PI), Vector3(0, 2.05, 1.40)), "ROAD CLOSED", Color(.03, .03, .03), .5, 2.7, "Overpass"); p.add_text(Transform3D(Basis(Vector3.UP, PI), Vector3(0, 1.58, 1.40)), "FLOODING AHEAD", Color(.03, .03, .03), .32, 2.7, "Overpass")
	for x: float in [-4.5, -2.3, 2.3, 4.5]: late.lathe(lamp, Vector3(x, 1.68, -.5), PackedVector2Array([Vector2(.02, 0), Vector2(.11, .04), Vector2(.12, .16), Vector2(.07, .25), Vector2(0, .27)]), 12)
	p.add_light(Vector3(0, 2.1, -1.2), Color(1, .5, .1), 5., 13.); p.add_box(Vector3(0, 1, 0), Vector3(20, 2, .7)); p.add_box(Vector3(0, 6, 1.6), Vector3(20.4, 12, .4)); p._flush()
	for n in p.static_root.get_children(): if n is GeometryInstance3D: n.visibility_range_end = 170.
	var sr := p.static_root; var ph := p.phys; p.remove_child(sr); p.remove_child(ph); var one := Node3D.new(); one.add_child(sr); one.add_child(ph); p.queue_free(); closure_mat = lamp
	var put := func(at: Vector3, yaw: float) -> void:
		var n: Node3D = one.duplicate(); n.transform = Transform3D(Basis(Vector3.UP, yaw), at); add_child(n); closure_lights.append(n.get_child(0).get_children().filter(func(q): return q is OmniLight3D)[0])
	for i in range(-EDGE - 1, EDGE + 1):
		for s: float in [-1., 1.]: put.call(Vector3(s * (EX + 15.), 0, CZ + i * PZ), PI / 2 * s)
		put.call(Vector3(CX + i * PX, 0, -EZ - 15.), PI) # the other end is the harbor
	one.free()
var pier: Waterfront
var closure_mat: StandardMaterial3D; var closure_lights: Array[OmniLight3D] = []

# ---- one tile of road: the avenue east of a block, the street south of it, and their crossing --------------------
var tile_maker: Node3D
func _make_tile() -> Node3D:
	var p := Place.new(); add_child(p); p.open_site(7); var k := Kit.new(); var g := Mat.ground(); var prof := [[0., 1., 1.], [.5, .85, 1.], [1.3, .2, 1.], [2.9, 0., .3], [3.6, 0., 1.], [4.9, 0., .3], [6., .0, 1.], [7.1, 0., .3], [8.4, 0., 1.], [9.1, 0., .3], [10.7, .2, 1.], [11.5, .85, 1.], [12., 1., 1.]]
	p._strip(k, g, Vector2(-BX, BZ), Vector2(BX, BZ), prof, true); p._strip(k, g, Vector2(BX, -BZ), Vector2(BX, BZ), prof, false); p._strip(k, g, Vector2(BX, BZ), Vector2(BX + RW, BZ), [[0., .1, 1.], [6., 0., 1.], [12., .1, 1.]], true)
	var yl := Mat.ground(true, Color(.80, .50, .08)); var wh := Mat.ground(true, Color(.80, .79, .74)); var F := Color(0, 1, 0)
	var pq := func(m: Material, x0: float, z0: float, x1: float, z1: float) -> void: k.quad(m, Vector3(x0, .006, z1), Vector3(x1, .006, z1), Vector3(x1, .006, z0), Vector3(x0, .006, z0), F)
	for off: float in [-.16, .08]: pq.call(yl, -BX + 5, CZ + off, BX - 5, CZ + off + .1); pq.call(yl, CX + off, -BZ + 5, CX + off + .1, BZ - 5)
	for i in 11:
		var o := -5.4 + i * 1.02
		pq.call(wh, CX + o, CZ - 9.6, CX + o + .5, CZ - 6.8); pq.call(wh, CX - 9.6, CZ + o, CX - 6.8, CZ + o + .5)
		pq.call(wh, CX + o, -CZ + 6.8, CX + o + .5, -CZ + 9.6); pq.call(wh, -CX + 6.8, CZ + o, -CX + 9.6, CZ + o + .5)
	pq.call(wh, CX - 5.6, CZ - 10.8, CX + 5.6, CZ - 10.4); pq.call(wh, CX - 10.8, CZ - 5.6, CX - 10.4, CZ + 5.6); pq.call(wh, CX - 5.6, -CZ + 10.4, CX + 5.6, -CZ + 10.8); pq.call(wh, -CX + 10.4, CZ - 5.6, -CX + 10.8, CZ + 5.6)
	k.commit(p.static_root, "road", false)
	for m: Vector3 in [Vector3(-30, .008, 41.6), Vector3(14, .008, 38.4), Vector3(66.5, .008, 12)]: p.add_model("water_manhole_cover", Transform3D(Basis(Vector3.UP, m.x), m))
	p.static_root.add_child(Weather.make_steam(Vector3(66.5, .05, 12), 1.)); _signal_post(p); p._flush()
	var out := Node3D.new(); var sr := p.static_root; var ph := p.phys; p.remove_child(sr); p.remove_child(ph); out.add_child(sr); out.add_child(ph); p.queue_free()
	var names := Node3D.new(); names.name = "names"; out.add_child(names); var sp := Vector3(CX + 7.2, 0, CZ + 7.2); var i := 0
	for d in [["av", Vector3(.0, 4.3, .5), -PI / 2], ["av", Vector3(.045, 4.3, .5), PI / 2], ["st", Vector3(-.5, 4.0, .045), 0.], ["st", Vector3(-.5, 4.0, .0), PI]]:
		var l := Label3D.new(); l.name = "%s%d" % [d[0], i]; i += 1; l.font = font("Overpass"); l.font_size = 48; l.pixel_size = .0032; l.outline_size = 0; l.shaded = true; l.double_sided = false; l.modulate = Color(.85, .85, .8); l.alpha_cut = Label3D.ALPHA_CUT_OPAQUE_PREPASS; l.position = sp + d[1]; l.rotation.y = d[2]; l.visibility_range_end = 45; names.add_child(l)
	return out

func _signal_mats() -> void:
	for g in 2: signals[g] = []; for c in [Color(1, .06, .03), Color(1, .55, .05), Color(.10, 1, .55)]: var m := StandardMaterial3D.new(); m.albedo_color = c * .12; m.emission_enabled = true; m.emission = c; signals[g].append(m)

func _signal_post(pl: Place) -> void:
	var late: Kit = pl.late; var c := Vector3(CX, 0, CZ); var ym := Mat.surf("paintedMetal", 1.2, Color(.85, .70, .22), {"desat": .75}); var pm := Mat.surf("greenMetal", 1.2, Color(.30, .33, .32), {"desat": .8})
	for q in 2:
		var p := c + (Vector3(7.2, KERB, 7.2) if q == 0 else Vector3(-7.2, KERB, -7.2)); var d := (Vector3(-1, 0, 0) if q == 0 else Vector3(1, 0, 0)); var g := 0
		late.tube(pm, PackedVector3Array([p, p + Vector3(0, 5.6, 0)]), .09, 10, Color.WHITE, .07); late.tube(pm, PackedVector3Array([p + Vector3(0, 5.2, 0), p + d * 2.2 + Vector3(0, 5.75, 0), p + d * 5. + Vector3(0, 5.8, 0)]), .05, 8); pl.add_box(p + Vector3(0, 2, 0), Vector3(.25, 4, .25))
		for h in [[p + d * 4.8 + Vector3(0, 5.2, 0), Vector3(0, 0, 1), 0], [p + d * 4.8 + Vector3(0, 5.2, 0), Vector3(0, 0, -1), 0], [p + Vector3(0, 3.4, 0) + d * .25, Vector3(1, 0, 0), 1], [p + Vector3(0, 3.4, 0) + d * .25, Vector3(-1, 0, 0), 1]]:
			g = h[2]; var n: Vector3 = h[1]; Props.signal_head(late, Transform3D(Basis(Vector3.UP.cross(n), Vector3.UP, n), h[0]), ym, signals[g])
		late.xf = Transform3D.IDENTITY
	var sp := c + Vector3(7.2, 0, 7.2); var gs := Mat.surf("plaster", 3., Color(.02, .20, .10), {"desat": 1., "grime": .2}); late.cbox(gs, sp + Vector3(.02, 4.3, .5), Vector3(.03, .24, 1.)); late.cbox(gs, sp + Vector3(-.5, 4.0, .02), Vector3(1., .24, .03))

## 0 = north-south has green
func signal_state(axis_ns: bool) -> int: # 0 red 1 amber 2 green
	var t := fmod(signal_time, 26.); var ns := 2 if t < 10. else (1 if t < 12.5 else 0); var ew := 2 if t >= 13. and t < 23. else (1 if t >= 23. and t < 25.5 else 0); return ns if axis_ns else ew

# ---- the story block ------------------------------------------------------------------------------------------
func _ground() -> void:
	var k := Kit.new(); var g := Mat.ground()
	for r: Rect2 in [Rect2(-BX, 30, 56, SW), Rect2(4, 30, 56, SW - 0.), Rect2(-BX, -34, 56, SW), Rect2(4, -34, 56, SW), Rect2(-BX, -30, SW, 60), Rect2(56, -30, SW, 60)]: _slab(k, r)
	for r: Rect2 in [Rect2(-60, 46, 78, 4), Rect2(23.2, 46, 36.8, 4), Rect2(18, 46, 5.2, 1.2), Rect2(18, 48.9, 5.2, 1.1)]: _slab(k, r) # south pavement with the subway stair cut out
	_slab(k, Rect2(-60, -50, 120, 4)); for s: float in [-1., 1.]:
		var z0 := 50. if s > 0 else -110.; _slab(k, Rect2(-60, z0, 4, 60)); _slab(k, Rect2(56, z0, 4, 60)); _slab(k, Rect2(-60, 110. if s > 0 else -114., 120, 4))
	k.quad(Mat.surf("concreteDirty", 3., Color(.42, .41, .40)), Vector3(-4, .02, 30), Vector3(4, .02, 30), Vector3(4, .02, -30), Vector3(-4, .02, -30)); k.quad(g, Vector3(-4, .012, 34), Vector3(4, .012, 34), Vector3(4, .012, 30), Vector3(-4, .012, 30), Color(.2, 1, 0)); k.quad(g, Vector3(-4, .012, -30), Vector3(4, .012, -30), Vector3(4, .012, -34), Vector3(-4, .012, -34), Color(.2, 1, 0)); k.quad(g, Vector3(4, .02, -4), Vector3(30, .02, -4), Vector3(30, .02, -30), Vector3(4, .02, -30), Color(.1, 1, 0)); k.quad(g, Vector3(14, .16, -30), Vector3(22, .16, -30), Vector3(22, .02, -34), Vector3(14, .02, -34), Color(.1, 1, 0))
	k.commit(static_root, "ground", false)

func _inner() -> void:
	var S := "street"; var A := "alley"; var N := ""
	_b(-56, 14, -44, 30, 5, [S, N, N, S], {0: {"type": "diner", "glass": [.45, 11.55], "door": 10.2, "sign": "BLUE COMET DINER", "color": Color(.16, .55, 1.), "light": Color(1, .86, .66), "energy": 7.}, 3: {"type": "diner", "glass": [5.75, 15.55], "light": Color(1, .86, .66), "sign": "OPEN ALL NIGHT", "color": Color(1, .22, .16)}})
	_b(-44, 14, -34, 30, 6, [S, N, N, N], {0: {"type": "clothes", "glass": [.45, 9.55], "door": .65, "sign": "DRY GOODS & WORKWEAR", "style": "painted", "color": Color(.86, .74, .48), "awning": true}}); _b(-34, 14, -24, 30, 5, [S, N, N, N], {0: {"type": "liquor", "sign": "LUCKY 9 LIQUOR", "color": Color(1, .16, .10), "light": Color(1, .92, .75), "flicker": true}}); _b(-24, 14, -14, 30, 6, [S, N, N, N], {0: {"type": "stoop"}}); _b(-14, 14, -4, 30, 5, [S, N, A, N], {0: {"type": "pawn", "glass": [.45, 9.55], "door": 8.2, "sign": "PAWN · LOANS · GOLD", "style": "box", "color": Color(.95, .72, .12), "light": Color(.85, .95, 1.), "energy": 3.}})
	_b(4, 14, 16, 30, 5, [S, N, N, A], {0: {"type": "deli", "sign": "ORLO'S DELI GROCERY", "style": "box", "color": Color(.92, .90, .78), "awning": true, "light": Color(.86, .96, 1.), "energy": 6.}}); _b(16, 14, 26, 30, 6, [S, N, N, N], {0: {"type": "shutter"}}); _b(26, 14, 36, 30, 5, [S, N, N, N], {0: {"type": "bar", "glass": [.45, 9.55], "door": .65, "sign": "THE ROOKERY", "color": Color(1, .10, .32), "font": "Monoton", "light": Color(1, .45, .22), "energy": 3., "wall": Color(.4, .25, .18)}}); _b(36, 14, 46, 30, 6, [S, N, N, N], {0: {"type": "shutter"}}); _b(46, 14, 56, 30, 5, [S, N, S, N], {0: {"type": "laundry", "glass": [.45, 9.55], "door": .65, "sign": "SUDS-O-MAT 24 HR", "color": Color(.25, 1, .75), "light": Color(.8, .95, 1.), "energy": 6.}, 2: {"type": "shutter"}})
	_b(-56, -30, -44, -14, 5, [N, S, N, S]); _b(-44, -30, -32, -14, 6, [N, S, N, N], {1: {"type": "laundry", "sign": "CHECKS CASHED", "style": "box", "color": Color(.95, .85, .2), "flicker": true, "energy": 3.}}); _b(-32, -30, -20, -14, 4, [N, S, N, N]); _b(-20, -30, -4, -14, 5, [N, S, A, N]); _b(30, -30, 42, -14, 5, [N, S, N, A]); _b(42, -30, 56, -14, 6, [N, S, S, N], {1: {"type": "deli", "sign": "NIGHT OWL NEWS", "color": Color(1, .6, .1), "light": Color(1, .88, .7)}})
	_b(-56, -14, -40, 0, 5, [N, N, N, S]); _b(-56, 0, -40, 14, 4, [N, N, N, S], {3: {"type": "shutter"}}); _b(40, -14, 56, 0, 4, [N, N, S, N]); _b(40, 0, 56, 14, 5, [N, N, S, N], {2: {"type": "stoop"}})
	_b(-40, -14, -4, 14, 3, [N, N, A, N]); _b(4, -4, 40, 14, 1, [N, A, N, A], {"loft": true, "gate": [40. - Garage.DOOR.x - 2.1, 40. - Garage.DOOR.x + 2.1, Garage.TALL - .02, 40. - Garage.SIDE - .6, 40. - Garage.SIDE + .6, 2.2]})
	# vertical hotel sign and the chop-shop door in the alley
	_blade(Vector3(-24.4, 9.5, 30.1), "HOTEL", Color(1, .18, .10)); spots.chop = Vector3(-2.4, 0, 2.); var gm := Mat.surf("shutterRust", 1.8, Color(.40, .36, .33), {"metal": .4, "grime": 1.}); late.box(gm, Vector3(-4, 0, -.2), Vector3(.10, 3.2, 4.4), Color.WHITE, 1); var fr := Mat.surf("paintedMetal", 1.5, Color(.35, .33, .3), {"desat": .6}); late.box(fr, Vector3(-4, 0, -.4), Vector3(.22, 3.4, .2)); late.box(fr, Vector3(-4, 0, 4.2), Vector3(.22, 3.4, .2)); late.box(fr, Vector3(-4, 3.2, -.4), Vector3(.22, .25, 4.8)); add_text(Transform3D(Basis(Vector3.UP, PI / 2), Vector3(-3.78, 3.85, 2.)), "DELANCEY AUTO GLASS", Color(.62, .60, .52), .34, 4.4, "Oswald"); add_light(Vector3(-2.9, 3.6, 2.), Color(1, .55, .22), 3.5, 9., "")
	# tow yard
	_alley_clutter()
	_yard_flood(Vector3(28.6, 0, -27.6), Vector3(16, 0, -14))
	# the alley: a cold security light at each mouth and a sodium one over the chop shop, so its depth reads
	add_light(Vector3(-3.2, 5.6, 25.5), Color(.62, .80, 1.), 6.5, 15., "")
	add_light(Vector3(3.2, 5.6, -24.), Color(.62, .80, 1.), 5.5, 15., "hum")
	add_light(Vector3(2.6, 5.2, 9.), Color(1, .62, .28), 6., 14., "")
	late.xf = Transform3D(Basis(Vector3.UP, PI), Vector3(13, 0, -4.02)); late.box(Mat.surf("corrugated", 2., Color(.42, .44, .42)), Vector3(-5, 0, 0), Vector3(9, 3.4, 3.4), Color.WHITE, 16); _office(); late.xf = Transform3D.IDENTITY; add_box(Vector3(13.5, 1.7, -5.7), Vector3(9, 3.4, 3.4)); add_box(Vector3(10.5, .07, -7.82), Vector3(1.4, .14, .8)); add_neon(Transform3D(Basis(Vector3.UP, PI), Vector3(13.5, 2.95, -7.52)), "KESSLER TOWING", Color(1, .45, .08), .5, 6.4, "Tilt", true); add_window(Transform3D(Basis(Vector3.UP, PI), Vector3(15.5, 1.7, -7.45)), .31, 1.2); spots.yard = Vector3(17, 0, -16)
	add_fence(Vector3(4.1, 0, -30), Vector3(14, 0, -30)); add_fence(Vector3(22, 0, -30), Vector3(29.9, 0, -30)); _blade(Vector3(29.9, 5.2, -30.1), "TOWING", Color(1, .5, .1), -1.)
	_garage_door(); Rooms.shells(self); rooms = Rooms.new(); add_child(rooms)
	_scrap_corner()
	add_light(Vector3(17, 6.2, -9), Color(1, .72, .42), 7., 17., "")
var garage_door: RollDoor; var warehouse: Warehouse; var side_door: WalkDoor; var rooms: Rooms
## The garage in the yard's south wall: a wide roller door in a steel frame, a lamp and a sign over it.
func _garage_door() -> void:
	var k := late; var fr := Mat.surf("paintedMetal", 1.5, Color(.33, .33, .31), {"desat": .7}); var x := Garage.DOOR.x
	garage_door = RollDoor.new(); garage_door.position = Vector3(x, 0, -3.80); add_child(garage_door); garage_door.setup(4.24, Garage.TALL); garage_door.add_lever(Vector3(Garage.LEVER.x - x, 1.25, .115)); _garage_hall()
	side_door = WalkDoor.new(); side_door.position = Vector3(Garage.SIDE, .03, -3.86); add_child(side_door); side_door.setup("garage", 1.20, 2.16, Color(.30, .31, .28), true, false); side_door.rotation.y = PI
	for sx: float in [-2.28, 2.08]: k.rbox(fr, Vector3(x + sx, .02, -4.24), Vector3(.20, Garage.TALL + .1, .22), .015)
	k.rbox(fr, Vector3(x - 2.28, Garage.TALL - .02, -4.32), Vector3(4.56, .28, .30), .02); k.rbox(Mat.surf("concrete", 1.5, Color(.5, .5, .48)), Vector3(x - 2.4, .02, -4.5), Vector3(4.8, .03, .5), .01)
	add_text(Transform3D(Basis(Vector3.UP, PI), Vector3(x, 4.86, -4.10)), "GARAGE", Color(.72, .62, .40), .36, 3.4, "Oswald")
	k.rbox(fr, Vector3(x - .14, 5.24, -4.55), Vector3(.28, .10, .42), .02); k.quad(Mat.emissive(Color(1, .80, .52), 7.), Vector3(x - .1, 5.23, -4.52), Vector3(x + .1, 5.23, -4.52), Vector3(x + .1, 5.23, -4.2), Vector3(x - .1, 5.23, -4.2)); add_light(Vector3(x, 4.9, -5.0), Color(1, .80, .52), 5., 9.)
## Behind the door: a concrete hall with sixteen numbered spaces round an open floor, a bench, a lift post or two of clutter, and tube lights.
func _garage_hall() -> void:
	var k := late; var r := Garage.HALL; var x0 := r.position.x; var x1 := r.end.x; var z0 := r.position.y; var z1 := r.end.y; var h := Garage.CEIL; var W := Color.WHITE
	var br := Mat.surf("brickPainted", 2., Color(.50, .52, .52)); var lowr := Mat.surf("brickPainted", 2., Color(.16, .26, .27)); var fl := Mat.surf("concreteDirty", 3.2, Color(.40, .40, .40)); var con := Mat.surf("concrete", 2.4, Color(.40, .40, .39)); var st := Mat.surf("paintedMetal", 1.4, Color(.30, .32, .33), {"desat": .8}); var gx := [Garage.DOOR.x - 2.1, Garage.DOOR.x + 2.1]
	k.quad(fl, Vector3(x0, .03, z1), Vector3(x1, .03, z1), Vector3(x1, .03, z0), Vector3(x0, .03, z0)); k.quad(fl, Vector3(gx[0], .031, z0), Vector3(gx[1], .031, z0), Vector3(gx[1], .031, -4.02), Vector3(gx[0], .031, -4.02)); var vo := Warehouse.world(Warehouse.VOID)
	for q: Rect2 in [Rect2(x0, z0, x1 - x0, vo.position.y - z0), Rect2(x0, vo.end.y, x1 - x0, z1 - vo.end.y), Rect2(x0, vo.position.y, vo.position.x - x0, vo.size.y), Rect2(vo.end.x, vo.position.y, x1 - vo.end.x, vo.size.y)]: k.quad(con, Vector3(q.position.x, h, q.position.y), Vector3(q.end.x, h, q.position.y), Vector3(q.end.x, h, q.end.y), Vector3(q.position.x, h, q.end.y)) # the office looks down through the hole
	for b: Array in [[lowr, 0., 1.25], [br, 1.25, h]]: # dark paint to the hip, light above
		k.quad(b[0], Vector3(x1, b[1], z1), Vector3(x0, b[1], z1), Vector3(x0, b[2], z1), Vector3(x1, b[2], z1)); k.quad(b[0], Vector3(x0, b[1], z1), Vector3(x0, b[1], z0), Vector3(x0, b[2], z0), Vector3(x0, b[2], z1));
		for q: Array in [[z0, Garage.PASS.position.y, 0.], [Garage.PASS.end.y, z1, 0.], [Garage.PASS.position.y, Garage.PASS.end.y, 2.97]]: if b[2] > q[2]: k.quad(b[0], Vector3(x1, maxf(b[1], q[2]), q[0]), Vector3(x1, maxf(b[1], q[2]), q[1]), Vector3(x1, b[2], q[1]), Vector3(x1, b[2], q[0]))
		for s: Array in [[x0, gx[0]], [gx[1], Garage.SIDE - .6], [Garage.SIDE + .6, x1]]: k.quad(b[0], Vector3(s[0], b[1], z0), Vector3(s[1], b[1], z0), Vector3(s[1], b[2], z0), Vector3(s[0], b[2], z0))
	k.quad(br, Vector3(Garage.SIDE - .6, 2.2, z0), Vector3(Garage.SIDE + .6, 2.2, z0), Vector3(Garage.SIDE + .6, h, z0), Vector3(Garage.SIDE - .6, h, z0)); k.quad(fl, Vector3(Garage.SIDE - .6, .031, z0), Vector3(Garage.SIDE + .6, .031, z0), Vector3(Garage.SIDE + .6, .031, -4.02), Vector3(Garage.SIDE - .6, .031, -4.02))
	k.quad(br, Vector3(gx[0], Garage.TALL - .02, z0), Vector3(gx[1], Garage.TALL - .02, z0), Vector3(gx[1], h, z0), Vector3(gx[0], h, z0))
	for i in 7:
		for q: Array in ([[z0, vo.position.y], [vo.end.y, z1]] if i == 5 else [[z0, z1]]): k.box(con, Vector3(x0 + 2.4 + i * 5.0, h - .08, q[0]), Vector3(.34, .08, float(q[1]) - float(q[0])), W, 63)
	k.box(con, Vector3(x0, h - .10, 10.70), Vector3(x1 - x0, .10, .44), W, 63)
	for i in 2: # two pillars carry the girder, striped to bumper height
		var q := Vector3([15.34, 28.66][i], 0, 10.92); k.rbox(con, q + Vector3(-.24, .03, -.24), Vector3(.48, h - .10, .48), .03); add_box(q + Vector3(0, h * .5, 0), Vector3(.5, h, .5))
		k.rbox(Mat.surf("plaster", 3., Color(.62, .46, .08), {"desat": .3, "grime": 1.}), q + Vector3(-.25, .25, -.25), Vector3(.50, .85, .50), .03)
	for sx: float in [gx[0] - .16, gx[1] + .02]: k.rbox(st, Vector3(sx, .03, z0 + .01), Vector3(.14, Garage.TALL - .02, .10), .012) # guides of the shutter
	k.rbox(st, Vector3(gx[0] - .2, Garage.TALL - .02, z0 + .01), Vector3(4.6, .22, .46), .04)
	var line := Mat.surf("plaster", 3., Color(.72, .60, .16), {"desat": .5, "grime": 1.}); var y := .036; var f := Garage.BAY
	for i in Garage.SPACES: # each laid out as seen from its own mouth
		var turn := Basis(Vector3.UP, Garage.bay_yaw(i)); var t := Transform3D(turn, Garage.bay(i)); var back := f.y * .5; k.xf = t
		for sx: float in [-.5, .5]:
			if sx < 0. or i in [Garage.BACK - 1, Garage.BACK + 2, Garage.BACK + 3, Garage.SPACES - 1]: k.quad(line, Vector3(sx * f.x - .05, y, back - .1), Vector3(sx * f.x + .05, y, back - .1), Vector3(sx * f.x + .05, y, -back), Vector3(sx * f.x - .05, y, -back))
		k.rbox(con, Vector3(-.85, .03, back - .55), Vector3(1.7, .12, .16), .03); k.xf = Transform3D.IDENTITY; add_box(t * Vector3(0, .08, back - .47), Vector3(1.7, .12, .16), Garage.bay_yaw(i)) # wheel stop
		add_text(t * Transform3D(Basis(Vector3.UP, PI) * Basis(Vector3.RIGHT, -PI * .5), Vector3(0, .045, .5 - back)), str(i + 1), Color(.72, .60, .16), .62, 1., "Oswald"); add_text(t * Transform3D(Basis(Vector3.UP, PI), Vector3(0, 2.35, back - .03)), str(i + 1), Color(.78, .76, .70), .55, 1., "Oswald")
	for i in 6:
		for q: float in [1.2, 7.6, 14.0, 20.2]:
			var p := Vector3(x0 + 3.4 + i * 5.7, h - .06, q); k.cbox(st, p + Vector3(0, .03, 0), Vector3(1.8, .06, .26)); k.cbox(Mat.emissive(Color(.86, .95, 1.), 8.), p, Vector3(1.7, .05, .12))
	for i in 3:
		for q: float in [3.6, 17.0]: add_light(Vector3(x0 + 5.9 + i * 11.7, 3.2, q), Color(.86, .94, 1.), 8.5, 14.5, "flicker" if i == 2 and q > 9. else "")
	# the bench, with a board of tools over it
	var wd := Mat.surf("wood", 1.4, Color(.42, .32, .22)); var b0 := Garage.BENCH.x - 3.2; k.rbox(wd, Vector3(b0, .86, z0 + .06), Vector3(6.4, .08, .78), .015); for i in 5: k.rbox(st, Vector3(b0 + .05 + i * 1.55, .03, z0 + .10), Vector3(.10, .83, .68), .012)
	k.rbox(st, Vector3(b0, .28, z0 + .12), Vector3(6.4, .04, .62), .01); add_box(Vector3(Garage.BENCH.x, .47, z0 + .45), Vector3(6.4, .94, .80)); k.rbox(wd, Vector3(b0 + .3, 1.30, z0 + .02), Vector3(5.8, 1.15, .04), .01); var tl := Props.steel(Color(.50, .51, .53))
	for i in 17: var tx := b0 + .6 + i * .32; var len := .22 + (i * 7 % 5) * .07; k.rbox(tl, Vector3(tx, 2.25 - len, z0 + .065), Vector3(.03, len, .02), .006); k.rbox([Props.red(), Props.yellow(), tl][i % 3], Vector3(tx - .015, 2.25 - len - .13, z0 + .06), Vector3(.06, .14, .035), .01)
	for q: Array in [[.5, .55, .30, .34], [1.5, .42, .26, .30], [4.6, .7, .22, .36]]: k.rbox(Props.red(), Vector3(b0 + q[0], .94, z0 + .2), Vector3(q[1], q[2], q[3]), .02)
	k.rbox(Mat.surf("rust", 1.2, Color(.40, .32, .28)), Vector3(b0 + 2.7, .94, z0 + .16), Vector3(.62, .40, .5), .05); k.rbox(tl, Vector3(b0 + 3.75, .94, z0 + .5), Vector3(.16, .20, .24), .02); k.rbox(tl, Vector3(b0 + 3.70, 1.06, z0 + .48), Vector3(.26, .08, .07), .01)
	k.cbox(Mat.emissive(Color(1, .84, .60), 7.), Vector3(Garage.BENCH.x, 2.72, z0 + .5), Vector3(1.4, .04, .14)); add_light(Vector3(Garage.BENCH.x, 2.4, z0 + .9), Color(1, .84, .60), 4., 6.)
	# tool chests, oil, tyres and shelves on the other side of the door
	for i in 2: k.rbox(Props.red() if i == 0 else Props.enamel(Color(.05, .10, .24)), Vector3(gx[1] + 2.4 + 1.2 + i * 1.15, .10, z0 + .1), Vector3(1.05, 1.18, .55), .025); for j in 5: k.rbox(tl, Vector3(gx[1] + 2.4 + 1.32 + i * 1.15, .24 + j * .21, z0 + .65), Vector3(.80, .025, .02), .006)
	add_box(Vector3(gx[1] + 2.4 + 2.3, .65, z0 + .38), Vector3(2.3, 1.3, .6)); for i in 3: k.lathe(Props.enamel([Color(.04, .12, .30), Color(.40, .05, .03), Color(.05, .24, .12)][i]), Vector3(gx[1] + 2.4 + 4.4 + i * .68, .03, z0 + .45), PackedVector2Array([Vector2(.29, 0), Vector2(.29, .28), Vector2(.305, .30), Vector2(.29, .32), Vector2(.29, .58), Vector2(.305, .60), Vector2(.29, .62), Vector2(.29, .88), Vector2(.27, .88), Vector2(.0, .86)]), 20)
	add_box(Vector3(gx[1] + 2.4 + 5.1, .45, z0 + .45), Vector3(2.0, .9, .62)); for i in 3: for j in 5 - i: add_model("old_tyre", Transform3D(Basis(Vector3.UP, i + j * 1.3) * Basis(Vector3.RIGHT, PI / 2), Vector3(gx[1] + 2.4 + 7.2 + i * .80, .13 + j * .19, z0 + .5)))
	add_box(Vector3(gx[1] + 2.4 + 8.0, .5, z0 + .5), Vector3(2.4, 1., .8)); add_model("hand_truck", Transform3D(Basis(Vector3.UP, -PI * .5), Vector3(x0 + .5, .03, -1.4)))
	var pr := ReflectionProbe.new(); pr.position = Vector3(r.get_center().x, 2.1, r.get_center().y); pr.size = Vector3(r.size.x + .4, 4.5, r.size.y + .3); pr.interior = true; pr.box_projection = true; pr.max_distance = 40.; pr.ambient_mode = ReflectionProbe.AMBIENT_COLOR; pr.ambient_color = Color(.55, .62, .70); pr.ambient_color_energy = .10; pr.update_mode = ReflectionProbe.UPDATE_ONCE; pr.blend_distance = .3; pr.cull_mask = 1; add_child(pr)
## East end of the tow yard: a container for parts, racks of salvaged panels, engines on pallets and tyres by the stack.
func _scrap_corner() -> void:
	var k := late; k.quad(Mat.ground(), Vector3(30, .02, -4), Vector3(40, .02, -4), Vector3(40, .02, -14), Vector3(30, .02, -14), Color(.1, 1, 0)); var box := Mat.surf("corrugated", 1.6, Color(.36, .13, .08), {"desat": .8, "grime": 1.}); var st := Props.steel(Color(.32, .32, .34)); var rust := Mat.surf("rust", 1.2, Color(.42, .30, .24)); var wood := Mat.surf("wood", 1.4, Color(.50, .40, .30))
	k.rbox(box, Vector3(33.6, .12, -13.8), Vector3(6.1, 2.5, 2.45), .03); for x: float in [33.55, 39.55]: for z: float in [-13.85, -11.5]: k.rbox(st, Vector3(x, .02, z), Vector3(.2, 2.66, .2), .02)
	for y: float in [.08, 2.55]: k.rbox(st, Vector3(33.6, y, -11.42), Vector3(6.1, .14, .12), .02)
	for z: float in [-13.2, -12.6, -12., -11.7]: k.tube(st, PackedVector3Array([Vector3(33.54, .2, z), Vector3(33.54, 2.5, z)]), .022, 6)
	add_box(Vector3(36.65, 1.35, -12.6), Vector3(6.2, 2.7, 2.6))
	for i in 5: var n := [6, 5, 7, 4, 6][i] as int; for j in n: add_model("old_tyre", Transform3D(Basis(Vector3.UP, i + j * 1.7) * Basis(Vector3.RIGHT, PI / 2), Vector3(39.2 - (i % 2) * .85, .11 + j * .19, -9.9 + i * .78)))
	add_box(Vector3(38.8, .7, -8.3), Vector3(1.7, 1.4, 4.2)) # panel rack along the south wall
	for x: float in [31., 33.4, 35.8]: k.rbox(st, Vector3(x, .02, -4.9), Vector3(.07, 2.1, .07), .01); k.rbox(st, Vector3(x, .02, -4.2), Vector3(.07, 2.1, .07), .01)
	for y: float in [.5, 1.4, 2.05]: k.rbox(st, Vector3(30.95, y, -4.92), Vector3(4.95, .05, .07), .01); k.rbox(st, Vector3(30.95, y, -4.2), Vector3(4.95, .05, .07), .01)
	var cols := [Color(.30, .03, .02), Color(.04, .08, .20), Color(.32, .31, .28), Color(.05, .05, .055), Color(.20, .15, .08), Color(.03, .12, .09)]
	for i in 12: k.xf = Transform3D(Basis(Vector3.BACK, .10 - (i % 3) * .07), Vector3(31.25 + (i % 6) * .74, .56 if i < 6 else 1.46, -4.85)); k.rbox(Mat.surf("paintedMetal", 1., cols[(i * 5) % 6] * 1.6, {"desat": .9, "grime": .8}), Vector3.ZERO, Vector3(.045, .78 if i < 6 else .56, .72), .018) # doors and hoods on edge
	k.xf = Transform3D.IDENTITY; add_box(Vector3(33.4, 1., -4.55), Vector3(5., 2., .8))
	for q: Vector3 in [Vector3(31.2, .02, -13.2), Vector3(31.4, .02, -11.2)]: # engines on pallets
		for i in 5: k.rbox(wood, q + Vector3(-.6, .10, -.5 + i * .22), Vector3(1.2, .03, .14), .006)
		for x: float in [-.6, -.05, .5]: k.rbox(wood, q + Vector3(x, 0, -.5), Vector3(.1, .10, 1.02), .006)
		k.rbox(rust, q + Vector3(-.3, .16, -.36), Vector3(.6, .42, .72), .05); for s: float in [-1., 1.]: k.xf = Transform3D(Basis(Vector3.BACK, s * -.7), q + Vector3(s * .16, .50, 0)); k.rbox(rust, Vector3(-.13, 0, -.34), Vector3(.26, .28, .68), .04)
		k.xf = Transform3D.IDENTITY; k.rbox(rust, q + Vector3(-.12, .68, -.2), Vector3(.24, .14, .4), .03); add_box(q + Vector3(0, .45, 0), Vector3(1.2, .9, 1.05))
	add_light(Vector3(34.5, 4.6, -8.2), Color(1, .78, .50), 13., 13.)
## Door, trim, roof edge, step and window frame that turn the yard's cabin from a box into an office. Drawn in the cabin's own frame.
func _office() -> void:
	var tr := Mat.surf("paintedMetal", 1.2, Color(.30, .33, .32), {"desat": .7}); var st := Props.steel(); var dr := Props.enamel(Color(.12, .17, .16), 1.); var k := late
	k.rbox(tr, Vector3(-5.15, 3.38, -.05), Vector3(9.3, .16, 3.65), .03); for x: float in [-5.04, 3.94]: k.rbox(tr, Vector3(x, 0, 3.33), Vector3(.10, 3.4, .10), .015)
	k.rbox(tr, Vector3(-5., 0, 3.36), Vector3(9., .16, .07), .015); k.rbox(tr, Vector3(1.94, .16, 3.38), Vector3(1.12, 2.22, .07), .015); k.rbox(dr, Vector3(2.0, .18, 3.41), Vector3(1., 2.12, .06), .015); k.rbox(tr, Vector3(2.14, 1.32, 3.465), Vector3(.72, .78, .015), .01); k.quad(Mat.emissive(Color(1, .72, .40), .16), Vector3(2.19, 1.37, 3.483), Vector3(2.81, 1.37, 3.483), Vector3(2.81, 2.05, 3.483), Vector3(2.19, 2.05, 3.483))
	k.rbox(tr, Vector3(2.485, 1.35, 3.478), Vector3(.03, .72, .012), .004); k.rbox(tr, Vector3(2.17, 1.70, 3.478), Vector3(.66, .03, .012), .004)
	k.tube(st, Props.bend([Vector3(2.88, 1.05, 3.47), Vector3(2.87, 1.06, 3.53), Vector3(2.76, 1.06, 3.53)], 3), .011, 6); k.rbox(Mat.surf("concrete", 1.5, Color(.55, .55, .53)), Vector3(1.8, 0, 3.4), Vector3(1.4, .14, .8), .02); for y: float in [.35, 1.15, 2.05]: k.tube(st, PackedVector3Array([Vector3(1.985, y, 3.47), Vector3(1.985, y + .11, 3.47)]), .014, 6)
	k.tube(tr, PackedVector3Array([Vector3(-4.8, 3.36, 3.5), Vector3(-4.8, .1, 3.5), Vector3(-4.8, .04, 3.66)]), .04, 8); k.rbox(tr, Vector3(-5.1, 3.30, 3.42), Vector3(9.2, .09, .12), .02) # gutter and downpipe
	k.rbox(tr, Vector3(-1.2, 1.1, 3.38), Vector3(1.4, .06, .14), .01)
## What can be done in a block, and who stands about there: in world space, also for blocks that aren't loaded.
func spots_in(k: Vector2i, what := "places") -> Array[Dictionary]:
	var out: Array[Dictionary] = []; if by_hand(k) or absi(k.x) > EDGE or absi(k.y) > EDGE: return out
	var t := Transform3D(Basis(Vector3.UP, PI if turned(k) else 0.), cell_pos(k))
	for e: Dictionary in makers[kind_at(k)].get(what):
		var c := e.duplicate(); c.cell = k; c.at = t * (e.at as Vector3)
		if e.has("to"): c.to = t * (e.to as Vector3)
		if e.has("yaw"): c.yaw = float(e.yaw) + (PI if turned(k) else 0.)
		out.append(c)
	return out
## Parking places of any block, loaded or not.
func parks_of(k: Vector2i) -> Array[Transform3D]:
	var out: Array[Transform3D] = []; var x := Transform3D(Basis(Vector3.UP, PI if turned(k) else 0.), cell_pos(k))
	for t in makers[kind_at(k)].parking: if inside((x * t).origin, 5.): out.append(x * t)
	return out
static func turned(k: Vector2i) -> bool: return posmod(k.x * 7 + k.y * 11 + k.x * k.y, 2) == 1

func _alley_clutter() -> void:
	var r := RandomNumberGenerator.new()
	r.seed = 91
	for q: Array in [["trashbag", -3.3, 27.6], ["trashbag", -2.7, 27.1], ["trashbag", -3.4, 26.6], ["cardboard_box_01", -2.9, 26.0], ["metal_trash_can", -3.4, 25.1], ["metal_trash_can", -3.3, 24.2], ["wooden_crate_01", -3.2, 22.6], ["old_tyre", -3.3, 21.4], ["trashbag", 3.1, 28.0], ["trashbag", 3.4, 27.3], ["cardboard_box_01", 2.7, 27.4], ["trashbag", 2.3, 21.0], ["plastic_crate_01", 3.2, 20.2], ["trashbag", 3.3, 19.4], ["cardboard_box_01", 3.0, 14.2], ["trashbag", -3.2, 12.0], ["trashbag", -2.8, 11.2], ["metal_trash_can", 3.4, 6.2], ["trashbag", 3.0, 5.4], ["old_tyre", -3.4, 7.6], ["old_tyre", -3.3, 8.3], ["hand_truck", -3.5, 6.2], ["trashbag", 3.2, -8.0], ["wooden_crate_01", 3.1, -10.0], ["trashbag", -3.2, -14.0], ["metal_trash_can", -3.4, -15.2]]:
		var t := Transform3D(Basis(Vector3.UP, r.randf() * TAU).scaled(Vector3.ONE * r.randf_range(.92, 1.18)), Vector3(q[1], .01, q[2]))
		add_model(q[0], t)
## The hand-built blocks across Mercer St and W 94 St.
func _outer() -> void:
	var S := "street"; var N := ""; var sh := [{"type": "stoop"}, {"type": "shutter"}, {"type": "deli", "sign": "SAIGON PALACE", "color": Color(1, .75, .1), "light": Color(1, .8, .55), "font": "Limelight"}, {"type": "shutter"}, {"type": "stoop"}, {"type": "bar", "sign": "COCKTAILS", "color": Color(.2, .85, 1.), "light": Color(1, .5, .3), "font": "Tilt", "energy": 3.}, {"type": "shutter"}, {"type": "deli", "sign": "MIDNIGHT NOODLES", "color": Color(1, .35, .12), "light": Color(1, .8, .5), "flicker": true, "energy": 4.}, {"type": "shutter"}]
	var i := [0]; var pick := func() -> Dictionary: i[0] += 1; return sh[i[0] % sh.size()] if i[0] < 30 else sh[[0, 1, 3, 4, 6][i[0] % 5]]
	_row(-56, 56, func(a, b, f): _b(a, 50, b, 64, f, [N, S, S if b > 55 else N, S if a < -55 else N], {1: pick.call()}))
	_row(-56, 56, func(a, b, f): _b(a, -64, b, -50, f, [S, N, S if b > 55 else N, S if a < -55 else N], {0: pick.call()}))
	for s: float in [-1., 1.]:
		if s > 0: _row(-56, 56, func(a, b, f): _b(a, 96, b, 110, f, [S, N, S if b > 55 else N, S if a < -55 else N], {0: pick.call()}))
		else: _row(-56, 56, func(a, b, f): _b(a, -110, b, -96, f, [N, S, S if b > 55 else N, S if a < -55 else N], {1: pick.call()}))
		var z0 := 64. if s > 0 else -96.; back_yards(Rect2(-42, z0, 84, 32))
		_row(z0, z0 + 32., func(a, b, f): _b(42, a, 56, b, f, [N, N, S, N], {2: pick.call()}))
		_row(z0, z0 + 32., func(a, b, f): _b(-56, a, -42, b, f, [N, N, N, S], {3: pick.call()}))

func _street_lamps() -> void:
	var y := KERB
	for x: float in [-47., -21., 9., 37.]: _lamp(Vector3(x, y, 33.4), Vector3(0, 0, 1), 0 if x == 9. else 1)
	for x: float in [-34., -8., 27., 51.]: _lamp(Vector3(x, y, 46.6), Vector3(0, 0, -1), 2 if x == 27. else 1)
	for x: float in [-40., -10., 34.]: _lamp(Vector3(x, y, -33.4), Vector3(0, 0, -1), 0 if x == -10. else 1)
	for x: float in [-52., 4., 52.]: _lamp(Vector3(x, y, -46.6), Vector3(0, 0, 1))
	for z: float in [-18., 18.]: _lamp(Vector3(59.4, y, z), Vector3(1, 0, 0)); _lamp(Vector3(-59.4, y, z), Vector3(-1, 0, 0))
	_lamp(Vector3(24.6, y, -33.4), Vector3(0, 0, 1))
	for s: float in [-1., 1.]:
		for x: float in [-40., 0., 40.]: _lamp(Vector3(x, y, s * 113.4), Vector3(0, 0, s))
		for z: float in [66., 94.]: _lamp(Vector3(59.4, y, s * z), Vector3(1, 0, 0)); _lamp(Vector3(-59.4, y, s * z), Vector3(-1, 0, 0))

## The one that rings. It stands by itself, because one night somebody takes it along.
func _payphone(fm: Material) -> void:
	payphone = Node3D.new(); payphone.transform = Transform3D(Basis(Vector3.UP, PI), payphone_pos); static_root.add_child(payphone); make_phone(payphone, fm)
	add_box(payphone_pos + Vector3(0, 1.2, 0), Vector3(1, 2.4, .5)); payphone_box = phys.get_child(phys.get_child_count() - 1) as CollisionShape3D

static func make_phone(n: Node3D, fm: Material) -> void:
	var k := Kit.new(); k.box(fm, Vector3(-.45, 0, -.25), Vector3(.05, 2.25, .55)); k.box(fm, Vector3(.40, 0, -.25), Vector3(.05, 2.25, .55)); k.box(fm, Vector3(-.45, .6, -.27), Vector3(.9, 1.65, .04)); k.box(fm, Vector3(-.5, 2.25, -.32), Vector3(1.0, .30, .66)); var bl := Mat.emissive(Color(.35, .6, 1.), 2.2); k.quad(bl, Vector3(-.46, 2.29, .345), Vector3(.46, 2.29, .345), Vector3(.46, 2.51, .345), Vector3(-.46, 2.51, .345)); k.commit(n, "phone", true)
	var tm := TextMesh.new(); tm.text = "TELEPHONE"; tm.font = load("res://assets/fonts/Overpass.ttf"); tm.font_size = 64; var sz := tm.font.get_string_size(tm.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 64); tm.pixel_size = minf(.16 / 48., .8 / maxf(sz.x, 1.)); tm.depth = .02; tm.curve_step = 2.
	var m := StandardMaterial3D.new(); m.albedo_color = Color(.95, .95, 1.); m.roughness = .5; tm.material = m; var mi := MeshInstance3D.new(); mi.mesh = tm; mi.position = Vector3(0, 2.4, .35); mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; n.add_child(mi)
	var s: Node3D = load("res://assets/models/korean_public_payphone_01/korean_public_payphone_01.gltf").instantiate(); s.position = Vector3(.06, 1.05, -.12); n.add_child(s)
	var l := OmniLight3D.new(); l.position = Vector3(0, 2.1, .35); l.light_color = Color(.55, .75, 1.); l.light_energy = 1.6; l.omni_range = 4.5; l.omni_attenuation = 1.3; l.light_volumetric_fog_energy = .4; l.distance_fade_enabled = true; l.distance_fade_begin = 70; l.distance_fade_length = 15; n.add_child(l)

func _furniture() -> void:
	var y := KERB; var R := func(a: float) -> Basis: return Basis(Vector3.UP, a)
	# payphone kiosk near the yard
	payphone_pos = Vector3(2.4 + 3.2, y, -31.2); var fm := Mat.surf("shutter", 1., Color(.42, .45, .48), {"metal": .8, "normal_power": .15})
	_payphone(fm)
	for q: Vector3 in [Vector3(-37.5, y, 46.9)]:
		var s := -1. if q.z < 0 else 1.; late.xf = Transform3D(R.call(PI if s < 0 else 0.), q); late.box(fm, Vector3(-.45, 0, -.25), Vector3(.05, 2.25, .55)); late.box(fm, Vector3(.40, 0, -.25), Vector3(.05, 2.25, .55)); late.box(fm, Vector3(-.45, .6, -.27), Vector3(.9, 1.65, .04)); late.box(fm, Vector3(-.5, 2.25, -.32), Vector3(1.0, .30, .66)); var bl := Mat.emissive(Color(.35, .6, 1.), 2.2); late.quad(bl, Vector3(-.46, 2.29, .345), Vector3(.46, 2.29, .345), Vector3(.46, 2.51, .345), Vector3(-.46, 2.51, .345)); var t := late.xf; late.xf = Transform3D.IDENTITY; add_text(t * Transform3D(Basis.IDENTITY, Vector3(0, 2.4, .35)), "TELEPHONE", Color(.95, .95, 1.), .16, .8, "Overpass"); add_model("korean_public_payphone_01", t * Transform3D(Basis.IDENTITY, Vector3(.06, 1.05, -.12))); add_light(t * Vector3(0, 2.1, .35), Color(.55, .75, 1.), 1.6, 4.5, "hum"); add_box(q + Vector3(0, 1.2, 0), Vector3(1, 2.4, .5))
	# hydrants, utility boxes, mailboxes, newspaper boxes, meters
	for h in [Vector3(-29, y, 33.2), Vector3(44, y, 46.8), Vector3(-16, y, -46.8), Vector3(59.2, y, 6)]: add_model("fire_hydrant", Transform3D(R.call(rng.randf() * TAU), h) * Transform3D(Basis.IDENTITY, Vector3(.30, 0, 0)), "new"); add_box(h + Vector3(0, .4, 0), Vector3(.3, .8, .3))
	for u in [[Vector3(-41, y, 30.45), 0.], [Vector3(24, y, -46.9), PI]]: add_model("utility_box_02", Transform3D(R.call(u[1]), u[0])); add_box(u[0] + Vector3(0, .56, 0), Vector3(.9, 1.1, .9))
	for p: Vector3 in [Vector3(31, y, 33.1), Vector3(-49, y, 46.9), Vector3(-59.1, y, -9)]: _mailbox(p)
	for g in [[Vector3(-52.6, y, 33.2), 4, 0.], [Vector3(3.0 + 4, y, 46.9), 3, PI], [Vector3(50, y, -33.2), 4, PI]]:
		for i in g[1]: _newsbox(g[0] + Vector3(i * .55, 0, 0), g[2], [Color(.55, .08, .06), Color(.08, .2, .42), Color(.7, .5, .08), Color(.08, .3, .18)][i % 4])
	for s in [[-1, 33.55], [1, 46.45], [-1, -33.55], [1, -46.45]]:
		for i in 12: var x := -52. + i * 6.6; if absf(x) > 6: _meter(Vector3(x, y, s[1]))
	# rubbish
	for c in [Vector3(-39, y, 30.9), Vector3(20.5, y, 30.8), Vector3(41, y, 30.8), Vector3(-26, y, -30.9), Vector3(-15, y, 49.2), Vector3(38, y, 49.2), Vector3(-60 + 3.2, y, 3), Vector3(-3.1, .02, 22), Vector3(3.2, .02, 18), Vector3(-3.1, .02, -12), Vector3(3.1, .02, 10), Vector3(-3, .02, -24), Vector3(47, y, -30.8), Vector3(28.4, .02, -8.2)]:
		for i in rng.randi_range(4, 8): add_model("trashbag", Transform3D(R.call(rng.randf() * TAU).scaled(Vector3.ONE * rng.randf_range(1.0, 1.55)), c + Vector3(rng.randf_range(-.9, .9), (0. if i < 5 else .42), rng.randf_range(-.35, .35))))
		if rng.randf() < .7: add_model("cardboard_box_01", Transform3D(R.call(rng.randf() * TAU).scaled(Vector3.ONE * 1.3), c + Vector3(rng.randf_range(-1.3, 1.3), 0, .5)))
	for c in [Vector3(-3.3, .02, 9), Vector3(3.3, .02, 24.5)]: _dumpster(c, 1. if c.x < 0 else -1.)
	for t in [Vector3(9, 0, -9.3), Vector3(8.4, 0, -8.6), Vector3(9.7, 0, -8.4), Vector3(28.5, 0, -14), Vector3(28.6, 0, -15)]: for i in 3: add_model("old_tyre", Transform3D(Basis(Vector3.RIGHT, PI / 2), t + Vector3(rng.randf() * .06, .09 + i * .165, 0)))
	add_model("hand_truck", Transform3D(R.call(2.6), Vector3(26.4, .02, -5.4))); for c in [Vector3(27.2, .02, -4.8), Vector3(27.9, .02, -4.9), Vector3(27.5, .33, -4.85)]: add_model("wooden_crate_01", Transform3D(R.call(rng.randf()), c))
	for c in [Vector3(17.5, y, 30.6), Vector3(17.9, y, 30.65), Vector3(17.7, y + .26, 30.6), Vector3(3.3, .02, 28)]: add_model("plastic_crate_01", Transform3D(R.call(rng.randf()), c))
	# manholes and steam
	for i in [Vector3(-30, .008, 41.6), Vector3(14, .008, 38.4), Vector3(48, .008, 40), Vector3(-22, .008, -40.4), Vector3(20, .008, -38.6)]: add_model("water_manhole_cover", Transform3D(R.call(rng.randf() * 6), i))
	steam_spots = [Vector3(-30, .05, 41.6), Vector3(48, .05, 40), Vector3(-22, .05, -40.4), Vector3(-1.5, .05, -6)]
	# parked cars
	for x: float in [-50.5, -43.8, -36.5, -17.5, -10.8, 12.5, 19.4, 33, 40.2]: parking.append(Transform3D(R.call(PI / 2), Vector3(x, 0, CZ - 4.75)))
	for x: float in [-45, -27.5, -20.4, -2, 5, 33.8, 47.2]: parking.append(Transform3D(R.call(-PI / 2), Vector3(x, 0, CZ + 4.75)))
	for x: float in [-47, -33.4, -26.4, 36.2, 43.4]: parking.append(Transform3D(R.call(-PI / 2), Vector3(x, 0, -CZ + 4.75)))
	for x: float in [-41, -10.5, 11.8, 30, 37]: parking.append(Transform3D(R.call(PI / 2), Vector3(x, 0, -CZ - 4.75)))
	for z: float in [-21, -7, 11.2]: parking.append(Transform3D(R.call(PI), Vector3(CX - 4.75, 0, z))); parking.append(Transform3D(R.call(0.), Vector3(-CX + 4.75, 0, z + 3)))
## The barred stair on Mercer Street. Kept apart from the rest: in Free Roam it is open, and Under puts its own there.
var old_mouth: Array = []
func _subway() -> void:
	var rest := late; late = Kit.new(); var was := static_root.get_child_count(); var solid_was := phys.get_child_count()
	var h := Rect2(18, 47.2, 5.2, 1.7); var t := Mat.surf("tiles", .9, Color(.85, .85, .8), {"expose": .2, "grime": 1.}); var st := Mat.surf("concrete", 1.5, Color(.7, .7, .7), {"desat": .8}); var iron := Mat.surf("greenMetal", 1., Color(.35, .5, .42)); var a := h.position; var e := h.end
	for i in 14: late.box(st, Vector3(a.x + i * .30, KERB - (i + 1) * .19 - .5, a.y), Vector3(.31, .5, h.size.y))
	late.quad(t, Vector3(a.x, -3.2, a.y), Vector3(e.x, -3.2, a.y), Vector3(e.x, KERB, a.y), Vector3(a.x, KERB, a.y)); late.quad(t, Vector3(e.x, -3.2, e.y), Vector3(a.x, -3.2, e.y), Vector3(a.x, KERB, e.y), Vector3(e.x, KERB, e.y)); late.quad(t, Vector3(e.x, -3.2, a.y), Vector3(e.x, -3.2, e.y), Vector3(e.x, KERB, e.y), Vector3(e.x, KERB, a.y), Color(.35, .35, .3))
	for s in [[Vector3(a.x + .1, KERB, a.y), Vector3(e.x, KERB, a.y)], [Vector3(e.x, KERB, a.y), Vector3(e.x, KERB, e.y)], [Vector3(e.x, KERB, e.y), Vector3(a.x + .1, KERB, e.y)]]:
		var v: Vector3 = s[1] - s[0]; var n := int(v.length() / .13); late.tube(iron, PackedVector3Array([s[0] + Vector3(0, 1.05, 0), s[1] + Vector3(0, 1.05, 0)]), .035, 8); late.tube(iron, PackedVector3Array([s[0] + Vector3(0, .12, 0), s[1] + Vector3(0, .12, 0)]), .025, 6); for i in n + 1: late.tube(iron, PackedVector3Array([s[0] + v * (float(i) / n) + Vector3(0, .12, 0), s[0] + v * (float(i) / n) + Vector3(0, 1.05, 0)]), .010, 4)
		add_box((s[0] + s[1]) * .5 + Vector3(0, .6, 0), Vector3(maxf(absf(v.x), .1), 1.2, maxf(absf(v.z), .1)))
	for z: float in [a.y, e.y]: var p := Vector3(a.x + .1, KERB, z); late.tube(iron, PackedVector3Array([p, p + Vector3(0, 2.7, 0)]), .06, 10); late.lathe(Mat.emissive(Color(.15, 1, .42), 3.2), p + Vector3(0, 2.7, 0), PackedVector2Array([Vector2(.05, 0), Vector2(.15, .06), Vector2(.19, .18), Vector2(.15, .30), Vector2(0, .37)]), 16); add_light(p + Vector3(-.3, 2.8, 0), Color(.25, 1, .5), 1.7, 6.5, "hum")
	late.cbox(Mat.surf("plaster", 3., Color(.03, .03, .035), {"desat": 1.}), Vector3(a.x + .1, 2.45, h.get_center().y), Vector3(.06, .42, h.size.y - .1)); add_text(Transform3D(Basis(Vector3.UP, -PI / 2), Vector3(a.x + .06, 2.52, h.get_center().y)), "MERCER ST STATION", Color(.9, .9, .88), .16, 1.4, "Overpass"); add_text(Transform3D(Basis(Vector3.UP, -PI / 2), Vector3(a.x + .06, 2.32, h.get_center().y)), "DOWNTOWN  ·  EXIT ONLY", Color(.9, .75, .2), .09, 1.4, "Overpass")
	late.xf = Transform3D(Basis(Vector3.UP, PI / 2), Vector3(a.x + .35, KERB, e.y)); for i in 14: late.tube(iron, PackedVector3Array([Vector3(i * .13, 0, 0), Vector3(i * .13, 1.5, 0)]), .012, 4)
	late.xf = Transform3D.IDENTITY; add_box(Vector3(a.x + .35, 1, h.get_center().y), Vector3(.1, 2, h.size.y)); add_light(Vector3(e.x - 1., -1.2, h.get_center().y), Color(.95, 1, .72), 10., 6., "flicker"); spots.subway = Vector3(20.6, -1, 48)
	old_mouth = static_root.get_children().slice(was) + phys.get_children().slice(solid_was); old_mouth.append(late.commit(static_root, "mercer")); late = rest
func _wires() -> void:
	var m := Mat.surf("leather", 1., Color(.02, .02, .022), {"grime": 0.}); var w := func(a: Vector3, b: Vector3, sag: float) -> void: var p := PackedVector3Array(); for i in 13: var t := i / 12.; p.append(a.lerp(b, t) - Vector3(0, sag * 4. * t * (1. - t), 0)); late.tube(m, p, .014, 4)
	for x: float in [-38, -20, 2, 22, 43]: w.call(Vector3(x, 9.8, 30), Vector3(x + rng.randf_range(-5, 5), 10.5, 50), .8); w.call(Vector3(x + .5, 9.5, 30), Vector3(x + rng.randf_range(-3, 3), 9.6, 50), 1.1)
	for x: float in [-30, 2, 33]: w.call(Vector3(x, 10, -30), Vector3(x + rng.randf_range(-5, 5), 9.5, -50), .9)
	for z: float in [-20, 4, 22]: w.call(Vector3(56, 10, z), Vector3(76, 9.6, z + rng.randf_range(-4, 4)), .8); w.call(Vector3(-56, 9.4, z), Vector3(-76, 10, z + rng.randf_range(-4, 4)), 1.)
	for z: float in [-26, -18, -9, -3, 6, 12, 19, 26]: w.call(Vector3(-4, rng.randf_range(5.5, 9), z), Vector3(4, rng.randf_range(5.5, 9), z + rng.randf_range(-1.5, 1.5)), .5)
func _skyline() -> void:
	var m := ShaderMaterial.new(); m.shader = load("res://shaders/skyline.gdshader"); var k := Kit.new()
	for i in 120: var a := rng.randf() * TAU; var d := rng.randf_range(285, 430); var w := rng.randf_range(16, 34); var h := rng.randf_range(26, 60) + maxf(0, rng.randf() - .55) * 200; var c := Vector3(cos(a) * d * 1.05, 0, sin(a) * d); var col := Color(rng.randf(), 0, 0); k.cbox(m, c + Vector3(0, h * .5, 0), Vector3(w, h, w), col, 4); if h > 70: k.cbox(m, c + Vector3(0, h + 5, 0), Vector3(w * .6, 12, w * .6), col, 4); k.tube(m, PackedVector3Array([c + Vector3(0, h + 10, 0), c + Vector3(0, h + 28, 0)]), .7, 5, col)
	skyline = k.commit(self, "skyline", false); var mi := skyline; mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
func _probes() -> void:
	for p in [Vector3(-34, 4, 40), Vector3(0, 4, 40), Vector3(34, 4, 40), Vector3(-66, 4, 0), Vector3(66, 4, 0), Vector3(-34, 4, -40), Vector3(0, 4, -40), Vector3(34, 4, -40), Vector3(0, 4, 0), Vector3(-66, 4, 40), Vector3(66, 4, 40), Vector3(66, 4, -40), Vector3(-66, 4, -40), Vector3(17, 4, -17)]:
		var r := ReflectionProbe.new(); r.position = p; r.size = Vector3(8.4, 22, 62) if p.x == 0 and p.z == 0 else (Vector3(26, 14, 26) if p.x == 17 else (Vector3(36, 26, 22) if absf(p.x) < 50 else (Vector3(22, 26, 60) if p.z == 0 else Vector3(24, 26, 24)))); r.origin_offset = Vector3(0, -1.5, 0); r.box_projection = true; r.max_distance = 90; r.intensity = .85; r.ambient_mode = ReflectionProbe.AMBIENT_DISABLED; r.update_mode = ReflectionProbe.UPDATE_ONCE; r.blend_distance = 2.; r.cull_mask = 1; add_child(r)

## A handful of reflection probes follow the player through the generated streets.
func _roam(p: Vector3, dt: float) -> void:
	probe_cd -= dt; if probe_cd > 0.: return
	probe_cd = .35; var want := []; var c := cell_of(p)
	for i in range(c.x - 1, c.x + 2): for j in range(c.y - 2, c.y + 2):
		var o := cell_pos(Vector2i(i, j))
		for q: Array in [[Vector3(CX, 4, CZ), Vector3(24, 26, 24)], [Vector3(CX, 4, 0), Vector3(22, 26, 60)], [Vector3(-34, 4, CZ), Vector3(54, 26, 22)], [Vector3(20, 4, CZ), Vector3(68, 26, 22)]]:
			var at: Vector3 = o + q[0]; if (absf(at.x) < 70. and absf(at.z) < 44.) or at.distance_to(p) > 95.: continue
			want.append([at.distance_to(p), at, q[1]])
	want.sort_custom(func(a, b): return a[0] < b[0]); want = want.slice(0, PROBES); var keep := want.map(func(w): return w[1])
	for w in want:
		if probe_at.has(w[1]): continue
		var r: ReflectionProbe = null
		for k in probe_at.keys(): if k not in keep: r = probe_at[k]; probe_at.erase(k); break
		if r == null:
			if roaming.size() >= PROBES: return
			r = ReflectionProbe.new(); r.origin_offset = Vector3(0, -1.5, 0); r.box_projection = true; r.max_distance = 60; r.intensity = .85; r.ambient_mode = ReflectionProbe.AMBIENT_DISABLED; r.update_mode = ReflectionProbe.UPDATE_ONCE; r.blend_distance = 2.; r.cull_mask = 1; add_child(r); roaming.append(r)
		r.size = w[2]; r.position = w[1]; probe_at[w[1]] = r; return # one new view at a time
const PROBES := 7

static func flicker(e: Dictionary, t: float) -> void:
	var k := 1.
	match e.fx:
		"flicker": var n := sin(t * 23. + e.s) * sin(t * 7.3 + e.s * 2.) * sin(t * 1.9 + e.s); k = .15 if n > .32 else (1. if n < .24 else .6)
		"neon": k = .1 if fmod(t + e.s, 7.3) < .09 or fmod(t * 1.7 + e.s, 11.) < .16 else 1.
		"hum": k = .94 + .06 * sin(t * 40. + e.s)
	e.l.light_energy = e.e * k; if e.m: e.m.emission_energy_multiplier = e.me * k

## Lightning in the wrong place: every lamp, sign and window in these streets goes dark, and comes back on later.
var power := true; var dim_at := Vector2i(9999, 0); var dimmed := {}
func set_power(on: bool) -> void:
	if on == power: return
	power = on; RenderingServer.global_shader_parameter_set("g_power", 1. if on else 0.); dim_at = Vector2i(9999, 0)
	if on:
		for m in dimmed: m.emission_energy_multiplier = dimmed[m]
		dimmed.clear()
		for l in find_children("*", "Light3D", true, false): if l.has_meta("dark"): l.visible = true; l.remove_meta("dark")
	else: _darken(self)
func _darken(n: Node) -> void:
	if n is Light3D:
		if n.visible: n.visible = false; n.set_meta("dark", true)
	elif n is MeshInstance3D and n.mesh:
		for i in n.mesh.get_surface_count():
			var m: Material = n.get_surface_override_material(i) if n.get_surface_override_material(i) else n.mesh.surface_get_material(i)
			if m is StandardMaterial3D and m.emission_enabled and m.emission_energy_multiplier > .6 and not dimmed.has(m): dimmed[m] = m.emission_energy_multiplier; m.emission_energy_multiplier = .02
	for c in n.get_children(): _darken(c)

func _process(dt: float) -> void:
	signal_time += dt
	if not power:
		var eye := get_viewport().get_camera_3d(); if eye: stream(eye.global_position)
		if dim_at != here: dim_at = here; _darken(self)
		return
	if Under.rests(): # nobody up there to see it
		var below := get_viewport().get_camera_3d(); if below: stream(below.global_position)
		return
	for g in 2: var s := signal_state(g == 0); for i in 3: signals[g][i].emission_energy_multiplier = 9. if i == s else .02
	var cam := get_viewport().get_camera_3d(); if cam == null: return
	var p := cam.global_position; stream(p); _roam(p, dt); var t := Time.get_ticks_msec() * .001
	var on := fmod(t, 1.1) < .5; closure_mat.emission_energy_multiplier = 9. if on else .2
	if absf(p.x) > EX - 140. or absf(p.z) > EZ - 140.: for l in closure_lights: l.light_energy = 5. if on else .3
	if p.length() < 260.: for e in lights: if e.fx != "": flicker(e, t)
	if p.distance_to(Vector3(28, 0, 8)) < 120.: for w: Place in [warehouse.outer, warehouse.low, warehouse.high]: for e in w.lights: if e.fx != "": flicker(e, t)
	for k: Vector2i in cells: if absi(k.x - here.x) <= 1 and absi(k.y - here.y) <= 1: for e in cells[k].fx: flicker(e, t)

func _notification(what: int) -> void: # the originals sit outside the scene, so they have to be freed by hand
	if what == NOTIFICATION_PREDELETE: for m in makers: if is_instance_valid(m): m.free()
