extends "res://scripts/dev/autoplay.gd"
## Test tool: two to four copies of the game on one PC, playing together through the real input actions.
## --lan=host or --lan=join, --part=<what>, --slow=<ms each way> --jitter= --loss=<share>
var net: Net
var marks := {}
var log_: FileAccess
var bad := 0
var good := 0
var host_ := false
var part := ""
var began := 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	main = get_parent()
	pre = Settings.user_args.get("out", "shots/tmp/lan")
	host_ = Settings.user_args.lan == "host"
	part = Settings.user_args.get("part", "meet")
	seed(11 if host_ else hash(Settings.user_args.get("who", "Joey")))
	began = Time.get_ticks_msec()
	Game.notice.connect(func(t: String) -> void: print("     - ", t))
	Save.fetch()
	Save.reached = 41
	Save.cash = 20000
	Settings.lan_name = "Hosty" if host_ else str(Settings.user_args.get("who", "Joey"))
	Settings.lan_color = 0 if host_ else 1
	setup_save()
	var port := int(Settings.user_args.get("port", str(Net.PORT)))
	if host_:
		check("hosting", await main.lobby.host("Test", Settings.user_args.get("pw", ""), port) == "")
	else:
		await get_tree().create_timer(0.3).timeout
		Save.cash = 7
		if part == "door":
			await _knock(port)
		while net == null or main.session == null:
			await main.lobby.join(str(Settings.user_args.get("to", "127.0.0.1")), port, Settings.user_args.get("pw", ""))
			if main.lobby.net and main.lobby.net.ledger:
				break
			await get_tree().create_timer(0.5).timeout
			if (Time.get_ticks_msec() - began) > 60000:
				break
		check("the host answers", main.lobby.net != null)
	if main.lobby.net == null:
		get_tree().quit()
		return
	await _ready_()
	log_ = FileAccess.open("res://.cache/lan_%s_%s.csv" % [Settings.user_args.get("tag", part), Settings.user_args.get("who", Settings.user_args.lan)], FileAccess.WRITE)
	if part != "fps" and not (part == "late" and host_):
		await until(func() -> bool: return other() != null and not other().buf.is_empty(), 20.0, "somebody else is there")
	if Settings.user_args.has("pics"):
		_pics(float(Settings.user_args.pics))
	await call("l_" + part)
	if not is_instance_valid(net):
		print("LAN %s %s: %d ok, %d BAD, finished" % [part, Settings.user_args.lan, good, bad])
		get_tree().quit()
		return
	var s := net.share.stats
	var err: Array = s.err
	err.sort()
	var secs_ := (Time.get_ticks_msec() - began) / 1000.0
	print("  numbers: given %d, asked %d, got %d, refused %d, clash %d, jumps %d (%.1f m); follow error half %.2f m, 95%% %.2f m, worst %.2f m; %.0f kbit/s out, rtt %.0f ms" % [s.give, s.want, s.own, s.no, s.clash, s.jumps, s.jump, err[err.size() / 2] if err.size() else 0.0, err[err.size() * 95 / 100] if err.size() else 0.0, err[-1] if err.size() else 0.0, net.out_bytes * 8.0 / 1000.0 / maxf(1.0, secs_), net.rtt.values()[0] if net.rtt.size() else 0.0])
	for k: String in did:
		print("  did %s: %d" % [k, did[k]])
	print("LAN %s %s: %d ok, %d BAD, finished" % [part, Settings.user_args.lan, good, bad])
	if is_instance_valid(net):
		await mark("end")
	await get_tree().create_timer(1.0).timeout
	get_tree().quit()


## Every so many seconds two pictures: the friend from outside, and what I see.
func _pics(every: float) -> void:
	for i in 14:
		await secs(every)
		if not is_instance_valid(net) or other() == null:
			return
		var to := other().where() + Vector3.UP
		if to.distance_to(p.where()) < 60.0:
			look_from(to + Vector3(3.4, 1.3, 3.0) * (2.2 if other().car else 1.0), to, 60.0)
			await secs(0.25)
			await snap("him%d" % i)
			p.cam.make_current()
		await secs(0.2)
		await snap("me%d" % i)


func _knobs() -> void:
	if main.lobby.net == null or main.lobby.net == net:
		return
	net = main.lobby.net
	net.slow_ms = float(Settings.user_args.get("slow", "0"))
	net.jitter_ms = float(Settings.user_args.get("jitter", "0"))
	net.loss = float(Settings.user_args.get("loss", "0"))
	net.told.connect(func(_f: int, w: String, a: Array) -> void:
		if w == "mark":
			marks[a[0]] = a[1])
	net.lost.connect(func(w: String) -> void: print("  LOST ", w))


func _process(dt: float) -> void:
	super(dt)
	if main:
		_knobs()


## A garage with something in it, for the scenes that need one.
func setup_save() -> void:
	if part not in ["book", "yard", "grab", "house", "loose", "down", "ride", "law", "raid", "dog", "books", "bosses", "strip", "break", "upgrades", "far"]:
		return
	if part == "far":
		for i in 5:
			Save.garage.append({"kind": ["sedan", "wedge", "sports", "luxury", "turbo"][i], "color": Color(0.1 * i, 0.2, 0.3), "opts": {"seed": 40 + i}, "hp": 90.4 - i})
		Save.yard.append({"kind": "wagon", "color": Color(0.3, 0.2, 0.1), "opts": {"seed": 77}, "hp": 61.3, "at": Vector3(17.0, 0.0, -17.0), "yaw": 0.0})
	var d := Hideout.data()
	d.own = true
	d.fix = {"cots": 1, "locks": 1, "lights": 2, "armory": 1}
	d.safe = 1000
	if part == "upgrades":
		d.fix = {"hand": 1, "computer": 1, "lights": 2}
		Save.cash = 40000
	if part == "strip":
		d.guests.append(_person(900, "Ann Lee", Guests.CHAIR))
	if part == "bosses":
		d.fix.hand = 1
	if part == "house" or part == "break":
		d.fix.hand = 1
		d.food = 6
		for i in 3:
			d.guests.append(_person(900 + i, ["Ann Lee", "Bo Marsh", "Cy Dunn"][i], i))


func _ready_() -> void:
	p = main.session.player
	await secs(1.0)
	main.session.mission.word.crew_cd = 1e9


func check(what: String, ok: bool) -> void:
	print("  %s %s" % ["ok  " if ok else "BAD ", what])
	good += int(ok)
	bad += int(not ok)


func other() -> Nick:
	return net.nicks.values()[0] if not net.nicks.is_empty() else null


func until(f: Callable, limit: float, what: String) -> bool:
	var t := 0.0
	while t < limit and not f.call():
		await get_tree().physics_frame
		t += 1.0 / 60.0
	if what != "":
		check("%s (%.1f s)" % [what, t], t < limit)
	return t < limit


## Tells the other one how far this one is.
func mark(m: String, v: Variant = true) -> void:
	net.tell(0, "mark", [m, v])


func wait_for(m: String, limit := 25.0) -> bool:
	return await until(func() -> bool: return marks.has(m), limit, "" if marks.has(m) else "heard: " + m)


func _physics_process(_dt: float) -> void:
	if log_ == null or not is_instance_valid(p) or not is_instance_valid(net) or main.session == null or other() == null or not is_instance_valid(other()):
		return
	var o := other()
	var a := p.where()
	var b := o.where()
	for n: Variant in main.session.traffic.cars: # traffic that happens to come by is not what these scenes are about
		if is_instance_valid(n) and n.ai is TrafficDriver and part in ["tow", "carry"] and n.global_position.distance_to(a) < 45.0:
			main.session.traffic.remove(n)
	log_.store_line("%.4f,%.3f,%.3f,%.3f,%.3f,%.3f,%.3f,%d,%d" % [Time.get_unix_time_from_system(), a.x, a.y, a.z, b.x, b.y, b.z, int(p.car != null), int(o.car != null)])


func press(a: String, t: float) -> void:
	Input.action_press(a)
	await secs(t)
	Input.action_release(a)
	await secs(0.1)


func own_truck() -> Vehicle:
	return net.share.vehicle(Share.OWN)


# ---------------------------------------------------------------- Part 1

func l_meet() -> void:
	var tr: Traffic = main.session.traffic
	if host_:
		p.place(Vector3(27.0, 0.15, -44.5), 0.0)
		await secs(2.0)
		var cars := {}
		for v in tr.cars:
			if v.has_meta("spot") and not v.has_meta("ent"):
				cars[Share.spot_id(v.get_meta("spot")[0], v.get_meta("spot")[1]) if v.get_meta("spot") is Array else Share.bike_id(v.get_meta("spot"))] = [v.kind, v.global_position]
		mark("parked", cars)
		mark("there")
		await wait_for("near")
		check("sees him walk up: %.1f m off" % other().where().distance_to(p.global_position), other().where().distance_to(p.global_position) < 9.0)
		await secs(1.0)
		mark("people", _people())
		# in at the wheel
		var v: Vehicle = own_truck() if own_truck() else tr.cars.filter(func(c: Vehicle) -> bool: return c.kind == "crewcab" and c.has_meta("mine"))[0]
		p.place(v.door_pos(-1.0), 0.0)
		face(v.global_position)
		await secs(0.3)
		await tap("interact")
		await secs(1.0)
		check("at the wheel", p.car == v)
		mark("wheel")
		await wait_for("aboard")
		var seated := await until(func() -> bool: return other().car == v and other().seat > 0, 5.0, "he sits beside me")
		await drive_to(Vector3(66.0, 0, 30.0), 24.0, 14.0)
		await press("handbrake", 1.5)
		mark("stopped", v.global_position)
		await wait_for("out")
		await secs(0.5)
		check("he is out again", other().car == null)
	else:
		await wait_for("there")
		p.place(Vector3(2.0, 0.15, -44.5), 0.0)
		await secs(2.5)
		var same := 0
		var off := 0
		for v in tr.cars:
			if v.has_meta("spot") and not v.has_meta("ent"):
				var id := Share.spot_id(v.get_meta("spot")[0], v.get_meta("spot")[1]) if v.get_meta("spot") is Array else Share.bike_id(v.get_meta("spot"))
				if marks.parked.has(id):
					if marks.parked[id][0] == v.kind and marks.parked[id][1].distance_to(v.global_position) < 0.3:
						same += 1
					else:
						off += 1
						if off < 5: print("     other car: ", v.kind, " ", v.global_position, " there ", marks.parked[id], " ", v.get_meta("spot"), " drawn ", net.parked(v.get_meta("spot")[0], v.get_meta("spot")[1], _r(tr, v.get_meta("spot")), 99.0))
		check("the same cars are parked: %d alike, %d not" % [same, off], same > 15 and off == 0)
		await walk_to(Vector3(20.5, 0, -44.5), 12.0, 1.0, true)
		mark("near")
		await wait_for("people")
		var mine := _people()
		var both := 0
		for id: int in marks.people:
			if mine.has(id) and mine[id].distance_to(marks.people[id]) < 1.5:
				both += 1
		check("the same people about: %d of %d there, %d here" % [both, marks.people.size(), mine.size()], both >= marks.people.size() * 0.8)
		await wait_for("wheel")
		var v := own_truck()
		check("knows the truck", v != null)
		await until(func() -> bool: return v.driver is Nick, 3.0, "sees him at the wheel")
		p.place(v.door_pos(1.0), 0.0)
		face(v.global_position)
		await secs(0.4)
		check("may ride along: '%s'" % p.prompt, p.prompt == "Ride along")
		await tap("interact")
		await secs(0.5)
		check("in the seat", p.car == v and p.rides == 1)
		mark("aboard")
		var worst := 0.0
		var was := v.global_position
		var far := 0.0
		while not marks.has("stopped"):
			await get_tree().physics_frame
			var step := v.global_position.distance_to(was)
			far += step
			worst = maxf(worst, step * 60.0 - 14.0 * 1.35)
			was = v.global_position
		check("driven %.0f m, fastest step %.1f m/s over the speed limit" % [far, worst], far > 60.0 and worst < 4.0)
		await secs(1.0)
		check("stopped where he did: %.2f m off" % v.global_position.distance_to(marks.stopped), v.global_position.distance_to(marks.stopped) < 0.25)
		await tap("interact")
		await secs(0.5)
		check("out", p.car == null)
		mark("out")
	await secs(1.0)


## He sits in a car; I put it on my hook with him in it, pull it along, and let it down. Then he drives off.
func l_tow() -> void:
	var tr: Traffic = main.session.traffic
	var at := Vector3(20.0, 0.05, -38.0)
	if host_:
		await until(func() -> bool: return net.share.ents.has(Share.TOW), 5.0, "")
		tr.tow.global_transform = Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(8.0, 0.1, -38.0)) # nose to the west
		tr.tow.reset_physics_interpolation()
		p.place(tr.tow.door_pos(-1.0), 0.0)
		face(tr.tow.global_position)
		await secs(0.5)
		await tap("interact")
		await secs(1.0)
		check("in the tow truck", p.car == tr.tow)
		mark("ready")
		await wait_for("sitting")
		var his := other().car
		check("he sits in a car behind me: %s" % (his.kind if his else "-"), his != null and his.ghost)
		if his == null:
			return
		await until(func() -> bool: return p.prompt == "Hook it up", 4.0, "may hook it up with him in it")
		await tap("shove")
		await until(func() -> bool: return tr.tow.hitch.state == TowHitch.S.HELD, 9.0, "it hangs on the hook")
		check("the car is mine to work out now", not his.ghost and his.driver is Nick)
		mark("hooked")
		await secs(0.5)
		await drive_to(Vector3(-64.0, 0, -20.0), 16.0, 11.0)
		await press("handbrake", 1.5)
		check("still on it", tr.tow.hitch.load == his)
		mark("drop")
		await until(func() -> bool: return p.prompt == "Drop the car", 3.0, "")
		await tap("shove")
		await until(func() -> bool: return his.ghost, 5.0, "let down, and it is his again")
		mark("dropped")
		var from := his.global_position
		await wait_for("drove")
		await secs(0.3)
		check("he drove away by himself: %.0f m" % his.global_position.distance_to(from), his.global_position.distance_to(from) > 8.0)
	else:
		await wait_for("ready")
		await secs(1.0)
		var v := tr.spawn("sedan", Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(14.6, 0.1, -38.0)), Color(0.1, 0.02, 0.02))
		v.locked = false
		v.stolen = true
		p.place(v.door_pos(-1.0), 0.0)
		await secs(0.4)
		face(v.global_position)
		await secs(0.2)
		await tap("interact")
		await secs(1.0)
		check("sitting in it", p.car == v and p.rides == -1)
		mark("sitting")
		await wait_for("hooked")
		check("hangs behind him, and I still sit in it", p.car == v and p.rides == 0 and v.ghost and v.hitched)
		var was := v.global_position
		var far := 0.0
		var worst := 0.0
		var apart := 0.0
		while not marks.has("drop"):
			await get_tree().physics_frame
			var step := v.global_position.distance_to(was)
			was = v.global_position
			far += step
			worst = maxf(worst, step * 60.0)
			apart = maxf(apart, absf(v.global_position.distance_to(tr.tow.global_position) - (float(v.d.length) + float(tr.tow.d.length)) * 0.5))
		check("pulled %.0f m, never faster than %.1f m/s, never more than %.1f m off the truck" % [far, worst, apart], far > 40.0 and worst < 16.0 and apart < 1.6)
		await wait_for("dropped")
		await until(func() -> bool: return p.rides == -1 and v.is_player and not v.ghost, 3.0, "mine again, at the wheel")
		await press("gas", 3.0)
		mark("drove")
		await secs(0.5)


## I carry somebody to the bed of his truck; he drives off with them.
func l_carry() -> void:
	var tr: Traffic = main.session.traffic
	if host_:
		await until(func() -> bool: return own_truck() != null, 5.0, "")
		var v := own_truck()
		v.global_transform = Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(24.0, 0.1, -38.0))
		v.reset_physics_interpolation()
		p.place(v.door_pos(-1.0), 0.0)
		face(v.global_position)
		await secs(0.5)
		await tap("interact")
		await secs(0.8)
		mark("ready")
		await wait_for("picked")
		var e: Ent = net.share.ents.get(marks.picked)
		check("knows who he picked up", e != null)
		if e == null:
			return
		var n: Npc = e.node
		await secs(1.2)
		var hip := n.lying_at()
		check("they hang over his shoulder: %.2f m from him" % (hip - other().at).length(), (hip - other().at).length() < 2.2 and hip.y - other().at.y > 0.9)
		await wait_for("loaded")
		await secs(0.4)
		var l := v.to_local(n.lying_at())
		check("they lie in my bed: %s" % l.snappedf(0.01), n.lies_in == v and l.z > 0.5 and l.y > 0.4)
		await drive_to(Vector3(64.0, 0, -30.0), 14.0, 12.0)
		await press("handbrake", 1.2)
		var l2 := v.to_local(n.lying_at())
		check("and still lie there after a drive: %.2f m moved, in %s, ghost %s, state %d, frame %s" % [l.distance_to(l2), n.lies_in, n.ghost, n.state, n.human.pose.frame], l.distance_to(l2) < 0.12)
		mark("driven", l2)
	else:
		await wait_for("ready")
		var v: Vehicle = null
		await until(func() -> bool: return own_truck() != null and own_truck().driver is Nick, 5.0, "he sits in his truck")
		v = own_truck()
		var tail := v.to_global(Vector3(0, 0, float(v.d.length) * 0.5 + 3.0))
		p.place(tail + Vector3(0, 0.1, 0), 0.0)
		var n: Npc = main.session.crowd.spawn_at(["denim", {}], "ped", tail + Vector3(1.0, 0.1, 0.3))
		n.state = Npc.S.WAIT
		n.timer = 1e9
		await secs(0.5)
		n._knock_out(Vector3.ZERO, Vector3.ZERO, "Spine2")
		await secs(2.0)
		face(n.lying_at(), -0.8)
		await secs(0.3)
		print("     prompt '", p.prompt, "'")
		await tap("interact")
		await until(func() -> bool: return p.haul.who == n, 4.0, "over the shoulder")
		var e := net.share.ent(n)
		mark("picked", e.id if e else 0)
		await secs(1.8)
		face(v.global_position, -0.3)
		await walk_to(v.to_global(Vector3(0, 0, float(v.d.length) * 0.5)), 5.0, 1.0)
		face(v.global_position, -0.3)
		await until(func() -> bool: return p.prompt.contains("bed") or p.prompt.contains("truck"), 3.0, "")
		print("     prompt '", p.prompt, "'")
		await press("interact", 0.3)
		await secs(1.5)
		check("laid in his truck", n.lies_in == v)
		mark("loaded")
		await wait_for("driven")
		await secs(0.5)
		check("rides along with him: %.2f m from where he sees them" % v.to_local(n.lying_at()).distance_to(marks.driven), v.to_local(n.lying_at()).distance_to(marks.driven) < 0.15)


## Off to opposite ends of the city, and back.
func l_part() -> void:
	var tr: Traffic = main.session.traffic
	var s := 1.0 if host_ else -1.0
	p.place(Vector3(20.0 * s, 0.15, -44.5), 0.0)
	await secs(3.0)
	var v := tr.spawn("sports", Transform3D(Basis(Vector3.UP, -PI * 0.5 * s), Vector3(20.0 * s, 0.1, -38.0 + s * 1.8)), Color(0.02, 0.05, 0.12))
	v.locked = false
	v.stolen = true
	v.keep = true
	p.place(v.door_pos(-1.0), 0.0)
	await secs(0.4)
	face(v.global_position)
	await secs(0.2)
	await tap("interact")
	await secs(0.8)
	check("at the wheel", p.car == v)
	await drive_to(Vector3(330.0 * s, 0, -38.0), 26.0, 24.0)
	mark("far")
	await wait_for("far")
	await secs(4.0)
	var gap := p.where().distance_to(other().where())
	var theirs := 0
	var alone := 0
	for e: Ent in net.share.ents.values():
		if e.owner != net.id and is_instance_valid(e.node) and e.node.global_position.distance_to(other().where()) < 240.0 and e.node.global_position.distance_to(p.where()) > 260.0:
			theirs += 1
	for c in tr.cars:
		if c.ai is TrafficDriver:
			alone += 1
	check("%.0f m apart, with traffic of my own: %d cars" % [gap, alone], gap > 300.0 and alone >= 3)
	print("     of his things still kept here: ", theirs)
	check("streets of my own: %d people" % main.session.crowd.npcs.size(), Share.leads() and main.session.crowd.npcs.size() > 6)
	mark("back")
	await wait_for("back")
	await drive_to(Vector3(12.0 * s, 0, -38.0), 26.0, 24.0)
	await press("handbrake", 1.5)
	mark("home")
	await wait_for("home")
	await secs(1.5)
	mark("list", _all())
	await wait_for("list")
	var mine := _all()
	var same := 0
	var lost := 0
	for id: int in marks.list:
		if mine.has(id):
			same += int(mine[id][0].distance_to(marks.list[id][0]) < 4.0)
			if mine[id][1] == marks.list[id][1] and mine[id][0].distance_to(marks.list[id][0]) > 4.0:
				print("     same owner, other place: ", mine[id], marks.list[id])
		else:
			lost += 1
	check("together again: %d the same, %d only there, %d here" % [same, lost, mine.size()], same >= marks.list.size() - 4)
	var twice := 0
	var cars := tr.cars.filter(func(c: Variant) -> bool: return is_instance_valid(c))
	for i in cars.size():
		for j in i:
			if cars[i].global_position.distance_to(cars[j].global_position) < 1.0 and cars[i].get("aboard") == null:
				twice += 1
				print("     twice: ", cars[i].kind, cars[j].kind, cars[i].global_position)
	check("no car stands in another: %d" % twice, twice == 0)


func _all() -> Dictionary:
	var d := {}
	for e: Ent in net.share.ents.values():
		if is_instance_valid(e.node) and net.share._at(e).distance_to(p.where()) < 90.0 and net.share._at(e).distance_to(other().where()) < 90.0:
			d[e.id] = [net.share._at(e), e.owner]
	return d


func _people() -> Dictionary:
	var d := {}
	for e: Ent in net.share.ents.values():
		if not e.car and is_instance_valid(e.node) and e.node.global_position.distance_to(p.global_position) < 80.0:
			d[e.id] = e.node.global_position
	return d


func _r(tr: Traffic, s: Array) -> RandomNumberGenerator:
	var r := RandomNumberGenerator.new()
	r.seed = hash(s[0]) + int(s[1]) * 7919 + tr.salt
	r.randf()
	return r


# ---------------------------------------------------------------- Part 2

var heard: Array = []


## Everything that can go wrong at the door, before the right way in.
func _knock(port: int) -> void:
	var l: Lobby = main.lobby
	l.news.connect(func(t: String) -> void: heard.append(t))
	await l.join("127.0.0.1", port, "wrong")
	await get_tree().create_timer(0.5).timeout
	check("wrong password: '%s'" % heard[-1], "password" in heard[-1] and main.session == null)
	var v: Variant = ProjectSettings.get_setting("application/config/version")
	ProjectSettings.set_setting("application/config/version", "4.1.0")
	await l.join("127.0.0.1", port, "yes")
	await get_tree().create_timer(0.5).timeout
	ProjectSettings.set_setting("application/config/version", v)
	check("another version: '%s'" % heard[-1], "4.1.0" in heard[-1] and str(v) in heard[-1] and main.session == null)
	await l.join("127.0.0.1", port + 77, "yes")
	check("nobody there: '%s'" % heard[-1], "firewall" in heard[-1] and main.session == null)
	await l.join("not an address", port, "yes")
	check("not an address: '%s'" % heard[-1], main.session == null and heard[-1] != "")
	check("my own save is untouched: $%d, guest %s" % [Save.cash, Save.guest], Save.cash == 7 and not Save.guest)


## What the title says about how it ended.
func said_why() -> String:
	return " ".join(main.menus.find_children("*", "Label", true, false).map(func(l: Label) -> String: return l.text)) + main.lobby.why


func l_door() -> void:
	if host_:
		await wait_for("in")
		var who: int = other().id
		await secs(0.5)
		net.kick(who)
		await until(func() -> bool: return net.nicks.is_empty(), 4.0, "taken out")
		check("my game goes on", main.session != null and Game.mode == Game.Mode.PLAY)
	else:
		check("the right password lets me in", main.session != null and Save.guest and Save.cash == 20000)
		mark("in")
		await until(func() -> bool: return main.lobby.net == null and Game.mode == Game.Mode.TITLE, 8.0, "back at the title")
		check("and told why: '%s'" % said_why(), "taken you out" in said_why())
		check("with my own save: $%d" % Save.cash, Save.cash != 20000 and not Save.guest)


## Both at the same moment, as near as clocks allow.
func together(name_: String) -> void:
	mark(name_)
	await wait_for(name_)


func l_book() -> void:
	var said: Array = []
	Game.notice.connect(func(t: String) -> void: said.append(t))
	await secs(1.0)
	if host_:
		Save.cash = 500
		Save.yard.append({"kind": "sedan", "id": 777, "at": Vector3(30, 0, -20)})
		Hideout.data().guests.append(_person(901, "Test", 1))
	await until(func() -> bool: return Save.cash == 500 and Save.yard.any(func(e: Dictionary) -> bool: return e.get("id", 0) == 777), 4.0, "the same money and the same yard")
	await together("a")
	if Save.cash >= 400:
		Save.earn(-400)
	await secs(1.5)
	check("the last $500, both wanted $400: $%d left" % Save.cash, Save.cash == 100)
	await together("b")
	var mine: Array = Save.yard.filter(func(e: Dictionary) -> bool: return e.get("id", 0) == 777)
	if not mine.is_empty():
		Save.yard.erase(mine[0])
		Save.earn(1000)
	await secs(1.5)
	check("one car, sold by both: $%d" % Save.cash, Save.cash == 1100 and not Save.yard.any(func(e: Dictionary) -> bool: return e.get("id", 0) == 777))
	await together("c")
	var g: Dictionary = Hideout.data().guests.filter(func(e: Dictionary) -> bool: return e.id == 901)[0]
	if host_:
		g.fed = 1.0
	else:
		g.mood = 0.9
	await secs(1.5)
	g = Hideout.data().guests.filter(func(e: Dictionary) -> bool: return e.id == 901)[0]
	check("fed by one, cheered up by the other: %.2f %.2f" % [g.fed, g.mood], absf(g.fed - 1.0) < 0.02 and is_equal_approx(g.mood, 0.9))
	# a lot of money
	if host_:
		Save.earn(19000)
	await secs(1.0)
	await together("d")
	if host_:
		await until(func() -> bool: return Ask.me.words() != "", 5.0, "asked: '%s'" % Ask.me.words())
		await tap("yes")
		await wait_for("spent")
		await until(func() -> bool: return Ask.me.words() != "", 5.0, "asked again")
		await tap("no")
		await wait_for("not spent")
	else:
		var before := Save.cash
		Save.earn(-7000)
		await secs(1.5)
		check("$7,000 without asking isn't spent: '%s'" % (said[-1] if not said.is_empty() else ""), Save.cash == before)
		var at_once := Ask.first(7000, "spend $7,000 on a test", func() -> void: Save.earn(-7000))
		check("asks first", not at_once and Save.cash == before)
		await until(func() -> bool: return Save.cash == before - 7000, 6.0, "he said yes, and it is spent")
		await secs(1.0)
		check("and it stays spent: $%d" % Save.cash, Save.cash == before - 7000)
		mark("spent")
		Ask.first(7000, "do it again", func() -> void: Save.earn(-7000))
		await until(func() -> bool: return said[-1] == "The host said no", 6.0, "he said no")
		check("nothing spent", Save.cash == before - 7000)
		mark("not spent")
	# many small ones at once
	await together("e")
	for i in 60:
		Save.earn(7 if host_ else 3)
		Hideout.data().food = int(Hideout.data().get("food", 0)) + 1
		await get_tree().physics_frame
	await secs(2.0)
	mark("sum", _sum())
	await wait_for("sum")
	check("the same books on both PCs: %s" % str(marks.sum.keys().filter(func(k: String) -> bool: return marks.sum[k] != _sum()[k])), marks.sum == _sum())
	for k: String in marks.sum:
		if marks.sum[k] != _sum()[k]:
			print("     ", k, ": ", str(_sum()[k]).left(300), "  |  ", str(marks.sum[k]).left(300))


func _sum() -> Dictionary:
	var d := {}
	var s := Ledger.state()
	for k: String in s:
		if k in Ledger.CLOCKS:
			continue
		if k == "house":
			for q: String in s.house:
				if q in ["docks", "under", "hour", "trouble"]: # clocks: told once a second
					continue
				d["house." + q] = _plain(s.house[q])
		else:
			d[k] = _plain(s[k])
	return d


## The order of keys and of things in a list doesn't matter.
func _plain(v: Variant) -> String:
	if v is Dictionary:
		var l: Array = v.keys().map(func(k: Variant) -> String: return str(k) + ":" + _plain(v[k]))
		l.sort()
		return "{" + ",".join(l) + "}"
	if v is Array:
		var l: Array = v.map(func(e: Variant) -> String: return _plain(e))
		l.sort()
		return "[" + ",".join(l) + "]"
	return str(snappedf(v, 0.1)) if v is float else str(v)


## The guest goes home with somebody over his shoulder and shells in his pocket, and comes back.
func l_leave() -> void:
	if host_:
		await wait_for("picked", 40.0)
		var id_: int = marks.picked
		marks.clear()
		var e: Ent = net.share.ents.get(id_)
		check("knows who he carries", e != null and is_instance_valid(e.node))
		await until(func() -> bool: return net.nicks.is_empty(), 10.0, "he is gone")
		await secs(1.5)
		check("my game goes on", main.session != null and Game.mode == Game.Mode.PLAY)
		check("who he carried lies in the garage", e != null and is_instance_valid(e.node) and Garage.holds(e.node.lying_at()))
		if e and is_instance_valid(e.node):
			print("     at ", e.node.lying_at(), " owner ", e.owner, " tied ", e.node.tied)
		await until(func() -> bool: return other() != null and not other().buf.is_empty(), 45.0, "he is back")
		await wait_for("again")
	else:
		await secs(1.0)
		p.place(Vector3(20, 0.15, -44.5), 0.0)
		var n: Npc = main.session.crowd.spawn_at(["denim", {}], "ped", Vector3(20.0, 0.15, -45.6))
		n.state = Npc.S.WAIT
		n.timer = 1e9
		await secs(0.4)
		n._knock_out(Vector3.ZERO, Vector3.ZERO, "Spine2")
		await secs(2.0)
		n.tied = true
		p.haul.pick(n)
		await until(func() -> bool: return p.haul.who == n and p.haul.lift >= 1.0, 4.0, "over the shoulder")
		Save.house.shots = 17
		var e := net.share.ent(n)
		mark("picked", e.id if e else 0)
		await secs(1.0)
		await main.lobby.leave()
		await get_tree().create_timer(3.0).timeout
		check("at the title with my own save: $%d" % Save.cash, main.lobby.net == null and Game.mode == Game.Mode.TITLE and not Save.guest)
		await main.lobby.join("127.0.0.1", int(Settings.user_args.get("port", str(Net.PORT))), "")
		await until(func() -> bool: return main.session != null and main.lobby.net != null and main.lobby.net.ledger != null, 40.0, "back in")
		_knobs()
		p = main.session.player
		check("my shells are still there: %s" % Save.house.get("shots"), int(Save.house.get("shots", 0)) == 17)
		await until(func() -> bool: return other() != null and not other().buf.is_empty(), 10.0, "and so is he")
		mark("again")


## The host closes the game.
func l_quit() -> void:
	if host_:
		await wait_for("here")
		await secs(0.5)
		await main.lobby.leave()
		check("at the title", Game.mode == Game.Mode.TITLE and main.lobby.net == null)
	else:
		mark("here")
		await until(func() -> bool: return main.lobby.net == null and Game.mode == Game.Mode.TITLE, 12.0, "back at the title")
		check("told why: '%s'" % said_why(), "closed the game" in said_why())
		check("my own save again: $%d" % Save.cash, Save.cash != 20000 and not Save.guest)


## The host's game is gone without a word.
func l_crash() -> void:
	if host_:
		await wait_for("here")
		await secs(0.5)
		print("LAN crash host: 1 ok, 0 BAD, finished")
		OS.kill(OS.get_process_id())
	else:
		mark("here")
		await until(func() -> bool: return main.lobby.net == null and Game.mode == Game.Mode.TITLE, 40.0, "back at the title")
		check("told why: '%s'" % said_why(), "saved" in said_why())
		check("my own save again: $%d" % Save.cash, Save.cash != 20000 and not Save.guest)


func _person(id: int, name_: String, room: int) -> Dictionary:
	return {"id": id, "name": name_, "mood": 0.5, "fed": 0.5, "room": room, "told": [], "look": ["denim", {}], "voice": 1, "woman": false, "kind": "gambler", "nerve": 0.5, "money": 10, "secret": "car", "liar": false, "trust": 0.0, "nights": 0, "tired": 0, "hurt": 0.0, "paid": false, "wear": "work", "regular": -1, "inside": true}


# ---------------------------------------------------------------- the garage with two in it

func guest_no(id: int) -> Npc:
	var n: Variant = Hideout.me.guests.live.get(id)
	return n if is_instance_valid(n) else null


func l_house() -> void:
	Game.world.player.hp = 100.0
	var hall := Warehouse.at(9.0, 19.0, Warehouse.HIGH + 0.1)
	p.place(hall + Vector3(0, 0, 0.8 if host_ else -0.8), 0.0)
	await secs(3.0)
	check("three in the rooms: %d" % Hideout.me.guests.live.size(), Hideout.me.guests.live.size() == 3 and Guests.list().size() == 3)
	await together("a")
	await secs(5.0)
	var spots := {}
	for id: int in Hideout.me.guests.live:
		spots[id] = [guest_no(id).global_position, Hideout.me.guests.ways[id].do]
	mark("spots", spots)
	await wait_for("spots")
	for id: int in spots:
		check("does the same there: %s here, %s there, %.2f m apart" % [spots[id][1], marks.spots[id][1], spots[id][0].distance_to(marks.spots[id][0])], spots[id][1] == marks.spots[id][1] and spots[id][0].distance_to(marks.spots[id][0]) < 1.0)
	# one is taken out by the guest and put into another room
	if host_:
		await wait_for("moved")
		await secs(1.0)
		check("Ann is in room 6 now, and only there", Hideout.guest_in(5).get("name", "") == "Ann Lee" and guest_no(900) != null and Warehouse.cell(5).has_point(Warehouse.uv(guest_no(900).global_position)) and _count("Ann Lee") == 1)
	else:
		Hideout.me.guests.fetch(Guests.by_id(900))
		await secs(1.5)
		check("she is over my shoulder", p.haul.who != null)
		mark("carried")
		await secs(1.0)
		Hideout.me.guests.put(p.haul.who, 5)
		await secs(0.6)
		mark("moved")
	# both reach for the same one
	await together("b")
	Hideout.me.guests.fetch(Guests.by_id(901))
	await secs(2.0)
	check("only one of us has Bo: %s, and there is one of him" % (p.haul.who != null), (p.haul.who != null) == host_ and _count("Bo Marsh") == 1)
	await together("c")
	if p.haul.who:
		Hideout.me.guests.put(p.haul.who, 1)
	await secs(1.5)
	check("back in his room: %d in the rooms, %d of him" % [Guests.list().size(), _count("Bo Marsh")], Guests.list().size() == 3 and _count("Bo Marsh") == 1)
	# doors and the elevator
	await together("d")
	var door: WalkDoor = Hideout.me.w.doors.cell2
	if not host_:
		door.swing(1.0)
		await secs(0.4)
	else:
		check("he opens a door, and it opens here", await until(func() -> bool: return door.open, 2.0, ""))
	# Danny
	await together("e")
	await until(func() -> bool: return is_instance_valid(Helper.me.man), 4.0, "Danny is there")
	if host_:
		await wait_for("ordered")
		await until(func() -> bool: return Helper.busy(), 4.0, "he has an order from the other one")
		await wait_for("home", 80.0)
		await secs(1.0)
		check("Cy is gone, and paid for: $%d" % Save.cash, Save.cash > 20000 and Guests.by_id(902).is_empty())
	else:
		Helper.me.order([Guests.by_id(902)])
		mark("ordered")
		await until(func() -> bool: return Helper.busy(), 4.0, "and it shows here")
		print("     ", Helper.status())
		await until(func() -> bool: return Guests.by_id(902).is_empty() and Save.cash > 20000 and not Helper.busy(), 70.0, "he brought him down, and the money is in")
		mark("home")
	await together("f")
	# along with the guest
	if host_:
		await until(func() -> bool: return Homes.me.lent_to != 0, 10.0, "he goes with the other one")
		check("and I know with whom: '%s'" % Helper.away(), Helper.away() == "Joey")
		await until(func() -> bool: return Homes.me.lent_to == 0, 25.0, "he is back")
		await secs(1.0)
		check("with me again", is_instance_valid(Helper.me.man) and not Helper.me.man.ghost)
	else:
		await secs(1.0)
		await until(func() -> bool: return Helper.me.stage == "", 25.0, "")
		Helper.me.side.start()
		await until(func() -> bool: return Helper.me.side.out and is_instance_valid(Helper.me.man) and not Helper.me.man.ghost, 5.0, "Danny is with me")
		p.place(Garage.DOOR + Vector3(0, 0.1, -6.0), 0.0)
		await secs(4.0)
		check("he follows: %.1f m" % (Helper.me.man.global_position.distance_to(p.global_position) if is_instance_valid(Helper.me.man) else -1.0), is_instance_valid(Helper.me.man))
		Helper.me.side.home()
		await secs(1.5)
		check("and goes home", not Helper.me.side.out)
	await together("g")
	mark("sum", _sum())
	await wait_for("sum")
	var no: Array = marks.sum.keys().filter(func(k: String) -> bool: return marks.sum[k] != _sum()[k])
	check("the same books on both PCs: %s" % str(no), no.is_empty())
	for k: String in no:
		print("     ", k, ": ", str(_sum()[k]).left(300), "  |  ", str(marks.sum[k]).left(300))


## How many of somebody there are.
func _count(name_: String) -> int:
	var c := 0
	for n: Variant in main.session.crowd.npcs:
		if is_instance_valid(n) and not n.is_queued_for_deletion() and n.has_meta("file") and n.get_meta("file").name == name_:
			c += 1
	return c


# ---------------------------------------------------------------- loose things

func _thing(tag: String) -> Junk:
	for j: Variant in Junk.all:
		if is_instance_valid(j) and not j.is_queued_for_deletion() and j.tag == tag:
			return j
	return null


func _many(tag: String) -> int:
	return Junk.all.filter(func(j: Variant) -> bool: return is_instance_valid(j) and not j.is_queued_for_deletion() and j.tag == tag).size()


func l_loose() -> void:
	Game.world.player.hp = 100.0
	var spot := Garage.DOOR + Vector3(0, 0.1, -9.0)
	p.place(spot + Vector3(-1.5 if host_ else 1.5, 0, 0), 0.0)
	await secs(2.5)
	if host_:
		var j := Junk.make("cardboard_box_01", spot + Vector3(0, 0.5, -2), 0.0, "test box", Color.RED)
		j.release(Vector3.ZERO, Vector3.ZERO, false)
		Junk.treasure("bag", "test bag", spot + Vector3(1, 0.4, -2)).release(Vector3.ZERO, Vector3.ZERO, false)
	await until(func() -> bool: return _thing("test box") != null and _thing("test bag") != null, 5.0, "a box and a bag, on both PCs")
	await secs(1.0)
	mark("at", _thing("test box").global_position)
	await wait_for("at")
	check("in the same place: %.2f m" % _thing("test box").global_position.distance_to(marks.at), _thing("test box").global_position.distance_to(marks.at) < 0.1)
	await together("a")
	if not host_:
		p.haul.take(_thing("test box"))
	await secs(1.5)
	if host_:
		var n: Nick = Net.me.nicks.values()[0]
		check("he carries it: %.2f m from him" % _thing("test box").global_position.distance_to(n.where()), _thing("test box").get_parent() == n.anchor and _thing("test box").global_position.distance_to(n.where()) < 1.8)
		check("out of my reach", Loads.taken(_thing("test box")))
	await together("b")
	# thrown
	if not host_:
		p.haul._throw()
	await secs(2.5)
	mark("at2", _thing("test box").global_position)
	await wait_for("at2")
	check("thrown, and it lies in the same place: %.2f m" % _thing("test box").global_position.distance_to(marks.at2), _thing("test box").global_position.distance_to(marks.at2) < 0.25)
	# both at once
	await together("c")
	p.haul.take(_thing("test bag"))
	await secs(1.5)
	mark("bag", p.haul.thing != null)
	await wait_for("bag")
	check("both took the bag, one has it: %s" % (p.haul.thing != null), (p.haul.thing != null) != marks.bag and _many("test bag") == 1)
	p.haul.drop()
	# the same piece off the pavement
	await together("d")
	var e := {}
	for k: Vector2i in Game.world.city.cells:
		var c: Dictionary = Game.world.city.cells[k]
		for q: Dictionary in Game.world.city.makers[c.kind].loose:
			var at: Vector3 = c.node.transform * (q.at as Vector3)
			if q.id == "trashbag" and at.distance_to(spot) < 90.0 and (e.is_empty() or at.distance_to(spot) < e.at.distance_to(spot)):
				e = {"q": q, "at": at, "root": c.node.get_child(0), "t": c.node.transform}
	check("a bag on the pavement at %s" % e.get("at"), not e.is_empty())
	var bags := Junk.all.size()
	p.haul.take(Junk.lift(e.root, e.t, e.q))
	await secs(1.5)
	mark("piece", p.haul.thing != null)
	await wait_for("piece")
	check("one of it, and one of us has it: %d new, %s" % [Junk.all.size() - bags, p.haul.thing != null], Junk.all.size() - bags <= 1 and (p.haul.thing != null) != marks.piece)
	p.haul.drop()
	# into the truck, by the one who doesn't own the truck
	await together("e")
	var tow: Vehicle = Game.world.traffic.tow
	var car: Vehicle = null
	if host_:
		car = Game.world.traffic.spawn("pickup", Transform3D(Basis.IDENTITY, spot + Vector3(-6, 0.3, -4)), Color.DARK_GREEN, {})
		car.keep = true
		await secs(2.0)
		mark("car", Net.me.share.ref_of(car))
	else:
		await wait_for("car")
		await secs(0.5)
		car = Net.me.share.vehicle(marks.car)
	check("a pickup", is_instance_valid(car))
	if not host_:
		p.haul.take(_thing("test box"))
		await secs(0.5)
		var at := {"node": car, "where": "bed", "name": "bed", "parts": []}
		p.haul._stow(at, p.haul._room_now(at))
	await secs(2.0)
	var box := _thing("test box")
	check("in the bed: %s at %s" % [box.lies_at, box.position.snapped(Vector3.ONE * 0.01)], box.lies_in == car and box.lies_at == "bed")
	mark("in", box.position)
	await wait_for("in")
	check("in the same corner of it: %.2f m" % box.position.distance_to(marks["in"]), box.position.distance_to(marks["in"]) < 0.05)
	check("and it goes with the car", Loads.mine(box) == Net.me.share.mine(car))
	await together("f")
	# the wagon
	p.place(Warehouse.at(-0.82, 8.2, Warehouse.LOW + 0.05) + Vector3(1.0 if host_ else 0.0, 0, 0), 0.0)
	await secs(2.0)
	var w := Wagon.mine
	check("the wagon", is_instance_valid(w))
	if not host_:
		w._take(p)
		for i in 60:
			p.place(p.global_position + Vector3(0, 0, -0.05), 0.0)
			await secs(0.05)
		check("I pull it", w.held)
	else:
		await secs(1.5)
		check("he has it, and I can't take it", Loads.wagon_by() != 0 and not w.run(p))
		await secs(2.5)
	await together("g")
	mark("w", w.global_position)
	await wait_for("w")
	check("in the same place: %.2f m" % w.global_position.distance_to(marks.w), w.global_position.distance_to(marks.w) < 0.1)
	if not host_:
		w.let_go()
	await together("h")
	# he carries something and leaves
	if not host_:
		p.haul.take(_thing("test bag"))
		await secs(1.0)
		mark("bye")
		await secs(0.3)
	else:
		await wait_for("bye")
		await until(func() -> bool: return Net.me.nicks.is_empty(), 20.0, "he is gone")
		await secs(2.0)
		var b := _thing("test bag")
		check("what he carried lies in the garage: %s" % (b.global_position if b else null), b != null and Garage.holds(b.global_position))


# ---------------------------------------------------------------- Part 4: down, and up again

func _beside(n: Nick, off := Vector3(1.2, 0.1, 0.0)) -> void:
	p.place(n.where() + off, 0.0)
	var to := n.where() - p.global_position
	p.cam.yaw = atan2(-to.x, -to.z)


func l_down() -> void:
	var m := Mates.me
	var road := Vector3(27.0, 0.15, -44.5)
	if host_:
		p.place(road, 0.0)
		await secs(1.0)
		p.hurt(500.0) # 1: helped up where he lies
		mark("one")
		check("down, and the world goes on", m.down and Game.playing() and not get_tree().paused)
		await until(func() -> bool: return not m.down, 20.0, "helped up")
		check("on his feet with some health: %.0f" % p.hp, p.can_act() and p.hp >= 40.0 and p.global_position.distance_to(road) < 3.0)
		await wait_for("two")
		p.hurt(500.0) # 2: carried, put in a car, and driven home
		mark("down2")
		await until(func() -> bool: return m.by.has(net.id), 15.0, "picked up")
		await until(func() -> bool: return p.car != null, 25.0, "in the car")
		await until(func() -> bool: return not m.down, 45.0, "on his feet at the garage")
		check("home: %.0f m from it" % p.where().distance_to(Vector3(14.6, 0, -12.0)), Garage.in_yard(p.where(), 6.0) or Garage.inside(p.where()))
		await wait_for("three")
		var cash := Save.cash
		p._go_down(false) # 3: arrested
		check("arrested", m.jailed)
		await until(func() -> bool: return not m.down, 9.0, "let go again")
		check("a quarter of the shared money: %d -> %d" % [cash, Save.cash], Save.cash == cash - roundi(cash * 0.25))
		mark("cost", Save.cash)
		await wait_for("four")
	else:
		await wait_for("one")
		await until(func() -> bool: return other().down, 5.0, "sees him lying there")
		_beside(other())
		await secs(0.4)
		check("offers to help: " + p.prompt, p.prompt.contains("help"))
		await press("interact", 2.6)
		await until(func() -> bool: return not other().down, 4.0, "and he is up")
		var v: Vehicle = own_truck()
		mark("two")
		await wait_for("down2")
		await until(func() -> bool: return other().down, 5.0, "down again")
		_beside(other())
		await secs(0.4)
		await press("shove", 0.1)
		await until(func() -> bool: return m.carrying() != null, 3.0, "over the shoulder")
		await secs(1.0)
		p.place(v.door_pos(1.0) + (v.door_pos(1.0) - v.global_position) * Vector3(0.4, 0, 0.4), 0.0)
		await secs(1.0)
		check("beside the truck: " + p.prompt, p.prompt.contains("in the car"))
		check("carried along: %.1f m" % other().where().distance_to(p.global_position), other().where().distance_to(p.global_position) < 2.0)
		await press("interact", 0.1)
		await until(func() -> bool: return other().car == v, 5.0, "he sits in it")
		await until(func() -> bool: return net.share.want(v, "seat"), 5.0, "")
		p._enter(v)
		await secs(0.6)
		v.freeze = true
		v.global_position = Vector3(14.6, 0.4, -9.0)
		await secs(0.2)
		v.freeze = false
		await secs(0.3)
		check("the truck is home: %s, mine %s, frozen %s" % [v.global_position.round(), not v.ghost, v.freeze], v.global_position.z > -12.0)
		await until(func() -> bool: return not other().down, 20.0, "up again at home")
		p._exit_car()
		mark("three")
		await until(func() -> bool: return other().jailed, 8.0, "arrested")
		await wait_for("cost")
		await secs(0.6)
		check("the same money here: %d" % Save.cash, Save.cash == int(marks.cost))
		check("and I play on", p.can_act() and Game.wanted == 0)
		# 4: nobody helps
		p.hurt(500.0)
		m.left = 3.0
		await until(func() -> bool: return not m.down, 6.0, "nobody came: up at the garage")
		check("full health at the garage: %.0f" % p.hp, p.hp >= 99.0 and Garage.in_yard(p.where(), 6.0))
		mark("four")


# ---------------------------------------------------------------- Part 3: riding along, and what fists do to a friend

func l_ride() -> void:
	var m := Mates.me
	var at := Vector3(27.0, 0.15, -44.5)
	if host_:
		p.place(at, 0.0)
		await wait_for("near")
		p.cam.yaw = atan2(-(other().where() - p.global_position).x, -(other().where() - p.global_position).z)
		await secs(0.4)
		await press("punch", 0.1)
		await secs(1.0)
		mark("hit1")
		await wait_for("ok1")
		main.lobby.set_rule("hurt", true)
		await secs(0.4)
		p.cam.yaw = atan2(-(other().where() - p.global_position).x, -(other().where() - p.global_position).z)
		await press("punch", 0.1)
		await secs(1.0)
		mark("hit2")
		await wait_for("ok2")
		main.lobby.set_rule("hurt", false)
		var tr: Traffic = main.session.traffic
		var v := tr.spawn("pickup", Transform3D(Basis.IDENTITY, Vector3(14.6, 0.1, -38.0)), Color(0.3, 0.1, 0.1))
		v.keep = true
		await secs(1.0)
		p._enter(v)
		await secs(0.5)
		mark("car", net.share.ref_of(v))
		await until(func() -> bool: return other().car == v, 15.0, "he is aboard")
		check("on the bed: seat %d" % other().seat, other().seat >= 5)
		await wait_for("shot")
		await press("gas", 3.0)
		await wait_for("wheel")
		p._exit_car()
		await until(func() -> bool: return v.driver is Nick, 12.0, "he has taken the wheel")
		await wait_for("done")
	else:
		await until(func() -> bool: return other().where().distance_to(at) < 3.0, 10.0, "")
		_beside(other(), Vector3(1.25, 0.1, 0))
		await secs(0.5)
		mark("near")
		await wait_for("hit1")
		check("pushed, not hurt: %.0f health, %.1f m" % [p.hp, p.global_position.distance_to(other().where())], p.hp >= 99.0 and p.global_position.distance_to(other().where()) > 1.3)
		_beside(other(), Vector3(1.25, 0.1, 0))
		await secs(0.4)
		mark("ok1")
		await wait_for("hit2")
		check("the host's switch: now it hurts, %.0f" % p.hp, p.hp < 99.0)
		p.hp = 100.0
		mark("ok2")
		await wait_for("car")
		var v: Vehicle = null
		await until(func() -> bool: return net.share.vehicle(marks.car) != null and net.share.vehicle(marks.car).driver is Nick, 10.0, "sees him at the wheel")
		v = net.share.vehicle(marks.car)
		var b: Vector3 = v.to_global(Vector3(float(v.d.half_width) + 0.7, 0, float(v.d.bed[0]) + 0.8))
		p.place(b, 0.0)
		p.cam.yaw = atan2(-(v.global_position - b).x, -(v.global_position - b).z)
		await secs(0.5)
		check("may ride along: " + p.prompt, p.prompt == "Ride along")
		if p.car == null:
			await press("interact", 0.1)
		await secs(0.5)
		check("sits on the bed, seat %d" % p.rides, p.car == v and p.rides >= 5)
		var own := Arms.own()
		for id in ["revolver"]:
			own.arms.append(id)
			own.carry.append(id)
			own.shots[id] = 12
			own.stock[id] = 0
		p.draw("revolver")
		p.arms.reload()
		await secs(4.0)
		var had := Arms.loaded("revolver")
		await press("punch", 0.1)
		await secs(0.3)
		check("shoots from the bed: %d -> %d" % [had, Arms.loaded("revolver")], had > 0 and Arms.loaded("revolver") == had - 1)
		check("no holes in his own ride", v.hp > 0.0)
		mark("shot")
		var a := v.global_position
		await secs(3.6)
		check("goes along with it: %.1f m" % v.global_position.distance_to(a), v.global_position.distance_to(a) > 5.0 and p.global_position.distance_to(v.global_position) < 1.0)
		mark("wheel")
		await until(func() -> bool: return v.driver == null, 8.0, "the driver is out")
		await secs(0.6)
		for i in 6:
			if p.rides < 0:
				break
			await press("shove", 0.1)
			await secs(0.5)
		check("at the wheel now", p.car == v and p.rides < 0)
		await secs(1.0)
		mark("done")


# ---------------------------------------------------------------- Part 4: whose badges they are

func l_law() -> void:
	var u: Police = main.session.police
	var at := Vector3(27.0, 0.15, -44.5)
	if host_:
		p.place(at, 0.0)
		await wait_for("near")
		var n: Npc = _person_at(at + Vector3(0, 0, -6.0), "cop") # 1: an officer of mine, hit by the other
		await secs(0.6)
		mark("cop", net.share.number(n))
		await wait_for("hit")
		await secs(1.0)
		check("nobody is after me: %d" % Game.wanted, Game.wanted == 0)
		check("and I see that they are after him: %d" % other().wanted, other().wanted > 0)
		check("the officer went over to his PC", n.ghost or n.state == Npc.S.DOWN)
		await wait_for("clean")
		var m: Npc = _person_at(at + Vector3(3, 0, -6.0), "ped") # 2: a witness of mine sees what he does
		m.courage = 0.0
		await secs(0.5)
		mark("ped", net.share.number(m))
		await wait_for("crime")
		await secs(9.0)
		check("still not me: %d" % Game.wanted, Game.wanted == 0)
		var c := u.place_check(Vector3(27.0 + 60.0, 0, -38.0), Vector3.RIGHT, {"fixed": true}) # 3: a checkpoint both of them see
		await until(func() -> bool: return c.live and c.men.size() == 2, 6.0, "it is manned")
		mark("check", Law.key(c))
		await wait_for("ran")
		await secs(1.0)
		check("he ran it, and it is over here too", c.spent)
		check("nobody wants me for it: %d" % Game.wanted, Game.wanted == 0)
		mark("bye")
	else:
		await until(func() -> bool: return other().where().distance_to(at) < 3.0, 10.0, "")
		p.place(at + Vector3(2.0, 0, 0), 0.0)
		mark("near")
		await wait_for("cop")
		await until(func() -> bool: return net.share.ents.has(marks.cop), 5.0, "I see the officer")
		var n: Npc = net.share.ents[marks.cop].node
		p.place(n.global_position + Vector3(0, 0, 1.2), 0.0)
		await secs(0.3)
		n.take_hit(8.0, p.global_position, false)
		await until(func() -> bool: return Game.wanted > 0, 3.0, "they are after me")
		await until(func() -> bool: return not n.ghost, 3.0, "and he goes for me: state %d" % n.state)
		mark("hit")
		await secs(2.5)
		main.session.crowd.npcs.erase(n)
		n.queue_free()
		Game.set_wanted(0)
		p.hp = 100.0
		await secs(0.5)
		mark("clean")
		await wait_for("ped")
		await until(func() -> bool: return net.share.ents.has(marks.ped), 5.0, "")
		p.place(at, 0.0)
		main.session.crowd.witness(p.global_position, 0.8)
		mark("crime")
		await until(func() -> bool: return Game.wanted > 0, 11.0, "their witness phones about me")
		Game.set_wanted(0)
		u.units.clear()
		await wait_for("check")
		await until(func() -> bool: return Law.me._find(marks.check) != null, 10.0, "I hear of the checkpoint")
		var c: Checkpoint = Law.me._find(marks.check)
		var v: Vehicle = main.session.traffic.spawn("sedan", Transform3D(Basis(Vector3.UP, -PI * 0.5), Vector3(48.0, 0.1, -36.2)), Color(0.1, 0.02, 0.02))
		v.locked = false
		v.stolen = true
		p._enter(v)
		await until(func() -> bool: return c.men.size() == 2 and c.cars.size() == 2, 8.0, "with the same two men and cars")
		v.linear_velocity = Vector3(14, 0, 0)
		Input.action_press("gas")
		await until(func() -> bool: return c.men.size() > 0 and not c.men[0].ghost, 6.0, "they look at me")
		await until(func() -> bool: return Game.wanted >= 2, 8.0, "ran it")
		Input.action_release("gas")
		print("     car %s speed %.1f from %.1f state %s cleared %s along %.1f" % [v.global_position, v.speed, c.from, c.state, c.cleared, c.along(v.global_position)])
		mark("ran")
		await wait_for("bye")


func _person_at(at: Vector3, role: String) -> Npc:
	var n: Npc = main.session.crowd.spawn_at(Crowd.COP if role == "cop" else ["denim", {}], role, at)
	n.state = Npc.S.WAIT
	n.timer = 60.0
	return n


## The police at the yard door with one of them in the building and the other out on the street.
func l_raid() -> void:
	var g: Guests = Hideout.me.guests
	if host_:
		Hideout.data().fix.locks = 0
		for i in 2:
			Hideout.data().guests.append(_person(950 + i, ["Di Voss", "Ed Kline"][i], i))
		p.place(Vector3(27.0, 0.15, -90.0), 0.0) # the host is out
		await wait_for("in")
		g.start_raid()
		await until(func() -> bool: return other().wanted > 0, 20.0, "the ones inside go for the one inside")
		check("nobody is after me out here: %d" % Game.wanted, Game.wanted == 0)
		await secs(12.0)
		mark("end of it")
	else:
		p.place(Vector3(20.5, 0.1, -1.4), 0.0)
		mark("in")
		await until(func() -> bool: return Game.wanted >= 2, 24.0, "they are in, and I am in here")
		await until(func() -> bool: return main.session.crowd.npcs.any(func(n: Variant) -> bool: return is_instance_valid(n) and n.role == "cop" and not n.ghost and n.state == Npc.S.PURSUE), 14.0, "one of them comes for me")
		await wait_for("end of it")


# ---------------------------------------------------------------- Part 6: a crime begun by one, and joined by the other. --kind= --starter=host/join --way=

func l_crime() -> void:
	var kind := str(Settings.user_args.get("kind", "protection"))
	var first: bool = host_ == (str(Settings.user_args.get("starter", "host")) == "host")
	var m: Mission = main.session.mission
	calm_all()
	if kind == "bank" and host_:
		Hideout.data().bank = {"prep": {}, "way": str(Settings.user_args.get("way", "front")), "seed": 7, "until": 0.0, "danny": "watch", "ruth": "phone", "looked": {"in": true}, "set": true, "done": 0, "parts": {"Hosty": "front", "Joey": "vault"}}
		m.crimes._place_all()
	await secs(3.0)
	await until(func() -> bool: return m.crimes.spots.size() > 8, 6.0, "")
	mark("spots", m.crimes.spots.map(func(s: Dictionary) -> Vector3: return s.at))
	await wait_for("spots")
	check("the same %d places" % m.crimes.spots.size(), m.crimes.spots.map(func(s: Dictionary) -> Vector3: return s.at) == marks.spots)
	var cash := Save.cash
	var helped := {}
	if first:
		var c: Crime = await _begin_crime(kind)
		check("started: %s" % c, c != null)
		if c == null:
			mark("over", "")
			return
		var t := 0.0
		await until(func() -> bool: return Joint.me.crew.size() == 1, 14.0, "he is in on it")
		var end := float(Settings.user_args.get("end", "85"))
		var began_ := Time.get_ticks_msec()
		while is_instance_valid(c) and m.crimes.active == c and (Time.get_ticks_msec() - began_) / 1000.0 < end:
			p.hp = 100.0
			p.arrest = 0.0
			t = 0.0
			while is_instance_valid(c) and m.crimes.active == c and not Joint.me.hands.is_empty() and t < 9.0 and (kind != "bank" or Joint.me.hands.keys().any(func(k: String) -> bool: return k in ["bell", "lock", "sky", "keys", "vault", "take0", "put"])):
				Game.set_wanted(0)
				if c.stage == "ask" or c.kind == "scam":
					break
				await secs(0.25)
				t += 0.25
			if is_instance_valid(c) and m.crimes.active == c:
				if c.failed != "":
					print("     failed: ", c.failed)
				if Settings.user_args.has("say"):
					var tw: Vehicle = main.session.traffic.tow
					print("     . %s in %s, hook %s, %s" % [c.stage, p.car.kind if p.car else "nothing", tw.hitch.load, p.where().round()])
				if kind == "money":
					await _play_money(c)
				else:
					await play_crime(c)
		check("done, and paid: $%d" % (Save.cash - cash), Save.cash > cash)
		await secs(1.0)
		mark("over", Save.cash)
		await wait_for("helped", 12.0)
		await secs(3.0)
		print("     he did: ", marks.get("helped"))
	else:
		await until(func() -> bool: return not Joint.me.jobs.is_empty(), 25.0, "I hear of it")
		await secs(0.5)
		var last := {}
		while not marks.has("over") and is_instance_valid(net):
			p.hp = 100.0
			p.arrest = 0.0
			Game.set_wanted(0)
			if Joint.me.jobs.is_empty():
				await secs(0.2)
				continue
			var from: int = Joint.me.jobs.keys()[0]
			var j: Dictionary = Joint.me.jobs[from]
			if j.text != last.get("text", ""):
				print("     %s | hands %s | %s" % [j.text, j.hands.keys(), p.prompt])
				last = {"text": j.text}
			if Joint.me.with == 0 and not is_nan(p.global_position.x):
				if p.car:
					await _out()
				var by: Vector3 = j.first if (j.home as Vector3).is_finite() else other().where()
				p.place(Vector3(by.x + 3.0, maxf(by.y, 0.15) if by.y > -1.0 else other().where().y, by.z + 1.0) if (j.home as Vector3).is_finite() else other().where() + Vector3(0.4, 0.05, 0), 0.0)
				await secs(1.2)
				continue
			var did := false
			for k: String in j.hands.keys():
				var h: Array = j.hands[k]
				if h[4] == 2 or (h[4] == 1) != (p.haul.thing != null):
					continue
				var at: Vector3 = h[1]
				if h[5] >= 0:
					if Under.me.trains.size() <= h[5] or not Under.me.trains[h[5]].live:
						continue
					at = Under.me.trains[h[5]].cars[3].global_transform * at
				p.place(at + Vector3(0.3, 0.1, 0.2), 0.0)
				await secs(0.3)
				var had := p.prompt
				Input.action_press("shove")
				await secs(float(h[3]) + 0.25)
				Input.action_release("shove")
				await secs(0.35)
				var now: Dictionary = Joint.me.jobs.get(from, {})
				if now.is_empty() or not now.hands.has(k) or now.text != j.text or k.begins_with("take") or k.begins_with("put") or now.hands[k][0] != h[0]:
					helped[k.rstrip("0123456789")] = int(helped.get(k.rstrip("0123456789"), 0)) + 1
				else:
					print("     tried %s: '%s' at %.1f m" % [k, had, Crime.flat(p.global_position, at)])
				did = true
				break
			if not did:
				await secs(0.2)
		mark("helped", helped)
		print("     I did: ", helped)
		check("nothing left over from it", Joint.me.jobs.is_empty() and Joint.me.with == 0 and Joint.me.copies.is_empty())
		await secs(0.5)
		check("the same money: $%d, he has $%s" % [Save.cash, marks.over], Save.cash == marks.over)
		var left: Array = net.share.ents.values().filter(func(e: Ent) -> bool: return is_instance_valid(e.node) and e.node.has_meta("job"))
		check("nobody still belongs to it: %d" % left.size(), left.is_empty())


func _play_money(c: CrimeMoney) -> void:
	var tr: Train = c.tr
	if c.stage != str(get_meta("said", "")):
		set_meta("said", c.stage)
		print("     money: %s | %s" % [c.stage, main.session.mission.objective])
	match c.stage:
		"guards":
			await secs(3.0)
			for g: Npc in c.up():
				if g.ghost:
					Input.action_press("attack")
					p.place(g.global_position + Vector3(0.9, 0.05, 0), 0.0)
					face(g.global_position)
					await secs(0.2)
					Input.action_release("attack")
				else:
					g._knock_out(Vector3.ZERO, Vector3.UP, "Head")
			await secs(0.5)
		"bags":
			if c.took < CrimeMoney.BAGS:
				p.place(tr.cars[3].global_transform * (c._shelf(c.took) + Vector3(0, 0.05, 0)), 0.0)
				await secs(0.2)
				await press("shove", 2.1)
		"out":
			Game.set_wanted(0)
			p.place((Under.me.grates[1].top as Vector3) + Vector3(0, 0.1, 0), 0.0)
			await secs(1.0)


## The dog: the same one on both, petted by one, taken along by the other, home again, and who he likes best.
func l_dog() -> void:
	calm_all()
	var k := Kennel.me
	var m := Mutt.me
	if host_:
		Mutt.data().home = true
		Mutt.data().name = "Rex"
		Mutt.data().trust = 0.6
		Hideout.data().food = 4
		m._begin()
	p.place(Mutt.BED + Vector3(1.6 if host_ else 2.6, 0.05, 1.4), 0.0)
	await secs(3.0)
	await together("a")
	check("the host has him: %s, visible %s" % [k.mine(), m.visible], k.mine() == host_ and m.visible)
	mark("at", m.global_position)
	await wait_for("at")
	check("at the same place: %.2f m apart" % m.global_position.distance_to(marks.at), m.global_position.distance_to(marks.at) < 1.0)
	if not host_: # I want something of him: he comes over to my PC
		p.place(m.global_position + Vector3(0, 0.05, 1.2), 0.0)
		await secs(0.4)
		face(m.global_position + Vector3.UP * 0.3)
		await secs(0.4)
		print("     prompt '%s'" % p.prompt)
		press("interact", 0.1)
		await secs(0.5)
		check("mine now: %s" % k.mine(), k.mine())
		m.feed()
		await secs(1.0)
		m.pet()
		await secs(1.0)
		check("he likes me: %s" % [Mutt.data().get("fond")], Kennel.best() == "Joey")
		mark("fed")
	else:
		await wait_for("fed")
		await secs(1.0)
		check("not mine any more", not k.mine())
		check("he likes Joey best: '%s', food %d" % [Mutt.about(), int(Hideout.data().food)], Kennel.best() == "Joey" and int(Hideout.data().food) == 3)
	await together("b")
	if not host_:
		m.come()
		p.place(Vector3(20, 0.05, -14.0), 0.0)
	else:
		p.place(Vector3(16.5, 0.05, -12.0), 0.0)
	await secs(5.0)
	mark("at2", m.global_position)
	await wait_for("at2")
	if host_:
		check("out with Joey: %d, he walks along, %.2f m from where he is there" % [k.with, m.global_position.distance_to(marks.at2)], k.with != 0 and k.with != net.id and m.global_position.distance_to(marks.at2) < 1.2 and not m.out)
		p.place(m.global_position + Vector3(0, 0.05, 1.1), 0.0)
		face(m.global_position + Vector3.UP * 0.3)
		await secs(0.4)
		print("     prompt '%s', he says '%s'" % [p.prompt, Mutt.line()])
		press("interact", 0.1)
		await secs(1.0)
		check("petted, and still Joey's: %s" % [Mutt.data().get("fond")], not k.mine() and float(Mutt.data().get("fond", {}).get("Hosty", 0.0)) > 0.0)
	await together("c")
	if not host_: # by car
		var v: Vehicle = main.session.traffic.spawn("sedan", Transform3D(Basis.IDENTITY, Vector3(24, 0.1, -16)), Color.RED, {})
		v.locked = false
		p._enter(v)
		await secs(4.0)
		check("he is in the car: %s" % m.car, m.car == v)
	else:
		await secs(4.0)
	await together("d")
	if host_:
		var c: Vehicle = other().car
		check("he sits in Joey's car: %.2f m" % (m.global_position.distance_to(c.global_position) if c else 99.0), c != null and m.global_position.distance_to(c.global_position) < 1.8 and int(k.buf[-1].car) != 0)
	await together("e")
	if not host_:
		p._exit_car()
		await secs(1.5)
		m.stay()
		await secs(0.5)
	else:
		await secs(2.0)
	await together("f")
	if not host_: # far away: the host has to look after him
		p.place(Vector3(300, 0.2, 210), 0.0)
	else:
		p.place(Mutt.BED + Vector3(1.6, 0.05, 1.4), 0.0)
	await secs(7.0)
	check("whoever is at home has him: %s" % k.mine(), k.mine() == host_)
	if host_:
		check("he is there: %s %s" % [m.visible, m.global_position.round()], m.visible)


## Who bought what: the list on the computer, and asking the host first.
func l_books() -> void:
	calm_all()
	if host_:
		Save.cash = 40000
	await secs(3.0)
	if not host_:
		check("the host is not asked for a small thing", Hideout.me.improve("coffee"))
		await secs(0.5)
		Garage.me.upgrade("second")
		check("not yet: %d" % Garage.level("second"), Garage.level("second") == 0)
		await secs(1.0)
		mark("asked")
		await until(func() -> bool: return Garage.level("second") == 1, 8.0, "he said yes: a second truck")
		var v := Work.cars()
		print("     cars here: ", v)
	else:
		await wait_for("asked")
		check("a small question: '%s'" % Ask.me.words(), "second tow truck for $6,500" in Ask.me.words())
		press("yes", 0.1)
		await until(func() -> bool: return Garage.level("second") == 1, 5.0, "it is there")
		Hideout.me.improve("sign")
		await secs(0.5)
		Save.earn(120)
	await secs(3.0)
	await together("a")
	var l: Array = Save.house.get("till", [])
	for e: Dictionary in l:
		print("     ", e)
	mark("list", l)
	await wait_for("list")
	check("the same list on both, %d lines" % l.size(), str(l) == str(marks.list) and l.size() == 5)
	check("who bought what", l.any(func(e: Dictionary) -> bool: return e.n == "Joey" and e.w == "Tow truck: second tow truck" and e.m == -6500) and l.any(func(e: Dictionary) -> bool: return e.n == "Hosty" and e.w == "Neon sign"))
	if not host_:
		await secs(2.0)
		return
	Till.page()
	await secs(0.5)
	check("the page opens", Game.mode == Game.Mode.PAUSE)
	Game.set_mode(Game.Mode.PLAY)


## One store, two of them: one holds the clerk, the other empties the drawer. Whoever began walks out first.
func l_rob() -> void:
	calm_all()
	var id := str(Settings.user_args.get("store", "diner"))
	var ro: Rooms = main.city.rooms
	var b := Rooms.box(id)
	Arms.own().arms = ["crowbar", "revolver"]
	Arms.own().carry = ["crowbar", "revolver"]
	Arms.own().shots = {"revolver": 10}
	p.place(Vector3(b.get_center().x + (0.8 if host_ else -0.8), 0.2, Rooms.FRONT - 1.8), 0.0)
	await secs(3.0)
	await together("a")
	mark("folk", ro.people.map(func(n: Npc) -> Vector3: return n.global_position.snapped(Vector3.ONE * 0.1)))
	await wait_for("folk")
	check("the same %d people in there" % ro.people.size(), ro.people.map(func(n: Npc) -> Vector3: return n.global_position.snapped(Vector3.ONE * 0.1)) == marks.folk)
	var cash := Save.cash
	var c := ro.counter()
	if host_:
		p.place(ro.at(c.x, c.y - 0.3), 0.0)
		face(ro.people[0].global_position)
		p.draw("revolver" if id == "guns" else "crowbar")
	await until(func() -> bool: return ro.job != null, 9.0, "it's a robbery here")
	var j: Robbery = ro.job
	if j == null:
		return
	check("led by the host: %d" % j.lead, (j.lead == 0) == host_)
	await secs(0.6)
	if not host_: # get them out here, and hold them
		p.place(ro.at(c.x - 0.9, c.y - 0.3), 0.0)
		await secs(0.4)
		print("     prompt '%s'" % p.prompt)
		p.arms.put_away() if p.arms.has_method("put_away") else p.draw("")
		press("shove", 0.1)
		await secs(0.4)
		await until(func() -> bool: return j.out_here and not is_instance_valid(j.clerk), 9.0, "my own copy of the clerk is gone, there is one for both")
		await secs(3.0)
		var man: Npc = null
		for n: Variant in main.session.crowd.npcs:
			if is_instance_valid(n) and not n.guest and ro.inside(n.global_position) == id and (man == null or n.global_position.distance_to(ro.at(c.x, c.y)) < man.global_position.distance_to(ro.at(c.x, c.y))):
				man = n
		check("there he stands: %s" % man, man != null)
		if man:
			p.place(man.global_position + man.global_basis.z * 0.75, man.rotation.y)
			await secs(0.3)
			print("     prompt '%s'" % p.prompt)
			Input.action_press("interact")
			await secs(2.6)
			Input.action_release("interact")
			check("held: '%s' %s" % [p.grab.stage, p.grab.who], p.grab.who != null)
			await secs(0.6)
		mark("held")
		await wait_for("empty", 20.0)
		await secs(0.5)
		check("the drawer is empty here too: %d left" % j.loot.size(), j.loot.is_empty())
		check("he took $%d" % j.total, j.total > 60)
		await wait_for("out")
		await secs(1.0)
		check("now it's mine: %d" % j.lead, ro.job == j and j.lead == 0)
		p.grab._drop_hold() if p.grab.who else null
		p.place(Vector3(b.get_center().x, 0.2, 35.0), 0.0)
		await secs(1.0)
		check("over, and remembered", ro.job == null and Robbery.robbed(id))
	else:
		for i in 25:
			p.hp = 100.0
			if marks.has("held"):
				break
			await secs(1.0)
		await wait_for("held", 1.0)
		await secs(0.5)
		check("somebody is held, says the friend: %s" % j.friend_holds, j.friend_holds)
		p.place(ro.at(c.x, c.y - 0.3), 0.0)
		face(ro.at(c.x, c.y + 1.0, 1.4))
		Input.action_press("interact")
		for i in 14:
			p.hp = 100.0 # the regulars of the bar have a go at him
			await secs(1.0)
			if j.loot.is_empty():
				break
			print("     state %d hp %.0f prompt '%s' loot %s at %s, %s" % [p.state, p.hp, p.prompt, j.loot, Vector2(p.global_position.x, p.global_position.z), ro.counter()])
		check("emptied", j.loot.is_empty())
		Input.action_release("interact")
		mark("empty")
		await secs(1.0)
		p.place(Vector3(b.get_center().x + 1.0, 0.2, 35.0), 0.0)
		await secs(0.6)
		check("out, and it goes on without me", ro.job == null and not Robbery.robbed(id))
		mark("out")
	await secs(3.0)
	await together("end")
	check("$%d between us, robbed: %s" % [Save.cash - cash, Robbery.robbed(id)], Save.cash - cash > 100 and Robbery.robbed(id))
	mark("cash", Save.cash)
	await wait_for("cash")
	check("the same money: %d" % Save.cash, marks.cash == Save.cash)


# ---------------------------------------------------------------- pulled out in the middle of something: --what= --dies=join/host

func _die() -> void:
	mark("now")
	await secs(0.12 if part == "break" else 0.0)
	print("LAN %s %s: %d ok, %d BAD, finished" % [part, Settings.user_args.lan, good, bad])
	OS.kill(OS.get_process_id())


## Whoever dies gets into the middle of it; the other looks at what is left.
func l_break() -> void:
	calm_all()
	var what := str(Settings.user_args.get("what", "tow"))
	var dies: bool = host_ == (str(Settings.user_args.get("dies", "join")) == "host")
	var tr: Traffic = main.session.traffic
	var h := Hideout.data()
	await secs(2.5)
	await together("a")
	var cash := Save.cash
	var before := Guests.list().size()
	if dies:
		match what:
			"tow":
				await _afoot(Vector3(20, 0.1, -44))
				await _into(tr.tow)
				_jump(tr.tow, Vector3(-20, 0, -38), Vector3.LEFT)
				var v := tr.spawn("sedan", Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(-13.3, 0.1, -38.0)), Color(0.1, 0.02, 0.02))
				v.stolen = true
				await secs(0.8)
				print("     truck %s speed %.1f mine %s, car %s, dist %.1f, state %s driving %s" % [tr.tow.global_position, tr.tow.speed, tr.tow == p.car, v.global_position, tr.tow.global_position.distance_to(v.global_position), tr.tow.hitch.state, p.car])
				await until(func() -> bool: return p.prompt == "Hook it up", 4.0, "may hook it up: '%s'" % p.prompt)
				await tap("shove")
				await until(func() -> bool: return tr.tow.hitch.state == TowHitch.S.HELD, 9.0, "on the hook")
				mark("car", net.share.ref_of(v))
				Input.action_press("fwd")
				await secs(2.5)
			"carry":
				p.place(Warehouse.at(9.0, 19.0, Warehouse.HIGH + 0.1), 0.0)
				await secs(1.0)
				Hideout.me.guests.fetch(Guests.by_id(900))
				await secs(1.5)
				check("over my shoulder", p.haul.who != null)
			"buy":
				h.food = int(h.food) + 1
				Save.earn(-50, "Food")
				Hideout.me.improve("coffee")
			"drive", "ride":
				var v := tr.spawn("sedan", Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(0, 0.1, -38.0)), Color(0.1, 0.02, 0.02))
				v.locked = false
				v.stolen = true
				await secs(0.5)
				check("at the wheel", await _into(v))
				mark("car", net.share.ref_of(v))
				await wait_for("aboard")
				Input.action_press("fwd")
				await secs(2.0)
			"crane":
				Docks.data().entry = Docks.data().no
				Docks.me.rent(3) if Docks.data().box.is_empty() else null
				p.place(Waterfront.DESK + Vector3(0, 0.1, -1.5), 0.0)
				await secs(4.0)
				var c := Crane.me
				p.place(c.to_global(Crane.SEAT + Vector3(0.2, 0.03, 0.3)), PI)
				await secs(0.5)
				await press("interact", 0.1)
				c.set_at(Docks.me.mine.global_position + Vector3(0, Crane.tall(Docks.me.mine) + 0.1, 0))
				await secs(0.6)
				await press("shove", 0.1)
				check("on the grab", c.load == Docks.me.mine)
				Input.action_press("sprint")
				await secs(2.0)
			"crime":
				var c: Crime = await _begin_crime("protection")
				check("begun", c != null)
				await until(func() -> bool: return Joint.me.crew.size() == 1, 14.0, "he is in on it")
			"rob":
				var b := Rooms.box("diner")
				var ro: Rooms = main.city.rooms
				p.place(Vector3(b.get_center().x, 0.2, Rooms.FRONT - 1.8), 0.0)
				await secs(3.0)
				p.place(ro.at(ro.counter().x, ro.counter().y - 0.3), 0.0)
				face(ro.people[0].global_position)
				Arms.own().arms = ["crowbar"]
				p.draw("crowbar")
				await until(func() -> bool: return ro.job != null, 5.0, "a robbery")
				await secs(2.0)
			"raid":
				p.place(Vector3(20.5, 0.1, -1.4), 0.0)
				if host_:
					h.fix.locks = 0
					Hideout.me.guests.start_raid()
				else:
					mark("raid me")
				await secs(9.0)
			"cup":
				await secs(0.1)
				var v := tr.spawn("sports", Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(0, 0.1, -38.0)), Color(0.1, 0.02, 0.02))
				v.locked = false
				v.stolen = true
				await _into(v)
				Input.action_press("fwd")
				await secs(1.0)
			"chase":
				Game.set_wanted(3)
				await _do_drive(RandomNumberGenerator.new())
			"sleep":
				Lobby.me.bed(true)
				await secs(0.5)
		await _die()
		return
	# the one who is still there
	match what:
		"ride":
			await wait_for("car")
			var v := net.share.holder(marks.car) as Vehicle
			await secs(0.6)
			p.place(v.door_pos(1.0), 0.0)
			face(v.global_position)
			await secs(0.4)
			await tap("interact")
			await secs(0.6)
			check("beside him", p.car == v)
			mark("aboard")
		"drive", "crane":
			p.place(Vector3(3, 0.2, -44), 0.0) if what == "drive" else p.place(Waterfront.DESK + Vector3(1.5, 0.1, -1.5), 0.0)
			mark("aboard")
		"crime":
			await until(func() -> bool: return not Joint.me.jobs.is_empty(), 25.0, "I hear of it")
			var j: Dictionary = Joint.me.jobs.values()[0]
			p.place(Vector3(j.first.x + 3.0, 0.15, j.first.z + 1.0), 0.0)
		"rob":
			p.place(Vector3(Rooms.box("diner").get_center().x + 1.0, 0.2, Rooms.FRONT - 1.8), 0.0)
		"raid":
			if host_:
				await wait_for("raid me")
				h.fix.locks = 0
				Hideout.me.guests.start_raid()
	await wait_for("now", 40.0)
	var id: int = marks.get("car", 0)
	if not host_:
		await until(func() -> bool: return main.lobby.net == null and Game.mode == Game.Mode.TITLE, 40.0, "the host is gone: back at the title")
		check("told why: '%s'" % said_why(), said_why() != "")
		check("my own save again: $%d" % Save.cash, Save.cash < 100 and not Save.guest)
		await get_tree().create_timer(1.5).timeout
		main.menus.choose.emit(0) # and my own game starts as always
		await until(func() -> bool: return Game.mode == Game.Mode.PLAY and main.session != null, 30.0, "my own Free Roam starts")
		await secs(2.0)
		check("alone in it", Net.me == null and Homes.me == null and Wharf.me == null)
		return
	await until(func() -> bool: return net.nicks.is_empty(), 40.0, "he is gone")
	await secs(3.0)
	check("my game goes on, on my feet: %s in %s" % [p.state, p.car], Game.mode == Game.Mode.PLAY)
	var all: Array = net.share.ents.values().filter(func(e: Ent) -> bool: return e.owner != net.id)
	check("everything is mine to work out: %d are not" % all.size(), all.is_empty())
	match what:
		"tow":
			var v := net.share.holder(id) as Vehicle
			check("truck and car are there: %s, hook %s" % [v, tr.tow.hitch.load], is_instance_valid(v) and is_instance_valid(tr.tow) and tr.tow.driver == null)
			check("either on the hook or free: hitched %s" % v.hitched, v.hitched == (tr.tow.hitch.load == v))
			p.place(tr.tow.door_pos(-1.0), 0.0)
			face(tr.tow.global_position)
			await secs(0.4)
			await tap("interact")
			await secs(0.8)
			check("I can take the truck", p.car == tr.tow)
			var from := tr.tow.global_position
			await drive_to(from + Vector3(-60, 0, 0), 5.0, 12.0)
			print("     freeze %s ghost %s brake %.1f engine %s fuel %s" % [tr.tow.freeze, tr.tow.ghost, tr.tow.brake, tr.tow.engine_on, tr.tow.hp])
			check("and drive it: %.0f m" % tr.tow.global_position.distance_to(from), tr.tow.global_position.distance_to(from) > 3.0)
		"carry":
			await secs(3.0)
			check("three in the book, once each: %d" % Guests.list().size(), Guests.list().size() == before and _count("Ann Lee") <= 1)
			var n := guest_no(900)
			print("     she is ", n, " ", n.global_position if n else Vector3.ZERO, " ", Guests.by_id(900).get("room", -1))
		"buy":
			var food := int(h.food) - 6
			var made := int(h.fix.get("coffee", 0))
			check("paid for what is there: %d food, %d coffee, $%d less" % [food, made, cash - Save.cash], cash - Save.cash == food * 50 + 300 * made)
		"drive", "ride":
			var v := net.share.holder(id) as Vehicle
			await secs(2.0)
			check("the car is there and stands: %s" % v, is_instance_valid(v) and v.linear_velocity.length() < 1.5 and v.driver == null)
			check("I'm on my feet or in the seat of a car that stands", p.car == null or p.car == v)
			if p.car:
				await tap("interact")
				await secs(0.6)
				check("and can get out", p.car == null)
		"crane":
			await secs(3.0)
			var c := Crane.me
			check("the crane is free, the container is down: %.1f" % Docks.me.mine.global_position.y, c.quiet() and Docks.me.mine.global_position.y < 0.2)
			check("the book knows where: %s" % Docks.data().box.at, Docks.data().box.at.distance_to(Docks.me.mine.global_position) < 0.5)
		"crime":
			check("nothing of it is left", Joint.me.jobs.is_empty() and Joint.me.with == 0)
		"rob":
			check("the robbery is mine now or over: %s" % main.city.rooms.job, main.city.rooms.job == null or main.city.rooms.job.lead == 0)
			p.place(Vector3(Rooms.box("diner").get_center().x, 0.2, 36.0), 0.0)
			await secs(1.0)
			check("and ends when I leave", main.city.rooms.job == null)
		"raid":
			p.place(Vector3(20.5, 0.1, -1.4), 0.0)
			await until(func() -> bool: return Game.wanted > 0 or Hideout.me.guests.raid <= 0.0, 42.0, "now they come for me, or it is over")
			print("     raid %.0f, wanted %d, locks %s, open %s, me %s, cops %s" % [Hideout.me.guests.raid, Game.wanted, Hideout.data().fix.get("locks"), Hideout.me.guests.upstairs, p.global_position.round(), main.session.crowd.npcs.filter(func(n: Variant) -> bool: return is_instance_valid(n) and n.role == "cop").map(func(n: Npc) -> Array: return [n.global_position.round(), n.state, n.ghost, n.keep])])
		"chase":
			await secs(4.0)
			check("nobody is after somebody who isn't there: %d" % Game.wanted, Game.wanted == 0)
		"sleep":
			Lobby.me.bed(true)
			await secs(1.0)
			check("I can sleep alone now", Game.mode != Game.Mode.PLAY or main.fade_to > 0.0)


# ---------------------------------------------------------------- past each other at speed, --times= of them, and somebody who comes in the middle of a chase

func l_cross() -> void:
	calm_all()
	main.session.mission.events.set_physics_process(false)
	var tr: Traffic = main.session.traffic
	var way := 1.0 if host_ else -1.0
	var z := -38.0 + 1.8 * way
	var from := Transform3D(Basis(Vector3.UP, -PI * 0.5 * way), Vector3(-260.0 * way, 0.1, z))
	p.place(from.origin + Vector3(0, 0.1, 6.0 * way), 0.0)
	await secs(3.0)
	var v := tr.spawn("sports", from, Color(0.02, 0.05, 0.12))
	v.locked = false
	v.stolen = true
	await secs(0.4)
	check("at the wheel", await _into(v))
	await together("go")
	var met := 0
	var parted := 0
	var near := false
	var n := 1
	var most := int(Settings.user_args.get("times", "200"))
	var stop := false
	while is_instance_valid(net) and not stop:
		await get_tree().physics_frame
		p.hp = 100.0
		v.hp = 100.0
		if p.car != v:
			check("still at the wheel: %s" % p.state, false)
			return
		var at := v.global_position
		if at.x * way > 260.0: # round, and back again
			way = -way
			z = -38.0 + 1.8 * way
			_jump(v, Vector3(-255.0 * way, 0, z), Vector3(way, 0, 0))
		elif absf(at.z - z) > 4.0 or v.global_basis.y.y < 0.6 or v.linear_velocity.x * way < 6.0:
			_jump(v, Vector3(at.x + 6.0 * way, 0, z), Vector3(way, 0, 0))
		if absf(v.linear_velocity.x) < 38.0:
			v.linear_velocity = Vector3(38.0 * way, v.linear_velocity.y, (z - at.z) * 2.0)
		var gap: float = other().where().distance_to(at) if other() else 999.0
		if gap < 60.0 and not near:
			near = true
			met += 1
		elif gap > Share.TOGETHER + 40.0 and near:
			near = false
			parted += 1
			if host_ and (parted % 50 == 0 or parted >= most):
				mark("look%d" % n)
				marks["look%d" % n] = true
		if marks.has("look%d" % n):
			v.linear_velocity = Vector3.ZERO
			print("     met %d times, parted %d" % [met, parted])
			_jump(v, Vector3(-20.0 * way, 0, z), Vector3(way, 0, 0))
			await _audit(n)
			n += 1
			if host_ and parted >= most:
				mark("over")
				stop = true
			await secs(0.6)
		if marks.has("over"):
			stop = true
	check("met %d times and parted %d" % [met, parted], met >= most * 0.95)


func l_late() -> void:
	var tr: Traffic = main.session.traffic
	if host_:
		p.place(Vector3(0, 0.15, -44.5), 0.0)
		await secs(2.0)
		var v := tr.spawn("sports", Transform3D(Basis(Vector3.UP, -PI * 0.5), Vector3(0, 0.1, -36.2)), Color(0.3, 0.05, 0.02))
		v.locked = false
		v.stolen = true
		await secs(0.4)
		await _into(v)
		Game.set_wanted(3)
		var t := 0.0
		var rng := RandomNumberGenerator.new()
		while not marks.has("inside"):
			Game.set_wanted(maxi(3, Game.wanted))
			p.hp = 100.0
			v.hp = 100.0
			var t0 := Time.get_ticks_msec()
			await drive_to(Vector3(rng.randf_range(-150, 150), 0, rng.randf_range(-120, 60)), 16.0, 6.0)
			t += (Time.get_ticks_msec() - t0) * 0.001
			if t > 120.0:
				break
		check("he came in while they were after me: %d badges" % Game.wanted, other() != null and Game.wanted >= 3)
		for i in 4:
			Game.set_wanted(maxi(3, Game.wanted))
			p.hp = 100.0
			await drive_to(Vector3(rng.randf_range(-90, 90), 0, -38), 14.0, 4.0)
		p.arrest = 0.0
		v.hold()
		mark("chase", [p.where(), tr.cars.filter(func(c: Variant) -> bool: return is_instance_valid(c) and c.d.get("police", c.opts.get("police", false)) and c.global_position.distance_to(p.where()) < 90.0).size()])
	else:
		mark("inside")
		check("nobody is after me: %d" % Game.wanted, Game.wanted == 0)
		check("on my feet at the start", Game.mode == Game.Mode.PLAY and p.state == Player.State.FOOT)
		var t := 0.0
		while not marks.has("chase") and t < 60.0:
			if other() and other().where().distance_to(p.global_position) > 60.0 and p.car == null:
				p.place(other().where() + Vector3(18, 0.2, 7), 0.0)
			await secs(1.0)
			t += 1.0
		check("told of the chase", marks.has("chase"))
		if marks.has("chase"):
			var here := tr.cars.filter(func(c: Variant) -> bool: return is_instance_valid(c) and c.d.get("police", c.opts.get("police", false)) and c.global_position.distance_to(marks.chase[0]) < 100.0).size()
			check("the same patrol cars: %d there, %d here" % [marks.chase[1], here], absi(here - int(marks.chase[1])) <= 1)
			check("he sits in his car", other().car != null)
		check("still nobody after me: %d" % Game.wanted, Game.wanted == 0)
	marks.erase("still1_%d" % net.id)
	await _audit(1)


# ---------------------------------------------------------------- what hosting costs: the host draws, the others don't

func l_fps() -> void:
	var need := int(Settings.user_args.get("n", "0"))
	if host_:
		calm_all()
		if need > 0:
			await until(func() -> bool: return net.nicks.size() >= need, 40.0, "")
		await secs(6.0)
		for how: String in (["alone"] if need == 0 else ["apart", "together"]):
			mark("fps", how)
			for q: Array in [["yard", Vector3(20, 0.15, -34), Vector3(20, 0, 0)], ["street", Vector3(-24, 0.15, 33.6), Vector3(40, 0, 33.6)], ["corner", Vector3(66, 0.15, 33.6), Vector3(40, 0, 33.6)]]:
				p.place(q[1], 0.0)
				face(q[2])
				mark("fps at", [q[1], q[2]])
				await secs(7.0)
				face(q[2])
				var o0 := net.out_bytes
				measure(true)
				await secs(10.0)
				measure(false, "%d %s %s, %d cars %d people, room %.2f" % [need, how, q[0], main.session.traffic.cars.size(), main.session.crowd.npcs.size(), Share.room()])
				if need > 0:
					print("     %.0f kbit/s out for each of them" % ((net.out_bytes - o0) * 8.0 / 10000.0 / need))
		mark("fps", "over")
		await secs(0.5)
		return
	var i := ["Joey", "Mia", "Rob"].find(str(Settings.user_args.get("who", "Joey")))
	while str(marks.get("fps", "")) != "over":
		var how := str(marks.get("fps", "apart"))
		var at := Vector3(-400.0 + i * 150.0, 0.15, 150.0 + i * 110.0) if how == "apart" else (marks.get("fps at", [Vector3.ZERO])[0] as Vector3)
		if how == "together": # in front of him, and moving
			var to: Vector3 = (marks["fps at"][1] - at).normalized()
			at += to * (6.0 + i * 3.0) + to.cross(Vector3.UP) * (i * 2.0 - 2.0)
		if p.global_position.distance_to(at) > 9.0:
			p.place(at, 0.0)
		p.hp = 100.0
		Input.action_press("fwd")
		face(p.global_position + Vector3(randf_range(-1, 1), 0, randf_range(-1, 1)))
		await secs(0.8)
		Input.action_release("fwd")


# ---------------------------------------------------------------- an hour of whatever comes to mind

var did := {}


## Everybody does something else all the time, and every so often all stand still and compare what they see.
func l_roam() -> void:
	var mins := float(Settings.user_args.get("mins", "1"))
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([Settings.lan_name, Settings.user_args.get("seed", "1")])
	main.session.mission.events.set_physics_process(false)
	if host_:
		await until(func() -> bool: return net.nicks.size() >= int(Settings.user_args.get("n", "1")), 40.0, "all here")
	var t0 := Time.get_ticks_msec()
	var n := 1
	var last := Time.get_ticks_msec()
	var acts := ["drive", "drive", "drive", "hit", "carry", "tow", "spend", "food", "visit", "meet", "meet", "law", "crash", "push", "gun"]
	if Settings.user_args.has("only"):
		acts = str(Settings.user_args.only).split(",")
	while is_instance_valid(net):
		var a: String = acts[rng.randi() % acts.size()]
		did[a] = int(did.get(a, 0)) + 1
		if Settings.user_args.has("say"):
			print("     %.1f %s at %s" % [(Time.get_ticks_msec() - t0) * 0.001, a, p.where().round()])
		await call("_do_" + a, rng)
		if not is_instance_valid(net):
			return
		p.hp = 100.0
		if p.global_position.y < -40.0 or is_nan(p.global_position.x):
			check("fell out of the world after %s" % a, false)
			p.place(Vector3(20, 0.2, -38), 0.0)
		if Mates.me and Mates.me.jailed:
			await secs(1.0)
		if host_ and Time.get_ticks_msec() - last > 40000.0:
			mark("quiet%d" % n)
			marks["quiet%d" % n] = true
		if marks.has("quiet%d" % n):
			await _audit(n)
			n += 1
			last = Time.get_ticks_msec()
		if host_ and Time.get_ticks_msec() - t0 > mins * 60000.0:
			mark("over")
			await secs(0.5)
			return
		if marks.has("over"):
			return


func _things() -> Dictionary:
	var ents := {}
	for e: Ent in net.share.ents.values():
		if is_instance_valid(e.node):
			ents[e.id] = [e.owner, e.epoch, e.car, net.share._at(e).snapped(Vector3.ONE * 0.1), str(e.node.kind if e.car else e.node.role), Net.now() - e.given > 2500.0]
	var h := Hideout.data()
	var ids := func(l: Array) -> Array:
		var o := l.map(func(e: Dictionary) -> Array: return [int(e.get("id", 0)), str(e.get("kind", "")), int(e.get("room", 0))])
		o.sort()
		return o
	var plain := func(l: Array) -> Array:
		var o := l.map(func(e: Variant) -> String: return str(e))
		o.sort()
		return o
	return {"cash": Save.cash, "food": h.get("food", 0), "safe": h.get("safe", 0), "fix": plain.call(h.fix.keys().map(func(k: String) -> Array: return [k, h.fix[k]])), "garage": ids.call(Save.garage), "yard": ids.call(Save.yard), "parts": plain.call(Save.parts), "goods": plain.call(h.get("goods", [])) if h.get("goods") is Array else [], "guests": ids.call(h.guests), "ents": ents}


func _audit(n: int) -> void:
	for a: String in ["fwd", "back", "left", "right", "sprint", "interact", "shove"]:
		Input.action_release(a)
	if p.car:
		p.car.hold()
	mark("still%d_%d" % [n, net.id])
	await until(func() -> bool: return net.nicks.keys().all(func(w: int) -> bool: return marks.has("still%d_%d" % [n, w])), 40.0, "")
	await secs(3.0)
	var wrong := {}
	for turn in 2: # what is still wrong three seconds later is wrong
		var mine := _things()
		mark("saw%d_%d_%d" % [n, turn, net.id], mine)
		await until(func() -> bool: return net.nicks.keys().all(func(w: int) -> bool: return marks.has("saw%d_%d_%d" % [n, turn, w])), 15.0, "")
		var now_ := {}
		for w: int in net.nicks:
			if marks.has("saw%d_%d_%d" % [n, turn, w]):
				_compare(now_, w, mine, marks["saw%d_%d_%d" % [n, turn, w]], n, turn)
			else:
				now_["silent %d" % w] = "no word from him"
		var cars: Array = main.session.traffic.cars.filter(func(v: Variant) -> bool: return is_instance_valid(v) and not v.hitched)
		for i in cars.size():
			for k in range(i + 1, cars.size()):
				if cars[i].global_position.distance_to(cars[k].global_position) < 0.7:
					now_["pair %d %d" % [cars[i].get_instance_id(), cars[k].get_instance_id()]] = "two cars in one place, %s and %s at %s, ghosts %s %s" % [cars[i].kind, cars[k].kind, cars[i].global_position.round(), cars[i].ghost, cars[k].ghost]
		if turn == 0:
			wrong = now_
			if wrong.is_empty() and host_:
				pass
			await secs(3.0)
		else:
			for k: String in now_:
				if wrong.has(k):
					check("%d: %s: %s" % [n, k, now_[k]], false)
	await secs(0.5)


func _compare(now_: Dictionary, w: int, mine: Dictionary, his: Dictionary, n: int, turn: int) -> void:
	var name_ := Lobby.me.name_of(w)
	for k: String in mine:
		if k != "ents" and str(mine[k]) != str(his[k]):
			now_["%s %s" % [k, name_]] = "%s, there %s" % [str(mine[k]).left(150), str(his[k]).left(150)]
	var both := 0
	var worst := 0.0
	for id: int in mine.ents:
		var a: Array = mine.ents[id]
		if not his.ents.has(id):
			if a[0] == w and a[5]:
				now_["%d %s" % [id, name_]] = "%s is his, and he knows nothing of it" % a[4]
			continue
		var b: Array = his.ents[id]
		both += 1
		if a[0] != b[0] and a[5] and b[5]:
			now_["%d %s" % [id, name_]] = "%s belongs to %d here and to %d there (%d, %d)" % [a[4], a[0], b[0], a[1], b[1]]
		elif (a[0] == net.id or a[0] == w) and a[4] != b[4]:
			now_["%d %s" % [id, name_]] = "%s here and a %s there" % [a[4], b[4]]
		elif b[0] == w and a[0] == w and a[5] and p.where().distance_to(a[3]) < 90.0:
			var gap: float = a[3].distance_to(b[3])
			worst = maxf(worst, gap)
			if gap > 5.0:
				now_["%d %s" % [id, name_]] = "%s stands %.1f m off from where he has it, %s" % [a[4], gap, a[3]]
	if turn == 1:
		check("%d: compared with %s: $%d, %d things in common, worst %.1f m" % [n, name_, mine.cash, both, worst], true)


func _free_car(away := 60.0) -> Vehicle:
	var best: Vehicle = null
	for v: Variant in main.session.traffic.cars:
		if is_instance_valid(v) and v.driver == null and not v.hitched and v.ai == null and not v is Bike and v.hp > 20.0 and not v.is_police and v.linear_velocity.length() < 0.5 and v.global_position.y > -1.0 and v.global_position.distance_to(p.global_position) < away:
			if best == null or v.global_position.distance_to(p.global_position) < best.global_position.distance_to(p.global_position):
				best = v
	return best


func _into(v: Vehicle) -> bool:
	v.locked = false
	v.has_alarm = false
	p.place(v.door_pos(-1.0), 0.0)
	face(v.global_position)
	await secs(0.3)
	await until(func() -> bool: return p.prompt != "", 2.0, "")
	var had := "'%s' at %s, car at %s" % [p.prompt, p.where(), v.global_position]
	await tap("interact")
	await until(func() -> bool: return p.car == v, 1.5, "")
	if p.car != v and part == "break":
		print("     not in: %s; now '%s' at %s, action '%s'" % [had, p.prompt, p.where(), p.action])
	return p.car == v


func _do_drive(r: RandomNumberGenerator) -> void:
	if p.car == null:
		var v := _free_car()
		if v == null or not await _into(v):
			p.place(Vector3(r.randf_range(-150, 150), 0.2, City.street_z(r.randf_range(-250, 250)) + 6.0), 0.0) if p.car == null else null
			await secs(1.0)
			return
	if p.car and p.rides == 0:
		await drive_to(p.car.global_position + Vector3(r.randf_range(-140, 140), 0, r.randf_range(-140, 140)), r.randf_range(6.0, 14.0), r.randf_range(9.0, 26.0))
	if r.randf() < 0.5 and p.car and is_instance_valid(p.car):
		p.car.hold()
		await secs(0.3)
		await tap("interact")
		await secs(0.4)


func _foot() -> void:
	if p.car:
		p.car.hold()
		await secs(0.2)
		await tap("interact")
		await secs(0.5)


func _somebody() -> Npc:
	var best: Npc = null
	for n: Variant in main.session.crowd.npcs:
		if is_instance_valid(n) and n.role == "ped" and n.state in [Npc.S.WALK, Npc.S.WAIT, Npc.S.FLEE] and not n.keep and not n.guest and n.global_position.y > -1.0 and n.global_position.distance_to(p.global_position) < 60.0:
			if best == null or n.global_position.distance_to(p.global_position) < best.global_position.distance_to(p.global_position):
				best = n
	return best


func _do_hit(_r: RandomNumberGenerator) -> void:
	await _foot()
	var n := _somebody()
	if n == null or p.car:
		return
	p.place(n.global_position + n.global_basis.z * 0.9, 0.0)
	face(n.global_position)
	for i in 3:
		await tap("punch")
		await secs(0.35)
	if is_instance_valid(n) and n.state != Npc.S.DOWN:
		n.take_hit(300.0, p.global_position, false, true, false, "heavy")
	await secs(0.5)


func _do_carry(r: RandomNumberGenerator) -> void:
	await _foot()
	if p.car or p.haul.who:
		return
	var best: Npc = null
	for n: Variant in main.session.crowd.npcs:
		if is_instance_valid(n) and n.state == Npc.S.DOWN and n.lying_at().distance_to(p.global_position) < 50.0 and (best == null or n.lying_at().distance_to(p.global_position) < best.lying_at().distance_to(p.global_position)):
			best = n
	if best == null:
		return
	var at := best.lying_at()
	p.place(Vector3(at.x, at.y + 0.05, at.z + 0.7), 0.0)
	face(at)
	await secs(0.3)
	await press("shove", 0.1)
	await secs(1.4)
	if p.haul.who == null:
		return
	did["carried"] = int(did.get("carried", 0)) + 1
	await walk_to(p.global_position + Vector3(r.randf_range(-6, 6), 0, r.randf_range(-6, 6)), 4.0)
	await press("shove", 0.1)
	await secs(1.0)
	if p.haul.who:
		p.haul.drop()


func _do_tow(r: RandomNumberGenerator) -> void:
	var tr: Traffic = main.session.traffic
	if not is_instance_valid(tr.tow) or (tr.tow.driver != null and tr.tow.driver != p):
		return
	if p.car != tr.tow:
		await _foot()
		if p.car or not await _into(tr.tow):
			return
	if tr.tow.hitch.load == null:
		var v: Vehicle = null
		for c: Variant in tr.cars:
			if is_instance_valid(c) and c != tr.tow and c != tr.spare and c.driver == null and not c.hitched and c.ai == null and not c is Bike and c.linear_velocity.length() < 0.4 and c.global_position.distance_to(tr.tow.global_position) < 80.0 and (v == null or c.global_position.distance_to(tr.tow.global_position) < v.global_position.distance_to(tr.tow.global_position)):
				v = c
		if v == null:
			return
		var ahead := -v.global_basis.z
		_jump(tr.tow, v.global_position + ahead * (float(v.d.length) * 0.5 + float(tr.tow.d.length) * 0.5 + 0.5), ahead)
		await secs(0.6)
		await tap("shove")
		await until(func() -> bool: return tr.tow.hitch.state == TowHitch.S.HELD, 6.0, "")
	if tr.tow.hitch.load:
		did["towed"] = int(did.get("towed", 0)) + 1
	await drive_to(tr.tow.global_position + Vector3(r.randf_range(-100, 100), 0, r.randf_range(-100, 100)), 10.0, 13.0)
	if r.randf() < 0.6 and p.car == tr.tow and tr.tow.hitch.load:
		await press("handbrake", 1.2)
		await tap("shove")
		await secs(1.5)


func _do_spend(r: RandomNumberGenerator) -> void:
	for i in 4:
		Save.earn(r.randi_range(-60, 80), "Odds and ends")
		await secs(r.randf_range(0.0, 0.3))


func _do_food(r: RandomNumberGenerator) -> void:
	var h := Hideout.data()
	h.food = maxi(0, int(h.food) + (1 if r.randf() < 0.6 else -1))
	Save.parts.append({"name": "part %d" % (r.randi() % 5), "worth": 10})
	await secs(0.3)
	if Save.parts.size() > 3:
		Save.parts.remove_at(r.randi() % Save.parts.size())
	await secs(0.3)


func _do_visit(r: RandomNumberGenerator) -> void:
	await _foot()
	if p.car or p.haul.who:
		return
	var at: Vector3 = [Garage.BENCH + Vector3(1.5, 0.1, 1.5), Vector3(20, 0.2, -38), Waterfront.DESK + Vector3(0, 0.1, -1.5), Vector3(Rooms.box("diner").get_center().x, 0.2, Rooms.FRONT - 1.8), Vector3(-90, 0.2, -38), Vector3(120, 0.2, 60), Vector3(-200, 0.2, 210)][r.randi() % 7]
	p.place(at, 0.0)
	await secs(r.randf_range(1.5, 4.0))


func _do_meet(r: RandomNumberGenerator) -> void:
	var o: Nick = net.nicks.values()[r.randi() % net.nicks.size()] if not net.nicks.is_empty() else null
	if o == null or o.buf.is_empty():
		return
	if p.car and p.rides == 0 and p.car.hitch == null:
		var z := City.street_z(o.where().z)
		_jump(p.car, Vector3(o.where().x - 40.0, 0, z + 1.8), Vector3.RIGHT)
		await secs(0.4)
		await drive_to(o.where() + Vector3(20, 0, 0), 6.0, 24.0)
		return
	await _foot()
	if p.car or p.haul.who:
		return
	p.place(o.where() + Vector3(1.5, 0.1, 0.6), 0.0)
	await secs(0.4)
	if is_instance_valid(o) and o.car and r.randf() < 0.7: # along with him
		p.place((o.car as Vehicle).door_pos(1.0), 0.0)
		face(o.car.global_position)
		await secs(0.2)
		if p.prompt == "Ride along":
			await tap("interact")
			await secs(5.0)
			if p.car and p.rides > 0:
				did["rode"] = int(did.get("rode", 0)) + 1
				await tap("interact")
				await secs(0.4)
	else:
		await secs(1.0)


func _do_law(r: RandomNumberGenerator) -> void:
	Game.set_wanted(1 + r.randi() % 2)
	await _do_drive(r)
	await secs(3.0)
	Game.set_wanted(0)


func _do_crash(r: RandomNumberGenerator) -> void:
	if p.car and p.rides == 0:
		var v := _free_car(70.0)
		if v:
			_jump(p.car, v.global_position + Vector3(-14, 0, 0.4), Vector3.RIGHT)
			p.car.linear_velocity = Vector3(r.randf_range(10, 22), 0, 0)
			await secs(2.0)
	else:
		await _do_drive(r)


func _do_push(_r: RandomNumberGenerator) -> void:
	await _foot()
	var v := _free_car(40.0)
	if v == null or p.car:
		return
	p.place(v.global_position + v.global_basis.z * (float(v.d.length) * 0.5 + 0.5) + Vector3(0, 0.05, 0), v.rotation.y)
	await secs(0.3)
	Input.action_press("fwd")
	Input.action_press("shove")
	await secs(2.0)
	Input.action_release("fwd")
	Input.action_release("shove")


func _do_gun(_r: RandomNumberGenerator) -> void:
	await _foot()
	var n := _somebody()
	if n == null or p.car or p.haul.who:
		return
	Arms.own().arms = ["crowbar", "revolver"]
	Arms.own().carry = ["crowbar", "revolver"]
	Arms.own().shots = {"revolver": 30}
	Arms.own().gear["revolver"] = {"level": 0, "worn": 0, "in": 6}
	p.place(n.global_position + Vector3(6, 0.1, 0), 0.0)
	p.draw("revolver")
	await secs(0.5)
	for i in 2:
		if is_instance_valid(n):
			face(n.global_position + Vector3.UP * 0.2)
		await tap("punch")
		await secs(0.5)
	p.draw("")
	await secs(0.3)


## One car, two of them with a wrench. And one chair, with two asking the questions.
func l_strip() -> void:
	calm_all()
	var cr: Crimes = main.session.mission.crimes
	var ref := 0
	if host_:
		var v0: Vehicle = main.session.traffic.spawn("sedan", Transform3D(Basis.IDENTITY, Garage.bay(1) + Vector3.UP * 0.07), Color(0.1, 0.1, 0.2), {})
		v0.stolen = true
		v0.locked = false
		await secs(0.6)
		p.place(Garage.BENCH + Vector3(1.0, 0.1, 1.0), 0.0)
		cr.begin("chop", {"car": v0})
		await secs(0.5)
		ref = net.share.ref_of(v0)
		mark("ref", ref)
	else:
		p.place(Garage.BENCH + Vector3(-1.0, 0.1, 1.0), 0.0)
		await wait_for("ref")
		ref = marks.ref
	var v := net.share.holder(ref) as Vehicle
	if not host_:
		p.place(v.global_position + Vector3(2.2, 0.1, 0), PI * 0.5)
		await until(func() -> bool: return Bench.open_to(p) == v, 5.0, "somebody is at it")
		await secs(0.2)
		print("     prompt '%s'" % p.prompt)
		cr.begin("chop", {"car": v})
	await secs(1.0)
	await together("both")
	await secs(1.2)
	var c := cr.active as CrimeChop
	var at_first := c.parts.size()
	check("%d pieces to take, both see the other: %s" % [at_first, Bench.others(v)], Bench.others(v).size() == 1)
	await together("a")
	# both the same wheel in the same moment
	var w: Dictionary = c.parts.filter(func(q: Dictionary) -> bool: return q.kind == "wheel")[0]
	if not w.off:
		c._off(w)
	await secs(1.2)
	mark("wheel", is_instance_valid(w.get("piece")))
	await wait_for("wheel")
	check("the wheel: one of us has it (me %s, the other %s)" % [is_instance_valid(w.get("piece")), marks.wheel], is_instance_valid(w.get("piece")) != marks.wheel)
	if is_instance_valid(w.get("piece")):
		c._shelve(w.piece)
	await secs(0.6)
	check("one wheel off: %d" % int(v.get_meta("wheels_off", 0)), int(v.get_meta("wheels_off", 0)) == 1)
	await together("b")
	# each his own end of the list
	for i in 60:
		if not is_instance_valid(c) or cr.active != c:
			break
		var left := c.parts.filter(func(q: Dictionary) -> bool: return not q.off and c._ready_for(q))
		if left.is_empty():
			break
		var e: Dictionary = left[0] if host_ else left[-1]
		c._off(e)
		await secs(0.15)
		if is_instance_valid(e.get("piece")):
			c._shelve(e.piece)
		await secs(0.15)
	await until(func() -> bool: return cr.active == null, 6.0, "done with it")
	await secs(1.5)
	await together("c")
	mark("made", [c.stocked if is_instance_valid(c) else -1, Save.parts.size()])
	await wait_for("made")
	check("on the bench: %d for %d pieces, there %d" % [Save.parts.size(), at_first, marks.made[1]], Save.parts.size() == marks.made[1] and absi(Save.parts.size() - at_first) <= 1)
	await secs(2.0)
	if not is_instance_valid(v):
		print("     the car is gone already")
	else:
		check("the rest of it goes away: paid %s, ghost %s" % [v.has_meta("paid"), v.ghost], v.has_meta("paid"))
	await together("d")
	# the chair
	var chair := Warehouse.at(Furnish.CHAIR.x + 1.2, Furnish.CHAIR.y - 1.0, Warehouse.HIGH + 0.05)
	p.place(chair, 0.0)
	await secs(1.5)
	if host_:
		var g: Dictionary = Hideout.data().guests[0]
		Hideout.me.guests.shake(g)
		await secs(0.5)
		var s := cr.active as CrimeShakedown
		check("asking: %s" % s, s != null)
		if s == null:
			return
		var was := s.pressure
		mark("asks")
		await until(func() -> bool: return s.has_meta("bad"), 14.0, "he leans on them too")
		check("it helps: %.2f, was %.2f" % [s.pressure, was], s.pressure > was + 0.1)
		mark("lean")
		await wait_for("no")
		await until(func() -> bool:
			if is_instance_valid(s):
				s.choose("stop")
			return cr.active == null, 14.0, "stopped")
	else:
		await wait_for("asks")
		await secs(1.0)
		face(guest_no(900).global_position if guest_no(900) else chair)
		print("     prompt '%s'" % p.prompt)
		Input.action_press("shove")
		await wait_for("lean", 14.0)
		Input.action_release("shove")
		Hideout.me.guests.shake(Hideout.data().guests[0])
		await secs(0.3)
		check("one at a time asks", cr.active == null)
		mark("no")
	await together("e")


## The pier with two of them: one ship, one container, one crane.
func l_pier() -> void:
	calm_all()
	var d := Docks.me
	var W := Waterfront
	var c := Crane.me
	if host_:
		Save.cash = 20000
		Docks.data().entry = Docks.data().no
		Docks.data().clock = 700.0
		main.weather.change = 1e9
		main.weather.set_kind("fog")
	p.place(W.DESK + Vector3(0.6 if host_ else -0.6, 0.05, -1.0), 0.0)
	await secs(5.0)
	await together("a")
	var men: int = main.session.crowd.npcs.filter(func(n: Variant) -> bool: return is_instance_valid(n) and n.global_position.distance_to(W.DESK) < 7.0).size()
	check("one clerk: %d. boss %d, me %d" % [men, Wharf.me.boss, net.id], men == 1 and Wharf.me.boss != 0)
	check("he is in the book: %s, %d guards" % [d.folk.get("clerk"), d.guards.size()], is_instance_valid(d.folk.get("clerk")) and d.guards.size() == 2)
	check("the weather: %s" % main.weather.kind, main.weather.kind == "fog")
	if not host_:
		d.rent(3)
	await until(func() -> bool: return is_instance_valid(d.mine), 4.0, "the container is there")
	await secs(1.0)
	mark("box", d.mine.global_position)
	await wait_for("box")
	check("in the same place: %s" % d.mine.global_position, marks.box.distance_to(d.mine.global_position) < 0.3)
	# the guest drives one in
	if not host_:
		var v: Vehicle = main.session.traffic.spawn("sedan", Transform3D(d.mine.global_basis, d.mine.to_global(Vector3(0, 0.15, 1.0))), Color(0.4, 0.1, 0.1), {})
		v.locked = false
		v.stolen = true
	await until(func() -> bool: return Docks.data().box.cars.size() == 1, 6.0, "strapped down")
	await secs(1.0)
	check("shown in it: %d" % d.mine.shown.size(), d.mine.shown.size() == 1)
	await together("b")
	# the host shuts the doors and takes it up with the crane
	if host_:
		Docks.data().box.shut = true
		await secs(1.5)
		p.place(c.to_global(Crane.SEAT + Vector3(0.2, 0.03, 0.3)), PI)
		await secs(0.4)
		check("prompt '%s'" % p.prompt, p.prompt == "Work the crane")
		await press("interact", 0.1)
		c.set_at(d.mine.global_position + Vector3(0, Crane.tall(d.mine) + 0.1, 0))
		await secs(0.5)
		await press("shove", 0.1)
		check("on the grab", c.load == d.mine)
		Input.action_press("sprint")
		await secs(1.6)
		Input.action_release("sprint")
		await secs(1.0)
		mark("up", [c.at(), d.mine.global_position])
		await wait_for("seen")
		var x := c.position.x
		Input.action_press("left")
		await secs(1.5)
		Input.action_release("left")
		await secs(1.0)
		print("     moved %.1f" % (c.position.x - x))
		await press("shove", 0.1)
		await secs(3.0)
		await press("interact", 0.1)
		await secs(1.0)
		check("out of the seat", not c.seated)
		mark("down", d.mine.global_position)
	else:
		await wait_for("up", 25.0)
		await secs(0.5)
		check("the crane here too: %s, there %s" % [c.at(), marks.up[0]], c.at().distance_to(marks.up[0]) < 0.5)
		check("and the container on it: %.1f high" % d.mine.global_position.y, d.mine.global_position.distance_to(marks.up[1]) < 0.7 and d.mine.global_position.y > 2.0)
		check("doors shut: %.1f" % d.mine.shut, d.mine.shut > 0.9)
		p.place(c.to_global(Crane.SEAT + Vector3(0.2, 0.03, 0.3)), PI)
		await secs(0.4)
		check("the seat is taken: '%s'" % p.prompt, p.prompt == "Hosty is working the crane")
		p.place(W.DESK + Vector3(-0.6, 0.05, -1.0), 0.0)
		mark("seen")
		await wait_for("down", 25.0)
		await secs(1.5)
		check("set down: %s, there %s" % [d.mine.global_position, marks.down], d.mine.global_position.distance_to(marks.down) < 0.3)
		check("the book says so: %s" % Docks.data().box.at, Docks.data().box.at.distance_to(marks.down) < 0.3)
	await together("c")
	# the guest lifts the host's car, with the host in it
	if host_:
		var v: Vehicle = main.session.traffic.spawn("sedan", Transform3D(Basis.IDENTITY, Vector3(14, 0.2, W.QUAY - 14.0)), Color(0.1, 0.3, 0.1), {})
		v.locked = false
		v.stolen = true
		v.keep = true
		await secs(1.0)
		p.car = null
		p.sit_in(v) if p.has_method("sit_in") else null
		mark("car", net.share.ent(v).id)
		await wait_for("hangs", 25.0)
		await secs(0.4)
		check("hanging at %.1f" % v.global_position.y, v.global_position.y > 1.8)
		mark("low")
		await wait_for("let", 15.0)
		await secs(1.5)
		check("down again at %.1f" % v.global_position.y, v.global_position.y < 0.6)
		v.keep = false
	else:
		await wait_for("car", 15.0)
		var v := net.share.vehicle(marks.car)
		p.place(c.to_global(Crane.SEAT + Vector3(0.2, 0.03, 0.3)), PI)
		await secs(0.4)
		await press("interact", 0.1)
		c.set_at(v.global_position + Vector3(0, float(v.d.height) + 0.2, 0))
		await secs(0.6)
		print("     prompt '%s'" % p.prompt)
		await press("shove", 0.1)
		await until(func() -> bool: return c.load == v, 4.0, "it's on my grab now")
		Input.action_press("sprint")
		await secs(1.6)
		Input.action_release("sprint")
		await secs(1.0)
		mark("hangs")
		await wait_for("low")
		await press("shove", 0.1)
		await secs(2.0)
		await press("interact", 0.1)
		mark("let")
	await together("d")
	# she sails
	var cash := Save.cash
	if host_:
		Docks.data().clock = 3.0
	await until(func() -> bool: return Docks.data().box.is_empty(), 12.0, "gone with the ship")
	await secs(2.5)
	check("paid: $%d" % (Save.cash - cash), Save.cash - cash > 300)
	check("no container here any more: %s" % [d.mine], d.mine == null)
	mark("ship", d.ship.position.x)
	await wait_for("ship")
	check("the ship at %.1f, there %.1f" % [d.ship.position.x, marks.ship], absf(d.ship.position.x - marks.ship) < 3.0)


## Danny and his four bosses.
func l_bosses() -> void:
	calm_all()
	p.place(Helper.POST + Vector3(-2.0, 0.05, 2.0 if host_ else 1.0), 0.0)
	var heard := []
	Game.subtitle.connect(func(_w: String, t: String, _s: float) -> void: heard.append(t))
	await secs(4.0)
	await together("a")
	if host_:
		check("he has something to say", Bosses.me._him() != null)
		for q: String in ["two", "many", "wait"]:
			Bosses.me.say(q)
			await secs(1.0)
	else:
		await secs(4.0)
	mark("heard", heard)
	await wait_for("heard")
	print("     ", heard)
	var mine_: Array = heard.filter(func(t: String) -> bool: return Bosses.LINES.values().any(func(l: Array) -> bool: return t in l))
	check("both heard it: %d" % mine_.size(), mine_.size() >= 3 and mine_.all(func(t: String) -> bool: return t in marks.heard))
	await together("b")
	if not host_:
		Homes.ask("come")
		await until(func() -> bool: return Helper.me.side.out, 6.0, "he comes along")
	else:
		await until(func() -> bool: return Homes.me.lent_to != 0, 8.0, "he is out with %d" % Homes.me.lent_to)
		await secs(1.5)
		print("     ", heard.slice(-3))


## A race for the cup: the host opens it, the other comes to the line. Both drive by jumping from corner to corner.
func l_cup() -> void:
	calm_all()
	main.session.police.set_physics_process(false)
	var s := {}
	for x in range(-4, 5):
		for z in range(-4, 5):
			for q: Dictionary in Jobs.spots(main.session.city, Vector2i(x, z)):
				if q.kind == "race" and (s.is_empty() or q.at.length() < s.at.length()):
					s = q
	var from := Cup.corner_at(s.at)
	var spot := Cup.crossing(from)
	var tr: Traffic = main.session.traffic
	p.place(spot + Vector3(20.0 if host_ else 40.0, 0.2, 9.5), 0.0)
	main.session.city.stream(spot)
	await secs(3.0)
	var v := tr.spawn("sports" if host_ else "muscle", Transform3D(Basis.IDENTITY, spot + Vector3(0, 0.1, 14.0 if host_ else 24.0)), Color.RED, {})
	v.locked = false
	p._enter(v)
	v.engine_on = true
	await secs(2.0)
	await together("there")
	var cup := Cup.me
	if host_:
		var route: Array = []
		for w: Vector2i in [Vector2i(1, 0), Vector2i(1, 1), Vector2i(0, 1), Vector2i(-1, 1), Vector2i(-1, 0)]:
			route.append(from + w * (1 if from.x < 3 else -1))
		cup.begin(from, route)
	await until(func() -> bool: return cup.phase == "open" and cup.in_it(), 8.0, "in it")
	check("five corners: %s" % [cup.stops.map(func(q: Vector3) -> Vector2i: return Cup.corner_at(q))], cup.stops.size() == 5)
	await until(func() -> bool: return cup.riders.size() == 2, 6.0, "two of us")
	await secs(0.5)
	_jump(v, cup.slot(int(cup.riders[net.id].slot)), cup.dir)
	await until(func() -> bool: return cup.phase in ["count", "run"], 10.0, "the count starts")
	check("four on the grid: %d" % cup.riders.size(), cup.riders.size() == 4)
	await until(func() -> bool: return cup.phase == "run" and Net.common() > cup.until, 8.0, "go")
	await secs(1.0)
	check("still beside the other: %.1f m" % other().where().distance_to(p.where()), other().where().distance_to(p.where()) < 30.0)
	for i in 5:
		await secs(1.4 if host_ else 1.9)
		_jump(v, cup.stops[i], Vector3.RIGHT)
		await secs(0.4)
	check("home: %s" % Cup.words(cup.riders[net.id].time if cup.in_it() else 0.0), not cup.in_it() or cup.riders[net.id].time > 0.0)
	await until(func() -> bool: return cup.phase == "", 40.0, "over")
	await secs(1.5)
	var d := Cup.data()
	print("     ", d)
	mark("d", d)
	await wait_for("d")
	check("the same list on both, the cup is the host's", str(marks.d) == str(d) and d.cup == "Hosty" and d.times[d.last[0]].size() == 2)
	check("I can do something else now", main.session.mission.jobs.job.is_empty())


## Eight lent cars, two of them ours. --kinds of car: --mine= --his=
func l_derby() -> void:
	calm_all()
	p.place(Derby.at(Derby.DESK.x - 0.5 + (0.0 if host_ else 1.4), Derby.DESK.z + 0.6, 0.3), 0.0)
	var d := Derby.me
	await secs(6.0)
	var cash := Save.cash
	await together("there")
	if host_:
		check("the desk: '%s'" % p.prompt, p.prompt.begins_with("Demolition derby"))
		d._sign(str(Settings.user_args.get("mine", "sedan")))
		check("the list is open", d.phase == "open" and d.list.size() == 1)
		await until(func() -> bool: return d.list.size() == 2, 12.0, "he is on it too")
		await secs(0.4)
		check("the desk: '%s'" % p.prompt, p.prompt.begins_with("Start now"))
		await tap("shove")
	else:
		await until(func() -> bool: return d.phase == "open", 10.0, "I hear of it")
		await secs(0.4)
		check("the desk: '%s'" % p.prompt, p.prompt.begins_with("Sign up too"))
		d._sign(str(Settings.user_args.get("his", "wagon")))
	await until(func() -> bool: return d.phase == "run", 12.0, "it begins")
	await until(func() -> bool: return Derby.riding(p), 5.0, "I sit in one")
	var me_ := d.mine()
	var v := p.car
	await secs(2.0)
	var all := range(d.list.size()).map(func(i: int) -> Vehicle: return d.car(i))
	check("eight on the mud: %d" % all.filter(func(q: Vehicle) -> bool: return q != null).size(), not null in all)
	check("standing on it: %.2f" % v.global_position.y, absf(v.global_position.y - 0.15) < 0.3 and Derby.in_mud(v.global_position))
	await together("ready")
	await until(func() -> bool: return Net.common() > d.until, 8.0, "go")
	var a := DerbyDriver.new() # somebody has to drive
	var far := 0.0
	var last := p.where()
	var t := 0.0
	var outside := 0
	add_child(a)
	a.set_physics_process(false)
	a.v = v
	while d.phase == "run" and t < 150.0:
		await get_tree().physics_frame
		t += 1.0 / 60.0
		if p.car == v and is_instance_valid(v) and not d.list[me_].out:
			a._physics_process(1.0 / 60.0)
			_axis("gas", "brake", v.throttle - v.brake)
			_axis("left", "right", v.steer)
			far += p.where().distance_to(last)
			last = p.where()
		else:
			release()
		for i in d.list.size():
			var q := d.car(i)
			if q and not Derby.in_mud(q.global_position):
				outside += 1
	release()
	check("over in %.0f s: %s" % [t, d.list.map(func(e: Dictionary) -> String: return "%s %d%s" % [e.name, e.place, "+%d" % e.hits if e.hits else ""])], d.phase == "over")
	check("I drove %.0f m" % far, far > 20.0)
	check("nobody left the mud: %d" % outside, outside < 30)
	check("nobody hurt, nobody wanted: %.0f, %d" % [p.hp, Game.wanted], p.hp > 90.0 and Game.wanted == 0)
	mark("order", d.list.map(func(e: Dictionary) -> Array: return [e.name, e.place, e.hits]))
	await wait_for("order")
	check("the same order on both", marks.order == d.list.map(func(e: Dictionary) -> Array: return [e.name, e.place, e.hits]))
	await until(func() -> bool: return d.phase == "", 14.0, "cleared")
	await secs(0.6)
	check("on foot by the desk, %.1f m" % p.global_position.distance_to(Derby.at(Derby.DESK.x, Derby.DESK.z)), p.car == null and not Derby.in_mud(p.global_position))
	check("the lent cars are gone", main.session.traffic.cars.filter(func(q: Variant) -> bool: return is_instance_valid(q) and q.has_meta("derby")).is_empty())
	await secs(1.0)
	mark("cash", Save.cash)
	await wait_for("cash")
	check("the same money: $%d, was $%d" % [Save.cash, cash], Save.cash == marks.cash)


func calm_all() -> void:
	main.session.mission.events.set_physics_process(false)
	main.session.police.checks.clear()


func _out() -> void:
	p.place(p.car.global_position + Vector3(3, 0.2, 0), 0.0) if p.car == null else await _afoot(p.car.global_position + Vector3(3, 0.2, 0))


func _begin_crime(kind: String) -> Crime:
	var m: Mission = main.session.mission
	var s := {}
	for q: Dictionary in m.crimes.spots:
		if q.kind == kind:
			s = q
			break
	if kind == "money":
		var tr: Train = null
		await _afoot(Under.spot(0, Vector3(-3.0, UnderBuild.P + 0.1, 4.0)))
		Under.own().rest = 0.0
		for i in 80:
			await secs(0.25)
			for t in Under.me.trains:
				if t.money and not t.cars.is_empty():
					tr = t
			if tr:
				break
		check("a yellow car is on: %s" % tr, tr != null)
		if tr == null:
			return null
		for i in 60: # he rides along two cars ahead of it
			tr.late = 0.0
			if tr.live:
				break
			p.place(Under.at(tr.s).origin + Vector3(0, UnderBuild.P + 0.1, 0), 0.0)
			await secs(0.2)
		p.place(tr.cars[3].global_transform * Vector3(3.0, 0.1, 0.0), 0.0)
		await secs(1.0)
		p.place(tr.cars[3].global_transform * Vector3(3.0, 0.1, 0.0), 0.0)
		m.crimes.begin("money", {"train": tr}, s)
		return m.crimes.active
	if s.is_empty() and kind != "shakedown":
		return null
	if kind == "shakedown":
		Hideout.me.guests.shake(Hideout.data().guests[0])
		return m.crimes.active
	var o := s.duplicate()
	if kind == "hijack":
		o.to = Vector3(s.at.x + 200.0 * (1.0 if s.at.x < 0.0 else -1.0), 0, City.street_z(s.at.z))
	if kind in ["hijack", "armored"]:
		o.at = Police.street_spot(s.at + Vector3(City.PX, 0, City.PZ), true)
	await _afoot((s.at as Vector3) + (s.get("out", Vector3.BACK) as Vector3) * 2.5)
	await secs(1.0)
	if kind == "bank":
		_jump(main.session.traffic.tow, Bank.at(-14.0, -6.5, 0.0), Bank.way(1, 0))
	m.crimes.begin(kind, o, s)
	return m.crimes.active


# ---------------------------------------------------------------- 5.1: the seven upgrades, with three of them in the house

func _name_() -> String:
	return Settings.lan_name


## Waits until everybody is this far.
func all_at(tag_: String, limit := 40.0) -> void:
	mark("%s:%s" % [tag_, _name_()])
	await until(func() -> bool: return not is_instance_valid(net) or net.nicks.keys().size() <= marks.keys().filter(func(k: String) -> bool: return k.begins_with(tag_ + ":")).size(), limit, "" if limit > 0.0 else tag_)


## The same thing asked of every PC: each says what it has, and all must say the same.
func agreed(tag_: String, v: Variant) -> void:
	marks["%s:%s" % [tag_, _name_()]] = v
	mark("%s:%s" % [tag_, _name_()], v)
	await until(func() -> bool: return not is_instance_valid(net) or marks.keys().filter(func(k: String) -> bool: return k.begins_with(tag_ + ":")).size() > net.nicks.size(), 25.0, "")
	if not is_instance_valid(net):
		return
	var all: Array = marks.keys().filter(func(k: String) -> bool: return k.begins_with(tag_ + ":")).map(func(k: String) -> Variant: return marks[k])
	check("all %d agree on %s: %s" % [all.size(), tag_, all[0] if all.all(func(q: Variant) -> bool: return str(q) == str(all[0])) else all], all.size() == net.nicks.size() + 1 and all.all(func(q: Variant) -> bool: return str(q) == str(all[0])))


func l_upgrades() -> void:
	calm_all()
	var h := Hideout.me
	var me := _name_()
	var said: Array = []
	Game.notice.connect(func(t: String) -> void: said.append(t))
	var up := func(u: float, v: float) -> Vector3: return Warehouse.at(u, v, Warehouse.ROOF + 0.05)
	await until(func() -> bool: return net.nicks.size() >= int(Settings.user_args.get("n", "2")), 30.0, "everybody is there")
	if host_:
		Lobby.me.ask_from = 99999
	await secs(3.0)
	await all_at("start")
	# bought by one of the guests, two of them by the other at the same moment
	p.place(up.call(12.0, 9.0) + Vector3(randf(), 0, randf()), 0.0)
	if me == "Joey":
		for q: String in ["tunnel", "bridges", "lookout", "floods"]:
			check("bought %s" % q, h._improve(q))
	elif me == "Mia":
		for q: String in ["antenna", "hangout", "switch"]:
			check("bought %s" % q, h._improve(q))
	await secs(4.0)
	await agreed("what is there", [Tunnel.built(), Bridges.built(), Lookout.built(), Floods.built(), Antenna.built(), Hangout.built(), Blackout.built()])
	check("and stands here: all seven", Tunnel.me and Bridges.me and Lookout.me and Floods.me and Antenna.me and Hangout.me and Blackout.me)
	await agreed("the money", Save.cash)
	# the shelf, by its own handle
	if me == "Joey":
		p.place(Vector3((Tunnel.X0 + Tunnel.X1) * 0.5, 0.05, Tunnel.WALL + 1.1), 0.0)
		await secs(1.0)
		check("prompt '%s'" % p.prompt, p.prompt == "Push the shelf aside")
		mark("shelf")
		await tap("interact")
		await secs(0.6)
		check("open", Tunnel.me.open)
	else:
		await wait_for("shelf")
		check("he pushes the shelf, and it opens here", await until(func() -> bool: return Tunnel.me.open, 2.0, ""))
	await all_at("shelf2")
	if me == "Joey": # and stays open while somebody is in it, on every PC
		p.place(Vector3((Tunnel.X0 + Tunnel.X1) * 0.5, 0.05, Tunnel.WALL - 0.2), 0.0)
	await secs(4.0)
	check("nobody is squeezed: open %s" % Tunnel.me.open, Tunnel.me.open)
	await all_at("shelf3")
	if me == "Joey":
		p.place(Tunnel.DOOR + Vector3(-1.62, 0.05, 3.4), 0.0)
		await secs(1.2)
		check("prompt '%s'" % p.prompt, p.prompt == "Lock the door to the trains")
		await tap("shove")
	await secs(4.0)
	check("shut behind him", not Tunnel.me.open)
	await agreed("the lock down there", Tunnel.book().lock)
	# somebody stands on the planks while the host pulls them in
	if me == "Mia":
		p.place(Vector3(0.0, 10.4, Bridges.ALLEY), 0.0)
	await secs(2.0)
	await all_at("planks")
	if host_:
		check("not while she is on it", not Bridges.me.set_out("planks", false) and Bridges.book().planks)
	await secs(1.0)
	if me == "Mia":
		check("still up there: %s" % p.where().snapped(Vector3.ONE * 0.1), p.where().y > 9.0)
		p.place(up.call(12.0, 9.0), 0.0)
	await secs(1.5)
	await all_at("planks2")
	if host_:
		check("now it goes", Bridges.me.set_out("planks", false))
	await secs(5.0)
	await agreed("the bridges", [Bridges.book().steel, Bridges.book().planks, Bridges.me.planks])
	var steel_was: bool = Bridges.book().steel
	await all_at("steel")
	if me == "Joey": # a friend works the stairway from beside it
		p.place(Vector3(37.0, Warehouse.ROOF + 0.05, 6.5), 0.0)
		await secs(0.6)
		face(p.global_position + Vector3(3, 0, 0))
		await secs(0.4)
		check("prompt '%s'" % p.prompt, p.prompt.contains("the stairway"))
		await tap("interact")
	await secs(5.0)
	check("the stairway has moved: %.1f" % Bridges.me.steel, Bridges.book().steel != steel_was and Bridges.me.steel == (0.0 if steel_was else 1.0))
	await agreed("the stairway", [Bridges.book().steel, Bridges.me.steel])
	# the lookout: one of them looks, the other sends Danny up
	if me == "Joey":
		p.place(up.call(Lookout.STAND.x, Lookout.STAND.y + 0.25), 0.0)
		face(RoofSet.at(Lookout.STAND.x, 0.0))
		await secs(0.8)
		await tap("interact")
		await secs(0.5)
		check("looks through the glasses", Lookout.watching)
	elif me == "Mia":
		Lookout.post(true)
	await secs(2.0)
	await agreed("who keeps watch", Lookout.book().danny)
	check("Danny goes up there", await until(func() -> bool: return is_instance_valid(Helper.me.man) and Helper.me.man.global_position.y > Warehouse.ROOF - 0.3, 60.0, ""))
	if me == "Joey":
		Lookout.me.leave()
	await all_at("danny", 70.0)
	# two switches for the same floodlights, at the same moment
	if me == "Joey" or me == "Mia":
		var q: Vector3 = Floods.SWITCH[0 if me == "Joey" else 1]
		p.place(Vector3(q.x, 0.05, q.z + 0.9) if me == "Mia" else Vector3(q.x, Warehouse.ROOF + 0.05, q.z + 0.9), 0.0)
		face(q)
		await secs(1.0)
		print("     prompt '%s'" % p.prompt)
	await all_at("floods")
	if not host_:
		await tap("interact")
	await secs(2.0)
	await agreed("the floodlights", Floods.is_on())
	await all_at("floods2")
	if me == "Mia":
		Floods.turn(true)
		Floods.smash(2)
	await secs(2.0)
	await agreed("the lamps", [Floods.is_on(), Floods.book().broken.map(func(x: Variant) -> int: return int(x))])
	if me == "Joey":
		Floods.mend()
	await secs(2.0)
	await agreed("after mending", [Floods.book().broken.map(func(x: Variant) -> int: return int(x)), Save.cash])
	# a false call
	said.clear()
	if me == "Mia":
		Antenna.lie(Vector3(-45.2, 0, 34.0), "Shots fired")
	await secs(2.0)
	await agreed("the false calls", [int(Antenna.book().lies), Antenna.book().last])
	check("everybody hears how it went: %s" % str(said), said.any(func(t: String) -> bool: return t.begins_with("They")))
	# one chair for two, and the grill
	p.place(up.call(24.0 + (0.0 if me == "Joey" else 1.5), 10.6), 0.0)
	await secs(1.0)
	if me == "Joey":
		h.set_meta("x", 0)
		Hangout.me._down(p, 0)
	await secs(2.0)
	await all_at("chair")
	check("the chair is taken: %s" % Hangout.taken(0), Hangout.taken(0) == (me != "Joey"))
	if host_:
		Hangout.cook()
	await secs(1.0)
	check("something is on the grill here too", Hangout.me.pan > 0.0)
	if me == "Mia":
		Hangout.book().radio = 2
	await secs(2.0)
	await agreed("the station", int(Hangout.book().radio))
	if me == "Joey":
		Hangout.me._up(p)
	# the switch: two at the same lever, somebody else on the roof
	var before: Array = [bool(Hideout.data().get("barred", false)), Floods.is_on(), bool(Bridges.book().steel), bool(Bridges.book().planks)]
	if host_:
		p.place(up.call(12.0, 9.0), 0.0)
	else:
		p.place(Warehouse.at(5.1 if me == "Joey" else 5.7, 9.1, Warehouse.HIGH), 0.0)
		face(Warehouse.at(Blackout.AT.x, Blackout.AT.y, Warehouse.HIGH + 1.4))
		await secs(1.0)
		await tap("interact")
		await secs(0.4)
		check("prompt '%s'" % p.prompt, p.prompt == "Pull it down")
	await all_at("lever")
	if not host_:
		await tap("interact")
	await secs(9.0)
	await agreed("the switch", [Blackout.is_on(), Hideout.data().barred, Floods.is_on(), Bridges.book().steel, Bridges.book().planks])
	check("dark here: %d lamps out" % Blackout.me.gone(), Blackout.me.gone() > 5)
	check("and Danny is off work or on watch: '%s'" % [Helper.status()], true)
	await all_at("dark")
	# one goes down into the tunnel, and pulls it up again from there on the third PC
	if me == "Joey":
		p.place(Tunnel.DOOR + Vector3(-1.0, 0.05, 4.4), 0.0)
	await secs(2.0)
	await all_at("dark2")
	if host_:
		await secs(0.5)
		Blackout.pull(false)
	await secs(10.0)
	await agreed("everything as it was", [Blackout.is_on(), [bool(Hideout.data().get("barred", false)), Floods.is_on(), bool(Bridges.book().steel), bool(Bridges.book().planks)]])
	check("and that is how it was: %s" % str(before), before == [bool(Hideout.data().get("barred", false)), Floods.is_on(), bool(Bridges.book().steel), bool(Bridges.book().planks)])
	check("light again: %d out" % Blackout.me.gone(), Blackout.me.gone() == 0)
	await all_at("light")
	# somebody leaves while he is in the tunnel, and comes back
	var many := net.nicks.size()
	if me == "Joey":
		await secs(1.0)
		await main.lobby.leave()
		await get_tree().create_timer(4.0).timeout
		check("at the title", main.lobby.net == null and Game.mode == Game.Mode.TITLE)
		await main.lobby.join("127.0.0.1", int(Settings.user_args.get("port", str(Net.PORT))), "")
		await until(func() -> bool: return main.session != null and main.lobby.net != null and main.lobby.net.ledger != null, 40.0, "back in")
		_knobs()
		p = main.session.player
		await secs(3.0)
		check("at a place one can stand: %s" % p.where().snapped(Vector3.ONE * 0.1), p.grounded and p.where().y > -12.0)
		check("all seven are there", Tunnel.built() and Bridges.built() and Lookout.built() and Floods.built() and Antenna.built() and Hangout.built() and Blackout.built())
	else:
		check("he is gone", await until(func() -> bool: return net.nicks.size() == many - 1, 12.0, ""))
		check("the game goes on", main.session != null and Game.mode == Game.Mode.PLAY)
		await until(func() -> bool: return net.nicks.size() == many, 60.0, "and back")
	await secs(4.0)
	for k: String in marks.keys():
		if k.begins_with("last") or k.begins_with("sum"):
			marks.erase(k)
	await agreed("last look", [Blackout.is_on(), Hideout.data().fix.keys().size(), Save.cash, Tunnel.book().lock])
	await secs(1.0)


## The host goes to the other end of town and comes back, twice, while the guest stays by the cars. They are still the same ones.
func l_far() -> void:
	calm_all()
	var tr: Traffic = main.session.traffic
	var cars := func() -> int: return tr.cars.filter(func(v: Variant) -> bool: return is_instance_valid(v) and v.kind != "tow" and (Garage.inside(v.global_position) or Garage.me.in_yard(v.global_position))).size()
	await secs(3.0)
	await all_at("start")
	check("written down %d and %d, standing here %d" % [Save.garage.size(), Save.yard.size(), cars.call()], Save.garage.size() == 5 and Save.yard.size() == 1 and cars.call() == 6)
	for turn in 2:
		if host_:
			p.place(Vector3(CityFar.x, 0.2, CityFar.z), 0.0)
			await secs(7.0)
			print("     from here %d of them can be seen" % cars.call())
			mark("away%d" % turn)
			await wait_for("been%d" % turn)
			p.place(Vector3(17.0, 0.15, -8.0), 0.0)
			await secs(7.0)
		else:
			p.place(Vector3(20.0 - turn * 3.0, 0.15, 12.0 - turn * 20.0), 0.0)
			await wait_for("away%d" % turn)
			await secs(1.0)
			mark("been%d" % turn)
			await secs(7.0)
		await all_at("back%d" % turn)
		check("back again: written down %d and %d, standing here %d" % [Save.garage.size(), Save.yard.size(), cars.call()], Save.garage.size() == 5 and Save.yard.size() == 1 and cars.call() == 6)
		if host_:
			var known: int = tr.cars.filter(func(v: Variant) -> bool: return is_instance_valid(v) and (v.has_meta("slot") or v.has_meta("yard"))).size()
			check("and each is the one in the book: %d" % known, known == 6)
	if host_: # he leaves while the host is far off: they are not lost
		p.place(Vector3(CityFar.x, 0.2, CityFar.z), 0.0)
		await secs(7.0)
		mark("last")
		await until(func() -> bool: return net.nicks.is_empty(), 20.0, "he is gone")
		p.place(Vector3(17.0, 0.15, -8.0), 0.0)
		await secs(3.0)
		check("alone again: written down %d and %d, standing here %d" % [Save.garage.size(), Save.yard.size(), cars.call()], Save.garage.size() == 5 and Save.yard.size() == 1 and cars.call() == 6)
	else:
		await wait_for("last", 30.0)
		await main.lobby.leave()
const CityFar := Vector3(462.0, 0.0, 360.0)
