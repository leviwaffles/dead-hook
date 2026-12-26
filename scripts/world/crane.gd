class_name Crane extends Node3D
## The gantry crane on the pier: legs on rails, a trolley on the beam, and a grab on four cables. It lifts containers and cars, with
## whoever is in them. It works for the player in the seat, and for the crane man when he loads by himself.
const HIGH := 16.0                         # under the beam
const WEST := -86.0
const EAST := 92.0
const NORTH := Waterfront.WALL + 11.0
const SOUTH := Waterfront.QUAY + 14.0
const TOP := 13.4                          # as high as the grab goes
const SEAT := Vector3(-5.4, HIGH - 2.6, Waterfront.RAIL_N + 2.6)     # beside the north leg, where one gets in
static var me: Crane
var trolley: Node3D
var grab: Node3D
var cables: Array[MeshInstance3D] = []
var body: AnimatableBody3D
var eye: Camera3D
var load: Node3D                           # a container or a car
var speed := Vector3.ZERO                  # x along the quay, z across it, y up
var seated := false
var job := {}                              # what the crane man is doing: thing, to, then, stage
var falling := {}                          # thing: how fast
var look := Vector2.ZERO
var climb := {}                            # the ladder, for Rooftops
var hum: AudioStreamPlayer3D
var lamp: SpotLight3D
var near: Node3D
var tick := 0.0
var line := 0.0
var stuck := 0.0


func _init() -> void:
	me = self


func _exit_tree() -> void:
	if me == self:
		me = null


static func busy() -> bool:
	return me != null and me.seated


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	var y := Mat.surf("paintedMetal", 1.2, Color(0.80, 0.50, 0.10), {"desat": 0.5, "grime": 0.5})
	var dark := Mat.surf("paintedMetal", 1.2, Color(0.16, 0.17, 0.18), {"desat": 0.8})
	var k := Kit.new()
	var n := Waterfront.RAIL_N
	var s := Waterfront.RAIL_S
	for x: float in [-4.2, 4.2]:
		for z: float in [n, s]:
			k.box(y, Vector3(x - 0.35, 0.5, z - 0.35), Vector3(0.7, HIGH - 0.5, 0.7))
			k.box(dark, Vector3(x - 0.9, 0.0, z - 0.25), Vector3(1.8, 0.55, 0.5))
		k.box(y, Vector3(x - 0.4, HIGH, NORTH - 2.0), Vector3(0.8, 1.3, SOUTH - NORTH + 4.0))
	for z: float in [n, s]:
		k.box(y, Vector3(-4.2, 2.6, z - 0.2), Vector3(8.4, 0.5, 0.4))
		k.tube(y, PackedVector3Array([Vector3(-4.2, 3.0, z), Vector3(4.2, HIGH, z)]), 0.11, 6)
	for z: float in [NORTH - 2.0, SOUTH + 1.4]:
		k.box(y, Vector3(-4.6, HIGH, z), Vector3(9.2, 1.1, 0.6))
	# the platform by the north leg, the seat, and the ladder up to it
	k.box(dark, SEAT + Vector3(-0.7, -0.1, -2.4), Vector3(1.9, 0.1, 4.0))
	for z: float in [-2.4, 1.6]:
		k.tube(y, PackedVector3Array([SEAT + Vector3(-0.7, 0, z), SEAT + Vector3(-0.7, 1.05, z), SEAT + Vector3(1.1, 1.05, z)]), 0.03, 6)
	k.tube(y, PackedVector3Array([SEAT + Vector3(-0.7, 1.05, -2.4), SEAT + Vector3(-0.7, 1.05, 1.6)]), 0.03, 6)
	k.box(y, SEAT + Vector3(-0.6, 0.0, 0.9), Vector3(1.6, 1.0, 0.6)) # the desk with the levers
	for x: float in [-0.25, 0.25]:
		k.tube(dark, PackedVector3Array([SEAT + Vector3(0.2 + x, 1.0, 1.15), SEAT + Vector3(0.2 + x, 1.28, 1.1)]), 0.02, 6)
	Roofs.rungs(k, Vector3(SEAT.x + 0.2, 0.4, SEAT.z - 2.5), Vector3(0, 0, 1), 0.5, SEAT.y + 0.5)
	k.commit(self, "legs")
	var t := Kit.new()
	t.box(dark, Vector3(-3.9, HIGH + 1.3, -1.2), Vector3(7.8, 0.5, 2.4))
	t.box(y, Vector3(-1.3, HIGH + 1.8, -0.9), Vector3(2.6, 1.0, 1.8))
	trolley = Node3D.new()
	add_child(trolley)
	t.commit(trolley, "trolley")
	var g := Kit.new()
	g.box(y, Vector3(-1.1, 0.12, -2.6), Vector3(2.2, 0.32, 5.2))
	for z: float in [-2.6, 2.3]:
		g.box(dark, Vector3(-1.5, 0.05, z), Vector3(3.0, 0.3, 0.3))
	for q: Vector2 in [Vector2(-1.5, -2.6), Vector2(1.35, -2.6), Vector2(-1.5, 2.3), Vector2(1.35, 2.3)]:
		g.box(dark, Vector3(q.x, -0.14, q.y), Vector3(0.15, 0.3, 0.3))
	grab = Node3D.new()
	trolley.add_child(grab)
	g.commit(grab, "grab")
	for q: Vector2 in [Vector2(-0.9, -1.1), Vector2(0.9, -1.1), Vector2(-0.9, 1.1), Vector2(0.9, 1.1)]:
		var m := MeshInstance3D.new()
		var c := CylinderMesh.new()
		c.top_radius = 0.03
		c.bottom_radius = 0.03
		c.height = 1.0
		c.radial_segments = 6
		m.mesh = c
		m.material_override = dark
		m.position = Vector3(q.x, 0, q.y)
		trolley.add_child(m)
		cables.append(m)
	lamp = SpotLight3D.new()
	lamp.rotation.x = -PI * 0.5
	lamp.position = Vector3(0, HIGH + 1.0, 0)
	lamp.spot_range = 24.0
	lamp.spot_angle = 28.0
	lamp.light_energy = 9.0
	lamp.light_color = Color(1, 0.93, 0.8)
	lamp.visible = false
	trolley.add_child(lamp)
	eye = Camera3D.new()
	eye.fov = 62.0
	eye.far = 400.0
	add_child(eye)
	body = AnimatableBody3D.new()
	body.sync_to_physics = false
	body.collision_layer = 1
	body.collision_mask = 0
	add_child(body)
	for q: Array in [[Vector3(-4.2, 4.0, n), Vector3(1.1, 8.0, 0.8)], [Vector3(4.2, 4.0, n), Vector3(1.1, 8.0, 0.8)], [Vector3(-4.2, 4.0, s), Vector3(1.1, 8.0, 0.8)], [Vector3(4.2, 4.0, s), Vector3(1.1, 8.0, 0.8)],
			[SEAT + Vector3(0.25, -0.05, -0.4), Vector3(1.9, 0.1, 4.0)], [SEAT + Vector3(-0.7, 0.5, -0.4), Vector3(0.06, 1.1, 4.0)], [SEAT + Vector3(0.2, 0.5, 1.2), Vector3(1.6, 1.0, 0.6)], [SEAT + Vector3(1.1, 0.5, -0.4), Vector3(0.06, 1.1, 4.0)]]:
		var cs := CollisionShape3D.new()
		var b := BoxShape3D.new()
		b.size = q[1]
		cs.shape = b
		cs.position = q[0]
		body.add_child(cs)
	hum = Sfx.loop3d("engine_diesel_idle", trolley, -60.0, 14.0, 90.0)
	climb = {"kind": "ladder", "name": "Climb up to the crane", "back": "Climb down", "low": -1, "high": -1, "face": Vector3(0, 0, 1), "path": PackedVector3Array()}
	set_at(Vector3(52, TOP, Waterfront.RAIL_N + 14.0))


func at() -> Vector3:
	return Vector3(position.x, grab.position.y, trolley.position.z)


func set_at(v: Vector3) -> void:
	position.x = clampf(v.x, WEST, EAST)
	trolley.position.z = clampf(v.z, NORTH, SOUTH)
	grab.position.y = clampf(v.y, 0.4, TOP)
	for c in cables:
		c.position.y = (grab.position.y + HIGH + 1.4) * 0.5
		c.scale.y = HIGH + 1.4 - grab.position.y
	var o := Vector3(position.x + SEAT.x + 0.2, 0, SEAT.z - 2.5)
	climb.path = PackedVector3Array([o + Vector3(0, 0.02, -0.9), o + Vector3(0, 0.05, -0.36), o + Vector3(0, SEAT.y + 0.1, -0.36), o + Vector3(0, SEAT.y + 0.1, 0.35), o + Vector3(0, SEAT.y + 0.02, 0.8)])
	climb.long = Rooftops._length(climb.path)


# ---------------------------------------------------------------- every step

func _physics_process(dt: float) -> void:
	if not Game.playing():
		return
	line += dt
	if Wharf.me and Wharf.me.show(self, dt):
		_hang()
		_drop(dt)
		_hum(dt)
		return
	if is_instance_valid(wanted) and not wanted.ghost:
		take(wanted)
	if job.is_empty() and not seated:
		speed = speed.move_toward(Vector3.ZERO, dt * 4.0)
	if not job.is_empty():
		_work(dt)
	if speed.length() > 0.01:
		_go(speed * dt)
	_hang()
	_drop(dt)
	_hum(dt)


func _hum(dt: float) -> void:
	hum.volume_db = lerpf(hum.volume_db, -9.0 if speed.length() > 0.15 else -60.0, 1.0 - exp(-dt * 6.0))
	hum.pitch_scale = 0.7 + speed.length() * 0.06


## How far down the grab can go here: what it holds has to clear what is under it.
func lowest(v: Vector3) -> float:
	var space := get_world_3d().direct_space_state
	var half := reach(load) if load else Vector2(1.3, 2.4)
	var skip: Array[RID] = [body.get_rid()]
	if load:
		skip.append((load as CollisionObject3D).get_rid())
	var y := 0.0
	for x: float in [-0.95, 0.0, 0.95]:
		for z: float in [-0.95, -0.4, 0.0, 0.4, 0.95]:
			var a := Vector3(v.x + half.x * x, v.y - tall(load) + 0.25 if load else v.y + 0.1, v.z + half.y * z)
			var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(a, Vector3(a.x, -4.0, a.z), 1 | 2, skip))
			y = maxf(y, hit.position.y if hit else -4.0 if Harbor.wet(a) else 0.0)
	return y + tall(load)


static func tall(n: Node3D) -> float:
	return 0.0 if n == null else float(n.d.height) if n is Vehicle else (n as Docks.Box).size.y


static func reach(n: Node3D) -> Vector2:
	return Vector2(n.d.half_width, float(n.d.length) * 0.5) if n is Vehicle else Vector2((n as Docks.Box).size.x, (n as Docks.Box).size.z) * 0.5


## Moves, unless something stands in the way of what hangs on it.
func _go(by: Vector3) -> void:
	var was := at()
	if by.y != 0.0:
		var y := was.y + by.y
		if by.y < 0.0:
			var low := lowest(was)
			if y < low:
				y = maxf(low, was.y + by.y) if was.y > low else was.y
				if speed.y < -1.0:
					Sfx.at("clank", grab.global_position, -4.0, 0.6, 8.0)
					if seated:
						Game.world.player.cam.shake(0.1)
				speed.y = 0.0
		set_at(Vector3(was.x, y, was.z))
		was = at()
	if by.x != 0.0 or by.z != 0.0:
		var to := Vector3(was.x + by.x, was.y, was.z + by.z)
		to.x = clampf(to.x, WEST, EAST)
		to.z = clampf(to.z, NORTH, SOUTH)
		if lowest(to + Vector3.UP * 0.05) > was.y + 0.32: # it would hit it with its side
			speed.x = 0.0
			speed.z = 0.0
			if line > 0.5:
				line = 0.0
				Sfx.at("clank", grab.global_position, -2.0, 0.5, 8.0)
			return
		if _legs(to.x - was.x):
			speed.x = 0.0
			to.x = was.x
			stuck += get_physics_process_delta_time()
			if stuck > 2.5:
				stuck = -20.0
				if not job.is_empty():
					Game.notice.emit("The crane can't get past. Something is standing on its rails")
		set_at(to)


## The legs stop for whatever stands on the rails.
func _legs(by: float) -> bool:
	if absf(by) < 0.0001:
		return false
	var s := BoxShape3D.new()
	s.size = Vector3(1.0, 2.0, 0.7)
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = s
	q.collision_mask = 1 | 2 | 4 | 8
	q.exclude = [body.get_rid()] + ([(load as CollisionObject3D).get_rid()] if load else [])
	for x: float in [-4.2, 4.2]:
		for z: float in [Waterfront.RAIL_N, Waterfront.RAIL_S]:
			q.transform.origin = Vector3(position.x + x + signf(by) * 1.1, 1.4, z)
			if not get_world_3d().direct_space_state.intersect_shape(q, 1).is_empty():
				return true
	return false


# ---------------------------------------------------------------- what hangs on it

func _under() -> Node3D:
	var g := at()
	var best: Node3D = null
	var gap := 2.4
	var all: Array = Docks.me.boxes.duplicate()
	all.append_array(Game.world.traffic.cars)
	for n: Variant in all:
		if not is_instance_valid(n) or n == load or falling.has(n) or (n is Vehicle and (n.hitched or n.is_player)):
			continue
		var c: Vector3 = n.global_position
		var d := Vector2(c.x - g.x, c.z - g.z).length()
		if d < gap and absf(g.y - (c.y + tall(n))) < 0.9:
			gap = d
			best = n
	return best


## Nobody works it, neither here nor on another PC.
func quiet() -> bool:
	return job.is_empty() and not seated and load == null and Wharf.at_crane() == ""


var wanted: Vehicle                       # one that another PC has to hand over first
func take(n: Node3D) -> void:
	wanted = null
	if n is Vehicle and Net.me and n.ghost:
		if not Net.me.share.want(n, "tow"):
			wanted = n
			return
	load = n
	falling.erase(n)
	Sfx.at("clank", n.global_position + Vector3.UP * 2.0, 3.0, 0.55, 14.0)
	if n is Vehicle:
		n.set_meta("craned", true)
		n.freeze_mode = RigidBody3D.FREEZE_MODE_KINEMATIC
		n.freeze = true
		n.hitched = true
		if n.has_alarm:
			n.start_alarm()
	else:
		(n as Docks.Box).lifted()


func let_go() -> void:
	var n := load
	load = null
	if not is_instance_valid(n):
		return
	Sfx.at("clank", n.global_position + Vector3.UP * 2.0, 0.0, 0.7, 14.0)
	if n is Vehicle:
		n.remove_meta("craned")
		n.hitched = false
		n.freeze = false
		n.sleeping = false
		n.idle_frames = 0
		n.linear_velocity = Vector3(speed.x, 0, speed.z)
	else:
		falling[n] = 0.0
		n.set_meta("by_me", true)


func _hang() -> void:
	if load == null:
		return
	if not is_instance_valid(load):
		load = null
		return
	var g := grab.global_position
	load.global_position = load.global_position.lerp(Vector3(g.x, g.y - tall(load), g.z), 0.35)
	load.global_position.y = g.y - tall(load)
	if load is Vehicle:
		load.linear_velocity = Vector3.ZERO
		load.global_rotation.x = lerp_angle(load.global_rotation.x, 0.0, 0.1)
		load.global_rotation.z = lerp_angle(load.global_rotation.z, sin(line * 1.7) * 0.012, 0.1)


## A container that was let go falls until something holds it.
func _drop(dt: float) -> void:
	for n: Variant in falling.keys():
		if not is_instance_valid(n):
			falling.erase(n)
			continue
		var v: float = falling[n] + 9.8 * dt
		falling[n] = v
		var half := reach(n)
		var y := -30.0
		var under: Array = []
		for x: float in [-0.95, 0.0, 0.95]:
			for z: float in [-0.95, -0.4, 0.0, 0.4, 0.95]:
				var a: Vector3 = n.global_position + Vector3(half.x * x, 0.6, half.y * z)
				var hit := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(a, a + Vector3.DOWN * 40.0, 1 | 2, [n.get_rid(), body.get_rid()]))
				if hit:
					y = maxf(y, hit.position.y)
					if hit.collider is Vehicle and hit.collider not in under and hit.position.y > n.global_position.y - v * dt - 0.1:
						under.append(hit.collider)
		n.global_position.y -= v * dt
		var in_water: bool = y < -20.0 or Harbor.wet(n.global_position) and y < Waterfront.LEVEL
		if n.global_position.y <= y:
			n.global_position.y = y
			falling.erase(n)
			_landed(n, v, under)
		elif in_water and n.global_position.y < Waterfront.LEVEL - 5.0:
			falling.erase(n)
			Harbor.me._splash(n.global_position, 2.0)
			Docks.me.sunk(n)


func _landed(n: Docks.Box, v: float, under: Array) -> void:
	Sfx.at(Sfx.rand("crash", 4), n.global_position, minf(6.0, v * 1.2 - 4.0), 0.55, 20.0)
	Game.world.player.cam.shake(clampf(v * 0.1, 0.0, 1.0) * clampf(1.4 - n.global_position.distance_to(Game.player_pos()) / 40.0, 0.0, 1.0))
	for c: Vehicle in under:
		c.wake()
		c.hp = maxf(0.0, c.hp - v * 9.0)
		c.visual.dent(Vector3(0, float(c.d.height), 0), 0.35)
	var h := reach(n)
	for q: Variant in Game.world.crowd.npcs: # beside it, never under it
		if is_instance_valid(q) and q.state not in [Npc.S.DRIVE, Npc.S.DOWN] and absf(q.global_position.x - n.global_position.x) < h.x + 0.3 and absf(q.global_position.z - n.global_position.z) < h.y + 0.3 and q.global_position.y < n.global_position.y + 1.0:
			q.global_position.x = n.global_position.x + (h.x + 0.9) * (1.0 if q.global_position.x > n.global_position.x else -1.0)
			q.take_hit(300.0, n.global_position, false, true, false, "heavy")
	_aside(n)
	Docks.me.put_down(n)
	if n.has_meta("by_me"):
		n.remove_meta("by_me")
		Wharf.landed(n, v)


## Somebody else let it down here.
func felt(n: Docks.Box, v: float) -> void:
	Sfx.at(Sfx.rand("crash", 4), n.global_position, minf(6.0, v * 1.2 - 4.0), 0.55, 20.0)
	Game.world.player.cam.shake(clampf(v * 0.1, 0.0, 1.0) * clampf(1.4 - n.global_position.distance_to(Game.player_pos()) / 40.0, 0.0, 1.0))
	_aside(n)


func _aside(n: Docks.Box) -> void:
	var h := reach(n)
	var p := Game.world.player
	if p.state == Player.State.FOOT and absf(p.global_position.x - n.global_position.x) < h.x + 0.3 and absf(p.global_position.z - n.global_position.z) < h.y + 0.3 and p.global_position.y < n.global_position.y + 1.0:
		p.global_position.x = n.global_position.x + (h.x + 0.7) * (1.0 if p.global_position.x > n.global_position.x else -1.0)
		p.hurt(35.0)


# ---------------------------------------------------------------- in the seat

## By the levers: sit down. True when there is something to press.
func offer(p: Player) -> bool:
	if seated or p.haul.who or p.haul.thing or not p.can_act() or not visible:
		return false
	var s := to_global(SEAT + Vector3(0.2, 0.0, 0.3))
	if p.global_position.distance_to(s) > 2.3:
		return false
	var o := Wharf.at_crane()
	if not job.is_empty() or o != "":
		p.prompt = "The crane man is busy" if o in ["", "The crane man"] else "%s is working the crane" % o
		p.prompt_action = ""
		return true
	p.prompt = "Work the crane"
	if Input.is_action_just_pressed("interact"):
		seated = true
		look = Vector2.ZERO
		lamp.visible = true
		eye.make_current()
		Hints.tell("crane", true)
		Sfx.at("starter", p.global_position, -4.0, 0.8)
	return true


func leave(p: Player) -> void:
	seated = false
	lamp.visible = false
	speed = Vector3.ZERO
	p.cam.make_current()
	p.place(to_global(SEAT + Vector3(0.2, 0.03, 0.1)), PI)


## W and S across, A and D along the quay, Space down, Shift up.
func step(p: Player, dt: float) -> void:
	p.global_position = to_global(SEAT + Vector3(0.2, 0.02, 0.2))
	p.velocity = Vector3.ZERO
	p.fall = 0.0
	p.grounded = true
	var want := Vector3.ZERO
	if p.can_act():
		want.x = Input.get_axis("right", "left") * 6.5 # he looks south, over the water
		want.z = Input.get_axis("back", "fwd") * 5.5
		want.y = (float(Input.is_action_pressed("sprint")) - float(Input.is_action_pressed("handbrake"))) * (4.5 if load == null else 3.4)
	speed = speed.lerp(want, 1.0 - exp(-dt * 2.6))
	tick -= dt
	if tick <= 0.0:
		tick = 0.15
		near = _under() if load == null else null
	p.prompt = "Leave the crane"
	p.prompt_action = "interact"
	if load:
		p.prompt = "Let it go"
		p.prompt_action = "shove"
	elif near:
		p.prompt = "Grab the %s" % ("container" if near is Docks.Box else str(near.spec.name))
		p.prompt_action = "shove"
	if p.can_act():
		if Input.is_action_just_pressed("shove"):
			if load:
				let_go()
			elif near:
				var no: String = near.refuses() if near is Docks.Box else ""
				if no != "":
					Game.say("CRANE MAN", no, 3.0)
				else:
					take(near)
		elif Input.is_action_just_pressed("interact"):
			leave(p)
	Game.player().stamina = 1.0


func _unhandled_input(e: InputEvent) -> void:
	if seated and e is InputEventMouseMotion:
		look += (e as InputEventMouseMotion).relative * 0.0022 * Settings.sensitivity
		look = Vector2(clampf(look.x, -1.2, 1.2), clampf(look.y, -0.5, 0.45))


func _process(dt: float) -> void:
	if not seated:
		return
	look += Input.get_vector("look_l", "look_r", "look_u", "look_d") * dt * 1.6
	var g := grab.global_position
	var from := Vector3(g.x + 2.4, HIGH - 1.2, g.z - 9.5)
	var away := (from - g).rotated(Vector3.UP, -look.x)
	away.y = clampf(away.y + look.y * 9.0, 1.2, HIGH - 0.8 - g.y)
	eye.global_position = eye.global_position.lerp(g + away, 1.0 - exp(-dt * 9.0)) if eye.global_position.distance_to(g) < 60.0 else g + away
	eye.look_at(g + Vector3(0, -tall(load) * 0.6 - 0.6, 0.6))


# ---------------------------------------------------------------- the crane man

## Picks something up and sets it down somewhere else, by himself.
func order(n: Node3D, to: Vector3, then := Callable()) -> void:
	stuck = 0.0
	job = {"thing": n, "to": to, "then": then, "stage": "over"}


func _work(dt: float) -> void:
	var n: Variant = job.thing
	if not is_instance_valid(n):
		job = {}
		return
	var g := at()
	var want := Vector3.ZERO
	var goal: Vector3 = n.global_position if job.stage == "over" else job.to
	var off := Vector2(goal.x - g.x, goal.z - g.z)
	var aim := Vector3(clampf(off.x * 1.5, -7.0, 7.0), 0, clampf(off.y * 1.5, -6.0, 6.0))
	match job.stage:
		"over":
			want.y = clampf((TOP - g.y) * 2.0, 0.0, 5.0)
			if g.y > TOP - 2.5: # high first, then across
				want += aim
				if off.length() < 0.12:
					job.stage = "down"
		"down":
			var y: float = n.global_position.y + tall(n)
			want.y = clampf((y - g.y) * 1.6, -5.0, 3.0)
			if absf(y - g.y) < 0.2:
				take(n)
				if load == n:
					job.stage = "up"
		"up":
			want.y = 4.0
			if g.y > TOP - 0.3:
				job.stage = "across"
		"across":
			want += aim
			if off.length() < 0.12:
				job.stage = "set"
		"set":
			var y: float = job.to.y + tall(n)
			want.y = clampf((y - g.y) * 1.6, -5.0, 3.0)
			if g.y - y < 0.25 or g.y <= lowest(g) + 0.05:
				let_go()
				var then: Callable = job.then
				job = {}
				if then.is_valid():
					then.call()
				speed = Vector3.ZERO
				return
	speed = speed.lerp(want, 1.0 - exp(-dt * 3.0))


## Nobody is looking: it just is there.
func carry_at_once(n: Node3D, to: Vector3) -> void:
	if load == n:
		load = null
	n.global_position = to
	falling.erase(n)
