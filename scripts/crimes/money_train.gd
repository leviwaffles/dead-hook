class_name CrimeMoney extends Crime
## The money train: once in a while a yellow car hangs on the end of a train and collects what the booths took. In through the end door, past
## two guards, and then either the bags before the next platform, or the pin between the cars and a tunnel for as long as it takes.
const BAGS := 6
const EACH := 190
const LINES := [["GUARD", "It's nickels! You're robbing nickels!"], ["GUARD", "Wrong car. Wrong car!"], ["GUARD", "I count to three and then I count your teeth."]]
const BEHIND := [["GUARD", "Is he on the train? He's on the train."]]
var tr: Train
var guards: Array = []
var took := 0
var roll := 0.0                            # speed of the car once it is loose
var told := false
var met := {}                              # stations where they have been waiting
var sent := false


func start() -> void:
	tr = o.train
	tr.open_hatch()
	home = Vector3.INF
	for e: Dictionary in Under.me.life.all.duplicate():
		if e.role == "guard" and e.train == tr and is_instance_valid(e.n):
			Under.me.life.all.erase(e)
			guards.append(e.n)
			people.append(e.n)
	for g: Npc in guards:
		g.role = "thug"
		g.led = false
		g.hp = 95.0
		g.remove_meta("under")
		if Net.me:
			g.set_meta("job", Net.me.id)
			if g.ghost: # one of the others had put them there
				Net.me.share.want(g, "job")
		g.might = 1.3
		g.courage = 1.0
		g.keep = true
	if not guards.is_empty() and randf() < 0.5:
		guards[0].gun = "revolver"
		guards[0].human.tool("revolver")
	m._say([LINES.pick_random()])
	alert(1)
	go("guards")


func _car() -> Transform3D:
	return tr.cars[3].global_transform


func inside() -> bool:
	return is_instance_valid(tr) and tr.holds(p().where()) == 3


func up() -> Array:
	return guards.filter(func(n: Variant) -> bool: return is_instance_valid(n) and n.state != Npc.S.DOWN)


func work(dt: float) -> void:
	if not is_instance_valid(tr):
		fail("The money rides on without you")
		return
	if roll > 0.0 and tr.loose >= 0.0:
		roll = maxf(0.0, roll - dt * 1.5)
		tr.loose = fposmod(tr.loose + roll * dt, Under.LOOP)
	var below := Under.below(p().where())
	if not below:
		_street()
		return
	var gone := _car().origin.distance_to(p().where())
	if took == 0 and not _somebody() and (gone > 90.0 or not inside() and tr.loose < 0.0 and tr.stop < 0 and gone > 20.0):
		fail("The money rides on without you")
		return
	_law(dt)
	match stage:
		"guards":
			for n: Npc in up():
				if n.state in [Npc.S.WALK, Npc.S.WAIT, Npc.S.FLEE] and not n.ghost:
					n._start_fight()
					n.timer = 1e9
			spread(up())
			goal("Deal with the guards", (up()[0] as Npc).global_position if not up().is_empty() else _car().origin)
			if up().is_empty():
				go("bags")
			else:
				_pin(dt)
		"bags":
			if took >= BAGS:
				go("out")
				return
			goal("Take the bags (%d of %d)" % [took, BAGS], _car() * _shelf(took))
			if tr.loose < 0.0 and tr.stop < 0 and absf(Under.along(tr.car_at(3), Under.STATIONS[Under.stops[tr.next].no].s)) >= 62.0 and lend("pin", "Hold to pull the pin", Vector3(7.0, 0, 0), 1.0, 2.6, 0, tr.no):
				tr.loose = tr.car_at(3)
				roll = tr.speed
				Sfx.at("clank", _car() * Vector3(8.2, 0, 0), 2.0, 0.5, 9.0)
			for i in range(took, mini(took + 2, BAGS)): # the one behind the one he is at
				if (i > took or not inside()) and lend("bag%d" % i, "Hold to take a bag", _shelf(i), 1.7, 1.9, 0, tr.no):
					took += 1
					return
			if not _pin(dt) and p().state == Player.State.FOOT and p().where().distance_to(_car() * _shelf(took)) < 1.7 and p().haul.who == null:
				if keep_at("Hold to take a bag", 1.9, dt):
					took += 1
					Sfx.at("bodyfall_1", p().where(), -9.0, 1.4)
		"out":
			goal("Up to the street with it", _exit())


func _somebody() -> bool:
	return Joint.mates().any(func(n: Nick) -> bool: return tr.holds(n.where()) == 3)


func _shelf(i: int) -> Vector3:
	return Vector3(-1.9 - (i / 2) * 2.1, 0.0, 0.0)


## Between the cars: the pin comes out, and the train goes on without its money.
func _pin(dt: float) -> bool:
	if tr.loose >= 0.0 or p().state != Player.State.FOOT:
		return false
	var l := _car().affine_inverse() * p().where()
	if l.x < 6.3 or l.x > 9.4 or absf(l.z) > 1.0 or absf(l.y) > 1.0:
		return false
	if tr.stop >= 0 or absf(Under.along(tr.car_at(3), Under.STATIONS[Under.stops[tr.next].no].s)) < 62.0:
		tell("Not in a station. Wait for the tunnel")
		return true
	if keep_at("Hold to pull the pin", 2.6, dt):
		tr.loose = tr.car_at(3)
		roll = tr.speed
		Sfx.at("clank", _car() * Vector3(8.2, 0, 0), 2.0, 0.5, 9.0)
		if l.x < 8.2:
			Game.notice.emit("The train goes on. The money doesn't")
		else:
			p().global_position = _car() * Vector3(7.2, 0.02, 0.0)
	return true


## At a platform somebody is waiting for the yellow car. In the tunnel they have to walk.
func _law(_dt: float) -> void:
	if tr.loose < 0.0:
		if tr.stop >= 0 and age > 4.0 and not met.has(tr.stop) and inside():
			met[tr.stop] = true
			alert(3 if took > 0 or up().is_empty() else 2)
			var st: int = Under.stops[tr.stop].no
			Under.me.law.meet([_car() * Vector3(-3.0, 0, 3.4), _car() * Vector3(2.0, 0, 3.0), _car() * Vector3(12.0, 0, 3.4)])
			var _s := st
	elif age > 50.0 and roll <= 0.0 and not sent:
		sent = true
		alert(2)
		Under.me.law.walk_in(tr.loose)


func _exit() -> Vector3:
	var best := Vector3.INF
	var me := p().where()
	var s := Under.find(me).x
	var far := 1e9
	for g in Under.me.grates:
		if absf(Under.along(s, g.s)) < far:
			far = absf(Under.along(s, g.s))
			best = g.foot
	for st in Under.stops:
		if absf(Under.along(s, st.s)) < far:
			far = absf(Under.along(s, st.s))
			best = Under.spot(st.no, Vector3(UnderBuild.STAIR_END, UnderBuild.H, 8.05))
	return best


func _street() -> void:
	if took == 0:
		fail("The money rides on without you")
		return
	if Game.wanted > 0:
		goal("Lose the police. You are carrying %d bags of tokens" % took)
		return
	win(EACH * took, "%d bags. It rings when you walk." % took)


func quit() -> void:
	if over:
		return
	super.quit()
	Under.own().rest = 1800.0
	if Net.guest():
		Net.me.tell(1, "train rest", [])
	for g: Variant in guards:
		if is_instance_valid(g) and g.state != Npc.S.DOWN and not g.ghost and g.global_position.y < -2.0:
			Under.me.life.adopt(g) if Under.up_and_running() else null
