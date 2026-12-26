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
	Swing.beat()
	key = k; var id: String = MODELS[k][0]; var path := "res://assets/people/%s/%s.fbx" % [id, id]; if not scenes.has(k): scenes[k] = load(path)
	root = scenes[k].instantiate(); add_child(root); root.rotation.y = PI; sk = root.find_children("*", "Skeleton3D", true, false)[0]; for a in root.find_children("*", "AnimationPlayer", true, false): a.free()
	ap = AnimationPlayer.new(); root.add_child(ap); sk.owner = null; var par := sk.get_parent(); ap.root_node = ap.get_path_to(par); ap.add_animation_library("", library(sk)); ap.playback_default_blend_time = .22; ap.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_IDLE
	mesh = null; for m: MeshInstance3D in sk.find_children("*", "MeshInstance3D", true, false): if mesh == null or m.mesh.get_faces().size() > mesh.mesh.get_faces().size(): mesh = m
	for m: MeshInstance3D in sk.find_children("*", "MeshInstance3D", true, false): if m != mesh: m.visible = false
	mesh.gi_mode = GeometryInstance3D.GI_MODE_DISABLED; mesh.extra_cull_margin = 1.; _materials(id, opts); pose = PoseModifier.new(); sk.add_child(pose); pose.prepare(sk)
	if opts.get("hood", false) and k != "hood" and k != "jacket": _hood(opts.get("cloth", Color(.05, .05, .06)))
	if opts.get("mask", false): _mask()
	if opts.get("beanie", false): _beanie(opts.get("cloth", Color(.06, .05, .05)))
	if opts.get("umbrella", false): _umbrella(opts.get("ucol", Color(.02, .02, .025)))
	play("idle")

func _materials(id: String, opts: Dictionary) -> void:
	for i in mesh.mesh.get_surface_count():
		var n := String(mesh.mesh.surface_get_material(i).resource_name); mesh.set_surface_override_material(i, cloth(id, n, opts.get("tint", Color.WHITE) if n.contains("body") else Color(.86, .82, .80)))

static func cloth(id: String, n: String, tint: Color) -> ShaderMaterial:
	var kk := "%s|%s|%s" % [id, n, tint]
	if not mats.has(kk):
		var base := "res://assets/people/%s/%s" % [id, n.replace("m172", "m156").replace("equpiment", "equipment")]; var m := ShaderMaterial.new(); m.shader = load("res://shaders/cloth.gdshader"); var c := base + "_color.webp"; if not ResourceLoader.exists(c): c = base + ".webp"
		if ResourceLoader.exists(c): m.set_shader_parameter("t_c", load(c))
		var nn := base + "_normal.webp"; m.set_shader_parameter("has_n", ResourceLoader.exists(nn)); if ResourceLoader.exists(nn): m.set_shader_parameter("t_n", load(nn))
		m.set_shader_parameter("t_weave", Mat.tex("denim_n")); m.set_shader_parameter("cut", n.contains("opacity")); m.set_shader_parameter("tint", tint); m.set_shader_parameter("weave", .35 if n.contains("body") else .06); m.set_shader_parameter("tint", Color(.03, .03, .035) if n.contains("pistol") else tint); mats[kk] = m
	return mats[kk]

func _attach(bone: String, kit: Kit, t := Transform3D.IDENTITY) -> Node3D: # t is in model space at rest
	var ba := BoneAttachment3D.new(); ba.bone_name = "Bip01 " + bone; sk.add_child(ba); var mi := kit.commit(ba, "gear"); mi.transform = sk.get_bone_global_rest(sk.find_bone("Bip01 " + bone)).affine_inverse() * t; return mi
var bar: BoneAttachment3D
## A crowbar in the right hand, one of Arms' weapons by name, or nothing.
var holds := ""
func tool(what: Variant) -> void:
	var id: String = what if what is String else ("crowbar" if what else "")
	if id == holds and (bar != null) == (id != ""): return
	if bar: bar.queue_free(); bar = null
	holds = id
	if id == "": return
	bar = BoneAttachment3D.new(); bar.bone_name = "Bip01 R Hand"; sk.add_child(bar); var a: Dictionary = pose.arms.R; var f: Vector3 = (a.fdir as Vector3).normalized(); var p: Vector3 = (a.palm as Vector3); p = (p - f * p.dot(f)).normalized()
	var up := f.cross(p).normalized() # along the knuckles, thumb side
	var thumb: Vector3 = sk.get_bone_global_rest(a.ha).basis.orthonormalized().inverse() * (sk.get_bone_global_rest(sk.find_bone("Bip01 R Finger1")).origin - sk.get_bone_global_rest(sk.find_bone("Bip01 R Finger4")).origin)
	if up.dot(thumb) < 0.: up = -up
	if id != "crowbar":
		var t := Arms.build(id); bar.add_child(t); var c := 1. / maxf(.01, sk.global_transform.basis.get_scale().x if sk.is_inside_tree() else 1.)
		t.transform = Transform3D(Basis(f.cross(up), up, -f).orthonormalized().scaled(Vector3.ONE * c), (f * .085 + p * .032) * c); return
	var m: Node3D = load("res://assets/models/crowbar_01/crowbar_01.gltf").instantiate(); bar.add_child(m); var s := 1. / maxf(.01, sk.global_transform.basis.get_scale().x if sk.is_inside_tree() else 1.)
	m.transform = Transform3D(Basis(up.cross(f), up, -f if up.cross(f).cross(up).dot(-f) > 0. else f).orthonormalized().scaled(Vector3.ONE * s), (f * .085 + p * .032 + up * .19) * s)
func _head() -> Vector3: return sk.get_bone_global_rest(sk.find_bone("Bip01 Head")).origin
func _shell(k: Kit, m: Material, c: Vector3, r: Vector3, th0: float, th1: float, ph0: float, ph1: float, jit := 0.) -> void: # theta round the head (0 = face, +Z), phi from top
	var q := k.s(m); var o := q.v.size(); var A := 26; var B := 14
	for i in A + 1: for j in B + 1: var th := lerpf(th0, th1, float(i) / A); var ph := lerpf(ph0, ph1, float(j) / B); var n := Vector3(sin(ph) * sin(th), cos(ph), sin(ph) * cos(th)); var w := 1. + jit * sin(th * 9. + ph * 7.) * sin(ph * 11.); q.v.append(c + n * r * w); q.n.append((n / r).normalized()); q.c.append(Color.WHITE); q.u.append(Vector2(th, ph))
	for i in A: for j in B: var p := o + i * (B + 1) + j; q.i.append_array([p, p + B + 1, p + 1, p + 1, p + B + 1, p + B + 2])
func _cloth(c: Color) -> Material:
	var m: StandardMaterial3D = Mat.std("denim", 9., c * 2.2, 0., .8).duplicate(); m.cull_mode = BaseMaterial3D.CULL_DISABLED; m.albedo_texture = null; m.albedo_color = c; m.roughness_texture = null; m.roughness = .96; m.metallic = 0.; m.metallic_specular = .12; return m
func _bind_fix() -> Transform3D:
	var fix := Transform3D.IDENTITY; var hb := sk.find_bone("Bip01 Head") # vertices are stored in the pose the model was bound in
	if mesh.skin:
		for i in mesh.skin.get_bind_count():
			if mesh.skin.get_bind_bone(i) == hb or String(mesh.skin.get_bind_name(i)) == sk.get_bone_name(hb): fix = sk.get_bone_global_rest(hb) * mesh.skin.get_bind_pose(i)
	return fix
static var skulls := {}
## The space the head and hair really take up at rest (model space), so headwear fits every person.
func _skull() -> AABB:
	if skulls.has(key): return skulls[key]
	var h := _head(); var box := AABB(h + Vector3(0, .10, .01), Vector3.ZERO)
	var fix := _bind_fix()
	for i in mesh.mesh.get_surface_count():
		for q: Vector3 in mesh.mesh.surface_get_arrays(i)[Mesh.ARRAY_VERTEX]:
			var v := fix * q
			if v.y > h.y + .075 and absf(v.x - h.x) < .2 and absf(v.z - h.z) < .2: box = box.expand(v)
	skulls[key] = box; return box
## A worn hood: snug over the crown, open round the face with a rolled hem, gathered at the back, and a cowl that lies on the collar.
func _hood(c: Color) -> void:
	var k := Kit.new(); var m := _cloth(c); var o := _head() + Vector3(0, .078, 0); var sk_ := _skull()
	var wide := clampf((sk_.size.x * .5 + .014) / .105, .95, 1.35); var tall := clampf((sk_.end.y + .014 - o.y) / .146, .95, 1.4); var deep := clampf((o.z - sk_.position.z + .024) / .150, .9, 1.4)
	var at := func(s: float, a: float) -> Vector3: # s: face to back, a: angle from the crown down each side
		var low := smoothstep(1.1, 2.5, absf(a)); var shut := sqrt(maxf(0., 1. - pow(maxf(0., (s - .45) / .55), 2.6)))
		var w := lerpf(.092, .114, smoothstep(0., .4, s)) * lerpf(.10, 1., shut); var h := lerpf(.142, .150, smoothstep(0., .35, s)) * lerpf(.25, 1., shut) * (1. + .045 * exp(-a * a * 14.))
		var fold := .0045 * sin(a * 6. + s * 8.) * smoothstep(.15, .7, s) + .003 * sin(a * 13. - s * 17.) * low
		var up := cos(a) * (h + fold) - .012 * smoothstep(.5, 1., s); var back_z := lerpf(-.158, -.108, low) * deep
		return o + Vector3(sin(a) * (w * wide + fold) * (1. - low * .20), up * (tall if up > 0. else 1.), lerpf(lerpf(maxf(.112, sk_.end.z - o.z + .002), .070, low), back_z, s))
	_drape(k, m, at, 0., 1., -2.5, 2.5, 20, 34)
	var hem := PackedVector3Array(); for i in 25: hem.append(at.call(0., lerpf(-2.5, 2.5, i / 24.)))
	k.tube(m, hem, .0065, 6)
	var neck := _head() + Vector3(0, -.052, -.018)
	_drape(k, m, func(s: float, a: float) -> Vector3:
		var r := lerpf(1., 1.52, pow(s, .8)) + .035 * sin(a * 5. + s * 4.) * s; var back_ := maxf(0., -cos(a))
		return neck + Vector3(sin(a) * .088 * r, .035 - s * .092 + sin(s * PI) * (.010 + .018 * back_), cos(a) * .092 * r - .022 * back_ * s), 0., 1., -PI, PI, 8, 36)
	_attach("Head", k)
func _drape(k: Kit, m: Material, at: Callable, s0: float, s1: float, a0: float, a1: float, ns: int, na: int) -> void:
	var q := k.s(m); var o := q.v.size()
	for i in ns + 1: for j in na + 1:
		var s := lerpf(s0, s1, float(i) / ns); var a := lerpf(a0, a1, float(j) / na); var p: Vector3 = at.call(s, a); var ds: Vector3 = at.call(minf(s + .02, 1.), a) - at.call(maxf(s - .02, 0.), a); var da: Vector3 = at.call(s, a + .03) - at.call(s, a - .03)
		var n := ds.cross(da).normalized(); if n == Vector3.ZERO: n = Vector3.BACK * -1.
		q.v.append(p); q.n.append(n); q.c.append(Color.WHITE); q.u.append(Vector2(a, s))
	# make the normals face away from the head
	var mid := Vector3.ZERO; for i in range(o, q.v.size()): mid += q.v[i] / float(q.v.size() - o)
	var out := 0.; for i in range(o, q.v.size()): out += q.n[i].dot(q.v[i] - mid)
	if out < 0.: for i in range(o, q.v.size()): q.n[i] = -q.n[i]
	for i in ns: for j in na: var p := o + i * (na + 1) + j; k._tri(q, p, p + na + 1, p + 1, q.n[p] + q.n[p + 1]); k._tri(q, p + 1, p + na + 1, p + na + 2, q.n[p + 1] + q.n[p + na + 2])
func _hem(v: Vector3, h: Vector3) -> float: return h.y + .072 - .022 * smoothstep(.03, .08, absf(v.x - h.x))
## A bandana over nose and mouth. Made from the person's own face surface, pushed out a few millimetres, so it fits every face.
func _mask() -> void:
	var k := Kit.new(); var q := k.s(_cloth(Color(.055, .055, .065))); var h := _head(); var fix := _bind_fix()
	for i in mesh.mesh.get_surface_count():
		var arr := mesh.mesh.surface_get_arrays(i); var vs: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]; var ns: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]; var ids: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
		var have := {}
		for t in range(0, ids.size(), 3):
			var on := false
			for e in 3: # keep triangles that reach below the edge; what sticks out above it is folded down to it, for a clean hem
				var v := fix * vs[ids[t + e]]
				if v.y < _hem(v, h): on = true
			for e in 3:
				var v := fix * vs[ids[t + e]]
				if v.y > _hem(v, h) + .02 or v.y < h.y - .035 or v.z < h.z + .012 or absf(v.x - h.x) > .1: on = false; break
			if not on: continue
			for e in 3:
				var id := ids[t + e]
				if not have.has(id):
					var n := (fix.basis * ns[id]).normalized(); have[id] = q.v.size(); var at := fix * vs[id] + n * .006; at.y = minf(at.y, _hem(at, h)); q.v.append(at); q.n.append(n); q.c.append(Color.WHITE); q.u.append(Vector2.ZERO)
				q.i.append(have[id])
	if q.i.size() > 0: _attach("Head", k)
## Ribbed knit cap pulled down to the brow, with a turned-up cuff and a soft top.
func _beanie(c: Color) -> void:
	var k := Kit.new(); var b := _skull(); var mid := Vector3(b.get_center().x, _head().y + .148, b.get_center().z); var rx := b.size.x * .5 + .006; var rz := b.size.z * .5 + .006; var up := b.end.y - mid.y + .016
	_drape(k, _cloth(c), func(s: float, a: float) -> Vector3:
		var ph := s * PI * .5; var r := pow(sin(ph), .72); var rib := 1. + .012 * sin(a * 44.) * smoothstep(.25, .8, s)
		return mid + Vector3(sin(a) * rx * r * rib, cos(ph) * up + .006 * sin(a * 3. + 1.) * (1. - s), cos(a) * rz * r * rib - .012 * (1. - s)), .01, 1., -PI, PI, 12, 132)
	_drape(k, _cloth(c * .85), func(s: float, a: float) -> Vector3:
		var bulge := 1. + .035 * sin(PI * clampf(s, 0., 1.)) + .014 * sin(a * 44.)
		return mid + Vector3(sin(a) * rx * bulge, .024 - s * .052 - .010 * cos(a), cos(a) * rz * bulge), 0., 1., -PI, PI, 5, 132)
	_attach("Head", k)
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
	if extra.get("loose", false): t.loose = true
	pose.ik[s] = t
func free_arm(s: String, dt := 1.) -> void: if pose.ik.has(s): pose.ik[s].w = move_toward(pose.ik[s].w, 0., dt)
func _process(_dt: float) -> void: if umbrella and rag.is_empty(): arm("R", Vector3(.19, 1.20, -.20), 1., {"fist": .95, "dir": Vector3(-.3, 0, -1), "palm": Vector3(-1, 0, 0)})
func bone_pos(n: String) -> Vector3: return sk.global_transform * sk.get_bone_global_pose(sk.find_bone("Bip01 " + n)).origin

func ragdoll(vel: Vector3, impulse := Vector3.ZERO, at_bone := "Spine2") -> void:
	if not rag.is_empty(): return
	ap.pause(); pose.ik.clear(); pose.sit = 0.; var by := {}; if umbrella: var u := umbrella; umbrella = null; u.reparent(get_tree().current_scene); var tw := u.create_tween(); tw.tween_property(u, "position", u.position + vel * .12 + Vector3(.6, -1.4, .2), .8).set_ease(Tween.EASE_IN); tw.parallel().tween_property(u, "rotation", Vector3(2.4, .5, .9), .8); tw.tween_interval(20); tw.tween_callback(u.queue_free)
	for r in RAG:
		var b := sk.find_bone("Bip01 " + r[0]); var rb := RigidBody3D.new(); rb.mass = r[4]; rb.collision_layer = 16; rb.collision_mask = 1 | 2 | 16; rb.linear_damp = .25; rb.angular_damp = 2.2; var pm := PhysicsMaterial.new(); pm.friction = .9; rb.physics_material_override = pm; var cs := CollisionShape3D.new(); var cp := CapsuleShape3D.new(); cp.radius = r[2]; cp.height = maxf(r[3], r[2] * 2.02); cs.shape = cp; cs.rotation.z = PI / 2; cs.position.x = r[3] * .45 if r[0] not in ["Pelvis"] else 0.; rb.add_child(cs)
		get_tree().current_scene.add_child(rb); rb.global_transform = (sk.global_transform * sk.get_bone_global_pose(b)).orthonormalized(); rb.reset_physics_interpolation(); rb.linear_velocity = vel; by[r[0]] = rb; rag.append(rb); pose.bodies[b] = rb
		if r[1] != "":
			var j: Joint3D
			if r[0].contains("Calf") or r[0].contains("Forearm"): var h := HingeJoint3D.new(); h.set_flag(HingeJoint3D.FLAG_USE_LIMIT, true); h.set_param(HingeJoint3D.PARAM_LIMIT_LOWER, -.05); h.set_param(HingeJoint3D.PARAM_LIMIT_UPPER, 2.1); j = h
			else: var c := ConeTwistJoint3D.new(); c.swing_span = .8 if r[0] in ["Head", "Spine2"] else 1.15; c.twist_span = .5; j = c
			rb.add_child(j); j.node_a = j.get_path_to(by[r[1]]); j.node_b = j.get_path_to(rb)
	for i in rag.size(): # it meets other people, but not itself
		for k in i: rag[i].add_collision_exception_with(rag[k])
	if by.has(at_bone): by[at_bone].apply_central_impulse(impulse)
## Hands that are doing something else on a motorcycle: swinging, reaching.
var busy := {}
func busy_hand(s: String) -> bool: return busy.get(s, false)
func pelvis_at() -> Vector3: return root.transform * (sk.transform * sk.get_bone_global_pose(sk.find_bone("Bip01 Pelvis")).origin)
## Sits this person in a car's driver seat (sx = 1 for the passenger side).
func sit_in(v: Vehicle, sx := -1.) -> void:
	if v is Bike: (v as Bike).take_on(self, 0 if sx < 0. else 1); return
	if sx >= 5.: _on_the_bed(v, int(sx)); return
	play("sit", .6, 0.); ap.advance(0.); pose.sit = 1.; pose.lean = Vector3(-.16, 0, 0); rotation = Vector3.ZERO
	var hip := root.transform * (sk.transform * sk.get_bone_global_pose(sk.find_bone("Bip01 Pelvis")).origin) if sk.get_parent() == root else to_local(bone_pos("Pelvis"))
	if absf(sx) >= 2.: # 2 and 3: in the back, left and right; 4: between them
		var deep: float = v.d.bench[1] if v.d.has("bench") else (float(v.d.hold[2]) + .75 if v.d.has("hold") else float(v.d.driver[2]) + .8); var up: float = float(v.d.driver[1]) + .05 if v.d.has("bench") else (float(v.d.hold[1]) + .12 if v.d.has("hold") else float(v.d.driver[1]))
		var x: float = [-.36, .36, 0.][int(absf(sx)) - 2] * (1. if v.d.half_width > .8 else .9)
		position = Vector3(x, up, deep - .02) - hip; var top := (root.transform * (sk.transform * sk.get_bone_global_pose(sk.find_bone("Bip01 Head")).origin)).y + position.y + .20 if sk.get_parent() == root else 0.
		position.y -= maxf(0., top - float(v.d.height) + .07); return
	var seat: Array = v.d.driver; position = Vector3(absf(seat[0]) * sx, seat[1] - .02, seat[2] + .06) - hip
	var crown := (root.transform * (sk.transform * sk.get_bone_global_pose(sk.find_bone("Bip01 Head")).origin)).y + position.y + .20 if sk.get_parent() == root else 0.
	position.y -= maxf(0., crown - float(v.d.height) + .07)

## With his back against the cab and his legs out on the boards.
func _on_the_bed(v: Vehicle, no: int) -> void:
	play("sit", .6, 0.); ap.advance(0.); pose.sit = 1.; pose.lean = Vector3(-.22, 0, 0); rotation = Vector3(0, PI, 0)
	var hip := root.transform * (sk.transform * sk.get_bone_global_pose(sk.find_bone("Bip01 Pelvis")).origin) if sk.get_parent() == root else to_local(bone_pos("Pelvis"))
	position = Mates.seat_at(v, no) - Basis(Vector3.UP, PI) * hip

## Hands on the wheel, following the steering; or fumbling under the column while hot-wiring.
func drive_pose(v: Vehicle, wiring := false) -> void:
	if v is Bike: return # it poses whoever sits on it
	var c: Array = v.d.steering; var hub := Vector3(c[0], c[1], c[2]) - position; var tilt := Basis(Vector3.RIGHT, -.42); var turn := clampf(v.visual.steering.rotation.z, -1.15, 1.15)
	for s: String in ["L", "R"]:
		var o := 1. if s == "R" else -1.; var a := (.42 if o > 0 else PI - .42) + turn; var r := .185
		var p := hub + tilt * Vector3(cos(a) * r, sin(a) * r, .035); var tan := tilt * Vector3(-sin(a) * o, cos(a) * o, -.25)
		if wiring: var t := Time.get_ticks_msec() * .001; p = hub + Vector3(o * .07 + sin(t * 9. + o) * .012, -.20 + sin(t * 13.) * .01, .03); tan = Vector3(-o * .5, .3, -1)
		arm(s, p, 1., {"fist": .82, "dir": tan, "palm": tilt * Vector3(-o * .35, 0, -1), "pole": Vector3(o * .55, -1., .35)})
	pose.head_look = Vector2(0, v.steer_now * .5)

## Rope at the wrists and ankles, and a cloth over the mouth.
var ropes: Array[Node3D] = []
func plain() -> void: # the uniform is gone, and what is under it is pale
	for i in mesh.mesh.get_surface_count():
		if String(mesh.mesh.surface_get_material(i).resource_name).contains("body"): var m: ShaderMaterial = mesh.get_surface_override_material(i).duplicate(); m.set_shader_parameter("tint", Color(3.2, 3.0, 2.7)); mesh.set_surface_override_material(i, m)

func bind(on: bool, steel := false) -> void:
	if on == not ropes.is_empty(): return
	if not on:
		for r in ropes: if is_instance_valid(r): r.queue_free()
		ropes.clear(); return
	var mat := Mat.surf("denim", 3., Color(.52, .44, .30), {"expose": 0.})
	if steel: mat = Props.steel(Color(.72, .73, .76))
	for e: Array in [["L Forearm", "L Hand", .046, .90], ["R Forearm", "R Hand", .046, .90], ["L Calf", "L Foot", .078, .80], ["R Calf", "R Foot", .078, .80]].slice(0, 2 if steel else 4):
		var a := sk.get_bone_global_rest(sk.find_bone("Bip01 " + e[0])).origin; var b := sk.get_bone_global_rest(sk.find_bone("Bip01 " + e[1])).origin; var d := (b - a).normalized(); var x := d.cross(Vector3.UP if absf(d.y) < .9 else Vector3.RIGHT).normalized(); var z := x.cross(d); var k := Kit.new()
		var line := PackedVector3Array(); for i in 37: var t := TAU * i / 12.; line.append(a.lerp(b, e[3]) + (x * cos(t) + z * sin(t)) * float(e[2]) + d * (i / 36. - .5) * .055)
		k.tube(mat, line, .0085, 6); ropes.append(_attach(e[0], k).get_parent())
	var k := Kit.new(); var h := _head(); var m := _cloth(Color(.40, .36, .30)); var ring := PackedVector3Array()
	for i in 25: var t := TAU * i / 24.; ring.append(Vector3(h.x + sin(t) * _skull().size.x * .44, h.y + .035 - .02 * (1. - cos(t)), _skull().get_center().z + cos(t) * _skull().size.z * .47))
	k.tube(m, ring, .017, 8); ropes.append(_attach("Head", k).get_parent())
## Laid down awake, on a bed: the pose is fixed to a node, without anything limp in it.
func lie(on: Node3D, places: Dictionary) -> void:
	ap.pause(); pose.ik.clear(); pose.sit = 0.; pose.lean = Vector3.ZERO; pose.frame = on; pose.in_frame = places
func rag_pos() -> Vector3: return rag[0].global_position if not rag.is_empty() else global_position
## Fixes a limp body to something that moves: bodies rest, and what is seen follows the pose given each frame.
func attach(to: Node3D) -> void:
	for r in rag: r.freeze_mode = RigidBody3D.FREEZE_MODE_STATIC; r.freeze = true; r.collision_layer = 0; r.collision_mask = 0
	pose.frame = to
## Where the parts are now, in the space of a node.
func parts_in(t: Transform3D) -> Dictionary:
	var out := {}; var held := is_instance_valid(pose.frame) and not pose.in_frame.is_empty(); var inv := t.affine_inverse()
	for b in pose.bodies: out[b] = inv * (pose.where_frame() * (pose.in_frame[b] as Transform3D) if held else (pose.bodies[b] as Node3D).global_transform)
	return out
## Let go: an ordinary limp body again, from where it is seen.
func release(vel: Vector3) -> void:
	var at := parts_in(Transform3D.IDENTITY); pose.frame = null; pose.in_frame = {}
	for b in at: var r: RigidBody3D = pose.bodies[b]; r.global_transform = at[b]; r.reset_physics_interpolation(); r.collision_layer = 16; r.collision_mask = 1 | 2 | 16; r.freeze = false; r.sleeping = false; r.linear_velocity = vel; r.angular_velocity = Vector3.ZERO
## Where the hips are now, limp or held.
func lying_or(at: Vector3) -> Vector3: return pose.where_frame() * (pose.in_frame.values()[0] as Transform3D).origin if is_instance_valid(pose.frame) and not pose.in_frame.is_empty() else (rag[0].global_position if not rag.is_empty() else at)
## Awake again: the limp parts go and the animations take over.
func on_feet() -> void:
	for r in rag: if is_instance_valid(r): r.queue_free()
	rag.clear(); pose.bodies.clear(); pose.frame = null; pose.in_frame = {}; pose.ik.clear(); pose.sit = 0.; pose.lean = Vector3.ZERO; cur = ""; ap.play("idle")
func settle() -> void: for r in rag: if is_instance_valid(r): r.freeze = true
## Moving again after having come to rest.
func loosen() -> void:
	for r in rag: if is_instance_valid(r): r.freeze = false; r.sleeping = false
func still() -> bool: return not rag.is_empty() and is_instance_valid(rag[0]) and rag[0].freeze
func speed() -> float: return rag.reduce(func(m: float, r: RigidBody3D) -> float: return maxf(m, r.linear_velocity.length()), 0.)
## How somebody lies, in numbers: seven for each part. And back into exactly that, at rest.
func lying() -> PackedFloat32Array:
	var out := PackedFloat32Array()
	for r in rag:
		var o := r.global_position; var q := r.global_basis.get_rotation_quaternion()
		for f: float in [o.x, o.y, o.z, q.x, q.y, q.z, q.w]: out.append(snappedf(f, .001))
	return out
func lie_as(n: PackedFloat32Array) -> void:
	if n.size() != rag.size() * 7: return
	for i in rag.size():
		var k := i * 7
		rag[i].global_transform = Transform3D(Basis(Quaternion(n[k + 3], n[k + 4], n[k + 5], n[k + 6]).normalized()), Vector3(n[k], n[k + 1], n[k + 2])); rag[i].linear_velocity = Vector3.ZERO; rag[i].reset_physics_interpolation()
	settle()
func _exit_tree() -> void: for r in rag: if is_instance_valid(r): r.queue_free()
