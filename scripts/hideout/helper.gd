class_name Helper extends Node
## Danny, once he works here: he stands inside the small door of the garage. Told who goes back, he brings them all down to the yard, one behind the
## other, and takes the money from the man who waits there. With nobody near to see it, it takes as long and simply happens.
const NAME := "Danny"
const LOOK := ["denim", {}]
const POST := Vector3(26.0, 0.05, -2.3)    # where he waits, inside
const AWAY := 45.0                         # seconds for all of it when nobody is there
const DOOR := [Vector3(Garage.SIDE, 0, -2.7), Vector3(Garage.SIDE, 0, -5.4)]
const GAP := 1.15                          # from one to the next
static var me: Helper
static var picked := {}                    # id -> true: chosen on his page, not sent yet
var h: Hideout
var man: Npc
var buyer: Npc
var rooms := {}                            # id -> room, when he puts people in rooms; empty when they go to the yard
var going: Array = []                      # the files of everybody on this trip
var line: Array = []                       # those of them on their feet: {n, g, way}
var stage := ""                            # "", up, down, home
var t := 0.0
var way: Array = []
var side: Sidekick                         # when he is out with the player
var work: Work                             # what he does the rest of the time
var aloft: Aloft                           # and when he is on the roof


func _init(house: Hideout) -> void:
	h = house
	me = self
	picked = {}
	side = Sidekick.new(self)
	add_child(side)
	work = Work.new(self)
	add_child(work)
	aloft = Aloft.new(self)
	add_child(aloft)


func _exit_tree() -> void:
	if me == self:
		me = null


static func hired() -> bool:
	return Hideout.owned() and Hideout.fixed("hand") > 0


## Out with one of the others.
static func away() -> String:
	return Lobby.me.name_of(Homes.me.lent_to) if Homes.me and Homes.me.lent_to not in [0, Net.me.id] else ""


static func busy() -> bool:
	return me != null and not me.going.is_empty()


static func takes(g: Dictionary) -> bool:
	return me != null and me.going.any(func(q: Dictionary) -> bool: return int(q.id) == int(g.id))


## What the corner of the screen says about people on their way back: a line for him, and one for whoever the player drives out.
static func status() -> Array:
	var out := []
	if busy() and not me.rooms.is_empty():
		out.append("%s is putting %s in %s" % [NAME, Folks.first(me.going[0]) if me.going.size() == 1 else "%d people" % me.going.size(), "a room" if me.going.size() == 1 else "rooms"])
	elif busy():
		var sum := 0
		for g: Dictionary in me.going:
			sum += Tips.price(g, true)
		out.append("%s is bringing %s down   $%s" % [NAME, Folks.first(me.going[0]) if me.going.size() == 1 else "%d people" % me.going.size(), Style.money(sum)])
	if me and me.work.status() != "":
		out.append(me.work.status())
	if Tips.met.has("g"):
		out.append("Returning %s   $%s %s" % [Folks.first(Tips.met.g), Style.money(int(Tips.met.pay)), "in your yard" if Tips.met.get("yard", false) else "across town"])
	return out


# ---------------------------------------------------------------- talking to him

## True when it has the player's attention.
func run(p: Player) -> bool:
	if side.out and (p.prompt != "" or not side.job.is_empty()):
		return false
	if _mark_at(p):
		return true
	if stage == "nap" or stage == "roof" and Lookout.asleep() or not is_instance_valid(man) or man.state != Npc.S.WAIT or stage not in ["", "roof"] or p.haul.who or p.haul.thing:
		return false
	var to := man.global_position - p.global_position
	to.y = 0.0
	if to.length() > 2.2 or to.normalized().dot(p.forward()) < 0.5 or absf(man.global_position.y - p.global_position.y) > 1.0:
		return false
	p.prompt = "Talk to %s" % NAME if hired() else "Hire %s, $%s" % [NAME, Style.money(Hideout.fix_cost("hand"))]
	p.prompt_action = "interact"
	if Input.is_action_just_pressed("interact"):
		if hired():
			page()
		elif Save.cash >= Hideout.fix_cost("hand"):
			if h.improve("hand"):
				Game.shout(man, "Okay. Who goes home first?", 2.6)
		else:
			Game.notice.emit("You need $%s to hire %s" % [Style.money(Hideout.fix_cost("hand")), NAME])
	return true


## In front of a car that stands in here: whether he may ever take it apart.
func _mark_at(p: Player) -> bool:
	if not hired() or p.prompt != "" or p.car or p.haul.who or p.haul.thing or not p.can_act() or h.m.crimes.active is CrimeChop:
		return false
	for v: Vehicle in Work.cars():
		if v.global_position.distance_squared_to(p.global_position) > 36.0 or not Haul.same_floor(v.global_position, p.global_position) or v.driver:
			continue
		var l := v.to_local(p.global_position)
		if absf(l.x) < 0.9 and l.z < -float(v.d.length) * 0.5 + 0.1 and l.z > -float(v.d.length) * 0.5 - 1.1 and (v.global_position - p.global_position).normalized().dot(p.forward()) > 0.7:
			p.prompt = "Marked keep. Let %s take it apart again" % NAME if Work.kept(v) else "Mark it keep, so %s never takes it apart" % NAME
			p.prompt_action = "shove"
			if Input.is_action_just_pressed("shove"):
				Work.mark(v, not Work.kept(v))
				Sfx.ui("ui", -8.0, 1.3)
			return true
	return false


## Everybody he could bring down, with what the yard pays and what a drive pays. A press picks one or lets them stay.
func page(at := "") -> void:
	var rows := []
	if away() != "":
		rows.append(["He is out with %s" % away(), null])
		rows.append_array(work.rows())
		Hideout.page(NAME, "He'll do the rest when he is back", rows)
		return
	if busy():
		rows.append([("To the rooms: %s" if not rooms.is_empty() else "Bringing down: %s") % ", ".join(going.map(func(g: Dictionary) -> String: return g.name)), null])
		rows.append(["Never mind", func() -> void: stop(); page()])
		rows.append_array(work.rows())
		Hideout.page(NAME, "He's on it. Wait until he's back to send the next ones", rows)
		return
	if side.out:
		rows.append(["Go back to the garage", func() -> void: side.home(); Game.set_mode(Game.Mode.PLAY)])
		if not h.near:
			Hideout.page(NAME, "He rides with you, ties up whoever you knock out and puts them in the car", rows)
			return
	else:
		if not Lookout.row().is_empty():
			rows.append(Lookout.row())
		rows.append(["Come with me. You tie them up and load them", func() -> void: side.start(); Game.set_mode(Game.Mode.PLAY)])
	if Mutt.home():
		rows.append([Mutt.line(), null])
	var all := can_go()
	var sum := 0
	var n := 0
	for g: Dictionary in all:
		if picked.has(int(g.id)):
			sum += Tips.price(g, true)
			n += 1
	if all.is_empty():
		rows.append(["There is nobody to give back", null])
	else:
		var loose := h.guests._roomless().size()
		var free := h.guests._empty_rooms()
		if loose > 0 and free > 0:
			rows.append(["Put %s in a room" % Folks.first(h.guests._roomless()[0]) if loose == 1 else "Put %s without a room in rooms" % ("%d of the %d" % [free, loose] if loose > free else "all %d" % loose), func() -> void: tidy(); page()])
		rows.append(["Bring down %s for $%s" % ["1 person" if n == 1 else "%d people" % n, Style.money(sum)], send] if n > 0 else ["Pick who goes, then send him", null])
		rows.append(["Pick everybody" if n < all.size() else "Pick nobody", _pick_all.bind(n < all.size())])
		for g: Dictionary in all:
			rows.append(["%s   %s: $%s in the yard, $%s if you drive" % ["[ X ]" if picked.has(int(g.id)) else "[    ]", g.name, Style.money(Tips.price(g, true)), Style.money(Tips.price(g))], _pick.bind(g)])
		rows.append(["Drive somebody out yourself", drive_page])
	rows.append_array(work.rows())
	Hideout.page(NAME, "Who goes back? He brings them to the yard, and that's safe. Driving them across town pays more, but it may be a trap", rows, at)


func can_go() -> Array:
	return (Guests.list() + h.guests.loose_ones().map(func(n: Npc) -> Dictionary: return n.get_meta("file"))).filter(func(g: Dictionary) -> bool: return not bool(g.paid) and not (Tips.met.has("g") and int(Tips.met.g.id) == int(g.id)))


func _pick(g: Dictionary) -> void:
	if not picked.erase(int(g.id)):
		picked[int(g.id)] = true
	page(g.name)


func _pick_all(on: bool) -> void:
	picked.clear()
	if on:
		for g: Dictionary in can_go():
			picked[int(g.id)] = true
	page()


func drive_page() -> void:
	var rows := []
	if Tips.met.has("g"):
		rows.append(["%s is expected %s, for $%s" % [Tips.met.g.name, "in the yard" if Tips.met.get("yard", false) else "by " + Crime.where(Tips.met.at), Style.money(int(Tips.met.pay))], null])
		rows.append(["Call that off", func() -> void: Tips.call_off(); drive_page()])
	else:
		for g: Dictionary in can_go():
			rows.append(["%s: $%s" % [g.name, Style.money(Tips.price(g))], func() -> void: Tips.arrange(g); drive_page()])
	rows.append(["Back to %s" % NAME, page])
	Hideout.page("Drive somebody out", "Carry them to a car and follow the arrows. One at a time", rows)


func send() -> void:
	order(can_go().filter(func(g: Dictionary) -> bool: return picked.has(int(g.id))))
	picked.clear()
	page()


func order(who: Array) -> void:
	if Homes.ask("order", [who.map(func(g: Dictionary) -> int: return int(g.id))]):
		return
	if busy() or who.is_empty():
		return
	side.home()
	going = who.duplicate()
	rooms = {}
	t = 0.0
	if is_instance_valid(man) and man.state == Npc.S.WAIT:
		Game.shout(man, "I'll get them.", 2.0)


## Whoever lies about or sits on a chair downstairs goes into an empty room, as far as there are any.
func tidy() -> void:
	if Homes.ask("tidy"):
		return
	if busy():
		return
	var free := range(Hideout.rooms()).filter(func(i: int) -> bool: return Hideout.guest_in(i).is_empty())
	var who := h.guests._roomless().slice(0, free.size())
	order(who)
	for i in who.size():
		rooms[int(who[i].id)] = free[i]


## The deal is off: those on their feet go into a room again.
func stop() -> void:
	if Homes.ask("stop"):
		return
	going.clear()
	_put_back()
	_send_buyer_off()
	if is_instance_valid(man) and stage != "":
		_home()


# ---------------------------------------------------------------- every tick

func _physics_process(dt: float) -> void:
	if not Game.playing() or not Hideout.owned() or not h.m.roaming():
		return
	if side.out:
		side.tick(dt)
		return
	if Net.guest() or (Homes.me and Homes.me.lent_to != 0): # the host has him, or somebody took him along
		return
	if not h.seen():
		_nobody_sees(dt)
		return
	if work.gone or not work.drive.is_empty(): # on the road, or on the way through the yard
		if work.gone and (busy() or h.guests.raid > 0.0 or side.out):
			work.pause()
		else:
			work.tick(dt)
			return
	if stage == "away": # the player is back before it was over
		stage = ""
		t = 0.0
	if not is_instance_valid(man):
		man = Game.world.crowd.spawn_at(LOOK.duplicate(true), "mate", POST)
		man.him = true
		man.keep = true
		man.led = true
		man.state = Npc.S.WAIT
		man.timer = 1e9
		_stand_there()
		work.place(man)
	if man.state != Npc.S.WAIT: # somebody hit him
		if busy():
			Game.notice.emit("%s is in no shape to bring anybody down" % NAME)
			going.clear()
			_put_back()
			_send_buyer_off()
		stage = ""
		if man.state == Npc.S.DOWN:
			man.keep = false
			if man.dist_to_player() > 40.0:
				Game.world.crowd.npcs.erase(man)
				man.queue_free()
		return
	if busy() and rooms.is_empty():
		_buyer()
	if stage in ["", "home"] and not busy():
		_look_round()
	match stage:
		"fight":
			_fight(dt)
		"":
			if busy():
				work.pause()
				t += dt
				if Vector2(man.global_position.x - POST.x, man.global_position.z - POST.z).length() > 1.5: # from his work
					_home()
				elif t > 1.5:
					_set_off()
			elif h.guests.raid > 0.0 or Blackout.is_on(): # not now
				work.pause()
				if Vector2(man.global_position.x - POST.x, man.global_position.z - POST.z).length() > 1.5:
					_home()
				else:
					man.human.play("idle")
			elif aloft.wanted() == "watch":
				aloft.start("watch")
			elif work.tick(dt):
				aloft.bored = 0.0
			elif aloft.wanted(dt) != "":
				aloft.start(aloft.wanted())
			else:
				if Vector2(man.global_position.x - POST.x, man.global_position.z - POST.z).length() > 1.5:
					_home()
				else:
					man.human.play("idle")
		"roof":
			aloft.tick(dt)
		"up":
			going = going.filter(func(g: Dictionary) -> bool: return h.guests._body(g) != null) # the player may take one along himself
			if going.is_empty():
				_home()
			elif _walk(man, way, 3.3, dt):
				_take()
		"down":
			_bring(dt)
		"home":
			if _walk(man, way, 1.9, dt):
				stage = ""
				t = 0.0
				_stand_there()


# ---------------------------------------------------------------- a fight at the garage

var foe: Npc                                # who he is on the way to tie up
var knot := 0.0
var look := 0.0


## Whoever the player puts down in the yard, the hall or upstairs, and who isn't tied yet. Raiders count however they fell.
func _down_here() -> Npc:
	var best: Npc = null
	var near := 1e9
	for n: Variant in Game.world.crowd.npcs:
		if not is_instance_valid(n) or n == man or n.state != Npc.S.DOWN or n.tied or n.guest or n.pinned or n.held or n.lies_in or n.rising >= 0.0 or n.down_age < 1.0 or n.has_meta("left") or not (n.mine or n in h.guests.squad) or Sidekick.is_him(n) or Game.world.player.grab.who == n:
			continue
		var at: Vector3 = n.lying_at()
		if not Garage.holds(at) and not Garage.in_yard(at, 1.5):
			continue
		var gap := _long(man.global_position, _way_to(at))
		if gap < near:
			near = gap
			best = n
	return best


## Whoever lies tied up in the yard doesn't stay out there: into an empty room, or onto the floor of the hall when there is none.
var lain := {}                             # npc instance -> how long he has been lying there
func _clear_yard(dt: float) -> void:
	var p := Game.world.player
	var now := {}
	var who: Array = []
	if Game.wanted == 0 and h.guests.raid <= 0.0:
		for n: Variant in Game.world.crowd.npcs:
			if not is_instance_valid(n) or not n.tied or n.state != Npc.S.DOWN or n.guest or n.held or n.lies_in or n.led or n.rising >= 0.0 or n.has_meta("left") or p.haul.who == n or p.grab.who == n:
				continue
			var at: Vector3 = n.lying_at()
			if at.y > 2.0 or not Garage.in_yard(at, 1.5) or Garage.holds(at):
				continue
			var k: int = n.get_instance_id()
			now[k] = float(lain.get(k, 0.0)) + dt
			if now[k] < (4.0 if p.where().distance_to(at) > 3.0 else 12.0): # the player may want to carry them off himself
				continue
			if n.ghost: # worked out on somebody else's PC
				Net.me.share.want(n, "yard")
				continue
			Folks.file(n)
			who.append(n.get_meta("file"))
	lain = now
	if who.is_empty():
		return
	order(who)
	_places(who)


## A room for each of them, or a bit of floor in the hall.
func _places(who: Array) -> void:
	var free: Array = range(Hideout.rooms()).filter(func(i: int) -> bool: return Hideout.guest_in(i).is_empty())
	rooms = {}
	for i in who.size():
		rooms[int(who[i].id)] = free[i] if i < free.size() else -1
	Game.notice.emit("%s is bringing %s in from the yard" % [NAME, Folks.first(who[0]) if who.size() == 1 else "%d people" % who.size()])


func _look_round() -> void:
	look -= get_physics_process_delta_time()
	if look > 0.0 or not hired():
		return
	look = 0.4
	foe = _down_here()
	if foe == null:
		_clear_yard(0.4)
		return
	work.pause()
	way = _way_to(foe.lying_at())
	stage = "fight"
	knot = 0.0
	t = 0.0


## From the open floor of the hall to a place: through the small door, over to the new part, or up the stairs.
static func _leg(at: Vector3) -> Array:
	if _part(at) == 4:
		var mid := Garage.PASS.get_center()
		return [Vector3(mid.x - 1.5, 0, mid.y), Vector3(mid.x + 1.5, 0, mid.y)] + Tunnel.way_to(at)
	if at.y > 3.0:
		var to := Warehouse.uv(at)
		var out: Array = Guests.WAY_IN.map(func(q: Vector2) -> Vector3: return Warehouse.at(q.x, q.y))
		return out + [Warehouse.at(Guests.WAY_ON[0][0].x, 19.0), Warehouse.at(to.x, 19.0), at]
	if at.z < -3.9:
		return [DOOR[0], DOOR[1], at]
	if at.x > Garage.PASS.position.x:
		var mid := Garage.PASS.get_center()
		return [Vector3(mid.x - 1.5, 0, mid.y), Vector3(mid.x + 1.5, 0, mid.y), at]
	return [at]


static func _part(at: Vector3) -> int:
	return 3 if at.y > 3.0 else 4 if Tunnel.inside(at) or at.y < -1.5 else 1 if at.z < -3.9 else 2 if at.x > Garage.PASS.position.x else 0


func _way_to(at: Vector3) -> Array:
	return _between(man.global_position, at)


## From a place to where somebody is, on both floors.
func _from(at: Vector3, g: Dictionary) -> Array:
	return _between(at, _route(g)[-1])


static func _between(from: Vector3, at: Vector3) -> Array:
	if _part(from) == 4 and _part(at) == 4:
		var a := Tunnel.way_to(from)
		var b := Tunnel.way_to(at)
		return b.slice(a.size() - 1) if a.size() < b.size() else [at] if a.size() == b.size() else _back(a, b, at)
	if _part(from) == 2 and _part(at) == 4:
		return Tunnel.way_to(at)
	if _part(from) == 4 and _part(at) == 2:
		return _back(Tunnel.way_to(from), [from], at)
	if _part(from) == _part(at):
		return [at] if _part(at) != 3 or from.distance_to(at) < 4.0 else [Warehouse.at(Warehouse.uv(from).x, 19.0), Warehouse.at(Warehouse.uv(at).x, 19.0), at]
	var back := _leg(from)
	back.reverse()
	return back.slice(1) + _leg(at)


## Up the passage from further down in it.
static func _back(a: Array, b: Array, at: Vector3) -> Array:
	var out := a.slice(b.size() - 1, a.size() - 1)
	out.reverse()
	return out + [at]


func _fight(dt: float) -> void:
	t += dt
	if not is_instance_valid(foe) or foe.state != Npc.S.DOWN or foe.tied or foe.held or foe.lies_in or foe.guest or foe.rising >= 0.0:
		_next_one()
		return
	var at := foe.lying_at()
	if knot <= 0.0:
		if way.size() == 1:
			way[0] = at
		if Vector2(at.x - man.global_position.x, at.z - man.global_position.z).length() < 0.85 and absf(at.y - man.global_position.y) < 1.2:
			knot = 0.001
		elif way.is_empty() or t > 45.0:
			foe.set_meta("left", true)
			_next_one()
		else:
			_walk(man, way, 4.6, dt)
		return
	knot += dt
	man._turn_to(at, dt)
	side._stand(true)
	if knot > Sidekick.TIE:
		Game.world.player.grab.tie(foe)
		if foe.tied:
			knots.append(foe)
		_next_one()


func _next_one() -> void:
	side._stand(false)
	knot = 0.0
	t = 0.0
	foe = _down_here()
	if (foe == null or not Garage.in_yard(foe.lying_at(), 1.5)) and _straight_in():
		foe = null
	elif foe:
		way = _way_to(foe.lying_at())
	else:
		knots.clear()
		_home()


## Everybody he has just tied up in the yard comes in with him right away, and whoever else lies there tied, unless the player is beside them.
## Those inside, who still have to be tied, get their turn after that.
var knots: Array = []
func _straight_in() -> bool:
	if Game.wanted > 0 or h.guests.raid > 0.0 or busy() or not hired():
		return false
	var p := Game.world.player
	var who: Array = []
	for n: Variant in Game.world.crowd.npcs:
		if not is_instance_valid(n) or n.ghost or not n.tied or n.state != Npc.S.DOWN or n.guest or n.held or n.lies_in or n.led or n.rising >= 0.0 or n.has_meta("left") or p.haul.who == n or p.grab.who == n:
			continue
		var at: Vector3 = n.lying_at()
		if at.y > 2.0 or not Garage.in_yard(at, 1.5) or Garage.holds(at) or (n not in knots and p.where().distance_to(at) < 3.0):
			continue
		Folks.file(n)
		who.append(n.get_meta("file"))
	knots.clear()
	if who.is_empty():
		return false
	going = who
	_places(who)
	_take()
	return true


func _stand_there() -> void:
	man.facing = PI
	man.rotation.y = PI


func _buyer() -> void:
	if is_instance_valid(buyer):
		return
	buyer = Game.world.crowd.spawn_at(["coat", {}], "mate", Tips.PICKUP + Vector3(0, 0.05, -1.0))
	buyer.keep = true
	buyer.led = true
	buyer.state = Npc.S.WAIT
	buyer.timer = 1e9
	buyer.facing = PI
	buyer.rotation.y = PI


func _send_buyer_off() -> void:
	if is_instance_valid(buyer) and buyer.state == Npc.S.WAIT:
		h.leads._walks(buyer)
	buyer = null


## The furthest first, so nobody is walked past.
func _set_off() -> void:
	going = going.filter(func(g: Dictionary) -> bool: return h.guests._body(g) != null)
	if going.is_empty():
		_send_buyer_off()
		return
	going.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return _long(POST, _route(a)) > _long(POST, _route(b)))
	way = _route(going[0])
	stage = "up"


static func _long(from: Vector3, points: Array) -> float:
	var out := 0.0
	for q: Vector3 in points:
		out += Vector2(q.x - from.x, q.z - from.z).length()
		from = q
	return out


## From his post to where they are, on both floors.
func _route(g: Dictionary) -> Array:
	var n := h.guests._body(g)
	var at := n.global_position if n.guest else n.lying_at()
	var out: Array = []
	if at.y > 3.0:
		out = Guests.WAY_IN.map(func(q: Vector2) -> Vector3: return Warehouse.at(q.x, q.y))
		var to := Warehouse.uv(at)
		out.append(Warehouse.at(Guests.WAY_ON[0][0].x, Guests.WAY_ON[0][0].y))
		if int(g.room) >= 0 and int(g.room) < Guests.CHAIR:
			var d: Vector2 = Warehouse.cell_door(int(g.room))[0]
			out.append(Warehouse.at(d.x, 19.0))
			out.append(Warehouse.at(d.x, d.y + (0.9 if int(g.room) < 5 else -0.9)))
		else:
			out.append(Warehouse.at(to.x, 19.0))
			out.append(Warehouse.at(to.x, to.y))
	else:
		if at.z < -3.9: # out in the yard, in a car
			out.append_array(DOOR)
		elif at.x > Garage.PASS.position.x:
			out.append(Vector3(Garage.PASS.get_center().x - 1.5, 0, Garage.PASS.get_center().y))
			out.append(Vector3(Garage.PASS.get_center().x + 1.5, 0, Garage.PASS.get_center().y))
		out.append(at)
	return out


## One step along; the points are used up. True at the end.
func _walk(n: Npc, points: Array, speed: float, dt: float) -> bool:
	if points.is_empty():
		return true
	doors(n, points[0])
	if n.march(points[0], dt, speed):
		points.pop_front()
	return points.is_empty()


## Opens the door he is about to go through.
static func doors(n: Node3D, to: Vector3) -> void:
	if Tunnel.built():
		Tunnel.me.pass_(n.global_position, to)
	for d in WalkDoor.all:
		if not d.open and d.is_visible_in_tree():
			var l := d.to_local(n.global_position)
			if absf(l.y) < 1.2 and absf(l.x) < d.wide * 0.5 + 0.3 and absf(l.z) < 1.3 and signf(l.z) != signf(d.to_local(to).z):
				d.swing(l.z)


## All of them onto their feet, hands still tied, each with their own way down.
func _take() -> void:
	line.clear()
	for g: Dictionary in going:
		var n := h.guests._body(g)
		if n == null:
			continue
		var path := _route(g)
		path.reverse()
		var past := 0.0
		if rooms.is_empty():
			path.append_array(DOOR)
			path.append(Tips.PICKUP + Vector3(0, 0, 0.6))
		else:
			path = _to_room(n, path, int(rooms.get(int(g.id), 0)))
			if int(rooms.get(int(g.id), 0)) >= 0:
				past = _long(Warehouse.at(Guests.WAY_ON[0][0].x, 19.0), path.slice(-3))
		_on_foot(n, g)
		line.append({"n": n, "g": g, "way": path, "past": past})
	h.stuff.put("board")
	h._floors()
	Save.keep()
	way = []
	stage = "down"


## Up the stairs from the ground floor, or along the passage for somebody who is up there already.
func _to_room(n: Npc, back: Array, room: int) -> Array:
	if room < 0: # no room left: to a clear bit of floor in the hall
		return back.slice(1) + [Vector3(20.5 + 0.9 * (line.size() % 3), 0, -1.6)]
	var d: Vector2 = Warehouse.cell_door(room)[0]
	var last := [Warehouse.at(d.x, 19.0), Warehouse.at(d.x, d.y + (-0.6 if room < 5 else 0.6)), Warehouse.cell_mid(room)]
	if (n.global_position if n.guest else n.lying_at()).y > 3.0:
		return back.slice(0, 2) + last
	return back.slice(1) + Guests.WAY_IN.map(func(q: Vector2) -> Vector3: return Warehouse.at(q.x, q.y)) + [Warehouse.at(Guests.WAY_ON[0][0].x, 19.0)] + last


func _on_foot(n: Npc, g: Dictionary) -> void:
	var at := n.global_position if n.guest else n.lying_at()
	if not n.guest:
		Game.world.crowd.unpile(n)
	n.guest = false
	n.lies_in = null
	n.lies_at = ""
	n.hold(false)
	n.human.on_feet()
	n.human.position = Vector3.ZERO
	n.human.free_arm("L")
	n.human.free_arm("R")
	n.human.visible = true
	n.awake = false
	n.tied = true
	n.human.bind(true)
	n.keep = true
	n.led = true
	n.state = Npc.S.WAIT
	n.timer = 1e9
	n.collision_layer = 0
	n.collision_mask = 0
	n.global_position = Game.world.sleepers._floor(at + Vector3.UP * 0.4)
	n.reset_physics_interpolation()
	h.guests.live.erase(int(g.id))
	h.guests.ways.erase(int(g.id))
	Guests.list().erase(g)
	g.room = -1
	g.erase("lay")
	if g not in Hideout.data().out:
		Hideout.data().out.append(g)


func _bring(dt: float) -> void:
	for e: Dictionary in line.duplicate():
		if not is_instance_valid(e.n) or e.n.state != Npc.S.WAIT: # hit, or taken off him
			if is_instance_valid(e.n):
				e.n.led = false
			line.erase(e)
			going.erase(e.g)
	if line.is_empty():
		_done()
		return
	if rooms.is_empty() and Game.wanted > 0 and line.any(func(e: Dictionary) -> bool: return e.n.global_position.y < 2.0): # not with the police outside
		for e: Dictionary in line:
			e.n.human.play("idle")
		man.human.play("look")
		return
	for e: Dictionary in line:
		e.left = _long(e.n.global_position, e.way) - float(e.past) # to where their ways part
	line.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.left < b.left)
	var ahead := -100.0
	for e: Dictionary in line.duplicate(): # single file: whoever is too close behind the next one waits a moment
		if e.left - ahead < GAP:
			e.n.human.play("idle")
			ahead += GAP
			continue
		ahead = e.left
		if _walk(e.n, e.way, 2.2, dt):
			e.n.human.play("idle")
			if not rooms.is_empty():
				var room := int(rooms.get(int(e.g.id), -1))
				if room >= 0 and not Hideout.guest_in(room).is_empty():
					room = Guests.free_room()
				e.n.led = false
				line.erase(e)
				going.erase(e.g)
				if room >= 0:
					h.guests.put(e.n, room, true)
				else:
					e.n.go_limp(8.0)
			elif is_instance_valid(buyer) and buyer.state == Npc.S.WAIT:
				line.erase(e)
				going.erase(e.g)
				h.leads.paid(e.n, _deal(e.g))
	if line.is_empty():
		_done()
		return
	for e: Dictionary in line:
		var path: Array = e.get_or_add("trail", [])
		if path.is_empty() or path[-1].distance_to(e.n.global_position) > 0.4:
			path.append(e.n.global_position)
	var last: Npc = line[-1].n # he brings up the rear, where they walked: straight across would be under the stairs
	if last.global_position.distance_to(man.global_position) > 1.3:
		var path: Array = line[-1].trail
		var i := path.size() - 1
		for k in path.size():
			if path[k].distance_to(man.global_position) <= path[i].distance_to(man.global_position):
				i = k
		way = [path[mini(i + 1, path.size() - 1)]]
		_walk(man, way, 3.0, dt)
	else:
		man.human.play("idle")


func _deal(g: Dictionary) -> Dictionary:
	return {"g": g, "at": Tips.PICKUP, "out": Vector3.BACK, "pay": Tips.price(g, true), "by": NAME}


func _done() -> void:
	going.clear()
	line.clear()
	_send_buyer_off()
	_home()


func _home() -> void:
	stage = "home"
	if _part(man.global_position) == 4:
		way = _way_to(POST)
	elif man.global_position.x > Garage.PASS.position.x and man.global_position.y < 3.0:
		way = _way_to(POST)
	elif man.global_position.z < -3.9:
		way = [DOOR[1], DOOR[0], POST]
	elif man.global_position.y > 3.0:
		way = Guests.WAY_IN.map(func(q: Vector2) -> Vector3: return Warehouse.at(q.x, q.y))
		way.append(Warehouse.at(Guests.WAY_ON[0][0].x, Guests.WAY_ON[0][0].y))
		way.reverse()
		way.append(POST)
	else:
		way = [POST]


## Into a room again, or a chair, or down where they stand.
func _put_back() -> void:
	for e: Dictionary in line:
		if not is_instance_valid(e.n) or e.n.state != Npc.S.WAIT:
			continue
		e.n.led = false
		var room := Guests.free_room()
		if room < 0:
			room = Guests.free_chair()
		if room >= 0:
			h.guests.put(e.n, room, true)
		else:
			e.n.go_limp(8.0)
	line.clear()


func _nobody_sees(dt: float) -> void:
	for n: Variant in [man, buyer] + line.map(func(e: Dictionary) -> Variant: return e.n):
		if is_instance_valid(n):
			Game.world.crowd.npcs.erase(n)
			n.queue_free()
	man = null
	buyer = null
	line.clear()
	if not busy():
		stage = ""
		if h.guests.raid > 0.0:
			work.pause()
		elif not work.tick(dt):
			work.at = POST
		return
	if stage != "away":
		stage = "away"
		t = 0.0
	t += dt
	if t > AWAY:
		for g: Dictionary in going.duplicate():
			going.erase(g)
			if g in Guests.list() or g in Hideout.data().out:
				for n: Variant in Game.world.crowd.npcs.duplicate():
					if is_instance_valid(n) and n.has_meta("file") and int(n.get_meta("file").id) == int(g.id):
						Game.world.crowd.npcs.erase(n)
						n.queue_free()
				if rooms.is_empty():
					h.leads.paid(null, _deal(g))
				else:
					g.room = int(rooms[int(g.id)]) if Hideout.guest_in(int(rooms[int(g.id)])).is_empty() else Guests.free_room()
					g.erase("lay")
					g.inside = true
					Hideout.data().out.erase(g)
					if g not in Guests.list():
						Guests.list().append(g)
		h.stuff.put("board")
		Save.keep()
		stage = ""
