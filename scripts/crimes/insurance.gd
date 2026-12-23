class_name CrimeInsurance extends Crime
## The insurance job: the owner wants the car gone, by accident. Each job says how: a crash, a stolen car found stripped, or a wreck in a certain
## place. The less it looks like an accident the less it pays, and somebody who sees you walk away ruins it.
## Options: at (the owner), way (crash, strip, place), to, kind, color, name, line, car (a story car).
const JOBS := [
	{"way": "crash", "kind": "euro", "line": "Hit something. Hard. Then you were never there.", "who": "DENTIST"},
	{"way": "place", "kind": "yacht", "line": "I want it found by the water side of the building site. Dead. It would do that.", "who": "WIDOWER"},
	{"way": "strip", "kind": "sportsedan", "line": "Somebody stole it, and they left it with no glass. You follow?", "who": "LAWYER"},
	{"way": "crash", "kind": "luxury", "line": "My brakes have been funny. Everybody knows my brakes have been funny.", "who": "LANDLORD"},
	{"way": "place", "kind": "exec", "line": "Take it out by the park. Make it look like it lost an argument.", "who": "BROKER"},
	{"way": "strip", "kind": "gt", "line": "It's insured for more than it's worth. So am I. Do the car.", "who": "IMPORTER"},
]
const LOOKS := [["coat", {}], ["brown", {}], ["woman", {}]]
var v: Vehicle
var owner_: Npc
var to := Vector3.INF
var likely := 1.0                         # how much it looks like an accident
var hits := 0
var walk := 0.0
var seen := 0.0
var bang := 0.0
var j := {}


func start() -> void:
	j = JOBS[int(o.get("no", randi())) % JOBS.size()].duplicate()
	var job: String = j.get("kind", "")
	j.merge(o, true)
	if job != "":
		j.kind = job # the place in Free Roam has a kind of its own
	if not o.has("at"):
		o.at = Game.player_pos()
	home = o.at
	if o.has("car"):
		v = m._car(o.car, true)
		_take(v)
		go("drive")
		to = j.get("to", Vector3.INF)
	else:
		owner_ = o.get("man")
		if is_instance_valid(owner_):
			people.append(owner_)
		Game.say(j.who, j.line, 5.0)
		var side := signf(o.at.z - City.cell_pos(City.cell_of(o.at)).z)
		v = car(j.kind, Transform3D(Basis(Vector3.UP, PI * 0.5 * side), Vector3(o.at.x + 7.0, 0, City.cell_pos(City.cell_of(o.at)).z + side * 35.25)), j.get("color", Traffic.COLORS.pick_random()), {"age": 0.0, "open": true})
		v.locked = false
		v.has_alarm = false
		_take(v)
		go("get")
	if j.way == "place" and to == Vector3.INF:
		to = place_away(o.at, 180.0, 460.0)


func _take(c: Vehicle) -> void:
	c.target_car = true
	c.crashed.connect(_crash)


func _crash(dv: float) -> void:
	bang = maxf(bang, dv)


func bar() -> Array:
	return [likely, "Accident"] if stage in ["drive", "walk"] else []


func work(dt: float) -> void:
	if not is_instance_valid(v):
		fail("THE CAR IS GONE" if story else "The car is gone")
		return
	home = v.global_position
	var me := p()
	match stage:
		"get":
			goal("Take the %s. He left it open" % v.spec.name, v.global_position)
			if me.car == v:
				go("drive")
		"drive":
			if Game.wanted > 0:
				likely = maxf(0.15, likely - dt * 0.02)
			_drive(me, dt)
		"walk":
			_walk(me, dt)


func _drive(me: Player, dt: float) -> void:
	if me.car != v and hits == 0 and bang < 1.0 and j.way != "strip":
		goal("Get back in the car", v.global_position)
		return
	match j.way:
		"crash":
			goal(o.get("text", "Crash it. One good one, not ten small ones"))
			if bang > 2.5 and v.hp > 45.0 and bang < 8.5: # a dent here and there looks like somebody was trying
				likely = maxf(0.25, likely - 0.12)
				hits += 1
				bang = 0.0
			if bang >= 8.5 or v.hp <= 30.0:
				_dead("That will do. Get out and walk")
		"place":
			var near := flat(v.global_position, to) < 32.0
			goal("Wreck it here" if near else "Bring it to %s" % j.get("place", where(to)), Vector3.INF if near else to)
			if bang > 2.5:
				if not near:
					likely = maxf(0.25, likely - 0.10)
				bang = 0.0
			if near and v.hp <= 45.0:
				_dead("It's done. Get out and walk")
			elif v.hp <= 0.0 or (not near and v.hp < 22.0):
				fail("IT DIED IN THE WRONG PLACE" if story else "It died in the wrong place")
		"strip":
			var quiet := eyes_on(v.global_position, 24.0) == 0
			if me.car == v:
				goal("Leave it somewhere dark, then take the glass out" if v.linear_velocity.length() > 1.0 or not quiet else "Get out here")
			else:
				goal("Smash it up. Windows, lights, doors (%d of 6)" % mini(6, hits), v.global_position)
				if bang > 0.0:
					bang = 0.0
				var broke := roundi((100.0 - v.hp) / 6.0)
				if broke > hits:
					if not quiet:
						likely = maxf(0.2, likely - 0.08)
					hits = broke
				if hits >= 6:
					_dead("Good. Now walk")
		_:
			pass
	if v.hp <= 0.0 and stage == "drive" and j.way == "crash":
		_dead("That will do. Get out and walk")


func _dead(text: String) -> void:
	v.hp = clampf(v.hp, 4.0, 40.0)
	v.engine_on = false
	Game.notice.emit(text)
	if o.has("wreck_say"):
		m._say(o.wreck_say)
	go("walk")


## Out, and away on foot, and nobody who can say what you looked like.
func _walk(me: Player, dt: float) -> void:
	var gap := flat(me.where(), v.global_position)
	goal("Walk away before anybody looks" if me.car == null else "Get out")
	if me.car == v:
		v.hold()
		walk += dt
		if walk > 25.0:
			fail("THEY FOUND YOU SITTING IN IT" if story else "They found you sitting in it")
		return
	var on_me := 0
	if gap < 26.0:
		for n in Game.world.crowd.npcs:
			if is_instance_valid(n) and n.role == "ped" and n not in people and n.state in [Npc.S.WALK, Npc.S.WAIT, Npc.S.REPORT] and flat(n.global_position, me.global_position) < 11.0 and Game.world.crowd.can_see(n, me.global_position, 11.0):
				on_me += 1
	var police := Game.world.police.sees_player and gap < 40.0
	if on_me > 0 or police:
		seen += dt * (1.0 + float(police) * 2.0) * (1.4 if me.velocity.length() > 4.0 else 1.0)
		likely = maxf(0.0, likely - dt * 0.09)
		tell("Somebody is looking")
		if seen > 5.0:
			fail("SOMEBODY SAW YOU WALK AWAY" if story else "Somebody saw you walk away. No claim, no money")
			return
	if gap > 38.0 and (me.car == null or me.car != v):
		win(roundi(250.0 * lerpf(0.35, 1.15, likely)), "%s." % ("An accident. A terrible accident" if likely > 0.8 else "They'll call it an accident, more or less" if likely > 0.45 else "The insurance man has questions"))
