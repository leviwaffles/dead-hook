class_name Share extends Node
## Who works out what. Every PC runs the streets round its own player; each person and vehicle has one owner, whose word goes, and is a
## guest ("ghost") on the others. What somebody is about to touch is handed to them first, so to the hands it is always their own.
const SEE := 215.0               # what is this near to somebody is shown to them
const LOSE := 245.0
const TOGETHER := 190.0          # this near to each other, one of them keeps the streets filled for all
const ANIMS := ["idle", "look", "walk", "walk_fast", "walk_slow", "walk_cool", "walk_f", "run", "run_f", "sprint", "sit", "crouch", "angry", "phone"]
const INNER := ["out_for", "down_age", "restless", "pace", "timer", "mine", "struck", "pinned", "reported_heat", "spoke", "nick", "then", "him", "led", "keep", "role"]
const METAS := ["file", "loaded", "told", "regular", "left", "job", "under"]
const FIXED := {1: "own", 2: "tow", 4: "spare"} # everybody always has these, however far off
const OWN := 1
const TOW := 2
const SPARE := 4

var net: Net
var ents := {}                   # number -> Ent
var of := {}                     # node instance -> Ent
var clock := 0.0
var fast := 0
var ground := Node3D.new()       # what lies in the street is fixed to this
var bones := PackedInt32Array()
var gone := {}                   # numbers of what was taken off the streets for good: when
var stats := {"own": 0, "want": 0, "no": 0, "clash": 0, "jump": 0.0, "jumps": 0, "err": [], "give": 0}
var waiting := {}                # asked for, with what to do once it is ours


func _ready() -> void:
	process_physics_priority = -10
	add_child(ground)


func _exit_tree() -> void:
	for e: Ent in ents.values():
		if is_instance_valid(e.node):
			e.node.set("ghost", false)


# ---------------------------------------------------------------- questions the rest of the game asks

static func here() -> Share:
	return Net.me.share if Net.me else null


## Nobody nearby with a lower number: this PC fills the streets.
static func leads() -> bool:
	if Net.me == null:
		return true
	if not Net.me.hosting and (not Net.me.nicks.has(1) or Net.me.nicks[1].buf.is_empty()): # just come in: first see who is about
		return false
	var pp := Game.player_pos()
	for n: Nick in Net.me.nicks.values():
		if n.where().y < Under.DEEP and pp.y > Under.DEEP: # he is below, where the streets stand still
			continue
		if n.id < Net.me.id and n.where().distance_to(pp) < TOGETHER and not n.buf.is_empty():
			return false
	return true


## How full the streets may be, from 1 down to 0.45. Alone it is always 1: this only looks at the picture while others are in the same place, where four people's worth of things
## happen at once. It is taken back before the picture drops under 60, and given again once there is room.
static func room() -> float:
	if Net.me == null or Net.me.share == null:
		return 1.0
	var r: float = Net.me.share.thin
	for who: int in Net.me.nicks:
		var n: Nick = Net.me.nicks[who]
		if not n.buf.is_empty() and n.where().distance_to(Game.player_pos()) < TOGETHER:
			r = minf(r, float(Net.me.share.thins.get(who, 1.0)))
	return r


var thin := 1.0                            # what this PC can take
var thins := {}                            # and what the others have said about theirs
var thin_t := 0.0

func _strain(dt: float) -> void:
	thin_t += dt
	if thin_t < 2.0 or DisplayServer.get_name() == "headless":
		return
	thin_t = 0.0
	var was := thin
	var fps := Engine.get_frames_per_second()
	var cap := minf(Engine.max_fps if Engine.max_fps > 0 else 1000.0, DisplayServer.screen_get_refresh_rate() if DisplayServer.window_get_vsync_mode() != DisplayServer.VSYNC_DISABLED and DisplayServer.screen_get_refresh_rate() > 0.0 else 1000.0)
	var lots := minf(64.0, cap - 2.0)
	if not near_others(Game.player_pos(), TOGETHER) or not DisplayServer.window_is_focused() and not Settings.user_args.has("test"):
		thin = minf(1.0, thin + 0.1)
	elif fps < lots:
		thin = maxf(0.45, thin - 0.15)
	elif fps > minf(69.0, cap - 1.0):
		thin = minf(1.0, thin + 0.05)
	if not is_equal_approx(was, thin):
		net.tell(0, "thin", [thin])


## Somebody else is this near.
static func near_others(at: Vector3, gap: float) -> bool:
	if Net.me == null:
		return false
	for n: Nick in Net.me.nicks.values():
		if not n.buf.is_empty() and n.where().distance_to(at) < gap:
			return true
	return false


## Not for this PC to take away.
static func minds(node: Node3D, gap: float) -> bool:
	return Net.me != null and (bool(node.get("ghost")) or near_others(node.global_position, gap))


func ent(node: Node) -> Ent:
	return of.get(node.get_instance_id())


func vehicle(id: int) -> Vehicle:
	var e: Ent = ents.get(id)
	return e.node as Vehicle if e and is_instance_valid(e.node) and e.car else null


## A number for what somebody or something can lie in: a vehicle, the wagon, or a dumpster by its place.
const WAGON := 3
func ref_of(node: Node3D) -> int:
	if not is_instance_valid(node):
		return 0
	if node is Wagon:
		return WAGON
	if node is Dumpster:
		return 0x80000000 | (hash((node.global_position * 10.0).round()) & 0x3fffffff)
	if node is Vehicle:
		var e := ent(node)
		return e.id if e else _add(node).id
	return 0


func holder(ref: int) -> Node3D:
	if ref == WAGON:
		return Wagon.mine if is_instance_valid(Wagon.mine) and Wagon.mine.is_inside_tree() else null
	if ref & 0x80000000:
		for d in get_tree().get_nodes_in_group("dumpsters"):
			if not d is Wagon and d.is_visible_in_tree() and ref_of(d) == ref:
				return d
		return null
	return vehicle(ref)


func mine(node: Node) -> bool:
	var e := ent(node)
	return e == null or e.owner == net.id


## How far behind the others are shown on foot: long enough that a lost packet does not show.
func behind(_who: int) -> float:
	return 75.0 + net.jitter_ms * 1.2


# ---------------------------------------------------------------- numbers

static func spot_id(k: Vector2i, i: int) -> int:
	return 0x40000000 | ((k.x + 32) << 15) | ((k.y + 32) << 9) | i


static func bike_id(s: Vector3i) -> int:
	return 0x20000000 | ((s.x + 32) << 15) | ((s.y + 32) << 9) | s.z


## The number of anything, given out now if it has none yet.
func number(node: Node3D) -> int:
	var e := ent(node)
	return e.id if e else _add(node).id


func _number(v: Node3D) -> int:
	var tr := Game.world.traffic
	if v == tr.tow:
		return TOW
	if v == tr.spare:
		return SPARE
	if v is Vehicle and v.keep and v.has_meta("mine") and v.kind == "crewcab" and not ents.has(OWN):
		return OWN
	if v.has_meta("spot"):
		var s: Variant = v.get_meta("spot")
		return spot_id(s[0], s[1]) if s is Array else bike_id(s)
	return randi_range(100, 0x1fffffff)


## Parked where the city put it and never touched: everybody has the same one there, and nobody needs to hear about it.
static func plain(v: Vehicle) -> bool:
	if not v.has_meta("spot") or v.stolen or v.driver != null or v.hitched or v.alarm > 0.0 or not v.locked:
		return false
	if not v.has_meta("home"):
		v.set_meta("home", [v.global_position, v.hp])
	var h: Array = v.get_meta("home")
	return v.linear_velocity.length() < 1.0 and (h[0] as Vector3).distance_to(v.global_position) < 0.4 and v.hp == h[1]


# ---------------------------------------------------------------- upkeep, ten times a second

func met(who: int) -> void:
	if net.nicks.has(who) or Game.world == null or net.ledger == null: # until then it is the city behind the title
		return
	var n := Nick.new()
	Game.world.add_child(n)
	n.setup(who, net.cards[who])
	net.nicks[who] = n


func _physics_process(dt: float) -> void:
	if Game.world == null or Game.world.player == null or not net.ready_ or net.ledger == null:
		return
	for who: int in net.cards:
		if who != net.id and not net.nicks.has(who):
			met(who)
	clock -= dt
	if clock <= 0.0:
		clock = 0.1
		_sweep()
		_still()
		_reach()
	if fast % 120 == 0 and Settings.user_args.has("lan") and Settings.user_args.has("trace"):
		print("     [%.0f] me %s car %s rides %d ents %d mine %d" % [Net.now() / 1000.0, Game.player_pos().round(), Game.world.player.car != null, Game.world.player.rides, ents.size(), ents.values().filter(func(e: Ent) -> bool: return e.owner == net.id).size()])
	fast += 1
	_strain(dt)
	if fast % 2 == 0:
		_say()


func _sweep() -> void:
	var tr := Game.world.traffic
	for v: Variant in tr.cars:
		if is_instance_valid(v) and not of.has(v.get_instance_id()) and not plain(v):
			_add(v)
	for v: Variant in tr.cars:
		if not is_instance_valid(v) or not v.has_meta("ent"):
			continue
		if net.hosting:
			var k := kept(v)
			if k != v.get_meta("told_kept", []):
				v.set_meta("told_kept", k)
				net.tell(0, "kept", [v.get_meta("ent"), k])
		elif v.has_meta("kept"):
			_keep(v, v.get_meta("kept"))
	for n: Variant in Game.world.crowd.npcs:
		if is_instance_valid(n) and not of.has(n.get_instance_id()) and not _rides(n) and not n.guest:
			_add(n)
	for key: int in ents.keys():
		var e: Ent = ents[key]
		if not is_instance_valid(e.node) or e.node.is_queued_for_deletion() or (not e.car and (_rides(e.node) or e.node.guest)): # taken away here, or he got into a car and belongs to that now
			_drop(e)
			continue
		if e.owner != net.id:
			continue
		var at := _at(e)
		var best := 0
		var gap := 1e9
		for who: int in net.nicks:
			var n: Nick = net.nicks[who]
			if n.buf.is_empty():
				continue
			var far := n.where().distance_to(at)
			if far < gap:
				gap = far
				best = who
			if (far < SEE or FIXED.has(e.id)) and not e.seen.has(who):
				e.seen[who] = true
				net.tell(who, "born", [_words(e)])
			elif far > LOSE and e.seen.has(who) and not FIXED.has(e.id):
				e.seen.erase(who)
				net.tell(who, "gone", [e.id, e.epoch, false])
		var own := Game.player_pos().distance_to(at)
		if Under.rests() and at.y > -4.0 and best != 0 and net.nicks[best].where().y > Under.DEEP: # it stands still here, but not for him
			if not _busy(e) and gap < SEE:
				_rouse(e.node)
				give(e, best)
				continue
		if best != 0 and not FIXED.has(e.id) and own > (100.0 if e.car else 60.0) and gap < own - 25.0 and not _busy(e):
			give(e, best)
			continue
		if not e.seen.is_empty():
			_changes(e)


## Every few seconds: is what I see as yours still there? Somebody who comes and goes at the edge can miss a word.
var asked_t := 0.0
func _still() -> void:
	if Net.now() - asked_t < 2500.0:
		return
	asked_t = Net.now()
	var l := {}
	for e: Ent in ents.values():
		if e.owner != net.id and Net.now() - e.given > 2500.0:
			if not net.nicks.has(e.owner):
				continue
			if not l.has(e.owner):
				l[e.owner] = PackedInt64Array()
			l[e.owner].append(e.id)
	for who: int in l:
		net.tell(who, "still", [l[who]])


func _not(from: int, ids: PackedInt64Array) -> void:
	var none := PackedInt64Array()
	var moved := {}
	for id in ids:
		var e: Ent = ents.get(id)
		if e == null or not is_instance_valid(e.node):
			none.append(id)
		elif e.owner != net.id:
			if e.owner != from:
				moved[id] = [e.owner, e.epoch]
		elif not e.seen.has(from) and net.nicks.has(from):
			if not is_instance_valid(e.node) or net.nicks[from].where().distance_to(_at(e)) > LOSE:
				none.append(id)
			else:
				e.seen[from] = true
				net.tell(from, "born", [_words(e)])
	if not none.is_empty() or not moved.is_empty():
		net.tell(from, "none", [none, moved])


func _rouse(node: Node3D) -> void:
	for q: Array in Under.me.slept.duplicate():
		if is_same(q[0], node):
			node.process_mode = Node.PROCESS_MODE_INHERIT
			node.visible = q[3]
			Under.me.slept.erase(q)


static func _rides(n: Node3D) -> bool:
	return n.state == Npc.S.DRIVE


func _at(e: Ent) -> Vector3:
	if not is_instance_valid(e.node):
		return e.at
	return e.node.global_position if e.car or e.node.state != Npc.S.DOWN else e.node.lying_at()


func _add(node: Node3D) -> Ent:
	var id := _number(node)
	if ents.has(id):
		var old: Ent = ents[id]
		if is_instance_valid(old.node) and old.node != node:
			id = randi_range(100, 0x1fffffff)
	var e := Ent.new()
	e.id = id
	e.node = node
	e.car = node is Vehicle
	e.owner = net.id if not FIXED.has(id) or net.hosting else 1
	e.epoch = 0
	ents[id] = e
	of[node.get_instance_id()] = e
	node.set_meta("ent", id)
	if e.owner != net.id:
		_guest(e)
	return e


func _drop(e: Ent, tell := true) -> void:
	if tell and e.owner == net.id:
		for who: int in e.seen:
			net.tell(who, "gone", [e.id, e.epoch, true])
	ents.erase(e.id)
	for k: int in of.keys():
		if of[k] == e:
			of.erase(k)


## In somebody's hands here: nobody else may have it now.
func _busy(e: Ent) -> bool:
	if not is_instance_valid(e.node):
		return true
	var p := Game.world.player
	if e.car:
		var v: Vehicle = e.node
		if v.driver is Player or (v.driver is Nick and false) or v == p.car:
			return true
		if v.hitched and e.hook == 0:
			return true
		if v.hitch and v.hitch.load:
			return true
		if (v.is_police and v.ai) or v.has_meta("derby") or v.has_meta("cup"):
			return true
		return p.state == Player.State.BREAK_IN and p.focus == v
	var n: Npc = e.node
	return p.grab.who == n or p.haul.who == n or n.keep or n.guest or n.him or (n.state in [Npc.S.FIGHT, Npc.S.PURSUE] and n.foe == null) or n.rising >= 0.0 or p.haul.laying.any(func(d: Dictionary) -> bool: return d.get("who") == n)


# ---------------------------------------------------------------- everything about one, for somebody who has not seen it

func _words(e: Ent) -> Dictionary:
	var d := {"id": e.id, "epoch": e.epoch, "owner": e.owner, "car": e.car}
	if e.car:
		var v: Vehicle = e.node
		d.merge({"kind": v.kind, "color": v.color, "seed": v.get_meta("seed", 0), "opts": v.opts, "t": v.global_transform, "v": v.linear_velocity, "w": v.angular_velocity, "mind": _mind(e)})
		if v.has_meta("spot"):
			d.spot = v.get_meta("spot")
		if is_instance_valid(v.driver) and v.driver is Npc:
			d.man = {"look": v.driver.look, "voice": v.driver.voice, "courage": v.driver.courage, "role": v.driver.role}
		if v.ai is TrafficDriver:
			d.way = v.ai.heading
	else:
		var n: Npc = e.node
		d.merge({"look": n.look, "role": n.role, "at": n.global_position, "yaw": n.facing, "voice": n.voice, "mind": _mind(e), "self": {}})
		for k: String in INNER:
			d.self[k] = n.get(k)
		for k: String in METAS:
			if n.has_meta(k):
				d["m_" + k] = n.get_meta(k)
		if n.state == Npc.S.DOWN:
			d.limp = _limp(n)
	return d


## What changes now and then.
func _mind(e: Ent) -> Array:
	if e.car:
		var v: Vehicle = e.node
		var s := v.visual
		var truck: Ent = null
		if v.hitched:
			for o: Vehicle in [Game.world.traffic.tow, Game.world.traffic.spare]:
				if is_instance_valid(o) and o.hitch and o.hitch.load == v:
					truck = ent(o)
		return [snappedf(v.hp, 1.0), v.locked, v.stolen, v.keep, v.alarm > 0.0, v.lamp_ok.duplicate(), s.dents.duplicate(), s.blows.duplicate(true), truck.id if truck else 0, v.has_alarm, _more(v)]
	var n: Npc = e.node
	return [n.state, snappedf(n.hp, 1.0), n.tied, n.held, ref_of(n.lies_in) if is_instance_valid(n.lies_in) else 0, n.lies_at, n.lies_no, n.armed, n.gun, snappedf(n.courage, 0.01), n.awake]


## What only some cars have: pieces missing, a tarp, a place in the garage, a word said about them.
const NOTES := ["uid", "mark", "done", "asked", "paid", "choosing", "job"]
static func _more(v: Vehicle) -> Dictionary:
	var x := {}
	if v.has_meta("off"):
		x.off = (v.get_meta("off") as Array).duplicate()
	if Tarp.on(v):
		x.tarp = true
	for q: String in NOTES:
		if v.has_meta(q) and (v.get_meta(q) is bool or v.get_meta(q) is int or v.get_meta(q) is String):
			x[q] = v.get_meta(q)
	var k := kept(v)
	if not k.is_empty():
		x.kept = k
	return x


static func kept(v: Vehicle) -> Array:
	for q: String in ["slot", "yard"]:
		if v.has_meta(q) and v.get_meta(q).has("id"):
			return [q, v.get_meta(q).id]
	return []


## The same on a car that is shown here. Where it is kept, only the host says.
func _wear_more(v: Vehicle, x: Dictionary) -> void:
	for q: String in NOTES:
		if x.has(q):
			v.set_meta(q, x[q])
		elif v.has_meta(q):
			v.remove_meta(q)
	var off: Array = x.get("off", [])
	var had: Array = v.get_meta("off", [])
	if off.size() > had.size():
		CrimeChop.bare(v, off)
	if x.has("tarp") and not Tarp.on(v):
		CarState.cover(v)
	elif not x.has("tarp") and Tarp.on(v):
		v.get_node("tarp").queue_free()
	if not net.hosting:
		_keep(v, x.get("kept", []))
	elif not v.has_meta("slot") and not v.has_meta("yard"): # he has been away from it, and it comes back as a new one: it still is the one in the book
		_claim(v, x.get("kept", []))


## The host's: the line in the book for a car that has come back into sight, unless another one stands for it already.
func _claim(v: Vehicle, k: Array) -> void:
	if k.is_empty():
		return
	for e: Dictionary in (Save.garage if k[0] == "slot" else Save.yard):
		if e.get("id", 0) == k[1]:
			if not Game.world.traffic.cars.any(func(o: Variant) -> bool: return is_instance_valid(o) and o != v and o.has_meta(k[0]) and is_same(o.get_meta(k[0]), e)):
				v.set_meta(k[0], e)
				v.keep = true
			return


## Finds the line in the book that belongs to a car.
func _keep(v: Vehicle, k: Array) -> void:
	if k.is_empty():
		for q: String in ["slot", "yard", "kept"]:
			if v.has_meta(q):
				v.remove_meta(q)
		return
	v.set_meta("kept", k)
	for q: String in ["slot", "yard"]:
		if q != k[0]:
			if v.has_meta(q):
				v.remove_meta(q)
			continue
		var found := false
		for e: Dictionary in (Save.garage if q == "slot" else Save.yard):
			if e.get("id", 0) == k[1]:
				v.set_meta(q, e)
				found = true
				break
		if not found and v.has_meta(q):
			v.remove_meta(q)


func _changes(e: Ent) -> void:
	var m := _mind(e)
	if m == e.said:
		return
	e.said = m
	for who: int in e.seen:
		net.tell(who, "mind", [e.id, e.epoch, m])


func _apply(e: Ent, m: Array) -> void:
	if not is_instance_valid(e.node):
		return
	if e.car:
		var v: Vehicle = e.node
		v.hp = m[0]
		v.locked = m[1]
		v.stolen = m[2]
		v.keep = m[3]
		if m[4] and v.alarm <= 0.0:
			v.start_alarm()
		elif not m[4]:
			v.alarm = 0.0
		v.lamp_ok = (m[5] as Array).duplicate()
		v.has_alarm = m[9]
		_wear_more(v, m[10])
		var s := v.visual
		for i in mini(4, m[6].size()):
			if s.dents[i] != m[6][i]:
				s.dents[i] = m[6][i]
				s.look("dent%d" % i, s.dents[i])
		if s.blows != m[7]:
			s.blows = (m[7] as Array).duplicate(true)
			s._show_blows()
		e.hook = m[8]
		if e.owner != net.id:
			v.hitched = e.hook != 0
		return
	var n: Npc = e.node
	n.hp = m[1]
	n.tied = m[2]
	n.held = m[3]
	n.lies_in = holder(m[4]) if m[4] != 0 else null
	e.hook = m[4] if n.lies_in == null else 0 # looked for again later
	n.lies_at = m[5]
	n.lies_no = m[6]
	n.armed = m[7]
	n.gun = m[8]
	n.courage = m[9]
	n.awake = m[10]
	if n.state != m[0] and e.owner != net.id:
		n.state = m[0]
		if n.state != Npc.S.DOWN:
			_stand(n)
			e.limp.clear()
			e.limp_was.clear()


# ---------------------------------------------------------------- changing hands

## Takes over the part of somebody who only looks on.
func _guest(e: Ent) -> void:
	if not is_instance_valid(e.node):
		return
	e.node.set("ghost", true)
	e.seen.clear()
	e.t = -1.0
	e.buf.clear()
	e.at = e.node.global_position
	e.q = e.node.global_basis.get_rotation_quaternion()
	if e.car:
		var v: Vehicle = e.node
		if v.ai:
			v.ai.queue_free()
			v.ai = null
		e.v = v.linear_velocity
		e.w = v.angular_velocity
		v.gravity_scale = 0.0
		v.collision_mask = 2 | 16
		return
	var n: Npc = e.node
	n.collision_mask = 0
	n.swing = -1.0
	n.stun = 0.0
	if n.state == Npc.S.DOWN:
		var l := _limp(n)
		_soft(n)
		_lay(e, l)


## The limp parts go; what is seen follows what is told.
func _soft(n: Npc) -> void:
	for r in n.human.rag:
		if is_instance_valid(r):
			r.queue_free()
	n.human.rag.clear()
	n.human.pose.bodies.clear()


func _stand(n: Npc) -> void:
	_soft(n)
	n.human.on_feet()
	n.rising = -1.0
	n.collision_layer = 4


func _master(e: Ent, way := Vector3.ZERO) -> void:
	e.node.set("ghost", false)
	e.seen.clear()
	e.said = []
	if e.car:
		var v: Vehicle = e.node
		v.gravity_scale = 1.0
		e.hook = 0
		v.hitched = false
		v.collision_mask = 1 | 2 | 16
		v.linear_velocity = e.v
		v.angular_velocity = e.w
		v.last_v = e.v
		v.idle_frames = 0
		if v.freeze and not plain(v) and (e.v.length() > 0.1 or v.driver):
			v.freeze = false
		if v.driver is Npc and way != Vector3.ZERO and v.ai == null:
			var a := TrafficDriver.new()
			v.ai = a
			a.setup(v, Game.world.traffic, way)
			v.add_child(a)
		return
	var n: Npc = e.node
	if n.state == Npc.S.DOWN:
		if n.human.rag.is_empty() and not e.limp.is_empty():
			var frame := _frame(e.limp[1], e.limp[2])
			var parts := _spread(n, e.limp[3])
			n.human.pose.frame = null
			n.human.pose.in_frame = {}
			n.human.ragdoll(Vector3.ZERO)
			var held: bool = e.limp[1] == 2 and is_instance_valid(frame)
			for b: int in parts:
				if n.human.pose.bodies.has(b):
					var r: RigidBody3D = n.human.pose.bodies[b]
					r.global_transform = (frame.global_transform if is_instance_valid(frame) else Transform3D.IDENTITY) * (parts[b] as Transform3D)
					r.reset_physics_interpolation()
			if held:
				n.human.attach(frame)
				n.human.pose.in_frame = parts
				n.hold(true)
			else:
				n.hold(false)
				n.lies_in = null
				n.lies_at = ""
				n.human.settle()
		n.down_age = maxf(n.down_age, 9.5)
		return
	n.collision_layer = 4
	n.collision_mask = 1 | 2 | 4 | 8
	n.floor_y = n.global_position.y
	if n.state in [Npc.S.WALK, Npc.S.WAIT, Npc.S.FLEE, Npc.S.REPORT]:
		Game.world.crowd.nearest_goal(n)
		if n.state == Npc.S.FLEE:
			n.timer = randf_range(1.8, 3.4)
		elif n.state == Npc.S.REPORT:
			n.state = Npc.S.WALK


## Hands one over, with everything that lies in it.
func give(e: Ent, to: int, why := "") -> void:
	if e.owner != net.id or not net.nicks.has(to) or not is_instance_valid(e.node):
		return
	var way := Vector3.ZERO
	if e.car and e.node.ai is TrafficDriver:
		way = e.node.ai.heading
	e.epoch += 1
	e.owner = to
	e.given = Net.now()
	stats.give += 1
	var words := _words(e)
	words.way = way
	for who: int in net.nicks:
		if who == to or e.seen.has(who):
			net.tell(who, "own", [words, why])
	if e.car:
		for n: Npc in Game.world.crowd.npcs.duplicate():
			if is_instance_valid(n) and n.lies_in == e.node and not n.keep:
				var o := ent(n)
				if o and o.owner == net.id:
					give(o, to)
	_guest(e)


## Would like to have it. What was asked for comes with an "own", or not at all.
func want(node: Node3D, why := "near") -> bool:
	var e := ent(node)
	if e == null or e.owner == net.id:
		return true
	if Net.now() < e.next_ask:
		return false
	e.next_ask = Net.now() + 400.0
	stats.want += 1
	net.tell(e.owner, "want", [e.id, e.epoch, why])
	return false


func _may(e: Ent, who: int, why: String) -> bool:
	if e.owner != net.id or not is_instance_valid(e.node) or e.node.is_queued_for_deletion(): # it has just gone
		return false
	if e.car and why == "tow" and e.node == Game.world.player.car and not (e.node.hitch and e.node.hitch.load): # he sits in it, and it goes on somebody's hook
		return true
	if e.car and e.node.ai is Runner: # part of somebody's job, on its way: only once it stands, or on a hook
		return why == "tow" or (e.node.linear_velocity.length() < 1.5 and (e.node.driver == null or e.node.kind != "armored"))
	if why == "check": # an officer at a checkpoint, for whoever has driven up to it
		return not Law.me.needed(e.node) and net.nicks.has(who) and net.nicks[who].where().distance_to(_at(e)) < Game.player_pos().distance_to(_at(e))
	if why == "law": # he has seen somebody they are after, and here they are after nobody
		return Game.wanted == 0 and not e.node.keep and e.node.state in [Npc.S.WALK, Npc.S.WAIT, Npc.S.PURSUE] and not (Game.world.player.grab.who == e.node or Game.world.player.haul.who == e.node)
	if why == "job" and not e.car: # somebody starts something they are part of
		return e.node.has_meta("under")
	if why == "seat" and e.car and e.node == Game.world.player.car and Game.world.player.rides > 0 and e.node.driver == null and not e.node.hitched: # I only sit beside it
		return true
	if _busy(e):
		return false
	var n: Nick = net.nicks.get(who)
	if n == null:
		return false
	if why != "near":
		return true
	var own := Game.player_pos().distance_to(_at(e))
	return own > 7.0 or n.where().distance_to(_at(e)) < own * 0.6


# ---------------------------------------------------------------- what is about to be touched

func _reach() -> void:
	var p := Game.world.player
	var pp := p.where()
	var driving := p.car != null and mine(p.car)
	for e: Ent in ents.values():
		if e.owner == net.id or not is_instance_valid(e.node):
			continue
		var at := _at(e)
		var gap := at.distance_to(pp)
		if gap > 60.0:
			continue
		if e.car:
			var v: Vehicle = e.node
			if v.driver is Nick or e.hook != 0:
				continue
			if p.car == null:
				if gap < 4.0 + float(v.d.length) * 0.5 and v.linear_velocity.length() < 4.0:
					want(v)
			elif driving and _meets(p.car, v):
				want(v, "crash")
		else:
			if gap < 5.0 and p.car == null:
				want(e.node)
			elif driving and gap < 5.0 + p.car.linear_velocity.length() * 1.0 and (at - pp).normalized().dot(p.car.linear_velocity.normalized()) > 0.8 and p.car.linear_velocity.length() > 2.5:
				want(e.node, "crash")


## On the way to each other, and there within a second or so.
func _meets(a: Vehicle, b: Vehicle) -> bool:
	var to := b.global_position - a.global_position
	var room := (float(a.d.length) + float(b.d.length)) * 0.5
	var gap := to.length() - room
	if gap < 1.5:
		return true
	var closing := (a.linear_velocity - b.linear_velocity).dot(to.normalized())
	if closing < 1.0 or gap / closing > 1.3:
		return false
	var rel := (a.linear_velocity - b.linear_velocity)
	var side := (to - rel.normalized() * to.dot(rel.normalized())).length()
	return side < room * 0.75


# ---------------------------------------------------------------- what the others say

func told(from: int, what: String, a: Array) -> void:
	if Game.world == null:
		return
	match what:
		"born":
			_born(a[0], from)
		"thin":
			thins[from] = clampf(float(a[0]), 0.45, 1.0)
		"own":
			_owned(a[0], from, a[1])
		"mind":
			var e: Ent = ents.get(a[0])
			if e and e.epoch == a[1] and e.owner == from:
				_apply(e, a[2])
		"gone":
			var e: Ent = ents.get(a[0])
			if e and e.owner == from and e.epoch <= a[1]:
				var node := e.node
				if not is_instance_valid(node):
					_drop(e, false)
					return
				if not a[2] and _at(e).distance_to(Game.player_pos()) < 120.0:
					return
				_drop(e, false)
				_away(node)
		"still":
			_not(from, a[0])
		"none":
			for id: int in a[0]:
				var e: Ent = ents.get(id)
				if e and e.owner == from and Net.now() - e.given > 2000.0:
					stats["lost"] = int(stats.get("lost", 0)) + 1
					var node := e.node
					_drop(e, false)
					if is_instance_valid(node):
						_away(node)
			for id: int in a[1]:
				var e: Ent = ents.get(id)
				if e and e.owner == from and e.epoch <= a[1][id][1] and a[1][id][0] != net.id:
					e.owner = a[1][id][0]
					e.epoch = a[1][id][1]
		"want":
			var e: Ent = ents.get(a[0])
			if e and _may(e, from, a[2]):
				if a[2] == "tow":
					_be_towed(e)
				give(e, from, a[2])
			elif e and e.owner == net.id:
				stats.no += 1
				net.tell(from, "no", [e.id, a[2]])
		"no":
			var e: Ent = ents.get(a[0])
			if e:
				e.next_ask = Net.now() + 700.0
				waiting.erase(e.id)
		"hit":
			var e: Ent = ents.get(a[0])
			if e and e.owner == net.id and not e.car and is_instance_valid(e.node):
				_struck(e, from, a[1])
		"door":
			var e: Ent = ents.get(a[0])
			if e and e.car and is_instance_valid(e.node):
				e.doors[a[1]] = a[2]
				e.node.visual.doors().swing(a[1], a[2])
		"bump":
			var v := vehicle(a[0])
			if v and mine(v) and (v.ai is Runner or v.is_police):
				v.wake()
				v.apply_central_impulse((a[1] as Vector3).limit_length(v.mass * 9.0))
		"kept":
			var v := vehicle(a[0])
			if v and from == 1:
				_keep(v, a[1])


func _away(node: Node3D) -> void:
	if node is Vehicle:
		for n: Nick in net.nicks.values(): # he sits in it, too far off to be seen
			if n.car == node:
				n._board(null, -1)
		if Game.world.player.car == node:
			Game.world.player._exit_car()
		Game.world.traffic.remove(node)
	else:
		Game.world.crowd.npcs.erase(node)
		node.queue_free()


func _born(d: Dictionary, from: int) -> void:
	var e: Ent = ents.get(d.id)
	if e and e.car != d.car and is_instance_valid(e.node): # the same number for a person and a car: never happens, and must not do harm
		return
	if e:
		if not is_instance_valid(e.node):
			_drop(e, false)
		elif e.owner == net.id: # both touched the same parked car at once: the older word, or the lower number, keeps it
			if is_instance_valid(e.node) and (e.epoch > d.epoch or (e.epoch == d.epoch and net.id < from)):
				stats.clash += 1
				e.seen[from] = true
				net.tell(from, "born", [_words(e)])
				return
			stats.clash += 1
			var p := Game.world.player
			if p.car == e.node:
				p.release_car()
				p.state = Player.State.FOOT
			e.owner = from
			e.epoch = d.epoch
			_guest(e)
			_apply(e, d.mind)
			return
		else:
			if d.epoch >= e.epoch:
				e.owner = from
				e.epoch = d.epoch
				_apply(e, d.mind)
			return
	e = Ent.new()
	e.id = d.id
	e.car = d.car
	e.owner = from
	e.epoch = d.epoch
	e.given = Net.now()
	e.node = _make(d)
	if e.node == null:
		return
	ents[e.id] = e
	of[e.node.get_instance_id()] = e
	e.node.set_meta("ent", e.id)
	_guest(e)
	_apply(e, d.mind)
	_inner(e, d)
	if e.car:
		e.at = d.t.origin
		e.q = (d.t as Transform3D).basis.get_rotation_quaternion()
		e.v = d.v
		e.node.linear_velocity = d.v
	elif d.has("limp"):
		_soft(e.node)
		_lay(e, d.limp)


func _inner(e: Ent, d: Dictionary) -> void:
	if e.car:
		return
	for k: String in d.self:
		e.node.set(k, d.self[k])
	for k: String in METAS:
		if d.has("m_" + k):
			e.node.set_meta(k, d["m_" + k])


## The thing itself: the parked car that stands here already, or a new one.
func _make(d: Dictionary) -> Node3D:
	var tr := Game.world.traffic
	if d.car:
		match int(d.id):
			TOW:
				return tr.tow
			SPARE:
				if is_instance_valid(tr.spare):
					return tr.spare
		if d.id == OWN:
			for v: Variant in tr.cars:
				if is_instance_valid(v) and v.has_meta("mine") and v.kind == "crewcab":
					return v
		if d.has("spot"):
			for v: Variant in tr.cars:
				if is_instance_valid(v) and v.has_meta("spot") and typeof(v.get_meta("spot")) == typeof(d.spot) and v.get_meta("spot") == d.spot and not of.has(v.get_instance_id()):
					(v as Vehicle).freeze = false
					return v
			if d.spot is Array:
				if not tr.parked.has(d.spot[0]):
					tr.parked[d.spot[0]] = {}
				tr.parked[d.spot[0]][d.spot[1]] = null
			elif BikeSpots.me:
				BikeSpots.me.put[d.spot] = null
		var opts: Dictionary = (d.opts as Dictionary).duplicate(true)
		opts.seed = d.seed
		var v := tr.spawn(d.kind, d.t, d.color, opts)
		if d.has("spot"):
			v.set_meta("spot", d.spot)
		if d.has("man"):
			_man(v, d.man)
		v.engine_on = d.has("man")
		v.lights_on = d.has("man")
		return v
	var n := Game.world.crowd._new(d.look, d.role)
	n.voice = d.voice
	n.global_position = d.at
	n.facing = d.yaw
	n.rotation.y = d.yaw
	n.reset_physics_interpolation()
	return n


func _man(v: Vehicle, m: Dictionary) -> void:
	var n := Npc.new()
	n.setup(Game.world.crowd, m.look, m.role)
	n.voice = m.voice
	n.courage = m.courage
	Game.world.crowd.npcs.append(n)
	n.ride(v)
	v.audio_on()


func _owned(d: Dictionary, from: int, why: String) -> void:
	var e: Ent = ents.get(d.id)
	if e and e.car != d.car:
		return
	if e == null or not is_instance_valid(e.node):
		_born(d, d.owner)
		e = ents.get(d.id)
		if e == null:
			return
	if d.epoch < e.epoch:
		return
	e.epoch = d.epoch
	e.given = Net.now()
	_apply(e, d.mind)
	_inner(e, d)
	if not e.car and d.has("limp") and e.node.state == Npc.S.DOWN and e.node.human.rag.is_empty():
		_lay(e, d.limp)
	if e.car:
		e.v = d.v
		e.w = d.w
	var was := e.owner
	e.owner = d.owner
	if d.owner == net.id:
		stats.own += 1
		_master(e, d.get("way", Vector3.ZERO))
		for who: int in net.nicks: # the one it came from has it already, and so has everybody he told
			e.seen[who] = who == from
			if who != from:
				e.seen.erase(who)
		if e.car and not d.has("man") and e.node.driver is Npc: # he got out over there
			e.node.driver.queue_free()
			e.node.driver = null
		if waiting.has(e.id):
			var f: Callable = waiting[e.id]
			waiting.erase(e.id)
			f.call()
	elif was == net.id:
		_guest(e)
	if why.begins_with("danny") and d.owner == net.id:
		Homes.me.handed(e.node, why)
	if why == "back" and d.owner == net.id and Game.world.player.car == e.node: # let down again: he drives on
		Game.world.player.drive_again()


## Somebody has left: what was his is the host's.
const HALL := Vector3(20.5, 0.1, -1.4) # by the back wall of the garage
func left(who: int) -> void:
	for e: Ent in ents.values():
		if e.owner != who or not is_instance_valid(e.node):
			continue
		var best := 1 # everybody has to come to the same answer. The host hands on what is far from him
		e.epoch += 1
		e.owner = best
		if best == net.id:
			if not e.car and not e.limp.is_empty() and e.limp[1] == 1: # he was carrying them: they lie in the garage now
				var f := Transform3D(Basis.IDENTITY, HALL + Vector3(0.9 * (e.id % 4), 0, 0))
				var parts := _spread(e.node, e.limp[3])
				for b: int in parts:
					parts[b] = f * (parts[b] as Transform3D)
				e.limp = [e.limp[0], 0, 0, _gather(e.node, parts)]
			_master(e)
			if not e.car and e.node.state == Npc.S.DOWN and not e.node.held:
				e.node.human.loosen()
				e.node.down_age = 0.0
			if not e.car and net.hosting and e.node.has_meta("file") and Hideout.me and not e.node.guest: # one of ours, whom he had on his shoulder
				var room := Guests.free_room()
				if room >= 0 and Guests.by_id(int(e.node.get_meta("file").get("id", -1))).is_empty():
					var no := int(e.node.get_meta("file").id)
					Hideout.me.guests.put(e.node, room, true)
					Hideout.data().out = Hideout.data().out.filter(func(g: Dictionary) -> bool: return int(g.get("id", 0)) != no)
					continue
			if e.car and e.node.driver is Nick:
				e.node.driver = null
				e.node.hold()
				e.node.engine_on = false
			if e.car and kept(e.node).is_empty() or not e.car and not e.node.him and not e.node.has_meta("regular"): # nobody needs them for anything now
				e.node.keep = false
	if net.hosting and net.nicks.keys().all(func(q: int) -> bool: return q == who) and Garage.me: # and what was only in sight for him stands in its place again
		for q: String in ["slot", "yard"]:
			for b: Dictionary in (Save.garage if q == "slot" else Save.yard):
				if b.has("at") and not Game.world.traffic.cars.any(func(v: Variant) -> bool: return is_instance_valid(v) and v.has_meta(q) and is_same(v.get_meta(q), b)):
					b.out = false
					Garage.me._stand(b).set_meta(q, b)
	for v: Variant in [Game.world.traffic.tow, Game.world.traffic.spare]: # what hung on his hook hangs there still
		if is_instance_valid(v) and v.hitch and is_instance_valid(v.hitch.load) and not v.ghost and not v.hitch.load.ghost:
			v.hitch.load.hitched = true


# ---------------------------------------------------------------- blows

func _struck(e: Ent, from: int, a: Array) -> void:
	var n: Npc = e.node
	Law.me.by(from, n.take_hit.bind(a[0], a[1], a[2], a[3], a[4], a[5]))
	if n.state == Npc.S.DOWN:
		n.set_meta("by", from)
	if n.state != Npc.S.DOWN and not _busy_with_me(n) and net.nicks.has(from):
		give(e, from, "hit") # his fight now


func _busy_with_me(n: Npc) -> bool:
	var p := Game.world.player
	return p.grab.who == n or p.haul.who == n


## A blow to somebody who is worked out elsewhere.
func pass_on(n: Npc, a: Array) -> void:
	var e := ent(n)
	if e and e.owner != net.id:
		net.tell(e.owner, "hit", [e.id, a])


# ---------------------------------------------------------------- towing one with somebody in it

func _be_towed(_e: Ent) -> void:
	var p := Game.world.player
	if p.car == _e.node:
		p.sit_back(0)


## Let down off the hook: whoever sits at the wheel drives on.
func hand_back(v: Vehicle) -> void:
	var e := ent(v)
	if e and v.driver is Nick:
		give(e, (v.driver as Nick).id, "back")


## The best place left in a car, or -1.
func free_seat(v: Vehicle) -> int:
	var list: Array = [1]
	if v.d.has("bench"):
		list = [1, 2, 3, 4]
	if v.d.has("bed") and v.kind != "tow":
		var me := v.to_local(Game.player_pos())
		var back := [5, 6]
		list = back + list if me.z > float(v.d.bed[0]) + 0.5 else list + back # whoever stands at the back gets on at the back
	if Game.player().car == v and Game.player().rides > 0:
		list.erase(Game.player().rides)
	for n: Nick in net.nicks.values():
		if n.car == v:
			list.erase(n.seat)
	for n: Variant in Game.world.crowd.npcs:
		if is_instance_valid(n) and n.state == Npc.S.DRIVE and n.car == v:
			list.erase(int(n.seat))
	return list[0] if not list.is_empty() else -1


## Ran into a car that somebody else works out and won't hand over: he hears how hard.
func bump(other: Vehicle, push: Vector3) -> void:
	var e := ent(other)
	if e and e.owner != net.id:
		net.tell(e.owner, "bump", [e.id, push])


func door(v: Vehicle, part: String, on: bool) -> void:
	var e := ent(v)
	if e == null:
		e = _add(v)
	if e.doors.get(part, false) != on:
		e.doors[part] = on
		net.tell(0, "door", [e.id, part, on])


# ---------------------------------------------------------------- steady state

func _say() -> void:
	if net.nicks.is_empty():
		return
	var b := _head()
	_say_me(b)
	net.stream(0, b.data_array)
	var turn := fast / 2
	for who: int in net.nicks:
		var n: Nick = net.nicks[who]
		if n.buf.is_empty():
			continue
		b = _head()
		for e: Ent in ents.values():
			if e.owner != net.id or not e.seen.has(who) or not is_instance_valid(e.node):
				continue
			var gap := n.where().distance_to(_at(e))
			var every := 1 if e.car and (e.node.driver is Player or gap < 45.0) else 2 if gap < 45.0 else 4 if gap < 110.0 else 8
			if e.car:
				var v: Vehicle = e.node
				if v.freeze and not v.hitched:
					e.still_for += 1.0
					if e.still_for > 12.0:
						every = 32
				else:
					e.still_for = 0.0
				if (turn + e.id) % every == 0:
					_say_car(b, e)
			else:
				var p: Npc = e.node
				if p.state == Npc.S.DOWN:
					var still: bool = p.human.still() and not p.held or p.lies_in != null and not Game.world.player.haul.laying.any(func(d: Dictionary) -> bool: return d.get("who") == p)
					e.still_for = e.still_for + 1.0 if still else 0.0
					if (turn + e.id) % (2 if e.still_for < 6.0 else 24) == 0:
						_say_limp(b, e)
				elif (turn + e.id) % maxi(every, 2) == 0:
					_say_npc(b, e)
			if b.get_size() > 1050:
				net.stream(who, b.data_array)
				b = _head()
		if b.get_size() > 4:
			net.stream(who, b.data_array)


func _head() -> StreamPeerBuffer:
	var b := StreamPeerBuffer.new()
	b.put_u32(int(Net.now() * 10.0) & 0xffffffff)
	return b


static func _v(b: StreamPeerBuffer, v: Vector3) -> void:
	b.put_float(v.x)
	b.put_float(v.y)
	b.put_float(v.z)


static func _gv(b: StreamPeerBuffer) -> Vector3:
	return Vector3(b.get_float(), b.get_float(), b.get_float())


static func _h(b: StreamPeerBuffer, v: Vector3) -> void:
	b.put_half(v.x)
	b.put_half(v.y)
	b.put_half(v.z)


static func _gh(b: StreamPeerBuffer) -> Vector3:
	return Vector3(b.get_half(), b.get_half(), b.get_half())


static func _q(b: StreamPeerBuffer, q: Quaternion) -> void:
	for f: float in [q.x, q.y, q.z, q.w]:
		b.put_16(int(f * 32767.0))


static func _gq(b: StreamPeerBuffer) -> Quaternion:
	return Quaternion(b.get_16() / 32767.0, b.get_16() / 32767.0, b.get_16() / 32767.0, b.get_16() / 32767.0).normalized()


func _say_me(b: StreamPeerBuffer) -> void:
	var p := Game.world.player
	b.put_u8(1)
	_v(b, p.global_position)
	b.put_half(p.body_yaw if p.car == null else p.cam.yaw)
	_h(b, p.velocity_now())
	b.put_u8(p.state)
	var e := ent(p.car) if p.car else null
	if p.car and e == null:
		e = _add(p.car)
	b.put_u32(e.id if e else 0)
	b.put_8(p.rides if e else -1)
	b.put_u8(maxi(0, ANIMS.find(p.body.cur)))
	b.put_half(p.body.ap.speed_scale)
	b.put_u8(clampi(int(p.hp), 0, 255))
	b.put_u8(clampi(Game.wanted, 0, 7) | (8 if Mates.me and Mates.me.down else 0) | (16 if Mates.me and Mates.me.jailed else 0))
	b.put_utf8_string(p.weapon)
	_say_pose(b, p.body.pose)


## Everything the bones are told to do on top of the walk, so any blow, climb or aim shows without a word of its own.
static func _say_pose(b: StreamPeerBuffer, s: PoseModifier) -> void:
	var f := 0
	if s.stand > 0.01:
		f |= 1
	for i in 2:
		var k: String = ["L", "R"][i]
		if s.ik.has(k) and float(s.ik[k].get("w", 0.0)) > 0.01:
			f |= 2 << i
		if s.legs.has(k):
			f |= 8 << i
	b.put_u8(f)
	_h(b, s.lean)
	b.put_half(s.twist)
	b.put_half(s.head_look.x)
	b.put_half(s.head_look.y)
	if f & 1:
		b.put_half(s.stand)
		_h(b, s.hips)
		b.put_half(s.hip_turn)
	for i in 2:
		var k: String = ["L", "R"][i]
		if f & (2 << i):
			var t: Dictionary = s.ik[k]
			_h(b, t.pos)
			b.put_half(t.w)
			b.put_half(t.get("fist", 0.0))
			_h(b, t.get("dir", Vector3.ZERO))
			_h(b, t.get("palm", Vector3.ZERO))
			_h(b, t.get("pole", Vector3.ZERO))
		if f & (8 << i):
			var l: Dictionary = s.legs[k]
			_h(b, l.at)
			b.put_half(l.w)
			b.put_half(l.turn)
			b.put_half(l.heel)


static func _hear_pose(b: StreamPeerBuffer) -> Dictionary:
	var f := b.get_u8()
	var d := {"lean": _gh(b), "twist": b.get_half(), "look": Vector2(b.get_half(), b.get_half()), "stand": 0.0, "hips": Vector3.ZERO, "turn": 0.0, "ik": {}, "legs": {}}
	if f & 1:
		d.stand = b.get_half()
		d.hips = _gh(b)
		d.turn = b.get_half()
	for i in 2:
		var k: String = ["L", "R"][i]
		if f & (2 << i):
			var t := {"pos": _gh(b), "w": b.get_half(), "fist": b.get_half()}
			var way := _gh(b)
			var palm := _gh(b)
			var pole := _gh(b)
			if way != Vector3.ZERO:
				t.dir = way
				t.palm = palm
			if pole != Vector3.ZERO:
				t.pole = pole
			d.ik[k] = t
		if f & (8 << i):
			d.legs[k] = {"at": _gh(b), "w": b.get_half(), "turn": b.get_half(), "heel": b.get_half()}
	return d


## Only what the arms do, for somebody who sits.
static func wear_arms(s: PoseModifier, a: Dictionary) -> void:
	if a.is_empty():
		return
	s.head_look = a.look
	for q: String in ["L", "R"]:
		if a.ik.has(q):
			s.ik[q] = a.ik[q].duplicate()
		else:
			s.ik.erase(q)


static func wear_pose(s: PoseModifier, a: Dictionary, b: Dictionary, k: float) -> void:
	if a.is_empty() or b.is_empty():
		return
	s.lean = (a.lean as Vector3).lerp(b.lean, k)
	s.twist = lerpf(a.twist, b.twist, k)
	s.head_look = (a.look as Vector2).lerp(b.look, k)
	s.stand = lerpf(a.stand, b.stand, k)
	s.hips = (a.hips as Vector3).lerp(b.hips, k)
	s.hip_turn = lerpf(a.turn, b.turn, k)
	s.legs = {}
	for q: String in b.legs:
		var l: Dictionary = b.legs[q].duplicate()
		if a.legs.has(q):
			for f: String in ["at", "w", "turn", "heel"]:
				l[f] = lerp(a.legs[q][f], l[f], k)
		s.legs[q] = l
	for q: String in ["L", "R"]:
		if b.ik.has(q):
			var t: Dictionary = b.ik[q].duplicate()
			if a.ik.has(q):
				for f: String in ["pos", "w", "fist"]:
					t[f] = lerp(a.ik[q][f], t[f], k)
			s.ik[q] = t
		elif s.ik.has(q):
			s.ik.erase(q)


func _say_car(b: StreamPeerBuffer, e: Ent) -> void:
	var v: Vehicle = e.node
	b.put_u8(2)
	b.put_u32(e.id)
	b.put_u8(e.epoch & 255)
	_v(b, v.global_position)
	_q(b, v.global_basis.get_rotation_quaternion())
	var moves := not v.freeze or v.hitched
	var lv := v.linear_velocity
	if v.hitched: # the gear moves it: as fast as the truck
		var h := Haul.gear()
		lv = h.truck.linear_velocity if h and h.load == v else Vector3.ZERO
	_h(b, lv if moves else Vector3.ZERO)
	_h(b, v.angular_velocity if moves and not v.hitched else Vector3.ZERO)
	b.put_8(int(v.steer_now * 180.0))
	b.put_u8(int(clampf(v.throttle, 0.0, 1.0) * 255.0))
	b.put_u8(int(clampf(v.brake, 0.0, 1.0) * 255.0))
	b.put_u8(int(clampf(v.rpm, 0.0, 1.0) * 255.0))
	var h := v.hitch
	b.put_u8(int(v.freeze) | int(v.engine_on) << 1 | int(v.lights_on) << 2 | int(v.police_lights) << 3 | int(v.handbrake) << 4 | int(h != null and h.state != TowHitch.S.REST) << 5 | int(v is Bike) << 6 | int(v.slip > 0.4) << 7)
	if v is Bike:
		var k := v as Bike
		b.put_half(k.lean)
		b.put_half(k.lift)
		b.put_half(k.foot)
		b.put_u8(int(k.fallen))
	if h and h.state != TowHitch.S.REST:
		b.put_u8(h.state)
		var o := ent(h.load) if is_instance_valid(h.load) else null
		b.put_u32(o.id if o else 0)
		b.put_8(int(h.end))
		for f: float in [h.reach, h.pull, h.low, h.under, h.claw, h.raise]:
			b.put_u8(int(clampf(f, 0.0, 1.0) * 255.0))


func _say_npc(b: StreamPeerBuffer, e: Ent) -> void:
	var n: Npc = e.node
	b.put_u8(3)
	b.put_u32(e.id)
	b.put_u8(e.epoch & 255)
	_v(b, n.global_position)
	b.put_half(n.rotation.y)
	_h(b, n.velocity)
	b.put_u8(maxi(0, ANIMS.find(n.human.cur)))
	b.put_half(n.human.ap.speed_scale)
	b.put_utf8_string(n.human.holds)
	_say_pose(b, n.human.pose)


## How somebody limp lies: fixed to the street, to who carries him, to what he lies in, or to himself while he gets up.
func _limp(n: Npc) -> Array:
	var kind := 0
	var ref := 0
	var parts := {}
	var pose := n.human.pose
	if is_instance_valid(pose.frame) and not pose.in_frame.is_empty():
		var h := Game.world.player.haul
		if pose.frame == h.anchor:
			kind = 1
			ref = net.id
		elif ref_of(pose.frame) != 0:
			kind = 2
			ref = ref_of(pose.frame)
		elif pose.frame.get_parent() is Nick:
			kind = 1
			ref = (pose.frame.get_parent() as Nick).id
		if kind != 0:
			parts = pose.in_frame
		else:
			parts = n.human.parts_in(Transform3D.IDENTITY) if not n.human.rag.is_empty() else pose.in_frame
			if pose.frame == n and n.human.rag.is_empty() == false:
				parts = {}
				for k: int in pose.in_frame:
					parts[k] = n.global_transform * (pose.in_frame[k] as Transform3D)
	elif not n.human.rag.is_empty():
		parts = n.human.parts_in(Transform3D.IDENTITY)
	return [Net.now(), kind, ref, _gather(n, parts)]


func _order(n: Npc) -> PackedInt32Array:
	if bones.is_empty():
		for r: Array in Human.RAG:
			bones.append(n.human.sk.find_bone("Bip01 " + r[0]))
	return bones


## In the order the body is built up, since the numbers of the bones differ from one model to another.
func _gather(n: Npc, parts: Dictionary) -> Array:
	var out := []
	for r: Array in Human.RAG:
		out.append(parts.get(n.human.sk.find_bone("Bip01 " + r[0]), Transform3D.IDENTITY))
	return out


func _spread(n: Npc, list: Array) -> Dictionary:
	var out := {}
	for i in Human.RAG.size():
		out[n.human.sk.find_bone("Bip01 " + Human.RAG[i][0])] = list[i]
	return out


func _say_limp(b: StreamPeerBuffer, e: Ent) -> void:
	var l := _limp(e.node)
	b.put_u8(4)
	b.put_u32(e.id)
	b.put_u8(e.epoch & 255)
	b.put_u8(l[1])
	b.put_u32(l[2])
	var o: Vector3 = (l[3][0] as Transform3D).origin
	_v(b, o)
	for t: Transform3D in l[3]:
		_h(b, t.origin - o)
		_q(b, t.basis.get_rotation_quaternion())


# ---------------------------------------------------------------- hearing it

func hear(from: int, b_: PackedByteArray) -> void:
	if Game.world == null or Game.world.player == null or net.ledger == null:
		return
	var b := StreamPeerBuffer.new()
	b.data_array = b_
	b.seek(1)
	var t := b.get_u32() * 0.1
	net.heard_clock(from, t)
	while b.get_position() < b.get_size():
		match b.get_u8():
			1: _hear_nick(from, t, b)
			2: _hear_car(from, t, b)
			3: _hear_npc(from, t, b)
			4: _hear_limp(from, t, b)
			_: return


func _hear_nick(from: int, t: float, b: StreamPeerBuffer) -> void:
	var s := {"t": t, "at": _gv(b), "yaw": b.get_half(), "vel": _gh(b), "state": b.get_u8(), "car": b.get_u32(), "seat": b.get_8()}
	s.anim = ANIMS[mini(b.get_u8(), ANIMS.size() - 1)]
	s.speed = b.get_half()
	s.hp = b.get_u8()
	s.flags = b.get_u8()
	s.weapon = b.get_utf8_string()
	s.pose = _hear_pose(b)
	if net.nicks.has(from):
		net.nicks[from].hear(s)


func _ours(id: int, epoch: int, from: int, t: float) -> Ent:
	var e: Ent = ents.get(id)
	if e == null or e.owner != from or (e.epoch & 255) != epoch or not is_instance_valid(e.node) or t <= e.t:
		return null
	return e


func _hear_car(from: int, t: float, b: StreamPeerBuffer) -> void:
	var e := _ours(b.get_u32(), b.get_u8(), from, t)
	var at := _gv(b)
	var q := _gq(b)
	var lv := _gh(b)
	var av := _gh(b)
	var steer := b.get_8() / 180.0
	var gas := b.get_u8() / 255.0
	var brake := b.get_u8() / 255.0
	var rpm := b.get_u8() / 255.0
	var f := b.get_u8()
	var bike := []
	if f & 64:
		bike = [b.get_half(), b.get_half(), b.get_half(), b.get_u8()]
	var hook := []
	if f & 32:
		hook = [b.get_u8(), b.get_u32(), b.get_8()]
		for i in 6:
			hook.append(b.get_u8() / 255.0)
	if e == null or not e.car:
		return
	var v: Vehicle = e.node
	e.t = t
	e.at = at
	e.q = q
	e.v = lv
	e.w = av
	e.rest = f & 1 != 0
	v.steer_now = steer
	v.throttle = gas
	v.brake = brake
	v.rpm = rpm
	if (f & 2 != 0) and not v.engine_on:
		v.audio_on()
	v.engine_on = f & 2 != 0
	v.lights_on = f & 4 != 0
	v.police_lights = f & 8 != 0
	v.handbrake = f & 16 != 0
	v.slip = 0.7 if f & 128 else 0.0
	if not bike.is_empty() and v is Bike:
		var k := v as Bike
		k.lean = bike[0]
		k.lift = bike[1]
		k.foot = bike[2]
		k.fallen = bike[3] != 0
	if v.hitch:
		var h := v.hitch
		if hook.is_empty():
			h.state = TowHitch.S.REST
			h.load = null
			h._all(0.0)
		else:
			var o := vehicle(hook[1]) if hook[1] != 0 else null
			if o != h.load:
				h.load = o
				h.end = hook[2]
				if o:
					h.axle = o.global_transform * Vector3(0, 0, o.d.axles[1 if h.end < 0.0 else 0])
			h.state = hook[0]
			h.end = hook[2]
			h.reach = hook[3]
			h.pull = hook[4]
			h.low = hook[5]
			h.under = hook[6]
			h.claw = hook[7]
			h.raise = hook[8]


func _hear_npc(from: int, t: float, b: StreamPeerBuffer) -> void:
	var e := _ours(b.get_u32(), b.get_u8(), from, t)
	var s := {"t": t, "at": _gv(b), "yaw": b.get_half(), "vel": _gh(b), "anim": ANIMS[mini(b.get_u8(), ANIMS.size() - 1)], "speed": b.get_half(), "tool": b.get_utf8_string()}
	s.pose = _hear_pose(b)
	if e == null or e.car:
		return
	e.t = t
	e.buf.append(s)
	if e.buf.size() > 12:
		e.buf.pop_front()


func _hear_limp(from: int, t: float, b: StreamPeerBuffer) -> void:
	var e := _ours(b.get_u32(), b.get_u8(), from, t)
	var kind := b.get_u8()
	var ref := b.get_u32()
	var o := _gv(b)
	var list := []
	for i in Human.RAG.size():
		var at := _gh(b) + o
		list.append(Transform3D(Basis(_gq(b)), at))
	if e == null or e.car:
		return
	e.t = t
	_lay(e, [Net.now(), kind, ref, list])


func _lay(e: Ent, l: Array) -> void:
	var n: Npc = e.node
	if n.state != Npc.S.DOWN:
		n.state = Npc.S.DOWN
		n.collision_layer = 0
		n.human.ap.pause()
		n.human.pose.ik.clear()
		n.human.pose.sit = 0.0
		n.human.pose.legs = {}
		n.human.pose.stand = 0.0
	if not e.limp.is_empty() and e.limp[1] == l[1] and e.limp[2] == l[2]:
		e.limp_was = e.limp
	else:
		e.limp_was = []
	e.limp = l


func _frame(kind: int, ref: int) -> Node3D:
	match kind:
		1:
			if ref == net.id:
				return Game.world.player.haul.anchor
			return net.nicks[ref].anchor if net.nicks.has(ref) else null
		2:
			return holder(ref)
	return ground


# ---------------------------------------------------------------- showing it

## A vehicle that belongs to somebody else: driven to where it is there at this moment, worked out from where it was a moment ago.
func steer(v: Vehicle, dt: float) -> void:
	var e := ent(v)
	if e == null:
		return
	v.clock += dt
	if e.hook != 0:
		var truck := vehicle(e.hook)
		if truck and truck.hitch and truck.hitch.load == v and truck.hitch.raise > 0.02:
			_dress(v, e, dt)
			return
	if e.t < 0.0:
		return
	var ago := clampf((net.clock_of(e.owner) - e.t) * 0.001, 0.0, 0.25)
	if e.rest:
		ago = 0.0
	var turn := e.w * ago
	var way := e.v
	if turn.length() > 0.001:
		way = e.v.rotated(turn.normalized(), turn.length() * 0.5)
	var at := e.at + way * ago
	var q := e.q
	if turn.length() > 0.001:
		q = Quaternion(turn.normalized(), turn.length()) * e.q
	var err := at - v.global_position
	var off := (q * v.global_basis.get_rotation_quaternion().inverse()).normalized()
	if off.w < 0.0:
		off = -off
	var angle := off.get_angle()
	if err.length() > 5.0 or angle > 1.3 or (e.rest and v.freeze and err.length() > 0.03):
		if err.length() > 5.0 and v.has_meta("shown"):
			stats.jumps += 1
			if Settings.user_args.has("lan"):
				print("     jump: %s %.1f m, rest %s, hook %d, %.0f m off, given %.0f ms ago" % [v.kind, err.length(), e.rest, e.hook, at.distance_to(Game.player_pos()), Net.now() - e.given])
			stats.jump = maxf(stats.jump, err.length())
		v.freeze = false
		v.global_transform = Transform3D(Basis(q), at)
		v.linear_velocity = way
		v.angular_velocity = e.w
		v.reset_physics_interpolation()
	elif e.rest:
		if err.length() < 0.02 and angle < 0.02:
			if not v.freeze:
				v.freeze_mode = RigidBody3D.FREEZE_MODE_STATIC
				v.freeze = true
				v.global_transform = Transform3D(Basis(q), at)
		else:
			v.freeze = false
			v.linear_velocity = err * 9.0
			v.angular_velocity = off.get_axis().normalized() * angle * 9.0 if angle > 0.001 else Vector3.ZERO
	else:
		v.freeze = false
		var com := v.global_basis * v.center_of_mass
		var pull := 9.0
		v.angular_velocity = e.w + (off.get_axis().normalized() * angle * pull if angle > 0.001 else Vector3.ZERO)
		v.linear_velocity = way.rotated(turn.normalized(), turn.length() * 0.5) + err * pull if turn.length() > 0.001 else way + err * pull
		v.linear_velocity += v.angular_velocity.cross(com) - e.w.cross(com)
		if stats.err.size() < 40000 and v.driver is Nick:
			stats.err.append(err.length())
	v.set_meta("shown", true)
	_dress(v, e, dt)


func _dress(v: Vehicle, e: Ent, dt: float) -> void:
	var fwd := -v.global_basis.z
	v.speed = e.v.dot(fwd)
	if v.is_player:
		v.speed = v.linear_velocity.dot(fwd)
	if v.freeze and not v.engine_on and v.alarm <= 0.0:
		return
	if v is Bike:
		(v as Bike).show_as(dt)
		return
	for i in v.visual.wheels.size():
		var w: Dictionary = v.wheels[i]
		if e.hook == 0:
			w.spin = fmod(w.spin + v.speed / float(v.d.wheel_radius) * dt, TAU)
			(v.visual.wheels[i].get_child(0) as Node3D).rotation.x = -w.spin
		v.visual.wheels[i].rotation.y = v.steer_now if i < 2 else 0.0
	v.visual.steering.rotation.z = -v.steer_now * 6.0
	v._fx(dt, v.engine_on and v.hp > 0.0)


func walk(n: Npc, _dt: float) -> void:
	var e := ent(n)
	if e == null:
		return
	if n.state == Npc.S.DOWN:
		if e.limp.is_empty():
			return
		if e.hook != 0 and fast % 30 == 0:
			n.lies_in = holder(e.hook)
			if n.lies_in:
				e.hook = 0
		var f := _frame(e.limp[1], e.limp[2])
		if not is_instance_valid(f):
			return
		var k := 1.0
		if not e.limp_was.is_empty():
			k = clampf((Net.now() - e.limp[0]) / clampf(e.limp[0] - e.limp_was[0], 20.0, 200.0), 0.0, 1.0)
		var parts := {}
		for i in Human.RAG.size():
			var t: Transform3D = e.limp[3][i]
			if k < 1.0:
				t = (e.limp_was[3][i] as Transform3D).interpolate_with(t, k)
			parts[n.human.sk.find_bone("Bip01 " + Human.RAG[i][0])] = t
		n.human.pose.frame = f
		n.human.pose.in_frame = parts
		n.global_position = n.lying_at()
		return
	if e.buf.is_empty():
		return
	var t := net.clock_of(e.owner) - behind(e.owner) - 40.0
	var a: Dictionary = e.buf[0]
	var b: Dictionary = e.buf[-1]
	for i in range(e.buf.size() - 1, 0, -1):
		if e.buf[i - 1].t <= t:
			a = e.buf[i - 1]
			b = e.buf[i]
			break
	var k := clampf((t - a.t) / maxf(b.t - a.t, 1.0), 0.0, 1.0) if b.t > a.t else 1.0
	var p: Vector3 = (a.at as Vector3).lerp(b.at, k)
	if t > b.t:
		p += (b.vel as Vector3) * minf(t - b.t, 250.0) * 0.001
	p = Below.moved_on(p, (behind(e.owner) + 40.0) * 0.001)
	if n.global_position.distance_to(p) > 3.0:
		n.global_position = p
		n.reset_physics_interpolation()
	n.global_position = p
	n.velocity = b.vel
	n.facing = lerp_angle(a.yaw, b.yaw, k)
	n.rotation.y = n.facing
	n.human.play(b.anim, b.speed)
	if n.human.holds != b.tool:
		n.human.tool(b.tool)
	wear_pose(n.human.pose, a.pose, b.pose, k)
