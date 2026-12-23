extends Node3D
## Does each kind settle and go to sleep when parked? Prints the time it takes, or how it is still moving.
func _ready() -> void:
	var f := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var b := BoxShape3D.new()
	b.size = Vector3(2000, 2, 2000)
	cs.shape = b
	cs.position.y = -1.0
	f.add_child(cs)
	add_child(f)
	var cars := {}
	var i := 0
	for kind: String in CarSpecs.ALL:
		var v := Vehicle.new()
		v.setup(kind, Color.RED, 5, {})
		add_child(v)
		v.global_position = Vector3(i * 8.0, 0.05, 0)
		cars[kind] = v
		i += 1
	var at := {}
	for t in 600:
		await get_tree().physics_frame
		for k: String in cars:
			if cars[k].freeze and not at.has(k):
				at[k] = snappedf(t / 60.0, 0.1)
	for k: String in cars:
		var v: Vehicle = cars[k]
		print("%-12s asleep after %s s, speed %.3f turning %.3f idle %d" % [k, at.get(k, "never"), v.linear_velocity.length(), v.angular_velocity.length(), v.idle_frames])
	get_tree().quit()
