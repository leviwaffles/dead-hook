class_name Haul extends Node
## Picking up someone who is out cold: over the shoulder, onto an open bed, or into a trunk or the back of a van.
const REACH := 2.2
const ROOM := {"van": 4, "conversion": 4, "step": 6, "armored": 6, "bus": 8, "boxtruck": 8, "garbage": 8, "ambulance": 4}
var p: Player
var who: Npc                              # over the shoulder now
var lift := 0.0                           # 0 on the ground, 1 on the shoulder
var from := {}                            # the pose they were picked up in
var anchor := Node3D.new()                # where the carrier stands and faces, updated with every drawn frame
var laying: Array[Dictionary] = []        # being lowered into a bed


func _init(player: Player) -> void:
	p = player
	anchor.top_level = true
	anchor.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(anchor)
	process_priority = 3 # after the player and the camera


## Called while on foot. Sets the prompt and acts on the key; true when it has the player's attention instead of a car door.
func run(dt: float) -> bool:
	if who:
		if not is_instance_valid(who):
			who = null
			return false
		lift = minf(1.0, lift + dt / 0.6)
		if not p.can_act():
			return true
		var v := _vehicle()
		p.prompt = _load_words(v) if v else "Put down"
		if lift >= 1.0 and Input.is_action_just_pressed("interact"):
			if v:
				_load(v)
			else:
				drop()
		return true
	if not p.can_act() or p.action != "" or p.blocking:
		return false
	var n := _nearest()
	if n:
		p.prompt = "Pick up"
		if Input.is_action_just_pressed("interact"):
			pick(n)
		return true
	var back := _vehicle()
	var inside: Array[Npc] = []
	if back:
		inside = _aboard(back)
	if back and not back.d.has("bed") and not inside.is_empty():
		p.prompt = "Take them out"
		if Input.is_action_just_pressed("interact"):
			Sfx.at("door_open", back.global_position, -4.0)
			pick(inside.back())
		return true
	return false


## Someone lying within reach whom the player looks at.
func _nearest() -> Npc:
	var best: Npc = null
	var score := 0.80
	var eye := p.cam.eye
	for n in Game.world.crowd.npcs:
		if not is_instance_valid(n) or n.state != Npc.S.DOWN or not n.human.visible or n.human.rag.is_empty():
			continue
		var at := n.lying_at()
		if Vector2(at.x - p.global_position.x, at.z - p.global_position.z).length() > REACH or absf(at.y - p.global_position.y) > 1.6:
			continue
		var dir := (at - eye.origin).normalized()
		var s := maxf((-eye.basis.z).dot(dir), (Vector3(dir.x, 0, dir.z).normalized().dot(p.forward()) - 0.08) if p.cam.outside() else 0.0)
		if s > score:
			score = s
			best = n
	return best


## A stopped vehicle whose bed or back is within reach.
func _vehicle() -> Vehicle:
	var best: Vehicle = null
	var near := 1.25
	for v in Game.world.traffic.cars:
		if not is_instance_valid(v) or v.global_position.distance_squared_to(p.global_position) > 60.0 or v.linear_velocity.length() > 0.8:
			continue
		var l := v.to_local(p.global_position)
		var hw: float = v.d.half_width + (0.15 if v.d.dual else 0.0)
		var end: float = v.d.length * 0.5
		var gap := 9.0
		if v.d.has("bed"): # an open bed can be reached from behind and from both sides
			gap = Vector2(maxf(0.0, absf(l.x) - hw), maxf(maxf(0.0, l.z - end), float(v.d.bed[0]) + 0.2 - l.z)).length()
		elif l.z > end - 0.3:
			gap = Vector2(maxf(0.0, absf(l.x) - hw * 0.8), l.z - end).length()
		var to := v.to_global(Vector3(0, 0, end - 1.0)) - p.global_position
		if gap < near and Vector3(to.x, 0, to.z).normalized().dot(p.forward()) > 0.25:
			near = gap
			best = v
	return best


func _aboard(v: Vehicle) -> Array[Npc]:
	var out: Array[Npc] = []
	for n in Game.world.crowd.npcs:
		if is_instance_valid(n) and n.lies_in == v:
			out.append(n)
	return out


func _room(v: Vehicle) -> int:
	return (2 if v.kind == "tow" else 4) if v.d.has("bed") else int(ROOM.get(v.kind, 2 if v.d.lid else 3))


func _load_words(v: Vehicle) -> String:
	if _aboard(v).size() >= _room(v):
		return "No room in there"
	return "Lay in the bed" if v.d.has("bed") else "Put in the trunk" if v.d.lid else "Put in the back"


func pick(n: Npc) -> void:
	who = n
	laying = laying.filter(func(e: Dictionary) -> bool: return e.who != n)
	_place_anchor()
	var now := n.human.parts_in(anchor.global_transform)
	from = Limp.read(n.human.sk, now)
	n.human.attach(anchor)
	n.human.pose.in_frame = Limp.build(n.human.sk, from)
	n.lies_in = null
	n.human.visible = true
	n.hold(true)
	lift = 0.0
	Sfx.at(Sfx.rand("step", 6), p.global_position, -6.0, 0.7, 4.0)
	Game.crime(0.35, p.global_position)


func _place_anchor() -> void:
	var yaw := p.body_yaw if p.cam.outside() else p.cam.yaw
	anchor.global_transform = Transform3D(Basis(Vector3.UP, yaw), p.get_global_transform_interpolated().origin)


func _process(dt: float) -> void:
	if who and is_instance_valid(who):
		_place_anchor()
		var own := not p.cam.outside() # from the carrier's own eyes the body sits lower and further out, clear of the view
		var to := Limp.shoulder(Vector3(0.38, 1.30, 0.06) if own else Vector3(0.24, 1.50, 0.0), sin(p.stride * PI), absf(sin(p.stride * PI)) * 0.02)
		who.human.pose.in_frame = Limp.build(who.human.sk, Limp.blend(from, Limp.sided(who.human.sk, to), smoothstep(0.0, 1.0, lift)))
	for e: Dictionary in laying.duplicate():
		if not is_instance_valid(e.who) or not is_instance_valid(e.who.lies_in):
			laying.erase(e)
			continue
		e.t = minf(1.0, e.t + dt / 0.7)
		var n: Npc = e.who
		var pose := Limp.blend(e.from, e.to, smoothstep(0.0, 1.0, e.t))
		pose.hip += Vector3.UP * sin(e.t * PI) * 0.18 # over the side, then down
		n.human.pose.in_frame = Limp.build(n.human.sk, pose)
		if e.t >= 1.0:
			laying.erase(e)
			Sfx.at(Sfx.rand("bodyfall", 3), n.lies_in.global_position, -4.0, 0.95, 5.0)


func drop() -> void:
	if who == null:
		return
	var n := who
	who = null
	if not is_instance_valid(n) or n.human.rag.is_empty():
		return
	n.hold(false)
	n.down_age = 0.0
	n.human.release(p.forward() * 1.1 + Vector3.UP * 0.2) # set down in front, not on the player's feet
	Sfx.at(Sfx.rand("bodyfall", 3), p.global_position, -8.0, 0.9, 4.0)


func _load(v: Vehicle) -> void:
	if _aboard(v).size() >= _room(v):
		return
	var n := who
	var place := _aboard(v).size()
	who = null
	n.lies_in = v
	var now := Limp.read(n.human.sk, n.human.parts_in(v.get_global_transform_interpolated()))
	n.human.attach(v)
	n.human.pose.in_frame = Limp.build(n.human.sk, now)
	if not v.d.has("bed"):
		n.human.visible = false
		Sfx.at("door_open", v.global_position, -5.0)
		Sfx.at("door_close", v.global_position, -2.0, 0.85)
		return
	var bed: Array = v.d.bed
	var length: float = bed[1] - bed[0]
	var short := length < 2.05
	var side: float = [0.0, -0.44, 0.44, 0.1][place % 4] * minf(1.0, bed[2])
	# hips: far enough back for the head to clear the front of the bed, on the floor or on whoever lies there already
	var hip := Vector3(side, float(bed[3]) + 0.12 + (0.20 if place > 2 else 0.0), minf(float(bed[0]) + 0.98, float(bed[1]) - (0.55 if short else 0.95)))
	laying.append({"who": n, "from": now, "to": Limp.turned(Limp.sided(n.human.sk, Limp.flat(hip, place, short)), randf_range(-0.07, 0.07)), "t": 0.0})
