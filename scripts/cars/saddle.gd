class_name Saddle extends Node
## What Nick does on a motorcycle besides steering it: hitting whoever is beside him, taking a bag in passing, coming off, and standing it up again.
const ONE_HAND := ["crowbar", "knuckles", "iron", "chain"]
const SIDE := 1.75                         # metres out to the side an arm gets to
const SWING := 0.42
var p: Player
var swing := -1.0
var side := 1.0
var hit := false
var grabbing := false
var who: Npc                               # beside him now
var down: Bike                             # lying within reach
var heave := 0.0
var spill := 0.0                           # seconds until he lies still after coming off
var spill_v := 0.0


func _init(player: Player) -> void:
	p = player


func _physics_process(dt: float) -> void:
	if spill > 0.0:
		spill -= dt
		if spill <= 0.0 and Rooftops.me and p.state == Player.State.FOOT:
			Rooftops.me.daze = clampf(spill_v * 0.09, 0.5, 1.8)
			p.velocity = Vector3.ZERO


# ---------------------------------------------------------------- in the saddle

func mount(b: Bike, held: String) -> void:
	swing = -1.0
	who = null
	if not b.thrown.is_connected(_thrown):
		b.thrown.connect(_thrown)
	p.body.tool(false)
	p.weapon = ""
	p.armed = false
	weapon = held if held in ONE_HAND else ""
	if weapon == "": # what he carries for it
		for q: String in Arms.own().carry:
			if q in ONE_HAND:
				weapon = q
var weapon := ""


func unmount(b: Bike) -> void:
	b.drop_rider(p.body)
	p.body.busy.clear()
	p.body.tool(false)
	swing = -1.0
	who = null
	if b.thrown.is_connected(_thrown):
		b.thrown.disconnect(_thrown)


func ride(b: Bike, dt: float) -> void:
	who = _beside(b)
	if absf(b.speed) < 1.2:
		var t := b.truck_ahead()
		if t:
			p.prompt = "Roll it in the back"
			p.prompt_action = "shove"
			if Input.is_action_just_pressed("shove"):
				p._exit_car()
				b.roll_in(t)
				return
	if absf(b.speed) < 5.0 and _door(b):
		return
	if swing >= 0.0:
		swing += dt / SWING
		if swing > 0.45 and not hit:
			hit = true
			_land(b)
		if swing >= 1.0:
			swing = -1.0
			p.body.busy.clear()
			if not grabbing:
				p.body.tool(false)
		return
	if who and bag(who):
		p.prompt = "Grab their bag"
		p.prompt_action = "shove"
		if Input.is_action_just_pressed("shove"):
			_start(b, true)
			return
	if Input.is_action_just_pressed("punch"):
		_start(b, false)


## A door for people is wide enough, if somebody pushes it open.
func _door(b: Bike) -> bool:
	var nose := b.global_position - b.global_basis.z * 0.9
	for d in WalkDoor.all:
		if d.open or not d.is_visible_in_tree():
			continue
		var l := d.to_local(nose)
		if absf(l.y) > 1.2 or absf(l.x) > d.wide * 0.5 + 0.2 or absf(l.z) > 1.7 or absf(b.global_basis.z.dot(d.global_basis.z)) < 0.6:
			continue
		var no: String = d.locked.call() if d.locked.is_valid() else ""
		if no != "":
			if no != "-":
				p.prompt = no
				p.prompt_action = ""
			return no != "-"
		p.prompt = "Push the door open"
		p.prompt_action = "shove"
		if Input.is_action_just_pressed("shove"):
			d.swing(d.to_local(b.global_position).z)
		return true
	return false


func _start(b: Bike, grab_: bool) -> void:
	grabbing = grab_
	hit = false
	swing = 0.0
	side = 1.0
	if who:
		side = signf(b.to_local(who.global_position).x)
	else:
		var o := _bike_beside(b)
		if o:
			side = signf(b.to_local(o.global_position).x)
	if not grabbing and weapon != "" and side > 0.0: # it sits in the right hand
		p.body.tool(weapon)
	p.body.busy = {"R" if side > 0.0 else "L": true}


## People on foot who carry something worth taking.
static func bag(n: Npc) -> bool:
	return n.role == "ped" and not n.has_meta("bag_gone") and not n.tied and hash(n.get_instance_id()) % 3 == 0 and n.state not in [Npc.S.DOWN, Npc.S.DRIVE]


func _beside(b: Bike) -> Npc:
	var best: Npc = null
	var gap := 9.0
	for n in Game.world.crowd.npcs:
		if not is_instance_valid(n) or n.state in [Npc.S.DOWN, Npc.S.DRIVE] or n.guest or not n.visible or Sidekick.is_him(n) or n.global_position.distance_squared_to(b.global_position) > 9.0 or not Haul.same_floor(n.global_position, b.global_position):
			continue
		var l := b.to_local(n.global_position)
		var ahead := l.z + clampf(b.speed, 0.0, 16.0) * 0.10 # by the time the arm is out
		if absf(l.x) < SIDE and absf(l.x) > 0.25 and ahead > -1.5 and ahead < 1.0 and absf(l.x) < gap:
			gap = absf(l.x)
			best = n
	return best


func _bike_beside(b: Bike) -> Bike:
	for v in Game.world.traffic.cars:
		if is_instance_valid(v) and v is Bike and v != b and not v.fallen and v.driver is Npc:
			var l := b.to_local(v.global_position)
			if absf(l.x) < SIDE + 0.5 and absf(l.z) < 1.5:
				return v
	return null


func _land(b: Bike) -> void:
	if who == null or not is_instance_valid(who):
		var o := _bike_beside(b)
		if o and not grabbing:
			o.go_down(-signf(o.to_local(b.global_position).x))
			Sfx.at(Sfx.rand("punch", 10), o.global_position, 0.0)
			Game.crime(0.6, o.global_position)
			p.cam.shake(0.3)
		return
	if grabbing:
		_take_bag(who)
		return
	var fast := clampf(absf(b.speed) / 14.0, 0.0, 1.0)
	var hard := randf_range(15.0, 21.0) * (1.0 + 1.1 * fast) * (float(Arms.LIST[weapon].hurt) if weapon != "" and side > 0.0 else 1.0)
	var from := b.global_position - b.global_basis.z * -0.8
	who.take_hit(hard, from, false, fast > 0.6, weapon != "" and side > 0.0, "hook" if side < 0.0 else "over")
	p.cam.shake(0.26 + 0.2 * fast)
	Game.freeze_frame(0.045)


func _take_bag(n: Npc) -> void:
	n.set_meta("bag_gone", true)
	var money := randi_range(3, 14) * 5
	Save.cash += money
	Sfx.at("clank", n.global_position + Vector3.UP, -18.0, 1.8, 4.0)
	Game.notice.emit("A bag. $%d in it" % money)
	Game.crime(0.45, n.global_position)
	n.stagger(0.7)
	n.panic(0.8)
	p.cam.shake(0.15)


## The arm that is out, over the hand on the bars. After the bike has placed everybody.
func arm(b: Bike) -> void:
	if swing < 0.0:
		return
	var s := "R" if side > 0.0 else "L"
	var k := smoothstep(0.0, 0.40, swing) * (1.0 - smoothstep(0.60, 1.0, swing))
	var back := sin(clampf(swing / 0.45, 0.0, 1.0) * PI) * 0.35 * float(not grabbing)
	var sh: float = float(b.d.driver[1]) + 0.55 - float(p.body.position.y)
	var rest := Vector3(side * 0.25, sh - 0.35, -0.35)
	var out := Vector3(side * 0.74, sh - (0.20 if grabbing else 0.05), -0.12 + back)
	p.body.arm(s, rest.lerp(out, k), 1.0, {"fist": 0.2 if grabbing and swing < 0.45 else 1.0, "dir": Vector3(side * 0.9, 0.05, -0.35), "palm": Vector3(0, -1, 0), "pole": Vector3(side * 0.5, -0.8, 0.3)})


# ---------------------------------------------------------------- coming off

func _thrown(vel: Vector3) -> void:
	if not Bike.of(p.car):
		return
	var b: Bike = p.car
	var sp := vel.length()
	var ahead := vel.normalized() if sp > 1.0 else -b.global_basis.z
	p.release_car()
	b.engine_on = false
	var at := b.global_position + ahead * 0.5 + Vector3.UP * 0.35
	var q := PhysicsRayQueryParameters3D.create(b.global_position + Vector3.UP * 0.8, at + Vector3.UP * 0.5 + ahead * 0.35, 1 | 2, [b.get_rid(), p.get_rid()])
	if not p.get_world_3d().direct_space_state.intersect_ray(q).is_empty(): # against a wall there is no going over the bars
		at = b.global_position + Vector3.UP * 0.35 - ahead * 0.3
		ahead = -ahead * 0.3
	p.global_position = at
	p.reset_physics_interpolation()
	p.collision_layer = 8
	p.collision_mask = 1 | 2 | 4 | Player.UNDER
	p.state = Player.State.FOOT
	p.add_collision_exception_with(b)
	_apart(b)
	p.cam.leave_car(b)
	p.knock = ahead * minf(sp, 13.0) * 0.85
	p.fall = -clampf(sp * 0.16, 0.6, 2.4)
	p.since_hurt = 0.0
	p.cam.shake(clampf(sp * 0.07, 0.2, 1.1))
	p.cam.kick(Vector3(-0.30, 0.15, 0.40) * clampf(sp / 13.0, 0.25, 1.0))
	Sfx.at(Sfx.rand("bodyfall", 3), p.global_position, -1.0)
	if sp > 6.0:
		Sfx.voice("hurt", Player.VOICE, p.global_position, -5.0, 0.08)
		p.hurt(minf(minf((sp - 5.0) * 2.0, 45.0), maxf(0.0, p.hp - 8.0))) # it hurts, and never more than that
	spill = 0.75
	spill_v = sp


func _apart(b: Bike) -> void:
	await get_tree().create_timer(1.2).timeout
	if is_instance_valid(b) and is_instance_valid(p):
		p.remove_collision_exception_with(b)


## On foot behind a truck with one in the back. True when it has his attention.
func unload() -> bool:
	if p.haul.who or p.haul.thing or not p.can_act():
		return false
	for v: Variant in Game.world.traffic.cars:
		if not is_instance_valid(v) or not v is Bike or not is_instance_valid(v.aboard) or v.rolled < 1.0 or v.aboard.linear_velocity.length() > 0.5:
			continue
		var l: Vector3 = v.aboard.to_local(p.global_position)
		var to: Vector3 = v.aboard.global_position - p.global_position
		if absf(l.x) < 1.2 and l.z > float(v.aboard.d.length) * 0.5 - 0.2 and l.z < float(v.aboard.d.length) * 0.5 + 1.9 and Haul.same_floor(v.global_position, p.global_position) and Vector3(to.x, 0, to.z).normalized().dot(p.forward()) > 0.3:
			p.prompt = "Roll the motorcycle out"
			p.prompt_action = "shove"
			if Input.is_action_just_pressed("shove"):
				p.global_position += v.aboard.global_basis.x * 1.1
				v.roll_out()
			return true
	return false


# ---------------------------------------------------------------- beside one that lies down

## E stands it up. True when it has his attention.
func lift(b: Bike, dt: float) -> bool:
	p.prompt = "Hold to pick it up"
	if Input.is_action_pressed("interact") and p.can_act():
		heave += dt / (0.5 + b.mass / 380.0)
		p.progress = heave
		p.bend = maxf(p.bend, 0.5)
		if heave >= 1.0:
			heave = 0.0
			p.progress = 0.0
			b.pick_up()
			Sfx.voice("effort", Player.VOICE, p.global_position + Vector3.UP * 1.4, -9.0)
	else:
		heave = maxf(0.0, heave - dt * 2.0)
		p.progress = heave
	return true
