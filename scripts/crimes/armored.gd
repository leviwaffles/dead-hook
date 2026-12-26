class_name CrimeArmored extends Crime
## The armored car: follow its round, ram it until it stops, deal with two guards, hook it, bring it to the yard and open it with the crowbar.
## Options: at, stops, bags.
const COLORS := [Color(0.34, 0.36, 0.33), Color(0.10, 0.16, 0.26), Color(0.42, 0.40, 0.34), Color(0.22, 0.10, 0.09), Color(0.16, 0.22, 0.18)]
const LINES := [["GUARD", "Step away from the vehicle. The other vehicle. All the vehicles."], ["GUARD", "Eleven years, nobody ever hit us. Eleven!"], ["GUARD", "There's nothing in it. It's laundry day."], ["GUARD", "You're making this very difficult to write up."], ["GUARD", "Sir, this is an armored car. The clue is in the name."]]
var truck: Vehicle
var met := false                          # it has been on the road: when it is gone now, it is gone
var guards: Array = []
var bags := 0
var took := 0
var clock := -1.0
var lost := 0.0
var warned := false


func start() -> void:
	home = o.at
	go("find")


func bar() -> Array:
	return [clampf((truck.hp - 48.0) / 52.0, 0.0, 1.0), "Armored car"] if stage == "ram" and is_instance_valid(truck) else []


func work(dt: float) -> void:
	if not met:
		goal("Find the armored car near %s" % where(o.at), o.at)
		if flat(p().where(), o.at) < 150.0:
			var stops: Array = o.stops.map(func(c: Variant) -> Vector3: return Tasks._crossing(c)) if o.has("stops") else loop_from(o.at, 3, 2)
			var at := City.held(Vector3(City.PX * roundf(o.at.x / City.PX), 0, City.street_z(o.at.z)))
			truck = runner("armored", at, Vector3(signf(stops[0].x - at.x) if absf(stops[0].x - at.x) > 1.0 else 1.0, 0, 0), o.get("color", COLORS.pick_random()), stops, 9.0, {"age": 0.2})
			truck.target_car = true
			met = true
			o.route = stops
			go("ram")
		return
	if not is_instance_valid(truck):
		fail("IT GOT AWAY" if story else "The armored car got away")
		return
	home = truck.global_position
	var tow := Game.world.traffic.tow
	if tow.hp <= 0.0 and stage in ["ram", "hook", "home"]:
		fail("YOUR TRUCK IS DEAD" if story else "Your truck is dead")
		return
	if flat(truck.global_position, p().where()) > (290.0 if gap(truck.global_position) < 70.0 else 240.0):
		lost += dt
		if lost > 12.0:
			fail("IT GOT AWAY" if story else "The armored car got away")
			return
	else:
		lost = 0.0
	match stage:
		"ram":
			goal(o.get("text", "Ram the armored car until it stops"), truck.global_position)
			var r := truck.ai as Runner
			if truck.hp < 97.0 and r and not r.fleeing:
				r.fleeing = true
				r.top = 15.0
				alert(2)
			if r and r.arrived and truck.hp > 48.0:
				r.arrived = false
				r.stops.assign(o.route)
			if truck.hp <= 48.0:
				truck.hp = maxf(truck.hp, 20.0)
				if r:
					r.queue_free()
				truck.ai = null
				truck.hold()
				alert(3)
				go("stop")
		"stop":
			goal("It's stopping", truck.global_position)
			truck.hold()
			if truck.linear_velocity.length() < 1.0:
				var n := truck.driver as Npc
				if n:
					n.step_out(truck, -1.0)
					guards.append(n)
				guards.append(man(["cop", {}], "thug", truck.door_pos(1.0)))
				for i in ceili(Joint.extra() / 2.0): # one more for every two who came along
					guards.append(man(["cop", {}], "thug", truck.to_global(Vector3(1.0 - i * 2.0, 0, float(truck.d.length) * 0.5 + 0.8))))
				for g: Npc in guards:
					g.role = "thug"
					g.hp = 95.0
					g.might = 1.35
					g.keep = true
					if Game.night == 0 and g == guards[0] and randf() < 0.6:
						g.gun = "revolver"
						g.human.tool(g.gun)
					g.courage = 1.0
				truck.locked = true
				m._say([o.line if o.has("line") else LINES.pick_random()])
				go("guards")
		"guards":
			var up := guards.filter(func(n: Variant) -> bool: return is_instance_valid(n) and n.state != Npc.S.DOWN)
			for n: Npc in up:
				if n.state in [Npc.S.WALK, Npc.S.WAIT, Npc.S.FLEE] and p().car == null:
					if n.ghost:
						continue
					n._start_fight()
					n.timer = 1e9
				elif n.state != Npc.S.FIGHT and not n.ghost:
					n.state = Npc.S.WAIT
					n.timer = 1.0
			spread(guards)
			goal("Deal with the guards, or hook it under their noses", up[0].global_position if not up.is_empty() else truck.global_position)
			if up.is_empty():
				go("hook")
			_hooked(tow)
		"hook":
			goal("Hook up the armored car", truck.global_position)
			_hooked(tow)
		"home":
			if tow.hitch.load != truck and flat(truck.global_position, Mission.YARD) > 17.0:
				goal("Hook it up again", truck.global_position)
			elif chased() and gap(Mission.YARD) < 40.0:
				goal("Not with the police behind you")
			else:
				goal("Bring it to the yard. It's heavy", Mission.YARD)
				if tow.hitch.load == truck and flat(tow.global_position, Mission.YARD) < 14.0 and absf(tow.speed) < 1.6 and Game.wanted == 0 and (p().car == tow or Net.me == null):
					tell("Let it down here")
					if p().prompt_action == "":
						p().prompt_action = "shove"
				if tow.hitch.load != truck and flat(truck.global_position, Mission.YARD) < 17.0:
					bags = o.get("bags", 4)
					clock = o.get("limit", 95.0)
					go("open")
		"open", "bags":
			_open(dt)


func _hooked(tow: Vehicle) -> void:
	if tow.hitch.load == truck and tow.hitch.state == TowHitch.S.HELD:
		if o.has("hooked_say"):
			m._say(o.hooked_say)
		go("home")


func _open(dt: float) -> void:
	clock -= dt
	m.clock = clock
	if clock <= 0.0:
		if took > 0:
			_paid()
		else:
			alert(3)
			fail("THE POLICE GOT THERE FIRST" if story else "The police got there first")
		return
	if clock < 20.0 and not warned:
		warned = true
		say("RADIO", "Units to the tow yard on Mercer. Report of an armored car. Being towed.")
	var at := truck.to_global(Vector3(0, 0, float(truck.d.length) * 0.5 + 0.7))
	goal("Break it open with the crowbar" if stage == "open" else "Take the bags (%d of %d)" % [took, bags], at)
	if stage == "open" and lend("pry", "Hold to pry the doors open", at, 1.9, 9.0 - 2.0 * Garage.level("tools")):
		_opened(at)
		return
	if stage == "bags" and lend("bag", "Hold to take a bag", at, 1.9, 2.2):
		_bag(at)
		return
	if p().car or flat(p().global_position, at) > 1.9 or p().haul.thing or p().haul.who:
		return
	if stage == "open":
		if keep_at("Hold to pry the doors open", 9.0 - 2.0 * Garage.level("tools"), dt):
			_opened(at)
	elif keep_at("Hold to take a bag", 2.2, dt):
		_bag(at)


func _opened(at: Vector3) -> void:
	for q: String in truck.visual.doors().names(["trunk", "hatch", "gate", "roll"]):
		truck.visual.doors().swing(q, true)
		if Net.me:
			Net.me.share.door(truck, q, true)
	Sfx.at("clank", at, 0.0, 0.6)
	m._say(o.get("open_say", [["NICK", "There it is. Somebody's whole Friday."]]))
	go("bags")


func _bag(at: Vector3) -> void:
	took += 1
	Sfx.at("bodyfall_1", at, -8.0, 1.3)
	if took >= bags:
		_paid()


func _paid() -> void:
	win(roundi(1500.0 * took / bags), "%d bags." % took)
