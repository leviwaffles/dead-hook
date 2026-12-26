class_name Cup extends Node
## Racing for a cup: five corners, on a route of theirs or one picked on the map, and a list of the best times for each route.
## With friends about the list is open for a while; whoever stands on the line with a car when the count starts is in. The city's own drivers
## fill the grid up to four. It runs on the PC of whoever opened it; everybody finds his own way through the corners and says how far he is.
const CORNERS := 5
const FIELD := 4
const OPEN := 45.0
const REACH := 16.0
const KEEP := 5                             # times remembered for a route
const PLACES := ["First", "Second", "Third", "Fourth", "Fifth", "Sixth"]
static var me: Cup
var phase := ""                             # "", open, count, run
var boss := 0
var spot := Vector3.ZERO                    # the crossing it starts from
var stops: Array = []
var dir := Vector3.RIGHT
var until := 0.0                            # open: when it closes. count and run: when they go
var riders := {}                            # number -> {name, next, gap, time, car}. Below zero: the city's own
var cars := {}                              # number -> Vehicle, for those
var next := 0
var time := 0.0
var beat := 0
var count := 9
var lost := 0.0
var line := Vector3.INF
var first := 0.0                            # when the first came in


func _enter_tree() -> void:
	me = self


func _exit_tree() -> void:
	if me == self:
		me = null


func _ready() -> void:
	if Net.me:
		Net.me.told.connect(_told)
		Net.me.left.connect(_left)
		Net.me.tell(0, "cup?", [])


static func my_id() -> int:
	return Net.me.id if Net.me else 1


static func data() -> Dictionary:
	if not Save.house.has("races"):
		Save.house.races = {"times": {}, "routes": {}, "cup": "", "held": 0, "last": []}
	return Save.house.races


var ticks := 0.0
func now() -> float:
	return Net.common() if Net.me else ticks


func runs() -> bool:
	return boss == my_id()


func in_it() -> bool:
	return riders.has(my_id())


# ---------------------------------------------------------------- routes

static func crossing(c: Vector2i) -> Vector3:
	return Vector3(City.CX + c.x * City.PX, 0, City.CZ + c.y * City.PZ)


static func corner_at(p: Vector3) -> Vector2i:
	return Vector2i(roundi((p.x - City.CX) / City.PX), roundi((p.z - City.CZ) / City.PZ))


static func corner_name(c: Vector2i) -> String:
	var p := crossing(c)
	return Jobs.where(p + Vector3(1.0, 0, -1.0))


static func key(from: Vector2i, route: Array) -> String:
	return ";".join(([from] + route).map(func(c: Vector2i) -> String: return "%d,%d" % [c.x, c.y]))


static func from_key(k: String) -> Array:
	return Array(k.split(";")).map(func(q: String) -> Vector2i: return Vector2i(int(q.get_slice(",", 0)), int(q.get_slice(",", 1))))


static func words(t: float) -> String:
	return "%d:%04.1f" % [int(t) / 60, fmod(t, 60.0)]


static func some_route(from: Vector2i) -> Array:
	var out: Array = []
	var way: Vector2i = [Vector2i(1, 0), Vector2i(-1, 0)].pick_random()
	var at := from
	for i in CORNERS:
		var can: Array = []
		for w: Vector2i in [way, Vector2i(way.y, way.x), Vector2i(-way.y, -way.x)]:
			for far in [1, 2]:
				var q: Vector2i = at + w * far
				if City.inside(crossing(q), -20.0) and q not in out and q != from:
					can.append([w, q])
		if can.is_empty():
			break
		var pick: Array = can.pick_random()
		way = pick[0]
		at = pick[1]
		out.append(at)
	return out


# ---------------------------------------------------------------- at the place where they race

func offer(p: Player, jobs: Jobs, s: Dictionary) -> bool:
	if phase == "run" or phase == "count":
		p.prompt = "They are out on the street already"
		p.prompt_action = ""
		return true
	if phase == "open" and in_it():
		return true
	if jobs._ask(p, "Race from here"):
		_page(s)
	return true


func _page(s: Dictionary) -> void:
	var d := data()
	var from := corner_at(s.at)
	var rows: Array = [["For money: $%d in, $%d for the winner" % [Jobs.ENTRY, Jobs.ENTRY * 3], (func() -> void: Game.world.mission.jobs._start_race(s)) if Save.cash >= Jobs.ENTRY else null]]
	rows.append(["For the cup, a route of theirs", func() -> void: begin(from, some_route(from))])
	rows.append(["For the cup, five corners of your own", func() -> void: CityMap.me.pick_corners(from, CORNERS, func(list: Array) -> void: begin(from, list))])
	for k: String in (d.last as Array):
		var c := from_key(k)
		if c[0] == from:
			var t: Array = d.times.get(k, [])
			rows.append(["Again: %s%s" % [d.routes.get(k, "that one"), ". Best %s, %s" % [words(t[0].t), t[0].n] if not t.is_empty() else ""], func() -> void: begin(from, c.slice(1))])
	rows.append(["The list of best times", times_page.bind(s)])
	Hideout.page("Street race", "Alone or with friends. The cup is %s" % ("with %s" % d.cup if d.cup != "" else "nobody's yet"), rows)


func times_page(s := {}) -> void:
	var d := data()
	var rows: Array = []
	for k: String in d.last:
		var t: Array = d.times.get(k, [])
		if t.is_empty():
			continue
		rows.append([d.routes.get(k, k), null])
		for i in t.size():
			rows.append(["      %d.  %s  %s, %s" % [i + 1, words(t[i].t), t[i].n, CarSpecs.of(t[i].car).name if t[i].car != "" else "on foot"], null])
	if rows.is_empty():
		rows.append(["Nobody has finished a race for the cup yet", null])
	if not s.is_empty():
		rows.append(["Back", _page.bind(s)])
	Hideout.page("Best times", "The cup is %s" % ("with %s, won %d in a row" % [d.cup, d.held] if d.cup != "" else "nobody's yet"), rows)


func begin(from: Vector2i, route: Array) -> void:
	if phase != "" or route.size() < 2:
		return
	var m := Game.world.mission
	m.jobs.quit()
	boss = my_id()
	riders = {boss: _rider(boss)}
	_lay(from, route)
	var friends := Net.me != null and not Net.me.nicks.is_empty()
	phase = "open"
	until = now() + (OPEN if friends else 25.0) * 1000.0
	if friends:
		Game.notice.emit("The others have %d seconds to get to the line" % roundi(OPEN))
	_start_mine()
	_say(true)


func _lay(from: Vector2i, route: Array) -> void:
	spot = crossing(from)
	stops = route.map(func(c: Vector2i) -> Vector3: return crossing(c))
	var to: Vector3 = stops[0] - spot
	dir = Vector3(signf(to.x), 0, 0) if absf(to.x) > 1.0 else Vector3(0, 0, signf(to.z)) # they set off along the street that leads there


func _rider(who: int) -> Dictionary:
	return {"name": Lobby.me.name_of(who) if Net.me and Lobby.me else "Nick", "next": 0, "gap": 0.0, "time": 0.0, "car": "", "out": false, "slot": 0}


func _start_mine() -> void:
	next = 0
	time = 0.0
	count = 9
	lost = 0.0
	first = 0.0
	Game.world.mission.jobs.quit()
	Game.world.mission.jobs.job = {"kind": "cup"}


## Places on the grid: two and two, on the right half of the street, back from the crossing.
func slot(i: int) -> Vector3:
	var side := dir.cross(Vector3.UP)
	return spot + dir * (26.0 - (i / 2) * 8.5) + side * (1.7 if i % 2 == 0 else -1.7)


# ---------------------------------------------------------------- every frame

func _physics_process(dt: float) -> void:
	ticks += dt * 1000.0
	beat += 1
	if phase == "" or Game.world == null or Game.world.mission == null or Game.world.mission.jobs == null:
		return
	if in_it():
		_mine(dt)
	if runs():
		_lead()
	elif phase == "open" and not in_it():
		_come()


## Near enough to the line with a car under him, and he is in.
func _come() -> void:
	var p := Game.world.player
	if p.car and p.rides < 0 and p.where().distance_to(spot) < 60.0 and Game.world.mission.crimes.active == null and beat % 15 == 0:
		Net.me.tell(boss, "cup in", [p.car.kind])


func _mine(dt: float) -> void:
	var p := Game.world.player
	var m := Game.world.mission
	var r: Dictionary = riders[my_id()]
	if m.jobs.job.get("kind", "") != "cup":
		if not r.out and phase != "" and r.time <= 0.0:
			_drop_out("")
		return
	r.car = p.car.kind if p.car else r.car
	var at := p.where()
	line = slot(int(r.slot))
	match phase:
		"open", "count":
			var on := p.car != null and at.distance_to(line) < 7.0 and absf(p.car.speed) < 1.0
			if on != r.get("ready", false) or beat % 30 == 0:
				r.ready = on
				_tell_mine()
			if phase == "open":
				m._objective("Take your place on the grid" if not on else "Wait for the others: %d" % maxi(0, ceili((until - now()) * 0.001)), line + Vector3.UP * 1.6 if not on else Vector3.INF)
				return
			var s := ceili((until - now()) * 0.001)
			if p.car:
				p.car.hold()
			if s != count and s > 0 and s <= 3:
				count = s
				Sfx.ui("ui", -6.0, 0.8)
				Game.notice.emit(str(s))
			m._objective("Ready", Vector3.INF)
		"run":
			if count != 0:
				count = 0
				Sfx.ui("ui", -2.0, 1.6)
				Game.notice.emit("Go")
			if r.time > 0.0 or r.out:
				m._objective("You're in. Wait for the others", Vector3.INF)
				return
			time = (now() - until) * 0.001
			if p.car == null and p.state != Player.State.BREAK_IN:
				lost += dt
				if lost > 14.0:
					_drop_out("You are out of the race")
					return
			else:
				lost = 0.0
			if at.distance_to(stops[next]) < REACH:
				next += 1
				Sfx.ui("ui", -8.0, 1.5)
			r.next = next
			if next >= stops.size():
				r.time = time
				r.gap = 0.0
				_tell_mine()
				Game.notice.emit("Home in %s" % words(time))
				Sfx.ui("ui", -4.0, 1.4)
				return
			r.gap = at.distance_to(stops[next])
			if beat % 15 == 0:
				_tell_mine()
			m._objective("%s of %d. Corner %d of %d.  %s" % [PLACES[mini(5, _place(my_id()))], riders.size(), next + 1, stops.size(), words(time)], (stops[next] as Vector3) + Vector3.UP * 1.6)


func _place(who: int) -> int:
	var mine := _worth(riders[who])
	return riders.values().filter(func(r: Dictionary) -> bool: return _worth(r) > mine).size()


static func _worth(r: Dictionary) -> float:
	return -1e6 if r.out else (1e6 - float(r.time) if r.time > 0.0 else float(r.next) * 10000.0 - float(r.gap))


func _tell_mine() -> void:
	if not runs():
		var r: Dictionary = riders[my_id()]
		Net.me.tell(boss, "cup at", [r.next, r.gap, r.time, r.car, r.out, r.get("ready", false)])


func _drop_out(text: String) -> void:
	riders[my_id()].out = true
	_tell_mine()
	if Game.world.mission.jobs.job.get("kind", "") == "cup":
		Game.world.mission.jobs.quit()
	if text != "":
		Game.notice.emit(text)


func _lead() -> void:
	var t := now()
	match phase:
		"open":
			var people := riders.values()
			var others := Net.me.nicks.size() if Net.me else 0
			var all: bool = people.all(func(r: Dictionary) -> bool: return r.out or r.get("ready", false))
			if riders[boss].out:
				_over("They raced without you" if others == 0 else "")
				return
			if all and riders.size() >= others + 1 or t > until and riders[boss].get("ready", false):
				for who: int in riders.keys():
					if riders[who].out or not riders[who].get("ready", false):
						riders.erase(who)
				_grid()
				phase = "count"
				until = t + 4000.0
				_say(true)
			elif t > until + 60000.0:
				_over("They went home")
		"count":
			if t >= until:
				phase = "run"
				for who: int in cars:
					if is_instance_valid(cars[who]):
						cars[who].brake = 0.0
						if cars[who].ai:
							cars[who].ai.set_physics_process(true)
				_say(true)
		"run":
			for who: int in cars:
				var r: Dictionary = riders[who]
				var v: Variant = cars[who]
				if r.time > 0.0 or r.out:
					continue
				if not is_instance_valid(v) or v.hp <= 0.0 or v.driver == null or not v.ai is Runner:
					r.out = true
					continue
				r.next = stops.size() - v.ai.stops.size()
				if v.ai.stops.is_empty():
					r.time = (t - until) * 0.001
				else:
					r.gap = v.global_position.distance_to(v.ai.stops[0])
			var home := riders.values().filter(func(r: Dictionary) -> bool: return r.time > 0.0)
			if first == 0.0 and not home.is_empty():
				first = t
			var humans := riders.keys().filter(func(who: int) -> bool: return who > 0)
			if humans.all(func(who: int) -> bool: return riders[who].out or riders[who].time > 0.0) or (first > 0.0 and t > first + 75000.0) or t > until + 600000.0:
				_finish()
				return
	if beat % 30 == 0:
		_say()


## The city's own drivers take the places that are free, up to four in all.
func _grid() -> void:
	var tr := Game.world.traffic
	var mine := Game.world.player.car
	var n := riders.size()
	var i := 0
	for who: int in riders:
		riders[who].slot = i
		i += 1
	for q in range(n, FIELD):
		var at := slot(q)
		for o: Vehicle in tr.cars.duplicate():
			if is_instance_valid(o) and not o.keep and not o.is_player and o.driver is Npc and o.ai and not o.ghost and o.global_position.distance_to(at) < 9.0:
				tr.remove(o)
		var v := tr.spawn(["turbo", "pony", "sportsedan", "sports", "muscle", "hothatch", "gt"].pick_random(), Transform3D(Basis.looking_at(dir), at + Vector3.UP * 0.05), Traffic.FAST.pick_random(), {"age": 0.08})
		v.keep = true
		v.set_meta("cup", true)
		v.locked = false
		Game.world.crowd.add_driver(v)
		v.engine_on = true
		v.lights_on = true
		v.audio_on()
		v.make_spray()
		v.hold()
		var r := Runner.new()
		r.setup(v, Game.world.police)
		r.set_physics_process(false)
		r.stops.assign(stops)
		r.top = clampf(mine.spec.top * 0.27 if mine else 18.0, 15.0, 24.0) + (q - 1) * 1.2
		v.ai = r
		v.add_child(r)
		cars[-q] = v
		var d := _rider(0)
		d.name = Derby.DRIVERS[(q * 5 + beat) % Derby.DRIVERS.size()]
		d.car = v.kind
		riders[-q] = d


func _finish() -> void:
	var order := riders.keys()
	order.sort_custom(func(a: int, b: int) -> bool: return _worth(riders[a]) > _worth(riders[b]))
	var k := key(corner_at(spot), stops.map(func(s: Vector3) -> Vector2i: return corner_at(s)))
	var d := data()
	if not d.routes.has(k):
		d.routes[k] = "%s to %s" % [corner_name(corner_at(spot)), corner_name(corner_at(stops[-1]))]
	d.last.erase(k)
	d.last.push_front(k)
	while d.last.size() > 6:
		var old: String = d.last.pop_back()
		d.routes.erase(old)
		d.times.erase(old)
	var list: Array = d.times.get(k, [])
	var best: float = list[0].t if not list.is_empty() else 1e9
	var lines: Array = []
	for who: int in order:
		var r: Dictionary = riders[who]
		if r.time > 0.0:
			lines.append("%s %s" % [r.name, words(r.time)])
			if who > 0:
				list.append({"n": r.name, "t": snappedf(r.time, 0.1), "car": r.car})
	list.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.t < b.t)
	d.times[k] = list.slice(0, KEEP)
	var top: Dictionary = riders[order[0]]
	var text := "Nobody came home"
	if top.time > 0.0:
		text = "%s%s" % [".  ".join(lines), ".  Best time so far" if order[0] > 0 and top.time < best else ""]
		if order[0] > 0:
			d.held = int(d.held) + 1 if d.cup == top.name else 1
			d.cup = top.name
			text = "The cup goes to %s.  %s" % [top.name, text]
	Save.keep()
	_over(text)


func _over(text: String) -> void:
	if Net.me:
		Net.me.tell(0, "cup over", [text])
	_end(text)


func _end(text: String) -> void:
	if text != "" and (in_it() or runs()):
		Game.notice.emit(text)
	if Game.world.mission.jobs.job.get("kind", "") == "cup":
		Game.world.mission.jobs.quit()
	for v: Variant in cars.values():
		if is_instance_valid(v):
			v.keep = false
			Game.world.mission._fade_out(v)
	cars.clear()
	riders.clear()
	phase = ""
	get_tree().create_timer(2.0).timeout.connect(func() -> void: # by then the others have the list as well
		if is_instance_valid(Hideout.me) and Hideout.me.stuff and Hideout.owned():
			Hideout.me.stuff.put("cup"))
	boss = 0


# ---------------------------------------------------------------- between the PCs

var told := 0
func _say(now_ := false) -> void:
	if Net.me == null:
		return
	var d := {"phase": phase, "until": until, "from": corner_at(spot), "route": stops.map(func(s: Vector3) -> Vector2i: return corner_at(s)), "riders": riders}
	if now_ or d.hash() != told:
		told = d.hash()
		Net.me.tell(0, "cup", [d])


func _told(from: int, what: String, a: Array) -> void:
	match what:
		"cup?":
			if phase != "" and runs():
				_say(true)
		"cup in":
			if runs() and phase == "open" and not riders.has(from) and riders.size() < 6:
				riders[from] = _rider(from)
				riders[from].car = a[0]
				riders[from].slot = riders.size() - 1
				Game.notice.emit("%s is in" % riders[from].name)
				_say(true)
		"cup at":
			if runs() and riders.has(from):
				riders[from].merge({"next": a[0], "gap": a[1], "time": a[2], "car": a[3], "out": a[4], "ready": a[5]}, true)
		"cup over":
			if from == boss:
				_end(a[0])
		"cup":
			if runs():
				if from > my_id():
					return
				_end("")
			_hear(from, a[0])


func _hear(from: int, d: Dictionary) -> void:
	var fresh := boss != from
	boss = from
	_lay(d.from, d.route)
	phase = d.phase
	until = d.until
	var was: Dictionary = riders.get(my_id(), {})
	riders = d.riders
	if riders.has(my_id()):
		if was.is_empty():
			_start_mine()
			Game.notice.emit("You're in. Take your place on the grid")
		else:
			var slot_: int = riders[my_id()].slot
			riders[my_id()] = was
			was.slot = slot_
	elif not was.is_empty() and Game.world.mission.jobs.job.get("kind", "") == "cup": # it went without me
		Game.world.mission.jobs.quit()
		Game.notice.emit("They raced without you")
	if fresh and phase == "open":
		Game.notice.emit("%s races for the cup. Bring a car to %s" % [Lobby.me.name_of(from), Jobs.where(spot + Vector3(1, 0, -1))])
	if phase == "open" and not riders.has(my_id()):
		Game.world.mission.aside = spot + Vector3.UP * 1.6


func _left(who: int) -> void:
	if phase == "":
		return
	if who == boss:
		_end("The race went with %s" % Lobby.me.name_of(who))
	elif runs() and riders.has(who):
		riders[who].out = true
