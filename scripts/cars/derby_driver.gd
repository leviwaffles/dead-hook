class_name DerbyDriver extends Node
## A man in a lent car with one idea. Backs off after a blow, comes again, and uses the back of the car when somebody is behind him.
var v: Vehicle
var foe: Vehicle
var think := 0.0
var back := 0.0
var stuck := 0.0
var nerve := randf_range(0.6, 1.0)
var late := randf_range(0.0, 0.7)          # not everybody is awake at the count


func struck() -> void:
	if back <= 0.0 and randf() < 0.65:
		back = randf_range(0.7, 1.5)


func _physics_process(dt: float) -> void:
	var d := Derby.me
	if d == null or d.phase != "run" or v.hp <= 0.0 or v.driver == null or d.now() < d.until + late * 1000.0:
		v.hold()
		return
	v.handbrake = false
	think -= dt
	if think <= 0.0 or not is_instance_valid(foe) or foe.hp <= 0.0:
		think = randf_range(3.0, 6.0)
		foe = d.prey(v)
	if foe == null:
		v.hold()
		return
	var gap := v.global_position.distance_to(foe.global_position)
	var to := v.to_local(foe.global_position + foe.linear_velocity * clampf(gap / 24.0, 0.0, 0.8))
	var ang := atan2(-to.x, -to.z)
	if back > 0.0:
		back -= dt
		v.throttle = 0.0
		v.brake = 1.0
		v.steer = -signf(ang) if absf(ang) < 2.4 else clampf(-wrapf(ang - PI, -PI, PI) * 1.8, -1.0, 1.0)
		stuck = stuck + dt if absf(v.speed) < 0.5 else 0.0
		if stuck > 0.6: # against the fence
			stuck = 0.0
			back = 0.0
		return
	if absf(ang) > 2.3 and gap < 15.0: # he is right behind: the trunk will do
		v.throttle = 0.0
		v.brake = 1.0
		v.steer = clampf(-wrapf(ang - PI, -PI, PI) * 1.8, -1.0, 1.0)
	else:
		var l := Derby.base().affine_inverse() * (v.global_position + v.linear_velocity * 0.7)
		var wall := absf(l.x) > Derby.HALF.x - 2.5 or absf(l.z) > Derby.HALF.y - 2.5
		var most := lerpf(9.0, 17.0, nerve) * (1.0 if absf(ang) < 0.5 else 0.55)
		v.steer = clampf(ang * 1.8, -1.0, 1.0)
		if wall and v.speed > 5.0 and absf(ang) > 0.5:
			v.throttle = 0.0
			v.brake = 0.8
		else:
			v.throttle = clampf((most - v.speed) * 0.5, 0.0, 1.0)
			v.brake = 0.0
	if absf(v.speed) < 0.7:
		stuck += dt
		if stuck > 1.0:
			stuck = 0.0
			back = randf_range(0.9, 1.7)
	else:
		stuck = maxf(0.0, stuck - dt * 2.0)
