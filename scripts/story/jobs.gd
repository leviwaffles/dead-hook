class_name Jobs extends Node
## What there is to do in Free Roam besides stealing cars: jobs and games at places in the yards and lots (Alleys, Block), all over the city.
const NAMES := {"dice": "Dice game", "fights": "Fight ring", "race": "Street race", "shop": "Body shop", "food": "Hot food", "bounty": "Bail bonds", "courier": "Parcels", "tow": "Tow orders", "derby": "Demolition derby"}
const OFFICE := Vector3(10.5, 0.15, -8.7)   # Kessler's door
const ENTRY := 200                          # to race
const PURSES := [200, 400, 800, 1500]
const BAR_PURSE := 700                      # for facing a man with a crowbar
const PATCH := 30
const DRINK := 5
const STAKES := [20, 50, 100, 250, 500, 1000, 2500]
const FIGHTERS := ["Sal Gallo", "Dutch Weems", "Mickey Flood", "Tito Vance", "Big Leon", "Cal Rusk", "Ox Moran", "Jimmy Two Coats", "Stan Kozak", "Rooster Hale", "Preacher Dodd", "Vic Amato"]
const PAINT := 150
const WANTED := ["Eddie Marsh", "Vince Tolley", "Carl Pruitt", "Ray Dunphy", "Nicky Salerno", "Hal Brandt", "Joey Krantz", "Lou Petrakis"]

var m: Mission
var job := {}                               # what is going on now: kind, and whatever it needs
var hot := ""                               # the kind of car the garage pays double for
var streak := 0
var near: Dictionary = {}                   # the place the player stands at
var look_cd := 0.0
var card: Array[Dictionary] = []           # who fights next: name, might, pays
var stake := 50
var tip_cd := 0.0


func _init(mission: Mission) -> void:
	m = mission
	_new_hot()


func _new_hot() -> void:
	var list: Array = CarSpecs.ALL.keys().filter(func(k: String) -> bool: return CarSpecs.ALL[k].pay >= 700 and CarSpecs.ALL[k].pay < 5000 and CarSpecs.ALL[k].driven >= 3 and k != hot)
	hot = list.pick_random()


func hot_name() -> String:
	return CarSpecs.of(hot).name


func pay_for(v: Vehicle) -> int:
	return pay_for_kind(v.kind)


func pay_for_kind(kind: String) -> int:
	return 2 if kind == hot else 1


func sold(v: Vehicle) -> void:
	if v.kind == hot:
		_new_hot()
		Game.notice.emit("Double pay for that one. Next they want a %s" % hot_name())


## Everything on offer in one block.
static func spots(city: City, k: Vector2i) -> Array[Dictionary]:
	if k == Vector2i.ZERO:
		return [{"kind": "tow", "at": OFFICE, "cell": k, "yaw": 0.0}]
	return city.spots_in(k)


func _offers(at: Vector3, reach: float) -> Dictionary:
	var best := {}
	var ring := {}
	var gap := reach
	for s in spots(Game.world.city, City.cell_of(at)):
		var g := (s.at as Vector3).distance_to(at)
		if s.kind == "fights" and reach < 5.0 and g < 9.5: # the ring is wide: anywhere round it will do
			ring = s
		if g < gap:
			gap = g
			best = s
	return ring if best.is_empty() else best


## Another place at a fair distance, for errands.
func _elsewhere(from: Vector3, lo: float, hi: float, kinds := []) -> Dictionary:
	var c := City.cell_of(from)
	var list: Array[Dictionary] = []
	for x in range(c.x - 4, c.x + 5):
		for z in range(c.y - 6, c.y + 7):
			for s in Game.world.city.spots_in(Vector2i(x, z)):
				var g := (s.at as Vector3).distance_to(from)
				if g > lo and g < hi and (kinds.is_empty() or s.kind in kinds):
					list.append(s)
	return list.pick_random() if not list.is_empty() else {}


static func where(at: Vector3) -> String:
	if at.z > Waterfront.WALL:
		return "South Pier"
	var c := City.cell_of(at)
	return "%s near %s" % [City.street_name(c.y if at.z > c.y * City.PZ else c.y - 1).capitalize(), City.AVENUES[posmod(c.x, City.AVENUES.size())].capitalize()]


func _goal(text: String, at: Vector3) -> void:
	m._objective(text, at + Vector3.UP * 1.6 if at != Vector3.INF else at)


func quit() -> void:
	Game.quiet = false
	m.clock = -1.0
	if is_instance_valid(job.get("noise")):
		job.noise.queue_free()
	for n in job.get("people", []):
		if is_instance_valid(n):
			n.keep = false
	for v in job.get("cars", []):
		if is_instance_valid(v) and not v.is_player:
			v.keep = false
			m._fade_out(v)
	job = {}
	_goal("", Vector3.INF)


func _won(text: String, amount: int) -> void:
	var what: String = NAMES.get(job.get("kind", ""), "Kessler" if amount else "")
	quit()
	Save.earn(amount, what)
	Sfx.ui("ui", -8.0, 1.3)
	Game.notice.emit("%s $%d. That makes $%s" % [text, amount, Style.money(Save.cash)])


func _lost(text: String) -> void:
	quit()
	Game.notice.emit(text)


## True when it has set the prompt.
func run(dt: float) -> bool:
	var p := Game.world.player
	tip_cd = maxf(0.0, tip_cd - dt)
	if not job.is_empty():
		match job.kind:
			"fights": return _fights()
			"bout": return _bout()
			"race": _race(dt)
			"bounty": _bounty()
			"courier": _courier(dt)
			"tow": _tow()
	if job.get("kind", "") in ["race", "derby", "cup"] or p.state == Player.State.DOWN:
		return false
	near = _offers(p.where(), 6.0 if p.car else 2.4)
	if near.is_empty() or (p.car and absf(p.car.speed) > 1.5) or p.haul.who:
		return false
	return _offer(p, near)


func _ask(p: Player, text: String, cost := 0) -> bool:
	if cost > Save.cash:
		p.prompt = "%s. You need $%d" % [text, cost]
		p.prompt_action = ""
		return false
	p.prompt = text
	p.prompt_action = "shove"
	return Input.is_action_just_pressed("shove")


## One for the dog, once there is one.
func _to_go() -> Array:
	if Mutt.me == null or not (Mutt.home() or Mutt.me.strays()):
		return []
	var n := int(Mutt.data().scraps)
	return [["Hot dog to go, plain, for the dog. $2%s" % (". You have %d" % n if n > 0 else ""), func() -> void:
		if Save.cash >= 2 and n < 3:
			Save.earn(-2)
			Mutt.data().scraps = n + 1
			Sfx.ui("ui", -8.0, 1.2)
		_cart()]]


func _cart() -> void:
	Hideout.page("Hot food", "%s. %d%% on your feet" % [Goods.purse(), roundi(Game.world.player.hp)], Goods.eat(["dog", "pretzel", "knish", "cup", "warm", "plate"], _cart) + _to_go())


func _offer(p: Player, s: Dictionary) -> bool:
	if Game.wanted > 0 and s.kind not in ["food", "shop"]:
		p.prompt = "Nobody deals with the police around"
		p.prompt_action = ""
		return true
	match s.kind:
		"race":
			if p.car == null:
				p.prompt = "They race from here. Bring a car"
				p.prompt_action = ""
			elif Cup.me:
				return Cup.me.offer(p, self, s)
			return true
		"shop":
			if p.car == null:
				p.prompt = "Drive a car in for repairs and paint"
				p.prompt_action = ""
			elif _ask(p, "Fix and repaint for $%d" % PAINT, PAINT):
				Save.earn(-PAINT, "Body shop")
				var c: Color = Traffic.COLORS.pick_random()
				while c.is_equal_approx(p.car.color):
					c = Traffic.COLORS.pick_random()
				p.car.repair(c if p.car.kind != "tow" else p.car.color)
				if p.car.kind == "tow": # new numbers on the doors too: people stop pointing at it
					Save.known = 0.0
					Save.keep()
				Sfx.at("winch", p.car.global_position, -6.0, 1.5)
				if Game.wanted > 0 and not Game.world.police.sees_player:
					Game.set_wanted(0)
					Game.notice.emit("New paint. They are looking for another car now")
				else:
					Game.notice.emit("Good as new")
			return true
	if s.kind == "derby":
		return Derby.me != null and Derby.me.offer(p, self)
	if p.car:
		return false
	match s.kind:
		"dice":
			var bet := clampi(roundi(Save.cash * 0.1 / 50.0) * 50, 20, 500)
			if _ask(p, "Roll for $%d" % bet, bet):
				var you := randi_range(1, 6) + randi_range(1, 6)
				var they := randi_range(1, 6) + randi_range(1, 6)
				Sfx.at("clank", s.at, -16.0, 2.6)
				Save.earn(bet if you > they else (-bet if you < they else 0), "Dice")
				Game.notice.emit("You rolled %d, they rolled %d. %s" % [you, they, "You win $%d" % bet if you > they else ("You lose $%d" % bet if you < they else "Nobody wins")])
		"food":
			if _ask(p, "See what's hot"):
				_cart()
		"fights":
			if _ask(p, "Fight ring: fight, bet, drink"):
				if card.is_empty():
					_new_card()
				Game.ring_opened.emit()
		"bounty":
			if job.get("kind", "") == "bounty":
				p.prompt = "Bring %s here" % job.name
				p.prompt_action = ""
			elif _ask(p, "Ask who skipped bail"):
				_start_bounty(s)
		"courier":
			if job.get("kind", "") == "courier" and (job.to as Vector3).distance_to(p.global_position) > 8.0:
				p.prompt = "You already have a parcel"
				p.prompt_action = ""
			elif _ask(p, "Take a parcel across town"):
				_start_courier(s)
		"tow":
			if job.get("kind", "") == "tow":
				p.prompt = "Kessler waits for the car"
				p.prompt_action = ""
			elif _ask(p, "Ask Kessler for a tow order"):
				_start_tow()
	return true


# ---------------------------------------------------------------- the ring

## Two more names on the board. The odds are close to right, not exactly.
func _new_card() -> void:
	var names := FIGHTERS.duplicate()
	names.shuffle()
	card.clear()
	for i in 2:
		card.append({"name": names[i], "might": randf_range(0.75, 1.35)})
	var a: float = pow(card[0].might * randf_range(0.88, 1.12), 3.0)
	var b: float = pow(card[1].might * randf_range(0.88, 1.12), 3.0)
	card[0].pays = snappedf(clampf(0.93 * (a + b) / a, 1.15, 5.0), 0.05)
	card[1].pays = snappedf(clampf(0.93 * (a + b) / b, 1.15, 5.0), 0.05)


func next_stake() -> void:
	var can := STAKES.filter(func(x: int) -> bool: return x <= Save.cash)
	stake = can[(can.find(stake) + 1) % can.size()] if not can.is_empty() else STAKES[0]


## Puts the stake on one of the two on the card and sends them in.
func bet(who: int) -> void:
	var at: Vector3 = near.at
	quit()
	Save.earn(-stake, "A bet on a fight")
	job = {"kind": "bout", "at": at, "on": who, "stake": stake, "people": [], "time": 0.0, "over": 0.0, "roar": 0.0}
	Game.quiet = true
	_clear_ring(at)
	for i in 2:
		var n: Npc = Game.world.crowd.spawn_at([["denim", "worker"][i], {"beanie": i == 1}], "thug", at + Vector3(0, 0, -2.6 if i == 0 else 2.6))
		n.keep = true
		n.hp = 120.0
		n.might = card[i].might
		job.people.append(n)
	for i in 2:
		job.people[i].foe = job.people[1 - i]
		job.people[i]._start_fight()
	_goal("$%d on %s" % [stake, card[who].name], Vector3.INF)
	Game.notice.emit("%s against %s" % [card[0].name, card[1].name])


## Nobody stands in the ring while two others fight, the player included.
func _clear_ring(at: Vector3) -> void:
	_sweep(at)
	var p := Game.world.player
	var off := p.global_position - at
	if maxf(absf(off.x), absf(off.z)) < 4.3:
		p.place(at + Vector3(0, 0.1, -5.6), PI)


## The people round the ring shout when something lands.
func _ringside(at: Vector3, seconds: float) -> void:
	for n in Game.world.crowd.npcs:
		if is_instance_valid(n) and n.state == Npc.S.WAIT and n.global_position.distance_to(at) < 10.0 and randf() < 0.7:
			n.cheer(seconds * randf_range(0.6, 1.4))
	if seconds >= 2.0:
		Sfx.at("crowd_cheer_%d" % (randi() % 3), at + Vector3.UP * 1.7, -5.0, 1.0, 9.0)
	elif randf() < 0.6:
		Sfx.at("crowd_gasp_%d" % (randi() % 2) if randf() < 0.45 else "crowd_cheer_1", at + Vector3.UP * 1.7, -10.0, 1.0, 9.0)


## The noise round the ring for as long as somebody is fighting in it.
func _murmur() -> void:
	if job.has("noise") or not job.has("at"):
		return
	var n := Node3D.new()
	m.add_child(n)
	n.global_position = (job.at as Vector3) + Vector3.UP * 1.7
	Sfx.loop3d("crowd_fight", n, -15.0, 8.0, 45.0)
	job.noise = n


## Whoever is left in the ring from the fight before makes room: the ones on their feet go home, the others are dragged off.
func _sweep(at: Vector3) -> void:
	for n in Game.world.crowd.npcs.duplicate():
		if not is_instance_valid(n) or n.role != "thug" or n.lies_in or n.held or job.get("people", []).has(n):
			continue
		var off: Vector3 = (n.lying_at() if n.state == Npc.S.DOWN else n.global_position) - at
		if maxf(absf(off.x), absf(off.z)) < 4.6:
			Game.world.crowd.npcs.erase(n)
			n.queue_free()


func _bout() -> bool:
	var p := Game.world.player
	var dt := get_physics_process_delta_time()
	var at: Vector3 = job.at
	_murmur()
	job.time += dt
	if p.global_position.distance_to(at) > 24.0 or p.car:
		_lost("You left before it was over. So did your $%d" % job.stake)
		return false
	var a: Variant = job.people[0]
	var b: Variant = job.people[1]
	var out_a: bool = not is_instance_valid(a) or a.state == Npc.S.DOWN
	var out_b: bool = not is_instance_valid(b) or b.state == Npc.S.DOWN
	if not out_a and not out_b:
		job.roar -= dt
		if job.roar <= 0.0 and (a.stun > 0.0 or b.stun > 0.0):
			job.roar = 1.6
			_ringside(at, 1.3)
		_goal("%s %d%%, %s %d%%" % [card[0].name, clampi(roundi(a.hp / 1.2), 0, 100), card[1].name, clampi(roundi(b.hp / 1.2), 0, 100)], Vector3.INF)
		if job.time > 50.0: # tired by now: whatever lands, ends it
			a.hp = minf(a.hp, 9.0)
			b.hp = minf(b.hp, 9.0)
		return false
	if job.over == 0.0:
		_ringside(at, 4.0)
	job.over += dt
	if job.over < 1.4:
		return false
	var winner := 1 if out_a else 0
	var on: int = job.on
	var name_: String = card[winner].name
	var pay := roundi(job.stake * float(card[on].pays) / 5.0) * 5
	card.clear()
	if winner == on:
		_won("%s wins. You take" % name_, pay)
	else:
		_lost("%s wins. Your $%d is gone" % [name_, job.stake])
	return false


func patch_up() -> void:
	Save.earn(-PATCH, "A doctor")
	Game.world.player.hp = 100.0


func drink() -> void:
	Save.earn(-DRINK, "A drink")
	var p := Game.world.player
	p.stamina = 1.0
	p.numb = 90.0


## Somebody always knows something. What they know goes on the map.
func ask_around() -> String:
	if tip_cd > 0.0:
		return "\"That's all I heard.\""
	tip_cd = 60.0
	if randf() < 0.35:
		return "\"The garage on Mercer is paying double for a %s this week.\"" % hot_name()
	var s := _elsewhere(Game.world.player.global_position, 60.0, 900.0, ["dice", "race", "bounty", "courier", "shop"])
	if s.is_empty():
		return "\"Quiet night. Nothing doing.\""
	m.waypoint = Vector3(City.held(s.at).x, 1.6, City.held(s.at).z)
	return "\"%s, %s. I put it on your map.\"" % [NAMES[s.kind], where(s.at)]


func _start_fight(s: Dictionary, bar := false) -> void:
	quit()
	_clear_ring_of(s.at)
	job = {"kind": "fights", "purses": [BAR_PURSE] if bar else PURSES, "bar": bar, "at": s.at, "round": 0, "foe": null, "wait": 1.5, "people": [], "asked": false}
	Game.quiet = true
	Game.notice.emit("He brought a crowbar. $%d if you put him down" % BAR_PURSE if bar else "No knives. Last one standing takes the money")


## Steps into the middle for a fight, wherever at the ringside it was agreed.
func _clear_ring_of(at: Vector3) -> void:
	_sweep(at)
	var p := Game.world.player
	var off := p.global_position - at
	if maxf(absf(off.x), absf(off.z)) > 3.6:
		p.place(at + Vector3(0, 0.1, -2.4), PI)


func _fights() -> bool:
	var p := Game.world.player
	var at: Vector3 = job.at
	_murmur()
	if p.global_position.distance_to(at) > 13.0 or p.car:
		var won := int(job.get("purse", 0))
		if won > 0:
			_won("You walk away with", won)
		else:
			Sfx.at("crowd_boo_0", at + Vector3.UP * 1.7, -4.0, 1.0, 9.0)
			_lost("You left the ring")
		return false
	if p.state == Player.State.DOWN:
		quit()
		return false
	if job.asked:
		var purse: int = job.purse
		if _ask(p, "Next fight for $%d. Walk off to keep $%d" % [job.purses[job.round], purse]):
			job.asked = false
			job.wait = 1.2
			p.hp = maxf(p.hp, 60.0)
		return true
	if job.foe == null:
		job.wait -= get_physics_process_delta_time()
		_goal("Round %d for $%d" % [job.round + 1, job.purses[job.round]], Vector3.INF)
		if job.wait <= 0.0:
			var away := at - p.global_position
			away.y = 0.0
			var n: Npc = Game.world.crowd.spawn_at([["worker", "denim", "jacket", "brown"][job.round], {"beanie": job.round % 2 == 0}], "thug", at + (away.normalized() if away.length() > 0.3 else Vector3.FORWARD) * 3.0)
			n.keep = true
			n.hp = 60.0 + job.round * 28.0
			if job.bar:
				n.hp = 95.0
				n.armed = true
				n.human.tool(true)
			_ringside(at, 2.0)
			n._start_fight()
			job.people.append(n)
			job.foe = n
		return false
	var foe: Variant = job.foe
	if is_instance_valid(foe) and foe.state != Npc.S.DOWN:
		foe.timer = 20.0
		if foe.state != Npc.S.FIGHT and foe.stun <= 0.0:
			foe._start_fight()
		job.roar = float(job.get("roar", 0.0)) - get_physics_process_delta_time()
		if job.roar <= 0.0 and (foe.stun > 0.0 or p.since_hurt < 0.2):
			job.roar = 1.6
			_ringside(at, 1.3)
		return false
	_ringside(at, 3.5)
	job.purse = job.purses[job.round]
	job.round += 1
	job.foe = null
	if is_instance_valid(foe):
		foe.keep = false
	if job.round >= job.purses.size():
		_won("Nobody left to fight you.", job.purse)
	else:
		job.asked = true
		_goal("$%d is yours. Fight on, or walk off with it" % job.purse, Vector3.INF)
	return false


# ---------------------------------------------------------------- racing

func _start_race(s: Dictionary) -> void:
	quit()
	Save.earn(-ENTRY, "Street race")
	var at: Vector3 = s.at
	var here := City.held(Vector3(City.avenue_x(at.x), 0, City.street_z(at.z)))
	var stops: Array[Vector3] = []
	var way := Vector2i(-1 if here.x > 0.0 else 1, 0)
	var k := here
	for i in 7: # long legs, never straight back
		var turns: Array[Vector2i] = []
		for w: Vector2i in [way, Vector2i(way.y, way.x), Vector2i(-way.y, -way.x)]:
			var q := k + Vector3(w.x * City.PX, 0, w.y * City.PZ)
			if City.inside(q, -20.0) and not stops.has(q) and q != here:
				turns.append(w)
		if turns.is_empty():
			break
		way = turns.pick_random()
		k += Vector3(way.x * City.PX, 0, way.y * City.PZ)
		stops.append(k)
	var dir := (stops[0] - here).normalized()
	job = {"kind": "race", "stops": stops, "dir": dir, "from": here, "line": here + dir * 16.0 + dir.cross(Vector3.UP) * -1.8, "cars": [], "people": [], "ready": 0.0, "going": false, "next": 0, "home": 0}
	_goal("Drive to the starting line", job.line)


func _line_up() -> void:
	var tr := Game.world.traffic
	var dir: Vector3 = job.dir
	var side := dir.cross(Vector3.UP)
	var mine := Game.world.player.car
	for i in 3:
		var at: Vector3 = job.from + dir * (17.0 + i * 8.0) + side * 1.8
		for o: Vehicle in tr.cars.duplicate():
			if is_instance_valid(o) and not o.keep and not o.is_player and o.ai and o.global_position.distance_to(at) < 9.0:
				tr.remove(o)
		var v := tr.spawn(["turbo", "pony", "sportsedan", "sports", "muscle", "hothatch", "gt"].pick_random(), Transform3D(Basis.looking_at(dir), at + Vector3.UP * 0.05), Traffic.FAST.pick_random(), {"age": 0.08})
		v.keep = true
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
		r.stops.assign(job.stops)
		r.top = clampf(mine.spec.top * 0.27 if mine else 18.0, 15.0, 24.0) + i * 1.4
		v.ai = r
		v.add_child(r)
		job.cars.append(v)


func _race(dt: float) -> void:
	var p := Game.world.player
	var stops: Array = job.stops
	if not job.going:
		var gap := p.where().distance_to(job.line)
		if job.cars.is_empty() and gap < 70.0:
			_line_up()
		if gap > 260.0:
			_lost("They raced without you")
			return
		if p.car and gap < 9.0 and absf(p.car.speed) < 1.5:
			var before := ceili(3.0 - job.ready)
			job.ready += dt
			var left := ceili(3.0 - job.ready)
			_goal("Ready" if left > 0 else "Go", Vector3.INF)
			if left != before and left > 0:
				Sfx.ui("ui", -6.0, 0.8)
				Game.notice.emit(str(left))
			if left <= 0:
				job.going = true
				Sfx.ui("ui", -2.0, 1.6)
				Game.notice.emit("Go")
				for v in job.cars:
					if is_instance_valid(v) and v.ai:
						v.brake = 0.0
						v.ai.set_physics_process(true)
		else:
			job.ready = 0.0
			_goal("Stop beside the others at the starting line", job.line)
		return
	if p.car == null and not p.state == Player.State.BREAK_IN:
		job.out = float(job.get("out", 0.0)) + dt
		if job.out > 12.0:
			_lost("You are out of the race")
			return
	else:
		job.out = 0.0
	var at := p.where()
	if at.distance_to(stops[job.next]) < 16.0:
		job.next += 1
		Sfx.ui("ui", -8.0, 1.5)
	var ahead := 0
	var home := 0
	for v in job.cars:
		if not is_instance_valid(v) or not v.ai is Runner or v.driver == null or v.hp <= 0.0:
			continue
		var r: Runner = v.ai
		if r.stops.is_empty():
			home += 1
			ahead += 1
		elif job.next < stops.size():
			var mine: int = stops.size() - job.next
			if r.stops.size() < mine or (r.stops.size() == mine and v.global_position.distance_to(r.stops[0]) < at.distance_to(stops[job.next])):
				ahead += 1
	if job.next >= stops.size():
		if home == 0:
			_won("First. You win", ENTRY * 3)
		elif home == 1:
			_won("Second. You get back", ENTRY)
		else:
			_lost("You came in %s" % ["third", "last"][mini(home - 2, 1)])
		return
	_goal("%s of 4. %d to go" % [["First", "Second", "Third", "Last"][ahead], stops.size() - job.next], stops[job.next])


# ---------------------------------------------------------------- skipped bail

func _start_bounty(s: Dictionary) -> void:
	var to := _elsewhere(s.at, 150.0, 520.0)
	if to.is_empty():
		return
	quit()
	var who: String = WANTED.pick_random()
	job = {"kind": "bounty", "name": who, "home": s.at, "to": to.at + Vector3(randf_range(2.0, 3.0), 0, 0.6), "who": null, "seen": false, "pay": 400 + 50 * randi_range(0, 6), "people": []}
	Game.say("Bail clerk", "%s skipped bail. Out cold is fine. $%d if you bring the body in breathing." % [who, job.pay], 5.0)


func _bounty() -> void:
	var p := Game.world.player
	var at := p.where()
	if job.who == null:
		_goal("Find %s, %s" % [job.name, where(job.to)], job.to)
		if at.distance_to(job.to) < 75.0:
			var n: Npc = Game.world.crowd.spawn_at(["worker", {"beanie": true}], "thug", job.to)
			n.keep = true
			n.state = Npc.S.WAIT
			n.timer = 1e9
			n.hp = 85.0
			job.who = n
			job.people.append(n)
		return
	if not is_instance_valid(job.who):
		_lost("You lost %s" % job.name)
		return
	var n: Npc = job.who
	if n.state != Npc.S.DOWN:
		_goal("Knock out %s" % job.name, n.global_position)
		if n.state == Npc.S.WAIT and p.car == null and n.global_position.distance_to(at) < 7.0:
			Game.shout(n, "I'm not going back!", 2.2)
			n._start_fight()
		elif n.state == Npc.S.FIGHT:
			n.timer = maxf(n.timer, 5.0)
		return
	var lies := n.lying_at()
	var with_me: bool = p.haul.who == n or (n.lies_in != null and n.lies_in == p.car)
	if lies.distance_to(job.home) < 11.0 and p.haul.who != n and (n.lies_in == null or n.lies_in is Dumpster or n.lies_in.linear_velocity.length() < 1.0):
		n.keep = false
		if n.lies_in or n.held:
			n.queue_free()
		_won("%s is back in custody." % job.name, job.pay)
	elif with_me and lies.distance_to(job.home) < 11.0:
		_goal("Put %s down" % job.name, Vector3.INF)
	elif with_me:
		_goal("Bring %s to Ace Bail Bonds" % job.name, job.home)
	elif n.held:
		_goal("Get back in the car with %s" % job.name, lies)
	else:
		_goal("Pick up %s and load them in a car" % job.name, lies)


# ---------------------------------------------------------------- parcels

func _start_courier(s: Dictionary) -> void:
	var to := _elsewhere(s.at, 260.0, 760.0)
	if to.is_empty():
		return
	quit()
	var far: float = (to.at as Vector3).distance_to(s.at)
	job = {"kind": "courier", "to": to.at, "pay": roundi((90.0 + far * 0.45) / 10.0) * 10}
	m.clock = 28.0 + far / 9.5
	Sfx.at("door_open", s.at, -8.0)


func _courier(dt: float) -> void:
	_goal("Take the parcel to %s" % where(job.to), job.to)
	m.clock -= dt
	var p := Game.world.player
	if p.where().distance_to(job.to) < (9.0 if p.car else 5.0) and (p.car == null or absf(p.car.speed) < 3.0):
		_won("Delivered.", job.pay)
	elif m.clock <= 0.0:
		_lost("Too late. They won't pay for it now")


# ---------------------------------------------------------------- tow orders

func _start_tow() -> void:
	var c := City.cell_of(OFFICE)
	var list: Array[Transform3D] = []
	for x in range(c.x - 3, c.x + 4):
		for z in range(c.y - 4, c.y + 5):
			var k := Vector2i(x, z)
			if absi(x) + absi(z) < 3 or City.by_hand(k):
				continue
			for t in Game.world.city.parks_of(k):
				if t.origin.y < 0.1: # at the kerb, where a truck can back up
					list.append(t)
	if list.is_empty():
		return
	quit()
	var t: Transform3D = list.pick_random()
	job = {"kind": "tow", "t": t, "car": null, "cars": [], "type": ["sedan", "midsize", "coupe", "wagon", "compact", "euro", "luxury"].pick_random(), "pay": 250 + roundi(t.origin.distance_to(OFFICE) / 40.0) * 10}
	Game.say("Kessler", "A %s, %s. $%d on top of the usual if it gets here in one piece." % [CarSpecs.of(job.type).name, where(t.origin), job.pay], 5.0)


func _tow() -> void:
	var tr := Game.world.traffic
	var t: Transform3D = job.t
	if job.car == null:
		_goal("Pick up the %s, %s" % [CarSpecs.of(job.type).name, where(t.origin)], t.origin)
		if Game.player_pos().distance_to(t.origin) < 100.0:
			for o: Vehicle in tr.cars.duplicate():
				if is_instance_valid(o) and not o.keep and not o.is_player and o.ai == null and o.global_position.distance_to(t.origin) < 7.5:
					tr.remove(o)
			job.car = tr.spawn(job.type, t.translated(Vector3.UP * 0.05), Color(0.30, 0.02, 0.02), {"age": 0.5})
			job.car.keep = true
			job.cars.append(job.car)
		return
	if not is_instance_valid(job.car):
		_lost("The car is gone, and so is the money")
		return
	var v: Vehicle = job.car
	if tr.tow.hitch.load == v:
		_goal("Bring it to the yard and let it down", Mission.YARD)
	else:
		_goal("Hook up the %s" % v.spec.name, v.global_position)


## A car was let down in the yard.
func towed(v: Vehicle) -> void:
	if job.get("kind", "") == "tow" and is_instance_valid(job.car) and job.car == v:
		var pay := roundi(job.pay * clampf(v.hp / 80.0, 0.3, 1.0) / 10.0) * 10
		job.cars = []
		_won("Kessler adds", pay)
