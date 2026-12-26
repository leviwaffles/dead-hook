class_name Sidekick extends Node
## Danny out with the player: he rides along, follows on foot, and ties up whoever the player puts down and lays them in the car.
const REACH := 28.0                        # how far from the player he looks for somebody to load
const FAR := 95.0                         # and somebody the car hit: it takes a while to stop
const TIE := 1.8
static var me: Sidekick
var hand: Helper
var out := false
var car: Vehicle                           # the one they came in
var job := {}                              # n, stage, t, age, at
var trail: Array[Vector3] = []             # where the player walked, for him to walk after
var anchor: Node3D                         # what hangs over his shoulder is fixed to this
var from := {}
var lift := 0.0
var still := 0.0
var chase := 0.0
var push := 0.0                            # straight on for a moment, whatever he is caught on
var moving := false
var mark := Vector3.INF                    # where he was when he last got somewhere, and for how long that is ago
var caught := 0.0
var tried := 0
var astray := 0.0
var aim := Vector3.INF                     # where he is going, how near he has been, and since when it hasn't become any nearer
var nearest := 1e9
var vain := 0.0
var ways := Wayfinder.new()              # round fences and whatever else stands about
var full: Vehicle                          # he has said there is no room in this one
var no_seat: Vehicle


func _init(helper: Helper) -> void:
	hand = helper
	me = self


func _ready() -> void:
	anchor = Node3D.new()
	anchor.top_level = true
	anchor.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(anchor)
	Game.mode_changed.connect(_over)


func _exit_tree() -> void:
	if me == self:
		me = null


var lent := false


static func along() -> bool:
	return me != null and me.out


## On his shoulder just now.
static func has(n: Npc) -> bool:
	return along() and me.lift > 0.0 and me.job.get("n") == n


## Danny, wherever he is: at his post, out with the player, or in one of the nights. Nothing the player does hurts him.
static func is_him(n: Npc) -> bool:
	return n.him or n.nick == "danny" or (Helper.me != null and Helper.me.man == n)


## The front seat of the car they are out in is his.
static func keeps_seat(v: Vehicle) -> bool:
	return along() and me.car == v and Game.world.player.haul._aboard(v, "front").is_empty()


func start() -> void:
	if Homes.ask("come"):
		return
	begin()
	if Net.me:
		Homes.tell("%s is out with %s" % [Helper.NAME, Homes.name_()])


func begin() -> void:
	out = true
	hand.work.pause()
	hand.stage = ""
	hand.way = []
	job = {}
	trail.clear()
	full = null
	no_seat = null
	car = null
	Game.shout(hand.man, "Okay. I'll ride with you.", 2.4)


## Arrested or beaten: he is gone by the time the player is back.
func _over(mode: int) -> void:
	if out and mode in [Game.Mode.BUSTED, Game.Mode.DEAD]:
		_let_down()
		out = false
		job = {}
		if is_instance_valid(hand.man):
			Game.world.crowd.npcs.erase(hand.man)
			hand.man.queue_free()
		hand.man = null
		if Homes.me:
			Homes.me.bring_back(null, true)


## Back to his post, on foot from wherever they are.
func home() -> void:
	if not out:
		return
	_let_down()
	out = false
	job = {}
	var man := hand.man
	if not is_instance_valid(man):
		return
	if man.state == Npc.S.DRIVE:
		_get_out()
	_stand(false)
	var at := man.global_position
	if hand.h.near and (Garage.in_yard(at, 1.0) or Garage.inside(at) or Warehouse.inside(at)) or Tunnel.shorter(at): # through the passage, when that is the short way
		if Net.guest():
			Homes.me.bring_back(man, false)
			return
		hand._home()
		return
	Game.shout(man, "I'll walk back.", 2.2)
	man.role = "ped"
	hand.h.leads._walks(man)
	hand.man = null
	if Homes.me:
		man.him = false
		Homes.me.bring_back(man, true)


func tick(dt: float) -> void:
	var p := Game.world.player
	if lent: # a job has him
		if is_instance_valid(hand.man) and hand.man.state == Npc.S.DOWN:
			lent = false
		return
	if p.car:
		car = p.car
	if not is_instance_valid(car):
		car = null
	if p.car == null and (trail.is_empty() or trail[-1].distance_to(p.global_position) > 0.8):
		trail.append(p.global_position)
		if trail.size() > 60:
			trail.pop_front()
	var man := hand.man
	if not is_instance_valid(man): # the car he sat in was taken away
		job = {}
		_let_down()
		hand.man = Game.world.crowd.spawn_at(Helper.LOOK.duplicate(true), "mate", p.global_position - p.forward() * 1.6)
		hand.man.keep = true
		hand.man.him = true
		_mine()
		return
	if man.state == Npc.S.DOWN:
		_let_down()
		job = {}
		out = false
		hand.stage = ""
		if Net.guest():
			Homes.me.bring_back(man, true)
		Game.notice.emit("%s is down. He'll be back at the garage later" % Helper.NAME)
		if not hand.h.near:
			man.keep = false
			hand.man = null
		return
	if man.state == Npc.S.DRIVE:
		_riding(p, man, dt)
		return
	if man.stun > 0.0:
		return
	if man.state != Npc.S.WAIT:
		_mine()
	if not job.is_empty():
		_work(p, man, dt)
		return
	if p.haul.who == null and (p.car == null or Haul.pace(p.car) < 1.0):
		var n := _target(p)
		if n:
			_begin(n)
			return
	if p.car:
		_board(p, man, dt)
	else:
		chase = 0.0
		_follow(p, man, dt)


func _mine() -> void:
	var man := hand.man
	man.led = true
	man.state = Npc.S.WAIT
	man.timer = 1e9


# ---------------------------------------------------------------- the ride

## What he has to say about sitting on the back of a motorcycle, by what is going on.
const BIKE := {
	"on": ["There's no door on this. I like a door.", "Where do I put my hands? No. Where else?", "My mother had one rule. One.", "Is there a belt? There's no belt."],
	"fast": ["Slower. I can hear my teeth.", "That was a red light! That was two!", "I'm not looking. Tell me when it's over.", "My eyes are crying. It's the wind."],
	"lean": ["Why are we sideways? Stop being sideways.", "The road is right there. It's right there!", "I leaned the other way. Was that wrong?"],
	"wheel": ["Put it down! Put it down!", "The front's up. Why is the front up?"],
	"slide": ["That's the back. The back is going!", "We're sliding. You know we're sliding?"],
	"close": ["I felt that mirror. With my knee.", "I had two knees when we left."],
	"wet": ["The water goes up my leg. All of it.", "I'm sitting in a puddle, and it's moving."],
	"slow": ["This is nice. This speed. Keep this.", "People are looking at us. Two grown men."],
	"off": ["I can feel my feet. Both. Okay.", "Next time I take the bus. I hate the bus."],
	"down": ["I told you. In my head, I told you.", "Is that my shoe over there?"]}
var spoke := 6.0
var used := {}
var squeezed := false
func quip(what: String, least := 9.0) -> void:
	if spoke > 0.0 or not is_instance_valid(hand.man):
		return
	var left_: Array = BIKE[what].filter(func(t: String) -> bool: return not used.has(t))
	if left_.is_empty(): # all of it said: from the start
		for t: String in BIKE[what]:
			used.erase(t)
		left_ = BIKE[what]
	var t: String = left_.pick_random()
	used[t] = true
	spoke = least + randf() * 6.0
	Game.shout(hand.man, t, 2.6)


func _on_bike(b: Bike, dt: float) -> void:
	spoke -= dt
	if b.lift > 0.7:
		spoke = minf(spoke, 1.0)
		quip("wheel")
	elif b.slide > 0.7:
		spoke = minf(spoke, 1.0)
		quip("slide")
	elif absf(b.lean) > 0.62:
		quip("lean")
	elif absf(b.speed) > 24.0:
		quip("fast")
	elif b.hit_cd > 0.0:
		quip("close")
	elif spoke < -9.0:
		quip("wet" if Weather.wet > 0.55 and randf() < 0.5 else "slow" if absf(b.speed) < 11.0 else "fast", 14.0)


func _riding(p: Player, man: Npc, dt: float) -> void:
	var v := man.car
	if v is Bike:
		_on_bike(v, dt)
	if Haul.pace(v) > 0.8:
		still = 0.0
		if p.car == v and Engine.get_physics_frames() % 30 == 0 and _riders(v).any(func(n: Npc) -> bool: return n != man and n.seat == man.seat): # somebody else was given that seat
			var s := _seat(v)
			if s > 0.0:
				man.seat = s
				man.human.sit_in(v, s)
		return
	still += dt
	if still > 0.35 and (p.car != v or _target(p) != null):
		_get_out()


func _riders(v: Vehicle) -> Array:
	return Game.world.crowd.npcs.filter(func(n: Variant) -> bool: return is_instance_valid(n) and n.state == Npc.S.DRIVE and n.car == v)


## A free seat: beside the player, or in the back. 0 when there is none.
func _seat(v: Vehicle) -> float:
	var haul := Game.world.player.haul
	var used := _riders(v).map(func(n: Npc) -> float: return n.seat)
	if v is Bike: # behind the player, unless somebody lies there
		return 1.0 if used.is_empty() and (v as Bike).burden() == null and not (v as Bike).fallen else 0.0
	if v.d.has("passenger") and haul._aboard(v, "front").is_empty() and not 1.0 in used:
		return 1.0
	if v.d.has("bench") and haul._aboard(v, "seat").is_empty():
		for s: float in [3.0, 2.0]:
			if not s in used:
				return s
	return 0.0


func _side(s: float) -> float:
	return -1.0 if s == 2.0 else 1.0


func _get_in(v: Vehicle, s: float) -> void:
	var man := hand.man
	ways.over = 0.0
	ways.reset()
	_stand(false)
	chase = 0.0
	still = 0.0
	trail.clear()
	man.ride(v, s)
	if v is Bike:
		spoke = 0.0
		quip("on", 7.0)
		return
	Sfx.at("door_close", v.global_position, -3.0)


func _get_out() -> void:
	var man := hand.man
	var v := man.car
	man.step_out(v, _side(man.seat))
	man.collision_mask = 1 | 2 | 8
	_mine()
	trail.clear()
	if v is Bike:
		spoke = minf(spoke, 0.0 if randf() < 0.6 else 5.0)
		quip("off", 6.0)
		return
	Sfx.at("door_close", v.global_position, -4.0)


func _board(p: Player, man: Npc, dt: float) -> void:
	var v := p.car
	var s := _seat(v)
	var gap := man.global_position.distance_to(v.global_position)
	if s == 0.0:
		if no_seat != v:
			no_seat = v
			Game.shout(man, "There's no seat for me.", 2.4)
		if gap > 55.0:
			Game.notice.emit("%s had no seat and walks back to the garage" % Helper.NAME)
			home()
		else:
			_idle(man)
		return
	var door := v.door_pos(_side(s))
	var off := Vector2(door.x - man.global_position.x, door.z - man.global_position.z).length()
	chase = chase + dt if Haul.pace(v) > 3.0 else 0.0
	if (off < 1.0 and Haul.pace(v) < 4.0) or chase > 2.5 or gap > 30.0: # nobody is left behind
		_get_in(v, s)
		return
	if off < 6.0: # straight there from here on
		trail.clear()
	var to := _after(man, door)
	if Garage.inside(man.global_position) or Warehouse.inside(man.global_position):
		Helper.doors(man, to)
		man.march(to, dt, 5.0)
	else:
		_go(man, to, 5.0, dt)


# ---------------------------------------------------------------- on foot

func _idle(man: Npc) -> void:
	moving = false
	man._move(Vector3.ZERO, 0.0, 0.016)
	man.human.play("idle")


## Where the player went: the nearest place they have been, and on from there. The goal itself once that is behind him.
func _after(man: Npc, goal: Vector3) -> Vector3:
	var best := -1
	var least := INF
	for i in trail.size():
		var high := absf(trail[i].y - man.global_position.y)
		var off := trail[i].distance_to(man.global_position) + high * 3.0 # nobody cuts under a stairway instead of going to its foot
		if high < 1.2 and off <= least:
			least = off
			best = i
	if best < 0:
		return goal
	if trail[best].distance_to(man.global_position) < 0.9:
		best += 1
	trail = trail.slice(mini(best, trail.size()))
	return goal if trail.is_empty() else trail[0]


func _follow(p: Player, man: Npc, dt: float) -> void:
	if Under.below(p.global_position) or Under.below(man.global_position):
		_below(p, man, dt)
		return
	if Bridges.near_(p.global_position) and Bridges.near_(man.global_position):
		_aloft(p, man, dt)
		return
	if squeezed:
		squeezed = false
		p.remove_collision_exception_with(man)
	if Rooftops.high(p) and p.global_position.y - man.global_position.y > 2.0:
		trail.clear()
		_idle(man)
		return
	var gap := man.global_position.distance_to(p.global_position)
	if gap < (2.1 if moving else 3.4):
		_idle(man)
		man._turn_to(p.global_position, dt)
		return
	moving = true
	var to := _after(man, p.global_position) if gap > 3.0 else p.global_position
	var lost := gap > 45.0 or absf(to.y - man.global_position.y) > 1.5 or (gap > 14.0 and man.stuck > 1.0)
	astray = astray + dt if lost else 0.0
	if lost:
		if not Game.world.crowd._visible(man.global_position) or gap > 60.0 or astray > 3.0:
			astray = 0.0
			man.global_position = p.global_position - p.forward() * 1.4
			man.velocity = Vector3.ZERO
			man.stuck = 0.0
			man.reset_physics_interpolation()
			trail.clear()
		else:
			_idle(man)
		return
	var speed := 5.6 if gap > 6.0 else 3.2 if gap > 3.6 else 1.7
	if Garage.inside(man.global_position) or Warehouse.inside(man.global_position): # stairs and doors, where the player has just been
		Helper.doors(man, to)
		man.march(to, dt, speed)
	else:
		_go(man, to, speed, dt)


## Up on our roof and over the bridges, where the player went. He takes his time on them, and has something to say about it.
func _aloft(p: Player, man: Npc, dt: float) -> void:
	spoke -= dt
	var gap := man.global_position.distance_to(p.global_position)
	if (gap < 1.2) != squeezed: # there is no room to walk round each other up there
		squeezed = gap < 1.2
		if squeezed:
			p.add_collision_exception_with(man)
		else:
			p.remove_collision_exception_with(man)
	if gap < (1.9 if moving else 3.0):
		_idle(man)
		man._turn_to(p.global_position, dt)
		return
	moving = true
	var to := _after(man, p.global_position) if gap > 2.0 else p.global_position
	var on := Bridges.on_one(man.global_position)
	if on and spoke <= 0.0 and not used.has("bridge"):
		used["bridge"] = true
		spoke = 12.0
		RoofTalk.danny(man, "bridge")
	astray = astray + dt if gap > 34.0 or absf(to.y - man.global_position.y) > 1.7 else 0.0
	if astray > 3.0:
		astray = 0.0
		trail.clear()
		_put(man, p.global_position - p.forward() * 1.2)
		return
	Helper.doors(man, to)
	man.march(to, dt, 1.15 if on else 5.0 if gap > 6.0 else 3.2 if gap > 3.6 else 1.7)


## Down in the subway: along the way the player went, up and down stairs, and through the doors before they shut.
func _below(p: Player, man: Npc, dt: float) -> void:
	var ride := Under.me.riding()
	var gap := man.global_position.distance_to(p.global_position)
	if ride:
		trail.clear()
		if ride.holds(man.global_position) < 0 and (ride.stop < 0 or ride.into > Train.DWELL - 3.6 or gap > 14.0):
			_put(man, p.global_position - p.forward() * 0.9)
			return
	if gap < (1.7 if moving else 2.8) and absf(man.global_position.y - p.global_position.y) < 1.6:
		_idle(man)
		man._turn_to(p.global_position, dt)
		return
	if Under.busy():
		_idle(man)
		return
	moving = true
	var to := _after(man, p.global_position) if gap > 2.2 and not ride else p.global_position
	astray = astray + dt if gap > 26.0 or absf(to.y - man.global_position.y) > 1.6 else 0.0
	if astray > 2.0 or gap > 45.0:
		astray = 0.0
		trail.clear()
		_put(man, p.global_position - p.forward() * 1.2)
		return
	man.march(to, dt, 5.6 if gap > 6.0 else 3.2 if gap > 3.6 else 1.7)


## Towards a place, round the car if that is in the way. True once he is there.
func _go(man: Npc, to: Vector3, speed: float, dt: float, near := 0.5) -> bool:
	var flat := (to - man.global_position) * Vector3(1, 0, 1)
	if flat.length() < near:
		return true
	if ways.over <= 0.0 and _caught(man, to, dt):
		return false
	if ways.over > 0.0: # on the fence
		man.human.position.y = ways.lift(dt)
		man.march(to, dt, 1.5)
		man.human.play("idle")
		var pull := sin(Time.get_ticks_msec() * 0.009) * 0.16 # hand over hand
		man.human.pose.lean = Vector3(0.35, 0, 0)
		man.human.arm("L", Vector3(-0.20, 1.62 + pull, -0.42), 1.0, {"fist": 0.9})
		if lift <= 0.0: # the other one holds whoever is on his shoulder
			man.human.arm("R", Vector3(0.20, 1.62 - pull, -0.42), 1.0, {"fist": 0.9})
		if ways.over <= 0.0:
			man.human.position.y = 0.0
			man.human.pose.lean = Vector3.ZERO
			man.human.free_arm("L")
			if lift <= 0.0:
				man.human.free_arm("R")
			ways.reset()
		return false
	var via := ways.next(man, to, dt)
	if via == to and is_instance_valid(car) and car.global_position.distance_to(man.global_position) < 20.0:
		via = _round(car, man.global_position, to)
	flat = (via - man.global_position) * Vector3(1, 0, 1)
	Helper.doors(man, via)
	if push > 0.0:
		push -= dt
		man.march(via, dt, speed)
		return false
	if ways.state == "none" and ways.climb(man, to):
		return false
	man._move(flat.normalized(), speed, dt)
	man._gait(speed)
	man._turn_to(man.global_position + flat, dt)
	if man.stuck > 0.9:
		man.stuck = 0.0
		push = 0.7
	return false


## Never stuck for long: he looks for another way, then climbs over whatever it is, and in the end he simply is on the other side of it.
func _caught(man: Npc, to: Vector3, dt: float) -> bool:
	var at := man.global_position
	var left := Vector2(at.x - to.x, at.z - to.z).length()
	if aim.distance_to(to) > 3.0 or left < nearest - 1.0:
		aim = to
		nearest = left
		vain = 0.0
	vain += dt
	if vain > (6.0 if not Game.world.crowd._visible(at) else 9.0): # walking up and down without getting there
		vain = 0.0
		nearest = 1e9
		var by := ways.room_near(man, to, 3.6)
		_put(man, by if by != Vector3.INF else to)
		return true
	if mark == Vector3.INF or Vector2(at.x - mark.x, at.z - mark.z).length() > 0.8:
		mark = at
		caught = 0.0
		tried = 0
		return false
	caught += dt
	if caught > 1.0 and tried == 0:
		tried = 1
		ways.reset()
		if not ways.fits(man, at): # in the middle of something
			var out := ways.room_near(man, at, 2.6, to)
			if out != Vector3.INF:
				_put(man, out)
				return true
	elif caught > 2.4 and tried == 1:
		tried = 2
		push = 0.0
		return ways.climb(man, to)
	elif caught > 5.0:
		var gap := (to - at) * Vector3(1, 0, 1)
		for far: float in [1.6, 2.6, 4.0, 6.0, 9.0]: # further along, past whatever it is
			if far > gap.length():
				break
			var on := at + gap.normalized() * far
			if ways.fits(man, on):
				_put(man, on)
				return true
		var by := ways.room_near(man, Vector3(to.x, to.y, to.z), 3.6)
		_put(man, by if by != Vector3.INF else to)
		return true
	return false


func _put(man: Npc, at: Vector3) -> void:
	man.global_position = at
	man.floor_y = at.y
	man.velocity = Vector3.ZERO
	man.stuck = 0.0
	man.reset_physics_interpolation()
	push = 0.0
	ways.over = 0.0
	ways.reset()
	mark = at
	caught = 0.0
	tried = 0


## The next corner to walk to, or the place itself when the car isn't in between.
static func _round(v: Vehicle, a: Vector3, b: Vector3) -> Vector3:
	var hw := float(v.d.half_width) + 0.20
	var hl := float(v.d.length) * 0.5 + 0.20
	var box := Rect2(-hw, -hl, hw * 2.0, hl * 2.0)
	var la := v.to_local(a)
	var lb := v.to_local(b)
	var s := Vector2(la.x, la.z)
	var e := Vector2(lb.x, lb.z)
	if box.has_point(e): # right against it, or half under it: as near as he gets
		if hw - absf(e.x) < hl - absf(e.y):
			e.x = (hw + 0.2) * (signf(e.x) if e.x != 0.0 else 1.0)
		else:
			e.y = (hl + 0.2) * signf(e.y)
		b = v.to_global(Vector3(e.x, 0, e.y))
	if not _cuts(box, s, e):
		return b
	var best := b
	var score := 1e9
	for c: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
		var q := c * Vector2(hw + 0.45, hl + 0.45)
		if q.distance_to(s) < 0.35 or _cuts(box, s, q):
			continue
		var far := s.distance_to(q) + q.distance_to(e) + (hw * 2.0 if _cuts(box, q, e) else 0.0)
		if far < score:
			score = far
			best = v.to_global(Vector3(q.x, 0, q.y))
	return best


static func _cuts(box: Rect2, a: Vector2, b: Vector2) -> bool:
	for i in range(1, 24):
		if box.has_point(a.lerp(b, i / 24.0)):
			return true
	return false


# ---------------------------------------------------------------- the work

## At home: they are tied there, and stay where they are.
static func _at_home(at: Vector3) -> bool:
	return Garage.holds(at) or Garage.in_yard(at, 1.0)


## Somebody the player put down, nearby, not loaded yet. In the garage and the yard only those who still have to be tied.
func _target(p: Player) -> Npc:
	var best: Npc = null
	var near := 1e9
	var mid := p.car.global_position if p.car else hand.man.global_position if Rooftops.high(p) else p.global_position # he stays below
	for n: Variant in Game.world.crowd.npcs:
		if not is_instance_valid(n) or n.state != Npc.S.DOWN or not (n.mine or n in hand.h.guests.squad) or n.held or n.guest or n.pinned or n.lies_in or n.rising >= 0.0 or n.has_meta("loaded") or n == hand.man or n.down_age < 1.2 or n.human.rag.is_empty():
			continue
		var at: Vector3 = n.lying_at()
		var gap := at.distance_to(mid)
		if gap > (FAR if n.struck else REACH) or absf(at.y - mid.y) > 1.8 or n.human.speed() > 0.7 or p.grab.who == n or (n.tied and _at_home(at)):
			continue
		if n.tied and _place(at).is_empty(): # tied already, and nowhere to put them
			continue
		gap = at.distance_to(hand.man.global_position) + (200.0 if n.tied else 0.0) # everybody is tied before the first one is carried
		if gap < near:
			near = gap
			best = n
	return best


func _begin(n: Npc) -> void:
	job = {"n": n, "stage": "go", "t": 0.0, "age": 0.0, "far": n.lying_at().distance_to(car.global_position) if car else 0.0}
	if n.struck and not n.tied:
		Game.shout(hand.man, "I'll get them.", 2.2)
	push = 0.0
	ways.reset()
	hand.man.stuck = 0.0


## Where they fit: the bed, the trunk or the back seat.
func _place(at: Vector3) -> Dictionary:
	if car == null or car.global_position.distance_to(at) > FAR + 10.0:
		return {}
	var haul := Game.world.player.haul
	var parts: Array = car.visual.data.parts.map(func(q: Dictionary) -> String: return q.name)
	var list: Array[Dictionary] = []
	if car.d.has("bed"):
		list.append({"where": "bed", "parts": []})
	elif car.d.has("hold"):
		list.append({"where": "back", "parts": car.d.parts.filter(func(q: Dictionary) -> bool: return q.kind != "door").map(func(q: Dictionary) -> String: return q.name)})
	if car.d.has("bench") and haul._aboard(car, "front").is_empty() and not _riders(car).any(func(n: Npc) -> bool: return n.seat >= 2.0):
		list.append({"where": "seat", "parts": ["door_r"] if "door_r" in parts else ["door_f"] if "door_f" in parts else []})
	for q in list:
		q.node = car
		q.no = haul._free_place(q)
		if q.no >= 0:
			return q
	return {}


## Where he stands to load.
func _stand_at(q: Dictionary) -> Vector3:
	var end := float(car.d.length) * 0.5
	if q.where == "seat":
		return car.to_global(Vector3(float(car.d.half_width) + 0.55, 0, float(car.d.bench[1])))
	return car.to_global(Vector3(0, 0, end + 0.60))


func _done() -> void:
	_stand(false)
	_let_down()
	job = {}
	trail.clear()


func _work(p: Player, man: Npc, dt: float) -> void:
	var n: Variant = job.n
	job.t += dt
	job.age += dt
	var mine: bool = job.stage in ["carry", "open", "shut"]
	if not is_instance_valid(n) or n.state != Npc.S.DOWN or n.rising >= 0.0 or n.guest or (n.held and not mine):
		_done()
		return
	if p.car and p.car.global_position.distance_to(man.global_position) > maxf(38.0, float(job.far) + 15.0): # the player has driven off: he gets it done and is in the car
		_hurry(p, n)
		return
	match job.stage:
		"go":
			if _go(man, n.lying_at(), 5.8 if job.far > REACH else 4.8, dt, 0.35 if not ways.reach(man, man.global_position, n.lying_at()) else 0.85 if job.age < 6.0 else 1.6):
				job.t = 0.0
				job.stage = "tie"
			elif job.age > 40.0:
				n.set_meta("loaded", true)
				_done()
		"tie":
			man._move(Vector3.ZERO, 0.0, dt)
			man._turn_to(n.lying_at(), dt)
			_stand(true)
			if job.t > (0.5 if n.tied else TIE):
				if not n.tied:
					p.grab.tie(n)
				_stand(false)
				var q := _place(n.lying_at())
				var next := _target(p)
				if (next and not next.tied) or _at_home(n.lying_at()):
					_done()
				elif q.is_empty():
					_no_room(man)
					_done()
				else:
					job.at = q
					_shoulder(n)
					job.stage = "carry"
					job.t = 0.0
		"carry":
			if not is_instance_valid(car):
				_done()
				return
			if _go(man, _stand_at(job.at), 4.2 if job.far > REACH else 3.5, dt) or job.t > 25.0 + float(job.far) * 0.5:
				if Haul.pace(car) < 1.0:
					job.stage = "open"
					job.t = 0.0
					if not p.haul._is_open(job.at):
						p.haul._open(job.at, true)
		"open":
			man._move(Vector3.ZERO, 0.0, dt)
			man.human.play("idle")
			if not is_instance_valid(car):
				_done()
				return
			man._turn_to(car.global_position, dt)
			if job.t > 0.5:
				job.at.no = p.haul._free_place(job.at)
				if job.at.no < 0: # the player was quicker
					job.at = _place(man.global_position)
					if job.at.is_empty():
						_no_room(man)
						_done()
					else:
						job.stage = "carry"
					return
				_lay(p, n)
				job.stage = "shut"
				job.t = 0.0
		"shut":
			man.human.play("idle")
			if job.t > 0.9:
				if is_instance_valid(car) and not job.at.parts.is_empty():
					p.haul.open_part(car, job.at.parts[0], false)
				_done()


func _lay(p: Player, n: Npc) -> void:
	lift = 0.0
	hand.man.human.free_arm("R")
	p.haul._lay(n, job.at, job.at.no)


func _no_room(man: Npc) -> void:
	if car and full != car and car.global_position.distance_to(man.global_position) < 40.0:
		full = car
		Game.shout(man, "The car's full.", 2.4)


func _hurry(p: Player, n: Npc) -> void:
	if not n.tied:
		p.grab.tie(n)
	if n.lies_in == null and not _at_home(n.lying_at()):
		job.at = _place(car.global_position)
		if job.at.is_empty():
			_let_down()
		else:
			_lay(p, n)
	_stand(false)
	job = {}
	var s := _seat(p.car)
	if s > 0.0:
		_get_in(p.car, s)


## Down on his haunches with both hands on the rope, and up again.
func _stand(low: bool) -> void:
	var b := hand.man.human
	b.pose.stand = 1.0 if low else 0.0
	b.pose.hips = Vector3(0, -0.40, -0.12) if low else Vector3.ZERO
	b.pose.lean = Vector3(0.75, 0, 0) if low else Vector3.ZERO
	if low:
		b.play("idle")
		var s := sin(Time.get_ticks_msec() * 0.011) * 0.05
		b.arm("L", Vector3(-0.12 + s, 0.34, -0.55), 1.0, {"fist": 0.6})
		b.arm("R", Vector3(0.12 - s, 0.34, -0.55), 1.0, {"fist": 0.6})
	else:
		b.pose.ik.clear()


## Over his shoulder, the way the player carries them.
func _shoulder(n: Npc) -> void:
	_place_anchor()
	from = Limp.read(n.human.sk, n.human.parts_in(anchor.global_transform))
	n.human.attach(anchor)
	n.human.pose.in_frame = Limp.build(n.human.sk, from)
	n.hold(true)
	lift = 0.001
	Sfx.at(Sfx.rand("step", 6), hand.man.global_position, -6.0, 0.7, 4.0)


## Whoever he carries slides off his shoulder.
func _let_down() -> void:
	if lift <= 0.0:
		return
	lift = 0.0
	var n: Variant = job.get("n")
	if is_instance_valid(n) and n.lies_in == null and n.held and not n.human.rag.is_empty():
		n.hold(false)
		n.down_age = 0.0
		n.human.release(Vector3.UP * 0.2)
	if is_instance_valid(hand.man):
		hand.man.human.free_arm("R")


func _place_anchor() -> void:
	anchor.global_transform = hand.man.get_global_transform_interpolated()


func _process(dt: float) -> void:
	if lift <= 0.0 or job.is_empty() or not is_instance_valid(job.n) or not is_instance_valid(hand.man):
		return
	lift = minf(1.0, lift + dt / 0.6)
	_place_anchor()
	var n: Npc = job.n
	var step := sin(Time.get_ticks_msec() * 0.008) if hand.man.velocity.length() > 0.5 else 0.0
	var to := Limp.bound(n.human.sk, Limp.sided(n.human.sk, Limp.shoulder(Vector3(0.24, 1.50, 0.0), step, absf(step) * 0.02)), 0.02)
	n.human.pose.in_frame = Limp.build(n.human.sk, Limp.blend(from, to, smoothstep(0.0, 1.0, lift)))
	hand.man.human.arm("R", Vector3(0.20, 1.26, -0.30), lift, {"fist": 0.55, "dir": Vector3(-0.1, 0.35, -1.0), "palm": Vector3(-0.8, -0.6, 0), "pole": Vector3(0.75, -1.0, 0.25)})
