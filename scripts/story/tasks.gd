class_name Tasks extends Node
## The steps that use trunks, seats, plates, hiding, the snatch hook and passengers, for any night. Mission runs the list; this knows what each
## of these steps needs, when it is finished, what makes it fail, and how to put a checkpoint back exactly as it was.
const KINDS := ["load", "unload", "take", "search", "plates", "hide", "snatch", "defend", "escort", "talk", "follow", "catch", "race", "convoy", "crime"]
var m: Mission
var folk := {}                            # story people by name
var goods := {}                           # story cargo by name: a list of pieces
var people_specs := {}
var goods_specs := {}
var made := {}                            # of what lies in dumpsters all over town: which pieces are really there by now
var t := 0.0                              # seconds in this step
var began := Vector3.ZERO
var fired := {}                           # which surprises of this step have happened
var count := 0                            # progress, for the objective
var hold := 0.0                           # hiding, or how much a place or a passenger can still take, out of 100
var wave := 0
var spots: Array = []                    # where a runner or the gates of a race still lead
var opened := {}
var crime: Crime
var lost := {}                            # cargo that fell off, by name
var used: Array[int] = []                # cars the player has driven tonight
var talking := false
var last_hit := 0.0
var any_car: Variant = null              # the one the player came in, for steps that don't care which


func _init(mission: Mission) -> void:
	m = mission


func begin(night: int) -> void:
	people_specs = Nights.people(night)
	goods_specs = Nights.goods(night)
	Garage.lent = night > 0 and Nights.LIST[night - 1].get("lend", false)
	Hideout.lent = night > 0 and Nights.LIST[night - 1].get("house", false)
	Hideout.loan = {"fix": {"lights": 2, "roof": 1, "shake": 1}} if Hideout.lent else {}
	for c: Array in Nights.checks(night):
		Game.world.police.place_check(Police.street_spot(City.cell_pos(Vector2i(c[0], c[1])) + Vector3(0, 0, 0) + (c[2] as Vector3), absf((c[3] as Vector3).x) > 0.5), c[3], (c[4] as Dictionary).merged({"fixed": true}) if c.size() > 4 else {"fixed": true})
	Game.world.player.haul.spilled.connect(_spilled)


static func upper(name_: String) -> String:
	return name_.to_upper()


# ---------------------------------------------------------------- cast and props

func who(id: String, force := false) -> Npc:
	if folk.has(id):
		return folk[id] if is_instance_valid(folk[id]) else null
	if not people_specs.has(id):
		return null
	var s: Dictionary = people_specs[id]
	var inside: Array = s.get("in", [])
	var car: Vehicle = m._car(inside[0], force) if not inside.is_empty() else null
	if not inside.is_empty() and car == null:
		return null
	var at: Vector3 = car.global_position if car else s.at
	if not force and at.distance_to(Game.player_pos()) > 110.0:
		return null
	var n := Game.world.crowd.spawn_at(s.look, s.get("role", "mate"), at + Vector3.UP * 0.15)
	n.keep = true
	n.nick = id
	n.pinned = s.get("pinned", true)
	n.courage = s.get("courage", n.courage)
	folk[id] = n
	if s.get("woman", false):
		n.voice = 5
	if s.get("out", false) or (not inside.is_empty() and inside[1] is String):
		_out_cold(n, at)
		if not inside.is_empty():
			_put(n, car, inside[1])
	elif not inside.is_empty():
		n.ride(car, inside[1])
	else:
		n.state = Npc.S.WAIT
		n.timer = 1e9
		n.facing = s.get("yaw", 0.0)
		n.rotation.y = n.facing
	return n


func _out_cold(n: Npc, at: Vector3) -> void:
	var talk := Sfx.active
	Sfx.active = false
	var ko: int = Game.stats.knockouts
	n.state = Npc.S.DOWN
	n.awake = false
	n.out_for = 120.0
	n.collision_layer = 0
	n.collision_mask = 0
	n.global_position = at + Vector3.UP * 0.1
	n.human.ragdoll(Vector3.ZERO)
	Game.stats.knockouts = ko
	Sfx.active = talk


## Lays somebody in part of a car at once.
func _put(n: Npc, v: Node3D, where: String, no := -1) -> void:
	var h := Game.world.player.haul
	var at := {"node": v, "where": where}
	if no < 0:
		no = h._free_place(at)
	if no < 0:
		return
	h._lay(n, at, no)
	h.laying.back().t = 0.97


## The pieces of a load, put out once the street under them exists.
func cargo(id: String, force := false) -> Array:
	if goods.has(id):
		return goods[id].filter(func(j: Variant) -> bool: return is_instance_valid(j))
	if not goods_specs.has(id):
		return []
	var s: Dictionary = goods_specs[id]
	if s.get("dump", false):
		return []
	var inside: Array = s.get("in", [])
	var car: Vehicle = m._car(inside[0], force) if not inside.is_empty() else null
	var ats: Array = s.get("ats", [])
	var mid: Vector3 = car.global_position if car else (s.at if s.has("at") else ats[0])
	if (not inside.is_empty() and car == null) or (not force and ats.is_empty() and mid.distance_to(Game.player_pos()) > 105.0):
		return []
	goods[id] = []
	for i: int in s.get("n", ats.size()):
		var at: Vector3 = mid if ats.is_empty() else ats[i]
		if ats.is_empty() and car == null: # in rows along the wall, two high
			var row := i / 2
			at += (s.get("along", Vector3.RIGHT) as Vector3) * ((row % 5) * 0.75) + (s.get("deep", Vector3.BACK) as Vector3) * (row / 5) * 0.65
		goods[id].append(_piece(id, s, at, i))
		if car:
			_stow(goods[id].back(), car, inside[1])
	return goods[id]


func _piece(id: String, s: Dictionary, at: Vector3, i: int) -> Junk:
	var names: Array = s.get("names", [])
	if s.id in ["box", "bag", "book", "fish", "case", "cake", "evidence"]:
		var q := Junk.treasure(s.id, names[i] if i < names.size() else s.get("name", ""), at + Vector3.UP * (0.3 + 0.25 * (i % 2)))
		q.goods = id
		q.hot = s.get("hot", true)
		q.release(Vector3.ZERO, Vector3.ZERO, false)
		return q
	var j := Junk.make(s.id, at + Vector3.UP * (0.02 + (i % 2) * float(Junk.KINDS[s.id].size.y) * 1.25 * float(not s.has("ats"))), 0.1 * (i % 3), names[i] if i < names.size() else s.get("name", ""), s.get("tint", Color(0, 0, 0, 0)))
	j.goods = id
	j.hot = s.get("hot", true)
	j.release(Vector3.ZERO, Vector3.ZERO, false)
	return j


func _stow(j: Junk, v: Node3D, where: String) -> bool:
	var h := Game.world.player.haul
	var at := {"node": v, "where": where}
	var room := h._room(at, j)
	if room.is_empty():
		return false
	h._put_in(at, room, j)
	h.laying.back().t = 0.97
	return true


## What lies in dumpsters appears once the player is near enough for the dumpster to be there.
func _fill_bins(id: String) -> void:
	var s: Dictionary = goods_specs[id]
	if not goods.has(id):
		goods[id] = []
		made[id] = []
	for i: int in s.ats.size():
		if i in made[id] or s.ats[i].distance_to(Game.player_pos()) > 85.0:
			continue
		var d := _bin_at(s.ats[i])
		if d == null:
			continue
		made[id].append(i)
		var j := _piece(id, s, s.ats[i], i)
		goods[id].append(j)
		_stow(j, d, "back")


## The nearest dumpster, if there is one near enough.
func _bin_at(at: Vector3) -> Dumpster:
	var best: Dumpster = null
	for d: Dumpster in m.get_tree().get_nodes_in_group("dumpsters"):
		if d.is_inside_tree() and d.is_visible_in_tree() and d.global_position.distance_to(at) < (9.0 if best == null else best.global_position.distance_to(at)):
			best = d
	return best


func _spilled(j: Junk) -> void:
	if j.goods == "":
		return
	lost[j.goods] = int(lost.get(j.goods, 0)) + 1
	if m.chatter.is_empty() and lost[j.goods] in [1, 3]:
		m._say([["NICK", "Something just fell off."]] if lost[j.goods] == 1 else [["NICK", "There goes another one. The back's open, genius."]])


# ---------------------------------------------------------------- a step begins

func enter(s: Dictionary) -> void:
	t = 0.0
	began = Game.player_pos()
	fired = {}
	count = 0
	hold = 100.0
	wave = 0
	opened = {}
	last_hit = 0.0
	Badge.lent = s.get("cop", false) # in uniform for this part of the night
	if Badge.lent and Game.world.player.state == Player.State.FOOT:
		Game.world.player.dress("cop", {})
	Docks.lent = s.get("pier", false)
	for id: String in s.get("goods", []): # and things
		cargo(id, true)
	for id: String in s.get("bring", []): # people who have to be there from the start of a step
		who(id, true)
	if s.has("rival"):
		_send(s.rival, s.round, s.get("pace", 6.0), false)
		var g := m._car(s.rival)
		if g and g.ai is Runner:
			g.ai.steady = true
	match s.do:
		"hide":
			hold = 0.0
		"plates":
			var v: Vehicle = car_named(s.car) if s.car == "any" else m._car(s.car, true)
			any_car = v
			count = v.plate if v else 0
		"snatch":
			m._car(s.car, true).set_meta("grab", true)
			_send(s.car, s.get("stops", []), s.get("top", 11.0), false)
		"convoy":
			_send(s.lead, s.stops, s.get("top", 13.0), false)
			for id: String in s.cars:
				_send(id, s.stops, s.get("top", 13.0), false)
		"race":
			_send(s.car, s.gates, s.get("top", 19.0), false)
			spots = s.gates.map(func(c: Variant) -> Vector3: return _crossing(c))
			if Game.player().car:
				m._car(s.car).ai.set_physics_process(false)
		"talk":
			_scene(s.lines)
		"catch" when s.has("car"):
			hold = 0.0
			_send(s.car, [], s.get("top", 19.0), true)
			var r := m._car(s.car).ai as Runner
			if r:
				r.give_up = 0.0
				r.top = s.get("top", 19.0)
		"follow", "catch":
			spots = (s.path as Array).duplicate()
			var n := who(s.who, true)
			if n and n.state == Npc.S.DRIVE:
				n.step_out(n.car, -1.0)
			n.hp = 60.0
			n.role = "mate"
			if spots.is_empty(): # round the block he is on
				spots = _round_block(n.global_position)
		"defend":
			hold = 100.0
		"crime":
			var o: Dictionary = (s.opts as Dictionary).duplicate(true)
			o.story = true
			crime = Crime.of(s.crime, m, o)
			m.add_child(crime)
			crime.start()


static func _crossing(c: Variant) -> Vector3:
	return c if c is Vector3 else Vector3(City.CX + (c[0] - 1) * City.PX, 0, City.CZ + (c[1] - 1) * City.PZ)


## Puts a story car on the road with somebody at the wheel.
func _send(id: String, stops: Array, top: float, fleeing: bool) -> void:
	var v: Vehicle = m._car(id, true)
	if v == null or v.driver == null:
		return
	if v.ai is Runner: # already on his way: he only gets somewhere else to go
		v.ai.stops.assign(stops.map(func(c: Variant) -> Vector3: return _crossing(c)))
		v.ai.top = top
		v.ai.arrived = false
		v.ai.fleeing = fleeing
		v.ai.set_physics_process(true)
		return
	var r := Runner.new()
	r.setup(v, Game.world.police)
	r.top = top
	r.fleeing = fleeing or stops.is_empty()
	for c: Variant in stops:
		r.stops.append(_crossing(c))
	v.ai = r
	v.add_child(r)
	v.engine_on = true
	v.freeze = false
	v.make_spray()


# ---------------------------------------------------------------- what the objective says

func car_named(id: String) -> Vehicle:
	return Game.player().car if id == "any" else m._car(id)


## The people or things this step is about.
func _list(s: Dictionary) -> Array:
	if s.has("who"):
		return (s.who as Array).map(func(id: String) -> Npc: return who(id)).filter(func(n: Variant) -> bool: return n != null)
	return cargo(s.what)


func _total(s: Dictionary) -> int:
	if s.has("n"):
		return s.n
	return (s.who as Array).size() if s.has("who") else int(goods_specs[s.what].get("n", goods_specs[s.what].get("ats", []).size()))


func _stowed(x: Node3D, s: Dictionary) -> bool:
	if x.lies_in == null or not is_instance_valid(x.lies_in):
		return false
	var into: String = s.get("in", "any")
	if into == "dumpster":
		return x.lies_in is Dumpster
	if into == "wheels":
		return x.lies_in is Vehicle
	if into != "any" and x.lies_in != m._car(into):
		return false
	return not s.has("where") or (x.lies_at in s.where if s.where is Array else x.lies_at == s.where)


static func _place_of(x: Node3D) -> Vector3:
	return x.lying_at() if x is Npc and x.state == Npc.S.DOWN else x.global_position


## True when this step was one of these.
func guide(s: Dictionary) -> bool:
	if s.do not in KINDS:
		return false
	var p := Game.world.player
	var up := Vector3.UP * 1.3
	var text: String = s.get("text", "")
	match s.do:
		"load":
			var list := _list(s)
			var done := list.filter(func(x: Node3D) -> bool: return _stowed(x, s)).size()
			var goal := Vector3.INF
			var mine: bool = (p.haul.who != null and p.haul.who in list) or (p.haul.thing != null and p.haul.thing in list)
			if mine and s.get("in", "any") not in ["any", "dumpster", "wheels"]:
				var v := m._car(s.in)
				goal = v.to_global(Vector3(0, 1.4, v.d.length * 0.5)) if v and s.get("where", "") != "front" else v.door_pos(1.0) + up if v else Vector3.INF
			else:
				var gap := 1e9
				for x: Node3D in list:
					if not _stowed(x, s) and _place_of(x).distance_to(p.where()) < gap and x != p.haul.who and x != p.haul.thing:
						gap = _place_of(x).distance_to(p.where())
						goal = _place_of(x) + up
			if s.has("what") and made.has(s.what) and not mine:
				for i: int in goods_specs[s.what].ats.size():
					var at: Vector3 = goods_specs[s.what].ats[i]
					if i not in made[s.what] and (goal == Vector3.INF or at.distance_to(p.where()) < goal.distance_to(p.where())):
						goal = at + up
			elif list.is_empty():
				goal = _spec_place(s) + up
			m._objective(text + (" (%d of %d)" % [done, _total(s)] if _total(s) > 1 else ""), goal)
		"unload":
			var left := _list(s).filter(func(x: Node3D) -> bool: return not _there(x, s))
			m._objective(text + (" (%d left)" % left.size() if left.size() > 1 else ""), (s.at as Vector3) + up)
		"take":
			var list := cargo(s.what)
			m._objective(text, (_place_of(list[0]) if s.get("show", true) and not list.is_empty() else m._car_place(s.near)) + up if not list.is_empty() or s.has("near") else Vector3.INF)
		"search":
			var best := Vector3.INF
			for id: String in s.cars:
				if not opened.has(id) and m._car_place(id).distance_to(p.where()) < best.distance_to(p.where()):
					best = m._car_place(id)
			m._objective(text, best + up if best != Vector3.INF else best)
		"plates":
			m._objective(text, (any_car.global_position if s.car == "any" and is_instance_valid(any_car) else m._car_place(s.car)) + up if p.plates.carrying or not s.has("from") else m._car_place(s.from) + up)
		"hide":
			m._objective(text + (". %d" % ceili(s.t - hold) if hold > 0.5 else ""), (s.at as Vector3) + up if s.has("at") else Vector3.INF)
		"snatch":
			if p.car != Game.world.traffic.tow:
				m._objective("Get back in the tow truck", Game.world.traffic.tow.global_position + up)
			else:
				m._objective(text, m._car_place(s.car) + up)
		"defend":
			var near := Vector3.INF
			for n in m._standing():
				if n.dist_to_player() < near.distance_to(p.where()):
					near = n.global_position
			m._objective(text, near + up if near != Vector3.INF else (s.at as Vector3) + up)
		"escort":
			if (p.car == null) if s.car == "any" else (p.car != m._car(s.car)):
				m._objective("Get back in the car", m._car_place(s.car) + up if s.car != "any" else Vector3.INF)
			elif Game.wanted > 0 and not s.get("hot", false):
				m._objective("Lose the police first", Vector3.INF)
			else:
				m._objective(text, (s.at as Vector3) + up)
		"talk":
			m._objective("", Vector3.INF)
		"catch" when s.has("car"):
			m._objective(text, m._car_place(s.car) + up)
		"follow", "catch":
			var n := who(s.who)
			m._objective(text, n.global_position + up if n else Vector3.INF)
		"race":
			m._objective("%s. Gate %d of %d" % [text, count + 1, s.gates.size()], spots[0] + up if not spots.is_empty() else Vector3.INF)
		"convoy":
			var left: Array = s.cars.filter(func(id: String) -> bool: return not opened.has(id))
			var best := Vector3.INF
			for id: String in left:
				if m._car_place(id).distance_to(p.where()) < best.distance_to(p.where()):
					best = m._car_place(id)
			m._objective("%s (%d left)" % [text, left.size()], best + up)
		"crime":
			pass # it says so itself
	return true


func _spec_place(s: Dictionary) -> Vector3:
	var e: Dictionary = people_specs.get(s.who[0], {}) if s.has("who") else goods_specs[s.what]
	return e.at if e.has("at") else e.ats[0] if e.has("ats") else m._car_place(e.in[0]) if e.has("in") else Game.player_pos()


func _there(x: Node3D, s: Dictionary) -> bool:
	var h := Game.world.player.haul
	return x.lies_in == null and x != h.who and x != h.thing and Vector2(_place_of(x).x - s.at.x, _place_of(x).z - s.at.z).length() < s.get("r", 7.0)


# ---------------------------------------------------------------- every tick

## Surprises, and what goes for every step. False when the night has just failed.
func always(s: Dictionary, dt: float) -> bool:
	t += dt
	var p := Game.world.player
	if p.car and p.car.get_instance_id() not in used and s.do not in ["enter"]:
		used.append(p.car.get_instance_id())
	for i in s.get("on", []).size():
		var e: Dictionary = s.on[i]
		if (fired.has(i) and (not e.has("every") or t - float(fired[i]) < e.every)) or not _due(e, s):
			continue
		fired[i] = t
		_surprise(e, s)
	if s.has("cargo") and goods.has(s.cargo[0]):
		var v := m._car(s.car) if s.has("car") else p.car
		var left: int = cargo(s.cargo[0]).filter(func(j: Junk) -> bool: return j.lies_in == v or j == p.haul.thing).size() if v else 99
		if left < s.cargo[1]:
			m._fail(s.get("lost", "TOO MUCH FELL OFF"))
			return false
	if s.has("mustnt_open"):
		var v := m._car(s.mustnt_open)
		if v and Sleepers.lid_up(v):
			m._fail("YOU LOOKED IN THE TRUNK")
			return false
	if s.has("badges") and Game.wanted < s.badges: # they never stop looking, but they have to find him first
		Game.set_wanted(s.badges)
		Game.world.police.last_seen = Game.player_pos() + Vector3(randf_range(50, 110) * [-1.0, 1.0].pick_random(), 0, 80.0 * [-1.0, 1.0].pick_random())
	for id: String in s.get("keep", []): # somebody who has to stay where he was put
		var n := who(id)
		if n and n.lies_in == null and p.haul.who != n and n.state != Npc.S.DOWN:
			hold -= dt
			if hold < 94.0 and n.dist_to_player() > 16.0 or n.dist_to_player() > 45.0:
				m._fail("%s GOT OUT" % upper(id))
				return false
	if s.get("dark", false) is bool and s.get("dark", false):
		_dark(dt)
	for id: String in s.get("safe", []): # somebody who has to stay on their feet
		var n := who(id)
		if n and n.state == Npc.S.DOWN:
			m._fail("%s'S DOWN" % upper(id))
			return false
	return true


## A blacked-out street with patrols in it. Headlights bring one of them over.
func _dark(dt: float) -> void:
	var p := Game.world.player
	var on: bool = p.car != null and p.car.lights_on
	last_hit = last_hit + dt if on else maxf(0.0, last_hit - dt)
	if on and p.prompt == "":
		p.prompt = "Turn the lights off: %s" % Controls.label("lights")
		p.prompt_action = ""
	if last_hit > 6.0 and Game.wanted == 0:
		last_hit = -30.0
		m._alert(1)
		m._say([["RADIO", "Headlights. Only headlights for ten blocks. Go say hello."]])


func _due(e: Dictionary, s: Dictionary) -> bool:
	if e.has("t") and t < e.t:
		return false
	if e.has("gone") and began.distance_to(Game.player_pos()) < e.gone:
		return false
	if e.has("left"):
		var to: Vector3 = s.at if s.has("at") else m._car_place(s.car_at) if s.has("car_at") else Game.player_pos()
		if Vector2(to.x - Game.player_pos().x, to.z - Game.player_pos().z).length() > e.left:
			return false
	if e.has("loaded") and _list(s).filter(func(x: Node3D) -> bool: return _stowed(x, s)).size() < e.loaded:
		return false
	return true


## Something nobody mentioned.
func _surprise(e: Dictionary, s: Dictionary) -> void:
	var w := Game.world
	if e.has("say"):
		m._say(e.say)
	if e.has("wanted"):
		m._alert(e.wanted)
	if e.has("crew"):
		m.word.send(e.crew if e.crew is Dictionary else {})
	if e.has("wake"):
		var n := who(e.wake)
		if n and n.state == Npc.S.DOWN and not n.awake:
			w.sleepers.wake(n)
	if e.has("bang"): # something in the trunk that never says a word
		var v: Vehicle = m._car(e.bang)
		if v:
			for i in 4:
				Sfx.at("bodyfall_%d" % (i % 3), v.to_global(Vector3(0, 0.6, v.d.length * 0.4)), -2.0, 0.8, 6.0, i * 0.35)
			v.rock()
	if e.has("patrol"):
		for i: int in e.patrol:
			var u := w.police.spawn_unit(52.0, "marked")
			if u and Game.wanted == 0:
				(u.ai as PoliceDriver).curious = 24.0
	if e.has("foes"):
		for q: Array in e.foes:
			foe(q)
	if e.has("clock"):
		m.clock = e.clock
	if e.has("bolt"):
		w.weather.bolt(1.5)
	if e.has("radio") and w.player.car and w.player.radio == null:
		w.player._tune_radio(randi() % 3)
	if e.has("send"):
		_send(e.send[0], e.send[1], e.send[2], false)
	if e.has("hot"):
		var v: Vehicle = m._car(e.hot, true)
		v.set_meta("hot", v.plate)
	if e.has("truck"): # Danny has driven it round
		var at := Game.player_pos()
		m._move_car(w.traffic.tow, Transform3D(Basis(Vector3.UP, -PI * 0.5), Vector3(at.x - 14.0, 0.1, City.street_z(at.z) + 1.8)))
	if e.has("attach") and w.traffic.tow.hitch.load == null:
		var v: Vehicle = m._car(e.attach, true)
		var truck := w.traffic.tow
		m._move_car(truck, Transform3D(Basis.IDENTITY, Vector3(18.0, 0.1, -19.5)))
		m._move_car(v, Transform3D(Basis.IDENTITY, Vector3(18.0, 0.1, -19.5 + truck.d.length * 0.5 + v.d.length * 0.5 + 0.4)))
		truck.hitch.attach(v, -1.0, true)
	if e.has("gone_man"): # out of the trunk when nobody was looking
		var n: Variant = folk.get(e.gone_man)
		if is_instance_valid(n):
			w.crowd.npcs.erase(n)
			n.queue_free()
		folk[e.gone_man] = null
	if e.has("mate"): # Danny is in the truck already
		m._make_danny()
		if m.mate and m.mate.state != Npc.S.DRIVE:
			m.mate.led = false
			m.mate.ride(w.traffic.tow, 1.0)
	if e.has("ring") and m.ring == null:
		m.ring = Sfx.loop3d("phone_ring", m, 0.0, 9.0, 120.0)
		m.ring.global_position = w.city.payphone_pos + Vector3.UP * 1.4
	if e.has("check") and s.has("at"):
		check_ahead(s.at, e.check, e.get("opts", {}))
	if e.has("power"):
		w.city.set_power(e.power)
	if e.has("weather"):
		w.weather.set_kind(e.weather)


## A checkpoint in the straight way of the player, so many metres on. The next street over is always open.
func check_ahead(to: Vector3, far: float, o := {}) -> Checkpoint:
	var w := Game.world
	var from := Game.player_pos()
	var path := w.traffic.route(from, to)
	var gone := 0.0
	for i in path.size():
		var a: Vector3 = path[i - 1] if i > 0 else from
		var b: Vector3 = path[i]
		gone += a.distance_to(b)
		if gone < far or a.distance_to(b) < 45.0:
			continue
		var ew := absf(b.x - a.x) > absf(b.z - a.z)
		var way := Vector3(signf(b.x - a.x), 0, 0) if ew else Vector3(0, 0, signf(b.z - a.z))
		var at := Police.street_spot((a + b) * 0.5, ew)
		if at.distance_to(from) < 80.0:
			continue
		return w.police.place_check(at, way, o.merged({"fixed": true}))
	return null


## One of the other side: [where, options]. Options: look, armed, might, hp, name, pinned.
func foe(q: Array) -> Npc:
	var o: Dictionary = q[1] if q.size() > 1 and q[1] is Dictionary else {}
	var at: Vector3 = q[0]
	if at == Vector3.INF:
		var here := Game.player_pos()
		var c := City.cell_pos(City.cell_of(here))
		at = Vector3(here.x + 6.0 + m.foes.size() * 3.0, 0, c.z + 31.6 * (1.0 if here.z > c.z else -1.0))
	var n := m._foe(at, m.foes.size() % 2)
	if o.has("look"):
		m.foes.erase(n)
		Game.world.crowd.npcs.erase(n)
		n.queue_free()
		n = Game.world.crowd.spawn_at(o.look, "thug", at + Vector3.UP * 0.15)
		n.keep = true
		m.foes.append(n)
	n.hp = o.get("hp", n.hp)
	n.might = o.get("might", 1.0)
	if o.get("armed", false):
		n.armed = true
		n.human.tool(true)
	if o.has("name"):
		folk[o.name] = n
		n.nick = o.name
		n.pinned = o.get("pinned", true)
	return n


func tick(s: Dictionary, dt: float) -> void:
	var p := Game.world.player
	var w := Game.world
	var here := p.where()
	match s.do:
		"load":
			if s.has("what") and goods_specs[s.what].get("dump", false):
				_fill_bins(s.what)
			var list := _list(s)
			var done := list.filter(func(x: Node3D) -> bool: return _stowed(x, s)).size()
			if s.has("rival") and _rival(s, list):
				return
			if done >= _total(s) and p.haul.laying.is_empty():
				m._next()
			for x: Node3D in list:
				if x is Npc and x.state != Npc.S.DOWN and s.get("asleep", true) and x.state != Npc.S.DRIVE:
					if x.dist_to_player() > 60.0:
						m._fail("ONE OF THEM GOT AWAY")
						return
		"unload":
			var list := _list(s)
			if s.has("skip") and here.distance_to(s.at) > s.skip:
				m._say(s.get("skip_say", []))
				m._next()
				return
			if not list.is_empty() and list.all(func(x: Node3D) -> bool: return _there(x, s)):
				m._next()
		"take":
			if s.has("near"):
				cargo(s.what)
			if p.haul.thing and p.haul.thing.goods == s.what:
				m._next()
			elif p.haul.thing and p.haul.thing.goods == s.get("not", "-") and not opened.has(p.haul.thing):
				opened[p.haul.thing] = true
				if m.chatter.is_empty():
					m._say([s.wrong[(opened.size() - 1) % s.wrong.size()]])
		"search":
			for id: String in s.cars:
				var v := m._car(id)
				if v == null or opened.has(id) or not Sleepers.lid_up(v) or v.global_position.distance_to(here) > 6.0:
					continue
				opened[id] = true
				if id == s.right:
					m._next()
					return
				if s.has("wrong"):
					m._say([s.wrong[(opened.size() - 1) % s.wrong.size()]])
		"plates":
			var v: Variant = any_car if s.car == "any" else m._car(s.car)
			if is_instance_valid(v) and v.plate != count and (not s.has("from") or v.wears == m._car(s.from).get_instance_id()):
				m._next()
		"hide":
			var inside: bool = not s.has("car") or p.car == m._car(s.car)
			if p.prompt == "" and p.car and Police.off_street(here) and p.car.lights_on:
				p.prompt = "Turn the lights off: %s" % Controls.label("lights")
				p.prompt_action = ""
			var ok: bool = inside and w.police.hidden() and not w.police.sees_player and (not s.has("at") or Vector2(here.x - s.at.x, here.z - s.at.z).length() < s.get("r", 14.0))
			hold = minf(s.t, hold + dt) if ok else maxf(0.0, hold - dt * 2.0)
			if hold >= s.t:
				Game.set_wanted(0)
				m._next()
		"snatch":
			var v := m._car(s.car)
			var hitch := w.traffic.tow.hitch
			if hitch.load == v and v and hitch.state == TowHitch.S.HELD:
				m._next()
				return
			_getting_away(v, dt, 210.0)
			if v and v.global_position.distance_to(here) < 22.0 and p.car == w.traffic.tow and hitch.load == null and p.prompt == "":
				p.prompt = "Get right in front of it, at its speed"
				p.prompt_action = ""
			if v and v.ai is Runner and v.ai.arrived: # he goes round again
				var r := v.ai as Runner
				r.arrived = false
				for c: Variant in s.get("stops", []):
					r.stops.append(_crossing(c))
		"defend":
			_defend(s, dt)
		"escort":
			_escort(s, dt)
		"catch" when s.has("car"):
			_corner(s, dt)
		"follow", "catch":
			_on_foot(s, dt)
		"race":
			_race(s, dt)
		"convoy":
			_convoy(s, dt)
		"crime":
			if crime == null:
				return
			crime.run(dt)
			if m.over or Game.mode != Game.Mode.PLAY:
				return
			if crime.failed != "":
				m._fail(crime.failed)
			elif crime.done:
				crime.quit()
				crime.queue_free()
				crime = null
				m._next()


## The garbage truck goes from place to place. What is still lying there when it comes is gone, and the night with it.
func _rival(s: Dictionary, list: Array) -> bool:
	var v := m._car(s.rival)
	if v == null or not v.ai is Runner:
		return false
	var left: Array = list.filter(func(j: Node3D) -> bool: return j.lies_in is Dumpster).map(func(j: Node3D) -> Vector3: return _place_of(j))
	for i: int in goods_specs[s.what].ats.size():
		if i not in made.get(s.what, []):
			left.append(goods_specs[s.what].ats[i])
	var near := left.any(func(at: Vector3) -> bool: return Vector2(at.x - v.global_position.x, at.z - v.global_position.z).length() < 50.0)
	last_hit = last_hit + get_physics_process_delta_time() if near else 0.0
	if near and last_hit < 0.1:
		m._say([["NICK", "He's here. The garbage truck's here."]])
	if last_hit > 9.0:
		m._fail("THE GARBAGE TRUCK GOT THERE FIRST")
		return true
	return false


func _getting_away(v: Vehicle, dt: float, far: float) -> void:
	if v and v.global_position.distance_to(Game.player_pos()) > far:
		m.trouble += dt
		if m.trouble > 7.0:
			m._fail("HE GOT AWAY")
	else:
		m.trouble = 0.0


## Waves of men who go for the player when he is near, and for the place when he is not.
func _defend(s: Dictionary, dt: float) -> void:
	var up := m._standing()
	if up.size() <= (0 if wave >= s.waves.size() else 1):
		if wave >= s.waves.size():
			m._next()
			return
		var from: Array = s.from
		for i: int in s.waves[wave]:
			var q: Vector3 = from[i % from.size()]
			var n := foe([q + Vector3(randf_range(-1.2, 1.2), 0, randf_range(-1.2, 1.2)), {"armed": wave == s.waves.size() - 1 and i == 0, "hp": 58.0 + wave * 8.0}])
			n.pinned = true
			n.nick = "raider"
			folk["raider%d" % count] = n
			count += 1
		wave += 1
		if s.has("waves_say") and s.waves_say.size() >= wave:
			m._say(s.waves_say[wave - 1])
		return
	for n in up:
		var away := Vector2(n.global_position.x - s.at.x, n.global_position.z - s.at.z).length()
		if n.dist_to_player() < 13.0 and Game.player().car == null:
			if n.state in [Npc.S.WALK, Npc.S.WAIT]:
				n._start_fight()
				n.timer = 1e9
		elif n.state in [Npc.S.WALK, Npc.S.WAIT, Npc.S.FLEE]:
			if away > 2.6:
				n.state = Npc.S.WALK
				n.pace = 3.4
				n.goal = Vector3(s.at.x, n.global_position.y, s.at.z)
			else:
				n.state = Npc.S.WAIT
				n.timer = 0.5
				n.human.play("angry")
				hold -= dt * 2.2
				if randf() < dt * 1.4:
					Sfx.at(Sfx.rand("crash", 4), s.at, -10.0, 1.3)
	if hold <= 0.0:
		m._fail("THEY TOOK THE PLACE APART")


## Passengers put up with only so much.
func _escort(s: Dictionary, dt: float) -> void:
	var p := Game.world.player
	var v := p.car if s.car == "any" else m._car(s.car)
	if v == null or p.car != v:
		return
	var top: float = s.get("top", 17.0)
	if v.linear_velocity.length() > top:
		hold -= dt * 5.0 * (v.linear_velocity.length() / top)
	elif v.slip > 0.5:
		hold -= dt * 9.0
	else:
		hold = minf(100.0, hold + dt * 1.2)
	if v.hp < last_hit - 0.4:
		hold -= clampf((last_hit - v.hp) * 3.2 / maxf(0.2, v.spec.hurt), 6.0, 55.0)
	last_hit = v.hp
	if hold < 50.0 and not fired.has("half"):
		fired.half = true
		m._say(s.get("half", []))
	if hold <= 0.0:
		m._fail(s.get("fail", "THEY'D RATHER WALK"))
		return
	if (Game.wanted == 0 or s.get("hot", false)) and Vector2(v.global_position.x - s.at.x, v.global_position.z - s.at.z).length() < s.get("r", 9.0) and absf(v.speed) < 2.0:
		m._next()


## Behind somebody who walks, or after somebody who runs.
func _on_foot(s: Dictionary, dt: float) -> void:
	var n := who(s.who)
	if n == null:
		return
	if n.state == Npc.S.DOWN or n.hp < 59.0:
		m._fail("YOU HURT HIM" if s.do == "catch" else "%s'S DOWN" % upper(s.who))
		return
	var p := Game.world.player
	var gap := n.dist_to_player()
	if s.do == "catch":
		if gap < 1.7 and p.car == null:
			n.state = Npc.S.WAIT
			n.timer = 1e9
			m._next()
			return
		if gap > 75.0:
			m.trouble += dt
			if m.trouble > 5.0:
				m._fail("HE GOT AWAY")
				return
		else:
			m.trouble = 0.0
	else:
		var close := 24.0 if p.car else 6.5 if p.velocity.length() < 2.3 else 10.0
		m.trouble = m.trouble + dt if gap < close or gap > 55.0 else maxf(0.0, m.trouble - dt * 0.5)
		if m.trouble > 0.7 and m.chatter.is_empty() and m.chat_t <= 0.0:
			m._say([["NICK", "Too close. Slow down." if gap < 30.0 else "Where'd he go?"]])
		if m.trouble > 4.0:
			m._fail("%s SAW YOU" % upper(s.who) if gap < 30.0 else "YOU LOST HIM")
			return
	if spots.is_empty():
		if s.do == "follow":
			m._next()
		else: # round the block until he is caught
			spots = (s.path as Array).duplicate() if not s.path.is_empty() else _round_block(n.global_position)
		return
	var to: Vector3 = spots[0]
	if Vector2(to.x - n.global_position.x, to.z - n.global_position.z).length() < 1.2:
		spots.remove_at(0)
		return
	if n.stun > 0.0:
		return
	n.state = Npc.S.WALK
	n.pace = (4.9 if gap < 16.0 else 3.6) if s.do == "catch" else 1.5
	n.goal = Vector3(to.x, n.global_position.y, to.z)
	n.stuck = minf(n.stuck, 1.0)


## Staying close to somebody who drives for his life, until he gives up. Nobody is to get hurt.
func _corner(s: Dictionary, dt: float) -> void:
	var v := m._car(s.car)
	if v == null:
		return
	if v.hp < 52.0:
		m._fail("YOU HURT HIM")
		return
	_getting_away(v, dt, 210.0)
	var p := Game.world.player
	var gap := v.global_position.distance_to(p.where())
	hold = minf(100.0, hold + dt * (9.0 if gap < 13.0 else 5.0)) if gap < 24.0 and p.car else maxf(0.0, hold - dt * 1.5)
	if v.ai is Runner:
		v.ai.top = float(s.get("top", 19.0)) * lerpf(1.0, 0.55, hold / 100.0)
	if hold > 50.0 and not fired.has("half"):
		fired.half = true
		m._say(s.get("half", []))
	if hold < 100.0:
		return
	v.hold()
	if v.ai:
		v.ai.queue_free()
		v.ai = null
	v.engine_on = false
	var n := v.driver as Npc
	if n:
		n.step_out(v, -1.0)
		n.role = "mate"
		folk[s.get("name", s.car)] = n
		n.nick = s.get("name", s.car)
	m._next()


## The corners of a block, starting with the one that leads away from the player.
func _round_block(at: Vector3) -> Array:
	var c := City.cell_of(at)
	var out := [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)].map(func(q: Vector2) -> Vector3: return City.cell_pos(c) + Vector3(q.x * 57.8, 0.15, q.y * 31.9))
	var best := 0
	for i in 4:
		if at.distance_to(out[i]) - Game.player_pos().distance_to(out[i]) < at.distance_to(out[best]) - Game.player_pos().distance_to(out[best]):
			best = i
	return out.slice(best) + out.slice(0, best)


func _race(s: Dictionary, dt: float) -> void:
	var v := m._car(s.car)
	var p := Game.world.player
	if v == null:
		return
	var r := v.ai as Runner
	if p.car == null:
		p.prompt = "Bring something fast"
		p.prompt_action = ""
		return
	if r and not r.is_physics_processing(): # three, two, one
		p.car.hold()
		p.car.handbrake = true
		m.clock = -1.0
		if t > 3.4:
			r.set_physics_process(true)
			v.honk()
		return
	if r and not spots.is_empty(): # he waits a little when far ahead, and tries harder when behind
		var mine := p.where().distance_to(spots[0]) + spots.size() * 200.0
		var his := v.global_position.distance_to(r.stops[0]) + r.stops.size() * 200.0 if not r.stops.is_empty() else 0.0
		r.top = float(s.get("top", 19.0)) * clampf(1.0 + (his - mine) * 0.0012, 0.82, 1.2)
	if r and r.arrived:
		m._fail("HE BEAT YOU")
		return
	if not spots.is_empty() and Vector2(spots[0].x - p.where().x, spots[0].z - p.where().z).length() < 13.0:
		spots.remove_at(0)
		count += 1
		Sfx.ui("ui", -8.0, 1.5)
		if spots.is_empty():
			r.arrived = false
			r.stops.clear()
			r.set_physics_process(false)
			v.hold()
			m._next()


## One car after another is pushed out of the line; the one they guard keeps going.
func _convoy(s: Dictionary, dt: float) -> void:
	var lead := m._car(s.lead)
	_getting_away(lead, dt, 260.0)
	for id: String in s.cars:
		if opened.has(id):
			continue
		var v := m._car(id)
		if v == null or v.hp <= 48.0 or (v.ai is Runner and v.ai.arrived and v.hp < 60.0) or v.global_position.distance_to(lead.global_position) > 190.0:
			opened[id] = true
			if v:
				v.hold()
				if v.ai:
					v.ai.queue_free()
					v.ai = null
				v.keep = false
				var n := v.driver as Npc
				if n:
					n.step_out(v, -1.0)
					n.role = "thug"
					n.keep = false
			if s.has("each") and opened.size() <= s.each.size():
				m._say(s.each[opened.size() - 1])
			continue
		if v.ai is Runner and lead: # they keep round the car in the middle
			var gap := v.global_position.distance_to(lead.global_position)
			var ahead := lead.to_local(v.global_position).z < 0.0
			v.ai.top = float(s.get("top", 13.0)) * (clampf(1.0 - (gap - 14.0) * 0.02, 0.5, 1.0) if ahead else clampf(1.0 + (gap - 12.0) * 0.025, 0.9, 1.6))
		if v.ai is Runner and v.ai.arrived:
			v.ai.arrived = false
			_more(v.ai, s)
	if lead and lead.ai is Runner and lead.ai.arrived and lead.hp > 50.0:
		lead.ai.arrived = false
		_more(lead.ai, s)
	if opened.size() >= s.cars.size():
		m._next()


func _more(r: Runner, s: Dictionary) -> void:
	for c: Variant in s.stops:
		r.stops.append(_crossing(c))


## A conversation on the spot: everything waits until it is over.
func _scene(lines: Array) -> void:
	talking = true
	var p := Game.world.player
	Game.set_mode(Game.Mode.CUTSCENE)
	if p.car:
		p.car.hold()
	p.velocity = Vector3.ZERO
	await m.get_tree().process_frame
	await m._talk(lines)
	talking = false
	if Game.mode == Game.Mode.CUTSCENE:
		Game.set_mode(Game.Mode.PLAY)
	m._next()


# ---------------------------------------------------------------- the bar at the bottom left

## What is running out: [how much is left of 1, its name], or an empty list.
func bar() -> Array:
	match m.now().get("do", ""):
		"defend": return [hold / 100.0, m.now().get("bar", "The yard")]
		"catch": return [1.0 - hold / 100.0, "His head start"] if m.now().has("car") else []
		"escort": return [hold / 100.0, m.now().get("bar", "Passenger")]
		"crime": return crime.bar() if crime else []
	return []


# ---------------------------------------------------------------- checkpoints

func save_state(step: int) -> Dictionary:
	var w := Game.world
	var p := w.player
	var d := {"night": m.night, "step": step, "at": p.where(), "yaw": p.car.global_rotation.y if p.car else p.cam.yaw, "in": "", "cars": {}, "folk": {}, "goods": {}, "wanted": Game.wanted, "known": Save.known, "lost": lost.duplicate(), "armed": p.armed, "carrying": p.plates.carrying, "source": p.plates.source, "made": made.duplicate(true), "power": w.city.power}
	for id: String in m.cars.keys() + ["tow"]:
		var v: Variant = w.traffic.tow if id == "tow" else m.cars[id]
		if not is_instance_valid(v):
			d.cars[id] = {"gone": true}
			continue
		d.cars[id] = {"t": v.global_transform, "hp": v.hp, "plate": v.plate, "locked": v.locked, "stolen": v.stolen, "driven": v.driver is Npc, "keep": v.keep, "running": v.ai is Runner}
		if p.car == v:
			d.in = id
	var own: Variant = p.car if p.car and d.in == "" else m.cars.get("@own") # something off the street
	if is_instance_valid(own) and own:
		if p.car == own:
			d.in = "@own"
		d.cars["@own"] = {"t": own.global_transform, "hp": own.hp, "plate": own.plate, "locked": false, "stolen": true, "driven": false, "keep": true, "running": false, "kind": own.kind, "color": own.color, "police": own.is_police}
	var load := w.traffic.tow.hitch.load
	if load:
		for id: String in d.cars:
			if id != "tow" and m.cars.get(id) == load:
				d.hooked = [id, w.traffic.tow.hitch.end]
	for id: String in folk:
		var n: Variant = folk[id]
		if not is_instance_valid(n):
			d.folk[id] = {"gone": true}
			continue
		d.folk[id] = {"look": [n.human.key, {}], "role": n.role, "at": _place_of(n), "yaw": n.facing, "down": n.state == Npc.S.DOWN, "in": _id_of(n.lies_in), "where": n.lies_at, "no": n.lies_no, "ride": _id_of(n.car) if n.state == Npc.S.DRIVE else "", "seat": n.seat, "awake": n.awake, "out_for": n.out_for, "pinned": n.pinned, "hp": n.hp, "voice": n.voice, "carried": p.haul.who == n}
	for id: String in goods:
		d.goods[id] = cargo(id).map(func(j: Junk) -> Dictionary: return {"in": _id_of(j.lies_in), "where": j.lies_at, "at": j.global_position, "tag": j.tag, "hot": j.hot})
	return d


func _id_of(v: Variant) -> String:
	if v == null or not is_instance_valid(v):
		return ""
	if v == Game.world.traffic.tow:
		return "tow"
	for id: String in m.cars:
		if is_instance_valid(m.cars[id]) and m.cars[id] == v:
			return id
	return "dumpster" if v is Dumpster else "@own" if v == Game.world.player.car else ""


func load_state(d: Dictionary) -> void:
	var w := Game.world
	var p := w.player
	Save.known = d.known
	lost = d.lost.duplicate()
	made = d.made.duplicate(true)
	w.city.set_power(d.power)
	for id: String in d.cars:
		var e: Dictionary = d.cars[id]
		if e.has("gone"):
			m.cars[id] = null
			continue
		var v: Vehicle
		if id == "@own":
			v = w.traffic.spawn(e.kind, e.t, e.color, {"age": 0.3, "police": e.police, "color2": Police.BLUE} if e.police else {"age": 0.3})
			v.keep = true
			m.cars[id] = v
		else:
			v = m._car(id, true)
			if v == null:
				continue
			m._move_car(v, e.t)
		if v.driver is Npc and not e.driven:
			var n := v.driver as Npc
			v.driver = null
			w.crowd.npcs.erase(n)
			n.queue_free()
		v.hp = maxf(e.hp, minf(100.0, 62.0))
		v.plate = e.plate
		v.locked = e.locked
		v.stolen = e.stolen
		v.keep = e.keep
	for id: String in d.folk:
		var e: Dictionary = d.folk[id]
		if e.has("gone"):
			folk[id] = null
			continue
		var spec: Dictionary = people_specs.get(id, {})
		var n := w.crowd.spawn_at(spec.get("look", e.look), e.role, (e.at as Vector3) + Vector3.UP * 0.1)
		n.keep = true
		n.nick = id
		n.pinned = e.pinned
		n.voice = e.voice
		folk[id] = n
		if id == "danny":
			m.mate = n
		if e.down:
			_out_cold(n, e.at)
			n.out_for = maxf(25.0, e.out_for)
			var v := _car_or_bin(e.in, e.at)
			if v:
				_put(n, v, e.where, e.no)
				n.awake = e.awake
		elif e.ride != "" and _car_or_bin(e.ride, e.at) is Vehicle:
			n.ride(_car_or_bin(e.ride, e.at), e.seat)
		else:
			n.hp = maxf(40.0, e.hp)
			n.state = Npc.S.WAIT
			n.timer = 1e9
			n.facing = e.yaw
			n.rotation.y = e.yaw
	for id: String in d.goods:
		goods[id] = []
		var i := 0
		for e: Dictionary in d.goods[id]:
			var s: Dictionary = goods_specs[id].duplicate()
			var j := _piece(id, s, (e.at as Vector3) - Vector3.UP * 0.1, i)
			j.tag = e.tag
			j.hot = e.hot
			goods[id].append(j)
			var v := _car_or_bin(e.in, e.at)
			if v:
				_stow(j, v, e.where)
			i += 1
	p.plates.carrying = d.carrying
	p.plates.source = d.source
	if d.has("hooked"):
		w.traffic.tow.hitch.attach(m.cars[d.hooked[0]], d.hooked[1], true)
	if d.in != "":
		var v := _car_or_bin(d.in, d.at) as Vehicle
		if v:
			m._drive_off(v)
	for id: String in m.cars.keys() + ["tow"]: # left standing where they were, also where the street isn't there yet
		var v: Variant = w.traffic.tow if id == "tow" else m.cars[id]
		if is_instance_valid(v) and v != p.car and not v.hitched and not d.cars.get(id, {}).get("running", false):
			v.freeze_mode = RigidBody3D.FREEZE_MODE_STATIC
			v.freeze = true
	if d.in == "":
		p.place((d.at as Vector3) + Vector3.UP * 0.15, d.yaw)
		p.draw_bar(d.armed)
		for id: String in d.folk:
			if d.folk[id].get("carried", false):
				p.haul.pick(folk[id])
	if d.wanted > 0:
		m._alert(d.wanted)
	else:
		Game.set_wanted(0)


func _car_or_bin(id: String, at: Vector3) -> Node3D:
	if id == "":
		return null
	if id == "dumpster":
		var best: Node3D = null
		for b: Dumpster in get_tree().get_nodes_in_group("dumpsters"):
			if b.global_position.distance_to(at) < 2.5:
				best = b
		return best
	return Game.world.traffic.tow if id == "tow" else m.cars.get(id)
