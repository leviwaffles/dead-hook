class_name Place extends Node3D
## Shared builder for pieces of city: registers walls, windows, props, lamps and signs, then batches them into few meshes.
const KERB := .15
var static_root: Node3D; var phys: StaticBody3D; var late := Kit.new(); var rng := RandomNumberGenerator.new()
var loose: Array[Dictionary] = [] # rubbish that can be picked up
var bins: Array[Transform3D] = [] # where the dumpsters stand
var fronts: Array[Dictionary] = [] # shops along the streets: at, out (away from the wall), w, type, sign
var windows := {}; var panes := {}; var models := {}; var lights: Array[Dictionary] = []; var parking: Array[Transform3D] = []; var street_lamps: Array[SpotLight3D] = []; var drips: Array[Array] = []; var steam_spots: Array[Vector3] = []
var roofs: Array[Dictionary] = []; var escapes: Array[Dictionary] = []; var climbs: Array[Dictionary] = []; var awnings: Array[AABB] = [] # see Roofs
var decal_n := 0; var merge: Kit = null; var solid: Array[AABB] = [] # merge: buildings share this kit; solid: boxes that hide what is behind them
static var win_meshes := []; static var fonts := {}

func open_site(seed_: int) -> void:
	rng.seed = seed_; static_root = Node3D.new(); static_root.name = "Static"; add_child(static_root); phys = StaticBody3D.new(); phys.name = "Solid"; phys.collision_layer = 1; phys.collision_mask = 0; add_child(phys)
	if win_meshes.is_empty(): _window_meshes()

## Chain-link fence with posts and rails; you can see through it but not walk through it.
func add_fence(a: Vector3, b: Vector3, h := 2.4) -> void:
	var v := b - a; var ang := atan2(-v.z, v.x); var l := v.length(); var st := Mat.surf("shutter", 1.2, Color(.42, .44, .45), {"metal": .7, "normal_power": .2}); late.xf = Transform3D(Basis(Vector3.UP, ang), a)
	for i in roundi(l / 2.6) + 1: var x := l * i / roundi(l / 2.6); late.tube(st, PackedVector3Array([Vector3(x, 0, 0), Vector3(x, h + .1, 0)]), .035, 6)
	for y: float in [.08, h]: late.tube(st, PackedVector3Array([Vector3(0, y, 0), Vector3(l, y, 0)]), .022, 5)
	late.quad(_wire(), Vector3(0, .08, 0), Vector3(l, .08, 0), Vector3(l, h, 0), Vector3(0, h, 0), Color.WHITE, Rect2(0, 0, l / .32, h / .32)); late.xf = Transform3D.IDENTITY
	add_box((a + b) * .5 + Vector3(0, h * .5, 0), Vector3(l, h, .12), ang)
static func _wire() -> StandardMaterial3D:
	if Mat.cache.has("chainlink"): return Mat.cache["chainlink"]
	var im := Image.create(128, 128, false, Image.FORMAT_RGBA8) # four diamonds a side
	for y in 128: for x in 128: var d := minf(absf(fposmod(x + y, 32.) - 16.), absf(fposmod(x - y, 32.) - 16.)); im.set_pixel(x, y, Color(.62, .64, .66, clampf(2.4 - d, 0., 1.)))
	im.generate_mipmaps(); var m := StandardMaterial3D.new(); m.albedo_texture = ImageTexture.create_from_image(im); m.albedo_color = Color(.55, .57, .6, 1.); m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; m.cull_mode = BaseMaterial3D.CULL_DISABLED; m.metallic = .5; m.roughness = .35; m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC; Mat.cache["chainlink"] = m; return m

## One cheap occluder for all the buildings here, so streets hide what they should.
func _occluder() -> void:
	if solid.is_empty(): return
	var v := PackedVector3Array(); var ix := PackedInt32Array()
	for b in solid:
		var k := v.size(); for c in 8: v.append(b.position + b.size * Vector3(c & 1, (c >> 1) & 1, (c >> 2) & 1))
		for t in [0, 1, 3, 0, 3, 2, 4, 6, 7, 4, 7, 5, 0, 4, 5, 0, 5, 1, 2, 3, 7, 2, 7, 6, 0, 2, 6, 0, 6, 4, 1, 5, 7, 1, 7, 3]: ix.append(k + t)
	var o := OccluderInstance3D.new(); var a := ArrayOccluder3D.new(); a.set_arrays(v, ix); o.occluder = a; static_root.add_child(o)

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
	Swing.beat()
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
	Swing.beat()
	var l := OmniLight3D.new(); l.position = p; l.light_color = c; l.light_energy = e; l.omni_range = range_; l.omni_attenuation = 1.3; l.shadow_enabled = shadow; l.light_volumetric_fog_energy = .4; l.distance_fade_enabled = true; l.distance_fade_begin = 70; l.distance_fade_length = 15; l.light_specular = .4; static_root.add_child(l)
	lights.append({"l": l, "e": e, "fx": fx, "s": rng.randf() * 100., "m": null, "me": 0.}); return l
func add_wall_lamp(t: Transform3D, broken: bool) -> void:
	add_model("industrial_wall_sconce", t); if broken: return
	add_light(t * Vector3(0, .05, .55), Color(1, .66, .34), 4.6, 10., "flicker" if rng.randf() < .3 else ""); late.xf = t; late.cbox(Mat.emissive(Color(1, .7, .4), 9.), Vector3(0, .06, .15), Vector3(.07, .07, .07)); late.xf = Transform3D.IDENTITY
func font(n: String) -> Font:
	if not fonts.has(n): fonts[n] = load("res://assets/fonts/%s.ttf" % n)
	return fonts[n]
func _text(t: Transform3D, txt: String, m: Material, h: float, maxw: float, f: String, depth: float) -> MeshInstance3D:
	Swing.beat()
	var tm := TextMesh.new(); tm.text = txt; tm.font = font(f); tm.font_size = 64; var sz := font(f).get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 64); var px := minf(h / 48., maxw / maxf(sz.x, 1.)); tm.pixel_size = px; tm.depth = depth; tm.curve_step = 2.; tm.material = m
	var mi := MeshInstance3D.new(); mi.mesh = tm; mi.transform = t; mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; mi.visibility_range_end = 110; static_root.add_child(mi); return mi
func add_text(t: Transform3D, txt: String, c: Color, h: float, maxw: float, f := "Oswald") -> void:
	var m := StandardMaterial3D.new(); m.albedo_color = c; m.roughness = .5; _text(t, txt, m, h, maxw, f, .02)
func add_neon(t: Transform3D, txt: String, c: Color, h: float, maxw: float, f := "Tilt", flicker := false) -> void:
	var m := StandardMaterial3D.new(); m.albedo_color = c * .3; m.emission_enabled = true; m.emission = c.lerp(Color.WHITE, .12); m.emission_energy_multiplier = 5.5; _text(t, txt, m, h, maxw, f, .035)
	var l := add_light(t * Vector3(0, -.15, 1.1), c, 4.2, 11., "neon" if flicker else "hum"); lights[-1].m = m; lights[-1].me = 5.5; l.light_volumetric_fog_energy = 1.1; l.light_size = .15; l.light_specular = .26
func add_drips(p: Vector3, b: Basis, w: float) -> void: drips.append([p, b, w])
## Rusted scanned fire escape: platform, railing and stair per storey, drop ladder at the bottom.
static var _fe := {}
func add_fire_escape(t: Transform3D, x: float, floors: int, flip: int) -> void:
	if _fe.is_empty():
		var s: Node = load("res://assets/models/modular_fire_escape/modular_fire_escape.gltf").instantiate(); var rl: MeshInstance3D = s.get_node("modular_fire_escape_railing_middle"); var v: PackedVector3Array = rl.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]; var ab := rl.mesh.get_aabb(); var a := 0; var b := 0
		for q in v: if absf(q.x) < 1.8: a += int(q.z < ab.position.z + .1); b += int(q.z > ab.end.z - .1)
		_fe.wall_neg = a < b
		for n in ["railing_middle", "platform_middle", "stairs", "ladder_bottom"]: var m: MeshInstance3D = s.get_node("modular_fire_escape_" + n); _fe[n] = m.mesh.get_aabb()
		s.free()
	var rot := Basis.IDENTITY if _fe.wall_neg else Basis(Vector3.UP, PI); var y1 := Building.GH + .12; var path := PackedVector3Array([t * Vector3(x + 1.7, 0, 1.85)]); if floors > 1: path.append_array([t * Vector3(x + 1.7, y1 + .05, 1.72), t * Vector3(x + 1.7, y1, .8)])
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
			if n == "stairs": path.append_array([tt * Vector3(-1.62, -2.40, -.15), tt * Vector3(.62, .62, -.15)])
	escapes.append({"xf": t, "x": x, "floors": floors, "path": path, "at": x + (1.7 if floors < 2 else -1.5), "from": 0. if floors < 2 else Building.GH + Building.FH * (floors - 2) + .12})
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
func _blade(p: Vector3, txt: String, c: Color, side := 1.) -> void:
	var h := txt.length() * .85 + .4; late.box(Mat.surf("metal", 1., Color(.2, .2, .22), {"desat": 1.}), p + Vector3(-.12, -h * .5, .25 if side > 0 else -1.35), Vector3(.24, h, 1.1)); late.box(Mat.surf("rust", 1., Color(.2, .2, .2)), p + Vector3(-.03, h * .5 - .5, -.1 if side > 0 else -.4), Vector3(.06, .08, .5))
	for sx: float in [-1., 1.]:
		for i in txt.length(): add_neon_char(Transform3D(Basis(Vector3.UP, PI / 2 * sx), p + Vector3(sx * .14, h * .5 - .6 - i * .85, .8 * side)), txt[i], c)
	var l := add_light(p + Vector3(0, 0, 1.9 * side), c, 5., 13., "neon"); l.light_volumetric_fog_energy = 1.8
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
# ---- lamps, signals, furniture ------------------------------------------------------------------------------
func _lamp(p: Vector3, dir: Vector3, working := 1) -> void:
	var k := late; var m := Mat.surf("greenMetal", 1.2, Color(.38, .42, .40), {"desat": .8, "metal": .5}); k.xf = Transform3D(Basis(dir, Vector3.UP, dir.cross(Vector3.UP)), p)
	k.lathe(m, Vector3.ZERO, PackedVector2Array([Vector2(.22, 0), Vector2(.22, .12), Vector2(.17, .16), Vector2(.16, .75), Vector2(.12, .82), Vector2(.105, .9), Vector2(.065, 7.6)]), 14)
	var arm := PackedVector3Array(); for i in 9: var t := i / 8.; arm.append(Vector3(t * 2.5, 7.4 + sin(t * PI * .5) * 1.1, 0))
	k.tube(m, arm, .05, 8, Color.WHITE, .035); k.tube(m, PackedVector3Array([Vector3(.03, 6.6, 0), Vector3(1.2, 8.08, 0)]), .02, 6); k.rbox(m, Vector3(2.38, 8.44, -.16), Vector3(.80, .15, .32), .065); k.rbox(m, Vector3(2.30, 8.47, -.06), Vector3(.20, .09, .12), .03); k.rbox(Mat.emissive(Color(1, .58, .22), 8. if working else .1), Vector3(2.58, 8.40, -.12), Vector3(.52, .07, .24), .03); k.xf = Transform3D.IDENTITY
	add_box(p + Vector3(0, 2, 0), Vector3(.25, 4, .25))
	if working == 0: return
	var l := SpotLight3D.new(); l.position = p + dir * 2.83 + Vector3(0, 8.35, 0); l.rotation.x = -PI / 2; l.spot_range = 19; l.spot_angle = 66; l.spot_angle_attenuation = .75; l.spot_attenuation = 1.15; l.light_color = Color(1, .62, .27); l.light_energy = 21.; l.shadow_enabled = true; l.shadow_bias = .06; l.shadow_normal_bias = 1.4; l.shadow_blur = 1.3; l.light_size = .12; l.light_specular = .3; l.light_volumetric_fog_energy = .38; l.distance_fade_enabled = true; l.distance_fade_begin = 95; l.distance_fade_shadow = 42; l.distance_fade_length = 18; static_root.add_child(l); street_lamps.append(l)
	lights.append({"l": l, "e": 21., "fx": "flicker" if working == 2 else "", "s": rng.randf() * 100., "m": null, "me": 0.})
## The side of the pavement away from the traffic is where people stand to use these.
func _mailbox(p: Vector3) -> void: Props.mailbox(self, Props.at(p, 0. if p.z < 0. else PI) if absf(p.x) < 58. else Props.at(p, PI * .5 if p.x < 0. else -PI * .5))
func _newsbox(p: Vector3, rot: float, c: Color) -> void: Props.newsbox(self, Props.at(p, rot + PI), c)
func _meter(p: Vector3) -> void: Props.meter(self, Props.at(p, 0. if p.z < 0. else PI))
## The inside of a closed block: paved yards split by board fences, with sheds, a few trees and planted beds. Seen from roofs, gaps and the map.
func back_yards(r: Rect2) -> void:
	var a := r.position; var b := r.end; var pave := [Mat.surf("concreteDirty", 3., Color(.36, .36, .36)), Mat.surf("roof", 2.6, Color(.28, .32, .20), {"desat": .2}), Mat.surf("brickRed", 2., Color(.42, .38, .36))]; var ply := Mat.surf("wood", 1.5, Color(.36, .31, .26)); var tar := Mat.surf("roof", 2.4, Color(.30, .30, .31))
	var n := maxi(2, roundi(r.size.x / 12.)); var mid := (a.y + b.y) * .5; var y := .10; var g := RandomNumberGenerator.new(); g.seed = int(a.x * 7. + a.y * 13.) + bseed
	for i in n: for j in 2:
		var x0 := lerpf(a.x, b.x, float(i) / n); var x1 := lerpf(a.x, b.x, float(i + 1) / n); var z0 := a.y if j == 0 else mid; var z1 := mid if j == 0 else b.y
		late.quad(pave[g.randi() % 3], Vector3(x0, y, z1), Vector3(x1, y, z1), Vector3(x1, y, z0), Vector3(x0, y, z0)); if i > 0: late.box(ply, Vector3(x0 - .04, y, z0), Vector3(.08, 1.8, z1 - z0), Color.WHITE, 1)
		var what := g.randf(); var c := Vector3((x0 + x1) * .5 + g.randf_range(-1.5, 1.5), y, (z0 + z1) * .5 + g.randf_range(-1.5, 1.5))
		if what < .35: late.rbox(tar, c + Vector3(-2., 0, -1.6), Vector3(4., 2.5, 3.2), .05) # shed or garage
		elif what < .8: late.lathe(Mat.surf("wood", .8, Color(.20, .17, .14)), c, PackedVector2Array([Vector2(.2, 0), Vector2(.12, 4.), Vector2(.03, 7.)]), 7); for q in 5: var an := q * 1.26 + what * 9.; late.tube(Mat.surf("wood", .8, Color(.20, .17, .14)), PackedVector3Array([c + Vector3(0, 2.6 + q * .7, 0), c + Vector3(cos(an) * 1.6, 4.4 + q * .7, sin(an) * 1.6)]), .05, 4)
	late.box(ply, Vector3(a.x, y, mid - .04), Vector3(r.size.x, 1.8, .08), Color.WHITE, 2)

func _dumpster(p: Vector3, s: float) -> void:
	var m := Mat.surf("greenMetal", 1.8, Color(.65, .70, .62), {"grime": 1.}); late.xf = Transform3D(Basis(Vector3.UP, PI / 2 * s), p); for w: Array in [[Vector3(-1.05, .18, -.62), Vector3(2.1, .42, 1.2)], [Vector3(-1.05, .6, -.62), Vector3(2.1, .63, .05)], [Vector3(-1.05, .6, .53), Vector3(2.1, .63, .05)], [Vector3(-1.05, .6, -.57), Vector3(.05, .63, 1.1)], [Vector3(1., .6, -.57), Vector3(.05, .63, 1.1)], [Vector3(-1.12, 1.18, -.68), Vector3(2.24, .10, .11)], [Vector3(-1.12, 1.18, .53), Vector3(2.24, .10, .11)], [Vector3(-1.12, 1.18, -.57), Vector3(.12, .10, 1.1)], [Vector3(1., 1.18, -.57), Vector3(.12, .10, 1.1)]]: late.box(m, w[0], w[1]) # open tub
	for i in 5: late.box(m, Vector3(-.98 + i * .47, .2, .58), Vector3(.07, .98, .05))
	var lids := Dumpster.new(); lids.transform = Transform3D(Basis(Vector3.UP, PI / 2 * s), p) * Transform3D(Basis(Vector3.UP, -PI / 2), Vector3(0, 0, -.02)); add_child(lids); bins.append(lids.transform)
	late.xf = Transform3D.IDENTITY; add_box(p + Vector3(0, .65, 0), Vector3(1.3, 1.3, 2.2)); for i in 5: add_model("trashbag", Transform3D(Basis(Vector3.UP, i * 1.7).scaled(Vector3.ONE * 1.3), p + Vector3(rng.randf_range(-.2, .2), .62, rng.randf_range(-.6, .6))))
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
# ---- windows, instancing ----------------------------------------------------------------------------------------
func _window_meshes() -> void:
	var k := Kit.new(); var m := Mat.surf("greenMetal", 1., Color(.42, .42, .40), {"desat": .9, "grime": .4}); var w := .55; var h := .875
	for b in [[-w, -h, .07, 2 * h], [w - .07, -h, .07, 2 * h]]: k.box(m, Vector3(b[0], b[1], -.05), Vector3(b[2], b[3], .09), Color.WHITE, 16)
	for y: float in [-h, h - .07, -.035]: k.box(m, Vector3(-w + .07, y, -.05), Vector3(2 * w - .14, .07, .085 if y != -.035 else .07), Color.WHITE, 16)
	k.box(m, Vector3(-.015, .035, -.03), Vector3(.03, h - .1, .03), Color.WHITE, 16); var g := Kit.new(); g.quad(Mat.window_mat(), Vector3(-w, -h, -.02), Vector3(w, -h, -.02), Vector3(w, h, -.02), Vector3(-w, h, -.02)); win_meshes = [k.mesh(), g.mesh()]
func _mm(mesh: Mesh, xs: Array, custom := false, shadow := true, vis := 0.) -> MultiMeshInstance3D:
	Swing.beat()
	var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.use_custom_data = custom; mm.mesh = mesh; mm.instance_count = xs.size()
	for i in xs.size():
		if custom: mm.set_instance_transform(i, xs[i][0]); mm.set_instance_custom_data(i, xs[i][1])
		else: mm.set_instance_transform(i, xs[i])
	var mi := MultiMeshInstance3D.new(); mi.multimesh = mm; mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; static_root.add_child(mi); if vis > 0: mi.visibility_range_end = vis
	return mi
func _flush() -> void:
	if merge: Roofs.finish(self, merge)
	elif not roofs.is_empty(): var k := Kit.new(); Roofs.finish(self, k); k.commit(static_root, "roofs")
	for d in [windows, panes]: for c in d: _mm(win_meshes[1], d[c], true, false); _mm(win_meshes[0], d[c].map(func(e): return e[0]), false, false)
	_occluder(); if merge: merge.commit(static_root, "buildings")
	late.commit(static_root, "details"); var seen := {}
	for key: String in models:
		var id := key.get_slice("|", 0); var part := key.get_slice("|", 1); var s: Node = load("res://assets/models/%s/%s.gltf" % [id, id]).instantiate(); var cells := {}
		for t: Transform3D in models[key]:
			var c := _cell(t.origin) if models[key].size() > 24 else Vector2i.ZERO
			if not cells.has(c): cells[c] = []
			cells[c].append(t)
		for mi: MeshInstance3D in s.find_children("*", "MeshInstance3D", true, false):
			var n := String(mi.name)
			if part == "new" and n.ends_with("_aged"): continue
			if part not in ["", "new"] and n != part: continue
			var x := mi.transform; var p := mi.get_parent() as Node3D
			while p and p != s: x = p.transform * x; p = p.get_parent() as Node3D
			var keep_o := part in ["", "new"]
			if part.begins_with("modular_fire_escape"): x = Transform3D.IDENTITY
			for i in mi.mesh.get_surface_count(): _wet_material(mi.mesh.surface_get_material(i))
			for c in cells:
				var m := _mm(mi.mesh, cells[c].map(func(t): return t * x), false, true, 70. if keep_o and id != "covered_car" else 95.)
				for i in cells[c].size(): Junk.note(self, id, cells[c][i], n, m.get_index(), i, mi.mesh, x, seen)
		s.free()
func _wet_material(m: Material) -> void:
	if m is BaseMaterial3D and not m.has_meta("wet"): m.set_meta("wet", true); m.albedo_color = m.albedo_color * Color(.62, .62, .64); m.roughness = m.roughness * .55; m.metallic_specular = .6; m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
