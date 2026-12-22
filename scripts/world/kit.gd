class_name Kit extends RefCounted
## Accumulates quads, boxes and tubes per material and commits them as one mesh. Corners are given counter-clockwise from outside.
class Surf:
	var v := PackedVector3Array(); var n := PackedVector3Array(); var c := PackedColorArray(); var u := PackedVector2Array(); var i := PackedInt32Array()
var surfs := {}
var xf := Transform3D.IDENTITY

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

func mesh() -> ArrayMesh:
	var m := ArrayMesh.new()
	for mat in surfs:
		var q: Surf = surfs[mat]
		if q.i.is_empty(): continue
		var a := []; a.resize(Mesh.ARRAY_MAX); a[Mesh.ARRAY_VERTEX] = q.v; a[Mesh.ARRAY_NORMAL] = q.n; a[Mesh.ARRAY_COLOR] = q.c; a[Mesh.ARRAY_TEX_UV] = q.u; a[Mesh.ARRAY_INDEX] = q.i
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a); m.surface_set_material(m.get_surface_count() - 1, mat)
	return m

func commit(parent: Node, name_ := "mesh", shadow := true, vis_end := 0.) -> MeshInstance3D:
	var mi := MeshInstance3D.new(); mi.name = name_; mi.mesh = mesh(); mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; mi.gi_mode = GeometryInstance3D.GI_MODE_STATIC
	if vis_end > 0: mi.visibility_range_end = vis_end; mi.visibility_range_end_margin = 4
	parent.add_child(mi); return mi
