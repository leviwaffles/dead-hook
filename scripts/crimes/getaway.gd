class_name CrimeGetaway extends Crime
## The getaway: wait outside with the engine on and nobody looking your way. Three robbers pile in, then lose the police. They shout, they argue,
## one drops the bag, and each hard knock comes out of your share. Options: at, out, name, looks, names, wrong (they go back in), bags, to, lines.
const JOBS := [
	{"name": "the savings and loan", "worth": 1.15, "come": "Go go go go go!"},
	{"name": "the check-cashing place", "worth": 1.0, "come": "Drive! Why aren't we driving?"},
	{"name": "the fur store", "worth": 1.05, "come": "She bit me! The mannequin lady bit me!"},
	{"name": "the coin dealer", "worth": 0.95, "come": "It's all pennies! Go anyway!"},
	{"name": "the betting shop", "worth": 1.1, "come": "They know my name! How do they know my name?"},
]
const DIRECTIONS := ["Left! Left! No, my left!", "Right here! You missed it. You missed it.", "Not this street! They know this street!", "Straight! What are you waiting for? Straight!", "Turn around! Don't turn around!", "Is that a cop? That's a mailbox.", "I get sick in the back. I said that. I said that at the meeting.", "Who's got the bag? You've got the bag. Who's got the bag?", "Slow down! Speed up!", "I told you masks. Nobody listens."]
const LOOKS := [["jacket", {"hood": true, "mask": true}], ["denim", {"beanie": true, "mask": true}], ["brown", {"beanie": true, "mask": true}]]
var gang: Array = []
var v: Vehicle
var share := 1.0
var wait := 0.0
var shout_cd := 5.0
var last_hp := 100.0
var bag: Junk
var dropped_it := false
var bell: Node3D
var loud := 0.0
var back := 0                             # how often they still go back in
var to := Vector3.INF
var j := {}


func start() -> void:
	j = JOBS[int(o.get("no", randi())) % JOBS.size()].duplicate()
	var job: String = j.get("kind", "")
	j.merge(o, true)
	if job != "":
		j.kind = job # the place in Free Roam has a kind of its own
	home = o.at
	back = 1 if o.has("wrong") else 0
	go("wait")


func bar() -> Array:
	return [share, "Your share"] if stage in ["in", "drive"] else []


static func fits(c: Vehicle) -> bool:
	return c.d.has("bench") or (c.d.has("hold") and not c.d.lid)


func work(dt: float) -> void:
	var me := p()
	var door: Vector3 = (o.at as Vector3) + (o.out as Vector3) * 0.9
	match stage:
		"wait":
			var ok := me.car != null and me.car.engine_on and flat(me.car.global_position, o.at) < 17.0 and me.car.linear_velocity.length() < 0.8
			if me.car and me.car.is_police and ok:
				tell("Not in a police car. They'd never come out")
				ok = false
			elif me.car and not fits(me.car):
				tell("Three of them won't fit in this")
				ok = false
			goal("Wait outside %s with the engine on" % j.name if ok else "Park outside %s with the engine on" % j.name, o.at)
			if ok and Game.wanted > 0:
				tell("Not with the police looking for you")
				return
			if not ok:
				return
			if Game.world.police.witnesses(me.car.global_position):
				loud += dt
				tell("A patrol car. Look bored")
			wait += dt
			v = me.car
			if wait > float(o.get("wait", 14.0)):
				_out(door)
		"in":
			if not is_instance_valid(v) or me.car != v:
				goal("Get back in the car", v.global_position if is_instance_valid(v) else door)
				if t > 40.0:
					fail("THEY TOOK THE BUS" if story else "They took the bus")
				return
			goal("Let them get in. Don't move")
			_boarding(dt)
		"back":
			goal("They took the wrong bag. Wait")
			if t > 9.0:
				_out(door)
		"drive":
			_drive(me, dt)
		"bag":
			_drive(me, dt)


func _out(door: Vector3) -> void:
	var names: Array = o.get("names", ["ROBBER", "ROBBER", "ROBBER"])
	for i in 3:
		var side := (o.out as Vector3).cross(Vector3.UP) * (i - 1) * 0.9
		if gang.size() > i and is_instance_valid(gang[i]):
			gang[i].visible = true
			gang[i].global_position = door + side + Vector3.UP * 0.05
			gang[i].reset_physics_interpolation()
			continue
		var n := man(o.get("looks", LOOKS)[i], "mate", door + side)
		n.nick = names[i]
		n.hp = 70.0
		gang.append(n)
	last_hp = v.hp
	Game.shout(gang[0], j.come if back > 0 or not o.has("again") else o.again, 2.6, names[0])
	if bell == null:
		bell = sound("car_alarm", o.at + Vector3.UP * 3.0, -5.0)
		alert(1)
	go("in")


func _boarding(_dt: float) -> void:
	var seats := [1.0, 2.0, 3.0]
	if Joint.extra() > 0 and v.d.has("bench"): # one of us may be sitting there already
		var there := Joint.mates().filter(func(n: Nick) -> bool: return n.car == v).map(func(n: Nick) -> int: return n.seat)
		seats = [1.0, 2.0, 3.0, 4.0].filter(func(s: float) -> bool: return int(s) not in there)
		if seats.size() < 3:
			tell("There is no room for three. Somebody has to get out")
			return
	var all_in := true
	for i in 3:
		var n: Npc = gang[i]
		if not is_instance_valid(n) or n.state == Npc.S.DOWN:
			fail("ONE OF THEM WENT DOWN" if story else "One of them went down. The others ran")
			return
		if n.state == Npc.S.DRIVE:
			continue
		all_in = false
		var s := 1.0 if i != 1 else -1.0
		var at := v.door_pos(s) + v.global_basis.z * (0.0 if i == 0 else 1.0)
		if v.linear_velocity.length() > 2.0:
			tell("They aren't in yet")
		if walk_to(n, at, 4.6, 1.5) and v.linear_velocity.length() < 2.0:
			n.ride(v, seats[i])
			Sfx.at("door_close", v.global_position, -3.0)
		elif t > 9.0 and flat(n.global_position, at) < 6.0 and v.linear_velocity.length() < 2.0: # round the wrong side of a lamp post
			n.ride(v, seats[i])
	if t > 60.0:
		fail("THEY GAVE UP ON YOU" if story else "They gave up on you")
		return
	if not all_in:
		return
	if back > 0: # the wrong bag
		back -= 1
		m._say(o.wrong)
		for i in 3:
			var n: Npc = gang[i]
			n.step_out(v, 1.0 if i != 1 else -1.0)
			n.role = "mate"
			n.state = Npc.S.WAIT
			n.timer = 1e9
			n.visible = false
			n.global_position = (o.at as Vector3) - (o.out as Vector3) * 3.0
		go("back")
		return
	alert(o.get("wanted", 2))
	to = o.get("to", Vector3.INF)
	if to == Vector3.INF:
		to = place_away(o.at, 320.0, 640.0)
	last_hp = v.hp
	go("drive")


func _drive(me: Player, dt: float) -> void:
	if not is_instance_valid(v) or v.hp <= 0.0:
		fail("NOBODY GETS AWAY IN THAT" if story else "Nobody gets away in that")
		return
	home = v.global_position
	if v.hp < last_hp - 0.5:
		var hurt := clampf((last_hp - v.hp) / v.spec.hurt * 0.012, 0.02, 0.18)
		share = maxf(0.0, share - hurt)
		if hurt > 0.05 and shout_cd < 8.0:
			shout_cd = 6.0
			_yell(["My neck! My neck!", "That's coming out of your end!", "Did you even take a test?"].pick_random())
		if share <= 0.05:
			fail("THEY KEPT YOUR SHARE" if story else "They kept your share")
			return
	last_hp = v.hp
	if me.car != v:
		goal("Get back in the car", v.global_position)
		if stage != "bag" and flat(me.where(), v.global_position) > 60.0:
			away += dt
			if away > 12.0:
				fail("YOU LEFT THEM IN THE CAR" if story else "You left them sitting in the car")
			return
	shout_cd -= dt
	if shout_cd <= 0.0 and m.chatter.is_empty():
		shout_cd = randf_range(9.0, 15.0)
		_yell(o.get("lines", DIRECTIONS).pick_random())
	if not dropped_it and t > 14.0 and v.linear_velocity.length() > 5.0 and not o.get("no_bag", false):
		dropped_it = true
		bag = Junk.treasure("bag", "bag of money", v.to_global(Vector3(1.6, 1.0, 0.6)))
		bag.goods = "crime"
		bag.hot = true
		bag.release(v.linear_velocity * 0.5 + v.global_basis.x * 2.0, Vector3(3, 2, 0), false)
		bits.append(bag)
		_yell(o.get("bag_line", "The bag! I dropped the bag!"))
		stage = "bag"
	if stage == "bag":
		if not is_instance_valid(bag):
			stage = "drive"
		elif bag.lies_in or me.haul.thing == bag or Loads.taken(bag):
			if bag.lies_in:
				share = minf(1.25, share + 0.25)
				_yell("He got it! He got the bag!")
				stage = "drive"
		elif gap(bag.global_position) > 170.0:
			_yell("Forget it. Forget the bag. I hate this job.")
			share = maxf(0.1, share - 0.25)
			bits.erase(bag)
			if bag.body:
				bag.body.queue_free()
			else:
				bag.queue_free()
			bag = null
			stage = "drive"
	if Game.wanted > 0:
		goal("Lose the police%s" % (". Or go back for the bag" if stage == "bag" else ""), bag.global_position if stage == "bag" and is_instance_valid(bag) else Vector3.INF)
		return
	if me.car != v:
		return
	goal(o.get("text", "Drop them off, %s" % where(to)), to)
	if flat(v.global_position, to) < 11.0 and v.linear_velocity.length() < 1.6:
		for i in gang.size():
			var n: Npc = gang[i]
			if is_instance_valid(n) and n.state == Npc.S.DRIVE:
				n.step_out(v, 1.0 if i != 1 else -1.0)
				n.role = "ped"
		win(roundi(640.0 * float(j.get("worth", 1.0)) * share), "Your end of it.")


func _yell(text: String) -> void:
	var up := gang.filter(func(n: Variant) -> bool: return is_instance_valid(n) and n.state == Npc.S.DRIVE)
	if not up.is_empty():
		var n: Npc = up.pick_random()
		Game.shout(n, text, 2.6, n.nick)


func quit() -> void:
	if not over:
		for i in gang.size():
			var n: Variant = gang[i]
			if is_instance_valid(n) and n.state == Npc.S.DRIVE and is_instance_valid(n.car) and not story:
				n.step_out(n.car, 1.0 if i != 1 else -1.0)
				n.role = "ped"
			elif is_instance_valid(n) and not n.visible:
				n.visible = true
	super()
