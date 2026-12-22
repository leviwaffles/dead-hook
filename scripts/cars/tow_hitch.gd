class_name TowHitch extends Node
## The hook on the back of the tow truck: picks a car up by either end and drags it along on its other axle.
var truck: Vehicle
var load: Vehicle
var end := -1.0              # which end is on the hook: -1 nose, 1 tail
var axle := Vector3.ZERO     # where the free axle is on the road


func setup(v: Vehicle) -> void:
	truck = v


func _hook(raise := 0.0) -> Vector3:
	return truck.global_transform * Vector3(0, raise, truck.d.length * 0.5 + 0.2)


func _end_of(v: Vehicle, s: float) -> Vector3:
	return v.global_transform * Vector3(0, 0, s * v.d.length * 0.5)


## The nearest car end the hook could reach, as [vehicle, end], or an empty list.
func _candidate() -> Array:
	var best := []
	var gap := 3.0
	for v: Vehicle in Game.world.traffic.cars:
		if not is_instance_valid(v) or v == truck or v.driver or v.ai or v.kind in ["tow", "step"] or v.linear_velocity.length() > 1.0:
			continue
		for s: float in [-1.0, 1.0]:
			var away := _hook().distance_to(_end_of(v, s))
			if away < gap:
				gap = away
				best = [v, s]
	return best


## Called while the player sits in the truck.
func offer(p: Player) -> void:
	if absf(truck.speed) > 1.6:
		return
	if load:
		p.prompt = "Drop the car"
	else:
		var c := _candidate()
		if c.is_empty():
			return
		p.prompt = "Hook it up"
		if Input.is_action_just_pressed("shove"):
			attach(c[0], c[1])
		p.prompt_action = "shove"
		return
	p.prompt_action = "shove"
	if Input.is_action_just_pressed("shove"):
		release()


func attach(v: Vehicle, s: float) -> void:
	load = v
	end = s
	v.hitched = true
	v.freeze_mode = RigidBody3D.FREEZE_MODE_KINEMATIC
	v.freeze = true
	v.collision_mask = 0
	v.add_collision_exception_with(truck)
	axle = v.global_transform * Vector3(0, 0, v.d.axles[1 if s < 0.0 else 0])
	Sfx.at("block_1", _hook(), -2.0, 0.6)
	Sfx.at("starter", _hook(), -12.0, 0.6)
	if not v.stolen:
		v.stolen = true
		Game.stats.cars += 1
		Game.crime(0.4, v.global_position)
		if v.has_alarm:
			v.start_alarm()
			Game.world.crowd.owner_alerted(v)


func release() -> void:
	var v := load
	load = null
	if not is_instance_valid(v):
		return
	v.hitched = false
	v.collision_mask = 1 | 2 | 16
	v.remove_collision_exception_with(truck)
	v.freeze = false
	v.freeze_mode = RigidBody3D.FREEZE_MODE_STATIC
	v.idle_frames = 0
	v.linear_velocity = truck.linear_velocity
	v.hold()
	Sfx.at("block_1", v.global_position, -2.0, 0.7)
	if Game.world and Game.world.mission:
		Game.world.mission.dropped(v)


func _exit_tree() -> void:
	if load and is_instance_valid(load) and load.is_inside_tree():
		release()


func _physics_process(dt: float) -> void:
	if load == null:
		return
	if not is_instance_valid(load):
		load = null
		return
	var v := load
	var free: float = v.d.axles[1 if end < 0.0 else 0]
	var reach := absf(end * v.d.length * 0.5 - free)
	var at := _hook()
	var ground := truck.global_position.y
	var back := truck.global_transform.basis.z
	back.y = 0.0
	back = back.normalized()
	var dir := axle - at
	dir.y = 0.0
	dir = dir.normalized() if dir.length() > 0.1 else back
	var off := clampf(back.signed_angle_to(dir, Vector3.UP), -1.25, 1.25) # stop short of folding up when reversing
	dir = back.rotated(Vector3.UP, off)
	var was := axle
	axle = Vector3(at.x, ground, at.z) + dir * reach
	var basis := Basis.looking_at(-dir if end < 0.0 else dir)
	basis = basis * Basis(Vector3.RIGHT, 0.34 / reach * (1.0 if end < 0.0 else -1.0))
	v.global_transform = Transform3D(basis, axle - basis * Vector3(0, 0, free))
	var roll := (axle - was).dot(-dir) / float(v.d.wheel_radius) * (1.0 if end < 0.0 else -1.0)
	for i in ([2, 3] if end < 0.0 else [0, 1]):
		(v.visual.wheels[i].get_child(0) as Node3D).rotation.x -= roll
	truck.apply_central_force(-truck.linear_velocity * v.mass * 0.05)
	v.last_v = truck.linear_velocity
	if dt > 0.0 and absf(off) > 1.2 and absf(truck.speed) > 2.0:
		truck.slip = maxf(truck.slip, 0.4)
