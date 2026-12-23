extends Node3D
## Dev tool: every vehicle in plain daylight, one after another, from the side, front three-quarter and rear three-quarter.
## godot --path . res://scenes/lineup.tscn -- --test --what=sedan,coupe   (or --what=all)
func _ready() -> void:
	var a: Dictionary = Settings.user_args
	var we := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.62, 0.65, 0.68)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.85, 0.9, 1.0)
	e.ambient_light_energy = 0.9
	we.environment = e
	add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-52, 150, 0)
	sun.light_energy = 1.6
	sun.shadow_enabled = true
	add_child(sun)
	var floor_ := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(60, 60)
	floor_.mesh = pm
	var fm := StandardMaterial3D.new()
	fm.albedo_color = Color(0.42, 0.43, 0.44)
	floor_.material_override = fm
	add_child(floor_)
	var cam := Camera3D.new()
	add_child(cam)
	var kinds: Array = CarSpecs.ALL.keys() if a.get("what", "all") == "all" else Array(String(a.what).split(","))
	DirAccess.make_dir_recursive_absolute("shots/tmp/lineup")
	var cols := [Color(0.35, 0.05, 0.05), Color(0.08, 0.16, 0.34), Color(0.45, 0.45, 0.43), Color(0.06, 0.22, 0.15), Color(0.62, 0.58, 0.48)]
	var i := 0
	for k: String in kinds:
		var car = load("res://scripts/cars/car_visual.gd").new()
		if k == "citybus":
			car.setup(k, Color(0.42, 0.43, 0.43), 7, Color(0.02, 0.06, 0.2))
		else:
			car.setup(k, cols[i % 5], 7)
		add_child(car)
		i += 1
		if a.has("open"):
			var ds: CarParts = car.doors()
			for p: String in ds.amount:
				ds.swing(p, true)
			await get_tree().create_timer(0.8).timeout
		if a.has("cab"): # from the driver's seat instead: ahead, left, right
			var seat: Array = car.data.driver
			var glass: GeometryInstance3D = car.body
			glass.set_instance_shader_parameter("inside", 1.0)
			cam.fov = 62.0
			for v: Array in [["side", 0.95], ["front", 0.0], ["rear", -0.95]]:
				cam.position = Vector3(seat[0], minf(car.data.height - 0.235, car.data.belt + 0.27), seat[2] - 0.08)
				cam.rotation = Vector3(-0.075, v[1], 0)
				for f in 3:
					await get_tree().process_frame
				get_viewport().get_texture().get_image().save_png("shots/tmp/lineup/%s_%s.png" % [k, v[0]])
			car.queue_free()
			await get_tree().process_frame
			continue
		for v: Array in [["side", 90.0, 3.0, 24.0, 20.0], ["front", 215.0, 11.0, 34.0, 11.0], ["rear", 35.0, 11.0, 34.0, 11.0]]:
			var yaw := deg_to_rad(v[1])
			var pit := deg_to_rad(v[2])
			var size: float = car.data.length
			var tgt := Vector3(0, 0.75 if size < 6.0 else 1.1, 0)
			cam.fov = v[3] * (0.62 if not a.has("wide") else 0.85)
			cam.position = tgt + Vector3(sin(yaw) * cos(pit), sin(pit), cos(yaw) * cos(pit)) * v[4] * clampf(size / 5.4, 0.9, 2.2)
			cam.look_at(tgt)
			for f in 3:
				await get_tree().process_frame
			get_viewport().get_texture().get_image().save_png("shots/tmp/lineup/%s_%s.png" % [k, v[0]])
		car.queue_free()
		await get_tree().process_frame
	get_tree().quit()
