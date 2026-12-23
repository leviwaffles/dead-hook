class_name Chatter extends Node
## What people on the pavement say to nobody in particular, and to each other: rent, the subway, the weather, last night's game.
## One voice at a time near the player, now and then, and never over a story line or a fight.
var wait := 8.0
var bags := {}                            # kind -> lines not heard yet, so nothing comes round again before all of them have
var reply := {}                           # an answer still to come: who, what, in how long


func _physics_process(dt: float) -> void:
	if not Game.playing() or Game.player() == null:
		return
	if not reply.is_empty():
		reply.t -= dt
		if reply.t <= 0.0:
			var a: Variant = reply.who
			if is_instance_valid(a) and _idle(a) and not _busy():
				_say(a, reply.what)
			reply = {}
		return
	wait -= dt
	if wait > 0.0:
		return
	wait = 1.0
	if _busy():
		return
	var p := Game.world.player
	var reach := 13.0
	if p.car:
		if absf(p.car.speed) > 5.0:
			return
		reach = 9.0
	var near: Array[Npc] = []
	for n in Game.world.crowd.npcs:
		if is_instance_valid(n) and _idle(n) and n.dist_to_player() < reach and n.dist_to_player() > 1.5:
			near.append(n)
	if near.is_empty():
		return
	var n: Npc = near.pick_random()
	wait = randf_range(9.0, 18.0)
	for o in near:
		if o != n and o.global_position.distance_to(n.global_position) < 4.5:
			var both := _next("pair")
			var i: int = both
			reply = {"who": o, "what": Npc.LINES.pair[i + 1], "t": _say(n, Npc.LINES.pair[i]) + randf_range(0.25, 0.6)}
			wait += 4.0
			return
	var kind := "rain" if Weather.rain > 0.25 and randf() < 0.3 else "talk"
	_say(n, Npc.LINES[kind][_next(kind)])


func _idle(n: Npc) -> bool:
	return n.role == "ped" and n.state in [Npc.S.WALK, Npc.S.WAIT] and not n.keep and n.visible and n.spoke <= 0.0


func _busy() -> bool:
	return Game.quiet or Game.wanted > 1 or Sfx.talking() or Game.world.player.combat > 0.0 or (Game.world.mission != null and Game.world.mission.chat_t > 0.0)


## The number of a line that hasn't come round lately. Questions stand at even places, with the answer after them.
func _next(kind: String) -> int:
	if bags.get(kind, []).is_empty():
		var all := range(0, Npc.LINES[kind].size(), 2 if kind == "pair" else 1)
		all.shuffle()
		bags[kind] = all
	return bags[kind].pop_back()


## Returns how long it takes to say.
func _say(n: Npc, text: String) -> float:
	n.spoke = 7.0
	var s := Sfx.line_stream("f" if n.voice >= 4 else "m", text)
	var long := maxf(1.6, s.get_length() if s else 0.9 + text.length() * 0.045)
	Game.shout(n, text, long)
	return long
