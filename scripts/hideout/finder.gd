class_name Finder extends Node
## The computer in the office: pick a type of car, and it knows where some stand parked in the city. Any number of them can be marked on the map.
## Streets far away are empty until somebody comes near, so what it names is booked there: Traffic puts exactly that car in that place. Marks are
## saved with the place and the kind, and the car is put back there the next time. A mark goes when its car has been taken.
const STAND := Vector2(4.0, 7.75)          # the middle of the desk
const TINT := Color(0.36, 0.86, 0.62)
const MOST := 12                           # marks at once
var h: Hideout
var tick := 0.0
var back := false                          # what was marked last time is booked again


func _init(hideout: Hideout) -> void:
	h = hideout


func _physics_process(dt: float) -> void:
	if not h.m.roaming() or Game.world == null or Game.world.traffic == null:
		return
	if not back:
		back = true
		_restore()
	tick -= dt
	if tick <= 0.0:
		tick = 0.5
		_mind()


# ---------------------------------------------------------------- the places

## Every parking place of a block, in the order Traffic counts them.
static func _spots(k: Vector2i) -> Array[Transform3D]:
	var c := Game.world.city
	if k == Vector2i.ZERO:
		return c.parking
	var none: Array[Transform3D] = []
	return none if City.by_hand(k) else c.parks_of(k)


static func _book(k: Vector2i, i: int, kind: String, t: Transform3D) -> Dictionary:
	var tr := Game.world.traffic
	if not tr.booked.has([k, i]):
		tr.booked[[k, i]] = {"k": k, "i": i, "kind": kind, "at": t.origin, "t": t, "mark": false}
		tr.chosen[[k, i]] = kind
	return tr.booked[[k, i]]


## How many of a kind it can find: the common ones are everywhere, a supercar isn't.
static func _many(kind: String) -> int:
	return clampi(2 + roundi(float(CarSpecs.of(kind).parked) * 0.6), 3, 9)


## Where cars of this kind stand, the nearest first.
static func places(kind: String) -> Array:
	if CarSpecs.BIKES.has(kind):
		return BikeSpots.me.places(kind) if BikeSpots.me else []
	var tr := Game.world.traffic
	for k: Vector2i in tr.parked: # the ones that stand there now
		var list := _spots(k)
		for i: int in tr.parked[k]:
			var v: Variant = tr.parked[k][i]
			if is_instance_valid(v) and v.kind == kind and not v.stolen and v.driver == null and i < list.size():
				_book(k, i, kind, list[i])
	var out := tr.booked.values().filter(func(e: Dictionary) -> bool: return e.kind == kind and not tr.taken.has([e.k, e.i]))
	var r := RandomNumberGenerator.new()
	r.randomize()
	var long: float = Garage.half_of(kind).y * 2.0
	for tries in 500: # and a few in streets nobody has been to
		if out.size() >= _many(kind):
			break
		var k := Vector2i(r.randi_range(-City.EDGE, City.EDGE), r.randi_range(-City.EDGE, City.EDGE))
		if City.by_hand(k) or tr.parked.has(k) or out.any(func(e: Dictionary) -> bool: return e.k == k):
			continue
		var list := _spots(k)
		if list.is_empty():
			continue
		var i := r.randi() % list.size()
		var t := list[i]
		if tr.booked.has([k, i]) or tr.taken.has([k, i]) or (t.origin.y > 0.1 and long > 5.6) or tr.yields(k, i, t, long):
			continue
		if tr.reserved.any(func(q: Vector3) -> bool: return q.distance_to(t.origin) < 9.0):
			continue
		out.append(_book(k, i, kind, t))
	var me := Game.player_pos()
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.at.distance_squared_to(me) < b.at.distance_squared_to(me))
	return out.slice(0, 9)


# ---------------------------------------------------------------- the marks

static func marks() -> Array:
	if Game.world == null or Game.world.traffic == null or Game.world.mission == null or not Game.world.mission.roaming():
		return []
	return (Game.world.traffic.booked.values() + (BikeSpots.me.booked.values() if BikeSpots.me else [])).filter(func(e: Dictionary) -> bool: return e.mark)


static func _write() -> void:
	Hideout.data()["marks"] = marks().map(func(e: Dictionary) -> Array: return [e.k.x, e.k.y, e.i, e.kind])
	Save.keep()


static func mark(e: Dictionary, on: bool) -> bool:
	if on and Lookout.many() >= MOST:
		Game.notice.emit("The map has room for %d marks" % MOST)
		return false
	e.mark = on
	if not on:
		_no_arrows(e)
	_write()
	return true


static func _no_arrows(e: Dictionary) -> void:
	var m := Game.world.mission
	if m.waypoint != Vector3.INF and Vector2(m.waypoint.x - e.at.x, m.waypoint.z - e.at.z).length() < 0.5:
		m.waypoint = Vector3.INF


## Somebody took the car, or it never got its place: nothing to go to any more.
func _mind() -> void:
	var tr := Game.world.traffic
	var gone := false
	for e: Dictionary in tr.booked.values():
		var here: Dictionary = tr.parked.get(e.k, {})
		if tr.taken.has([e.k, e.i]) or (here.has(e.i) and not is_instance_valid(here[e.i]) and not tr.park_queue.any(func(q: Array) -> bool: return q[0] == e.k and q[1] == e.i)):
			tr.booked.erase([e.k, e.i])
			if e.mark:
				e.mark = false
				_no_arrows(e)
				gone = true
	if BikeSpots.me:
		for e: Dictionary in BikeSpots.me.booked.values():
			if e.mark and BikeSpots.me.put.get(e.id, e) == null and not BikeSpots.me.fresh.has(e.id):
				BikeSpots.me.booked.erase(e.id)
				e.mark = false
				_no_arrows(e)
				gone = true
	if gone:
		_write()


func _restore() -> void:
	var tr := Game.world.traffic
	for q: Variant in Hideout.data().get("marks", []):
		if not q is Array or q.size() < 4 or not CarSpecs.knows(q[3]):
			continue
		if CarSpecs.BIKES.has(q[3]):
			if BikeSpots.me:
				BikeSpots.me.remember(Vector3i(int(q[0]), int(q[1]), int(q[2])), q[3])
			continue
		var k := Vector2i(int(q[0]), int(q[1]))
		var list := _spots(k)
		var i := int(q[2])
		if i < 0 or i >= list.size():
			continue
		var e := _book(k, i, q[3], list[i])
		e.mark = true
		for n: int in tr.parked.get(k, {}).keys(): # something else was put there a moment ago, or stands in the way
			var v: Variant = tr.parked[k][n]
			if n == i or (is_instance_valid(v) and not v.stolen and v.driver == null and v.global_position.distance_to(e.at) < 9.0):
				if is_instance_valid(v):
					tr.remove(v)
				tr.parked[k].erase(n)


# ---------------------------------------------------------------- at the desk

func words() -> String:
	if not h.m.roaming():
		return ""
	return "Find a car" if Hideout.fixed("computer") > 0 else "Buy a computer for $%s" % Style.money(Hideout.fix_cost("computer"))


func use() -> void:
	if Hideout.fixed("computer") > 0:
		page()
		return
	var c := Hideout.fix_cost("computer")
	Hideout.page("A computer for the office?", "It finds any type of car in the city and marks it on your map. You have $%s" % Style.money(Save.cash), [
		["Buy it for $%s" % Style.money(c) if Save.cash >= c else "You need $%s" % Style.money(c), (func() -> void:
			if h.improve("computer"):
				page()) if Save.cash >= c else null]])


func page(at := "") -> void:
	var rows := []
	var on := marks()
	if Antenna.built():
		rows.append(["Radio: what the police say", func() -> void: Antenna.me.watch()])
	if not on.is_empty():
		rows.append(["Take all %d marks off the map" % on.size() if on.size() > 1 else "Take the mark off the map", func() -> void:
			for e: Dictionary in marks():
				e.mark = false
				_no_arrows(e)
			_write()
			page()])
	if not Save.house.get("till", []).is_empty():
		rows.append(["Who bought, sold and earned what", Till.page.bind(page)])
	var kinds := CarSpecs.weights("parked").keys()
	kinds.append_array(BikeSpots.KINDS.keys())
	kinds.sort_custom(func(a: String, b: String) -> bool: return CarSpecs.of(a).type < CarSpecs.of(b).type)
	for k: String in kinds:
		var s: Dictionary = CarSpecs.of(k)
		var n := on.filter(func(e: Dictionary) -> bool: return e.kind == k).size()
		rows.append(["%s: %s, sells for up to $%s%s" % [s.type, s.name, Style.money(roundi(s.pay * Crimes.ALLEY) * h.m.jobs.pay_for_kind(k)), ", %d marked" % n if n > 0 else ""], kind_page.bind(k)])
	Hideout.page("Which type of car?", "It knows where they are parked tonight. Mark up to %d of them, of any type" % MOST, rows, at)


func kind_page(kind: String, at := "") -> void:
	var s: Dictionary = CarSpecs.of(kind)
	var rows := []
	var list := places(kind)
	for e: Dictionary in list:
		var far := Vector2(e.at.x - Game.player_pos().x, e.at.z - Game.player_pos().z).length()
		var text := "%s, %s" % [Jobs.where(e.at), "%d m" % (roundi(far / 10.0) * 10) if far < 1000.0 else "%.1f km" % (far / 1000.0)]
		rows.append(["%s  %s" % ["[ X ]" if e.mark else "[    ]", text], func() -> void:
			mark(e, not e.mark)
			kind_page(kind, text)])
	if list.is_empty():
		rows.append(["None parked anywhere right now", null])
	elif list.any(func(e: Dictionary) -> bool: return not e.mark):
		rows.append(["Mark all of them", func() -> void:
			for e: Dictionary in list:
				if not e.mark and not mark(e, true):
					break
			kind_page(kind)])
	rows.append(["Another type", page.bind("%s: %s" % [s.type, s.name])])
	Hideout.page("%s: %s" % [s.type, s.name], "%d of %d marks used. On the map, click one and arrows lead you there" % [marks().size(), MOST], rows, at)
