class_name Ledger extends Node
## What belongs to all of them: money, garage, rooms, goods, everything the save knows. The host's copy counts.
## The rest of the game changes Save as it always did. Once a tick the changes are found here. A guest's go to the host as one package, and
## the host says yes to all of it or to nothing. On a no, the package is taken back, so nobody spends the same dollar twice.
const SHARED := ["cash", "truck", "garage", "yard", "known", "known2", "beaten", "heat", "blocks", "parts", "waiting", "armored_rest", "house", "reached"]
const OWN := ["carry", "shots", "wear", "mates", "marks", "plan"] # in Save.house, but everybody has his own
const CLOCKS := ["armored_rest", "known", "known2", "heat"] # these run by themselves: only the host's do
signal refused(what: Array)
signal changed(from: int, ops: Array)
var net: Net
var was := {}                    # as it was after the last look
var sent := {}                   # number of the package -> what was in it
var serial := 0
var by := {}                     # who earned and spent: number -> [in, out]
var said := {"packages": 0, "refused": 0}


static func state() -> Dictionary:
	var d := {}
	for k: String in SHARED:
		var v: Variant = read_of(k)
		if k == "house":
			v = (v as Dictionary).duplicate()
			for o: String in OWN:
				v.erase(o)
		d[k] = v
	return d


static func read_of(k: String) -> Variant:
	match k:
		"cash": return Save.cash
		"truck": return Save.truck
		"garage": return Save.garage
		"yard": return Save.yard
		"known": return Save.known
		"known2": return Save.known2
		"beaten": return Save.beaten
		"heat": return Save.heat
		"blocks": return Save.blocks
		"parts": return Save.parts
		"waiting": return Save.waiting
		"armored_rest": return Save.armored_rest
		"reached": return Save.reached
	return Save.house


static func write_of(k: String, v: Variant) -> void:
	match k:
		"cash": Save.cash = v
		"known": Save.known = v
		"known2": Save.known2 = v
		"beaten": Save.beaten = v
		"armored_rest": Save.armored_rest = v
		"reached": Save.reached = v
		"truck": Save.truck = v
		"garage": Save.garage.assign(v)
		"yard": Save.yard.assign(v)
		"heat": Save.heat = v
		"blocks": Save.blocks = v
		"parts": Save.parts.assign(v)
		"waiting": Save.waiting.assign(v)
		"house": Save.house = v


func _ready() -> void:
	process_physics_priority = 100     # after everything that may have changed something
	was = state().duplicate(true)


## A guest puts his own save aside and takes the host's.
static func take_on(all: Dictionary) -> void:
	Save.guest = true
	Save.read = true
	for k: String in SHARED:
		if all.has(k):
			write_of(k, all[k].duplicate(true) if all[k] is Dictionary or all[k] is Array else all[k])
	Hideout.data()


var tick := 0
var drifted := 0.0


func _physics_process(_dt: float) -> void:
	tick += 1
	if tick % 4 == 0:
		look()


func _only_clocks() -> bool:
	for k: String in SHARED:
		var v: Variant = read_of(k)
		if k == "house":
			for q: String in v:
				if q not in OWN and (not was.house.has(q) or not same(v[q], was.house[q])):
					var ops := []
					_diff(["house", q], was.house.get(q), v[q], was.house.has(q), ops)
					if not _drift(ops):
						return false
			if was.house.size() > v.size():
				return false
		elif not same(v, was[k]):
			var ops := []
			_diff([k], was[k], v, true, ops)
			if not _drift(ops):
				return false
	return true


## A clock that has run on a little, or somebody a bit hungrier: once a second is enough for that.
static func _drift(ops: Array) -> bool:
	return ops.all(func(o: Array) -> bool: return o[1] == "add" and o[2] is float and absf(o[2]) < 1.5)


func look(all := false) -> void:
	var ops := []
	if net.hosting and not all: # is it only the clocks?
		if Time.get_ticks_msec() - drifted < 1000.0 and _only_clocks():
			return
		drifted = Time.get_ticks_msec()
	for k: String in SHARED:
		var v: Variant = read_of(k)
		if k == "house":
			for q: String in v:
				if q in OWN:
					continue
				if not was.house.has(q) or not same(v[q], was.house[q]):
					_diff(["house", q], was.house.get(q), v[q], was.house.has(q), ops)
					was.house[q] = v[q].duplicate(true) if v[q] is Dictionary or v[q] is Array else v[q]
			for q: String in was.house.keys():
				if not v.has(q):
					ops.append([["house", q], "del", was.house[q]])
					was.house.erase(q)
		elif not same(v, was[k]):
			if net.hosting or k not in CLOCKS:
				_diff([k], was[k], v, true, ops)
				was[k] = v.duplicate(true) if v is Dictionary or v is Array else v
			else:
				write_of(k, was[k].duplicate(true) if was[k] is Dictionary else was[k])
	if ops.is_empty():
		return
	if net.hosting:
		_book(1, ops, Till.taken())
		net.tell(0, "ledger", [0, 1, ops])
		return
	serial += 1
	sent[serial] = ops
	said.packages += 1
	net.tell(1, "package", [serial, ops, Till.taken()])


static func same(a: Variant, b: Variant) -> bool:
	return typeof(a) == typeof(b) and a == b


static func _mark(e: Variant) -> Variant:
	if e is Dictionary:
		for k: String in ["id", "uid"]:
			if e.has(k):
				return [k, e[k]]
		if e.has("state") and e.state is Dictionary and e.state.has("uid"):
			return ["uid", e.state.uid]
	return null


## What has to be done to a to make it b. Every step also says what was there before, so that it can be undone.
static func _diff(path: Array, a: Variant, b: Variant, had: bool, ops: Array) -> void:
	if not had or typeof(a) != typeof(b):
		if (a is int or a is float) and (b is int or b is float):
			ops.append([path, "add", b - a])
			return
		ops.append([path, "set", _copy(b), had, _copy(a)])
		return
	if b is int or b is float:
		ops.append([path, "add", b - a])
	elif b is Dictionary:
		for k: Variant in b:
			if k is String and k == "in" and path.size() > 1 and path[1] == "gear": # what is loaded: everybody's own
				continue
			if not a.has(k) or not same(a[k], b[k]):
				_diff(path + [k], a.get(k), b[k], a.has(k), ops)
		for k: Variant in a:
			if not b.has(k):
				ops.append([path + [k], "del", _copy(a[k])])
	elif b is Array:
		var ma: Array = a.map(func(e: Variant) -> Variant: return _mark(e))
		var mb: Array = b.map(func(e: Variant) -> Variant: return _mark(e))
		if a.size() == b.size() and not b.is_empty() and mb[0] == null and not b[0] is Dictionary and not b[0] is String:
			ops.append([path, "set", _copy(b), true, _copy(a)]) # numbers in a row: their places count
			return
		var left: Array = a.duplicate()
		for i in b.size():
			var at := left.find(b[i])
			if at >= 0:
				left.remove_at(at)
				continue
			if mb[i] != null and ma.has(mb[i]):
				var o: Variant = a[ma.find(mb[i])]
				_diff(path + [{"of": mb[i]}], o, b[i], true, ops)
				left.erase(o)
				continue
			ops.append([path, "put", _copy(b[i])])
		for e: Variant in left:
			ops.append([path, "take", _copy(e)])
	else:
		ops.append([path, "set", b, true, a])


static func _copy(v: Variant) -> Variant:
	return v.duplicate(true) if v is Dictionary or v is Array else v


## Where a path leads: [what holds it, the key], or nothing.
static func _find(path: Array) -> Array:
	var at: Variant = read_of(path[0])
	if path.size() == 1:
		return [null, path[0]]
	for i in range(1, path.size()):
		var k: Variant = path[i]
		if k is Dictionary and k.has("of"):
			var hit := -1
			if at is Array:
				for n in at.size():
					if _mark(at[n]) == k.of:
						hit = n
						break
			if hit < 0:
				return []
			k = hit
		if i == path.size() - 1:
			return [at, k]
		if at is Dictionary:
			if not at.has(k):
				return []
			at = at[k]
		elif at is Array:
			at = at[k]
		else:
			return []
	return []


## One step on Save itself. False when it can't be done any more: what it wants to take is gone.
static func _do(op: Array) -> bool:
	var path: Array = op[0]
	var at := _find(path)
	if at.is_empty():
		return op[1] == "del" or op[1] == "take"
	var home: Variant = at[0]
	var k: Variant = at[1]
	var now: Variant = read_of(k) if home == null else (home.get(k) if home is Dictionary else home[k])
	match op[1]:
		"add":
			var v: Variant = (now if now != null else 0) + op[2]
			if home == null:
				write_of(k, v)
			else:
				home[k] = v
		"set":
			if home == null:
				write_of(k, _copy(op[2]))
			else:
				home[k] = _copy(op[2])
		"del":
			if home is Dictionary:
				home.erase(k)
		"put":
			if now == null:
				if home == null:
					return false
				home[k] = []
				now = home[k]
			now.append(_copy(op[2]))
		"take":
			if now == null:
				return false
			var i: int = now.find(op[2])
			if i < 0 and _mark(op[2]) != null:
				for n: int in now.size():
					if _mark(now[n]) == _mark(op[2]):
						i = n
						break
			if i < 0:
				return false
			now.remove_at(i)
	return true


static func _undo(op: Array) -> Array:
	match op[1]:
		"add": return [op[0], "add", -op[2]]
		"set": return [op[0], "set", op[4], true, op[2]] if op[3] else [op[0], "del", op[2]]
		"del": return [op[0], "set", op[2], false, null]
		"put": return [op[0], "take", op[2]]
	return [op[0], "put", op[2]]


## Whether a package can still be carried out as a whole.
static func _fits(ops: Array) -> bool:
	var takes := {}
	for op: Array in ops:
		if op[1] == "add" and op[0].size() == 1 and op[0][0] == "cash" and Save.cash + op[2] < 0:
			return false
		if op[1] == "add" and op[2] < 0 and op[0].size() > 1:
			var at := _find(op[0])
			if at.is_empty():
				return false
			var now: Variant = at[0].get(at[1], 0) if at[0] is Dictionary else at[0][at[1]]
			if (now is int or now is float) and now >= 0 and now + op[2] < -0.001 and now - op[2] >= 0: # nothing in here goes below nothing
				return false
		if op[1] == "take":
			var at := _find(op[0])
			if at.is_empty():
				return false
			var now: Variant = read_of(at[1]) if at[0] == null else (at[0].get(at[1]) if at[0] is Dictionary else at[0][at[1]])
			var m: Variant = _mark(op[2])
			var there: int = now.count(op[2]) if now is Array else 0
			if there == 0 and m != null and now is Array:
				there = now.filter(func(e: Variant) -> bool: return _mark(e) == m).size()
			var key := str(op[0]) + str(op[2])
			takes[key] = int(takes.get(key, 0)) + 1
			if there < takes[key]:
				return false
	return true


func _book(who: int, ops: Array, why := []) -> void:
	if net.hosting:
		Till.book(Lobby.me.name_of(who) if Lobby.me else "Nick", ops, why)
	for op: Array in ops:
		if op[1] == "add" and op[0] == ["cash"]:
			var e: Array = by.get(who, [0, 0])
			e[0 if op[2] > 0 else 1] += absi(op[2])
			by[who] = e
	changed.emit(who, ops)


## Done here without being taken for a change of our own.
func _carry_out(ops: Array) -> void:
	look(true)
	for op: Array in ops:
		_do(op)
	var now := state()
	var keys := {}
	for op: Array in ops:
		keys[op[0][0]] = true
		if op[0][0] == "house" and op[0].size() > 1:
			var q: Variant = op[0][1]
			if now.house.has(q):
				was.house[q] = _copy(now.house[q])
			else:
				was.house.erase(q)
	for k: String in keys:
		if k != "house":
			was[k] = _copy(now[k])


func _pending(path: Array) -> bool:
	return sent.values().any(func(l: Array) -> bool: return l.any(func(o: Array) -> bool: return o[1] == "set" and o[0] == path))


## Something has happened at the host's that he did before he hears of ours. What ours has to give back, if he says no, is what is there now.
func _rebase(ops: Array) -> void:
	for l: Array in sent.values():
		for o: Array in l:
			for q: Array in ops:
				if o[0] != q[0]:
					continue
				if o[1] == "take" and q[1] == "take" and (o[2] == q[2] or (_mark(o[2]) != null and _mark(o[2]) == _mark(q[2]))):
					o[1] = "void" # it is gone either way
				elif o[1] == "set" and q[1] == "set":
					o[3] = true
					o[4] = q[2]
					if o.size() < 6:
						o.append(true)
				elif o[1] == "del" and q[1] == "set":
					o[2] = q[2]


func hear(from: int, what: String, a: Array) -> void:
	match what:
		"package":
			if not net.hosting:
				return
			look()
			var no := str(net.told_no.call(from, a[1])) if net.told_no.is_valid() else ""
			if no != "" or not _fits(a[1]):
				said.refused += 1
				net.tell(from, "refused", [a[0], no])
				return
			_carry_out(a[1])
			_book(from, a[1], a[2] if a.size() > 2 and a[2] is Array else [])
			net.tell(from, "booked", [a[0]])
			for who in net.mp.get_peers():
				if who != from:
					net.tell(who, "ledger", [0, from, a[1]])
			Save.keep()
		"booked": # the host did it after everything he has told of since: so it holds here too
			var ops: Array = sent.get(a[0], [])
			sent.erase(a[0])
			var again := ops.filter(func(o: Array) -> bool: return o[1] == "set" and o.size() > 5 and not _pending(o[0]))
			if not again.is_empty():
				_carry_out(again)
		"refused":
			if sent.has(a[0]):
				var ops: Array = sent[a[0]].duplicate()
				sent.erase(a[0])
				ops.reverse()
				_carry_out(ops.filter(func(o: Array) -> bool: return o[1] != "void").map(func(o: Array) -> Array: return _undo(o)))
				said.refused += 1
				refused.emit(ops)
				Game.notice.emit(a[1] if a[1] != "" else "Somebody was quicker")
		"ledger":
			if from == 1:
				look(true) # what was done here a moment ago comes first
				_rebase(a[2])
				_carry_out(a[2])
				changed.emit(a[1], a[2])
