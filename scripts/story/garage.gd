class_name Garage extends Node
## Kessler's garage in the tow yard: stolen cars worth keeping stand here, and cash turns into a better tow truck. All of it is saved.
const DOOR := Vector3(21.0, 0.0, -4.1)
const SIDE := 24.7                         # x of the walk-in door beside it
const HALL := Rect2(4.4, -3.7, 35.2, 27.7)      # x and z of the hall behind the door
const BAY := Vector2(3.32, 7.0)                 # width and depth of a marked space
const BENCH := Vector3(12.6, 0.0, -2.2)
const YARD := [Rect2(4.4, -29.6, 25.2, 25.2), Rect2(29.0, -13.8, 10.6, 9.4)]
const TALL := 3.70                         # the big door lets everything on wheels in
const YARD_ROOM := 14
const SPACES := 16
const LEVER := Vector3(23.6, 0.0, -3.0)     # where one stands to lock the big door
const PASS := Rect2(39.5, -3.47, 0.62, 4.24)      # the way through to the part that can be bought
const ROOM := SPACES + Warehouse.BAYS     # the ones in that part included
const BACK := 10                          # spaces along the back wall; three more stand against each side wall
const SIDE_Z := 1.0                       # where the side rows begin
const UPGRADES := {
	"engine": {"name": "Engine", "what": "more pull and a higher top speed", "cost": [900, 2000, 4000]},
	"winch": {"name": "Winch", "what": "hooks up faster, heavy trucks and buses most of all", "cost": [600, 1400, 2800]},
	"armor": {"name": "Armor", "what": "takes less damage", "cost": [800, 1800, 3600]},
	"ram": {"name": "Ram bar", "what": "throws other cars aside", "cost": [700, 1600, 3200]},
	"bench": {"name": "Workbench", "what": "takes cars apart faster", "cost": [900, 2200, 4800]},
	"tools": {"name": "Quiet tools", "what": "less noise, and quicker through steel doors", "cost": [1100, 2600]},
	"scanner": {"name": "Police scanner", "what": "shows patrols and checkpoints on the map", "cost": [2400]},
	"second": {"name": "Second tow truck", "what": "a spare in the yard, for when the first one is wrecked or known", "cost": [6500]},
	"snatch": {"name": "Snatch hook", "what": "grabs any car close by, parked or moving", "cost": [3500]},
}


func _ready() -> void:
	var used := []
	var over: Array = []
	for e: Dictionary in Save.garage: # everything kept here stands in its space, whatever was out last time included
		e.out = false
		if e.has("at") and not e.has("hall") and e.at.z > 5.0: # kept before the back wall was moved
			e.at.z += 10.4
		if e.has("at") and int(e.get("hall", 0)) < 3 and Rect2(0.6, -76.0, 28.0, 26.0).has_point(Vector2(e.at.x, e.at.z)): # kept across the street, before that became part of the garage
			var k := SPACES + clampi(int((e.at.x - 4.15) / 3.5), 0, Warehouse.BAYS - 1)
			e.at = bay(k)
			e.yaw = bay_yaw(k)
		if e.has("at") and int(e.get("hall", 0)) < 4 and (e.at as Vector3).x > Warehouse.WING.position.x and (e.at as Vector3).z > bay(ROOM - 1).z + 1.7: # kept in 21 or 22, where the elevator is now
			e.erase("at")
		e.hall = 4
		if not e.has("at") or e.at in used:
			for i in spaces():
				if not Save.garage.any(func(o: Dictionary) -> bool: return o != e and o.has("at") and bay_of(o.at, half_of(o.kind).y * 2.0) == i):
					e.at = bay(i) + Vector3(0, 0, -maxf(0.0, half_of(e.kind).y - BAY.y * 0.5)).rotated(Vector3.UP, bay_yaw(i))
					e.yaw = bay_yaw(i)
					break
		if not e.has("at"): # no space left for it in here
			over.append(e)
			continue
		used.append(e.at)
		var v := _stand(e)
		v.set_meta("slot", e)
	for e: Dictionary in over:
		Save.garage.erase(e)
		e.at = Vector3(17.0, 0.0, -17.0)
		e.yaw = 0.0
		Save.yard.append(e)
	_settle_yard()
	for e: Dictionary in Save.yard:
		var v := _stand(e)
		if e.has("row"):
			v.set_meta("paid", true)
			v.locked = true
		v.set_meta("yard", e)


static func bay(i: int) -> Vector3:
	if i >= SPACES:
		return Warehouse.bay(i - SPACES)
	if i < BACK:
		return Vector3(HALL.get_center().x + (i + 0.5 - BACK * 0.5) * BAY.x, 0.0, HALL.end.y - BAY.y * 0.5)
	var z := SIDE_Z + ((i - BACK) % 3 + 0.5) * BAY.x
	return Vector3(HALL.position.x + BAY.y * 0.5 if i < BACK + 3 else HALL.end.x - BAY.y * 0.5, 0.0, z)


## The way a car faces to drive straight out of a space.
static func bay_yaw(i: int) -> float:
	return 0.0 if i < BACK else (-PI * 0.5 if i < BACK + 3 else PI * 0.5)


## Which space a place lies in, or -1. What is longer than a space may stick out of its mouth, so its middle is further out.
static func bay_of(at: Vector3, long := 0.0) -> int:
	if not inside(at) and not over_there(at):
		return -1
	for out: float in [0.0, maxf(0.0, long - BAY.y) * 0.5]:
		for i in ROOM:
			var off := (at - bay(i)).rotated(Vector3.UP, -bay_yaw(i))
			if absf(off.x) <= BAY.x * 0.5 and off.z <= BAY.y * 0.5 + 0.4 and off.z >= -BAY.y * 0.5 - 0.4 - out:
				return i
	return -1


static func in_yard(at: Vector3, slack := 0.0) -> bool:
	return YARD.any(func(r: Rect2) -> bool: return r.grow(slack).has_point(Vector2(at.x, at.z)))


static func inside(at: Vector3) -> bool:
	return HALL.has_point(Vector2(at.x, at.z)) and at.y < 3.5


## On the floor of the new part, once that is the player's.
static func over_there(at: Vector3) -> bool:
	return Hideout.owned() and Warehouse.inside(at) and not Warehouse.upstairs(at)


## The spaces there are to park in now.
static func spaces() -> int:
	return ROOM if Hideout.data().own else SPACES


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


## Whether two cars standing at these places would touch: their outlines on the ground, turned as they stand.
static func touch(at: Vector3, yaw: float, half: Vector2, at2: Vector3, yaw2: float, half2: Vector2) -> bool:
	var gap := Vector2(at2.x - at.x, at2.z - at.z)
	var ax := [Vector2(cos(yaw), -sin(yaw)), Vector2(sin(yaw), cos(yaw)), Vector2(cos(yaw2), -sin(yaw2)), Vector2(sin(yaw2), cos(yaw2))]
	for n: Vector2 in ax:
		var r := absf(n.dot(ax[0])) * half.x + absf(n.dot(ax[1])) * half.y + absf(n.dot(ax[2])) * half2.x + absf(n.dot(ax[3])) * half2.y
		if absf(n.dot(gap)) >= r:
			return false
	return true


static func half_of(kind: String) -> Vector2:
	Mat.car("paint", kind) # reads the measurements the first time
	var d: Dictionary = Mat.car_data[kind]
	return Vector2(d.half_width, float(d.length) * 0.5)


## Every car parked in the yard stands where it was left. The tow truck makes room when it starts out on top of one, and only a car
## that was saved inside another one is moved, to the nearest place that is free of all of them.
func _settle_yard() -> void:
	var done: Array = []
	var clear := func(at: Vector3, yaw: float, half: Vector2, list: Array) -> bool:
		return not list.any(func(o: Dictionary) -> bool: return touch(at, yaw, half, o.at, o.get("yaw", 0.0), half_of(o.kind)))
	var order := Save.yard.filter(func(e: Dictionary) -> bool: return not e.has("row")) + Save.yard.filter(func(e: Dictionary) -> bool: return e.has("row"))
	for e: Dictionary in order:
		var half := half_of(e.kind)
		var yaw: float = e.get("yaw", 0.0)
		if not clear.call(e.at, yaw, half - Vector2(0.06, 0.06), done): # the paint may touch, not more
			var rest := order.filter(func(o: Dictionary) -> bool: return o != e)
			var spot := _near(e.at, func(q: Vector3) -> bool: return clear.call(q, yaw, half + Vector2(0.15, 0.15), rest))
			if spot != Vector3.INF:
				e.at = spot
		done.append(e)
	var truck := Game.world.traffic.tow
	var big := Vector2(float(truck.d.half_width) + 0.25, float(truck.d.length) * 0.5 + 0.25)
	var turn := truck.global_rotation.y
	if not clear.call(truck.global_position, turn, big, done):
		var spot := _near(truck.global_position, func(q: Vector3) -> bool: return clear.call(q, turn, big, done))
		if spot != Vector3.INF:
			Game.world.mission._move_car(truck, Transform3D(truck.global_basis, Vector3(spot.x, truck.global_position.y, spot.z)))
	_second.call_deferred()


## The spare truck, in green, where there is room for it in the yard.
func _second() -> void:
	var tr := Game.world.traffic
	if level("second") == 0 or is_instance_valid(tr.spare):
		return
	var v := tr.spawn("tow", Transform3D(Basis.IDENTITY, Vector3(12.5, 0.1, -17)), Color(0.03, 0.085, 0.05), {"age": 0.9, "color2": Color(0.36, 0.33, 0.27)})
	v.locked = false
	v.keep = true
	v.set_meta("mine", true)
	tr.tow.set_meta("mine", true)
	fit(v)
	tr.spare = v
	_park_spare()


func _park_spare() -> void:
	var tr := Game.world.traffic
	var v := tr.spare
	var half := Vector2(float(v.d.half_width) + 0.3, float(v.d.length) * 0.5 + 0.3)
	var others := tr.cars.filter(func(o: Variant) -> bool: return is_instance_valid(o) and o != v and in_yard(o.global_position, 4.0))
	var free := func(q: Vector3) -> bool:
		return not others.any(func(o: Vehicle) -> bool: return touch(q, 0.0, half, o.global_position, o.global_rotation.y, half_of(o.kind)))
	var spot := Vector3(12.5, 0, -17)
	if not free.call(spot):
		var other := _near(spot, free)
		if other != Vector3.INF:
			spot = other
	Game.world.mission._move_car(v, Transform3D(Basis.IDENTITY, Vector3(spot.x, 0.1, spot.z)))


## A truck left behind somewhere, whole or not, is back in the yard once nobody is near it.
func _fetch_spare() -> void:
	var v := Game.world.traffic.spare
	if not is_instance_valid(v) or in_yard(v.global_position, 6.0) or v.global_position.distance_to(Game.player_pos()) < 180.0 or Game.player_pos().distance_to(Mission.YARD) < 70.0:
		return
	var wreck := v.hp < 40.0
	v.hp = 100.0
	_park_spare()
	Game.notice.emit("Danny towed the other truck home" if wreck else "Danny brought the other truck home")


func _near(at: Vector3, free: Callable) -> Vector3:
	for i in range(1, 40):
		var r := i * 0.5
		for a in 12:
			var q := at + Vector3(r, 0, 0).rotated(Vector3.UP, a * TAU / 12.0)
			if in_yard(q, -2.4) and free.call(q):
				return q
	return Vector3.INF


const EDGE := 0.35                        # how much room there is between two cars along the wall
## Where a towed-in car can stand along the walls of the yard: [place, which way it faces]. Cars stand with their tails to the wall,
## what is longer than a van stands beside it.
func wall_spot(v: Vehicle) -> Array:
	var long: float = v.d.length
	var wide: float = v.d.half_width + (0.16 if v.d.dual else 0.0)
	var tries: Array = []
	var rows := func(x: float, turn: float, from: float, to: float) -> void:
		var z := from
		while z <= to:
			tries.append([Vector3(x, 0, z), turn])
			z += 0.3
	if long < 6.3:
		rows.call(29.3 - long * 0.5, PI * 0.5, -25.6, -15.3)
		rows.call(4.7 + long * 0.5, -PI * 0.5, -28.4, -9.6)
	rows.call(4.8 + wide, 0.0, -29.2 + long * 0.5, -8.4 - long * 0.5)
	rows.call(29.2 - wide, 0.0, -26.4 + long * 0.5, -14.6 - long * 0.5)
	var space := v.get_world_3d().direct_space_state
	for go in 2:
		for t: Array in tries:
			var q := PhysicsShapeQueryParameters3D.new()
			var b := BoxShape3D.new()
			b.size = Vector3(wide * 2.0 + EDGE, 1.2, long + 0.2)
			q.shape = b
			q.transform = Transform3D(Basis(Vector3.UP, t[1]), t[0] + Vector3.UP * 0.95)
			q.collision_mask = 1 | 2
			q.exclude = [v.get_rid()]
			if space.intersect_shape(q, 1).is_empty():
				return t
		if not _clear_out(): # full: the one that has stood there longest goes
			break
	return []


func _clear_out() -> bool:
	for e: Dictionary in Save.yard:
		if not e.has("row"):
			continue
		for o: Variant in Game.world.traffic.cars.duplicate():
			if is_instance_valid(o) and o.has_meta("yard") and o.get_meta("yard") == e:
				Game.world.traffic.remove(o)
		Save.yard.erase(e)
		return false # there is room at the next try, when it is really gone
	return false


## Parks a car there for good. It is in the yard the next time too.
func line_up(v: Vehicle, spot: Array) -> void:
	v.visual.doors().slam()
	v.linear_velocity = Vector3.ZERO
	v.angular_velocity = Vector3.ZERO
	v.global_transform = Transform3D(Basis(Vector3.UP, spot[1]), (spot[0] as Vector3) + Vector3.UP * 0.06)
	v.last_v = Vector3.ZERO
	v.hit_cd = 1.0
	v.idle_frames = 0
	v.hold()
	v.reset_physics_interpolation()
	var e: Dictionary = v.get_meta("yard") if v.has_meta("yard") else {}
	_write(e, v)
	e.row = true
	if e not in Save.yard:
		Save.yard.append(e)
	v.set_meta("yard", e)
	v.set_meta("paid", true)
	v.keep = true
	v.locked = true
	Game.world.traffic.left.erase(v)
	Save.keep()


static var lent := false                  # the snatch hook, for one night


static func level(what: String) -> int:
	if what == "snatch" and lent:
		return 1
	return clampi(int(Save.truck.get(what, 0)), 0, most(what))


static func most(what: String) -> int:
	return UPGRADES[what].cost.size()


## What the next step costs, or 0 when there is none.
static func cost(what: String) -> int:
	return UPGRADES[what].cost[level(what)] if level(what) < most(what) else 0



static var rig: Node               # tow_rig.glb, made by tools/build-rig.py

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
	var armor := level("armor")
	if v.kind != "tow":
		return
	if rig == null:
		rig = load("res://assets/cars/tow_rig.glb").instantiate()
	var on: Array = []
	for i in armor:
		on.append(rig.get_node("armor%d" % (i + 1)))
	if level("ram") > 0:
		on.append(rig.get_node("ram%d" % level("ram")))
	v.visual.bolt_on(on)
	for l in v.visual.get_children(): # the lettering goes on top of the door plates
		if l is Label3D and absf(l.position.z) < 1.4 and l.position.y < 1.4:
			if not l.has_meta("x"):
				l.set_meta("x", l.position.x)
			var x: float = l.get_meta("x")
			l.position.x = x + signf(x) * (0.022 if armor > 1 else 0.0)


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
	_fetch_spare()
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
		if inside(at) or (over_there(at) and not v.is_police):
			changed = _in_hall(v, still) or changed
		else:
			if v.has_meta("slot") and not v.get_meta("slot").out:
				v.get_meta("slot").out = true
			if v.has_meta("asked"):
				v.remove_meta("asked")
			changed = _in_yard(v, still) or changed
	if changed:
		Save.keep()


## Whoever is left lying in here stays, until the player carries them off. The nights have rules of their own.
static func holds(at: Vector3) -> bool:
	return Game.world.mission != null and Game.world.mission.roaming() and (inside(at) or Warehouse.inside(at))


## Locked with the lever beside it. Only in Free Roam: the nights need it to open.
static func barred() -> bool:
	return Game.world.mission != null and Game.world.mission.roaming() and bool(Hideout.data().get("barred", false))


## Kept open with the same lever.
static func propped() -> bool:
	return Game.world.mission != null and Game.world.mission.roaming() and bool(Hideout.data().get("propped", false))


## Where the lever stands: 1 up and open, 0 by itself, -1 down and locked.
static func lever() -> int:
	return -1 if barred() else (1 if propped() else 0)


var told_barred := false


## Up when the player comes to it, down again behind them, never on anything.
func _mind_door() -> void:
	var d := Game.world.city.garage_door
	var p := Game.world.player
	var at := p.where()
	var off := Vector2(at.x - DOOR.x, at.z - DOOR.z)
	var within := inside(at)
	var want := off.length() < ((7.0 if within else 8.0) if p.car else 3.2) and absf(off.x) < (9.0 if within else 8.0) and (within or Game.wanted == 0)
	if barred():
		if want and not within and not told_barred:
			told_barred = true
			Game.notice.emit("The garage door is locked. The lever is inside, by the small door")
		elif not want:
			told_barred = false
		want = false
	elif propped():
		want = true
	if d.open and not want:
		for v: Variant in Game.world.traffic.cars:
			if is_instance_valid(v) and absf(v.global_position.x - DOOR.x) < 9.0 and absf(v.global_position.z - DOOR.z) < 9.0 and touch(DOOR, 0.0, Vector2(2.12, 0.75), v.global_position, v.global_rotation.y, half_of(v.kind)): # only what really stands under it
				return
		if absf(off.x) < 2.45 and absf(off.y) < 1.4:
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
	var i := bay_of(v.global_position, v.d.length)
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


## Whatever the player drives in and parks in the yard stays there, also next time.
func _in_yard(v: Vehicle, still: bool) -> bool:
	var here := in_yard(v.global_position)
	if v.has_meta("yard"):
		if not here:
			Save.yard.erase(v.get_meta("yard"))
			v.remove_meta("yard")
			return true
		var e: Dictionary = v.get_meta("yard")
		if not still or ((e.at as Vector3).distance_to(v.global_position) < 0.1 and absf(e.hp - v.hp) < 0.5):
			return false
		_write(e, v)
		return true
	if not here or not still or v.has_meta("slot") or not v.stolen or v.has_meta("paid") or v.is_police or v.target_car:
		return false
	var e := {}
	_write(e, v)
	Save.yard.append(e)
	v.set_meta("yard", e)
	v.keep = true
	var mine := Save.yard.filter(func(q: Dictionary) -> bool: return not q.has("row"))
	if mine.size() > YARD_ROOM: # full: the one that has stood there longest goes to the crusher
		var old: Dictionary = mine[0]
		Save.yard.erase(old)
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
	e.hall = 3
	e.at = Vector3(v.global_position.x, 0.0, v.global_position.z)
	e.yaw = v.global_rotation.y


func out_now() -> Array:
	return Game.world.traffic.cars.filter(func(v: Variant) -> bool: return is_instance_valid(v) and v.has_meta("slot"))


## Why this car can't be kept here, or "" when it can.
func refuses(v: Vehicle) -> String:
	if v.hp <= 0.0:
		return "Nobody can save that one"
	if Save.garage.size() >= spaces():
		return "All %d spaces belong to a car already" % spaces()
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
	if what == "second":
		_second()
	for v: Variant in [Game.world.traffic.tow, Game.world.traffic.spare]:
		if is_instance_valid(v):
			fit(v)
	Sfx.at("winch", DOOR, -4.0, 1.4)
	return true
