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
		_:
			g.payer = not lie
			t.who = int(g.id)
			t.text = SAID.payer.pick_random() % Folks.first(g)
	return t


static func pin(t: Dictionary) -> void:
	var d := Hideout.data()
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


static func wall_page() -> void:
	var rows := []
	var d := Hideout.data()
	rows.append(["What somebody told you", null, true])
	if d.tips.is_empty():
		rows.append(["Nothing yet. People upstairs know things", null])
	for t: Dictionary in d.tips:
		var on := int(d.plan) == int(t.id)
		rows.append(["%s%s  %s" % ["Next: " if on else "", t.text, "(%s)" % t.from], null if on or t.sort == "payer" else choose.bind(t)])
	if Hideout.me and Hideout.me.m.crimes:
		rows.append(["Work that is waiting", null, true])
		var seen := []
		for s: Dictionary in Hideout.me.m.crimes.spots:
			if s.kind in seen:
				continue
			seen.append(s.kind)
			rows.append(["%s, by %s. Heat %d%%" % [Crime.KINDS[s.kind].name, Crime.where(s.at), roundi(Crimes.heat(s.kind) * 100.0)], go_to.bind(s)])
	var notes := Regulars.notes()
	if not notes.is_empty():
		rows.append(["People you have followed", null, true])
		for n: String in notes:
			rows.append([n, null])
	Hideout.page("Planning wall", "Pick one and it becomes the next thing you do", rows)


static func choose(t: Dictionary) -> void:
	Hideout.data().plan = int(t.id)
	Save.keep()
	Hideout.me.stuff.put("wall")
	if t.sort == "crime":
		var best := {}
		for s: Dictionary in Hideout.me.m.crimes.spots:
			if s.kind == t.kind and (best.is_empty() or Crime.flat(s.at, Game.player_pos()) < Crime.flat(best.at, Game.player_pos())):
				best = s
		if not best.is_empty():
			Hideout.me.m.waypoint = best.at + Vector3.UP * 1.5
	else:
		Hideout.me.m.waypoint = (t.at as Vector3) + Vector3.UP * 1.5
	Game.notice.emit("It's on the map")
	wall_page()


static func go_to(s: Dictionary) -> void:
	Hideout.me.m.waypoint = (s.at as Vector3) + Vector3.UP * 1.5
	Game.notice.emit("It's on the map")
	wall_page()


# ---------------------------------------------------------------- the telephone

static func phone_page() -> void:
	var rows := []
	if Garage.level("scanner") > 0:
		var u := Game.world.police.units.filter(func(v: Variant) -> bool: return is_instance_valid(v)).size()
		rows.append(["On the scanner: %s" % ("nothing but static" if u == 0 else "%d cars in the area" % u), null])
	rows.append(["Take a job", null, true])
	var seen := []
	for s: Dictionary in Hideout.me.m.crimes.spots:
		if s.kind in seen or s.kind in ["chop", "scam", "protection"]:
			continue
		seen.append(s.kind)
		rows.append(["%s: about $%d, by %s" % [Crime.KINDS[s.kind].name, roundi(Crimes.PAYS[s.kind] * Crimes.worth(s.kind) / 10.0) * 10, Crime.where(s.at)], go_to.bind(s)])
	rows.append(["Hand somebody back", null, true])
	if not met.is_empty():
		rows.append(["They are waiting for %s by %s, with $%d" % [met.g.name, Crime.where(met.at), met.pay], null])
		rows.append(["Call it off", call_off])
	elif Guests.list().is_empty():
		rows.append(["There is nobody upstairs", null])
	else:
		for g: Dictionary in Guests.list():
			if g.paid:
				rows.append(["%s: they stopped answering" % g.name, null])
			else:
				rows.append(["Call about %s. Maybe $%d" % [g.name, price(g)], arrange.bind(g)])
	Hideout.page("The phone", "It still works. Nobody knows who pays the bill", rows)


## What somebody pays to have them back.
static func price(g: Dictionary) -> int:
	var base := {"banker": 1260, "landlord": 1140, "dentist": 1020, "costa": 1380, "bookie": 900, "undercover": 780, "talker": 120, "gambler": 180, "priest": 480}.get(g.kind, 450) as int
	return roundi(base * (1.7 if g.get("payer", false) else 1.0) * (1.25 if float(g.mood) > 0.6 else 0.8 if float(g.mood) < 0.25 else 1.0) / 10.0) * 10


static func arrange(g: Dictionary) -> void:
	Sfx.at("phone_pick", Game.player_pos() + Vector3.UP, -4.0)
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
	met = {"g": g, "at": f.at, "out": f.out, "pay": price(g), "ambush": trap, "cops": g.kind == "undercover", "state": "go", "t": 0.0}
	Hideout.me.m.waypoint = (f.at as Vector3) + Vector3.UP * 1.5
	Game.say("BUYER", ["Bring them. In one piece. Then we'll see.", "By the shop. You'll see a man looking at nothing.", "Fine. But I'm counting fingers."].pick_random(), 3.2)
	phone_page()


static func call_off() -> void:
	if met.has("man") and is_instance_valid(met.man):
		met.man.keep = false
		met.man.role = "ped"
	met = {}
	phone_page()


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
	return met.has("man") and Game.wanted == 0 and p.where().distance_to(met.at) < 7.0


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
	if gap > 7.0 or Game.wanted > 0:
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
	Save.earn(int(met.pay))
	Sfx.ui("ui", -8.0, 1.3)
	Game.shout(who, Folks.say(g, "thanks"), 2.8, Folks.first(g).to_upper())
	if p.haul.who == who:
		p.haul.drop()
	who.tied = false
	who.human.bind(false)
	who.remove_meta("file")
	who.awake = false
	who.rise(Game.world.sleepers._floor((met.at as Vector3) + (met.out as Vector3) * 2.0), "flee")
	man.role = "ped"
	man.state = Npc.S.WALK
	Game.world.crowd.nearest_goal(man)
	Guests.list().erase(g)
	Regulars.back(g, true)
	Hideout.data().trouble = maxf(0.0, float(Hideout.data().trouble) - 0.05)
	Game.notice.emit("$%d. That makes $%s" % [met.pay, Style.money(Save.cash)])
	Newspaper.note("payoff", {"name": g.name, "sum": met.pay})
	met = {}
	return true


func _brought() -> Npc:
	for n in Game.world.crowd.npcs:
		if is_instance_valid(n) and n.has_meta("file") and int(n.get_meta("file").id) == int(met.g.id) and not n.guest and n.rising < 0.0 and n.lying_at().distance_to(met.at) < 14.0:
			return n
	return null
