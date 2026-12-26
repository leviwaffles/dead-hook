class_name CrimeShakedown extends Crime
## A bluffing game across a small table. Everybody has a nerve nobody can see, money, and something they aren't saying. Push to just past the
## nerve and they talk; push further and they say whatever ends it. What gives a lie away is in how they say it.
const MOVES := [["talk", "Talk"], ["bluff", "Bluff"], ["threaten", "Threaten"], ["wait", "Say nothing"], ["smash", "Smash something"], ["food", "Offer food and a deal"], ["stop", "Stop for tonight"]]
const TURNS := 10
var g := {}
var who: Npc
var pressure := 0.0
var trust := 0.0
var smashed := 0
var turn := 0
var pick := 0
var talking := 0.0                         # until they are done answering
var next_line := []                        # [who, text] after that one
var cash := 0
var got: Array = []
var last := ""
var bluffed := 0
var scared := 0                            # how often they have been threatened
var was_view := 1
var busy := false                          # said something, and waiting to see what it does


func start() -> void:
	if story and not o.has("guest"):
		_ready_him()
		return
	g = o.get("guest", {})
	home = Vector3.INF
	m.house.stuff.mend()
	who = m.house.guests.live.get(int(g.get("id", -1)))
	if not is_instance_valid(who):
		fail("There is nobody on the chair")
		return
	o.at = who.global_position # where a friend has to be to have a part in it
	trust = float(g.trust)
	pressure = 0.12 + 0.05 * int(g.nights)
	var me := p()
	me.haul.drop()
	me.draw_bar(false)
	me.locked_input = true
	was_view = me.cam.foot_shot
	me.cam.set_foot_shot(1)
	me.place(Warehouse.at(Furnish.CHAIR.x + 0.05, Furnish.CHAIR.y - 1.32, Warehouse.HIGH), PI)
	me.cam.pitch = -0.16
	g.inside = true
	if int(g.tired) > 0 or float(g.fed) < 0.2:
		_answer("hungry" if float(g.fed) < 0.2 else "shut")
		go("out")
		return
	if m.roaming():
		Mutt.growl_at(self)
	_answer("arrive" if g.told.is_empty() and int(g.nights) == 0 else "stall")
	go("play")
	goal("%s, %s" % [g.name, Folks.KINDS[g.kind].about])


func _answer(what: String, tail := "") -> void:
	var text := Folks.say(g, what)
	next_line = [tail] if tail != "" else []
	Game.shout(who, text, 2.6, Folks.first(g).to_upper() if text in Folks.KINDS[g.kind].values() else "")
	talking = 1.1


## A night of the story: he sits upstairs already, and the player walks up to him.
func _ready_him() -> void:
	Game.set_wanted(0)
	var n := m.tasks.who(o.who, true)
	if n == null:
		fail("HE GOT AWAY")
		return
	var f := Folks.file(n, "costa")
	f.merge({"money": 0, "told": ["cash"], "nerve": 0.5, "liar": false}, true)
	m.house.guests.put(n, Guests.CHAIR)
	o.guest = f
	o.tip = {"sort": "secret", "text": o.text}
	home = Vector3.INF
	go("walk")
	_show_way()


## First the stairs at the back of the garage, then the chair.
func _show_way() -> void:
	var up := Warehouse.upstairs(p().global_position)
	goal("He's on the chair" if up else "Go upstairs. The stairs are through the back of the garage", Warehouse.at(Furnish.CHAIR.x, Furnish.CHAIR.y - 1.3, Warehouse.HIGH) if up else Warehouse.at(1.1, 4.2))


## How far past the nerve they are.
func over_nerve() -> float:
	var nerve := float(g.nerve) * (1.0 - 0.34 * trust) - 0.05 * Hideout.fixed("coffee") - 0.035 * Hideout.fixed("heat") + 0.05
	return pressure - nerve


func work(dt: float) -> void:
	var me := p()
	if stage == "walk":
		_show_way()
		var at := Warehouse.at(Furnish.CHAIR.x, Furnish.CHAIR.y, Warehouse.HIGH)
		if me.car == null and me.can_act() and me.global_position.distance_to(at) < 2.8:
			prompted = true
			me.prompt = "Sit down across from him"
			me.prompt_action = "interact"
			if Input.is_action_just_pressed("interact"):
				start()
		return
	prompted = true
	me.prompt = ""
	me.velocity = Vector3.ZERO
	if not is_instance_valid(who):
		fail("They are gone")
		return
	# what the body says: still when calm, shaking when it gets close
	var near := clampf(1.0 - absf(over_nerve()) * 3.0, 0.0, 1.0)
	var t0 := Time.get_ticks_msec() * 0.001
	who.human.pose.head_look = Vector2(0.10 + near * 0.12 + sin(t0 * 1.3) * 0.05, sin(t0 * (0.7 + near * 2.0)) * (0.15 + near * 0.18))
	who.human.pose.lean = Vector3(-0.04 + near * 0.16, 0, sin(t0 * 11.0) * 0.012 * near)
	talking -= dt
	if stage == "play" and not has_meta("bad") and lend("bad", "Hold to lean on them too", who.global_position, 2.8, 2.0): # the one across the table is the nice one now
		set_meta("bad", true)
		pressure += 0.12
		trust = clampf(trust + 0.08, 0.0, 1.0)
		_answer("near" if over_nerve() > -0.16 else "stall")
	if talking > 0.0:
		return
	if busy:
		return
	if not next_line.is_empty():
		Game.subtitle.emit("", next_line.pop_front(), 3.0)
		talking = 1.4
		return
	if stage == "out":
		_end()
		return
	_menu(me)


func _menu(_me: Player) -> void:
	for i in 6:
		if Input.is_action_just_pressed("view%d" % (i + 1)):
			choose(MOVES[i][0])
			return
	if Input.is_action_just_pressed("back") or Input.is_action_just_pressed("map"):
		pick = (pick + 1) % MOVES.size()
		Sfx.ui("ui", -18.0, 1.5)
	elif Input.is_action_just_pressed("fwd"):
		pick = (pick + MOVES.size() - 1) % MOVES.size()
		Sfx.ui("ui", -18.0, 1.5)
	elif Input.is_action_just_pressed("interact"):
		choose(MOVES[pick][0])


## What the screen shows: [name, whether it can be done, whether it is picked].
func choices() -> Array:
	if stage != "play" or talking > 0.0 or busy or not next_line.is_empty():
		return []
	var out := []
	for i in MOVES.size():
		out.append(["%s" % MOVES[i][1], can(MOVES[i][0]), i == pick])
	return out


func can(what: String) -> bool:
	return smashed < 3 if what == "smash" else true


func choose(what: String) -> void:
	if stage != "play" or busy or talking > 0.0 or not can(what):
		return
	if what == "stop":
		g.tired = 1
		_answer("shut")
		go("out")
		return
	busy = true
	_apply(what)
	if Folks.ALL.has(what) and what != "wait":
		Game.say("NICK", Folks.ALL[what].pick_random(), 1.8, true)
	else:
		Game.subtitle.emit("", "You look at them. The rain does the rest" if what == "wait" else "", 1.8)
	await m.get_tree().create_timer(1.2, false, true).timeout
	busy = false
	if over or done or failed != "" or not is_instance_valid(who):
		return
	_react()


## What it does to them.
func _apply(what: String) -> void:
	turn += 1
	last = what
	var soft: bool = Folks.KINDS[g.kind].soft == what
	var hard: bool = Folks.KINDS[g.kind].hard == what
	match what:
		"talk":
			pressure += 0.02
			trust += 0.13
		"bluff":
			bluffed += 1
			if randf() < 0.80 - 0.17 * (bluffed - 1) + (0.15 if soft else 0.0): # the same trick wears thin
				pressure += 0.17
			else:
				pressure -= 0.08
				trust -= 0.10
				Game.subtitle.emit("", "They don't buy it", 1.6)
		"threaten":
			pressure += maxf(0.05, 0.23 - 0.06 * scared) # it's only frightening the first time
			scared += 1
			trust -= 0.09
		"wait":
			pressure += clampf(-over_nerve() * 0.35, 0.05, 0.14)
		"smash":
			pressure += 0.30
			trust -= 0.05
			smashed += 1
			Sfx.at(Sfx.rand("glass", 2), Warehouse.at(6.3, 24.3, Warehouse.HIGH + 0.8), -1.0)
			m.house.stuff.crack(smashed)
			p().cam.shake(0.3)
		"food":
			pressure -= 0.10
			trust += 0.24
			g.fed = 1.0
			g.mood = minf(1.0, float(g.mood) + 0.1)
	if soft:
		trust += 0.12
		pressure += 0.05
	if hard:
		trust -= 0.12
		pressure += 0.10 if what in ["threaten", "smash"] else -0.06
	trust = clampf(trust, 0.0, 1.0)
	pressure = maxf(0.0, pressure)
	g.trust = trust


func _react() -> void:
	var past := over_nerve()
	var kind_: Dictionary = Folks.KINDS[g.kind]
	if kind_.has("talker") and turn >= 2 and "leave" not in got: # he stops when he is paid to
		got.append("leave")
		Game.shout(who, kind_.scared, 3.0, Folks.first(g).to_upper())
		next_line = ["They talk for eleven minutes. You learn about a dog, two boats and a cousin"]
		talking = 2.0
		return
	if past < -0.16:
		_answer("quiet" if last == "wait" else "stall")
	elif past < 0.0:
		_answer("near")
	elif past < 0.24:
		_give(false)
	elif past < 0.42:
		g.mood = maxf(0.0, float(g.mood) - 0.15)
		_give(true) # says anything
	else:
		g.mood = maxf(0.0, float(g.mood) - 0.25)
		g.tired = 1
		_answer("faint", "%s has fainted. That's enough for one night" % Folks.first(g))
		who.human.pose.lean = Vector3(0.55, 0, 0.1)
		go("out")
		return
	if turn >= TURNS and stage == "play":
		g.tired = 1
		next_line.append(Folks.ALL.shut.pick_random())
		go("out")


## The next thing they have: money first, then what they know. scared: past the point where it means anything.
func _give(scared: bool) -> void:
	pressure -= 0.24
	if "cash" not in g.told:
		g.told.append("cash")
		if int(g.money) <= 0:
			_answer("broke")
			return
		cash += int(g.money)
		got.append("cash")
		var sum := int(g.money)
		g.money = 0
		_answer("give", "$%d in a shoe" % sum if sum < 100 else "$%d, folded small" % sum)
		Sfx.ui("ui", -8.0, 1.3)
		return
	if "secret" in g.told:
		_answer("scared" if scared else "shut", "" if scared else "There is nothing left to get")
		if not scared:
			go("out")
		return
	g.told.append("secret")
	var lie: bool = scared or (bool(g.liar) and trust < 0.45 and Folks.KINDS[g.kind].secrets.size() > 0)
	var tip := Tips.make(g, lie)
	if o.has("tip"): # the night knows what this one knows
		tip = o.tip
	else:
		Tips.pin(tip)
	got.append(tip.sort)
	Game.shout(who, Folks.KINDS[g.kind]["lie" if lie else "give"], 3.0, Folks.first(g).to_upper())
	talking = 2.0
	next_line = [tip.text]
	if lie: # there to be seen, by whoever looks
		next_line.append("%s %s" % [Folks.first(g), Folks.KINDS[g.kind].tell])


func _end() -> void:
	var me := p()
	me.locked_input = false
	me.cam.set_foot_shot(was_view)
	Save.keep()
	if story and "secret" in g.told:
		win(0, "")
	elif cash > 0:
		win(cash, "%s paid" % Folks.first(g))
	elif not got.is_empty():
		win(0, "Good for tonight, if somebody asks" if got.has("badge") else "It's on the planning wall")
	elif story: # another go, tonight still
		g.tired = 0
		start()
	else:
		win(0, "Nothing. Maybe tomorrow")


func quit() -> void:
	var me := p()
	if me:
		me.locked_input = false
	super()
