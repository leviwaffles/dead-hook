class_name PoliceDriver extends Node
## Pursuit driving: follow the road graph until there is a clear run, then go straight at the player.
var v: Vehicle
var police: Police
var path: PackedVector3Array = []
var replan := 0.0
var stuck := 0.0
var reversing := 0.0
var bail := 0.0
var circling := 0.0           # seconds spent turning hard towards a place it never reaches
var clear_run := false
var beat := Vector3.INF       # where a quiet patrol is heading
var post := false             # part of a roadblock, waiting for the player to reach it
var born := 0
var curious := 0.0            # seconds left to have a look at somebody who turned round
var halt := 0.0               # seconds he has something better to do
var search := Vector3.INF     # where to look once the trail goes cold


func setup(vehicle: Vehicle, p: Police) -> void:
	v = vehicle
	police = p


func _physics_process(dt: float) -> void:
	if v.has_meta("craned") or (Harbor.me and Harbor.me.sinking.has(v)): # nothing he can do about it
		return
	if v.driver == null:
		_wait_for_officer()
		return
	if halt > 0.0:
		halt -= dt
		v.hold()
		return
	if v.hp <= 0.0:
		v.hold()
		_step_out()
		return
	var p := Game.player()
	if p == null:
		return
	if is_instance_valid(Standoff.me) and Standoff.me.parks(v):
		v.hold()
		v.police_lights = true
		if Standoff.me.deal == "":
			_step_out()
		return
	var active := Game.wanted > 0
	if curious > 0.0 and not active:
		_curious(p, dt)
	v.police_lights = active and (v.body_kit != "unmarked" or police.sees_player and v.global_position.distance_to(p.where()) < 40.0) # these come up quietly
	var target := p.where() if police.sees_player or police.last_seen == Vector3.ZERO else police.last_seen
	var here := v.global_position
	if police.sees_player:
		search = Vector3.INF
	elif active:
		var trail := search if search != Vector3.INF else target
		if here.distance_to(trail) < 10.0:
			search = City.held(Vector3(City.avenue_x(trail.x) + randi_range(-1, 1) * City.PX, 0, City.street_z(trail.z) + randi_range(-1, 1) * City.PZ))
		if search != Vector3.INF:
			target = search
	var gap := here.distance_to(target)
	replan -= dt
	if replan <= 0.0:
		replan = 0.7
		_plan(here, target, active)
	var goal := _goal(here, target, p)
	var on_foot := p.car == null
	var want := _speed(goal, gap, p, active)
	if active and police.sees_player and (v.body_kit != "ram" or on_foot) and gap < (13.0 if on_foot else 9.0) and (on_foot or absf(p.car.speed) < 1.5):
		want = 0.0
		bail += dt
		if absf(v.speed) < 1.2 and bail > (0.25 if on_foot else 1.2):
			_step_out()
			return
	else:
		bail = 0.0
	_steer(goal, want, dt)


## Follows at a distance, and takes a closer look at what can be seen from the street.
func _curious(p: Player, dt: float) -> void:
	curious -= dt
	beat = p.where()
	replan = minf(replan, 0.7)
	if v.global_position.distance_to(p.where()) < 20.0 and p.car and (Checkpoint.trouble(p.car) != "" or Sleepers.noise_in(p.car)):
		Game.add_heat(0.8)
	if curious <= 0.0:
		beat = Vector3.INF


func _plan(here: Vector3, target: Vector3, active: bool) -> void:
	var q := PhysicsRayQueryParameters3D.create(here + Vector3.UP * 0.8, target + Vector3.UP * 0.8, 1)
	clear_run = active and here.distance_to(target) < 48.0 and v.get_world_3d().direct_space_state.intersect_ray(q).is_empty()
	if not active:
		if beat == Vector3.INF or here.distance_to(beat) < 25.0:
			beat = City.held(Vector3(City.avenue_x(here.x) + randi_range(-2, 2) * City.PX, 0, City.street_z(here.z) + randi_range(-2, 2) * City.PZ))
		target = beat
	if v is Bike and active and not clear_run and _trail(here):
		return
	path = police.get_parent().traffic.route(here, target)
	var g := Vector3(Waterfront.GATE, 0, Waterfront.WALL)
	if (here.z > Waterfront.WALL) != (target.z > Waterfront.WALL): # in and out of the docks by the gate
		var tr: Traffic = police.get_parent().traffic
		path = PackedVector3Array([g + Vector3(0, 0, 8), g + Vector3(0, 0, -10)]) + tr.route(g + Vector3(0, 0, -11), target) if here.z > Waterfront.WALL else tr.route(here, g + Vector3(0, 0, -11)) + PackedVector3Array([g + Vector3(0, 0, -3), g + Vector3(0, 0, 9), target])
	elif here.z > Waterfront.WALL:
		path = PackedVector3Array([target])
	while path.size() > 1 and (path[0].distance_to(here) < _near(path[0]) or (path[1] - path[0]).dot(here - path[0]) > 0.0):
		path.remove_at(0)


## On two wheels he goes the way the player went, through alleys and between parked cars.
func _trail(here: Vector3) -> bool:
	var c := police.crumbs
	var best := -1
	var near := 16.0
	for i in c.size():
		var gap := c[i].distance_to(here)
		if gap < near and absf(c[i].y - here.y) < 1.5:
			near = gap
			best = i
	if best < 0 or best >= c.size() - 1:
		return false
	path = c.slice(best + 1)
	while path.size() > 1 and path[0].distance_to(here) < 3.5:
		path.remove_at(0)
	return true


## How close counts as reaching a waypoint. Turning into the alley needs a late, square entry.
func _near(p: Vector3) -> float:
	if v is Bike:
		return 3.0
	return 3.5 if absf(p.x) < 7.0 and absf(p.z) < 41.0 and path.size() > 1 and absf(path[1].x) < 1.0 and absf(path[1].z - p.z) > 1.0 else 7.0


func _goal(here: Vector3, target: Vector3, p: Player) -> Vector3:
	if clear_run:
		var lead := clampf(here.distance_to(target) / 26.0, 0.0, 0.9)
		return target + p.velocity_now() * lead
	if path.is_empty():
		return target
	if path[0].distance_to(here) < _near(path[0]) and path.size() > 1:
		path.remove_at(0)
	return path[0]


func _speed(goal: Vector3, gap: float, p: Player, active: bool) -> float:
	var to := v.to_local(goal)
	var ang := absf(atan2(-to.x, -to.z))
	var top := 30.0 if active else 9.0
	if clear_run and p.car:
		top = clampf(p.car.linear_velocity.length() + 1.5 + gap * 0.22, 8.0, 46.0)
	if v.body_kit == "ram" and clear_run and p.car:
		return 40.0 if ang < 0.5 else 12.0 # it doesn't slow down for anybody
	if path.size() > 2 and not clear_run:
		var bend := (path[1] - path[0]).normalized().dot((path[0] - v.global_position).normalized())
		if bend < 0.75 and path[0].distance_to(v.global_position) < maxf(22.0, v.speed * v.speed * 0.06):
			top = minf(top, 8.5)
	return lerpf(top, 6.0, clampf(ang / 1.0, 0.0, 1.0))


func _steer(goal: Vector3, want: float, dt: float) -> void:
	var to := v.to_local(goal)
	var ang := atan2(-to.x, -to.z)
	var space := v.get_world_3d().direct_space_state
	var xf := v.global_transform
	var nose = v.global_position + Vector3.UP * 0.7 - xf.basis.z * (v.d.length * 0.5)
	var reach := 4.0 + absf(v.speed) * 0.75
	var gaps := []
	for a: float in [0.28, 0.0, -0.28]:
		var q := PhysicsRayQueryParameters3D.create(nose, nose - xf.basis.z.rotated(Vector3.UP, a) * reach, 1 | 2 | 4, [v.get_rid()])
		var hit := space.intersect_ray(q)
		var ours: bool = hit and hit.collider is Vehicle and hit.collider.is_player
		gaps.append(reach if not hit or ours else nose.distance_to(hit.position))
	if gaps[1] < reach * 0.9 or gaps[0] < reach * 0.5 or gaps[2] < reach * 0.5:
		ang += 0.65 * signf(gaps[0] - gaps[2] + 0.001) * (1.0 - minf(gaps[0], minf(gaps[1], gaps[2])) / reach)
		want = minf(want, 3.0 + gaps[1] * 1.3)
	circling = circling + dt if absf(ang) > 0.45 and v.speed > 2.0 else 0.0
	if circling > 2.4: # slow right down, the turn gets tighter
		want = minf(want, 3.0)
	if want > 2.0 and absf(v.speed) < 0.8:
		stuck += dt
	else:
		stuck = maxf(0.0, stuck - dt * 2.0)
	if stuck > 1.2:
		stuck = 0.0
		reversing = 1.5
	if reversing > 0.0:
		reversing -= dt
		v.throttle = 0.0
		v.brake = 1.0
		v.steer = -signf(ang)
		v.handbrake = false
		return
	v.steer = clampf(ang * 1.8, -1.0, 1.0)
	var e := want - v.speed
	v.throttle = clampf(e * 0.4, 0.0, 1.0)
	v.brake = clampf(-e * 0.25, 0.0, 1.0) if v.speed > 0.6 else (1.0 if want < 0.3 and v.speed > 0.05 else 0.0)
	v.handbrake = absf(ang) > 1.1 and v.speed > 9.0


func _step_out() -> void:
	bail = 0.0
	v.hold()
	var n := v.driver as Npc
	if n == null:
		return
	n.step_out(v, -1.0)
	n.state = Npc.S.PURSUE
	if v is Bike: # he came alone
		return
	Sfx.at("door_open", v.global_position, -3.0)
	if Game.wanted >= 2:
		var partner := Game.world.crowd.spawn_at(Crowd.COP, "cop", v.door_pos(1.0))
		partner.state = Npc.S.PURSUE


## The officer runs back when the player drives off.
func _wait_for_officer() -> void:
	v.hold()
	if v.hp <= 0.0 or v.is_player:
		return
	var p := Game.player()
	if post:
		var gap := v.global_position.distance_to(p.where())
		if gap > 16.0 and Game.wanted > 0 and Time.get_ticks_msec() - born < 40000 and gap < 260.0:
			v.police_lights = true
			return
		post = false
	for n in police.officers():
		if n.car != v or n.state == Npc.S.DRIVE:
			continue
		var leaving := p.car and n.dist_to_player() > 9.0 and absf(p.car.speed) > 3.0
		if (leaving or Game.wanted == 0) and n.global_position.distance_to(v.global_position) < 30.0:
			var to := v.door_pos(-1.0) - n.global_position
			if to.length() < 1.6 or not leaving:
				if v is Bike and (v as Bike).fallen:
					(v as Bike).pick_up()
				n.ride(v)
				if not v is Bike:
					Sfx.at("door_close", v.global_position, -3.0)
			else:
				n.state = Npc.S.WALK
				n.pace = 5.2
				n.goal = v.door_pos(-1.0)
		elif n.state == Npc.S.WALK and Game.wanted > 0:
			n.state = Npc.S.PURSUE
