class_name Runner extends PoliceDriver
## A driver the story sends somewhere: keeps to a route when followed, or runs from the player when hunted.
var stops: Array[Vector3] = []
var fleeing := false
var top := 12.0
var give_up := 48.0          # car condition at which a hunted driver stops
var arrived := false
var steady := false          # keeps his pace whoever is watching
var far := false             # out where the streets aren't there: moved along his route by hand


func _physics_process(dt: float) -> void:
	if v == null or v.driver == null:
		return
	if arrived or v.hp <= (give_up if fleeing else 0.0):
		arrived = true
		v.hold()
		return
	var here := v.global_position
	var gap := here.distance_to(Game.player_pos())
	if far != (gap > (150.0 if far else 165.0)):
		_far(not far)
	if fleeing and (stops.is_empty() or here.distance_to(stops[0]) < 26.0):
		stops = [_away(here)]
	if stops.is_empty():
		arrived = true
		return
	if here.distance_to(stops[0]) < (12.0 if stops.size() > 1 else 7.0):
		stops.remove_at(0)
		path = []
		replan = 0.0
		return
	replan -= dt
	if replan <= 0.0:
		replan = 0.7
		path = police.get_parent().traffic.route(here, stops[0])
		while path.size() > 1 and (path[0].distance_to(here) < 7.0 or (path[1] - path[0]).dot(here - path[0]) > 0.0):
			path.remove_at(0)
	if path.size() > 1 and path[0].distance_to(here) < 7.0:
		path.remove_at(0)
	var goal: Vector3 = path[0] if path.size() > 0 else stops[0]
	var way := goal - here
	way.y = 0.0
	if way.length() > 2.0:
		goal += way.normalized().cross(Vector3.UP) * 1.8
	# eases off when the player drops back, so nobody is lost to one bad corner
	var want := top if steady else top * (lerpf(1.0, 0.5, clampf((gap - 45.0) / 70.0, 0.0, 1.0)) if fleeing else lerpf(1.0, 0.35, clampf((gap - 60.0) / 45.0, 0.0, 1.0)))
	if far:
		var step := (goal - here).normalized() * want * dt
		v.freeze = true
		v.linear_velocity = Vector3.ZERO
		v.global_position = Vector3(here.x + step.x, 0.05, here.z + step.z)
		if step.length() > 0.001:
			v.global_basis = Basis.looking_at(Vector3(step.x, 0, step.z))
		v.reset_physics_interpolation()
		return
	if path.size() > 1:
		var bend := (path[1] - path[0]).normalized().dot(way.normalized())
		if bend < 0.75 and way.length() < maxf(20.0, v.speed * v.speed * 0.06):
			want = minf(want, 8.5)
	var l := v.to_local(goal)
	_steer(goal, lerpf(want, 6.0, clampf(absf(atan2(-l.x, -l.z)), 0.0, 1.0)), dt)


func _far(on: bool) -> void:
	if v.hitched:
		return
	far = on
	v.freeze = on
	if not on:
		v.linear_velocity = -v.global_basis.z * top * 0.6
		v.angular_velocity = Vector3.ZERO
		v.last_v = v.linear_velocity


## A crossing a few streets off, on the far side from the player.
func _away(here: Vector3) -> Vector3:
	var best := here
	var score := -1e9
	for i in 10:
		var c := City.held(Vector3(City.avenue_x(here.x) + randi_range(-2, 2) * City.PX, 0, City.street_z(here.z) + randi_range(-2, 2) * City.PZ))
		if c.distance_to(here) < 70.0:
			continue
		var s := c.distance_to(Game.player_pos()) + randf() * 60.0 + (c - here).normalized().dot(-v.global_transform.basis.z) * 70.0
		if s > score:
			score = s
			best = c
	return best
