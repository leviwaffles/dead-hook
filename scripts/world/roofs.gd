class_name Roofs
## What stands on the houses, and how one gets from one to the next. Built once into each block type, after its houses: parapets, stair
## houses with a door, skylights, coops, washing, ladders where one roof is higher than its neighbour, and planks over some alleys.
## What is solid up there is only listed here. Rooftops makes it real for the block the player is in.
const LOW := 0.30                         # the edge along an alley or a yard: low enough to run over
const HIGH := 0.90                        # and along a street
const HUT := Vector3(3.2, 2.4, 2.8)
const SIDES: Array[Vector3] = [Vector3(0, 0, 1), Vector3(0, 0, -1), Vector3(1, 0, 0), Vector3(-1, 0, 0)]


static func finish(b: Place, kit: Kit) -> void:
	if b.roofs.is_empty():
		return
	for i in b.roofs.size():
		_edges(b, kit, i)
		_things(b, kit, b.roofs[i], i)
	for i in b.roofs.size():
		for j in range(i + 1, b.roofs.size()):
			_ladder(b, kit, i, j)
	for e in b.escapes:
		var foot: Vector3 = e.path[0]
		if not b.roofs.any(func(r: Dictionary) -> bool: return (r.rect as Rect2).has_point(Vector2(foot.x, foot.z))): # some end inside the house behind
			_last_ladder(b, kit, e)
	_planks(b, kit)
	for i in b.roofs.size():
		_lone(b, kit, i)


## A roof nothing leads to gets a ladder up its back wall. The towers have their service stairs.
static func _lone(b: Place, k: Kit, i: int) -> void:
	var r: Dictionary = b.roofs[i]
	if r.floors >= 9 or not r.next.is_empty() or b.climbs.any(func(c: Dictionary) -> bool: return c.high == i or c.low == i):
		return
	var s := 1
	for q: int in [1, 3, 2, 0]:
		if r.kinds[q] != "street":
			s = q
			break
	var n := -SIDES[s]
	var q: Rect2 = r.rect
	var c := q.get_center()
	var at := Vector3(c.x + q.size.x * 0.32, 0, q.end.y if s == 0 else q.position.y) if s < 2 else Vector3(q.end.x if s == 2 else q.position.x, 0, c.y + q.size.y * 0.32)
	var h: float = float(r.top) + (LOW if r.kinds[s] == "alley" else HIGH)
	rungs(k, at - n * 0.16, n, 0.5, h + 0.75)
	b.climbs.append({"kind": "ladder", "low": -1, "high": i, "path": PackedVector3Array([
		at - n * 0.95 + Vector3(0, 0.15, 0), at - n * 0.52 + Vector3(0, 0.2, 0), at - n * 0.52 + Vector3(0, h + 0.05, 0), at + n * 0.45 + Vector3(0, h + 0.05, 0), at + n * 0.95 + Vector3(0, r.top, 0)]), "face": n})


## Where two roofs stand wall to wall: [side of a, from, to] along x or z. Empty when they don't.
static func meets(a: Rect2, c: Rect2) -> Array:
	var x0 := maxf(a.position.x, c.position.x)
	var x1 := minf(a.end.x, c.end.x)
	var z0 := maxf(a.position.y, c.position.y)
	var z1 := minf(a.end.y, c.end.y)
	if x1 - x0 > 1.2:
		if absf(a.end.y - c.position.y) < 0.05:
			return [0, x0, x1]
		if absf(a.position.y - c.end.y) < 0.05:
			return [1, x0, x1]
	if z1 - z0 > 1.2:
		if absf(a.end.x - c.position.x) < 0.05:
			return [2, z0, z1]
		if absf(a.position.x - c.end.x) < 0.05:
			return [3, z0, z1]
	return []


static func _solid(r: Dictionary, at: Vector3, size: Vector3) -> void:
	r.solid.append([at + size * 0.5, size])


## A low wall round the roof, on the inside of the one the street sees. None where the neighbour is higher.
static func _edges(b: Place, k: Kit, i: int) -> void:
	var r: Dictionary = b.roofs[i]
	var q: Rect2 = r.rect
	for s in 4:
		var a := q.position.x if s < 2 else q.position.y
		var e := q.end.x if s < 2 else q.end.y
		var taller: Array = []
		for o in b.roofs:
			var m := meets(q, o.rect)
			if not m.is_empty() and m[0] == s and o.top > r.top + 0.1:
				taller.append([m[1], m[2]])
		taller.sort_custom(func(u: Array, v: Array) -> bool: return u[0] < v[0])
		var from := a
		for g: Array in taller + [[e, e]]:
			if g[0] - from > 0.3:
				_edge(k, r, s, from, g[0])
			from = maxf(from, g[1])


static func _edge(k: Kit, r: Dictionary, s: int, a: float, e: float) -> void:
	var q: Rect2 = r.rect
	var y: float = r.top
	var h: float = LOW if r.kinds[s] == "alley" else HIGH
	var t := 0.22
	var at: Vector3
	var size: Vector3
	match s:
		0: at = Vector3(a, y, q.end.y - t); size = Vector3(e - a, h, t)
		1: at = Vector3(a, y, q.position.y); size = Vector3(e - a, h, t)
		2: at = Vector3(q.end.x - t, y, a); size = Vector3(t, h, e - a)
		_: at = Vector3(q.position.x, y, a); size = Vector3(t, h, e - a)
	k.box(r.brick, at, size, Color(0.85, 0.85, 0.85), 4 | [32, 16, 2, 1][s])
	k.box(r.stone, at + Vector3(0, h - 0.02, 0) - Vector3(0.03, 0, 0.03), Vector3(size.x + 0.06, 0.07, size.z + 0.06), Color.WHITE, 4)
	_solid(r, at, size + Vector3(0, 0.05, 0))


## From the lower roof up the wall of the higher one.
static func _ladder(b: Place, k: Kit, i: int, j: int) -> void:
	var low: Dictionary = b.roofs[i]
	var up: Dictionary = b.roofs[j]
	var li := i
	var ui := j
	if low.top > up.top:
		low = b.roofs[j]
		up = b.roofs[i]
		li = j
		ui = i
	var m := meets(low.rect, up.rect)
	if m.is_empty():
		return
	if up.top - low.top < 0.1:
		low.next.append(ui)
		up.next.append(li)
		return
	if up.top - low.top > 14.0:
		return
	var n := SIDES[m[0]]                    # towards the wall
	var q: Rect2 = low.rect
	var mid: float = lerpf(m[1], m[2], 0.5)
	var c := Vector3(mid, 0, q.end.y if m[0] == 0 else q.position.y) if m[0] < 2 else Vector3(q.end.x if m[0] == 2 else q.position.x, 0, mid)
	rungs(k, c - n * 0.16, n, low.top, up.top + 1.0)
	b.climbs.append({"kind": "ladder", "low": li, "high": ui, "path": PackedVector3Array([
		c - n * 0.95 + Vector3(0, low.top, 0), c - n * 0.52 + Vector3(0, low.top + 0.05, 0), c - n * 0.52 + Vector3(0, up.top + 0.95, 0), c + n * 0.75 + Vector3(0, up.top + 0.95, 0), c + n * 0.95 + Vector3(0, up.top, 0)]), "face": n})


## An iron ladder on a wall. n points into the wall.
static func rungs(k: Kit, at: Vector3, n: Vector3, y0: float, y1: float) -> void:
	var iron := Mat.surf("rust", 1.4, Color(0.30, 0.28, 0.27))
	var side := n.cross(Vector3.UP) * 0.24
	for s: float in [-1.0, 1.0]:
		k.tube(iron, PackedVector3Array([at + side * s + Vector3(0, y0, 0), at + side * s + Vector3(0, y1, 0), at + side * s + n * 0.35 + Vector3(0, y1, 0)]), 0.022, 5)
	var y := y0 + 0.3
	while y < y1 - 0.05:
		k.tube(iron, PackedVector3Array([at - side + Vector3(0, y, 0), at + side + Vector3(0, y, 0)]), 0.013, 4)
		y += 0.32


## The fire escape ends a storey below the roof. One more ladder does the rest.
static func _last_ladder(b: Place, k: Kit, e: Dictionary) -> void:
	var r := -1
	var t: Transform3D = e.xf
	var inside := t * Vector3(e.x, 0, -1.0)
	for i in b.roofs.size():
		if (b.roofs[i].rect as Rect2).has_point(Vector2(inside.x, inside.z)):
			r = i
	if r < 0:
		return
	var roof: Dictionary = b.roofs[r]
	var out := 0.36 if roof.kinds[_side(t.basis.z)] == "alley" else 0.84 # clear of the cornice
	var h: float = LOW if out < 0.5 else HIGH
	var path: PackedVector3Array = e.path
	var x: float = e.at
	var y: float = roof.top
	var base := t * Vector3(x, 0, out)
	if e.floors > 1:
		rungs(k, base, -t.basis.z, e.from, y + h + 0.75)
	path.append_array([t * Vector3(x, e.from, out + 0.36), t * Vector3(x, y + h + 0.05, out + 0.36), t * Vector3(x, y + h + 0.05, -0.35), t * Vector3(x, y, -0.95)])
	b.climbs.append({"kind": "escape", "low": -1, "high": r, "path": path, "face": -t.basis.z})


static func _side(n: Vector3) -> int:
	for i in 4:
		if SIDES[i].dot(n) > 0.9:
			return i
	return 0


## Over one alley in some of the block types: boards, or a fat pipe.
static func _planks(b: Place, k: Kit) -> void:
	if not b is Block or b.kind not in [0, 2, 10, 12]:
		return
	for i in b.roofs.size():
		for j in b.roofs.size():
			var a: Dictionary = b.roofs[i]
			var c: Dictionary = b.roofs[j]
			var ra: Rect2 = a.rect
			var rc: Rect2 = c.rect
			if absf(rc.position.x - ra.end.x - 8.0) > 0.05 or absf(ra.position.y - rc.position.y) > 0.1 or absf(a.top - c.top) > 0.1 or ra.position.y > 0.0: # the north alley
				continue
			var y: float = float(a.top) + LOW + 0.05
			var z := ra.get_center().y + 4.0
			if b.kind in [0, 10]:
				var wood := Mat.surf("wood", 1.4, Color(0.42, 0.33, 0.24))
				for n in 2:
					k.box(wood, Vector3(ra.end.x - 0.9, y, z - 0.31 + n * 0.32), Vector3(9.8, 0.06, 0.30))
			else:
				var iron := Mat.surf("rust", 1.4, Color(0.42, 0.34, 0.30))
				k.tube(iron, PackedVector3Array([Vector3(ra.end.x - 1.4, y - 0.14, z), Vector3(rc.position.x + 1.4, y - 0.14, z)]), 0.24, 12, Color.WHITE, -1.0, true)
				for x: float in [ra.end.x - 0.12, rc.position.x + 0.12]:
					k.box(iron, Vector3(x - 0.05, y - 0.42, z - 0.28), Vector3(0.1, 0.56, 0.56))
			_solid(a, Vector3(ra.end.x - 0.9, y - 0.02, z - 0.31), Vector3(9.8, 0.08, 0.62))
			a.next.append(j)
			c.next.append(i)


# ---------------------------------------------------------------- what stands about

static func _things(b: Place, k: Kit, r: Dictionary, no: int) -> void:
	if r.has("bank"):
		Halls.on_roof(k, r)
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = int(r.seed) * 7 + 3
	var q: Rect2 = r.rect
	var y: float = r.top
	var c := q.get_center()
	if r.tower != Vector3.INF:
		var t: Vector3 = r.tower
		for d: Vector2 in [Vector2(1, 1), Vector2(-1, 1), Vector2(-1, -1), Vector2(1, -1)]:
			_solid(r, t + Vector3(d.x * 1.13 - 0.12, 0, d.y * 1.13 - 0.12), Vector3(0.24, 3.2, 0.24))
		_solid(r, t + Vector3(-1.6, 3.0, -1.6), Vector3(3.2, 3.4, 3.2))
		r.door = {}
	else: # the stair house
		var at := Vector3(c.x - HUT.x * 0.5, y, c.y - HUT.z * 0.5)
		_solid(r, at, HUT)
		var s := 1.0 if q.size.y >= q.size.x or rng.randf() < 0.5 else -1.0
		var z := c.y + s * HUT.z * 0.5
		var door := Mat.surf("paintedMetal", 1.6, Color(0.26, 0.24, 0.22), {"desat": 0.5})
		k.box(r.stone, Vector3(c.x - 0.62, y, z - 0.06 if s > 0.0 else z - 0.06), Vector3(1.24, 2.16, 0.12))
		k.box(door, Vector3(c.x - 0.5, y + 0.04, z - 0.09), Vector3(1.0, 2.04, 0.18))
		k.box(r.stone, Vector3(c.x - HUT.x * 0.5 - 0.1, y + HUT.y, c.y - HUT.z * 0.5 - 0.1), Vector3(HUT.x + 0.2, 0.1, HUT.z + 0.2))
		k.cbox(Mat.emissive(Color(1, 0.74, 0.42), 6.0), Vector3(c.x + 0.86, y + 1.95, z + s * 0.06), Vector3(0.12, 0.16, 0.1))
		r.door = {"at": Vector3(c.x, y, z + s * 0.75), "out": Vector3(0, 0, s)}
	for v: Vector3 in r.vents:
		_solid(r, v - Vector3(0.12, 0, 0.12), Vector3(0.24, 1.2, 0.24))
	# a thing in each quarter, clear of the edges, so there is always a lane along them
	var w := Vector2(maxf(0.0, q.size.x * 0.5 - 3.4), maxf(0.0, q.size.y * 0.5 - 3.4))
	var kinds := ["skylight", "coop", "washing", "chairs", "fans", "chimney", "crates", "", "mattress", "skylight", "crates", "fans"]
	for n in 4:
		var d := Vector2([-1.0, 1.0, -1.0, 1.0][n], [-1.0, -1.0, 1.0, 1.0][n])
		var kind: String = kinds[(no * 5 + n * 3 + int(r.seed)) % kinds.size()]
		if absf(d.x) * w.x < 1.0 and r.tower == Vector3.INF:
			d.x = 0.0
		var at := Vector3(c.x + d.x * w.x, y, c.y + d.y * w.y)
		if r.tower != Vector3.INF and Vector2(at.x - r.tower.x, at.z - r.tower.z).length() < 3.0:
			continue
		if r.vents.any(func(v: Vector3) -> bool: return Vector2(v.x - at.x, v.z - at.z).length() < 1.5):
			kind = "" if kind in ["coop", "skylight"] else kind
		_thing(b, k, r, kind, at, rng)


static func _thing(b: Place, k: Kit, r: Dictionary, kind: String, at: Vector3, rng: RandomNumberGenerator) -> void:
	var wood := Mat.surf("wood", 1.4, Color(0.42, 0.33, 0.24))
	var steel := Mat.surf("paintedMetal", 1.5, Color(0.40, 0.41, 0.42), {"desat": 0.7})
	match kind:
		"skylight":
			k.box(r.stone, at + Vector3(-1.1, 0, -0.75), Vector3(2.2, 0.34, 1.5))
			var on := rng.randf() < 0.5
			var lit: Material = Mat.emissive(Color(1, 0.80, 0.52), 0.9) if on else Mat.surf("paintedMetal", 1.0, Color(0.05, 0.06, 0.07))
			for s: float in [-1.0, 1.0]:
				var a := at + Vector3(-1.0, 0.34, s * 0.66)
				var e := at + Vector3(1.0, 0.34, s * 0.66)
				var u := Vector3(0, 0.36, -s * 0.66)
				if s > 0.0:
					k.quad(lit, a, e, e + u, a + u)
				else:
					k.quad(lit, e, a, a + u, e + u)
				for i in 5:
					var x := -1.0 + i * 0.5
					k.tube(steel, PackedVector3Array([at + Vector3(x, 0.35, s * 0.67), at + Vector3(x, 0.72, 0)]), 0.022, 4)
			k.tube(steel, PackedVector3Array([at + Vector3(-1.02, 0.72, 0), at + Vector3(1.02, 0.72, 0)]), 0.03, 5)
			_solid(r, at + Vector3(-1.1, 0, -0.75), Vector3(2.2, 0.6, 1.5))
			r.skylights.append(at)
			if on:
				r.lit.append(at)
		"coop":
			for x: float in [-1.0, 1.0]:
				for z: float in [-0.6, 0.6]:
					k.box(wood, at + Vector3(x - 0.05, 0, z - 0.05), Vector3(0.1, 1.75, 0.1))
			k.box(wood, at + Vector3(-1.1, 0.5, -0.7), Vector3(2.2, 0.06, 1.4))
			k.box(wood, at + Vector3(-1.15, 1.7, -0.8), Vector3(2.3, 0.07, 1.6))
			k.box(wood, at + Vector3(-1.05, 0.5, -0.66), Vector3(2.1, 1.2, 0.05))
			for i in 12:
				k.box(wood, at + Vector3(-1.0 + i * 0.18, 0.5, 0.62), Vector3(0.025, 1.2, 0.025))
			var grey := Mat.surf("plaster", 1.0, Color(0.30, 0.31, 0.35), {"grime": 0.2})
			for i in 7:
				var p := at + Vector3(rng.randf_range(-0.9, 0.9), 0.56 if i < 4 else 1.77, rng.randf_range(-0.4, 0.5))
				k.lathe(grey, p, PackedVector2Array([Vector2(0.02, 0), Vector2(0.07, 0.05), Vector2(0.06, 0.12), Vector2(0.03, 0.17), Vector2(0.035, 0.21), Vector2(0, 0.24)]), 7)
			_solid(r, at + Vector3(-1.1, 0, -0.7), Vector3(2.2, 1.76, 1.4))
			r.folk.append({"kind": "pigeons", "at": at + Vector3(0.2, 0, 1.35), "to": at})
		"washing":
			var a := at + Vector3(-1.9, 0, 0)
			var e := at + Vector3(1.9, 0, 0)
			for p: Vector3 in [a, e]:
				k.tube(steel, PackedVector3Array([p, p + Vector3(0, 2.05, 0)]), 0.035, 6)
				k.box(steel, p + Vector3(-0.03, 1.98, -0.5), Vector3(0.06, 0.05, 1.0))
				_solid(r, p - Vector3(0.06, 0, 0.06), Vector3(0.12, 2.0, 0.12))
			for z: float in [-0.42, 0.42]:
				k.tube(steel, PackedVector3Array([a + Vector3(0, 2.0, z), at + Vector3(0, 1.9, z), e + Vector3(0, 2.0, z)]), 0.008, 3)
				var x := -1.6
				while x < 1.3:
					var w := rng.randf_range(0.4, 0.8)
					var h := rng.randf_range(0.5, 1.0)
					var col: Color = [Color(0.62, 0.60, 0.56), Color(0.20, 0.26, 0.38), Color(0.42, 0.16, 0.14), Color(0.50, 0.46, 0.34)][rng.randi() % 4]
					k.box(Mat.surf("plaster", 1.4, col, {"grime": 0.2}), at + Vector3(x, 1.92 - h, z - 0.012), Vector3(w, h, 0.024))
					x += w + rng.randf_range(0.1, 0.5)
		"chairs":
			for i in 2: # two chairs that look at the street
				var p := at + Vector3(-0.5 + i * 1.0, 0, 0.1 * i)
				k.box(wood, p + Vector3(-0.22, 0.40, -0.22), Vector3(0.44, 0.04, 0.44))
				k.box(wood, p + Vector3(-0.22, 0.44, 0.18), Vector3(0.44, 0.46, 0.04))
				for x: float in [-0.2, 0.17]:
					for z: float in [-0.2, 0.17]:
						k.box(wood, p + Vector3(x, 0, z), Vector3(0.035, 0.42, 0.035))
				_solid(r, p + Vector3(-0.24, 0, -0.24), Vector3(0.48, 0.5, 0.48))
			b.add_model("plastic_crate_01", Transform3D(Basis(Vector3.UP, rng.randf()), at + Vector3(1.2, 0, 0.1)))
			r.folk.append({"kind": "couple" if rng.randf() < 0.6 else "smoker", "at": at + Vector3(0, 0, -0.95), "to": at + Vector3(0, 0, -6)})
		"fans":
			for i in 2:
				var p := at + Vector3(-0.85 + i * 1.2, 0, -0.2)
				k.box(steel, p + Vector3(-0.45, 0.12, -0.45), Vector3(0.9, 0.85, 0.9))
				k.lathe(Mat.surf("paintedMetal", 1.0, Color(0.10, 0.10, 0.11)), p + Vector3(0, 0.97, 0), PackedVector2Array([Vector2(0.38, 0), Vector2(0.38, 0.06), Vector2(0.30, 0.06), Vector2(0.06, 0.02), Vector2(0, 0.05)]), 14)
			_solid(r, at + Vector3(-1.3, 0, -0.65), Vector3(2.1, 1.0, 0.9))
		"chimney":
			k.box(r.brick, at + Vector3(-0.55, 0, -0.35), Vector3(1.1, 1.7, 0.7))
			k.box(r.stone, at + Vector3(-0.62, 1.7, -0.42), Vector3(1.24, 0.1, 0.84))
			for i in 2:
				k.lathe(Mat.surf("rust", 1.0, Color(0.42, 0.24, 0.16)), at + Vector3(-0.25 + i * 0.5, 1.8, 0), PackedVector2Array([Vector2(0.14, 0), Vector2(0.12, 0.4), Vector2(0.09, 0.4), Vector2(0.09, 0.1)]), 10)
			_solid(r, at + Vector3(-0.55, 0, -0.35), Vector3(1.1, 1.8, 0.7))
			r.folk.append({"kind": "smoker", "at": at + Vector3(0, 0, 0.75), "to": at + Vector3(0, 0, 6)})
		"crates": # things that can be dropped on somebody
			for i in 4:
				b.add_model(["wooden_crate_01", "plastic_crate_01", "cardboard_box_01", "wooden_crate_01"][i], Transform3D(Basis(Vector3.UP, rng.randf() * TAU), at + Vector3([-0.7, 0.1, 0.8, 0.2][i], 0, [-0.1, 0.5, 0.0, -0.5][i])))
		"mattress":
			k.rbox(Mat.surf("plaster", 1.2, Color(0.46, 0.42, 0.36), {"grime": 0.8}), at + Vector3(-1.0, 0.0, -0.45), Vector3(2.0, 0.18, 0.9), 0.06)
			r.folk.append({"kind": "sleeper", "at": at + Vector3(0, 0.2, 0), "to": at + Vector3(1, 0, 0)})
