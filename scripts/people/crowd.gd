class_name Crowd extends Node3D
## Keeps the pavements populated, hands out walking routes, and decides who saw what.
const LOOKS := [
	["jacket", {"hood": true, "cloth": Color(0.05, 0.05, 0.055)}],
	["coat", {"umbrella": true}],
	["denim", {"beanie": true, "mask": true}],
	["woman", {"umbrella": true, "ucol": Color(0.16, 0.015, 0.015)}],
	["brown", {"hood": true, "cloth": Color(0.09, 0.07, 0.05)}],
	["worker", {"umbrella": true, "ucol": Color(0.02, 0.035, 0.08)}],
	["woman2", {"hood": true, "cloth": Color(0.07, 0.06, 0.07)}],
	["denim", {"umbrella": true, "ucol": Color(0.03, 0.05, 0.035)}],
	["coat", {"beanie": true, "tint": Color(0.6, 0.6, 0.65)}],
	["jacket", {"umbrella": true, "tint": Color(0.7, 0.7, 0.7)}],
	["woman2", {"umbrella": true}],
	["brown", {"beanie": true, "mask": true, "tint": Color(0.7, 0.72, 0.8)}],
]
const THUGS := [
	["jacket", {"hood": true, "mask": true, "cloth": Color(0.03, 0.03, 0.035), "tint": Color(0.55, 0.55, 0.6)}],
	["denim", {"hood": true, "mask": true, "cloth": Color(0.05, 0.035, 0.03), "tint": Color(0.6, 0.6, 0.65)}],
]
const OWNER := ["brown", {"beanie": true, "cloth": Color(0.03, 0.03, 0.04)}]
const COP := ["cop", {}]

var npcs: Array[Npc] = []
var nodes: Array[Vector3] = []
var links := {}
var timer := 0.0
var look_i := 0
var thug_cd := 30.0
var pp := Vector3.ZERO


func _ready() -> void:
	_graph()


## Pavement graph: inner ring, the far side of each street, and the crossings between them.
func _graph() -> void:
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			nodes.append(Vector3(sx * 57.8, 0.15, sz * 31.9))  # 0 own corner
			nodes.append(Vector3(sx * 57.8, 0.15, sz * 48.2))  # 1 across the street
			nodes.append(Vector3(sx * 74.2, 0.15, sz * 31.9))  # 2 across the avenue
			nodes.append(Vector3(sx * 74.2, 0.15, sz * 48.2))  # 3 far corner
			nodes.append(Vector3(sx * 124.0, 0.15, sz * 48.2)) # 4 down the street
			nodes.append(Vector3(sx * 74.2, 0.15, sz * 98.0))  # 5 down the avenue
	for i in 4:
		var b := i * 6
		_link(b, b + 1)
		_link(b, b + 2)
		_link(b + 1, b + 3)
		_link(b + 2, b + 3)
		_link(b + 3, b + 4)
		_link(b + 3, b + 5)
	for k in 3:
		_link(k, 6 + k)
		_link(12 + k, 18 + k)
		_link(k, 12 + k)
		_link(6 + k, 18 + k)


func _link(a: int, b: int) -> void:
	# the far pavements are only continuous along their own street
	if absf(nodes[a].x - nodes[b].x) > 100.0 and absf(nodes[a].x) > 70.0:
		return
	if absf(nodes[a].z - nodes[b].z) > 60.0 and absf(nodes[a].z) > 45.0 and absf(nodes[a].x) < 70.0:
		return
	if not links.has(a):
		links[a] = []
	if not links.has(b):
		links[b] = []
	links[a].append(b)
	links[b].append(a)


func player_gap(p: Vector3) -> float:
	return p.distance_to(pp)


func target_count() -> int:
	return [9, 14, 18][Settings.quality]


func populate() -> void:
	pp = Game.player_pos()
	for i in target_count():
		_spawn_ped(12.0)


func _new(look: Array, role: String) -> Npc:
	var n := Npc.new()
	n.setup(self, look, role)
	add_child(n)
	npcs.append(n)
	return n


func spawn_at(look: Array, role: String, p: Vector3) -> Npc:
	var n := _new(look, role)
	n.global_position = p
	n.reset_physics_interpolation()
	nearest_goal(n)
	return n


func _spawn_ped(min_gap: float) -> Npc:
	for tries in 12:
		var a: int = links.keys().pick_random()
		var b: int = links[a].pick_random()
		if _is_crossing(a, b):
			continue
		var p := nodes[a].lerp(nodes[b], randf_range(0.05, 0.95)) + Vector3(randf_range(-0.5, 0.5), 0, randf_range(-0.5, 0.5))
		var gap := p.distance_to(pp)
		if gap < min_gap or gap > 85.0:
			continue
		if min_gap > 20.0 and _visible(p):
			continue
		var thug := Game.hostility > 0.35 and randf() < (Game.hostility - 0.25) * 0.5
		look_i += 1
		var n := _new(THUGS.pick_random() if thug else LOOKS[look_i % LOOKS.size()], "thug" if thug else "ped")
		n.node_from = a
		n.node_to = b
		n.goal = nodes[b] + _spread()
		n.global_position = p
		n.facing = atan2(-(n.goal - p).x, -(n.goal - p).z)
		n.rotation.y = n.facing
		n.reset_physics_interpolation()
		return n
	return null


func _visible(p: Vector3) -> bool:
	var cam := get_viewport().get_camera_3d()
	return cam != null and cam.is_position_in_frustum(p + Vector3.UP) and cam.global_position.distance_to(p) < 60.0


func _spread() -> Vector3:
	return Vector3(randf_range(-0.7, 0.7), 0, randf_range(-0.7, 0.7))


func _is_crossing(a: int, b: int) -> bool:
	return nodes[a].distance_to(nodes[b]) < 18.0


func next_goal(n: Npc) -> void:
	var here := n.node_to
	var options: Array = links[here].duplicate()
	if options.size() > 1:
		options.erase(n.node_from)
	var to: int = options.pick_random()
	if _is_crossing(here, to):
		var walking_ns := absf(nodes[here].z - nodes[to].z) > 5.0
		if Game.world.city.signal_state(walking_ns) != 2:
			n.state = Npc.S.WAIT
			n.timer = 1.0
			return
	n.node_from = here
	n.node_to = to
	n.goal = nodes[to] + _spread()


func turn_back(n: Npc) -> void:
	var a := n.node_from
	n.node_from = n.node_to
	n.node_to = a if a >= 0 else n.node_to
	n.goal = nodes[n.node_to] + _spread()


func nearest_goal(n: Npc) -> void:
	var best := 0
	for i in nodes.size():
		if nodes[i].distance_squared_to(n.global_position) < nodes[best].distance_squared_to(n.global_position):
			best = i
	n.node_from = best
	n.node_to = best
	n.goal = nodes[best] + _spread()


func add_driver(v: Vehicle) -> void:
	look_i += 1
	var look: Array = LOOKS[look_i % LOOKS.size()].duplicate(true)
	look[1].erase("umbrella")
	var n := Npc.new()
	n.setup(self, look, "ped")
	npcs.append(n)
	n.ride(v)


# ---------------------------------------------------------------- queries

func nearest_in_front(from: Vector3, dir: Vector3, reach: float, cone: float) -> Npc:
	var best: Npc = null
	var bd := reach
	for n in npcs:
		if not is_instance_valid(n) or n.state in [Npc.S.DOWN, Npc.S.DRIVE]:
			continue
		var to := n.global_position - from
		to.y = 0.0
		var d := to.length()
		if d < bd and (d < 0.5 or to.normalized().dot(dir) > cone):
			bd = d
			best = n
	return best


func can_see(n: Npc, p: Vector3, reach: float) -> bool:
	if n.global_position.distance_to(p) > reach:
		return false
	var q := PhysicsRayQueryParameters3D.create(n.global_position + Vector3.UP * 1.6, p + Vector3.UP * 1.2, 1)
	return get_world_3d().direct_space_state.intersect_ray(q).is_empty()


## A crime with no officer around: bystanders scatter and one of them makes the call.
func witness(p: Vector3, amount: float) -> void:
	var caller := false
	for n in npcs:
		if not is_instance_valid(n) or n.state in [Npc.S.DOWN, Npc.S.DRIVE] or n.role in ["cop", "thug"]:
			continue
		if not can_see(n, p, 30.0):
			continue
		n.panic(0.0 if caller else amount)
		caller = caller or n.reported_heat > 0.0


func startle(p: Vector3, radius: float) -> void:
	for n in npcs:
		if is_instance_valid(n) and n.state in [Npc.S.WALK, Npc.S.WAIT] and n.global_position.distance_to(p) < radius:
			n.panic(0.0)


## The alarm brought someone running out of the nearest doorway.
func owner_alerted(v: Vehicle) -> void:
	if v.target_car:
		return # the mission stages this one
	if randf() > 0.45 + Game.hostility * 0.5:
		return
	await get_tree().create_timer(randf_range(1.5, 3.5)).timeout
	if is_instance_valid(v):
		send_owner(v)


func send_owner(v: Vehicle) -> Npc:
	var side := signf(v.global_position.z)
	var door := Vector3(v.global_position.x + 5.5, 0.15, (30.8 if absf(v.global_position.z) < City.CZ else 49.4) * side)
	var n := spawn_at(OWNER, "owner", door)
	n.car = v
	n.say("owner")
	n._start_fight()
	return n


# ---------------------------------------------------------------- upkeep

func _physics_process(_dt: float) -> void:
	if not Game.playing():
		return
	pp = Game.player_pos()
	var p := Game.player()
	for v: Vehicle in Game.world.traffic.cars:
		if not is_instance_valid(v) or v.freeze:
			continue
		var speed := v.linear_velocity.length()
		if speed < 2.6:
			continue
		var inv := v.global_transform.affine_inverse()
		var hw: float = v.d.half_width + 0.22
		var hl: float = v.d.length * 0.5 + 0.22
		var lv := inv.basis * v.linear_velocity
		for n in npcs:
			if not is_instance_valid(n) or n.state in [Npc.S.DOWN, Npc.S.DRIVE]:
				continue
			var l := inv * n.global_position
			if absf(l.x) < hw and absf(l.z) < hl and l.y < 1.0 and Vector2(l.x, l.z).dot(Vector2(lv.x, lv.z)) > 0.0:
				n.hit_by_car(v)
		if p.car == null and p.state != Player.State.DOWN:
			var l := inv * p.global_position
			if absf(l.x) < hw and absf(l.z) < hl and l.y < 1.0 and Vector2(l.x, l.z).dot(Vector2(lv.x, lv.z)) > 0.0:
				p.hit_by_car(v)


func _process(dt: float) -> void:
	timer -= dt
	if timer > 0.0 or not Game.playing():
		return
	timer = 0.35
	var walkers := 0
	for n: Npc in npcs.duplicate():
		if not is_instance_valid(n):
			npcs.erase(n)
			continue
		if n.state == Npc.S.DRIVE:
			continue
		var gap := player_gap(n.global_position)
		var limit := 45.0 if n.state == Npc.S.DOWN else 90.0
		if gap > limit and not _visible(n.global_position) and n.role != "cop":
			npcs.erase(n)
			n.queue_free()
			continue
		if n.role in ["ped", "thug"] and n.state != Npc.S.DOWN:
			walkers += 1
	if walkers < target_count():
		_spawn_ped(30.0)
	# wake parked cars that something is about to hit
	for v: Vehicle in Game.world.traffic.cars:
		if not is_instance_valid(v) or v.freeze or v.linear_velocity.length() < 3.0:
			continue
		for o: Vehicle in Game.world.traffic.cars:
			if is_instance_valid(o) and o.freeze and o.global_position.distance_to(v.global_position) < 7.0 + v.linear_velocity.length() * 0.5:
				o.wake()
