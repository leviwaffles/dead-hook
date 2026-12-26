class_name Crimes extends Node
## Free Roam's side of the eight crimes and the smuggling runs: where they are, who offers them, what they pay by now, and what is kept.
## Doing the same one again and again raises its heat: more alarms, more police, less money. Heat fades with time.
const ALLEY := 0.35                       # what the garage pays for a stolen car, of its price
const COOL := 1.0 / 2100.0                # heat lost each second: gone after 35 minutes
const STIR := 0.40                        # heat from one job
const NIGHT := 600.0                      # seconds between payments from the blocks
const PAYS := {"scam": 150, "protection": 150, "insurance": 250, "chop": 400, "rip": 490, "getaway": 640, "hijack": 880, "armored": 1500, "money": 1140, "smuggle": 330, "shakedown": 180, "bank": 4000}
const TALK := {
	"insurance": ["MAN IN A HURRY", "I have a car. I'd like not to have a car."],
	"getaway": ["MAN WITH A PLAN", "You drive? You look like you drive."],
	"hijack": ["DISPATCHER", "There's a truck. It has things in it. That's what I know."],
	"armored": ["OLD GUARD", "Thirty years I drove that route. Want to know the route?"],
	"smuggle": ["LOADER", "You got a trunk? Then you got a job."],
}
const LOOKS := {"insurance": ["coat", {}], "getaway": ["jacket", {"beanie": true}], "hijack": ["worker", {}], "armored": ["brown", {}], "smuggle": ["denim", {"beanie": true}]}
static var marks: Array = []              # broken gates and windows, each in its one place
var m: Mission
var active: Crime
var spots: Array[Dictionary] = []
var contacts := {}                        # spot -> the person standing there
var roll := 0
var look_cd := 0.0
var pay_cd := NIGHT * 0.4
var rest := 0.0                           # until the next armored car is on the road
var hidden := {}                          # crimes switched off on the map


func _init(mission: Mission) -> void:
	m = mission
	roll = randi() % 1000


func _ready() -> void:
	rest = maxf(0.0, Save.armored_rest)
	_place_all()
	if not Net.guest():
		_income()


# ---------------------------------------------------------------- heat and money

static func heat(kind: String) -> float:
	return clampf(float(Save.heat.get(kind, 0.0)), 0.0, 1.0)


## What a kind of work pays by now, of its full price.
static func worth(kind: String) -> float:
	return 1.0 - 0.65 * heat(kind)


static func warm(kind: String, by := STIR) -> void:
	if Net.guest(): # the host keeps count
		Net.me.tell(1, "warm", [kind, by])
		return
	Save.heat[kind] = clampf(heat(kind) + by, 0.0, 1.0)


static func stir(_by: float) -> void:
	pass


static func leave_mark(n: Node3D) -> void:
	marks.append(n)


## Shops that front a street, in one block of the city.
static func fronts(k: Vector2i) -> Array:
	var city := Game.world.city
	var out := []
	var by_hand := City.by_hand(k)
	if by_hand and k != Vector2i.ZERO:
		return out
	var list: Array = city.fronts if by_hand else city.makers[City.kind_at(k)].fronts
	var x := Transform3D.IDENTITY if by_hand else Transform3D(Basis(Vector3.UP, PI if City.turned(k) else 0.0), City.cell_pos(k))
	for f: Dictionary in list:
		var at: Vector3 = x * (f.at as Vector3)
		var o: Vector3 = x.basis * (f.out as Vector3)
		var l := at - City.cell_pos(k)
		if f.type == "stoop" or f.get("inside", false) or f.w < 3.4 or absf(o.z) < 0.9 or absf(absf(l.z) - 30.0) > 0.6 or absf(l.x) > 58.0 or not City.inside(at, 0.0):
			continue
		var e := f.duplicate()
		e.at = Vector3(at.x, City.KERB, at.z)
		e.out = o
		out.append(e)
	return out


# ---------------------------------------------------------------- where things are

func _place_all() -> void:
	var r := RandomNumberGenerator.new()
	r.seed = roll
	spots = [{"kind": "scam", "at": Vector3(14.4, 0.15, -9.9), "cell": Vector2i.ZERO}, {"kind": "chop", "at": Garage.BENCH + Vector3(3.4, 0, 0.9), "cell": Vector2i.ZERO}]
	if Under.up_and_running():
		spots.append({"kind": "money", "at": Under.spot(0, Vector3(-11.75, UnderBuild.H, 12.9)), "cell": Vector2i.ZERO})
	if CrimeBank.known():
		spots.append({"kind": "bank", "at": Bank.at(12.0, -1.4), "out": Bank.way(0, -1), "cell": Halls.BANK})
	var here := City.cell_of(Game.player_pos())
	var used := [Halls.BANK]
	var want := ["rip", "rip", "rip", "rip", "protection", "protection", "protection", "insurance", "insurance", "getaway", "getaway", "hijack", "hijack", "armored", "smuggle", "smuggle", "smuggle"]
	for kind: String in want:
		for tries in 30:
			var k := Vector2i(clampi(here.x + r.randi_range(-4, 4), -City.EDGE + 1, City.EDGE - 1), clampi(here.y + r.randi_range(-5, 5), -City.EDGE + 1, City.EDGE - 1))
			if City.by_hand(k) or k in used:
				continue
			var list := fronts(k)
			if list.size() < (5 if kind == "protection" else 1):
				continue
			var f: Dictionary = list[r.randi() % list.size()]
			used.append(k)
			spots.append({"kind": kind, "at": f.at, "out": f.out, "cell": k, "no": r.randi() % 100, "size": spots.filter(func(s: Dictionary) -> bool: return s.kind == "smuggle").size() % 3})
			break


## The next one is somewhere else.
func _move(s: Dictionary) -> void:
	if Net.guest():
		Net.me.tell(1, "spot moved", [_plain(s)])
		if s.cell != Vector2i.ZERO and s.kind != "bank":
			_forget(s)
			spots.erase(s)
		return
	_forget(s)
	spots.erase(s)
	if s.cell == Vector2i.ZERO or s.kind == "bank":
		spots.append(s)
		return
	var here := City.cell_of(Game.player_pos())
	for tries in 60:
		var k := Vector2i(clampi(here.x + randi_range(-5, 5), -City.EDGE + 1, City.EDGE - 1), clampi(here.y + randi_range(-5, 5), -City.EDGE + 1, City.EDGE - 1))
		if City.by_hand(k) or k == s.cell or spots.any(func(o: Dictionary) -> bool: return o.cell == k) or City.cell_pos(k).distance_to(Game.player_pos()) < 130.0:
			continue
		var list := fronts(k)
		if list.size() < (5 if s.kind == "protection" else 1):
			continue
		var f: Dictionary = list.pick_random()
		spots.append({"kind": s.kind, "at": f.at, "out": f.out, "cell": k, "no": randi() % 100, "size": s.get("size", 0)})
		return


static func _plain(s: Dictionary) -> Dictionary:
	var d := {}
	for q: String in ["kind", "at", "out", "cell", "no", "size"]:
		if s.has(q):
			d[q] = s[q]
	return d


## With several about, the places are the host's.
var told_spots: Array = []
func _tell_spots() -> void:
	var list := spots.map(_plain)
	if list != told_spots:
		told_spots = list
		Net.me.tell(0, "spots", [list])


func take_spots(list: Array) -> void:
	for at: Vector3 in contacts.keys():
		if not list.any(func(s: Dictionary) -> bool: return s.at == at):
			_forget({"at": at})
	spots.assign(list)


func moved(d: Dictionary) -> void:
	for s in spots:
		if s.kind == d.kind and s.at == d.at:
			_move(s)
			return


func _forget(s: Dictionary) -> void:
	var n: Variant = contacts.get(s.at)
	contacts.erase(s.at)
	if is_instance_valid(n):
		n.keep = false
		n.role = "ped"
		if n.state == Npc.S.WAIT:
			n.state = Npc.S.WALK


# ---------------------------------------------------------------- running

func drop(text := "") -> void:
	if active == null:
		return
	var c := active
	active = null
	c.quit()
	c.queue_free()
	if text != "":
		Game.notice.emit(text)
		if Joint.me:
			Joint.me.ended = text


func dropped(v: Vehicle) -> bool:
	if active == null:
		return Joint.me != null and Joint.me.dropped(v)
	active.dropped(v)
	return v in active.cars


## True when it has set the prompt.
func run(dt: float) -> bool:
	var me := Game.world.player
	if Net.guest(): # the clocks are the host's
		rest = Save.armored_rest
		pay_cd = NIGHT
	else:
		for k: String in Save.heat:
			Save.heat[k] = maxf(0.0, float(Save.heat[k]) - dt * COOL)
		rest = maxf(0.0, rest - dt)
		CrimeBank.wait(dt)
		Save.armored_rest = rest
	pay_cd -= dt
	if pay_cd <= 0.0:
		pay_cd = NIGHT
		_income()
	look_cd -= dt
	if look_cd <= 0.0:
		look_cd = 0.7
		_look_round()
	if active == null and Joint.me and Joint.me.with != 0:
		return Joint.me.run(me, dt)
	if active:
		active.run(dt)
		if active == null:
			return false
		if active.failed != "":
			drop(active.failed)
			return false
		if active.done:
			_paid()
			return false
		return active.prompted
	if me.state != Player.State.FOOT and not (me.state == Player.State.CAR and me.car and absf(me.car.speed) < 1.5):
		return false
	var near := {}
	for s in spots:
		var reach := 8.0 if s.kind == "rip" else 4.0 if me.car else 2.6
		if Crime.flat(s.at, me.where()) < reach and Haul.same_floor(s.at, me.where()) and (near.is_empty() or Crime.flat(s.at, me.where()) < Crime.flat(near.at, me.where())):
			near = s
	if near.is_empty() or me.haul.who or me.haul.thing:
		return false
	return _offer(me, near)


func _ask(text: String) -> bool:
	var me := Game.world.player
	me.prompt = text
	me.prompt_action = "shove"
	return Input.is_action_just_pressed("shove")


func _tell(text: String) -> bool:
	Game.world.player.prompt = text
	Game.world.player.prompt_action = ""
	return true


func _offer(me: Player, s: Dictionary) -> bool:
	if Rooftops.high(me) or (Rooftops.me and Rooftops.me.asked > Engine.get_physics_frames() - 3):
		return false
	var kind: String = s.kind
	if kind == "chop":
		return _offer_chop(me, s)
	if kind == "bank":
		return CrimeBank.offer(self, me, s)
	if kind == "money": # the timetable on the wall
		var left: float = Under.own().rest
		return _tell("The token money was collected. Again in %d minutes" % ceili(left / 60.0) if left > 0.0 else "Tonight they collect the token money. A yellow car, last on the train")
	if me.car and kind != "rip":
		return false
	if Game.wanted > 0:
		return _tell("Nobody deals with the police around")
	var about := ""
	match kind:
		"rip":
			var what: String = CrimeRip.SPOTS[int(s.no) % CrimeRip.SPOTS.size()][1]
			about = "Rip and run: %s" % what
		"scam":
			if not Save.waiting.is_empty():
				if _ask("%d owners are on their way. Open the window" % Save.waiting.size()):
					begin("scam", {"waiting": Save.waiting.duplicate(true)}, s)
				return true
			about = "Tow scam: clear a row of legal parking"
		"protection":
			about = "Lean on this block" if not Save.blocks.has("%d,%d" % [s.cell.x, s.cell.y]) else "Your block. Make the round"
		"armored":
			if rest > 0.0:
				return _tell("They changed the route. Come back in %d minutes" % ceili(rest / 60.0))
			about = "Ask about the armored car"
		"smuggle": about = "Smuggling run, %s" % CrimeSmuggle.SIZES[s.size].name
		"insurance": about = "Ask about the car"
		"getaway": about = "Drive for three men and a bag"
		"hijack": about = "Ask about the truck"
	var no := Joint.in_the_way(kind, s.at)
	if no != "":
		return _tell(no)
	if _ask(about):
		var o := s.duplicate()
		if contacts.has(s.at):
			o.man = contacts[s.at]
		if kind in ["hijack", "armored"]: # it passes a few streets from here
			o.at = Police.street_spot(s.at + Vector3(City.PX * [-1.0, 1.0].pick_random() * (1.0 if kind == "hijack" else 2.0), 0, City.PZ * [-1.0, 0.0, 1.0].pick_random()), true)
		elif kind == "getaway":
			var list := []
			for q in fronts(s.cell + Vector2i([-1, 1].pick_random(), 0)) + fronts(s.cell + Vector2i(0, [-1, 1].pick_random())):
				list.append(q)
			var f: Dictionary = list.pick_random() if not list.is_empty() else s
			o.at = f.at
			o.out = f.out
		if TALK.has(kind):
			Game.say(TALK[kind][0], TALK[kind][1], 3.6)
		begin(kind, o, s)
	return true


func _offer_chop(me: Player, s: Dictionary) -> bool:
	if me.car:
		return false
	var w := Bench.open_to(me)
	if w:
		if _ask("Help take the %s apart" % w.spec.name):
			begin("chop", {"car": w}, s)
		return true
	var v := _strippable()
	if v == null:
		if not Save.parts.is_empty():
			var sum := _stock()
			if _ask("Sell the %d parts on the bench for $%d" % [Save.parts.size(), sum]):
				sell_parts()
			return true
		return _tell("Bring a stolen car into the garage to take it apart")
	if _ask("Take the %s apart" % v.spec.name):
		Ask.first(0, "take the %s apart, which is marked keep" % v.spec.name, func() -> void: if is_instance_valid(v) and active == null: begin("chop", {"car": v}, s), Work.kept(v))
	return true


## What was begun comes first, or a car left half done would stay out of reach behind the whole ones nearer to the bench.
func _strippable() -> Vehicle:
	var best: Vehicle = null
	var begun := false
	for v: Variant in Game.world.traffic.cars:
		if is_instance_valid(v) and v != Game.world.traffic.tow and Garage.inside(v.global_position) and v.driver == null and v.kind != "tow" and not v.has_meta("mine") and not v.has_meta("stripped"):
			var b: bool = not Work.off(v).is_empty() and not Work.kept(v)
			if best == null or (b and not begun) or (b == begun and Crime.flat(v.global_position, Garage.BENCH) < Crime.flat(best.global_position, Garage.BENCH)):
				best = v
				begun = b
	return best


static func _stock() -> int:
	var sum := 0
	for e: Dictionary in Save.parts:
		sum += roundi(int(e.worth) * (1.0 - Work.CUT)) if e.get("by", 0) else int(e.worth) # Danny's share of what he took off
	return roundi(sum * 0.8 / 5.0) * 5


## The man with the van comes round. He takes a fifth for himself.
static func sell_parts() -> void:
	var sum := _stock()
	Save.parts.clear()
	Save.earn(sum, "Parts off the bench")
	Sfx.ui("ui", -8.0, 1.3)
	Game.notice.emit("The parts went for $%d. That makes $%s" % [sum, Style.money(Save.cash)])


func begin(kind: String, o: Dictionary, s := {}) -> Crime:
	m.jobs.quit()
	drop()
	active = Crime.of(kind, m, o)
	active.set_meta("spot", s)
	add_child(active)
	active.start()
	return active


func _paid() -> void:
	var c := active
	var s: Dictionary = c.get_meta("spot", {})
	var amount := roundi(c.pay * (worth(c.kind) if c.kind not in ["scam", "protection", "chop", "shakedown"] else 1.0) / 5.0) * 5
	var tip := Tips.boost(c.kind) if not c.story else {}
	if not tip.is_empty():
		amount = roundi(amount * (0.7 if tip.lie else 1.6) / 5.0) * 5
		c.note += " %s was %s." % [str(tip.from).get_slice(" ", 0), "lying about it" if tip.lie else "right"]
		if tip.lie and Game.wanted < 3:
			m._alert(Game.wanted + 1)
		Tips.done(tip)
	Newspaper.note("crime", {"kind": c.kind})
	if c.kind == "armored":
		rest = 900.0
		if Net.guest():
			Net.me.tell(1, "warm", ["-armored", 0.0])
	if Joint.me:
		Joint.me.ended = ("%s $%d for all of you" % [c.note, c.pay]).strip_edges() if c.pay > 0 else c.note
	active = null
	c.quit()
	if c.kind != "shakedown":
		warm(c.kind)
	Game.stats.crimes += 1
	if amount > 0:
		Save.earn(amount, str(Crime.KINDS[c.kind].name))
		Sfx.ui("ui", -8.0, 1.3)
		Game.notice.emit("%s $%d. That makes $%s" % [c.note, amount, Style.money(Save.cash)])
	else:
		Save.keep()
		Game.notice.emit(c.note)
	c.queue_free()
	if not s.is_empty() and s.kind != "protection":
		_move(s)


## Blocks that are looked after pay. One nobody visits goes to somebody else.
func _income() -> void:
	if Save.blocks.is_empty():
		return
	var sum := 0
	var lost := 0
	for k: String in Save.blocks.keys():
		var b: Dictionary = Save.blocks[k]
		b.missed = int(b.missed) + 1
		if b.missed > 4:
			Save.blocks.erase(k)
			lost += 1
		else:
			sum += int(b.rate)
	if sum > 0:
		Save.earn(sum, "The blocks paid")
		Game.notice.emit("Your blocks paid $%d%s" % [sum, ". You lost one: nobody had seen you there" if lost > 0 else ""])
	else:
		Save.keep()
		if lost > 0:
			Game.notice.emit("Another crew has your block now")


# ---------------------------------------------------------------- upkeep

func _look_round() -> void:
	var at := Game.player_pos()
	if Net.me and not Net.guest():
		_tell_spots()
	for s in spots:
		if not LOOKS.has(s.kind):
			continue
		var gap := Crime.flat(s.at, at)
		var n: Variant = contacts.get(s.at)
		if Net.me and gap < 70.0 and not is_instance_valid(n): # one of the others may have him standing there
			for q in Game.world.crowd.npcs:
				if is_instance_valid(q) and q.ghost and q.role == "mate" and Crime.flat(q.global_position, s.at) < 1.6:
					contacts[s.at] = q
					n = q
			if n == null and Net.me.nicks.values().any(func(k: Nick) -> bool: return k.id < Net.me.id and not k.buf.is_empty() and Crime.flat(k.where(), s.at) < 95.0):
				continue
		if gap < 70.0 and not is_instance_valid(n) and (active == null or active.get_meta("spot", {}) != s):
			var c := Game.world.crowd.spawn_at(LOOKS[s.kind], "mate", (s.at as Vector3) + (s.out as Vector3) * 0.7 + Vector3.UP * 0.05)
			c.keep = true
			c.state = Npc.S.WAIT
			c.timer = 1e9
			c.facing = atan2(-(s.out as Vector3).x, -(s.out as Vector3).z)
			c.rotation.y = c.facing
			contacts[s.at] = c
		elif gap > 100.0 and is_instance_valid(n) and Share.minds(n, 100.0):
			contacts.erase(s.at)
			if not n.ghost:
				Net.me.share.give(Net.me.share.ent(n), Law.me.near(n.global_position, 110.0), "job")
		elif gap > 100.0 and is_instance_valid(n):
			Game.world.crowd.npcs.erase(n)
			n.queue_free()
			contacts.erase(s.at)
	marks = marks.filter(func(n: Variant) -> bool: return is_instance_valid(n))
	for n: Node3D in marks.duplicate():
		if n.global_position.distance_to(at) > 420.0:
			marks.erase(n)
			n.queue_free()
