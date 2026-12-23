class_name CarVisual extends Node3D
## The visible car: body, spinning wheels, steering wheel, lamps, damage. Physics lives in vehicle.gd.
var kind := "sedan"; var data: Dictionary
var body: MeshInstance3D; var steering: Node3D; var wheels: Array[Node3D] = []
var tail_mat: ShaderMaterial; var head_mat: ShaderMaterial; var turn_mat: ShaderMaterial; var beacon_mat: ShaderMaterial
var dents: Array[Vector4] = [Vector4.ZERO, Vector4.ZERO, Vector4.ZERO, Vector4.ZERO]; var dent_i := 0
static var scenes := {}
var parts: CarParts                       # lids and doors, made the first time one is needed

## Lids and doors of this car.
func doors() -> CarParts:
	if parts == null: parts = CarParts.new(self); add_child(parts)
	return parts

## Sets how the body looks, and any part of it that stands open.
func look(what: String, value: Variant) -> void:
	body.set_instance_shader_parameter(what, value)
	if parts: parts.look(what, value)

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
	elif k == "citybus": _route(r)
	elif k in ["freight", "boxtruck"]: _company(r)
	var ag := r.randf_range(.1, .8) if age < 0 else age
	for p in [["col", color], ["col2", color2], ["dirt", r.randf_range(.4, 1.)], ["age", ag], ["serial", float(seed_ % 97) + .31]]: look(p[0], p[1])

## Where the bus is going, in amber over the windscreen and by the front door, and its number.
const ROUTES := [["M11", "ELEVENTH AVE"], ["M23", "MERCER CROSSTOWN"], ["M9", "FERRY TERMINAL"], ["M34", "RIVER TUBES"], ["M42", "HARLOW SQ"], ["M7", "NOT IN SERVICE"]]
func _route(r: RandomNumberGenerator) -> void:
	var q: Array = ROUTES[r.randi() % ROUTES.size()]; var am := Color(1., .52, .08); var hw: float = data.half_width; var z: float = -data.length * .5; var y: float = data.height - .02; var no := str(r.randi_range(2100, 7899))
	var front: float = data.get("sign_z", data.windshield[2] - .115)
	_words(q[0] + "  " + q[1], Vector3(0, y, front), PI, 190, am, 1.62, true); _words(q[0] + "  " + q[1], Vector3(hw + .006, data.height - .17, z + 2.36), PI * .5, 100, am, .98, true)
	for s: float in [-1., 1.]: _words("CITY TRANSIT", Vector3(s * (hw + .014), data.belt - .13, -.92 if s > 0 else -.6), s * PI * .5, 170, Color(.03, .07, .22), 1.7)
	for a: float in [-.27, .06, .34]: var l := OmniLight3D.new(); l.position = Vector3(0, data.height - .45, a * data.length); l.light_color = Color(.86, .95, 1.); l.light_energy = .9; l.omni_range = 3.4; l.light_specular = .1; l.distance_fade_enabled = true; l.distance_fade_begin = 70.; l.distance_fade_length = 15.; add_child(l)
	_words(no, Vector3(.80, data.belt - .10, z - .075), PI, 110, Color(.05, .06, .10), .4)
## Haulage firms that never existed, on the sides of their trucks.
const FIRMS := [["PEMBERTON FREIGHT", "NEWARK · ALBANY · BOSTON"], ["HALLORAN BROS.", "MOVING & STORAGE"], ["TRI-BOROUGH PRODUCE", "FRESH EVERY NIGHT"], ["CASTELLO & SONS", "RESTAURANT SUPPLY"], ["EASTLINE CARTAGE", "SINCE 1948"], ["GRUBER PAPER CO.", "WHOLESALE"], ["OKAFOR IMPORTS", "PIER 57"], ["NORTHSTAR LINEN", "HOTEL SERVICE"]]
func _company(r: RandomNumberGenerator) -> void:
	var q: Array = FIRMS[r.randi() % FIRMS.size()]; var b: Array = data.cargo; var c: Color = [Color(.42, .03, .02), Color(.02, .05, .20), Color(.02, .14, .07), Color(.05, .05, .06)][r.randi() % 4]; var w: float = (b[1] - b[0]) * .84
	for s: float in [-1., 1.]:
		_words(q[0], Vector3(s * (b[2] + .017), lerpf(b[3], b[4], .62), (b[0] + b[1]) * .5), s * PI * .5, 620, c, w); _words(q[1], Vector3(s * (b[2] + .017), lerpf(b[3], b[4], .33), (b[0] + b[1]) * .5), s * PI * .5, 250, c, w * .8)
func _words(t: String, at: Vector3, yaw: float, size: int, c: Color, widest: float, glow := false) -> void:
	var l := Label3D.new(); l.text = t; l.font = load("res://assets/fonts/Oswald.ttf"); l.font_size = mini(size, 256); l.outline_size = 0; l.shaded = not glow; l.double_sided = false; l.modulate = c * (1.6 if glow else 1.); l.modulate.a = 1.; l.alpha_cut = Label3D.ALPHA_CUT_OPAQUE_PREPASS; l.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC; l.visibility_range_end = 70.
	l.pixel_size = minf(.00125 * size / l.font_size, widest / maxf(1., l.font.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, l.font_size).x)); l.position = at; l.rotation.y = yaw; add_child(l)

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
	for i in dents.size(): dents[i] = Vector4.ZERO; look("dent%d" % i, Vector4.ZERO)
	dent_i = 0; for q in [["cracked", 0.], ["col", c], ["age", .06], ["dirt", .15]]: look(q[0], q[1])
func dent(local_pos: Vector3, amount: float) -> void:
	for w in wheels: # knock the nearest wheel out of true
		if absf(local_pos.z - w.position.z) < .8 and local_pos.x * w.position.x > .3: w.rotation.z = clampf(w.rotation.z + signf(w.position.x) * amount * .45, -.16, .16)
	for i in 4:
		if dents[i].w > 0 and Vector3(dents[i].x, dents[i].y, dents[i].z).distance_to(local_pos) < .5: dents[i].w = minf(dents[i].w + amount * .5, .36); look("dent%d" % i, dents[i]); return
	dents[dent_i] = Vector4(local_pos.x, local_pos.y, local_pos.z, minf(amount, .32)); look("dent%d" % dent_i, dents[dent_i]); dent_i = (dent_i + 1) % 4
