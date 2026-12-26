extends "res://scripts/dev/autoplay.gd"
## Test tool: plays the rooms over the garage and everything around it. Used with --play=h_<name>.
var H: Hideout
var bad := 0


func _ready() -> void:
	Game.notice.connect(func(t: String) -> void: print("     - ", t))
	super()


func check(what: String, ok: bool) -> void:
	super(what, ok)
	if not ok:
		bad += 1


## Free Roam with this much money and this in the warehouse.
func roam_with(house := {}, cash := 20000) -> void:
	hardy = false
	Save.fetch()
	Save.cash = cash
	Save.reached = 41
	Save.house = house.duplicate(true)
	Hideout.data()
	await _free_roam()
	H = main.session.mission.house
	main.session.mission.word.crew_cd = 1e9
	H.guests.visit_cd = 1e9


func all_fixed() -> Dictionary:
	var d := {}
	for q: String in Hideout.FIX:
		d[q] = Hideout.FIX[q].most
	return d


func calm(gap := 40.0) -> void: # nobody about but whoever the test needs
	for n: Variant in main.session.crowd.npcs.duplicate():
		if is_instance_valid(n) and n.state != Npc.S.DRIVE and not n.guest and not n.keep and n.dist_to_player() < gap:
			main.session.crowd.npcs.erase(n)
			n.queue_free()


func press(a: String, t: float) -> void:
	Input.action_press(a)
	await secs(t)
	Input.action_release(a)
	await secs(0.1)


func somebody(at: Vector3, yaw := 0.0, look: Array = ["denim", {}]) -> Npc:
	var n: Npc = main.session.crowd.spawn_at(look.duplicate(true), "ped", at)
	n.keep = true
	n.state = Npc.S.WAIT
	n.timer = 1e9
	n.facing = yaw
	n.rotation.y = yaw
	return n


## A tied-up person, with everything the game knows about them.
func bundle(at: Vector3, kind := "") -> Npc:
	var n := somebody(at)
	await secs(0.1)
	Folks.file(n, kind)
	n.keep = false
	p.grab.tie(n)
	return n


func up(u: float, v: float) -> Vector3:
	return Warehouse.at(u, v, Warehouse.HIGH + 0.05)


func low(u: float, v: float) -> Vector3:
	return Warehouse.at(u, v, Warehouse.LOW + 0.05)


# ---------------------------------------------------------------- taking somebody

func h_grab() -> void:
	await roam_with({"own": true})
	var spot := Vector3(-24.0, 0.15, 31.6)
	calm()
	p.place(spot, 0.0)
	await secs(0.3)
	calm()
	var n := passer(spot + Vector3(0, 0, -1.0), 0.0)
	face(n.global_position)
	await secs(0.3)
	check("behind somebody: '%s'" % p.prompt, p.prompt.begins_with("Hold to grab"))
	Input.action_press("interact")
	await secs(0.5)
	check("held", p.grab.who == n)
	await snap("hold")
	await secs(3.5)
	await snap("tie")
	await secs(4.5)
	Input.action_release("interact")
	check("tied", is_instance_valid(n) and n.tied and n.state == Npc.S.DOWN)
	check("people know them by name: %s" % n.get_meta("file", {}).get("name", "-"), n.has_meta("file"))
	await secs(1.5)
	await snap("tied")
	# let go half way
	var o := passer(spot + Vector3(6, 0, -1.0), 0.0)
	p.place(spot + Vector3(6, 0, 0), 0.0)
	face(o.global_position)
	await secs(0.3)
	Input.action_press("interact")
	await secs(0.6)
	Input.action_release("interact")
	await secs(0.4)
	check("let go, they tear loose", p.grab.who == null and not o.tied and o.state != Npc.S.DOWN)
	if is_instance_valid(o):
		o.queue_free()
	# seen from the front it doesn't work
	var f := passer(spot + Vector3(12, 0, -1.0), PI)
	p.place(spot + Vector3(12, 0, 0), 0.0)
	face(f.global_position)
	await secs(0.4)
	check("not from the front: '%s'" % p.prompt, not p.prompt.begins_with("Hold to grab"))
	if is_instance_valid(f):
		f.queue_free()
	# somebody watches
	Game.set_wanted(0)
	var w := passer(spot + Vector3(18, 0.0, 5.0), PI)
	w.keep = false
	var g := passer(spot + Vector3(18, 0, -1.0), 0.0)
	p.place(spot + Vector3(18, 0, 0), 0.0)
	face(g.global_position)
	await secs(0.3)
	print("     prompt '%s' me %s them %s state %d, act %s, witness %s" % [p.prompt, p.global_position, g.global_position, g.state, p.can_act(), w.global_position])
	Input.action_press("interact")
	await secs(2.6)
	print("     stage %s part %.2f who %s me %s" % [p.grab.stage, p.grab.part, p.grab.who, p.global_position])
	check("somebody saw it: the clothes are remembered (%.2f), the witness %s" % [Closet.burnt(), w.state], Closet.burnt() > 0.0 and w.state != Npc.S.WAIT)
	Input.action_release("interact")
	await secs(0.2)
	if p.grab.stage == "keep": # let go of E while tying: now a hostage
		await tap("shove")
	# out cold already: hold to tie
	calm()
	var k := passer(spot + Vector3(24, 0, -1.2), 0.0)
	p.place(spot + Vector3(24, 0, 0), 0.0)
	k._knock_out(Vector3(0.2, 0.3, 0), Vector3.ZERO, "Pelvis")
	await secs(1.6)
	p.place(k.lying_at() + Vector3(0, 0, 1.1), 0.0)
	face(k.lying_at(), -0.7)
	await secs(0.3)
	print("     prompt '%s'" % p.prompt)
	Input.action_press("interact")
	await secs(3.9)
	Input.action_release("interact")
	check("one who was out is tied", k.tied)
	# twelve one after the other: it never runs out
	main.session.police.set_physics_process(false)
	var done := 0
	for i in 12:
		p.arrest = 0.0
		if is_instance_valid(n):
			n.queue_free()
		calm()
		p.place(spot, 0.0)
		n = passer(spot + Vector3(0, 0, -1.0), 0.0)
		face(n.global_position)
		await secs(0.3)
		Input.action_press("interact")
		var t := 0.0
		while is_instance_valid(n) and not n.tied and t < 9.0:
			await secs(0.1)
			t += 0.1
		Input.action_release("interact")
		if not (is_instance_valid(n) and n.tied):
			print("     %d: '%s' stage '%s' part %.2f who %s them %s at %s, me %s, act %s '%s' %s" % [i, p.prompt, p.grab.stage, p.grab.part, p.grab.who, is_instance_valid(n) and n.state, n.global_position if is_instance_valid(n) else null, p.global_position, p.can_act(), p.action, p.haul.who])
		done += 1 if is_instance_valid(n) and n.tied else 0
		await secs(0.3)
	check("%d of 12 more tied up" % done, done == 12)


## Every vehicle and every place in it, thrown and carried; the tarp; a knock from the trunk.
func h_load() -> void:
	await roam_with({"own": true, "tarp": 2})
	main.session.mission.set_physics_process(false)
	var tr: Traffic = main.session.traffic
	tr.set_process(false)
	var h := p.haul
	var kinds: Array = Array(str(Settings.user_args.get("kinds", "")).split(",", false))
	if kinds.is_empty():
		kinds = CarSpecs.ALL.keys()
	var part := int(Settings.user_args.get("part", "0"))
	var of := int(Settings.user_args.get("of", "1"))
	for i in kinds.size():
		if i % of != part:
			continue
		var kind: String = kinds[i]
		calm(60.0)
		var v := tr.spawn(kind, Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(-20, 0.05, 36.5)), Color(0.10, 0.012, 0.012), {"age": 0.1})
		v.locked = false
		await secs(0.3)
		var said := []
		var all := true
		for where: String in ["back", "bed", "seat"]:
			if not v.d.has({"back": "hold", "bed": "bed", "seat": "bench"}[where]) or (where == "back" and v.d.has("bed")) or h._free_place({"node": v, "where": where}) < 0:
				continue
			if where == "seat" and not v.visual.data.parts.any(func(q: Dictionary) -> bool: return q.name == "door_l"): # two doors: the front seat fills up first
				while h._free_place({"node": v, "where": "front"}) >= 0:
					h._lay(await bundle(v.to_global(Vector3(3.0, 0.2, 0.0))), {"node": v, "where": "front"}, h._free_place({"node": v, "where": "front"}))
					await secs(0.8)
			var n := await bundle(v.to_global(Vector3(0.4, 0.2, float(v.d.length) * 0.5 + 3.0)))
			await secs(0.4)
			h.pick(n)
			await secs(1.0)
			if h.who == null:
				print("     not picked up: mode %d, state %d, valid %s, me %s hp %.0f wanted %d, action '%s', climbing %s" % [Game.mode, p.state, is_instance_valid(n), p.global_position, p.hp, Game.wanted, p.action, Rooftops.busy()])
			var ok := false
			for tries in 16: # stand where the prompt for this place comes up
				var end: float = float(v.d.length) * 0.5
				var q := Vector3(0.1, 0.1, end + 0.7) if where != "seat" else Vector3((v.d.half_width + 0.5) * (1.0 if tries % 2 == 0 else -1.0), 0.1, -1.0 + (tries / 2) * 0.25)
				p.place(v.to_global(q), 0.0)
				face(v.to_global(Vector3(0, 0, q.z if where == "seat" else 0.0)), -0.3)
				await secs(0.12)
				if Settings.user_args.has("trace") and where == "seat" and tries % 2 == 0:
					print("       z %.2f: '%s' local %s who %s" % [q.z, p.prompt, v.to_local(p.global_position), h.who != null])
				if not ("seat" in p.prompt if where == "seat" else p.prompt.begins_with("Put in the") or p.prompt.begins_with("Lay")) or (where == "seat" and "front" in p.prompt and tries < 14):
					continue
				await tap("interact")
				await secs(1.6)
				if n.lies_in == v:
					ok = true
					break
			said.append("%s %s" % [n.lies_at if n.lies_in else where + ":'%s'" % p.prompt, "ok" if ok else "NO"])
			all = all and ok
			if not ok:
				print("     '%s' who %s lift %.2f valid %s, mode %d state %d act %s action '%s' roof %s crane %s swim %s car %s grab '%s' stun %.1f at %s, wants %s, handles %s, badge %s" % [p.prompt, h.who, h.lift, is_instance_valid(n), Game.mode, p.state, p.can_act(), p.action, Rooftops.busy(), Crane.busy(), Harbor.swimming(), p.car, p.grab.stage, p.stun if "stun" in p else 0.0, v.to_local(p.global_position), where, p.handles.run() if p.handles else false, Badge.busy(p)])
				if h.who == n:
					h.drop()
				n.queue_free()
			elif where == "bed" and Tarp.wanted(v):
				Tarp.put(v)
				await secs(0.1)
				said.append("tarped" if Tarp.on(v) else "NO TARP")
				all = all and Tarp.on(v)
				Tarp.off(v)
		check("%s: %s" % [kind, ", ".join(said)], all)
		for n: Variant in main.session.crowd.npcs.duplicate():
			if is_instance_valid(n) and n.lies_in == v:
				Hideout.data().out.erase(n.get_meta("file", {}))
				main.session.crowd.npcs.erase(n)
				n.queue_free()
		tr.remove(v)
		await secs(0.1)


## Thrown into everything that is open, from three metres.
func h_throw() -> void:
	await roam_with({"own": true})
	main.session.mission.set_physics_process(false)
	var tr: Traffic = main.session.traffic
	tr.set_process(false)
	var h := p.haul
	for kind: String in ["pickup", "crewcab", "sedan", "van", "minitruck", "boxtruck", "tow", "suv", "wagon"]:
		calm(60.0)
		var v := tr.spawn(kind, Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(-20, 0.05, 36.5)), Color(0.10, 0.012, 0.012), {"age": 0.1})
		v.locked = false
		await secs(0.3)
		for q: String in v.visual.doors().names(["trunk", "hatch", "gate", "roll"]):
			h.open_part(v, q, true)
		await secs(0.8)
		var hit := false
		for gap: float in [1.6, 2.1, 2.6, 3.1]:
			var n := await bundle(v.to_global(Vector3(0.4, 0.2, float(v.d.length) * 0.5 + 4.0)))
			await secs(0.3)
			h.pick(n)
			await secs(1.0)
			p.place(v.to_global(Vector3(0.0, 0.1, float(v.d.length) * 0.5 + gap)), 0.0)
			face(v.global_position, 0.05)
			await secs(0.3)
			await tap("punch")
			for w in 22:
				await secs(0.1)
				if n.lies_in:
					break
			if n.lies_in == v:
				hit = true
				check("%s: thrown in from %.1f m, lies in the %s, still tied %s" % [kind, gap, n.lies_at, n.tied], n.tied)
			Hideout.data().out.erase(n.get_meta("file", {}))
			main.session.crowd.npcs.erase(n)
			n.queue_free()
			await secs(0.1)
			if hit:
				break
		check("%s can be thrown into" % kind, hit)
		tr.remove(v)


# ---------------------------------------------------------------- keeping them

## Whether every one of them is where the books say, once, on a floor and not in a wall.
func roll_call(label: String, want: int) -> void:
	var ids := {}
	var wrong := []
	for g: Dictionary in Guests.list():
		if ids.has(int(g.id)):
			wrong.append("%s twice" % g.name)
		ids[int(g.id)] = true
		var n: Variant = H.guests.live.get(int(g.id))
		if not is_instance_valid(n):
			wrong.append("%s isn't there" % g.name)
			continue
		var q := Warehouse.uv(n.global_position)
		if int(g.room) < Guests.CHAIR and (not Warehouse.cell(int(g.room)).grow(-0.2).has_point(q) or absf(n.global_position.y - Warehouse.HIGH) > 0.4):
			wrong.append("%s stands at %s %.1f, not in room %d" % [g.name, q, n.global_position.y, int(g.room) + 1])
	var extra: int = main.session.crowd.npcs.filter(func(n: Variant) -> bool: return is_instance_valid(n) and n.guest and n.has_meta("file") and not ids.has(int(n.get_meta("file").id))).size()
	check("%s: %d of %d there%s%s" % [label, ids.size(), want, "" if wrong.is_empty() else ", " + "; ".join(wrong), "" if extra == 0 else ", %d too many" % extra], ids.size() == want and wrong.is_empty() and extra == 0)


func h_house() -> void:
	await roam_with({"own": true, "fix": {"rooms": 2, "lift": 1}})
	p.place(up(12.0, 18.9), PI)
	await secs(1.0)
	for i in 13:
		var n := await bundle(up(12.0, 18.9))
		p.haul.pick(n)
		await secs(0.9)
		var mid := Warehouse.uv(Warehouse.cell_mid(i))
		p.place(up(mid.x, mid.y), 0.0)
		await secs(0.35)
		if i in [0, 12]:
			print("     '%s'" % p.prompt)
		await tap("interact")
		await secs(0.3)
	roll_call("thirteen rooms filled by hand", 13)
	check("the fourteenth finds no room", Guests.free_room() == -1)
	p.place(low(-4.0, 20.0), 0.0)
	for i in 4:
		var n := await bundle(low(-4.0, 20.0))
		p.haul.pick(n)
		await secs(0.9)
		var c: Vector2 = Furnish.SPARE[i]
		p.place(low(c.x, c.y - 0.8), PI)
		await secs(0.35)
		print("     chair %d: '%s'" % [i, p.prompt])
		await tap("interact")
		await secs(0.3)
	roll_call("and four chairs downstairs", 17)
	var no: int = Hideout.data().night_no
	H.sleep()
	check("no sleep while somebody sits downstairs", int(Hideout.data().night_no) == no)
	await secs(4.0)
	roll_call("a little later", 17)
	for g: Dictionary in Guests.list().filter(func(q: Dictionary) -> bool: return int(q.room) >= Guests.FLOOR):
		H.guests.fetch(g)
		p.haul.drop()
	check("nobody waits now", Guests.waiting().is_empty())
	await secs(0.3)
	# out of one room, across the elevator, on the cart
	var one: Dictionary = Guests.list()[3]
	p.place(up(12.0, 18.9), 0.0)
	H.guests.fetch(one)
	await secs(1.0)
	p.place(up(-7.4, 19.0), -PI * 0.5)
	await secs(0.5)
	print("     by the elevator: '%s'" % p.prompt)
	p.place(up(-11.0, 18.8), -PI * 0.5)
	await secs(0.4)
	print("     on it: '%s'" % p.prompt)
	await tap("interact")
	await secs(0.3)
	check("on the cart", int(one.room) >= Guests.CART)
	H.call_lift()
	await secs(5.0)
	var n: Variant = H.guests.live.get(int(one.id))
	check("they ride down with it, to %.2f; the player too, %.2f" % [n.global_position.y if is_instance_valid(n) else -1.0, p.global_position.y], is_instance_valid(n) and n.global_position.y < 1.0 and p.global_position.y < 1.0)
	roll_call("after the elevator", 13)


## Saved, closed and opened again.
func h_keep() -> void:
	await roam_with({"own": true, "fix": all_fixed(), "tarp": 2, "arms": ["crowbar", "bat", "revolver", "pump"], "carry": ["bat", "revolver"], "shots": {"revolver": 9}, "stock": {"pump": 12}, "safe": 4100})
	p.place(up(12.0, 18.9), PI)
	await secs(0.5)
	for i in 13:
		var n := await bundle(up(12.0, 18.9))
		H.guests.put(n, i)
		await secs(0.05)
	var g: Dictionary = Guests.list()[2]
	g.told.append("cash")
	g.money = 0
	var t := Tips.make(Guests.list()[5], false)
	Tips.pin(t)
	Hideout.data().goods = [{"kind": "stereo", "n": 4}] if Hideout.data().goods is Array and false else Hideout.data().goods
	roll_call("before", 13)
	var tr: Traffic = main.session.traffic
	var v := tr.spawn("sedan", Transform3D(Basis(Vector3.UP, PI * 0.5), Warehouse.bay(1) + Vector3.UP * 0.1), Color(0.3, 0.05, 0.05), {})
	v.locked = false
	await secs(1.0)
	for i in 3:
		var j := Junk.make(["crate", "tire", "box"][i] if Junk.KINDS.has(["crate", "tire", "box"][i]) else Junk.KINDS.keys()[i], low(0.4, 13.2 + i) + Vector3.UP * 0.4)
		if j.get_parent() == null:
			main.session.add_child(j)
	p.place(low(-4.0, 8.0), 0.0)
	await secs(4.0)
	p.place(up(12.0, 18.9), PI)
	await secs(1.0)
	var goods: int = Hideout.data().goods.size()
	var cars_in := _cars_in()
	Save.keep()
	var a := var_to_str(Save.house)
	Save.read = false
	Save.house = {}
	Save.fetch()
	var b := var_to_str(Save.house)
	var diff_ := _differs(str_to_var(a), Save.house, "house")
	check("the file has the same in it (%d and %d signs)" % [a.length(), b.length()], diff_.is_empty())
	for q: String in diff_:
		print("     " + q)
	if a != b:
		var i := 0
		while i < mini(a.length(), b.length()) and a[i] == b[i]:
			i += 1
		print("     differs: %s <> %s" % [a.substr(maxi(0, i - 60), 110).replace("\n", " "), b.substr(maxi(0, i - 60), 110).replace("\n", " ")])
	await _free_roam()
	H = main.session.mission.house
	p.place(up(12.0, 18.9), PI)
	await secs(1.5)
	roll_call("opened again", 13)
	p.place(low(-4.0, 8.0), 0.0)
	await secs(3.0)
	check("downstairs: %d of %d cars, %d of %d things" % [_cars_in(), cars_in, Hideout.data().goods.size(), goods], _cars_in() == cars_in and cars_in > 0 and Hideout.data().goods.size() == goods and goods == 3)
	p.place(up(12.0, 18.9), PI)
	await secs(1.0)
	check("weapons, shots and money", "revolver" in Hideout.data().arms and int(Hideout.data().shots.revolver) == 9 and int(Hideout.data().safe) == 4100)
	check("what they told", "cash" in Guests.list()[2].told and Hideout.data().tips.size() == 1)
	await secs(20.0)
	roll_call("half a minute later", 13)
	for i in 4:
		H.guests.next_night()
	check("four nights later they are hungry: %.2f, trouble %.2f" % [float(Guests.list()[0].fed), float(Hideout.data().trouble)], float(Guests.list()[0].fed) < 0.2)


## Let go: here, far away, treated well, treated badly.
func h_free() -> void:
	await roam_with({"own": true})
	var told := {}
	for how: String in ["near, badly", "near, well", "far, badly", "far, well"]:
		var talk := 0
		for i in 60:
			Hideout.data().trouble = 0.0
			Hideout.data().seen_in = {}
			var g := {"id": 900 + i, "name": "Test Person", "kind": "clerk", "mood": 0.9 if "well" in how else 0.1, "fed": 1.0 if "well" in how else 0.0, "wear": "work", "nights": 1, "inside": true, "regular": -1}
			Guests.let_go(g, Vector3(2000, 0, 0) if "far" in how else Vector3(20, 0, -30))
			talk += 1 if Hideout.data().trouble > 0.0 else 0
		told[how] = talk / 60.0
	print("     who talks: %s" % told)
	check("far and well is quietest", told["far, well"] < told["near, badly"] and told["far, well"] < 0.35 and told["near, badly"] > 0.6)
	Hideout.data().seen_in = {}
	var n := await bundle(p.global_position + p.forward() * 1.2)
	await secs(0.8)
	p.haul.pick(n)
	await secs(1.0)
	p.haul.drop()
	await secs(0.8)
	p.place(n.lying_at() + Vector3(0, 0, 1.0), 0.0)
	face(n.lying_at(), -0.7)
	await secs(0.3)
	print("     beside them: '%s'" % p.prompt)
	Grab.let_go(n)
	await secs(3.0)
	check("on their feet and gone", is_instance_valid(n) and n.state != Npc.S.DOWN and not n.tied)


# ---------------------------------------------------------------- the chair

## Every kind of person, every way of asking, sixty times each: only the arithmetic, not the waiting.
func h_talk() -> void:
	await roam_with({"own": true})
	p.place(up(12.0, 18.9), PI)
	await secs(0.6)
	var n := somebody(up(6.0, 19.0))
	var sum := {}
	for kind: String in Folks.KINDS:
		var line := []
		for way: String in ["talk", "bluff", "threaten", "wait", "smash", "food", "random", "clever"]:
			var cash := 0.0
			var secret := 0
			var lies := 0
			var faint := 0
			var turns := 0
			for go in 60:
				n.remove_meta("file")
				var g := Folks.file(n, kind)
				var c := CrimeShakedown.new()
				c.kind = "shakedown"
				c.m = main.session.mission
				c.g = g
				c.who = n
				c.pressure = 0.12
				c.stage = "play"
				Hideout.data().tips = []
				while c.stage == "play" and c.turn < 12:
					var q := way
					if way == "random":
						q = ["talk", "bluff", "threaten", "wait", "smash", "food"].pick_random()
					if way == "clever":
						var past := c.over_nerve()
						var k: Dictionary = Folks.KINDS[kind]
						q = "food" if c.turn == 0 and k.hard != "food" else str(k.soft) if c.turn == 1 or c.trust < 0.45 else ("threaten" if k.hard != "threaten" else "bluff") if past < -0.22 else str(k.soft) if k.soft != "food" and k.soft != "smash" else "talk" if past > 0.0 else "wait"
					c._apply(q if c.can(q) else "wait")
					c._react()
				cash += c.cash
				turns += c.turn
				if "secret" in g.told:
					secret += 1
					for t: Dictionary in Hideout.data().tips:
						lies += 1 if t.lie else 0
				faint += 1 if c.over_nerve() + 0.24 > 0.42 else 0
				c.free()
			line.append("%s $%d %d%% lies %d%% in %.0f" % [way, cash / 60.0, secret * 100 / 60, lies * 100 / maxi(1, secret), turns / 60.0])
			sum[way] = sum.get(way, 0.0) + cash / 60.0 / Folks.KINDS.size()
		print("     %s: %s" % [kind, " | ".join(line)])
	print("     cash on average: %s" % sum)
	check("patience pays about as much as shouting", sum.clever > sum.talk and sum.clever > sum.random * 0.85)


## One whole conversation at real speed.
func h_chair() -> void:
	await roam_with({"own": true, "fix": {"shake": 2, "lights": 2}})
	p.place(up(12.0, 18.9), PI)
	await secs(0.6)
	var n := await bundle(up(6.0, 19.0), str(Settings.user_args.get("kind", "clerk")))
	H.guests.put(n, Guests.CHAIR)
	var g: Dictionary = n.get_meta("file")
	H.guests.shake(g)
	await secs(2.0)
	var c: CrimeShakedown = main.session.mission.crimes.active
	check("sat down", c != null and p.locked_input)
	await snap("chair")
	var t := 0.0
	while main.session.mission.crimes.active == c and is_instance_valid(c) and t < 60.0:
		if not c.choices().is_empty():
			await tap("view%d" % ([1, 6, 4, 2][c.turn % 4]))
		await secs(0.2)
		t += 0.2
	check("over after %.0f s, told %s" % [t, g.told], t < 60.0 and not p.locked_input)
	await snap("after")
	check("tired for tonight, or done", int(g.tired) == 1 or "secret" in g.told)


func passer(at: Vector3, yaw := 0.0) -> Npc:
	var n := somebody(at, yaw)
	n.keep = false
	return n


# ---------------------------------------------------------------- deals, tips and the police

func h_deals() -> void:
	await roam_with({"own": true})
	var tips: Tips = H.leads
	for trap: bool in [false, true]:
		for cops: bool in ([false] if not trap else [false, true]):
			var n := await bundle(up(6.0, 19.0), "banker")
			H.guests.put(n, 0)
			var g: Dictionary = n.get_meta("file")
			Tips.arrange(g)
			main.menus.clear()
			Game.set_mode(Game.Mode.PLAY)
			check("a meeting is set, $%d" % int(Tips.met.pay), Tips.met.has("at") and int(Tips.met.pay) > 100)
			Tips.met.ambush = trap
			Tips.met.cops = cops
			var had := Save.cash
			H.guests.fetch(g)
			p.haul.drop()
			await secs(0.5)
			var at: Vector3 = Tips.met.at + Tips.met.out * 2.2
			await _afoot(at)
			calm(30.0)
			n.queue_free() if false else null
			await secs(1.0)
			check("he waits there", Tips.met.has("man"))
			var o := n
			o.global_position = at + Vector3(0.5, 0.1, 0.5)
			p.haul.pick(o)
			await secs(1.1)
			face(Tips.met.man.global_position)
			await secs(0.3)
			print("     '%s'" % p.prompt)
			await tap("shove")
			await secs(2.0)
			if trap:
				check("a trap%s: wanted %d, %d men" % [" with police" if cops else "", Game.wanted, tips.crew.size()], Game.wanted >= 2 if cops else tips.crew.size() >= 3)
				check("no money", Save.cash <= had)
			else:
				check("paid $%d and they walk" % (Save.cash - had), Save.cash > had and not o.tied and Guests.by_id(int(g.id)).is_empty())
			p.haul.drop()
			Game.set_wanted(0)
			for q: Variant in tips.crew:
				if is_instance_valid(q):
					main.session.crowd.npcs.erase(q)
					q.queue_free()
			tips.crew.clear()
			p.hp = 100.0
			await secs(0.5)
	for sort: String in ["stash", "car"]:
		for lie: bool in [false, true]:
			var g := {"id": 5, "name": "Test Person", "kind": "clerk", "secret": sort, "regular": -1}
			var t := Tips.make(g, lie)
			for go in 30:
				if t.sort == sort:
					break
				t = Tips.make(g, lie)
			Tips.pin(t)
			Tips.choose(t)
			main.menus.clear()
			Game.set_mode(Game.Mode.PLAY)
			var had := Save.cash
			var at: Vector3 = t.at
			await _afoot(at + (t.out as Vector3) * (70.0 if sort == "car" else 1.0))
			await secs(1.0)
			calm(30.0)
			await _afoot(at + (t.out as Vector3) * 1.2)
			await secs(0.6)
			if sort == "stash":
				face(at, -0.5)
				await secs(0.2)
				print("     '%s'" % p.prompt)
				await press("shove", 2.8)
				check("stash%s: $%d" % [", a lie" if lie else "", Save.cash - had], (Save.cash == had) == lie)
			elif lie:
				check("no car there", tips.car == null and Tips.by_id(int(t.id)).is_empty())
			else:
				check("the car is there", is_instance_valid(tips.car))
				if tips.car:
					var v := tips.car
					await _get_in(v)
					await secs(0.4)
					check("and it drives", p.car == v and Tips.by_id(int(t.id)).is_empty())
					await _afoot(at + Vector3(0, 0, 0))
			for q: Variant in tips.crew:
				if is_instance_valid(q):
					main.session.crowd.npcs.erase(q)
					q.queue_free()
			tips.crew.clear()
			p.hp = 100.0


func h_raid() -> void:
	for how: String in [str(Settings.user_args.get("how", "stay"))]:
		await roam_with({"own": true, "trouble": 0.96, "fix": {"locks": 3} if how == "locks" else {}, "safe": 3000, "goods": []})
		p.place(up(12.0, 18.9), PI)
		await secs(0.5)
		for i in 5:
			var n := await bundle(up(12.0, 18.9))
			H.guests.put(n, i)
		p.place(up(5.0, 7.0), 0.0) if how == "stay" else p.place(low(20.0, -12.0), 0.0)
		Newspaper.fresh()
		H.guests.start_raid()
		var t := 0.0
		while not Guests.list().is_empty() and t < 70.0:
			await secs(0.5)
			t += 0.5
			p.hp = 100.0
			p.arrest = 0.0
			if int(t * 2.0) == 24:
				await snap("raid_%s" % how)
		check("%s: they got in after %.0f s and freed everybody" % [how, t], Guests.list().is_empty())
		check("the warehouse stays, $%d in the safe, trouble %.2f" % [int(Hideout.data().safe), float(Hideout.data().trouble)], bool(Hideout.data().own) and int(Hideout.data().safe) == 3000 and float(Hideout.data().trouble) < 0.3)
		Game.set_wanted(0)
	# somebody moved out in time
	await roam_with({"own": true, "trouble": 0.96})
	var n := await bundle(up(6.0, 19.0))
	H.guests.put(n, 0)
	p.place(up(6.0, 19.0), 0.0)
	H.guests.fetch(n.get_meta("file"))
	p.haul.drop()
	check("nobody left to free", Guests.list().is_empty())


func h_visit() -> void:
	await roam_with({"own": true})
	var n := await bundle(up(6.0, 19.0))
	H.guests.put(n, 0)
	(n.get_meta("file") as Dictionary).nights = 2
	p.place(up(6.0, 7.0), 0.0)
	H.guests.visit_cd = 0.0
	var t := 0.0
	while H.guests.visitor == null and t < 40.0:
		await secs(0.5)
		t += 0.5
	check("a friend knocks after %.0f s" % t, H.guests.visitor != null)
	await secs(3.0)


# ---------------------------------------------------------------- weapons

func h_arms() -> void:
	var all: Array = Arms.LIST.keys()
	var shots := {}
	for q: String in all:
		if Arms.gun(q):
			shots[q] = 99
	await roam_with({"own": true, "arms": all, "carry": all.slice(0, 4), "shots": shots})
	main.session.mission.set_physics_process(false)
	var spot := Vector3(-24.0, 0.15, 33.0)
	for id: String in all:
		if id not in str(Settings.user_args.get("ids", ",".join(all))).split(","):
			continue
		for foes: int in [1, 3]:
			var wins := 0
			var took := 0.0
			var left := 0.0
			for go in 3:
				Game.set_wanted(0)
				calm(60.0)
				p.hp = 100.0
				p.stamina = 1.0
				p.place(spot, 0.0)
				p.draw(id)
				if Arms.gun(id):
					Arms.own().shots[id] = 21
					p.arms.reload()
					await secs(3.0)
				var them: Array[Npc] = []
				for i in foes:
					var n := somebody(spot + Vector3((i - (foes - 1) * 0.5) * 2.0, 0, -4.5), PI, ["jacket", {}])
					n.role = "thug"
					n._start_fight()
					them.append(n)
				var t := 0.0
				var next := 0.0
				while t < 30.0 and p.hp > 0.0 and p.state == Player.State.FOOT:
					var best: Npc = null
					for n in them:
						if is_instance_valid(n) and n.state != Npc.S.DOWN and (best == null or n.dist_to_player() < best.dist_to_player()):
							best = n
					if best == null:
						break
					face(best.global_position, -0.02 if Arms.gun(id) else -0.1)
					next -= 1.0 / 60.0
					if next <= 0.0 and (Arms.gun(id) or best.dist_to_player() < 1.9):
						Input.action_press("punch")
						await get_tree().physics_frame
						await get_tree().physics_frame
						Input.action_release("punch")
						next = 0.42
					await get_tree().physics_frame
					t += 1.0 / 60.0
				var up_: int = them.filter(func(n: Variant) -> bool: return is_instance_valid(n) and n.state != Npc.S.DOWN).size()
				if up_ == 0:
					wins += 1
				took += t
				left += p.hp
				for n: Variant in them:
					if is_instance_valid(n):
						main.session.crowd.npcs.erase(n)
						n.queue_free()
				if p.state != Player.State.FOOT or p.hp <= 0.0:
					break
			check("%s against %d: %d of 3 won, %.1f s each, %.0f health left" % [id, foes, wins, took / 3.0, left / 3.0], wins > 0 or foes == 3)
			if p.state != Player.State.FOOT:
				p.hp = 100.0
				await roam_with({"own": true, "arms": all, "carry": all.slice(0, 4), "shots": shots})
				main.session.mission.set_physics_process(false)
	# never more than 21
	for q: String in all:
		if Arms.gun(q):
			Arms.own().shots = {q: 0}
			Arms.own().stock[q] = 80
			Arms.take_shots(q, 80)
	check("no more than fits: %d" % Arms.shots(), Arms.shots() <= Arms.MOST)


## On a car, on a window, and what the police make of a shot.
func h_shots() -> void:
	await roam_with({"own": true, "arms": ["crowbar", "revolver", "pump", "beanbag", "bat"], "carry": ["revolver", "pump", "bat"], "shots": {"revolver": 21}})
	var tr: Traffic = main.session.traffic
	var spot := Vector3(-24.0, 0.05, 36.5)
	for id: String in ["revolver", "pump", "bat"]:
		if Arms.gun(id):
			Arms.own().shots = {id: 21}
		var v := tr.spawn("sedan", Transform3D(Basis(Vector3.UP, PI * 0.5), spot), Color(0.3, 0.3, 0.32), {})
		await secs(0.5)
		p.place(spot + Vector3(0, 0.1, -2.6 if id != "bat" else -1.7), PI)
		p.draw(id)
		await secs(0.4)
		if Arms.gun(id):
			p.arms.reload()
			await secs(4.0)
		face(v.global_position + Vector3.UP * 0.0, -0.12)
		var hp := v.hp
		for i in 4:
			await tap("punch")
			await secs(1.0)
		check("%s on a car: %.0f to %.0f" % [id, hp, v.hp], v.hp < hp)
		check("wanted %d after %s" % [Game.wanted, id], Game.wanted >= (2 if Arms.gun(id) else 0))
		Game.set_wanted(0)
		tr.remove(v)
		await secs(0.3)
	for id: String in ["revolver", "pump"]:
		p.draw(id)
		await secs(0.4)
		if Arms.gun(id): # hurt, out of breath and at a run: still right where the middle of the screen is
			Arms.own().shots = {id: 60}
			p.hp = 30.0
			p.stamina = 0.1
			var off := 0.0
			for i in 6:
				await secs(0.35)
				p.arms.cool = 0.0
				p.arms.loading = 0.0
				Arms._gear(id)["in"] = 3
				Input.action_press("left" if i % 2 else "right")
				await secs(0.35)
				p.arms.pull()
				off = maxf(off, p.arms.went.angle_to(-p.cam.eye.basis.z))
				Input.action_release("left" if i % 2 else "right")
			check("%s on the move: %.4f off the middle" % [id, off], off < 0.002)



# ---------------------------------------------------------------- the five places

func h_rooms() -> void:
	await roam_with({"own": true, "arms": ["crowbar"]}, 5000)
	var rooms: Rooms = main.session.world.city.rooms if "world" in main.session else Game.world.city.rooms
	for id: String in str(Settings.user_args.get("ids", ",".join(Rooms.LIST.keys()))).split(","):
		var r: Dictionary = Rooms.LIST[id]
		var door := Vector3(float(r.door) + 0.57, 0.15, 31.4)
		await _afoot(door + Vector3(0, 0, 3.0))
		await secs(1.5)
		check("%s is furnished, %d people" % [id, rooms.people.size()], rooms.here == id and rooms.people.size() >= 1)
		var ok := await walk_to(Vector3(door.x, 0, 27.6), 8.0, 0.8)
		check("in through the door: %s %s" % [Rooms.inside(p.global_position), p.global_position.round()], ok and Rooms.inside(p.global_position) == id)
		await snap("room_%s" % id)
		var c := rooms.counter()
		p.place(rooms.at(c.x, c.y), 0.0)
		var pages := []
		Game.page_opened.connect(func(d: Dictionary) -> void: pages.append(d), CONNECT_ONE_SHOT)
		var said := ""
		for yaw in 8:
			p.cam.yaw = yaw * TAU / 8.0
			await secs(0.25)
			if p.prompt != "":
				said = p.prompt
				break
		await tap("interact")
		await secs(0.4)
		check("%s: '%s' opens '%s', %d lines" % [id, said, pages[0].title if pages else "-", pages[0].rows.size() if pages else 0], pages.size() == 1)
		main.menus.clear()
		Game.set_mode(Game.Mode.PLAY)
		await secs(0.3)
		if pages:
			for row: Array in pages[0].rows:
				if row[1] is Callable:
					row[1].call()
					break
			main.menus.clear()
			Game.set_mode(Game.Mode.PLAY)
		var seated := rooms.people.filter(func(n: Variant) -> bool: return is_instance_valid(n) and n.guest).size()
		print("     %d sit" % seated)
		p.place(rooms.at(float(r.door) + 0.57 - float(r.x0), 2.2), PI)
		ok = await walk_to(Vector3(door.x, 0, 33.0), 8.0, 0.8)
		check("and out again %s" % p.global_position.round(), ok)
	# a shot in the bar
	Game.set_wanted(0)
	var b: Dictionary = Rooms.LIST.bar
	await _afoot(Vector3(float(b.door) + 0.57, 0.15, 33.0))
	await secs(1.0)
	await walk_to(Vector3(float(b.door) + 0.57, 0, 27.6), 8.0, 0.8)
	Arms.heard(p.global_position)
	await secs(3.0)
	check("a shot empties the bar", rooms.upset and Game.wanted >= 1)


# ---------------------------------------------------------------- the regulars

func h_people() -> void:
	await roam_with({"own": true})
	# the timetable alone
	var worst := 0.0
	for i in Regulars.ALL.size():
		var c := Regulars.card(i)
		var old: Vector3 = Regulars.where(c, 20.0).at
		var h := 20.0
		var home := false
		while h < 29.0:
			h += 0.01
			var w := Regulars.where(c, h)
			var step: float = (w.at as Vector3).distance_to(old)
			worst = maxf(worst, step / (Regulars.DRIVE if c.drive else Regulars.WALK) / (0.01 * Regulars.HOUR))
			old = w.at
			home = w.place == "home"
		if not home:
			print("     %s isn't home by five: %s" % [c.name, Regulars.where(c, 29.0)])
	check("nobody jumps: %.2f of their pace at most" % worst, worst < 2.5)
	var places := {}
	for h: float in [21.0, 22.0, 23.0, 24.0, 25.0, 26.0, 27.0]:
		Hideout.data().hour = h
		for q: String in Rooms.LIST:
			places["%s %.0f" % [q, h]] = Regulars.at_place(q).size()
	print("     who sits where: %s" % places)
	# one walks
	var me := Regulars.me
	var i := 0
	Hideout.data().hour = 20.62
	var w := Regulars.where(Regulars.card(i), 20.62)
	print("     Leonard at %s, on the way to %s, %d corners" % [w.at, w.to, w.left.size()])
	p.place((w.at as Vector3) + Vector3(-52.0, 0.1, 2.0), 0.0)
	await secs(1.5)
	check("he is in the street", me.live.has(i))
	if me.live.has(i):
		var n: Npc = me.live[i]
		var from := n.global_position
		for s in 40:
			p.place(n.global_position + (from - n.global_position).normalized() * 14.0 + Vector3(0.01, 0.05, 0), 0.0)
			face(n.global_position)
			await secs(1.0)
			if not is_instance_valid(n) or n.global_position.distance_to(from) > 60.0:
				break
			if s == 6:
				await snap("follow")
		check("he walked %.0f m" % (n.global_position.distance_to(from) if is_instance_valid(n) else -1.0), is_instance_valid(n) and n.global_position.distance_to(from) > 25.0)
		check("and it is on the wall: %s" % [Regulars.cards()], Regulars.cards().size() == 1)
		if is_instance_valid(n):
			p.place(n.global_position + Vector3(0, 0.05, 1.0), 0.0)
			n.keep = false
			p.grab.tie(n)
			var g: Dictionary = n.get_meta("file")
			check("the same man on the chair: %s, %s, $%d" % [g.name, g.kind, g.money], g.name == "Leonard Fitch" and int(g.regular) == 0)
			H.guests.put(n, 0)
			check("gone from the city", Regulars.missing(0))
			Hideout.data().hour = 21.5
			check("his stool is empty", Regulars.at_place("diner").filter(func(c: Dictionary) -> bool: return c.id == 0).is_empty())
			H.guests.list().erase(g)
			Regulars.back(g, false)
			check("back, with a grudge", not Regulars.missing(0) and float(Hideout.data().grudge["0"]) < 0.0)
	# one drives
	for j in Regulars.ALL.size():
		var c := Regulars.card(j)
		if not c.drive:
			continue
		var at := Vector3.ZERO
		for q in range(1, c.night.size()): # one of the ways he has tonight; another car may stand where he would set off
			Hideout.data().hour = float(c.night[q][0]) + 0.012
			at = Regulars.where(c, Hideout.data().hour).at
			p.place(at + Vector3(-45 if at.x > 0.0 else 45, 0.1, 5.0), 0.0)
			for wait_ in 8:
				await secs(0.5)
				if me.cars.has(j):
					break
			if me.cars.has(j):
				break
		var v: Variant = me.cars.get(j)
		if v == null:
			var w2 := Regulars.where(c, Regulars.hour())
			print("     %s: %s player %s live %s visible %s near %s" % [c.name, w2, p.global_position, me.live.has(j), main.session.crowd._visible(w2.at), main.session.traffic.cars.filter(func(q: Variant) -> bool: return is_instance_valid(q) and q.global_position.distance_to(w2.at) < 9.0).size()])
		var from: Vector3 = v.global_position if is_instance_valid(v) else at
		await secs(9.0)
		check("%s drives a car: %.0f m in nine seconds" % [c.name, v.global_position.distance_to(from) if is_instance_valid(v) else -1.0], is_instance_valid(v) and v.global_position.distance_to(from) > 15.0)


# ---------------------------------------------------------------- the paper, the improvements, sleep

func h_paper() -> void:
	await roam_with({"own": true})
	var heads := []
	for i in 40:
		Newspaper.fresh()
		Game.stats.towed = i % 6
		if i % 3 == 0:
			Newspaper.note("crime", {"kind": ["rip", "hijack", "chop"][i % 9 / 3], "pay": 300})
		if i % 5 == 0:
			Newspaper.note("payoff", {"name": "Lou", "sum": 300})
		var f := Newspaper.write_roam() if i % 2 == 0 else Newspaper.write_night(i % 40 + 1)
		heads.append(f.get("head", "?"))
	var near := 0
	for i in heads.size():
		if heads[i] in heads.slice(maxi(0, i - 8), i):
			near += 1
	check("%d different headlines in 40 papers, %d came back within eight" % [heads.reduce(func(a: Dictionary, h: String) -> Dictionary: a[h] = 1; return a, {}).size(), near], near == 0)
	print("     ", heads.slice(0, 12))
	check("no holes left in the text", not heads.any(func(h: String) -> bool: return "%(" in h))
	var had: int = Hideout.data().night_no
	p.place(up(25.3, 4.6), 0.0)
	H.sleep()
	await secs(3.0)
	print("     mode %d" % Game.mode)
	var e := InputEventKey.new()
	e.keycode = KEY_SPACE
	e.physical_keycode = KEY_SPACE
	e.pressed = true
	Input.parse_input_event(e)
	await get_tree().create_timer(2.0).timeout
	e = e.duplicate()
	e.pressed = false
	Input.parse_input_event(e)
	await secs(3.0)
	check("a night later, mode %d, by the bed %s" % [Game.mode, main.session.player.global_position.round()], int(Hideout.data().night_no) == had + 1 and Game.mode == Game.Mode.PLAY)


func h_fix() -> void:
	await roam_with({}, 40000)
	p.place(low(4.4, 2.65), -PI * 0.5)
	await secs(0.5)
	check("for sale: '%s'" % p.prompt, p.prompt.begins_with("Buy the rest"))
	await tap("interact")
	await secs(0.3)
	check("bought", Hideout.owned() and Save.cash == 35000)
	var total := 0
	for q: String in Hideout.FIX:
		var costs := []
		for i in int(Hideout.FIX[q].most):
			var c := Hideout.fix_cost(q)
			costs.append(c)
			total += c
			Save.cash = 40000
			var before := _count_house()
			var ok := H.improve(q)
			await secs(0.1)
			check("%s %d for $%d, %d pieces before and %d after" % [q, i + 1, c, before, _count_house()], ok)
		check("%s is as good as it gets" % q, not H.improve(q))
	print("     everything together: $%d" % total)
	# up the stairs and down again on foot, with somebody on the shoulder
	var n := await bundle(low(-4.0, 3.0))
	p.haul.pick(n)
	await secs(1.0)
	p.place(low(1.1, 4.0), PI)
	await secs(0.6)
	var ok := await walk_to(Warehouse.at(1.1, 13.0), 14.0, 0.8)
	check("up the stairs with somebody on the shoulder: %s" % p.global_position, p.global_position.y > 4.3)
	if not ok:
		print("     stopped at uv %s" % Warehouse.uv(p.global_position))
	await snap("stairs")


func _count_house() -> int:
	var c := 0
	for q: String in H.stuff.sets:
		c += H.stuff.sets[q].get_child_count()
	return c


# ---------------------------------------------------------------- pictures

const LOOKS := [ # name, where the camera stands (u, v, y above the street) and what it looks at
	["yard", [20.0, -19.0, 1.7], [20.0, 0.0, 5.0]], ["yard2", [34.0, -20.0, 1.7], [14.0, 0.0, 5.0]], ["alley", [40.6, -12.0, 1.7], [37.5, 8.0, 5.0]], ["opposite", [22.0, -30.0, 1.7], [30.0, -46.0, 4.0]],
	["hall", [22.0, 12.0, 1.9], [4.0, 3.0, 1.6]], ["void", [15.0, 9.0, 1.7], [9.5, 7.0, 4.6]], ["pass", [6.5, 3.2, 1.7], [-6.0, 4.6, 1.3]], ["ground", [1.0, 1.0, 1.9], [-9.0, 14.0, 1.0]], ["ground2", [-12.0, 21.0, 2.2], [-1.0, 8.0, 1.2]], ["goods", [-3.6, 11.0, 1.8], [1.6, 17.0, 1.2]], ["spare", [-4.6, 17.0, 1.7], [-0.4, 21.6, 0.8]], ["liftlow", [-4.4, 14.0, 1.7], [-10.0, 18.6, 1.4]], ["chairs", [-5.6, 15.6, 1.8], [-0.8, 20.8, 0.7]], ["stairs", [-1.6, 1.4, 1.7], [1.1, 7.0, 2.0]], ["stairs2", [1.1, 6.2, 1.9], [1.1, 12.0, 5.4]],
	["wagon", [-3.6, 14.0, 1.7], [-0.8, 11.0, 0.6]], ["count", [15.6, 3.6, 6.2], [12.6, 0.6, 5.2]], ["door", [20.6, -9.0, 1.7], [21.4, 0.0, 2.0]],
	["lever", [17.0, 3.4, 1.7], [18.7, 0.3, 1.3]],
	["office", [7.5, 9.5, 6.2], [3.2, 5.6, 5.4]], ["office2", [2.6, 5.4, 6.2], [7.0, 9.0, 5.4]], ["down", [7.4, 7.6, 6.2], [11.5, 7.8, 1.0]], ["corridor", [22.0, 18.9, 6.2], [1.0, 18.9, 5.8]], ["liftup", [3.0, 18.9, 6.2], [-9.0, 19.0, 5.4]], ["bridge", [-11.8, 17.4, 6.2], [0.0, 19.2, 5.6]], ["lobby", [1.0, 17.0, 6.2], [3.4, 11.4, 5.4]], ["cell", [13.4, 17.0, 6.2], [11.4, 13.6, 5.3]], ["shake", [0.9, 21.0, 6.3], [4.6, 24.2, 5.4]], ["armory", [15.2, 9.4, 6.2], [18.8, 5.4, 5.6]], ["rack", [17.4, 7.5, 6.0], [20.1, 7.5, 5.8]],
	["front", [20.0, 3.6, 6.2], [2.0, 2.0, 5.6]], ["front2", [2.2, 3.4, 6.2], [20.0, 1.6, 5.4]], ["hall_up", [2.6, 10.6, 6.2], [20.0, 12.0, 5.4]], ["hall_up2", [21.4, 12.8, 6.2], [10.0, 10.6, 5.4]], ["pool", [15.0, 10.6, 6.2], [18.4, 12.6, 5.3]], ["gym", [21.6, 11.4, 6.2], [26.4, 8.4, 5.4]], ["round", [21.4, 10.6, 6.2], [27.0, 13.6, 5.4]], ["roofstair", [21.0, 7.4, 5.9], [26.0, 7.1, 7.0]], ["roofstair2", [22.4, 9.8, 6.2], [26.4, 7.6, 6.0]], ["landing", [24.0, 7.1, 8.9], [27.4, 7.3, 8.5]], ["roofdoor", [25.0, 11.6, 9.8], [27.0, 7.8, 9.0]], ["corner", [16.8, 3.2, 6.2], [20.2, 1.0, 5.4]], ["stairtop", [1.2, 10.4, 6.2], [4.6, 13.2, 5.4]],
	["bedroom", [21.0, 5.8, 6.2], [26.6, 1.4, 5.3]], ["kitchen", [17.6, 4.4, 6.2], [14.6, 1.2, 5.4]], ["lounge", [12.8, 4.6, 6.2], [9.0, 1.0, 5.3]], ["wall", [4.4, 4.2, 6.2], [0.6, 1.6, 5.8]], ["roof", [24.0, 3.0, 9.9], [6.0, 16.0, 8.4]], ["roof2", [12.0, 16.0, 9.9], [24.0, 2.0, 8.6]],
]


func h_views() -> void:
	var full := Settings.user_args.has("full")
	var h := {"own": not Settings.user_args.has("sale")}
	if full:
		h.merge({"fix": all_fixed(), "arms": Arms.LIST.keys(), "safe": 9000, "clothes": Closet.OUTFITS.keys()})
	await roam_with(h, 14000)
	main.hud.hide()
	main.session.mission.set_physics_process(false)
	p.place(up(12.0, 18.9), 0.0)
	await secs(0.6)
	main.hud.process_mode = Node.PROCESS_MODE_DISABLED
	main.hud.visible = false
	if full:
		for i in 13:
			H.guests.put(await bundle(up(12.0, 18.9)), i)
		H.guests.put(await bundle(up(12.0, 18.9)), Guests.CHAIR)
		for i in 3:
			var v: Vehicle = main.session.traffic.spawn(["muscle", "van", "luxury"][i], Transform3D(Basis(Vector3.UP, PI * 0.5), Warehouse.bay(i) + Vector3.UP * 0.1), [Color(0.3, 0.02, 0.02), Color(0.3, 0.3, 0.26), Color(0.02, 0.02, 0.03)][i], {})
			v.keep = true
	p.body.visible = false
	var cam := Camera3D.new()
	main.add_child(cam)
	cam.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	cam.make_current()
	cam.fov = 74.0
	for q: Array in LOOKS:
		if Settings.user_args.has("only") and q[0] not in str(Settings.user_args.only).split(","):
			continue
		var from := Warehouse.at(q[1][0], q[1][1], q[1][2])
		cam.look_at_from_position(from, Warehouse.at(q[2][0], q[2][1], q[2][2]))
		p.global_position = Vector3(from.x, maxf(0.05, from.y - 1.7), from.z)
		p.velocity = Vector3.ZERO
		await secs(0.7)
		await snap("w_%s%s" % [q[0], "_full" if full else "_sale" if Settings.user_args.has("sale") else ""])


func h_shops() -> void:
	await roam_with({"own": true})
	main.hud.hide()
	main.session.mission.set_physics_process(false)
	var rooms: Rooms = Game.world.city.rooms
	var cam := Camera3D.new()
	main.add_child(cam)
	cam.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	cam.fov = 72.0
	p.body.visible = false
	for id: String in Rooms.LIST:
		var r: Dictionary = Rooms.LIST[id]
		Hideout.data().hour = 22.7
		p.place(Vector3(float(r.door) + 0.57, 0.15, 35.0), 0.0)
		cam.make_current()
		cam.look_at_from_position(Vector3(float(r.door) + 0.6, 1.8, 35.6), Vector3((r.x0 + r.x1) * 0.5, 1.6, 28.0))
		await secs(1.2)
		await snap("s_%s_out" % id)
		p.place(rooms.at(float(r.door) + 0.57 - float(r.x0), 1.2), 0.0)
		await secs(0.4)
		var w := rooms.wide()
		var d := rooms.deep()
		cam.look_at_from_position(rooms.at(w * (0.9 if float(r.door) - r.x0 > w * 0.5 else 0.1), 0.8, 1.9), rooms.at(w * (0.25 if float(r.door) - r.x0 > w * 0.5 else 0.75), d, 0.9))
		await secs(0.5)
		await snap("s_%s_in" % id)
		cam.look_at_from_position(rooms.at(w * 0.5, d * 0.55, 1.75), rooms.at(w * 0.5, 0.0, 1.1))
		await secs(0.3)
		await snap("s_%s_back" % id)


func h_weapons() -> void:
	var all: Array = Arms.LIST.keys()
	var shots := {}
	for q: String in all:
		if Arms.gun(q):
			shots[q] = 6
	await roam_with({"own": true, "arms": all, "carry": all, "shots": shots})
	main.session.mission.set_physics_process(false)
	main.weather.enabled_lightning = false
	p.place(Vector3(-20.0, 0.15, 32.0), PI * 0.5)
	await secs(5.0)
	for id: String in str(Settings.user_args.get("ids", ",".join(all))).split(","):
		p.draw(id)
		if Arms.gun(id):
			p.arms.reload()
			await secs(3.0)
		p.cam.set_foot_shot(1)
		p.cam.yaw = PI * 0.5
		p.cam.pitch = -0.08
		if Arms.gun(id):
			Input.action_press("block")
		await secs(0.8)
		await snap("a_%s_1" % id)
		Input.action_press("punch")
		await get_tree().physics_frame
		await get_tree().physics_frame
		await get_tree().physics_frame
		await snap("a_%s_2" % id)
		Input.action_release("punch")
		p.cam.set_foot_shot(2)
		await secs(1.0)
		await snap("a_%s_3" % id)
		Input.action_release("block")
		await secs(0.4)


## How fast it draws: the full warehouse from several spots, the street outside, and each of the five places.
func h_fps() -> void:
	await roam_with({"own": true, "fix": all_fixed(), "arms": Arms.LIST.keys()}, 14000)
	p.place(up(12.0, 18.9), 0.0)
	await secs(0.5)
	for i in 13:
		H.guests.put(await bundle(up(12.0, 18.9)), i)
	for q: Array in [["passage", up(2.0, 18.9), up(20.0, 18.9)], ["front rooms", up(18.0, 3.0), up(2.0, 3.0)], ["floor", low(-1.0, 1.6), low(-9.0, 18.0)], ["hall", low(24.0, 18.0), low(9.0, 5.0)], ["yard", low(18.0, -20.0), low(20.0, 0.0)]]:
		p.place(q[1], 0.0)
		face(q[2], -0.05)
		await secs(2.5)
		measure(true)
		await secs(3.5)
		measure(false, "%s, %d people" % [q[0], Guests.list().size()])
	for id: String in ["diner", "bar", "guns"]:
		var r: Dictionary = Rooms.LIST[id]
		p.place(Vector3(float(r.door) + 0.57, 0.2, 28.2), 0.0)
		face(Vector3((r.x0 + r.x1) * 0.5, 0, r.back))
		await secs(2.5)
		measure(true)
		await secs(3.0)
		measure(false, id)


## Every weapon against a guard who has a gun, and what the police do at three badges.
func h_guard() -> void:
	var all: Array = Arms.LIST.keys()
	await roam_with({"own": true, "arms": all, "carry": all.slice(0, 4), "shots": {}})
	main.session.mission.set_physics_process(false)
	main.session.police.set_physics_process(false)
	var spot := Vector3(-24.0, 0.15, 33.6)
	# two misses first, and time to get behind something
	Game.set_wanted(0)
	calm(60.0)
	p.hp = 100.0
	p.place(spot, 0.0)
	var g := _guard(spot + Vector3(11.0, 0, 0))
	var t := 0.0
	var first := -1.0
	var hurt_at := -1
	while t < 14.0 and is_instance_valid(g):
		await get_tree().physics_frame
		t += 1.0 / 60.0
		if first < 0.0 and g.gun_n > 0:
			first = t
		if hurt_at < 0 and p.hp < 99.0:
			hurt_at = g.gun_n
			break
	check("the guard's first shot after %.1f s, the first to hit is number %d" % [first, hurt_at], first > 1.2 and (hurt_at < 0 or hurt_at > 2))
	_gone(g)
	for id: String in str(Settings.user_args.get("ids", ",".join(all))).split(","):
		var wins := 0
		var took := 0.0
		var left := 0.0
		var dropped := 0
		for go in 3:
			Game.set_wanted(0)
			calm(60.0)
			p.hp = 100.0
			p.stamina = 1.0
			p.place(spot, 0.0)
			p.draw(id)
			if Arms.gun(id):
				Arms.own().shots[id] = 21
				p.arms.reload()
				await secs(3.0)
			var n := _guard(spot + Vector3(6.0, 0, 0))
			t = 0.0
			var next := 0.0
			while t < 25.0 and p.hp > 0.0 and p.state == Player.State.FOOT and is_instance_valid(n) and n.state != Npc.S.DOWN:
				face(n.global_position, -0.02 if Arms.gun(id) else -0.1)
				if not Arms.gun(id):
					_axis("fwd", "back", 1.0 if n.dist_to_player() > 1.6 else 0.0)
				else:
					Input.action_press("block")
				next -= 1.0 / 60.0
				if next <= 0.0 and (Arms.gun(id) or n.dist_to_player() < 1.9):
					Input.action_press("punch")
					await get_tree().physics_frame
					await get_tree().physics_frame
					Input.action_release("punch")
					next = 0.42 if not Arms.gun(id) else 0.9
				if Settings.user_args.has("trace") and go == 0 and int(t * 60.0) % 60 == 0:
					print("       %.0f s gap %.1f hp %.0f his %.0f state %d gun '%s' me %s act '%s' can %s shots %s" % [t, n.dist_to_player(), p.hp, n.hp, n.state, n.gun, p.global_position, p.action, p.can_act(), Arms.own().shots])
				await get_tree().physics_frame
				t += 1.0 / 60.0
			release()
			if not is_instance_valid(n) or n.state == Npc.S.DOWN:
				wins += 1
			if is_instance_valid(n) and n.gun == "":
				dropped += 1
			took += t
			left += p.hp
			_gone(n)
			if p.state != Player.State.FOOT or p.hp <= 0.0:
				break
		check("%s against an armed guard: %d of 3 won, %.1f s each, %.0f health left, gun knocked away %d times" % [id, wins, took / 3.0, left / 3.0, dropped], wins > 0)
		if p.state != Player.State.FOOT:
			await roam_with({"own": true, "arms": all, "carry": all.slice(0, 4), "shots": {}})
			main.session.mission.set_physics_process(false)
	# an officer at two badges, then at three
	calm(60.0)
	p.draw("")
	for badges: int in [2, 3]:
		Game.set_wanted(badges)
		p.hp = 100.0
		p.place(spot, 0.0)
		var c: Npc = main.session.crowd.spawn_at(["cop", {}], "cop", spot + Vector3(12.0, 0, 0))
		c.keep = true
		c.state = Npc.S.PURSUE
		var seen_gun := false
		for i in 90:
			await get_tree().physics_frame
			if is_instance_valid(c) and c.gun != "":
				seen_gun = true
		check("%d badges: the officer %s" % [badges, "has a gun out" if seen_gun else "has no gun out"], seen_gun == (badges == 3))
		_gone(c)


func _guard(at: Vector3) -> Npc:
	var n := somebody(at, 0.0, ["cop", {}])
	n.role = "thug"
	n.hp = 95.0
	n.might = 1.35
	n.courage = 1.0
	n.gun = "revolver"
	n.human.tool(n.gun)
	n._start_fight()
	return n


func _gone(n: Variant) -> void:
	if is_instance_valid(n):
		main.session.crowd.npcs.erase(n)
		n.queue_free()


## Through a police checkpoint with somebody tied: under a tarp, without one, on a seat, in a quiet trunk and in one that thumps.
func h_check() -> void:
	for q: Array in [["pickup", "bed", true, 0], ["pickup", "bed", false, 3], ["sedan", "seat", false, 3], ["sedan", "back", false, 0], ["sedan", "back", false, 3]]:
		await roam_with({"own": true, "tarp": 2})
		main.session.mission.set_physics_process(false)
		calm(80.0)
		var kind: String = q[0]
		if not CarSpecs.ALL.has(kind):
			kind = CarSpecs.ALL.keys().filter(func(k: String) -> bool: return CarSpecs.ALL[k].has("bed") == (q[1] == "bed") and CarSpecs.ALL[k].has({"bed": "bed", "seat": "bench", "back": "hold"}[q[1]]))[0]
		var tr: Traffic = main.session.traffic
		tr.set_process(false)
		for old: Variant in tr.cars.duplicate():
			if is_instance_valid(old) and old.global_position.distance_to(Vector3(-20, 0, 41.8)) < 70.0:
				tr.remove(old)
		var v := tr.spawn(kind, Transform3D(Basis.looking_at(Vector3.RIGHT), Vector3(-40, 0.1, 41.8)), Color(0.10, 0.012, 0.012), {"age": 0.1})
		v.locked = false
		v.stolen = true
		v.wake()
		await secs(0.3)
		var n := await bundle(v.global_position + Vector3(0, 0, 3.0))
		p.haul._lay(n, {"node": v, "where": q[1]}, p.haul._free_place({"node": v, "where": q[1]}))
		await secs(1.0)
		if q[2]:
			Tarp.put(v)
		var c: Checkpoint = main.session.police.place_check(Vector3(-14.0, 0, 40.0), Vector3.RIGHT, {"strict": true} if q[1] == "back" and q[3] > 0 else {})
		p.place(v.door_pos(-1.0), 0.0)
		await secs(0.2)
		p._enter(v)
		var t := 0.0
		var most := 0
		while t < 34.0 and not c.cleared and most == 0:
			var a: float = c.along(v.global_position)
			_axis("gas", "brake", 0.0 if absf(a) < Checkpoint.STOP - 1.5 else 0.45 if v.speed < 5.0 else 0.0)
			if absf(a) < Checkpoint.STOP - 1.0:
				Input.action_press("handbrake")
			_axis("left", "right", 0.0)
			await get_tree().physics_frame
			t += 1.0 / 60.0
			most = maxi(most, Game.wanted)
		release()
		check("%s, tied in the %s%s%s: %s after %.0f s" % [kind, q[1], ", tarp" if q[2] else "", ", he looks in the back" if c.opts.has("strict") else "", "%d badges" % most if most else "waved through" if c.cleared else "nothing, state " + c.state, t], most > 0 if q[3] > 0 else c.cleared and most == 0)


## Which doors and seats a car has: --kinds=
func h_doors() -> void:
	await roam_with({"own": true})
	for kind: String in str(Settings.user_args.get("kinds", "wedge")).split(","):
		var v: Vehicle = main.session.traffic.spawn(kind, Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(-20, 0.05, 36.5)), Color.RED, {})
		await secs(0.2)
		print("     %s parts %s bench %s passenger %s driver %s hw %s free seat %s front %s" % [kind, v.visual.data.parts.map(func(q: Dictionary) -> String: return q.name), v.d.get("bench"), v.d.get("passenger"), v.d.get("driver"), v.d.half_width, p.haul._free_place({"node": v, "where": "seat"}), p.haul._free_place({"node": v, "where": "front"})])
		main.session.traffic.remove(v)


## A copy of a real save (--savefile=yreal): everything in it has to be there after it has been opened and written again.
func h_real() -> void:
	hardy = false
	Save.fetch()
	var sum := func() -> Array:
		var kinds := Save.garage.map(func(e: Dictionary) -> String: return e.kind)
		kinds.sort()
		return [Save.reached, Save.cash, Save.truck.duplicate(), Save.garage.size(), Save.yard.filter(func(e: Dictionary) -> bool: return not e.has("row")).size(), kinds, Save.house.get("own", false), Save.house.get("guests", []).size() + Save.house.get("out", []).size(), Save.house.get("goods", []).size(), Save.house.get("arms", []).size(), Save.house.get("safe", 0), Save.house.get("fix", {}).duplicate()]
	var a: Array = sum.call()
	print("     %s" % [a])
	await _free_roam()
	H = main.session.mission.house
	if a[6]:
		p.place(low(-4.0, 8.0), 0.0)
	await secs(4.0)
	Save.keep()
	Save.read = false
	Save.fetch()
	var b: Array = sum.call()
	check("the same after this version has written it: %s" % [b], str(a) == str(b))
	var here: Array = main.session.traffic.cars.filter(func(v: Variant) -> bool: return is_instance_valid(v) and (Garage.inside(v.global_position) or Warehouse.inside(v.global_position)))
	check("the garage has its cars standing in it: %d of %d" % [here.size(), a[3]], here.size() >= a[3])
	for v: Vehicle in here:
		print("     %s at %s, space %d, %.0f left, upright %.2f" % [v.kind, v.global_position.snapped(Vector3.ONE * 0.1), Garage.bay_of(v.global_position) + 1, v.hp, v.global_basis.y.y])
	var close := 0
	for v: Vehicle in here:
		for w: Vehicle in here:
			if v != w and v.global_position.distance_to(w.global_position) < 1.9:
				close += 1
	check("none of them in another: %d" % close, close == 0)
	if a[6] and int(a[7]) > 0:
		p.place(up(12.0, 18.9), PI)
		await secs(1.5)
		var there: int = H.guests.live.size() + Hideout.data().out.filter(func(g: Dictionary) -> bool: return g.has("lay")).size()
		check("everybody still there: %d of %d" % [there, a[7]], there == int(a[7]))


func _cars_in() -> int:
	return main.session.traffic.cars.filter(func(v: Variant) -> bool: return is_instance_valid(v) and Warehouse.inside(v.global_position)).size()


func h_hand() -> void:
	await roam_with({"own": true, "arms": ["crowbar", "chain", "iron"], "carry": ["chain", "iron"]})
	main.session.mission.set_physics_process(false)
	p.place(Vector3(-20.0, 0.15, 32.0), PI * 0.5)
	for id: String in ["iron", "chain"]:
		p.draw(id)
		p.cam.set_foot_shot(1)
		await secs(1.0)
		var eye := p.cam.eye
		var tool := p.body.find_child("tool", true, false) as Node3D
		print("     %s: tool in view %s, busy %.2f w %.2f combat %.2f" % [id, eye.affine_inverse() * tool.global_position if tool else null, p.arms.busy, p.moves.w, p.combat])
		if id == "chain" and tool:
			var l := tool.get_child(0)
			print("     links %s visible %s first %s last %s" % [l, l.mm.is_visible_in_tree(), eye.affine_inverse() * l.at[0], eye.affine_inverse() * l.at[16]])


## Where two saved things are not the same. Numbers may differ in the last digits a file keeps.
func _differs(a: Variant, b: Variant, at: String) -> Array[String]:
	var out: Array[String] = []
	if a is Dictionary and b is Dictionary:
		for q: Variant in a:
			if not b.has(q):
				out.append("%s.%s is missing" % [at, q])
			else:
				out.append_array(_differs(a[q], b[q], "%s.%s" % [at, q]))
		for q: Variant in b:
			if not a.has(q):
				out.append("%s.%s is new" % [at, q])
	elif a is Array and b is Array:
		if a.size() != b.size():
			out.append("%s: %d and %d" % [at, a.size(), b.size()])
		for i in mini(a.size(), b.size()):
			out.append_array(_differs(a[i], b[i], "%s[%d]" % [at, i]))
	elif (a is float or a is int) and (b is float or b is int):
		if absf(float(a) - float(b)) > 0.0001:
			out.append("%s: %s and %s" % [at, a, b])
	elif typeof(a) != typeof(b) and str(a) != str(b):
		out.append("%s: %s and %s" % [at, a, b])
	elif a is Vector3 or a is Color or a is Vector2 or a is Transform3D:
		if not a.is_equal_approx(b):
			out.append("%s: %s and %s" % [at, a, b])
	elif str(a) != str(b):
		out.append("%s: %s and %s" % [at, a, b])
	return out


## A save from 3.0.0, when all this still stood across the street: its cars and goods are in the garage now.
func h_move() -> void:
	hardy = false
	Save.fetch()
	Save.cash = 9000
	Save.reached = 41
	var six := ["sedan", "muscle", "van", "wagon", "luxury", "pickup"]
	Save.garage.clear()
	Save.yard.clear()
	var old := {"color": Color(0.3, 0.05, 0.05), "opts": {}, "hp": 90.0, "hall": 2}
	for i in 5:
		Save.garage.append(old.merged({"kind": six[i], "at": Garage.bay(i * 3), "yaw": Garage.bay_yaw(i * 3)}))
	for i in 6:
		Save.garage.append(old.merged({"kind": six[i], "at": Vector3(0.6 + 3.55 + (i + 0.5) * 3.5, 0.16, -72.1), "yaw": PI}))
	var goods := []
	for i in 30:
		goods.append({"id": Junk.KINDS.keys().filter(func(q: String) -> bool: return q != "part")[i % 6], "tag": "", "worth": 10 + i, "hot": false, "at": Vector3(4.0 + i % 6 * 3.0, 0.16, -54.0 - i / 6 * 2.0), "yaw": 0.0, "tint": Color(0, 0, 0, 0)})
	Save.house = {"own": true, "goods": goods}
	await _free_roam()
	H = main.session.mission.house
	p.place(low(-4.0, 8.0), 0.0)
	await secs(4.0)
	var here: Array = main.session.traffic.cars.filter(func(v: Variant) -> bool: return is_instance_valid(v) and v.has_meta("slot"))
	check("eleven cars, %d in the hall and %d in the new part" % [here.filter(func(v: Vehicle) -> bool: return Garage.inside(v.global_position)).size(), _cars_in()], here.size() == 11 and _cars_in() == 4)
	var spaces_: Array = here.map(func(v: Vehicle) -> int: return Garage.bay_of(v.global_position))
	spaces_.sort()
	check("each in a space of its own: %s" % [spaces_], spaces_ == [0, 1, 2, 3, 6, 9, 12, 16, 17, 18, 19])
	check("thirty things: %d" % Hideout.data().goods.size(), Hideout.data().goods.size() == 30 and Hideout.data().goods.all(func(q: Dictionary) -> bool: return Warehouse.inside(q.at)))
	await snap("move")


## Around the new part on foot and at the wheel: through the hall, up the ladder, over the roof and down the stairs, and into every space and out again.
## The planning wall, empty and full: the menu and the real one say the same, and picking something sets it as next.
func h_wall() -> void:
	await roam_with({"own": true})
	p.place(up(2.6, 2.3), PI * 0.5)
	face(up(0.4, 2.3))
	await secs(0.6)
	check("standing at it: '%s'" % p.prompt, p.prompt == "Planning wall")
	await tap("interact")
	await secs(0.4)
	await snap("menu_empty")
	main.menus._resume()
	var rows := func(i: int) -> Array: return Tips.entries()[i].rows
	seed(4)
	var id := 0
	for sort: String in ["car", "stash", "crime", "payer", "crime"]:
		id += 1
		var g := {"id": id, "name": ["Eddie Marsh", "Rosa Delgado", "Walter Birnbaum", "Linda Cho", "Al Moskowitz"][id - 1], "secret": sort}
		Tips.pin(Tips.make(g, id == 5))
	var d := Hideout.data()
	d.known = {"0": {"seen": 60.0, "legs": ["home>diner", "diner>checks"]}, "1": {"seen": 20.0, "legs": ["home>guns"]}}
	await secs(2.4)
	await snap("wall")
	check("all of it is there: %d tips, %d kinds of work, %d people" % [rows.call(0).size(), rows.call(1).size(), rows.call(2).size()], rows.call(0).size() == 5 and rows.call(1).size() > 3 and rows.call(2).size() == 2)
	await tap("interact")
	await secs(0.4)
	await snap("menu")
	for group in 2:
		for i in rows.call(group).size():
			var e: Dictionary = rows.call(group)[i]
			if not e.act is Callable:
				continue
			e.act.call()
			await secs(0.1)
			var n := Tips.next(Tips.entries())
			var to: Vector3 = main.session.mission.waypoint
			check("%s: next is '%s', %.0f m off the mark" % [e.title, n.get("title", "-"), Crime.flat(to, e.at) if to != Vector3.INF and e.at != Vector3.INF else -1.0], n.get("title", "") == e.title)
			if group == 1 and i == 1:
				await secs(0.3)
				await snap("menu_next")
	main.menus._resume()
	await secs(0.5)
	await snap("wall_next")
	p.cam.set_foot_shot(1)
	p.place(up(2.0, 2.3), PI * 0.5)
	face(up(0.4, 2.3))
	await secs(0.4)
	await snap("wall_near")
	Tips.wall_page()
	await secs(0.3)
	for b: Button in main.menus.find_children("*", "Button", true, false):
		if b.text == "Leonard Fitch":
			b.grab_focus()
	await secs(0.3)
	await snap("menu_who")
	Tips.forget()
	check("nothing planned any more", Tips.next(Tips.entries()).is_empty() and main.session.mission.waypoint == Vector3.INF)
	main.menus._resume()


## A hostage: kept in front, walked along, the police hold back; they pull loose now and then; let go, tied or knocked out.
func h_hostage() -> void:
	await roam_with({"own": true})
	var spot := Vector3(-24.0, 0.15, 31.6)
	p.hp = 100.0
	for turn in 3:
		calm()
		p.place(spot, 0.0)
		await secs(0.2)
		calm()
		var n := passer(spot + Vector3(0, 0, -1.0), 0.0)
		face(n.global_position)
		await secs(0.3)
		Input.action_press("interact")
		for i in 80:
			if p.grab.stage == "tie":
				break
			await secs(0.05)
		Input.action_release("interact")
		await secs(0.4)
		check("kept: '%s' %s" % [p.grab.stage, p.prompt], p.grab.stage == "keep" and p.grab.who == n)
		if turn == 0:
			p.grab.calm = 30.0
			face(p.global_position + Vector3(10, 0, 0))
			await secs(0.5)
			await snap("eyes")
			p.cam.set_foot_shot(3)
			await secs(0.8)
			await snap("beside")
			Input.action_press("fwd")
			await secs(1.5)
			Input.action_release("fwd")
			check("walks along: %.1f m from me" % n.global_position.distance_to(p.global_position), n.global_position.distance_to(p.global_position) < 0.8 and p.global_position.distance_to(spot) > 1.5)
			# an armed officer in front, then behind
			Game.wanted = 3
			var c: Npc = main.session.crowd.spawn_at(["cop", {}], "cop", p.global_position + p.forward() * 9.0)
			c.state = Npc.S.PURSUE
			c.gun = "revolver"
			var hp := p.hp
			var shots := c.gun_n
			for i in 14:
				await secs(0.5)
				Game.wanted = 3
				p.grab.calm = 30.0
			await snap("standoff")
			check("the officer doesn't shoot: %d shots, hp %.0f, stage %s" % [c.gun_n - shots, p.hp, p.grab.stage], c.gun_n == shots and p.hp >= hp and p.grab.stage == "keep")
			check("and doesn't arrest: %.2f" % p.arrest, p.arrest < 0.05)
			await tap("shove")
			await secs(0.3)
			check("let go: state %d, a head start of %.1f s" % [n.state, p.grab.truce], p.grab.who == null and n.state == Npc.S.FLEE and n.collision_layer == 4 and p.grab.truce > 3.0)
			await secs(9.0)
			Game.wanted = 3
			check("then it goes on: %d shots" % (c.gun_n - shots), c.gun_n > shots or p.arrest > 0.0 or p.hp < hp)
			c.queue_free()
			Game.wanted = 0
			p.arrest = 0.0
			p.hp = 100.0
			p.cam.set_foot_shot(1)
		elif turn == 1:
			p.grab.calm = 0.05
			await secs(0.4)
			check("they pull: '%s'" % p.prompt, p.grab.tug > 0.0)
			await tap("interact")
			await secs(0.2)
			check("held on", p.grab.stage == "keep" and p.grab.tug <= 0.0)
			Input.action_press("interact")
			await secs(3.6)
			Input.action_release("interact")
			check("tied", n.tied and n.state == Npc.S.DOWN)
		else:
			p.grab.calm = 0.05
			await secs(2.4)
			check("not held on to, they are off: state %d" % n.state, p.grab.who == null and n.state != Npc.S.DRIVE and n.collision_layer == 4)
		if is_instance_valid(n):
			n.queue_free()
		await secs(0.3)


## Two different surfaces in the same place flicker. This finds every pair, upstairs, downstairs and in the furniture.
func h_clash() -> void:
	var h := {"own": true}
	if Settings.user_args.has("full"):
		h.fix = all_fixed()
	await roam_with(h)
	await secs(1.0)
	var planes := {}
	var n := 0
	var w: Warehouse = H.w
	var roots: Array[Node] = [w]
	for root: Node in roots:
		for mi: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
			if mi.mesh == null or not mi.mesh is ArrayMesh:
				continue
			var t := w.global_transform.affine_inverse() * mi.global_transform
			for si in mi.mesh.get_surface_count():
				var a := mi.mesh.surface_get_arrays(si)
				var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
				var ix: PackedInt32Array = a[Mesh.ARRAY_INDEX]
				var mat := mi.mesh.surface_get_material(si)
				var i := -3
				while i + 3 < ix.size() - 5:
					i += 3
					if ix[i] != ix[i + 3] and ix[i] != ix[i + 5] and ix[i] != ix[i + 4]:
						continue
					var box := AABB(t * v[ix[i]], Vector3.ZERO)
					for q in range(1, 6):
						box = box.expand(t * v[ix[i + q]])
					var ax := box.size.min_axis_index()
					if box.size[ax] > 0.0006:
						continue
					var nn := (t.basis * (v[ix[i + 2]] - v[ix[i]])).cross(t.basis * (v[ix[i + 1]] - v[ix[i]]))
					var o1 := (ax + 1) % 3
					var o2 := (ax + 2) % 3
					if box.size[o1] < 0.03 or box.size[o2] < 0.03:
						continue
					n += 1
					for cell in range(int(floor(box.position[o1] / 4.0)), int(floor(box.end[o1] / 4.0)) + 1):
						var key := "%d%d_%d_%d" % [ax, int(nn[ax] > 0.0), roundi(box.position[ax] / 0.05), cell]
						if not planes.has(key):
							planes[key] = []
						planes[key].append([box, mat, mi.name, ax, o1, o2])
	var seen := {}
	var who := {}
	for key: String in planes:
		var l: Array = planes[key]
		for i in l.size():
			for j in range(i + 1, l.size()):
				var x: Array = l[i]
				var y: Array = l[j]
				var gap := absf(x[0].position[x[3]] - y[0].position[x[3]])
				if gap > 0.0008 or x[1] == y[1]:
					continue
				var d1 := minf(x[0].end[x[4]], y[0].end[x[4]]) - maxf(x[0].position[x[4]], y[0].position[x[4]])
				var d2 := minf(x[0].end[x[5]], y[0].end[x[5]]) - maxf(x[0].position[x[5]], y[0].position[x[5]])
				if d1 < 0.02 or d2 < 0.02:
					continue
				var c: Vector3 = (x[0] as AABB).intersection((y[0] as AABB).grow(0.004)).get_center()
				var id := "%s %.1f %.1f %.1f" % [["x", "y", "z"][x[3]], c.x, c.y, c.z]
				if seen.has(id):
					continue
				seen[id] = true
				var both := "%s/%s" % [x[2], y[2]]
				who[both] = int(who.get(both, 0)) + 1
				print("     CLASH %s-face at uv (%.2f, %.2f) y %.2f, %.2f x %.2f m, %.1f mm apart: %s / %s" % [["u", "y", "v"][x[3]], c.x, -c.z, c.y, d1, d2, gap * 1000.0, _what(x[1]), _what(y[1])])
	print("     %d flat faces looked at" % n)
	print("     by place: %s" % [who])
	check("no two surfaces in one place: %d" % seen.size(), seen.is_empty())


func _what(m: Material) -> String:
	if m is ShaderMaterial and m.get_shader_parameter("t_c"):
		return "%s %s" % [str(m.get_shader_parameter("t_c").resource_path).get_file().get_basename(), str(m.get_shader_parameter("tint"))]
	return str(m)


## What the punching bag does with everything that hits it.
func h_bag() -> void:
	await roam_with({"own": true})
	main.session.police.set_physics_process(false)
	var bag := PunchBag.me
	var away := func() -> float: return (bag.middle() - bag.global_position).slide(Vector3.UP).length()
	var spot := up(23.8, 10.35)
	var far := {}
	for how: String in ["punch", "heavy", "shove"]:
		bag.lean = Vector2.ZERO
		bag.speed = Vector2.ZERO
		p.stamina = 1.0
		p.place(spot, 0.0)
		face(bag.global_position)
		await secs(0.3)
		await tap("shove" if how == "shove" else "punch", 1.4 if how == "heavy" else 0.08)
		var most := 0.0
		for i in 30:
			await secs(0.05)
			most = maxf(most, away.call())
			if how == "heavy" and i == 6:
				await snap("bag")
		far[how] = most
	check("it swings: a punch %.2f m, a heavy one %.2f, a push %.2f" % [far.punch, far.heavy, far.shove], far.punch > 0.08 and far.heavy > far.punch and far.shove > 0.05)
	bag.lean = Vector2.ZERO
	bag.speed = Vector2.ZERO
	await secs(2.0)
	check("the run is over after a pause", bag.run == 0)
	for i in 9:
		p.stamina = 1.0
		if p.global_position.distance_to(spot) > 0.3:
			p.place(spot, 0.0)
		face(bag.global_position)
		await tap("punch")
		await secs(0.75)
	check("nine blows in a row count: %d, board '%s'" % [bag.run, bag.tally.text.replace("\n", " ")], bag.run >= 6)
	var best := int(Hideout.data().bag)
	await secs(2.2)
	check("the best stays: %d" % best, best >= 6 and bag.run == 0 and "BEST  %d" % best in bag.tally.text)
	p.place(up(23.8, 9.9), 0.0)
	await secs(0.2)
	bag.speed = Vector2(0, 0)
	bag.lean = Vector2.ZERO
	var side := (p.global_position - bag.middle()).slide(Vector3.UP).normalized()
	bag.push(side * 1.0)
	var pushed := 0.0
	for i in 20:
		await secs(0.05)
		pushed = maxf(pushed, p.knock.length())
	check("it hits back: %.2f" % pushed, pushed > 0.5 and p.hp > 99.0)
	await secs(20.0)
	check("and hangs still in the end: %.3f" % away.call(), away.call() < 0.06)


## Up the stair, onto the flat piece, through the door, and off the roof.
func h_fall() -> void:
	await roam_with({"own": true})
	main.session.police.set_physics_process(false)
	p.place(up(21.0, 9.0), 0.0)
	await secs(0.3)
	check("to the foot of the stair", await walk_to(up(20.95, 7.1), 8.0, 0.35))
	check("up to the flat piece", await walk_to(Warehouse.at(26.9, 7.1, Warehouse.ROOF), 12.0, 0.4))
	await secs(0.3)
	check("it is flat: %.2f" % (p.global_position.y - Warehouse.ROOF), absf(p.global_position.y - Warehouse.ROOF) < 0.03)
	face(Warehouse.at(26.9, 9.0, Warehouse.ROOF))
	await secs(0.2)
	print("     '%s'" % p.prompt)
	await tap("interact")
	await secs(0.8)
	check("out on the roof: %s" % Warehouse.uv(p.global_position), await walk_to(Warehouse.at(26.9, 10.0, Warehouse.ROOF), 8.0, 0.6) and Warehouse.on_roof(p.global_position))
	await walk_to(Warehouse.at(26.9, 8.6, Warehouse.ROOF), 4.0, 0.25)
	face(Warehouse.at(26.9, 7.0, Warehouse.ROOF))
	await secs(0.3)
	print("     from outside: %s, %s" % [p.prompt, Warehouse.uv(p.global_position)])
	await tap("interact") # it closed behind him
	await secs(0.6)
	var in_ := await walk_to(Warehouse.at(26.9, 7.1, Warehouse.ROOF), 8.0, 0.4)
	print("     in again: %s, at %s, %.2f high" % [in_, Warehouse.uv(p.global_position), p.global_position.y])
	var down := await walk_to(up(20.95, 7.1), 12.0, 0.4)
	print("     down: %s, at %s, %.2f high" % [down, Warehouse.uv(p.global_position), p.global_position.y])
	check("and back down", in_ and down and p.global_position.y < Warehouse.HIGH + 0.3) # the first step is 0.18 high
	for shot_ in [2, 1]:
		p.cam.set_foot_shot(shot_)
		for h: float in [0.0, 7.0]:
			var spot := Vector3(20.0, 0.1, -14.0)
			p.place(spot + Vector3.UP * h, PI * 0.8)
			var name_ := "%s_%s" % ["behind" if shot_ == 2 else "eyes", "drop" if h > 0.0 else "jump"]
			if h == 0.0:
				await secs(0.4)
				Input.action_press("handbrake")
				await secs(0.05)
				Input.action_release("handbrake")
			await secs(0.22)
			var most := p.loft
			await snap(name_ + "0")
			for i in 60:
				if p.grounded:
					break
				if i == 9:
					await snap(name_ + "1")
				await secs(0.05)
				most = maxf(most, p.loft)
			await secs(0.05)
			var knees := p.bend
			await snap(name_ + "2")
			await secs(1.6)
			check("%s: in the air %.2f, knees %.2f, then on his feet again" % [name_, most, knees], most > 0.6 and knees > (0.3 if h > 0.0 else 0.05) and p.loft == 0.0 and p.bend == 0.0 and p.hp > 99.0)


## All the way round upstairs, through every opening, past everything that stands in a corner.
func h_round() -> void:
	await roam_with({"own": true, "fix": all_fixed()})
	main.session.police.set_physics_process(false)
	p.place(up(1.1, 12.9), PI)
	await secs(0.3)
	for q: Array in [["along the rooms", 1.2, 18.9], ["to their far end", 26.8, 18.9], ["round the corner, no way back needed", 26.8, 11.6], ["past the machine and the bag", 22.6, 11.4], ["to the foot of the roof stair", 21.3, 7.1], ["back into the hall", 21.0, 10.5],
			["between the pool table and the wall", 15.4, 10.5], ["to the front rooms", 13.6, 8.0], ["in front", 13.6, 3.2], ["the reading corner", 18.9, 2.6], ["Nick's room", 22.0, 4.3], ["and out", 19.6, 4.3], ["past the kitchen", 15.0, 3.4], ["to the planning wall", 1.6, 3.6],
			["to the office", 6.9, 3.8], ["in it", 6.9, 7.0], ["and through to the hall", 6.9, 11.6], ["to the stairs", 1.6, 12.7]]:
		check("%s: %s" % [q[0], Warehouse.uv(p.global_position)], await walk_to(up(q[1], q[2]), 14.0, 0.7))


func h_tour() -> void:
	await roam_with({"own": true, "fix": all_fixed()})
	main.session.police.set_physics_process(false)
	p.place(Vector3(Garage.SIDE, 0.1, -5.2), PI)
	await secs(0.4)
	print("     '%s'" % p.prompt)
	await tap("interact")
	await secs(0.5)
	check("in by the small door", await walk_to(Vector3(Garage.SIDE + 0.6, 0, -1.6), 6.0, 0.6))
	check("through to the new part", await walk_to(low(-2.0, 2.65), 12.0, 0.8) and Warehouse.inside(p.global_position))
	p.place(low(1.1, 4.0), PI)
	await secs(0.3)
	print("     '%s'" % p.prompt)
	await tap("interact")
	check("up the stairs: %s" % Warehouse.uv(p.global_position), await walk_to(Warehouse.at(1.1, 13.0), 12.0, 0.8) and p.global_position.y > 4.3)
	check("into the passage", await walk_to(Warehouse.at(1.1, 18.8), 8.0, 0.8))
	check("into the lobby", await walk_to(Warehouse.at(1.2, 12.9), 8.0, 0.6) and await walk_to(Warehouse.at(13.5, 11.8), 12.0, 0.8))
	check("into the front rooms", await walk_to(Warehouse.at(13.5, 8.0), 8.0, 0.8))
	p.place(Warehouse.at(Warehouse.LADDER, 1.2, Warehouse.ROOF + 0.1), 0.0)
	await secs(0.4)
	print("     on the roof at %.2f: '%s'" % [p.global_position.y, p.prompt])
	check("stands on the roof", absf(p.global_position.y - Warehouse.ROOF) < 0.2)
	await tap("interact")
	await secs(0.4)
	check("down in the yard", p.global_position.y < 0.4 and p.global_position.z < Warehouse.FRONT)
	print("     '%s'" % p.prompt)
	await tap("interact")
	await secs(0.4)
	check("and up again", p.global_position.y > 7.9)
	# out of the roof door and down
	check("across the roof to the hut", await walk_to(Warehouse.at(24.5, 9.6, Warehouse.ROOF), 12.0, 0.8))
	# every space, at the wheel
	for i in range(Garage.SPACES, Garage.ROOM):
		var v: Vehicle = main.session.traffic.spawn("sedan", Transform3D(Basis(Vector3.UP, Garage.bay_yaw(i)), Garage.bay(i) + Vector3.UP * 0.07), Color(0.1, 0.1, 0.2), {})
		v.locked = false
		await secs(0.2)
		await _get_in(v)
		await secs(0.3)
		var hp := v.hp
		var ok := true
		for q: Vector2 in [Vector2(-5.0, clampf(v.global_position.z + 1.5, 2.65, 14.0)), Vector2(-4.0, 3.0), Vector2(1.0, 2.7), Vector2(9.0, 3.2)]:
			ok = await _roll_to(Warehouse.at(q.x, q.y), 14.0) and ok
		check("space %d: out of it and into the hall, %.0f of %.0f left, at uv %s" % [i + 1, v.hp, hp, Warehouse.uv(v.global_position).round()], ok and Garage.inside(v.global_position))
		await _afoot(low(-4.0, 8.0))
		main.session.traffic.remove(v)


## Straight at a place, slowly, backing off when something is in the way.
func _roll_to(at: Vector3, limit: float) -> bool:
	var v := p.car
	var t := 0.0
	var stuck := 0.0
	var back := 0.0
	while t < limit and is_instance_valid(v):
		var l := v.to_local(at)
		if Vector2(l.x, l.z).length() < 2.4:
			release()
			return true
		var ang := atan2(-l.x, -l.z)
		if back > 0.0:
			back -= 1.0 / 60.0
			_axis("brake", "gas", 0.6)
			_axis("left", "right", -signf(ang))
		else:
			_axis("gas", "brake", 0.35 if absf(v.speed) < 3.0 else 0.0)
			_axis("left", "right", clampf(ang * 2.0, -1.0, 1.0))
			stuck = stuck + 1.0 / 60.0 if absf(v.speed) < 0.3 else 0.0
			if stuck > 0.9 or (absf(ang) > 1.2 and t > 1.0):
				back = 1.0
				stuck = 0.0
		await get_tree().physics_frame
		t += 1.0 / 60.0
	release()
	return false


## Thirteen people on the wagon, once round the hall, into the elevator, up, and out into the passage.
func h_wagon() -> void:
	await roam_with({"own": true, "fix": all_fixed()})
	main.session.police.set_physics_process(false)
	var w := Wagon.mine
	check("it stands by the bench: %s" % Warehouse.uv(w.global_position), w != null and w._free(w.global_transform))
	for i in 13:
		var n := await bundle(low(-3.0, 11.2))
		p.haul.pick(n)
		p.place(low(-2.15, 11.2), PI * 0.5)
		await secs(0.8)
		if i in [0, 12]:
			print("     '%s'" % p.prompt)
		await tap("interact")
		await secs(0.8)
	check("thirteen on it: %d" % w.load_(), w.load_() == 13)
	await snap("full")
	p.place(low(-0.82, 13.4), 0.0)
	await secs(0.4)
	print("     '%s'" % p.prompt)
	await tap("interact")
	await secs(0.3)
	check("in hand", w.held)
	for q: Vector2 in [Vector2(-3.0, 14.2), Vector2(-5.0, 9.0), Vector2(-4.0, 3.2), Vector2(1.0, 2.6), Vector2(9.0, 4.0), Vector2(16.0, 8.0)]:
		var ok := await walk_to(Warehouse.at(q.x, q.y), 14.0, 0.7)
		check("pulled to %s, the wagon at %s, %.1f behind" % [q, Warehouse.uv(w.global_position).snapped(Vector2.ONE * 0.1), w.global_position.distance_to(p.global_position)], ok and w.held and w.global_position.distance_to(p.global_position) < 2.6 and w._free(w.global_transform))
	await snap("pull")
	H.lift_to = Warehouse.LOW
	for q: Vector2 in [Vector2(9.0, 4.0), Vector2(1.0, 2.6), Vector2(-4.0, 4.0), Vector2(-4.5, 11.0), Vector2(-5.0, 18.0), Vector2(-9.0, 18.4), Vector2(-12.2, 17.4)]:
		await walk_to(Warehouse.at(q.x, q.y), 14.0, 0.5)
	await secs(0.5)
	check("both in the elevator: me %s, it %s" % [Warehouse.uv(p.global_position).snapped(Vector2.ONE * 0.1), Warehouse.uv(w.global_position).snapped(Vector2.ONE * 0.1)], Warehouse.LIFT.has_point(Warehouse.uv(w.global_position)) and Warehouse.LIFT.has_point(Warehouse.uv(p.global_position)))
	await snap("lift")
	H.lift_to = Warehouse.HIGH
	await secs(5.5)
	check("up: %.2f and %.2f" % [p.global_position.y, w.global_position.y], p.global_position.y > 4.3 and w.global_position.y > 4.3)
	for q: Vector2 in [Vector2(-9.2, 17.2), Vector2(-8.0, 19.0), Vector2(-3.0, 19.0), Vector2(2.0, 19.0), Vector2(8.0, 18.9)]:
		await walk_to(Warehouse.at(q.x, q.y), 14.0, 0.5)
	print("     me at %s, held %s" % [Warehouse.uv(p.global_position), w.held])
	check("out in the passage at %s" % Warehouse.uv(w.global_position).snapped(Vector2.ONE * 0.1), w.global_position.y > 4.3 and Warehouse.uv(w.global_position).x > 4.0 and w.load_() == 13)
	await snap("passage")
	for q: Vector2 in [Vector2(20.0, 18.9), Vector2(24.0, 19.0)]:
		await walk_to(Warehouse.at(q.x, q.y), 14.0, 0.6)
	check("to the far end: %s" % Warehouse.uv(w.global_position).snapped(Vector2.ONE * 0.1), Warehouse.uv(w.global_position).x > 20.0 and w._free(w.global_transform))
	await tap("interact")
	await secs(0.3)
	check("let go", not w.held)
	var uv := Warehouse.uv(w.global_position)
	p.place(up(uv.x, uv.y - 1.05), 0.0)
	face(w.global_position, -0.4)
	await secs(0.4)
	print("     beside it: '%s'" % p.prompt)
	await tap("interact")
	await secs(1.0)
	check("one off again", p.haul.who != null and w.load_() == 12)


func h_lever() -> void:
	await roam_with({"own": true})
	main.session.police.set_physics_process(false)
	var d: RollDoor = Game.world.city.garage_door
	p.place(Garage.LEVER, 0.0)
	await secs(2.5)
	check("open for somebody beside it: %.1f '%s'" % [d.amount, p.prompt], d.amount == 1.0 and p.prompt.begins_with("Keep"))
	await tap("shove")
	await secs(0.3)
	check("kept open: '%s'" % p.prompt, Garage.propped() and p.prompt.begins_with("Lock"))
	await snap("lever")
	p.place(Vector3(Garage.DOOR.x, 0.1, -24.0), 0.0)
	await secs(3.0)
	check("open with nobody near", d.amount == 1.0)
	await snap("open_yard")
	p.place(Vector3(-120, 0.2, 36), 0.0)
	await secs(3.0)
	Save.house = str_to_var(var_to_str(Save.house))
	check("open from far away, and remembered", d.amount == 1.0 and Garage.propped())
	p.place(Vector3(Garage.DOOR.x - 6.0, 0.1, -40.0), PI)
	face(Vector3(Garage.DOOR.x, 1.5, -3.8))
	await secs(1.0)
	await snap("open_street")
	p.place(Garage.LEVER, 0.0)
	await secs(1.0)
	await tap("shove")
	await secs(2.5)
	check("shut and locked: %.1f '%s'" % [d.amount, p.prompt], d.amount == 0.0 and p.prompt.begins_with("Unlock"))
	for z: float in [-1.5, -6.0]:
		p.place(Vector3(Garage.DOOR.x, 0.1, z), PI if z < -4.0 else 0.0)
		await secs(2.5)
		check("stays shut on foot at %.1f" % z, d.amount == 0.0)
	var v: Vehicle = main.session.traffic.spawn("sedan", Transform3D(Basis(Vector3.UP, PI), Vector3(Garage.DOOR.x, 0.1, -12.0)), Color(0.1, 0.1, 0.2), {})
	v.locked = false
	await _get_in(v)
	await secs(2.5)
	check("and for a car", p.car == v and d.amount == 0.0)
	await _afoot(Vector3(Garage.SIDE, 0.1, -5.2))
	main.session.traffic.remove(v)
	Save.house = str_to_var(var_to_str(Save.house))
	check("remembered", Garage.barred())
	p.place(Garage.LEVER, 0.0)
	await secs(0.4)
	await tap("shove")
	await secs(2.5)
	check("unlocked, and it opens: %.1f" % d.amount, d.amount == 1.0 and not Garage.barred())


## Space on foot: how high, how long, under a ceiling, over a low thing, and not where it would be in the way.
func h_jump() -> void:
	await roam_with({"own": true})
	main.session.police.set_physics_process(false)
	for q: Array in [["the yard", Vector3(18.0, 0.1, -14.0), 0.8], ["the hall", Vector3(20.0, 0.1, 6.0), 0.8]]:
		p.place(q[1], 0.0)
		await secs(0.6)
		var y0 := p.global_position.y
		var top := 0.0
		var t := 0.0
		Input.action_press("handbrake")
		await get_tree().physics_frame
		await get_tree().physics_frame
		Input.action_release("handbrake")
		while t < 2.0 and (t < 0.1 or not p.grounded):
			await get_tree().physics_frame
			t += 1.0 / 60.0
			top = maxf(top, p.global_position.y - y0)
			if t > 0.35 and t < 0.37:
				await snap("jump")
		check("in %s: %.2f m up, down again after %.2f s" % [q[0], top, t], absf(top - q[2]) < 0.12 and t > 0.6 and t < 1.1 and absf(p.global_position.y - y0) < 0.08)
	p.place(up(18.0, 3.0), 0.0)
	await secs(0.6)
	var deep := p.global_position.y
	await tap("handbrake")
	await secs(1.4)
	check("back on the floor upstairs: %.2f" % (p.global_position.y - deep), absf(p.global_position.y - deep) < 0.08)
	var n := await bundle(low(-3.0, 11.2))
	p.haul.pick(n)
	p.place(low(-3.0, 8.0), 0.0)
	await secs(1.0)
	deep = p.global_position.y
	await tap("handbrake")
	await secs(0.2)
	check("not with somebody over the shoulder", absf(p.global_position.y - deep) < 0.05)


## People left lying about in the garage: tied and not, far away for a while, and after the game was closed and opened again.
func h_stay() -> void:
	await roam_with({"own": true})
	main.session.police.set_physics_process(false)
	var spots := [Vector3(18.0, 0.1, 6.0), Vector3(21.0, 0.1, 6.0), low(-5.0, 9.0), low(-5.0, 13.0), up(12.0, 18.9), up(16.0, 2.6)]
	var who := []
	for i in spots.size():
		var n := await bundle(spots[i]) if i % 2 == 0 else somebody(spots[i])
		if i % 2:
			n.keep = false
			n.go_limp(3.0)
		who.append(n)
	for i in 3:
		var n := await bundle(low(-3.0, 11.2))
		p.haul.pick(n)
		p.place(low(-2.15, 11.2), PI * 0.5)
		await secs(0.8)
		print("     '%s' wagon at %s" % [p.prompt, Warehouse.uv(Wagon.mine.global_position)])
		await tap("interact")
		await secs(0.8)
	print("     on it: %d" % Wagon.mine.load_())
	Wagon.mine.let_go()
	await secs(12.0)
	for q: Variant in main.session.crowd.npcs:
		if is_instance_valid(q) and q.tied:
			print("     tied: state %s rising %.1f held %s in %s guest %s age %.1f at %s holds %s" % [q.state, q.rising, q.held, q.lies_in, q.guest, q.down_age, Warehouse.uv(q.lying_at()), Garage.holds(q.lying_at())])
	check("nobody got up", who.all(func(n: Variant) -> bool: return is_instance_valid(n) and n.state == Npc.S.DOWN and n.rising < 0.0))
	check("nine written down: %d" % Hideout.data().out.filter(func(g: Dictionary) -> bool: return g.has("lay")).size(), Hideout.data().out.filter(func(g: Dictionary) -> bool: return g.has("lay")).size() == 9)
	p.place(Vector3(-300, 0.2, 36), 0.0)
	await secs(8.0)
	check("still there from 300 m away", who.all(func(n: Variant) -> bool: return is_instance_valid(n) and n.state == Npc.S.DOWN))
	for go in 2:
		Save.keep()
		Save.read = false
		Save.house = {}
		Save.fetch()
		await _free_roam()
		H = main.session.mission.house
		p.place(low(-4.0, 6.0), 0.0)
		main.session.police.set_physics_process(false)
		await secs(5.0)
		var back: Array = main.session.crowd.npcs.filter(func(n: Variant) -> bool: return is_instance_valid(n) and n.state == Npc.S.DOWN and n.has_meta("file") and n.get_meta("file").has("lay"))
		var near_ := spots.filter(func(at: Vector3) -> bool: return back.any(func(n: Npc) -> bool: return n.lying_at().distance_to(at) < 2.2)).size()
		check("opened again, time %d: %d there, %d of 6 where they were, %d on the wagon, %d tied" % [go + 1, back.size(), near_, Wagon.mine.load_(), back.filter(func(n: Npc) -> bool: return n.tied).size()], back.size() == 9 and near_ == 6 and Wagon.mine.load_() == 3 and back.filter(func(n: Npc) -> bool: return n.tied).size() == 6)
	# one is carried out and set down in the street: from then on the old rules
	var n: Npc = main.session.crowd.npcs.filter(func(q: Variant) -> bool: return is_instance_valid(q) and q.has_meta("file") and not q.tied and q.state == Npc.S.DOWN)[0]
	p.haul.pick(n)
	await secs(1.0)
	p.place(Vector3(-20, 0.15, 32), 0.0)
	await secs(0.3)
	p.haul.drop()
	await secs(2.0)
	check("no longer on the books", not n.get_meta("file").has("lay") and n.get_meta("file") not in Hideout.data().out)
	n.out_for = 0.2
	await secs(3.0)
	check("and gets up out there", not is_instance_valid(n) or n.state != Npc.S.DOWN)


## The freight elevator where spaces 21 and 22 were: called, ridden with somebody lying on it, and what became of the cars that stood there.
func h_lift() -> void:
	Save.garage = []
	for i in 3:
		var z: float = -3.45 + ([1, 4, 5][i] + 0.5) * Garage.BAY.x
		Save.garage.append({"kind": "sedan", "color": Color(0.1, 0.1, 0.2), "opts": {}, "hp": 90.0, "at": Vector3(Warehouse.bay(0).x, 0.0, z), "yaw": PI * 0.5, "hall": 3})
	await roam_with({"own": true, "fix": all_fixed()})
	main.session.police.set_physics_process(false)
	check("it can be called: '%s'" % H._lift_text(false), H._lift_text(false).begins_with("Call"))
	Hideout.data().fix.lift = 0
	print("     not bought: '%s'" % H._lift_text(false))
	Hideout.data().fix.lift = 1
	var cars: Array = main.session.traffic.cars.filter(func(v: Variant) -> bool: return is_instance_valid(v) and v.has_meta("slot"))
	check("three cars kept, none where the elevator is: %s" % [Save.garage.map(func(e: Dictionary) -> int: return Garage.bay_of(e.at))], cars.size() == 3 and cars.all(func(v: Vehicle) -> bool: return not Warehouse.LIFT.has_point(Warehouse.uv(v.global_position)) and Garage.bay_of(v.global_position) >= 0))
	check("twenty spaces: %d" % Garage.spaces(), Garage.spaces() == 20)
	p.place(low(-7.0, 18.9), -PI * 0.5)
	await secs(0.5)
	print("     '%s'" % p.prompt)
	await tap("shove")
	await secs(5.0)
	check("it came down: %.2f" % H.w.platform.position.y, H.w.platform.position.y < 0.1)
	var n := await bundle(low(-10.6, 17.4))
	await secs(2.0)
	check("on the platform", await walk_to(low(-10.4, 18.9), 6.0, 0.6))
	print("     '%s'" % p.prompt)
	await tap("shove")
	await secs(6.0)
	check("up, both of us: %.2f and %.2f" % [p.global_position.y, n.lying_at().y], p.global_position.y > 4.4 and n.lying_at().y > 4.4)
	p.haul.pick(n)
	await secs(1.0)
	print("     carrying: '%s'" % p.prompt)
	await tap("shove")
	await secs(6.0)
	check("down with somebody over the shoulder", p.global_position.y < 0.3 and p.haul.who == n)
	await tap("interact")
	await secs(1.0)
	check("put down with the other key", p.haul.who == null)
	var w := Wagon.mine
	w.global_transform = Transform3D(Basis(Vector3.UP, PI * 0.5), low(-10.0, 18.9))
	p.place(low(-11.9, 18.9), 0.0)
	face(w.global_position)
	w._take(p)
	await secs(0.5)
	print("     with the wagon: '%s'" % p.prompt)
	await tap("shove")
	await secs(6.0)
	check("up with the wagon in hand: %.2f" % w.global_position.y, w.held and p.global_position.y > 4.4 and w.global_position.y > 4.4)
	await tap("interact")
	await secs(0.3)
	check("and let go of", not w.held)
	p.place(up(-8.0, 19.0), 0.0)
	await secs(0.3)
	check("over the bridge to the rooms", await walk_to(Warehouse.at(-7.0, 19.0), 6.0, 0.6) and await walk_to(Warehouse.at(3.0, 19.0), 10.0, 0.6) and p.global_position.y > 4.4)
	p.place(low(-1.7, 16.6), 0.0)
	for q: Vector2 in [Vector2(-1.7, 20.2), Vector2(-4.6, 20.2), Vector2(-4.6, 17.0)]:
		check("between the chairs to %s" % q, await walk_to(Warehouse.at(q.x, q.y), 6.0, 0.6))


## How far the parts of different people are inside each other: the worst, and how many people are deeper in somebody than a coat is thick.
func _sunk(who: Array) -> Array:
	var worst := 0.0
	var bad := {}
	for a: Npc in who:
		for b: Npc in who:
			if a.get_instance_id() >= b.get_instance_id():
				continue
			for r: RigidBody3D in a.human.rag:
				for q: RigidBody3D in b.human.rag:
					if r.global_position.distance_to(q.global_position) > 0.9:
						continue
					var c: Array = []
					for x: RigidBody3D in [r, q]:
						var cs: CollisionShape3D = x.get_child(0)
						var half: float = maxf(0.0, cs.shape.height * 0.5 - cs.shape.radius)
						c.append([cs.global_position - cs.global_basis.y * half, cs.global_position + cs.global_basis.y * half, cs.shape.radius])
					var near_ := Geometry3D.get_closest_points_between_segments(c[0][0], c[0][1], c[1][0], c[1][1])
					var deep: float = c[0][2] + c[1][2] - near_[0].distance_to(near_[1])
					worst = maxf(worst, deep)
					if deep > 0.05:
						bad[a] = true
						bad[b] = true
	return [worst, bad.size()]


## Twelve people thrown on one heap.
func h_pile() -> void:
	await roam_with({"own": true})
	main.session.police.set_physics_process(false)
	var spot := low(-3.6, 8.0)
	var who := []
	for i in 12:
		var n := await bundle(low(-3.6, 4.6))
		p.haul.pick(n)
		await secs(0.6)
		p.place(low(-3.6, 5.4), 0.0)
		face(spot, 0.05)
		await secs(0.25)
		await tap("punch")
		await secs(1.3)
		who.append(n)
	await secs(10.0)
	var tops := who.map(func(n: Npc) -> float: return n.lying_at().y)
	tops.sort()
	var s := _sunk(who)
	print("     hips from %.2f to %.2f m up, deepest %.3f m, %d of 12 deeper than 5 cm" % [tops[0], tops[-1], s[0], s[1]])
	check("a pile, not a blend", tops[-1] > 0.40 and s[0] < 0.08)
	check("all of it at rest", who.all(func(n: Npc) -> bool: return n.human.still()))
	check("nobody through the floor or flung away", who.all(func(n: Npc) -> bool: return n.lying_at().y > 0.02 and n.lying_at().distance_to(spot) < 6.0))
	p.place(low(-5.6, 5.6), 0.0)
	face(spot, 0.2)
	await secs(0.3)
	await snap("pile")
	var before := {}
	await secs(1.0)
	for g: Dictionary in Hideout.data().out:
		before[int(g.id)] = g.lay.at
	Save.keep()
	Save.read = false
	Save.house = {}
	Save.fetch()
	await _free_roam()
	H = main.session.mission.house
	main.session.police.set_physics_process(false)
	p.place(low(-5.6, 5.6), 0.0)
	face(spot, 0.2)
	await secs(3.0)
	who = main.session.crowd.npcs.filter(func(n: Variant) -> bool: return is_instance_valid(n) and n.state == Npc.S.DOWN and n.has_meta("file") and n.get_meta("file").has("lay"))
	var off := 0.0
	for n: Npc in who:
		off = maxf(off, n.lying_at().distance_to(before.get(int(n.get_meta("file").id), Vector3.INF)))
	check("the same pile after a restart: %d people, at most %.3f m off" % [who.size(), off], who.size() == 12 and off < 0.03)
	await snap("again")
	# the lowest one is pulled out from under it
	who.sort_custom(func(a: Npc, b: Npc) -> bool: return Vector2(a.lying_at().x - spot.x, a.lying_at().z - spot.z).length() + a.lying_at().y * 2.0 < Vector2(b.lying_at().x - spot.x, b.lying_at().z - spot.z).length() + b.lying_at().y * 2.0)
	var out: Npc = who.pop_front()
	p.haul.pick(out)
	await secs(0.1)
	print("     %d moving again" % who.filter(func(n: Npc) -> bool: return not n.human.still()).size())
	await secs(9.5)
	s = _sunk(who)
	check("the rest has come down on itself: deepest %.3f m" % s[0], s[0] < 0.08 and who.all(func(n: Npc) -> bool: return n.human.still()))
	await snap("less")



## Thirty people in one heap: how fast it runs while they fall, and once they lie still.
func h_heap() -> void:
	await roam_with({"own": true})
	main.session.police.set_physics_process(false)
	p.place(low(-3.6, 3.6), 0.0)
	var spot := low(-3.6, 8.5)
	face(spot, -0.15)
	await secs(1.5)
	measure(true)
	await secs(3.0)
	measure(false, "nobody there")
	var who := []
	for i in 30:
		var n := somebody(spot + Vector3(randf_range(-0.9, 0.9), 0.1, randf_range(-0.9, 0.9)))
		n.keep = false
		who.append(n)
	await secs(0.3)
	for i in 30:
		who[i].go_limp(200.0)
		for r: RigidBody3D in who[i].human.rag:
			r.global_position.y += 0.45 * (i % 6)
	measure(true)
	await secs(4.0)
	measure(false, "thirty falling")
	await secs(7.0)
	measure(true)
	await secs(3.0)
	measure(false, "thirty at rest")
	await snap("heap")
	check("all at rest", who.all(func(n: Variant) -> bool: return is_instance_valid(n) and n.human.still()))


# ---------------------------------------------------------------- 3.3: the wheel, the list on the map, the hints

## Pictures of the weapons for the wheel: --out decides nothing, they go to assets/tex/arms.
func h_icons() -> void:
	await roam_with({})
	for id: String in Arms.LIST:
		var v := SubViewport.new()
		v.size = Vector2i(768, 512)
		v.own_world_3d = true
		v.transparent_bg = true
		v.msaa_3d = Viewport.MSAA_8X
		v.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		add_child(v)
		var we := WorldEnvironment.new()
		we.environment = Environment.new()
		we.environment.background_mode = Environment.BG_CLEAR_COLOR
		we.environment.sky = Sky.new()
		var pan := ProceduralSkyMaterial.new()
		pan.sky_top_color = Color(1.0, 0.97, 0.92)
		pan.sky_horizon_color = Color(0.35, 0.38, 0.44)
		pan.ground_horizon_color = Color(0.30, 0.32, 0.36)
		pan.ground_bottom_color = Color(0.55, 0.60, 0.70)
		we.environment.sky.sky_material = pan
		we.environment.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
		we.environment.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
		we.environment.ambient_light_energy = 2.4
		we.environment.tonemap_mode = Environment.TONE_MAPPER_LINEAR
		v.add_child(we)
		for q: Array in [[Vector3(-35, 60, 0), 3.4, Color(1.0, 0.92, 0.8)], [Vector3(-10, 130, 0), 2.2, Color(0.7, 0.8, 1.0)], [Vector3(60, 90, 0), 0.8, Color.WHITE]]:
			var l := DirectionalLight3D.new()
			l.rotation_degrees = q[0]
			l.light_energy = q[1]
			l.light_color = q[2]
			v.add_child(l)
		var pivot := Node3D.new()
		v.add_child(pivot)
		var it: Node3D
		if id == "crowbar":
			it = load("res://assets/models/crowbar_01/crowbar_01.gltf").instantiate()
		elif id == "chain":
			it = Node3D.new()
			var k := Kit.new()
			for i in 15:
				var t := i / 14.0
				var c := Vector3(0, sin(t * TAU * 0.9) * 0.13, (t - 0.5) * 0.62)
				var way := Vector3(0, cos(t * TAU * 0.9) * TAU * 0.9 * 0.13, 0.62).normalized()
				var side := Vector3.RIGHT if i % 2 == 0 else way.cross(Vector3.RIGHT)
				var ring := PackedVector3Array()
				for j in 17:
					var a := TAU * j / 16.0
					ring.append(c + way.cross(side) * cos(a) * 0.020 + way * (sin(a) * 0.022 + signf(sin(a)) * 0.018))
				k.tube(Arms.iron_(Color(0.42, 0.40, 0.38)), ring, 0.0075, 6)
			k.commit(it, "m", false)
		else:
			it = Arms.build(id)
		pivot.add_child(it)
		if id == "knuckles": # from the front
			it.rotation.y = PI * 0.5
		var box := AABB()
		var first := true
		for m: MeshInstance3D in it.find_children("*", "MeshInstance3D", true, false):
			var b := pivot.global_transform.affine_inverse() * m.global_transform * m.get_aabb()
			box = b if first else box.merge(b)
			first = false
		print(id, " ", box)
		if box.size.x > box.size.z: # lies the other way round
			it.rotate_y(PI * 0.5)
			box = Transform3D(Basis(Vector3.UP, PI * 0.5)) * box
		it.position -= box.get_center()
		var long := maxf(box.size.y, box.size.z)
		if box.size.y > box.size.z * 1.4: # lay it down, handle to the left
			pivot.rotation.x = -deg_to_rad(66.0)
		elif id in ["pump", "beanbag", "crowbar"]:
			pivot.rotation.x = -deg_to_rad(20.0)
		var cam := Camera3D.new()
		cam.projection = Camera3D.PROJECTION_ORTHOGONAL
		cam.keep_aspect = Camera3D.KEEP_WIDTH
		cam.size = long * (1.10 if long > 0.2 else 1.7)
		cam.near = 0.01
		v.add_child(cam)
		cam.position = Vector3(3, 0, 0)
		cam.look_at(Vector3.ZERO)
		cam.make_current()
		for i in 8:
			await RenderingServer.frame_post_draw
		var img := v.get_texture().get_image()
		img.convert(Image.FORMAT_RGBA8)
		img.adjust_bcs(1.55 if id == "crowbar" else 2.9, 1.0, 1.15)
		img.resize(384, 256, Image.INTERPOLATE_LANCZOS)
		img.save_png("assets/tex/arms/%s.png" % id)
		v.queue_free()


## Hold X: the ring, what it says, pointing and letting go. And a tap still does what it did.
func h_wheel() -> void:
	await roam_with({"own": true, "arms": ["crowbar", "bat", "revolver", "knuckles"], "carry": ["bat", "revolver", "knuckles"], "shots": {"revolver": 14}, "gear": {"revolver": {"level": 0, "worn": 0, "in": 5}}})
	main.session.mission.set_physics_process(false)
	calm()
	p.place(Vector3(-24.0, 0.15, 33.0), PI)
	await secs(1.0)
	check("nothing in the hands", p.weapon == "")
	await tap("weapon")
	await secs(0.5)
	check("a tap brings out the crowbar", p.weapon == "crowbar" and not p.arms.wheel)
	await tap("weapon")
	await secs(0.5)
	check("another puts it away", p.weapon == "")
	var yaw := p.cam.yaw
	var all := Arms.slots()
	check("five to choose from", all == ["crowbar", "bat", "revolver", "knuckles", ""])
	for i in all.size():
		Input.action_press("weapon")
		await secs(0.4)
		if i == 0:
			check("the ring opens and time slows", p.arms.wheel and (Engine.time_scale < 0.5))
		var way := Vector2.from_angle(-PI * 0.5 + TAU * i / all.size())
		for j in 6:
			p.cam.turn(Vector2(-way.x, -way.y) * 0.05)
			await secs(0.02)
		await secs(0.1)
		check("pointing at %s" % WeaponWheel.title(all[i]), p.arms.pick == all[i])
		await secs(0.3)
		await snap("wheel_%d" % i)
		Input.action_release("weapon")
		await secs(0.5)
		check("and it is in the hand", p.weapon == all[i] and not p.arms.wheel)
	check("the head stayed still", absf(p.cam.yaw - yaw) < 0.01)
	check("time runs again", Engine.time_scale > 0.9)
	check("the shots: '%s'" % WeaponWheel.left_in("revolver"), WeaponWheel.left_in("revolver") == "5 loaded, 9 more")
	Input.action_press("weapon") # pointing at nothing changes nothing
	await secs(0.5)
	Input.action_release("weapon")
	await secs(0.4)
	check("let go without pointing: the same", p.weapon == "")
	p.draw("bat")
	Input.action_press("weapon")
	await secs(0.4)
	var hp := p.stamina
	await tap("punch")
	await secs(0.2)
	check("no blow while the ring is open", p.action == "" and p.stamina >= hp - 0.01)
	Input.action_release("weapon")
	await secs(0.3)
	Arms.own().carry = []
	Input.action_press("weapon")
	await secs(0.6)
	await snap("wheel_bare")
	check("two without any bought", Arms.slots().size() == 2)
	Input.action_release("weapon")


## The list of places on the map: what is in it, picking with the mouse, the keys and the pad.
func h_places() -> void:
	await roam_with({"own": true})
	calm()
	p.place(Vector3(-24.0, 0.15, 33.0), PI)
	await secs(1.0)
	var map: CityMap = main.map
	map.open()
	await get_tree().process_frame
	await get_tree().process_frame
	var s: Places = map.side
	var names := s.rows.map(func(r: Dictionary) -> String: return r.get("name", "[%s]" % r.get("head", "")))
	print("     ", names)
	for id: String in Rooms.LIST:
		check("there: %s" % Rooms.LIST[id].name, Rooms.LIST[id].name in names)
	check("the garage, crimes and work: %d rows" % names.size(), "The garage" in names and "[Work, the nearest of each]" in names and "[Crimes, the nearest of each]" in names)
	check("it fits on the screen", s._panel().end.y < map.size.y - 124.0)
	await snap("map")
	var i := names.find("Pawnshop")
	var at := Vector2(map.size.x - 200.0, Places.TOP + s._high() * (i + 0.5))
	var click := func(down: bool) -> void:
		var e := InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_LEFT
		e.pressed = down
		e.position = map.get_global_transform_with_canvas() * at
		map._input(e)
	click.call(true)
	click.call(false)
	var m: Mission = main.session.mission
	check("a click picks it", m.waypoint != Vector3.INF and s.chosen() == i)
	check("the arrows end at its door", Vector2(m.waypoint.x + 5.2, m.waypoint.z - 32.1).length() < 1.5)
	await get_tree().process_frame
	await snap("picked")
	click.call(true)
	click.call(false)
	check("another click forgets it", m.waypoint == Vector3.INF)
	var tab := InputEventKey.new()
	tab.keycode = KEY_TAB
	tab.pressed = true
	map._input(tab)
	var a := s.chosen()
	map._input(tab)
	check("Tab goes down the list: %d, %d" % [a, s.chosen()], a >= 0 and s.chosen() > a)
	var pad := InputEventJoypadButton.new()
	pad.button_index = JOY_BUTTON_LEFT_SHOULDER
	pad.pressed = true
	map._input(pad)
	check("LB goes back up", s.chosen() == a)
	i = names.find("Suds-O-Mat")
	s.choose(i)
	map.close()
	await secs(2.0)
	await snap("street")
	check("the arrows are out there", m.waypoint != Vector3.INF)
	p.place(m.waypoint * Vector3(1, 0, 1) + Vector3(0, 0.15, 0.5), 0.0)
	await secs(0.5)
	# a night of the story has the job at the top
	m.marker = Vector3(100, 1, 40)
	s.fill()
	check("the night's job comes first", s.rows[1].get("name", "") == "The job")


## What is new gets a word or two, twice at the most, and never when it is turned off.
func h_hints() -> void:
	await roam_with({"own": true, "arms": ["crowbar", "revolver"], "carry": ["revolver"], "shots": {"revolver": 10}})
	main.session.mission.set_physics_process(false)
	calm()
	p.place(Vector3(-24.0, 0.15, 33.0), PI)
	Hints.me.gap = 0.0
	p.draw("revolver")
	await secs(1.0)
	check("a gun in the hand", Hints.me.id == "gun")
	await snap("gun")
	await secs(8.0)
	check("gone again", Hints.me.id == "")
	Hints.me.gap = 0.0
	await secs(1.0)
	check("a second time", Hints.me.id == "gun")
	await secs(8.0)
	Hints.me.gap = 0.0
	await secs(1.0)
	check("not a third", Hints.me.id != "gun")
	Hints.me.id = ""
	Hints.me.gap = 0.0
	Game.set_wanted(1)
	await secs(1.0)
	check("wanted: %s" % Hints.me.id, Hints.me.id == "wanted")
	await snap("wanted")
	Game.set_wanted(0)
	Hints.me.id = ""
	Hints.me.gap = 0.0
	Settings.hints = false
	p.draw("")
	p.combat = 4.0
	await secs(1.0)
	check("switched off: nothing", Hints.me.id == "")
	Settings.hints = true
	p.combat = 4.0
	await secs(0.6)
	check("a fight", Hints.me.id == "fight")
	Hints.me.id = ""
	Hints.me.gap = 0.0
	p.combat = 0.0
	p._enter(main.session.traffic.tow)
	await secs(1.0)
	if p.car:
		check("the truck", Hints.me.id == "truck")
		await snap("truck")
	for q: String in Hints.LIST: # none runs off the screen
		var w := 0.0
		for r: Array in Hints.LIST[q]:
			w = maxf(w, Style.font("BarlowCond").get_string_size(r[1], HORIZONTAL_ALIGNMENT_LEFT, -1, 25).x)
		check("%s is short enough: %d" % [q, w], w < 480.0)
	check("remembered", int(Save.house.hints.get("gun", 0)) == 2)


## The televisions in the office: on the wall, over the whole screen, and during a raid.
func h_cams() -> void:
	await roam_with({"own": true, "fix": {"lights": 2, "office": 2, "lift": 1}, "trouble": 0.96, "safe": 500})
	calm()
	main.weather.enabled_lightning = false
	for i in 3:
		var n := await bundle(up(12.0, 18.9))
		H.guests.put(n, i)
	var c := Cameras.me
	check("nine cameras, nine televisions", c.ports.size() == 9 and c.panes.size() == 9)
	p.place(up(4.2, 7.6), 0.0)
	face(up(4.2, 5.0), 0.12)
	await secs(2.0)
	check("they run while somebody looks", c._looked_at())
	await snap("wall")
	p.cam.yaw += PI
	await secs(0.3)
	check("and rest when nobody does", not c._looked_at())
	p.place(up(4.2, 6.4), 0.0)
	face(up(4.2, 5.0), 0.12)
	await secs(0.5)
	check("prompt: '%s'" % p.prompt, p.prompt == "Watch the cameras")
	await tap("interact")
	await secs(1.5)
	check("watching", Cameras.watching and p.locked_input)
	await snap("all")
	H.guests.start_raid()
	await secs(3.0)
	check("the police are at the door: camera %d, %d of them" % [c._alarm(), H.guests.squad.size()], c._alarm() == 2 and H.guests.squad.size() == 4)
	await snap("raid_door")
	for i in 9:
		await tap("right")
		await secs(0.4)
		check("camera %d" % (i + 1), c.one == i)
		await snap("one_%d" % (i + 1))
	await tap("right")
	await secs(0.3)
	check("all of them again", c.one == -1)
	var seen := {}
	var t := 0.0
	while Cameras.watching and t < 45.0:
		await secs(0.5)
		t += 0.5
		if not seen.has(c._alarm()):
			seen[c._alarm()] = t
			await snap("raid_%d" % c._alarm())
	check("followed through the building: %s" % str(seen), seen.has(2) and seen.has(5) and (seen.has(7) or seen.has(8)))
	if Cameras.watching:
		await tap("interact")
	else:
		check("the screens go away when they find you, after %.0f s" % t, true)
	await secs(0.5)
	check("back in the room", not Cameras.watching and not p.locked_input and not get_viewport().disable_3d)
	await secs(20.0)
	check("everybody was freed", Guests.list().is_empty())


func h_storm() -> void: # where the officers get to in a raid
	await roam_with({"own": true, "trouble": 0.96, "safe": 500})
	calm()
	p.place(up(4.2, 6.4), 0.0)
	H.guests.start_raid()
	for i in 30:
		await secs(1.5)
		var s := "%4.1f " % H.guests.raid
		for n: Variant in H.guests.squad:
			if is_instance_valid(n):
				var q := Warehouse.uv(n.global_position)
				s += "(%.1f %.1f %.1f st%d w%d) " % [q.x, q.y, n.global_position.y, n.state, n.get_meta("way", []).size()]
		print(s, p.state)


# ---------------------------------------------------------------- robberies and standoffs

func _hold_up(id: String, weapon := "crowbar") -> Rooms:
	await roam_with({"own": true, "arms": ["crowbar", "revolver"], "carry": ["revolver"], "shots": {"revolver": 10}})
	calm()
	var ro: Rooms = main.city.rooms
	var b := Rooms.box(id)
	p.place(Vector3(b.get_center().x, 0.2, Rooms.FRONT - 1.8), 0.0)
	await secs(1.0)
	calm(4.0)
	if weapon == "revolver":
		Arms.own().gear["revolver"] = {"level": 0, "worn": 0, "in": 5}
	var c := ro.counter()
	p.place(ro.at(c.x, c.y - 0.3), 0.0)
	face(ro.people[0].global_position)
	p.draw(weapon)
	var t := 0.0
	while ro.job == null and t < 5.0:
		await secs(0.1)
		t += 0.1
	return ro


func _empty(ro: Rooms, most := 15.0) -> void:
	Input.action_press("interact")
	var t := 0.0
	while ro.job and not ro.job.loot.is_empty() and t < most and p.state == Player.State.FOOT:
		p.hp = 100.0
		await secs(0.25)
		t += 0.25
	Input.action_release("interact")
	await secs(0.1)


func h_rob() -> void:
	var id: String = Settings.user_args.get("store", "diner")
	var ro := await _hold_up(id, "revolver" if id == "guns" else "crowbar")
	check("%s: a weapon in their face, and it's a robbery" % id, ro.job != null)
	if ro.job == null:
		return
	var job := ro.job
	var had := Save.cash
	check("prompt: '%s'" % p.prompt, p.prompt.begins_with("Empty"))
	await secs(0.5)
	await snap("rob_%s" % id)
	await _empty(ro)
	check("everything taken: $%d" % (Save.cash - had), job.loot.is_empty() and Save.cash - had == job.sum and job.sum > 100)
	match id:
		"diner":
			await secs(1.0)
			for n: Variant in ro.people.slice(1):
				if is_instance_valid(n) and n.guest:
					p.place(n.global_position + Vector3(0, 0, -1.0) if n.get_meta("seat").stool == false else n.global_position + Vector3(0, 0, 1.1), 0.0)
					face(n.global_position)
					await secs(0.2)
					Input.action_press("interact")
					await secs(1.3)
					Input.action_release("interact")
					break
			check("a wallet", job.took.size() == 1)
			await secs(9.0)
			check("the cook has something to say", job.trouble)
		"clothes":
			p.place(ro.at(2.0, 6.6), 0.0)
			await secs(0.2)
			var was := Closet.wear()
			check("prompt: '%s'" % p.prompt, p.prompt == "Put on something else")
			await press("interact", 3.0)
			check("other clothes: %s" % Closet.wear(), Closet.wear() != was)
		"pawn":
			check("he locked the door", job.locked)
			p.place(ro.at(8.3, 1.0), PI)
			await secs(0.3)
			check("prompt: '%s'" % p.prompt, p.prompt == "Force the door")
			await press("interact", 7.0)
			check("forced", not job.locked)
		"bar":
			check("the regulars object", job.trouble)
			await secs(1.0)
			check("nobody calls the police", Game.wanted == 0)
			check("Costa's people are on their way", main.session.mission.word.crew_cd < 20.0)
		"guns":
			check("Wayne kept still with a gun on him", not job.trouble)
			p.cam.yaw += PI
			await secs(1.6)
			check("and not when nobody watches", job.trouble)
	p.hp = 100.0
	Game.set_wanted(0)
	for q in main.session.crowd.npcs:
		if is_instance_valid(q) and q.role in ["thug", "cop"]:
			q.global_position += Vector3(0, 0, 60)
	p.place(Vector3(Rooms.box(id).get_center().x, 0.2, 34.0), 0.0)
	await secs(0.5)
	check("over when outside, and remembered", ro.job == null and Robbery.robbed(id) and Crimes.heat("robbery") > 0.2)
	calm()
	p.draw("")
	Game.set_wanted(0)
	p.place(Vector3(0, 0.2, -80.0), 0.0) # far off and back
	await secs(1.0)
	var c := Vector3(Rooms.box(id).get_center().x, 0.2, Rooms.FRONT - 2.0)
	p.place(c, 0.0)
	await secs(1.0)
	p.place(ro.at(ro.counter().x, ro.counter().y - 0.3), 0.0)
	await secs(0.4)
	check("not served tonight: '%s'" % p.prompt, p.prompt.begins_with("They won't serve you"))


## The clerk as a hostage, the police outside, time, a clear road, and out.
func h_siege() -> void:
	var id: String = Settings.user_args.get("store", "clothes")
	var how: String = Settings.user_args.get("how", "road")
	var ro := await _hold_up(id)
	var job := ro.job
	check("a robbery", job != null)
	await tap("shove")
	check("coming round", not job.way.is_empty())
	var t := 0.0
	while not job.out_here and t < 12.0:
		await secs(0.2)
		t += 0.2
	check("out here after %.0f s" % t, job.out_here)
	await secs(0.5)
	var n: Npc = job.clerk
	p.place(Vector3(n.global_position.x, 0.2, n.global_position.z - 1.0), PI)
	face(n.global_position)
	await secs(0.3)
	check("prompt: '%s'" % p.prompt, p.prompt == "Hold to grab them")
	Input.action_press("interact")
	t = 0.0
	while p.grab.stage != "tie" and t < 5.0:
		await secs(0.1)
		t += 0.1
	Input.action_release("interact")
	await secs(0.3)
	check("a hostage", p.grab.stage == "keep")
	job.call_in = 0.1
	await secs(0.5)
	check("the call: a standoff, %d wanted" % Game.wanted, is_instance_valid(Standoff.me) and Game.wanted == 2)
	var s := Standoff.me
	t = 0.0
	var hold := func() -> void: # they don't get loose in this test
		p.grab.calm = 9.0
		p.grab.tug = 0.0
		p.stamina = 1.0
	while not is_instance_valid(s.man) and t < 40.0:
		hold.call()
		await secs(0.25)
		t += 0.25
	check("a man with a megaphone after %.0f s" % t, is_instance_valid(s.man))
	for i in 24:
		hold.call()
		await secs(0.25)
	var cops: Array = main.session.police.officers()
	for q: Npc in cops:
		print("      officer ", q.global_position, " state ", q.state)
	check("%d officers, none inside, hp %.0f" % [cops.size(), p.hp], cops.size() >= 2 and cops.all(func(q: Npc) -> bool: return ro.inside(q.global_position) == "") and p.hp > 95.0)
	face(ro.at(5.0, -3.0), 0.0)
	p.cam.yaw = PI
	await secs(0.4)
	await snap("siege_inside")
	var c := ro.counter()
	p.place(ro.at(c.x, c.y - 0.3), 0.0)
	await secs(0.5)
	hold.call()
	check("the register with a hostage in the arm: '%s'" % p.prompt, p.prompt.begins_with("Empty"))
	var had := Save.cash
	Input.action_press("interact")
	for i in 16:
		hold.call()
		await secs(0.25)
	Input.action_release("interact")
	check("$%d" % (Save.cash - had), Save.cash > had)
	var clock := s.clock
	await tap("ask2")
	await secs(0.2)
	check("time: %.0f -> %.0f s" % [clock, s.clock], s.clock > clock + 30.0)
	if how == "storm":
		await tap("shove")
		await secs(1.0)
		check("let go: they leave", p.grab.stage == "" and (not is_instance_valid(n) or n.led or n.state != Npc.S.DRIVE))
		s.clock = 2.0
		t = 0.0
		while t < 14.0 and not main.session.police.officers().any(func(q: Npc) -> bool: return ro.inside(q.global_position) != ""):
			await secs(0.25)
			t += 0.25
		check("they come in after %.0f s" % t, s.storm and t < 14.0)
		return
	await tap("ask1")
	for i in 44:
		hold.call()
		await secs(0.25)
	check("the road is clear: '%s', %d wanted" % [s.deal, Game.wanted], s.deal == "road" and Game.wanted == 0)
	var door := Vector3(float(ro.r.door) + 0.57, 0.2, Rooms.FRONT + 2.2)
	p.place(door, PI)
	for i in 12:
		hold.call()
		await secs(0.25)
		print("      ", p.global_position, " hp ", p.hp, " knock ", p.knock, " st ", p.grab.stage, " near ", main.session.crowd.npcs.filter(func(q: Variant) -> bool: return is_instance_valid(q) and q.dist_to_player() < 3.0).map(func(q: Npc) -> String: return "%s%d" % [q.role, q.state]))
	check("out in front of all of them: hp %.0f, stage %s" % [p.hp, p.grab.stage], p.hp > 95.0 and p.grab.stage == "keep" and Game.wanted == 0)
	await snap("siege_out")
	p.cam.set_foot_shot(2)
	await secs(0.4)
	await snap("siege_out2")
	await tap("shove")
	await secs(3.0)
	check("a head start: %.0f s, hp %.0f, arrest %.1f" % [s.wait, p.hp, p.arrest], p.grab.stage == "" and p.hp > 95.0 and p.arrest < 0.1 and Game.wanted == 0)
	for i in 80:
		await secs(0.25)
	check("and then they remember: %d wanted" % Game.wanted, not is_instance_valid(Standoff.me) and Game.wanted > 0)


## The same in the street, with somebody who only walked by.
func h_street() -> void:
	await roam_with({"own": true})
	calm()
	var spot := Vector3(-24.0, 0.15, 31.6)
	p.place(spot, 0.0)
	var n := passer(spot + Vector3(0, 0, -1.0), 0.0)
	face(n.global_position)
	await secs(0.3)
	Input.action_press("interact")
	var t := 0.0
	while p.grab.stage != "tie" and t < 5.0:
		await secs(0.1)
		t += 0.1
	Input.action_release("interact")
	await secs(0.2)
	Game.set_wanted(2)
	for i in 2:
		var c: Npc = main.session.crowd.spawn_at(Crowd.COP, "cop", spot + Vector3(-9.0 + i * 2.0, 0, 3.0))
		c.state = Npc.S.PURSUE
	p.cam.yaw = PI * 0.5
	t = 0.0
	while not is_instance_valid(Standoff.me) and t < 10.0:
		p.grab.calm = 9.0
		await secs(0.25)
		t += 0.25
	check("they stop and start talking after %.0f s" % t, is_instance_valid(Standoff.me))
	for i in 16:
		p.grab.calm = 9.0
		await secs(0.25)
	check("nobody hurt: hp %.0f" % p.hp, p.hp > 95.0 and is_instance_valid(Standoff.me.man))
	p.cam.set_foot_shot(2)
	await secs(0.3)
	await snap("street")
	await tap("ask1")
	for i in 44:
		p.grab.calm = 9.0
		await secs(0.25)
	check("the road", is_instance_valid(Standoff.me) and Standoff.me.deal == "road" and Game.wanted == 0)
	await tap("shove")
	await secs(1.0)
	check("a head start", is_instance_valid(Standoff.me) and Standoff.me.wait > 15.0)


# ---------------------------------------------------------------- the cars, close up

func h_cars() -> void:
	await roam_with({"own": true})
	calm()
	var spot := Vector3(-29.0, 0.05, 41.8)
	p.place(spot + Vector3(-7, 0.15, -9.0), 0.0)
	p.visible = false
	main.session.traffic.set_process(false)
	for o: Vehicle in main.session.traffic.cars.duplicate():
		if is_instance_valid(o) and not o.keep and o.global_position.distance_to(spot) < 22.0:
			main.session.traffic.remove(o)
	var list: Array = str(Settings.user_args.get("cars", "sedan,coupe,luxury,muscle,pickup,tow")).split(",")
	var c := Camera3D.new()
	main.add_child(c)
	c.fov = 42
	main.hud.process_mode = Node.PROCESS_MODE_DISABLED
	main.hud.visible = false
	for id: String in list:
		var v: Vehicle = main.session.traffic.spawn(id, Transform3D(Basis(Vector3.UP, PI * 0.5), spot), [Color(0.02, 0.035, 0.09), Color(0.30, 0.012, 0.012), Color(0.30, 0.30, 0.29), Color(0.22, 0.20, 0.16)][list.find(id) % 4], {"age": 0.15})
		v.lights_on = true
		await secs(0.5)
		var t := v.global_transform
		c.make_current()
		for q: Array in [["front", Vector3(-3.4, 1.35, -4.9), Vector3(0, 0.6, -0.9)], ["side", Vector3(-5.6, 1.2, 0.2), Vector3(0, 0.65, 0.0)], ["rear", Vector3(-3.3, 1.45, 5.0), Vector3(0, 0.6, 0.9)], ["close", Vector3(-2.2, 0.95, -3.0), Vector3(-0.6, 0.5, -1.5)]]:
			c.look_at_from_position(t * (q[1] as Vector3), t * (q[2] as Vector3))
			await secs(0.15)
			await snap("%s_%s" % [id, q[0]])
		main.session.traffic.remove(v)
	c.queue_free()


## Updates, against a small server on this computer (.cache/upd_server.py). --how=good|bad|none|old|off
func h_update() -> void:
	var how: String = Settings.user_args.get("how", "good")
	check("3.10 is newer than 3.9.2, and nothing is newer than itself", Updates.newer("3.10.0", "3.9.2") and not Updates.newer("3.3.0", "3.3.0") and not Updates.newer("3.2.9", "3.3.0") and Updates.newer("4.0", "3.9.9"))
	var ms: Menus = main.menus
	ms.title()
	await secs(0.2)
	var u := ms.news
	check("tests never ask by themselves", u.state == Updates.S.IDLE)
	ms.update()
	var t := 0.0
	while u.busy() and t < 20.0:
		await get_tree().create_timer(0.1).timeout
		t += 0.1
	if how != "good" and how != "bad":
		check("%s: '%s'" % [how, u.why], u.state == (Updates.S.NEWEST if how == "old" else Updates.S.FAILED))
		await snap("update_" + how)
		return
	check("found %s, %d bytes" % [u.version, u.size], u.state == Updates.S.FOUND)
	await snap("update_found")
	if Updates.by_hand():
		check("the Linux folder: %s" % u.link.get_file(), u.link.ends_with("DeadHook-Linux-%s.tar.gz" % u.version))
		u.fetch()
		check("nothing is downloaded from in here", u.state == Updates.S.FOUND)
		u.page()
		check("it says where: %s" % u.started, u.started.begins_with("https://github.com/"))
		return
	ms.title()
	await secs(0.2)
	await snap("update_title")
	ms.update()
	u.fetch()
	await get_tree().process_frame
	await snap("update_loading")
	t = 0.0
	while u.busy() and t < 20.0:
		await get_tree().create_timer(0.1).timeout
		t += 0.1
	if how == "bad":
		check("a damaged download is thrown away: '%s'" % u.why, u.state == Updates.S.FAILED and not FileAccess.file_exists(u.file))
		u.install()
		check("and never started", u.started == "")
		return
	check("whole, and ready", u.state == Updates.S.READY and FileAccess.file_exists(u.file))
	await snap("update_ready")
	u.install()
	check("would start %s" % u.started.get_file(), u.started.ends_with("DeadHook-Setup-%s.exe" % u.version))
	DirAccess.remove_absolute(u.file)
	ms.settings(ms.title)
	await secs(0.2)
	await snap("update_settings")


## The locks, close up.
func h_locks() -> void:
	await roam_with({"own": true, "fix": all_fixed()})
	calm()
	main.session.mission.set_physics_process(false)
	p.body.visible = false
	var c := Camera3D.new()
	main.add_child(c)
	c.fov = 50
	c.make_current()
	var side: WalkDoor = main.city.side_door
	var s := signf(side.to_local(side.global_position + Vector3(0, 0, -1)).z)
	check("three locks: %d bars" % side.bars.size(), side.bars.size() == 2 and side.hinge.has_node("locks"))
	var cell: WalkDoor = H.w.doors["cell6"]
	var hall := signf(cell.to_local(Vector3(cell.global_position.x, cell.global_position.y, Warehouse.at(0.0, (Warehouse.CORRIDOR.x + Warehouse.CORRIDOR.y) * 0.5).z)).z)
	for q: Array in [["in", side, Vector3(0.35, 1.5, 1.6 * s), Vector3(0, 1.15, 0)], ["in_near", side, Vector3(0.75, 1.55, 0.6 * s), Vector3(0.45, 1.35, 0)], ["bar", side, Vector3(0.2, 1.05, 0.75 * s), Vector3(0, 0.82, 0)], ["out", side, Vector3(0.5, 1.5, -1.3 * s), Vector3(0.3, 1.2, 0)], ["cell", cell, Vector3(0.3, 1.5, 1.3 * hall), Vector3(0.1, 1.2, 0)], ["cell_near", cell, Vector3(0.5, 1.35, 0.55 * hall), Vector3(0.36, 1.16, 0)], ["hall", cell, Vector3(2.6, 1.6, 0.9 * hall), Vector3(-1.5, 1.5, 0.3 * hall)]]:
		var d: WalkDoor = q[1]
		var at := d.to_global(q[3])
		p.global_position = Vector3(d.to_global(q[2]).x, maxf(0.05, d.global_position.y + 0.05), d.to_global(q[2]).z)
		c.look_at_from_position(d.to_global(q[2]), at)
		await secs(0.4)
		await snap("lock_" + q[0])
	p.place(cell.to_global(Vector3(0, 0.05, 1.0 * hall)), 0.0)
	face(cell.global_position)
	await secs(0.3)
	check("prompt: '%s'" % p.prompt, p.prompt == "Open room 7")
	p.place(side.to_global(Vector3(0, 0.05, 1.6 * s)), 0.0) # it only moves with somebody near
	await secs(0.3)
	side.swing(-s)
	side.stay = 9.0 # held is for raids, and let go of when there is none
	await secs(0.8)
	c.look_at_from_position(side.to_global(Vector3(0.6, 1.6, 2.2 * s)), side.to_global(Vector3(-0.2, 1.1, 0)))
	await secs(0.3)
	print("     bar at %.2f, door %.2f open, %.2f wide" % [side.bars[0].position.x, side.amount, side.wide])
	check("the bars are in", absf(side.bars[0].position.x) > side.wide * 0.5 - 0.12)
	await snap("lock_open")


## Under the garage door while it is still going up, on foot and in a car.
func h_under() -> void:
	await roam_with({"own": true})
	calm()
	var d: RollDoor = Game.world.city.garage_door
	p.place(Vector3(Garage.DOOR.x, 0.1, -9.5), PI)
	await secs(2.0)
	check("shut", d.amount == 0.0 and not d.low.disabled)
	Input.action_press("fwd")
	Input.action_press("sprint")
	var t := 0.0
	var at := -1.0
	var low := 9.0
	var stopped := 0.0
	while p.global_position.z < -2.4 and t < 6.0:
		await get_tree().physics_frame
		t += get_physics_process_delta_time()
		low = minf(low, p.cam.global_position.y)
		if p.global_position.z > -6.0 and p.velocity.length() < 1.0:
			stopped += get_physics_process_delta_time()
		if at < 0.0 and p.global_position.z > -3.8:
			at = d.amount
			await snap("under")
	release()
	check("through with the door at %.2f, held up %.2f s, eyes down to %.2f" % [at, stopped, low], at > 0.0 and at < 0.8 and low < 1.6)
	await secs(1.0)
	check("up again: %.2f" % p.cam.stoop, p.cam.stoop < 0.02)
	d.set_open(false)
	d.set_physics_process(false)
	p.place(Vector3(Garage.DOOR.x, 0.1, -6.0), PI)
	Input.action_press("fwd")
	await secs(1.5)
	release()
	check("a shut one still stops the player at %.2f" % p.global_position.z, p.global_position.z < -3.9)
	d.set_physics_process(true)
	p.place(Vector3(Garage.DOOR.x, 0.1, -25.0), PI)
	await secs(3.0)
	var v: Vehicle = main.session.traffic.spawn("sedan", Transform3D(Basis(Vector3.UP, PI), Vector3(Garage.DOOR.x, 0.1, -17.0)), Color(0.1, 0.1, 0.2), {})
	v.locked = false
	await _get_in(v)
	var hp := v.hp
	Input.action_press("gas")
	t = 0.0
	at = -1.0
	while v.global_position.z < -1.0 and t < 8.0:
		await get_tree().physics_frame
		t += get_physics_process_delta_time()
		if v.speed > 6.5:
			Input.action_release("gas")
		if at < 0.0 and v.global_position.z + v.d.length * 0.5 > -3.8:
			at = d.amount
	release()
	Input.action_press("handbrake")
	await secs(1.0)
	release()
	check("the car as well, with the door at %.2f: hp %.0f of %.0f" % [at, v.hp, hp], v.global_position.z > -1.2 and v.hp > hp - 3.0)


## Giving people back: a cab from their page, all of them from the board, and a buyer in the yard.
func h_home() -> void:
	await roam_with({"own": true})
	calm(200.0)
	for i in 4:
		H.guests.put(await bundle(up(6.0, 19.0), "banker"), i)
	await secs(0.5)
	var g := Hideout.guest_in(0)
	g.fed = 1.0
	var page := {}
	Game.page_opened.connect(func(d: Dictionary) -> void: page.clear(); page.merge(d))
	var row := func(has: String) -> Callable:
		for r: Array in page.rows:
			if has in str(r[0]) and r[1] is Callable:
				return r[1]
		return Callable()
	var n: Npc = H.guests.live[int(g.id)]
	for a: float in [0.0, 1.57, 3.14, 4.71]:
		p.place(n.global_position + Vector3(sin(a), 0.0, cos(a)) * 1.0, 0.0)
		face(n.global_position)
		await secs(0.3)
		if "give them back" in p.prompt:
			break
	check("prompt: '%s'" % p.prompt, "give them back" in p.prompt)
	await tap("shove")
	check("their page: %s" % str(page.get("title", "")), page.get("title", "") == g.name and row.call("cab").is_valid() and row.call("in your yard").is_valid() and row.call("across town").is_valid())
	await snap("home_page")
	var had := Save.cash
	row.call("cab").call()
	check("gone for $%d, %d left, '%s'" % [had - Save.cash, Guests.list().size(), page.sub], had - Save.cash == 40 and Guests.list().size() == 3 and page.title == "The rooms" and Hideout.guest_in(0).is_empty())
	await snap("home_board")
	var g2 := Hideout.guest_in(1)
	H.guests.person_page(g2)
	row.call("in your yard").call()
	check("he comes to the yard for $%d instead of $%d" % [int(Tips.met.pay), Tips.price(g2)], int(Tips.met.pay) < Tips.price(g2) and not Tips.met.ambush)
	main.menus.clear()
	Game.set_mode(Game.Mode.PLAY)
	var m2: Npc = H.guests.live[int(g2.id)]
	H.guests.fetch(g2)
	await secs(1.5)
	var side := Vector3(Garage.SIDE, 0.1, -5.6)
	p.place(side, 0.0)
	await secs(1.2)
	check("he's there", Tips.met.has("man"))
	face((Tips.met.at as Vector3))
	await secs(0.4)
	check("right outside the door: '%s'" % p.prompt, p.prompt.begins_with("Hand "))
	await snap("home_yard")
	had = Save.cash
	await tap("shove")
	await secs(1.0)
	check("paid $%d, and they walk" % (Save.cash - had), Save.cash > had and not m2.tied and Tips.met.is_empty())
	H.guests.board_page()
	row.call("Let people go").call()
	row.call("All 2").call()
	check("everybody home: %d left" % Guests.list().size(), Guests.list().is_empty() and page.title == "The rooms")
	Save.cash = 10
	main.menus.clear()
	Game.set_mode(Game.Mode.PLAY)
	H.guests.put(await bundle(up(6.0, 19.0), "clerk"), 0)
	H.guests.send_home([Hideout.guest_in(0)])
	check("the last $10 will do: %d" % Save.cash, Guests.list().is_empty() and Save.cash == 0)


## The board: puts whoever lies about into the empty rooms, says what each is worth, and lets them go one by one.
func h_board() -> void:
	var fix := all_fixed()
	fix.erase("hand")
	await roam_with({"own": true, "fix": fix})
	calm(600.0)
	var page := {}
	Game.page_opened.connect(func(d: Dictionary) -> void: page.clear(); page.merge(d))
	var row := func(has: String) -> Callable:
		for r: Array in page.rows:
			if has in str(r[0]) and r[1] is Callable:
				return r[1]
		return Callable()
	var v: Vehicle = main.session.traffic.spawn("sedan", Transform3D(Basis.IDENTITY, Garage.bay(3) + Vector3.UP * 0.1), Color(0.1, 0.2, 0.1), {})
	v.locked = false
	v.keep = true
	await secs(1.0)
	var who := []
	for i in 14:
		var n := await bundle(low(-5.0, 6.0 + i * 0.7) if i < 6 else low(-3.0, 11.2))
		if i >= 12:
			p.haul._lay(n, {"node": v, "where": "trunk"}, i - 12)
		elif i >= 6:
			p.haul._lay(n, {"node": Wagon.mine, "where": "back"}, i - 6)
		who.append(n)
	await secs(2.0)
	H.guests.put(who[0], Guests.FLOOR)
	H.guests.board_page()
	print("     %s | %s" % [page.sub, page.rows[0][0]])
	await snap("board_before")
	check("Danny isn't hired: '%s'" % page.rows[0][0], "Hire Danny" in str(page.rows[0][0]))
	H.improve("hand")
	H.guests.board_page()
	check("now he can: '%s'" % page.rows[0][0], "13 of the 14" in str(page.rows[0][0]))
	row.call("Danny puts").call()
	print("     corner: %s" % [Helper.status()])
	main.menus.clear()
	Game.set_mode(Game.Mode.PLAY)
	var least := 9.0
	for i in 1500:
		await secs(0.1)
		if i == 260 and not Helper.me.line.is_empty():
			var lead: Npc = Helper.me.line[0].n
			p.place(lead.global_position - lead.global_basis.z * 3.0 + Vector3.UP * 0.1, 0.0)
			face(lead.global_position + Vector3.UP)
			await secs(0.1)
			await snap("board_walk")
		if not Helper.busy():
			print("     took %.0f s" % (i * 0.1))
			break
	H.guests.board_page()
	check("thirteen in rooms: %s" % page.sub, range(13).all(func(i: int) -> bool: return not Hideout.guest_in(i).is_empty()) and H.guests.loose_ones().size() == 1)
	check("each with a price", page.rows.filter(func(r: Array) -> bool: return "across town" in str(r[0])).size() == 14)
	await snap("board_after")
	main.menus.clear()
	Game.set_mode(Game.Mode.PLAY)
	p.place(up(12.0, 18.9), PI * 0.5)
	await secs(2.0)
	for g: Dictionary in Guests.list():
		var n: Npc = H.guests.live[int(g.id)]
		var uv := Warehouse.uv(n.global_position)
		if not Warehouse.cell(int(g.room)).has_point(uv) or not n.human.visible or n.lies_in != null or n.global_position.y < 4.0:
			check("room %d: %s %.1f" % [int(g.room) + 1, uv, n.global_position.y], false)
	var in_ := Hideout.guest_in(6)
	var c := Warehouse.cell(6).get_center()
	p.place(up(c.x, c.y + 1.2), PI)
	face(H.guests.live[int(in_.id)].global_position)
	await secs(0.5)
	await snap("board_room")
	check("nobody left on the wagon: %d, in the trunk: %d" % [Wagon.mine.load_(), p.haul._aboard(v, "trunk").size()], Wagon.mine.load_() + p.haul._aboard(v, "trunk").size() == 1)
	H.guests.free_page()
	await snap("board_free")
	var first: String = Guests.list()[0].name
	row.call(first).call()
	check("one home, the page stays: %s" % page.sub, page.title == "Let people go" and Guests.list().size() == 12)
	H.guests.board_page()
	row.call("Danny puts").call()
	main.menus.clear()
	Game.set_mode(Game.Mode.PLAY)
	p.place(Vector3(-300, 0.2, 36), 0.0)
	await secs(52.0)
	check("the last one gets that room, with me far away", Guests.list().size() == 13 and H.guests.loose_ones().is_empty())


## Every vehicle there is fits through the big door and is kept in a space, the longest ones driven in for real.
func h_long() -> void:
	await roam_with({})
	calm(200.0)
	var no := []
	Mat.car("paint", "sedan")
	for kind: String in Mat.car_data:
		var v: Vehicle = main.session.traffic.spawn(kind, Transform3D(Basis.IDENTITY, Vector3(400, 0.2, 400)), Color(0.2, 0.2, 0.2), {})
		if H.m.garage.refuses(v) != "":
			no.append(kind)
		var top := 0.0
		for c in v.get_children():
			if c is CollisionShape3D and c.shape is BoxShape3D:
				top = maxf(top, c.position.y + c.shape.size.y * 0.5)
		if top > Garage.TALL - 0.04 or v.d.half_width > 1.9:
			no.append("%s %.2f" % [kind, top])
		main.session.traffic.remove(v)
	check("nothing is refused or too tall: %s" % [no], no.is_empty())
	for kind: String in str(Settings.user_args.get("cars", "citybus,limo,freight,boxtruck")).split(","):
		var i: int = {"citybus": 4, "freight": 4, "boxtruck": 4, "garbage": 4, "limo": 5}[kind]
		var v: Vehicle = main.session.traffic.spawn(kind, Transform3D(Basis(Vector3.UP, PI), Vector3(Garage.DOOR.x, 0.2, -13.0)), Color(0.35, 0.3, 0.1), {})
		v.locked = false
		await _get_in(v)
		Game.world.city.garage_door.set_open(true)
		var had := Save.garage.size()
		var to := Garage.bay(i)
		var hp := v.hp
		for go in 900: # drives itself in
			if v.global_position.z > to.z + 3.3 - v.d.length * 0.5:
				break
			var want := clampf((to.x - v.global_position.x) * 0.22, -0.6, 0.6) if v.global_position.z > -2.0 else 0.0
			var ahead := -v.global_basis.z
			var turn := Vector3(want, 0, 1).normalized().signed_angle_to(ahead, Vector3.UP)
			_hold("gas", v.speed < 4.0)
			_hold("left", turn < -0.03)
			_hold("right", turn > 0.03)
			await get_tree().physics_frame
		for a: String in ["gas", "left", "right"]:
			_hold(a, false)
		await press("handbrake", 1.6)
		print("     %s stands at %s, %.0f of %.0f" % [kind, v.global_position.snapped(Vector3.ONE * 0.1), v.hp, hp])
		await snap("long_" + kind)
		await _afoot(Vector3(34.0, 0.1, 13.0) if kind != "limo" else Vector3(12.0, 0.1, 6.0))
		face(v.global_position)
		await secs(1.0)
		check("%s kept in space %d" % [kind, Garage.bay_of(v.global_position, v.d.length) + 1], Save.garage.size() == had + 1 and v.has_meta("slot") and Garage.bay_of(v.global_position, v.d.length) == i)
		await snap("long_" + kind + "_foot")
		if kind != "limo":
			Garage.gone(v)
			main.session.traffic.remove(v)
		await secs(0.4)


func _hold(a: String, on: bool) -> void:
	if on:
		Input.action_press(a)
	else:
		Input.action_release(a)


## Buys everything there is in every store, and sees that it does what it says.
func h_goods() -> void:
	await roam_with({"own": true, "fix": all_fixed()})
	calm(200.0)
	var rooms: Rooms = Game.world.city.rooms
	var page := {}
	Game.page_opened.connect(func(d: Dictionary) -> void: page.clear(); page.merge(d))
	Save.cash = 90000
	var all := 0
	var sold := {}
	for id: String in ["_page_diner", "_page_road", "_page_bar", "_page_pawn", "_page_swing", "_page_truck", "_page_house", "_page_clothes", "_page_wear", "_page_guns", "_page_machine"]:
		rooms.call(id)
		await secs(0.05)
		var n := 0
		var had := {}
		for go in 60:
			Goods.own().pocket = {}
			rooms.call(id)
			var row: Array = []
			for r: Array in page.rows:
				var key := str(r[0]).get_slice("$", 0)
				if r[1] is Callable and "$" in str(r[0]) and not had.has(key):
					row = r
					had[key] = true
					break
			if row.is_empty():
				break
			var cash := Save.cash
			var price := str(row[0]).split("$")[1].get_slice(" ", 0).replace(",", "").to_int() if "$" in row[0] else 0
			p.hp = 40.0
			row[1].call()
			if cash - Save.cash != price:
				check("%s costs what it says, took %d" % [row[0], cash - Save.cash], false)
			n += 1
			sold[key_of(row[0])] = true
		all += n
		print("     %s: %d things" % [id, n])
		main.menus.clear()
		Game.set_mode(Game.Mode.PLAY)
	check("%d things for sale, %d different" % [all, sold.size()], sold.size() >= 90)
	check("everything to keep is kept: %d" % Goods.own().kit.size(), Goods.own().kit.size() == Goods.KIT.size() + Goods.TRUCK.size() + Goods.HOUSE.size())
	check("all the clothes and weapons", Hideout.data().clothes.size() == Closet.sold().size() and Hideout.data().arms.size() == Arms.LIST.size())
	# the pockets
	Goods.own().pocket = {"aid": 1, "thermos": 2, "aspirin": 1}
	p.place(Vector3(-20.0, 0.15, 32.0), PI * 0.5)
	await secs(0.5)
	p.hp = 25.0
	await tap("pocket")
	await secs(0.2)
	check("G opens the pockets: %s, %s" % [page.title, page.sub], page.title == "Pockets" and Game.mode == Game.Mode.PAUSE and page.rows.size() == 4)
	page.rows[0][1].call()
	check("the kit helps: %.0f, %d left" % [p.hp, Goods.count()], p.hp > 94.0 and Goods.count() == 3)
	Goods.use("thermos")
	Goods.use("aspirin")
	check("coffee %.0f s, aspirin %.0f s" % [p.breath, p.numb], p.breath > 170.0 and p.numb > 50.0)
	main.menus._resume()
	await secs(0.4)
	check("and playing again", Game.playing())
	var hp := p.hp
	p.numb = 0.0
	p.hurt(20.0)
	check("a blow of 20 takes %.1f" % (hp - p.hp), absf(hp - p.hp - 14.4) < 0.1)
	check("shots to carry: %d" % Arms.most(), Arms.most() == Arms.BELT)
	Arms.give("pump")
	Save.cash = 9000
	Arms.own().shots = {}
	Arms.own().stock = {}
	for i in 3: # the row with fifty, pressed three times
		var row: Array = Arms.for_sale(["pump"], func() -> void: pass)[2]
		row[1].call()
	check("150 bought: %d on him, %d at home, $%d left" % [Arms.shots(), int(Arms.own().stock.pump), Save.cash], Arms.shots() == 120 and int(Arms.own().stock.pump) == 30 and Save.cash == 9000 - 150 * int(Arms.LIST.pump.shot))
	main.menus._resume()
	await tap("lights")
	check("flashlight on", p.torch != null and p.torch.visible)
	await tap("lights")
	check("and off", not p.torch.visible)
	# each new weapon in the hand, and a blow with it
	for id: String in Arms.LIST:
		if Arms.LIST[id].has("like"):
			p.stamina = 1.0
			p.draw(id)
			await secs(0.5)
			await tap("punch")
			await secs(0.1)
			check("%s: %s" % [id, p.blow], p.blow == Arms.form(id) and p.body.bar != null)
			await secs(0.9)
	p.draw("")
	check("the junk is on the truck", main.session.traffic.tow.has_node("junk"))
	check("a hot dog from the cart", page_of_cart(page))
	main.menus.clear()
	Game.set_mode(Game.Mode.PLAY)


static func key_of(s: String) -> String:
	return s.get_slice("$", 0)


func page_of_cart(page: Dictionary) -> bool:
	main.session.mission.jobs._cart()
	return page.title == "Hot food" and page.rows.size() == 6 and page.rows[0][1] is Callable


## The list in the garage stays where it was after a repair, and so does a store's.
func h_list() -> void:
	await roam_with({"own": true})
	calm(200.0)
	Save.cash = 90000
	var tr: Traffic = main.session.traffic
	for i in 12:
		var v := tr.spawn("sedan", Transform3D(Basis(Vector3.UP, Garage.bay_yaw(i)), Garage.bay(i) + Vector3.UP * 0.1), Color(0.2, 0.05, 0.05), {})
		v.hp = 60.0
		var e := {"out": false}
		Garage._write(e, v)
		Save.garage.append(e)
		v.set_meta("slot", e)
		v.keep = true
	main.menus.garage()
	await secs(0.3)
	var s: ScrollContainer = main.menus.page.find_children("*", "ScrollContainer", true, false)[0]
	s.scroll_vertical = 100000
	await secs(0.1)
	var at := s.scroll_vertical
	var fix: Array = main.menus.page.find_children("*", "Button", true, false).filter(func(b: Button) -> bool: return b.text.begins_with("Repair"))
	var one: Button = fix[-3]
	one.grab_focus()
	await secs(0.1)
	at = s.scroll_vertical
	one.pressed.emit()
	await secs(0.3)
	s = main.menus.page.find_children("*", "ScrollContainer", true, false)[0]
	var on := get_viewport().gui_get_focus_owner() as Button
	check("%d repairs, from %d to %d, now on '%s'" % [fix.size(), at, s.scroll_vertical, on.text if on else "nothing"], at > 100 and absi(s.scroll_vertical - at) < 4 and on.text.begins_with("Repair") and s.modulate.a == 1.0)
	await snap("list")
	Game.world.city.rooms._page_clothes()
	await secs(0.3)
	s = main.menus.page.find_children("*", "ScrollContainer", true, false)[0]
	var rows: Array = s.find_children("*", "Button", true, false)
	(rows[14] as Button).grab_focus()
	await secs(0.2)
	at = s.scroll_vertical
	(rows[14] as Button).pressed.emit()
	await secs(0.3)
	s = main.menus.page.find_children("*", "ScrollContainer", true, false)[0]
	check("the clothes stay too: %d to %d" % [at, s.scroll_vertical], at > 0 and absi(s.scroll_vertical - at) < 60)
	await snap("clothes")


func h_goods_look() -> void:
	await roam_with({"own": true, "fix": all_fixed(), "arms": Arms.LIST.keys(), "kit": Goods.KIT.keys() + Goods.TRUCK.keys() + Goods.HOUSE.keys()})
	calm(200.0)
	main.hud.hide()
	var cam := Camera3D.new()
	main.add_child(cam)
	cam.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	cam.fov = 70.0
	p.body.visible = false
	for q: Array in [["lounge", Vector2(4.2, 1.6), Vector2(6.4, 4.5)], ["hall", Vector2(8.4, 10.6), Vector2(8.0, 13.2)], ["hall2", Vector2(11.4, 10.6), Vector2(11.5, 13.3)], ["pool", Vector2(17.6, 10.5), Vector2(17.9, 13.3)], ["office", Vector2(4.3, 6.0), Vector2(7.2, 9.3)], ["bed", Vector2(23.4, 3.8), Vector2(22.9, 0.6)], ["rack", Vector2(17.4, 8.6), Vector2(17.6, 5.2)]]:
		p.place(Warehouse.at(q[1].x, q[1].y, Warehouse.HIGH + 0.05), 0.0)
		cam.make_current()
		cam.look_at_from_position(Warehouse.at(q[1].x, q[1].y, Warehouse.HIGH + 1.65), Warehouse.at(q[2].x, q[2].y, Warehouse.HIGH + 1.2))
		await secs(0.7)
		await snap("g_" + str(q[0]))
	var t: Vehicle = main.session.traffic.tow
	p.place(t.to_global(Vector3(-4.0, 0.1, 0.0)), 0.0)
	cam.look_at_from_position(t.to_global(Vector3(-3.6, 1.7, -5.0)), t.to_global(Vector3(0, 1.1, -0.6)))
	await secs(0.7)
	await snap("g_truck")
	cam.look_at_from_position(t.to_global(Vector3(-0.3, 1.80, -0.55)), t.to_global(Vector3(0.12, 1.66, -1.5)))
	await secs(0.4)
	await snap("g_dash")
	p.body.visible = true
	p.place(Vector3(-20.0, 0.15, 32.0), PI * 0.5)
	p.torch = Goods.Torch.new(p)
	p.add_child(p.torch)
	p.torch.flip()
	for id: String in ["pan", "wrench", "club", "shovel"]:
		p.draw(id)
		p.cam.set_foot_shot(1 if id in ["pan", "club"] else 2)
		p.cam.make_current() if p.cam is Camera3D else null
		await secs(1.0)
		await snap("g_" + id)


func h_goods_more() -> void:
	await roam_with({"own": true, "fix": all_fixed(), "kit": Goods.KIT.keys() + Goods.HOUSE.keys()})
	calm(200.0)
	p.place(up(19.0, 11.9), 0.0)
	face(up(19.35, 13.3) + Vector3.UP * 1.9)
	await secs(6.0)
	await snap("neon")
	p.place(Vector3(0.0, 0.15, 6.0), 0.0)
	await secs(0.6)
	await snap("dark")
	await tap("lights")
	await secs(0.4)
	await snap("torch")
	Goods.own().pocket = {"aid": 1, "thermos": 2, "sub": 1}
	Goods.page()
	await secs(0.3)
	await snap("pockets")
	Game.world.city.rooms._page_pawn()
	await secs(0.3)
	await snap("pawn")
	main.menus._resume()
	p.place(Vector3(-20.0, 0.15, 32.0), PI * 0.5)
	p.cam.set_foot_shot(2)
	p.torch.visible = false
	for q: String in ["navy", "bomber2", "dock", "brown2", "camel", "crew", "moss"]:
		Closet.dress(p, true)
		Hideout.data().wear = q
		Closet.dress(p, true)
		await secs(0.6)
		await snap("w_" + q)


## How high everything reaches at the door: on its own wheels, and hanging from the tow truck by either end.
func h_tall() -> void:
	await roam_with({})
	calm(200.0)
	var tr: Traffic = main.session.traffic
	var door := Game.world.city.garage_door
	door.set_open(true)
	var free := door.high * 0.995
	var t := tr.tow
	var worst := 0.0
	var no := []
	for kind: String in Mat.car_data:
		if kind == "tow":
			continue
		for s: float in [-1.0, 1.0]:
			t.global_transform = Transform3D(Basis.IDENTITY, Vector3(18.0, 0.05, -22.0))
			t.linear_velocity = Vector3.ZERO
			var v := tr.spawn(kind, Transform3D(Basis.IDENTITY, Vector3(18.0, 0.1, -10.0)), Color(0.2, 0.2, 0.2), {})
			t.hitch.attach(v, s, true)
			for i in 6:
				await get_tree().physics_frame
			var top := _top(v)
			worst = maxf(worst, top)
			if top > free - 0.05:
				no.append("%s %.2f" % [kind, top])
			t.hitch.load = null
			t.hitch.state = TowHitch.S.REST
			tr.remove(v)
			await get_tree().physics_frame
	check("everything clears %.2f m on the hook, the tallest at %.2f: %s" % [free, worst, no], no.is_empty())
	# through it for real, quickly, with the truck's bounce, and hanging from the tow truck
	for how: String in ["alone", "hooked"]:
		var from := Vector3(Garage.DOOR.x, 0.1, -19.0)
		var v := tr.spawn("freight", Transform3D(Basis(Vector3.UP, PI), from + (Vector3(0, 0, -9.5) if how == "hooked" else Vector3.ZERO)), Color(0.2, 0.2, 0.3), {})
		v.stolen = true
		var drives: Vehicle = v
		if how == "hooked":
			drives = t
			t.global_transform = Transform3D(Basis(Vector3.UP, PI), from + Vector3(0, 0, 1.0))
			t.linear_velocity = Vector3.ZERO
			t.hitch.attach(v, -1.0, true)
		var hp := v.hp
		var most := 0.0
		for i in 400:
			door.set_open(true)
			drives.freeze = false
			drives.idle_frames = 0
			drives.linear_velocity = Vector3(0, drives.linear_velocity.y, 7.0)
			await get_tree().physics_frame
			if absf(v.global_position.z + 4.0) < 5.5:
				most = maxf(most, _top(v))
			if drives.global_position.z > 11.0:
				break
		check("freight truck %s: inside at z %.1f, top %.2f, %.0f of %.0f" % [how, drives.global_position.z, most, v.hp, hp], drives.global_position.z > 10.5 and v.hp > hp - 1.0)
		await snap("tall_" + how)
		if how == "hooked":
			t.hitch.release()
		tr.remove(v)


static func _top(v: Vehicle) -> float:
	var top := 0.0
	for c in v.get_children():
		if c is CollisionShape3D and c.shape is BoxShape3D:
			var h: Vector3 = c.shape.size * 0.5
			for i in 8:
				top = maxf(top, (v.global_transform * (c.position + h * Vector3(1 if i & 1 else -1, 1 if i & 2 else -1, 1 if i & 4 else -1))).y)
	return top


func h_tall_look() -> void:
	await roam_with({"own": true})
	calm(200.0)
	var tr: Traffic = main.session.traffic
	var v := tr.spawn("freight", Transform3D(Basis(Vector3.UP, PI), Vector3(Garage.DOOR.x, 0.1, -9.0)), Color(0.3, 0.06, 0.05), {})
	v.hold()
	Game.world.city.garage_door.set_open(true)
	for q: Array in [[Vector3(26.5, 0.1, -17.0), Vector3(21.0, 2.6, -4.0)], [Vector3(16.0, 0.1, 8.0), Vector3(21.0, 3.2, -4.0)], [Vector3(34.0, 0.1, 18.0), Vector3(22.0, 3.6, 4.0)]]:
		p.place(q[0], 0.0)
		face(q[1])
		Garage.gone(v)
		for i in 10:
			Game.world.city.garage_door.set_open(true)
			await secs(0.1)
		await snap("tall")


## The wagon in the passage upstairs: in, past it and back the way it came, and into a room's door and out.
func h_narrow() -> void:
	await roam_with({"own": true, "fix": all_fixed()})
	main.session.police.set_physics_process(false)
	var w := Wagon.mine
	w.global_transform = Transform3D(Basis(Vector3.UP, -PI * 0.5), up(6.0, 18.9))
	for i in 5:
		var n := await bundle(up(3.5, 18.9))
		p.haul._lay(n, {"node": w, "where": "back"}, i)
		await secs(0.2)
	print("     %d on it, '%s'" % [w.load_(), p.prompt])
	for start: float in [7.9, 4.1]:
		w.held = false
		w.global_transform = Transform3D(Basis(Vector3.UP, -PI * 0.5), up(6.0, 18.9))
		w.front = -1.0
		p.place(up(start, 18.9), 0.0)
		face(w.global_position)
		await secs(0.4)
		print("     at %.1f: '%s'" % [start, p.prompt])
		await tap("shove" if "from this end" in p.prompt else "interact")
		await secs(0.2)
		check("in hand from %.1f" % start, w.held)
		var t := Time.get_ticks_msec()
		for q: Vector2 in [Vector2(15.0, 18.9), Vector2(3.0, 18.9), Vector2(20.0, 18.9), Vector2(26.9, 18.6), Vector2(26.9, 14.0), Vector2(26.8, 11.6), Vector2(26.9, 17.5), Vector2(25.5, 18.9), Vector2(10.0, 18.9)]:
			var ok := await walk_to(Warehouse.at(q.x, q.y), 12.0, 0.7)
			var gap := w.global_position.distance_to(p.global_position)
			check("to %s: wagon at %s, %.1f off" % [q, Warehouse.uv(w.global_position).snapped(Vector2.ONE * 0.1), gap], ok and w.held and gap < 2.5)
	await snap("narrow")


func h_front() -> void:
	await roam_with({"own": true})
	calm(60.0)
	for on: bool in [false, true]:
		p.place(Vector3(18.5, 0.1, -12.5), 0.0)
		face(Vector3(21.0, 2.6, -4.0))
		Game.world.city.garage_door.set_open(on)
		Game.world.city.garage_door.set_physics_process(false)
		await secs(0.6)
		await snap("front_%s" % on)
	p.place(Vector3(19.0, 0.1, 6.0), 0.0)
	face(Vector3(21.0, 2.4, -4.0))
	await secs(0.6)
	await snap("front_in")


## The office with the camera pictures on, and with the back to them.
func h_fps_office() -> void:
	await roam_with({"own": true, "fix": all_fixed()})
	for q: Array in [["office, screens on", Vector2(1.0, 5.6)], ["office, looking away", Vector2(7.6, 8.0)]]:
		p.place(up(Cameras.STAND.x, Cameras.STAND.y), 0.0)
		face(up((q[1] as Vector2).x, (q[1] as Vector2).y) + Vector3.UP * 1.4)
		await secs(2.5)
		print("     '%s'" % p.prompt)
		measure(true)
		await secs(3.5)
		measure(false, q[0])


## How steady a weapon sits in the view, in first person: standing, walking, running, turning. Jumps from picture to picture, in millimeters.
func h_steady() -> void:
	var all: Array = str(Settings.user_args.get("arms", "crowbar,revolver,pump,bat,chain,knuckles")).split(",")
	await roam_with({"own": true, "arms": Arms.LIST.keys(), "carry": Arms.LIST.keys(), "shots": {"revolver": 10, "pump": 10, "beanbag": 10}})
	calm(300.0)
	main.session.police.set_physics_process(false)
	main.session.mission.set_physics_process(false)
	p.cam.foot_shot = 1
	Engine.max_fps = 60
	for id: String in all:
		p.draw(id)
		await secs(0.8)
		var words := ""
		for how: String in ["stand", "walk", "run", "turn"]:
			p.place(Vector3(-60.0, 0.15, 33.0), -PI * 0.5)
			for a: String in ["fwd", "sprint"]:
				_hold(a, a == "fwd" and how != "stand" or a == "sprint" and how == "run")
			await secs(0.7)
			var was := []
			var jumps := []
			var least := Vector3.INF
			var most := -Vector3.INF
			for i in 90:
				if how == "turn":
					p.cam.turn(Vector2(0.012 * sin(i * 0.15), 0.0))
				await get_tree().process_frame # the last picture, before anything moves for the next one
				if p.body.bar == null:
					break
				var at := p.cam.global_transform.affine_inverse() * p.body.bar.global_position
				least = least.min(at)
				most = most.max(at)
				was.append(at)
				if was.size() > 2: # what isn't smooth movement
					jumps.append((was[-1] - was[-2] * 2.0 + was[-3]).length() * 1000.0)
			if how == "walk":
				await snap("steady_" + id)
			for a: String in ["fwd", "sprint"]:
				_hold(a, false)
			jumps.sort()
			if not jumps.is_empty():
				words += "  %s: %.1f mm, worst %.1f, range %.0f" % [how, jumps[jumps.size() / 2], jumps[-1], (most - least).length() * 1000.0]
		print("STEADY %s%s" % [id, words])



## Danny: hired by talking to him, told who goes, and he brings them down. From rooms and the floor, with nobody near, and called off halfway.
func h_danny() -> void:
	var how := str(Settings.user_args.get("how", "all"))
	await roam_with({"own": true}, 9000)
	calm(300.0)
	main.session.police.set_physics_process(false)
	var page := {}
	Game.page_opened.connect(func(d: Dictionary) -> void: page.clear(); page.merge(d))
	var row := func(has: String) -> Callable:
		for r: Array in page.rows:
			if has in str(r[0]) and r[1] is Callable:
				return r[1]
		return Callable()
	var top := func() -> String: # the line that sends him
		for r: Array in page.rows:
			if "Bring down" in str(r[0]):
				return str(r[0])
		return ""
	var who := []
	for i in 5:
		var n := await bundle(up(6.0, 19.0) if i < 4 else low(6.0, 9.0), "banker" if i < 2 else "clerk")
		if i < 4:
			H.guests.put(n, [2, 7, 0, 12][i])
		who.append(n)
	var danny := Helper.me.man
	p.place(danny.global_position + Vector3(-0.4, 0.05, 1.6), 0.0)
	face(danny.global_position + Vector3.UP * 1.4)
	await secs(0.4)
	check("before: '%s'" % p.prompt, p.prompt.begins_with("Hire Danny"))
	await tap("interact")
	await secs(0.3)
	check("hired for $%d: '%s'" % [9000 - Save.cash, p.prompt], Helper.hired() and p.prompt == "Talk to Danny")
	await tap("interact")
	await secs(0.2)
	var names: Array = who.map(func(n: Npc) -> String: return Folks.file(n).name)
	check("everybody on his list, both prices", page.title == "Danny" and names.all(func(q: String) -> bool: return page.rows.any(func(r: Array) -> bool: return q in str(r[0]) and "in the yard" in str(r[0]) and "if you drive" in str(r[0]))))
	row.call(names[0]).call()
	row.call(names[3]).call()
	row.call(names[3]).call()
	check("one picked: '%s'" % top.call(), "1 person" in top.call())
	row.call(names[3]).call()
	row.call(names[4]).call()
	await secs(0.3)
	await snap("danny_page")
	var files: Array = [0, 3, 4].map(func(i: int) -> Dictionary: return Folks.file(who[i]))
	var sum := 0
	for g: Dictionary in files:
		sum += Tips.price(g, true)
	check("three picked: '%s'" % top.call(), "3 people for $%s" % Style.money(sum) in top.call())
	row.call("Drive somebody").call()
	row.call(names[1]).call()
	check("one to drive out besides", int(Tips.met.g.id) == int(Folks.file(who[1]).id) and not Tips.met.get("yard", false))
	Helper.me.page()
	var had := Save.cash
	row.call("Bring down").call()
	print("     corner: %s" % [Helper.status()])
	check("the corner says both", Helper.status().size() == 2 and "3 people" in Helper.status()[0])
	main.menus.clear()
	Game.set_mode(Game.Mode.PLAY)
	p.place(Vector3(18.5, 0.1, -9.0) if how != "away" else Vector3(-300, 0.2, 36), 0.0)
	if how == "away":
		await secs(50.0)
		check("done without me: $%d" % (Save.cash - had), Save.cash == had + sum and Guests.list().size() == 2 and not Helper.busy())
		return
	var stage := "-"
	var near_ := 9.0
	for i in 1100:
		await secs(0.1)
		var line: Array = Helper.me.line
		if stage != Helper.me.stage:
			stage = Helper.me.stage
			print("     %.0f s: '%s', he is at %s" % [i * 0.1, stage, danny.global_position.snapped(Vector3.ONE * 0.1)])
		for a in line.size():
			for b in a:
				near_ = minf(near_, (line[a].n as Npc).global_position.distance_to(line[b].n.global_position))
		if how == "off" and not line.is_empty() and line[0].n.global_position.y < 2.0:
			Helper.me.stop()
			await secs(1.0)
			check("put back: %d in rooms" % Guests.list().size(), Guests.list().size() == 5 and not Helper.busy())
			await secs(34.0)
			check("he is back at his post", danny.global_position.distance_to(Helper.POST) < 1.0)
			return
		if not Helper.busy():
			break
	check("paid $%d" % (Save.cash - had), Save.cash == had + sum)
	check("two left, one of them for me to drive", Guests.list().size() == 2 and Tips.met.has("g"))
	check("the three walk free, never closer than %.1f m" % near_, near_ > 0.6 and [0, 3, 4].all(func(i: int) -> bool: return not is_instance_valid(who[i]) or not who[i].tied))
	await secs(14.0)
	check("back at his post", danny.global_position.distance_to(Helper.POST) < 1.0 and Helper.me.stage == "")


## Doors shut again: after an arrest during a raid, with somebody carried off from the doorway, and with a truck parked near the big one.
func h_shut() -> void:
	await roam_with({"own": true})
	calm(200.0)
	main.session.police.set_physics_process(false)
	var side: WalkDoor = Game.world.city.side_door
	var big: RollDoor = Game.world.city.garage_door
	H.guests.raid = 1.0
	side.swing(1.0)
	side.held = true
	await secs(0.3)
	check("held open in a raid", side.open)
	H.guests.raid = 0.0
	await secs(4.0)
	check("shut after it", not side.open and side.amount == 0.0)
	var n := await bundle(Vector3(Garage.SIDE, 0.1, -3.9))
	side.swing(1.0)
	await secs(3.0)
	check("somebody lies in it: open", side.open)
	p.place(Vector3(Garage.SIDE, 0.1, -7.0), 0.0)
	p.haul.pick(n)
	await secs(4.0)
	check("carried off: shut", not side.open)
	p.haul.drop()
	var v: Vehicle = main.session.traffic.spawn("boxtruck", Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(20.0, 0.1, -7.4)), Color(0.1, 0.1, 0.1), {})
	big.set_open(true)
	p.place(Vector3(8.0, 0.1, -14.0), 0.0)
	await secs(4.0)
	check("a truck beside the big door: shut", big.amount == 0.0)
	main.session._move_car(v, Transform3D(Basis.IDENTITY, Vector3(20.6, 0.1, -5.0))) if main.session.has_method("_move_car") else main.session.mission._move_car(v, Transform3D(Basis.IDENTITY, Vector3(20.6, 0.1, -5.0)))
	big.set_open(true)
	await secs(4.0)
	check("a truck under it: stays up", big.amount == 1.0)


## Which doors stand open in a save some seconds after coming home, with nobody near them. Run with --savefile=<copy>.
func h_ajar() -> void:
	assert(Settings.user_args.has("savefile"), "h_ajar needs --savefile=<a copy of a save>")
	hardy = false
	Save.fetch()
	await _free_roam()
	H = main.session.mission.house
	calm(200.0)
	main.session.police.set_physics_process(false)
	p.place(Vector3(14.0, 0.1, -14.0), 0.0)
	await secs(8.0)
	var open := []
	for d in WalkDoor.all:
		if d.open:
			open.append("%s held=%s" % [d.global_position.snapped(Vector3.ONE * 0.1), d.held])
	print("     big door %.2f, side door open=%s, other open: %s" % [Game.world.city.garage_door.amount, Game.world.city.side_door.open, open])
	check("big door shut", Game.world.city.garage_door.amount == 0.0)
	check("no door stands open", open.is_empty())


## All four officers down: at the door, inside, or one after the other with the last one still fighting when the rooms would be opened.
func h_beaten() -> void:
	var how := str(Settings.user_args.get("how", "door"))
	await roam_with({"own": true, "trouble": 0.96}, 9000)
	main.session.police.set_physics_process(false)
	for i in 3:
		var n := await bundle(up(12.0, 18.9))
		H.guests.put(n, i)
	p.place(low(14.5, 5.0), 0.0)
	await secs(0.5)
	H.guests.start_raid()
	await secs(3.0)
	var four: Array = H.guests.squad.duplicate()
	check("four at the door", four.size() == 4)
	if how != "door":
		while H.guests.raid < 18.0:
			await secs(0.2)
			p.hp = 100.0
			p.arrest = 0.0
	for i in 3:
		four[i].go_limp(200.0)
	await secs(0.5)
	check("three down: the raid goes on", H.guests.raid > 0.0)
	if how == "late":
		four[3].led = false
		four[3].state = Npc.S.PURSUE
		while H.guests.raid > 0.0 and H.guests.raid < 40.0:
			Game.set_wanted(2)
			await secs(0.2)
			p.hp = 100.0
			p.arrest = 0.0
			p.place(four[3].global_position + Vector3(0, 0.1, 3.0), 0.0)
		check("nobody freed while the last one fights: %.0f s" % H.guests.raid, Guests.list().size() == 3 and H.guests.raid >= 40.0)
	if how == "three": # one is enough
		p.place(low(-4.0, 8.0), 0.0)
		Game.set_wanted(0)
		print("     the last one: state %d, wanted %d" % [four[3].state, Game.wanted])
		await secs(26.0)
		check("one left standing frees them", Guests.list().is_empty())
		return
	four[3].go_limp(200.0)
	await secs(1.0)
	check("over, and all three still here", H.guests.raid == 0.0 and Guests.list().size() == 3)
	await secs(40.0)
	check("it stays that way, trouble %.2f, door shut" % float(Hideout.data().trouble), H.guests.raid == 0.0 and Guests.list().size() == 3 and float(Hideout.data().trouble) < 0.7 and not Game.world.city.side_door.held)
	check("nobody was counted as freed", int(Game.stats.get("raids", 0)) == 0)


## Danny rides along: asked at his post, out to the car, and two people down in the street: one hit by the car, one with the crowbar.
func h_along() -> void:
	var how := str(Settings.user_args.get("how", "sedan"))
	await roam_with({"own": true, "fix": {"hand": 1}}, 9000)
	calm(600.0)
	main.session.police.set_physics_process(false)
	var page := {}
	Game.page_opened.connect(func(d: Dictionary) -> void: page.clear(); page.merge(d))
	var danny := Helper.me.man
	var side: Sidekick = Helper.me.side
	p.place(danny.global_position + Vector3(-0.4, 0.05, 1.6), 0.0)
	face(danny.global_position + Vector3.UP * 1.4)
	await secs(0.4)
	await tap("interact")
	await secs(0.2)
	for r: Array in page.rows:
		if "Come with me" in str(r[0]):
			r[1].call()
	main.menus.clear()
	Game.set_mode(Game.Mode.PLAY)
	check("he comes along", side.out)
	p.place(Vector3(24.7, 0.1, -8.5), 0.0) # out in the yard
	await secs(5.0)
	check("he has followed outside: %.1f m" % danny.dist_to_player(), danny.dist_to_player() < 4.5 and danny.global_position.z < -4.0)
	var kind: String = {"truck": "tow", "pickup": "pickup", "full": "wedge"}.get(how, "sedan")
	var v: Vehicle = main.session.traffic.tow if kind == "tow" else main.session.traffic.spawn(kind, Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(20.0, 0.05, -34.6)), Color(0.12, 0.1, 0.2), {})
	if kind == "tow":
		main.session.mission._move_car(v, Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(20.0, 0.3, -34.6)))
	v.locked = false
	for q: Vector2 in [Vector2(20.0, -14.0), Vector2(18.0, -22.0), Vector2(18.0, -28.0), Vector2(19.0, -31.6)]: # the way a player walks
		while Vector2(p.global_position.x, p.global_position.z).distance_to(q) > 0.3:
			var to := Vector2(p.global_position.x, p.global_position.z).move_toward(q, 0.45)
			p.place(Vector3(to.x, 0.1, to.y), PI)
			await secs(0.1)
	await _get_in(v)
	await secs(0.5)
	check("in the car", p.car == v)
	for i in 80:
		await secs(0.1)
		if danny.state == Npc.S.DRIVE:
			break
	check("he sits beside me: seat %.0f" % danny.seat, danny.state == Npc.S.DRIVE and danny.car == v and danny.seat == 1.0)
	await snap("along_ride")
	# two people down in the street, a few metres off
	var count := 7 if how == "full" else 2
	var down: Array = []
	for i in count:
		var n := somebody(v.global_position + Vector3(-5.0 - i * 1.4, 0.1, 2.0), 0.0)
		n.keep = false
		down.append(n)
		await secs(0.1)
		if i == 0:
			v.linear_velocity = Vector3(-6, 0, 0)
			n.hit_by_car(v)
			v.linear_velocity = Vector3.ZERO
		else:
			n.take_hit(300.0, n.global_position + Vector3(1, 0, 0), false, true, true, "bar")
	var stranger := somebody(v.global_position + Vector3(6.0, 0.1, 3.0))
	await secs(0.1)
	stranger._knock_out(Vector3.ZERO, Vector3.ZERO, "Head") # not my doing
	check("mine, and not mine", down.all(func(n: Npc) -> bool: return n.mine) and not stranger.mine)
	var stage := "-"
	var t := 0.0
	var shots := {}
	while t < (60.0 if how != "full" else 125.0):
		await secs(0.1)
		t += 0.1
		var now := str(side.job.get("stage", "ride" if danny.state == Npc.S.DRIVE else "walk"))
		if now != stage:
			stage = now
			if true:
				print("     %.1f s: %s, %s" % [t, stage, danny.global_position.snapped(Vector3.ONE * 0.1)])
		if stage in ["tie", "carry", "shut"] and not shots.has(stage) and float(side.job.t) > (1.4 if stage == "carry" else 0.6) and how in ["sedan", "truck"]:
			shots[stage] = true
			if p.car: # out for the picture
				await tap("interact")
				await secs(0.1)
			p.place(danny.global_position + Vector3(1.2, 0.05, -2.9), PI)
			face(danny.global_position + Vector3.UP * 0.8)
			await secs(0.1)
			await snap("along_%s" % stage)
		if how == "off" and stage == "carry":
			check("driving off with him still at it", true)
			main.session.mission._move_car(v, Transform3D(v.global_basis, v.global_position + Vector3(-60, 0.1, 0)))
			await secs(1.5)
			print("     danny %s, state %d, car %s; %s; job %s; p.car %s" % [danny.global_position.round(), danny.state, v.global_position.round(), down.map(func(n: Npc) -> String: return "tied %s in %s held %s" % [n.tied, n.lies_in, n.held]), side.job, p.car])
			check("he is in the car all the same, and so is the one he carried, or he is off for the next one", (danny.state == Npc.S.DRIVE and danny.car == v or side.job.get("stage", "") == "go") and down.any(func(n: Npc) -> bool: return n.lies_in == v))
			return
		if int(t * 10.0) % 20 == 0 and Settings.user_args.has("trace"):
			var l := v.to_local(danny.global_position)
			var d := v.to_local(v.door_pos(side._side(side._seat(v))))
			print("     . %.0f s job %s state %d local (%.2f, %.2f) half (%.2f, %.2f) door (%.2f, %.2f) next %s stuck %.2f push %.2f vel %.1f stun %.1f target %s untied %s" % [t, side.job.get("stage", "-"), danny.state, l.x, l.z, v.d.half_width, v.d.length * 0.5, d.x, d.z, v.to_local(Sidekick._round(v, danny.global_position, v.door_pos(1.0))).snapped(Vector3.ONE * 0.01), danny.stuck, side.push, danny.velocity.length(), danny.stun, side._target(p) != null, down.filter(func(n: Npc) -> bool: return not n.tied).map(func(n: Npc) -> String: return "%.0f m %d %s" % [n.lying_at().distance_to(v.global_position) if n.state == Npc.S.DOWN else -1.0, n.state, n.human.speed() if not n.human.rag.is_empty() else -1.0])])
		if side.job.is_empty() and p.car == null and down.all(func(n: Npc) -> bool: return n.lies_in == v):
			await _get_in(v)
		if stage == "ride" and down.all(func(n: Npc) -> bool: return n.tied):
			break
	var loaded := down.filter(func(n: Variant) -> bool: return is_instance_valid(n) and n.lies_in == v).size()
	print("     took %.0f s: %d of %d in the car, lying in %s" % [t, loaded, count, down.map(func(n: Npc) -> String: return n.lies_at)])
	for n: Npc in down:
		if not n.tied:
			print("     left: %s state %d mine %s held %s rising %.1f loaded %s rag %d speed %.2f age %.0f; job %s, danny %s" % [n.lying_at(), n.state, n.mine, n.held, n.rising, n.has_meta("loaded"), n.human.rag.size(), n.human.speed(), n.down_age, side.job, danny.global_position])
	print("     player state %d car %s, danny state %d at %s, car at %s seat %.0f" % [p.state, p.car, danny.state, danny.global_position, v.global_position, side._seat(v)])
	check("all tied", down.all(func(n: Npc) -> bool: return n.tied))
	check("loaded", loaded == count if how != "full" else loaded >= 2 and loaded < count)
	check("the stranger was left alone", not stranger.tied and stranger.lies_in == null)
	check("back in his seat", danny.state == Npc.S.DRIVE and danny.car == v)
	await tap("interact")
	await secs(1.5)
	check("out when I get out", p.car == null and danny.state == Npc.S.WAIT)
	var out: Npc = down[0] if down[0].lies_in else down[1]
	p.haul.pick(out)
	await secs(0.5)
	p.haul.drop()
	await secs(4.0)
	check("one I take out myself stays out", out.lies_in == null and side.job.get("n") != out)
	p.place(danny.global_position + Vector3(0, 0.05, 1.5), 0.0)
	face(danny.global_position + Vector3.UP * 1.4)
	await secs(0.3)
	print("     prompt '%s'" % p.prompt)
	side.home()
	await secs(1.0)
	check("sent home", not side.out)


## Set free in the garage, the yard and upstairs: everybody walks out to the street.
func h_exit() -> void:
	await roam_with({"own": true})
	calm(600.0)
	main.session.police.set_physics_process(false)
	var v: Vehicle = main.session.traffic.spawn("van", Transform3D(Basis.IDENTITY, Vector3(19.0, 0.05, -18.0)), Color(0.12, 0.1, 0.2), {}) # in the way
	v.hold()
	var who := []
	for at: Vector3 in [Vector3(23.6, 0.1, -9.5), Vector3(33.0, 0.1, -9.0), Vector3(8.0, 0.1, -20.0), low(6.0, 9.0), up(9.0, 18.9)]:
		who.append(await bundle(at))
	p.place(Vector3(10.0, 0.1, -26.0), PI)
	await secs(1.0)
	for n: Npc in who:
		Grab.let_go(n)
	var left := {}
	for i in 700:
		await secs(0.1)
		for k in who.size():
			var n: Variant = who[k]
			if not left.has(k) and (not is_instance_valid(n) or (n.global_position.z < -30.5 and n.global_position.y < 2.0)):
				left[k] = i * 0.1
		if left.size() == who.size():
			break
	print("     out after %s" % [left])
	for k in who.size():
		if not left.has(k):
			print("     %d still at %s, state %d, %d points left" % [k, who[k].global_position, who[k].state, who[k].way_out.size()])
	check("everybody has left the yard: %d of %d" % [left.size(), who.size()], left.size() == who.size())
	await secs(12.0)
	check("and nobody comes back in", who.all(func(n: Variant) -> bool: return not is_instance_valid(n) or not Garage.in_yard(n.global_position)))


## Close by while he ties somebody up and carries them.
func h_along_look() -> void:
	await roam_with({"own": true, "fix": {"hand": 1}}, 9000)
	calm(600.0)
	main.session.police.set_physics_process(false)
	var side: Sidekick = Helper.me.side
	var danny := Helper.me.man
	side.start()
	danny.global_position = Vector3(60.0, 0.1, -34.0)
	p.place(Vector3(61.0, 0.1, -32.5), 0.0)
	var v: Vehicle = main.session.traffic.spawn("sedan", Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(68.0, 0.05, -37.5)), Color(0.12, 0.1, 0.2), {})
	v.hold()
	side.car = v
	var n := somebody(Vector3(57.0, 0.1, -33.5))
	await secs(0.2)
	n.take_hit(300.0, n.global_position + Vector3(1, 0, 0), false, true, true, "bar")
	var had := {}
	for i in 300:
		await secs(0.05)
		var stage := str(side.job.get("stage", ""))
		var t := float(side.job.get("t", 0.0))
		for q: Array in [["tie", 0.7], ["tie", 1.4], ["carry", 0.8], ["carry", 1.5], ["carry", 2.2], ["open", 0.3]]:
			if stage == q[0] and t >= q[1] and not had.has(q):
				had[q] = true
				var on := -danny.global_basis.z
				p.place(danny.global_position + on * 1.6 + on.cross(Vector3.UP) * 1.5 + Vector3.UP * 0.05, 0.0)
				face(danny.global_position + Vector3.UP * (0.5 if stage == "tie" else 1.1))
				await secs(0.05)
				print("     %s %.1f lean %s hips %s stand %.1f anim %s" % [stage, t, danny.human.pose.lean, danny.human.pose.hips, danny.human.pose.stand, danny.human.cur])
				await snap("%s_%d" % [stage, had.size()])
		if n.lies_in:
			break
	check("loaded", n.lies_in == v)


## A fight at the garage: whoever goes down in the yard, the hall or upstairs is tied up by Danny, from his post or out with the player.
func h_brawl() -> void:
	var how := str(Settings.user_args.get("how", "post"))
	await roam_with({"own": true, "fix": {"hand": 1}}, 9000)
	calm(200.0)
	main.session.police.set_physics_process(false)
	var danny := Helper.me.man
	if how == "raid":
		p.place(low(14.5, 5.0), 0.0)
		await secs(0.5)
		H.guests.start_raid()
		while H.guests.raid < 18.5:
			await secs(0.2)
			p.hp = 100.0
			p.arrest = 0.0
		var four: Array = H.guests.squad.duplicate()
		for i in 4:
			four[i].go_limp(200.0)
			await secs(0.3)
		p.place(low(-4.0, 8.0), 0.0)
		Game.set_wanted(0)
		for i in 120:
			await secs(0.25)
			if i == 14:
				await snap("raid")
			if four.all(func(n: Npc) -> bool: return n.tied):
				break
		check("all four tied: %s, raid over" % [four.map(func(n: Npc) -> bool: return n.tied)], four.all(func(n: Npc) -> bool: return n.tied) and H.guests.raid == 0.0)
		if Settings.user_args.has("savefile"): # to the title and back
			await secs(3.0)
			var lay := four.filter(func(n: Npc) -> bool: return Garage.holds(n.lying_at())).size()
			Save.keep()
			main.show_title()
			await secs(1.0)
			Save.read = false
			Save.house = {}
			Save.fetch()
			await _free_roam()
			H = main.session.mission.house
			p.place(low(-4.0, 6.0), 0.0)
			await secs(4.0)
			var there: Array = main.session.crowd.npcs.filter(func(n: Variant) -> bool: return is_instance_valid(n) and n.tied and not n.guest and n.state == Npc.S.DOWN)
			check("through the title and back: %d of %d on the floor, %d in rooms" % [there.size(), lay, Guests.list().size()], there.size() == lay and lay + Guests.list().size() == 4)
			return
	else:
		if how == "along":
			Helper.me.side.start()
			danny.global_position = Vector3(19.0, 0.1, -14.0)
		p.place(Vector3(18.0, 0.1, -13.0), 0.0)
		var spots := [Vector3(15.0, 0.1, -14.0), Vector3(16.0, 0.1, -17.0)] if how == "along" else [Vector3(20.0, 0.1, -12.0), Vector3(22.0, 0.1, 6.0), up(9.0, 18.9), low(-4.0, 8.0)]
		var who: Array = spots.map(func(q: Vector3) -> Npc: return somebody(q))
		var bystander := somebody(Vector3(20.0, 0.1, -40.0))
		await secs(0.3)
		bystander.mine = false
		bystander.go_limp(200.0)
		for n: Npc in who:
			n.take_hit(300.0, n.global_position + Vector3(1, 0, 0), false, true, true, "bar")
		var t := 0.0
		while t < 95.0 and not who.all(func(n: Npc) -> bool: return n.tied or n.guest): # those from the yard are in their rooms before the last one inside is tied
			await secs(0.25)
			t += 0.25
			if t == 5.0:
				face(danny.global_position + Vector3.UP * 0.7)
				await snap("brawl")
		check("all %d tied after %.0f s: %s" % [who.size(), t, who.map(func(n: Npc) -> bool: return n.tied or n.guest)], who.all(func(n: Npc) -> bool: return n.tied or n.guest))
		check("not the one out in the street", how == "along" or not bystander.tied)
		await secs(1.0)
		if how != "along": # nobody stays out in the yard
			for i in 160:
				await secs(0.25)
				if not Garage.in_yard(who[0].lying_at() if who[0].state == Npc.S.DOWN and not who[0].guest else who[0].global_position, 1.5) and Helper.me.stage == "" and not Helper.busy():
					break
			check("brought in from the yard: %s, rooms %d" % [who.map(func(n: Npc) -> bool: return n.guest), Guests.list().size()], who[0].guest and Guests.list().size() >= 1)
			who = who.filter(func(n: Npc) -> bool: return not n.guest)
		check("the others stay where they fell", who.all(func(n: Npc) -> bool: return n.lies_in == null and not n.held))
	if how != "along":
		for i in 200:
			await secs(0.25)
			if Helper.me.stage == "":
				break
		check("back at his post: %s, '%s'" % [danny.global_position.snapped(Vector3.ONE * 0.1), Helper.me.stage], Helper.me.stage == "" and danny.global_position.distance_to(Helper.POST) < 1.0)


## Three knocked out in the yard and one in the hall: he ties the three up and brings them in without going back to his post in between.
func h_oneshot() -> void:
	await roam_with({"own": true, "fix": {"hand": 1}}, 9000)
	calm(200.0)
	main.session.police.set_physics_process(false)
	var danny := Helper.me.man
	p.place(Vector3(12.0, 0.1, -20.0), 0.0)
	var who: Array = [Vector3(20.0, 0.1, -12.0), Vector3(16.0, 0.1, -17.0), Vector3(23.0, 0.1, -16.0)].map(func(q: Vector3) -> Npc: return somebody(q))
	var inside := somebody(Vector3(22.0, 0.1, 6.0))
	await secs(0.3)
	for n: Npc in who + [inside]:
		n.take_hit(300.0, n.global_position + Vector3(1, 0, 0), false, true, true, "bar")
	var t := 0.0
	var trips := 0
	var out := false
	var all_tied := -1.0
	var led := -1.0
	while t < 100.0 and not (who.all(func(n: Npc) -> bool: return n.guest) and inside.tied and Helper.me.stage == ""):
		await secs(0.1)
		t += 0.1
		var now_out: bool = danny.global_position.z < -4.5
		if now_out and not out:
			trips += 1
		out = now_out
		if all_tied < 0.0 and who.all(func(n: Npc) -> bool: return n.tied):
			all_tied = t
		if led < 0.0 and who.any(func(n: Npc) -> bool: return n.led):
			led = t
		if fmod(t, 5.0) < 0.1:
			print("     %.0f s: %s at %s, tied %s, in rooms %s, inside: down %s tied %s" % [t, Helper.me.stage, danny.global_position.snapped(Vector3.ONE * 0.1), who.map(func(n: Npc) -> bool: return n.tied), who.map(func(n: Npc) -> bool: return n.guest), inside.state == Npc.S.DOWN, inside.tied])
	check("the three are in rooms after %.0f s: %s" % [t, who.map(func(n: Npc) -> bool: return n.guest)], who.all(func(n: Npc) -> bool: return n.guest))
	check("one trip out: %d" % trips, trips == 1)
	check("on their way %.1f s after the last knot" % (led - all_tied), all_tied > 0.0 and absf(led - all_tied) < 1.0)
	check("the one inside is tied too", inside.tied and not inside.guest)
	check("back at his post: '%s'" % Helper.me.stage, Helper.me.stage == "" and not Helper.busy())


## A car without its wheels can't be driven, whether the work on it was stopped or is still going on. With all of them it can.
func h_nowheels() -> void:
	await roam_with({"own": true})
	calm(600.0)
	Game.quiet = true
	var tr: Traffic = main.session.traffic
	var crimes: Crimes = main.session.mission.crimes
	var had := Save.garage.size()
	var v := tr.spawn("sedan", Transform3D(Basis.IDENTITY, Garage.bay(1) + Vector3.UP * 0.07), Color(0.1, 0.1, 0.2), {})
	v.stolen = true
	v.locked = false
	await secs(0.6)
	var at_door := func(c_: Vehicle) -> void:
		var to := c_.door_pos(-1.0)
		p.place(Vector3(to.x - 0.3, c_.global_position.y + 0.05, to.z), 0.0)
		face(c_.global_position + Vector3.UP)
		await secs(0.4)
	await at_door.call(v)
	check("whole: '%s'" % p.prompt, p.prompt == "Get in")
	crimes.begin("chop", {"car": v})
	await secs(0.3)
	var c: CrimeChop = crimes.active
	for i in 4:
		var e: Dictionary = c.parts.filter(func(q: Dictionary) -> bool: return q.kind == "wheel")[i]
		c._off(e)
		await secs(0.2)
		c._shelve(e.piece)
		await secs(0.2)
		if i in [0, 3]:
			await at_door.call(v)
			print("     %d off: '%s'" % [i + 1, p.prompt])
			await tap("interact")
			await secs(0.5)
			check("%d off while at work: can't get in" % (i + 1), p.car == null and p.state == Player.State.FOOT)
	c.quit()
	await secs(0.3)
	await at_door.call(v)
	check("work stopped: '%s'" % p.prompt, "no wheels" in p.prompt)
	Input.action_press("interact")
	await secs(3.5)
	Input.action_release("interact")
	check("holding the key doesn't break in", p.car == null and v.locked)
	var w := tr.spawn("sedan", Transform3D(Basis.IDENTITY, Garage.bay(3) + Vector3.UP * 0.07), Color(0.2, 0.1, 0.1), {})
	w.stolen = true
	w.locked = false
	await secs(0.6)
	await at_door.call(w)
	print("     next: '%s', gap %.2f, state %d" % [p.prompt, w.door_pos(-1.0).distance_to(p.global_position), p.state])
	check("the stripped one is kept too: %s" % [Save.garage.map(func(e: Dictionary) -> String: return e.kind)], Save.garage.size() == had + 2)
	await tap("interact")
	await secs(1.0)
	check("the next car drives as ever", p.car == w)
	crimes.begin("chop", {"car": v})
	await secs(0.3)
	c = crimes.active
	check("work goes on where it stopped: %d gone, %d on the bench" % [c.before, Save.parts.size()], c.before == 4 and Save.parts.size() == 4)
	c._finished()
	await secs(3.0)
	check("sent away, and not in the save any more", Save.garage.filter(func(e: Dictionary) -> bool: return not (e.get("st", {}).get("off", []) as Array).is_empty()).is_empty())


## Nothing the player does hurts Danny: at his post, out in the street, or as he is in the nights. Anybody else goes down as ever.
func h_safe() -> void:
	await roam_with({"own": true, "fix": {"hand": 1}, "arms": ["crowbar", "chain", "revolver"], "carry": ["chain", "revolver"]})
	calm(600.0)
	Game.quiet = true
	main.session.police.set_physics_process(false)
	await secs(1.0)
	var danny: Npc = Helper.me.man
	if danny == null:
		p.place(Helper.POST + Vector3(-2.0, 0.1, 2.0), 0.0)
		await secs(1.5)
		danny = Helper.me.man
	var story: Npc = main.session.crowd.spawn_at(["denim", {}], "mate", Vector3(-20.0, 0.1, 33.0))
	story.nick = "danny"
	var other: Npc = main.session.crowd.spawn_at(["coat", {}], "mate", Vector3(-24.0, 0.1, 33.0))
	for n: Npc in [danny, story, other]:
		n.state = Npc.S.WAIT
		n.timer = 1e9
		var full := n.hp
		var name_: String = ["at his post", "in a night", "somebody else"][[danny, story, other].find(n)]
		for w: String in ["", "crowbar", "chain", "revolver"]:
			for go in 3:
				if n.state == Npc.S.DOWN:
					break
				p.place(n.global_position + Vector3(0, 0.05, 1.1), 0.0)
				face(n.global_position + Vector3.UP * 1.3)
				p.weapon = w
				await secs(0.1)
				if w == "revolver":
					p.arms._land(n.global_position + Vector3(0, 1.2, 1.1), Vector3.FORWARD, w)
				p.action = "shove" if go == 2 else "heavy"
				p._strike()
				p.action = ""
				await secs(0.2)
		p.weapon = ""
		if n == other:
			check("%s: hurt, %.0f of %.0f" % [name_, n.hp, full], n.hp < full)
		else:
			check("%s: unhurt, %.0f of %.0f, state %d" % [name_, n.hp, full, n.state], n.hp == full and n.state != Npc.S.DOWN)
	# the car, with the player in it and rolling on its own after he got out
	if other.state == Npc.S.DOWN:
		other = main.session.crowd.spawn_at(["coat", {}], "mate", Vector3(-24.0, 0.1, 33.0))
	for go in 2:
		for n: Npc in [story, other]:
			n.global_position = Vector3(-20.0, 0.1, 36.0)
			n.state = Npc.S.WAIT
			n.timer = 1e9
			var v: Vehicle = main.session.traffic.spawn("sedan", Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(-8.0, 0.08, 36.0)), Color(0.1, 0.1, 0.2), {})
			v.stolen = true
			p.place(Vector3(-8.0, 0.1, 39.0), 0.0)
			if go == 0:
				p._enter(v)
			await secs(0.1)
			v.coast()
			for i in 90:
				if v.global_position.x < -24.0:
					break
				v.linear_velocity = Vector3(-15.0, 0, 0)
				await get_tree().physics_frame
			var who := "Danny" if n == story else "somebody else"
			check("%s, car %s, state %d, gone %.1f m" % [who, "driven" if go == 0 else "rolling", n.state, v.global_position.x + 8.0], (n.state == Npc.S.DOWN) == (n == other) and v.global_position.x < -21.0)
			if go == 0:
				p._exit_car()
				await secs(0.8)
			main.session.traffic.remove(v)
			n.global_position = Vector3(-60.0, 0.1, 33.0)
			await secs(0.2)
		other = main.session.crowd.spawn_at(["coat", {}], "mate", Vector3(-24.0, 0.1, 33.0))


# ---------------------------------------------------------------- 4.0: passing for a cop

## In uniform at the wheel of a police car, with somebody driving along in front.
func _patrol(kind := "", gap := 14.0) -> Vehicle:
	var at := Vector3(City.PX * 1 + 6.0 - 40.0, 0.05, City.street_z(38.0))
	var way := Vector3.RIGHT
	var side := way.cross(Vector3.UP) * 1.8
	for o: Variant in main.session.traffic.cars.duplicate():
		if is_instance_valid(o) and o != main.session.traffic.tow and o.global_position.distance_to(at) < 90.0 and not o.is_player:
			main.session.traffic.remove(o)
	var c: Vehicle = p.car
	if c == null:
		c = main.session.police.make_unit("marked", Transform3D(Basis.looking_at(way), at + side))
		c.locked = false
		await secs(0.2)
		p.place(c.door_pos(-1.0), 0.0)
		p._enter(c)
		p.hotwire = 0.0
		p._start_engine()
	else:
		c.global_transform = Transform3D(Basis.looking_at(way), at + side)
		c.linear_velocity = Vector3.ZERO
		c.reset_physics_interpolation()
	var v: Vehicle = main.session.traffic.spawn("sedan", Transform3D(Basis.looking_at(way), at + side + way * gap), Color(0.2, 0.05, 0.05))
	var look: Array = ["woman", {}] if kind != "" and Badge.STOPS[kind].w else ["denim", {}]
	var n := Npc.new()
	n.setup(main.session.crowd, look, "ped")
	main.session.crowd.npcs.append(n)
	n.ride(v)
	v.locked = false
	v.engine_on = true
	v.audio_on()
	v.ai = TrafficDriver.new()
	v.ai.setup(v, main.session.traffic, way)
	v.add_child(v.ai)
	v.linear_velocity = way * 6.0
	await secs(0.3)
	return v


func _cop(house := {}) -> void:
	var h := {"clothes": ["work", "uniform"], "wear": "uniform", "own": true, "fix": all_fixed()}
	h.merge(house, true)
	await roam_with(h)
	main.session.police.checks.clear()
	main.session.police.move_cd = 1e9
	Badge.me.quiz_cd = 1e9
	calm(90.0)


func _walk_up(v: Vehicle) -> void:
	p._exit_car()
	await secs(0.2)
	p.place(v.door_pos(-1.0) + v.global_basis.z * 0.5, 0.0)
	face(v.to_global(Vector3(-0.3, 1.0, v.d.driver[2])))
	await secs(0.3)


## Every kind of driver: over to the curb, papers, trunk, and an end to it.
func h_cop() -> void:
	await _cop()
	var b := Badge.me
	var i := 0
	var list := Badge.STOPS.keys()
	var part := str(Settings.user_args.get("part", ""))
	if part != "":
		list = list.slice(int(part) * 5, int(part) * 5 + 5)
	for kind: String in list:
		var k: Dictionary = Badge.STOPS[kind]
		p.hp = 100.0
		var v := await _patrol(kind)
		if i == 0:
			await secs(0.6)
			check("prompt: '%s'" % p.prompt, p.prompt == "Pull them over")
			await tap("shove")
			b.stop.kind = kind
			check("lights and siren", p.car.police_lights and not b.stop.is_empty())
		else:
			b.pull(v, kind)
		if b.stop.state == "run":
			p.car.global_position = v.global_position - Vector3(16, 0, 0)
			b.stop.t = 60.0
		await until(func() -> bool: return b.stop.get("state", "") == "stand", 14.0)
		check("%s: stopped at the curb, %.1f from the middle" % [kind, v.global_position.z - City.street_z(38.0)], b.stop.get("state", "") == "stand")
		if b.stop.is_empty():
			continue
		await _walk_up(v)
		check("%s: '%s'" % [kind, p.prompt], p.prompt == "Talk to the driver")
		await tap("interact")
		await secs(1.8)
		check("%s: five things to say" % kind, b.choices().size() == 5 and p.locked_input)
		await tap("view1")
		await secs(2.8)
		if k.get("off", false):
			await secs(1.2)
			check("he asks back", not b.quiz.is_empty())
			if not b.quiz.is_empty():
				await tap("view%d" % (b.quiz.rows.find(b.quiz.right) + 1))
			await secs(3.2)
		await tap("view2")
		await secs(3.6)
		check("%s: trunk and papers are done %s %s" % [kind, b.stop.get("done"), b.choices().size()], not b.choices().is_empty() and not b.choices()[0][1] and not b.choices()[1][1])
		var had := Save.cash
		var sus := b.suspicion
		await tap("view3")
		await secs(0.4)
		if int(k.pay) > 0:
			check("%s: paid $%d" % [kind, Save.cash - had], Save.cash > had and b.stop.is_empty() and not p.locked_input)
		else:
			check("%s: won't pay, suspicion %.2f" % [kind, b.suspicion], Save.cash == had and (b.suspicion > sus or Game.wanted > 0))
			await secs(2.6)
			await tap("view4")
			await secs(0.3)
			check("%s: let go" % kind, b.stop.is_empty() and not p.locked_input)
		Game.set_wanted(0)
		Hideout.data().seen_in.clear()
		b.suspicion = 0.0
		await secs(1.4)
		check("%s: drives on, %.1f m/s" % [kind, v.speed if is_instance_valid(v) else -1.0], not is_instance_valid(v) or v.speed > 1.0)
		if is_instance_valid(v):
			main.session.traffic.remove(v)
		p._enter(b.mine)
		p.hotwire = 0.0
		Save.heat.clear()
		i += 1
	print("RESULT cop: %d bad" % bad)


func until(what: Callable, most: float) -> bool:
	var t := 0.0
	while t < most and not what.call():
		await secs(0.1)
		t += 0.1
	return what.call()


## An arrest, driven to the garage, and up the stairs on their own feet. Twice, and one who is let out on the way.
func h_cop_arrest() -> void:
	await _cop()
	var b := Badge.me
	var who := []
	for kind: String in ["sleepy", "shirts", "cousin"]:
		var v := await _patrol(kind)
		b.pull(v, kind)
		if b.stop.state == "run":
			b.stop.t = 60.0
		await until(func() -> bool: return b.stop.get("state", "") == "stand", 14.0)
		await _walk_up(v)
		await tap("interact")
		await secs(1.8)
		var n: Npc = b.stop.n
		who.append(n)
		await tap("view5")
		await secs(1.0)
		await snap("turn")
		await secs(1.4)
		check("%s: cuffed (tied %s, %d rings), quiet %d" % [kind, n.tied, n.human.ropes.size(), Game.wanted], n.tied and n.human.ropes.size() in [2, 3] and Game.wanted == 0)
		await snap("cuffed")
		await secs(1.2)
		await snap("walks")
		await until(func() -> bool: return n.state == Npc.S.DRIVE, 20.0)
		check("%s: on the back seat, place %d" % [kind, int(n.seat)], n.state == Npc.S.DRIVE and n.car == b.mine and n.seat >= 2.0)
		main.session.traffic.remove(v)
		p._enter(b.mine)
		p.hotwire = 0.0
	check("three aboard", Badge.riders(b.mine).size() == 3 and Badge._seat(b.mine) < 0)
	await snap("three")
	p._exit_car()
	var c := b.mine
	p.place(c.to_global(Vector3(c.d.half_width + 0.7, 0.1, c.d.bench[1])), 0.0)
	face(c.global_position + Vector3.UP)
	await secs(0.3)
	check("prompt: '%s'" % p.prompt, p.prompt.begins_with("Take them out"))
	await tap("shove")
	await secs(0.5)
	check("one let go", Badge.riders(c).size() == 2)
	c.global_transform = Transform3D(Basis(Vector3.UP, Garage.bay_yaw(3)), Garage.bay(3) + Vector3.UP * 0.1)
	c.linear_velocity = Vector3.ZERO
	c.reset_physics_interpolation()
	p.place(c.global_position + Vector3(3, 0.1, 0), 0.0)
	await until(func() -> bool: return Guests.list().size() == 2, 60.0)
	check("both in rooms: %s" % [Guests.list().map(func(g: Dictionary) -> int: return int(g.room))], Guests.list().size() == 2 and Guests.list().all(func(g: Dictionary) -> bool: return int(g.room) >= 0 and int(g.room) < 13))
	await secs(1.0)
	check("nobody left in line, car kept: %s" % c.has_meta("slot"), b.line.is_empty() and Badge.riders(c).is_empty() and c.has_meta("slot"))
	print("RESULT cop_arrest: %d bad" % bad)


## Checkpoints in every combination, officers up close, wrong answers, the radio, and the ways to get the uniform.
func h_cop_look() -> void:
	await _cop({"clothes": ["work"], "wear": "work"})
	var b := Badge.me
	var c: Crowd = main.session.crowd
	# the laundry
	p.place(Badge.laundry() + Vector3(0, 0.05, -1.2 if not City.turned(Badge.PRECINCT) else 1.2), 0.0)
	face(Badge.laundry() + Vector3.UP)
	await secs(1.5)
	await snap("laundry")
	check("prompt: '%s'" % p.prompt, p.prompt == "Take a uniform out of the laundry")
	await tap("interact")
	check("in the closet", Badge.owned() and not Badge.uniform())
	check("two officers in front", b.post.size() == 2 and b.post.men.size() == 2)
	# off somebody who is out cold
	Hideout.data().clothes = ["work"]
	p.place(Vector3(2.0, 0.15, 33.0), 0.0)
	calm(60.0)
	var n: Npc = c.spawn_at(Crowd.COP, "cop", Vector3(2.0, 0.15, 31.6))
	n.state = Npc.S.WAIT
	await secs(0.2)
	n.go_limp(60.0)
	await secs(1.2)
	p.place(n.lying_at() * Vector3(1, 0, 1) + Vector3(0, 0.15, 1.2), 0.0)
	face(n.lying_at(), -0.8)
	await secs(0.4)
	check("prompt: '%s'" % p.prompt, "uniform" in p.prompt)
	await tap("shove")
	await secs(0.3)
	check("his uniform", Badge.owned() and n.has_meta("stripped"))
	await snap("stripped")
	check("not twice: '%s'" % p.prompt, not "uniform" in p.prompt)
	calm(100.0)
	c.npcs.erase(n)
	n.queue_free()
	Closet.put_on("uniform")
	check("half the act on foot", Badge.uniform() and Badge.half() and not Badge.full())
	# people
	var ped := passer(p.global_position + Vector3(0, 0, -1.6), PI)
	ped.keep = false
	face(ped.eye())
	await secs(0.3)
	check("prompt: '%s'" % p.prompt, p.prompt == "Ask them something")
	await tap("interact")
	await secs(0.3)
	check("answered", ped.has_meta("asked_by"))
	Game.crime(0.4, p.global_position)
	check("nobody calls about it", ped.state != Npc.S.FLEE)
	for i in 3:
		passer(p.global_position + Vector3(-2 + i * 2, 0, -3.5), PI).keep = false
	await secs(0.3)
	check("prompt: '%s'" % p.prompt, p.prompt == "Tell them to move along")
	await snap("crowd")
	await tap("interact")
	await secs(3.0)
	check("they go", c.npcs.filter(func(q: Variant) -> bool: return is_instance_valid(q) and q.has_meta("sent")).size() >= 3)
	await snap("gone")
	calm(100.0)
	# real officers
	var cop: Npc = c.spawn_at(Crowd.COP, "cop", p.global_position + Vector3(0, 0, -3.0))
	cop.state = Npc.S.WAIT
	cop.timer = 1e9
	cop.keep = true
	face(cop.eye())
	await secs(3.0)
	check("he wonders: %.2f" % b.suspicion, b.suspicion > 0.03 and b.suspicion < 0.5 and Game.wanted == 0)
	b.quiz_cd = -1.0
	await secs(0.6)
	check("asks: %s" % b.quiz.get("what", ""), b.choices().size() == 3 and p.locked_input)
	await snap("quiz")
	var was := b.suspicion
	await tap("view%d" % (b.quiz.rows.find(b.quiz.right) + 1))
	check("right: %.2f to %.2f" % [was, b.suspicion], b.quiz.is_empty() and b.suspicion <= was and not p.locked_input)
	b.ask(cop)
	await secs(9.6)
	check("no answer is a wrong one: %.2f" % b.suspicion, b.suspicion > 0.4 and b.quiz.is_empty())
	b.ask(cop)
	var wrong := 0
	while b.quiz.rows[wrong] == b.quiz.right:
		wrong += 1
	await tap("view%d" % (wrong + 1))
	await secs(0.5)
	check("seen through: %d badges, uniform %.1f" % [Game.wanted, Closet.burnt()], Game.wanted == 2 and Closet.burnt() >= 0.99 and not Badge.uniform())
	await snap("blown")
	Game.set_wanted(0)
	calm(100.0)
	c.npcs.erase(cop)
	cop.queue_free()
	check("no use for now", not Badge.uniform())
	print("RESULT cop_look: %d bad" % bad)


func h_cop_check() -> void:
	await _cop()
	var b := Badge.me
	var u: Police = main.session.police
	for go in 6:
		p.hp = 100.0
		Game.set_wanted(0)
		b.suspicion = 0.0
		Hideout.data().seen_in.clear()
		Save.heat.clear()
		var at := Police.street_spot(Vector3(2 * City.PX, 0, City.PZ * (go % 3)), true)
		var ck: Checkpoint = u.place_check(at, Vector3.RIGHT, {})
		Closet.put_on("uniform" if go in [0, 1, 3, 4] else "work")
		var how: String = ["full act", "full act, the other way", "police car only", "uniform only", "the car is known", "nothing"][go]
		var s := -1.0 if go != 1 else 1.0
		var way := Vector3.RIGHT * -s
		var c: Vehicle = main.session.police.make_unit("marked", Transform3D(Basis.looking_at(way), at + Vector3(s * 45.0, 0.05, 1.8 * -s))) if go in [0, 1, 2, 4] else main.session.traffic.spawn("sedan", Transform3D(Basis.looking_at(way), at + Vector3(s * 45.0, 0.05, 1.8 * -s)), Color(0.1, 0.1, 0.2))
		c.locked = false
		if p.car:
			p._exit_car()
		p.place(c.door_pos(-1.0), 0.0)
		p._enter(c)
		p.hotwire = 0.0
		p._start_engine()
		calm(30.0)
		if go == 4:
			u.board[c.get_instance_id()] = c.plate
		await secs(0.4)
		var most := 0.0
		var t := 0.0
		var stopped := false
		while t < 24.0 and Game.wanted == 0:
			var a := (at - c.global_position).dot(way)
			if a < -24.0:
				break
			var want := 7.0
			if p.prompt == "Stop at the officer" or p.prompt == "Wait" or ck.state in ["walk", "open"]:
				want = 0.0 if a < 7.5 else 3.5
				stopped = true
			if not b.quiz.is_empty() and b.quiz.t < 7.5:
				await tap("view%d" % (b.quiz.rows.find(b.quiz.right) + 1))
			var open := at + ck.side() * 1.8
			var goal := Vector3(c.global_position.x, 0, open.z if absf(a) < 24.0 else at.z + 1.8 * -s) + way * 9.0
			var l := c.to_local(goal)
			_axis("left", "right", clampf(atan2(-l.x, -l.z) * 1.6, -1, 1))
			_axis("gas", "brake", clampf((want - c.speed) * 0.4, -1, 1))
			if int(t * 20) % 20 == 0:
				print("   a %.0f along %.1f across %.1f state %s from %.0f cleared %s prompt '%s' live %s" % [a, ck.along(c.global_position), ck.across(c.global_position), ck.state, ck.from, ck.cleared, p.prompt, ck.live])
			if absf(a) < 6.0 and go == 0:
				await snap("wave")
			await secs(0.05)
			t += 0.05
		release()
		var ok: bool = [Game.wanted == 0 and ck.cleared, Game.wanted == 0 and ck.cleared, Game.wanted == 0 and b.suspicion > 0.2, Game.wanted == 0 and ck.cleared, Game.wanted >= 2, Game.wanted == 0][go]
		check("%s: wanted %d, stopped %s, suspicion %.2f, %.0f s" % [how, Game.wanted, stopped, b.suspicion, t], ok)
		b.close()
		p._exit_car()
		Game.set_wanted(0)
		p.place(Vector3(-20, 0.2, 31.5), 0.0)
		await secs(0.3)
		for k: Variant in u.checks.duplicate():
			k._down()
			k.queue_free()
		u.checks.clear()
	# the radio
	Closet.put_on("uniform")
	var c: Vehicle = main.session.police.make_unit("marked", Transform3D(Basis.looking_at(Vector3.RIGHT), Vector3(60, 0.05, 39.8)))
	c.locked = false
	p.place(c.door_pos(-1.0), 0.0)
	p._enter(c)
	p.hotwire = 0.0
	p._start_engine()
	var o: Vehicle = u.spawn_unit(50.0)
	await secs(0.4)
	check("a patrol: %s, prompt '%s'" % [o != null, p.prompt], o != null and p.prompt == "Send the patrol somewhere else")
	await tap("shove")
	await secs(0.3)
	check("on its way elsewhere", o.ai.beat.distance_to(p.global_position) > 150.0 and b.radio_cd > 100.0)
	b.listen = 13.5
	await until(func() -> bool: return Badge.heard().has("sergeant"), 8.0)
	check("the radio gave the sergeant away: %s" % Badge.sergeant(), Badge.heard().has("sergeant"))
	print("RESULT cop_check: %d bad" % bad)


## Danny and a fence: somebody lies behind it. Round the end of it, out of a corner, and over it when it goes all the way round.
func h_fences() -> void:
	await roam_with({"own": true, "fix": {"hand": 1}}, 9000)
	calm(600.0)
	main.session.police.set_physics_process(false)
	var side: Sidekick = Helper.me.side
	var danny := Helper.me.man
	side.start()
	var o := Vector3(48.0, 0.1, -39.0) # in the middle of the street
	for t: Variant in main.session.traffic.cars.duplicate():
		if is_instance_valid(t) and t != main.session.traffic.tow and t.global_position.distance_to(o) < 45.0:
			main.session.traffic.remove(t)
	main.session.traffic.set_physics_process(false)
	var v: Vehicle = main.session.traffic.spawn("sedan", Transform3D(Basis(Vector3.UP, PI * 0.5), o + Vector3(-9.0, 0, 2.5)), Color(0.12, 0.1, 0.2), {})
	v.hold()
	side.car = v
	var sets := {
		"one fence": [[Vector3(0, 0, -3.5), Vector3(0, 0, 4.5)]],
		"a corner": [[Vector3(1, 0, -4.5), Vector3(1, 0, 3.0)], [Vector3(-5, 0, 3.0), Vector3(1, 0, 3.0)], [Vector3(-5, 0, 3.0), Vector3(-5, 0, 1.0)]],
		"a gap at the back": [[Vector3(1, 0, -3), Vector3(1, 0, 3)], [Vector3(1, 0, -3), Vector3(7, 0, -3)], [Vector3(1, 0, 3), Vector3(7, 0, 3)], [Vector3(7, 0, -3), Vector3(7, 0, 1.4)]],
		"all the way round": [[Vector3(1, 0, -3), Vector3(1, 0, 3)], [Vector3(1, 0, -3), Vector3(7, 0, -3)], [Vector3(1, 0, 3), Vector3(7, 0, 3)], [Vector3(7, 0, -3), Vector3(7, 0, 3)]],
	}
	for what: String in sets:
		var pl := Place.new()
		main.session.add_child(pl)
		pl.open_site(5)
		for e: Array in sets[what]:
			pl.add_fence(o * Vector3(1, 0, 1) + e[0], o * Vector3(1, 0, 1) + e[1])
		pl.late.commit(pl.static_root, "fence")
		await secs(0.3)
		side.job = {}
		danny.global_position = o + Vector3(-2.5, 0, 0)
		danny.velocity = Vector3.ZERO
		p.place(o + Vector3(-4.0, 0, -1.0), 0.0)
		p.cam.set_foot_shot(3)
		face(o + Vector3(3, 0.5, 0))
		var n := somebody(o + Vector3(4.0, 0, 0))
		n.keep = false
		await secs(0.2)
		n.mine = true
		n.go_limp(300.0)
		var crossed := false
		var climbed := false
		var most := 0.0
		var t := 0.0
		var loaded := -1.0
		while t < 45.0:
			await secs(0.1)
			t += 0.1
			climbed = climbed or side.ways.over > 0.0
			if side.push > 0.0 and side.ways.over <= 0.0:
				crossed = true
			most = maxf(most, danny.stuck)
			if climbed and snaps < 1:
				await secs(0.6)
				snaps += 1
				await snap("over")
			if n.lies_in == v:
				loaded = t
				break
		check("%s: in the car after %.0f s, climbed %s, pushed through %s" % [what, loaded, climbed, crossed], loaded > 0.0 and not crossed and climbed == (what == "all the way round"))
		main.session.crowd.npcs.erase(n)
		n.queue_free()
		pl.queue_free()
		await secs(0.4)
	print("RESULT fences: %d bad" % bad)


var snaps := 0


func h_cop_pics() -> void:
	await _cop()
	var b := Badge.me
	var v := await _patrol("shirts")
	await secs(0.5)
	await snap("behind")
	b.pull(v, "shirts")
	await until(func() -> bool: return b.stop.get("state", "") == "stand", 14.0)
	await _walk_up(v)
	var side := v.global_basis.x
	look_from(v.global_position + Vector3(-4.0, 1.9, -5.2) - side * 0.5, v.global_position + Vector3(-1.0, 0.9, -0.5))
	await secs(0.5)
	await snap("walked_up")
	p.cam.make_current()
	await tap("interact")
	await secs(1.9)
	await snap("menu")
	var n: Npc = b.stop.n
	await tap("view5")
	p.place(v.global_position + Vector3(-3.5, 0.1, -3.4), 0.0)
	look_from(v.global_position + Vector3(-4.6, 1.8, -4.6), v.global_position + Vector3(-1.0, 1.0, -0.8))
	await secs(1.0)
	await snap("turned")
	await secs(1.4)
	look_from(n.global_position + Vector3(-1.0, 1.5, -2.2), n.global_position + Vector3(0, 1.0, 0), 45.0)
	await secs(0.1)
	await snap("cuffed")
	await secs(1.6)
	look_from(n.global_position + Vector3(-2.8, 1.6, -2.0), n.global_position + Vector3(0, 0.9, 0))
	await snap("walking")
	await until(func() -> bool: return n.state == Npc.S.DRIVE, 20.0)
	var c := b.mine
	look_from(c.to_global(Vector3(-2.2, 1.5, 0.4)), c.to_global(Vector3(-0.3, 0.9, c.d.bench[1])), 45.0)
	await secs(0.4)
	await snap("back_seat")
	look_from(c.to_global(Vector3(-4.5, 1.9, -5.5)), c.to_global(Vector3(0, 0.8, 0)))
	await snap("car")
	c.global_transform = Transform3D(Basis(Vector3.UP, Garage.bay_yaw(3)), Garage.bay(3) + Vector3.UP * 0.1)
	c.reset_physics_interpolation()
	p.place(c.global_position + Vector3(3, 0.1, -4), 0.0)
	await until(func() -> bool: return n.state == Npc.S.WAIT, 6.0)
	await secs(1.2)
	look_from(n.global_position + Vector3(2.0, 1.7, -2.6), n.global_position + Vector3(0, 0.9, 0))
	await secs(0.1)
	await snap("garage")


func h_fence_pics() -> void:
	await h_fences()


# ---------------------------------------------------------------- the roofs

var R: Rooftops
func _roofs(house := {}) -> void:
	await roam_with(house if not house.is_empty() else {"own": true}, 9000)
	calm(900.0)
	main.session.police.set_physics_process(false)
	R = Rooftops.me


func _to_block(k: Vector2i) -> void:
	p.place(City.cell_pos(k) + Vector3(0, 0.2, 36.0), 0.0)
	await secs(0.5)
	R._look_up(p.global_position)


## The nearest blocks of each kind.
func _blocks() -> Dictionary:
	var out := {}
	for r in range(1, City.EDGE + 1):
		for x in range(-r, r + 1):
			for z in range(-r, r + 1):
				var k := Vector2i(x, z)
				if not City.by_hand(k) and not out.has(City.kind_at(k)):
					out[City.kind_at(k)] = k
	return out


## Up every way there is, in every kind of block, and down again; then stands on every piece of every roof.
func h_climb() -> void:
	await _roofs()
	Engine.time_scale = 1.0
	var part := int(str(Settings.user_args.get("part", "0")))
	var all := _blocks()
	all[99] = Vector2i(0, 0)
	all[98] = Vector2i(0, 1)
	var kinds := all.keys()
	kinds.sort()
	for no in kinds.size():
		if no % 4 != part:
			continue
		var kind: int = kinds[no]
		await _to_block(all[kind])
		var ways := R.climbs.size()
		var fails: Array = []
		var i := 0
		for c: Dictionary in R.climbs.duplicate():
			i += 1
			if i % 3 and c.kind == "escape" and ways > 12: # a third of the equal ones
				continue
			R._make_solid()
			p.place(c.path[0] + Vector3.UP * 0.05, atan2(-c.face.x, -c.face.z))
			await secs(0.12)
			if not ("Climb" in p.prompt):
				for o: Vector2 in [Vector2(0.9, 0), Vector2(-0.9, 0), Vector2(0, 1.0), Vector2(0.9, 0.9), Vector2(-0.9, 0.9)]: # something stands right under it
					if not ("Climb" in p.prompt):
						var along_: Vector3 = c.face.cross(Vector3.UP)
						p.place(c.path[0] + along_ * o.x - c.face * o.y + Vector3.UP * 0.2, atan2(-c.face.x, -c.face.z))
						await secs(0.15)
			if not ("Climb" in p.prompt):
				fails.append("%s %d no prompt '%s' at %s, stands %s, act %s" % [c.kind, i, p.prompt, c.path[0], p.global_position, p.can_act()])
				continue
			await tap("interact")
			Input.action_press("fwd")
			Input.action_press("sprint")
			for f in 900:
				await get_tree().physics_frame
				if R.climb.is_empty():
					break
				R.climb.d += 0.35 # the same way, only quicker
			Input.action_release("fwd")
			Input.action_release("sprint")
			await secs(0.12)
			if absf(p.global_position.y - R.roofs[c.high].top) > 0.35 or R.roof_at(p.global_position) != c.high:
				fails.append("%s %d ends at %s, roof %.1f" % [c.kind, i, p.global_position, R.roofs[c.high].top])
				continue
			p.cam.yaw = atan2(c.face.x, c.face.z)
			await secs(0.1)
			if not ("Climb down" in p.prompt):
				fails.append("%s %d no way back '%s'" % [c.kind, i, p.prompt])
		check("kind %d at %s: %d ways up, %s" % [kind, all[kind], ways, fails.slice(0, 4)], fails.is_empty() and (ways > 0 or kind in [5, 9]))
		var doors := R.roofs.filter(func(r: Dictionary) -> bool: return not r.door.is_empty()).size()
		# every roof can be reached from another, or has a way of its own
		var alone := range(R.roofs.size()).filter(func(q: int) -> bool: return R.links(q).is_empty() and not R.climbs.any(func(c: Dictionary) -> bool: return c.high == q) and R._service(R.roofs[q]) == Vector3.INF)
		check("kind %d: %d roofs, %d doors, none out of reach: %s" % [kind, R.roofs.size(), doors, alone.map(func(q: int) -> String: return "%s %.0f" % [R.roofs[q].rect, R.roofs[q].top])], alone.is_empty())
		# solid everywhere: a grid of rays on each roof
		var holes := 0
		var spots := 0
		for r: Dictionary in R.roofs:
			var q: Rect2 = (r.rect as Rect2).grow(-0.2)
			for x in 7:
				for z in 7:
					var v := Vector3(lerpf(q.position.x, q.end.x, x / 6.0), r.top + 0.8, lerpf(q.position.y, q.end.y, z / 6.0))
					var hit := p.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(v, v + Vector3.DOWN * 1.3, 1))
					spots += 1
					holes += int(hit.is_empty())
		check("kind %d: solid in %d places, %d holes" % [kind, spots, holes], holes == 0)


## Every alley, there and back, at a run. And just too short: he catches the edge.
func h_leap() -> void:
	await _roofs()
	var all := _blocks()
	var part := int(str(Settings.user_args.get("part", "0")))
	var no := 0
	for kind: int in [0, 1, 2, 3, 10, 11, 12]:
		no += 1
		if no % 2 != part:
			continue
		await _to_block(all[kind])
		R._make_solid()
		for i in R.roofs.size():
			for j in R.roofs.size():
				var a: Rect2 = R.roofs[i].rect
				var b: Rect2 = R.roofs[j].rect
				if i == j or absf(a.position.y - b.position.y) > 0.1 or absf(R.roofs[i].top - R.roofs[j].top) > 0.1:
					continue
				var s := 0.0
				if absf(b.position.x - a.end.x - 8.0) < 0.1:
					s = 1.0
				elif absf(a.position.x - b.end.x - 8.0) < 0.1:
					s = -1.0
				if s == 0.0:
					continue
				for early: float in [0.5, 2.7]:
					var z := a.get_center().y + 5.6 * (1.0 if a.get_center().y < 1000.0 else 1.0)
					var y: float = R.roofs[i].top
					var edge := a.end.x if s > 0.0 else a.position.x
					p.place(Vector3(edge - s * 6.5, y + 0.05, z), atan2(-s, 0.0))
					p.stamina = 1.0
					await secs(0.1)
					Input.action_press("fwd")
					Input.action_press("sprint")
					await until(func() -> bool: return (edge - p.global_position.x) * s < early, 3.0)
					Input.action_press("handbrake")
					await get_tree().physics_frame
					await get_tree().physics_frame
					Input.action_release("handbrake")
					var hung := false
					var t := 0.0
					while t < 2.6:
						await get_tree().physics_frame
						t += 1.0 / 60.0
						hung = hung or R.ledge.get("hung", false)
						if p.grounded and R.ledge.is_empty() and t > 0.4:
							break
					Input.action_release("fwd")
					Input.action_release("sprint")
					await secs(0.15)
					check("kind %d gap at %.0f going %+.0f, off %.1f early: on roof %d (want %d), caught the edge %s, hp %.0f" % [kind, edge, s, early, R.roof_at(p.global_position), j, hung, p.hp], R.roof_at(p.global_position) == j and absf(p.global_position.y - y) < 0.5 and p.hp > 99.0)


## Off the roofs: how much it costs, and what makes it cheaper.
func h_drop() -> void:
	await _roofs()
	await _to_block(_blocks()[1])
	R._make_solid()
	var k := City.cell_pos(R.cell)
	var try_ := func(at: Vector3, h: float) -> Array:
		p.hp = 100.0
		p.place(at + Vector3.UP * h, 0.0)
		p.fall = 0.0
		p.grounded = false
		R.daze = 0.0
		var dazed := false
		for i in 200:
			await get_tree().physics_frame
			dazed = dazed or R.daze > 0.0
			if p.grounded and i > 6 and R.daze <= 0.0:
				break
		return [p.hp, dazed]
	var open := k + Vector3(0, 0.05, 40.0)
	for q: Array in [[3.3, 100.0, 100.0, false], [7.0, 50.0, 90.0, false], [13.0, 5.0, 60.0, true], [40.0, 5.0, 30.0, true]]:
		var got: Array = await try_.call(open, q[0])
		check("a fall of %.0f m: %.0f left, flat on his face %s" % [q[0], got[0], got[1]], got[0] >= q[1] and got[0] <= q[2] and got[1] == q[3])
	var bin: Vector3 = R.soft[0][0]
	var got: Array = await try_.call(bin, 16.0)
	check("into a dumpster: %.0f left" % got[0], got[0] > 88.0)
	if not R.awnings.is_empty():
		var a: AABB = R.awnings[0]
		got = await try_.call(a.get_center() * Vector3(1, 0, 1) + Vector3.UP * 0.2, 16.0)
		check("onto an awning: %.0f left" % got[0], got[0] > 90.0)
	for h: float in [6.0, 15.0]:
		var n := somebody(open + Vector3(0, 0, 0.2))
		n.keep = false
		await secs(0.2)
		got = await try_.call(open, h)
		check("onto somebody from %.0f m: out cold %s, %.0f left" % [h, n.state == Npc.S.DOWN, got[0]], n.state == Npc.S.DOWN and n.mine and got[0] > 60.0)
		main.session.crowd.npcs.erase(n)
		n.queue_free()
	# low walls by themselves, and never off the edge
	var bad_ := 0
	var over_ := 0
	for i in mini(8, R.roofs.size()):
		var r: Dictionary = R.roofs[i]
		for s in 4:
			var d := Roofs.SIDES[s]
			var q: Rect2 = r.rect
			var c := Vector3(q.get_center().x, r.top + 0.05, q.get_center().y) + Vector3(d.z, 0, d.x).abs() * 3.6
			var at := c + d * (absf(d.x) * q.size.x + absf(d.z) * q.size.y) * 0.5 - d * 1.4
			p.place(at, atan2(-d.x, -d.z))
			await secs(0.05)
			Input.action_press("fwd")
			await secs(1.4)
			Input.action_release("fwd")
			var now := R.roof_at(p.global_position)
			if p.global_position.y < float(r.top) - 4.5:
				if r.kinds[s] != "alley":
					bad_ += 1
			elif now != i:
				over_ += 1
	check("walked at every edge of 8 roofs: %d times over a high wall into the street, %d times onto a neighbour" % [bad_, over_], bad_ == 0 and over_ > 0)


## Somebody carried up, lowered on the rope, to the street and into a truck; Danny loads the next one.
func h_rope() -> void:
	await _roofs({"own": true, "fix": {"hand": 1}})
	var side: Sidekick = Helper.me.side
	var danny := Helper.me.man
	side.start()
	await _to_block(_blocks()[1])
	var c: Dictionary = R.climbs.filter(func(q: Dictionary) -> bool: return q.kind == "escape" and q.path[0].z > City.cell_pos(R.cell).z + 25.0)[0]
	var foot: Vector3 = c.path[0]
	var out: Vector3 = -c.face
	danny.global_position = foot + out * 2.0
	danny.floor_y = 0.15
	var v: Vehicle = main.session.traffic.spawn("sedan", Transform3D(Basis(Vector3.UP, PI * 0.5), foot + out * 5.2 + Vector3(-3.0, 0.05, 0)), Color(0.12, 0.1, 0.2), {})
	v.hold()
	side.car = v
	p.place(foot + out * 1.5, 0.0)
	var n := somebody(foot + out * 1.2 + Vector3(0.8, 0, 0))
	await secs(0.1)
	n.go_limp(300.0)
	n.mine = true
	await secs(0.3)
	p.grab.tie(n)
	p.place(foot + out * 0.05, atan2(-c.face.x, -c.face.z))
	p.haul.pick(n)
	await secs(1.2)
	check("prompt: '%s'" % p.prompt, "Carry them up" in p.prompt)
	var t0 := Time.get_ticks_msec()
	await tap("interact")
	Input.action_press("fwd")
	Input.action_press("handbrake")
	await until(func() -> bool: return R.climb.is_empty(), 60.0)
	Input.action_release("handbrake")
	Input.action_release("fwd")
	check("carried up: at %.1f, still on his shoulder %s" % [p.global_position.y, p.haul.who == n], p.haul.who == n and p.global_position.y > 8.0)
	check("Danny stays below: %.1f" % danny.global_position.y, danny.global_position.y < 1.0)
	p.place(c.path[-1] + Vector3(1.9, 0.05, 0) + out * 0.2, atan2(-out.x, -out.z))
	await secs(0.3)
	check("prompt: '%s' %s" % [p.prompt, p.prompt_action], "rope" in p.prompt)
	await tap("shove")
	await secs(1.6)
	await snap("rope")
	check("on the rope at %.1f" % (R.rope.hook.global_position.y if not R.rope.is_empty() else -1.0), not R.rope.is_empty())
	await until(func() -> bool: return R.rope.is_empty(), 14.0)
	await secs(0.5)
	check("on the pavement at %.1f, out cold and tied" % n.lying_at().y, n.lying_at().y < 1.0 and n.state == Npc.S.DOWN and n.tied)
	await until(func() -> bool: return n.lies_in != null, 26.0)
	check("Danny has loaded them: %s, he is at %.1f" % [n.lies_in, danny.global_position.y], n.lies_in == v and danny.global_position.y < 1.0)
	# straight into the bed of the tow truck
	var tow: Vehicle = main.session.traffic.tow
	var m := somebody(p.global_position + Vector3(0.6, 0.1, -0.8))
	m.keep = false
	m.floor_y = p.global_position.y
	await secs(0.1)
	m.go_limp(300.0)
	await secs(0.4)
	p.grab.tie(m)
	p.haul.pick(m)
	await secs(1.0)
	p.place(c.path[-1] + Vector3(1.9, 0.05, 0) + out * 0.2, atan2(-out.x, -out.z))
	await secs(0.2)
	var under := p.global_position + out * 1.4
	var at_ := Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(under.x - 1.6, 0.4, under.z + out.z * 0.6))
	main.session.mission._move_car(tow, at_)
	await secs(0.8)
	await tap("shove")
	await until(func() -> bool: return R.rope.is_empty() and m.lies_in != null, 14.0)
	check("lowered to the truck: %s" % m.lies_in, m.lies_in == tow or m.lying_at().y < 1.0)
	# down by the stairs
	var door := -1
	for i in R.roofs.size():
		if not R.roofs[i].door.is_empty():
			door = i
	p.place(R.roofs[door].door.at, atan2(R.roofs[door].door.out.x, R.roofs[door].door.out.z))
	await secs(0.2)
	check("prompt: '%s'" % p.prompt, "stairs" in p.prompt)
	await tap("interact")
	await secs(2.0)
	check("out in the street at %.1f, free %s" % [p.global_position.y, not p.locked_input], p.global_position.y < 1.0 and not p.locked_input)


## The police: they lose him, then come up, reach him, and stay on the roofs.
func h_hunt() -> void:
	await _roofs()
	await _to_block(_blocks()[1])
	var c: Dictionary = R.climbs.filter(func(q: Dictionary) -> bool: return q.kind == "escape")[0]
	p.place(c.path[-1], 0.0)
	p.global_position.y = c.path[-1].y + 0.05
	R._make_solid()
	await secs(0.3)
	check("people up here: %s" % [R.folk.map(func(n: Npc) -> String: return str(n.get_meta("roof")))], R.folk.size() >= 2)
	main.session.police.set_physics_process(true)
	Game.set_wanted(1)
	check("nobody looks up: %.1f" % main.session.police.cover(), main.session.police.cover() > 2.0)
	var most := 0
	var low := 99.0
	var arrested := false
	var near := 99.0
	for i in 360:
		await secs(0.1)
		Game.set_wanted(maxi(1, Game.wanted))
		p.hp = 100.0
		for n: Variant in R.up:
			if is_instance_valid(n) and n.role == "cop":
				most = maxi(most, R.up.filter(func(q: Variant) -> bool: return is_instance_valid(q) and q.role == "cop").size())
				low = minf(low, n.global_position.y)
				near = minf(near, n.global_position.distance_to(p.global_position))
		if p.arrest > 0.5:
			arrested = true
			break
	check("officers up here: %d, the lowest at %.1f, the nearest came to %.1f m, reached him %s" % [most, low, near, arrested], most >= 2 and low > 6.0 and arrested)
	p.arrest = 0.0
	Game.set_wanted(0)
	p.place(City.cell_pos(R.cell) + Vector3(0, 0.2, 42), 0.0)
	await secs(3.0)
	check("they have gone again", R.up.filter(func(q: Variant) -> bool: return is_instance_valid(q) and q.role == "cop").is_empty())


func h_roof_pics() -> void:
	await _roofs()
	var part := str(Settings.user_args.get("part", "0"))
	var all := _blocks()
	if part == "0":
		await _to_block(all[1])
		var c: Dictionary = R.climbs.filter(func(q: Dictionary) -> bool: return q.kind == "escape" and q.path[0].z > City.cell_pos(R.cell).z + 25.0)[0]
		p.place(c.path[0], atan2(-c.face.x, -c.face.z))
		await secs(0.6)
		await snap("foot")
		p.cam.set_foot_shot(3)
		await tap("interact")
		Input.action_press("fwd")
		for i in 5:
			await secs(1.1 if i else 0.7)
			await snap("climb%d" % i)
		Input.action_press("sprint")
		await until(func() -> bool: return R.climb.is_empty(), 20.0)
		Input.action_release("fwd")
		Input.action_release("sprint")
		await secs(0.5)
		await snap("top")
		p.cam.yaw = PI * 0.5
		await secs(0.4)
		await snap("roof_west")
	var kinds := [[1, 0, 11], [2, 12], [10, 3, 9], [6, 4, 7]][int(part)] as Array
	p.cam.set_foot_shot(1)
	for kind: int in kinds:
		await _to_block(all[kind])
		R._make_solid()
		await secs(0.3)
		for i in 3:
			var r: Dictionary = R.roofs[(i * 5 + 1) % R.roofs.size()]
			var q: Rect2 = r.rect
			p.place(Vector3(q.position.x + 0.8, r.top + 0.05, q.position.y + 0.8), -PI * 0.75)
			p.cam.pitch = -0.16
			await secs(0.6)
			await snap("k%d_%d" % [kind, i])


## What stands where a ladder begins.
func h_beneath() -> void:
	await _roofs()
	for q: Array in [[2, Vector3(180.66, 0, -65.85)], [1, Vector3(-80.78, 0, 145.85)], [3, Vector3(-223.85, 0, 1.7)]]:
		await _to_block(_blocks()[q[0]])
		var s := SphereShape3D.new()
		s.radius = 0.5
		var u := PhysicsShapeQueryParameters3D.new()
		u.shape = s
		u.transform.origin = q[1] + Vector3.UP * 0.8
		u.collision_mask = 1 | 2
		for h: Dictionary in p.get_world_3d().direct_space_state.intersect_shape(u, 8):
			var o: Node = h.collider
			var cs: Node = o.shape_owner_get_owner(o.shape_find_owner(h.shape)) if o is CollisionObject3D and o.get_shape_owners().size() else null
			print("UNDER %s %s %s %s size %s at %s" % [q, o, o.get_path(), cs, cs.shape.get("size") if cs is CollisionShape3D else "", (cs as Node3D).global_position if cs is Node3D else ""])


## Over the boards and the pipe, both ways; something heavy dropped on somebody; somebody thrown onto somebody.
func h_planks() -> void:
	var only := str(Settings.user_args.get("part", "")) == "1"
	await _roofs()
	var all := _blocks()
	for kind: int in ([] if only else [0, 2, 10, 12]):
		await _to_block(all[kind])
		R._make_solid()
		var done := 0
		for i in R.roofs.size():
			for j: int in R.roofs[i].next:
				if not Roofs.meets(R.roofs[i].rect, R.roofs[j].rect).is_empty():
					continue
				var way := R.hop(i, j, Vector3(R.roofs[i].rect.get_center().x, 0, R.roofs[i].rect.get_center().y))
				var d := signf(way[4].x - way[1].x)
				p.place(way[1] + Vector3.UP * 0.05, atan2(-d, 0.0))
				await secs(0.1)
				Input.action_press("fwd")
				var low := 99.0
				for f in 420:
					await get_tree().physics_frame
					low = minf(low, p.global_position.y)
					if R.roof_at(p.global_position, -0.5) == j:
						break
				Input.action_release("fwd")
				await secs(0.1)
				check("kind %d, %d to %d: on %d, lowest %.2f of %.2f" % [kind, i, j, R.roof_at(p.global_position), low, R.roofs[i].top], R.roof_at(p.global_position) == j and low > float(R.roofs[i].top) - 0.3)
				done += 1
		check("kind %d has %d ways over" % [kind, done], done >= 2)
	await _to_block(all[1])
	R._make_solid()
	var r: Dictionary = R.roofs.filter(func(q: Dictionary) -> bool: return q.kinds[0] == "street")[0]
	var o := -1.0 if City.turned(R.cell) else 1.0
	var edge := Vector3(r.rect.end.x - 1.0, r.top, r.rect.end.y if o > 0.0 else r.rect.position.y) # the street side, clear of the fire escape
	var n := somebody(Vector3(edge.x, 0.2, edge.z + 1.4 * o))
	p.place(edge + Vector3(0, 0.05, -1.0 * o), PI if o > 0.0 else 0.0)
	await secs(0.2)
	var j := Junk.make("wooden_crate_01", edge + Vector3(0, 1.4, 1.4 * o))
	if j.get_parent() == null:
		main.session.add_child(j)
	j.release(Vector3.ZERO, Vector3.ONE, true)
	await secs(2.6)
	check("something dropped from %.0f m on their head: %s, it lies at %s, they stand at %s" % [r.top, Npc.S.keys()[n.state], j.global_position, n.global_position], n.state == Npc.S.DOWN)
	var m := somebody(Vector3(edge.x + 3.0, 0.2, edge.z + 2.0))
	var k := somebody(edge + Vector3(3.0, 0.1, -0.8))
	await secs(0.1)
	k.go_limp(60.0)
	await secs(0.3)
	p.place(edge + Vector3(3.0, 0.05, -1.2), PI)
	p.haul.pick(k)
	await secs(1.0)
	p.haul.drop()
	await secs(3.0)
	check("nobody worse than out cold: %s %s" % [Npc.S.keys()[k.state], k.lying_at()], k.state == Npc.S.DOWN and m.state != Npc.S.DRIVE)


# ---------------------------------------------------------------- the docks

var D: Docks


func _docks(house := {}, cash := 20000) -> void:
	await roam_with(house, cash)
	D = Docks.me
	main.session.weather.change = 1e9


func _pier(at: Vector3, yaw := 0.0) -> void:
	p.place(at, yaw)
	await secs(0.8)


## A car standing somewhere, with nobody in it.
func _car(kind: String, at: Vector3, yaw := 0.0) -> Vehicle:
	var v: Vehicle = main.session.traffic.spawn(kind, Transform3D(Basis(Vector3.UP, yaw), at), Color(0.4, 0.1, 0.1), {})
	v.locked = false
	v.has_alarm = false
	v.keep = true
	return v


func h_dock_pics() -> void:
	await _docks()
	var part := str(Settings.user_args.get("part", "0"))
	var W := Waterfront
	Docks.data().entry = Docks.data().no
	if part == "2":
		await _pier(Vector3(-20, 0.1, W.QUAY - 8.0), PI)
		var s := D.ship
		print("ship ", s.visible, " ", s.global_position, " ", s.is_visible_in_tree(), " ", Docks.data().clock, " ", D.active)
		for c in s.get_children():
			if c is MeshInstance3D:
				print(c.name, " ", c.get_aabb(), " ", c.is_visible_in_tree())
		await secs(4.0)
		look_from(Vector3(60, 5, 580), s.global_position)
		await secs(0.4)
		await snap("a")
		look_from(Vector3(-20, 3, 575), s.global_position)
		await secs(0.4)
		await snap("b")
		look_from(Vector3(-20, 30, 560), s.global_position)
		await secs(0.4)
		await snap("c")
		return
	if part == "0":
		await _pier(Vector3(W.GATE, 0.1, W.WALL - 14.0), PI)
		await secs(4.0)
		await snap("gate")
		look_from(Vector3(W.GATE - 9, 2.2, W.WALL - 9), Vector3(W.GATE + 4, 2.0, W.WALL + 6))
		await secs(0.4)
		await snap("gate_side")
		await _pier(Vector3(W.GATE, 0.1, W.WALL + 14.0), PI)
		p.cam.make_current()
		await snap("inside")
		look_from(Vector3(W.GATE, 26, W.WALL - 30), Vector3(0, 0, W.QUAY), 65.0)
		await secs(0.4)
		await snap("above")
		look_from(Vector3(70, 2.0, W.QUAY - 6), Vector3(-30, 5.0, W.QUAY + 10), 60.0)
		await secs(0.4)
		await snap("ship")
		look_from(Vector3(74, 3.0, W.WALL + 14), W.DESK + Vector3(0, 1, 2))
		await secs(0.4)
		await snap("shed")
		look_from(Vector3(20, 2.0, W.QUAY - 4), Vector3(60, 9.0, W.PAD_Z), 65.0)
		await secs(0.4)
		await snap("crane")
		look_from(Vector3(-60, 2.0, W.WALL + 12), Vector3(-10, 3.0, W.PAD_Z), 65.0)
		await secs(0.4)
		await snap("rows")
		look_from(Vector3(W.HOLE + 8, 2.0, W.WALL - 6), Vector3(W.HOLE, 1.0, W.WALL))
		await secs(0.4)
		await snap("hole")
	else:
		await _pier(Vector3(-20, 0.1, W.WALL + 14.0), PI)
		D.rent(5)
		var b: Dictionary = Docks.data().box
		for k: String in ["sedan", "coupe", "pickup"]:
			b.cars.append({"kind": k, "color": Color(0.35, 0.05, 0.05), "opts": {}, "hp": 90.0})
		D.mine.show_cars(b.cars)
		var at := D.door(D.mine)
		await secs(4.0)
		look_from(at + Vector3(2, 2.2, -7), at + Vector3(0, 1.6, 6))
		await secs(0.4)
		await snap("box_open")
		b.shut = true
		await secs(1.5)
		await snap("box_shut")
		var c := Crane.me
		p.cam.make_current()
		p.place(c.to_global(Crane.SEAT + Vector3(0.2, 0.05, 0.1)), PI)
		await secs(0.5)
		await snap("seat")
		await tap("interact")
		await secs(0.8)
		await snap("crane")
		c.set_at(Vector3(52, 7.0, W.PAD_Z - 2.0))
		await secs(0.8)
		await snap("crane_over")
		await tap("shove")
		Input.action_press("sprint")
		await secs(1.5)
		Input.action_release("sprint")
		await snap("crane_load")
		await tap("interact")
		var v := _car("sedan", Vector3(20, 0.2, W.QUAY + 5.0))
		look_from(Vector3(12, 2.4, W.QUAY - 1.5), Vector3(20, -1.0, W.QUAY + 5.0))
		await secs(2.0)
		await snap("sink1")
		await secs(3.0)
		await snap("sink2")
		if is_instance_valid(v):
			print("car at ", v.global_position)
		await _pier(Vector3(30, 0.1, W.QUAY + 2.0))
		p.cam.make_current()
		await secs(0.6)
		await snap("swim")


## Every way in, and who minds.
func h_dock_in() -> void:
	await _docks({}, 200)
	Engine.time_scale = 1.0
	var W := Waterfront
	var g := Vector3(W.GATE, 0.1, W.WALL - 2.5)
	await _pier(g, PI)
	await secs(0.5)
	check("the watchman's prompt '%s'" % p.prompt, p.prompt == "Pay the watchman $40")
	check("the arm is down", not D.gate_body.disabled)
	p.velocity = Vector3.ZERO
	Input.action_press("fwd")
	await secs(1.8)
	Input.action_release("fwd")
	check("nobody walks through the arm: %.1f" % (p.global_position.z - W.WALL), p.global_position.z < W.WALL + 1.4)
	await tap("shove")
	check("paid, $%d left" % Save.cash, Save.cash == 160 and Docks.allowed())
	await secs(1.5)
	check("the arm is up", D.gate_body.disabled)
	Input.action_press("fwd")
	await secs(3.0)
	Input.action_release("fwd")
	check("inside: %.1f" % (p.global_position.z - W.WALL), W.in_yard(p.global_position))
	# without a pass
	Docks.data().entry = -1
	D.guards[0].global_position = p.global_position + Vector3(5, 0, 0)
	await until(func() -> bool: return Game.wanted > 0, 25.0)
	check("somebody called the police: %d" % Game.wanted, Game.wanted == 1)
	Game.clear_heat() if Game.has_method("clear_heat") else Game.set_wanted(0)
	# in uniform
	await _pier(Vector3(W.HOLE, 0.2, W.WALL - 2.4), PI)
	face(Vector3(W.HOLE, 1.6, W.WALL + 10))
	Input.action_press("fwd")
	await secs(2.6)
	Input.action_release("fwd")
	check("through the hole: %.1f" % (p.global_position.z - W.WALL), p.global_position.z > W.WALL + 0.8)
	var w: Dictionary = Rooftops.me.more[0]
	await _pier(w.path[0] + Vector3(0, 0.05, 0), atan2(-w.face.x, -w.face.z))
	check("over the wall: '%s'" % p.prompt, p.prompt == str(w.name))
	await tap("interact")
	Input.action_press("fwd")
	await until(func() -> bool: return Rooftops.me.climb.is_empty(), 12.0)
	Input.action_release("fwd")
	await secs(0.5)
	check("over it: %.1f, %.1f high" % [p.global_position.z - W.WALL, p.global_position.y], W.in_yard(p.global_position) and p.global_position.y < 0.5)
	# by car through the arm
	Game.set_wanted(0)
	var v := _car("sedan", Vector3(W.GATE, 0.2, W.WALL - 24.0), PI)
	p.place(v.global_position + Vector3(2, 0, 0), 0.0)
	await secs(0.3)
	p._enter(v)
	await until(func() -> bool: return p.car == v, 3.0)
	v.linear_velocity = Vector3(0, 0, 13)
	Input.action_press("gas")
	await until(func() -> bool: return v.global_position.z > W.WALL + 8.0, 6.0)
	Input.action_release("gas")
	check("through the arm by car: %.1f, wanted %d" % [v.global_position.z - W.WALL, Game.wanted], v.global_position.z > W.WALL + 6.0 and D.has_meta("broken"))


## Rent, fill, close, sail, get paid. And everything that goes wrong with it.
func h_dock_box() -> void:
	await _docks({}, 3000)
	Engine.time_scale = 1.0
	var W := Waterfront
	var part := str(Settings.user_args.get("part", "0"))
	var d := Docks.data()
	d.entry = d.no
	await _pier(W.DESK + Vector3(0, 0.1, -1.2), PI)
	check("prompt '%s'" % p.prompt, p.prompt == "Pier office")
	D.rent(3)
	check("rented, $%d" % Save.cash, Save.cash == 2750 and D.mine != null)
	var b: Dictionary = d.box
	var want: String = d.wants[0]
	for k: String in [want, "limo", want, want, want]:
		var v := _car(k, D.door(D.mine) + Vector3(0, 0.25, 4.0), PI)
		await secs(1.6)
		var gone: bool = not is_instance_valid(v) or v.is_queued_for_deletion()
		check("%s: %d in it" % [k, b.cars.size()], gone == (k != "limo" and b.cars.size() <= 3 and (gone or b.cars.size() < 3)))
		if not gone:
			main.session.traffic.remove(v)
			await secs(0.1)
	check("three cars: %d" % b.cars.size(), b.cars.size() == 3)
	var one := Docks.value(b.cars[0])
	check("a set of three, $%d each, $%d in all" % [one, Docks.total()[0]], Docks.total()[0] >= one * 3 * 1.29)
	D.unload()
	await secs(0.6)
	check("one taken out: %d" % b.cars.size(), b.cars.size() == 2)
	# the doors
	await _pier(D.door(D.mine) + Vector3(3.0, 0.1, -1.4), 0.0)
	await secs(0.5)
	check("prompt '%s'" % p.prompt, p.prompt.begins_with("Close the doors"))
	await tap("shove")
	await secs(1.4)
	check("shut", b.shut and D.mine.shut > 0.95 and not D.mine.bar.disabled)
	# moved to another row, by the crane man
	if part == "1":
		Crane.me.set_at(Vector3(b.at.x + 6.0, Crane.TOP, W.PAD_Z))
	var row := int(b.row)
	var to := 0
	for i in 3:
		if i != row and D._is_free(i):
			to = i
	if part == "0":
		Crane.me.carry_at_once(D.mine, Vector3(W.ROWS[to], 0, W.PAD_Z))
		D.put_down(D.mine)
	else:
		Crane.me.order(D.mine, Vector3(W.ROWS[to], 0, W.PAD_Z))
		for i in 14:
			await secs(2.0)
			if Crane.me.job.is_empty():
				break
		await secs(1.0)
	check("moved from row %d to %s, %.1f off" % [row, b.row, absf(D.mine.global_position.x - W.ROWS[to])], b.row is int and int(b.row) == to)
	if part == "1":
		return
	# customs: the wrong row, then this one
	d.check = (to + 1) % 3
	D._customs()
	check("not this one: %d" % b.cars.size(), b.cars.size() == 2)
	# saved and read again
	Save.keep()
	var was := var_to_str(d)
	Save.fetch()
	check("the same after loading", var_to_str(Docks.data()) == was)
	d = Docks.data()
	b = d.box
	# she sails
	var cash := Save.cash
	var sum: int = Docks.total()[0]
	d.clock = 0.05
	await secs(0.3)
	check("paid $%d of $%d" % [Save.cash - cash, sum], Save.cash - cash == sum and d.box.is_empty() and D.mine == null and int(d.sent) == 1)
	await secs(8.0)
	check("she moves: %.0f" % D.ship.position.x, D.ship.position.x > -29.0)
	d.clock = -Docks.AWAY + 0.05
	await secs(0.3)
	check("another ship: %d, %s" % [d.no, d.wants], int(d.no) == 1 and d.wants.size() == 3 and D.ship.visible)
	# five now
	D.rent(5)
	b = d.box
	for i in 5:
		b.cars.append({"kind": "sedan", "color": Color.RED, "opts": {}, "hp": 100.0})
	D.mine.show_cars(b.cars)
	b.shut = true
	d.check = int(b.row)
	D._customs()
	check("customs took them all", b.cars.is_empty() and not b.shut)
	b.cars.append({"kind": "sedan", "color": Color.RED, "opts": {}, "hp": 100.0})
	b.shut = false
	d.checked = true
	d.clock = 0.05
	cash = Save.cash
	await secs(0.3)
	check("open doors: she leaves without it", Save.cash == cash and d.box.cars.size() == 1)
	b.shut = true
	var n := somebody(D.mine.to_global(Vector3(0, 0.2, 3)))
	d.clock = 0.05
	await secs(0.3)
	check("with somebody in it: not loaded", Save.cash == cash and not d.box.is_empty() and not b.shut)
	check("and the crane leaves it alone: '%s'" % D.mine.refuses(), D.mine.refuses() != "")
	n.queue_free()


## Cars, people, Danny and Nick in the harbor.
func h_dock_wet() -> void:
	await _docks({}, 1000)
	Engine.time_scale = 1.0
	var W := Waterfront
	Docks.data().entry = Docks.data().no
	await _pier(Vector3(30, 0.1, W.QUAY - 6.0), PI)
	calm(200.0)
	if str(Settings.user_args.get("part", "0")) == "1":
		await _wet_cars()
		return
	if str(Settings.user_args.get("part", "0")) == "2":
		await _wet_nick()
		return
	if str(Settings.user_args.get("part", "0")) == "3":
		await _wet_folk()
		return
	var n := somebody(Vector3(40, 0.2, W.QUAY + 4.0))
	await secs(1.0)
	check("afloat", n.has_meta("afloat"))
	await until(func() -> bool: return not is_instance_valid(n) or not n.has_meta("afloat"), 25.0)
	await secs(1.0)
	check("back on the quay: %s" % n.lying_at(), is_instance_valid(n) and n.lying_at().z < W.QUAY and n.lying_at().y > -0.3)
	await until(func() -> bool: return n.state != Npc.S.DOWN, 30.0)
	check("and up again", n.state != Npc.S.DOWN)


func _wet_nick() -> void:
	var W := Waterfront
	p.place(Vector3(30, -0.5, W.QUAY + 3.0), 0.0)
	await secs(1.5)
	check("swimming at %.1f" % p.global_position.y, Harbor.swimming())
	await until(func() -> bool: return not Harbor.swimming() and Rooftops.me.climb.is_empty(), 40.0)
	await secs(0.6)
	check("out by himself: %s, %.0f left" % [p.global_position, p.hp], p.global_position.z < W.QUAY and p.global_position.y > -0.1)


func _wet_cars() -> void:
	var W := Waterfront
	var v := _car("sedan", Vector3(20, 0.3, W.QUAY - 12.0), PI)
	await secs(0.3)
	p._enter(v)
	await until(func() -> bool: return p.car == v, 3.0)
	v.global_position = Vector3(20, 0.5, W.QUAY + 4.0)
	await until(func() -> bool: return p.car == null, 8.0)
	check("out of the sinking car", p.car == null and Harbor.swimming())
	await until(func() -> bool: return not is_instance_valid(v), 16.0)
	check("the car is gone", not is_instance_valid(v))
	await until(func() -> bool: return not Harbor.swimming() and Rooftops.me.climb.is_empty(), 40.0)
	check("out again", p.global_position.z < W.QUAY + 0.2)
	var tow: Vehicle = main.session.traffic.tow
	tow.wake()
	tow.global_position = Vector3(64, 0.5, W.QUAY + 6.0)
	await until(func() -> bool: return tow.global_position.z < W.WALL, 18.0)
	check("the truck is back in the yard, %.0f, %s %s" % [tow.hp, tow.global_position, Mission.YARD], tow.global_position.distance_to(Mission.YARD) < 6.0)


## Somebody asleep in the back of a car that goes in, and Danny.
func _wet_folk() -> void:
	var W := Waterfront
	var c := _car("sedan", Vector3(64, 0.5, W.QUAY + 6.0), PI)
	var n := somebody(Vector3(64, 0.2, W.QUAY - 8.0))
	n.go_limp(60.0)
	var haul := p.haul
	haul._lay(n, {"node": c, "where": "back", "parts": []}, 0)
	check("lying in the car: %s" % n.lies_at, n.lies_in == c)
	await until(func() -> bool: return n.lies_in == null, 14.0)
	check("washed out of it", n.lies_in == null and is_instance_valid(n))
	await until(func() -> bool: return not n.has_meta("afloat") and not n.held, 25.0)
	check("on the quay: %s" % n.lying_at(), n.lying_at().z < W.QUAY and n.lying_at().y > -0.3)
	var d := somebody(Vector3(74, 0.2, W.QUAY + 5.0))
	d.nick = "danny"
	await secs(1.0)
	check("Danny swims: %s" % d.global_position, d.has_meta("afloat") and d.state != Npc.S.DOWN)
	await until(func() -> bool: return not d.has_meta("afloat"), 25.0)
	check("and is out: %s, hp %.0f" % [d.global_position, d.hp], d.global_position.z < W.QUAY and d.global_position.y > -0.2 and d.state != Npc.S.DOWN)


## The crane: how far it goes, what it holds, and what it drops.
func h_dock_crane() -> void:
	await _docks({}, 1000)
	Engine.time_scale = 1.0
	var W := Waterfront
	var c := Crane.me
	Docks.data().entry = Docks.data().no
	await _pier(c.climb.path[0] + Vector3(0, 0.05, 0), PI)
	check("prompt '%s'" % p.prompt, p.prompt == "Climb up to the crane")
	await tap("interact")
	Input.action_press("fwd")
	await until(func() -> bool: return Rooftops.me.climb.is_empty(), 25.0)
	Input.action_release("fwd")
	await secs(0.5)
	check("up at %.1f: '%s'" % [p.global_position.y, p.prompt], p.global_position.y > 12.0 and p.prompt == "Work the crane")
	await tap("interact")
	check("sitting", c.seated)
	for q: Array in [["left", 1.0], ["right", -1.0]]:
		var x := c.position.x
		Input.action_press(q[0])
		await secs(2.0)
		Input.action_release(q[0])
		check("%s: %.1f m" % [q[0], c.position.x - x], (c.position.x - x) * q[1] > 4.0)
		await secs(1.2)
	c.set_at(Vector3(500, 13, 900))
	check("the ends: %s" % c.at(), c.at().x <= Crane.EAST and c.at().z <= Crane.SOUTH)
	c.set_at(Vector3(52, 9.0, W.PAD_Z - 2.0))
	Input.action_press("handbrake")
	await secs(2.5)
	Input.action_release("handbrake")
	await secs(0.5)
	check("down on the stack, %.2f: '%s'" % [c.at().y, p.prompt], p.prompt == "Grab the container")
	await tap("shove")
	var got := c.load
	Input.action_press("sprint")
	await secs(2.5)
	Input.action_release("sprint")
	check("lifted: %.1f" % (got.global_position.y if got else 0.0), got != null and got.global_position.y > 4.0)
	# across the way in
	c.set_at(Vector3(W.GATE, 9.0, W.WALL + 16.0))
	await secs(0.5)
	await tap("shove")
	await until(func() -> bool: return c.falling.is_empty(), 4.0)
	check("dropped across the road: %.2f high" % got.global_position.y, absf(got.global_position.y) < 0.1)
	# a police car with two in it
	var v: Vehicle = main.session.police.make_unit("marked", Transform3D(Basis.IDENTITY, Vector3(14, 0.2, W.QUAY - 14.0)))
	v.keep = true
	await secs(0.6)
	c.set_at(v.global_position + Vector3(0, float(v.d.height) + 0.2, 0))
	await secs(0.6)
	check("prompt '%s'" % p.prompt, p.prompt.begins_with("Grab the"))
	await tap("shove")
	Input.action_press("sprint")
	await secs(2.0)
	Input.action_release("sprint")
	check("the car hangs at %.1f" % v.global_position.y, c.load == v and v.global_position.y > 2.5)
	await tap("shove")
	await secs(2.0)
	check("and stands again: %.1f" % v.global_position.y, v.global_position.y < 0.6 and not v.hitched)
	# into the water
	c.set_at(Vector3(66, 2.8, W.PAD_Z + 12.0))
	await secs(0.4)
	await tap("shove")
	got = c.load
	check("another one", got is Docks.Box)
	Input.action_press("sprint")
	await secs(1.5)
	Input.action_release("sprint")
	c.set_at(Vector3(80, 9.0, Crane.SOUTH))
	await secs(0.5)
	await tap("shove")
	await secs(4.0)
	check("sunk", not is_instance_valid(got))
	await tap("interact")
	check("out of the seat", not c.seated and p.global_position.y > 12.0)


## Frame rate on a roof and at the docks: --at=roof, yard, quay
func h_perf_out() -> void:
	await _docks()
	Docks.data().entry = Docks.data().no
	var at := str(Settings.user_args.get("at", "quay"))
	if at == "roof":
		R = Rooftops.me
		await _to_block(_blocks()[1])
		R._make_solid()
		var r: Dictionary = R.roofs[0]
		p.place(Vector3(r.rect.get_center().x, r.top + 0.1, r.rect.get_center().y), 0.0)
	else:
		p.place(Vector3(20, 0.1, Waterfront.QUAY - 8.0) if at == "quay" else Vector3(Waterfront.GATE, 0.1, Waterfront.WALL + 12.0), PI)
		D.rent(5)
	await secs(6.0)
	measure(true)
	for i in 420:
		await get_tree().process_frame
		p.cam.yaw += TAU / 420.0
	measure(false, "out " + at)


# ---------------------------------------------------------------- the bank and the precinct

## A place in the bank or the precinct, in the city.
func bk(u: float, v: float, y := 0.0) -> Vector3:
	return Badge.ground(Halls.BANK, Halls.bank(u, v, y))


func st(u: float, v: float, y := 0.0) -> Vector3:
	return Badge.ground(Halls.STATION, Halls.station(u, v, y))


func h_halls() -> void:
	await _roofs()
	var part := str(Settings.user_args.get("part", "0"))
	var shots: Array = []
	if part == "0":
		p.place(bk(12.0, -9.0, 0.2), 0.0)
		shots = [["front", bk(4.0, -17.0, 2.2), bk(13.0, 0.0, 4.0)], ["door", bk(12.0, -5.0, 1.8), bk(12.0, 0.0, 2.6)], ["hall", bk(3.0, 1.4, 1.8), bk(14.0, 8.0, 2.0)], ["hall2", bk(22.5, 2.0, 1.8), bk(8.0, 8.0, 2.2)], ["counter", bk(2.4, 8.4, 1.8), bk(14.0, 9.4, 1.5)], ["vault", bk(12.0, 8.0, 1.8), bk(12.0, 13.0, 1.2)]]
	elif part == "1":
		p.place(bk(12.0, 19.0, 0.2), 0.0)
		shots = [["guards", bk(5.5, 11.0, 1.8), bk(1.5, 13.0, 1.2)], ["staff", bk(17.5, 11.0, 1.8), bk(22.5, 13.0, 1.2)], ["back", bk(4.0, 24.0, 2.4), bk(14.0, 14.0, 2.0)], ["roof", bk(2.0, 2.0, 10.5), bk(14.0, 11.0, 7.3)], ["office", bk(18.0, 9.2, 1.8), bk(23.0, 7.0, 1.2)], ["air", bk(12.0, 34.0, 26.0), bk(12.0, 8.0, 5.0)]]
	else:
		p.place(st(12.0, -9.0, 0.2), 0.0)
		shots = [["front", st(4.0, -15.0, 2.2), st(12.0, 0.0, 3.6)], ["desk", st(12.0, 0.8, 1.8), st(11.6, 6.0, 1.4)], ["hall", st(18.8, 1.0, 1.8), st(8.0, 6.0, 1.2)], ["records", st(16.8, 8.8, 1.8), st(16.0, 13.0, 1.0)], ["squad", st(6.6, 8.8, 1.8), st(10.0, 13.0, 1.0)], ["back", st(18.0, 22.0, 2.2), st(12.0, 14.0, 3.0)]]
	await secs(2.0)
	for s: Array in shots:
		look_from(s[1], s[2], 70.0)
		await secs(0.35)
		await snap(s[0])


## The bank in Free Roam, from a look inside to the money in the yard: --way=front/roof/wall --danny=carry/engine/watch --ruth=plans/phone --seed=N.
func h_bank() -> void:
	var a := Settings.user_args
	a["bank"] = "1"
	var way := str(a.get("way", "front"))
	await roam_with({"own": true, "fix": all_fixed(), "clothes": ["work", "uniform"], "wear": "uniform" if way == "front" else "work", "bank": {"prep": {}, "way": "front", "seed": int(a.get("seed", "7")), "until": 0.0, "danny": "carry", "ruth": "phone", "looked": {}, "done": 0}})
	calm(900.0)
	main.session.police.checks.clear()
	Badge.me.quiz_cd = 1e9
	var c: Crimes = main.session.mission.crimes
	c._place_all()
	var d := CrimeBank.data()
	var cash := Save.cash
	await _afoot(Bank.at(12.0, -1.6))
	face(Bank.at(12.0, 3.0))
	await secs(1.0)
	check("at the door: '%s'" % p.prompt, p.prompt == "Have a look round inside first")
	p.place(Bank.at(12.0, 4.0), 0.0)
	await secs(6.5)
	check("looked round: %s, it is open: %s" % [d.looked, Bank.me.is_open()], d.looked.has("in"))
	await snap("public")
	await _afoot(Bank.at(12.0, -1.6))
	await secs(0.5)
	check("still no plan: '%s'" % p.prompt, "Plan it first" in p.prompt)
	var e := {}
	for g: Dictionary in Tips.entries():
		for q: Dictionary in g.rows:
			if q.id == "job_bank":
				e = q
	check("on the wall: %s" % [e.get("facts")], not e.is_empty())
	CrimeBank.page()
	await secs(0.3)
	await snap("page")
	d.way = way
	d.set = true
	d.danny = str(a.get("danny", "carry"))
	d.ruth = str(a.get("ruth", "phone"))
	main.menus.clear()
	Game.set_mode(Game.Mode.PLAY)
	await secs(0.5)
	print("     tonight: ", CrimeBank.tonight(), " prompt '", p.prompt, "'")
	var tow: Vehicle = main.session.traffic.tow
	_jump(tow, Bank.at(-14.0, -6.5, 0.0), Bank.way(1, 0))
	await tap("shove")
	await secs(0.5)
	check("started: %s" % c.active, c.active is CrimeBank)
	var t := 0
	var began: float = Game.stats.time
	while c.active and t < 400:
		t += 1
		p.hp = 100.0
		p.arrest = 0.0
		if c.active.failed != "":
			print("     failed: ", c.active.failed)
		var b := c.active as CrimeBank
		if b.stage == "load" and way != "wall" and d.danny != "engine" and Crime.flat(tow.global_position, Bank.at(12, 17)) > 24.0:
			await _in_car(tow)
			_jump(tow, Bank.at(Halls.PLATE, 14.0 + 2.0 + tow.d.length * 0.5, 0.0), Bank.way(0, 1))
			await secs(0.6)
			await _afoot(Bank.at(12.0, 12.4))
		await play_crime(c.active)
	print("     took %.0f s of play, wanted %d" % [Game.stats.time - began, Game.wanted])
	check("paid $%d" % (Save.cash - cash), Save.cash - cash > 1000)
	check("shut now for %.0f s" % float(d.until), not CrimeBank.rested() and Bank.me.shut and Bank.me.job == null)
	check("nothing left on the truck", CrimeBank._shown(tow).is_empty())
	check("new plan needed", not d.looked.has("in"))
	print("     Danny: out %s lent %s man %s" % [Sidekick.along(), Helper.me.side.lent, Helper.me.man])
	await _afoot(Bank.at(12.0, -1.6))
	await secs(0.8)
	check("come back later: '%s'" % p.prompt, "counting" in p.prompt)
	d.until = 1.0
	await secs(2.0)
	check("open again: %s, '%s'" % [Bank.me.is_open(), p.prompt], "look round" in p.prompt)
	print("RESULT bank %s: %d bad" % [way, bad])


## Hit somebody at speed, stop a good way on, and stay in the car: Danny goes back for them. --far=metres --kind=sedan/tow
func h_struck() -> void:
	await roam_with({"own": true, "fix": {"hand": 1}}, 9000)
	calm(600.0)
	main.session.police.set_physics_process(false)
	var side: Sidekick = Helper.me.side
	var danny := Helper.me.man
	var kind := str(Settings.user_args.get("kind", "sedan"))
	var far := float(Settings.user_args.get("far", "60"))
	side.start()
	var z := -36.8
	var v: Vehicle = main.session.traffic.tow if kind == "tow" else main.session.traffic.spawn(kind, Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(60.0, 0.05, z)), Color(0.12, 0.1, 0.2), {})
	main.session.mission._move_car(v, Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(60.0, 0.3, z)))
	v.locked = false
	await _in_car(v)
	side._get_in(v, 1.0)
	await secs(1.0)
	var n := somebody(v.global_position + Vector3(-9.0, 0.1, 0.0), 0.0)
	n.keep = false
	var hit := Vector3.ZERO
	for i in 100:
		v.linear_velocity = Vector3(-15, v.linear_velocity.y, 0)
		await get_tree().physics_frame
		if n.state == Npc.S.DOWN:
			hit = n.global_position
			break
	Game.set_wanted(0)
	check("hit with the car", hit != Vector3.ZERO and n.mine and n.struck)
	for i in 900: # on to where the car comes to a stop
		if v.global_position.x < hit.x - far:
			break
		v.linear_velocity = Vector3(-15, v.linear_velocity.y, 0)
		await get_tree().physics_frame
	v.linear_velocity = Vector3.ZERO
	v.hold()
	await secs(0.5)
	print("     lies %.0f m behind the car" % n.lying_at().distance_to(v.global_position))
	var t := 0.0
	var stage := ""
	while t < 75.0 and not (n.lies_in == v and danny.state == Npc.S.DRIVE):
		await secs(0.1)
		t += 0.1
		v.linear_velocity *= Vector3(0, 1, 0)
		if int(t * 10.0) % 20 == 0 and is_instance_valid(n) and n.human.rag and side.job.is_empty():
			var by: Array = main.session.traffic.cars.filter(func(q: Variant) -> bool: return is_instance_valid(q) and q.global_position.distance_to(n.lying_at()) < 6.0).map(func(q: Vehicle) -> String: return "%s %.1f m %.1f m/s" % [q.kind, q.global_position.distance_to(n.lying_at()), q.linear_velocity.length()])
			print("     . lies at %s, moving %.1f, car %.1f m/s, still %.1f, near %s" % [n.lying_at().round(), n.human.speed(), v.linear_velocity.length(), side.still, by])
		var now := str(side.job.get("stage", "ride" if danny.state == Npc.S.DRIVE else "walk"))
		if now != stage:
			stage = now
			print("     %.1f s: %s, %.0f m from the car" % [t, stage, danny.global_position.distance_to(v.global_position)])
	check("Danny brought them in %.0f s, tied %s, lies %s" % [t, n.tied, n.lies_at], n.lies_in == v and n.tied)
	check("and sits beside me again, me still at the wheel", danny.state == Npc.S.DRIVE and p.car == v)
	print("RESULT struck: %d bad" % bad)


## One hit from any gun is enough: whoever it is, near and far, with his guard up, and halfway through a dodge.
func h_one_shot() -> void:
	await roam_with({"own": true, "arms": ["crowbar", "revolver", "pump", "beanbag"], "carry": ["revolver", "pump", "beanbag"]})
	main.session.police.set_physics_process(false)
	var at := Vector3(-24.0, 0.1, 36.5)
	for id: String in ["revolver", "pump", "beanbag"]:
		for q: Array in [["near", 3.0], ["guard up", 4.0], ["dodging", 4.0], ["big", 5.0], ["far", float(Arms.LIST[id].gone) - 2.0]]:
			Arms.own().shots = {id: 9}
			p.place(at, PI * 0.5)
			p.draw(id)
			var n := somebody(at + Vector3(-float(q[1]), 0.0, 0.0), 0.0)
			n.hp = 250.0 if q[0] == "big" else 100.0
			await secs(0.3)
			for i in 600:
				if Arms.loaded(id) > 0 and p.arms.loading <= 0.0:
					break
				if p.arms.loading <= 0.0:
					p.arms.reload()
				await secs(0.1)
			if n.moves == null:
				n.moves = Brawler.new(n.human)
			var had := Arms.loaded(id)
			var tries := 0
			while is_instance_valid(n) and n.state != Npc.S.DOWN and tries < 1:
				tries += 1
				n.cover = 5.0 if q[0] == "guard up" else 0.0
				n.moves.slip = 0.5 if q[0] == "dodging" else 0.0
				var from := p.cam.eye.origin # straight at them: aiming is not what this is about
				p.arms._land(from, (n.global_position + Vector3.UP * 1.05 - from).normalized(), id)
				await secs(0.1)
			check("%s, %s, %.0f m: down after %d" % [id, q[0], q[1], tries], is_instance_valid(n) and n.state == Npc.S.DOWN and n.mine)
			Game.set_wanted(0)
			if is_instance_valid(n):
				Game.world.crowd.npcs.erase(n)
				n.queue_free()
	print("RESULT one_shot: %d bad" % bad)


## Danny stays on his feet: police and others hitting him, a shot, a rope round his neck, and cars from every side, at every speed, in the open and between walls.
func h_unhurt() -> void:
	await roam_with({"own": true, "fix": {"hand": 1}, "arms": ["crowbar", "pump"], "carry": ["pump"]}, 9000)
	calm(900.0)
	main.session.police.set_physics_process(false)
	var side: Sidekick = Helper.me.side
	var danny := Helper.me.man
	var tr: Traffic = main.session.traffic
	var up := func() -> bool: return is_instance_valid(danny) and danny.state != Npc.S.DOWN and danny.human.rag.is_empty()
	check("it is him", Sidekick.is_him(danny))
	for role: String in ["cop", "thug", "ped"]:
		var n := somebody(danny.global_position + Vector3(1.2, 0, 0))
		n.role = role
		for i in 30:
			danny.take_hit(60.0, n.global_position, false, true, true, "bar", n)
		danny.take_hit(400.0, n.global_position, false, true, false, "shot", n)
		await secs(0.4)
		check("thirty blows and a shot from a %s" % role, up.call())
		main.session.crowd.npcs.erase(n)
		n.queue_free()
	danny.go_limp(20.0)
	danny._knock_out(Vector3.UP, Vector3.ZERO, "Head")
	check("nor any other way", up.call())
	side.start()
	var worst := 9.0
	var spots := [["street", Vector3(60.0, 0.15, -37.5)], ["sidewalk", Vector3(60.0, 0.2, -32.0)], ["yard", Vector3(19.0, 0.1, -20.0)]]
	for s: Array in spots:
		if str(Settings.user_args.get("spot", s[0])) != s[0]:
			continue
		for speed: float in [2.0, 8.0, 16.0, 28.0]:
			for from: int in 4:
				var at: Vector3 = s[1]
				p.place(at + (Vector3(8.0, 0.1, 8.0) if s[0] == "yard" else Vector3(0.0, 0.1, 6.0 if s[0] != "sidewalk" else -7.0)), 0.0)
				p.hp = 100.0
				side.trail.clear()
				side.lent = true # stands there, minding nothing
				danny.global_position = at
				await secs(0.05)
				var way: Vector3 = [Vector3.LEFT, Vector3.RIGHT, Vector3.FORWARD, Vector3.BACK][from]
				if s[0] != "yard" and from > 1:
					way = way.rotated(Vector3.UP, 1.1) # slantwise over the curb
				var gap := minf(13.0, 5.0 + speed * 0.4)
				var v: Vehicle = tr.spawn(["sedan", "van", "garbage", "coupe"][from], Transform3D(Basis.looking_at(way), at - way * gap + Vector3.UP * 0.1), Color(0.2, 0.1, 0.1), {})
				var least := 9.0
				for i in int((gap + 5.0) / speed * 60.0):
					v.linear_velocity = Vector3(way.x * speed, v.linear_velocity.y, way.z * speed)
					v.angular_velocity = Vector3.ZERO
					await get_tree().physics_frame
					var l := v.to_local(danny.global_position)
					least = minf(least, maxf(absf(l.x) - float(v.d.half_width), absf(l.z) - float(v.d.length) * 0.5))
				worst = minf(worst, least)
				if not up.call() or least < 0.0:
					check("%s, %.0f m/s, way %d: nearest %.2f m" % [s[0], speed, from, least], false)
				tr.remove(v)
		check("%s: every car missed him" % s[0], up.call())
	side.lent = false
	print("     nearest any car came: %.2f m" % worst)
	side.home()
	await secs(0.5)
	check("still him on the walk back", Sidekick.is_him(danny))
	print("RESULT unhurt: %d bad" % bad)


## Danny left in awkward places all over the city, and the player some way off: how long until he is there? --seed=N --n=how many
func h_stuck() -> void:
	await roam_with({"own": true, "fix": {"hand": 1}}, 9000)
	calm(9000.0)
	main.session.police.set_physics_process(false)
	var side: Sidekick = Helper.me.side
	var danny := Helper.me.man
	side.start()
	var rng := RandomNumberGenerator.new()
	rng.seed = int(Settings.user_args.get("seed", "1"))
	var space := p.get_world_3d().direct_space_state
	var ground := func(at: Vector3) -> Vector3: # the street, a sidewalk, a yard: not a roof
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(at + Vector3.UP * 2.2, at + Vector3.DOWN * 1.0, 1))
		return hit.position if hit and hit.normal.y > 0.9 and hit.position.y < 0.4 and hit.position.y > -0.2 else Vector3.INF
	var times := []
	var slow := []
	var cell := Vector2i(-99, -99)
	for i in int(Settings.user_args.get("n", "24")):
		if i % 6 == 0: # another block
			cell = Vector2i(rng.randi_range(-4, 4), rng.randi_range(-3, 3))
			p.place(City.cell_pos(cell) + Vector3(0, 0.3, 36.0), 0.0)
			danny.global_position = p.global_position + Vector3(1, 0, 0)
			await secs(1.0)
		var a := Vector3.INF
		var b := Vector3.INF
		for k in 200:
			if a == Vector3.INF:
				a = ground.call(City.cell_pos(cell) + Vector3(rng.randf_range(-44, 44), 0.2, rng.randf_range(-40, 40)))
			if a != Vector3.INF:
				b = ground.call(a + Vector3(rng.randf_range(-22, 22), 0.2, rng.randf_range(-22, 22)))
				if b != Vector3.INF and a.distance_to(b) > 9.0 and side.ways.fits(danny, b):
					break
				b = Vector3.INF
		if a == Vector3.INF or b == Vector3.INF:
			continue
		if i % 3 == 0: # in the middle of a parked car
			var near: Array = main.session.traffic.cars.filter(func(v: Variant) -> bool: return is_instance_valid(v) and v.driver == null and v.global_position.distance_to(b) < 30.0 and v.global_position.distance_to(b) > 6.0)
			if near:
				a = near[rng.randi() % near.size()].global_position
		p.place(b + Vector3.UP * 0.05, 0.0)
		side.trail.clear()
		side.job = {}
		danny.global_position = a
		danny.reset_physics_interpolation()
		side.ways.over = 0.0
		side.ways.reset()
		var t := 0.0
		while t < 30.0 and danny.global_position.distance_to(b) > 3.8:
			await secs(0.1)
			t += 0.1
		times.append(t)
		print("     %d: %.1f s for %.0f m%s" % [i, t, a.distance_to(b), ", out of a car" if i % 3 == 0 else ""])
		if t >= 14.0:
			slow.append("%.0f s from %s to %s, at %s" % [t, a.round(), b.round(), danny.global_position.round()])
	times.sort()
	print("     %d trips: middle %.1f s, longest %.1f s" % [times.size(), times[times.size() / 2], times[-1]])
	for q: String in slow:
		print("     slow: ", q)
	check("he always gets there", times[-1] < 22.0)
	print("RESULT stuck: %d bad" % bad)


## Can the bank's roof be reached on foot, and can the truck get into its yard and out again?
func h_reach() -> void:
	await _roofs()
	for k: Vector2i in [Halls.BANK, Halls.STATION]:
		await _to_block(k)
		var got := {}
		var open: Array = []
		for c: Dictionary in R.climbs:
			if int(c.low) < 0 and not got.has(int(c.high)):
				got[int(c.high)] = str(c.kind)
				open.append(int(c.high))
		while not open.is_empty():
			var i: int = open.pop_front()
			var a: Dictionary = R.roofs[i]
			for j in R.roofs.size():
				if got.has(j):
					continue
				var b: Dictionary = R.roofs[j]
				var gap := Vector2(maxf(0.0, maxf(b.rect.position.x - a.rect.end.x, a.rect.position.x - b.rect.end.x)), maxf(0.0, maxf(b.rect.position.y - a.rect.end.y, a.rect.position.y - b.rect.end.y)))
				var how := ""
				if R.climbs.any(func(c: Dictionary) -> bool: return (c.low == i and c.high == j) or (c.high == i and c.low == j)):
					how = "ladder from %d" % i
				elif j in a.next:
					how = "steps over from %d" % i
				elif gap.length() < 8.1 and b.top < a.top + 0.6 and b.top > a.top - 9.0:
					how = "jump of %.1f m, %.1f down, from %d" % [gap.length(), a.top - b.top, i]
				if how != "":
					got[j] = how
					open.append(j)
		for i in R.roofs.size():
			print("     %s roof %d %s top %.1f%s: %s" % [k, i, R.roofs[i].rect, R.roofs[i].top, " BANK" if R.roofs[i].has("bank") else "", got.get(i, "no way")])
		check("%s: every roof can be reached" % k, got.size() == R.roofs.size())
	# the tow truck, from the yard behind the bank to the streets
	await _to_block(Halls.BANK)
	var q := PhysicsShapeQueryParameters3D.new()
	var s := BoxShape3D.new()
	s.size = Vector3(3.2, 1.4, 3.2)
	q.shape = s
	q.collision_mask = 1
	var space := p.get_world_3d().direct_space_state
	var from := Vector2i(0, 0)
	var at0 := Bank.at(12.0, 19.0)
	var seen := {from: true}
	var todo: Array[Vector2i] = [from]
	var outs := {}
	while not todo.is_empty() and seen.size() < 9000:
		var c: Vector2i = todo.pop_front()
		var here := at0 + Vector3(c.x, 1.3, c.y)
		var z := here.z - City.cell_pos(Halls.BANK).z
		if absf(z) > 38.0:
			outs["south at x %.0f" % (here.x - City.cell_pos(Halls.BANK).x) if z > 0.0 else "north at x %.0f" % (here.x - City.cell_pos(Halls.BANK).x)] = true
			continue
		for o: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var n: Vector2i = c + o
			if seen.has(n):
				continue
			seen[n] = true
			q.transform = Transform3D(Basis.IDENTITY, at0 + Vector3(n.x, 1.3, n.y))
			if space.intersect_shape(q, 1).is_empty():
				todo.append(n)
	print("     room for the truck: %d m2, out %s" % [seen.size(), outs.keys()])
	check("the truck gets out of the bank's yard", not outs.is_empty())
	print("RESULT reach: %d bad" % bad)


## Everybody who goes free is told about in the corner, by name, whichever way it came about.
func h_gone() -> void:
	await roam_with({"own": true})
	main.session.police.set_physics_process(false)
	var said: Array[String] = []
	Game.notice.connect(func(t: String) -> void: said.append(t))
	p.place(Vector3(City.PX * 2.0, 0.3, 32.0), 0.0) # well away from the garage
	await secs(1.0)
	var all: Array[Npc] = []
	for i in 4:
		var n: Npc = main.session.crowd.npcs[i]
		n.keep = true
		n.place_down(p.global_position + Vector3(2.0 + i, 0, 0)) if n.has_method("place_down") else n._knock_out(Vector3.UP, Vector3.UP, "Spine")
		all.append(n)
	await secs(2.0)
	for n in all:
		p.grab.tie(n)
		Folks.file(n)
	var names := all.map(func(n: Npc) -> String: return Folks.first(n.get_meta("file")))
	Grab.let_go(all[0])
	await secs(0.3)
	print("     ", said)
	check("one, let go by hand", said.size() > 0 and said[-1].begins_with(names[0] + " is free"))
	await get_tree().create_timer(5.5, true, false, true).timeout
	Grab.let_go(all[1])
	Grab.let_go(all[2])
	await secs(0.3)
	print("     ", said[-1])
	check("two at once share a line", names[1] in said[-1] and names[2] in said[-1] and "are free" in said[-1])
	await get_tree().create_timer(5.5, true, false, true).timeout
	all[3].keep = false
	all[3].held = false
	p.place(p.global_position + Vector3(264.0, 0.3, 0.0), 0.0)
	await secs(3.0)
	if is_instance_valid(all[3]):
		print("     still there: state %d keep %s held %s gap %.0f tied %s listed %s" % [all[3].state, all[3].keep, all[3].held, main.session.crowd.player_gap(all[3].global_position), all[3].tied, all[3] in main.session.crowd.npcs])
	print("     ", said[-1])
	check("found by somebody", said.any(func(t: String) -> bool: return t.begins_with("Somebody found %s" % names[3])))
	print("RESULT gone: %d bad" % bad)


## Takes a car of each --kinds apart down to the shell and photographs it on the way. --part picks one, --pics=0 only counts.
## A car half taken apart must never be stuck in the garage. --what=reach, giveup, street, yard or watched
func h_husk() -> void:
	if str(Settings.user_args.get("what", "")) == "mine": # a copy of a real save: whatever was begun in there is within reach again
		Save.fetch()
		await _free_roam()
		await secs(5.0)
		var cars: Array = main.session.traffic.cars.filter(func(c: Variant) -> bool: return is_instance_valid(c) and c.has_meta("slot") and not Work.off(c).is_empty())
		for c: Vehicle in cars:
			print("     %s, %d off, at %s, keep %s, in the hall %s" % [c.kind, Work.off(c).size(), c.global_position, Work.kept(c), Garage.inside(c.global_position)])
		var next: Vehicle = main.session.mission.crimes._strippable()
		check("the bench goes on with one of the %d begun: %s" % [cars.size(), next.kind if next else "none"], next in cars)
		var many := Save.garage.size()
		for c: Vehicle in cars:
			main.session.mission.garage.let_go(c)
		check("given up, the spaces are free: %d, then %d" % [many, Save.garage.size()], Save.garage.size() == many - cars.size())
		print("RESULT husk mine: %d bad" % bad)
		return
	await roam_with({"own": true})
	calm(9000.0)
	main.session.police.set_physics_process(false)
	var tr: Traffic = main.session.traffic
	var g: Garage = main.session.mission.garage
	var cr: Crimes = main.session.mission.crimes
	var what := str(Settings.user_args.get("what", "reach"))
	var make := func(i: int, off: Array) -> Vehicle:
		var c := tr.spawn("luxury", Transform3D(Basis.IDENTITY, Garage.bay(i) + Vector3.UP * 0.07), Color(0.2, 0.03, 0.03), {})
		c.stolen = true
		c.locked = not off.is_empty()
		CrimeChop.bare(c, off)
		return c
	p.place(Garage.BENCH + Vector3(0, 0.2, 1.4), 0.0)
	var whole: Vehicle = make.call(2, [])
	var husk: Vehicle = make.call(8, ["hood", "engine", "wheel0", "wheel1"])
	await secs(2.5)
	check("both are kept: %d" % Save.garage.size(), husk.has_meta("slot") and whole.has_meta("slot"))
	match what:
		"reach":
			check("the whole one is nearer to the bench", whole.global_position.distance_to(Garage.BENCH) < husk.global_position.distance_to(Garage.BENCH))
			check("the bench goes on with the one begun", cr._strippable() == husk)
			Work.mark(husk, true)
			check("not when it is marked keep", cr._strippable() == whole)
			Work.mark(husk, false)
			cr.begin("chop", {"car": husk})
			await secs(0.5)
			await tap("shove")
			await secs(1.0)
			check("the rest is sent away from the bench: '%s'" % p.prompt, not is_instance_valid(husk) or not husk.has_meta("slot"))
		"giveup":
			g.let_go(husk)
			check("off the list", not husk.has_meta("slot") and Save.garage.size() == 1)
			p.place(Garage.BENCH + Vector3(0, 0.2, 1.4), 0.0) # with the back to the hall
			await until_gone(husk, 8.0)
			check("and gone from the hall", not is_instance_valid(husk))
			g.let_go(whole)
			await secs(3.0)
			check("a whole one still stands there", is_instance_valid(whole))
		"street":
			husk.global_position = Vector3(18.0, 0.1, -42.0)
			whole.global_position = Vector3(26.0, 0.1, -42.0)
			await secs(2.0)
			check("near me it is still mine", husk.has_meta("slot") and husk.get_meta("slot").out)
			p.place(Vector3(18.0, 0.2, -42.0) + Vector3(150, 0, 0), 0.0)
			await until_gone(husk, 8.0)
			check("left behind, it is gone", not is_instance_valid(husk))
			check("the whole one is still mine", is_instance_valid(whole) and whole.has_meta("slot") and Save.garage.size() == 1)
		"yard":
			var seen := []
			for c: Vehicle in [whole, husk]:
				c.global_position = Vector3(18.0, 0.1, -14.0)
				await secs(1.2)
				main.session.mission.dropped(c)
				await secs(1.5)
				seen.append(Game.mode != Game.Mode.PLAY)
				Game.set_mode(Game.Mode.PLAY)
				c.global_position = Vector3(10.0, 0.1, -24.0)
				await secs(0.5)
			check("asked about the one with pieces off only: %s" % str(seen), seen == [false, true])
			var had := Save.cash
			main.session.mission._sell_whole(husk)
			check("sold for $%d, off the list" % (Save.cash - had), Save.cash > had and not husk.has_meta("slot") and Save.garage.size() == 1)
		"watched": # somebody stands there and looks at it for longer than the two minutes it used to wait
			var at := husk.global_position
			CrimeChop.send(husk)
			Engine.time_scale = 4.0
			for i in 34:
				p.place(at + Vector3(0, 0.2, -8.0), 0.0)
				face(at + Vector3.UP)
				await get_tree().create_timer(4.0).timeout
			Engine.time_scale = 1.0
			check("still there while it is looked at", is_instance_valid(husk))
			p.place(at + Vector3(0, 0.2, -8.0), 0.0)
			face(at + Vector3(0, 1, -30))
			await until_gone(husk, 8.0)
			check("gone once nobody looks", not is_instance_valid(husk))
	print("RESULT husk %s: %d bad" % [what, bad])


func until_gone(v: Variant, most: float) -> void:
	var t := 0.0
	while is_instance_valid(v) and t < most:
		await secs(0.25)
		t += 0.25


func h_strip() -> void:
	await roam_with({"own": true})
	calm(9000.0)
	main.session.police.set_physics_process(false)
	var kinds: PackedStringArray = str(Settings.user_args.get("kinds", "sedan,gt,pickup")).split(",")
	await secs(3.0 if Settings.user_args.has("fast") else 0.0)
	for kind in kinds:
		Save.parts.clear()
		var tr: Traffic = main.session.traffic
		var v := tr.spawn(kind, Transform3D(Basis.IDENTITY, Garage.bay(1) + Vector3.UP * 0.07), Color(0.25, 0.05, 0.05), {})
		v.stolen = true
		v.locked = false
		await secs(0.8)
		var t0 := Time.get_ticks_msec()
		main.session.mission.crimes.begin("chop", {"car": v})
		var c: CrimeChop = main.session.mission.crimes.active
		print("     %s: %d pieces, cut in %d ms: %s" % [kind, c.parts.size(), Time.get_ticks_msec() - t0, ", ".join(c.parts.map(func(e: Dictionary) -> String: return "%s $%d" % [e.name, c.worth(e)]))])
		var many := c.parts.size()
		var end: float = float(v.d.length) * 0.5
		var shots := {0: "whole", c.parts.size() - 1: "zshell"}
		var no := 0
		var stuck_ := 0
		while is_instance_valid(v) and is_instance_valid(c) and main.session.mission.crimes.active == c and stuck_ < 40:
			if shots.has(no) and str(Settings.user_args.get("pics", "1")) == "1":
				await _strip_pics(v, "%s_%s" % [kind, shots[no]], end)
				shots.erase(no)
			var todo := c.parts.filter(func(e: Dictionary) -> bool: return not e.off and c._ready_for(e))
			if todo.is_empty():
				if str(Settings.user_args.get("pics", "1")) == "1":
					await _strip_pics(v, kind + "_shell", end)
				break
			var e: Dictionary = todo[0]
			if Settings.user_args.has("fast"):
				p.place(Garage.BENCH + Vector3(0, 0.2, 1.4), 0.0)
				c._off(e)
				if p.haul.thing:
					c._shelve(p.haul.thing)
				no += 1
				await secs(0.05)
				continue
			p.place(v.to_global(e.at) + Vector3.UP * 0.1, 0.0)
			face(v.global_position + Vector3.UP * 0.6)
			await secs(0.15)
			var was := no
			Input.action_press("shove")
			for i in 80:
				await secs(0.1)
				no = c.parts.filter(func(q: Dictionary) -> bool: return q.off).size()
				if no > was:
					break
			Input.action_release("shove")
			stuck_ = stuck_ + 1 if no == was else 0
			if no == was:
				print("     nothing came off at the %s: '%s'" % [e.name, p.prompt])
			await secs(0.15)
			if p.haul.thing:
				if no % 9 == 4 and str(Settings.user_args.get("pics", "1")) == "1":
					await snap("%s_carry_%d" % [kind, no])
				p.place(Garage.BENCH + Vector3(0, 0.2, 1.4), 0.0)
				await secs(0.2)
				await tap("shove")
				await secs(0.2)
		await secs(1.0)
		var sum := 0
		for e: Dictionary in Save.parts:
			sum += int(e.worth)
		check("%s: %d of %d on the bench, $%d" % [kind, Save.parts.size(), many, sum], Save.parts.size() == many)
		await secs(1.5)
	print("RESULT strip: %d bad" % bad)


func _strip_pics(v: Vehicle, name_: String, end: float) -> void:
	var cam := Camera3D.new()
	add_child(cam)
	cam.fov = 60.0
	var lamp := OmniLight3D.new()
	lamp.light_energy = 2.0
	lamp.omni_range = 9.0
	add_child(lamp)
	var was := get_viewport().get_camera_3d()
	for q: Array in [["front", Vector3(-2.2, 2.1, -end - 1.9)], ["back", Vector3(2.4, 1.9, end + 1.7)]]:
		cam.global_position = v.to_global(q[1])
		cam.look_at(v.to_global(Vector3(0, 0.6, signf(q[1].z) * end * 0.35)))
		lamp.global_position = cam.global_position + Vector3.UP * 0.3
		cam.make_current()
		await secs(0.35)
		await snap("%s_%s" % [name_, q[0]])
	was.make_current()
	cam.queue_free()
	lamp.queue_free()


## The garage is left in every state it can be in, closed, and opened again from the file. Everything has to be as it was.
func h_same() -> void:
	Save.fetch()
	Save.garage = []
	Save.yard = []
	Save.parts = []
	await roam_with({"own": true, "tarp": 2}, 5000)
	calm(9000.0)
	main.session.police.set_physics_process(false)
	var tr: Traffic = main.session.traffic
	var native := 0
	for pl: Place in Game.world.city.makers + [Game.world.city]:
		native += pl.loose.filter(func(e: Dictionary) -> bool: return Garage.inside(e.at)).size()
	print("     street junk that belongs in the hall: %d" % native)
	var put := func(kind: String, at: Vector3, yaw: float) -> Vehicle:
		var v := tr.spawn(kind, Transform3D(Basis(Vector3.UP, yaw), at + Vector3.UP * 0.07), Color(0.25, 0.05, 0.05), {})
		v.stolen = true
		v.locked = false
		return v
	var list := {"space": put.call("sedan", Garage.bay(1), Garage.bay_yaw(1)), "aisle": put.call("coupe", Vector3(17.0, 0, 9.5), PI * 0.5), "bed": put.call("pickup", Garage.bay(4), Garage.bay_yaw(4)),
		"far": put.call("van", Garage.bay(Garage.SPACES), Garage.bay_yaw(Garage.SPACES)), "truck": put.call("boxtruck", Vector3(10.0, 0, -20.0), 0.0), "bare": put.call("gt", Garage.bay(7), Garage.bay_yaw(7))}
	await secs(1.5)
	list.space.visual.dent(Vector3(0.6, 0.6, -1.8), 0.3)
	list.space.visual.smash(Vector3(0.6, 1.1, 0.2), 1.0)
	list.space.visual.look("dirt", 0.93)
	for q: Dictionary in list.aisle.visual.data.parts:
		list.aisle.visual.doors().swing(q.name, true)
	print("     open on the coupe: %s" % [list.aisle.visual.doors().goal])
	p.place(Vector3(20.0, 0.1, 3.0), 0.0)
	var box := Junk.make("cardboard_box_01", list.bed.global_position + Vector3.UP, 0.0, "box of tapes")
	box.worth = 45
	var where := {"node": list.bed, "where": "bed"}
	p.haul._put_in(where, p.haul._room(where, box), box)
	var n: Npc = main.session.crowd.spawn_at(["denim", {}], "ped", Vector3(18.0, 0.1, 3.0))
	n.go_limp(200.0)
	await secs(1.0)
	p.grab.tie(n)
	Folks.file(n)
	if n.get_meta("file") not in Hideout.data().out:
		Hideout.data().out.append(n.get_meta("file"))
	p.haul._lay(n, {"node": list.space, "where": "back"}, 0)
	var floor_ := Junk.make("plastic_crate_01", Vector3(24.0, 0.0, 6.0), 0.4, "crate")
	await secs(2.0)
	Tarp.put(list.bed)
	main.session.mission.crimes.begin("chop", {"car": list.bare})
	var c: CrimeChop = main.session.mission.crimes.active
	for i in 9:
		var todo := c.parts.filter(func(e: Dictionary) -> bool: return not e.off and c._ready_for(e))
		p.place(Garage.BENCH + Vector3(0, 0.2, 1.4), 0.0)
		c._off(todo[-1 - i % 3])
		if p.haul.thing and i < 8: # the last one is still in his hands
			c._shelve(p.haul.thing)
		await secs(0.1)
	main.session.mission._move_car(tr.tow, Transform3D(Basis(Vector3.UP, 0.7), Vector3(22.0, 0.1, -20.0)))
	await secs(7.0)
	var seen := func() -> Dictionary:
		var out := {}
		for v: Variant in main.session.traffic.cars:
			if is_instance_valid(v) and (v.has_meta("slot") or v.has_meta("yard")):
				var e: Dictionary = v.get_meta("slot") if v.has_meta("slot") else v.get_meta("yard")
				var st := CarState.read(v)
				st.erase("blows")
				if st.has("off"):
					(st.off as Array).sort()
				out["%s" % v.kind] = [v.global_position.snapped(Vector3(0.1, 1, 0.1)), snappedf(v.global_rotation.y, 0.05), v.get_meta("seed"), str(st), int(v.get_meta("wheels_off", 0)), str(e.has("st"))]
		return out
	var parts_on := func(v: Vehicle) -> int: return CrimeChop.everything(v).filter(func(e: Dictionary) -> bool: return CrimeChop.key(e) not in v.get_meta("off", [])).size()
	var total: int = Save.parts.size() + parts_on.call(list.bare)
	var tarps := int(Hideout.data().tarp)
	var a: Dictionary = seen.call()
	check("%d kept before" % a.size(), a.size() == 6)
	check("its doors stand open", "open" in str(a.coupe))
	await snap("same_before")
	for round_ in 2:
		print("     out before %s, folk %s" % [Hideout.data().out.map(func(g: Dictionary) -> Variant: return [g.id, g.has("lay")]), Save.garage.map(func(e: Dictionary) -> Variant: return e.st.get("folk"))])
		main.show_title() # leaves the way the button does
		await secs(0.5)
		print("     out at the title %s, rooms %d" % [Hideout.data().out.size(), Guests.list().size()])
		Save.garage = []
		Save.yard = []
		Save.house = {}
		Save.parts = []
		Save.read = false
		Save.fetch()
		await _free_roam()
		await secs(8.0)
		var b: Dictionary = seen.call()
		for k: String in a:
			for i in a[k].size():
				if not b.has(k) or str(b[k][i]) != str(a[k][i]):
					check("%s differs: %s <> %s" % [k, a[k][i], b[k][i] if b.has(k) else "gone"], false)
		check("time %d: all %d cars are as they were" % [round_ + 1, b.size()], b.size() == a.size())
		var gt: Variant = null
		for v: Variant in main.session.traffic.cars:
			if is_instance_valid(v) and v.kind == "gt" and v.has_meta("slot"):
				gt = v
		check("pieces of the gt: %d, were %d" % [Save.parts.size() + parts_on.call(gt), total], Save.parts.size() + int(parts_on.call(gt)) == total)
		check("the gt can be taken apart further, and not driven", not gt.has_meta("stripped") and gt.locked)
		check("tarps left %d" % int(Hideout.data().tarp), int(Hideout.data().tarp) == tarps)
		check("the crate on the floor: %d" % Hideout.data().goods.size(), Hideout.data().goods.size() == 1)
		var at: Vector3 = main.session.traffic.tow.global_position
		check("the tow truck at %s" % at.round(), Vector2(at.x - 22.0, at.z + 20.0).length() < 0.3)
		var folk: int = main.session.crowd.npcs.filter(func(q: Variant) -> bool: return is_instance_valid(q) and q.lies_in is Vehicle).size()
		check("one person, still in the trunk: %d" % folk, folk == 1 and Guests.list().is_empty())
		if round_ == 1 and Settings.user_args.has("pics"):
			p.place(Vector3(20.0, 0.1, 3.0), 0.0)
			await secs(1.5)
			for v: Variant in main.session.traffic.cars.duplicate():
				if is_instance_valid(v) and v.kind in ["gt", "coupe", "pickup"] and v.has_meta("slot"):
					await _strip_pics(v, "same_" + v.kind, float(v.d.length) * 0.5)
	print("RESULT same: %d bad" % bad)


# ---------------------------------------------------------------- Danny's work

func work_car(kind: String, at: Vector3, yaw: float) -> Vehicle:
	var v: Vehicle = main.session.traffic.spawn(kind, Transform3D(Basis(Vector3.UP, yaw), at + Vector3.UP * 0.07), Color(0.25, 0.05, 0.05), {})
	v.stolen = true
	v.locked = false
	v.has_alarm = false
	return v


## Danny at his post with this much practice: {sort: jobs done}. The save is empty but for that.
func work_with(xp := {}, cash := 20000, more := {}) -> Work:
	Save.fetch()
	Save.garage = []
	Save.yard = []
	Save.parts = []
	Save.heat = {}
	Save.truck = {"second": 1, "tools": 2}
	var d := {"own": true, "fix": {"hand": 1}, "work": {"xp": xp}}
	d.merge(more, true)
	await roam_with(d, cash)
	calm(9000.0)
	main.session.police.set_physics_process(false)
	p.place(Vector3(20.0, 0.1, 8.0), 0.0)
	await secs(2.0)
	return Work.me


## Waits until this is so, or for this long. True when it became so.
func comes(what: Callable, most: float) -> bool:
	var t := 0.0
	while t < most and not what.call():
		await secs(0.25)
		t += 0.25
		if fmod(t, 25.0) < 0.2:
			var w := Work.me
			print("     %d s: %s, step %s for %.1f, at %s, held %s, bench %d, stage '%s'" % [t, w.now.get("do", "-"), "acting" if w.acting else "walking" if not w.step.is_empty() else "none", w.t, w.at.round(), w.held.get("key", "-"), Save.parts.size(), Helper.me.stage], " driving %s" % [[w.drive.get("s"), w.drive.get("v0"), w.drive.get("hidden")]] if not w.drive.is_empty() else "")
	return what.call()


func pieces_of(id: int) -> int:
	var v := Work.find(id)
	return Work.off(v).size() if v else -1


func h_work() -> void:
	Work.rush = float(Settings.user_args.get("rush", "5"))
	match int(Settings.user_args.get("opt", "0")):
		0: await _work_near()
		1: await _work_away()
		2: await _work_body()
		3: await _work_road()
		4: await _work_calls()
		5: await _work_shared()
		6: await _work_never()
		7: await _work_saved()
		8: await _work_full()
		9: await _work_raid()


## One car from the first screw to the last, with somebody sent down and a ride in the middle of it.
func _work_near() -> void:
	var w := await work_with({"chop": 28})
	var v := work_car("sedan", Garage.bay(10), Garage.bay_yaw(10))
	await secs(2.5)
	var all := CrimeChop.everything(v)
	var sum := all.reduce(func(n: int, e: Dictionary) -> int: return n + CrimeChop.price(v, all, e), 0) as int
	var n := await bundle(up(6.0, 19.0), "clerk")
	H.guests.put(n, 2)
	Work.me.hand.page()
	w.add("chop", v)
	Game.set_mode(Game.Mode.PLAY)
	var id := Work.uid(v)
	check("starts by himself", await comes(func() -> bool: return pieces_of(id) > 0, 40.0))
	print("     status: ", Helper.status())
	check("he walks there", Helper.me.man.global_position.distance_to(v.global_position) < 14.0)
	check("nothing in my hands", p.haul.thing == null and main.session.mission.crimes.active == null)
	await comes(func() -> bool: return not w.held.is_empty(), 40.0)
	var had := pieces_of(id)
	Helper.me.order([H.guests.list()[0]])
	check("sent down in the middle: he goes", await comes(func() -> bool: return Helper.me.stage == "up", 30.0) and w.held.is_empty())
	check("person paid for", await comes(func() -> bool: return not Helper.busy(), 90.0) and Save.cash > 20000)
	check("and back at the car by himself", await comes(func() -> bool: return pieces_of(id) > had + 1, 60.0))
	await comes(func() -> bool: return not w.held.is_empty(), 40.0)
	had = pieces_of(id)
	Helper.me.side.start()
	await secs(6.0)
	check("rides along: the car waits", pieces_of(id) == had and Helper.me.side.out)
	Helper.me.side.home()
	check("back again after that", await comes(func() -> bool: return pieces_of(id) > had + 1, 60.0))
	var t0 := Game.stats.time as float
	check("all of it", await comes(func() -> bool: return data_list().is_empty(), 420.0))
	check("%d pieces were on it, %d on the bench" % [all.size(), Save.parts.size()], all.size() == Save.parts.size())
	var got := Save.parts.reduce(func(q: int, e: Dictionary) -> int: return q + int(e.worth), 0) as int
	check("worth $%d, $%d" % [sum, got], absi(sum - got) <= 5)
	check("out of the save", Save.garage.is_empty())
	print("     the rest of it took ", Game.stats.time - t0)
	check("back at his post", await comes(func() -> bool: return Helper.me.man.global_position.distance_to(Helper.POST) < 1.6, 40.0))
	var cash := Save.cash
	var fair := Save.parts.reduce(func(q: float, e: Dictionary) -> float: return q + int(e.worth) * Work.CHEAP * (1.0 - Work.CUT), 0.0) as float
	w.add("sell")
	check("sold for $%d of $%d" % [Save.cash - cash, got], await comes(func() -> bool: return Save.parts.is_empty(), 40.0) and absf(Save.cash - cash - fair) < 6.0)


func data_list() -> Array:
	return Work.data().list


## The same with nobody there: three in a row, one of them stripped before.
func _work_away() -> void:
	var w := await work_with({"chop": 28})
	var a := work_car("sedan", Garage.bay(10), Garage.bay_yaw(10))
	var b := work_car("hatch", Garage.bay(11), Garage.bay_yaw(11))
	var c := work_car("coupe", Vector3(12.0, 0, -18.0), 0.0)
	await secs(2.5)
	var sum := 0
	for v: Vehicle in [a, b, c]:
		sum += CrimeChop.everything(v).size()
	var e0: Dictionary = CrimeChop.everything(b)[0]
	b.set_meta("off", [CrimeChop.key(e0)])
	CrimeChop.hide(b, e0)
	for v: Vehicle in [a, c]:
		w.add("chop", v)
	w.add("crush", b)
	var rest := CrimeChop.everything(b).size()
	p.place(Vector3(20.0, 0.1, -150.0), 0.0)
	calm(9000.0)
	await secs(2.0)
	check("nobody there: %s" % [Helper.status()], not is_instance_valid(Helper.me.man))
	check("two taken apart and one sent away", await comes(func() -> bool: return data_list().is_empty(), 700.0))
	check("%d on the bench, %d were on the two" % [Save.parts.size(), sum - rest], Save.parts.size() == sum - rest)
	check("nothing kept: %d and %d" % [Save.garage.size(), Save.yard.size()], Save.garage.is_empty() and Save.yard.is_empty())
	p.place(Vector3(20.0, 0.1, 8.0), 0.0)
	await secs(2.0)
	check("he is there again", is_instance_valid(Helper.me.man))
	var many := []
	for i in 9:
		many.append(work_car("hatch", Garage.bay(i), Garage.bay_yaw(i)))
	await secs(2.5)
	Work.data().stop = true
	data_list().clear()
	for v: Vehicle in many:
		w.add("chop", v)
	check("eight in a row at most: %d" % data_list().size(), data_list().size() == 8)
	var before := Save.parts.size()
	await secs(8.0)
	check("told to stop, he does nothing", Save.parts.size() == before)


## Repairs, water, paint, plates, food and the shops.
func _work_body() -> void:
	var w := await work_with({}, 9000, {"food": 1, "arms": ["crowbar", "revolver"], "carry": ["revolver"], "shots": {"revolver": 5}})
	var v := work_car("sedan", Garage.bay(4), Garage.bay_yaw(4))
	await secs(2.0)
	v.hp = 60.0
	v.visual.look("dirt", 0.9)
	var cash := Save.cash
	var cost := Garage.fix_cost(v)
	w.add("wash", v)
	check("washed", await comes(func() -> bool: return data_list().is_empty(), 90.0) and float(v.visual.body.get_instance_shader_parameter("dirt")) < 0.1)
	w.add("fix", v)
	check("repaired", await comes(func() -> bool: return data_list().is_empty(), 140.0) and v.hp >= 99.0)
	check("for $%d" % (cash - Save.cash), cash - Save.cash == cost)
	check("from now on he asks before cutting it: %s" % Work.dear(v), Work.dear(v) != "")
	cash = Save.cash
	w.add("paint", v, {"tint": "yellow"})
	check("yellow", await comes(func() -> bool: return data_list().is_empty(), 260.0) and v.color.is_equal_approx(Work.COLORS.yellow))
	check("paid once: $%d" % (cash - Save.cash), cash - Save.cash == Work.PAINT)
	check("in the save too", (Save.garage[0].color as Color).is_equal_approx(Work.COLORS.yellow) and Save.garage[0].st.get("done", false))
	var plate := v.plate
	w.add("plate", v)
	check("other plates", await comes(func() -> bool: return data_list().is_empty(), 60.0) and v.plate == plate + 1)
	var who := []
	for i in 2:
		var n := await bundle(up(6.0, 19.0), "clerk")
		H.guests.put(n, [2, 7][i])
		who.append(n.get_meta("file"))
		who[i].fed = 0.3
	w.add("feed")
	check("fed the one there was food for", await comes(func() -> bool: return data_list().is_empty(), 120.0) and Hideout.data().food == 0 and who.filter(func(g: Dictionary) -> bool: return g.fed > 0.9).size() == 1)
	cash = Save.cash
	Work.data().limits = {"shots": 40, "food": 8, "tarp": 2}
	var c := Work._basket()
	w.add("shop")
	check("goes out for it", await comes(func() -> bool: return w.gone, 60.0) and not is_instance_valid(Helper.me.man))
	check("and comes back", await comes(func() -> bool: return data_list().is_empty(), 160.0) and is_instance_valid(Helper.me.man))
	check("food %d, tarps %d, rounds %d at home, for $%d" % [Hideout.data().food, Hideout.data().tarp, Arms.own().stock.get("revolver", 0), cash - Save.cash], Hideout.data().food == 8 and Hideout.data().tarp == 2 and Arms.own().stock.get("revolver", 0) == 35 and cash - Save.cash == c.sum)
	print("     levels ", Work.data().xp)


## The second truck, the docks, and what happens when they aren't there.
func _work_road() -> void:
	var w := await work_with({"ship": 28, "fetch": 28})
	var tr: Traffic = main.session.traffic
	var v := work_car("coupe", Garage.bay(4), Garage.bay_yaw(4))
	await secs(2.5)
	check("no container: %s" % Work.ship_no(v), Work.ship_no(v) != "")
	Docks.data().clock = Docks.PORT
	Docks.data().box = {"size": 3, "cars": [], "at": Vector3(Waterfront.ROWS[0], 0.0, Waterfront.PAD_Z), "row": 0, "shut": true}
	w.add("ship", v)
	p.place(Vector3(28.0, 0.1, 8.0), 0.0)
	for x: float in [18.0, 21.0, 15.0, 24.0, 12.0, 9.0]:
		var path := w._path_out(v, x)
		var hit := []
		for s in range(0, int(path.get_baked_length())):
			for o: Variant in tr.cars:
				if is_instance_valid(o) and o != v and o.kind not in hit and path.sample_baked(s).z > -31.0 and Garage.touch(path.sample_baked(s), Work._yaw_at(path, s), Garage.half_of(v.kind), o.global_position, o.global_rotation.y, Garage.half_of(o.kind)):
					hit.append(o.kind)
					print("     by %d: %s at %s" % [x, o.kind, o.global_position.round()])
	check("he drives it out", await comes(func() -> bool: return w.drive.has("curve"), 40.0))
	check("out on the street", await comes(func() -> bool: return w.gone, 40.0))
	check("it is with him and nowhere else", Save.garage.is_empty() and data_list()[0].has("e") and Work.find(1) == null)
	check("in the container", await comes(func() -> bool: return Docks.data().box.cars.size() == 1, 120.0))
	check("back again", await comes(func() -> bool: return data_list().is_empty() and is_instance_valid(Helper.me.man), 90.0) and Save.garage.is_empty())
	print("     a third less 13: ", Docks.value(Docks.data().box.cars[0]))
	# a car left in the street
	var far := work_car("sedan", City.cell_pos(Vector2i(2, 1)) + Vector3(0, 0.1, 36.0), PI * 0.5)
	far.keep = true
	far.set_meta("slot", {"out": true, "at": Garage.bay(2), "yaw": 0.0, "hp": 100.0})
	Garage._write(far.get_meta("slot"), far)
	far.get_meta("slot").out = true
	Save.garage.append(far.get_meta("slot"))
	await secs(1.0)
	check("he finds it: %d" % Work.away_cars().size(), far in Work.away_cars())
	check("the truck stands in the yard", is_instance_valid(tr.spare) and Garage.in_yard(tr.spare.global_position))
	var home := tr.spare.global_position
	w.add("fetch", far)
	check("takes the second truck out", await comes(func() -> bool: return w.gone, 60.0) and not tr.spare.visible)
	check("brings it back", await comes(func() -> bool: return data_list().is_empty(), 200.0))
	var got := Work.find(int(Save.garage[0].st.uid)) if Save.garage.size() == 1 else null
	check("one car, in the garage: %d" % Save.garage.size(), got != null and Garage.inside(got.global_position))
	check("the truck is where it was", tr.spare.visible and tr.spare.global_position.distance_to(home) < 0.6)
	# everything full
	for i in Garage.spaces():
		if Garage.bay_of(got.global_position, got.d.length) != i:
			work_car("hatch", Garage.bay(i), Garage.bay_yaw(i))
	await secs(3.0)
	p.place(Vector3(20.0, 0.1, -150.0), 0.0)
	var count := func() -> int: return tr.cars.filter(func(q: Variant) -> bool: return is_instance_valid(q) and (q.has_meta("slot") or q.has_meta("yard"))).size()
	var n0: int = count.call()
	got.get_meta("slot").out = true
	tr.cars.map(func(q: Variant) -> void: if q == got: main.session.mission._move_car(got, Transform3D(Basis.IDENTITY, City.cell_pos(Vector2i(-2, 1)) + Vector3(0, 0.1, 36.0))))
	work_car("hatch", Garage.bay_of(got.get_meta("slot").at, got.d.length) * Vector3.ZERO + Garage.bay(4), 0.0)
	await secs(2.0)
	n0 = count.call()
	w.add("fetch", got)
	check("no space left: into the yard", await comes(func() -> bool: return data_list().is_empty(), 260.0) and count.call() == n0)
	print("     %d in the garage, %d in the yard" % [Save.garage.size(), Save.yard.size()])
	Save.truck.second = 0
	var lost := work_car("sedan", City.cell_pos(Vector2i(2, 1)) + Vector3(0, 0.1, 36.0), PI * 0.5)
	var no := w.why_not({"do": "fetch", "uid": Work.uid(lost), "name": ""})
	check("no second truck: %s" % no, no == "There is no second tow truck")


## A raid, a crime of the player's own, and the car driven off under his hands.
func _work_calls() -> void:
	var w := await work_with({"chop": 28})
	var v := work_car("sedan", Garage.bay(10), Garage.bay_yaw(10))
	await secs(2.5)
	w.add("chop", v)
	var id := Work.uid(v)
	await comes(func() -> bool: return pieces_of(id) > 1, 60.0)
	var foe: Npc = main.session.crowd.spawn_at(["denim", {}], "thug", Vector3(14.0, 0.1, 6.0))
	foe.mine = true
	foe.go_limp(60.0)
	check("a fight comes first", await comes(func() -> bool: return is_instance_valid(foe) and foe.tied, 30.0))
	var had := pieces_of(id)
	check("then the same car again", await comes(func() -> bool: return pieces_of(id) > had + 1, 60.0))
	Folks.file(foe)
	main.session.mission.crimes.begin("scam", {"at": Vector3(14.4, 0.15, -9.9)})
	had = pieces_of(id)
	await secs(20.0)
	check("I do a crime, he goes on: %d to %d" % [had, pieces_of(id)], pieces_of(id) > had and main.session.mission.crimes.active != null and p.haul.thing == null)
	main.session.mission.crimes.drop()
	var u := work_car("hatch", Garage.bay(6), Garage.bay_yaw(6))
	await secs(2.0)
	w.add("wash", u)
	data_list().push_front(data_list().pop_back())
	w.pause()
	w.now = {}
	await comes(func() -> bool: return w.now.get("do", "") == "wash" and w.acting, 60.0)
	p.place(u.door_pos(-1.0) + Vector3(0, 0.05, 0), 0.0)
	u.driver = p
	u.is_player = true
	await secs(1.0)
	check("I take the car: off the list, and still mine", not data_list().any(func(j: Dictionary) -> bool: return j.do == "wash") and is_instance_valid(u) and u.has_meta("slot"))
	u.driver = null
	u.is_player = false
	check("he goes on with the other one", await comes(func() -> bool: return data_list().is_empty(), 420.0))


## Both of us at the same car.
func _work_shared() -> void:
	var w := await work_with({"chop": 28})
	var v := work_car("sedan", Garage.bay(10), Garage.bay_yaw(10))
	await secs(2.5)
	var all := CrimeChop.everything(v).size()
	w.add("chop", v)
	var id := Work.uid(v)
	await comes(func() -> bool: return pieces_of(id) > 2, 60.0)
	main.session.mission.crimes.begin("chop", {"car": v})
	var c: CrimeChop = main.session.mission.crimes.active
	var mine := 0
	while main.session.mission.crimes.active == c and mine < 40 and is_instance_valid(v):
		var todo := c.parts.filter(func(e: Dictionary) -> bool: return not e.off and c._ready_for(e))
		if not todo.is_empty() and p.haul.thing == null and mine < 9:
			mine += 1
			c._off(todo[-1])
			await secs(1.0)
			if p.haul.thing:
				c._shelve(p.haul.thing)
		await secs(1.0)
		if data_list().is_empty():
			break
	print("     I took %d" % mine)
	check("the car is done", await comes(func() -> bool: return data_list().is_empty() and main.session.mission.crimes.active == null, 420.0))
	await secs(2.0)
	check("%d pieces, %d on the bench" % [all, Save.parts.size()], Save.parts.size() == all)
	check("no name twice too often", Save.parts.filter(func(e: Dictionary) -> bool: return "engine" in str(e.name)).size() == 1)


## What he never touches, what he asks about, and what lies in a car.
func _work_never() -> void:
	var w := await work_with({"chop": 28})
	var cheap := work_car("hatch", Garage.bay(0), 0.0)
	var keep := work_car("hatch", Garage.bay(1), 0.0)
	var done := work_car("hatch", Garage.bay(2), 0.0)
	var dear: String = CarSpecs.ALL.keys().filter(func(k: String) -> bool: return int(CarSpecs.ALL[k].pay) >= Work.VALUE and Garage.half_of(k).y < 2.9)[0]
	var best := work_car(dear, Garage.bay(3), 0.0)
	var other := work_car("hatch", Garage.bay(5), 0.0)
	await secs(2.5)
	Work.mark(keep, true)
	done.repair(done.color)
	var n: Npc = main.session.crowd.spawn_at(["denim", {}], "ped", Vector3(18.0, 0.1, 3.0))
	n.go_limp(200.0)
	await secs(0.5)
	p.grab.tie(n)
	p.haul._lay(n, {"node": cheap, "where": "back"}, 0)
	var box := Junk.make("cardboard_box_01", cheap.global_position + Vector3.UP, 0.0, "box of tapes")
	var where := {"node": cheap, "where": "seat"}
	var room := p.haul._room(where, box)
	if not room.is_empty():
		p.haul._put_in(where, room, box)
	Work.data().spaces = [0, 1, 2, 3]
	Work.data().auto = true
	await secs(3.0)
	var on := func(v: Vehicle) -> bool: return Work.queued(["chop"], v)
	check("the cheap one only, and the dear %s waits for a word" % dear, on.call(cheap) and not on.call(keep) and not on.call(done) and not on.call(other) and on.call(best) and data_list().any(func(j: Dictionary) -> bool: return j.get("ask", false) and int(j.uid) == Work.uid(best)))
	check("whoever lay in it is in a room", await comes(func() -> bool: return Guests.list().size() == 1 and int(Guests.list()[0].room) >= 0, 120.0))
	check("then the car", await comes(func() -> bool: return not is_instance_valid(cheap) or pieces_of(int(cheap.get_meta("uid", 0))) > 0, 60.0))
	check("the box stands on the floor", is_instance_valid(box) and (box.lies_in == null))
	check("the dear one is whole", Work.off(best).is_empty())
	var tow := Work.cars().filter(func(v: Vehicle) -> bool: return v.kind == "tow")
	check("the trucks aren't on any list", tow.is_empty())
	Work.mark(best, true)
	check("kept: off the list", not on.call(best))
	p.place(keep.to_global(Vector3(0, 0.05, -float(keep.d.length) * 0.5 - 0.6)), 0.0)
	face(keep.global_position + Vector3.UP * 0.8)
	await secs(0.5)
	check("at the car: '%s'" % p.prompt, "Marked keep" in p.prompt)
	await tap("shove")
	await secs(0.3)
	check("and taken back", not Work.kept(keep))
	var pages := []
	Game.page_opened.connect(func(d: Dictionary) -> void: pages.append(d))
	Helper.me.page()
	var rows: Array = pages[-1].rows.map(func(r: Array) -> String: return str(r[0]))
	check("Work stands below the old rows", rows.find("Work") > 0 and rows[0].begins_with("Come with me"))
	for f: Callable in [w.list_page, w.chop_page, w.car_page, w.fetch_page, w.shop_page, w.orders_page, w.level_page, w.one_page.bind(best), w.paint_page.bind(best)]:
		f.call()
	print("     %d pages opened" % pages.size())
	Game.set_mode(Game.Mode.PLAY)


## Closed in the middle of a car, and with a car on the road.
func _work_saved() -> void:
	var w := await work_with({"chop": 28, "ship": 5})
	var v := work_car("sedan", Garage.bay(10), Garage.bay_yaw(10))
	var u := work_car("hatch", Garage.bay(6), Garage.bay_yaw(6))
	await secs(2.5)
	var all := CrimeChop.everything(v).size()
	Work.mark(u, true)
	Work.data().auto = true
	Work.data().spaces = [11]
	w.add("chop", v)
	await comes(func() -> bool: return Work.off(v).size() > 5 and not w.held.is_empty(), 120.0)
	var n := Work.off(v).size()
	check("one is in his hands: %d off, %d on the bench" % [n, Save.parts.size()], n == Save.parts.size())
	Garage.last_look()
	main.show_title()
	await secs(0.5)
	Save.fetch()
	await _free_roam()
	H = main.session.mission.house
	await secs(3.0)
	w = Work.me
	v = Work.find(int(data_list()[0].uid)) if not data_list().is_empty() else null
	check("still on the list, %d off" % [Work.off(v).size() if v else -1], v != null and Work.off(v).size() == n and Save.parts.size() == n)
	var marked := Work.cars().filter(func(q: Vehicle) -> bool: return Work.kept(q))
	check("marked car, orders and levels", marked.size() == 1 and Work.data().auto and Work.data().spaces == [11] and Work.level("chop") == 4 and Work.level("ship") == 1)
	calm(9000.0)
	main.session.police.set_physics_process(false)
	p.place(Vector3(20.0, 0.1, 8.0), 0.0)
	check("he finishes it", await comes(func() -> bool: return data_list().is_empty(), 420.0) and Save.parts.size() == all)
	Docks.data().clock = Docks.PORT
	Docks.data().box = {"size": 3, "cars": [], "at": Vector3(Waterfront.ROWS[0], 0.0, Waterfront.PAD_Z), "row": 0, "shut": true}
	u = marked[0]
	w.add("ship", u)
	check("on the road", await comes(func() -> bool: return w.gone, 90.0) and Save.garage.is_empty())
	Save.keep()
	main.show_title()
	await secs(0.5)
	Save.fetch()
	await _free_roam()
	await secs(2.0)
	check("closed meanwhile: %d in the garage, %d in the container" % [Save.garage.size(), Docks.data().box.cars.size()], Save.garage.size() == 1 and Docks.data().box.cars.is_empty() and Work.cars().size() == 1)


## What he looks like at it.
func h_work_look() -> void:
	Work.rush = 1.0
	var w := await work_with({"chop": 28, "ship": 28})
	main.session.weather.set_physics_process(true)
	var v := work_car("sedan", Garage.bay(3), Garage.bay_yaw(3))
	var u := work_car("coupe", Garage.bay(5), Garage.bay_yaw(5))
	await secs(2.5)
	w.add("chop", v)
	var seen := {}
	var t := 0.0
	while t < float(Settings.user_args.get("for", "60")) and seen.size() < 6:
		await secs(0.2)
		t += 0.2
		var man := Helper.me.man
		var what := ""
		if w.acting and w.t > 0.5:
			what = "low" if w.step.get("low", false) else "stand"
		elif not w.held.is_empty() and is_instance_valid(w.held.get("node")) and w.t > 1.0:
			what = "carry_" + str(w.held.kind)
		if what != "" and not seen.has(what):
			seen[what] = true
			var side := man.global_basis * Vector3(1.3, 0, -1.9)
			p.place(Vector3(man.global_position.x + side.x, 0.1, man.global_position.z + side.z), 0.0)
			face(man.global_position + Vector3.UP * 1.0)
			await get_tree().process_frame
			await get_tree().process_frame
			await snap("work_" + what)
	p.place(Vector3(14.0, 0.1, 6.0), 0.0)
	w.pause()
	w.now = {}
	data_list().clear()
	Docks.data().clock = Docks.PORT
	Docks.data().box = {"size": 3, "cars": [], "at": Vector3(Waterfront.ROWS[0], 0.0, Waterfront.PAD_Z), "row": 0, "shut": true}
	w.add("ship", u)
	await comes(func() -> bool: return w.drive.has("curve") and w.drive.s > 7.0, 40.0)
	if w.drive.has("curve"):
		face(w.drive.v.global_position + Vector3.UP)
		await get_tree().process_frame
		await snap("work_drives")
	w.add("chop", v)
	w.add("wash", v)
	Helper.me.page()
	await secs(0.3)
	await snap("work_page")
	w.one_page(v)
	await secs(0.2)
	await snap("work_car_page")
	w.chop_page()
	await secs(0.2)
	await snap("work_chop_page")
	Game.set_mode(Game.Mode.PLAY)


## Not a space free in the garage, nor a place in the yard: what he brings still arrives, once.
func _work_full() -> void:
	var w := await work_with({"fetch": 28})
	var tr: Traffic = main.session.traffic
	for i in Garage.spaces():
		work_car("hatch", Garage.bay(i), Garage.bay_yaw(i))
	for i in Garage.YARD_ROOM:
		var at := Garage.me._near(Vector3(17.0, 0, -17.0), func(q: Vector3) -> bool: return not tr.cars.any(func(o: Variant) -> bool: return is_instance_valid(o) and Garage.touch(q, 0.0, Garage.half_of("hatch"), o.global_position, o.global_rotation.y, Garage.half_of(o.kind))))
		if at != Vector3.INF:
			work_car("hatch", at, 0.0)
	await secs(4.0)
	print("     %d in the garage, %d in the yard" % [Save.garage.size(), Save.yard.size()])
	var far := work_car("sedan", City.cell_pos(Vector2i(2, 1)) + Vector3(0, 0.1, 36.0), PI * 0.5)
	far.keep = true
	tr.left.append(far)
	await secs(1.0)
	var before := Save.garage.size() + Save.yard.size()
	w.add("fetch", far)
	var id := Work.uid(far)
	p.place(Vector3(20.0, 0.1, -150.0), 0.0)
	check("fetched", await comes(func() -> bool: return data_list().is_empty(), 240.0))
	await secs(2.0)
	var got := Work.find(id)
	check("it is there once: %d then %d" % [before, Save.garage.size() + Save.yard.size()], got != null and tr.cars.filter(func(v: Variant) -> bool: return is_instance_valid(v) and v.kind == "sedan" and int(v.get_meta("uid", 0)) == id).size() == 1 and Save.garage.size() + Save.yard.size() == before + 1)
	print("     it stands at ", got.global_position.round() if got else "-")
	print("     beside it: ", tr.cars.filter(func(o: Variant) -> bool: return is_instance_valid(o) and got and o != got and o.global_position.distance_to(got.global_position) < 6.0).map(func(o: Vehicle) -> Array: return [o.kind, o.global_position.round()]))
	check("it touches nothing", got != null and Work._clear(got, got.global_position, got.global_rotation.y))


## The police come through the door while he is at a car: once with the player there, once without.
func _work_raid() -> void:
	var w := await work_with({"chop": 28})
	var v := work_car("sedan", Garage.bay(4), Garage.bay_yaw(4))
	await secs(2.5)
	var all := CrimeChop.everything(v).size()
	w.add("chop", v)
	var id := Work.uid(v)
	await comes(func() -> bool: return pieces_of(id) > 2 and not w.held.is_empty(), 60.0)
	p.place(low(14.5, 5.0), 0.0)
	H.guests.start_raid()
	await secs(1.0)
	var had := pieces_of(id)
	check("he drops it: %d off, %d on the bench" % [had, Save.parts.size()], w.held.is_empty() and Save.parts.size() == had)
	while H.guests.raid < 18.5:
		await secs(0.2)
		p.hp = 100.0
		p.arrest = 0.0
	check("not a screw while they come in", pieces_of(id) == had)
	var four: Array = H.guests.squad.duplicate()
	for n: Npc in four:
		n.go_limp(200.0)
		await secs(0.3)
	p.place(low(-4.0, 8.0), 0.0)
	Game.set_wanted(0)
	check("all %d tied up" % four.size(), await comes(func() -> bool: return four.all(func(n: Variant) -> bool: return is_instance_valid(n) and n.tied), 60.0) and H.guests.raid == 0.0)
	calm(9000.0)
	check("then the same car again", await comes(func() -> bool: return pieces_of(id) > had + 1, 60.0))
	p.place(Vector3(20.0, 0.1, -150.0), 0.0)
	await secs(2.0)
	H.guests.start_raid()
	await secs(0.5)
	had = pieces_of(id)
	await secs(10.0)
	check("nor when I'm away: %d and %d" % [had, pieces_of(id)], pieces_of(id) == had and Save.parts.size() == had)
	await comes(func() -> bool: return H.guests.raid == 0.0, 100.0)
	calm(9000.0)
	check("he finishes it afterwards", await comes(func() -> bool: return data_list().is_empty(), 300.0) and Save.parts.size() == all)


## What Danny costs, with a dollar too little and with enough.
func h_hire() -> void:
	await roam_with({"own": true}, 4999)
	calm(600.0)
	check("the price is $%d" % Hideout.fix_cost("hand"), Hideout.fix_cost("hand") == 5000)
	check("$4,999 isn't enough", not H.improve("hand") and not Helper.hired() and Save.cash == 4999)
	Save.cash = 6000
	check("$6,000 is", H.improve("hand") and Helper.hired() and Save.cash == 1000)


## Cars let down in the yard: what the page offers, and what each answer does.
func h_choice() -> void:
	var w := await work_with({"chop": 28})
	Work.rush = 5.0
	var m: Mission = main.session.mission
	var tr: Traffic = main.session.traffic
	var pages := []
	Game.page_opened.connect(func(d: Dictionary) -> void: pages.append(d))
	Work.data().stop = true
	var let_down := func(kind: String, at: Vector3) -> Vehicle:
		var v := work_car(kind, Vector3(17.0, 0, -45.0), PI)
		v.stolen = false
		v.locked = true
		await secs(0.4)
		if p.car != tr.tow:
			if p.car:
				p._exit_car()
				await secs(0.6)
			p.place(tr.tow.door_pos(-1.0), 0.0)
			p._enter(tr.tow)
		m._move_car(tr.tow, Transform3D(Basis.IDENTITY, at + Vector3.UP * 0.1))
		tr.tow.hitch.attach(v, -1.0, true)
		await secs(1.0)
		print("     prompt '%s'" % p.prompt)
		pages.clear()
		await tap("shove")
		await comes(func() -> bool: return not pages.is_empty(), 6.0)
		return v
	var press_row := func(text: String) -> void:
		for r: Array in pages[-1].rows:
			if text in str(r[0]) and r[1] is Callable:
				r[1].call()
				await secs(1.0)
				check("the page is gone after '%s'" % text, main.menus.page == null)
				return
		check("row '%s'" % text, false)
	var cash := Save.cash
	var a: Vehicle = await let_down.call("sedan", Vector3(9.0, 0, -22.0))
	check("a page opens", pages.size() == 1 and Game.mode == Game.Mode.PAUSE)
	for r: Array in pages[-1].rows if not pages.is_empty() else []:
		print("     - ", r[0])
	await snap("choice")
	check("nothing paid yet", Save.cash == cash and not a.has_meta("paid"))
	Game.set_mode(Game.Mode.PLAY)
	await secs(1.0)
	check("closed: it is kept", a.has_meta("yard") and Save.yard.size() == 1 and not a.locked)
	var b: Vehicle = await let_down.call("hatch", Vector3(14.0, 0, -22.0))
	await press_row.call("Keep it")
	check("kept", b.has_meta("yard") and Save.yard.size() == 2 and Save.cash == cash and Game.mode == Game.Mode.PLAY)
	var c: Vehicle = await let_down.call("sedan", Vector3(19.5, 0, -22.0))
	await press_row.call("Danny does it")
	check("on Danny's list", Work.queued(["chop"], c) and c.has_meta("yard"))
	var d: Vehicle = await let_down.call("hatch", Vector3(25.0, 0, -22.0))
	await press_row.call("Sell it whole")
	check("sold: %+d" % (Save.cash - cash), Save.cash > cash and d.has_meta("paid") and not d.has_meta("yard"))
	check("three stand in the papers", Save.yard.size() == 3)
	m._move_car(tr.tow, Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(17.0, 0.1, -38.2)))
	await secs(0.5)
	check("the sold one goes", await comes(func() -> bool: return not is_instance_valid(d), 25.0))
	Work.data().stop = false
	var id := Work.uid(c)
	check("Danny starts on it", await comes(func() -> bool: return pieces_of(id) > 0, 60.0))
	Work.data().stop = true
	cash = Save.cash
	b.set_meta("choosing", true)
	b.remove_meta("choosing")
	m.choice(b)
	await press_row.call("yourself")
	check("I take it apart myself, stage %s" % (m.crimes.active.stage if m.crimes.active else "-"), m.crimes.active is CrimeChop and m.crimes.active.v == b)
	m.choice(a)
	check("only one thing at a time", pages[-1].rows.any(func(r: Array) -> bool: return "finish what" in str(r[0]) and r[1] == null))
	Game.set_mode(Game.Mode.PLAY)
	p._exit_car()
	await secs(1.0)
	var part: Dictionary = m.crimes.active.parts.filter(func(e: Dictionary) -> bool: return e.kind == "door")[0]
	m.crimes.active._off(part)
	await secs(0.5)
	check("a door is off and in my hands", p.haul.thing != null)
	m.crimes.active._shelve(p.haul.thing)
	check("and on the bench", not Save.parts.is_empty())
	m.crimes.drop()
	await secs(0.5)
	check("given up: it still stands there, still mine", is_instance_valid(b) and b.has_meta("yard"))
	var order := work_car("sedan", Vector3(17.0, 0, -22.0), 0.0)
	m.jobs.job = {"kind": "tow", "car": order, "cars": [order], "pay": 300, "t": order.global_transform, "stage": 1}
	pages.clear()
	m.dropped(order)
	await secs(1.5)
	check("a tow order: no question, paid %+d" % (Save.cash - cash), pages.is_empty() and Save.cash > cash and order.has_meta("paid"))


## The computer in the office: buying it, finding a kind, several marks, and whether the cars really stand there. --again: what was marked last time.
func h_finder() -> void:
	var again := Settings.user_args.has("again")
	var had: Array = []
	if again:
		Save.fetch()
		had = Save.house.get("marks", []).duplicate(true)
		check("%d marks in the save" % had.size(), had.size() == 3)
	await roam_with({"own": true, "fix": {"lights": 2, "office": 1, "computer": 1} if again else {"lights": 2, "office": 1}, "marks": had}, 5000)
	calm()
	main.session.police.set_physics_process(false)
	var m: Mission = main.session.mission
	var tr: Traffic = main.session.traffic
	var pages := []
	Game.page_opened.connect(func(d: Dictionary) -> void: pages.append(d))
	var hit := func(text: String) -> bool:
		for r: Array in pages[-1].rows:
			if text in str(r[0]) and r[1] is Callable:
				r[1].call()
				return true
		return false
	await secs(1.5)
	if not again:
		p.place(up(4.05, 7.35), 0.0)
		face(up(5.0, 7.75), -0.25)
		await secs(0.6)
		check("prompt '%s'" % p.prompt, p.prompt == "Buy a computer for $2,500")
		for q: Vector2 in [Vector2(3.2, 7.75), Vector2(4.05, 8.4)]:
			p.place(up(q.x, q.y), 0.0)
			face(up(5.0, 7.75), -0.25)
			await secs(0.5)
			check("  and from %s: '%s'" % [q, p.prompt], p.prompt == "Buy a computer for $2,500")
		await tap("interact")
		await secs(0.3)
		check("bought", hit.call("Buy it") and Save.cash == 2500 and Hideout.fixed("computer") == 1)
		check("the list of types: %d rows" % pages[-1].rows.size(), pages[-1].title == "Which type of car?" and pages[-1].rows.size() > 25)
		await snap("types")
		check("hatchbacks", hit.call("Hatchback"))
		var n: int = pages[-1].rows.size() - 2
		for r: Array in pages[-1].rows:
			print("     - ", r[0])
		check("%d places" % n, n >= 3)
		pages[-1].rows[n - 1][1].call()
		pages[-1].rows[n - 2][1].call()
		await snap("places")
		Game.set_mode(Game.Mode.PLAY)
		await secs(0.2)
		check("no page over the game", main.menus.page == null)
		H.finder.page()
		hit.call("Supercar")
		pages[-1].rows[0][1].call()
		check("three marks of two types", Finder.marks().size() == 3 and Hideout.data().marks.size() == 3)
		Game.set_mode(Game.Mode.PLAY)
		await secs(0.6)
		check("prompt '%s'" % p.prompt, p.prompt == "Find a car")
		var cam := Camera3D.new()
		main.add_child(cam)
		cam.fov = 48.0
		cam.look_at_from_position(up(3.2, 6.2) + Vector3.UP * 1.7, up(4.95, 7.25) + Vector3.UP * 0.9)
		cam.make_current()
		await secs(5.0)
		await snap("desk")
		cam.queue_free()
		p.cam.make_current()
	else:
		check("they are back", Finder.marks().size() == 3)
	main.map.open() if "map" in main else null
	await secs(0.4)
	await snap("map")
	Game.set_mode(Game.Mode.PLAY)
	var list := Finder.marks()
	for e: Dictionary in list:
		p.place(e.at + Vector3(0, 0.3, 0) + (e.t as Transform3D).basis.x * 9.0 + Vector3(60, 0, 0), 0.0)
		m.waypoint = Vector3(e.at.x, 1.6, e.at.z)
		await comes(func() -> bool: return tr.parked.get(e.k, {}).has(e.i) and is_instance_valid(tr.parked[e.k][e.i]), 12.0)
		var v: Variant = tr.parked.get(e.k, {}).get(e.i)
		check("a %s stands at %s, %s" % [e.kind, e.at.round(), v.global_position.distance_to(e.at) if is_instance_valid(v) else -1.0], is_instance_valid(v) and v.kind == e.kind and v.global_position.distance_to(e.at) < 1.0)
	if not again:
		return
	var e: Dictionary = list[-1]
	var v: Vehicle = tr.parked[e.k][e.i]
	m.waypoint = Vector3(e.at.x, 1.6, e.at.z)
	v.stolen = true
	await secs(2.0)
	check("taken: the mark and the arrows go", Finder.marks().size() == 2 and Hideout.data().marks.size() == 2 and m.waypoint == Vector3.INF)
	# every type once: many of them asked for, no two on one place
	for k: String in CarSpecs.weights("parked"):
		var q := Finder.places(k)
		check("%s: %d" % [k, q.size()], q.size() >= 3 and q.all(func(o: Dictionary) -> bool: return o.kind == k))
	for i in 14:
		Finder.mark(tr.booked.values().filter(func(o: Dictionary) -> bool: return not o.mark)[0], true)
	check("twelve at most", Finder.marks().size() == 12)
	var out := tr.booked.values()
	out.shuffle()
	var good := 0
	for o: Dictionary in out.slice(0, 10):
		p.place(o.at + Vector3(62, 0.3, 0), 0.0)
		await comes(func() -> bool: return tr.parked.get(o.k, {}).has(o.i) and is_instance_valid(tr.parked[o.k][o.i]), 8.0)
		var u: Variant = tr.parked.get(o.k, {}).get(o.i)
		good += 1 if is_instance_valid(u) and u.kind == o.kind else 0
		if not (is_instance_valid(u) and u.kind == o.kind):
			print("     missing: ", o.kind, " ", o.k, " ", o.i, " ", o.at)
	check("%d of 10 stand where it says" % good, good == 10)


## A tarp over two people and a box, in every bed: how long it takes, that nothing shows, and that everybody is back when it comes off. --kinds
func h_tarp() -> void:
	await roam_with({"own": true, "tarp": 2})
	main.session.mission.set_physics_process(false)
	main.session.traffic.set_process(false)
	var h := p.haul
	calm(9000.0)
	for kind: String in str(Settings.user_args.get("kinds", "pickup,minitruck,crewcab,flatbed,offroad,dually")).split(","):
		var v: Vehicle = main.session.traffic.spawn(kind, Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(-20, 0.05, 36.5)), Color(0.20, 0.03, 0.02), {"age": 0.1})
		v.locked = false
		await secs(0.4)
		var who := []
		for i in 2:
			var n := await bundle(v.to_global(Vector3(3.0, 0.2, i * 1.5)))
			var no := h._free_place({"node": v, "where": "bed"})
			if no >= 0:
				h._lay(n, {"node": v, "where": "bed"}, no)
				who.append(n)
			else:
				main.session.crowd.npcs.erase(n)
				n.queue_free()
		await secs(1.2)
		p.place(v.to_global(Vector3(0.6, 0.1, float(v.d.length) * 0.5 + 1.6)), 0.0)
		face(v.to_global(Vector3(0, 1.0, float(v.d.length) * 0.25)), -0.25)
		var cam := Camera3D.new()
		main.add_child(cam)
		cam.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		cam.fov = 50.0
		cam.look_at_from_position(v.to_global(Vector3(1.7, 2.7, float(v.d.length) * 0.5 + 1.8)), v.to_global(Vector3(0, 0.8, float(v.d.length) * 0.22)))
		cam.make_current()
		p.place(v.to_global(Vector3(-4.0, 0.1, 0)), 0.0)
		await secs(0.4)
		await snap("tarp_%s_off" % kind)
		var t0 := Time.get_ticks_usec()
		Tarp.put(v)
		var took := (Time.get_ticks_usec() - t0) * 0.001
		check("%s, %d people: %.1f ms" % [kind, who.size(), took], took < 12.0 and who.size() > 0)
		var tarp: Tarp = v.get_node("tarp")
		var worst := 0.0
		for f in 12:
			var t1 := Time.get_ticks_usec()
			await get_tree().process_frame
			worst = maxf(worst, (Time.get_ticks_usec() - t1) * 0.001)
		print("     HITCH the longest of the next 12 frames: %.0f ms" % worst)
		check("nobody shows", who.all(func(n: Npc) -> bool: return not n.human.visible))
		var top := -1e9
		for n: Npc in who:
			for q: Transform3D in (n.human.parts_in(v.global_transform) as Dictionary).values():
				top = maxf(top, q.origin.y)
		check("the cloth lies above them: %.2f over %.2f" % [tarp.mesh.get_aabb().end.y, top], tarp.mesh.get_aabb().end.y > top)
		await secs(0.4)
		await snap("tarp_%s_on" % kind)
		if kind == "pickup": # one more under it, then somebody gets out
			var box := Junk.make("cardboard_box_01", v.global_position + Vector3.UP * 2.0, 0.0, "box of tapes")
			var where := {"node": v, "where": "bed"}
			var room := h._room(where, box)
			if not room.is_empty():
				h._put_in(where, room, box)
				var on: bool = Tarp.on(v)
				await secs(1.0)
				check("a box as well, tarp still on %s: hidden %s" % [on, not box.visible], not on or not box.visible)
		if kind == "crewcab":
			v.visual.doors().swing("gate", true) if "gate" in v.visual.doors().names(["gate"]) else null
			await secs(1.0)
			await snap("tarp_gate")
		Tarp.off(v)
		cam.queue_free()
		await secs(0.2)
		check("off: all there", who.all(func(n: Npc) -> bool: return n.human.visible))
		for n: Npc in who:
			main.session.crowd.npcs.erase(n)
			n.queue_free()
		main.session.traffic.remove(v)
		await secs(0.2)


## How long writing the save takes, with whatever file it is given.
func h_savetime() -> void:
	Save.fetch()
	var worst := 0.0
	for i in 10:
		var t0 := Time.get_ticks_usec()
		Save.keep()
		worst = maxf(worst, (Time.get_ticks_usec() - t0) * 0.001)
	check("the slowest of ten: %.1f ms" % worst, worst < 8.0)


## Cars right under the rooms: nothing about them may come up through the floor, and everything still works beside them.
func h_floors() -> void:
	await work_with({}, 5000, {"tarp": 2, "fix": {"hand": 1, "lights": 2, "office": 2}})
	Work.data().stop = true
	var spots := []
	for q: Array in [[6.5, 2.5], [4.0, 3.5], [14.0, 3.0], [24.0, 6.0], [20.0, 12.0], [10.5, 12.5]]: # u and v upstairs
		var a := up(q[0], q[1])
		if Garage.inside(Vector3(a.x, 0.1, a.z)):
			spots.append(a)
	var bad := []
	var kinds := ["pickup", "sedan", "van"]
	for i in spots.size():
		var v := work_car(kinds[i % 3], Vector3(spots[i].x, 0, spots[i].z), 0.0)
		await secs(0.6)
		for side: Vector3 in [Vector3(0, 0, 1), Vector3(0, 0, -1), Vector3(1, 0, 0.1), Vector3(-1, 0, 0.1)]:
			var out := Vector3(side.x * (v.d.half_width + 0.5), 0, side.z * (float(v.d.length) * 0.5 + 0.6))
			var at := v.to_global(out)
			p.place(Vector3(at.x, Warehouse.HIGH + 0.05, at.z), 0.0)
			face(v.global_position + Vector3.UP * 0.8)
			await secs(0.25)
			if not Warehouse.upstairs(p.global_position):
				continue
			if not p.haul._spot().is_empty() or not p.handles.hot.is_empty() or p.focus != null or p.plates._behind() != null or Helper.me._mark_at(p):
				bad.append([v.kind, side, p.prompt])
		check("%s under %s: nothing through the floor" % [v.kind, spots[i].round()], bad.is_empty())
		if not bad.is_empty():
			print("     ", bad)
		p.place(v.to_global(Vector3(0, 0.1, float(v.d.length) * 0.5 + 0.6)), 0.0)
		face(v.global_position + Vector3.UP * 0.8)
		await secs(0.4)
		var spot := p.haul._spot()
		check("beside it, downstairs: '%s'" % spot.get("name", ""), spot.get("node") == v)
		main.session.traffic.remove(v)
		await secs(0.2)
	var c := work_car("sedan", Vector3(spots[0].x, 0, spots[0].z), 0.0)
	await secs(0.5)
	var crime: CrimeChop = main.session.mission.crimes.begin("chop", {"car": c})
	var e: Dictionary = crime.parts[0]
	var on: Vector3 = c.to_global(e.at)
	p.place(Vector3(on.x, Warehouse.HIGH + 0.05, on.z), 0.0)
	await secs(0.4)
	check("no taking apart from up there: '%s'" % p.prompt, not "Hold to take" in p.prompt)
	p.place(Vector3(Garage.BENCH.x + 3.4, Warehouse.HIGH + 0.05, Garage.BENCH.z + 0.9), 0.0)
	main.session.mission.crimes.drop()
	await secs(0.4)
	check("and nothing at the bench under the floor: '%s'" % p.prompt, not "apart" in p.prompt and not "Upgrades" in p.prompt)


## The tarp in a garage as full as the save it is given: how long frames take before, when it goes on, with it on, and off again.
func h_tarp_real() -> void:
	Save.fetch()
	await _free_roam()
	H = main.session.mission.house
	H.guests.visit_cd = 1e9
	Hideout.data().tarp = 3
	var h := p.haul
	p.place(Vector3(20.0, 0.1, 4.0), 0.0)
	await secs(5.0)
	var tr: Traffic = main.session.traffic
	print("     cars %d, npcs %d, junk %d, garage %d" % [tr.cars.size(), main.session.crowd.npcs.size(), Junk.all.size(), Save.garage.size()])
	var v := work_car("pickup", Vector3(18.0, 0, -14.0), 0.0)
	for i in int(Settings.user_args.get("people", "4")):
		var n := await bundle(v.to_global(Vector3(3.0, 0.2, i * 1.0 - 1.0)))
		var no := h._free_place({"node": v, "where": "bed"})
		if no >= 0:
			h._lay(n, {"node": v, "where": "bed"}, no)
		else:
			main.session.crowd.npcs.erase(n)
			n.queue_free()
	await secs(2.0)
	p.place(v.to_global(Vector3(0.0, 0.1, float(v.d.length) * 0.5 + 0.6)), 0.0)
	face(v.to_global(Vector3(0, 0.9, 0)), -0.3)
	var frames := func(what: String, n: int) -> void:
		var all := []
		for f in n:
			var t1 := Time.get_ticks_usec()
			await get_tree().process_frame
			all.append((Time.get_ticks_usec() - t1) * 0.001)
		var sum: float = all.reduce(func(a: float, b: float) -> float: return a + b, 0.0)
		var at := all.find(all.max())
		print("     LAG %s: average %.1f ms, longest %.0f ms (frame %d), over 30 ms: %d. prompt '%s'" % [what, sum / n, all.max(), at, all.filter(func(q: float) -> bool: return q > 30.0).size(), p.prompt])
	await secs(1.0)
	await frames.call("before", 100)
	for round_ in 2:
		if not Tarp.on(v):
			var t0 := Time.get_ticks_usec()
			Tarp.put(v)
			print("     LAG putting it on: %.1f ms" % ((Time.get_ticks_usec() - t0) * 0.001))
		await frames.call("going on", 20)
		await frames.call("on", 150)
		var t2 := Time.get_ticks_usec()
		Tarp.off(v)
		print("     LAG taking it off: %.1f ms" % ((Time.get_ticks_usec() - t2) * 0.001))
		await frames.call("coming off", 20)
		await frames.call("off", 100)


## With everything bought: a person-wide way through every door and opening, a good step on both sides. The things there already moved for it are checked too.
func h_doorways() -> void:
	await roam_with({"own": true, "fix": all_fixed(), "kit": Goods.HOUSE.keys()})
	await secs(0.5)
	var ways := [ # name, u and v of the middle, whether one walks along v, floor
		["office, from the lounge", 6.9, 4.87, true, true], ["office, from the hall", 7.0, 9.93, true, true], ["lounge to the hall", 13.6, 9.93, true, true], ["by the pool table", 22.0, 9.93, true, true],
		["armory", 14.53, 7.8, false, true], ["shakedown room", 6.6, 20.45, true, true], ["bedroom", 20.43, 4.3, false, true], ["way round to the rooms", 26.8, 13.45, true, true],
		["head of the stairs", 1.1, 12.9, true, true], ["elevator, upstairs", -0.2, 19.0, false, true], ["way in from the hall", 2.4, 2.65, false, false], ["foot of the stairs", 1.1, 4.3, true, false], ["elevator, downstairs", -8.5, 18.4, false, false]]
	for i in 13:
		var d: Array = Warehouse.cell_door(i)
		ways.append(["room %d" % (i + 1), d[0].x + 0.10, d[0].y, true, true])
	var space := p.get_world_3d().direct_space_state
	var skip: Array[RID] = [p.get_rid()]
	for d: WalkDoor in H.w.doors.values():
		for c in d.find_children("*", "CollisionObject3D", true, false):
			skip.append(c.get_rid())
	for w: Array in ways:
		var hit := []
		for i in range(-9, 10): # from 0.9 before it to 0.9 behind it
			var q := PhysicsShapeQueryParameters3D.new()
			var s := CylinderShape3D.new()
			s.radius = 0.36
			s.height = 1.3
			q.shape = s
			q.exclude = skip
			q.collision_mask = 1
			var o := i * 0.1
			var at := Warehouse.at(w[1] + (0.0 if w[3] else o), w[2] + (o if w[3] else 0.0), (Warehouse.HIGH if w[4] else Warehouse.LOW) + 0.95)
			q.transform = Transform3D(Basis.IDENTITY, at)
			for r in space.intersect_shape(q, 4):
				var n: Node = r.collider
				var t := "%s/%s" % [n.get_parent().name, n.name]
				if t not in hit:
					hit.append(t)
		check("%s is clear %s" % [w[0], hit if not hit.is_empty() else ""], hit.is_empty())


## The list beside the map folds away by key and by click, and is still folded when the map is opened again.
func h_map_list() -> void:
	await roam_with({"own": true})
	var map: CityMap = main.hud.map if "map" in main.hud else null
	if map == null:
		map = main.find_children("*", "CityMap", true, false)[0]
	Settings.map_list = true
	map.open()
	await secs(0.3)
	await snap("list_open")
	var key := InputEventKey.new()
	key.keycode = KEY_H
	key.pressed = true
	var side: Places = map.side
	var wide := side._panel()
	check("open: %s" % wide.size, wide.size.x > 400.0)
	map._input(key)
	check("folded by the key", not Settings.map_list and side._panel().size.x == 0.0 and side._row_at(wide.get_center()) < 0)
	map.close()
	await secs(0.2)
	map.open()
	await secs(0.2)
	check("still folded", not Settings.map_list)
	await snap("list_folded")
	var was := main.session.mission.waypoint as Vector3
	for down in [true, false]:
		var e := InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_LEFT
		e.pressed = down
		var inv: Transform2D = map.get_global_transform()
		e.position = inv * wide.get_center()
		map._input(e)
	check("a click there marks the map now", main.session.mission.waypoint != was)
	for down in [true, false]:
		var e := InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_LEFT
		e.pressed = down
		e.position = map.get_global_transform() * side._bar().get_center()
		map._input(e)
	check("opened again by a click on its title", Settings.map_list)
	map.close()


## The computer on the desk, from the chair and from the side.
func h_desk() -> void:
	await roam_with({"own": true, "fix": {"lights": 2, "office": 1, "computer": 1}}, 5000)
	var c := Camera3D.new()
	Game.world.add_child(c)
	c.fov = 45.0
	for q: Array in [[Vector2(4.05, 7.75), 1.35, Vector2(5.0, 7.75), 1.02], [Vector2(3.1, 9.1), 1.70, Vector2(4.95, 7.75), 0.90]]:
		var f: float = Warehouse.HIGH
		c.global_position = Warehouse.at(q[0].x, q[0].y, f + q[1])
		c.look_at(Warehouse.at(q[2].x, q[2].y, f + q[3]))
		p.global_position = Warehouse.at(3.2, 6.0, f)
		c.make_current()
		await secs(0.8)
		await snap("desk")
	check("there it is", Hideout.fixed("computer") == 1)



# ---------------------------------------------------------------- 4.2: motorcycles

func bike_at(kind: String, at: Vector3, yaw: float) -> Bike:
	var b: Bike = main.session.traffic.spawn(kind, Transform3D(Basis(Vector3.UP, yaw), at), BikeSpots.PAINT[kind][0], {"age": 0.1, "police": kind == "policebike"})
	b.keep = true
	b.locked = false
	b.stolen = true
	return b


func clear_road() -> void:
	main.session.traffic.set_process(false)
	for v: Variant in main.session.traffic.cars.duplicate():
		if is_instance_valid(v) and v != main.session.traffic.tow:
			main.session.traffic.remove(v)
	calm(400.0)


func keys_up() -> void:
	for a: String in ["gas", "brake", "left", "right", "handbrake", "sprint", "fwd", "back", "interact", "punch", "shove"]:
		Input.action_release(a)


## What one kind does on the road. --kind=
func h_bike_ride() -> void:
	await roam_with({}, 5000)
	await secs(0.5)
	var kind: String = Settings.user_args.get("kind", "sport")
	Weather.wet = 0.0
	main.session.weather.set_process(false)
	clear_road()
	var z := City.CZ + 2.0
	var b := bike_at(kind, Vector3(-52, 0.05, z), -PI * 0.5)
	await secs(1.0)
	check("stands: up %.3f at %.2f, moved %.2f" % [b.global_basis.y.y, b.global_position.y, b.global_position.distance_to(Vector3(-52, 0.05, z))], b.global_basis.y.y > 0.995 and absf(b.global_position.y) < 0.12 and not b.fallen)
	p.place(b.door_pos(-1.0) + Vector3.UP * 0.1, -PI * 0.5)
	p._enter(b)
	await secs(1.0)
	check("on it, engine on", p.car == b and b.engine_on and b.rider(0) == p.body)
	var t := 0.0
	var tilt := 0.0
	var sixty := -1.0
	Input.action_press("gas")
	while b.global_position.x < 60.0 and t < 12.0:
		await get_tree().physics_frame
		t += 1.0 / 60.0
		tilt = maxf(tilt, 1.0 - b.global_basis.y.y)
		if sixty < 0.0 and b.speed > 26.8:
			sixty = t
	Input.action_release("gas")
	print("  .    %s: 0-60 mph %.1f s, %.1f m/s after 112 m, %.1f s" % [kind, sixty, b.speed, t])
	check("straight on: %.2f m off, tilt %.3f" % [absf(b.global_position.z - z), tilt], absf(b.global_position.z - z) < 0.6 and tilt < 0.06 and not b.fallen)
	var at := b.speed
	var from := b.global_position
	Input.action_press("brake")
	t = 0.0
	while b.speed > 0.3 and t < 8.0:
		await get_tree().physics_frame
		t += 1.0 / 60.0
	Input.action_release("brake")
	check("dry road, straight: brakes from %.1f in %.1f m" % [at, from.distance_to(b.global_position)], not b.fallen and from.distance_to(b.global_position) < at * at / 10.0 + 4.0)
	# a circle
	b.global_transform = Transform3D(Basis(Vector3.UP, -PI * 0.5), Vector3(-52, 0.05, z))
	b.linear_velocity = Vector3(11, 0, 0)
	b.reset_physics_interpolation()
	Input.action_press("left")
	var most := 0.0
	var yaw := 0.0
	var way := 0.0
	for i in 45:
		Input.action_press("gas", 0.3)
		await get_tree().physics_frame
		most = maxf(most, absf(b.lean))
		yaw += b.angular_velocity.y / 60.0
		way += b.speed / 60.0
	print("  .    turn at %.1f m/s: %.0f degrees in 0.75 s, radius %.1f m, leaned %.0f degrees" % [b.speed, rad_to_deg(yaw), way / maxf(yaw, 0.01), rad_to_deg(most)])
	check("leans into it, and turns", b.lean > 0.3 and yaw > 0.3 and most < 1.05 and not b.fallen)
	keys_up()
	# round on the spot, slowly
	b.global_transform = Transform3D(Basis(Vector3.UP, -PI * 0.5), Vector3(-30, 0.05, z))
	b.linear_velocity = Vector3(3, 0, 0)
	Input.action_press("left")
	yaw = 0.0
	way = 0.0
	for i in 60:
		Input.action_press("gas", 0.12)
		await get_tree().physics_frame
		yaw += b.angular_velocity.y / 60.0
		way += b.speed / 60.0
	check("tight when slow: radius %.1f m" % (way / maxf(yaw, 0.01)), way / maxf(yaw, 0.01) < 3.6)
	keys_up()
	# back wheel out and in again
	b.global_transform = Transform3D(Basis(Vector3.UP, -PI * 0.5), Vector3(-52, 0.05, z - 2.0))
	b.linear_velocity = Vector3(13, 0, 0)
	Input.action_press("handbrake")
	Input.action_press("left")
	var slip := 0.0
	for i in 40:
		await get_tree().physics_frame
		slip = maxf(slip, absf(b.linear_velocity.dot(b.global_basis.x)))
	keys_up()
	await secs(0.8)
	check("slides %.1f m/s sideways and is caught again" % slip, slip > 1.0 and not b.fallen and absf(b.linear_velocity.dot(b.global_basis.x)) < 0.8)
	# wheelie
	b.global_transform = Transform3D(Basis(Vector3.UP, -PI * 0.5), Vector3(-52, 0.05, z))
	b.linear_velocity = Vector3(8, 0, 0)
	Input.action_press("gas")
	Input.action_press("sprint")
	await secs(1.0)
	var up := b.lift
	keys_up()
	await secs(0.6)
	check("the front comes up (%.2f) and down" % up, up > 0.8 and b.lift < 0.05 and not b.fallen)
	# backwards
	Input.action_press("brake")
	await secs(1.0)
	while b.speed > 0.2:
		await get_tree().physics_frame
	await secs(1.2)
	check("pushed back: %.1f m/s" % b.speed, b.speed < -0.7 and b.speed > -3.0)
	keys_up()
	await secs(1.0)
	check("a foot down", b.foot > 0.95 and absf(b.speed) < 0.2)


## Rain, paint, a wall, coming off, picking it up, being hit while parked. --kind=
func h_bike_fall() -> void:
	await roam_with({}, 5000)
	await secs(0.5)
	var kind: String = Settings.user_args.get("kind", "courier")
	main.session.weather.set_process(false)
	clear_road()
	var line := City.CZ
	for wet: float in [0.0, 1.0]:
		Weather.wet = wet
		for on_line: bool in [false, true]:
			var b := bike_at(kind, Vector3(-52, 0.05, line + (0.0 if on_line else 2.2)), -PI * 0.5)
			p._enter(b)
			await secs(0.2)
			b.linear_velocity = Vector3(16, 0, 0)
			Input.action_press("brake")
			for i in 70:
				await get_tree().physics_frame
				if b.fallen:
					break
			keys_up()
			check("hard on the brake, %s, %s: %s" % ["wet" if wet > 0.0 else "dry", "on the line" if on_line else "beside it", "down" if b.fallen else "up"], b.fallen == (on_line and wet > 0.0))
			await secs(0.6)
			if p.car == b:
				p._exit_car()
			await secs(2.2)
			p.hp = 100.0
			main.session.traffic.remove(b)
	Weather.wet = 0.0
	# into something solid
	var b := bike_at(kind, Vector3(-40, 0.05, line + 2.0), -PI * 0.5)
	var wall: Vehicle = main.session.traffic.spawn("van", Transform3D(Basis(Vector3.UP, 0.0), Vector3(-12, 0.05, line + 2.0)), Color.GRAY)
	p._enter(b)
	await secs(0.3)
	b.linear_velocity = Vector3(17, 0, 0)
	Input.action_press("gas")
	for i in 200:
		await get_tree().physics_frame
		if p.car == null:
			break
	keys_up()
	check("thrown off at %.1f m/s" % p.knock.length(), p.car == null and b.fallen and p.state == Player.State.FOOT)
	await secs(3.0)
	check("alive with %.0f, on the street at %.2f" % [p.hp, p.global_position.y], p.hp > 5.0 and p.hp < 95.0 and p.global_position.y > -0.1 and p.global_position.y < 0.6)
	check("the bike lies there: up %.2f, %.2f m/s, at %.2f" % [b.global_basis.y.y, b.linear_velocity.length(), b.global_position.y], b.global_basis.y.y < 0.6 and b.linear_velocity.length() < 0.6 and b.global_position.y > -0.3 and b.global_position.y < 0.8)
	for ride in p.body.pose.pegs:
		check("his feet are his own again", false)
	p.place(b.door_pos(-1.0) + Vector3.UP * 0.1, 0.0)
	var to := b.global_position - p.global_position
	p.cam.yaw = atan2(-to.x, -to.z)
	await secs(0.3)
	check("prompt '%s'" % p.prompt, p.prompt == "Hold to pick it up")
	Input.action_press("interact")
	for i in 150:
		await get_tree().physics_frame
		if not b.fallen:
			break
	keys_up()
	await secs(1.0)
	check("stands again: up %.3f at %.2f" % [b.global_basis.y.y, b.global_position.y], not b.fallen and b.global_basis.y.y > 0.99 and absf(b.global_position.y) < 0.15)
	p.hp = 100.0
	b.hp = 90.0
	p._enter(b)
	await secs(0.3)
	check("and is ridden on", p.car == b)
	# off it at speed: it rolls on, wavers and falls over
	b.global_transform = Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(-20, 0.05, line - 2.0))
	b.linear_velocity = Vector3(-10, 0, 0)
	await secs(0.1)
	p._exit_car()
	await secs(3.5)
	check("rolled on without him and lay down", b.fallen and p.car == null)
	b.pick_up()
	# a car runs into a parked one
	b.global_transform = Transform3D(Basis(Vector3.UP, 0.0), Vector3(-20, 0.05, line + 2.0))
	b.linear_velocity = Vector3.ZERO
	await secs(1.2)
	wall.global_transform = Transform3D(Basis(Vector3.UP, -PI * 0.5), Vector3(-34, 0.05, line + 2.0))
	wall.freeze = false
	wall.linear_velocity = Vector3(9, 0, 0)
	wall.coast()
	await secs(2.5)
	check("knocked over where it stood", b.fallen)


## Which gaps it goes through that a car does not: an alley, a door, between two parked cars, up and down steps.
func h_bike_gaps() -> void:
	await roam_with({}, 5000)
	await secs(0.5)
	Weather.wet = 0.0
	main.session.weather.set_process(false)
	clear_road()
	var b := bike_at("cruiser", Vector3(-40, 0.05, City.CZ + 2.0), -PI * 0.5)
	for z: float in [City.CZ + 1.45, City.CZ + 2.55]:
		pass
	for side: float in [-1.0, 1.0]: # 1.1 m between them
		main.session.traffic.spawn("sedan", Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(-20, 0.05, City.CZ + 2.0 + side * (0.55 + float(Mat.car_data.sedan.half_width)))), Color.GRAY)
	await secs(0.5)
	p._enter(b)
	await secs(0.3)
	b.linear_velocity = Vector3(6, 0, 0)
	Input.action_press("gas", 0.4)
	await secs(3.0)
	keys_up()
	check("between two cars, %.1f %.2f %.1f" % [b.global_position.x, b.global_position.z - City.CZ, b.speed], b.global_position.x > -15.0 and not b.fallen and p.car == b)
	# onto the pavement and off again
	b.global_transform = Transform3D(Basis(Vector3.UP, PI), Vector3(-6, 0.05, City.CZ - 5.0))
	b.linear_velocity = Vector3(0, 0, -5)
	b.global_transform = Transform3D(Basis(Vector3.UP, 0.0), Vector3(-26, 0.05, City.CZ - 4.0))
	Input.action_press("gas", 0.4)
	await secs(0.7)
	keys_up()
	var wd: WalkDoor = null
	for d in WalkDoor.all:
		if d.is_visible_in_tree() and d.global_position.distance_to(Vector3(24.7, 0, -4)) < 2.0:
			wd = d
	check("a door for people: %.2f wide" % (wd.wide if wd else 0.0), wd != null)
	if wd:
		var on := -signf(wd.to_local(Vector3(24.7, 0, -8)).z)
		var t := Transform3D(Basis.looking_at(wd.global_basis.z * on), wd.global_position - wd.global_basis.z * on * 2.6 + Vector3.UP * 0.06)
		b.global_transform = t
		b.linear_velocity = Vector3.ZERO
		b.reset_physics_interpolation()
		await secs(0.6)
		Input.action_press("gas", 0.15)
		for i in 260:
			await get_tree().physics_frame
			if p.prompt == "Push the door open":
				await tap("shove")
			if signf(wd.to_local(b.global_position).z) == on and absf(wd.to_local(b.global_position).z) > 1.4:
				break
		keys_up()
		check("ridden through it: %.1f past" % (wd.to_local(b.global_position).z * on), wd.to_local(b.global_position).z * on > 1.0 and not b.fallen and p.car == b)
	b.global_transform = Transform3D(Basis(Vector3.UP, 0.0), Vector3(-26, 0.05, City.CZ - 4.0))
	b.linear_velocity = Vector3(0, 0, -5)
	Input.action_press("gas", 0.4)
	await secs(0.7)
	keys_up()
	check("up the kerb: at %.2f" % b.global_position.y, b.global_position.y > 0.08 and not b.fallen and p.car == b)


func h_bike_tip() -> void:
	await roam_with({}, 5000)
	main.session.weather.set_process(false)
	clear_road()
	var b := bike_at("cruiser", Vector3(-40, 0.05, City.CZ + 2.0), -PI * 0.5)
	await secs(1.5)
	b.go_down(1.0)
	for i in 12:
		await secs(0.15)
		print("  .    up %.2f y %.2f w %s tipped %.2f freeze %s contacts %d" % [b.global_basis.y.y, b.global_position.y, b.angular_velocity, b.tipped, b.freeze, b.get_contact_count()])
	check("over", b.global_basis.y.y < 0.4)


## A motorcycle in everything built round the cars. --part=garage|chop|tow|truck|lift|across
func h_bike_things() -> void:
	match str(Settings.user_args.get("part", "garage")):
		"garage": await _bikes_kept()
		"chop": await _bike_apart()
		"tow": await _bike_towed()
		"truck": await _bike_in_truck()
		"lift": await _bike_lifted()
		"across": await _bike_across()


func _bikes_kept() -> void:
	var before := Settings.user_args.has("again")
	if before:
		Save.fetch()
		await _free_roam()
		await secs(3.0)
		var back: Array = main.session.traffic.cars.filter(func(v: Variant) -> bool: return is_instance_valid(v) and v is Bike and v.has_meta("slot"))
		check("three of them are back: %d" % back.size(), back.size() == 3)
		for b: Bike in back:
			check("%s in space %d, up %.2f at %.2f, colour %s" % [b.kind, Garage.bay_of(b.global_position) + 1, b.global_basis.y.y, b.global_position.y, b.color.to_html(false)], Garage.bay_of(b.global_position) == 4 and b.global_basis.y.y > 0.99 and absf(b.global_position.y) < 0.12)
		check("the dent is still in it", back.any(func(b: Bike) -> bool: return b.visual.dents[0].w > 0.01))
		check("one in the yard", main.session.traffic.cars.any(func(v: Variant) -> bool: return is_instance_valid(v) and v is Bike and v.has_meta("yard")))
		return
	await roam_with({"own": true}, 9000)
	Save.garage = []
	Save.yard = []
	calm(400.0)
	var i := 0
	for k: String in ["scooter", "sport", "cruiser"]:
		var b := bike_at(k, Garage.bay(4) + Vector3((i - 1) * 1.05, 0.05, 0), Garage.bay_yaw(4))
		b.keep = false
		if k == "sport":
			b.visual.dent(Vector3(0.1, 0.8, -0.2), 0.1)
		i += 1
	bike_at("courier", Vector3(12, 0.05, -14), 0.4)
	await secs(5.0)
	check("three in the garage, one in the yard: %d and %d" % [Save.garage.size(), Save.yard.size()], Save.garage.size() == 3 and Save.yard.size() == 1)
	check("they take one space", Garage.counted(Save.garage) == 1)
	check("still standing", main.session.traffic.cars.filter(func(v: Variant) -> bool: return is_instance_valid(v) and v is Bike and v.fallen).is_empty())
	var s: Bike = main.session.traffic.cars.filter(func(v: Variant) -> bool: return is_instance_valid(v) and v is Bike and v.kind == "sport")[0]
	s.hp = 40.0
	var cost := Garage.fix_cost(s)
	Garage.me.fix(s)
	check("mended for $%d" % cost, s.hp == 100.0 and cost > 0)
	s.visual.dent(Vector3(0.1, 0.8, -0.2), 0.1)
	check("the docks take it for $%d" % main.session.mission.jobs.pay_for(s) if main.session.mission.jobs.has_method("pay_for") else "worth something", s.spec.pay > 0)
	var list := Finder.places("scooter")
	check("the computer knows %d scooters" % list.size(), list.size() >= 4)
	Finder.mark(list[0], true)
	check("marked on the map", Finder.marks().size() == 1 and Hideout.data().marks[0][3] == "scooter")
	Garage.last_look()
	Save.keep()


func _bike_apart() -> void:
	var w := await work_with({"chop": 28})
	Work.rush = 5.0
	var b := bike_at("cruiser", Garage.bay(10) + Vector3(0, 0.05, 0), Garage.bay_yaw(10))
	b.keep = false
	await secs(2.5)
	var all := CrimeChop.everything(b)
	var sum: int = all.reduce(func(n: int, e: Dictionary) -> int: return n + CrimeChop.price(b, all, e), 0)
	print("  .    ", all.map(func(e: Dictionary) -> String: return "%s $%d" % [e.name, CrimeChop.price(b, all, e)]), " together $%d, whole $%d" % [sum, b.spec.pay])
	check("worth less in parts than twice the bike", sum > b.spec.pay * 0.3 and sum < b.spec.pay * 1.3)
	w.add("chop", b)
	Game.set_mode(Game.Mode.PLAY)
	await comes(func() -> bool: return Save.parts.size() >= all.size(), 55.0)
	check("Danny took it apart: %d of %d" % [Save.parts.size(), all.size()], Save.parts.size() == all.size())


func _bike_towed() -> void:
	await roam_with({}, 5000)
	main.session.weather.set_process(false)
	clear_road()
	var tow: Vehicle = main.session.traffic.tow
	main.session.mission._move_car(tow, Transform3D(Basis(Vector3.UP, -PI * 0.5), Vector3(-30, 0.1, City.CZ + 2.0)))
	var b := bike_at("courier", Vector3(-30 - tow.d.length * 0.5 - 2.4, 0.05, City.CZ + 2.0), -PI * 0.5)
	b.stolen = false
	await secs(1.0)
	p.place(tow.door_pos(-1.0), 0.0)
	p._enter(tow)
	await secs(1.6)
	check("prompt '%s'" % p.prompt, p.prompt == "Hook it up")
	Input.action_press("shove")
	await secs(0.1)
	Input.action_release("shove")
	var t := 0.0
	while tow.hitch.state != TowHitch.S.HELD and t < 12.0:
		await secs(0.2)
		t += 0.2
	check("on the hook after %.1f s, nose at %.2f" % [t, (b.global_transform * Vector3(0, 0, b.d.axles[0])).y], tow.hitch.load == b and tow.hitch.state == TowHitch.S.HELD)
	Input.action_press("gas")
	await secs(3.0)
	keys_up()
	var gap := b.global_position.distance_to(tow.global_position)
	check("comes along: %.1f m behind, up %.2f" % [gap, b.global_basis.y.y], gap < tow.d.length * 0.5 + 3.5 and b.global_basis.y.y > 0.9)
	Input.action_press("brake")
	await secs(1.5)
	keys_up()
	await secs(0.6)
	Input.action_press("shove")
	await secs(0.1)
	Input.action_release("shove")
	await secs(3.0)
	check("set down, and it stands: up %.3f at %.2f" % [b.global_basis.y.y, b.global_position.y], tow.hitch.load == null and not b.fallen and b.global_basis.y.y > 0.99 and absf(b.global_position.y) < 0.15)


func _bike_in_truck() -> void:
	await roam_with({}, 5000)
	main.session.weather.set_process(false)
	clear_road()
	for k: String in ["pickup", "van"]:
		var truck: Vehicle = main.session.traffic.spawn(k, Transform3D(Basis(Vector3.UP, -PI * 0.5), Vector3(-20, 0.07, City.CZ + 2.0)), Color.GRAY)
		truck.locked = false
		truck.stolen = true
		truck.keep = true
		var b := bike_at("courier", Vector3(-20 - truck.d.length * 0.5 - 1.6, 0.05, City.CZ + 2.0), -PI * 0.5)
		await secs(0.8)
		p._enter(b)
		await secs(0.9)
		check("%s: prompt '%s'" % [k, p.prompt], p.prompt == "Roll it in the back")
		await tap("shove")
		await secs(1.8)
		var l: Vector3 = truck.to_local(b.global_position)
		check("in the back at %s" % l.snapped(Vector3.ONE * 0.01), b.aboard == truck and p.car == null and absf(l.z) < truck.d.length * 0.5 and l.y > 0.3)
		p.place(truck.door_pos(-1.0), 0.0)
		p._enter(truck)
		await secs(0.5)
		Input.action_press("gas")
		await secs(2.5)
		keys_up()
		check("rides along at %.1f m/s" % truck.speed, truck.to_local(b.global_position).distance_to(l) < 0.12 and truck.speed > 4.0 and not b.fallen)
		Input.action_press("brake")
		while truck.speed > 0.2:
			await get_tree().physics_frame
		keys_up()
		await secs(0.3)
		p._exit_car()
		p.place(truck.to_global(Vector3(0, 0.1, truck.d.length * 0.5 + 0.9)), truck.global_rotation.y)
		await secs(0.4)
		check("prompt '%s'" % p.prompt, p.prompt == "Roll the motorcycle out")
		await tap("shove")
		await secs(1.5)
		check("out again, standing: %.2f" % b.global_position.y, b.aboard == null and not b.fallen and absf(b.global_position.y) < 0.12 and b.global_basis.y.y > 0.99)
		main.session.traffic.remove(truck)
		main.session.traffic.remove(b)
		await secs(0.2)


func _bike_lifted() -> void:
	await roam_with({"own": true, "fix": {"lift": 1, "lights": 1}}, 5000)
	calm(400.0)
	Hideout.me.lift_to = Warehouse.LOW
	H.w.platform.position.y = Warehouse.LOW
	var mid := Warehouse.LIFT.get_center()
	var b := bike_at("cruiser", Warehouse.at(mid.x, mid.y, Warehouse.LOW) + Vector3.UP * 0.05, 0.0)
	p.place(Warehouse.at(mid.x + 1.0, mid.y, Warehouse.LOW) + Vector3.UP * 0.1, 0.0)
	await secs(1.5)
	H.call_lift()
	await secs(8.0)
	check("up with it: %.2f of %.2f" % [b.global_position.y, Warehouse.HIGH], absf(b.global_position.y - Warehouse.HIGH) < 0.12 and not b.fallen and b.global_basis.y.y > 0.99)
	p._enter(b)
	await secs(1.0)
	check("ridden off up there", p.car == b)
	H.call_lift()
	await secs(8.0)
	check("and down: %.2f" % b.global_position.y, absf(b.global_position.y - Warehouse.LOW) < 0.12 and p.car == b)


func _bike_across() -> void:
	await roam_with({"own": true, "fix": {"hand": 1}}, 5000)
	main.session.weather.set_process(false)
	main.session.police.set_physics_process(false)
	clear_road()
	var b := bike_at("cruiser", Vector3(-20, 0.05, City.CZ + 2.0), -PI * 0.5)
	await secs(1.0)
	var n := somebody(b.global_position + Vector3(-1.0, 0.1, 1.6), 0.0)
	n.go_limp(500.0)
	p.grab.tie(n)
	await secs(1.0)
	p.haul.pick(n)
	p.place(b.to_global(Vector3(0.95, 0.1, b.d.pillion[2])), b.global_rotation.y + PI * 0.5)
	await secs(1.0)
	check("prompt '%s'" % p.prompt, p.prompt.begins_with("Lay across the back"))
	await tap("interact")
	await secs(1.2)
	check("lies across it", n.lies_in == b and b.burden() == n)
	var hips := n.human.lying_or(Vector3.ZERO)
	var there := b.to_local(hips)
	check("hips over the seat: %s" % b.to_local(hips).snapped(Vector3.ONE * 0.01), absf(b.to_local(hips).x) < 0.25 and b.to_local(hips).y > 0.7)
	check("no seat left for Danny", Helper.me.side._seat(b) == 0.0)
	p.place(b.door_pos(-1.0), 0.0)
	p._enter(b)
	await secs(0.4)
	Input.action_press("gas")
	await secs(2.0)
	keys_up()
	check("carried along at %.1f m/s, heavier to steer %.1f" % [b.speed, b.weight], b.speed > 5.0 and b.weight == 1.0 and b.to_local(n.human.lying_or(Vector3.ZERO)).distance_to(there) < 0.5)
	b.go_down(1.0)
	await secs(1.5)
	check("and in the road when it falls", n.lies_in == null and b.burden() == null and n.lying_at().distance_to(b.global_position) < 15.0 and n.state == Npc.S.DOWN)
	b.pick_up()
	check("free for Danny again", Helper.me.side._seat(b) == 1.0)
	var man := Helper.me.man
	man.ride(b, 1.0)
	await secs(0.5)
	check("Danny sits behind", b.rider(1) == man.human and man.state == Npc.S.DRIVE)
	man.step_out(b, 1.0)
	await secs(0.3)
	check("and gets off", b.rider(1) == null and man.human.position.length() < 0.01 and man.human.pose.pegs.is_empty())


## Who else rides: placed about town, one in traffic, two of the police that come down the alley too. --part=town|road|police|fight
func h_bike_others() -> void:
	match str(Settings.user_args.get("part", "town")):
		"town": await _bikes_about()
		"road": await _bike_traffic()
		"police": await _bike_police()
		"fight": await _bike_fight()


func _bikes_about() -> void:
	await roam_with({}, 5000)
	var cars_: int = main.session.traffic.cars.filter(func(v: Variant) -> bool: return is_instance_valid(v) and not v is Bike).size()
	await secs(9.0)
	var on: Array = main.session.traffic.cars.filter(func(v: Variant) -> bool: return is_instance_valid(v) and v is Bike)
	print("  .    %d bikes near the start, %d cars: %s" % [on.size(), cars_, on.map(func(b: Bike) -> String: return "%s at %s" % [b.kind, b.global_position.round()])])
	check("a few of them", on.size() >= 3 and on.size() < 22)
	check("all on their wheels", on.all(func(b: Bike) -> bool: return not b.fallen and b.global_basis.y.y > 0.98))
	check("one outside the bar", on.any(func(b: Bike) -> bool: return b.global_position.distance_to(BikeSpots.BAR) < 1.0))
	var b: Bike = on[0]
	var was := b.global_position
	await secs(6.0)
	check("they stay put", b.global_position.distance_to(was) < 0.1)


func _bike_traffic() -> void:
	await roam_with({}, 5000)
	clear_road()
	main.session.traffic.set_process(false)
	var b := bike_at("courier", Vector3(-54, 0.05, City.CZ + 1.8), -PI * 0.5)
	b.keep = false
	b.ai = TrafficDriver.new()
	b.ai.setup(b, main.session.traffic, Vector3.RIGHT)
	b.add_child(b.ai)
	b.engine_on = true
	await secs(1.0)
	main.session.crowd.fill(b) if main.session.crowd.has_method("fill") else null
	if b.driver == null:
		var n := somebody(b.global_position + Vector3(2, 0, 2))
		n.ride(b)
	var far := 0.0
	var last := b.global_position
	var worst := 0.0
	for i in 340:
		await secs(0.1)
		if not is_instance_valid(b) or b.fallen:
			break
		far += b.global_position.distance_to(last)
		last = b.global_position
		var side := minf(absf(absf(last.z - City.street_z(last.z)) - 1.8), absf(absf(last.x - City.avenue_x(last.x)) - 1.8))
		if absf(last.x - City.avenue_x(last.x)) > 14.0 or absf(last.z - City.street_z(last.z)) > 14.0:
			worst = maxf(worst, side)
	check("rode %.0f m in traffic without falling, at most %.1f m off its lane" % [far, worst], is_instance_valid(b) and not b.fallen and far > 120.0 and worst < 1.6)


func _bike_police() -> void:
	await roam_with({}, 5000)
	main.session.weather.set_process(false)
	Weather.wet = 0.4
	await secs(0.5)
	clear_road()
	p.place(Vector3(0.0, 0.1, 36.0), 0.0)
	Game.add_heat(5.0)
	var pol: Police = main.session.police
	var got := false
	for i in 200:
		p.hp = 100.0
		p.arrest = 0.0
		await secs(0.1)
		if pol.units.any(func(v: Variant) -> bool: return is_instance_valid(v) and v is Bike):
			got = true
			break
	check("one comes at %d badges" % Game.wanted, got)
	if not got:
		return
	var b: Bike = pol.units.filter(func(v: Variant) -> bool: return is_instance_valid(v) and v is Bike)[0]
	check("lights on, somebody on it", b.is_police and b.driver is Npc and b.rider(0) != null)
	# down the alley from south to north
	pol.crumbs.clear()
	pol.set_physics_process(false)
	for z in range(38, -30, -4):
		pol.crumbs.append(Vector3(0.0, 0.0, z))
	pol.sees_player = false
	pol.last_seen = Vector3(0, 0, -36)
	p.place(Vector3(3.0, 0.1, -37.0), 0.0)
	b.global_transform = Transform3D(Basis(Vector3.UP, 0.0), Vector3(0.0, 0.05, 40.0))
	b.linear_velocity = Vector3(0, 0, -6)
	b.freeze = false
	var deep := 99.0
	for i in 110:
		p.hp = 100.0
		p.arrest = 0.0
		await secs(0.1)
		if is_instance_valid(b):
			deep = minf(deep, b.global_position.z) if absf(b.global_position.x) < 4.0 else deep
	check("follows down the alley: as far as %.0f" % deep, deep < -10.0)


func _bike_fight() -> void:
	await roam_with({}, 5000)
	main.session.weather.set_process(false)
	main.session.police.set_physics_process(false)
	clear_road()
	var b := bike_at("sport", Vector3(-30, 0.05, City.CZ + 2.0), -PI * 0.5)
	await secs(0.5)
	p._enter(b)
	p.saddle.weapon = "crowbar"
	await secs(0.5)
	for side: float in [1.0, -1.0]:
		b.global_transform = Transform3D(Basis(Vector3.UP, -PI * 0.5), Vector3(-30, 0.05, City.CZ + 2.0))
		b.linear_velocity = Vector3(8, 0, 0)
		var n := somebody(b.to_global(Vector3(1.3 * side, 0.1, -7.0)), 0.0)
		var hp := n.hp
		var done := false
		for i in 90:
			await get_tree().physics_frame
			if not done and p.saddle.who == n:
				done = true
				Input.action_press("punch")
			elif done:
				Input.action_release("punch")
		check("hit in passing on the %s: %.0f to %.0f" % ["right" if side > 0 else "left", hp, n.hp], done and (n.state == Npc.S.DOWN or n.hp < hp))
		check("still riding", p.car == b and not b.fallen)
		await secs(0.4)
	var cash := Save.cash
	b.global_transform = Transform3D(Basis(Vector3.UP, -PI * 0.5), Vector3(-30, 0.05, City.CZ + 2.0))
	b.linear_velocity = Vector3(5, 0, 0)
	var m: Npc = null
	for i in 12:
		m = somebody(b.to_global(Vector3(1.2, 0.1, -5.0)), 0.0)
		if Saddle.bag(m):
			break
		main.session.crowd.npcs.erase(m)
		m.queue_free()
	var words := ""
	for i in 90:
		await get_tree().physics_frame
		if p.prompt == "Grab their bag":
			words = p.prompt
			Input.action_press("shove")
		else:
			Input.action_release("shove")
	check("'%s' for $%d" % [words, Save.cash - cash], Save.cash > cash)
	var o := bike_at("policebike", b.to_global(Vector3(1.4, 0, 0)), b.global_rotation.y)
	somebody(o.global_position + Vector3(0, 0, 3)).ride(o)
	o.linear_velocity = b.linear_velocity
	await secs(0.05)
	await secs(0.4)
	await tap("punch")
	await secs(0.5)
	check("knocked off the one beside me", o.fallen and o.driver == null)


## Pictures of every kind: parked, ridden, leaning, with somebody behind. --kind=
func h_bike_look() -> void:
	await roam_with({}, 5000)
	main.session.weather.set_process(false)
	Weather.wet = 0.6
	clear_road()
	main.set_process(false)
	var kind: String = Settings.user_args.get("kind", "cruiser")
	var b := bike_at(kind, Vector3(20, 0.05, City.CZ + 2.0), -PI * 0.5)
	p.place(Vector3(20, 0.1, City.CZ + 5.0), 0.0)
	var c := Camera3D.new()
	main.session.add_child(c)
	c.fov = 34.0
	c.top_level = true
	c.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	var shot := func(at: Vector3, to: Vector3, name_: String) -> void:
		var on := b.get_global_transform_interpolated()
		c.global_position = on * at
		c.look_at(on * to)
		c.make_current()
		print("     %s: bike %s at %s, seen %s, camera %s" % [name_, b.name, b.global_position, b.visual.is_visible_in_tree(), c.global_position])
		await get_tree().process_frame
		await snap(name_)
	await secs(1.0)
	await shot.call(Vector3(-2.6, 1.3, -1.9), Vector3(0, 0.55, 0), "parked")
	p._enter(b)
	await secs(0.8)
	await shot.call(Vector3(-2.7, 1.3, -1.8), Vector3(0, 0.8, 0), "still")
	var n := somebody(b.global_position + Vector3(0, 0, 3))
	n.ride(b, 1.0)
	b.lean = 0.0
	b.linear_velocity = -b.global_basis.z * 13.0
	Input.action_press("gas", 0.5)
	await secs(0.5)
	await shot.call(Vector3(2.9, 1.1, 0.2), Vector3(0, 0.8, 0), "ride")
	b.global_position = Vector3(20, 0.05, City.CZ + 2.0)
	b.global_rotation = Vector3(0, -PI * 0.5, 0)
	b.linear_velocity = -b.global_basis.z * 13.0
	Input.action_press("left")
	await secs(0.35)
	await shot.call(Vector3(-0.6, 0.8, -3.6), Vector3(0, 0.75, 0), "lean")
	keys_up()
	p.cam.make_current()
	n.step_out(b, 1.0)
	n.global_position = Vector3(0, 0, 0)
	b.global_position = Vector3(-20, 0.05, City.CZ + 2.0)
	b.global_rotation = Vector3(0, -PI * 0.5, 0)
	b.linear_velocity = -b.global_basis.z * 12.0
	p.cam.set_shot(3)
	await secs(0.5)
	await snap("eyes")
	b.go_down(1.0)
	await secs(1.8)
	b.global_basis = b.global_basis
	c.global_position = b.global_position + Vector3(2.4, 1.6, 2.4)
	c.look_at(b.global_position + Vector3.UP * 0.2)
	await get_tree().process_frame
	await snap("lying")


# ---------------------------------------------------------------- the dog

## A garage with a dog in it, who has lived there for some nights.
func dog_with(more := {}, extra := {}) -> Mutt:
	var d := {"own": true, "fix": {"hand": 1}, "night_no": 6, "food": 5, "dog": {"home": true, "fed": 3, "name": "Clutch", "since": 2, "cared": 6, "trust": 0.5, "collar": 0, "own": ["bed", "bowl", "kennel"]}}
	d.merge(extra, true)
	(d.dog as Dictionary).merge(more, true)
	await roam_with(d, 9000)
	calm(900.0)
	main.session.weather.set_process(false)
	main.session.police.set_physics_process(false)
	await secs(0.5)
	return Mutt.me


func h_dog() -> void:
	match str(Settings.user_args.get("part", "stray")):
		"stray": await _dog_stray()
		"home": await _dog_home()
		"along": await _dog_along()
		"ride": await _dog_rides()
		"bite": await _dog_bites()
		"nose": await _dog_nose()
		"watch": await _dog_watch()
		"danny": await _dog_danny()
		"lift": await _dog_lift()
		"shots": await _dog_shots()
		"miss": await _dog_miss()


func _dog_stray() -> void:
	await roam_with({"own": true, "night_no": 1, "food": 2}, 500)
	calm(900.0)
	var m := Mutt.me
	check("he sits by the gate, and belongs to nobody", m.visible == false or not Mutt.home())
	p.place(Mutt.GATE + Vector3(0, 0, 1.3), 0.0)
	await secs(0.6)
	check("there he is: %s" % m.global_position.snapped(Vector3.ONE * 0.1), m.visible and m.global_position.distance_to(Mutt.GATE) < 1.0 and absf(m.global_position.y) < 0.2)
	for i in 3:
		Hideout.data().food = 2
		face(m.global_position + Vector3.UP * 0.4)
		await secs(0.3)
		check("prompt '%s'" % p.prompt, p.prompt == "Give him the plate of food")
		await tap("interact")
		await secs(0.8)
		check("fed %d, plates %d" % [Mutt.data().fed, Hideout.data().food], int(Mutt.data().fed) == i + 1 and int(Hideout.data().food) == 1)
		await secs(4.5)
		if i < 2:
			check("not twice a night: '%s'" % p.prompt, p.prompt_action == "" and p.prompt.begins_with("He has eaten"))
			H.sleep()
			Game.set_mode(Game.Mode.PLAY)
			await secs(0.3)
			p.place(Mutt.GATE + Vector3(0, 0, 1.3), 0.0)
			await secs(0.4)
	check("he moves in, and wants a name", Mutt.home() and Game.mode == Game.Mode.PAUSE)
	m._call("  Gasket the Second of Mercer ", true)
	check("called '%s'" % Mutt.called(), Mutt.called() == "Gasket the Secon")
	await secs(14.0)
	check("and walks in: %s" % m.global_position.snapped(Vector3.ONE * 0.1), Garage.inside(m.global_position))
	Save.keep()
	Save.fetch()
	check("kept", Mutt.data().name == "Gasket the Secon" and Mutt.home())


func _dog_home() -> void:
	var m := await dog_with()
	p.place(m.global_position + Vector3(0, 0, 1.2), 0.0)
	await secs(0.5)
	check("prompt '%s'" % p.prompt, p.prompt == "Clutch")
	var page := {}
	Game.page_opened.connect(func(d: Dictionary) -> void: page.clear(); page.merge(d))
	await tap("interact")
	await secs(0.2)
	print("  .    ", page.get("rows", []).map(func(r: Array) -> String: return str(r[0])))
	check("a page about him", page.get("title") == "Clutch")
	Game.set_mode(Game.Mode.PLAY)
	m.pet()
	check("petted", float(Mutt.data().trust) > 0.5)
	await secs(3.0)
	m.feed()
	check("fed", int(Hideout.data().food) == 4)
	await secs(5.5)
	p.place(Vector3(20.0, 0.1, 6.0), PI)
	m.put(Vector3(20.6, 0.03, 5.2), 0.0)
	m._settle("stand", 9.0)
	await secs(0.3)
	m.throw_shoe()
	await secs(1.0)
	check("after it", m.mood == "fetch")
	for i in 100:
		await secs(0.1)
		if m.mood != "fetch":
			break
	check("and back with it, %.1f m away" % m.global_position.distance_to(p.global_position), m.mood == "idle" and m.global_position.distance_to(p.global_position) < 2.2)
	var j := Junk.make("old_tyre", p.global_position + Vector3(0, 1.0, 3.0))
	j.release(Vector3(0, 1, 4), Vector3.ZERO, true)
	m.thrown(j)
	await secs(1.0)
	check("the tire too", m.mood == "fetch")
	for i in 160:
		await secs(0.1)
		if m.mood != "fetch":
			break
	check("dragged here: %.1f m" % j.global_position.distance_to(p.global_position), is_instance_valid(j) and j.global_position.distance_to(p.global_position) < 3.2)
	# a few minutes of doing what he likes, upstairs too
	var where := {}
	m._walk_to(Warehouse.at(11.4, 12.0, Warehouse.HIGH), 3.0)
	for i in 130:
		await secs(0.2)
		if m.going.is_empty():
			break
	check("up the stairs by himself: %.2f" % m.global_position.y, m.global_position.y > Warehouse.HIGH - 0.2)
	m._walk_to(Mutt.BED, 3.0)
	for i in 160:
		await secs(0.2)
		if m.going.is_empty():
			break
	check("and down to his bed: %s" % m.global_position.snapped(Vector3.ONE * 0.1), m.global_position.distance_to(Mutt.BED) < 0.8)
	m.hop = {}
	m.take_nothing() if m.has_method("take_nothing") else null
	var shape := BoxShape3D.new()
	shape.size = Vector3(0.9, 0.5, 0.7)
	for q: Array in [["bed", Mutt.BED], ["kennel", Mutt.KENNEL]]:
		var c := PhysicsShapeQueryParameters3D.new()
		c.shape = shape
		c.collision_mask = 1 | 2
		c.transform.origin = (q[1] as Vector3) + Vector3.UP * 0.4
		check("nothing stands where his %s is" % q[0], p.get_world_3d().direct_space_state.intersect_shape(c, 1).is_empty())


func _dog_along() -> void:
	var m := await dog_with()
	m.put(Vector3(24.7, 0.05, -8.0), 0.0)
	p.place(Vector3(24.7, 0.1, -9.5), 0.0)
	m.come()
	check("he comes", m.out)
	var far := 0.0
	var under := 0.0
	for q: Vector3 in [Vector3(20.0, 0.1, -14.0), Vector3(18.0, 0.1, -28.0), Vector3(18.0, 0.1, -38.0), Vector3(-10.0, 0.1, -40.0), Vector3(-10.0, 0.1, -46.0)]:
		var steps := 0
		while Vector2(p.global_position.x, p.global_position.z).distance_to(Vector2(q.x, q.z)) > 0.3:
			var to := Vector2(p.global_position.x, p.global_position.z).move_toward(Vector2(q.x, q.z), 0.42)
			p.place(Vector3(to.x, 0.1, to.y), 0.0)
			await secs(0.1)
			steps += 1
			if steps > 120:
				print("     held up at %s on the way to %s" % [p.global_position, q])
				p.place(q, 0.0)
				break
			far = maxf(far, m.global_position.distance_to(p.global_position))
			under = minf(under, m.global_position.y)
	await secs(2.5)
	check("stays close: at most %.1f m, now %.1f, lowest %.2f" % [far, m.global_position.distance_to(p.global_position), under], far < 12.0 and m.global_position.distance_to(p.global_position) < 4.0 and under > -0.3)
	m.stay()
	check("sent home", not m.out)


## Up in the freight elevator with him and a loaded wagon, along the passage, and down again by the stairs.
func _dog_lift() -> void:
	var m := await dog_with({}, {"fix": all_fixed()})
	var w := Wagon.mine
	p.place(low(-0.82, 13.4), 0.0)
	await secs(0.4)
	await tap("interact")
	await secs(0.3)
	m.put(low(-3.0, 9.0), 0.0)
	m.come()
	check("wagon in hand, the dog behind", w.held and m.out)
	H.lift_to = Warehouse.LOW
	for q: Vector2 in [Vector2(-3.0, 14.2), Vector2(-5.0, 18.0), Vector2(-9.0, 18.4), Vector2(-12.2, 17.4)]:
		await walk_to(Warehouse.at(q.x, q.y), 14.0, 0.5)
	await secs(2.5)
	check("all in: dog at %s" % Warehouse.uv(m.global_position).snapped(Vector2.ONE * 0.1), Warehouse.LIFT.has_point(Warehouse.uv(p.global_position)) and m.global_position.distance_to(p.global_position) < 4.5)
	H.lift_to = Warehouse.HIGH
	await secs(5.5)
	for q: Vector2 in [Vector2(-9.2, 17.2), Vector2(-8.0, 19.0), Vector2(-3.0, 19.0), Vector2(8.0, 18.9)]:
		await walk_to(Warehouse.at(q.x, q.y), 14.0, 0.5)
	await secs(3.0)
	check("upstairs: me %.2f, wagon %.2f, dog %.2f, %.1f m off" % [p.global_position.y, w.global_position.y, m.global_position.y, m.global_position.distance_to(p.global_position)], p.global_position.y > 4.3 and w.global_position.y > 4.3 and absf(m.global_position.y - p.global_position.y) < 0.4 and m.global_position.distance_to(p.global_position) < 5.0)


## Bullets go by him, and he and Danny go through one door from both sides at once.
func _dog_shots() -> void:
	var m := await dog_with()
	var man: Npc = Helper.me.man
	m.set_physics_process(false)
	m.put(Vector3(18.0, 0.05, -30.0), 0.0)
	p.place(Vector3(18.0, 0.1, -36.0), 0.0)
	await secs(0.5)
	var q := PhysicsRayQueryParameters3D.create(p.global_position + Vector3.UP * 1.5, m.global_position + Vector3.UP * 0.3, 0xffffffff, [p.get_rid()])
	q.collide_with_areas = true
	var hit := p.get_world_3d().direct_space_state.intersect_ray(q)
	check("nothing on him to hit", hit.is_empty() or hit.collider != m)
	check("and nobody walks into him", m.collision_layer == 0)
	m.set_physics_process(true)
	check("Danny is there", is_instance_valid(man))
	# the door between the hall and the yard, the two of them towards each other
	var inside := low(4.0, 3.0)
	var outside := Vector3(24.7, 0.05, -9.0)
	p.place(outside, 0.0)
	m.put(inside, 0.0)
	m.come()
	man.global_position = outside + Vector3(0.4, 0, 0)
	Helper.me.stage = ""
	var worst := 0.0
	for i in 160:
		await secs(0.1)
		worst = maxf(worst, absf(m.global_position.y))
		if i % 16 == 0:
			print("     dog %s stuck %.1f, Danny %s, door %.2f" % [m.global_position.snapped(Vector3.ONE * 0.1), m.stuck, man.global_position.snapped(Vector3.ONE * 0.1), H.door if "door" in H else -1.0])
		if m.global_position.distance_to(p.global_position) < 2.6:
			break
	check("out past him: %.1f m from me, off the floor %.2f at most; Danny at %s" % [m.global_position.distance_to(p.global_position), worst, man.global_position.snapped(Vector3.ONE * 0.1)], m.global_position.distance_to(p.global_position) < 3.0 and worst < 0.6)


## Nothing hurts him: a car straight at him.
func _dog_miss() -> void:
	var m := await dog_with()
	m.put(Vector3(-10, 0.05, -36.0), 0.0)
	m.out = true
	var v: Vehicle = main.session.traffic.spawn("sedan", Transform3D(Basis(Vector3.UP, -PI * 0.5), Vector3(-34, 0.07, -36.0)), Color.GRAY)
	v.keep = true
	p.place(Vector3(-10, 0.1, -38.5), 0.0)
	var least := 99.0
	for i in 200:
		await get_tree().physics_frame
		v.linear_velocity = Vector3(14, v.linear_velocity.y, 0)
		var l := v.to_local(m.global_position)
		least = minf(least, maxf(absf(l.x) - v.d.half_width, absf(l.z) - v.d.length * 0.5))
	check("a car misses him by %.2f m" % least, least > 0.05)


func _dog_rides() -> void:
	var m := await dog_with()
	clear_road()
	for k: String in ["sedan", "pickup", "coupe", "tow"]:
		var v: Vehicle = main.session.traffic.tow if k == "tow" else main.session.traffic.spawn(k, Transform3D(Basis(Vector3.UP, -PI * 0.5), Vector3(-30, 0.07, City.CZ + 2.0)), Color.GRAY)
		if k == "tow":
			main.session.mission._move_car(v, Transform3D(Basis(Vector3.UP, -PI * 0.5), Vector3(-30, 0.1, City.CZ + 2.0)))
		v.locked = false
		v.keep = true
		m.put(v.global_position + Vector3(-3.0, 0, 3.6), 0.0)
		m.come()
		p.place(v.door_pos(-1.0), 0.0)
		p._enter(v)
		for i in 60:
			await secs(0.1)
			if m.car == v and m.hop.is_empty():
				break
		Input.action_press("gas")
		await secs(2.0)
		var l := v.to_local(m.global_position)
		check("%s: %s at %s, %.0f m/s" % [k, m.seat, l.snapped(Vector3.ONE * 0.01), v.speed], m.car == v and l.distance_to(m.get_meta("at")) < 0.12 and v.speed > 3.0 and m.seat == ("bed" if k == "pickup" else "front"))
		keys_up()
		Input.action_press("brake")
		while absf(v.speed) > 0.3:
			await get_tree().physics_frame
		keys_up()
		p._exit_car()
		await secs(1.2)
		check("out again: %.2f high, %.1f m off" % [m.global_position.y, m.global_position.distance_to(p.global_position)], m.car == null and absf(m.global_position.y) < 0.25 and m.global_position.distance_to(p.global_position) < 7.0)
		if k != "tow":
			main.session.traffic.remove(v)
	var b := bike_at("sport", p.global_position + Vector3(1.0, 0, 0), 0.0)
	p._enter(b)
	await secs(0.4)
	check("not on a motorcycle", not m.out and m.car == null)


func _dog_bites() -> void:
	var m := await dog_with()
	p.place(Vector3(20, 0.1, -14), 0.0)
	m.put(Vector3(21, 0.05, -12), 0.0)
	m.come()
	var n := somebody(Vector3(20, 0.1, -19), PI)
	n.hp = 60.0
	n.state = Npc.S.FIGHT
	n.keep = true
	var hp := 100.0
	for i in 50:
		await secs(0.1)
		p.hp = 100.0
		if m.mood == "bite":
			break
	check("takes him by the trousers", m.mood == "bite" and m.prey == n)
	var from := n.global_position
	p.place(n.global_position + Vector3(0, 0.0, 9.0), 0.0)
	await secs(1.5)
	p.hp = hp
	check("he gets %.1f m far in a second and a half" % n.global_position.distance_to(from), n.global_position.distance_to(from) < 1.9)
	n.go_limp(60.0)
	await secs(0.5)
	check("and lets go", m.mood == "idle")
	m.chase_cd = 0.0
	var o := somebody(Vector3(20, 0.1, -20), PI)
	o.mine = true
	o.state = Npc.S.FLEE
	o.timer = 60.0
	for i in 90:
		await secs(0.1)
		if m.mood == "bite":
			break
	var was := o.global_position
	await secs(2.0)
	check("whoever runs is stopped: %s, %.1f m in two seconds" % [m.mood, o.global_position.distance_to(was)], m.prey == o and o.global_position.distance_to(was) < 1.6)


func _dog_nose() -> void:
	var m := await dog_with()
	p.place(Vector3(-10, 0.1, -40), 0.0)
	m.put(Vector3(-9, 0.05, -40), 0.0)
	m.come()
	var n := somebody(Vector3(-12, 0.1, -40), 0.0)
	n.mine = true
	await secs(1.2)
	check("he has smelled somebody", m.nose.size() == 1)
	n.global_position = Vector3(-40, 0.1, -40)
	n.reset_physics_interpolation()
	await secs(0.3)
	check("and could find them: %s" % [m.trails().map(func(e: Dictionary) -> String: return e.name)], m.trails().size() == 1)
	m.find(m.trails()[0])
	for i in 200:
		await secs(0.1)
		var to := p.global_position.move_toward(Vector3(m.global_position.x, 0.1, m.global_position.z), 0.3 if m.global_position.distance_to(p.global_position) > 3.0 else 0.0)
		p.place(Vector3(to.x, 0.1, to.z), 0.0)
		if m.mood != "seek":
			break
	check("found, %.1f m from them" % m.global_position.distance_to(n.global_position), m.global_position.distance_to(n.global_position) < 3.5)
	m._settle("stand", 1.0)
	var bin: Node3D = null
	for d: Node3D in get_tree().get_nodes_in_group("dumpsters"):
		if bin == null or d.global_position.distance_to(p.global_position) < bin.global_position.distance_to(p.global_position):
			bin = d
	p.place(bin.global_position + bin.global_basis * Vector3(3.0, 0.1, 0), 0.0)
	m.put(bin.global_position + bin.global_basis * Vector3(3.5, 0.1, 1.0), 0.0)
	m.dig_cd = 0.0
	var cash := Save.cash
	for i in 120:
		await secs(0.1)
		if Save.cash > cash:
			break
	check("digs out $%d" % (Save.cash - cash), Save.cash > cash and Save.cash - cash <= 80)


func _dog_watch() -> void:
	var m := await dog_with()
	var g := await bundle(up(6.0, 19.0), "clerk")
	H.guests.put(g, 2)
	p.place(Vector3(20.0, 0.1, 6.0), 0.0)
	var words: Array = []
	Game.notice.connect(func(q: String) -> void: words.append(q))
	H.guests.patrol_cd = 9999.0
	Hideout.data().trouble = 0.60
	await secs(6.0)
	check("he hears it before the warning: %s" % [words], words.any(func(q: String) -> bool: return "yard door" in q) and not words.any(func(q: String) -> bool: return "They are watching" in q))
	Hideout.data().trouble = 0.95
	await secs(1.2)
	check("and right before they come", words.any(func(q: String) -> bool: return "nearly here" in q))
	Hideout.data().trouble = 0.1
	m.put(Vector3(24.7, 0.05, -8.0), 0.0)
	m.seen.clear()
	var t := somebody(Vector3(20.0, 0.1, -20.0), 0.0)
	t.role = "thug"
	await secs(1.2)
	check("barks at whoever comes into the yard", m.seen.has(t.get_instance_id()))
	var s := somebody(m.global_position + Vector3(2, 0, 0), 0.0)
	s.go_limp(60.0)
	await secs(0.3)
	var was := s.out_for
	m.bark(2)
	await secs(1.0)
	check("which wakes people: %.0f to %.0f" % [was, s.out_for], s.out_for < was - 8.0)
	# the chair upstairs
	m.put(Vector3(20, 0.03, 8.0), 0.0)
	m._settle("lie", 9.0)
	var f: Dictionary = Hideout.guest_in(2)
	var c := CrimeShakedown.new()
	c.g = {"nerve": 0.6, "trust": 0.2}
	c.pressure = 0.1
	Mutt.growl_at(c)
	check("growls at the chair: pressure %.2f, '%s'" % [c.pressure, c.next_line], c.pressure > 0.2 and m.mood == "growl" and m.global_position.y > 4.0 and not f.is_empty())
	c.g.nerve = 0.2
	c.pressure = 0.1
	c.trust = 0.2
	m.mood = "idle"
	Mutt.growl_at(c)
	check("some are too scared to talk: trust %.2f" % c.trust, c.trust < 0.15 and c.pressure < 0.15)
	c.over = true
	await secs(0.2)
	c.free()


func _dog_danny() -> void:
	var m := await dog_with({"since": 0, "naps": -9}, {"night_no": 7})
	var lines := 0
	for q: String in Mutt.DANNY:
		lines += Mutt.DANNY[q].size()
	check("Danny has %d things to say about it" % lines, lines >= 21)
	p.place(Vector3(20.0, 0.1, 10.0), 0.0)
	H.sleep()
	Game.set_mode(Game.Mode.PLAY)
	await secs(4.0)
	check("asleep, the two of them: %s, %s" % [m.mood, Helper.me.stage], m.mood == "nap" and Helper.me.stage == "nap" and m.global_position.distance_to(Helper.me.man.global_position) < 1.2)
	await snap("dog_nap")
	p.place(Helper.me.man.global_position + Vector3(-1.4, 0, 1.4), 0.0)
	await secs(0.6)
	check("and up again, saying nothing happened", m.mood == "idle" and Helper.me.stage == "" and Helper.me.man.human.position.length() < 0.05)
	check("on the board: '%s'" % Mutt.line(), Mutt.line().begins_with("Clutch: "))
	Mutt.data().cared = 1
	m.come()
	check("forgotten for a week, he sulks", Mutt.sulks() and not m.out)
	m.pet()
	check("and forgives it", not Mutt.sulks())


## Pictures of the dog, one pose after the other. --set=0|1
func h_dog_look() -> void:
	var m := await dog_with()
	m.set_physics_process(false)
	m.furnish()
	m.visible = true
	var set_ := int(Settings.user_args.get("set", "0"))
	var at := Vector3(20.0, 0.03, 6.0) if set_ == 0 else Vector3(16.6, 0.02, -9.0)
	p.place(at + Vector3(0, 0.05, 3.0), 0.0)
	var c := Camera3D.new()
	main.session.add_child(c)
	c.fov = 30.0
	c.top_level = true
	c.make_current()
	main.set_process(false)
	m.put(at, 0.0)
	m.body.wet = 0.2 if set_ == 0 else 0.9
	for i in 2:
		(DogBody.shared[i] as ShaderMaterial).set_shader_parameter("wet", m.body.wet)
	var l: ShaderMaterial = DogBody.shared[0].next_pass
	while l:
		l.set_shader_parameter("wet", m.body.wet)
		l = l.next_pass
	for q: Array in ([["sit", "", 0.0], ["lie", "yawn", 0.0], ["back", "", 0.0], ["stand", "bark", 0.0]] if set_ == 0 else [["stand", "", 0.0], ["stand", "", 2.4], ["stand", "", 7.0], ["sit", "scratch", 0.0]]):
		m.body.pose = q[0]
		m.body.speed = q[2]
		await secs(1.2)
		if q[1] != "":
			m.body.do(q[1], 1.6 if q[1] != "bark" else 0.36)
			await secs(0.75 if q[1] != "bark" else 0.09)
		c.global_position = at + Vector3(-1.35, 0.72, -1.55)
		c.look_at(at + Vector3(0, 0.34, 0.0))
		c.make_current()
		await get_tree().process_frame
		await snap("%s%d_%s%s%d" % ["dog", set_, q[0], q[1], q[2]])
	m.body.pose = "sit"
	m.body.speed = 0.0
	await secs(1.0)
	c.global_position = m.body.point("head") + Vector3(-0.35, 0.06, -0.62)
	c.look_at(m.body.point("head") + Vector3(0, 0.0, -0.05))
	await get_tree().process_frame
	await snap("dog%d_face" % set_)
	if set_ == 0: # where something for him could stand
		var shape := BoxShape3D.new()
		shape.size = Vector3(1.1, 0.5, 0.9)
		var free := []
		for r: Array in [[Rect2(8, -3.4, 24, 6), 0.03], [Rect2(8, -12, 20, 7), 0.02]]:
			var b: Rect2 = r[0]
			for x in int(b.size.x / 0.8):
				for z in int(b.size.y / 0.8):
					var o := PhysicsShapeQueryParameters3D.new()
					o.shape = shape
					o.collision_mask = 1 | 2
					o.transform.origin = Vector3(b.position.x + x * 0.8, 0.4, b.position.y + z * 0.8)
					if p.get_world_3d().direct_space_state.intersect_shape(o, 1).is_empty():
						free.append("%.1f,%.1f" % [o.transform.origin.x, o.transform.origin.z])
		print("  .    free ", free)


# ---------------------------------------------------------------- the subway

func h_subway() -> void:
	Save.fetch()
	await _free_roam()
	await call("_under_" + str(Settings.user_args.get("part", "scan")))


## Where a stair or a grate has room: nothing solid stands there, and it is on a pavement.
func _under_scan() -> void:
	var space := p.get_world_3d().direct_space_state
	for q: Array in [["A", 385.0, 520.0], ["B", 620.0, 760.0], ["Docks", 930.0, 1090.0], ["West", 1300.0, 1440.0]]:
		var good := []
		var s: float = q[1]
		var at_cell := Vector2i(999, 999)
		while s < float(q[2]):
			var c := Under.at(s) * Vector3(-21.4, 0, 8.05)
			if City.cell_of(c) != at_cell:
				at_cell = City.cell_of(c)
				p.place(c + Vector3(0, 0.3, 0), 0.0)
				main.session.city.here = Vector2i(9999, 9999)
				main.session.city.stream(c)
				await secs(0.3)
			var box := BoxShape3D.new()
			box.size = Vector3(8.4, 2.6, 2.6)
			var par := PhysicsShapeQueryParameters3D.new()
			par.shape = box
			par.transform = Transform3D(Under.at(s).basis, c + Under.at(s).basis.x * -0.6 + Vector3.UP * 1.6)
			par.collision_mask = 1
			var o := c - City.cell_pos(City.cell_of(c))
			var corner := maxf(absf(o.x) - 60.0, 0.0) if absf(o.z) > 30.0 else 0.0
			if space.intersect_shape(par, 4).is_empty() and (absf(o.x) < 48.0 or absf(o.z) < 25.0) and corner == 0.0:
				good.append(roundi(s * 10.0) / 10.0)
			s += 0.5
		print("     %s: %s" % [q[0], good])
	for q: Array in [["yard", 146.0, 156.5, true], ["east", 545.0, 652.0, false], ["west", 1428.0, 1500.0, false]]:
		var good := []
		var s: float = q[1]
		while s < float(q[2]):
			for z: float in ([-13.6, -14.2, -14.9] if q[3] else [-8.7, -8.3]):
				for x: float in ([1.5, 2.9, 4.0] if q[3] else [0.0]):
					var c := Under.at(s) * Vector3(x, 0, z)
					if p.global_position.distance_to(c) > 40.0:
						p.place(c + Vector3(0, 0.3, 0), 0.0)
						main.session.city.stream(c)
						await secs(0.3)
					var box := BoxShape3D.new()
					box.size = Vector3(1.9, 2.2, 1.9)
					var par := PhysicsShapeQueryParameters3D.new()
					par.shape = box
					par.transform = Transform3D(Under.at(s).basis, c + Vector3.UP * 1.4)
					par.collision_mask = 1
					par.exclude = [p.get_rid()]
					if space.intersect_shape(par, 4).is_empty():
						good.append([s, x, z])
			s += 1.0
		print("     %s: %s" % [q[0], good])
	check("scanned", true)


## On foot along a line of places in a station. False at the first one that cannot be reached.
func sub_walk(no: int, list: Array, limit := 14.0, sprint := false) -> bool:
	for q: Vector3 in list:
		var at := Under.spot(no, q)
		if not await walk_to(at, limit, 1.0 if sprint else 0.45, sprint):
			var l := Under.at(Under.STATIONS[no].s).affine_inverse() * p.global_position
			print("     stuck at %s on the way to %s" % [l.snapped(Vector3.ONE * 0.01), q])
			return false
	return true


func sub_l(no: int) -> Vector3:
	return (Under.at(Under.STATIONS[no].s).affine_inverse() * p.global_position).snapped(Vector3.ONE * 0.01)


func sub_at(no: int, l: Vector3) -> void:
	p.place(Under.spot(no, l), 0.0)
	await secs(0.4)
	await until(func() -> bool: return Under.me.jobs.is_empty(), 8.0)
	await secs(0.3)


const TO_FARE := [Vector3(-24.6, 0, 8.05), Vector3(-15.2, 0, 8.05), Vector3(-8.3, 0, 8.3)]
const TO_PLATFORM := [Vector3(-2.2, 0, 8.3), Vector3(-1.6, 0, 6.0), Vector3(-1.4, 0, 4.3), Vector3(7.8, 0, 4.3)]

## In at the top, through the fare line, down to the platform and all the way back up, at one station. --no=
func _under_walk() -> void:
	calm(900.0)
	var no := int(Settings.user_args.get("no", "0"))
	Under.own().tokens = 1
	p.place(Under.spot(no, Vector3(-26.0, 0.3, 8.05)), 0.0)
	main.session.city.stream(p.global_position)
	await secs(0.5)
	var up := p.global_position.y
	check("the pavement at the stairs is where it was: %.2f" % up, absf(up - 0.15) < 0.04)
	await until(func() -> bool: return Under.me.roots.has(no) and Under.me.jobs.is_empty(), 10.0)
	check("station is up, %d jobs left" % Under.me.jobs.size(), Under.me.jobs.is_empty())
	var way_down := await sub_walk(no, TO_FARE)
	check("down the stairs to the turnstiles %s" % sub_l(no), way_down)
	check("in the hall at %.2f" % p.global_position.y, absf(p.global_position.y + 5.0) < 0.08)
	print("     prompt '%s'" % p.prompt)
	check("a token goes in", p.prompt.begins_with("Put a token in"))
	await tap("interact")
	await secs(0.2)
	check("and is gone", int(Under.own().tokens) == 0)
	check("through and down to the platform", await sub_walk(no, TO_PLATFORM))
	check("on the platform at %.2f, city at rest %s" % [p.global_position.y, Under.rests()], absf(p.global_position.y + 9.25) < 0.08 and Under.rests() and not main.session.city.visible)
	check("up again", await sub_walk(no, [Vector3(-1.0, 0, 4.3), Vector3(-3.6, 0, 8.3), Vector3(-8.9, 0, 8.3), Vector3(-15.2, 0, 8.05), Vector3(-24.6, 0, 8.05)]))
	check("in the street at %.2f, city awake %s" % [p.global_position.y, main.session.city.visible], absf(p.global_position.y - 0.15) < 0.06 and main.session.city.visible)
	var some: int = main.session.crowd.npcs.filter(func(n: Variant) -> bool: return is_instance_valid(n) and n.global_position.y > -1.0).size()
	check("people in the street: %d" % some, some > 4)


## The map of the subway: it opens below the street and not above it, says where one is, and V shows the city. --part=map
func _under_map() -> void:
	calm(900.0)
	var map: CityMap = main.map
	p.place(Under.spot(0, Vector3(-26.0, 0.3, 8.05)), 0.0)
	main.session.city.stream(p.global_position)
	await secs(1.0)
	map.open()
	await get_tree().process_frame
	check("in the street it is the city", map.visible and not map.line.visible and map.pins.visible)
	map._input(_key_v())
	check("and V does nothing", not map.line.visible)
	map.close()
	Under.own().ladders = [0, 1, 2]
	map.line.set_anchors_preset(Control.PRESET_TOP_LEFT)
	map.line.size = Vector2(1920, 1080)
	for no in [0, 2, 3, 5]:
		if no == 3:
			Hideout.data().own = true
			Save.cash = 20000
			Hideout.me._improve("tunnel")
			await secs(0.5)
			check("with the tunnel", Tunnel.built())
		await sub_at(no, Vector3(6.6, UnderBuild.P + 0.1, 4.0))
		await secs(1.0)
		main.session.mission.waypoint = Vector3(-190, 1.6, 300) if no == 2 else Vector3.INF
		map.open()
		await get_tree().process_frame
		var w := LineMap.words(p.where())
		check("station %d: %s" % [no, w], map.line.visible and not map.pins.visible and not map.side.visible and w[0] == "You're at %s" % LineMap.called(no))
		var on := map.line.put(p.where()).distance_to(map.line.put(Under.at(Under.STATIONS[no].s).origin))
		check("the arrow is by the station: %.0f px" % on, on < 45.0)
		await get_tree().process_frame
		_line_words(map.line)
		await snap("station%d" % no)
		map._input(_key_v())
		await get_tree().process_frame
		await get_tree().process_frame
		check("V: the city", not map.line.visible and map.pins.visible and "V: subway map" in map.hint.text)
		map._input(_key_v())
		check("V: the subway", map.line.visible)
		map.close()
		await secs(0.3)
	check("the marker in the west: Columbia Av", LineMap.nearest(Vector3(-190, 0, 300)) == 4)
	p.place(Under.at(590.0) * Vector3(0, UnderBuild.B + 0.2, 0), 0.0)
	await secs(1.0)
	map.open()
	await get_tree().process_frame
	var w := LineMap.words(p.where())
	check("in the tunnel: %s" % [w], map.line.visible and w[0] == "You're in the tunnel" and "River Road" in w[1] and "Orchard Av" in w[1])
	await get_tree().process_frame
	_line_words(map.line)
	await snap("tunnel")
	map.close()
	await secs(0.3)
	check("and the game goes on", Game.mode == Game.Mode.PLAY)


## Nothing on the sheet covers anything else or runs off it.
func _line_words(l: LineMap) -> void:
	var bad := []
	var room := Rect2(20, LineMap.TOP, l.size.x - 40.0, l.size.y - LineMap.TOP - LineMap.LOW)
	for i in l.said.size():
		if not room.encloses(l.said[i][0]):
			bad.append("off the sheet: %s %s" % [l.said[i][1], l.said[i][0]])
		for j in i:
			if (l.said[i][0] as Rect2).intersects(l.said[j][0]):
				bad.append("%s over %s" % [l.said[i][1], l.said[j][1]])
		for q: Dictionary in Under.stops:
			if (l.said[i][0] as Rect2).grow(23.0).has_point(l.put(Under.at(q.s).origin)):
				bad.append("a station covers %s" % l.said[i][1])
		for q in l.ring:
			if (l.said[i][0] as Rect2).grow(6.0).has_point(q):
				bad.append("the line runs through %s" % l.said[i][1])
				break
	check("%d words on a sheet of %s, all to be read: %s" % [l.said.size(), l.size, bad], l.said.size() > 10 and bad.is_empty())
	print("DUMP ", JSON.stringify({"size": [l.size.x, l.size.y], "ring": Array(l.ring).map(func(q: Vector2) -> Array: return [q.x, q.y]), "words": l.said.map(func(w: Array) -> Array: return [w[0].position.x, w[0].position.y, w[1], w[2], "#" + (w[3] as Color).to_html(false)])}))


func _key_v() -> InputEventKey:
	var e := InputEventKey.new()
	e.keycode = KEY_V
	e.pressed = true
	return e


## A ride from one station to the next, and what the timetable says about it. --no=
func _under_ride() -> void:
	calm(900.0)
	var u := Under.me
	var no := int(Settings.user_args.get("no", "0"))
	var i := 0
	while Under.stops[i].no != no:
		i += 1
	await sub_at(no, Vector3(6.6, UnderBuild.P + 0.1, 4.0))
	print("     round %.0f s, next in %.0f s" % [Under.round_time(), Under.wait_at(i)])
	Under.clock += maxf(0.0, Under.wait_at(i) - 6.0)
	var said := Under.wait_at(i)
	var t0 := 0.0
	var tr: Train
	while tr == null and t0 < 20.0:
		await secs(0.1)
		t0 += 0.1
		for q in u.trains:
			if q.live and q.stop == i and q.open > 0.98:
				tr = q
	check("it comes when it should: said %.1f, came %.1f" % [said, t0], tr != null and absf(t0 - said) < 3.0)
	if tr == null:
		return
	var door := Vector3(UnderBuild.PITCH * 0.5, 0, 0)
	check("into the train", await sub_walk(no, [door + Vector3(0, 0, 2.6), door + Vector3(0, 0, 0.0)], 8.0))
	check("aboard, car %d, feet %.2f" % [tr.holds(p.global_position), p.global_position.y], tr.holds(p.global_position) >= 0 and absf(p.global_position.y + 9.23) < 0.06)
	print("     riders %d, waiting %d" % [u.life.all.filter(func(e: Dictionary) -> bool: return e.train == tr).size(), u.life._here(no, ["wait"]).size()])
	await until(func() -> bool: return tr.stop < 0, 20.0)
	check("doors shut: %.2f" % tr.open, tr.open < 0.05)
	var car := tr.cars[tr.holds(p.global_position)]
	var was := car.global_transform.affine_inverse() * p.global_position
	var worst := 0.0
	var fastest := 0.0
	while tr.stop < 0 and t0 < 200.0:
		await secs(0.1)
		t0 += 0.1
		worst = maxf(worst, (car.global_transform.affine_inverse() * p.global_position).distance_to(was))
		fastest = maxf(fastest, tr.speed)
	check("the floor carries: off by %.2f m, at up to %.1f m/s" % [worst, fastest], worst < 0.15 and fastest > 13.0)
	var to: int = Under.stops[tr.stop].no
	check("next stop %s" % Under.STATIONS[to].name, to != no)
	# from car to car while it stands
	var k := tr.holds(p.global_position)
	var from := car.global_transform
	check("to the next car", await walk_to(from * Vector3(-10.0, 0, 0), 8.0, 0.5) and tr.holds(p.global_position) == k + 1)
	await until(func() -> bool: return tr.open > 0.9, 8.0)
	var c := tr.cars[tr.holds(p.global_position)].global_transform
	check("out onto the platform", await walk_to(c * Vector3(5.2, 0, 0), 6.0, 0.4) and await walk_to(c * Vector3(5.2, 0, 3.0), 6.0, 0.4))
	check("standing at %.2f in %s" % [p.global_position.y, Under.STATIONS[Under.station_of(p.global_position)].name], absf(p.global_position.y + 9.25) < 0.06 and Under.station_of(p.global_position) == to)
	await until(func() -> bool: return u.jobs.is_empty(), 6.0)
	var l := sub_l(to)
	var way := [Vector3(l.x, 0, 2.1)] if l.x > 9.0 or l.x < 7.5 else []
	check("and up the stairs", await sub_walk(to, way + [Vector3(8.2, 0, 2.1), Vector3(8.2, 0, 4.3), Vector3(-1.0, 0, 4.3), Vector3(-3.6, 0, 8.3), Vector3(-8.9, 0, 8.3), Vector3(-15.2, 0, 8.05), Vector3(-24.6, 0, 8.05)], 30.0))
	check("in the street at %.2f" % p.global_position.y, absf(p.global_position.y - 0.15) < 0.06)


## Over the turnstile, three times: the third is one too many. And with a uniform, a body and the gate.
func _under_jump() -> void:
	calm(900.0)
	Under.own().tokens = 0
	Under.own().jumps = 0
	await sub_at(0, Vector3(-9.4, UnderBuild.H + 0.1, 8.3))
	for i in 3:
		p.place(Under.spot(0, Vector3(-8.2, UnderBuild.H + 0.05, 9.2)), 0.0)
		await secs(1.7)
		check("prompt '%s'" % p.prompt, p.prompt == "Climb over the turnstile")
		await tap("interact" if i != 1 else "handbrake")
		await secs(2.4)
		check("over it: %s, jumps %d, wanted %d" % [sub_l(0), Under.own().jumps, Game.wanted], sub_l(0).x > -6.4 and absf(p.global_position.y + 5.0) < 0.1 and int(Under.own().jumps) == i + 1 and Game.wanted == (1 if i == 2 else 0))
	Game.set_wanted(0)
	await secs(0.5)
	var n: Npc = await bundle(p.global_position + Vector3(0.8, 0, 0))
	n.go_limp(200.0)
	await secs(1.0)
	p.haul.pick(n)
	await secs(1.6)
	p.place(Under.spot(0, Vector3(-8.2, UnderBuild.H + 0.05, 9.2)), 0.0)
	await secs(1.7)
	check("with a body: '%s'" % p.prompt, p.haul.who == n and p.prompt.begins_with("Not with somebody"))
	await walk_to(Under.spot(0, Vector3(-8.4, 0, UnderBuild.SIDE)), 5.0, 0.3)
	face(Under.spot(0, Vector3(0, 0, UnderBuild.SIDE)))
	await secs(0.2)
	check("the gate: '%s'" % p.prompt, p.prompt == "Push the service gate open")
	await tap("interact")
	await secs(0.4)
	check("through it with them, and down", await sub_walk(0, [Vector3(-5.0, 0, UnderBuild.SIDE), Vector3(-1.6, 0, 6.0), Vector3(-1.4, 0, 4.3), Vector3(7.8, 0, 4.3)]) and p.haul.who == n and absf(p.global_position.y + 9.25) < 0.08)
	Under.own().tokens = 3
	Save.keep()
	Save.fetch()
	check("three tokens are still there after closing the game: %d" % Under.own().tokens, int(Under.own().tokens) == 3)


## A ladder up and down, with how it looks to the city. --no=
func _under_ladder() -> void:
	calm(900.0)
	var g: Dictionary = Under.me.grates[int(Settings.user_args.get("no", "0"))]
	p.place(g.top + Vector3(0, 0.1, 0), 0.0)
	main.session.city.stream(p.global_position)
	await secs(0.8)
	check("on the grate at %.2f, prompt '%s'" % [p.global_position.y, p.prompt], p.prompt == "Climb down into the tunnel" and absf(p.global_position.y - g.top.y) < 0.12)
	await tap("interact")
	await secs(6.6)
	check("at the foot: %.2f, city %s" % [p.global_position.y, main.session.city.visible], absf(p.global_position.y - UnderBuild.B) < 0.08 and not main.session.city.visible)
	var t := Under.at(g.s)
	var w: Dictionary = g.way
	check("into the tunnel", await walk_to(t * Vector3(0, 0, UnderBuild.OUT - float(w.deep) - 1.0), 8.0, 0.4) and await walk_to(t * Vector3(0, 0, 2.6), 14.0, 0.5))
	check("beside the track: %s" % Under.find(p.global_position).snapped(Vector2.ONE * 0.1), Under.find(p.global_position).y > 1.6 and absf(p.global_position.y - UnderBuild.B) < 0.05)
	check("and back", await walk_to(t * Vector3(0, 0, UnderBuild.OUT - float(w.deep) - 1.0), 14.0, 0.4) and await walk_to(g.foot, 8.0, 0.5))
	await secs(0.2)
	check("prompt '%s'" % p.prompt, p.prompt.begins_with("Climb up to"))
	await tap("interact")
	await secs(7.2)
	check("in the street at %.2f, city %s, on the ground %s" % [p.global_position.y, main.session.city.visible, p.grounded], absf(p.global_position.y - g.top.y) < 0.1 and main.session.city.visible)
	var room := await walk_to(p.global_position + p.forward() * 2.0, 4.0, 0.5)
	check("room to walk away", room)


## The whole loop on foot inside the tunnel, at a run: nothing in the way and nothing to fall through. --from= --to= along the line.
func _under_loop() -> void:
	calm(900.0)
	var a := float(Settings.user_args.get("from", "250"))
	var b := float(Settings.user_args.get("to", "430"))
	Under.clock = 0.0
	for t in Under.me.trains:
		t.late = 0.0
	p.place(Under.at(a) * Vector3(0, UnderBuild.B + 0.1, 2.6), 0.0)
	await secs(2.0)
	var s := a
	var low := 1e9
	var high := -1e9
	var worst := 0.0
	var t0 := 0.0
	Input.action_press("fwd")
	while s < b and t0 < 75.0:
		var in_station := range(Under.STATIONS.size()).any(func(i: int) -> bool: return absf(Under.along(s, Under.STATIONS[i].s)) < 47.0)
		var z := 1.0 if in_station else 2.6
		face(Under.at(s + 3.0) * Vector3(0, UnderBuild.B, z))
		await secs(0.1)
		t0 += 0.1
		p.stamina = 1.0
		p.hp = 100.0
		if t0 > 0.5:
			Input.action_press("sprint")
		s = Under.find(p.global_position).x
		low = minf(low, p.global_position.y)
		high = maxf(high, p.global_position.y)
		worst = maxf(worst, absf(Under.find(p.global_position).y - z))
	keys_up()
	check("from %d to %d in %.0f s, height %.2f to %.2f, off the line by %.2f" % [a, s, t0, low, high, worst], s >= b and low > -10.5 and high < -10.3)


## On the rails in front of a train: it brakes and sounds its horn. And too close for that: sore, and still alive.
func _under_track() -> void:
	calm(900.0)
	var u := Under.me
	for e in u.pieces:
		if absf(Under.along(e.s, 380.0)) < 45.0 and e.node == null:
			u._piece(e)
	p.place(Under.at(380.0) * Vector3(0, UnderBuild.B + 0.1, 0.0), 0.0)
	await secs(2.0)
	await until(func() -> bool: return u.jobs.is_empty(), 6.0)
	await until(func() -> bool: return u.trains.all(func(q: Train) -> bool: return not q.cars.is_empty()), 12.0)
	var t: Train = null
	for i in 2700: # until one is on its way here
		Under.clock += 0.1
		for q in u.trains:
			q.at_time(Under.clock)
			var gap := Under.along(380.0, q.s)
			if gap > 105.0 and gap < 112.0 and q.speed > 10.0:
				t = q
		if t:
			break
	check("a train is coming", t != null)
	print("     s %.0f clock %.1f me %s where %s" % [t.s, Under.clock, Under.find(p.global_position), u.where])
	var hp := p.hp
	var near := 1e9
	for i in 160:
		await secs(0.1)
		near = minf(near, Under.along(Under.find(p.global_position).x, t.s + Train.LONG * 0.5))
		if i % 20 == 0:
			print("     s %.0f v %.1f rate %.2f late %.1f live %s on %s" % [t.s, t.speed, t.rate, t.late, t.live, Under.on_track(p.global_position)])
	check("it stops for them: %.1f m away, rate %.2f, %.1f s late, health %.0f" % [near, t.rate, t.late, p.hp], near > 0.8 and t.speed < 0.3 and p.hp >= hp)
	await walk_to(Under.at(Under.find(p.global_position).x) * Vector3(0, 0, 2.7), 4.0, 0.3)
	await secs(9.0)
	check("and goes on once the way is clear: %.1f m/s" % t.speed, t.speed > 2.0)
	# stepping out right in front of it
	await until(func() -> bool: return t.speed > 7.5, 12.0)
	if t.speed < 7.0: # it has its next stop ahead: from there on, then
		await until(func() -> bool: return t.speed > 7.5, 50.0)
	print("     then s %.0f v %.1f rate %.2f late %.1f held by %s at %s" % [t.s, t.speed, t.rate, t.late, t.held_by, Under.find(t.held_by.global_position) if t.held_by else "-"])
	var q := Under.find(t.cars[0].global_position).x
	p.place(Under.at(q + 13.5) * Vector3(0, UnderBuild.B + 0.05, 0.0), 0.0)
	p.hp = 100.0
	for e in u.life.all:
		if is_instance_valid(e.n) and Under.on_track(e.n.global_position):
			print("     on the rails: %s at %s, path %s, train %s, state %d, scare %.1f, in %s" % [e.role, Under.at(476.0).affine_inverse() * e.n.global_position, e.path.map(func(v: Vector3) -> Vector3: return Under.at(476.0).affine_inverse() * v), e.train, e.n.state, e.scare, e.get("in")])
	for n: Variant in main.session.crowd.npcs:
		if is_instance_valid(n) and Under.on_track(n.global_position):
			print("     npc on the rails %s role %s state %d led %s keep %s" % [n, n.role, n.state, n.led, n.keep])
	for i in 12:
		await secs(0.25)
		print("     then s %.1f v %.1f rate %.2f nose %s me %s y %.2f hp %.0f mode %d" % [t.s, t.speed, t.rate, Under.find(t.cars[0].global_position), Under.find(p.global_position), p.global_position.y, p.hp, Game.mode])
	print("     s %.0f v %.1f, rate %.2f, me %s %s" % [t.s, t.speed, t.rate, Under.find(p.global_position), p.global_position.y])
	check("too late to stop: %.0f health, %s from the rails, alive %s" % [p.hp, snappedf(Under.find(p.global_position).y, 0.1), p.state == Player.State.FOOT], p.hp < 99.0 and p.hp > 5.0 and p.state == Player.State.FOOT and p.global_position.y < -9.0 and p.global_position.y > -10.5)
	# a niche
	var c: Dictionary = u.pieces.filter(func(e: Dictionary) -> bool: return e.way.is_empty() and not e.bend and e.node != null)[0]
	p.place(Under.at(c.s) * Vector3(0, UnderBuild.B + 0.05, -1.9), 0.0)
	await secs(0.3)
	check("a niche to stand in", await walk_to(Under.at(c.s) * Vector3(0, 0, -2.65), 4.0, 0.25))


## Down the stairs with the police behind, over the turnstile, and away on a train. --way=train|wait|ladder|on
func _under_chase() -> void:
	calm(900.0)
	var u := Under.me
	var way := str(Settings.user_args.get("way", "train"))
	Under.own().tokens = 1
	p.place(Under.spot(0, Vector3(-26.5, 0.3, 8.05)), 0.0)
	await secs(0.6)
	await until(func() -> bool: return u.roots.has(0) and u.jobs.is_empty(), 10.0)
	Game.set_wanted(2)
	Game.spotted = true
	Under.clock += Under.wait_at(0) - (50.0 if way != "wait" else -40.0)
	await sub_walk(0, TO_FARE.slice(0, 2), 14.0, true)
	await sub_walk(0, TO_FARE.slice(2), 14.0)
	await tap("interact")
	await secs(0.2)
	await sub_walk(0, TO_PLATFORM, 14.0)
	print("     clock %.0f due %.0f" % [Under.clock, Under.wait_at(0)])
	check("wanted %d down here, seen %s" % [Game.wanted, main.session.police.sees_player], Game.wanted == 2)
	if way == "ladder":
		p.global_position = Under.spot(0, Vector3(-36.0, UnderBuild.P + 0.05, 5.4))
		await secs(0.2)
		check("off the end of the platform", await sub_walk(0, [Vector3(-39.5, 0, 5.4), Vector3(-41.0, 0, 2.7), Vector3(-47.0, 0, 2.7)], 12.0, true))
		var g: Dictionary = u.grates[0]
		var t := Under.at(g.s)
		check("to the ladder", await walk_to(t * Vector3(0, 0, 0), 9.0, 0.6, true) and await walk_to(t * Vector3(0, 0, -11.0), 9.0, 0.5, true) and await walk_to(g.foot, 8.0, 0.5))
		await secs(0.2)
		await tap("interact")
		await secs(7.0)
		check("out by the yard at %s, wanted %d" % [p.global_position.snapped(Vector3.ONE), Game.wanted], absf(p.global_position.y) < 0.3)
		await until(func() -> bool: return Game.wanted == 0, 25.0)
		check("and nobody was waiting there: wanted %d, seen %s" % [Game.wanted, main.session.police.sees_player], not main.session.police.sees_player)
		return
	await sub_walk(0, [Vector3(8.2, 0, 2.1), Vector3(24.0, 0, 2.1)], 8.0)
	await until(func() -> bool: return not u.law.after.is_empty(), 12.0)
	print("     clock %.0f due %.0f" % [Under.clock, Under.wait_at(0)])
	check("%d come down the stairs" % u.law.after.size(), u.law.after.size() == 2)
	if way == "wait":
		p.place(Under.spot(0, Vector3(33.0, UnderBuild.P + 0.05, 5.9)), 0.0)
		var close := 1e9
		for i in 200:
			await secs(0.1)
			for n in u.law.after:
				close = minf(close, n.dist_to_player())
			p.arrest = minf(p.arrest, 0.5)
		check("they find them: %.1f m, seen %s, states %s" % [close, main.session.police.sees_player, u.law.after.map(func(n: Npc) -> int: return n.state)], close < 3.0)
		for n in u.law.after:
			check("and stand on the floor: %.2f" % n.global_position.y, absf(n.global_position.y + 9.25) < 0.3)
		return
	var tr: Train = null
	var t0 := 0.0
	while tr == null and t0 < 45.0:
		await secs(0.1)
		t0 += 0.1
		p.arrest = 0.0
		if way != "wait":
			for n in u.law.after:
				n.stun = 1.0
		if int(t0 * 10.0 + 0.5) % 50 == 1:
			print("     %.0f s: at %s hp %.0f mode %d trains %s" % [t0, sub_l(0), p.hp, Game.mode, u.trains.map(func(q: Train) -> Array: return [int(q.s), q.stop, snappedf(q.open, 0.1), q.live])])
		for q in u.trains:
			if q.live and q.stop == 0 and q.open > 0.98:
				tr = q
	check("train after %.0f s" % t0, tr != null)
	if tr == null:
		for q in u.trains:
			print("     train %d: s %.0f stop %d into %.1f rate %.2f late %.1f live %s held %s" % [q.no, q.s, q.stop, q.into, q.rate, q.late, q.live, q.held_by])
		print("     clock %.0f, due %.0f" % [Under.clock, Under.wait_at(0)])
	if tr == null:
		return
	var c := tr.cars[0].global_transform
	await walk_to(c * Vector3(0, 0, 2.5), 6.0, 0.4, true)
	await walk_to(c * Vector3(0, 0, 0), 4.0, 0.4)
	check("aboard", tr.holds(p.global_position) >= 0)
	if way == "on":
		var n: Npc = u.law.after[0]
		n.global_position = c * Vector3(-3.0, 0.02, 0.0)
	else:
		for n in u.law.after: # too slow
			n.global_position = Under.spot(0, Vector3(8.0, UnderBuild.P, 4.0))
			n.stun = 14.0
	await until(func() -> bool: return tr.stop < 0 and tr.speed > 5.0, 20.0)
	await secs(0.5)
	check("wanted %d" % Game.wanted, Game.wanted == (2 if way == "on" else 0))


## The yellow car. --way=pin|bags|leave
func _under_money() -> void:
	calm(900.0)
	var u := Under.me
	var way := str(Settings.user_args.get("way", "pin"))
	Under.own().rest = 0.0
	Save.earn(-Save.cash)
	p.place(Under.spot(0, Vector3(-11.9, UnderBuild.H + 0.1, 12.4)), 0.0)
	await secs(1.0)
	print("     notice: '%s'" % p.prompt)
	await until(func() -> bool: return u.jobs.is_empty() and u.trains.any(func(q: Train) -> bool: return q.money and not q.cars.is_empty()), 12.0)
	var tr: Train = null
	for q in u.trains:
		if q.money:
			tr = q
	check("a yellow car is on one of them", tr != null)
	if tr == null:
		return
	p.place(Under.spot(0, Vector3(9.0, UnderBuild.P + 0.1, 2.2)), 0.0)
	Under.clock += tr.due(0, Under.clock) - 3.0
	await until(func() -> bool: return tr.live and tr.stop == 0 and tr.open > 0.98, 12.0)
	p.place(tr.cars[2].global_transform * Vector3(-7.0, 0.05, 0.0), 0.0)
	await until(func() -> bool: return tr.stop < 0, 20.0)
	await secs(4.0)
	check("at the yellow door: '%s'" % p.prompt, p.prompt.begins_with("Kick the door"))
	await tap("shove")
	await secs(0.4)
	var c := main.session.mission.crimes.active as CrimeMoney
	check("it begins, %d guards, door open" % (c.guards.size() if c else -1), c != null and c.guards.size() == 2 and tr.hatched)
	if c == null:
		return
	if way == "leave":
		p.place(tr.cars[0].global_transform * Vector3(0, 0.05, 0.0), 0.0)
		await until(func() -> bool: return tr.stop >= 0 and tr.open > 0.9, 40.0)
		p.place(tr.cars[0].global_transform * Vector3(0, 0.05, 3.2), 0.0)
		await until(func() -> bool: return main.session.mission.crimes.active == null, 40.0)
		check("left alone, it is over, and rests: %.0f" % Under.own().rest, main.session.mission.crimes.active == null and float(Under.own().rest) > 1700.0 and Save.cash == 0)
		return
	for g: Npc in c.guards:
		g._knock_out(Vector3.ZERO, Vector3.UP, "Head")
	await secs(0.6)
	if way == "pin":
		p.place(tr.cars[3].global_transform * Vector3(7.0, 0.05, 0.0), 0.0)
		await secs(0.3)
		check("the pin: '%s'" % p.prompt, p.prompt == "Hold to pull the pin")
		await press("shove", 2.9)
		check("loose at %.0f, player in it %s" % [tr.loose, tr.holds(p.global_position)], tr.loose >= 0.0 and tr.holds(p.global_position) == 3)
		await secs(11.0)
		check("it rolls out: %.1f m/s, still in it %s, train %.0f m on" % [c.roll, tr.holds(p.global_position), Under.along(tr.s, tr.loose)], c.roll == 0.0 and tr.holds(p.global_position) == 3)
	for i in 6:
		p.place(tr.cars[3].global_transform * (c._shelf(i) + Vector3(0, 0.05, 0)), 0.0)
		await secs(0.2)
		await press("shove", 2.1)
	check("bags %d of 6" % c.took, c.took == 6)
	if way == "pin":
		check("out of the car", await walk_to(tr.cars[3].global_transform * Vector3(9.6, 0, 0), 8.0, 0.5))
		await secs(0.6)
		print("     beside the car at %.2f, line %s" % [p.global_position.y, Under.find(p.global_position).snapped(Vector2.ONE * 0.1)])
		check("on the track bed", absf(p.global_position.y - UnderBuild.B) < 0.15)
	else:
		await until(func() -> bool: return tr.stop >= 0 and tr.open > 0.9, 45.0)
		await secs(0.5)
		check("they wait at the platform: %d, wanted %d" % [u.law.after.size(), Game.wanted], u.law.after.size() == 3 and Game.wanted == 3)
	var g: Dictionary = u.grates[1]
	p.place(g.top + Vector3(0, 0.1, 0), 0.0)
	await secs(1.0)
	Game.set_wanted(0)
	await secs(1.5)
	check("paid in the street: $%d" % Save.cash, Save.cash >= 1000 and main.session.mission.crimes.active == null)


## On a motorcycle down the stairs, through the gate, along the platform and into the tunnel. --kind=
func _under_bike() -> void:
	calm(900.0)
	var kind := str(Settings.user_args.get("kind", "scooter"))
	var no := int(Settings.user_args.get("no", "0"))
	var a := Under.spot(no, Vector3(-31.0, 0.3, 8.05))
	p.place(a, 0.0)
	main.session.city.stream(a)
	await secs(0.6)
	await until(func() -> bool: return Under.me.roots.has(no) and Under.me.jobs.is_empty(), 10.0)
	var fwd := Under.at(Under.STATIONS[no].s).basis.x
	var b := bike_at(kind, a, atan2(-fwd.x, -fwd.z))
	await secs(0.4)
	p._enter(b)
	await secs(1.4)
	check("on it", p.car == b)
	p.cam.set_shot(int(Settings.user_args.get("shot", "1")))
	var high := 0.0 # how far the camera ever was above the motorcycle, and how often something stood between them
	var far := 0.0
	var hidden := 0
	var looks := 0
	var turns := func(from: Vector2, mid: Vector2, to: Vector2) -> Array: # a bend a motorcycle can take
		return range(7).map(func(i: int) -> Vector3:
			var q := from.bezier_interpolate(from.lerp(mid, 0.6), to.lerp(mid, 0.6), to, i / 6.0)
			return Vector3(q.x, 0, q.y))
	var way: Array = [Vector3(-31.0, 0, 8.05)] + turns.call(Vector2(-14.6, 8.05), Vector2(-13.0, 8.05), Vector2(-12.2, 9.7)) + turns.call(Vector2(-12.2, 9.75), Vector2(-11.4, UnderBuild.SIDE), Vector2(-9.6, UnderBuild.SIDE)) + turns.call(Vector2(-5.9, UnderBuild.SIDE), Vector2(-3.5, UnderBuild.SIDE), Vector2(-3.4, 9.0)) + turns.call(Vector2(-3.3, 6.6), Vector2(-3.0, 4.3), Vector2(-0.7, 4.3)) + [Vector3(8.4, 0, 4.3), Vector3(14.0, 0, 4.4), Vector3(33.0, 0, 5.5), Vector3(38.9, 0, 5.5), Vector3(41.0, 0, 4.0), Vector3(43.0, 0, 2.6), Vector3(56.0, 0, 2.6)]
	var line: Array[Vector3] = [] # every quarter meter of it
	for i in way.size() - 1:
		var a0: Vector3 = way[i]
		var a1: Vector3 = way[i + 1]
		for j in int(a0.distance_to(a1) * 4.0):
			line.append(a0.lerp(a1, j * 0.25 / a0.distance_to(a1)))
	var inv := Under.at(Under.STATIONS[no].s).affine_inverse()
	var k := 0
	var slow := 0.0
	var t0 := 0.0
	var worst := 0.0
	var said := 0
	while k < line.size() - 10 and t0 < 58.0 and p.car == b:
		var l := inv * b.global_position
		l.y = 0.0
		for j in range(k, mini(k + 12, line.size())):
			if line[j].distance_to(l) < line[k].distance_to(l):
				k = j
		worst = maxf(worst, line[k].distance_to(l))
		var to := b.global_transform.affine_inverse() * (Under.at(Under.STATIONS[no].s) * line[mini(k + 8, line.size() - 1)])
		var ang := atan2(-to.x, -to.z)
		var top := 5.0 if absf(ang) < 0.25 and (l.x < -16.0 or l.x > 10.0) else 2.0
		for q: Array in [["left", ang > 0.07], ["right", ang < -0.07], ["gas", b.speed < top], ["brake", b.speed > top + 1.2]]:
			if q[1]:
				Input.action_press(q[0])
			else:
				Input.action_release(q[0])
		await secs(0.05)
		if t0 > 1.0:
			var eye: Vector3 = p.cam.global_position
			looks += 1
			high = maxf(high, eye.y - b.global_position.y)
			far = maxf(far, eye.distance_to(b.global_position))
			if p.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(b.global_position + Vector3.UP * 0.9, eye, 1)):
				hidden += 1
		t0 += 0.05
		slow = slow + 0.05 if absf(b.speed) < 0.25 else 0.0
		if slow > 1.0:
			slow = 0.0
			print("     stands at %s after %.0f s, tilt %.2f" % [l.snapped(Vector3.ONE * 0.1), t0, ang])
			keys_up()
			Input.action_press("brake")
			Input.action_press("right" if ang > 0.0 else "left")
			await secs(1.2)
			t0 += 1.2
			keys_up()
		if int(t0 / 1.0) > said:
			said = int(t0 / 1.0)
			print("     %.0f s at %s height %.2f speed %.1f, wheels %s contacts %d ang %.2f pitch %.2f roll %.2f steer %.2f" % [t0, l.snapped(Vector3.ONE * 0.1), b.global_position.y, b.speed, b.wheels.map(func(w: Dictionary) -> float: return snappedf(w.get("c", -1.0), 0.01)), b.get_contact_count(), ang, b.rotation.x, b.rotation.z, b.steer])
	keys_up()
	check("the whole way in %.0f s, %.2f m off the line at most" % [t0, worst], k >= line.size() - 10)
	check("the camera stays with it: %.1f m above it and %.1f m off at most, in the way %d of %d times" % [high, far, hidden, looks], high < 4.2 and far < 12.0 and hidden <= looks / 50)
	check("in the tunnel at %.2f, upright %s, health %.0f" % [b.global_position.y, not b.fallen, p.hp], b.global_position.y < -9.8 and not b.fallen)


## Danny and the dog come along: down, through the fare line, into the train and out. --part=company
func _under_company() -> void:
	await dog_with()
	calm(900.0)
	var u := Under.me
	check("Danny %s, dog %s" % [Helper.hired(), Mutt.home()], Mutt.home())
	p.place(Under.spot(0, Vector3(-26.5, 0.3, 8.05)), 0.0)
	await secs(0.5)
	if Helper.hired():
		Helper.me.side.start()
		Helper.me.man.global_position = p.global_position + Vector3(0, 0, 1.2)
	Mutt.me.come()
	Mutt.me.put(p.global_position + Vector3(0, 0, -1.2), 0.0)
	await until(func() -> bool: return u.roots.has(0) and u.jobs.is_empty(), 10.0)
	Under.own().tokens = 1
	await sub_walk(0, TO_FARE)
	await tap("interact")
	await secs(0.2)
	await sub_walk(0, TO_PLATFORM + [Vector3(8.4, 0, 2.1), Vector3(12.0, 0, 2.1)])
	await secs(4.0)
	var where := func(label: String) -> void:
		var dog := Mutt.me.global_position
		check("%s: dog %.1f m off at %.2f" % [label, dog.distance_to(p.global_position), dog.y - p.global_position.y], dog.distance_to(p.global_position) < 5.0 and absf(dog.y - p.global_position.y) < 0.4)
		if Helper.hired():
			var man := Helper.me.man.global_position
			check("%s: Danny %.1f m off at %.2f" % [label, man.distance_to(p.global_position), man.y - p.global_position.y], man.distance_to(p.global_position) < 6.0 and absf(man.y - p.global_position.y) < 0.4)
	where.call("on the platform")
	Under.clock += Under.wait_at(0) - 2.0
	var tr: Train = null
	for i in 80:
		await secs(0.1)
		for q in u.trains:
			if q.live and q.stop == 0 and q.open > 0.98:
				tr = q
		if tr:
			break
	check("train", tr != null)
	if tr == null:
		return
	var c := tr.cars[1].global_transform
	await walk_to(c * Vector3(0, 0, 2.4), 6.0, 0.4)
	await walk_to(c * Vector3(0, 0, 0), 4.0, 0.4)
	await until(func() -> bool: return tr.stop < 0 and tr.speed > 6.0, 25.0)
	where.call("in the train")
	await until(func() -> bool: return tr.stop >= 0 and tr.open > 0.95, 40.0)
	where.call("still in it")
	var no := Under.station_of(p.global_position)
	c = tr.cars[tr.holds(p.global_position)].global_transform
	await walk_to(c * Vector3(0, 0, 2.6), 5.0, 0.4)
	await secs(4.0)
	where.call("out on the platform at %s" % Under.STATIONS[no].name)


## Everybody who has something to offer below: the token window, chess, the briefcase, the pickpocket, the man at Clay Street, the lockers.
func _under_people() -> void:
	calm(900.0)
	var u := Under.me
	var page := {}
	Game.page_opened.connect(func(d: Dictionary) -> void:
		page.clear()
		page.merge(d))
	Save.earn(400 - Save.cash)
	print("     own %s" % Under.own())
	Under.own().tokens = 0
	await sub_at(0, Vector3(-9.0, UnderBuild.H + 0.1, 11.4))
	check("the window: '%s'" % p.prompt, p.prompt.begins_with("Buy a token"))
	await tap("interact")
	await secs(0.3)
	check("a dollar for a token: %d, $%d" % [Under.own().tokens, Save.cash], int(Under.own().tokens) == 1 and Save.cash == 399)
	print("     at Mercer: %s" % [u.life.all.map(func(e: Dictionary) -> String: return "%s %s" % [e.role, e.pose])])
	for no in 5:
		await sub_at(no, Vector3(6.0, UnderBuild.P + 0.1, 4.6))
		await until(func() -> bool: return u.life.clerks.has(no), 5.0)
		for e: Dictionary in u.life.all.duplicate():
			if e.st != no or e.role in ["wait", "clerk", "up", "ride", "dip"] or not is_instance_valid(e.n):
				continue
			var n: Npc = e.n
			page.clear()
			p.place(n.global_position + n.global_basis.z * -1.3 + Vector3.UP * 0.05, 0.0)
			await secs(0.3)
			face(n.global_position)
			await secs(0.2)
			var said := p.prompt
			await tap("interact")
			await secs(0.4)
			check("%s at %s: '%s' -> page %s" % [e.role, Under.STATIONS[no].name, said, page.get("title", page.get("head", "-"))], said != "")
			if not page.is_empty():
				print("       rows %s" % [page.get("rows", []).map(func(r: Array) -> String: return str(r[0]))])
			Game.set_mode(Game.Mode.PLAY)
			await secs(0.2)
	var dead := Under.STATIONS.size() - 1
	await sub_at(dead, Vector3(-6.0, UnderBuild.P + 0.1, 4.6))
	print("     at Clay St: %s" % [u.life.all.filter(func(e: Dictionary) -> bool: return e.st == dead).map(func(e: Dictionary) -> String: return "%s %s %s" % [e.role, e.pose, (Under.at(Under.STATIONS[dead].s).affine_inverse() * e.n.global_position).snapped(Vector3.ONE * 0.1)])])
	for e: Dictionary in u.life.all.duplicate():
		if e.st == dead and e.role == "trader":
			p.place(e.n.global_position + e.n.global_basis.z * -1.3 + Vector3.UP * 0.05, 0.0)
			await secs(0.4)
			var said := p.prompt
			page.clear()
			await tap("interact")
			await secs(0.4)
			check("the trader: '%s', rows %s" % [said, page.get("rows", []).map(func(r: Array) -> String: return str(r[0]))], not page.is_empty())
			Game.set_mode(Game.Mode.PLAY)
	for q in u.pieces:
		if q.way.get("kind", "") != "store":
			continue
		for e in u.pieces:
			if absf(Under.along(e.s, q.s)) < 45.0 and e.node == null:
				u._piece(e)
		p.place(Under.at(q.s) * Vector3(0, UnderBuild.B + 0.05, 2.4), 0.0)
		await secs(0.4)
		var c := Under.at(q.s)
		var ok := await walk_to(c * Vector3(0, 0, UnderBuild.OUT - 1.0), 8.0, 0.4) and await walk_to(c * Vector3(-1.6, 0, UnderBuild.OUT - 5.0), 8.0, 0.4)
		await secs(0.2)
		print("     store at %.0f: reached %s, prompt '%s', at %s" % [q.s, ok, p.prompt, (c.affine_inverse() * p.global_position).snapped(Vector3.ONE * 0.1)])


## June Castile on her way down, and up again when she is due elsewhere.
func _under_regular() -> void:
	calm(900.0)
	Hideout.data()["hour"] = 20.05
	for i: int in Regulars.me.live.keys():
		Regulars.me._forget(i, Regulars.me.live[i])
	await sub_at(0, Vector3(-20.0, UnderBuild.P + 0.1, 4.0))
	var them := func() -> Array: return Under.me.life.all.filter(func(e: Dictionary) -> bool: return e.role == "regular" and is_instance_valid(e.n))
	check("she sits below: %s" % [them.call().map(func(e: Dictionary) -> String: return e.n.nick)], them.call().size() == 1)
	if them.call().is_empty():
		return
	var n: Npc = them.call()[0].n
	Hideout.data()["hour"] = 21.02
	await secs(8.0)
	check("due in the alley: she gets up, at %s" % (Under.at(200.0).affine_inverse() * n.global_position).snapped(Vector3.ONE * 0.1), them.call().filter(func(e: Dictionary) -> bool: return e.n == n).is_empty())
	p.place(Under.spot(0, Vector3(-27.0, 0.3, 9.5)), 0.0)
	for k in 11:
		if not is_instance_valid(n) or n.global_position.y > -0.2 and not n.led:
			break
		print("     %d s: %s %s" % [k * 5, (Under.at(200.0).affine_inverse() * n.global_position).snapped(Vector3.ONE * 0.1), Under.me.life.all.filter(func(e: Dictionary) -> bool: return e.n == n).map(func(e: Dictionary) -> Array: return [e.role, e.path.size(), e.speed, e.scare, n.state, n.stun])])
		await secs(5.0)
	if is_instance_valid(n):
		print("     metas %s live %s led %s state %d at %s role %s" % [n.get_meta_list(), Regulars.me.live, n.led, n.state, n.global_position, Under.me.life.all.filter(func(e: Dictionary) -> bool: return e.n == n)])
	check("in the street, on her way to '%s'" % (n.get_meta("to", "-") if is_instance_valid(n) else "gone"), is_instance_valid(n) and n.get_meta("to", "-") == "alley")


## Pictures of a station. --no= --set=street|hall|platform|train|tunnel|dead|map
func _under_look() -> void:
	calm(900.0)
	var u := Under.me
	var no := int(Settings.user_args.get("no", "0"))
	var set_ := str(Settings.user_args.get("set", "hall"))
	var shot_ := func(at: Vector3, to: Vector3, label: String, fov := 70.0) -> void:
		look_from(Under.spot(no, at), Under.spot(no, to), fov)
		await secs(0.5)
		await snap(label)
	match set_:
		"street":
			p.place(Under.spot(no, Vector3(-27.0, 0.3, 8.05)), 0.0)
			main.session.city.stream(p.global_position)
			await secs(1.0)
			await until(func() -> bool: return u.roots.has(no) and u.jobs.is_empty(), 10.0)
			await shot_.call(Vector3(-31.0, 1.8, 6.4), Vector3(-22.0, 0.6, 8.0), "mouth")
			await shot_.call(Vector3(-24.6, 1.7, 8.05), Vector3(-17.0, -3.4, 8.05), "down")
			await shot_.call(Vector3(-17.0, 2.2, 11.5), Vector3(-22.0, 0.4, 8.0), "side")
			await shot_.call(Vector3(-15.4, -3.3, 8.05), Vector3(-22.0, 0.6, 8.05), "up")
		"hall":
			await sub_at(no, Vector3(-13.0, UnderBuild.H + 0.05, 8.0))
			await shot_.call(Vector3(-15.2, -3.4, 7.2), Vector3(-6.0, -4.0, 9.6), "hall")
			await shot_.call(Vector3(-10.2, -3.4, 8.3), Vector3(-7.4, -4.0, 9.4), "gates")
			await shot_.call(Vector3(-10.6, -3.4, 11.2), Vector3(-7.4, -3.8, 12.9), "booth", 60.0)
			await shot_.call(Vector3(-3.6, -3.4, 8.6), Vector3(4.0, -6.0, 4.3), "stairs")
			await shot_.call(Vector3(10.6, -3.3, 12.6), Vector3(-2.0, -4.0, 9.0), "back")
		"platform":
			await sub_at(no, Vector3(9.0, UnderBuild.P + 0.05, 4.5))
			await shot_.call(Vector3(9.4, -7.6, 5.8), Vector3(-10.0, -8.3, 2.0), "west")
			await shot_.call(Vector3(9.4, -7.6, 3.0), Vector3(30.0, -8.3, 3.6), "east")
			await shot_.call(Vector3(-20.0, -7.6, 2.2), Vector3(-22.6, -8.4, 6.0), "bench", 60.0)
			await shot_.call(Vector3(12.0, -7.5, 5.8), Vector3(12.0, -8.0, -2.5), "name")
			Under.clock += Under.wait_at(no) - 4.0
			await secs(2.4)
			await shot_.call(Vector3(6.0, -7.6, 2.6), Vector3(-30.0, -8.2, 0.5), "coming")
			await until(func() -> bool: return u.trains.any(func(t: Train) -> bool: return t.live and t.stop == no and t.open > 0.98), 12.0)
			await shot_.call(Vector3(3.0, -7.6, 5.4), Vector3(9.0, -8.2, 0.0), "doors")
			await shot_.call(Vector3(28.0, -7.4, 4.8), Vector3(6.0, -8.2, 0.6), "along")
		"train":
			await sub_at(no, Vector3(9.0, UnderBuild.P + 0.05, 2.4))
			Under.clock += Under.wait_at(no) - 2.0
			var tr: Train = null
			for i in 120:
				await secs(0.1)
				for q in u.trains:
					if q.live and q.stop == no and q.open > 0.98:
						tr = q
				if tr:
					break
			p.place(tr.cars[1].global_transform * Vector3(0, 0.05, 0), 0.0)
			await until(func() -> bool: return tr.stop < 0 and tr.speed > 9.0, 40.0)
			for q: Array in [[Vector3(-6.6, 1.62, 0.3), Vector3(6.0, 1.1, 0.0), "inside"], [Vector3(2.4, 1.6, 0.8), Vector3(-2.0, 1.0, -1.2), "seats"], [Vector3(6.4, 1.6, 0.0), Vector3(9.0, 1.4, 0.0), "end"]]:
				var x := tr.cars[1].global_transform
				look_from(x * (q[0] as Vector3), x * (q[1] as Vector3), 72.0)
				await get_tree().process_frame
				await get_tree().process_frame
				await snap(q[2])
		"tunnel":
			var c: Dictionary = u.pieces.filter(func(e: Dictionary) -> bool: return e.way.is_empty() and not e.bend)[2]
			var g: Dictionary = u.grates[0]
			for e in u.pieces:
				if absf(Under.along(e.s, c.s)) < 60.0 and e.node == null:
					u._piece(e)
			p.place(Under.at(c.s) * Vector3(0, UnderBuild.B + 0.05, 2.5), 0.0)
			await secs(1.0)
			var x := Under.at(c.s)
			look_from(x * Vector3(-3.0, UnderBuild.B + 1.6, 1.6), x * Vector3(14.0, UnderBuild.B + 1.2, -0.4), 72.0)
			await secs(0.5)
			await snap("tunnel")
			look_from(x * Vector3(1.6, UnderBuild.B + 1.6, 1.4), x * Vector3(0.0, UnderBuild.B + 1.1, -2.8), 72.0)
			await secs(0.5)
			await snap("niche")
			for e in u.pieces:
				if absf(Under.along(e.s, g.s)) < 40.0 and e.node == null:
					u._piece(e)
			p.place(g.foot + Vector3.UP * 0.05, 0.0)
			await secs(1.0)
			x = Under.at(g.s)
			look_from(x * Vector3(-0.2, UnderBuild.B + 1.6, -8.0), g.foot + Vector3(0, 1.2, 0), 72.0)
			await secs(0.5)
			await snap("ladder")
			p.place(g.top + Vector3.UP * 0.05, 0.0)
			main.session.city.stream(p.global_position)
			await secs(1.5)
			look_from(g.top + Vector3(2.6, 1.7, 1.6), g.top, 72.0)
			await secs(0.5)
			await snap("grate")
			for e in u.pieces:
				if e.way.get("kind", "") == "store":
					for f in u.pieces:
						if absf(Under.along(f.s, e.s)) < 40.0 and f.node == null:
							u._piece(f)
					x = Under.at(e.s)
					p.place(x * Vector3(0, UnderBuild.B + 0.05, -6.0), 0.0)
					await secs(1.0)
					look_from(x * Vector3(1.2, UnderBuild.B + 1.6, -4.9), x * Vector3(-1.4, UnderBuild.B + 0.9, -8.6), 78.0)
					await secs(0.4)
					await snap("store")
					break
		"dead":
			no = Under.STATIONS.size() - 1
			await sub_at(no, Vector3(-6.0, UnderBuild.P + 0.05, 4.5))
			await shot_.call(Vector3(-2.0, -7.6, 5.6), Vector3(-20.0, -8.4, 3.0), "dead")
			await shot_.call(Vector3(-22.0, -7.6, 2.4), Vector3(-8.0, -8.4, 5.4), "back")
			await shot_.call(Vector3(-9.0, -7.7, 3.6), Vector3(-12.0, -8.4, 6.2), "camp", 60.0)


## Somebody tied on the shoulder, from the platform through the tunnel and up the ladder by the yard; a motorcycle that meets a train; the city found as it was.
func _under_haul() -> void:
	calm(900.0)
	var u := Under.me
	await sub_at(0, Vector3(-34.0, UnderBuild.P + 0.1, 5.4))
	var n: Npc = await bundle(p.global_position + Vector3(0.8, 0, 0), "clerk")
	await secs(0.8)
	n.tied = true
	p.haul.pick(n)
	await secs(1.6)
	check("on the shoulder", p.haul.who == n)
	check("off the platform", await sub_walk(0, [Vector3(-39.5, 0, 5.4), Vector3(-41.0, 0, 2.7), Vector3(-47.0, 0, 2.7)], 16.0))
	var g: Dictionary = u.grates[0]
	var t := Under.at(g.s)
	check("to the ladder", await walk_to(t * Vector3(0, 0, 0), 16.0, 0.6) and await walk_to(t * Vector3(0, 0, -11.0), 16.0, 0.5) and await walk_to(g.foot, 10.0, 0.5))
	await secs(0.3)
	check("still there: '%s'" % p.prompt, p.haul.who == n and p.prompt.begins_with("Climb up"))
	await tap("interact")
	await secs(7.4)
	check("up with them: %.2f, carried %s at %.2f" % [p.global_position.y, p.haul.who == n, n.lying_at().y], absf(p.global_position.y) < 0.3 and p.haul.who == n and n.lying_at().y > -0.5)
	check("wanted %d, heat %.2f" % [Game.wanted, Game.heat], Game.wanted == 0)
	p.haul.drop()
	await secs(1.5)
	check("put down in the alley at %.2f" % n.lying_at().y, n.lying_at().y > -0.3 and n.lying_at().y < 1.0)
	Save.keep()
	Save.fetch()
	check("saved", true)


func _under_crash() -> void:
	calm(900.0)
	var u := Under.me
	for e in u.pieces:
		if absf(Under.along(e.s, 380.0)) < 60.0 and e.node == null:
			u._piece(e)
	var x := Under.at(380.0)
	p.place(x * Vector3(0, UnderBuild.B + 0.1, 2.5), 0.0)
	await secs(1.0)
	await until(func() -> bool: return u.trains.all(func(q: Train) -> bool: return not q.cars.is_empty()), 12.0)
	var b := bike_at("courier", x * Vector3(0, UnderBuild.B + 0.3, 0.0), atan2(-x.basis.x.x, -x.basis.x.z))
	await secs(0.4)
	p._enter(b)
	await secs(1.4)
	check("on it, on the rails", p.car == b and Under.on_track(b.global_position))
	var t: Train = null
	for i in 2700:
		Under.clock += 0.1
		for q in u.trains:
			q.at_time(Under.clock)
			var gap := Under.along(380.0, q.s)
			if gap > 48.0 and gap < 52.0 and q.speed > 8.0:
				t = q
		if t:
			break
	check("a train right behind", t != null)
	await secs(5.0)
	var l := Under.find(b.global_position)
	check("hit: health %.0f, bike %.1f to the side, at %.2f, train %.1f m/s, player %s" % [p.hp, l.y, b.global_position.y, t.speed, p.state], p.hp > 4.0 and b.global_position.y > UnderBuild.B - 0.5 and p.where().y > UnderBuild.B - 0.5 and p.where().y < UnderBuild.P)


## In the story the stair is barred, there is nobody below, no motorcycle and no dog. --nights=
func _under_story() -> void:
	Game.night = int(Settings.user_args.get("night", "4"))
	await main.play(Game.night)
	p = main.session.player
	await secs(1.0)
	check("no subway, no bikes, no dog", not is_instance_valid(Under.me) and not is_instance_valid(Mutt.me) and not main.session.traffic.cars.any(func(v: Variant) -> bool: return v is Bike))
	p.place(Vector3(29.5, 0.2, 48.05), 0.0)
	await secs(0.5)
	face(Vector3(20.0, 0, 48.05))
	await press("fwd", 6.0)
	check("the stair is barred: at %s" % p.global_position.snapped(Vector3.ONE * 0.1), p.global_position.y > -4.5)
	print("     police cover %.2f" % main.session.police.cover())


## Nothing of the street can be reached from below it, and nothing below from the street.
func _under_reach() -> void:
	calm(900.0)
	main.session.crowd.set_process(false)
	var no := int(Settings.user_args.get("no", "0"))
	for l: Vector3 in [Vector3(-11.0, UnderBuild.H + 0.1, 10.0), Vector3(2.0, UnderBuild.H + 0.1, 10.5), Vector3(-20.0, UnderBuild.P + 0.1, 4.0), Vector3(15.0, UnderBuild.P + 0.1, 4.0), Vector3(-60.0, UnderBuild.B + 0.1, 2.6)]:
		await sub_at(no, l)
		await secs(1.0)
		p.stop_moving() if p.has_method("stop_moving") else null
		var was := "%s|%s" % [p.prompt, p.focus]
		var here := p.global_position
		var up := Vector3(here.x, 0.1, here.z)
		var things: Array[Node3D] = []
		var v: Vehicle = main.session.traffic.spawn("pickup", Transform3D(Basis(), up + Vector3(1.2, 0, 0)), Color.GRAY)
		v.keep = true
		things.append(v)
		var b := bike_at("scooter", up + Vector3(-0.8, 0, 0.6), 0.0)
		things.append(b)
		var n: Npc = await bundle(up + Vector3(-0.4, 0, -0.8), "clerk")
		things.append(n)
		await secs(0.8)
		var seen := {}
		for i in 12:
			p.rotation.y = i * TAU / 12.0
			for q in [0.0, 0.7]:
				p.cam.pitch = q if "pitch" in p.cam else 0.0
				await get_tree().physics_frame
				await get_tree().physics_frame
				if p.focus != null or p.prompt != "":
					seen["%s %s" % [p.prompt, p.focus]] = 1
		check("%s: below sees %s (before: %s), and they stay up there: %s" % [l, seen.keys(), was, things.map(func(t: Node3D) -> String: return "%.1f" % (t.lying_at().y if t is Npc else t.global_position.y))], (seen.is_empty() or was != "|<null>") and things.all(func(t: Node3D) -> bool: return (t.lying_at().y if t is Npc else t.global_position.y) > -1.5))
		var low_ := somebody(here)
		low_.set_physics_process(false)
		low_.global_position = here
		p.place(up, 0.0)
		for t in things:
			t.global_position += Vector3(30, 0, 0)
		await secs(0.4)
		seen.clear()
		for i in 12:
			p.rotation.y = i * TAU / 12.0
			await get_tree().physics_frame
			await get_tree().physics_frame
			if p.prompt != "":
				seen[p.prompt] = 1
		check("  and from the street: %s, me at %.1f" % [seen.keys(), p.global_position.y], seen.is_empty())
		low_.queue_free()
		main.session.traffic.remove(v)
		main.session.traffic.remove(b)


func _under_sink() -> void:
	calm(900.0)
	main.session.crowd.set_process(false)
	for no in [0, 2]:
		await sub_at(no, Vector3(-4.0, UnderBuild.H + 0.1, 10.0))
		for x: float in [-24.0, -18.0, -11.0, -4.0, 2.0, 8.0]:
			for z: float in [4.0, 10.0]:
				var up := Under.spot(no, Vector3(x, 0.1, z))
				up.y = 0.1
				var b := bike_at("scooter", up, 0.0)
				var h := []
				for i in 5:
					await secs(0.5)
					h.append(snappedf(b.global_position.y, 0.01) if is_instance_valid(b) else 99.0)
				print("     no %d x %.0f z %.0f: %s fallen %s frozen %s" % [no, x, z, h, b.fallen, b.freeze])
				main.session.traffic.remove(b)
	check("done", true)


func _under_dip() -> void:
	calm(900.0)
	var life := Under.me.life
	var page := {}
	Game.page_opened.connect(func(d: Dictionary) -> void:
		page.clear()
		page.merge(d))
	await sub_at(0, Vector3(6.0, UnderBuild.P + 0.1, 4.6))
	for row: int in [int(Settings.user_args.get("row", "0"))]:
		life.dip_t = 0.0
		var got := [null]
		var there := await until(func() -> bool:
			life.dip_t = minf(life.dip_t, 0.0) if not life.all.any(func(e: Dictionary) -> bool: return e.role == "dip") else life.dip_t
			for e in life.all:
				if e.role == "dip" and not e.get("off", false) and float(e.get("work", 0.0)) > 0.3:
					got[0] = e
					return true
			return false, 60.0)
		check("a hand in a pocket", there)
		if not there:
			print("     ", life.all.map(func(e: Dictionary) -> String: return "%s %s %s" % [e.role, e.st, e.path.size()]))
			return
		var n: Npc = got[0].n
		p.place(n.global_position + Vector3(0, 0.05, 0) + n.global_basis.z * 1.4, 0.0)
		face(n.global_position)
		await secs(0.3)
		var cash := Save.cash
		var said := p.prompt
		page.clear()
		await tap("interact")
		await secs(0.3)
		check("'%s' -> %s" % [said, page.get("rows", []).map(func(r: Array) -> String: return str(r[0]))], said == "Say something about that hand" and page.get("rows", []).size() == 3)
		if page.has("rows"):
			page.rows[row][1].call()
		await secs(0.6)
		check("$%d, and he goes" % (Save.cash - cash), Save.cash - cash == [12, 20][row] and got[0].get("off", false) and Game.playing())
		await until(func() -> bool: return not life.all.any(func(e: Dictionary) -> bool: return e.role == "dip"), 40.0)


## The game closed with everybody down on the platform, and opened again. Twice: --again reads what the first run wrote.
func _under_shut() -> void:
	if not Settings.user_args.has("again"):
		Save.house = {"own": true, "fix": {"hand": 1}, "night_no": 6, "food": 5, "dog": {"home": true, "fed": 3, "name": "Clutch", "since": 2, "cared": 6, "trust": 0.5, "collar": 0, "own": ["bed"]}}
		await _free_roam()
		calm(900.0)
		await secs(1.0)
		Mutt.me.out = true
		await sub_at(1, Vector3(8.0, UnderBuild.P + 0.1, 4.6))
		Mutt.me.put(p.global_position + Vector3(0.6, 0, 0), 0.0)
		var b := bike_at("sport", Under.spot(1, Vector3(14.0, UnderBuild.P + 0.1, 4.6)), 0.0)
		b.stolen = true
		p._enter(b)
		await secs(1.0)
		p._exit_car()
		await secs(1.0)
		Under.own().tokens = 3
		Save.keep()
		check("closed at %.1f, the dog at %.1f, the bike at %.1f" % [p.global_position.y, Mutt.me.global_position.y, b.global_position.y], p.global_position.y < -8.0 and Mutt.me.global_position.y < -8.0)
		return
	calm(900.0)
	await secs(1.0)
	check("opened again in the street: %s" % p.global_position.snapped(Vector3.ONE * 0.1), absf(p.global_position.y) < 0.6)
	check("the dog at home: %s" % Mutt.me.global_position.snapped(Vector3.ONE * 0.1), Garage.inside(Mutt.me.global_position) or Garage.in_yard(Mutt.me.global_position, 2.0) or Mutt.me.global_position.distance_to(p.global_position) < 5.0)
	check("three tokens: %d" % int(Under.own().tokens), int(Under.own().tokens) == 3)
	var deep: Array = main.session.traffic.cars.filter(func(v: Variant) -> bool: return is_instance_valid(v) and v.global_position.y < -2.0)
	check("nothing left below: %d" % deep.size(), deep.is_empty())


## Pictures a second on the platform, in a moving train and in the tunnel.
func _under_fps() -> void:
	calm(900.0)
	var u := Under.me
	var count := func(label: String, long: float) -> void:
		await secs(1.5)
		var n := Engine.get_frames_drawn()
		var from := Time.get_ticks_usec()
		var worst := 0
		var last := from
		while Time.get_ticks_usec() - from < long * 1e6:
			await get_tree().process_frame
			worst = maxi(worst, Time.get_ticks_usec() - last)
			last = Time.get_ticks_usec()
		print("MEASURE %s %.1f fps, longest %.1f ms" % [label, (Engine.get_frames_drawn() - n) * 1e6 / (Time.get_ticks_usec() - from), worst / 1000.0])
	p.place(Vector3(-30, 0.2, 42), 0.0)
	await count.call("street", 6.0)
	await sub_at(0, Vector3(-12.0, UnderBuild.P + 0.1, 4.6))
	face(Under.spot(0, Vector3(20.0, UnderBuild.P + 1.5, 3.5)))
	await count.call("platform", 7.0)
	var t: Train = null
	await until(func() -> bool: return u.trains.any(func(q: Train) -> bool: return q.live and q.open > 0.9), 25.0)
	for q in u.trains:
		if q.live and q.open > 0.9:
			t = q
	if t:
		p.place(t.cars[1].global_transform * Vector3(0, 0.1, 0), 0.0)
		face(t.cars[1].global_transform * Vector3(8, 1.4, 0))
		await secs(6.0)
		await count.call("train %.0f m/s" % t.speed, 8.0)
	for e in u.pieces:
		if absf(Under.along(e.s, 330.0)) < 45.0 and e.node == null:
			u._piece(e)
	p.place(Under.at(330.0) * Vector3(0, UnderBuild.B + 0.1, 2.5), 0.0)
	face(Under.at(330.0) * Vector3(30, UnderBuild.B + 1.4, 2.0))
	await count.call("tunnel", 7.0)


## Knocked out in the yard, by hand and with the bar, one tied and one not: Danny brings them in. --rooms=none: every room is taken.
func h_yard() -> void:
	var full := str(Settings.user_args.get("rooms", "")) == "none"
	await roam_with({"own": true, "fix": {"hand": 1}}, 9000)
	calm(300.0)
	main.session.police.set_physics_process(false)
	if full:
		for i in Hideout.rooms():
			H.guests.put(somebody(up(9.0, 18.9)), i, true)
			await secs(0.1)
	var had := Guests.list().size()
	p.place(Vector3(18.0, 0.1, -13.0), 0.0)
	var who: Array = [Vector3(20.0, 0.1, -12.0), Vector3(15.0, 0.1, -17.0), Vector3(23.0, 0.1, -9.0)].map(func(q: Vector3) -> Npc: return somebody(q))
	await secs(0.3)
	check("all three in the yard", who.all(func(n: Npc) -> bool: return Garage.in_yard(n.global_position)))
	for n: Npc in who:
		n.take_hit(300.0, n.global_position + Vector3(1, 0, 0), false, true, true, "bar")
	await secs(1.0)
	p.place(low(-4.0, 8.0), 0.0)
	var t := 0.0
	while t < 110.0 and not who.all(func(n: Npc) -> bool: return n.guest or (full and n.state == Npc.S.DOWN and Garage.holds(n.lying_at()))):
		await secs(0.5)
		t += 0.5
	check("in after %.0f s: %s" % [t, who.map(func(n: Npc) -> String: return "room" if n.guest else str(n.lying_at().snapped(Vector3.ONE * 0.1)))], t < 110.0)
	check("rooms: %d before, %d now" % [had, Guests.list().size()], Guests.list().size() == (had if full else 3))
	check("nobody is written down twice: %d left out" % Hideout.data().out.size(), Hideout.data().out.is_empty() or full)
	for i in 100:
		if Helper.me.stage == "" and not Helper.busy():
			break
		await secs(0.5)
	check("still tied, and he is done: '%s'" % Helper.me.stage, who.all(func(n: Npc) -> bool: return is_instance_valid(n) and (n.tied or n.guest)) and not Helper.busy())


## The garage door is locked with all sorts of things under it. --what=sedan, bus, tow, walls, people, wagon, all
func h_crush() -> void:
	var what := str(Settings.user_args.get("what", "sedan"))
	await roam_with({"own": true}, 9000)
	calm(300.0)
	main.session.police.set_physics_process(false)
	var tr: Traffic = main.session.traffic
	var d: RollDoor = Game.world.city.garage_door
	p.place(Garage.LEVER, 0.0)
	await secs(0.5)
	await tap("shove")
	await secs(2.5)
	check("kept open", Garage.propped() and d.amount == 1.0)
	var at := Garage.DOOR + Vector3(0, 0.1, 0.3)
	var things: Array = []
	if what in ["sedan", "walls", "all", "bus"]:
		things.append(tr.spawn("bus" if what == "bus" else "sedan", Transform3D(Basis.IDENTITY, at), Color(0.1, 0.1, 0.2), {}))
		if what == "walls": # nowhere to go, on either side
			things.append(tr.spawn("sedan", Transform3D(Basis(Vector3.UP, PI * 0.5), at + Vector3(0, 0, 4.4)), Color.RED, {}))
			things.append(tr.spawn("sedan", Transform3D(Basis(Vector3.UP, PI * 0.5), at + Vector3(0, 0, -4.4)), Color.RED, {}))
	if what == "tow":
		tr.tow.global_transform = Transform3D(Basis.IDENTITY, at + Vector3(0, 0, -1.0))
		tr.tow.reset_physics_interpolation()
		things.append(tr.tow)
	var folk: Array = []
	if what in ["people", "all"]:
		for i in 3:
			folk.append(await bundle(at + Vector3(1.9 if i == 0 else -1.9, 0, 0.4 * (i - 1))) if i < 2 else somebody(at + Vector3(1.9, 0, -0.5)))
		for i in 3:
			var j := Junk.make("cardboard_box_01", at + Vector3(-1.7 + 0.2 * i, 0.4 * i, -0.2), 0.0, "box %d" % i, Color.RED)
			j.release(Vector3.ZERO, Vector3.ZERO, false)
			folk.append(j)
	if what in ["wagon", "all"]:
		Wagon.mine.global_position = Garage.DOOR + Vector3(1.6 if what == "all" else 0.0, 0.05, 0.4)
		folk.append(Wagon.mine)
	await secs(1.5)
	p.place(Garage.LEVER, 0.0)
	await secs(0.3)
	await tap("shove")
	var t := 0.0
	while t < 15.0 and d.amount > 0.0:
		await secs(0.1)
		t += 0.1
	check("locked with %s under it, shut after %.1f s" % [what, t], Garage.barred() and d.amount == 0.0)
	await secs(1.5)
	check("and stays shut", d.amount == 0.0 and not d.open)
	for v: Vehicle in things:
		check("%s clear of it at %s, %.1f m/s" % [v.kind, v.global_position.snapped(Vector3.ONE * 0.1), v.linear_velocity.length()], is_instance_valid(v) and v.global_position.y > -0.5 and v.global_position.y < 2.0 and not Garage.touch(Garage.DOOR, 0.0, Vector2(2.12, 0.1), v.global_position, v.global_rotation.y, Garage.half_of(v.kind)))
	for n: Node3D in folk:
		var o: Vector3 = n.lying_at() if n is Npc and n.state == Npc.S.DOWN else n.global_position
		check("%s clear at %s" % [n.tag if n is Junk else n.get_script().get_global_name(), o.snapped(Vector3.ONE * 0.1)], absf(o.z - Garage.DOOR.z - 0.3) > 0.15 and o.y > -0.5)
	await snap("shut")


## In Nick's room with people after him below, outside the wall and next door: nobody reaches him. In the room with him they do.
func h_through() -> void:
	await roam_with({"own": true, "fix": {"bedroom": 1}}, 9000)
	calm(300.0)
	main.session.police.set_physics_process(false)
	var here := up(24.0, 2.0)
	p.place(here, 0.0)
	await secs(0.8)
	var spots := {"below": Vector3(here.x, 0.1, here.z), "on the sidewalk": Vector3(here.x, 0.1, Warehouse.FRONT - 0.9), "next door": up(19.6, 2.0)}
	for q: String in spots:
		p.place(here if q != "next door" else up(20.9, 2.0), 0.0)
		p.hp = 100.0
		p.arrest = 0.0
		var two: Array = []
		for i in 2:
			var n := somebody(spots[q] + Vector3(0.7 * i, 0, 0))
			n.state = Npc.S.FIGHT if i == 0 else Npc.S.PURSUE
			n.timer = 60.0
			if i == 1:
				n.role = "cop"
			two.append(n)
		Game.set_wanted(1)
		var t := 0.0
		var least := 100.0
		var worst := 0.0
		while t < 7.0:
			await secs(0.1)
			t += 0.1
			least = minf(least, p.hp)
			worst = maxf(worst, p.arrest)
			for i in 2: # kept where they are, or the clever one comes up the stairs
				if is_instance_valid(two[i]):
					two[i].global_position = spots[q] + Vector3(0.7 * i, 0, 0)
					two[i].state = Npc.S.FIGHT if i == 0 else Npc.S.PURSUE
		check("%s: %.0f health left, arrest %.2f" % [q, least, worst], least >= 100.0 and worst == 0.0)
		Game.set_wanted(0)
		for n: Variant in two:
			main.session.crowd.npcs.erase(n)
			n.queue_free()
	p.place(here, 0.0)
	p.hp = 100.0
	var m := somebody(here + Vector3(1.2, 0, 0))
	m.state = Npc.S.FIGHT
	m.timer = 60.0
	var t := 0.0
	while t < 9.0 and p.hp >= 100.0:
		await secs(0.1)
		t += 0.1
	check("in the room with him: hit after %.1f s" % t, p.hp < 100.0)


## Cars parked close together, and he comes down between them: no falling on the spot, no harm, and he gets out again.
func h_wedge() -> void:
	await roam_with({"own": true})
	calm(300.0)
	main.session.police.set_physics_process(false)
	for q: Array in [["sedan", "sedan", 0.10], ["sedan", "sedan", 0.30], ["sedan", "van", 0.45], ["pickup", "tow", 0.25], ["sports", "bus", 0.40], ["sedan", "sedan", 0.52]]:
		var at := Vector3(14.6, 0.05, -14.0)
		var two: Array = []
		for i in 2:
			var v: Vehicle = main.session.traffic.spawn(q[i], Transform3D(Basis.IDENTITY, at + Vector3(0, 0.05, 0)), Color(0.2, 0.2, 0.25))
			var s_ := -1.0 if i == 0 else 1.0
			v.global_position.x = at.x + s_ * (float(v.d.half_width) + float(q[2]) * 0.5)
			v.reset_physics_interpolation()
			v.keep = true
			two.append(v)
		await secs(1.2)
		for from: Vector3 in [Vector3(0, 1.7, 0.0), Vector3(0, 1.3, -1.2), Vector3(0, 0.05, 0.4)]:
			p.hp = 100.0
			p.fall = 0.0
			p.place(at + from, 0.0)
			var least := 100.0
			var worst := 0.0
			var t := 0.0
			var air := 0.0
			while t < 5.0:
				await get_tree().physics_frame
				t += 1.0 / 60.0
				least = minf(least, p.hp)
				worst = maxf(worst, p.fall)
				air += 0.0 if p.grounded else 1.0 / 60.0
			check("%s and %s, %.2f m apart, from %.1f up: %.0f health, fell at %.1f, %.1f s in the air, stands %s" % [q[0], q[1], q[2], from.y, least, worst, air, (p.global_position - at).snappedf(0.1)], least >= 99.0 and worst < 7.0 and air < 1.8 and not p._pinched(p.global_position))
			var was := p.global_position
			Input.action_press("fwd")
			await secs(2.5)
			Input.action_release("fwd")
			if p.global_position.distance_to(was) < 1.5: # something of the yard is there
				Input.action_press("back")
				await secs(2.0)
				Input.action_release("back")
			check("  and he can walk away: %.1f m" % p.global_position.distance_to(was), p.global_position.distance_to(was) > 1.5)
		for v: Vehicle in two:
			main.session.traffic.remove(v)
		await secs(0.2)


## Cuts the people on the derby's benches out of the ones that walk the streets: two still poses of each, thinned out.
func h_fans() -> void:
	await roam_with({}, 0)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://assets/people/fans"))
	for look: String in Derby.FANS:
		for way in 2:
			var h := Human.new()
			main.session.add_child(h)
			h.global_position = p.global_position + Vector3(2, 0, 0)
			h.setup(look, {})
			for i in 10:
				if way == 1:
					h.arm("R", Vector3(.26, 1.80, -.26), 1.0, {"fist": 1.0, "dir": Vector3(-.1, 1, -.2), "palm": Vector3(-.4, 0, -1), "pole": Vector3(.8, -.7, .1)})
					h.arm("L", Vector3(-.30, 1.62, -.30), 1.0, {"fist": 1.0, "dir": Vector3(.1, 1, -.2), "palm": Vector3(.4, 0, -1), "pole": Vector3(-.8, -.7, .1)})
				await get_tree().process_frame
			var still: ArrayMesh = h.mesh.bake_mesh_from_current_skeleton_pose()
			var to: Transform3D = h.global_transform.affine_inverse() * h.mesh.global_transform
			var im := ImporterMesh.new()
			var before := 0
			for s in still.get_surface_count():
				var a := still.surface_get_arrays(s)
				var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
				var n: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
				for i in v.size():
					v[i] = to * v[i]
					n[i] = (to.basis * n[i]).normalized()
				a[Mesh.ARRAY_VERTEX] = v
				a[Mesh.ARRAY_NORMAL] = n
				var g: Variant = a[Mesh.ARRAY_TANGENT]
				if g != null:
					var g2: PackedFloat32Array = g
					for i in range(0, g2.size(), 4):
						var q := (to.basis * Vector3(g2[i], g2[i + 1], g2[i + 2])).normalized()
						g2[i] = q.x
						g2[i + 1] = q.y
						g2[i + 2] = q.z
					a[Mesh.ARRAY_TANGENT] = g2
				a[Mesh.ARRAY_BONES] = null
				a[Mesh.ARRAY_WEIGHTS] = null
				before += (a[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3
				im.add_surface(Mesh.PRIMITIVE_TRIANGLES, a, [], {}, null, String(h.mesh.mesh.surface_get_material(s).resource_name))
			im.generate_lods(60.0, 25.0, [])
			var out := ArrayMesh.new()
			var after := 0
			for s in im.get_surface_count():
				var a := im.get_surface_arrays(s)
				var full := (a[Mesh.ARRAY_INDEX] as PackedInt32Array).size()
				for l in im.get_surface_lod_count(s):
					var ix := im.get_surface_lod_indices(s, l)
					if ix.size() < full * 0.14:
						break
					a[Mesh.ARRAY_INDEX] = ix
				after += (a[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3
				# only the points still in use
				var seen := {}
				var order := PackedInt32Array()
				var idx: PackedInt32Array = a[Mesh.ARRAY_INDEX]
				for i in idx.size():
					if not seen.has(idx[i]):
						seen[idx[i]] = order.size()
						order.append(idx[i])
					idx[i] = seen[idx[i]]
				var slim: Array = []
				slim.resize(Mesh.ARRAY_MAX)
				var vv := PackedVector3Array()
				var nn := PackedVector3Array()
				var uu := PackedVector2Array()
				var tt := PackedFloat32Array()
				for i in order:
					vv.append(a[Mesh.ARRAY_VERTEX][i])
					nn.append(a[Mesh.ARRAY_NORMAL][i])
					uu.append(a[Mesh.ARRAY_TEX_UV][i])
					for q in 4:
						tt.append(a[Mesh.ARRAY_TANGENT][i * 4 + q])
				slim[Mesh.ARRAY_VERTEX] = vv
				slim[Mesh.ARRAY_NORMAL] = nn
				slim[Mesh.ARRAY_TEX_UV] = uu
				slim[Mesh.ARRAY_TANGENT] = tt
				slim[Mesh.ARRAY_INDEX] = idx
				out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, slim, [], {}, Mesh.ARRAY_FLAG_COMPRESS_ATTRIBUTES)
				out.surface_set_name(s, im.get_surface_name(s))
			var box := out.get_aabb()
			var path := "res://assets/people/fans/%s_%d.res" % [look, way]
			check("%s: %d of %d faces, %.2f m tall, feet at %.2f" % [path.get_file(), after, before, box.size.y, box.position.y], ResourceSaver.save(out, path, ResourceSaver.FLAG_COMPRESS) == OK and box.size.y > 1.5 and absf(box.position.y) < 0.08)
			h.queue_free()


## A derby alone against seven of the city's drivers. --kind=, --times=
func h_derby() -> void:
	await roam_with({}, 5000)
	calm(900.0)
	var d := Derby.me
	p.place(Derby.at(Derby.DESK.x, Derby.DESK.z + 0.6, 0.3), 0.0)
	main.session.city.stream(p.global_position)
	await secs(4.0)
	for no in int(Settings.user_args.get("times", "2")):
		var cash := Save.cash
		await secs(0.5)
		check("the desk: '%s'" % p.prompt, p.prompt.begins_with("Demolition derby"))
		var kind: String = Settings.user_args.get("kind", ["", "citybus", "econo", "tow"][no % 4])
		d._sign(kind)
		await until(func() -> bool: return Derby.riding(p), 8.0)
		check("I sit in one: %s" % p.car, Derby.riding(p))
		if not Derby.riding(p):
			return
		var v := p.car
		await until(func() -> bool: return d.now() > d.until, 8.0)
		check("eight on the mud: %s" % ", ".join(d.list.map(func(e: Dictionary) -> String: return e.kind)), range(8).all(func(i: int) -> bool: return d.car(i) != null and Derby.in_mud(d.car(i).global_position)))
		await snap("derby_%d" % no)
		var a := DerbyDriver.new()
		add_child(a)
		a.set_physics_process(false)
		a.v = v
		var t := 0.0
		var outside := 0
		var i0 := d.mine()
		while d.phase == "run" and t < 200.0:
			await get_tree().physics_frame
			t += 1.0 / 60.0
			if is_instance_valid(v) and p.car == v and not d.list[i0].out:
				a._physics_process(1.0 / 60.0)
				_axis("gas", "brake", v.throttle - v.brake)
				_axis("left", "right", v.steer)
			else:
				release()
			for i in 8:
				if d.car(i) and not Derby.in_mud(d.car(i).global_position):
					outside += 1
			if int(t * 60.0) == 600:
				await snap("derby_%d_mid" % no)
		release()
		a.queue_free()
		var l := d.list.duplicate(true)
		l.sort_custom(func(x: Dictionary, y: Dictionary) -> bool: return x.place < y.place)
		check("over after %.0f s: %s" % [t, ", ".join(l.map(func(e: Dictionary) -> String: return "%d %s %s%s %s" % [e.place, e.name, e.kind, " +%d" % e.hits if e.hits else "", e.get("why", "")]))], d.phase == "over")
		check("nobody left the mud: %d, health %.0f, wanted %d" % [outside, p.hp, Game.wanted], outside < 30 and p.hp > 90.0 and Game.wanted == 0)
		await until(func() -> bool: return d.phase == "", 14.0)
		await secs(0.4)
		check("on foot by the desk (%s, %.1f m off), %d cars left, $%d" % [p.car, p.global_position.distance_to(Derby.at(Derby.DESK.x, Derby.DESK.z)), main.session.traffic.cars.filter(func(q: Variant) -> bool: return is_instance_valid(q) and q.has_meta("derby")).size(), Save.cash - cash], p.car == null and not Derby.in_mud(p.global_position) and main.session.traffic.cars.filter(func(q: Variant) -> bool: return is_instance_valid(q) and q.has_meta("derby")).is_empty())


## Is there ground everywhere? All over the city on the save that is given, as fast as a car: rays down round the player every step, and
## whoever and whatever sinks, or walks in the road where nobody crosses. --what=drive|jump|under
func h_ground() -> void:
	Save.fetch()
	await _free_roam()
	print("     tunnel %s, bridges %s" % [Tunnel.built(), Bridges.built()])
	var kind := str(Settings.user_args.get("what", "drive"))
	var space := p.get_world_3d().direct_space_state
	var holes := {}
	var sunk := {}
	var road := {}
	var seen := {"n": 0, "low": 0.0}
	var look := func(tag: String) -> void:
		seen.n += 1
		var o := p.global_position
		if o.y < -0.8:
			return
		seen.low = minf(seen.low, o.y)
		for i in 60:
			var q := Vector3(o.x + randf_range(-26, 26), 0, o.z + randf_range(-26, 26))
			if absf(q.x) > City.EX or absf(q.z) > City.EZ:
				continue
			var stair := false
			for j in Under.STATIONS.size():
				stair = stair or (not Under.STATIONS[j].get("dead", false) and Under.hole(j).grow(0.4).has_point(Vector2(q.x, q.z)))
			if stair or Tunnel.HOLE.grow(0.3).has_point(Vector2(q.x, q.z)):
				continue
			var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(q + Vector3.UP * 1.0, q + Vector3.DOWN * 3.0, 1))
			if hit.is_empty() or hit.position.y < -0.3:
				var key := "%s cell %s local %s" % [tag, City.cell_of(q), ((q - City.cell_pos(City.cell_of(q))) / 8.0).round() * 8.0]
				holes[key] = int(holes.get(key, 0)) + 1
		for n: Variant in main.session.crowd.npcs:
			if not is_instance_valid(n) or n.state == Npc.S.DRIVE:
				continue
			var a: Vector3 = n.lying_at() if n.state == Npc.S.DOWN else n.global_position
			if a.y < -0.4 and not Under.holds(a):
				sunk["%s %s state %d" % [tag, n.role, n.state]] = a.snapped(Vector3.ONE * 0.1)
			elif a.y < 1.0 and a.y > -0.4 and n.state in [Npc.S.WALK, Npc.S.WAIT] and n.role != "cop": # an officer at a checkpoint belongs there
				var l := a - City.cell_pos(City.cell_of(a))
				if (absf(l.x) > 60.6 and absf(l.z) < 26.0) or (absf(l.z) > 34.6 and absf(l.x) < 52.0):
					road["%s id %d state %d meta %s" % [n.role, n.get_instance_id() % 10000, n.state, n.get_meta_list()]] = l.snapped(Vector3.ONE * 0.1)
		for v: Variant in main.session.traffic.cars:
			if is_instance_valid(v) and v.global_position.y < -0.6 and not Under.holds(v.global_position) and not Harbor.wet(v.global_position):
				sunk["%s %s" % [tag, v.spec.name]] = v.global_position.snapped(Vector3.ONE * 0.1)
	if kind == "drive": # along the streets, 20 m a second
		var at := Vector3(City.CX, 0.3, City.CZ)
		var way := Vector3(1, 0, 0)
		for i in 1500:
			at += way * 0.66
			if absf(at.x - City.avenue_x(at.x)) < 0.34 and absf(at.z - City.street_z(at.z)) < 0.34:
				at = Vector3(City.avenue_x(at.x), 0.3, City.street_z(at.z))
				way = [way, way.cross(Vector3.UP), Vector3.UP.cross(way)].pick_random()
				if absf(at.x + way.x * 132.0) > City.EX + 1.0 or absf(at.z + way.z * 80.0) > City.EZ + 1.0:
					way = -way
				at += way * 0.7
			p.global_position = at
			await get_tree().physics_frame
			await get_tree().physics_frame
			look.call("drive")
	elif kind == "jump": # all at once, the way somebody is put somewhere
		for i in 90:
			p.place(main.session.crowd.npos(Vector3i(randi_range(-City.EDGE, City.EDGE), randi_range(-City.EDGE, City.EDGE), randi() % 4)) + Vector3.UP * 0.1, 0.0)
			for j in 8:
				await secs(0.08)
				look.call("jump%d" % j)
	else: # down and up again at each station
		for no in [0, 1, 2, 3, 4]:
			await sub_at(no, Vector3(6.6, UnderBuild.P + 0.1, 4.0))
			await secs(2.0)
			var to: int = [1, 2, 3, 4, 0][no]
			await sub_at(to, Vector3(6.6, UnderBuild.P + 0.1, 4.0))
			await secs(1.0)
			p.place(Under.spot(to, Vector3(-26.0, 0.3, 8.05)), 0.0)
			for j in 60:
				await secs(0.1)
				look.call("up%d" % to)
	print("     %d looks, the player's lowest %.2f" % [seen.n, seen.low])
	for d: Array in [["no ground", holes], ["sunk", sunk], ["in the road", road]]:
		var ks: Array = d[1].keys()
		check("%s: %d" % [d[0], ks.size()], ks.is_empty())
		for q: String in ks.slice(0, 14):
			print("       %s: %s" % [q, d[1][q]])


## People who have ended up in the road get off it, and those on the pavement stay there.
func h_kerb() -> void:
	await roam_with()
	calm(900.0)
	main.session.mission.set_physics_process(false)
	var crowd: Crowd = main.session.crowd
	var on := func(a: Vector3) -> bool:
		var l := a - City.cell_pos(City.cell_of(a))
		return absf(l.x) > 60.3 or absf(l.z) > 34.3
	crowd.set_process(false)
	for q: Array in [["walking off", Npc.S.WALK], ["frightened", Npc.S.FLEE], ["a witness", Npc.S.REPORT]]:
		p.place(City.cell_pos(Vector2i(2, 1)) + Vector3(20.0, 0.2, 31.0), 0.0)
		var them: Array[Npc] = []
		for i in 12:
			var at := City.cell_pos(Vector2i(2, 1)) + (Vector3(-42.0 + i * 7.0, 0.1, 37.0 + (i % 4) * 2.0) if i < 8 else Vector3(63.0 + (i % 3) * 2.0, 0.1, -20.0 + (i - 8) * 11.0))
			var n := crowd.spawn_at(Crowd.LOOKS[i], "ped", at)
			them.append(n)
			n.state = Npc.S.FLEE if q[1] != Npc.S.WALK else Npc.S.WALK
			n.timer = 2.0
			n.keep = true
			if q[1] == Npc.S.REPORT:
				n.reported_heat = 0.01
			if n.state == Npc.S.WALK:
				crowd.nearest_goal(n)
		var long := 0.0
		var phoned := 0
		var each := {}
		for i in 180:
			await secs(0.1)
			for n in them:
				if is_instance_valid(n) and n.state != Npc.S.DOWN and on.call(n.global_position) and not crowd._is_crossing(n.node_from, n.node_to):
					each[n] = float(each.get(n, 0.0)) + 0.1
					phoned += int(n.state == Npc.S.REPORT)
		for n in them:
			long = maxf(long, float(each.get(n, 0.0)))
		check("%s: %d of 12 were in the road, the longest for %.1f s, on the phone there %.1f s" % [q[0], each.size(), long, phoned * 0.1], long < 9.0 and phoned == 0)
		for n in them:
			if is_instance_valid(n):
				crowd.npcs.erase(n)
				n.queue_free()
		await secs(0.2)
	crowd.set_process(true)
	var strays := 0
	var looks := 0
	for k: Vector2i in [Vector2i(2, 1), Vector2i(-3, 2), Vector2i(1, -4)]:
		p.place(City.cell_pos(k) + Vector3(20.0, 0.2, 31.5), 0.0)
		for i in 40:
			await secs(0.5)
			for n: Variant in crowd.npcs:
				if is_instance_valid(n) and n.role == "ped" and n.state == Npc.S.WALK and not n.keep:
					looks += 1
					strays += int(on.call(n.global_position) and not crowd._is_crossing(n.node_from, n.node_to))
	check("out for a walk: %d of %d looks in the road" % [strays, looks], looks > 100 and strays <= looks / 200)
