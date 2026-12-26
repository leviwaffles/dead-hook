class_name Train extends Node3D
## One train of four cars. Where it is follows from the clock and from how long it has been held up; nothing has to look at it for it to be on
## time. The cars are only put on the rails while the player is below the street.
const TOP := 14.0                          # metres a second between stations
const ACC := 1.3
const DWELL := 15.0
const LONG := UnderBuild.PITCH * 4.0
var no := 0
var late := 0.0                            # seconds behind the timetable
var rate := 1.0                            # how fast its own clock runs: 0 while it stands on the brakes
var s := 0.0                               # where its middle is on the loop
var speed := 0.0
var stop := -1                             # the station it stands at, or -1
var into := 0.0                            # seconds into that stop
var next := 0                              # the station it goes to next
var cars: Array[Node3D] = []
var bodies: Array[StaticBody3D] = []
var doors: Array = []                      # per car: the shapes that shut the doorways
var halves: Array = []                     # and the two halves that slide
var open := 0.0
var live := false
var money := false                         # the yellow car hangs on the end tonight
var loose := -1.0                          # where the last car stands once somebody has uncoupled it
var hatch: Node3D                          # the door in its front wall
var hatched := false                       # kicked in
var hum: AudioStreamPlayer3D
var squeal: AudioStreamPlayer3D
var horn_cd := 0.0
var held_by: Node3D                        # who stands in the way
var hold := false                          # another train is right in front


## Seconds a train needs from one platform to the next.
static func run_time(d: float) -> float:
	return d / TOP + TOP / ACC


## How far it has come after so many seconds of a run of d metres, and how fast it goes.
static func run_at(d: float, t: float) -> Vector2:
	var ramp := TOP / ACC
	var all := run_time(d)
	t = clampf(t, 0.0, all)
	if t < ramp:
		return Vector2(0.5 * ACC * t * t, ACC * t)
	if t > all - ramp:
		var r := all - t
		return Vector2(d - 0.5 * ACC * r * r, ACC * r)
	return Vector2((t - ramp * 0.5) * TOP, TOP)


## Puts it where it belongs at a time of the clock.
func at_time(clock: float) -> void:
	var stops := Under.stops
	var t := fposmod(clock - late + float(no) * Under.round_time() / Under.TRAINS, Under.round_time())
	for i in stops.size():
		var a: Dictionary = stops[i]
		if t < DWELL:
			s = a.s
			speed = 0.0
			stop = i
			into = t
			next = (i + 1) % stops.size()
			return
		t -= DWELL
		if t < float(a.time):
			var r := run_at(a.gap, t)
			s = fposmod(float(a.s) + r.x, Under.LOOP)
			speed = r.y * rate
			stop = -1
			into = 0.0
			next = (i + 1) % stops.size()
			return
		t -= float(a.time)


## Seconds until it opens its doors at a station.
func due(station: int, clock: float) -> float:
	var stops := Under.stops
	var t := fposmod(clock - late + float(no) * Under.round_time() / Under.TRAINS, Under.round_time())
	var at := 0.0
	for i in station:
		at += DWELL + float(stops[i].time)
	return fposmod(at - t, Under.round_time())


func build() -> void:
	for i in 4:
		var n := Node3D.new()
		add_child(n)
		cars.append(n)
		_furnish(i)
	set_live(false)


## no 0 is the car in front.
func _furnish(i: int) -> void:
	var n := cars[i]
	for c in n.get_children():
		n.remove_child(c)
		c.queue_free()
	var gold := money and i == 3
	var m := MeshInstance3D.new()
	m.mesh = UnderBuild.car_mesh(i + (no % 2) * 0, gold)
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	m.visibility_range_end = 130.0
	n.add_child(m)
	var b := StaticBody3D.new()
	b.collision_layer = 1
	b.collision_mask = 0
	n.add_child(b)
	UnderBuild.car_solid(b, gold, i == 0, i == 3)
	var shut := []
	for x: float in UnderBuild.DOORS:
		shut.append(UnderBuild.solid(b, Vector3(x - UnderBuild.DOOR * 0.5, 0, UnderBuild.WIDE - 0.10), Vector3(UnderBuild.DOOR, 1.98, 0.10)))
	var two := []
	for l in 2:
		var h := MeshInstance3D.new()
		h.mesh = UnderBuild.leaf_mesh(i, l, gold)
		h.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		h.visibility_range_end = 60.0
		n.add_child(h)
		two.append(h)
	for x: float in [-4.0, 4.0]:
		var l := UnderBuild.light(n, Vector3(x, 1.75, 0), Color(0.96, 0.97, 0.84), 2.1, 6.6)
		l.distance_fade_begin = 34.0
		l.distance_fade_length = 10.0
	if i == 0 or i == 3:
		var e := 1.0 if i == 0 else -1.0
		var k := Kit.new()
		for z: float in [-0.95, 0.95]:
			k.xf = Transform3D(Basis(Vector3.BACK, -PI * 0.5 * e), Vector3(e * 8.05, 0.42, z))
			k.lathe(Mat.emissive(Color(1.0, 0.94, 0.78) if i == 0 else Color(1.0, 0.05, 0.03), 14.0 if i == 0 else 5.0), Vector3.ZERO, PackedVector2Array([Vector2(0.11, 0.0), Vector2(0.09, 0.03), Vector2(0.0, 0.04)]), 14)
		k.commit(n, "lamps", false, 130.0)
		if i == 0:
			var f := SpotLight3D.new()
			f.position = Vector3(8.3, 0.7, 0)
			f.rotation.y = -PI * 0.5
			f.light_color = Color(1.0, 0.94, 0.80)
			f.light_energy = 9.0
			f.spot_range = 38.0
			f.spot_angle = 26.0
			f.shadow_enabled = false
			f.light_volumetric_fog_energy = 1.4
			n.add_child(f)
			UnderBuild.text(n, Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(8.07, 2.1, 0)), "LOOP", Color(0.95, 0.75, 0.2), 0.2, 0.7)
			hum = Sfx.loop3d("under_roll", n, -80.0, 9.0, 160.0)
			squeal = Sfx.loop3d("under_brake", n, -80.0, 7.0, 110.0)
	if gold:
		hatched = false
		hatch = Node3D.new()
		hatch.position = Vector3(8.0, 0, -0.40)
		n.add_child(hatch)
		var k := Kit.new()
		var y := UnderBuild.plain("yellow", Color(0.62, 0.40, 0.03), 0.5, 0.2)
		k.box(y, Vector3(-0.03, 0.0, 0.0), Vector3(0.06, 1.95, 0.80))
		k.box(UnderBuild.plain("dark", Color(0.035, 0.035, 0.04), 0.7), Vector3(-0.035, 1.25, 0.22), Vector3(0.07, 0.34, 0.36))
		k.commit(hatch, "door", false, 60.0)
		UnderBuild.text(hatch, Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(0.036, 0.95, 0.40)), "CLOSED", Color(0.05, 0.05, 0.05), 0.10, 0.5)
		b.set_meta("hatch", UnderBuild.solid(b, Vector3(7.95, 0, -0.40), Vector3(0.10, 1.95, 0.80)))
	if i < bodies.size():
		bodies[i] = b
		doors[i] = shut
		halves[i] = two
	else:
		bodies.append(b)
		doors.append(shut)
		halves.append(two)


func open_hatch() -> void:
	hatched = true
	if is_instance_valid(hatch):
		bodies[3].get_meta("hatch").disabled = true
		Sfx.at("clank", hatch.global_position, 0.0, 0.6, 8.0)
		hatch.create_tween().tween_property(hatch, "rotation:y", 1.9, 0.18)


## Hangs the yellow car on, or takes it off again. Only while nobody can see it.
func set_money(on: bool) -> void:
	if on == money and loose < 0.0:
		return
	money = on
	loose = -1.0
	if not cars.is_empty():
		_furnish(3)
		set_live(live)


func set_live(on: bool) -> void:
	live = on
	visible = on
	for b in bodies:
		b.collision_layer = 1 if on else 0
	if not on and hum:
		hum.volume_db = -80.0
		squeal.volume_db = -80.0


func car_at(i: int) -> float:
	return fposmod(s + (1.5 - i) * UnderBuild.PITCH, Under.LOOP) if i < 3 or loose < 0.0 else loose


## Where a car stands: on its two bogies, so that it cuts the corner a little as it should.
static func rest(at: float) -> Transform3D:
	var a := Under.at(at - 5.5)
	var b := Under.at(at + 5.5)
	var x := (b.origin - a.origin).normalized()
	return Transform3D(Basis(x, Vector3.UP, x.cross(Vector3.UP)), (a.origin + b.origin) * 0.5 + Vector3(0, UnderBuild.FLOOR, 0))


func move(dt: float) -> void:
	for i in 4:
		cars[i].global_transform = rest(car_at(i))
		bodies[i].force_update_transform()
	var want := 1.0 if stop >= 0 and into > 1.0 and into < DWELL - 2.4 else 0.0
	if want == 0.0 and open > 0.5 and _in_the_door():
		want = 1.0
		late += dt
	var was := open
	open = move_toward(open, want, dt * 1.3)
	if want > 0.0 and was == 0.0:
		Sfx.at("under_doors", cars[1].global_position + Vector3.UP, -5.0, 1.0, 7.0)
	elif want == 0.0 and was == 1.0:
		Sfx.at("under_chime", cars[1].global_position + Vector3.UP, -6.0, 1.0, 8.0)
		Sfx.at("under_doors", cars[2].global_position + Vector3.UP, -5.0, 0.94, 7.0)
	for i in 4:
		var shown := open if not (money and i == 3) else 0.0
		halves[i][0].position.x = -shown * 0.60
		halves[i][1].position.x = shown * 0.60
		for c: CollisionShape3D in doors[i]:
			if c.disabled != (shown > 0.45):
				c.disabled = shown > 0.45
	hum.volume_db = lerpf(hum.volume_db, linear_to_db(clampf(absf(speed) / TOP, 0.0001, 1.0)) + 1.0, 1.0 - exp(-dt * 5.0))
	hum.pitch_scale = 0.62 + 0.42 * absf(speed) / TOP
	var braking := stop < 0 and speed > 0.4 and (rate < 0.92 or _slows())
	squeal.volume_db = lerpf(squeal.volume_db, -9.0 if braking else -70.0, 1.0 - exp(-dt * (6.0 if braking else 9.0)))
	horn_cd -= dt


func _slows() -> bool:
	var d := fposmod(float(Under.stops[next].s) - s, Under.LOOP)
	return d < 60.0 and speed < TOP - 0.5


func _in_the_door() -> bool:
	var p := Game.player_pos()
	for i in 4:
		var l := cars[i].global_transform.affine_inverse() * p
		if absf(l.z - UnderBuild.WIDE) < 0.42 and l.y > -0.6 and l.y < 1.5:
			for x: float in UnderBuild.DOORS:
				if absf(l.x - x) < 0.75:
					return true
	return false


func horn() -> void:
	if horn_cd > 0.0:
		return
	horn_cd = 3.2
	Sfx.at("under_horn", cars[0].global_position + cars[0].global_basis.x * 8.0, 5.0, 1.0, 16.0)


## Which car a place is in, or -1.
func holds(p: Vector3) -> int:
	if cars.is_empty():
		return -1
	for i in 4:
		var l := cars[i].global_transform.affine_inverse() * p
		if absf(l.x) < 8.36 and absf(l.z) < 1.60 and l.y > -0.6 and l.y < 2.5:
			return i
	return -1
