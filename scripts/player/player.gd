class_name Player extends CharacterBody3D
## The tow driver: first-person walking and brawling, breaking into cars, and driving them.
signal hurt_taken(amount: float)

enum State { FOOT, BREAK_IN, CAR, DOWN }
const EYE := 1.66
const UNDER := 1 << 10                     # the layer of doors that only stop somebody on foot while they are low
const WALK := 1.75
const JUMP := 4.0                          # metres a second off the ground, so about 0.8 m high
const JOG := 3.0
const SPRINT := 5.6
const PUNCH_TIME := 0.46
const PUNCH_HIT := 0.17
const SHOVE_TIME := 0.62
const HEAVY_TIME := 0.62     # from letting go of a wound-up punch
const HEAVY_HIT := 0.13
const BAR_TIME := 0.68
const BAR_HIT := 0.27
const PARRY := 0.30          # a block this fresh turns the blow aside

var state := State.FOOT
var rides := -1              # which seat of a car somebody else drives: 0 at the wheel of one on a hook, 1 beside him, 2 to 4 in the back
var body: Human
var cam: PlayerCamera
var car: Vehicle
var hp := 100.0
var since_hurt := 99.0
var stamina := 1.0
var arrest := 0.0
var blocking := false
var combat := 0.0           # seconds the guard stays up
var action := ""            # punch / shove
var action_t := 0.0
var action_side := "R"
var action_done := false
var prompt := ""
const VOICE := 2             # the recorded voice Nick has
var prompt_action := "interact"
var progress := 0.0
var focus: Vehicle          # car the player could get into
var hotwire := 0.0
var stride := 0.0
var last_step := 0
var fall := 0.0
var grounded := true
var aloft := 0.0                           # seconds off the ground
var loft := 0.0                            # how far the body is in its falling pose
var bend := 0.0                            # knees giving way after a landing
var yelled := false
var air := 0.0               # 1 while the legs are drawn up in a jump
var covered := 0.0
var knock := Vector3.ZERO
var break_side := -1.0
var radio: Radio
var radio_i := -1
var wheel_grip := 0.0
var locked_input := false
var body_yaw := 0.0
var breath := 0.0           # something to eat or drink: running tires him less for a while
var torch: Goods.Torch
var numb := 0.0             # a drink takes the edge off for a while
var haul: Haul              # someone over the shoulder
var plates: Plates
var saddle: Saddle            # what he does on a motorcycle
var grab: Grab
var handles: Handles
var armed := false          # something is in his hand that isn't a fist
var weapon := ""            # what: the crowbar, or one of Arms.LIST
var arms: Arms
var click_used := false     # this press of the mouse went to a handle, not to a punch
var by_click := false       # breaking in with the mouse held on the door handle
var charge := 0.0           # 0 to 1 while a heavy hit is wound up
var held_for := 0.0
var block_age := 9.0
var opening := 0.0          # seconds left to answer a blow that was turned aside
var strong := false         # this hit answers one
var had_f := false          # the F key belonged to a prompt a moment ago
var moves: Brawler           # how the body fights
var blow := "jab"            # the punch being thrown
var queued := 0.0           # a click during a blow: the next one follows straight on
var mark: Npc                # who the blow is meant for
var hand_at := {}            # where the hands were, so they move and never jump
var chain := 0.0            # seconds left to follow one punch with the next
var body_back := 0.13       # keeps the hood and collar behind the eye


func setup() -> void:
	collision_layer = 8
	collision_mask = 1 | 2 | 4 | UNDER
	motion_mode = CharacterBody3D.MOTION_MODE_FLOATING
	var cs := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.27
	cap.height = 1.36
	cs.shape = cap
	cs.position.y = 1.08 # floats above kerbs; the ground ray below does the stepping
	add_child(cs)
	body = Human.new()
	body.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(body)
	body.top_level = true
	body.setup("hood", {"tint": Color(0.30, 0.31, 0.36)})
	moves = Brawler.new(body)
	body.pose.hide_head = true
	haul = Haul.new(self)
	add_child(haul)
	arms = Arms.new(self)
	add_child(arms)
	grab = Grab.new(self)
	add_child(grab)
	plates = Plates.new(self)
	add_child(plates)
	saddle = Saddle.new(self)
	add_child(saddle)
	handles = Handles.new()
	add_child(handles)
	handles.setup(self)
	cam = PlayerCamera.new()
	cam.player = self
	add_child(cam)
	cam.make_current()


## Other clothes: the same man in another model.
var worn: Array = []
func dress(model: String, opts: Dictionary) -> void:
	if worn == [model, opts] or state != State.FOOT:
		return
	worn = [model, opts]
	var was := body
	body = Human.new()
	body.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(body)
	body.top_level = true
	body.setup(model, opts)
	body.global_transform = was.global_transform
	body.pose.hide_head = was.pose.hide_head
	moves = Brawler.new(body)
	body.tool(weapon)
	hand_at.clear()
	was.queue_free()


func where() -> Vector3:
	return car.global_position if car else global_position


func velocity_now() -> Vector3:
	return car.linear_velocity if car else velocity


func place(p: Vector3, yaw: float) -> void:
	global_position = p
	way_out = Vector3.INF
	reset_physics_interpolation()
	cam.yaw = yaw
	cam.pitch = 0.0


func forward() -> Vector3:
	return Vector3(-sin(cam.yaw), 0, -cos(cam.yaw))


func can_act() -> bool:
	return Game.mode == Game.Mode.PLAY and not locked_input


func _physics_process(dt: float) -> void:
	if Game.mode == Game.Mode.PAUSE:
		if Net.me and car and not car.ghost: # the world goes on, his car rolls to a stop
			car.throttle = 0.0
			car.brake = 0.5
		return
	since_hurt += dt
	breath = maxf(0.0, breath - dt)
	_reach_in(dt)
	if since_hurt > 7.0 and state != State.DOWN and hp < 60.0:
		hp = minf(60.0, hp + dt * 4.0)
	arrest = maxf(0.0, arrest - dt * 0.35)
	combat = maxf(0.0, combat - dt)
	opening = maxf(0.0, opening - dt)
	had_f = (prompt != "" and prompt_action == "shove") or haul.shuts or Game.world.city.rooms.wants_f()
	prompt = ""
	prompt_action = "interact"
	match state:
		State.FOOT when Harbor.swimming():
			Harbor.me.swim(self, dt)
		State.FOOT when Crane.busy():
			Crane.me.step(self, dt)
		State.FOOT when Under.busy():
			Under.me.step(self, dt)
		State.FOOT when Rooftops.busy():
			if can_act() and Input.is_action_just_pressed("camera"):
				cam.set_foot_shot(cam.foot_shot % 3 + 1)
			Rooftops.me.step(self, dt)
		State.FOOT:
			if can_act():
				for i in 3:
					if Input.is_action_just_pressed("view%d" % (i + 1)) and not (is_instance_valid(Standoff.me) and Standoff.me.asking()):
						cam.set_foot_shot(i + 1)
				if Input.is_action_just_pressed("camera"):
					cam.set_foot_shot(cam.foot_shot % 3 + 1)
			_walk(dt)
			if click_used and not Input.is_action_pressed("punch"):
				click_used = false
			haul.rise(dt)
			var clicked := handles.run()
			if haul.who == null and haul.thing == null and not clicked and not Hangout.seated() and grab.stage == "" and not (handles.on_driver(focus) and Input.is_action_just_pressed("punch")) and not (Mates.me and Mates.me.carrying()):
				_fight(dt)
			if clicked:
				pass
			elif grab.stage != "":
				var busy := grab.stage == "keep" and grab.tug <= 0.0 and (WalkDoor.run(self) or Game.world.city.rooms.run_held(self, dt))
				grab.run(dt, busy)
				focus = null
				progress = progress if busy else grab.part
			elif Mates.me and Mates.me.run(self, dt):
				focus = null
				progress = maxf(0.0, Mates.me.help / Mates.HELP)
			elif saddle.unload():
				focus = null
				progress = 0.0
			elif Tunnel.built() and Tunnel.me.run(self):
				focus = null
				progress = 0.0
			elif Under.up_and_running() and Under.me.run(self, dt):
				focus = null
				progress = 0.0
			elif Under.below(global_position): # nothing of the street is in reach from here
				if haul.run(dt) or grab.run(dt):
					focus = null
					progress = 0.0
				else:
					_look_for_car(dt)
					if prompt == "" and Sidekick.along():
						Helper.me.run(self)
			elif Badge.busy(self):
				focus = null
				progress = 0.0
			elif WalkDoor.run(self) or Game.world.mission.house.run(self, dt) or Game.world.city.rooms.run(self, dt):
				focus = null
				progress = maxf(0.0, Game.world.mission.house.hold)
			elif Crime.key_at >= Engine.get_physics_frames() - 1:
				focus = null
			elif haul.who == null and haul.thing == null and grab.run(dt): # somebody in front of a ladder comes before the ladder
				focus = null
				progress = 0.0
			elif Rooftops.offer_to(self):
				focus = null
				progress = 0.0
			elif Docks.me and Docks.me.run(self):
				focus = null
				progress = 0.0
			elif haul.run(dt) or grab.run(dt):
				focus = null
				progress = 0.0
				if prompt.begins_with("Open the "):
					plates.run(dt)
			else:
				_look_for_car(dt)
				plates.run(dt)
				if prompt == "" and Sidekick.along():
					Helper.me.run(self)
			handles.say()
		State.BREAK_IN:
			_break_in(dt)
		State.CAR:
			_drive(dt)
		State.DOWN:
			velocity = Vector3.ZERO
	if arrest >= 1.0 and state != State.DOWN and Game.mode == Game.Mode.PLAY:
		_go_down(false)


# ---------------------------------------------------------------- on foot

## What is in the pockets, laid out. And the flashlight.
var shut_for := 0.0                         # since the last page: the key that closed it does not open it again
func _reach_in(dt: float) -> void:
	shut_for = shut_for + dt if Game.playing() else 0.0
	if not can_act() or state not in [State.FOOT, State.CAR]:
		return
	if state == State.FOOT and Input.is_action_just_pressed("lights") and (Goods.has("torch") or Blackout.in_dark(global_position)): # there is one in every room for this
		if torch == null:
			torch = Goods.Torch.new(self)
			add_child(torch)
		torch.flip()
	if Input.is_action_just_pressed("pocket") and shut_for > 0.2 and not (state == State.CAR and Input.is_action_just_pressed("horn")) and action == "" and not arms.wheel:
		Goods.page()


func _walk(dt: float) -> void:
	if Hangout.seated():
		Hangout.me.keep_seat(self, dt)
		return
	if way_out != Vector3.INF:
		_squeeze(dt)
		return
	var input := Vector2.ZERO
	if can_act():
		input = Input.get_vector("left", "right", "fwd", "back")
	var fwd := forward()
	var right := Vector3(-fwd.z, 0, fwd.x)
	var wish := right * input.x - fwd * input.y
	var sprinting := can_act() and Input.is_action_pressed("sprint") and input.y < -0.4 and stamina > 0.02 and not blocking and (haul.who == null or haul.lift >= 1.0)
	stamina = clampf(stamina + dt * (-(0.11 if haul.who == null else 0.11 if Goods.has("belt") else 0.15) * (0.8 if Goods.has("shoes") else 1.0) * (0.55 if breath > 0.0 else 1.0) if sprinting else 0.16), 0.0, 1.0)
	var top := SPRINT if sprinting else (JOG if input.length() > 0.7 else WALK)
	if blocking or action != "" or charge > 0.0:
		top = minf(top, 1.5)
	if bend > 0.35: # getting up again after a long drop
		top = minf(top, 1.2)
	if grab.stage != "":
		top = 0.0 if grab.stage == "knot" else 1.9 if grab.stage == "keep" else 1.1
	if Wagon.mine and Wagon.mine.held:
		top = minf(top, Wagon.mine.top())
	if haul.who or Mates.me and Mates.me.carrying():
		top = minf(top, (5.1 if Goods.has("belt") else 4.6) if sprinting else 3.0) # someone over the shoulder costs some speed, not all of it
	elif haul.thing:
		top = minf(top, 5.2 if sprinting else 3.4)
	if input.y > 0.3:
		top = minf(top, 1.9)
	var flat := Vector3(velocity.x, 0, velocity.z).move_toward(wish * top, dt * (9.0 if wish != Vector3.ZERO else 12.0))
	knock = knock.move_toward(Vector3.ZERO, dt * 11.0)
	if Rooftops.me and Rooftops.me.leap != Vector3.ZERO:
		flat = Rooftops.me.flying(self) if not grounded else flat
	velocity = flat + knock
	velocity.y = 0.0
	var step_in := _step_in()
	velocity += step_in
	move_and_slide()
	velocity -= knock + step_in
	_jump()
	_ground(dt)
	if Rooftops.me:
		if grounded:
			Rooftops.me.leap = Vector3.ZERO
		Rooftops.me.feel(self, wish)
	var spd := Vector3(velocity.x, 0, velocity.z).length()
	stride += spd * dt / (0.78 if spd < 2.2 else (1.05 if spd < 4.0 else 1.45))
	if int(stride) != last_step and grounded:
		last_step = int(stride)
		Sfx.at(Sfx.rand("step", 6), global_position, -15.0 if spd < 2.2 else -9.0, randf_range(0.9, 1.05), 4.0)
		cam.step(spd)


## The feet carry a blow to the one it is meant for.
func _step_in() -> Vector3:
	if action == "" or action_done or not is_instance_valid(mark) or not mark.alive():
		return Vector3.ZERO
	var to := mark.global_position - global_position
	to.y = 0.0
	var far := to.length() - (arms.stat("far") - 0.8 if weapon != "" else 1.25 if blow == "kick" or blow == "round" else 0.80 if blow in ["knee", "elbow"] else 1.05)
	return to.normalized() * clampf(far / maxf(0.05, _hit_at() - action_t), 0.0, 6.0) if far > 0.0 else Vector3.ZERO


## Seconds until the blow lands, and until it is over.
func _hit_at() -> float:
	if weapon != "" and weapon != "crowbar" and action in ["punch", "heavy"]:
		return arms.stat("hit") * (1.0 if action == "punch" else 0.55)
	return HEAVY_HIT if action == "heavy" else PUNCH_HIT if action != "punch" else BAR_HIT if armed else {"kick": 0.24, "round": 0.27, "knee": 0.22, "over": 0.21}.get(blow, PUNCH_HIT)


func _long() -> float:
	if weapon != "" and weapon != "crowbar" and action in ["punch", "heavy"]:
		return arms.stat("time") * (1.0 if action == "punch" else 0.9)
	return HEAVY_TIME if action == "heavy" else SHOVE_TIME if action != "punch" else BAR_TIME if armed else {"kick": 0.64, "round": 0.70, "knee": 0.56, "over": 0.56, "elbow": 0.50}.get(blow, PUNCH_TIME)


## Off the ground: as high as a tired man in work boots gets.
func _jump() -> void:
	if not Input.is_action_just_pressed("handbrake") or not grounded or not can_act() or action != "" or blocking or charge > 0.0 or stamina < 0.08:
		return
	if haul.who or haul.heave >= 0.0 or grab.stage != "" or (Wagon.mine and Wagon.mine.held):
		return
	fall = -JUMP
	if Rooftops.me:
		Rooftops.me.jumped(self, Input.is_action_pressed("sprint") and Vector3(velocity.x, 0, velocity.z).length() > 3.6)
	grounded = false
	stamina = maxf(0.0, stamina - 0.07)
	Sfx.at(Sfx.rand("step", 6), global_position, -8.0, 0.8, 4.0)
	if randf() < 0.4:
		Sfx.voice("effort", VOICE, global_position + Vector3.UP * 1.5, -15.0)


var top_y := 0.0                          # the highest point since his feet left the ground
var held_y := 0.0                         # and how far down he has really come
var held := 0.0                           # how long something has kept him from falling
var tight := 0.0                          # how long he has stood where he doesn't fit
var way_out := Vector3.INF                # the nearest place where he does


## Caught between two cars, or half inside one: out to the nearest place with room for him. True while he is on the way.
func _squeeze(dt: float) -> bool:
	if way_out != Vector3.INF:
		global_position = global_position.move_toward(way_out, dt * 3.4)
		velocity = Vector3.ZERO
		fall = 0.0
		if global_position.distance_to(way_out) < 0.02:
			way_out = Vector3.INF
			held = 0.0
			grounded = true
		return true
	if state != State.FOOT or action != "" or fall < 0.0 or Rooftops.busy() or Under.busy() or not (held > 0.12 or _pinched(global_position)):
		tight = 0.0
		return false
	tight += dt
	if tight < 0.25 and held < 0.12:
		return false
	tight = 0.0
	for far: float in [0.35, 0.6, 0.9, 1.2, 1.6, 2.0, 2.5, 3.0, 3.6]:
		for i in 12:
			var at := global_position + Vector3(far, 0, 0).rotated(Vector3.UP, i * TAU / 12.0)
			var h := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(at + Vector3.UP * 0.75, at + Vector3.DOWN * 2.0, 1 | 2, [get_rid()]))
			if h.is_empty() or h.collider is Vehicle or absf(h.position.y - global_position.y) > 1.9 or _pinched(h.position, 0.02):
				continue
			var wall := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(global_position + Vector3.UP * 1.0, h.position + Vector3.UP * 1.0, 1, [get_rid()]))
			if wall:
				continue
			way_out = h.position
			return true
	return false


## Whether bodywork reaches into him there from more than a finger's breadth.
func _pinched(at: Vector3, slack := -0.05) -> bool:
	var q := PhysicsShapeQueryParameters3D.new()
	var c := CapsuleShape3D.new()
	c.radius = 0.27 + slack
	c.height = 1.36
	q.shape = c
	q.transform.origin = at + Vector3.UP * 1.08
	q.collision_mask = 2
	q.exclude = [get_rid()]
	return not get_world_3d().direct_space_state.intersect_shape(q, 1).is_empty()


func _ground(dt: float) -> void:
	if _squeeze(dt):
		return
	if grounded:
		top_y = global_position.y
		held_y = top_y
		held = 0.0
	else:
		top_y = maxf(top_y, global_position.y)
		if fall > 1.5 and global_position.y > held_y - 0.02: # falling, and not getting any lower: something holds him
			held += dt
			if held > 0.12:
				fall = 1.6
		else:
			held = 0.0
		held_y = minf(held_y, global_position.y) if fall > 0.0 else global_position.y
	var from := global_position + Vector3.UP * 0.75
	var q := PhysicsRayQueryParameters3D.create(from, from + Vector3.DOWN * 3.0, 1 | 2, [get_rid()])
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	var floor_y: float = hit.position.y if hit else -10.0 if not Under.below(global_position) else -14.0
	if fall < 0.0: # on the way up, as far as the ceiling lets him
		fall += 9.8 * dt
		if move_and_collide(Vector3.UP * maxf(0.0, -fall) * dt):
			fall = maxf(fall, 0.0)
		grounded = false
	elif hit and global_position.y <= floor_y + 0.06:
		global_position.y = lerpf(global_position.y, floor_y, 1.0 - exp(-dt * 16.0))
		if not grounded and fall > 2.0:
			Sfx.at(Sfx.rand("step", 6), global_position, -5.0, 0.85, 4.0)
		if not grounded and fall > 4.0:
			cam.shake(clampf(fall * 0.06, 0.3, 0.8))
		if not grounded and fall > 2.0:
			bend = maxf(bend, clampf((fall - 1.0) / 7.0, 0.0, 1.0))
			cam.kick(Vector3(-0.05 * bend - 0.01, 0.0, randf_range(-0.03, 0.03) * bend))
		if not grounded and fall > 7.0:
			Sfx.at(Sfx.rand("bodyfall", 3), global_position, -7.0, 1.1, 5.0)
			Sfx.voice("effort", VOICE, global_position + Vector3.UP * 1.2, -4.0)
		var how := minf(fall, sqrt(19.6 * maxf(0.0, top_y - floor_y)) + 0.8) if not grounded else 0.0 # no harder than the height was
		aloft = 0.0
		yelled = false
		fall = 0.0
		grounded = true
		if how > 5.0 and Rooftops.me:
			Rooftops.me.landed(self, how)
	else:
		fall += 9.8 * dt
		if Rooftops.me:
			fall = Rooftops.me.slowed(self, fall)
		global_position.y = maxf(floor_y, global_position.y - fall * dt)
		grounded = false
	if not grounded:
		aloft += dt
		if fall > 6.5 and not yelled:
			yelled = true
			Sfx.voice("fall", VOICE, global_position + Vector3.UP * 1.5, -6.0)
	if global_position.y < (-13.0 if Under.below(global_position) else -4.0):
		place(Vector3(5.6, 0.2, -33.0), 0.0)
	var up := PhysicsRayQueryParameters3D.create(from, from + Vector3.UP * 9.0, 1, [get_rid()])
	covered = move_toward(covered, 1.0 if get_world_3d().direct_space_state.intersect_ray(up) else 0.0, dt * 2.0)


func _fight(dt: float) -> void:
	arms.choose(dt)
	if arms.wheel:
		blocking = false
		charge = 0.0
		held_for = 0.0
		return
	if arms.run(dt):
		return
	blocking = can_act() and Input.is_action_pressed("block") and action == ""
	block_age = block_age + dt if blocking else 0.0
	chain = maxf(0.0, chain - dt)
	numb = maxf(0.0, numb - dt)
	queued = maxf(0.0, queued - dt)
	if action != "" and action_t > 0.06 and can_act() and Input.is_action_just_pressed("punch"):
		queued = 0.45
	if blocking:
		queued = 0.0
		combat = 1.2
	held_for = held_for + dt if can_act() and Input.is_action_pressed("punch") and not blocking and not click_used else 0.0
	if can_act() and action == "":
		if charge > 0.0 and (held_for == 0.0 or stamina < 0.05): # let go: here it comes
			_start_action("heavy" if charge > 0.35 else "punch")
		elif Input.is_action_just_pressed("punch") or queued > 0.0:
			_start_action("punch")
		elif Input.is_action_just_pressed("shove") and not had_f:
			_start_action("shove")
		elif held_for > 0.5: # still held after the first punch: the next one is wound up
			charge = minf(1.0, charge + dt / 0.55)
			combat = 2.0
	if action == "":
		return
	action_t += dt
	combat = 4.5
	if not action_done and action_t > _hit_at():
		action_done = true
		_strike()
	if action == "punch" and queued > 0.0 and action_done and action_t > _long() * 0.68: # one blow runs into the next
		_start_action("punch")
	if action_t > _long():
		action = ""


func _start_action(kind: String) -> void:
	action = kind
	action_t = 0.0
	action_done = false
	queued = 0.0
	mark = Game.world.crowd.nearest_in_front(global_position, forward(), 2.7, 0.72)
	if mark and mark.global_position.distance_to(global_position) > 1.75 and not mark.state in [Npc.S.FIGHT, Npc.S.PURSUE] and not _car_in_reach().is_empty():
		mark = null # it was the car he meant
	strong = opening > 0.0 and kind != "shove"
	opening = 0.0
	if kind != "shove":
		if weapon != "" and weapon != "crowbar":
			var way_ := Arms.form(weapon)
			blow = way_ + "2" if chain > 0.0 and blow == way_ else way_
			chain = arms.stat("time") + 0.5
		elif armed:
			blow = "bar2" if chain > 0.0 and blow == "bar" and kind != "heavy" else "bar"
			chain = 1.1
		elif kind == "heavy":
			blow = "heavy"
		else: # a jab first, then whatever follows best from the other hand
			blow = _next_blow() if chain > 0.0 else "jab"
			chain = 1.1
		action_side = Brawler.HAND.get(blow, "R")
		stamina = maxf(0.0, stamina - (0.24 if kind == "heavy" else arms.stat("tire") * (0.75 if Goods.has("grip") else 1.0) if weapon != "" else 0.05))
	else:
		blow = "shove"
	if mark:
		mark.evade(blow)
	var way := 1.0 if action_side == "L" else -1.0
	cam.kick({"cross": Vector3(-0.010, 0.030, 0.020), "hook": Vector3(0.0, -0.045, -0.045), "upper": Vector3(0.035, 0.018, 0.020), "body": Vector3(-0.045, 0.022, 0.018), "heavy": Vector3(-0.03, 0.05, 0.05), "bar": Vector3(-0.04, 0.03, 0.03), "bar2": Vector3(-0.02, -0.04, -0.03), "over": Vector3(-0.045, 0.035, 0.03), "elbow": Vector3(0.0, 0.05, 0.04), "kick": Vector3(0.035, 0.0, 0.01), "round": Vector3(0.01, 0.05, 0.05), "knee": Vector3(0.03, 0.02, 0.01)}.get(blow, Vector3(0.012, 0.02 * way, 0.012 * way)))


## What goes best after the last one: hands first, then a knee or an elbow in close, a kick with room for it, and something big to finish.
func _next_blow() -> String:
	var gap := mark.global_position.distance_to(global_position) if mark else 9.0
	if mark and mark.hp < 24.0 and blow != "jab":
		return ["upper", "over", "round", "kick"].pick_random() if gap > 1.0 else ["upper", "elbow", "knee"].pick_random()
	match blow:
		"jab":
			return "cross"
		"cross":
			return ["hook", "hook", "body"].pick_random()
		"hook", "body":
			return ["upper", "elbow", "knee"].pick_random() if gap < 1.1 else ["upper", "over", "kick", "round"].pick_random()
	return "jab"


## The follow-through of a throw: arms and body go out after it, and nobody gets shoved.
func toss() -> void:
	_start_action("shove")
	action_t = SHOVE_TIME * 0.14
	action_done = true
	combat = 0.8
	stamina = maxf(0.0, stamina - 0.06)


func _strike() -> void:
	var far := 1.6 if action == "shove" else (arms.stat("far") if weapon != "" else 1.75)
	var target := Game.world.crowd.nearest_in_front(global_position, forward(), far, 0.62)
	if Mates.me and Mates.me.struck(self, far, target, 0.0 if action == "shove" else (arms.power(action == "heavy") if weapon != "" else 1.0) * (30.0 if action == "heavy" else 14.0)):
		charge = 0.0
		return
	if target == null:
		if action != "shove" and weapon != "" and _smash():
			return
		if is_instance_valid(PunchBag.me) and PunchBag.me.struck(global_position, forward(), minf(1.6, arms.stat("far") - 0.2) if weapon != "" else 1.25, action, blow, 1.2 if weapon != "" else 1.0 if stamina > 0.12 else 0.7):
			cam.shake(0.42 if action == "heavy" else 0.12 if action == "shove" else 0.2)
			if action != "shove":
				Game.freeze_frame(0.07 if action == "heavy" else 0.03)
			charge = 0.0
			return
		var bodywork := _car_in_reach() if action != "shove" else {}
		if not bodywork.is_empty():
			var v: Vehicle = bodywork.collider
			v.vandalize(bodywork.position, forward(), armed, action == "heavy")
			cam.shake(0.34 if action == "heavy" else 0.2)
			return
		var q := PhysicsRayQueryParameters3D.create(cam.eye.origin, cam.eye.origin + forward() * 1.1, 1 | 2, [get_rid()])
		var wall := get_world_3d().direct_space_state.intersect_ray(q)
		if wall and Arms.target(wall.position):
			cam.shake(0.2)
		elif wall:
			Sfx.at(Sfx.rand("block", 3), q.to, -9.0)
			cam.shake(0.16)
		return
	var power := 1.0 if stamina > 0.25 else 0.65
	if action != "shove":
		var hard := randf_range(15.0, 22.0) * power * (arms.power(action == "heavy") if weapon != "" else 1.0) * (2.3 if action == "heavy" else 1.0) * (2.0 if strong else 1.0) * (1.0 if weapon != "" else 1.25 if Goods.has("boots") and blow in ["kick", "round", "knee"] else 1.12 if Goods.has("gloves") and blow not in ["kick", "round", "knee"] else 1.0)
		var hits: Array[Npc] = [target]
		if weapon == "chain": # everybody in front of him
			for n in Game.world.crowd.npcs:
				if is_instance_valid(n) and n != target and not n.guest and n.state not in [Npc.S.DOWN, Npc.S.DRIVE]:
					var to := (n.global_position - global_position) * Vector3(1, 0, 1)
					if to.length() < arms.stat("far") and to.normalized().dot(forward()) > 0.25:
						hits.append(n)
		for n in hits:
			n.take_hit(hard, global_position, false, action == "heavy" or strong or weapon == "sledge", armed and Arms.form(weapon) != "bat", blow)
		if weapon != "" and weapon != "crowbar":
			arms.landed(target.global_position + Vector3.UP * 1.3)
		cam.shake(0.52 if action == "heavy" or strong else 0.26)
		Game.freeze_frame(0.10 if action == "heavy" or strong else 0.045)
		charge = 0.0
	else:
		target.take_hit(6.0, global_position, true)
		cam.shake(0.18)


## A heavy one on something that is in the way of a job.
func _smash() -> bool:
	var crimes := Game.world.mission.crimes
	if weapon == "sledge" and Joint.me:
		Joint.me.smash(global_position + forward() * 1.2, 0.34 if action == "heavy" else 0.2)
	if weapon != "sledge" or crimes == null or crimes.active == null or not crimes.active.smash(global_position + forward() * 1.2, 0.34 if action == "heavy" else 0.2):
		return false
	cam.shake(0.6)
	return true


## The part of a car a blow lands on: what the player looks at, else the roof, the door or the hood in front of them. {} when there is none.
func _car_in_reach() -> Dictionary:
	var space := get_world_3d().direct_space_state
	var far := minf(2.2, arms.stat("far") - 0.3) if weapon != "" else 1.45
	var tries: Array = []
	if not cam.outside():
		tries.append([cam.eye.origin, -cam.eye.basis.z * (far + 0.25)])
	for turn: float in [0.0, 0.35, -0.35]:
		for h: float in [1.25, 0.8, 1.6]:
			tries.append([global_position + Vector3.UP * h, forward().rotated(Vector3.UP, turn) * far])
	for t: Array in tries:
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(t[0], t[0] + t[1], 1 | 2, [get_rid()]))
		if hit and hit.collider is Vehicle:
			return hit
	return {}


## The crowbar from the truck, out or put away.
func draw_bar(on: bool) -> void:
	draw("crowbar" if on else "")


## Whatever is on the belt, in the hand. "" puts it away.
func draw(id: String) -> void:
	if weapon == id:
		return
	weapon = id
	armed = id != "" and id != "knuckles"
	charge = 0.0
	action = ""
	body.free_arm("L")
	body.free_arm("R")
	body.tool(id)
	arms.changed(id)
	combat = 2.5 if id != "" else combat
	Sfx.at("clank", global_position, -20.0, 2.2)


## A blow from someone. Returns true when it landed. Blocked at the last moment it is turned aside, and who threw it is left open.
func take_hit(amount: float, from: Vector3, by: Npc = null) -> bool:
	if state == State.DOWN or Game.mode != Game.Mode.PLAY:
		return false
	var dir := (global_position - from)
	dir.y = 0.0
	dir = dir.normalized()
	var guarded := blocking and dir.dot(forward()) < -0.35
	if guarded and block_age < PARRY:
		Sfx.at(Sfx.rand("block", 3), cam.global_position, -1.0, 1.25)
		Sfx.at("clank" if armed else Sfx.rand("punch", 10), cam.global_position, -12.0, 1.9)
		cam.shake(0.3)
		Game.freeze_frame(0.12)
		opening = 1.1
		combat = 3.0
		if by:
			by.stagger(1.25)
		return false
	if guarded:
		Sfx.at(Sfx.rand("block", 3), cam.global_position, -4.0)
		stamina = maxf(0.0, stamina - 0.12)
		cam.shake(0.2)
		knock += dir * 1.0
		moves.hit(dir, 0.12, "shove")
		hurt(amount * 0.15)
		if by and randf() < 0.3:
			arms.knocked()
		return false
	Sfx.at(Sfx.rand("punch", 10), cam.global_position, 0.0)
	if randf() < 0.75 and hp > amount:
		Sfx.voice("hurt", VOICE, cam.global_position, -7.0, 0.05)
	knock += dir * 2.6
	moves.hit(dir, 0.6, by.blow if by else "cross")
	var side := signf(dir.dot(Vector3(-forward().z, 0, forward().x)))
	cam.kick(Vector3(0.10, side * 0.09, side * 0.13))
	cam.shake(0.5)
	hurt(amount)
	return true


func hurt(amount: float) -> void:
	if state == State.DOWN or amount <= 0.0 or Game.mode != Game.Mode.PLAY:
		return
	hp -= amount * (0.8 if numb > 0.0 else 1.0) * Goods.soft()
	since_hurt = 0.0
	hurt_taken.emit(amount)
	if hp <= 0.0:
		hp = 0.0
		_go_down(true)


func hit_by_car(v: Vehicle) -> void:
	var impact := v.linear_velocity.length()
	if since_hurt < 0.6:
		return
	if Mates.soft(v): # a friend at the wheel: out of the way with him, and that is all
		since_hurt = 0.0
		knock += v.linear_velocity.limit_length(9.0) * 0.8
		cam.shake(0.4)
		return
	Sfx.at(Sfx.rand("punch", 10), global_position, 4.0, 0.6)
	Sfx.voice("hurt", VOICE, global_position, -5.0, 0.05)
	knock += v.linear_velocity * 0.9
	cam.shake(1.0)
	cam.kick(Vector3(0.2, 0.2, 0.3))
	haul.drop()
	hurt(impact * 4.2)


func _go_down(dead: bool) -> void:
	state = State.DOWN
	haul.drop()
	charge = 0.0
	if dead:
		Sfx.voice("fall", VOICE, cam.global_position, -5.0)
	if car:
		car.throttle = 0.0
		car.brake = 1.0
	Game.set_mode(Game.Mode.DEAD if dead else Game.Mode.BUSTED)


# ---------------------------------------------------------------- cars

func _look_for_car(dt: float) -> void:
	focus = null
	if not can_act() or action != "" or blocking:
		progress = 0.0
		return
	var best := 1.9
	for v: Vehicle in Game.world.traffic.cars:
		if not is_instance_valid(v) or v.hp <= 0.0 or v.linear_velocity.length() > 3.5:
			continue
		if v.global_position.distance_squared_to(global_position) > 25.0 or not Haul.same_floor(v.global_position, global_position):
			continue
		if v is Bike and v.aboard != null:
			continue
		if v.ghost and not v.driver is Nick: # being asked for
			continue
		if v.hitched and (Game.world.traffic.tow.hitch.busy() or Game.world.traffic.tow.linear_velocity.length() > 0.8):
			continue
		for sx: float in [-1.0, 1.0]:
			var gap := v.door_pos(sx).distance_to(global_position)
			var facing := (v.global_position - global_position).normalized().dot(forward())
			if gap < best and facing > 0.1:
				best = gap
				focus = v
				break_side = sx
	if focus == null:
		progress = 0.0
		return
	if focus.driver is Nick:
		_offer_seat(focus)
		return
	if focus is Bike and (focus as Bike).fallen:
		saddle.lift(focus, dt)
		focus = null
		return
	if int(focus.get_meta("wheels_off", 0)) > 0: # it goes nowhere like that
		prompt = "No driving that, it has %s" % ("no wheels" if focus.get_meta("wheels_off") == focus.visual.wheels.size() else "wheels missing")
		prompt_action = ""
		focus = null
		progress = 0.0
		return
	if focus.driver:
		prompt = "Hold to drag the driver out" if not focus is Bike else "Hold to pull them off it"
	elif focus.locked:
		prompt = "Hold to break in" if not focus is Bike else "Hold to break the lock"
	elif focus is Bike and not focus.hitched:
		prompt = "Get on"
	else:
		prompt = "Get in and take it off the hook" if focus.hitched else "Get in"
	var click := handles.on_driver(focus) and Input.is_action_just_pressed("punch")
	click_used = click_used or click
	by_click = click
	if focus.driver or focus.locked:
		if Input.is_action_pressed("interact") or click:
			state = State.BREAK_IN
			progress = 0.0
	elif Input.is_action_just_pressed("interact") or click:
		_enter(focus)


func _break_in(dt: float) -> void:
	velocity = Vector3.ZERO
	if is_instance_valid(focus): # look down at the lock while working
		var to := focus.door_pos(break_side).lerp(focus.global_position, 0.45) - global_position
		cam.yaw = lerp_angle(cam.yaw, atan2(-to.x, -to.z), 1.0 - exp(-dt * 5.0))
		cam.pitch = lerpf(cam.pitch, -0.55, 1.0 - exp(-dt * 5.0))
	var held := can_act() and (Input.is_action_pressed("interact") or (by_click and Input.is_action_pressed("punch")))
	var gone := not is_instance_valid(focus) or focus.linear_velocity.length() > 5.0 or focus.door_pos(break_side).distance_to(global_position) > 2.6
	if not held or gone or knock.length() > 1.0:
		state = State.FOOT
		progress = 0.0
		return
	var occupied := focus.driver != null
	prompt = ("Dragging the driver out" if not focus is Bike else "Pulling them off it") if occupied else "Forcing the lock"
	var before := progress
	progress += dt / (1.15 if occupied else minf(0.5 if Goods.has("picks") else 9.0, arms.stat("open") if weapon != "" else 2.3)) * (2.0 if focus is Bike and not occupied else 1.0) # there is only the one on the fork of a motorcycle; the crowbar makes short work of a lock
	if int(before * 5.0) != int(progress * 5.0):
		Sfx.at("lock", focus.door_pos(break_side), -9.0, randf_range(0.85, 1.2), 3.0)
		cam.shake(0.1)
	if occupied and focus.driver is Npc:
		focus.hold()
	if progress < 1.0:
		return
	progress = 0.0
	if occupied:
		var victim: Npc = focus.driver
		victim.pulled_out(focus, break_side)
		Sfx.at("door_open", global_position, -3.0)
		Game.crime(0.8, global_position)
	else:
		if focus is Bike:
			Sfx.at("clank", focus.door_pos(break_side), -6.0, 1.5)
			if not focus.has_alarm: # nothing goes off, but somebody may have heard the lock
				Game.world.crowd.owner_alerted(focus)
		else:
			Sfx.at(Sfx.rand("glass", 2), focus.door_pos(break_side), -2.0)
		focus.locked = false
		if focus.has_alarm:
			focus.start_alarm()
			Game.world.crowd.owner_alerted(focus)
		Game.crime(0.55, global_position)
	_enter(focus)


## Beside a friend, or behind him.
func _offer_seat(v: Vehicle) -> void:
	focus = null
	progress = 0.0
	var no := Share.here().free_seat(v)
	if no < 0:
		return
	prompt = "Ride along"
	if Input.is_action_just_pressed("interact"):
		ride_along(v, no)


func ride_along(v: Vehicle, no: int) -> void:
	car = v
	rides = no
	state = State.CAR
	action = ""
	charge = 0.0
	draw_bar(false)
	blocking = false
	velocity = Vector3.ZERO
	collision_layer = 0
	collision_mask = 0
	v.audio_on()
	body.top_level = false
	body.reparent(v, false)
	body.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_INHERIT
	body.sit_in(v, float(no))
	cam.enter_car(v)
	if not v is Bike:
		Sfx.at("door_close", v.global_position, -2.0)


## The car he sits in goes on somebody's hook: he stays where he is, and steers nothing until it is let down.
func sit_back(no: int) -> void:
	rides = no
	car.is_player = false
	car.hold()


func drive_again() -> void:
	rides = -1
	car.is_player = true
	car.driver = self
	car.freeze = false
	car.engine_on = true
	car.lights_on = true


func _enter(v: Vehicle) -> void:
	rides = -1
	if v.hitched:
		Game.world.traffic.tow.hitch.set_down()
	car = v
	state = State.CAR
	focus = null
	action = ""
	charge = 0.0
	var held := weapon
	draw_bar(false)
	blocking = false
	velocity = Vector3.ZERO
	if v is Bike:
		saddle.mount(v, held)
	if v.ai:
		v.ai.queue_free()
		v.ai = null
	v.driver = self
	v.is_player = true
	if v.is_police and Badge.here():
		v.police_lights = false
		Game.world.police.units.erase(v)
	v.freeze = false
	v.audio_on()
	v.make_spray()
	v.make_wipers()
	if not v.crashed.is_connected(_on_crash):
		v.crashed.connect(_on_crash)
	for l in v.head_lights:
		l.shadow_enabled = Settings.quality > 0
	v.tail_light.shadow_enabled = false
	collision_layer = 0
	collision_mask = 0
	if v == Game.world.traffic.spare and is_instance_valid(v):
		Game.world.traffic.swap_trucks()
	hotwire = 0.0 if v.engine_on or v.stolen or v == Game.world.traffic.tow else (1.7 if not v is Bike else 0.6)
	if v == Game.world.traffic.tow or v.stolen:
		_start_engine()
	if not v.stolen and v != Game.world.traffic.tow:
		v.stolen = true
		Game.stats.cars += 1
	body.top_level = false
	body.reparent(v, false)
	body.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_INHERIT
	body.sit_in(v)
	cam.enter_car(v)
	if v is Bike: # nothing to shut, and no radio
		Sfx.at("clank", v.global_position, -16.0, 0.8, 4.0)
		return
	Sfx.at("door_close", v.global_position, -2.0)
	_tune_radio(randi() % 3 if radio_i < 0 else radio_i)


func _start_engine() -> void:
	Sfx.at("starter", car.global_position, -4.0)
	car.engine_on = true
	car.lights_on = true
	if car.alarm > 6.0:
		car.alarm = 6.0


## Getting out works at any speed. Out of a moving car you tumble, and the car rolls on until it stops by itself.
func _exit_car() -> void:
	var v := car
	var going := v.linear_velocity
	var rolling := going.length() > 3.0
	var spot := v.door_pos(-1.0)
	for sx: float in [-1.0, 1.0]:
		spot = v.door_pos(sx)
		var q := PhysicsShapeQueryParameters3D.new()
		var ball := SphereShape3D.new()
		ball.radius = 0.28
		q.shape = ball
		q.transform.origin = spot + Vector3.UP * 0.95
		q.collision_mask = 1 | 2
		if get_world_3d().direct_space_state.intersect_shape(q, 1).is_empty():
			break
	release_car()
	if rolling:
		v.coast()
	global_position = Vector3(spot.x, v.global_position.y + 0.1, spot.z)
	reset_physics_interpolation()
	collision_layer = 8
	collision_mask = 1 | 2 | 4 | UNDER
	state = State.FOOT
	cam.leave_car(v)
	if not v is Bike:
		Sfx.at("door_open", v.global_position, -3.0)
	if not rolling:
		return
	var out := (global_position - v.global_position) * Vector3(1, 0, 1)
	knock = going.limit_length(8.5) * 0.9 + out.normalized() * 1.6
	since_hurt = 0.0 # and not straight under the back wheel
	cam.shake(clampf(going.length() * 0.07, 0.2, 1.1))
	cam.kick(Vector3(-0.25, 0.15, 0.35) * clampf(going.length() / 14.0, 0.2, 1.0))
	Sfx.at(Sfx.rand("bodyfall", 3), global_position, -2.0)
	if going.length() > 7.0 and not v.has_meta("derby"):
		Sfx.voice("hurt", VOICE, global_position, -5.0, 0.08)
		hurt(minf((going.length() - 7.0) * 1.7, 48.0))


func release_car() -> void:
	var v := car
	car = null
	if v is Bike:
		saddle.unmount(v)
	if rides <= 0:
		v.driver = null
	if rides < 0:
		v.is_player = false
		v.hold()
		v.engine_on = false
		v.lights_on = false
	rides = -1
	if v.crashed.is_connected(_on_crash):
		v.crashed.disconnect(_on_crash)
	for l in v.head_lights:
		l.shadow_enabled = false
	if radio:
		radio.queue_free()
		radio = null
	body.pose.sit = 0.0
	body.pose.lean = Vector3.ZERO
	moves.rest()
	body.pose.ik.clear()
	body.reparent(self, false)
	body.top_level = true
	body.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF


func _drive(dt: float) -> void:
	if not is_instance_valid(car):
		return
	global_position = car.global_position
	if rides >= 0:
		if can_act():
			if Input.is_action_just_pressed("camera"):
				cam.toggle_view()
			if Input.is_action_just_pressed("interact"):
				_exit_car()
				return
		if Mates.me:
			Mates.me.ride(self, dt)
		return
	if hotwire > 0.0:
		hotwire -= dt
		car.hold()
		if hotwire <= 0.0:
			_start_engine()
		return
	if not can_act():
		car.hold()
		if Badge.here() and not Badge.me.quiz.is_empty():
			Badge.me.drive(self, dt)
		return
	car.throttle = Input.get_action_strength("gas")
	car.brake = Input.get_action_strength("brake")
	car.steer = Input.get_action_strength("left") - Input.get_action_strength("right")
	car.handbrake = Input.is_action_pressed("handbrake")
	if Input.is_action_just_pressed("lights"):
		if car.is_police and Badge.here():
			Badge.me.switch(car)
		else:
			car.lights_on = not car.lights_on
		Sfx.at("lock", car.global_position, -14.0, 1.6, 2.0)
	if car.hp <= 0.0 and absf(car.speed) < 2.0:
		prompt = "The engine is dead. Get out"
	if Input.is_action_just_pressed("horn"):
		if car.kind == "tow" and Goods.has("horn"):
			Sfx.at("horn", car.global_position, 1.0, 0.46, 16.0)
			Sfx.at("horn", car.global_position, 0.0, 0.58, 16.0)
			Game.world.crowd.startle(car.global_position, 20.0)
		else:
			car.honk()
			Game.world.crowd.startle(car.global_position, 9.0)
	if Input.is_action_just_pressed("camera"):
		cam.toggle_view()
	if car is Bike:
		saddle.ride(car, dt)
		if car == null:
			return
	elif Input.is_action_just_pressed("radio"):
		_tune_radio((radio_i + 1) % 4)
		Game.notice.emit(Radio.STATIONS[radio_i].name if radio_i < 3 else "Radio off")
	for i in PlayerCamera.SHOTS:
		if Input.is_action_just_pressed("view%d" % (i + 1)):
			cam.set_shot(i + 1)
	if car.hitch:
		car.hitch.offer(self)
		if car.hitch.busy(): # stand still while the gear works
			car.throttle = 0.0
			car.brake = 0.0
			car.handbrake = true
	if Input.is_action_just_pressed("interact"):
		_exit_car()


func _tune_radio(i: int) -> void:
	radio_i = i
	if radio:
		radio.queue_free()
		radio = null
	if i < 3 and car:
		radio = Radio.new(i, car)


func _on_crash(force: float) -> void:
	if Badge.here():
		Badge.me.crashed(force)
	cam.shake(clampf(force / 9.0, 0.15, 1.2))
	cam.kick(Vector3(0.05, 0, 0.04) * clampf(force / 6.0, 0.2, 1.5))
	if force > 5.5 and not car is Bike and not car.has_meta("derby"): # coming off one of those has its own price
		hurt((force - 5.0) * 2.0)


# ---------------------------------------------------------------- body and hands

func _process(dt: float) -> void:
	if state == State.CAR or car and state == State.DOWN:
		_hands_in_car(dt)
		return
	if Mates.me and Mates.me.lies(self):
		return
	if cam.view == PlayerCamera.View.FOOT:
		cam.track(dt)
	var at := get_global_transform_interpolated().origin
	var seen := cam.outside()
	if Hangout.seated() and state == State.FOOT:
		Hangout.me.pose(self, seen)
		return
	var way := cam.yaw
	if seen and cam.foot_shot == 2 and combat <= 0.0 and not blocking and state == State.FOOT: # seen from behind, he turns the way he walks
		way = atan2(-velocity.x, -velocity.z) if Vector3(velocity.x, 0, velocity.z).length() > 0.4 else body_yaw
	if seen and action != "" and is_instance_valid(mark) and mark.alive(): # squares up to him
		way = atan2(at.x - mark.global_position.x, at.z - mark.global_position.z)
	body_yaw = lerp_angle(body_yaw, way, 1.0 - exp(-dt * 11.0)) if seen else way
	var yaw := Basis(Vector3.UP, body_yaw)
	body.pose.hide_head = not seen
	# the running pose leans forward, so slide the body back until its head is behind the camera
	var ahead := -(body.global_transform.affine_inverse() * body.pose.head_at).z if body.pose.head_at != Vector3.ZERO else 0.0
	body_back = lerpf(body_back, clampf(ahead + 0.16, 0.13 + maxf(0.0, -cam.pitch) * 0.24, 0.75) if not seen else 0.0, 1.0 - exp(-dt * 14.0))
	body.global_transform = Transform3D(yaw, at + yaw * Vector3(0, 0, body_back))
	var spd := Vector3(velocity.x, 0, velocity.z).length()
	var back := velocity.dot(yaw * Vector3.FORWARD) < -0.3
	if spd < 0.25:
		body.play("idle")
	elif spd < 2.3:
		body.play("walk", spd / 1.35 * (-1.0 if back else 1.0))
	elif spd < 4.2:
		body.play("run", spd / 3.1)
	else:
		body.play("sprint", spd / 5.0)
	var fighting := (combat > 0.0 or action != "" or blocking) and haul.who == null and haul.thing == null and state == State.FOOT
	moves.act = blow if action != "" else ("" if charge <= 0.0 else (weapon if weapon != "" and weapon != "crowbar" else "bar" if armed else "heavy"))
	if action != "":
		var long := _long()
		var hit := _hit_at()
		moves.k = 0.5 * action_t / hit if action_t < hit else 0.5 + 0.5 * (action_t - hit) / (long - hit)
		if action == "heavy" and armed: # it starts wound up
			moves.k = maxf(moves.k, 0.3 + 0.2 * minf(1.0, action_t / hit) if action_t < hit else 0.5)
	else:
		moves.k = 0.3 * charge if armed else 0.0
	moves.guard = blocking
	var gone := moves.w > 0.0
	moves.update(dt, fighting, not seen)
	if not seen:
		body.pose.lean.x += clampf(-cam.pitch * 0.35, 0.0, 0.35)
		body.pose.head_look = Vector2.ZERO
	body.pose.lean.x += cam.stoop * 1.2
	if Rooftops.me and Rooftops.me.hands(self):
		return
	if _aloft(dt, seen):
		return
	if seen and Arms.gun(weapon):
		arms.carried(body, weapon, clampf(combat * 1.4, 0.0, 1.0))
		return
	if seen and moves.w > 0.0:
		return
	if seen and gone and not armed:
		body.free_arm("L")
		body.free_arm("R")
	_hands_on_foot(dt)


## Off the ground: knees up after a jump, arms and legs all over the place in a long fall, and down into the knees when it ends.
## True when it has the hands too.
func _aloft(dt: float, seen: bool) -> bool:
	var off := state == State.FOOT and not grounded and (aloft > 0.16 or fall < 0.0)
	loft = move_toward(loft, 1.0 if off else 0.0, dt * (6.0 if off else 7.0))
	bend = move_toward(bend, 0.0, dt * lerpf(2.6, 1.1, clampf(bend, 0.0, 1.0)))
	if loft <= 0.0 and bend <= 0.0:
		return false
	var wild := smoothstep(3.6, 7.0, fall) * loft
	var t := Time.get_ticks_msec() * 0.001 * 9.0
	var sink := sin(minf(1.0, bend * 1.3) * PI * 0.5)
	body.pose.stand = maxf(body.pose.stand, 0.001)
	body.pose.hips += Vector3(0.0, -0.44 * sink, -0.10 * sink)
	body.pose.lean += Vector3(0.10 * loft - 0.22 * wild + 0.62 * sink, sin(t * 0.5) * 0.12 * wild, sin(t * 0.7) * 0.10 * wild)
	if seen:
		body.pose.head_look += Vector2(0.25 * wild - 0.35 * sink, 0.0)
	if loft > 0.0:
		for s: String in ["L", "R"]:
			var o := 1.0 if s == "R" else -1.0
			var ride := sin(t + (PI if s == "R" else 0.0)) # legs pedal against each other
			var at := Vector3(-o * 0.12, 0.20 + (0.10 if s == "L" else 0.0), 0.14 if s == "L" else -0.16)
			at = at.lerp(Vector3(-o * 0.15, 0.24 + 0.12 * cos(t + (PI if s == "R" else 0.0)), 0.30 * ride), wild)
			body.pose.legs[s] = {"at": at, "w": smoothstep(0.0, 1.0, loft), "turn": -o * 0.10, "heel": 0.55}
	elif action == "" and moves.w <= 0.0:
		body.pose.legs.clear()
	if action != "" or blocking or weapon != "" or armed or haul.who or haul.thing or grab.stage != "" or (Wagon.mine and Wagon.mine.held):
		return false
	var w := maxf(smoothstep(0.0, 1.0, loft), smoothstep(0.0, 0.5, bend))
	if w < 0.02:
		return false
	for s: String in ["L", "R"]:
		var o := 1.0 if s == "R" else -1.0
		var round_ := t * 1.15 + (1.9 if s == "R" else 0.0)
		if seen:
			var up := Vector3(o * 0.42, 1.18, -0.20).lerp(Vector3(o * (0.56 + 0.06 * sin(round_)), 1.56 + 0.20 * sin(round_), -0.08 + 0.24 * cos(round_)), wild)
			var at := up.lerp(Vector3(o * 0.30, 0.62, -0.42), sink * (1.0 - loft))
			body.arm(s, at, w, {"fist": 0.12, "dir": Vector3(o * 0.8, lerpf(-0.1, 0.5, wild), -0.5), "palm": Vector3(0, -1, -0.2), "pole": Vector3(o * 0.6, -0.8, 0.5)})
		else:
			var at := Vector3(o * 0.33, -0.30, -0.46).lerp(Vector3(o * (0.36 + 0.05 * sin(round_)), -0.10 + 0.13 * sin(round_), -0.48 + 0.10 * cos(round_)), wild)
			at = at.lerp(Vector3(o * 0.24, -0.40, -0.50), sink * (1.0 - loft))
			_hand(s, at, w, 0.12)
	return true


func _hands_on_foot(dt: float) -> void:
	if state == State.BREAK_IN and is_instance_valid(focus):
		var t := Time.get_ticks_msec() * 0.001
		var jig := Vector3(sin(t * 17.0), sin(t * 23.0), sin(t * 13.0)) * 0.012
		_hand("L", Vector3(-0.17, -0.30, -0.52) + jig, 1.0, 0.7)
		_hand("R", Vector3(0.12, -0.24, -0.56) - jig, 1.0, 0.8)
		return
	if grab.who and grab.stage != "knot": # the left arm round them from behind, the right hand on their shoulder
		body.arm("L", Vector3(0.02, 1.36, -0.60), 1.0, {"fist": 0.6, "dir": Vector3(1.0, 0.15, -0.1), "palm": Vector3(0, 0, 1), "pole": Vector3(-1.0, -0.5, 0.0)})
		if weapon == "":
			body.arm("R", Vector3(0.10, 1.43, -0.40), 1.0, {"fist": 0.45, "dir": Vector3(-0.3, 0.1, -1.0), "palm": Vector3(0, -1, 0), "pole": Vector3(1.0, -0.8, 0.2)})
			return
	if cam.outside() and Arms.HOLD.has(Arms.form(weapon)) and haul.who == null and haul.thing == null:
		arms.carried(body, weapon, 0.0)
		if not Arms.LIST[weapon].has("two"):
			body.free_arm("L", dt * 3.0)
		return
	if arms.hands(dt):
		return
	if haul.thing: # a hand on either side of it
		var j := haul.thing
		var inv := body.global_transform.basis.inverse()
		var turn := haul.anchor.global_basis
		for s: String in ["L", "R"]:
			var o := 1.0 if s == "R" else -1.0
			var at := j.global_position + turn * Vector3(o * minf(j.size.x * 0.46, 0.34), -j.size.y * 0.08, 0.04)
			body.arm(s, body.to_local(at), haul.lift, {"fist": 0.35, "dir": inv * (turn * Vector3(-o * 0.15, 0.1, -1.0)), "palm": inv * (turn * Vector3(-o, 0.25, 0.0)), "pole": Vector3(o * 0.75, -1.0, 0.25)})
		return
	if haul.who: # one arm round the legs
		_hand("R", Vector3(0.20, -0.34, -0.30), haul.lift, 0.55)
		body.free_arm("L", dt * 3.0)
		return
	if combat <= 0.0 and action == "":
		body.free_arm("L", dt * 3.0)
		if armed: # carried low, ready
			_hand("R", Vector3(0.25, -0.50, -0.30), 1.0, 0.95)
		else:
			body.free_arm("R", dt * 3.0)
		return
	var sway := sin(Time.get_ticks_msec() * 0.0021) * 0.008
	var guard := {"L": Vector3(-0.17, -0.21 + sway, -0.42), "R": Vector3(0.16, -0.23 - sway, -0.36)}
	if blocking:
		guard = {"L": Vector3(-0.10, -0.12, -0.38), "R": Vector3(0.10, -0.14, -0.34)}
	if charge > 0.0 and action == "":
		var shake := sin(Time.get_ticks_msec() * 0.05) * 0.004 * charge
		guard.R = (guard.R as Vector3).lerp(Vector3(0.36, -0.10 + shake, -0.10) if not armed else Vector3(0.34, 0.08 + shake, -0.14), smoothstep(0.0, 1.0, charge))
	elif action == "heavy" or (action == "punch" and armed): # a swing from over the shoulder, or a hook with the whole body behind it
		var k := action_t / (HEAVY_TIME if action == "heavy" else BAR_TIME)
		var hit := (HEAVY_HIT / HEAVY_TIME) if action == "heavy" else (BAR_HIT / BAR_TIME)
		var up := Vector3(0.34, 0.08, -0.14) if armed else Vector3(0.36, -0.10, -0.10)
		var wind := smoothstep(0.0, hit * 0.62, k) if action == "punch" else 1.0
		var reach := smoothstep(hit * 0.62, hit * 1.08, k)
		var back := smoothstep(hit * 1.5, 1.0, k)
		var tip := Vector3(-0.10, -0.26, -0.74) if armed else Vector3(-0.05, -0.08, -0.84)
		if blow == "bar2": # the backhand
			up = Vector3(-0.32, 0.02, -0.26)
			tip = Vector3(0.22, -0.20, -0.72)
		guard.R = (guard.R as Vector3).lerp(up, wind).lerp(tip, reach).lerp(Vector3(0.16, -0.23, -0.36), back)
	elif action == "punch" and blow in Brawler.LEGS: # the hands swing against the leg
		var u := sin(clampf(action_t / _long(), 0.0, 1.0) * PI)
		guard.L += (Vector3(0.03, -0.14, -0.10) if blow == "knee" else Vector3(-0.03, 0.02, 0.05)) * u
		guard.R += (Vector3(-0.02, -0.12, -0.14) if blow == "knee" else Vector3(0.16, -0.16, 0.16)) * u
	elif action == "punch":
		var o: float = 1.0 if action_side == "R" else -1.0
		var k := action_t / _long()
		var reach := smoothstep(0.12, 0.36, k) * (1.0 - smoothstep(0.42, 1.0, k))
		var wind := smoothstep(0.0, 0.12, k) * (1.0 - smoothstep(0.12, 0.3, k))
		var from: Vector3 = guard[action_side]
		match blow:
			"hook", "elbow": # round from the side, elbow high, and on across
				from = from.lerp(Vector3(o * 0.44, -0.20, -0.30), smoothstep(0.0, 0.22, k) * (1.0 - smoothstep(0.55, 1.0, k)))
				guard[action_side] = from.lerp(Vector3(o * 0.04, -0.09, -0.62), reach) + Vector3(-o * 0.20, 0, 0.12) * smoothstep(0.36, 0.6, k) * (1.0 - smoothstep(0.6, 1.0, k))
			"upper": # dips, and comes up under the chin
				from += Vector3(0.05, -0.30, 0.10) * smoothstep(0.0, 0.18, k) * (1.0 - smoothstep(0.24, 0.4, k))
				guard[action_side] = from.lerp(Vector3(o * 0.02, 0.0, -0.58), reach) + Vector3(0, 0.12, 0) * smoothstep(0.36, 0.55, k) * (1.0 - smoothstep(0.55, 1.0, k))
			"body":
				guard[action_side] = from.lerp(Vector3(o * 0.02, -0.38, -0.74), reach) + Vector3(o * 0.05, -0.10, 0.12) * wind
			_:
				guard[action_side] = from.lerp(Vector3(o * 0.03, -0.10, -0.80), reach) + Vector3(o * 0.05, -0.03, 0.10) * wind
		var rest := "L" if action_side == "R" else "R" # the other hand comes back to the chin as the shoulders turn
		guard[rest] = (guard[rest] as Vector3) + Vector3(o * 0.03, 0.05, 0.08) * reach
	elif action == "shove":
		var k := action_t / SHOVE_TIME
		var reach := smoothstep(0.1, 0.32, k) * (1.0 - smoothstep(0.45, 1.0, k))
		for s: String in ["L", "R"]:
			guard[s] = (guard[s] as Vector3).lerp(Vector3(-0.13 if s == "L" else 0.13, -0.20, -0.74), reach)
	var w := clampf(combat * 1.4, 0.0, 1.0)
	for s: String in ["L", "R"]:
		hand_at[s] = (hand_at.get(s, guard[s]) as Vector3).lerp(guard[s], 1.0 - exp(-dt * 48.0))
		_hand(s, hand_at[s], w, 0.15 if action == "shove" else 1.0)


## Places a hand relative to the camera.
## What a step does to a thing in his hands, as he sees it: a little to the side and down, never more than a finger's width.
func gait() -> Vector3:
	var much := clampf(Vector3(velocity.x, 0, velocity.z).length() / 3.0, 0.0, 1.4) if grounded else 0.0
	var side := sin(stride * PI - 0.5)
	sway = sway.lerp(Vector3(side * 0.009, -side * side * 0.010, 0.0) * much * (0.3 if arms.steady > 0.5 else 1.0), 1.0 - exp(-get_process_delta_time() * 14.0))
	return sway


var sway := Vector3.ZERO
func _hand(s: String, at: Vector3, w: float, fist: float) -> void:
	var view := cam.eye if state != State.CAR else cam.global_transform
	var o := 1.0 if s == "R" else -1.0
	if armed and o > 0.0 and state == State.FOOT:
		at += gait()
	var dir := view.basis * (Vector3(-o * 0.12, 1.0, -0.3) if action == "shove" else (Vector3(-o * 0.2, 0.9, -0.55) if blocking else Vector3(-o * 0.10, 0.35, -1.0)))
	if armed and o > 0.0 and action != "shove" and not haul.who: # held so the bar stands up out of the fist, and comes down with the swing
		dir = view.basis * Vector3(-0.35, 0.10, -1.0)
	if action == "punch" and not armed and s == action_side and blow in ["hook", "upper", "elbow"]:
		dir = view.basis * (Vector3(-o * 0.9, 0.15, -0.5) if blow != "upper" else Vector3(-o * 0.1, 1.0, -0.4))
	var palm := view.basis * (Vector3(-o, 0.0, 0.35) if blocking else (Vector3(0, 0, -1.0) if action == "shove" else Vector3(-o * 0.8, -0.6, 0)))
	var inv := body.global_transform.basis.inverse()
	body.arm(s, body.to_local(view * at), w, {"loose": armed and o > 0.0 and state == State.FOOT, "fist": fist, "dir": inv * dir, "palm": inv * palm, "pole": Vector3(o * 0.75, -1.0, 0.25)})


func _hands_in_car(_dt: float) -> void:
	if rides > 0:
		body.pose.hide_head = cam.view == PlayerCamera.View.DASH and state != State.DOWN
		if state != State.DOWN and Mates.me:
			Mates.me.hands(self)
		return
	body.drive_pose(car, hotwire > 0.0)
	if car is Bike:
		saddle.arm(car)
	body.pose.hide_head = cam.view == PlayerCamera.View.DASH
