class_name CrimePhone extends CrimeRip
## The last thing anybody does on the last night: the payphone on Mercer rings, and this time it comes along.
const FAR := 85.0
var loud: Node3D


func start() -> void:
	var c := Game.world.city
	var at: Vector3 = c.payphone_pos
	o.merge({"at": Vector3(at.x, 0.15, at.z), "out": Vector3(0, 0, -1), "sort": "machine", "name": "the payphone", "worth": 0.0, "wanted": 0, "drag": Vector3.ZERO, "sign": ""}, true)
	c.payphone.visible = false
	super()
	loud = m.ring
	if loud == null:
		loud = Sfx.loop3d("phone_ring", m, 0.0, 9.0, 120.0)
	loud.global_position = at + Vector3.UP * 1.4
	bell = fixed # nothing is wired to an alarm
	bits.erase(fixed)


func _thing() -> Node3D:
	var n := Node3D.new()
	City.make_phone(n, Mat.surf("shutter", 1.0, Color(0.42, 0.45, 0.48), {"metal": 0.8, "normal_power": 0.15}))
	return n


## Four bolts and a wire.
func _hole() -> void:
	var n := Node3D.new()
	var k := Kit.new()
	for x: float in [-0.4, 0.4]:
		for z: float in [-0.2, 0.22]:
			k.rbox(Props.steel(), Vector3(x - 0.02, 0.0, z - 0.02), Vector3(0.04, 0.05, 0.04), 0.008)
	k.tube(Props.rubber(), PackedVector3Array([Vector3(0, 0, 0), Vector3(0.05, 0.14, 0.03), Vector3(0.16, 0.10, 0.12), Vector3(0.22, 0.02, 0.2)]), 0.012, 6)
	k.commit(n, "stub", false)
	Game.world.add_child(n)
	n.global_transform = Transform3D(Basis(Vector3.UP.cross(o.out), Vector3.UP, o.out), o.at)
	bits.append(n)


func work(dt: float) -> void:
	super(dt)
	if stage == "hook" and p().car == Game.world.traffic.tow and prompted == false and t > 2.0 and not has_meta("said"):
		set_meta("said", true)
		m._say([["DANNY", "You going to get that?"], ["NICK", "Yeah."]])
	if is_instance_valid(loud):
		loud.global_position = anchor() + Vector3.UP * 0.6
	if Game.wanted > 0:
		Game.set_wanted(0)


func _out(v: Vehicle) -> void:
	Game.world.city.payphone_box.disabled = true
	super(v)
	Game.set_wanted(0)


func _drag(v: Vehicle, dt: float) -> void:
	super(v, dt)
	done = false
	if p().car == v:
		goal("Drive")
		if flat(v.global_position, o.at) > FAR:
			win(0, "")


## It stays on the hook: that is how the night ends.
func quit() -> void:
	var c := Game.world.city
	if done and body:
		m.last_thing = body
		if sparks:
			sparks.emitting = false
		(body as RigidBody3D).linear_damp = 5.0
		(body as RigidBody3D).angular_damp = 5.0
		bits.erase(body)
		if line:
			bits.erase(line)
	else:
		c.payphone.visible = true
		c.payphone_box.set_deferred("disabled", false)
		if is_instance_valid(fixed):
			bits.append(fixed)
	super()
