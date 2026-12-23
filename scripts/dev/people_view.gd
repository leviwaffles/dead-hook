extends Node3D
func _ready() -> void:
	var we := WorldEnvironment.new(); var e := Environment.new(); e.background_mode = Environment.BG_COLOR; e.background_color = Color(.06, .07, .09); e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; e.ambient_light_color = Color(.6, .7, .9); e.ambient_light_energy = .9; e.tonemap_mode = Environment.TONE_MAPPER_AGX; e.tonemap_exposure = 1.6; we.environment = e; add_child(we)
	var l := OmniLight3D.new(); l.position = Vector3(2, 3, -4); l.light_energy = 8; l.omni_range = 14; l.light_color = Color(1, .8, .6); l.shadow_enabled = true; add_child(l); var fl := MeshInstance3D.new(); var pm := PlaneMesh.new(); pm.size = Vector2(30, 30); fl.mesh = pm; fl.material_override = Mat.ground(); add_child(fl); get_viewport().msaa_3d = Viewport.MSAA_4X
	var defs := [["hood", {"hood": true}, "idle"], ["jacket", {"hood": true, "mask": true}, "walk"], ["denim", {"beanie": true, "mask": true}, "run"], ["coat", {"umbrella": true}, "walk"], ["worker", {}, "phone"], ["brown", {}, "angry"], ["woman", {"umbrella": true, "ucol": Color(.2, .02, .02)}, "walk_f"], ["guard", {}, "sprint"], ["cop", {}, "idle"], ["woman2", {"hood": true}, "idle_f"]]
	var i := 0
	for q in defs:
		if not ResourceLoader.exists("res://assets/people/%s/%s.fbx" % [Human.MODELS[q[0]][0], Human.MODELS[q[0]][0]]): i += 1; continue
		var h: Human = Human.new(); add_child(h); h.setup(q[0], q[1]); h.position = Vector3((i - 4.5) * .95, 0, 0); h.play(q[2])
		if q[0] == "brown": h.arm("L", Vector3(-.14, 1.42, -.34), 1., {"fist": 1., "dir": Vector3(.2, .8, -.5), "palm": Vector3(1, 0, 0)}); h.arm("R", Vector3(.02, 1.45, -.62), 1., {"fist": 1., "dir": Vector3(0, 0, -1), "palm": Vector3(0, -1, 0)})
		i += 1
	var c := Camera3D.new(); add_child(c); c.position = Vector3(0, 1.5, -6.2); c.look_at(Vector3(0, 1.0, 0)); c.fov = 72 * 9. / 16.
	for f in 50: await get_tree().process_frame
	get_viewport().get_texture().get_image().save_png("shots/tmp/people.png")
	for v in [["heads_a", Vector3(3.4, 1.72, -2.1), Vector3(3.1, 1.62, 0)], ["heads_b", Vector3(-4.6, 1.72, -1.9), Vector3(-4.2, 1.62, 0)], ["heads_c", Vector3(-2.6, 1.72, -1.7), Vector3(-2.5, 1.62, 0)]]:
		c.look_at_from_position(v[1], v[2]); c.fov = 32
		for f in 6: await get_tree().process_frame
		get_viewport().get_texture().get_image().save_png("shots/tmp/%s.png" % v[0])
	for k in Human.skulls: print(k, " ", Human.skulls[k])
	get_tree().quit()
