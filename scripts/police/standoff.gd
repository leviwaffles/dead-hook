class_name Standoff extends Node
## The police outside, the player with somebody by the neck, and a man with a megaphone in between. A hostage buys a clear road, or time,
## or a little goodwill. In a store there is a clock: when it runs out they come in. It begins by itself wherever officers face a hostage.
const SAY := {
	"hello": ["This is the police. Nobody is in a hurry. Talk to me.", "You in there. My name is Frank. Let's all go home tonight."],
	"alone": ["You're in there by yourself. Come out with your hands up.", "There's nobody left to hide behind. Walk out."],
	"think": ["A clear road. Give me a minute, I have to ask.", "The road. All right. I'm asking. Don't do anything."],
	"road": ["The road is yours. Let them go at your car.", "Everybody back! Let them through. You have the road."],
	"time": ["You want time. Fine. You've got it.", "More time. I'll tell them. They won't like it."],
	"no": ["That's all the time there is.", "No more. They're lacing their boots."],
	"thanks": ["Good. That was the right thing. Now you.", "They're out. Thank you. Your turn."],
	"last": ["Fifteen seconds. I can't hold them any longer."],
	"in": ["Go! Go! Go!"],
	"broke": ["That wasn't the deal. That was not the deal."],
}
const TIMES := 2                          # how often time can be had
static var me: Standoff
var door := Vector3.INF                   # of the store, or nowhere in particular
var out := Vector3.BACK
var clock := 32.0                         # until they come in
var given := 0
var harm := 0                             # what had been done when they gave their word
var deal := ""                            # "ask" while he is asking, "road" once it is clear
var wait := 0.0
var man: Npc
var horn: Node3D
var age := 0.0
var storm := false
var had := false                          # there was a hostage a moment ago
var greeted := false
var warned := false
var talk := 0.0
var lone := 0.0


static func begin(at: Vector3, way: Vector3) -> void:
	if is_instance_valid(me) or Game.world == null:
		return
	me = Standoff.new()
	me.door = at
	me.out = way
	Game.world.police.add_child(me)


func _ready() -> void:
	Hints.tell("standoff")
	if door != Vector3.INF:
		for i in 2:
			Game.world.police.spawn_unit(58.0, "marked")
		Game.world.police.last_seen = door


func _exit_tree() -> void:
	if me == self:
		me = null
	if is_instance_valid(horn):
		horn.queue_free()


func hostage() -> bool:
	return Game.world.player.grab.stage in ["keep", "tie"]


func in_store() -> bool:
	return door != Vector3.INF and Game.world.city.rooms.inside(Game.world.player.global_position) != "" and Game.world.player.car == null


## Can anything be asked for right now?
func asking() -> bool:
	return hostage() and deal == "" and is_instance_valid(man) and not storm


## Held for a promise: officers leave the player alone.
static func truce() -> bool:
	return is_instance_valid(me) and me.deal == "road"


func _say(what: String) -> void:
	talk = 3.5
	Game.say("NEGOTIATOR", SAY[what].pick_random(), 3.2)


func _physics_process(dt: float) -> void:
	if Game.mode != Game.Mode.PLAY:
		if Game.mode in [Game.Mode.DEAD, Game.Mode.BUSTED]:
			queue_free()
		return
	var p := Game.world.player
	age += dt
	talk = maxf(0.0, talk - dt)
	var held := hostage()
	if deal == "road":
		_road(dt, p, held)
		return
	var in_ := in_store()
	if Game.wanted == 0 or (age > 4.0 and not in_ and not held) or p.car != null:
		if had and not held and not in_:
			p.grab.truce = maxf(p.grab.truce, 6.0)
		queue_free()
		return
	Game.unseen = 0.0
	_man(dt)
	if in_:
		_partners()
		_nobody_came(dt)
	if is_instance_valid(man) and not greeted and talk <= 0.0:
		greeted = true
		_say("hello" if held else "alone")
	if had and not held and in_ and p.grab.stage == "": # let go in there: that counts for something
		clock = maxf(clock, 24.0)
		if is_instance_valid(man):
			_say("thanks")
	if held and not had:
		clock = maxf(clock, 40.0)
	had = held
	if in_ and is_instance_valid(man) and not storm:
		clock -= dt
		if clock < 15.0 and not warned:
			warned = true
			_say("last")
		if clock <= 0.0:
			_come_in()
	if deal == "ask":
		wait -= dt
		if not held:
			deal = ""
		elif wait <= 0.0:
			_grant()
	elif asking() and p.can_act():
		if Input.is_action_just_pressed("ask1"):
			deal = "ask"
			wait = 9.0
			clock = maxf(clock, 14.0)
			_say("think")
		elif Input.is_action_just_pressed("ask2"):
			if given >= TIMES:
				_say("no")
			else:
				given += 1
				clock += 40.0
				warned = false
				_say("time")


## A police car that has got here stays where it is.
func parks(v: Vehicle) -> bool:
	var to := door if in_store() else Game.world.player.where()
	return Game.world.player.car == null and v.global_position.distance_to(to) < 24.0 and (deal == "road" or in_store() or hostage())


## Whoever is nearest does the talking, and has the megaphone.
func _man(_dt: float) -> void:
	if is_instance_valid(man) and man.state != Npc.S.DOWN:
		var on := talk > 0.0
		man.human.arm("R", Vector3(0.07, 1.62, -0.30) if on else Vector3(0.24, 1.05, -0.18), 1.0, {"fist": 0.8, "dir": Vector3(0, 0.75, -0.6), "palm": Vector3(-1, 0, 0), "pole": Vector3(1, -0.7, 0.2)})
		return
	man = null
	var to := door if door != Vector3.INF else Game.player_pos()
	var best := 26.0
	for n in Game.world.police.officers():
		if n.state != Npc.S.DRIVE and n.global_position.distance_to(to) < best:
			best = n.global_position.distance_to(to)
			man = n
	if man:
		man.gun = ""
		man.human.tool("megaphone")


## A second officer out of every car that has stopped.
func _partners() -> void:
	for v in Game.world.police.units:
		if v.driver == null and not v.has_meta("partner") and v.global_position.distance_to(door) < 34.0:
			v.set_meta("partner", true)
			var at := v.door_pos(1.0)
			var n := Game.world.crowd.spawn_at(Crowd.COP, "cop", Vector3(at.x, 0.05, at.z))
			n.state = Npc.S.PURSUE
			n.car = v


## The cars didn't make it through the traffic: two on foot from round the corner.
func _nobody_came(dt: float) -> void:
	if is_instance_valid(man):
		return
	lone += dt
	if lone > 22.0:
		lone = -40.0
		for i in 2:
			var n := Game.world.crowd.spawn_at(Crowd.COP, "cop", door + out * 5.0 + out.cross(Vector3.UP) * (26.0 + i * 1.5))
			n.state = Npc.S.PURSUE


## Called by every officer who would otherwise go for the player. True: stay where you are told.
func holds(n: Npc, dt: float) -> bool:
	if deal == "road":
		_stand(n, dt)
		return true
	if storm:
		return false
	if in_store():
		var all := Game.world.police.officers().filter(func(q: Npc) -> bool: return q.state == Npc.S.PURSUE)
		var i := all.find(n)
		var side := out.cross(Vector3.UP)
		var post := door + out * (5.6 + (i % 2) * 1.3) + side * ((i / 2 + 0.7) * (2.4 if i % 2 else -2.4))
		var to := (post - n.global_position) * Vector3(1, 0, 1)
		if to.length() > 1.0:
			n._move(to.normalized(), 4.6 if to.length() > 4.0 else 1.8, dt)
			n._gait(4.6 if to.length() > 4.0 else 1.8)
			n.rotation.y = lerp_angle(n.rotation.y, atan2(-to.x, -to.z), 1.0 - exp(-dt * 8.0))
			return true
		_stand(n, dt)
		return true
	if not hostage():
		return false
	var gap := n.dist_to_player()
	if gap > 24.0:
		return false
	if gap > 10.0:
		var to := (Game.player_pos() - n.global_position) * Vector3(1, 0, 1)
		n._move(to.normalized(), 2.6, dt)
		n._gait(2.6)
		n._turn_to(Game.player_pos(), dt)
	elif gap < 5.0:
		n._stand_off(Game.world.player, gap, dt)
	else:
		_stand(n, dt)
	return true


func _stand(n: Npc, dt: float) -> void:
	n.swing = -1.0
	n._move(Vector3.ZERO, 0.0, dt)
	n.human.play("idle")
	n._turn_to(Game.player_pos(), dt)


func _come_in() -> void:
	storm = true
	_say("in")
	var i := 0
	for n in Game.world.police.officers():
		if n.state == Npc.S.PURSUE and n != man and i < 3:
			n.led = true
			n.state = Npc.S.WAIT
			n.set_meta("in", [door + out * 0.6, door - out * 1.9])
			n.set_meta("late", i * 0.8)
			i += 1


func _process(dt: float) -> void: # through the door, one after the other
	if not storm or not Game.playing() or get_tree().paused:
		return
	for n in Game.world.police.officers():
		if not n.led or not n.has_meta("in"):
			continue
		var late := float(n.get_meta("late", 0.0))
		if late > 0.0:
			n.set_meta("late", late - dt)
			continue
		var way: Array = n.get_meta("in")
		if way.is_empty():
			n.led = false
			n.remove_meta("in")
			n.state = Npc.S.PURSUE
		elif n.march(way[0], dt, 4.2):
			way.pop_front()


## Everybody put down and every shot fired tonight, except whoever the police or somebody else ran into.
func _harm() -> int:
	return int(Game.stats.knockouts) - int(Game.stats.get("others", 0)) + int(Game.stats.get("shots", 0))


func _grant() -> void:
	harm = _harm()
	deal = "road"
	wait = 55.0
	_say("road")
	Game.notice.emit("The road is clear. Walk them to a car and let them go")
	Game.set_wanted(0)
	Game.heat = 0.0


## The road is clear for as long as the hostage is on their feet, and for a head start after that.
func _road(dt: float, p: Player, held: bool) -> void:
	if Game.wanted > 0 and _harm() <= harm: # a weapon in the hand, a frightened clerk: they gave their word
		Game.set_wanted(0)
	Game.heat = 0.0
	if _harm() > harm:
		_say("broke")
		Game.set_wanted(3)
		deal = ""
		queue_free()
		return
	if is_instance_valid(man) and man.state != Npc.S.DOWN:
		_man(dt)
	if held:
		wait -= dt
		if wait <= 0.0:
			_say("broke")
			Game.set_wanted(3)
			deal = ""
			queue_free()
		return
	if had: # let go, as agreed
		had = false
		wait = 20.0
		Game.notice.emit("Twenty seconds. Go")
	wait -= dt
	if wait <= 0.0:
		deal = ""
		if p.where().distance_to(man.global_position if is_instance_valid(man) else p.where()) < 150.0:
			Game.set_wanted(1)
		queue_free()
