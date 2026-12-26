class_name Aloft extends Node
## Danny on the roof, while nothing calls him: at the lookout when he was sent there, and by the fire when he has nothing to do. Work, orders and
## a raid come first; then he takes the stairs down again.
const FOOT := Vector2(20.4, 11.4)                       # upstairs, where the way to the roof begins
const UP: Array[Vector2] = [Vector2(20.9, 9.0), Vector2(20.9, 7.1), Vector2(26.2, 7.1), Vector2(26.9, 7.1), Vector2(26.9, 9.0)]
static var me: Aloft
var hand: Helper
var way: Array = []
var goal := ""                              # "watch" or "fire"
var there := false
var t := 0.0
var spoke := 20.0
var bored := 0.0                            # how long he has had nothing to do


func _init(helper: Helper) -> void:
	hand = helper
	me = self


func _exit_tree() -> void:
	if me == self:
		me = null


## Where he would like to be now.
func wanted(dt := 0.0) -> String:
	if not Helper.hired() or hand.h.guests.raid > 0.0 or Blackout.is_on() or Game.wanted > 0 and goal != "watch":
		return ""
	if Lookout.built() and Lookout.book().danny:
		return "watch"
	bored += dt
	return "fire" if Hangout.built() and bored > 25.0 else ""


static func spot(what: String) -> Vector3:
	return RoofSet.at(Lookout.DANNY.x, Lookout.DANNY.y) if what == "watch" else Hangout.danny_spot()


## The stairs and the roof, from wherever he is.
func _way_to(what: String) -> Array:
	var man := hand.man
	var out: Array = []
	if man.global_position.y < Warehouse.ROOF - 1.2:
		out = Helper._between(man.global_position, Warehouse.at(FOOT.x, FOOT.y, Warehouse.HIGH))
		out.append_array(UP.map(func(q: Vector2) -> Vector3: return Warehouse.at(q.x, q.y, Warehouse.ROOF)))
	var to := spot(what)
	out.append_array(over(man.global_position if out.is_empty() else out[-1], to))
	return out


## Across the roof, round the hut.
static func over(from: Vector3, to: Vector3) -> Array:
	var a := Warehouse.uv(from)
	var b := Warehouse.uv(to)
	var out: Array = []
	if a.y > 8.2 and b.y < 6.0 or a.y < 6.0 and b.y > 8.2:
		var lane := 29.3
		out = [RoofSet.at(lane, 9.0), RoofSet.at(lane, 5.2)] if a.y > b.y else [RoofSet.at(lane, 5.2), RoofSet.at(lane, 9.0)]
	out.append(to)
	return out


func start(what: String) -> void:
	goal = what
	there = false
	t = 0.0
	hand.work.pause()
	hand.stage = "roof"
	way = _way_to(what)


## Down to where he belongs, quicker when it matters.
func down() -> void:
	there = false
	goal = ""
	if Hangout.built():
		Hangout.me.danny_leaves()
	bored = 0.0
	rise(hand.man)
	hand.side._stand(false)
	hand.man.human.arm("L", Vector3.ZERO, 0.0)
	hand.man.human.arm("R", Vector3.ZERO, 0.0)
	var man := hand.man
	var back: Array = []
	if man.global_position.y > Warehouse.ROOF - 1.2:
		back = over(man.global_position, RoofSet.at(UP[-1].x, UP[-1].y))
		var steps := UP.duplicate()
		steps.reverse()
		back.append_array(steps.map(func(q: Vector2) -> Vector3: return Warehouse.at(q.x, q.y)))
		back.append(Warehouse.at(FOOT.x, FOOT.y, Warehouse.HIGH))
	back.append_array(Helper._between(Warehouse.at(FOOT.x, FOOT.y, Warehouse.HIGH) if not back.is_empty() else man.global_position, Helper.POST))
	hand.way = back
	hand.stage = "home"


func tick(dt: float) -> void:
	var man := hand.man
	var want := wanted()
	if hand.busy() or want != goal or goal == "fire" and hand.work.waiting():
		if want != "" and not hand.busy() and man.global_position.y > Warehouse.ROOF - 0.5: # from one to the other
			goal = want
			there = false
			way = _way_to(want)
		else:
			down()
		return
	spoke -= dt
	if not there:
		t += dt
		var before := way.size()
		if hand._walk(man, way, 2.6, dt):
			there = true
			t = 0.0
		elif way.size() != before:
			t = 0.0
		elif t > 30.0: # caught on something
			t = 0.0
			man.global_position = way[0]
			man.reset_physics_interpolation()
		return
	t += dt
	if goal == "watch":
		_on_watch(man, dt)
	else:
		Hangout.me.danny(man, dt)


func _on_watch(man: Npc, dt: float) -> void:
	var away := RoofSet.at(36.6, 0.0) + Vector3(0, 0, -6)
	man._turn_to(away, dt)
	if Lookout.asleep():
		sit(man, RoofSet.at(Lookout.STOOL.x, Lookout.STOOL.y), 0.0, 0.70)
		man.human.pose.lean = Vector3(0.34 + sin(t * 1.3) * 0.03, 0, 0.10)
		man.human.pose.head_look = Vector2(-0.5, 0.2)
		if spoke <= 0.0:
			spoke = 7.0
			Sfx.at("breath", man.global_position + Vector3.UP * 0.6, -8.0, 0.6, 3.0)
		return
	rise(man)
	hand.side._stand(false)
	man.human.play("idle")
	var up := fmod(t, 16.0) < 11.0 # he has small ones of his own, held up most of the time
	man.human.arm("R", Vector3(0.08, 1.58, -0.22), 1.0 if up else 0.0, {"fist": 0.6})
	man.human.arm("L", Vector3(-0.08, 1.58, -0.22), 1.0 if up else 0.0, {"fist": 0.6})
	if spoke <= 0.0 and man.dist_to_player() < 12.0:
		spoke = 45.0 + randf() * 40.0
		RoofTalk.danny(man, "watch")


# ---------------------------------------------------------------- on a seat

## Puts somebody on something to sit on, that high above the floor.
static func sit(n: Npc, at: Vector3, yaw: float, high: float) -> void:
	var u := n.human
	n.velocity = Vector3.ZERO
	n.global_position = at
	n.facing = yaw
	n.rotation.y = yaw
	if u.pose.sit < 1.0:
		n.set_meta("stood", true)
		u.play("sit", 0.6, 0.0)
		u.ap.advance(0.0)
		u.pose.sit = 1.0
		u.pose.ik.clear()
		n.reset_physics_interpolation()
	u.position.y = high - 0.46


static func rise(n: Npc) -> void:
	var u := n.human
	if u.pose.sit == 0.0 or not n.has_meta("stood"):
		return
	n.remove_meta("stood")
	u.position = Vector3.ZERO
	u.pose.sit = 0.0
	u.pose.lean = Vector3.ZERO
	u.pose.head_look = Vector2.ZERO
	u.play("idle")
