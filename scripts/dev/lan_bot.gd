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
	seed(11 if host_ else 23)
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
		while net == null or main.session == null:
			await main.lobby.join("127.0.0.1", port, Settings.user_args.get("pw", ""))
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
	await until(func() -> bool: return other() != null and not other().buf.is_empty(), 20.0, "somebody else is there")
	await call("l_" + part)
	var s := net.share.stats
	var err: Array = s.err
	err.sort()
	var secs_ := (Time.get_ticks_msec() - began) / 1000.0
	print("  numbers: given %d, asked %d, got %d, refused %d, clash %d, jumps %d (%.1f m); follow error half %.2f m, 95%% %.2f m, worst %.2f m; %.0f kbit/s out, rtt %.0f ms" % [s.give, s.want, s.own, s.no, s.clash, s.jumps, s.jump, err[err.size() / 2] if err.size() else 0.0, err[err.size() * 95 / 100] if err.size() else 0.0, err[-1] if err.size() else 0.0, net.out_bytes * 8.0 / 1000.0 / maxf(1.0, secs_), net.rtt.values()[0] if net.rtt.size() else 0.0])
	print("LAN %s %s: %d ok, %d BAD, finished" % [part, Settings.user_args.lan, good, bad])
	await mark("end")
	await secs(1.0)
	get_tree().quit()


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


func _process(_dt: float) -> void:
	if main:
		_knobs()


## A garage with something in it, for the scenes that need one.
func setup_save() -> void:
	if part not in ["book", "yard", "grab", "house"]:
		return
	var d := Hideout.data()
	d.own = true
	d.fix = {"cots": 1, "locks": 1, "lights": 2, "armory": 1}
	d.safe = 1000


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
	if log_ == null or p == null or other() == null or not is_instance_valid(other()):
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
