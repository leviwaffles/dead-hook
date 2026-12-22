class_name Traffic extends Node3D
## Spawns parked cars and moving traffic; owns the road graph used by AI drivers and police.
const COLORS := [Color(.012, .013, .016), Color(.10, .012, .012), Color(.02, .035, .09), Color(.16, .165, .17), Color(.025, .06, .045), Color(.22, .20, .16), Color(.055, .035, .025), Color(.30, .30, .29), Color(.045, .05, .06)]
var city: City; var cars: Array[Vehicle] = []; var rng := RandomNumberGenerator.new(); var astar := AStar3D.new(); var timer := 0.; var target := 8; var target_car: Vehicle; var tow: Vehicle; var idc := 0

func setup(c: City) -> void:
	city = c; rng.seed = 77; _graph(); var i := 0
	for t in city.parking:
		i += 1; if rng.randf() < .10: continue
		if t.origin.x > -43. and t.origin.x < -23. and t.origin.z > 30 and t.origin.z < City.CZ: continue # room to pull the target car out
		var v := spawn(["sedan", "hatch", "coupe", "sedan", "suv", "van", "sedan", "hatch"][rng.randi() % 8], t.translated(Vector3(rng.randf_range(-.3, .3), .05, rng.randf_range(-.1, .1))), COLORS[rng.randi() % COLORS.size()]); v.has_alarm = rng.randf() < .55
	target_car = spawn("coupe", Transform3D(Basis(Vector3.UP, PI / 2), Vector3(-29, .05, City.CZ - 4.75)), Color(.13, .008, .012), {"age": .02}); target_car.target_car = true; target_car.has_alarm = true
	for w: Array in [["sedan", 7.6, -13.5, 1.45], ["hatch", 7.4, -19.4, 1.7], ["van", 26.4, -16.6, -1.5], ["coupe", 25.6, -21.8, -1.7]]: # impounded
		var junk := spawn(w[0], Transform3D(Basis(Vector3.UP, w[3]), Vector3(w[1], .05, w[2])), COLORS[rng.randi() % COLORS.size()], {"age": .95})
		junk.hp = 40.
	tow = spawn("tow", Transform3D(Basis(Vector3.UP, 0.12), Vector3(18, .1, -17)), Color(.15, .03, .015), {"age": .75, "color2": Color(.36, .33, .27)}); tow.locked = false

func spawn(kind: String, t: Transform3D, c: Color, opts := {}) -> Vehicle:
	idc += 1; var v := Vehicle.new(); v.setup(kind, c, idc, opts); add_child(v); v.global_transform = t; v.reset_physics_interpolation(); cars.append(v); return v

func _graph() -> void:
	var id := 0; var pts := []; var X := City.CX; var Z := City.CZ
	for s: float in [-1., 1.]:
		for x in range(-138, 139, 12): pts.append(Vector3(x, 0, s * Z))
		for z in range(-112, 113, 8): if absf(absf(z) - Z) > 3.: pts.append(Vector3(s * X, 0, z))
		for t: float in [-1., 1.]: pts.append(Vector3(s * X, 0, t * Z))
	for z in range(-40, 41, 8): pts.append(Vector3(0, 0, z))
	for z in [-34, -24, -15]: pts.append(Vector3(18, 0, z))
	pts.append(Vector3(18, 0, -Z))
	for p in pts: astar.add_point(id, p, 5. if absf(p.x) < 1. and absf(p.z) < 38. else 1.); id += 1 # the alley is a last resort
	for a in id: for b in range(a + 1, id): var pa: Vector3 = pts[a]; var pb: Vector3 = pts[b]; if pa.distance_to(pb) < 12.6 and (absf(pa.x - pb.x) < .5 or absf(pa.z - pb.z) < .5): astar.connect_points(a, b)
func route(a: Vector3, b: Vector3) -> PackedVector3Array: return astar.get_point_path(astar.get_closest_point(a), astar.get_closest_point(b))

func _process(dt: float) -> void:
	timer -= dt; if timer > 0 or not Game.playing(): return
	timer = 1.1; var n := 0; var pp := Game.player_pos()
	for v in cars.duplicate():
		if not is_instance_valid(v): cars.erase(v); continue
		if v.ai is TrafficDriver:
			n += 1; if v.ai.done and v.global_position.distance_to(pp) > 62.: remove(v)
		elif v.ai == null and v.driver == null and v.stolen and v != target_car and v.global_position.distance_to(pp) > 120.: remove(v)
	target = [5, 8, 11][Settings.quality]
	if n < target: _spawn_traffic(pp)
func remove(v: Vehicle) -> void:
	for c in v.get_children():
		if c is Npc: Game.world.crowd.npcs.erase(c)
	cars.erase(v); v.queue_free()

func _spawn_traffic(pp: Vector3) -> void:
	for tries in 6:
		var ew := rng.randf() < .55; var s := -1. if rng.randf() < .5 else 1.; var dir := -1. if rng.randf() < .5 else 1.; var h := Vector3(dir, 0, 0) if ew else Vector3(0, 0, dir); var c := Vector3(-dir * 134., 0, s * City.CZ) if ew else Vector3(s * City.CX, 0, -dir * 108.); var right := h.cross(Vector3.UP); var p := c + right * 1.8
		if p.distance_to(pp) < 58.: continue
		if cars.any(func(v): return is_instance_valid(v) and v.global_position.distance_to(p) < 12.): continue
		var taxi := rng.randf() < .34; var v := spawn("sedan" if taxi else ["sedan", "hatch", "coupe", "suv", "van", "sedan"][rng.randi() % 6], Transform3D(Basis.looking_at(h), p + Vector3(0, .05, 0)), Color(.72, .40, .02) if taxi else COLORS[rng.randi() % COLORS.size()], {"taxi": taxi, "age": .35 if taxi else -1.}); v.ai = TrafficDriver.new(); v.ai.setup(v, self, h); v.add_child(v.ai); v.engine_on = true; v.lights_on = true; v.locked = false; v.linear_velocity = h * 8.; v.audio_on(); v.make_spray(); Game.world.crowd.add_driver(v); return
