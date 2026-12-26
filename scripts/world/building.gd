class_name Building extends RefCounted
## Tenement generator. Facades have real openings with reveals, sash windows, sills, lintels, belt courses, cornices, shopfronts, stoops.
const FH := 3.25  # storey height
const GH := 4.1   # ground floor height
var city: Node3D; var kit: Kit; var r: RandomNumberGenerator
var brick: Material; var stone: Material; var trim: Material; var tint: Color; var rect: Rect2; var floors: int; var top: float; var loft := false; var gate := [] # a way in through the north wall: from, to, height
static var BRICKS := [["brickRed", 2.2, Color(.62, .50, .46)], ["brickFactory", 2.4, Color(.66, .56, .52)], ["brickRed", 2.2, Color(.42, .30, .27)], ["brickDark", 2.0, Color(.78, .74, .72)], ["brickYellow", 2.6, Color(.60, .54, .47)], ["brickFactory", 2.2, Color(.44, .39, .38)], ["brickPainted", 2.0, Color(.46, .46, .44), {"desat": .92}], ["brickPainted", 2.0, Color(.40, .30, .27), {"desat": 1.}]]

func _init(c: Node3D, rc: Rect2, fl: int, seed_: int) -> void:
	Swing.beat()
	city = c; rect = rc; floors = fl; r = RandomNumberGenerator.new(); r.seed = seed_ * 104729 + 17; kit = c.merge if c.merge else Kit.new(); top = GH + FH * (floors - 1)
	var b: Array = BRICKS[r.randi() % BRICKS.size()]; brick = Mat.surf(b[0], b[1], b[2], b[3] if b.size() > 3 else {}); stone = Mat.surf("concrete", 2.5, Color(.80, .74, .68), {"desat": .5}); trim = Mat.surf("greenMetal", 1.5, [Color(.35, .42, .38), Color(.28, .24, .22), Color(.5, .47, .4), Color(.2, .24, .3)][r.randi() % 4], {"desat": .5})

## side: 0 south(+z) 1 north(-z) 2 east(+x) 3 west(-x). kind: street, alley, blank
func face_xf(side: int) -> Array:
	var p := rect.position; var e := rect.end
	match side:
		0: return [Transform3D(Basis(Vector3(1, 0, 0), Vector3.UP, Vector3(0, 0, 1)), Vector3(p.x, 0, e.y)), rect.size.x]
		1: return [Transform3D(Basis(Vector3(-1, 0, 0), Vector3.UP, Vector3(0, 0, -1)), Vector3(e.x, 0, p.y)), rect.size.x]
		2: return [Transform3D(Basis(Vector3(0, 0, -1), Vector3.UP, Vector3(1, 0, 0)), Vector3(e.x, 0, e.y)), rect.size.y]
		_: return [Transform3D(Basis(Vector3(0, 0, 1), Vector3.UP, Vector3(-1, 0, 0)), Vector3(p.x, 0, p.y)), rect.size.y]

var sides: Array
func build(kinds: Array, shop := {}) -> void:
	sides = kinds
	gate = shop.get("gate", []); loft = shop.has("loft")
	if loft: city.set_meta("loft_brick", brick) # the storey over it goes on in the same brick
	for sd in 4:
		var f := face_xf(sd); kit.xf = f[0]
		match kinds[sd]:
			"street": _street(f[1], shop.get(sd, {}))
			"alley": _alley(f[1], sd)
			_: _blank(sd, f[1])
	kit.xf = Transform3D.IDENTITY; if not loft: _roof()
	if not city.merge: kit.commit(city.static_root, "building")
	if _carved(): _carve(); return
	if shop.has("hollow"): Halls.hollow_station(city, rect, top); return
	if city is City and Rooms.under(rect).has_area(): # a shop with a way in
		city.solid.append(AABB(Vector3(rect.position.x + .3, GH, rect.position.y + .3), Vector3(rect.size.x - .6, top - GH, rect.size.y - .6))); city.add_box(Vector3(rect.get_center().x, (3.5 + top) * .5, rect.get_center().y), Vector3(rect.size.x, top - 3.5, rect.size.y)); _around(rect, 3.5); return
	city.solid.append(AABB(Vector3(rect.position.x + .3, 0, rect.position.y + .3), Vector3(rect.size.x - .6, top, rect.size.y - .6))); city.add_box(Vector3(rect.get_center().x, top * .5, rect.get_center().y), Vector3(rect.size.x, top, rect.size.y))

## Walls to run into round a shop that can be entered, and whatever is behind it.
func _around(g: Rect2, h: float) -> void:
	var u := Rooms.under(g); var front := g.end.y - .28
	for q: Rect2 in [Rect2(g.position.x, g.position.y, g.size.x, u.position.y - g.position.y), Rect2(g.position.x, u.position.y, u.position.x - g.position.x, front - u.position.y), Rect2(u.end.x, u.position.y, g.end.x - u.end.x, front - u.position.y)]:
		if q.size.x > .01 and q.size.y > .01: city.add_box(Vector3(q.get_center().x, h * .5, q.get_center().y), Vector3(q.size.x, h, q.size.y))

## The rooms that run through the houses of the story block: x and z, and from which height to which.
static func rooms_through() -> Array:
	return [[Garage.HALL, 0., Garage.CEIL], [Garage.PASS, 0., 2.97], [Warehouse.WING, 0., GH - .2], [Warehouse.RECT, GH - .2, Warehouse.ROOF], [Warehouse.SHAFT, GH - .2, 7.75], [Warehouse.AIR, GH, Warehouse.ROOF], [Tunnel.SHAFT, 0., 2.7]]

func _carved() -> bool:
	return city.has_method("_garage_hall") and rooms_through().any(func(q: Array) -> bool: return rect.intersects(q[0]))

## A plain wall, left out where one of those rooms goes through it.
func _blank(sd: int, w: float) -> void:
	if loft: return # stands wall to wall with its neighbours
	var y := top + .9; var holes := []; var p := rect.position; var e := rect.end
	if _carved():
		for q: Array in rooms_through():
			var u: Rect2 = q[0]; var o := u.position; var n := u.end
			match sd:
				0: if o.y < e.y - .01 and n.y > e.y + .01: holes.append([o.x - p.x, n.x - p.x, q[1], q[2]])
				1: if o.y < p.y - .01 and n.y > p.y + .01: holes.append([e.x - n.x, e.x - o.x, q[1], q[2]])
				2: if o.x < e.x - .01 and n.x > e.x + .01: holes.append([e.y - n.y, e.y - o.y, q[1], q[2]])
				_: if o.x < p.x - .01 and n.x > p.x + .01: holes.append([o.y - p.y, n.y - p.y, q[1], q[2]])
	if holes.is_empty(): _wall(0, w, 0, y); return
	var xs := [0., w]; var ys := [0., y]
	for h: Array in holes: xs.append_array([clampf(h[0], 0., w), clampf(h[1], 0., w)]); ys.append_array([h[2], h[3]])
	xs.sort(); ys.sort()
	for i in xs.size() - 1:
		for k in ys.size() - 1:
			var c := Vector2((xs[i] + xs[i + 1]) * .5, (ys[k] + ys[k + 1]) * .5)
			if not holes.any(func(h: Array) -> bool: return c.x > h[0] and c.x < h[1] and c.y > h[2] and c.y < h[3]): _wall(xs[i], xs[i + 1], ys[k], ys[k + 1])

func _wall(x0: float, x1: float, y0: float, y1: float, mat: Material = null, col := Color.WHITE) -> void:
	if x1 - x0 < .001 or y1 - y0 < .001: return
	kit.quad(mat if mat else brick, Vector3(x0, y0, 0), Vector3(x1, y0, 0), Vector3(x1, y1, 0), Vector3(x0, y1, 0), col)

func _opening(x: float, y: float, w: float, h: float, d: float, mat: Material = null) -> void:
	var m := mat if mat else brick
	kit.quad(m, Vector3(x, y, 0), Vector3(x, y, -d), Vector3(x, y + h, -d), Vector3(x, y + h, 0), Color(.8, .8, .8)); kit.quad(m, Vector3(x + w, y, -d), Vector3(x + w, y, 0), Vector3(x + w, y + h, 0), Vector3(x + w, y + h, -d), Color(.8, .8, .8))
	kit.quad(m, Vector3(x, y + h, -d), Vector3(x + w, y + h, -d), Vector3(x + w, y + h, 0), Vector3(x, y + h, 0), Color(.6, .6, .6)); kit.quad(stone, Vector3(x, y, 0), Vector3(x + w, y, 0), Vector3(x + w, y, -d), Vector3(x, y, -d))

func _floor_band(w: float, y: float, xs: PackedFloat32Array, ww: float, wh: float, sill: float, litp: float, fancy: bool) -> void:
	var x := 0.
	for cx in xs:
		var a := cx - ww * .5; _wall(x, a, y, y + FH); _wall(a, a + ww, y, y + sill); _wall(a, a + ww, y + sill + wh, y + FH); _opening(a, y + sill, ww, wh, .20); x = a + ww
		kit.box(stone, Vector3(a - .10, y + sill - .11, -.02), Vector3(ww + .2, .11, .12), Color.WHITE, 16)
		if fancy: kit.box(stone, Vector3(a - .12, y + sill + wh, -.02), Vector3(ww + .24, .24, .10), Color.WHITE, 16); kit.box(stone, Vector3(a - .17, y + sill + wh + .24, -.02), Vector3(ww + .34, .07, .17), Color.WHITE, 16)
		else: kit.box(stone, Vector3(a - .08, y + sill + wh, -.02), Vector3(ww + .16, .20, .05), Color(.9, .9, .9), 16)
		var lit := 0.
		if r.randf() < litp: lit = r.randf_range(.35, 1.25)
		city.add_window(kit.xf * Transform3D(Basis.IDENTITY, Vector3(cx, y + sill + wh * .5, -.17)), r.randf(), lit)
		if r.randf() < .16: city.add_ac(kit.xf * Transform3D(Basis.IDENTITY.scaled(Vector3(.78, .62, .9)), Vector3(cx, y + sill + .23, .06)), r.randf() < .5)
	_wall(x, w, y, y + FH)

func _bays(w: float, pitch: float) -> PackedFloat32Array:
	var n := maxi(1, int(w / pitch)); var o := PackedFloat32Array()
	for i in n: o.append(w * (i + .5) / n)
	return o

func _street(w: float, shop: Dictionary) -> void:
	var xs := _bays(w, 2.35); var fancy := r.randf() < .6
	for f in range(1, floors): _floor_band(w, GH + FH * (f - 1), xs, 1.1, 1.75, .78, .30 if f < floors - 1 else .22, fancy)
	_wall(0, w, top, top + .9)
	kit.box(stone, Vector3(0, GH - .16, -.02), Vector3(w, .22, .16), Color.WHITE, 16)
	if r.randf() < .5 and floors > 3: kit.box(stone, Vector3(0, top - FH - .1, -.02), Vector3(w, .16, .09), Color.WHITE, 16)
	# pressed-metal cornice with brackets
	var cy := top + .15; kit.box(trim, Vector3(-.05, cy, -.02), Vector3(w + .1, .35, .16), Color.WHITE, 16); kit.box(trim, Vector3(-.1, cy + .35, -.02), Vector3(w + .2, .22, .46), Color.WHITE, 16); kit.box(trim, Vector3(-.14, cy + .57, -.02), Vector3(w + .28, .12, .62), Color.WHITE, 16)
	var nd := int(w / .62)
	for i in nd: kit.box(trim, Vector3(w * (i + .5) / nd - .06, cy + .02, .12), Vector3(.12, .33, .26), Color.WHITE, 16)
	_ground(w, shop)
	if fancy == false or r.randf() < .75:
		if floors >= 4 and floors <= 7: city.add_fire_escape(kit.xf, xs[xs.size() / 2] if xs.size() % 2 == 1 else w * .5, floors, r.randi() % 2)
	# downpipe and streak decals
	kit.tube(trim, PackedVector3Array([Vector3(w - .16, .1, .09), Vector3(w - .16, top, .09)]), .05, 8)
	for i in 2: city.add_decal("leak_%d" % (r.randi() % 4), kit.xf * Vector3(r.randf_range(1.5, w - 1.5), r.randf_range(4, top - 1.5), 0), kit.xf.basis.z, Vector2(3, r.randf_range(3, 5)), .75)

## What is solid of a house with rooms running through it: the whole of it, less those rooms and the ways in.
func _carve() -> void:
	var a := rect.position; var e := rect.end; var up := Warehouse.ROOF if loft else top; var holes := rooms_through().duplicate()
	if not gate.is_empty():
		for q: Array in [[gate[0], gate[1], gate[2]], [gate[3], gate[4], gate[5]]]: holes.append([Rect2(e.x - float(q[1]), a.y - .1, float(q[1]) - float(q[0]), Garage.HALL.position.y - a.y + .2), 0., q[2]])
	var shop := Rooms.under(rect)
	if shop.has_area(): holes.append([shop, 0., 3.5]); holes.append([Rect2(a.x - .1, shop.end.y - .01, rect.size.x + .2, e.y - shop.end.y + .11), 0., 3.5])
	var xs := [a.x, e.x]; var zs := [a.y, e.y]; var ys := [0., up]
	for h: Array in holes:
		var u: Rect2 = h[0]
		if not u.intersects(rect): continue
		xs.append_array([clampf(u.position.x, a.x, e.x), clampf(u.end.x, a.x, e.x)]); zs.append_array([clampf(u.position.y, a.y, e.y), clampf(u.end.y, a.y, e.y)]); ys.append_array([minf(h[1], up), minf(h[2], up)])
	xs.sort(); zs.sort(); ys.sort()
	for k in zs.size() - 1:
		if zs[k + 1] - zs[k] < .01: continue
		for j in ys.size() - 1:
			if ys[j + 1] - ys[j] < .01: continue
			var from := -1.
			for i in xs.size():
				var full := false
				if i < xs.size() - 1:
					if xs[i + 1] - xs[i] < .01: continue
					var c := Vector3((xs[i] + xs[i + 1]) * .5, (ys[j] + ys[j + 1]) * .5, (zs[k] + zs[k + 1]) * .5)
					full = not holes.any(func(h: Array) -> bool: return (h[0] as Rect2).has_point(Vector2(c.x, c.z)) and c.y > h[1] and c.y < h[2])
				if full and from < -.5: from = float(i)
				elif not full and from > -.5:
					var x0: float = xs[int(from)]; from = -1.
					city.add_box(Vector3((x0 + xs[i]) * .5, (ys[j] + ys[j + 1]) * .5, (zs[k] + zs[k + 1]) * .5), Vector3(xs[i] - x0, ys[j + 1] - ys[j], zs[k + 1] - zs[k]))
	# what hides the streets behind it, clear of every room
	if loft: city.solid.append(AABB(Vector3(a.x + .3, Garage.CEIL + .05, a.y + .3), Vector3(Warehouse.RECT.position.x - a.x - .6, up - Garage.CEIL - .15, rect.size.y - .6))); city.solid.append(AABB(Vector3(20.4, up - .1, a.y + .5), Vector3(e.x - 20.7, .08, rect.size.y - .8))); return
	city.solid.append(AABB(Vector3(a.x + .3, Warehouse.ROOF + .3, a.y + .3), Vector3(rect.size.x - .6, top - Warehouse.ROOF - .3, rect.size.y - .6)))
	if a.y > 10.: city.solid.append(AABB(Vector3(a.x + .3, GH, 24.6), Vector3(rect.size.x - .6, 4.6, e.y - 24.9)))
	else: city.solid.append(AABB(Vector3(46., GH, a.y + .3), Vector3(e.x - 46.3, 4.6, rect.size.y - .6)))

func _alley(w: float, _sd: int) -> void:
	var xs := _bays(w, 4.4)
	if gate.is_empty() or _sd != 1: _wall(0, w, 0, GH)
	else: _wall(0, gate[3], 0, GH); _wall(gate[4], gate[0], 0, GH); _wall(gate[3], gate[4], gate[5], GH); _opening(gate[3], 0, float(gate[4]) - float(gate[3]), gate[5], .32); _wall(gate[1], w, 0, GH); _wall(gate[0], gate[1], gate[2], GH); _opening(gate[0], 0, float(gate[1]) - float(gate[0]), gate[2], .32)
	for f in range(1, floors): _floor_band(w, GH + FH * (f - 1), xs, 1.1, 1.75, .78, .16, false)
	if not loft: _wall(0, w, top, top + Roofs.LOW + .05)
	if w > 9 and not loft: city.add_fire_escape(kit.xf, w * .5 if gate.is_empty() or _sd != 1 else 8., floors, r.randi() % 2)
	for i in 2: city.add_decal("leak_%d" % (r.randi() % 4), kit.xf * Vector3(r.randf_range(1, w - 1), r.randf_range(3, top - 2), 0), kit.xf.basis.z, Vector2(3.5, 5), .9)
	city.add_decal("graffiti", kit.xf * Vector3(r.randf_range(2, w - 2), 1.6, 0), kit.xf.basis.z, Vector2(2.2, 1.6), .85, r.randi() % 16)
	var px := r.randf_range(1, w - 1)
	if not gate.is_empty() and _sd == 1: px = float(gate[1]) + 2.6 # clear of the garage door and the one beside it
	kit.tube(Mat.surf("rust", 1.2, Color(.4, .36, .33)), PackedVector3Array([Vector3(px, 0, .10), Vector3(px, top, .10)]), .06, 8)
	var dx := clampf(px + 2.2, 1., w - 1.6); kit.box(Mat.surf("paintedMetal", 1.8, Color(.32, .34, .36), {"desat": .7}), Vector3(dx, .1, -.02), Vector3(1.05, 2.2, .06), Color.WHITE, 16); kit.box(stone, Vector3(dx - .1, 0, 0), Vector3(1.25, .1, .5))
	city.add_wall_lamp(kit.xf * Transform3D(Basis.IDENTITY, Vector3(dx + .5, 2.75, .02)), r.randf() < .35)

func _roof() -> void:
	var p := rect.position; var e := rect.end; var rm := Mat.surf("roof", 3.0, Color(.6, .6, .62)); kit.quad(rm, Vector3(p.x, top, e.y), Vector3(e.x, top, e.y), Vector3(e.x, top, p.y), Vector3(p.x, top, p.y))
	var c := rect.get_center()
	var e_ := {"rect": rect, "top": top, "floors": floors, "kinds": sides, "brick": brick, "stone": stone, "seed": r.seed % 9973, "tower": Vector3.INF, "vents": [], "solid": [], "lit": [], "skylights": [], "folk": [], "next": [], "door": {}}; city.roofs.append(e_)
	if r.randf() < .42 and floors >= 4 and floors < 13: var tp := Vector3(c.x + r.randf_range(-2, 2), top, c.y + r.randf_range(-2, 2)); e_.tower = tp; city.add_water_tower(tp, r.randf_range(.85, 1.15))
	else: kit.box(brick, Vector3(c.x - 1.6, top, c.y - 1.4), Vector3(3.2, 2.4, 2.8))
	for i in 3: var q := Vector3(r.randf_range(p.x + 1, e.x - 1), top, r.randf_range(p.y + 1, e.y - 1)); e_.vents.append(q); kit.tube(Mat.surf("rust", 1., Color(.4, .38, .36)), PackedVector3Array([q, q + Vector3(0, r.randf_range(.8, 1.8), 0)]), .09, 8, Color.WHITE, -1, true)

## A collision box given in the frame of the facade being built.
func _solid(c: Vector3, s: Vector3) -> void: city.add_box(kit.xf * c, s, kit.xf.basis.get_euler().y)

# ---- ground floor -------------------------------------------------------------------------------
func _ground(w: float, shop: Dictionary) -> void:
	var type: String = shop.get("type", ["shutter", "shutter", "stoop", "shutter"][r.randi() % 4]); var ey := GH - .16
	var pier := .45; _wall(0, pier, 0, ey, stone); _wall(w - pier, w, 0, ey, stone)
	if type == "stoop":
		var dx := w * .5; _opening(dx - .7, .75, 1.4, 2.6, .5, stone); _wall(pier, dx - .7, 0, ey); _wall(dx + .7, w - pier, 0, ey); _wall(dx - .7, dx + .7, 3.35, ey, stone)
		var dm := Mat.surf("paintedMetal", 1.6, Color(.28, .20, .17), {"desat": .35}); kit.box(dm, Vector3(dx - .7, .75, -.55), Vector3(1.4, 2.2, .06)); kit.box(stone, Vector3(dx - .02, .75, -.52), Vector3(.04, 2.2, .04)); city.add_pane(kit.xf * Transform3D(Basis.IDENTITY.scaled(Vector3(1.2, .22, 1)), Vector3(dx, 3.15, -.46)), .13, 1.)
		for i in 4: kit.box(stone, Vector3(dx - 1.0, 0, 0), Vector3(2.0, .75 - i * .185, .4 + i * .3), Color.WHITE, 4); _solid(Vector3(dx, (.75 - i * .185) * .5, .2 + i * .15), Vector3(2.0, .75 - i * .185, .4 + i * .3)) # solid, and low enough each to climb
		var iron := Mat.surf("rust", 1., Color(.12, .12, .13))
		for sx in [-1., 1.]:
			_solid(Vector3(dx + sx * .97, .75, .65), Vector3(.06, 1.5, 1.24))
			kit.tube(iron, PackedVector3Array([Vector3(dx + sx * .95, .75, .1), Vector3(dx + sx * .95, 1.65, .1), Vector3(dx + sx * .95, 1.05, 1.25), Vector3(dx + sx * .95, .15, 1.25)]), .025, 6)
			for wx in [.28, .68]: var cx := lerpf(dx + sx * .7, (w - pier) if sx > 0 else pier, wx); city.add_window(kit.xf * Transform3D(Basis.IDENTITY, Vector3(cx, 2.1, .03)), r.randf(), .7 if r.randf() < .4 else 0.); _bars(cx, 2.1)
		city.add_wall_lamp(kit.xf * Transform3D(Basis.IDENTITY, Vector3(dx, 3.5, .04)), false); return
	var x0 := pier; var x1 := w - pier; var sign_y := 3.05; city.fronts.append({"at": kit.xf * Vector3(w * .5, 0, 0), "out": kit.xf.basis.z, "w": x1 - x0, "type": type, "sign": shop.get("sign", ""), "inside": shop.has("glass")})
	kit.box(trim, Vector3(x0, sign_y - .1, -.05), Vector3(x1 - x0, ey - sign_y + .1, .16), Color.WHITE, 16)
	if type == "shutter":
		var n := maxi(1, int((x1 - x0) / 3.1)); var pw := (x1 - x0) / n
		for i in n:
			var a := x0 + pw * i; kit.box(stone, Vector3(a - .08, 0, -.25), Vector3(.16, sign_y, .3), Color.WHITE, 16)
			var sm := Mat.surf(["shutter", "shutterRust", "corrugated"][r.randi() % 3], 1.6, [Color(.42, .45, .48), Color(.50, .46, .42), Color(.32, .38, .36), Color(.46, .32, .28)][r.randi() % 4], {"grime": 1., "metal": .35})
			kit.quad(sm, Vector3(a + .08, 0, -.12), Vector3(a + pw - .08, 0, -.12), Vector3(a + pw - .08, sign_y - .1, -.12), Vector3(a + .08, sign_y - .1, -.12)); kit.box(sm, Vector3(a + .08, sign_y - .42, -.12), Vector3(pw - .16, .32, .3)); kit.box(sm, Vector3(a + .08, 0, -.12), Vector3(pw - .16, .09, .06))
			if r.randf() < .75: city.add_decal("graffiti", kit.xf * Vector3(a + pw * .5, 1.4, -.12), kit.xf.basis.z, Vector2(minf(pw - .4, 2.6), 1.7), .95, r.randi() % 16)
			for k in r.randi() % 3: city.add_poster(kit.xf * Transform3D(Basis(Vector3(0, 0, 1), r.randf_range(-.04, .04)), Vector3(a + r.randf_range(.6, pw - .6), r.randf_range(1.2, 1.9), -.105)), r.randi() % 8)
		if shop.has("sign"): _sign(w, sign_y, ey, shop)
		elif r.randf() < .6: _sign(w, sign_y, ey, {"sign": ["VARGAS SHOE REPAIR", "KLINE & SONS FURS", "ORIENT IMPORTS", "GOLDFARB TAILOR", "MONTE'S RECORDS", "ALLIED PLUMBING", "STARLITE BEAUTY", "EMPIRE LOCKSMITH"][r.randi() % 8], "style": "painted", "color": Color(.75, .7, .55)})
		return
	if shop.has("glass"): _open_shop(w, x0, x1, sign_y, ey, shop); return
	_lit_shop(w, x0, x1, sign_y, ey, shop)

## A shop window with a real room behind it, and a gap where the door hangs. glass: where the windows are along this side; door: where the gap begins.
func _open_shop(w: float, x0: float, x1: float, sy: float, ey: float, shop: Dictionary) -> void:
	var frame := Mat.surf("greenMetal", 1.2, shop.get("frame", Color(.35, .36, .38)), {"desat": .8, "metal": .6}); var g0: float = shop.glass[0]; var g1: float = shop.glass[1]; var d: float = shop.get("door", -9.); var spans: Array = [[g0, g1]] if d < 0. else [[g0, d], [d + 1.15, g1]]
	if g0 > x0 + .05: _wall(x0, g0, 0, sy); _solid(Vector3((x0 + g0) * .5, 1.75, -.15), Vector3(g0 - x0, 3.5, .3))
	if g1 < x1 - .05: _wall(g1, x1, 0, sy); _solid(Vector3((x1 + g1) * .5, 1.75, -.15), Vector3(x1 - g1, 3.5, .3))
	kit.box(frame, Vector3(g0, sy - .18, -.20), Vector3(g1 - g0, .10, .16))
	for s: Array in spans:
		var a: float = s[0]; var b: float = s[1]
		if b - a < .1: continue
		_solid(Vector3((a + b) * .5, 1.75, -.15), Vector3(b - a, 3.5, .26)); kit.box(stone, Vector3(a, 0, -.26), Vector3(b - a, .5, .26), Color(.7, .7, .7)); kit.box(frame, Vector3(a, .5, -.20), Vector3(b - a, .08, .14)); var n := maxi(1, int((b - a) / 2.2))
		for k in n + 1: var x := lerpf(a, b, float(k) / n); kit.box(frame, Vector3(x - .04, .12, -.20), Vector3(.08, sy - .2, .14))
		if b - a > .3: city.add_glass(kit.xf * Vector3((a + b) * .5, sy * .5 + .2, -.13), kit.xf.basis, Vector2(b - a, sy - .6))
	for x: float in [x0, x1]: _solid(Vector3(x, 1.75, -.15), Vector3(.1, 3.5, .3))
	if shop.get("awning", false): _awning(x0, x1, sy - .1, shop.get("color", Color(.35, .06, .05)))
	_sign(w, sy, ey, shop)

func _bars(cx: float, cy: float) -> void:
	var iron := Mat.surf("rust", 1., Color(.14, .14, .15))
	for i in 6: var x := cx - .5 + i * .2; kit.box(iron, Vector3(x - .012, cy - .9, .16), Vector3(.024, 1.8, .024))
	for y in [-.8, 0., .8]: kit.box(iron, Vector3(cx - .56, cy + y, .155), Vector3(1.12, .03, .03))

## Open storefront with a modelled, lit interior.
func _lit_shop(w: float, x0: float, x1: float, sy: float, ey: float, shop: Dictionary) -> void:
	var depth := 4.2; var lc: Color = shop.get("light", Color(1, .82, .58)); var wallm := Mat.surf("tiles" if shop.type in ["diner", "deli", "laundry"] else "interior", 1.4, shop.get("wall", Color(.75, .72, .66)), {"expose": 0., "grime": .5}); var fm := Mat.surf("tiles", 1., Color(.38, .36, .33), {"expose": .25, "grime": .8}); var frame := Mat.surf("metal" if r.randf() < .3 else "greenMetal", 1.2, shop.get("frame", Color(.35, .36, .38)), {"desat": .8, "metal": .6})
	kit.quad(wallm, Vector3(x0, .12, -depth), Vector3(x1, .12, -depth), Vector3(x1, 3.3, -depth), Vector3(x0, 3.3, -depth)); kit.quad(wallm, Vector3(x0, .12, 0), Vector3(x0, .12, -depth), Vector3(x0, 3.3, -depth), Vector3(x0, 3.3, 0)); kit.quad(wallm, Vector3(x1, .12, -depth), Vector3(x1, .12, 0), Vector3(x1, 3.3, 0), Vector3(x1, 3.3, -depth))
	kit.quad(fm, Vector3(x0, .12, 0), Vector3(x1, .12, 0), Vector3(x1, .12, -depth), Vector3(x0, .12, -depth)); kit.quad(wallm, Vector3(x0, 3.3, -depth), Vector3(x1, 3.3, -depth), Vector3(x1, 3.3, 0), Vector3(x0, 3.3, 0), Color(.5, .5, .5))
	kit.box(stone, Vector3(x0, 0, -.2), Vector3(x1 - x0, .5, .2), Color(.7, .7, .7), 16)
	var door := x1 - 1.35 if r.randf() < .5 else x0 + .2; var gx := [x0, door, door + 1.15, x1]
	for i in 3:
		var a: float = gx[i]; var b: float = gx[i + 1]
		if b - a < .3: continue
		var n := 1 if i == 1 else maxi(1, int((b - a) / 2.2))
		for k in n + 1: var x := lerpf(a, b, float(k) / n); kit.box(frame, Vector3(x - .04, .12, -.14), Vector3(.08, sy - .2, .10))
		kit.box(frame, Vector3(a, sy - .18, -.14), Vector3(b - a, .10, .10)); kit.box(frame, Vector3(a, .5 if i != 1 else .12, -.14), Vector3(b - a, .10, .10)); city.add_glass(kit.xf * Vector3((a + b) * .5, sy * .5 + .2, -.09), kit.xf.basis, Vector2(b - a, sy - .6))
	var tl := Mat.emissive(lc, 7.)
	for i in 2: var z := -1.2 - i * 1.7; kit.box(tl, Vector3(lerpf(x0, x1, .15), 3.2, z), Vector3((x1 - x0) * .7, .05, .10))
	city.add_light(kit.xf * Vector3((x0 + x1) * .5, 2.6, -1.5), lc, shop.get("energy", 5.), 8.5, "flicker" if shop.get("flicker", false) else "")
	city.add_light(kit.xf * Vector3((x0 + x1) * .5, 1.9, 1.3), lc, shop.get("energy", 5.) * .32, 8., "").light_specular = .06
	var wood := Mat.surf("wood", 1.4, Color(.7, .55, .42), {"expose": 0.}); var card := Mat.surf("plaster", .9, Color.WHITE, {"expose": 0., "grime": .3, "desat": 1.}); var goods := [Color(.55, .10, .08), Color(.75, .55, .12), Color(.12, .28, .42), Color(.16, .36, .18), Color(.7, .68, .6), Color(.4, .2, .4), Color(.75, .32, .08)]
	match shop.type:
		"diner", "bar":
			kit.box(wood, Vector3(x0 + .6, .12, -2.9), Vector3(x1 - x0 - 1.8, 1.0, .6)); kit.box(Mat.surf("stone", 1., Color(.8, .8, .8), {"expose": 0., "rough_mul": .5}), Vector3(x0 + .55, 1.12, -2.98), Vector3(x1 - x0 - 1.7, .06, .76))
			var red := Mat.surf("leather", .8, Color(.40, .05, .04) if shop.type == "diner" else Color(.12, .10, .09), {"expose": 0.}); var ch := Mat.surf("shutter", .5, Color(.9, .9, .9), {"metal": .9, "expose": 0., "rough_mul": .4})
			for i in int((x1 - x0 - 2) / .8): var p := Vector3(x0 + 1. + i * .8, .12, -1.95); kit.tube(ch, PackedVector3Array([p, p + Vector3(0, .62, 0)]), .035, 8); kit.lathe(red, p + Vector3(0, .62, 0), PackedVector2Array([Vector2(.19, 0), Vector2(.21, .05), Vector2(.19, .10), Vector2(0, .115)]), 14)
			for i in 26: var x := r.randf_range(x0 + .3, x1 - .3); kit.box(card, Vector3(x, 1.7 + (i % 2) * .4, -depth + .02), Vector3(.08, r.randf_range(.16, .30), .10), goods[r.randi() % 7])
			for yy in [1.68, 2.08]: kit.box(wood, Vector3(x0 + .2, yy, -depth), Vector3(x1 - x0 - .4, .03, .24))
		"laundry":
			var wm := Mat.surf("shutter", 3., Color(.9, .9, .88), {"expose": 0., "metal": .2, "normal_power": .1})
			for i in int((x1 - x0 - .6) / .78): var p := Vector3(x0 + .3 + i * .78, .12, -depth + .02); kit.box(wm, p, Vector3(.72, 1.05, .7)); kit.xf = kit.xf * Transform3D(Basis(Vector3.RIGHT, PI / 2), p + Vector3(.36, .55, .70)); kit.lathe(Mat.surf("shutter", .5, Color(.7, .7, .72), {"metal": .9, "expose": 0., "rough_mul": .5}), Vector3.ZERO, PackedVector2Array([Vector2(.24, 0), Vector2(.24, .04), Vector2(.18, .04), Vector2(.17, .01), Vector2(0, -.06)]), 18); kit.xf = kit.xf * Transform3D(Basis(Vector3.RIGHT, PI / 2), p + Vector3(.36, .55, .70)).affine_inverse()
		_:
			for row in 3:
				var z := -depth + .05 + row * 1.25; var xa := x0 + .3; var xb := x1 - (1.6 if row > 0 else .3)
				for sh in 4 if row != 2 else 2:
					var y := .25 + sh * .46; kit.box(wood, Vector3(xa, y, z), Vector3(xb - xa, .03, .34)); var x := xa + .02
					while x < xb - .2: var bw := r.randf_range(.07, .22); kit.box(card, Vector3(x, y + .03, z + .03), Vector3(bw - .015, r.randf_range(.16, .38), .26), goods[r.randi() % 7] * r.randf_range(.6, 1.2), 16 | 4); x += bw
	if shop.get("awning", false): _awning(x0, x1, sy - .1, shop.get("color", Color(.35, .06, .05)))
	_sign(w, sy, ey, shop)

func _awning(x0: float, x1: float, y: float, c: Color) -> void:
	var m := Mat.surf("denim", 1.2, Color(1, 1, 1), {"desat": 1., "grime": 1.}); var n := int((x1 - x0) / .45); var d := 1.25
	for i in n:
		var a := lerpf(x0, x1, float(i) / n); var b := lerpf(x0, x1, float(i + 1) / n); var col := c * 1.6 if i % 2 == 0 else Color(1.0, .95, .82) * .9; var yf := y - .55
		kit.quad(m, Vector3(a, yf, d), Vector3(b, yf, d), Vector3(b, y + .35, .1), Vector3(a, y + .35, .1), col); kit.quad(m, Vector3(b, yf - .01, d), Vector3(a, yf - .01, d), Vector3(a, y + .34, .1), Vector3(b, y + .34, .1), col * .5)
		kit.quad(m, Vector3(a, yf - .22, d), Vector3(b, yf - .22, d), Vector3(b, yf, d), Vector3(a, yf, d), col)
	city.add_drips(kit.xf * Vector3((x0 + x1) * .5, y - .75, d), kit.xf.basis, x1 - x0); city.awnings.append(AABB(kit.xf * Vector3(x0, y - .6, 0), Vector3.ZERO).expand(kit.xf * Vector3(x1, y + .35, d + .3)))

func _sign(w: float, sy: float, ey: float, shop: Dictionary) -> void:
	if not shop.has("sign"): return
	var style: String = shop.get("style", "neon"); var c: Color = shop.get("color", Color(1, .25, .12)); var h := ey - sy - .08; var o := kit.xf * Transform3D(Basis.IDENTITY, Vector3(w * .5, sy + h * .5 + .02, .14))
	match style:
		"neon": kit.box(Mat.surf("metal", 1., Color(.18, .18, .2), {"desat": 1.}), Vector3(.5, sy, .1), Vector3(w - 1., h, .06), Color.WHITE, 16); city.add_neon(o.translated_local(Vector3(0, 0, .09)), shop.sign, c, h * .78, w - 1.4, shop.get("font", "Tilt"), shop.get("flicker", false))
		"box": var fm := Mat.emissive(c, 1.1); kit.box(Mat.surf("metal", 1., Color(.3, .3, .3), {"desat": 1.}), Vector3(.4, sy - .05, .08), Vector3(w - .8, h + .1, .24), Color.WHITE, 16); kit.quad(fm, Vector3(.46, sy, .325), Vector3(w - .46, sy, .325), Vector3(w - .46, sy + h, .325), Vector3(.46, sy + h, .325)); city.add_text(o.translated_local(Vector3(0, 0, .20)), shop.sign, shop.get("ink", Color(.25, .02, .02)), h * .66, w - 1.4, shop.get("font", "SpecialGothic")); city.add_light(o * Vector3(0, -.2, 1.2), c, 2.2, 7., "flicker" if shop.get("flicker", false) else "")
		_: kit.box(Mat.surf("wood", 1.6, Color(.22, .25, .24)), Vector3(.45, sy, .1), Vector3(w - .9, h, .05), Color.WHITE, 16); city.add_text(o.translated_local(Vector3(0, 0, .03)), shop.sign, c * .8, h * .55, w - 1.6, shop.get("font", "Oswald"))
