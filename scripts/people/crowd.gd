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
var timer := 0.0
var look_i := 0
var thug_cd := 30.0
var pp := Vector3.ZERO


## The pavement graph is worked out on the spot: a node is a block corner, Vector3i(block x, block z, corner 0-3).
func npos(k: Vector3i) -> Vector3:
	return City.cell_pos(Vector2i(k.x, k.y)) + Vector3(57.8 if k.z & 1 else -57.8, 0.15, 31.9 if k.z & 2 else -31.9)


func nlinks(k: Vector3i) -> Array[Vector3i]:
	var out: Array[Vector3i] = [Vector3i(k.x, k.y, k.z ^ 1), Vector3i(k.x, k.y, k.z ^ 2)]
	for n: Vector3i in [Vector3i(k.x + (1 if k.z & 1 else -1), k.y, k.z ^ 1), Vector3i(k.x, k.y + (1 if k.z & 2 else -1), k.z ^ 2)]:
		if absi(n.x) <= City.EDGE and absi(n.y) <= City.EDGE:
			out.append(n)
	return out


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
	if Weather.rain < 0.12 and look[1].has("umbrella"): # nobody carries one open when it is dry
		look = look.duplicate(true)
		look[1].erase("umbrella")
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
		var c := City.cell_of(pp)
		var a := Vector3i(clampi(c.x + randi_range(-1, 1), -City.EDGE, City.EDGE), clampi(c.y + randi_range(-1, 1), -City.EDGE, City.EDGE), randi() % 4)
		var b: Vector3i = nlinks(a).pick_random()
		if _is_crossing(a, b):
			continue
		var p := npos(a).lerp(npos(b), randf_range(0.05, 0.95)) + Vector3(randf_range(-0.5, 0.5), 0, randf_range(-0.5, 0.5))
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
		n.goal = npos(b) + _spread()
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


func _is_crossing(a: Vector3i, b: Vector3i) -> bool:
	return a.x != b.x or a.y != b.y


func next_goal(n: Npc) -> void:
	if n.has_meta("route"): # somebody with somewhere to be
		Regulars.step(n)
		return
	var here := n.node_to
	var options: Array = nlinks(here)
	if options.size() > 1:
		options.erase(n.node_from)
	var to: Vector3i = options.pick_random()
	if _is_crossing(here, to):
		var walking_ns := absf(npos(here).z - npos(to).z) > 5.0
		if Game.world.city.signal_state(walking_ns) != 2:
			n.state = Npc.S.WAIT
			n.timer = 1.0
			return
	n.node_from = here
	n.node_to = to
	n.goal = npos(to) + _spread()


func turn_back(n: Npc) -> void:
	if n.has_meta("route"):
		n.dodge = -n.dodge
		return
	var a := n.node_from
	n.node_from = n.node_to
	n.node_to = a
	n.goal = npos(n.node_to) + _spread()


func nearest_goal(n: Npc) -> void:
	if n.has_meta("route") and not n.get_meta("route").is_empty():
		n.goal = n.get_meta("route")[0]
		return
	var c := City.cell_of(n.global_position)
	var best := Vector3i(c.x, c.y, 0)
	for i in 4:
		var k := Vector3i(c.x, c.y, i)
		if npos(k).distance_squared_to(n.global_position) < npos(best).distance_squared_to(n.global_position):
			best = k
	n.node_from = best
	n.node_to = best
	n.goal = npos(best) + _spread()
	if n.role == "ped":
		n.way_out = Garage.way_out(n.global_position)


func add_driver(v: Vehicle) -> void:
	look_i += 1
	var look: Array = LOOKS[look_i % LOOKS.size()].duplicate(true)
	look[1].erase("umbrella")
	var n := Npc.new()
	n.setup(self, look, "ped")
	npcs.append(n)
	n.ride(v)


## The people who hang about in the yards: put there before they can be seen, and only once a visit.
var posts := {}
func _hang_about() -> int:
	var most: int = [5, 9, 12][Settings.quality]
	var count := 0
	for k: Array in posts.keys():
		var n: Variant = posts[k][0]
		if is_instance_valid(n):
			count += 1
		elif player_gap(posts[k][1]) > 95.0:
			posts.erase(k)
	var c := City.cell_of(pp)
	for x in range(c.x - 1, c.x + 2):
		for z in range(c.y - 1, c.y + 2):
			var list := Game.world.city.spots_in(Vector2i(x, z), "people")
			for i in list.size():
				var at: Vector3 = list[i].at
				var gap := player_gap(at)
				if count >= most or gap > 72.0 or posts.has([x, z, i]) or (gap < 45.0 and _visible(at)):
					continue
				look_i += 1
				var n := spawn_at(LOOKS[look_i % LOOKS.size()], "ped", at)
				n.state = Npc.S.WAIT
				n.timer = 1e9
				var to: Vector3 = list[i].to - at
				n.facing = atan2(-to.x, -to.z)
				n.rotation.y = n.facing
				posts[[x, z, i]] = [n, at]
				count += 1
	return count


# ---------------------------------------------------------------- queries

func nearest_in_front(from: Vector3, dir: Vector3, reach: float, cone: float) -> Npc:
	var best: Npc = null
	var bd := reach
	for n in npcs:
		if not is_instance_valid(n) or n.state in [Npc.S.DOWN, Npc.S.DRIVE] or Sidekick.is_him(n): # the blow is for whoever stands behind him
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
	var at := v.global_position # the nearest doorway on this side of the road
	var o := City.cell_pos(City.cell_of(at))
	var door := Vector3(at.x + 5.5, 0.15, o.z + 30.8 * signf(at.z - o.z)) if absf(at.z - o.z) > 29.0 else Vector3(o.x + 56.8 * signf(at.x - o.x), 0.15, at.z + 5.5)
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
				if (n.role == "mate" and speed < 7.0) or ((v.is_player or v.ai == null) and Sidekick.is_him(n)): # he sees his ride coming, and steps out of its way
					n._clear_of(v)
					continue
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
	for i in range(npcs.size() - 1, -1, -1): # some leave with the vehicle they lie in
		if not is_instance_valid(npcs[i]):
			npcs.remove_at(i)
	for n: Npc in npcs.duplicate():
		if n.state == Npc.S.DRIVE or n.keep or (n.held and (n.lies_in == null or n.lies_in == Game.player().car)):
			continue
		var gap := player_gap(n.global_position)
		if n.tied: # somebody finds them, sooner or later, but not in the garage
			if gap > 170.0 and not Garage.inside(n.lying_at()) and not Warehouse.inside(n.lying_at()) and n.lies_in != Game.world.traffic.tow and n.lies_in != Game.world.traffic.spare:
				if n.has_meta("file"):
					Guests.let_go(n.get_meta("file"), n.lying_at())
				npcs.erase(n)
				n.queue_free()
			continue
		if n.state == Npc.S.DOWN and Garage.holds(n.lying_at()):
			continue
		var limit := 45.0 if n.state == Npc.S.DOWN else 90.0
		if gap > limit and not _visible(n.global_position) and n.role != "cop":
			npcs.erase(n)
			n.queue_free()
			continue
		if n.role in ["ped", "thug"] and n.state != Npc.S.DOWN:
			walkers += 1
	walkers += _hang_about() / 2
	if walkers < target_count():
		_spawn_ped(30.0)
	# wake parked cars that something is about to hit
	for v: Vehicle in Game.world.traffic.cars:
		if not is_instance_valid(v) or v.freeze or v.linear_velocity.length() < 3.0:
			continue
		for o: Vehicle in Game.world.traffic.cars:
			if is_instance_valid(o) and o.freeze and o.global_position.distance_to(v.global_position) < 7.0 + v.linear_velocity.length() * 0.5:
				o.wake()


## Somebody is taken out of a pile: whoever lies against them moves again, and whoever lies on those.
func unpile(who: Npc) -> void:
	var from: Array[Vector3] = [who.lying_at()]
	while not from.is_empty():
		var at: Vector3 = from.pop_back()
		for n: Variant in npcs:
			if not is_instance_valid(n) or n == who or n.state != Npc.S.DOWN or n.held or n.guest or n.rising >= 0.0 or not n.human.still():
				continue
			var q: Vector3 = n.lying_at()
			if Vector2(q.x - at.x, q.z - at.z).length() > 1.3 or q.y < at.y - 0.4 or q.y > at.y + 1.6:
				continue
			n.human.loosen()
			n.down_age = 3.0
			if q.y > at.y + 0.08:
				from.append(q)
