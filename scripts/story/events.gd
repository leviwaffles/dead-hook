class_name Events extends Node
## Things that happen on the street in Free Roam without anybody asking: a mugging, a dead battery, racers going by, somebody who needs a ride.
const KINDS := ["mugging", "stall", "racers", "ride"]
const TALK := {
	"ride": ["Can you take me across town? I'll pay.", "No cabs tonight. You going my way?", "Please. I just need to get home."],
	"thanks": ["You're all right.", "Thanks. Get home safe.", "Keep the change."],
}
var m: Mission
var ev := {}
var wait := 45.0
var last := ""


func _init(mission: Mission) -> void:
	m = mission
	wait = randf_range(35.0, 60.0)


func speak(n: Npc, text: String, seconds: float) -> void:
	Game.shout(n, text, seconds)


func quit() -> void:
	for n in ev.get("people", []):
		if is_instance_valid(n):
			n.keep = false
			if n.state == Npc.S.WAIT:
				n.state = Npc.S.WALK
				Game.world.crowd.nearest_goal(n)
	for v in ev.get("cars", []):
		if is_instance_valid(v):
			v.keep = v.has_meta("slot") or v.has_meta("paid")
			v.blink = 0.0
			if v.ai is Runner: # racers carry on, and are gone once out of sight
				m._fade_out(v)
			elif v.ai == null and not v.is_player:
				v.stolen = true
	ev = {}
	m.aside = Vector3.INF
	wait = randf_range(45.0, 90.0)


func _earn(text: String, amount: int) -> void:
	quit()
	Save.earn(amount, "Somebody on the road")
	Sfx.ui("ui", -8.0, 1.3)
	Game.notice.emit("%s $%d" % [text, amount])


## True when it has set the prompt.
func run(dt: float) -> bool:
	var p := Game.world.player
	if ev.is_empty():
		if Game.wanted > 0 or not m.jobs.job.is_empty() or is_instance_valid(m.word.crew):
			return false
		wait -= dt
		if wait <= 0.0:
			wait = 6.0
			begin(KINDS.filter(func(k: String) -> bool: return k != last).pick_random())
		return false
	if p.state == Player.State.DOWN:
		quit()
		return false
	ev.age += dt
	match ev.kind:
		"mugging": return _mugging(p)
		"stall": return _stall(p, dt)
		"racers": _racers(p, dt)
		"ride": return _ride(p, dt)
	return false


## A spot by the kerb or on the pavement near the player, out of sight or lost in the rain. side: metres from the middle of the street.
func _spot(lo: float, hi: float, side: float) -> Array:
	var at := Game.player_pos()
	for tries in 24:
		var ew := randf() < 0.6
		var off := randf_range(lo, hi) * (1.0 if randf() < 0.5 else -1.0)
		var c := Vector3(at.x + off, 0, City.street_z(at.z)) if ew else Vector3(City.avenue_x(at.x), 0, at.z + off)
		var along := c.x - City.avenue_x(c.x) if ew else c.z - City.street_z(c.z)
		var h := Vector3(signf(off), 0, 0) if ew else Vector3(0, 0, signf(off))
		if randf() < 0.5:
			h = -h
		var q := c + h.cross(Vector3.UP) * side
		var gap := q.distance_to(at)
		if absf(along) < 17.0 or not City.inside(q, 0.0) or gap < lo or gap > hi:
			continue
		if gap < 60.0 and Game.world.crowd._visible(q):
			continue
		return [q, h]
	return []


func _person(look: Array, role: String, at: Vector3, to: Vector3) -> Npc:
	var n := Game.world.crowd.spawn_at(look, role, Vector3(at.x, 0.15, at.z))
	n.keep = true
	n.state = Npc.S.WAIT
	n.timer = 1e9
	var d := to - at
	n.facing = atan2(-d.x, -d.z)
	n.rotation.y = n.facing
	return n


func begin(kind: String) -> bool:
	var s: Array
	match kind:
		"mugging":
			s = _spot(48.0, 95.0, 7.6)
			if s.is_empty():
				return false
			var h: Vector3 = s[1]
			var a := _person(Crowd.LOOKS[[3, 8, 9].pick_random()], "ped", s[0], s[0] + h)
			var b := _person(Crowd.THUGS.pick_random(), "thug", s[0] + h * 1.25, s[0])
			b.armed = randf() < 0.35
			b.human.tool(b.armed)
			if Game.night == 0 and randf() < 0.12:
				b.armed = false
				b.gun = "revolver"
				b.human.tool(b.gun)
			ev = {"victim": a, "thief": b, "people": [a, b], "bag": 60 + 20 * randi_range(0, 5), "stage": 0}
		"stall":
			s = _spot(48.0, 100.0, 4.7)
			if s.is_empty():
				return false
			var tr := Game.world.traffic
			for o: Vehicle in tr.cars.duplicate():
				if is_instance_valid(o) and o.global_position.distance_to(s[0]) < 9.0:
					if o.keep or o.is_player or o.hitched or o.is_police:
						return false
					tr.remove(o)
			var v := tr.spawn(["sedan", "midsize", "wagon", "compact", "euro", "eurowagon"].pick_random(), Transform3D(Basis.looking_at(s[1]), s[0] + Vector3.UP * 0.05), Traffic.COLORS.pick_random(), {"age": 0.6})
			v.keep = true
			v.locked = true
			v.has_alarm = false
			var side := (s[1] as Vector3).cross(Vector3.UP)
			var n := _person(Crowd.LOOKS[randi() % Crowd.LOOKS.size()], "ped", s[0] + side * 2.6 - s[1] * 1.5, s[0])
			ev = {"car": v, "cars": [v], "who": n, "people": [n], "work": 0.0}
		"racers":
			s = Game.world.police.find_spot(75.0)
			if s.is_empty():
				return false
			_start_racers(s)
		"ride":
			s = _spot(45.0, 95.0, 6.7)
			if s.is_empty():
				return false
			var n := _person(Crowd.LOOKS[[0, 2, 4, 6, 8].pick_random()], "ped", s[0], s[0] - (s[1] as Vector3).cross(Vector3.UP))
			var to := m.jobs._elsewhere(s[0], 220.0, 620.0)
			if to.is_empty():
				n.keep = false
				return false
			ev = {"who": n, "people": [n], "to": to.at, "stage": 0, "robber": randf() < 0.22, "out": 0.0}
	ev.kind = kind
	ev.age = 0.0
	ev.at = s[0]
	last = kind
	m.aside = ev.at + Vector3.UP * 1.6
	return true


# ---------------------------------------------------------------- a mugging

func _mugging(p: Player) -> bool:
	var a: Variant = ev.victim
	var b: Variant = ev.thief
	if not is_instance_valid(a) or a.state == Npc.S.DOWN or not is_instance_valid(b):
		quit()
		return false
	var gap: float = p.where().distance_to(b.global_position)
	match ev.stage:
		0:
			if gap < 26.0:
				ev.stage = 1
				speak(a, "Help! He's got my bag!", 2.6)
			elif ev.age > 100.0 or gap > 190.0:
				quit()
		1:
			m.aside = b.global_position + Vector3.UP * 1.6
			if b.state == Npc.S.DOWN:
				ev.stage = 2
				Game.notice.emit("The bag is on the ground beside him")
			elif gap < 8.0 and p.car == null and b.state == Npc.S.WAIT:
				b._start_fight()
				b.timer = 40.0
			elif b.state == Npc.S.WAIT and (p.car and gap < 15.0): # sees the headlights and runs for it
				b.state = Npc.S.FLEE
				b.timer = 14.0
			elif gap > 75.0 and b.state != Npc.S.WAIT:
				quit()
				Game.notice.emit("He got away with the bag")
		2:
			var lies: Vector3 = b.lying_at()
			m.aside = lies + Vector3.UP * 0.8
			if p.car == null and Vector2(p.global_position.x - lies.x, p.global_position.z - lies.z).length() < 2.2:
				p.prompt = "Pick up the bag"
				p.prompt_action = "shove"
				if Input.is_action_just_pressed("shove"):
					ev.stage = 3
					Sfx.at("lock", p.global_position, -10.0, 0.7)
					Game.notice.emit("$%d inside. Give it back, or walk off with it" % ev.bag)
				return true
			if gap > 90.0:
				quit()
		3:
			m.aside = a.global_position + Vector3.UP * 1.6
			var to: float = p.where().distance_to(a.global_position)
			if p.car == null and to < 2.4:
				p.prompt = "Give the bag back"
				p.prompt_action = "shove"
				if Input.is_action_just_pressed("shove"):
					Save.known = maxf(0.0, Save.known - 0.15) # word gets round about that, too
					speak(a, TALK.thanks.pick_random(), 2.4)
					_earn("They insist you take", ev.bag + 40)
				return true
			if to > 45.0:
				Save.known = minf(1.0, Save.known + 0.08)
				_earn("You keep the bag and the", ev.bag)
	return false


# ---------------------------------------------------------------- a dead battery

func _stall(p: Player, dt: float) -> bool:
	if not is_instance_valid(ev.car):
		quit()
		return false
	var v: Vehicle = ev.car
	var n: Variant = ev.who
	v.blink = 1.0 if fmod(ev.age, 0.9) < 0.45 else 0.0
	if v.is_player or v.hp <= 0.0 or not is_instance_valid(n) or n.state == Npc.S.DOWN:
		quit()
		return false
	var gap := p.where().distance_to(v.global_position)
	m.aside = v.global_position + Vector3.UP * 1.9
	if v.hitched:
		m.aside = Mission.YARD
		if not ev.has("towing"):
			ev.towing = true
			speak(n, "Kessler's yard? Fine. I'll pay when it gets there.", 2.8)
		return false
	if gap > 190.0 or (ev.age > 150.0 and gap > 60.0):
		quit()
		return false
	if gap < 16.0 and not ev.has("asked"):
		ev.asked = true
		speak(n, "Battery's dead. Can you give me a jump, or a tow?", 3.0)
	if p.car and p.car != v and gap < (p.car.d.length + v.d.length) * 0.5 + 3.0 and absf(p.car.speed) < 0.8:
		if p.prompt != "" and p.prompt_action == "shove" and p.car.hitch: # hooking it up comes first
			return false
		p.prompt = "Hold for a jump start"
		p.prompt_action = "shove"
		if Input.is_action_pressed("shove") and p.car.kind != "tow" or Input.is_action_pressed("shove") and p.car.hitch.load == null:
			ev.work += dt / 2.6
			p.progress = ev.work
			if ev.work >= 1.0:
				p.progress = 0.0
				Sfx.at("starter", v.global_position, 0.0)
				v.audio_on()
				v.engine_on = true
				v.lights_on = true
				v.locked = false
				v.blink = 0.0
				n.ride(v)
				var tr := Game.world.traffic
				var f := -v.global_transform.basis.z
				v.ai = TrafficDriver.new()
				v.ai.setup(v, tr, Vector3(signf(f.x), 0, 0) if absf(f.x) > absf(f.z) else Vector3(0, 0, signf(f.z)))
				v.add_child(v.ai)
				speak(n, TALK.thanks.pick_random(), 2.4)
				_earn("For your trouble,", 80)
		else:
			ev.work = 0.0
		return true
	return false


## A car was let down in the yard.
func towed(v: Vehicle) -> void:
	if ev.get("kind", "") == "stall" and is_instance_valid(ev.car) and ev.car == v:
		v.set_meta("paid", true)
		_earn("The owner pays the yard and you get", 200)


# ---------------------------------------------------------------- racers going by

func _start_racers(s: Array) -> void:
	var tr := Game.world.traffic
	var h: Vector3 = s[1]
	var at: Vector3 = s[0]
	var stops: Array[Vector3] = []
	var k := Vector3(City.avenue_x(at.x), 0, City.street_z(at.z))
	var way := h
	if (k - at).dot(h) < 0.0:
		k += Vector3(h.x * City.PX, 0, h.z * City.PZ)
	for i in 9:
		if City.inside(k, 0.0):
			stops.append(k)
		var turns := [way, way, way.cross(Vector3.UP), -way.cross(Vector3.UP)].filter(func(w: Vector3) -> bool: return City.inside(k + Vector3(w.x * City.PX, 0, w.z * City.PZ), 0.0))
		if turns.is_empty():
			break
		way = turns.pick_random()
		k += Vector3(way.x * City.PX, 0, way.z * City.PZ)
	ev = {"cars": [], "people": [], "with": 0.0, "seen": false}
	for i in 3:
		var q := at - h * (i * 9.0)
		if not City.inside(at - h * 20.0, 6.0):
			q = at + h * (i * 9.0)
		if not City.inside(q, 6.0) or tr.cars.any(func(o: Variant) -> bool: return is_instance_valid(o) and (o.driver != null or o.is_player) and o.global_position.distance_to(q) < 7.0):
			continue
		var v := tr.spawn(["turbo", "pony", "sportsedan", "sports", "muscle", "hothatch", "gt", "fastback"].pick_random(), Transform3D(Basis.looking_at(h), q + Vector3.UP * 0.05), Traffic.FAST.pick_random(), {"age": 0.08})
		v.keep = true
		v.locked = false
		Game.world.crowd.add_driver(v)
		v.engine_on = true
		v.lights_on = true
		v.audio_on()
		v.make_spray()
		var r := Runner.new()
		r.setup(v, Game.world.police)
		r.stops.assign(stops)
		r.top = 21.0 - i * 0.7
		v.ai = r
		v.add_child(r)
		v.linear_velocity = h * 14.0
		ev.cars.append(v)


func _racers(p: Player, dt: float) -> void:
	var near := 1e9
	var who: Vehicle = null
	for v in ev.cars:
		if is_instance_valid(v) and v.ai is Runner and v.hp > 0.0 and v.driver:
			var g: float = v.global_position.distance_to(p.where())
			if g < near:
				near = g
				who = v
	if who == null or near > 210.0 or ev.age > 170.0:
		quit()
		return
	m.aside = who.global_position + Vector3.UP * 1.9
	if near < 55.0 and not ev.seen:
		ev.seen = true
		Game.notice.emit("Street racers. Stay with them for a share")
	if p.car and near < 38.0 and absf(p.car.speed) > 6.0:
		ev.with += dt
		if ev.with > 22.0:
			_earn("You kept up with them. Your share is", 300)


# ---------------------------------------------------------------- a stranger who needs a ride

func _ride(p: Player, dt: float) -> bool:
	var n: Variant = ev.who
	if not is_instance_valid(n) or (n.state == Npc.S.DOWN and ev.stage < 2):
		quit()
		return false
	var gap: float = p.where().distance_to(n.global_position)
	match ev.stage:
		0:
			if gap < 17.0 and not ev.has("asked"):
				ev.asked = true
				speak(n, TALK.ride.pick_random(), 2.8)
			if gap > 190.0 or (ev.age > 120.0 and gap > 60.0):
				quit()
			elif gap < 6.5 and p.car and absf(p.car.speed) < 0.8 and Game.wanted == 0:
				if p.prompt != "":
					return false
				if p.car.hp < 40.0 or p.car.d.has("passenger") == false or not p.haul._aboard(p.car, "front").is_empty():
					p.prompt = "They won't get into that"
					p.prompt_action = ""
					return true
				p.prompt = "Give them a ride to %s" % Jobs.where(ev.to)
				p.prompt_action = "shove"
				if Input.is_action_just_pressed("shove"):
					ev.stage = 1
					ev.car = p.car
					ev.pay = roundi((40.0 + (ev.to as Vector3).distance_to(p.where()) * 0.35) / 10.0) * 10
					n.ride(p.car, 1.0)
					Sfx.at("door_close", p.car.global_position, -3.0)
				return true
			elif gap < 6.5 and p.car == null and ev.has("asked"):
				p.prompt = "They need somebody with a car"
				p.prompt_action = ""
				return true
		1:
			m.aside = ev.to + Vector3.UP * 1.6
			var c: Variant = ev.car
			if not is_instance_valid(c):
				quit()
				return false
			ev.out = ev.out + dt if p.car != c else 0.0
			if ev.out > 20.0 or Game.wanted >= 2 or c.hp < 25.0: # this is not the ride they had in mind
				if absf(c.speed) < 3.0:
					n.step_out(c, 1.0)
					speak(n, "Let me out! I'll walk!", 2.0)
					quit()
				return false
			if p.car == c and Vector2(p.where().x - ev.to.x, p.where().z - ev.to.z).length() < 17.0 and absf(c.speed) < 1.2:
				n.step_out(c, 1.0)
				Sfx.at("door_open", c.global_position, -3.0)
				if ev.robber:
					ev.stage = 2
					ev.lose = mini(Save.cash, 250)
					n.role = "thug"
					n.hp = 72.0
					n.armed = true
					n.human.tool(true)
					speak(n, "Now get out. Leave the money.", 2.6)
					n._start_fight()
					n.timer = 60.0
				else:
					speak(n, TALK.thanks.pick_random(), 2.4)
					_earn("They pay you", ev.pay)
		2:
			m.aside = n.global_position + Vector3.UP * 1.6
			if n.state == Npc.S.DOWN:
				ev.stage = 3
			elif gap > 60.0:
				quit()
				Game.notice.emit("You left the robber standing there")
		3:
			_earn("You take what the robber had on them:", ev.pay + 60)
	return false
