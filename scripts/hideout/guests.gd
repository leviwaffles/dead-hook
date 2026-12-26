class_name Guests extends Node
## Who is kept in the warehouse: which room, how they are, what they do all night, and what it brings down on the place.
## Kept in Save.house.guests. The people themselves only stand there while the player is near.
const CHAIR := 50                         # room numbers past the thirteen: the chair upstairs, and from FLOOR on the chairs downstairs
const FLOOR := 100
const CART := 200                         # and on the cart that rides the freight elevator
const ON_CART := 4
const PATROL := 0.45
const WARNING := 0.70
var h: Hideout
var live := {}                            # id -> Npc
var ways := {}                            # id -> {do, t, to}: what each of them is doing
var noise_cd := 8.0
var visit_cd := 160.0
var visitor: Npc
var asking := {}                          # who the visitor looks for
var patrol_cd := 20.0
var warned := false
var raid := 0.0                           # seconds since the police turned up, 0 when they haven't
var squad: Array = []
var upstairs := false                      # the police have opened the rooms in this raid
var ups: Array = [true, true]             # which floors are drawn
var lain: Array = []                       # left lying in the garage last time, and not there yet
var look_cd := 0.5


func _init(house: Hideout) -> void:
	h = house


func _ready() -> void:
	Game.mode_changed.connect(_caught)


## Taken away while they were in the building: they look behind the doors either way.
func _caught(mode: int) -> void:
	if mode == Game.Mode.BUSTED and raid > 0.0 and Net.me == null: # with others about it goes on
		raid = 0.0
		for n: Variant in squad:
			if is_instance_valid(n):
				n.keep = false
				n.led = false
		squad.clear()
		Game.world.city.side_door.shut()
		_free_all()


static func list() -> Array:
	return Hideout.data().guests


static func by_id(id: int) -> Dictionary:
	for g: Dictionary in list():
		if int(g.id) == id:
			return g
	return {}


static func free_room() -> int:
	for i in Hideout.rooms():
		if Hideout.guest_in(i).is_empty():
			return i
	return -1


static func free_chair() -> int:
	for i in Furnish.SPARE.size():
		if Hideout.guest_in(FLOOR + i).is_empty():
			return FLOOR + i
	return -1


## How much of what they do can be heard outside.
static func quiet() -> float:
	return pow(0.62, Hideout.fixed("walls"))


func _physics_process(dt: float) -> void:
	if not Game.playing():
		return
	if h.m.roaming():
		_lying(dt)
	if raid <= 0.0 and Game.world.city.side_door.held: # however the raid ended
		Game.world.city.side_door.shut()
	if not Hideout.owned():
		return
	if Net.me:
		_match()
	if h.near:
		for g: Dictionary in list():
			if not live.has(int(g.id)) or not is_instance_valid(live[int(g.id)]):
				_spawn(g)
	elif not live.is_empty() and Game.player_pos().distance_to(Warehouse.at(14, 13)) > 95.0:
		for id: int in live.keys():
			if is_instance_valid(live[id]):
				Game.world.crowd.npcs.erase(live[id])
				live[id].queue_free()
		live.clear()
		ways.clear()
	for id: int in live:
		var n: Variant = live[id]
		if is_instance_valid(n) and n.guest:
			_live(by_id(id), n, dt)
	if not h.m.roaming() or Net.guest():
		return
	_noise(dt)
	_visitors(dt)
	_police(dt)
	for g: Dictionary in list(): # half an hour until the plate is long forgotten
		g.fed = maxf(0.0, float(g.fed) - dt / 1500.0)


# ---------------------------------------------------------------- putting them somewhere

## On the network somebody else may have put one in a room, or taken one out.
func _match() -> void:
	for id: int in live.keys():
		var n: Variant = live[id]
		var g := by_id(id)
		if not is_instance_valid(n):
			live.erase(id)
		elif g.is_empty():
			live.erase(id)
			ways.erase(id)
			if n.guest:
				Game.world.crowd.npcs.erase(n)
				n.queue_free()
		elif not is_same(n.get_meta("file"), g):
			n.set_meta("file", g)
		if is_instance_valid(n) and not g.is_empty() and n.get_meta("room", int(g.room)) != int(g.room):
			_settle(n, g)


func _spawn(g: Dictionary) -> Npc:
	var look: Array = g.look.duplicate(true)
	(look[1] as Dictionary).erase("umbrella")
	var n := Game.world.crowd.spawn_at(look, "guest", seat_of(g))
	n.voice = g.voice
	n.set_meta("file", g)
	_settle(n, g)
	return n


static func seat_of(g: Dictionary) -> Vector3:
	var r := int(g.room)
	if r >= CART:
		var i := r - CART
		var y := Hideout.me.w.platform.position.y if Hideout.me else Warehouse.HIGH
		return Warehouse.at(Furnish.CART.x - 0.35 + 0.7 * (i % 2), Furnish.CART.y - 0.45 + 0.95 * (i / 2), y + 0.28)
	if r >= FLOOR:
		var c: Vector2 = Furnish.SPARE[clampi(r - FLOOR, 0, Furnish.SPARE.size() - 1)]
		return Warehouse.at(c.x, c.y, Warehouse.LOW)
	if r == CHAIR:
		return Warehouse.at(Furnish.CHAIR.x, Furnish.CHAIR.y, Warehouse.HIGH)
	return Warehouse.cell_mid(clampi(r, 0, 12))


## From here on the room decides what they do.
func _settle(n: Npc, g: Dictionary) -> void:
	n.guest = true
	n.set_meta("room", int(g.room))
	n.keep = true
	n.awake = false
	n.lies_in = null
	n.lies_at = ""
	n.hold(false)
	n.human.on_feet()
	n.human.position = Vector3.ZERO
	n.human.visible = true
	n.state = Npc.S.DRIVE
	n.car = null
	n.collision_layer = 0
	n.collision_mask = 0
	n.tied = int(g.room) >= CHAIR
	n.human.bind(n.tied)
	n.global_position = seat_of(g)
	n.reset_physics_interpolation()
	live[int(g.id)] = n
	ways[int(g.id)] = {"do": "", "t": 0.0, "to": n.global_position}
	if int(g.room) >= CHAIR:
		_sit(n, 0.0)


## In a chair, hands behind the back of it.
func _sit(n: Npc, yaw: float) -> void:
	var u := n.human
	n.facing = yaw
	n.rotation.y = yaw
	u.position = Vector3.ZERO
	u.play("sit", 0.6, 0.0)
	u.ap.advance(0.0)
	u.pose.sit = 1.0
	u.pose.lean = Vector3(-0.04, 0, 0)
	var hip := u.root.transform * (u.sk.transform * u.sk.get_bone_global_pose(u.sk.find_bone("Bip01 Pelvis")).origin) if u.sk.get_parent() == u.root else u.to_local(u.bone_pos("Pelvis"))
	u.position = Vector3(0, 0.55, 0.05) - hip
	for s: String in ["L", "R"]:
		var o := 1.0 if s == "R" else -1.0
		u.arm(s, Vector3(o * 0.09, 0.62, 0.30) - u.position, 1.0, {"fist": 0.5, "dir": Vector3(-o * 0.3, -1, 0.1), "palm": Vector3(0, 0, -1), "pole": Vector3(o * 0.8, 0.2, 0.9)})


func put(n: Npc, room: int, hush := false) -> void:
	var g := Folks.file(n)
	var p := Game.world.player
	if p.haul.who == n:
		p.haul.who = null
		p.haul.heave = -1.0
	g.room = room
	g.erase("lay")
	Hideout.data().out.erase(g)
	if by_id(int(g.id)).is_empty():
		list().append(g)
	if not g.get("inside", false):
		g.inside = true
		if not hush:
			Game.shout(n, Folks.say(g, "arrive"), 3.0)
		Regulars.gone(g)
	Hideout.data().missing = maxi(int(Hideout.data().missing), list().size())
	_settle(n, g)
	if not hush:
		Sfx.at(Sfx.rand("bodyfall", 3), n.global_position, -9.0, 1.1, 4.0)
	h.stuff.put("board")
	h._floors()
	Save.keep()


## Out of the room or off the chair, over the shoulder.
func fetch(g: Dictionary) -> void:
	var n: Variant = live.get(int(g.get("id", 0)))
	if not is_instance_valid(n):
		return
	n.guest = false
	n.human.position = Vector3.ZERO
	n.human.on_feet()
	n.human.free_arm("L")
	n.human.free_arm("R")
	n.keep = false
	n.tied = true
	n.human.bind(true)
	n.go_limp(randf_range(4.0, 9.0))
	g.room = -1 # on the way; still one of ours until let go
	live.erase(int(g.id))
	ways.erase(int(g.id))
	list().erase(g)
	Hideout.data().out.append(g)
	Game.world.player.haul.pick(n)
	h.stuff.put("board")
	h._floors()
	Save.keep()


static var gone: Array = []                 # who went free in the last few seconds, for one line in the corner
static var gone_at := -99999


## One line in the corner for everybody who goes free, whoever let them. Several at once share it.
static func tell_free(g: Dictionary, how: String, seen := "") -> void:
	if Time.get_ticks_msec() - gone_at > 5000:
		gone.clear()
	gone_at = Time.get_ticks_msec()
	gone.append([Folks.first(g), seen])
	if gone.size() == 1:
		Game.notice.emit((how if how != "" else "%s is free") % Folks.first(g) + (". They won't tell anybody" if seen == "" else ". They'll describe you: " + seen))
		return
	var talk := gone.filter(func(q: Array) -> bool: return q[1] != "")
	var end := ". They won't tell anybody" if talk.is_empty() else ". %d of them will describe you" % talk.size()
	Game.notice.emit("%s free%s" % [names_of(gone.map(func(q: Array) -> String: return q[0])) + " are", end])


static func names_of(who: Array) -> String:
	if who.size() == 1:
		return who[0]
	if who.size() <= 3:
		return ", ".join(who.slice(0, -1)) + " and " + str(who[-1])
	return "%s, %s and %d others" % [who[0], who[1], who.size() - 2]


## What somebody does once they are out. Far from here and treated well, they keep quiet.
static func let_go(g: Dictionary, at: Vector3, how := "") -> bool:
	var d := Hideout.data()
	list().erase(g)
	d.out.erase(g)
	var far := at.distance_to(Warehouse.at(14, 13)) > 380.0
	var quiet_ := 0.20 + (0.35 if far else 0.0) + float(g.mood) * 0.35 + (0.15 if float(g.fed) > 0.5 else -0.15) - (0.35 if g.kind in ["undercover", "costa"] else 0.0)
	Regulars.back(g, quiet_ > 0.5)
	var kept := randf() < quiet_
	if kept:
		tell_free(g, how)
	else:
		d.seen_in[g.wear] = minf(1.0, float(d.seen_in.get(g.wear, 0.0)) + 0.5)
		Save.known = minf(1.0, Save.known + 0.10)
		if int(g.nights) > 0 or bool(g.get("inside", false)):
			d.trouble = minf(1.0, float(d.trouble) + (0.06 if far else 0.16))
		tell_free(g, how, "%s%s" % [Closet.OUTFITS[g.wear].seen, ", and the garage" if not far else ""])
	Game.stats.freed = int(Game.stats.get("freed", 0)) + 1
	Save.keep()
	return kept


## Who lies where in the garage is written down, so they lie there again the next time. Also those who are only out cold.
func _lying(dt: float) -> void:
	for g: Dictionary in lain:
		_lay_down(g)
	lain.clear()
	if Net.guest():
		return
	look_cd -= dt
	if look_cd > 0.0:
		return
	look_cd = 0.5
	var out: Array = Hideout.data().out
	var changed := false
	for n: Variant in Game.world.crowd.npcs:
		if not is_instance_valid(n) or n.guest or n.state != Npc.S.DOWN or n.rising >= 0.0 or (n.role == "cop" and not n.tied):
			continue
		if not is_instance_valid(n.lies_in): # the car under them is gone
			n.lies_in = null
		var at: Vector3 = n.lying_at()
		var stays: bool = not n.lies_in is Vehicle and (not n.held or n.lies_in is Wagon) and n != Game.world.player.haul.who and Garage.holds(at)
		if not stays:
			if n.has_meta("file") and n.get_meta("file").has("lay"):
				var g: Dictionary = n.get_meta("file")
				g.erase("lay")
				if not n.tied:
					out.erase(g)
				changed = true
			continue
		if n.down_age < 1.5 and not n.held:
			continue
		var g := Folks.file(n)
		if g not in out:
			out.append(g)
		var on: int = n.lies_no if n.lies_in is Wagon else -1
		var was: Dictionary = g.get("lay", {})
		var rests: bool = on < 0 and n.human.still()
		if was.is_empty() or was.tied != n.tied or was.on != on or (on < 0 and (was.at as Vector3).distance_to(at) > 1.2) or (rests and (not was.has("as") or (was.at as Vector3).distance_to(at) > 0.04)):
			g.lay = {"at": at.snapped(Vector3.ONE * 0.01), "tied": n.tied, "on": on}
			if rests:
				g.lay["as"] = n.human.lying()
			changed = true
	if changed:
		Save.keep()


## The kept car somebody was in when the game was closed: [where it stands, which part of it, the place in there].
func _car_of(id: int) -> Array:
	for e: Dictionary in Save.garage + Save.yard:
		for q: Array in e.get("st", {}).get("folk", []):
			if int(q[0]) == id and not e.get("out", false):
				return [e.at, q[1], int(q[2])]
	return []


func _lay_down(g: Dictionary) -> void:
	var look: Array = g.look.duplicate(true)
	(look[1] as Dictionary).erase("umbrella")
	var at: Vector3 = g.lay.at
	var n := Game.world.crowd.spawn_at(look, "ped", Game.world.sleepers._floor(at + Vector3.UP * 0.3))
	n.voice = g.voice
	n.set_meta("file", g)
	n.tied = g.lay.tied
	n.human.bind(n.tied)
	n.go_limp(randf_range(4.0, 40.0))
	if g.lay.has("as"): # exactly as they lay, piles and all
		n.human.lie_as(g.lay["as"])
	if g.lay.has("in"):
		for v: Variant in Game.world.traffic.cars:
			if is_instance_valid(v) and (v.has_meta("slot") or v.has_meta("yard")) and v.global_position.distance_to(at) < 1.0:
				Game.world.player.haul._lay(n, {"node": v, "where": g.lay.in}, int(g.lay.no))
				break
		return
	if int(g.lay.on) >= 0 and Wagon.mine:
		Game.world.player.haul._lay(n, {"node": Wagon.mine, "where": "back"}, int(g.lay.on))


## Whoever was still tied up in a truck when the game was closed: the empty rooms first, then the chairs, then the floor by the shelves.
func bring_in() -> void:
	var keep: Array = []
	for g: Dictionary in Hideout.data().out.duplicate():
		if g.has("lay"):
			keep.append(g)
			lain.append(g)
			continue
		var car := _car_of(int(g.id))
		if not car.is_empty(): # in a car that stands here: they stay in it
			g.lay = {"at": car[0], "tied": true, "on": -1, "in": car[1], "no": car[2]}
			keep.append(g)
			lain.append(g)
			continue
		var room := free_room() if Hideout.owned() else -1
		if room < 0:
			room = free_chair() if Hideout.owned() else -1
		if room < 0 and Hideout.owned():
			g.lay = {"at": Warehouse.at(-2.6 - 0.85 * (keep.size() % 5), 9.6 + 1.9 * (keep.size() / 5 % 4), Warehouse.LOW), "tied": true, "on": -1}
			keep.append(g)
			lain.append(g)
			continue
		if room < 0:
			let_go(g, Vector3(9999, 0, 0))
			continue
		g.room = room
		g.inside = true
		list().append(g)
	Hideout.data().out = keep


func on_lift() -> Array:
	return live.values().filter(func(n: Variant) -> bool: return is_instance_valid(n) and int(n.get_meta("file").room) >= CART)


# ---------------------------------------------------------------- what the player can do with them

## True when it has the player's attention.
func run(p: Player, dt: float) -> bool:
	if h.m.crimes and h.m.crimes.active is CrimeShakedown:
		return true
	if h.m.tasks and h.m.tasks.crime is CrimeShakedown:
		return false
	var up := Warehouse.upstairs(p.global_position)
	var q := Warehouse.uv(p.global_position)
	if is_instance_valid(p.haul.who):
		return _place(p, up, q)
	if p.haul.thing:
		return false
	var best := {}
	var gap := 1.9
	for g: Dictionary in list():
		var n: Variant = live.get(int(g.id))
		if not is_instance_valid(n) or absf(n.global_position.y - p.global_position.y) > 1.0:
			continue
		var to: Vector3 = n.global_position - p.global_position
		to.y = 0.0
		if to.length() < gap and to.normalized().dot(p.forward()) > 0.55 and (int(g.room) >= CHAIR or Warehouse.cell(int(g.room)).grow(0.05).has_point(q)):
			gap = to.length()
			best = g
	if best.is_empty():
		return false
	var hungry := float(best.fed) < 0.6 and int(Hideout.data().food) > 0
	var chair := int(best.room) == CHAIR
	p.haul.shuts = true # the other key belongs to this now
	p.prompt = "Pick %s up. %s to %s" % [Folks.first(best), Controls.label("shove"), "talk" if chair else "feed them" if hungry else "give them back, or see how they are"]
	p.prompt_action = "interact"
	if Input.is_action_just_pressed("interact"):
		fetch(best)
	elif Input.is_action_just_pressed("shove"):
		if chair:
			shake(best)
		elif hungry:
			feed(best)
		else:
			person_page(best)
	return true


func _place(p: Player, up: bool, q: Vector2) -> bool:
	var n := p.haul.who
	if n == null or p.haul.lift < 1.0 or p.haul.heave >= 0.0:
		return false
	var room := -1
	var words := ""
	if up:
		for i in Hideout.rooms():
			if Warehouse.cell(i).grow(-0.1).has_point(q) and Hideout.guest_in(i).is_empty():
				room = i
				words = "Leave them in room %d" % (i + 1)
		if q.distance_to(Furnish.CHAIR) < 1.7 and Hideout.guest_in(CHAIR).is_empty():
			room = CHAIR
			words = "Sit them on the chair"
	else:
		var near_ := 1.3
		for i in Furnish.SPARE.size():
			if q.distance_to(Furnish.SPARE[i]) < near_ and Hideout.guest_in(FLOOR + i).is_empty():
				near_ = q.distance_to(Furnish.SPARE[i])
				room = FLOOR + i
				words = "Sit them on the chair. There is a free room upstairs" if free_room() >= 0 else "Sit them on the chair"
	if Hideout.fixed("lift") > 0 and room < 0 and Warehouse.LIFT.grow(0.5).has_point(q) and absf(h.w.platform.position.y - p.global_position.y) < 0.3:
		for i in ON_CART:
			if room < 0 and Hideout.guest_in(CART + i).is_empty():
				room = CART + i
				words = "Put them on the cart"
	if room < 0:
		return false
	p.prompt = words
	p.prompt_action = "interact"
	if Input.is_action_just_pressed("interact"):
		put(n, room)
		if room == CHAIR:
			shake(n.get_meta("file"))
	return true


func feed(g: Dictionary) -> void:
	var d := Hideout.data()
	d.food = maxi(0, int(d.food) - 1)
	g.fed = 1.0
	g.mood = minf(1.0, float(g.mood) + 0.12)
	Save.keep()
	var n: Variant = live.get(int(g.id))
	if is_instance_valid(n):
		Game.shout(n, Folks.ALL.food_in.pick_random(), 2.4)


func shake(g: Dictionary) -> void:
	if Joint.me and Joint.me.jobs.values().any(func(j: Dictionary) -> bool: return j.kind == "shakedown"):
		Game.notice.emit("Somebody is asking the questions already")
		return
	if h.m.crimes:
		h.m.crimes.begin("shakedown", {"guest": g})


## How they are, and every way to give them back.
func person_page(g: Dictionary) -> void:
	var rows := []
	if h.m.roaming():
		rows.append(["Give %s back" % Folks.first(g), null, true])
		if not Tips.met.is_empty() and int(Tips.met.g.id) == int(g.id):
			rows.append(["A man waits %s with $%d. Take %s there" % ["in the yard" if Tips.met.get("yard", false) else "by " + Crime.where(Tips.met.at), Tips.met.pay, Folks.first(g)], null])
			rows.append(["Call it off", func() -> void: Tips.call_off(); person_page(g)])
		elif Helper.takes(g):
			rows.append(["%s has them with him" % Helper.NAME, null])
			rows.append(["Never mind, put them back", func() -> void: Helper.me.stop(); board_page()])
		elif bool(g.paid):
			rows.append(["Their friends stopped answering", null])
		else:
			rows.append([("%s brings them down to your yard" % Helper.NAME if Helper.hired() else "Somebody picks them up in your yard") + ". $%d, and it's safe" % Tips.price(g, true), func() -> void:
				if Helper.hired():
					if Helper.busy():
						Helper.me.page()
						return
					Helper.me.order([g])
				else:
					Tips.arrange(g, true)
				person_page(g)])
			rows.append(["Take them across town. $%d, and it may be a trap" % Tips.price(g), func() -> void: Tips.arrange(g); person_page(g)])
		rows.append(["Send them home in a cab, blindfolded. You pay $%d, no work" % CAB, send_home.bind([g])])
	rows.append(["How they are", null, true])
	if float(g.fed) < 0.6 and int(Hideout.data().food) > 0:
		rows.append(["Feed them", func() -> void: feed(g); person_page(g)])
	rows += told_rows(g)
	rows.append(["All the rooms", board_page])
	var place := "In the garage" if int(g.room) < 0 else "Room %d" % (int(g.room) + 1) if int(g.room) < CHAIR else "On a chair" if int(g.room) < CART else "On the cart"
	Hideout.page(g.name, "%s. %s" % [place, _about(g)], rows)


const CAB := 40
## A cab at the yard door, a scarf over their eyes, and money for the driver to forget it. As good as letting them go far away. Somebody
## who is broke pays what they have.
func send_home(who: Array, more := false) -> void:
	Save.earn(-mini(CAB * who.size(), Save.cash), "A cab home")
	Sfx.at("phone_pick", Game.player_pos() + Vector3.UP, -4.0)
	var quiet_ := 0
	for g: Dictionary in who:
		var n := _body(g)
		if n:
			Game.world.crowd.npcs.erase(n)
			n.queue_free()
		live.erase(int(g.id))
		ways.erase(int(g.id))
		if not Tips.met.is_empty() and int(Tips.met.g.id) == int(g.id):
			Tips.call_off()
		if let_go(g, Warehouse.at(14, 13) + Vector3(900, 0, 0)):
			quiet_ += 1
	h.stuff.put("board")
	h._floors()
	Save.keep()
	var said: String = "Gone home. " + (("%s won't tell anybody" if quiet_ == 1 else "%s will describe you") % Folks.first(who[0]) if who.size() == 1 else "%d of %d won't tell anybody" % [quiet_, who.size()])
	if more:
		free_page(said)
	else:
		board_page(said)


static func _about(g: Dictionary) -> String:
	return "%s. %s" % [_first_big(str(Folks.KINDS[g.kind].about)), _first_big(Folks.mood_word(g))]


static func _first_big(t: String) -> String:
	return t.left(1).to_upper() + t.substr(1)


static func told_rows(g: Dictionary) -> Array:
	var rows := []
	rows.append(["Told so far: %s" % (", ".join(g.told) if not g.told.is_empty() else "nothing"), null])
	rows.append(["Still worth: %s" % Folks.worth_word(g), null])
	return rows


## Tied up somewhere in the building without a room: on the floor, on the wagon, in a car that stands in here.
func loose_ones() -> Array[Npc]:
	var out: Array[Npc] = []
	for n: Variant in Game.world.crowd.npcs:
		if is_instance_valid(n) and not n.guest and n.tied and n.state == Npc.S.DOWN and n.rising < 0.0 and n != Game.world.player.haul.who and Garage.holds(n.lying_at()):
			Folks.file(n)
			out.append(n)
	return out


func _body(g: Dictionary) -> Npc:
	var n: Variant = live.get(int(g.id))
	if is_instance_valid(n):
		return n
	for w: Npc in loose_ones():
		if int(w.get_meta("file").id) == int(g.id):
			return w
	for w: Variant in Game.world.crowd.npcs: # in a car that stands in the yard
		if is_instance_valid(w) and (w.lies_in is Vehicle or w.lies_in == null and w.state == Npc.S.DOWN and not w.held) and w.tied and w.has_meta("file") and int(w.get_meta("file").id) == int(g.id) and Garage.in_yard(w.lying_at()):
			return w
	return null


## Those without a room: off the chairs and the cart downstairs first, then whoever lies about.
func _roomless() -> Array:
	var who: Array = list().filter(func(g: Dictionary) -> bool: return int(g.room) >= FLOOR)
	who.append_array(loose_ones().map(func(n: Npc) -> Dictionary: return n.get_meta("file")))
	return who


func _empty_rooms() -> int:
	return range(Hideout.rooms()).filter(func(i: int) -> bool: return Hideout.guest_in(i).is_empty()).size()


func _worth(g: Dictionary) -> String:
	if bool(g.paid):
		return "nobody pays any more"
	return "$%s across town, $%s in your yard" % [Style.money(Tips.price(g)), Style.money(Tips.price(g, true))]


func board_page(news := "") -> void:
	var rows := []
	var roam := h.m.roaming()
	var loose := _roomless() if roam else []
	var all := list().filter(func(g: Dictionary) -> bool: return g not in loose) + loose
	var room := _empty_rooms()
	if not loose.is_empty():
		if room > 0:
			rows.append(["Hire %s and he puts them in rooms. He's by the small door" % Helper.NAME, null] if not Helper.hired() else ["%s is busy" % Helper.NAME, null] if Helper.busy() else ["%s puts %s in rooms" % [Helper.NAME, ("the one without a room" if loose.size() == 1 else "%d of the %d without a room" % [room, loose.size()] if loose.size() > room else "all %d without a room" % loose.size())], func() -> void: Helper.me.tidy(); board_page()])
		else:
			rows.append(["Every room is taken", null])
	if roam and not all.is_empty():
		if Helper.hired():
			rows.append(["Send %s down with some of them" % Helper.NAME, Helper.me.page])
		rows.append(["Let people go", free_page])
	if roam and Mutt.home():
		rows.append([Mutt.line(), null])
	for i in Hideout.rooms():
		var g := Hideout.guest_in(i)
		if not g.is_empty():
			rows.append(["%d   %s: %s" % [i + 1, g.name, _worth(g)], person_page.bind(g) if roam else null])
	for g: Dictionary in all:
		if int(g.room) >= CHAIR or int(g.room) < 0:
			rows.append(["%s   %s: %s" % ["Chair" if int(g.room) >= CHAIR and int(g.room) < CART else "Cart" if int(g.room) >= CART else "Garage", g.name, _worth(g)], person_page.bind(g) if roam else null])
	var sum := 0
	for g: Dictionary in all:
		sum += 0 if bool(g.paid) else Tips.price(g)
	var t := float(Hideout.data().trouble)
	Hideout.page("The rooms", "%s%s%s%s. %s" % [news + ". " if news != "" else "", "1 person" if all.size() == 1 else "%d people" % all.size(), ", worth up to $%s" % Style.money(sum) if sum > 0 else "", ". %d of %d rooms empty" % [room, Hideout.rooms()], "Nobody is looking at this place" if t < PATROL else "Patrol cars pass more often than they used to" if t < WARNING else "They are about to come in. Empty the rooms, or be gone"], rows)


## One press each, and the page stays open for the next one.
func free_page(news := "") -> void:
	var all := list() + loose_ones().map(func(n: Npc) -> Dictionary: return n.get_meta("file"))
	if all.is_empty():
		board_page(news)
		return
	var rows := []
	if all.size() > 1:
		rows.append(["All %d of them" % all.size(), send_home.bind(all.duplicate(), true)])
	for g: Dictionary in all:
		rows.append(["%s: %s" % [g.name, _worth(g)], send_home.bind([g], true)])
	rows.append(["Back to the rooms", board_page])
	Hideout.page("Let people go", "%sA cab takes them home, blindfolded, for $%d each. You give up the money their friends would pay" % [news + ". " if news != "" else "", CAB], rows)


# ---------------------------------------------------------------- what they do all night

func show_floors(ground: bool, upper: bool) -> void:
	ups = [ground, upper]


func _live(g: Dictionary, n: Npc, dt: float) -> void:
	if g.is_empty():
		return
	var room := int(g.room)
	n.visible = _in_sight(room)
	n.process_mode = Node.PROCESS_MODE_INHERIT if n.visible else Node.PROCESS_MODE_DISABLED
	if room >= CART:
		n.global_position = seat_of(g)
		return
	if room >= CHAIR:
		if n.visible and room >= FLOOR:
			n.human.pose.head_look = n.human.pose.head_look.lerp(Vector2(0.05, sin(Time.get_ticks_msec() * 0.0004 + room) * 0.6), dt)
		return
	var w: Dictionary = ways[int(g.id)]
	w.t -= dt
	var r := Warehouse.cell(room).grow(-0.75)
	if Net.me: # everybody draws the same from the same clock, so they do the same on every PC without a word about it
		var k := int(Net.common() / 14000.0)
		if w.get("k", -1) != k:
			w.k = k
			seed(hash([int(g.id), k]))
			_next(g, n, w, r)
			w.then = ""
			if w.do == "stand": # in one place on every PC, wherever he was before
				w.do = "pace"
				w.then = "stand"
				w.to = _spot(r, room)
			randomize()
	elif w.t <= 0.0:
		_next(g, n, w, r)
	if w.do != "pace":
		return
	var to: Vector3 = w.to - n.global_position
	to.y = 0.0
	if to.length() < 0.12:
		if w.get("then", "") != "": # there; now he does what he came for
			w.do = w.then
			w.then = ""
			return
		if Net.me:
			seed(hash([int(g.id), w.k, (w.to as Vector3).snappedf(0.1)]))
		w.to = _spot(r, room)
		if Net.me:
			randomize()
		return
	n.facing = lerp_angle(n.facing, atan2(-to.x, -to.z), 1.0 - exp(-dt * 6.0))
	n.rotation.y = n.facing
	n.global_position += to.limit_length(0.85 * dt)
	if n.visible:
		n._gait(0.85)


func _spot(r: Rect2, room: int) -> Vector3:
	var v := lerpf(r.position.y, r.end.y - 1.6, randf()) if room < 5 else lerpf(r.position.y + 1.6, r.end.y, randf()) # clear of the bed
	return Warehouse.at(lerpf(r.position.x + 0.45, r.end.x, randf()), v, Warehouse.HIGH)


func _next(g: Dictionary, n: Npc, w: Dictionary, r: Rect2) -> void:
	var room := int(g.room)
	var was: String = w.do
	var pick: Array = ["pace", "pace", "sleep", "stand", "stand", "knock"]
	if float(g.fed) < 0.3:
		pick = ["pace", "knock", "knock", "stand"]
	elif float(g.mood) < 0.25:
		pick = ["pace", "stand", "sleep"]
	w.do = pick.pick_random()
	w.t = randf_range(9.0, 20.0)
	if was == "sleep":
		n.human.on_feet()
		n.global_position = _spot(r, room)
	n.human.free_arm("L")
	n.human.free_arm("R")
	var door: Array = Warehouse.cell_door(room)
	var c: Vector2 = door[0]
	match w.do:
		"pace":
			w.to = _spot(r, room)
		"sleep":
			w.t = randf_range(30.0, 60.0)
			var q := Warehouse.cell(room)
			var v := q.end.y - 1.10 if room < 5 else q.position.y + 1.05
			n.global_position = Warehouse.at(q.position.x + 0.52, v, Warehouse.HIGH)
			n.rotation.y = PI
			n.human.lie(n, Limp.build(n.human.sk, Limp.sided(n.human.sk, Limp.flat(Vector3(0, 0.24 if Hideout.fixed("cots") == 0 else 0.57, 0.02), room % 3, false))))
		"knock":
			w.t = randf_range(3.0, 6.0)
			n.global_position = Warehouse.at(c.x + 0.1, c.y - float(door[1]) * 0.55, Warehouse.HIGH)
			n.facing = 0.0
			n.rotation.y = n.facing
			n.human.play("angry")
			_speak(g, n, true)
		_:
			n.human.play("look" if randf() < 0.5 else "idle")
			if randf() < 0.5:
				_speak(g, n, false)


func _speak(g: Dictionary, n: Npc, loud: bool) -> void:
	if loud:
		for i in 3:
			Sfx.at("block_%d" % (i % 3), n.global_position + Vector3.UP * 1.3, -8.0, 0.7, 4.0, i * 0.24)
	if n.dist_to_player() > 13.0 or absf(n.global_position.y - Game.player_pos().y) > 2.0 or noise_cd > 0.0:
		return
	noise_cd = randf_range(9.0, 16.0)
	Game.shout(n, Folks.say(g, "hungry") if float(g.fed) < 0.3 else Folks.say(g, "knock") if loud or randf() < 0.5 else Folks.say(g, "wall"), 2.6)


## Whoever sits behind a shut door need not be drawn.
func _in_sight(room: int) -> bool:
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return false
	if room >= FLOOR:
		return ups[0]
	if not ups[1]:
		return false
	var q := Warehouse.uv(cam.global_position)
	if room == CHAIR:
		return Warehouse.SHAKE.grow(0.2).has_point(q) or (h.w.doors.shake as WalkDoor).amount > 0.0
	if Warehouse.cell(room).grow(0.15).has_point(q) or (h.w.doors["cell%d" % room] as WalkDoor).amount > 0.0:
		return true
	return q.distance_to((Warehouse.cell_door(room)[0] as Vector2)) < 3.0 # through the bars


# ---------------------------------------------------------------- what it brings

func _noise(dt: float) -> void:
	noise_cd -= dt
	var d := Hideout.data()
	var loud := 0.0
	for g: Dictionary in list():
		loud += (2.4 if float(g.fed) < 0.3 else 0.8) * (0.3 if int(g.room) < 0 else 1.0)
	loud *= quiet()
	var crowd := maxf(0.0, list().size() - 2) * 0.5
	d.trouble = clampf(float(d.trouble) + dt * ((loud + crowd) / 13000.0 - (1.0 / 1800.0 if list().size() < 3 else 0.0)), 0.0, 1.0)


func _visitors(dt: float) -> void:
	if is_instance_valid(visitor):
		if visitor.state not in [Npc.S.WAIT, Npc.S.WALK] or not Homes.here(visitor.global_position, 80.0):
			visitor.keep = false
			visitor.role = "ped"
			visitor = null
			return
		var p := Game.world.player
		if visitor.get_meta("t") > 0.0:
			visitor.set_meta("t", visitor.get_meta("t") - dt)
			if visitor.get_meta("t") <= 0.0: # nobody spoke to them
				Hideout.data().trouble = minf(1.0, float(Hideout.data().trouble) + 0.08)
				Game.notice.emit("Whoever was at the door has gone to find a policeman")
				_send_off()
				return
		if p.car == null and visitor.dist_to_player() < 2.4 and p.haul.who == null and p.can_act():
			p.prompt = "Say you haven't seen them"
			p.prompt_action = "interact"
			if Input.is_action_just_pressed("interact"):
				if randf() < 0.7 - float(Hideout.data().seen_in.get(Hideout.data().wear, 0.0)) * 0.4:
					Game.notice.emit("They believed you. Or they were tired")
				else:
					Hideout.data().trouble = minf(1.0, float(Hideout.data().trouble) + 0.05)
					Game.notice.emit("They didn't believe you")
				_send_off()
		return
	visit_cd -= dt
	if visit_cd > 0.0 or list().is_empty() or not h.m.roaming() or Game.wanted > 0:
		return
	visit_cd = randf_range(170.0, 300.0)
	if not Homes.here(Garage.DOOR):
		return
	asking = list().pick_random()
	visitor = Game.world.crowd.spawn_at(Crowd.LOOKS.pick_random(), "mate", Vector3(Garage.SIDE + 1.1, 0.05, -5.6))
	visitor.keep = true
	visitor.state = Npc.S.WAIT
	visitor.timer = 1e9
	visitor.set_meta("t", 45.0)
	visitor.facing = PI
	visitor.rotation.y = PI
	Sfx.at("block_1", Vector3(Garage.SIDE, 1.4, -3.9), 0.0, 0.7, 9.0)
	Game.shout(visitor, (Folks.ALL.asking.pick_random() as String) % Folks.first(asking), 3.4)
	Game.notice.emit("Somebody is knocking at the garage door")


func _send_off() -> void:
	visitor.keep = false
	visitor.role = "ped"
	visitor.state = Npc.S.WALK
	Game.world.crowd.nearest_goal(visitor)
	visitor = null


func _police(dt: float) -> void:
	var d := Hideout.data()
	if raid > 0.0:
		_raid(dt)
		return
	var t := float(d.trouble)
	if t < WARNING - 0.1:
		warned = false
	elif t >= WARNING and not warned:
		warned = true
		Game.notice.emit("They are watching the garage. Let some people go, or the police will come in")
	if list().is_empty() or not h.m.roaming():
		return
	patrol_cd -= dt
	if t > PATROL and patrol_cd <= 0.0 and Game.wanted == 0 and h.seen():
		patrol_cd = 90.0
		var u := Game.world.police.spawn_unit(55.0, "marked")
		if u:
			(u.ai as PoliceDriver).curious = 24.0
			u.police_lights = false
			Game.notice.emit("A patrol car is passing the yard, slowly")
	if t >= 1.0:
		start_raid()


## In at the side door, through the hall to the stairs, and up. Then two go round to the rooms, and two through the hall to the office.
const WAY_IN := [Vector2(16.0, 2.0), Vector2(12.0, 2.9), Vector2(3.4, 2.65), Vector2(1.1, 2.9), Vector2(1.1, 5.0), Vector2(1.1, 12.4)]
const WAY_ON := [[Vector2(1.1, 19.0), Vector2(9.0, 19.0), Vector2(19.0, 19.0)], [Vector2(6.9, 11.7), Vector2(6.9, 8.6), Vector2(6.2, 7.4)]]
var cars_out: Array[Vehicle] = []


## Four of them at the yard door, and two cars across the yard with their lights going.
func _gather() -> void:
	for i in 4:
		var n := Game.world.crowd.spawn_at(Crowd.COP, "cop", Vector3(Garage.SIDE + (i % 2) * 0.8 - 0.4, 0.08, -4.75 - i * 0.62))
		n.keep = true
		n.state = Npc.S.WAIT
		n.timer = 1e9
		n.facing = PI
		n.rotation.y = PI
		n.pace = 3.6
		squad.append(n)
	for q: Array in RAID_CARS:
		if Game.world.traffic.cars.any(func(o: Variant) -> bool: return is_instance_valid(o) and o.global_position.distance_to(q[0]) < 5.0):
			continue
		var v := Game.world.police.make_unit("marked", Transform3D(Basis(Vector3.UP, q[1]), q[0]))
		v.keep = true
		v.police_lights = true
		v.lights_on = true
		v.locked = true
		v.hold()
		cars_out.append(v)


const RAID_CARS := [[Vector3(17.0, 0.05, -36.2), PI * 0.5 + 0.25], [Vector3(27.0, 0.05, -36.0), PI * 0.5 - 0.2]]


## Whoever is in front throws himself at the door.
func _ram() -> void:
	if squad.is_empty() or not is_instance_valid(squad[0]) or squad[0].state != Npc.S.WAIT:
		return
	var body: Node3D = squad[0].human
	var t := body.create_tween()
	t.tween_property(body, "position:z", 0.16, 0.18).set_ease(Tween.EASE_OUT)
	t.tween_property(body, "position:z", -0.34, 0.09).set_ease(Tween.EASE_IN)
	t.tween_property(body, "position:z", 0.0, 0.45)


## They come in at the bottom. There is as much time as the locks give.
func start_raid() -> void:
	raid = 0.001
	locked_for = -1.0
	dim = 0.0
	Antenna.about("raid")
	upstairs = false
	squad.clear()
	if not (Warehouse.inside(Game.player_pos()) or Garage.inside(Game.player_pos())):
		if Law.me == null:
			Game.notice.emit("The police went through the garage. The rooms are empty" if Game.player_pos().distance_to(Warehouse.at(14, 13)) > 90.0 else "The police are going into the garage")
	else:
		Game.say("RADIO", "Units at the tow yard on Mercer. Going in.", 3.4)
		Game.notice.emit("A raid. They are at the yard door. Get out over the roof, or watch them on the cameras in the office")
	if h.seen():
		_gather()
	if Law.me:
		Law.me.raid("start", 16.0 + 11.0 * Hideout.fixed("locks") + (Blackout.LOCK_TIME if Blackout.is_on() else 0.0))
	for i in 3:
		Sfx.at("siren_wail", Vector3(18, 1, -27), -2.0, 0.95, 18.0, i * 1.7)


var locked_for := -1.0                     # what the switch adds at the door, once it has been pulled in time
var dim := 0.0                             # how long they have been feeling their way in the dark
func _raid(dt: float) -> void:
	var before := raid
	if not squad.any(func(n: Variant) -> bool: return is_instance_valid(n) and Floods.holds(n)): # nobody finds a door with the light in his eyes
		raid += dt
	if locked_for < 0.0 and Blackout.is_on() and raid < 16.0 + 11.0 * Hideout.fixed("locks"): # shut in time: it takes them longer
		locked_for = Blackout.LOCK_TIME
	var in_ := 16.0 + 11.0 * Hideout.fixed("locks") + maxf(0.0, locked_for)
	if raid - dt >= in_ - 0.001 and Blackout.dark():
		dim += dt
	var more := minf(dim, Blackout.DARK_TIME * 2.0)
	if int(before / 1.6) != int(raid / 1.6) and raid < in_:
		Sfx.at("crash_%d" % (randi() % 4), Vector3(Garage.SIDE, 1.2, -3.9), -7.0, 0.6, 8.0)
		_ram()
	if before < in_ and raid >= in_:
		Game.world.city.side_door.swing(1.0)
		Game.world.city.side_door.held = true
		if Law.me:
			Law.me.raid("in", 0.0)
		if h.seen():
			if squad.is_empty():
				_gather()
			var over_ := 2 if randf() < 0.75 else 0
			if over_ > 0 and not Bridges.raid_way().is_empty():
				Game.notice.emit("Two of them are coming over the roofs")
			for i in squad.size(): # in, one behind the other
				var n: Variant = squad[i]
				if is_instance_valid(n) and n.state == Npc.S.WAIT:
					n.global_position = Vector3(Garage.SIDE + (i % 2) * 0.6 - 0.3, 0.08, -2.9 + i * 0.7)
					n.reset_physics_interpolation()
					n.set_meta("way", WAY_IN + WAY_ON[i % 2])
					n.set_meta("late", i * 0.45)
					n.led = true
					if i >= 2 and i - 2 < over_ and not Bridges.raid_way().is_empty(): # somebody left a bridge out
						_over_the_roof(n, i - 2)
			if Warehouse.inside(Game.player_pos()) or Garage.inside(Game.player_pos()):
				Game.set_wanted(maxi(2, Game.wanted))
	for n: Variant in squad:
		if is_instance_valid(n) and n.led and n.state == Npc.S.WAIT and not n.ghost:
			_storm(n, dt)
	if not upstairs and not squad.is_empty() and not squad.any(_stands): # all four of them on the floor: nobody is left to open the rooms
		Hideout.data().trouble = minf(float(Hideout.data().trouble), 0.5)
		Game.notice.emit("That was all of them. Everybody stays where they are" if not list().is_empty() else "That was all of them")
		_leave()
		Save.keep()
		return
	if not upstairs and raid > in_ + 14.0 + more * 0.5 and (raid > in_ + 60.0 + more or not _all_busy()):
		upstairs = true
		_free_all()
	if upstairs and (raid > in_ + 40.0 + more or squad.is_empty()):
		_leave()


## From the house next door, over the bridge, in at the roof door and down the stairs.
func _over_the_roof(n: Npc, i: int) -> void:
	var out: Array = Bridges.raid_way()
	n.global_position = (out[0] as Vector3) + Vector3(0, 0.05, i * 0.8)
	n.floor_y = n.global_position.y
	n.reset_physics_interpolation()
	n.set_meta("way", out.slice(1).map(func(q: Vector3) -> Vector2: return Warehouse.uv(q)) + ROOF_IN + ROOF_ON[i])
	n.set_meta("late", 1.0 + i * 0.9)


## In at the roof door and down, past the bag, to where the other way through the rooms begins.
const ROOF_IN := [Vector2(26.9, 9.0), Vector2(26.9, 7.1), Vector2(26.2, 7.1), Vector2(20.9, 7.1), Vector2(20.9, 9.0), Vector2(20.4, 11.4)]
const ROOF_ON := [[Vector2(26.8, 11.7), Vector2(26.8, 16.0), Vector2(26.6, 19.0), Vector2(19.0, 19.0), Vector2(9.0, 19.0)], [Vector2(13.6, 11.7), Vector2(6.9, 11.7), Vector2(6.9, 8.6), Vector2(6.2, 7.4)]]


func _stands(n: Variant) -> bool:
	return is_instance_valid(n) and n.state != Npc.S.DOWN and not n.tied and not n.guest


## Those still standing have their hands full with the player, so nobody gets to the rooms.
func _all_busy() -> bool:
	return h.seen() and not squad.is_empty() and squad.all(func(n: Variant) -> bool: return not _stands(n) or (n.state in [Npc.S.PURSUE, Npc.S.FIGHT] and ((Game.wanted > 0 and n.dist_to_player() < 25.0) or n.ghost)))


## The raid is over, however it went.
func _leave() -> void:
	raid = 0.0
	for n: Variant in squad:
		if is_instance_valid(n):
			n.keep = false
			n.led = false
			if n.state == Npc.S.DOWN: # left behind, for Danny to see to
				n.mine = true
			if n.state == Npc.S.WAIT and _stands(n):
				Game.world.crowd.npcs.erase(n)
				n.queue_free()
	squad.clear()
	for v: Variant in cars_out: # off again, once nobody looks
		if is_instance_valid(v):
			v.keep = false
			v.police_lights = false
	cars_out.clear()
	Game.world.city.side_door.shut()


## Up the stairs, one after the other; whoever sees the player goes for them.
func _storm(n: Npc, dt: float) -> void:
	var way: Array = n.get_meta("way")
	var late := float(n.get_meta("late", 0.0))
	if late > 0.0:
		n.set_meta("late", late - dt)
		n.human.play("idle")
		return
	if Floods.holds(n):
		return
	if Law.me and Law.me.storm(n):
		return
	var gap := n.global_position.distance_to(Game.player_pos())
	if gap < (9.0 if not Blackout.in_dark(n.global_position) or Game.world.player.torch and Game.world.player.torch.visible else 4.0) and absf(n.global_position.y - Game.player_pos().y) < 1.0 and Game.wanted > 0 and (gap < 2.0 or Game.world.police._open(n.global_position, Game.player_pos())):
		n.led = false
		n.state = Npc.S.PURSUE
		return
	if way.is_empty():
		n.human.play("look")
		return
	Helper.doors(n, Warehouse.at(way[0].x, way[0].y, n.global_position.y))
	if n.march(Warehouse.at(way[0].x, way[0].y), dt, Blackout.PACE if Blackout.in_dark(n.global_position) else n.pace):
		way.pop_front()


func _free_all() -> void:
	var n := list().size()
	var who_ := names_of(list().map(func(g: Dictionary) -> String: return Folks.first(g))) if n > 0 else ""
	for g: Dictionary in list().duplicate():
		Regulars.back(g, false)
		var who: Variant = live.get(int(g.id))
		if is_instance_valid(who):
			Game.world.crowd.npcs.erase(who)
			who.queue_free()
	list().clear()
	live.clear()
	ways.clear()
	Hideout.data().trouble = 0.15
	Save.known = minf(1.0, Save.known + 0.25)
	Game.stats.raids = int(Game.stats.get("raids", 0)) + 1
	h.stuff.put("board")
	h._floors()
	Save.keep()
	if n > 0:
		Game.notice.emit("The police freed %s. Everything else is still here" % who_)


## Another night in here: they get hungrier, and a bit more used to it.
func next_night() -> void:
	for g: Dictionary in list():
		g.nights = int(g.nights) + 1
		g.tired = 0
		g.fed = maxf(0.0, float(g.fed) - 0.45)
		g.mood = clampf(float(g.mood) + (0.05 if float(g.fed) > 0.4 else -0.15), 0.0, 1.0)
	Hideout.data().trouble = clampf(float(Hideout.data().trouble) + list().size() * 0.018 * (0.5 + quiet() * 0.5) - (0.12 if list().size() < 3 else 0.0), 0.0, 1.0)
	Save.keep()


## Who has to be moved before the player can sleep.
static func waiting() -> Dictionary:
	for g: Dictionary in list():
		if int(g.room) >= CHAIR:
			return g
	return {}
