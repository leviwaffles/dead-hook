class_name Nick extends Node3D
## Another player, as seen from here: a body, a name, and what he is doing. Nothing in here decides anything.
var id := 0
var body: Human
var solid: AnimatableBody3D
var anchor := Node3D.new()       # what he carries hangs on this
var buf: Array = []              # {t, at, yaw, anim, speed, pose, car, seat, vel, weapon, state}
var car: Vehicle
var seat := -1
var at := Vector3.ZERO
var yaw := 0.0
var vel := Vector3.ZERO
var weapon := ""
var worn := ""
var state := 0
var hp := 100
var wanted := 0
var down := false
var jailed := false
var laid := false                # his body lies, and is moved by hand
var label: Label3D
var worst_jump := 0.0            # for the tests: the biggest step between two frames that speed does not explain
var was_at := Vector3.INF


func setup(number: int, card: Dictionary) -> void:
	id = number
	name = "nick%d" % number
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	body = Human.new()
	add_child(body)
	_clothe(card)
	anchor.top_level = true
	add_child(anchor)
	solid = AnimatableBody3D.new()
	solid.sync_to_physics = false
	solid.collision_layer = 8
	solid.collision_mask = 0
	solid.top_level = true
	var cs := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.27
	cap.height = 1.36
	cs.shape = cap
	cs.position.y = 1.08
	solid.add_child(cs)
	add_child(solid)
	label = Label3D.new()
	label.text = str(card.get("name", "Nick"))
	label.modulate = card.get("color", Color.WHITE)
	label.font = load("res://assets/fonts/Overpass.ttf")
	label.font_size = 40
	label.pixel_size = 0.0022
	label.outline_size = 8
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.top_level = true
	label.visibility_range_end = 60.0
	add_child(label)


func _clothe(card: Dictionary) -> void:
	worn = str(card.get("wear", "work"))
	var o: Dictionary = Closet.OUTFITS.get(worn, Closet.OUTFITS.work)
	body.setup(o.model, o.opts)
	body.pose.hide_head = false


## Changed his clothes: the same man in another model.
func dress(card: Dictionary) -> void:
	label.text = str(card.get("name", "Nick"))
	label.modulate = card.get("color", Color.WHITE)
	if str(card.get("wear", "work")) == worn:
		return
	var v := car
	var s := seat
	if v:
		_board(null, -1)
	body.queue_free()
	body = Human.new()
	add_child(body)
	_clothe(card)
	body.tool(weapon)
	if v:
		_board(v, s)


func where() -> Vector3:
	return car.global_position if is_instance_valid(car) else at


func velocity_now() -> Vector3:
	return car.linear_velocity if is_instance_valid(car) else vel


func hear(s: Dictionary) -> void:
	if not buf.is_empty() and s.t <= buf[-1].t: # overtaken by a later one
		return
	buf.append(s)
	if buf.size() > 24:
		buf.pop_front()
	state = s.state
	hp = s.hp
	wanted = s.flags & 7
	down = s.flags & 8 != 0
	jailed = s.flags & 16 != 0
	if s.weapon != weapon:
		weapon = s.weapon
		body.tool(weapon)


func _process(_dt: float) -> void:
	if buf.is_empty() or Net.me == null:
		return
	var last: Dictionary = buf[-1]
	var share := Net.me.share
	var v: Vehicle = share.vehicle(last.car) if last.car != 0 else null
	if car != null and not is_instance_valid(car):
		car = null
	if not is_instance_valid(body): # it went with the car he sat in
		car = null
		body = Human.new()
		add_child(body)
		_clothe(Net.me.cards.get(id, {}))
		body.tool(weapon)
	if v != car or (v and int(last.seat) != seat):
		_board(v, int(last.seat))
	body.visible = car != null or last.car == 0
	if car:
		at = car.global_position
		vel = car.linear_velocity
		if seat <= 0:
			body.drive_pose(car)
		elif not car is Bike and not down:
			Share.wear_arms(body.pose, last.pose)
		if laid and Mates.me:
			Mates.me.show(self)
		label.global_position = car.global_position + Vector3.UP * (float(car.d.height) + 0.35)
		was_at = Vector3.INF
		return
	var t := Net.me.clock_of(id) - share.behind(id)
	var a: Dictionary = buf[0]
	var b: Dictionary = last
	for i in range(buf.size() - 1, 0, -1):
		if buf[i - 1].t <= t:
			a = buf[i - 1]
			b = buf[i]
			break
	var k := clampf((t - a.t) / maxf(b.t - a.t, 1.0), 0.0, 1.0) if b.t > a.t else 1.0
	var p: Vector3 = (a.at as Vector3).lerp(b.at, k)
	if t > b.t: # nothing newer has come: on along the same way for a moment
		p = (b.at as Vector3) + (b.vel as Vector3) * minf(t - b.t, 180.0) * 0.001
	p = Below.moved_on(p, share.behind(id) * 0.001)
	if was_at != Vector3.INF and p.y > -4.0:
		var step := was_at.distance_to(p) - maxf((b.vel as Vector3).length(), (a.vel as Vector3).length()) * get_process_delta_time() * 1.6
		worst_jump = maxf(worst_jump, step)
	was_at = p
	at = p
	vel = b.vel
	yaw = lerp_angle(a.yaw, b.yaw, k)
	var tr := Transform3D(Basis(Vector3.UP, yaw), at)
	body.global_transform = tr
	anchor.global_transform = tr
	label.global_position = at + Vector3.UP * (0.75 if down else 2.05)
	if Mates.me and Mates.me.show(self):
		return
	if body.rag.is_empty():
		body.play(b.anim, b.speed)
		var on: bool = b.anim == "sit" # on the roof, by the fire
		if on:
			body.position.y += Hangout.lift(at)
		if on != (body.pose.sit > 0.0):
			body.pose.sit = 1.0 if on else 0.0
		Share.wear_pose(body.pose, a.pose, b.pose, k)


func _physics_process(_dt: float) -> void:
	solid.global_position = at if car == null and not down else Vector3(0, -500, 0)
	solid.reset_physics_interpolation()


func _board(v: Vehicle, s: int) -> void:
	if car:
		if is_instance_valid(car):
			if car.driver == self:
				car.driver = null
			if car is Bike:
				(car as Bike).drop_rider(body)
		body.reparent(self, false)
		body.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		body.pose.sit = 0.0
		body.pose.lean = Vector3.ZERO
		body.pose.ik.clear()
		body.pose.head_look = Vector2.ZERO
	car = v
	seat = s
	if v == null:
		return
	body.reparent(v, false)
	body.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_INHERIT
	body.pose.ik.clear()
	if seat <= 0:
		v.driver = self
	body.sit_in(v, -1.0 if seat <= 0 else float(seat))


func _exit_tree() -> void:
	if is_instance_valid(car) and car.driver == self:
		car.driver = null
	if is_instance_valid(body) and body.get_parent() != self:
		body.queue_free()
