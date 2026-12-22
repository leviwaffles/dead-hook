extends Node3D
## Dev tool: renders asset close-ups off-screen. godot --path . --script-free: scene res://scripts/dev/viewer.tscn -- --test --what=sedan
func _ready() -> void:
	var a: Dictionary = Settings.user_args; var what: String = a.get("what", "sedan"); var out: String = a.get("out", "shots/tmp/view.png")
	var we := WorldEnvironment.new(); var e := Environment.new(); e.background_mode = Environment.BG_COLOR; e.background_color = Color(.05, .06, .08); e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; e.ambient_light_color = Color(.5, .6, .8); e.ambient_light_energy = .5; e.tonemap_mode = Environment.TONE_MAPPER_AGX; e.ssao_enabled = true; we.environment = e; add_child(we)
	for p in [[Vector3(4, 5, -4), 14., Color(1, .8, .6)], [Vector3(-5, 4, -2), 10., Color(.6, .8, 1)], [Vector3(0, 5, 6), 8., Color(1, 1, 1)]]: var l := OmniLight3D.new(); l.position = p[0]; l.light_energy = p[1]; l.light_color = p[2]; l.omni_range = 16; l.shadow_enabled = true; add_child(l)
	var fl := MeshInstance3D.new(); var pm := PlaneMesh.new(); pm.size = Vector2(40, 40); fl.mesh = pm; fl.material_override = Mat.ground(); add_child(fl)
	var cam := Camera3D.new(); add_child(cam); cam.fov = 40; get_viewport().msaa_3d = Viewport.MSAA_4X
	var target := Vector3(0, .7, 0); var dist := 7.5
	if what.begins_with("model:"):
		var x := 0.
		for m in what.substr(6).split(","):
			var n: Node3D = load("res://assets/models/%s/%s.gltf" % [m, m]).instantiate(); add_child(n); n.position.x = x; x += float(a.get("gap", "2"))
		target = Vector3(x * .5 - 1, float(a.get("ty", "1")), 0); dist = float(a.get("dist", "9"))
	else:
		var kinds := what.split(","); var i := 0
		for k in kinds:
			var car = load("res://scripts/cars/car_visual.gd").new(); car.setup(k, [Color(.02, .05, .13), Color(.16, .02, .02), Color(.10, .11, .12), Color(.02, .07, .05), Color(.32, .31, .28), Color(.5, .22, .02)][i % 6], i + 3); add_child(car); car.position.x = i * 3.; i += 1
		target = Vector3((i - 1) * 1.5, .7, 0); dist = float(a.get("dist", str(6.2 + i * 1.6)))
	var yaw := deg_to_rad(float(a.get("yaw", "215"))); var pit := deg_to_rad(float(a.get("pitch", "14")))
	if a.has("eye"): var v: PackedFloat64Array = a["eye"].split_floats(","); cam.position = Vector3(v[0], v[1], v[2]); cam.rotation = Vector3(deg_to_rad(v[3]), deg_to_rad(v[4]), 0); cam.near = .03; cam.fov = 70
	else: cam.position = target + Vector3(sin(yaw) * cos(pit), sin(pit), cos(yaw) * cos(pit)) * dist; cam.look_at(target)
	for f in 12: await get_tree().process_frame
	DirAccess.make_dir_recursive_absolute(out.get_base_dir()); get_viewport().get_texture().get_image().save_png(out); get_tree().quit()
