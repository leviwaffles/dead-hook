class_name Mission extends Node3D
## Runs one night of the story, step by step, from the lists in Nights. Night 0 is Free Roam: no steps, just the city and a few ways to make money.
signal objective_changed(text: String)
signal finished

const ALLEY := Vector3(0, 0, 2)
const YARD := Vector3(17, 0, -19)
const FAVOR := 400

var night := 1
var steps: Array[Dictionary] = []
var step := 0
var objective := ""
var marker := Vector3.INF
var waypoint := Vector3.INF  # set by the player on the map
var clock := -1.0            # seconds left, below zero when there is no limit
var ring: AudioStreamPlayer3D
var down_time := 0.0
var resumed := false         # just put back at a checkpoint
var fail_text := ""
var chase_time := 0.0
var skip_talk := false
var talking := false
var specs := {}              # story cars by name, as listed in Nights.cars
var cars := {}               # the ones standing in the world
var foes: Array[Npc] = []
var mate: Npc                # Danny, when he rides along
var owner_timer := -1.0
var trouble := 0.0           # how long a tail has gone wrong
var over := false
var warned := false          # about the state of the car
var chatter: Array = []
var chat_t := 0.0
var last_checkpoint := 0
var jobs: Jobs               # Free Roam only
var garage: Garage
var docks: Docks
var house: Hideout           # the rest of the garage: the rooms upstairs and everybody in them
var events: Events           # Free Roam only
var word: Word               # who has it in for you
var tasks: Tasks             # the steps with trunks, seats, plates and passengers
var crimes: Crimes           # Free Roam only
static var snap := {}        # how everything stood at the last checkpoint
var aside := Vector3.INF     # something going on nearby, marked apart from the job in hand


# ---------------------------------------------------------------- start

func begin(checkpoint: int) -> void:
	var w := Game.world
	night = Game.night
	steps = Nights.steps(night)
	specs = Nights.cars(night)
	for s: Dictionary in specs.values():
		w.traffic.reserved.append((s.at as Transform3D).origin)
	if night == 1 and w.traffic.target_car:
		cars.mark = w.traffic.target_car
		cars.mark.keep = true
	w.traffic.tow.keep = true
	w.player.place(Vector3(14.6, 0.05, -15.0), 2.35)
	word = Word.new(self)
	add_child(word)
	tasks = Tasks.new(self)
	add_child(tasks)
	tasks.begin(0 if roaming() else night)
	add_child(WayArrows.new())
	house = Hideout.new(self)
	add_child(house)
	docks = Docks.new(self)
	add_child(docks)
	if roaming():
		_objective("", Vector3.INF)
		_open_jobs()
		return
	last_checkpoint = clampi(checkpoint, 0, steps.size() - 1)
	var back: bool = checkpoint > 0 and not snap.is_empty() and snap.night == night and snap.step == checkpoint
	if back:
		tasks.load_state(snap)
	elif checkpoint > 0:
		_restore(checkpoint)
	else:
		snap = {}
	resumed = true
	_enter(last_checkpoint)
	resumed = false


func roaming() -> bool:
	return night == 0 or steps.is_empty()


func now() -> Dictionary:
	return steps[step] if step < steps.size() else {}


func checkpoint() -> int:
	return last_checkpoint


## Puts the player, and whatever they were driving, back where a checkpoint starts.
func _restore(i: int) -> void:
	var w := Game.world
	var cp: Variant = steps[i].get("cp", true)
	if cp is bool:
		var phone := w.city.payphone_pos
		w.player.place(Vector3(phone.x, 0.2, phone.z - 1.3), 0.0)
		return
	var c := cp as Dictionary
	if c.get("danny", false):
		_make_danny()
		mate.ride(w.traffic.tow, 1.0)
	for id: String in c.get("folk", []): # story people who are there by now
		tasks.who(id, true)
	if c.has("in"):
		var v: Vehicle = _car(c["in"], true)
		if c.has("near"):
			var o: Vector3 = (specs[c.near].at as Transform3D).origin
			_move_car(v, Transform3D(Basis(Vector3.UP, PI * 0.5), o + Vector3(-34, 0.05, -3.6)))
		if c.has("to"): # [where, which way along the street, or 0 for across it]
			_move_car(v, Transform3D(Basis(Vector3.UP, -PI * 0.5 * c.to[1] if c.to[1] != 0 else PI), c.to[0] as Vector3))
		_drive_off(v)
	elif c.has("truck"):
		var truck := w.traffic.tow
		if c.truck is Vector3:
			_move_car(truck, Transform3D(Basis(Vector3.UP, -PI * 0.5), (c.truck as Vector3) + Vector3.UP * 0.1))
		elif c.truck == "hooked":
			var id: String = steps[i].car
			var v: Vehicle = _car(id, true)
			var road := v.global_position + Vector3(0, 0.05, 2.9 * signf(City.street_z(v.global_position.z) - v.global_position.z))
			_move_car(truck, Transform3D(Basis(Vector3.UP, PI * 0.5), road + Vector3(-7.5, 0, 0)))
			_move_car(v, Transform3D(Basis(Vector3.UP, PI * 0.5), road + Vector3(-1.2, 0, 0)))
			truck.hitch.attach(v, -1.0, true)
			Game.set_wanted(0)
			_drive_off(truck)
	if c.has("at"):
		w.player.place((c.at as Vector3) + Vector3.UP * 0.2, c.get("yaw", 0.0))
	if c.has("wanted"):
		_alert(c.wanted)


func _move_car(v: Vehicle, t: Transform3D) -> void:
	v.wake()
	v.global_transform = t
	v.linear_velocity = Vector3.ZERO
	v.last_v = Vector3.ZERO
	v.reset_physics_interpolation()
	for o: Vehicle in Game.world.traffic.cars.duplicate():
		if is_instance_valid(o) and o != v and not o.keep and o.global_position.distance_to(t.origin) < 7.0:
			Game.world.traffic.remove(o)


func _drive_off(v: Vehicle) -> void:
	var p := Game.world.player
	p.global_position = v.global_position
	v.locked = false
	v.stolen = true
	p._enter(v)
	p.hotwire = 0.0
	v.engine_on = true
	v.lights_on = true


# ---------------------------------------------------------------- cast

## A story car, put in place once the player is near enough for the street under it to exist.
func _car(id: String, force := false) -> Vehicle:
	if id == "tow":
		return Game.world.traffic.tow
	if cars.has(id):
		return cars[id] if is_instance_valid(cars[id]) else null
	if not specs.has(id):
		return null
	var s: Dictionary = specs[id]
	var t: Transform3D = s.at
	if not force and t.origin.distance_to(Game.player_pos()) > 170.0:
		return null
	var w := Game.world
	for o: Vehicle in w.traffic.cars.duplicate():
		if is_instance_valid(o) and not o.keep and not o.is_player and o.global_position.distance_to(t.origin) < 7.5:
			w.traffic.remove(o)
	var v := w.traffic.spawn(s.kind, t, s.color, s.opts)
	v.keep = true
	v.target_car = true
	v.locked = not s.opts.get("open", false)
	v.has_alarm = s.opts.get("alarm", false)
	if s.has("driver"):
		var n := Npc.new()
		n.setup(w.crowd, s.driver, "ped")
		n.keep = true
		w.crowd.npcs.append(n)
		n.ride(v)
		v.locked = false
		v.lights_on = true
		v.audio_on()
	if s.get("stay", false):
		v.set_meta("stay", true)
	v.hp = 100.0
	cars[id] = v
	return v


func _car_place(id: String) -> Vector3:
	var v := _car(id)
	if v:
		return v.global_position
	return (specs[id].at as Transform3D).origin if specs.has(id) else Vector3.INF


func _make_danny() -> void:
	mate = tasks.who("danny", true)


func _foe(at: Vector3, look := -1) -> Npc:
	var n := Game.world.crowd.spawn_at(Crowd.THUGS[look] if look >= 0 else Crowd.THUGS.pick_random(), "thug", at + Vector3.UP * 0.15)
	n.keep = true
	foes.append(n)
	return n


func _alert(level: int) -> void:
	var w := Game.world
	Game.set_wanted(level)
	w.police.last_seen = Game.player_pos()
	w.police.dispatch = 2.5


# ---------------------------------------------------------------- steps

func _enter(i: int) -> void:
	step = i
	if step >= steps.size():
		return
	var s := now()
	var w := Game.world
	if s.has("cp"):
		last_checkpoint = i
		if not resumed:
			snap = tasks.save_state(i)
	owner_timer = -1.0
	trouble = 0.0
	warned = false
	clock = s.get("clock", -1.0)
	if s.has("begin"):
		_say(s.begin)
	tasks.enter(s)
	if s.has("tip") and not resumed:
		Game.notice.emit(s.tip)
	match s.do:
		"call":
			ring = Sfx.loop3d("phone_ring", self, -2.0, 7.0, 90.0)
			ring.global_position = w.city.payphone_pos + Vector3.UP * 1.4
		"beat":
			for q: Array in s.who:
				var at: Vector3 = q[0]
				if q.size() > 1 and q[1] is Dictionary:
					tasks.foe(q)
					continue
				if at == Vector3.INF: # out of the doorway beside the player
					var here := Game.player_pos()
					var o := City.cell_pos(City.cell_of(here))
					at = Vector3(here.x + 6.0 + foes.size() * 3.0, 0, o.z + 31.6 * (1.0 if here.z > o.z else -1.0))
				_foe(at, foes.size() % 2)
		"board":
			if s.who is String:
				mate = tasks.who(s.who, true)
				mate.role = "mate"
				_guide()
				return
			if mate == null:
				_make_danny()
			mate.global_position = (s.who as Vector3) + Vector3.UP * 0.15
			mate.reset_physics_interpolation()
		"tail", "ram":
			var v: Vehicle = _car(s.car, true)
			var r := Runner.new()
			r.setup(v, w.police)
			v.ai = r
			v.add_child(r)
			v.engine_on = true
			v.make_spray()
			if s.do == "ram":
				r.fleeing = true
				r.top = 21.0
				v.hp = 82.0
			else:
				r.top = 12.5
				for c: Array in s.stops:
					r.stops.append(Vector3(City.CX + (c[0] - 1) * City.PX, 0, City.CZ + (c[1] - 1) * City.PZ))
				var last: Vector3 = r.stops[-1]
				r.stops[-1] = last + Vector3(s.get("park", -City.PX * 0.45), 0, 0)
		"end":
			_ending(s.lines)
	_guide()


func _next() -> void:
	var s := now()
	if s.has("wanted"):
		_alert(s.wanted)
	if s.has("end"):
		_say(s.end)
	if s.do in ["beat", "defend"]:
		foes.clear()
	if not over:
		_enter(step + 1)


func _objective(text: String, at: Vector3) -> void:
	marker = at
	if text != objective:
		objective = text
		objective_changed.emit(text)


## The line at the top of the screen and the marker, for whatever has to happen next.
func _guide() -> void:
	if step >= steps.size() or over:
		return
	var s := now()
	var w := Game.world
	var p := w.player
	var up := Vector3.UP * 1.6
	var text: String = s.get("text", "")
	if tasks.guide(s):
		return
	match s.do:
		"call":
			_objective("Answer the payphone", w.city.payphone_pos + Vector3(0, 1.4, -0.6))
		"goto":
			if s.get("need", "") == "any" and p.car == null:
				_objective("Get in a car", marker)
			else:
				_objective(text, (_car_place(s.car_at) if s.has("car_at") else s.at as Vector3) + up)
		"enter":
			_objective(text, Vector3.INF if s.car == "" else _car_place(s.car) + up)
		"steal":
			_objective(text, _car_place(s.car) + up)
		"hook":
			if p.car != w.traffic.tow:
				_objective("Get back in the tow truck", w.traffic.tow.global_position + up)
			else:
				_objective(text, _car_place(s.car) + up)
		"lose":
			if s.has("car") and p.car != _car(s.car):
				_objective("Get back in " + s.name, _car_place(s.car) + up)
			else:
				_objective(s.get("text", "Lose the police"), Vector3.INF)
		"deliver":
			if p.car != _car(s.car):
				_objective("Get back in " + s.name, _car_place(s.car) + up)
			elif Game.wanted > 0:
				_objective("Lose the police first", Vector3.INF)
			else:
				_objective(text, (s.at as Vector3) + up)
		"drop":
			if p.car != w.traffic.tow:
				_objective("Get back in the tow truck", w.traffic.tow.global_position + up)
			elif w.traffic.tow.hitch.load != _car(s.car):
				_objective("Hook the car up again", _car_place(s.car) + up)
			elif Game.wanted > 0 and not s.get("hot", false):
				_objective("Lose the police first", Vector3.INF)
			else:
				_objective(text, (s.at as Vector3) + up)
		"beat":
			var near := Vector3.INF
			for n in _standing():
				if near == Vector3.INF or n.dist_to_player() < near.distance_to(Game.player_pos()):
					near = n.global_position
			_objective(text, near + up if near != Vector3.INF else near)
		"board":
			if p.car != _car(s.car):
				_objective("Get back in the car" if s.car != "tow" else "Get back in the tow truck", _car_place(s.car) + up)
			elif is_instance_valid(mate):
				_objective(text, mate.global_position + up)
		"tail", "ram":
			if p.car == null:
				_objective("Get back in a car", _car_place(s.car) + up)
			else:
				_objective(text, _car_place(s.car) + up)
		"end":
			_objective("", Vector3.INF)


func _standing() -> Array[Npc]:
	return foes.filter(func(n: Variant) -> bool: return is_instance_valid(n) and n.state != Npc.S.DOWN)


func _physics_process(dt: float) -> void:
	if Game.mode in [Game.Mode.DEAD, Game.Mode.BUSTED]:
		down_time += dt * 1.6
		return
	if not Game.playing():
		return
	_chat(dt)
	if roaming():
		_roam()
		return
	if over or Game.mode != Game.Mode.PLAY:
		return
	_tick(now(), dt)
	if Game.mode == Game.Mode.PLAY and not over:
		_guide()


func _tick(s: Dictionary, dt: float) -> void:
	var w := Game.world
	var p := w.player
	var here := p.where()
	if clock > 0.0 and s.do != "crime": # a job in progress runs its own clock
		clock -= dt
		if clock <= 0.0:
			_fail(s.get("late", "TOO LATE"))
			return
	var v: Vehicle = _car(s.car) if s.has("car") and s.car != "" else null
	if v and s.do not in ["ram", "enter", "race"] and (v.hp <= 0.0 or v.global_position.y < -6.0):
		_fail("THE CAR IS SCRAP")
		return
	if (s.do in ["hook", "drop"] or s.get("car", "") == "tow") and w.traffic.tow.hp <= 0.0:
		_fail("YOUR TRUCK IS DEAD")
		return
	var left := condition()
	if left == 0.0:
		_fail("TOO MANY DENTS" if car_limit() >= 75.0 else "YOU WRECKED THE CAR")
		return
	if left > 0.0 and left < 0.5 and not warned:
		warned = true
		_say([["NICK", "Can't bend this one much more. They won't take it."]])
	if not tasks.always(s, dt):
		return
	if s.do in Tasks.KINDS:
		tasks.tick(s, dt)
		return
	match s.do:
		"call":
			if p.car == null and p.global_position.distance_to(w.city.payphone_pos) < 2.0 and not talking:
				p.prompt = "Pick up the phone"
				p.prompt_action = "interact"
				if Input.is_action_just_pressed("interact"):
					_phone_call(s.lines)
		"goto":
			var to: Vector3 = _car_place(s.car_at) if s.has("car_at") else s.at
			if s.get("need", "") == "any" and p.car == null:
				return
			if Vector2(here.x - to.x, here.z - to.z).length() < s.r and (not s.get("stop", false) or p.velocity_now().length() < 2.5):
				if not s.get("stop", false) or Game.wanted == 0:
					_next()
				else:
					p.prompt = "Not with the police behind you"
					p.prompt_action = ""
		"enter":
			if s.car == "" and p.car == w.traffic.tow and s.get("not_tow", false):
				p.prompt = s.get("no_tow", "Not in the truck. He knows the truck")
				p.prompt_action = ""
			elif s.get("fresh", false) and p.car and p.car.get_instance_id() in tasks.used:
				p.prompt = "They know this one. Find another"
				p.prompt_action = ""
			elif p.car and (s.car == "" or p.car == v):
				_next()
		"steal":
			if v == null:
				return
			_bystanders(s, v, dt)
			if p.car == v and v.engine_on:
				v.stolen = true
				_next()
		"hook":
			if v == null:
				return
			_bystanders(s, v, dt)
			if p.car == w.traffic.tow and v.global_position.distance_to(here) < 14.0 and w.traffic.tow.hitch.load == null and p.prompt == "":
				p.prompt = s.hint
				p.prompt_action = ""
			if w.traffic.tow.hitch.load == v and not w.traffic.tow.hitch.busy():
				if s.get("owner", false):
					var n := w.crowd.send_owner(v)
					n.keep = false
				_next()
		"lose":
			chase_time += dt
			if Game.wanted == 0 and (v == null or p.car == v):
				_next()
		"deliver":
			if p.car == v and v and Game.wanted == 0 and _arrived(v, s.at) and absf(v.speed) < 2.5:
				clock = -1.0
				if s.get("leave", false):
					_hand_over(v)
				_next()
		"drop":
			var hitch := w.traffic.tow.hitch
			if p.car == w.traffic.tow and hitch.load == v and v and (Game.wanted == 0 or s.get("hot", false)):
				if Vector2(here.x - s.at.x, here.z - s.at.z).length() < s.get("r", 9.0) and absf(p.car.speed) < 2.0:
					hitch.release()
					_next()
		"beat":
			var up := _standing()
			for n in up:
				if n.state in [Npc.S.WALK, Npc.S.WAIT] and n.dist_to_player() < 16.0 and p.car == null:
					n._start_fight()
				elif n.state in [Npc.S.WALK, Npc.S.WAIT, Npc.S.FLEE]: # they wait where they are
					n.state = Npc.S.WAIT
					n.timer = 1.0
			if up.is_empty():
				_next()
		"board":
			if not is_instance_valid(mate) or mate.state == Npc.S.DOWN:
				_fail("%s'S DOWN" % (Tasks.upper(mate.nick) if is_instance_valid(mate) and mate.nick != "" else "DANNY"))
				return
			if p.car == v and v and absf(v.speed) < 2.5:
				var door := v.door_pos(1.0) if v.door_pos(1.0).distance_to(mate.global_position) < v.door_pos(-1.0).distance_to(mate.global_position) else v.door_pos(-1.0)
				var gap := Vector2(door.x - mate.global_position.x, door.z - mate.global_position.z).length()
				if gap < 1.5:
					mate.ride(v, s.get("seat", 1.0))
					Sfx.at("door_close", v.global_position, -3.0)
					_next()
				elif gap < 34.0:
					mate.state = Npc.S.WALK
					mate.pace = 4.0
					mate.goal = door
					return
			if mate.state != Npc.S.DRIVE:
				mate.state = Npc.S.WAIT
				mate.timer = 1.0
		"tail":
			_tail(v, dt)
		"ram":
			var r := v.ai as Runner
			if here.distance_to(v.global_position) > 210.0:
				trouble += dt
				if trouble > 6.0:
					_fail("HE GOT AWAY")
					return
			else:
				trouble = 0.0
			if (r and r.arrived and absf(v.speed) < 2.0) or v.hp <= 0.0:
				var n := v.driver as Npc
				v.hp = maxf(v.hp, 5.0)
				if r:
					r.queue_free()
				v.ai = null
				v.hold()
				if n:
					n.step_out(v, -1.0)
					n.role = "thug"
					n.courage = 1.0
					if s.has("who"):
						tasks.folk[s.who] = n
						n.nick = s.who
						n.pinned = true
						n.keep = true
					foes.append(n)
					n._start_fight()
				_next()


## The least health the car being delivered may have left, from the delivery that is under way or comes next. Zero if it doesn't matter.
func car_limit() -> float:
	var s := now()
	if s.get("do", "") not in ["lose", "deliver", "hide"] or not s.has("car"):
		return 0.0
	for i in range(step, steps.size()):
		if steps[i].do == "deliver" and steps[i].car == s.car:
			return steps[i].min_hp
	return 0.0


## How much more the car can take, from 1 down to 0 when nobody would accept it. Below zero when no car is being delivered.
func condition() -> float:
	var limit := car_limit()
	if limit <= 0.0 or over:
		return -1.0
	var v := _car(now().car)
	return clampf((v.hp - limit) / (100.0 - limit), 0.0, 1.0) if v else -1.0


func _arrived(v: Vehicle, at: Vector3) -> bool:
	var g := v.global_position
	if at == ALLEY:
		return absf(g.x) < 4.0 and absf(g.z - 2.0) < 5.0
	return Vector2(g.x - at.x, g.z - at.z).length() < 9.0


## The owner, or the men watching the car, once the player gets to work on it.
func _bystanders(s: Dictionary, v: Vehicle, dt: float) -> void:
	var p := Game.world.player
	if s.get("guards", 0) > 0 and trouble == 0.0 and v.global_position.distance_to(p.where()) < 26.0:
		trouble = 1.0
		var side := signf(v.global_position.z - City.cell_pos(City.cell_of(v.global_position)).z)
		for i: int in s.guards:
			var n := _foe(Vector3(v.global_position.x - 5.0 + i * 9.0, 0, v.global_position.z - side * 3.4), i % 2)
			n.keep = false
			if p.car == null:
				n._start_fight()
		foes.clear()
	if not s.get("owner", false) or s.do == "hook":
		return
	if v.alarm > 0.0 and owner_timer < 0.0:
		owner_timer = 1.4
	if owner_timer > 0.0:
		owner_timer -= dt
		if owner_timer <= 0.0:
			owner_timer = 0.0
			Game.world.crowd.send_owner(v)


func _tail(v: Vehicle, dt: float) -> void:
	var gap := v.global_position.distance_to(Game.player_pos())
	var r := v.ai as Runner
	var s := now()
	var pc := Game.world.player.car
	var dark: bool = r != null and r.stops.size() <= int(s.get("dark", -1))
	if dark and not tasks.fired.has("dark"):
		tasks.fired.dark = true
		_say(s.dark_say)
		Game.notice.emit("Turn the lights off: %s" % Controls.label("lights"))
		tasks.hold = 6.0
	tasks.hold = maxf(0.0, tasks.hold - dt)
	if pc == Game.world.traffic.tow and gap < 90.0 and s.get("not_tow", false):
		_fail("HE KNOWS THAT TRUCK")
		return
	if dark and tasks.hold <= 0.0 and pc and pc.lights_on and gap < 80.0:
		trouble += dt
		if chatter.is_empty() and chat_t <= 0.0 and trouble < 1.0:
			_say([["NICK", "The lights. Turn the lights off."]])
	elif gap < 11.0:
		trouble += dt
	elif gap > 130.0:
		trouble += dt * 0.7
	else:
		trouble = maxf(0.0, trouble - dt * 0.5)
	if trouble > 0.6 and chatter.is_empty() and chat_t <= 0.0:
		_say([["NICK", "Too close. Back off." if gap < 60.0 else "I'm losing him."]])
	if trouble > 5.0:
		_fail("DANNY SAW YOU" if gap < 60.0 else "YOU LOST HIM")
		return
	if r and r.arrived and gap < 70.0:
		v.hold()
		var n := v.driver as Npc
		if n:
			n.step_out(v, -1.0)
			n.keep = s.has("name")
			n.role = "mate"
			if s.has("name"): # he goes on from here on foot
				tasks.folk[s.name] = n
				n.nick = s.name
				n.pinned = true
		v.engine_on = false
		v.lights_on = false
		r.queue_free()
		v.ai = null
		_next()


func _hand_over(v: Vehicle) -> void:
	v.hold()
	Game.world.player._exit_car()
	Game.world.traffic.tow.keep = true
	v.keep = false
	v.target_car = false
	v.locked = true
	v.has_alarm = false
	_fade_out(v)


## The garage takes a car in: it is gone as soon as nobody is looking.
func _fade_out(v: Vehicle) -> void:
	var i := 0
	while i < 240 or roaming(): # in Free Roam however long somebody stands there and looks at it
		i += 1
		await get_tree().create_timer(0.5).timeout
		if not is_instance_valid(v) or not is_inside_tree() or v.is_player or v.has_meta("slot") or v.has_meta("yard"):
			return
		if v.hitched:
			continue
		var cam := get_viewport().get_camera_3d()
		if v.global_position.distance_to(Game.player_pos()) > 24.0 or (cam and not cam.is_position_in_frustum(v.global_position + Vector3.UP) and v.global_position.distance_to(Game.player_pos()) > 5.0):
			Game.world.traffic.remove(v)
			return


func _fail(text: String) -> void:
	fail_text = text
	Game.world.player.state = Player.State.DOWN
	Game.set_mode(Game.Mode.DEAD)


# ---------------------------------------------------------------- talk

## Lines spoken while the game goes on.
func _say(lines: Array) -> void:
	Joint.heard(lines)
	chatter.append_array(lines)


func _chat(dt: float) -> void:
	chat_t -= dt
	if chat_t > 0.0 or chatter.is_empty() or talking:
		return
	var l: Array = chatter.pop_front()
	chat_t = Game.line_time(l[0], l[1], 1.3 + (l[1] as String).length() * 0.05)
	Game.say(l[0], l[1], chat_t)
	chat_t += 0.15


func _talk(lines: Array) -> void:
	talking = true
	for l: Array in lines:
		var t := Game.line_time(l[0], l[1], 1.1 + (l[1] as String).length() * 0.052)
		Game.say(l[0], l[1], t, over)
		while t > 0.0:
			if skip_talk:
				break
			t -= get_process_delta_time()
			await get_tree().process_frame
			if Input.is_action_just_pressed("interact") or Input.is_action_just_pressed("punch"):
				break
	talking = false
	Game.say("", "", 0.0)


func _phone_call(lines: Array) -> void:
	var p := Game.world.player
	Game.set_mode(Game.Mode.CUTSCENE)
	if ring:
		ring.queue_free()
		ring = null
	Sfx.at("phone_pick", Game.world.city.payphone_pos + Vector3.UP * 1.4, -2.0)
	_objective("", Vector3.INF)
	p.velocity = Vector3.ZERO
	await get_tree().process_frame
	await _talk(lines)
	Sfx.at("phone_pick", Game.world.city.payphone_pos + Vector3.UP * 1.4, -4.0, 0.8)
	Game.set_mode(Game.Mode.PLAY)
	_next()


var last_thing: Node3D                     # what the last shot of a night is about, when it isn't the car


func _ending(lines: Array) -> void:
	over = true
	chatter.clear()
	_objective("", Vector3.INF)
	var w := Game.world
	Game.set_mode(Game.Mode.CUTSCENE)
	var car := w.player.car
	if car:
		car.hold()
		if is_instance_valid(last_thing): # it stops first, or the camera would look at an empty street
			for i in 180:
				if absf(car.speed) < 0.4 and i > 20:
					break
				await get_tree().physics_frame
			if last_thing is RigidBody3D:
				(last_thing as RigidBody3D).freeze = true
			_look_at_thing(car, last_thing)
		else:
			_look_at_car(car)
	else:
		w.player.velocity = Vector3.ZERO
	await get_tree().create_timer(1.0).timeout
	if car and is_instance_valid(car):
		car.engine_on = false
		Sfx.at("door_open", car.global_position, -3.0)
	await _talk(lines)
	Save.night_done(night)
	finished.emit()
	Game.set_mode(Game.Mode.ENDED)


## From close to the ground behind what hangs on the hook, with the truck beyond it.
func _look_at_thing(car: Vehicle, thing: Node3D) -> void:
	var cam := Game.world.player.cam
	var at := thing.to_global(Vector3(0, 0.9, 0)) + Vector3.UP * 0.2
	var back := at - car.global_position
	back.y = 0.0
	back = back.normalized() if back.length() > 0.5 else car.global_basis.z
	var best := at + back * 2.0 + Vector3.UP * 1.2
	var space := get_world_3d().direct_space_state
	var most := 0.0
	for turn: float in [0.45, -0.45, 0.8, -0.8, 0.15, 1.2, -1.2]:
		var way := back.rotated(Vector3.UP, turn)
		var to := at + way * 5.0 + Vector3.UP * 0.9
		var q := PhysicsRayQueryParameters3D.create(at + Vector3.UP * 0.6, to + way * 0.4, 1 | 2, [car.get_rid(), (thing as CollisionObject3D).get_rid()])
		var hit := space.intersect_ray(q)
		var far := 6.0 if hit.is_empty() else (hit.position as Vector3).distance_to(q.from)
		if far > most + 0.2:
			most = far
			best = to if hit.is_empty() else q.from.lerp(hit.position, 0.85)
	cam.view = PlayerCamera.View.CINE
	cam.global_transform = Transform3D(Basis.IDENTITY, best).looking_at(at.lerp(car.global_position + Vector3.UP * 1.0, 0.12))
	cam.fov = 44.0
	var l := OmniLight3D.new() # a street lamp that happens to be there
	l.light_color = Color(1.0, 0.82, 0.58)
	l.light_energy = 2.2
	l.omni_range = 5.0
	l.light_volumetric_fog_energy = 0.0
	thing.get_parent().add_child(l)
	l.global_position = best.lerp(at, 0.45) + Vector3.UP * 2.0


## A low, long-lens view of the car from whichever side has room.
func _look_at_car(car: Vehicle) -> void:
	var cam := Game.world.player.cam
	var at := car.global_position + Vector3.UP * 0.8
	var best := at + Vector3(2.9, 0.45, -8.0)
	var space := get_world_3d().direct_space_state
	for off: Vector3 in [Vector3(2.9, 0.45, -8.0), Vector3(-2.9, 0.45, -8.0), Vector3(8.0, 0.5, 2.6), Vector3(-8.0, 0.5, 2.6), Vector3(2.9, 0.45, 8.0)]:
		var q := PhysicsRayQueryParameters3D.create(at + Vector3.UP * 0.6, at + off * 1.08, 1 | 2, [car.get_rid()])
		if space.intersect_ray(q).is_empty():
			best = at + off
			break
	cam.view = PlayerCamera.View.CINE
	cam.global_transform = Transform3D(Basis.IDENTITY, best).looking_at(at + Vector3(-1.6 if absf(best.z - at.z) > 5.0 else 0.0, 0, 0))
	cam.fov = 34.0


# ---------------------------------------------------------------- free roam

## Keep playing after a night ends: the story car is handed over and the player is back on the street.
func free_roam() -> void:
	var w := Game.world
	var p := w.player
	var car := p.car
	var at := p.where()
	if car:
		p._exit_car()
		if car != w.traffic.tow:
			car.keep = false
			w.traffic.remove(car)
	if absf(at.x) < 5.0 and absf(at.z) < 20.0:
		p.place(Vector3(1.0, 0.1, 9.0), PI)
	w.traffic.target_car = null
	p.cam.view = PlayerCamera.View.FOOT
	steps = []
	over = false
	Garage.lent = false
	house.free()
	Hideout.lent = false
	Badge.lent = false
	Hideout.loan = {}
	house = Hideout.new(self)
	add_child(house)
	docks.free()
	docks = Docks.new(self)
	add_child(docks)
	w.city.set_power(true)
	clock = -1.0
	w.weather.roam = true
	w.weather.change = 200.0
	_objective("", Vector3.INF)
	Game.set_mode(Game.Mode.PLAY)
	_open_jobs()
	Game.notice.emit("The night is yours. The garage pays double for a %s" % jobs.hot_name())


func _open_jobs() -> void:
	jobs = Jobs.new(self)
	add_child(jobs)
	garage = Garage.new()
	add_child(garage)
	events = Events.new(self)
	add_child(events)
	crimes = Crimes.new(self)
	add_child(crimes)


func price(v: Vehicle) -> int:
	return (jobs.pay_for(v) if jobs else 1) * roundi(v.spec.pay * Crimes.ALLEY * Crimes.worth("cars") * clampf(v.hp / 100.0, 0.1, 1.0) * CarState.left((v.get_meta("off", []) as Array).size()) * (1.4 if v.is_police else 1.0) / 10.0) * 10


## Ways to make money, and to spend it: the garage buys cars, the yard pays for tows, the payphone makes trouble go away.
func _roam() -> void:
	var w := Game.world
	var p := w.player
	if Game.mode != Game.Mode.PLAY:
		return
	var v := p.car
	var dt := get_physics_process_delta_time()
	if Under.below(p.where()): # what is offered in the street stays in the street
		crimes.run(dt)
		return
	if house.leads.run(dt) or events.run(dt) or crimes.run(dt) or jobs.run(dt) or garage.run():
		return
	if Badge.here() and p.can_act():
		if v:
			Badge.me.drive(p, dt)
		elif p.prompt == "" and p.state == Player.State.FOOT and Badge.me.cart(p) or Badge.me.foot(p):
			return
	if v and v == w.traffic.tow and v.hitch.load and Vector2(v.global_position.x - YARD.x, v.global_position.z - YARD.z).length() < 11.0 and absf(v.speed) < 1.6:
		var load := v.hitch.load
		p.prompt = "Leave it at the yard for $%d" % _fee(load) if _ordered(load) and not load.has_meta("paid") else "Let it down in the yard"
		p.prompt_action = "shove"
	elif v and v != w.traffic.tow and _arrived(v, ALLEY) and absf(v.speed) < 2.0:
		if Game.wanted > 0:
			p.prompt = "Not with the police behind you"
			p.prompt_action = ""
			return
		if v.has_meta("mine"):
			p.prompt = "This one is yours. It isn't for sale"
			p.prompt_action = ""
			return
		if v.has_meta("paid"):
			p.prompt = "The yard paid for this one. They won't touch it"
			p.prompt_action = ""
			return
		p.prompt = "Sell it for $%d" % price(v)
		p.prompt_action = "shove"
		if Input.is_action_just_pressed("shove"):
			Ask.first(0, "sell the %s, which is marked keep" % v.spec.name, func() -> void:
				if is_instance_valid(v) and not v.has_meta("paid"):
					v.set_meta("paid", true)
					_paid(price(v), "Sold the %s" % v.spec.name)
					Crimes.warm("cars", 0.16)
					Garage.gone(v)
					_hand_over(v)
					jobs.sold(v), Work.kept(v))
	elif v == null and Game.wanted > 0 and p.global_position.distance_to(w.city.payphone_pos) < 2.0:
		if Save.cash >= FAVOR:
			p.prompt = "Pay $%d to call off the police" % FAVOR
			p.prompt_action = "shove"
			if Input.is_action_just_pressed("shove"):
				Sfx.at("phone_pick", w.city.payphone_pos + Vector3.UP * 1.4, -2.0)
				Save.earn(-FAVOR, "A favor")
				Game.set_wanted(0)
				Game.notice.emit("Somebody owed somebody a favor")
		else:
			p.prompt = "It takes $%d to call off the police" % FAVOR
			p.prompt_action = ""


func _paid(amount: int, why := "") -> void:
	Save.earn(amount, why)
	Game.notice.emit("$%d. That makes $%s" % [amount, Style.money(Save.cash)])
	Sfx.ui("ui", -8.0, 1.3)


## What the yard pays for a car as it stands.
func _fee(v: Vehicle) -> int:
	return roundi(price(v) * 0.5 / 10.0) * 10


## Somebody is waiting for this one: a tow order, or an owner whose car broke down. There is nothing to decide about it.
func _ordered(v: Vehicle) -> bool:
	for d: Dictionary in [jobs.job, events.ev]:
		if d.get("kind", "") in ["tow", "stall"] and d.get("car") is Vehicle and is_instance_valid(d.car) and d.car == v:
			return true
	return false


## The hook lets go of a car. In the yard, in Free Roam, the player says what becomes of it. Cars of the player's own just stand there.
func dropped(v: Vehicle) -> void:
	if crimes and crimes.dropped(v):
		return
	if not roaming() and tasks.crime:
		tasks.crime.dropped(v)
	if roaming() and Vector2(v.global_position.x - YARD.x, v.global_position.z - YARD.z).length() < 17.0:
		if v.has_meta("mine") or (v.has_meta("slot") and Work.off(v).is_empty()): # one with pieces missing can be sold or parted out
			return
		if Garage.inside(v.global_position): # let down behind the door: it is kept, like one that is driven in
			return
		if v.has_meta("paid") or v.hp <= 0.0 or _ordered(v):
			_sell_whole(v)
		else:
			_ask_about(v)


## The yard pays, once for each car, and takes it away.
func _sell_whole(v: Vehicle) -> void:
	if not v.has_meta("paid"):
		v.set_meta("paid", true)
		_paid(_fee(v), "Sold the %s" % v.spec.name)
		jobs.towed(v)
		events.towed(v)
	_take_in(v)


## As soon as it stands still: keep it, part it out or sell it. Closing the page keeps it, so nothing is lost by a wrong key.
func _ask_about(v: Vehicle) -> void:
	if v.has_meta("choosing"):
		return
	v.set_meta("choosing", true) # until then the yard makes no room for it
	var t := 0.0
	while t < 0.4 or v.linear_velocity.length() > 0.15 or v.driver != null or Game.mode != Game.Mode.PLAY:
		await get_tree().create_timer(0.1).timeout
		if not is_instance_valid(v) or not is_inside_tree():
			return
		t += 0.1
		if v.hitched or v.is_player or t > 30.0 or not roaming():
			v.remove_meta("choosing")
			return
	v.remove_meta("choosing")
	if v.hp > 0.0 and Vector2(v.global_position.x - YARD.x, v.global_position.z - YARD.z).length() < 17.0 and not Garage.inside(v.global_position):
		choice(v)


func choice(v: Vehicle) -> void:
	var n: String = v.spec.name
	var rows := []
	var here := Garage.in_yard(v.global_position)
	var done := func(what: Callable) -> Callable:
		return func() -> void:
			Game.set_mode(Game.Mode.PLAY)
			if is_instance_valid(v):
				what.call()
	if here:
		v.locked = false
		v.has_alarm = false
		if not v.has_meta("yard") and not v.has_meta("slot") and Save.yard.size() >= Garage.YARD_ROOM:
			rows.append(["The yard is full. If this one stays, the %s goes to the crusher" % CarSpecs.of(Save.yard[0].kind).name, null])
		rows.append(["Keep it", done.call(func() -> void:
			garage.keep_here(v)
			Game.notice.emit("The %s is yours. It stays in the yard" % n))])
		if Helper.hired():
			var full: bool = Work.data().list.filter(func(j: Dictionary) -> bool: return j.do == "chop").size() >= Work.CARS
			if Work.queued(["chop"], v) or full:
				rows.append(["Part it out: %s" % ("it's on %s's list already" % Helper.NAME if not full else "%s's list is full" % Helper.NAME), null])
			else:
				rows.append(["Part it out: %s does it, and keeps 13%%" % Helper.NAME, done.call(func() -> void:
					garage.keep_here(v, true)
					if not Net.guest():
						Work.mark(v, false)
						Work.me.add("chop", v)
					Game.notice.emit("%s will take the %s apart%s" % [Helper.NAME, n, ", once you let him work again" if Work.data().stop else ""]))])
		if crimes.active == null and jobs.job.is_empty():
			rows.append(["Part it out yourself", done.call(func() -> void:
				garage.keep_here(v)
				crimes.begin("chop", {"car": v}, {}))])
		else:
			rows.append(["Part it out yourself: finish what you're doing first", null])
	else:
		rows.append(["To keep it or part it out, let it down further inside the yard", null])
	rows.append(["Sell it whole for $%s. It's gone after that" % Style.money(_fee(v)), done.call(func() -> void: Ask.first(0, "sell the %s, which is marked keep" % n, func() -> void: if is_instance_valid(v): _sell_whole(v), Work.kept(v)))])
	Hideout.page("What about the %s?" % n, "%d%% sound. Close this to %s" % [roundi(v.hp), "keep it" if here else "leave it where it is"], rows)


## It is sold: as soon as nobody is looking it is gone, and it doesn't come back. Not with somebody still in it.
func _take_in(v: Vehicle) -> void:
	var w := Game.world
	Garage.gone(v)
	v.locked = true
	v.has_alarm = false
	for i in 100000:
		await get_tree().create_timer(0.25).timeout
		if not is_instance_valid(v) or not is_inside_tree() or v.is_player or v.hitched:
			return
		var cam := get_viewport().get_camera_3d()
		var gap := v.global_position.distance_to(Game.player_pos())
		var seen := cam != null and gap < 70.0 and cam.is_position_in_frustum(v.global_position + Vector3.UP * 0.7)
		if i < 7 or seen or gap < v.d.length * 0.5 + 2.0 or p_near(v) or w.crowd.npcs.any(func(n: Variant) -> bool: return is_instance_valid(n) and (n.lies_in == v or n.car == v)):
			continue
		w.traffic.left.erase(v)
		w.traffic.remove(v)
		return


## Somebody is busy at this car: the player has a hand in it.
func p_near(v: Vehicle) -> bool:
	return Game.world.player.haul.laying.any(func(e: Dictionary) -> bool: return (e.has("who") and is_instance_valid(e.who) and e.who.lies_in == v) or (e.has("junk") and is_instance_valid(e.junk) and e.junk.lies_in == v))
