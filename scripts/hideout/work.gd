class_name Work extends Node
## Danny's list: what he does with the cars, the bench, the rooms and the shops while nobody needs him for anything more important. A raid, people
## he is sent for and riding along all come first; he puts down what he holds and goes back to the same car afterward. With the player near he walks and
## works for real, with nobody near it takes as long and simply happens. The list, his levels and the standing orders are saved, nothing runs while closed.
const CUT := 0.13                          # what he keeps of what his work earns
const SLOW := 1.8                          # how much longer than the player he takes, before he gets better at it
const PACE := [1.0, 0.9, 0.8, 0.7, 0.62]
const SLIPS := [0.16, 0.12, 0.08, 0.05, 0.02]   # how often something funny goes wrong
const STEPS := [0, 3, 8, 16, 28]           # jobs done until each level
const CARS := 8                            # to take apart in a row
const VALUE := 3000                        # from this price on he asks before the first cut
const MANY := 40                           # pieces on the bench, for "sell when there are many"
const CHEAP := 0.74                        # of what they are worth; the player gets 0.8
const PAINT := 90
const PLATE := 25
const PLATES := 5                          # one plate of food
const TARP := 35
const GATE := Vector3(18.0, 0.05, -32.0)
const FAR := Vector3(72.0, 0.0, -37.0)     # as far as he is seen driving
const KINDS := {"chop": "Taking cars apart", "fix": "Repairs", "paint": "Paint, wash and plates", "feed": "Feeding people", "fetch": "Towing", "ship": "The docks", "shop": "Shopping"}
const SORT := {"chop": "chop", "crush": "chop", "sell": "chop", "fix": "fix", "wash": "paint", "paint": "paint", "plate": "paint", "feed": "feed", "fetch": "fetch", "ship": "ship", "shop": "shop"}
const COLORS := {"black": Color(0.012, 0.013, 0.016), "dark red": Color(0.16, 0.012, 0.014), "blue": Color(0.02, 0.05, 0.20), "silver": Color(0.30, 0.31, 0.32), "green": Color(0.02, 0.10, 0.05),
	"white": Color(0.42, 0.42, 0.41), "yellow": Color(0.40, 0.27, 0.01), "brown": Color(0.10, 0.055, 0.025)}
const LINES := {
	"start": ["Okay. Gloves on.", "This one? This one. Okay.", "I watched you do it. How hard can it be?", "Nobody lean on it."],
	"done": ["That was a car. Now it's a shelf.", "All of it's on the bench. I counted twice.", "Next one. I'm warmed up."],
	"back": ["Where was I? The door. I was at the door.", "Back to it.", "Okay. It didn't grow back."],
	"shelf": ["That's a door on the lamp shelf. I'll move it.", "Wrong shelf. That's on me."],
	"taken": ["Hey! I was working on that!", "Okay. So we're keeping that one."],
	"ask": ["This one's worth real money. Do I cut it?"],
	"fixed": ["Good as new. Newer, on the left.", "The dents are out. Most of them moved."],
	"washed": ["It was blue the whole time?", "Clean. There was a sandwich in there."],
	"wrong": ["That's not the color. I grabbed the wrong can.", "Okay, it looked different wet. I'll do it again."],
	"painted": ["Don't touch it. I touched it. Don't touch it.", "New color. New car, legally. No. Not legally."],
	"plated": ["New plates. It's from New Jersey now."],
	"fed": ["Dinner! Nobody get up.", "Everybody ate. One of them wants salt."],
	"nofood": ["There's nothing left to give them."],
	"shopping": ["I'm going to the store. Anybody want gum?"],
	"shopped": ["I kept the receipt. I don't know why.", "Got it all. They were out of gum."],
	"tow": ["I'll get it. I know how the hook works now."],
	"towed": ["One car. No new scratches. One new scratch."],
	"ship": ["Down to the docks. Easy on the clutch."],
	"shipped": ["It's in the box. I strapped it down twice."],
	"sold": ["The van guy took it all. He never smiles."],
	"blocked": ["Something's in the way. I'll wait."],
	"better": ["I'm getting good at this. Don't tell Sal."],
}
var hand: Helper
var step := {}                             # {way, time, do, low, words}
var acting := false
var t := 0.0
var at := Helper.POST                      # where he is, also when nobody sees him
var run := {}                              # what is only known while the job runs: ph, left, parts
var now := {}                              # the job he is on
var held := {}                             # what he carries: {uid, key, name, worth, node}
var loose: Array = []                      # put down when he was called away
var gone := false                          # out of the yard: at the shops, the docks, or with the truck
var drive := {}                            # a vehicle on its way through the yard, with him in it
var ways := Wayfinder.new()
var look := 2.0
var since := 0.0
var walked := 0.0
var knock := {}                            # uid -> seconds until somebody calls about a hot car
var told := {}                             # job -> why he can't, said once
static var me: Work
static var rush := 1.0                    # tests only: how much quicker his hands are


func _init(helper: Helper) -> void:
	hand = helper
	me = self


func _exit_tree() -> void:
	if me == self:
		me = null


static func data() -> Dictionary:
	var d := Hideout.data()
	if not d.get("work") is Dictionary:
		d["work"] = {}
	var w: Dictionary = d.work
	for q: Array in [["list", []], ["xp", {}], ["auto", false], ["spaces", []], ["sell", false], ["limits", {"shots": 40, "food": 12, "tarp": 2}], ["serial", 0], ["stop", false]]:
		if not w.has(q[0]):
			w[q[0]] = q[1].duplicate(true) if q[1] is Array or q[1] is Dictionary else q[1]
	return w


## A car that was on the road with him when the game was closed is back in the garage.
static func restore() -> void:
	for j: Dictionary in data().list:
		if j.has("e"):
			var e: Dictionary = j.e
			j.erase("e")
			e.erase("at")
			Save.garage.append(e)


# ---------------------------------------------------------------- how good he is

static func level(sort: String) -> int:
	var n := int(data().xp.get(sort, 0))
	var out := 0
	for i in STEPS.size():
		if n >= STEPS[i]:
			out = i
	return out


func _learn(sort: String) -> void:
	var was := level(sort)
	data().xp[sort] = int(data().xp.get(sort, 0)) + 1
	if level(sort) > was:
		Game.notice.emit("%s is better at it now. %s: level %d of 5" % [Helper.NAME, KINDS[sort], level(sort) + 1])
		say("better")


static func pace(sort: String) -> float:
	return SLOW * float(PACE[level(sort)])


func _slip(sort: String) -> bool:
	return randf() < float(SLIPS[level(sort)])


func say(key: String) -> void:
	if hand.h.seen() and is_instance_valid(hand.man) and not gone:
		Game.shout(hand.man, LINES[key].pick_random(), 2.4)


# ---------------------------------------------------------------- cars

static func uid(v: Vehicle) -> int:
	if not v.has_meta("uid"):
		if Net.me:
			v.set_meta("uid", Homes.number())
		else:
			data().serial = int(data().serial) + 1
			v.set_meta("uid", int(data().serial))
		Garage.note(v)
	return int(v.get_meta("uid"))


static func find(id: int) -> Vehicle:
	for v: Variant in Game.world.traffic.cars:
		if is_instance_valid(v) and int(v.get_meta("uid", 0)) == id:
			return v
	return null


static func here(v: Vehicle) -> bool:
	return Garage.inside(v.global_position) or Garage.over_there(v.global_position) or Garage.in_yard(v.global_position)


## Everything that stands here and could be worked on. The tow trucks never are.
static func cars() -> Array:
	return Game.world.traffic.cars.filter(func(v: Variant) -> bool: return is_instance_valid(v) and v.kind != "tow" and here(v) and (v.has_meta("slot") or v.has_meta("yard") or v.has_meta("mine")))


static func kept(v: Vehicle) -> bool:
	return bool(v.get_meta("mark", false))


static func mark(v: Vehicle, on: bool) -> void:
	if Net.guest() and not on and kept(v):
		Ask.first(0, "let the %s go, which is marked keep" % v.spec.name, func() -> void:
			if is_instance_valid(v):
				v.set_meta("mark", false)
				Homes.ask("mark", [int(v.get_meta("ent", 0)), false]), true)
		return
	if Net.guest():
		v.set_meta("mark", on)
		Homes.ask("mark", [int(v.get_meta("ent", 0)), on])
		return
	v.set_meta("mark", on)
	if on:
		for j: Dictionary in data().list.duplicate():
			if j.do in ["chop", "crush"] and int(j.get("uid", -1)) == int(v.get_meta("uid", 0)):
				data().list.erase(j)
	Garage.put_down(v)


## Why he won't cut this one without being told twice, or "".
static func dear(v: Vehicle) -> String:
	if v.has_meta("mine"):
		return "That's your own truck"
	if v.has_meta("done"):
		return "That one has been repaired or painted"
	if int(v.spec.pay) >= VALUE:
		return "Whole, the garage pays $%s for that one" % Style.money(roundi(v.spec.pay * Crimes.ALLEY))
	return ""


static func off(v: Vehicle) -> Array:
	return v.get_meta("off", [])


static func queued(what: Array, v: Vehicle) -> bool:
	return v.has_meta("uid") and data().list.any(func(j: Dictionary) -> bool: return j.do in what and int(j.get("uid", -1)) == int(v.get_meta("uid")))


func add(what: String, v: Vehicle = null, more := {}) -> Dictionary:
	var j := {"do": what}
	if v:
		j.uid = uid(v)
		j.name = v.spec.name
		if queued([what], v):
			return {}
	elif data().list.any(func(q: Dictionary) -> bool: return q.do == what):
		return {}
	if what == "chop" and data().list.filter(func(q: Dictionary) -> bool: return q.do == "chop").size() >= CARS:
		return {}
	j.merge(more, true)
	if Net.me:
		j.who = Homes.name_()
	data().list.append(j)
	Save.keep()
	return j


func drop(j: Dictionary) -> void:
	if Homes.ask("drop job", [words(j)]):
		return
	if j == now:
		if not run.is_empty() and (j.has("e") or run.has("truck")): # he is on the road with it: that is finished first
			return
		_leave()
	data().list.erase(j)
	Save.keep()


## The job is over, one way or the other.
func _end(j: Dictionary, good := true) -> void:
	data().list.erase(j)
	told.erase(words(j))
	run = {}
	now = {}
	step = {}
	acting = false
	if good:
		_learn(SORT[j.do])
	Save.keep()


static func words(j: Dictionary) -> String:
	var n: String = j.get("name", "car")
	match j.do:
		"chop": return "Take the %s apart" % n
		"crush": return "Send the rest of the %s away" % n
		"sell": return "Sell what's on the bench"
		"fix": return "Repair the %s" % n
		"wash": return "Wash the %s" % n
		"paint": return "Paint the %s %s" % [n, j.get("tint", "black")]
		"plate": return "New plates for the %s" % n
		"feed": return "Feed the people in the rooms"
		"fetch": return "Fetch the %s" % n
		"ship": return "Take the %s to the docks" % n
	return "Go shopping"


## The line in the corner of the screen while he is at it.
var shown := ""                             # on somebody else's PC: what the host says he is at
func status() -> String:
	if Net.guest():
		return shown
	if now.is_empty() or data().stop or hand.side.out or Helper.busy():
		return ""
	var n: String = now.get("name", "car")
	match now.do:
		"chop":
			var v := find(int(now.uid))
			if v and run.has("parts"):
				return "%s is taking the %s apart, %d of %d" % [Helper.NAME, n, off(v).size(), run.parts.size()]
			return "%s is taking the %s apart" % [Helper.NAME, n]
		"crush": return "%s is sending the rest of the %s away" % [Helper.NAME, n]
		"sell": return "%s is selling the parts" % Helper.NAME
		"fix": return "%s is repairing the %s" % [Helper.NAME, n]
		"wash": return "%s is washing the %s" % [Helper.NAME, n]
		"paint": return "%s is painting the %s" % [Helper.NAME, n]
		"plate": return "%s is changing the plates on the %s" % [Helper.NAME, n]
		"feed": return "%s is feeding people" % Helper.NAME
		"fetch": return "%s is fetching the %s" % [Helper.NAME, n]
		"ship": return "%s is taking the %s to the docks" % [Helper.NAME, n]
	return "%s is out shopping" % Helper.NAME


# ---------------------------------------------------------------- every tick

func _physics_process(dt: float) -> void:
	since += dt
	if Net.guest():
		return
	if Net.me and Engine.get_physics_frames() % 60 == 0: # everybody means the same car
		for v: Vehicle in cars():
			uid(v)
	if not Game.playing() or not Helper.hired() or not hand.h.m.roaming():
		return
	look -= dt
	if look <= 0.0:
		look = 1.0
		_orders()
	for id: int in knock.keys():
		if now.get("uid", -1) == id and acting:
			_listen(id, dt)


## True while he has something to do, and does it. Called with nothing more important waiting.
func tick(dt: float) -> bool:
	if data().stop and drive.is_empty() and not gone:
		_leave()
		return false
	if not drive.is_empty():
		_drive(dt)
		return true
	if is_instance_valid(hand.man) and not gone:
		at = hand.man.global_position
	if now.is_empty() and not _next():
		return false
	if step.is_empty():
		_plan()
		if step.is_empty():
			return not now.is_empty()
	var j := now
	if not _still(j):
		return not now.is_empty()
	t += dt
	if not acting:
		if _there(dt):
			acting = true
			t = 0.0
		return true
	var body: bool = hand.h.seen() and is_instance_valid(hand.man) and not gone
	if body:
		if step.has("face"):
			hand.man._turn_to(step.face, dt)
		hand.side._stand(step.get("low", false))
		if not step.get("low", false):
			hand.man.human.play("idle")
			if step.time > 0.8:
				var s := sin(Time.get_ticks_msec() * 0.010) * 0.06
				hand.man.human.arm("R", Vector3(0.16 + s, 1.12, -0.45), 1.0, {"fist": 0.7})
				if held.is_empty():
					hand.man.human.arm("L", Vector3(-0.14 - s, 1.05, -0.45), 1.0, {"fist": 0.7})
	if t * rush >= float(step.time):
		if body:
			hand.side._stand(false)
		acting = false
		t = 0.0
		var what: Callable = step.do
		step = {}
		what.call()
	return true


## One step of the way there. With nobody looking it only takes as long.
func _there(dt: float) -> bool:
	if gone or (step.way as Array).is_empty():
		return true
	if not hand.h.seen() or not is_instance_valid(hand.man):
		if t * rush * (2.8 if not held.is_empty() else 3.8) * 0.9 >= Helper._long(at, step.way):
			at = step.way[-1]
			return true
		return false
	var man := hand.man
	var to: Vector3 = step.way[0]
	_carry(man)
	Helper.doors(man, to)
	var speed := 2.8 if not held.is_empty() else 3.8
	var flat := Vector2(to.x - man.global_position.x, to.z - man.global_position.z).length()
	walked += dt
	if Helper._part(man.global_position) != Helper._part(to) or to.y > 3.0 or walked > 6.0 + Helper._long(man.global_position, [to]) * 0.9: # caught on something: straight on
		man.march(to, dt, speed)
	else:
		var via := ways.next(man, to, dt)
		Helper.doors(man, via)
		man.march(via, dt, speed)
	if flat < (0.35 if step.way.size() == 1 else 0.6):
		step.way.pop_front()
		walked = 0.0
		ways.reset()
	return step.way.is_empty()


func _carry(man: Npc) -> void:
	if not held.is_empty() and is_instance_valid(held.get("node")):
		man.human.arm("L", Vector3(-0.22, 1.02, -0.42), 1.0, {"fist": 0.5})
		man.human.arm("R", Vector3(0.22, 1.02, -0.42), 1.0, {"fist": 0.5})


func go(where: Vector3, time: float, what: Callable, more := {}) -> void:
	var way: Array = more.get("way", [])
	if way.is_empty():
		way = _way(where)
	step = {"way": way, "time": time, "do": what}
	step.merge(more, true)
	step.way = way
	acting = false
	t = 0.0
	walked = 0.0
	ways.reset()


func _way(to: Vector3) -> Array:
	var goal := Vector3(to.x, 0.05 if to.y < 3.0 else to.y, to.z)
	if Helper._part(at) == Helper._part(goal):
		return [goal] if at.y < 3.0 else hand._between(at, goal)
	return hand._between(at, goal)


## Something more important came up, or he is told to stop: what he holds goes down where he stands.
func pause() -> void:
	if not drive.is_empty():
		_finish_drive()
	if gone:
		_show()
	_leave()


func _leave() -> void:
	var busy_ := not step.is_empty() or not held.is_empty()
	step = {}
	acting = false
	t = 0.0
	if not held.is_empty():
		var n: Variant = held.get("node")
		if is_instance_valid(n):
			var was: Vector3 = n.global_position
			n.reparent(Game.world, false)
			n.global_position = Vector3(was.x, 0.25, was.z)
		loose.append(held)
		held = {}
	if busy_ and is_instance_valid(hand.man) and hand.man.state == Npc.S.WAIT:
		hand.side._stand(false)
	if not now.is_empty():
		run["back"] = true


# ---------------------------------------------------------------- which job, and whether it can be done

## Something on the list can be done right now.
func waiting() -> bool:
	return not data().stop and (not now.is_empty() or data().list.any(func(j: Dictionary) -> bool: return why_not(j) == ""))


func _next() -> bool:
	if since < 4.0:
		return false
	for j: Dictionary in data().list.duplicate():
		var no := why_not(j)
		if no == "gone":
			Game.notice.emit("The %s is gone. %s took it off his list" % [j.get("name", "car"), Helper.NAME])
			data().list.erase(j)
			continue
		if no != "":
			if told.get(words(j), "") != no:
				told[words(j)] = no
				if j.get("ask", false):
					say("ask")
					Game.notice.emit("%s wants to know whether to cut the %s" % [Helper.NAME, j.name])
				elif no == "There is no food":
					say("nofood")
			continue
		told.erase(words(j))
		var same: bool = run.get("job") == j
		if not same:
			run = {"ph": 0}
			run.job = j
		now = j
		if not same or not run.get("back", false):
			say({"chop": "start", "fetch": "tow", "ship": "ship", "shop": "shopping"}.get(j.do, "back") if j.do in ["chop", "fetch", "ship", "shop"] else "start")
		elif j.do == "chop":
			say("back")
		run.back = false
		return true
	return false


## "" when he can start, "gone" when there is nothing left to do it to.
func why_not(j: Dictionary) -> String:
	match j.do:
		"sell":
			return "The bench is empty" if Save.parts.is_empty() else ""
		"feed":
			if int(Hideout.data().food) <= 0:
				return "There is no food"
			return "" if not _hungry().is_empty() else "Nobody is hungry"
		"shop":
			var c := _basket()
			return "Everything is at its limit" if c.sum == 0 else "" if Save.cash >= c.sum else "That costs $%s" % Style.money(c.sum)
	if j.has("e"):
		return ""
	var v := find(int(j.uid))
	if v == null:
		return "gone"
	if v.hp <= 0.0:
		return "It's a wreck"
	if j.get("ask", false):
		return "He asks first"
	if v.driver or v.is_player:
		return "Somebody is driving it"
	if v.hitched:
		return "It hangs on a hook"
	if j.do == "fetch":
		if here(v):
			return "It is here already"
		var s := Game.world.traffic.spare
		if Garage.level("second") == 0:
			return "There is no second tow truck"
		if not is_instance_valid(s) or not Garage.in_yard(s.global_position, 2.0) or s.is_player or s.hp < 30.0:
			return "The second tow truck isn't in the yard"
		if not v.has_meta("slot") and Garage.me.refuses(v) != "":
			return "There is no room for it"
		return ""
	if not here(v):
		return "It isn't here"
	if j.do in ["chop", "crush"] and kept(v):
		return "It's marked keep"
	if j.do in ["fix", "paint", "wash", "ship", "plate"] and not off(v).is_empty():
		return "There are pieces missing"
	if j.do in ["chop", "crush", "ship"]:
		var who := inside(v)
		if who.size() > hand.h.guests._empty_rooms():
			return "There are people in it, and no empty room for them"
	match j.do:
		"fix":
			if Save.cash < Garage.fix_cost(v):
				return "That costs $%s" % Style.money(Garage.fix_cost(v))
		"paint":
			if Save.cash < PAINT and not j.get("redo", false):
				return "That costs $%d" % PAINT
		"plate":
			if Save.cash < PLATE:
				return "That costs $%d" % PLATE
		"ship":
			return ship_no(v)
	return ""


static func ship_no(v: Vehicle) -> String:
	var b: Dictionary = Docks.data().box
	if not Docks.fits(v.kind) or v.has_meta("mine"):
		return "That doesn't go in a container"
	if b.is_empty():
		return "You have no container"
	if int(b.row) == Docks.ABOARD or not Docks.in_port():
		return "Your container is on the ship already" if int(b.row) == Docks.ABOARD else "There is no ship"
	if b.cars.size() >= int(b.size):
		return "Your container is full"
	return ""


## Whether the car he is on is still his to work on.
func _still(j: Dictionary) -> bool:
	if not j.has("uid") or j.has("e") or gone:
		return true
	var v := find(int(j.uid))
	if v and v.driver == null and not v.is_player and not v.hitched and (here(v) or j.do == "fetch") and not (kept(v) and j.do in ["chop", "crush"]):
		return true
	_settle_loose(int(j.uid))
	if v:
		say("taken")
	if j.do == "fetch" and v: # not yet: whoever drives it may leave it somewhere again
		_leave()
		now = {}
		return false
	hand.side._stand(false) if is_instance_valid(hand.man) and hand.man.state == Npc.S.WAIT else null
	_end(j, false)
	return false


## Cars parked in the spaces he may help himself from, and a full bench.
func _orders() -> void:
	var d := data()
	if d.stop or since < 6.0:
		return
	if d.sell and Save.parts.size() >= MANY:
		add("sell")
	if not d.auto:
		return
	for v: Vehicle in cars():
		if not v.stolen or v.has_meta("mine") or v.has_meta("done") or kept(v) or v.driver or v.hitched or v.has_meta("stripped") or v.linear_velocity.length() > 0.1 or v.global_position.distance_to(Game.player_pos()) < 4.5:
			continue
		if Garage.bay_of(v.global_position, v.d.length) in d.spaces and not queued(["chop", "crush", "fix", "paint", "wash", "plate", "ship"], v):
			add("chop", v, {"ask": true} if dear(v) != "" else {})


# ---------------------------------------------------------------- the work itself

func _plan() -> void:
	var j := now
	var no := "" if gone or run.get("ph", 0) > 0 else why_not(j)
	if no != "":
		if no in ["The bench is empty", "Nobody is hungry", "Everything is at its limit", "It is here already"]:
			_end(j, false)
		else:
			now = {}
		return
	match j.do:
		"sell": go(Garage.BENCH + Vector3(0, 0, 1.0), 5.0 * pace("chop"), _sold, {"face": Garage.BENCH})
		"feed": _feed()
		"shop": _shop()
		"chop", "crush": _chop(find(int(j.uid)))
		"ship": _ship()
		"fetch": _fetch()
		_: _body_work(find(int(j.uid)))


func _side(v: Vehicle, i: int) -> Vector3:
	var hw: float = float(v.d.half_width) + 0.6
	var hl: float = float(v.d.length) * 0.5 + 0.6
	return v.to_global([Vector3(-hw, 0, -0.6), Vector3(0, 0, -hl), Vector3(hw, 0, 0.4)][i % 3])


## Everybody lying or sitting in it.
static func inside(v: Vehicle) -> Array:
	return Game.world.crowd.npcs.filter(func(n: Variant) -> bool: return is_instance_valid(n) and n.lies_in == v)


## People go to a room first, things onto the floor beside the bench. True while there is something of that to do.
func _empty(v: Vehicle) -> bool:
	var who := inside(v)
	if not who.is_empty():
		run.tries = int(run.get("tries", 0)) + 1
		if int(run.tries) > 3:
			told[words(now)] = "He can't get the people out of it"
			_end(now, false)
			Game.notice.emit("%s can't get the people out of the %s" % [Helper.NAME, v.spec.name])
			return true
		var files := []
		for n: Npc in who:
			n.tied = true
			Folks.file(n)
			files.append(n.get_meta("file"))
		var free: Array = range(Hideout.rooms()).filter(func(i: int) -> bool: return Hideout.guest_in(i).is_empty())
		hand.order(files)
		for i in mini(files.size(), free.size()):
			hand.rooms[int(files[i].id)] = free[i]
		return true
	if Tarp.on(v):
		go(_side(v, 1), 1.0, func() -> void: Tarp.off(v))
		return true
	for j: Variant in Junk.all:
		if is_instance_valid(j) and j.lies_in == v:
			go(v.to_global(Vector3(0.3, 0, float(v.d.length) * 0.5 + 0.7)), 1.6, _set_out.bind(j, v), {"face": v.global_position})
			return true
	return false


func _set_out(j: Variant, v: Vehicle) -> void:
	if not is_instance_valid(j) or j.lies_in != v:
		return
	var n: int = Junk.all.filter(func(q: Variant) -> bool: return is_instance_valid(q) and q.has_meta("set_out")).size()
	j.hold(Game.world)
	j.set_meta("set_out", true)
	j.global_transform = Transform3D(Basis(Vector3.UP, randf() * TAU), Garage.BENCH + Vector3(-2.6 - 0.7 * (n % 6), 0.02 + j.size.y * 0.5, 0.6 + 0.7 * ((n / 6) % 3)))
	Garage.note(v)


func _chop(v: Vehicle) -> void:
	if _empty(v):
		return
	var id := int(now.uid)
	for q: Dictionary in loose: # what he put down when he was called away
		if int(q.uid) == id:
			var from: Vector3 = q.node.global_position if is_instance_valid(q.get("node")) else v.global_position
			go(from, 0.4, func() -> void:
				loose.erase(q)
				_grip(q))
			return
	if not run.has("parts"):
		run.parts = CrimeChop.everything(v)
		v.engine_on = false
		v.lights_on = false
		if (Game.world.police.board.get(v.get_instance_id(), -1) == v.plate or v.is_police) and not knock.has(id):
			knock[id] = randf_range(70.0, 110.0) / (1.0 + Crimes.heat("chop"))
	if now.do == "chop":
		var out: Array = off(v) + v.get_meta("out", [])
		var best := {}
		for e: Dictionary in run.parts:
			if CrimeChop.key(e) in out or (str(e.get("after", "")) != "" and not run.parts.any(func(q: Dictionary) -> bool: return q.kind == e.after and CrimeChop.key(q) in out)):
				continue
			if best.is_empty() or v.to_global(e.at).distance_to(at) < v.to_global(best.at).distance_to(at):
				best = e
		if not best.is_empty():
			var low: bool = best.kind in ["wheel", "bumper", "plate", "exhaust", "grille"]
			go(v.to_global(best.at), float(CrimeChop.TIME[best.kind]) * [1.0, 0.8, 0.6, 0.45][Garage.level("bench")] * pace("chop"), _take.bind(v, best), {"face": v.global_position, "low": low})
			return
		if not (v.get_meta("out", []) as Array).is_empty(): # the player has the last piece in his hands
			go(_side(v, 0), 1.0, func() -> void: pass)
			return
	go(_side(v, 0), 2.0, _send_off.bind(v), {"face": v.global_position})


func _take(v: Vehicle, e: Dictionary) -> void:
	var k := CrimeChop.key(e)
	if k in off(v) or k in v.get_meta("out", []): # the player was quicker
		return
	var cost := CrimeChop.price(v, run.parts, e)
	var made := CrimeChop.piece(v, e)
	CrimeChop.hide(v, e)
	v.set_meta("out", v.get_meta("out", []) + [k])
	Sfx.at("clank", v.to_global(e.at) + Vector3.UP * 0.6, -4.0 if e.kind not in CrimeChop.SMALL else -11.0, 0.8 if e.kind not in CrimeChop.SMALL else 1.5)
	if Garage.level("tools") == 0 and hand.h.seen() and randf() < 0.25 + Crimes.heat("chop") * 0.4:
		Game.world.crowd.startle(v.global_position, 12.0)
	_grip({"uid": int(now.uid), "key": k, "name": "%s, %s" % [v.spec.name, e.name], "worth": cost, "node": made[0], "kind": e.kind})


func _grip(q: Dictionary) -> void:
	held = q
	var n: Variant = q.get("node")
	if is_instance_valid(n):
		if q.kind in CrimeChop.SMALL or not hand.h.seen() or not is_instance_valid(hand.man):
			n.queue_free()
		else:
			if n.get_parent():
				n.get_parent().remove_child(n)
			hand.man.add_child(n)
			n.transform = Transform3D(Basis(Vector3.UP, PI * 0.5 if q.kind == "door" else 0.0), Vector3(0, 1.02, -0.52))
	if q.kind in CrimeChop.SMALL: # into a pocket or a box, like the player does it
		_shelve()
		return
	go(Garage.BENCH + Vector3(randf_range(-1.0, 1.0), 0, 1.0), 0.6, _shelve, {"face": Garage.BENCH})


func _shelve() -> void:
	var q := held
	held = {}
	_on_bench(q)
	if q.kind == "door" and _slip("chop"):
		say("shelf")
		go(Garage.BENCH + Vector3(1.2, 0, 1.0), 2.5, func() -> void: pass, {"face": Garage.BENCH})


## On the shelf, and written down on both sides at once: missing on the car, there on the bench.
func _on_bench(q: Dictionary) -> void:
	if is_instance_valid(q.get("node")):
		q.node.queue_free()
	Save.parts.append({"name": q.name, "worth": q.worth, "by": 1})
	var v := find(int(q.uid))
	if v:
		var out: Array = v.get_meta("out", [])
		out.erase(q.key)
		v.set_meta("out", out)
		v.set_meta("off", off(v) + [q.key])
		v.locked = true
		Garage.note(v)
	Save.keep()
	if hand.h.seen():
		Sfx.at("block_2", Garage.BENCH + Vector3.UP, -9.0, 0.8)
	if is_instance_valid(hand.man) and hand.man.state == Npc.S.WAIT:
		hand.man.human.pose.ik.clear()


## Pieces of a car that isn't there any more, or that somebody took: they go on the bench as they are.
func _settle_loose(id: int) -> void:
	for q: Dictionary in loose.duplicate() + ([held] if not held.is_empty() else []):
		if int(q.uid) == id:
			loose.erase(q)
			if q == held:
				held = {}
			_on_bench(q)


## Before the car is hauled off, by him or by the player.
static func clear_up(v: Vehicle) -> void:
	if me and v.has_meta("uid"):
		me._settle_loose(int(v.get_meta("uid")))
		me.knock.erase(int(v.get_meta("uid")))


func _send_off(v: Vehicle) -> void:
	var j := now
	var c := hand.h.m.crimes.active
	if c is CrimeChop and c.v == v: # the player is at it too, and sends it away himself
		_end(j)
		return
	CrimeChop.send(v)
	Crimes.warm("chop", Crimes.STIR * 0.5)
	if j.do == "chop":
		Game.notice.emit("%s took the %s apart. %d parts on the bench" % [Helper.NAME, j.name, Save.parts.size()])
		say("done")
	else:
		Game.notice.emit("What was left of the %s is gone" % j.name)
	_end(j)


## Somebody hears a car they know being cut up, the same as when the player does it.
func _listen(id: int, dt: float) -> void:
	var v := find(id)
	if v == null or not Garage.inside(v.global_position):
		return
	knock[id] -= dt * (0.6 if Garage.level("tools") > 1 else 1.0)
	if knock[id] > 0.0:
		return
	knock.erase(id)
	Game.say("RADIO", "Got a call on that stolen car. Somebody's taking it apart on Mercer.", 3.6)
	if Garage.inside(Game.player_pos()) or Garage.in_yard(Game.player_pos(), 20.0):
		if Game.wanted < 1:
			hand.h.m._alert(1)
	else:
		Hideout.data().trouble = minf(1.0, float(Hideout.data().trouble) + 0.15)


func _sold() -> void:
	var j := now
	var whole := 0.0
	for e: Dictionary in Save.parts:
		whole += int(e.worth) * CHEAP * (1.0 - CUT if e.get("by", 0) else 1.0)
	var sum := roundi(whole / 5.0) * 5
	var n := Save.parts.size()
	Save.parts.clear()
	Save.earn(sum, "%s sold parts" % Helper.NAME)
	Sfx.ui("ui", -10.0, 1.3)
	Game.notice.emit("%s sold %d parts for $%s" % [Helper.NAME, n, Style.money(sum)])
	say("sold")
	_end(j)


## Repairs, water, paint and plates: once round the car.
func _body_work(v: Vehicle) -> void:
	var j := now
	var i := int(run.ph)
	var sort: String = SORT[j.do]
	var all: float = {"fix": clampf((100.0 - v.hp) * 0.35, 8.0, 40.0), "wash": 9.0, "paint": 18.0, "plate": 4.0}[j.do] * pace(sort) * [1.0, 0.9, 0.8, 0.7][Garage.level("bench")]
	var rounds := 1 if j.do == "plate" else 3
	if Tarp.on(v):
		go(_side(v, 1), 1.0, func() -> void: Tarp.off(v))
		return
	if i < rounds:
		var to := v.to_global(Vector3(0, 0, float(v.d.length) * 0.5 + 0.6)) if j.do == "plate" else _side(v, i)
		go(to, all / rounds, func() -> void:
			run.ph = i + 1
			Sfx.at("winch" if j.do == "fix" else "lock", v.global_position, -14.0, 1.6), {"face": v.global_position, "low": i == 0})
		return
	match j.do:
		"fix":
			Save.earn(-Garage.fix_cost(v), "%s repaired the %s" % [Helper.NAME, v.spec.name])
			v.repair(v.color)
			v.set_meta("done", true)
			say("fixed")
		"wash":
			v.visual.look("dirt", 0.02)
			say("washed")
		"paint":
			if not j.get("redo", false):
				Save.earn(-PAINT, "%s painted the %s" % [Helper.NAME, v.spec.name])
			var c: Color = COLORS.get(j.tint, COLORS.black)
			if _slip("paint") and not j.get("redo", false):
				var other: String = COLORS.keys().filter(func(q: String) -> bool: return q != j.tint).pick_random()
				_spray(v, COLORS[other])
				j.redo = true
				run.ph = 0
				say("wrong")
				Garage.put_down(v)
				return
			_spray(v, c)
			say("painted")
		"plate":
			Save.earn(-PLATE, "Other plates")
			v.plate += 1
			v.visual.look("serial", randf() * 97.0)
			say("plated")
	Garage.put_down(v)
	Game.notice.emit("%s: done" % words(j))
	_end(j)


func _spray(v: Vehicle, c: Color) -> void:
	v.color = c
	v.visual.look("col", c)
	v.visual.look("age", 0.06)
	v.set_meta("done", true)


static func _hungry() -> Array:
	return Guests.list().filter(func(g: Dictionary) -> bool: return float(g.fed) < 0.6 and int(g.room) >= 0 and not Helper.takes(g))


func _feed() -> void:
	var who := _hungry()
	var g: Dictionary = who[0]
	var way := hand._from(at, g)
	go(way[-1], 1.6 * pace("feed"), func() -> void:
		if g in Guests.list() and int(Hideout.data().food) > 0:
			hand.h.guests.feed(g)
		if _hungry().is_empty() or int(Hideout.data().food) <= 0:
			say("fed" if _hungry().is_empty() else "nofood")
			_end(now), {"way": way})


# ---------------------------------------------------------------- shopping

## What is missing up to the limits, and what it costs.
static func _basket() -> Dictionary:
	var d := Hideout.data()
	var most: Dictionary = data().limits
	var out := {"food": clampi(mini(13, int(most.food)) - int(d.food), 0, 13), "tarp": clampi(mini(3, int(most.tarp)) - int(d.tarp), 0, 3), "shots": {}, "sum": 0}
	out.sum = int(out.food) * PLATES + int(out.tarp) * TARP
	for id: String in Arms.LIST:
		if Arms.gun(id) and Arms.has(id):
			var n := int(most.shots) - int(Arms.own().shots.get(id, 0)) - int(Arms.own().stock.get(id, 0))
			if n > 0:
				out.shots[id] = n
				out.sum += n * int(Arms.LIST[id].shot)
	return out


func _shop() -> void:
	match int(run.ph):
		0: _off_he_goes(60.0 * pace("shop") / SLOW)
		1: go(at, float(run.left), _home_again)
		2: go(Garage.BENCH + Vector3(1.0, 0, 1.0), 1.5, func() -> void:
			var c := _basket()
			if Save.cash >= c.sum and c.sum > 0:
				var d := Hideout.data()
				Save.earn(-int(c.sum), "%s went shopping" % Helper.NAME)
				d.food = int(d.food) + int(c.food)
				d.tarp = int(d.tarp) + int(c.tarp)
				var n := 0
				for id: String in c.shots:
					Arms.own().stock[id] = int(Arms.own().stock.get(id, 0)) + int(c.shots[id])
					n += int(c.shots[id])
				Game.notice.emit("%s is back: %d rounds, %d plates of food, %d tarps. $%s" % [Helper.NAME, n, c.food, c.tarp, Style.money(c.sum)])
				say("shopped")
			_end(now))


## On foot out of the gate, and out of sight.
func _off_he_goes(long: float) -> void:
	if not run.has("left"):
		run.left = long
	go(GATE, 0.1, func() -> void:
		run.ph = 1
		_hide())


func _hide() -> void:
	gone = true
	at = GATE
	if is_instance_valid(hand.man):
		if hand.man.state == Npc.S.DRIVE and hand.man.car:
			hand.man.car.driver = null
		Game.world.crowd.npcs.erase(hand.man)
		hand.man.queue_free()
	hand.man = null


## Back at the gate: also when he is needed in the middle of it. Then he sets off again later, and has less of it left to do.
func _show() -> void:
	if not gone:
		return
	gone = false
	if acting and run.has("left"):
		run.left = maxf(1.0, float(run.left) - t)
		run.ph = 0 if now.get("do", "") == "shop" else run.ph
	at = GATE


func _home_again() -> void:
	gone = false
	at = GATE
	run.ph = 2


## Where he appears when somebody comes near: where his work has brought him.
func place(man: Npc) -> void:
	if now.is_empty() and at.distance_to(GATE) > 1.0:
		return
	man.global_position = Vector3(at.x, man.global_position.y if at.y < 3.0 else at.y, at.z)
	man.reset_physics_interpolation()


# ---------------------------------------------------------------- the docks

func _ship() -> void:
	var j := now
	match int(run.ph):
		0:
			var v := find(int(j.uid)) if not j.has("e") else null
			if v == null: # called back while he was on the road with it
				if gone:
					run.ph = 1
				else:
					_off_he_goes(float(run.get("left", 60.0)))
				return
			if _empty(v):
				return
			run.left = 70.0 * pace("ship") / SLOW
			go(v.door_pos(-1.0), 0.6, func() -> void: _leave_in(v, func() -> void:
				j.e = _pack(v)
				run.ph = 1
				_hide()))
		1: go(at, float(run.get("left", 60.0)), _deliver)
		2: go(at, 35.0 * pace("ship") / SLOW, func() -> void:
			_home_again()
			say("shipped")
			_end(j))


## Out of the world and into his papers, so it is in exactly one place at any time.
func _pack(v: Vehicle) -> Dictionary:
	var e := {"out": false}
	Garage._write(e, v)
	Garage.gone(v)
	Game.world.traffic.remove(v)
	Save.keep()
	return e


func _deliver() -> void:
	var j := now
	var b: Dictionary = Docks.data().box
	var e: Dictionary = j.e
	if b.is_empty() or int(b.row) == Docks.ABOARD or not Docks.in_port() or b.cars.size() >= int(b.size):
		Game.notice.emit("%s couldn't get the %s into the container. He brings it back" % [Helper.NAME, j.name])
		_home_again()
		j.erase("e")
		_bring(e)
		_end(j, false)
		return
	j.erase("e")
	e.erase("at")
	e.erase("yaw")
	e.by = 1
	b.cars.append(e)
	if Docks.me and is_instance_valid(Docks.me.mine):
		Docks.me.mine.show_cars(b.cars)
	Save.keep()
	Game.notice.emit("The %s is in your container, %d of %d" % [j.name, b.cars.size(), b.size])
	run.ph = 2


# ---------------------------------------------------------------- the second truck

func _fetch() -> void:
	var j := now
	var s := Game.world.traffic.spare
	match int(run.ph):
		0:
			if run.has("truck") or j.has("e"): # called back on the way: off he goes again
				_off_he_goes(float(run.get("left", 40.0)))
				return
			var v := find(int(j.uid))
			run.left = clampf(v.global_position.distance_to(GATE) / 11.0, 18.0, 110.0) * pace("fetch") / SLOW
			go(s.door_pos(-1.0), 0.6, func() -> void:
				if not is_instance_valid(s) or s.is_player:
					return
				run.truck = s.global_transform
				_leave_in(s, func() -> void:
					_store(s, true)
					run.ph = 1
					_hide()))
		1: go(at, float(run.left), func() -> void: run.ph = 3 if j.has("e") else 2)
		2: go(at, 1.0, func() -> void:
			var v := find(int(j.uid))
			if v == null or here(v) or v.driver or v.hitched: # somebody else has it
				run.ph = 4
				return
			var gap := v.global_position.distance_to(Game.player_pos())
			if gap < 25.0 or (gap < 90.0 and Game.world.crowd._visible(v.global_position)): # he waits until nobody watches
				return
			run.left = clampf(v.global_position.distance_to(GATE) / 11.0, 18.0, 110.0) * pace("fetch") / SLOW
			j.e = _pack(v)
			run.ph = 1)
		3:
			if _watched(run.truck.origin) and int(run.get("waited", 0)) < 40: # not out of thin air
				run.waited = int(run.get("waited", 0)) + 1
				go(at, 1.0, func() -> void: pass)
				return
			var e: Dictionary = j.e
			j.erase("e")
			_home_again()
			_truck_home(s)
			_bring(e)
			Game.notice.emit("%s brought the %s back" % [Helper.NAME, j.name])
			say("towed")
			_end(j)
		4:
			_home_again()
			_truck_home(s)
			Game.notice.emit("The %s wasn't there any more. %s came back without it" % [j.name, Helper.NAME])
			_end(j, false)


## The truck is out with him: not in the yard, and nobody finds it on the street.
func _store(s: Vehicle, on: bool) -> void:
	s.visible = not on
	s.set_meta("job", on)
	s.driver = null
	if on:
		s.set_meta("layers", [s.collision_layer, s.collision_mask])
		s.collision_layer = 0
		s.collision_mask = 0
		s.freeze = true
		s.global_position = GATE + Vector3(0, -90, 0)
	else:
		s.collision_layer = s.get_meta("layers")[0]
		s.collision_mask = s.get_meta("layers")[1]


static func _watched(where: Vector3) -> bool:
	var p := Game.player_pos()
	return p.distance_to(where) < 60.0 and (Game.world.crowd._visible(where) or (Garage.inside(p) and Game.world.crowd._visible(Garage.bay(4))))


func _truck_home(s: Vehicle) -> void:
	if not is_instance_valid(s):
		return
	_store(s, false)
	Game.world.mission._move_car(s, run.truck)
	if not _clear(s, s.global_position, s.global_rotation.y):
		Garage.me._park_spare()
	run.erase("truck")


## Whether nothing else stands where this car would.
static func _clear(v: Vehicle, to: Vector3, yaw: float, slack := 0.0) -> bool:
	var half := Garage.half_of(v.kind) - Vector2(0.05, 0.05) + Vector2(slack, slack)
	for o: Variant in Game.world.traffic.cars:
		if is_instance_valid(o) and o != v and absf(o.global_position.y - to.y) < 2.5 and Garage.touch(to, yaw, half, o.global_position, o.global_rotation.y, Garage.half_of(o.kind)):
			return false
	return true


## A car he brought: into a free space, or a free place in the yard. It belongs to the garage from this moment on.
func _bring(e: Dictionary) -> void:
	var half := Garage.half_of(e.kind)
	for i in Garage.spaces():
		var yaw := Garage.bay_yaw(i)
		var to := Garage.bay(i) + Vector3(0, 0, -maxf(0.0, half.y - Garage.BAY.y * 0.5)).rotated(Vector3.UP, yaw)
		if CarSpecs.BIKES.has(e.kind): # three to a space: the first gap between the ones that stand there
			for x: float in [-1.05, 0.0, 1.05]:
				var gap := to + Vector3(x, 0, 0).rotated(Vector3.UP, yaw)
				if not Game.world.traffic.cars.any(func(o: Variant) -> bool: return is_instance_valid(o) and Garage.touch(gap, yaw, half, o.global_position, o.global_rotation.y, Garage.half_of(o.kind))):
					to = gap
					break
		if not Game.world.traffic.cars.any(func(o: Variant) -> bool: return is_instance_valid(o) and Garage.touch(to, yaw, half, o.global_position, o.global_rotation.y, Garage.half_of(o.kind))) and not Garage.touch(to, yaw, half, Game.player_pos(), 0.0, Vector2(0.5, 0.5)):
			_stand(e, to, yaw, Save.garage, "slot")
			return
	var spot := Garage.me._near(Vector3(17.0, 0, -17.0), func(q: Vector3) -> bool: return not Game.world.traffic.cars.any(func(o: Variant) -> bool: return is_instance_valid(o) and Garage.touch(q, 0.0, half, o.global_position, o.global_rotation.y, Garage.half_of(o.kind))))
	if spot != Vector3.INF and Garage.counted(Save.yard) < Garage.YARD_ROOM:
		_stand(e, spot, 0.0, Save.yard, "yard")
		return
	var curb := Vector3(38.0, 0.0, -35.4)
	for i in 24:
		var q := Vector3([38.0 + i * 3.0, 6.0 - i * 3.0][i % 2], 0.0, -35.4)
		if not Game.world.traffic.cars.any(func(o: Variant) -> bool: return is_instance_valid(o) and Garage.touch(q, PI * 0.5, half + Vector2(0.2, 0.4), o.global_position, o.global_rotation.y, Garage.half_of(o.kind))):
			curb = q
			break
	_stand(e, curb, PI * 0.5, Save.garage, "slot") # everything is full: at the curb, and in its space the next time
	Game.notice.emit("There is no room in the garage or the yard. The %s stands in the street" % CarSpecs.of(e.kind).name)


func _stand(e: Dictionary, to: Vector3, yaw: float, list: Array, kind: String) -> void:
	e.at = to
	e.yaw = yaw
	e.out = false
	list.append(e)
	var v := Garage.me._stand(e)
	v.set_meta(kind, e)
	v.set_meta("asked", true)
	Save.keep()


# ---------------------------------------------------------------- driving through the yard

## He gets in and drives out through the gate; when that can't be seen, or something is in the way, it only takes as long.
func _leave_in(v: Vehicle, then: Callable) -> void:
	if not hand.h.seen() or not is_instance_valid(hand.man):
		then.call()
		return
	var curve: Curve3D
	var ok := false
	for x: float in [18.0, 21.0, 15.0, 24.0, 12.0, 9.0]: # round whatever is parked in the yard
		curve = _path_out(v, x)
		if curve == null:
			break
		ok = true
		var s := 0.0
		while s < curve.get_baked_length() and ok:
			var q := curve.sample_baked(s)
			ok = q.z < -31.0 or _clear(v, q, _yaw_at(curve, s))
			s += 0.8
		if ok:
			break
	if not ok:
		say("blocked")
		drive = {"v": v, "then": then, "hidden": true, "t": 0.0}
		return
	hand.man.ride(v, -1.0)
	v.driver = null # nobody the physics has to know about
	v.freeze_mode = RigidBody3D.FREEZE_MODE_KINEMATIC
	v.freeze = true
	v.engine_on = true
	v.lights_on = true
	Sfx.at("door_close", v.global_position, -4.0)
	drive = {"v": v, "curve": curve, "s": 0.0, "then": then, "yaw": v.global_rotation.y, "t": 0.0, "v0": 0.0}


func _path_out(v: Vehicle, by := 18.0) -> Curve3D:
	var from := Vector3(v.global_position.x, v.global_position.y, v.global_position.z)
	var ahead := -v.global_basis.z * Vector3(1, 0, 1)
	var c := Curve3D.new()
	c.bake_interval = 0.2
	var y := from.y
	if Garage.over_there(from):
		return null
	if Garage.inside(from):
		if ahead.normalized().dot((Vector3(Garage.DOOR.x, y, 4.0) - from).normalized()) < 0.2:
			return null
		c.add_point(from, Vector3.ZERO, ahead * 4.0)
		c.add_point(Vector3(Garage.DOOR.x, y, 1.0), Vector3(0, 0, 5.0), Vector3(0, 0, -2.0))
		c.add_point(Vector3(Garage.DOOR.x, y, -8.0), Vector3(0, 0, 2.0), Vector3(0, 0, -3.0))
		if absf(by - Garage.DOOR.x) > 0.1:
			c.add_point(Vector3(by, y, -18.0), Vector3(0, 0, 4.0), Vector3(0, 0, -4.0))
	else:
		if ahead.normalized().dot((GATE - from).normalized()) < 0.2:
			return null
		c.add_point(from, Vector3.ZERO, ahead * 5.0)
	c.add_point(Vector3(18.0, y, -28.0), Vector3(0, 0, 5.0), Vector3(0, 0, -4.0))
	c.add_point(Vector3(27.0, y, -37.0), Vector3(-5.0, 0, 0), Vector3(5.0, 0, 0))
	c.add_point(Vector3(FAR.x, y, FAR.z), Vector3(-5, 0, 0), Vector3.ZERO)
	return c


static func _yaw_at(c: Curve3D, s: float) -> float:
	var d := c.sample_baked(minf(s + 0.5, c.get_baked_length())) - c.sample_baked(maxf(0.0, s - 0.5))
	return atan2(-d.x, -d.z)


## The big door has to be up for him.
static func door_up() -> bool:
	return me != null and me.drive.has("curve") and me.drive.curve.sample_baked(0.0).z > -4.0 and me.drive.curve.sample_baked(me.drive.s).z > -9.0


func _drive(dt: float) -> void:
	var v: Variant = drive.v
	drive.t += dt
	if not is_instance_valid(v):
		drive = {}
		_leave()
		now = {}
		return
	if drive.get("hidden", false):
		if is_instance_valid(hand.man) and hand.man.state == Npc.S.WAIT:
			hand.man.human.play("idle")
		var seen: bool = hand.h.seen() and (v.global_position.distance_to(Game.player_pos()) < 7.0 or Game.world.crowd._visible(v.global_position))
		if v.is_player or v.hitched:
			drive = {}
			say("taken")
			_leave()
			now = {}
		elif drive.t > 8.0 and not seen:
			_finish_drive()
		elif drive.t > 60.0: # something else first
			drive = {}
			var j := now
			_leave()
			now = {}
			run = {}
			data().list.erase(j)
			data().list.append(j)
		return
	if not hand.h.seen():
		_finish_drive()
		return
	var c: Curve3D = drive.curve
	var here_ := c.sample_baked(drive.s)
	var way := -Basis(Vector3.UP, drive.yaw).z
	var to := Game.player_pos() - here_
	var front := to.dot(way)
	var stop := front > 0.0 and front < float(v.d.length) * 0.5 + 3.0 and (to - way * front).length() < float(v.d.half_width) + 0.8
	if here_.z > -4.0 and here_.z < 6.0 and Game.world.city.garage_door and not Game.world.city.garage_door.open:
		stop = true
	drive.v0 = move_toward(float(drive.v0), 0.0 if stop else 5.0 if here_.z > -30.0 else 9.0, dt * (9.0 if stop else 2.5))
	drive.s += float(drive.v0) * dt
	var p := c.sample_baked(drive.s)
	drive.yaw = lerp_angle(drive.yaw, _yaw_at(c, drive.s), 1.0 - exp(-dt * 7.0))
	v.global_transform = Transform3D(Basis(Vector3.UP, drive.yaw), p)
	v.engine_on = true
	for w: Node3D in v.visual.wheels:
		w.rotation.x -= float(drive.v0) * dt / maxf(0.2, float(v.d.wheel_radius))
	if drive.s >= c.get_baked_length() - 0.1:
		_finish_drive()


func _finish_drive() -> void:
	var then: Callable = drive.then
	drive = {}
	then.call()


# ---------------------------------------------------------------- his page: the rows under "Work"

func rows() -> Array:
	var d := data()
	var out: Array = [["Work", null, true]]
	for j: Dictionary in d.list:
		if j.get("ask", false):
			var v := find(int(j.uid))
			if v:
				out.append(["%s. %s: yes" % [dear(v), words(j)], func() -> void: j.erase("ask"); hand.page()])
				out.append(["No, keep the %s" % j.name, func() -> void: mark(v, true); hand.page()])
	if not d.list.is_empty():
		out.append(["His list: %d thing%s to do" % [d.list.size(), "" if d.list.size() == 1 else "s"], list_page])
		out.append(["Go on with your work" if d.stop else "Stop working for now", func() -> void: d.stop = not d.stop; Save.keep(); hand.page()])
	out.append(["Take cars apart", chop_page])
	out.append(["Repair, wash, paint, plates, or the docks", car_page])
	out.append(["Fetch a car I left somewhere", fetch_page])
	var hungry := _hungry().size()
	out.append(["Feed the people in the rooms, %d hungry" % hungry, func() -> void: add("feed"); hand.page()] if hungry > 0 and not _has("feed") else ["He is going to feed them" if _has("feed") else "Nobody upstairs is hungry", null])
	if not Save.parts.is_empty():
		out.append(["Sell the %d parts on the bench, a little cheaper than you would" % Save.parts.size(), func() -> void: add("sell"); hand.page()] if not _has("sell") else ["He is going to sell the parts", null])
	out.append(["Go shopping: rounds, food and tarps", shop_page])
	out.append(["Standing orders", orders_page])
	out.append(["How good he is", level_page])
	return out


static func _has(what: String) -> bool:
	return data().list.any(func(j: Dictionary) -> bool: return j.do == what)


func list_page() -> void:
	var out := []
	for j: Dictionary in data().list:
		var no := why_not(j) if j != now else ""
		out.append(["%s%s%s. Take it off the list" % [words(j), ", for %s" % j.who if Net.me and j.has("who") else "", ". Now" if j == now else ". Waiting: %s" % no if no != "" and no != "gone" else ""], func() -> void: drop(j); list_page()])
	if out.is_empty():
		out.append(["Nothing on it", null])
	out.append(["Back to %s" % Helper.NAME, hand.page])
	Hideout.page("His list", "From top to bottom. A fight, people you send him for and riding with you come first", out)


func _where(v: Vehicle) -> String:
	var i := Garage.bay_of(v.global_position, v.d.length)
	return "space %d" % (i + 1) if i >= 0 else "in the yard" if Garage.in_yard(v.global_position) else "in the aisle"


func chop_page() -> void:
	var out := []
	for v: Vehicle in cars():
		var text := "%s, %s" % [v.spec.name, _where(v)]
		var n := off(v).size()
		if kept(v):
			out.append(["%s. Marked keep" % text, null])
			continue
		if queued(["chop"], v):
			out.append(["[ X ]  %s" % text, func() -> void:
				for j: Dictionary in data().list.duplicate():
					if j.do == "chop" and int(j.uid) == uid(v):
						drop(j)
				chop_page()])
		else:
			out.append(["[    ]  %s%s" % [text, ", %d pieces off" % n if n > 0 else ""], func() -> void:
				if dear(v) != "":
					_sure(v)
				else:
					add("chop", v)
					chop_page()])
		if n > 0 and not queued(["crush"], v):
			out.append(["         Only send the rest of the %s away" % v.spec.name, func() -> void: add("crush", v); chop_page()])
	if out.is_empty():
		out.append(["There is no car in the garage or the yard", null])
	out.append(["Back to %s" % Helper.NAME, hand.page])
	Hideout.page("Take cars apart", "Up to eight in a row. The parts go on your bench, and he keeps 13% of what his bring", out)


func _sure(v: Vehicle) -> void:
	Hideout.page("Sure?", "%s. Once he has started, there is no way back" % dear(v), [["Yes, take the %s apart" % v.spec.name, func() -> void: add("chop", v); chop_page()], ["No, leave it alone", chop_page]])


func car_page() -> void:
	var out := []
	for v: Vehicle in cars():
		out.append(["%s, %s, %d%% sound" % [v.spec.name, _where(v), roundi(v.hp)], one_page.bind(v)])
	if out.is_empty():
		out.append(["There is no car in the garage or the yard", null])
	out.append(["Back to %s" % Helper.NAME, hand.page])
	Hideout.page("Which car?", "", out)


func one_page(v: Vehicle) -> void:
	if not is_instance_valid(v):
		car_page()
		return
	var out := []
	var c := Garage.fix_cost(v)
	var row := func(what: String, text: String, can: bool) -> void:
		out.append([text + (". It's on his list" if queued([what], v) else ""), (func() -> void: add(what, v); one_page(v)) if can and not queued([what], v) else null])
	if not off(v).is_empty():
		out.append(["%d pieces are missing. All he can do is take the rest off" % off(v).size(), null])
	else:
		row.call("fix", "Repair it, $%s" % Style.money(c) if c > 0 else "Nothing to repair", c > 0)
		row.call("wash", "Wash it", true)
		out.append(["Paint it, $%d" % PAINT, paint_page.bind(v)] if not queued(["paint"], v) else ["Paint it. It's on his list", null])
		row.call("plate", "Other plates, $%d" % PLATE, true)
		var no := ship_no(v)
		row.call("ship", "Take it to the docks and put it in your container" if no == "" else "The docks: %s" % no, no == "")
	out.append(["He may take it apart again" if kept(v) else "Mark it keep: he never takes it apart", func() -> void: mark(v, not kept(v)); one_page(v)])
	out.append(["Another car", car_page])
	out.append(["Back to %s" % Helper.NAME, hand.page])
	Hideout.page(v.spec.name, "%s, %d%% sound" % [_where(v), roundi(v.hp)], out)


func paint_page(v: Vehicle) -> void:
	var out := []
	for q: String in COLORS:
		out.append([q.capitalize(), func() -> void: add("paint", v, {"tint": q}); one_page(v)])
	out.append(["Leave it as it is", one_page.bind(v)])
	Hideout.page("Which color?", "$%d for the paint, when he starts" % PAINT, out)


## Cars that are the player's, or were left standing somewhere, and that aren't here.
static func away_cars() -> Array:
	var tr := Game.world.traffic
	return tr.cars.filter(func(v: Variant) -> bool: return is_instance_valid(v) and v.kind != "tow" and not here(v) and not v.is_police and (v.has_meta("slot") or v.has_meta("mine") or (v.stolen and v in tr.left)) and not v.is_player)


func fetch_page() -> void:
	var out := []
	for v: Vehicle in away_cars():
		var text := "%s, by %s" % [v.spec.name, Crime.where(v.global_position)]
		out.append([text, func() -> void: add("fetch", v); fetch_page()] if not queued(["fetch"], v) else ["%s. It's on his list" % text, null])
	if Garage.level("second") == 0:
		out = [["He needs the second tow truck for that. The workbench sells it", null]]
	elif out.is_empty():
		out.append(["You left no car anywhere", null])
	out.append(["Back to %s" % Helper.NAME, hand.page])
	Hideout.page("Fetch a car", "He takes the second tow truck", out)


func shop_page() -> void:
	var d := data()
	var c := _basket()
	var out := []
	for q: Array in [["shots", "Rounds for each gun", [0, 20, 40, 60, 100, 150]], ["food", "Plates of food", [0, 4, 8, 12]], ["tarp", "Tarps", [0, 1, 2, 3]]]:
		var steps: Array = q[2]
		out.append(["%s: up to %d" % [q[1], int(d.limits[q[0]])], func() -> void:
			d.limits[q[0]] = steps[(steps.find(int(d.limits[q[0]])) + 1) % steps.size()]
			Save.keep()
			shop_page()])
	out.append(["Go. It comes to $%s" % Style.money(c.sum), func() -> void: add("shop"); hand.page()] if c.sum > 0 and not _has("shop") and Save.cash >= c.sum else ["He is on his way" if _has("shop") else "Everything is there" if c.sum == 0 else "It comes to $%s, and you have $%s" % [Style.money(c.sum), Style.money(Save.cash)], null])
	out.append(["Back to %s" % Helper.NAME, hand.page])
	Hideout.page("Shopping", "He buys what is missing up to here, with your money", out)


func orders_page() -> void:
	var d := data()
	var out := [["%s  Take apart every stolen car I leave in these spaces" % ("[ X ]" if d.auto else "[    ]"), func() -> void: d.auto = not d.auto; Save.keep(); orders_page()],
		["%s  Sell parts when there are many" % ("[ X ]" if d.sell else "[    ]"), func() -> void: d.sell = not d.sell; Save.keep(); orders_page()],
		["The spaces", null, true]]
	for i in Garage.spaces():
		out.append(["%s  Space %d" % ["[ X ]" if i in d.spaces else "[    ]", i + 1], func() -> void:
			if i in d.spaces:
				d.spaces.erase(i)
			else:
				d.spaces.append(i)
			Save.keep()
			orders_page()])
	out.append(["Back to %s" % Helper.NAME, hand.page])
	Hideout.page("Standing orders", "He never cuts your own trucks, a car you had repaired or painted, or one marked keep. He asks before a valuable one", out)


func level_page() -> void:
	var out := []
	for q: String in KINDS:
		var n := level(q)
		out.append(["%s: level %d of 5%s" % [KINDS[q], n + 1, ". Next after %d more" % (int(STEPS[n + 1]) - int(data().xp.get(q, 0))) if n < 4 else ""], null])
	out.append(["Back to %s" % Helper.NAME, hand.page])
	Hideout.page("How good he is", "Faster, and fewer mistakes, the more often he does it", out)
