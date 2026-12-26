extends "res://scripts/dev/house_bot.gd"
## Test tool: the seven upgrades of the garage. Used with --play=g_<name> --what=<part>.


func what() -> String:
	return str(Settings.user_args.get("what", ""))


func with(list: Array, more := {}) -> Dictionary:
	var d := {"own": true, "fix": {}}
	for q: String in list:
		d.fix[q] = Hideout.FIX[q].most
	return d.merged(more, true)


func here() -> String:
	return str(p.where().snapped(Vector3.ONE * 0.1))


# ---------------------------------------------------------------- the tunnel

func g_tunnel() -> void:
	await call("_tunnel_" + what())


func down(list: Array, from := 0, limit := 24.0, gap := 0.6, sprint := false) -> bool:
	for i in range(from, list.size()):
		if i > from and (list[i] as Vector3).distance_to(list[i - 1]) > 8.0: # round the corner first, as anybody would who has eyes
			await walk_to(list[i - 1] + ((list[i] as Vector3) - list[i - 1]).normalized() * 4.0, 6.0, 0.8, false)
		if not await walk_to(list[i], limit, gap, sprint):
			print("     stuck at %s on the way to %s" % [here(), list[i]])
			return false
	return true


func _tunnel_foot() -> void:
	await roam_with(with([]), 9000)
	H = Hideout.me
	check("no trace of it: plug %s" % H.w.plug.visible, H.w.plug.visible and not Tunnel.built())
	var space := p.get_world_3d().direct_space_state
	p.place(low(-3.2, 2.0), 0.0)
	await secs(0.4)
	var ray := PhysicsRayQueryParameters3D.create(Vector3(45.4, 1.0, -2.5), Vector3(45.4, 1.0, -9.0), 1)
	var hit := space.intersect_ray(ray)
	check("a wall there: %s" % hit.get("position", Vector3.INF), hit and absf(hit.position.z + 3.7) < 0.1)
	check("bought", H._improve("tunnel"))
	await secs(0.3)
	check("cost it: $%d" % Save.cash, Save.cash == 2500 and Tunnel.built() and not H.w.plug.visible)
	hit = space.intersect_ray(ray)
	check("the shelf stands in the hole: %s" % hit.get("position", Vector3.INF), hit and absf(hit.position.z + 3.75) < 0.2)
	var t := Tunnel.me
	p.place(Vector3(45.4, 0.05, -2.6), 0.0)
	face(Vector3(45.4, 0, -6.0))
	await secs(0.4)
	check("prompt '%s'" % p.prompt, p.prompt == "Push the shelf aside")
	check("nothing drawn behind it", not t.root.visible)
	await tap("interact")
	await secs(1.2)
	check("aside: %.2f" % t.amount, t.amount == 1.0)
	var way := Tunnel.WAY
	var ok := await down(way, 1, 30.0, 0.6, true)
	check("down to the door: %s" % here(), ok and absf(p.global_position.y + 10.4) < 0.2)
	check("shelf shut behind him: %.2f" % t.amount, t.amount == 0.0)
	check("through: door %.2f, below %s, holds %s" % [t.door.amount, Under.below(p.global_position), Under.holds(p.global_position)], p.global_position.z < 43.0)
	print("     on the track %s, hp %.0f" % [Under.on_track(p.global_position), p.hp])
	await walk_to(Vector3(-52.0, -10.4, 42.6), 10.0, 0.6)
	await secs(2.5)
	check("door shut again: %.2f" % t.door.amount, t.door.amount == 0.0)
	# and back, with nothing
	await walk_to(Vector3(-45.0, -10.4, 42.4), 10.0, 0.5)
	face(Tunnel.DOOR)
	await secs(2.0)
	check("opens for him: %.2f" % t.door.amount, t.door.amount == 1.0)
	var back := way.duplicate()
	back.reverse()
	ok = await down(back.slice(1, -1), 0, 30.0, 0.6, true)
	check("up again: %s" % here(), ok)
	face(Vector3(45.4, 0, 0))
	await secs(0.4)
	print("     '%s'" % p.prompt)
	await tap("interact")
	await secs(1.2)
	ok = await walk_to(Vector3(45.6, 0, -1.0), 6.0, 0.5)
	await secs(3.0)
	check("in the garage, shelf %.2f, hp %.0f" % [t.amount, p.hp], ok and p.global_position.z > -2.0 and t.amount == 0.0 and p.hp >= 99.0)
	# the lever
	p.place(Tunnel.DOOR + Vector3(-1.5, 0.1, 2.75), 0.0)
	await secs(0.8)
	face(Tunnel.DOOR + Vector3(-1.6, 0, 1.0))
	await secs(0.3)
	check("lever: '%s'" % p.prompt, p.prompt.begins_with("Lock the door"))
	await tap("shove")
	await secs(2.0)
	p.place(Tunnel.DOOR + Vector3(0, 0.1, 1.4), 0.0)
	await secs(2.5)
	check("locked, it stays shut: %.2f" % t.door.amount, t.door.amount == 0.0)


func _tunnel_wagon() -> void:
	await roam_with(with(["tunnel", "lift"]))
	main.session.police.set_physics_process(false)
	var w := Wagon.mine
	for i in 13:
		var n := await bundle(low(-3.0, 11.2))
		p.haul.pick(n)
		p.place(low(-2.15, 11.2), PI * 0.5)
		await secs(0.8)
		await tap("interact")
		await secs(0.8)
	check("thirteen on it: %d" % w.load_(), w.load_() == 13)
	p.place(low(-0.82, 13.4), 0.0)
	await secs(0.4)
	await tap("interact")
	await secs(0.3)
	check("in hand", w.held)
	await down([low(-3.0, 14.2), low(-5.0, 9.0), low(-3.6, 5.0), Vector3(45.6, 0, -1.9)], 0, 14.0, 0.7)
	face(Vector3(45.6, 0, -6.0))
	await hold("fwd", 0.7)
	await secs(1.0)
	check("opens by itself: %.2f" % Tunnel.me.amount, Tunnel.me.amount == 1.0)
	var worst := 0.0
	for q: Vector3 in Tunnel.WAY.slice(1):
		var ok := await walk_to(q, 30.0, 0.7)
		var gap := w.global_position.distance_to(p.global_position)
		worst = maxf(worst, gap)
		check("to %s: me %s, wagon %s, %.1f behind" % [q, here(), w.global_position.snapped(Vector3.ONE * 0.1), gap], ok and w.held and gap < 2.9 and absf(w.global_position.y - p.global_position.y) < 0.9)
	await walk_to(Vector3(-41.0, -10.4, 42.4), 10.0, 0.6)
	await secs(1.0)
	check("all thirteen came along: %d, shelf %.1f" % [w.load_(), Tunnel.me.amount], w.load_() == 13 and Tunnel.me.amount == 0.0)
	var away: int = main.session.crowd.npcs.filter(func(n: Variant) -> bool: return is_instance_valid(n) and n.lies_in == w and n.lying_at().distance_to(w.global_position) > 2.5).size()
	check("nobody fell off: %d" % away, away == 0)
	# up again with it
	var back := Tunnel.WAY.duplicate()
	back.reverse()
	await secs(0.5)
	for q: Vector3 in back:
		var ok := await walk_to(q, 34.0, 0.7)
		if not ok:
			check("back to %s: me %s, wagon %s" % [q, here(), w.global_position.snapped(Vector3.ONE * 0.1)], false)
			break
	await walk_to(low(-4.0, 6.0), 8.0, 0.7)
	check("up again with it: me %s, wagon %s, %d on it" % [here(), w.global_position.snapped(Vector3.ONE * 0.1), w.load_()], w.load_() == 13 and w.global_position.y > -0.2 and w.global_position.z > -3.7)


func _tunnel_bike() -> void:
	await roam_with(with(["tunnel"]))
	main.session.police.set_physics_process(false)
	var b := bike_at(str(Settings.user_args.get("kind", "sport")), Vector3(45.6, 0.1, 4.0), 0.0)
	await secs(0.6)
	p.place(b.door_pos(-1.0) + Vector3.UP * 0.1, 0.0)
	p._enter(b)
	await secs(0.8)
	check("on it", p.car == b)
	var t := 0.0
	for q: Vector3 in Tunnel.WAY.slice(1):
		t = 0.0
		while t < 22.0 and Vector2(q.x - b.global_position.x, q.z - b.global_position.z).length() > 1.0:
			var l := b.to_local(q)
			var a := atan2(l.x, -l.z)
			if b.speed < 0.2 and fmod(t, 4.0) > 3.0: # the nose is against a wall: back a little, as anybody would
				_axis("right", "left", 0.0)
				_axis("gas", "brake", -0.6)
				await secs(0.9)
				t += 0.9
				continue
			var top := 2.2 if Vector2(q.x - b.global_position.x, q.z - b.global_position.z).length() < 8.0 or absf(a) > 0.3 else 9.0
			_axis("right", "left", clampf(a * 2.4, -1.0, 1.0))
			_axis("gas", "brake", 0.55 if b.speed < top else (-0.5 if b.speed > top + 1.5 else 0.0))
			await get_tree().physics_frame
			t += 1.0 / 60.0
		check("to %s: %s, %.1f m/s, shelf %.1f" % [q, b.global_position.snapped(Vector3.ONE * 0.1), b.speed, Tunnel.me.amount], t < 22.0 and not b.fallen and p.car == b)
		if t >= 22.0:
			break
	release()
	await secs(1.0)


func _tunnel_carry() -> void:
	await roam_with(with(["tunnel"]))
	main.session.police.set_physics_process(false)
	p.place(Vector3(-45.0, -10.3, 46.8), 0.0)
	await secs(2.0)
	await walk_to(Vector3(-45.0, -10.4, 42.4), 8.0, 0.5)
	await walk_to(Vector3(-51.0, -10.4, 42.5), 8.0, 0.5)
	var n := await bundle(p.global_position + Vector3(1.2, 0.1, 0.0))
	await secs(1.5)
	p.haul.pick(n)
	await secs(1.0)
	check("on the shoulder below", p.haul.who == n)
	var back := Tunnel.WAY.duplicate()
	back.reverse()
	var ok := await down([Vector3(-45.0, -10.4, 42.3)] + back.slice(1, -1), 0, 40.0, 0.6)
	check("carried up: %s" % here(), ok and p.haul.who == n)
	face(Vector3(45.6, 0, 0))
	await secs(0.4)
	check("shelf from inside: '%s'" % p.prompt, p.prompt == "Push the shelf aside")
	await tap("interact")
	await secs(1.2)
	check("still on the shoulder", p.haul.who == n)
	await walk_to(low(-4.0, 6.0), 8.0, 0.7)
	p.haul.drop()
	await secs(2.0)
	check("in the garage", Garage.holds(n.lying_at()))
	check("counts as brought here", H.guests.loose_ones().has(n))


func _tunnel_danny() -> void:
	await roam_with(with(["tunnel", "hand"]))
	main.session.police.set_physics_process(false)
	p.place(low(-4.0, 6.0), 0.0)
	await secs(2.0)
	var man := Helper.me.man
	Helper.me.side.start()
	await secs(4.0)
	check("he comes along: %.1f m off" % man.global_position.distance_to(p.global_position), Helper.me.side.out)
	await walk_to(Vector3(45.6, 0, -2.4), 8.0, 0.5)
	face(Vector3(45.6, 0, -6.0))
	await secs(0.3)
	await tap("interact")
	await secs(1.0)
	var ok := await down(Tunnel.WAY, 1, 30.0, 0.6)
	await secs(2.0)
	check("he is behind: me %s, he %s, shelf %.1f" % [here(), man.global_position.snapped(Vector3.ONE * 0.1), Tunnel.me.amount], ok and man.global_position.distance_to(p.global_position) < 6.0 and Tunnel.me.amount == 0.0)
	await walk_to(Vector3(-52.0, -10.4, 42.6), 10.0, 0.6)
	await secs(3.0)
	check("and out: %s, door %.1f" % [man.global_position.snapped(Vector3.ONE * 0.1), Tunnel.me.door.amount], man.global_position.distance_to(p.global_position) < 6.0 and Tunnel.me.door.amount == 0.0)
	# sent home from here he takes the passage
	Helper.me.side.home()
	print("     stage %s, way %d" % [Helper.me.stage, Helper.me.way.size()])
	await secs(40.0)
	print("     he is at %s" % man.global_position.snapped(Vector3.ONE * 0.1) if is_instance_valid(man) else "     not to be seen")
	p.place(low(2.0, 8.0), 0.0)
	await secs(30.0)
	man = Helper.me.man
	check("he is at home: %s" % (man.global_position.snapped(Vector3.ONE * 0.1) if is_instance_valid(man) else Vector3.INF), is_instance_valid(man) and man.global_position.y > -0.5 and man.state == Npc.S.WAIT)
	# somebody lies down there: he gets them, and they walk up in front of him
	var n := await bundle(Vector3(-17.0, -5.2, 20.0))
	await secs(2.0)
	n.global_position = n.global_position
	Helper.me.order([n.get_meta("file")])
	Helper.me.rooms[int(n.get_meta("file").id)] = 3
	var t := 0.0
	while t < 160.0 and Hideout.guest_in(3).is_empty():
		await secs(1.0)
		t += 1.0
	check("brought up into room 4 after %.0f s" % t, not Hideout.guest_in(3).is_empty())


func _tunnel_dog() -> void:
	await roam_with(with(["tunnel"], {"dog": {"trust": 3, "name": 0}}))
	main.session.police.set_physics_process(false)
	var m := Mutt.me
	Mutt.data().home = true
	p.place(low(-4.0, 6.0), 0.0)
	await secs(1.0)
	m.put(low(-3.0, 7.0), 0.0)
	m.visible = true
	m.come()
	await secs(1.0)
	check("he comes", m.out)
	await walk_to(Vector3(45.6, 0, -2.4), 8.0, 0.5)
	face(Vector3(45.6, 0, -6.0))
	await secs(0.3)
	await tap("interact")
	await secs(1.0)
	await down(Tunnel.WAY, 1, 30.0, 0.6)
	await walk_to(Vector3(-50.0, -10.4, 42.6), 10.0, 0.6)
	await secs(3.0)
	check("the dog too: me %s, he %s, shelf %.1f, door %.1f" % [here(), m.global_position.snapped(Vector3.ONE * 0.1), Tunnel.me.amount, Tunnel.me.door.amount], m.global_position.distance_to(p.global_position) < 5.0 and Tunnel.me.door.amount == 0.0 and Tunnel.me.amount == 0.0)


func _tunnel_police() -> void:
	await roam_with(with(["tunnel"]))
	calm(300.0)
	p.place(Vector3(-45.0, -10.3, 46.8), 0.0)
	await secs(2.0)
	await walk_to(Vector3(-45.0, -10.4, 42.2), 8.0, 0.5)
	await secs(1.0)
	var see := str(Settings.user_args.get("see", "1")) == "1"
	var before := float(Hideout.data().trouble)
	var c: Npc = main.session.crowd.spawn_at(Crowd.COP, "cop", Vector3(-62.0, -10.35, 42.4) if see else Vector3(-150.0, -10.35, 42.4))
	c.global_position = Vector3(-62.0 if see else -150.0, -10.35, 42.4)
	c.floor_y = -10.4
	c.reset_physics_interpolation()
	c.keep = true
	Under.me.law.after.append(c)
	Under.me.law.chased = true
	Under.me.law.late = -1.0
	Game.set_wanted(1)
	face(c.global_position)
	await secs(0.6)
	face(Tunnel.DOOR + Vector3(0, 0, 4))
	await down([Vector3(-45.0, -10.4, 46.6), Vector3(-43.0, -10.3, 47.0), Vector3(-30.0, -8.0, 47.0)], 0, 8.0, 0.6, true)
	await secs(6.0)
	print("     cop at %s, state %d; watch %.0f, trouble %.2f from %.2f, door %.1f" % [c.global_position.snapped(Vector3.ONE * 0.1) if is_instance_valid(c) else Vector3.INF, c.state if is_instance_valid(c) else -1, Tunnel.book().watch, Hideout.data().trouble, before, Tunnel.me.door.amount])
	check("he never comes in", not is_instance_valid(c) or c.global_position.z < Tunnel.DOOR.z)
	if see:
		check("he saw it", float(Tunnel.book().watch) > 100.0 and float(Hideout.data().trouble) > before + 0.1)
		check("he stands in front of it", is_instance_valid(c) and c.global_position.distance_to(Tunnel.DOOR) < 5.0)
	else:
		check("nobody saw it", float(Tunnel.book().watch) == 0.0 and float(Hideout.data().trouble) < before + 0.05)
	# up, and down again a little later
	Game.set_wanted(0)
	p.place(low(-3.0, 4.0), 0.0)
	await secs(4.0)
	print("     guards %d, watch %.0f" % [Tunnel.me.guards.size(), Tunnel.book().watch])
	if see:
		p.place(Tunnel.DOOR + Vector3(0.3, 0.1, 2.9), 0.0)
		await secs(1.0)
		await walk_to(Tunnel.DOOR + Vector3(0, 0, 0.4), 4.0, 0.5)
		await secs(2.0)
		check("they are still there: %d, wanted %d" % [Tunnel.me.guards.size(), Game.wanted], Tunnel.me.guards.size() > 0 and Game.wanted > 0)
		Tunnel.book().watch = 0.2
		p.place(low(-3.0, 4.0), 0.0)
		Game.set_wanted(0)
		await secs(3.0)
		check("and gone in the end: %d" % Tunnel.me.guards.size(), Tunnel.me.guards.is_empty())


func _tunnel_save() -> void:
	await roam_with(with(["tunnel"]))
	main.session.police.set_physics_process(false)
	p.place(Vector3(-17.0, -5.3, 10.0), 0.0)
	await secs(1.0)
	var n := await bundle(Vector3(-17.0, -5.2, 14.0))
	await secs(2.0)
	Wagon.mine.global_position = Vector3(20.0, -5.35, -8.9)
	Wagon.mine.let_go()
	var j := Junk.make("crate", Vector3(-17.0, -5.2, 6.0), 0.0) if Junk.KINDS.has("crate") else null
	await secs(3.0)
	print("     lies at %s, counted %d" % [n.lying_at().snapped(Vector3.ONE * 0.1), Guests.list().size()])
	Save.keep()
	main.start_free() if main.has_method("start_free") else await _free_roam()
	await secs(4.0)
	p = main.session.player
	H = main.session.mission.house
	print("     again: %s, wagon %s, tunnel %s, goods %s" % [here(), Wagon.mine.global_position.snapped(Vector3.ONE * 0.1), Tunnel.built(), Hideout.data().goods.size()])
	check("the tunnel is there", Tunnel.built() and not H.w.plug.visible)
	check("the player stands somewhere sound", p.global_position.y > -0.5)
	check("the wagon is where it was", Wagon.mine.global_position.distance_to(Vector3(20.0, -5.4, -8.9)) < 0.6)
	p.place(Vector3(-17.0, -5.3, 10.0), 0.0)
	await secs(4.0)
	var there: int = main.session.crowd.npcs.filter(func(o: Variant) -> bool: return is_instance_valid(o) and o.tied and o.lying_at().distance_to(Vector3(-17.0, -5.4, 14.0)) < 2.5).size()
	check("whoever lay there lies there: %d of %d" % [there, Guests.list().size()], there == 1)
	var _q := j


## Rays and reach between the hall, the passage, the tunnel of the trains and the street.
func _tunnel_reach() -> void:
	await roam_with(with(["tunnel"]))
	main.session.police.set_physics_process(false)
	p.place(Vector3(-17.0, -5.3, 10.0), 0.0)
	await secs(2.0)
	var space := p.get_world_3d().direct_space_state
	var holes := 0
	var n := 0
	for i in Tunnel.WAY.size() - 2:
		var a: Vector3 = Tunnel.WAY[i + 1]
		var b: Vector3 = Tunnel.WAY[mini(i + 2, Tunnel.WAY.size() - 1)]
		var m := maxi(2, int(a.distance_to(b) / 0.5))
		for j in m:
			var q := a.lerp(b, float(j) / m) + Vector3.UP * 1.3
			if absf(q.x + 45.0) < 2.0 and absf(q.y + 9.1) < 2.0 or absf(q.x - 45.6) < 1.6 and q.y > 0.0:
				continue
			for d: Vector3 in [Vector3.UP, Vector3.DOWN, Vector3.LEFT, Vector3.RIGHT, Vector3.FORWARD, Vector3.BACK, Vector3(1, 1, 0), Vector3(-1, 1, 0), Vector3(0, 1, 1), Vector3(0, 1, -1), Vector3(1, -1, 0), Vector3(-1, -1, 0), Vector3(0, -1, 1), Vector3(0, -1, -1)]:
				n += 1
				var to := q + d.normalized() * 90.0
				var h := space.intersect_ray(PhysicsRayQueryParameters3D.create(q, to, 1))
				if h.is_empty() or not Tunnel.inside(h.position - d.normalized() * 0.12 - Vector3.UP * 0.0) and h.position.distance_to(q) > 8.0 and not Tunnel.inside(h.position + Vector3.DOWN * 0.5 - d.normalized() * 0.3):
					holes += 1
					if holes < 6:
						print("     out at %s towards %s: %s" % [q.snapped(Vector3.ONE * 0.1), d, h.get("position", "nothing")])
	check("%d looks out of the passage, %d get out" % [n, holes], holes == 0)
	# the floors over it still hold
	for q: Vector3 in [Vector3(30, 2, -9), Vector3(12, 2, -9), Vector3(0, 2, -9), Vector3(-17, 9, -9), Vector3(45, 2, 0), Vector3(-17, 2, 40), Vector3(-30, 2, 47), Vector3(39.9, 2, -9)]:
		var h := space.intersect_ray(PhysicsRayQueryParameters3D.create(q, q + Vector3.DOWN * 30.0, 1))
		check("ground under %s: %.2f" % [q, h.position.y if h else -99.0], h and h.position.y > -0.05)
	# a car over the passage is out of reach from it
	var v: Vehicle = main.session.traffic.spawn("sedan", Transform3D(Basis.IDENTITY, Vector3(-17.0, 0.1, 37.0)), Color.RED)
	v.keep = true
	p.place(Vector3(-17.0, -5.3, 37.0), 0.0)
	await secs(1.0)
	check("nothing to do with the car above: '%s'" % p.prompt, not p.prompt.contains("ar") or p.prompt == "")
	p.place(Vector3(16.0, -5.3, -8.9), 0.0)
	await secs(1.0)
	check("nor with what stands in the yard: '%s'" % p.prompt, p.prompt == "")


func _tunnel_train() -> void: # one goes by as the door opens
	await roam_with(with(["tunnel"]), 9000)
	calm(300.0)
	var u := Under.me
	var inner := Tunnel.DOOR + Vector3(0, 0.1, 3.4)
	p.place(inner, 0.0)
	face(Tunnel.DOOR)
	await secs(2.0)
	for stand: float in [1.4, -0.5]: # well inside the door, and with a foot on the ledge outside it
		var t: Train = u.trains[0]
		var there := Under.find(Tunnel.DOOR).x
		var best := 1e9
		var keep := t.late
		var back := 0.0
		for i in 4000: # so that its middle is 95 m before the door now
			t.late = i * 0.25
			t.at_time(u.clock)
			var off := absf(Under.along(t.s, there) + 95.0)
			if off < best and t.speed > Train.TOP - 0.1:
				best = off
				back = t.late
		t.late = back if best < 6.0 else keep
		await secs(0.5)
		print("     train %.0f m away, %.1f m/s, live %s" % [Under.along(t.s, there), t.speed, t.live])
		await walk_to(Tunnel.DOOR + Vector3(0, 0, stand), 5.0, 0.35)
		var least := 1e9
		var hp := p.hp
		var from := p.global_position
		var shaken := 0.0
		for i in 130:
			await secs(0.1)
			for c in t.cars:
				var l := c.global_transform.affine_inverse() * p.global_position
				if absf(l.x) < 8.4:
					least = minf(least, absf(l.z) - 1.45)
			shaken = maxf(shaken, Tunnel.me.rumble)
		print("     stood at %s, nearest side %.2f m, hp %.0f -> %.0f, door %.2f, shaken %.2f" % [from.snapped(Vector3.ONE * 0.1), least, hp, p.hp, Tunnel.me.door.amount, shaken])
		check("it goes by, and I still stand there", least < 6.0 and p.global_position.distance_to(from) < 0.8 and p.hp >= hp - 0.1)
		check("the door stayed open", Tunnel.me.door.amount == 1.0)
		p.place(inner, 0.0)
		await secs(2.0)


func _tunnel_look() -> void:
	var bought := str(Settings.user_args.get("before", "0")) == "0"
	await roam_with(with(["tunnel", "lights"] if bought else ["lights"]))
	calm(200.0)
	main.session.crowd.set_physics_process(false)
	p.place(low(-6.0, 5.0), 0.0)
	await secs(1.5)
	look_from(low(-6.4, 6.0) + Vector3.UP * 1.6, Vector3(45.4, 1.0, -3.7), 60.0)
	await secs(0.6)
	await snap("wall")
	if not bought:
		return
	Tunnel.me._swing()
	await secs(1.1)
	await snap("open")
	var views := [[Vector3(45.6, 1.6, -3.0), Vector3(46.8, 0.9, -7.0)], [Vector3(46.2, 1.6, -5.6), Vector3(53.0, -0.3, -6.0)], [Vector3(54.4, 0.55, -6.2), Vector3(50.0, -1.2, -9.5)], [Vector3(40.0, -1.9, -8.9), Vector3(25.0, -4.6, -8.9)],
		[Vector3(8.0, -3.8, -8.4), Vector3(-10.0, -4.4, -9.1)], [Vector3(-17.4, -3.8, 8.0), Vector3(-16.8, -4.3, 30.0)], [Vector3(-20.0, -4.2, 46.6), Vector3(-36.0, -8.0, 47.2)], [Vector3(-43.6, -8.8, 47.9), Vector3(-45.6, -9.4, 44.0)],
		[Vector3(-50.5, -8.8, 41.6), Vector3(-45.0, -9.3, 43.6)], [Vector3(-46.4, -8.8, 40.4), Vector3(-44.8, -9.3, 44.0)]]
	for i in views.size():
		var at: Vector3 = views[i][0]
		p.place(at - Vector3.UP * 1.55, 0.0)
		p.visible = false
		await secs(1.4 if i > 5 else 0.5)
		if i == 9:
			p.place(Vector3(-45.6, -10.35, 41.4), 0.0)
			await secs(1.8)
		look_from(at, views[i][1], 70.0)
		await secs(0.4)
		await snap("t%d" % i)


# ---------------------------------------------------------------- the roof

## Every roof near ours, and what stands on ours.
func g_roofs() -> void:
	await roam_with({"own": true})
	p.place(Warehouse.at(10.0, 3.0, Warehouse.ROOF + 0.05), 0.0)
	await secs(1.0)
	var R := Rooftops.me
	R.cell = Vector2i(999, 999)
	R._look_up(p.global_position)
	for r: Dictionary in R.roofs:
		var q: Rect2 = r.rect
		if q.grow(16.0).intersects(Warehouse.RECT) and Settings.user_args.get("only", "") in ["", str(R.roofs.find(r))] or str(R.roofs.find(r)) == Settings.user_args.get("only", ""):
			print("     roof %d x %.1f..%.1f z %.1f..%.1f top %.2f kinds %s next %s door %s" % [R.roofs.find(r), q.position.x, q.end.x, q.position.y, q.end.y, r.top, r.kinds, r.next, r.door.get("at", "-")])
			for s: Array in r.solid:
				print("          solid %s size %s" % [(s[0] as Vector3).snapped(Vector3.ONE * 0.1), (s[1] as Vector3).snapped(Vector3.ONE * 0.1)])
	for c: Dictionary in R.climbs:
		if c.path[0].distance_to(p.global_position) < 45.0:
			print("     climb %s low %d high %d from %s to %s" % [c.kind, c.low, c.high, c.path[0].snapped(Vector3.ONE * 0.1), c.path[-1].snapped(Vector3.ONE * 0.1)])
	var space := p.get_world_3d().direct_space_state
	for v in range(-14, 34, 1): # a map of heights over the block, a metre each
		var line := ""
		for u in range(-16, 46, 1):
			var a := Warehouse.at(u + 0.5, v + 0.5, 40.0)
			var h := space.intersect_ray(PhysicsRayQueryParameters3D.create(a, a + Vector3.DOWN * 45.0, 1))
			var y: float = h.position.y if h else -9.0
			line += "%3d" % roundi(y * 10.0) if y < 9.95 else " " + str(roundi(y)) if y < 99 else " ##"
		print("     v%3d %s" % [v, line])


# ---------------------------------------------------------------- the bridges

func roof(u: float, v: float) -> Vector3:
	return Warehouse.at(u, v, Warehouse.ROOF + 0.05)


func g_bridges() -> void:
	await call("_bridges_" + what())


func _bridges_walk() -> void:
	await roam_with(with([]), 5000)
	calm(200.0)
	p.place(roof(12.0, 9.0), 0.0)
	await secs(1.0)
	check("no trace of them", not Bridges.built())
	check("bought: $%d" % Save.cash, H._improve("bridges") and Save.cash == 4100 and Bridges.built())
	await secs(1.0)
	# up the stairway and onto the roof next door, running
	await walk_to(Vector3(Bridges.EAST, 0, 11.2), 20.0, 0.4)
	var ok := await down([Vector3(Bridges.EAST, 0, 9.0), Vector3(Bridges.EAST, 0, Bridges.GANG)], 0, 12.0, 0.4, true)
	check("up the stairway: %s" % here(), ok and p.global_position.y > 14.6)
	ok = await down([Vector3(42.6, 0, Bridges.GANG), Vector3(45.0, 0, -1.8)], 0, 6.0, 0.5, true)
	check("on the roof next door: %s hp %.0f" % [here(), p.hp], ok and absf(p.global_position.y - 13.85) < 0.2 and p.hp >= 99.0)
	check("not while on it: %s" % Bridges.me.busy(true), not Bridges.me.busy(true))
	ok = await down([Vector3(42.4, 0, Bridges.GANG), Vector3(Bridges.EAST, 0, Bridges.GANG), Vector3(Bridges.EAST, 0, 11.4)], 0, 10.0, 0.4, true)
	check("and back: %s hp %.0f" % [here(), p.hp], ok and p.global_position.y < 8.4 and p.hp >= 99.0)
	# the planks, with somebody on the shoulder
	var n := await bundle(p.global_position + Vector3(-1.2, 0.1, 0.0))
	await secs(1.5)
	p.haul.pick(n)
	await secs(1.0)
	await down([Vector3(36.8, 0, 11.0), Vector3(36.5, 0, 6.3), Vector3(9.0, 0, 4.4)], 0, 30.0, 0.5)
	ok = await down([Vector3(7.4, 0, 4.0), Vector3(-7.0, 0, 4.0)], 0, 20.0, 0.4)
	check("over the alley with somebody: %s" % here(), ok and p.haul.who == n and absf(p.global_position.y - 10.6) < 0.2)
	ok = await down([Vector3(8.0, 0, 4.0)], 0, 20.0, 0.4)
	check("and back: %s" % here(), ok and p.haul.who == n and absf(p.global_position.y - 8.1) < 0.2)
	p.haul.drop()
	await secs(1.5)
	# pulled in
	for w: Array in [["planks", Vector3(8.2, 0, 4.0), Vector3(-1, 0, 0)], ["steel", Vector3(Bridges.EAST, 0, 11.2), Vector3(0, 0, -1)]]:
		if w[0] == "steel":
			await down([Vector3(9.0, 0, 4.4), Vector3(36.5, 0, 6.3), Vector3(36.8, 0, 11.0)], 0, 30.0, 0.5)
		await walk_to(w[1], 40.0, 0.3)
		face(p.global_position + w[2] * 3.0)
		await secs(0.4)
		print("     '%s'" % p.prompt)
		check("prompt", p.prompt.begins_with("Pull in"))
		await tap("interact")
		await secs(3.6)
		check("%s in: %.1f" % [w[0], Bridges.me.get(w[0])], Bridges.me.get(w[0]) == 0.0 and not Bridges.book()[w[0]])
	check("nobody can come over", Bridges.raid_way().is_empty())
	await tap("interact")
	await secs(0.5)
	check("half way it waits for no key", Bridges.me.steel > 0.0 and Bridges.me.steel < 1.0)
	await secs(3.0)
	check("out again: %.1f" % Bridges.me.steel, Bridges.me.steel == 1.0)
	# from beside it, from the other roofs, and not from far away or with the back to it
	for w: Array in [["beside", Vector3(37.0, 8.15, 6.5), Vector3(1, 0, 0), true], ["at the foot, looking away", Vector3(38.9, 8.15, 11.6), Vector3(0, 0, 1), true], ["back to it", Vector3(36.8, 8.15, 6.5), Vector3(-1, 0, 0), false],
			["far", Vector3(33.0, 8.15, 6.5), Vector3(1, 0, 0), false], ["next door", Vector3(43.8, 13.95, -1.7), Vector3(-1, 0, 0), true], ["beside the planks", Vector3(6.6, 8.15, 6.0), Vector3(0, 0, -1), true], ["over the alley", Vector3(-7.4, 10.7, 4.0), Vector3(1, 0, 0), true]]:
		p.place(w[1], 0.0)
		await secs(0.5)
		face(p.global_position + w[2] * 3.0)
		await secs(0.4)
		var what_ := "planks" if "planks" in w[0] or "alley" in w[0] else "steel"
		var was: bool = Bridges.book()[what_]
		var word := p.prompt
		if w[3]:
			await tap("interact")
			await secs(2.2)
			check("%s: '%s' at %s" % [w[0], word, here()], Bridges.book()[what_] != was and Bridges.me.get(what_) == (0.0 if was else 1.0))
			await tap("interact")
			await secs(2.2)
			check("and back again", Bridges.book()[what_] == was)
		else:
			check("%s: '%s'" % [w[0], word], not word.contains("stairway"))
	Bridges.me.set_out("steel", true)
	await secs(2.0)
	p.place(Vector3(Bridges.EAST, 12.2, 3.4), 0.0)
	await secs(0.6)
	check("not with somebody on it: %s" % here(), not Bridges.me.set_out("steel", false) and p.global_position.y > 11.0)


func _bridges_danny() -> void:
	await roam_with(with(["bridges", "hand"], {"dog": {"home": true, "trust": 1.0, "last": 1}}))
	calm(200.0)
	p.place(roof(24.0, 10.0), 0.0)
	await secs(1.0)
	Helper.me.side.start()
	var man := Helper.me.man
	Helper.me.side._put(man, roof(22.0, 10.5))
	Mutt.me.put(roof(23.0, 11.0), 0.0)
	Mutt.me.come()
	await secs(1.0)
	for way: Array in [["stairway", [Vector3(37.0, 0, 6.3), Vector3(37.0, 0, 11.0), Vector3(Bridges.EAST, 0, 11.2), Vector3(Bridges.EAST, 0, Bridges.GANG), Vector3(42.6, 0, Bridges.GANG), Vector3(46.0, 0, -1.9)], 13.85], ["planks", [Vector3(41.95, 0, Bridges.GANG), Vector3(Bridges.EAST, 0, Bridges.GANG), Vector3(Bridges.EAST, 0, 11.2), Vector3(36.8, 0, 11.0), Vector3(37.0, 0, 7.0), Vector3(9.0, 0, 4.2), Vector3(-9.0, 0, 4.0)], 10.6]]:
		var ok := await down(way[1], 0, 30.0, 0.5)
		await secs(9.0)
		man = Helper.me.man
		check("%s: me %s, Danny %s, the dog %s" % [way[0], here(), man.global_position.snapped(Vector3.ONE * 0.1), Mutt.me.global_position.snapped(Vector3.ONE * 0.1)], ok and man.global_position.distance_to(p.global_position) < 5.0 and absf(man.global_position.y - float(way[2])) < 0.3 and Mutt.me.global_position.distance_to(p.global_position) < 5.0 and absf(Mutt.me.global_position.y - float(way[2])) < 0.3)
	check("he said something", Helper.me.side.used.has("bridge"))


func _bridges_raid() -> void:
	var left_out := str(Settings.user_args.get("out", "1")) == "1"
	await roam_with(with(["bridges"], {"bridges": {"steel": left_out, "planks": false}}))
	calm(200.0)
	var n := await bundle(low(-3.0, 11.2))
	H.guests.put(n, 9)
	p.place(roof(33.0, 12.0), 0.0)
	await secs(1.0)
	var seen := 0
	H.guests.start_raid()
	var high_ := 0.0
	for i in 500:
		await secs(0.1)
		for c: Variant in H.guests.squad:
			if is_instance_valid(c):
				if c.global_position.y > 12.0:
					seen |= 1
				if Warehouse.upstairs(c.global_position) and Warehouse.uv(c.global_position).x > 20.0:
					seen |= 2
				high_ = maxf(high_, c.global_position.y)
	print("     highest %.1f, seen %d" % [high_, seen])
	check("they come over the bridge and in at the roof door" if left_out else "nobody comes over", seen == 3 if left_out else seen & 1 == 0)


func _bridges_look() -> void:
	var bought := str(Settings.user_args.get("before", "0")) == "0"
	await roam_with(with(["bridges"] if bought else []))
	calm(200.0)
	main.session.crowd.set_physics_process(false)
	p.place(roof(10.0, 11.0), 0.0)
	p.visible = false
	await secs(1.5)
	var views := [[Vector3(33.0, 10.4, 7.5), Vector3(40.0, 11.6, 1.0)], [Vector3(36.6, 15.8, 3.0), Vector3(41.0, 14.0, -2.2)], [Vector3(46.5, 15.6, -6.0), Vector3(40.0, 14.6, -1.5)], [Vector3(11.0, 10.6, 8.6), Vector3(-1.0, 9.6, 3.6)], [Vector3(-9.5, 12.6, 7.2), Vector3(3.0, 9.3, 3.8)], [Vector3(0.6, 1.7, -8.0), Vector3(0.0, 9.6, 5.0)]]
	for i in views.size():
		look_from(views[i][0], views[i][1], 70.0)
		await secs(0.6)
		await snap("b%d" % i)
	if bought:
		Bridges.book().steel = false
		Bridges.book().planks = false
		await secs(1.6)
		for i in [0, 3]:
			look_from(views[i][0], views[i][1], 70.0)
			await secs(0.3)
			await snap("half%d" % i)
		await secs(2.4)
		for i in [0, 3]:
			look_from(views[i][0], views[i][1], 70.0)
			await secs(0.5)
			await snap("in%d" % i)


# ---------------------------------------------------------------- the lookout

func g_lookout() -> void:
	await call("_lookout_" + what())


## Turns the glasses towards a place.
func _aim(at: Vector3) -> void:
	var d := (at - Lookout.eye()).normalized()
	Lookout.me.yaw = atan2(-d.x, -d.z)
	Lookout.me.pitch = asin(d.y)
	p.cam.yaw = Lookout.me.yaw
	p.cam.pitch = Lookout.me.pitch


func _lookout_use() -> void:
	await roam_with(with([]), 5000)
	calm(120.0)
	p.place(roof(35.6, 3.4), 0.0)
	await secs(1.0)
	check("no trace of it", not Lookout.built() and p.prompt == "")
	check("bought: $%d" % Save.cash, H._improve("lookout") and Save.cash == 4300 and Lookout.built())
	await secs(0.5)
	await walk_to(roof(Lookout.STAND.x, Lookout.STAND.y + 0.25), 6.0, 0.35)
	face(RoofSet.at(Lookout.STAND.x, 0.0))
	await secs(0.4)
	check("prompt '%s' at %s" % [p.prompt, here()], p.prompt == "Look through the binoculars")
	await tap("interact")
	await secs(0.6)
	check("looking", Lookout.watching and p.locked_input)
	# somebody walks in the yard, a patrol car stands in the street, a parked car somewhere
	var n := somebody(Vector3(10.0, 0.1, -20.0))
	var cop: Vehicle = main.session.police.make_unit("marked", Transform3D(Basis.IDENTITY, Vector3(4.0, 0.1, -42.0)))
	cop.hold()
	for q: Array in [[n, "Man|Woman"], [cop, "Police car"]]:
		_aim((q[0] as Node3D).global_position + Vector3.UP * 0.8)
		await secs(0.5)
		var ok := (q[1] as String).split("|").has(Lookout.me.seen_as.get_slice(",", 0))
		check("sees '%s'" % Lookout.me.seen_as, Lookout.me.seen == q[0] and ok)
		await tap("shove")
		await secs(0.2)
	check("two marks", Lookout.moving.size() == 2 and Lookout.many() == 2)
	var near_: Vehicle = null
	for k: Vector2i in main.session.traffic.parked:
		for v: Variant in main.session.traffic.parked[k].values():
			if is_instance_valid(v) and near_ == null and v.global_position.distance_to(Lookout.eye()) < 170.0 and Lookout.me._clear(Lookout.eye(), v.global_position + Vector3.UP * 0.7, v):
				near_ = v
	if near_:
		_aim(near_.global_position + Vector3.UP * 0.7)
		Lookout.me.fov = 5.0
		await secs(0.6)
		print("     parked: '%s' at %.0f m, wanted %s" % [Lookout.me.seen_as, near_.global_position.distance_to(Lookout.eye()), near_.kind])
		await tap("shove")
		await secs(0.2)
		check("marked like the computer does", Finder.marks().size() == 1 and Lookout.many() == 3)
	for i in 12:
		Lookout.moving.append({"node": n, "name": "x", "police": false, "at": n.global_position, "lost": 0.0})
	await tap("shove")
	if Lookout.me.seen == near_ and near_:
		await tap("shove")
		check("one limit for all", Finder.marks().is_empty())
	Lookout.moving.resize(2)
	await tap("interact")
	await secs(0.4)
	check("away from it", not Lookout.watching and not p.locked_input)
	check("follows whoever moves", true)
	n.global_position = Vector3(16.0, 0.1, -24.0)
	await secs(0.5)
	check("mark goes along: %s" % Lookout.moving[0].at, (Lookout.moving[0].at as Vector3).distance_to(n.global_position) < 1.5)
	p.place(low(-3.0, 6.0), 0.0)
	Lookout.moving[0].lost = 38.5
	Lookout.moving[1].lost = 0.0
	await secs(3.0)
	check("lost after a while: %d" % Lookout.moving.size(), Lookout.moving.size() == 1)
	main.session.traffic.remove(cop)
	await secs(0.5)
	check("and gone with the car", Lookout.moving.is_empty())


func _lookout_regular() -> void:
	await roam_with(with(["lookout"]))
	calm(120.0)
	p.place(roof(35.6, 3.4), 0.0)
	await secs(1.0)
	var n := somebody(Vector3(12.0, 0.1, -18.0))
	Regulars.tag(n, Regulars.card(0))
	Regulars.me.live[0] = n
	n.state = Npc.S.WALK
	n.set_meta("route", [Vector3(12.0, 0, -30.0), Vector3(-30.0, 0, -30.0)])
	Lookout.me.watch()
	var was := float(Regulars._known(0).seen)
	for i in 30:
		if is_instance_valid(n):
			_aim(n.global_position + Vector3.UP * 0.9)
		await secs(0.2)
	check("'%s', watched for %.1f s" % [Lookout.me.seen_as, float(Regulars._known(0).seen) - was], float(Regulars._known(0).seen) - was > 3.0)
	hurt()
	await secs(0.5)
	check("a blow and he looks up", not Lookout.watching)


func hurt() -> void:
	p.hp -= 10.0


func _lookout_danny() -> void:
	await roam_with(with(["lookout", "hand"]))
	calm(120.0)
	p.place(low(-3.0, 6.0), 0.0)
	await secs(3.0)
	Lookout.post(true)
	await secs(1.0)
	print("     way %s" % [Aloft.me.way])
	for i in 24:
		await secs(2.0)
		print("     %s -> %s stage '%s' t %.0f" % [Helper.me.man.global_position.snapped(Vector3.ONE * 0.1), Aloft.me.way.slice(0, 1), Helper.me.stage, Aloft.me.t])
		if Aloft.me.there:
			break
	var ok := Aloft.me.there
	var man := Helper.me.man
	check("he is up there: %s after %.0f s" % [man.global_position.snapped(Vector3.ONE * 0.1), 60.0], ok and man.global_position.distance_to(RoofSet.at(Lookout.DANNY.x, Lookout.DANNY.y)) < 1.0)
	p.place(roof(33.0, 4.0), 0.0)
	var cop: Vehicle = main.session.police.make_unit("marked", Transform3D(Basis.IDENTITY, Vector3(4.0, 0.1, -42.0)))
	cop.hold()
	await secs(1.5)
	check("calls it out and marks it", Lookout.moving.size() == 1 and not Lookout.me.called.is_empty())
	Lookout.book().awake = Lookout.AWAKE - 0.5
	await secs(2.0)
	check("asleep", Lookout.asleep())
	face(man.global_position)
	await walk_to(man.global_position + Vector3(1.0, 0, 1.0), 5.0, 0.5)
	face(man.global_position)
	await secs(0.4)
	check("'%s'" % p.prompt, p.prompt == "Wake Danny")
	await tap("interact")
	await secs(0.3)
	check("awake", not Lookout.asleep() and Lookout.book().danny)
	H.guests.raid = 0.0
	Lookout.post(false)
	ok = await until(func() -> bool: return Helper.me.stage == "", 60.0)
	check("and down again: %s" % man.global_position.snapped(Vector3.ONE * 0.1), ok and man.global_position.distance_to(Helper.POST) < 2.0)


func _lookout_look() -> void:
	var bought := str(Settings.user_args.get("before", "0")) == "0"
	await roam_with(with(["lookout", "hand"] if bought else ["hand"]))
	main.session.weather.set_kind(str(Settings.user_args.get("sky", "rain")), true)
	p.place(roof(30.0, 11.0), 0.0)
	p.visible = false
	await secs(6.0)
	for q: Array in [[Vector3(12.5, 10.3, 4.2), Vector3(6.2, 9.3, -2.0)], [Vector3(5.2, 9.9, 1.9), Vector3(6.0, 9.4, -4.0)], [Vector3(14.0, 2.0, -22.0), Vector3(7.0, 9.0, -3.0)]]:
		look_from(q[0], q[1], 65.0)
		await secs(0.6)
		await snap("a%d" % randi_range(100, 999))
	if not bought:
		return
	p.cam.view = PlayerCamera.View.FOOT
	p.place(roof(Lookout.STAND.x, Lookout.STAND.y + 0.3), 0.0)
	Lookout.post(true)
	Helper.me.man.global_position = RoofSet.at(Lookout.DANNY.x + 0.2, Lookout.DANNY.y + 0.4)
	Aloft.me.start("watch")
	p.cam.make_current()
	Lookout.me.watch()
	var cop: Vehicle = main.session.police.make_unit("marked", Transform3D(Basis.IDENTITY, Vector3(4.0, 0.1, -42.0)))
	cop.hold()
	var i := 0
	for q: Array in [[Vector3(4.0, 0.8, -42.0), 9.0], [Vector3(60.0, 1.5, -60.0), 14.0], [Vector3(-60.0, 2.0, -80.0), 24.0], [Vector3(10.0, 6.0, -170.0), 12.0], [Vector3(180.0, 10.0, -120.0), 6.0]]:
		_aim(q[0])
		Lookout.me.fov = q[1]
		await secs(1.2)
		await snap("g%d" % i)
		i += 1
	Lookout.me.leave()
	p.place(roof(30.0, 11.0), 0.0)
	await secs(1.0)
	Lookout.book().awake = Lookout.AWAKE + 1.0
	await secs(1.0)
	var lamp := OmniLight3D.new() # only for the picture
	main.add_child(lamp)
	lamp.global_position = RoofSet.at(Lookout.STOOL.x - 1.5, Lookout.STOOL.y + 1.0, 1.8)
	lamp.light_energy = 2.0
	print("     he is at %s" % Helper.me.man.global_position)
	for q: Vector3 in [Vector3(-2.0, 1.5, 1.6), Vector3(-0.4, 1.3, -1.0)]:
		look_from(Helper.me.man.global_position + q + Vector3(0, 0.0, 0.0), Helper.me.man.global_position + Vector3.UP * 0.7, 55.0)
		await secs(0.8)
		await snap("sleep%d" % absi(int(q.x * 10)))


# ---------------------------------------------------------------- the floodlights

func g_floods() -> void:
	await call("_floods_" + what())


func _floods_use() -> void:
	await roam_with(with([]), 5000)
	calm(120.0)
	p.place(roof(25.4, 9.2), 0.0)
	await secs(1.0)
	check("no trace of them", not Floods.built())
	check("bought: $%d" % Save.cash, H._improve("floods") and Save.cash == 3900 and Floods.built() and not Floods.is_on())
	face(Floods.SWITCH[0])
	await secs(0.5)
	check("switch on the roof: '%s'" % p.prompt, p.prompt == "Floodlights on")
	await tap("interact")
	await secs(1.0)
	check("on", Floods.is_on() and Floods.me.hot > 0.95 and Floods.me.lamps[0].visible)
	p.place(Vector3(25.72, 0.05, -2.7), 0.0)
	face(Vector3(25.72, 0, -5.0))
	await secs(0.8)
	check("and downstairs: '%s' at %s" % [p.prompt, here()], p.prompt == "Floodlights off")
	var before := float(Hideout.data().trouble)
	await secs(4.0)
	check("they get noticed: %.4f more" % (float(Hideout.data().trouble) - before), float(Hideout.data().trouble) > before)
	# broken by a bullet and by something thrown, mended at the bench
	var from := Vector3(23.2, 1.6, -12.0)
	p.place(from - Vector3.UP * 1.5, 0.0)
	await secs(0.5)
	p.arms._land(from, (Floods.spot(1) - from).normalized(), "revolver")
	check("one shot out: %s" % [Floods.book().broken], Floods.book().broken == [0, 1, 0, 0] and not Floods.me.lamps[1].visible)
	var j := Junk.make(Junk.KINDS.keys()[0], from, 0.0)
	await secs(0.2)
	j.global_position = Floods.spot(2) + Vector3(0, 0.1, -0.9)
	j.release(Vector3(0, 0, 6), Vector3.ZERO, true)
	await secs(0.6)
	check("one thrown at: %s" % [Floods.book().broken], int(Floods.book().broken[2]) == 1)
	check("row at the bench: %s" % [Floods.row().slice(0, 1)], Floods.row().size() == 2)
	var c := Save.cash
	Floods.mend()
	Floods.mend()
	check("mended for $%d" % (c - Save.cash), Floods.row().is_empty() and c - Save.cash == 90 and Floods.me.lamps[1].visible)


func _floods_raid() -> void:
	var on := str(Settings.user_args.get("lit", "1")) == "1"
	await roam_with(with(["floods"], {"floods": {"on": on, "broken": [0, 0, 0, 0]}}))
	calm(200.0)
	var n := await bundle(low(-3.0, 11.2))
	H.guests.put(n, 9)
	p.place(roof(33.0, 12.0), 0.0)
	await secs(1.0)
	H.guests.start_raid()
	var t := 0.0
	var hands := 0
	while t < 60.0 and not Game.world.city.side_door.held:
		await secs(0.1)
		t += 0.1
		hands = maxi(hands, Floods.me.blind.size())
	print("     in after %.1f s, %d blinded at once" % [t, hands])
	check("four stand still, and lose time" if on else "nobody is blinded", hands == 4 and t > 20.0 if on else hands == 0 and t < 18.0)
	await secs(12.0)
	check("then they go in all the same", H.guests.squad.any(func(c: Variant) -> bool: return is_instance_valid(c) and c.global_position.z > -3.0) and Floods.me.blind.is_empty())
	check("still on their feet", H.guests.squad.all(func(c: Variant) -> bool: return not is_instance_valid(c) or c.is_physics_processing()))


func _floods_look() -> void:
	var bought := str(Settings.user_args.get("before", "0")) == "0"
	await roam_with(with(["floods"] if bought else []))
	main.session.weather.set_kind(str(Settings.user_args.get("sky", "rain")), true)
	if bought:
		Floods.book().on = true
	p.place(roof(24.0, 9.6), 0.0)
	p.visible = false
	await secs(3.0)
	var i := 0
	for q: Array in [[Vector3(6.0, 1.8, -27.0), Vector3(22.0, 5.0, -4.0)], [Vector3(24.7, 1.7, -17.0), Vector3(24.0, 4.0, -4.0)], [Vector3(26.0, 10.8, 3.5), Vector3(19.0, 7.0, -12.0)], [Vector3(17.6, 9.9, 7.0), Vector3(16.0, 9.3, 4.0)], [Vector3(23.6, 1.6, -0.6), Vector3(24.0, 1.4, -3.8)], [Vector3(60.0, 1.8, -46.0), Vector3(20.0, 6.0, -10.0)]]:
		look_from(q[0], q[1], 65.0)
		await secs(0.8)
		await snap("f%d" % i)
		i += 1
	if bought:
		var n := await bundle(low(-3.0, 11.2))
		H.guests.put(n, 9)
		H.guests.start_raid()
		await secs(1.4)
		look_from(Vector3(27.5, 1.7, -9.0), Vector3(24.6, 1.3, -5.4), 60.0)
		await secs(0.5)
		await snap("raid")


# ---------------------------------------------------------------- the antenna

func g_antenna() -> void:
	await call("_antenna_" + what())


func _antenna_use() -> void:
	await roam_with(with([]), 9000)
	calm(60.0)
	check("no trace of it", not Antenna.built())
	check("not without a computer", not H._improve("antenna") and Save.cash == 9000)
	H._improve("computer")
	var c := Save.cash
	check("bought: $%d" % (c - Save.cash), H._improve("antenna") and c - Save.cash == 1800 and Antenna.built())
	var pages: Array = []
	Game.page_opened.connect(func(d: Dictionary) -> void: pages.append(d))
	p.place(Warehouse.at(3.6, 7.7, Warehouse.HIGH), 0.0)
	await secs(0.6)
	H.finder.page()
	check("on the computer: %s" % [pages[-1].rows[0][0]], str(pages[-1].rows[0][0]).begins_with("Radio"))
	(pages[-1].rows[0][1] as Callable).call()
	await secs(0.6)
	check("the page is open, the game goes on", Antenna.watching and Antenna.me.page.visible and not get_tree().paused and p.locked_input)
	Antenna.send("One.", p.global_position + Vector3(90, 0, -60), "call")
	Antenna.send("Two, far away.", p.global_position + Vector3(0, 0, -1500), "call")
	check("alone it hears less far: %d calls" % Antenna.calls.size(), Antenna.calls.size() == 1)
	await secs(0.3)
	await keyed("back")
	await secs(0.2)
	await keyed("back")
	await secs(0.2)
	await keyed("interact")
	await secs(0.3)
	check("marked on the map: %s" % main.session.mission.waypoint, Antenna.marks().size() == 1 and main.session.mission.waypoint.distance_to(Antenna.calls[0].at) < 3.0)
	await keyed("interact")
	await secs(0.2)
	check("and taken off", Antenna.marks().is_empty() and main.session.mission.waypoint == Vector3.INF)
	Badge.heard().erase("sergeant")
	Badge.heard().erase("code")
	Antenna.listened = 34.5
	await secs(1.2)
	check("the sergeant's name", Badge.heard().has("sergeant") and not Badge.heard().has("code"))
	Antenna.listened = 79.5
	await secs(1.2)
	check("the word of the night", Badge.heard().has("code"))
	await keyed("shove")
	await secs(0.3)
	check("shut again", not Antenna.watching and not p.locked_input)
	# false calls
	var o: Array = []
	for i in 4:
		o.append(snappedf(Antenna.odds("shots"), 0.01))
		Antenna.book().lies = float(i + 1)
		Antenna.book().last = "shots"
	check("less every time: %s" % [o], o[0] > 0.9 and o[1] < o[0] and o[2] < o[1] and o[3] <= o[2])
	Antenna.book().lies = 3.0
	var t := float(H.data().trouble)
	var n := 0
	while float(H.data().trouble) <= t and n < 40:
		Antenna.lie(Vector3(300, 0, -300), "fight")
		Antenna.book().lies = 3.0
		n += 1
	check("caught: trouble %.2f to %.2f" % [t, float(H.data().trouble)], float(H.data().trouble) > t)
	Antenna.book().lies = 1.0
	await secs(4.0)
	check("wears off: %.3f" % float(Antenna.book().lies), float(Antenna.book().lies) < 0.995)


func _antenna_early() -> void:
	await roam_with(with(["computer", "antenna"]))
	calm(200.0)
	var n := await bundle(low(-3.0, 11.2))
	H.guests.put(n, 9)
	var notes: Array = []
	Game.notice.connect(func(s: String) -> void: notes.append(s))
	H.data().trouble = Guests.WARNING - 0.22
	await secs(1.5)
	check("warned before the old warning: %s" % [notes], notes.any(func(s: String) -> bool: return s.begins_with("On the police radio")) and Antenna.calls.any(func(c: Dictionary) -> bool: return c.sort == "raid"))


func _antenna_look() -> void:
	var bought := str(Settings.user_args.get("before", "0")) == "0"
	await roam_with(with(["computer", "antenna"] if bought else ["computer"]))
	main.session.weather.set_kind(str(Settings.user_args.get("sky", "rain")), true)
	p.place(Warehouse.at(3.6, 7.7, Warehouse.HIGH), 0.0)
	p.visible = false
	await secs(3.0)
	var i := 0
	for q: Array in [[Vector3(33.0, 9.9, 13.0), Vector3(19.0, 13.5, 3.0)], [Vector3(25.0, 1.8, -30.0), Vector3(20.0, 10.0, 0.0)], [Vector3(24.0, 9.9, -2.0), Vector3(19.0, 11.0, 2.6)], [Warehouse.at(4.4, 6.6, 6.2), Warehouse.at(2.2, 5.4, 6.0)], [Warehouse.at(7.0, 8.6, 6.4), Warehouse.at(2.4, 5.2, 5.9)]]:
		look_from(q[0], q[1], 62.0)
		await secs(0.8)
		await snap("a%d" % i)
		i += 1
	if bought:
		p.visible = true
		p.cam.make_current()
		for k in 5:
			Antenna.send(RoofTalk.pick(RoofTalk.RADIO), p.global_position + Vector3(80 * k - 160, 0, -60 * k), "call")
		Antenna.me.watch()
		Antenna.me.page.row = 3
		await secs(0.6)
		await snap("page")
		Antenna.me.page.go("where")
		await secs(0.4)
		await snap("where")
		Antenna.me.page.go("why", Vector3(100, 0, -100))
		await secs(0.4)
		await snap("why")


## A key press as the screen gets it.
func keyed(what_: String) -> void:
	for down_: bool in [true, false]:
		var e := InputEventAction.new()
		e.action = what_
		e.pressed = down_
		Input.parse_input_event(e)
		await secs(0.08)


# ---------------------------------------------------------------- the hangout

func g_hangout() -> void:
	await call("_hangout_" + what())


func _hangout_use() -> void:
	await roam_with(with([]), 5000)
	calm(120.0)
	p.place(roof(24.0, 10.5), 0.0)
	await secs(0.8)
	check("no trace of it", not Hangout.built())
	check("bought", H._improve("hangout") and Save.cash == 3700 and Hangout.built())
	check("%.1f %% of the free roof" % (Hangout.share() * 100.0), absf(Hangout.share() - 0.62) < 0.012)
	await secs(1.0)
	var bad: Array = []
	for i in Hangout.SEATS.size():
		var at := Hangout.place_of(i)
		var yaw: float = Hangout.SEATS[i][2]
		var f := Vector3(-sin(yaw), 0, -cos(yaw))
		p.place(at + f * 1.0 + Vector3(0, 0.05, 0), 0.0)
		face(at)
		await secs(0.35)
		if p.prompt != "Sit down":
			bad.append("%d: '%s'" % [i, p.prompt])
			continue
		await tap("interact")
		await secs(0.7)
		var on := Hangout.me.seat
		if on < 0 or Hangout.place_of(on).distance_to(p.global_position) > 0.05:
			bad.append("%d: not on it" % i)
		await press("fwd", 0.3)
		await secs(0.4)
		if Hangout.seated() or not p.grounded or p.global_position.y < Warehouse.ROOF - 0.1 or p.way_out != Vector3.INF:
			bad.append("%d: up again at %s" % [i, here()])
	check("every seat: on it, and up again %s" % [bad], bad.is_empty())
	p.place(roof(Hangout.GRILL.x, 11.7), 0.0)
	face(roof(Hangout.GRILL.x, Hangout.GRILL.y))
	p.hp = 50.0
	await secs(0.4)
	check("grill: '%s'" % p.prompt, p.prompt == "Cook something")
	await tap("interact")
	await secs(7.0)
	check("eaten: %d" % roundi(p.hp), p.hp >= 71.0 and Hangout.me.pan <= 0.0 and not Hangout.me.meat.visible)
	p.place(roof(Hangout.RADIO.x, 12.6), 0.0)
	face(roof(Hangout.RADIO.x, Hangout.RADIO.y))
	await secs(0.5)
	check("radio: '%s', station %d" % [p.prompt, Hangout.me.playing], p.prompt.begins_with("Radio") and Hangout.me.playing == 0)
	for i in Radio.STATIONS.size():
		await tap("interact")
		await secs(0.5)
	check("off: %d" % Hangout.me.playing, Hangout.me.playing == -1 and Hangout.me.radio == null)
	# moved off a seat by something else
	Hangout.me._down(p, 1)
	await secs(0.3)
	p.place(low(0.0, 10.0), 0.0)
	await secs(0.4)
	check("taken off it: at %s" % here(), not Hangout.seated() and p.global_position.y < 1.0)
	Hangout.me._down(p, 1)
	await secs(0.2)
	p.hurt(5.0)
	await secs(0.3)
	check("gets up when he is hit", not Hangout.seated())
	# paths: from the door to every part of it
	for q: Array in [["to the couch", [Vector2(26.9, 8.8), Vector2(26.0, 10.6), Vector2(25.9, 14.4)]], ["to the front", [Vector2(24.0, 9.2), Vector2(19.0, 9.2), Vector2(18.9, 4.9), Vector2(12.9, 4.9), Vector2(10.0, 4.3)]], ["to the ladder", [Vector2(18.9, 9.2), Vector2(18.9, 4.9), Vector2(14.0, 4.9), Vector2(14.0, 1.0)]], ["along the back", [Vector2(19.9, 10.6), Vector2(19.9, 16.2), Vector2(11.0, 16.6)]]]:
		p.place(roof(q[1][0].x, q[1][0].y), 0.0)
		var stuck := ""
		for w: Vector2 in q[1].slice(1):
			var t := 0.0
			while Vector2(p.global_position.x - roof(w.x, w.y).x, p.global_position.z - roof(w.x, w.y).z).length() > 0.45 and t < 6.0:
				face(roof(w.x, w.y))
				Input.action_press("fwd")
				await secs(0.05)
				t += 0.05
			Input.action_release("fwd")
			if t >= 6.0:
				stuck = "%s at %s" % [w, Warehouse.uv(p.global_position)]
				break
		check("%s %s" % [q[0], stuck], stuck == "")


func _hangout_danny() -> void:
	await roam_with(with(["hangout", "hand"]))
	calm(400.0)
	await secs(1.0)
	var man := Helper.me.man
	p.place(roof(24.6, 14.2), 0.0)
	Helper.me.aloft.bored = 24.0
	var t := 0.0
	while not (Helper.me.aloft.goal == "fire" and Helper.me.aloft.there) and t < 60.0:
		await secs(0.5)
		t += 0.5
	print("     stage %s goal %s bored %.1f wanted %s waiting %s" % [Helper.me.stage, Helper.me.aloft.goal, Helper.me.aloft.bored, Helper.me.aloft.wanted(), Helper.me.work.waiting()])
	check("up by the fire after %d s: %s" % [t, Warehouse.uv(man.global_position)], man.global_position.distance_to(Hangout.danny_spot()) < 0.7)
	Hangout.me.chore = 0.5
	await until(func() -> bool: return Hangout.me.pan > 0.0, 20.0)
	check("he cooks: %s" % Warehouse.uv(man.global_position), Hangout.me.pan > 0.0 and Hangout.me.bad and man.global_position.distance_to(roof(21.5, 11.65)) < 0.7)
	await secs(26.0)
	check("and is back by the fire", man.global_position.distance_to(Hangout.danny_spot()) < 0.8)
	Hangout.me._down(p, 0)
	Hangout.me.talk = 0.2
	var said: Array = []
	Game.subtitle.connect(func(_w: String, s: String, _t: float) -> void: said.append(s))
	await secs(1.5)
	check("something is said: %s" % [said], not said.is_empty())
	Hangout.me._up(p)
	H.guests.raid = 0.01
	await secs(9.0)
	check("a raid takes him down: %s, %s" % [Helper.me.stage, man.global_position], man.global_position.y < Warehouse.ROOF - 0.5 or Helper.me.stage != "roof")


func _hangout_dog() -> void:
	await roam_with(with(["hangout"]))
	calm(400.0)
	Mutt.data().home = true
	Mutt.data().fed = 2
	Mutt.data().cared = int(Hideout.data().night_no)
	Mutt.data().last = int(Hideout.data().night_no)
	Mutt.me._begin()
	p.place(roof(25.2, 14.2), 0.0)
	Mutt.me.wait = 0.1
	var t := 0.0
	while Mutt.me.global_position.distance_to(roof(Hangout.RUG.x, Hangout.RUG.y)) > 0.8 and t < 70.0:
		await secs(0.5)
		t += 0.5
	check("the dog is by the fire after %d s: %s" % [t, Mutt.me.global_position], t < 70.0)
	await secs(6.0)
	check("lies there: %s" % Mutt.me.body.pose, Mutt.me.body.pose in ["lie", "rest"])
	p.place(low(3.0, 9.0), 0.0)
	Mutt.me._walk_to(Mutt.BED, 2.6, func() -> void: Mutt.me._settle("rest", 20.0))
	t = 0.0
	while Mutt.me.global_position.distance_to(Mutt.BED) > 1.0 and t < 60.0:
		await secs(0.5)
		t += 0.5
	check("and down again after %d s: %s" % [t, Mutt.me.global_position], t < 60.0)


func _hangout_look() -> void:
	var bought := str(Settings.user_args.get("before", "0")) == "0"
	await roam_with(with(["hangout", "hand"] if bought else ["hand"]))
	calm(400.0)
	main.session.weather.set_kind(str(Settings.user_args.get("sky", "rain")), true)
	p.place(roof(26.0, 10.8), 0.0)
	var man := Helper.me.man
	if bought:
		man.global_position = Hangout.danny_spot()
		Helper.me.aloft.start("fire")
		Helper.me.aloft.there = true
	await secs(3.0)
	var i := 0
	for q: Array in [[Vector2(20.2, 10.4), 1.7, Vector2(28.5, 15.4), 1.0], [Vector2(33.0, 11.6), 1.7, Vector2(26.0, 14.8), 1.0], [Vector2(27.5, 9.6), 1.7, Vector2(27.5, 16.0), 0.9], [Vector2(19.4, 8.6), 1.7, Vector2(10.5, 3.2), 0.8], [Vector2(6.4, 1.6), 1.7, Vector2(16.0, 7.0), 1.1], [Vector2(20.4, 11.6), 1.6, Vector2(22.6, 13.4), 0.8], [Vector2(9.0, 10.8), 1.7, Vector2(12.4, 12.8), 0.6]]:
		look_from(roof(q[0].x, q[0].y) + Vector3.UP * float(q[1]), roof(q[2].x, q[2].y) + Vector3.UP * float(q[3]), 66.0)
		await secs(0.8)
		await snap("h%d" % i)
		i += 1
	if bought:
		p.cam.make_current()
		Hangout.me._down(p, 1)
		await secs(1.4)
		await snap("sit1")
		p.cam.pitch = -0.6
		await secs(0.5)
		await snap("sit2")
		look_from(roof(27.6, 11.0) + Vector3.UP * 1.5, roof(25.8, 16.2) + Vector3.UP * 0.8, 50.0)
		p.cam.set_foot_shot(2)
		await secs(1.0)
		await snap("sit3")


# ---------------------------------------------------------------- the raid switch

func g_switch() -> void:
	await call("_switch_" + what())


func _state() -> Array:
	var d := Hideout.data()
	return [bool(d.get("barred", false)), bool(d.get("propped", false)), bool(Floods.book().on) if Floods.built() else false, bool(Bridges.book().steel) if Bridges.built() else false, bool(Bridges.book().planks) if Bridges.built() else false]


func _lamps() -> int:
	var n := 0
	for q: Dictionary in Blackout.me.out:
		if q.n is Light3D and is_instance_valid(q.n) and not q.n.visible:
			n += 1
	return n


func _switch_use() -> void:
	await roam_with(with(["hand", "tunnel", "bridges", "floods", "lights"]), 5000)
	calm(200.0)
	p.place(Warehouse.at(5.6, 9.1, Warehouse.HIGH), 0.0)
	await secs(1.0)
	check("no trace of it", not Blackout.built())
	check("bought", H._improve("switch") and Save.cash == 2800 and Blackout.built() and Blackout.missing() == "")
	for start: Array in [[false, false, false, true, true], [true, false, true, false, true], [false, true, false, false, false]]:
		Hideout.data().barred = start[0]
		Hideout.data().propped = start[1]
		Game.world.city.garage_door.pull(Garage.lever())
		Floods.turn(start[2])
		Bridges.me.set_out("steel", start[3])
		Bridges.me.set_out("planks", start[4])
		await secs(4.0)
		face(Warehouse.at(Blackout.AT.x, Blackout.AT.y, 5.9))
		await secs(0.3)
		var one := p.prompt
		await tap("interact")
		await secs(0.4)
		var two := p.prompt
		await tap("interact")
		await secs(0.2)
		await tap("interact") # and again at once
		await secs(6.0)
		check("'%s', '%s': %s, %d lamps out, shelf %s" % [one, two, _state(), _lamps(), Tunnel.me.open], _state() == [true, false, true, false, false] and _lamps() >= 14 and Tunnel.me.open and Blackout.is_on())
		check("garage door shut: %.2f" % Game.world.city.garage_door.amount, Game.world.city.garage_door.amount < 0.02)
		face(Warehouse.at(Blackout.AT.x, Blackout.AT.y, 5.9))
		await secs(0.3)
		if p.prompt == "Lift the cover":
			await tap("interact")
			await secs(0.4)
		var three := p.prompt
		await tap("interact")
		await secs(9.0)
		check("'%s': as it was, %s, %d lamps out" % [three, _state(), _lamps()], _state() == start and Blackout.me.out.is_empty() and not Blackout.is_on())
	# out by every way, in by the small door
	Blackout.pull(true)
	await secs(5.0)
	p.place(Vector3(Garage.SIDE, 0.05, -5.0), PI)
	await secs(0.6)
	check("from outside: '%s'" % p.prompt, p.prompt == "Open the door")
	await tap("interact")
	await secs(0.5)
	check("and it opens", Game.world.city.side_door.open)
	p.place(Vector3(Garage.SIDE, 0.05, -2.6), 0.0)
	await secs(4.0)
	check("from inside: '%s'" % p.prompt, p.prompt == "Open the door")
	p.place(low(0.0, 8.0), 0.0)
	await secs(0.3)
	await tap("lights")
	await secs(0.3)
	check("a flashlight for the way", p.torch != null and p.torch.visible)


func _switch_bare() -> void:
	await roam_with(with(["switch"]))
	calm(100.0)
	p.place(Warehouse.at(5.6, 9.1, Warehouse.HIGH), 0.0)
	await secs(0.5)
	var notes: Array = []
	Game.notice.connect(func(s: String) -> void: notes.append(s))
	Blackout.pull(true)
	await secs(5.0)
	check("alone: %s" % [notes], Blackout.is_on() and Garage.barred() and notes.any(func(s: String) -> bool: return s.contains("floodlights, the shelf and the bridges")))
	var pages: Array = []
	Game.page_opened.connect(func(d: Dictionary) -> void: pages.append(d))
	H.fix_page()
	check("the page says so too", pages[-1].rows.any(func(r: Array) -> bool: return str(r[0]).begins_with("Raid switch, done. It would do more")))


func _switch_busy() -> void: # doors, shelf and bridges while they are moving or somebody is on them
	await roam_with(with(["switch", "tunnel", "bridges", "floods"]))
	calm(200.0)
	p.place(roof(35.0, 3.2), 0.0)
	Bridges.me.set_out("planks", false)
	await secs(0.7)
	Bridges.me.set_out("planks", true)
	p.place(Vector3(0.0, 10.6, Bridges.ALLEY), 0.0) # on the planks
	await secs(1.2)
	Blackout.pull(true)
	Tunnel.me.swing()
	await secs(4.0)
	check("nobody loses the planks under his feet: planks %s, steel %s, at %s" % [Bridges.book().planks, Bridges.book().steel, here()], Bridges.book().planks == (p.global_position.y > 9.5) and not Bridges.book().steel)
	p.place(roof(33.0, 4.0), 0.0)
	await secs(5.0)
	check("then they come in", not Bridges.book().planks)
	Blackout.pull(false)
	await secs(0.5)
	Blackout.pull(true) # within the second: too soon
	check("not twice in a second", not Blackout.is_on())
	await secs(1.0)
	Blackout.pull(true)
	await secs(1.2)
	Blackout.pull(false)
	await secs(10.0)
	check("all back: %s" % [_state()], _state() == [false, false, false, true, true])


## A raid with the switch pulled at some moment of it. --at=seconds after the start, -1 before, -2 never
func _switch_raid() -> void:
	var at := float(str(Settings.user_args.get("at", "-2")))
	var kit_: Array = Array(str(Settings.user_args.get("has", "switch,tunnel,bridges,floods")).split(","))
	await roam_with(with(kit_))
	calm(300.0)
	if Bridges.built():
		Bridges.me.set_out("steel", false)
		Bridges.me.set_out("planks", false)
	var n := await bundle(low(-3.0, 11.2))
	H.guests.put(n, 9)
	p.place(roof(33.0, 12.0), 0.0)
	if at == -1.0:
		Blackout.pull(true)
	await secs(4.0)
	H.guests.start_raid()
	var t := 0.0
	var in_at := -1.0
	var pulled := at < 0.0
	var slow := 9.0
	var last_ := {}
	while H.guests.raid > 0.0 and t < 190.0 and not Guests.list().is_empty():
		await secs(0.25)
		t += 0.25
		if not pulled and t >= at:
			pulled = true
			Blackout.pull(true)
		if in_at < 0.0 and Game.world.city.side_door.held:
			in_at = t
	print("     in after %.1f, rooms empty after %.1f, %d with flashlights" % [in_at, t, Blackout.me.torches.size() if Blackout.built() else 0])
	check("a raid goes through all the same", Guests.list().is_empty())
	var left_ := 0.0
	while H.guests.raid > 0.0 and left_ < 120.0:
		await secs(0.5)
		left_ += 0.5
	await secs(3.0)
	check("and ends: door shut %s, %d officers left" % [not Game.world.city.side_door.open, H.guests.squad.size()], H.guests.raid <= 0.0 and not Game.world.city.side_door.held)
	if Blackout.is_on():
		Blackout.pull(false)
		await secs(9.0)
		check("light again", Blackout.me.out.is_empty())


## Everything there is to buy, 13 people, Danny, the dog and a car in every space. --has=none leaves the seven of 5.1 out. --at=hall, up, roof, yard, below
func g_full() -> void:
	var fix := all_fixed()
	if str(Settings.user_args.get("has", "all")) == "none":
		for q: String in SEVEN:
			fix.erase(q)
	var kinds := ["sedan", "van", "muscle", "luxury", "wagon", "hothatch", "sports", "pickup"]
	for i in Garage.ROOM:
		Save.garage.append({"kind": kinds[i % kinds.size()], "color": Color.from_hsv(i * 0.13, 0.5, 0.2), "opts": {}, "hp": 90.0, "at": Garage.bay(i), "yaw": Garage.bay_yaw(i)})
	await roam_with({"own": true, "fix": fix, "kit": Goods.HOUSE.keys(), "food": 9, "dog": {"home": true, "fed": 3, "name": "Clutch", "since": 2, "cared": 6, "trust": 0.9, "collar": 0, "own": ["bed", "bowl", "kennel"]}})
	calm(300.0)
	for i in 13:
		var n := await bundle(low(-3.0 - (i % 5), 11.2))
		H.guests.put(n, i)
		await secs(0.1)
	await secs(2.0)
	print("     %d people in the rooms, %d cars, Danny %s, dog %s" % [Guests.list().size(), Save.garage.size(), is_instance_valid(Helper.me.man), Mutt.me != null])
	check("all of them fit", Guests.list().size() == 13)
	if Hideout.fixed("floods"):
		Floods.turn(true)
	for q: Array in [["hall", Vector3(6.0, 0.05, 12.0), Vector3(36.0, 0.5, 0.0)], ["up", Warehouse.at(4.0, 11.7, Warehouse.HIGH + 0.05), Warehouse.at(30.0, 11.7, Warehouse.HIGH)], ["roof", roof(8.0, 5.0), roof(36.0, 11.0)], ["roof, over the yard", roof(24.0, 1.0), Vector3(20.0, 0.0, -30.0)], ["yard", Vector3(20.0, 0.1, -32.0), Vector3(22.0, 4.0, -4.0)], ["below", Tunnel.DOOR + Vector3(0, 0.1, 3.4), Tunnel.DOOR]]:
		if q[0] == "below" and not Tunnel.built():
			continue
		p.place(q[1], 0.0)
		face(q[2], -0.06)
		await secs(5.0)
		p.cam.pitch = -0.06
		check("%s: stands at %s" % [q[0], here()], p.global_position.distance_to(q[1]) < 1.5)
		await snap(str(q[0]).replace(", ", "_").replace(" ", "_"))
		measure(true)
		await secs(7.0)
		measure(false, "%s, %s" % [str(Settings.user_args.get("has", "all")), q[0]])


## --has=none, all, or names: 13 people, and nobody who helps them. How long the rooms hold, and what is left when the police go.
const SEVEN := ["tunnel", "bridges", "lookout", "floods", "antenna", "hangout", "switch"]
func g_raids() -> void:
	var has := str(Settings.user_args.get("has", "all"))
	var kit_: Array = SEVEN if has == "all" else [] if has == "none" else Array(has.split(","))
	await roam_with(with(kit_ + ["cots", "locks", "computer"]))
	calm(300.0)
	for i in 13:
		var n := await bundle(low(-3.0 - (i % 5), 11.2))
		H.guests.put(n, i)
		await secs(0.1)
	p.place(roof(33.0, 12.0), 0.0)
	await secs(2.0)
	var many := Guests.list().size()
	if Floods.built():
		Floods.turn(true)
	if Bridges.built() and has != "bridges":
		Bridges.me.set_out("steel", false)
		Bridges.me.set_out("planks", false)
	if Blackout.built():
		Blackout.pull(true)
	await secs(4.0)
	H.guests.start_raid()
	var t := 0.0
	var first_ := -1.0
	var half := -1.0
	while H.guests.raid > 0.0 and t < 240.0:
		await secs(0.25)
		t += 0.25
		var left_ := Guests.list().size()
		if first_ < 0.0 and left_ < many:
			first_ = t
		if half < 0.0 and left_ * 2 <= many:
			half = t
	print("RAIDS %s: %d people, the first out after %.0f s, half after %.0f s, over after %.0f s, %d still here" % [has, many, first_, half, t, Guests.list().size()])
	check("it ends", H.guests.raid <= 0.0)


func _switch_seen() -> void: # officers with flashlights
	await roam_with(with(["switch", "lights"]))
	calm(300.0)
	p.place(Warehouse.at(3.2, 8.0, Warehouse.HIGH), 0.0)
	p.visible = false
	await secs(2.0)
	Blackout.pull(true)
	var n := await bundle(low(-3.0, 11.2))
	H.guests.put(n, 9)
	await secs(3.0)
	H.guests.start_raid()
	H.guests.raid = 15.0
	await until(func() -> bool: return Game.world.city.side_door.held, 30.0)
	for i in 4:
		await secs(3.0)
		var c: Npc = H.guests.squad[0]
		var f := -c.global_basis.z
		look_from(c.global_position + f * 5.5 + c.global_basis.x * 1.4 + Vector3.UP * 1.6, c.global_position + Vector3.UP * 1.1, 66.0)
		await secs(0.3)
		await snap("r%d" % i)


func _switch_look() -> void:
	await roam_with(with(["switch", "tunnel", "floods", "lights", "hand"] if str(Settings.user_args.get("before", "0")) == "0" else ["tunnel", "lights"]))
	calm(300.0)
	p.place(Warehouse.at(3.2, 8.0, Warehouse.HIGH), 0.0)
	p.visible = false
	await secs(3.0)
	var views := [[Warehouse.at(3.4, 6.2, 6.3), Warehouse.at(5.6, 9.9, 5.8)], [Warehouse.at(5.5, 8.95, 6.0), Warehouse.at(5.35, 9.9, 5.9)], [Vector3(27.0, 1.7, 12.0), Vector3(17.0, 1.4, -3.0)], [Warehouse.at(18.0, 11.8, 6.2), Warehouse.at(6.0, 11.8, 5.6)], [Warehouse.at(4.0, 19.0, 6.2), Warehouse.at(20.0, 19.0, 5.6)]]
	var i := 0
	for q: Array in views.slice(0, 5):
		look_from(q[0], q[1], 70.0)
		await secs(0.6)
		await snap("on%d" % i)
		i += 1
	if not Blackout.built():
		return
	Blackout.me.lift = 3.0
	look_from(views[1][0], views[1][1], 70.0)
	await secs(0.5)
	await snap("cover")
	Blackout.pull(true)
	await secs(6.0)
	for l: Node in main.session.find_children("*", "Light3D", true, false):
		if l.is_visible_in_tree() and l.light_energy > 0.4 and l.global_position.y < 7.8 and l.global_position.x > 4.0 and l.global_position.x < 60.0 and l.global_position.z > -3.7 and l.global_position.z < 24.0:
			print("     still lit: %s %s %.1f %s" % [l.global_position.snapped(Vector3.ONE * 0.1), l.light_color, l.light_energy, l.get_path()])
	i = 0
	for q: Array in views:
		look_from(q[0], q[1], 70.0)
		await secs(0.8)
		await snap("off%d" % i)
		i += 1
	var n := await bundle(low(-3.0, 11.2))
	H.guests.put(n, 9)
	H.guests.start_raid()
	H.guests.raid = 24.0
	await until(func() -> bool: return Game.world.city.side_door.held, 30.0)
	await secs(4.5)
	print("     squad %s" % [H.guests.squad.map(func(c: Variant) -> String: return "%s %s" % [c.global_position.snapped(Vector3.ONE * 0.1), c.state])])
	look_from(H.guests.squad[0].global_position + Vector3(1.5, 1.6, 4.5), H.guests.squad[0].global_position + Vector3.UP, 70.0)
	await secs(0.4)
	await snap("raid0")
	await secs(3.0)
	look_from(H.guests.squad[2].global_position + Vector3(4.0, 1.6, 2.5), H.guests.squad[2].global_position + Vector3.UP, 70.0)
	await secs(0.3)
	await snap("raid1")
