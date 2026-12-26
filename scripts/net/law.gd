class_name Law extends Node
## The police with several Nicks about. Every PC runs the police that are after its own player; what is in here makes the others see the
## same checkpoints and barriers, puts a crime down to whoever did it, and hands an officer to the PC of the one he is after.
const OUT := "A raid at the garage. The locks hold for about %d seconds. Drive home if you want to help"
static var me: Law
var net: Net
var blame := 0                   # whose blow is being worked out right now
var clock := 0.0
var told_checks := ""
var again := 0.0
var ups := {}                    # checkpoint -> [ids of the officers, ids of the cars], put up on another PC
var in_way := 0.0


func _enter_tree() -> void:
	me = self


func _exit_tree() -> void:
	if me == self:
		me = null


func _ready() -> void:
	process_physics_priority = 93
	net.told.connect(_told)
	net.left.connect(func(who: int) -> void:
		for c in Game.world.police.checks:
			if is_instance_valid(c) and c.opts.get("from", 0) == who:
				c.opts.from = 0 # stays where it is, and is looked after here from now on
				c.age = 300.0)


# ---------------------------------------------------------------- whose doing it was

## True when what is being reported now was somebody else's doing: they hear about it, and nothing happens here.
func blamed(what: String, a: Array) -> bool:
	if blame == 0 or blame == net.id:
		return false
	net.tell(blame, what, a)
	return true


## Runs f with everything it reports put down to somebody.
func by(who: int, f: Callable) -> void:
	var was := blame
	blame = who
	f.call()
	blame = was


## Somebody shown here takes fright at something I did: worked out where he is.
func frighten(n: Npc, report: float) -> void:
	var e := net.share.ent(n)
	if e and e.owner != net.id:
		net.tell(e.owner, "fright", [e.id, report])


# ---------------------------------------------------------------- checkpoints

static func key(c: Checkpoint) -> int:
	return hash(Vector2i(c.global_position.x, c.global_position.z))


func _find(k: int) -> Checkpoint:
	for c in Game.world.police.checks:
		if is_instance_valid(c) and key(c) == k:
			return c
	return null


## One of the officers or cars of a checkpoint that is needed here just now.
func needed(node: Node3D) -> bool:
	for c in Game.world.police.checks:
		if is_instance_valid(c) and c.live and (node is Npc and node in c.men or node is Vehicle and node in c.cars):
			return c.state in ["walk", "open", "badge"]
	return false


func went_up(c: Checkpoint) -> void:
	var s := net.share
	net.tell(0, "check up", [key(c), c.men.map(func(n: Npc) -> int: return s.number(n)), c.cars.map(func(v: Vehicle) -> int: return s.number(v))])


## Officers and cars that another PC has put there.
func staff(c: Checkpoint) -> void:
	var u: Array = ups.get(key(c), [])
	if u.is_empty() or c.men.size() + c.cars.size() >= u[0].size() + u[1].size():
		return
	var men: Array[Npc] = []
	var cars: Array[Vehicle] = []
	for id: int in u[0]:
		var e: Ent = net.share.ents.get(id)
		if e and is_instance_valid(e.node):
			men.append(e.node)
	for id: int in u[1]:
		var e: Ent = net.share.ents.get(id)
		if e and is_instance_valid(e.node):
			cars.append(e.node)
	if men.size() == u[0].size(): # the first is the one who walks round, so all or nobody
		c.men = men
		c.cars = cars


## Two PCs put the same one up in the same moment: the lower number's stays, ours goes.
func _twice(k: int, his: Array) -> void:
	var c := _find(k)
	if c == null or not c.live:
		return
	var mine := (c.men + c.cars as Array).filter(func(q: Variant) -> bool: return is_instance_valid(q) and not q.ghost and net.share.number(q) not in his)
	if mine.is_empty() or his.is_empty():
		return
	for q: Variant in mine:
		if q is Vehicle:
			if not (q.is_player or q.hitched or q.ai):
				Game.world.traffic.remove(q)
		elif q.state != Npc.S.DOWN:
			Game.world.crowd.npcs.erase(q)
			q.queue_free()
	c.men.clear()
	c.cars.clear()


## Whoever else is close enough to see it. 0 when nobody is.
func near(at: Vector3, reach := 190.0) -> int:
	for who: int in net.nicks:
		var n: Nick = net.nicks[who]
		if not n.buf.is_empty() and n.where().distance_to(at) < reach:
			return who
	return 0


## I drive off and somebody else is still there: what was mine is theirs now. True when it was handed over.
func leave_to(c: Checkpoint) -> bool:
	var who := near(c.global_position)
	if who == 0:
		return false
	for q: Variant in c.men + c.cars:
		if is_instance_valid(q) and not q.ghost:
			var e := net.share.ent(q)
			if e:
				net.share.give(e, who, "check")
	return true


func _physics_process(dt: float) -> void:
	if Game.world == null or Game.world.police == null or Game.world.player == null:
		return
	clock -= dt
	again -= dt
	if clock > 0.0:
		return
	clock = 0.5
	var list := []
	for c in Game.world.police.checks:
		if is_instance_valid(c) and c.opts.get("from", 0) == 0:
			var o: Dictionary = {}
			for q: String in c.opts:
				if c.opts[q] is bool or c.opts[q] is String:
					o[q] = c.opts[q]
			list.append([c.global_position, c.way, o, c.spent])
	var s := str(list)
	if s != told_checks or again <= 0.0:
		told_checks = s
		again = 6.0
		net.tell(0, "checks", list)
		for c in Game.world.police.checks:
			if is_instance_valid(c) and c.live and not c.men.is_empty() and c.men.all(func(n: Variant) -> bool: return is_instance_valid(n)) and not c.men[0].ghost:
				went_up(c)
	_blocks(0.5)


func _checks(from: int, list: Array) -> void:
	var u := Game.world.police
	var there := {}
	for a: Array in list:
		var k := hash(Vector2i(a[0].x, a[0].z))
		there[k] = true
		var c := _find(k)
		if c == null:
			var o: Dictionary = a[2].duplicate()
			o.from = from
			c = u.place_check(a[0], a[1], o)
		if a[3] and not c.spent:
			_over(c)
	for c in u.checks.duplicate():
		if is_instance_valid(c) and c.opts.get("from", 0) == from and not there.has(key(c)):
			u.checks.erase(c)
			if c.live:
				c._down()
			c.queue_free()


## It broke up because of somebody else: nothing here is anybody's fault.
func _over(c: Checkpoint) -> void:
	c.spent = true
	c.state = "over"
	for n: Variant in c.men:
		if is_instance_valid(n) and not n.ghost:
			n.keep = false


# ---------------------------------------------------------------- standing in their way

## Parked across the nose of a police car that is after somebody: a word first, and then it is his problem too.
func _blocks(dt: float) -> void:
	var p := Game.world.player
	var hit := false
	if p.car and p.rides < 0 and p.car.linear_velocity.length() < 1.5 and Game.wanted == 0 and not (Badge.here() and p.car.is_police):
		for v: Variant in Game.world.traffic.cars:
			if is_instance_valid(v) and v.ghost and v.is_police and v.police_lights and v.engine_on and v.linear_velocity.length() < 1.2:
				var l: Vector3 = v.to_local(p.car.global_position)
				if l.z < 0.0 and l.z > -(float(v.d.length) * 0.5 + float(p.car.d.length) * 0.5 + 2.2) and absf(l.x) < float(v.d.half_width) + float(p.car.d.length) * 0.5:
					hit = true
	if not hit:
		in_way = maxf(0.0, in_way - dt)
		return
	if in_way < 1.5 and in_way + dt >= 1.5:
		Game.notice.emit("You are in the way of a police car. Move, or they come after you too")
	in_way += dt
	if in_way > 5.0:
		in_way = 0.0
		Game.set_wanted(1)
		Game.notice.emit("You kept a police car from getting through")


# ---------------------------------------------------------------- a raid

## Everybody hears of it, wherever they are.
func raid(what: String, seconds: float) -> void:
	if what == "start" and not (Warehouse.inside(Game.player_pos()) or Garage.inside(Game.player_pos())):
		Game.notice.emit(OUT % roundi(seconds))
	net.tell(0, "raid", [what, seconds])


## A policeman in the building goes for whichever Nick he sees first.
func storm(n: Npc) -> bool:
	for who: int in net.nicks:
		var k: Nick = net.nicks[who]
		if k.down or k.car or k.wanted == 0 or absf(k.at.y - n.global_position.y) > 1.0:
			continue
		var gap := k.at.distance_to(n.global_position)
		if gap < 9.0 and gap < n.dist_to_player() and (gap < 2.0 or Game.world.police._open(n.global_position, k.at)):
			n.led = false
			n.state = Npc.S.PURSUE
			var e := net.share.ent(n)
			if e:
				net.share.give(e, who, "hit")
			return true
	return false


# ---------------------------------------------------------------- what the others say

func _told(from: int, what: String, a: Array) -> void:
	if Game.world == null or Game.world.player == null or net.ledger == null:
		return
	match what:
		"crime":
			Game.crime(a[0], a[1])
		"heat":
			Game.add_heat(a[0])
		"fright":
			var e: Ent = net.share.ents.get(a[0])
			if e and e.owner == net.id and is_instance_valid(e.node) and not e.car:
				if a[1] > 0.0:
					e.node.set_meta("saw", from)
				e.node.panic(a[1])
		"trestle":
			if Game.player_pos().distance_to(a[0]) < 260.0:
				Game.world.police._barrier(a[0], a[1], false)
		"checks":
			_checks(from, a)
		"check up":
			ups[a[0]] = [a[1], a[2]]
			if from < net.id:
				_twice(a[0], a[1] + a[2])
		"check spent":
			var c := _find(a[0])
			if c and not c.spent:
				_over(c)
		"known car":
			var v := net.share.vehicle(a[0])
			if v:
				Game.world.police.board[v.get_instance_id()] = a[1]
		"raid":
			var home := Warehouse.inside(Game.player_pos()) or Garage.inside(Game.player_pos())
			if a[0] == "start":
				Game.say("RADIO", "Units at the tow yard on Mercer. Going in.", 3.4)
				Game.notice.emit("A raid. They are at the yard door. Get out over the roof, or stand with the others" if home else OUT % roundi(a[1]))
			elif home:
				Game.set_wanted(maxi(2, Game.wanted))
