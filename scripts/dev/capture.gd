extends Node
## Test tool: renders the fixed viewpoints with a live session and reports GPU cost. Used with --views=.
func _ready() -> void:
	var main := get_parent()
	seed(int(Settings.user_args.get("seed", "3")))
	main._new_session(0)
	Game.mode = Game.Mode.PLAY
	main._set_fade(0.0)
	main.weather.enabled_lightning = false
	main.hud.modulate.a = 0.0
	var cam := Camera3D.new()
	cam.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(cam)
	cam.make_current()
	var want: String = Settings.user_args["views"]
	var pre: String = Settings.user_args.get("out", "shots/tmp/v")
	for i in 240:
		await get_tree().process_frame
	for v: Array in Views.LIST:
		if want != "all" and not v[0] in want.split(","):
			continue
		cam.position = v[1]
		cam.look_at(v[2])
		cam.fov = v[3]
		for i in 45:
			await get_tree().process_frame
		var g := 0.0
		var vp := get_viewport().get_viewport_rid()
		RenderingServer.viewport_set_measure_render_time(vp, true)
		for i in 12:
			await get_tree().process_frame
			g += RenderingServer.viewport_get_measured_render_time_gpu(vp)
		get_viewport().get_texture().get_image().save_png("%s_%s.png" % [pre, v[0]])
		print(v[0], " gpu %.1f ms draws %d prims %d" % [g / 12.0, RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)])
	get_tree().quit()
