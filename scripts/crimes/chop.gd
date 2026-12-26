class_name CrimeChop extends Crime
## The chop shop: take a car in the garage apart, piece by piece. What reaches the bench is stock, and is sold from there or driven to a body shop.
## Options: cars (story: names of the cars, in order), back (the one that has to be put together again), undo (true while doing that), clock.
const SHARE := {"door": 0.07, "lid": 0.08, "wheel": 0.055, "seats": 0.04, "engine": 0.42, "bumper": 0.03, "grille": 0.012, "lamp": 0.012, "glass": 0.03, "hood": 0.05, "fender": 0.03, "dash": 0.03,
	"radio": 0.03, "mirror": 0.008, "plate": 0.004, "steering": 0.015, "battery": 0.015, "radiator": 0.025, "gearbox": 0.10, "exhaust": 0.03}
const TIME := {"door": 2.6, "lid": 2.2, "wheel": 2.4, "seats": 2.0, "engine": 5.0, "bumper": 1.8, "grille": 1.0, "lamp": 0.8, "glass": 2.0, "hood": 2.0, "fender": 2.0, "dash": 2.2,
	"radio": 0.9, "mirror": 0.7, "plate": 0.5, "steering": 1.0, "battery": 0.8, "radiator": 1.6, "gearbox": 3.5, "exhaust": 2.2}
const SMALL := ["grille", "lamp", "radio", "mirror", "plate", "steering", "battery"] # these go in a pocket or a box, without a walk to the bench
const NAMES := {"door_f": "right front door", "door_l": "left rear door", "door_r": "right rear door", "trunk": "trunk lid", "hatch": "hatch", "gate": "tailgate", "back": "rear door", "back_l": "left rear door", "back_r": "right rear door", "roll": "rear door"}
var v: Vehicle
var parts: Array = []                     # {name, kind, at, piece, off}
var stock := 0
var stocked := 0                          # pieces on the bench
var queue: Array = []
var rebuild := false
var hot := false
var knock := -1.0
var before := 0                           # pieces that were gone when this began
var under := {}                           # what stands in the engine bay


func start() -> void:
	if story:
		queue = o.cars.duplicate()
		go("fetch")
		return
	v = o.car
	home = v.global_position
	hot = Game.world.police.board.get(v.get_instance_id(), -1) == v.plate or v.is_police
	_begin(v)


func _begin(c: Vehicle) -> void:
	v = c
	v.hold()
	v.engine_on = false
	v.lights_on = false
	v.set_meta("asked", true)
	v.set_meta("stripped", true)
	if story:
		Garage.gone(v)
	elif Bench.others(v).is_empty():
		m.garage.take(v)
	v.keep = true
	parts = _parts(v)
	if not o.has("only"):
		_more()
	else:
		parts = parts.filter(func(e: Dictionary) -> bool: return e.kind in o.only).slice(-int(o.get("most", 9)))
	for e in parts: # what somebody took off it before is on the bench, or sold
		if key(e) in v.get_meta("off", []) or key(e) in v.get_meta("out", []):
			e.off = true
			e.in = true
			before += 1
	hot = hot or bool(o.get("hot", false))
	knock = randf_range(70.0, 110.0) / (1.0 + heat()) if hot else -1.0
	go("strip")


static func _parts(c: Vehicle) -> Array:
	if c is Bike:
		return (c as Bike).strip_list()
	var out := []
	var d := c.d
	var hw: float = d.half_width
	for q: Dictionary in d.get("parts", []):
		var at := Vector3(q.pivot[0], 0, q.pivot[2])
		if q.kind == "door":
			at = Vector3((hw + 0.75) * (-1.0 if q.name == "door_l" else 1.0), 0, float(q.pivot[2]) + 0.45)
		else:
			at = Vector3(0.45 * signf(at.x) if absf(at.x) > 0.3 else 0.0, 0, float(d.length) * 0.5 + 0.7)
		out.append({"name": NAMES.get(q.name, "lid"), "part": q.name, "kind": "door" if q.kind == "door" else "lid", "at": at, "off": false})
	for i in 4:
		var w: Node3D = c.visual.wheels[i]
		out.append({"name": ["left front wheel", "right front wheel", "left rear wheel", "right rear wheel"][i], "wheel": i, "kind": "wheel", "at": Vector3(signf(w.position.x) * (hw + 0.7), 0, w.position.z), "off": false})
	out.append({"name": "seats", "kind": "seats", "at": Vector3(-hw - 0.7, 0, float(d.driver[2]) + 0.1), "off": false})
	out.append({"name": "engine", "kind": "engine", "at": Vector3(0, 0, -float(d.length) * 0.5 - 0.7), "off": false})
	return out


## Everything else that has a price. The hood has to go before what is under it, and the engine before the gearbox.
func _more() -> void:
	parts = everything(v)
	under = v.get_meta("under", {})


## The name a piece has in the save.
static func key(e: Dictionary) -> String:
	return str(e.get("part", e.get("bit", "wheel%d" % e.wheel if e.has("wheel") else e.kind)))


## A car that comes back out of the save with pieces missing.
static func bare(c: Vehicle, off: Array) -> void:
	var had: Array = c.get_meta("off", []) + c.get_meta("out", [])
	var all: Array = c.get_meta("off", []).duplicate()
	for k: String in off:
		if k not in all:
			all.append(k)
	c.set_meta("off", all)
	for e in everything(c):
		if key(e) in off and key(e) not in had:
			hide(c, e)


static func everything(v: Vehicle) -> Array:
	if v is Bike:
		return (v as Bike).strip_list()
	var parts: Array = _parts(v).filter(func(e: Dictionary) -> bool: return e.kind not in ["seats", "engine"])
	parts.append_array(CarStrip.list(v))
	var end: float = float(v.d.length) * 0.5 + 0.7
	var hw: float = float(v.d.half_width) + 0.7
	parts.append({"name": "steering wheel", "kind": "steering", "at": Vector3(-hw, 0, float(v.d.driver[2]) - 0.35), "off": false})
	var first := "hood" if parts.any(func(e: Dictionary) -> bool: return e.kind == "hood") else ""
	if first != "" and not v.has_meta("under"):
		var n := Node3D.new()
		v.visual.add_child(n)
		v.set_meta("under", CarStrip.bay(v, n))
	parts.append({"name": "battery", "kind": "battery", "after": first, "at": Vector3(0.35, 0, -end), "off": false})
	parts.append({"name": "radiator", "kind": "radiator", "after": first, "at": Vector3(0, 0, -end), "off": false})
	parts.append({"name": "engine", "kind": "engine", "after": first, "at": Vector3(0, 0, -end), "off": false})
	parts.append({"name": "gearbox", "kind": "gearbox", "after": "engine", "at": Vector3(-0.35, 0, -end), "off": false})
	parts.append({"name": "exhaust", "kind": "exhaust", "at": Vector3(0.35, 0, end), "off": false})
	return parts


## It isn't on the car any more.
static func hide(v: Vehicle, e: Dictionary) -> void:
	if e.has("part"):
		var c := v.visual.doors()
		if c.shell == null:
			c._take_apart()
		c.hinges[e.part].visible = false
	elif e.has("bit"):
		v.visual.doors().bits[e.bit].visible = false
	elif e.kind == "steering":
		v.visual.steering.visible = false
	elif e.has("wheel"):
		var w: Node3D = v.visual.wheels[e.wheel]
		w.visible = false
		v.set_meta("wheels_off", int(v.get_meta("wheels_off", 0)) + 1)
		_jack(v, w.position)
	else:
		var u: Dictionary = v.get_meta("under", {})
		if u.has(e.kind):
			u[e.kind].visible = false


func _ready_for(e: Dictionary) -> bool:
	return str(e.get("after", "")) == "" or parts.any(func(q: Dictionary) -> bool: return q.kind == e.after and q.off)


func worth(e: Dictionary) -> int:
	return price(v, parts, e, heat())


static func price(v: Vehicle, parts: Array, e: Dictionary, warm_ := Crimes.heat("chop")) -> int:
	var whole: float = v.spec.pay * clampf(v.hp / 100.0, 0.3, 1.0) * Crimes.ALLEY * 1.6 * (1.0 - warm_ * 0.45)
	return maxi(5, roundi(whole * float(SHARE[e.kind]) / _sum(parts) / 5.0) * 5)


## Doors, lids, wheels, seats and engine together are the price of the car. Everything else comes on top.
static func _sum(parts: Array) -> float:
	var s := 0.0
	for e: Dictionary in parts:
		if e.kind not in ["door", "lid", "wheel", "seats", "engine"]:
			continue
		s += SHARE[e.kind]
	return s


func work(dt: float) -> void:
	if stage == "fetch":
		_fetch()
		return
	if not is_instance_valid(v):
		fail("THE CAR IS GONE" if story else "The car is gone")
		return
	if not story:
		home = v.global_position
	v.hold()
	if not story:
		for e: Dictionary in parts: # Danny is at it too
			if not e.off and (key(e) in v.get_meta("off", []) or key(e) in v.get_meta("out", [])):
				e.off = true
				e.in = true
				before += 1
	if knock > 0.0 and (Garage.inside(v.global_position) or Garage.in_yard(v.global_position)):
		knock -= dt * (0.6 if Garage.level("tools") > 1 else 1.0)
		if knock <= 0.0:
			say("RADIO", "Got a call on that stolen car. Somebody's taking it apart on Mercer.")
			alert(1)
	var me := p()
	var piece := me.haul.thing
	var left := parts.filter(func(e: Dictionary) -> bool: return not e.off)
	var level := Haul.same_floor(me.global_position, v.global_position) # not from the rooms upstairs
	if rebuild:
		_putting_back(dt, left)
		return
	var loose := parts.filter(func(e: Dictionary) -> bool: return e.off and is_instance_valid(e.get("piece")) and not e.get("in", false))
	if piece and piece.has_meta("chop") and piece.get_meta("chop") == get_instance_id():
		goal("Bring it to the bench (%d of %d)" % [_benched(), parts.size()], Garage.BENCH)
		if level and flat(me.global_position, Garage.BENCH) < 3.0 and ask("Put the %s on the bench" % piece.tag):
			_shelve(piece)
		return
	if left.is_empty() and loose.is_empty():
		_finished()
		return
	var near := {}
	for e: Dictionary in left:
		if not _ready_for(e):
			continue
		var at := v.to_global(e.at)
		if near.is_empty() or flat(at, me.global_position) < flat(v.to_global(near.at), me.global_position):
			near = e
	var to: Vector3 = v.to_global(near.at) if not near.is_empty() else loose[0].piece.global_position
	goal("%s (%d of %d on the bench)" % [o.get("text", "Strip the %s" % v.spec.name), _benched(), parts.size()], to)
	if not level:
		return
	if near.is_empty() or me.car or me.haul.thing or me.haul.who or flat(me.global_position, to) > 1.05:
		if not story and Bench.others(v).is_empty() and me.car == null and not me.haul.thing and stocked + before > 0 and flat(me.global_position, Garage.BENCH) < 2.6 and ask("Send the rest of the car away"):
			_finished()
		return
	if keep_at("Hold to take the %s %s" % [near.name, "out" if near.kind in ["seats", "engine", "battery", "radiator", "gearbox", "radio", "dash"] else "off"], float(TIME[near.kind]) * [1.0, 0.8, 0.6, 0.45][Garage.level("bench")], dt):
		_off(near)


func _off(e: Dictionary) -> void:
	e.off = true
	var at := v.to_global(e.at) + Vector3.UP * 0.7
	var made := piece(v, e)
	hide(v, e)
	if not story:
		v.set_meta("out", v.get_meta("out", []) + [key(e)])
		Bench.off(v, key(e), "out")
	var j := Junk.pack(made[0], made[1], e.name, at, v.global_rotation.y)
	j.set_meta("chop", get_instance_id())
	if Net.me:
		j.set_meta("made", ["chop", Net.me.share.ref_of(v), key(e), e.name, made[1]])
	j.goods = "crime"
	j.hot = true
	j.worth = worth(e)
	e.piece = j
	bits.append(j)
	Sfx.at("clank", at, -2.0 if e.kind not in SMALL else -9.0, 0.8 if e.kind not in SMALL else 1.5)
	if Garage.level("tools") == 0 and randf() < 0.25 + heat() * 0.4:
		Game.world.crowd.startle(v.global_position, 12.0)
	if e.kind in SMALL and not story:
		_shelve(j)
		return
	p().haul.take(j)


## A copy of it to carry: [the thing, how big it is]. Made while it is still on the car.
static func piece(v: Vehicle, e: Dictionary) -> Array:
	var n := Node3D.new()
	var size_ := Vector3(0.6, 0.6, 0.3)
	if e.has("part"):
		var c := v.visual.doors()
		if c.shell == null:
			c._take_apart()
		var h: Node3D = c.hinges[e.part]
		var box := AABB()
		var first := true
		for mi in h.get_children():
			if mi is MeshInstance3D and mi.mesh and mi.mesh.get_surface_count() > 0:
				var k := (mi as MeshInstance3D).duplicate() as MeshInstance3D
				for i in mi.get_surface_override_material_count():
					k.set_surface_override_material(i, mi.get_surface_override_material(i))
				for q: String in CarParts.LOOKS:
					var x: Variant = mi.get_instance_shader_parameter(q)
					if x != null:
						k.set_instance_shader_parameter(q, x)
				n.add_child(k)
				var b: AABB = mi.transform * mi.mesh.get_aabb()
				box = b if first else box.merge(b)
				first = false
		for k in n.get_children():
			k.position -= box.get_center()
		size_ = box.size.max(Vector3.ONE * 0.08)
	elif e.has("bit"):
		var h: Node3D = v.visual.doors().bits[e.bit]
		var box := AABB()
		for mi: MeshInstance3D in h.get_children():
			var k := mi.duplicate() as MeshInstance3D
			for i in mi.get_surface_override_material_count():
				k.set_surface_override_material(i, mi.get_surface_override_material(i))
			for q: String in CarParts.LOOKS:
				var x: Variant = mi.get_instance_shader_parameter(q)
				if x != null:
					k.set_instance_shader_parameter(q, x)
			n.add_child(k)
			box = mi.mesh.get_aabb()
			k.position = -box.get_center()
		size_ = box.size.max(Vector3.ONE * 0.06)
	elif e.kind == "steering":
		for mi in v.visual.steering.find_children("*", "MeshInstance3D", true, false):
			var k := (mi as MeshInstance3D).duplicate() as MeshInstance3D
			n.add_child(k)
		size_ = Vector3(0.38, 0.38, 0.12)
	elif e.has("wheel"):
		var w: Node3D = v.visual.wheels[e.wheel]
		for mi in w.find_children("*", "MeshInstance3D", true, false):
			var k := (mi as MeshInstance3D).duplicate() as MeshInstance3D
			n.add_child(k)
			k.transform = Transform3D.IDENTITY
		var r: float = float(v.d.wheel_radius) * 2.0
		size_ = Vector3(0.24, r, r)
	else:
		var k := Kit.new()
		if e.kind == "seats":
			var cloth := Mat.surf("leather", 1.0, Color(0.10, 0.08, 0.07), {"grime": 0.3})
			k.rbox(cloth, Vector3(-0.27, -0.36, -0.28), Vector3(0.54, 0.18, 0.56), 0.05)
			k.rbox(cloth, Vector3(-0.27, -0.22, 0.16), Vector3(0.54, 0.62, 0.15), 0.05)
			size_ = Vector3(0.54, 0.76, 0.6)
			k.commit(n, "piece", true, 60.0)
		else:
			size_ = CarStrip.thing(e.kind, n)
	return [n, size_]


## The corner stands on a block once its wheel is gone.
static func _jack(v: Vehicle, at: Vector3) -> void:
	var stands: Node3D = v.get_node_or_null("stands")
	if stands == null:
		stands = Node3D.new()
		stands.name = "stands"
		v.add_child(stands)
	var k := Kit.new()
	var h: float = v.d.get("rock", 0.25)
	k.rbox(Mat.surf("concrete", 1.0, Color(0.5, 0.48, 0.45)), Vector3(at.x * 0.72 - 0.11, 0.0, at.z - 0.16), Vector3(0.22, maxf(0.14, h), 0.32), 0.012)
	k.commit(stands, "block", false, 60.0)


## How much of this car is on the bench. The story takes several apart.
func _benched() -> int:
	return parts.filter(func(e: Dictionary) -> bool: return e.get("in", false)).size()


static func _gone_from(v: Vehicle, k: String) -> void:
	var out: Array = v.get_meta("out", [])
	out.erase(k)
	v.set_meta("out", out)
	v.set_meta("off", v.get_meta("off", []) + [k])
	Bench.off(v, k, "off")


func _shelve(j: Junk) -> void:
	for e: Dictionary in parts:
		if e.get("piece") == j:
			e.in = true
			if not story:
				_gone_from(v, key(e))
			stocked += 1
			stock += j.worth
	if p().haul.thing == j:
		p().haul.thing = null
		p().haul.near = {}
	if story and o.get("back", "") == _name():
		j.hold(Game.world)
		j.global_position = Garage.BENCH + Vector3(randf_range(-0.9, 0.9), 0.95, 0.0)
	else:
		if not story:
			Save.parts.append({"name": "%s, %s" % [v.spec.name, j.tag], "worth": j.worth})
			Garage.note(v)
			Save.keep()
		bits.erase(j)
		j.queue_free()
	Sfx.at("block_2", Garage.BENCH + Vector3.UP, -5.0, 0.8)
	if not story:
		Game.notice.emit("$%d on the bench" % stock)


func _name() -> String:
	return o.cars[o.cars.size() - queue.size() - 1] if story else ""


func _finished() -> void:
	if story:
		if o.get("back", "") == _name():
			if o.has("back_say"):
				m._say(o.back_say)
			rebuild = true
			go("strip")
			return
		if o.has("each"):
			m._say([o.each[o.cars.size() - queue.size() - 1]])
		_haul_off()
		if queue.is_empty():
			win(0, "")
		else:
			go("fetch")
		return
	if Bench.leave(v, true): # the others still have pieces in their hands
		cars.erase(v)
	else:
		_haul_off()
	win(0, "%d parts on the bench, worth $%d." % [stocked, stock])


## What is left of it goes to the crusher.
func _haul_off() -> void:
	cars.erase(v)
	send(v)


## Somebody else had this piece a moment earlier.
func lose(k: String) -> void:
	for e: Dictionary in parts:
		if key(e) == k and is_instance_valid(e.get("piece")) and not e.get("in", false):
			var j: Junk = e.piece
			if p().haul.thing == j:
				p().haul.thing = null
				p().haul.near = {}
			bits.erase(j)
			j.queue_free()
			e.in = true
			e.erase("piece")
			before += 1


static func send(v: Vehicle) -> void:
	if Bench.send(v):
		return
	Work.clear_up(v)
	v.keep = false
	Garage.gone(v)
	v.set_meta("paid", true) # while it still stands there, neither the garage nor the yard takes it in again
	v.set_meta("asked", true)
	Game.world.police.board.erase(v.get_instance_id())
	Game.world.mission._fade_out(v)


## Every piece back where it came from.
func _putting_back(dt: float, _left: Array) -> void:
	var me := p()
	var off := parts.filter(func(e: Dictionary) -> bool: return e.off)
	if off.is_empty():
		if o.has("whole_say"):
			m._say(o.whole_say)
		v.remove_meta("stripped")
		win(0, "")
		return
	var piece := me.haul.thing
	var mine := {}
	for e: Dictionary in off:
		if piece and e.get("piece") == piece:
			mine = e
	if mine.is_empty():
		goal("%s (%d pieces left)" % [o.get("back_text", "Put it back together"), off.size()], Garage.BENCH)
		if me.car == null and piece == null and Haul.same_floor(me.global_position, v.global_position) and flat(me.global_position, Garage.BENCH) < 3.0 and ask("Pick up the %s" % off[0].name):
			(off[0].piece as Junk).lies_in = null
			me.haul.take(off[0].piece)
		return
	var at := v.to_global(mine.at)
	goal("Fit the %s" % mine.name, at)
	if Haul.same_floor(me.global_position, at) and flat(me.global_position, at) < 1.2 and keep_at("Hold to fit the %s" % mine.name, float(TIME[mine.kind]) * 0.55, dt):
		mine.off = false
		me.haul.thing = null
		me.haul.near = {}
		bits.erase(piece)
		piece.queue_free()
		if mine.has("part"):
			if v.visual.doors().hinges.has(mine.part):
				v.visual.doors().hinges[mine.part].visible = true
		elif mine.has("wheel"):
			v.visual.wheels[mine.wheel].visible = true
			v.set_meta("wheels_off", int(v.get_meta("wheels_off", 1)) - 1)
			if v.has_node("stands") and parts.all(func(e: Dictionary) -> bool: return not (e.has("wheel") and e.off)):
				var stands := v.get_node("stands")
				v.remove_child(stands)
				stands.queue_free()
		Sfx.at("clank", at, -4.0, 1.2)


## The story's cars wait in the garage one after another.
func _fetch() -> void:
	var c: Vehicle = m._car(queue[0], true)
	if c == null:
		return
	goal(o.get("text", "Strip the cars in the garage"), c.global_position)
	if flat(p().where(), c.global_position) < 9.0 and p().car == null:
		queue.pop_front()
		if o.has("arrive") and o.arrive.size() > o.cars.size() - queue.size() - 1:
			m._say([o.arrive[o.cars.size() - queue.size() - 1]])
		_begin(c)


func quit() -> void:
	if not over and not story and is_instance_valid(v):
		for e in parts: # a piece that never reached the bench goes there now, unless it was taken away
			if e.off and not e.get("in", false):
				if is_instance_valid(e.get("piece")) and (Garage.holds(e.piece.global_position) or Garage.in_yard(e.piece.global_position)):
					_shelve(e.piece)
				else:
					_gone_from(v, key(e))
		v.locked = not (v.get_meta("off", []) as Array).is_empty() # nobody drives a car like that
		Bench.leave(v)
		v.remove_meta("stripped") # the rest can come off later
		Garage.note(v)
	super()
