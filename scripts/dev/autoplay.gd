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
		var l := v.to_local(goal)
		var ang := atan2(-l.x, -l.z)
		var want := lerpf(top, 5.0, clampf(absf(ang) * 1.4, 0.0, 1.0))
		if path.size() > 2 and absf((path[1] - path[0]).normalized().dot((path[0] - v.global_position).normalized())) < 0.7:
			want = minf(want, 8.0)
		if v.global_position.distance_to(at) < 14.0:
			want = minf(want, 5.0)
		stuck = stuck + 1.0 / 60.0 if absf(v.speed) < 0.7 else 0.0
		if stuck > 1.5:
			back = 1.5
			stuck = 0.0
		back -= 1.0 / 60.0
		var steer := clampf(ang * 2.0, -1.0, 1.0) * (-1.0 if back > 0.0 else 1.0)
		_axis("left", "right", steer)
		_axis("gas", "brake", -1.0 if back > 0.0 else clampf((want - v.speed) * 0.5, -1.0, 1.0))
		await get_tree().physics_frame
		t += 1.0 / 60.0
	release()
	return t < limit


func _axis(plus: String, minus: String, x: float) -> void:
	Input.action_press(plus, maxf(0.0, x))
	Input.action_press(minus, maxf(0.0, -x))


func release() -> void:
	for a: String in ["left", "right", "gas", "brake", "fwd", "back", "sprint", "handbrake", "interact", "block"]:
		Input.action_release(a)


func measure(on: bool, label := "") -> void:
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
		await drive_to(laps[i % laps.size()], 14.0, 19.0)
		if i == 1:
			p.cam.toggle_view()
			await secs(0.6)
		if i < 7:
			await snap("chase%d" % i)
			for u in main.session.police.units:
				if is_instance_valid(u):
					print("     unit at %.0f m, speed %.1f, hp %.0f, driver %s" % [u.global_position.distance_to(p.where()), u.speed, u.hp, u.driver != null])
		if i == 3:
			p.cam.toggle_view()
		i += 1
		Game.set_wanted(3)
		p.hp = 100.0
		if is_instance_valid(v):
			v.hp = maxf(v.hp, 60.0)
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
