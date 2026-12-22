class_name Police extends Node3D
## Dispatch: how many cars respond, what they can see, and officers getting in and out.
const BLACK := Color(0.02, 0.022, 0.03)
const BLUE := Color(0.20, 0.28, 0.42)

var units: Array[Vehicle] = []
var sees_player := false
var look := 0.0
var dispatch := 0.0
var tip := 0.0
var last_seen := Vector3.ZERO
var patrol_cd := 25.0


func _physics_process(dt: float) -> void:
	if not Game.playing():
		return
	units = units.filter(func(v: Variant) -> bool: return is_instance_valid(v))
	look -= dt
	if look <= 0.0:
		look = 0.2
		_look()
	dispatch -= dt
	tip -= dt
	if tip <= 0.0:
		tip = 3.0
		if Game.wanted > 0 and not Game.spotted: # callers keep phoning in where the car went
			last_seen = Game.player_pos()
	if dispatch <= 0.0:
		dispatch = 2.5
		_dispatch()


func officers() -> Array[Npc]:
	var out: Array[Npc] = []
	for n in Game.world.crowd.npcs:
		if is_instance_valid(n) and n.role == "cop" and n.state != Npc.S.DOWN:
			out.append(n)
	return out


func _sees(from: Vector3, reach: float) -> bool:
	var p := Game.player_pos()
	if from.distance_to(p) > reach:
		return false
	var q := PhysicsRayQueryParameters3D.create(from + Vector3.UP * 1.5, p + Vector3.UP * 1.1, 1)
	return get_world_3d().direct_space_state.intersect_ray(q).is_empty()


func _look() -> void:
	sees_player = false
	for n in officers():
		var at := n.car.global_position if n.state == Npc.S.DRIVE and n.car else n.global_position
		if _sees(at, 44.0 if Game.wanted > 0 else 30.0):
			sees_player = true
			last_seen = Game.player_pos()
			return


## True when an officer has a clear line to the spot.
func witnesses(p: Vector3) -> bool:
	for n in officers():
		var at := n.car.global_position if n.state == Npc.S.DRIVE and n.car else n.global_position
		if at.distance_to(p) < 45.0:
			var q := PhysicsRayQueryParameters3D.create(at + Vector3.UP * 1.5, p + Vector3.UP * 1.1, 1)
			if get_world_3d().direct_space_state.intersect_ray(q).is_empty():
				return true
	return false


func _dispatch() -> void:
	var manned := 0
	for v in units:
		if v.driver or officers().any(func(n: Npc) -> bool: return n.car == v):
			manned += 1
	if manned < Game.wanted and (sees_player or units.is_empty()):
		if spawn_unit(62.0):
			dispatch = 9.0 # the next car takes a while
	for v in units.duplicate():
		var gap = v.global_position.distance_to(Game.player_pos())
		if gap > 95.0 and Game.wanted == 0 or (gap > (70.0 if v.driver == null else 170.0) and not v.is_player):
			units.erase(v)
			Game.world.traffic.remove(v)
	for n in officers():
		if n.state != Npc.S.DRIVE and n.dist_to_player() > 70.0:
			Game.world.crowd.npcs.erase(n)
			n.queue_free()


func spawn_unit(min_gap: float) -> Vehicle:
	var pp := Game.player_pos()
	var best := Vector3.INF
	var heading := Vector3.FORWARD
	var score := 1e9
	var car := Game.player().car if Game.player() else null
	var ahead := -car.global_transform.basis.z if car else Vector3.ZERO
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			for c: Array in [[Vector3(sx * 128.0, 0, sz * City.CZ), Vector3(-sx, 0, 0)], [Vector3(sx * City.CX, 0, sz * 104.0), Vector3(0, 0, -sz)]]:
				var at: Vector3 = c[0] + (c[1] as Vector3).cross(Vector3.UP) * 1.8
				var gap := at.distance_to(pp) + randf() * 25.0
				if ahead.dot((at - pp).normalized()) > 0.3: # come up behind a driver, not head-on out of the fog
					gap += 110.0
				var clear := not Game.world.traffic.cars.any(func(o: Variant) -> bool: return is_instance_valid(o) and o.global_position.distance_to(at) < 9.0)
				if gap > min_gap and gap < score and clear:
					score = gap
					best = at
					heading = c[1]
	# mid-block spots, only where the player cannot see a car appear
	for c: Array in [[Vector3(56, 0, City.CZ), Vector3.RIGHT], [Vector3(-56, 0, City.CZ), Vector3.RIGHT], [Vector3(56, 0, -City.CZ), Vector3.RIGHT], [Vector3(-56, 0, -City.CZ), Vector3.RIGHT], [Vector3(44, 0, City.CZ), Vector3.RIGHT], [Vector3(-44, 0, City.CZ), Vector3.RIGHT], [Vector3(44, 0, -City.CZ), Vector3.RIGHT], [Vector3(-44, 0, -City.CZ), Vector3.RIGHT], [Vector3(0, 0, City.CZ), Vector3.RIGHT], [Vector3(0, 0, -City.CZ), Vector3.RIGHT], [Vector3(City.CX, 0, 0), Vector3.BACK], [Vector3(-City.CX, 0, 0), Vector3.BACK], [Vector3(City.CX + 34.0, 0, City.CZ), Vector3.RIGHT], [Vector3(City.CX + 34.0, 0, -City.CZ), Vector3.RIGHT], [Vector3(-City.CX - 34.0, 0, City.CZ), Vector3.RIGHT], [Vector3(-City.CX - 34.0, 0, -City.CZ), Vector3.RIGHT]]:
		var way: Vector3 = c[1]
		if way.dot(pp - (c[0] as Vector3)) < 0.0:
			way = -way
		var at: Vector3 = c[0] + way.cross(Vector3.UP) * 1.8
		var gap := at.distance_to(pp) + randf() * 25.0
		if ahead.dot((at - pp).normalized()) > 0.3:
			gap += 110.0
		if at.distance_to(pp) < min_gap or gap > score or (at.distance_to(pp) < 80.0 and _open(pp, at)):
			continue
		if not Game.world.traffic.cars.any(func(o: Variant) -> bool: return is_instance_valid(o) and o.global_position.distance_to(at) < 9.0):
			score = gap
			best = at
			heading = way
	if best == Vector3.INF:
		return null
	var v := Game.world.traffic.spawn("sedan", Transform3D(Basis.looking_at(heading), best + Vector3.UP * 0.05), Color(0.62, 0.64, 0.66), {"police": true, "age": 0.15, "color2": BLUE})
	man(v)
	v.linear_velocity = heading * 12.0
	units.append(v)
	return v


func _open(a: Vector3, b: Vector3) -> bool:
	var q := PhysicsRayQueryParameters3D.create(a + Vector3.UP * 1.6, b + Vector3.UP * 1.2, 1)
	return get_world_3d().direct_space_state.intersect_ray(q).is_empty()


func man(v: Vehicle) -> void:
	var n := Npc.new()
	n.setup(Game.world.crowd, Crowd.COP, "cop")
	Game.world.crowd.npcs.append(n)
	n.ride(v)
	v.locked = false
	v.engine_on = true
	v.lights_on = true
	v.police_lights = true
	v.audio_on()
	v.make_spray()
	v.ai = PoliceDriver.new()
	v.ai.setup(v, self)
	v.add_child(v.ai)
