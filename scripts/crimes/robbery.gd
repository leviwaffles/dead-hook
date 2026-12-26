class_name Robbery extends RefCounted
## Holding up one of the five stores. Show the person behind the counter a weapon and it starts: the register, then whatever else the place has.
## Each is different. The diner is full of wallets and has a cook. The clothing store has a new coat to walk out in. The pawnshop locks its door.
## Nobody at the Rookery calls the police, and nobody there sits still either. And Wayne has a revolver of his own.
## loot: words, dollars, seconds to take it. call: seconds until somebody has phoned, or never.
const STORES := {
	"diner": {"call": 30.0, "loot": [["Empty the register", 220, 5.0]]},
	"clothes": {"call": 42.0, "loot": [["Empty the register", 170, 4.5]]},
	"pawn": {"call": 20.0, "loot": [["Empty the register", 330, 6.0], ["Break the glass and take the rings", 380, 4.0]]},
	"bar": {"call": -1.0, "loot": [["Empty the register", 210, 5.0], ["Take Costa's envelope, under the bar", 620, 3.0]]},
	"guns": {"call": -1.0, "loot": [["Empty the cash box", 760, 6.0], ["Take the shells under the counter", 0, 2.5]]},
}
## From behind the counter to the middle of the store.
const WAY := {
	"diner": [Vector2(10.35, 7.6), Vector2(10.35, 4.9), Vector2(8.6, 4.4)], "clothes": [Vector2(4.5, 7.5), Vector2(4.5, 5.5), Vector2(5.6, 5.3)],
	"pawn": [Vector2(8.35, 6.5), Vector2(8.35, 4.75), Vector2(6.2, 3.7)], "bar": [Vector2(8.65, 4.62), Vector2(8.65, 2.75), Vector2(7.6, 2.4)],
	"guns": [Vector2(7.2, 9.8), Vector2(7.2, 7.7), Vector2(5.6, 7.1)],
}
const CURTAIN := Vector2(2.0, 7.0)
const SAY := {
	"up": ["Okay. Okay! Hands are up.", "Take it. It's not even my money.", "Easy. I have a cat."],
	"out": ["I'm coming out. Slowly. Knees like these, always slowly.", "Fine. Fine! Coming round."],
	"cook": ["Who's yelling in my diner?", "I just mopped that!"],
	"lock": ["You're locked in, genius.", "That's a two-inch bolt. Good luck."],
	"open": ["It's open! It's open!"],
	"bar": ["In here? You're robbing here?", "Sit down, tow man. Or don't."],
	"wayne": ["You're robbing a gun store. Think about it.", "Wrong laundry."],
	"nerve": ["You've got some nerve.", "Register's empty. You'd know."],
}
var o: Rooms
var id := ""
var t := 0.0
var loot: Array = []                       # what is left: words, dollars, seconds, and how far along
var call_in := -1.0
var called := false
var sum := 0
var locked := false
var lock_body: StaticBody3D
var force := 0.0
var clerk: Npc
var way: Array = []                        # of the clerk, on the way out here
var out_here := false
var wants_f := false
var took := {}                             # patrons whose wallets are gone
var part := 0.0
var turned := 0.0                          # how long nobody has pointed anything at Wayne
var lead := 0                              # who works it out: 0 is this PC
var crew := {}                             # who else is in here: number -> {held, sum}
var begun: Array = []                      # everybody who was in here, in the order they came
var total := 0                             # what the others have taken out so far
var hand := {}                             # who is at which drawer: words -> [who, when]
var told_ := 0
var told_t := 0.0
var friend_holds := false
var did := false                           # whether this one had a part in it
var trouble := false                       # the cook, the regulars, Wayne: whoever does something about it has begun


static func robbed(id_: String) -> bool:
	return int(Save.house.get("robbed", {}).get(id_, -1)) == int(Hideout.data().get("night_no", 0))


static func can(rooms: Rooms) -> bool:
	return Game.world.mission.roaming() and rooms.job == null and not rooms.upset and rooms.brawl == null and not robbed(rooms.here) and not rooms.people.is_empty()


func _init(rooms: Rooms, lead_ := 0) -> void:
	o = rooms
	lead = lead_
	id = o.here
	begun = o.people.duplicate()
	clerk = o.people[0]
	clerk.role = "ped"
	clerk.keep = false
	clerk.courage = 0.15
	var less := lerpf(1.0, 0.45, Crimes.heat("robbery"))
	for q: Array in STORES[id].loot:
		loot.append([q[0], roundi(q[1] * less / 10.0) * 10, q[2], 0.0])
	call_in = float(STORES[id].call) * lerpf(1.0, 0.6, Crimes.heat("robbery"))
	if lead != 0:
		_hands(true)
		return
	did = true
	Hints.tell("rob", true)
	_hands(true)
	if id == "guns":
		Game.shout(clerk, SAY.wayne[0], 2.6)
	else:
		Game.shout(clerk, SAY.up.pick_random(), 2.4)
	Sfx.voice("gasp", clerk.voice, clerk.eye(), -8.0)
	for i in range(1, o.people.size()): # the ones at the tables: heads down in the diner, out of the door everywhere else
		var n: Npc = o.people[i]
		if is_instance_valid(n) and n.guest and id == "diner":
			n.human.pose.lean = Vector3(0.75, 0, 0)
	if id in ["clothes", "guns"]:
		_send_out(0)


func _hands(up: bool) -> void:
	if not is_instance_valid(clerk) or clerk.state == Npc.S.DOWN:
		return
	for s: String in ["L", "R"]:
		var k := 1.0 if s == "R" else -1.0
		if up:
			clerk.human.arm(s, Vector3(k * 0.34, 1.78, -0.16), 1.0, {"fist": 0.05, "dir": Vector3(k * 0.1, 1.0, 0.0), "palm": Vector3(0, 0, -1), "pole": Vector3(k, -0.6, 0.1)})
		else:
			clerk.human.free_arm(s)


## Everybody who only came to eat leaves, but for the first few.
func _send_out(stay: int) -> void:
	for n: Variant in o.people.slice(1 + stay):
		if is_instance_valid(n) and n.guest:
			o.hurry(n)


func held() -> bool:
	return friend_holds or i_hold()


func i_hold() -> bool:
	return Game.world.player.grab.stage in ["hold", "keep", "tie"]


# ---------------------------------------------------------------- every tick

func tick(dt: float, p: Player) -> void:
	t += dt
	var in_ := p.car == null and o.inside(p.global_position) == id
	if not in_:
		_finish(p)
		return
	if Net.me:
		_tell_on(dt, p)
	if lead != 0:
		if is_instance_valid(clerk) and clerk.guest and clerk.state != Npc.S.DOWN:
			var to := p.global_position - clerk.global_position
			clerk.human.pose.head_look = Vector2(0, clampf(wrapf(atan2(-to.x, -to.z) - clerk.rotation.y, -PI, PI), -0.9, 0.9))
		return
	_clerk(dt, p)
	call("_" + id, dt, p)
	if locked and held():
		_unlock()
		if is_instance_valid(p.grab.who):
			Game.shout(p.grab.who, SAY.open[0], 1.8)
	if call_in > 0.0 and not called:
		call_in -= dt * (0.45 if held() else 1.0) # whoever would phone thinks twice with somebody's neck at stake
		if call_in <= 0.0:
			_police()


func _police() -> void:
	called = true
	Game.say("RADIO", "Robbery in progress on Mercer. All units.", 3.0)
	Game.set_wanted(2)
	Standoff.begin(Vector3(float(o.r.door) + 0.57, Rooms.FLOOR, Rooms.FRONT + 0.6), Vector3.BACK)


## Hands up, on the way out here, held, let go, or on the floor.
func _clerk(dt: float, p: Player) -> void:
	if not is_instance_valid(clerk) or clerk.ghost or clerk.state == Npc.S.DOWN or trouble and id == "guns":
		return
	if p.grab.who == clerk:
		out_here = true
		return
	if not way.is_empty():
		if clerk.march(o.at(way[0].x, way[0].y), dt, 1.9):
			way.pop_front()
			if way.is_empty():
				clerk.led = false
				out_here = true
				clerk.role = "ped" # and now somebody can stand behind them
				clerk.keep = false
				clerk.guest = false
				clerk.courage = 0.15
				clerk.facing = PI
				clerk.collision_layer = 4
				clerk.state = Npc.S.WAIT
				clerk.timer = 1e9
		return
	if not out_here and clerk.state != Npc.S.WAIT:
		clerk.state = Npc.S.WAIT
		clerk.timer = 1e9
	if out_here:
		if clerk.state == Npc.S.FLEE: # let go
			o.hurry(clerk)
			_hands(false)
		elif clerk.state == Npc.S.WAIT:
			clerk.rotation.y = lerp_angle(clerk.rotation.y, PI, 1.0 - exp(-dt * 6.0))
		return
	var to := p.global_position - clerk.global_position
	clerk.human.pose.head_look = Vector2(0, clampf(wrapf(atan2(-to.x, -to.z) - clerk.rotation.y, -PI, PI), -0.9, 0.9))


# ---------------------------------------------------------------- what each of them does about it

func _diner(_dt: float, p: Player) -> void:
	if t > 13.0 and not trouble and not held() and p.grab.stage == "" and way.is_empty() and not out_here: # the cook has a pan, or something like one
		trouble = true
		var n := Game.world.crowd.spawn_at(["worker", {"tint": Color(0.85, 0.85, 0.82)}], "thug", o.at(10.4, 9.0))
		n.keep = true
		n.hp = 78.0
		n.human.tool("bat")
		n.armed = true
		n._start_fight()
		n.timer = 90.0
		Game.shout(n, SAY.cook.pick_random(), 2.4)
	if t > 6.0 and t < 7.0 and o.people.size() > 3: # one of them makes it out of the door
		var n: Npc = o.people[-1]
		if is_instance_valid(n) and n.guest and p.global_position.distance_to(n.global_position) > 2.5:
			o.hurry(n)
			t = 7.0


func _clothes(_dt: float, _p: Player) -> void:
	pass


func _pawn(_dt: float, _p: Player) -> void:
	if t > 3.5 and not trouble and not held() and not out_here and way.is_empty() and is_instance_valid(clerk) and clerk.state != Npc.S.DOWN:
		trouble = true
		locked = true
		Sfx.at("lock", o.door.position + Vector3(0.5, 1.2, 0), 2.0, 0.7, 7.0)
		Sfx.at("car_alarm", o.at(4.5, 5.0, 2.5), -9.0, 1.6, 9.0)
		Game.shout(clerk, SAY.lock.pick_random(), 2.4)
		Game.notice.emit("He pushed a button. The door is locked")
		_bolt()


func _bolt() -> void:
	locked = true
	if not is_instance_valid(lock_body):
		lock_body = StaticBody3D.new()
		lock_body.collision_layer = 1
		var cs := CollisionShape3D.new()
		var s := BoxShape3D.new()
		s.size = Vector3(1.3, 2.6, 0.12)
		cs.shape = s
		cs.position = Vector3(float(o.r.door) + 0.57, Rooms.FLOOR + 1.3, Rooms.FRONT + 0.27)
		lock_body.add_child(cs)
		o.add_child(lock_body)


func _unlock() -> void:
	locked = false
	if is_instance_valid(lock_body):
		lock_body.queue_free()
	if is_instance_valid(o.door):
		Sfx.at("lock", o.door.position + Vector3(0.5, 1.2, 0), -2.0, 1.2, 6.0)


func _bar(_dt: float, _p: Player) -> void:
	if t < 2.2 or trouble:
		return
	trouble = true
	var most := 2
	for n: Variant in o.people.slice(1):
		if not is_instance_valid(n) or not n.guest:
			continue
		if most > 0:
			most -= 1
			o.rise(n)
			n.role = "thug"
			n.hp = randf_range(60.0, 80.0)
			n.courage = 1.0
			n._start_fight()
			n.timer = 60.0
			if most == 1:
				Game.shout(n, SAY.bar.pick_random(), 2.4)
		else:
			o.hurry(n)


func _guns(dt: float, p: Player) -> void:
	if trouble or not is_instance_valid(clerk) or clerk.state == Npc.S.DOWN or held() or out_here or not way.is_empty():
		return
	var to := (clerk.global_position - p.global_position) * Vector3(1, 0, 1)
	var covered := Arms.gun(p.weapon) and Arms.loaded(p.weapon) > 0 and to.normalized().dot(p.forward()) > 0.86
	turned = 0.0 if covered else turned + dt
	if turned < (2.4 if t < 4.0 else 1.1):
		return
	trouble = true # he had one under the counter the whole time
	_hands(false)
	clerk.role = "thug"
	clerk.guest = false
	clerk.gun = "revolver"
	clerk.human.tool("revolver")
	clerk.hp = 80.0
	clerk.courage = 1.0
	clerk.collision_layer = 4
	clerk._start_fight()
	clerk.timer = 90.0
	Game.shout(clerk, SAY.wayne[1], 2.0)


# ---------------------------------------------------------------- what can be taken

func run(p: Player, dt: float) -> bool:
	wants_f = false
	if not p.can_act() or p.action != "" or p.grab.stage in ["hold", "tie"]:
		return false
	if locked and p.global_position.distance_to(Vector3(float(o.r.door) + 0.57, p.global_position.y, Rooms.FRONT)) < 1.6:
		var secs := 5.0 * (p.arms.stat("open") if p.weapon != "" else 1.8)
		p.prompt = "Force the door"
		p.prompt_action = "interact"
		if Input.is_action_pressed("interact"):
			var was := force
			force += dt / maxf(1.6, secs)
			if int(was * 6.0) != int(force * 6.0):
				Sfx.at("crash_%d" % (randi() % 4), p.global_position + Vector3.UP, -12.0, 0.8, 5.0)
			if force >= 1.0:
				_unlock()
				if lead != 0:
					Net.me.tell(lead, "rob do", ["unlock", []])
		p.progress = force
		return true
	var c := o.counter()
	var d := Vector2(p.global_position.x - o.at(c.x, c.y).x, p.global_position.z - o.at(c.x, c.y).z)
	var near := absf(d.x) < 3.0 and absf(d.y) < 1.15
	if near and not loot.is_empty():
		_take(p, dt)
		if p.grab.stage == "" and _clerk_waits():
			wants_f = true
			p.prompt += "    %s: get them out here" % Controls.label("shove")
			if Input.is_action_just_pressed("shove"):
				_come_out()
		return true
	if near and p.grab.stage == "" and _clerk_waits():
		p.prompt = "Get them out here"
		p.prompt_action = "shove"
		if Input.is_action_just_pressed("shove"):
			_come_out()
		return true
	if id == "clothes" and p.grab.stage == "":
		return _coat(p, dt)
	if id == "diner":
		return _wallet(p, dt)
	return false


func _clerk_waits() -> bool:
	return is_instance_valid(clerk) and clerk.state != Npc.S.DOWN and not out_here and way.is_empty() and not (trouble and id == "guns")


func _come_out() -> void:
	if lead != 0:
		Net.me.tell(lead, "rob do", ["come", []])
		return
	if not way.is_empty() or out_here or not is_instance_valid(clerk) or clerk.state == Npc.S.DOWN:
		return
	way = WAY[id].duplicate()
	clerk.led = true
	clerk.state = Npc.S.WAIT
	Game.shout(clerk, SAY.out.pick_random(), 2.2)


func _take(p: Player, dt: float) -> void:
	var q: Array = loot[0]
	p.prompt = "%s%s" % [q[0], ". $%d" % (int(q[1]) - _paid(q)) if int(q[1]) > 0 else ""]
	p.prompt_action = "interact"
	p.progress = q[3]
	var at_it: Array = hand.get(q[0], [0, 0.0])
	if Net.me and at_it[0] not in [0, Net.me.id] and Net.now() - float(at_it[1]) < 600.0:
		p.prompt = "%s is emptying it" % Lobby.me.name_of(at_it[0])
		p.prompt_action = ""
		return
	if not Input.is_action_pressed("interact"):
		return
	did = true
	var was := _paid(q)
	if q[3] == 0.0 and (q[0] as String).begins_with("Break"):
		Sfx.at("glass_0", p.global_position + Vector3.UP, 0.0, 1.0, 7.0)
	q[3] = minf(1.0, float(q[3]) + dt / float(q[2]))
	var now := _paid(q)
	if now > was:
		sum += now - was
		Save.cash += now - was
		Sfx.ui("ui", -12.0, 1.5)
	if Net.me and (q[3] >= 1.0 or Engine.get_physics_frames() % 9 == 0):
		_do("take", [q[0], q[3], sum])
	if q[3] >= 1.0:
		loot.pop_front()
		if id == "bar" and loot.is_empty():
			Game.notice.emit("That one was Costa's. He'll hear about it")
			Game.world.mission.word.crew_cd = 7.0
		elif id == "guns" and loot.is_empty():
			var got := 0
			for g: String in ["revolver", "pump", "beanbag"]:
				if g in Arms.own().arms:
					Arms.own().stock[g] = int(Arms.own().stock.get(g, 0)) + 8
					got += Arms.take_shots(g, 8)
			if got == 0 and not ["revolver", "pump", "beanbag"].any(func(g: String) -> bool: return g in Arms.own().arms):
				Save.cash += 120
				sum += 120
				Game.notice.emit("Shells for guns you don't own. $120 at the pawnshop")
			else:
				Game.notice.emit("%d shots on you, and the rest is in the armory" % got)
		Save.keep()


## In fives, as it comes out of the drawer.
func _paid(q: Array) -> int:
	return int(q[1]) if float(q[3]) >= 1.0 else int(int(q[1]) * floorf(float(q[3]) * 5.0) / 5.0 / 5.0) * 5


## The people at the tables have their heads down and their wallets out.
func _wallet(p: Player, dt: float) -> bool:
	for i in range(1, o.people.size()):
		var n: Npc = o.people[i]
		if not is_instance_valid(n) or not n.guest or took.has(n):
			continue
		var to := (n.global_position - p.global_position) * Vector3(1, 0, 1)
		if to.length() > 1.7 or to.normalized().dot(p.forward()) < 0.3:
			continue
		p.prompt = "Take their wallet"
		p.prompt_action = "interact"
		if Input.is_action_pressed("interact"):
			part += dt / 0.9
			p.progress = part
			if part >= 1.0:
				part = 0.0
				took[n] = true
				var got := randi_range(3, 14) * 5
				sum += got
				Save.earn(got)
				did = true
				if Net.me:
					_do("wallet", [int(n.get_meta("no", -1)), sum])
				Sfx.ui("ui", -12.0, 1.4)
				Game.notice.emit("$%d" % got)
		else:
			part = 0.0
		return true
	return false


## A coat off the rail, on in the fitting room: nobody outside is looking for that one.
func _coat(p: Player, dt: float) -> bool:
	if took.has("coat") or p.global_position.distance_to(o.at(CURTAIN.x, CURTAIN.y)) > 1.6:
		return false
	p.prompt = "Put on something else"
	p.prompt_action = "interact"
	if not Input.is_action_pressed("interact"):
		part = 0.0
		return true
	part += dt / 2.5
	p.progress = part
	if part >= 1.0:
		took["coat"] = true
		var d := Hideout.data()
		var new_: Array = Closet.sold().filter(func(q: String) -> bool: return q not in d.clothes)
		if new_.is_empty():
			new_ = Closet.sold().filter(func(q: String) -> bool: return q != Closet.wear())
		var q: String = new_.pick_random()
		if q not in d.clothes:
			d.clothes.append(q)
		d.wear = q
		Closet.dress(p, true)
		Save.keep()
		call_in = maxf(call_in, 1.0)
		Game.notice.emit("%s. It's yours now. They're looking for the other one" % Closet.OUTFITS[q].name)
	return true


# ---------------------------------------------------------------- with friends (see Holdup)

func _do(what: String, args: Array) -> void:
	if lead != 0:
		Net.me.tell(lead, "rob do", [what, args])
	else:
		if what == "take":
			hand[args[0]] = [Net.me.id, Net.now()]
		told_t = minf(told_t, 0.1)


## What the others have to know: from whoever runs it how it stands, from the others whether they hold somebody.
func _tell_on(dt: float, p: Player) -> void:
	told_t -= dt
	if told_t > 0.0:
		return
	told_t = 0.2
	var mine := i_hold()
	if lead != 0:
		did = did or mine or p.arms.showing()
		if mine != (told_ == 1):
			told_ = int(mine)
			Net.me.tell(lead, "rob do", ["held", [mine]])
		return
	friend_holds = crew.values().any(func(c: Dictionary) -> bool: return c.held)
	var s := state()
	if s.hash() != told_ or Engine.get_physics_frames() % 90 < 13:
		told_ = s.hash()
		Net.me.tell(0, "rob", [s])


func state() -> Dictionary:
	var gone := []
	for i in begun.size():
		var n: Variant = begun[i]
		if not is_instance_valid(n) or not n.guest:
			gone.append(i)
	var busy := {}
	for w: String in hand:
		if Net.now() - float(hand[w][1]) < 500.0:
			busy[w] = hand[w][0]
	total = 0
	for c: Dictionary in crew.values():
		total += int(c.sum)
	return {"id": id, "loot": loot.map(func(q: Array) -> Array: return [q[0], snappedf(q[3], 0.01)]), "gone": gone, "took": range(begun.size()).filter(func(i: int) -> bool: return is_instance_valid(begun[i]) and took.has(begun[i])), "called": called, "locked": locked, "trouble": trouble, "out": out_here or not way.is_empty(), "held": held(), "sum": sum + total, "hand": busy, "call": ceilf(call_in), "lot": loot.map(func(q: Array) -> int: return int(q[1]))}


## As it stands on the PC that runs it.
func wear(s: Dictionary) -> void:
	for i: int in s.gone:
		if i < begun.size() and is_instance_valid(begun[i]) and begun[i].guest:
			var n: Npc = begun[i]
			o.people.erase(n)
			Game.world.crowd.npcs.erase(n)
			n.queue_free()
	for i: int in s.took:
		if i < begun.size() and is_instance_valid(begun[i]):
			took[begun[i]] = true
	var left := {}
	for i in s.loot.size():
		left[s.loot[i][0]] = i
	loot = loot.filter(func(q: Array) -> bool: return left.has(q[0]))
	for q: Array in loot:
		q[3] = maxf(q[3], float(s.loot[left[q[0]]][1]))
		q[1] = int(s.lot[left[q[0]]])
	hand = {}
	for w: String in s.hand:
		if s.hand[w] != Net.me.id:
			hand[w] = [s.hand[w], Net.now()]
	total = int(s.sum) - sum
	trouble = s.trouble
	call_in = s.call
	friend_holds = s.held and not i_hold()
	out_here = s.out
	if s.locked and not locked:
		_bolt()
	elif locked and not s.locked:
		_unlock()
	if s.called and not called:
		called = true
		if did: # they are after everybody who had a hand in it
			Game.set_wanted(2)


## Somebody else in here has done something. Only on the PC that runs it.
func helped(who: int, what: String, a: Array) -> void:
	if not crew.has(who):
		crew[who] = {"held": false, "sum": 0}
	match what:
		"held": crew[who].held = a[0]
		"come": _come_out()
		"unlock": _unlock()
		"out": crew.erase(who) if a.is_empty() else crew.set(who, {"held": false, "sum": a[0], "gone": true})
		"wallet":
			crew[who].sum = a[1]
			if a[0] >= 0 and a[0] < begun.size() and is_instance_valid(begun[a[0]]):
				took[begun[a[0]]] = true
		"take":
			crew[who].sum = a[2]
			hand[a[0]] = [who, Net.now()]
			for q: Array in loot.duplicate():
				if q[0] == a[0]:
					q[3] = maxf(q[3], a[1])
					if q[3] >= 1.0:
						loot.erase(q)
	told_t = 0.0


func gone_away(who: int) -> void:
	if lead == who:
		lead = 0
	elif crew.has(who):
		crew[who].held = false
		crew[who].gone = true


## The one who ran it has walked out. It goes on here.
func take_over(s: Dictionary) -> void:
	wear(s)
	lead = 0
	did = true
	crew = {0: {"held": false, "sum": int(s.sum) - sum, "gone": true}}
	friend_holds = false


## Out of the door, but others are still at it: true when this one is done and it isn't over.
func _hand_on() -> bool:
	if lead != 0:
		Net.me.tell(lead, "rob do", ["out", [sum]])
	else:
		var next := 0
		for who: int in crew:
			if who != 0 and not crew[who].has("gone") and Net.me.nicks.has(who):
				next = who
		if next == 0:
			Net.me.tell(0, "rob over", [])
			total = 0
			for c: Dictionary in crew.values():
				total += int(c.sum)
			return false
		Net.me.tell(next, "rob lead", [state()])
		Net.me.tell(0, "rob over", [])
	o.job = null
	o.upset = true
	_unlock_quietly()
	if sum > 0:
		Game.notice.emit("$%d in your pocket. The others are still in there" % sum)
	return true


# ---------------------------------------------------------------- afterwards

func _finish(p: Player) -> void:
	if Net.me and _hand_on():
		return
	o.job = null
	o.upset = true
	_unlock_quietly()
	if sum + total == 0 and not called and t < 6.0: # waved something about, thought better of it
		Game.crime(0.4, p.global_position)
		return
	var d: Dictionary = Save.house.get("robbed", {})
	d[id] = int(Hideout.data().get("night_no", 0))
	Save.house["robbed"] = d
	Crimes.warm("robbery", 0.25)
	Save.keep()
	Game.notice.emit("$%d out of %s" % [sum + total, Rooms.LIST[id].name])
	Newspaper.note("robbed", {"place": Rooms.LIST[id].name, "sum": sum + total})
	if took.has("coat") and Game.wanted > 0 and not held() and Standoff.me == null:
		Game.set_wanted(1)
	elif not called and call_in > 0.0:
		Game.crime(0.9, p.global_position)


func _unlock_quietly() -> void:
	locked = false
	if is_instance_valid(lock_body):
		lock_body.queue_free()
