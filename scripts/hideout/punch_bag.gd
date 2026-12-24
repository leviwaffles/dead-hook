class_name PunchBag extends Node3D
## The punching bag upstairs. It hangs from the ceiling like a pendulum, takes every blow, and comes back.
const HANG := 3.5                          # the hook over the floor
const TOP := 1.48                          # from the hook to the top of the bag, and to its bottom
const LOW := 2.65
const FAT := 0.19
const MOST := 0.38                         # how far it can swing out, in radians
const KEEP := 1.7                          # seconds between two blows that still count as one run
static var me: PunchBag
var lean := Vector2.ZERO                   # radians, along x and z
var speed := Vector2.ZERO
var twist := 0.0
var spin := 0.0
var run := 0                               # blows in a row
var since := 9.0
var bumped := 0.0                          # until it can hit the player again
var body := AnimatableBody3D.new()
var tally := Label3D.new()


func _init(at: Vector3) -> void:
	position = at + Vector3.UP * HANG


func _ready() -> void:
	me = self
	var k := Kit.new()
	var st := Props.steel()
	var hide_ := Mat.surf("leather", 0.8, Color(0.34, 0.09, 0.06), {"expose": 0.0})
	var tape := Mat.surf("concrete", 1.0, Color(0.42, 0.40, 0.36), {"expose": 0.0, "even": 0.8})
	k.tube(st, PackedVector3Array([Vector3.ZERO, Vector3(0, -TOP + 0.30, 0)]), 0.012, 6)
	for i in 4: # four short chains to the rim
		var a := PI * 0.5 * i
		k.tube(st, PackedVector3Array([Vector3(0, -TOP + 0.30, 0), Vector3(cos(a) * 0.15, -TOP - 0.02, sin(a) * 0.15)]), 0.008, 5)
	k.lathe(hide_, Vector3(0, -LOW, 0), PackedVector2Array([Vector2(0.0, 0.0), Vector2(0.16, 0.01), Vector2(FAT, 0.06), Vector2(FAT, 1.08), Vector2(0.15, 1.15), Vector2(0.0, 1.17)]), 20)
	k.lathe(tape, Vector3(0, -LOW + 0.50, 0), PackedVector2Array([Vector2(FAT, 0.0), Vector2(FAT + 0.004, 0.005), Vector2(FAT + 0.004, 0.13), Vector2(FAT, 0.135)]), 20)
	k.commit(self, "bag")
	body.sync_to_physics = false
	body.collision_layer = 1
	body.collision_mask = 0
	body.set_meta("bag", true)
	var cs := CollisionShape3D.new()
	var c := CylinderShape3D.new()
	c.radius = FAT
	c.height = LOW - TOP
	cs.shape = c
	cs.position.y = -(LOW + TOP) * 0.5
	body.add_child(cs)
	add_child(body)


## Chalk on the board beside it.
func board(t: Transform3D) -> void:
	tally.font = Style.font("Oswald")
	tally.font_size = 64
	tally.pixel_size = 0.20 / 64.0
	tally.modulate = Color(0.86, 0.84, 0.76)
	tally.shaded = true
	tally.double_sided = false
	tally.outline_size = 0
	tally.transform = t
	get_parent().add_child(tally)
	_write()


func _write() -> void:
	tally.text = "IN A ROW  %d\nBEST  %d" % [run, int(Hideout.data().bag)]


## Where its middle is now.
func middle() -> Vector3:
	return to_global(Vector3(0, -(LOW + TOP) * 0.5, 0))


## A blow from somebody at `from`, looking along way. True when it lands.
func struck(from: Vector3, way: Vector3, far: float, action: String, blow: String, hard := 1.0) -> bool:
	if not is_visible_in_tree() or absf(from.y + HANG - global_position.y) > 1.2:
		return false
	var to := (middle() - from) * Vector3(1, 0, 1)
	if to.length() > far + FAT or to.normalized().dot(way) < 0.55:
		return false
	var heavy := action == "heavy"
	var v := way * (1.0 if heavy else 0.32 if action == "shove" else 0.42) * hard
	var against := maxf(0.0, -speed.dot(Vector2(way.x, way.z))) # caught on its way back
	var side := -1.0 if blow in ["hook", "round", "elbow"] else 1.0
	push(v * (1.0 + minf(0.5, against)), side * (3.2 if blow in ["hook", "round", "elbow"] else 0.7) * (1.6 if heavy else 1.0))
	var at := middle() - way * FAT + Vector3.UP * ({"body": -0.2, "knee": -0.3, "kick": -0.25, "upper": 0.05}.get(blow, 0.22) as float)
	if action == "shove":
		Sfx.at("bodyfall_0", at, -16.0, 1.3, 4.0)
		return true
	Sfx.at(Sfx.rand("punch", 10), at, 1.0 if heavy else -4.0, randf_range(0.62, 0.70) if heavy else randf_range(0.76, 0.90), 5.0)
	if heavy or against > 0.35:
		Sfx.at("bodyfall_%d" % (randi() % 3), at, -9.0, 1.15, 5.0)
	Arms.puff(at, -way, 1.0 if heavy else 0.4)
	run = run + 1 if since < KEEP else 1
	since = 0.0
	if run > int(Hideout.data().bag):
		Hideout.data().bag = run
	_write()
	if run % 10 == 0:
		Sfx.voice("effort", Player.VOICE, from + Vector3.UP * 1.5, -8.0)
	return true


## v: a push in metres a second at arm's height, roughly.
func push(v: Vector3, turn := 0.0) -> void:
	speed += Vector2(v.x, v.z)
	spin += turn
	Sfx.at("chain", global_position - Vector3.UP * 1.0, -20.0 + minf(8.0, v.length() * 8.0), randf_range(1.1, 1.35), 4.0)


func _physics_process(dt: float) -> void:
	bumped -= dt
	since += dt
	if run > 0 and since > KEEP: # that run is over
		if run >= int(Hideout.data().bag):
			Save.keep()
		run = 0
		_write()
	if lean.length() < 0.0008 and speed.length() < 0.002 and absf(spin) < 0.01 and absf(twist) < 0.01:
		return
	speed -= lean * 5.2 * dt               # gravity over the length of the chain
	speed *= exp(-dt * 0.75)
	lean += speed * dt
	if lean.length() > MOST:
		lean = lean.normalized() * MOST
		var out := speed.dot(lean.normalized())
		if out > 0.0:
			speed -= lean.normalized() * out * 1.3
	spin -= twist * 7.0 * dt
	spin *= exp(-dt * 1.3)
	twist += spin * dt
	_bump()
	basis = Basis(Quaternion(Vector3.DOWN, Vector3(tan(lean.x), -1.0, tan(lean.y)).normalized())) * Basis(Vector3.UP, twist)


## Whoever stands in its way when it comes back gets it in the chest. It costs nothing but pride.
func _bump() -> void:
	var p: Player = Game.world.player if Game.world else null
	if p == null or p.state != Player.State.FOOT or bumped > 0.0 or absf(p.global_position.y + HANG - global_position.y) > 1.0:
		return
	var to := (p.global_position - middle()) * Vector3(1, 0, 1)
	var way := to.normalized()
	var fast := speed.dot(Vector2(way.x, way.z)) * 2.0
	if to.length() > FAT + 0.42 or fast < 0.55:
		return
	bumped = 0.8
	speed -= Vector2(way.x, way.z) * speed.dot(Vector2(way.x, way.z)) * 1.4
	Sfx.at("bodyfall_1", middle(), -8.0, 1.25, 4.0)
	p.cam.shake(0.35)
	p.cam.kick(Vector3(0.05, randf_range(-0.03, 0.03), randf_range(-0.03, 0.03)))
	p.knock += way * minf(2.4, 0.8 + fast)
