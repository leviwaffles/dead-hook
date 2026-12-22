class_name City extends Node3D
## The block: one city block ringed by four streets, plus the buildings across the road. Everything static is generated here.
const BX := 60.; const BZ := 34.; const RW := 12.; const SW := 4.  # inner kerb line, road width, sidewalk width
const CX := BX + RW * .5; const CZ := BZ + RW * .5                  # street centre lines
const EX := 150.; const EZ := 125.
const KERB := .15
var static_root: Node3D; var phys: StaticBody3D; var late := Kit.new(); var rng := RandomNumberGenerator.new()
var windows := {}; var panes := {}; var models := {}; var lights: Array[Dictionary] = []; var parking: Array[Transform3D] = []
var signals := {}; var signal_time := 0.; var spots := {}; var street_lamps: Array[SpotLight3D] = []; var payphone_pos := Vector3.ZERO; var drips: Array[Array] = []; var steam_spots: Array[Vector3] = []
var win_meshes := []; var fonts := {}; var decal_n := 0

func build() -> void:
	rng.seed = 1993; static_root = Node3D.new(); static_root.name = "Static"; add_child(static_root); phys = StaticBody3D.new(); phys.collision_layer = 1; phys.collision_mask = 0; add_child(phys)
	_window_meshes(); _ground(); _inner(); _outer(); _street_lamps(); _signals(); _furniture(); _scaffold(Vector3(-36, KERB, -51.6 + .1), 21.); _subway(); _wires(); _skyline(); _bounds(); _flush(); _probes()

# ---- registration helpers used by Building ----------------------------------------------------------
func add_box(c: Vector3, s: Vector3, rot := 0.) -> void:
	var cs := CollisionShape3D.new(); var b := BoxShape3D.new(); b.size = s; cs.shape = b; cs.position = c; cs.rotation.y = rot; phys.add_child(cs)
func _cell(p: Vector3) -> Vector2i: return Vector2i(floori(p.x / 38.), floori(p.z / 38.))
func add_window(t: Transform3D, seed_: float, lit: float) -> void:
	var c := _cell(t.origin); if not windows.has(c): windows[c] = []
	windows[c].append([t, Color(seed_, lit, 0, 0)])
func add_pane(t: Transform3D, seed_: float, lit: float) -> void:
	var c := _cell(t.origin); if not panes.has(c): panes[c] = []
	panes[c].append([t, Color(seed_, lit, 0, 0)])
func add_model(id: String, t: Transform3D, part := "") -> void:
	var k := id + "|" + part; if not models.has(k): models[k] = []
	models[k].append(t)
func add_ac(t: Transform3D, rusted: bool) -> void: add_model("exterior_aircon_unit", t.translated_local(Vector3(-.5 if rusted else .5, 0, 0)), "exterior_aircon_unit_rusted" if rusted else "exterior_aircon_unit")
func add_decal(tex: String, p: Vector3, n: Vector3, size: Vector2, a := 1., atlas := -1) -> void:
	decal_n += 1
	if atlas < 0:
		var d := Decal.new(); d.texture_albedo = load("res://assets/decals/%s.webp" % tex); d.size = Vector3(size.x, .5, size.y); d.position = p; var up := n; var z := Vector3.UP * -1. if absf(n.y) < .5 else Vector3(0, 0, 1); d.basis = Basis(up.cross(z).normalized(), up, z); d.modulate = Color(1, 1, 1, a); d.distance_fade_enabled = true; d.distance_fade_begin = 45; d.distance_fade_length = 10; d.normal_fade = .4; static_root.add_child(d)
	else:
		var key := "graf"; var m: StandardMaterial3D
		if Mat.cache.has(key): m = Mat.cache[key]
		else: m = StandardMaterial3D.new(); m.albedo_texture = load("res://assets/decals/graffiti.webp"); m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; m.roughness = .55; m.albedo_color = Color(.55, .55, .55, .88); m.vertex_color_use_as_albedo = true; Mat.cache[key] = m
		var x := Vector3.UP.cross(n).normalized(); late.xf = Transform3D(Basis(x, Vector3.UP, n), p + n * .022); var h := size * .5; late.quad(m, Vector3(-h.x, -h.y, 0), Vector3(h.x, -h.y, 0), Vector3(h.x, h.y, 0), Vector3(-h.x, h.y, 0), Color(.75, .75, .75), Rect2((atlas % 4) * .25, (atlas / 4) * .25, .25, .25)); late.xf = Transform3D.IDENTITY
func add_poster(t: Transform3D, i: int, s := 1.) -> void:
	var m: StandardMaterial3D
	if Mat.cache.has("poster"): m = Mat.cache["poster"]
	else: m = StandardMaterial3D.new(); m.albedo_texture = Mat.tex("posters_c"); m.roughness = .42; m.albedo_color = Color(.62, .62, .62); m.normal_enabled = true; m.normal_texture = Mat.tex("plaster_n"); m.normal_scale = .35; m.cull_mode = BaseMaterial3D.CULL_DISABLED; Mat.cache["poster"] = m
	late.xf = t; var w := .32 * s; var h := .45 * s; late.quad(m, Vector3(-w, -h, 0), Vector3(w, -h, 0), Vector3(w, h, 0), Vector3(-w, h, 0), Color.WHITE, Rect2((i % 4) * .25, (i / 4) * .5, .25, .5)); late.xf = Transform3D.IDENTITY
func add_glass(c: Vector3, b: Basis, s: Vector2) -> void:
	late.xf = Transform3D(b, c); late.quad(Mat.glass(.16), Vector3(-s.x * .5, -s.y * .5, 0), Vector3(s.x * .5, -s.y * .5, 0), Vector3(s.x * .5, s.y * .5, 0), Vector3(-s.x * .5, s.y * .5, 0)); late.xf = Transform3D.IDENTITY
func add_light(p: Vector3, c: Color, e: float, range_: float, fx := "", shadow := false) -> OmniLight3D:
	var l := OmniLight3D.new(); l.position = p; l.light_color = c; l.light_energy = e; l.omni_range = range_; l.omni_attenuation = 1.3; l.shadow_enabled = shadow; l.light_volumetric_fog_energy = .7; l.distance_fade_enabled = true; l.distance_fade_begin = 70; l.distance_fade_length = 15; l.light_specular = .4; static_root.add_child(l)
	lights.append({"l": l, "e": e, "fx": fx, "s": rng.randf() * 100., "m": null, "me": 0.}); return l
func add_wall_lamp(t: Transform3D, broken: bool) -> void:
	add_model("industrial_wall_sconce", t); if broken: return
	add_light(t * Vector3(0, .05, .55), Color(1, .66, .34), 4.6, 10., "flicker" if rng.randf() < .3 else ""); late.xf = t; late.cbox(Mat.emissive(Color(1, .7, .4), 9.), Vector3(0, .06, .15), Vector3(.07, .07, .07)); late.xf = Transform3D.IDENTITY
func font(n: String) -> Font:
	if not fonts.has(n): fonts[n] = load("res://assets/fonts/%s.ttf" % n)
	return fonts[n]
func _text(t: Transform3D, txt: String, m: Material, h: float, maxw: float, f: String, depth: float) -> MeshInstance3D:
	var tm := TextMesh.new(); tm.text = txt; tm.font = font(f); tm.font_size = 64; var sz := font(f).get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 64); var px := minf(h / 48., maxw / maxf(sz.x, 1.)); tm.pixel_size = px; tm.depth = depth; tm.curve_step = 2.; tm.material = m
	var mi := MeshInstance3D.new(); mi.mesh = tm; mi.transform = t; mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; mi.visibility_range_end = 110; static_root.add_child(mi); return mi
func add_text(t: Transform3D, txt: String, c: Color, h: float, maxw: float, f := "Oswald") -> void:
	var m := StandardMaterial3D.new(); m.albedo_color = c; m.roughness = .5; _text(t, txt, m, h, maxw, f, .02)
func add_neon(t: Transform3D, txt: String, c: Color, h: float, maxw: float, f := "Tilt", flicker := false) -> void:
	var m := StandardMaterial3D.new(); m.albedo_color = c * .3; m.emission_enabled = true; m.emission = c.lerp(Color.WHITE, .12); m.emission_energy_multiplier = 5.5; _text(t, txt, m, h, maxw, f, .035)
	var l := add_light(t * Vector3(0, -.15, 1.1), c, 4.2, 11., "neon" if flicker else "hum"); lights[-1].m = m; lights[-1].me = 5.5; l.light_volumetric_fog_energy = 1.1; l.light_size = .15; l.light_specular = .26
func add_drips(p: Vector3, b: Basis, w: float) -> void: drips.append([p, b, w])

## Rusted scanned fire escape: platform, railing and stair per storey, drop ladder at the bottom.
var _fe := {}
func add_fire_escape(t: Transform3D, x: float, floors: int, flip: int) -> void:
	if _fe.is_empty():
		var s: Node = load("res://assets/models/modular_fire_escape/modular_fire_escape.gltf").instantiate(); var rl: MeshInstance3D = s.get_node("modular_fire_escape_railing_middle"); var v: PackedVector3Array = rl.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]; var ab := rl.mesh.get_aabb(); var a := 0; var b := 0
		for q in v: if absf(q.x) < 1.8: a += int(q.z < ab.position.z + .1); b += int(q.z > ab.end.z - .1)
		_fe.wall_neg = a < b
		for n in ["railing_middle", "platform_middle", "stairs", "ladder_bottom"]: var m: MeshInstance3D = s.get_node("modular_fire_escape_" + n); _fe[n] = m.mesh.get_aabb()
		s.free()
	var rot := Basis.IDENTITY if _fe.wall_neg else Basis(Vector3.UP, PI)
	for f in range(1, floors):
		var y := Building.GH + Building.FH * (f - 1) + .12
		for n in ["platform_middle", "railing_middle", "stairs"]:
			if n == "stairs" and f == floors - 1: continue
			var ab: AABB = _fe[n]; var c := ab.get_center(); var z0 := ab.position.z if _fe.wall_neg else ab.end.z; var o := Vector3(-c.x, 0, -z0)
			var yy := y - ab.end.y if n == "platform_middle" else (y - ab.position.y if n == "railing_middle" else y - ab.position.y - .02)
			var sx := -1. if (f + flip) % 2 == 0 and n == "stairs" else 1.; var sy := Building.FH / 3.02 if n == "stairs" else 1.
			if n == "stairs": yy = y - ab.position.y * sy
			var tt := t * Transform3D(Basis.IDENTITY, Vector3(x, yy, .03)) * Transform3D(rot, Vector3.ZERO) * Transform3D(Basis.IDENTITY.scaled(Vector3(1, sy, 1)), Vector3.ZERO) * Transform3D(Basis.IDENTITY, Vector3(o.x, 0, o.z))
			if sx < 0: tt = t * Transform3D(Basis.IDENTITY, Vector3(x, yy, .03 + ab.size.z)) * Transform3D(Basis(Vector3.UP, PI) * rot, Vector3.ZERO) * Transform3D(Basis.IDENTITY.scaled(Vector3(1, sy, 1)), Vector3.ZERO) * Transform3D(Basis.IDENTITY, Vector3(o.x, 0, o.z))
			add_model("modular_fire_escape", tt, "modular_fire_escape_" + n)
	var lb: AABB = _fe.ladder_bottom; add_model("modular_fire_escape", t * Transform3D(Basis.IDENTITY, Vector3(x + 1.7, Building.GH - 1.9, 1.35)) * Transform3D(Basis.IDENTITY.scaled(Vector3(1, .62, 1)), -lb.get_center() * Vector3(1, .62, 1) + Vector3(0, lb.size.y * .31, 0)), "modular_fire_escape_ladder_bottom")

func add_water_tower(p: Vector3, s: float) -> void:
	var k := late; var iron := Mat.surf("rust", 1.4, Color(.30, .28, .27)); var wd := Mat.surf("wood", 1.6, Color(.42, .36, .32)); k.xf = Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * s), p)
	for a in 4: var d := Vector3(cos(a * PI / 2 + .78), 0, sin(a * PI / 2 + .78)) * 1.6; var e := Vector3(cos((a + 1) * PI / 2 + .78), 0, sin((a + 1) * PI / 2 + .78)) * 1.6; k.tube(iron, PackedVector3Array([d, d * .92 + Vector3(0, 3.2, 0)]), .08, 6); k.tube(iron, PackedVector3Array([d, e * .92 + Vector3(0, 3.0, 0)]), .03, 5); k.tube(iron, PackedVector3Array([e, d * .92 + Vector3(0, 3.0, 0)]), .03, 5)
	k.lathe(wd, Vector3(0, 3.2, 0), PackedVector2Array([Vector2(0, 0), Vector2(1.72, 0), Vector2(1.72, .001), Vector2(1.62, 3.2)]), 26); k.lathe(Mat.surf("roof", 1.5, Color(.5, .5, .52)), Vector3(0, 6.4, 0), PackedVector2Array([Vector2(1.85, -.05), Vector2(1.85, 0), Vector2(.06, 1.25), Vector2(0, 1.3)]), 26)
	for i in 6: k.lathe(iron, Vector3(0, 3.4 + i * .52, 0), PackedVector2Array([Vector2(1.74 - i * .016, 0), Vector2(1.755 - i * .016, .02), Vector2(1.755 - i * .016, .05), Vector2(1.74 - i * .016, .07)]), 26)
	k.xf = Transform3D.IDENTITY

# ---- streets ------------------------------------------------------------------------------------------
func _strip(k: Kit, m: Material, a: Vector2, b: Vector2, cols: Array, along_x: bool, y := 0.) -> void:
	# cols: [offset, gutter, tracks]; subdivided every 6 m so vertex colours interpolate well
	var len_ := (b.x - a.x) if along_x else (b.y - a.y); var n := maxi(1, int(len_ / 6.))
	for i in n:
		var s0 := len_ * i / n; var s1 := len_ * (i + 1) / n
		for j in cols.size() - 1:
			var c0: Array = cols[j]; var c1: Array = cols[j + 1]; var q := k.s(m); var o := q.v.size()
			var pts := [[s0, c0], [s1, c0], [s1, c1], [s0, c1]]
			for p in pts: q.v.append(Vector3(a.x + p[0], y, a.y + p[1][0]) if along_x else Vector3(a.x + p[1][0], y, a.y + p[0])); q.n.append(Vector3.UP); q.c.append(Color(p[1][1], p[1][2], 0)); q.u.append(Vector2.ZERO)
			q.i.append_array([o, o + 1, o + 2, o, o + 2, o + 3] if along_x else [o, o + 2, o + 1, o, o + 3, o + 2])

func _ground() -> void:
	add_box(Vector3(0, -.5, 0), Vector3(400, 1, 400)); var k := Kit.new(); var g := Mat.ground(); var prof := [[0., 1., 1.], [.5, .85, 1.], [1.3, .2, 1.], [2.9, 0., .3], [3.6, 0., 1.], [4.9, 0., .3], [6., .0, 1.], [7.1, 0., .3], [8.4, 0., 1.], [9.1, 0., .3], [10.7, .2, 1.], [11.5, .85, 1.], [12., 1., 1.]]
	for s: float in [-1., 1.]:
		var z := CZ * s - 6.; _strip(k, g, Vector2(-BX, z), Vector2(BX, z), prof, true); _strip(k, g, Vector2(-EX, z), Vector2(-BX - RW, z), prof, true); _strip(k, g, Vector2(BX + RW, z), Vector2(EX, z), prof, true)
		var x := CX * s - 6.; _strip(k, g, Vector2(x, -BZ), Vector2(x, BZ), prof, false); _strip(k, g, Vector2(x, -EZ), Vector2(x, -BZ - RW), prof, false); _strip(k, g, Vector2(x, BZ + RW), Vector2(x, EZ), prof, false)
		for t: float in [-1., 1.]: _strip(k, g, Vector2(x, CZ * t - 6.), Vector2(x + 12., CZ * t - 6.), [[0., .1, 1.], [6., 0., 1.], [12., .1, 1.]], true)
	# lane paint
	var yl := Mat.ground(true, Color(.80, .50, .08)); var wh := Mat.ground(true, Color(.80, .79, .74)); var F := Color(0, 1, 0)
	var pq := func(m: Material, x0: float, z0: float, x1: float, z1: float) -> void: k.quad(m, Vector3(x0, .006, z1), Vector3(x1, .006, z1), Vector3(x1, .006, z0), Vector3(x0, .006, z0), F)
	for s: float in [-1., 1.]:
		for off: float in [-.16, .08]:
			for seg in [[-BX + 5, BX - 5], [-EX, -BX - RW - 5], [BX + RW + 5, EX]]: pq.call(yl, seg[0], CZ * s + off, seg[1], CZ * s + off + .1)
			for seg in [[-BZ + 5, BZ - 5], [-EZ, -BZ - RW - 5], [BZ + RW + 5, EZ]]: pq.call(yl, CX * s + off, seg[0], CX * s + off + .1, seg[1])
		for t: float in [-1., 1.]:
			for i in 11: # zebra crossings on all four arms
				var o := -5.4 + i * 1.02
				pq.call(wh, CX * s + o, CZ * t - 9.6, CX * s + o + .5, CZ * t - 6.8); pq.call(wh, CX * s + o, CZ * t + 6.8, CX * s + o + .5, CZ * t + 9.6); pq.call(wh, CX * s - 9.6, CZ * t + o, CX * s - 6.8, CZ * t + o + .5); pq.call(wh, CX * s + 6.8, CZ * t + o, CX * s + 9.6, CZ * t + o + .5)
			pq.call(wh, CX * s - 5.6, CZ * t + 10.4, CX * s + 5.6, CZ * t + 10.8); pq.call(wh, CX * s - 5.6, CZ * t - 10.8, CX * s + 5.6, CZ * t - 10.4); pq.call(wh, CX * s + 10.4, CZ * t - 5.6, CX * s + 10.8, CZ * t + 5.6); pq.call(wh, CX * s - 10.8, CZ * t - 5.6, CX * s - 10.4, CZ * t + 5.6)
	# sidewalks: slabs with granite kerbs. The alley mouth is cut through the inner block.
	var hole := Rect2(18, 47.2, 5.2, 1.7)
	for r: Rect2 in [Rect2(-BX, 30, 56, SW), Rect2(4, 30, 56, SW - 0.), Rect2(-BX, -34, 56, SW), Rect2(4, -34, 56, SW), Rect2(-BX, -30, SW, 60), Rect2(56, -30, SW, 60)]: _slab(k, r)
	for sx: float in [-1., 1.]: for sz: float in [-1., 1.]:
		_slab(k, Rect2(76, 46, 74, 4) if sx > 0 and sz > 0 else (Rect2(-150, 46, 74, 4) if sz > 0 else (Rect2(76, -50, 74, 4) if sx > 0 else Rect2(-150, -50, 74, 4)))); var zx := 72. if sx > 0 else -76.; _slab(k, Rect2(zx, 46 if sz > 0 else -EZ, 4, EZ - 46))
	_slab(k, Rect2(-56, -50, 112, 4)); _slab(k, Rect2(72, -30, 4, 60)); _slab(k, Rect2(-76, -30, 4, 60)); for r: Rect2 in [Rect2(-60, 46, 78, 4), Rect2(23.2, 46, 36.8, 4), Rect2(18, 46, 5.2, 1.2), Rect2(18, 48.9, 5.2, 1.1)]: _slab(k, r)
	for r: Rect2 in [Rect2(-60, -50, 4, 4), Rect2(56, -50, 4, 4), Rect2(72, -50, 4, 20), Rect2(72, 30, 4, 16), Rect2(-76, -50, 4, 20), Rect2(-76, 30, 4, 16)]: _slab(k, r)
	k.quad(Mat.surf("concreteDirty", 3., Color(.42, .41, .40)), Vector3(-4, .02, 30), Vector3(4, .02, 30), Vector3(4, .02, -30), Vector3(-4, .02, -30)); k.quad(g, Vector3(-4, .012, 34), Vector3(4, .012, 34), Vector3(4, .012, 30), Vector3(-4, .012, 30), Color(.2, 1, 0)); k.quad(g, Vector3(-4, .012, -30), Vector3(4, .012, -30), Vector3(4, .012, -34), Vector3(-4, .012, -34), Color(.2, 1, 0)); k.quad(g, Vector3(4, .02, -4), Vector3(30, .02, -4), Vector3(30, .02, -30), Vector3(4, .02, -30), Color(.1, 1, 0)); k.quad(g, Vector3(14, .16, -30), Vector3(22, .16, -30), Vector3(22, .02, -34), Vector3(14, .02, -34), Color(.1, 1, 0))
	k.commit(static_root, "ground", false)

func _slab(k: Kit, r: Rect2) -> void:
	var m := Mat.surf("sidewalk", 3.0, Color(.56, .56, .56), {"desat": .7, "grime": .9}); var gr := Mat.surf("stone", 1.6, Color(.95, .95, .95), {"desat": .6}); var a := r.position; var b := r.end; var y := KERB
	var nx := maxi(1, int(r.size.x / 6.)); var nz := maxi(1, int(r.size.y / 6.))
	for i in nx: for j in nz: var x0 := lerpf(a.x, b.x, float(i) / nx); var x1 := lerpf(a.x, b.x, float(i + 1) / nx); var z0 := lerpf(a.y, b.y, float(j) / nz); var z1 := lerpf(a.y, b.y, float(j + 1) / nz); k.quad(m, Vector3(x0, y, z1), Vector3(x1, y, z1), Vector3(x1, y, z0), Vector3(x0, y, z0))
	k.box(gr, Vector3(a.x - .01, 0, a.y - .01), Vector3(r.size.x + .02, y - .002, r.size.y + .02), Color.WHITE, 12)
	for e in [[a.x, a.y, r.size.x, .16], [a.x, b.y - .16, r.size.x, .16], [a.x, a.y, .16, r.size.y], [b.x - .16, a.y, .16, r.size.y]]: k.quad(gr, Vector3(e[0], y + .003, e[1] + e[3]), Vector3(e[0] + e[2], y + .003, e[1] + e[3]), Vector3(e[0] + e[2], y + .003, e[1]), Vector3(e[0], y + .003, e[1]))
	add_box(Vector3(r.get_center().x, y * .5, r.get_center().y), Vector3(r.size.x, y, r.size.y))

# ---- buildings ------------------------------------------------------------------------------------------
var bseed := 3
func _b(x0: float, z0: float, x1: float, z1: float, fl: int, kinds: Array, shop := {}) -> void: bseed += 1; Building.new(self, Rect2(x0, z0, x1 - x0, z1 - z0), fl, bseed).build(kinds, shop)

func _inner() -> void:
	var S := "street"; var A := "alley"; var N := ""
	_b(-56, 14, -44, 30, 5, [S, N, N, S], {0: {"type": "diner", "sign": "BLUE COMET DINER", "color": Color(.16, .55, 1.), "light": Color(1, .86, .66), "energy": 7.}, 3: {"type": "diner", "light": Color(1, .86, .66), "sign": "OPEN ALL NIGHT", "color": Color(1, .22, .16)}})
	_b(-44, 14, -34, 30, 6, [S, N, N, N], {0: {"type": "shutter"}}); _b(-34, 14, -24, 30, 5, [S, N, N, N], {0: {"type": "liquor", "sign": "LUCKY 9 LIQUOR", "color": Color(1, .16, .10), "light": Color(1, .92, .75), "flicker": true}}); _b(-24, 14, -14, 30, 6, [S, N, N, N], {0: {"type": "stoop"}}); _b(-14, 14, -4, 30, 5, [S, N, A, N], {0: {"type": "pawn", "sign": "PAWN · LOANS · GOLD", "style": "box", "color": Color(.95, .72, .12), "light": Color(.85, .95, 1.), "energy": 3.}})
	_b(4, 14, 16, 30, 5, [S, N, N, A], {0: {"type": "deli", "sign": "ORLO'S DELI GROCERY", "style": "box", "color": Color(.92, .90, .78), "awning": true, "light": Color(.86, .96, 1.), "energy": 6.}}); _b(16, 14, 26, 30, 6, [S, N, N, N], {0: {"type": "shutter"}}); _b(26, 14, 36, 30, 5, [S, N, N, N], {0: {"type": "bar", "sign": "THE ROOKERY", "color": Color(1, .10, .32), "font": "Monoton", "light": Color(1, .45, .22), "energy": 3., "wall": Color(.4, .25, .18)}}); _b(36, 14, 46, 30, 6, [S, N, N, N], {0: {"type": "shutter"}}); _b(46, 14, 56, 30, 5, [S, N, S, N], {0: {"type": "laundry", "sign": "SUDS-O-MAT 24 HR", "color": Color(.25, 1, .75), "light": Color(.8, .95, 1.), "energy": 6.}, 2: {"type": "shutter"}})
	_b(-56, -30, -44, -14, 5, [N, S, N, S]); _b(-44, -30, -32, -14, 6, [N, S, N, N], {1: {"type": "laundry", "sign": "CHECKS CASHED", "style": "box", "color": Color(.95, .85, .2), "flicker": true, "energy": 3.}}); _b(-32, -30, -20, -14, 4, [N, S, N, N]); _b(-20, -30, -4, -14, 5, [N, S, A, N]); _b(30, -30, 42, -14, 5, [N, S, N, A]); _b(42, -30, 56, -14, 6, [N, S, S, N], {1: {"type": "deli", "sign": "NIGHT OWL NEWS", "color": Color(1, .6, .1), "light": Color(1, .88, .7)}})
	_b(-56, -14, -40, 0, 5, [N, N, N, S]); _b(-56, 0, -40, 14, 4, [N, N, N, S], {3: {"type": "shutter"}}); _b(40, -14, 56, 0, 4, [N, N, S, N]); _b(40, 0, 56, 14, 5, [N, N, S, N], {2: {"type": "stoop"}})
	_b(-40, -14, -4, 14, 3, [N, N, A, N]); _b(4, -4, 40, 14, 3, [N, A, N, A])
	# vertical hotel sign and the chop-shop door in the alley
	_blade(Vector3(-24.4, 9.5, 30.1), "HOTEL", Color(1, .18, .10)); spots.chop = Vector3(-2.4, 0, 2.); var gm := Mat.surf("shutterRust", 1.8, Color(.40, .36, .33), {"metal": .4, "grime": 1.}); late.box(gm, Vector3(-4, 0, -.2), Vector3(.10, 3.2, 4.4), Color.WHITE, 1); var fr := Mat.surf("paintedMetal", 1.5, Color(.35, .33, .3), {"desat": .6}); late.box(fr, Vector3(-4, 0, -.4), Vector3(.22, 3.4, .2)); late.box(fr, Vector3(-4, 0, 4.2), Vector3(.22, 3.4, .2)); late.box(fr, Vector3(-4, 3.2, -.4), Vector3(.22, .25, 4.8)); add_text(Transform3D(Basis(Vector3.UP, PI / 2), Vector3(-3.78, 3.85, 2.)), "DELANCEY AUTO GLASS", Color(.62, .60, .52), .34, 4.4, "Oswald"); add_light(Vector3(-2.9, 3.6, 2.), Color(1, .55, .22), 3.5, 9., "")
	# tow yard
	_alley_clutter()
	_yard_flood(Vector3(28.6, 0, -27.6), Vector3(16, 0, -14))
	# the alley: a cold security light at each mouth and a sodium one over the chop shop, so its depth reads
	add_light(Vector3(-3.2, 5.6, 25.5), Color(.62, .80, 1.), 6.5, 15., "")
	add_light(Vector3(3.2, 5.6, -24.), Color(.62, .80, 1.), 5.5, 15., "hum")
	add_light(Vector3(2.6, 5.2, 9.), Color(1, .62, .28), 6., 14., "")
	late.xf = Transform3D(Basis(Vector3.UP, PI), Vector3(13, 0, -4.02)); late.box(Mat.surf("corrugated", 2., Color(.42, .44, .42)), Vector3(-5, 0, 0), Vector3(9, 3.4, 3.4), Color.WHITE, 16); late.xf = Transform3D.IDENTITY; add_box(Vector3(13.5, 1.7, -5.7), Vector3(9, 3.4, 3.4)); add_neon(Transform3D(Basis(Vector3.UP, PI), Vector3(13.5, 2.95, -7.52)), "KESSLER TOWING", Color(1, .45, .08), .5, 6.4, "Tilt", true); add_window(Transform3D(Basis(Vector3.UP, PI), Vector3(15.5, 1.7, -7.45)), .31, 1.2); spots.yard = Vector3(17, 0, -16)
	for i in 6: add_model("modular_chainlink_fence", Transform3D(Basis.IDENTITY, Vector3(5. + i * 1.86, 0, -30)), "fence")
	for i in 4: add_model("modular_chainlink_fence", Transform3D(Basis.IDENTITY, Vector3(23. + i * 1.86, 0, -30)), "fence")
	add_box(Vector3(9.1, 1.2, -30), Vector3(10.2, 2.5, .15)); add_box(Vector3(26, 1.2, -30), Vector3(8, 2.5, .15)); _blade(Vector3(29.9, 5.2, -30.1), "TOWING", Color(1, .5, .1), -1.)
	add_light(Vector3(17, 6.2, -9), Color(1, .72, .42), 7., 17., ""); spots.covered = Transform3D(Basis(Vector3.UP, .1), Vector3(26.5, .02, -9.5)); add_model("covered_car", spots.covered); add_box(Vector3(26.5, .7, -9.5), Vector3(1.8, 1.4, 4.4), .1)

func _blade(p: Vector3, txt: String, c: Color, side := 1.) -> void:
	var h := txt.length() * .85 + .4; late.box(Mat.surf("metal", 1., Color(.2, .2, .22), {"desat": 1.}), p + Vector3(-.12, -h * .5, .25 if side > 0 else -1.35), Vector3(.24, h, 1.1)); late.box(Mat.surf("rust", 1., Color(.2, .2, .2)), p + Vector3(-.03, h * .5 - .5, -.1 if side > 0 else -.4), Vector3(.06, .08, .5))
	for sx: float in [-1., 1.]:
		for i in txt.length(): add_neon_char(Transform3D(Basis(Vector3.UP, PI / 2 * sx), p + Vector3(sx * .14, h * .5 - .6 - i * .85, .8 * side)), txt[i], c)
	var l := add_light(p + Vector3(0, 0, 1.9 * side), c, 5., 13., "neon"); l.light_volumetric_fog_energy = 1.8
## Rubbish piled along the alley walls: [model, x, z, turn].
func _alley_clutter() -> void:
	var r := RandomNumberGenerator.new()
	r.seed = 91
	for q: Array in [["trashbag", -3.3, 27.6], ["trashbag", -2.7, 27.1], ["trashbag", -3.4, 26.6], ["cardboard_box_01", -2.9, 26.0], ["metal_trash_can", -3.4, 25.1], ["metal_trash_can", -3.3, 24.2], ["wooden_crate_01", -3.2, 22.6], ["old_tyre", -3.3, 21.4], ["trashbag", 3.1, 28.0], ["trashbag", 3.4, 27.3], ["cardboard_box_01", 2.7, 27.4], ["trashbag", 2.3, 21.0], ["plastic_crate_01", 3.2, 20.2], ["trashbag", 3.3, 19.4], ["cardboard_box_01", 3.0, 14.2], ["trashbag", -3.2, 12.0], ["trashbag", -2.8, 11.2], ["metal_trash_can", 3.4, 6.2], ["trashbag", 3.0, 5.4], ["old_tyre", -3.4, 7.6], ["old_tyre", -3.3, 8.3], ["hand_truck", -3.5, 6.2], ["trashbag", 3.2, -8.0], ["wooden_crate_01", 3.1, -10.0], ["trashbag", -3.2, -14.0], ["metal_trash_can", -3.4, -15.2]]:
		var t := Transform3D(Basis(Vector3.UP, r.randf() * TAU).scaled(Vector3.ONE * r.randf_range(.92, 1.18)), Vector3(q[1], .01, q[2]))
		add_model(q[0], t)

## A leaning pole with a hard sodium floodlight across the tow yard.
func _yard_flood(p: Vector3, at: Vector3) -> void:
	late.tube(Mat.surf("rust", 1.5, Color(.5, .45, .4), {"metal": .5}), PackedVector3Array([p, p + Vector3(-.1, 7.4, .1)]), .085, 8)
	late.cbox(Mat.surf("shutter", 1., Color(.3, .3, .3), {"metal": .7}), p + Vector3(-.25, 7.4, .25), Vector3(.55, .34, .5))
	late.cbox(Mat.emissive(Color(1, .74, .42), 26.), p + Vector3(-.36, 7.21, .36), Vector3(.40, .03, .34))
	var s := SpotLight3D.new()
	s.position = p + Vector3(-.4, 7.1, .4)
	static_root.add_child(s)
	s.look_at_from_position(s.position, at)
	s.light_color = Color(1, .70, .38)
	s.light_energy = 34.
	s.spot_range = 34.
	s.spot_angle = 48.
	s.spot_angle_attenuation = .7
	s.light_volumetric_fog_energy = 1.1
	s.light_specular = .6
	s.shadow_enabled = true
	s.distance_fade_enabled = true
	s.distance_fade_begin = 60.
	s.distance_fade_length = 15.

func add_neon_char(t: Transform3D, ch: String, c: Color) -> void:
	var m := Mat.emissive(c, 6.); _text(t, ch, m, .74, 2., "Tilt", .04)

func _row(a: float, b: float, make: Callable) -> void:
	var x := a
	while x < b - .1:
		var w := rng.randf_range(9.5, 13.5); if b - x - w < 8.5: w = b - x
		if w > 16.5: w = w * .5
		make.call(x, x + w, rng.randi_range(4, 6)); x += w

func _outer() -> void:
	var S := "street"; var N := ""; var sh := [{"type": "stoop"}, {"type": "shutter"}, {"type": "deli", "sign": "SAIGON PALACE", "color": Color(1, .75, .1), "light": Color(1, .8, .55), "font": "Limelight"}, {"type": "shutter"}, {"type": "stoop"}, {"type": "bar", "sign": "COCKTAILS", "color": Color(.2, .85, 1.), "light": Color(1, .5, .3), "font": "Tilt", "energy": 3.}, {"type": "shutter"}, {"type": "laundry", "sign": "XXX VIDEO", "color": Color(1, .1, .5), "light": Color(1, .4, .6), "flicker": true, "energy": 3.}, {"type": "shutter"}]
	var i := [0]; var pick := func() -> Dictionary: i[0] += 1; return sh[i[0] % sh.size()] if i[0] < 30 else sh[[0, 1, 3, 4, 6][i[0] % 5]]
	_row(-56, 56, func(a, b, f): _b(a, 50, b, 64, f, [N, S, S if b > 55 else N, S if a < -55 else N], {1: pick.call()}))
	_row(-56, 56, func(a, b, f): _b(a, -64, b, -50, f, [S, N, S if b > 55 else N, S if a < -55 else N], {0: pick.call()}))
	_row(-30, 30, func(a, b, f): _b(76, a, 90, b, f, [S if b > 29 else N, S if a < -29 else N, N, S], {3: pick.call()}))
	_row(-30, 30, func(a, b, f): _b(-90, a, -76, b, f, [S if b > 29 else N, S if a < -29 else N, S, N], {2: pick.call()}))
	for sx: float in [-1., 1.]: for sz: float in [-1., 1.]:
		var ew := 3 if sx > 0 else 2; var ns := 1 if sz > 0 else 0; var z0 := 50. if sz > 0 else -64.
		_row(76, EX, func(a, b, f): _b(a if sx > 0 else -b, z0, b if sx > 0 else -a, z0 + 14, f, [S if ns == 0 else N, S if ns == 1 else N, S if ew == 2 and a < 77 else N, S if ew == 3 and a < 77 else N], {ns: pick.call(), ew: {"type": "shutter"}}))
		_row(64, EZ, func(a, b, f): _b(76 if sx > 0 else -90, a if sz > 0 else -b, 90 if sx > 0 else -76, b if sz > 0 else -a, f, [N, N, S if ew == 2 else N, S if ew == 3 else N], {ew: pick.call()}); _b(42 if sx > 0 else -56, a if sz > 0 else -b, 56 if sx > 0 else -42, b if sz > 0 else -a, f, [N, N, S if sx > 0 else N, S if sx < 0 else N], {(2 if sx > 0 else 3): pick.call()}))
		_row(90, EX, func(a, b, f): _b(a if sx > 0 else -b, 16 if sz > 0 else -30, b if sx > 0 else -a, 30 if sz > 0 else -16, f, [S if sz > 0 else N, S if sz < 0 else N, N, N], {(0 if sz > 0 else 1): pick.call()}))
		_slab(late, Rect2(90 if sx > 0 else -EX, 30 if sz > 0 else -34, EX - 90, 4)); _slab(late, Rect2(56 if sx > 0 else -60, 64 if sz > 0 else -EZ, 4, EZ - 64)); _slab(late, Rect2(76 if sx > 0 else -90, 30 if sz > 0 else -34, 14, 4)); _slab(late, Rect2(56 if sx > 0 else -60, 50 if sz > 0 else -64, 4, 14))

# ---- lamps, signals, furniture ------------------------------------------------------------------------------
func _lamp(p: Vector3, dir: Vector3, working := 1) -> void:
	var k := late; var m := Mat.surf("greenMetal", 1.2, Color(.38, .42, .40), {"desat": .8, "metal": .5}); k.xf = Transform3D(Basis(dir, Vector3.UP, dir.cross(Vector3.UP)), p)
	k.lathe(m, Vector3.ZERO, PackedVector2Array([Vector2(.22, 0), Vector2(.22, .12), Vector2(.17, .16), Vector2(.16, .75), Vector2(.12, .82), Vector2(.105, .9), Vector2(.065, 7.6)]), 14)
	var arm := PackedVector3Array(); for i in 9: var t := i / 8.; arm.append(Vector3(t * 2.5, 7.4 + sin(t * PI * .5) * 1.1, 0))
	k.tube(m, arm, .05, 8, Color.WHITE, .035); k.tube(m, PackedVector3Array([Vector3(.03, 6.6, 0), Vector3(1.2, 8.08, 0)]), .02, 6); k.cbox(m, Vector3(2.78, 8.5, 0), Vector3(.75, .14, .30)); k.cbox(Mat.emissive(Color(1, .58, .22), 16. if working else .1), Vector3(2.83, 8.415, 0), Vector3(.46, .04, .22)); k.xf = Transform3D.IDENTITY
	add_box(p + Vector3(0, 2, 0), Vector3(.25, 4, .25))
	if working == 0: return
	var l := SpotLight3D.new(); l.position = p + dir * 2.83 + Vector3(0, 8.35, 0); l.rotation.x = -PI / 2; l.spot_range = 19; l.spot_angle = 66; l.spot_angle_attenuation = .75; l.spot_attenuation = 1.15; l.light_color = Color(1, .62, .27); l.light_energy = 21.; l.shadow_enabled = true; l.shadow_bias = .06; l.shadow_normal_bias = 1.4; l.shadow_blur = 1.3; l.light_size = .12; l.light_volumetric_fog_energy = .75; l.distance_fade_enabled = true; l.distance_fade_begin = 95; l.distance_fade_shadow = 42; l.distance_fade_length = 18; static_root.add_child(l); street_lamps.append(l)
	lights.append({"l": l, "e": 21., "fx": "flicker" if working == 2 else "", "s": rng.randf() * 100., "m": null, "me": 0.})

func _street_lamps() -> void:
	var y := KERB
	for x: float in [-47., -21., 9., 37.]: _lamp(Vector3(x, y, 33.4), Vector3(0, 0, 1), 0 if x == 9. else 1)
	for x: float in [-34., -8., 27., 51.]: _lamp(Vector3(x, y, 46.6), Vector3(0, 0, -1), 2 if x == 27. else 1)
	for x: float in [-40., -10., 34.]: _lamp(Vector3(x, y, -33.4), Vector3(0, 0, -1), 0 if x == -10. else 1)
	for x: float in [-52., 4., 52.]: _lamp(Vector3(x, y, -46.6), Vector3(0, 0, 1))
	for z: float in [-18., 18.]: _lamp(Vector3(59.4, y, z), Vector3(1, 0, 0)); _lamp(Vector3(-59.4, y, z), Vector3(-1, 0, 0))
	_lamp(Vector3(24.6, y, -33.4), Vector3(0, 0, 1)); _lamp(Vector3(-73.2, y, 47.2), Vector3(1, 0, -1).normalized()) # tow yard gate, diner junction
	_lamp(Vector3(72.6, y, 0), Vector3(-1, 0, 0), 2); _lamp(Vector3(-72.6, y, 0), Vector3(1, 0, 0))
	for s: float in [-1., 1.]: for t: float in [-1., 1.]: _lamp(Vector3(s * 95, y, t * 46.6), Vector3(0, 0, -t)); _lamp(Vector3(s * 122, y, t * 33.4), Vector3(0, 0, t)); _lamp(Vector3(s * 72.6, y, t * 72), Vector3(-s, 0, 0)); _lamp(Vector3(s * 59.4, y, t * 98), Vector3(s, 0, 0))

func _signals() -> void:
	for g in 2: signals[g] = []; for c in [Color(1, .06, .03), Color(1, .55, .05), Color(.10, 1, .55)]: var m := StandardMaterial3D.new(); m.albedo_color = c * .12; m.emission_enabled = true; m.emission = c; signals[g].append(m)
	var ym := Mat.surf("paintedMetal", 1.2, Color(.85, .70, .22), {"desat": .75}); var pm := Mat.surf("greenMetal", 1.2, Color(.30, .33, .32), {"desat": .8})
	for sx: float in [-1., 1.]: for sz: float in [-1., 1.]:
		var c := Vector3(CX * sx, 0, CZ * sz)
		for q in 2:
			var p := c + (Vector3(7.2, KERB, 7.2) if q == 0 else Vector3(-7.2, KERB, -7.2)); var d := (Vector3(-1, 0, 0) if q == 0 else Vector3(1, 0, 0)); var g := 0
			late.tube(pm, PackedVector3Array([p, p + Vector3(0, 5.6, 0)]), .09, 10, Color.WHITE, .07); late.tube(pm, PackedVector3Array([p + Vector3(0, 5.2, 0), p + d * 2.2 + Vector3(0, 5.75, 0), p + d * 5. + Vector3(0, 5.8, 0)]), .05, 8); add_box(p + Vector3(0, 2, 0), Vector3(.25, 4, .25))
			for h in [[p + d * 4.8 + Vector3(0, 5.2, 0), Vector3(0, 0, 1), 0], [p + d * 4.8 + Vector3(0, 5.2, 0), Vector3(0, 0, -1), 0], [p + Vector3(0, 3.4, 0) + d * .25, Vector3(1, 0, 0), 1], [p + Vector3(0, 3.4, 0) + d * .25, Vector3(-1, 0, 0), 1]]:
				g = h[2]; var n: Vector3 = h[1]; late.xf = Transform3D(Basis(Vector3.UP.cross(n), Vector3.UP, n), h[0]); late.cbox(ym, Vector3(0, 0, .10), Vector3(.30, .98, .2))
				for i in 3: late.xf = Transform3D(Basis(Vector3.UP.cross(n), Vector3.UP, n), h[0]) * Transform3D(Basis(Vector3.RIGHT, PI / 2), Vector3(0, .31 - i * .31, .20)); late.lathe(signals[g][i], Vector3.ZERO, PackedVector2Array([Vector2(.115, 0), Vector2(.10, .03), Vector2(0, .05)]), 14); late.lathe(ym, Vector3.ZERO, PackedVector2Array([Vector2(.125, 0), Vector2(.13, .16)]), 14)
			late.xf = Transform3D.IDENTITY
		var sp := c + Vector3(7.2, 0, 7.2); var gs := Mat.surf("plaster", 3., Color(.02, .20, .10), {"desat": 1., "grime": .2}); late.cbox(gs, sp + Vector3(.02, 4.3, .5), Vector3(.03, .24, 1.)); late.cbox(gs, sp + Vector3(-.5, 4.0, .02), Vector3(1., .24, .03)); add_text(Transform3D(Basis(Vector3.UP, -PI / 2), sp + Vector3(-.0, 4.3, .5)), "HARLAN AV" if sx < 0 else "PIKE ST", Color(.85, .85, .8), .15, .9, "Overpass"); add_text(Transform3D(Basis.IDENTITY, sp + Vector3(-.5, 4.0, .04)), "MERCER ST" if sz > 0 else "W 94 ST", Color(.85, .85, .8), .15, .9, "Overpass"); add_text(Transform3D(Basis(Vector3.UP, PI), sp + Vector3(-.5, 4.0, .0)), "MERCER ST" if sz > 0 else "W 94 ST", Color(.85, .85, .8), .15, .9, "Overpass")

## 0 = north-south has green
func signal_state(axis_ns: bool) -> int: # 0 red 1 amber 2 green
	var t := fmod(signal_time, 26.); var ns := 2 if t < 10. else (1 if t < 12.5 else 0); var ew := 2 if t >= 13. and t < 23. else (1 if t >= 23. and t < 25.5 else 0); return ns if axis_ns else ew

func _furniture() -> void:
	var y := KERB; var R := func(a: float) -> Basis: return Basis(Vector3.UP, a)
	# payphone kiosk near the yard
	payphone_pos = Vector3(2.4 + 3.2, y, -31.2); var fm := Mat.surf("shutter", 1., Color(.42, .45, .48), {"metal": .8, "normal_power": .15})
	for q: Vector3 in [payphone_pos, Vector3(-37.5, y, 46.9)]:
		var s := -1. if q.z < 0 else 1.; late.xf = Transform3D(R.call(PI if s < 0 else 0.), q); late.box(fm, Vector3(-.45, 0, -.25), Vector3(.05, 2.25, .55)); late.box(fm, Vector3(.40, 0, -.25), Vector3(.05, 2.25, .55)); late.box(fm, Vector3(-.45, .6, -.27), Vector3(.9, 1.65, .04)); late.box(fm, Vector3(-.5, 2.25, -.32), Vector3(1.0, .30, .66)); var bl := Mat.emissive(Color(.35, .6, 1.), 2.2); late.quad(bl, Vector3(-.46, 2.29, .345), Vector3(.46, 2.29, .345), Vector3(.46, 2.51, .345), Vector3(-.46, 2.51, .345)); var t := late.xf; late.xf = Transform3D.IDENTITY; add_text(t * Transform3D(Basis.IDENTITY, Vector3(0, 2.4, .35)), "TELEPHONE", Color(.95, .95, 1.), .16, .8, "Overpass"); add_model("korean_public_payphone_01", t * Transform3D(Basis.IDENTITY, Vector3(.06, 1.05, -.12))); add_light(t * Vector3(0, 2.1, .35), Color(.55, .75, 1.), 1.6, 4.5, "hum"); add_box(q + Vector3(0, 1.2, 0), Vector3(1, 2.4, .5))
	# hydrants, utility boxes, mailboxes, newspaper boxes, meters
	for h in [Vector3(-29, y, 33.2), Vector3(44, y, 46.8), Vector3(-16, y, -46.8), Vector3(59.2, y, 6), Vector3(-72.8, y, -14)]: add_model("fire_hydrant", Transform3D(R.call(rng.randf() * TAU), h) * Transform3D(Basis.IDENTITY, Vector3(.30, 0, 0)), "new"); add_box(h + Vector3(0, .4, 0), Vector3(.3, .8, .3))
	for u in [[Vector3(-41, y, 30.45), 0.], [Vector3(24, y, -46.9), PI], [Vector3(72.9, y, -22), PI / 2]]: add_model("utility_box_02", Transform3D(R.call(u[1]), u[0])); add_box(u[0] + Vector3(0, .56, 0), Vector3(.9, 1.1, .9))
	for p: Vector3 in [Vector3(31, y, 33.1), Vector3(-49, y, 46.9), Vector3(-59.1, y, -9)]: _mailbox(p)
	for g in [[Vector3(-52.6, y, 33.2), 4, 0.], [Vector3(3.0 + 4, y, 46.9), 3, PI], [Vector3(50, y, -33.2), 4, PI]]:
		for i in g[1]: _newsbox(g[0] + Vector3(i * .55, 0, 0), g[2], [Color(.55, .08, .06), Color(.08, .2, .42), Color(.7, .5, .08), Color(.08, .3, .18)][i % 4])
	for s in [[-1, 33.55], [1, 46.45], [-1, -33.55], [1, -46.45]]:
		for i in 12: var x := -52. + i * 6.6; if absf(x) > 6: _meter(Vector3(x, y, s[1]))
	# rubbish
	for c in [Vector3(-39, y, 30.9), Vector3(20.5, y, 30.8), Vector3(41, y, 30.8), Vector3(-26, y, -30.9), Vector3(-15, y, 49.2), Vector3(38, y, 49.2), Vector3(-60 + 3.2, y, 3), Vector3(75, y, 14), Vector3(-3.1, .02, 22), Vector3(3.2, .02, 18), Vector3(-3.1, .02, -12), Vector3(3.1, .02, 10), Vector3(-3, .02, -24), Vector3(47, y, -30.8), Vector3(25, .02, -5.5)]:
		for i in rng.randi_range(4, 8): add_model("trashbag", Transform3D(R.call(rng.randf() * TAU).scaled(Vector3.ONE * rng.randf_range(1.0, 1.55)), c + Vector3(rng.randf_range(-.9, .9), (0. if i < 5 else .42), rng.randf_range(-.35, .35))))
		if rng.randf() < .7: add_model("cardboard_box_01", Transform3D(R.call(rng.randf() * TAU).scaled(Vector3.ONE * 1.3), c + Vector3(rng.randf_range(-1.3, 1.3), 0, .5)))
	for c in [Vector3(-3.3, .02, 9), Vector3(3.3, .02, 24.5)]: _dumpster(c, 1. if c.x < 0 else -1.)
	for t in [Vector3(9, 0, -9.3), Vector3(8.4, 0, -8.6), Vector3(9.7, 0, -8.4), Vector3(28.5, 0, -14), Vector3(28.6, 0, -15)]: for i in 3: add_model("old_tyre", Transform3D(Basis(Vector3.RIGHT, PI / 2), t + Vector3(rng.randf() * .06, .09 + i * .165, 0)))
	add_model("hand_truck", Transform3D(R.call(2.6), Vector3(19.4, .02, -7))); for c in [Vector3(20.6, .02, -5), Vector3(21.3, .02, -5.1), Vector3(20.9, .33, -5.05)]: add_model("wooden_crate_01", Transform3D(R.call(rng.randf()), c))
	for c in [Vector3(17.5, y, 30.6), Vector3(17.9, y, 30.65), Vector3(17.7, y + .26, 30.6), Vector3(3.3, .02, 28)]: add_model("plastic_crate_01", Transform3D(R.call(rng.randf()), c))
	for b in [[EX - 5, CZ, 1], [EX - 5, -CZ, 1], [-EX + 5, CZ, 1], [-EX + 5, -CZ, 1], [CX, EZ - 5, 0], [CX, -EZ + 5, 0], [-CX, EZ - 5, 0], [-CX, -EZ + 5, 0]]:
		for i in 7: var o := -5. + i * 1.67; add_model("concrete_road_barrier", Transform3D(R.call(PI / 2 if b[2] else 0.), Vector3(b[0], 0, b[1] + o) if b[2] else Vector3(b[0] + o, 0, b[1])))
	# manholes and steam
	for i in [Vector3(-30, .008, 41.6), Vector3(14, .008, 38.4), Vector3(48, .008, 40), Vector3(-66, .008, -10), Vector3(66, .008, 12), Vector3(-22, .008, -40.4), Vector3(20, .008, -38.6)]: add_model("water_manhole_cover", Transform3D(R.call(rng.randf() * 6), i))
	steam_spots = [Vector3(-30, .05, 41.6), Vector3(48, .05, 40), Vector3(-22, .05, -40.4), Vector3(66, .05, 12), Vector3(-1.5, .05, -6)]
	# parked cars
	for x: float in [-50.5, -43.8, -36.5, -17.5, -10.8, 12.5, 19.4, 33, 40.2]: parking.append(Transform3D(R.call(PI / 2), Vector3(x, 0, CZ - 4.75)))
	for x: float in [-45, -27.5, -20.4, -2, 5, 33.8, 47.2]: parking.append(Transform3D(R.call(-PI / 2), Vector3(x, 0, CZ + 4.75)))
	for x: float in [-47, -33.4, -26.4, 36.2, 43.4]: parking.append(Transform3D(R.call(-PI / 2), Vector3(x, 0, -CZ + 4.75)))
	for x: float in [-41, -10.5, 11.8, 30, 37]: parking.append(Transform3D(R.call(PI / 2), Vector3(x, 0, -CZ - 4.75)))
	for z: float in [-21, -7, 11.2]: parking.append(Transform3D(R.call(PI), Vector3(CX - 4.75, 0, z))); parking.append(Transform3D(R.call(0.), Vector3(-CX + 4.75, 0, z + 3)))
	for z: float in [-15, 7.]: parking.append(Transform3D(R.call(0.), Vector3(CX + 4.75, 0, z))); parking.append(Transform3D(R.call(PI), Vector3(-CX - 4.75, 0, z)))
	for x: float in [88, 102, 116]: parking.append(Transform3D(R.call(PI / 2), Vector3(x, 0, CZ - 4.75))); parking.append(Transform3D(R.call(-PI / 2), Vector3(-x, 0, CZ + 4.75)))

func _mailbox(p: Vector3) -> void:
	var m := Mat.surf("paintedMetal", 1.1, Color(.16, .26, .50), {"desat": .95, "grime": .8}); late.box(m, p + Vector3(-.26, .15, -.25), Vector3(.52, .85, .5)); add_box(p + Vector3(0, .65, 0), Vector3(.52, 1.3, .5))
	for i in 8: var a0 := PI * i / 8; var a1 := PI * (i + 1) / 8; late.quad(m, p + Vector3(.26, 1. + sin(a0) * .25, cos(a0) * .25), p + Vector3(.26, 1. + sin(a1) * .25, cos(a1) * .25), p + Vector3(-.26, 1. + sin(a1) * .25, cos(a1) * .25), p + Vector3(-.26, 1. + sin(a0) * .25, cos(a0) * .25)); for sx: float in [-1., 1.]: var e := [p + Vector3(sx * .26, 1., 0), p + Vector3(sx * .26, 1. + sin(a0) * .25, cos(a0) * .25), p + Vector3(sx * .26, 1. + sin(a1) * .25, cos(a1) * .25)]; late.quad(m, e[0], e[2 if sx > 0 else 1], e[1 if sx > 0 else 2], e[0])
	for sx: float in [-.2, .2]: for sz: float in [-.19, .19]: late.box(m, p + Vector3(sx - .03, 0, sz - .03), Vector3(.06, .16, .06))
func _newsbox(p: Vector3, rot: float, c: Color) -> void:
	var m := Mat.surf("paintedMetal", 1., c * 1.8, {"desat": 1., "grime": .9}); late.xf = Transform3D(Basis(Vector3.UP, rot), p); late.box(m, Vector3(-.23, .35, -.2), Vector3(.46, .75, .4)); late.box(m, Vector3(-.05, 0, -.05), Vector3(.1, .36, .1)); late.box(m, Vector3(-.2, 0, -.18), Vector3(.4, .03, .36)); late.quad(Mat.glass(.5), Vector3(-.17, .55, -.205), Vector3(-.17, .95, -.205), Vector3(.17, .95, -.205), Vector3(.17, .55, -.205)); late.xf = Transform3D.IDENTITY; add_box(p + Vector3(0, .55, 0), Vector3(.46, 1.1, .4))
func _meter(p: Vector3) -> void:
	var m := Mat.surf("shutter", .6, Color(.45, .46, .48), {"metal": .8, "normal_power": .2}); late.tube(m, PackedVector3Array([p, p + Vector3(0, 1.1, 0)]), .028, 7); late.lathe(m, p + Vector3(0, 1.08, 0), PackedVector2Array([Vector2(.03, 0), Vector2(.07, .04), Vector2(.075, .22), Vector2(.05, .29), Vector2(0, .31)]), 10)
func _dumpster(p: Vector3, s: float) -> void:
	var m := Mat.surf("greenMetal", 1.8, Color(.65, .70, .62), {"grime": 1.}); late.xf = Transform3D(Basis(Vector3.UP, PI / 2 * s), p); for w: Array in [[Vector3(-1.05, .18, -.62), Vector3(2.1, .42, 1.2)], [Vector3(-1.05, .6, -.62), Vector3(2.1, .63, .05)], [Vector3(-1.05, .6, .53), Vector3(2.1, .63, .05)], [Vector3(-1.05, .6, -.57), Vector3(.05, .63, 1.1)], [Vector3(1., .6, -.57), Vector3(.05, .63, 1.1)], [Vector3(-1.12, 1.18, -.68), Vector3(2.24, .10, .11)], [Vector3(-1.12, 1.18, .53), Vector3(2.24, .10, .11)], [Vector3(-1.12, 1.18, -.57), Vector3(.12, .10, 1.1)], [Vector3(1., 1.18, -.57), Vector3(.12, .10, 1.1)]]: late.box(m, w[0], w[1]) # open tub
	for i in 5: late.box(m, Vector3(-.98 + i * .47, .2, .58), Vector3(.07, .98, .05))
	late.box(Mat.surf("leather", 1., Color(.06, .06, .07)), Vector3(-1.08, 1.28, -.66), Vector3(1.06, .05, 1.28)); late.xf = Transform3D(Basis(Vector3.UP, PI / 2 * s), p) * Transform3D(Basis(Vector3.RIGHT, -1.2), Vector3(.02, 1.3, -.62)); late.box(Mat.surf("leather", 1., Color(.06, .06, .07)), Vector3(0, 0, 0), Vector3(1.06, .05, 1.28)); late.xf = Transform3D.IDENTITY; add_box(p + Vector3(0, .65, 0), Vector3(1.3, 1.3, 2.2)); for i in 5: add_model("trashbag", Transform3D(Basis(Vector3.UP, i * 1.7).scaled(Vector3.ONE * 1.3), p + Vector3(rng.randf_range(-.2, .2), .62, rng.randf_range(-.6, .6))))

func _scaffold(p: Vector3, w: float) -> void:
	var st := Mat.surf("rust", 1.1, Color(.42, .42, .44), {"desat": .5}); var ply := Mat.surf("wood", 1.5, Color(.30, .42, .36)); var n := int(w / 2.4); var d := 3.1; late.xf = Transform3D(Basis.IDENTITY, p + Vector3(0, 0, 1.75))
	for i in n + 1:
		var x := i * 2.4
		for z: float in [0., d - .2]: late.tube(st, PackedVector3Array([Vector3(x, 0, z), Vector3(x, 9.4 if z == 0. else 5.4, z)]), .03, 7); late.box(st, Vector3(x - .1, 0, z - .1), Vector3(.2, .02, .2)); if z > 0: add_box(p + Vector3(x, 1.5, 1.75 + z), Vector3(.08, 3, .08))
		late.tube(st, PackedVector3Array([Vector3(x, 3., 0), Vector3(x, 3., d)]), .03, 6)
		if i < n: late.tube(st, PackedVector3Array([Vector3(x, .3, 0), Vector3(x + 2.4, 2.8, 0)]), .018, 5); late.tube(st, PackedVector3Array([Vector3(x + 2.4, 3.3, d - .2), Vector3(x, 5.2, d - .2)]), .018, 5); late.tube(st, PackedVector3Array([Vector3(x, 6., .0), Vector3(x + 2.4, 8.8, .0)]), .018, 5)
	for yy: float in [3.05, 6.1, 9.1]: late.box(ply, Vector3(-.1, yy, -.1), Vector3(n * 2.4 + .2, .06, d if yy < 4 else 1.4)); late.tube(st, PackedVector3Array([Vector3(0, yy - .05, d - .2 if yy < 4 else 1.2), Vector3(n * 2.4, yy - .05, d - .2 if yy < 4 else 1.2)]), .03, 6); late.tube(st, PackedVector3Array([Vector3(0, yy - .05, 0), Vector3(n * 2.4, yy - .05, 0)]), .03, 6)
	late.box(ply, Vector3(-.1, 3.1, d - .08), Vector3(n * 2.4 + .2, 1.1, .05)); late.xf = Transform3D.IDENTITY
	for i in 3: var q := p + Vector3(2.4 + i * 7.2, 2.75, 3.2); late.cbox(Mat.emissive(Color(1, .8, .5), 12.), q, Vector3(.07, .11, .07)); add_light(q, Color(1, .72, .4), 2.4, 6.5, "flicker" if i == 1 else "")
	for i in 7: add_poster(Transform3D(Basis.IDENTITY, p + Vector3(1. + i * 2.4 + rng.randf() * .8, 3.62, 1.75 + d - .02)), [0, 2, 4, 7, 3, 2, 0][i], 1.05)
	for i in 4: drips.append([p + Vector3(n * .3 + i * 5.6, 3., 1.75 + d), Basis.IDENTITY, 5.])

func _subway() -> void:
	var h := Rect2(18, 47.2, 5.2, 1.7); var t := Mat.surf("tiles", .9, Color(.85, .85, .8), {"expose": .2, "grime": 1.}); var st := Mat.surf("concrete", 1.5, Color(.7, .7, .7), {"desat": .8}); var iron := Mat.surf("greenMetal", 1., Color(.35, .5, .42)); var a := h.position; var e := h.end
	for i in 14: late.box(st, Vector3(a.x + i * .30, KERB - (i + 1) * .19 - .5, a.y), Vector3(.31, .5, h.size.y))
	late.quad(t, Vector3(a.x, -3.2, a.y), Vector3(e.x, -3.2, a.y), Vector3(e.x, KERB, a.y), Vector3(a.x, KERB, a.y)); late.quad(t, Vector3(e.x, -3.2, e.y), Vector3(a.x, -3.2, e.y), Vector3(a.x, KERB, e.y), Vector3(e.x, KERB, e.y)); late.quad(t, Vector3(e.x, -3.2, a.y), Vector3(e.x, -3.2, e.y), Vector3(e.x, KERB, e.y), Vector3(e.x, KERB, a.y), Color(.35, .35, .3))
	for s in [[Vector3(a.x + .1, KERB, a.y), Vector3(e.x, KERB, a.y)], [Vector3(e.x, KERB, a.y), Vector3(e.x, KERB, e.y)], [Vector3(e.x, KERB, e.y), Vector3(a.x + .1, KERB, e.y)]]:
		var v: Vector3 = s[1] - s[0]; var n := int(v.length() / .13); late.tube(iron, PackedVector3Array([s[0] + Vector3(0, 1.05, 0), s[1] + Vector3(0, 1.05, 0)]), .035, 8); late.tube(iron, PackedVector3Array([s[0] + Vector3(0, .12, 0), s[1] + Vector3(0, .12, 0)]), .025, 6); for i in n + 1: late.tube(iron, PackedVector3Array([s[0] + v * (float(i) / n) + Vector3(0, .12, 0), s[0] + v * (float(i) / n) + Vector3(0, 1.05, 0)]), .010, 4)
		add_box((s[0] + s[1]) * .5 + Vector3(0, .6, 0), Vector3(maxf(absf(v.x), .1), 1.2, maxf(absf(v.z), .1)))
	for z: float in [a.y, e.y]: var p := Vector3(a.x + .1, KERB, z); late.tube(iron, PackedVector3Array([p, p + Vector3(0, 2.7, 0)]), .06, 10); late.lathe(Mat.emissive(Color(.15, 1, .42), 3.2), p + Vector3(0, 2.7, 0), PackedVector2Array([Vector2(.05, 0), Vector2(.15, .06), Vector2(.19, .18), Vector2(.15, .30), Vector2(0, .37)]), 16); add_light(p + Vector3(-.3, 2.8, 0), Color(.25, 1, .5), 1.7, 6.5, "hum")
	late.cbox(Mat.surf("plaster", 3., Color(.03, .03, .035), {"desat": 1.}), Vector3(a.x + .1, 2.45, h.get_center().y), Vector3(.06, .42, h.size.y - .1)); add_text(Transform3D(Basis(Vector3.UP, -PI / 2), Vector3(a.x + .06, 2.52, h.get_center().y)), "MERCER ST STATION", Color(.9, .9, .88), .16, 1.4, "Overpass"); add_text(Transform3D(Basis(Vector3.UP, -PI / 2), Vector3(a.x + .06, 2.32, h.get_center().y)), "DOWNTOWN  ·  EXIT ONLY", Color(.9, .75, .2), .09, 1.4, "Overpass")
	late.xf = Transform3D(Basis(Vector3.UP, PI / 2), Vector3(a.x + .35, KERB, e.y)); for i in 14: late.tube(iron, PackedVector3Array([Vector3(i * .13, 0, 0), Vector3(i * .13, 1.5, 0)]), .012, 4); late.xf = Transform3D.IDENTITY; add_box(Vector3(a.x + .35, 1, h.get_center().y), Vector3(.1, 2, h.size.y)); add_light(Vector3(e.x - 1., -1.2, h.get_center().y), Color(.95, 1, .72), 1.6, 6., "flicker"); spots.subway = Vector3(20.6, -1, 48)

func _wires() -> void:
	var m := Mat.surf("leather", 1., Color(.02, .02, .022), {"grime": 0.}); var w := func(a: Vector3, b: Vector3, sag: float) -> void: var p := PackedVector3Array(); for i in 13: var t := i / 12.; p.append(a.lerp(b, t) - Vector3(0, sag * 4. * t * (1. - t), 0)); late.tube(m, p, .014, 4)
	for x: float in [-38, -20, 2, 22, 43]: w.call(Vector3(x, 9.8, 30), Vector3(x + rng.randf_range(-5, 5), 10.5, 50), .8); w.call(Vector3(x + .5, 9.5, 30), Vector3(x + rng.randf_range(-3, 3), 9.6, 50), 1.1)
	for x: float in [-30, 2, 33]: w.call(Vector3(x, 10, -30), Vector3(x + rng.randf_range(-5, 5), 9.5, -50), .9)
	for z: float in [-20, 4, 22]: w.call(Vector3(56, 10, z), Vector3(76, 9.6, z + rng.randf_range(-4, 4)), .8); w.call(Vector3(-56, 9.4, z), Vector3(-76, 10, z + rng.randf_range(-4, 4)), 1.)
	for z: float in [-26, -18, -9, -3, 6, 12, 19, 26]: w.call(Vector3(-4, rng.randf_range(5.5, 9), z), Vector3(4, rng.randf_range(5.5, 9), z + rng.randf_range(-1.5, 1.5)), .5)

func _skyline() -> void:
	var m := ShaderMaterial.new(); m.shader = load("res://shaders/skyline.gdshader"); var k := Kit.new()
	for i in 90: var a := rng.randf() * TAU; var d := rng.randf_range(175, 330); var w := rng.randf_range(16, 34); var h := rng.randf_range(26, 60) + maxf(0, rng.randf() - .55) * 200; var c := Vector3(cos(a) * d * 1.05, 0, sin(a) * d); var col := Color(rng.randf(), 0, 0); k.cbox(m, c + Vector3(0, h * .5, 0), Vector3(w, h, w), col, 4); if h > 70: k.cbox(m, c + Vector3(0, h + 5, 0), Vector3(w * .6, 12, w * .6), col, 4); k.tube(m, PackedVector3Array([c + Vector3(0, h + 10, 0), c + Vector3(0, h + 28, 0)]), .7, 5, col)
	var mi := k.commit(self, "skyline", false); mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED

func _bounds() -> void:
	for s: float in [-1., 1.]: for t: float in [-1., 1.]: add_box(Vector3(s * (EX - 5), 3, t * CZ), Vector3(1, 8, 22)); add_box(Vector3(s * CX, 3, t * (EZ - 5)), Vector3(22, 8, 1))
	for r in [[Vector3(0, 30, 0), 1]]: pass

func _probes() -> void:
	for p in [Vector3(-34, 4, 40), Vector3(0, 4, 40), Vector3(34, 4, 40), Vector3(-66, 4, 0), Vector3(66, 4, 0), Vector3(-34, 4, -40), Vector3(0, 4, -40), Vector3(34, 4, -40), Vector3(0, 4, 0), Vector3(-66, 4, 40), Vector3(66, 4, 40), Vector3(66, 4, -40), Vector3(-66, 4, -40), Vector3(17, 4, -17)]:
		var r := ReflectionProbe.new(); r.position = p; r.size = Vector3(8.4, 22, 62) if p.x == 0 and p.z == 0 else (Vector3(26, 14, 26) if p.x == 17 else (Vector3(36, 26, 22) if absf(p.x) < 50 else (Vector3(22, 26, 60) if p.z == 0 else Vector3(24, 26, 24)))); r.origin_offset = Vector3(0, -1.5, 0); r.box_projection = true; r.max_distance = 90; r.intensity = .85; r.ambient_mode = ReflectionProbe.AMBIENT_DISABLED; r.update_mode = ReflectionProbe.UPDATE_ONCE; r.blend_distance = 2.; r.cull_mask = 1; add_child(r)

# ---- windows, instancing ----------------------------------------------------------------------------------------
func _window_meshes() -> void:
	var k := Kit.new(); var m := Mat.surf("greenMetal", 1., Color(.42, .42, .40), {"desat": .9, "grime": .4}); var w := .55; var h := .875
	for b in [[-w, -h, .07, 2 * h], [w - .07, -h, .07, 2 * h]]: k.box(m, Vector3(b[0], b[1], -.05), Vector3(b[2], b[3], .09), Color.WHITE, 16)
	for y: float in [-h, h - .07, -.035]: k.box(m, Vector3(-w + .07, y, -.05), Vector3(2 * w - .14, .07, .085 if y != -.035 else .07), Color.WHITE, 16)
	k.box(m, Vector3(-.015, .035, -.03), Vector3(.03, h - .1, .03), Color.WHITE, 16); var g := Kit.new(); g.quad(Mat.window_mat(), Vector3(-w, -h, -.02), Vector3(w, -h, -.02), Vector3(w, h, -.02), Vector3(-w, h, -.02)); win_meshes = [k.mesh(), g.mesh()]

func _mm(mesh: Mesh, xs: Array, custom := false, shadow := true, vis := 0.) -> MultiMeshInstance3D:
	var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.use_custom_data = custom; mm.mesh = mesh; mm.instance_count = xs.size()
	for i in xs.size():
		if custom: mm.set_instance_transform(i, xs[i][0]); mm.set_instance_custom_data(i, xs[i][1])
		else: mm.set_instance_transform(i, xs[i])
	var mi := MultiMeshInstance3D.new(); mi.multimesh = mm; mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; static_root.add_child(mi); if vis > 0: mi.visibility_range_end = vis
	return mi

func _flush() -> void:
	for d in [windows, panes]: for c in d: _mm(win_meshes[1], d[c], true, false); _mm(win_meshes[0], d[c].map(func(e): return e[0]), false, false)
	late.commit(static_root, "details")
	for key: String in models:
		var id := key.get_slice("|", 0); var part := key.get_slice("|", 1); var s: Node = load("res://assets/models/%s/%s.gltf" % [id, id]).instantiate(); var cells := {}
		for t: Transform3D in models[key]: var c := _cell(t.origin) if models[key].size() > 24 else Vector2i.ZERO; if not cells.has(c): cells[c] = []; cells[c].append(t)
		for mi: MeshInstance3D in s.find_children("*", "MeshInstance3D", true, false):
			var n := String(mi.name)
			if part == "new" and n.ends_with("_aged"): continue
			if part == "fence" and n not in ["modular_chainlink_fence_double", "modular_chainlink_fence_post"]: continue
			if part not in ["", "new", "fence"] and n != part: continue
			var x := mi.transform; var p := mi.get_parent() as Node3D
			while p and p != s: x = p.transform * x; p = p.get_parent() as Node3D
			var keep_o := part in ["", "new"]
			if part == "fence": x = Transform3D(x.basis, Vector3(-mi.mesh.get_aabb().get_center().x if n.ends_with("double") else -.93, 0, 0))
			if part.begins_with("modular_fire_escape"): x = Transform3D.IDENTITY
			for i in mi.mesh.get_surface_count(): _wet_material(mi.mesh.surface_get_material(i))
			for c in cells: _mm(mi.mesh, cells[c].map(func(t): return t * x), false, id not in ["modular_chainlink_fence"], 70. if keep_o and id != "covered_car" else 95.)
		s.free()

func _wet_material(m: Material) -> void:
	if m is BaseMaterial3D and not m.has_meta("wet"): m.set_meta("wet", true); m.albedo_color = m.albedo_color * Color(.62, .62, .64); m.roughness = m.roughness * .55; m.metallic_specular = .6; m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC

func _process(dt: float) -> void:
	signal_time += dt
	for g in 2: var s := signal_state(g == 0); for i in 3: signals[g][i].emission_energy_multiplier = 9. if i == s else .02
	var t := Time.get_ticks_msec() * .001
	for e in lights:
		if e.fx == "": continue
		var k := 1.
		match e.fx:
			"flicker": var n := sin(t * 23. + e.s) * sin(t * 7.3 + e.s * 2.) * sin(t * 1.9 + e.s); k = .15 if n > .32 else (1. if n < .24 else .6)
			"neon": k = .1 if fmod(t + e.s, 7.3) < .09 or fmod(t * 1.7 + e.s, 11.) < .16 else 1.
			"hum": k = .94 + .06 * sin(t * 40. + e.s)
		e.l.light_energy = e.e * k; if e.m: e.m.emission_energy_multiplier = e.me * k
