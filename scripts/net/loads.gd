class_name Loads extends Node
## Loose things with several about: bags, boxes, parts of cars, bags of money, and the wagon in the garage. Each has one owner, who works out
## where it is; the others show it there. Whoever picks one up owns it from then on, and what lies in a car belongs to whoever has the car.
const HELD := 1
const IN := 2
const LOOSE := 3
const SPREAD := 100000000
static var me: Loads
var net: Net
var all := {}                    # number -> {id, node, owner, epoch, made, props, st, said, at, vel, t}
var of := {}                     # node instance -> entry
var serial := 0
var beat := 0
var cart := {"owner": 1, "epoch": 0, "at": Transform3D.IDENTITY, "by": 0, "front": -1.0, "said": [], "t": 0.0}


func _enter_tree() -> void:
	me = self


func _exit_tree() -> void:
	if me == self:
		me = null


func _ready() -> void:
	process_physics_priority = 95
	serial = randi() % 1000000
	net.told.connect(_told)
	net.left.connect(_left)
	net.tell(0, "things?", [])


func entry(j: Node) -> Dictionary:
	return of.get(j.get_instance_id(), {})


static func mine(j: Node) -> bool:
	return me == null or me.entry(j).get("owner", me.net.id) == me.net.id


## In the hands of somebody else.
static func taken(j: Node) -> bool:
	if me == null:
		return false
	var e := me.entry(j)
	return not e.is_empty() and e.owner != me.net.id and e.st[0] == HELD


# ---------------------------------------------------------------- our own

func _physics_process(dt: float) -> void:
	if Game.world == null or Game.world.player == null or net.ledger == null:
		return
	beat += 1
	if beat % 3 == 0:
		_ours()
	if beat % 15 == 0:
		_touch()
	for e: Dictionary in all.values():
		if e.owner != net.id:
			_show(e, dt)
	_wagon(dt)


func _ours() -> void:
	for j: Variant in Junk.all:
		if is_instance_valid(j) and j.is_inside_tree() and not j.is_queued_for_deletion() and not of.has(j.get_instance_id()) and j.has_meta("made"):
			if j.get_meta("made")[0] == "lift" and all.values().any(func(o: Dictionary) -> bool: return o.made[0] == "lift" and o.owner != net.id and o.made[1] == j.get_meta("made")[1] and (o.made[2] as Vector3).distance_to(j.get_meta("made")[2]) < 0.05):
				_let_go(j) # somebody else had it off the pavement already
				Junk.all.erase.call_deferred(j)
				j.queue_free()
				continue
			serial += 1
			var e := {"id": serial * 8 + randi() % 8, "node": j, "owner": net.id, "epoch": 0, "made": j.get_meta("made"), "props": _props(j), "st": [], "said": [], "since": 0.0, "lost": 0.0}
			e.id = hash([net.id, serial, Time.get_ticks_usec()])
			all[e.id] = e
			of[j.get_instance_id()] = e
			e.st = _state(j)
			e.said = e.st
			net.tell(0, "thing", [_words(e)])
	for e: Dictionary in all.values():
		if e.owner != net.id:
			continue
		var j: Variant = e.node
		if not is_instance_valid(j) or j.is_queued_for_deletion() or not Junk.all.has(j):
			_forget(e, true)
			continue
		var props := _props(j)
		if props != e.props:
			e.props = props
			net.tell(0, "thing", [_words(e)])
		e.st = _state(j)
		if e.st[0] == IN and e.st[1] != 0: # it goes with the car
			var o := net.share.ents.get(e.st[1]) as Ent
			if o and o.owner != net.id and net.cards.has(o.owner) and not Game.world.player.haul.laying.any(func(d: Dictionary) -> bool: return d.get("junk") == j):
				_hand(e, o.owner)
				continue
		if _same(e.st, e.said):
			continue
		var steady: bool = e.st[0] != LOOSE or e.said.is_empty() or e.said[0] != LOOSE or e.st[4]
		if not steady and beat % 6 != 0:
			continue
		e.said = e.st
		net.tell(0, "where", [e.id, e.epoch, e.st])


static func _same(a: Array, b: Array) -> bool:
	if a.size() != b.size() or a.is_empty() or a[0] != b[0]:
		return false
	if a[0] == LOOSE:
		return a[4] == b[4] and (a[1] as Transform3D).origin.distance_to((b[1] as Transform3D).origin) < 0.01 and (a[1] as Transform3D).basis.get_rotation_quaternion().angle_to((b[1] as Transform3D).basis.get_rotation_quaternion()) < 0.03
	return a == b


func _state(j: Junk) -> Array:
	var h := Game.world.player.haul
	if h.thing == j:
		return [HELD, net.id]
	if is_instance_valid(j.lies_in):
		var to := j.transform
		var squash := j.inner.scale.y
		for d: Dictionary in h.laying:
			if d.get("junk") == j:
				to = d.to
				squash = d.squash
		return [IN, net.share.ref_of(j.lies_in), j.lies_at, to, j.top, j.foot, squash]
	if j.body:
		return [LOOSE, j.global_transform.orthonormalized(), j.body.linear_velocity, j.body.angular_velocity, j.body.sleeping]
	return [LOOSE, j.global_transform.orthonormalized(), Vector3.ZERO, Vector3.ZERO, true]


func _props(j: Junk) -> Array:
	return [j.goods, j.hot, j.worth, j.tag, j.has_meta("native"), j.has_meta("stored"), j.get_meta("tint", Color(0, 0, 0, 0)), j.get_meta("crime", "")]


func _words(e: Dictionary) -> Array:
	return [e.id, e.epoch, e.owner, e.made, e.props, e.st]


func _forget(e: Dictionary, tell := false) -> void:
	if tell:
		net.tell(0, "thing gone", [e.id, e.epoch])
	all.erase(e.id)
	for k: int in of.keys():
		if is_same(of[k], e):
			of.erase(k)


## Somebody took it in his hands here, or drives into it.
func took(j: Junk) -> void:
	var e := entry(j)
	if e.is_empty() or e.owner == net.id:
		return
	e.owner = net.id
	e.epoch += 1
	e.st = [HELD, net.id]
	e.said = e.st
	net.tell(0, "where", [e.id, e.epoch, e.st])


func _hand(e: Dictionary, to: int) -> void:
	e.owner = to
	e.epoch += 1
	e.said = e.st
	net.tell(0, "yours", [e.id, e.epoch, to, e.st])


## A car of ours that is about to run into something that lies about: from now on it is ours, and rolls.
func _touch() -> void:
	var p := Game.world.player
	if p.car == null or not net.share.mine(p.car):
		return
	for e: Dictionary in all.values():
		if e.owner == net.id or not is_instance_valid(e.node) or e.st[0] != LOOSE:
			continue
		var gap: float = e.node.global_position.distance_to(p.car.global_position)
		if gap > 5.0 + p.car.linear_velocity.length() * 0.5:
			continue
		if net.nicks.has(e.owner) and net.nicks[e.owner].where().distance_to(e.node.global_position) < gap and not e.st[4]:
			continue
		took(e.node)
		e.node.release(e.st[2], e.st[3], false)


# ---------------------------------------------------------------- the others'

func _told(from: int, what: String, a: Array) -> void:
	if Game.world == null or Game.world.player == null or net.ledger == null:
		return
	match what:
		"things?":
			for e: Dictionary in all.values():
				if e.owner == net.id:
					net.tell(from, "thing", [_words(e)])
			if cart.owner == net.id:
				net.tell(from, "wagon", _cart_words())
		"thing":
			_new(from, a[0])
		"where":
			var e: Dictionary = all.get(a[0], {})
			if not e.is_empty() and _theirs(e, from, a[1]):
				e.st = a[2]
				e.t = Net.now()
		"yours":
			var e: Dictionary = all.get(a[0], {})
			if e.is_empty() or a[1] <= e.epoch and e.owner != from:
				return
			e.epoch = a[1]
			e.st = a[3]
			if a[2] == net.id:
				_show(e, 1.0)
				if is_instance_valid(e.node):
					e.owner = net.id
					e.said = e.st
				return
			e.owner = a[2]
		"scrap":
			var e: Dictionary = all.get(a[0], {})
			if not e.is_empty() and e.owner == net.id:
				net.tell(0, "thing gone", [e.id, e.epoch])
				_bin(e)
		"thing gone":
			var e: Dictionary = all.get(a[0], {})
			if not e.is_empty() and e.owner == from:
				_bin(e)
		"wagon":
			_cart(from, a)


## Whether his word about it counts; if so it is his from here on.
func _theirs(e: Dictionary, from: int, epoch: int) -> bool:
	if e.owner == from:
		if epoch < e.epoch:
			return false
		e.epoch = epoch
		return true
	if epoch < e.epoch or (epoch == e.epoch and e.owner < from):
		if e.owner == net.id:
			net.tell(from, "where", [e.id, e.epoch, e.st])
		return false
	var was: int = e.owner
	e.owner = from
	e.epoch = epoch
	if was == net.id and is_instance_valid(e.node):
		_let_go(e.node)
	return true


## Out of our own hands: somebody else has it.
func _let_go(j: Junk) -> void:
	var h := Game.world.player.haul
	if h.thing == j:
		h.thing = null
		h.heave = -1.0
		Game.notice.emit("Somebody was quicker")
	h.laying = h.laying.filter(func(d: Dictionary) -> bool: return d.get("junk") != j)
	if j.body or j.get_parent() != Game.world:
		j.hold(Game.world)


func _new(from: int, w: Array) -> void:
	var e: Dictionary = all.get(w[0], {})
	if not e.is_empty():
		if _theirs(e, from, w[1]):
			e.st = w[5]
			_wear(e, w[4])
		return
	if w[3][0] == "lift": # both took the same one off the pavement
		_ours()
		for o: Dictionary in all.values():
			if o.made[0] == "lift" and o.made[1] == w[3][1] and (o.made[2] as Vector3).distance_to(w[3][2]) < 0.05 and o.owner == net.id and o.epoch == 0:
				if net.id < from:
					return # he hears the same from us
				if is_instance_valid(o.node):
					_let_go(o.node)
				_bin(o)
	e = {"id": w[0], "epoch": w[1], "owner": w[2], "made": w[3], "props": w[4], "st": w[5], "said": [], "node": null, "t": Net.now(), "since": 0.0, "lost": 0.0}
	all[e.id] = e
	_show(e, 1.0)


func _wear(e: Dictionary, props: Array) -> void:
	e.props = props
	var j: Variant = e.node
	if not is_instance_valid(j):
		return
	j.goods = props[0]
	j.hot = props[1]
	j.worth = props[2]
	j.tag = props[3]
	if props[4]:
		j.set_meta("native", true)
	if props[5]:
		j.set_meta("stored", true)
	j.set_meta("tint", props[6])
	if props[7] != "":
		j.set_meta("crime", props[7])


func _bin(e: Dictionary) -> void:
	var j: Variant = e.node
	_forget(e)
	if is_instance_valid(j):
		if Game.world.player.haul.thing == j:
			Game.world.player.haul.thing = null
		Junk.all.erase(j)
		if j.body:
			j.body.queue_free()
		else:
			j.queue_free()


## A copy of it for this PC. Null while what it is made from isn't there.
func _build(e: Dictionary) -> Junk:
	var m: Array = e.made
	var at := Vector3(0, -60, 0)
	var j: Junk = null
	match m[0]:
		"lift":
			var f := Junk.find(m[1], m[2])
			j = Junk.lift(f.root, f.world, f.entry) if not f.is_empty() else Junk.make(m[1], at)
		"make":
			j = Junk.make(m[1], at, 0.0, m[2], m[3])
		"treasure":
			j = Junk.treasure(m[1], m[2], at)
		"chop":
			var v := net.share.vehicle(m[1])
			if v:
				for q: Dictionary in CrimeChop.everything(v):
					if CrimeChop.key(q) == m[2]:
						var made := CrimeChop.piece(v, q)
						j = Junk.pack(made[0], made[1], m[3], at)
						break
			if j == null:
				var n := Node3D.new()
				var k := Kit.new()
				k.rbox(Props.steel(), (m[4] as Vector3) * -0.5, m[4], 0.03)
				k.commit(n, "piece", true, 60.0)
				j = Junk.pack(n, m[4], m[3], at)
	if j:
		j.set_meta("made", m)
	return j


## Where the owner has it at this moment.
func _show(e: Dictionary, dt: float) -> void:
	var st: Array = e.st
	var to: Node3D = Game.world
	match int(st[0]):
		HELD:
			to = net.nicks[st[1]].anchor if net.nicks.has(st[1]) else null
		IN:
			to = net.share.holder(st[1])
	if not is_instance_valid(to): # out of sight, with whoever has it
		if is_instance_valid(e.node):
			e.node.visible = false
		return
	var j: Variant = e.node
	if not is_instance_valid(j):
		e.since -= dt
		if e.since > 0.0:
			return
		e.since = 1.0
		if st[0] == LOOSE and (st[1] as Transform3D).origin.distance_to(Game.player_pos()) > 230.0:
			return
		j = _build(e)
		if j == null:
			return
		e.node = j
		of[j.get_instance_id()] = e
		_wear(e, e.props)
	if j.body or j.get_parent() != to:
		var t: Transform3D = j.global_transform
		j.hold(to)
		if t.origin.y > -50.0 and t.origin.distance_to(to.global_position) < 6.0:
			j.global_transform = t
	match int(st[0]):
		HELD:
			j.visible = true
			var goal := Transform3D(Basis(Vector3.RIGHT, 1.2 if j.id == "old_tyre" else -0.10), Vector3(0, 1.12 - maxf(0.0, j.size.y * 0.5 - 0.30) * 0.8, -(0.42 + j.size.z * 0.5)))
			j.transform = j.transform.orthonormalized().interpolate_with(goal, minf(1.0, dt * 9.0))
		IN:
			j.visible = st[2] != "back" or not to is Vehicle and not to is Dumpster or Haul._seen_in(to)
			j.lies_in = to
			j.lies_at = st[2]
			j.top = st[4]
			j.foot = st[5]
			j.transform = j.transform.orthonormalized().interpolate_with(st[3], minf(1.0, dt * 8.0))
			j.inner.scale = j.inner.scale.lerp(Vector3(1.0, st[6], 1.0), minf(1.0, dt * 8.0))
		LOOSE:
			j.visible = true
			j.lies_in = null
			var t: Transform3D = st[1]
			if not st[4]:
				t.origin += (st[2] as Vector3) * clampf((Net.now() - float(e.get("t", 0.0)) + net.rtt.get(e.owner, 0.0) * 0.5) * 0.001, 0.0, 0.25)
			if j.global_position.distance_to(t.origin) > 6.0:
				j.global_transform = t
			else:
				j.global_transform = j.global_transform.orthonormalized().interpolate_with(t, minf(1.0, dt * 14.0))


## Somebody has left. What he had in his hands lies in the garage; the rest stays where it is and is the host's.
func _left(who: int) -> void:
	for e: Dictionary in all.values():
		if e.owner != who:
			continue
		e.owner = 1
		e.epoch += 1
		if net.hosting:
			var held: bool = e.st[0] == HELD
			if held:
				e.st = [LOOSE, Transform3D(Basis.IDENTITY, Share.HALL + Vector3(-1.2 - 0.6 * (absi(e.id) % 5), 0.6, 0.4)), Vector3.ZERO, Vector3.ZERO, false]
			_show(e, 1.0)
			if not is_instance_valid(e.node):
				_forget(e, true)
				continue
			if e.st[0] == LOOSE:
				e.node.global_transform = e.st[1]
				e.node.release(Vector3.ZERO, Vector3.ZERO, false)
			net.tell(0, "where", [e.id, e.epoch, e.st])
	if cart.owner == who:
		cart.owner = 1
		cart.epoch += 1
		cart.by = 0


# ---------------------------------------------------------------- the wagon

static func wagon_mine() -> bool:
	return me == null or me.cart.owner == me.net.id


static func wagon_by() -> int:
	return me.cart.by if me and me.cart.owner != me.net.id else 0


func pull() -> void:
	if cart.owner != net.id:
		cart.owner = net.id
		cart.epoch += 1
	cart.by = net.id


func _cart_words() -> Array:
	var w := Wagon.mine
	if not is_instance_valid(w):
		return [cart.epoch, cart.at, 0, -1.0]
	return [cart.epoch, w.global_transform, net.id if w.held else 0, w.front]


func _wagon(dt: float) -> void:
	var w := Wagon.mine
	if not is_instance_valid(w) or not w.is_inside_tree():
		return
	if cart.owner == net.id:
		if beat % 5 == 0:
			var said := _cart_words()
			if cart.said.is_empty() or said[2] != cart.said[2] or said[3] != cart.said[3] or said[0] != cart.said[0] or not (said[1] as Transform3D).is_equal_approx(cart.said[1]):
				cart.said = said
				net.tell(0, "wagon", said)
		return
	if cart.t == 0.0:
		return
	var was := w.global_position
	if was.distance_to(cart.at.origin) > 4.0:
		w.global_transform = cart.at
	else:
		w.global_transform = w.global_transform.orthonormalized().interpolate_with(cart.at, minf(1.0, dt * 10.0))
	w.roll(was)
	w.front = cart.front
	w.tongue.position.z = cart.front * Wagon.HALF.y
	var n: Nick = net.nicks.get(cart.by)
	if n:
		var hand := n.where() + Vector3.UP * 0.82
		if w.tongue.global_position.distance_to(hand) > 0.2:
			w.tongue.look_at(hand, Vector3.UP)


func _cart(from: int, a: Array) -> void:
	if a[0] < cart.epoch or (a[0] == cart.epoch and cart.owner != from and cart.owner < from):
		return
	if cart.owner == net.id and from != net.id and is_instance_valid(Wagon.mine) and Wagon.mine.held:
		Wagon.mine.held = false
		Game.notice.emit("Somebody was quicker")
	cart.owner = from
	cart.epoch = a[0]
	cart.at = a[1]
	cart.by = a[2]
	cart.front = a[3]
	cart.t = Net.now()
