class_name Hunter extends PoliceDriver
## Two of Costa's men in a black car. They run the player down, get out with crowbars, and get back in when the player drives off.
signal finished(how: String)     # beaten, lost or done
var men: Array[Npc] = []
var second: Npc                  # riding along, or on foot
var lost_for := 0.0
var greeted := false
var over := false
var age := 0.0
var called := "COSTA'S MAN"      # who speaks
var greeting := ""               # instead of the usual words
var blocked := 0.0               # seconds stuck behind something close to the player


func start(vehicle: Vehicle, p: Police) -> void:
	setup(vehicle, p)
	var tr := Game.world.traffic
	for i in 2:
		var n := Game.world.crowd.spawn_at(Crowd.THUGS[i], "thug", v.global_position + Vector3(0, 0.1, 0))
		n.keep = true
		n.hp = 82.0
		men.append(n)
	men[0].ride(v)
	men[1].ride(v, 1.0)
	second = men[1]
	v.keep = true
	v.engine_on = true
	v.locked = false
	v.audio_on()
	v.make_spray()
	v.ai = self
	v.add_child(self)
	tr.recent.append(v.kind)


func standing() -> Array[Npc]:
	return men.filter(func(n: Variant) -> bool: return is_instance_valid(n) and n.state != Npc.S.DOWN)


func _end(how: String) -> void:
	if over:
		return
	over = true
	for n in men:
		if is_instance_valid(n):
			n.keep = false
	v.keep = false
	v.stolen = true # it can be cleared away once it is far off
	v.hold()
	finished.emit(how)


func _physics_process(dt: float) -> void:
	if over:
		return
	age += dt
	var p := Game.player()
	if p == null or not Game.playing():
		return
	var gap := v.global_position.distance_to(p.where())
	if standing().is_empty():
		_end("beaten")
		return
	if p.state == Player.State.DOWN:
		_end("done")
		return
	lost_for = lost_for + dt if gap > 170.0 else maxf(0.0, lost_for - dt)
	if lost_for > 9.0 or age > 240.0 and gap > 60.0:
		_end("lost")
		return
	if v.driver == null:
		_on_foot(p)
		return
	if v.hp <= 0.0:
		_all_out()
		return
	v.lights_on = gap < 65.0 # they come up dark
	replan -= dt
	if replan <= 0.0:
		replan = 0.6
		_plan(v.global_position, p.where(), true)
	var goal := _goal(v.global_position, p.where(), p)
	var want := _speed(goal, gap, p, true)
	var walking := p.car == null
	if gap < 30.0 and not greeted:
		greeted = true
		var n: Npc = standing()[0]
		Game.shout(n, greeting if greeting != "" else Npc.LINES.costa.pick_random(), 2.6, called)
	if gap < (14.0 if walking else 9.5) and (walking or absf(p.car.speed) < 1.5):
		want = 0.0
		bail += dt
		if absf(v.speed) < 1.5 and bail > (0.1 if walking else 0.8):
			_all_out()
			return
	else:
		bail = 0.0
	var parked := walking or absf(p.car.speed) < 3.0
	blocked = blocked + dt if absf(v.speed) < 1.5 and gap < 28.0 and parked and age > 3.0 else maxf(0.0, blocked - dt * 0.5)
	if blocked > 2.0: # can't get the car any closer
		blocked = 0.0
		_all_out()
		return
	_steer(goal, want, dt)


func _all_out() -> void:
	bail = 0.0
	v.hold()
	var side := -1.0
	for n in standing():
		if n.state == Npc.S.DRIVE and n.car == v:
			n.step_out(v, side)
			n.armed = side > 0.0 or Game.night != 0 or randf() < 0.55
			if not n.armed:
				n.gun = "revolver"
			n.human.tool(true if n.armed else n.gun)
			n._start_fight()
			n.timer = 1e9
		side = 1.0
	Sfx.at("door_open", v.global_position, -3.0)


func _on_foot(p: Player) -> void:
	v.hold()
	var usable := v.hp > 0.0 and not v.is_player
	var leaving := p.car != null and absf(p.car.speed) > 3.0 and p.where().distance_to(v.global_position) > 14.0
	for n in standing():
		if n.state == Npc.S.DRIVE:
			continue
		if usable and leaving:
			var side := -1.0 if n == men[0] or not men[0] in standing() else 1.0
			if n.global_position.distance_to(v.door_pos(side)) < 1.7:
				n.human.tool(false)
				n.ride(v, side)
				Sfx.at("door_close", v.global_position, -3.0)
			else:
				n.state = Npc.S.WALK
				n.pace = 5.0
				n.goal = v.door_pos(side)
		elif n.state != Npc.S.FIGHT and n.stun <= 0.0 and n.dist_to_player() < 29.0:
			n._start_fight()
			n.timer = 1e9
		elif not usable and n.dist_to_player() > 60.0:
			lost_for += get_physics_process_delta_time()
