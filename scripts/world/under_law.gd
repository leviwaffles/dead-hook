class_name UnderLaw extends Node
## The police below. They lose sight of the player at the stairs, come down after them along the same way, search the platform, and by then
## somebody stands at the other exits. A train that leaves in time ends it, unless one of them got on. Nobody watches the ladders.
const COPS := [0, 2, 2, 3]
var after: Array[Npc] = []                 # those who came down
var trail: Array[Vector3] = []             # the way the player went
var chased := false                        # they were behind the player on the way down
var late := 0.0                            # until they come down the stairs
var search := {}                           # one of them -> {at, t}
var posted := {}                           # exits with somebody at them: station -> [people]
var time := 0.0                            # since it went underground
var rode := false
var from := -1


func call_in() -> void:
	Game.set_wanted(1)
	chased = true
	late = 9.0
	time = 0.0


func down() -> bool:
	return Under.below(Game.player_pos())


func tick(dt: float) -> void:
	after = after.filter(func(n: Variant) -> bool: return is_instance_valid(n) and n.state != Npc.S.DOWN)
	var p := Game.world.player
	var pos := p.where()
	if Game.wanted == 0:
		if chased or not after.is_empty():
			_over()
		return
	if not Under.below(pos):
		if chased and pos.y > -0.3 and time > 2.0: # up again, on foot or out of a ladder: it goes on in the street
			_over()
		elif time <= 2.0:
			chased = false
		_mark(pos)
		return
	if not chased:
		chased = true
		late = 5.0 if Game.unseen < 12.0 else 16.0
		time = 0.0
		from = Under.station_of(pos)
	time += dt
	_mark(pos)
	if late > 0.0:
		late -= dt
		if late <= 0.0:
			_come_down()
	for i in after.size():
		var n := after[i]
		if Tunnel.built() and Tunnel.me.keeps(n, i, dt):
			continue
		_hunt(n, p, dt)
		_edge(n, pos)
	_escape(p)
	_exits(pos)


func _mark(pos: Vector3) -> void:
	if Under.me.riding():
		return
	if trail.is_empty() or trail[-1].distance_to(pos) > 1.2:
		trail.append(pos)
		if trail.size() > 260:
			trail.pop_front()


func _come_down() -> void:
	var st := from if from >= 0 and Under.me.clerks_at(from) else -1
	if st < 0:
		return
	for i: int in COPS[clampi(Game.wanted, 0, 3)]:
		var n := Game.world.crowd.spawn_at(Crowd.COP, "cop", Under.spot(st, Vector3(UnderBuild.STAIR_END + 0.3 - i * 1.3, UnderBuild.H + maxf(0.0, i * 1.3 - 0.3) * 0.63, 8.05)))
		n.keep = true
		n.led = true
		n.state = Npc.S.WAIT
		n.timer = 1e9
		after.append(n)
		n.set_meta("step", _nearest(n.global_position))
	Game.shout(after[-1], "Down there! They went down the stairs!", 2.4, "")


## They stand on the platform where the yellow car stops.
func meet(at: Array) -> void:
	chased = true
	late = -1.0
	for q: Vector3 in at:
		_one(q)


## In from the nearest station, along the rails.
func walk_in(s: float) -> void:
	var st := -1
	for q in Under.stops:
		if st < 0 or absf(Under.along(s, q.s)) < absf(Under.along(s, Under.STATIONS[st].s)):
			st = q.no
	var a := float(Under.STATIONS[st].s)
	var far := Under.along(s, a)
	trail.clear()
	var x := 30.0
	while x < absf(far):
		trail.append(Under.at(a + x * signf(far)) * Vector3(0, UnderBuild.B, 2.5))
		x += 5.0
	chased = true
	late = -1.0
	for i in 2:
		_one(Under.at(a + (38.0 - i * 2.0) * signf(far)) * Vector3(0, UnderBuild.B, 2.5))


func _one(at: Vector3) -> Npc:
	var n := Game.world.crowd.spawn_at(Crowd.COP, "cop", at)
	n.keep = true
	n.led = true
	n.state = Npc.S.WAIT
	n.timer = 1e9
	n.set_meta("step", 0 if trail.is_empty() else _nearest(at))
	after.append(n)
	return n


func _nearest(at: Vector3) -> int:
	var best := 0
	for i in trail.size():
		if trail[i].distance_to(at) < trail[best].distance_to(at):
			best = i
	return best


func _sees(n: Npc) -> bool:
	return absf(n.global_position.y - Game.player_pos().y) < 2.2 and Game.world.police._sees(n.global_position, 26.0)


func _hunt(n: Npc, p: Player, dt: float) -> void:
	var gap := n.dist_to_player()
	if _sees(n) and gap < 22.0:
		search.erase(n)
		if n.state != Npc.S.PURSUE:
			n.led = false
			n.state = Npc.S.PURSUE
		n.set_meta("step", trail.size() - 1)
		return
	if n.state in [Npc.S.PURSUE, Npc.S.WALK, Npc.S.FIGHT] and n.stun <= 0.0:
		n.led = true
		n.state = Npc.S.WAIT
		n.timer = 1e9
		n.set_meta("step", _nearest(n.global_position))
	if n.state != Npc.S.WAIT or not n.led:
		return
	if Under.me.trains.any(func(t: Train) -> bool: return t.live and t.holds(n.global_position) >= 0 and t.stop < 0):
		n.human.play("look")
		return
	var i := clampi(int(n.get_meta("step", 0)), 0, trail.size() - 1)
	if search.has(n) or trail.is_empty():
		_search(n, dt)
		return
	var to: Vector3 = trail[i]
	var hop := i > 0 and trail[i - 1].distance_to(to) > 6.0 # a ladder, or a train that has gone
	if hop:
		_search(n, dt)
		return
	if n.march(to, dt, 4.7) or n.global_position.distance_to(to) < 0.7:
		if i + 1 >= trail.size():
			_search(n, dt)
		else:
			n.set_meta("step", i + 1)


## Along the platform with a hand on the belt, behind every pillar, and then they stand about.
func _search(n: Npc, dt: float) -> void:
	var st := Under.station_of(n.global_position)
	if st < 0:
		n.human.play("look")
		return
	var s: Dictionary = search.get(n, {"at": Vector3.INF, "t": 0.0})
	search[n] = s
	s.t = float(s.t) - dt
	if s.at == Vector3.INF:
		n.human.play("look")
		if s.t <= 0.0:
			var l := Under.at(Under.STATIONS[st].s).affine_inverse() * n.global_position
			s.at = Under.spot(st, Vector3(clampf(l.x + randf_range(8.0, 16.0) * [1.0, -1.0].pick_random(), -32.0, 32.0), 0, 2.35) if l.y < UnderBuild.P + 1.0 else Vector3(clampf(l.x + randf_range(-4.0, 4.0), -2.5, 11.0) if l.x > UnderBuild.FARE else randf_range(-14.0, -9.0), 0, randf_range(7.0, 10.5)))
	elif n.march(s.at, dt, 2.0):
		s.at = Vector3.INF
		s.t = randf_range(1.5, 4.0)


## Nobody walks off the edge of a platform, and whoever is down there while the player is not climbs back up.
func _edge(n: Npc, pos: Vector3, any := false) -> void:
	if n.state == Npc.S.DOWN or not any and Under.on_track(pos):
		return
	var st := Under.station_of(n.global_position)
	if st < 0 or Under.me.trains.any(func(t: Train) -> bool: return t.live and (t.holds(n.global_position) >= 0 or t.stop >= 0 and Under.stops[t.stop].no == st)):
		return
	var x := Under.at(Under.STATIONS[st].s)
	var l := x.affine_inverse() * n.global_position
	if absf(l.x) > UnderBuild.LONG - 0.5 or l.y > UnderBuild.P + 0.6 or l.z > UnderBuild.EDGE + 0.35:
		return
	if not any and l.y < UnderBuild.P - 0.5 and Under.station_of(pos) != st:
		return
	n.global_position = x * Vector3(l.x, maxf(l.y, UnderBuild.P + 0.02), UnderBuild.EDGE + 0.36)


func _escape(p: Player) -> void:
	var t := Under.me.riding()
	if t == null or t.stop >= 0 or t.speed < 4.0:
		rode = false
		return
	if rode:
		return
	rode = true
	trail.clear()
	if after.any(func(n: Npc) -> bool: return t.holds(n.global_position) >= 0):
		Game.notice.emit("One of them got on")
		return
	Game.set_wanted(0)
	Game.heat = 0.0
	Game.notice.emit("They stand on the platform and get smaller" if not after.is_empty() else "Nobody saw which train")
	var _p := p


## Somebody has been told to stand at the other stairs. The ladders are not on their list.
func _exits(pos: Vector3) -> void:
	if time < 22.0:
		return
	var st := Under.station_of(pos)
	if st < 0 or st == from and not after.is_empty() or posted.has(st) or pos.y < UnderBuild.H - 0.5 or not Under.me.clerks_at(st):
		return
	posted[st] = true
	for i in 2 if Game.wanted > 1 else 1:
		var n := Game.world.crowd.spawn_at(Crowd.COP, "cop", Under.spot(st, Vector3(UnderBuild.STAIR_END + 1.4, UnderBuild.H, 7.6 + i * 1.0)))
		n.keep = true
		n.led = true
		n.state = Npc.S.WAIT
		n.timer = 1e9
		n.set_meta("step", maxi(0, trail.size() - 1))
		after.append(n)


func _over() -> void:
	for n: Npc in after:
		if not is_instance_valid(n) or n.state == Npc.S.DOWN:
			continue
		if Tunnel.built() and Tunnel.me.takes(n):
			continue
		n.keep = false
		if n.global_position.y > -1.0:
			n.led = false
			n.state = Npc.S.PURSUE if Game.wanted > 0 else Npc.S.WALK
			continue
		if n.dist_to_player() > 30.0 or not Under.below(Game.player_pos()):
			Game.world.crowd.npcs.erase(n)
			n.queue_free()
			continue
		var st := Under.station_of(n.global_position)
		if st >= 0:
			n.led = true
			n.state = Npc.S.WAIT
			n.timer = 1e9
			n.keep = true
			var e := {"n": n, "st": st, "role": "up", "path": [], "speed": 1.4, "train": null, "pose": "walk", "t": 0.0, "scare": 0.0}
			Under.me.life.all.append(e)
			if n.global_position.y < UnderBuild.P + 1.5:
				Under.me.life._go_up(e, st)
			else:
				Under.me.life._go_up(e, st)
				e.path = e.path.slice(2)
	after.clear()
	search.clear()
	posted.clear()
	chased = false
	time = 0.0
	from = -1
