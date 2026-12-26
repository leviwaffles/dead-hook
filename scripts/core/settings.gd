extends Node
## User settings and graphics presets. Saved to user://settings.cfg.
signal changed
enum { LOW, MEDIUM, HIGH }
const NAMES := ["Low", "Medium", "High"]
var quality := MEDIUM
var fullscreen := true
var vsync := true
var volume := 0.8
var music := 0.7
var sensitivity := 1.0
var pad_sensitivity := 1.0
var invert_y := false
var fov := 74.0
var motion_blur := true
var grain := true
var subtitles := true
var hints := true
var updates := true
var lan_name := ""; var lan_color := 0; var lan_look := 0; var lan_address := ""; var lan_hurt := false; var lan_ask := 5000 # how the others see this player, and the last address typed
var map_list := true           # the list beside the map: open, or folded to its title
var shake := 1.0
var glare := 1.0
const KEYS := ["quality", "fullscreen", "vsync", "volume", "music", "sensitivity", "pad_sensitivity", "invert_y", "fov", "motion_blur", "grain", "subtitles", "hints", "updates", "map_list", "lan_name", "lan_color", "lan_look", "lan_address", "lan_hurt", "lan_ask", "shake", "glare"]
var env: Environment
var user_args := {}

func _enter_tree() -> void:
	for a in OS.get_cmdline_user_args():
		var kv := a.trim_prefix("--").split("=", true, 1); user_args[kv[0]] = kv[1] if kv.size() > 1 else "1"
	var c := ConfigFile.new()
	if not user_args.has("test") and c.load("user://settings.cfg") == OK:
		for k in KEYS: set(k, c.get_value("s", k, get(k)))
	if user_args.has("quality"): quality = int(user_args["quality"])

func save() -> void:
	if user_args.has("test"): return
	var c := ConfigFile.new()
	for k in KEYS: c.set_value("s", k, get(k))
	c.save("user://settings.cfg")

func apply() -> void:
	var vp := get_viewport(); var q := quality; var testing := user_args.has("test")
	if not testing:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if fullscreen else DisplayServer.WINDOW_MODE_WINDOWED)
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED if vsync else DisplayServer.VSYNC_DISABLED)
	# FSR 2 doubles as the temporal anti-aliasing on every preset.
	vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR2
	vp.scaling_3d_scale = [0.5, 0.59, 0.77][q]; vp.fsr_sharpness = 0.35
	vp.positional_shadow_atlas_size = [2048, 4096, 4096][q]
	vp.mesh_lod_threshold = [3.0, 1.6, 1.0][q]
	RenderingServer.positional_soft_shadow_filter_set_quality([RenderingServer.SHADOW_QUALITY_SOFT_VERY_LOW, RenderingServer.SHADOW_QUALITY_SOFT_LOW, RenderingServer.SHADOW_QUALITY_SOFT_MEDIUM][q])
	RenderingServer.environment_set_ssao_quality([RenderingServer.ENV_SSAO_QUALITY_VERY_LOW, RenderingServer.ENV_SSAO_QUALITY_LOW, RenderingServer.ENV_SSAO_QUALITY_MEDIUM][q], true, 0.5, 2, 45.0, 90.0)
	RenderingServer.environment_set_ssil_quality([RenderingServer.ENV_SSIL_QUALITY_VERY_LOW, RenderingServer.ENV_SSIL_QUALITY_VERY_LOW, RenderingServer.ENV_SSIL_QUALITY_MEDIUM][q], true, 0.5, 2, 45.0, 90.0)
	RenderingServer.environment_glow_set_use_bicubic_upscale(q > 0)
	RenderingServer.environment_set_volumetric_fog_volume_size([48, 72, 112][q], [32, 56, 72][q])
	RenderingServer.environment_set_volumetric_fog_filter_active(q > 0)
	if env:
		env.ssr_enabled = true; env.ssr_max_steps = [24, 40, 72][q]; env.ssr_fade_in = 0.12; env.ssr_fade_out = 1.6; env.ssr_depth_tolerance = 0.4
		env.ssao_enabled = true; env.ssil_enabled = q > 0; env.sdfgi_enabled = false
		env.volumetric_fog_enabled = true
		env.glow_intensity = 0.26 * glare
	AudioServer.set_bus_volume_db(0, linear_to_db(maxf(volume, 0.0001)))
	var mb := AudioServer.get_bus_index("Music")
	if mb >= 0: AudioServer.set_bus_volume_db(mb, linear_to_db(maxf(music, 0.0001)))
	changed.emit()
