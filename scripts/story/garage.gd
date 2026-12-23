class_name Garage extends Node
## Kessler's garage in the tow yard: stolen cars worth keeping stand here, and cash turns into a better tow truck. All of it is saved.
const DOOR := Vector3(21.0, 0.0, -4.1)
const HALL := Rect2(8.2, -3.7, 27.6, 17.3)      # x and z of the hall behind the door
const BAY := Vector2(3.32, 7.0)                 # width and depth of a marked space
const BENCH := Vector3(12.6, 0.0, -2.2)
const YARD := [Rect2(4.4, -29.6, 25.2, 25.2), Rect2(29.0, -13.8, 10.6, 9.4)]
const YARD_ROOM := 14
const SPACES := 8
const UPGRADES := {
	"engine": {"name": "Engine", "what": "more pull and a higher top speed", "cost": [900, 2000, 4000]},
	"winch": {"name": "Winch", "what": "hooks up faster and takes heavier cars", "cost": [600, 1400, 2800]},
	"armor": {"name": "Armor", "what": "takes less damage", "cost": [800, 1800, 3600]},
	"ram": {"name": "Ram bar", "what": "throws other cars aside", "cost": [700, 1600, 3200]},
	"snatch": {"name": "Snatch hook", "what": "grabs a moving car while you keep pace with it", "cost": [3500]},
}


func _ready() -> void:
	var used := []
	for e: Dictionary in Save.garage: # everything kept here stands in its space, whatever was out last time included
		e.out = false
		if not e.has("at") or e.at in used:
			for i in SPACES:
				if not Save.garage.any(func(o: Dictionary) -> bool: return o != e and o.has("at") and bay_of(o.at) == i):
					e.at = bay(i)
					e.yaw = 0.0
					break
		used.append(e.at)
		var v := _stand(e)
		v.set_meta("slot", e)
	for e: Dictionary in Save.yard:
		e.at = _room_for(e.at)
		var v := _stand(e)
		v.set_meta("yard", e)
		if e.get("paid", false):
			v.set_meta("paid", true)


static func bay(i: int) -> Vector3:
	return Vector3(HALL.position.x + 0.5 + (i + 0.5) * BAY.x, 0.0, HALL.end.y - BAY.y * 0.5)


## Which space a place lies in, or -1.
static func bay_of(at: Vector3) -> int:
	if at.z < HALL.end.y - BAY.y - 0.4 or not inside(at):
		return -1
	var i := floori((at.x - HALL.position.x - 0.5) / BAY.x)
	return i if i >= 0 and i < SPACES else -1


static func in_yard(at: Vector3, slack := 0.0) -> bool:
	return YARD.any(func(r: Rect2) -> bool: return r.grow(slack).has_point(Vector2(at.x, at.z)))


static func inside(at: Vector3) -> bool:
	return HALL.has_point(Vector2(at.x, at.z)) and at.y < 3.5


func _stand(e: Dictionary) -> Vehicle:
	var v := Game.world.traffic.spawn(e.kind, Transform3D(Basis(Vector3.UP, e.get("yaw", 0.0)), (e.at as Vector3) + Vector3.UP * 0.07), e.color, e.opts)
	v.hp = e.hp
	v.locked = false
	v.has_alarm = false
	v.stolen = true
	v.keep = true
	for i in clampi(int((95.0 - v.hp) / 18.0), 0, 4): # what it had been through still shows
		v.visual.dent(Vector3(v.d.half_width * (1.0 if i % 2 else -1.0), 0.6, (0.42 if i < 2 else -0.44) * v.d.length), 0.10)
	return v


## A free place near this one: the truck may have been moved onto it since.
func _room_for(at: Vector3) -> Vector3:
	var tr := Game.world.traffic
	for r: float in [0.0, 3.2, 6.4, 9.6]:
		for i in (1 if r == 0.0 else 8):
			var q := at + Vector3(r, 0, 0).rotated(Vector3.UP, i * PI / 4.0)
			if in_yard(q, -1.4) and not tr.cars.any(func(o: Variant) -> bool: return is_instance_valid(o) and o.global_position.distance_to(q) < (2.6 if r == 0.0 and o != tr.tow else 4.6)):
				return q
	return at


static func level(what: String) -> int:
	return clampi(int(Save.truck.get(what, 0)), 0, most(what))


static func most(what: String) -> int:
	return UPGRADES[what].cost.size()


## What the next step costs, or 0 when there is none.
static func cost(what: String) -> int:
	return UPGRADES[what].cost[level(what)] if level(what) < most(what) else 0


## Gives the tow truck what has been paid for.
static func fit(v: Vehicle) -> void:
	var s := CarSpecs.of(v.kind).duplicate()
	var e := level("engine")
	s.push *= 1.0 + 0.17 * e
	s.top += 4.0 * e
	s.grip += 0.04 * e
	s.hurt *= [1.0, 0.70, 0.48, 0.30][level("armor")]
	s.ram += [0.0, 0.5, 1.0, 1.7][level("ram")]
	v.spec = s
	var old := v.get_node_or_null("fitted")
	if old:
		old.free()
	var n := Node3D.new()
	n.name = "fitted"
	v.add_child(n)
	var k := Kit.new()
	_armor(k, v.d, level("armor"))
	_ram_bar(k, v.d, level("ram"))
	if level("armor") + level("ram") > 0:
		k.commit(n, "plates")


static func _armor(k: Kit, d: Dictionary, n: int) -> void:
	if n == 0:
		return
	var st := Mat.surf("paintedMetal", 1.1, Color(0.24, 0.25, 0.26), {"desat": 0.9, "grime": 0.8, "metal": 0.5})
	var hw: float = d.half_width
	for s: float in [-1.0, 1.0]: # skirts between the wheels, then plates on the doors, then bars across the side windows
		k.rbox(st, Vector3(s * (hw + 0.03) - 0.02, d.rock - 0.20, -1.62), Vector3(0.04, 0.30, 1.9), 0.012)
		if n > 1:
			k.rbox(st, Vector3(s * (hw + 0.025) - 0.018, d.rock + 0.12, -1.50), Vector3(0.036, 0.30, 1.05), 0.012)
			for z: float in [-1.44, -1.0, -0.56]:
				for y: float in [d.rock + 0.17, d.rock + 0.37]:
					k.rbox(st, Vector3(s * (hw + 0.05) - 0.012, y, z), Vector3(0.024, 0.026, 0.026), 0.006)
		if n > 2:
			for i in 3:
				k.tube(st, PackedVector3Array([Vector3(s * (hw + 0.02), 1.56 + i * 0.16, -1.42 + i * 0.09), Vector3(s * (hw + 0.02), 1.56 + i * 0.16, -0.46)]), 0.013, 6)
			k.tube(st, PackedVector3Array([Vector3(s * (hw + 0.02), 1.50, -0.46), Vector3(s * (hw + 0.02), 1.94, -0.46)]), 0.015, 6)


static func _ram_bar(k: Kit, d: Dictionary, n: int) -> void:
	if n == 0:
		return
	var st := Mat.surf("rust", 1.3, Color(0.30, 0.27, 0.25), {"metal": 0.5})
	var yl := Mat.surf("paintedMetal", 1.1, Color(0.62, 0.42, 0.05), {"desat": 0.9, "grime": 0.9})
	var hw: float = d.half_width
	var z: float = -d.length * 0.5 - 0.20
	k.rbox(st, Vector3(-hw - 0.04, 0.50, z - 0.10), Vector3(hw * 2.0 + 0.08, 0.26, 0.14), 0.02) # a length of steel channel on two arms
	for s: float in [-0.55, 0.55]:
		k.rbox(st, Vector3(s - 0.07, 0.52, z), Vector3(0.14, 0.20, 0.42), 0.015)
	if n > 1:
		k.rbox(st, Vector3(-hw + 0.05, 0.80, z - 0.07), Vector3(hw * 2.0 - 0.10, 0.12, 0.10), 0.02)
		for s: float in [-0.80, -0.27, 0.27, 0.80]:
			k.rbox(st, Vector3(s - 0.05, 0.36, z - 0.16), Vector3(0.10, 0.62, 0.07), 0.015)
	if n > 2: # a wedge out of plate, striped at the edge
		for s: float in [-1.0, 1.0]:
			var a := Vector3(0, 0.26, z - 0.62)
			var b := Vector3(s * (hw + 0.10), 0.26, z - 0.12)
			var up := Vector3(0, 0.44, 0.10)
			for face: float in [0.0, 0.03]:
				var o := Vector3(0, 0, face)
				if (s > 0.0) == (face == 0.0):
					k.quad(st, b + o, a + o, a + up + o, b + up + o)
				else:
					k.quad(st, a + o, b + o, b + up + o, a + up + o)
			k.tube(yl, PackedVector3Array([a + up, b + up]), 0.022, 6)
			k.tube(st, PackedVector3Array([b + up * 0.6, Vector3(s * 0.55, 0.6, z + 0.1)]), 0.03, 6)


## True when it has set the prompt.
func run() -> bool:
	var p := Game.world.player
	var at := p.where()
	if p.haul.who or (p.prompt != "" and p.prompt_action == "shove"):
		return false
	if Game.wanted > 0 and not inside(at) and Vector2(at.x - DOOR.x, at.z - DOOR.z).length() < (9.0 if p.car else 3.5):
		p.prompt = "The door stays shut with the police behind you"
		p.prompt_action = ""
		return true
	if not inside(at) or (p.car == null and at.distance_to(BENCH) > 3.6) or (p.car and absf(p.car.speed) > 0.6):
		return false
	p.prompt = "Upgrades and your cars"
	p.prompt_action = "shove"
	if Input.is_action_just_pressed("shove"):
		Game.garage_opened.emit()
	return true


var look := 0.0
func _physics_process(dt: float) -> void:
	look -= dt
	if look > 0.0 or Game.world == null:
		return
	look = 0.2
	_mind_door()
	var changed := false
	for v: Variant in Game.world.traffic.cars.duplicate():
		if not is_instance_valid(v) or v == Game.world.traffic.tow or v.has_meta("mine"):
			continue
		if v.hp <= 0.0 and (v.has_meta("slot") or v.has_meta("yard")):
			if v.has_meta("slot"):
				Game.notice.emit("The %s is wrecked. That space in the garage is free" % v.spec.name)
			gone(v)
			v.keep = false
			continue
		var at: Vector3 = v.global_position
		var still: bool = v.driver == null and v.ai == null and not v.hitched and v.linear_velocity.length() < 0.15
		if inside(at):
			changed = _in_hall(v, still) or changed
		else:
			if v.has_meta("slot") and not v.get_meta("slot").out:
				v.get_meta("slot").out = true
			if v.has_meta("asked"):
				v.remove_meta("asked")
			changed = _in_yard(v, still) or changed
	if changed:
		Save.keep()


## Up when the player comes to it, down again behind them, never on anything.
func _mind_door() -> void:
	var d := Game.world.city.garage_door
	var p := Game.world.player
	var at := p.where()
	var off := Vector2(at.x - DOOR.x, at.z - DOOR.z)
	var within := inside(at)
	var want := off.length() < (7.5 if within else (13.0 if p.car else 6.5)) and absf(off.x) < (9.0 if within else 8.0) and (within or Game.wanted == 0)
	if d.open and not want:
		for v: Variant in Game.world.traffic.cars:
			if is_instance_valid(v) and absf(v.global_position.x - DOOR.x) < 4.0 and absf(v.global_position.z - DOOR.z) < v.d.length * 0.5 + 1.0:
				return
		if absf(off.x) < 3.0 and absf(off.y) < 1.4:
			return
	d.swing(want)


func _in_hall(v: Vehicle, still: bool) -> bool:
	if not still:
		return false
	if v.has_meta("yard"):
		Save.yard.erase(v.get_meta("yard"))
		v.remove_meta("yard")
	if v.has_meta("slot"):
		var e: Dictionary = v.get_meta("slot")
		if not e.out and (e.at as Vector3).distance_to(v.global_position) < 0.1 and absf(e.hp - v.hp) < 0.5:
			return false
		_write(e, v)
		e.out = false
		return true
	if v.has_meta("asked"):
		return false
	v.set_meta("asked", true)
	var no := refuses(v)
	if no != "":
		Game.notice.emit(no)
		return false
	var i := bay_of(v.global_position)
	if i < 0:
		Game.notice.emit("Park it in a numbered space and it stays here")
		return false
	var e := {"out": false}
	_write(e, v)
	Save.garage.append(e)
	v.set_meta("slot", e)
	v.keep = true
	v.locked = false
	Game.notice.emit("Space %d. The %s is yours, and it will be here next time" % [i + 1, v.spec.name])
	Sfx.ui("ui", -8.0, 1.3)
	return true


## Whatever is let down or parked in the yard stays there, also next time.
func _in_yard(v: Vehicle, still: bool) -> bool:
	var here := in_yard(v.global_position)
	if v.has_meta("yard"):
		if not here:
			Save.yard.erase(v.get_meta("yard"))
			v.remove_meta("yard")
			return true
		var e: Dictionary = v.get_meta("yard")
		if not still or ((e.at as Vector3).distance_to(v.global_position) < 0.1 and absf(e.hp - v.hp) < 0.5 and e.paid == v.has_meta("paid")):
			return false
		_write(e, v)
		e.paid = v.has_meta("paid")
		return true
	if not here or not still or v.has_meta("slot") or not (v.stolen or v.has_meta("paid")) or v.is_police or v.target_car:
		return false
	var e := {"paid": v.has_meta("paid")}
	_write(e, v)
	Save.yard.append(e)
	v.set_meta("yard", e)
	v.keep = true
	if Save.yard.size() > YARD_ROOM: # full: the one that has stood there longest goes to the crusher
		var old: Dictionary = Save.yard.pop_front()
		for o: Variant in Game.world.traffic.cars.duplicate():
			if is_instance_valid(o) and o.has_meta("yard") and o.get_meta("yard") == old:
				o.remove_meta("yard")
				o.keep = false
				Game.world.mission._fade_out(o)
				Game.notice.emit("The yard is full. Kessler sends the %s to the crusher" % o.spec.name)
	return true


static func _write(e: Dictionary, v: Vehicle) -> void:
	e.kind = v.kind
	e.color = v.color
	e.opts = v.opts.duplicate()
	e.opts.age = v.visual.body.get_instance_shader_parameter("age")
	e.hp = v.hp
	e.at = Vector3(v.global_position.x, 0.0, v.global_position.z)
	e.yaw = v.global_rotation.y


func out_now() -> Array:
	return Game.world.traffic.cars.filter(func(v: Variant) -> bool: return is_instance_valid(v) and v.has_meta("slot"))


## Why this car can't be kept here, or "" when it can.
func refuses(v: Vehicle) -> String:
	if v.d.length > 7.0 or (v.d.has("cargo") and v.d.cargo[4] > 2.95):
		return "That's too long to keep in here"
	if v.hp <= 0.0:
		return "Nobody can save that one"
	if Save.garage.size() >= SPACES:
		return "All %d spaces belong to a car already" % SPACES
	return ""


static func fix_cost(v: Vehicle) -> int:
	return ceili((100.0 - v.hp) * 0.5) * 10


func fix(v: Vehicle) -> void:
	var c := fix_cost(v)
	if c <= 0 or Save.cash < c:
		return
	Save.earn(-c)
	v.repair(v.color)
	Sfx.at("winch", v.global_position, -6.0, 1.5)


## Gives a space up. The car stays where it stands, but nobody looks after it any more.
func let_go(v: Vehicle) -> void:
	gone(v)
	v.keep = false
	v.set_meta("asked", true)


## Sold or handed over: it isn't yours any more.
static func gone(v: Vehicle) -> void:
	for m: String in ["slot", "yard"]:
		if v.has_meta(m):
			(Save.garage if m == "slot" else Save.yard).erase(v.get_meta(m))
			v.remove_meta(m)
			Save.keep()


func upgrade(what: String) -> bool:
	var c := cost(what)
	if c == 0 or Save.cash < c:
		return false
	Save.truck[what] = level(what) + 1
	Save.earn(-c)
	fit(Game.world.traffic.tow)
	Sfx.at("winch", DOOR, -4.0, 1.4)
	return true
