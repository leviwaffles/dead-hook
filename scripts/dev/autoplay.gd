extends Node
## Test tool: plays scripted scenarios through the real input actions and saves screenshots. Used with --play=<name>.
var main: Node
var p: Player
var shot := 0
var pre := ""
var frames: PackedFloat32Array = []
var gpu: PackedFloat32Array = []
var measuring := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	main = get_parent()
	pre = Settings.user_args.get("out", "shots/tmp/p")
	seed(int(Settings.user_args.get("seed", "3")))
	var what: String = Settings.user_args["play"]
	await call(what)
	print("PLAY ", what, " finished")
	get_tree().quit()


func _process(dt: float) -> void:
	if measuring:
		frames.append(dt / Engine.time_scale)
		gpu.append(RenderingServer.viewport_get_measured_render_time_gpu(get_viewport().get_viewport_rid()))


func begin(checkpoint := 0) -> void:
	await main.play(checkpoint)
	p = main.session.player
	await secs(1.5)


func secs(t: float) -> void:
	for i in int(t * 60.0): # game time, so results do not depend on render speed
		await get_tree().physics_frame


func snap(label: String) -> void:
	if Settings.user_args.has("nosnap") or DisplayServer.get_name() == "headless": # saving PNGs stalls frames, so measurements skip it
		return
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s_%02d_%s.png" % [pre, shot, label])
	shot += 1
	var at := p.where()
	print("  [%s] pos (%.1f %.2f %.1f) hp %.0f wanted %d heat %.2f step %d mode %d npcs %d cars %d" % [label, at.x, at.y, at.z, p.hp, Game.wanted, Game.heat, main.session.mission.step, Game.mode, main.session.crowd.npcs.size(), main.session.traffic.cars.size()])


func tap(a: String, t := 0.08) -> void:
	Input.action_press(a)
	await secs(t)
	Input.action_release(a)


func face(at: Vector3, pitch := 0.0) -> void:
	var d := at - p.global_position
	p.cam.yaw = atan2(-d.x, -d.z)
	p.cam.pitch = pitch


func walk_to(at: Vector3, limit := 20.0, gap := 1.0, sprint := false) -> bool:
	var t := 0.0
	Input.action_press("fwd")
	if sprint:
		Input.action_press("sprint")
	while t < limit and Vector2(at.x - p.global_position.x, at.z - p.global_position.z).length() > gap:
		face(at)
		await get_tree().physics_frame
		t += 1.0 / 60.0
	Input.action_release("fwd")
	Input.action_release("sprint")
	return t < limit


## Drives along the road graph with real pedals and steering.
func drive_to(at: Vector3, limit: float, top := 15.0, until := Callable()) -> bool:
	var v := p.car
	var path: PackedVector3Array = main.session.traffic.route(v.global_position, at)
	var t := 0.0
	var back := 0.0
	var stuck := 0.0
	while t < limit and p.car and Game.mode == Game.Mode.PLAY:
		if until.is_valid() and until.call():
			break
		while path.size() > 1 and path[0].distance_to(v.global_position) < 8.0:
			path.remove_at(0)
		var goal := path[0] if path.size() > 0 else at
		if v.global_position.distance_to(at) < 4.0:
			break
		if goal.distance_to(at) > 1.0 and goal.distance_to(v.global_position) > 1.0: # keep right
			goal += (goal - v.global_position).normalized().cross(Vector3.UP) * 1.9
		var l := v.to_local(goal)
		var ang := atan2(-l.x, -l.z)
		var want := lerpf(top, 5.0, clampf(absf(ang) * 1.4, 0.0, 1.0))
		if path.size() > 2 and absf((path[1] - path[0]).normalized().dot((path[0] - v.global_position).normalized())) < 0.7:
			want = minf(want, 8.0)
		if v.global_position.distance_to(at) < 14.0:
			want = minf(want, 5.0)
		var gaps := _feel(v)
		var reach: float = gaps[3]
		if gaps[1] < reach * 0.9 or gaps[0] < reach * 0.5 or gaps[2] < reach * 0.5:
			ang += 0.7 * signf(gaps[0] - gaps[2] + 0.001) * (1.0 - minf(gaps[0], minf(gaps[1], gaps[2])) / reach)
			want = minf(want, 4.0 + gaps[1] * 1.2)
		stuck = stuck + 1.0 / 60.0 if absf(v.speed) < 0.7 else 0.0
		if stuck > 0.7:
			back = 1.3
			stuck = 0.0
		back -= 1.0 / 60.0
		var steer := clampf(ang * 2.0, -1.0, 1.0) * (-1.0 if back > 0.0 else 1.0)
		if Settings.user_args.has("trace") and Engine.get_physics_frames() % 60 == 0:
			var near := 999.0
			for u: Node3D in main.session.police.units:
				near = minf(near, u.global_position.distance_to(v.global_position))
			print("  [trace] t %.0f pos (%.0f %.0f) goal (%.0f %.0f) want %.0f speed %.1f ang %.1f back %.1f gaps %.1f %.1f %.1f police %.0f" % [t, v.global_position.x, v.global_position.z, goal.x, goal.z, want, v.speed, ang, back, gaps[0], gaps[1], gaps[2], near])
			for u: Vehicle in main.session.police.units:
				if u.ai:
					print("  [unit] %s speed %.1f goal %s target %s search %s stuck %.1f hp %.0f" % [u.global_position.round(), u.speed, u.ai.path[0] if u.ai.path.size() else "-", main.session.police.last_seen.round(), u.ai.search, u.ai.stuck, u.hp])
			if int(t) % 3 == 0:
				await snap("t%02d" % int(t))
		_axis("left", "right", steer)
		_axis("gas", "brake", -1.0 if back > 0.0 else clampf((want - v.speed) * 0.5, -1.0, 1.0))
		await get_tree().physics_frame
		t += 1.0 / 60.0
	release()
	return t < limit


## Distance to whatever is ahead: left, centre, right, and how far it looked.
func _feel(v: Vehicle) -> Array:
	var b := v.global_transform.basis
	var nose: Vector3 = v.global_position + Vector3.UP * 0.7 - b.z * (v.d.length * 0.5)
	var reach := 4.0 + absf(v.speed) * 0.9
	var out := []
	for a: float in [0.28, 0.0, -0.28]:
		var q := PhysicsRayQueryParameters3D.create(nose, nose - b.z.rotated(Vector3.UP, a) * reach, 1 | 2, [v.get_rid()])
		var hit := v.get_world_3d().direct_space_state.intersect_ray(q)
		out.append(nose.distance_to(hit.position) if hit else reach)
	out.append(reach)
	return out


func escape2() -> void:
	await escape()


func escape3() -> void:
	await escape()


func _axis(plus: String, minus: String, x: float) -> void:
	Input.action_press(plus, maxf(0.0, x))
	Input.action_press(minus, maxf(0.0, -x))


func release() -> void:
	for a: String in ["left", "right", "gas", "brake", "fwd", "back", "sprint", "handbrake", "interact", "block"]:
		Input.action_release(a)


func measure(on: bool, label := "") -> void:
	if not on:
		print("MEASURE police within 45 m for %.0f%% of the run" % (100.0 * near_ticks / maxf(1.0, all_ticks)))
	near_ticks = 0.0
	all_ticks = 0.0
	RenderingServer.viewport_set_measure_render_time(get_viewport().get_viewport_rid(), true)
	measuring = on
	if on:
		frames.clear()
		gpu.clear()
		return
	var f := Array(frames)
	var g := Array(gpu)
	f.sort()
	g.sort()
	var total := 0.0
	for x: float in f:
		total += x
	var n := f.size()
	print("MEASURE %s: %d frames, avg %.1f fps, median %.1f ms, 99th %.1f ms, worst %.1f ms, gpu median %.1f ms, gpu 99th %.1f ms" % [label, n, n / total, f[n / 2] * 1000.0, f[int(n * 0.99)] * 1000.0, f[-1] * 1000.0, g[n / 2], g[int(n * 0.99)]])


# ---------------------------------------------------------------- scenarios

func title() -> void:
	main.show_title()
	p = main.session.player
	await secs(4.0)
	await snap("title")
	main.menus.settings(main.menus.title)
	await secs(0.5)
	await snap("settings")
	main.menus.controls(main.menus.title)
	await secs(0.5)
	await snap("controls")


## Start, phone, walk to the coupe, steal it, get the owner's attention.
func opening() -> void:
	await begin()
	await snap("start")
	await walk_to(Vector3(17.5, 0, -27.0), 12.0)
	await walk_to(Vector3(17.5, 0, -32.2), 8.0)
	await walk_to(Vector3(5.6, 0, -32.6), 14.0)
	face(main.city.payphone_pos)
	await secs(0.4)
	await snap("phone")
	await tap("interact")
	await secs(1.5)
	await snap("call")
	for i in 40:
		if Game.mode == Game.Mode.PLAY:
			break
		await tap("interact")
		await secs(0.12)
	await snap("after_call")
	await walk_to(Vector3(3.0, 0, -33.6), 8.0)
	await walk_to(Vector3(0.5, 0, -31.0), 8.0)
	await walk_to(Vector3(0.5, 0, 0.0), 20.0, 1.0, true)
	await snap("alley")
	await walk_to(Vector3(0.5, 0, 32.0), 20.0, 1.0, true)
	await walk_to(Vector3(-22.0, 0, 32.4), 20.0)
	await snap("mercer")
	await steal()
	await secs(2.0)
	await snap("owner")
	await fight(12.0)
	await snap("fight_end")


func steal() -> void:
	var t: Vehicle = main.session.traffic.target_car
	var side := -1.0 if t.door_pos(-1.0).z < t.door_pos(1.0).z else 1.0
	await walk_to(t.door_pos(side), 14.0, 0.75)
	face(t.global_position)
	await secs(0.4)
	await snap("at_coupe")
	Input.action_press("interact")
	await secs(1.2)
	await snap("breaking")
	await secs(2.0)
	Input.action_release("interact")


func fight(limit: float) -> void:
	var t := 0.0
	var n := 0
	while t < limit and Game.mode == Game.Mode.PLAY and p.car == null:
		var foe: Npc = main.session.crowd.nearest_in_front(p.global_position, p.forward(), 9.0, -1.0)
		if foe == null:
			break
		face(foe.global_position)
		if foe.dist_to_player() < 1.6:
			Input.action_release("fwd")
			await tap("punch")
			await secs(0.12)
			n += 1
			if n in [1, 3]:
				await snap("punch")
		else:
			Input.action_press("fwd")
		await secs(0.1)
		t += 0.3
	release()


## Fist fight close-ups: punch, block, shove, knock-out.
func brawl() -> void:
	await begin(1)
	p.place(Vector3(-10, 0.2, 32.0), PI * 0.5)
	var foe: Npc = main.session.crowd.spawn_at(Crowd.OWNER, "owner", Vector3(-13.5, 0.15, 32.0))
	foe._start_fight()
	await secs(1.2)
	face(foe.global_position)
	Input.action_press("block")
	await secs(1.0)
	await snap("block")
	Input.action_release("block")
	for i in 14:
		if not is_instance_valid(foe) or foe.state == Npc.S.DOWN:
			break
		face(foe.global_position)
		Input.action_press("punch")
		await secs(0.15)
		if i < 3:
			await snap("hit%d" % i)
		Input.action_release("punch")
		await secs(0.4)
		if i == 4:
			await tap("shove", 0.2)
			await snap("shove")
	await secs(1.2)
	face(foe.human.rag_pos(), -0.5)
	await snap("down")
	p.cam.pitch = -1.1
	await secs(0.5)
	await snap("feet")


## Steal the coupe and run from the police; measures frame rate during the chase.
## Benchmark only: keep patrol cars on the player's tail so every measured second is a real chase.
func _tail(count: int) -> void:
	var pol: Police = main.session.police
	var back := p.car.global_transform.basis.z if p.car else Vector3.BACK
	for u: Vehicle in pol.units.duplicate():
		if is_instance_valid(u) and u.global_position.distance_to(p.where()) > 40.0:
			pol.units.erase(u)
			main.session.traffic.remove(u)
	while pol.units.size() < count:
		var u := pol.spawn_unit(0.0)
		if u == null:
			return
		var k := pol.units.size()
		u.global_transform = Transform3D(p.car.global_transform.basis, p.where() + back * (9.0 + k * 7.0) + Vector3.UP * 0.1)
		u.linear_velocity = p.car.linear_velocity
		u.reset_physics_interpolation()


func chase() -> void:
	await begin(1)
	p.place(Vector3(-29.0, 0.2, 32.2), PI)
	await secs(1.0)
	await steal()
	await secs(2.2)
	await snap("in_car")
	measure(true)
	var v := p.car
	Input.action_press("brake") # back out of the parking space
	Input.action_press("left")
	await secs(1.1)
	release()
	var laps := [Vector3(-66, 0, 40), Vector3(-66, 0, -40), Vector3(0, 0, -40), Vector3(66, 0, -40), Vector3(66, 0, 40), Vector3(0, 0, 40)]
	var span := float(Settings.user_args.get("span", "45"))
	var t0 := Time.get_ticks_msec()
	var i := 0
	while (Time.get_ticks_msec() - t0) * 0.001 < span and p.car and Game.mode == Game.Mode.PLAY:
		_tail(2)
		await drive_to(laps[i % laps.size()], 14.0, 19.0)
		if i == 1:
			p.cam.toggle_view()
			await secs(0.6)
		if i < 7:
			await snap("chase%d" % i)
			for u in main.session.police.units:
				if is_instance_valid(u):
					print("     car condition %.2f" % main.session.mission.condition())
					print("     unit at %.0f m, speed %.1f, hp %.0f, driver %s" % [u.global_position.distance_to(p.where()), u.speed, u.hp, u.driver != null])
		if i == 3:
			p.cam.toggle_view()
		i += 1
		Game.set_wanted(3)
		p.hp = 100.0
		if is_instance_valid(v):
			v.hp = v.hp if Settings.user_args.has("norepair") else maxf(v.hp, 60.0)
	measure(false, "chase %s quality %d" % [str(get_viewport().size), Settings.quality])


## Arrest on foot, then death, then restart.
func bust() -> void:
	await begin(1)
	p.place(Vector3(-10, 0.2, 38.0), PI * 0.5)
	Game.set_wanted(1)
	main.session.police.spawn_unit(30.0)
	for i in 60:
		await secs(0.5)
		if i in [16, 30]:
			await snap("cops%d" % i)
		if Game.mode != Game.Mode.PLAY:
			break
	await secs(2.2)
	await snap("busted")
	main.menus._restart()
	await secs(2.0)
	p = main.session.player
	await snap("restarted")
	p.hurt(200.0)
	await secs(2.4)
	await snap("dead")
	main.menus._restart()
	await secs(2.0)
	p = main.session.player
	await snap("again")


## Delivery and ending, then free roam.
func finish() -> void:
	await begin(1)
	p.place(Vector3(-29.0, 0.2, 32.2), PI)
	await steal()
	await secs(2.0)
	Game.set_wanted(0)
	Game.heat = 0.0
	await secs(0.6)
	await snap("evaded")
	var ok := await drive_to(Vector3(0, 0, 2), 60.0, 11.0)
	print("  reached door: ", ok)
	await secs(2.0)
	await snap("ending")
	for i in 40:
		if Game.mode == Game.Mode.ENDED:
			break
		await tap("interact")
		await secs(0.15)
	await secs(0.5)
	await snap("ended")
	main._keep_driving()
	await secs(1.0)
	await snap("free")


## Run someone over, pull a driver out.
func mayhem() -> void:
	await begin(1)
	p.place(Vector3(16.0, 0.05, -14.0), PI)
	var tow: Vehicle = main.session.traffic.tow
	await walk_to(tow.door_pos(-1.0), 8.0, 0.6)
	face(tow.global_position)
	await secs(0.3)
	await tap("interact")
	await secs(1.5)
	await snap("tow")
	await drive_to(Vector3(30, 0, -40), 30.0, 9.0)
	var foe: Npc = main.session.crowd.spawn_at(Crowd.LOOKS[1], "ped", p.car.global_position - p.car.global_transform.basis.z * 16.0)
	foe.state = Npc.S.WAIT
	foe.timer = 20.0
	Input.action_press("gas")
	for i in 90:
		await get_tree().physics_frame
		if foe.state == Npc.S.DOWN:
			break
	await secs(0.25)
	await snap("runover")
	await secs(0.5)
	await snap("ragdoll")
	release()
	Input.action_press("brake")
	await secs(1.6)
	release()
	await tap("interact")
	await secs(1.0)
	await snap("on_foot")
	for v: Vehicle in main.session.traffic.cars:
		if is_instance_valid(v) and v.ai is TrafficDriver:
			v.hold()
			v.ai.set_physics_process(false)
			await secs(1.0)
			var d := v.door_pos(-1.0)
			p.place(Vector3(d.x, 0.1, d.z), 0.0)
			face(v.global_position)
			await secs(0.3)
			await snap("occupied")
			Input.action_press("interact")
			await secs(1.6)
			release()
			await snap("pulled")
			await secs(1.5)
			await snap("pulled2")
			break


## Times each step of bringing a car and a person into the world.
func spawncost() -> void:
	await begin(1)
	var tr: Traffic = main.session.traffic
	for i in 3:
		for kind: String in ["sedan", "van"]:
			var t0 := Time.get_ticks_usec()
			var vis := CarVisual.new()
			vis.setup(kind, Color.RED, 5)
			var t1 := Time.get_ticks_usec()
			vis.free()
			var v := tr.spawn(kind, Transform3D(Basis.IDENTITY, Vector3(90 + i * 4, .1, 90)), Color.BLUE, {"police": kind == "sedan"})
			var t2 := Time.get_ticks_usec()
			v.audio_on()
			v.make_spray()
			var t3 := Time.get_ticks_usec()
			var n := Npc.new()
			n.setup(main.session.crowd, Crowd.COP, "cop")
			var t4 := Time.get_ticks_usec()
			n.ride(v)
			var t5 := Time.get_ticks_usec()
			print("MEASURE %s visual %.1f spawn %.1f audio+spray %.1f npc %.1f ride %.1f ms" % [kind, (t1 - t0) / 1e3, (t2 - t1) / 1e3, (t3 - t2) / 1e3, (t4 - t3) / 1e3, (t5 - t4) / 1e3])
			await secs(0.3)


## Where does the frame go? Prints engine monitors for a few seconds of ordinary walking.
func perf() -> void:
	await begin(1)
	p.place(Vector3(-20, 0.2, 38.0), PI * 0.5)
	await secs(float(Settings.user_args.get("warm", "8")))
	measure(true)
	var cpu := 0.0
	var phy := 0.0
	var n := 0
	for i in 300:
		await get_tree().process_frame
		p.cam.yaw += 0.01
		cpu += Performance.get_monitor(Performance.TIME_PROCESS)
		phy += Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS)
		n += 1
	measure(false, "walk")
	print("MEASURE process %.2f ms physics %.2f ms  objects %d" % [cpu / n * 1000.0, phy / n * 1000.0, Performance.get_monitor(Performance.OBJECT_NODE_COUNT)])
	await snap("perf")


## Close look at the player's car from outside and from the seat, without police.
func cabin() -> void:
	await begin(1)
	main.session.mission.set_physics_process(false)
	p.place(Vector3(-29.0, 0.2, 32.2), PI)
	await steal()
	await secs(2.6)
	await snap("chase")
	p.cam.look = Vector2(1.5, 0.1)
	await secs(0.3)
	await snap("side")
	p.cam.look = Vector2(2.6, 0.0)
	await secs(0.3)
	await snap("front")
	p.cam.toggle_view()
	await secs(0.4)
	await snap("dash")
	Input.action_press("left")
	p.cam.look = Vector2(0.0, -0.35)
	await secs(0.5)
	await snap("wheel")
	Input.action_release("left")
	p.cam.look = Vector2(-1.2, 0.0)
	await secs(0.3)
	await snap("passenger")


## The real mission from theft to ending: outrun the police with no cheats, then deliver.
func escape() -> void:
	await begin(1)
	p.place(Vector3(-29.0, 0.2, 32.2), PI)
	await steal()
	await secs(1.6)
	Input.action_press("brake")
	Input.action_press("left")
	await secs(1.1)
	release()
	var laps := [Vector3(-66, 0, -40), Vector3(66, 0, -40), Vector3(66, 0, 40), Vector3(-66, 0, 40)]
	var t0 := Time.get_ticks_msec()
	for i in 14:
		if Game.wanted == 0 or p.car == null or Game.mode != Game.Mode.PLAY:
			break
		await drive_to(laps[i % 4], 12.0, 22.0, func() -> bool: return Game.wanted == 0)
		print("  [leg %d] t %.0f wanted %d heat %.2f unseen %.1f hp %.0f car %.0f speed %.0f units %d" % [i, main.session.mission.chase_time, Game.wanted, Game.heat, Game.unseen, p.hp, p.car.hp if p.car else 0.0, p.car.speed if p.car else 0.0, main.session.police.units.size()])
	await snap("lost_them")
	if p.car:
		var ok := await drive_to(Vector3(0, 0, 2), 50.0, 12.0)
		print("  reached door: ", ok, " mode ", Game.mode)
		Input.action_press("brake")
		await secs(0.5)
		release()
		await secs(1.4)
		await snap("handover")
		await secs(3.0)
		await snap("handover2")


## Numbers for the driving model on an empty street.
func handling() -> void:
	await begin(1)
	main.session.mission.set_physics_process(false)
	for v: Vehicle in main.session.traffic.cars.duplicate():
		if v != main.session.traffic.target_car:
			main.session.traffic.remove(v)
	main.session.traffic.set_process(false)
	var car: Vehicle = main.session.traffic.target_car
	car.locked = false
	car.has_alarm = false
	car.stolen = true
	car.wake()
	car.global_transform = Transform3D(Basis.looking_at(Vector3.RIGHT), Vector3(-120, 0.1, 41.8))
	car.reset_physics_interpolation()
	p.place(car.door_pos(-1.0), 0.0)
	await secs(0.3)
	p._enter(car)
	await secs(0.6)
	var x0 := car.global_position.x
	Input.action_press("gas")
	for i in 7:
		await secs(1.0)
		print("  [accel %ds] %.1f m/s, %.0f m, y %.2f, pitch %.1f" % [i + 1, car.speed, car.global_position.x - x0, car.global_position.y, rad_to_deg(car.rotation.x)])
	Input.action_release("gas")
	var b0 := car.global_position.x
	var s0 := car.speed
	Input.action_press("brake")
	var t := 0.0
	while car.speed > 0.5 and t < 8.0:
		await get_tree().physics_frame
		t += 1.0 / 60.0
	release()
	print("  [brake] from %.1f m/s: %.1f s, %.0f m" % [s0, t, car.global_position.x - b0])
	for hb: bool in [false, true]:
		car.global_transform = Transform3D(Basis.looking_at(Vector3.RIGHT), Vector3(20, 0.1, 41.8))
		car.linear_velocity = Vector3(12, 0, 0)
		car.angular_velocity = Vector3.ZERO
		car.reset_physics_interpolation()
		car.last_v = car.linear_velocity
		await secs(0.1)
		await drive_line(66.0 - 9.0)
		Input.action_press("right")
		Input.action_press("gas", 0.6)
		if hb:
			Input.action_press("handbrake")
		for i in 6:
			await secs(0.25)
			var nose := -car.global_transform.basis.z
			print("  [turn hb=%s %.2fs] heading %.0f slip angle %.0f speed %.1f pos (%.1f %.1f) roll %.1f" % [hb, (i + 1) * 0.25, rad_to_deg(atan2(nose.z, nose.x)), rad_to_deg(nose.signed_angle_to(car.linear_velocity.normalized(), Vector3.UP)), car.linear_velocity.length(), car.global_position.x, car.global_position.z, rad_to_deg(car.rotation.z)])
			if hb and i == 1:
				Input.action_release("handbrake")
		await snap("turn")
		release()
	# the promise: speed alone never starts a slide, Space alone brakes straight, Space with A or D slides
	for q: Array in [["fast, steering hard", 34.0, "right", false], ["fast, left right left", 34.0, "swerve", false], ["Space alone", 30.0, "", true], ["Space and D", 20.0, "right", true]]:
		car.global_transform = Transform3D(Basis.looking_at(Vector3.RIGHT), Vector3(-330, 0.1, 40.0))
		car.linear_velocity = Vector3(q[1], 0, 0)
		car.angular_velocity = Vector3.ZERO
		car.reset_physics_interpolation()
		car.last_v = car.linear_velocity
		car.drift = 0.0
		car.path = 0.0
		await secs(0.15)
		var worst := 0.0
		var slid := 0.0
		if q[3]:
			Input.action_press("handbrake")
		else:
			Input.action_press("gas")
		for i in 66:
			var side: String = q[2]
			if side == "swerve":
				side = "left" if (i / 22) % 2 == 0 else "right"
			for a: String in ["left", "right"]:
				if a == side:
					Input.action_press(a)
				else:
					Input.action_release(a)
			await get_tree().physics_frame
			worst = maxf(worst, absf(rad_to_deg(car.beta)))
			slid = maxf(slid, car.drift)
		print("  [%s] tail out %.0f deg, drift %.1f, speed %.0f to %.0f m/s" % [q[0], worst, slid, q[1], car.speed])
		release()



func drive_line(x: float) -> void:
	Input.action_press("gas", 0.35)
	while p.car.global_position.x < x:
		await get_tree().physics_frame
	Input.action_release("gas")


## Sweeps every lane at bumper height for colliders that should not be there.
func lanes() -> void:
	await begin(1)
	for v: Vehicle in main.session.traffic.cars.duplicate():
		main.session.traffic.remove(v)
	await secs(0.2)
	var space := main.get_world_3d().direct_space_state as PhysicsDirectSpaceState3D
	var probe := BoxShape3D.new()
	probe.size = Vector3(1.6, 0.5, 1.6)
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = probe
	q.collision_mask = 1
	for s: float in [-1.0, 1.0]:
		for off: float in [-3.6, -1.8, 1.8, 3.6]:
			for i in range(-140, 141):
				for spot: Vector3 in [Vector3(i, 0.6, s * City.CZ + off), Vector3(s * City.CX + off, 0.6, i * 0.8)]:
					q.transform.origin = spot
					var hit := space.get_rest_info(q)
					if hit:
						var id: int = hit.shape
						var body: Object = instance_from_id(hit.collider_id)
						var o: Object = body.shape_owner_get_owner(body.shape_find_owner(id))
						print("  [blocked] at %s by %s %s size %s" % [spot, o.get("name"), o.get("position"), o.shape.get("size") if o.get("shape") else ""])


## Bystanders see a crime, run, and phone it in; a patrol car should follow.
func witness() -> void:
	await begin(1)
	p.place(Vector3(-10.0, 0.2, 32.0), PI)
	for i in 2:
		main.session.crowd.spawn_at(Crowd.LOOKS[i], "ped", Vector3(-6.0 + i * 1.5, 0.15, 31.5))
	await secs(0.5)
	Game.crime(1.0, p.global_position)
	for i in 10:
		await secs(3.0)
		print("  [t%02d] heat %.2f wanted %d units %d sees %s" % [(i + 1) * 3, Game.heat, Game.wanted, main.session.police.units.size(), main.session.police.sees_player])
		for u: Vehicle in main.session.police.units:
			print("     unit at %s speed %.1f path %d clear %s driver %s" % [u.global_position.round(), u.speed, u.ai.path.size(), u.ai.clear_run, u.driver != null])


var near_ticks := 0.0
var all_ticks := 0.0
func _physics_process(_dt: float) -> void:
	if hardy and is_instance_valid(p):
		p.arrest = 0.0
		p.hp = maxf(p.hp, 60.0)
	if main == null or main.session == null or not is_instance_valid(main.session) or p == null:
		return
	all_ticks += 1.0
	for u: Variant in main.session.police.units:
		if is_instance_valid(u) and u.global_position.distance_to(p.where()) < 45.0:
			near_ticks += 1.0
			return


## Sprint view, chase camera and wheel-arch damage, with pictures.
func looks() -> void:
	await begin(1)
	main.session.mission.set_physics_process(false)
	p.place(Vector3(-20, 0.2, -32), PI * 0.5)
	Input.action_press("fwd")
	Input.action_press("sprint")
	for a: float in [0.0, -0.6, 0.5]:
		p.cam.pitch = a
		await secs(0.9)
		print("  [head] %.2f m in front of the eye" % (p.body.pose.head_at - p.cam.global_position).dot(p.forward()))
		await snap("sprint")
	release()
	var car: Vehicle = main.session.traffic.target_car
	car.locked = false
	car.has_alarm = false
	car.wake()
	car.global_transform = Transform3D(Basis.looking_at(Vector3.RIGHT), Vector3(-120, 0.1, 41.8))
	car.reset_physics_interpolation()
	p.place(car.door_pos(-1.0), 0.0)
	await secs(0.3)
	p._enter(car)
	await secs(1.0)
	await snap("still")
	Input.action_press("gas")
	await secs(4.0)
	await snap("fast")
	Input.action_press("left")
	Input.action_press("handbrake")
	await secs(0.5)
	await snap("slide")
	release()
	car.hold()
	car._impact(9.0, (car.global_transform.basis * Vector3(-1.0, 0, car.d.axles[0] / car.d.half_width)))
	await secs(1.0)
	p.cam.look = Vector2(-2.2, 0)
	await secs(0.4)
	await snap("arch")


## A picture of every generated block type from the street. --part=0/1 splits the set.
func tour() -> void:
	await begin(1)
	main.session.mission.set_physics_process(false)
	var part := int(Settings.user_args.get("part", "0"))
	for kind in ([int(Settings.user_args.kind)] if Settings.user_args.has("kind") else range(part * 7, mini(Block.KINDS, part * 7 + 7))):
		var cell := Vector2i(3, 0)
		while City.kind_at(cell) != kind or City.by_hand(cell):
			cell += Vector2i(0, 1)
		var o := City.cell_pos(cell)
		var turned := false
		p.place(o + Vector3(-52, 0.2, 43.0), 0.0)
		await secs(1.6)
		turned = main.city.cells[cell].node.basis.x.x < 0.0
		var s := -1.0 if turned else 1.0
		p.place(o + Vector3(-46 * s, 0.2, 44.0 * s), 0.0)
		await secs(0.6)
		face(o + Vector3(6 * s, 0, 14 * s), 0.09)
		await secs(1.0)
		await snap("kind%d" % kind)


## Flat out down one street and up an avenue, far from home: speed, frame times, nothing in the way, no edge.
func cruise() -> void:
	await begin(1)
	main.session.mission.set_physics_process(false)
	var car: Vehicle = main.session.traffic.target_car
	car.locked = false
	car.has_alarm = false
	car.stolen = true
	car.wake()
	car.global_transform = Transform3D(Basis.looking_at(Vector3.RIGHT), Vector3(90, 0.1, 41.8))
	car.reset_physics_interpolation()
	p.place(car.door_pos(-1.0), 0.0)
	await secs(0.3)
	p._enter(car)
	await secs(0.8)
	if not Settings.user_args.has("traffic"):
		for v: Vehicle in main.session.traffic.cars.duplicate():
			if is_instance_valid(v) and v.ai:
				main.session.traffic.remove(v)
		main.session.traffic.target = 0
	measure(true)
	var best := 0.0
	for leg: Vector3 in [Vector3(1, 0, 0), Vector3(0, 0, -1)]:
		var t := 0.0
		if leg.z != 0.0:
			car.global_transform = Transform3D(Basis.looking_at(leg), Vector3(City.avenue_x(car.global_position.x) + 1.8, 0.1, car.global_position.z))
			car.linear_velocity = Vector3.ZERO
			car.angular_velocity = Vector3.ZERO
			car.reset_physics_interpolation()
		while t < 14.0 and p.car:
			var lane := City.street_z(car.global_position.z) + 1.8 if leg.x != 0.0 else City.avenue_x(car.global_position.x) + 1.8
			var off := lane - car.global_position.z if leg.x != 0.0 else car.global_position.x - lane
			var f := -car.global_transform.basis.z
			var ang := f.signed_angle_to(leg, Vector3.UP) - clampf(off * 0.04, -0.2, 0.2)
			_axis("left", "right", clampf(ang * 1.5, -1.0, 1.0))
			_axis("gas", "brake", 1.0)
			for u: Vehicle in main.session.traffic.cars.duplicate():
				if is_instance_valid(u) and u.ai is TrafficDriver and not Settings.user_args.has("traffic"):
					main.session.traffic.remove(u)
			await get_tree().physics_frame
			t += 1.0 / 60.0
			best = maxf(best, car.speed)
			if int(t * 60.0) in [180, 420, 720]:
				print("  [cruise %.0fs] %.1f m/s at (%.0f %.0f)" % [t, car.speed, car.global_position.x, car.global_position.z])
				await snap("cruise")
		release()
	measure(false, "cruise")
	print("MEASURE top %.1f m/s, hp %.0f, blocks loaded %d" % [best, car.hp, main.city.cells.size()])


## Looks at one spot of a block type from close by: --kind= --at=x,z --to=x,z in block coordinates.
func spot() -> void:
	await begin(1)
	main.session.mission.set_physics_process(false)
	for job: String in (Settings.user_args.jobs as String).split("/"):
		var a := job.split_floats(",")
		var cell := Vector2i(3, 0)
		while City.kind_at(cell) != int(a[0]):
			cell += Vector2i(0, 1)
		p.place(City.cell_pos(cell), 0.0)
		await secs(0.5)
		var xf: Transform3D = main.city.cells[cell].node.transform
		p.place(xf * Vector3(a[1], 0.3, a[2]), 0.0)
		await secs(0.3)
		face(xf * Vector3(a[3], 0, a[4]), 0.06)
		await secs(1.2)
		await snap("spot")


func fences() -> void:
	await begin(1)
	p.place(Vector3(9.0, 0.2, -36.0), PI)
	for a: float in [PI, PI + 0.5]:
		p.cam.yaw = a
		await secs(0.8)
		await snap("fence")


## The edge of the map on foot and at full speed: closures hold, traffic and people stay in, city goes on behind.
func edge() -> void:
	await begin(1)
	main.session.mission.set_physics_process(false)
	for at: Vector3 in [Vector3(City.EX - 16.0, 0.2, 41.0), Vector3(City.EX, 0.2, City.EZ - 14.0), Vector3(-City.EX + 8.0, 0.2, -City.EZ + 8.0)]:
		p.place(at, 0.0)
		await secs(1.0)
		face(Vector3(City.EX + 15.0, 0, 40.0) if at.z < 100.0 and at.z > -100.0 else (Vector3(City.EX, 0, City.EZ + 15.0) if at.z > 0 else Vector3(-City.EX - 15.0, 0, -City.EZ)), 0.05)
		await secs(1.2)
		await snap("edge")
	Input.action_press("fwd")
	Input.action_press("sprint")
	await secs(6.0)
	release()
	await snap("on_foot")
	var car: Vehicle = main.session.traffic.target_car
	p.place(Vector3(City.EX - 118.0, 0.2, 34.5), 0.0)
	await secs(0.6)
	car.wake()
	car.global_transform = Transform3D(Basis.looking_at(Vector3.RIGHT), Vector3(City.EX - 110.0, 0.1, 41.8))
	car.linear_velocity = Vector3.ZERO
	car.angular_velocity = Vector3.ZERO
	car.reset_physics_interpolation()
	p.place(car.door_pos(-1.0), 0.0)
	await secs(0.3)
	p._enter(car)
	await secs(0.8)
	for v: Vehicle in main.session.traffic.cars.duplicate():
		if is_instance_valid(v) and v.ai:
			main.session.traffic.remove(v)
	main.session.traffic.target = 0
	Input.action_press("gas")
	await secs(3.4)
	await snap("approach")
	var top := 0.0
	for i in 330:
		await get_tree().physics_frame
		top = maxf(top, car.speed)
	release()
	print("MEASURE ram: top %.1f m/s, stopped at x %.1f (closure at %.1f), car hp %.0f" % [top, car.global_position.x, City.EX + 15.0, car.hp])
	await snap("rammed")
	car.global_transform = Transform3D(Basis(Vector3.BACK, PI), Vector3(City.EX - 60.0, 2.0, 41.8))
	car.linear_velocity = Vector3.ZERO
	car.reset_physics_interpolation()
	await secs(1.2)
	print("MEASURE rolled: up %.2f" % car.global_transform.basis.y.y)
	await secs(3.5)
	print("MEASURE righted: up %.2f height %.2f" % [car.global_transform.basis.y.y, car.global_position.y])
	var out: int = main.session.traffic.cars.filter(func(v: Variant) -> bool: return is_instance_valid(v) and not City.inside(v.global_position, 16.0)).size()
	print("MEASURE cars outside %d, player at %s, hp %.0f" % [out, p.where().round(), p.hp])


## Wheel arch before and after a hit, lit by a test lamp.
func arch() -> void:
	await begin(1)
	main.session.mission.set_physics_process(false)
	var car: Vehicle = main.session.traffic.target_car
	var b := car.global_transform.basis
	var wheel: Vector3 = car.global_transform * Vector3(-car.d.half_width, 0.5, car.d.axles[0])
	var lamp := OmniLight3D.new()
	lamp.light_energy = 6.0
	lamp.omni_range = 8.0
	main.add_child(lamp)
	lamp.global_position = wheel - b.x * 2.2 + Vector3.UP * 1.4
	var cam := Camera3D.new()
	cam.fov = 45.0
	main.add_child(cam)
	cam.look_at_from_position(wheel - b.x * 2.4 + b.z * 0.9 + Vector3.UP * 0.7, wheel)
	p.place(wheel - b.x * 5.0 + b.z * 4.0, 0.0)
	cam.make_current()
	await secs(1.5)
	await snap("before")
	for i in 3:
		car.visual.dent(Vector3(-car.d.half_width, 0.62, car.d.axles[0]), 0.2)
	await secs(0.5)
	await snap("after")


## Every car type from behind and from the side, lit so the cabin shows through the glass.
func seats() -> void:
	await begin(1)
	main.session.mission.set_physics_process(false)
	var cam := Camera3D.new()
	cam.fov = 38.0
	main.add_child(cam)
	var at := Vector3(18, 60, -15) # up in the clear air
	p.place(Vector3(14.6, 0.1, -15), 0.0)
	for o: Vector3 in [Vector3(-3, 4, 5), Vector3(4, 3, 3), Vector3(0, 2, -5)]:
		var l := OmniLight3D.new()
		l.light_energy = 7.0
		l.omni_range = 14.0
		main.add_child(l)
		l.global_position = at + o
	for kind: String in ["sedan", "coupe", "hatch", "suv", "van", "tow"]:
		var v := CarVisual.new()
		main.add_child(v)
		v.setup(kind, Color(.5, .5, .52), 3, Color(0, 0, 0, 0), 0.1)
		v.global_position = at
		for o: Vector3 in [Vector3(2.6, 2.1, 6.2), Vector3(5.6, 1.7, 2.4)]:
			cam.look_at_from_position(at + o, at + Vector3(0, 0.95, 0.5))
			cam.make_current()
			await secs(0.5)
			await snap(kind)
		v.queue_free()


## The alley around the auto glass shop, from both ends.
func alley() -> void:
	await begin(1)
	main.session.mission.set_physics_process(false)
	for a: Array in [[Vector3(0, 0.1, 14), Vector3(-1, 1, 0)], [Vector3(0, 0.1, -10), Vector3(-1, 1, 2)], [Vector3(2.5, 0.1, 2), Vector3(-4, 1, 2)], [Vector3(-2.5, 0.1, 2), Vector3(4, 1, 2)]]:
		p.place(a[0], 0.0)
		await secs(0.4)
		face(a[1], 0.03)
		await secs(0.8)
		await snap("alley")


# ---------------------------------------------------------------- the story

## Plays whole nights through real input: --play=story --nights=2,3 . Long empty drives are cut short unless --full is given.
var hardy := false      # nobody arrests or hurts the test driver

func story() -> void:
	hardy = true
	if Settings.user_args.has("album"):
		_album(float(Settings.user_args.album))
	var gauge := int(Settings.user_args.get("fps", "-1")) # frame rate of this step
	for n: String in str(Settings.user_args.get("nights", "1")).split(","):
		Game.night = int(n)
		await main.play(int(Settings.user_args.get("from", "0")))
		p = main.session.player
		await secs(1.0)
		var m: Mission = main.session.mission
		var t := 0.0
		var guard := 0
		var last := -1
		while Game.mode not in [Game.Mode.ENDED, Game.Mode.DEAD, Game.Mode.BUSTED] and guard < 900:
			guard += 1
			if m.step != last:
				last = m.step
				t = Game.stats.time
				if gauge >= 0 and m.step == gauge:
					await secs(1.5)
					measure(true)
				elif gauge >= 0 and m.step == gauge + 1:
					measure(false, "night %s step %d" % [n, gauge])
					gauge = -1
				print("  [night %s] step %d %s | %s" % [n, m.step, m.now().get("do", "-"), m.objective])
				if Settings.user_args.has("again") and m.step > 0 and m.now().has("cp"):
					m = await _die_and_return(m)
			p.hp = 100.0
			p.arrest = 0.0
			await _play_step(m, m.now())
			if m.step == last and Game.stats.time - t > 14.0 and Game.mode == Game.Mode.PLAY and Settings.user_args.has("why"):
				t = Game.stats.time
				print("     stuck: '%s' me %s car %s wanted %d prompt '%s' hold %.0f" % [m.objective, p.where().round(), p.car.kind if p.car else "-", Game.wanted, p.prompt, m.tasks.hold])
				for id: String in m.tasks.folk:
					var q: Variant = m.tasks.folk[id]
					if is_instance_valid(q):
						print("     who %s %s at %s goal %s pace %.1f stuck %.1f in %s" % [id, Npc.S.keys()[q.state], q.global_position.round(), q.goal.round(), q.pace, q.stuck, q.lies_in])
				for id: String in m.cars:
					var v: Variant = m.cars[id]
					if is_instance_valid(v):
						print("     auto %s at %s hp %.0f driver %s speed %.1f locked %s asleep %s" % [id, v.global_position.round(), v.hp, v.driver, v.speed, v.locked, v.freeze])
		if Game.mode == Game.Mode.DEAD:
			var t_: Vehicle = main.session.traffic.tow
			print("     failed with the truck at %s hp %.0f, me %s" % [t_.global_position.round(), t_.hp, p.where().round()])
		print("  [night %s] %s after %.0f s at step %d of %d %s" % [n, "FINISHED" if Game.mode == Game.Mode.ENDED else "FAILED mode %d" % Game.mode, Game.stats.time, m.step, m.steps.size() - 1, m.fail_text])
		await secs(0.5)
		if Settings.user_args.has("shots"):
			await snap("end%s" % n)


## A picture every few seconds, and none while the screen is black.
func _album(every: float) -> void:
	while true:
		await get_tree().create_timer(every).timeout
		if main.session and is_instance_valid(main.session) and Game.mode in [Game.Mode.PLAY, Game.Mode.CUTSCENE, Game.Mode.ENDED]:
			var img := get_viewport().get_texture().get_image()
			img.save_jpg("%s_n%02d_%02d_s%d.jpg" % [pre, Game.night, shot, main.session.mission.step], 0.85)
			shot += 1


## Back to the checkpoint this step has just set, the way the button does it. Everything has to be where it was.
func _die_and_return(m: Mission) -> Mission:
	var was: Dictionary = Mission.snap.duplicate(true)
	var step := m.step
	await main.play(step)
	p = main.session.player
	await secs(1.0)
	m = main.session.mission
	if m.step != step:
		print("BAD   came back at step %d instead of %d" % [m.step, step])
		return m
	var now := m.tasks.save_state(step)
	var bad := 0
	for part: String in ["in", "wanted", "carrying"]:
		if now[part] != was[part] and not (part == "wanted" and now.wanted > was.wanted):
			bad += 1
			print("BAD   %s was %s, is %s" % [part, was[part], now[part]])
	if was.has("hooked") and now.get("hooked") != was.hooked:
		bad += 1
		print("BAD   hook was %s, is %s" % [was.get("hooked"), now.get("hooked")])
	if (now.at as Vector3).distance_to(was.at) > 4.0:
		bad += 1
		print("BAD   player was at %s, is at %s" % [was.at, now.at])
	for id: String in was.cars:
		var a: Dictionary = was.cars[id]
		var b: Dictionary = now.cars.get(id, {"gone": true})
		if a.has("gone") != b.has("gone") and a.get("keep", true):
			bad += 1
			print("BAD   car %s: %s now %s" % [id, a.has("gone"), b.has("gone")])
		elif not a.has("gone") and not b.has("gone") and (a.plate != b.plate or a.driven != b.driven or ((a.t as Transform3D).origin.distance_to(b.t.origin) > 4.0 and not a.running and not a.driven)):
			bad += 1
			print("BAD   car %s: plate %d %d, driven %s %s, %.1f m off" % [id, a.plate, b.plate, a.driven, b.driven, a.t.origin.distance_to(b.t.origin)])
	for id: String in was.folk:
		var a: Dictionary = was.folk[id]
		var b: Dictionary = now.folk.get(id, {"gone": true})
		if a.has("gone") != b.has("gone") or (not a.has("gone") and (a.down != b.down or a["in"] != b["in"] or a.where != b.where or a.ride != b.ride or (a.ride != "" and a.seat != b.seat) or a.carried != b.carried)):
			bad += 1
			print("BAD   %s was %s, is %s" % [id, a, b])
	for id: String in was.goods:
		var a: Array = was.goods[id].map(func(e: Dictionary) -> String: return "%s %s" % [e["in"], e.where])
		var b: Array = now.goods.get(id, []).map(func(e: Dictionary) -> String: return "%s %s" % [e["in"], e.where])
		if a != b:
			bad += 1
			print("BAD   %s were %s, are %s" % [id, a, b])
	print("  %s checkpoint %d comes back" % ["ok" if bad == 0 else "BAD", step])
	return m


func _jump(v: Vehicle, at: Vector3, heading: Vector3) -> void:
	main.session.mission._move_car(v, Transform3D(Basis.looking_at(heading), at + Vector3.UP * 0.1))
	if v.hitch and v.hitch.load:
		v.hitch.axle = at - heading * 7.0


## Gets near a place: jumps to the street 45 m short of it, then drives the rest.
func _go(at: Vector3, close := 45.0) -> void:
	var v := p.car
	if v.global_position.distance_to(at) > close + 30.0 and not Settings.user_args.has("full"):
		var z := City.street_z(at.z)
		var from_left := at.x - close > -City.EX
		_jump(v, Vector3(at.x - close if from_left else at.x + close, 0, z + (1.8 if from_left else -1.8)), Vector3.RIGHT if from_left else Vector3.LEFT)
		await secs(0.4)
	await drive_to(at, 90.0, 13.0)


func _get_in(v: Vehicle) -> void:
	if v == main.session.traffic.tow and v.hitch.load == null and v.global_position.distance_to(p.where()) > 120.0:
		_jump(v, Vector3(p.where().x + 7.0, 0, City.street_z(p.where().z) + 1.8), Vector3.RIGHT)
		await secs(0.4)
	if p.car:
		await tap("interact")
		await secs(0.4)
	for side: float in [-1.0, 1.0, -1.0, 1.0]:
		var d := v.door_pos(side)
		p.place(Vector3(d.x, v.global_position.y + 0.2, d.z), 0.0)
		await secs(0.2)
		face(v.global_position)
		await secs(0.1)
		Input.action_press("interact")
		await secs(2.7 if v.locked or v.driver else 0.1)
		Input.action_release("interact")
		await secs(0.3)
		if p.car == v:
			break
		p.hp = 100.0
	for i in 40:
		if v.engine_on:
			break
		await secs(0.1)


func _play_step(m: Mission, s: Dictionary) -> void:
	var tow: Vehicle = main.session.traffic.tow
	match s.do:
		"call":
			p.place(Vector3(5.6, 0.2, -32.6), PI)
			face(main.city.payphone_pos)
			await secs(0.3)
			await tap("interact")
			for i in 90:
				if Game.mode == Game.Mode.PLAY:
					break
				await tap("interact")
				await secs(0.05)
			await secs(0.2)
		"enter":
			var v: Vehicle = tow if s.car == "" or s.car == "tow" else m._car(s.car, true)
			if s.car == "" and (s.get("not_tow", false) or s.get("fresh", false)):
				v = null
				for c: Vehicle in tr_cars():
					if c != tow and not c.is_police and c.driver == null and not c.d.has("dual_none") and c.get_instance_id() not in m.tasks.used and (v == null or c.global_position.distance_to(p.where()) < v.global_position.distance_to(p.where())):
						v = c
			await _get_in(v)
			await secs(0.2)
		"goto":
			if p.car == null or (s.has("car") and p.car != m._car(s.car)):
				var with: Vehicle = m._car(s.car, true) if s.has("car") else tow
				if not s.has("car"): # whatever has the people and the goods in it
					for x: Variant in m.tasks.folk.values() + m.tasks.goods.values().reduce(func(a: Array, b: Array) -> Array: return a + b, []):
						if is_instance_valid(x) and x.lies_in is Vehicle and x.lies_in.driver == null and not x.lies_in.hitched:
							with = x.lies_in
				await _get_in(with)
			if p.car == null:
				print("     could not get in")
				await secs(1.0)
				return
			var at: Vector3 = m._car_place(s.car_at) if s.has("car_at") else s.at
			if s.get("stop", false):
				Game.set_wanted(0)
			if s.get("badges", 0) > 0 or s.get("dark", false):
				p.car.lights_on = false
			if Garage.in_yard(at, 2.0):
				_jump(p.car, Vector3(18, 0, -23), Vector3.FORWARD)
				await secs(0.4)
			else:
				await _go(Vector3(at.x, 0, City.street_z(at.z)), 60.0)
			if s.get("stop", false):
				Input.action_press("brake")
				await secs(1.0)
				Input.action_release("brake")
			if m.now() == s and p.car and not s.has("car_at"):
				await drive_to(at, 12.0, 6.0)
			if m.now() == s and p.car and s.get("stop", false):
				Input.action_press("brake")
				await secs(1.0)
				Input.action_release("brake")
			if m.now() == s and p.car and s.get("need", "") != "any":
				await tap("interact")
				await secs(0.5)
				p.place(at + Vector3(0, 0.2, 3.0), 0.0)
				await secs(0.4)
		"steal":
			if m._car(s.car) == null:
				if p.car:
					await tap("interact")
					await secs(0.3)
				p.place(m._car_place(s.car) + Vector3(6, 0.2, -4), 0.0)
				await secs(0.5)
			await _get_in(m._car(s.car))
			await secs(0.3)
		"lose":
			Game.set_wanted(0)
			if s.has("car") and p.car != m._car(s.car):
				await _get_in(m._car(s.car))
			await secs(0.3)
		"deliver":
			var v := m._car(s.car)
			if p.car != v:
				await _get_in(v)
			Game.set_wanted(0)
			if s.at == Mission.ALLEY and not Settings.user_args.has("full"):
				_jump(v, Vector3(0, 0, 22), Vector3.FORWARD)
				await secs(0.4)
				await drive_to(s.at, 20.0, 8.0)
			elif s.at.z > Waterfront.WALL: # straight in through the gate
				_jump(v, Vector3(Waterfront.GATE, 0, Waterfront.WALL - 24.0), Vector3.BACK)
				await secs(0.5)
				await drive_to(s.at, 14.0, 9.0)
			else:
				await _go(Vector3(s.at.x, 0, City.street_z(s.at.z)))
				if m.now() == s:
					await drive_to(s.at, 12.0, 6.0)
			Input.action_press("brake")
			await secs(0.8)
			Input.action_release("brake")
			await secs(0.4)
		"hook":
			if p.car != tow:
				await _get_in(tow)
			var at := m._car_place(s.car)
			await _go(Vector3(at.x, 0, City.street_z(at.z)), 60.0)
			var v := m._car(s.car)
			var nose := v.global_transform * Vector3(0, 0, -v.d.length * 0.5)
			var way := -v.global_transform.basis.z
			_jump(tow, nose + way * (tow.d.length * 0.5 + 1.1), way)
			await secs(0.8)
			print("     hook offered: '", p.prompt, "'")
			await tap("shove")
			for i in 24:
				await secs(1.0)
				if m.now() != s or tow.hitch.load == null:
					break
		"drop":
			if p.car != tow:
				await _get_in(tow)
			if not s.get("hot", false):
				Game.set_wanted(0)
			var far := 0.0
			if s.at.z > -30.0 and s.at.z < 0.0 and s.at.x < 30.0: # the yard: in through the gate
				await _go(Vector3(18, 0, -40), 60.0)
				far = tow.hitch.load.global_position.distance_to(tow.global_position) if tow.hitch.load else -1.0
				await drive_to(s.at, 25.0, 6.0)
			else:
				await _go(Vector3(s.at.x, 0, City.street_z(s.at.z)), 90.0)
				far = tow.hitch.load.global_position.distance_to(tow.global_position) if tow.hitch.load else -1.0
			print("     towed car is %.1f m behind, tilt %.2f" % [far, tow.hitch.load.global_rotation.x if tow.hitch.load else 0.0])
			Input.action_press("brake")
			await secs(0.9)
			Input.action_release("brake")
			await secs(0.3)
		"beat":
			Game.set_wanted(0)
			if p.car:
				p.car.hold()
				Input.action_press("brake")
				await secs(1.0)
				Input.action_release("brake")
				await tap("interact")
				await secs(0.4)
			var up := m._standing()
			if up.size() > 0 and up[0].dist_to_player() > 4.0:
				p.place(up[0].global_position + Vector3(2.2, 0.2, 0.0), 0.0)
			await fight(6.0)
			print("     fighting: ", m._standing().map(func(n: Npc) -> String: return "%s hp %.0f at %.1f m" % [Npc.S.keys()[n.state], n.hp, n.dist_to_player()]), " car ", p.car != null, " stamina %.1f" % p.stamina)
			await secs(0.2)
		"board":
			Game.set_wanted(0)
			var v: Vehicle = m._car(s.car, true)
			if p.car != v:
				await _get_in(v)
			var at: Vector3 = m.mate.global_position if s.who is String else s.who
			if Garage.in_yard(at, 2.0):
				_jump(v, Vector3(18.0, 0, -20.0), Vector3.FORWARD)
			else:
				await _go(Vector3(at.x, 0, City.street_z(at.z) - 2.0 * signf(City.street_z(at.z) - at.z)), 40.0)
			Input.action_press("brake")
			await secs(4.0)
			Input.action_release("brake")
			print("     Danny is %.1f m away, state %d at %s goal %s stuck %.1f me %s" % [m.mate.global_position.distance_to(p.where()), m.mate.state, m.mate.global_position.round(), m.mate.goal.round(), m.mate.stuck, p.where().round()])
		"tail", "ram":
			Game.set_wanted(0)
			var v := m._car(s.car)
			if p.car == null:
				await _get_in(tow)
			if v.ai is Runner and m.tasks.t > 14.0 and not Settings.user_args.has("full"): # the middle of a long drive is like the rest of it
				if s.do == "ram":
					v.hp = minf(v.hp, 53.0)
				elif v.ai.stops.size() > 1:
					var to: Vector3 = v.ai.stops[-2]
					v.ai.stops.assign(v.ai.stops.slice(-1))
					_jump(v, to, (v.ai.stops[0] - to).normalized())
			var gap := v.global_position.distance_to(p.where())
			if gap > (75.0 if s.do == "tail" else 40.0) and absf(v.speed) > 5.0 and not Settings.user_args.has("full"): # this bot is no match for corners
				var f := -v.global_transform.basis.z
				_jump(p.car, v.global_position - f * (38.0 if s.do == "tail" else 14.0), f)
				p.car.linear_velocity = f * (v.speed + (0.0 if s.do == "tail" else 9.0))
				gap = v.global_position.distance_to(p.where())
			if m.tasks.fired.has("dark"):
				p.car.lights_on = false
			if s.do == "tail":
				if gap < 24.0:
					Input.action_press("brake")
					await secs(0.5)
					Input.action_release("brake")
				else:
					await drive_to(v.global_position, 0.7, 15.0 if gap > 45.0 else 10.0)
			else:
				p.car.hp = 100.0
				await drive_to(v.global_position + v.linear_velocity * 0.4 - v.global_transform.basis.z * 5.0, 0.5, 34.0)
				await secs(0.1)
				if gap < 11.0 and absf(p.car.speed) < 4.0: # wedged together: take another run at it
					var f := -v.global_transform.basis.z
					_jump(p.car, v.global_position - f * 13.0, f)
					p.car.linear_velocity = f * (absf(v.speed) + 10.0)
			if Engine.get_physics_frames() % 600 < 45 or p.car == null:
				print("     gap %.0f, his speed %.0f, his car %.0f, trouble %.1f, mine %s at %s" % [gap, v.speed, v.hp, m.trouble, p.car, p.where().round()])
		"end":
			if m.last_thing and p.cam.view == PlayerCamera.View.CINE and not m.last_thing.has_meta("seen"):
				m.last_thing.set_meta("seen", true)
				await secs(0.6)
				await snap("last")
			await tap("interact")
			await secs(0.1)
		_:
			await _play_task(m, s)


## A camera of its own, for pictures: from here, looking there.
var lens: Camera3D
func look_from(at: Vector3, to: Vector3, fov := 55.0) -> void:
	if lens == null:
		lens = Camera3D.new()
		main.add_child(lens)
		lens.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	lens.fov = fov
	lens.make_current()
	lens.look_at_from_position(at, to)


func hold(a: String, t: float) -> void:
	Input.action_press(a)
	await secs(t)
	Input.action_release(a)


func look_at_it(at: Vector3) -> void:
	var d := at - p.cam.eye.origin
	p.cam.yaw = atan2(-d.x, -d.z)
	p.cam.pitch = atan2(d.y, Vector2(d.x, d.z).length())


## Answers whatever is asked: rightly, or wrongly with --worst.
func answer(right: Array) -> bool:
	var q := Badge.me.quiz
	if q.is_empty():
		return false
	var worst := Settings.user_args.has("worst")
	for i in q.rows.size():
		if (q.rows[i] in right) != worst:
			await secs(0.3)
			await tap("view%d" % (i + 1))
			await secs(0.3)
			return true
	await tap("view1")
	await secs(0.3)
	return true


## The nights around the bank, and the bank itself.
func play_heist(c: Crime) -> void:
	var tow: Vehicle = main.session.traffic.tow
	var worst := Settings.user_args.has("worst")
	match c.kind:
		"plan":
			await _afoot(Warehouse.at(Hideout.PLAN.x + 1.0, Hideout.PLAN.y, Warehouse.HIGH))
			await tap("shove")
			await secs(0.4)
			await snap("plan")
			c.pick(str(Settings.user_args.get("way", "front")))
			await secs(0.3)
		"scout":
			for q: Array in c._things():
				if c.seen.has(q[0]) or c.over or c.done or (worst and c.seen.size() >= 2):
					continue
				var to := Bank.uv(q[1])
				var from := Vector2(3.4, 6.7) if q[0] == "g2" else Vector2(12.0, 5.0) if q[0] == "v" else Vector2(clampf(to.x, 4.0, 20.0), 6.4 if to.y < 4.0 else 2.6)
				await _afoot(Bank.at(from.x, from.y))
				for i in 25:
					look_at_it(c._things().filter(func(e: Array) -> bool: return e[0] == q[0])[0][1])
					await secs(0.1)
					if i == 8:
						await snap("scout")
				print("     looked at %s: %s" % [q[0], c.seen.has(q[0])])
			await _afoot(Bank.at(12.0, -4.0))
			await secs(0.3)
			await tap("shove")
			await secs(0.3)
		"blue":
			match c.stage:
				"cart":
					await _afoot(Badge.laundry() + Vector3(0.9, 0, 0))
					await hold("shove", 2.0)
				"door":
					await _afoot(c._at(12.0, 0.8))
					face(c._at(12.0, 4.0))
					await hold("fwd", 1.2)
				"desk":
					if not await answer(c.KNEES.map(func(q: Array) -> String: return q[1][0])):
						if not c.asked:
							await _afoot(c._at(11.6, 3.9))
							face(c.desk.global_position)
							await secs(0.6)
							await snap("desk")
						await secs(0.5)
				"file":
					for i in 5:
						if c.stage == "file" and i not in c.tried:
							await _afoot(c._at(14.29 + i * 0.62, 12.2))
							face(c._at(14.29 + i * 0.62, 13.4))
							await hold("shove", 2.0)
							if i == 1:
								await snap("records")
				"out":
					if not await answer(["It's raining, Sarge"]):
						if c.asked:
							await _afoot(c._at(12.0, -3.0))
						else:
							await _afoot(c._at(12.0, 4.4))
						await secs(1.4)
		"high":
			match c.stage:
				"climb", "mark":
					await _afoot(Bank.at(12.0, Halls.HOLE.position.y - 1.2, Halls.TOP))
					face(Bank.at(12.0, 9.0))
					await secs(0.4)
					await snap("roof")
					await hold("shove", 2.2)
				"line":
					if not await answer(["The green one"]):
						await _afoot(Bank.at(20.5, 11.6, Halls.TOP))
						face(Bank.at(20.5, 13.0))
						await tap("shove")
						await secs(0.5)
				"quiet":
					await secs(1.0)
				"down":
					await snap("line")
					await _afoot(Bank.at(12.0, 22.0, 0.0))
					await secs(0.5)
		"boat":
			match c.stage:
				"desk":
					if not await answer(["Four. And you never saw it", "Accordions"]):
						await _afoot(Waterfront.DESK + Vector3(0, 0, -0.8))
						face(Waterfront.DESK + Vector3(0, 0, 3))
						await secs(1.0)
						await tap("shove")
						await secs(0.5)
				"crane":
					if worst:
						if Crane.me.job.is_empty() and Crane.me.load != c.box:
							await secs(2.2)
							await _afoot(Waterfront.DESK + Vector3(0, 0, -0.8))
							await tap("shove")
						await secs(1.0)
					else:
						Crane.me.carry_at_once(c.box, CrimeBank.PAD)
						await secs(0.5)
				"car":
					var v: Vehicle = c.m._car("spare", true)
					var mouth: Vector3 = c.box.to_global(Vector3(0, 0, -c.box.size.z * 0.5 - 9.0))
					var into: Vector3 = c.box.global_basis.z
					if p.car != v and absf(c.box.to_local(v.global_position).x) > 1.6:
						await secs(2.5)
						await _get_in(v)
						_jump(v, mouth, into)
						await secs(0.5)
						for i in 480:
							var l: Vector3 = c.box.to_local(v.global_position)
							if l.z > -1.0 or p.car == null:
								break
							_axis("gas", "brake", 0.5 if v.speed < 4.0 else 0.0)
							await get_tree().physics_frame
						release()
						Input.action_press("brake")
						await secs(0.8)
						Input.action_release("brake")
						await snap("boxed")
					elif p.car == v:
						await tap("interact")
						await secs(1.0)
						print("     out of the car at ", c.box.to_local(p.global_position), " the car is at ", c.box.to_local(v.global_position))
					else:
						await _afoot(c.box.to_global(Vector3(0, 0, -c.box.size.z * 0.5 - 1.6)))
						await tap("shove")
						await secs(0.4)
				_:
					await secs(0.5)
		"bank":
			await play_bank(c)


func play_bank(c: CrimeBank) -> void:
	var tow: Vehicle = main.session.traffic.tow
	var b := Bank.me
	var worst := Settings.user_args.has("worst")
	c = main.session.mission.tasks.crime if c.story else c
	match c.stage:
		"bell":
			await _afoot(Bank.at(22.3, 15.2))
			face(Bank.at(22.3, 13.0))
			await hold("shove", 1.9)
		"drive":
			var v: Vehicle = c.unit if is_instance_valid(c.unit) else Badge.wheels()
			await _get_in(v)
			_jump(v, Bank.at(2.0, -7.0, 0.0), Bank.way(1, 0))
			await secs(0.6)
		"knock", "real":
			if not await answer(CrimeBank.ASK.map(func(q: Array) -> String: return q[1][0]) + [CrimeBank.REAL[1][0]]):
				if c.stage == "knock" and c.asked >= 0:
					await _afoot(Bank.at(12.0, -0.6))
					face(Bank.at(12.0, 3.0))
				elif c.stage == "real" and is_instance_valid(c.real_):
					if p.global_position.distance_to(c.real_.global_position) > 2.4 and c.asked != -2:
						p.place(c.real_.global_position + Bank.way(0, 1) * 1.7 + Vector3.UP * 0.2, 0.0)
						face(c.real_.global_position)
				await secs(0.5)
				if c.t < 1.5:
					await snap("front")
		"herd":
			await _afoot(Bank.at(5.0, 8.9))
			face(Bank.at(5.0, 12.0))
			await secs(0.6)
			await tap("shove")
			if c.t > 25.0:
				print("     not in yet: ", b.up().map(func(n: Npc) -> String: return "%s %s %s" % [Bank.uv(n.global_position), Npc.S.keys()[n.state], b.routes[n].path]))
				await secs(4.0)
		"climb", "sky":
			await _afoot(Bank.at(12.0, Halls.HOLE.position.y - 0.9, Halls.TOP))
			face(Bank.at(12.0, 9.0))
			await secs(0.3)
			await hold("shove", 7.4)
		"rope":
			await snap("rope")
			if Settings.user_args.has("climb"):
				await _afoot(Bank.at(12.0, Halls.HOLE.position.y - 0.7, Halls.TOP))
				face(Bank.at(12.0, 9.0))
				await secs(0.2)
				print("     prompt on the edge: '%s' '%s'" % [p.prompt, p.prompt_action])
				await tap("interact")
				await hold("back", 5.0)
				print("     down at ", Bank.uv(p.global_position), " y ", p.global_position.y)
			else:
				await _afoot(Bank.at(12.0, 8.9))
				await secs(0.3)
		"sneak":
			if worst: # straight into the light
				var seen := b.up()
				if not seen.is_empty():
					var g: Npc = seen[-1]
					p.place(g.global_position - g.global_basis.z * 2.0 + Vector3.UP * 0.1, 0.0)
				await secs(1.0)
				return
			for n: Npc in b.up():
				if n.state == Npc.S.WAIT:
					p.place(n.global_position + n.global_basis.z * 1.0 + Vector3.UP * 0.1, n.rotation.y)
					face(n.global_position)
					await secs(0.1)
					print("     behind a guard: '%s' cover %.2f" % [p.prompt, c.cover])
					n.take_hit(500.0, p.global_position, false, true)
					await secs(0.4)
			await _afoot(Bank.at(6.1, 12.6))
			await tap("shove")
			await secs(0.3)
		"wall":
			if c.plate.stage == "pull" and c.brake:
				if p.car != tow:
					await _get_in(tow)
				await hold("shove", 1.3)
			else:
				var was := c.kind
				c.plate.kind = "rip"
				await play_crime(c.plate)
		"fight":
			var up := c._awake()
			if up.size() > 0:
				if p.car:
					await tap("interact")
					await secs(0.6)
				var n: Npc = up[0]
				if n.dist_to_player() > 3.0:
					p.place(n.global_position + Vector3(1.6, 0.2, 0), 0.0)
				await snap("guards")
				await fight(5.0)
				if is_instance_valid(c) and c.t > 40.0 and is_instance_valid(n):
					n.take_hit(500.0, p.global_position, false, true)
			await secs(0.2)
		"vault":
			await _afoot(Bank.at(12.0, 9.3))
			face(Bank.at(12.0, 12.0))
			await secs(0.3)
			await tap("shove")
			await secs(1.4)
			if Settings.user_args.has("nights") == false:
				await hold("shove", 14.0)
			await snap("vault")
			await _afoot(Bank.at(12.0, 11.4))
			await secs(0.3)
		"load":
			if c.t < 8.0 or (not c.story and c.left > 0 and c.clock > 25.0):
				if c.t > 8.0:
					await secs(3.0) # as long as the walk takes somebody
				await _afoot(Bank.at(12.0, 12.4))
				face(Bank.at(12.0, 16.0))
				await tap("shove")
				await secs(0.6)
				await snap("bag")
				await _afoot(c._tail())
				face(tow.global_position)
				await secs(0.2)
				await tap("shove")
				await secs(0.3)
				print("     bags on the truck: %d, clock %.0f" % [c.bags, c.clock])
			elif c.bags < (4 if worst else 11) and c.t < 70.0:
				await secs(2.0)
				if int(c.t) % 12 < 2:
					look_from(Bank.at(16.5, 20.0, 2.6), Bank.at(12.0, 13.0, 1.0), 60.0)
					await snap("crew")
					p.cam.make_current()
			else:
				print("     leaving with %d after %.0f s, clock %.0f" % [c.bags, c.t, c.clock])
				await _get_in(tow)
				await secs(0.4)
				_jump(tow, Bank.at(2.0, 40.0 - 6.0, 0.0), Bank.way(1, 0))
				await secs(0.6)
		"run":
			await _in_car(tow)
			if c.t < 1.0:
				await secs(1.0)
				look_from(tow.to_global(Vector3(4.6, 3.6, 5.2)), tow.to_global(Vector3(0, 1.2, 0.6)), 50.0)
				await snap("load")
				p.cam.make_current()
			p.arrest = 0.0
			tow.hp = maxf(tow.hp, 50.0)
			if c.t < 22.0:
				var x := City.street_z(p.where().z)
				if c.t < 1.5:
					_jump(tow, Vector3(p.where().x, 0, x + 1.8), Vector3.RIGHT)
				await drive_to(Vector3(p.where().x + 80.0, 0, x + 1.8), 3.0, 24.0)
				if p.prompt.begins_with("Throw") and (c.story or not c.has_meta("threw")):
					c.set_meta("threw", true)
					await tap("shove")
					print("     threw one: %d left, speed %.1f" % [c.bags, tow.speed])
					look_from(tow.global_position + Vector3(9, 3.0, 5), tow.global_position + Vector3(-7, 0.5, 0), 70.0)
					await secs(0.5)
					await snap("throw")
					p.cam.make_current()
			elif c.story:
				_jump(tow, Vector3(Waterfront.GATE, 0, Waterfront.WALL - 26.0), Vector3.BACK)
				await secs(0.4)
				await drive_to(Vector3(Waterfront.GATE, 0, Waterfront.WALL + 16.0), 12.0, 10.0)
			else:
				Game.set_wanted(0)
				await secs(0.4)
		"home":
			Game.set_wanted(0)
			_jump(tow, Vector3(17, 0, -19), Vector3.FORWARD)
			await secs(1.0)
		"back":
			await _in_car(tow)
			_jump(tow, c._mouth(8.0), -c.box.global_basis.z)
			await secs(1.0)
		"fill":
			await _afoot(c._mouth(0.8))
			face(c.box.global_position)
			while c.stage == "fill" and not c.over:
				await hold("shove", 0.65)
				await secs(0.05)
			await snap("fill")
		"trick":
			await _afoot(c._mouth(1.8) + c.box.global_basis.x * 1.2)
			face(c.box.global_position)
			for i in 40:
				if not worst and p.prompt.begins_with("Shut"):
					await snap("trick")
					await tap("shove")
					break
				await secs(0.5)
				if c.stage != "trick":
					break
		"scrap":
			var s := c.m.tasks.who("sal")
			if s and s.state != Npc.S.DOWN:
				if s.dist_to_player() > 3.0:
					p.place(s.global_position + Vector3(1.6, 0.2, 0), 0.0)
				await snap("scrap")
				await fight(5.0)
				if c.t > 30.0:
					s.take_hit(500.0, p.global_position, false, true)
			elif s:
				await _afoot(c._mouth(0.8))
				await secs(0.6)
				if p.prompt.begins_with("Roll"):
					await tap("shove")
				else:
					print("     Sal lies at ", c.box.to_local(s.lying_at()), " prompt ", p.prompt)
					s.global_position = c._mouth(1.5)
					await secs(1.0)
		"shut":
			await _afoot(c._mouth(4.0))
			await secs(1.0)
			await tap("shove")
		"lift", "sail":
			look_from(c.box.global_position + Vector3(-16, 7, -20), c.box.global_position + Vector3(0, 4, 4), 65.0)
			await snap("ship")
			p.cam.make_current()
			await secs(4.0)
		_:
			await secs(0.5)


## Out of the car, standing still, near a place.
func _afoot(at: Vector3, yaw := 0.0) -> void:
	if p.car:
		p.car.hold()
		await secs(0.2)
		await tap("interact")
		await secs(0.4)
	p.place(at + Vector3.UP * 0.2, yaw)
	await secs(0.2)


## What a load goes into, for this bot: the named car, the one it came in, or the nearest that stands about.
func _box(m: Mission, s: Dictionary, near: Vector3) -> Vehicle:
	if s.get("in", "any") not in ["any", "wheels"]:
		return m._car(s.in, true)
	var best: Vehicle = main.session.traffic.tow
	for v: Vehicle in main.session.traffic.cars:
		if is_instance_valid(v) and v.keep and v.driver == null and (v.d.has("hold") or v.d.has("bed")) and v.global_position.distance_to(near) < best.global_position.distance_to(near) - 2.0:
			best = v
	return best


func _put_in(m: Mission, x: Node3D, v: Vehicle, where: Variant) -> bool:
	var h: Haul = p.haul
	if x == h.thing or x == h.who:
		h.drop()
	var list: Array = where if where is Array else [where] if where != "" else ["back", "bed", "seat", "front"]
	for w: String in list:
		if (w == "back" and (not v.d.has("hold") or v.d.has("bed"))) or (w == "bed" and not v.d.has("bed")) or (w == "seat" and not v.d.has("bench")):
			continue
		if x is Npc:
			if h._free_place({"node": v, "where": w}) >= 0:
				m.tasks._put(x, v, w)
				return true
		elif m.tasks._stow(x, v, w):
			return true
	return false


func _in_car(any: Vehicle = null) -> void:
	if p.car == null:
		var v: Vehicle = any if any else main.session.traffic.tow
		if v.global_position.distance_to(p.global_position) > 60.0:
			_jump(v, Vector3(p.global_position.x + 6.0, 0, City.street_z(p.global_position.z) + 1.8), Vector3.RIGHT)
			await secs(0.3)
		await _get_in(v)


func _play_task(m: Mission, s: Dictionary) -> void:
	var tow: Vehicle = main.session.traffic.tow
	var k: Tasks = m.tasks
	match s.do:
		"load":
			var list := k._list(s)
			var todo := list.filter(func(x: Node3D) -> bool: return not k._stowed(x, s))
			if list.is_empty() or (todo.is_empty() and k.made.has(s.get("what", ""))):
				await _afoot(m.marker + Vector3(2.5, -1.3, 0) if k.made.has(s.get("what", "")) else k._spec_place(s) + Vector3(2.5, 0, 0))
				await secs(0.5)
				return
			if todo.is_empty():
				await secs(0.5)
				return
			var x: Node3D = todo[0]
			var v := _box(m, s, Tasks._place_of(x))
			if v == tow and v.global_position.distance_to(Tasks._place_of(x)) > 40.0 and p.car == null and v.hitch.load == null:
				_jump(v, Vector3(Tasks._place_of(x).x + 9.0, 0, City.street_z(Tasks._place_of(x).z) + 1.8), Vector3.RIGHT)
			await _afoot(Tasks._place_of(x) + Vector3(0, 0, 1.2))
			if x is Npc and x.state != Npc.S.DOWN:
				print("     ", s.who, " is ", Npc.S.keys()[x.state])
				k._out_cold(x, x.global_position)
			var ok := _put_in(m, x, v, s.get("where", ""))
			await secs(0.6)
			if not ok:
				print("BAD   no room for %s in the %s" % [x, v.kind])
				await secs(3.0)
			v.visual.doors().shut_all()
		"unload":
			var list := k._list(s)
			for x: Node3D in list:
				if k._there(x, s):
					continue
				var v: Variant = x.lies_in
				if v is Vehicle and v.global_position.distance_to(s.at) > 25.0:
					if v.hitched:
						v = tow
					await _get_in(v)
					await _go(Vector3(s.at.x, 0, City.street_z(s.at.z)))
				await _afoot(s.at + Vector3(0, 0, 1.0))
				if x is Npc:
					if x.state == Npc.S.DOWN:
						if p.haul.who != x:
							p.haul.pick(x)
						await secs(0.4)
						p.haul.drop()
				else:
					if p.haul.thing != x:
						x.lies_in = null
						p.haul.take(x)
					await secs(0.4)
					p.haul.drop()
				await secs(0.8)
			await secs(0.3)
		"take":
			var at := m._car_place(s.near) if s.has("near") else k._spec_place(s)
			await _afoot(at + Vector3(0, 0, 3.4))
			if s.has("not"):
				var no := k.cargo(s.not, true)
				no[0].lies_in = null
				p.haul.take(no[0])
				await secs(0.4)
				p.haul.drop()
				await secs(0.3)
			var c := k.cargo(s.what, true)
			if c.is_empty():
				print("BAD   no ", s.what)
				await secs(2.0)
				return
			await _afoot(c[0].global_position + Vector3(0, -0.4, 1.5))
			c[0].lies_in = null
			p.haul.take(c[0])
			await secs(0.5)
		"search":
			for id: String in [s.cars[0], s.cars[-1], s.right]:
				var v: Vehicle = m._car(id, true)
				await _afoot(v.to_global(Vector3(0, 0, v.d.length * 0.5 + 1.0)))
				p.haul.open_part(v, "trunk", true)
				await secs(0.6)
				if m.now() != s:
					return
		"plates":
			var v: Vehicle = k.any_car if s.car == "any" else m._car(s.car, true)
			if not p.plates.carrying:
				var from: Vehicle = m._car(s.from, true) if s.has("from") else null
				if from == null:
					for c: Vehicle in main.session.traffic.cars:
						if c != v and c != tow and c.driver == null and not c.is_police and c.linear_velocity.length() < 0.2 and (from == null or c.global_position.distance_to(p.where()) < from.global_position.distance_to(p.where())):
							from = c
				await _behind_and_hold(from)
				if not p.plates.carrying:
					print("     no plates off the ", from.kind, ": '", p.prompt, "'")
					return
			await _behind_and_hold(v)
			if m.now() == s:
				print("     plates did not go on: '", p.prompt, "'")
		"hide":
			var v := p.car
			if s.has("car") and v != m._car(s.car):
				await _get_in(m._car(s.car))
				v = p.car
			if v:
				_jump(v, Vector3(0, 0, 8), Vector3.FORWARD)
				v.lights_on = false
				v.hold()
				Input.action_press("handbrake")
			else:
				p.place(Vector3(0, 0.2, 10), 0.0)
			await secs(1.0)
			for i in 60:
				if m.now() != s or Game.mode != Game.Mode.PLAY:
					break
				await secs(0.5)
			Input.action_release("handbrake")
			if m.now() == s:
				print("     not hidden: ", k.hold, " seen ", main.session.police.sees_player, " hidden ", main.session.police.hidden())
		"snatch":
			await _in_car(tow)
			if p.car != tow:
				await _get_in(tow)
			var v := m._car(s.car, true)
			if tow.hitch.load == null:
				_jump(tow, v.global_position - v.global_basis.z * (v.d.length * 0.5 + tow.d.length * 0.5 + 0.5), -v.global_basis.z)
				tow.linear_velocity = v.linear_velocity
				tow.hitch.attach(v, -1.0, true)
			Input.action_press("brake")
			await secs(1.5)
			Input.action_release("brake")
		"defend":
			await _afoot(p.where())
			var up := m._standing()
			if up.size() > 0:
				if up[0].dist_to_player() > 4.0:
					p.place(up[0].global_position + Vector3(2.2, 0.2, 0.0), 0.0)
				p.hp = 100.0
				await fight(4.0)
			await secs(0.2)
		"escort":
			if s.car == "any":
				await _in_car(_box(m, {}, p.where()))
			elif p.car != m._car(s.car):
				await _get_in(m._car(s.car))
			if not s.get("hot", false):
				Game.set_wanted(0)
			await _go(Vector3(s.at.x, 0, City.street_z(s.at.z)), 90.0)
			await drive_to(s.at, 10.0, 6.0)
			await _halt()
		"talk":
			await tap("interact")
			await secs(0.1)
		"follow":
			var n := k.who(s.who, true)
			if p.car:
				await _afoot(n.global_position + Vector3(16, 0, 0))
			p.place(n.global_position + Vector3(16, 0.2, 0), 0.0)
			await secs(1.0)
		"catch":
			if s.has("car"):
				var v := m._car(s.car)
				if v and v.global_position.distance_to(p.where()) > 24.0:
					var f := -v.global_basis.z
					_jump(p.car, v.global_position - f * 14.0, f)
					p.car.linear_velocity = f * v.speed
				p.car.hp = 100.0
				if v:
					await drive_to(v.global_position, 0.6, 14.0)
				await secs(0.05)
			else:
				var n := k.who(s.who, true)
				await _afoot(n.global_position + Vector3(3.0, 0, 0))
				await walk_to(n.global_position, 3.0, 0.8, true)
		"race":
			await _in_car(m._car("mine") if m._car("mine") else null)
			if t0(m) < 4.0:
				await secs(4.2)
			if not k.spots.is_empty():
				_jump(p.car, k.spots[0] + Vector3(-9.0, 0, 1.8), Vector3.RIGHT)
				await drive_to(k.spots[0], 2.0, 8.0)
			await secs(0.2)
		"convoy":
			for id: String in s.cars:
				var v := m._car(id)
				if v and not k.opened.has(id):
					if v.global_position.distance_to(p.where()) > 40.0:
						_jump(p.car, v.global_position + v.global_basis.z * 14.0, -v.global_basis.z)
					v.hp = 40.0
					await secs(2.0)
					return
			await secs(0.3)
		"crime":
			if k.crime:
				await play_crime(k.crime)
			else:
				await secs(0.2)


func tr_cars() -> Array:
	return main.session.traffic.cars.filter(func(v: Variant) -> bool: return is_instance_valid(v) and v.ai == null)


func t0(m: Mission) -> float:
	return m.tasks.t


func _behind_and_hold(v: Vehicle) -> void:
	var at := v.to_global(Vector3(0, 0, v.d.length * 0.5 + 0.8))
	await _afoot(at)
	face(v.global_position)
	await secs(0.2)
	Input.action_press("shove")
	await secs(2.2)
	Input.action_release("shove")
	await secs(0.2)


## One turn at a crime, whatever stage it is in. The same for the story and for Free Roam.
## A save from before the forty nights: --savefile=yold. Then the odd moments: somebody comes round in the trunk during a chase, a story car stuck
## on its roof, and a full trunk that comes back full.
func oldsave() -> void:
	assert(Settings.user_args.has("savefile"))
	var c := ConfigFile.new()
	c.set_value("story", "reached", 11)
	c.set_value("roam", "cash", 1234)
	c.set_value("roam", "truck", {"engine": 2, "snatch": 1})
	c.set_value("roam", "garage", [{"kind": "coupe", "color": Color.RED, "opts": {}, "hp": 80.0}])
	c.set_value("roam", "yard", [{"kind": "sedan", "color": Color.GRAY, "opts": {}, "hp": 90.0, "at": Vector3(10, 0, -20), "yaw": 0.0}])
	c.set_value("city", "known", 0.3)
	c.save(Save._path())
	Save.read = false
	Save.fetch()
	check("night 11 is open and nothing else is lost", Save.reached == 11 and Save.cash == 1234 and Garage.level("engine") == 2 and Garage.level("snatch") == 1 and Save.garage.size() == 1 and Save.yard.size() == 1)
	check("nothing new is there yet", Save.heat.is_empty() and Save.blocks.is_empty() and Save.parts.is_empty() and Garage.level("second") == 0)
	check("Sal is paid", Nights.owed(11) == 0 and Nights.debt(14)[1] == 55000 and Nights.owed(25) == 0)
	await _free_roam()
	check("the garage and the yard are filled", main.session.traffic.cars.filter(func(v: Vehicle) -> bool: return v.has_meta("slot") or v.has_meta("yard")).size() == 2)
	Save.night_done(11)
	Save.keep()
	Save.read = false
	Save.fetch()
	check("it is kept", Save.reached == 12 and Save.cash == 1234)
	for n in range(12, 41):
		Save.night_done(n)
	check("nights 26 to 40 paid $%d into the pocket" % (Save.cash - 1234), Save.cash - 1234 == Nights.LIST.slice(25).reduce(func(sum: int, d: Dictionary) -> int: return sum + int(d.pay), 0))
	var had := Save.cash
	Save.night_done(30)
	check("and once only", Save.cash == had and Save.reached == 41)


func oddities() -> void:
	hardy = true
	Game.night = 14
	await main.play(3)
	p = main.session.player
	await secs(0.6)
	var m: Mission = main.session.mission
	for go in 40:
		if m.tasks.who("vince") and m.tasks.who("vince").lies_in:
			break
		await _play_step(m, m.now())
	var n := m.tasks.who("vince")
	if n == null or n.lies_in == null: # from the step before, then
		await main.play(2)
		p = main.session.player
		m = main.session.mission
		await secs(0.6)
		for go in 40:
			if m.step > 2:
				break
			await _play_step(m, m.now())
		n = m.tasks.who("vince")
	var v: Vehicle = n.lies_in
	check("he is in the %s" % v.kind, true)
	if p.car != v:
		await _get_in(v)
	Game.set_wanted(2)
	n.pinned = false # story people normally sleep until the story wakes them
	n.out_for = 0.5
	await drive_to(p.where() + Vector3(80, 0, 0), 5.0, 14.0)
	await secs(6.0)
	check("awake in a shut trunk during a chase, and still in it", is_instance_valid(n) and n.lies_in == v and n.awake)
	check("the night goes on", Game.mode == Game.Mode.PLAY and m.step == 3)
	Game.set_wanted(0)
	Game.night = 1
	await main.play(4)
	p = main.session.player
	await secs(0.6)
	m = main.session.mission
	v = m._car("mark", true)
	m._move_car(v, Transform3D(Basis(Vector3.FORWARD, PI), v.global_position + Vector3(0, 1.6, 0)))
	await secs(9.0)
	check("a story car on its roof gets back on its wheels or ends the night (up %.1f, mode %d, '%s')" % [v.global_basis.y.y if is_instance_valid(v) else 9.0, Game.mode, m.fail_text], Game.mode == Game.Mode.DEAD or v.global_basis.y.y > 0.8)


## The second tow truck: bought, standing clear in the yard, taken out, recognised on its own account, and the other one fetched home.
func second() -> void:
	await _free_roam()
	var tr: Traffic = main.session.traffic
	var g: Garage = main.session.mission.garage
	Save.cash = 7000
	check("bought", g.upgrade("second") and Save.cash == 500 and is_instance_valid(tr.spare))
	await secs(1.0)
	var old := tr.tow
	var new := tr.spare
	check("stands on the ground in the yard, %s" % new.global_position.round(), Garage.in_yard(new.global_position) and absf(new.global_position.y) < 0.5 and new.global_basis.y.y > 0.98)
	check("not against another car", tr.cars.all(func(v: Vehicle) -> bool: return v == new or not Garage.touch(new.global_position, 0.0, Garage.half_of("tow"), v.global_position, v.global_rotation.y, Garage.half_of(v.kind))))
	Save.known = 0.8
	Save.known2 = 0.0
	await _get_in(new)
	check("the one he sits in is the one that counts", p.car == new and tr.tow == new and tr.spare == old)
	check("the city knows the other one", Save.known < 0.05 and Save.known2 > 0.7)
	old.hp = 0.0
	_jump(new, Vector3(-300, 0, City.street_z(0.0) + 1.8), Vector3.LEFT)
	_jump(old, Vector3(300, 0, City.street_z(0.0) + 1.8), Vector3.LEFT)
	await secs(2.0)
	check("the wreck is home and whole", Garage.in_yard(old.global_position) and old.hp > 99.0)
	var v := tr.spawn("sedan", Transform3D(new.global_basis, new.global_position - new.global_basis.z * -8.0), Color.GRAY, {"open": true})
	await secs(0.3)
	new.hitch.attach(v, -1.0, true)
	await secs(0.8)
	check("it tows", new.hitch.load == v and v.hitched)
	_jump(new, Vector3(18, 0, -40), Vector3.RIGHT)
	await secs(0.6)
	await _get_in(old)
	check("back in the first one, the car let down", tr.tow == old and not v.hitched and Save.known > 0.7)


## The eight crimes and the runs in Free Roam: --kind=rip --way=finish, fail, walk or chase; --times=3 for other ones of the kind.
## Whatever the way out, the street has to be as it was: nobody waiting, no car held, no goods, no marker and no clock.
func roamcrime() -> void:
	hardy = true
	await _free_roam()
	var m: Mission = main.session.mission
	var cr: Crimes = m.crimes
	var kind := str(Settings.user_args.get("kind", "rip"))
	for way: String in str(Settings.user_args.get("way", "finish")).split(","):
		for go in int(Settings.user_args.get("times", "1")):
			await _one_crime(m, cr, kind, way, go)
	Game.set_wanted(0)


func _one_crime(m: Mission, cr: Crimes, kind: String, way: String, go: int) -> void:
	set_meta("said", "")
	remove_meta("mule")
	Save.heat.clear()
	Save.waiting.clear()
	cr.rest = 0.0
	Game.set_wanted(0)
	cr._look_round()
	var tr: Traffic = main.session.traffic
	if p.car:
		p._exit_car()
	var list := cr.spots.filter(func(s: Dictionary) -> bool: return s.kind == kind)
	if list.is_empty():
		print("BAD   no %s anywhere" % kind)
		return
	var s: Dictionary = list[go % list.size()]
	var out: Vector3 = s.get("out", Vector3.ZERO)
	if kind == "chop":
		var it := tr.spawn("sedan", Transform3D(Basis.IDENTITY, Garage.BENCH + Vector3(4.4, 0.0, 1.5)), Color.DARK_RED, {"open": true})
		it.keep = true
		await secs(0.5)
	p.place((s.at as Vector3) + out * (1.0 if kind != "chop" else 0.0) + Vector3.UP * 0.2, 0.0)
	await secs(2.0)
	p.place((s.at as Vector3) + out * 1.4 + Vector3.UP * 0.2, 0.0)
	await secs(0.3)
	var cash := Save.cash
	if way == "chase" and kind != "chop":
		Game.set_wanted(2)
		await secs(0.3)
		await tap("shove")
		await secs(0.4)
		print("%s  %s with the police about: '%s'" % ["  ok" if cr.active == null and p.prompt.begins_with("Nobody deals") else "BAD ", kind, p.prompt])
		Game.set_wanted(0)
		await secs(0.4)
	var offer := p.prompt
	await tap("shove")
	await secs(0.5)
	if cr.active == null:
		print("BAD   %s would not start, prompt '%s'" % [kind, p.prompt])
		return
	var c := cr.active
	var folk: Array = []
	var autos: Array = []
	var start: float = Game.stats.time
	if way == "chase":
		Game.set_wanted(2)
	for i in 700:
		if not is_instance_valid(c) or cr.active != c or Game.mode != Game.Mode.PLAY:
			break
		for n: Variant in c.people:
			if n not in folk:
				folk.append(n)
		for v: Variant in c.cars:
			if v not in autos:
				autos.append(v)
		var busy: bool = c.age > (8.0 if way == "walk" else 25.0) or c.stage not in ["find", "hook", "wait", "get", "load", "tow", "round", ""]
		if way == "walk" and busy or way == "fail" and busy and kind in ["protection", "smuggle", "scam"]:
			if p.car:
				p._exit_car()
			var far := City.held(p.where() + Vector3(500 if p.where().x < 0 else -500, 0, 0))
			for w in 80:
				p.place(Vector3(far.x, 0.3, City.street_z(far.z)), 0.0)
				await secs(0.5)
				if cr.active != c:
					break
			if cr.active == c:
				cr.drop("Called off")
			break
		if way == "fail" and busy:
			match kind:
				"rip":
					if c.stage == "pull":
						c.cables = 1
						c._snap()
				"chop":
					if is_instance_valid(c.v):
						tr.remove(c.v)
				"hijack", "armored":
					if is_instance_valid(c.truck):
						c.lost = 13.0
						tr.remove(c.truck)
				"insurance":
					c.seen = 6.0
					if c.stage != "walk":
						c.fail("It died in the wrong place")
				"getaway":
					if is_instance_valid(c.v):
						c.v.hp = 0.0
			await secs(0.5)
			if not is_instance_valid(c) or cr.active != c:
				break
		await play_crime(c)
		if way == "chase" and c != null and is_instance_valid(c) and cr.active == c and c.age < 12.0:
			Game.set_wanted(2)
	var took: float = Game.stats.time - start
	Game.set_wanted(0)
	if p.haul.thing:
		p.haul.drop()
	await secs(3.0)
	var bad: Array = []
	if cr.active != null:
		bad.append("still running at %s '%s'" % [cr.active.stage, m.objective])
	if m.clock > 0.0:
		bad.append("clock %.0f" % m.clock)
	if m.objective != "" and cr.active == null:
		bad.append("objective '%s'" % m.objective)
	for n: Variant in folk:
		if is_instance_valid(n) and n.keep and n not in cr.contacts.values():
			bad.append("%s %s kept" % [n.role, n.nick])
	for v: Variant in autos:
		if is_instance_valid(v) and v.keep and v != tr.tow and v not in tr.left and v != p.car:
			bad.append("%s kept" % v.kind)
		if is_instance_valid(v) and v.ai is Runner:
			bad.append("%s still on its route" % v.kind)
	var paid := Save.cash - cash
	if way in ["finish", "chase"] and paid <= 0 and kind != "scam" and (kind != "chop" or Save.parts.is_empty()):
		bad.append("no money")
	if way in ["fail", "walk"] and paid > 0 and kind not in ["protection", "scam"]:
		bad.append("was paid")
	print("%s  %s %s: paid $%d in %.0f s, '%s' %s" % ["  ok" if bad.is_empty() else "BAD ", kind, way, paid, took, offer, ", ".join(bad)])


func play_crime(c: Crime) -> void:
	var tow: Vehicle = main.session.traffic.tow
	var tr: Traffic = main.session.traffic
	p.hp = 100.0
	p.arrest = 0.0
	if c.stage != str(get_meta("said", "")):
		set_meta("said", c.stage)
		print("     %s: %s | %s" % [c.kind, c.stage, main.session.mission.objective])
	match c.kind:
		"shakedown":
			if c.stage == "walk":
				await _afoot(Warehouse.at(Furnish.CHAIR.x, Furnish.CHAIR.y - 1.4, Warehouse.HIGH))
				face(Warehouse.at(Furnish.CHAIR.x, Furnish.CHAIR.y, Warehouse.HIGH))
				await secs(0.2)
				await tap("interact")
			elif not c.choices().is_empty():
				await tap("view%d" % ([6, 2, 3, 4][c.turn % 4]))
			await secs(0.3)
		"bank", "plan", "scout", "blue", "high", "boat":
			await play_heist(c)
		"rip", "phone":
			match c.stage:
				"hook":
					if tow.global_position.distance_to(c.o.at) > 25.0 or c.hook_at().distance_to(c.anchor()) > 6.5:
						if p.car != tow:
							await _get_in(tow)
						_jump(tow, c.o.at + (c.o.out as Vector3) * (tow.d.length * 0.5 + 3.6), c.o.out)
						await secs(0.5)
					await _afoot(c.o.at + (c.o.out as Vector3) * 1.7)
					face(c.o.at)
					await secs(0.2)
					await tap("shove")
					await secs(0.3)
				"pull":
					if p.car != tow:
						await _get_in(tow)
					var far := 0.0
					while c.stage == "pull" and far < 20.0 and not c.over:
						_axis("gas", "brake", 1.0 if c.strain < 0.62 and (tow.speed < 2.0 or c.strain > 0.05) else 0.0 if c.strain < 0.8 else -0.3)
						await get_tree().physics_frame
						far += 1.0 / 60.0
						if Settings.user_args.has("trace") and int(far * 60.0) % 30 == 0:
							print("     cable %.1f m, strain %.2f, loose %.2f, speed %.1f" % [c.hook_at().distance_to(c.anchor()), c.strain, c.loose, tow.speed])
					release()
				"loot":
					await _afoot(c.o.at + (c.o.out as Vector3) * 2.0)
					for j: Junk in c.goods:
						if not j.lies_in is Vehicle:
							c.m.tasks._stow(j, tow, "bed")
							await secs(0.7)
				"leave":
					await _in_car(tow)
					if c.t < 3.4:
						await secs(3.6)
					Game.set_wanted(0)
					_jump(tow, Vector3(City.held(c.o.at + Vector3(150, 0, 0)).x, 0, City.street_z(c.o.at.z) + 1.8), Vector3.RIGHT)
					await secs(0.4)
				"drag" when c.kind == "phone":
					await _in_car(tow)
					await drive_to(Vector3(p.where().x + 60.0, 0, City.street_z(p.where().z) + 1.8), 10.0, 14.0)
					await snap("phone")
				"drag":
					Game.set_wanted(0)
					await _go(Vector3(18, 0, -40), 60.0)
					await drive_to(c.o.drag, 25.0, 6.0)
					await _halt()
		"scam":
			if c.stage == "tow":
				if tow.hitch.load == null:
					var todo: Array = c.list.filter(func(e: Dictionary) -> bool: return e.state == "street")
					if todo.is_empty():
						await secs(0.2)
						return
					if p.car != tow:
						await _get_in(tow)
					var at: Vector3 = (todo[0].spot[0] as Transform3D).origin
					if at.distance_to(p.where()) > 60.0:
						_jump(tow, Vector3(at.x + 20.0, 0, City.street_z(at.z) + 1.8), Vector3.RIGHT)
					await secs(0.8)
					var v: Variant = todo[0].car
					if is_instance_valid(v):
						_jump(tow, v.global_position - v.global_basis.z * (v.d.length * 0.5 + tow.d.length * 0.5 + 0.5) + Vector3(0, 0, 2.0 * signf(City.street_z(at.z) - at.z)), -v.global_basis.z)
						tow.hitch.attach(v, -1.0, true)
						await secs(0.6)
				else:
					_jump(tow, Vector3(17, 0, -18), Vector3.FORWARD)
					await secs(0.8)
					var v := tow.hitch.load
					tow.hitch.release()
					await secs(1.2)
					if is_instance_valid(v):
						_jump(tow, Vector3(18, 0, -38.2), Vector3.RIGHT)
						await secs(0.5)
			else:
				await _afoot(Vector3(12.0, 0.1, -11.6))
				if is_instance_valid(c.man_) and c.man_.state == Npc.S.FIGHT or not c.friends.is_empty():
					Game.set_wanted(0)
					await fight(8.0)
				elif not c.one.is_empty() and c.one.get("stage", "") in ["ask", "beg"]:
					p.place(c.man_.global_position + Vector3(1.6, 0.2, 0), 0.0)
					await secs(0.3)
					await tap("shove")
				await secs(0.6)
		"chop":
			if c.stage == "fetch":
				var v: Vehicle = c.m._car(c.queue[0], true)
				await _afoot(v.global_position + Vector3(2.6, 0, 1.0))
				return
			var piece := p.haul.thing
			if c.rebuild:
				if piece == null:
					await _afoot(Garage.BENCH + Vector3(0, 0, 1.4))
					await tap("shove")
				else:
					for e: Dictionary in c.parts:
						if e.get("piece") == piece:
							p.place(c.v.to_global(e.at) + Vector3.UP * 0.2, 0.0)
							Input.action_press("shove")
							await secs(float(CrimeChop.TIME[e.kind]) * 0.6 + 0.3)
							Input.action_release("shove")
			elif piece:
				p.place(Garage.BENCH + Vector3(0, 0.2, 1.4), 0.0)
				await secs(0.2)
				await tap("shove")
			else:
				for e: Dictionary in c.parts:
					if not e.off:
						p.place(c.v.to_global(e.at) + Vector3.UP * 0.2, 0.0)
						await secs(0.1)
						Input.action_press("shove")
						await secs(float(CrimeChop.TIME[e.kind]) + 0.4)
						Input.action_release("shove")
						break
			await secs(0.2)
		"insurance":
			match c.stage:
				"get": await _get_in(c.v)
				"drive":
					if p.car != c.v:
						await _get_in(c.v)
					Game.set_wanted(0)
					if c.j.way == "place" and Crime.flat(c.v.global_position, c.to) > 30.0:
						await _go(Vector3(c.to.x, 0, City.street_z(c.to.z)))
					elif c.j.way == "strip":
						await _afoot(c.v.global_position + Vector3(0, 0, 1.6))
						c.v.hp -= 7.0
						await secs(0.2)
					else:
						c.v.linear_velocity = -c.v.global_basis.z * 20.0
						c._crash(9.0)
						c.v.hp -= 30.0
						await secs(0.4)
				"walk":
					await _afoot(c.v.global_position + Vector3(2.5, 0, 0))
					var x: float = c.v.global_position.x
					p.place(Vector3(x + (45.0 if x < 0.0 else -45.0), 0.2, c.v.global_position.z), 0.0)
					await secs(0.4)
		"protection":
			if not c.rivals.is_empty():
				if p.car:
					await _afoot(c.rivals[0].global_position + Vector3(3, 0, 0))
				elif c.rivals[0].dist_to_player() > 5.0:
					p.place(c.rivals[0].global_position + Vector3(2.2, 0.2, 0.0), 0.0)
				await fight(5.0)
			elif c.stage == "talk":
				if is_instance_valid(c.keeper):
					p.place(c.keeper.global_position + (c.shops[c.here].out as Vector3) * 1.5 + Vector3.UP * 0.1, 0.0)
				Input.action_press("shove")
				for i in 24:
					await secs(0.1)
					if not is_instance_valid(c) or c.stage != "talk":
						break
				Input.action_release("shove")
				await secs(0.1)
			else:
				var left: Array = c._left()
				if left.is_empty():
					await secs(0.2)
					return
				await _afoot((left[0].at as Vector3) + (left[0].out as Vector3) * 1.8)
				await tap("shove")
				await secs(0.3)
		"getaway":
			if c.stage == "wait" and (p.car == null or not CrimeGetaway.fits(p.car)):
				var v := tr.spawn("sedan", Transform3D(Basis(Vector3.UP, -PI * 0.5), (c.o.at as Vector3) + (c.o.out as Vector3) * 5.3 + Vector3.UP * 0.1), Color.GRAY, {"open": true})
				await _get_in(v)
			elif c.stage in ["wait", "in", "back"]:
				if Crime.flat(p.car.global_position, c.o.at) > 12.0:
					_jump(p.car, (c.o.at as Vector3) + (c.o.out as Vector3) * 5.3, Vector3.RIGHT)
				p.car.hold()
				p.car.engine_on = true
				if c.stage == "wait" and c.age > 14.0:
					Game.set_wanted(0)
				Input.action_press("handbrake")
				await secs(0.6)
				Input.action_release("handbrake")
			else:
				if c.stage == "drive" and c.t < 1.0:
					await drive_to(p.where() + Vector3(60, 0, 0), 4.0, 12.0)
				Game.set_wanted(0)
				await _go(Vector3(c.to.x, 0, City.street_z(c.to.z)))
				await _halt()
		"hijack":
			if c.truck == null:
				await _in_car(tow)
				_jump(p.car, Vector3(c.o.at.x - 40.0, 0, City.street_z(c.o.at.z) + 1.8), Vector3.RIGHT)
				await secs(0.6)
			elif c.stage == "find":
				if p.car != tow:
					await _get_in(tow)
				var v: Vehicle = c.truck
				_jump(tow, v.global_position - v.global_basis.z * (v.d.length * 0.5 + tow.d.length * 0.5 + 0.5), -v.global_basis.z)
				tow.linear_velocity = v.linear_velocity
				tow.hitch.attach(v, -1.0, true)
				await secs(1.0)
			elif c.stage == "quiet":
				Game.set_wanted(0)
				await _halt()
				await secs(1.5)
				await _afoot(c.truck.to_global(Vector3(3.0, 0, c.truck.d.length * 0.5 + 1.0)))
				p.haul.open_part(c.truck, "back", true)
				await secs(0.6)
			else:
				Game.set_wanted(0)
				if p.car != tow:
					c.truck.visual.doors().shut_all()
					await _get_in(tow)
				await _go(Vector3(c.to.x, 0, City.street_z(c.to.z)))
				await _halt()
				await tap("shove")
				await secs(0.5)
		"armored":
			if c.truck == null:
				await _in_car(tow)
				_jump(p.car, Vector3(c.o.at.x - 40.0, 0, City.street_z(c.o.at.z) + 1.8), Vector3.RIGHT)
				await secs(0.6)
				return
			match c.stage:
				"ram":
					if c.truck.global_position.distance_to(p.where()) > 60.0:
						_jump(p.car, c.truck.global_position + c.truck.global_basis.z * 16.0, -c.truck.global_basis.z)
					c.truck.hp -= 20.0
					await secs(1.0)
				"stop":
					await secs(0.5)
				"guards", "hook":
					Game.set_wanted(0)
					if c.stage == "guards" and not Settings.user_args.has("sly"):
						await _afoot(c.truck.global_position + Vector3(4.0, 0, 0))
						for n: Npc in c.guards:
							n.hp = minf(n.hp, 30.0)
						await fight(6.0)
						return
					if p.car != tow:
						await _get_in(tow)
					var v: Vehicle = c.truck
					_jump(tow, v.global_position - v.global_basis.z * (v.d.length * 0.5 + tow.d.length * 0.5 + 0.5), -v.global_basis.z)
					tow.hitch.attach(v, -1.0, true)
					await secs(1.5)
				"home":
					Game.set_wanted(0)
					if p.car != tow:
						await _get_in(tow)
					_jump(tow, Vector3(17, 0, -20), Vector3.FORWARD)
					await secs(1.0)
					tow.hitch.release()
					await secs(1.0)
				_:
					await _afoot(c.truck.to_global(Vector3(0, 0, c.truck.d.length * 0.5 + 1.2)))
					Input.action_press("shove")
					await secs(9.4 if c.stage == "open" else 2.4)
					Input.action_release("shove")
					await secs(0.1)
		"smuggle":
			if c.stage == "load":
				var kind: String = ["yacht", "van", "boxtruck"][c.size]
				if not has_meta("mule") or not is_instance_valid(get_meta("mule")):
					set_meta("mule", tr.spawn(kind, Transform3D(Basis(Vector3.UP, -PI * 0.5), Vector3(c.o.at.x - 9.0, 0.1, City.street_z(c.o.at.z) + 1.8)), Color.GRAY, {"open": true}))
				for j: Junk in c.goods:
					if j.lies_in == null and not _put_in(c.m, j, get_meta("mule"), "back"):
						print("BAD   goods do not fit in the ", kind)
					await secs(0.05)
				get_meta("mule").visual.doors().shut_all()
				await secs(0.6)
			elif c._in(null) > 0:
				var v: Vehicle = get_meta("mule")
				if Crime.flat(v.global_position, c.to) > 24.0:
					if p.car != v:
						await _get_in(v)
					Game.set_wanted(0)
					await _go(Vector3(c.to.x, 0, City.street_z(c.to.z)))
					await _halt()
				for j: Junk in c.goods:
					if j.lies_in:
						await _afoot(c.to + Vector3(0, 0, 1.0))
						j.lies_in = null
						p.haul.take(j)
						await secs(0.1)
						p.haul.drop()
				await secs(0.4)
			else:
				await secs(0.3)



func _halt() -> void:
	Input.action_press("handbrake")
	await secs(1.2)
	Input.action_release("handbrake")


func roam() -> void:
	Game.night = 0
	await main.play(0)
	p = main.session.player
	await secs(1.0)
	var m: Mission = main.session.mission
	var tr: Traffic = main.session.traffic
	print("  roaming ", m.roaming(), " weather ", main.weather.kind, " cars ", tr.cars.size())
	var v := tr.spawn("sports", Transform3D(Basis.IDENTITY, Vector3(0, 0.1, 24)), Color.RED, {"open": true})
	v.locked = false
	await _get_in(v)
	await drive_to(Vector3(0, 0, 2), 20.0, 8.0)
	await _halt()
	print("  sell: '", p.prompt, "'")
	await tap("shove")
	await secs(0.5)
	print("  cash after sale ", Save.cash, " on foot ", p.car == null)
	var junk := tr.spawn("wagon", Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(-20, 0.1, -41.8)), Color.BROWN, {})
	await _get_in(tr.tow)
	_jump(tr.tow, junk.global_transform * Vector3(0, 0, -junk.d.length * 0.5 - tr.tow.d.length * 0.5 - 1.0), -junk.global_transform.basis.z)
	await _halt()
	print("  tow: '", p.prompt, "' speed ", tr.tow.speed)
	await tap("shove")
	Game.set_wanted(0)
	await secs(7.0)
	print("  hooked ", tr.tow.hitch.load == junk, " state ", tr.tow.hitch.state)
	await drive_to(Vector3(17, 0, -19), 60.0, 9.0)
	await _halt()
	print("  yard: '", p.prompt, "'")
	await tap("shove")
	await secs(1.5)
	print("  cash after tow ", Save.cash)
	Game.set_wanted(2)
	await tap("interact")
	await secs(0.5)
	p.place(Vector3(5.6, 0.2, -32.6), PI)
	await secs(0.3)
	print("  phone: '", p.prompt, "'")
	await tap("shove")
	await secs(0.2)
	print("  wanted ", Game.wanted, " cash ", Save.cash)
	# out of a moving car
	for speed: float in [8.0, 25.0]:
		var c := tr.spawn("sedan", Transform3D(Basis(Vector3.UP, -PI * 0.5), Vector3(-50, 0.1, -38.2)), Color.GRAY, {})
		c.locked = false
		await _get_in(c)
		c.linear_velocity = Vector3(speed, 0, 0)
		await secs(0.1)
		var hp := p.hp
		await tap("interact")
		var t := 0.0
		var from := c.global_position
		while is_instance_valid(c) and c.linear_velocity.length() > 0.3 and t < 6.0:
			await secs(0.25)
			t += 0.25
		print("  bail at %.0f m/s: on foot %s, lost %.0f health, car rolled %.0f m in %.1f s" % [speed, p.car == null, hp - p.hp, c.global_position.distance_to(from) if is_instance_valid(c) else -1.0, t])
		p.hp = 100.0
		if is_instance_valid(c):
			tr.remove(c)
	# someone brushed by the side of a car
	for off: float in [0.0, 0.98]:
		var c := tr.spawn("sedan", Transform3D(Basis(Vector3.UP, -PI * 0.5), Vector3(-50, 0.1, -38.2)), Color.GRAY, {})
		c.locked = false
		await _get_in(c)
		var n: Npc = main.session.crowd.spawn_at(Crowd.LOOKS[2], "ped", Vector3(-30, 0.15, -38.2 + off))
		n.set_physics_process(false)
		c.linear_velocity = Vector3(12, 0, 0)
		c.throttle = 1.0
		var t := 0.0
		while n.state != Npc.S.DOWN and t < 4.0:
			c.linear_velocity = Vector3(12, 0, 0)
			await secs(0.02)
			t += 0.02
		var hit_at := c.global_position.x
		for i in 60:
			c.linear_velocity = Vector3(12, 0, 0)
			await secs(0.02)
		print("  hit %.2f m off centre: down %s, body moved %.1f m while the car went %.1f m, sideways %.1f" % [off, n.state == Npc.S.DOWN, n.human.rag_pos().x + 30.0, c.global_position.x - hit_at, n.human.rag_pos().z + 38.2 - off])
		await tap("interact")
		await secs(0.4)
		tr.remove(c)
	var ev := InputEventAction.new()
	ev.action = "map"
	ev.pressed = true
	Input.parse_input_event(ev)
	await get_tree().process_frame
	await get_tree().process_frame
	print("  map open ", main.map.visible, " paused ", get_tree().paused)
	main.map._mark(main.map.size * 0.3)
	print("  waypoint ", m.waypoint, " inside ", City.inside(m.waypoint))
	main.map.close()
	print("  map closed ", not main.map.visible, " paused ", get_tree().paused)


## Every vehicle parked on Mercer in ordinary paint and wear, front and back.
func parade() -> void:
	await begin(1)
	main.session.mission.set_physics_process(false)
	main.hud.hide()
	main.hud.set_process(false)
	var tr: Traffic = main.session.traffic
	tr.set_process(false)
	p.place(Vector3(-10, 0.2, 31.5), 0.0)
	for v in tr.cars.duplicate():
		if v != tr.tow:
			tr.remove(v)
	var cam := Camera3D.new()
	cam.fov = 40.0
	main.add_child(cam)
	var r := RandomNumberGenerator.new()
	r.seed = int(Settings.user_args.get("seed", "3"))
	for q: Vector3 in [Vector3(-27, 5, 41), Vector3(-13, 5, 41.5), Vector3(-20, 6, 34)]:
		var l := OmniLight3D.new()
		l.omni_range = 16.0
		l.light_energy = float(Settings.user_args.get("fill", "5"))
		main.add_child(l)
		l.global_position = q
	for kind: String in str(Settings.user_args.get("kinds", "wagon,luxury,compact,euro,sports,muscle,minivan,pickup,step,sedan,coupe,hatch,suv,van")).split(","):
		var v := tr.ordinary(kind, Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(-20, 0.05, 37.0)), r)
		v.lights_on = Settings.user_args.has("lit")
		if Settings.user_args.has("wreck"):
			for x: float in [-0.5, 0.55]:
				v.visual.dent(Vector3(x * v.d.half_width, clampf(v.d.belt * 0.72, 0.4, 1.0), -v.d.length * 0.5), 0.32)
		await secs(0.5)
		var far := (v.d.length as float) / 5.2
		for o: Vector3 in ([Vector3(-5.4, 1.5, 3.4), Vector3(-6.0, 1.3, 0.4)] if Settings.user_args.has("wreck") else [Vector3(-5.8, 1.7, 4.2), Vector3(6.2, 2.0, 3.2)]):
			cam.look_at_from_position(v.global_position + o * far, v.global_position + Vector3(0, 0.8, 0))
			cam.make_current()
			await secs(0.35)
			await snap(kind)
		tr.remove(v)
		await secs(0.05)


## Wipers from outside and from the driver's seat, at both ends of their sweep.
func wipers() -> void:
	await begin(1)
	main.session.mission.set_physics_process(false)
	main.hud.set_process(false)
	main.hud.hide()
	var tr: Traffic = main.session.traffic
	tr.set_process(false)
	for v in tr.cars.duplicate():
		if v != tr.tow:
			tr.remove(v)
	var cam := Camera3D.new()
	cam.fov = 30.0
	main.add_child(cam)
	for kind: String in str(Settings.user_args.get("kinds", "suv,van,step,pickup")).split(","):
		var v := tr.spawn(kind, Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(-20, 0.05, 37.0)), Color(0.10, 0.012, 0.012), {"age": 0.1})
		v.locked = false
		await _get_in(v)
		for k: float in [0.4, PI]:
			v.wipe_t = k
			v.wiper = 0.5 - 0.5 * cos(k)
			v.set_physics_process(false)
			v.visual.look("wiper", v.wiper)
			v._lay_wipers()
			cam.look_at_from_position(v.to_global(Vector3(1.6, float(v.d.belt) + 0.9, v.d.windshield[0] - 2.6)), v.to_global(Vector3(0, float(v.d.belt) + 0.25, v.d.windshield[0] + 0.2)))
			cam.make_current()
			await secs(0.3)
			await snap("%s_out" % kind)
		p.cam.view = PlayerCamera.View.DASH
		p.cam.make_current()
		await secs(0.3)
		await snap("%s_in" % kind)
		v.set_physics_process(true)
		await secs(0.1)
		await tap("interact")
		await secs(0.3)
		tr.remove(v)


## The same corner in every kind of weather.
func weathers() -> void:
	await begin(1)
	main.session.mission.set_physics_process(false)
	main.hud.hide()
	main.hud.set_process(false)
	for k: String in Weather.KINDS:
		main.weather.set_kind(k, true)
		p.place(Vector3(-4, 0.2, 40.0), PI * 0.46)
		p.cam.pitch = 0.02
		await secs(2.2)
		await snap(k)


## Title with progress, night list, map at both zooms, pause, end screens.
func screens() -> void:
	Save.reached = 6
	Save.cash = 3150
	main.show_title()
	p = main.session.player
	await secs(3.0)
	await snap("title")
	main.menus.nights()
	await secs(0.4)
	await snap("nights")
	Game.night = 8
	await main.play(0)
	p = main.session.player
	await secs(2.0)
	await snap("card")
	main.map.open()
	await secs(0.5)
	await snap("map")
	main.map.zoom = 0.1
	main.map._zoom_at(1.0, main.map.size * 0.5)
	main.map._mark(main.map.size * Vector2(0.25, 0.7))
	await secs(0.3)
	await snap("map_all")
	main.map.close()
	main.menus.pause()
	await secs(0.3)
	await snap("pause")
	main.menus.controls(main.menus.pause)
	await secs(0.3)
	await snap("controls")
	main.menus._resume()
	for n: int in [8, 10]:
		Game.night = n
		Game.set_mode(Game.Mode.ENDED)
		await secs(0.4)
		await snap("ended%d" % n)
	main.menus.controls(main.menus.title)
	await secs(0.3)
	await snap("controls")


## The chase camera at rest and moving, behind several sizes of car.
func chasecam() -> void:
	await begin(1)
	main.session.mission.set_physics_process(false)
	var tr: Traffic = main.session.traffic
	tr.set_process(false)
	for v in tr.cars.duplicate():
		if v != tr.tow:
			tr.remove(v)
	for kind: String in str(Settings.user_args.get("kinds", "sedan,wedge,tow,garbage")).split(","):
		var v := tr.spawn(kind, Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(-20, 0.05, 38.2)), Color(0.10, 0.012, 0.012), {"age": 0.1})
		v.locked = false
		await _get_in(v)
		await secs(1.2)
		await snap(kind + "_still")
		await drive_to(Vector3(-200, 0, 38.2), 3.0, 18.0)
		await snap(kind + "_go")
		await _halt()
		print("exit at %.1f m/s, health %.0f" % [v.speed, p.hp])
		await tap("interact")
		await secs(0.3)
		print("health %.0f" % p.hp)
		p.place(Vector3(-10, 0.2, 31.5), 0.0)
		tr.remove(v)
		await secs(0.3)


## The tow truck with a car on the hook, from the side and behind; and does every kind stand on its wheels?
func hookup() -> void:
	await begin(1)
	main.session.mission.set_physics_process(false)
	var tr: Traffic = main.session.traffic
	tr.set_process(false)
	for v in tr.cars.duplicate():
		if v != tr.tow:
			tr.remove(v)
	var t := tr.tow
	t.wake()
	t.global_transform = Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(-24, 0.05, 38.2))
	var v := tr.spawn("sedan", Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(-17.0, 0.05, 38.2)), Color(0.2, 0.2, 0.2), {"age": 0.1})
	await secs(0.5)
	t.hitch.attach(v, -1.0)
	var cam := Camera3D.new()
	main.add_child(cam)
	cam.fov = 50
	cam.make_current()
	Game.set_mode(Game.Mode.CUTSCENE)
	var l := OmniLight3D.new()
	l.omni_range = 20.0
	l.light_energy = 6.0
	main.add_child(l)
	l.global_position = Vector3(-19, 5, 44)
	cam.look_at_from_position(Vector3(-17.5, 1.7, 42.5), Vector3(-20.0, 0.7, 38.2))
	for i in 9: # the whole hook-up, step by step
		await snap("step%d_%s" % [i, TowHitch.S.keys()[t.hitch.state].to_lower()])
		await secs(0.8)
	print("  hooked: load ", t.hitch.load == v, " state ", TowHitch.S.keys()[t.hitch.state])
	for o: Array in [["side", Vector3(-20, 1.2, 46.5), Vector3(-20, 1.2, 38)], ["low", Vector3(-20.3, 0.5, 41), Vector3(-22.5, 0.6, 38)]]:
		cam.look_at_from_position(o[1], o[2])
		await secs(0.4)
		await snap(o[0])
	for kind: String in CarSpecs.ALL:
		var c := tr.spawn(kind, Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(10, 0.05, 38.2)), Color.GRAY, {})
		await secs(0.6)
		var low := []
		for w: Node3D in c.visual.wheels:
			low.append(snappedf(w.global_position.y - c.d.wheel_radius, 0.01))
		if low.max() > 0.03 or low.min() < -0.04:
			print("FLOAT %s %s body %.2f" % [kind, low, c.global_position.y])
		tr.remove(c)
		await get_tree().process_frame
	print("stand checked")


## Drives several cars into a sleeping parked one in the real city: it has to wake and be thrown, not act like a wall.
func ramparked() -> void:
	await begin(1)
	main.session.mission.set_physics_process(false)
	var tr: Traffic = main.session.traffic
	tr.set_process(false)
	for v in tr.cars.duplicate():
		if v != tr.tow:
			tr.remove(v)
	for kind: String in ["mini", "sedan", "muscle", "tow", "armored", "garbage"]:
		var o := tr.spawn("sedan", Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(-45, 0.05, 38.2)), Color.GRAY, {})
		await secs(3.5)
		var slept := o.freeze
		var v := tr.spawn(kind, Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(-20, 0.05, 38.2)), Color.RED, {})
		v.locked = false
		await _get_in(v)
		v.linear_velocity = -v.global_transform.basis.z * 18.0
		v.last_v = v.linear_velocity
		await secs(2.0)
		var moved := o.global_position.distance_to(Vector3(-45, 0.05, 38.2))
		print("RAM %-8s slept %s  thrown %.1f m  still going %.1f m/s  health %.0f  lamps %s" % [kind, slept, moved, v.linear_velocity.length(), v.hp, v.lamp_ok])
		v.linear_velocity = Vector3.ZERO
		await secs(0.2)
		await tap("interact")
		await secs(0.5)
		p.place(Vector3(-10, 0.2, 31.5), 0.0)
		tr.remove(v)
		tr.remove(o)
		await secs(0.3)


## Wrecks the car on every delivery, for real, against a wall: the night has to fail. Also a dead tow truck, and a few light taps that must not fail it.
## Every way a night can go wrong: [night, step, what the clumsy player does, the line he should get].
const SPOILS := [
	[1, 4, "scrap", "THE CAR IS SCRAP"], [1, 4, "dent", "YOU WRECKED THE CAR"], [2, 3, "down:owner", "OWNER'S DOWN"], [2, 4, "truck", "YOUR TRUCK IS DEAD"], [3, 3, "late", "HIS TRAIN LEFT"],
	[3, 3, "lid:mark", "YOU LOOKED IN THE TRUNK"], [3, 3, "dent", "TOO MANY DENTS"], [4, 3, "late", "THE PATROL CAR FOUND THEM"], [4, 3, "leave:lefty", "ONE OF THEM GOT AWAY", 2], [5, 3, "near", "DANNY SAW YOU"],
	[5, 3, "far", "YOU LOST HIM"], [5, 3, "tow", "HE KNOWS THAT TRUCK"], [7, 6, "far", "HE GOT AWAY"], [8, 4, "far", "HE GOT AWAY"], [8, 7, "leave:bagman", "BAGMAN GOT OUT", 4],
	[11, 6, "down:messenger", "MESSENGER'S DOWN"], [13, 2, "drop:pages", "YOU LOST THE BOOK"], [14, 3, "leave:vince", "VINCE GOT OUT", 2],
	[15, 2, "snap", "THE LAST CABLE SNAPPED"], [16, 3, "sit", "THEY FOUND YOU SITTING IN IT"], [16, 3, "seen", "SOMEBODY SAW YOU WALK AWAY"], [16, 3, "wrong", "IT DIED IN THE WRONG PLACE"], [17, 2, "late", "THE MANAGER CAME BACK"],
	[17, 3, "drop:crates", "TOO MUCH FELL OFF", 2], [18, 2, "wreck", "NOBODY PAYS FOR A WRECK"], [19, 2, "drop:cake", "THE CAKE IS ON THE STREET"], [20, 2, "gone", "THE CAR IS GONE"], [23, 2, "wreck", "THE LOAD IS ALL OVER THE STREET"],
	[23, 2, "spoil", "YOU CAN SMELL IT FROM HERE"], [23, 2, "far", "HE GOT AWAY"], [24, 4, "near", "DANNY SAW YOU"], [25, 3, "hurt", "YOU HURT HIM"], [25, 3, "far", "HE GOT AWAY"],
	[25, 4, "far", "HE GOT AWAY"], [26, 2, "idle", "THEY TOOK THE PLACE APART"], [28, 3, "rough", "RUTH GOT OUT AND WALKED"], [29, 2, "bus", "THEY TOOK THE BUS"], [29, 2, "gang", "ONE OF THEM WENT DOWN"],
	[29, 2, "waste", "NOBODY GETS AWAY IN THAT"], [29, 2, "bump", "THEY KEPT YOUR SHARE"], [29, 2, "walk", "YOU LEFT THEM IN THE CAR"], [29, 2, "roll", "THEY GAVE UP ON YOU"], [30, 2, "idle", "THE GARBAGE TRUCK GOT THERE FIRST"], [33, 2, "idle", "HE BEAT YOU"], [34, 2, "far", "IT GOT AWAY"],
	[34, 2, "clock", "THE POLICE GOT THERE FIRST"], [35, 3, "late", "THE RAID GOT THERE FIRST"], [38, 4, "rough", "DANNY NEEDED A GENTLER DRIVER"], [40, 4, "rough", "DANNY'S RIBS DISAGREED"], [23, 2, "gone", "THE TRUCK IS GONE"],
	[41, 2, "cover", "THEY'LL REMEMBER YOU NOW"], [41, 4, "far", "YOU LOST HIM"], [42, 2, "cover", "THAT'S NOT KOWALSKI"], [42, 4, "scrap", "THE CAR IS SCRAP"], [44, 3, "scrap", "THE CAR IS SCRAP"], [44, 6, "scrap", "THE CAR IS SCRAP"],
	[44, 7, "swim", "THAT WAS THE CONTAINER"], [45, 3, "truck", "YOUR TRUCK IS DEAD"], [45, 5, "truck", "YOUR TRUCK IS DEAD"], [45, 6, "truck", "YOUR TRUCK IS DEAD"], [45, 6, "broke", "THERE'S NO MONEY LEFT"]]


## Does each of them, or one in every few with --of=4 --part=1, and checks the night ends with its own line and its own reason.
func failures() -> void:
	var of := int(Settings.user_args.get("of", "1"))
	var part := int(Settings.user_args.get("part", "0"))
	var only := str(Settings.user_args.get("nights", ""))
	hardy = true
	for i in SPOILS.size():
		var q: Array = SPOILS[i]
		if i % of != part or (only != "" and str(q[0]) not in only.split(",")):
			continue
		Game.night = q[0]
		await main.play(q[4] if q.size() > 4 else q[1])
		p = main.session.player
		await secs(0.6)
		var m: Mission = main.session.mission
		for go in 60: # what he needs for it comes from the steps before
			if m.step >= q[1] or Game.mode != Game.Mode.PLAY:
				break
			await _play_step(m, m.now())
		var how: PackedStringArray = q[2].split(":")
		for go in 150:
			if Game.mode != Game.Mode.PLAY:
				break
			await _spoil(m, how[0], how[1] if how.size() > 1 else "", go)
			await secs(0.4)
		var ok: bool = Game.mode == Game.Mode.DEAD and m.fail_text == q[3] and Menus._why(q[3]) != ""
		print("%s  night %d step %d %s: %s" % ["  ok" if ok else "BAD ", q[0], q[1], q[2], m.fail_text if Game.mode == Game.Mode.DEAD else "nothing happened, at step %d %s, crime %s" % [m.step, m.objective, m.tasks.crime.stage if m.tasks.crime else "-"]])


func _sit(v: Vehicle) -> void:
	if p.car:
		p.release_car()
	main.session.mission._drive_off(v)


func _spoil(m: Mission, how: String, whom: String, go: int) -> void:
	var s := m.now()
	var k := m.tasks
	var c: Crime = k.crime
	var v: Vehicle = m._car(s.car, true) if s.get("car", "") not in ["", "tow", "any"] else null
	var tow: Vehicle = main.session.traffic.tow
	match how:
		"scrap":
			v.hp = 0.0
		"dent":
			m._drive_off(v)
			v.hp = 20.0
		"truck":
			tow.hp = 0.0
		"cover":
			if go == 0:
				await _afoot(Bank.at(12.0, 3.0) if m.night == 41 else Halls.station(12.0, 3.0))
			if m.night == 41 and Bank.inside(p.global_position) != "":
				Bank.me.men[0]._start_fight()
			c.cover = 0.0
		"broke":
			c.bags = 0
		"swim":
			if c.stage != "crane":
				await play_crime(c)
			elif not Crane.me.falling.has(c.box):
				Crane.me.job = {}
				Crane.me.load = null
				c.box.global_position = Vector3(20.0, 4.0, Waterfront.QUAY + 14.0)
				Crane.me.falling[c.box] = 0.0
		"late":
			m.clock = minf(m.clock, 0.3) if m.clock > 0.0 else 0.0
		"lid":
			var lids := m._car(whom, true).visual.doors()
			for lid: String in lids.names(["trunk", "hatch", "gate", "roll"]):
				lids.swing(lid, true)
		"down":
			var n: Npc = k.who(whom) if k.who(whom) else m.mate
			if go > 1 and is_instance_valid(n) and n.state != Npc.S.DOWN:
				n.lies_in = null
				n._knock_out(Vector3.UP, Vector3.UP, "Spine")
		"leave":
			var n: Npc = k.who(whom)
			if go == 0:
				n.lies_in = null
				p.haul.thing = null
				n.state = Npc.S.WAIT
				n.timer = 1e9
			if p.car:
				p._exit_car()
			p.global_position = n.global_position + Vector3(70, 0.3, 0)
			p.velocity = Vector3.ZERO
		"near", "far":
			if c and c.stage == "find" and c.truck == null:
				await play_crime(c)
				return
			var target: Node3D = v if v else c.truck if c else k.who(s.who)
			if target == null:
				return
			var at := target.global_position + (Vector3(5, 0.3, 0) if how == "near" else Vector3(260 if target.global_position.x < 100 else -260, 0.3, 0))
			if p.car:
				_jump(p.car, at, Vector3.FORWARD)
			else:
				p.global_position = at
				p.velocity = Vector3.ZERO
		"tow":
			if p.car != tow:
				_sit(tow)
			_jump(tow, v.global_position + Vector3(40, 0.3, 0), Vector3.FORWARD)
		"drop":
			for j: Node3D in k.cargo(whom):
				if is_instance_valid(j):
					j.lies_in = null
					j.global_position = Vector3(-30, 0.3, 30)
		"snap":
			if c.stage == "hook":
				c.go("pull")
			c.cables = 1
			c._snap()
		"wreck":
			if "truck" in c and is_instance_valid(c.truck):
				c.truck.hp = 0.0
			elif "list" in c and c.list.any(func(e: Dictionary) -> bool: return is_instance_valid(e.get("car"))):
				for e: Dictionary in c.list:
					if is_instance_valid(e.get("car")):
						e.car.hp = 0.0
			else:
				await play_crime(c)
		"gone":
			var it: Vehicle = c.truck if "truck" in c else c.v
			if is_instance_valid(it):
				if p.car == it:
					p._exit_car()
				main.session.traffic.remove(it)
			else:
				await play_crime(c)
		"spoil", "clock":
			if c.clock > 0.0:
				c.clock = 0.2
			else:
				await play_crime(c)
		"sit", "seen", "wrong":
			if how == "wrong" and c.stage == "drive":
				_jump(c.v, c.v.global_position + Vector3(120, 0, 0), Vector3.FORWARD)
				c.v.hp = 0.0
			elif c.stage != "walk":
				await play_crime(c)
			elif how == "sit" and p.car != c.v:
				_sit(c.v)
			elif how == "seen":
				if p.car:
					p._exit_car()
				c.seen = 6.0
				if go % 4 == 0:
					var n: Npc = main.session.crowd.spawn_at(["denim", {}], "ped", p.global_position + Vector3(3.0, 0, 0))
					n.state = Npc.S.WAIT
					n.timer = 20.0
		"hurt":
			v.hp = 40.0
		"idle": # and what he waits for is brought nearer, to save minutes
			if s.do == "defend" and go == 0:
				p.place(p.where() + Vector3(60, 0.3, 0), 0.0)
			elif s.do == "race" and v and v.ai is Runner and v.ai.stops.size() > 1:
				v.ai.stops = [v.ai.stops.back()] as Array[Vector3]
				m._move_car(v, Transform3D(Basis.IDENTITY, City.held(v.ai.stops[0] + Vector3(20, 0, 0))))
			elif s.has("rival") and go % 12 == 3:
				m._move_car(m._car(s.rival, true), Transform3D(Basis.IDENTITY, k.goods_specs[s.what].ats[7] + Vector3(12, 0.1, 0)))
		"rough":
			if p.car == null:
				_sit(m._car(s.car, true) if s.car not in ["any", "tow"] else tow)
			p.car.hp -= 9.0
		"bus", "gang", "waste", "bump", "walk", "roll":
			var stage: String = {"bus": "in", "gang": "in", "roll": "in"}.get(how, "drive")
			if c.stage != stage:
				await play_crime(c)
				return
			match how:
				"bus":
					if p.car:
						p._exit_car()
				"gang":
					c.gang[0]._knock_out(Vector3.UP, Vector3.UP, "Spine")
				"roll":
					c.t = maxf(c.t, 30.0) # half of the waiting is enough
					if c.gang.any(func(n: Variant) -> bool: return is_instance_valid(n) and n.global_position.distance_to(c.v.global_position) < 25.0):
						_jump(c.v, c.v.global_position + Vector3(55.0 if c.gang[0].global_position.x < c.v.global_position.x + 1.0 else -55.0, 0, 0), Vector3.RIGHT)
				"waste":
					c.v.hp = 0.0
				"bump":
					c.v.hp -= 12.0
				"walk":
					if p.car:
						p._exit_car()
					p.global_position = c.v.global_position + Vector3(75, 0.3, 0)


## Photographs every kind of block from straight above for the map (run through tools/map-photos.sh).
func mapphotos() -> void:
	await begin(1)
	var w: Node = main.session
	w.mission.set_physics_process(false)
	w.traffic.set_process(false)
	w.crowd.set_process(false)
	for v in w.traffic.cars.duplicate():
		w.traffic.remove(v)
	for n in w.crowd.npcs:
		n.visible = false
	p.body.visible = false
	w.weather.set_kind("overcast", true)
	w.weather.set_process(false)
	for l in w.weather.layers:
		l.visible = false
	Game.set_mode(Game.Mode.CUTSCENE)
	for c: CanvasLayer in main.find_children("*", "CanvasLayer", true, false):
		c.visible = false
	var sun: DirectionalLight3D = w.weather.flash_light
	sun.visible = true
	sun.rotation_degrees = Vector3(-69, 34, 0)
	sun.light_energy = 1.1
	sun.light_color = Color(0.80, 0.88, 1.0)
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 220.0
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.02, 0.025, 0.03)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.50, 0.60, 0.78)
	env.ambient_light_energy = 2.1
	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.tonemap_exposure = 2.3
	env.ssao_enabled = true
	var cam := Camera3D.new()
	main.add_child(cam)
	cam.environment = env
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.keep_aspect = Camera3D.KEEP_HEIGHT
	cam.size = City.PZ
	cam.near = 1.0
	cam.far = 160.0
	cam.rotation_degrees = Vector3(-90, 0, 0)
	cam.make_current()
	w.city.skyline.visible = false
	var spot := {}
	for x in range(-City.EDGE + 1, City.EDGE):
		for z in range(-City.EDGE + 1, City.EDGE):
			var c := Vector2i(x, z)
			var turned := posmod(x * 7 + z * 11 + x * z, 2) == 1
			if not City.by_hand(c) and not turned and not spot.has(City.kind_at(c)):
				spot[City.kind_at(c)] = c
	for z in [-1, 0, 1]:
		spot[14 + z] = Vector2i(0, z)
	for n: int in spot:
		cam.position = City.cell_pos(spot[n]) + Vector3(0, 90, 0)
		await secs(0.4)
		for l: Light3D in w.city.find_children("*", "Light3D", true, false):
			l.distance_fade_enabled = false
		await secs(0.5)
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("%s_%02d.png" % [pre, n])
	Docks.me.ship.visible = false
	Crane.me.visible = false
	w.city.pier.static_root.visible = true
	cam.size = 143.0
	sun.light_specular = 0.0 # no glare on the water
	cam.position = Vector3(0, 90, Waterfront.KERB_Z + 71.5)
	p.place(Vector3(0, 0.1, Waterfront.PAD_Z), 0.0)
	await secs(1.0)
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s_pier.png" % pre)
	print("  photographed ", spot.size(), " blocks: ", spot.keys())


## The three views on foot, then a car let go of at speed: it has to roll clear, stay, and still be there after a long drive.
func onfoot() -> void:
	await begin(1)
	var w: Node = main.session
	w.mission.set_physics_process(false)
	p.place(Vector3(-20, 0.2, -32), PI * 0.5)
	for i in [1, 2, 3]:
		await tap("view%d" % i)
		await secs(1.0)
		print("  view %d: camera %.2f m from the eye, head hidden %s" % [i, p.cam.global_position.distance_to(p.cam.eye.origin), p.body.pose.hide_head])
		await snap("view%d" % i)
	Input.action_press("fwd")
	await secs(1.2)
	await snap("shoulder_walk")
	release()
	Input.action_release("fwd")
	await tap("punch")
	await secs(0.1)
	await snap("shoulder_punch")
	await tap("view2")
	Input.action_press("back")
	await secs(1.0)
	await snap("behind_turned")
	Input.action_release("back")
	await tap("view1")
	var tr: Traffic = w.traffic
	tr.set_process(false)
	var t := tr.tow
	t.wake()
	t.global_transform = Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(-24, 0.05, 38.2))
	t.reset_physics_interpolation()
	var v := tr.spawn("sedan", Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(-17.0, 0.05, 38.2)), Color(0.2, 0.2, 0.2), {"age": 0.1})
	await secs(0.5)
	p.place(t.door_pos(-1.0), 0.0)
	p._enter(t)
	t.hitch.attach(v, -1.0, true)
	await secs(1.0)
	Input.action_press("gas")
	await secs(4.0)
	print("  towing at %.1f m/s, load %s" % [t.speed, t.hitch.load == v])
	await snap("towing")
	print("  towing, freed by hand ", t.hitch.busy())
	await tap("shove")
	await secs(0.6)
	await snap("let_go")
	await secs(1.5)
	print("  let go: load %s, gap %.1f m, truck %.1f m/s, car upright %.2f" % [t.hitch.load == null, t.global_position.distance_to(v.global_position), t.speed, v.global_basis.y.y])
	release()
	tr.set_process(true)
	await secs(4.0)
	var at := v.global_position
	t.global_position += Vector3(-330, 0, 0)
	t.reset_physics_interpolation()
	await secs(6.0)
	print("  after 330 m: still there %s, moved %.2f m" % [is_instance_valid(v), v.global_position.distance_to(at) if is_instance_valid(v) else -1.0])


## How varied the streets are: what is parked near three places, how often a kind repeats, and what drives past. Run with --mix for a random session.
func variety() -> void:
	await begin(1)
	main.session.mission.set_physics_process(false)
	var tr: Traffic = main.session.traffic
	for at: Vector3 in [Vector3(-20, 0.2, -32), Vector3(330, 0.2, 32), Vector3(-330, 0.2, -232)]:
		p.place(at, 0.0)
		await secs(8.0)
		var still := {}
		var moving := {}
		for v in tr.cars:
			var into := moving if v.ai else still
			into[v.kind] = into.get(v.kind, 0) + 1
		print("  parked %d of %d kinds, most of one %d | moving %d of %d kinds | %s" % [still.values().reduce(func(a, b): return a + b, 0), still.size(), still.values().max(), moving.values().reduce(func(a, b): return a + b, 0), moving.size(), " ".join(still.keys().slice(0, 9))])


## Pictures of the filled-in places and the rebuilt street furniture.
func places() -> void:
	await begin(1)
	var w: Node = main.session
	w.mission.set_physics_process(false)
	Game.set_mode(Game.Mode.CUTSCENE)
	var cam := Camera3D.new()
	main.add_child(cam)
	cam.fov = 62
	cam.make_current()
	var spot := {}
	for x in range(-5, 6):
		for z in range(-5, 6):
			var c := Vector2i(x, z)
			if not City.by_hand(c) and posmod(x * 7 + z * 11 + x * z, 2) == 0 and not spot.has(City.kind_at(c)):
				spot[City.kind_at(c)] = City.cell_pos(c)
	for s: Array in [["gas", 6, Vector3(22, 3.2, 27), Vector3(0, 1.8, 11)], ["pump", 6, Vector3(-7.6, 1.9, 6.2), Vector3(-11, 1.35, 9.6)], ["shop", 6, Vector3(-28, 2.0, 6), Vector3(-35, 1.2, -2)], ["price", 6, Vector3(40, 2.0, 33), Vector3(49, 4.0, 26)], ["lot", 4, Vector3(-14, 6.5, 27), Vector3(8, 0, 2)], ["lotback", 4, Vector3(16, 2.2, -3.0), Vector3(-10, 1.0, -14)], ["playground", 8, Vector3(2, 2.6, 1.5), Vector3(-20, 1.0, -10)], ["site", 7, Vector3(8, 2.6, -1.5), Vector3(-12, 1.0, -13)], ["siteheap", 7, Vector3(6, 2.6, -1.5), Vector3(26, 1.0, -11)], ["yard", 99, Vector3(23, 2.6, -13), Vector3(36, 1.0, -8.5)], ["office", 99, Vector3(11, 2.2, -15), Vector3(14, 1.6, -7.5)], ["corner", 99, Vector3(-50, 1.9, 36.5), Vector3(-53, 1.0, 32)]]:
		var o: Vector3 = spot.get(s[1], Vector3.ZERO)
		p.place(o + Vector3(0, 0.3, 36), 0.0)
		cam.position = o + s[2]
		await secs(1.2)
		cam.look_at_from_position(o + s[2], o + s[3])
		await secs(1.0)
		await snap(s[0])


## The driver's seat of --kinds, with traffic behind: ahead, left, right, over the shoulder. Then frame times with and without mirrors.
func cab() -> void:
	await begin(1)
	main.session.mission.set_physics_process(false)
	main.hud.hide()
	main.hud.set_process(false)
	var tr: Traffic = main.session.traffic
	tr.set_process(false)
	var tail := tr.spawn("sedan", Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(-9, 0.05, 37.3)), Color(0.3, 0.02, 0.02), {"age": 0.1})
	tail.visual.set_lights(true, 0.0)
	for kind: String in str(Settings.user_args.get("kinds", "tow,sedan")).split(","):
		var v := tr.spawn(kind, Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(-20, 0.05, 37.0)), Color(0.10, 0.012, 0.012), {"age": 0.1})
		v.locked = false
		await _get_in(v)
		p.cam.set_shot(3)
		await secs(1.0)
		for l: Array in [["ahead", 0.0], ["left", 0.75], ["right", -0.75], ["back", 2.6]]:
			p.cam.look = Vector2(l[1], 0.0)
			await secs(0.35)
			await snap("%s_%s" % [kind, l[0]])
		assert(p.cam.rear.car == v)
		p.cam.look = Vector2.ZERO
		measure(true)
		await secs(4.0)
		measure(false, "driver's seat with mirrors, " + kind)
		p.cam.set_shot(1)
		await secs(0.4)
		assert(p.cam.rear.car == null and p.cam.rear.was.is_empty())
		await tap("interact")
		await secs(0.5)
		tr.remove(v)


## Knock someone out, carry them, lay them in each kind of vehicle, drive, look, take them out again and put them down.
func haul() -> void:
	await begin(1)
	main.session.mission.set_physics_process(false)
	var tr: Traffic = main.session.traffic
	tr.set_process(false)
	main.hud.hide()
	var h := p.haul
	p.cam.set_foot_shot(2)
	for kind: String in str(Settings.user_args.get("kinds", "crewcab,tow,sedan,van,dually")).split(","):
		var v := tr.spawn(kind, Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(-20, 0.05, 36.5)), Color(0.10, 0.012, 0.012), {"age": 0.1})
		v.locked = false
		var end: float = v.d.length * 0.5
		var n: Npc = main.session.crowd.spawn_at(["denim", {}], "ped", v.to_global(Vector3(0.4, 0.1, end + 3.2)))
		n.keep = true
		await secs(0.2)
		n._knock_out(Vector3(0.6, 0.5, 0), Vector3.ZERO, "Pelvis")
		await secs(1.5)
		var at := n.human.rag_pos()
		p.place(at + Vector3(1.3, 0.1, 0.0), 0.0)
		p.global_position.y = 0.1
		await secs(0.1)
		face(at, -0.7)
		await secs(0.15)
		var asked := p.prompt
		await tap("interact")
		await secs(0.9)
		if h.who != n:
			print("  %s: FAIL pick up, prompt was '%s'" % [kind, asked])
			continue
		if kind == "crewcab":
			await snap("carry")
			var eye := Camera3D.new()
			main.add_child(eye)
			eye.fov = 45
			eye.look_at_from_position(p.global_position + Vector3(1.6, 1.9, -2.6).rotated(Vector3.UP, p.body_yaw), p.global_position + Vector3.UP * 1.1)
			eye.make_current()
			var lamp := OmniLight3D.new()
			eye.add_child(lamp)
			lamp.light_energy = 2.5
			await secs(0.3)
			await snap("carry_close")
			eye.queue_free()
			p.cam.make_current()
			p.cam.set_foot_shot(1)
			await secs(0.6)
			await snap("carry_first")
			p.cam.set_foot_shot(2)
		_watch_limp(n)
		for a: String in ["fwd", "left", "right", "back"]: # walk and turn about with them
			Input.action_press(a)
			for i in 12:
				p.cam.yaw += 0.12
				await get_tree().process_frame
			Input.action_release(a)
		var worst: float = limp_worst[0]
		p.place(v.to_global(Vector3(0.1, 0.1, end + 0.75)), 0.0)
		face(v.global_position, -0.3)
		await secs(0.4)
		asked = p.prompt
		await tap("interact")
		await secs(2.0)
		print("  %s: '%s' loaded %s, limbs changed length by %.4f m at most" % [kind, asked, n.lies_in == v, worst])
		if v.d.has("bed"):
			var out := 0
			for b in n.human.pose.in_frame.values():
				var o: Vector3 = (b as Transform3D).origin
				if absf(o.x) > v.d.bed[2] + 0.05 or o.z < v.d.bed[0] - 0.05 or o.z > v.d.bed[1] + 0.05 or o.y < v.d.bed[3] - 0.03 or o.y > v.d.bed[3] + 0.6:
					out += 1
			print("     parts outside the bed: %d of %d" % [out, n.human.pose.in_frame.size()])
			p.cam.look = Vector2.ZERO
			p.place(v.to_global(Vector3(2.4, 0.1, end + 0.6)), 0.0)
			face(v.to_global(Vector3(0, 0.6, end - 1.4)), -0.25)
			await secs(0.6)
			await snap("in_%s" % kind)
			var eye := Camera3D.new()
			main.add_child(eye)
			eye.fov = 50
			eye.look_at_from_position(v.to_global(Vector3(1.5, 2.7, end + 0.5)), n.lying_at())
			eye.make_current()
			var lamp := OmniLight3D.new()
			eye.add_child(lamp)
			lamp.light_energy = 2.5
			await secs(0.3)
			await snap("close_%s" % kind)
			eye.queue_free()
			p.cam.make_current()
		await _get_in(v)
		for o: Vehicle in tr.cars.duplicate():
			if o != v and o != tr.tow:
				tr.remove(o)
		limp_worst = [0.0, 0.0, 0.0]
		Input.action_press("gas")
		await secs(3.0)
		print("     driving at %.0f m/s: limbs %.4f m, moved in the vehicle %.4f m, drawn apart from it by %.4f m" % [v.speed, limp_worst[0], limp_worst[1], limp_worst[2]])
		Input.action_release("gas")
		await snap("drive_%s" % kind)
		var seen := n.lying_at().distance_to(v.global_position)
		Input.action_press("brake")
		var t := 0.0
		while v.linear_velocity.length() > 0.4 and t < 5.0:
			await secs(0.1)
			t += 0.1
		Input.action_release("brake")
		v.linear_velocity = Vector3.ZERO
		await tap("interact")
		await secs(0.6)
		p.place(v.to_global(Vector3(0.1, 0.1, end + 0.75)), 0.0)
		face(n.lying_at() if v.d.has("bed") else v.global_position, -0.45)
		await secs(0.4)
		asked = p.prompt
		await tap("interact")
		await secs(0.9)
		if asked.begins_with("Open"): # the lid first, then who lies under it
			asked += "', '" + p.prompt
			await tap("interact")
			await secs(0.9)
		var again := h.who == n
		p.place(p.global_position + v.global_transform.basis.z * 2.5, 0.0)
		face(p.global_position + v.global_transform.basis.z * 3.0)
		await secs(0.4)
		await tap("interact")
		await secs(1.5)
		print("  %s: while driving %.1f m from the middle of the car; '%s' taken out %s; put down %s at height %.2f" % [kind, seen, asked, again, h.who == null and n.lies_in == null, n.human.rag_pos().y])
		tr.remove(v)
		n.queue_free()
		await secs(0.2)


## Stopping distance from 40 m/s, for the foot brake and for Space, without and with the bigger brakes of fast cars.
func brakes() -> void:
	await begin(1)
	main.session.mission.set_physics_process(false)
	var tr: Traffic = main.session.traffic
	tr.set_process(false)
	for v: Vehicle in tr.cars.duplicate():
		tr.remove(v)
	for kind: String in str(Settings.user_args.get("kinds", "sedan,coupe,muscle,turbo,sports,gt,wedge")).split(","):
		var v := tr.spawn(kind, Transform3D(Basis.looking_at(Vector3.RIGHT), Vector3(-330, 0.1, 40.0)), Color(0.3, 0.02, 0.02), {"age": 0.1})
		v.locked = false
		p.place(v.door_pos(-1.0), 0.0)
		await secs(0.1)
		p._enter(v)
		await secs(0.4)
		var line := "  %s:" % kind
		for q: Array in [["brake", false], ["brake", true], ["handbrake", true]]:
			Vehicle.stoppers = q[1]
			v.global_transform = Transform3D(Basis.looking_at(Vector3.RIGHT), Vector3(-330, 0.1, 40.0))
			v.linear_velocity = Vector3(40, 0, 0)
			v.angular_velocity = Vector3.ZERO
			v.last_v = v.linear_velocity
			v.reset_physics_interpolation()
			await secs(0.15)
			var x0 := v.global_position.x
			Input.action_press(q[0])
			var t := 0.0
			var turn := 0.0
			var dive := 0.0
			while v.speed > 0.5 and t < 8.0:
				await get_tree().physics_frame
				t += get_physics_process_delta_time()
				turn = maxf(turn, absf(v.global_transform.basis.z.z))
				dive = minf(dive, v.global_transform.basis.z.y * -1.0)
			release()
			line += "   %s%s %.0f m %.1f s (turned %.0f, nose down %.0f deg)" % [q[0], "" if q[1] else " before", v.global_position.x - x0, t, rad_to_deg(asin(minf(1.0, turn))), rad_to_deg(-dive)]
		print(line)
		p._exit_car()
		await secs(0.1)
		tr.remove(v)


func _blocks() -> Dictionary: # one unturned block of each kind
	var spot := {}
	for x in range(-5, 6):
		for z in range(-5, 6):
			var c := Vector2i(x, z)
			if not City.by_hand(c) and not City.turned(c) and not spot.has(City.kind_at(c)):
				spot[City.kind_at(c)] = City.cell_pos(c)
	return spot


## The yards behind the houses: into each from its alley, and along it.
func yards() -> void:
	await begin(1)
	main.session.mission.set_physics_process(false)
	Game.set_mode(Game.Mode.CUTSCENE)
	var cam := Camera3D.new()
	main.add_child(cam)
	cam.fov = 66
	cam.make_current()
	var spot := _blocks()
	for t: String in str(Settings.user_args.get("kinds", "0,1,2,3,10,11,12")).split(","):
		var k := int(t)
		var o: Vector3 = spot[k]
		var gs: float = Alleys.MOUTHS[k][0]
		var at: Vector3 = main.session.city.makers[k].places[0].at
		p.place(o + Vector3(gs, 0.3, 20), 0.0)
		cam.position = o + Vector3(gs, 2, 35)
		await secs(1.0)
		for v: Array in [["lane", Vector3(gs, 1.9, 15.0), Vector3(gs + signf(Alleys.MOUTHS[k][1] - gs) * 14.0, 1.6, 5.0)], ["back", Vector3(Alleys.MOUTHS[k][1], 1.9, -15.0), Vector3(Alleys.MOUTHS[k][1] + signf(gs - Alleys.MOUTHS[k][1]) * 14.0, 1.6, -6.0)], ["place", at + Vector3(-5.5, 2.0, 5.5 if at.z < 0.0 else -5.5), at + Vector3(0.8, 1.2, 0.0)]]:
			cam.look_at_from_position(o + v[1], o + v[2])
			await secs(0.7)
			await snap("%d_%s" % [k, v[0]])


## Through every new alley by truck: in from one street, along the yard, out to the other.
func through() -> void:
	await begin(1)
	main.session.mission.set_physics_process(false)
	var tr: Traffic = main.session.traffic
	var spot := _blocks()
	var car: Vehicle = tr.tow if Settings.user_args.has("truck") else tr.spawn("crewcab", Transform3D(Basis.IDENTITY, Vector3(0, 0.1, 24)), Color.RED, {})
	car.locked = false
	await _get_in(car)
	for t: String in str(Settings.user_args.get("kinds", "0,1,2,3,10,11,12")).split(","):
		var k := int(t)
		var o: Vector3 = spot[k]
		var gs: float = Alleys.MOUTHS[k][0]
		var gn: float = Alleys.MOUTHS[k][1]
		_jump(car, o + Vector3(gs, 0.1, 40), Vector3(0, 0, -1))
		await secs(0.4)
		var hp := car.hp
		var way := signf(gn - gs)
		var z := 4.4 if k == 10 else 6.4
		var done := 0
		for q: Vector3 in [Vector3(gs, 0, 14), Vector3(gs + way * 1.5, 0, 10), Vector3(gs + way * 8.0, 0, z), Vector3(gn - way * (13.0 if k == 3 else 5.0), 0, 1.0 if k == 3 else z), Vector3(gn, 0, 0), Vector3(gn, 0, -15), Vector3(gn, 0, -34)]:
			var time := 0.0
			while car.global_position.distance_to(o + q) > 3.2 and time < 7.0:
				var l := car.to_local(o + q)
				_axis("left", "right", clampf(atan2(-l.x, -l.z) * 1.8, -1.0, 1.0))
				_axis("gas", "brake", clampf((6.0 - car.speed) * 0.5, -1.0, 1.0))
				await get_tree().physics_frame
				time += get_physics_process_delta_time()
			if time >= 7.0:
				break
			done += 1
		release()
		print("  block %d: %d of 7 points, damage %.0f, at (%.0f, %.0f)" % [k, done, hp - car.hp, car.global_position.x - o.x, car.global_position.z - o.z])


## Every job in Free Roam from start to pay, on foot and by car, with short cuts for the long drives.
func jobs() -> void:
	Game.night = 0
	await main.play(0)
	p = main.session.player
	await secs(0.5)
	var m: Mission = main.session.mission
	var j := m.jobs
	var tr: Traffic = main.session.traffic
	Save.cash = 5000
	var only: String = Settings.user_args.get("kinds", "dice,food,fights,shop,courier,bounty,tow,race")
	var at := {}
	for x in range(-4, 5):
		for z in range(-4, 5):
			for s in Jobs.spots(main.session.city, Vector2i(x, z)):
				if not at.has(s.kind):
					at[s.kind] = s.at
	print("  places: ", at.keys(), "  hot: ", j.hot_name())
	for kind: String in only.split(","):
		var q: Vector3 = at[kind]
		Game.set_wanted(0)
		var cash := Save.cash
		p.hp = 100.0
		p.place(q + Vector3(0.3, 0.2, 0.3), 0.0)
		await secs(1.2)
		match kind:
			"dice":
				var said := p.prompt
				for i in 6:
					await tap("shove")
					await secs(0.1)
				print("  dice: '%s', cash %+d after six rolls, %d people near" % [said, Save.cash - cash, main.session.crowd.posts.size()])
			"food":
				p.hp = 40.0
				await secs(0.1)
				var said := p.prompt
				await tap("shove")
				await secs(0.1)
				print("  food: '%s', health %.0f, cash %+d" % [said, p.hp, Save.cash - cash])
			"fights":
				var said := p.prompt
				await tap("shove")
				await secs(0.2)
				var ring_: Dictionary = j.near
				main.menus._resume()
				j._start_fight(ring_)
				for r in 4:
					var t := 0.0
					while j.job.get("foe") == null and t < 4.0:
						await secs(0.1)
						t += 0.1
					var foe: Npc = j.job.foe
					await secs(0.5)
					if r == 0:
						await snap("ring")
					t = 0.0
					while is_instance_valid(foe) and foe.state != Npc.S.DOWN and t < 9.0:
						p.hp = 100.0
						face(foe.global_position)
						await tap("punch", 0.05)
						await secs(0.25)
						t += 0.3
					if is_instance_valid(foe) and foe.state != Npc.S.DOWN:
						foe._knock_out(Vector3.ZERO, Vector3.ZERO, "Head")
					await secs(0.3)
					said += " | " + p.prompt
					if p.prompt.begins_with("Next"):
						await tap("shove")
				await secs(0.3)
				print("  fights: '%s', cash %+d, wanted %d, quiet %s" % [said, Save.cash - cash, Game.wanted, Game.quiet])
			"shop":
				var v := tr.spawn("sedan", Transform3D(Basis.IDENTITY, q + Vector3(0, 0.1, 0.5)), Color(0.3, 0.01, 0.01), {})
				v.locked = false
				await _get_in(v)
				v.visual.dent(Vector3(0.6, 0.7, -2.2), 0.3)
				v.hp = 30.0
				Game.set_wanted(1)
				await secs(0.3)
				await snap("shop_before")
				var said := p.prompt
				await tap("shove")
				await secs(0.3)
				await snap("shop_after")
				print("  shop: '%s', condition %.0f, wanted %d, cash %+d" % [said, v.hp, Game.wanted, Save.cash - cash])
				await tap("interact")
				await secs(0.6)
				tr.remove(v)
			"courier":
				var said := p.prompt
				await tap("shove")
				await secs(0.2)
				print("  courier: '%s', '%s', %.0f s for %.0f m" % [said, m.objective, m.clock, q.distance_to(j.job.to)])
				p.place(j.job.to + Vector3(1, 0.2, 1), 0.0)
				await secs(0.4)
				print("     delivered, cash %+d, clock %.0f, objective '%s'" % [Save.cash - cash, m.clock, m.objective])
				p.place(q + Vector3(0.3, 0.2, 0.3), 0.0)
				await secs(0.4)
				await tap("shove")
				m.clock = 0.1
				await secs(0.4)
				print("     late: job over %s" % j.job.is_empty())
			"bounty":
				var said := p.prompt
				await tap("shove")
				await secs(0.2)
				print("  bounty: '%s', '%s'" % [said, m.objective])
				p.place(j.job.to + Vector3(0.6, 0.2, 4.0), 0.0)
				await secs(1.5)
				var n: Npc = j.job.who
				print("     '%s', fights back %s" % [m.objective, n.state == Npc.S.FIGHT])
				n._knock_out(Vector3.ZERO, Vector3.ZERO, "Head")
				await secs(1.0)
				said = m.objective
				Game.set_wanted(0)
				p.haul.pick(n)
				await secs(0.8)
				var v := tr.spawn("pickup", Transform3D(Basis.IDENTITY, p.global_position + Vector3(8, 0.3, 0)), Color(0.02, 0.05, 0.2), {})
				v.locked = false
				await secs(0.6)
				p.haul._load({"node": v, "where": "bed" if v.d.has("bed") else "back", "parts": [] if v.d.has("bed") else v.d.parts.filter(func(q: Dictionary) -> bool: return q.kind != "door").map(func(q: Dictionary) -> String: return q.name), "name": "back"})
				await secs(2.0)
				await _get_in(v)
				await secs(0.2)
				print("     '%s', then '%s'" % [said, m.objective])
				_jump(v, q + Vector3(6.0, 0.1, 1.0), Vector3(1, 0, 0))
				v.linear_velocity = Vector3.ZERO
				await secs(0.6)
				print("     cash %+d, clerk took them %s" % [Save.cash - cash, not is_instance_valid(n) or n.is_queued_for_deletion()])
				Game.set_wanted(0)
				await tap("interact")
				await secs(0.6)
				tr.remove(v)
			"tow":
				var said := p.prompt
				await tap("shove")
				await secs(0.2)
				print("  tow: '%s', '%s'" % [said, m.objective])
				p.place(j.job.t.origin + Vector3(2.0, 0.2, 2.0), 0.0)
				await secs(1.0)
				var v: Vehicle = j.job.car
				print("     '%s'" % m.objective)
				tr.tow.hitch.load = v
				await secs(0.2)
				print("     '%s'" % m.objective)
				tr.tow.hitch.load = null
				v.global_position = Mission.YARD + Vector3(0, 0.2, 0)
				m.dropped(v)
				print("     cash %+d, over %s" % [Save.cash - cash, j.job.is_empty()])
			"race":
				var v := tr.spawn("gt", Transform3D(Basis.IDENTITY, q + Vector3(0, 0.1, 0.5)), Color(0.3, 0.01, 0.01), {})
				v.locked = false
				await _get_in(v)
				await secs(0.3)
				var said := p.prompt
				await tap("shove")
				await secs(0.2)
				print("  race: '%s', '%s', %d corners" % [said, m.objective, j.job.stops.size()])
				_jump(v, j.job.line, j.job.dir)
				v.linear_velocity = Vector3.ZERO
				await secs(1.0)
				await snap("race_line")
				var t := 0.0
				while not j.job.going and t < 6.0:
					await secs(0.1)
					t += 0.1
				await secs(9.0)
				var line := ""
				for o: Vehicle in j.job.cars:
					line += " %.0f m at %.0f m/s," % [o.global_position.distance_to(j.job.from), o.speed]
				print("     off after %.1f s; rivals after 9 s:%s '%s'" % [t, line, m.objective])
				while not j.job.is_empty() and j.job.next < j.job.stops.size():
					var to: Vector3 = j.job.stops[j.job.next]
					_jump(v, to, j.job.dir)
					await secs(0.3)
				await secs(0.2)
				print("     cash %+d, over %s" % [Save.cash - cash, j.job.is_empty()])


## Frame times standing in the yards, looking all the way round.
func perfyards() -> void:
	await begin(1)
	main.session.mission.set_physics_process(false)
	var spot := _blocks()
	for t: String in str(Settings.user_args.get("kinds", "0,3,11")).split(","):
		var k := int(t)
		p.place(spot[k] + Vector3(Alleys.MOUTHS[k][0], 0.3, 9.0), 0.0)
		await secs(5.0)
		measure(true)
		for i in 240:
			await get_tree().process_frame
			p.cam.yaw += TAU / 240.0
		measure(false, "yard %d, %d people" % [k, main.session.crowd.npcs.size()])


## The map in Free Roam, near and far.
func mapview() -> void:
	Game.night = 0
	await main.play(0)
	p = main.session.player
	await secs(1.0)
	main.map.open()
	for z: float in [1.0, 2.6]:
		main.map.zoom = z
		await get_tree().process_frame
		await get_tree().process_frame
		await snap("map_%d" % int(z * 10.0))


## Every drawn frame: how much the limbs of someone held change length, how much they move inside the vehicle, and whether the body is
## drawn from the same moment as what holds it.
var limp_worst := [0.0, 0.0, 0.0]
var limp_who: Npc
func _watch_limp(n: Npc) -> void:
	limp_who = n
	limp_worst = [0.0, 0.0, 0.0]
	var last := {}
	while is_instance_valid(n) and limp_who == n:
		await RenderingServer.frame_pre_draw
		if not is_instance_valid(n) or not n.held or n.human.pose.in_frame.is_empty():
			continue
		var sk := n.human.sk
		var at := n.human.pose.in_frame
		for q: Array in [["L UpperArm", "L Forearm"], ["R UpperArm", "R Forearm"], ["L Thigh", "L Calf"], ["R Thigh", "R Calf"], ["Pelvis", "Spine2"], ["Spine2", "Head"], ["Pelvis", "L Thigh"], ["Spine2", "R UpperArm"]]:
			var a := sk.find_bone("Bip01 " + q[0])
			var b := sk.find_bone("Bip01 " + q[1])
			var real := sk.get_bone_global_rest(a).origin.distance_to(sk.get_bone_global_rest(b).origin) * sk.global_transform.basis.get_scale().x
			limp_worst[0] = maxf(limp_worst[0], absf((at[a] as Transform3D).origin.distance_to((at[b] as Transform3D).origin) - real))
		if not last.is_empty():
			for b in at:
				limp_worst[1] = maxf(limp_worst[1], (at[b] as Transform3D).origin.distance_to((last[b] as Transform3D).origin))
		last = at.duplicate()
		limp_worst[2] = maxf(limp_worst[2], n.global_position.distance_to(n.human.pose.where_frame().origin))


# ---------------------------------------------------------------- version 1.5 systems

func _free_roam() -> void:
	Game.night = 0
	await main.play(0)
	p = main.session.player
	await secs(1.0)
	main.session.mission.events.wait = 1e9
	main.session.mission.word.crew_cd = 1e9


func check(what: String, ok: bool) -> void:
	print("  %s %s" % ["ok  " if ok else "BAD ", what])


## Up the front steps, against their side, and off again.
func stoops() -> void:
	await _free_roam()
	var x := -19.0 # the stoop on Mercer
	p.place(Vector3(x, 0.15, 33.4), 0.0)
	await secs(0.4)
	Input.action_press("fwd")
	var top := 0.0
	for i in 20:
		await secs(0.1)
		top = maxf(top, p.global_position.y)
	Input.action_release("fwd")
	print("  up the front: height %.2f at z %.2f" % [p.global_position.y, p.global_position.z])
	check("climbs to the door", p.global_position.y > 0.70)
	await snap("top")
	for from: float in [-1.0, 1.0]:
		p.place(Vector3(x + from * 2.2, 0.15, 30.7), -from * PI * 0.5 * -1.0)
		p.cam.yaw = atan2(from, 0.0)
		await secs(0.4)
		Input.action_press("fwd")
		await secs(1.5)
		Input.action_release("fwd")
		print("  from the side %.0f: stopped at x %.2f, height %.2f" % [from, p.global_position.x - x, p.global_position.y])
		check("side stops you", absf(p.global_position.x - x) > 1.1 and signf(p.global_position.x - x) == from)
		await snap("side")


## Buying upgrades, keeping a car, and finding it all there again after loading. Uses a save file of its own.
func garage() -> void:
	assert(Settings.user_args.has("savefile"))
	Save.truck = {}
	Save.garage = []
	Save.yard = []
	Save.cash = 60000
	await _free_roam()
	main.hud.hide()
	var tr: Traffic = main.session.traffic
	var g: Garage = main.session.mission.garage
	var d: RollDoor = main.session.city.garage_door
	p.place(Garage.DOOR + Vector3(-9.0, 0.1, -14.0), 0.0)
	face(Garage.DOOR)
	await secs(2.5)
	check("door shut from afar", not d.open and d.amount == 0.0)
	await snap("shut")
	var stock := tr.tow.spec.duplicate()
	var v := tr.spawn("muscle", Transform3D(Basis(Vector3.UP, PI), Garage.DOOR + Vector3(0, 0.06, -7.2)), Color(0.3, 0.02, 0.02), {"age": 0.2})
	v.locked = false
	v.hp = 71.0
	v.stolen = true
	await _get_in(v)
	await secs(2.2)
	check("door opens for the car", d.open and d.amount > 0.95)
	await snap("open")
	Input.action_press("gas") # straight in through the door
	var t := 0.0
	while v.global_position.z < 1.0 and t < 9.0:
		if v.speed > 4.0:
			Input.action_release("gas")
		elif v.speed < 3.0:
			Input.action_press("gas")
		await secs(0.05)
		t += 0.05
	Input.action_release("gas")
	print("  drove in after %.1f s, at %s" % [t, v.global_position.snappedf(0.1)])
	check("the way in is clear", v.global_position.z >= 1.0)
	await _halt()
	await snap("inside")
	_jump(v, Garage.bay(3), Vector3.BACK)
	await _halt()
	print("  prompt '%s'" % p.prompt)
	check("menu from the car", p.prompt == "Upgrades and your cars")
	await tap("interact")
	await secs(2.0)
	check("on foot, car kept in space 4", p.car == null and Save.garage.size() == 1 and Garage.bay_of(Save.garage[0].at) == 3)
	for q: Array in [["hall_w", Vector3(33.5, 1.7, -1.5), Vector3(14, 1.0, 7.0)], ["hall_e", Vector3(9.5, 1.7, 4.5), Vector3(30, 1.0, 4.0)], ["bench", Vector3(15.5, 1.7, 2.0), Vector3(12.0, 1.2, -3.6)]]:
		var c := Camera3D.new()
		main.add_child(c)
		c.fov = 72
		c.look_at_from_position(q[1], q[2])
		c.make_current()
		await secs(0.7)
		await snap(q[0])
		c.queue_free()
	p.cam.make_current()
	p.place(Garage.BENCH + Vector3(0, 0.1, 0.4), 0.0)
	await secs(0.6)
	check("menu at the bench", p.prompt == "Upgrades and your cars")
	await tap("shove")
	await secs(0.3)
	check("page open", Game.mode == Game.Mode.PAUSE)
	for k: String in Garage.UPGRADES:
		for i in 3:
			g.upgrade(k)
	main.menus._garage_page()
	await secs(0.4)
	await snap("page")
	var paid := 0
	for k: String in Garage.UPGRADES:
		for c: int in Garage.UPGRADES[k].cost:
			paid += c
	print("  cash %d, truck %s" % [Save.cash, Save.truck])
	check("cash spent", Save.cash == 60000 - paid)
	var s := tr.tow.spec
	print("  push %.0f>%.0f top %.0f>%.0f hurt %.2f>%.2f ram %.1f>%.1f" % [stock.push, s.push, stock.top, s.top, stock.hurt, s.hurt, stock.ram, s.ram])
	main.menus._resume()
	# cars left in the yard, one of them let down off the hook
	var a := tr.spawn("sedan", Transform3D(Basis(Vector3.UP, 0.4), Vector3(14.0, 0.06, -23.0)), Color(0.05, 0.1, 0.3), {"age": 0.3})
	a.stolen = true
	var b := tr.spawn("van", Transform3D(Basis(Vector3.UP, 1.2), Vector3(24.0, 0.06, -26.5)), Color(0.3, 0.3, 0.3), {"age": 0.6})
	b.stolen = true
	tr.leave(b)
	var before := Save.cash
	main.session.mission.dropped(b)
	check("paid for the tow", Save.cash > before)
	await secs(2.5)
	print("  yard: %s" % [Save.yard.map(func(e: Dictionary) -> String: return "%s %s" % [e.kind, e.at.snappedf(0.1)])])
	check("the parked one is kept", Save.yard.size() == 1)
	p.cam.yaw = p.cam.yaw + PI
	await secs(9.0)
	check("the towed one is gone, and not in the save", not is_instance_valid(b) and Save.yard.size() == 1)
	Save.yard.append({"kind": "van", "color": Color.RED, "opts": {}, "at": Vector3(8.0, 0.0, -20.0), "yaw": 0.0, "hp": 90.0, "row": true}) # as an older version wrote it
	Save.keep()
	p.place(Garage.DOOR + Vector3(-6.5, 0.1, -9.5), 0.0)
	await secs(3.5)
	check("door shut behind him", d.amount == 0.0)
	# next time: everything again, from the file
	Save.truck = {}
	Save.garage = []
	Save.yard = []
	Save.cash = 0
	Save.read = false
	Save.fetch()
	check("truck comes back", Save.truck.get("engine", 0) == 3 and Save.truck.get("ram", 0) == 3)
	check("saved cars come back", Save.garage.size() == 1 and Save.garage[0].kind == "muscle" and absf(Save.garage[0].hp - 71.0) < 1.0 and Save.yard.size() == 2)
	await _free_roam()
	main.hud.hide()
	await secs(1.5)
	tr = main.session.traffic
	g = main.session.mission.garage
	p = main.session.player
	var kept := tr.cars.filter(func(o: Variant) -> bool: return is_instance_valid(o) and (o.has_meta("slot") or o.has_meta("yard")))
	for o: Vehicle in kept:
		print("  next time: %s at %s, %.0f%%" % [o.kind, o.global_position.snappedf(0.1), o.hp])
	check("the old towed one is gone", not kept.any(func(o: Vehicle) -> bool: return o.kind == "van"))
	check("they stand where they were", kept.size() == 2 and kept.any(func(o: Vehicle) -> bool: return o.kind == "muscle" and Garage.bay_of(o.global_position) == 3) and kept.any(func(o: Vehicle) -> bool: return o.kind == "sedan" and o.global_position.distance_to(Vector3(14, 0, -23)) < 1.0))
	p.place(Garage.DOOR + Vector3(0, 0.1, -4.5), PI)
	p.cam.yaw = PI
	await secs(2.0)
	check("shut for somebody 4.5 m away", main.session.city.garage_door.amount == 0.0)
	p.place(Garage.DOOR + Vector3(0, 0.1, -2.6), PI)
	await secs(2.6)
	check("opens for someone on foot", d.amount > 0.0 or main.session.city.garage_door.amount > 0.9)
	await snap("next_time")
	for o: Vehicle in kept:
		Garage.gone(o)
	check("sold cars leave the lists", Save.garage.is_empty() and Save.yard.is_empty())


## Every handle of a few cars: pointed at, lit, clicked open and clicked shut; no blow is thrown.
func handles() -> void:
	await _free_roam()
	Game.quiet = true
	var tr: Traffic = main.session.traffic
	tr.set_process(false)
	main.hud.show()
	for v in tr.cars.duplicate():
		if v.ai or (absf(v.global_position.z - 38.0) < 8.0 and v != tr.tow and not v.has_meta("mine")):
			tr.remove(v)
	for kind: String in str(Settings.user_args.get("kinds", "sedan,van,hatch,boxtruck")).split(","):
		var v := tr.spawn(kind, Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(-20, 0.05, 38.4)), Color(0.10, 0.012, 0.012), {"age": 0.1})
		v.has_alarm = false
		v.locked = false
		v.stolen = true
		await secs(0.4)
		for e: Dictionary in v.d.handles:
			var flank: bool = e.part == "driver" or str(e.part).begins_with("door")
			var at := Vector3(e.at[0], e.at[1], e.at[2])
			p.place(v.to_global(Vector3(at.x + signf(at.x) * 0.85, 0.1, at.z + 0.1) if flank else Vector3(at.x + 0.05, 0.1, at.z + 0.9)), 0.0)
			await secs(0.3)
			for i in 3:
				var to := Handles.place(v, e).origin
				var eye := p.cam.eye.origin
				face(to, atan2(to.y - eye.y, Vector2(to.x - eye.x, to.z - eye.z).length()))
				await secs(0.12)
			var lit: bool = p.handles.glow.visible and not p.handles.hot.is_empty() and p.handles.hot.handle.part == e.part
			var said := p.prompt
			await snap("%s_%s" % [kind, e.part])
			await tap("punch")
			await secs(0.9)
			if e.part == "driver":
				check("%s driver: lit, click gets in" % kind, lit and p.car == v)
				if p.car:
					await tap("interact")
					await secs(1.2)
				continue
			var open: bool = v.visual.parts != null and v.visual.parts.is_open(e.part)
			await snap("%s_%s_open" % [kind, e.part])
			for i in 3:
				var to := Handles.place(v, e).origin
				var off := to - p.global_position
				if Vector2(off.x, off.z).length() > 1.5 or Vector2(off.x, off.z).length() < 0.5:
					var away := Vector3(v.to_global(Vector3(at.x * 1.0, 0, at.z)).x - to.x, 0, 0)
					p.place(Vector3(to.x, 0.1, to.z) + (v.global_basis * (Vector3(signf(at.x) * 0.8, 0, -0.7) if flank else Vector3(0.3, 0, 0.9))), 0.0)
				var eye := p.cam.eye.origin
				face(to, atan2(to.y - eye.y, Vector2(to.x - eye.x, to.z - eye.z).length()))
				await secs(0.12)
			var again: bool = not p.handles.hot.is_empty() and p.handles.hot.handle.part == e.part
			var closes := p.prompt
			await tap("punch")
			await secs(0.8)
			print("  %s %s: lit %s '%s', opened %s, pointed at again %s '%s', shut %s, blow thrown %s" % [kind, e.part, lit, said, open, again, closes, not v.visual.parts.is_open(e.part), p.chain > 0.0])
			check("%s %s: lit and opens" % [kind, e.part], lit and open)
			check("%s %s: shuts, no blow" % [kind, e.part], not v.visual.parts.is_open(e.part) and p.chain <= 0.0)
		tr.remove(v)
		await secs(0.4)


## Corners: ordinary drivers through crossings both ways, and the player's car on full lock at street speeds.
func corners() -> void:
	await _free_roam()
	Game.quiet = true
	var tr: Traffic = main.session.traffic
	tr.set_process(false)
	for v in tr.cars.duplicate():
		if v != tr.tow and not v.has_meta("mine"):
			tr.remove(v)
	p.place(Vector3(-20, 0.1, 47), 0.0)
	var c := Vector3(City.avenue_x(66.0), 0, City.street_z(40.0))
	var only := str(Settings.user_args.get("mine", ""))
	for kind: String in (str(Settings.user_args.get("kinds", "sedan,mini,van,crewcab,boxtruck")).split(",") if only == "" else PackedStringArray()):
		for right: bool in [true, false]:
			var hh := Vector3.RIGHT
			var v := tr.spawn(kind, Transform3D(Basis(Vector3.UP, -PI * 0.5), Vector3(c.x - 45.0, 0.06, c.z + 1.8)), Color(0.1, 0.1, 0.1), {"age": 0.1})
			var n: Npc = main.session.crowd.spawn_at(["denim", {}], "ped", Vector3(-20, 0.1, 47))
			n.ride(v)
			v.ai = TrafficDriver.new()
			v.add_child(v.ai)
			v.ai.setup(v, tr, hh)
			v.ai.cruise = 10.5
			v.ai.planned = c
			v.ai.turn = hh.cross(Vector3.UP) * (1.0 if right else -1.0)
			v.engine_on = true
			v.linear_velocity = hh * 9.0
			var h: Vector3 = v.ai.turn
			var r: float = v.ai.radius(right)
			var corner := Vector3(c.x + (-1.8 if right else 1.8), 0, c.z + 1.8)
			var mid := corner - hh * r + h * r
			var worst := 0.0
			var after := 0.0
			var top := 0.0
			var t := 0.0
			while t < 25.0:
				await get_tree().physics_frame
				t += 1.0 / 60.0
				var q := v.global_position
				var a := (q - mid).dot(hh)
				var b := (q - mid).dot(-h)
				if a > 0.0 and b > 0.0:
					worst = maxf(worst, absf(Vector2(a, b).length() - r))
					top = maxf(top, v.linear_velocity.length())
				elif b <= 0.0:
					after = maxf(after, absf((q - corner).dot(hh)))
					if b < -18.0:
						break
			print("  %s %s: radius %.1f, off the arc by %.2f m, out of the lane's middle after it by %.2f m, at up to %.1f m/s, %.1f s" % [kind, "right" if right else "left", r, worst, after, top, t])
			check("%s keeps its lane turning %s" % [kind, "right" if right else "left"], worst < 1.0 and after < 0.9 and t < 24.0)
			tr.remove(v)
			await secs(0.2)
	for kind: String in (only.split(",") if only != "" else PackedStringArray()):
		for mph: float in [20.0, 25.0, 30.0, 45.0]:
			var v := tr.tow if kind == "tow" else tr.spawn(kind, Transform3D(Basis(Vector3.UP, -PI * 0.5), Vector3(-20, 0.06, 40)), Color(0.1, 0.1, 0.1), {"age": 0.1})
			v.locked = false
			v.stolen = true
			if p.car != v:
				await _get_in(v)
			_jump(v, Vector3(c.x - 7.0, 0, c.z + 1.8), Vector3.RIGHT)
			await secs(0.3)
			var sp := mph * 0.447
			v.linear_velocity = Vector3.RIGHT * sp
			await get_tree().physics_frame
			Input.action_press("left")
			var lean := 1.0
			var tight := 999.0
			var slide := 0.0
			for i in 66: # as long as there is room in the crossing
				await get_tree().physics_frame
				lean = minf(lean, v.global_basis.y.y)
				slide = maxf(slide, absf(v.beta))
				if i > 12 and absf(v.angular_velocity.y) > 0.2:
					tight = minf(tight, v.linear_velocity.length() / absf(v.angular_velocity.y))
			Input.action_release("left")
			print("  %s at %.0f mph: tightest radius %.1f m, slide %.2f rad, lean %.2f, speed left %.0f mph" % [kind, mph, tight, slide, lean, v.linear_velocity.length() / 0.447])
			if mph == 25.0:
				check("%s makes the corner at 25 mph" % kind, tight < 11.5 and tight > (4.5 if kind == "wedge" else 6.0) and lean > 0.9 and slide < 0.35)
			if kind != "tow":
				await _halt()
				await tap("interact")
				await secs(1.0)
				tr.remove(v)


## Fists and the crowbar on a parked car, one with a driver, and one going by.
func vandal() -> void:
	await _free_roam()
	Game.quiet = true
	var tr: Traffic = main.session.traffic
	tr.set_process(false)
	main.hud.hide()
	for v in tr.cars.duplicate():
		if v.ai or (absf(v.global_position.z - 38.0) < 8.0 and v != tr.tow and not v.has_meta("mine")):
			tr.remove(v)
	for q: Array in [["fists", false], ["bar", true]]:
		var v := tr.spawn("sedan", Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(-20, 0.05, 38.4)), Color(0.10, 0.012, 0.012), {"age": 0.1})
		v.has_alarm = true
		await secs(0.5)
		p.draw_bar(q[1])
		for s: Array in [["window", Vector3(v.d.half_width + 0.55, 0.1, 0.1), Vector3(0.8, v.d.belt + 0.25, 0.1), 12 if not q[1] else 3], ["door", Vector3(v.d.half_width + 0.55, 0.1, -0.6), Vector3(0.9, 0.7, -0.6), 3], ["lamp", Vector3(0.6, 0.1, -float(v.d.length) * 0.5 - 0.6), Vector3(v.d.lamps.head[0][0], v.d.lamps.head[0][1], -float(v.d.length) * 0.5), 2]]:
			p.place(v.to_global(s[1]), 0.0)
			p.stamina = 1.0
			await secs(0.3)
			var hp := v.hp
			var lamps := v.lamp_ok.count(true)
			for i in int(s[3]):
				p.hp = 100.0
				_nobody_minds()
				var to: Vector3 = v.to_global(s[2])
				var eye := p.cam.eye.origin
				face(to, atan2(to.y - eye.y, Vector2(to.x - eye.x, to.z - eye.z).length()))
				await tap("punch")
				await secs(0.75)
				p.stamina = 1.0
			print("  %s on the %s: car %.1f>%.1f, blows %s, lamps %d>%d, dents %s" % [q[0], s[0], hp, v.hp, v.visual.blows, lamps, v.lamp_ok.count(true), v.visual.dents.filter(func(e: Vector4) -> bool: return e.w > 0.0).size()])
			check("%s damage the %s" % [q[0], s[0]], v.hp < hp)
			if s[0] == "window":
				check("%s knock the window out" % q[0], v.visual.blows.any(func(e: Array) -> bool: return e[1] >= CarVisual.OUT))
			if s[0] == "lamp" and q[1]:
				check("lamp broken", v.lamp_ok.count(true) < 2)
			await snap("%s_%s" % [q[0], s[0]])
		check("%s: alarm goes" % q[0], v.alarm > 0.0)
		tr.remove(v)
		await secs(0.4)
	# somebody at the wheel, going by slowly
	var c := tr.spawn("sedan", Transform3D(Basis(Vector3.UP, -PI * 0.5), Vector3(-27, 0.05, 41.8)), Color(0.05, 0.08, 0.2), {"age": 0.1})
	var n: Npc = main.session.crowd.spawn_at(["denim", {}], "ped", Vector3(-20, 0.1, 47))
	n.ride(c)
	n.courage = 1.0
	c.ai = TrafficDriver.new()
	c.add_child(c.ai)
	c.ai.setup(c, tr, Vector3.RIGHT)
	c.ai.cruise = 3.0
	c.engine_on = true
	c.linear_velocity = Vector3.RIGHT * 3.0
	p.hp = 100.0
	_nobody_minds()
	p.place(Vector3(-20, 0.1, 41.8 - float(c.d.half_width) - 0.75), 0.0)
	face(Vector3(-20, 1.2, 41.8))
	var hp := c.hp
	for i in 160:
		await secs(0.025)
		face(Vector3(-20, 1.2, 41.8))
		if p.action == "" and c.global_position.x > -22.5 and c.hp == hp:
			await tap("punch")
	print("  going by at %.1f m/s: %.1f>%.1f, driver %s" % [c.speed, hp, c.hp, Npc.S.keys()[n.state] if is_instance_valid(n) else "gone"])
	check("hit while it moves", c.hp < hp)
	check("the driver minds", is_instance_valid(n) and (n.state != Npc.S.DRIVE or (c.ai != null and c.ai.panic > 0.0)))
	p.draw_bar(false)


## Sends away whoever came to fight, so a test of something else can go on.
func _nobody_minds() -> void:
	for n: Npc in main.session.crowd.npcs:
		if is_instance_valid(n) and n.state == Npc.S.FIGHT:
			n.global_position.z += 60.0
			n._calm()


## Getting in at the wheel of a car that hangs on the hook, and driving off in it.
func hookedin() -> void:
	await _free_roam()
	Game.quiet = true
	var tr: Traffic = main.session.traffic
	tr.set_process(false)
	for v in tr.cars.duplicate():
		if v.ai:
			tr.remove(v)
	var t := tr.tow
	for q: Array in [["sedan", -1.0], ["pickup", 1.0], ["compact", -1.0]]:
		await _get_in(t)
		_jump(t, Vector3(-40, 0, City.street_z(38.0) + 1.8), Vector3.RIGHT)
		await secs(0.5)
		var v := tr.spawn(q[0], Transform3D(t.global_basis, t.global_position + t.global_basis.z * 9.0), Color(0.10, 0.012, 0.012), {"age": 0.1})
		v.has_alarm = false
		v.locked = false
		v.stolen = true
		t.hitch.attach(v, q[1], true)
		await secs(0.5)
		await _halt()
		await tap("interact")
		await secs(2.0)
		var at := v.door_pos(-1.0)
		p.place(Vector3(at.x, 0.15, at.z), 0.0)
		face(v.global_position + Vector3.UP * 0.8)
		await secs(0.5)
		var asked := p.prompt
		var hp := p.hp
		var car_hp := v.hp
		var from := v.global_position
		await tap("interact")
		var fastest := 0.0
		for i in 150:
			await get_tree().physics_frame
			fastest = maxf(fastest, v.linear_velocity.length())
		print("  %s: '%s', in it %s, fastest %.2f m/s, moved %.2f m, health %.0f>%.0f, car %.0f>%.0f" % [q[0], asked, p.car == v, fastest, from.distance_to(v.global_position), hp, p.hp, car_hp, v.hp])
		check("%s: in, off the hook, unhurt" % q[0], p.car == v and t.hitch.load == null and not v.hitched and p.hp >= hp and v.hp >= car_hp and fastest < 2.5)
		Input.action_press("reverse" if InputMap.has_action("reverse") and q[1] < 0.0 else "brake" if q[1] < 0.0 else "gas")
		await secs(2.0)
		for a: String in ["reverse", "brake", "gas"]:
			if InputMap.has_action(a):
				Input.action_release(a)
		check("%s: drives off" % q[0], from.distance_to(v.global_position) > 2.0 and p.hp >= hp)
		await _halt()
		await tap("interact")
		await secs(1.5)
		tr.remove(v)
		await secs(1.0)


## Loading a car that hangs on the hook by hand, by its nose and by its tail, and driving off with it.
func towload() -> void:
	await _free_roam()
	Game.quiet = true
	var tr: Traffic = main.session.traffic
	tr.set_process(false)
	for v in tr.cars.duplicate():
		if v.ai:
			tr.remove(v)
	var city: City = main.session.city
	var t := tr.tow
	for q: Array in [["sedan", -1.0, "back"], ["sedan", 1.0, "back"], ["sedan", -1.0, "seat"], ["pickup", -1.0, "bed"], ["van", -1.0, "back"]]:
		await _get_in(t)
		_jump(t, Vector3(-40, 0, City.street_z(38.0) + 1.8), Vector3.RIGHT)
		await secs(0.5)
		var v := tr.spawn(q[0], Transform3D(t.global_basis, t.global_position + t.global_basis.z * 9.0), Color(0.10, 0.012, 0.012), {"age": 0.1})
		v.has_alarm = false
		v.stolen = true
		t.hitch.attach(v, q[1], true)
		await secs(0.5)
		await _halt()
		await tap("interact")
		await secs(2.0)
		var what := "%s by the %s, %s" % [q[0], "nose" if q[1] < 0.0 else "tail", q[2]]
		var j: Junk = null
		for m in city.makers:
			for x: Dictionary in m.loose:
				if x.id == "cardboard_box_01" and j == null and Junk.there(m.static_root, x):
					j = Junk.lift(m.static_root, Transform3D.IDENTITY, x)
		p.haul.take(j)
		var e: float = v.d.length * 0.5
		var spots: Array = [Vector3(0, 0, e + 0.7)]
		if q[1] > 0.0:
			spots = [Vector3(v.d.half_width + 0.5, 0, e - 0.5), Vector3(-v.d.half_width - 0.5, 0, e - 0.5)]
		elif q[2] == "seat":
			spots = [Vector3(-v.d.half_width - 0.5, 0, v.d.bench[1]), Vector3(v.d.half_width + 0.5, 0, v.d.bench[1])]
		for s: Vector3 in spots:
			var at := v.to_global(s)
			p.place(Vector3(at.x, 0.15, at.z), 0.0)
			var to := v.to_global(Vector3(0, 0.8, s.z if q[2] == "seat" else e - 0.9))
			face(to)
			await secs(0.6)
			if p.prompt.begins_with("Put") and not p.prompt.begins_with("Put down"):
				break
		var asked := p.prompt
		await tap("interact")
		await secs(1.0)
		print("  %s: '%s', now in %s" % [what, asked, j.lies_at])
		check("%s: stowed" % what, j.lies_in == v and j.lies_at == q[2])
		await snap("%s_%s_%s" % q)
		await _get_in(t)
		var was := v.to_local(j.global_position)
		Input.action_press("gas")
		await secs(2.5)
		Input.action_release("gas")
		check("%s: rides along" % what, t.hitch.load == v and absf(t.speed) > 3.0 and is_instance_valid(j) and v.to_local(j.global_position).distance_to(was) < 0.01)
		await _halt()
		t.hitch.release()
		tr.remove(v)
		await secs(1.5)


## Things thrown into the bed of a truck on the hook, standing and on the move, and into the bed of a loose one.
func tossed() -> void:
	await _free_roam()
	Game.quiet = true
	var tr: Traffic = main.session.traffic
	tr.set_process(false)
	for v in tr.cars.duplicate():
		if v.ai:
			tr.remove(v)
	var city: City = main.session.city
	var t := tr.tow
	await _get_in(t)
	_jump(t, Vector3(-40, 0, City.street_z(38.0) + 1.8), Vector3.RIGHT)
	await secs(0.5)
	var v := tr.spawn("pickup", Transform3D(t.global_basis, t.global_position + t.global_basis.z * 9.0), Color(0.10, 0.012, 0.012), {"age": 0.1})
	t.hitch.attach(v, -1.0, true)
	await secs(0.6)
	for moving: bool in [false, true]:
		if moving:
			Input.action_press("gas")
			await secs(2.5)
		for id: String in ["cardboard_box_01", "metal_trash_can", "trashbag"]:
			var j: Junk = null
			for m in city.makers:
				for x: Dictionary in m.loose:
					if x.id == id and j == null and Junk.there(m.static_root, x):
						j = Junk.lift(m.static_root, Transform3D.IDENTITY, x)
			if j == null:
				print("  no %s about" % id)
				continue
			j.global_position = v.to_global(Vector3(0.0, 2.6, (float(v.d.bed[0]) + float(v.d.bed[1])) * 0.5))
			j.release(t.linear_velocity + Vector3.DOWN * 2.0, Vector3(2, 1, 0), true)
			await secs(1.4)
			var where := v.to_local(j.global_position)
			var worst := 0.0
			for i in 30:
				await get_tree().physics_frame
				worst = maxf(worst, v.to_local(j.global_position).distance_to(where))
			print("  %s, truck at %.1f m/s: in the bed %s at %s, shifted %.4f m" % [id, t.speed, j.lies_in == v, where.snappedf(0.01), worst])
			check("%s lies still%s" % [id, " under way" if moving else ""], j.lies_in == v and j.body == null and worst < 0.01)
	Input.action_release("gas")


## The snatch hook: a car with somebody at the wheel is taken off the street at speed, and let go again.
func snatch() -> void:
	await _free_roam()
	var tr: Traffic = main.session.traffic
	tr.set_process(false)
	for v in tr.cars.duplicate():
		if v.ai:
			tr.remove(v)
	Save.truck = {}
	var t := tr.tow
	await _get_in(t)
	_jump(t, Vector3(-40, 0, City.street_z(38.0) + 1.8), Vector3.RIGHT)
	await secs(0.5)
	for round_: Array in [["none", -9.5, 0.0], ["behind", -9.5, 0.0], ["beside", -5.0, -3.4]]:
		if round_[0] != "none":
			Save.truck = {"snatch": 1, "winch": 1}
		var at := t.global_position
		var v := tr.spawn("sedan", Transform3D(Basis(Vector3.UP, -PI * 0.5), at + Vector3(round_[1], 0.0, round_[2])), Color(0.25, 0.05, 0.05), {"age": 0.2})
		v.stolen = false
		var n: Npc = main.session.crowd.spawn_at(["denim", {}], "ped", at + Vector3(0, 0, 9))
		n.ride(v)
		v.ai = TrafficDriver.new()
		v.add_child(v.ai)
		v.ai.setup(v, tr, Vector3.RIGHT)
		v.ai.cruise = 9.5
		v.engine_on = true
		v.linear_velocity = Vector3.RIGHT * 7.0
		t.linear_velocity = Vector3.RIGHT * 7.0
		drive_to(at + Vector3(230, 0, 0), 22.0, 8.0)
		var offered := ""
		var time := 0.0
		while time < 9.0:
			await secs(0.05)
			time += 0.05
			if roundi(time * 20.0) % 30 == 0:
				print("     . truck %s %.1f  car %s %.1f  hook to nose %.1f  same speed %.1f state %s driver %s" % [t.global_position.snappedf(0.1), t.speed, v.global_position.snappedf(0.1), v.speed, t.hitch._hook().distance_to(t.hitch._end_of(v, -1.0)), (v.linear_velocity - t.linear_velocity).length(), t.hitch.state, v.driver])
			if p.prompt == "Snatch it" and absf(t.speed) > 5.0:
				offered = p.prompt
				break
		print("  %s: prompt '%s' after %.1f s at %.1f m/s" % [round_[0], offered, time, t.speed])
		if round_[0] == "none":
			check("not without the upgrade", offered == "")
			tr.remove(v)
			await secs(1.0)
			continue
		check("offered on the move", offered != "")
		var slowest := 99.0
		await tap("shove")
		check("on the hook", t.hitch.load == v)
		for i in 60:
			await secs(0.1)
			slowest = minf(slowest, t.speed)
			if i in [4, 13, 24]:
				await snap("%s_%d" % [round_[0], i])
			if t.hitch.state == TowHitch.S.HELD:
				break
		print("     state %s, slowest %.1f m/s, driver still in: %s" % [TowHitch.S.keys()[t.hitch.state], slowest, v.driver == n])
		check("held without stopping", t.hitch.state == TowHitch.S.HELD and slowest > 1.5)
		await snap("%s_held" % round_[0])
		if round_[0] == "beside": # let go at speed
			await tap("shove")
			check("dropped on the move", t.hitch.load == null)
		await secs(1.0)
		while p.car and absf(t.speed) > 0.5:
			Input.action_press("handbrake")
			await secs(0.1)
			for a: String in ["gas", "reverse", "left", "right"]:
				if InputMap.has_action(a):
					Input.action_release(a)
			time += 0.1
			if time > 40.0:
				break
		await secs(3.5)
		check("driver got out", is_instance_valid(n) and v.driver == null)
		print("     driver is %s" % Npc.S.keys()[n.state])
		Input.action_release("handbrake")
		if t.hitch.load:
			t.hitch.release()
		await secs(1.0)
		n.queue_free()
		tr.remove(v)
		_jump(t, Vector3(-40, 0, City.street_z(38.0) + 1.8), Vector3.RIGHT)
		await secs(0.6)


## The snatch hook on cars that are parked or crawling: past them at speed, and standing near them.
func snatch_slow() -> void:
	await _free_roam()
	var tr: Traffic = main.session.traffic
	tr.set_process(false)
	for v in tr.cars.duplicate():
		if v.ai:
			tr.remove(v)
	Save.truck = {"snatch": 1, "winch": 1}
	var t := tr.tow
	await _get_in(t)
	for r: Array in [["parked_passing", 26.0, 3.2, 0.0, 9.0], ["parked_across", 26.0, 4.5, 0.0, 6.0], ["crawling_passing", 20.0, 3.4, 3.0, 9.0], ["parked_standing", -9.5, 2.0, 0.0, 0.0], ["crawling_standing", -12.0, 3.2, 2.5, 0.0]]:
		_jump(t, Vector3(-40, 0, City.street_z(38.0) + 1.8), Vector3.RIGHT)
		await secs(0.6)
		var at := t.global_position
		for o in tr.cars.duplicate(): # only the one it is about
			if o != t and is_instance_valid(o) and not o.has_meta("mine") and absf(o.global_position.z - at.z) < 12.0 and absf(o.global_position.x - at.x) < 90.0:
				tr.remove(o)
		var v := tr.spawn("sedan", Transform3D(Basis(Vector3.UP, 0.0 if r[0] == "parked_across" else -PI * 0.5), at + Vector3(r[1], 0.0, -r[2])), Color(0.25, 0.05, 0.05), {"age": 0.2})
		v.has_alarm = false
		var asked := ""
		var fastest := 0.0
		for i in 200:
			if r[3] > 0.0:
				v.linear_velocity = Vector3(r[3], v.linear_velocity.y, 0)
			if r[4] > 0.0:
				if t.speed < r[4]:
					Input.action_press("gas")
				else:
					Input.action_release("gas")
			await secs(0.05)
			if p.prompt == "Snatch it":
				asked = p.prompt
				break
		Input.action_release("gas")
		check("%s: offered" % r[0], asked != "")
		if asked == "":
			tr.remove(v)
			continue
		await tap("shove")
		check("%s: on the hook" % r[0], t.hitch.load == v)
		var was := v.global_position
		var jump := 0.0
		for i in 360:
			await get_tree().physics_frame
			jump = maxf(jump, v.global_position.distance_to(was))
			was = v.global_position
			fastest = maxf(fastest, absf(t.speed))
			if i in [20, 60, 120]:
				await snap("%s_%d" % [r[0], i])
				was = v.global_position
			if t.hitch.state == TowHitch.S.HELD:
				break
		print("  %s: state %s, furthest in one step %.2f m, truck up to %.1f m/s" % [r[0], TowHitch.S.keys()[t.hitch.state], jump, fastest])
		check("%s: held, without a leap" % r[0], t.hitch.state == TowHitch.S.HELD and jump < 0.8)
		await snap("%s_held" % r[0])
		if t.hitch.load:
			t.hitch.release()
		await secs(0.3)
		if is_instance_valid(v):
			tr.remove(v)
		await secs(1.5)


## How many people each bed, trunk and back holds.
func room() -> void:
	await _free_roam()
	for kind: String in CarSpecs.ALL:
		var v := (main.session.traffic as Traffic).spawn(kind, Transform3D(Basis.IDENTITY, Vector3(0, 0.1, 60)), Color.GRAY, {})
		var where := "bed" if v.d.has("bed") else "back"
		if v.d.has("bed") or v.d.has("hold"):
			var b := Haul.box_of(v, where)
			print("  %-14s %s %.2f x %.2f m: %d" % [kind, where, b[3] - b[2], b[0] * 2.0, Haul.places(v, where).size()])
		v.free()
		main.session.traffic.cars.erase(v)


## The tow truck's armor and ram bar at every level. --levels=0,1,2,3
func rig() -> void:
	await begin(1)
	main.session.mission.set_physics_process(false)
	var tr: Traffic = main.session.traffic
	tr.set_process(false)
	main.hud.hide()
	Game.quiet = true
	var eye := Camera3D.new()
	main.add_child(eye)
	eye.fov = 42
	var lamp := OmniLight3D.new()
	eye.add_child(lamp)
	lamp.position = Vector3(1.5, 1.2, 0)
	lamp.light_energy = 3.5
	lamp.omni_range = 12.0
	p.place(Vector3(-36, 0.1, 38), 0.0)
	var v := tr.tow
	v.global_transform = Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(-20, 0.05, 38.4))
	v.reset_physics_interpolation()
	for n: String in str(Settings.user_args.get("levels", "1,2,3")).split(","):
		Save.truck = {"armor": int(n), "ram": int(n)}
		Garage.fit(v)
		for e: Array in [["front", Vector3(2.9, 1.7, -6.2), Vector3(0.1, 0.95, -2.4)], ["nose", Vector3(-1.3, 1.25, -5.6), Vector3(0, 0.85, -3.2)], ["side", Vector3(4.6, 1.5, -1.5), Vector3(0.6, 1.15, -1.1)]]:
			eye.look_at_from_position(v.to_global(e[1]), v.to_global(e[2]))
			eye.make_current()
			await secs(0.35)
			await snap("%s_%s" % [e[0], n])
	eye.queue_free()


## Cracked glass: the pane and the spot follow the blow. Real crashes first, then blows by hand, seen from outside and from the seat.
func cracks() -> void:
	await begin(1)
	main.session.mission.set_physics_process(false)
	var tr: Traffic = main.session.traffic
	tr.set_process(false)
	main.hud.hide()
	Game.quiet = true
	var eye := Camera3D.new()
	main.add_child(eye)
	eye.fov = 50
	var lamp := OmniLight3D.new()
	eye.add_child(lamp)
	lamp.light_energy = 2.0
	lamp.omni_range = 9.0
	p.place(Vector3(-32, 0.1, 38), 0.0)
	var blow := {"left": Vector3(-0.8, 0, -1), "right": Vector3(0.8, 0, -1), "side": Vector3(1, 0, 0.1), "back": Vector3(-0.3, 0, 1)}
	for kind: String in str(Settings.user_args.get("kinds", "sedan")).split(","):
		for k: String in blow:
			var v := tr.spawn(kind, Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(-20, 0.05, 38.4)), Color(0.10, 0.012, 0.012), {"age": 0.1})
			await secs(0.2)
			v.visual.mend(v.color)
			v._impact(9.0, v.global_basis * (blow[k] as Vector3).normalized())
			var at: Vector3 = v.visual.blows[0][0] if v.visual.blows.size() else Vector3.ZERO
			print("  %s hit %s: glass at %s" % [kind, k, at])
			check("%s %s cracks on that side" % [kind, k], v.visual.blows.size() == 1 and (absf(at.x) > 0.4 and signf(at.x) == signf(blow[k].x) and (k == "side" or at.z < 0.0) if k != "back" else at.z > 0.4))
			if k == "right": # two more blows to the windshield
				v.visual.smash(v.visual.pane(Vector3(-0.35, 0, -2), 0.6), 0.35)
				v.visual.smash(v.visual.pane(Vector3(0.0, 0, -2), 0.85), 0.2)
			eye.look_at_from_position(v.to_global(Vector3(at.x * 0.5, 1.9, -3.6) if k in ["left", "right"] else Vector3(3.0, 1.6, 0.2) if k == "side" else Vector3(-0.6, 2.0, 4.2)), v.to_global(Vector3(0, 1.0, -0.6) if k in ["left", "right"] else Vector3(0, 1.0, 0.2) if k == "side" else Vector3(0, 1.0, 1.4)))
			eye.make_current()
			await secs(0.4)
			await snap("%s_%s" % [kind, k])
			if k == "right":
				p.cam.make_current()
				await _get_in(v)
				Input.action_press("view3")
				await secs(0.2)
				Input.action_release("view3")
				await secs(0.6)
				await snap("%s_seat" % kind)
				await tap("interact")
				await secs(0.6)
				p.place(Vector3(-32, 0.1, 38), 0.0)
			v.visual.mend(v.color)
			check("mended", v.visual.blows.is_empty())
			tr.remove(v)
			await secs(0.1)
	eye.queue_free()


## How much a big truck really holds: rubbish of every kind until nothing fits, then people. --kinds=boxtruck,freight
func cram() -> void:
	await _free_roam()
	Game.quiet = true
	var city: City = main.session.city
	var h := p.haul
	var tr: Traffic = main.session.traffic
	tr.set_process(false)
	main.hud.hide()
	for kind: String in str(Settings.user_args.get("kinds", "boxtruck")).split(","):
		var v := tr.spawn(kind, Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(-20, 0.05, 38.4)), Color(0.05, 0.08, 0.16), {"age": 0.1})
		v.locked = false
		var where := "bed" if v.d.has("bed") else "back"
		p.place(v.to_global(Vector3(0.1, 0.1, v.d.length * 0.5 + 0.8)), 0.0)
		face(v.to_global(Vector3(0, 1.2, 0)), -0.05)
		await secs(0.4)
		var at := h._spot()
		var full := {}
		var count := 0
		var slow := 0
		var ids := Junk.KINDS.keys()
		while full.size() < ids.size() and count < 900:
			for id: String in ids:
				if full.has(id):
					continue
				var e := {}
				var root: Node
				for m in city.makers:
					for x: Dictionary in m.loose:
						if x.id == id:
							e = x
							root = m.static_root
				if e.is_empty():
					full[id] = 0
					continue
				var j := Junk.lift(root, Transform3D(Basis.IDENTITY, p.global_position), e)
				h.thing = j
				var was := Time.get_ticks_msec()
				var room := h._room(at, j)
				slow = maxi(slow, Time.get_ticks_msec() - was)
				if room.is_empty():
					full[id] = count
					h.thing = null
					j.free()
					continue
				h._stow(at, room)
				count += 1
			await get_tree().process_frame
		await secs(0.9)
		var high := 0.0
		for j in h._things(v, where):
			high = maxf(high, j.top)
		print("  %s: %d things, up to %.2f m, one search %d ms; people without them: %d" % [kind, count, high, slow, Haul.places(v, where).size()])
		check("%s holds plenty" % kind, count >= 100)
		p.place(v.to_global(Vector3(0.3, 0.1, v.d.length * 0.5 + 2.6)), 0.0)
		face(v.to_global(Vector3(0, 1.4, 0)), 0.10)
		await secs(0.6)
		await snap("cram_" + kind)
		for j in h._things(v, where):
			j.free()
		tr.remove(v)
		await secs(0.2)


## Rubbish: lifted off the pavement, thrown at somebody and at a car, and stowed till a trunk is full.
func trash() -> void:
	await _free_roam()
	main.hud.show()
	Game.quiet = true
	var h := p.haul
	p.cam.set_foot_shot(int(Settings.user_args.get("shot", "1")))
	var city: City = main.session.city
	var got := {}
	var kinds: Array = str(Settings.user_args.get("only", "trashbag,metal_trash_can,cardboard_box_01,wooden_crate_01,old_tyre")).split(",")
	var find := func(id: String) -> Vector3: # the nearest one lying about
		var best := Vector3.INF
		var lists: Array = [[city.loose, city.static_root, Transform3D.IDENTITY]]
		for k: Vector2i in city.cells:
			lists.append([city.makers[city.cells[k].kind].loose, city.cells[k].node.get_child(0), city.cells[k].node.transform])
		for q: Array in lists:
			for e: Dictionary in q[0]:
				var at: Vector3 = q[2] * e.at
				if e.id == id and at.y < 0.3 and Junk.there(q[1], e) and at.distance_to(p.global_position) < best.distance_to(p.global_position) and not Junk._shut_in(at):
					best = at
		return best
	for id: String in kinds:
		var at: Vector3 = find.call(id)
		for a in 8:
			var off := Vector3(1.1, 0, 0).rotated(Vector3.UP, a * PI / 4.0)
			p.place(at + off + Vector3.UP * 0.15, 0.0)
			face(at + Vector3.UP * 0.25, -0.4)
			await secs(0.3)
			if p.prompt.begins_with("Pick up the"):
				break
		print("  %s at %s: '%s'" % [id, at.snappedf(0.1), p.prompt])
		if id == kinds[0]:
			await snap("before")
		await tap("interact")
		await secs(0.6)
		check("%s in hand" % id, h.thing != null and h.thing.id == id)
		if h.thing == null:
			continue
		p.cam.pitch = -0.1
		await secs(0.2)
		await snap("hold_%s" % id)
		p.place(Vector3(-20, 0.2, 33.0 + 5.0), 0.0) # out in the street, with somebody in the way
		p.cam.yaw = PI * 0.5
		var n: Npc = main.session.crowd.spawn_at(["denim", {}], "ped", p.global_position + p.forward() * 4.5)
		n.keep = true
		n.set_physics_process(false)
		await secs(0.3)
		var was := n.hp
		face(n.global_position + Vector3.UP * 1.1)
		await tap("punch")
		await secs(0.22)
		await snap("throw_%s" % id)
		await secs(0.35)
		await snap("hit_%s" % id)
		print("  hit for %.0f, state %s" % [was - n.hp, Npc.S.keys()[n.state]])
		check("%s hits home" % id, n.hp < was)
		await secs(0.8)
		check("no longer in hand", h.thing == null)
		n.queue_free()
		await secs(0.1)
	# into cars
	for q: Array in [["sedan", "back"], ["pickup", "bed"], ["compact", "back"], ["van", "back"]]:
		var v := (main.session.traffic as Traffic).spawn(q[0], Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(-20, 0.05, 36.5)), Color(0.10, 0.012, 0.012), {"age": 0.1})
		v.locked = false
		var spot := v.to_global(Vector3(0.1, 0.1, v.d.length * 0.5 + 0.7))
		var count := {}
		for i in 30:
			var id: String = kinds[i % kinds.size()]
			var e: Dictionary = {}
			var root: Node
			for m in city.makers:
				for x: Dictionary in m.loose:
					if x.id == id:
						e = x
				if not e.is_empty():
					root = m.static_root
					break
			p.place(spot, 0.0)
			p.global_position.y = 0.15
			face(v.to_global(Vector3(0, 0.8, v.d.length * 0.5 - 0.7)), -0.3)
			h.take(Junk.lift(root, Transform3D(Basis.IDENTITY, p.global_position - (e.at as Vector3)), e))
			await secs(0.42)
			if p.prompt.begins_with("No room"):
				var j := h.thing
				h.thing = null
				j.free()
				count["no room for"] = count.get("no room for", "") + " " + id
				if str(count["no room for"]).split(" ").size() > 5:
					break
				continue
			await tap("interact")
			await secs(0.5)
			count[id] = count.get(id, 0) + 1
		if h.thing: # one too many
			h.thing.free()
			h.thing = null
		print("  %s: %s" % [q[0], count])
		var things := h._things(v, q[1])
		check("%s took some" % q[0], things.size() >= 1)
		await secs(0.4)
		await snap("full_%s" % q[0])
		var ask := p.prompt
		if q[1] == "back":
			await tap("shove")
			await secs(0.9)
			check("shut and hidden", not things[0].visible)
			await tap("interact")
			await secs(0.8)
			check("open and seen", things[0].visible)
			ask = p.prompt
			await tap("interact")
			await secs(0.5)
			check("one out again: '%s'" % ask, h.thing != null)
			h.drop()
			await secs(0.4)
			check("street part put back on the ground", things.back().body != null)
			things.back().body.queue_free() # out of the way of the next car
		v.queue_free()
		main.session.traffic.cars.erase(v)
		await secs(0.2)


## Three badges: who turns up, where, and what a closed street looks like.
func escalate() -> void:
	await _free_roam()
	var tr: Traffic = main.session.traffic
	var po: Police = main.session.police
	var v := tr.spawn("sportsedan", Transform3D(Basis(Vector3.UP, -PI * 0.5), Vector3(-150, 0.1, 41.8)), Color.DARK_RED, {})
	v.locked = false
	await _get_in(v)
	_jump(v, Vector3(-150, 0, 41.8), Vector3.RIGHT)
	v.linear_velocity = Vector3(18, 0, 0)
	Game.set_wanted(2)
	po.block_cd = 0.0
	await secs(0.1)
	var ok := false
	for i in 20:
		if not po.barriers.is_empty():
			ok = true
			break
		v.linear_velocity = Vector3(18, 0, 0)
		await secs(0.1)
	check("roadblock at two badges", ok)
	if ok:
		var post: Vehicle = po.units[-1]
		print("  %.0f m ahead, %d barriers, officer %s" % [post.global_position.x - v.global_position.x, po.barriers.size(), po.officers().size()])
		await _look(post.global_transform * Vector3(-4, 2.6, 9), post.global_position + Vector3.UP, "block2")
		await _look(post.global_position + Vector3(-16, 1.7, -1.0), post.global_position + Vector3.UP, "block2_front")
		var hp := v.hp
		var hits := po.barriers.map(func(b: RigidBody3D) -> Vector3: return b.global_position)
		var target: Vector3 = hits[1]
		_jump(v, target + Vector3(-22, 0, 0), Vector3.RIGHT)
		for i in 26:
			v.linear_velocity = Vector3(20, 0, 0)
			await secs(0.05)
		await _look(target + Vector3(3, 2.5, -7), target + Vector3.UP * 0.4, "through")
		var moved := 0
		for i in po.barriers.size():
			if is_instance_valid(po.barriers[i]) and po.barriers[i].global_position.distance_to(hits[i]) > 1.0:
				moved += 1
		print("  drove through: %d barriers thrown, car lost %.0f" % [moved, hp - v.hp])
		check("barriers give way", moved > 0)
		await secs(4.0)
		check("the officer goes after you", not post.ai.post)
	for u in po.units.duplicate():
		po.units.erase(u)
		tr.remove(u)
	for n in po.officers():
		n.queue_free()
	await secs(0.2)
	Game.set_wanted(3)
	po.last_seen = p.where()
	var kinds := {}
	check("the truck is called first", po.next_sort() == "ram")
	var ahead := 0
	for i in 30:
		if absf(v.global_position.x) > 250.0:
			_jump(v, Vector3(-100, 0, 41.8), Vector3.RIGHT)
		v.linear_velocity = Vector3(14, 0, 0)
		var sort: String = ["marked", "unmarked", "ram"][i % 3]
		_jump(v, Vector3(-100 + i * 6, 0, 41.8), Vector3.RIGHT)
		var u := po.spawn_unit(62.0, sort, sort != "marked")
		if u:
			kinds[u.body_kit] = kinds.get(u.body_kit, 0) + 1
			ahead += int(sort != "marked" and u.global_position.x > v.global_position.x)
			if kinds[u.body_kit] == 1:
				var c := u.global_transform
				u.linear_velocity = Vector3.ZERO
				u.police_lights = true
				await _look(c * Vector3(-3.4, 1.6, -6.4), c * Vector3(0, 0.9, 0), u.body_kit)
			if u.body_kit != "ram" or kinds.ram > 1:
				po.units.erase(u)
				tr.remove(u)
	print("  units ", kinds, ", from ahead ", ahead)
	check("all three sorts", kinds.size() == 3)
	# let the real thing run for a while
	po.block_cd = 3.0
	var most := 0
	var ram_hits := 0
	for i in 32:
		Game.set_wanted(3)
		p.hp = 100.0
		v.hp = 100.0
		if p.car == null:
			break
		await drive_to(Vector3(66, 0, 41.8) if i % 2 else Vector3(-66, 0, 38.2), 1.0, 14.0)
		most = maxi(most, po.units.size())
	release()
	print("  most units at once %d" % most)
	check("not too many", most <= 8)


func _look(from: Vector3, at: Vector3, label: String) -> void:
	var c := Camera3D.new()
	main.add_child(c)
	c.fov = 50
	c.make_current()
	c.look_at_from_position(from, at)
	await secs(0.15)
	await snap(label)
	c.queue_free()
	p.cam.make_current()


## Lights off in a yard, plates off another car, and a change of car.
func hide() -> void:
	await _free_roam()
	var tr: Traffic = main.session.traffic
	var po: Police = main.session.police
	var v := tr.spawn("sedan", Transform3D(Basis.IDENTITY, Vector3(0, 0.1, 24)), Color.DARK_RED, {})
	v.locked = false
	await _get_in(v)
	await secs(0.6)
	Game.set_wanted(2)
	Game.spotted = true
	po.known = v.get_instance_id()
	po.known_plate = 0
	Game.unseen = 3.0
	v.lights_on = true
	await _halt()
	print("  in the alley, lights on: reach %.0f cover %.1f" % [po.reach(), po.cover()])
	check("lights on isn't hiding", not po.hidden())
	await tap("lights")
	await secs(0.3)
	print("  lights off: reach %.0f cover %.1f '%s'" % [po.reach(), po.cover(), main.hud._cover_text()])
	check("lights off hides", po.hidden() and not v.lights_on)
	await snap("dark")
	for on: bool in [true, false]:
		Game.heat = 1.6
		Game.unseen = 6.0
		v.lights_on = on
		var t := 0.0
		while Game.wanted >= 2 and t < 20.0:
			po.sees_player = false
			await secs(0.1)
			t += 0.1
		print("  lights %s: a badge lost after %.1f s" % [on, t])
		Game.set_wanted(2)
	# plates
	var other := tr.spawn("wagon", Transform3D(Basis.IDENTITY, Vector3(0, 0.1, 14)), Color.GRAY, {})
	await tap("interact")
	await secs(0.5)
	for q: Vehicle in [other, v]:
		p.place(q.global_transform * Vector3(0, 0.1, q.d.length * 0.5 + 0.7), 0.0)
		face(q.global_position)
		await secs(0.3)
		print("  behind the %s: '%s'" % [q.spec.name, p.prompt])
		Input.action_press("shove")
		await secs(1.95)
		Input.action_release("shove")
		await secs(0.2)
	check("plates fitted", v.plate == 1 and not p.plates.carrying)
	await _get_in(v)
	Game.set_wanted(2)
	po.known = v.get_instance_id()
	po.known_plate = 0
	Game.unseen = 3.0
	check("another plate fools them", po.fooled())
	print("  reach %.0f '%s'" % [po.reach(), main.hud._cover_text()])
	po.known_plate = 1
	check("until they get a look", not po.fooled())
	await _get_in(other)
	Game.set_wanted(2)
	po.known = v.get_instance_id()
	Game.unseen = 3.0
	print("  in the other one %s, known %s, plates %d and %d" % [p.car == other, po.known == other.get_instance_id(), po.known_plate, other.plate])
	check("another car fools them", p.car == other and po.fooled())


## Costa's men, and people who know the truck.
func costa() -> void:
	await _free_roam()
	Save.known = 0.9
	var tr: Traffic = main.session.traffic
	var w: Word = main.session.mission.word
	await _get_in(tr.tow)
	_jump(tr.tow, Vector3(-60, 0, 41.8), Vector3.RIGHT)
	for i in 24:
		await drive_to(Vector3(66, 0, 41.8) if i % 8 < 4 else Vector3(-66, 0, 38.2), 1.0, 9.0)
		if i > 8 and tr.cars.any(func(v: Variant) -> bool: return is_instance_valid(v) and v.has_meta("knows")):
			break
	var knew: int = tr.cars.filter(func(v: Variant) -> bool: return is_instance_valid(v) and v.has_meta("knows")).size() + main.session.crowd.npcs.filter(func(n: Variant) -> bool: return is_instance_valid(n) and n.has_meta("knows")).size()
	print("  %d drivers and walkers looked at the truck" % knew)
	check("the truck is noticed", knew > 0)
	Game.set_wanted(0)
	Save.known = 0.0
	var sent := false
	for i in 20:
		sent = w.send()
		if sent:
			break
		await secs(0.3)
	check("a crew is sent", sent)
	var c := w.crew
	var near := 1e9
	for i in 30:
		p.hp = 100.0
		tr.tow.hp = 100.0
		await drive_to(Vector3(66, 0, 41.8) if i % 8 < 4 else Vector3(-66, 0, 38.2), 1.0, 8.0)
		near = minf(near, c.v.global_position.distance_to(p.where()))
		if i % 5 == 0:
			print("     crew at %s going %.1f, condition %.0f, %d turns to go, clear %s, stuck %.1f; you at %s" % [c.v.global_position.round(), c.v.speed, c.v.hp, c.path.size(), c.clear_run, c.stuck, p.where().round()])
	print("  chased: closest %.1f m" % near)
	check("they catch up", near < 11.0)
	release()
	await _halt()
	var t := 0.0
	while c.standing().any(func(n: Npc) -> bool: return n.state == Npc.S.DRIVE) and t < 25.0:
		p.hp = 100.0
		await secs(0.25)
		t += 0.25
	print("  out of the car after %.1f s" % t)
	check("both get out", t < 25.0)
	await tap("interact")
	await secs(1.2)
	await snap("crew")
	var cash := Save.cash
	for n in c.standing():
		n.take_hit(200.0, p.global_position, false)
	await secs(1.0)
	check("beaten and paid for", Save.cash > cash and Save.beaten > 0)


## A counter, a heavy hit, a raised guard and the crowbar.
func brawl2() -> void:
	await _free_roam()
	Game.quiet = true
	p.place(Vector3(1, 0.1, 8), 0.0)
	var cr: Crowd = main.session.crowd
	var foe := func(hp: float) -> Npc:
		for o in cr.npcs:
			if is_instance_valid(o) and o.role == "thug":
				o.queue_free()
		var n: Npc = cr.spawn_at(Crowd.THUGS[0], "thug", p.global_position + p.forward() * 1.4)
		n.keep = true
		n.hp = hp
		n._start_fight()
		n.timer = 1e9
		return n
	var n: Npc = foe.call(500.0)
	var parried := 0
	var early := 0
	for i in 8:
		n.swing = -1.0
		n.cover = 0.0
		n.stun = 0.0
		n.next_swing = 0.1
		p.hp = 100.0
		p.stamina = 1.0
		p.block_age = 9.0
		var t := 0.0
		while n.swing < (0.25 if i < 6 else 0.0) and t < 3.0:
			face(n.global_position)
			await get_tree().physics_frame
			t += 1.0 / 60.0
		Input.action_press("block")
		if i >= 6: # held up from the start: an ordinary block
			while n.swing < 0.36 and n.swing >= 0.0:
				await get_tree().physics_frame
		await secs(0.3)
		if p.opening > 0.0:
			parried += int(i < 6)
			early += int(i >= 6)
		Input.action_release("block")
		if i == 1:
			await snap("countered")
		await secs(0.2)
		p.place(Vector3(1, 0.1, 8), 0.0)
		n.global_position = Vector3(1, 0.1, 6.6)
		n.knock = Vector3.ZERO
	print("  turned aside %d of 6 late blocks, %d of 2 early ones" % [parried, early])
	check("late blocks counter", parried >= 5)
	var hits := {}
	for kind: String in ["punch", "answer", "heavy", "bar", "bar heavy", "guarded", "guard broken"]:
		n = foe.call(1000.0)
		n.set_physics_process(false)
		p.stamina = 1.0
		p.hp = 100.0
		p.draw_bar(kind.begins_with("bar"))
		p.place(Vector3(1, 0.1, 8), 0.0)
		n.global_position = Vector3(1, 0.1, 6.7)
		await secs(0.4)
		face(n.global_position)
		n.cover = 5.0 if kind.begins_with("guard") else 0.0
		p.opening = 1.0 if kind == "answer" else 0.0
		if kind in ["heavy", "bar heavy", "guard broken"]:
			Input.action_press("punch")
			await secs(1.35)
			check("%s wound up" % kind, p.charge > 0.9)
			n.hp = 1000.0
			n.cover = 5.0 if kind == "guard broken" else 0.0
			n.global_position = Vector3(1, 0.1, 6.7)
			await snap(kind.replace(" ", "_") + "_wound")
			Input.action_release("punch")
			await secs(0.08)
			await snap(kind.replace(" ", "_") + "_hit")
		else:
			await tap("punch")
			await secs(0.2)
			if kind.begins_with("bar"):
				await snap("bar_swing")
		await secs(0.8)
		hits[kind] = roundi(1000.0 - n.hp)
	print("  damage ", hits)
	check("heavy hurts more", hits.heavy > hits.punch * 1.7)
	check("guard stops a punch, not a heavy hit", hits.guarded < 8 and hits["guard broken"] > 25)
	check("crowbar hurts more", hits.bar > hits.punch)
	p.cam.set_foot_shot(2)
	p.draw_bar(true)
	await secs(1.0)
	await snap("bar_carried")
	await _look(p.global_position + Vector3(1.3, 1.4, -1.9), p.global_position + Vector3.UP * 1.1, "bar_front")
	p.draw_bar(false)


## Each street event, start to finish.
func street() -> void:
	await _free_roam()
	var e: Events = main.session.mission.events
	var tr: Traffic = main.session.traffic
	var start := func(kind: String) -> bool:
		Game.set_wanted(0)
		for i in 40:
			if e.begin(kind):
				return true
			await secs(0.1)
		return false
	var cash := Save.cash
	check("mugging starts", await start.call("mugging"))
	var th: Npc = e.ev.thief
	p.place(e.ev.at + Vector3(0, 0.1, 5.0) * (1.0 if absf(e.ev.at.z - City.street_z(e.ev.at.z)) < 9.0 else 0.0) + Vector3(3, 0.1, 0), 0.0)
	face(th.global_position)
	await secs(0.8)
	await snap("mugging")
	print("  he is ", Npc.S.keys()[th.state])
	th.take_hit(200.0, p.global_position, false)
	await secs(2.5)
	p.place(Vector3(th.lying_at().x, 0.15, th.lying_at().z + 0.8), 0.0)
	await secs(0.3)
	print("  '%s'" % p.prompt)
	await tap("shove")
	await secs(0.3)
	var a: Npc = e.ev.victim
	p.place(a.global_position + Vector3(1.2, 0, 0), 0.0)
	await secs(0.3)
	print("  '%s'" % p.prompt)
	await tap("shove")
	await secs(0.3)
	check("bag returned, paid", Save.cash > cash and e.ev.is_empty())
	e.wait = 1e9
	cash = Save.cash
	check("stalled car", await start.call("stall"))
	var v: Vehicle = e.ev.car
	var mine := tr.spawn("sedan", v.global_transform * Transform3D(Basis.IDENTITY, Vector3(-3.0, 0.05, -14)), Color.GRAY, {})
	mine.locked = false
	await _get_in(mine)
	_jump(mine, v.global_transform * Vector3(-1.2, 0, -v.d.length - 0.8), v.global_transform.basis.z)
	await _halt()
	await secs(0.5)
	await snap("stall")
	print("  '%s'" % p.prompt)
	Input.action_press("shove")
	await secs(3.0)
	Input.action_release("shove")
	await secs(1.5)
	check("jump started and drove off", Save.cash > cash and v.driver != null)
	e.wait = 1e9
	cash = Save.cash
	check("racers", await start.call("racers"))
	print("  %d racing" % e.ev.cars.size())
	var t := 0.0
	var gap := 1e9
	while not e.ev.is_empty() and t < 60.0:
		var lead: Variant = null
		for c: Variant in e.ev.cars:
			if is_instance_valid(c) and c.hp > 0.0 and c.driver and (lead == null or c.global_position.distance_to(p.where()) < lead.global_position.distance_to(p.where())):
				lead = c
		mine.hp = 100.0
		p.hp = 100.0
		if is_instance_valid(lead):
			gap = lead.global_position.distance_to(p.where())
			if gap > 25.0 and e.ev.age > 6.0:
				_jump(mine, lead.global_transform * Vector3(0, 0, 13), -lead.global_transform.basis.z)
				mine.linear_velocity = lead.linear_velocity
			if gap < 16.0:
				mine.linear_velocity = lead.linear_velocity
				await secs(0.25)
			else:
				await drive_to(lead.global_position, 0.25, 22.0)
			if fmod(t, 8.0) < 0.2 and not e.ev.is_empty():
				print("     with them for %.0f s, leader %.1f m/s, you %.1f, %d stops left" % [e.ev["with"], lead.speed, p.car.speed if p.car else -1.0, lead.ai.stops.size()])
			if t < 0.3 or absf(t - 9.0) < 0.13:
				await snap("racers")
		else:
			await secs(0.25)
		t += 0.25
	print("  over after %.0f s, last gap %.0f" % [t, gap])
	check("kept up and was paid", Save.cash > cash)
	release()
	for robber: bool in [false, true]:
		e.wait = 1e9
		cash = Save.cash
		check("stranger", await start.call("ride"))
		e.ev.robber = robber
		mine.hp = 100.0
		p.hp = 100.0
		var n: Npc = e.ev.who
		_jump(mine, e.ev.at + (Vector3(City.avenue_x(e.ev.at.x), 0, e.ev.at.z) - e.ev.at if absf(e.ev.at.x - City.avenue_x(e.ev.at.x)) < 9.0 else Vector3(e.ev.at.x, 0, City.street_z(e.ev.at.z)) - e.ev.at) * 0.45, Vector3.RIGHT if absf(e.ev.at.z - City.street_z(e.ev.at.z)) < 9.0 else Vector3.BACK)
		await _halt()
		await secs(0.4)
		print("  '%s'" % p.prompt)
		await snap("ride")
		await tap("shove")
		await secs(0.4)
		check("they get in", n.state == Npc.S.DRIVE and n.car == mine)
		_jump(mine, e.ev.to, Vector3.RIGHT)
		await _halt()
		await secs(0.5)
		if robber:
			print("     stage %s, state %s, car speed %.2f, %.1f m from the place" % [e.ev.get("stage"), Npc.S.keys()[n.state], mine.speed, mine.global_position.distance_to(e.ev.to) if e.ev.has("to") else -1.0])
			check("they turn on you", n.state == Npc.S.FIGHT and n.armed)
			await tap("interact")
			await secs(0.6)
			await snap("robber")
			n.take_hit(300.0, p.global_position, false)
			await secs(0.4)
		check("ride paid", Save.cash > cash)
		if p.car == null:
			await _get_in(mine)


## Records what comes out of the speakers: every engine through its range, each radio station, the voices. Run with --audio.
## Drives four kinds of car flat out and checks that the engine climbs once in each gear.
func revs() -> void:
	await _free_roam()
	for i in 2:
		AudioServer.set_bus_mute(AudioServer.get_bus_index(["Ambience", "Music"][i]), true)
	var rec := AudioEffectRecord.new()
	AudioServer.add_bus_effect(0, rec)
	var tr: Traffic = main.session.traffic
	tr.set_process(false)
	for v in tr.cars.duplicate():
		if v != tr.tow:
			tr.remove(v)
	for kind: String in ["muscle", "compact", "sports", "boxtruck"]:
		var v := tr.spawn(kind, Transform3D(Basis(Vector3.UP, -PI * 0.5), Vector3(-20, 0.1, 41.8)), Color.GRAY, {})
		v.locked = false
		await _get_in(v)
		p._tune_radio(3)
		await secs(0.4)
		p.set_physics_process(false)
		v.set_physics_process(false) # the car stands still while its speed is made up, so nothing gets in the way
		v.freeze = true
		rec.set_recording_active(true)
		var ups := 0
		var dips := 0
		var last_rpm := v.rpm
		var last_gear := v.gear
		var falling := false
		var shifts := []
		for i in 600:
			var t := i / 60.0
			v.throttle = 1.0
			v.speed = v.spec.top * 0.86 * (1.0 - exp(-t / 4.0))
			v._gearbox(1.0 / 60.0, true)
			v._sound(true)
			if v.gear != last_gear:
				ups += 1
				shifts.append(snappedf(t, 0.1))
				last_gear = v.gear
			if v.rpm < last_rpm - 0.0015 and not falling:
				falling = true
				dips += 1
			elif v.rpm > last_rpm:
				falling = false
			last_rpm = v.rpm
			await get_tree().physics_frame
		rec.set_recording_active(false)
		rec.get_recording().save_to_wav("res://.cache/revs_%s.wav" % v.engine_sort())
		print("  %s: %d shifts at %s, engine speed fell %d times" % [kind, ups, shifts, dips])
		check("one climb per gear", ups >= 3 and dips == ups)
		p.set_physics_process(true)
		v.speed = 0.0
		p._exit_car()
		await secs(0.3)
		tr.remove(v)


func listen() -> void:
	await _free_roam()
	for i in 2:
		AudioServer.set_bus_mute(AudioServer.get_bus_index(["Ambience", "Music"][i]), i == 0)
	Sfx.music.ambient.volume_db = -80.0
	var rec := AudioEffectRecord.new()
	AudioServer.add_bus_effect(0, rec)
	var take := func(name_: String, seconds: float) -> void:
		rec.set_recording_active(true)
		await secs(seconds)
		rec.set_recording_active(false)
		rec.get_recording().save_to_wav("res://.cache/heard_%s.wav" % name_)
	var tr: Traffic = main.session.traffic
	tr.set_process(false)
	for v in tr.cars.duplicate():
		if v != tr.tow:
			tr.remove(v)
	for kind: String in ["muscle", "compact", "sports", "boxtruck"]:
		var v := tr.spawn(kind, Transform3D(Basis(Vector3.UP, -PI * 0.5), Vector3(-20, 0.1, 41.8)), Color.GRAY, {})
		v.locked = false
		await _get_in(v)
		p._tune_radio(3)
		await secs(0.6)
		v.set_physics_process(false)
		v.freeze = true
		v.throttle = 1.0
		var run := func() -> void:
			for i in 60:
				v.rpm = 0.13 + 0.87 * i / 60.0
				v._sound(true)
				await secs(0.1)
		run.call()
		await take.call("engine_%s" % v.engine_sort(), 6.0)
		if kind == "muscle":
			v.engine_on = false
			v._sound(false)
			for i in 3:
				p._tune_radio(i)
				await take.call("radio_%d" % i, 5.0)
				check("station %d plays" % i, p.radio.speaker.playing)
				print("     item %d, %.1f s into it, %.0f dB, %.1f m off" % [p.radio.item, p.radio.speaker.get_playback_position(), p.radio.speaker.volume_db, p.radio.speaker.global_position.distance_to(p.cam.global_position)])
			p._tune_radio(3)
		p._exit_car()
		await secs(0.3)
		tr.remove(v)
	var lines := []
	for n in range(1, Nights.count() + 1):
		_lines(Nights.steps(n), lines)
	var mute := lines.filter(func(l: Array) -> bool: return Sfx.line_stream(l[0], l[1]) == null)
	print("  %d lines in the story, %d without a voice %s" % [lines.size(), mute.size(), mute.slice(0, 6)])
	check("every line is spoken", mute.is_empty())
	Game.say("SAL", lines.filter(func(l: Array) -> bool: return l[0] == "SAL")[0][1], 3.0)
	await take.call("sal", 4.0)
	Game.say("NICK", "Too close. Back off.", 3.0)
	await take.call("nick", 2.5)


func _lines(x: Variant, out: Array) -> void:
	if x is Array and x.size() == 2 and x[0] is String and x[1] is String and x[0] == x[0].to_upper():
		out.append(x)
	elif x is Array:
		for y: Variant in x:
			_lines(y, out)
	elif x is Dictionary:
		for y: Variant in x.values():
			_lines(y, out)


## Bodies into everything that can hold them: opens it, fills it up, takes one out, shuts it. --kinds=sedan,... --where=back|seat|bed|bin
func stow() -> void:
	await begin(1)
	main.session.mission.set_physics_process(false)
	var tr: Traffic = main.session.traffic
	tr.set_process(false)
	main.hud.hide()
	Game.quiet = true
	var h := p.haul
	p.cam.set_foot_shot(2)
	var where: String = Settings.user_args.get("where", "back")
	var fill := int(Settings.user_args.get("fill", "9"))
	for kind: String in str(Settings.user_args.get("kinds", "sedan,hatch,van")).split(","):
		var v: Vehicle = null
		var box: Node3D
		if where == "bin":
			var best := 1e9
			for b: Node3D in get_tree().get_nodes_in_group("dumpsters"):
				if b.global_position.distance_to(p.global_position) < best:
					best = b.global_position.distance_to(p.global_position)
					box = b
			check("a dumpster is about", box != null)
		else:
			v = tr.spawn(kind, Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(-20, 0.05, 36.5)) if where not in ["seat", "front"] else Transform3D(Basis(Vector3.UP, -PI * 0.5), Vector3(-20, 0.05, 38.4)), Color(0.10, 0.012, 0.012), {"age": 0.1})
			v.locked = false
			box = v
		var spot := Vector3(1.25, 0.1, 0.4) if v == null else Vector3(0.1, 0.1, v.d.length * 0.5 + 0.7) if where not in ["seat", "front"] else Vector3(v.d.half_width + 0.6, 0.1, float(v.d.passenger[2]) if where == "front" or v.d.doors.size() < 3 else float(v.d.bench[1]))
		var go := func() -> void:
			p.place(box.to_global(spot), 0.0)
			p.global_position.y = 0.15
			face(box.to_global(Vector3(0, 0.8, 0 if v == null else spot.z - 1.4 if where not in ["seat", "front"] else spot.z)), -0.3)
		var room := Haul.places(box, "back" if where == "bin" else where).size()
		var put := 0
		var asked := ""
		for i in mini(room, fill) + (1 if fill > room else 0):
			var n: Npc = main.session.crowd.spawn_at([["denim", "jacket", "worker", "brown"][i % 4], {}], "ped", box.to_global(spot + Vector3(3.0, 0, 0.5) if where not in ["seat", "front"] else spot + Vector3(2.5, 0, 0)))
			n.keep = true
			await secs(0.1)
			n._knock_out(Vector3(0.6, 0.5, 0), Vector3.ZERO, "Pelvis")
			await secs(0.25)
			go.call()
			h.pick(n)
			await secs(0.75)
			asked = p.prompt
			await tap("interact")
			await secs(0.3 if i > 0 else 0.4)
			if i == 0:
				await snap("%s_%s_going_in" % [kind, where])
			await secs(0.5)
			if n.lies_in == box:
				put += 1
			else:
				h.drop()
				n.queue_free()
		await secs(0.6)
		print("  %s %s: %d places, %d put in, last prompt '%s'" % [kind, where, room, put, asked])
		check("%s took them" % kind, put == mini(room, fill))
		var worst := 0.0
		for n in main.session.crowd.npcs:
			if is_instance_valid(n) and n.lies_in == box and v:
				for b in n.human.pose.in_frame.values():
					var o: Vector3 = (b as Transform3D).origin
					var w: float = v.d.bed[2] if where == "bed" else v.d.half_width - 0.10
					worst = maxf(worst, maxf(absf(o.x) - w, o.z - v.d.length * 0.5 + 0.05))
					if where == "back" and v.d.has("parts") and v.d.lid:
						worst = maxf(worst, o.y - v.d.belt)
		print("     furthest outside: %.2f m" % maxf(0.0, worst))
		var eye := Camera3D.new()
		main.add_child(eye)
		eye.fov = 55
		var look_at := box.to_global(Vector3(0, 0.8, 0) if v == null else Vector3(0, 0.7, v.d.length * 0.5 - 0.8) if where not in ["seat", "front"] else Vector3(0, 0.75, spot.z))
		eye.look_at_from_position(box.to_global(Vector3(2.0, 2.4, 0.9) if v == null else Vector3(0.9, 2.3, v.d.length * 0.5 + 1.7) if where not in ["seat", "front"] else Vector3(2.6, 1.7, spot.z + 0.5)), look_at)
		eye.make_current()
		var lamp := OmniLight3D.new()
		eye.add_child(lamp)
		lamp.light_energy = 3.0
		await secs(0.3)
		if where in ["seat", "front"]: # nobody in the picture but them
			p.place(v.to_global(Vector3(0, 0.1, -9)), 0.0)
			eye.look_at_from_position(v.to_global(Vector3(2.9, 1.65, spot.z + 0.1)), v.to_global(Vector3(0, 0.75, spot.z)))
			await secs(0.4)
			await snap("%s_%s_side" % [kind, where])
			eye.look_at_from_position(v.to_global(Vector3(1.9, 1.9, spot.z - 1.9)), v.to_global(Vector3(0.3, 0.8, spot.z)))
			await secs(0.2)
		await snap("%s_%s_full" % [kind, where])
		p.cam.make_current()
		if where != "bed":
			go.call()
			await secs(0.3)
			await tap("shove")
			await secs(0.9)
			check("%s shut" % kind, not (box.open if v == null else v.visual.parts.shell != null))
			eye.make_current()
			await snap("%s_%s_shut" % [kind, where])
			p.cam.make_current()
			go.call()
			await secs(0.2)
			asked = p.prompt
			await tap("interact")
			await secs(0.7)
			print("     then '%s', then '%s'" % [asked, p.prompt])
			if Settings.user_args.has("drive") and v: # a drive across town, and a look in the trunk at the other end
				await tap("shove")
				await secs(0.6)
				await _get_in(v)
				await secs(0.3)
				_jump(v, Vector3(150, 0, City.street_z(120.0) + 1.8), Vector3.RIGHT)
				await secs(5.0)
				await _halt()
				var hidden: int = main.session.crowd.npcs.filter(func(o: Variant) -> bool: return is_instance_valid(o) and o.lies_in == v and not o.human.visible).size()
				await tap("interact")
				await secs(0.6)
				go.call()
				await secs(0.3)
				await tap("interact")
				await secs(1.0)
				var seen_: int = main.session.crowd.npcs.filter(func(o: Variant) -> bool: return is_instance_valid(o) and o.lies_in == v and o.human.visible).size()
				print("     across town: %d hidden under the lid, %d seen with it open, prompt '%s'" % [hidden, seen_, p.prompt])
				check("still in there, and seen", seen_ == put)
				p.cam.set_foot_shot(1)
				face(v.to_global(Vector3(0, 0.6, v.d.length * 0.5 - 0.6)), -0.2)
				await secs(0.4)
				await snap("%s_%s_reopened" % [kind, where])
				p.cam.set_foot_shot(2)
		go.call()
		await secs(0.2)
		await tap("interact")
		await secs(0.8)
		check("%s: one taken out" % kind, h.who != null)
		if h.who:
			var from := p.global_position
			var back := box.global_position - from
			p.cam.yaw = atan2(back.x, back.z)
			Input.action_press("fwd")
			Input.action_press("sprint")
			await secs(1.4)
			print("     running with them at %.1f m/s" % Vector2(p.velocity.x, p.velocity.z).length())
			await snap("%s_%s_run" % [kind, where])
			Input.action_release("sprint")
			Input.action_release("fwd")
			h.drop()
		eye.queue_free()
		for n: Npc in main.session.crowd.npcs.duplicate():
			if is_instance_valid(n) and n.lies_in == box:
				n.queue_free()
		if v:
			tr.remove(v)
		await secs(0.2)


## Arrows on the street to a place marked on the map.
func arrows() -> void:
	await _free_roam()
	main.hud.hide()
	Game.quiet = true
	main.session.mission.waypoint = Vector3(150, 0, -190)
	var a: WayArrows = main.session.mission.find_children("*", "WayArrows", true, false)[0]
	await secs(3.0)
	p.cam.set_foot_shot(2)
	var ok := 0
	for i in 5:
		if i > 0:
			var leg := a.path[mini(i, a.path.size() - 2)].lerp(a.path[mini(i + 1, a.path.size() - 1)], 0.35 if i % 2 else 0.8)
			p.place(leg + Vector3(1.9, 0.2, 0), 0.0)
			await secs(0.4)
		var first := a.global_transform * a.multimesh.get_instance_transform(3)
		face(first.origin, -0.25)
		await secs(0.5)
		ok += int(first.origin.distance_to(p.global_position) < 40.0)
		print("  at %s, fourth arrow at %s pointing %s, way of %d" % [p.global_position.round(), first.origin.round(), (-first.basis.z.normalized()).snappedf(0.1), a.path.size()])
		await snap("arrows_%d" % i)
	check("arrows lie near the player", ok == 5)


## City buses and cargo trucks: they turn up by themselves, buses stop in every block, and neither gets stuck.
func buses() -> void:
	await _free_roam()
	main.hud.hide()
	Game.quiet = true
	var tr: Traffic = main.session.traffic
	p.place(Vector3(20, 0.2, 48.2), 0.0)
	var seen := {}
	var stops := {}
	var still := {}
	var far := {}
	var last := {}
	var t := 0.0
	var shot := 0
	while t < float(Settings.user_args.get("time", "60")):
		await secs(0.25)
		t += 0.25
		for v: Vehicle in tr.cars:
			if not is_instance_valid(v) or not v.ai is TrafficDriver or not v.kind in ["citybus", "freight"]:
				continue
			var id := v.get_instance_id()
			seen[id] = v.kind
			far[id] = far.get(id, 0.0) + (v.global_position.distance_to(last[id]) if last.has(id) else 0.0)
			last[id] = v.global_position
			if absf(v.speed) < 0.4:
				still[id] = still.get(id, 0.0) + 0.25
				if v.ai.dwell > 0.3 and v.ai.dwell < 0.6:
					stops[id] = stops.get(id, 0) + 1
			if shot < 4 and v.global_position.distance_to(p.global_position) < 95.0 and int(t * 4) % 6 == 0:
				var c := Camera3D.new()
				main.add_child(c)
				c.fov = 58
				c.look_at_from_position(v.global_transform * Vector3(6.5 if shot % 2 else -5.5, 2.6, -11.0), v.global_transform * Vector3(0, 1.2, 0))
				c.make_current()
				await secs(0.4)
				await snap("%s_%d" % [v.kind, shot])
				c.queue_free()
				p.cam.make_current()
				shot += 1
	for id: int in seen:
		print("  at %s: %.0f m, still %.0f s, %d stops" % [seen[id], far[id], still.get(id, 0.0), stops.get(id, 0)])
	check("a city bus came by", seen.values().has("citybus"))
	check("a cargo truck came by", seen.values().has("freight"))
	check("a bus made a stop", not stops.is_empty())


## Every blow as a strip of pictures from the side, thrown by one and taken by another.
func moves() -> void:
	await _free_roam()
	main.hud.hide()
	Game.quiet = true
	p.place(Vector3(1, 0.1, 14), 0.0)
	var cr: Crowd = main.session.crowd
	var a: Npc = cr.spawn_at(["denim", {}], "thug", Vector3(0.0, 0.03, 8.0))
	var b: Npc = cr.spawn_at(["jacket", {}], "thug", Vector3(0.0, 0.03, 6.75))
	for n: Npc in [a, b]:
		n.set_physics_process(false)
		n.moves = Brawler.new(n.human)
		n.human.play("idle")
	b.rotation.y = PI
	var l := OmniLight3D.new()
	main.add_child(l)
	l.position = Vector3(3.5, 3.0, 7.0)
	l.light_energy = 5.0
	l.omni_range = 12.0
	var c := Camera3D.new()
	main.add_child(c)
	c.fov = 42
	c.look_at_from_position(Vector3(3.3, 1.45, 8.0) if not Settings.user_args.has("front") else Vector3(1.9, 1.6, 5.2), Vector3(0, 1.0, 7.5))
	c.make_current()
	var step := 1.0 / 60.0
	for m: String in Brawler.MOVES:
		if Settings.user_args.has("only") and not m in str(Settings.user_args.only).split(","):
			continue
		a.human.tool(m == "bar")
		a.moves.act = ""
		for i in 40:
			a.moves.update(step, true)
			b.moves.update(step, true)
			await get_tree().process_frame
		var long := 0.62
		var t := 0.0
		var done := false
		var marks := [0.0, 0.26, 0.5, 0.64, 0.85]
		a.moves.act = m
		while t < long:
			a.moves.k = t / long
			if not done and t / long > 0.5:
				done = true
				b.moves.hit(Vector3(0, 0, -1), 0.6, m)
			a.moves.update(step, true)
			b.moves.update(step, true)
			await get_tree().process_frame
			t += step
			if not marks.is_empty() and t / long >= marks[0]:
				marks.pop_front()
				await snap("%s_%d" % [m, 5 - marks.size()])
	c.queue_free()


## A fight as it is meant to look: clicks in a quick rhythm against one who fights back, seen from the side.
func flurry() -> void:
	await _free_roam()
	main.hud.hide()
	Game.quiet = true
	p.place(Vector3(1, 0.1, 9.6), 0.0)
	var own := Settings.user_args.has("own") # through his eyes
	p.cam.set_foot_shot(1 if own else 2)
	var n: Npc = main.session.crowd.spawn_at(Crowd.THUGS[0], "thug", Vector3(1, 0.1, 6.6))
	n.keep = true
	n.hp = float(Settings.user_args.get("hp", 260))
	n._start_fight()
	n.timer = 1e9
	var c := Camera3D.new()
	main.add_child(c)
	c.fov = 46
	if not own:
		c.make_current()
	var l := OmniLight3D.new()
	main.add_child(l)
	l.light_energy = 4.0
	l.omni_range = 12.0
	var seen := {}
	var theirs := {}
	var ducked := 0
	var landed := 0
	var last := n.hp
	var was := 0.0
	var walked := 0.0
	var at := n.global_position
	var shot := 0
	for i in 60 * 22:
		await get_tree().physics_frame
		if not is_instance_valid(n) or n.state == Npc.S.DOWN:
			break
		p.hp = 100.0
		p.stamina = 1.0
		face(n.global_position)
		var mid := (p.global_position + n.global_position) * 0.5
		c.look_at_from_position(mid + Vector3(2.9, 1.5, 0.4), mid + Vector3.UP * 1.05)
		l.position = mid + Vector3(2.6, 3.0, -0.6)
		if p.global_position.distance_to(n.global_position) < 2.6 and i % 22 == 0 and i % 330 < 200:
			Input.action_press("punch")
		elif i % 22 == 4:
			Input.action_release("punch")
		if p.action != "":
			seen[p.blow] = true
		if n.swing >= 0.0:
			theirs[n.blow] = true
		if n.moves and n.moves.slip > was:
			ducked += 1
		was = n.moves.slip if n.moves else 0.0
		landed += int(n.hp < last)
		last = n.hp
		walked += at.distance_to(n.global_position)
		at = n.global_position
		if own:
			p.cam.pitch = -0.12
			if p.action == "" or p.blow in ["jab", "cross"] or absf(p.action_t - p._hit_at()) > 0.02:
				continue
		elif i % 9 != 0:
			continue
		if i > 60 and shot < 24:
			shot += 1
			await snap("f%02d" % shot)
	Input.action_release("punch")
	print("  thrown %s, theirs %s, landed %d, ducked %d, they moved %.1f m, left %.0f" % [seen.keys(), theirs.keys(), landed, ducked, walked, last])
	check("a run of different blows", seen.size() >= 5)
	check("they fight back with more than one", theirs.size() >= 3)
	check("blows land", landed >= 5)
	check("they keep moving", walked > 6.0)
	await secs(1.0)
	await snap("end")


## The fight ring from outside the fence: the menu, a bet on two others, and what else there is.
func ringside() -> void:
	await _free_roam()
	main.hud.hide()
	Save.cash = 3000
	var j: Jobs = main.session.mission.jobs
	var q := Vector3.INF
	for x in range(-3, 4):
		for z in range(-3, 4):
			for s in Jobs.spots(main.session.city, Vector2i(x, z)):
				if s.kind == "fights" and q == Vector3.INF and City.inside(s.at, -30.0):
					q = s.at
	p.place(q + Vector3(-7.0, 0.2, 0.5), 0.0)
	await secs(2.0)
	face(q)
	await secs(0.3)
	print("  prompt '%s' at %.1f m, %d people about" % [p.prompt, p.global_position.distance_to(q), main.session.crowd.posts.size()])
	check("prompt from ringside", p.prompt.begins_with("Fight ring"))
	await tap("shove")
	await secs(0.4)
	check("menu open", Game.mode == Game.Mode.PAUSE)
	await snap("menu")
	p.hp = 50.0
	j.patch_up()
	j.drink()
	print("  health %.0f, numb %.0f, tip: %s" % [p.hp, p.numb, j.ask_around()])
	check("patched up", p.hp > 99.0)
	var wins := 0
	for i in int(Settings.user_args.get("bouts", "3")):
		if j.card.is_empty():
			j._new_card()
		main.menus._resume()
		var cash := Save.cash
		var c := j.card.duplicate(true)
		j.stake = 100
		j.near = {"kind": "fights", "at": q}
		j.bet(i % 2)
		p.place(q + Vector3(-6.6, 0.2, 0.5), 0.0)
		var t := 0.0
		var pics := 0
		while not j.job.is_empty() and t < 75.0:
			face(q)
			await secs(0.1)
			t += 0.1
			if i == 0 and pics < 8 and t > 2.0 + pics * 1.1 and DisplayServer.get_name() != "headless":
				if pics == 0:
					var e := Camera3D.new()
					main.add_child(e)
					e.fov = 60
					e.look_at_from_position(q + Vector3(-3.6, 2.0, 3.6), q + Vector3(0.4, 0.9, -0.4))
					e.make_current()
				await snap("bout")
				pics += 1
		wins += int(Save.cash > cash)
		print("  bout %d: %s x%.2f might %.2f, %s x%.2f might %.2f, on %d: %.0f s, cash %+d" % [i, c[0].name, c[0].pays, c[0].might, c[1].name, c[1].pays, c[1].might, i % 2, t, Save.cash - cash])
		check("bout over", j.job.is_empty() and t > 4.0)
		await secs(1.0)
	p.cam.make_current()
	j.near = {"kind": "fights", "at": q}
	j._start_fight(j.near, true)
	await secs(2.6)
	var foe: Npc = j.job.foe
	face(foe.global_position)
	check("he has a crowbar", foe.armed)
	await snap("bar")
	foe._knock_out(Vector3.ZERO, Vector3.ZERO, "Head")
	await secs(0.5)
	check("crowbar purse paid", j.job.is_empty())


## Tows one car after another into the yard: each is paid for once and taken away. With somebody in the trunk it waits.
func wallrow() -> void:
	assert(Settings.user_args.has("savefile"))
	Save.yard = []
	Save.garage = []
	await _free_roam()
	Game.quiet = true
	var tr: Traffic = main.session.traffic
	p.place(Vector3(18, 0.1, -40), 0.0)
	p.cam.yaw = 0.0 # looking away down the street
	face(Vector3(18, 1.5, -60))
	for k: String in ["sedan", "van", "garbage", "mini", "citybus", "limo", "pickup", "freight", "wedge"]:
		var v := tr.spawn(k, Transform3D(Basis(Vector3.UP, 0.3), Vector3(17.5, 0.06, -19.0)), Color(0.10, 0.05, 0.03), {"age": 0.5})
		v.stolen = true
		tr.tow.global_position = Vector3(18, 0.1, -48)
		await secs(0.4)
		var cash := Save.cash
		tr.leave(v)
		main.session.mission.dropped(v)
		var t := 0.0
		while t < 9.0 and is_instance_valid(v):
			await secs(0.25)
			t += 0.25
		check("%s: paid $%d and gone after %.1f s" % [k, Save.cash - cash, t], Save.cash > cash and t < 9.0 and Save.yard.is_empty())
	var v := tr.spawn("sedan", Transform3D(Basis(Vector3.UP, 0.3), Vector3(17.5, 0.06, -19.0)), Color(0.10, 0.05, 0.03), {})
	v.stolen = true
	var n: Npc = main.session.crowd.spawn_at(["denim", {}], "ped", Vector3(17.0, 0.1, -16.0))
	n.go_limp(200.0)
	await secs(1.0)
	p.haul._lay(n, {"node": v, "where": "back"}, 0)
	await secs(1.0)
	main.session.mission.dropped(v)
	await secs(6.0)
	check("somebody in the trunk: it stays", is_instance_valid(v) and is_instance_valid(n))


## A car taken from the kerb isn't there again when the player comes back to that street, and other parked cars are.
func comeback() -> void:
	await _free_roam()
	Game.quiet = true
	var tr: Traffic = main.session.traffic
	p.place(Vector3(-20, 0.3, 36), 0.0)
	await secs(4.0)
	var spots := []
	for k: Vector2i in tr.parked:
		for i: int in tr.parked[k]:
			var v: Variant = tr.parked[k][i]
			if is_instance_valid(v) and v.global_position.distance_to(p.global_position) < 90.0:
				spots.append([k, i, v.kind, v.global_position, v])
	var took: Array = spots.slice(0, 3)
	var rest: Array = spots.slice(3, 9)
	print("  %d parked near, taking %s" % [spots.size(), took.map(func(q: Array) -> String: return q[2])])
	for q: Array in took:
		q[4].stolen = true
	await secs(1.5)
	for q: Array in took:
		tr.remove(q[4])
	for go in 2:
		p.place(Vector3(-20 + (700 if go == 0 else 230), 0.3, 36), 0.0)
		await secs(4.0)
		p.place(Vector3(-20, 0.3, 36), 0.0)
		await secs(6.0)
		var at := func(q: Array) -> Variant: return tr.parked.get(q[0], {}).get(q[1])
		check("the three places are empty", took.all(func(q: Array) -> bool: return not is_instance_valid(at.call(q))))
		check("the others are back", rest.filter(func(q: Array) -> bool: return is_instance_valid(at.call(q)) and at.call(q).kind == q[2]).size() >= rest.size() - 1)
	for key: Array in tr.taken: # a quarter of an hour later
		tr.taken[key].at -= 1000.0
	p.place(Vector3(680, 0.3, 36), 0.0)
	await secs(4.0)
	p.place(Vector3(-20, 0.3, 36), 0.0)
	await secs(6.0)
	var now: Array = took.map(func(q: Array) -> String: return tr.parked[q[0]][q[1]].kind if is_instance_valid(tr.parked.get(q[0], {}).get(q[1])) else "-")
	print("  later there: %s" % [now])
	check("somebody else parks there later", now.any(func(k: String) -> bool: return k != "-"))


## Buses and garbage trucks on the hook: hooked up standing, driven off with, and snatched out of traffic.
func towheavy() -> void:
	await _free_roam()
	Game.quiet = true
	Save.truck = {"snatch": 1}
	var tr: Traffic = main.session.traffic
	tr.set_process(false)
	for v in tr.cars.duplicate():
		if v.ai:
			tr.remove(v)
	var t := tr.tow
	for q: Array in [["garbage", false], ["citybus", false], ["bus", false], ["freight", false], ["garbage", true], ["citybus", true]]:
		if Settings.user_args.has("only") and not str(Settings.user_args.only) == "%s_%s" % [q[0], q[1]]:
			continue
		await _get_in(t)
		_jump(t, Vector3(-60, 0, City.street_z(38.0) + 1.8), Vector3.RIGHT)
		await secs(0.5)
		var back: float = t.d.length * 0.5 + float(Mat.car_data[q[0]].length) * 0.5 if Mat.car_data.has(q[0]) else 9.0
		var v := tr.spawn(q[0], Transform3D(t.global_basis, t.global_position + t.global_basis.z * (back + 2.6)), Color(0.10, 0.12, 0.05), {"age": 0.3})
		await secs(0.3)
		if q[1]: # both under way
			v.linear_velocity = -t.global_basis.z * 9.0
			t.linear_velocity = -t.global_basis.z * 9.0
			v.coast()
			Input.action_press("gas")
			await secs(0.35)
		else:
			_jump(t, t.global_position, Vector3.RIGHT)
			await secs(0.5)
		var said := p.prompt
		await tap("shove")
		var clock := 0.0
		while clock < 14.0 and t.hitch.state != TowHitch.S.HELD:
			await secs(0.25)
			clock += 0.25
		var name_ := "%s %s" % [q[0], "snatched" if q[1] else "hooked"]
		check("%s: '%s', held after %.1f s" % [name_, said, clock], t.hitch.load == v and t.hitch.state == TowHitch.S.HELD)
		Input.action_press("gas")
		await secs(5.0)
		Input.action_release("gas")
		var gap := (v.global_transform * Vector3(0, 0, t.hitch.end * v.d.length * 0.5)).distance_to(t.global_transform * Vector3(0, 0, t.d.length * 0.5))
		check("%s: follows at %.0f km/h, %.2f m behind" % [name_, t.speed * 3.6, gap], t.speed > 8.0 and gap < 1.6 and v.global_basis.y.y > 0.98)
		await snap("%s_%s" % [q[0], q[1]])
		await _halt()
		t.hitch.release()
		await secs(0.3)
		tr.remove(v)
		await secs(1.4)


## Every place for a body in every kind of car: nothing may reach through the walls.
func inside() -> void:
	await _free_roam()
	Game.quiet = true
	var n: Npc = main.session.crowd.npcs[0]
	var sk := n.human.sk
	var worst := {}
	for k: String in Mat.car_data:
		if not CarSpecs.ALL.has(k):
			continue
		var v := Vehicle.new()
		v.d = Mat.car_data[k]
		var list: Array = []
		if v.d.has("bed"):
			list.append("bed")
		elif v.d.has("hold"):
			list.append("back")
		if v.d.has("bench"):
			list.append("seat")
		if v.d.parts.any(func(q: Dictionary) -> bool: return q.name == "door_f"):
			list.append("front")
		for w: String in list:
			var room := Haul.room_of(v, w)
			var was := 0.0
			var now := 0.0
			var no := 0
			for e: Dictionary in Haul.places(v, w):
				var pose := Haul.pose_at(n, e, no)
				was = maxf(was, Limp.outside(sk, pose, room))
				var out := Limp.outside(sk, Limp.fit(sk, pose, room), room)
				now = maxf(now, out)
				no += 1
			print("  %s %s: %d places, out by %.2f before, %.2f m now" % [k, w, no, was, now])
			check("%s %s keeps people in" % [k, w], now < 0.10)
		v.free()


## Throws somebody at a wall of people, into a truck bed, at a car, and just down the street.
func throwing() -> void:
	await _free_roam()
	Game.quiet = true
	var tr: Traffic = main.session.traffic
	tr.set_process(false)
	for v in tr.cars.duplicate():
		if v != tr.tow:
			tr.remove(v)
	var crowd: Crowd = main.session.crowd
	var z := City.street_z(38.0)
	for what: String in ["street", "bed", "car", "person"]:
		var n: Npc = null
		for o in crowd.npcs:
			if is_instance_valid(o) and o.role == "ped" and o.state != Npc.S.DOWN and not o.keep:
				n = o
				n.keep = true
				break
		p.place(Vector3(-40, 0.1, z), 0.0)
		face(Vector3(-20, 1.6, z))
		await secs(0.3)
		n.global_position = Vector3(-39, 0.1, z)
		n.take_hit(500.0, p.global_position, false, true)
		await secs(1.4)
		p.haul.pick(n)
		var v: Vehicle = null
		var o: Npc = null
		if what in ["bed", "car"]:
			v = tr.spawn("pickup" if what == "bed" else "sedan", Transform3D(Basis(Vector3.UP, -PI * 0.5) if what == "bed" else Basis.IDENTITY, Vector3(-35.2 if what == "bed" else -35.5, 0.06, z)), Color(0.02, 0.05, 0.12), {"age": 0.2})
		if what == "person":
			for q in crowd.npcs:
				if is_instance_valid(q) and q != n and q.role == "ped" and q.state != Npc.S.DOWN and not q.keep:
					o = q
					o.keep = true
					break
			o.global_position = Vector3(-37.2, 0.1, z)
			o.state = Npc.S.WAIT
			o.timer = 9.0
		await secs(1.0)
		if o:
			o.global_position = Vector3(-37.2, 0.1, z)
		face(Vector3(-20, 3.4 if what != "person" else 1.6, z))
		await secs(0.2)
		var said := p.prompt
		await tap("punch")
		await secs(0.55)
		await snap(what)
		await secs(1.8)
		var gone := n.lying_at().distance_to(Vector3(-40, 0, z))
		print("  %s: '%s', lies %.1f m off, in %s %s" % [what, said, gone, n.lies_in, n.lies_at])
		check("%s: out of his hands" % what, p.haul.who == null)
		match what:
			"street": check("street: flew", gone > 3.0)
			"bed": check("bed: landed in it", n.lies_in == v and n.lies_at == "bed")
			"car": check("car: hit it", v.visual.dents.any(func(d: Vector4) -> bool: return d != Vector4.ZERO) or not v.visual.blows.is_empty())
			"person": check("person: knocked over", o.hp < 45.0 or o.state in [Npc.S.DOWN, Npc.S.STUN, Npc.S.FLEE])
		if v:
			n.lies_in = null
			n.human.release(Vector3.ZERO)
			tr.remove(v)
		await secs(0.5)


## What people say in two minutes on one corner: no line twice, and hardly a word about the truck.
func gossip() -> void:
	await _free_roam()
	Save.known = 1.0
	var said: Array = []
	Game.subtitle.connect(func(_w: String, t: String, _s: float) -> void: said.append(t))
	Engine.time_scale = 3.0
	for i in 24:
		var near: Array = main.session.crowd.npcs.filter(func(o: Variant) -> bool: return is_instance_valid(o) and o.role == "ped" and o.state == Npc.S.WALK)
		if not near.is_empty():
			var o: Npc = near.pick_random()
			p.place(o.global_position + Vector3(2.5, 0.1, 0), 0.0)
		await secs(3.0)
	Engine.time_scale = 1.0
	said = said.filter(func(t: String) -> bool: return t != "")
	var about := said.filter(func(t: String) -> bool: return t in Npc.LINES.truck or t in Npc.LINES.callin)
	var once := {}
	for t: String in said:
		once[t] = true
	print("  %s" % [said])
	check("%d lines, %d different, %d about the truck" % [said.size(), once.size(), about.size()], said.size() >= 4 and once.size() >= said.size() - 2 and about.size() <= 1)


## The new and mended things from close by: doors with their lettering, trunks, the garbage truck, and people lying in cars.
func closeup() -> void:
	await _free_roam()
	main.hud.hide()
	Game.quiet = true
	var tr: Traffic = main.session.traffic
	tr.set_process(false)
	for v in tr.cars.duplicate():
		if v != tr.tow:
			tr.remove(v)
	var eye := Camera3D.new()
	main.add_child(eye)
	eye.fov = 50
	var lamp := OmniLight3D.new()
	lamp.light_energy = 12.0 if Settings.user_args.has("few") else 3.0
	lamp.omni_range = 18.0
	eye.add_child(lamp)
	Save.truck = {"armor": 3, "ram": 2}
	Garage.fit(tr.tow)
	var at := Vector3(-20, 0.06, 38)
	p.place(at + Vector3(-9, 0, 0), 0.0)
	var no := 0
	for q: Array in [["tow", ["door_f"], Vector3(4.2, 1.7, -4.6), ""], ["garbage", [], Vector3(-4.8, 2.2, -5.6), ""], ["garbage", [], Vector3(1.5, 2.4, 8.6), ""]] if Settings.user_args.has("few") else [["tow", ["door_f"], Vector3(4.2, 1.9, 0.6), ""], ["sedan", ["trunk", "door_f", "door_r"], Vector3(3.6, 1.9, 5.2), "back"], ["garbage", [], Vector3(4.4, 2.6, 7.2), ""], ["sedan", ["door_r"], Vector3(2.8, 1.5, 1.2), "seat"], ["pickup", [], Vector3(2.6, 2.4, 4.6), "bed"], ["van", ["back_l", "back_r"], Vector3(1.0, 1.9, 5.4), "back"], ["sports", ["door_f"], Vector3(3.0, 1.5, -1.6), "front"], ["euro", [], Vector3(4.0, 1.4, 0.2), "seat"]]:
		var v: Vehicle = tr.tow if q[0] == "tow" else tr.spawn(q[0], Transform3D(Basis.IDENTITY, at), Color(0.10, 0.012, 0.012), {"age": 0.1})
		_jump(v, at, Vector3.FORWARD)
		for part: String in q[1]:
			v.visual.doors().swing(part, true)
		var laid: Array = []
		if q[3] != "":
			for i in Haul.places(v, q[3]).size():
				var n: Npc = main.session.crowd.spawn_at([["denim", {}], ["coat", {}], ["woman2", {}], ["jacket", {}]][i % 4], "ped", at + Vector3(3, 0.1, -4))
				n.keep = true
				await secs(0.1)
				n._knock_out(Vector3(0.6, 0.5, 0), Vector3.ZERO, "Pelvis")
				await secs(0.1)
				p.haul._lay(n, {"node": v, "where": q[3]}, i)
				laid.append(n)
		await secs(1.2)
		eye.look_at_from_position(v.to_global(q[2]), v.to_global(Vector3(0, 0.9, 1.4 if q[2].z > 2.0 else -1.0 if q[2].z < -2.0 else 0.0)))
		eye.make_current()
		await secs(0.3)
		await snap("%d_%s" % [no, q[0]])
		no += 1
		for n in laid:
			main.session.crowd.npcs.erase(n)
			n.queue_free()
		if v != tr.tow:
			tr.remove(v)
		else:
			_jump(v, at + Vector3(40, 0, 0), Vector3.FORWARD)
		await secs(0.2)


## Cars parked by hand in the yard: after loading each stands where it was left, two loads in a row, and none of them touch.
func parked() -> void:
	assert(Settings.user_args.has("savefile"))
	Save.garage = []
	Save.yard = []
	var q := func(kind: String, x: float, z: float, yaw: float) -> Dictionary: return {"kind": kind, "color": Color(0.2, 0.05, 0.03), "at": Vector3(x, 0.03, z), "yaw": yaw, "hp": 80.0, "opts": {"age": 0.4}}
	Save.yard = [q.call("sedan", 9.0, -20.0, 0.0), q.call("muscle", 11.1, -20.0, 0.0), q.call("suv", 13.4, -20.2, 0.05), q.call("van", 18.0, -17.0, 0.12), q.call("coupe", 23.0, -14.0, 1.2), q.call("wagon", 23.4, -14.3, 1.2)]
	var want := Save.yard.map(func(e: Dictionary) -> Vector3: return e.at)
	for go in 3:
		await _free_roam()
		Game.quiet = true
		p.place(Vector3(18, 0.1, -40), 0.0)
		await secs(3.0)
		var tr: Traffic = main.session.traffic
		var cars := tr.cars.filter(func(v: Vehicle) -> bool: return v.has_meta("yard"))
		check("load %d: all six there (%d)" % [go, cars.size()], cars.size() == 6)
		var moved := []
		for i in Save.yard.size():
			var e: Dictionary = Save.yard[i]
			if e.at.distance_to(want[i]) > 0.25:
				moved.append("%s %.1f m" % [e.kind, e.at.distance_to(want[i])])
		check("load %d: moved %s" % [go, moved], moved.size() == (0 if go > 0 else 1))
		cars.append(tr.tow)
		var bad := []
		for i in cars.size():
			for j in i:
				var a: Vehicle = cars[i]
				var b: Vehicle = cars[j]
				if Garage.touch(a.global_position, a.global_rotation.y, Garage.half_of(a.kind) - Vector2(0.08, 0.08), b.global_position, b.global_rotation.y, Garage.half_of(b.kind) - Vector2(0.08, 0.08)):
					bad.append([a.kind, b.kind])
			if cars[i].global_basis.y.y < 0.99 or cars[i].hp < 79.0:
				bad.append(cars[i].kind + " tilted or hurt")
		check("load %d: none touch %s" % [go, bad], bad.is_empty())
		want = Save.yard.map(func(e: Dictionary) -> Vector3: return e.at)
	print("  tow truck at ", main.session.traffic.tow.global_position.snappedf(0.1))


## Prints what a night can use in some blocks: shopfronts, dumpsters, and the free places in the yard.
func facts() -> void:
	await _free_roam()
	var g: Garage = main.session.mission.garage
	for k: String in ["sedan", "luxury"]:
		var v: Vehicle = main.session.traffic.spawn(k, Transform3D(Basis.IDENTITY, Vector3(18, 0.1, -48)), Color.RED, {})
		await secs(0.2)
	for i in 6:
		print("  bay ", i, " ", Garage.bay(i))
	for q: String in str(Settings.user_args.get("cells", "0;0")).split("_"):
		var k := Vector2i(int(q.split(";")[0]), int(q.split(";")[1]))
		p.place(City.cell_pos(k) + Vector3(0, 0.3, 36), 0.0)
		await secs(0.3)
		for f: Dictionary in Crimes.fronts(k):
			print("  front %s x %.1f z %.1f w %.1f %s '%s'" % [k, f.at.x - k.x * City.PX, f.at.z - k.y * City.PZ, f.w, f.type, f.sign])
		for d: Node3D in get_tree().get_nodes_in_group("dumpsters"):
			if City.cell_of(d.global_position) == k and d.is_visible_in_tree():
				print("  dumpster %s %s" % [k, (d.global_position - City.cell_pos(k)).snappedf(0.1)])
