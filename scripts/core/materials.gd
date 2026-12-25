extends Node
## Builds and caches every material. Surfaces come from scanned CC0 texture sets in assets/tex.
var cache := {}
var tex_cache := {}
var car_data := {}

func tex(n: String) -> Texture2D:
	Swing.beat()
	if not tex_cache.has(n):
		var p := "res://assets/tex/%s.webp" % n
		tex_cache[n] = load(p) if ResourceLoader.exists(p) else null
	return tex_cache[n]

## World-mapped scanned surface.
func surf(set_name: String, scale := 2.0, tint := Color.WHITE, opts := {}) -> ShaderMaterial:
	Swing.beat()
	var key := "s|%s|%s|%s|%s" % [set_name, scale, tint, opts]
	if cache.has(key): return cache[key]
	var m := ShaderMaterial.new(); m.shader = load("res://shaders/surface.gdshader")
	m.set_shader_parameter("t_c", tex(set_name + "_c")); m.set_shader_parameter("t_n", tex(set_name + "_n")); m.set_shader_parameter("t_r", tex(set_name + "_r")); m.set_shader_parameter("t_grime", tex("smudge_c"))
	m.set_shader_parameter("scale", scale); m.set_shader_parameter("tint", tint)
	for k in opts: m.set_shader_parameter(k, opts[k])
	cache[key] = m; return m

func ground(paint := false, col := Color(.75, .73, .66)) -> ShaderMaterial:
	var key := "g|%s|%s" % [paint, col]
	if cache.has(key): return cache[key]
	var m := ShaderMaterial.new(); m.shader = load("res://shaders/ground.gdshader")
	for p in [["t_c", "asphalt_c"], ["t_n", "asphalt_n"], ["t_r", "asphalt_r"], ["t2_c", "asphaltWorn_c"], ["t2_n", "asphaltWorn_n"], ["t_grime", "smudge_c"]]: m.set_shader_parameter(p[0], tex(p[1]))
	m.set_shader_parameter("paint", paint); m.set_shader_parameter("paint_color", col)
	if paint: m.render_priority = 1
	cache[key] = m; return m

func emissive(col: Color, energy := 4.0) -> StandardMaterial3D:
	var key := "e|%s|%s" % [col, energy]
	if cache.has(key): return cache[key]
	var m := StandardMaterial3D.new(); m.albedo_color = col * .2; m.emission_enabled = true; m.emission = col; m.emission_energy_multiplier = energy; m.roughness = .4
	cache[key] = m; return m

func window_mat() -> ShaderMaterial:
	if cache.has("win"): return cache["win"]
	var m := ShaderMaterial.new(); m.shader = load("res://shaders/window.gdshader"); m.set_shader_parameter("t_wall", tex("interior_c")); cache["win"] = m; return m

func glass(alpha := .25, rough := .04) -> StandardMaterial3D:
	var key := "gl|%s|%s" % [alpha, rough]
	if cache.has(key): return cache[key]
	var m := StandardMaterial3D.new(); m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; m.albedo_color = Color(.02, .025, .03, alpha); m.roughness = rough; m.metallic_specular = .7; m.normal_enabled = true; m.normal_texture = tex("tiles_n"); m.normal_scale = .02
	cache[key] = m; return m

func std(set_name: String, uv := 1.0, tint := Color.WHITE, metal := 0.0, rough := 1.0) -> StandardMaterial3D:
	var key := "std|%s|%s|%s|%s|%s" % [set_name, uv, tint, metal, rough]
	if cache.has(key): return cache[key]
	var m := StandardMaterial3D.new(); m.albedo_color = tint; m.albedo_texture = tex(set_name + "_c"); m.normal_enabled = true; m.normal_texture = tex(set_name + "_n"); m.roughness_texture = tex(set_name + "_r"); m.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_GREEN
	m.roughness = rough; m.metallic = metal; m.uv1_scale = Vector3(uv, uv, uv); m.uv1_triplanar = true; cache[key] = m; return m

## Materials for the generated vehicles, by GLB material name.
func car(part: String, kind: String) -> Material:
	var key := "car|" + part + ("|" + kind if part in ["paint", "plate"] else "")
	if cache.has(key): return cache[key]
	var m: Material
	match part:
		"paint":
			if car_data.is_empty(): car_data = JSON.parse_string(FileAccess.get_file_as_string("res://assets/cars/cars.json")); car_data.merge(JSON.parse_string(FileAccess.get_file_as_string("res://assets/cars/bikes.json")))
			var d: Dictionary = car_data[kind]; var s := ShaderMaterial.new(); s.shader = load("res://shaders/carpaint.gdshader"); s.set_shader_parameter("t_scr", tex("scratches_c"))
			var dr: Array = d.doors; s.set_shader_parameter("doors", Vector4(dr[0], dr[1], dr[2] if dr.size() > 2 else 99.0, dr[3] if dr.size() > 3 else 99.0)); s.set_shader_parameter("hood_z", d.hood[0]); s.set_shader_parameter("deck_z", 50.0)
			s.set_shader_parameter("belt", d.belt); s.set_shader_parameter("rock", d.rock); s.set_shader_parameter("half_w", d.half_width); s.set_shader_parameter("axles", Vector2(d.axles[0], d.axles[1])); s.set_shader_parameter("arch_r", d.wheel_radius + .075); m = s
		"glass", "glass_f":
			var s := ShaderMaterial.new(); s.shader = load("res://shaders/carglass.gdshader"); s.set_shader_parameter("screen", part == "glass_f"); m = s
		"chrome": m = _part("", 2., Color(.62, .63, .64), 1., .14, .35)
		"mirror": m = _part("", 1., Color(.8, .82, .85), 1., .02)
		"trim": m = _part("leather", 3., Color(.045, .05, .055), 0., .85)
		"vinyl": m = _part("leather", 5., Color(.075, .062, .052), 0., .8)
		"canvas": m = _part("denim", 6., Color(.085, .078, .066), 0., 1.)
		"whitewall": m = _pbr(Color(.62, .61, .57), 0., .8)
		"cargo": m = _part("", 1.1, Color(.50, .50, .48), .05, .5, .3) # white panels, a little grimy
		"stripe": m = _part("", 3., Color(.42, .06, .015), 0., .45, .4)
		"tarp": m = _part("denim", 3., Color(.05, .085, .07), 0., .8)
		"dash": m = std("leather", 5.0, Color(.075, .09, .105), 0., .9)
		"wheelrim": m = std("leather", 9.0, Color(.05, .055, .06), 0., .75)
		"seat": m = std("leather", 2.2, Color(.17, .17, .19), 0., .95)
		"door": m = _part("leather", 2.6, Color(.13, .14, .16), 0., .95)
		"carpet": m = std("denim", 3.0, Color(.10, .10, .11), 0., 1.)
		"liner": m = _part("denim", 4., Color(.24, .24, .23), 0., 1.)
		"wood": m = _part("wood", 2., Color(.55, .30, .16), 0., .6)
		"under": m = ShaderMaterial.new(); m.shader = load("res://shaders/carunder.gdshader"); m.set_shader_parameter("t_c", tex("rust_c"))
		"steel": m = _part("", 1.3, Color(.032, .033, .036), .25, .48, .55) # black chassis paint
		"rig": m = _part("", 1.6, Color(.050, .052, .056), .35, .46, .6) # powder-coated plate, a little chalky
		"rig_edge": m = _part("scratches", 2.5, Color(.36, .35, .34), .9, .46, .5) # where the coat has worn through
		"rubber": m = _part("leather", 4., Color(.020, .020, .021), 0., .92)
		"grate": m = ShaderMaterial.new(); m.shader = load("res://shaders/tread.gdshader")
		"tire": m = std("asphaltWorn", 4.0, Color(.055, .055, .058), 0., .8)
		"rim": m = _part("", 2., Color(.46, .47, .48), .95, .30, .5)
		"reflector": m = _part("", 1., Color(.75, .76, .78), 1., .22)
		"lamp_head": m = _lens(Color(.85, .9, .95), .22)
		"lamp_tail": m = _lens(Color(.42, .012, .01), .86)
		"lamp_turn": m = _lens(Color(.8, .28, .02), .8)
		"lamp_rev": m = _lens(Color(.6, .6, .6), .7)
		"beacon": m = _lens(Color(.95, .42, .02), .75)
		"gauges":
			var s := ShaderMaterial.new(); s.shader = load("res://shaders/gauges.gdshader"); m = s
		"radio":
			var s := ShaderMaterial.new(); s.shader = load("res://shaders/radio.gdshader"); m = s
		"plate":
			var s := ShaderMaterial.new(); s.shader = load("res://shaders/plate.gdshader"); m = s
		_: m = _pbr(Color(.2, .2, .2), 0., .6)
	cache[key] = m; return m

func _part(set_name: String, uv: float, c: Color, metal: float, rough: float, mottle := 0.) -> ShaderMaterial:
	var m := ShaderMaterial.new(); m.shader = load("res://shaders/carpart.gdshader")
	for p in [["tint", c], ["uv", uv], ["metal", metal], ["rough", rough], ["mottle", mottle], ["bump", 0. if set_name == "" else 1.]]: m.set_shader_parameter(p[0], p[1])
	if set_name != "":
		for t: String in ["c", "n", "r"]: m.set_shader_parameter("t_" + t, tex(set_name + "_" + t))
	return m

func _pbr(c: Color, metal: float, rough: float, detail := "") -> StandardMaterial3D:
	var m := StandardMaterial3D.new(); m.albedo_color = c; m.metallic = metal; m.roughness = rough; m.metallic_specular = .6
	if detail != "": m.uv1_triplanar = true; m.uv1_scale = Vector3.ONE * 2.; m.detail_enabled = true; m.detail_albedo = tex("smudge_c"); m.detail_blend_mode = BaseMaterial3D.BLEND_MODE_MUL; m.detail_mask = tex(detail)
	return m

func _lens(c: Color, a: float) -> ShaderMaterial:
	var m := ShaderMaterial.new(); m.shader = load("res://shaders/carlens.gdshader"); m.set_shader_parameter("tint", Color(c, a)); m.set_shader_parameter("t_n", tex("shutter_n")); return m
