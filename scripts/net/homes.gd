class_name Homes extends Node
## The garage with several in it. The host keeps it: Danny, the visitors, the police at the door, the clocks. What the others do there reaches
## him through the book (see Ledger) or as a short request, and what belongs to the building itself (doors, elevator) is told as it happens.
static var me: Homes
var net: Net
var lent_to := 0                 # who Danny is out with; 0 is nobody, or the host himself
var line: Array = []             # what the others want Danny to do with people, in the order they asked: [who, ids, rooms]
var using := {}                  # what somebody has open: title -> number
var mine := ""                   # and what this one has open
var fixed := {}
var said := []
var beat := 0.0
var tally := {}                  # what the others have done tonight, for the paper: number -> their numbers
var counted := {}
var hush := false                # a door that is opened because somebody else opened it


func _enter_tree() -> void:
	me = self


func _exit_tree() -> void:
	if me == self:
		me = null


func _ready() -> void:
	process_physics_priority = 90
	net.told.connect(_told)
	net.left.connect(_left)
	net.ledger.changed.connect(func(from: int, ops: Array) -> void: if from != net.id: fresh(ops))
	net.ledger.refused.connect(_undone)
	fixed = Hideout.data().fix.duplicate()
	Game.mode_changed.connect(_mode)


## Whoever keeps the garage: alone always, on the network only the host.
static func keeper() -> bool:
	return Net.me == null or Net.me.hosting


## A number for something in the book. On the network it is drawn so high that no two PCs draw the same one.
static func number() -> int:
	if Net.me:
		return randi_range(100000, 0x7ffffffffff)
	var d := Hideout.data()
	d.serial = int(d.serial) + 1
	return int(d.serial)


## True when it was sent to the host instead: whoever calls this is done then.
static func ask(what: String, args: Array = []) -> bool:
	if keeper():
		return false
	Net.me.tell(1, "do", [what, args])
	return true


static func name_() -> String:
	return Lobby.me.name_of(Net.me.id) if Net.me else ""


static func here(at: Vector3, gap := 70.0) -> bool:
	return Game.player_pos().distance_to(at) < gap or (Net.me != null and Share.near_others(at, gap))


## Something for the corner of everybody's screen but this one's.
static func tell(text: String, to := 0) -> void:
	if Net.me:
		Net.me.tell(to, "note", [text])


# ---------------------------------------------------------------- what has changed in the book

func fresh(ops: Array) -> void:
	var h := Hideout.me
	if h == null or not is_instance_valid(h.w) or not is_instance_valid(h.stuff):
		return
	var what := {}
	for op: Array in ops:
		what[str(op[0][1]) if op[0][0] == "house" and op[0].size() > 1 else str(op[0][0])] = true
	if what.has("truck"):
		for v: Variant in [Game.world.traffic.tow, Game.world.traffic.spare]:
			if is_instance_valid(v):
				Garage.fit(v)
	if what.has("fix"):
		for q: String in Hideout.FIX:
			if int(Hideout.data().fix.get(q, 0)) != int(fixed.get(q, 0)):
				h.made(q)
		fixed = Hideout.data().fix.duplicate()
	if what.has("own"):
		h._look_of_it()
		h._wagon()
	if what.has("guests") or what.has("out"):
		h.stuff.put("board")
	if what.has("barred") or what.has("propped"):
		Game.world.city.garage_door.pull(Garage.lever())
	if what.has("dog") and Mutt.me:
		Mutt.me.furnish()
	if what.has("tips"):
		h.stuff.put("wall")
	if what.has("arms") or what.has("gear"):
		Arms.show_rack()
	h._floors()


## The host said no to something: what was already done here is undone.
func _undone(ops: Array) -> void:
	fresh(ops)
	var p := Game.player()
	for op: Array in ops:
		if op[1] in ["take", "void"] and op[0] == ["house", "guests"] and is_instance_valid(p.haul.who): # somebody else had them on the shoulder first
			var n := p.haul.who
			if n.has_meta("file") and int(n.get_meta("file").id) == int(op[2].id):
				p.haul.drop()
				Game.world.crowd.npcs.erase(n)
				n.queue_free()


# ---------------------------------------------------------------- one at a time

func _mode(m: int) -> void:
	if mine != "" and m == Game.Mode.PLAY:
		net.tell(0, "using", [mine, false])
		mine = ""


## Whether this may be opened now. What somebody else is at says so.
func claim(title: String) -> bool:
	if mine != "":
		return true
	if using.has(title) and net.cards.has(using[title]):
		Game.notice.emit("%s is using that" % Lobby.me.name_of(using[title]))
		return false
	mine = title
	net.tell(0, "using", [title, true])
	return true


# ---------------------------------------------------------------- Danny

func _physics_process(dt: float) -> void:
	beat -= dt
	if beat > 0.0 or Hideout.me == null or Helper.me == null:
		return
	beat = 0.25
	if net.hosting:
		_next()
		var d := _danny()
		if d != said:
			said = d
			net.tell(0, "danny", [d])
		return
	var q := Game.stats.duplicate()
	q.erase("time")
	if q != counted:
		counted = q
		net.tell(1, "tally", [q])
	if not is_instance_valid(Helper.me.man) and not Helper.me.side.out:
		for n: Variant in Game.world.crowd.npcs:
			if is_instance_valid(n) and n.him:
				Helper.me.man = n


## As the others see him: what he is at, for whom, and what is still to come.
func _danny() -> Array:
	var h := Helper.me
	return [h.going.map(func(g: Dictionary) -> int: return int(g.id)), h.rooms, h.stage, h.work.status(), h.work.data().list.find(h.work.now) if not h.work.now.is_empty() else -1, net.id if h.side.out else lent_to, h.work.gone or not h.work.drive.is_empty(), int(h.h.guests.raid > 0.0)]


func _wear(d: Array) -> void:
	var h := Helper.me
	if h == null:
		return
	h.going = d[0].map(func(id: int) -> Dictionary: return _file(id)).filter(func(g: Dictionary) -> bool: return not g.is_empty())
	h.rooms = d[1]
	if not h.side.out:
		h.stage = d[2]
	h.work.shown = d[3]
	var list: Array = h.work.data().list
	h.work.now = list[d[4]] if d[4] >= 0 and d[4] < list.size() else {}
	lent_to = d[5]
	h.work.gone = d[6]
	h.h.guests.raid = float(d[7])


static func _file(id: int) -> Dictionary:
	for g: Dictionary in Guests.list() + Hideout.data().out:
		if int(g.id) == id:
			return g
	for n: Variant in Game.world.crowd.npcs:
		if is_instance_valid(n) and n.has_meta("file") and int(n.get_meta("file").id) == id:
			return n.get_meta("file")
	return {}


func _next() -> void:
	if line.is_empty() or Helper.busy() or not Helper.hired() or lent_to != 0 or Helper.me.side.out:
		return
	var o: Array = line.pop_front()
	var who: Array = o[1].map(func(id: int) -> Dictionary: return _file(id)).filter(func(g: Dictionary) -> bool: return not g.is_empty())
	if o[2]:
		Helper.me.tidy()
	else:
		Helper.me.order(who)


## Somebody wants him along. Whoever asks first gets him.
func _come(from: int) -> void:
	var h := Helper.me
	if h.side.out or lent_to != 0:
		tell("%s is out with %s" % [Helper.NAME, Lobby.me.name_of(net.id if h.side.out else lent_to)], from)
		if h.side.out:
			Bosses.me.say("taken")
		return
	if not is_instance_valid(h.man) or h.man.state != Npc.S.WAIT or h.man.ghost:
		return
	if Helper.busy():
		h.stop()
	h.work.pause()
	h.stage = ""
	h.way = []
	lent_to = from
	var e := net.share.ent(h.man)
	if e == null:
		lent_to = 0
		return
	net.share.give(e, from, "danny")
	for who: int in net.cards:
		if who != from:
			var t := "%s is out with %s" % [Helper.NAME, Lobby.me.name_of(from)]
			if who == net.id:
				Game.notice.emit(t)
			else:
				tell(t, who)
	Bosses.me.say("go")


## He has changed hands: to somebody who takes him along, or back to the host.
func handed(n: Npc, why: String) -> void:
	var h := Helper.me
	if why == "danny":
		h.man = n
		h.side.begin()
		Bosses.me.say("go")
	elif why == "danny home":
		lent_to = 0
		h.man = n
		n.led = true
		n.state = Npc.S.WAIT
		n.timer = 1e9
		h._home()
		Bosses.me.say("back")


## Whoever he was out with is done with him. gone: he walks back by himself, and stands at his post some time later.
func bring_back(n: Npc, gone: bool) -> void:
	if keeper():
		return
	Helper.me.man = null
	net.tell(1, "do", ["danny back", [gone]])
	if not gone and is_instance_valid(n):
		var e := net.share.ent(n)
		if e:
			net.share.give(e, 1, "danny home")


func _left(who: int) -> void:
	for t: String in using.keys():
		if using[t] == who:
			using.erase(t)
	line = line.filter(func(o: Array) -> bool: return o[0] != who)
	if net.hosting and lent_to == who:
		lent_to = 0
		var h := Helper.me
		h.man = null
		for n: Variant in Game.world.crowd.npcs.duplicate():
			if is_instance_valid(n) and n.him:
				Game.world.crowd.npcs.erase(n)
				n.queue_free()


# ---------------------------------------------------------------- what the others say

func _told(from: int, what: String, a: Array) -> void:
	var h := Hideout.me
	if h == null or not is_instance_valid(h.w):
		return
	match what:
		"do":
			if net.hosting:
				_do(from, a[0], a[1])
		"danny":
			if from == 1:
				_wear(a[0])
		"using":
			if a[1]:
				using[a[0]] = from
				if mine == a[0] and from < net.id: # both at once: the lower number has it
					mine = ""
					Game.set_mode(Game.Mode.PLAY)
					Game.notice.emit("%s was quicker" % Lobby.me.name_of(from))
			elif using.get(a[0], 0) == from:
				using.erase(a[0])
		"swing":
			for d in WalkDoor.all:
				if is_instance_valid(d) and d.global_position.distance_to(a[0]) < 0.3:
					hush = true
					d.swing(a[1])
					hush = false
					break
		"shelf":
			if Tunnel.built():
				Tunnel.me.swing()
		"lift":
			h.lift_to = a[0]
			Sfx.at("winch", Warehouse.at(-10.7, 18.4, h.w.platform.position.y), -3.0, 0.7)
		"tally":
			tally[from] = a[0]
		"grill":
			if Hangout.built():
				Hangout.me.on_the_grill(bool(a[0]))
		"call":
			Antenna.add(str(a[0]).left(220), a[1], str(a[2]).left(12))
		"note":
			Game.notice.emit(str(a[0]))


## Only what is listed here can be asked for.
func _do(from: int, what: String, a: Array) -> void:
	var h := Helper.me
	var who := Lobby.me.name_of(from)
	match what:
		"order":
			line.append([from, a[0], false])
			if Helper.busy() or lent_to != 0 or h.side.out:
				tell("%s does that after what he's doing now" % Helper.NAME, from)
				Bosses.me.say("wait")
		"tidy":
			line.append([from, [], true])
		"stop":
			h.stop()
		"drop job":
			var list: Array = Work.data().list
			for j: Dictionary in list.duplicate():
				if Work.words(j) == a[0]:
					h.work.drop(j)
		"blackout":
			Blackout.pull(bool(a[0]))
		"false call":
			Antenna.lie(a[0], str(a[1]).left(20))
		"watch":
			Lookout.post(a[0])
		"come":
			_come(from)
		"danny back":
			if lent_to == from and a[0]:
				lent_to = 0
				h.man = null
		"mark":
			var v := net.share.vehicle(a[0])
			if v:
				Work.mark(v, a[1])
		"keep here":
			var v := net.share.vehicle(a[0])
			if v:
				Garage.me.keep_here(v)
				if a[1]:
					Work.mark(v, false)
					var j := h.work.add("chop", v)
					if not j.is_empty():
						j.who = who
		"paper":
			Newspaper.note(a[0], a[1])
