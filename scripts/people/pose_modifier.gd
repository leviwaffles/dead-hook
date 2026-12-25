class_name PoseModifier extends SkeletonModifier3D
## Procedural layer over the mocap: arm IK to targets, fists, spine lean, head aim, sitting, and the ragdoll read-back.
var arms := {"L": {}, "R": {}}; var ik := {}  # side -> {pos: Vector3 (skeleton space), w, dir, palm, fist, pole}
var lean := Vector3.ZERO; var twist := 0.; var hide_head := false; var bodies := {}; var head_look := Vector2.ZERO; var bones := {}; var sit := 0.; var crouch := 0.; var head_at := Vector3.ZERO
var frame: Node3D; var in_frame := {}  # held by someone or lying in a vehicle: what they are fixed to, and bone -> place there
var stand := 0.; var hips := Vector3.ZERO; var hip_turn := 0.; var legs := {}  # a fighting stance: weight, pelvis shift and turn, side -> {at (on the floor), w, turn, heel}
func where_frame() -> Transform3D: return frame.get_global_transform_interpolated() if frame.is_physics_interpolated_and_enabled() else frame.global_transform
func prepare(sk: Skeleton3D) -> void:
	for s in ["L", "R"]:
		var a := {}; for n in [["cl", "Clavicle"], ["up", "UpperArm"], ["fo", "Forearm"], ["ha", "Hand"]]: a[n[0]] = sk.find_bone("Bip01 %s %s" % [s, n[1]])
		a.l1 = sk.get_bone_global_rest(a.up).origin.distance_to(sk.get_bone_global_rest(a.fo).origin); a.l2 = sk.get_bone_global_rest(a.fo).origin.distance_to(sk.get_bone_global_rest(a.ha).origin); var hr := sk.get_bone_global_rest(a.ha).basis.orthonormalized(); var mid := sk.get_bone_global_rest(sk.find_bone("Bip01 %s Finger2" % s)).origin; a.fdir = (hr.inverse() * (mid - sk.get_bone_global_rest(a.ha).origin)).normalized()
		var f1 := sk.get_bone_global_rest(sk.find_bone("Bip01 %s Finger1" % s)).origin; var f4 := sk.get_bone_global_rest(sk.find_bone("Bip01 %s Finger4" % s)).origin; var fd := hr * (a.fdir as Vector3); var pn := (f1 - f4).cross(fd).normalized(); if s == "L": pn = -pn
		if pn.y > 0.2: pn = -pn
		a.palm = (hr.inverse() * pn).normalized(); a.fingers = []
		for f in range(0, 5): for k in 3: var b := sk.find_bone("Bip01 %s Finger%d%s" % [s, f, "" if k == 0 else str(k)]); if b >= 0: var td := (f1 - f4).normalized(); var ax := fd.cross(pn).normalized() if f > 0 else (td.cross(pn).normalized() if k == 0 else td.cross(fd).normalized()); a.fingers.append([b, sk.get_bone_global_rest(b).basis.orthonormalized().inverse() * ax, f, k])
		arms[s] = a
	for n in ["Pelvis", "Spine", "Spine1", "Spine2", "Neck", "Head", "L Thigh", "L Calf", "L Foot", "R Thigh", "R Calf", "R Foot"]: bones[n] = sk.find_bone("Bip01 " + n)
	for s: String in ["L", "R"]: var r := sk.get_bone_global_rest(bones[s + " Foot"]); ankle = r.origin.y; foot_rest[s] = r.basis.orthonormalized()
func _rot(sk: Skeleton3D, b: int, q: Quaternion) -> void: var g := sk.get_bone_global_pose(b); g.basis = Basis(q) * g.basis; sk.set_bone_global_pose(b, g)
func _process_modification() -> void:
	var sk := get_skeleton(); if sk == null or arms.L.is_empty(): return
	if not bodies.is_empty() or is_instance_valid(frame):
		var inv := sk.global_transform.affine_inverse()
		if is_instance_valid(frame) and not in_frame.is_empty():
			var at := inv * where_frame(); for b in in_frame: sk.set_bone_global_pose(b, at * (in_frame[b] as Transform3D))
			return
		for b in bodies: if is_instance_valid(bodies[b]): sk.set_bone_global_pose(b, inv * (bodies[b] as Node3D).get_global_transform_interpolated())
		return
	if sit > 0.: _sit(sk); if not pegs.is_empty(): _ride(sk)
	elif stand > 0.: _stand(sk)
	if lean != Vector3.ZERO or twist != 0.: for n in ["Spine", "Spine1", "Spine2"]: _rot(sk, bones[n], Quaternion.from_euler(Vector3(lean.x, lean.y + twist, lean.z) / 3.))
	if head_look != Vector2.ZERO: _rot(sk, bones.Neck, Quaternion.from_euler(Vector3(head_look.x, head_look.y, 0) * .4)); _rot(sk, bones.Head, Quaternion.from_euler(Vector3(head_look.x, head_look.y, 0) * .6))
	for s in ik: if ik[s].get("w", 0.) > .001: _arm(sk, arms[s], ik[s], s)
	head_at = sk.global_transform * sk.get_bone_global_pose(bones.Head).origin
	if hide_head: sk.set_bone_pose_scale(bones.Head, Vector3.ONE * .001)
## Shifts and turns the pelvis with everything above it, then reaches for the ground again with both legs.
func _stand(sk: Skeleton3D) -> void:
	var feet := {}
	for s: String in ["L", "R"]: feet[s] = sk.get_bone_global_pose(bones[s + " Foot"])
	var g := sk.get_bone_global_pose(bones.Pelvis); g.origin += hips; g.basis = Basis(Vector3.UP, hip_turn) * g.basis; sk.set_bone_global_pose(bones.Pelvis, g)
	for s: String in ["L", "R"]:
		var f: Transform3D = feet[s]; var goal := f.origin; var turn := 0.; var heel := 0.; var flat := f.basis
		if legs.has(s):
			var l: Dictionary = legs[s]; var w: float = l.w; heel = l.heel * w; turn = l.turn * w; var at: Vector3 = l.at
			goal = goal.lerp(Vector3(at.x, ankle + at.y, at.z), w); goal.y += sin(minf(heel, 1.)) * .13; goal.z += (1. - cos(minf(heel, 1.))) * .10
			flat = Basis(f.basis.orthonormalized().get_rotation_quaternion().slerp((foot_rest[s] as Basis).get_rotation_quaternion(), w))
		_leg(sk, s, goal, turn)
		var b := sk.get_bone_global_pose(bones[s + " Foot"]); b.basis = Basis(Vector3.UP, turn) * Basis(Vector3.RIGHT, heel) * flat; sk.set_bone_global_pose(bones[s + " Foot"], b)
var ankle := .09; var foot_rest := {}
func _leg(sk: Skeleton3D, s: String, goal: Vector3, turn: float) -> void:
	var th: int = bones[s + " Thigh"]; var ca: int = bones[s + " Calf"]; var fo: int = bones[s + " Foot"]
	var a := sk.get_bone_global_pose(th).origin; var b := sk.get_bone_global_pose(ca).origin; var c := sk.get_bone_global_pose(fo).origin; var l1 := a.distance_to(b); var l2 := b.distance_to(c)
	var v := goal - a; var len := clampf(v.length(), .2, l1 + l2 - .006); var dir := v.normalized(); goal = a + dir * len
	var pole := Vector3(signf(a.x) * .10, 0, 1.).rotated(Vector3.UP, turn * .7 + hip_turn * .2); pole = (pole - dir * pole.dot(dir)).normalized(); var cosa := clampf((l1 * l1 + len * len - l2 * l2) / (2. * l1 * len), -1., 1.); var knee := a + dir * cosa * l1 + pole * sqrt(1. - cosa * cosa) * l1
	_rot(sk, th, Quaternion((b - a).normalized(), (knee - a).normalized())); b = sk.get_bone_global_pose(ca).origin; c = sk.get_bone_global_pose(fo).origin; _rot(sk, ca, Quaternion((c - b).normalized(), (goal - b).normalized()))
## On a motorcycle: both feet where they belong, knees along the tank.
var pegs := {} # side -> where the ankle goes, in skeleton space
func _ride(sk: Skeleton3D) -> void:
	for s: String in pegs:
		_leg(sk, s, pegs[s], 0.)
		var b := sk.get_bone_global_pose(bones[s + " Foot"]); b.basis = Basis(Vector3.RIGHT, .12) * (foot_rest[s] as Basis); sk.set_bone_global_pose(bones[s + " Foot"], b)
func _sit(sk: Skeleton3D) -> void:
	for s in ["L", "R"]:
		var sx := 1. if sk.get_bone_global_pose(bones[s + " Thigh"]).origin.x > 0 else -1.; _aim(sk, bones[s + " Thigh"], bones[s + " Calf"], Vector3(sx * .16, -.12, 1.), sit); _aim(sk, bones[s + " Calf"], bones[s + " Foot"], Vector3(0, -.86, .5), sit)
func _aim(sk: Skeleton3D, b: int, c: int, dir: Vector3, w: float) -> void:
	var a := sk.get_bone_global_pose(b); var cur := (sk.get_bone_global_pose(c).origin - a.origin).normalized(); _rot(sk, b, Quaternion.IDENTITY.slerp(Quaternion(cur, dir.normalized()), w))
func _arm(sk: Skeleton3D, a: Dictionary, t: Dictionary, s: String) -> void:
	if t.get("loose", false): # his own hands, seen from his own eyes: the shoulder gives, so that they stay where they are held whatever the walk does to the body
		var g := sk.get_bone_global_pose(a.up); var to: Vector3 = (t.pos as Vector3) - g.origin; var over: float = to.length() - (a.l1 + a.l2) * .95
		if over > 0.: g.origin += to.normalized() * over * float(t.w); sk.set_bone_global_pose(a.up, g)
	var w: float = t.w; var sh := sk.get_bone_global_pose(a.up).origin; var el := sk.get_bone_global_pose(a.fo).origin; var ha := sk.get_bone_global_pose(a.ha).origin; var goal: Vector3 = ha.lerp(t.pos, w); var v := goal - sh; var L: float = clampf(v.length(), .08, a.l1 + a.l2 - .004); var dir := v.normalized(); goal = sh + dir * L
	var pole: Vector3 = t.get("pole", Vector3(-.5 if s == "R" else .5, -1., -.35)); pole = (pole - dir * pole.dot(dir)).normalized(); var ca: float = clampf((a.l1 * a.l1 + L * L - a.l2 * a.l2) / (2. * a.l1 * L), -1, 1); var e2: Vector3 = sh + dir * ca * a.l1 + pole * sqrt(1. - ca * ca) * a.l1; e2 = sh + (el - sh).normalized().slerp((e2 - sh).normalized(), w) * a.l1
	_rot(sk, a.up, Quaternion((el - sh).normalized(), (e2 - sh).normalized())); el = sk.get_bone_global_pose(a.fo).origin; ha = sk.get_bone_global_pose(a.ha).origin; _rot(sk, a.fo, Quaternion((ha - el).normalized(), (goal - el).normalized()))
	if t.has("dir"):
		var g := sk.get_bone_global_pose(a.ha); var fd: Vector3 = t.dir.normalized(); var pn: Vector3 = t.palm; pn = (pn - fd * pn.dot(fd)).normalized(); var want := Basis(fd, pn, fd.cross(pn)); var lf: Vector3 = a.fdir; var lp: Vector3 = a.palm; lp = (lp - lf * lp.dot(lf)).normalized(); var loc := Basis(lf, lp, lf.cross(lp)); var q := (want * loc.inverse()).orthonormalized().get_rotation_quaternion(); g.basis = Basis(g.basis.orthonormalized().get_rotation_quaternion().slerp(q, w)); sk.set_bone_global_pose(a.ha, g)
	var fist: float = t.get("fist", 0.) * w
	if fist > 0.: for f in a.fingers: var amt: float = ([.75, .45, .75][f[3]] if f[2] == 0 else [1.35, 1.6, 1.0][f[3]]) * fist; sk.set_bone_pose_rotation(f[0], sk.get_bone_rest(f[0]).basis.get_rotation_quaternion() * Quaternion((f[1] as Vector3).normalized(), amt))
