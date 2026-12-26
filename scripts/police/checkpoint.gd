class_name Checkpoint extends Node3D
## Two police cars, cones and flares across a street, with one lane left open. Whoever stops is looked over by an officer with a flashlight;
## a closed trunk is opened only when something makes him wonder. Driving through without stopping brings the whole lot along.
const STOP := 9.5                         # metres from the middle within which a car has to stand
const TALK := "OFFICER"
var police: Police
var way := Vector3.RIGHT                  # drivers going this way have the open lane on their own side
var opts := {}                            # strict: every trunk is opened; ours: they answer to Costa; fixed: the story put it here
var live := false
var spent := false                        # it broke up to give chase
var seen := false                         # known on the map
var state := "wait"
var from := 0.0                           # the side the player came from
var fast := 0.0                           # how fast they came up
var timer := 0.0
var spot := 0                             # where the officer is on his round
var cleared := false
var noticed := false                      # the player was seen driving up
var age := 0.0
var cars: Array[Vehicle] = []
var men: Array[Npc] = []
var torch: SpotLight3D
var bits: Array[Node3D] = []
var checked: Vehicle
signal passed
signal caught(what: String)


func setup(u: Police, at: Vector3, dir: Vector3, o := {}) -> void:
	police = u
	way = dir
	opts = o
	position = at
	process_physics_priority = 2 # after the player, whose prompt starts empty in every step


func side() -> Vector3:
	return way.cross(Vector3.UP)


func along(p: Vector3) -> float:
	return (p - global_position).dot(way)


func across(p: Vector3) -> float:
	return (p - global_position).dot(side())


# ---------------------------------------------------------------- putting it up

func _up() -> void:
	live = true
	var tr := Game.world.traffic
	var s := side()
	for o: Vehicle in tr.cars.duplicate():
		if is_instance_valid(o) and absf(along(o.global_position)) < 20.0 and absf(across(o.global_position)) < 7.0 and not (o.keep or o.is_player or o.hitched or o.is_police):
			tr.remove(o)
	tr.reserved.append(global_position + s * 4.8 + way * 7.0)
	tr.reserved.append(global_position - s * 4.8)
	tr.reserved.append(global_position + s * 4.8 - way * 6.0)
	var there := Law.me != null and Law.me.ups.has(Law.key(self)) and Law.me.near(global_position) != 0 # another PC has them standing there already
	for e: Array in [] if there else [[-s * 3.35, s.rotated(Vector3.UP, 0.35)], [s * 5.0 + way * 8.5, way]]:
		var spot: Vector3 = global_position + e[0]
		if tr.cars.any(func(o: Variant) -> bool: return is_instance_valid(o) and o.is_police and o.global_position.distance_to(spot) < 2.5): # left standing from the last time
			for o: Vehicle in tr.cars:
				if is_instance_valid(o) and o.is_police and not o.ghost and o not in cars and o.global_position.distance_to(spot) < 2.5:
					cars.append(o)
			continue
		var v := police.make_unit("marked", Transform3D(Basis.looking_at(e[1]), global_position + e[0] + Vector3.UP * 0.05))
		v.keep = true
		v.locked = true
		v.lights_on = true
		v.police_lights = true
		v.hold()
		cars.append(v)
	for e: Array in [] if there else [[s * 4.6 - way * 1.2, true], [-s * 0.75 + way * 3.2, false]]:
		var n := Game.world.crowd.spawn_at(Crowd.COP, "cop", global_position + e[0] + Vector3.UP * 0.05)
		n.keep = true
		_stand(n)
		n.facing = atan2(way.x, way.z)
		n.rotation.y = n.facing
		men.append(n)
		if e[1]:
			torch = SpotLight3D.new()
			torch.light_color = Color(1.0, 0.95, 0.82)
			torch.light_energy = 7.0
			torch.spot_range = 13.0
			torch.spot_angle = 17.0
			torch.light_volumetric_fog_energy = 1.4
			torch.position = Vector3(0.22, 1.25, -0.35)
			torch.rotation.x = -0.25
			n.add_child(torch)
	for e: float in [-1.0, 1.0]: # both ends of the narrow part
		for i in 5:
			_cone(global_position + way * e * (4.5 + i * 3.2) + s * (0.15 - 0.5 * i))
		for i in 3:
			_cone(global_position + way * e * (5.0 + i * 3.4) + s * (3.95 + 0.3 * i))
		_flare(global_position + way * e * 19.0 - s * 1.6)
		_flare(global_position + way * e * 23.0 + s * 4.6)
	if Law.me and not there:
		Law.me.went_up(self)


func _down() -> void:
	live = false
	if Law.me and Law.me.leave_to(self):
		men.clear()
		cars.clear()
	elif Law.me:
		men.assign(men.filter(func(q: Variant) -> bool: return is_instance_valid(q) and not q.ghost))
		cars.assign(cars.filter(func(q: Variant) -> bool: return is_instance_valid(q) and not q.ghost))
	for x: Array in [cars, men, bits]:
		for q: Variant in x:
			if not is_instance_valid(q):
				continue
			if q is Vehicle:
				if q.is_player or q.hitched or q.ai:
					continue
				Game.world.traffic.remove(q)
			else:
				if q is Npc:
					Game.world.crowd.npcs.erase(q)
				q.queue_free()
	cars.clear()
	men.clear()
	bits.clear()
	torch = null
	_reset()


func _reset() -> void:
	state = "wait"
	cleared = false
	noticed = false
	fast = 0.0
	from = 0.0


func _stand(n: Npc) -> void:
	if n.state in [Npc.S.WALK, Npc.S.WAIT]:
		n.state = Npc.S.WAIT
		n.timer = 1e9


static var cone_mesh: Mesh
func _cone(at: Vector3) -> void:
	if cone_mesh == null:
		var k := Kit.new()
		var red := Props.enamel(Color(0.85, 0.16, 0.02), 0.3)
		k.box(Props.rubber(), Vector3(-0.19, 0, -0.19), Vector3(0.38, 0.03, 0.38))
		k.tube(red, PackedVector3Array([Vector3(0, 0.03, 0), Vector3(0, 0.30, 0)]), 0.13, 10, Color.WHITE, 0.085)
		k.tube(Props.white(), PackedVector3Array([Vector3(0, 0.30, 0), Vector3(0, 0.46, 0)]), 0.086, 10, Color.WHITE, 0.06)
		k.tube(red, PackedVector3Array([Vector3(0, 0.46, 0), Vector3(0, 0.68, 0)]), 0.06, 10, Color.WHITE, 0.025, true)
		cone_mesh = k.mesh()
	var b := RigidBody3D.new()
	b.mass = 2.5
	b.collision_layer = 16
	b.collision_mask = 1 | 2 | 16
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(0.36, 0.66, 0.36)
	cs.shape = box
	cs.position.y = 0.33
	b.add_child(cs)
	var mi := MeshInstance3D.new()
	mi.mesh = cone_mesh
	mi.visibility_range_end = 110.0
	b.add_child(mi)
	Game.world.add_child(b)
	b.global_position = at + Vector3.UP * 0.03
	b.reset_physics_interpolation()
	bits.append(b)


func _flare(at: Vector3) -> void:
	var n := Node3D.new()
	var k := Kit.new()
	k.tube(Mat.emissive(Color(1.0, 0.16, 0.08), 9.0), PackedVector3Array([Vector3(-0.12, 0.05, 0), Vector3(-0.02, 0.06, 0)]), 0.022, 6)
	k.tube(Props.red(), PackedVector3Array([Vector3(-0.02, 0.05, 0), Vector3(0.20, 0.03, 0)]), 0.016, 6)
	k.commit(n, "flare", false, 160.0)
	var l := OmniLight3D.new()
	l.light_color = Color(1.0, 0.18, 0.10)
	l.light_energy = 3.2
	l.omni_range = 7.0
	l.light_volumetric_fog_energy = 2.0
	l.position = Vector3(-0.12, 0.35, 0)
	l.name = "light"
	n.add_child(l)
	Game.world.add_child(n)
	n.global_position = at + Vector3.UP * 0.02
	bits.append(n)


# ---------------------------------------------------------------- the traffic

## How fast an ordinary driver may go here. In the closed lane they turn round.
static func guide(d: TrafficDriver) -> float:
	var top := 99.0
	for c in Game.world.police.checks:
		if not is_instance_valid(c) or not c.live or c.spent:
			continue
		var p := d.v.global_position
		var a: float = -c.along(p) * signf(d.heading.dot(c.way)) if absf(d.heading.dot(c.way)) > 0.7 else 1e9
		if absf(c.across(p)) > 8.0 or a > 46.0 or a < -10.0:
			continue
		if d.heading.dot(c.way) > 0.0:
			top = minf(top, 3.2 if a < 14.0 else 8.0)
		elif a > 22.0 and d.path.is_empty(): # back the way they came
			var h := -d.heading
			var turn_: Vector3 = p + d.heading * 3.0
			d.path = [d._lane(turn_, d.heading).lerp(d._lane(turn_, h), 0.5) + d.heading * 4.0, d._lane(p + h * 8.0, h)]
			d.heading = h
			d.planned = Vector3.INF
	return top


# ---------------------------------------------------------------- the player

## With others about: whether the officers answer to this PC, and are all right. They are asked for when this player drives up.
func _ours(gap: float) -> bool:
	Law.me.staff(self)
	if men.is_empty():
		return false
	for n in men:
		if is_instance_valid(n) and n.state == Npc.S.DOWN and (n.ghost or n.has_meta("by")): # somebody else has seen to that
			Law.me._over(self)
			Law.me.net.tell(0, "check spent", [Law.key(self)])
			return false
	if men.any(func(n: Variant) -> bool: return is_instance_valid(n) and n.ghost):
		if gap < 60.0:
			for q: Variant in men + cars:
				if is_instance_valid(q) and q.ghost:
					Law.me.net.share.want(q, "check")
		return false
	if state == "wait":
		for n in men:
			if is_instance_valid(n) and n.state == Npc.S.WALK and n.pace != 2.1:
				_stand(n)
	return true


func _physics_process(dt: float) -> void:
	if not Game.playing() or Game.player() == null:
		return
	age += dt
	var p := Game.player()
	var at := p.where()
	var gap := at.distance_to(global_position)
	if not live:
		if gap < 165.0 and not spent:
			_up()
		return
	if gap > 185.0:
		_down()
		return
	for b in bits:
		if is_instance_valid(b) and b.has_node("light"):
			b.get_node("light").light_energy = 3.0 + sin(age * 31.0 + b.position.x) * 0.7 + sin(age * 53.0) * 0.5
	if spent:
		return
	if Law.me and not _ours(gap):
		return
	if not seen and gap < 85.0 and police._open(at, global_position + Vector3.UP):
		seen = true
	for n in men:
		if not is_instance_valid(n) or n.state == Npc.S.DOWN: # nobody knocks one of them down and drives on
			_break_up("")
			return
	if p.car == null:
		_on_foot(p, gap)
		return
	var v := p.car
	var a := along(at)
	var near := absf(across(at)) < 7.0
	if near and gap < 60.0 and state == "wait" and not cleared:
		var towards := -signf(a) * v.linear_velocity.dot(way)
		if from == 0.0 and gap > 6.0:
			from = signf(a)
		if gap > STOP and gap < 34.0:
			fast = maxf(fast, towards)
		if towards > 3.0 and gap < 50.0 and not v.is_police:
			noticed = true
		elif noticed and towards < -4.0 and gap > STOP + 2.0:
			noticed = false
			_turned(p)
	elif gap > 62.0 or not near:
		if gap > 62.0:
			_reset()
		elif noticed and gap > 26.0:
			noticed = false
			_turned(p)
	if cleared or not near:
		return
	if Game.wanted > 0 and gap < 30.0 and not police.fooled():
		_break_up("")
		return
	if state != "go" and from != 0.0 and signf(a) != from and absf(a) > 4.5 and gap < 22.0: # straight through
		_break_up("ran")
		return
	if v.is_police and Badge.here() and state in ["wait", "badge"]:
		if state == "badge":
			Badge.me.check_talk(self, v, gap, a, dt)
			return
		if Badge.me.at_check(self, v, absf(a)):
			return
	match state:
		"wait":
			if absf(a) < STOP and v.linear_velocity.length() < 1.2:
				if v.is_police:
					if Badge.here(): # the car is right, and the man in it isn't
						Badge.me.wonder(0.35)
						Game.shout(men[0], Badge.COP.hat.pick_random(), 2.4, TALK)
						cleared = true
						state = "go"
						return
					_clear(true)
					return
				state = "walk"
				spot = 0
				checked = v
				timer = 0.0
				Sfx.at("step_1", men[0].global_position, -8.0)
				Game.shout(men[0], Npc.LINES.check.pick_random(), 2.4, TALK)
			elif absf(a) < 24.0 and v.linear_velocity.length() < 9.0 and p.prompt == "":
				p.prompt = "Stop at the officer"
				p.prompt_action = ""
		"walk":
			_round(p, v, dt)
		"open":
			_search(p, v, dt)


func _on_foot(p: Player, gap: float) -> void:
	if gap < 20.0 and Game.wanted == 0 and (p.haul.who != null or p.arms.showing() and not (Badge.uniform() and p.weapon == "revolver")) and police._sees(men[0].global_position, 20.0):
		men[0].say("cop")
		Game.add_heat(1.5 if p.haul.who else 0.6)
	if Game.wanted > 0 and gap < 40.0 and police.sees_player:
		_break_up("")
	elif state in ["walk", "open"] and gap > 14.0: # left the car standing there
		_reset()
		_post(men[0])


## One look round the car: along the driver's side, behind it, and up the other side.
func _round(p: Player, v: Vehicle, dt: float) -> void:
	timer += dt
	if v.linear_velocity.length() > 2.2:
		_break_up("ran")
		return
	if p.prompt == "":
		p.prompt = "Wait"
		p.prompt_action = ""
	var hw: float = v.d.half_width + 0.85
	var end: float = v.d.length * 0.5 + 0.9
	var stops := [Vector3(-hw, 0, float(v.d.driver[2])), Vector3(-hw, 0, end * 0.6), Vector3(0.2, 0, end + (v.hitch.load.d.length + 0.6 if v.hitch and v.hitch.load else 0.0)), Vector3(hw, 0, end * 0.5)]
	var at := v.to_global(stops[spot])
	_walk(men[0], at)
	_shine(v.to_global(Vector3(0, float(v.d.belt), (stops[spot] as Vector3).z * 0.7)))
	if Vector2(at.x - men[0].global_position.x, at.z - men[0].global_position.z).length() > 1.0 and timer < 3.6:
		return
	timer = 0.0
	spot += 1
	if spot < stops.size():
		return
	if opts.has("ours"): # these two are on somebody's payroll
		Game.shout(men[0], opts.ours, 2.6, TALK)
		_break_up("ours")
		return
	var sure := trouble(v)
	if sure != "":
		_break_up(sure)
		return
	var why := suspicious(v)
	if (why != "" and not (Badge.uniform() and why != "noise")) or opts.get("strict", false):
		state = "open"
		timer = 0.0
		Game.shout(men[0], Npc.LINES.search.pick_random(), 2.4, TALK)
		return
	_clear()


func _search(p: Player, v: Vehicle, dt: float) -> void:
	timer += dt
	if v.linear_velocity.length() > 2.2:
		_break_up("ran")
		return
	p.prompt = "He wants to look in the back"
	p.prompt_action = ""
	var list: Array[Vehicle] = [v]
	if v.hitch and v.hitch.load:
		list.append(v.hitch.load)
	var last: Vehicle = list.back()
	var at := last.to_global(Vector3(0.3, 0, last.d.length * 0.5 + 0.9))
	_walk(men[0], at)
	_shine(last.to_global(Vector3(0, float(last.d.belt), last.d.length * 0.4)))
	if timer < 3.0:
		return
	var found := ""
	for c in list:
		if not c.d.has("hold"):
			continue
		if timer - dt < 3.0:
			p.haul.open_part(c, "trunk", true)
		if not p.haul._aboard(c, "back").is_empty():
			found = "tied" if p.haul._aboard(c, "back").any(func(n: Npc) -> bool: return n.tied) else "people"
		elif p.haul._things(c, "back").any(func(j: Junk) -> bool: return j.hot):
			found = "goods"
	if timer < 4.4:
		return
	if found != "":
		_break_up(found)
	else:
		_clear()


## What anybody can see at a glance, and arrests you for.
static func trouble(v: Vehicle) -> String:
	var h := Game.world.player.haul
	var u := Game.world.police
	for c: Vehicle in [v, v.hitch.load if v.hitch and v.hitch.load else null]:
		if c == null:
			continue
		for where: String in ["bed", "seat", "front", "pillion"]:
			if where == "bed" and Tarp.on(c):
				continue
			if not h._aboard(c, where).is_empty():
				return "tied" if h._aboard(c, where).any(func(n: Npc) -> bool: return n.tied) else "people"
			if h._things(c, where).any(func(j: Junk) -> bool: return j.hot):
				return "goods"
		if u.board.get(c.get_instance_id(), -1) == c.plate or (c.has_meta("hot") and c.get_meta("hot") == c.plate):
			return "car"
	return ""


## What makes him want to see the trunk.
func suspicious(v: Vehicle) -> String:
	if Sleepers.noise_in(v) or (v.hitch and v.hitch.load and Sleepers.noise_in(v.hitch.load)):
		return "noise"
	if v.hp < 45.0:
		return "damage"
	if v == Game.world.traffic.tow and Save.known > 0.5 and v.plate == 0:
		return "known"
	if fast > 13.5:
		return "fast"
	return ""


func _clear(quick := false) -> void:
	cleared = true
	state = "go"
	noticed = false
	if checked and is_instance_valid(checked):
		checked.visual.doors().shut_all()
	if quick and Badge.here():
		Badge.salute(men[0])
	Game.shout(men[0], Badge.COP.wave.pick_random() if quick and Badge.here() else "Evening, fellas." if quick else Npc.LINES.clear.pick_random(), 2.0, TALK)
	_post(men[0])
	passed.emit()


## Back to where he stood.
func _post(n: Npc) -> void:
	_walk(n, global_position + side() * 4.6 - way * 1.2)
	if torch:
		torch.rotation = Vector3(-0.25, 0, 0)
	for i in 30:
		await get_tree().create_timer(0.2).timeout
		if not is_instance_valid(n) or not is_inside_tree() or not live or state in ["walk", "open"] or n.state not in [Npc.S.WALK, Npc.S.WAIT]:
			return
		if Vector2(n.goal.x - n.global_position.x, n.goal.z - n.global_position.z).length() < 1.0:
			break
	_stand(n)


func _walk(n: Npc, at: Vector3) -> void:
	if n.state not in [Npc.S.WALK, Npc.S.WAIT]:
		return
	var off := Vector2(at.x - n.global_position.x, at.z - n.global_position.z).length()
	if off < 0.95:
		_stand(n)
		return
	n.state = Npc.S.WALK
	n.pace = 2.1
	n.goal = Vector3(at.x, n.global_position.y, at.z)


func _shine(at: Vector3) -> void:
	if torch and torch.global_position.distance_to(at) > 0.4:
		torch.look_at(at)


## Somebody who sees the lights and turns round gets one car sent after him, to have a look.
func _turned(p: Player) -> void:
	if p.car and p.car.is_police or Game.wanted > 0:
		return
	var u := police.spawn_unit(48.0, "marked")
	if u:
		(u.ai as PoliceDriver).curious = 28.0
		u.police_lights = false
		Game.notice.emit("They saw you turn round. A patrol car is coming to have a look")


func _break_up(what: String) -> void:
	if spent:
		return
	spent = true
	state = "over"
	if Law.me:
		Law.me.net.tell(0, "check spent", [Law.key(self)])
	caught.emit(what)
	var level := 3 if what == "tied" else 2
	Game.set_wanted(maxi(level, Game.wanted))
	police.last_seen = Game.player_pos()
	police.known = Game.player().car.get_instance_id() if Game.player().car else 0
	police.known_plate = Game.player().car.plate if Game.player().car else 0
	if what != "":
		Game.notice.emit({"ran": "You ran a checkpoint", "people": "He saw who you have back there", "tied": "He saw the rope", "goods": "He found the goods", "car": "They were looking for that car", "ours": "These two work for Costa", "badge": "They have a description of that uniform"}[what])
	if torch:
		torch.rotation = Vector3(-0.2, 0, 0)
	var first := true
	for n in men:
		if not is_instance_valid(n) or n.state == Npc.S.DOWN:
			continue
		n.keep = false
		if first:
			first = false
			n.state = Npc.S.PURSUE
			n.say("cop")
			continue
		for v in cars: # the other one takes a car
			if is_instance_valid(v) and v.driver == null and not v.is_player and v.hp > 0.0:
				v.locked = false
				n.ride(v)
				v.engine_on = true
				v.audio_on()
				v.make_spray()
				v.ai = PoliceDriver.new()
				v.ai.setup(v, police)
				v.add_child(v.ai)
				v.keep = false
				police.units.append(v)
				cars.erase(v)
				break
	for v in cars:
		if is_instance_valid(v):
			v.keep = false
