class_name Joint extends Node
## Crimes done together. A crime runs on the PC of whoever started it. The others hear what has to be done and where, and get the parts of the
## work that are free just now ("hands"): whoever finishes one says so, and it counts as if it had been done over there.
## What a crime puts in the street besides people and cars is built on the other PCs by the same class, as a copy that decides nothing.
const NEAR := 75.0                         # this near to it and he is in on it
const FAR := 330.0
const TRUCK := ["rip", "armored", "scam", "bank"]   # these need the tow truck
const MORE := 0.22                         # what each extra player adds to the pay
static var me: Joint
var net: Net
var jobs := {}                             # who started it -> {kind, home, text, at, end, bar, hands, show}
var copies := {}                           # who started it -> Crime
var crew := {}                             # my own: number -> {gone, did}
var done := {}                             # hands that somebody has finished: key -> [who, thing]
var hands := {}                            # what is free in mine: key -> [text, place, reach, seconds, with something in hand]
var with := 0                              # whose I am in on
var held := 0.0
var at_it := ""
var rest := {}                             # key -> until when it isn't offered again
var said := {}
var beat := 0
var mine: Crime


func _enter_tree() -> void:
	me = self


func _exit_tree() -> void:
	for c: Variant in copies.values():
		if is_instance_valid(c):
			c.free()
	if me == self:
		me = null


func _ready() -> void:
	process_physics_priority = 96
	net.told.connect(_told)
	net.left.connect(_left)
	net.tell(0, "crime?", [])


# ---------------------------------------------------------------- questions

## Everybody who helps with mine and is about.
static func mates() -> Array[Nick]:
	var out: Array[Nick] = []
	if me:
		for who: int in me.crew:
			var n: Nick = me.net.nicks.get(who)
			if n and not n.buf.is_empty() and not n.jailed:
				out.append(n)
	return out


static func extra() -> int:
	return me.crew.size() if me else 0


## Somebody else is on it already, or has the truck out. The words for it, or nothing.
static func in_the_way(kind: String, at: Vector3) -> String:
	if me == null:
		return ""
	for who: int in me.jobs:
		var j: Dictionary = me.jobs[who]
		if j.kind == kind and (kind in ["bank", "money"] or (j.first as Vector3).distance_to(at) < 60.0):
			return "%s is on it already" % Lobby.me.name_of(who)
		if kind in TRUCK and j.kind in TRUCK:
			return "The tow truck is out on %s's job" % Lobby.me.name_of(who)
	return ""


# ---------------------------------------------------------------- mine

## Offers a piece of the work to the others. The number of whoever has just finished it, or 0.
func lend(key: String, text: String, at: Vector3, reach: float, seconds: float, with_thing: int, on := -1) -> int:
	hands[key] = [text, at.snapped(Vector3.ONE * 0.1), reach, seconds, with_thing, on]
	if not done.has(key):
		return 0
	var who: int = done[key][0]
	thing = done[key][1]
	done.erase(key)
	if crew.has(who):
		crew[who].did = true
	return who


var thing: Junk                            # what he put down with it


func _physics_process(dt: float) -> void:
	if Game.world == null or Game.world.mission == null or net.ledger == null:
		return
	beat += 1
	var c: Crime = Game.world.mission.crimes.active if Game.world.mission.crimes else null
	if c != mine:
		if mine != null or not said.is_empty():
			net.tell(0, "crime over", [ended])
		ended = ""
		mine = c
		crew.clear()
		been.clear()
		done.clear()
		hands.clear()
		said = {}
	if is_instance_valid(mine) and beat % 12 == 0:
		_say()
	for who: int in crew.keys():
		var n: Nick = net.nicks.get(who)
		if n == null:
			crew.erase(who)
	_copies()
	if beat % 20 == 0:
		_come_or_go()


var away := 0.0                            # how long I have been far off from it
var been := {}                             # who has been in on mine before: said only once
var ended := ""                            # how mine ended, for the others


func _say() -> void:
	var m := Game.world.mission
	var d := {"kind": mine.kind, "home": mine.home, "text": m.objective, "at": m.marker, "end": Net.common() + m.clock * 1000.0 if m.clock > 0.0 else -1.0, "bar": mine.bar(), "hands": hands.duplicate(), "show": mine.shown(), "crew": crew.keys()}
	if not said.is_empty() and absf(float(d.end) - float(said.end)) < 400.0:
		d.end = said.end
	var news := {}
	for k: String in d:
		if said.is_empty() or not Ledger.same(d[k], said[k]):
			if k in ["home", "at"] and not said.is_empty() and (d[k] as Vector3).is_finite() and (said[k] as Vector3).is_finite() and (d[k] as Vector3).distance_to(said[k]) < 1.0:
				continue
			news[k] = d[k]
	if news.is_empty():
		return
	if said.is_empty():
		news.first = mine.o.get("at", mine.home) if mine.o.get("at") is Vector3 else mine.home
	said.merge(news, true)
	net.tell(0, "job", [news])


## Something said out loud: everybody who is in on it hears it.
static func heard(lines: Array) -> void:
	if me and is_instance_valid(me.mine):
		for who: int in me.crew:
			me.net.tell(who, "crime say", [lines])


## The police know about it: so do those who had their hands in it.
static func hot(level: int) -> void:
	if me:
		for who: int in me.crew:
			if me.crew[who].did and me.net.nicks.has(who) and me.net.nicks[who].where().distance_to(Game.player_pos()) < 90.0:
				me.net.tell(who, "crime heat", [level])


# ---------------------------------------------------------------- the others'

func _come_or_go() -> void:
	var pp := Game.player_pos()
	if with != 0:
		away = away + 1.0 / 3.0 if jobs.has(with) and _gap(jobs[with], pp) > FAR else 0.0
		if not jobs.has(with) or is_instance_valid(mine) or (Mates.me and Mates.me.jailed) or away > 25.0:
			_out()
		return
	away = 0.0
	if is_instance_valid(mine) or (Mates.me and Mates.me.jailed):
		return
	for who: int in jobs:
		if jobs[who].kind != "chop" and _gap(jobs[who], pp) < NEAR and Under.below(pp) == Under.below((jobs[who].home as Vector3) if (jobs[who].home as Vector3).is_finite() else pp):
			with = who
			net.tell(who, "crime in", [true])
			Game.notice.emit("You're in on it with %s: %s" % [Lobby.me.name_of(who), str(Crime.KINDS.get(jobs[who].kind, {"name": "a job"}).name).to_lower()])
			return


func _gap(j: Dictionary, pp: Vector3) -> float:
	var best := 1e9
	for k: String in ["home", "at"]:
		if (j[k] as Vector3).is_finite():
			best = minf(best, Crime.flat(j[k], pp))
	if best > 1e8 and (j.first as Vector3).is_finite():
		best = Crime.flat(j.first, pp)
	return best


func _out() -> void:
	if net.nicks.has(with):
		net.tell(with, "crime in", [false])
	with = 0
	held = 0.0
	var m := Game.world.mission
	m.clock = -1.0
	m._objective("", Vector3.INF)


## Called in place of a crime of one's own. True when it has set the prompt.
func run(p: Player, dt: float) -> bool:
	var j: Dictionary = jobs.get(with, {})
	if j.is_empty():
		return false
	var m := Game.world.mission
	var words: String = j.text
	if j.kind == "bank" and j.show.has("parts"):
		var part: String = j.show.parts.get(Lobby.me.name_of(net.id), "")
		if part != "" and j.show.stage in ["sneak", "fight", "vault", "load", "wall", "bell", "climb", "sky", "rope"]:
			words += ".  You are " + CrimeBank.PARTS[part]
	m._objective(words, j.at)
	m.clock = (float(j.end) - Net.common()) * 0.001 if j.end > 0.0 else -1.0
	var best := ""
	if (p.state == Player.State.CAR if p.car else p.state == Player.State.FOOT and p.can_act()) and p.haul.who == null:
		var gap := 1e9
		for k: String in j.hands:
			var h: Array = j.hands[k]
			var at: Vector3 = h[1]
			if h[5] >= 0: # in the last car of a train
				if not is_instance_valid(Under.me) or Under.me.trains.size() <= h[5] or not Under.me.trains[h[5]].live:
					continue
				at = Under.me.trains[h[5]].cars[3].global_transform * at
			var off := Crime.flat(at, p.global_position)
			if (h[4] == 2) != (p.car != null):
				continue
			if off < h[2] and off < gap and absf(at.y - p.global_position.y) < 2.4 and Net.now() > float(rest.get(k, 0.0)) and (h[4] == 2 or (h[4] == 1) == (p.haul.thing != null)) and (h[4] != 1 or p.haul.thing.goods == "crime"):
				gap = off
				best = k
	if best == "":
		held = 0.0
		return false
	var h: Array = j.hands[best]
	if best != at_it:
		held = 0.0
		at_it = best
	Crime.key_at = Engine.get_physics_frames()
	if p.car and p.prompt != "":
		return false
	p.prompt = h[0]
	p.prompt_action = "shove"
	if h[3] <= 0.0:
		if not Input.is_action_just_pressed("shove"):
			return true
	else:
		if not Input.is_action_pressed("shove"):
			held = 0.0
			return true
		held += dt
		p.progress = held / float(h[3])
		if held < float(h[3]):
			return true
	held = 0.0
	p.progress = 0.0
	rest[best] = Net.now() + 700.0
	var t := 0
	if h[4] == 1:
		t = int(Loads.me.entry(p.haul.thing).get("id", 0))
	net.tell(with, "crime hand", [best, t])
	return true


## A blow with something heavy that may be part of the job.
func smash(at: Vector3, hard: float) -> void:
	if with != 0:
		net.tell(with, "crime smash", [at, hard])


## A car let down off my hook. True when it belongs to somebody's job.
func dropped(v: Vehicle) -> bool:
	if with == 0 or not v.has_meta("job"):
		return false
	net.tell(with, "crime dropped", [net.share.ref_of(v)])
	return true


## What a job of somebody else has standing about, as far as it is no person and no car.
func _copies() -> void:
	var pp := Game.player_pos()
	for who: int in jobs:
		var j: Dictionary = jobs[who]
		var on: bool = not (j.show as Dictionary).is_empty() and _gap(j, pp) < 260.0
		var c: Variant = copies.get(who)
		if on and not is_instance_valid(c):
			c = Crime.of(j.kind, Game.world.mission, {})
			c.copy = who
			add_child(c)
			copies[who] = c
		if on:
			c.mirror(j.show, get_physics_process_delta_time())
		elif is_instance_valid(c):
			c.vanish()
			c.queue_free()
			copies.erase(who)


func _told(from: int, what: String, a: Array) -> void:
	if Game.world == null or Game.world.mission == null or Game.world.mission.crimes == null:
		return
	match what:
		"job":
			if not jobs.has(from):
				jobs[from] = {"kind": "", "home": Vector3.INF, "first": Vector3.INF, "text": "", "at": Vector3.INF, "end": -1.0, "bar": [], "hands": {}, "show": {}, "crew": []}
				if a[0].has("kind") and a[0].kind not in ["chop", "shakedown"]:
					Game.notice.emit("%s has started something: %s%s" % [Lobby.me.name_of(from), str(Crime.KINDS.get(a[0].kind, {"name": "a job"}).name).to_lower(), ". It's on the map" if (a[0].home as Vector3).is_finite() else ""])
			jobs[from].merge(a[0], true)
		"crime over":
			_ended(from, str(a[0]))
		"crime?":
			said = {}
			Game.world.mission.crimes.told_spots = []
		"crime in":
			if a[0] and is_instance_valid(mine):
				if not crew.has(from):
					crew[from] = {"did": false}
					if been.has(from):
						return
					been[from] = true
					mine.joined(from)
					Game.notice.emit("%s is in on it" % Lobby.me.name_of(from))
			else:
				crew.erase(from)
		"crime hand":
			if hands.has(a[0]) and crew.has(from):
				var t: Junk = null
				if a[1] != 0:
					t = Loads.me.all.get(a[1], {}).get("node") as Junk
				done[a[0]] = [from, t]
		"crime smash":
			if is_instance_valid(mine) and crew.has(from):
				Law.me.by(from, mine.smash.bind(a[0], a[1]))
		"crime dropped":
			var v := net.share.vehicle(a[0])
			if v and is_instance_valid(mine):
				mine.dropped(v)
		"crime crash":
			if is_instance_valid(mine):
				mine.bumped(a[0])
		"crime take":
			var j: Dictionary = Loads.me.all.get(a[0], {})
			var p := Game.world.player
			if is_instance_valid(j.get("node")) and p.haul.thing == null and p.haul.who == null:
				p.haul.take(j.node)
		"crime say":
			if from == with:
				Game.world.mission.chatter.append_array(a[0])
		"crime heat":
			if from == with and a[0] > Game.wanted:
				Game.world.mission._alert(a[0])
		"warm":
			if net.hosting and a[0] == "-armored":
				Game.world.mission.crimes.rest = 900.0
			elif net.hosting:
				Crimes.warm(a[0], a[1])
		"spots":
			Game.world.mission.crimes.take_spots(a[0])
		"spot moved":
			if net.hosting:
				Game.world.mission.crimes.moved(a[0])


func _ended(from: int, text: String) -> void:
	if not jobs.has(from):
		return
	if with == from:
		_out()
		if text != "":
			Game.notice.emit(text)
	jobs.erase(from)
	_free(from)
	if is_instance_valid(copies.get(from)):
		copies[from].vanish()
		copies[from].queue_free()
	copies.erase(from)


func _left(who: int) -> void:
	crew.erase(who)
	if jobs.has(who):
		_ended(who, "The job went with %s" % Lobby.me.name_of(who))


## Whoever and whatever belonged to somebody's job is let go.
func _free(who: int) -> void:
	for e: Ent in net.share.ents.values():
		if is_instance_valid(e.node) and e.node.has_meta("job") and int(e.node.get_meta("job")) == who:
			e.node.remove_meta("job")
			if e.owner != net.id:
				continue
			e.node.keep = false
			if e.node is Npc:
				e.node.pinned = false
				if e.node.role == "mate":
					e.node.role = "ped"


## A thing out of a job goes, whoever has it now.
static func scrap(j: Junk) -> void:
	if me and Loads.me:
		var e := Loads.me.entry(j)
		if not e.is_empty() and e.owner != me.net.id:
			me.net.tell(0, "scrap", [e.id])


## Sends a piece into the hands of whoever took it off.
func hand_to(j: Junk, who: int) -> void:
	Loads.me._ours()
	var e := Loads.me.entry(j)
	if not e.is_empty():
		net.tell(who, "crime take", [e.id])
