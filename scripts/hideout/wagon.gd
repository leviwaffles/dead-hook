class_name Wagon extends Dumpster
## A flat wagon with low sides that comes with the rest of the garage. People are piled on it like in a dumpster without lids, and the player
## pulls it along by the handle: it follows the way a trailer does, stops at walls and rides the elevator.
const HALF := Vector2(0.75, 0.86)          # half its width and length; the handle is at -z
const DECK := 0.44
const REACH := 1.0                         # from its front edge to whoever pulls
const AXLE := 0.5                          # the back wheels, behind the middle
static var mine: Wagon
var held := false
var front := -1.0                         # which end the handle is on, along its own z
var stuck := 0.0                           # how long it has hung behind a corner: then it scrapes past
var solid := AnimatableBody3D.new()
var tongue := Node3D.new()
var wheels: Array[Node3D] = []
var rolled := 0.0


func _init() -> void:
	super()
	for f in flaps: # no lids on this one
		f.free()
	flaps.clear()
	mine = self
	process_physics_priority = 10          # after the player has moved
	var wood := Mat.surf("wood", 0.9, Color(0.36, 0.25, 0.16))
	var red := Mat.surf("paintedMetal", 1.2, Color(0.42, 0.09, 0.06), {"desat": 0.3, "grime": 0.6})
	var iron := Props.steel(Color(0.20, 0.21, 0.22))
	var k := Kit.new()
	k.rbox(red, Vector3(-HALF.x, DECK - 0.12, -HALF.y), Vector3(HALF.x * 2.0, 0.08, HALF.y * 2.0), 0.02)
	for i in 6:
		k.rbox(wood, Vector3(-HALF.x + 0.02 + i * 0.245, DECK - 0.04, -HALF.y + 0.02), Vector3(0.235, 0.04, HALF.y * 2.0 - 0.04), 0.006)
	for s: float in [-1.0, 1.0]:
		for y: float in [0.05, 0.20]:
			k.rbox(wood, Vector3(s * (HALF.x - 0.02) - 0.015, DECK + y, -HALF.y), Vector3(0.03, 0.11, HALF.y * 2.0), 0.006)
			k.rbox(wood, Vector3(-HALF.x, DECK + y, s * (HALF.y - 0.02) - 0.015), Vector3(HALF.x * 2.0, 0.11, 0.03), 0.006)
		for z: float in [-HALF.y + 0.03, 0.0, HALF.y - 0.03]:
			k.cbox(iron, Vector3(s * HALF.x, DECK + 0.14, z), Vector3(0.03, 0.40, 0.05))
		k.tube(iron, PackedVector3Array([Vector3(-HALF.x + 0.1, 0.18, s * AXLE), Vector3(HALF.x - 0.1, 0.18, s * AXLE)]), 0.018, 8)
		k.cbox(iron, Vector3(0, 0.26, s * AXLE), Vector3(0.9, 0.14, 0.08))
	k.commit(self, "wagon", true, 70.0)
	for q: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)]:
		var w := Node3D.new()
		w.position = Vector3(q.x * (HALF.x - 0.10), 0.18, q.y * AXLE)
		var r := Kit.new()
		r.tube(Mat.surf("leather", 0.5, Color(0.05, 0.05, 0.055)), PackedVector3Array([Vector3(-0.045, 0, 0), Vector3(0.045, 0, 0)]), 0.18, 18, Color.WHITE, -1.0, true)
		r.tube(red, PackedVector3Array([Vector3(-0.055, 0, 0), Vector3(0.055, 0, 0)]), 0.10, 12, Color.WHITE, -1.0, true)
		r.cbox(iron, Vector3.ZERO, Vector3(0.125, 0.05, 0.05))
		r.commit(w, "wheel", false, 40.0)
		add_child(w)
		wheels.append(w)
	var h := Kit.new()
	h.tube(iron, PackedVector3Array([Vector3.ZERO, Vector3(0, 0, -0.95)]), 0.016, 8)
	h.tube(iron, PackedVector3Array([Vector3(-0.13, 0, -0.95), Vector3(0.13, 0, -0.95)]), 0.019, 8)
	h.commit(tongue, "tongue", false, 40.0)
	tongue.position = Vector3(0, 0.32, -HALF.y)
	tongue.rotation.x = 0.42
	add_child(tongue)
	solid.sync_to_physics = false
	solid.collision_layer = 1
	solid.collision_mask = 0
	var c := CollisionShape3D.new()
	var b := BoxShape3D.new()
	b.size = Vector3(HALF.x * 2.0, 0.70, HALF.y * 2.0)
	c.shape = b
	c.position.y = 0.42
	solid.add_child(c)
	add_child(solid)


var past := false                          # whoever pulls it can squeeze by


func _exit_tree() -> void:
	if mine == self:
		mine = null


func swing(_on: bool) -> void:
	pass


func _process(_dt: float) -> void:
	set_process(false)


func shown() -> bool:
	return true


func go_home() -> void:
	held = false
	global_transform = Transform3D(Basis(Vector3.UP, PI), Warehouse.at(-0.82, 11.2, Warehouse.LOW))
	Hideout.data().wagon = []
	reset_physics_interpolation()


## Where it was left the last time, if that was in the garage.
func back_again() -> void:
	var at: Array = Hideout.data().get("wagon", [])
	go_home()
	if at.size() == 2:
		global_transform = Transform3D(Basis(Vector3.UP, float(at[1])), at[0])
		reset_physics_interpolation()
		Hideout.data().wagon = at


func load_() -> int:
	return Game.world.crowd.npcs.filter(func(n: Variant) -> bool: return is_instance_valid(n) and n.lies_in == self).size()


## How fast somebody can walk with it.
func top() -> float:
	return lerpf(4.4, 3.2, clampf(load_() / 13.0, 0.0, 1.0))


## The key at the handle. True when it has the player's attention.
## The other key is the elevator's when that is near.
func run(p: Player, by_lift := false) -> bool:
	if held:
		p.prompt = "Let go of the wagon"
		p.prompt_action = "interact"
		if Input.is_action_just_pressed("interact"):
			let_go()
		return true
	if p.haul.who or p.haul.thing or Loads.wagon_by() != 0:
		return false
	var l := to_local(p.global_position)
	if absf(l.y) > 0.8 or absf(l.x) > 0.75 or absf(l.z) < HALF.y + 0.2 or absf(l.z) > HALF.y + 1.7:
		return false
	if signf(l.z) != front and not by_lift:
		var on: Array = p.haul._aboard(self, "back")
		if not on.is_empty(): # at the back of a full one they come first
			p.haul.shuts = true
			p.prompt = "Take them off. %s to pull from this end" % Controls.label("shove")
			p.prompt_action = "interact"
			if Input.is_action_just_pressed("interact"):
				p.haul.pick(on.back())
			elif Input.is_action_just_pressed("shove"):
				_take(p)
			return true
	p.prompt = "Pull the wagon"
	p.prompt_action = "interact"
	if Input.is_action_just_pressed("interact"):
		_take(p)
	return true


func _take(p: Player) -> void:
	front = signf(to_local(p.global_position).z)
	tongue.position.z = front * HALF.y
	tongue.rotation.y = 0.0 if front < 0.0 else PI
	held = true
	if Loads.me:
		Loads.me.pull()
	stuck = 0.0
	p.draw_bar(false)
	Sfx.at("clank", global_position + Vector3.UP * 0.5, -14.0, 1.3, 4.0)


func let_go() -> void:
	held = false
	Hideout.data().wagon = [global_position.snapped(Vector3.ONE * 0.01), snappedf(global_rotation.y, 0.01)] if Garage.holds(global_position) else []
	Save.keep()
	Sfx.at("clank", global_position + Vector3.UP * 0.3, -14.0, 1.0, 4.0)


## Whether it could stand there without being in a wall, a car or a crate.
func _free(t: Transform3D) -> bool:
	var q := PhysicsShapeQueryParameters3D.new()
	var b := BoxShape3D.new()
	var trim := 0.45 if Warehouse.LIFT.grow(1.6).merge(Rect2(-9.0, 17.7, 10.6, 2.6)).has_point(Warehouse.uv(t.origin)) else 0.30 # its corners may brush the walls, in and by the elevator most of all
	trim = maxf(trim, 0.30 + 0.55 * stuck)
	b.size = Vector3(HALF.x * 2.0 - trim, 0.50, HALF.y * 2.0 - trim)
	q.shape = b
	q.transform = t * Transform3D(Basis.IDENTITY, Vector3(0, 0.55, 0))
	q.collision_mask = 1 | 2
	q.exclude = [solid.get_rid()]
	return get_world_3d().direct_space_state.intersect_shape(q, 1).is_empty()


func _physics_process(dt: float) -> void:
	var p := Game.world.player if Game.world else null
	if p == null or not is_inside_tree():
		return
	var away := global_position.distance_to(p.where())
	if held and (p.state != Player.State.FOOT or away > 6.0):
		let_go()
	if not Loads.wagon_mine():
		return
	if away > 180.0 and not (Net.me and Share.near_others(global_position, 180.0)) and not Warehouse.inside(global_position) and not Tunnel.inside(global_position) and load_() == 0: # nobody steals a wagon like that; somebody brings it back
		go_home()
	if away > 45.0:
		return
	var was := global_position
	if held != past: # there is no room to walk round it in the passage or the elevator
		past = not past
		if past:
			p.add_collision_exception_with(solid)
		else:
			p.remove_collision_exception_with(solid)
	if held:
		_follow(p, dt)
	_settle(dt)
	roll(was)


func roll(was: Vector3) -> void:
	var along := (global_position - was).dot(-global_basis.z)
	if absf(along) > 0.0002:
		for w in wheels:
			w.rotate_x(-along / 0.18)
		rolled += absf(along)
		if rolled > 1.3:
			rolled = 0.0
			Sfx.at("clank", global_position + Vector3.UP * 0.2, -25.0, randf_range(0.5, 0.65), 4.0)


## The end it is pulled by looks this way. There is a grip at both ends: walk past it and it comes along the other way, without turning round.
func ahead() -> Vector3:
	return global_basis.z * front


func _turn_handle(p: Player) -> void:
	var z := to_local(p.global_position).z
	if z * front < -HALF.y * 0.55:
		front = -front
		tongue.position.z = front * HALF.y


func _follow(p: Player, dt: float) -> void:
	_turn_handle(p)
	var me := global_position
	var to := Vector3(p.global_position.x, me.y, p.global_position.z)
	var axle := me - ahead() * AXLE
	var line := to - axle
	var far := line.length()
	if far < 0.4:
		return
	var dir := line / far
	var most := AXLE + HALF.y + REACH
	if far > most and (to - me).dot(ahead()) > 0.0: # closer than that it stands still, so there is always a way past it
		var goal := Transform3D(Basis(Vector3.UP, atan2(dir.x * front, dir.z * front)), to - dir * (most - AXLE))
		if _free(goal) or not _free(global_transform):
			global_transform = goal.orthonormalized()
			stuck = maxf(0.0, stuck - dt)
		else:
			for i in 3:
				_edge(goal)
			stuck = minf(1.0, stuck + dt) if _off(global_transform, goal) > 0.12 else maxf(0.0, stuck - dt)
	# it holds back whoever pulls when it cannot follow
	var hook := global_position - ahead() * AXLE
	var pull := Vector3(p.global_position.x - hook.x, 0, p.global_position.z - hook.z)
	var over := pull.length() - most - 0.25
	if over > 0.0:
		p.move_and_collide(-pull.normalized() * minf(over, 0.12))
	var hand := p.global_position + Vector3.UP * 0.82 - p.forward() * 0.12
	if tongue.global_position.distance_to(hand) > 0.2:
		tongue.look_at(hand, Vector3.UP)


## All of it onto the elevator before that moves: nothing sticks out into the shaft.
func _aboard(dt: float) -> void:
	var lift := Game.world.city.warehouse.platform
	var uv := Warehouse.uv(global_position)
	if not Warehouse.LIFT.grow(0.7).has_point(uv) or absf(lift.position.y - global_position.y) > 0.5 or Hideout.me == null or absf(lift.position.y - Hideout.me.lift_to) < 0.01:
		return
	var s := absf(global_basis.z.x)
	var c := absf(global_basis.z.z)
	var half := Vector2(HALF.x * c + HALF.y * s, HALF.x * s + HALF.y * c) + Vector2.ONE * 0.10
	var in_ := Vector2(clampf(uv.x, Warehouse.LIFT.position.x + half.x, Warehouse.LIFT.end.x - half.x), clampf(uv.y, Warehouse.LIFT.position.y + half.y, Warehouse.LIFT.end.y - half.y))
	var to := uv.move_toward(in_, dt * 2.0)
	var at := Warehouse.at(to.x, to.y)
	global_position = Vector3(at.x, global_position.y, at.z)


## Round a corner: of all the small turns and shifts there is room for, the one that brings it nearest to where it should be.
func _edge(goal: Transform3D) -> void:
	var best := global_transform
	var least := _off(best, goal) - 0.0005
	for turn: float in [0.0, 0.05, -0.05, 0.12, -0.12]:
		for i in 9:
			var by := Vector3.ZERO if i == 8 else Vector3(0.045, 0, 0).rotated(Vector3.UP, i * PI * 0.25)
			var t := Transform3D(global_basis.rotated(Vector3.UP, turn), global_position + by)
			var off := _off(t, goal)
			if off < least and _free(t):
				least = off
				best = t
	global_transform = best.orthonormalized()


static func _off(t: Transform3D, goal: Transform3D) -> float:
	return t.origin.distance_to(goal.origin) + 0.6 * absf(angle_difference(t.basis.get_euler().y, goal.basis.get_euler().y))


## Onto the floor under it, also when that is the elevator's.
func _settle(dt: float) -> void:
	var q := PhysicsRayQueryParameters3D.create(global_position + Vector3.UP * 0.6, global_position + Vector3.DOWN * 6.0, 1)
	q.exclude = [solid.get_rid()]
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	_aboard(dt)
	if hit:
		var y: float = hit.position.y
		global_position.y = move_toward(global_position.y, y, dt * (2.0 if y > global_position.y else 4.0))
	if not held:
		tongue.rotation = Vector3(move_toward(tongue.rotation.x, 0.42, dt * 2.0), rotate_toward(tongue.rotation.y, 0.0 if front < 0.0 else PI, dt * 3.0), 0.0)
