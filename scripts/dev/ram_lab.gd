extends Node3D
## Straight-line speed, corner grip and ramming for every vehicle on a flat plane, no city.
## godot --headless --fixed-fps 60 --path . res://scenes/ram_lab.tscn -- --test --kinds=a,b
func _ready() -> void:
	var f := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var b := BoxShape3D.new()
	b.size = Vector3(9000, 2, 9000)
	cs.shape = b
	cs.position.y = -1.0
	f.add_child(cs)
	add_child(f)
	for kind: String in str(Settings.user_args.get("kinds", ",".join(CarSpecs.ALL.keys()))).split(","):
		await _run(kind)
	get_tree().quit()


func _car(kind: String, at: Vector3, yaw := 0.0, driven := true) -> Vehicle:
	var v := Vehicle.new()
	v.setup(kind, Color.RED, 5, {})
	add_child(v)
	v.global_transform = Transform3D(Basis(Vector3.UP, yaw), at)
	if driven:
		v.is_player = true
		v.driver = self
		v.engine_on = true
	return v


func _wait(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


func _run(kind: String) -> void:
	var v := _car(kind, Vector3(0, 0.05, 0))
	await _wait(40)
	v.throttle = 1.0
	var to60 := -1.0
	for i in 1500:
		await get_tree().physics_frame
		if to60 < 0.0 and v.speed > 26.8:
			to60 = i / 60.0
	var top := v.speed * 2.237
	v.linear_velocity = -v.global_transform.basis.z * 22.0
	v.throttle = 0.35
	v.steer = -1.0
	await _wait(60)
	var h := v.linear_velocity
	await _wait(60)
	var g := absf(h.signed_angle_to(v.linear_velocity, Vector3.UP)) * v.linear_velocity.length() / 9.8
	var lean := rad_to_deg(v.global_transform.basis.y.angle_to(Vector3.UP))
	v.queue_free()
	# into a parked sedan's side at 20 m/s (45 mph)
	var o := _car("sedan", Vector3(3000, 0.05, -14), PI * 0.5, false)
	var a := _car(kind, Vector3(3000, 0.05, 6))
	await _wait(150)
	var parked := o.freeze
	o.wake()
	a.linear_velocity = Vector3(0, 0, -20)
	a.last_v = a.linear_velocity
	a.throttle = 1.0
	await _wait(75)
	var after := a.linear_velocity.length()
	await _wait(75)
	print("%-12s 0-60 %5.1f s  top %4.0f mph  corner %.2f g lean %4.1f | ram: keeps %4.1f of 20 m/s, sedan thrown %5.1f m, own health %3.0f, sedan %3.0f slept %s upright %s" % [kind, to60, top, g, lean, after, o.global_position.distance_to(Vector3(3000, 0.05, -14)), a.hp, o.hp, parked, a.global_transform.basis.y.y > 0.8])
	a.queue_free()
	o.queue_free()
	await _wait(2)
