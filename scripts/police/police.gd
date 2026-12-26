class_name Police extends Node3D
## Dispatch: how many cars respond, what they can see, and officers getting in and out.
const BLACK := Color(0.02, 0.022, 0.03)
const BLUE := Color(0.20, 0.28, 0.42)

var units: Array[Vehicle] = []
var sees_player := false
var look := 0.0
var dispatch := 0.0
var tip := 0.0
var last_seen := Vector3.ZERO
var patrol_cd := 25.0
var known := -1              # what they are looking for: a car's id, 0 for somebody on foot, -1 when nobody has had a good look yet
var known_plate := 0
var block_cd := 14.0
var barriers: Array[RigidBody3D] = []
var checks: Array[Checkpoint] = []        # standing checkpoints, whether the player is near them or not
var board := {}                           # cars they still have a description of: id -> the plate it wore
var move_cd := 0.0


func _physics_process(dt: float) -> void:
	if not Game.playing():
		return
	units = units.filter(func(v: Variant) -> bool: return is_instance_valid(v))
	look -= dt
	if look <= 0.0:
		look = 0.2
		_look()
	if Under.rests(): # those who came down are UnderLaw's
		return
	_roadblocks(dt)
	_checks(dt)
	dispatch -= dt
	tip -= dt
	if tip <= 0.0:
		tip = 3.0
		if Game.wanted > 0 and not Game.spotted and cover() < 1.5: # callers keep phoning in where the car went
			last_seen = Game.player_pos()
	if dispatch <= 0.0:
		dispatch = 2.5
		_dispatch()


func officers() -> Array[Npc]:
	var out: Array[Npc] = []
	for n in Game.world.crowd.npcs:
		if is_instance_valid(n) and n.role == "cop" and n.state != Npc.S.DOWN:
			out.append(n)
	return out


func _sees(from: Vector3, reach: float) -> bool:
	var p := Game.player_pos()
	if from.distance_to(p) > reach:
		return false
	var q := PhysicsRayQueryParameters3D.create(from + Vector3.UP * 1.5, p + Vector3.UP * 1.1, 1)
	return get_world_3d().direct_space_state.intersect_ray(q).is_empty()


## In a yard or an alley rather than on a street.
static func off_street(p: Vector3) -> bool:
	var o := p - City.cell_pos(City.cell_of(p))
	return absf(o.x) < 55.0 and absf(o.z) < 29.5


## Sitting still in the dark, away from the street.
func hidden() -> bool:
	var p := Game.player()
	if p == null or not off_street(p.where()):
		return false
	if p.car:
		return not p.car.lights_on and absf(p.car.speed) < 1.0
	return p.velocity.length() < 0.4 and p.action == ""


## The player drives something they aren't looking for: another car, or the same one with other plates.
func fooled() -> bool:
	var p := Game.player()
	if Game.wanted == 0 or known < 0 or p == null or p.car == null or Game.unseen < 2.0:
		return false
	return known != p.car.get_instance_id() or known_plate != p.car.plate


## How much faster than usual they lose interest.
func cover() -> float:
	if Under.below(Game.player_pos()): # they know which stairs it was, and take their time over it
		return 0.40
	if Rooftops.high(Game.player()) and not sees_player: # nobody looks up
		return 2.6
	return (2.2 if hidden() else 1.0) * (1.9 if fooled() else 1.0)


## How far off an officer would notice the player.
func reach() -> float:
	if Game.wanted == 0:
		return 30.0
	if hidden():
		return 9.0
	if fooled():
		return 13.0
	var c := Game.player().car
	return 27.0 if c and not c.lights_on else 44.0


func _look() -> void:
	_crumb()
	var far := reach()
	sees_player = false
	if Game.wanted == 0:
		if known > 0:
			board[known] = known_plate
			var had := instance_from_id(known)
			if Law.me and is_instance_valid(had) and had is Vehicle:
				Law.me.net.tell(0, "known car", [Law.me.net.share.ref_of(had), known_plate])
		known = -1
	for n in officers():
		var at := n.car.global_position if n.state == Npc.S.DRIVE and n.car else n.global_position
		if _sees(at, far):
			sees_player = true
			if n.ghost and Game.wanted > 0 and n.state in [Npc.S.WALK, Npc.S.WAIT] and not n.keep:
				Share.here().want(n, "law")
			var c := Game.player().car
			if Game.wanted > 0:
				known = c.get_instance_id() if c else 0
				known_plate = c.plate if c else 0
			last_seen = Game.player_pos()
			return


## True when an officer has a clear line to the spot.
func witnesses(p: Vector3) -> bool:
	for n in officers():
		var at := n.car.global_position if n.state == Npc.S.DRIVE and n.car else n.global_position
		if at.distance_to(p) < 45.0:
			var q := PhysicsRayQueryParameters3D.create(at + Vector3.UP * 1.5, p + Vector3.UP * 1.1, 1)
			if get_world_3d().direct_space_state.intersect_ray(q).is_empty():
				return true
	return false


func _dispatch() -> void:
	var manned := 0
	for v in units:
		if v.ai is PoliceDriver and v.ai.post:
			continue
		if v is Bike: # they come on top of the cars
			continue
		if v.driver or officers().any(func(n: Npc) -> bool: return n.car == v):
			manned += 1
	_riders()
	if manned < Game.wanted and (sees_player or units.is_empty()):
		var sort := next_sort()
		if spawn_unit(62.0, sort, sort != "marked"):
			dispatch = 9.0 # the next car takes a while
	for v in units.duplicate():
		if v.ai is PoliceDriver and v.ai.post:
			continue
		var gap = v.global_position.distance_to(Game.player_pos())
		if gap > 95.0 and Game.wanted == 0 or (gap > (70.0 if v.driver == null else 170.0) and not v.is_player):
			units.erase(v)
			if not v.keep and not v.hitched:
				Game.world.traffic.remove(v)
	for n in officers():
		if n.state != Npc.S.DRIVE and n.dist_to_player() > 70.0 and not n.keep and not (is_instance_valid(n.car) and n.car.ai is PoliceDriver and n.car.ai.post):
			Game.world.crowd.npcs.erase(n)
			n.queue_free()


## One badge brings marked cars. Two bring unmarked ones as well, and three the heavy truck, which comes head-on.
func next_sort() -> String:
	var has := func(s: String) -> bool: return units.any(func(v: Vehicle) -> bool: return v.body_kit == s and v.hp > 0.0)
	if Game.wanted >= 3 and not has.call("ram"):
		return "ram"
	if Game.wanted >= 2 and (not has.call("unmarked") or randf() < 0.35):
		return "unmarked"
	return "marked"


## From two badges up in Free Roam: one or two on motorcycles. They fit where the cars don't.
var rider_cd := 6.0
var crumbs: PackedVector3Array = []        # where the player has been, for whoever can follow him there
func _riders() -> void:
	if Game.wanted < 2 or Game.world.mission == null or not Game.world.mission.roaming() or not sees_player and not units.is_empty() and crumbs.is_empty():
		rider_cd = 6.0
		return
	rider_cd -= 2.5
	var on := units.filter(func(v: Vehicle) -> bool: return v is Bike and v.driver != null).size()
	if rider_cd > 0.0 or on >= Game.wanted - 1:
		return
	if spawn_unit(58.0, "bike"):
		rider_cd = 22.0


func _crumb() -> void:
	if Game.wanted < 2:
		crumbs.clear()
		return
	var at := Game.player_pos()
	if sees_player and (crumbs.is_empty() or crumbs[-1].distance_to(at) > 3.0):
		crumbs.append(at)
		if crumbs.size() > 40:
			crumbs.remove_at(0)


func make_unit(sort: String, t: Transform3D) -> Vehicle:
	var tr := Game.world.traffic
	match sort:
		"bike":
			return tr.spawn("policebike", t, BikeSpots.PAINT.policebike[0], {"police": true, "age": 0.12})
		"ram":
			return tr.spawn("armored", t, Color(0.02, 0.03, 0.06), {"police": "ram", "age": 0.2, "color2": Color(0.02, 0.03, 0.06)})
		"unmarked":
			return tr.spawn("interceptor", t, [Color(0.012, 0.013, 0.016), Color(0.05, 0.055, 0.06), Color(0.10, 0.012, 0.012), Color(0.02, 0.035, 0.08)].pick_random(), {"police": "unmarked", "age": 0.1})
	return tr.spawn("sedan", t, Color(0.62, 0.64, 0.66), {"police": true, "age": 0.15, "color2": BLUE})


func spawn_unit(min_gap: float, sort := "marked", cut_off := false) -> Vehicle:
	var spot := find_spot(min_gap, cut_off)
	if spot.is_empty():
		return null
	var heading: Vector3 = spot[1]
	var v := make_unit(sort, Transform3D(Basis.looking_at(heading), spot[0] + Vector3.UP * 0.05))
	man(v)
	v.linear_velocity = heading * 12.0
	units.append(v)
	return v


## A stretch of street where a car can turn up without being seen to appear, as [place, heading]. cut_off: ahead of a driver, not behind.
func find_spot(min_gap: float, cut_off := false) -> Array:
	var pp := Game.player_pos()
	var best := Vector3.INF
	var heading := Vector3.FORWARD
	var score := 1e9
	var car := Game.player().car if Game.player() else null
	var ahead := -car.global_transform.basis.z if car else Vector3.ZERO
	# any stretch of street nearby, but never where the player can watch a car appear
	var ax := City.avenue_x(pp.x)
	var az := City.street_z(pp.z)
	var spots := []
	for i in range(-1, 2):
		for j in range(-2, 3):
			for f: float in [-48.0, -22.0, 22.0, 48.0]:
				spots.append([Vector3(ax - City.PX * 0.5 + i * City.PX + f, 0, az + j * City.PZ), Vector3.RIGHT])
			for f: float in [-16.0, 16.0]:
				spots.append([Vector3(ax + i * City.PX, 0, az - City.PZ * 0.5 + j * City.PZ + f), Vector3.BACK])
	spots.shuffle()
	for c: Array in spots:
		var way: Vector3 = c[1]
		if way.dot(pp - (c[0] as Vector3)) < 0.0:
			way = -way
		var at: Vector3 = c[0] + way.cross(Vector3.UP) * 1.8
		var gap := at.distance_to(pp) + randf() * 25.0
		if ahead.dot((at - pp).normalized()) > 0.3: # come up behind a driver, not head-on out of the fog
			gap += 110.0 if not cut_off else -70.0
		if not City.inside(at) or at.distance_to(pp) < min_gap or gap > score or at.distance_to(pp) > 175.0 or (at.distance_to(pp) < 105.0 and _open(pp, at)):
			continue
		if not Game.world.traffic.cars.any(func(o: Variant) -> bool: return is_instance_valid(o) and o.global_position.distance_to(at) < 9.0):
			score = gap
			best = at
			heading = way
	if best == Vector3.INF:
		return []
	return [best, heading]


# ---------------------------------------------------------------- checkpoints

func place_check(at: Vector3, way: Vector3, opts := {}) -> Checkpoint:
	var c := Checkpoint.new()
	add_child(c)
	c.setup(self, at, way, opts)
	checks.append(c)
	return c


## In Free Roam two of them stand somewhere, and move on after a while.
func _checks(dt: float) -> void:
	checks.assign(checks.filter(func(c: Variant) -> bool: return is_instance_valid(c)))
	move_cd -= dt
	if move_cd > 0.0 or Game.world.mission == null or not Game.world.mission.roaming():
		return
	move_cd = 4.0
	var pp := Game.player_pos()
	for c in checks.duplicate():
		if c.opts.get("from", 0) != 0: # its own PC sees to it
			continue
		var gap: float = c.global_position.distance_to(pp)
		if not c.opts.get("fixed", false) and gap > 200.0 and not (Law.me and Law.me.near(c.global_position, 200.0) != 0) and (c.spent or c.age > 420.0 or gap > 620.0):
			checks.erase(c)
			c._down()
			c.queue_free()
	if checks.filter(func(c: Checkpoint) -> bool: return c.opts.get("from", 0) == 0 or c.global_position.distance_to(pp) < 420.0).size() >= 2 or Settings.user_args.has("nochecks"):
		return
	for tries in 12:
		var way: Vector3 = [Vector3.RIGHT, Vector3.LEFT, Vector3.BACK, Vector3.FORWARD].pick_random()
		var at := street_spot(pp + Vector3(randf_range(-420, 420), 0, randf_range(-300, 300)), absf(way.x) > 0.5)
		if at.distance_to(pp) < 190.0 or City.by_hand(City.cell_of(at)) or not City.inside(at, -30.0) or checks.any(func(c: Checkpoint) -> bool: return c.global_position.distance_to(at) < 250.0):
			continue
		place_check(at, way)
		return


## The middle of the nearest stretch of street, clear of the crossings.
static func street_spot(p: Vector3, ew: bool) -> Vector3:
	if ew:
		return Vector3(City.PX * roundf(p.x / City.PX) + 6.0, 0, City.street_z(p.z))
	return Vector3(City.avenue_x(p.x), 0, City.PZ * roundf(p.z / City.PZ))


# ---------------------------------------------------------------- roadblocks

## From two badges up, a driver who keeps moving finds the street ahead closed off.
func _roadblocks(dt: float) -> void:
	barriers.assign(barriers.filter(func(b: Variant) -> bool: return is_instance_valid(b)))
	for b in barriers:
		if b.global_position.distance_to(Game.player_pos()) > (120.0 if Game.wanted == 0 or b.get_meta("age") + 40000 < Time.get_ticks_msec() else 260.0):
			b.queue_free()
	var p := Game.player()
	if Game.wanted < 2 or p == null or p.car == null or absf(p.car.speed) < 8.0 or fooled():
		return
	block_cd -= dt
	if block_cd > 0.0:
		return
	block_cd = 1.0
	if set_block():
		block_cd = 40.0 if Game.wanted == 2 else 27.0


## Closes the street ahead of the player, far enough off to be round the bend or lost in the rain. Two cars across it at three badges,
## one car and wooden barriers at two: those give way.
func set_block() -> bool:
	var p := Game.player()
	var at := p.where()
	var vel := p.velocity_now()
	var ew := absf(vel.x) > absf(vel.z)
	var way := Vector3(signf(vel.x), 0, 0) if ew else Vector3(0, 0, signf(vel.z))
	var line := Vector3(at.x, 0, City.street_z(at.z)) if ew else Vector3(City.avenue_x(at.x), 0, at.z)
	if line.distance_to(Vector3(at.x, 0, at.z)) > 7.0:
		return false
	var spot := Vector3.INF
	for gap in range(150, 205, 5):
		var q := line + way * gap
		var off := q.x - City.avenue_x(q.x) if ew else q.z - City.street_z(q.z)
		if absf(off) > 22.0 and City.inside(q, 12.0):
			spot = q
			break
	if spot == Vector3.INF:
		return false
	var tr := Game.world.traffic
	for o: Vehicle in tr.cars.duplicate():
		if is_instance_valid(o) and o.global_position.distance_to(spot) < 11.0:
			if o.keep or o.is_player or o.is_police or o.hitched:
				return false
			tr.remove(o)
	var side := way.cross(Vector3.UP)
	var lean := 0.22 if randf() < 0.5 else -0.22
	var full := Game.wanted >= 3
	for s: float in ([-1.0, 1.0] if full else [-1.0 if randf() < 0.5 else 1.0]):
		var v := make_unit("marked", Transform3D(Basis.looking_at((side * s).rotated(Vector3.UP, lean * s)), spot + side * s * 2.95 + Vector3.UP * 0.05))
		man(v)
		v.ai.post = true
		v.ai.born = Time.get_ticks_msec()
		v.lights_on = true
		var n := v.driver as Npc
		n.step_out(v, 1.0)
		var behind := spot + side * s * 3.0 + way * 2.6
		n.global_position = Vector3(behind.x, 0.05, behind.z)
		n.reset_physics_interpolation()
		n.state = Npc.S.PURSUE
		v.hold()
		units.append(v)
		if not full:
			for i in 3:
				_barrier(spot - side * s * (0.9 + i * 1.95) + Vector3.UP * 0.02, way)
	return true


## A striped wooden trestle, light enough to go flying.
func _barrier(at: Vector3, way: Vector3, tell := true) -> void:
	if Law.me and tell:
		Law.me.net.tell(0, "trestle", [at, way])
	var b := RigidBody3D.new()
	b.mass = 16.0
	b.collision_layer = 16
	b.collision_mask = 1 | 2 | 16
	b.continuous_cd = true
	b.set_meta("age", Time.get_ticks_msec())
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(1.7, 0.95, 0.42)
	cs.shape = box
	cs.position.y = 0.48
	b.add_child(cs)
	var k := Kit.new()
	var blue := Props.enamel(Color(0.03, 0.09, 0.30), 0.6)
	var wh := Props.white()
	for i in 6:
		k.rbox(blue if i % 2 == 0 else wh, Vector3(-0.9 + i * 0.3, 0.72, -0.02), Vector3(0.302, 0.22, 0.04), 0.004)
	for x: float in [-0.75, 0.70]:
		for z: float in [-0.24, 0.24]:
			k.tube(wh, PackedVector3Array([Vector3(x, 0.92, 0.0), Vector3(x, 0.0, z)]), 0.024, 5)
	k.commit(b, "trestle")
	add_child(b)
	b.global_transform = Transform3D(Basis.looking_at(way), at)
	b.reset_physics_interpolation()
	barriers.append(b)


func _open(a: Vector3, b: Vector3) -> bool:
	var q := PhysicsRayQueryParameters3D.create(a + Vector3.UP * 1.6, b + Vector3.UP * 1.2, 1)
	return get_world_3d().direct_space_state.intersect_ray(q).is_empty()


func man(v: Vehicle) -> void:
	var n := Npc.new()
	n.setup(Game.world.crowd, Crowd.COP, "cop")
	Game.world.crowd.npcs.append(n)
	n.ride(v)
	v.locked = false
	v.engine_on = true
	v.lights_on = true
	v.police_lights = true
	v.audio_on()
	v.make_spray()
	v.ai = PoliceDriver.new()
	v.ai.setup(v, self)
	v.add_child(v.ai)
