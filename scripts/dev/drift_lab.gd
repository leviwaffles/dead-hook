extends Node3D
## One car on a flat wet plane, no city: godot --headless --fixed-fps 60 --path . res://scenes/drift_lab.tscn
## Prints how each drift goes: peak and held angle, wobble, exit speed, and whether it spun.

func _ready() -> void:
	var floor_ := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var b := BoxShape3D.new()
	b.size = Vector3(6000, 2, 6000)
	cs.shape = b
	cs.position.y = -1.0
	floor_.add_child(cs)
	add_child(floor_)
	print("car    speed style       | peak  held wobble turned  end m/s | release: settled s, off-line deg | verdict")
	for kind: String in (Settings.user_args.get("kinds", "coupe,sedan,tow") as String).split(","):
		for speed: float in [12.0, 20.0, 30.0, 40.0]:
			for style: String in ["tap", "hold", "keys", "flick"]:
				if kind != "coupe" and style != "tap":
					continue
				await _run(kind, speed, style)
	get_tree().quit()


func _run(kind: String, speed: float, style: String) -> void:
	var car := Vehicle.new()
	car.setup(kind, Color.RED, 5, {})
	add_child(car)
	car.global_position = Vector3(0, 0.05, 0)
	car.is_player = true
	car.driver = self
	car.engine_on = true
	for i in 30:
		await get_tree().physics_frame
	car.linear_velocity = Vector3(0, 0, -speed)
	car.last_v = car.linear_velocity
	for i in 10:
		await get_tree().physics_frame
	var peak := 0.0
	var angles: Array[float] = []
	var spun := false
	var dir0 := car.linear_velocity.normalized()
	for i in 150: # 2.5 s of drift
		var t := i / 60.0
		car.throttle = 1.0
		car.steer = -1.0
		car.handbrake = t < 0.4 if style != "hold" else true
		if style == "keys": # a person tapping the key rather than holding it
			car.steer = -1.0 if fmod(t, 0.5) < 0.3 else 0.0
		elif style == "flick" and t > 1.3: # swing it the other way
			car.steer = 1.0
			car.handbrake = t < 1.7
		await get_tree().physics_frame
		var a := _angle(car)
		peak = maxf(peak, absf(a))
		if t > 1.0 and style != "flick":
			angles.append(a)
		if absf(a) > 75.0 and car.linear_velocity.length() > 4.0:
			spun = true
	var end := car.linear_velocity.length()
	var turned := rad_to_deg(dir0.angle_to(car.linear_velocity.normalized()))
	var held := 0.0
	var wob := 0.0
	for a in angles:
		held += a / angles.size()
	for a in angles:
		wob += absf(a - held) / angles.size()
	car.handbrake = false
	car.steer = 0.0
	car.throttle = 0.6
	var settled := -1.0
	var v0 := car.linear_velocity.normalized()
	for i in 150:
		await get_tree().physics_frame
		if absf(_angle(car)) > 75.0 and car.linear_velocity.length() > 4.0:
			spun = true
		if absf(_angle(car)) > 5.0 or absf(car.angular_velocity.y) > 0.25:
			settled = -1.0
		elif settled < 0.0:
			settled = i / 60.0
	print("%-6s %4.0f  %-11s | %5.0f %5.0f %5.1f %6.0f %8.1f | %5.2f %5.0f | %s" % [kind, speed, style, peak, held, wob, turned, end, settled, rad_to_deg(v0.angle_to(car.linear_velocity.normalized())), "SPUN" if spun else "ok"])
	car.queue_free()
	await get_tree().physics_frame


func _angle(car: Vehicle) -> float:
	var f := -car.global_transform.basis.z
	return rad_to_deg(f.signed_angle_to(car.linear_velocity, Vector3.UP)) if car.linear_velocity.length() > 1.0 else 0.0
