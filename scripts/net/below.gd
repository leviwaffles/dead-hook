class_name Below extends Node
## The subway with several about. The trains follow the common clock, so they stand and go alike everywhere; what holds one up, or what is done to
## it, is said by whoever leads down there. The people of a station or a train are put there by one PC, and the others take them into their books.
const REACH := 230.0
static var me: Below
var net: Net
var beat := 0
var told_t := {}
var waits := {}                            # station -> how long nobody else's people have come


func _enter_tree() -> void:
	me = self


func _exit_tree() -> void:
	if me == self:
		me = null


func _ready() -> void:
	process_physics_priority = -15
	net.told.connect(_told)


## Somebody else below, near here. Those of a lower number go first.
static func ahead(at: Vector3, gap := REACH) -> bool:
	if me == null:
		return false
	for n: Nick in me.net.nicks.values():
		if n.id < me.net.id and not n.buf.is_empty() and n.where().y < -0.9 and n.where().distance_to(at) < gap:
			return true
	return false


## Whose word goes for a train: whoever robs it, or else the lowest number near it.
static func rules(t: Train) -> bool:
	if me == null:
		return true
	if _robs(t):
		return true
	for who: int in Joint.me.jobs:
		if Joint.me.jobs[who].kind == "money" and t.money:
			return false
	return not ahead(t.cars[1].global_position if t.live else Under.at(t.s).origin)


static func _robs(t: Train) -> bool:
	var c := Game.world.mission.crimes.active if Game.world.mission.crimes else null
	return c is CrimeMoney and (c as CrimeMoney).tr == t


## Whether the people of a place are somebody else's business: they are here already, or he is on his way there.
static func theirs(at: Vector3, train: int, st: int) -> bool:
	if me == null:
		return false
	for n: Variant in Game.world.crowd.npcs:
		if is_instance_valid(n) and n.ghost and n.has_meta("under"):
			var u: Array = n.get_meta("under")
			if train >= 0 and u[3] == train or st >= 0 and u[1] == st and u[0] == "clerk":
				return true
	return ahead(at, 150.0)


## Somebody who stays while I go: the people there are his from now on.
static func heir(at: Vector3) -> int:
	if me:
		for n: Nick in me.net.nicks.values():
			if not n.buf.is_empty() and n.where().y < -0.9 and n.where().distance_to(at) < REACH:
				return n.id
	return 0


func _physics_process(_dt: float) -> void:
	if not is_instance_valid(Under.me) or net.ledger == null:
		return
	beat += 1
	if beat % 10 == 0:
		_adopt()
		if Under.below(Game.player_pos()):
			_settle()
	if beat % 20 != 0 or not Under.below(Game.player_pos()):
		return
	for t in Under.me.trains:
		if t.cars.is_empty() or not rules(t):
			continue
		var l := Under.me.life
		var w := [t.no, snappedf(t.late, 0.02), snappedf(t.rate, 0.01), t.loose, t.money, t.hatched, l.case.has("node") and l.case.train == t, _robs(t)]
		if told_t.get(t.no) != w or beat % 120 == 0:
			told_t[t.no] = w
			net.tell(0, "train", w)


## People of a station that nobody else has filled after all.
func _settle() -> void:
	for st: int in Under.me.roots:
		if Under.me.life.clerks.has(st) or Under.STATIONS[st].get("dead", false) and Under.me.life.all.any(func(e: Dictionary) -> bool: return e.st == st) or not Under.me.life.props.has(st):
			waits.erase(st)
			continue
		if theirs(Under.at(Under.STATIONS[st].s).origin, -1, st):
			waits.erase(st)
			continue
		waits[st] = int(waits.get(st, 0)) + 1
		if waits[st] > 6:
			waits.erase(st)
			Under.me.life.people(st)


## Those another PC has put there go into the books here too, so that one can talk to them.
func _adopt() -> void:
	var l := Under.me.life
	for n: Variant in Game.world.crowd.npcs:
		if not is_instance_valid(n) or not n.has_meta("under") or l.all.any(func(e: Dictionary) -> bool: return is_same(e.n, n)):
			continue
		var u: Array = n.get_meta("under")
		var e := {"n": n, "st": u[1], "role": u[0], "path": [], "speed": 1.4, "train": null, "pose": u[2], "t": 4.0, "scare": 0.0}
		if u[3] >= 0 and Under.me.trains.size() > int(u[3]):
			e.train = Under.me.trains[u[3]]
		l.all.append(e)
		if u[0] == "clerk":
			l.clerks[u[1]] = e
	for e: Dictionary in l.all:
		if is_instance_valid(e.n) and e.n.ghost and e.n.has_meta("under"):
			var u: Array = e.n.get_meta("under")
			e.role = u[0]
			e.st = u[1]
			e.train = Under.me.trains[u[3]] if u[3] >= 0 and Under.me.trains.size() > int(u[3]) else null
			if e.pose != u[2]:
				l._pose(e, u[2])


## What one of mine is and does, for the others.
static func note(e: Dictionary) -> void:
	if me == null or not is_instance_valid(e.n) or e.n.ghost:
		return
	var u := [e.role, e.st, e.pose, (e.train as Train).no if e.train != null else -1]
	if e.n.get_meta("under", []) == u:
		return
	e.n.set_meta("under", u)
	var x := me.net.share.ent(e.n)
	if x:
		me.net.tell(0, "under", [x.id, u])


## Where something shown a moment late really is, when it stands in a train that has gone on since.
static func moved_on(p: Vector3, lag: float) -> Vector3:
	if p.y > -4.0 or not is_instance_valid(Under.me):
		return p
	for t in Under.me.trains:
		if not t.live or t.speed < 0.2:
			continue
		for i in 4:
			var at := t.car_at(i)
			if absf(Under.along(Under.find(p).x, at)) > 14.0:
				continue
			var l := Train.rest(at - t.speed * lag).affine_inverse() * p
			if absf(l.x) < 8.36 and absf(l.z) < 1.60 and l.y > -0.6 and l.y < 2.5:
				return Train.rest(at) * l
	return p


func _told(from: int, what: String, a: Array) -> void:
	if not is_instance_valid(Under.me):
		return
	match what:
		"train":
			for t in Under.me.trains:
				if t.no != a[0] or t.cars.is_empty() or _robs(t):
					continue
				if not a[7] and Under.below(Game.player_pos()) and rules(t) and from > net.id:
					return
				if absf(t.late - a[1]) > 0.15:
					t.late = a[1] if not t.live or absf(t.late - a[1]) > 4.0 else lerpf(t.late, a[1], 0.3)
				t.rate = a[2]
				if t.money != a[4]:
					t.set_money(a[4])
				t.loose = a[3]
				if a[5] and t.money and not t.hatched:
					t.open_hatch()
				var l := Under.me.life
				if a[6] and l.case.is_empty():
					l.lay_case(t)
				elif not a[6] and l.case.has("node") and l.case.train == t:
					l.no_case()
		"case taken":
			Under.me.life.no_case()
		"under":
			var e: Ent = net.share.ents.get(a[0])
			if e and is_instance_valid(e.node):
				e.node.set_meta("under", a[1])
		"train rest":
			if net.hosting:
				Under.own().rest = 1800.0
