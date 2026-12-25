class_name CrimePrep extends Crime
## The four nights before the big one: looking the bank over, a walk through the 7th Precinct, a line cut on a roof, and a place on a ship.
## Each of them is remembered from 0 to 2 (CrimeBank.did), and makes the last night easier.
var cover := 1.0
var wrong := 0
var asked := false
var line_i := 0
var line_cd := 8.0


func _init() -> void:
	own_key = true


func bar() -> Array:
	return [cover, o.get("bar", "Unnoticed")] if cover < 0.995 or stage in ["look", "desk", "file"] else []


## What the player looks at: close enough, near the middle of the picture, nothing in between.
func looks_at(at: Vector3, reach: float, wide := 0.965) -> bool:
	var eye := p().cam.eye.origin
	var to := at - eye
	if to.length() > reach or (-p().cam.eye.basis.z).dot(to.normalized()) < wide:
		return false
	return true


func hint(lines: Array, gap: float) -> void:
	if line_cd <= 0.0 and line_i < lines.size():
		line_cd = gap
		m._say(lines[line_i])
		line_i += 1


# ---------------------------------------------------------------- 41: looking it over

class Scout extends CrimePrep:
	var seen := {}
	var now: Variant = null
	var stare := 0.0

	func start() -> void:
		home = Bank.at(12, 7)
		var b := Bank.me
		b.job = self
		if not b.near:
			b._make()
		b.clear_people()
		b.guard(Bank.POST.x, Bank.POST.y, Vector2(0, -1))
		b.guard(20.0, 4.4, Vector2(-1, 0), [Vector2(20.0, 4.4), Vector2(4.0, 5.6), Vector2(4.0, 2.4)])
		b.guard(3.0, 12.6, Vector2(0, 1)).set_meta("dozes", true)
		b.folk.append(b._person(["woman2", {}], 6.6, 8.3, Vector2(0, -1)))
		b.folk.append(b._person(["coat", {}], 21.0, 8.9, Vector2(0, -1)))
		b.open("front")
		go("look")

	func quit() -> void:
		if not over and is_instance_valid(Bank.me):
			Bank.me.job = null
			if done:
				Bank.me.shut = true
				Bank.me.open("front", false)
				Bank.me.clear_people()
		super()

	func _things() -> Array:
		var out := []
		for i in Bank.me.men.size():
			var n := Bank.me.men[i]
			if is_instance_valid(n):
				out.append(["g%d" % i, n.eye(), "guard"])
		for i in Bank.me.cams.size():
			out.append(["c%d" % i, (Bank.me.cams[i].node as Node3D).global_position, "camera"])
		out.append(["v", Bank.at(Halls.PLATE, 10.0, 1.4), "vault"])
		return out

	func count(what: String) -> int:
		return seen.keys().filter(func(k: String) -> bool: return k.begins_with(what)).size()

	func work(dt: float) -> void:
		var b := Bank.me
		line_cd -= dt
		var me := p().global_position
		var here := Bank.inside(me) if p().car == null else ""
		if stage == "look":
			var full := seen.size() >= 7
			goal("Look the bank over: %d of 3 guards, %d of 3 cameras%s" % [count("g"), count("c"), "" if seen.has("v") else ", the vault"] if not full else "You've seen it all. Walk out", Bank.at(12, 5) if here == "" else Vector3.INF)
			if here != "":
				hint([[["DANNY", "It's nice. It's like a church, but for money."]], [["NICK", "Look, don't point."], ["DANNY", "I wasn't pointing. I was stretching."]], [["DANNY", "There's one asleep in the back. I can hear him through the wall."]]], 16.0)
				var found := false
				for q: Array in _things():
					if seen.has(q[0]):
						continue
					var from := Bank.uv(me)
					var to := Bank.uv(q[1])
					if q[0] == "g2": # through the open door of his room, or by his snoring
						if from.distance_to(to) > 7.0 or from.y < 6.0:
							continue
					elif q[0] != "v" and not b.clear(from.clamp(Vector2(0.3, 0.3), Vector2(23.7, 13.7)), to.clamp(Vector2(0.3, 0.3), Vector2(23.7, 13.7))):
						continue
					if looks_at(q[1], 15.0):
						found = true
						if now != q[0]:
							now = q[0]
							stare = 0.0
						stare += dt
						p().progress = stare / 1.1
						if stare >= 1.1:
							seen[q[0]] = true
							p().progress = 0.0
							Sfx.ui("ui", -10.0, 1.5)
							Game.notice.emit({"guard": "A guard. That makes %d" % count("g"), "camera": "A camera, %s. That makes %d" % [Bank.CAMS[int(str(q[0]).substr(1))][2] if q[2] == "camera" else "", count("c")], "vault": "The vault. 1911, and proud of it"}[q[2]])
						break
				if not found:
					now = null
				var bad := here != "hall"
				cover = clampf(cover + dt * (-0.16 if bad else 0.05), 0.0, 1.0)
				if bad and not asked:
					asked = true
					Game.shout(b.men[1], Bank.SAY.away[0], 2.4)
				if p().grab.stage != "" or p().arms.showing() or b.men.any(func(n: Variant) -> bool: return is_instance_valid(n) and n.state in [Npc.S.FIGHT, Npc.S.DOWN]):
					cover = 0.0
				if cover <= 0.0:
					fail("THEY'LL REMEMBER YOU NOW")
					return
			if seen.size() >= 2 and (full or here == "") and flat(me, Bank.at(12, 5)) > 7.5:
				if here == "":
					if full:
						_leave()
					elif flat(me, Bank.at(12, 0)) < 14.0:
						if ask("That's enough. Let's go"):
							_leave()

	func _leave() -> void:
		CrimeBank.did("eyes", 2 if seen.size() >= 7 else 1 if seen.size() >= 4 else 0)
		m._say([["NICK", "Three guards, three cameras, one of each asleep."]] if seen.size() >= 7 else [["DANNY", "How many guards was it?"], ["NICK", "Some."]])
		win(0, "")


# ---------------------------------------------------------------- 42: in through the front door

class Blue extends CrimePrep:
	const KNEES := [
		["You're new. Sit, stand, whatever. I can't do either. You know what a knee is?", ["Tell me about it, Sarge", "I'm in a hurry", "It's under the thigh"]],
		["The left one knows when it's going to rain. The right one lies. What do you make of that?", ["I'd trust the left one", "Have you tried sitting down?", "Is there a third one?"]],
		["My doctor says ice. My wife says heat. What do you say?", ["Whatever your wife says", "Whatever the doctor says", "Take the elevator"]],
	]
	const DRAWERS := ["A to D. Alibis, mostly", "E to L. Lost gloves. Eleven hundred gloves", "M. Mercer Street, parking complaints. All about the same tow truck", "Alarms, Banks. This is it", "S to Z. Somebody's lunch"]
	var desk: Npc
	var squad: Array = []
	var tried := {}
	var car_: Vehicle

	func _at(u: float, v: float, y := Halls.FLOOR) -> Vector3:
		return Badge.ground(Halls.STATION, Halls.station(u, v, y))

	func _way(u: float, v: float) -> Vector3:
		return (_at(u, v) - _at(0, 0)).normalized()

	func _sit(look: Array, u: float, v: float, face_: Vector2, y := Halls.FLOOR) -> Npc:
		var n := man(look, "mate", _at(u, v, y))
		n.global_position = _at(u, v, y)
		n.floor_y = y
		n.led = true
		n.set_meta("stay", true)
		var d := _way(face_.x, face_.y)
		n.facing = atan2(-d.x, -d.z)
		n.rotation.y = n.facing
		n.human.play("idle")
		n.reset_physics_interpolation()
		return n

	func start() -> void:
		home = Vector3.INF
		o.bar = "Officer Kessler"
		if o.get("part", "") == "desk":
			Badge.lent = true
			p().dress("cop", {})
			_staff()
			go("door")
		else:
			if not is_instance_valid(Badge.rack) and Badge.me:
				Badge.me._rack()
			go("cart")

	func quit() -> void:
		if not over:
			for n: Variant in squad + [desk]:
				if is_instance_valid(n):
					people.erase(n)
					Game.world.crowd.npcs.erase(n)
					n.queue_free()
			if not (done and o.get("part", "") != "desk"):
				Badge.lent = false
		super()

	func _staff() -> void:
		desk = _sit(["cop", {}], 11.6, 7.0, Vector2(0, -1), Halls.FLOOR + 0.18)
		squad = [_sit(["cop", {}], 5.7, 9.6, Vector2(0, 1)), _sit(["coat", {}], 9.2, 9.6, Vector2(0, 1)), _sit(["denim", {}], 4.9, 3.0, Vector2(1, 0))]

	func work(dt: float) -> void:
		var me := p().global_position
		line_cd -= dt
		match stage:
			"cart":
				var at := Badge.laundry()
				goal("Take a uniform out of the laundry, behind the precinct", at)
				if p().car == null and flat(me, at) < 2.0 and keep_at("Hold to find one that fits", 1.6, dt):
					p().dress("cop", {})
					Badge.lent = true
					Sfx.at("bodyfall_2", me, -14.0, 1.5, 3.0)
					m._say([["DANNY", "It says Kowalski on it."], ["NICK", "Then I'm Kowalski."], ["DANNY", "You don't look like a Kowalski."]])
					win(0, "")
			"door":
				goal("Walk in through the front door", _at(12, 0.6))
				if flat(me, _at(12, 3.4)) < 2.6 and p().car == null:
					asked = false
					go("desk")
			"desk":
				goal("Talk to the desk sergeant", desk.eye() - Vector3.UP * 1.5)
				if not asked and flat(me, _at(11.6, 4.4)) < 2.3 and p().can_act() and t > 0.5:
					asked = true
					_knee(0)
				_nerves(dt, me)
			"file":
				var left_ := []
				for i in 5:
					if not tried.has(i):
						left_.append(i)
				var i := clampi(roundi((_uv(me).x - 14.29) / 0.62), 0, 4)
				goal("Find the alarm plans in the records room", _at(15.6, 12.4))
				if _uv(me).y > 11.4 and _uv(me).x > 13.4 and i in left_:
					if keep_at("Hold to look in drawer %d" % (i + 1), 1.7, dt):
						tried[i] = true
						Game.notice.emit(DRAWERS[i])
						if i == 3:
							Sfx.at("bodyfall_2", me, -12.0, 1.8, 3.0)
							Game.shout(desk, "Kowalski! Come here a second. It's about the left one.", 3.0, "SERGEANT")
							asked = false
							go("out")
				_nerves(dt, me)
			"out":
				goal("Walk out. Don't run", _at(12, -3.0))
				if not asked and _uv(me).y < 5.2 and _uv(me).y > 1.0 and p().can_act() and t > 1.0:
					asked = true
					Game.shout(desk, "It just moved. It never moves. Is it raining?", 3.0, "SERGEANT")
					var rows := ["It's raining, Sarge", "It's always raining, Sarge"]
					Badge.me.put(desk, rows, func(_a: int) -> void:
						Game.shout(desk, "I knew it. Good man, Kowalski. Good man.", 3.0, "SERGEANT"))
				_nerves(dt, me)
				if _uv(me).y < -2.0:
					CrimeBank.did("plans", clampi(2 - wrong - (1 if cover < 0.4 else 0), 0, 2))
					win(0, "")
		if cover <= 0.0:
			Badge.lent = false
			alert(3)
			fail("THAT'S NOT KOWALSKI")

	func _uv(at: Vector3) -> Vector2:
		var l := Transform3D(Basis(Vector3.UP, PI if City.turned(Halls.STATION) else 0.0), City.cell_pos(Halls.STATION)).affine_inverse() * at
		return Vector2(Halls.STATION_X - l.x, l.z + 30.0)

	func _knee(i: int) -> void:
		Game.shout(desk, KNEES[i][0], 4.0, "SERGEANT")
		var rows: Array = KNEES[i][1].duplicate()
		rows.shuffle()
		Badge.me.put(desk, rows, func(a: int) -> void:
			if a < 0:
				return
			if rows[a] == KNEES[i][1][0]:
				Game.shout(desk, ["That's what I said. That's exactly what I said.", "You listen. Nobody listens.", "You married? Stay married."][i], 2.6, "SERGEANT")
			else:
				wrong += 1
				cover -= 0.28
				Game.shout(desk, ["Everybody's in a hurry. Their knees work.", "Hm. Who did you say you were with?", "You'll see. You'll get knees too."][i], 2.6, "SERGEANT")
			if i < 2:
				get_tree().create_timer(2.8, false).timeout.connect(func() -> void:
					if is_instance_valid(self) and not over and stage == "desk":
						_knee(i + 1))
			else:
				m._say([["SERGEANT", "Records is through there, on the right. Take your time. I have to."]])
				go("file"))

	## They work here. Whoever hangs about, runs, or walks into the squad room gets looked at.
	func _nerves(dt: float, me: Vector3) -> void:
		var q := _uv(me)
		var by := 0.02
		if q.y > 8.3 and q.x < 13.4:
			by = -0.12
			hint([[["DETECTIVE", "You lost? Records is the other door."]]], 30.0)
		elif q.y > 0.0 and Vector3(p().velocity.x, 0, p().velocity.z).length() > 4.4:
			by = -0.16
		if p().arms.showing() and p().weapon != "revolver" or p().grab.stage != "":
			by = -0.8
		if not Badge.me.quiz.is_empty():
			by = 0.0
		cover = clampf(cover + by * dt, 0.0, 1.0)
		if squad.any(func(n: Variant) -> bool: return is_instance_valid(n) and n.state == Npc.S.DOWN) or not is_instance_valid(desk) or desk.state == Npc.S.DOWN:
			cover = 0.0


# ---------------------------------------------------------------- 43: over the roofs

class High extends CrimePrep:
	const WIRES := [["red", Color(0.75, 0.06, 0.04)], ["yellow", Color(0.80, 0.58, 0.05)], ["green", Color(0.10, 0.55, 0.16)], ["blue", Color(0.08, 0.20, 0.70)]]
	const FEAR := ["It's high. It's quite high, Nicky.", "I'm looking at my shoes. My shoes are fine.", "Is it supposed to move? The building. Is it supposed to move?", "People live up here? On purpose?", "Don't say jump. Say step. Say big step.", "I can see the garage. I miss the garage.", "If I fall, tell everybody I was pushed.", "I'm not scared. I'm holding on to this because it's nice."]
	var dan: Npc
	var hop_cd := 0.0
	var right := 2
	var mark: Node3D
	var up_ := false

	func start() -> void:
		home = Bank.at(12, 7)
		Rooftops.lent = true
		Bank.me.shut = true
		right = 2
		go("climb")

	func quit() -> void:
		super()

	func _on_bank(at: Vector3) -> bool:
		return at.y > 6.5 and Bank.room(Bank.uv(at)) != ""

	func work(dt: float) -> void:
		var me := p().global_position
		line_cd -= dt
		var r := Rooftops.me
		dan = m.tasks.who("danny", true)
		if is_instance_valid(dan):
			_danny(dt, me)
		if me.y > 4.0:
			up_ = true
			if line_cd <= 0.0 and line_i < FEAR.size() and is_instance_valid(dan):
				line_cd = 13.0
				Game.shout(dan, FEAR[line_i], 3.0, "DANNY")
				line_i += 1
		match stage:
			"climb":
				goal("Get up on the roofs and cross to the bank" if me.y < 4.0 else "Cross the roofs to the bank", Bank.at(12, 7, Halls.TOP))
				if _on_bank(me):
					m._say([["NICK", "This is it. Skylight, and the box in the corner."], ["DANNY", "Can I sit down? I'm going to sit down."]])
					go("mark")
			"mark":
				var at := Bank.at(12.0, Halls.HOLE.position.y - 0.7, Halls.TOP)
				goal("Mark the skylight", at)
				if flat(me, at) < 1.6 and me.y > 6.5 and keep_at("Hold to chalk a cross on the frame", 1.8, dt):
					_chalk()
					m._say([["DANNY", "Why chalk? It's the only skylight."], ["NICK", "In the dark, on a rope, it's nice to know."]])
					go("line")
			"line":
				var at := Bank.at(20.5, 12.0, Halls.TOP)
				goal("Cut the alarm line. The plans say green", at)
				if flat(me, at) < 1.7 and me.y > 6.5:
					if not asked and ask("Open the alarm box"):
						asked = true
						Sfx.at("clank", at, -8.0, 1.5)
						_wires()
			"quiet":
				goal("Get down and wait for him to go", Vector3.INF)
				hide_(dt, me)
			"down":
				goal("Get back down to the street")
				if me.y < 1.0 and p().grounded and Bank.inside(me) == "":
					CrimeBank.did("line", clampi(2 - wrong, 0, 2))
					win(0, "")

	func _wires() -> void:
		var rows := []
		for w: Array in WIRES:
			rows.append("The %s one" % w[0])
		if dan:
			Game.shout(dan, "Green. Or it was the one that looked green. The lamp was yellow.", 3.6, "DANNY")
		Badge.me.put(dan, rows, func(a: int) -> void:
			if a < 0:
				asked = false
				return
			Sfx.at("lock", p().global_position + Vector3.UP, -2.0, 2.0, 5.0)
			if a == right:
				m._say([["NICK", "Green."], ["DANNY", "Nothing happened."], ["NICK", "That's what it sounds like when it works."]])
				go("down")
			else:
				wrong += 1
				var b := sound("car_alarm", Bank.at(12, 0, 5.0), -4.0)
				get_tree().create_timer(3.0, false).timeout.connect(func() -> void: if is_instance_valid(b): b.queue_free())
				m._say([["NICK", "That wasn't green."], ["DANNY", "It's dark! They're all sort of green!"], ["RADIO", "Alarm on Mercer. Car nine, have a look. Shine the light around."]])
				cover = 1.0
				go("quiet"))

	## A car stops below and shines a lamp about.
	func hide_(dt: float, me: Vector3) -> void:
		var q := Bank.uv(me)
		var edge := q.y < 3.0 or me.y < 4.0
		cover = clampf(cover + (-0.25 if edge else 0.03) * dt, 0.0, 1.0)
		if edge:
			tell("Away from the edge. He's looking up")
		if cover <= 0.0:
			alert(1)
			wrong += 1
		if t > 9.0 or cover <= 0.0:
			m._say([["RADIO", "Nothing. It's the wind. It's always the wind."], ["NICK", "Now the green one."]])
			go("down")

	func _chalk() -> void:
		mark = Node3D.new()
		var k := Kit.new()
		var c := Bank.at(12.0, Halls.HOLE.position.y - 0.35, Halls.TOP + 0.012)
		for s: float in [-1.0, 1.0]:
			k.tube(Props.white(), PackedVector3Array([c + Vector3(-0.22, 0, -0.16 * s), c + Vector3(0.22, 0, 0.16 * s)]), 0.014, 5)
		k.commit(mark, "chalk", false)
		Game.world.add_child(mark)
		bits.append(mark)
		Sfx.at("lock", c, -12.0, 0.6, 3.0)

	## He comes along: up the same ladder, over the same walls, a little behind.
	func _danny(dt: float, me: Vector3) -> void:
		var r := Rooftops.me
		hop_cd -= dt
		if r.moving(dan) or dan.state != Npc.S.WAIT:
			return
		dan.led = true
		var i := r.roof_at(dan.global_position, 0.3) if dan.global_position.y > 3.0 else -1
		var j := r.roof_at(me, 0.3) if me.y > 3.0 else -1
		if i < 0:
			if j >= 0 and r.climb.is_empty(): # up after him
				var best := {}
				for c: Dictionary in r.climbs:
					if c.low < 0 and not c.path.is_empty() and (best.is_empty() or c.path[0].distance_to(dan.global_position) < best.path[0].distance_to(dan.global_position)):
						best = c
				if not best.is_empty():
					r._make_solid()
					var path: PackedVector3Array = best.path.duplicate()
					path.insert(0, dan.global_position)
					r.send(dan, path, 2.4)
			elif flat(dan.global_position, me) > 3.2:
				dan.march(me, dt, 3.4)
			else:
				dan.human.play("idle")
			return
		if j >= 0 and i != j:
			var path := r.way(i, j, dan.global_position)
			if not path.is_empty():
				r.send(dan, path, 2.2)
				return
		if j == i and flat(dan.global_position, me) > 2.6:
			dan.march(Vector3(me.x, dan.global_position.y, me.z), dt, 2.4)
		elif j == i or j < 0:
			dan.human.play("idle")
		elif hop_cd <= 0.0 and flat(dan.global_position, me) > 14.0: # no way for somebody who won't jump: he finds the stairs
			hop_cd = 6.0
			dan.global_position = Vector3(r.roofs[j].rect.get_center().x, r.roofs[j].top, r.roofs[j].rect.get_center().y)
			dan.floor_y = dan.global_position.y
			dan.reset_physics_interpolation()


# ---------------------------------------------------------------- 44: a place on a ship

class Boat extends CrimePrep:
	const DEAL := [
		["One container, no papers, no questions. Six hundred.", ["Four. And you never saw it", "Six hundred is fine", "What if it knocks?"]],
		["What's in it? I have to write something.", ["Accordions", "Money", "My brother, probably"]],
	]
	var clerk: Npc
	var box: Docks.Box
	var paid := false
	var by_hand := true

	func start() -> void:
		home = Vector3.INF
		Docks.lent = true
		Docks.me.sail = 500.0
		box = Docks.Box.new(3, 1)
		Docks.me.add_child(box)
		box.global_position = Vector3(10.0, 0.0, Waterfront.PAD_Z)
		box.shut = 1.0
		box._pose()
		Docks.me.boxes.append(box)
		bits.append(box)
		go("desk")

	func quit() -> void:
		if not over and is_instance_valid(box):
			Docks.me.boxes.erase(box)
			if Crane.me.load == box:
				Crane.me.let_go()
			Crane.me.job = {}
		super()

	func work(dt: float) -> void:
		var me := p().where()
		match stage:
			"desk":
				goal("Pay for a place on the ship, at the pier office", Waterfront.DESK)
				if p().car == null and flat(me, Waterfront.DESK) < 2.2 and p().can_act() and not asked:
					if ask("Ask about the ship"):
						asked = true
						_deal(0)
			"crane":
				var pad := CrimeBank.PAD
				goal("Set the container down on pad B with the crane", pad if Crane.me.load == box else box.global_position)
				if Crane.me.seated:
					by_hand = true
				var down: bool = Crane.me.load != box and Crane.me.job.is_empty() and box not in Crane.me.falling
				if down and absf(box.global_position.x - pad.x) < 7.0 and absf(box.global_position.z - pad.z) < 12.0 and box.global_position.y < 0.6:
					m._say([["CRANE MAN", "On pad B. It's nearly straight. I've seen worse."]])
					go("car")
				elif not Docks.me.boxes.has(box): # in the harbor
					fail("THAT WAS THE CONTAINER")
				elif p().car == null and not Crane.me.seated and Crane.me.job.is_empty() and flat(me, Waterfront.DESK) < 2.2 and t > 2.0:
					if ask("Let the crane man do it"):
						wrong += 1
						Crane.me.order(box, pad)
						m._say([["CRANE MAN", "Sure. It's only my job."]])
			"car":
				box.swing(false, dt)
				var v: Vehicle = m._car("spare", true)
				if v == null or v.hp <= 0.0:
					fail("THE CAR IS SCRAP")
					return
				var l := box.to_local(v.global_position)
				var in_ := absf(l.x) < 1.6 and l.z < box.size.z * 0.5 and l.z > -box.size.z * 0.5 + float(v.d.length) * 0.5 - 0.4
				goal("Drive the car into the container" if not in_ else "Get out and shut the doors", box.to_global(Vector3(0, 0, -box.size.z * 0.5 - 4.0)) if p().car == v else v.global_position)
				if in_ and p().car == v:
					tell("That's far enough. Get out")
				if in_ and p().car == null:
					var mouth := box.to_global(Vector3(0, 0, -box.size.z * 0.5 - 1.2))
					goal("Shut the doors", mouth)
					if flat(me, mouth) < 2.8 and ask("Shut the doors"):
						Sfx.at("door_close", mouth, 0.0, 0.6, 12.0)
						if v.hp < 60.0:
							wrong += 1
						go("shut")
			"shut":
				box.swing(true, dt)
				goal("")
				if box.shut >= 1.0:
					CrimeBank.did("boat", clampi(2 - wrong, 0, 2))
					win(0, "")

	func _deal(i: int) -> void:
		var who: Variant = Docks.me.folk.get("clerk")
		var n: Npc = who if is_instance_valid(who) else null
		if n:
			Game.shout(n, DEAL[i][0], 3.4, "CLERK")
		else:
			say("CLERK", DEAL[i][0])
		var rows: Array = DEAL[i][1].duplicate()
		rows.shuffle()
		Badge.me.put(n, rows, func(a: int) -> void:
			if a < 0:
				asked = false
				return
			if rows[a] != DEAL[i][1][0] and i == 1:
				wrong += 1
			if i == 0:
				_deal.call_deferred(1)
			else:
				m._say([["CLERK", "Accordions. Again. Fine."], ["NICK", "There's a crane?"], ["CLERK", "There's a crane. The man's asleep. The key's in it."]])
				go("crane"))


# ---------------------------------------------------------------- 45: which way in

class Plan extends CrimePrep:
	const WAYS := [
		["front", "The front door: in uniform, answering an alarm you set off yourself", "Danny plays the dispatcher. He's been practicing"],
		["roof", "The roof: down through the skylight on a rope, without a sound", "Danny holds the rope. He bought it himself"],
		["wall", "The back wall: hook the truck to the steel door and pull", "Danny looks after the truck"],
	]

	func start() -> void:
		home = Vector3.INF
		go("wall")

	func work(_dt: float) -> void:
		var at := Warehouse.at(Hideout.PLAN.x, Hideout.PLAN.y, Warehouse.HIGH)
		goal("Choose the way in, on the planning wall upstairs", at)
		if p().car == null and p().global_position.distance_to(at) < 2.3 and ask("Look at the planning wall"):
			page()

	func page() -> void:
		var rows := []
		for w: Array in WAYS:
			rows.append([w[1], pick.bind(w[0])])
			rows.append([w[2], null])
		rows.append(["What you've got", null, true])
		for q: Array in [["eyes", ["You never got a good look at the guards", "You know about most of the guards", "You know every guard. Fewer of them are awake"]], ["plans", ["No alarm plans to speak of", "Half the alarm plans", "The alarm plans. The cameras are off, and there's more time"]], ["line", ["The alarm line was left the way it was", "The alarm line is cut. Nearly", "The alarm line is cut. They'll be slow"]], ["boat", ["The ship is waiting. Probably", "There's a place on the ship", "The ship is paid for, and half the roadblocks look the other way"]]]:
			rows.append([q[1][CrimeBank.prep(q[0])], null])
		Hideout.page("The Mercer Savings Bank", "Three ways in", rows)

	func pick(way: String) -> void:
		m.tasks.made["way"] = way
		Game.set_mode(Game.Mode.PLAY)
		m._say({"front": [["NICK", "The front door."], ["DANNY", "Dispatch here. Over. Was that good?"]], "roof": [["NICK", "The roof."], ["DANNY", "Again?"]], "wall": [["NICK", "The wall."], ["DANNY", "Finally. Something we're good at."]]}[way])
		win(0, "")
