class_name Harbor extends Node3D
## The water beyond the quay. Cars go under slowly, Nick swims to a ladder, and people always come up again.
static var me: Harbor
const FLOATS := 2.2                        # seconds a car stays at the surface
const GONE := 11.0                         # until it is out of sight for good
const COLD := ["That's cold. That's really cold.", "I can swim. Everybody forget I said I can't.", "There's things in here. Soft things."]
var swims := false
var out_t := 0.0
var lamp: OmniLight3D                      # by the ladder he is making for
var sinking := {}                          # car: seconds in the water
var floats: Array = []                     # people on their way out: n, hook, to


func _init() -> void:
	me = self


func _exit_tree() -> void:
	if me == self:
		me = null


func _ready() -> void:
	process_physics_priority = 2
	lamp = OmniLight3D.new()
	lamp.light_color = Color(1, 0.80, 0.45)
	lamp.light_energy = 3.0
	lamp.omni_range = 16.0
	lamp.visible = false
	add_child(lamp)


static func wet(p: Vector3) -> bool:
	return p.z > Waterfront.shore(p.x) + 0.1 and not (Docks.me and Docks.me.on_deck(p))


static func swimming() -> bool:
	return me != null and me.swims


static func ladder(x: float) -> float:
	var best: float = Waterfront.LADDERS[0]
	for l: float in Waterfront.LADDERS:
		if absf(l - x) < absf(best - x):
			best = l
	return best


## Where somebody comes out of the water, a step from the ladder.
static func landing(x: float, no := 0) -> Vector3:
	return Vector3(ladder(x) + 1.3 * no, 0.05, Waterfront.QUAY - 1.8)


func _splash(at: Vector3, big: float) -> void:
	Sfx.at("splash", Vector3(at.x, Waterfront.LEVEL, at.z), -2.0 + big * 4.0, 1.0 - big * 0.2, 12.0)


func _physics_process(dt: float) -> void:
	if not Game.playing():
		return
	var p := Game.world.player
	if p.where().z < Waterfront.WALL - 40.0 and sinking.is_empty() and floats.is_empty():
		return
	if p.state == Player.State.FOOT and not swims and Rooftops.me.climb.is_empty() and wet(p.global_position) and p.global_position.y < Waterfront.LEVEL - 0.7:
		_in(p)
	_cars(p, dt)
	_people(dt)


# ---------------------------------------------------------------- Nick

func _in(p: Player) -> void:
	swims = true
	lamp.visible = true
	out_t = 0.0
	_splash(p.global_position, 0.6)
	if p.haul.who or p.haul.thing:
		p.haul.drop()
	p.draw("")
	p.fall = 0.0
	p.knock = Vector3.ZERO
	p.cam.shake(0.8)
	Hints.tell("water", true)
	if not has_meta("said"):
		set_meta("said", true)
		get_tree().create_timer(1.2, false).timeout.connect(func() -> void: Game.say("NICK", "Cold. That's cold. That isn't all water.", 3.0))


## By himself he makes for the nearest ladder; a direction key takes him anywhere else.
func swim(p: Player, dt: float) -> void:
	var at := p.global_position
	var l := ladder(at.x)
	var to := Vector3(l, 0, Waterfront.QUAY + 0.62)
	lamp.global_position = Vector3(l + 0.7, 1.6, Waterfront.QUAY + 0.5)
	var near := Vector2(to.x - at.x, to.z - at.z).length()
	var i := Input.get_vector("left", "right", "fwd", "back") if p.can_act() else Vector2.ZERO
	var dir := (p.forward() * -i.y + p.forward().cross(Vector3.UP) * i.x)
	if i.length() < 0.2:
		dir = (to - at) * Vector3(1, 0, 1)
	var pace := 2.1 if Input.is_action_pressed("sprint") else 1.4
	p.velocity = p.velocity.lerp(dir.limit_length(1.0) * pace, 1.0 - exp(-dt * 3.0))
	p.velocity.y = 0.0
	p.move_and_slide()
	at = p.global_position
	at.z = maxf(at.z, Waterfront.QUAY + 0.45)
	at.y = lerpf(at.y, Waterfront.LEVEL - 1.36 + sin(Time.get_ticks_msec() * 0.0021) * 0.06, 1.0 - exp(-dt * 4.0))
	p.global_position = at
	p.fall = 0.0
	p.aloft = 0.0
	p.grounded = true
	out_t += dt
	if out_t > 1.0:
		out_t = 0.0
		Sfx.at("splash", at + Vector3.UP, -18.0, randf_range(1.1, 1.4), 4.0)
	if near < 1.0:
		p.prompt = "Climb out"
		if Input.is_action_just_pressed("interact") or (i.length() < 0.2 and near < 0.35):
			swims = false
			lamp.visible = false
			Rooftops.me.climb = {"kind": "ladder", "low": -1, "high": -1, "face": Vector3(0, 0, -1), "d": 0.02, "pace": 0.0, "last": at, "out": true, "path": PackedVector3Array([
				at, Vector3(l, -1.2, Waterfront.QUAY + 0.55), Vector3(l, 0.30, Waterfront.QUAY + 0.55), Vector3(l, 0.32, Waterfront.QUAY - 0.7), Vector3(l, 0.03, Waterfront.QUAY - 1.4)])}
			Rooftops.me.climb.long = Rooftops._length(Rooftops.me.climb.path)


# ---------------------------------------------------------------- cars

func _cars(p: Player, dt: float) -> void:
	for v: Variant in Game.world.traffic.cars:
		if is_instance_valid(v) and not sinking.has(v) and v.global_position.y < 0.1 and v.global_position.y > -20.0 and wet(v.global_position) and not v.has_meta("craned"):
			sinking[v] = 0.0
			_splash(v.global_position, 1.5)
			v.hold()
			if v == Game.world.traffic.tow or v == Game.world.traffic.spare:
				if v.hitch and v.hitch.load:
					v.hitch.release()
			if v.hitched and Game.world.traffic.tow.hitch.load == v:
				Game.world.traffic.tow.hitch.release()
	for v: Variant in sinking.keys():
		if not is_instance_valid(v):
			sinking.erase(v)
			continue
		var t: float = sinking[v] + dt
		sinking[v] = t
		v.freeze = false
		v.engine_on = false
		v.lights_on = t < 7.0 and v.lights_on
		var y: float = v.global_position.y
		var want: float = clampf((Waterfront.LEVEL - 0.55 - y) * 1.4, -1.6, 0.8) if t < FLOATS else -0.55
		v.linear_velocity = Vector3(v.linear_velocity.x * (1.0 - dt * 1.3), lerpf(v.linear_velocity.y, want + 9.8 * dt, 0.25), v.linear_velocity.z * (1.0 - dt * 1.3))
		v.angular_velocity = v.angular_velocity * (1.0 - dt * 1.5) + v.global_basis.x * (0.05 * dt if t > FLOATS else 0.0)
		if p.car == v and t > 1.0:
			if p.can_act():
				p.prompt = "Get out"
				p.prompt_action = "interact"
			if t > 3.2:
				p._exit_car()
				p.global_position = Vector3(p.global_position.x, Waterfront.LEVEL - 0.75, maxf(p.global_position.z, Waterfront.QUAY + 1.0))
				p.knock = Vector3.ZERO
		if t > 1.4:
			_empty(v)
		if t > GONE and p.car != v:
			sinking.erase(v)
			_lost(v)


## Whoever sits or lies in it comes up beside it.
func _empty(v: Vehicle) -> void:
	for n: Variant in Game.world.crowd.npcs.duplicate():
		if not is_instance_valid(n):
			continue
		if n.lies_in == v:
			n.lies_in = null
			n.lies_at = ""
			_afloat(n, v.global_position)
		elif n.state == Npc.S.DRIVE and v.is_ancestor_of(n):
			n.step_out(v, n.seat)
			n.car = null
			_afloat(n, v.global_position)


func _lost(v: Vehicle) -> void:
	var tr := Game.world.traffic
	var name_: String = v.spec.name
	if v == tr.tow or v == tr.spare:
		if not Game.world.mission.roaming():
			v.hp = 0.0
			return
		v.repair(v.color)
		v.hp = 45.0
		if v == tr.spare:
			Game.world.mission.garage._park_spare()
		else:
			Game.world.mission._move_car(v, Transform3D(Basis.IDENTITY, Mission.YARD + Vector3(0, 0.1, 0)))
		var c := mini(300, Save.cash)
		Save.earn(-c, "A diver and a crane")
		Game.notice.emit("A diver, a crane and $%d later, your truck is back in the yard. It drips" % c)
		return
	if v.has_meta("slot") or v.has_meta("yard"):
		Garage.gone(v)
		Game.notice.emit("Your %s is at the bottom of the harbor" % name_)
	if not Game.world.mission.roaming() and v.target_car:
		return # the night ends by itself
	tr.remove(v)


# ---------------------------------------------------------------- people

## Out cold or wide awake, they drift to the ladder and end up on the quay.
func _people(dt: float) -> void:
	for n: Variant in Game.world.crowd.npcs:
		if not is_instance_valid(n) or n.state == Npc.S.DRIVE or n.lies_in != null or (n.held and not n.has_meta("dropped")) or n.has_meta("afloat"):
			continue
		var at: Vector3 = n.lying_at() if n.state == Npc.S.DOWN else n.global_position
		if at.z > Waterfront.BANK and wet(at) and at.y < 1.0 and not (Rooftops.me and Rooftops.me.moving(n)):
			_afloat(n, at)
	for f: Dictionary in floats.duplicate():
		var n: Variant = f.n
		if f.has("him"):
			_paddle(f, dt)
			continue
		if not is_instance_valid(n):
			f.hook.queue_free()
			floats.erase(f)
			continue
		var h: Node3D = f.hook
		var to: Vector3 = f.to
		var flat := Vector3(to.x, h.global_position.y, Waterfront.QUAY + 0.7)
		f.t += dt
		if not f.has("up") and h.global_position.distance_to(flat) > 0.3 and f.t < 16.0:
			h.global_position = h.global_position.move_toward(flat, dt * 1.7)
			h.global_position.y = Waterfront.LEVEL - 0.75 + sin(f.t * 2.0) * 0.06
			continue
		f.up = true
		h.global_position = h.global_position.move_toward(Vector3(to.x, 0.5, h.global_position.z) if h.global_position.y < 0.45 else Vector3(to.x, 0.5, to.z), dt * 1.8)
		if Vector2(h.global_position.x - to.x, h.global_position.z - to.z).length() > 0.1:
			continue
		floats.erase(f)
		n.remove_meta("afloat")
		n.hold(false)
		n.down_age = 0.0
		n.out_for = maxf(n.out_for, 9.0)
		n.human.release(Vector3.ZERO)
		h.queue_free()
		if n.dist_to_player() < 30.0:
			Sfx.voice("moan", n.voice, to, -8.0)


## Danny, along the surface to the ladder and up it.
func _paddle(f: Dictionary, dt: float) -> void:
	var n: Variant = f.n
	if not is_instance_valid(n):
		floats.erase(f)
		return
	f.t += dt
	var at: Vector3 = f.at
	var foot := Vector3(f.to.x, Waterfront.LEVEL - 1.25, Waterfront.QUAY + 0.6)
	if not f.has("up") and at.distance_to(foot) > 0.2 and f.t < 20.0:
		f.at = at.move_toward(foot, dt * 1.9)
	else:
		f.up = true
		f.at = at.move_toward(Vector3(at.x, 0.12, at.z) if at.y < 0.1 else Vector3(f.to.x, 0.12, f.to.z), dt * 1.8)
	var go: Vector3 = f.at - at
	n.global_position = f.at
	n.velocity = Vector3.ZERO
	if Vector2(go.x, go.z).length() > 0.001:
		n.facing = atan2(-go.x, -go.z)
		n.rotation.y = n.facing
	if f.at.distance_to(Vector3(f.to.x, 0.12, f.to.z)) < 0.05:
		floats.erase(f)
		n.remove_meta("afloat")


func _afloat(n: Npc, at: Vector3) -> void:
	if n.has_meta("afloat"):
		return
	_splash(at, 0.2)
	if Sidekick.is_him(n): # nothing happens to Danny. He says so, and swims
		n.set_meta("afloat", true)
		floats.append({"n": n, "him": true, "at": Vector3(clampf(at.x, Waterfront.WEST + 2.0, Waterfront.EAST - 2.0), Waterfront.LEVEL - 1.25, maxf(at.z, Waterfront.QUAY + 1.2)), "to": landing(at.x, 1), "t": 0.0})
		n.spoke = 0.0
		Game.shout(n, COLD.pick_random(), 2.4, "DANNY")
		return
	if n.state != Npc.S.DOWN:
		n.go_limp(12.0)
	if n.human.rag.is_empty():
		n.human.ragdoll(Vector3.ZERO)
	n.set_meta("afloat", true)
	var hook := Node3D.new()
	hook.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(hook)
	hook.global_position = Vector3(clampf(at.x, Waterfront.WEST + 2.0, Waterfront.EAST - 2.0), Waterfront.LEVEL - 0.75, maxf(at.z, Waterfront.QUAY + 1.2))
	n.hold(true)
	n.human.attach(hook)
	n.human.pose.in_frame = Limp.build(n.human.sk, Limp.sided(n.human.sk, Limp.shoulder(Vector3(0, 0.75, 0), 0.0, 0.0)))
	floats.append({"n": n, "hook": hook, "to": landing(at.x, floats.size() % 4), "t": 0.0})
