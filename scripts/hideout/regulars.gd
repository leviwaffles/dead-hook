class_name Regulars extends Node
## Twenty-one people who live here. Each has a home, a job, places they like, somebody they know, and a timetable for the night.
## Far from the player, one is only a line in that timetable. Close by, they are really on their way there, on foot or at the wheel.
## Night runs from eight in the evening to five in the morning, an hour every three minutes, and then the next evening begins.
const HOUR := 180.0
const FROM := 20.0
const TILL := 29.0
const WALK := 1.45
const DRIVE := 9.0
const NEAR := 72.0
## Where somebody can be: the pavement in front of it. Homes are written in the lists below.
const PLACES := {
	"diner": [Vector3(-45.2, 0.15, 31.5), "the Blue Comet"], "bar": [Vector3(27.2, 0.15, 31.5), "the Rookery"], "pawn": [Vector3(-5.2, 0.15, 31.5), "the pawnshop"],
	"clothes": [Vector3(-42.8, 0.15, 31.5), "the clothing store"], "guns": [Vector3(47.2, 0.15, 31.5), "the laundromat"], "deli": [Vector3(11.0, 0.15, 31.4), "Orlo's deli"],
	"news": [Vector3(48.0, 0.15, -31.4), "the newsstand"], "checks": [Vector3(-38.0, 0.15, -31.4), "the check-cashing place"], "subway": [Vector3(26.0, 0.15, 47.2), "the subway stairs"],
	"alley": [Vector3(-0.5, 0.15, 31.2), "the alley behind the pawnshop"], "corner": [Vector3(57.4, 0.15, -12.0), "the corner by the newsstand"], "wall": [Vector3(-57.4, 0.15, -8.0), "the dark side of the block"],
}
## name, look, kind, home, what they do, friends (by number), and where they are from which hour on. drive: in a car of their own.
const ALL := [
	["Leonard Fitch", ["coat", {"tint": Color(0.80, 0.78, 0.70)}], "clerk", Vector3(-150, 0.15, 31.4), "does the books for half the block", [4, 11], [[20, "home"], [20.6, "diner"], [22.5, "checks"], [24.2, "diner"], [26.5, "home"]]],
	["Doris Kemp", ["woman", {"hood": true, "cloth": Color(0.22, 0.05, 0.06)}], "nurse", Vector3(150, 0.15, 31.4), "works nights at the clinic", [2, 13], [[20, "home"], [21.4, "guns"], [23, "diner"], [24, "subway"], [27.5, "home"]]],
	["Otis Rainey", ["denim", {"hood": true, "cloth": Color(0.10, 0.10, 0.12)}], "musician", Vector3(110, 0.15, -31.4), "plays wherever they let him", [1, 6], [[20, "home"], [21, "bar"], [23.4, "alley"], [24, "bar"], [26.8, "diner"], [27.8, "home"]]],
	["Sam Bellows", ["worker", {"beanie": true}], "cabbie", Vector3(-110, 0.15, 48.6), "drives a cab, not tonight", [5, 9], [[20, "diner"], [21.8, "corner"], [23, "deli"], [24.4, "diner"], [27, "home"]], true],
	["Iris Dunmore", ["woman2", {"tint": Color(0.86, 0.80, 0.70)}], "landlord", Vector3(-20, 0.15, -48.6), "owns three buildings and one heater", [0, 8], [[20, "home"], [20.8, "checks"], [22, "clothes"], [23.5, "home"], [25, "wall"], [25.8, "home"]]],
	["Benny Orlov", ["jacket", {"beanie": true}], "bookie", Vector3(90, 0.15, 48.6), "takes bets in the Rookery", [3, 7], [[20, "home"], [20.9, "bar"], [23.8, "alley"], [24.3, "bar"], [28, "home"]]],
	["June Castile", ["woman2", {"hood": true, "cloth": Color(0.10, 0.08, 0.16)}], "student", Vector3(-160, 0.15, -31.4), "films everything", [2, 16], [[20, "subway"], [21, "alley"], [22.2, "diner"], [24.5, "news"], [25.5, "home"]]],
	["Moe Tarkin", ["brown", {"beanie": true}], "dealer", Vector3(30, 0.15, -48.6), "sells watches on the corner", [5, 17], [[20, "corner"], [22, "pawn"], [22.6, "corner"], [24.8, "bar"], [27.4, "home"]]],
	["Harold Voss", ["coat", {"beanie": true, "tint": Color(0.40, 0.40, 0.45)}], "banker", Vector3(170, 0.15, -31.4), "has a second apartment nobody knows about", [4], [[20, "home"], [21.2, "wall"], [23.6, "bar"], [25, "home"]], true],
	["Patty Sorensen", ["woman", {}], "cabbie", Vector3(-90, 0.15, -48.6), "drives the day shift, and can't sleep", [3, 12], [[20, "home"], [22, "guns"], [23.4, "deli"], [24, "diner"], [26, "home"]], true],
	["Father Quill", ["coat", {"tint": Color(0.16, 0.16, 0.18)}], "priest", Vector3(20, 0.15, 111.4), "walks when he can't sleep", [15, 14], [[20, "home"], [21, "subway"], [22, "deli"], [23, "bar"], [24, "home"]]],
	["Gil Pomerantz", ["brown", {"tint": Color(0.66, 0.60, 0.50)}], "dentist", Vector3(-40, 0.15, 111.4), "has an office over the pawnshop", [0, 18], [[20, "alley"], [21.3, "diner"], [22.8, "clothes"], [23.6, "wall"], [24.6, "home"]]],
	["Big Teddy Ames", ["worker", {"hood": true, "cloth": Color(0.12, 0.10, 0.07)}], "mover", Vector3(120, 0.15, 31.4), "carries pianos, badly", [9, 19], [[20, "deli"], [21, "bar"], [25, "diner"], [26.8, "home"]]],
	["Nadia Frost", ["woman2", {"tint": Color(0.60, 0.66, 0.76)}], "banker", Vector3(-120, 0.15, -31.4), "moves other people's money", [1, 20], [[20, "home"], [21.6, "diner"], [23, "corner"], [23.8, "home"]], true],
	["Eli Trask", ["denim", {"beanie": true}], "gambler", Vector3(50, 0.15, 111.4), "is good for it by Friday", [10, 5], [[20, "checks"], [21, "pawn"], [22, "bar"], [25.5, "subway"], [27, "home"]]],
	["Ruthanne Cole", ["woman", {"beanie": true}], "talker", Vector3(-55, 0.15, -111.4), "knows everybody's cousin", [10, 11], [[20, "guns"], [22.4, "deli"], [23.2, "diner"], [26, "home"]]],
	["Denny Marr", ["jacket", {}], "undercover", Vector3(140, 0.15, -48.6), "is in plumbing, he says", [6], [[20, "diner"], [21.6, "bar"], [23.4, "corner"], [24.6, "news"], [26, "home"]], true],
	["Lucille Banks", ["woman2", {"hood": true, "cloth": Color(0.26, 0.20, 0.08)}], "dealer", Vector3(-170, 0.15, 31.4), "sells umbrellas when it rains", [7, 15], [[20, "subway"], [22.2, "news"], [23.6, "guns"], [25, "home"]]],
	["Arthur Penn", ["coat", {}], "landlord", Vector3(45, 0.15, -111.4), "collects on the first, and the second", [11, 13], [[20, "home"], [21, "checks"], [22.2, "alley"], [23, "home"]], true],
	["Vic Lomax", ["jacket", {"beanie": true, "tint": Color(0.45, 0.45, 0.50)}], "costa", Vector3(100, 0.15, 31.4), "works for a man who works for Costa", [12], [[20, "bar"], [22.5, "wall"], [23.2, "bar"], [26, "alley"], [26.6, "home"]]],
	["Maxine Holt", ["woman", {"tint": Color(0.80, 0.74, 0.70)}], "bookie", Vector3(-100, 0.15, 48.6), "never wrote a number down", [13, 8], [[20, "home"], [21, "news"], [22, "bar"], [24.6, "diner"], [26.4, "home"]]],
]
const TALK := {
	"follow": ["Who's back there?", "Are you following me?", "I've got a whistle!"],
	"hello": ["Evening.", "Same rain, different night.", "You're the tow guy."],
	"grudge": ["You! Stay away from me!", "I remember the rope!", "I'm not getting in anything with wheels!"],
	"kind": ["The eggs weren't bad.", "I didn't tell anybody. Yet."],
	"asking": ["You seen %s? The stool's been empty.", "%s didn't come in tonight. That's not like them.", "Has anybody seen %s?"],
}
const COLORS := [Color(0.30, 0.05, 0.05), Color(0.08, 0.12, 0.20), Color(0.36, 0.34, 0.28), Color(0.05, 0.06, 0.06), Color(0.14, 0.20, 0.15)]
static var me: Regulars
static var routes := {}                    # the way from one place to another, worked out once
var live := {}                             # id -> the person, while they are close
var cars := {}
var tick := 0.0
var wary := {}                             # id -> how long the player has been right behind them
var ask_cd := 40.0


func _init() -> void:
	me = self


func _exit_tree() -> void:
	if me == self:
		me = null


# ---------------------------------------------------------------- the timetable

static func card(i: int) -> Dictionary:
	var a: Array = ALL[i]
	return {"id": i, "name": a[0], "look": a[1], "kind": a[2], "home": a[3], "does": a[4], "friends": a[5], "night": a[6], "drive": a.size() > 7}


static func hour() -> float:
	return float(Hideout.data().get("hour", FROM + 0.8))


static func clock(h: float) -> String:
	var m := roundi(h * 60.0) % 1440
	return "%d:%02d %s" % [(m / 60 + 11) % 12 + 1, m % 60, "PM" if m >= 720 else "AM"]


static func spot(c: Dictionary, place: String) -> Vector3:
	return c.home if place == "home" else PLACES[place][0]


static func called(place: String) -> String:
	return "home" if place == "home" else PLACES[place][1]


static func missing(i: int) -> bool:
	return Hideout.data().get("away", {}).has(str(i))


## Where one is by the clock: {place, to, at, left}. place is "" on the way, left what remains of the way.
static func where(c: Dictionary, h: float) -> Dictionary:
	var row := 0
	var night: Array = c.night
	for i in night.size():
		if h >= float(night[i][0]):
			row = i
	var to: String = night[row][1]
	if row == 0:
		return {"place": to, "to": to, "at": spot(c, to), "left": []}
	var way := route(spot(c, night[row - 1][1]), spot(c, to), c.drive)
	var gone := (h - float(night[row][0])) * HOUR * (DRIVE if c.drive else WALK)
	for i in range(1, way.size()):
		var leg: float = way[i - 1].distance_to(way[i])
		if gone < leg:
			return {"place": "", "to": to, "at": way[i - 1].lerp(way[i], gone / maxf(leg, 0.01)), "left": way.slice(i), "from": night[row - 1][1]}
		gone -= leg
	return {"place": to, "to": to, "at": spot(c, to), "left": []}


## Along the pavements by the corners, or from crossing to crossing.
static func route(a: Vector3, z: Vector3, by_car := false) -> Array:
	var key := "%s|%s|%s" % [a, z, by_car]
	if routes.has(key):
		return routes[key]
	var out: Array = [a]
	if by_car:
		var p := Vector3(City.avenue_x(a.x), 0, City.street_z(a.z))
		var q := Vector3(City.avenue_x(z.x), 0, City.street_z(z.z))
		out = [Vector3(a.x, 0, p.z), p, Vector3(q.x, 0, p.z), q, Vector3(z.x, 0, q.z)] if p.z != q.z else [Vector3(a.x, 0, p.z), Vector3(z.x, 0, q.z)]
	else:
		var crowd := Game.world.crowd
		var first := _corners(a)
		var goal := _corners(z)
		if first[0] == goal[0] and first[1] == goal[1]: # the same side of the same block
			out = [a, z]
			routes[key] = out
			return out
		var cost := {}
		var from := {}
		var open: Array = []
		for k: Vector3i in first:
			cost[k] = crowd.npos(k).distance_to(a)
			open.append(k)
		var seen := {}
		while not open.is_empty() and seen.size() < 400:
			var best := 0
			for i in open.size():
				if cost[open[i]] < cost[open[best]]:
					best = i
			var k: Vector3i = open.pop_at(best)
			if seen.has(k):
				continue
			seen[k] = true
			if k in goal:
				var line: Array = [z, crowd.npos(k)]
				while from.has(k):
					k = from[k]
					line.append(crowd.npos(k))
				line.append(a)
				line.reverse()
				out = line
				break
			for n: Vector3i in crowd.nlinks(k):
				var c: float = cost[k] + crowd.npos(k).distance_to(crowd.npos(n))
				if not cost.has(n) or c < cost[n]:
					cost[n] = c
					from[n] = k
					open.append(n)
		if out.size() == 1:
			out = [a, z]
	routes[key] = out
	return out


## The two corners at the ends of the pavement somebody stands on.
static func _corners(p: Vector3) -> Array:
	var c := City.cell_of(p)
	var o := p - City.cell_pos(c)
	if absf(o.x) > 55.0 and absf(o.z) < 30.0:
		var e := 1 if o.x > 0.0 else 0
		return [Vector3i(c.x, c.y, e), Vector3i(c.x, c.y, e | 2)]
	var s := 2 if o.z > 0.0 else 0
	return [Vector3i(c.x, c.y, s), Vector3i(c.x, c.y, s | 1)]


## Who has a stool taken in one of the rooms.
static func at_place(id: String) -> Array:
	var out := []
	if Game.world.mission == null or not Game.world.mission.roaming():
		return out
	for i in ALL.size():
		var c := card(i)
		if not missing(i) and not (me and me.live.has(i)) and where(c, hour()).place == id:
			out.append(c)
	return out


static func tag(n: Npc, c: Dictionary) -> void:
	n.set_meta("regular", int(c.id))
	n.nick = str(c.name).get_slice(" ", 0)


# ---------------------------------------------------------------- close by

func _physics_process(dt: float) -> void:
	if not Game.playing() or not Game.world.mission.roaming():
		return
	var d := Hideout.data()
	if not Net.guest():
		d.hour = hour() + dt / HOUR
		if d.hour >= TILL:
			d.hour = FROM
	_watch(dt)
	tick -= dt
	if tick > 0.0:
		return
	tick = 0.5
	_asking()
	for i: int in live.keys():
		var n: Variant = live[i]
		if not is_instance_valid(n):
			live.erase(i)
			cars.erase(i)
			continue
		if n.state == Npc.S.DOWN or n.tied or n.held:
			n.keep = false
			continue
		_mind(i, n)
	var rooms := Game.world.city.rooms
	if not Share.leads(): # whoever fills the streets has them walk there
		return
	for i in ALL.size():
		if live.has(i) or missing(i) or (Net.me and _seen(i)):
			continue
		var c := card(i)
		var w := where(c, hour())
		var seated: Npc = null
		for q: Variant in rooms.people:
			if is_instance_valid(q) and q.has_meta("regular") and int(q.get_meta("regular")) == i:
				seated = q
		if seated:
			if w.place != rooms.here: # time to go
				rooms.leave(seated)
				_send(i, seated, w)
			continue
		if i in UnderLife.BELOW and Under.up_and_running() and (w.place == "subway" or Under.me.life.has(i)): # they are down there
			continue
		var gap := Game.player_pos().distance_to(w.at)
		if gap > NEAR or (w.place in Rooms.LIST) or w.place == "home":
			continue
		if gap < 42.0 and Game.world.crowd._visible(w.at):
			continue
		if c.drive and w.place == "":
			_at_the_wheel(i, c, w)
			continue
		var n := Game.world.crowd.spawn_at(c.look, "ped", w.at)
		tag(n, c)
		_send(i, n, w)


## Walking about already, on somebody else's word.
static func _seen(i: int) -> bool:
	return Game.world.crowd.npcs.any(func(n: Variant) -> bool: return is_instance_valid(n) and n.has_meta("regular") and int(n.get_meta("regular")) == i)


func _send(i: int, n: Npc, w: Dictionary) -> void:
	n.keep = true
	n.courage = 0.35
	n.pace = WALK
	var way: Array = w.left.duplicate()
	if way.is_empty():
		n.state = Npc.S.WAIT
		n.timer = 1e9
	else:
		n.state = Npc.S.WALK
		n.goal = way[0]
	n.set_meta("route", way)
	n.set_meta("to", w.to)
	live[i] = n


## On by one corner. Called by the crowd when somebody with a way of their own gets where they were going.
static func step(n: Npc) -> void:
	var way: Array = n.get_meta("route")
	if not way.is_empty() and n.global_position.distance_to(way[0]) < 2.5:
		way.pop_front()
	if way.is_empty():
		n.state = Npc.S.WAIT
		n.timer = 1e9
	else:
		n.goal = way[0]


## Whether somebody who is close has arrived, is due somewhere else, or has been left behind.
func _mind(i: int, n: Npc) -> void:
	var gap := n.dist_to_player()
	if gap > NEAR + 25.0 and n.state != Npc.S.DRIVE:
		_forget(i, n)
		return
	if n.state == Npc.S.DRIVE:
		var v: Variant = cars.get(i)
		if not is_instance_valid(v) or n.car != v:
			n.keep = false
			live.erase(i)
			cars.erase(i)
		elif gap > 210.0 or (v.ai is Runner and v.ai.arrived and gap > 40.0 and not Game.world.crowd._visible(v.global_position)):
			v.keep = false
			live.erase(i)
			cars.erase(i)
			Game.world.crowd.npcs.erase(n)
			Game.world.traffic.remove(v)
		return
	var way: Array = n.get_meta("route", [])
	if n.state == Npc.S.WALK and way.is_empty():
		n.state = Npc.S.WAIT
		n.timer = 1e9
	if n.state != Npc.S.WAIT:
		return
	var to: String = n.get_meta("to", "home")
	if to == "home":
		if not Game.world.crowd._visible(n.global_position) or gap > 35.0:
			_forget(i, n)
		return
	if to == "subway" and i in UnderLife.BELOW and Under.up_and_running():
		if Under.me.clerks_at(0): # down the stairs, to the bench they always sit on
			live.erase(i)
			Under.me.life.take(n, i)
		elif gap > 35.0 or not Game.world.crowd._visible(n.global_position):
			_forget(i, n)
		return
	if to in Rooms.LIST:
		var rooms := Game.world.city.rooms
		if rooms.here == to and not rooms.upset:
			if not Game.world.crowd._visible(n.global_position) or gap > 30.0 or n.get_meta("wait", 0.0) > 5.0:
				live.erase(i)
				rooms.join(n)
			n.set_meta("wait", n.get_meta("wait", 0.0) + 0.5)
		else:
			_forget(i, n)
		return
	var w := where(card(i), hour())
	if w.to != to:
		_send(i, n, w)


func _forget(i: int, n: Npc) -> void:
	live.erase(i)
	Game.world.crowd.npcs.erase(n)
	n.queue_free()


func _at_the_wheel(i: int, c: Dictionary, w: Dictionary) -> void:
	var way: Array = w.left
	var to: Vector3 = way[0] - w.at
	to.y = 0.0
	if to.length() < 14.0:
		return
	for v: Variant in Game.world.traffic.cars:
		if is_instance_valid(v) and v.global_position.distance_to(w.at) < 9.0:
			return
	to = to.normalized()
	to = Vector3(signf(to.x), 0, 0) if absf(to.x) > absf(to.z) else Vector3(0, 0, signf(to.z))
	var v := Game.world.traffic.spawn(["sedan", "coupe", "wagon", "luxury"][i % 4] if CarSpecs.ALL.has(["sedan", "coupe", "wagon", "luxury"][i % 4]) else "sedan", Transform3D(Basis.looking_at(to), (w.at as Vector3) + to.cross(Vector3.UP) * 1.8 + Vector3.UP * 0.05), COLORS[i % COLORS.size()], {})
	v.keep = true
	var n := Npc.new()
	n.setup(Game.world.crowd, c.look, "ped")
	Game.world.crowd.npcs.append(n)
	n.ride(v)
	n.keep = true
	tag(n, c)
	n.set_meta("to", w.to)
	v.locked = false
	v.engine_on = true
	v.lights_on = true
	v.audio_on()
	var q := Runner.new()
	q.setup(v, Game.world.police)
	q.top = DRIVE
	for s: Vector3 in way:
		q.stops.append(s)
	v.ai = q
	v.add_child(q)
	live[i] = n
	cars[i] = v


# ---------------------------------------------------------------- following

static func _known(i: int) -> Dictionary:
	var k: Dictionary = Hideout.data().known
	if not k.has(str(i)):
		k[str(i)] = {"seen": 0.0, "legs": []}
	return k[str(i)]


## Sat beside them, or stood in their light.
static func met(n: Npc) -> void:
	var i := int(n.get_meta("regular"))
	_known(i).seen = maxf(_known(i).seen, 5.0)
	if not n.has_meta("said"):
		n.set_meta("said", true)
		var m := float(Hideout.data().get("grudge", {}).get(str(i), 0.0))
		Game.shout(n, TALK["grudge" if m < 0.0 else "kind" if m > 0.0 else "hello"].pick_random(), 2.2)


## Behind somebody long enough, one learns where they go, and who is there. Too close, and they notice.
func _watch(dt: float) -> void:
	var p := Game.world.player
	for i: int in live.keys():
		var n: Variant = live[i]
		if not is_instance_valid(n) or n.state not in [Npc.S.WALK, Npc.S.DRIVE] or n.tied:
			continue
		var gap: float = n.global_position.distance_to(p.where()) if n.state == Npc.S.WALK else (n.car.global_position.distance_to(p.where()) if is_instance_valid(n.car) else 999.0)
		if Lookout.watching and Lookout.eyes_on(n):
			gap = 20.0
		elif gap > ((40.0 if Rooftops.high(p) else 28.0) if n.state == Npc.S.WALK else 60.0) or not Game.world.crowd._visible(n.global_position if n.state == Npc.S.WALK else n.car.global_position):
			continue
		var k := _known(i)
		var was := float(k.seen)
		k.seen = was + dt
		var c := card(i)
		var leg := where(c, hour())
		var note := "%s>%s" % [leg.get("from", ""), leg.to]
		if leg.place == "" and note not in k.legs and fmod(k.seen, 12.0) < dt:
			k.legs.append(note)
			Game.notice.emit("%s is on the way to %s. It goes on the planning wall" % [c.name, called(leg.to)])
			Save.keep()
		if was < 8.0 and k.seen >= 8.0:
			Game.notice.emit("%s. %s %s" % [c.name, "She" if (c.look[0] as String).begins_with("woman") else "He", c.does])
		if was < 45.0 and k.seen >= 45.0:
			Game.notice.emit("You know enough about %s now" % c.name)
			Save.keep()
		if n.state != Npc.S.WALK:
			continue
		if gap < 6.0 and not Lookout.watching and p.car == null and not Rooftops.high(p): # nobody looks up
			wary[i] = float(wary.get(i, 0.0)) + dt
			if float(Hideout.data().get("grudge", {}).get(str(i), 0.0)) < 0.0 and wary[i] > 1.0:
				Game.shout(n, TALK.grudge.pick_random(), 2.2)
				n.panic(0.0)
				wary[i] = 0.0
			elif wary[i] > 11.0:
				Game.shout(n, TALK.follow.pick_random(), 2.2)
				n.panic(0.0)
				wary[i] = 0.0
		else:
			wary[i] = maxf(0.0, float(wary.get(i, 0.0)) - dt * 0.5)


## Friends of somebody who is gone, out where the player can hear them.
func _asking() -> void:
	ask_cd -= 0.5
	if ask_cd > 0.0 or Hideout.data().get("away", {}).is_empty():
		return
	for i: int in live:
		var n: Variant = live[i]
		if not is_instance_valid(n) or n.state not in [Npc.S.WALK, Npc.S.WAIT] or n.dist_to_player() > 12.0:
			continue
		for f: int in ALL[i][5]:
			if missing(f):
				ask_cd = 70.0
				Game.shout(n, (TALK.asking.pick_random() as String) % str(ALL[f][0]).get_slice(" ", 0), 3.0)
				Hideout.data().trouble = minf(1.0, float(Hideout.data().trouble) + 0.02)
				return


## For the planning wall: what the player has seen of each. Same parts as the rows in Tips.entries().
static func cards() -> Array:
	var out := []
	var k: Dictionary = Hideout.data().known
	for q: String in k:
		var e: Dictionary = k[q]
		var c := card(int(q))
		if float(e.seen) < 8.0:
			continue
		var gone_ := missing(int(q))
		var facts := []
		for row: Array in c.night: # in the order of the night
			if (e.legs as Array).any(func(l: String) -> bool: return l.get_slice(">", 1) == row[1]):
				facts.append([clock(row[0]), called(row[1]) + (", alone" if row[1] in ["alley", "wall", "corner", "home"] else "")])
		var places := facts.size()
		if float(e.seen) >= 45.0:
			var m: Array = Folks.KINDS[c.kind].money
			facts.append(["Carries", "about $%d" % (roundi((float(m[0]) + float(m[1])) * 0.5 / 10.0) * 10)])
			facts.append(["Friends", ", ".join(c.friends.map(func(f: int) -> String: return str(ALL[f][0]))) if not c.friends.is_empty() else "none. Nobody would ask"])
		else:
			facts.append(["To learn more", "keep following them"])
		out.append({"id": "who%s" % q, "title": c.name, "right": "upstairs" if gone_ else "%d place%s" % [places, "" if places == 1 else "s"], "place": "", "tint": Color(0.62, 0.72, 0.80), "about": "%s %s" % [str(c.name).get_slice(" ", 0), c.does], "facts": facts, "steps": [], "act": null, "go": ""})
	return out


# ---------------------------------------------------------------- gone, and back

static func gone(g: Dictionary) -> void:
	var i := int(g.get("regular", -1))
	if i < 0:
		return
	var d := Hideout.data()
	if not d.has("away"):
		d.away = {}
	d.away[str(i)] = true
	if me:
		me.live.erase(i)


static func back(g: Dictionary, quiet: bool) -> void:
	var i := int(g.get("regular", -1))
	if i < 0:
		return
	var d := Hideout.data()
	if d.has("away"):
		d.away.erase(str(i))
	if not d.has("grudge"):
		d.grudge = {}
	d.grudge[str(i)] = 1.0 if quiet else -1.0
