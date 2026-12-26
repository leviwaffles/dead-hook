class_name Haul extends Node
## Picking up someone who is out cold: over the shoulder, and into a truck bed, a trunk, the back of a van, the back seat or a dumpster.
## Lids and doors stand open while bodies go in, and shut on request or as soon as the car drives.
const REACH := 2.2
const HEAVE := 0.34                       # seconds from the shoulder to letting go of somebody
const LAYER := 0.23                       # how much higher the next body on a pile lies
var p: Player
var who: Npc                              # over the shoulder now
var thing: Junk                           # rubbish in both hands
var near := {}                            # rubbish within reach, looked for a few times a second
var looked := 0.0
var asked := []                           # what room was last looked for, and the answer
var found := {}
var heave := -1.0                         # winding up to throw it
var lift := 0.0                           # 0 on the ground, 1 on the shoulder
var from := {}                            # the pose they were picked up in
var anchor := Node3D.new()                # where the carrier stands and faces, updated with every drawn frame
var laying: Array[Dictionary] = []        # being lowered into something
var ajar: Array = []             # with something standing open
var shuts := false                        # the F key closes a lid just now
var flung: Array[Dictionary] = []         # people in the air: who, for how much longer, and whom they have met


func _init(player: Player) -> void:
	p = player
	anchor.top_level = true
	anchor.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(anchor)
	process_priority = 3 # after the player and the camera


## Up onto the shoulder, also beside a door that asks to be opened.
func rise(dt: float) -> void:
	if is_instance_valid(who):
		lift = minf(1.0, lift + dt / 0.6)


## Called while on foot. Sets the prompt and acts on the key; true when it has the player's attention instead of a car door.
func run(dt: float) -> bool:
	shuts = false
	var deal := Tips.close_to(p)       # the F key hands them over here
	if who:
		if not is_instance_valid(who):
			who = null
			return false
		if not p.can_act():
			return true
		var to := _spot()
		if heave >= 0.0:
			heave += dt
			if heave > HEAVE:
				_fling()
			return true
		p.prompt = (_load_words(to) if not to.is_empty() else "Put down") + ". %s to throw" % Controls.label("punch")
		if who.tied and to.is_empty():
			if not deal:
				p.prompt += ", %s to let them go" % Controls.label("shove")
			shuts = not deal
			if not deal and lift >= 1.0 and Input.is_action_just_pressed("shove"):
				var free := who
				drop()
				Grab.let_go(free)
				return true
		if lift >= 1.0 and Input.is_action_just_pressed("punch"):
			heave = 0.0
			Sfx.voice("effort", Player.VOICE, p.global_position + Vector3.UP * 1.5, -8.0)
		elif lift >= 1.0 and Input.is_action_just_pressed("interact"):
			if to.is_empty():
				drop()
			else:
				_load(to)
		return true
	if thing:
		return _carry(dt)
	if not p.can_act() or p.action != "" or p.blocking:
		return false
	var n := _nearest()
	var at := _spot()
	var bed: bool = not at.is_empty() and at.where == "bed" and at.node is Vehicle
	if bed and Tarp.on(at.node):
		p.prompt = "Take the tarp off"
		if Input.is_action_just_pressed("interact"):
			Tarp.off(at.node)
		return true
	var cover: bool = bed and Tarp.wanted(at.node)
	if n:
		var knot: bool = not n.tied and Grab.allowed()
		p.prompt = "Pick up" + (". Hold to tie" if knot else "")
		shuts = (n.tied or cover) and not deal
		if cover:
			p.prompt += ". %s to cover them" % Controls.label("shove")
		elif n.tied:
			p.prompt += "" if deal else ". %s to let them go" % Controls.label("shove")
		elif Badge.may_strip(n):
			p.prompt += ". %s for his uniform" % Controls.label("shove")
			shuts = true
			if Input.is_action_just_pressed("shove"):
				Badge.me.strip(n)
				return true
		if Input.is_action_just_pressed("interact"):
			if knot:
				p.grab.start_knot(n)
			else:
				pick(n)
		elif shuts and Input.is_action_just_pressed("shove"):
			if cover:
				Tarp.put(at.node)
			else:
				Grab.let_go(n)
		return true
	if cover:
		p.prompt = "Cover it with a tarp"
		if Input.is_action_just_pressed("interact"):
			Tarp.put(at.node)
		return true
	looked -= dt
	if looked <= 0.0:
		looked = 0.12
		near = Junk.nearest(p, 1.7)
	if not at.is_empty() and at.where != "bed" and (near.is_empty() or _is_open(at)):
		return _lid(at)
	if near.is_empty() or (near.has("junk") and not is_instance_valid(near.junk)):
		return false
	p.prompt = "Pick up the %s" % (near.junk.label() if near.has("junk") else Junk.KINDS[near.id].name)
	if Input.is_action_just_pressed("interact"):
		take(near.junk if near.has("junk") else Junk.lift(near.root, near.world, near.entry))
		near = {}
	return true


## Rubbish in both hands: put it down, stow it, or throw it.
func _carry(dt: float) -> bool:
	if not is_instance_valid(thing):
		thing = null
		return false
	lift = minf(1.0, lift + dt / 0.35)
	if heave >= 0.0:
		heave += dt
		if heave > 0.20:
			_throw()
		return true
	if not p.can_act():
		return true
	var to := _spot()
	var room := {} if to.is_empty() else _room_now(to)
	var also := ". %s to throw it" % Controls.label("punch")
	p.prompt = "Put down" + also if to.is_empty() else "No room in there" + also if room.is_empty() else {"bed": "Put in the bed", "rear door": "Put on the back seat", "passenger door": "Put on the back seat", "dumpster": "Throw in the dumpster", "wagon": "Put on the wagon", "back": "Put in the back"}.get(to.name, "Put in the " + str(to.name)) + also
	if lift < 1.0:
		return true
	if Input.is_action_just_pressed("punch"):
		heave = 0.0
	elif Input.is_action_just_pressed("interact"):
		if to.is_empty():
			drop()
		elif not room.is_empty():
			_stow(to, room)
	return true


func take(j: Junk) -> void:
	if Loads.me:
		Loads.me.took(j)
	thing = j
	lift = 0.0
	heave = -1.0
	_place_anchor()
	j.hold(anchor)
	from = {"t": j.transform}
	Sfx.at("bodyfall_2", j.global_position, -16.0, 1.6, 4.0)


func _throw() -> void:
	var j := thing
	thing = null
	heave = -1.0
	var dir := -p.cam.eye.basis.z
	if p.cam.outside():
		dir = p.forward() + Vector3.UP * clampf(-p.cam.eye.basis.z.y, -0.3, 0.6)
	var heavy := clampf(float(Junk.KINDS[j.id].mass) / 11.0, 0.3, 1.0)
	j.release(dir.normalized() * lerpf(13.5, 10.5, heavy) + Vector3.UP * 1.7 + p.velocity * 0.7, anchor.global_basis * Vector3(-5.0, randf_range(-1.0, 1.0), randf_range(-1.5, 1.5)), true)
	p.toss()
	if Mutt.me:
		Mutt.me.thrown(j)
	Sfx.at("whoosh", p.global_position + Vector3.UP * 1.3, -8.0, 0.8, 4.0)


## Somebody off the shoulder and through the air.
func _fling() -> void:
	var n := who
	who = null
	heave = -1.0
	if not is_instance_valid(n) or n.human.rag.is_empty():
		return
	var dir := -p.cam.eye.basis.z
	if p.cam.outside():
		dir = p.forward() + Vector3.UP * clampf(-p.cam.eye.basis.z.y, -0.3, 0.5)
	n.hold(false)
	n.down_age = 0.0
	n.human.release(dir.normalized() * 7.6 + Vector3.UP * 2.3 + p.velocity * 0.7)
	for r in n.human.rag: # end over end
		r.angular_velocity = p.global_basis.x * -3.0 + Vector3(randf_range(-1, 1), randf_range(-2, 2), randf_range(-1, 1))
	flung.append({"who": n, "t": 2.6, "met": []})
	p.toss()
	p.stamina = maxf(0.0, p.stamina - 0.12)
	Sfx.at("whoosh", p.global_position + Vector3.UP * 1.3, -5.0, 0.62, 5.0)
	Game.crime(0.3, p.global_position)


## People who were thrown knock others over, dent cars, and end up in whatever stands open below them.
func _physics_process(dt: float) -> void:
	for e: Dictionary in flung.duplicate():
		var n: Variant = e.who
		e.t -= dt
		if not is_instance_valid(n) or n.held or n.human.rag.is_empty() or e.t <= 0.0:
			flung.erase(e)
			continue
		var at: Vector3 = n.human.rag_pos()
		var v: Vector3 = n.human.rag[0].linear_velocity
		if _caught(n, at, v):
			flung.erase(e)
			continue
		if v.length() < 2.5:
			continue
		for o in Game.world.crowd.npcs:
			if not is_instance_valid(o) or o == n or o in e.met or o.state in [Npc.S.DOWN, Npc.S.DRIVE] or not o.visible or Sidekick.is_him(o):
				continue
			var d: Vector3 = at - o.global_position
			if Vector2(d.x, d.z).length() < 0.75 and d.y > -0.2 and d.y < 2.1:
				e.met.append(o)
				o.take_hit(34.0 * clampf(v.length() / 7.0, 0.5, 1.3), o.global_position - Vector3(v.x, 0, v.z), false, true, false, "heavy")
				Sfx.at(Sfx.rand("bodyfall", 3), at, -2.0, 0.9, 5.0)
				for r: RigidBody3D in n.human.rag:
					r.linear_velocity *= 0.45
		for c in Game.world.traffic.cars:
			if not is_instance_valid(c) or c in e.met or c.global_position.distance_squared_to(at) > 60.0:
				continue
			var l: Vector3 = c.to_local(at)
			if absf(l.x) < c.d.half_width + 0.28 and absf(l.z) < c.d.length * 0.5 + 0.28 and l.y < c.d.height + 0.3 and (v - c.linear_velocity).length() > 3.0:
				e.met.append(c)
				c.bump_alarm()
				if l.y > float(c.d.belt) + 0.05 and l.y < float(c.d.height):
					c.visual.smash(c.visual.pane(l), 0.75)
					Sfx.at(Sfx.rand("glass", 2), at, -5.0)
				else:
					c.visual.dent(l, 0.09)
				Sfx.at(Sfx.rand("crash", 4), at, -11.0, 1.2)


## Somebody thrown came down in a truck bed, an open trunk or an open dumpster: from then on they are cargo.
func _caught(n: Npc, at: Vector3, v: Vector3) -> bool:
	var spots: Array[Dictionary] = []
	for c in Game.world.traffic.cars:
		if not is_instance_valid(c) or c.global_position.distance_squared_to(at) > 60.0:
			continue
		if c.d.has("bed"):
			spots.append({"node": c, "where": "bed"})
		elif c.d.has("hold") and (c.d.parts.is_empty() or (c.visual.parts != null and c.d.parts.any(func(q: Dictionary) -> bool: return q.kind != "door" and c.visual.parts.is_open(q.name)))):
			spots.append({"node": c, "where": "back"})
	for b: Dumpster in get_tree().get_nodes_in_group("dumpsters"):
		if b.open and b.global_position.distance_squared_to(at) < 6.0:
			spots.append({"node": b, "where": "back"})
	for q in spots:
		var l: Vector3 = q.node.to_local(at)
		var box := box_of(q.node, q.where)
		var way: Vector3 = q.node.global_basis.inverse() * v if q.node is Vehicle else Vector3.ZERO
		if q.where == "back" and way.z < -1.0 and absf(l.x) < float(q.node.d.half_width) and absf(l.z - float(q.node.d.length) * 0.5) < 0.75 and l.y > box[1] - 0.25 and l.y < maxf(float(q.node.d.belt) + 0.75, box[1] + box[4]): # in through the open lid or doors
			var into := _free_place(q)
			if into >= 0:
				_lay(n, q, into)
				return true
		if absf(l.x) > box[0] + 0.1 or l.z < box[2] - 0.05 or l.z > box[3] + 0.1 or l.y < box[1] - 0.1 or l.y > box[1] + minf(box[4], 0.9) + 0.15:
			continue
		if v.y > 0.5:
			continue
		var no := _free_place(q)
		if no >= 0:
			_lay(n, q, no)
			return true
	return false


## The same answer until something changes: a big truck with hundreds of things in it takes a while to search.
func _room_now(at: Dictionary) -> Dictionary:
	var key := [at.node, at.where, thing, _aboard(at.node, at.where).size(), _things(at.node, at.where).size()]
	if key != asked:
		asked = key
		found = _room(at, thing)
	return found


## Where a thing fits: on the floor of the bed or trunk, or on top of what lies there already.
func _room(at: Dictionary, j: Junk) -> Dictionary:
	var spots := places(at.node, at.where)
	if spots.is_empty():
		return {}
	var box := box_of(at.node, at.where)
	var size := j.size
	var turn := Basis.IDENTITY
	if j.id == "metal_trash_can" or j.id == "old_tyre": # these lie down
		turn = Basis(Vector3.RIGHT, PI * 0.5)
		size = Vector3(size.x, size.z, size.y)
	if (size.z > size.x) != (box[3] - box[2] > box[0] * 2.0):
		turn = Basis(Vector3.UP, PI * 0.5) * turn
		size = Vector3(size.z, size.y, size.x)
	var half := Vector2(size.x, size.z) * 0.5
	if half.x > box[0] + 0.05 or half.y * 2.0 > box[3] - box[2] + 0.10:
		return {}
	var cols: Array[Vector2] = [] # tried from the front to the back, and from one side to the other
	var play := Vector2(maxf(0.0, box[0] - half.x), maxf(0.0, box[3] - box[2] - half.y * 2.0))
	var deep := ceili(play.y / 0.16)
	var wide := ceili(play.x * 2.0 / 0.16)
	for i in deep + 1:
		for k in wide + 1:
			cols.append(Vector2(-play.x + k * play.x * 2.0 / maxi(1, wide), box[2] + half.y + i * play.y / maxi(1, deep)))
	var mates := _aboard(at.node, at.where)
	var things := _things(at.node, at.where)
	var best := {}
	var low := 1e9
	for q in cols:
		var base: float = box[1]
		for n in mates:
			var e := spots[n.lies_no]
			var r := Vector2(0.24, 0.88) if e.how == "flat" else Vector2(0.62, 0.26) if e.how == "curl" else Vector2(0.24, 0.3)
			var o := Vector2(e.hip.x if e.how != "curl" else 0.0, e.hip.z)
			if absf(o.x - q.x) < (r.x + half.x) * 0.8 and absf(o.y - q.y) < (r.y + half.y) * 0.8:
				base = maxf(base, e.hip.y + (0.12 if e.how != "seat" else 0.5))
		for o in things:
			if absf(o.position.x - q.x) < (o.foot.x + half.x) * 0.86 and absf(o.position.z - q.y) < (o.foot.y + half.y) * 0.86:
				base = maxf(base, o.top)
		var free: float = box[1] + box[4] - base
		var squash := clampf(free / size.y, 0.0, 1.0) if j.id == "trashbag" else 1.0 # a bag gives, a can doesn't
		if squash < 0.5 or size.y * squash > free + 0.05 or base >= low - 0.02:
			continue
		low = base
		best = {"at": Transform3D(turn, Vector3(q.x, base + size.y * squash * 0.5, q.y)), "top": base + size.y * squash * 0.92, "foot": half, "squash": squash}
		if base <= box[1] + 0.001: # on the floor: it can't get any better
			break
	return best


func _stow(at: Dictionary, room: Dictionary) -> void:
	if not _is_open(at):
		_open(at, true)
	var j := thing
	thing = null
	_put_in(at, room, j)


## Something thrown that came down in an open bed. False when there is no room for it.
func take_in(v: Vehicle, j: Junk) -> bool:
	var at := {"node": v, "where": "bed"}
	var room := _room(at, j)
	if room.is_empty():
		return false
	_put_in(at, room, j)
	return true


func _put_in(at: Dictionary, room: Dictionary, j: Junk) -> void:
	if at.node is Vehicle:
		Tarp.off(at.node)
	j.hold(at.node)
	j.lies_in = at.node
	j.lies_at = at.where
	j.top = room.top
	j.foot = room.foot
	laying.append({"junk": j, "from": j.transform, "to": room.at, "squash": room.squash, "t": 0.0})


func _things(v: Node3D, where: String) -> Array[Junk]:
	var out: Array[Junk] = []
	for j in Junk.all:
		if is_instance_valid(j) and j.lies_in == v and j.lies_at == where:
			out.append(j)
	out.sort_custom(func(a: Junk, b: Junk) -> bool: return a.top < b.top)
	return out


## Standing at a lid or a rear door with empty hands.
func _lid(at: Dictionary) -> bool:
	var inside := _aboard(at.node, at.where)
	var things := _things(at.node, at.where)
	if not _is_open(at):
		if at.node is Vehicle and (at.node.driver or at.node.is_police):
			return false
		p.prompt = "Open the %s" % at.name
		if Input.is_action_just_pressed("interact"):
			_open(at, true)
		return true
	shuts = not at.parts.is_empty() or (at.node is Dumpster and not at.node is Wagon)
	if inside.is_empty() and things.is_empty():
		if not shuts:
			return false
		p.prompt = "Close the %s" % at.name
		if Input.is_action_just_pressed("interact"):
			_open(at, false)
		return true
	var bag: bool = not things.is_empty() and (inside.is_empty() or things.back().top > places(at.node, at.where)[inside.back().lies_no].hip.y + 0.12)
	p.prompt = ("Take the %s out" % things.back().label() if bag else "Take them out") + (". Press %s to close" % Controls.label("shove") if shuts else "")
	if Input.is_action_just_pressed("interact"):
		if bag:
			take(things.back())
		else:
			pick(inside.back())
	elif shuts and Input.is_action_just_pressed("shove"):
		_open(at, false)
	return true


const NAMES := {"door_f": "passenger door", "door_l": "rear door", "door_r": "rear door", "trunk": "trunk", "hatch": "hatch", "back": "back", "back_l": "back", "back_r": "back"}


## Opens or shuts what a handle belongs to. Twin doors at the back go together.
func open_part(v: Vehicle, part: String, on: bool) -> void:
	if part.begins_with("door"):
		_open({"node": v, "where": "front" if part == "door_f" else "seat", "parts": [part]}, on)
	else:
		_open({"node": v, "where": "back", "parts": v.visual.doors().names(["trunk", "hatch", "gate", "roll"])}, on)


func _is_open(at: Dictionary) -> bool:
	if at.node is Dumpster:
		return at.node.open
	return at.parts.is_empty() or (at.node.visual.parts != null and at.node.visual.parts.is_open(at.parts[0]))


func _open(at: Dictionary, on: bool) -> void:
	if at.node is Dumpster:
		at.node.swing(on)
		return
	var v: Vehicle = at.node
	for q: String in at.parts:
		v.visual.doors().swing(q, on)
		if Net.me:
			Net.me.share.door(v, q, on)
	_lamp(v, on and at.where == "back")
	if on:
		Sfx.at("door_open", v.to_global(Vector3(0, 0.9, v.d.length * 0.4)), -5.0, 0.9)
		if v not in ajar:
			ajar.append(v)
		if v.locked:
			v.bump_alarm()


## The bulb in a trunk: on while the lid is up, so whoever lies in there can be seen at night.
func _lamp(v: Vehicle, on: bool) -> void:
	var l: OmniLight3D = v.get_node_or_null("trunk_lamp")
	if not on:
		if l:
			l.free()
		return
	if l or not v.d.has("hold"):
		return
	var h: Array = v.d.hold
	l = OmniLight3D.new()
	l.name = "trunk_lamp"
	l.light_color = Color(1.0, 0.84, 0.62)
	l.light_energy = 1.5 if v.d.lid else 2.2
	l.omni_range = 1.5 + maxf(0.4, h[3] - h[2]) * 0.6
	l.light_specular = 0.2
	l.position = Vector3(float(h[0]) * 0.55, maxf(float(v.d.belt) + 0.12, float(h[1]) + 0.9) if v.d.lid else float(v.d.height) - 0.25, float(h[3]) - 0.12 if v.d.lid else lerpf(h[2], h[3], 0.7))
	v.add_child(l)


## Someone lying within reach whom the player looks at.
func _nearest() -> Npc:
	var best: Npc = null
	var score := 0.80
	var eye := p.cam.eye
	for n in Game.world.crowd.npcs:
		if not is_instance_valid(n) or n.state != Npc.S.DOWN or n.rising >= 0.0 or n.guest or Sidekick.has(n) or (n.awake and not n.tied) or (n.lies_at == "bed" and Tarp.on(n.lies_in)) or not n.human.visible or n.human.rag.is_empty() or n.lies_at in ["back", "seat", "front"]:
			continue
		var at := n.lying_at()
		if Vector2(at.x - p.global_position.x, at.z - p.global_position.z).length() > REACH or absf(at.y - p.global_position.y) > 1.6:
			continue
		var dir := (at - eye.origin).normalized()
		var s := maxf((-eye.basis.z).dot(dir), (Vector3(dir.x, 0, dir.z).normalized().dot(p.forward()) - 0.08) if p.cam.outside() else 0.0)
		if s > score:
			score = s
			best = n
	return best


static func gear() -> TowHitch:
	return Game.world.traffic.tow.hitch


## How fast it goes. A car on the hook is moved along by the truck.
static func pace(v: Vehicle) -> float:
	return (Game.world.traffic.tow if v.hitched else v).linear_velocity.length()


## Whether two places are on one floor. A car in the garage is out of reach from the rooms over it, however close it is on the plan.
static func same_floor(a: Vector3, b: Vector3) -> bool:
	return absf(a.y - b.y) < 2.4


## Where a body could go within reach: the vehicle or dumpster, which part of it, the lids over that part, and what to call them.
func _spot() -> Dictionary:
	var best := {}
	var near := 1.25
	var me := p.global_position
	for v in Game.world.traffic.cars:
		if not is_instance_valid(v) or v.global_position.distance_squared_to(me) > 60.0 or not same_floor(v.global_position, me) or pace(v) > 0.8 or (v.hitched and gear().busy()):
			continue
		var l := v.to_local(me)
		if v is Bike: # one, tied, across the back of it
			var g := Vector2(maxf(0.0, absf(l.x) - 0.30), maxf(0.0, absf(l.z - float(v.d.pillion[2])) - 0.45)).length()
			var there := v.to_global(Vector3(0, 0, v.d.pillion[2])) - me
			if g < near and not (v as Bike).fallen and v.driver == null and v.kind != "scooter" and (who == null and not _aboard(v, "pillion").is_empty() or who and who.tied) and Vector3(there.x, 0, there.z).normalized().dot(p.forward()) > 0.25:
				near = g
				best = {"node": v, "where": "pillion", "parts": [], "name": "pillion"}
			continue
		var hw: float = v.d.half_width + (0.15 if v.d.dual else 0.0)
		var end: float = v.d.length * 0.5
		var list: Array[Dictionary] = []
		if v.d.has("bed"): # an open bed can be reached from behind and from both sides
			list.append({"where": "bed", "parts": [], "name": "bed", "gap": Vector2(maxf(0.0, absf(l.x) - hw), maxf(maxf(0.0, l.z - end), float(v.d.bed[0]) + 0.2 - l.z)).length(), "to": Vector3(0, 0, end - 1.0)})
		elif v.d.has("hold") and l.z > end - (1.2 if v.hitched and gear().end > 0.0 else 0.3): # with its tail on the hook, the trunk is reached from the side
			var flaps: Array = []
			for q: Dictionary in v.d.parts:
				if q.kind != "door":
					flaps.append(q.name)
			list.append({"where": "back", "parts": flaps, "name": "trunk" if v.d.lid else "hatch" if flaps == ["hatch"] else "back", "gap": Vector2(maxf(0.0, absf(l.x) - hw * 0.8), l.z - end if l.z > end - 0.3 else 0.0).length(), "to": Vector3(0, 0, end - 1.0)})
		if v.d.has("bench") and absf(l.x) > hw - 0.1:
			var seat: float = v.d.bench[1]
			var s := signf(l.x)
			if v.visual.data.parts.any(func(q: Dictionary) -> bool: return q.name == "door_l") and l.z > seat - (0.45 if who == null else 0.9) and l.z < seat + 0.8:
				list.append({"where": "seat", "parts": ["door_r" if s > 0.0 else "door_l"], "name": "rear door", "gap": Vector2(absf(l.x) - hw, maxf(0.0, absf(l.z - seat) - 0.45)).length() + 0.15, "to": Vector3(0, 0, seat)})
		if l.x > hw - 0.1 and not v.driver and not Sidekick.keeps_seat(v) and v.visual.data.parts.any(func(q: Dictionary) -> bool: return q.name == "door_f"):
			var pz: float = v.d.passenger[2]
			if l.z > pz - 1.0 and l.z < pz + 0.6:
				var q := {"where": "front", "parts": ["door_f"], "name": "passenger door", "gap": Vector2(l.x - hw, maxf(0.0, absf(l.z - pz) - 0.45)).length() + 0.15, "to": Vector3(0, 0, pz), "node": v}
				var behind: bool = v.d.has("bench") and not v.visual.data.parts.any(func(e: Dictionary) -> bool: return e.name == "door_l") # two doors: the back seat is reached past the front one
				if who == null and thing == null:
					if _aboard(v, "front").is_empty() and behind and not (_aboard(v, "seat").is_empty() and _things(v, "seat").is_empty()):
						q.where = "seat"
					if _is_open(q) or not _aboard(v, q.where).is_empty() or not _things(v, q.where).is_empty(): # otherwise this side is for getting in
						list.append(q)
				else:
					if behind and (thing != null or _free_place(q) < 0):
						q.where = "seat"
					if thing == null or q.where == "seat":
						list.append(q)
		for q in list:
			var to := v.to_global(q.to) - me
			if q.gap < near and Vector3(to.x, 0, to.z).normalized().dot(p.forward()) > 0.25:
				near = q.gap
				best = q
				best.node = v
	for b: Dumpster in get_tree().get_nodes_in_group("dumpsters"):
		if b.global_position.distance_squared_to(me) > 9.0:
			continue
		var l := b.to_local(me)
		if absf(l.y) > 1.4:
			continue
		var half := Wagon.HALF if b is Wagon else Vector2(0.65, 1.12)
		var gap := Vector2(maxf(0.0, absf(l.x) - half.x), maxf(0.0, absf(l.z) - half.y)).length()
		var to := b.global_position - me
		if gap < near and Vector3(to.x, 0, to.z).normalized().dot(p.forward()) > 0.25:
			near = gap
			best = {"node": b, "where": "back", "parts": [], "name": "wagon" if b is Wagon else "dumpster"}
	return best


## A hard knock throws things out of an open bed, or out of the back of a truck that was left open.
func jolted(v: Vehicle, force: float) -> void:
	if v.ghost:
		return
	if v is Bike and force > 5.0:
		(v as Bike).shed()
	if force > 6.5 and v.d.has("bed"):
		_spill(v, "bed")


func _spill(v: Vehicle, where: String) -> void:
	var list := _things(v, where)
	if list.is_empty():
		return
	var j: Junk = list.back()
	if j == thing or laying.any(func(e: Dictionary) -> bool: return e.get("junk") == j):
		return
	var out: Vector3 = v.global_basis.z * 2.2 + Vector3.UP * 2.0 + v.global_basis.x * randf_range(-1.5, 1.5)
	if where == "back":
		j.global_position = v.to_global(Vector3(0, float(v.d.hold[1]) + 0.4, v.d.length * 0.5 + 0.5))
	j.release(v.linear_velocity * 0.7 + out, Vector3(randf_range(-3, 3), randf_range(-3, 3), 0), false)
	Sfx.at("block_2", j.global_position, -4.0, 0.9, 6.0)
	spilled.emit(j)


signal spilled(j: Junk)
var spill_cd := 0.0


func _aboard(v: Node3D, where: String) -> Array[Npc]:
	var out: Array[Npc] = []
	for n in Game.world.crowd.npcs:
		if is_instance_valid(n) and n.lies_in == v and n.lies_at == where:
			out.append(n)
	out.sort_custom(func(a: Npc, b: Npc) -> bool: return a.lies_no < b.lies_no)
	return out


## The room in there: half the width, the floor, the front and back end, and how high it can be filled.
static func box_of(v: Node3D, where: String) -> Array[float]:
	if where == "pillion":
		return [0.2, float(v.d.pillion[1]), float(v.d.pillion[2]) - 0.2, float(v.d.pillion[2]) + 0.2, 0.2]
	if where == "front":
		return [0.3, float(v.d.passenger[1]), float(v.d.passenger[2]) - 0.3, float(v.d.passenger[2]) + 0.3, 0.5]
	if where == "seat":
		return [0.66, float(v.d.bench[0]), float(v.d.bench[1]) - 0.30, float(v.d.bench[1]) + 0.28, 0.62]
	if v is Wagon:
		return [Wagon.HALF.x - 0.03, Wagon.DECK, -Wagon.HALF.y + 0.02, Wagon.HALF.y - 0.02, 1.2]
	if v is Dumpster:
		return [0.50, 0.82, -1.0, 1.0, 0.55]
	if where == "bed":
		return [v.d.bed[2], v.d.bed[3], v.d.bed[0], v.d.bed[1], 1.45]
	var h: Array = v.d.hold
	return [h[0], h[1], h[2], h[3], (float(v.d.belt) - float(h[1])) if v.d.lid else float(v.d.cargo[4]) - float(h[1]) - 0.12 if v.d.has("cargo") else (float(v.d.height) - float(h[1])) * 0.80] # box trucks fill up to the roof


## Every place for a body in there, the lowest layer first: how they lie, where the hips go, and which way they are turned.
static func places(v: Node3D, where: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if where == "pillion":
		return [{"how": "drape", "hip": Vector3(0.10, float(v.d.pillion[1]) + 0.13, float(v.d.pillion[2]) + 0.10), "yaw": -PI * 0.5, "flip": false}]
	if where == "seat":
		var b: Array = v.d.bench
		var ledge: float = float(b[1]) - 0.26 # the front edge of the seat
		if ledge - float(v.d.passenger[2]) > 0.50: # room for their feet: two go down there first
			for i in 2:
				out.append({"how": "well", "hip": Vector3(0.10 if i == 0 else -0.10, float(v.d.rock) + 0.26 + i * 0.19, ledge - 0.12), "yaw": PI * 0.5 if i == 0 else -PI * 0.5, "flip": false})
		for i in clampi(int((float(v.d.height) - float(b[0]) - 0.20) / 0.19), 2, 5):
			out.append({"how": "seat", "hip": Vector3(0.12 if i % 2 == 0 else -0.12, float(b[0]) + 0.13 + i * 0.19, float(b[1]) + (-0.02 if i % 2 == 0 else 0.03)), "yaw": 0.0, "flip": i % 2 == 1})
		return out
	if where == "front": # one in the seat, one on their lap
		var s: Array = v.d.passenger
		var x := absf(float(s[0]))
		var low := clampf((0.98 - float(v.d.height) + float(s[1])) / 0.18, 0.0, 1.6)
		var first := {"how": "slump", "hip": Vector3(x, float(s[1]) + 0.10, float(s[2]) + 0.06), "yaw": 0.0, "flip": false, "low": low}
		if float(v.d.height) < 1.27: # no room for a second one under a roof like that
			return [first]
		return [first, {"how": "slump", "hip": Vector3(x + 0.02, float(s[1]) + 0.27 - 0.03 * low, float(s[2]) - 0.12 + 0.12 * low), "yaw": 0.0, "flip": false, "low": low}]
	var box := box_of(v, where)
	var hw := box[0]
	var floor_ := box[1]
	var z0 := box[2]
	var z1 := box[3]
	var layers := clampi(int(box[4] / LAYER), 1, 12)
	var length := z1 - z0
	if length > 1.55: # stretched out, side by side
		var rows := maxi(1, int(length / 1.72))
		var across := clampi(int((hw * 2.0 + 0.12) / 0.52), 1, 4)
		for lay in layers:
			var cols := across if lay % 2 == 0 or across == 1 else across - 1
			for r in rows:
				var mid := z0 + length * (r + 0.5) / rows
				for c in cols:
					var x := (c - (cols - 1) * 0.5) * minf(0.56, (hw * 2.0 - 0.46) / maxf(1.0, across - 1.0))
					out.append({"how": "flat", "hip": Vector3(x, floor_ + 0.12 + lay * LAYER, mid + (0.02 if lay % 2 == 0 else -0.02)), "yaw": 0.0 if (lay + c) % 2 == 0 else PI, "flip": false, "tight": length / rows < 1.95})
		return out
	var cols := maxi(1, int((length + 0.12) / 0.56)) # curled up, across
	if where == "back" and v is Vehicle and not v.d.lid and length < 0.75: # a small hatch: one across the back, under the glass
		layers = 1
	for lay in layers:
		for c in cols:
			var z := minf(z0 + length * (c + 0.5) / cols, z1 - 0.44 if (lay + c) % 2 == 0 else z1)
			var turn := (lay + c) % 2 == 1
			out.append({"how": "curl", "hip": Vector3((0.36 if turn else -0.36) * minf(1.0, hw / 0.52), floor_ + 0.15 + lay * LAYER, z + (0.14 if turn else -0.14)), "yaw": PI if turn else 0.0, "flip": false})
	return out


func _free_place(at: Dictionary) -> int:
	var used := _aboard(at.node, at.where).map(func(n: Npc) -> int: return n.lies_no)
	var spots := places(at.node, at.where)
	var things := _things(at.node, at.where)
	for i in spots.size():
		if i in used:
			continue
		var e := spots[i]
		var r := Vector2(0.24, 0.88) if e.how == "flat" else Vector2(0.62, 0.26) if e.how == "curl" else Vector2(0.24, 0.3)
		var o := Vector2(e.hip.x if e.how != "curl" else 0.0, e.hip.z)
		if not things.any(func(j: Junk) -> bool: return j.top > e.hip.y - 0.06 and absf(j.position.x - o.x) < (j.foot.x + r.x) * 0.8 and absf(j.position.z - o.y) < (j.foot.y + r.y) * 0.8):
			return i
	return -1


func _load_words(at: Dictionary) -> String:
	if _free_place(at) < 0:
		return "No room in there"
	match at.name:
		"pillion": return "Lay across the back"
		"bed": return "Lay in the bed"
		"rear door": return "Put on the back seat"
		"passenger door": return "Put in the front seat" if at.where == "front" else "Put on the back seat"
		"dumpster": return "Throw in the dumpster"
		"wagon": return "Pile them on the wagon"
		"back": return "Put in the back"
	return "Put in the trunk"


func pick(n: Npc) -> void:
	who = n
	if n.lies_in is Vehicle:
		Tarp.off(n.lies_in)
	laying = laying.filter(func(e: Dictionary) -> bool: return e.get("who") != n)
	_place_anchor()
	var now := n.human.parts_in(anchor.global_transform)
	from = Limp.read(n.human.sk, now)
	n.human.attach(anchor)
	n.human.pose.in_frame = Limp.build(n.human.sk, from)
	n.lies_in = null
	n.lies_at = ""
	n.human.visible = true
	n.hold(true)
	lift = 0.0
	Sfx.at(Sfx.rand("step", 6), p.global_position, -6.0, 0.7, 4.0)
	Game.crime(0.35, p.global_position)


func _place_anchor() -> void:
	var yaw := p.body_yaw if p.cam.outside() else p.cam.yaw
	anchor.global_transform = Transform3D(Basis(Vector3.UP, yaw), p.get_global_transform_interpolated().origin)


func _process(dt: float) -> void:
	_mind_lids()
	if who and is_instance_valid(who):
		_place_anchor()
		var own := not p.cam.outside() # from the carrier's own eyes the body sits lower and further out, clear of the view
		var to := Limp.shoulder(Vector3(0.38, 1.30, 0.06) if own else Vector3(0.24, 1.50, 0.0), sin(p.stride * PI), absf(sin(p.stride * PI)) * 0.02)
		if heave >= 0.0: # a dip, back, and then over the head and out
			var k := clampf(heave / HEAVE, 0.0, 1.0)
			to.hip += Vector3(-0.10, -0.14, 0.18) * sin(minf(1.0, k * 1.8) * PI) + Vector3(-0.14, 0.24, -0.62) * smoothstep(0.45, 1.0, k)
			to = Limp.turned(to, -0.9 * smoothstep(0.35, 1.0, k))
		to = Limp.sided(who.human.sk, to)
		if who.tied:
			to = Limp.bound(who.human.sk, to, 0.02)
			if who.awake: # wriggles
				var tk := Time.get_ticks_msec() * 0.001
				to.hip += Vector3(sin(tk * 7.0) * 0.012, absf(sin(tk * 5.3)) * 0.015, 0)
				for q: String in ["Lc", "Rc"]:
					to[q] = ((to[q] as Vector3).normalized() + Vector3(0, 0, sin(tk * 8.0) * 0.35)).normalized()
		who.human.pose.in_frame = Limp.build(who.human.sk, Limp.blend(from, to, smoothstep(0.0, 1.0, lift)))
	if thing and is_instance_valid(thing):
		_place_anchor()
		var own := not p.cam.outside()
		var tall := thing.size.y * 0.5
		var to := Transform3D(Basis(Vector3.RIGHT, -0.10), Vector3(0, (maxf(1.02, 1.43 - tall) if own else 1.12 - maxf(0.0, tall - 0.30) * 0.8) + absf(sin(p.stride * PI)) * 0.02, -(0.42 + thing.size.z * 0.5) - (0.10 if own else 0.0)))
		if thing.id == "old_tyre":
			to.basis = Basis(Vector3.RIGHT, 1.2)
		if heave >= 0.0: # back over the shoulder, then out
			var k := heave / 0.20
			to.origin += Vector3(0, 0.34, 0.16) * sin(minf(1.0, k * 1.3) * PI * 0.5) + Vector3(0, 0, -0.35) * smoothstep(0.6, 1.0, k)
		thing.transform = (from.t as Transform3D).interpolate_with(to, smoothstep(0.0, 1.0, lift))
	for e: Dictionary in laying.duplicate():
		if e.has("junk"):
			if not is_instance_valid(e.junk) or e.junk.lies_in == null:
				laying.erase(e)
				continue
			e.t = minf(1.0, e.t + dt / 0.45)
			var w := smoothstep(0.0, 1.0, e.t)
			e.junk.transform = (e.from as Transform3D).interpolate_with(e.to, w)
			e.junk.position.y += sin(e.t * PI) * 0.35
			e.junk.inner.scale = Vector3.ONE.lerp(Vector3(1.0, e.squash, 1.0), w)
			if e.t >= 1.0:
				laying.erase(e)
				var snd: Array = Junk.KINDS[e.junk.id].snd
				Sfx.at(snd[0], e.junk.global_position, float(snd[1]) - 3.0, snd[2], 5.0)
			continue
		if not is_instance_valid(e.who) or not is_instance_valid(e.who.lies_in):
			laying.erase(e)
			continue
		e.t = minf(1.0, e.t + dt / 0.7)
		var n: Npc = e.who
		var pose := Limp.blend(e.from, e.to, smoothstep(0.0, 1.0, e.t))
		pose.hip += Vector3.UP * sin(e.t * PI) * float(e.high) # over the side, then down
		n.human.pose.in_frame = Limp.build(n.human.sk, pose)
		if e.t >= 1.0:
			laying.erase(e)
			Sfx.at(Sfx.rand("bodyfall", 3), n.lies_in.global_position, -4.0, 0.95, 5.0)


## Shuts what was left open on a car that drives off, and hides who lies under a closed lid.
func _mind_lids() -> void:
	for v: Variant in ajar.duplicate():
		if not is_instance_valid(v):
			ajar.erase(v)
			continue
		if v.d.has("cargo") and _is_open({"node": v, "parts": v.visual.doors().names(["trunk", "hatch", "gate", "roll"]).slice(0, 1)}) and not _things(v, "back").is_empty(): # nobody shuts the back of a loaded truck but the driver
			if pace(v) > 4.0 and not v.ghost:
				spill_cd -= get_process_delta_time()
				if spill_cd <= 0.0:
					spill_cd = 2.2
					_spill(v, "back")
			continue
		if v == p.car or pace(v) > 1.5:
			v.visual.doors().shut_all()
			_lamp(v, false)
		if v.visual.parts.shell == null:
			ajar.erase(v)
	for j in Junk.all:
		if is_instance_valid(j) and j.lies_in and is_instance_valid(j.lies_in) and j.lies_at == "back":
			j.visible = _seen_in(j.lies_in)
	for n in Game.world.crowd.npcs:
		if is_instance_valid(n) and n.lies_in and is_instance_valid(n.lies_in) and n.lies_at == "back":
			n.human.visible = _seen_in(n.lies_in)


static func _seen_in(v: Node3D) -> bool:
	return v.shown() if v is Dumpster else v.d.parts.is_empty() or (v.visual.parts != null and v.visual.parts.shell != null) or v.d.parts[0].kind == "hatch"


func drop() -> void:
	if thing:
		var j := thing
		thing = null
		heave = -1.0
		if is_instance_valid(j):
			j.release(p.forward() * 0.8 + p.velocity * 0.3, Vector3.ZERO, false)
	if who == null:
		return
	var n := who
	who = null
	heave = -1.0
	if not is_instance_valid(n) or n.human.rag.is_empty():
		return
	n.hold(false)
	n.down_age = 0.0
	n.human.release(p.forward() * 1.1 + Vector3.UP * 0.2) # set down in front, not on the player's feet
	Sfx.at(Sfx.rand("bodyfall", 3), p.global_position, -8.0, 0.9, 4.0)


func _load(at: Dictionary) -> void:
	var no := _free_place(at)
	if no < 0:
		return
	if not _is_open(at):
		_open(at, true)
	var n := who
	who = null
	_lay(n, at, no)
	if at.where != "bed":
		Game.crime(0.25, p.global_position)


## Puts a body in a place in something, from wherever it is now.
func _lay(n: Npc, at: Dictionary, no: int) -> void:
	var v: Node3D = at.node
	n.hold(true)
	if v is Vehicle:
		Tarp.off(v)
	n.lies_in = v
	n.lies_at = at.where
	n.lies_no = no
	n.set_meta("loaded", true) # Danny leaves them alone from now on
	var now := Limp.read(n.human.sk, n.human.parts_in(v.get_global_transform_interpolated()))
	n.human.attach(v)
	n.human.pose.in_frame = Limp.build(n.human.sk, now)
	laying.append({"who": n, "from": now, "to": Limp.fit(n.human.sk, pose_at(n, places(v, at.where)[no], no), room_of(v, at.where)), "t": 0.0, "high": 0.18 if at.where == "bed" else 0.10 if at.where in ["seat", "front"] else 0.42})


## The walls a body has to stay inside of: where they are at the belt line and, with a t in front, under the roof.
static func room_of(v: Node3D, where: String) -> Dictionary:
	if where == "pillion": # nothing round them but air
		return {"x0": -2.0, "x1": 2.0, "z0": -2.0, "z1": 2.0, "y0": 0.2, "y1": 9.0}
	var b := box_of(v, where)
	if v is Wagon:
		return {"x0": -b[0], "x1": b[0], "z0": b[2], "z1": b[3], "y0": b[1], "y1": 9.0}
	if v is Dumpster:
		return {"x0": -b[0], "x1": b[0], "z0": b[2], "z1": b[3], "y0": b[1] - 0.02, "y1": 1.42}
	var d: Dictionary = v.d
	if where == "bed":
		return {"x0": -b[0], "x1": b[0], "z0": b[2], "z1": b[3], "y0": b[1], "y1": 9.0}
	var belt: float = d.belt
	var roof: float = float(d.height) - 0.08
	var low: float = float(d.glass_half[0]) - 0.07
	var top: float = float(d.glass_half[1]) - 0.06
	if where == "back":
		if d.has("cargo"):
			return {"x0": -b[0], "x1": b[0], "z0": b[2], "z1": b[3], "y0": b[1], "y1": float(d.cargo[4]) - 0.12}
		b[0] = maxf(b[0], float(d.half_width) - 0.15) # behind the lining and the back seat nobody sees an elbow
		b[2] -= 0.30 if b[3] - b[2] < 0.8 else 0.0
		if d.lid:
			return {"x0": -b[0], "x1": b[0], "z0": b[2], "z1": b[3], "y0": b[1], "y1": belt + 0.01}
		return {"x0": -b[0], "x1": b[0], "z0": b[2], "z1": b[3], "y0": b[1], "y1": roof, "belt": belt, "tx0": -minf(b[0], top), "tx1": minf(b[0], top), "tz1": minf(b[3], float(d.roof[1]) - 0.05)}
	var floor_: float = float(d.rock) + 0.10
	if where == "seat":
		var back: float = float(d.bench[1]) + 0.36
		return {"x0": -low, "x1": low, "z0": float(d.passenger[2]) + 0.22, "z1": back, "y0": floor_, "y1": roof, "belt": belt, "tx0": -top, "tx1": top, "tz1": minf(back, float(d.roof[1]) + 0.05)}
	var seat: float = d.passenger[2]
	var dash := maxf(seat - 1.05, float(d.windshield[0]) + 0.10)
	return {"x0": -0.24, "x1": low, "z0": dash, "z1": seat + 0.42, "y0": floor_, "y1": roof, "belt": belt, "tx0": -0.24, "tx1": top, "tz0": maxf(dash, float(d.windshield[2]) + 0.05)}


## How somebody lies in one of the places.
static func pose_at(n: Npc, e: Dictionary, no: int) -> Dictionary:
	var pose: Dictionary
	match e.how:
		"flat": pose = Limp.flat(e.hip, no, e.tight)
		"curl": pose = Limp.curled(e.hip, no)
		"well": pose = Limp.flat(e.hip, no, true)
		"slump": pose = Limp.slumped(e.hip, no, e.low)
		"drape": pose = Limp.shoulder(e.hip, 0.0, 0.0)
		_: pose = Limp.on_seat(e.hip, no)
	if e.flip: # the other way round on the seat, still facing forward
		for k: String in Limp.PARTS:
			pose[k] = (pose[k] as Vector3) * Vector3(-1, 1, 1)
		var was := pose.duplicate()
		for k: String in ["u", "f", "t", "c"]:
			pose["L" + k] = was["R" + k]
			pose["R" + k] = was["L" + k]
	if n.tied:
		return Limp.turned(Limp.bound(n.human.sk, Limp.sided(n.human.sk, pose)), float(e.yaw))
	return Limp.turned(Limp.sided(n.human.sk, pose), float(e.yaw) + (randf_range(-0.07, 0.07) if e.how == "flat" else 0.0))
