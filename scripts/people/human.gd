class_name Human extends Node3D
## A rigged person: scanned avatar, shared mocap library, procedural arms, wet clothes, headwear, ragdoll. Model faces +Z; the node is turned so forward is -Z.
const MODELS := {"hood": ["Male_Adult_18", "m023"], "jacket": ["Male_Adult_04", "m006"], "denim": ["Male_Adult_12", "m007"], "coat": ["Male_Adult_03", "m004"], "worker": ["Wood_Male_01", ""], "brown": ["Male_Adult_07", ""], "woman": ["Female_Adult_09", "f009"], "woman2": ["Female_Adult_14", ""], "guard": ["Security_Male_01", ""], "cop": ["Police_Male_03", "m156"]}
const RAG := [["Pelvis", "", .17, .30, 14.], ["Spine2", "Pelvis", .17, .32, 20.], ["Head", "Spine2", .11, .24, 5.], ["L UpperArm", "Spine2", .055, .28, 2.5], ["L Forearm", "L UpperArm", .045, .28, 1.8], ["R UpperArm", "Spine2", .055, .28, 2.5], ["R Forearm", "R UpperArm", .045, .28, 1.8], ["L Thigh", "Pelvis", .085, .42, 8.], ["L Calf", "L Thigh", .06, .42, 4.], ["R Thigh", "Pelvis", .085, .42, 8.], ["R Calf", "R Thigh", .06, .42, 4.]]
static var lib: AnimationLibrary; static var scenes := {}; static var mats := {}
var sk: Skeleton3D; var ap: AnimationPlayer; var pose: PoseModifier; var mesh: MeshInstance3D; var cur := ""; var rag: Array[RigidBody3D] = []; var umbrella: Node3D; var key := ""; var root: Node3D

static func library(sample: Skeleton3D) -> AnimationLibrary:
	if lib: return lib
	lib = AnimationLibrary.new(); var pel := sample.get_bone_rest(sample.find_bone("Bip01 Pelvis"))
	for p: Array in [["walk", "m_walk_neutral_01"], ["walk_fast", "m_walk_fast_01"], ["walk_slow", "m_walk_slow_01"], ["walk_cool", "m_walk_cool_01"], ["walk_f", "f_walk_neutral_01"], ["run", "m_run_neutral_01"], ["sprint", "m_run_fast_01"], ["run_f", "f_run_neutral_01"], ["idle", "m_idle_breathe_01"], ["look", "m_idle_look_around_01"], ["idle_f", "f_idle_breathe_01"], ["angry", "m_idle_angry_02"], ["sit", "m_sit_chair_breathe_01"], ["crouch", "m_crouch_idle"], ["phone", "m_cell_phone_talk_02"]]:
		var path := "res://assets/people/anim/%s.fbx" % p[1]; if not ResourceLoader.exists(path): push_warning("missing " + path); continue
		var s: Node = load(path).instantiate(); var src: Animation = null; for a: AnimationPlayer in s.find_children("*", "AnimationPlayer", true, false): for n in a.get_animation_list(): if src == null or a.get_animation(n).get_track_count() > src.get_track_count(): src = a.get_animation(n)
		if src == null or src.get_track_count() == 0: s.free(); push_warning("empty " + path); continue
		var o := Animation.new(); o.length = src.length; o.loop_mode = Animation.LOOP_LINEAR
		for i in src.get_track_count():
			var bone := String(src.track_get_path(i)).get_slice(":", 1); if bone == "" or sample.find_bone(bone) < 0: continue
			var ty := src.track_get_type(i); if ty == Animation.TYPE_SCALE_3D or (ty == Animation.TYPE_POSITION_3D and bone not in ["Bip01", "Bip01 Pelvis"]): continue
			if bone.begins_with("Bip01 ") and (bone.contains("Eye") or bone.contains("Mouth") or bone.contains("Lip") or bone.contains("Cheek") or bone.contains("Jaw")): continue
			var t := o.add_track(ty); o.track_set_path(t, NodePath("Skeleton3D:" + bone));
			for k in src.track_get_key_count(i):
				var v = src.track_get_key_value(i, k); var tm := src.track_get_key_time(i, k)
				if ty == Animation.TYPE_ROTATION_3D: o.rotation_track_insert_key(t, tm, v)
				elif bone == "Bip01": o.position_track_insert_key(t, tm, Vector3(0, v.y, 0))
				else: o.position_track_insert_key(t, tm, v)
		lib.add_animation(p[0], o); s.free()
	return lib

func setup(k: String, opts := {}) -> void:
	key = k; var id: String = MODELS[k][0]; var path := "res://assets/people/%s/%s.fbx" % [id, id]; if not scenes.has(k): scenes[k] = load(path)
	root = scenes[k].instantiate(); add_child(root); root.rotation.y = PI; sk = root.find_children("*", "Skeleton3D", true, false)[0]; for a in root.find_children("*", "AnimationPlayer", true, false): a.free()
	ap = AnimationPlayer.new(); root.add_child(ap); sk.owner = null; var par := sk.get_parent(); ap.root_node = ap.get_path_to(par); ap.add_animation_library("", library(sk)); ap.playback_default_blend_time = .22; ap.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_IDLE
	mesh = null; for m: MeshInstance3D in sk.find_children("*", "MeshInstance3D", true, false): if mesh == null or m.mesh.get_faces().size() > mesh.mesh.get_faces().size(): mesh = m
	for m: MeshInstance3D in sk.find_children("*", "MeshInstance3D", true, false): if m != mesh: m.visible = false
	mesh.gi_mode = GeometryInstance3D.GI_MODE_DISABLED; mesh.extra_cull_margin = 1.; _materials(id, opts); pose = PoseModifier.new(); sk.add_child(pose); pose.prepare(sk)
	if opts.get("hood", false): _hood(opts.get("cloth", Color(.05, .05, .06)))
	if opts.get("mask", false): _mask()
	if opts.get("beanie", false): _beanie(opts.get("cloth", Color(.06, .05, .05)))
	if opts.get("umbrella", false): _umbrella(opts.get("ucol", Color(.02, .02, .025)))
	play("idle")

func _materials(id: String, opts: Dictionary) -> void:
	for i in mesh.mesh.get_surface_count():
		var n := String(mesh.mesh.surface_get_material(i).resource_name); var tint: Color = opts.get("tint", Color.WHITE) if n.contains("body") else Color(.86, .82, .80); var kk := "%s|%s|%s" % [id, n, tint]
		if not mats.has(kk):
			var base := "res://assets/people/%s/%s" % [id, n.replace("m172", "m156").replace("equpiment", "equipment")]; var m := ShaderMaterial.new(); m.shader = load("res://shaders/cloth.gdshader"); var c := base + "_color.webp"; if not ResourceLoader.exists(c): c = base + ".webp"
			if ResourceLoader.exists(c): m.set_shader_parameter("t_c", load(c))
			var nn := base + "_normal.webp"; m.set_shader_parameter("has_n", ResourceLoader.exists(nn)); if ResourceLoader.exists(nn): m.set_shader_parameter("t_n", load(nn))
			m.set_shader_parameter("t_weave", Mat.tex("denim_n")); m.set_shader_parameter("cut", n.contains("opacity")); m.set_shader_parameter("tint", tint); m.set_shader_parameter("weave", .35 if n.contains("body") else .06); m.set_shader_parameter("tint", Color(.03, .03, .035) if n.contains("pistol") else tint); mats[kk] = m
		mesh.set_surface_override_material(i, mats[kk])

func _attach(bone: String, kit: Kit, t := Transform3D.IDENTITY) -> Node3D: # t is in model space at rest
	var ba := BoneAttachment3D.new(); ba.bone_name = "Bip01 " + bone; sk.add_child(ba); var mi := kit.commit(ba, "gear"); mi.transform = sk.get_bone_global_rest(sk.find_bone("Bip01 " + bone)).affine_inverse() * t; return mi
func _head() -> Vector3: return sk.get_bone_global_rest(sk.find_bone("Bip01 Head")).origin
func _shell(k: Kit, m: Material, c: Vector3, r: Vector3, th0: float, th1: float, ph0: float, ph1: float, jit := 0.) -> void: # theta round the head (0 = face, +Z), phi from top
	var q := k.s(m); var o := q.v.size(); var A := 26; var B := 14
	for i in A + 1: for j in B + 1: var th := lerpf(th0, th1, float(i) / A); var ph := lerpf(ph0, ph1, float(j) / B); var n := Vector3(sin(ph) * sin(th), cos(ph), sin(ph) * cos(th)); var w := 1. + jit * sin(th * 9. + ph * 7.) * sin(ph * 11.); q.v.append(c + n * r * w); q.n.append((n / r).normalized()); q.c.append(Color.WHITE); q.u.append(Vector2(th, ph))
	for i in A: for j in B: var p := o + i * (B + 1) + j; q.i.append_array([p, p + B + 1, p + 1, p + 1, p + B + 1, p + B + 2])
func _cloth(c: Color) -> Material: var m := Mat.std("denim", 9., c * 2.2, 0., .8).duplicate(); m.cull_mode = BaseMaterial3D.CULL_DISABLED; m.albedo_texture = null; m.albedo_color = c; return m
func _hood(c: Color) -> void: var k := Kit.new(); var h := _head() + Vector3(0, .075, .005); var m := _cloth(c); _shell(k, m, h, Vector3(.145, .168, .172), .80, TAU - .80, .02, 2.25, .018); _shell(k, m, h + Vector3(0, .012, .015), Vector3(.148, .167, .182), -.95, .95, .02, .86, .01); _shell(k, m, h + Vector3(0, -.15, -.03), Vector3(.150, .075, .125), 0, TAU, 1.1, 2.3, .02); _attach("Head", k)
func _mask() -> void: var k := Kit.new(); _shell(k, _cloth(Color(.03, .03, .035)), _head() + Vector3(0, .055, .012), Vector3(.088, .118, .112), -1.7, 1.7, 1.42, 2.5, .008); _attach("Head", k)
func _beanie(c: Color) -> void: var k := Kit.new(); var h := _head() + Vector3(0, .088, -.002); _shell(k, _cloth(c), h, Vector3(.103, .131, .128), 0, TAU, .02, 1.36, .012); _shell(k, _cloth(c * .8), h, Vector3(.108, .134, .133), 0, TAU, 1.16, 1.46, .006); _attach("Head", k)
func _umbrella(c: Color) -> void:
	umbrella = Node3D.new(); add_child(umbrella); var k := Kit.new(); var m := _cloth(c); m.roughness = .35; m.backlight_enabled = true; m.backlight = c * .6; var N := 8; var R := .56
	var rib := func(ang: float, t: float) -> Vector3:
		return Vector3(cos(ang) * R * t, .26 * (1. - t * t * .92), sin(ang) * R * t)
	for i in N:
		for j in 6:
			var a0 := TAU * i / N
			var a1 := TAU * (i + 1) / N
			var t0 := j / 6.
			var t1 := (j + 1) / 6.
			k.quad(m, rib.call(a1, t0), rib.call(a0, t0), rib.call(a0, t1), rib.call(a1, t1))
	var st := Mat.car("chrome", ""); k.tube(st, PackedVector3Array([Vector3(0, -.72, 0), Vector3(0, .30, 0)]), .006, 6); k.tube(Mat.car("trim", ""), PackedVector3Array([Vector3(0, -.86, 0), Vector3(0, -.70, 0)]), .014, 8)
	for i in N: var a := TAU * i / N; k.tube(st, PackedVector3Array([Vector3(0, .05, 0), Vector3(cos(a) * R * .55, .17, sin(a) * R * .55)]), .0022, 4)
	k.commit(umbrella, "umbrella"); umbrella.position = Vector3(.20, 1.98, -.16); umbrella.rotation = Vector3(-.10, 0, -.08)

func play(n: String, speed := 1., blend := .22) -> void:
	if not lib.has_animation(n): return
	if cur != n: cur = n; ap.play(n, blend); ap.seek(randf() * lib.get_animation(n).length if n in ["idle", "look", "walk"] else 0.)
	ap.speed_scale = speed
## Arm target in this node's local space (forward -Z).
func arm(s: String, p: Vector3, w: float, extra := {}) -> void:
	var f := func(v: Vector3) -> Vector3: return Vector3(-v.x, v.y, -v.z)
	var t := {"pos": f.call(p), "w": w, "fist": extra.get("fist", 0.)}; if extra.has("dir"): t.dir = f.call(extra.dir); t.palm = f.call(extra.palm)
	if extra.has("pole"): t.pole = f.call(extra.pole)
	pose.ik[s] = t
func free_arm(s: String, dt := 1.) -> void: if pose.ik.has(s): pose.ik[s].w = move_toward(pose.ik[s].w, 0., dt)
func _process(_dt: float) -> void: if umbrella and rag.is_empty(): arm("R", Vector3(.19, 1.20, -.20), 1., {"fist": .95, "dir": Vector3(-.3, 0, -1), "palm": Vector3(-1, 0, 0)})
func bone_pos(n: String) -> Vector3: return sk.global_transform * sk.get_bone_global_pose(sk.find_bone("Bip01 " + n)).origin

func ragdoll(vel: Vector3, impulse := Vector3.ZERO, at_bone := "Spine2") -> void:
	if not rag.is_empty(): return
	ap.pause(); pose.ik.clear(); pose.sit = 0.; var by := {}; if umbrella: var u := umbrella; umbrella = null; u.reparent(get_tree().current_scene); var tw := u.create_tween(); tw.tween_property(u, "position", u.position + vel * .12 + Vector3(.6, -1.4, .2), .8).set_ease(Tween.EASE_IN); tw.parallel().tween_property(u, "rotation", Vector3(2.4, .5, .9), .8); tw.tween_interval(20); tw.tween_callback(u.queue_free)
	for r in RAG:
		var b := sk.find_bone("Bip01 " + r[0]); var rb := RigidBody3D.new(); rb.mass = r[4]; rb.collision_layer = 16; rb.collision_mask = 1 | 2; rb.linear_damp = .25; rb.angular_damp = 2.2; var pm := PhysicsMaterial.new(); pm.friction = .9; rb.physics_material_override = pm; var cs := CollisionShape3D.new(); var cp := CapsuleShape3D.new(); cp.radius = r[2]; cp.height = maxf(r[3], r[2] * 2.02); cs.shape = cp; cs.rotation.z = PI / 2; cs.position.x = r[3] * .45 if r[0] not in ["Pelvis"] else 0.; rb.add_child(cs)
		get_tree().current_scene.add_child(rb); rb.global_transform = (sk.global_transform * sk.get_bone_global_pose(b)).orthonormalized(); rb.reset_physics_interpolation(); rb.linear_velocity = vel; by[r[0]] = rb; rag.append(rb); pose.bodies[b] = rb
		if r[1] != "":
			var j: Joint3D
			if r[0].contains("Calf") or r[0].contains("Forearm"): var h := HingeJoint3D.new(); h.set_flag(HingeJoint3D.FLAG_USE_LIMIT, true); h.set_param(HingeJoint3D.PARAM_LIMIT_LOWER, -.05); h.set_param(HingeJoint3D.PARAM_LIMIT_UPPER, 2.1); j = h
			else: var c := ConeTwistJoint3D.new(); c.swing_span = .8 if r[0] in ["Head", "Spine2"] else 1.15; c.twist_span = .5; j = c
			rb.add_child(j); j.node_a = j.get_path_to(by[r[1]]); j.node_b = j.get_path_to(rb)
	if by.has(at_bone): by[at_bone].apply_central_impulse(impulse)
## Sits this person in a car's driver seat (sx = 1 for the passenger side).
func sit_in(v: Vehicle, sx := -1.) -> void:
	play("sit", .6, 0.); ap.advance(0.); pose.sit = 1.; pose.lean = Vector3(-.16, 0, 0); rotation = Vector3.ZERO
	var hip := root.transform * (sk.transform * sk.get_bone_global_pose(sk.find_bone("Bip01 Pelvis")).origin) if sk.get_parent() == root else to_local(bone_pos("Pelvis"))
	var seat: Array = v.d.driver; position = Vector3(absf(seat[0]) * sx, seat[1] - .02, seat[2] + .06) - hip
	var crown := (root.transform * (sk.transform * sk.get_bone_global_pose(sk.find_bone("Bip01 Head")).origin)).y + position.y + .20 if sk.get_parent() == root else 0.
	position.y -= maxf(0., crown - float(v.d.height) + .07)

## Hands on the wheel, following the steering; or fumbling under the column while hot-wiring.
func drive_pose(v: Vehicle, wiring := false) -> void:
	var c: Array = v.d.steering; var hub := Vector3(c[0], c[1], c[2]) - position; var tilt := Basis(Vector3.RIGHT, -.42); var turn := clampf(v.visual.steering.rotation.z, -1.15, 1.15)
	for s: String in ["L", "R"]:
		var o := 1. if s == "R" else -1.; var a := (.42 if o > 0 else PI - .42) + turn; var r := .185
		var p := hub + tilt * Vector3(cos(a) * r, sin(a) * r, .035); var tan := tilt * Vector3(-sin(a) * o, cos(a) * o, -.25)
		if wiring: var t := Time.get_ticks_msec() * .001; p = hub + Vector3(o * .07 + sin(t * 9. + o) * .012, -.20 + sin(t * 13.) * .01, .03); tan = Vector3(-o * .5, .3, -1)
		arm(s, p, 1., {"fist": .82, "dir": tan, "palm": tilt * Vector3(-o * .35, 0, -1), "pole": Vector3(o * .55, -1., .35)})
	pose.head_look = Vector2(0, v.steer_now * .5)

func rag_pos() -> Vector3: return rag[0].global_position if not rag.is_empty() else global_position
func settle() -> void: for r in rag: if is_instance_valid(r): r.freeze = true
func _exit_tree() -> void: for r in rag: if is_instance_valid(r): r.queue_free()
