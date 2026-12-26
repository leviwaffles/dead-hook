class_name CrimeRip extends Crime
## Rip and run: back up to a gate or a cash machine, hook the cable on, and drive off until it comes loose. Too gently and it holds, too hard and
## the cable snaps. Options: at, out, sort (machine or gate), name, drag (bring the thing itself to this place).
const SPOTS := [["machine", "the cash machine", "MACHINE", 1.0], ["gate", "the pawnshop gate", "PAWN", 0.95], ["gate", "the jeweler's gate", "JEWELER", 1.25], ["machine", "the change machine", "CHANGE", 0.75], ["gate", "the check-cashing gate", "CHECKS CASHED", 1.1], ["gate", "the camera shop gate", "CAMERAS", 0.9]]
const LINE := 4.6                         # metres of cable before it goes tight
const NEED := 9000.0                      # newtons under which nothing gives
var body: RigidBody3D
var fixed: Node3D
var line: MeshInstance3D
var on := false
var strain := 0.0                         # of the cable: 1 snaps it
var loose := 0.0                          # of the bolts: 1 and it comes out
var cables := 3
var goods: Array = []
var bell: Node3D
var sparks: CPUParticles3D
var called := false
var scrape := 0.0
var hint_cd := 0.0


func start() -> void:
	if not o.has("sort"):
		var s: Array = SPOTS[int(o.get("no", randi())) % SPOTS.size()]
		o.merge({"sort": s[0], "name": s[1], "sign": s[2], "worth": s[3]})
	home = o.at
	fixed = _thing()
	Game.world.add_child(fixed)
	fixed.global_transform = Transform3D(Basis(Vector3.UP.cross(o.out), Vector3.UP, o.out), o.at)
	bits.append(fixed)
	go("hook")


## What is bolted to the wall: a cash machine, or a steel gate over a shopfront.
func _thing() -> Node3D:
	var n := Node3D.new()
	var k := Kit.new()
	if o.sort == "machine":
		var skin := Props.enamel(Color(0.10, 0.16, 0.30), 0.5)
		k.rbox(skin, Vector3(-0.42, 0.02, 0.02), Vector3(0.84, 1.72, 0.62), 0.04)
		k.rbox(Props.steel(), Vector3(-0.34, 0.80, 0.60), Vector3(0.68, 0.10, 0.16), 0.02)
		k.cbox(Mat.emissive(Color(0.25, 0.95, 0.75), 2.6), Vector3(0, 1.22, 0.645), Vector3(0.40, 0.28, 0.01))
		for i in 12:
			k.cbox(Props.white(), Vector3(-0.07 + (i % 3) * 0.07, 0.915, 0.64 + (i / 3) * 0.03), Vector3(0.05, 0.02, 0.022))
		k.cbox(Props.rubber(), Vector3(0.22, 1.0, 0.645), Vector3(0.14, 0.03, 0.01))
		k.cbox(Mat.emissive(Color(1.0, 0.72, 0.20), 3.0), Vector3(0, 1.60, 0.645), Vector3(0.70, 0.16, 0.01))
	else:
		var steel := Mat.surf("shutter", 1.6, Color(0.42, 0.44, 0.46), {"grime": 0.9, "metal": 0.5})
		k.box(steel, Vector3(-1.45, 0.02, 0.03), Vector3(2.9, 2.66, 0.07))
		for x: float in [-1.45, 1.38]:
			k.rbox(Props.steel(), Vector3(x, 0.0, 0.0), Vector3(0.08, 2.72, 0.14), 0.01)
		k.rbox(Props.steel(), Vector3(-1.45, 0.30, 0.09), Vector3(2.9, 0.07, 0.05), 0.01)
		k.rbox(Props.steel(), Vector3(-0.20, 1.02, 0.09), Vector3(0.40, 0.10, 0.08), 0.02)
	k.commit(n, "thing", true, 140.0)
	var l := Label3D.new()
	l.text = o.get("sign", "CASH")
	l.font = load("res://assets/fonts/Oswald.ttf")
	l.font_size = 64
	l.pixel_size = 0.0016 if o.sort == "machine" else 0.0045
	l.modulate = Color(0.03, 0.03, 0.03) if o.sort == "machine" else Color(0.62, 0.55, 0.40)
	l.position = Vector3(0, 1.60, 0.655) if o.sort == "machine" else Vector3(0, 1.75, 0.115)
	l.double_sided = false
	n.add_child(l)
	return n


## What is left in the wall. It belongs to this place only, and stays until the player has been far away.
func _hole() -> void:
	var n := Node3D.new()
	var k := Kit.new()
	var dark := StandardMaterial3D.new()
	dark.albedo_color = Color(0.008, 0.008, 0.009)
	dark.roughness = 1.0
	var brick := Mat.surf("concrete", 1.2, Color(0.42, 0.38, 0.34), {"grime": 1.0})
	var w := 0.62 if o.sort == "machine" else 1.42
	var h := 1.66 if o.sort == "machine" else 2.6
	k.box(dark, Vector3(-w, 0.02, -0.02), Vector3(w * 2.0, h, 0.035))
	var r := RandomNumberGenerator.new()
	r.seed = int(o.at.x * 13.0 + o.at.z)
	for i in 26: # a ragged edge
		var a := r.randf() * TAU
		var q := Vector3(clampf(cos(a) * w * 1.35, -w, w), clampf(h * 0.5 + sin(a) * h * 0.75, 0.06, h), 0.02)
		k.rbox(brick, q - Vector3(0.09, 0.06, 0.03), Vector3(r.randf_range(0.10, 0.26), r.randf_range(0.08, 0.16), r.randf_range(0.05, 0.11)), 0.015)
	for i in 14: # and what fell out of it
		k.rbox(brick, Vector3(r.randf_range(-w - 0.4, w + 0.4), 0.0, r.randf_range(0.1, 1.5)), Vector3(r.randf_range(0.06, 0.2), r.randf_range(0.04, 0.1), r.randf_range(0.06, 0.18)), 0.012)
	if o.sort == "gate": # shelves, just visible inside
		for y: float in [0.7, 1.25, 1.8]:
			k.box(Props.steel(Color(0.16, 0.15, 0.14)), Vector3(-1.2, y, 0.012), Vector3(2.4, 0.03, 0.02))
			for i in 7:
				k.rbox(Props.enamel([Color(0.3, 0.05, 0.04), Color(0.05, 0.1, 0.2), Color(0.3, 0.25, 0.1)][r.randi() % 3]), Vector3(-1.1 + i * 0.33, y + 0.03, 0.008), Vector3(0.2, r.randf_range(0.10, 0.26), 0.025), 0.005)
	k.commit(n, "hole", false, 160.0)
	Game.world.add_child(n)
	n.global_transform = Transform3D(Basis(Vector3.UP.cross(o.out), Vector3.UP, o.out), o.at)
	Crimes.leave_mark(n)


## A sledgehammer does it too. It is slower, and the whole street knows.
func smash(at: Vector3, hard: float) -> bool:
	if o.sort != "gate" or body or stage not in ["hook", "pull"] or flat(at, o.at) > 2.4:
		return false
	loose += hard
	fixed.rotation.z = randf_range(-0.012, 0.012) * (1.0 + loose)
	Sfx.at(Sfx.rand("crash", 4), anchor(), -5.0, 0.8)
	Game.crime(0.3, o.at)
	if loose >= 1.0:
		_out(Game.world.traffic.tow)
	return true


func anchor() -> Vector3:
	var b: Node3D = body if body else fixed
	return b.to_global(Vector3(0, 0.55 if o.sort == "machine" else 1.05, 0.62 if o.sort == "machine" else 0.12))


func hook_at() -> Vector3:
	var v := Game.world.traffic.tow
	return v.to_global(Vector3(0, 0.75, v.d.length * 0.5 + 0.1))


func limit() -> float:
	return [36000.0, 43000.0, 51000.0, 60000.0][Garage.level("winch")]


func bar() -> Array:
	return [1.0 - clampf(strain, 0.0, 1.0), "Cable"] if on and body == null else []


func work(dt: float) -> void:
	var v := Game.world.traffic.tow
	hint_cd -= dt
	if v.hp <= 0.0 and not story:
		fail("Your truck is dead")
		return
	if on:
		_pull(v, dt)
		_draw_line()
	match stage:
		"hook": _hook(v)
		"pull": _pulling(v, dt)
		"loot": _loot(v)
		"drag": _drag(v, dt)
		"leave":
			if not called and t > 3.0:
				called = true
				alert(o.get("wanted", 2))
			goal("Get away from here" if Game.wanted == 0 else "Lose the police")
			var far := flat(p().where(), home) > 120.0 or (Joint.extra() > 0 and goods.any(func(j: Variant) -> bool: return is_instance_valid(j) and j.lies_in is Vehicle and flat(j.lies_in.global_position, home) > 120.0))
			if not chased() and called and far and _have() > 0:
				win(roundi(490.0 * float(o.get("worth", 1.0)) * _have() / 3.0), "The box had")
			elif _have() == 0:
				goal("Go back for the money", goods[0].global_position if is_instance_valid(goods[0]) else home)


func _hook(v: Vehicle) -> void:
	var gap_ := flat(hook_at(), o.at)
	var me := p()
	if gap_ < 9.5 and not has_meta("on") and lend("cable", "Hook the cable on", (o.at as Vector3) + (o.out as Vector3) * 0.8, 2.3):
		_cable()
		return
	if me.car == v:
		goal("Back the truck up to %s" % o.name if gap_ > 8.0 or v.to_local(o.at).z < 0.0 else "Get out and hook the cable on", o.at)
		if gap_ < 14.0 and gap_ > 5.5:
			tell("Back up to it, then get out")
	elif gap_ > 9.5:
		goal("Bring the tow truck to %s" % o.name, v.global_position)
	else:
		goal("Hook the cable on", o.at)
		if me.car == null and flat(me.global_position, o.at) < 2.3 and me.haul.who == null and me.haul.thing == null and ask("Hook the cable on"):
			_cable()


func _cable() -> void:
	on = true
	loose = 0.0
	strain = 0.0
	Sfx.at("chain", anchor(), -2.0)
	if bell == null: # the wire was on something
		bell = sound("car_alarm", o.at + Vector3.UP * 3.0, -4.0)
		Game.crime(0.3, o.at)
	go("pull")


# ---------------------------------------------------------------- for the others

func shown() -> Dictionary:
	if story:
		return {}
	var d := {"at": o.at, "out": o.out, "sort": o.sort, "sign": o.get("sign", "CASH"), "on": on, "hole": body != null}
	if body:
		d.body = [body.global_position.snapped(Vector3.ONE * 0.05), body.global_basis.get_rotation_quaternion()]
	return d


func mirror(d: Dictionary, dt: float) -> void:
	if not is_instance_valid(fixed):
		o = d.duplicate()
		fixed = _thing()
		Game.world.add_child(fixed)
		fixed.global_transform = Transform3D(Basis(Vector3.UP.cross(o.out), Vector3.UP, o.out), o.at)
		bits.append(fixed)
	if d.hole and not has_meta("holed"):
		set_meta("holed", true)
		_hole()
		Sfx.at(Sfx.rand("crash", 4), o.at, 2.0, 0.7, 14.0)
	if d.has("body"):
		var to := Transform3D(Basis(d.body[1] as Quaternion), d.body[0])
		fixed.global_transform = fixed.global_transform.orthonormalized().interpolate_with(to, minf(1.0, dt * 7.0))
	if on != d.on:
		on = d.on
		Sfx.at("chain", hook_at(), -2.0)
	_draw_line()
	var v := Game.world.traffic.tow
	if on and p().car == v and p().rides <= 0: # he is at the wheel, so the cable pulls at his truck
		var dir := (anchor() - hook_at()).normalized()
		var stretch := hook_at().distance_to(anchor()) - LINE
		if stretch > 0.0:
			var force := maxf(0.0, stretch * 16000.0 + v.linear_velocity.dot(-dir) * 2500.0)
			v.apply_force(dir * minf(force, 2800.0 if d.hole else 60000.0), hook_at() - v.global_position)


func _pulling(v: Vehicle, dt: float) -> void:
	if not aboard(v):
		goal("Get in and pull", v.global_position)
		if flat(hook_at(), anchor()) > 12.0:
			_snap()
		return
	goal("Pull it loose. Steady")
	var gap := hook_at().distance_to(anchor()) - LINE
	if gap < 0.0 and v.speed > 2.6:
		tell("Slowly. Take up the slack first")
	elif gap < -0.6 and t > 2.0:
		tell("Drive forward until the cable goes tight")
	if gap > 0.05:
		if strain > 0.72:
			tell("Easy. The cable won't take much more")
		elif strain < NEED / limit():
			tell("Harder. It's holding")
	if t > 25.0 / (1.0 + heat()) and not called:
		called = true
		alert(o.get("wanted", 2))


## A spring between the truck and whatever is on the other end.
func _pull(v: Vehicle, dt: float) -> void:
	var a := hook_at()
	var b := anchor()
	var dir := (b - a).normalized()
	var stretch := a.distance_to(b) - LINE
	if stretch <= 0.0:
		strain = move_toward(strain, 0.0, dt * 2.0)
		return
	var part := (v.linear_velocity - (body.linear_velocity if body else Vector3.ZERO)).dot(-dir)
	var force := maxf(0.0, stretch * 16000.0 + part * 2500.0)
	if body: # it only drags along behind
		force = minf(force, 5200.0)
		body.apply_force(-dir * force + Vector3.UP * 60.0, b - body.global_position)
		v.apply_force(dir * force * 0.55, a - v.global_position)
		return
	v.apply_force(dir * minf(force, 60000.0), a - v.global_position)
	strain = lerpf(strain, force / limit(), 1.0 - exp(-dt * 7.0))
	if strain > 1.0:
		_snap()
	elif force > NEED:
		loose += dt * clampf(force / 22000.0, 0.35, 1.2) / 2.4 * (1.0 + 0.2 * Garage.level("winch"))
		fixed.rotation.z = sin(age * 60.0) * 0.006 * loose
		scrape -= dt
		if scrape <= 0.0:
			scrape = 0.35
			Sfx.at("block_2", b, -7.0, randf_range(0.5, 0.7), 7.0)
		if loose >= 1.0:
			_out(v)


func _snap() -> void:
	on = false
	strain = 0.0
	loose = maxf(0.0, loose * 0.5)
	_draw_line()
	Sfx.at("chain", hook_at(), 0.0, 1.6)
	Sfx.at(Sfx.rand("crash", 4), hook_at(), -10.0, 1.7)
	p().cam.shake(0.8)
	cables -= 1
	if cables <= 0:
		fail("THE LAST CABLE SNAPPED" if story else "That was the last cable")
		return
	Game.notice.emit("The cable snapped. %s left. Pull steadier" % ("One" if cables == 1 else "Two"))
	go("hook")


func _out(v: Vehicle) -> void:
	_hole()
	var at := fixed.global_transform
	body = RigidBody3D.new()
	body.mass = 260.0 if o.sort == "machine" else 170.0
	body.collision_layer = 32
	body.collision_mask = 1 | 32
	body.linear_damp = 0.3
	body.angular_damp = 2.5
	var pm := PhysicsMaterial.new()
	pm.friction = 0.55
	body.physics_material_override = pm
	var cs := CollisionShape3D.new()
	var b := BoxShape3D.new()
	b.size = Vector3(0.84, 1.72, 0.62) if o.sort == "machine" else Vector3(2.9, 2.66, 0.12)
	cs.shape = b
	cs.position = Vector3(0, 0.88, 0.33) if o.sort == "machine" else Vector3(0, 1.35, 0.07)
	body.add_child(cs)
	Game.world.add_child(body)
	body.global_transform = at
	fixed.reparent(body, false)
	fixed.transform = Transform3D.IDENTITY
	body.reset_physics_interpolation()
	body.linear_velocity = (hook_at() - anchor()).normalized() * 4.0 + Vector3.UP * 1.0
	bits.append(body)
	bits.erase(fixed)
	Sfx.at(Sfx.rand("crash", 4), o.at, 2.0, 0.7, 14.0)
	Sfx.at(Sfx.rand("glass", 2), o.at, -2.0)
	p().cam.shake(1.0)
	Game.crime(0.6, o.at)
	Game.world.crowd.startle(o.at, 25.0)
	if o.has("drag"):
		called = true
		alert(o.get("wanted", 2))
		if o.has("torn_say"):
			m._say(o.torn_say)
		go("drag")
		return
	for i in 3:
		var j := Junk.treasure("box" if o.sort == "machine" else "bag", o.loot if o.has("loot") else "cash box" if o.sort == "machine" else "bag of money", (o.at as Vector3) + (o.out as Vector3) * (0.8 + i * 0.35) + Vector3.UP.cross(o.out) * (i - 1) * 0.55 + Vector3.UP * 0.4)
		j.goods = "crime"
		j.hot = true
		j.release((o.out as Vector3) * 0.6, Vector3.ZERO, false)
		goods.append(j)
	bits.append_array(goods)
	go("loot")


func _have() -> int:
	return goods.filter(func(j: Variant) -> bool: return is_instance_valid(j) and j.lies_in is Vehicle).size()


func _loot(v: Vehicle) -> void:
	if on and flat(hook_at(), anchor()) > 3.0 and t > 1.5: # let the thing go
		on = false
		_draw_line()
	if not called and t > lerpf(14.0, 7.0, heat()):
		called = true
		alert(o.get("wanted", 2))
	var near := Vector3.INF
	for j: Variant in goods:
		if is_instance_valid(j) and not j.lies_in is Vehicle and j != p().haul.thing:
			if near == Vector3.INF or flat(j.global_position, p().where()) < flat(near, p().where()):
				near = j.global_position
	if p().haul.thing in goods or (near == Vector3.INF and _have() < 3):
		near = v.global_position
	goal("Load the money and go (%d of 3)" % _have(), near)
	if _have() == 3 or (_have() > 0 and p().car and flat(p().where(), home) > 45.0) or (_have() > 0 and Joint.extra() > 0 and goods.any(func(j: Variant) -> bool: return is_instance_valid(j) and j.lies_in is Vehicle and flat(j.lies_in.global_position, home) > 45.0)):
		go("leave")


## Home, with a cash machine bouncing along behind.
func _drag(v: Vehicle, dt: float) -> void:
	var fast := body.linear_velocity.length()
	scrape -= dt
	if fast > 2.0 and scrape <= 0.0:
		scrape = clampf(2.4 / fast, 0.12, 0.7)
		Sfx.at("block_2" if randf() < 0.7 else "clank", body.global_position, -6.0, randf_range(0.6, 1.1), 9.0)
	if sparks == null:
		sparks = _sparks()
		body.add_child(sparks)
	sparks.emitting = fast > 4.0
	sparks.direction = body.global_basis.inverse() * (-body.linear_velocity.normalized() * 0.8 + Vector3.UP * 0.5)
	if body.global_position.y < -5.0 or hook_at().distance_to(anchor()) > 26.0:
		body.global_position = hook_at() + v.global_basis.z * 4.0 + Vector3.UP * 0.4
		body.linear_velocity = v.linear_velocity
	var to: Vector3 = o.drag
	if p().car != v:
		goal("Get back in the tow truck", v.global_position)
	elif Game.wanted > 0:
		goal("Lose the police. Yes, with that thing")
	else:
		goal(o.get("drag_text", "Bring it home"), to)
		if flat(v.global_position, to) < o.get("r", 11.0) and absf(v.speed) < 2.0:
			on = false
			_draw_line()
			win(int(o.get("pay", 0)), "")


static func _sparks() -> CPUParticles3D:
	var k := CPUParticles3D.new()
	var b := BoxMesh.new()
	b.size = Vector3(0.012, 0.012, 0.09)
	b.material = Mat.emissive(Color(1.0, 0.62, 0.20), 14.0)
	k.mesh = b
	k.amount = 70
	k.lifetime = 0.55
	k.local_coords = false
	k.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	k.emission_box_extents = Vector3(0.4, 0.05, 0.3)
	k.spread = 28.0
	k.initial_velocity_min = 2.0
	k.initial_velocity_max = 6.5
	k.gravity = Vector3(0, -9.8, 0)
	k.particle_flag_align_y = true
	k.scale_amount_min = 0.4
	k.position = Vector3(0, 0.1, 0.3)
	return k


func _draw_line() -> void:
	if not on:
		if line:
			line.queue_free()
			line = null
		return
	if line == null:
		line = MeshInstance3D.new()
		var c := CylinderMesh.new()
		c.top_radius = 0.014
		c.bottom_radius = 0.014
		c.height = 1.0
		c.radial_segments = 6
		c.material = Props.steel(Color(0.30, 0.30, 0.32))
		line.mesh = c
		line.top_level = true
		line.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		Game.world.add_child(line)
		bits.append(line)
	var a := hook_at()
	var b := anchor()
	var y := (b - a).normalized()
	var x := y.cross(Vector3.RIGHT if absf(y.x) < 0.9 else Vector3.UP).normalized()
	line.global_transform = Transform3D(Basis(x, y * a.distance_to(b), x.cross(y)), (a + b) * 0.5)
