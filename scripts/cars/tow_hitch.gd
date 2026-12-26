class_name TowHitch extends Node
## The gear on the back of the tow truck. Hooks run out and grab the car, the winch pulls it in, the lift slides under it, closes
## its claws behind the wheels and raises it. The car then follows on its other axle until it is let down, or dropped on the move.
enum S { REST, REACH, PULL, GRAB, LIFT, HELD, LOWER, AWAY }
const SLOW := 7.0            # m/s, under which a car counts as going slowly
var truck: Vehicle
var load: Vehicle
var end := -1.0              # which end is on the hook: -1 nose, 1 tail
var axle := Vector3.ZERO     # where the free axle is on the road
var state := S.REST
var reach := 0.0             # how far along each movement is, 0 to 1
var pull := 0.0
var low := 0.0
var under := 0.0
var claw := 1.0
var raise := 0.0
var start := Transform3D.IDENTITY
var haul := 1.0
var rolling := false         # hooked on the move: everything happens relative to the truck
var slack := false           # snatched while it stood or crawled: it stays behind until the hooks have caught
var own := Vector3.ZERO      # how fast it was going by itself
var rig: TowRig
var motor: AudioStreamPlayer3D


func setup(v: Vehicle) -> void:
	truck = v
	rig = TowRig.new()
	v.add_child(rig)
	rig.setup(self)


## Where the end of a towed car rides, behind the truck.
func _hook() -> Vector3:
	return truck.global_transform * Vector3(0, 0, truck.d.length * 0.5 + 0.55)


func _end_of(v: Vehicle, s: float) -> Vector3:
	return v.global_transform * Vector3(0, 0, s * v.d.length * 0.5)


## The nearest car end the hook could reach, as [vehicle, end], or an empty list.
func _candidate() -> Array:
	var best := []
	var gap := 3.0
	for v: Vehicle in Game.world.traffic.cars:
		if not is_instance_valid(v) or v == truck or (v.driver and not v.driver is Nick) or v.ai or v.hitched or v.linear_velocity.length() > 1.0 or (v.ghost and not v.driver is Nick):
			continue
		for s: float in [-1.0, 1.0]:
			var away := _hook().distance_to(_end_of(v, s))
			if away < gap:
				gap = away
				best = [v, s]
	return best


## With the snatch hook: a car near enough that keeps pace with the truck, or one that is parked or going slowly. Its driver has no say in it.
func _moving() -> Array:
	var best := []
	var gap := 13.1
	for v: Vehicle in Game.world.traffic.cars:
		if not is_instance_valid(v) or v == truck or v.is_police or v.hitched:
			continue
		if v.driver is Player or (((v.ai and not v.ai is TrafficDriver) or v.target_car) and not v.has_meta("grab")):
			continue
		var slow := v.linear_velocity.length() < SLOW
		if (v.linear_velocity - truck.linear_velocity).length() > (13.0 if slow else 5.0):
			continue
		var s := -1.0 if (-v.global_basis.z).dot(-truck.global_basis.z) > 0.0 else 1.0
		if absf(v.global_basis.z.dot(truck.global_basis.z)) < 0.75:
			if not slow:
				continue
			s = -1.0 if _hook().distance_to(_end_of(v, -1.0)) < _hook().distance_to(_end_of(v, 1.0)) else 1.0
		var away := _hook().distance_to(_end_of(v, s))
		if away > 6.5:
			continue
		if (v.linear_velocity - truck.linear_velocity).length() > 5.0: # one that keeps pace comes before the parked ones along the way
			away += 6.5
		if away < gap:
			gap = away
			best = [v, s]
	return best


## True while the gear is moving a car, when the truck has to stand still.
func busy() -> bool:
	return state in [S.REACH, S.PULL, S.GRAB, S.LIFT, S.LOWER] and not rolling


## Called while the player sits in the truck.
func offer(p: Player) -> void:
	if busy():
		_show(p)
		return
	if load and state != S.HELD:
		return
	if load:
		if absf(truck.speed) < 1.6:
			p.prompt = "Drop the car"
			p.prompt_action = "shove"
		if Input.is_action_just_pressed("shove"):
			if absf(truck.speed) < 1.6:
				state = S.LOWER
			else:
				release() # let go on the move: it rolls away behind
				p.cam.shake(0.35)
		return
	var fast := absf(truck.speed) > 1.6
	if state not in [S.REST, S.AWAY] or (fast and Garage.level("snatch") == 0):
		return
	var c := [] if fast else _candidate()
	var snatch := c.is_empty() and Garage.level("snatch") > 0
	if snatch:
		c = _moving()
	if c.is_empty():
		return
	p.prompt = "Snatch it" if snatch else "Hook it up"
	p.prompt_action = "shove"
	if Input.is_action_just_pressed("shove"):
		if (c[0] as Vehicle).ghost: # a friend sits in it: his PC lets go of it first
			var s := Share.here()
			s.waiting[s.ent(c[0]).id] = func() -> void:
				if state in [S.REST, S.AWAY] and load == null and _hook().distance_to(_end_of(c[0], c[1])) < 4.0:
					attach(c[0], c[1])
				else:
					s.hand_back(c[0])
			s.want(c[0], "tow")
			return
		attach(c[0], c[1], false, snatch)


## The chase camera swings round to watch, unless the player is looking about.
func _show(p: Player) -> void:
	if p.cam.view == PlayerCamera.View.CHASE and p.cam.look_idle > 0.5:
		var goal := Vector2(0.95, -0.05) if state != S.LIFT or raise < 0.75 else Vector2.ZERO
		p.cam.look = p.cam.look.lerp(goal, 1.0 - exp(-get_physics_process_delta_time() * 2.6))


## Starts picking up a car by its nose (-1) or tail (1). at_once skips to the car hanging on the truck.
func attach(v: Vehicle, s: float, at_once := false, on_the_move := false) -> void:
	rolling = on_the_move
	if v.ai:
		v.ai.queue_free()
		v.ai = null
	own = v.linear_velocity * Vector3(1, 0, 1)
	slack = rolling and (own - truck.linear_velocity).length() > 2.0
	if v is Bike and (v as Bike).fallen:
		(v as Bike).pick_up()
	load = v
	end = s
	v.hitched = true
	v.freeze_mode = RigidBody3D.FREEZE_MODE_KINEMATIC
	v.freeze = true
	v.collision_mask = 0
	v.add_collision_exception_with(truck)
	axle = v.global_transform * Vector3(0, 0, v.d.axles[1 if s < 0.0 else 0])
	start = truck.global_transform.affine_inverse() * v.global_transform if rolling else v.global_transform
	pull = 0.0
	haul = 0.7 + clampf(_hook().distance_to(_end_of(v, s)), 0.0, 3.5) * 0.4
	if at_once:
		_all(1.0)
		state = S.HELD
	else:
		_all(0.0)
		state = S.REACH
		Sfx.at("chain", _hook(), -4.0)
	if not v.stolen:
		v.stolen = true
		Game.stats.cars += 1
		Game.crime(0.4, v.global_position)
		if v.has_meta("stay"): # he knows better than to get out
			pass
		elif v.driver is Npc:
			v.driver.say("pulled")
			_bail(v)
		elif v.has_alarm:
			v.start_alarm()
			Game.world.crowd.owner_alerted(v)


func _all(x: float) -> void:
	reach = x
	low = x
	under = x
	raise = x
	claw = 1.0


## Whoever sat at the wheel stays put until the ride is over, then gets out and has something to say about it.
func _bail(v: Vehicle) -> void:
	var still := 0.0
	while is_instance_valid(v) and v.is_inside_tree() and is_inside_tree() and v.driver is Npc:
		await get_tree().create_timer(0.1).timeout
		if not is_instance_valid(v) or not v.is_inside_tree():
			return
		var pace := (truck if v == load else v).linear_velocity.length()
		still = still + 0.1 if pace < 1.0 and (v != load or state == S.HELD) else 0.0
		if still > 0.5 and v.driver is Npc:
			var n: Npc = v.driver
			n.pulled_out(v, -1.0)


## Lets the car go where it is, at the speed it is moving.
func release() -> void:
	var v := load
	load = null
	state = S.AWAY
	if not is_instance_valid(v):
		return
	v.hitched = false
	truck.get_parent().leave(v)
	v.collision_mask = 1 | 2 | 16
	v.freeze = false
	v.freeze_mode = RigidBody3D.FREEZE_MODE_STATIC
	v.idle_frames = 0
	v.linear_velocity = truck.linear_velocity * 0.94
	v.angular_velocity = Vector3(0, truck.angular_velocity.y, 0)
	v.last_v = v.linear_velocity
	if absf(truck.speed) > 1.6:
		v.coast()
	else:
		v.hold()
	_free(v)
	Sfx.at("clank", v.global_position, -3.0, 0.8)
	if Game.world and Game.world.mission:
		Game.world.mission.dropped(v)
	if v.driver is Nick:
		Share.here().hand_back(v)


## Somebody gets in at the wheel: the car is set down on its wheels, standing still, before it may drive.
func set_down() -> void:
	var v := load
	load = null
	state = S.AWAY
	if not is_instance_valid(v):
		return
	load = v # the pose is worked out from it
	v.global_transform = _pose(0.0).translated(Vector3.UP * 0.05)
	load = null
	v.hitched = false
	v.collision_mask = 1 | 2 | 16
	v.freeze = false
	v.freeze_mode = RigidBody3D.FREEZE_MODE_STATIC
	v.linear_velocity = Vector3.ZERO
	v.angular_velocity = Vector3.ZERO
	v.last_v = Vector3.ZERO
	v.hit_cd = 0.6
	v.idle_frames = 0
	v.reset_physics_interpolation()
	_free(v)
	Sfx.at("clank", v.global_position, -3.0, 0.8)


## The two may touch again once there is room between them, so a dropped car isn't flung off the truck.
func _free(v: Vehicle) -> void:
	while is_instance_valid(v) and is_inside_tree() and v.is_inside_tree() and v != load:
		if v.global_position.distance_to(truck.global_position) > (v.d.length + truck.d.length) * 0.5 + 0.7 or (absf(truck.speed) < 0.3 and v.linear_velocity.length() < 0.3):
			v.remove_collision_exception_with(truck)
			return
		await get_tree().create_timer(0.1).timeout


func _exit_tree() -> void:
	if load and is_instance_valid(load) and load.is_inside_tree():
		release()


## Where the towed car sits: one end on the gear, raised by up to 34 cm, the other axle trailing on the road.
func _pose(lift: float) -> Transform3D:
	var v := load
	var free: float = v.d.axles[1 if end < 0.0 else 0]
	var arm := absf(end * v.d.length * 0.5 - free)
	var at := _hook()
	var ground := truck.global_position.y
	var back := truck.global_transform.basis.z
	back.y = 0.0
	back = back.normalized()
	var dir := axle - at
	dir.y = 0.0
	dir = dir.normalized() if dir.length() > 0.1 else back
	fold = clampf(back.signed_angle_to(dir, Vector3.UP), -1.25, 1.25) # stop short of folding up when reversing
	dir = back.rotated(Vector3.UP, fold)
	axle = Vector3(at.x, ground, at.z) + dir * arm
	var basis := Basis.looking_at(-dir if end < 0.0 else dir)
	basis = basis * Basis(Vector3.RIGHT, 0.34 * lift / arm * (1.0 if end < 0.0 else -1.0))
	return Transform3D(basis, axle - basis * Vector3(0, 0, free))


var fold := 0.0


## Behind a truck somebody else drives: how far the gear is was told, the car hangs on it here.
func _follow() -> void:
	_hum(state in [S.PULL, S.GRAB, S.LIFT, S.LOWER] or (state == S.AWAY and reach > 0.0))
	if not is_instance_valid(load) or raise <= 0.02:
		return
	var v := load
	var free: float = v.d.axles[1 if end < 0.0 else 0]
	var was := v.global_transform * Vector3(0, 0, free)
	var pose := _pose(smoothstep(0.0, 1.0, raise))
	v.freeze_mode = RigidBody3D.FREEZE_MODE_KINEMATIC
	v.freeze = true
	v.global_transform = pose
	var step := (pose * Vector3(0, 0, free) - was).dot(-pose.basis.z) / float(v.d.wheel_radius)
	if not v is Bike:
		for i in ([2, 3] if end < 0.0 else [0, 1]):
			(v.visual.wheels[i].get_child(0) as Node3D).rotation.x -= step


func _physics_process(dt: float) -> void:
	if truck.ghost:
		_follow()
		return
	if state not in [S.REST, S.AWAY] and not is_instance_valid(load):
		load = null
		state = S.AWAY
	dt *= [1.0, 1.45, 2.1, 3.0][Garage.level("winch")]
	if is_instance_valid(load): # buses and garbage trucks come in slowly, less so with a good winch
		dt *= clampf(4200.0 / load.mass, 0.45, 1.0)
	_hum(state in [S.PULL, S.GRAB, S.LIFT, S.LOWER] or (state == S.AWAY and reach > 0.0))
	match state:
		S.REST:
			return
		S.AWAY: # everything folds back up
			claw = move_toward(claw, 0.0 if under > 0.3 else 1.0, dt * 4.0)
			reach = move_toward(reach, 0.0, dt * 1.4)
			raise = move_toward(raise, 0.0, dt * 2.0)
			under = move_toward(under, 0.0, dt * 2.2)
			if under == 0.0:
				low = move_toward(low, 0.0, dt * 1.3)
			if low + reach == 0.0 and claw == 1.0:
				state = S.REST
				Sfx.at("clank", _hook(), -12.0, 1.3)
			return
		S.REACH:
			reach = move_toward(reach, 1.0, dt / (0.4 if slack else 0.95))
			low = move_toward(low, 1.0, dt / 1.2)
			if reach == 1.0:
				_knock(1.0, 0.35 if slack else 0.18)
				state = S.PULL
				if slack: # the line is out and goes tight
					start = truck.global_transform.affine_inverse() * load.global_transform
					haul = 0.7 + clampf(_hook().distance_to(_end_of(load, end)), 0.0, 6.0) * 0.25
		S.PULL:
			pull = move_toward(pull, 1.0, dt / haul)
			low = move_toward(low, 1.0, dt / 1.0)
			claw = move_toward(claw, 0.0, dt * 3.0)
			if pull == 1.0 and low == 1.0:
				state = S.GRAB
		S.GRAB:
			under = move_toward(under, 1.0, dt / 0.75)
			if under == 1.0:
				claw = move_toward(claw, 1.0, dt / 0.35)
				if claw == 1.0:
					_knock(0.85, 0.22)
					state = S.LIFT
					truck.apply_impulse(Vector3.DOWN * truck.mass * 0.5, truck.global_transform.basis.z * truck.d.length * 0.5)
		S.LIFT:
			raise = move_toward(raise, 1.0, dt / 1.2)
			if raise == 1.0:
				_knock(0.7, 0.3)
				state = S.HELD
		S.LOWER:
			raise = move_toward(raise, 0.0, dt / 0.75)
			if raise == 0.0:
				release()
				return
	var v := load
	var free: float = v.d.axles[1 if end < 0.0 else 0]
	var was := v.global_transform * Vector3(0, 0, free)
	var pose := _pose(smoothstep(0.0, 1.0, raise))
	if state == S.REACH:
		pose = truck.global_transform * start if rolling else start
		if slack:
			own = own.move_toward(Vector3.ZERO, get_physics_process_delta_time() * 3.0)
			pose = v.global_transform.translated(own * get_physics_process_delta_time())
		axle = pose * Vector3(0, 0, free)
	elif state == S.PULL:
		pose = (truck.global_transform * start if rolling else start).interpolate_with(pose, smoothstep(0.0, 1.0, pull))
	v.global_transform = pose
	var step := (pose * Vector3(0, 0, free) - was).dot(-pose.basis.z) / float(v.d.wheel_radius)
	for i in ([0, 1] if raise == 0.0 else [1] if end < 0.0 else [0]) if v is Bike else ([0, 1, 2, 3] if raise == 0.0 else [2, 3] if end < 0.0 else [0, 1]):
		(v.visual.wheels[i].get_child(0) as Node3D).rotation.x -= step
	truck.apply_central_force(-truck.linear_velocity * minf(v.mass, 5200.0) * 0.05)
	v.last_v = truck.linear_velocity
	if absf(fold) > 1.2 and absf(truck.speed) > 2.0:
		truck.slip = maxf(truck.slip, 0.4)


## Metal on metal, felt in the cab.
func _knock(pitch: float, shake: float) -> void:
	Sfx.at("clank", _hook(), -2.0, pitch)
	var p := Game.world.player if Game.world else null
	if p and p.car == truck:
		p.cam.shake(shake)


func _hum(on: bool) -> void:
	if on and motor == null:
		motor = Sfx.loop3d("winch", truck, -7.0, 7.0, 60.0)
	elif not on and motor:
		motor.queue_free()
		motor = null
	if motor:
		motor.pitch_scale = 0.82 if state == S.LIFT else 1.0
