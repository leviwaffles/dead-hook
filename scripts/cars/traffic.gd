class_name Traffic extends Node3D
## Spawns parked cars and moving traffic; owns the road graph used by AI drivers and police.
const COLORS := [Color(.012, .013, .016), Color(.10, .012, .012), Color(.02, .035, .09), Color(.16, .165, .17), Color(.025, .06, .045), Color(.22, .20, .16), Color(.055, .035, .025), Color(.30, .30, .29), Color(.045, .05, .06)]
var city: City; var cars: Array[Vehicle] = []; var rng := RandomNumberGenerator.new(); var near_home := AStar3D.new(); var grid := AStar3D.new(); var parked := {}; var park_queue: Array[Array] = []; var timer := 0.; var target := 8; var target_car: Vehicle; var tow: Vehicle; var idc := 0

func setup(c: City) -> void:
	city = c; rng.seed = 77; _graph(grid, false); _graph(near_home, true); _park_cars(Game.player_pos(), true)
	target_car = spawn("coupe", Transform3D(Basis(Vector3.UP, PI / 2), Vector3(-29, .05, City.CZ - 4.75)), Color(.13, .008, .012), {"age": .02}); target_car.target_car = true; target_car.has_alarm = true
	for w: Array in [["sedan", 7.6, -13.5, 1.45], ["hatch", 7.4, -19.4, 1.7], ["van", 26.4, -16.6, -1.5], ["coupe", 25.6, -21.8, -1.7]]: # impounded
		var junk := spawn(w[0], Transform3D(Basis(Vector3.UP, w[3]), Vector3(w[1], .05, w[2])), COLORS[rng.randi() % COLORS.size()], {"age": .95})
		junk.hp = 40.
	tow = spawn("tow", Transform3D(Basis(Vector3.UP, 0.12), Vector3(18, .1, -17)), Color(.15, .03, .015), {"age": .75, "color2": Color(.36, .33, .27)}); tow.locked = false

func spawn(kind: String, t: Transform3D, c: Color, opts := {}) -> Vehicle:
	idc += 1; var v := Vehicle.new(); v.setup(kind, c, idc, opts); add_child(v); v.global_transform = t; v.reset_physics_interpolation(); cars.append(v); return v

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

## Parked cars come and go with the blocks they stand in.
const PARK_IN := 118.; const PARK_OUT := 165.
func _park_cars(pp: Vector3, at_once := false) -> void:
	var c := City.cell_of(pp)
	for k: Vector2i in parked.keys():
		if absi(k.x - c.x) > 2 or absi(k.y - c.y) > 3:
			for v in parked[k].values(): if is_instance_valid(v) and not v.stolen and not v.is_player and v.driver == null: remove(v)
			parked.erase(k); continue
		for i: int in parked[k].keys():
			var v: Variant = parked[k][i]
			if not is_instance_valid(v) or v.stolen or v.is_player or v.driver: parked[k][i] = null if is_instance_valid(v) else v; continue
			if v.global_position.distance_to(pp) > PARK_OUT: remove(v); parked[k].erase(i)
	park_queue = park_queue.filter(func(q): return parked.has(q[0]) and (q[2] as Transform3D).origin.distance_to(pp) < PARK_OUT)
	for x in range(c.x - 1, c.x + 2): for z in range(c.y - 2, c.y + 3):
		var k := Vector2i(x, z); if not parked.has(k): parked[k] = {}
		var spots := city.parking_in(k)
		for i in spots.size():
			if parked[k].has(i) or spots[i].origin.distance_to(pp) > PARK_IN: continue
			parked[k][i] = null; if at_once: _park(k, i, spots[i])
			else: park_queue.append([k, i, spots[i]])
func _park(k: Vector2i, i: int, t: Transform3D) -> void:
	if not parked.has(k): return
	var r := RandomNumberGenerator.new(); r.seed = hash(k) + i * 7919; if r.randf() < .10: return
	if k == Vector2i.ZERO and t.origin.x > -43. and t.origin.x < -23. and t.origin.z > 30 and t.origin.z < City.CZ: return # room to pull the target car out
	if cars.any(func(o): return is_instance_valid(o) and o.global_position.distance_to(t.origin) < 4.6): return
	var v := spawn(["sedan", "hatch", "coupe", "sedan", "suv", "van", "sedan", "hatch"][r.randi() % 8], t.translated(Vector3(r.randf_range(-.3, .3), .05, r.randf_range(-.1, .1))), COLORS[r.randi() % COLORS.size()]); v.has_alarm = r.randf() < .55; parked[k][i] = v

func _process(dt: float) -> void:
	if not park_queue.is_empty(): var q: Array = park_queue.pop_front(); _park(q[0], q[1], q[2])
	timer -= dt; if timer > 0 or not Game.playing(): return
	timer = .5; var n := 0; var pp := Game.player_pos(); _park_cars(pp)
	for v in cars.duplicate():
		if not is_instance_valid(v): cars.erase(v); continue
		if v.ai is TrafficDriver:
			n += 1; if v.global_position.distance_to(pp) > 185.: remove(v)
		elif v.ai == null and v.driver == null and v.stolen and v != target_car and v.global_position.distance_to(pp) > 120.: remove(v)
	target = [7, 11, 14][Settings.quality]
	if n < target: _spawn_traffic(pp)
func remove(v: Vehicle) -> void:
	for c in v.get_children():
		if c is Npc: Game.world.crowd.npcs.erase(c)
	cars.erase(v); v.queue_free()

func _spawn_traffic(pp: Vector3) -> void:
	for tries in 6:
		# somewhere on a nearby street, either deep in the rain or round a corner, mostly coming towards the player
		var ew := rng.randf() < .55; var off := rng.randf_range(80., 165.) * (1. if rng.randf() < .5 else -1.); var side := rng.randi_range(-1, 1)
		var c := Vector3(pp.x + off, 0, City.street_z(pp.z) + side * City.PZ) if ew else Vector3(City.avenue_x(pp.x) + side * City.PX, 0, pp.z + off)
		var along := c.x - City.avenue_x(c.x) if ew else c.z - City.street_z(c.z); if absf(along) < 18.: continue
		var dir := -signf(off) if rng.randf() < .75 else signf(off); var h := Vector3(dir, 0, 0) if ew else Vector3(0, 0, dir); var p := c + h.cross(Vector3.UP) * 1.8; var gap := p.distance_to(pp)
		if gap < 62. or gap > 178. or not City.inside(p) or (gap < 118. and Game.world.police._open(pp, p)): continue
		if cars.any(func(v): return is_instance_valid(v) and v.global_position.distance_to(p) < 12.): continue
		var taxi := rng.randf() < .34; var v := spawn("sedan" if taxi else ["sedan", "hatch", "coupe", "suv", "van", "sedan"][rng.randi() % 6], Transform3D(Basis.looking_at(h), p + Vector3(0, .05, 0)), Color(.72, .40, .02) if taxi else COLORS[rng.randi() % COLORS.size()], {"taxi": taxi, "age": .35 if taxi else -1.}); v.ai = TrafficDriver.new(); v.ai.setup(v, self, h); v.add_child(v.ai); v.engine_on = true; v.lights_on = true; v.locked = false; v.linear_velocity = h * 8.; v.audio_on(); v.make_spray(); Game.world.crowd.add_driver(v); return
