class_name Bike extends Vehicle
## A motorcycle. It shares the engine, the lamps and the lock with the cars and nothing else: two wheels in line, held up by its own speed,
## steered by leaning, and down on its side when it is asked for too much on wet paint. Coming off throws whoever sits on it.
signal thrown(vel: Vector3)
const FALL_HIT := 6.5                      # a change of speed this hard, in m/s, and nobody stays on
const LIFT := 0.42                         # how far the front comes up
var fallen := false                        # lying on its side
var lean := 0.0                            # radians, positive to the left
var lift := 0.0                            # the front wheel in the air, 0..1
var foot := 1.0                            # a foot on the ground, 0..1
var yaw_rate := 0.0
var slide := 0.0                           # the back stepping out, 0..1
var lose := 0.0                            # running out of grip: past 1 it goes down
var bar := 0.0
var riders: Array = []                     # [Human, seat]: 0 at the bars, 1 behind
var airborne := 0.0
var slick := 0.0                           # what is under the wheels: 0 asphalt, 1 paint or metal
var slick_t := 0.0
var alone := 0.0                           # rolling with nobody on it
var weight := 0.0                          # somebody tied lies across the back: harder to steer
var spin_f := 0.0
var spin_b := 0.0
var sunk := 0.0
var walked := false                        # pushed along by hand


func setup(k: String, c: Color, seed_: int, o := {}) -> void:
	Swing.beat()
	opts = o
	kind = k
	color = c
	spec = CarSpecs.of(k)
	var bv := BikeVisual.new()
	visual = bv
	bv.setup(k, c, seed_, o.get("color2", Color(0, 0, 0, 0)), o.get("age", -1.0))
	add_child(bv)
	d = bv.data
	mass = spec.kg
	collision_layer = 2
	collision_mask = 1 | 2 | 16
	contact_monitor = true
	max_contacts_reported = 6
	continuous_cd = true
	can_sleep = false
	linear_damp_mode = RigidBody3D.DAMP_MODE_REPLACE
	linear_damp = 0.015
	angular_damp = 0.6
	center_of_mass_mode = RigidBody3D.CENTER_OF_MASS_MODE_CUSTOM
	center_of_mass = Vector3(0, 0.45, 0)
	var pm := PhysicsMaterial.new()
	pm.friction = 0.12
	pm.bounce = 0.05
	physics_material_override = pm
	var L: float = d.length
	inertia = Vector3(mass * 0.34, mass * 0.32, mass * 0.09)
	_shape(Vector3(0.34, 0.56, L - 0.30), Vector3(0, 0.66, 0))
	var g: Array = d.grips
	_shape(Vector3(float(g[0]) * 2.0 + 0.10, 0.12, 0.16), Vector3(0, float(g[1]) - 0.04, float(g[2])))
	for i in 2:
		wheels.append({"p": Vector3(0, float(d.wheel_radius) + 0.16, d.axles[i]), "c": 0.0, "spin": 0.0, "w": 0.0, "on": false})
	_lamps()
	if o.get("police", false):
		_police_kit("")
	foot = 1.0
	_pose_bike()


func _lamps() -> void:
	var h: Array = d.lamps.head
	var l := SpotLight3D.new()
	l.position = Vector3(0, h[0][1], float(h[0][2]) - 0.10)
	l.rotation.x = -0.05
	l.spot_range = 34
	l.spot_angle = 27
	l.spot_angle_attenuation = 1.1
	l.light_color = Color(1, 0.87, 0.66)
	l.light_energy = 14
	l.light_volumetric_fog_energy = 0.55
	l.visible = false
	l.distance_fade_enabled = true
	l.distance_fade_begin = 75
	l.distance_fade_length = 15
	visual.add_child(l)
	head_lights.append(l)
	tail_light = OmniLight3D.new()
	tail_light.position = Vector3(0, d.lamps.tail[0][1], float(d.lamps.tail[0][2]) + 0.25)
	tail_light.light_color = Color(1, 0.05, 0.02)
	tail_light.omni_range = 3.5
	tail_light.light_energy = 0.0
	tail_light.distance_fade_enabled = true
	tail_light.distance_fade_begin = 50
	visual.add_child(tail_light)


## Two lamps beside the screen and one on a pole behind, and the word on the bags.
func _police_kit(_sort: String) -> void:
	is_police = true
	body_kit = "bike"
	var k := Kit.new()
	for i in 2:
		var m := StandardMaterial3D.new()
		m.albedo_color = Color(0.55, 0.02, 0.02, 0.85) if i == 0 else Color(0.02, 0.06, 0.6, 0.85)
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.emission_enabled = true
		m.emission = Color(1, 0.03, 0.02) if i == 0 else Color(0.05, 0.18, 1.0)
		m.emission_energy_multiplier = 0
		m.roughness = 0.1
		bar_mats.append(m)
		var x := -0.24 if i == 0 else 0.24
		var z := float(d.lamps.head[0][2]) + 0.10
		k.rbox(m, Vector3(x - 0.05, 0.98, z - 0.04), Vector3(0.10, 0.10, 0.08), 0.03)
		k.rbox(m, Vector3(x * 0.25 - 0.045, 1.02, 0.98), Vector3(0.09, 0.09, 0.09), 0.03)
		var l := OmniLight3D.new()
		l.position = Vector3(x * 1.6, 1.25, z - 0.2)
		l.light_color = m.emission
		l.omni_range = 14
		l.omni_attenuation = 0.9
		l.light_energy = 0
		l.light_volumetric_fog_energy = 0.42
		l.light_specular = 0.5
		visual.add_child(l)
		bar_lights.append(l)
	k.commit(visual, "lightbar")
	for sx: float in [-1.0, 1.0]:
		var l := Label3D.new()
		l.text = "POLICE"
		l.font = load("res://assets/fonts/Overpass.ttf")
		l.font_size = 96
		l.pixel_size = 0.09 / 72.0
		l.modulate = Color(0.05, 0.09, 0.28)
		l.outline_size = 0
		l.shaded = true
		l.double_sided = false
		l.alpha_cut = Label3D.ALPHA_CUT_OPAQUE_PREPASS
		l.visibility_range_end = 40
		l.position = Vector3(sx * 0.308, 0.47, 0.75)
		l.rotation.y = PI * 0.5 * sx
		visual.add_child(l)


func engine_sort() -> String:
	return spec.engine


func make_wipers() -> void:
	pass


func make_spray() -> void:
	if not wet_spray.is_empty():
		return
	var g := Weather.smoke(20, 0.7, 0.7, Color(0.75, 0.82, 0.92, 0.18), 2.4, 32.0, Vector3(0, -3.0, 0))
	g.position = Vector3(0, 0.10, float(d.axles[1]) + 0.2)
	g.emitting = false
	g.local_coords = false
	add_child(g)
	wet_spray.append(g)


# ---------------------------------------------------------------- riding

static func of(v: Variant) -> bool:
	return is_instance_valid(v) and v is Bike


## How much the tyres hold: rain takes some, paint and metal covers take a lot more in the wet.
func hold_now() -> float:
	var wet_ := Weather.wet
	return float(spec.grip) * lerpf(1.02, 0.84, wet_) * lerpf(1.0, lerpf(0.82, 0.46, wet_), slick)


## Painted lines, crossings and the iron covers, from where they are drawn on every tile of road.
static func slick_at(p: Vector3) -> float:
	if p.y > 0.4 or p.y < -1.0:
		return 0.0
	var x := absf(p.x - City.avenue_x(p.x))
	var z := absf(p.z - City.street_z(p.z))
	if x > 13.0 and z > 13.0 or x > 6.0 and z > 6.0:
		return 0.0
	if x < 0.20 and z > 11.0 or z < 0.20 and x > 11.0:
		return 1.0
	for q: Vector2 in [Vector2(x, z), Vector2(z, x)]:
		if q.x < 5.7 and q.y > 10.3 and q.y < 10.9:
			return 1.0
		if q.x < 5.7 and q.y > 6.7 and q.y < 9.7: # the bars of a crossing
			var o := p.x - City.avenue_x(p.x) if q.x == x else p.z - City.street_z(p.z)
			if fposmod(o + 5.4, 1.02) < 0.52:
				return 1.0
	for m: Vector2 in COVERS:
		var at := Vector2(p.x - City.PX * roundf((p.x - m.x) / City.PX), p.z - City.PZ * roundf((p.z - m.y) / City.PZ))
		if at.distance_squared_to(m) < 0.16:
			return 1.0
	return 0.0
const COVERS := [Vector2(-30, 41.6), Vector2(14, 38.4), Vector2(66.5, 12)]


func lock() -> float:
	return minf(0.60, atan(absf(d.axles[1] - d.axles[0]) * 9.8 * hold_now() / maxf(speed * speed, 1.0)) + 0.05)


# ---------------------------------------------------------------- what it carries, and what carries it

var aboard: Vehicle                        # the truck or van it stands in
var stood := Transform3D.IDENTITY          # where in there
var rolled := 1.0                          # on its way in
var rolled_from := Transform3D.IDENTITY


func burden() -> Npc:
	if Game.world == null:
		return null
	for n in Game.world.crowd.npcs:
		if is_instance_valid(n) and n.lies_in == self:
			return n
	return null


## Whoever lies across it lands in the road.
func shed() -> void:
	var n := burden()
	if n == null:
		return
	n.lies_in = null
	n.lies_at = ""
	n.hold(false)
	n.human.release(linear_velocity * 0.6 + Vector3.UP)
	n.global_position = global_position


## The truck or van behind which it stands, when there is room in that for it.
static func room_in(v: Vehicle, b: Bike) -> bool:
	if v is Bike or v == b or not (v.d.has("bed") or v.d.has("hold")) or v.d.get("lid", false) and not v.d.has("bed"):
		return false
	var where := "bed" if v.d.has("bed") else "back"
	var q := Haul.box_of(v, where)
	if q[3] - q[2] < float(b.d.length) - 0.55 or (where == "back" and q[4] < 1.05) or q[0] < 0.42:
		return false
	return _slot(v, b, q) != Vector3.INF


static func _slot(v: Vehicle, b: Bike, q: Array[float]) -> Vector3:
	var there: Array = Game.world.traffic.cars.filter(func(o: Variant) -> bool: return is_instance_valid(o) and o is Bike and o.aboard == v and o != b)
	var n: int = 2 if q[0] > 0.72 else 1
	var long: float = q[3] - q[2]
	var rows := maxi(1, int((long + 0.3) / 2.25))
	for r in rows:
		for i in n:
			var at := Vector3((i - (n - 1) * 0.5) * 0.82, q[1] + 0.02, minf(q[2] + float(b.d.length) * 0.5 + 0.05 + r * 2.25, q[3] + 0.35 - float(b.d.length) * 0.5))
			if not there.any(func(o: Bike) -> bool: return o.stood.origin.distance_to(at) < 0.6):
				return at
	return Vector3.INF


func truck_ahead() -> Vehicle:
	for v: Variant in Game.world.traffic.cars:
		if not is_instance_valid(v) or v == self or v is Bike or v.driver or v.linear_velocity.length() > 0.5 or v.global_position.distance_squared_to(global_position) > 80.0 or not Haul.same_floor(v.global_position, global_position):
			continue
		var l: Vector3 = v.to_local(global_position)
		if absf(l.x) < 1.3 and l.z > float(v.d.length) * 0.5 - 0.3 and l.z < float(v.d.length) * 0.5 + 2.8 and room_in(v, self):
			return v
	return null


func roll_in(v: Vehicle) -> void:
	shed()
	if not v.d.has("bed"):
		for q: String in v.visual.doors().names(["trunk", "hatch", "gate", "roll"]):
			Game.world.player.haul.open_part(v, q, true)
			break
	stood = Transform3D(Basis.IDENTITY, _slot(v, self, Haul.box_of(v, "bed" if v.d.has("bed") else "back")))
	aboard = v
	rolled = 0.0
	rolled_from = v.global_transform.affine_inverse() * global_transform
	hitched = true
	engine_on = false
	lights_on = false
	collision_layer = 0
	collision_mask = 0
	freeze_mode = RigidBody3D.FREEZE_MODE_KINEMATIC
	freeze = true
	Sfx.at("clank", global_position, -8.0, 0.6, 5.0)


## Out again, behind the truck. At its side when that is for the save.
func roll_out(beside := false) -> void:
	var v := aboard
	aboard = null
	hitched = false
	collision_layer = 2
	collision_mask = 1 | 2 | 16
	freeze_mode = RigidBody3D.FREEZE_MODE_STATIC
	freeze = false
	idle_frames = 0
	if is_instance_valid(v):
		var at := Vector3(0, 0.06, float(v.d.length) * 0.5 + float(d.length) * 0.5 + 0.25)
		if beside:
			at = Vector3(float(v.d.half_width) + 0.7, 0.06, stood.origin.z * 0.5)
		var t := v.global_transform * Transform3D(Basis.IDENTITY, at)
		global_transform = Transform3D(Basis(Vector3.UP, v.global_rotation.y), t.origin)
	linear_velocity = Vector3.ZERO
	angular_velocity = Vector3.ZERO
	last_v = Vector3.ZERO
	reset_physics_interpolation()
	Sfx.at("clank", global_position, -8.0, 0.7, 5.0)


## On the screen of somebody who doesn't work it out: the lean and the lift are told, the rest follows.
func show_as(dt: float) -> void:
	spin_f = fmod(spin_f + speed / float(d.wheel_radius) * dt, TAU)
	spin_b = fmod(spin_b + speed / float(d.wheel_radius) * dt, TAU)
	bar = steer_now
	_pose_bike()
	_fx(dt, engine_on and hp > 0.0)


func _physics_process(dt: float) -> void:
	if ghost:
		Share.here().steer(self, dt)
		return
	if aboard != null:
		if not is_instance_valid(aboard):
			roll_out()
			return
		rolled = minf(1.0, rolled + dt / 1.1)
		var t := stood
		if rolled < 1.0: # up a plank, then along the floor
			t = rolled_from.interpolate_with(stood, smoothstep(0.0, 1.0, rolled))
			t.origin.y = lerpf(rolled_from.origin.y, stood.origin.y, smoothstep(0.1, 0.6, rolled)) + sin(rolled * PI) * 0.06
		var on := aboard.global_transform
		if not aboard.freeze: # where the truck will be once this tick is over
			var w := aboard.angular_velocity
			on.basis = (Basis(w.normalized(), w.length() * dt) * on.basis).orthonormalized() if w.length() > 0.001 else on.basis
			on.origin += aboard.linear_velocity * dt
		global_transform = on * t
		last_v = Vector3.ZERO
		idle_frames = 99
		_pose_bike()
		return
	hit_cd -= dt
	weight = 1.0 if (driver != null or ai != null) and burden() != null else 0.0
	clock += dt
	var xf := global_transform
	var fwd := -xf.basis.z
	var v := linear_velocity
	speed = v.dot(fwd)
	var on := engine_on and hp > 0 and not fallen
	if driver == null and ai == null and not walked and v.length_squared() < 0.03 and angular_velocity.length_squared() < 0.03:
		idle_frames += 1
		if (idle_frames > 60 or idle_frames > 8 and global_position.distance_squared_to(Game.player_pos()) > 40000.0) and not freeze:
			freeze_mode = RigidBody3D.FREEZE_MODE_STATIC
			freeze = true
	else:
		idle_frames = 0
	if not freeze and driver == null and ai == null and not hitched and v.y < -3.0 and global_position.y < -1.0 and global_position.y > -20.0 and not Harbor.wet(global_position) and not Under.holds(global_position):
		linear_velocity = Vector3.ZERO
		angular_velocity = Vector3.ZERO
		global_position.y = 0.05
		reset_physics_interpolation()
		freeze_mode = RigidBody3D.FREEZE_MODE_STATIC
		freeze = true
	if is_player and Under.below(global_position):
		Under.me.ride(self)
	if freeze and not hitched and (driver != null or ai != null) and global_position.distance_squared_to(Game.player_pos()) < 24000.0:
		freeze = false
	if freeze and alarm <= 0.0 and clock > 1.0 and riders.is_empty():
		return
	if not freeze and not fallen:
		_ride(dt, xf, v, on)
	elif fallen and not freeze:
		_lie(dt, v)
	var dv := (v - last_v).length()
	if get_contact_count() > 0 and dv > 1.4 and hit_cd < 0:
		_impact(dv, (last_v - v).normalized())
	if is_player:
		_dim_beams(dt)
		_wake_ahead()
	if coasting and v.length() < 1.5:
		coasting = false
	last_v = linear_velocity
	_gearbox(dt, on)
	_pose_bike()
	_fx(dt, on)


func _ride(dt: float, xf: Transform3D, v: Vector3, on: bool) -> void:
	var ss := get_world_3d().direct_space_state
	var ground := 0
	var hits: Array[Vector3] = []
	var normal := Vector3.ZERO
	var r: float = d.wheel_radius
	for i in 2:
		var w: Dictionary = wheels[i]
		var o := xf * (w.p as Vector3)
		var q := PhysicsRayQueryParameters3D.create(o + Vector3.UP * 0.25, o - Vector3.UP * (r + 0.42), 1)
		q.exclude = [get_rid()]
		var h := ss.intersect_ray(q)
		w.on = not h.is_empty()
		var comp := 0.0
		if w.on and h.normal.y > 0.35:
			comp = 0.30 - (o.y - h.position.y - r)
			hits.append(h.position)
			normal += h.normal
			if comp > 0.0:
				ground += 1
				var pv := v + angular_velocity.cross(o - xf * center_of_mass)
				var n := maxf(0.0, mass * 9.8 * 0.5 / 0.14 * minf(comp, 0.34) - mass * 4.6 * pv.y)
				apply_force(Vector3.UP * minf(n, mass * 60.0), o - xf.origin)
		w.c = clampf(comp, 0.0, 0.3)
		susp_vis[i] = lerpf(susp_vis[i], clampf(comp - 0.14, -0.10, 0.10), 0.4)
	var held := ground > 0
	airborne = 0.0 if held else airborne + dt
	slick_t -= dt
	if slick_t <= 0.0:
		slick_t = 0.03
		slick = maxf(slick_at(xf * Vector3(0, 0, d.axles[0])), slick_at(xf * Vector3(0, 0, d.axles[1]))) if held and global_position.distance_squared_to(Game.player_pos()) < 2500.0 else 0.0
	var fwd := -xf.basis.z
	var side := xf.basis.x
	var flat := Vector3(fwd.x, 0, fwd.z).normalized()
	var mu := hold_now()
	var sp := absf(speed)
	rev = false
	slip = 0.0
	# ---- power and brakes
	var a := 0.0
	if on and throttle > 0.01:
		a += throttle * float(spec.push) * (1.25 if is_police else 1.0) / mass * clampf(1.0 - sp / float(spec.top), 0.0, 1.0)
		if speed < 0.0:
			a += 4.0
	if on and brake > 0.01 and speed < 0.8 and throttle < 0.01: # feet on the ground, pushing back
		a -= brake * 3.0 * clampf(1.0 + speed / 1.6, 0.0, 1.0)
		rev = true
	var hard := maxf(brake if not rev else 0.0, 0.55 * float(handbrake))
	if rev and throttle > 0.01:
		hard = throttle
	var stop := hard * 10.5
	if driver == null and ai == null and not walked:
		stop = maxf(stop, 1.6 if coasting else 5.0)
	elif throttle < 0.01 and not rev:
		stop += 0.7 if sp > 1.6 else 2.6 # feet down
	var want := clampf(a, -mu * 9.8, mu * 9.8 * (1.0 + 0.25 * float(is_player)))
	var brk := minf(stop, mu * 9.8 * 0.95)
	# ---- steering: the wheel sets a turn, the turn sets the lean, and the lean turns it
	var wb := absf(float(d.axles[1]) - float(d.axles[0]))
	var out := handbrake and absf(steer) > 0.15 and sp > 5.0
	slide = move_toward(slide, 1.0 if out else 0.0, dt * (4.5 if out else 2.6))
	var ang := steer * lock() * (1.0 - 0.45 * weight) * (1.0 - 0.75 * lift)
	bar = lerpf(bar, ang if sp < 5.0 else ang * 0.6 - lean * 0.10 * clampf(sp / 20.0, 0.0, 1.0), 1.0 - exp(-dt * 12.0))
	steer_now = bar
	var most := mu * 9.8 * 0.92
	var turn := clampf(speed * tan(ang) / wb, -most / maxf(sp, 1.0), most / maxf(sp, 1.0))
	var tip := atan(sp * turn / 9.8) # at rest it stands on a foot
	if weight > 0.0 and sp > 2.0: # what hangs over the back pulls at it
		tip += sin(clock * 1.9) * 0.05 * weight
	lean = lerpf(lean, tip, 1.0 - exp(-dt * float(spec.turn) * (1.0 - 0.35 * weight)))
	var real := turn if sp < 3.0 else lerpf(turn, 9.8 * tan(lean) / maxf(sp, 1.0), smoothstep(3.0, 7.0, sp))
	yaw_rate = real if speed >= -0.1 or sp < 3.0 else turn
	var vl := v.dot(side)
	if held:
		var up := normal.normalized() if normal != Vector3.ZERO else Vector3.UP
		var along := (flat - up * flat.dot(up)).normalized()
		var across := along.cross(up)
		var f := along * want
		if sp > 0.05:
			f -= along * signf(speed) * minf(brk, sp / dt)
		# sideways: the tyres stop it, up to what they hold; with the back locked they hold less, and it slides on
		var keep_ := mu * 9.8 * lerpf(1.25, 0.62, slide)
		f -= across * clampf(vl / dt, -keep_, keep_)
		if up.y > 0.8:
			f += Vector3.UP * (9.8 - 9.8 * up.y * up.y) * (0.0 if sp < 0.4 and want == 0.0 else 0.0)
		apply_central_force(f * mass)
		if sp < 0.6 and absf(want) < 0.1 and hard > 0.0 or (driver == null and ai == null and not walked and sp < 0.5): # standing on a slope
			apply_central_force((along * along.y * 9.8) * mass)
		if absf(vl) > 1.2 or slide > 0.4:
			slip = clampf(maxf(absf(vl) - 0.8, slide * 2.0) / 4.0, 0.2, 1.0)
	apply_central_force(-v * v.length() * 0.42 * (mass / 1600.0) * 1.9)
	# ---- what the front wheel does
	var up_front := is_player and Input.is_action_pressed("sprint") and throttle > 0.5 and sp > 1.5 and sp < 26.0 and held and Game.playing() and weight < 0.5
	lift = move_toward(lift, 1.0 if up_front else 0.0, dt * (1.9 if up_front else 2.8))
	# ---- grip runs out
	var risk := 0.0
	if held and sp > 5.0 and (is_player or slick > 0.0):
		if slick > 0.0 and Weather.wet > 0.25:
			risk = maxf(0.0, hard - 0.55) * 14.0 + maxf(0.0, absf(lean) - 0.42) * 16.0 + slide * 7.0
		risk += maxf(0.0, hard - 0.8) * maxf(0.0, absf(lean) - 0.40) * 14.0 * (0.4 + Weather.wet) # grabbing the brake leaned over
		if slide > 0.0:
			risk += maxf(0.0, absf(vl) / maxf(sp, 1.0) - 0.80) * 9.0
	if ai != null:
		risk = 0.0
	lose = clampf(lose + (risk if risk > 0.0 else -3.0) * dt, 0.0, 2.0)
	if lose > 1.0:
		go_down(signf(lean) if absf(lean) > 0.05 else (1.0 if randf() < 0.5 else -1.0))
		return
	# ---- it stands up by itself, and follows the ground
	var up_want := Vector3.UP
	if hits.size() == 2:
		var line := (hits[0] - hits[1]).normalized()
		up_want = line.cross(Vector3.UP).normalized().cross(line).normalized() # along the ground, and never sideways: a nudge must not stay
		if up_want.y < 0.0:
			up_want = -up_want
		if up_want.y < 0.62:
			up_want = Vector3.UP
	elif not held:
		up_want = xf.basis.y.lerp(Vector3.UP, 0.05).normalized()
	var target := Vector3(up_want.x, up_want.y, up_want.z)
	var err := xf.basis.y.cross(target)
	var step := real if held else yaw_rate * 0.6
	if slide > 0.0 and held:
		step += steer * slide * 1.5 * clampf(1.0 - absf(vl) / maxf(sp, 1.0) * 1.3, 0.0, 1.0)
	angular_velocity = err * 9.0 + Vector3.UP * step
	foot = move_toward(foot, 1.0 if sp < 1.1 and held else 0.0, dt * 4.0)
	if driver == null and ai == null and not walked and not hitched: # nobody on it: it stays up for a moment, then lies down
		alone = alone + dt if sp > 1.5 else 0.0
		if alone > 0.9:
			go_down(1.0 if randf() < 0.5 else -1.0)
	else:
		alone = 0.0
	spin_f += speed / r * dt * (1.0 - lift)
	spin_b += (speed if not (handbrake and sp > 2.0) else 0.0) / r * dt


## On its side: sparks, noise, and friction does the rest.
func _lie(dt: float, v: Vector3) -> void:
	var sp := v.length()
	slip = clampf(sp / 9.0, 0.0, 0.8)
	lift = move_toward(lift, 0.0, dt * 4.0)
	lean = move_toward(lean, 0.0, dt * 5.0)
	engine_on = false
	throttle = 0.0
	if sp > 0.3 and get_contact_count() > 0:
		apply_central_force(-v.normalized() * mass * 4.2)
	if global_basis.y.y > 0.30 and tipped < 1.5: # all the way over, whatever it leans on
		tipped += dt
		angular_velocity = angular_velocity.lerp(global_basis.z * fall_way * 3.6 + Vector3.UP * angular_velocity.y, 0.35)
	elif upside_down():
		apply_torque(-global_basis.z * mass * 3.0)
	if clock > sunk and sp > 2.5:
		sunk = clock + 0.16
		Arms.puff(global_position + Vector3.UP * 0.1, Vector3.UP)


func upside_down() -> bool:
	return global_basis.y.y < -0.35


var tipped := 0.0
var fall_way := 1.0
## Over it goes, to the left (1) or the right (-1). Whoever sits on it comes off.
func go_down(way: float, before := Vector3.INF) -> void:
	if fallen:
		return
	fallen = true
	tipped = 0.0
	fall_way = way
	center_of_mass = Vector3(-way * 0.22, 0.75, 0) # or it would roll back onto its wheels like a toy
	lose = 0.0
	slide = 0.0
	lift = 0.0
	var v := linear_velocity if before == Vector3.INF else before # what it did before it hit something
	wake()
	(physics_material_override as PhysicsMaterial).friction = 0.45
	_off(v)
	var turn := lean
	lean = 0.0
	global_transform = global_transform.rotated_local(Vector3.BACK, turn)
	angular_velocity = global_basis.z * way * 3.4
	Sfx.at(Sfx.rand("crash", 4), global_position, -9.0, 1.35, 7.0)
	Sfx.at("skid", global_position, -10.0, 1.2, 6.0)
	hp = maxf(5.0, hp - 3.0)
	visual.dent(Vector3(way * -0.15, 0.7, -0.2), 0.06)


## Everybody who sits on it is thrown.
func _off(v: Vector3) -> void:
	shed()
	for e: Array in riders.duplicate():
		var n: Node = e[0]
		while n and not (n is Npc or n is Player):
			n = n.get_parent()
		if n is Npc and is_instance_valid(n):
			n.come_off(self, v)
	thrown.emit(v)


## Stood up again, on the spot, by whoever takes hold of it.
func pick_up() -> void:
	var f := -global_basis.z
	f.y = 0.0
	if f.length() < 0.2:
		f = global_basis.x
	fallen = false
	center_of_mass = Vector3(0, 0.45, 0)
	(physics_material_override as PhysicsMaterial).friction = 0.12
	freeze = false
	global_transform = Transform3D(Basis.looking_at(f.normalized()), global_position + Vector3.UP * 0.08)
	linear_velocity = Vector3.ZERO
	angular_velocity = Vector3.ZERO
	last_v = Vector3.ZERO
	lean = 0.0
	foot = 1.0
	alone = 0.0
	idle_frames = 0
	reset_physics_interpolation()
	Sfx.at("clank", global_position, -10.0, 0.7, 5.0)


func _set_upright(_xf: Transform3D) -> void:
	pass


## Leaning, the bars, the front coming up, and the people on it.
func _pose_bike() -> void:
	var bv := visual as BikeVisual
	var stand := 0.0
	if not fallen:
		stand = 0.13 if driver == null and ai == null and riders.is_empty() and not hitched and not walked and absf(speed) < 1.0 else 0.05 * foot * float(not riders.is_empty())
	var rz := float(d.axles[1])
	var tilt := lean + stand
	var up := lift * LIFT
	var drop: float = (susp_vis[0] + susp_vis[1]) * 0.5 if not fallen else 0.0
	var t := Transform3D(Basis(Vector3.BACK, tilt), Vector3(0, drop * 0.4, 0))
	if up > 0.001:
		t = Transform3D(Basis.IDENTITY, Vector3(0, 0, rz)) * Transform3D(Basis(Vector3.RIGHT, up), Vector3.ZERO) * Transform3D(Basis.IDENTITY, Vector3(0, 0, -rz)) * t
	bv.transform = t
	bv.front.rotation.y = bar if not fallen else 0.35
	bv.spins[0].rotation.x = -spin_f
	bv.spins[1].rotation.x = -spin_b
	for e: Array in riders.duplicate():
		if not is_instance_valid(e[0]):
			riders.erase(e)
			continue
		_seat(e[0], e[1])


## Puts somebody on the saddle (0) or behind (1), feet on the pegs, hands on the bars or round the one in front.
func take_on(h: Human, seat: int) -> void:
	drop_rider(h)
	h.play("sit", 0.6, 0.0)
	h.ap.advance(0.0)
	h.pose.sit = 1.0
	h.rotation = Vector3.ZERO
	riders.append([h, seat])
	_seat(h, seat)


func drop_rider(h: Human) -> void:
	riders.assign(riders.filter(func(e: Array) -> bool: return is_instance_valid(e[0]) and e[0] != h))
	h.pose.pegs.clear()


func rider(seat: int) -> Human:
	for e: Array in riders:
		if e[1] == seat and is_instance_valid(e[0]):
			return e[0]
	return null


func _seat(h: Human, seat: int) -> void:
	var bv := visual as BikeVisual
	var at: Array = d.driver if seat == 0 else d.pillion
	var stoop: float = spec.stoop if seat == 0 else spec.stoop * 0.4 + 0.10
	var fast := smoothstep(12.0, 32.0, absf(speed))
	h.pose.sit = 1.0
	h.pose.lean = Vector3(stoop + fast * 0.22 - lift * 0.15, 0, -lean * 0.12)
	h.pose.head_look = Vector2(-stoop * 0.75 - fast * 0.15, bar * 0.6)
	var hip := h.pelvis_at()
	var seated := Vector3(at[0], float(at[1]) + 0.075, float(at[2])) - hip
	h.transform = bv.transform * Transform3D(Basis.IDENTITY, seated)
	for s: String in ["L", "R"]:
		var o := 1.0 if s == "R" else -1.0
		if seat == 0:
			if not h.busy_hand(s):
				var g := bv.grip(o)
				var turn := bar
				h.arm(s, g - seated + Vector3(-o * 0.005, 0.035, 0.085).rotated(Vector3.UP, turn), 1.0, {"fist": 0.92, "dir": Vector3(-o * 0.10, -0.22, -1.0).rotated(Vector3.UP, turn), "palm": Vector3(0, -1.0, 0.15), "pole": Vector3(o * 0.7, -0.75, 0.35)})
		elif not h.busy_hand(s):
			var front: Array = d.driver
			h.arm(s, Vector3(o * 0.17, float(front[1]) + 0.24, float(front[2]) - 0.10) - seated, 1.0, {"fist": 0.45, "dir": Vector3(-o * 0.9, 0, -0.6), "palm": Vector3(-o * 0.3, 0, 1.0), "pole": Vector3(o * 0.9, -0.6, 0.3)})
		var p := bv.peg(o, seat == 1) + Vector3(0, 0.10, 0.05)
		if seat == 0 and foot > 0.01 and s == "L" and not fallen: # down on the street, whatever the bike does
			var down := bv.transform.affine_inverse() * Vector3(-0.36, 0.09, float(at[2]) - 0.12)
			p = p.lerp(down, smoothstep(0.0, 1.0, foot))
		h.pose.pegs[s] = Vector3(-(p.x - seated.x), p.y - seated.y, -(p.z - seated.z))


# ---------------------------------------------------------------- blows

func _impact(dv: float, dir: Vector3) -> void:
	hit_cd = 0.18
	var lp := to_local(global_position + dir * 10.0)
	var f := clampf((dv - 1.2) / 11.0, 0.0, 1.0)
	if f <= 0.02:
		return
	visual.dent(Vector3(clampf(lp.x, -0.2, 0.2), 0.7, clampf(lp.z, -0.6, 0.6)), f * 0.2)
	hp -= f * 21.0 * float(spec.hurt)
	crashed.emit(dv)
	if Game.world and Game.world.player:
		Game.world.player.haul.jolted(self, dv)
	Sfx.at(Sfx.rand("crash", 4), global_position, lerpf(-16.0, 0.0, f), lerpf(1.4, 1.05, f), 9.0)
	if alarm <= 0 and has_alarm and driver == null:
		start_alarm()
	if hp < 35 and smoke == null:
		smoke = Weather.smoke(22, 2.6, 1.0, Color(0.16, 0.17, 0.18, 0.42), 1.4)
		smoke.position = Vector3(0, 0.5, 0)
		add_child(smoke)
	for n in get_colliding_bodies():
		if n is Vehicle and is_player:
			Game.car_rammed(n, dv)
	var hard := absf(dir.y) < 0.75 and dv > FALL_HIT
	if not fallen and (hard or (driver == null and ai == null and dv > 1.8 and absf(lp.x) > absf(lp.z))):
		go_down(-signf(lp.x) if absf(lp.x) > 0.1 else (1.0 if randf() < 0.5 else -1.0), last_v)


func vandalize(at: Vector3, dir: Vector3, bar_: bool, heavy: bool) -> void:
	var b: Array = (BAR if bar_ else FISTS)[int(heavy)]
	hp = maxf(minf(hp, 8.0), hp - float(b[2]))
	visual.dent(to_local(at), b[1])
	Sfx.at(Sfx.rand("crash", 4), at, (-12.0 if bar_ else -20.0) + (3.0 if heavy else 0.0), 1.5)
	if lamp_ok[0] and (bar_ or heavy) and to_local(at).z < -0.6:
		lamp_ok[0] = false
		Sfx.at("glass_0", at, -5.0, 1.4)
	if not hitched and not fallen and heavy and driver == null:
		var l := to_local(global_position + dir)
		go_down(-signf(l.x) if absf(l.x) > 0.05 else 1.0)
	bump_alarm()
	if stolen or is_player or has_meta("mine"):
		return
	Game.crime(float(b[3]) * (2.5 if is_police else 1.0), at)
	if ai is TrafficDriver:
		ai.hit_by_player(4.0)
	elif driver == null and not is_police and not has_meta("told"):
		set_meta("told", true)
		Game.world.crowd.owner_alerted(self)


func rock(_far := 0.014) -> void:
	pass


func honk(_t := 0.5) -> void:
	Sfx.at("horn", global_position, -9.0, 1.75 if mass < 130.0 else 1.35, 7.0)


func door_pos(sx := -1.0) -> Vector3:
	return global_transform * Vector3(sx * 0.62, 0, float(d.driver[2])) if not fallen else global_position + (Vector3(global_basis.y.x, 0, global_basis.y.z).normalized() * 0.75 * (1.0 if sx < 0.0 else -1.0))


func hold() -> void:
	super.hold()
	handbrake = false


func _fx(dt: float, on: bool) -> void:
	var fl := 0.0
	if alarm > 0:
		alarm -= dt
		fl = 1.0 if fmod(clock, 0.8) < 0.4 else 0.0
		if alarm <= 0 and snd.has("alarm"):
			snd.alarm.queue_free()
			snd.erase("alarm")
	var lit := (lights_on or fl > 0) and not (fallen and hp < 20.0)
	visual.set_lights(lit, 1.0 if brake > 0.1 and not rev else 0.0, maxf(fl, blink))
	var h := head_lights[0]
	h.visible = lit and lamp_ok[0]
	h.light_energy = (34.0 * near_dim if is_player else 14.0) if lights_on else 7.0
	tail_light.light_energy = (0.4 if lit else 0.0) + (1.6 if brake > 0.1 and on else 0.0)
	if is_police:
		var ph := fmod(clock * 2.3, 1.0)
		for i in 2:
			var a := 1.0 if police_lights and ((ph < 0.5) == (i == 0)) and fmod(ph * 6.0, 1.0) < 0.72 else 0.0
			bar_mats[i].emission_energy_multiplier = a * 16.0 + 0.05
			bar_lights[i].light_energy = a * 6.0
			bar_lights[i].visible = police_lights
	if on or not snd.is_empty():
		_sound(on)
	if is_player or is_police:
		visual.look("speed", clampf(absf(speed) * 2.237 / 120.0, 0, 1))
		visual.look("rpm", rpm)
	for g in wet_spray:
		g.emitting = Weather.wet > 0.3 and global_position.y > -1.0 and (absf(speed) > 5.5 or slip > 0.4) and not fallen
		g.amount_ratio = clampf(absf(speed) / 22.0 + slip * 0.4, 0.1, 1.0)


# ---------------------------------------------------------------- taken apart

const STRIP := [["tank", "tank", "fender"], ["saddle", "saddle", "seats"], ["exhaust", "exhaust", "exhaust"], ["fender_b", "tail", "fender"], ["lamp", "tail light", "lamp"], ["extra", "box", "bumper"], ["fairing", "fairing", "fender"]]
## What comes off it, in the form CrimeChop works with. The engine last, once the tank and the pipes are out of the way.
func strip_list() -> Array:
	visual.doors()
	var out := []
	for i in 2:
		out.append({"name": ["front wheel", "rear wheel"][i], "wheel": i, "kind": "wheel", "at": Vector3(0.75, 0, d.axles[i]), "off": false})
	for q: Array in STRIP:
		if not visual.doors().bits.has(q[0]):
			continue
		var b: Array = d.bits[q[0]]
		var z := (float(b[0][2]) + float(b[1][2])) * 0.5
		out.append({"name": q[1] if q[0] != "extra" else str(spec.get("extra", "box")), "bit": q[0], "kind": q[2], "at": Vector3(-0.8 if q[0] in ["tank", "saddle"] else 0.8, 0, z), "off": false})
	out.append({"name": "handlebars", "kind": "steering", "at": Vector3(-0.8, 0, float(d.steering[2])), "off": false})
	out.append({"name": "engine", "bit": "engine", "kind": "engine", "after": "exhaust", "at": Vector3(0.8, 0, 0), "off": false})
	return out
