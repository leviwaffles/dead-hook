class_name Hideout extends Node
## The warehouse as something that belongs to the player: buying it, its doors, what can be used in it, and what is kept there.
## Everything lives in Save.house, one dictionary, so an old save simply starts without any of it.
const PRICE := 5000
const FIX := {                             # what can be paid for, one level after the other
	"roof": {"name": "Roof repair", "what": "no more buckets", "cost": 400, "most": 1},
	"lights": {"name": "Lights", "what": "see what you own", "cost": 250, "most": 3},
	"heat": {"name": "Heating", "what": "warm people talk sooner", "cost": 500, "most": 2},
	"paint": {"name": "Paint", "what": "a color somebody chose on purpose", "cost": 200, "most": 3},
	"walls": {"name": "Thicker walls", "what": "less noise gets out", "cost": 700, "most": 3},
	"locks": {"name": "Better locks", "what": "a raid takes longer to get in", "cost": 600, "most": 3},
	"rooms": {"name": "More holding rooms", "what": "8, then 13", "cost": 1500, "most": 2},
	"lift": {"name": "Freight elevator", "what": "takes several people up at once, on a cart", "cost": 2400, "most": 1},
	"coffee": {"name": "Coffee machine", "what": "even they like the coffee", "cost": 300, "most": 1},
	"cots": {"name": "Beds for the rooms", "what": "instead of a mat", "cost": 450, "most": 2},
	"shake": {"name": "Shakedown room", "what": "a file cabinet, then a clock that ticks", "cost": 350, "most": 2},
	"office": {"name": "Office", "what": "a desk worth sitting at", "cost": 400, "most": 2},
	"armory": {"name": "Weapons room", "what": "a cabinet, and room to stand", "cost": 400, "most": 1},
	"bedroom": {"name": "Nick's room", "what": "a real bed", "cost": 350, "most": 2},
	"kitchen": {"name": "Kitchen", "what": "counters, then a table", "cost": 350, "most": 2},
	"lounge": {"name": "Lounge", "what": "a couch, then a television", "cost": 300, "most": 2},
	"sign": {"name": "Neon sign", "what": "HOOK & SON, over the street", "cost": 800, "most": 1},
}
const PAINTS := [[Color(0.44, 0.45, 0.43), Color(0.50, 0.50, 0.45)], [Color(0.30, 0.42, 0.40), Color(0.52, 0.56, 0.48)], [Color(0.46, 0.36, 0.26), Color(0.60, 0.50, 0.36)], [Color(0.44, 0.44, 0.45), Color(0.56, 0.55, 0.53)]]
const FRESH := {"own": false, "fix": {}, "goods": [], "guests": [], "tips": [], "safe": 0, "rope": 4, "tarp": 0, "food": 0, "arms": ["crowbar"], "carry": [], "shots": {}, "stock": {}, "gear": {}, "clothes": ["work"], "wear": "work",
	"papers": [], "heads": [], "trouble": 0.0, "out": [], "known": {}, "seen_in": {}, "plan": -1, "missing": 0, "serial": 0, "night_no": 1, "asked": 0.0}
const FRONT_LOT := Vector2(18.6, -1.4)     # where one stands to buy the place
const BENCH := Vector2(3.4, 9.6)
const COOK := Vector2(15.3, 3.9)
const PHONE := Vector2(9.0, 1.5)
const DESK := Vector2(5.8, 7.7)
const SAFE := Vector2(2.7, 8.6)
const PLAN := Vector2(1.1, 2.3)
const COUNT := Vector2(13.1, 2.6)
const BED := Vector2(25.3, 4.6)
const CLOSET := Vector2(21.7, 1.3)
const BOARD := Vector2(1.5, 12.7)
const LIFT_UP := Vector2(24.0, 11.7)
static var lent := false                   # for one night of the story
static var me: Hideout                     # the one running now
var m: Mission
var w: Warehouse
var stuff: Furnish
var near := false
var tick := 0.0
var hold := 0.0                            # how long the key has been down
var hold_at := ""
var lift_to := 0.0                         # where the elevator goes
var riding := false
var goods_out := false                     # the goods stand on the floor now
var guests: Guests
var leads: Tips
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
	return [5, 8, 13][fixed("rooms")]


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
	stuff = Furnish.new(w)
	w.set_meta("stuff", stuff)
	w.add_child(stuff)
	stuff.all()
	_look_of_it()
	w.gate.swing(false)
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
	if m.roaming():
		add_child(Regulars.new())
	Newspaper.fresh()
	Closet.dress(Game.world.player, m.roaming())
	Arms.show_rack()
	Game.wanted_changed.connect(_photo)
	if m.roaming():
		guests.bring_in()
	w.platform.position.y = Warehouse.HIGH
	lift_to = Warehouse.HIGH


func _photo(level: int) -> void:
	if level > 0:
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
		w.paint[i].set_shader_parameter("tint", c[0] if i < 2 else c[1])
		w.paint[i].set_shader_parameter("grime", 0.9 if fixed("paint") == 0 else 0.35)
	for f in w.floors:
		f.set_shader_parameter("expose", 0.5 if fixed("roof") == 0 else 0.0)
	w.blind(owned() and fixed("lights") > 0)


func _why_shut(n: String) -> String:
	if not owned():
		return "Locked. The sign says it's for sale" if n == "front" and m.roaming() else "-" if n != "front" else "Locked"
	if n == "front" and Game.wanted > 0 and not Warehouse.inside(Game.player_pos()):
		return "Not with the police behind you"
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
	_gate()
	var at := Game.player_pos()
	near = at.distance_to(Warehouse.at(14, 13)) < 70.0
	if Game.stats.time > 45.0:
		Newspaper.snap("start")
	if owned():
		_goods()
	if stuff.sets.has("count") and near and int(stuff.sets.count.get_meta("n", -1)) != clampi(int((Save.cash + int(data().safe)) / 250.0), 0, 96):
		stuff.put("count")
		_floors()


func _floors() -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	var at := cam.global_position
	var within := Warehouse.inside(at)
	var up := Warehouse.upstairs(at)
	var flat := Vector2(at.x, at.z)
	var by_door := w.gate.amount > 0.0 or (w.doors.front as WalkDoor).amount > 0.0
	var ground := (within and not up) or (by_door and flat.distance_to(Vector2(Warehouse.X0 + 18, Warehouse.FRONT)) < 60.0)
	var uv := Warehouse.uv(at)
	if up: # down the stairs, down the shaft, and through the hole beside the office
		ground = ground or (uv.y < 11.9 and uv.x < 14.5) or uv.x > 20.0
	var upper := up or (within and (uv.x < 14.0 or uv.x > 22.0)) or (Warehouse.on_roof(at) and uv.x > 20.0)
	w.show_floors(ground, upper, true)
	stuff.show_floors(ground, upper)
	if guests:
		guests.show_floors(ground, upper)


## The big door: up when the player drives or walks up to it, down behind them, never on anything.
func _gate() -> void:
	var d := w.gate
	var p := Game.world.player
	var at := p.where()
	var c := d.global_position
	var off := Vector2(at.x - c.x, at.z - c.z)
	var within := Warehouse.inside(at) and not Warehouse.upstairs(at)
	var want := owned() and p.car != null and off.length() < (13.0 if within else 15.0) and absf(off.x) < 9.0 and (within or Game.wanted == 0)
	if owned() and p.car == null and within and d.open and off.length() < 4.0:
		want = true
	if d.open and not want:
		for v: Variant in Game.world.traffic.cars:
			if is_instance_valid(v) and absf(v.global_position.x - c.x) < 4.0 and absf(v.global_position.z - c.z) < v.d.length * 0.5 + 1.0:
				return
		if absf(off.x) < 3.0 and absf(off.y) < 1.4:
			return
	d.swing(want)


func _elevator(dt: float) -> void:
	var y := w.platform.position.y
	if y == lift_to:
		return
	w.platform.position.y = move_toward(y, lift_to, dt * 1.1)
	var by := w.platform.position.y - y
	for n: Node3D in [Game.world.player] + guests.on_lift():
		var q := Warehouse.uv(n.global_position)
		if Warehouse.LIFT.has_point(q) and absf(n.global_position.y - y) < 0.7:
			n.global_position.y += by
	if w.platform.position.y == lift_to:
		Sfx.at("clank", Warehouse.at(26, 11.7, lift_to), -6.0, 0.6)


func call_lift() -> void:
	lift_to = Warehouse.LOW if lift_to > Warehouse.LOW + 0.1 else Warehouse.HIGH
	Sfx.at("winch", Warehouse.at(26, 11.7, w.platform.position.y), -3.0, 0.7)


# ---------------------------------------------------------------- goods

## Whatever is left on the ground floor stays there: what lies where is written down, and put back the next time.
func _goods() -> void:
	if not m.roaming():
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
	elif goods_out and Game.player_pos().distance_to(Warehouse.at(14, 13)) > 110.0:
		goods_out = false
		for j: Variant in Junk.all.duplicate():
			if is_instance_valid(j) and j.has_meta("stored") and Warehouse.inside(j.global_position):
				if j.body:
					j.body.queue_free()
				else:
					j.queue_free()
		return
	if not goods_out:
		return
	var list := []
	for j: Variant in Junk.all:
		if not is_instance_valid(j) or j.lies_in != null or j.goods != "" or not j.is_inside_tree() or not Junk.KINDS.has(j.id) or j.id == "part" or Game.world.player.haul.thing == j:
			continue
		if not Warehouse.inside(j.global_position) or list.size() >= 40:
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
	var at := p.global_position
	if at.distance_to(Warehouse.at(14, 8)) > 45.0:
		return false
	if not data().own and m.roaming():
		return _for_sale(p)
	if not owned() or not Warehouse.inside(at):
		return false
	if guests.run(p, dt):
		return true
	if p.haul.who or p.haul.thing:
		if _lift_words(p):
			return true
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


func _for_sale(p: Player) -> bool:
	var q := Warehouse.at(FRONT_LOT.x + 1.0, FRONT_LOT.y, 0.0)
	if Vector2(p.global_position.x - q.x, p.global_position.z - q.z).length() > 3.2 or p.haul.who or p.haul.thing:
		return false
	if Save.cash < PRICE:
		p.prompt = "For sale. $%s for the warehouse" % Style.money(PRICE)
		p.prompt_action = ""
		return true
	p.prompt = "Buy the warehouse for $%s" % Style.money(PRICE)
	p.prompt_action = "interact"
	if Input.is_action_just_pressed("interact"):
		buy()
	return true


func buy() -> void:
	if Save.cash < PRICE or data().own:
		return
	data().own = true
	Save.earn(-PRICE)
	Sfx.ui("ui", -6.0, 1.3)
	_look_of_it()
	Game.notice.emit("It leaks, it's dark, and it's yours. The door opens now")


func _things() -> Array[Dictionary]:
	var out: Array[Dictionary] = [
		{"at": BENCH, "up": false, "r": 1.7, "words": func() -> String: return "Fix up the warehouse" if m.roaming() else "", "act": fix_page},
		{"at": Vector2(24.0, 11.7), "up": false, "words": _lift_text.bind(false), "act": call_lift},
		{"at": LIFT_UP, "up": true, "words": _lift_text.bind(true), "act": call_lift},
		{"at": Vector2(26.1, 11.7), "up": true, "r": 1.4, "words": _lift_text.bind(true), "act": call_lift},
		{"at": Vector2(26.1, 11.7), "up": false, "r": 1.4, "words": _lift_text.bind(false), "act": call_lift},
		{"at": BOARD, "up": true, "r": 1.6, "words": func() -> String: return "Read the board", "act": board_page},
		{"at": PLAN, "up": true, "r": 1.8, "words": func() -> String: return "Planning wall", "act": plan_page},
		{"at": PHONE, "up": true, "words": func() -> String: return "Use the phone" if m.roaming() else "", "act": phone_page},
		{"at": SAFE, "up": true, "words": func() -> String: return "Open the safe" if m.roaming() else "", "act": safe_page},
		{"at": DESK, "up": true, "words": func() -> String: return "Read old papers" if not data().papers.is_empty() else "", "act": papers_page},
		{"at": COOK, "up": true, "words": func() -> String: return "Cook something", "act": cook},
		{"at": BED, "up": true, "r": 1.6, "words": func() -> String: return "Sleep" if m.roaming() else "", "act": sleep},
		{"at": CLOSET, "up": true, "words": func() -> String: return "Change clothes", "act": closet_page},
		{"at": COUNT, "up": true, "words": func() -> String: return "Count it. $%s here, $%s in the safe" % [Style.money(Save.cash), Style.money(int(data().safe))], "act": count},
	]
	out.append_array(Arms.things())
	return out


func _lift_text(up: bool) -> String:
	if fixed("lift") == 0 or w.platform.position.y != lift_to:
		return ""
	var here := absf(w.platform.position.y - (Warehouse.HIGH if up else Warehouse.LOW)) < 0.1
	return ("Send the elevator down" if up else "Send the elevator up") if here else "Call the elevator"


func _lift_words(p: Player) -> bool:
	var q := Warehouse.uv(p.global_position)
	if not Warehouse.LIFT.grow(0.6).has_point(q):
		return false
	var t := _lift_text(Warehouse.upstairs(p.global_position))
	if t == "":
		return false
	p.prompt = t
	p.prompt_action = "interact"
	if Input.is_action_just_pressed("interact"):
		call_lift()
	return true


# ---------------------------------------------------------------- pages

static func page(title: String, sub: String, rows: Array) -> void:
	Game.page_opened.emit({"title": title, "sub": sub, "rows": rows})


func fix_page() -> void:
	var rows: Array = []
	for q: String in FIX:
		var f: Dictionary = FIX[q]
		var n := fixed(q)
		var name_: String = f.name if int(f.most) == 1 else "%s, level %d of %d" % [f.name, n, f.most]
		if n >= int(f.most):
			rows.append(["%s, done" % f.name, null])
			continue
		var c := fix_cost(q)
		rows.append(["%s: %s. $%s" % [name_, f.what, Style.money(c)], (func() -> void:
			improve(q)
			fix_page()) if Save.cash >= c else null])
	page("The warehouse", "$%s in your pocket" % Style.money(Save.cash), rows)


func improve(q: String) -> bool:
	var c := fix_cost(q)
	if fixed(q) >= int(FIX[q].most) or Save.cash < c:
		return false
	data().fix[q] = fixed(q) + 1
	Save.earn(-c)
	Sfx.at("winch", Game.player_pos(), -6.0, 1.4)
	match q:
		"roof": stuff.put("leaks")
		"rooms": stuff.put("cells"); stuff.put("board")
		"cots": stuff.put("cells")
		"lift": stuff.put("cart")
		"coffee": stuff.put("kitchen")
		"paint", "walls": pass
		"armory": stuff.put(q); Arms.show_rack()
		_: stuff.put(q)
	_look_of_it()
	return true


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
	for q: String in Save.heat:
		Save.heat[q] = maxf(0.0, float(Save.heat[q]) - 0.35)
	Save.known = maxf(0.0, Save.known - 0.25)
	Newspaper.write_roam()
	Save.keep()
	Game.slept.emit()
