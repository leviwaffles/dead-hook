class_name Vehicle extends RigidBody3D
## Raycast-suspension car. Weighty body roll, a friction circle per tyre that lets go on wet asphalt, impact damage, lamps and sound.
signal crashed(force: float)
var spec: Dictionary = CarSpecs.ALL.sedan; var lamp_ok := [true, true] # see CarSpecs for weights and engines
var color := Color.GRAY; var kind := "sedan"; var visual: CarVisual; var d: Dictionary
var throttle := 0.; var brake := 0.; var steer := 0.; var handbrake := false; var engine_on := false; var lights_on := false
var steer_now := 0.; var rpm := .12; var speed := 0.; var slip := 0.; var hp := 100.; var wheels := []; var driver: Node = null; var ai: Node = null; var is_player := false; var is_police := false; var hush := false; var police_lights := false
var wears := 0; var opts := {}; var plate := 0; var body_kit := "" # plate: which set of plates is on it; body_kit: marked, unmarked or ram
static var stoppers := true # off only to compare in tests
var locked := true; var has_alarm := false; var alarm := 0.; var owner_npc: Node = null; var stolen := false; var target_car := false; var wet_spray: Array[GPUParticles3D] = []; var smoke: GPUParticles3D
var head_lights: Array[SpotLight3D] = []; var tail_light: OmniLight3D; var snd := {}; var last_v := Vector3.ZERO; var hit_cd := 0.; var bar_mats: Array[StandardMaterial3D] = []; var bar_lights: Array[OmniLight3D] = []; var wiper := 0.; var wiper_arms: Array[Node3D] = []; var clock := randf() * 10.; var upside := 0.; var active := true; var susp_vis := [0., 0., 0., 0.]; var gear := 1; var idle_frames := 0; var rev := false; var blink := 0.; var last_cam_v := Vector3.ZERO; var hitch: TowHitch; var hitched := false; var keep := false; var coasting := false # keep: the story needs this car, so it is never cleaned away

func setup(k: String, color: Color, seed_: int, opts := {}) -> void:
	Swing.beat()
	self.opts = opts; kind = k; self.color = color; spec = CarSpecs.of(k); visual = CarVisual.new(); visual.setup(k, color, seed_, opts.get("color2", Color(0, 0, 0, 0)), opts.get("age", -1.)); add_child(visual); d = visual.data; mass = spec.kg; collision_layer = 2; collision_mask = 1 | 2 | 16; contact_monitor = true; max_contacts_reported = 6; continuous_cd = true; can_sleep = false; linear_damp_mode = RigidBody3D.DAMP_MODE_REPLACE; linear_damp = .015; angular_damp = .35
	center_of_mass_mode = RigidBody3D.CENTER_OF_MASS_MODE_CUSTOM; center_of_mass = Vector3(0, d.wheel_radius + .10, -.05); var pm := PhysicsMaterial.new(); pm.friction = .28; pm.bounce = .12; physics_material_override = pm; var L: float = d.length; var hw: float = d.half_width
	inertia = Vector3(mass * (L * L + 1.8) / 12., mass * (L * L + 4. * hw * hw) / 12. * 1.05, mass * (4. * hw * hw + 1.8) / 9.)
	_shape(Vector3(hw * 1.96, d.belt - d.rock - .02, L - .05), Vector3(0, (d.belt + d.rock) * .5 + .05, 0)); var r0: float = d.roof[0] - .35; var r1: float = d.roof[1] + .25; _shape(Vector3(d.glass_half[1] * 2.1, d.height - d.belt, r1 - r0), Vector3(0, (d.height + d.belt) * .5, (r0 + r1) * .5))
	if d.has("cargo"): var g: Array = d.cargo; _shape(Vector3(g[2] * 2., g[4] - g[3], g[1] - g[0]), Vector3(0, (g[3] + g[4]) * .5, (g[0] + g[1]) * .5))
	elif d.dual > 0.: _shape(Vector3(hw * 2. + .30, .62, L * .5 - d.deck[0]), Vector3(0, d.rock + .52, (L * .5 + d.deck[0]) * .5))
	for i in 4: wheels.append({"p": Vector3((-1. if i % 2 == 0 else 1.) * (d.track if i < 2 else d.track2), d.wheel_radius + .16, d.axles[i / 2]), "c": 0., "spin": 0., "w": 0., "on": false})
	if k == "tow": hitch = TowHitch.new(); hitch.setup(self); add_child(hitch)
	_lamps(); if opts.get("police", false): _police_kit(str(opts.police)); if opts.get("taxi", false): _taxi_kit()

func _shape(s: Vector3, p: Vector3) -> void: var c := CollisionShape3D.new(); var b := BoxShape3D.new(); b.size = s; b.margin = .03; c.shape = b; c.position = p; add_child(c)

func _lamps() -> void:
	var h: Array = d.lamps.head
	for sx: float in [-1., 1.]: var l := SpotLight3D.new(); l.position = Vector3(sx * absf(h[-1][0]) * .92, h[0][1], h[0][2] - .12); l.rotation.x = -.055; l.rotation.y = sx * -.03; l.spot_range = 34; l.spot_angle = 27; l.spot_angle_attenuation = 1.1; l.light_color = Color(1, .87, .66); l.light_energy = 14; l.shadow_enabled = false; l.light_volumetric_fog_energy = .55; l.visible = false; l.distance_fade_enabled = true; l.distance_fade_begin = 75; l.distance_fade_length = 15; add_child(l); head_lights.append(l)
	tail_light = OmniLight3D.new(); tail_light.position = Vector3(0, d.lamps.tail[0][1], d.length * .5 + .45); tail_light.light_color = Color(1, .05, .02); tail_light.omni_range = 5.; tail_light.light_energy = 0.; tail_light.light_volumetric_fog_energy = .5; tail_light.distance_fade_enabled = true; tail_light.distance_fade_begin = 50; add_child(tail_light)
func _police_kit(sort: String) -> void:
	is_police = true; body_kit = sort if sort in ["unmarked", "ram"] else "marked"
	if sort == "unmarked": _hidden_lights(); return
	if sort == "ram": _push_bumper()
	var k := Kit.new(); var y: float = d.height; var z: float = (d.roof[0] + d.roof[1]) * .5 - .1; k.cbox(Mat.car("trim", ""), Vector3(0, y + .045, z), Vector3(1.24, .05, .30))
	for i in 2: var m := StandardMaterial3D.new(); m.albedo_color = Color(.55, .02, .02, .85) if i == 0 else Color(.02, .06, .6, .85); m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; m.emission_enabled = true; m.emission = Color(1, .03, .02) if i == 0 else Color(.05, .18, 1.); m.emission_energy_multiplier = 0; m.roughness = .1; bar_mats.append(m); k.cbox(m, Vector3(-.36 if i == 0 else .36, y + .125, z), Vector3(.50, .11, .25)); var l := OmniLight3D.new(); l.position = Vector3(-.75 if i == 0 else .75, y + .55, z); l.light_color = m.emission; l.omni_range = 19; l.omni_attenuation = .9; l.light_energy = 0; l.light_volumetric_fog_energy = .42; l.light_specular = .5; add_child(l); bar_lights.append(l)
	k.cbox(Mat.car("chrome", ""), Vector3(0, y + .12, z), Vector3(.18, .10, .22)); k.commit(self, "lightbar")
	for sx: float in [-1., 1.]: _decal_text("POLICE", Vector3(sx * (d.half_width + .012), (d.belt + d.rock) * .5 + .13, .42), sx, .20, Color(.05, .09, .28)); _decal_text("CITY OF NEW YORK", Vector3(sx * (d.half_width + .005), (d.belt + d.rock) * .5 - .10, .42), sx, .07, Color(.05, .09, .28))
## An unmarked car: a lamp on the dash and two behind the grille, dark until it matters.
func _hidden_lights() -> void:
	var w: Array = d.windshield
	for i in 2:
		var m := StandardMaterial3D.new(); m.albedo_color = Color(.12, .01, .01) if i == 0 else Color(.01, .02, .12); m.emission_enabled = true; m.emission = Color(1, .03, .02) if i == 0 else Color(.05, .18, 1.); m.emission_energy_multiplier = 0.; bar_mats.append(m); var k := Kit.new()
		k.rbox(m, Vector3(-.17 if i == 0 else .03, w[1] + .03, w[0] + .30), Vector3(.14, .07, .06), .012); k.rbox(m, Vector3(-.42 if i == 0 else .28, d.belt - .30, -d.length * .5 - .02), Vector3(.14, .05, .04), .01); k.commit(self, "dashlight%d" % i)
		var l := OmniLight3D.new(); l.position = Vector3(-.4 if i == 0 else .4, d.belt + .1, -d.length * .5 - .5); l.light_color = m.emission; l.omni_range = 13; l.light_energy = 0; l.light_volumetric_fog_energy = .4; l.light_specular = .5; add_child(l); bar_lights.append(l)
## The heavy truck: a steel pusher the width of the nose.
func _push_bumper() -> void:
	var k := Kit.new(); var st := Mat.surf("paintedMetal", 1.2, Color(.10, .105, .11), {"desat": .9, "grime": .6}); var hw: float = d.half_width; var z: float = -d.length * .5
	k.rbox(st, Vector3(-hw, .42, z - .26), Vector3(hw * 2., .34, .16), .025); k.rbox(st, Vector3(-hw + .1, .86, z - .22), Vector3(hw * 2. - .2, .14, .12), .02)
	for x: float in [-.75, -.25, .25, .75]: k.rbox(st, Vector3(x - .05, .40, z - .30), Vector3(.10, .86, .10), .02)
	for x: float in [-.5, .5]: k.rbox(st, Vector3(x - .08, .5, z - .2), Vector3(.16, .18, .5), .015)
	k.commit(self, "pusher")
func _decal_text(t: String, p: Vector3, sx: float, h: float, c: Color) -> void: var l := Label3D.new(); l.text = t; l.font = load("res://assets/fonts/Overpass.ttf"); l.font_size = 96; l.pixel_size = h / 72.; l.modulate = c; l.outline_size = 0; l.shaded = true; l.double_sided = false; l.position = p; l.rotation.y = PI * .5 * sx; l.alpha_cut = Label3D.ALPHA_CUT_OPAQUE_PREPASS; l.visibility_range_end = 40; add_child(l)
func _taxi_kit() -> void:
	var k := Kit.new(); var y: float = d.height + .03; var z: float = d.roof[0] + .45; k.cbox(Mat.emissive(Color(1, .72, .28), 2.4), Vector3(0, y + .10, z), Vector3(.62, .19, .22)); k.cbox(Mat.car("trim", ""), Vector3(0, y, z), Vector3(.68, .04, .28)); k.commit(self, "roofsign"); var l := Label3D.new(); l.text = "TAXI"; l.font = load("res://assets/fonts/Overpass.ttf"); l.font_size = 80; l.pixel_size = .0021; l.modulate = Color(.05, .04, .03); l.outline_size = 0; l.position = Vector3(0, y + .10, z - .114); l.rotation.y = PI; add_child(l); for sx: float in [-1., 1.]: _decal_text("METRO TAXI", Vector3(sx * (d.half_width + .012), (d.belt + d.rock) * .5 + .13, .2), sx, .13, Color(.04, .04, .04))

## Recorded engines: the speed each recording was made at, and what the engine idles and tops out at, in turns a minute.
const ENGINES := {"v8": {"at": [761., 1326., 3645.], "idle": 760., "top": 5200.}, "four": {"at": [1195., 1583., 3815.], "idle": 950., "top": 6200.}, "sport": {"at": [749., 1685., 2562.], "idle": 850., "top": 6000.}, "diesel": {"at": [822., 1355., 1992.], "idle": 700., "top": 2700.}, "moped": {"at": [1500., 3600., 6500.], "idle": 1500., "top": 8200.}, "single": {"at": [1250., 2800., 5600.], "idle": 1250., "top": 7600.}, "twin": {"at": [850., 1700., 3200.], "idle": 850., "top": 5000.}, "race": {"at": [1300., 4200., 8600.], "idle": 1250., "top": 12500.}}
const SORTS := {"four": ["compact", "econo", "mini", "hatch", "hothatch", "minitruck", "euro", "eurowagon", "turbo", "roadster", "midsize"], "sport": ["sports", "gt", "wedge", "sportsedan", "exec"], "diesel": ["boxtruck", "freight", "citybus", "flatbed", "garbage", "bus", "step", "ambulance", "dually"]}
func engine_sort() -> String:
	for s: String in SORTS: if kind in SORTS[s]: return s
	return "v8"
func audio_on() -> void:
	if snd.is_empty(): snd = {"idle": Sfx.loop3d("engine_%s_idle" % engine_sort(), self), "low": Sfx.loop3d("engine_%s_low" % engine_sort(), self), "high": Sfx.loop3d("engine_%s_high" % engine_sort(), self), "skid": Sfx.loop3d("skid", self), "road": Sfx.loop3d("wet_road", self)}
	if is_police and not snd.has("siren"): snd.siren = Sfx.loop3d("siren_wail", self, -80., 11., 160.); snd.yelp = Sfx.loop3d("siren_yelp", self, -80., 11., 160.)
func make_spray() -> void:
	if not wet_spray.is_empty(): return
	for i in 2: var g := Weather.smoke(30, .75, .95, Color(.75, .82, .92, .20), 2.6, 32., Vector3(0, -3., 0)); g.position = Vector3((-1. if i == 0 else 1.) * d.track, .12, d.axles[1] + .25); g.emitting = false; g.local_coords = false; add_child(g); wet_spray.append(g)

## Two wipers whose blades follow the curve of the glass. They sweep the same arcs the glass shader keeps clear.
const WIPER_AT := [-.30, .10]; const BLADE := 4; var wipe_t := 0.
func make_wipers() -> void:
	if not wiper_arms.is_empty(): return
	for i in 2: for n in BLADE + 1:
		var m := BoxMesh.new(); m.size = Vector3(.011, .008, 1.) if n < BLADE else Vector3(.010, .009, 1.); m.material = Mat.car("trim", ""); var mi := MeshInstance3D.new(); mi.mesh = m; mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(mi); wiper_arms.append(mi)
	_lay_wipers()
## A point on the outside of the windscreen; q is in the shader's wiper units, out is how far off the glass.
func _on_glass(q: Vector2, out := 0.) -> Vector3:
	var w: Array = d.windshield; var g: Array = d.glass_half; var a := clampf(q.x / .75, -.95, .95); var t := q.y / float(d.glass_v); var u := clampf(t, 0., 1.)
	return Vector3(a * (g[0] + (g[1] - g[0]) * pow(u, 1.12) + .016 * sin(PI * u)), w[1] + (w[3] - .035 - w[1]) * t + .035 * u * (1. - a * a) + .009 + out * .6, w[0] + (w[2] - w[0]) * t - .13 * (1. - a * a) * (1. - .5 * u) - .018 - out * .8)
func _lay_wipers() -> void:
	var a := PI * lerpf(.04, .72, wiper); var dir := Vector2(cos(a), sin(a))
	for i in wiper_arms.size() / (BLADE + 1):
		var o := Vector2(WIPER_AT[i], -.03); var at := i * (BLADE + 1)
		for n in BLADE: _stretch(wiper_arms[at + n], _on_glass(o + dir * (.13 + .45 * n / BLADE)), _on_glass(o + dir * (.13 + .45 * (n + 1) / BLADE)))
		_stretch(wiper_arms[at + BLADE], _on_glass(o, .012), _on_glass(o + dir * .36, .022))
func _stretch(n: Node3D, a: Vector3, b: Vector3) -> void: n.transform = Transform3D(Basis.looking_at(b - a, Vector3(0, .6, -.8)).scaled_local(Vector3(1, 1, a.distance_to(b) * 1.04)), (a + b) * .5)
## Sweeps while it rains, faster in a downpour, and parks when it is dry.
func _wipe(dt: float) -> float:
	if Weather.rain > .04 or fmod(wipe_t, TAU) > .12: wipe_t += dt * lerpf(2.4, 4.2, Weather.rain)
	else: wipe_t = 0.
	return .5 - .5 * cos(wipe_t)

## How far the front wheels turn at this speed.
func lock() -> float:
	return minf(.62, atan(absf(d.axles[1] - d.axles[0]) * 11. * spec.grip * lerpf(1., town(), .8) / maxf(speed * speed, 1.)) + .055)
## Extra hold for the player at street speeds, so a corner can be taken without leaving the lane. It fades out above 40 mph.
func town() -> float:
	return lerpf(maxf(1.04, 1.36 / maxf(spec.grip, .95)), 1.04, smoothstep(12., 27., absf(speed))) if is_player else 1.
func corner_grip() -> float:
	return lerpf(1., town(), clampf(absf(steer_now) * 7., 0., 1.)) # only while turning: it launches and stops as before

var mud := 1.; var frail := 1. # the derby's lent cars slide more, and the heavy ones break as well
var ghost := false # somebody else's PC works this one out: see Share
func _physics_process(dt: float) -> void:
	if ghost: Share.here().steer(self, dt); return
	hit_cd -= dt; clock += dt; var xf := global_transform; var fwd := -xf.basis.z; var v := linear_velocity; speed = v.dot(fwd); var on := engine_on and hp > 0
	if driver == null and ai == null and v.length_squared() < .02 and angular_velocity.length_squared() < .01:
		idle_frames += 1
		if (idle_frames > 90 or idle_frames > 8 and global_position.distance_squared_to(Game.player_pos()) > 40000.) and not freeze: freeze_mode = RigidBody3D.FREEZE_MODE_STATIC; freeze = true
	else: idle_frames = 0
	if not freeze and driver == null and ai == null and not hitched and v.y < -3. and global_position.y < -1. and global_position.y > -20. and not Harbor.wet(global_position): # the street under it went away with its block
		linear_velocity = Vector3.ZERO; angular_velocity = Vector3.ZERO; global_position.y = .05; reset_physics_interpolation(); freeze_mode = RigidBody3D.FREEZE_MODE_STATIC; freeze = true
	if not freeze and driver != null and global_position.y < -2.5 and global_position.y > -40. and not Under.holds(global_position) and not Harbor.wet(global_position): # through the street with somebody in it: back up on it
		linear_velocity.y = 0.; angular_velocity = Vector3.ZERO; global_position.y = .4; reset_physics_interpolation()
	if freeze and not hitched and (driver != null or ai != null) and global_position.distance_squared_to(Game.player_pos()) < 24000.0: freeze = false # on the hook, the gear moves it
	if freeze and alarm <= 0. and clock > 1.: return # parked and settled: nothing to simulate
	# lock is limited to what wet tyres can use at this speed, plus a little to let the nose push wide
	var lim := lock()
	var hug := corner_grip()
	if handbrake and not is_player: lim = minf(.62, lim + .14)
	if is_player: _drift_state(dt, xf, v)
	# the player's handbrake is a plain hard brake until the wheel is turned with it; only then do the back wheels lock
	var bite := CarSpecs.brakes(spec) if stoppers else 1.
	var locked := handbrake and (not is_player or (absf(steer) > .15 and speed > 7.) or drift > .2)
	# in a drift the front wheels follow the direction of travel, so the car steers where it is going, not where it points
	var aim := lerpf(steer * lim, clampf(beta + steer * .16, -.66, .66), drift)
	steer_now = move_toward(steer_now, aim, dt * (3.0 + drift * 4.) if drift > .1 else dt * (3.0 if signf(steer) != signf(steer_now) or absf(steer * lim) < absf(steer_now) else 2.1))
	var ss := get_world_3d().direct_space_state; var ground := 0; slip = 0.; rev = false; var drv := 0.
	if on:
		if throttle > .01: drv = throttle * spec.push * (1.3 if is_police else 1.) * (1.35 if body_kit == "ram" else 1.) * clampf(1. - absf(speed) / spec.top, 0., 1.) * (1.25 if absf(speed) < 8 else 1.)
		if brake > .01 and speed < 1.2 and throttle < .01: drv = -brake * spec.push * .62 * clampf(1. - absf(speed) / 11., 0., 1.); rev = true
	if not freeze:
		for i in 4:
			var w: Dictionary = wheels[i]; var r: float = d.wheel_radius; var o := xf * (w.p as Vector3); var q := PhysicsRayQueryParameters3D.create(o, o - xf.basis.y * (r + .30), 1); q.exclude = [get_rid()]; var h := ss.intersect_ray(q); var rest := .30; w.on = not h.is_empty(); var comp := 0.
			if w.on:
				ground += 1; var dist := o.distance_to(h.position) - r; comp = clampf(rest - dist, 0., rest + .1); var pv := v + angular_velocity.cross(o - xf * center_of_mass); var k := mass * 9.8 * .25 / .14; var c := mass * 1.55 if xf.basis.y.dot(pv) < 0 else mass * 2.1; var N := maxf(0., k * comp - c * .5 * pv.dot(xf.basis.y) * .55)
				if comp > .27: N += mass * 120. * (comp - .27)
				var st := steer_now if i < 2 else 0.; var wf := fwd.rotated(xf.basis.y, st); var n: Vector3 = h.normal; wf = (wf - n * wf.dot(n)).normalized(); var side := wf.cross(n); var vl := pv.dot(side); var vf := pv.dot(wf); var mu := (1.10 if i < 2 else 1.04) + minf(absf(speed) * .007, .28); mu *= spec.grip * mud
				var fl := -vl * mass * .25 / dt * .32; var ff := 0.
				ff += drv * (.33 if i >= 2 else .17) # some drive to the front, so wet launches bite
				var bk := (brake if not rev else 0.) + (.0 if on and absf(throttle) > .01 else .05)
				if rev and throttle > .01: bk = throttle
				var bf := bk * mass * 9.8 * .30 * bite * (1.15 if i < 2 else .75)
				if not locked and (brake > .1 or handbrake) and not rev: mu *= lerpf(1., bite, .8 * maxf(brake, float(handbrake))) # wide tyres and big discs hold on under braking
				if locked and i >= 2: bf = mass * 9.8 * .34; mu *= lerpf(.46, .62, drift)
				elif handbrake: bf = maxf(bf, minf(mass * 9.8 * .32 * bite, mu * N * .85)) # held just short of locking, so it still steers
				elif is_player: mu *= lerpf((1.18 if i >= 2 else 1.) * hug, 1., drift) # planted unless a slide was asked for
				if driver == null and ai == null: bf = maxf(bf, mass * (.42 if coasting else 1.6)) # left in gear with nobody at the wheel, it rolls to a stop
				ff -= clampf(vf * mass * .25 / dt * .5, -bf, bf); var tot := Vector2(fl, ff); var mx := mu * N; var s_ := tot.length() / maxf(mx, 1.)
				if locked and i >= 2 and absf(vf) + absf(vl) > 1.2: # locked tyre: friction simply opposes the slide
					tot = -Vector2(vl, vf).normalized() * mx; slip = maxf(slip, .7)
				elif s_ > 1.: var ov := clampf((s_ - 1.) * .5, 0., 1.); tot = tot.normalized() * mx * lerpf(1., .78, ov); if absf(vl) > 1.6 or (locked and absf(vf) > 3) or (i >= 2 and absf(ff) > mx and absf(vf) < 7. and throttle > .8): slip = maxf(slip, clampf(maxf(absf(vl) - 1.2, 2. if locked else 0.) / 5., .25, 1.))
				apply_force(xf.basis.y * N, o - xf.origin); apply_force(side * tot.x + wf * tot.y, (h.position + xf.basis.y * .16) - xf.origin); w.w = vf / r if not (locked and i >= 2) else 0.
			else: w.w *= .99
			w.c = comp; w.spin = fmod(w.spin + w.w * dt, TAU); susp_vis[i] = lerpf(susp_vis[i], (.14 - comp) * -1., .5); var node := visual.wheels[i]; node.position.y = d.wheel_radius + .0 + clampf(comp - .14, -.12, .10); node.rotation.y = steer_now if i < 2 else 0.; (node.get_child(0) as Node3D).rotation.x = -w.spin
		if drift > .01 and ground > 1: _drift_forces(xf, v)
		elif is_player and ground > 1 and speed > 6.: _hold_line(xf)
		elif locked and ground > 2 and absf(speed) > 4.: apply_torque(xf.basis.y * steer * signf(speed) * mass * 3.2) # helps the tail step out
		apply_central_force(-v * v.length() * .42 * (mass / 1600.)); if ground > 0: apply_central_force(-xf.basis.y * absf(speed) * mass * .012)
		upside = upside + dt if xf.basis.y.y < .35 else 0.
		if upside > 2. and v.length() < 2.: _set_upright(xf)
	var dv := (v - last_v).length()
	if get_contact_count() > 0 and dv > 1.4 and hit_cd < 0: _impact(dv, (last_v - v).normalized())
	if is_player: _dim_beams(dt); _wake_ahead()
	if coasting and v.length() < 1.5: coasting = false
	last_v = v; visual.steering.rotation.z = -steer_now * 6.; _gearbox(dt, on); _fx(dt, on)

# ---- drifting, for the player's car
# Only the handbrake together with some steering starts a drift. The steering then sets how far the tail hangs out, up to a limit that
# shrinks with speed, so the car can't be spun by holding a key. Letting go straightens it; steering the other way swings it across.
var drift := 0.; var beta := 0.; var path := 0.
func _drift_state(dt: float, xf: Transform3D, v: Vector3) -> void:
	var flat := Vector3(v.x, 0, v.z); var f := -xf.basis.z; f.y = 0.; var sp := flat.length()
	beta = f.normalized().signed_angle_to(flat / sp, Vector3.UP) if sp > 3. else 0.
	var old := Vector3(last_v.x, 0, last_v.z)
	path = lerpf(path, old.signed_angle_to(flat, Vector3.UP) / dt if sp > 3. and old.length() > 3. else 0., .25)
	var go := sp > 8. and xf.basis.y.y > .7 and absf(beta) < 1.7
	if go and ((handbrake and absf(steer) > .15) or (drift > .4 and absf(beta) > .24 and absf(steer) > .1)): drift = move_toward(drift, 1., dt * 7.)
	elif not go or absf(beta) < .09 or (absf(steer) < .1 and absf(beta) < .16): drift = move_toward(drift, 0., dt * 3.)

## Outside a drift the tail is kept behind the nose: the car turns as fast as its path does and no faster, at any speed.
func _hold_line(xf: Transform3D) -> void:
	if absf(beta) > 1.3: return
	var rate := path + clampf(beta * 3., -1.6, 1.6); var off := rate - angular_velocity.y; var w := smoothstep(.05, .16, absf(beta)) * smoothstep(6., 14., speed)
	apply_torque(xf.basis.y * clampf(off * 8., -10., 10.) * inertia.y * w)
func _drift_forces(xf: Transform3D, v: Vector3) -> void:
	var sp := v.length(); var most := lerpf(.68, .42, clampf((sp - 12.) / 30., 0., 1.)) # 39 degrees in town, 24 flat out
	var gas := 1. if handbrake else lerpf(.35, 1., throttle) # lifting off tightens it up
	var want := -steer * most * gas; var rate := path - clampf((want - beta) * 3.6, -2.2, 2.2)
	apply_torque(xf.basis.y * clampf((rate - angular_velocity.y) * 9., -11., 11.) * inertia.y * drift)
	var side := v.cross(Vector3.UP).normalized(); var bite := clampf(absf(beta) / .35, 0., 1.) * (1. if signf(steer) == -signf(beta) else 0.)
	apply_central_force(-side * steer * bite * mass * 4.6 * drift) # the slide carries the car round the corner
	apply_central_force(-xf.basis.z * throttle * bite * mass * 2.2 * drift)

## Rolled over and stopped: put it back on its wheels, facing the way it was going.
func _set_upright(xf: Transform3D) -> void:
	var f := -xf.basis.z; f.y = 0.; upside = 0.
	if f.length() < .1: f = Vector3.FORWARD
	global_transform = Transform3D(Basis.looking_at(f.normalized()), Vector3(xf.origin.x, maxf(xf.origin.y - 1., .1), xf.origin.z)); linear_velocity = Vector3.ZERO; angular_velocity = Vector3.ZERO; reset_physics_interpolation()

## Eases the player's beams down when something fills them at close range, as an eye or a camera would.
var near_dim := 1.
func _dim_beams(dt: float) -> void:
	var b := global_transform.basis; var from: Vector3 = global_position + Vector3.UP * .7 - b.z * (d.length * .5)
	var q := PhysicsRayQueryParameters3D.create(from, from - b.z * 12., 1 | 2, [get_rid()]); var hit := get_world_3d().direct_space_state.intersect_ray(q)
	near_dim = lerpf(near_dim, clampf(from.distance_to(hit.position) / 12., .16, 1.) if hit else 1., 1. - exp(-dt * 7.))

## Five gears, each reaching a higher road speed. Engine speed follows the wheels, so it climbs once through a gear and drops once at the shift.
const GEARS := [.17, .32, .50, .72, 1.02]
var shifting := 0.
func _gearbox(dt: float, on: bool) -> void:
	var a: float = absf(speed) / float(spec.top); shifting = maxf(0., shifting - dt)
	if shifting <= 0.:
		if speed < -.5: gear = 1
		elif gear < 5 and a > GEARS[gear - 1] * lerpf(.70, .97, throttle): gear += 1; shifting = .28
		elif gear > 1 and a < GEARS[gear - 2] * lerpf(.50, .72, throttle): gear -= 1; shifting = .22
	var goal := 0.
	if on: # below a walking pace the clutch slips, so the engine never drops under idle
		goal = clampf(maxf(.13 + (.10 * throttle if a < .06 else 0.), a / GEARS[gear - 1] * .93), .13, 1.)
	rpm = lerpf(rpm, goal, 1. - exp(-dt * (11. if shifting > 0. else 7.)))

func _impact(dv: float, dir: Vector3) -> void:
	hit_cd = .18; var lp := to_local(global_position + dir * 10.); var hw: float = d.half_width; var L: float = d.length * .5; var s := maxf(absf(lp.x) / hw, absf(lp.z) / L); var p := Vector3(clampf(lp.x / s, -hw, hw), clampf(d.belt * .72, .4, 1.), clampf(lp.z / s, -L, L)); var f := clampf((dv - 1.2) / 11., 0., 1.); if f <= .02: return
	for z: float in d.axles: # a hit beside a wheel caves in the arch itself
		if absf(p.z - z) < .75 and absf(p.x) > hw * .6: p.y = d.wheel_radius * 1.9; break
	visual.dent(p, f * .34 * lerpf(1., spec.hurt, .6)); hp -= f * 21. * spec.hurt * frail * (1. if frail == 1. else 1.25 if lp.z < 0. else .75) * (.75 if is_police else 1.) * (.35 if is_player and get_colliding_bodies().any(func(b: Node) -> bool: return b is Vehicle and b.is_police) else 1.); # police ramming you is not your bad driving
	for i in 2: if f > .3 and head_lights[i].position.distance_to(p) < .85 and visual.dents.any(func(q: Vector4) -> bool: return q.w > .20 and Vector3(q.x, q.y, q.z).distance_to(head_lights[i].position) < .85): lamp_ok[i] = false
	crashed.emit(dv); if Joint.me and is_player and has_meta("job") and Joint.me.with != 0: Net.me.tell(Joint.me.with, "crime crash", [dv])
	if Game.world and Game.world.sleepers: Game.world.sleepers.jolt(self, dv); Game.world.player.haul.jolted(self, dv)
	Sfx.at(Sfx.rand("crash", 4), global_position, lerpf(-14, 3, f), lerpf(1.15, .82, f), 9.)
	if f > .22: visual.smash(visual.pane(p, .9 if dir.y > .75 else .20), f * .9 + .1); Sfx.at(Sfx.rand("glass", 2), global_position, -5.) # it cracks from the edge nearest to the blow
	if alarm <= 0 and has_alarm and driver == null: start_alarm()
	if hp < 35 and smoke == null: smoke = Weather.smoke(22, 2.6, 1.5, Color(.16, .17, .18, .42), 1.4); smoke.position = Vector3(0, d.belt, -L + .5); add_child(smoke)
	for n in get_colliding_bodies(): if n is Vehicle: _shove(n, dv)

## What fists and the crowbar do: [cracks, dent, damage, how much of a crime], for a quick blow and a wound-up one.
const FISTS := [[.16, .035, .6, .08], [.34, .075, 1.6, .12]]
const BAR := [[.45, .10, 3., .20], [.80, .17, 6., .28]]
func vandalize(at: Vector3, dir: Vector3, bar: bool, heavy: bool) -> void:
	var b: Array = (BAR if bar else FISTS)[int(heavy)]; var p := to_local(at); var glass := visual.pane(p); var lamp := ""
	hp = maxf(minf(hp, 8.), hp - float(b[2]))
	if p.y > float(d.belt) + .03 and p.y < float(d.height) - .06 and glass.distance_to(p) < .40:
		var out := visual.smash(glass, b[0]) and not (absf(glass.x) < float(d.glass_half[1]) * .97 and glass.z < 0.)
		Sfx.at(Sfx.rand("glass", 2) if bar or out else Sfx.rand("block", 3), at, 0. if out else -8., 1. if bar or out else 1.3)
		if out: _shards(at, dir)
	else:
		for i in 2:
			if lamp_ok[i] and (bar or heavy) and head_lights[i].position.distance_to(p) < .42: lamp_ok[i] = false; lamp = "head"
		visual.dent(p, b[1]); Sfx.at(Sfx.rand("crash", 4), at, (-12. if bar else -20.) + (3. if heavy else 0.), 1.3 if bar else 1.6)
		if not bar: Sfx.at(Sfx.rand("block", 3), at, -8., .8)
		if lamp != "": Sfx.at(Sfx.rand("glass", 2), at, -5., 1.4); _shards(at, dir)
	if not hitched: wake(); apply_impulse((dir * Vector3(1, 0, 1)).normalized() * mass * float(b[1]) * .9, Vector3(0, d.belt * .9, 0)) # it rocks on its springs
	bump_alarm()
	if stolen or is_player or has_meta("mine") or self == Game.world.traffic.tow: return
	Game.crime(float(b[3]) * (2.5 if is_police else 1.), at)
	if ai is TrafficDriver: ai.hit_by_player(4.)
	elif driver == null and not is_police and not has_meta("told"): set_meta("told", true); Game.world.crowd.owner_alerted(self)

## Bits of glass flying off and falling to the street.
func _shards(at: Vector3, dir: Vector3) -> void:
	var k := CPUParticles3D.new(); var m := BoxMesh.new(); m.size = Vector3(.016, .012, .004); var mt := StandardMaterial3D.new(); mt.albedo_color = Color(.55, .60, .62); mt.roughness = .1; mt.metallic_specular = .8; m.material = mt
	k.mesh = m; k.amount = 46; k.one_shot = true; k.explosiveness = .95; k.lifetime = .8; k.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE; k.emission_sphere_radius = .16; k.direction = dir * .3 + Vector3.UP * .4; k.spread = 80.; k.initial_velocity_min = .5; k.initial_velocity_max = 2.4; k.gravity = Vector3(0, -9.8, 0); k.angle_max = 360.; k.particle_flag_rotate_y = true; k.scale_amount_min = .4; k.scale_amount_max = 1.3
	Game.world.add_child(k); k.global_position = at; k.emitting = true; get_tree().create_timer(1.2).timeout.connect(func() -> void: if is_instance_valid(k): k.queue_free())

## Straightened out, glass and lamps replaced, and sprayed.
func repair(c: Color) -> void:
	set_meta("done", true); hp = 100.; lamp_ok = [true, true]; color = c; visual.mend(c); alarm = 0.
	if smoke: smoke.queue_free(); smoke = null

## A heavy or armoured car throws lighter ones out of its way on top of what the crash itself does.
func _shove(other: Vehicle, dv: float) -> void:
	if other.ghost and not ghost and Net.me: Share.here().bump(other, (last_v - other.linear_velocity).limit_length(dv) * minf(mass, other.mass * 1.4) * .8)
	other.wake(); if is_player: Game.car_rammed(other, dv)
	if other.hitched or driver == null: return
	var to := other.global_position - global_position; to.y = 0.; to = to.normalized(); var closing := (last_v - other.linear_velocity).dot(to); if closing < 3.: return
	var push := clampf(spec.ram - .6 * other.spec.ram, 0., 2.4) * clampf(closing * .16, 0., 3.2); if push < .1: return
	other.apply_impulse((to + Vector3.UP * .16) * push * other.mass, Vector3(0, .1, 0)); apply_central_impulse(to * mass * minf(dv * .35, closing * .2) * clampf(spec.ram - 1., 0., 1.)) # and it keeps going
## Parked cars sleep as solid blocks. Any in the way of a moving car wake before it arrives, so they get knocked aside.
func _wake_ahead() -> void:
	if absf(speed) < 2.5 or Game.world == null or not Game.world.traffic: return
	var reach: float = d.length * .5 + 4. + absf(speed) * .22
	for o in Game.world.traffic.cars: if is_instance_valid(o) and o.freeze and o != self and not o.hitched and o.global_position.distance_squared_to(global_position) < reach * reach: o.wake()

func start_alarm() -> void: alarm = 28.; audio_on(); if not snd.has("alarm"): snd.alarm = Sfx.loop3d("car_alarm", self, -3., 9., 120.)
## Someone thumped the car.
func bump_alarm() -> void:
	wake()
	if has_alarm and driver == null and alarm <= 0. and not stolen: start_alarm()
func wake() -> void:
	if hitched: return
	freeze = false; idle_frames = 0
## Somebody inside throws their weight about.
func rock(far := .014) -> void:
	var t := create_tween(); var side := -1. if randf() < .5 else 1.
	for q: float in [1., -.7, .35, 0.]: t.tween_property(visual, "rotation:z", side * far * q, .085)
func honk(t := .5) -> void: Sfx.at("horn", global_position, -5., 1.2 if mass < 1100. else (.72 if mass > 4000. else (.86 if mass > 1900. else 1.)), 8.)

func _fx(dt: float, on: bool) -> void:
	var fl := 0.; if alarm > 0: alarm -= dt; fl = 1. if fmod(clock, .8) < .4 else 0.; if alarm <= 0 and snd.has("alarm"): snd.alarm.queue_free(); snd.erase("alarm")
	var lit := lights_on or fl > 0; visual.set_lights(lit, 1. if brake > .1 and not rev else 0., maxf(fl, blink)); for i in 2: var h := head_lights[i]; h.visible = lit and lamp_ok[i]; h.light_energy = (34. * near_dim if is_player else 14.) if lights_on else 7.
	tail_light.light_energy = (.55 if lit else 0.) + (2.3 if brake > .1 and on else 0.)
	if is_police:
		var ph := fmod(clock * 2.3, 1.)
		for i in 2: var a := 1. if police_lights and ((ph < .5) == (i == 0)) and fmod(ph * 6., 1.) < .72 else 0.; bar_mats[i].emission_energy_multiplier = a * 16. + .05; bar_lights[i].light_energy = a * 8.; bar_lights[i].visible = police_lights
	if on or not snd.is_empty(): _sound(on)
	if is_player: wiper = _wipe(dt); visual.look("wiper", wiper); _lay_wipers()
	if is_player or is_police: visual.look("speed", clampf(absf(speed) * 2.237 / 120., 0, 1)); visual.look("rpm", rpm)
	for g in wet_spray: g.emitting = Weather.wet > .3 and (absf(speed) > 5.5 or slip > .4); g.amount_ratio = clampf(absf(speed) / 22. + slip * .4, .1, 1.)

var load_now := 0.
func _sound(on: bool) -> void:
	if snd.is_empty(): return
	var m := 1. if is_player else .75; var a := .0 if not on else 1.; load_now = lerpf(load_now, throttle * (.35 if shifting > 0. else 1.), 1. - exp(-get_physics_process_delta_time() * 9.)); var load_ := .5 + load_now * .5; var r := rpm
	var e: Dictionary = ENGINES[engine_sort()]; var tone := clampf(pow(1500. / mass, .10), .86, 1.10); var rev := lerpf(e.idle, e.top, clampf((r - .13) / .87, 0., 1.)) * tone; var x := log(rev) # the three recordings overlap, each played at the speed that gives this engine speed
	var a1 := log(e.at[0]); var a2 := log(e.at[1]); var a3 := log(e.at[2]); var m1 := lerpf(a1, a2, .5); var m2 := lerpf(a2, a3, .5); var w2 := smoothstep(m1 - .16, m1 + .16, x); var w3 := smoothstep(m2 - .16, m2 + .16, x)
	for q: Array in [["idle", 0, 1. - w2, .85], ["low", 1, w2 * (1. - w3), 1.], ["high", 2, w3, 1.05]]:
		var p: AudioStreamPlayer3D = snd[q[0]]; p.pitch_scale = clampf(rev / e.at[q[1]], .5, 2.4); p.volume_db = linear_to_db(maxf(.0001, a * m * sqrt(q[2]) * q[3] * lerpf(.62, 1., r) * lerpf(1., load_, w2) * 1.9))
	snd.skid.volume_db = linear_to_db(maxf(.0001, slip * .42)); snd.skid.pitch_scale = .8 + slip * .35; snd.road.volume_db = linear_to_db(maxf(.0001, clampf(absf(speed) / 24., 0, 1) * lerpf(.16, .55, Weather.wet))); snd.road.pitch_scale = .75 + clampf(absf(speed) / 40., 0, .6)
	if snd.has("siren"): var near := Game.wanted >= 2; snd.siren.volume_db = (-1. if police_lights and not hush and not near else -80.); snd.yelp.volume_db = (-1. if police_lights and not hush and near else -80.)

func door_pos(sx := -1.) -> Vector3: return global_transform * Vector3(sx * (d.half_width + .55), 0, d.driver[2] - .1)
func hold() -> void: throttle = 0.; brake = 1.; steer = 0.; coasting = false
## Nobody is driving any more: off the pedals, out of gear, wheels straight.
func coast() -> void: throttle = 0.; brake = 0.; steer = 0.; handbrake = false; coasting = true
