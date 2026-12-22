extends Node3D
## Boots the game, or runs a scripted capture when started with --test.
var city: City; var weather: Weather; var lens: ColorRect; var cam: Camera3D

func _ready() -> void:
	var t0 := Time.get_ticks_msec(); city = City.new(); add_child(city); city.build(); weather = Weather.new(); add_child(weather); weather.setup(city)
	var cl := CanvasLayer.new(); cl.layer = 0; add_child(cl); lens = ColorRect.new(); lens.set_anchors_preset(Control.PRESET_FULL_RECT); lens.mouse_filter = Control.MOUSE_FILTER_IGNORE; var m := ShaderMaterial.new(); m.shader = load("res://shaders/lens.gdshader"); lens.material = m; cl.add_child(lens)
	Settings.apply(); print("world built in ", Time.get_ticks_msec() - t0, " ms, decals ", city.decal_n, " lights ", city.lights.size())
	if Settings.user_args.has("views"): _views()

func _views() -> void:
	cam = Camera3D.new(); add_child(cam); cam.make_current(); weather.enabled_lightning = false
	var want: String = Settings.user_args["views"]; var pre: String = Settings.user_args.get("out", "shots/tmp/v")
	for v in Views.LIST:
		if want != "all" and not v[0] in want.split(","): continue
		cam.position = v[1]; cam.look_at(v[2]); cam.fov = v[3]
		for i in 45: await get_tree().process_frame
		var g := 0.; var vp := get_viewport().get_viewport_rid(); RenderingServer.viewport_set_measure_render_time(vp, true); for i in 12: await get_tree().process_frame; g += RenderingServer.viewport_get_measured_render_time_gpu(vp)
		get_viewport().get_texture().get_image().save_png("%s_%s.png" % [pre, v[0]]); print(v[0], " gpu %.1f ms draws %d prims %d" % [g / 12., RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)])
	get_tree().quit()
