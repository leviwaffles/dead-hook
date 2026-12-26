class_name Traffic extends Node3D
## Spawns parked cars and moving traffic; owns the road graph used by AI drivers and police.
## Paint of the time: blacks, burgundies, navies, beiges, browns and silvers, with a little teal and sky blue for the nineties.
const COLORS := [Color(.012, .013, .016), Color(.10, .012, .012), Color(.02, .035, .09), Color(.16, .165, .17), Color(.025, .06, .045), Color(.22, .20, .16), Color(.055, .035, .025), Color(.30, .30, .29), Color(.045, .05, .06), Color(.20, .15, .09), Color(.08, .13, .18), Color(.012, .10, .10), Color(.24, .02, .015), Color(.14, .09, .04), Color(.07, .075, .08)]
const FAST := [Color(.30, .01, .01), Color(.42, .42, .41), Color(.01, .01, .012), Color(.34, .24, .01), Color(.01, .03, .14), Color(.02, .10, .05)]
const OWN := {"wedge": [Color(.36, .012, .01), Color(.40, .27, .01), Color(.01, .01, .012), Color(.44, .44, .43)], "gt": [Color(.16, .01, .015), Color(.02, .03, .07), Color(.01, .01, .012), Color(.22, .22, .23)], "turbo": FAST, "pony": FAST, "hothatch": FAST, "sportsedan": FAST, "roadster": [Color(.02, .06, .03), Color(.26, .01, .01), Color(.34, .32, .26)], "fastback": [Color(.02, .05, .02), Color(.012, .012, .014), Color(.02, .04, .12), Color(.26, .02, .01)], "limo": [Color(.01, .01, .012), Color(.01, .01, .012), Color(.42, .42, .41)], "hearse": [Color(.01, .01, .012)], "interceptor": [Color(.012, .013, .016), Color(.02, .025, .04), Color(.10, .10, .10), Color(.14, .12, .09)], "citybus": [Color(.40, .41, .41)], "freight": [Color(.30, .02, .02), Color(.02, .04, .13), Color(.36, .36, .35), Color(.02, .09, .05), Color(.34, .20, .02)], "boxtruck": [Color(.40, .40, .39), Color(.30, .16, .02), Color(.02, .05, .12)], "flatbed": [Color(.18, .02, .01), Color(.02, .06, .04), Color(.10, .10, .10)], "ambulance": [Color(.44, .44, .43)], "garbage": [Color(.02, .10, .05), Color(.38, .38, .36), Color(.30, .14, .01)], "armored": [Color(.16, .17, .18), Color(.05, .07, .10)], "bus": [Color(.55, .30, .01)], "boxer": [Color(.05, .06, .03), Color(.16, .13, .08), Color(.10, .10, .10)], "sports": [Color(.30, .01, .01), Color(.42, .42, .41), Color(.01, .01, .012), Color(.34, .24, .01), Color(.01, .03, .14)], "muscle": [Color(.26, .06, .01), Color(.012, .012, .014), Color(.02, .05, .02), Color(.18, .01, .01), Color(.30, .21, .02), Color(.02, .04, .12)], "step": [Color(.42, .41, .38), Color(.30, .25, .15), Color(.12, .07, .03), Color(.36, .36, .35)], "luxury": [Color(.012, .012, .015), Color(.10, .012, .014), Color(.02, .03, .07), Color(.30, .28, .23), Color(.20, .20, .21)], "van": [Color(.36, .36, .35), Color(.03, .05, .09), Color(.10, .06, .03), Color(.02, .02, .022)]}
static var PARKED := CarSpecs.weights("parked"); static var DRIVEN := CarSpecs.weights("driven")
var city: City; var cars: Array[Vehicle] = []; var rng := RandomNumberGenerator.new(); var near_home := AStar3D.new(); var grid := AStar3D.new(); var parked := {}; var park_queue: Array[Array] = []; var timer := 0.; var target := 8; var target_car: Vehicle; var tow: Vehicle; var spare: Vehicle; var idc := 0; var reserved: Array[Vector3] = [] # reserved: places kept free for story cars

var salt := 0 # new every time you play, so no two sessions put the same cars on the same streets (fixed in tests)
var recent: Array[String] = []; var chosen := {} # kinds put out lately, and what stands at each parking place this session
## Draws a kind that hasn't just been used. The common ones still turn up more often, but nothing repeats down the same street.
func _varied(table: Dictionary, r: RandomNumberGenerator, longest := 99.) -> String:
	var k := "sedan"
	for i in 14:
		k = _draw_kind(table, r)
		if not recent.has(k) and (not Mat.car_data.has(k) or Mat.car_data[k].length <= longest): break
	recent.append(k); if recent.size() > 11: recent.pop_front()
	return k
const OWN_TRUCK := Vector3(31., .05, -35.4)
func setup(c: City, night := 1) -> void:
	city = c; salt = 0 if Settings.user_args.has("test") and not Settings.user_args.has("mix") else randi(); salt = int(Net.me.world.salt) if Net.me and Net.me.world.has("salt") else salt
	if Net.me: for q: Array in Net.me.world.get("took", []): took_there(q[0], q[1], q[2], q[3])
	rng.seed = 77 + salt; reserved.append(OWN_TRUCK); _graph(grid, false); _graph(near_home, true); _park_cars(Game.player_pos(), true)
	target_car = spawn("coupe", Transform3D(Basis(Vector3.UP, PI / 2), Vector3(-29, .05, City.CZ - 4.75)), Color(.13, .008, .012), {"age": .02}); target_car.has_alarm = true
	if night == 1: target_car.target_car = true
	else: target_car.set_meta("spot", Vector3i(0, 0, 91)); target_car = null # just another parked car on other nights
	var own_truck := spawn("crewcab", Transform3D(Basis(Vector3.UP, PI / 2), OWN_TRUCK), Color(.02, .045, .13), {"age": .08}) # yours, at the kerb by the yard gate
	own_truck.locked = false; own_truck.has_alarm = false; own_truck.stolen = true; own_truck.keep = true; own_truck.set_meta("mine", true)
	tow = spawn("tow", Transform3D(Basis(Vector3.UP, 0.12), Vector3(18, .1, -17)), Color(.15, .03, .015), {"age": .75, "color2": Color(.36, .33, .27)}); tow.locked = false; Garage.fit(tow)

static func _draw_kind(table: Dictionary, r: RandomNumberGenerator) -> String:
	var sum := 0
	for k: String in table: sum += table[k]
	var pick := r.randi() % sum
	for k: String in table:
		pick -= table[k]
		if pick < 0: return k
	return "sedan"
## Colour and wear for an ordinary car: a third are looked after, most are used, a fifth are wrecks that still run.
func ordinary(kind: String, t: Transform3D, r: RandomNumberGenerator) -> Vehicle:
	var own: Array = OWN.get(kind, COLORS); var c: Color = own[r.randi() % own.size()] * r.randf_range(.65, 1.35); c.h = fposmod(c.h + r.randf_range(-.035, .035), 1.); c.a = 1.; var luck := r.randf(); var opts := {}
	if CarSpecs.of(kind).pay >= 1700: luck -= .22 # looked after
	if luck < .34: opts.age = r.randf_range(.0, .12)
	elif luck < .80: opts.age = r.randf_range(.18, .55)
	else: opts.age = r.randf_range(.78, 1.05)
	if kind == "citybus": opts.color2 = Color(.016, .045, .17)
	elif kind == "wagon" and r.randf() < .5: opts.color2 = Color(.085, .042, .018) # wood sides
	elif kind in ["pickup", "van", "suv", "bigsuv", "conversion", "minivan", "minitruck", "yacht"] and r.randf() < .35: opts.color2 = own[r.randi() % own.size()]
	elif luck > .9: opts.color2 = Color(.10, .095, .09) # primer
	var v := spawn(kind, t, c, opts)
	if luck > .80: # knocks and dents it already had
		for i in r.randi_range(1, 3): v.visual.dent(Vector3(v.d.half_width * (1. if r.randf() < .5 else -1.), r.randf_range(.45, .8), r.randf_range(-.48, .48) * v.d.length), r.randf_range(.07, .16))
		v.hp = r.randf_range(68., 88.)
		if r.randf() < .3: v.visual.smash(v.visual.pane(Vector3(r.randf_range(-.8, .8), 0., -9. if r.randf() < .7 else 9.), r.randf_range(.1, .8)), r.randf_range(.2, .7))
	return v
func spawn(kind: String, t: Transform3D, c: Color, opts := {}) -> Vehicle:
	idc += 1; var v: Vehicle = Bike.new() if CarSpecs.BIKES.has(kind) else Vehicle.new(); var no: int = opts.get("seed", idc); v.setup(kind, c, no, opts); v.set_meta("seed", no); add_child(v); v.global_transform = t; v.reset_physics_interpolation(); cars.append(v); return v

## Road graph for the streets around the origin. The grid looks the same everywhere, so routes elsewhere are looked up shifted.
const GX := 5; const GZ := 6
func _graph(a: AStar3D, home: bool) -> void:
	var ids := {}; var add := func(p: Vector3, w := 1.) -> int:
		var k := Vector2i(roundi(p.x), roundi(p.z)); if not ids.has(k): ids[k] = ids.size(); a.add_point(ids[k], p, w)
		return ids[k]
	for i in range(-GX, GX): for j in range(-GZ, GZ):
		var c := Vector3(City.CX + i * City.PX, 0, City.CZ + j * City.PZ); var last: int = add.call(c)
		if i < GX - 1: for n in range(1, 12): var q: int = add.call(c + Vector3(n * 12., 0, 0)); a.connect_points(last, q); last = q
		last = ids[Vector2i(roundi(c.x), roundi(c.z))]
		if j < GZ - 1: for n in range(1, 11): var q: int = add.call(c + Vector3(0, 0, n * 8.)); a.connect_points(last, q); last = q
	if not home: return
	var prev := -1
	for z in range(-40, 41, 8):
		var q: int = add.call(Vector3(0, 0, z), 5. if absi(z) < 38 else 1.); if prev >= 0: a.connect_points(prev, q)
		if absi(z) == 40: for x: int in [-6, 6]: a.connect_points(q, ids[Vector2i(x, z)])
		prev = q
	prev = ids[Vector2i(18, -40)]
	for z in [-34, -24, -15]: var q: int = add.call(Vector3(18, 0, z)); a.connect_points(prev, q); prev = q
func route(a: Vector3, b: Vector3) -> PackedVector3Array:
	var c := City.cell_of(a); var home := absi(c.x) <= 2 and absi(c.y) <= 2; var g := near_home if home else grid; var o := Vector3.ZERO if home else City.cell_pos(c)
	var out := g.get_point_path(g.get_closest_point(a - o), g.get_closest_point(b - o)); if o != Vector3.ZERO: for i in out.size(): out[i] += o
	return out

## Where the player took a car away, the place stays empty for a good while, and then somebody else parks there.
const REST := 900.; var taken := {}
var booked := {} # places the computer in the office has named, [block, number]: what stands there is settled. See Finder
func _took(k: Vector2i, i: int) -> void:
	chosen.erase([k, i]); taken[[k, i]] = {"at": Time.get_ticks_msec() * .001, "n": taken.get([k, i], {"n": 0}).n + 1}
	Antenna.about("tow")
	if Net.me: Net.me.tell(0, "took", [k, i, taken[[k, i]].n])
## Somebody else saw it go. Whoever parks there next is the same for everybody.
func took_there(k: Vector2i, i: int, n: int, ago := 0.) -> void:
	if int(taken.get([k, i], {"n": 0}).n) < n: chosen.erase([k, i]); taken[[k, i]] = {"at": Time.get_ticks_msec() * .001 - ago, "n": n}
## Parked cars come and go with the blocks they stand in.
const PARK_IN := 118.; const PARK_OUT := 165.
func _park_cars(pp: Vector3, at_once := false) -> void:
	var c := City.cell_of(pp)
	for k: Vector2i in parked.keys():
		if absi(k.x - c.x) > 2 or absi(k.y - c.y) > 3:
			for i: int in parked[k]:
				var v: Variant = parked[k][i]
				if not is_instance_valid(v): continue
				if v.stolen or v.is_player: _took(k, i)
				elif v.driver == null and not Share.minds(v, PARK_OUT): remove(v)
			parked.erase(k); continue
		for i: int in parked[k].keys():
			var v: Variant = parked[k][i]
			if is_instance_valid(v) and (v.stolen or v.is_player): _took(k, i)
			if not is_instance_valid(v) or v.stolen or v.is_player or v.driver: parked[k][i] = null if is_instance_valid(v) else v; continue
			if v.global_position.distance_to(pp) > PARK_OUT and not (v.has_meta("ent") and Share.minds(v, PARK_OUT)): remove(v); parked[k].erase(i)
	park_queue = park_queue.filter(func(q): return parked.has(q[0]) and (q[2] as Transform3D).origin.distance_to(pp) < PARK_OUT)
	for x in range(c.x - 1, c.x + 2): for z in range(c.y - 2, c.y + 3):
		var k := Vector2i(x, z); if not parked.has(k): parked[k] = {}
		var spots := city.parking_in(k)
		for i in spots.size():
			if parked[k].has(i) or spots[i].origin.distance_to(pp) > PARK_IN: continue
			parked[k][i] = null; if at_once: _park(k, i, spots[i])
			else: park_queue.append([k, i, spots[i]])
## Whether a car already stands where one of this length would go. Neighbours in a lot may be side by side.
func _in_way(o: Vehicle, t: Transform3D, len: float) -> bool:
	var q := t.affine_inverse() * o.global_position; var along: float = (len + o.d.length) * .5 + .4
	if absf(o.global_basis.z.dot(t.basis.z)) > .95: return absf(q.z) < along and absf(q.x) < o.d.half_width + 1.35
	return q.length() < maxf(5.4, along)
## A place that is booked comes before its neighbours: this one stays empty when a car of this length would reach into it.
func yields(k: Vector2i, i: int, t: Transform3D, len: float) -> bool:
	for e: Dictionary in booked.values():
		if e.k != k or e.i == i: continue
		var q: Vector3 = t.affine_inverse() * (e.t as Transform3D).origin; var half := Garage.half_of(e.kind); var along: float = len * .5 + half.y + .4
		if absf((e.t as Transform3D).basis.z.normalized().dot(t.basis.z.normalized())) > .95:
			if absf(q.z) < along and absf(q.x) < half.x + 1.35: return true
		elif q.length() < maxf(5.4, along): return true
	return false
func _park(k: Vector2i, i: int, t: Transform3D) -> void:
	if not parked.has(k): return
	var was: Dictionary = taken.get([k, i], {}); if not was.is_empty() and Time.get_ticks_msec() * .001 - was.at < REST: return
	var other: int = 0 if was.is_empty() else was.n * 611953
	var r := RandomNumberGenerator.new(); r.seed = hash(k) + i * 7919 + salt + other; var sure := booked.has([k, i]); if r.randf() < .10 and not sure: return
	if k == Vector2i.ZERO and t.origin.x > -43. and t.origin.x < -23. and t.origin.z > 30 and t.origin.z < City.CZ: return # room to pull the target car out
	var spot := [k, i]; if not chosen.has(spot) and Net.me == null: chosen[spot] = _varied(PARKED, r, 5.6 if t.origin.y > .1 else 99.) # long trucks don't fit a lot's stalls
	if Net.me: chosen[spot] = Net.me.parked(k, i, r, 5.6 if t.origin.y > .1 else 99.) # the same for everybody, whatever each has seen before
	var kind: String = chosen[spot]; r.seed = hash(k) + i * 104729 + salt + other; var len: float = Mat.car_data[kind].length if Mat.car_data.has(kind) else 5.
	if not sure and yields(k, i, t, len): return
	if cars.any(func(o): return is_instance_valid(o) and _in_way(o, t, len)):
		if sure and t.origin.distance_to(Game.player_pos()) > 60.: parked[k].erase(i) # tried again in a moment
		return
	if reserved.any(func(q: Vector3) -> bool: return q.distance_to(t.origin) < 9.): return
	var v := ordinary(kind, t.translated(Vector3(r.randf_range(-.3, .3) if t.origin.y < .1 else r.randf_range(-.16, .16), .05, r.randf_range(-.1, .1))), r); v.has_alarm = r.randf() < .55; parked[k][i] = v; v.set_meta("spot", spot)

func _process(dt: float) -> void:
	if not park_queue.is_empty(): var q: Array = park_queue.pop_front(); _park(q[0], q[1], q[2])
	timer -= dt; if timer > 0 or not Game.playing(): return
	if Under.rests(): return
	timer = .5; var n := 0; var pp := Game.player_pos(); _park_cars(pp)
	for v in cars.duplicate():
		if not is_instance_valid(v): cars.erase(v); continue
		if v.ai is TrafficDriver:
			n += int(not v is Bike); if v.global_position.distance_to(pp) > 185. and not Share.minds(v, 185.): remove(v)
		elif v.ai == null and v.driver == null and v.stolen and v != target_car and not v.keep and not v.hitched and v.global_position.distance_to(pp) > 120. and not Share.minds(v, 120.): remove(v)
		if v.ghost and is_instance_valid(v.driver) and v.driver is Npc: n += int(not v is Bike)
	target = roundi([7, 11, 14][Settings.quality] * Share.room())
	if n < target and Share.leads(): _spawn_traffic(pp)
## The one the player sits in is the one that counts: what the city knows about each goes with it.
func swap_trucks() -> void:
	if tow.hitch and tow.hitch.load: tow.hitch.release()
	var o := tow; tow = spare; spare = o
	var k := Save.known; Save.known = Save.known2; Save.known2 = k
	Garage.fit(tow)

## Cars let down off the tow truck stay where they were left. Past a dozen, the oldest may go once it is far away.
var left: Array[Vehicle] = []
func leave(v: Vehicle) -> void:
	left.erase(v); left.append(v); v.keep = true; left.assign(left.filter(func(o): return is_instance_valid(o)))
	if left.size() > 12: var old: Vehicle = left.pop_front(); old.keep = false
func remove(v: Vehicle) -> void:
	for c in v.get_children():
		if c is Npc: Game.world.crowd.npcs.erase(c)
	cars.erase(v); v.queue_free()

## A bus is nearly always somewhere about, and there are usually a couple of cargo trucks on their rounds.
func _big() -> String:
	var bus := 0; var cargo := 0
	for v in cars: if is_instance_valid(v) and v.ai is TrafficDriver: bus += int(v.kind == "citybus"); cargo += int(v.kind in ["freight", "boxtruck", "flatbed"])
	if bus < [1, 2, 2][Settings.quality] and rng.randf() < (.45 if bus == 0 else .15): return "citybus"
	return ["freight", "freight", "boxtruck"][rng.randi() % 3] if cargo < 2 and rng.randf() < .25 else ""

func _spawn_traffic(pp: Vector3) -> void:
	for tries in 6:
		# somewhere on a nearby street, either deep in the rain or round a corner, mostly coming towards the player
		var ew := rng.randf() < .55; var off := rng.randf_range(80., 165.) * (1. if rng.randf() < .5 else -1.); var side := rng.randi_range(-1, 1)
		var c := Vector3(pp.x + off, 0, City.street_z(pp.z) + side * City.PZ) if ew else Vector3(City.avenue_x(pp.x) + side * City.PX, 0, pp.z + off)
		var along := c.x - City.avenue_x(c.x) if ew else c.z - City.street_z(c.z); if absf(along) < 18.: continue
		var dir := -signf(off) if rng.randf() < .75 else signf(off); var h := Vector3(dir, 0, 0) if ew else Vector3(0, 0, dir); var p := c + h.cross(Vector3.UP) * 1.8; var gap := p.distance_to(pp)
		if gap < 62. or gap > 178. or not City.inside(p) or (gap < 118. and Game.world.police._open(pp, p)) or Share.near_others(p, 62.): continue
		if cars.any(func(v): return is_instance_valid(v) and v.global_position.distance_to(p) < 10. + v.d.length * .8): continue
		var taxi := rng.randf() < .16; var at := Transform3D(Basis.looking_at(h), p + Vector3(0, .05, 0)); var big := "" if taxi else _big(); var v := spawn("sedan", at, Color(.72, .40, .02), {"taxi": true, "age": rng.randf_range(.15, .6)}) if taxi else ordinary(big if big != "" else _varied(DRIVEN, rng), at, rng); v.ai = TrafficDriver.new(); v.ai.setup(v, self, h); v.add_child(v.ai); v.engine_on = true; v.lights_on = true; v.locked = false; v.linear_velocity = h * 8.; v.audio_on(); v.make_spray(); Game.world.crowd.add_driver(v); return
