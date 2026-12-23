class_name CarVisual extends Node3D
## The visible car: body, spinning wheels, steering wheel, lamps, damage. Physics lives in vehicle.gd.
var kind := "sedan"; var data: Dictionary
var body: MeshInstance3D; var steering: Node3D; var wheels: Array[Node3D] = []
var tail_mat: ShaderMaterial; var head_mat: ShaderMaterial; var turn_mat: ShaderMaterial; var beacon_mat: ShaderMaterial
var dents: Array[Vector4] = [Vector4.ZERO, Vector4.ZERO, Vector4.ZERO, Vector4.ZERO]; var dent_i := 0
static var scenes := {}

func setup(k: String, color: Color, seed_ := 1, color2 := Color(0, 0, 0, 0), age := -1.0) -> void:
	kind = k; Mat.car("paint", k); data = Mat.car_data[k]
	if not scenes.has(k): scenes[k] = load("res://assets/cars/%s.glb" % k)
	var src: Node = scenes[k].instantiate(); var r := RandomNumberGenerator.new(); r.seed = seed_ * 7919
	body = src.get_node("body"); body.owner = null; src.remove_child(body); add_child(body); _materials(body)
	var st: MeshInstance3D = src.get_node("steering"); st.owner = null; src.remove_child(st); _materials(st)
	steering = Node3D.new(); steering.position = st.position; steering.rotation.x = -.42; st.position = Vector3.ZERO; steering.add_child(st); add_child(steering)
	var wm: MeshInstance3D = src.get_node("wheel"); _materials(wm); var twin: MeshInstance3D = src.get_node_or_null("wheel2") # twin rear wheels on trucks
	if twin: _materials(twin)
	for i in 4:
		var w := Node3D.new(); var s := -1. if i % 2 == 0 else 1.; w.position = Vector3(s * (data.track if i < 2 else data.track2), data.wheel_radius, data.axles[i / 2]); var spin := Node3D.new(); w.add_child(spin); var mi: MeshInstance3D = (twin if twin and i > 1 else wm).duplicate(); mi.position = Vector3((data.dual * .5 * s) if twin and i > 1 else 0., 0, 0); mi.rotation.y = 0. if s > 0 else PI; spin.add_child(mi); add_child(w); wheels.append(w)
	src.free()
	if k == "tow": _lettering()
	var ag := r.randf_range(.1, .8) if age < 0 else age
	for p in [["col", color], ["col2", color2], ["dirt", r.randf_range(.4, 1.)], ["age", ag], ["serial", float(seed_ % 97) + .31]]: body.set_instance_shader_parameter(p[0], p[1])

## The yard's name on the doors and its number over the back wheels.
func _lettering() -> void:
	var hw: float = data.half_width
	for s: float in [-1.0, 1.0]:
		for t: Array in [["KESSLER", 250, 0.86, Vector3(hw + 0.012, 1.24, data.driver[2] - 0.08)], ["TOWING & RECOVERY", 96, 0.86, Vector3(hw + 0.02, 1.075, data.driver[2] - 0.08)], ["24 HOURS   555-0148", 100, 1.1, Vector3(hw + 0.158, 1.125, data.axles[1])]]:
			var l := Label3D.new(); l.text = t[0]; l.font = load("res://assets/fonts/Oswald.ttf"); l.font_size = t[1]; l.pixel_size = 0.00068; l.modulate = Color(.70, .60, .36); l.outline_size = 0; l.shaded = true; l.double_sided = false; l.alpha_cut = Label3D.ALPHA_CUT_OPAQUE_PREPASS; l.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC; l.visibility_range_end = 45.0
			l.position = t[3] * Vector3(s, 1, 1); l.rotation.y = s * PI * 0.5; add_child(l)

func _materials(mi: MeshInstance3D) -> void:
	for i in mi.mesh.get_surface_count():
		var n: String = mi.mesh.surface_get_material(i).resource_name; var m := Mat.car(n, kind)
		if n in ["lamp_tail", "lamp_head", "lamp_turn", "beacon"]:
			m = m.duplicate()
			match n:
				"lamp_tail": tail_mat = m
				"lamp_head": head_mat = m
				"lamp_turn": turn_mat = m
				"beacon": beacon_mat = m
		mi.set_surface_override_material(i, m)

func set_lights(on: bool, brake: float, turn := 0.0, reverse := false) -> void:
	if head_mat: head_mat.set_shader_parameter("glow", 9.0 if on else 0.0)
	if tail_mat: tail_mat.set_shader_parameter("glow", (1.6 if on else 0.0) + brake * 7.0)
	if turn_mat: turn_mat.set_shader_parameter("glow", (.5 if on else 0.) + turn * 5.)

func mend(c: Color) -> void:
	for i in dents.size(): dents[i] = Vector4.ZERO; body.set_instance_shader_parameter("dent%d" % i, Vector4.ZERO)
	dent_i = 0; for q in [["cracked", 0.], ["col", c], ["age", .06], ["dirt", .15]]: body.set_instance_shader_parameter(q[0], q[1])
func dent(local_pos: Vector3, amount: float) -> void:
	for w in wheels: # knock the nearest wheel out of true
		if absf(local_pos.z - w.position.z) < .8 and local_pos.x * w.position.x > .3: w.rotation.z = clampf(w.rotation.z + signf(w.position.x) * amount * .45, -.16, .16)
	for i in 4:
		if dents[i].w > 0 and Vector3(dents[i].x, dents[i].y, dents[i].z).distance_to(local_pos) < .5: dents[i].w = minf(dents[i].w + amount * .5, .36); body.set_instance_shader_parameter("dent%d" % i, dents[i]); return
	dents[dent_i] = Vector4(local_pos.x, local_pos.y, local_pos.z, minf(amount, .32)); body.set_instance_shader_parameter("dent%d" % dent_i, dents[dent_i]); dent_i = (dent_i + 1) % 4
