class_name Sleepers extends Node
## People who were knocked out come round after a while. In a trunk they bang and shout, in a truck bed they sit up and jump off when it slows
## down, and on the ground they get up and leave.
signal woke(n: Npc)
signal escaped(n: Npc)
const NOISE := 14.0                       # metres at which people on the pavement hear somebody in a trunk
var next := {}                            # who bangs again, and when
var call_cd := 0.0
var told := false                         # the first one this session gets a word of explanation


func _physics_process(dt: float) -> void:
	if not Game.playing():
		return
	call_cd = maxf(0.0, call_cd - dt)
	_exposed(dt)
	for n: Variant in Game.world.crowd.npcs.duplicate():
		if not is_instance_valid(n) or n.state != Npc.S.DOWN or n.rising >= 0.0 or n.ghost:
			continue
		if not n.awake:
			if not n.pinned and (n.tied or n.lies_in is Vehicle or not Garage.holds(n.lying_at())):
				n.out_for -= dt
				if n.out_for <= 0.0:
					wake(n)
			continue
		n.restless += dt
		_mind(n)


## A crash shakes them awake sooner.
func jolt(v: Vehicle, force: float) -> void:
	for n in Game.world.crowd.npcs:
		if is_instance_valid(n) and n.lies_in == v and n.state == Npc.S.DOWN and not n.awake and force > 3.0:
			n.out_for -= force * 3.5


## Whether anybody in there can be heard outside.
static func noise_in(v: Node3D) -> bool:
	return Game.world.crowd.npcs.any(func(n: Variant) -> bool: return is_instance_valid(n) and n.lies_in == v and n.awake and not n.tied)


func wake(n: Npc) -> void:
	var h := Game.world.player.haul
	if n.tied: # awake, and that's all
		n.awake = true
		n.restless = 0.0
		if n.dist_to_player() < 12.0:
			n.spoke = 5.0
			Game.shout(n, Folks.ALL.tied.pick_random(), 1.8)
		woke.emit(n)
		return
	if h.who == n: # over a shoulder: he wriggles free
		h.drop()
		_stand(n)
	elif n.lies_in == null:
		if n.dist_to_player() < 55.0:
			n.rise(_floor(n.lying_at()), "flee")
		return
	else:
		n.awake = true
		n.restless = 0.0
		if n.lies_at == "bed":
			_sit_up(n)
		elif not told and n.lies_in is Vehicle and n.lies_in == Game.player().car:
			told = true
			Game.notice.emit("Somebody woke up back there. The radio covers some of the noise")
	woke.emit(n)


func _sit_up(n: Npc) -> void:
	var h := Game.world.player.haul
	var no := n.lies_no
	var place: Dictionary = Haul.places(n.lies_in, "bed")[no]
	var up := Limp.turned(Limp.sided(n.human.sk, Limp.sat_up(place.hip)), float(place.yaw))
	h.laying.append({"who": n, "from": Limp.read(n.human.sk, n.human.parts_in(n.lies_in.global_transform)), "to": Limp.fit(n.human.sk, up, Haul.room_of(n.lies_in, "bed")), "t": 0.0, "high": 0.0})


func _mind(n: Npc) -> void:
	var v := n.lies_in
	if n.tied:
		_wriggle(n)
		return
	if not is_instance_valid(v):
		return
	var pace := Haul.pace(v) if v is Vehicle else 0.0
	var mine: bool = v is Vehicle and v == Game.player().car
	var shut: bool = n.lies_at == "back" and v is Vehicle and v.d.lid and not lid_up(v)
	# an open lid is a way out at once; a shut trunk holds, anything else only for so long
	if n.lies_at == "back" and v is Vehicle and v.visual.parts != null and lid_up(v) and pace < 2.0:
		if n.restless > 0.7:
			_stand(n)
		return
	if n.lies_at == "bed":
		if n.restless > 1.6 and pace < 4.0:
			_stand(n)
		return
	if not shut and n.restless > (12.0 if v is Dumpster else 40.0) and pace < 7.0:
		if v is Dumpster and not v.open:
			v.swing(true)
		_stand(n)
		return
	next[n] = float(next.get(n, 0.0)) - get_physics_process_delta_time()
	if next[n] > 0.0:
		return
	next[n] = randf_range(1.0, 2.6)
	var at := n.lying_at()
	if at.distance_to(Game.player_pos()) > 60.0:
		return
	Sfx.at("bodyfall_%d" % (randi() % 3), at, -3.0, randf_range(0.75, 0.95), 6.0)
	Sfx.at("block_2", at, -7.0, 0.6, 5.0, randf_range(0.12, 0.3))
	if v is Vehicle:
		v.rock()
	n.spoke = maxf(0.0, n.spoke - 2.0)
	if randf() < 0.45 and n.spoke <= 0.0:
		n.spoke = 6.0
		Game.shout(n, Npc.LINES.trunk.pick_random(), 2.2)
	var covered: bool = mine and Game.world.player.radio != null
	if v is Vehicle and pace < 9.0:
		_heard(at, covered)


## Tied up and awake: a thump now and then, that hardly anybody hears.
func _wriggle(n: Npc) -> void:
	next[n] = float(next.get(n, 1.0)) - get_physics_process_delta_time()
	if next[n] > 0.0:
		return
	next[n] = randf_range(2.5, 5.0)
	var at := n.lying_at()
	if at.distance_to(Game.player_pos()) > 40.0:
		return
	if n.lies_in or n.dist_to_player() < 10.0:
		Sfx.at("bodyfall_%d" % (randi() % 3), at, -15.0, randf_range(0.8, 1.0), 4.0)
	n.spoke = maxf(0.0, n.spoke - 3.5)
	if randf() < 0.25 and n.spoke <= 0.0 and n.dist_to_player() < 8.0:
		n.spoke = 9.0
		Game.shout(n, Folks.ALL.tied.pick_random(), 1.8)
	if n.lies_in is Vehicle and n.lies_at == "back" and Haul.pace(n.lies_in) < 4.0:
		for o in Game.world.crowd.npcs:
			if is_instance_valid(o) and o.role == "ped" and o.state in [Npc.S.WALK, Npc.S.WAIT] and o.global_position.distance_to(at) < 4.0 and randf() < 0.15:
				Game.crime(0.2, at)
				return


## Who lies tied up where anybody can see them, on a seat, in an open bed or on the pavement, will be seen.
var glance := 1.5
func _exposed(dt: float) -> void:
	glance -= dt
	if glance > 0.0:
		return
	glance = 1.5
	for n: Variant in Game.world.crowd.npcs:
		if not is_instance_valid(n) or not n.tied or n.guest or n.state != Npc.S.DOWN or Warehouse.inside(n.lying_at()) or Garage.inside(n.lying_at()):
			continue
		if n.lies_in and ((n.lies_at == "back" and not n.lies_in is Wagon) or (n.lies_in is Vehicle and Tarp.on(n.lies_in)) or (n.lies_in is Vehicle and Haul.pace(n.lies_in) > 9.0)):
			continue
		var at: Vector3 = n.lying_at()
		for o in Game.world.crowd.npcs:
			if is_instance_valid(o) and o != n and o.role in ["ped", "cop"] and o.state in [Npc.S.WALK, Npc.S.WAIT] and o.global_position.distance_to(at) < 9.0 and Game.world.crowd.can_see(o, at, 9.0):
				var to: Vector3 = at - o.global_position
				if o.role == "cop" or to.normalized().dot(Vector3(-sin(o.rotation.y), 0, -cos(o.rotation.y))) > 0.2:
					Game.crime(0.35, at)
					return


static func lid_up(v: Vehicle) -> bool:
	return v.visual.parts != null and v.visual.doors().names(["trunk", "hatch", "gate", "roll"]).any(func(q: String) -> bool: return v.visual.parts.is_open(q))


## People nearby turn round, and one of them may make the call.
func _heard(at: Vector3, covered: bool) -> void:
	var reach := NOISE * (0.5 if covered else 1.0)
	var some := false
	for o in Game.world.crowd.npcs:
		if is_instance_valid(o) and o.state in [Npc.S.WALK, Npc.S.WAIT] and o.role == "ped" and o.global_position.distance_to(at) < reach:
			some = true
			var to: Vector3 = at - o.global_position
			o.facing = atan2(-to.x, -to.z)
			o.rotation.y = o.facing
			if o.state == Npc.S.WALK:
				o.state = Npc.S.WAIT
				o.timer = randf_range(1.2, 2.4)
	if some and call_cd <= 0.0:
		call_cd = 9.0
		if randf() < (0.12 if covered else 0.4):
			Game.crime(0.3, at)


## On their feet beside whatever they lay in.
func _stand(n: Npc) -> void:
	next.erase(n)
	var at := n.lying_at()
	var v := n.lies_in
	if is_instance_valid(v):
		if v is Vehicle:
			var l: Vector3 = v.to_local(at)
			if n.lies_at in ["back", "bed"] and (n.lies_at == "back" or l.z > v.d.length * 0.2):
				l = Vector3(randf_range(-0.6, 0.6), 0, v.d.length * 0.5 + 0.9)
			else:
				l.x = (float(v.d.half_width) + 0.8) * (signf(l.x) if absf(l.x) > 0.1 else 1.0)
			at = v.to_global(l)
		else:
			at = v.to_global(Vector3(1.4, 0, 0))
	var hard := n.role == "thug" or n.courage > 0.75
	n.rise(_floor(at), "fight" if hard and n.lies_in != null and n.dist_to_player() < 9.0 and Game.player().car == null else "flee")
	n.spoke = 0.0
	n.say("woke")
	escaped.emit(n)


func _floor(at: Vector3) -> Vector3:
	var q := PhysicsRayQueryParameters3D.create(at + Vector3.UP * 1.2, at + Vector3.DOWN * 3.0, 1)
	var hit := Game.world.get_world_3d().direct_space_state.intersect_ray(q)
	return hit.position if hit else Vector3(at.x, 0.05, at.z)
