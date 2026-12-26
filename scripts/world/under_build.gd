class_name UnderBuild
## Builds everything below the street. In every piece x runs the way the trains go, z points to the platform side, and heights are those of the
## city. The street is at 0.15, the hall at -5, the platforms at -9.25 and the track bed at -10.4.
const TOP := 0.15
const H := -5.0
const P := -9.25
const B := -10.4
const HIGH := -1.7                         # ceiling of a hall
const LOW := -5.6                          # ceiling over a platform
const VAULT := -5.9                        # and of a tunnel
const OUT := -2.3                          # the wall across the track
const IN := 3.4                            # and the one on the side where there is room to walk
const EDGE := 1.62                         # where a platform ends
const BACK := 6.6                          # its wall
const LONG := 35.0                         # half a platform
const HALF := 43.0                         # half a station, with the ways down to the track
const STAIR := Rect2(-24.0, 7.2, 5.2, 1.7) # the hole in the pavement
const STAIR_END := -15.9
const DOWN := Rect2(0.0, 3.3, 6.6, 2.0)    # the hole in the floor of the hall
const FARE := -7.0                         # where the turnstiles stand
const GATES := [7.4, 8.3, 9.2, 10.1]       # and each of them
const SIDE := 11.3                         # the gate beside them
const BOOTH := Vector3(-7.0, H, 12.75)
const PIECE := 10.0


static func tile(c := Color(0.80, 0.80, 0.70)) -> Material:
	return Mat.surf("undertile", 0.9, c, {"expose": 0.0, "grime": 0.42, "rough_mul": 0.75})


static func rough(c := Color(0.40, 0.39, 0.37)) -> Material:
	return Mat.surf("concreteDirty", 2.4, c, {"expose": 0.0, "grime": 0.55})


static func iron(c := Color(0.10, 0.17, 0.14)) -> Material:
	return Mat.surf("paintedMetal", 1.3, c, {"expose": 0.0, "grime": 0.5})


static func pool() -> Material:
	if not Mat.cache.has("underpool"):
		var im := Image.create(128, 128, true, Image.FORMAT_RGBA8)
		var n := FastNoiseLite.new()
		n.seed = 4
		n.frequency = 0.022
		for y in 128:
			for x in 128:
				var q := Vector2(x - 63.5, y - 63.5) / 63.5
				var a := 1.0 - smoothstep(0.50, 0.82, q.length() + n.get_noise_2d(x, y) * 0.55)
				im.set_pixel(x, y, Color(1, 1, 1, a * (1.0 - smoothstep(0.85, 1.0, q.length()))))
		im.generate_mipmaps()
		var m := StandardMaterial3D.new()
		m.albedo_texture = ImageTexture.create_from_image(im)
		m.albedo_color = Color(0.016, 0.017, 0.018, 0.62)
		m.roughness = 0.04
		m.metallic_specular = 0.8
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		Mat.cache["underpool"] = m
	return Mat.cache["underpool"]


## Water on the floor, with an edge like water has. w: half its width.
static func puddle(k: Kit, at: Vector3, w: float) -> void:
	var a := at.x * 7.3 + at.z * 3.1
	var u := Vector3(cos(a), 0, sin(a)) * w * 1.35
	var v := Vector3(-sin(a), 0, cos(a)) * w * (0.8 + 0.3 * sin(a * 5.0))
	k.quad(pool(), at - u + v, at + u + v, at + u - v, at - u - v)


static func tags() -> Material:
	if not Mat.cache.has("undertags"):
		var m := StandardMaterial3D.new()
		m.albedo_texture = Mat.tex("tags_c")
		m.albedo_color = Color(0.7, 0.7, 0.7)
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.roughness = 0.6
		m.vertex_color_use_as_albedo = true
		Mat.cache["undertags"] = m
	return Mat.cache["undertags"]


static func solid(b: StaticBody3D, a: Vector3, z: Vector3) -> CollisionShape3D:
	var c := CollisionShape3D.new()
	var s := BoxShape3D.new()
	s.size = z
	c.shape = s
	c.position = a + z * 0.5
	b.add_child(c)
	return c


static func body(root: Node3D) -> StaticBody3D:
	var b := StaticBody3D.new()
	b.collision_layer = 1
	b.collision_mask = 0
	root.add_child(b)
	return b


## A flat slope along x, from one height to another, with its top through both points.
static func slope(b: StaticBody3D, x0: float, y0: float, x1: float, y1: float, z0: float, z1: float) -> void:
	var c := CollisionShape3D.new()
	var s := BoxShape3D.new()
	var v := Vector2(x1 - x0, y1 - y0)
	s.size = Vector3(v.length() + 0.1, 0.3, z1 - z0)
	c.shape = s
	var a := atan2(v.y, v.x)
	c.rotation.z = a if v.x > 0.0 else a - PI
	c.position = Vector3((x0 + x1) * 0.5, (y0 + y1) * 0.5, (z0 + z1) * 0.5) - c.basis.y * 0.15
	b.add_child(c)


static func steps(k: Kit, m: Material, x0: float, y0: float, x1: float, y1: float, z0: float, z1: float) -> void:
	var n := roundi(absf(y1 - y0) / 0.19)
	var go := (x1 - x0) / n
	var up := (y1 - y0) / n
	for i in n:
		var x := x0 + go * i
		k.box(m, Vector3(minf(x, x + go) - 0.01, y0 + up * (i + 1) - 0.45, z0), Vector3(absf(go) + 0.02, 0.45, z1 - z0), Color.WHITE, 4)
		k.box(Props.steel(Color(0.32, 0.31, 0.28)), Vector3(x - 0.02 if go > 0.0 else x - 0.03, y0 + up * (i + 1) - 0.004, z0 + 0.02), Vector3(0.05, 0.010, z1 - z0 - 0.04), Color.WHITE, 4)


static func light(root: Node3D, at: Vector3, c: Color, e: float, far: float) -> OmniLight3D:
	var l := OmniLight3D.new()
	l.position = at
	l.light_color = c
	l.light_energy = e
	l.omni_range = far
	l.omni_attenuation = 1.2
	l.shadow_enabled = false
	l.light_specular = 0.5
	l.light_volumetric_fog_energy = 0.25
	l.distance_fade_enabled = true
	l.distance_fade_begin = 48.0
	l.distance_fade_length = 14.0
	root.add_child(l)
	return l


static func tube_lamp(k: Kit, at: Vector3, on := true, along_x := true) -> void:
	var z := Vector3(1.5, 0.05, 0.09) if along_x else Vector3(0.09, 0.05, 1.5)
	k.cbox(Props.enamel(Color(0.42, 0.42, 0.40), 0.6), at + Vector3(0, 0.05, 0), z + Vector3(0.12, 0.02, 0.12))
	k.cbox(Mat.emissive(Color(0.86, 0.98, 0.84), 7.0 if on else 0.15), at, z)


static func text(root: Node3D, t: Transform3D, s: String, c: Color, high: float, wide: float, font := "Overpass") -> void:
	var f: Font = load("res://assets/fonts/%s.ttf" % font)
	var m := TextMesh.new()
	m.text = s
	m.font = f
	m.font_size = 64
	m.pixel_size = minf(high / 48.0, wide / maxf(f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, 64).x, 1.0))
	m.depth = 0.01
	m.curve_step = 3.0
	var key := "undertext|%s" % c
	if not Mat.cache.has(key):
		var mat := StandardMaterial3D.new()
		mat.albedo_color = c
		mat.roughness = 0.5
		Mat.cache[key] = mat
	m.material = Mat.cache[key]
	var i := MeshInstance3D.new()
	i.mesh = m
	i.transform = t
	i.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	i.visibility_range_end = 45.0
	root.add_child(i)


## A panel on a wall, facing out of it. t: x to the right, y up, z towards whoever looks at it.
static func panel(k: Kit, m: Material, t: Transform3D, w: float, h: float, uv := Rect2(0, 0, 1, 1), c := Color.WHITE) -> void:
	k.quad(m, t * Vector3(-w, -h, 0), t * Vector3(w, -h, 0), t * Vector3(w, h, 0), t * Vector3(-w, h, 0), c, uv)


static func scribble(k: Kit, t: Transform3D, no: int, s := 1.0) -> void:
	panel(k, tags(), t, 0.8 * s, 0.4 * s, Rect2((no % 4) * 0.25, (no / 4 % 4) * 0.25, 0.25, 0.25), Color(0.8, 0.8, 0.8))


static func poster(k: Kit, t: Transform3D, no: int, s := 1.2) -> void:
	if not Mat.cache.has("underposter"):
		var m := StandardMaterial3D.new()
		m.albedo_texture = Mat.tex("posters_c")
		m.albedo_color = Color(0.66, 0.66, 0.62)
		m.roughness = 0.45
		Mat.cache["underposter"] = m
	panel(k, iron(Color(0.06, 0.06, 0.06)), t, 0.36 * s, 0.49 * s)
	panel(k, Mat.cache["underposter"], t.translated_local(Vector3(0, 0, 0.012)), 0.32 * s, 0.45 * s, Rect2((no % 4) * 0.25, (no / 4 % 2) * 0.5, 0.25, 0.5))


static func bench(k: Kit, b: StaticBody3D, at: Vector3) -> void:
	var wood := Mat.surf("wood", 1.2, Color(0.30, 0.17, 0.09), {"expose": 0.0, "grime": 0.5})
	for i in 3:
		k.rbox(wood, at + Vector3(-1.1, 0.42, -0.24 + i * 0.16), Vector3(2.2, 0.045, 0.14), 0.012)
	for i in 2:
		k.rbox(wood, at + Vector3(-1.1, 0.60 + i * 0.17, 0.25), Vector3(2.2, 0.14, 0.035), 0.012)
	for x: float in [-1.0, -0.35, 0.35, 1.0]:
		k.box(iron(), at + Vector3(x - 0.025, 0, -0.22), Vector3(0.05, 0.42, 0.46))
		k.box(iron(), at + Vector3(x - 0.025, 0.42, 0.24), Vector3(0.05, 0.44, 0.05))
	solid(b, at + Vector3(-1.1, 0, -0.24), Vector3(2.2, 0.46, 0.52))


static func can(k: Kit, b: StaticBody3D, at: Vector3) -> void:
	k.lathe(Props.steel(Color(0.30, 0.31, 0.30)), at, PackedVector2Array([Vector2(0.0, 0.02), Vector2(0.22, 0.02), Vector2(0.26, 0.80), Vector2(0.28, 0.82), Vector2(0.24, 0.80), Vector2(0.20, 0.55), Vector2(0.0, 0.52)]), 16)
	solid(b, at + Vector3(-0.22, 0, -0.22), Vector3(0.44, 0.8, 0.44))


static func track(k: Kit, x0: float, x1: float) -> void:
	var steel := Props.steel(Color(0.36, 0.33, 0.30))
	var wood := Mat.surf("wood", 1.4, Color(0.13, 0.10, 0.08), {"expose": 0.0, "grime": 0.8})
	var n := maxi(1, roundi((x1 - x0) / 0.71))
	for i in n:
		var x := x0 + (x1 - x0) * (i + 0.5) / n
		k.box(wood, Vector3(x - 0.11, B, -1.22), Vector3(0.22, 0.05, 2.44), Color.WHITE, 4)
	for z: float in [-0.74, 0.74]:
		k.box(steel, Vector3(x0, B, z - 0.06), Vector3(x1 - x0, 0.02, 0.12), Color.WHITE, 7)
		k.box(steel, Vector3(x0, B + 0.02, z - 0.012), Vector3(x1 - x0, 0.06, 0.024), Color.WHITE, 7)
		k.box(steel, Vector3(x0, B + 0.08, z - 0.035), Vector3(x1 - x0, 0.03, 0.07), Color(1.9, 1.9, 1.95), 7)
	k.box(iron(Color(0.16, 0.10, 0.05)), Vector3(x0, B + 0.10, -1.62), Vector3(x1 - x0, 0.05, 0.10), Color.WHITE, 3) # the third rail, under its board
	k.box(Mat.surf("wood", 1.4, Color(0.34, 0.27, 0.12), {"expose": 0.0}), Vector3(x0, B + 0.24, -1.72), Vector3(x1 - x0, 0.03, 0.26), Color.WHITE, 3)


# ---------------------------------------------------------------- what stands in the street

## Railing, lamps and sign round a hole in the pavement. The same as on Mercer Street, wherever it is.
static func mouth(root: Node3D, name_: String) -> void:
	var k := Kit.new()
	var b := body(root)
	var i := Mat.surf("greenMetal", 1.0, Color(0.35, 0.5, 0.42))
	var a := STAIR.position
	var e := STAIR.end
	for s: Array in [[Vector3(a.x + 0.1, TOP, a.y), Vector3(e.x, TOP, a.y)], [Vector3(e.x, TOP, a.y), Vector3(e.x, TOP, e.y)], [Vector3(e.x, TOP, e.y), Vector3(a.x + 0.1, TOP, e.y)]]:
		var from: Vector3 = s[0]
		var v: Vector3 = s[1] - s[0]
		var n := int(v.length() / 0.13)
		k.tube(i, PackedVector3Array([from + Vector3(0, 1.05, 0), from + v + Vector3(0, 1.05, 0)]), 0.035, 8)
		k.tube(i, PackedVector3Array([from + Vector3(0, 0.12, 0), from + v + Vector3(0, 0.12, 0)]), 0.025, 6)
		for j in n + 1:
			k.tube(i, PackedVector3Array([from + v * (float(j) / n) + Vector3(0, 0.12, 0), from + v * (float(j) / n) + Vector3(0, 1.05, 0)]), 0.010, 4)
		var z := Vector3(maxf(absf(v.x), 0.1), 1.2, maxf(absf(v.z), 0.1))
		solid(b, from + v * 0.5 - Vector3(z.x * 0.5, 0, z.z * 0.5), z)
	for z: float in [a.y, e.y]:
		var q := Vector3(a.x + 0.1, TOP, z)
		k.tube(i, PackedVector3Array([q, q + Vector3(0, 2.7, 0)]), 0.06, 10)
		k.lathe(Mat.emissive(Color(0.15, 1, 0.42), 3.2), q + Vector3(0, 2.7, 0), PackedVector2Array([Vector2(0.05, 0), Vector2(0.15, 0.06), Vector2(0.19, 0.18), Vector2(0.15, 0.30), Vector2(0, 0.37)]), 16)
		solid(b, q - Vector3(0.06, 0, 0.06), Vector3(0.12, 2.6, 0.12))
	var l := light(root, Vector3(a.x - 0.3, TOP + 2.8, (a.y + e.y) * 0.5), Color(0.25, 1, 0.5), 2.2, 7.0)
	l.light_volumetric_fog_energy = 0.4
	k.cbox(Mat.surf("plaster", 3.0, Color(0.03, 0.03, 0.035), {"desat": 1.0}), Vector3(a.x + 0.1, 2.75, (a.y + e.y) * 0.5), Vector3(0.06, 0.42, e.y - a.y - 0.1))
	var way := Basis(Vector3.UP, -PI * 0.5)
	text(root, Transform3D(way, Vector3(a.x + 0.06, 2.82, (a.y + e.y) * 0.5)), name_ + " STATION", Color(0.9, 0.9, 0.88), 0.16, 1.4)
	text(root, Transform3D(way, Vector3(a.x + 0.06, 2.62, (a.y + e.y) * 0.5)), "THE LOOP  ·  ALL NIGHT", Color(0.9, 0.75, 0.2), 0.09, 1.4)
	# the first steps and the walls round them, so that it is a hole and not a picture of one
	var t := Mat.surf("tiles", 0.9, Color(0.85, 0.85, 0.8), {"expose": 0.2, "grime": 0.6})
	steps(k, Mat.surf("concrete", 1.5, Color(0.7, 0.7, 0.7), {"desat": 0.8, "expose": 0.6}), a.x, TOP, STAIR_END, H, a.y, e.y)
	k.quad(t, Vector3(a.x, H, a.y), Vector3(STAIR_END, H, a.y), Vector3(STAIR_END, TOP, a.y), Vector3(a.x, TOP, a.y))
	k.quad(t, Vector3(STAIR_END, H, e.y), Vector3(a.x, H, e.y), Vector3(a.x, TOP, e.y), Vector3(STAIR_END, TOP, e.y))
	k.box(t, Vector3(e.x, -1.05, a.y), Vector3(STAIR_END - e.x + 0.1, 1.05 + TOP - 0.03, e.y - a.y), Color.WHITE, 40)
	for z: float in [a.y + 0.07, e.y - 0.07]:
		k.tube(Props.steel(), PackedVector3Array([Vector3(a.x + 0.2, TOP + 0.85, z), Vector3(STAIR_END - 0.1, H + 0.95, z)]), 0.022, 8)
	light(root, Vector3(e.x + 0.4, -1.9, (a.y + e.y) * 0.5), Color(0.95, 1, 0.72), 5.0, 6.5)
	k.commit(root, "mouth", true, 130.0)
	slope(b, a.x, TOP, STAIR_END, H, a.y, e.y)
	solid(b, Vector3(a.x, H, a.y - 0.3), Vector3(STAIR_END - a.x + 0.1, TOP - H - 0.02, 0.3))
	solid(b, Vector3(a.x, H, e.y), Vector3(STAIR_END - a.x + 0.1, TOP - H - 0.02, 0.3))
	solid(b, Vector3(a.x - 0.3, H, a.y - 0.3), Vector3(0.3, TOP - H - 0.16, e.y - a.y + 0.6))


## The pavement of a block with a hole in it: whatever triangles reach into the hole are cut back to its edge. Costs nothing once it is done.
static func cut(mesh: ArrayMesh, hole: Rect2, only: Material) -> ArrayMesh:
	var out := ArrayMesh.new()
	for s in mesh.get_surface_count():
		var a := mesh.surface_get_arrays(s)
		var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var ix: PackedInt32Array = a[Mesh.ARRAY_INDEX]
		var keep := PackedInt32Array()
		var broken := []
		var whole := mesh.surface_get_material(s) != only
		if whole:
			keep = ix
		for i in range(0, 0 if whole else ix.size(), 3):
			var p := v[ix[i]]
			var q := v[ix[i + 1]]
			var r := v[ix[i + 2]]
			if maxf(p.y, maxf(q.y, r.y)) < 0.2 and minf(p.y, minf(q.y, r.y)) > 0.1 and maxf(p.x, maxf(q.x, r.x)) > hole.position.x and minf(p.x, minf(q.x, r.x)) < hole.end.x and maxf(p.z, maxf(q.z, r.z)) > hole.position.y and minf(p.z, minf(q.z, r.z)) < hole.end.y:
				broken.append([ix[i], ix[i + 1], ix[i + 2]])
			else:
				keep.append(ix[i])
				keep.append(ix[i + 1])
				keep.append(ix[i + 2])
		if not broken.is_empty():
			var n: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
			var c: PackedColorArray = a[Mesh.ARRAY_COLOR] if a[Mesh.ARRAY_COLOR] != null else PackedColorArray()
			var u: PackedVector2Array = a[Mesh.ARRAY_TEX_UV] if a[Mesh.ARRAY_TEX_UV] != null else PackedVector2Array()
			var tan: PackedFloat32Array = a[Mesh.ARRAY_TANGENT] if a[Mesh.ARRAY_TANGENT] != null else PackedFloat32Array()
			for t: Array in broken:
				var ring := PackedVector2Array([Vector2(v[t[0]].x, v[t[0]].z), Vector2(v[t[1]].x, v[t[1]].z), Vector2(v[t[2]].x, v[t[2]].z)])
				var turn := (ring[1] - ring[0]).cross(ring[2] - ring[0])
				for part: Rect2 in [Rect2(-500, -500, hole.position.x + 500.0, 1000), Rect2(hole.end.x, -500, 500.0 - hole.end.x, 1000), Rect2(hole.position.x, -500, hole.size.x, hole.position.y + 500.0), Rect2(hole.position.x, hole.end.y, hole.size.x, 500.0 - hole.end.y)]:
					var box := PackedVector2Array([part.position, Vector2(part.end.x, part.position.y), part.end, Vector2(part.position.x, part.end.y)])
					for piece: PackedVector2Array in Geometry2D.intersect_polygons(ring, box):
						var o := v.size()
						for w: Vector2 in piece:
							v.append(Vector3(w.x, v[t[0]].y, w.y))
							n.append(n[t[0]])
							if not c.is_empty():
								c.append(c[t[0]])
							if not u.is_empty():
								u.append(u[t[0]])
							if not tan.is_empty():
								for j in 4:
									tan.append(tan[int(t[0]) * 4 + j])
						for j in range(1, piece.size() - 1):
							var flip := (piece[j] - piece[0]).cross(piece[j + 1] - piece[0]) * turn < 0.0
							keep.append(o)
							keep.append(o + (j + 1 if flip else j))
							keep.append(o + (j if flip else j + 1))
			var arrays := []
			arrays.resize(Mesh.ARRAY_MAX)
			arrays[Mesh.ARRAY_VERTEX] = v
			arrays[Mesh.ARRAY_NORMAL] = n
			if not c.is_empty():
				arrays[Mesh.ARRAY_COLOR] = c
			if not u.is_empty():
				arrays[Mesh.ARRAY_TEX_UV] = u
			if not tan.is_empty():
				arrays[Mesh.ARRAY_TANGENT] = tan
			arrays[Mesh.ARRAY_INDEX] = keep
			a = arrays
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
		out.surface_set_material(out.get_surface_count() - 1, mesh.surface_get_material(s))
	return out


# ---------------------------------------------------------------- stations

## A list of small jobs, so that a station can go up over a number of frames. The last one hands out the finished thing.
static func station(root: Node3D, info: Dictionary) -> Array[Callable]:
	var b := body(root)
	var out: Array[Callable] = [_platform.bind(root, b, info), _platform_things.bind(root, b, info)]
	if not info.get("dead", false):
		out.append(_hall.bind(root, b, info))
		out.append(_fare.bind(root, b, info))
		out.append(_hall_things.bind(root, b, info))
	return out


static func _platform(root: Node3D, b: StaticBody3D, info: Dictionary) -> void:
	var dead: bool = info.get("dead", false)
	var k := Kit.new()
	var t := tile(Color(0.80, 0.80, 0.70) if not dead else Color(0.42, 0.40, 0.33))
	var band := tile(info.tint)
	var fl := rough(Color(0.46, 0.44, 0.41))
	var bed := rough(Color(0.20, 0.18, 0.16))
	k.box(bed, Vector3(-HALF, B - 0.2, OUT), Vector3(HALF * 2.0, 0.2, IN - OUT + 0.0), Color.WHITE, 4)
	for s: float in [-1.0, 1.0]:
		k.box(bed, Vector3(LONG if s > 0.0 else -HALF, B - 0.2, IN), Vector3(HALF - LONG, 0.2, BACK - IN), Color.WHITE, 4)
	k.box(fl, Vector3(-LONG, P - 0.25, EDGE), Vector3(LONG * 2.0, 0.25, BACK - EDGE))
	k.box(rough(Color(0.24, 0.22, 0.20)), Vector3(-LONG, B, EDGE + 0.35), Vector3(LONG * 2.0, P - B - 0.25, BACK - EDGE - 0.35), Color.WHITE, 12)
	k.box(Props.enamel(Color(0.70, 0.50, 0.06), 0.7), Vector3(-LONG, P, EDGE + 0.04), Vector3(LONG * 2.0, 0.006, 0.50), Color.WHITE, 4)
	# walls: across the track, behind the platform, and at both ends round the tunnel
	for q: Array in [[OUT - 0.2, false], [BACK, true]]:
		var z: float = q[0]
		var skip := 16 if not q[1] else 32
		k.box(t, Vector3(-HALF, B, z), Vector3(HALF * 2.0, LOW - B, 0.2), Color.WHITE, 15 | skip)
		var f := z + (0.2 if not q[1] else -0.012)
		k.box(band, Vector3(-HALF, P + 1.95, f), Vector3(HALF * 2.0, 0.34, 0.012), Color.WHITE, 3)
		k.box(tile(Color(0.05, 0.06, 0.06)), Vector3(-HALF, P + 1.90, f - 0.002), Vector3(HALF * 2.0, 0.05, 0.016), Color.WHITE, 3)
		k.box(tile(Color(0.05, 0.06, 0.06)), Vector3(-HALF, P + 2.29, f - 0.002), Vector3(HALF * 2.0, 0.05, 0.016), Color.WHITE, 3)
		for i in 5:
			var way := Basis(Vector3.UP, 0.0 if not q[1] else PI)
			text(root, Transform3D(way, Vector3(-30.0 + i * 15.0, P + 2.12, z + (0.22 if not q[1] else -0.02))), info.name, Color(0.88, 0.88, 0.82), 0.22, 4.0)
	for s: float in [-1.0, 1.0]:
		k.box(t, Vector3(s * HALF - 0.1, B, IN), Vector3(0.2, LOW - B, BACK - IN))
		k.box(rough(), Vector3(s * HALF - 0.1, VAULT, OUT), Vector3(0.2, LOW - VAULT, IN - OUT))
		solid(b, Vector3(s * HALF - 0.1, B, IN), Vector3(0.2, LOW - B, BACK - IN))
		# down to the track, for people with a key and a lamp
		var x0 := s * LONG
		var x1 := s * (LONG + 4.0)
		steps(k, fl, x0, P, x1, B, 4.6, BACK)
		slope(b, x0, P, x1, B, 4.6, BACK)
		k.box(rough(Color(0.30, 0.29, 0.27)), Vector3(minf(x0, x1), B, 4.5), Vector3(4.0, 0.12, 0.10))
		k.tube(iron(Color(0.42, 0.30, 0.04)), PackedVector3Array([Vector3(x0, P + 0.95, 4.55), Vector3(x1, B + 0.95, 4.55)]), 0.022, 6)
		for i in 3:
			k.tube(iron(Color(0.42, 0.30, 0.04)), PackedVector3Array([Vector3(lerpf(x0, x1, i * 0.5), lerpf(P, B, i * 0.5), 4.55), Vector3(lerpf(x0, x1, i * 0.5), lerpf(P, B, i * 0.5) + 0.95, 4.55)]), 0.018, 6)
		k.box(Props.white(), Vector3(x0 - 0.02, P + 1.5, BACK - 0.95), Vector3(0.04, 0.42, 0.75))
		text(root, Transform3D(Basis(Vector3.UP, -PI * 0.5 * s), Vector3(x0 - s * 0.03, P + 1.78, BACK - 0.58)), "DO NOT ENTER", Color(0.6, 0.04, 0.02), 0.10, 0.62)
		text(root, Transform3D(Basis(Vector3.UP, -PI * 0.5 * s), Vector3(x0 - s * 0.03, P + 1.60, BACK - 0.58)), "OR CROSS TRACKS", Color(0.05, 0.05, 0.05), 0.08, 0.62)
	var hole := Rect2(DOWN)
	var over := rough(Color(0.36, 0.35, 0.33))
	if dead:
		k.box(over, Vector3(-HALF, LOW, OUT), Vector3(HALF * 2.0, 0.2, BACK - OUT), Color.WHITE, 59)
	else:
		for r: Rect2 in [Rect2(-HALF, OUT, HALF * 2.0, hole.position.y - OUT), Rect2(-HALF, hole.end.y, HALF * 2.0, BACK - hole.end.y), Rect2(-HALF, hole.position.y, HALF + hole.position.x, hole.size.y), Rect2(hole.end.x, hole.position.y, HALF - hole.end.x, hole.size.y)]:
			k.box(over, Vector3(r.position.x, LOW, r.position.y), Vector3(r.size.x, 0.2, r.size.y), Color.WHITE, 59)
	for i in 13: # beams, and what holds them up
		var x := -42.0 + i * 7.0
		if dead or x < hole.position.x - 0.2 or x > hole.end.x + 0.2:
			k.box(iron(), Vector3(x - 0.14, LOW - 0.30, OUT), Vector3(0.28, 0.30, BACK - OUT))
		else:
			k.box(iron(), Vector3(x - 0.14, LOW - 0.30, OUT), Vector3(0.28, 0.30, hole.position.y - OUT))
		if absf(x) < LONG:
			k.box(iron(info.tint * 0.5), Vector3(x - 0.13, P, 2.62), Vector3(0.26, LOW - P - 0.3, 0.03))
			k.box(iron(info.tint * 0.5), Vector3(x - 0.13, P, 2.87), Vector3(0.26, LOW - P - 0.3, 0.03))
			k.box(iron(info.tint * 0.5), Vector3(x - 0.015, P, 2.65), Vector3(0.03, LOW - P - 0.3, 0.22))
			k.box(iron(Color(0.05, 0.05, 0.05)), Vector3(x - 0.17, P, 2.58), Vector3(0.34, 0.12, 0.36))
			solid(b, Vector3(x - 0.13, P, 2.62), Vector3(0.26, LOW - P, 0.28))
	track(k, -HALF, HALF)
	k.commit(root, "platform", false)
	solid(b, Vector3(-HALF, B - 0.5, OUT - 0.2), Vector3(HALF * 2.0, 0.5, BACK - OUT + 0.4))
	solid(b, Vector3(-LONG, B, EDGE), Vector3(LONG * 2.0, P - B, BACK - EDGE))
	solid(b, Vector3(-HALF, B, OUT - 0.3), Vector3(HALF * 2.0, LOW - B, 0.3))
	solid(b, Vector3(-HALF, B, BACK), Vector3(HALF * 2.0, LOW - B, 0.3))
	if dead:
		solid(b, Vector3(-HALF, LOW, OUT), Vector3(HALF * 2.0, 0.4, BACK - OUT))
	else:
		for r: Rect2 in [Rect2(-HALF, OUT, HALF * 2.0, hole.position.y - OUT), Rect2(-HALF, hole.end.y, HALF * 2.0, BACK - hole.end.y), Rect2(-HALF, hole.position.y, HALF + hole.position.x, hole.size.y), Rect2(hole.end.x, hole.position.y, HALF - hole.end.x, hole.size.y)]:
			solid(b, Vector3(r.position.x, LOW, r.position.y), Vector3(r.size.x, 0.2, r.size.y))
	for s: float in [-1.0, 1.0]:
		solid(b, Vector3(s * HALF - 0.1, VAULT, OUT), Vector3(0.2, 0.5, IN - OUT))


static func _platform_things(root: Node3D, b: StaticBody3D, info: Dictionary) -> void:
	var dead: bool = info.get("dead", false)
	var r := RandomNumberGenerator.new()
	r.seed = hash(info.name)
	var k := Kit.new()
	var back := Basis(Vector3.UP, PI)
	for i in 8:
		var x := -30.6 + i * 8.6
		if not dead and x > -2.5 and x < 9.0:
			continue
		if i % 2 == 0:
			bench(k, b, Vector3(x, P, BACK - 0.34))
		else:
			for j in 2:
				poster(k, Transform3D(back, Vector3(x - 0.55 + j * 1.1, P + 1.25, BACK - 0.02)), r.randi() % 8)
	for i in 6:
		poster(k, Transform3D(Basis(), Vector3(-29.0 + i * 11.3, P + 0.95, OUT + 0.02)), r.randi() % 8, 1.9)
	for i in 14:
		scribble(k, Transform3D(back, Vector3(r.randf_range(-33, 33), P + r.randf_range(0.5, 1.6), BACK - 0.03)), r.randi() % 16, r.randf_range(0.7, 1.5))
	can(k, b, Vector3(-8.2, P, BACK - 0.4))
	can(k, b, Vector3(18.0, P, BACK - 0.4))
	for i in 7: # water that has found its way down
		var q := Vector3(r.randf_range(-32, 32), P + 0.008, r.randf_range(2.6, 6.0))
		var w := r.randf_range(0.4, 1.3)
		puddle(k, q, w)
	for i in 4:
		puddle(k, Vector3(r.randf_range(-40, 40), B + 0.012, r.randf_range(-0.4, 0.4)), 0.62)
	k.tube(iron(Color(0.22, 0.10, 0.06)), PackedVector3Array([Vector3(-HALF, LOW - 0.5, BACK - 0.16), Vector3(HALF, LOW - 0.5, BACK - 0.16)]), 0.09, 10)
	k.tube(iron(Color(0.12, 0.12, 0.12)), PackedVector3Array([Vector3(-HALF, LOW - 0.36, OUT + 0.10), Vector3(HALF, LOW - 0.36, OUT + 0.10)]), 0.05, 8)
	if dead:
		for q: Vector3 in [Vector3(-14.0, P, 4.9), Vector3(10.5, P, 5.0)]: # a fire in a drum
			k.lathe(iron(Color(0.13, 0.07, 0.04)), q, PackedVector2Array([Vector2(0.0, 0.02), Vector2(0.29, 0.02), Vector2(0.30, 0.30), Vector2(0.285, 0.31), Vector2(0.30, 0.60), Vector2(0.30, 0.88), Vector2(0.27, 0.88), Vector2(0.27, 0.70), Vector2(0.0, 0.68)]), 18)
			k.lathe(Mat.emissive(Color(1.0, 0.32, 0.06), 5.0), q + Vector3(0, 0.71, 0), PackedVector2Array([Vector2(0.26, 0.0), Vector2(0.10, 0.10), Vector2(0.0, 0.05)]), 10)
			solid(b, q + Vector3(-0.28, 0, -0.28), Vector3(0.56, 0.88, 0.56))
			var fire := light(root, q + Vector3(0, 1.3, 0), Color(1.0, 0.50, 0.18), 5.0, 11.0)
			fire.add_to_group("underfire")
			var smoke := Weather.smoke(14, 1.1, 0.5, Color(1.0, 0.42, 0.10, 0.75), 1.1, 9.0, Vector3(0, 0.8, 0))
			smoke.position = q + Vector3(0, 0.85, 0)
			root.add_child(smoke)
		var cloth := Mat.surf("fabric", 0.9, Color(0.20, 0.16, 0.13), {"expose": 0.0, "grime": 0.6})
		for q: Array in [[-18.0, 5.9, 0.1], [-10.0, 5.7, -0.15], [14.5, 5.8, 0.06], [20.0, 5.9, -0.08]]: # beds
			k.xf = Transform3D(Basis(Vector3.UP, q[2]), Vector3(q[0], P, q[1]))
			k.rbox(Mat.surf("fabric", 0.8, Color(0.42, 0.38, 0.30), {"expose": 0.0, "grime": 0.7}), Vector3(-1.0, 0.0, -0.42), Vector3(2.0, 0.16, 0.84), 0.05)
			k.rbox(cloth, Vector3(-0.3, 0.13, -0.45), Vector3(1.3, 0.08, 0.9), 0.04)
			k.rbox(cloth, Vector3(-0.98, 0.15, -0.28), Vector3(0.36, 0.11, 0.56), 0.05)
			k.xf = Transform3D.IDENTITY
			solid(b, Vector3(float(q[0]) - 1.0, P, float(q[1]) - 0.42), Vector3(2.0, 0.16, 0.84))
		# the trader's counter: a door on two crates, with things on it
		var wood := Mat.surf("wood", 1.2, Color(0.34, 0.22, 0.12), {"expose": 0.0, "grime": 0.6})
		k.box(wood, Vector3(-1.3, P, 5.1), Vector3(0.5, 0.78, 0.6))
		k.box(wood, Vector3(0.8, P, 5.1), Vector3(0.5, 0.78, 0.6))
		k.box(Props.enamel(Color(0.16, 0.22, 0.20), 0.8), Vector3(-1.4, P + 0.78, 5.0), Vector3(2.8, 0.05, 0.85))
		solid(b, Vector3(-1.4, P, 5.0), Vector3(2.8, 0.84, 0.85))
		for i in 7:
			k.rbox([Props.steel(), wood, Props.red(), Props.white(), iron()][i % 5], Vector3(-1.25 + i * 0.36, P + 0.83, 5.15 + (i % 2) * 0.28), Vector3(0.18, 0.08 + 0.04 * (i % 3), 0.16), 0.01)
		k.lathe(Mat.emissive(Color(1.0, 0.72, 0.36), 6.0), Vector3(1.15, P + 0.84, 5.6), PackedVector2Array([Vector2(0.05, 0.0), Vector2(0.06, 0.12), Vector2(0.03, 0.20), Vector2(0.0, 0.20)]), 10)
		light(root, Vector3(0.9, P + 1.35, 5.2), Color(1.0, 0.70, 0.36), 2.6, 6.0)
		for q: Rect2 in [Rect2(DOWN.position.x - 6.0, 6.35, 3.0, 0.25)]: # where the stairs were, before they were bricked up
			k.box(Mat.surf("brickRed", 1.6, Color(0.44, 0.40, 0.38), {"expose": 0.0}), Vector3(q.position.x, P, q.position.y), Vector3(q.size.x, 2.6, q.size.y))
	else:
		for i in 9:
			var x := -32.0 + i * 8.0
			var on := (i + hash(info.name)) % 5 != 0
			tube_lamp(k, Vector3(x, LOW - 0.12, 2.1), on)
			if i % 2 == 0:
				var l := light(root, Vector3(x + 1.0, LOW - 0.7, 3.4), Color(0.84, 0.98, 0.80), 5.4 if on else 2.2, 12.5)
				if not on:
					l.add_to_group("underflicker")
	k.commit(root, "things", false, 90.0)


static func _hall(root: Node3D, b: StaticBody3D, info: Dictionary) -> void:
	var k := Kit.new()
	var t := tile()
	var band := tile(info.tint)
	var x0 := STAIR_END
	var x1 := 12.0
	var z0 := 2.9
	var z1 := 13.6
	var fl := rough(Color(0.50, 0.48, 0.44))
	for r: Rect2 in [Rect2(x0, z0, x1 - x0, DOWN.position.y - z0), Rect2(x0, DOWN.end.y, x1 - x0, z1 - DOWN.end.y), Rect2(x0, DOWN.position.y, DOWN.position.x - x0, DOWN.size.y), Rect2(DOWN.end.x, DOWN.position.y, x1 - DOWN.end.x, DOWN.size.y)]:
		k.box(fl, Vector3(r.position.x, H - 0.4, r.position.y), Vector3(r.size.x, 0.4, r.size.y), Color.WHITE, 4)
		solid(b, Vector3(r.position.x, H - 0.4, r.position.y), Vector3(r.size.x, 0.4, r.size.y))
	k.box(rough(Color(0.52, 0.51, 0.47)), Vector3(x0, HIGH, z0), Vector3(x1 - x0, 0.2, z1 - z0), Color.WHITE, 59)
	solid(b, Vector3(x0, HIGH, z0), Vector3(x1 - x0, 0.3, z1 - z0))
	var up := HIGH - H
	k.box(t, Vector3(x0, H, z0 - 0.2), Vector3(x1 - x0, up, 0.2), Color.WHITE, 31)
	k.box(t, Vector3(x0, H, z1), Vector3(x1 - x0, up, 0.2), Color.WHITE, 47)
	k.box(t, Vector3(x1, H, z0), Vector3(0.2, up, z1 - z0), Color.WHITE, 62)
	for q: Array in [[z0, STAIR.position.y], [STAIR.end.y, z1]]:
		k.box(t, Vector3(x0 - 0.2, H, q[0]), Vector3(0.2, up, float(q[1]) - float(q[0])), Color.WHITE, 61)
		k.box(band, Vector3(x0, H + 1.95, q[0]), Vector3(0.012, 0.34, float(q[1]) - float(q[0])), Color.WHITE, 49)
		solid(b, Vector3(x0 - 0.3, H, q[0]), Vector3(0.3, up, float(q[1]) - float(q[0])))
	k.box(band, Vector3(x0, H + 1.95, z0), Vector3(x1 - x0, 0.34, 0.012), Color.WHITE, 19)
	k.box(band, Vector3(x0, H + 1.95, z1 - 0.012), Vector3(x1 - x0, 0.34, 0.012), Color.WHITE, 35)
	k.box(band, Vector3(x1 - 0.012, H + 1.95, z0), Vector3(0.012, 0.34, z1 - z0), Color.WHITE, 50)
	solid(b, Vector3(x0, H, z0 - 0.3), Vector3(x1 - x0, up, 0.3))
	solid(b, Vector3(x0, H, z1), Vector3(x1 - x0, up, 0.3))
	solid(b, Vector3(x1, H, z0), Vector3(0.3, up, z1 - z0))
	for i in 5:
		k.box(iron(), Vector3(x0 + 2.0 + i * 5.9, HIGH - 0.24, z0), Vector3(0.24, 0.24, z1 - z0))
	for x: float in [-10.0, 9.4]:
		k.box(tile(Color(0.70, 0.70, 0.62)), Vector3(x - 0.24, H, 9.6), Vector3(0.48, up, 0.48))
		solid(b, Vector3(x - 0.24, H, 9.6), Vector3(0.48, up, 0.48))
	# down to the platform
	steps(k, Mat.surf("concrete", 1.5, Color(0.6, 0.6, 0.6), {"desat": 0.8, "expose": 0.0}), DOWN.position.x, H, DOWN.end.x, P, DOWN.position.y, DOWN.end.y)
	slope(b, DOWN.position.x, H, DOWN.end.x, P, DOWN.position.y, DOWN.end.y)
	for z: float in [DOWN.position.y, DOWN.end.y]:
		var out := z - 0.12 if z < 4.0 else z
		k.box(t, Vector3(DOWN.position.x, P, out), Vector3(DOWN.size.x, LOW - P + 0.6, 0.12)) # what carries it
		solid(b, Vector3(DOWN.position.x, P, out), Vector3(DOWN.size.x, H - P, 0.12))
		k.tube(Props.steel(), PackedVector3Array([Vector3(DOWN.position.x, H + 0.92, z), Vector3(DOWN.end.x, P + 0.92, z)]), 0.024, 8)
	k.box(t, Vector3(DOWN.position.x - 0.12, P, DOWN.position.y - 0.12), Vector3(0.12, LOW - P + 0.6, DOWN.size.y + 0.24))
	solid(b, Vector3(DOWN.position.x - 0.12, P, DOWN.position.y - 0.12), Vector3(0.12, H - P - 0.05, DOWN.size.y + 0.24))
	for q: Array in [[Vector3(DOWN.position.x, H, DOWN.position.y), Vector3(DOWN.end.x, H, DOWN.position.y)], [Vector3(DOWN.position.x, H, DOWN.end.y), Vector3(DOWN.end.x, H, DOWN.end.y)], [Vector3(DOWN.end.x, H, DOWN.position.y), Vector3(DOWN.end.x, H, DOWN.end.y)]]:
		var a: Vector3 = q[0]
		var v: Vector3 = q[1] - q[0]
		for y: float in [0.08, 1.02]:
			k.tube(iron(), PackedVector3Array([a + Vector3(0, y, 0), a + v + Vector3(0, y, 0)]), 0.026, 6)
		for i in int(v.length() / 0.14) + 1:
			k.tube(iron(), PackedVector3Array([a + v.normalized() * i * 0.14 + Vector3(0, 0.08, 0), a + v.normalized() * i * 0.14 + Vector3(0, 1.02, 0)]), 0.009, 4)
		solid(b, a - Vector3(0.05, 0, 0.05), v + Vector3(0.1, 1.05, 0.1))
	k.commit(root, "hall", false)


static func _fare(root: Node3D, b: StaticBody3D, info: Dictionary) -> void:
	var k := Kit.new()
	var steel := Props.steel(Color(0.40, 0.41, 0.42))
	var bars := iron(Color(0.12, 0.13, 0.13))
	for q: Array in [[2.9, float(GATES[0]) - 0.45], [SIDE + 0.65, 12.0]]: # bars from the wall to the turnstiles
		var n := int((float(q[1]) - float(q[0])) / 0.13)
		for i in n + 1:
			k.tube(bars, PackedVector3Array([Vector3(FARE, H, float(q[0]) + i * 0.13), Vector3(FARE, H + 2.3, float(q[0]) + i * 0.13)]), 0.013, 5)
		for y: float in [0.12, 1.15, 2.25]:
			k.box(bars, Vector3(FARE - 0.02, H + y, q[0]), Vector3(0.04, 0.05, float(q[1]) - float(q[0])))
		solid(b, Vector3(FARE - 0.06, H, q[0]), Vector3(0.12, HIGH - H, float(q[1]) - float(q[0])))
	for i in GATES.size() + 1: # the cases between the ways through
		var z := float(GATES[0]) - 0.45 + i * 0.9
		k.rbox(steel, Vector3(FARE - 0.55, H, z - 0.12), Vector3(1.1, 0.98, 0.24), 0.04)
		k.rbox(Props.enamel(Color(0.05, 0.05, 0.05)), Vector3(FARE - 0.50, H + 0.985, z - 0.05), Vector3(0.10, 0.02, 0.10), 0.005)
		solid(b, Vector3(FARE - 0.55, H, z - 0.12), Vector3(1.1, 1.0, 0.24))
		if i < GATES.size():
			var hub := Vector3(FARE + 0.05, H + 0.84, z + 0.13)
			for j in 3:
				var a := TAU * j / 3.0 - PI * 0.5 + 0.0
				k.tube(Props.steel(Color(0.62, 0.62, 0.62)), PackedVector3Array([hub, hub + Vector3(0.10 * cos(a), 0.36 * sin(a) + 0.0, 0.30 + 0.24 * absf(cos(a)))]) if j > 0 else PackedVector3Array([hub, hub + Vector3(0, 0, 0.62)]), 0.018, 6)
			var c := solid(b, Vector3(FARE - 0.05, H, z + 0.12), Vector3(0.12, 1.0, 0.66))
			c.name = "arm%d" % i
	# a gate wide enough for a carriage, which nobody locks
	for q: Array in [[SIDE - 0.65, 0.05], [SIDE + 0.60, 0.05]]:
		k.box(bars, Vector3(FARE - 0.03, H, q[0]), Vector3(0.06, 2.3, q[1]))
	var gate := StaticBody3D.new()
	gate.name = "gate"
	gate.position = Vector3(FARE, H, SIDE - 0.60)
	root.add_child(gate)
	var g := Kit.new()
	for i in 10:
		g.tube(bars, PackedVector3Array([Vector3(0, 0.08, 0.04 + i * 0.125), Vector3(0, 1.32, 0.04 + i * 0.125)]), 0.012, 5)
	for y: float in [0.08, 0.72, 1.32]:
		g.box(bars, Vector3(-0.02, y, 0.0), Vector3(0.04, 0.05, 1.19))
	g.box(Props.white(), Vector3(-0.035, 0.90, 0.35), Vector3(0.07, 0.20, 0.5))
	g.commit(gate, "bars", false, 60.0)
	solid(gate, Vector3(-0.03, 0, 0), Vector3(0.06, 1.35, 1.19))
	text(gate, Transform3D(Basis(Vector3.UP, -PI * 0.5), Vector3(-0.045, 1.0, 0.6)), "SERVICE", Color(0.55, 0.04, 0.03), 0.08, 0.42)
	# the token booth: steel to the hip, thick glass above
	var a := BOOTH + Vector3(-1.5, 0, -0.75)
	var sz := Vector3(3.0, 0, 1.6)
	var red := Props.enamel(Color(0.20, 0.035, 0.03), 0.6)
	k.box(red, a, Vector3(sz.x, 1.05, 0.10))
	k.box(red, a, Vector3(0.10, 1.05, sz.z))
	k.box(red, a + Vector3(sz.x - 0.10, 0, 0), Vector3(0.10, 1.05, sz.z))
	k.box(steel, a + Vector3(-0.12, 1.05, 0.0), Vector3(0.34, 0.05, sz.z))
	k.box(red, a + Vector3(0, 2.25, 0), Vector3(sz.x, 0.55, 0.10))
	k.box(red, a + Vector3(0, 2.25, 0), Vector3(0.10, 0.55, sz.z))
	k.box(red, a + Vector3(sz.x - 0.10, 2.25, 0), Vector3(0.10, 0.55, sz.z))
	k.box(rough(), a + Vector3(0, 2.75, 0), Vector3(sz.x, 0.05, sz.z))
	for q: Vector3 in [Vector3(0, 1.05, 0), Vector3(sz.x - 0.08, 1.05, 0), Vector3(1.46, 1.05, 0)]:
		k.box(steel, a + q, Vector3(0.08, 1.2, 0.08))
	var glass := Mat.glass(0.12)
	k.quad(glass, a + Vector3(0.0, 1.10, 0.05), a + Vector3(sz.x, 1.10, 0.05), a + Vector3(sz.x, 2.25, 0.05), a + Vector3(0.0, 2.25, 0.05))
	k.quad(glass, a + Vector3(0.05, 1.10, 0), a + Vector3(0.05, 1.10, sz.z), a + Vector3(0.05, 2.25, sz.z), a + Vector3(0.05, 2.25, 0))
	solid(b, a, Vector3(sz.x, 2.8, sz.z))
	tube_lamp(k, a + Vector3(1.5, 2.66, 0.8))
	light(root, a + Vector3(1.2, 2.1, 0.6), Color(1.0, 0.93, 0.74), 2.0, 4.5)
	text(root, Transform3D(Basis(Vector3.UP, -PI * 0.5), a + Vector3(-0.02, 2.52, 0.8)), "TOKENS", Color(0.92, 0.80, 0.34), 0.24, 1.3)
	text(root, Transform3D(Basis(Vector3.UP, PI), a + Vector3(1.5, 2.52, -0.02)), "TOKENS  $1", Color(0.92, 0.80, 0.34), 0.22, 2.6)
	text(root, Transform3D(Basis(Vector3.UP, -PI * 0.5), Vector3(FARE - 0.1, HIGH - 0.42, 8.8)), "TO TRAINS", Color(0.90, 0.90, 0.86), 0.22, 2.4)
	k.box(iron(Color(0.02, 0.02, 0.02)), Vector3(FARE - 0.08, HIGH - 0.62, 7.0), Vector3(0.10, 0.40, 3.6))
	var _i := info
	k.commit(root, "fare", false, 60.0)


static func _hall_things(root: Node3D, b: StaticBody3D, info: Dictionary) -> void:
	var r := RandomNumberGenerator.new()
	r.seed = hash(info.name) + 5
	var k := Kit.new()
	var back := Basis(Vector3.UP, PI)
	for i in 6:
		var x := -14.4 + i * 1.5
		poster(k, Transform3D(Basis(), Vector3(x, H + 1.25, 2.92)), r.randi() % 8)
	for i in 5:
		poster(k, Transform3D(back, Vector3(1.0 + i * 2.1, H + 1.25, 13.58)), r.randi() % 8)
	for i in 10:
		scribble(k, Transform3D(back, Vector3(r.randf_range(-15, 11), H + r.randf_range(0.6, 1.6), 13.585)), r.randi() % 16, r.randf_range(0.6, 1.3))
		scribble(k, Transform3D(Basis(), Vector3(r.randf_range(-15, 11), H + r.randf_range(0.6, 1.6), 2.915)), r.randi() % 16, r.randf_range(0.6, 1.3))
	# the map of the line, in its frame
	k.box(Props.steel(), Vector3(-12.6, H + 0.75, 13.52), Vector3(1.7, 1.25, 0.07))
	k.box(Props.white(), Vector3(-12.52, H + 0.82, 13.505), Vector3(1.54, 1.10, 0.02))
	var ink := iron(Color(0.70, 0.30, 0.04))
	for q: Array in [[Vector3(-12.3, H + 1.0, 13.497), Vector3(1.1, 0.04, 0.01)], [Vector3(-12.3, H + 1.7, 13.497), Vector3(1.1, 0.04, 0.01)], [Vector3(-12.3, H + 1.0, 13.497), Vector3(0.04, 0.72, 0.01)], [Vector3(-11.22, H + 1.0, 13.497), Vector3(0.04, 0.72, 0.01)]]:
		k.box(ink, q[0], q[1])
	text(root, Transform3D(back, Vector3(-11.75, H + 1.36, 13.49)), "THE LOOP", Color(0.10, 0.10, 0.10), 0.12, 0.8)
	can(k, b, Vector3(-13.6, H, 13.1))
	can(k, b, Vector3(10.8, H, 13.1))
	for i in 5:
		var w := r.randf_range(0.4, 1.4)
		puddle(k, Vector3(r.randf_range(-13, 10), H + 0.008, r.randf_range(7.2, 12.5)), w)
	for q: Array in [[-11.5, 8.0, true], [-6.6, 8.0, true], [-1.6, 8.6, false], [4.0, 8.0, true], [9.4, 7.4, true]]:
		tube_lamp(k, Vector3(q[0], HIGH - 0.10, q[1]), q[2], false)
		var l := light(root, Vector3(q[0], HIGH - 0.6, q[1]), Color(0.86, 0.98, 0.82), 3.6 if q[2] else 1.4, 9.0)
		if not q[2]:
			l.add_to_group("underflicker")
	var word := Transform3D(Basis(Vector3.UP, -PI * 0.5), Vector3(-0.13 + DOWN.position.x, HIGH - 0.36, 4.3))
	k.box(iron(Color(0.02, 0.02, 0.02)), Vector3(DOWN.position.x - 0.10, HIGH - 0.56, 3.0), Vector3(0.10, 0.40, 2.6))
	text(root, word, "DOWN  ·  ALL STOPS", Color(0.90, 0.90, 0.86), 0.16, 2.3)
	k.box(iron(Color(0.02, 0.02, 0.02)), Vector3(STAIR_END + 0.05, HIGH - 0.50, 7.2), Vector3(0.10, 0.34, 1.7))
	text(root, Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(STAIR_END + 0.17, HIGH - 0.33, 8.05)), "EXIT", Color(0.95, 0.30, 0.18), 0.2, 1.2)
	var probe := ReflectionProbe.new()
	probe.position = Vector3(-2.0, -3.2, 8.2)
	probe.size = Vector3(28.0, 3.4, 10.8)
	probe.interior = true
	probe.box_projection = true
	probe.ambient_mode = ReflectionProbe.AMBIENT_DISABLED
	probe.update_mode = ReflectionProbe.UPDATE_ONCE
	probe.max_distance = 30.0
	probe.intensity = 0.7
	root.add_child(probe)
	k.commit(root, "hall_things", false, 60.0)


# ---------------------------------------------------------------- tunnel

static var pieces := {}
static func piece_mesh(open: bool, door := false) -> ArrayMesh:
	var key: Variant = "door" if door else open
	if pieces.has(key):
		return pieces[key]
	var k := Kit.new()
	var h := PIECE * 0.5
	var wall := rough(Color(0.30, 0.28, 0.26))
	var dark := rough(Color(0.17, 0.155, 0.14))
	k.box(dark, Vector3(-h, B - 0.1, OUT), Vector3(PIECE, 0.1, IN - OUT), Color.WHITE, 55)
	if door: # the way up to the garage, on the side where there is room to walk
		k.box(wall, Vector3(-h, B, IN), Vector3(DOOR0 + h, VAULT - B - 0.7, 0.1), Color.WHITE, 15)
		k.box(wall, Vector3(DOOR1, B, IN), Vector3(h - DOOR1, VAULT - B - 0.7, 0.1), Color.WHITE, 15)
		k.box(wall, Vector3(DOOR0, B + Tunnel.TALL, IN), Vector3(DOOR1 - DOOR0, VAULT - B - 0.7 - Tunnel.TALL, 0.1), Color.WHITE, 11)
		for x: float in [DOOR0 - 0.10, DOOR1]:
			k.box(iron(Color(0.13, 0.11, 0.09)), Vector3(x, B, IN - 0.05), Vector3(0.10, Tunnel.TALL + 0.1, 0.12))
		k.box(iron(Color(0.13, 0.11, 0.09)), Vector3(DOOR0, B + Tunnel.TALL, IN - 0.05), Vector3(DOOR1 - DOOR0, 0.10, 0.12))
	else:
		k.box(wall, Vector3(-h, B, IN), Vector3(PIECE, VAULT - B - 0.7, 0.1), Color.WHITE, 47)
	k.quad(wall, Vector3(h, VAULT - 0.7, IN), Vector3(-h, VAULT - 0.7, IN), Vector3(-h, VAULT, IN - 0.7), Vector3(h, VAULT, IN - 0.7))
	k.quad(wall, Vector3(-h, VAULT - 0.7, OUT), Vector3(h, VAULT - 0.7, OUT), Vector3(h, VAULT, OUT + 0.7), Vector3(-h, VAULT, OUT + 0.7))
	k.box(dark, Vector3(-h, VAULT, OUT + 0.7), Vector3(PIECE, 0.1, IN - OUT - 1.4), Color.WHITE, 59)
	var gap := 0.9 if open else 0.55 # a way out, or a place to stand while a train goes by
	var tall := 2.3 if open else 2.05
	k.box(wall, Vector3(-h, B, OUT - 0.1), Vector3(h - gap, VAULT - B - 0.7, 0.1), Color.WHITE, 31)
	k.box(wall, Vector3(gap, B, OUT - 0.1), Vector3(h - gap, VAULT - B - 0.7, 0.1), Color.WHITE, 31)
	k.box(wall, Vector3(-gap, B + tall, OUT - 0.1), Vector3(gap * 2.0, VAULT - B - 0.7 - tall, 0.1), Color.WHITE, 27)
	if not open:
		k.quad(dark, Vector3(-gap, B, OUT - 0.75), Vector3(gap, B, OUT - 0.75), Vector3(gap, B + tall, OUT - 0.75), Vector3(-gap, B + tall, OUT - 0.75))
		k.quad(wall, Vector3(-gap, B, OUT), Vector3(-gap, B, OUT - 0.75), Vector3(-gap, B + tall, OUT - 0.75), Vector3(-gap, B + tall, OUT))
		k.quad(wall, Vector3(gap, B, OUT - 0.75), Vector3(gap, B, OUT), Vector3(gap, B + tall, OUT), Vector3(gap, B + tall, OUT - 0.75))
		k.quad(dark, Vector3(-gap, B + tall, OUT - 0.75), Vector3(gap, B + tall, OUT - 0.75), Vector3(gap, B + tall, OUT), Vector3(-gap, B + tall, OUT))
		k.quad(dark, Vector3(-gap, B, OUT), Vector3(gap, B, OUT), Vector3(gap, B, OUT - 0.75), Vector3(-gap, B, OUT - 0.75))
	if not open:
		k.box(Mat.emissive(Color(0.25, 0.45, 1.0), 6.0), Vector3(-0.06, B + tall + 0.06, OUT), Vector3(0.12, 0.09, 0.07))
	for z: float in [-gap - 0.08, gap]:
		k.box(Props.enamel(Color(0.62, 0.62, 0.56), 0.8), Vector3(z, B, OUT - 0.02), Vector3(0.08, tall, 0.04))
	for x: float in [-h, 0.0]: # ribs
		if x == 0.0:
			k.box(iron(Color(0.09, 0.085, 0.08)), Vector3(x - 0.11, VAULT - 0.22, OUT + 0.6), Vector3(0.22, 0.22, IN - OUT - 1.2))
			continue
		k.box(iron(Color(0.09, 0.085, 0.08)), Vector3(x - 0.13, B, OUT), Vector3(0.26, VAULT - B - 0.6, 0.14))
		k.box(iron(Color(0.09, 0.085, 0.08)), Vector3(x - 0.13, B, IN - 0.14), Vector3(0.26, VAULT - B - 0.6, 0.14))
		k.box(iron(Color(0.09, 0.085, 0.08)), Vector3(x - 0.13, VAULT - 0.25, OUT + 0.5), Vector3(0.26, 0.25, IN - OUT - 1.0))
	for q: Array in [[B + 2.55, 0.055], [B + 2.75, 0.035], [B + 2.88, 0.035]]:
		k.tube(iron(Color(0.13, 0.11, 0.10)), PackedVector3Array([Vector3(-h, q[0], IN - 0.12), Vector3(h, q[0], IN - 0.12)]), q[1], 7)
	for q: Array in ([[-h, DOOR0 - 0.25], [DOOR1 + 0.25, h]] if door else [[-h, h]]):
		k.tube(iron(Color(0.20, 0.09, 0.05)), PackedVector3Array([Vector3(q[0], B + 0.28, IN - 0.2), Vector3(q[1], B + 0.28, IN - 0.2)]), 0.10, 9)
	k.box(Mat.emissive(Color(1.0, 0.74, 0.40), 7.0), Vector3(2.4, B + 2.25, IN - 0.16), Vector3(0.16, 0.10, 0.08))
	k.box(iron(), Vector3(2.36, B + 2.35, IN - 0.22), Vector3(0.24, 0.04, 0.22))
	puddle(k, Vector3(-2.2, B + 0.012, 2.3), 0.85)
	puddle(k, Vector3(3.4, B + 0.010, 0.0), 0.55)
	if not door:
		scribble(k, Transform3D(Basis(Vector3.UP, PI), Vector3(-1.4, B + 1.35, IN - 0.02)), 5, 1.5)
	track(k, -h, h)
	pieces[key] = k.mesh()
	return pieces[key]


const DOOR0 := -2.873                      # where the way up to the garage is, in its piece
const DOOR1 := -0.473


static func piece(long: float, open: bool, lamp: bool, door := false) -> Node3D:
	var root := Node3D.new()
	var i := MeshInstance3D.new()
	i.mesh = piece_mesh(open, door)
	i.scale.x = long / PIECE
	i.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	i.visibility_range_end = 120.0
	root.add_child(i)
	var b := body(root)
	var h := long * 0.5
	var gap := (0.9 if open else 0.55) * long / PIECE
	solid(b, Vector3(-h, B - 0.5, OUT - 0.9), Vector3(long, 0.5, IN - OUT + 1.2))
	if door:
		solid(b, Vector3(-h, B, IN), Vector3(DOOR0 + h, VAULT - B, 0.2))
		solid(b, Vector3(DOOR1, B, IN), Vector3(h - DOOR1, VAULT - B, 0.2))
		solid(b, Vector3(DOOR0, B + Tunnel.TALL, IN), Vector3(DOOR1 - DOOR0, VAULT - B - Tunnel.TALL, 0.2))
	else:
		solid(b, Vector3(-h, B, IN), Vector3(long, VAULT - B, 0.3))
	solid(b, Vector3(-h, VAULT, OUT - 0.9), Vector3(long, 0.4, IN - OUT + 1.2))
	solid(b, Vector3(-h, B, OUT - 0.3), Vector3(h - gap, VAULT - B, 0.3))
	solid(b, Vector3(gap, B, OUT - 0.3), Vector3(h - gap, VAULT - B, 0.3))
	solid(b, Vector3(-gap, B + 2.3, OUT - 0.3), Vector3(gap * 2.0, VAULT - B - 2.3, 0.3))
	if not open:
		solid(b, Vector3(-gap - 0.3, B, OUT - 1.05), Vector3(gap * 2.0 + 0.6, VAULT - B, 0.3))
		for s: float in [-1.0, 1.0]:
			solid(b, Vector3(s * gap - (0.3 if s < 0.0 else 0.0), B, OUT - 0.8), Vector3(0.3, VAULT - B, 0.6))
	if not open: # the blue lamp over every place to stand
		var l := light(root, Vector3(0, B + 2.12, OUT + 0.14), Color(0.30, 0.52, 1.0), 1.5, 3.6)
		l.distance_fade_enabled = true
		l.distance_fade_begin = 28.0
		l.distance_fade_length = 10.0
	if lamp:
		light(root, Vector3(2.4 * long / PIECE, B + 2.3, IN - 0.7), Color(1.0, 0.72, 0.38), 3.6, 12.0)
	return root


## A narrow way out of the tunnel: from the wall across the track, long metres deep, with a room or a ladder at its end.
static func passage(deep: float, end: Vector2, bright := true) -> Node3D:
	var root := Node3D.new()
	var b := body(root)
	var k := Kit.new()
	var wall := Mat.surf("brickDark", 1.8, Color(0.46, 0.43, 0.40), {"expose": 0.0, "grime": 0.5})
	var fl := rough(Color(0.26, 0.24, 0.22))
	var w := 0.9
	var high := 2.3
	var z0 := OUT - 0.1
	var z1 := OUT - deep
	k.box(fl, Vector3(-w, B - 0.1, z1), Vector3(w * 2.0, 0.1, z0 - z1), Color.WHITE, 55)
	k.box(fl, Vector3(-w, B + high, z1), Vector3(w * 2.0, 0.1, z0 - z1), Color.WHITE, 59)
	k.box(wall, Vector3(-w - 0.1, B, z1), Vector3(0.1, high, z0 - z1), Color.WHITE, 61)
	k.box(wall, Vector3(w, B, z1), Vector3(0.1, high, z0 - z1), Color.WHITE, 62)
	solid(b, Vector3(-w - 0.4, B - 0.5, z1), Vector3(w * 2.0 + 0.8, 0.5, z0 - z1))
	solid(b, Vector3(-w - 0.4, B + high, z1), Vector3(w * 2.0 + 0.8, 0.4, z0 - z1 - 0.2))
	for s: float in [-1.0, 1.0]:
		solid(b, Vector3(s * w - (0.4 if s < 0.0 else 0.0), B, z1), Vector3(0.4, high, z0 - z1 - 0.2))
	# the room
	var x0 := -end.x * 0.5
	var x1 := end.x * 0.5
	var z2 := z1 - end.y
	var up := 2.7
	k.box(fl, Vector3(x0, B - 0.1, z2), Vector3(end.x, 0.1, end.y), Color.WHITE, 55)
	k.box(rough(), Vector3(x0, B + up, z2), Vector3(end.x, 0.1, end.y), Color.WHITE, 59)
	k.box(wall, Vector3(x0, B, z2 - 0.1), Vector3(end.x, up, 0.1), Color.WHITE, 31)
	k.box(wall, Vector3(x0 - 0.1, B, z2), Vector3(0.1, up, end.y), Color.WHITE, 61)
	k.box(wall, Vector3(x1, B, z2), Vector3(0.1, up, end.y), Color.WHITE, 62)
	if x1 > w + 0.01:
		k.box(wall, Vector3(x0, B, z1), Vector3(-w - x0, up, 0.1), Color.WHITE, 47)
		k.box(wall, Vector3(w, B, z1), Vector3(x1 - w, up, 0.1), Color.WHITE, 47)
	k.box(wall, Vector3(-w, B + high, z1), Vector3(w * 2.0, up - high, 0.1), Color.WHITE, 47)
	solid(b, Vector3(x0 - 0.4, B - 0.5, z2 - 0.4), Vector3(end.x + 0.8, 0.5, end.y + 0.4))
	solid(b, Vector3(x0, B, z2 - 0.4), Vector3(end.x, up, 0.4))
	solid(b, Vector3(x0 - 0.4, B, z2), Vector3(0.4, up, end.y))
	solid(b, Vector3(x1, B, z2), Vector3(0.4, up, end.y))
	if x1 > w + 0.01:
		solid(b, Vector3(x0, B, z1), Vector3(-w - x0, up, 0.3))
		solid(b, Vector3(w, B, z1), Vector3(x1 - w, up, 0.3))
	k.box(Mat.emissive(Color(1.0, 0.66, 0.32) if bright else Color(0.95, 0.20, 0.10), 6.0), Vector3(-0.08, B + 2.08, z2 + 0.02), Vector3(0.16, 0.16, 0.08))
	light(root, Vector3(0, B + 1.95, z2 + 0.7), Color(1.0, 0.70, 0.40) if bright else Color(1.0, 0.30, 0.18), 2.6, 8.0)
	scribble(k, Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(-w + 0.01, B + 1.3, (z0 + z1) * 0.5)), 9)
	k.commit(root, "passage", false, 90.0)
	return root


## Rungs in the wall and a shaft up to the street. at: where the ladder stands, in the piece the passage belongs to.
static func ladder(root: Node3D, at: Vector3, yaw := 0.0) -> void:
	var k := Kit.new()
	var steel := iron(Color(0.24, 0.20, 0.14))
	k.xf = Transform3D(Basis(Vector3.UP, yaw), at)
	for x: float in [-0.22, 0.22]:
		k.tube(steel, PackedVector3Array([Vector3(x, 0, 0), Vector3(x, -B - 0.2, 0)]), 0.022, 6)
	for i in int((-B - 0.4) / 0.3):
		k.tube(steel, PackedVector3Array([Vector3(-0.22, 0.3 + i * 0.3, 0), Vector3(0.22, 0.3 + i * 0.3, 0)]), 0.014, 5)
	var wall := rough(Color(0.26, 0.25, 0.23))
	var y := 2.71
	var top := -B - 0.05
	k.box(wall, Vector3(-0.6, y, -0.22), Vector3(1.2, top - y, 0.1), Color.WHITE, 31)
	k.box(wall, Vector3(-0.6, y, 1.0), Vector3(1.2, top - y, 0.1), Color.WHITE, 47)
	k.box(wall, Vector3(-0.7, y, -0.12), Vector3(0.1, top - y, 1.12), Color.WHITE, 61)
	k.box(wall, Vector3(0.6, y, -0.12), Vector3(0.1, top - y, 1.12), Color.WHITE, 62)
	k.box(Mat.emissive(Color(0.05, 0.04, 0.03), 0.4), Vector3(-0.6, 2.692, -0.12), Vector3(1.2, 0.006, 1.12), Color.WHITE, 59) # the dark above, seen from below
	k.commit(root, "ladder", false, 60.0)


## The grate at the top of a ladder. It lies flat in the pavement.
static func grate(root: Node3D) -> void:
	var k := Kit.new()
	var steel := Mat.surf("shutterRust", 1.0, Color(0.30, 0.28, 0.26), {"metal": 0.6})
	k.box(Mat.surf("plaster", 2.0, Color(0.008, 0.008, 0.008), {"grime": 0.0}), Vector3(-0.55, 0.0, -0.55), Vector3(1.1, 0.006, 1.1), Color.WHITE, 4)
	for i in 12:
		k.box(steel, Vector3(-0.55 + i * 0.0955, 0.006, -0.55), Vector3(0.035, 0.016, 1.1), Color.WHITE, 4)
	for z: float in [-0.55, -0.02, 0.51]:
		k.box(steel, Vector3(-0.55, 0.008, z), Vector3(1.1, 0.018, 0.04), Color.WHITE, 4)
	k.commit(root, "grate", false, 60.0)


## What lies about in a side room.
static func store(root: Node3D, no: int, end: Vector2, deep: float) -> void:
	var b := body(root)
	var k := Kit.new()
	var z1 := OUT - deep
	var wood := Mat.surf("wood", 1.2, Color(0.32, 0.22, 0.13), {"expose": 0.0, "grime": 0.6})
	var r := RandomNumberGenerator.new()
	r.seed = 77 + no
	var x := -end.x * 0.5 + 0.1
	k.box(iron(Color(0.10, 0.16, 0.14)), Vector3(x, B, z1 - end.y + 0.1), Vector3(1.0, 1.9, 0.5)) # lockers
	for i in 3:
		k.box(iron(Color(0.13, 0.20, 0.17)), Vector3(x + 0.02 + i * 0.33, B + 0.06, z1 - end.y + 0.6), Vector3(0.30, 1.78, 0.015))
	solid(b, Vector3(x, B, z1 - end.y + 0.1), Vector3(1.0, 1.9, 0.52))
	k.box(wood, Vector3(end.x * 0.5 - 1.0, B + 0.72, z1 - 2.2), Vector3(0.8, 0.05, 1.5))
	for q: Vector2 in [Vector2(-0.98, -2.15), Vector2(-0.28, -2.15), Vector2(-0.98, -0.8), Vector2(-0.28, -0.8)]:
		k.box(wood, Vector3(end.x * 0.5 + q.x, B, z1 + q.y), Vector3(0.06, 0.72, 0.06))
	solid(b, Vector3(end.x * 0.5 - 1.0, B, z1 - 2.2), Vector3(0.8, 0.77, 1.5))
	k.rbox(Props.red(), Vector3(end.x * 0.5 - 0.8, B + 0.77, z1 - 1.6), Vector3(0.24, 0.16, 0.42), 0.02) # a tool box
	for i in 3:
		var c := Vector3(-0.2 + i * 0.62, B, z1 - end.y + 0.45)
		var s := r.randf_range(0.38, 0.56)
		k.box(wood, c - Vector3(s * 0.5, 0, s * 0.5), Vector3(s, s * 0.8, s))
		solid(b, c - Vector3(s * 0.5, 0, s * 0.5), Vector3(s, s * 0.8, s))
	poster(k, Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(-end.x * 0.5 + 0.02, B + 1.5, z1 - 1.0)), no + 2)
	k.commit(root, "store", false, 60.0)


# ---------------------------------------------------------------- the train

const CAR := 16.0                          # one car, without the gap to the next
const PITCH := 16.7
const WIDE := 1.5
const FLOOR := -9.23
const DOORS := [-5.2, 0.0, 5.2]
const DOOR := 1.3


static func skin() -> StandardMaterial3D:
	if not Mat.cache.has("trainskin"):
		var m := StandardMaterial3D.new()
		m.albedo_texture = Mat.tex("train_c")
		m.metallic = 0.35
		m.metallic_specular = 0.6
		m.roughness = 0.42
		m.normal_enabled = true
		m.normal_texture = Mat.tex("shutter_n")
		m.normal_scale = 0.12
		Mat.cache["trainskin"] = m
	return Mat.cache["trainskin"]


static func plain(key: String, c: Color, rough_ := 0.6, metal := 0.0) -> StandardMaterial3D:
	if not Mat.cache.has("train" + key):
		var m := StandardMaterial3D.new()
		m.albedo_color = c
		m.roughness = rough_
		m.metallic = metal
		m.uv1_triplanar = true
		m.uv1_scale = Vector3.ONE * 0.7
		if key not in ["inner", "steel", "roof"]: # wiped every night, more or less
			m.albedo_texture = Mat.tex("plaster_c")
		Mat.cache["train" + key] = m
	return Mat.cache["train" + key]


## A wall along x with holes in it, its picture stretched over the whole side. row: which of the eight paintings.
static func _side(k: Kit, m: Material, z: float, out: float, holes: Array, row: int, y0: float, y1: float, x0 := -8.0, x1 := 8.0) -> void:
	var xs: Array[float] = [x0, x1]
	var ys: Array[float] = [y0, y1]
	for h: Rect2 in holes:
		for x: float in [h.position.x, h.end.x]:
			if x > x0 and x < x1 and x not in xs:
				xs.append(x)
		for y: float in [h.position.y, h.end.y]:
			if y > y0 and y < y1 and y not in ys:
				ys.append(y)
	xs.sort()
	ys.sort()
	for i in xs.size() - 1:
		for j in ys.size() - 1:
			var mid := Vector2((xs[i] + xs[i + 1]) * 0.5, (ys[j] + ys[j + 1]) * 0.5)
			if holes.any(func(h: Rect2) -> bool: return h.has_point(mid)):
				continue
			_patch(k, m, Rect2(xs[i], ys[j], xs[i + 1] - xs[i], ys[j + 1] - ys[j]), z, out, row)


static func _patch(k: Kit, m: Material, r: Rect2, z: float, out: float, row: int) -> void:
	var u0 := (r.position.x + 8.0) / 16.0
	var u1 := (r.end.x + 8.0) / 16.0
	if out < 0.0:
		u0 = 1.0 - u0
		u1 = 1.0 - u1
	var v0 := (row + clampf(1.0 - (r.end.y + 0.12) / 2.5, 0.004, 0.996)) / 8.0
	var v1 := (row + clampf(1.0 - (r.position.y + 0.12) / 2.5, 0.004, 0.996)) / 8.0
	var a := Vector3(r.position.x, r.position.y, z)
	var b := Vector3(r.end.x, r.position.y, z)
	var c := Vector3(r.end.x, r.end.y, z)
	var d := Vector3(r.position.x, r.end.y, z)
	if out > 0.0:
		k.quad(m, a, b, c, d, Color.WHITE, Rect2(u0, v0, u1 - u0, v1 - v0))
	else:
		k.quad(m, b, a, d, c, Color.WHITE, Rect2(u1, v0, u0 - u1, v1 - v0))


static var cars := {}
## The still parts of a car, once per painting. no: which car of the train; money: the yellow one that collects the tokens.
static func car_mesh(no: int, money: bool) -> ArrayMesh:
	var key := "%d%s" % [no, money]
	if cars.has(key):
		return cars[key]
	var k := Kit.new()
	var yellow := plain("yellow", Color(0.62, 0.40, 0.03), 0.5, 0.2)
	var s: Material = yellow if money else skin()
	var inner := plain("inner", Color(0.42, 0.40, 0.33), 0.42)
	var dark := plain("dark", Color(0.035, 0.035, 0.04), 0.7)
	var steel := plain("steel", Color(0.52, 0.53, 0.54), 0.30, 0.85)
	var holes := []
	for x: float in DOORS:
		holes.append(Rect2(x - DOOR * 0.5, 0.0, DOOR, 1.98))
	var panes := []
	if not money:
		for q: Array in [[-4.35, -2.68], [-2.52, -0.85], [0.85, 2.52], [2.68, 4.35], [-7.5, -6.05], [6.05, 7.5]]:
			panes.append(Rect2(q[0], 0.92, float(q[1]) - float(q[0]), 0.82))
	for side: float in [-1.0, 1.0]:
		_side(k, s, side * WIDE, side, holes + panes, (no * 2 + (0 if side > 0.0 else 1)) % 8, -0.12, 2.3)
		var w := side * (WIDE - 0.09)
		_side(k, inner, w, -side, holes + panes, 0, 0.0, 2.2)
		for h: Rect2 in panes:
			k.box(steel, Vector3(h.position.x - 0.03, h.position.y - 0.03, side * WIDE - 0.05 if side > 0.0 else side * WIDE - 0.0), Vector3(h.size.x + 0.06, 0.03, 0.05))
			for y: float in [h.position.y, h.end.y]:
				k.quad(dark, Vector3(h.position.x, y, w), Vector3(h.end.x, y, w), Vector3(h.end.x, y, side * WIDE), Vector3(h.position.x, y, side * WIDE)) if (side > 0.0) == (y < 1.2) else k.quad(dark, Vector3(h.position.x, y, side * WIDE), Vector3(h.end.x, y, side * WIDE), Vector3(h.end.x, y, w), Vector3(h.position.x, y, w))
			var z := side * (WIDE - 0.045)
			k.quad(Mat.glass(0.18), Vector3(h.position.x, h.position.y, z), Vector3(h.end.x, h.position.y, z), Vector3(h.end.x, h.end.y, z), Vector3(h.position.x, h.end.y, z))
		if side < 0.0: # the doors on the wall side never open
			for x: float in DOORS:
				for l: float in [-1.0, 1.0]:
					leaf(k, s, (no * 2 + 1) % 8, x + (l - 1.0) * DOOR * 0.25, side)
		for x: float in DOORS:
			for l: float in [-1.0, 1.0]:
				k.box(steel, Vector3(x + l * (DOOR * 0.5 + 0.03) - 0.03, 0, side * (WIDE - 0.05) - 0.05), Vector3(0.06, 2.0, 0.10))
		if not money:
			for q: Array in [[-4.35, -0.85], [0.85, 4.35], [-7.7, -6.05], [6.05, 7.7]]:
				_seat(k, float(q[0]), float(q[1]), side)
			k.tube(steel, PackedVector3Array([Vector3(-7.6, 1.92, side * 0.80), Vector3(7.6, 1.92, side * 0.80)]), 0.017, 7)
			for i in 9:
				k.tube(steel, PackedVector3Array([Vector3(-7.2 + i * 1.8, 1.92, side * 0.80), Vector3(-7.2 + i * 1.8, 2.18, side * 0.95)]), 0.013, 5)
			for i in 6: # advertisements in the curve of the ceiling
				var t := Transform3D(Basis(Vector3.UP, PI if side > 0.0 else 0.0) * Basis(Vector3.RIGHT, 0.5), Vector3(-6.6 + i * 2.64, 2.02, side * 1.36))
				poster(k, t, (no * 5 + i * 3) % 8, 0.36)
	# floor, ceiling, roof and ends
	k.box(plain("floor", Color(0.13, 0.12, 0.11), 0.6), Vector3(-8.0, -0.04, -WIDE), Vector3(16.0, 0.04, WIDE * 2.0), Color.WHITE, 4)
	k.box(inner, Vector3(-8.0, 2.2, -1.42), Vector3(16.0, 0.03, 2.84), Color.WHITE, 59)
	var prof := PackedVector2Array([Vector2(-WIDE, 2.30), Vector2(-1.38, 2.52), Vector2(-1.0, 2.66), Vector2(0.0, 2.72), Vector2(1.0, 2.66), Vector2(1.38, 2.52), Vector2(WIDE, 2.30)])
	k.extrude(plain("roof", Color(0.20, 0.20, 0.20), 0.7, 0.2), prof, -8.0, 8.0, true)
	for x: float in [-4.0, 4.0]:
		k.rbox(dark, Vector3(x - 1.1, 2.64, -0.55), Vector3(2.2, 0.16, 1.1), 0.05)
	for e: float in [-1.0, 1.0]:
		var x := e * 8.0
		for q: Rect2 in [Rect2(-WIDE, -0.12, WIDE - 0.40, 2.42), Rect2(0.40, -0.12, WIDE - 0.40, 2.42), Rect2(-0.40, 1.95, 0.80, 0.35)]:
			k.box(s if money else plain("end", Color(0.34, 0.34, 0.35), 0.5, 0.4), Vector3(x - 0.05, q.position.y, q.position.x), Vector3(0.10, q.size.y, q.size.x))
			k.box(inner, Vector3(x - e * 0.07 - 0.02, maxf(0.0, q.position.y), q.position.x + 0.02), Vector3(0.04, minf(q.end.y, 2.2) - maxf(0.0, q.position.y), q.size.x - 0.04))
		for z: float in [-0.95, 0.95]:
			k.quad(Mat.glass(0.3), Vector3(x + e * 0.055, 0.95, z + e * 0.30), Vector3(x + e * 0.055, 0.95, z - e * 0.30), Vector3(x + e * 0.055, 1.70, z - e * 0.30), Vector3(x + e * 0.055, 1.70, z + e * 0.30))
		for z: float in [-0.52, 0.52]:
			for y: float in [0.5, 0.85]:
				k.tube(steel, PackedVector3Array([Vector3(x, y, z), Vector3(x + e * 0.35, y - 0.05, z)]), 0.012, 5)
	# underneath
	k.box(dark, Vector3(-7.9, -0.35, -1.32), Vector3(15.8, 0.31, 2.64))
	for x: float in [-5.5, 5.5]:
		k.box(dark, Vector3(x - 1.45, -0.80, -1.08), Vector3(2.9, 0.34, 2.16))
		for wx: float in [-1.0, 1.0]:
			for z: float in [-0.78, 0.70]:
				k.xf = Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(x + wx, -0.62, z))
				k.lathe(steel, Vector3.ZERO, PackedVector2Array([Vector2(0.0, 0.0), Vector2(0.38, 0.0), Vector2(0.38, 0.09), Vector2(0.0, 0.09)]), 18)
				k.xf = Transform3D.IDENTITY
	for q: Array in [[-2.6, 1.8], [0.4, 2.4]]:
		k.rbox(dark, Vector3(q[0], -0.78, -1.15), Vector3(q[1], 0.46, 0.7), 0.04)
	if not money:
		for x: float in [-2.6, 2.6]:
			k.tube(steel, PackedVector3Array([Vector3(x, 0.0, 0.0), Vector3(x, 2.2, 0.0)]), 0.019, 8)
		for x: float in DOORS:
			for z: float in [-0.62, 0.62]:
				k.tube(steel, PackedVector3Array([Vector3(x + 0.72, 0.0, z * 1.35), Vector3(x + 0.72, 2.2, z * 1.35)]), 0.017, 8)
		var r := RandomNumberGenerator.new()
		r.seed = 50 + no
		for i in 16:
			var side := -1.0 if i % 2 == 0 else 1.0
			var at := Vector3([-5.2, 0.0, 5.2][i % 3] + r.randf_range(-3.4, 3.4), r.randf_range(1.84, 2.0) if i % 3 == 0 else r.randf_range(0.62, 0.78), side * (WIDE - 0.10))
			scribble(k, Transform3D(Basis(Vector3.UP, PI if side > 0.0 else 0.0), at), r.randi() % 16, r.randf_range(0.3, 0.7))
	else:
		for side: float in [-1.0, 1.0]: # shelves of token boxes
			for y: float in [0.45, 0.95, 1.45]:
				k.box(steel, Vector3(-7.5, y, side * 1.15 - 0.22), Vector3(6.2, 0.03, 0.44))
				for i in 12:
					if (i * 7 + int(y * 10.0)) % 4 != 0:
						k.rbox(dark, Vector3(-7.4 + i * 0.5, y + 0.03, side * 1.15 - 0.17), Vector3(0.40, 0.24, 0.34), 0.02)
		k.box(steel, Vector3(2.6, 0, -1.4), Vector3(1.4, 0.9, 0.7)) # the counting table
		k.box(yellow, Vector3(5.0, 0, -1.35), Vector3(0.9, 1.0, 0.8)) # and the safe
		k.box(dark, Vector3(5.1, 0.12, -0.55), Vector3(0.7, 0.76, 0.03))
	for x: float in [-5.8, -2.6, 0.6, 3.8]:
		k.box(Mat.emissive(Color(0.96, 0.97, 0.84), 4.2), Vector3(x, 2.17, -0.16), Vector3(2.3, 0.03, 0.10))
		k.box(Mat.emissive(Color(0.96, 0.97, 0.84), 4.2), Vector3(x, 2.17, 0.06), Vector3(2.3, 0.03, 0.10))
	cars[key] = k.mesh()
	return cars[key]


static func _seat(k: Kit, x0: float, x1: float, side: float) -> void:
	var n := roundi((x1 - x0) / 0.46)
	var w := (x1 - x0) / n
	var z := side * 1.16
	for i in n:
		var m := plain("seat%d" % (i % 3), [Color(0.62, 0.25, 0.04), Color(0.66, 0.42, 0.05), Color(0.55, 0.20, 0.04)][i % 3], 0.38)
		k.rbox(m, Vector3(x0 + i * w + 0.012, 0.40, z - 0.23), Vector3(w - 0.024, 0.055, 0.46), 0.025)
		k.rbox(m, Vector3(x0 + i * w + 0.012, 0.44, side * 1.36 - 0.03), Vector3(w - 0.024, 0.42, 0.06), 0.025)
	k.box(plain("dark", Color(0.035, 0.035, 0.04), 0.7), Vector3(x0, 0.0, z - 0.06 + side * 0.10), Vector3(x1 - x0, 0.40, 0.2))


## Half of a sliding door, drawn where it is when it is shut. x: its left edge.
static func leaf(k: Kit, m: Material, row: int, x: float, side: float) -> void:
	var w := DOOR * 0.5
	var hole := Rect2(x + 0.14, 0.95, w - 0.28, 0.78)
	var z := side * (WIDE - 0.035)
	_side(k, m, z, side, [hole], row, 0.0, 1.98, x, x + w)
	_side(k, plain("inner", Color(0.46, 0.43, 0.35), 0.55), z - side * 0.04, -side, [hole], 0, 0.0, 1.98, x, x + w)
	k.quad(Mat.glass(0.25), Vector3(hole.position.x, hole.position.y, z - side * 0.02), Vector3(hole.end.x, hole.position.y, z - side * 0.02), Vector3(hole.end.x, hole.end.y, z - side * 0.02), Vector3(hole.position.x, hole.end.y, z - side * 0.02))
	k.box(plain("rubber", Color(0.02, 0.02, 0.02), 0.8), Vector3(x + (w - 0.02 if absf(x + w - roundf((x + w) / 5.2) * 5.2) < 0.05 else 0.0), 0.0, z - 0.03), Vector3(0.02, 1.98, 0.06))


static var leaves := {}
static func leaf_mesh(no: int, l: int, money: bool) -> ArrayMesh:
	var key := "%d %d %s" % [no, l, money]
	if not leaves.has(key):
		var k := Kit.new()
		for x: float in DOORS:
			leaf(k, plain("yellow", Color(0.62, 0.40, 0.03), 0.5, 0.2) if money else skin(), no * 2 % 8, x - DOOR * 0.5 if l == 0 else x, 1.0)
		leaves[key] = k.mesh()
	return leaves[key]


static func car_solid(b: StaticBody3D, money: bool, first: bool, last: bool) -> void:
	solid(b, Vector3(-8.36, -0.4, -WIDE), Vector3(16.72, 0.4, WIDE * 2.0 + 0.07))
	solid(b, Vector3(-8.0, 2.2, -WIDE), Vector3(16.0, 0.4, WIDE * 2.0))
	solid(b, Vector3(-8.0, 0, -WIDE), Vector3(16.0, 2.3, 0.10))
	var x := -8.0
	for d: float in DOORS + [99.0]:
		var to := minf(8.0, d - DOOR * 0.5)
		solid(b, Vector3(x, 0, WIDE - 0.10), Vector3(to - x, 2.3, 0.10))
		if d < 90.0:
			solid(b, Vector3(d - DOOR * 0.5, 1.98, WIDE - 0.10), Vector3(DOOR, 0.3, 0.10))
			x = d + DOOR * 0.5
	for e: float in [-1.0, 1.0]:
		var shut := e > 0.0 and first or e < 0.0 and last
		for q: Array in ([[-WIDE, WIDE * 2.0]] if shut else [[-WIDE, WIDE - 0.40], [0.40, WIDE - 0.40]]):
			solid(b, Vector3(e * 8.0 - 0.06, 0, q[0]), Vector3(0.12, 2.3, q[1]))
		if not shut:
			for z: float in [-0.55, 0.45]:
				solid(b, Vector3(e * 8.18 - 0.18, 0, z), Vector3(0.36, 1.2, 0.10))
	if money:
		for side: float in [-1.0, 1.0]:
			solid(b, Vector3(-7.5, 0, side * 1.15 - 0.24), Vector3(6.2, 1.8, 0.48))
		solid(b, Vector3(2.6, 0, -1.4), Vector3(1.4, 0.9, 0.7))
		solid(b, Vector3(5.0, 0, -1.35), Vector3(0.9, 1.0, 0.8))
	else:
		for side: float in [-1.0, 1.0]:
			for q: Array in [[-4.35, 3.5], [0.85, 3.5], [-7.7, 1.65], [6.05, 1.65]]:
				solid(b, Vector3(q[0], 0, side * 1.16 - 0.25), Vector3(q[1], 0.46, 0.5))
