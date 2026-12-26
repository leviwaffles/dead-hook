class_name PlayerCamera extends Camera3D
## First-person, chase and dashboard cameras with weight: stride sway, recoil springs, trauma shake, and the lens pass.
enum View { FOOT, CHASE, DASH, CINE, MOUNT }
const SHOTS := 6 # number keys: 1 chase, 2 far chase, 3 driver, 4 bonnet, 5 front bumper, 6 front wheel

var player: Player
var view := View.FOOT
var car_view := View.CHASE
var shot := 1
var foot_shot := 1           # on foot: 1 through the eyes, 2 behind, 3 over the shoulder
var eye := Transform3D.IDENTITY # where Nick's own eyes are, whatever the view
var out := 0.0               # 0 at the eyes, 1 fully in third person
var shoulder := 0.0
var far_back := 0.0          # eased distance added by the far view and by a car on the hook
var yaw := 0.0
var pitch := 0.0
var car: Vehicle
var trauma := 0.0
var kick_v := Vector3.ZERO
var kick_p := Vector3.ZERO
var bob := Vector3.ZERO
var dip := 0.0
var stoop := 0.0 # under a door that is still on its way up
var roll := 0.0
var chase_dir := Vector3.FORWARD
var surge := 0.0             # chase camera falls back under power and closes in under braking
var swing := 0.0             # and drifts wide in a slide
var was_speed := 0.0
var look := Vector2.ZERO     # free look inside cars
var look_idle := 9.0
var blend := 1.0
var blend_from := Transform3D.IDENTITY
var last_basis := Basis.IDENTITY
var noise := FastNoiseLite.new()
var rear: RearView                        # working mirrors, driver's seat only
var clock := 0.0
var hurt := 0.0
var blur := Vector2.ZERO
var steady := Basis.IDENTITY # view direction without shake; only this feeds motion blur


func _ready() -> void:
	rear = RearView.new()
	add_child(rear)
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	top_level = true
	near = 0.045
	far = 520.0
	noise.frequency = 1.0
	player.hurt_taken.connect(func(a: float) -> void: hurt = minf(1.0, hurt + a * 0.03))


func shake(amount: float) -> void:
	trauma = minf(1.2, trauma + amount * Settings.shake)


func kick(v: Vector3) -> void:
	kick_v += v * 9.0 * Settings.shake


func step(speed: float) -> void:
	dip = -0.012 if speed < 2.4 else -0.026


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED and Game.playing():
		turn(-event.relative * 0.0021 * Settings.sensitivity)


func turn(by: Vector2) -> void:
	var him := Game.player()
	if him and him.cam == self and him.arms and him.arms.wheel:
		him.arms.steer(by)
		return
	if Settings.invert_y:
		by.y = -by.y
	if car:
		look += by
		look.x = clampf(look.x, -2.9, 2.9)
		look.y = clampf(look.y, -0.7, 0.5)
		look_idle = 0.0
	else:
		yaw = wrapf(yaw + by.x, -PI, PI)
		pitch = clampf(pitch + by.y, -1.35, 1.35)


func enter_car(v: Vehicle) -> void:
	car = v
	view = car_view
	look = Vector2.ZERO
	chase_dir = -v.global_transform.basis.z
	_start_blend()


func leave_car(v: Vehicle) -> void:
	var f := -v.global_transform.basis.z
	yaw = atan2(-f.x, -f.z)
	pitch = 0.0
	car = null
	view = View.FOOT
	_start_blend()


func toggle_view() -> void:
	set_shot(shot % SHOTS + 1)


func set_foot_shot(n: int) -> void:
	foot_shot = clampi(n, 1, 3)


## Out of the head far enough to see it.
func outside() -> bool:
	return view != View.DASH and (view != View.FOOT or out > 0.2)


func set_shot(n: int) -> void:
	shot = n
	car_view = View.CHASE if n < 3 else View.DASH if n == 3 else View.MOUNT
	view = car_view
	look = Vector2.ZERO


func _start_blend() -> void:
	blend = 0.0
	blend_from = global_transform


func _process(dt: float) -> void:
	clock += dt
	if Game.playing():
		var pad := Input.get_vector("look_l", "look_r", "look_u", "look_d")
		if pad != Vector2.ZERO:
			turn(-pad * pad.length() * dt * 2.9 * Settings.pad_sensitivity)
	var left := minf(dt, 0.1)
	while left > 0.0: # small fixed steps keep the recoil spring stable when frames are slow
		var h := minf(left, 0.008)
		kick_v += (-kick_p * 170.0 - kick_v * 17.0) * h
		kick_p += kick_v * h
		left -= h
	trauma = maxf(0.0, trauma - dt * 1.5)
	hurt = maxf(0.0, hurt - dt * 0.55)
	if Mates.me and Mates.me.look(self, dt):
		_lens(dt)
		return
	if Lookout.watching and Lookout.me.look(self, dt):
		_lens(dt)
		return
	var goal := global_transform
	var want_fov := Settings.fov
	match view:
		View.FOOT:
			goal = _foot(dt)
			want_fov += clampf(player.velocity.length() - 3.2, 0.0, 3.0) * 2.0
		View.CHASE:
			goal = _chase(dt)
			want_fov = Settings.fov - 10.0 + 30.0 * smoothstep(3.0, 44.0, absf(car.speed)) + maxf(0.0, surge) * 5.0
		View.DASH:
			goal = _dash(dt)
			want_fov = Settings.fov - 4.0 + clampf(absf(car.speed) * 0.25, 0.0, 7.0)
		View.MOUNT:
			goal = _mount(dt)
			want_fov = Settings.fov + clampf(absf(car.speed) * 0.3, 0.0, 9.0)
		View.CINE:
			_lens(dt)
			return
	if blend < 1.0:
		blend = minf(1.0, blend + dt / 0.6)
		goal = blend_from.interpolate_with(goal, smoothstep(0.0, 1.0, blend))
	steady = goal.basis
	var s := trauma * trauma
	var jolt := Vector3(noise.get_noise_2d(clock * 19.0, 0), noise.get_noise_2d(clock * 19.0, 40), noise.get_noise_2d(clock * 15.0, 80)) * s
	goal.basis = goal.basis * Basis.from_euler(jolt * Vector3(0.09, 0.08, 0.12) + Vector3(kick_p.x, kick_p.y, kick_p.z))
	goal.origin += goal.basis * (jolt * 0.10)
	global_transform = goal.orthonormalized()
	var seated := view == View.DASH and blend >= 0.6 and is_instance_valid(car)
	rear.run(car if seated and not car is Bike else null, car.global_transform.affine_inverse() * global_position if seated else Vector3.ZERO)
	near = 0.30 if seated and car is Bike else 0.045 # not the inside of his own collar
	fov = lerpf(fov, want_fov * 9.0 / 16.0 * 1.12, 1.0 - exp(-dt * 5.0))
	_lens(dt)


var tracked := -1
## Where his eyes are in this picture. The player asks for it before he moves his hands, so that both belong to the same moment.
func track(dt: float) -> void:
	tracked = Engine.get_process_frames()
	var spd := Vector3(player.velocity.x, 0, player.velocity.z).length()
	var amp := clampf(spd / 3.0, 0.0, 1.5)
	var ph := player.stride * PI
	var want := Vector3(sin(ph) * 0.018, -absf(sin(ph)) * 0.020, 0.0) * amp + Vector3(0, sin(clock * 1.5) * 0.004, 0)
	bob = bob.lerp(want, 1.0 - exp(-dt * 14.0))
	dip = lerpf(dip, 0.0, 1.0 - exp(-dt * 9.0))
	stoop = lerpf(stoop, RollDoor.stoop(player.global_position, 1.86), 1.0 - exp(-dt * 16.0))
	var fwd := player.forward()
	var side := player.velocity.dot(Vector3(-fwd.z, 0, fwd.x))
	roll = lerpf(roll, -side * 0.0055 + sin(ph) * 0.004 * amp, 1.0 - exp(-dt * 7.0))
	var b := Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, pitch) * Basis(Vector3.BACK, roll)
	var at := player.get_global_transform_interpolated().origin + Vector3(0, Player.EYE + dip - stoop - (Hangout.me.low if Hangout.built() else 0.0), 0)
	if player.state == Player.State.DOWN:
		at.y -= 1.15 * minf(1.0, Game.world.mission.down_time)
		b = b * Basis(Vector3.BACK, 0.9 * minf(1.0, Game.world.mission.down_time))
	eye = Transform3D(b, at + b * bob)


func _foot(dt: float) -> Transform3D:
	if tracked != Engine.get_process_frames():
		track(dt)
	var at := player.get_global_transform_interpolated().origin + Vector3(0, Player.EYE + dip - stoop - (Hangout.me.low if Hangout.built() else 0.0), 0)
	if player.state == Player.State.DOWN:
		at.y -= 1.15 * minf(1.0, Game.world.mission.down_time)
	out = move_toward(out, 0.0 if foot_shot == 1 or player.state == Player.State.DOWN else 1.0, dt * 3.5)
	shoulder = move_toward(shoulder, 1.0 if foot_shot == 3 else 0.0, dt * 3.5)
	if out <= 0.0:
		return eye
	var e := smoothstep(0.0, 1.0, out)
	var aim := Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, clampf(pitch, -1.15, 0.75))
	var side_on := smoothstep(0.0, 1.0, shoulder)
	var base := at + Vector3(0, lerpf(0.12, 0.02, side_on), 0) # first across the shoulder, then back, stopping at walls
	var far := _clear(base, base + aim.x * 0.56 * side_on * e)
	far = _clear(far, far + aim.z * lerpf(2.9, 1.65, side_on) * e)
	return Transform3D(eye.basis.slerp(aim, e).orthonormalized(), eye.origin.lerp(far, e))


func _clear(from: Vector3, to: Vector3) -> Vector3:
	if from.distance_to(to) < 0.01:
		return to
	var dir := (to - from).normalized()
	var hit := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, to + dir * 0.22, 1 | 2, [player.get_rid()]))
	return from + dir * maxf(0.0, from.distance_to(hit.position) - 0.22) if hit else to


func _look_centre(dt: float) -> void:
	look_idle += dt
	if look_idle > 1.4 and absf(car.speed) > 1.5:
		look = look.lerp(Vector2.ZERO, 1.0 - exp(-dt * 2.4))


func _chase(dt: float) -> Transform3D:
	_look_centre(dt)
	var xf := car.get_global_transform_interpolated()
	var nose := -xf.basis.z
	var v := car.linear_velocity
	var want := nose
	if v.length() > 4.0 and car.speed > 0.0:
		want = nose.lerp(v.normalized(), 0.55)
	want.y = 0.0
	chase_dir.y = 0.0
	chase_dir = chase_dir.normalized() if chase_dir.length() > 0.001 else want.normalized()
	chase_dir = chase_dir.rotated(Vector3.UP, chase_dir.signed_angle_to(want.normalized(), Vector3.UP) * (1.0 - exp(-dt * (4.2 + absf(car.speed) * 0.06))))
	var turn_by := look.x + (PI if Input.is_action_pressed("look_back") and Game.playing() else 0.0)
	var dir := chase_dir.rotated(Vector3.UP, turn_by)
	var len := car.d.length as float
	if car is Bike: # stands off as far as from a small car: the rider is in the picture too
		len = 3.1
	var pivot := xf.origin + Vector3(0, car.d.height * 0.78, 0)
	if car.d.has("cargo"): # see over the load
		pivot.y = maxf(pivot.y, xf.origin.y + car.d.cargo[4] * 0.86)
	var tall := clampf(pivot.y - xf.origin.y - 1.3, 0.0, 1.5) # trucks: stand further back and higher, to see the road past them
	var fast := smoothstep(6.0, 40.0, absf(car.speed))
	var pull := (car.speed - was_speed) / maxf(dt, 0.004)
	was_speed = car.speed
	surge = lerpf(surge, clampf(pull / 9.0, -1.0, 1.0), 1.0 - exp(-dt * 2.6))
	var side := xf.basis.x.dot(v) if v.length() > 4.0 else 0.0
	swing = lerpf(swing, clampf(-side * 0.09 + car.angular_velocity.y * 0.22, -0.9, 0.9), 1.0 - exp(-dt * 3.0))
	var room := 3.2 if shot == 2 else 0.0
	if car.hitch and car.hitch.load:
		room += car.hitch.load.d.length * 0.8
	far_back = lerpf(far_back, room, 1.0 - exp(-dt * 2.5))
	var back := len * 0.5 + 2.75 + surge * 0.65 - fast * 0.35 + tall * 1.5 + far_back
	var at := pivot - dir * back + dir.cross(Vector3.UP) * swing + Vector3(0, 1.18 + tall * 0.75 - fast * 0.24 + far_back * 0.22 - look.y * 2.4, 0)
	at += Vector3(noise.get_noise_2d(clock * 26.0, 7.0), noise.get_noise_2d(clock * 31.0, 90.0), 0) * 0.05 * fast * fast # road buzz
	var q := PhysicsRayQueryParameters3D.create(pivot, at + (at - pivot).normalized() * 0.3, 1)
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	if hit:
		at = hit.position + (pivot - at).normalized() * 0.35
	at.y = maxf(at.y, minf(0.45, xf.origin.y + 0.45)) # above the street, or above the floor of whatever is under it
	if xf.origin.y < -0.5: # low ceilings, on the stairs and in the passage
		var roof := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(at, at + Vector3.UP * 0.3, 1))
		if roof:
			at.y = roof.position.y - 0.3
	var aim := pivot + dir * 6.0 + Vector3(0, 0.02, 0)
	var t := Transform3D(Basis.IDENTITY, at).looking_at(aim)
	roll = lerpf(roll, clampf(car.angular_velocity.y * 0.05 * (0.5 + fast), -0.09, 0.09), 1.0 - exp(-dt * 4.0))
	t.basis = t.basis * Basis(Vector3.BACK, roll)
	return t


func _dash(dt: float) -> Transform3D:
	_look_centre(dt)
	var xf := car.get_global_transform_interpolated()
	var seat: Array = car.d.driver
	var eye := Vector3(seat[0], minf(car.d.height - 0.235, car.d.belt + 0.27), seat[2] - 0.08) # tall cabs: still low enough to see over the dash, not past it
	if player.rides > 0: # from the seat he sits in
		eye.x = [absf(eye.x), -0.36, 0.36, 0.0, 0.0, 0.0][player.rides - 1]
		if player.rides >= 5: # on the bed: nothing in front of him but the road behind the cab
			eye = Mates.seat_at(car, player.rides) + Vector3(0, 0.74, 0)
		elif player.rides > 1:
			eye.z = (float(car.d.bench[1]) if car.d.has("bench") else float(seat[2]) + 0.8) - 0.10
	var g := (car.linear_velocity - car.last_cam_v) / maxf(dt, 0.004) if dt > 0.0 else Vector3.ZERO
	car.last_cam_v = car.last_cam_v.lerp(car.linear_velocity, 1.0 - exp(-dt * 6.0))
	var lg := xf.basis.inverse() * g
	bob = bob.lerp(Vector3(clampf(-lg.x * 0.0012, -0.04, 0.04), 0.0, clampf(-lg.z * 0.0011, -0.05, 0.05)), 1.0 - exp(-dt * 7.0))
	if car is Bike:
		return _saddle_eye(xf)
	var back := PI if Input.is_action_pressed("look_back") and Game.playing() else 0.0
	var b := Basis(Vector3.UP, look.x + back + car.steer_now * 0.22) * Basis(Vector3.RIGHT, look.y - 0.075)
	return xf * Transform3D(b, eye + bob)


## From the saddle: over the bars, leaning with the machine but less than it does, so the road stays readable.
func _saddle_eye(xf: Transform3D) -> Transform3D:
	var b := car as Bike
	var seat: Array = b.d.driver
	var stoop: float = maxf(0.0, b.spec.stoop)
	var h := float(seat[1]) + 0.80 - stoop * 0.22
	var z := float(seat[2]) - 0.04 - stoop * 0.40
	var low := float(b.d.grips[1])
	if float(b.d.grips[2]) > z - (h - low) * 0.35: # sat nearly over the bars: a little lower and further back, or they are out of the picture
		h -= 0.12
		z = float(b.d.grips[2]) + (h - low) * 0.66
	var at := b.visual.transform * Vector3(0, h, z) if b.visual else Vector3.UP
	var back := PI if Input.is_action_pressed("look_back") and Game.playing() else 0.0
	var tilt := Basis(Vector3.BACK, b.lean * 0.62) * Basis(Vector3.RIGHT, b.lift * Bike.LIFT * 0.5)
	return xf * Transform3D(tilt * Basis(Vector3.UP, look.x + back + b.bar * 0.3) * Basis(Vector3.RIGHT, look.y - 0.27), at + bob)


## Cameras bolted to the body: bonnet, front bumper, and beside the front wheel.
func _mount(dt: float) -> Transform3D:
	_look_centre(dt)
	var xf := car.get_global_transform_interpolated()
	var d := car.d
	var at := Vector3(0, d.belt + 0.30, d.hood[0] - 0.12)
	var turn_by := look.x
	var tilt := look.y - 0.06
	if shot == 5:
		at = Vector3(0, d.rock + 0.34, -d.length * 0.5 - 0.22)
		tilt = look.y
	elif shot == 6:
		at = Vector3(-d.half_width - 0.62, d.wheel_radius + 0.42, d.axles[0] + 1.75)
		turn_by -= 0.16
	if car is Bike: # on the tank, on the fender, beside the front wheel
		at = [Vector3(0, float(d.belt) + 0.42, -0.35), Vector3(0, 0.62, float(d.axles[0]) - 0.42), Vector3(-0.62, 0.42, float(d.axles[0]) + 1.35)][clampi(shot - 4, 0, 2)]
		if shot == 4:
			xf = xf * Transform3D(Basis(Vector3.BACK, (car as Bike).lean * 0.6), Vector3.ZERO)
	if Input.is_action_pressed("look_back") and Game.playing():
		turn_by += PI
	return xf * Transform3D(Basis(Vector3.UP, turn_by) * Basis(Vector3.RIGHT, tilt), at)


func _lens(dt: float) -> void:
	var m := Game.world.lens if Game.world else null
	if m == null:
		return
	var diff := last_basis.inverse() * steady
	last_basis = steady
	var e := diff.get_euler()
	var span := deg_to_rad(fov)
	var target := Vector2(e.y / (span * 1.78), e.x / span) * 0.42
	blur = target.limit_length(0.035) if Settings.motion_blur and target.length() < 0.4 else Vector2.ZERO
	m.set_shader_parameter("blur", blur)
	var rush := clampf(absf(car.speed) - 9.0, 0.0, 22.0) / 22.0 if car else 0.0
	m.set_shader_parameter("zoom_blur", rush * 0.05 if Settings.motion_blur else 0.0)
	var dry := 1.0 if view == View.DASH else player.covered * 0.9 if view == View.FOOT else 0.0
	m.set_shader_parameter("drops", 0.4 * (1.0 - dry) * Weather.rain)
	var low := clampf((35.0 - player.hp) / 35.0, 0.0, 1.0) * (0.45 + 0.15 * sin(clock * 5.0))
	m.set_shader_parameter("hurt", maxf(hurt, low))
	m.set_shader_parameter("grain", 1.0 if Settings.grain else 0.0)
	m.set_shader_parameter("aspect", get_viewport().get_visible_rect().size.aspect())
	Sfx.inside = move_toward(Sfx.inside, 1.0 if view == View.DASH else (player.covered * 0.45 if view == View.FOOT else 0.0), dt * 2.5)
	Game.world.weather.set_shelter(view == View.DASH, player.covered > 0.5 and view == View.FOOT)
