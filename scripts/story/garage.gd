class_name Garage extends Node
## Kessler's garage in the tow yard: stolen cars worth keeping stand here, and cash turns into a better tow truck. All of it is saved.
const DOOR := Vector3(21.0, 0.0, -4.1)
const SIDE := 24.7                         # x of the walk-in door beside it
const HALL := Rect2(4.4, -3.7, 35.2, 27.7)      # x and z of the hall behind the door
const BAY := Vector2(3.32, 7.0)                 # width and depth of a marked space
const BENCH := Vector3(12.6, 0.0, -2.2)
const YARD := [Rect2(4.4, -29.6, 25.2, 25.2), Rect2(29.0, -13.8, 10.6, 9.4)]
const TALL := 4.10                         # the big door lets everything on wheels in, also hanging from the tow truck
const CEIL := 4.20                         # and the ceiling behind it is higher still
const YARD_ROOM := 14
const SPACES := 16
const LEVER := Vector3(23.6, 0.0, -3.0)     # where one stands to lock the big door
const PASS := Rect2(39.5, -3.47, 0.62, 4.24)      # the way through to the part that can be bought
const AISLE := 10                           # how many more may stand between them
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


var waiting: Array = []                    # cars whose load still has to be put in: [car, how it was]
var since := 0.0                           # how long this has been running
var turn := 0                              # whose turn it is to be looked over
static var me: Garage


func _exit_tree() -> void:
	if me == self:
		me = null


func _ready() -> void:
	me = self
	Work.restore()
	if Net.guest(): # the host has them all, and shows them
		return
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
	Save.yard = Save.yard.filter(func(e: Dictionary) -> bool: return not e.has("row")) # towed in and paid for, from before those were taken away
	_settle_yard()
	for e: Dictionary in Save.yard:
		var v := _stand(e)
		v.set_meta("yard", e)
	_truck_back("tow", Game.world.traffic.tow)


## On the network every car that is written down has a number, so that all of them mean the same one.
static func tag(e: Dictionary) -> Dictionary:
	if Net.me and not e.has("id"):
		e.id = randi_range(1000, 0x7ffffffffff)
	return e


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


## From inside the building or anywhere in the yard to the sidewalk, through the gap in the fence. Empty for a place outside.
static func way_out(at: Vector3) -> Array:
	var out := []
	if Warehouse.inside(at) or inside(at):
		if at.y > 3.0:
			out.append(Warehouse.at(Warehouse.uv(at).x, 19.0))
			out.append(Warehouse.at(Guests.WAY_ON[0][0].x, 19.0))
			var down := Guests.WAY_IN.map(func(q: Vector2) -> Vector3: return Warehouse.at(q.x, q.y))
			down.reverse()
			out.append_array(down)
		elif at.x > PASS.position.x:
			out.append(Vector3(PASS.get_center().x + 1.5, 0, PASS.get_center().y))
			out.append(Vector3(PASS.get_center().x - 1.5, 0, PASS.get_center().y))
		out.append_array(Helper.DOOR)
	elif not in_yard(at, 0.8):
		return out
	if at.x > 28.0 and out.is_empty():
		out.append(Vector3(26.0, 0, -10.0))
	out.append(Vector3(18.0 + randf_range(-2.5, 2.5), 0, -27.5))
	out.append(Vector3(18.0 + randf_range(-2.5, 2.5), 0, -32.5))
	return out


static func inside(at: Vector3) -> bool:
	return HALL.has_point(Vector2(at.x, at.z)) and at.y < 3.5 and at.y > -1.5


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
	if e.has("st"):
		CarState.apply(v, e.st)
		waiting.append([v, e.st])
		return v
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
	var order := Save.yard.duplicate()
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
	if not _truck_back("spare", v):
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
	if not is_instance_valid(v) or v.get_meta("job", false) or in_yard(v.global_position, 6.0) or v.global_position.distance_to(Game.player_pos()) < 180.0 or Game.player_pos().distance_to(Mission.YARD) < 70.0:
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
	Goods.dress(v)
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
	since += dt
	look -= dt
	if Game.world != null and barred() and not Work.door_up():
		var d := Game.world.city.garage_door
		if d and (d.open or d.amount > 0.0):
			if _make_way(dt):
				d.swing(false)
		else:
			shoved = 0.0
	if look > 0.0 or Game.world == null:
		return
	look = 0.2
	_mind_door()
	if Net.guest():
		return
	if Net.me: # sold, given up or crushed by one of the others
		if level("second") > 0 and not is_instance_valid(Game.world.traffic.spare):
			_second()
		for v: Variant in Game.world.traffic.cars:
			if is_instance_valid(v):
				for q: String in ["slot", "yard"]:
					if v.has_meta(q) and not (Save.garage if q == "slot" else Save.yard).any(func(o: Dictionary) -> bool: return is_same(o, v.get_meta(q)) or o.get("id", 0) == v.get_meta(q).get("id", 1)):
						v.remove_meta(q)
						v.set_meta("asked", true)
	_fetch_spare()
	_unpack()
	var changed := _trucks()
	turn += 1
	var one := 0
	for v: Variant in Game.world.traffic.cars.duplicate():
		if is_instance_valid(v) and (v.has_meta("slot") or v.has_meta("yard")): # one car a turn is looked over closely
			one += 1
			if one == turn and _look_over(v):
				changed = true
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
		if inside(at) or (over_there(at) and (not v.is_police or v.stolen)):
			changed = _in_hall(v, still) or changed
		else:
			if v.has_meta("slot") and not v.get_meta("slot").out:
				v.get_meta("slot").out = true
			if v.has_meta("slot") and still and _dumped(v):
				Game.notice.emit("Somebody hauled off what was left of the %s" % v.spec.name)
				gone(v)
				v.keep = false
				continue
			if v.has_meta("asked"):
				v.remove_meta("asked")
			changed = _in_yard(v, still) or changed
	if turn > one:
		turn = 0
	if changed:
		Save.keep()


## A car with pieces missing that was towed out and left in the street. Its space is free again, and it doesn't come back.
func _dumped(v: Vehicle) -> bool:
	return not Work.off(v).is_empty() and not Work.kept(v) and not in_yard(v.global_position, 1.0) and not holds(v.global_position) and v.global_position.distance_to(Game.player_pos()) > 120.0 and not Share.minds(v, 120.0)


## Loads go back into the cars, then the tarps over them.
func _unpack() -> void:
	if waiting.is_empty():
		return
	if since > 0.5:
		for e: Array in waiting:
			if e.size() == 2 and is_instance_valid(e[0]):
				e.append(true)
				CarState.load_up(e[0], e[1])
	if since > 3.5:
		for e: Array in waiting:
			if is_instance_valid(e[0]) and e[1].get("tarp", false):
				CarState.cover(e[0])
		waiting.clear()


## True when something about it is different from what was written down.
func _look_over(v: Vehicle) -> bool:
	var e: Dictionary = v.get_meta("slot") if v.has_meta("slot") else v.get_meta("yard")
	if not waiting.is_empty() or v.hitched or v.driver or v.linear_velocity.length() > 0.15 or not (holds(v.global_position) or in_yard(v.global_position)) or e.get("st") == CarState.read(v):
		return false
	_write(e, v)
	return true


static func note(v: Vehicle) -> void:
	if me and me.waiting.is_empty():
		me._look_over(v) if v.has_meta("slot") or v.has_meta("yard") else null


## Written down now, whatever changed.
static func put_down(v: Vehicle) -> void:
	for q: String in ["slot", "yard"]:
		if v.has_meta(q):
			var e: Dictionary = v.get_meta(q)
			if q == "slot" and e.get("out", false): # it keeps its space, not the street it stands in
				var was := [e.at, e.yaw]
				_write(e, v)
				e.at = was[0]
				e.yaw = was[1]
			else:
				_write(e, v)
	Save.keep()


## Before the game is left: every car once more, so nothing of the last few seconds is lost.
static func last_look() -> void:
	if me == null or Net.guest() or not me.is_inside_tree() or Game.world == null or not Game.world.mission.roaming():
		return
	for v: Variant in Game.world.traffic.cars: # what was still in the back of a truck stands beside it
		if is_instance_valid(v) and v is Bike and is_instance_valid(v.aboard) and (holds(v.global_position) or in_yard(v.global_position)):
			v.roll_out(true)
			me._in_hall(v, true) if inside(v.global_position) or over_there(v.global_position) else me._in_yard(v, true)
	var changed := me._trucks()
	for v: Variant in Game.world.traffic.cars:
		if is_instance_valid(v) and (v.has_meta("slot") or v.has_meta("yard")) and me._look_over(v):
			changed = true
	if changed:
		Save.keep()


## Where the two tow trucks stand, as long as that is here.
func _trucks() -> bool:
	var d := Hideout.data()
	var out := false
	for q: Array in [["tow", Game.world.traffic.tow], ["spare", Game.world.traffic.spare]]:
		var v: Variant = q[1]
		if since < 3.0 or not is_instance_valid(v) or v.driver or v.get_meta("job", false) or v.linear_velocity.length() > 0.15:
			continue
		var at := Vector3(v.global_position.x, 0.0, v.global_position.z)
		var was: Dictionary = d.trucks.get(q[0], {})
		if not in_yard(at) and not holds(at):
			if not was.is_empty():
				d.trucks.erase(q[0])
				out = true
		elif was.is_empty() or (was.at as Vector3).distance_to(at) > 0.1:
			d.trucks[q[0]] = {"at": at, "yaw": v.global_rotation.y}
			out = true
	return out


## Puts a tow truck where it was left, if nothing stands there now.
func _truck_back(what: String, v: Vehicle) -> bool:
	var was: Dictionary = Hideout.data().trucks.get(what, {}) if holds(Garage.BENCH) else {}
	if was.is_empty():
		return false
	var half := Vector2(float(v.d.half_width), float(v.d.length) * 0.5)
	for o: Variant in Game.world.traffic.cars:
		if is_instance_valid(o) and o != v and touch(was.at, was.yaw, half - Vector2(0.08, 0.08), o.global_position, o.global_rotation.y, half_of(o.kind) - Vector2(0.08, 0.08)):
			return false
	if touch(was.at, was.yaw, half, Game.player_pos(), 0.0, Vector2(0.5, 0.5)):
		return false
	Game.world.mission._move_car(v, Transform3D(Basis(Vector3.UP, was.yaw), (was.at as Vector3) + Vector3.UP * 0.1))
	return true


## Whoever is left lying in here stays, until the player carries them off. The nights have rules of their own.
static func holds(at: Vector3) -> bool:
	return Game.world.mission != null and Game.world.mission.roaming() and (inside(at) or Warehouse.inside(at) or Tunnel.inside(at))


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
	if Work.door_up():
		want = true
	if Net.me and not barred() and Share.near_others(DOOR, 8.0):
		want = true
	if barred() and not want: # see _make_way
		return
	if d.open and not want:
		for v: Variant in Game.world.traffic.cars:
			if is_instance_valid(v) and absf(v.global_position.x - DOOR.x) < 9.0 and absf(v.global_position.z - DOOR.z) < 9.0 and touch(DOOR, 0.0, Vector2(2.12, 0.75), v.global_position, v.global_rotation.y, half_of(v.kind)): # only what really stands under it
				return
		if absf(off.x) < 2.45 and absf(off.y) < 1.4:
			return
	d.swing(want)


## Locked means shut: whatever is in the doorway is pushed out of it, to the side it stands on more. People and things go while the door comes
## down; a car has to be clear first. One that is stuck gives way to the other side, and in the end is put on a free spot in the yard.
var shoved := 0.0
func _make_way(dt: float) -> bool:
	shoved += dt
	var p := Game.world.player
	var clear := true
	var in_way := func(at: Vector3, slack: float) -> bool: return absf(at.x - DOOR.x) < 2.3 and absf(at.z - DOOR.z) < slack and at.y < 3.0 and at.y > -1.5
	var out := func(z: float) -> float: return 1.0 if z > DOOR.z else -1.0
	for v: Variant in Game.world.traffic.cars.duplicate():
		if not is_instance_valid(v) or absf(v.global_position.x - DOOR.x) > 9.0 or absf(v.global_position.z - DOOR.z) > 9.0 or not touch(DOOR, 0.0, Vector2(2.12, 0.75), v.global_position, v.global_rotation.y, half_of(v.kind)):
			continue
		clear = false
		var m: Vehicle = Game.world.traffic.tow if v.hitched and is_instance_valid(Game.world.traffic.tow) else v
		if m.ghost: # its own PC does that
			continue
		var way: float = out.call(m.global_position.z)
		if shoved > 3.0 and m == v:
			way = -way
		if shoved > 6.5 and m == v and m != p.car and not (m.hitch and m.hitch.load):
			var to := _free_spot(m)
			if to != Vector3.INF:
				m.wake()
				m.global_position = to
				m.linear_velocity = Vector3.ZERO
				m.angular_velocity = Vector3.ZERO
				m.reset_physics_interpolation()
				continue
		m.wake()
		m.sleeping = false
		m.coast()
		m.linear_velocity = Vector3(m.linear_velocity.x * 0.8, m.linear_velocity.y, move_toward(m.linear_velocity.z, way * 2.6, dt * 14.0))
	for n: Variant in Game.world.crowd.npcs:
		if not is_instance_valid(n) or n.ghost or n.held or n.lies_in or n.state == Npc.S.DRIVE or n.guest:
			continue
		if n.state == Npc.S.DOWN and not n.human.rag.is_empty():
			var side: float = out.call(n.lying_at().z)
			if n.human.rag.any(func(r: RigidBody3D) -> bool: return in_way.call(r.global_position, 0.6)):
				n.human.loosen()
				for r: RigidBody3D in n.human.rag:
					r.linear_velocity.z = side * 3.2
		elif in_way.call(n.global_position, 0.7):
			n.global_position.z += out.call(n.global_position.z) * 3.0 * dt
	for j: Variant in Junk.all:
		if is_instance_valid(j) and j.lies_in == null and j != p.haul.thing and Loads.mine(j) and in_way.call(j.global_position, 0.6):
			var side: float = out.call(j.global_position.z)
			if j.body:
				j.body.sleeping = false
				j.body.linear_velocity.z = side * 3.0
			else:
				j.global_position.z += side * 3.0 * dt
	var w := Wagon.mine
	if is_instance_valid(w) and w.is_inside_tree() and Loads.wagon_mine() and in_way.call(w.global_position, 1.3):
		w.held = false
		w.global_position.z += out.call(w.global_position.z) * 2.6 * dt
	if p.car == null and in_way.call(p.global_position, 0.75):
		p.knock.z = out.call(p.global_position.z) * 4.0
	return clear


## Room in the yard for one more, clear of the way in.
func _free_spot(v: Vehicle) -> Vector3:
	var others := Game.world.traffic.cars.filter(func(o: Variant) -> bool: return is_instance_valid(o) and o != v and in_yard(o.global_position, 4.0))
	for r: Rect2 in YARD:
		for x in range(int(r.position.x) + 3, int(r.end.x) - 2, 2):
			for z in range(int(r.position.y) + 4, int(r.end.y) - 3, 2):
				var q := Vector3(x, v.global_position.y + 0.1, z)
				if absf(q.x - DOOR.x) < 4.5 or not in_yard(q, -2.4):
					continue
				if others.all(func(o: Vehicle) -> bool: return not touch(q, v.global_rotation.y, half_of(v.kind) + Vector2.ONE * 0.4, o.global_position, o.global_rotation.y, half_of(o.kind))):
					return q
	return Vector3.INF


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
	if v.has_meta("asked") or not Bench.others(v).is_empty():
		return false
	v.set_meta("asked", true)
	var no := refuses(v)
	if no != "":
		Game.notice.emit(no)
		return false
	var i := bay_of(v.global_position, v.d.length)
	var e := tag({"out": false})
	_write(e, v)
	Save.garage.append(e)
	v.set_meta("slot", e)
	v.keep = true
	v.locked = false
	Game.notice.emit("Space %d. The %s is yours, and it will be here next time" % [i + 1, v.spec.name] if i >= 0 else "The %s is yours. It stays right there, in the aisle" % v.spec.name)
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
	if not here or not still or v.has_meta("slot") or not v.stolen or v.has_meta("paid") or v.has_meta("choosing") or v.target_car:
		return false
	var e := tag({})
	_write(e, v)
	Save.yard.append(e)
	v.set_meta("yard", e)
	v.keep = true
	if counted(Save.yard) > YARD_ROOM: # full: the one that has stood there longest goes to the crusher
		var old: Dictionary = Save.yard[0]
		Save.yard.erase(old)
		for o: Variant in Game.world.traffic.cars.duplicate():
			if is_instance_valid(o) and o.has_meta("yard") and o.get_meta("yard") == old:
				o.remove_meta("yard")
				o.keep = false
				Game.world.mission._fade_out(o)
				Game.notice.emit("The yard is full. Kessler sends the %s to the crusher" % o.spec.name)
	return true


## The player has said that it stays: written down at once.
func keep_here(v: Vehicle, chop := false) -> void:
	if Homes.ask("keep here", [int(v.get_meta("ent", 0)), chop]):
		return
	v.keep = true
	if _in_yard(v, true):
		Save.keep()


static func _write(e: Dictionary, v: Vehicle) -> void:
	e.kind = v.kind
	e.color = v.color
	e.opts = v.opts.duplicate()
	e.opts.age = v.visual.body.get_instance_shader_parameter("age")
	e.hp = v.hp
	e.hall = 4
	e.opts.seed = int(v.get_meta("seed", 1))
	e.st = CarState.read(v)
	e.at = Vector3(v.global_position.x, 0.0, v.global_position.z)
	e.yaw = v.global_rotation.y


func out_now() -> Array:
	return Game.world.traffic.cars.filter(func(v: Variant) -> bool: return is_instance_valid(v) and v.has_meta("slot"))


## Kept from now on without a word: somebody is working on it.
func take(v: Vehicle) -> void:
	if v.has_meta("slot") or v.has_meta("yard") or v.has_meta("mine") or refuses(v) != "":
		return
	var e := tag({"out": false})
	_write(e, v)
	Save.garage.append(e)
	v.set_meta("slot", e)


## How many spaces a list of cars takes. Three motorcycles share one.
static func counted(list: Array, next: Vehicle = null) -> int:
	var bikes := list.filter(func(e: Dictionary) -> bool: return CarSpecs.BIKES.has(e.kind)).size()
	return list.size() - bikes + (bikes / 3 if next is Bike else ceili(bikes / 3.0))


## Why this car can't be kept here, or "" when it can.
func refuses(v: Vehicle) -> String:
	if v.hp <= 0.0:
		return "Nobody can save that one"
	if counted(Save.garage, v) >= spaces() + AISLE:
		return "There is no room left for another car"
	return ""


static func fix_cost(v: Vehicle) -> int:
	return ceili((100.0 - v.hp) * 0.5) * 10


func fix(v: Vehicle) -> void:
	var c := fix_cost(v)
	if c <= 0 or Save.cash < c:
		return
	Save.earn(-c, "Repaired the %s" % v.spec.name)
	v.repair(v.color)
	Sfx.at("winch", v.global_position, -6.0, 1.5)


## Gives a space up. The car stays where it stands, but nobody looks after it any more.
func let_go(v: Vehicle) -> void:
	Ask.first(0, "give up the %s, which is marked keep" % v.spec.name, func() -> void: if is_instance_valid(v): _let_go(v), Work.kept(v))


func _let_go(v: Vehicle) -> void:
	if not Work.off(v).is_empty(): # nobody can drive it out, so it is hauled off
		CrimeChop.send(v)
		Game.notice.emit("What was left of the %s is hauled off" % v.spec.name)
		return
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
	return Ask.first(c, "buy the %s for $%s" % [str(UPGRADES[what].name).to_lower(), Style.money(c)], _upgrade.bind(what))


func _upgrade(what: String) -> bool:
	var c := cost(what)
	if c == 0 or Save.cash < c:
		return false
	Save.truck[what] = level(what) + 1
	Save.earn(-c, "Tow truck: %s" % str(UPGRADES[what].name).to_lower())
	if what == "second":
		_second()
	for v: Variant in [Game.world.traffic.tow, Game.world.traffic.spare]:
		if is_instance_valid(v):
			fit(v)
	Sfx.at("winch", DOOR, -4.0, 1.4)
	return true
