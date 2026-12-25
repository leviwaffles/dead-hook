class_name Kit extends RefCounted
## Accumulates quads, boxes and tubes per material and commits them as one mesh. Corners are given counter-clockwise from outside.
class Surf:
	var v := PackedVector3Array(); var n := PackedVector3Array(); var c := PackedColorArray(); var u := PackedVector2Array(); var i := PackedInt32Array()
var surfs := {}
var xf := Transform3D.IDENTITY
var flats: Array = []; var listing := false # when listing, every flat face is remembered as [material, four corners, colour], for apart()

func s(mat: Material) -> Surf:
	if not surfs.has(mat): surfs[mat] = Surf.new()
	return surfs[mat]

func quad(mat: Material, a: Vector3, b: Vector3, c: Vector3, d: Vector3, col := Color.WHITE, uv := Rect2(0, 0, 1, 1)) -> void:
	var q := s(mat); var k := q.v.size(); a = xf * a; b = xf * b; c = xf * c; d = xf * d
	var n := (b - a).cross(d - a).normalized()
	if n == Vector3.ZERO: n = (c - b).cross(d - b).normalized()
	q.v.append(a); q.v.append(b); q.v.append(c); q.v.append(d)
	for j in 4: q.n.append(n); q.c.append(col)
	q.u.append(Vector2(uv.position.x, uv.end.y)); q.u.append(uv.end); q.u.append(Vector2(uv.end.x, uv.position.y)); q.u.append(uv.position)
	q.i.append_array([k, k + 2, k + 1, k, k + 3, k + 2])
	if listing: flats.append([mat, [k, k + 1, k + 2, k + 3], col])

## Axis-aligned box in the kit's local frame, from min corner p with size z. skip: bitmask of faces to leave out (1 -x, 2 +x, 4 -y, 8 +y, 16 -z, 32 +z)
func box(mat: Material, p: Vector3, z: Vector3, col := Color.WHITE, skip := 0) -> void:
	var a := p; var b := p + z
	if not skip & 32: quad(mat, Vector3(a.x, a.y, b.z), Vector3(b.x, a.y, b.z), b, Vector3(a.x, b.y, b.z), col)
	if not skip & 16: quad(mat, Vector3(b.x, a.y, a.z), a, Vector3(a.x, b.y, a.z), Vector3(b.x, b.y, a.z), col)
	if not skip & 2: quad(mat, Vector3(b.x, a.y, b.z), Vector3(b.x, a.y, a.z), Vector3(b.x, b.y, a.z), b, col)
	if not skip & 1: quad(mat, a, Vector3(a.x, a.y, b.z), Vector3(a.x, b.y, b.z), Vector3(a.x, b.y, a.z), col)
	if not skip & 8: quad(mat, Vector3(a.x, b.y, b.z), b, Vector3(b.x, b.y, a.z), Vector3(a.x, b.y, a.z), col)
	if not skip & 4: quad(mat, a, Vector3(b.x, a.y, a.z), Vector3(b.x, a.y, b.z), Vector3(a.x, a.y, b.z), col)

func cbox(mat: Material, c: Vector3, z: Vector3, col := Color.WHITE, skip := 0) -> void: box(mat, c - z * .5, z, col, skip)

## Round tube along a path. r may taper to r2.
func tube(mat: Material, path: PackedVector3Array, r: float, seg := 8, col := Color.WHITE, r2 := -1., caps := false) -> void:
	var q := s(mat); var k := q.v.size(); var n := path.size(); var len_ := 0.
	for i in n:
		var t := (path[mini(i + 1, n - 1)] - path[maxi(i - 1, 0)]).normalized(); var up := Vector3.UP if absf(t.y) < .9 else Vector3.RIGHT; var a := t.cross(up).normalized(); var b := a.cross(t); var rr := r if r2 < 0 else lerpf(r, r2, float(i) / (n - 1))
		if i > 0: len_ += path[i].distance_to(path[i - 1])
		for j in seg + 1: var an := TAU * j / seg; var d := a * cos(an) + b * sin(an); q.v.append(xf * (path[i] + d * rr)); q.n.append((xf.basis * d).normalized()); q.c.append(col); q.u.append(Vector2(float(j) / seg, len_))
	for i in n - 1:
		for j in seg: var p := k + i * (seg + 1) + j; q.i.append_array([p, p + seg + 1, p + 1, p + 1, p + seg + 1, p + seg + 2])
	if caps:
		for e: int in [0, n - 1]:
			var c0: int = q.v.size(); var t := (path[1] - path[0]).normalized() * (-1. if e == 0 else 1.); q.v.append(xf * path[e]); q.n.append(xf.basis * t); q.c.append(col); q.u.append(Vector2.ZERO)
			for j in seg + 1: q.v.append(q.v[k + e * (seg + 1) + j]); q.n.append(xf.basis * t); q.c.append(col); q.u.append(Vector2.ZERO)
			for j in seg: q.i.append_array([c0, c0 + 1 + j, c0 + 2 + j] if e == 0 else [c0, c0 + 2 + j, c0 + 1 + j])

## Lathe around local Y. prof: Vector2(radius, y)
func lathe(mat: Material, o: Vector3, prof: PackedVector2Array, seg := 20, col := Color.WHITE) -> void:
	var q := s(mat); var k := q.v.size(); var n := prof.size()
	for i in n:
		var t := prof[mini(i + 1, n - 1)] - prof[maxi(i - 1, 0)]; var nn := Vector2(t.y, -t.x).normalized()
		for j in seg + 1: var an := TAU * j / seg; q.v.append(xf * (o + Vector3(cos(an) * prof[i].x, prof[i].y, sin(an) * prof[i].x))); q.n.append((xf.basis * Vector3(cos(an) * nn.x, nn.y, sin(an) * nn.x)).normalized()); q.c.append(col); q.u.append(Vector2(float(j) / seg, float(i) / n))
	for i in n - 1:
		for j in seg: var p := k + i * (seg + 1) + j; q.i.append_array([p, p + 1, p + seg + 1, p + 1, p + seg + 2, p + seg + 1])

## Two different surfaces in exactly the same place flicker. The smaller one is lifted off the larger by a little over a millimetre.
## book remembers the faces of kits that were done earlier in the same place, so furniture also keeps off the walls.
## who: the piece of furniture this is; when it is put up again after a repair, its old faces are out of the way.
func apart(book: Dictionary, who := "") -> void:
	if book.has(who):
		for key: Variant in book:
			if key is Vector4i: book[key] = book[key].filter(func(r_: Array) -> bool: return r_[7] != who)
	book[who] = true
	var l := []
	for f: Array in flats:
		var q: Surf = surfs[f[0]]; var box := AABB(q.v[f[1][0]], Vector3.ZERO)
		for j in range(1, 4): box = box.expand(q.v[f[1][j]])
		var ax := box.size.min_axis_index(); if box.size[ax] > .0004: continue # aslant
		l.append([box.size[(ax + 1) % 3] * box.size[(ax + 2) % 3], box, ax, f])
	l.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
	for e: Array in l:
		var box: AABB = e[1]; var ax: int = e[2]; var f: Array = e[3]; var q: Surf = surfs[f[0]]; var out := signf(q.n[f[1][0]][ax])
		var o1 := (ax + 1) % 3; var o2 := (ax + 2) % 3; var at := box.position[ax]; var mine := []
		var a1 := box.position[o1]; var z1 := box.end[o1]; var a2 := box.position[o2]; var z2 := box.end[o2]
		for c in range(floori(a1 / 3.), floori(z1 / 3.) + 1):
			for d in range(floori(a2 / 3.), floori(z2 / 3.) + 1): mine.append(Vector4i(ax * 2 + int(out > 0.), roundi(at / .05), c, d))
		var near := []
		for key: Vector4i in mine:
			for s_ in [-1, 0, 1]:
				for w: Array in book.get(Vector4i(key.x, key.y + s_, key.z, key.w), []):
					if absf(w[0] - at) < .02 and (w[5] != f[0] or w[6] != f[2]) and minf(z1, w[2]) - maxf(a1, w[1]) > .004 and minf(z2, w[4]) - maxf(a2, w[3]) > .004: near.append(w[0])
		for turn in 12:
			var hit := false
			for w: float in near:
				if absf(w - at) < .0011: at = w + out * .0013; hit = true
			if not hit: break
		if at != box.position[ax]:
			for j: int in f[1]: var v := q.v[j]; v[ax] = at; q.v[j] = v
		var row := [at, a1, z1, a2, z2, f[0], f[2], who]
		for key: Vector4i in mine:
			if not book.has(key): book[key] = []
			book[key].append(row)
	flats.clear()

func mesh() -> ArrayMesh:
	var m := ArrayMesh.new()
	for mat in surfs:
		var q: Surf = surfs[mat]
		if q.i.is_empty(): continue
		var a := []; a.resize(Mesh.ARRAY_MAX); a[Mesh.ARRAY_VERTEX] = q.v; a[Mesh.ARRAY_NORMAL] = q.n; a[Mesh.ARRAY_COLOR] = q.c; a[Mesh.ARRAY_TEX_UV] = q.u; a[Mesh.ARRAY_INDEX] = q.i
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a); m.surface_set_material(m.get_surface_count() - 1, mat)
	return m

func commit(parent: Node, name_ := "mesh", shadow := true, vis_end := 0.) -> MeshInstance3D:
	Swing.beat()
	var mi := MeshInstance3D.new(); mi.name = name_; mi.mesh = mesh(); mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; mi.gi_mode = GeometryInstance3D.GI_MODE_STATIC
	if vis_end > 0: mi.visibility_range_end = vis_end; mi.visibility_range_end_margin = 4
	parent.add_child(mi); return mi

func _tri(q: Surf, a: int, b: int, c: int, out: Vector3) -> void:
	if (q.v[b] - q.v[a]).cross(q.v[c] - q.v[a]).dot(out) > 0.: q.i.append_array([a, c, b])
	else: q.i.append_array([a, b, c])

## Box with softened edges that catch the light: 44 triangles. p is the min corner, z the size, r the edge radius.
func rbox(mat: Material, p: Vector3, z: Vector3, r := .02, col := Color.WHITE) -> void:
	var q := s(mat); var o := q.v.size(); var h := z * .5; var c := p + h; r = minf(r, minf(h.x, minf(h.y, h.z)) * .95)
	for k in 8:
		var g := Vector3(1. if k & 1 else -1., 1. if k & 2 else -1., 1. if k & 4 else -1.)
		for a in 3: var d := Vector3.ZERO; d[a] = g[a] * r; q.v.append(xf * (c + g * (h - Vector3.ONE * r) + d)); q.n.append((xf.basis * (d / r)).normalized()); q.c.append(col); q.u.append(Vector2.ZERO)
	for a in 3:
		var b := (a + 1) % 3; var e := (a + 2) % 3; var A := 1 << a; var B := 1 << b; var E := 1 << e
		for sg in 2:
			var k := A * sg; var n := q.n[o + k * 3 + a]; var t := [o + k * 3 + a, o + (k | B) * 3 + a, o + (k | B | E) * 3 + a, o + (k | E) * 3 + a]; _tri(q, t[0], t[1], t[2], n); _tri(q, t[0], t[2], t[3], n)
			if listing: flats.append([mat, t, col])
		for m in 4: # the four edges that run along a
			var k := (B if m & 1 else 0) | (E if m & 2 else 0); var t := [o + k * 3 + b, o + (k | A) * 3 + b, o + (k | A) * 3 + e, o + k * 3 + e]; var n: Vector3 = q.n[t[0]] + q.n[t[3]]; _tri(q, t[0], t[1], t[2], n); _tri(q, t[0], t[2], t[3], n)
	for k in 8: _tri(q, o + k * 3, o + k * 3 + 1, o + k * 3 + 2, q.n[o + k * 3] + q.n[o + k * 3 + 1] + q.n[o + k * 3 + 2])

## A flat outline (z, y) pushed along x from x0 to x1, closed at both sides. smooth rounds the shading round the outline.
func extrude(mat: Material, prof: PackedVector2Array, x0: float, x1: float, smooth := false, col := Color.WHITE) -> void:
	var n := prof.size(); var area := 0.; for i in n: area += prof[i].cross(prof[(i + 1) % n])
	var sg := 1. if area > 0. else -1.; var q := s(mat); var edge := []
	for i in n: var d := prof[(i + 1) % n] - prof[i]; edge.append((Vector2(d.y, -d.x) * sg).normalized())
	for i in n:
		var j := (i + 1) % n; var o := q.v.size(); var na: Vector2 = edge[i]; var nb := na
		if smooth: # soften gentle bends, keep real corners sharp
			if na.dot(edge[i - 1]) > .5: na = (na + edge[i - 1]).normalized()
			if nb.dot(edge[j]) > .5: nb = (nb + edge[j]).normalized()
		for w: Array in [[x0, prof[i], na], [x1, prof[i], na], [x1, prof[j], nb], [x0, prof[j], nb]]: q.v.append(xf * Vector3(w[0], w[1].y, w[1].x)); q.n.append((xf.basis * Vector3(0, w[2].y, w[2].x)).normalized()); q.c.append(col); q.u.append(Vector2.ZERO)
		var out := q.n[o] + q.n[o + 2]; _tri(q, o, o + 1, o + 2, out); _tri(q, o, o + 2, o + 3, out)
	var tri := Geometry2D.triangulate_polygon(prof)
	for x: float in [x0, x1]:
		var o := q.v.size(); var nn := (xf.basis * Vector3(1. if (x == x1) == (x1 > x0) else -1., 0, 0)).normalized()
		for w in prof: q.v.append(xf * Vector3(x, w.y, w.x)); q.n.append(nn); q.c.append(col); q.u.append(Vector2.ZERO)
		for i in range(0, tri.size(), 3): _tri(q, o + tri[i], o + tri[i + 1], o + tri[i + 2], nn)
