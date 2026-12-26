class_name Hideout extends Node
## The rest of the garage as something that belongs to the player: buying it, its doors, what can be used in it, and what is kept there.
## Everything lives in Save.house, one dictionary, so an old save simply starts without any of it.
const PRICE := 5000
const FIX := {                             # what can be paid for, one level after the other
	"lights": {"name": "Lights", "what": "see what you own", "cost": 250, "most": 3},
	"heat": {"name": "Heating", "what": "warm people talk sooner", "cost": 500, "most": 2},
	"paint": {"name": "Paint", "what": "a color somebody chose on purpose", "cost": 200, "most": 3},
	"walls": {"name": "Thicker walls", "what": "less noise gets out", "cost": 700, "most": 3},
	"locks": {"name": "Better locks", "what": "a raid takes longer to get in", "cost": 600, "most": 3},
	"lift": {"name": "Freight elevator", "what": "takes several people up at once, on a cart", "cost": 2400, "most": 1},
	"coffee": {"name": "Coffee machine", "what": "even they like the coffee", "cost": 300, "most": 1},
	"cots": {"name": "Beds for the rooms", "what": "instead of a mat", "cost": 450, "most": 2},
	"shake": {"name": "Shakedown room", "what": "a file cabinet, then a clock that ticks", "cost": 350, "most": 2},
	"office": {"name": "Office", "what": "a desk worth sitting at", "cost": 400, "most": 2},
	"computer": {"name": "Office computer", "what": "finds any type of car and marks it on your map", "cost": 2500, "most": 1},
	"armory": {"name": "Weapons room", "what": "a cabinet, and room to stand", "cost": 400, "most": 1},
	"bedroom": {"name": "Nick's room", "what": "a real bed", "cost": 350, "most": 2},
	"kitchen": {"name": "Kitchen", "what": "counters, then a table", "cost": 350, "most": 2},
	"lounge": {"name": "Lounge", "what": "a couch, then a television", "cost": 300, "most": 2},
	"hand": {"name": "Hire Danny", "what": "he brings people down to the yard, and rides along to tie people up and load them", "cost": 5000, "most": 1},
	"sign": {"name": "Neon sign", "what": "HOOK & SON, over the yard", "cost": 800, "most": 1},
	"tunnel": {"name": "Secret tunnel", "what": "behind a shelf, a ramp down to the trains", "cost": 6500, "most": 1},
	"bridges": {"name": "Bridges", "what": "from our roof to the houses on both sides", "cost": 900, "most": 1},
	"lookout": {"name": "Lookout post", "what": "binoculars on the roof, and marks for whoever moves", "cost": 700, "most": 1},
	"floods": {"name": "Floodlights", "what": "four on the roof. Whoever storms the yard sees nothing for a while", "cost": 1100, "most": 1},
	"hangout": {"name": "Roof hangout", "what": "a fire, a grill, couches under an awning. Good for everybody", "cost": 1300, "most": 1},
	"switch": {"name": "Raid switch", "what": "one pull locks and darkens the garage, and sets off what else is there", "cost": 2200, "most": 1},
	"antenna": {"name": "Radio antenna", "what": "the police band, on the office computer", "cost": 1800, "most": 1, "needs": "computer"},
}
const LATER := ["tunnel", "bridges", "lookout", "floods", "antenna", "hangout", "switch"]      # what has a script of its own
const PAINTS := [ # downstairs, the front rooms, the passages, the wood
	[Color(0.44, 0.45, 0.43), Color(0.89, 0.77, 0.59), Color(0.81, 0.76, 0.62), Color(0.30, 0.42, 0.34)], [Color(0.30, 0.42, 0.40), Color(0.70, 0.81, 0.73), Color(0.70, 0.78, 0.70), Color(0.16, 0.34, 0.38)],
	[Color(0.46, 0.36, 0.26), Color(0.95, 0.70, 0.43), Color(0.92, 0.73, 0.51), Color(0.46, 0.20, 0.13)], [Color(0.44, 0.44, 0.45), Color(0.89, 0.89, 0.89), Color(0.81, 0.82, 0.85), Color(0.17, 0.22, 0.34)]]
const FRESH := {"own": false, "barred": false, "propped": false, "wagon": [], "fix": {}, "goods": [], "guests": [], "tips": [], "safe": 0, "tarp": 0, "food": 0, "arms": ["crowbar"], "carry": [], "shots": {}, "stock": {}, "gear": {}, "clothes": ["work"], "wear": "work",
	"papers": [], "heads": [], "trouble": 0.0, "out": [], "known": {}, "seen_in": {}, "plan": -1, "missing": 0, "serial": 0, "night_no": 1, "asked": 0.0, "bag": 0, "docks": {}, "trucks": {}, "marks": [], "bikes": 0, "under": {}}
const FRONT_LOT := Vector2(3.9, 2.65)      # where one stands to buy the place: in the hall, by the shutter
const BENCH := Vector2(-1.1, 8.3)
const COOK := Vector2(15.3, 3.9)
const PHONE := Vector2(9.0, 1.5)
const DESK := Vector2(5.8, 7.15)
const SAFE := Vector2(2.7, 8.6)
const PLAN := Vector2(1.1, 2.3)
const COUNT := Vector2(13.1, 1.0)
const BED := Vector2(25.3, 4.6)
const CLOSET := Vector2(21.7, 1.3)
const BOARD := Vector2(1.4, 14.65)
const LIFT_UP := Vector2(-7.4, 19.0)       # in front of the elevator, on both floors
static var lent := false                   # for one night of the story
static var me: Hideout                     # the one running now
var m: Mission
var w: Warehouse
var stuff: Furnish
var near := false
var tick := 0.0
var wall_cd := 0.0                         # until the planning wall is looked over again
var hold := 0.0                            # how long the key has been down
var hold_at := ""
var lift_to := 0.0                         # where the elevator goes
var riding := false
var goods_out := false                     # the goods stand on the floor now
var guests: Guests
var leads: Tips
var finder: Finder
static var loan := {}                      # what a lent warehouse has in it, apart from the player's own


static func data() -> Dictionary:
	var d := loan if lent else Save.house
	for q: String in FRESH:
		if not d.has(q):
			var v: Variant = FRESH[q]
			d[q] = v.duplicate(true) if v is Dictionary or v is Array else v
	return d


static func owned() -> bool:
	return lent or bool(data().own)


static func fixed(what: String) -> int:
	return clampi(int(data().fix.get(what, 0)), 0, int(FIX[what].most))


## Each level costs 1.6 times the one before.
static func fix_cost(what: String) -> int:
	return roundi(float(FIX[what].cost) * pow(1.6, fixed(what)) / 10.0) * 10


static func rooms() -> int:
	return 13


static func guest_in(room: int) -> Dictionary:
	for g: Dictionary in data().guests:
		if int(g.room) == room:
			return g
	return {}


func _init(mission: Mission) -> void:
	m = mission
	me = self


func _ready() -> void:
	w = Game.world.city.warehouse
	if w.has_meta("stuff"):
		w.get_meta("stuff").free()
	if m.roaming() and not Net.guest():
		_rooms_paid()
	add_child(Cameras.new())
	stuff = Furnish.new(w)
	w.set_meta("stuff", stuff)
	w.add_child(stuff)
	stuff.all()
	_look_of_it()
	w.gate.set_open(owned())
	_move_goods()
	_wagon()
	Game.world.city.garage_door.pull(Garage.lever())
	if Garage.propped():
		Game.world.city.garage_door.set_open(true)
	for n: String in w.doors:
		var d: WalkDoor = w.doors[n]
		d.shut()
		d.locked = _why_shut.bind(n)
	var side := Game.world.city.side_door
	side.locked = func() -> String: return "Not with the police behind you" if Game.wanted > 0 and not Garage.inside(Game.player_pos()) else ""
	guests = Guests.new(self)
	add_child(guests)
	leads = Tips.new(self)
	add_child(leads)
	finder = Finder.new(self)
	add_child(finder)
	add_child(Helper.new(self))
	for q: String in LATER:
		_later(q)
	add_child(Badge.new())
	if m.roaming():
		add_child(Regulars.new())
		add_child(Mutt.new(self))
	Newspaper.fresh()
	Closet.dress(Game.world.player, m.roaming())
	Arms.show_rack()
	Game.wanted_changed.connect(_photo)
	if m.roaming() and not Net.guest():
		guests.bring_in()
	w.platform.position.y = Warehouse.HIGH
	lift_to = Warehouse.HIGH
	w.shut_fence(fixed("lift") == 0)


## All thirteen rooms are open from the start now. Whoever paid for them before gets that back, once.
func _rooms_paid() -> void:
	var n := clampi(int(data().fix.get("rooms", 0)), 0, 2)
	data().fix.erase("rooms")
	if n > 0:
		var back: int = [0, 1500, 3900][n]
		Save.earn(back)
		Save.keep()
		Game.notice.emit.call_deferred("All the rooms are free now. You get back the $%s you paid" % Style.money(back))


## What stands by itself: put up when it is bought, and at the start when it was. Only in Free Roam.
func _later(q: String) -> void:
	if not m.roaming() or not owned() or fixed(q) == 0:
		return
	match q:
		"tunnel":
			if not Tunnel.built():
				add_child(Tunnel.new(self))
		"bridges":
			if not Bridges.built():
				add_child(Bridges.new(self))
		"lookout":
			if not Lookout.built():
				add_child(Lookout.new(self))
		"floods":
			if not Floods.built():
				add_child(Floods.new(self))
		"antenna":
			if not Antenna.built():
				add_child(Antenna.new(self))
		"hangout":
			if not Hangout.built():
				add_child(Hangout.new(self))
		"switch":
			if not Blackout.built():
				add_child(Blackout.new(self))


func _photo(level: int) -> void:
	if level > 0 and is_inside_tree():
		await get_tree().create_timer(2.0).timeout
		Newspaper.snap("wanted%d" % level)


func _exit_tree() -> void:
	if me == self:
		me = null
	if is_instance_valid(w):
		w.show_floors(false, false, false)
		if is_instance_valid(stuff):
			stuff.show_floors(false, false)


## Paint and damp, which change the materials that are already there.
func _look_of_it() -> void:
	var c: Array = PAINTS[fixed("paint")]
	for i in w.paint.size():
		w.paint[i].set_shader_parameter("tint", c[0] if i < 2 else c[i - 1])
		w.paint[i].set_shader_parameter("grime", (0.9 if i < 2 else 0.3) if fixed("paint") == 0 else 0.35 if i < 2 else 0.1)
	for q in w.panels:
		q.set_shader_parameter("tint", c[3])
	for f in w.floors:
		f.set_shader_parameter("expose", 0.0)
	w.blind(owned() and fixed("lights") > 0)
	w.owned_look(owned())


func _why_shut(n: String) -> String:
	if not owned():
		return "-"
	if n.begins_with("cell"):
		var i := int(n.trim_prefix("cell"))
		if i >= rooms():
			return "Boarded up"
	return ""


# ---------------------------------------------------------------- every tick

func _physics_process(dt: float) -> void:
	if not is_instance_valid(w) or Game.world == null or Game.world.player == null:
		return
	_floors()
	tick -= dt
	_elevator(dt)
	if tick > 0.0:
		return
	tick = 0.2
	w.gate.swing(owned()) # part of the garage once it is bought
	var at := Game.player_pos()
	near = at.distance_to(Warehouse.at(14, 13)) < 70.0
	if Game.stats.time > 45.0:
		Newspaper.snap("start")
	if owned():
		_goods()
	if stuff.sets.has("count") and near and int(stuff.sets.count.get_meta("n", -1)) != clampi(int((Save.cash + int(data().safe)) / 250.0), 0, 96):
		stuff.put("count")
		_floors()
	wall_cd -= 0.2
	if wall_cd <= 0.0 and m.roaming() and stuff.sets.has("wall") and at.distance_to(Warehouse.at(PLAN.x, PLAN.y, Warehouse.HIGH)) < 12.0 and Warehouse.upstairs(at):
		wall_cd = 2.0
		if str(stuff.sets.wall.get_meta("n", "")) != Tips.mark(Tips.entries()):
			stuff.put("wall")
			_floors()


func _floors() -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	var at := cam.global_position
	var within := Warehouse.inside(at)
	var up := Warehouse.upstairs(at)
	var uv := Warehouse.uv(at)
	var hall := owned() and Garage.inside(at)
	var ground := (within and not up) or (hall and w.gate.amount > 0.0)
	if up: # down the stairs and down the shaft
		ground = uv.x < 4.5 or uv.distance_to(Vector2(1.1, 9.0)) < 9.0
	# from downstairs: up the stairs when they are close, up the shaft, and through the hole under the office
	var climbs := within and (at.y > 2.4 or uv.distance_to(Vector2(1.1, 5.0)) < 9.0 or w.platform.position.y < Warehouse.HIGH)
	var upper := up or climbs or (hall and uv.distance_to(Warehouse.VOID.get_center()) < 12.0) or (Warehouse.on_roof(at) and uv.x > 20.0)
	w.show_floors(ground, upper, true)
	stuff.show_floors(ground, upper)
	if guests:
		guests.show_floors(ground, upper)


func _elevator(dt: float) -> void:
	var y := w.platform.position.y
	if is_equal_approx(y, lift_to): # a place is kept with less precision than a number
		return
	w.platform.position.y = move_toward(y, lift_to, dt * 1.1)
	w.shut_fence(w.platform.position.y < Warehouse.HIGH - 0.02)
	var by := w.platform.position.y - y
	for n: Node3D in [Game.world.player] + guests.on_lift():
		var q := Warehouse.uv(n.global_position)
		if Warehouse.LIFT.has_point(q) and absf(n.global_position.y - y) < 0.7:
			n.global_position.y += by
	for v: Variant in Game.world.traffic.cars: # a motorcycle fits on it
		if is_instance_valid(v) and v is Bike and Warehouse.LIFT.has_point(Warehouse.uv(v.global_position)) and absf(v.global_position.y - y) < 0.7:
			v.freeze = true
			v.global_position.y += by
	for n: Variant in Game.world.crowd.npcs: # and whoever was left lying on it
		if is_instance_valid(n) and n.state == Npc.S.DOWN and not n.held and n.rising < 0.0 and n != Game.world.player.haul.who:
			var at: Vector3 = n.lying_at()
			if Warehouse.LIFT.has_point(Warehouse.uv(at)) and at.y > y - 0.2 and at.y < y + 0.9:
				for r: RigidBody3D in n.human.rag:
					r.global_position.y += by
	if is_equal_approx(w.platform.position.y, lift_to):
		Sfx.at("clank", Warehouse.at(-10.7, 18.4, lift_to), -6.0, 0.6)


func call_lift() -> void:
	if fixed("lift") == 0:
		fix_page()
		return
	lift_to = Warehouse.LOW if lift_to > Warehouse.LOW + 0.1 else Warehouse.HIGH
	if Net.me:
		Net.me.tell(0, "lift", [lift_to])
	Sfx.at("winch", Warehouse.at(-10.7, 18.4, w.platform.position.y), -3.0, 0.7)


# ---------------------------------------------------------------- goods

## The wagon stands by the bench once the place is the player's own.
func _wagon() -> void:
	if owned() and m.roaming() and Wagon.mine == null:
		add_child(Wagon.new())
		Wagon.mine.back_again()


## What was kept across the street, before that became part of the garage, goes on and in front of the shelves here.
func _move_goods() -> void:
	var n := 0
	for e: Dictionary in Save.house.get("goods", []):
		if (e.at as Vector3).z < -49.0:
			e.at = Warehouse.at(0.6 - 0.75 * (n % 3), 13.0 + 0.8 * (n / 3 % 9), Warehouse.LOW + 0.02 + 0.6 * (n / 27))
			n += 1


## Whatever is left on the new ground floor stays there: what lies where is written down, and put back the next time.
func _goods() -> void:
	if not m.roaming() or not Homes.keeper():
		return
	if near and not goods_out:
		goods_out = true
		for e: Dictionary in data().goods:
			if not Junk.KINDS.has(e.id):
				continue
			var j := Junk.make(e.id, e.at, e.get("yaw", 0.0), e.get("tag", ""), e.get("tint", Color(0, 0, 0, 0)))
			j.hot = e.get("hot", false)
			j.worth = int(e.get("worth", 0))
			j.set_meta("stored", true)
			j.set_meta("tint", e.get("tint", Color(0, 0, 0, 0)))
	elif goods_out and not Homes.here(Warehouse.at(14, 13), 110.0):
		goods_out = false
		for j: Variant in Junk.all.duplicate():
			if is_instance_valid(j) and j.has_meta("stored") and Garage.holds(j.global_position):
				if j.body:
					j.body.queue_free()
				else:
					j.queue_free()
		return
	if not goods_out:
		return
	var list := []
	for j: Variant in Junk.all:
		if not is_instance_valid(j) or j.lies_in != null or j.goods != "" or not j.is_inside_tree() or not Junk.KINDS.has(j.id) or j.id == "part" or Game.world.player.haul.thing == j or Loads.taken(j):
			continue
		if not Garage.holds(j.global_position) or list.size() >= 80 or (j.has_meta("native") and not Warehouse.inside(j.global_position)):
			continue
		j.set_meta("stored", true)
		var at: Vector3 = j.global_position - Vector3(0, j.size.y * 0.5, 0)
		list.append({"id": j.id, "tag": j.tag, "worth": j.worth, "hot": j.hot, "at": at.snapped(Vector3.ONE * 0.01), "yaw": snappedf(j.global_rotation.y, 0.01), "tint": j.get_meta("tint", Color(0, 0, 0, 0))})
	if str(list) != str(data().goods):
		data().goods = list
		Save.keep()


# ---------------------------------------------------------------- what can be used

## Called while on foot, before anything else that wants the key. True when it has the player's attention.
func run(p: Player, dt: float) -> bool:
	if not p.can_act() or p.action != "" or p.blocking:
		return false
	if Hangout.seated():
		return Hangout.me.run(p)
	var ride := _lift_words(p)
	if ride != "":
		return _by_lift(p, ride)
	if Wagon.mine and Wagon.mine.run(p):
		return true
	var at := p.global_position
	if m.roaming() and Mutt.me and Mutt.me.run(p):
		return true
	if _lever(p):
		return true
	if m.roaming() and owned() and Helper.me and not Helper.me.side.out and Helper.me.run(p):
		return true
	if Lookout.built() and Lookout.me.run(p):
		return true
	if Blackout.built() and Blackout.me.run(p):
		return true
	if Floods.built() and Floods.me.run(p):
		return true
	if Hangout.built() and Hangout.me.run(p):
		return true
	if Bridges.built() and Bridges.me.run(p): # has a long reach, so it comes after what stands close by
		return true
	if at.distance_to(Warehouse.at(14, 8)) > 45.0:
		return false
	if not data().own and m.roaming():
		return _for_sale(p)
	if not owned():
		return false
	if _ladder(p):
		return true
	if not Warehouse.inside(at):
		return false
	if guests.run(p, dt):
		return true
	if p.haul.who or p.haul.thing:
		return false
	var best := {}
	var score := 0.35
	for q: Dictionary in _things():
		var to: Vector3 = Warehouse.at(q.at.x, q.at.y, Warehouse.HIGH if q.up else Warehouse.LOW) - at
		if absf(to.y) > 1.0:
			continue
		to.y = 0.0
		if to.length() > q.get("r", 1.5):
			continue
		var s: float = 1.0 - to.length() * 0.25 + (to.normalized().dot(p.forward()) * 0.4 if to.length() > 0.4 else 0.4)
		if s > score:
			score = s
			best = q
	if best.is_empty():
		return false
	var words: String = best.words.call()
	if words == "":
		return false
	p.prompt = words
	p.prompt_action = "interact"
	if Input.is_action_just_pressed("interact"):
		best.act.call()
	return true


## The lever by the garage door: in the middle it opens by itself, up it stays open, down it stays shut whoever comes.
func _lever(p: Player) -> bool:
	if not m.roaming() or p.haul.who or p.haul.thing or not Garage.inside(p.global_position):
		return false
	var to := Garage.LEVER + Vector3(0, 0, -0.6) - p.global_position
	to.y = 0.0
	if to.length() > 1.5 or to.normalized().dot(p.forward()) < 0.45:
		return false
	var to_ := {0: 1, 1: -1, -1: 0}[Garage.lever()] as int
	p.prompt = {1: "Keep the garage door open", -1: "Lock the garage door", 0: "Unlock the garage door"}[to_]
	p.prompt_action = "shove"
	if Input.is_action_just_pressed("shove"):
		data().barred = to_ < 0
		data().propped = to_ > 0
		Save.keep()
		Game.world.city.garage_door.pull(to_)
		Sfx.at("clank", Garage.LEVER + Vector3.UP * 1.2, -8.0, 0.8, 5.0)
		Game.notice.emit({1: "The garage door stays open", -1: "The garage door is locked", 0: "The garage door opens and shuts by itself"}[to_])
	return true


## The way out over the roof, and back in.
func _ladder(p: Player) -> bool:
	if p.haul.who or p.haul.thing:
		return false
	var top := Warehouse.at(Warehouse.LADDER, 1.0, Warehouse.ROOF + 0.05)
	var foot := Warehouse.at(Warehouse.LADDER, -1.0, 0.05)
	var up := p.global_position.distance_to(foot) < 1.3
	if not up and p.global_position.distance_to(top) > 1.4:
		return false
	if up and Game.wanted > 0:
		return false
	p.prompt = "Climb up to the roof" if up else "Climb down to the yard"
	p.prompt_action = "interact"
	if Input.is_action_just_pressed("interact"):
		for i in 4:
			Sfx.at("clank", foot + Vector3.UP * 2.0, -14.0, 1.5 + 0.1 * (i % 2), 5.0, i * 0.16)
		p.velocity = Vector3.ZERO
		p.place(top if up else foot, PI if up else 0.0)
	return true


func _for_sale(p: Player) -> bool:
	var q := Warehouse.at(FRONT_LOT.x, FRONT_LOT.y, 0.0)
	if Vector2(p.global_position.x - q.x, p.global_position.z - q.z).length() > 2.8 or p.global_position.y > 2.0 or p.haul.who or p.haul.thing:
		return false
	if Save.cash < PRICE:
		p.prompt = "For sale. $%s for the rest of the building" % Style.money(PRICE)
		p.prompt_action = ""
		return true
	p.prompt = "Buy the rest of the building for $%s" % Style.money(PRICE)
	p.prompt_action = "interact"
	if Input.is_action_just_pressed("interact"):
		buy()
	return true


func buy() -> void:
	Ask.first(PRICE, "buy the rest of the building for $%s" % Style.money(PRICE), _buy)


func _buy() -> void:
	if Save.cash < PRICE or data().own:
		return
	data().own = true
	Save.earn(-PRICE, "The rest of the building")
	Sfx.ui("ui", -6.0, 1.3)
	_look_of_it()
	_wagon()
	Game.notice.emit("It's dark, it's dusty, and it's yours. Four more spaces, a wagon, and a whole upstairs")


func _things() -> Array[Dictionary]:
	var out: Array[Dictionary] = [
		{"at": BENCH, "up": false, "r": 1.7, "words": func() -> String: return "Fix up the place" if m.roaming() else "", "act": fix_page},
		{"at": BOARD, "up": true, "r": 1.6, "words": func() -> String: return "Read the board", "act": board_page},
		{"at": PLAN, "up": true, "r": 1.8, "words": func() -> String: return "Planning wall", "act": plan_page},
		{"at": PHONE, "up": true, "words": func() -> String: return "Use the phone" if m.roaming() else "", "act": phone_page},
		{"at": SAFE, "up": true, "words": func() -> String: return "Open the safe" if m.roaming() else "", "act": safe_page},
		{"at": Cameras.STAND, "up": true, "r": 1.7, "words": func() -> String: return "Watch the cameras", "act": func() -> void: Cameras.me.watch()},
		{"at": Finder.STAND, "up": true, "r": 1.1, "words": finder.words, "act": finder.use},
		{"at": DESK, "up": true, "words": func() -> String: return "Read old papers" if not data().papers.is_empty() else "", "act": papers_page},
		{"at": COOK, "up": true, "words": func() -> String: return "Cook something", "act": cook},
		{"at": BED, "up": true, "r": 1.6, "words": func() -> String: return "Sleep" if m.roaming() else "", "act": sleep},
		{"at": CLOSET, "up": true, "words": func() -> String: return "Change clothes", "act": closet_page},
		{"at": COUNT, "up": true, "words": func() -> String: return "Count it. $%s here, $%s in the safe" % [Style.money(Save.cash), Style.money(int(data().safe))], "act": count},
	]
	out.append_array(Arms.things())
	return out


func _lift_text(up: bool) -> String:
	if fixed("lift") == 0:
		return "Get the freight elevator running, $%s" % Style.money(int(FIX.lift.cost)) if FIX.lift.cost is int else ""
	if not is_equal_approx(w.platform.position.y, lift_to):
		return ""
	var here := absf(w.platform.position.y - (Warehouse.HIGH if up else Warehouse.LOW)) < 0.1
	return ("Send the elevator down" if up else "Send the elevator up") if here else "Call the elevator"


## What the elevator's key would do from here, or "". It is the same key whatever the hands are doing: with the wagon, with somebody over the
## shoulder, or with nothing.
func _lift_words(p: Player) -> String:
	if not owned() or not Warehouse.inside(p.global_position):
		return ""
	var q := Warehouse.uv(p.global_position)
	if not Warehouse.LIFT.grow(0.6).has_point(q):
		if q.distance_to(LIFT_UP) > 1.5:
			return ""
		var to := Warehouse.LIFT.get_center() - q
		var on := Warehouse.at(q.x + to.x, q.y + to.y) - Warehouse.at(q.x, q.y)
		if on.normalized().dot(p.forward()) < 0.2:
			return ""
	return _lift_text(Warehouse.upstairs(p.global_position))


func _by_lift(p: Player, words: String) -> bool:
	p.haul.shuts = true # the other key belongs to the elevator here
	var f := ". %s to %s" % [Controls.label("shove"), words.left(1).to_lower() + words.substr(1)]
	if Input.is_action_just_pressed("shove"):
		call_lift()
		return true
	if Wagon.mine and Wagon.mine.run(p, true):
		p.prompt += f
		return true
	if p.haul.who and guests.run(p, 0.0):
		p.prompt += f
		return true
	p.prompt_action = "interact"
	if p.haul.who or p.haul.thing:
		if p.haul.heave >= 0.0 or p.haul.thing or not p.haul._spot().is_empty():
			return false
		p.prompt = "Put down" + f
		if p.haul.lift >= 1.0 and Input.is_action_just_pressed("interact"):
			p.haul.drop()
		return true
	var n := p.haul._nearest()
	if n:
		if not n.tied:
			return false
		p.prompt = "Pick up" + f
		if Input.is_action_just_pressed("interact"):
			p.haul.pick(n)
		return true
	p.prompt = words
	p.prompt_action = "shove"
	return true


# ---------------------------------------------------------------- pages

static func page(title: String, sub: String, rows: Array, at := "") -> void: # at: the row to stand on, by a part of its text
	Game.page_opened.emit({"title": title, "sub": sub, "rows": rows, "at": at})


func fix_page() -> void:
	var rows: Array = []
	if not Floods.row().is_empty():
		rows.append(Floods.row())
	for q: String in FIX:
		var f: Dictionary = FIX[q]
		var n := fixed(q)
		var name_: String = f.name if int(f.most) == 1 else "%s, level %d of %d" % [f.name, n, f.most]
		if n >= int(f.most):
			var no := Blackout.missing() if q == "switch" else ""
			rows.append(["%s, done%s" % [f.name, ". It would do more with %s" % no if no != "" else ""], null])
			continue
		var c := fix_cost(q)
		if f.has("needs") and fixed(f.needs) == 0:
			rows.append(["%s: %s. $%s. It needs the %s first" % [name_, f.what, Style.money(c), str(FIX[f.needs].name).to_lower()], null])
			continue
		rows.append(["%s: %s. $%s" % [name_, f.what, Style.money(c)], (func() -> void:
			improve(q)
			fix_page()) if Save.cash >= c else null])
	page("The rest of the garage", "$%s in your pocket" % Style.money(Save.cash), rows)


## Whether anybody is close enough to see what goes on in here.
func seen() -> bool:
	return near or (Net.me != null and Share.near_others(Warehouse.at(14, 13), 70.0))


func improve(q: String) -> bool:
	var c := fix_cost(q)
	if fixed(q) >= int(FIX[q].most) or Save.cash < c or FIX[q].has("needs") and fixed(FIX[q].needs) == 0:
		return false
	return Ask.first(c, "%s for $%s" % [("hire Danny" if q == "hand" else "buy the " + str(FIX[q].name).to_lower()), Style.money(c)], _improve.bind(q))


func _improve(q: String) -> bool:
	var c := fix_cost(q)
	if fixed(q) >= int(FIX[q].most) or Save.cash < c or FIX[q].has("needs") and fixed(FIX[q].needs) == 0:
		return false
	data().fix[q] = fixed(q) + 1
	Save.earn(-c, str(FIX[q].name))
	Sfx.at("winch", Game.player_pos(), -6.0, 1.4)
	made(q)
	return true


## What a level of it changes in the building.
func made(q: String) -> void:
	if q in LATER:
		_later(q)
		_look_of_it()
		return
	match q:
		"cots": stuff.put("cells")
		"lift":
			stuff.put("cart")
			w.shut_fence(false)
		"coffee": stuff.put("kitchen")
		"paint", "walls", "hand": pass
		"armory": stuff.put(q); Arms.show_rack()
		_: stuff.put(q)
	_look_of_it()


func board_page() -> void:
	guests.board_page()


func plan_page() -> void:
	Tips.wall_page()


func phone_page() -> void:
	Tips.phone_page()


func safe_page() -> void:
	var d := data()
	var rows: Array = []
	for n: int in [500, 2500]:
		rows.append(["Put $%s in" % Style.money(n), _move_cash.bind(n) if Save.cash >= n else null])
	rows.append(["Put everything in", _move_cash.bind(Save.cash) if Save.cash > 0 else null])
	for n: int in [500, 2500]:
		rows.append(["Take $%s out" % Style.money(n), _move_cash.bind(-n) if int(d.safe) >= n else null])
	rows.append(["Take everything out", _move_cash.bind(-int(d.safe)) if int(d.safe) > 0 else null])
	page("The safe", "$%s in here, $%s in your pocket. What's in here stays here when you get arrested" % [Style.money(int(d.safe)), Style.money(Save.cash)], rows)


func _move_cash(n: int) -> void:
	data().safe = int(data().safe) + n
	Save.earn(-n)
	Sfx.ui("ui", -10.0, 1.2)
	safe_page()


func count() -> void:
	Game.notice.emit(["It's all there. You counted twice", "Still short of a boat", "It smells like other people's pockets", "Some of it is wet"].pick_random())


func cook() -> void:
	var p := Game.world.player
	Sfx.at("spray", Warehouse.at(15.0, 4.5, Warehouse.HIGH + 0.9), -14.0, 1.5) if ResourceLoader.exists("res://assets/audio/spray.wav") else null
	p.hp = 100.0
	p.stamina = 1.0
	data().food = mini(13, int(data().food) + 6)
	Save.keep()
	Game.notice.emit("Beans and eggs. You feel better, and there are %d plates for the rooms" % int(data().food))


func closet_page() -> void:
	Closet.page()


func papers_page() -> void:
	Newspaper.archive()


## Sleeping saves, and the next night begins: other weather, calmer streets, hungrier people.
func sleep() -> void:
	if Game.wanted > 0:
		Game.notice.emit("Not with that noise outside")
		return
	var who := Guests.waiting()
	if not who.is_empty():
		Game.notice.emit("%s is still sitting %s. Find them a room first" % [Folks.first(who), "on the chair upstairs" if int(who.room) == Guests.CHAIR else "on the cart" if int(who.room) >= Guests.CART else "downstairs"])
		return
	guests.next_night()
	data().night_no = int(data().night_no) + 1
	data().hour = Regulars.FROM
	Closet.fade(0.30)
	Game.world.police.board.clear()
	for q: String in Save.heat:
		Save.heat[q] = maxf(0.0, float(Save.heat[q]) - 0.35)
	Save.known = maxf(0.0, Save.known - 0.25)
	Newspaper.write_roam()
	Save.keep()
	Game.slept.emit()
