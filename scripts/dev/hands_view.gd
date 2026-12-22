extends Node3D
## Test tool: close-ups of the procedural hand poses.
func _ready() -> void:
	var we := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(.2, .22, .26)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color.WHITE
	e.ambient_light_energy = .7
	we.environment = e
	add_child(we)
	var l := DirectionalLight3D.new()
	l.rotation_degrees = Vector3(-40, 30, 0)
	add_child(l)
	var h: Human = Human.new()
	add_child(h)
	h.setup("hood", {})
	h.play("idle")
	var cam := Camera3D.new()
	add_child(cam)
	cam.near = .02
	cam.fov = 24
	var poses := [
		["guard", {"fist": 1., "dir": Vector3(0, .3, -1), "palm": Vector3(-.8, -.6, 0)}],
		["block", {"fist": 1., "dir": Vector3(0, 1, -.3), "palm": Vector3(0, 0, 1)}],
		["shove", {"fist": .15, "dir": Vector3(0, 1, -.3), "palm": Vector3(0, 0, -1)}],
		["half", {"fist": .5, "dir": Vector3(0, .3, -1), "palm": Vector3(-.8, -.6, 0)}]]
	for p: Array in poses:
		h.arm("R", Vector3(.15, 1.4, -.42), 1., p[1])
		var i := 0
		for at: Vector3 in [Vector3(.15, 1.55, .35), Vector3(-.75, 1.45, -.5)]:
			cam.position = at
			cam.look_at(Vector3(.15, 1.42, -.47))
			for f in 12: await get_tree().process_frame
			get_viewport().get_texture().get_image().save_png("shots/tmp/h_%s%d.png" % [p[0], i])
			i += 1
	get_tree().quit()
