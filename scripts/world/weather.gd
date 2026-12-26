class_name Weather extends Node3D
## Rain layers, splashes, drips, steam, lightning, sky and fog.
var env: Environment; var flash_light: DirectionalLight3D; var flash := 0.; var next_bolt := 9.; var layers: Array[MultiMeshInstance3D] = []; var bolt_t := 9.; var enabled_lightning := true; var rain_level := 1.
static var puff: Texture2D
const AMBIENT := .52
## Rain falling, how wet the ground is, fog, and whether there is lightning. Every kind stays dark; only the air changes.
const KINDS := {
	"rain": {"rain": 1., "wet": 1., "fog": 1., "bolts": 1., "name": "Rain"},
	"storm": {"rain": 1.25, "wet": 1., "fog": 1.35, "bolts": 3., "name": "Thunderstorm"},
	"drizzle": {"rain": .30, "wet": .85, "fog": 1.2, "bolts": 0., "name": "Drizzle"},
	"after": {"rain": 0., "wet": .72, "fog": 1.1, "bolts": 0., "name": "After the rain"},
	"fog": {"rain": 0., "wet": .45, "fog": 1.95, "bolts": 0., "name": "Fog"},
	"overcast": {"rain": 0., "wet": .10, "fog": .72, "bolts": 0., "name": "Overcast"},
}
static var rain := 1.; static var wet := 1.
var kind := "rain"; var fog := 1.; var bolts := 1.; var change := 0.; var roam := false; var dripping := true
const SKY_FILL := .085 # cold glow of the city clouds; gives wet surfaces and roofs their shape

func setup(city: City) -> void:
	var we := WorldEnvironment.new(); env = Environment.new(); we.environment = env; add_child(we); Settings.env = env
	var sm := ShaderMaterial.new(); sm.shader = load("res://shaders/sky.gdshader"); var sky := Sky.new(); sky.sky_material = sm; sky.radiance_size = Sky.RADIANCE_SIZE_64; sky.process_mode = Sky.PROCESS_MODE_INCREMENTAL
	env.background_mode = Environment.BG_SKY; env.sky = sky; env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; env.ambient_light_color = Color(.42, .54, .74); env.ambient_light_energy = AMBIENT; env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_AGX; env.tonemap_exposure = 1.95; env.tonemap_white = 8.
	env.glow_enabled = true; env.glow_intensity = .26 * Settings.glare; env.glow_strength = 1.; env.glow_bloom = 0.; env.glow_hdr_threshold = 1.3; env.glow_hdr_scale = 1.6; env.glow_blend_mode = Environment.GLOW_BLEND_MODE_ADDITIVE; for i in 7: env.set_glow_level(i, [0., .6, .9, .8, .4, .2, .08][i])
	env.fog_enabled = true; env.fog_mode = Environment.FOG_MODE_EXPONENTIAL; env.fog_light_color = Color(.046, .050, .060); env.fog_light_energy = 1.; env.fog_density = .0085; env.fog_sky_affect = 0.; env.fog_height = 4.; env.fog_height_density = .012; env.fog_aerial_perspective = 0.
	env.volumetric_fog_enabled = true; env.volumetric_fog_density = .020; env.volumetric_fog_albedo = Color(.78, .84, .92); env.volumetric_fog_emission = Color(.016, .023, .034); env.volumetric_fog_anisotropy = .35; env.volumetric_fog_length = 80.; env.volumetric_fog_detail_spread = 1.8; env.volumetric_fog_ambient_inject = .3; env.volumetric_fog_temporal_reprojection_enabled = true; env.volumetric_fog_temporal_reprojection_amount = .92
	env.ssao_radius = 1.4; env.ssao_intensity = 2.6; env.ssao_power = 1.6; env.ssao_light_affect = .25; env.ssao_ao_channel_affect = .5; env.ssil_radius = 6.; env.ssil_intensity = 1.6; env.ssil_sharpness = .95
	flash_light = DirectionalLight3D.new(); flash_light.rotation_degrees = Vector3(-52, 38, 0); flash_light.light_color = Color(.68, .79, 1.); flash_light.light_energy = 0.; flash_light.shadow_enabled = false; flash_light.visible = false; flash_light.sky_mode = DirectionalLight3D.SKY_MODE_LIGHT_ONLY; add_child(flash_light)
	_layer("rain", 9000, Vector3(16, 12, 16), .0021, .40, .30); _layer("rain", 9000, Vector3(48, 22, 48), .006, .95, .20); _layer("rain_lit", 5200, Vector3(22, 13, 22), 0, 0, 0); _splashes(2600)
	Settings.changed.connect(_quality); _quality()

func _quality() -> void:
	for i in layers.size(): layers[i].multimesh.visible_instance_count = int(layers[i].multimesh.instance_count * [.4, .7, 1.][Settings.quality])

func _layer(sh: String, n: int, box: Vector3, w: float, ln: float, br: float) -> void:
	var m := ShaderMaterial.new(); m.shader = load("res://shaders/%s.gdshader" % sh); m.set_shader_parameter("box", box)
	if sh == "rain": m.set_shader_parameter("width", w); m.set_shader_parameter("len", ln); m.set_shader_parameter("bright", br)
	_mm(m, n)

func _mm(m: Material, n: int) -> void:
	var q := QuadMesh.new(); q.size = Vector2.ONE; q.material = m; var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.use_custom_data = true; mm.mesh = q; mm.instance_count = n; var r := RandomNumberGenerator.new(); r.seed = 5
	for i in n: mm.set_instance_transform(i, Transform3D.IDENTITY); mm.set_instance_custom_data(i, Color(r.randf(), r.randf(), r.randf(), r.randf()))
	var mi := MultiMeshInstance3D.new(); mi.multimesh = mm; mi.custom_aabb = AABB(Vector3(-500, -500, -500), Vector3(1000, 1000, 1000)); mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; mi.layers = 2; mi.ignore_occlusion_culling = true; add_child(mi); layers.append(mi)

func _splashes(n: int) -> void: var m := ShaderMaterial.new(); m.shader = load("res://shaders/splash.gdshader"); _mm(m, n)

static func make_drip(d: Array) -> GPUParticles3D:
	var p := GPUParticles3D.new(); p.amount = 26; p.lifetime = .7; p.position = d[0]; p.basis = d[1]; var pm := ParticleProcessMaterial.new(); pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX; pm.emission_box_extents = Vector3(d[2] * .5, .01, .02); pm.gravity = Vector3(0, -9.8, 0); pm.direction = Vector3.DOWN; pm.initial_velocity_min = 0.; pm.initial_velocity_max = .4; pm.spread = 2; p.process_material = pm
	var q := QuadMesh.new(); q.size = Vector2(.009, .11); var m := StandardMaterial3D.new(); m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; m.albedo_color = Color(.85, .9, 1, .5); m.billboard_mode = BaseMaterial3D.BILLBOARD_FIXED_Y; m.roughness = .1; q.material = m; p.draw_pass_1 = q; p.add_to_group("drips", true); p.visibility_range_end = 30; p.layers = 2; p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; p.visibility_aabb = AABB(Vector3(-4, -5, -2), Vector3(8, 6, 4)); return p

static func puff_tex() -> Texture2D:
	if puff: return puff
	var im := Image.create(128, 128, false, Image.FORMAT_RGBA8); var n := FastNoiseLite.new(); n.frequency = .022; n.fractal_octaves = 4
	for y in 128: for x in 128: var d := Vector2(x - 64, y - 64).length() / 64.; im.set_pixel(x, y, Color(1, 1, 1, clampf((1. - d) * 1.5, 0, 1) * clampf(.45 + n.get_noise_2d(x, y) * 1.1, 0, 1) * smoothstep(1., .5, d)))
	im.generate_mipmaps(); puff = ImageTexture.create_from_image(im); return puff

static func smoke(amount: int, life: float, size: float, col: Color, vel: float, spread := 14., g := Vector3(.35, .25, .1)) -> GPUParticles3D:
	var p := GPUParticles3D.new(); p.amount = amount; p.lifetime = life; var pm := ParticleProcessMaterial.new(); pm.direction = Vector3.UP; pm.spread = spread; pm.initial_velocity_min = vel * .6; pm.initial_velocity_max = vel; pm.gravity = g; pm.damping_min = .2; pm.damping_max = .5; pm.angle_min = -180; pm.angle_max = 180; pm.angular_velocity_min = -18; pm.angular_velocity_max = 18; pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE; pm.emission_sphere_radius = .22
	var c := Curve.new(); c.add_point(Vector2(0, .25)); c.add_point(Vector2(1, 1)); var ct := CurveTexture.new(); ct.curve = c; pm.scale_curve = ct; var gr := Gradient.new(); gr.colors = [Color(1, 1, 1, 0), Color(1, 1, 1, 1), Color(1, 1, 1, 0)]; gr.offsets = [0., .18, 1.]; var gt := GradientTexture1D.new(); gt.gradient = gr; pm.color_ramp = gt; p.process_material = pm
	var q := QuadMesh.new(); q.size = Vector2.ONE * size; var m := StandardMaterial3D.new(); m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; m.shading_mode = BaseMaterial3D.SHADING_MODE_PER_VERTEX; m.albedo_texture = puff_tex(); m.albedo_color = col; m.vertex_color_use_as_albedo = true; m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES; m.billboard_keep_scale = true; m.proximity_fade_enabled = true; m.proximity_fade_distance = .5; m.distance_fade_mode = BaseMaterial3D.DISTANCE_FADE_PIXEL_ALPHA; m.distance_fade_min_distance = .3; m.distance_fade_max_distance = 1.8; m.backlight_enabled = true; m.backlight = Color(.8, .8, .8); m.specular_mode = BaseMaterial3D.SPECULAR_DISABLED; q.material = m; p.draw_pass_1 = q; p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; p.layers = 2; return p

static func make_steam(p: Vector3, s: float) -> GPUParticles3D: var g := smoke(26, 4.2, 2.1 * s, Color(.72, .76, .82, .20), 1.25); g.position = p; g.preprocess = 4.; g.visibility_range_end = 75; g.visibility_aabb = AABB(Vector3(-4, -1, -4), Vector3(9, 9, 8)); return g

## Keeps rain out of the cabin and from under roofs the player is standing beneath.
func set_shelter(in_car: bool, under_roof: bool) -> void:
	var clip := 2.0 if in_car else (3.4 if under_roof else 0.25)
	for i in 3:
		(layers[i].multimesh.mesh.surface_get_material(0) as ShaderMaterial).set_shader_parameter("near_clip", clip)

func bolt(strength := 1.) -> void:
	flash = strength; bolt_t = randf_range(16., 38.); Sfx.thunder(randf_range(.5, 2.6), strength)

func _process(dt: float) -> void:
	if enabled_lightning: bolt_t -= dt * bolts
	if bolt_t <= 0: bolt(randf_range(.5, 1.))
	flash = maxf(0., flash - dt * 1.15); var f := flash * (.45 + .55 * absf(sin(flash * 31.))) if flash > .02 else 0.
	var eye := get_viewport().get_camera_3d(); var up := 1. - Under.dark(eye.global_position) if eye else 1.; f *= up # none of it reaches the subway
	RenderingServer.global_shader_parameter_set("g_flash", f); flash_light.visible = up > .01; flash_light.light_energy = SKY_FILL * up + f * 1.9; env.ambient_light_energy = AMBIENT * lerpf(.34, 1., up) + f * .35; env.volumetric_fog_emission_energy = lerpf(.15, 1., up) + f * 5.; env.fog_light_energy = lerpf(.25, 1., up) + f * 3.
	_drift(dt)

## Sets the weather. At once when a night starts, otherwise it comes on over half a minute and the streets dry slowly.
func set_kind(k: String, at_once := false) -> void:
	kind = k; bolts = KINDS[k].bolts
	if at_once: rain = KINDS[k].rain; wet = KINDS[k].wet; fog = KINDS[k].fog; rain_level = 1.; bolt_t = randf_range(5., 16.); _drift(0.)

func _drift(dt: float) -> void:
	var k: Dictionary = KINDS[kind]; rain = move_toward(rain, k.rain, dt / 28.); fog = move_toward(fog, k.fog, dt / 30.); wet = move_toward(wet, k.wet, dt / (20. if k.wet > wet else 110.))
	if roam and Game.playing(): # out for a drive: something new every few minutes
		change -= dt
		if change <= 0. and not Net.guest(): change = randf_range(170., 330.); set_kind(["rain", "drizzle", "after", "fog", "overcast", "storm", "overcast", "drizzle"].filter(func(n: String) -> bool: return n != kind).pick_random())
	RenderingServer.global_shader_parameter_set("g_rain", minf(1., rain) * rain_level); RenderingServer.global_shader_parameter_set("g_wet", wet)
	var cam := get_viewport().get_camera_3d(); var hall := cam != null and (Halls.under(cam.global_position) or Garage.inside(cam.global_position) or Warehouse.inside(cam.global_position) or Tunnel.inside(cam.global_position) or Rooms.inside(cam.global_position) != "" or Under.dark(cam.global_position) > .75)
	for l in layers: l.visible = rain > .01 and not hall # a roof as big as the garage's keeps all of it out
	env.fog_density = .0085 * lerpf(1., fog, .8); env.volumetric_fog_density = .020 * fog
	if dripping != (rain > .1):
		dripping = rain > .1
		for n in get_tree().get_nodes_in_group("drips"): n.emitting = dripping
