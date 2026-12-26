class_name CrimeScam extends Crime
## The tow scam: tow legally parked cars to the yard. Their owners turn up at the office, and you name a price: low, fair or outrageous.
## Options: spots (parked cars: [transform, kind, color]), n, owners (list of sorts), names, lines.
const PRICES := [[25, "low"], [45, "fair"], [110, "outrageous"]]
## Each sort of owner: what they say first, and how they take a low, a fair and an outrageous price: pay, beg, fight, friends, cop.
const SORTS := {
	"meek": {"say": ["I only went in for a sandwich. How much?", "Oh, thank God. I thought it was stolen. How much?"], "to": ["pay", "pay", "pay"]},
	"broke": {"say": ["I need it for work. I start at five. Please.", "My kid's seat is in there. How much is it?"], "to": ["pay", "beg", "beg"]},
	"angry": {"say": ["That's a legal spot! I measured it!", "Which one of you clowns took my car?"], "to": ["pay", "fight", "fight"]},
	"rich": {"say": ["Just tell me what it costs. I'm late.", "I have a dinner. Name it."], "to": ["pay", "pay", "pay"]},
	"loud": {"say": ["My cousins are gonna love this.", "You know who my family is?"], "to": ["pay", "pay", "friends"]},
	"cop": {"say": ["Funny. No sign, no hydrant. I look at that kind of thing all day.", "Interesting paperwork. I read a lot of paperwork."], "to": ["pay", "cop", "cop"]},
}
const LOOKS := {"meek": ["woman", {}], "broke": ["worker", {}], "angry": ["denim", {}], "rich": ["coat", {}], "loud": ["jacket", {}], "cop": ["brown", {}]}
const DESK := Vector3(12.0, 0.15, -9.9)
var list: Array = []                      # {car, sort, state}
var ask_at := 1                           # which price is on the tip of the tongue
var one := {}                             # the owner at the window
var man_: Npc
var pause := 0.0
var made := 0
var friends: Array = []
var talk := 0.0
var begged := false


func start() -> void:
	if o.has("waiting"): # they were still coming when the game was closed
		for e: Dictionary in o.waiting:
			list.append({"car": null, "sort": e.sort, "state": "in", "name": e.name})
		home = DESK
		go("owners")
		return
	var spots: Array = o.get("spots", [])
	if spots.is_empty():
		var all: Array = []
		for k: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(1, 1), Vector2i(-1, 1), Vector2i(1, -1), Vector2i(-1, -1), Vector2i(2, 0), Vector2i(-2, 0)]:
			for q in Game.world.city.parks_of(k):
				if q.origin.y < 0.1 and absf(absf(q.origin.z - City.cell_pos(k).z) - 35.25) < 1.0:
					all.append([k, signf(q.origin.z - City.cell_pos(k).z), q])
		if all.is_empty():
			fail("Every legal space is empty tonight")
			return
		var pick: Array = all.pick_random()
		var row := all.filter(func(q: Array) -> bool: return q[0] == pick[0] and q[1] == pick[1])
		row.shuffle()
		for i in mini(3, row.size()):
			spots.append([row[i][2], ["sedan", "midsize", "wagon", "compact", "coupe", "euro", "hatch"].pick_random(), Traffic.COLORS.pick_random()])
	var sorts := SORTS.keys()
	sorts.shuffle()
	for i in spots.size():
		list.append({"spot": spots[i], "car": null, "sort": o.owners[i] if o.has("owners") else sorts[i % sorts.size()], "state": "street"})
	home = (spots[0][0] as Transform3D).origin
	go("tow")


func _in_yard() -> int:
	return list.filter(func(e: Dictionary) -> bool: return e.state != "street").size()


func work(dt: float) -> void:
	match stage:
		"tow": _towing()
		"owners": _window(dt)


func _towing() -> void:
	var load := Game.world.traffic.tow.hitch.load
	var near := Vector3.INF
	var mine := false
	for e: Dictionary in list:
		if e.state != "street":
			continue
		var at: Vector3 = e.car.global_position if is_instance_valid(e.car) else (e.spot[0] as Transform3D).origin
		if e.car == null and flat(at, p().where()) < 120.0:
			e.car = car(e.spot[1], e.spot[0], e.spot[2], {"age": 0.4})
			e.car.has_alarm = false
		elif e.car != null and not is_instance_valid(e.car):
			e.state = "gone"
			continue
		if is_instance_valid(e.car) and e.car.hp <= 0.0:
			fail("NOBODY PAYS FOR A WRECK" if story else "Nobody pays to get a wreck back")
			return
		if e.car != null and e.car == load:
			mine = true
		if near == Vector3.INF or flat(at, p().where()) < flat(near, p().where()):
			near = at
	if Joint.extra() > 0: # one of the others may have driven it there
		for e: Dictionary in list:
			if e.state == "street" and is_instance_valid(e.car) and not e.car.hitched and e.car.driver == null and not aboard(e.car) and e.car.linear_velocity.length() < 0.3 and flat(e.car.global_position, Mission.YARD) < 14.0:
				dropped(e.car)
	var had := _in_yard()
	home = Mission.YARD if mine else near if near != Vector3.INF else DESK
	if near == Vector3.INF:
		go("owners")
		return
	if mine:
		goal("Drop it in the yard (%d of %d)" % [had, list.size()], Mission.YARD)
	else:
		goal("%s (%d of %d)" % [o.get("text", "Tow the legally parked cars"), had, list.size()], near)
	if not story and had > 0 and p().car == null and flat(p().global_position, DESK) < 3.0 and ask("Open the window for the owners"):
		list = list.filter(func(e: Dictionary) -> bool: return e.state == "in")
		go("owners")


func dropped(v: Vehicle) -> void:
	for e: Dictionary in list:
		if e.state == "street" and is_instance_valid(e.car) and e.car == v and flat(v.global_position, Mission.YARD) < 17.0:
			e.state = "in"
			v.locked = true
			v.set_meta("paid", true)
			_keep()
			if o.has("each") and o.each.size() >= _in_yard():
				m._say([o.each[_in_yard() - 1]])


## Those who still have to come are remembered.
func _keep() -> void:
	if story:
		return
	Save.waiting = list.filter(func(e: Dictionary) -> bool: return e.state == "in").map(func(e: Dictionary) -> Dictionary: return {"sort": e.sort, "name": ""})
	Save.keep()


func _window(dt: float) -> void:
	home = DESK
	var me := p()
	friends = friends.filter(func(n: Variant) -> bool: return is_instance_valid(n) and n.state != Npc.S.DOWN)
	if not friends.is_empty():
		goal("Deal with the family", friends[0].global_position)
		for n: Npc in friends:
			if n.state in [Npc.S.WALK, Npc.S.WAIT] and not n.ghost:
				n._start_fight()
				n.timer = 1e9
		spread(friends)
		return
	if one.is_empty():
		var next := list.filter(func(e: Dictionary) -> bool: return e.state == "in")
		if next.is_empty():
			if Game.wanted > 0 and o.get("stay", false):
				goal("Lose the police")
				return
			if made > 0 or story:
				win(made, "The window took in")
			else:
				fail("Nobody paid you a cent")
			return
		goal("Wait for the owners at the office", DESK)
		if gap(DESK) > 11.0 or me.car and Joint.extra() == 0:
			return
		pause += dt
		if pause < (2.0 if story else 5.0):
			return
		pause = 0.0
		one = next[0]
		ask_at = 1
		begged = false
		var look: Array = o.get("looks", {}).get(one.sort, LOOKS[one.sort])
		man_ = man(look, "owner", Vector3(8.0, 0.1, -19.5), 0.0)
		man_.hp = 60.0
		talk = 0.0
		one.stage = "walk"
	if not is_instance_valid(man_) or man_.state == Npc.S.DOWN:
		_gone(0)
		return
	if man_.state == Npc.S.FIGHT:
		goal("He'd rather fight", man_.global_position)
		one.fought = true
		return
	if one.has("fought"):
		_gone(0)
		return
	match one.stage:
		"walk":
			goal("Somebody wants a car back", man_.global_position)
			if walk_to(man_, DESK + Vector3(0.3, 0, -1.4), 1.9):
				one.stage = "ask"
				var lines: Dictionary = o.get("lines", {})
				Game.shout(man_, lines[one.sort] if lines.has(one.sort) else SORTS[one.sort].say.pick_random(), 3.4, o.get("names", {}).get(one.sort, "OWNER"))
		"ask":
			face(man_, me.global_position)
			talk += dt
			goal("Name a price", man_.global_position)
			for i in 3:
				if lend("price%d" % i, "Ask for $%d, %s" % [_price(i), PRICES[i][1]], man_.global_position + Vector3((i - 1) * 0.01, 0, 0), 3.0 - i * 0.9):
					ask_at = i
					_answer()
					return
			if me.car == null and flat(me.global_position, man_.global_position) < 3.2:
				var q: Array = PRICES[ask_at]
				me.prompt = "Ask for $%d, %s. %s: another price" % [_price(ask_at), q[1], Controls.label("interact")]
				me.prompt_action = "shove"
				prompted = true
				if Input.is_action_just_pressed("interact"):
					ask_at = (ask_at + 1) % 3
				elif Input.is_action_just_pressed("shove"):
					_answer()
			elif talk > 45.0:
				Game.shout(man_, "I'm calling somebody about this place.", 2.6, "OWNER")
				_gone(0)
		"beg":
			goal("He can't pay that", man_.global_position)
			if lend("give", "Take $%d and give him the keys" % _price(0), man_.global_position, 3.0):
				Game.shout(man_, "Thank you. Really. I'll never forget this.", 2.6, "OWNER")
				_gone(_price(0))
				return
			if me.car == null and flat(me.global_position, man_.global_position) < 3.2 and ask("Take $%d and give him the keys" % _price(0)):
				Game.shout(man_, "Thank you. Really. I'll never forget this.", 2.6, "OWNER")
				_gone(_price(0))
			else:
				talk += dt
				if talk > 14.0:
					Game.shout(man_, "I'll walk, then. Keep it. I'll walk.", 2.6, "OWNER")
					_gone(0)
		"leave":
			if walk_to(man_, Vector3(8.0, 0.1, -20.5), 1.8) or talk > 12.0:
				man_.keep = false
				man_.role = "ped"
				one = {}
				_keep()
			talk += dt


func _price(i: int) -> int:
	var k := 1.7 if one.get("sort", "") == "rich" and i == 2 else 1.0
	return roundi(float(PRICES[i][0]) * float(o.get("rate", 1.0)) * k * (1.0 - heat() * 0.6) / 5.0) * 5


func _answer() -> void:
	var how: String = SORTS[one.sort].to[ask_at]
	if o.get("answers", {}).has(one.sort):
		how = o.answers[one.sort][ask_at]
	match how:
		"pay":
			Game.shout(man_, ["Here. Take it. Crook.", "Highway robbery. Here.", "Fine. Fine! Where do I sign?"].pick_random(), 2.4, "OWNER")
			_gone(_price(ask_at))
		"beg":
			talk = 0.0
			one.stage = "beg"
			Game.shout(man_, "I don't have that. I've got %d on me. That's everything." % _price(0), 3.0, "OWNER")
		"fight":
			Game.shout(man_, "I'll give you something, all right!", 2.0, "OWNER")
			man_._start_fight()
			man_.timer = 1e9
		"friends":
			Game.shout(man_, "Okay. You wait right there.", 2.2, "OWNER")
			for i in 2:
				var n := man(Crowd.THUGS[i], "thug", Vector3(5.5 + i * 2.5, 0.1, -20.0))
				n.hp = 62.0
				friends.append(n)
			_gone(0)
		"cop":
			Game.shout(man_, o.get("cop_line", "I also have a badge. Did I mention the badge?"), 3.0, "OWNER")
			alert(2)
			_gone(0)
	Crimes.stir(0.02)


func _gone(paid: int) -> void:
	one.state = "done"
	one.stage = "leave"
	talk = 0.0
	if paid > 0:
		made += paid
		Sfx.ui("ui", -8.0, 1.3)
		Game.notice.emit("$%d" % paid)
	if is_instance_valid(one.get("car")):
		var v: Vehicle = one.car
		v.keep = false
		m._fade_out(v)
		cars.erase(v)
	if not is_instance_valid(man_) or man_.state == Npc.S.DOWN or man_.state == Npc.S.FIGHT:
		one = {}
	_keep()
