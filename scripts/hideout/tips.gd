class_name Tips extends Node
## What people let slip in the warehouse, pinned to the planning wall: a car, a stash, a better way into another crime, somebody who would pay.
## Also the telephone: it takes jobs, and it arranges who gets handed back, where, and for how much.
const SAID := {                            # what gets written on the card; the lie reads just the same
	"car": ["There's a %s parked by %s with the key on the tire.", "Somebody leaves a %s by %s all week. It's paid for."],
	"stash": ["There's a box behind a loose board by %s.", "He keeps it in a toolbox by %s. Nobody looks at toolboxes."],
	"crime": ["%s: they change shifts at midnight, and nobody tells anybody.", "%s: the man who should be watching goes for a sandwich."],
	"payer": ["Somebody would pay to get %s back. Use the phone.", "%s has a cousin with money and no patience. Use the phone."],
}
const FOR := {"rip": "Rip and run", "hijack": "Truck hijacking", "getaway": "Getaway driver", "chop": "Chop shop", "protection": "Protection", "smuggle": "Smuggling run", "insurance": "Insurance job", "armored": "Armored car"}
const FINE := ["luxury", "sports", "suv"]
const MOST := 14                           # cards on the wall
const PICKUP := Vector3(23.6, 0.0, -9.5)   # in the yard, by the small door
static var met := {}                       # the handover that is on: {g, at, pay, ambush, state, man, t}
var h: Hideout
var car: Vehicle
var box: Node3D
var opened := 0.0
var crew: Array = []


func _init(house: Hideout) -> void:
	h = house
	met = {}


# ---------------------------------------------------------------- the cards

static func make(g: Dictionary, lie: bool) -> Dictionary:
	var d := Hideout.data()
	d.serial = int(d.serial) + 1
	var sort: String = g.secret
	var t := {"id": int(d.serial), "sort": sort, "lie": lie, "from": g.name, "at": Vector3.INF, "worth": 0, "kind": "", "open": true}
	if sort in ["car", "stash"]:
		var here := Crimes.fronts(City.cell_of(Warehouse.at(14, 0)) + Vector2i([-2, -1, 1, 2, 3].pick_random(), [-3, -2, -1, 1, 2, 3].pick_random()))
		if here.is_empty():
			sort = "crime"
			t.sort = sort
		else:
			var f: Dictionary = here.pick_random()
			t.at = (f.at as Vector3) + (f.out as Vector3) * (0.5 if sort == "stash" else 4.8)
			t.out = f.out
	match sort:
		"car":
			t.kind = FINE.pick_random()
			t.text = SAID.car.pick_random() % [str(CarSpecs.ALL[t.kind].name), Crime.where(t.at)]
		"stash":
			t.worth = roundi(randf_range(400, 900) / 10.0) * 10
			t.text = SAID.stash.pick_random() % Crime.where(t.at)
		"crime":
			t.kind = ["rip", "rip", "hijack", "getaway", "smuggle", "insurance", "armored"].pick_random()
			t.text = SAID.crime.pick_random() % FOR[t.kind]
		"badge":
			t.text = "Sergeant %s has the desk tonight, and the word is %s" % [Badge.SERGEANTS.pick_random() if lie else Badge.sergeant(), Badge.CODES.pick_random() if lie else Badge.code()]
			if not lie:
				Badge.learn("sergeant")
				Badge.learn("code")
		_:
			g.payer = not lie
			t.who = int(g.id)
			t.text = SAID.payer.pick_random() % Folks.first(g)
	return t


static func pin(t: Dictionary) -> void:
	var d := Hideout.data()
	if t.sort == "badge": # good for tonight, and nothing to pin
		return
	d.tips.append(t)
	while d.tips.size() > MOST:
		d.tips.pop_front()
	Save.keep()
	if Hideout.me and is_instance_valid(Hideout.me.stuff):
		Hideout.me.stuff.put("wall")


static func by_id(id: int) -> Dictionary:
	for t: Dictionary in Hideout.data().tips:
		if int(t.id) == id:
			return t
	return {}


static func done(t: Dictionary) -> void:
	Hideout.data().tips.erase(t)
	if int(Hideout.data().plan) == int(t.id):
		Hideout.data().plan = -1
	Save.keep()
	if Hideout.me and is_instance_valid(Hideout.me.stuff):
		Hideout.me.stuff.put("wall")


## What a card on the wall adds to a crime: 1 when there is none. A wrong one costs as much as a right one brings.
static func boost(kind: String) -> Dictionary:
	var t := by_id(int(Hideout.data().plan))
	return t if not t.is_empty() and t.sort == "crime" and t.kind == kind else {}


## Everything on the planning wall, for the menu and for the wall itself: groups of rows that all have the same parts.
static func entries() -> Array:
	var d := Hideout.data()
	var me := Game.player_pos()
	var tips := []
	for t: Dictionary in d.tips:
		var from := "%s said so. It may be a lie" % t.from
		var e := {"id": "tip%d" % int(t.id), "at": t.at, "title": "", "right": "", "place": "", "tint": Color(0.98, 0.80, 0.42), "about": t.text, "facts": [["Source", from]], "steps": [], "act": choose.bind(t), "go": "Do this next"}
		match str(t.sort):
			"car":
				e.title = "Take a %s" % str(CarSpecs.ALL[t.kind].name)
				e.steps = ["Follow the blue arrows on the street", "Get in. It isn't locked", "Drive it home and keep it, or sell it"]
			"stash":
				e.title = "Open a hidden toolbox"
				e.steps = ["Follow the blue arrows on the street", "Look for a red toolbox by the wall", "Hold %s to look inside" % Controls.label("shove")]
			"crime":
				e.title = "%s, with inside help" % FOR[t.kind]
				e.right = "+60%"
				e.tint = Crime.KINDS[t.kind].tint
				var s := _nearest(t.kind)
				if not s.is_empty():
					e.at = s.at
				e.facts.append(["If it's true", "that job pays 60% more"])
				e.facts.append(["If it's a lie", "it pays 30% less, and the police come"])
				e.steps = ["Pick this first, so the tip counts", "Follow the blue arrows on the street", "Press %s where they end" % Controls.label("shove")]
			_:
				var g := Guests.by_id(int(t.who)) if t.has("who") else {}
				e.title = "Get paid for %s" % (Folks.first(g) if not g.is_empty() else "somebody upstairs")
				e.act = null
				e.go = ""
				e.right = "phone"
				e.steps = ["Go to the phone, on the table in this room", "Call about them", "Bring them to the man who pays"]
		_place(e, me)
		tips.append(e)
	var work := []
	if Hideout.me and Hideout.me.m.crimes:
		var seen := []
		var spots: Array = Hideout.me.m.crimes.spots.duplicate()
		spots.sort_custom(func(x: Dictionary, y: Dictionary) -> bool: return Crime.flat(x.at, me) < Crime.flat(y.at, me)) # the closest of each kind
		for s: Dictionary in spots:
			if s.kind in seen:
				continue
			seen.append(s.kind)
			var hot := Crimes.heat(s.kind)
			var pay := roundi(Crimes.PAYS[s.kind] * Crimes.worth(s.kind) / 10.0) * 10
			var e := {"id": "job_%s" % s.kind, "at": s.at, "title": Crime.KINDS[s.kind].name, "right": "$%d" % pay, "place": "", "tint": Crime.KINDS[s.kind].tint, "about": Crime.KINDS[s.kind].about,
				"facts": [["Pays", "about $%d" % pay], ["Heat", "none. It pays in full" if hot < 0.05 else "%s. It pays %d%% less until things cool down" % ["a little" if hot < 0.35 else "a lot" if hot < 0.7 else "far too much", roundi(65.0 * hot)]]],
				"steps": ["Follow the blue arrows on the street", "Press %s where they end" % Controls.label("shove")], "act": go_to.bind(s), "go": "Do this next"}
			if s.kind == "bank":
				CrimeBank.on_wall(e)
			_place(e, me)
			work.append(e)
	return [{"name": "Tips", "none": "Nothing yet. The people you keep upstairs know things", "rows": tips}, {"name": "Work", "none": "Nothing tonight", "rows": work}, {"name": "People you've followed", "none": "Nobody yet. Follow one of the regulars for a while", "rows": Regulars.cards()}]


static func _place(e: Dictionary, me: Vector3) -> void:
	if e.at == Vector3.INF:
		return
	e.place = Crime.where(e.at)
	e.gap = roundi(Crime.flat(e.at, me) / 10.0) * 10
	(e.facts as Array).push_front(["Where", "%s, %d m from here" % [e.place, e.gap]])
	e.right = "%d m" % e.gap if e.right == "" else "%s   %d m" % [e.right, e.gap]


static func _nearest(kind: String) -> Dictionary:
	var best := {}
	if Hideout.me and Hideout.me.m.crimes:
		for s: Dictionary in Hideout.me.m.crimes.spots:
			if s.kind == kind and (best.is_empty() or Crime.flat(s.at, Game.player_pos()) < Crime.flat(best.at, Game.player_pos())):
				best = s
	return best


## What is on the wall, in short: the wall is put up again when this changes.
static func mark(groups: Array) -> String:
	var s := str(next(groups).get("id", ""))
	for side in 2:
		for e: Dictionary in groups[side].rows:
			s += "|%s%s" % [e.id, e.right]
	return s


## The row that was picked: the one the arrows on the street lead to.
static func next(groups: Array) -> Dictionary:
	var to: Vector3 = Hideout.me.m.waypoint if Hideout.me else Vector3.INF
	for g: Dictionary in groups:
		for e: Dictionary in g.rows:
			if e.has("at") and (e.id == "tip%d" % int(Hideout.data().plan) or (int(Hideout.data().plan) < 0 and not str(e.id).begins_with("tip") and to != Vector3.INF and e.at != Vector3.INF and Crime.flat(e.at, to) < 1.0)):
				return e
	return {}


static func wall_page() -> void:
	var l := entries()
	if Hideout.me and is_instance_valid(Hideout.me.stuff):
		Hideout.me.stuff.put("wall")
	Game.page_opened.emit({"title": "Planning wall", "sub": "", "rows": [], "groups": l, "next": next(l), "clear": forget})


## Nothing is planned any more.
static func forget() -> void:
	Hideout.data().plan = -1
	Hideout.me.m.waypoint = Vector3.INF
	Save.keep()
	wall_page()


static func choose(t: Dictionary) -> void:
	Hideout.data().plan = int(t.id)
	Save.keep()
	var at: Vector3 = t.at
	if t.sort == "crime":
		var s := _nearest(t.kind)
		at = s.at if not s.is_empty() else Vector3.INF
	Hideout.me.m.waypoint = at + Vector3.UP * 1.5 if at != Vector3.INF else Vector3.INF
	Game.notice.emit("It's on the map" if at != Vector3.INF else "There's none on the map now. The tip counts for the next one")
	wall_page()


## One plan at a time: a tip only stays picked when it is about this kind of work.
static func go_to(s: Dictionary) -> void:
	if boost(s.kind).is_empty():
		Hideout.data().plan = -1
		Save.keep()
	Hideout.me.m.waypoint = (s.at as Vector3) + Vector3.UP * 1.5
	Game.notice.emit("It's on the map")
	wall_page()


# ---------------------------------------------------------------- the telephone

static func phone_page() -> void:
	var rows := []
	if Garage.level("scanner") > 0:
		var u := Game.world.police.units.filter(func(v: Variant) -> bool: return is_instance_valid(v)).size()
		rows.append(["On the scanner: %s" % ("nothing but static" if u == 0 else "%d cars in the area" % u), null])
		for w: String in ["sergeant", "code"]:
			if Badge.heard().has(w):
				rows.append([Badge.RADIO[Badge.sergeant() if w == "sergeant" else Badge.code()], null])
			else:
				rows.append(["Listen in for %s" % ("who is on the desk tonight" if w == "sergeant" else "tonight's word"), func() -> void: Badge.learn(w); Game.say("RADIO", Badge.RADIO[Badge.sergeant() if w == "sergeant" else Badge.code()], 3.6); phone_page()])
	rows.append(["Take a job", null, true])
	var seen := []
	for s: Dictionary in Hideout.me.m.crimes.spots:
		if s.kind in seen or s.kind in ["chop", "scam", "protection", "bank"]:
			continue
		seen.append(s.kind)
		rows.append(["%s: about $%d, by %s" % [Crime.KINDS[s.kind].name, roundi(Crimes.PAYS[s.kind] * Crimes.worth(s.kind) / 10.0) * 10, Crime.where(s.at)], ring_for.bind(s)])
	rows.append(["Hand somebody back", null, true])
	if not met.is_empty():
		rows.append(["They are waiting for %s by %s, with $%d" % [met.g.name, Crime.where(met.at), met.pay], null])
		rows.append(["Call it off", func() -> void: call_off(); phone_page()])
	elif Guests.list().is_empty():
		rows.append(["There is nobody upstairs", null])
	else:
		for g: Dictionary in Guests.list():
			if g.paid:
				rows.append(["%s: they stopped answering" % g.name, null])
			else:
				rows.append(["Call about %s. Up to $%d" % [g.name, price(g)], Hideout.me.guests.person_page.bind(g)])
	Hideout.page("The phone", "It still works. Nobody knows who pays the bill", rows)


static func ring_for(s: Dictionary) -> void:
	go_to(s)
	phone_page()


## What somebody pays to have them back.
static func price(g: Dictionary, yard := false) -> int:
	var base := {"banker": 1260, "landlord": 1140, "dentist": 1020, "costa": 1380, "bookie": 900, "undercover": 780, "talker": 120, "gambler": 180, "priest": 480}.get(g.kind, 450) as int
	return roundi(base * (1.7 if g.get("payer", false) else 1.0) * (1.25 if float(g.mood) > 0.6 else 0.8 if float(g.mood) < 0.25 else 1.0) * (0.7 if yard else 1.0) / 10.0) * 10


## yard: they come and get them, for less, and nobody tries anything on your own ground.
static func arrange(g: Dictionary, yard := false) -> void:
	Sfx.at("phone_pick", Game.player_pos() + Vector3.UP, -4.0)
	if yard:
		met = {"g": g, "at": PICKUP, "out": Vector3.BACK, "pay": price(g, true), "ambush": false, "cops": false, "state": "go", "t": 0.0, "yard": true}
		Game.say("BUYER", ["I'm in your yard. It smells of tires.", "Outside. Don't make me honk.", "By your small door. Bring them down."].pick_random(), 3.2)
		return
	var list := []
	var c := City.cell_of(Warehouse.at(14, 0))
	for x in range(c.x - 3, c.x + 4):
		for z in range(c.y - 4, c.y + 5):
			for f: Dictionary in Crimes.fronts(Vector2i(x, z)):
				if absf(f.at.x - c.x * City.PX) > 90.0:
					list.append(f)
	if list.is_empty():
		return
	var f: Dictionary = list.pick_random()
	var trap := randf() < (0.6 if g.kind == "costa" else 0.45 if g.kind == "undercover" else 0.22 + float(Hideout.data().trouble) * 0.15)
	met = {"g": g, "at": f.at, "out": f.out, "pay": price(g), "ambush": trap, "cops": g.kind in ["undercover", "officer"], "state": "go", "t": 0.0}
	Hideout.me.m.waypoint = (f.at as Vector3) + Vector3.UP * 1.5
	Game.say("BUYER", ["Bring them. In one piece. Then we'll see.", "By the shop. You'll see a man looking at nothing.", "Fine. But I'm counting fingers."].pick_random(), 3.2)


static func call_off() -> void:
	if met.has("man") and is_instance_valid(met.man):
		met.man.keep = false
		met.man.role = "ped"
	met = {}


# ---------------------------------------------------------------- out in the street

## In Free Roam, before the crimes. True when it has the player's attention.
func run(dt: float) -> bool:
	if not met.is_empty() and _meet(dt):
		return true
	var t := by_id(int(Hideout.data().plan))
	if t.is_empty() or t.sort not in ["car", "stash"]:
		return false
	var p := Game.world.player
	var gap := p.where().distance_to(t.at)
	if t.sort == "car":
		if car == null and gap < 130.0 and gap > 45.0 and not t.lie:
			var out: Vector3 = t.out
			car = Game.world.traffic.spawn(t.kind, Transform3D(Basis.looking_at(out.cross(Vector3.UP)), (t.at as Vector3) * Vector3(1, 0, 1) + Vector3.UP * 0.05), [Color(0.02, 0.02, 0.025), Color(0.20, 0.03, 0.03), Color(0.30, 0.30, 0.32)].pick_random(), {})
			car.locked = false
			car.has_alarm = false
			car.keep = true
		if car != null and not is_instance_valid(car):
			car = null
		if t.lie and gap < 14.0:
			_nothing(t)
		elif car and car.is_player:
			car.keep = false
			car = null
			done(t)
			Game.notice.emit("%s told the truth" % str(t.from).get_slice(" ", 0))
		return false
	if gap < 60.0 and not is_instance_valid(box):
		box = _toolbox(t)
	if gap > 2.0 or p.car != null or not p.can_act() or p.haul.who or p.haul.thing:
		opened = 0.0
		return false
	p.prompt = "Look inside the box"
	p.prompt_action = "shove"
	if not Input.is_action_pressed("shove"):
		opened = 0.0
		return true
	opened += dt
	p.progress = opened / 2.4
	if opened < 2.4:
		return true
	p.progress = 0.0
	opened = 0.0
	if t.lie:
		_nothing(t)
	else:
		Save.earn(int(t.worth))
		Sfx.ui("ui", -8.0, 1.3)
		Game.notice.emit("$%d, and a sandwich from August" % int(t.worth))
		done(t)
	box.queue_free()
	box = null
	return true


func _toolbox(t: Dictionary) -> Node3D:
	var n := Node3D.new()
	var k := Kit.new()
	k.rbox(Props.red(), Vector3(-0.27, 0, -0.14), Vector3(0.54, 0.26, 0.28), 0.02)
	k.tube(Props.steel(Color(0.5, 0.5, 0.5)), PackedVector3Array([Vector3(-0.14, 0.26, 0), Vector3(-0.14, 0.34, 0), Vector3(0.14, 0.34, 0), Vector3(0.14, 0.26, 0)]), 0.012, 6)
	k.commit(n, "toolbox", false, 60.0)
	Game.world.add_child(n)
	n.global_position = t.at
	return n


## The card was a lie: an empty spot, and sometimes somebody waiting there.
func _nothing(t: Dictionary) -> void:
	done(t)
	var name_ := str(t.from).get_slice(" ", 0)
	if randf() < 0.6:
		Game.notice.emit("%s lied. And somebody knew you'd come" % name_)
		_gang(t.at, 2)
	else:
		Game.notice.emit("There's nothing here. %s lied" % name_)


func _gang(at: Vector3, n: int) -> void:
	for i in n:
		var a := TAU * i / n + 0.6
		var o := Game.world.crowd.spawn_at(Crowd.THUGS[i % 2], "thug", at + Vector3(cos(a) * 7.0, 0.1, sin(a) * 2.0))
		o.say("costa")
		if i == 0 and n > 1: # one of them brought it, and isn't good with it
			o.gun = "revolver"
			o.human.tool(o.gun)
		o._start_fight()
		crew.append(o)


static func close_to(p: Player) -> bool:
	return met.has("man") and Game.wanted == 0 and p.where().distance_to(met.at) < (REACH if p.car == null else REACH + 6.0)


const REACH := 9.0
## The handover: whoever you agreed to bring, within reach of the man who pays.
func _meet(dt: float) -> bool:
	var p := Game.world.player
	var gap := p.where().distance_to(met.at)
	if gap < 75.0 and not met.has("man"):
		var n := Game.world.crowd.spawn_at(["coat", {}], "mate", (met.at as Vector3) + (met.out as Vector3) * 0.8 + Vector3.UP * 0.05)
		n.keep = true
		n.state = Npc.S.WAIT
		n.timer = 1e9
		n.facing = atan2(-met.out.x, -met.out.z)
		n.rotation.y = n.facing
		met.man = n
	if not met.has("man"):
		return false
	var man: Variant = met.man
	if not is_instance_valid(man) or man.state == Npc.S.DOWN:
		Game.notice.emit("Nobody is going to pay you now")
		met.g.paid = true
		met = {}
		return false
	if gap > (REACH if p.car == null else REACH + 6.0) or Game.wanted > 0:
		return false
	var who := _brought()
	if who == null:
		if p.car == null and p.prompt == "":
			p.prompt = "He's waiting for %s" % met.g.name
			p.prompt_action = ""
			return true
		return false
	p.prompt = "Hand %s over for $%d" % [Folks.first(met.g), met.pay]
	p.prompt_action = "shove"
	if not Input.is_action_just_pressed("shove"):
		return true
	var g: Dictionary = met.g
	g.paid = true
	man.keep = false
	if met.ambush:
		Game.notice.emit("It's a trap")
		Game.shout(man, "He came. I told you he'd come.", 2.4)
		if met.cops:
			Game.set_wanted(2)
			Game.world.police.last_seen = p.where()
		else:
			_gang(met.at, 3)
			man.role = "thug"
			man._start_fight()
		met = {}
		return true
	paid(who, met)
	met = {}
	return true


## Money in hand, and they are free: carried here, walked here by the hired man, or gone from here while nobody was looking (null).
func paid(who: Npc, deal: Dictionary) -> void:
	var p := Game.world.player
	var g: Dictionary = deal.g
	var man: Variant = deal.get("man")
	g.paid = true
	Save.earn(int(deal.pay))
	Sfx.ui("ui", -8.0, 1.3)
	if who:
		Game.shout(who, Folks.say(g, "thanks"), 2.8, Folks.first(g).to_upper())
		if p.haul.who == who:
			p.haul.drop()
		who.tied = false
		who.human.bind(false)
		who.remove_meta("file")
		who.awake = false
		if who.led:
			_walks(who)
		else:
			who.rise(Game.world.sleepers._floor((deal.at as Vector3) + (deal.out as Vector3) * 2.0), "flee")
	if is_instance_valid(man):
		man.role = "ped"
		_walks(man)
	Guests.list().erase(g)
	Hideout.data().out.erase(g)
	if Hideout.me:
		Hideout.me.guests.live.erase(int(g.id))
		Hideout.me.stuff.put("board")
	Regulars.back(g, true)
	Hideout.data().trouble = maxf(0.0, float(Hideout.data().trouble) - 0.05)
	Game.notice.emit("%s is free. %s$%d for them. That makes $%s" % [Folks.first(g), "%s got " % deal.by if deal.has("by") else "", deal.pay, Style.money(Save.cash)])
	Newspaper.note("payoff", {"name": g.name, "sum": deal.pay})
	Save.keep()


func _walks(n: Npc) -> void:
	n.led = false
	n.keep = false
	n.collision_layer = 4
	n.collision_mask = 1 | 2 | 4 | 8
	n.state = Npc.S.WALK
	Game.world.crowd.nearest_goal(n)


func _brought() -> Npc:
	for n in Game.world.crowd.npcs:
		if is_instance_valid(n) and n.has_meta("file") and int(n.get_meta("file").id) == int(met.g.id) and not n.guest and not n.led and n.rising < 0.0 and n.lying_at().distance_to(met.at) < 22.0:
			return n
	return null
