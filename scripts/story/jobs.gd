class_name Jobs extends Node
## What there is to do in Free Roam besides stealing cars: jobs and games at places in the yards and lots (Alleys, Block), all over the city.
const NAMES := {"dice": "Dice game", "fights": "Fight ring", "race": "Street race", "shop": "Body shop", "food": "Hot food", "bounty": "Bail bonds", "courier": "Parcels", "tow": "Tow orders"}
const OFFICE := Vector3(10.5, 0.15, -8.7)   # Kessler's door
const ENTRY := 200                          # to race
const PURSES := [200, 400, 800, 1500]
const MEAL := 10
const PAINT := 150
const WANTED := ["Eddie Marsh", "Vince Tolley", "Carl Pruitt", "Ray Dunphy", "Nicky Salerno", "Hal Brandt", "Joey Krantz", "Lou Petrakis"]

var m: Mission
var job := {}                               # what is going on now: kind, and whatever it needs
var hot := ""                               # the kind of car the garage pays double for
var streak := 0
var near: Dictionary = {}                   # the place the player stands at
var look_cd := 0.0


func _init(mission: Mission) -> void:
	m = mission
	_new_hot()


func _new_hot() -> void:
	var list: Array = CarSpecs.ALL.keys().filter(func(k: String) -> bool: return CarSpecs.ALL[k].pay >= 700 and CarSpecs.ALL[k].pay < 5000 and CarSpecs.ALL[k].driven >= 3 and k != hot)
	hot = list.pick_random()


func hot_name() -> String:
	return CarSpecs.of(hot).name


func pay_for(v: Vehicle) -> int:
	return 2 if v.kind == hot else 1


func sold(v: Vehicle) -> void:
	if v.kind == hot:
		_new_hot()
		Game.notice.emit("Double pay for that one. Next they want a %s" % hot_name())


## Everything on offer in one block.
static func spots(city: City, k: Vector2i) -> Array[Dictionary]:
	if k == Vector2i.ZERO:
		return [{"kind": "tow", "at": OFFICE, "cell": k, "yaw": 0.0}]
	return city.spots_in(k)


func _offers(at: Vector3, reach: float) -> Dictionary:
	var best := {}
	var gap := reach
	for s in spots(Game.world.city, City.cell_of(at)):
		var g := (s.at as Vector3).distance_to(at)
		if g < gap:
			gap = g
			best = s
	return best


## Another place at a fair distance, for errands.
func _elsewhere(from: Vector3, lo: float, hi: float, kinds := []) -> Dictionary:
	var c := City.cell_of(from)
	var list: Array[Dictionary] = []
	for x in range(c.x - 4, c.x + 5):
		for z in range(c.y - 6, c.y + 7):
			for s in Game.world.city.spots_in(Vector2i(x, z)):
				var g := (s.at as Vector3).distance_to(from)
				if g > lo and g < hi and (kinds.is_empty() or s.kind in kinds):
					list.append(s)
	return list.pick_random() if not list.is_empty() else {}


static func where(at: Vector3) -> String:
	var c := City.cell_of(at)
	return "%s near %s" % [City.street_name(c.y if at.z > c.y * City.PZ else c.y - 1).capitalize(), City.AVENUES[posmod(c.x, City.AVENUES.size())].capitalize()]


func _goal(text: String, at: Vector3) -> void:
	m._objective(text, at + Vector3.UP * 1.6 if at != Vector3.INF else at)


func quit() -> void:
	Game.quiet = false
	m.clock = -1.0
	for n in job.get("people", []):
		if is_instance_valid(n):
			n.keep = false
	for v in job.get("cars", []):
		if is_instance_valid(v) and not v.is_player:
			v.keep = false
			m._fade_out(v)
	job = {}
	_goal("", Vector3.INF)


func _won(text: String, amount: int) -> void:
	quit()
	Save.earn(amount)
	Sfx.ui("ui", -8.0, 1.3)
	Game.notice.emit("%s $%d. That makes $%s" % [text, amount, Style.money(Save.cash)])


func _lost(text: String) -> void:
	quit()
	Game.notice.emit(text)


## True when it has set the prompt.
func run(dt: float) -> bool:
	var p := Game.world.player
	if not job.is_empty():
		match job.kind:
			"fights": return _fights()
			"race": _race(dt)
			"bounty": _bounty()
			"courier": _courier(dt)
			"tow": _tow()
	if job.get("kind", "") == "race" or p.state == Player.State.DOWN:
		return false
	near = _offers(p.where(), 6.0 if p.car else 2.4)
	if near.is_empty() or (p.car and absf(p.car.speed) > 1.5) or p.haul.who:
		return false
	return _offer(p, near)


func _ask(p: Player, text: String, cost := 0) -> bool:
	if cost > Save.cash:
		p.prompt = "%s. You need $%d" % [text, cost]
		p.prompt_action = ""
		return false
	p.prompt = text
	p.prompt_action = "shove"
	return Input.is_action_just_pressed("shove")


func _offer(p: Player, s: Dictionary) -> bool:
	if Game.wanted > 0 and s.kind not in ["food", "shop"]:
		p.prompt = "Nobody deals with the police around"
		p.prompt_action = ""
		return true
	match s.kind:
		"race":
			if p.car == null:
				p.prompt = "They race from here. Bring a car"
				p.prompt_action = ""
			elif _ask(p, "Race: $%d to enter, $%d to win" % [ENTRY, ENTRY * 3], ENTRY):
				_start_race(s)
			return true
		"shop":
			if p.car == null:
				p.prompt = "Drive a car in for repairs and paint"
				p.prompt_action = ""
			elif _ask(p, "Fix and repaint for $%d" % PAINT, PAINT):
				Save.earn(-PAINT)
				var c: Color = Traffic.COLORS.pick_random()
				while c.is_equal_approx(p.car.color):
					c = Traffic.COLORS.pick_random()
				p.car.repair(c if p.car.kind != "tow" else p.car.color)
				if p.car.kind == "tow": # new numbers on the doors too: people stop pointing at it
					Save.known = 0.0
					Save.keep()
				Sfx.at("winch", p.car.global_position, -6.0, 1.5)
				if Game.wanted > 0 and not Game.world.police.sees_player:
					Game.set_wanted(0)
					Game.notice.emit("New paint. They are looking for another car now")
				else:
					Game.notice.emit("Good as new")
			return true
	if p.car:
		return false
	match s.kind:
		"dice":
			var bet := clampi(roundi(Save.cash * 0.1 / 50.0) * 50, 20, 500)
			if _ask(p, "Roll for $%d" % bet, bet):
				var you := randi_range(1, 6) + randi_range(1, 6)
				var they := randi_range(1, 6) + randi_range(1, 6)
				Sfx.at("clank", s.at, -16.0, 2.6)
				Save.earn(bet if you > they else (-bet if you < they else 0))
				Game.notice.emit("You rolled %d, they rolled %d. %s" % [you, they, "You win $%d" % bet if you > they else ("You lose $%d" % bet if you < they else "Nobody wins")])
		"food":
			if p.hp > 99.0:
				p.prompt = "You aren't hungry"
				p.prompt_action = ""
			elif _ask(p, "Eat for $%d" % MEAL, MEAL):
				Save.earn(-MEAL)
				p.hp = 100.0
				p.stamina = 1.0
				Game.notice.emit("That helps")
		"fights":
			if _ask(p, "Fight for $%d" % PURSES[0]):
				_start_fight(s)
		"bounty":
			if job.get("kind", "") == "bounty":
				p.prompt = "Bring %s here" % job.name
				p.prompt_action = ""
			elif _ask(p, "Ask who skipped bail"):
				_start_bounty(s)
		"courier":
			if job.get("kind", "") == "courier" and (job.to as Vector3).distance_to(p.global_position) > 8.0:
				p.prompt = "You already have a parcel"
				p.prompt_action = ""
			elif _ask(p, "Take a parcel across town"):
				_start_courier(s)
		"tow":
			if job.get("kind", "") == "tow":
				p.prompt = "Kessler waits for the car"
				p.prompt_action = ""
			elif _ask(p, "Ask Kessler for a tow order"):
				_start_tow()
	return true


# ---------------------------------------------------------------- the ring

func _start_fight(s: Dictionary) -> void:
	quit()
	job = {"kind": "fights", "at": s.at, "round": 0, "foe": null, "wait": 1.5, "people": [], "asked": false}
	Game.quiet = true
	Game.notice.emit("No knives. Last one standing takes the money")


func _fights() -> bool:
	var p := Game.world.player
	var at: Vector3 = job.at
	if p.global_position.distance_to(at) > 13.0 or p.car:
		var won := int(job.get("purse", 0))
		if won > 0:
			_won("You walk away with", won)
		else:
			_lost("You left the ring")
		return false
	if p.state == Player.State.DOWN:
		quit()
		return false
	if job.asked:
		var purse: int = job.purse
		if _ask(p, "Next fight for $%d. Walk off to keep $%d" % [PURSES[job.round], purse]):
			job.asked = false
			job.wait = 1.2
			p.hp = maxf(p.hp, 60.0)
		return true
	if job.foe == null:
		job.wait -= get_physics_process_delta_time()
		_goal("Round %d for $%d" % [job.round + 1, PURSES[job.round]], Vector3.INF)
		if job.wait <= 0.0:
			var away := at - p.global_position
			away.y = 0.0
			var n: Npc = Game.world.crowd.spawn_at([["worker", "denim", "jacket", "brown"][job.round], {"beanie": job.round % 2 == 0}], "thug", at + (away.normalized() if away.length() > 0.3 else Vector3.FORWARD) * 3.0)
			n.keep = true
			n.hp = 60.0 + job.round * 28.0
			n._start_fight()
			job.people.append(n)
			job.foe = n
		return false
	var foe: Variant = job.foe
	if is_instance_valid(foe) and foe.state != Npc.S.DOWN:
		foe.timer = 20.0
		if foe.state != Npc.S.FIGHT and foe.stun <= 0.0:
			foe._start_fight()
		return false
	job.purse = PURSES[job.round]
	job.round += 1
	job.foe = null
	if is_instance_valid(foe):
		foe.keep = false
	if job.round >= PURSES.size():
		_won("Nobody left to fight you.", job.purse)
	else:
		job.asked = true
		_goal("$%d is yours. Fight on, or walk off with it" % job.purse, Vector3.INF)
	return false


# ---------------------------------------------------------------- racing

func _start_race(s: Dictionary) -> void:
	quit()
	Save.earn(-ENTRY)
	var at: Vector3 = s.at
	var here := City.held(Vector3(City.avenue_x(at.x), 0, City.street_z(at.z)))
	var stops: Array[Vector3] = []
	var way := Vector2i(-1 if here.x > 0.0 else 1, 0)
	var k := here
	for i in 7: # long legs, never straight back
		var turns: Array[Vector2i] = []
		for w: Vector2i in [way, Vector2i(way.y, way.x), Vector2i(-way.y, -way.x)]:
			var q := k + Vector3(w.x * City.PX, 0, w.y * City.PZ)
			if City.inside(q, -20.0) and not stops.has(q) and q != here:
				turns.append(w)
		if turns.is_empty():
			break
		way = turns.pick_random()
		k += Vector3(way.x * City.PX, 0, way.y * City.PZ)
		stops.append(k)
	var dir := (stops[0] - here).normalized()
	job = {"kind": "race", "stops": stops, "dir": dir, "from": here, "line": here + dir * 16.0 + dir.cross(Vector3.UP) * -1.8, "cars": [], "people": [], "ready": 0.0, "going": false, "next": 0, "home": 0}
	_goal("Drive to the starting line", job.line)


func _line_up() -> void:
	var tr := Game.world.traffic
	var dir: Vector3 = job.dir
	var side := dir.cross(Vector3.UP)
	var mine := Game.world.player.car
	for i in 3:
		var at: Vector3 = job.from + dir * (17.0 + i * 8.0) + side * 1.8
		for o: Vehicle in tr.cars.duplicate():
			if is_instance_valid(o) and not o.keep and not o.is_player and o.ai and o.global_position.distance_to(at) < 9.0:
				tr.remove(o)
		var v := tr.spawn(["turbo", "pony", "sportsedan", "sports", "muscle", "hothatch", "gt"].pick_random(), Transform3D(Basis.looking_at(dir), at + Vector3.UP * 0.05), Traffic.FAST.pick_random(), {"age": 0.08})
		v.keep = true
		v.locked = false
		Game.world.crowd.add_driver(v)
		v.engine_on = true
		v.lights_on = true
		v.audio_on()
		v.make_spray()
		v.hold()
		var r := Runner.new()
		r.setup(v, Game.world.police)
		r.set_physics_process(false)
		r.stops.assign(job.stops)
		r.top = clampf(mine.spec.top * 0.27 if mine else 18.0, 15.0, 24.0) + i * 1.4
		v.ai = r
		v.add_child(r)
		job.cars.append(v)


func _race(dt: float) -> void:
	var p := Game.world.player
	var stops: Array = job.stops
	if not job.going:
		var gap := p.where().distance_to(job.line)
		if job.cars.is_empty() and gap < 70.0:
			_line_up()
		if gap > 260.0:
			_lost("They raced without you")
			return
		if p.car and gap < 9.0 and absf(p.car.speed) < 1.5:
			var before := ceili(3.0 - job.ready)
			job.ready += dt
			var left := ceili(3.0 - job.ready)
			_goal("Ready" if left > 0 else "Go", Vector3.INF)
			if left != before and left > 0:
				Sfx.ui("ui", -6.0, 0.8)
				Game.notice.emit(str(left))
			if left <= 0:
				job.going = true
				Sfx.ui("ui", -2.0, 1.6)
				Game.notice.emit("Go")
				for v in job.cars:
					if is_instance_valid(v) and v.ai:
						v.brake = 0.0
						v.ai.set_physics_process(true)
		else:
			job.ready = 0.0
			_goal("Stop beside the others at the starting line", job.line)
		return
	if p.car == null and not p.state == Player.State.BREAK_IN:
		job.out = float(job.get("out", 0.0)) + dt
		if job.out > 12.0:
			_lost("You are out of the race")
			return
	else:
		job.out = 0.0
	var at := p.where()
	if at.distance_to(stops[job.next]) < 16.0:
		job.next += 1
		Sfx.ui("ui", -8.0, 1.5)
	var ahead := 0
	var home := 0
	for v in job.cars:
		if not is_instance_valid(v) or not v.ai is Runner or v.driver == null or v.hp <= 0.0:
			continue
		var r: Runner = v.ai
		if r.stops.is_empty():
			home += 1
			ahead += 1
		elif job.next < stops.size():
			var mine: int = stops.size() - job.next
			if r.stops.size() < mine or (r.stops.size() == mine and v.global_position.distance_to(r.stops[0]) < at.distance_to(stops[job.next])):
				ahead += 1
	if job.next >= stops.size():
		if home == 0:
			_won("First. You win", ENTRY * 3)
		elif home == 1:
			_won("Second. You get back", ENTRY)
		else:
			_lost("You came in %s" % ["third", "last"][mini(home - 2, 1)])
		return
	_goal("%s of 4. %d to go" % [["First", "Second", "Third", "Last"][ahead], stops.size() - job.next], stops[job.next])


# ---------------------------------------------------------------- skipped bail

func _start_bounty(s: Dictionary) -> void:
	var to := _elsewhere(s.at, 150.0, 520.0)
	if to.is_empty():
		return
	quit()
	var who: String = WANTED.pick_random()
	job = {"kind": "bounty", "name": who, "home": s.at, "to": to.at + Vector3(randf_range(2.0, 3.0), 0, 0.6), "who": null, "seen": false, "pay": 400 + 50 * randi_range(0, 6), "people": []}
	Game.say("Bail clerk", "%s skipped bail. Out cold is fine. $%d if you bring the body in breathing." % [who, job.pay], 5.0)


func _bounty() -> void:
	var p := Game.world.player
	var at := p.where()
	if job.who == null:
		_goal("Find %s, %s" % [job.name, where(job.to)], job.to)
		if at.distance_to(job.to) < 75.0:
			var n: Npc = Game.world.crowd.spawn_at(["worker", {"beanie": true}], "thug", job.to)
			n.keep = true
			n.state = Npc.S.WAIT
			n.timer = 1e9
			n.hp = 85.0
			job.who = n
			job.people.append(n)
		return
	if not is_instance_valid(job.who):
		_lost("You lost %s" % job.name)
		return
	var n: Npc = job.who
	if n.state != Npc.S.DOWN:
		_goal("Knock out %s" % job.name, n.global_position)
		if n.state == Npc.S.WAIT and p.car == null and n.global_position.distance_to(at) < 7.0:
			Game.shout(n, "I'm not going back!", 2.2)
			n._start_fight()
		elif n.state == Npc.S.FIGHT:
			n.timer = maxf(n.timer, 5.0)
		return
	var lies := n.lying_at()
	var with_me: bool = p.haul.who == n or (n.lies_in != null and n.lies_in == p.car)
	if lies.distance_to(job.home) < 11.0 and p.haul.who != n and (n.lies_in == null or n.lies_in.linear_velocity.length() < 1.0):
		n.keep = false
		if n.lies_in or n.held:
			n.queue_free()
		_won("%s is back in custody." % job.name, job.pay)
	elif with_me and lies.distance_to(job.home) < 11.0:
		_goal("Put %s down" % job.name, Vector3.INF)
	elif with_me:
		_goal("Bring %s to Ace Bail Bonds" % job.name, job.home)
	elif n.held:
		_goal("Get back in the car with %s" % job.name, lies)
	else:
		_goal("Pick up %s and load them in a car" % job.name, lies)


# ---------------------------------------------------------------- parcels

func _start_courier(s: Dictionary) -> void:
	var to := _elsewhere(s.at, 260.0, 760.0)
	if to.is_empty():
		return
	quit()
	var far: float = (to.at as Vector3).distance_to(s.at)
	job = {"kind": "courier", "to": to.at, "pay": roundi((90.0 + far * 0.45) / 10.0) * 10}
	m.clock = 28.0 + far / 9.5
	Sfx.at("door_open", s.at, -8.0)


func _courier(dt: float) -> void:
	_goal("Take the parcel to %s" % where(job.to), job.to)
	m.clock -= dt
	var p := Game.world.player
	if p.where().distance_to(job.to) < (9.0 if p.car else 5.0) and (p.car == null or absf(p.car.speed) < 3.0):
		_won("Delivered.", job.pay)
	elif m.clock <= 0.0:
		_lost("Too late. They won't pay for it now")


# ---------------------------------------------------------------- tow orders

func _start_tow() -> void:
	var c := City.cell_of(OFFICE)
	var list: Array[Transform3D] = []
	for x in range(c.x - 3, c.x + 4):
		for z in range(c.y - 4, c.y + 5):
			var k := Vector2i(x, z)
			if absi(x) + absi(z) < 3 or City.by_hand(k):
				continue
			for t in Game.world.city.parks_of(k):
				if t.origin.y < 0.1: # at the kerb, where a truck can back up
					list.append(t)
	if list.is_empty():
		return
	quit()
	var t: Transform3D = list.pick_random()
	job = {"kind": "tow", "t": t, "car": null, "cars": [], "type": ["sedan", "midsize", "coupe", "wagon", "compact", "euro", "luxury"].pick_random(), "pay": 250 + roundi(t.origin.distance_to(OFFICE) / 40.0) * 10}
	Game.say("Kessler", "A %s, %s. $%d on top of the usual if it gets here in one piece." % [CarSpecs.of(job.type).name, where(t.origin), job.pay], 5.0)


func _tow() -> void:
	var tr := Game.world.traffic
	var t: Transform3D = job.t
	if job.car == null:
		_goal("Pick up the %s, %s" % [CarSpecs.of(job.type).name, where(t.origin)], t.origin)
		if Game.player_pos().distance_to(t.origin) < 100.0:
			for o: Vehicle in tr.cars.duplicate():
				if is_instance_valid(o) and not o.keep and not o.is_player and o.ai == null and o.global_position.distance_to(t.origin) < 7.5:
					tr.remove(o)
			job.car = tr.spawn(job.type, t.translated(Vector3.UP * 0.05), Color(0.30, 0.02, 0.02), {"age": 0.5})
			job.car.keep = true
			job.cars.append(job.car)
		return
	if not is_instance_valid(job.car):
		_lost("The car is gone, and so is the money")
		return
	var v: Vehicle = job.car
	if tr.tow.hitch.load == v:
		_goal("Bring it to the yard and let it down", Mission.YARD)
	else:
		_goal("Hook up the %s" % v.spec.name, v.global_position)


## A car was let down in the yard.
func towed(v: Vehicle) -> void:
	if job.get("kind", "") == "tow" and is_instance_valid(job.car) and job.car == v:
		var pay := roundi(job.pay * clampf(v.hp / 80.0, 0.3, 1.0) / 10.0) * 10
		job.cars = []
		_won("Kessler adds", pay)
