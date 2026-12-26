class_name DogBody extends Node3D
## The dog to look at: a skinned body that is posed by numbers. Every way of standing is a set of them, one flows into the next, and the feet are put
## where they belong afterwards. Nothing here knows why he does what he does; that is up to Mutt.
const LEGS := ["L", "R"]
const LAYERS := 7
const STAND := {"y": 0.0, "z": 0.0, "pitch": 0.0, "roll": 0.0, "side": 0.0, "bend": 0.0, "chest": 0.0, "twist": 0.0, "neck": 0.0, "nod": 0.0, "turn": 0.0, "tilt": 0.0, "jaw": 0.0, "ears": 0.0, "tail": 0.0, "curl": 0.0, "heel": 0.0, "tuck": 0.0,
	"fx": 0.0, "fy": 0.0, "fz": 0.0, "hx": 0.0, "hy": 0.0, "hz": 0.0}
## y, z: where the hips are against standing. pitch: nose up. bend, chest: the back and the chest on top of that. neck, nod: down the neck and at the
## head. heel: how flat the hind foot lies. tuck: the wrists fold under. fx.. where the front feet go, hx.. the hind ones; x is outwards.
const POSES := {
	"stand": {},
	"sit": {"y": -0.285, "z": 0.05, "pitch": 0.86, "bend": -0.10, "chest": -0.02, "neck": -0.42, "nod": -0.26, "tail": 0.74, "curl": 0.12, "heel": 1.0, "fz": 0.115, "hx": 0.035, "hz": -0.125, "fx": -0.012},
	"lie": {"y": -0.318, "z": 0.02, "pitch": -0.03, "bend": 0.04, "chest": 0.06, "neck": 0.10, "nod": -0.10, "tail": -0.32, "curl": 0.12, "heel": 1.0, "fz": -0.215, "hx": 0.075, "hz": -0.055, "fx": 0.008},
	"rest": {"y": -0.320, "z": 0.02, "pitch": -0.03, "bend": -0.03, "chest": -0.03, "neck": -1.36, "nod": 1.22, "turn": 0.12, "tail": -0.32, "curl": 0.10, "heel": 1.0, "fz": -0.215, "hx": 0.075, "hz": -0.055, "fx": 0.02, "ears": -0.45},
	"back": {"y": -0.375, "roll": 2.86, "pitch": 0.0, "bend": 0.10, "chest": 0.05, "neck": -1.22, "nod": 0.86, "turn": 0.30, "tail": 0.15, "curl": -0.10, "jaw": 0.16, "ears": -0.7, "heel": 0.0, "tuck": 1.0},
	"sniff": {"pitch": -0.17, "bend": -0.05, "chest": -0.16, "neck": -1.30, "nod": 0.62, "tail": 0.30, "ears": 0.15, "y": -0.01, "fz": -0.055},
	"eat": {"pitch": -0.18, "bend": -0.05, "chest": -0.16, "neck": -1.28, "nod": 0.40, "tail": 0.15, "ears": -0.15, "y": -0.01, "fz": -0.055},
	"dig": {"y": 0.0, "pitch": -0.20, "chest": -0.16, "neck": -0.95, "nod": 0.40, "tail": 0.35, "fz": -0.10},
	"alert": {"neck": 0.16, "nod": -0.12, "ears": 0.5, "tail": 0.55, "curl": 0.16},
	"growl": {"y": -0.03, "chest": -0.05, "neck": -0.50, "nod": 0.22, "ears": -0.6, "tail": 0.05, "jaw": 0.10, "fz": -0.03},
	"hold": {"y": -0.055, "z": 0.04, "pitch": -0.10, "chest": -0.03, "neck": -0.55, "nod": 0.42, "ears": -0.7, "tail": 0.15, "fz": -0.09, "hz": 0.02, "jaw": 0.05},
	"sad": {"neck": -0.62, "nod": 0.12, "ears": -0.8, "tail": -0.75, "curl": -0.12},
	"wind": {"neck": 0.10, "nod": -0.04, "ears": -1.0, "jaw": 0.30, "tail": 0.0},
	"beg": {"y": -0.285, "z": 0.05, "pitch": 0.86, "bend": -0.10, "neck": -0.12, "nod": -0.12, "tail": 0.74, "curl": 0.12, "heel": 1.0, "fz": 0.115, "hx": 0.035, "hz": -0.125, "tilt": 0.36, "ears": 0.3, "fx": -0.012},
}
## Feet on the ground: for how much of a round, when each one's turn is (LF, RF, LH, RH), how far a round takes him, how high the feet come.
const GAITS := {"walk": [0.64, [0.25, 0.75, 0.0, 0.5], 0.66, 0.055], "trot": [0.48, [0.0, 0.5, 0.5, 0.0], 0.98, 0.075], "run": [0.30, [0.50, 0.62, 0.0, 0.12], 2.05, 0.115]}
static var shared: Array = []              # the layers of fur, the others
var sk: Skeleton3D
var skin: MeshInstance3D
var band: MeshInstance3D
var bone := {}
var at := {}                               # where the bones rest
var now := STAND.duplicate()
var pose := "stand"
var over := {}                             # changes to the pose, by whoever wants them: {"turn": 0.3}
var rate := 5.0
var speed := 0.0                           # m/s over the ground
var slope := 0.0                           # nose up on a stair
var turning := 0.0
var phase := 0.0
var step_w := 0.0                          # how much of the gait there is
var wag := 0.0                             # how glad the tail is, 0 to 1
var look := Vector3.INF                    # what he looks at, in the world
var looked := Vector2.ZERO
var act := ""                              # scratch, shake, yawn, bark, chew, sniffing, lick, roll
var act_t := 0.0
var act_long := 1.0
var clock := 0.0
var wet := 0.5
var pant := 0.0
var fur_on := true
var globals := {}


func _init() -> void:
	var scene: Node3D = (load("res://assets/dog/dog.glb") as PackedScene).instantiate()
	add_child(scene)
	sk = scene.find_children("*", "Skeleton3D", true, false)[0]
	for m: MeshInstance3D in scene.find_children("*", "MeshInstance3D", true, false):
		if String(m.name).begins_with("dog"):
			skin = m
		else:
			band = m
		m.extra_cull_margin = 0.6
		m.visibility_range_end = 90.0
	for i in sk.get_bone_count():
		var n := sk.get_bone_name(i)
		bone[n] = i
		at[n] = sk.get_bone_global_rest(i).origin
	_paint()
	collar(-1)
	pose_now()


func _paint() -> void:
	if shared.is_empty():
		var sh: Shader = load("res://shaders/fur.gdshader")
		var last: ShaderMaterial = null
		for i in range(LAYERS, -1, -1):
			var m := ShaderMaterial.new()
			m.shader = sh
			m.set_shader_parameter("layer", float(i) / LAYERS)
			m.next_pass = last
			last = m
		var plain := ShaderMaterial.new()
		plain.shader = sh
		plain.set_shader_parameter("near", 0.0)
		var eye := StandardMaterial3D.new()
		eye.albedo_color = Color(0.045, 0.020, 0.010)
		eye.roughness = 0.06
		eye.metallic_specular = 0.8
		eye.clearcoat_enabled = true
		var tongue := StandardMaterial3D.new()
		tongue.albedo_color = Color(0.62, 0.30, 0.31)
		tongue.roughness = 0.30
		var tooth := StandardMaterial3D.new()
		tooth.albedo_color = Color(0.80, 0.77, 0.68)
		tooth.roughness = 0.25
		var strap := StandardMaterial3D.new()
		strap.roughness = 0.5
		strap.cull_mode = BaseMaterial3D.CULL_DISABLED
		var tag := StandardMaterial3D.new()
		tag.albedo_color = Color(0.70, 0.58, 0.30)
		tag.metallic = 0.9
		tag.roughness = 0.3
		shared = [last, plain, eye, tongue, tooth, strap, tag]
	for i in skin.mesh.get_surface_count():
		skin.set_surface_override_material(i, shared[[0, 2, 3, 4][i]])
	for i in 2:
		band.set_surface_override_material(i, shared[5 + i])


const COLLARS := [["Red", Color(0.42, 0.03, 0.03)], ["Blue", Color(0.03, 0.07, 0.35)], ["Black, with studs of his own making", Color(0.02, 0.02, 0.022)], ["Yellow, tow-truck yellow", Color(0.75, 0.45, 0.03)]]
func collar(i: int) -> void:
	band.visible = i >= 0
	if i >= 0:
		(shared[5] as StandardMaterial3D).albedo_color = COLLARS[i % COLLARS.size()][1]


func do(what: String, long: float) -> void:
	act = what
	act_t = 0.0
	act_long = long


func busy() -> bool:
	return act != ""


# ---------------------------------------------------------------- every frame

func _process(dt: float) -> void:
	if not is_visible_in_tree():
		return
	var cam := get_viewport().get_camera_3d()
	if cam:
		var far := cam.global_position.distance_to(global_position)
		var on := far < (12.0 if fur_on else 10.0)
		if on != fur_on:
			fur_on = on
			skin.set_surface_override_material(0, shared[0 if on else 1])
		if far > 90.0:
			return
	advance(dt)


func advance(dt: float) -> void:
	clock += dt
	if act != "":
		act_t += dt
		if act_t >= act_long:
			act = ""
	var goal: Dictionary = POSES[pose]
	var f := 1.0 - exp(-rate * dt)
	for q: String in STAND:
		now[q] = lerpf(now[q], float(goal.get(q, 0.0)) + float(over.get(q, 0.0)), f)
	step_w = move_toward(step_w, 1.0 if absf(speed) > 0.12 or absf(turning) > 0.6 else 0.0, dt * 6.0)
	var g := gait()
	phase = fposmod(phase + maxf(absf(speed), absf(turning) * 0.22) / float(GAITS[g][2]) * dt * signf(speed if absf(speed) > 0.05 else 1.0), 1.0)
	# towards what he looks at, as far as a neck goes
	var want := Vector2.ZERO
	if look != Vector3.INF and absf(float(now.roll)) < 0.8:
		var l := global_transform.affine_inverse() * look - Vector3(0, 0.62 + float(now.y) * 0.3, -0.30)
		if l.z < 0.25:
			want = Vector2(clampf(atan2(-l.x, -l.z), -1.25, 1.25), clampf(atan2(l.y, Vector2(l.x, l.z).length()), -0.6, 0.7))
	looked = looked.lerp(want, 1.0 - exp(-7.0 * dt))
	pose_now()


func gait() -> String:
	return "run" if absf(speed) > 3.6 else "trot" if absf(speed) > 1.5 else "walk"


func _turn(b: String, r: Basis) -> void:
	sk.set_bone_pose_rotation(bone[b], r.get_rotation_quaternion())


## Puts every bone where the numbers say. Down the back first, then the feet, which look for the ground themselves.
func pose_now() -> void:
	var n := now
	var g := gait()
	var w := step_w
	var a := phase * TAU
	var up := 0.0
	var flex := 0.0
	var sway := 0.0
	if g == "run":
		up = sin(a + 0.9) * 0.035 * w
		flex = sin(a + 0.5) * 0.24 * w
	else:
		up = cos(a * 2.0) * (0.010 if g == "trot" else 0.006) * w
		sway = sin(a) * 0.05 * w
	var breath := sin(clock * (2.0 if pant < 0.1 else 9.0)) * (0.006 if pant < 0.1 else 0.010)
	var twist := 0.0                       # shaking the water off runs from the head to the tail
	var flap := 0.0
	var jaw := float(n.jaw) + pant * (0.30 + 0.05 * sin(clock * 9.0))
	var nod := float(n.nod)
	var neck := float(n.neck)
	var tilt := float(n.tilt)
	var turn := float(n.turn)
	var paw := Vector3.ZERO                # the right hind foot, on its own
	var paw_w := 0.0
	var dig := 0.0
	var e := smoothstep(0.0, 0.18, act_t) * smoothstep(0.0, 0.22, act_long - act_t) if act != "" else 0.0
	match act:
		"shake":
			twist = sin(clock * 34.0) * 0.42 * e
			flap = sin(clock * 34.0 + 1.0) * 1.1 * e
			neck -= 0.35 * e
		"scratch":
			paw_w = e
			var k := sin(clock * 31.0)
			paw = Vector3(0.105, 0.36 + k * 0.022, -0.115 + k * 0.03)
			tilt -= 0.55 * e
			turn -= 0.45 * e
			neck -= 0.25 * e
		"yawn":
			var o := sin(clampf(act_t / act_long, 0.0, 1.0) * PI)
			jaw += 0.95 * o
			nod += 0.38 * o
			flap = 0.0
			tilt += 0.10 * o
		"bark":
			var o := maxf(0.0, sin(act_t * TAU / 0.36)) * e
			jaw += 0.55 * o
			nod += 0.20 * o
			neck += 0.12 * o
			up += 0.012 * o
		"chew":
			jaw += (0.5 + 0.5 * sin(clock * 15.0)) * 0.24 * e
			nod += sin(clock * 7.5) * 0.06 * e
		"sniffing":
			nod += sin(clock * 13.0) * 0.03 * e
			turn += sin(clock * 1.9) * 0.35 * e
		"lick":
			jaw += (0.5 + 0.5 * sin(clock * 11.0)) * 0.22 * e
			nod += sin(clock * 5.5) * 0.10 * e
		"dig":
			dig = e
		"pull":
			neck += sin(clock * 17.0) * 0.10 * e
			turn += sin(clock * 12.0) * 0.22 * e
	# the back
	var root := Basis(Vector3.RIGHT, slope)
	sk.set_bone_pose_rotation(bone.root, Quaternion.IDENTITY)
	var hips := Basis(Vector3.BACK, float(n.roll)) * Basis(Vector3.RIGHT, float(n.pitch) + slope - flex * 0.55) * Basis(Vector3.BACK, sway - twist * 0.5)
	var hip_at: Vector3 = root * ((at.hips as Vector3) + Vector3(float(n.side), float(n.y) + up, float(n.z)))
	sk.set_bone_pose_position(bone.hips, hip_at)
	_turn("hips", hips)
	_turn("spine", Basis(Vector3.UP, -turning * 0.05) * Basis(Vector3.RIGHT, float(n.bend) + flex * 0.5) * Basis(Vector3.BACK, twist * 0.4 - sway * 0.7))
	_turn("chest", Basis(Vector3.UP, -turning * 0.05) * Basis(Vector3.RIGHT, float(n.chest) + flex * 0.35 + breath) * Basis(Vector3.BACK, twist * 0.6 - sway * 0.6))
	var lx := looked.x + turn
	var ly := looked.y
	_turn("neck", Basis(Vector3.UP, lx * 0.45) * Basis(Vector3.RIGHT, neck + ly * 0.35 - flex * 0.3) * Basis(Vector3.BACK, twist * 0.7))
	_turn("head", Basis(Vector3.UP, lx * 0.55) * Basis(Vector3.RIGHT, nod + ly * 0.6) * Basis(Vector3.BACK, twist * 0.9 + tilt))
	_turn("jaw", Basis(Vector3.RIGHT, -minf(jaw, 0.75)))
	for i in 2:
		var s := -1.0 if i == 0 else 1.0
		var q: String = LEGS[i]
		var e_ := float(n.ears) - (0.35 if g == "run" else 0.0) * w + sin(clock * 0.9 + i * 2.0) * 0.03
		_turn("ear" + q, Basis(Vector3.RIGHT, minf(e_, 0.0) * -1.0 if e_ < 0.0 else -0.16 * e_) * Basis(Vector3.BACK, -s * (maxf(0.0, -e_) * 0.45) + flap * 0.5))
		_turn("tip" + q, Basis(Vector3.BACK, flap * 0.8) * Basis(Vector3.RIGHT, flap * 0.3 + maxf(0.0, -e_) * 0.3))
	# the tail
	var glad := sin(clock * (7.0 + 9.0 * wag)) * wag
	for i in 4:
		var b := "tail%d" % (i + 1)
		var x := -float(n.tail) if i == 0 else -float(n.curl)
		_turn(b, Basis(Vector3.UP, (0.42 if i == 0 else 0.26) * glad * cos(i * 0.5) + sin(clock * 1.1 - i * 0.7) * 0.03 + twist * 0.5) * Basis(Vector3.RIGHT, x + (0.12 * flex if i == 0 else 0.0)))
	# the feet
	globals.clear()
	for i in 4:
		var front := i < 2
		var s := -1.0 if i % 2 == 0 else 1.0
		var q: String = LEGS[i % 2]
		var foot := _foot(i, g, w)
		var rest: Vector3 = at[("hand" if front else "foot") + q]
		var goal := rest + Vector3(s * float(n.fx if front else n.hx), float(n.fy if front else n.hy), float(n.fz if front else n.hz)) + foot
		var tip := foot.y * (9.0 if front else 7.0)
		if front and dig > 0.0:
			var k := clock * 15.0 + i * PI
			goal += Vector3(0, maxf(0.0, sin(k)) * 0.09, cos(k) * 0.10 - 0.02) * dig
			tip += maxf(0.0, sin(k)) * 0.9 * dig
		if i == 3 and paw_w > 0.0:
			goal = goal.lerp(paw, paw_w)
		goal = root * goal
		if absf(float(n.roll)) > 0.5: # on his back the feet hang in the air, folded
			var f := smoothstep(0.5, 2.2, absf(float(n.roll)))
			var body := _global("chest" if front else "hips")
			var air := (Vector3(s * 0.075, 0.27, -0.20) if front else Vector3(s * 0.15, 0.22, 0.24)) + Vector3(0, sin(clock * 0.8 + i) * 0.008, 0)
			goal = goal.lerp(body * (sk.get_bone_global_rest(bone["chest" if front else "hips"]).affine_inverse() * air), f)
		if front:
			_front(q, s, goal, tip + float(n.tuck) * 1.5)
		else:
			_hind(q, s, goal, float(n.heel) * (1.0 - (paw_w if i == 3 else 0.0)), tip)


## Where a foot is in its round: back along the ground, then up and forward.
func _foot(i: int, g: String, w: float) -> Vector3:
	if w <= 0.0:
		return Vector3.ZERO
	var e: Array = GAITS[g]
	var t := fposmod(phase + float(e[1][i]), 1.0)
	var long := float(e[2]) * float(e[0]) * (1.0 if absf(speed) > 0.12 else 0.25)
	if g == "run":
		long = 0.44
	var out := Vector3.ZERO
	if t < float(e[0]):
		out.z = lerpf(-0.5, 0.5, t / float(e[0])) * long
	else:
		var k := (t - float(e[0])) / (1.0 - float(e[0]))
		out.z = lerpf(0.5, -0.5, k * k * (3.0 - 2.0 * k)) * long
		out.y = sin(k * PI) * float(e[3])
	return out * w


## A bone in the skeleton's own space, with everything above it already turned.
func _global(b: String) -> Transform3D:
	if not globals.has(b):
		var i: int = bone[b]
		var up := sk.get_bone_parent(i)
		var l := Transform3D(Basis(sk.get_bone_pose_rotation(i)), sk.get_bone_pose_position(i))
		globals[b] = l if up < 0 else _global(sk.get_bone_name(up)) * l
	return globals[b]


## Turns this bone so that it points from where it is to `to`. The next one then starts there.
func _aim(b: String, child: String, to: Vector3) -> void:
	var up := _global(sk.get_bone_name(sk.get_bone_parent(bone[b])))
	var from := up * sk.get_bone_pose_position(bone[b])
	var was := up.basis * ((at[child] as Vector3) - (at[b] as Vector3)).normalized()
	var dir := (to - from).normalized()
	if dir.length() < 0.5:
		return
	var r := Quaternion(was, dir) if was.dot(dir) > -0.9999 else Quaternion(Vector3.RIGHT, PI)
	sk.set_bone_pose_rotation(bone[b], (up.basis.inverse() * Basis(r) * up.basis).get_rotation_quaternion())
	globals.erase(b)


func _set_global(b: String, r: Basis) -> void:
	var up := _global(sk.get_bone_name(sk.get_bone_parent(bone[b])))
	sk.set_bone_pose_rotation(bone[b], (up.basis.inverse() * r).orthonormalized().get_rotation_quaternion())
	globals.erase(b)


## The joint between two bones that have to reach from a to z, on the side of pole.
static func _knee(a: Vector3, z: Vector3, l0: float, l1: float, pole: Vector3) -> Array:
	var to := z - a
	var d := clampf(to.length(), absf(l0 - l1) + 0.004, l0 + l1 - 0.0015)
	var u := to.normalized()
	var x := (l0 * l0 - l1 * l1 + d * d) / (2.0 * d)
	var side := (pole - u * pole.dot(u)).normalized()
	return [a + u * x + side * sqrt(maxf(0.0, l0 * l0 - x * x)), a + u * d]


func _front(q: String, s: float, foot: Vector3, tip: float) -> void:
	var chest := _global("chest")
	var a: Vector3 = chest * sk.get_bone_pose_position(bone["arm" + q])
	var hand := (at["wrist" + q] as Vector3) - (at["hand" + q] as Vector3) # the short piece above the foot
	var low := clampf((0.20 - (a.y - foot.y)) / 0.10, 0.0, 1.0) if absf(float(now.roll)) < 0.5 else 0.0 # lying down, the whole forearm is on the ground
	var up := Basis(Vector3.RIGHT, -minf(tip, 1.5) - low * -1.25) * hand
	var wrist := foot + up
	var k := _knee(a, wrist, (at["arm" + q] as Vector3).distance_to(at["fore" + q]), (at["fore" + q] as Vector3).distance_to(at["wrist" + q]), Vector3(s * (0.12 + 0.35 * low), 0.45 * low, 1.0) if float(now.roll) < 0.5 else chest.basis * Vector3(s * 0.2, 0, 1))
	_aim("arm" + q, "fore" + q, k[0])
	_aim("fore" + q, "wrist" + q, k[1])
	_aim("wrist" + q, "hand" + q, k[1] - up)
	_set_global("hand" + q, Basis(Vector3.RIGHT, -minf(tip, 1.4) + slope) if float(now.roll) < 0.5 else _global("wrist" + q).basis)


func _hind(q: String, s: float, foot: Vector3, heel: float, tip: float) -> void:
	var hips := _global("hips")
	var a: Vector3 = hips * sk.get_bone_pose_position(bone["thigh" + q])
	var on_back := absf(float(now.roll)) > 0.5
	var up := Basis(Vector3.RIGHT, 1.13 * heel - minf(tip, 0.7)) * ((at["hock" + q] as Vector3) - (at["foot" + q] as Vector3))
	if on_back:
		up = hips.basis * ((at["hock" + q] as Vector3) - (at["foot" + q] as Vector3))
	var hock := foot + up
	var k := _knee(a, hock, (at["thigh" + q] as Vector3).distance_to(at["shin" + q]), (at["shin" + q] as Vector3).distance_to(at["hock" + q]), Vector3(s * (0.15 + 0.35 * heel), 0.35 * heel, -1.0) if not on_back else hips.basis * Vector3(s * 0.5, 0, -1))
	_aim("thigh" + q, "shin" + q, k[0])
	_aim("shin" + q, "hock" + q, k[1])
	_aim("hock" + q, "foot" + q, k[1] - up)
	_set_global("foot" + q, Basis(Vector3.RIGHT, -minf(tip, 0.9) + slope) if not on_back else _global("hock" + q).basis)


## Where a bone is in the world.
func point(b: String) -> Vector3:
	return sk.global_transform * sk.get_bone_global_pose(bone[b]).origin
