class_name Junk extends Node3D
## Rubbish that can be lifted off the street: bags, cans, boxes, crates and tyres. It is carried, thrown, or stowed in a car like anything else.
## On the pavement it is part of the street's instanced meshes. Lifting a piece hides that one instance and builds this in its place.
const KINDS := {
	"trashbag": {"name": "trash bag", "size": Vector3(0.52, 0.57, 0.46), "mass": 7.0, "hurt": 9.0, "snd": ["bodyfall_1", -9.0, 1.5]},
	"metal_trash_can": {"name": "trash can", "size": Vector3(0.62, 0.95, 0.56), "mass": 11.0, "hurt": 30.0, "snd": ["clank", -3.0, 0.85]},
	"cardboard_box_01": {"name": "box", "size": Vector3(0.38, 0.35, 0.52), "mass": 3.0, "hurt": 4.0, "snd": ["block_1", -9.0, 0.8]},
	"plastic_crate_01": {"name": "crate", "size": Vector3(0.30, 0.26, 0.40), "mass": 3.0, "hurt": 14.0, "snd": ["block_0", -5.0, 1.3]},
	"wooden_crate_01": {"name": "crate", "size": Vector3(0.82, 0.35, 0.41), "mass": 10.0, "hurt": 28.0, "snd": ["block_2", -2.0, 0.8]},
	"old_tyre": {"name": "tire", "size": Vector3(0.60, 0.60, 0.16), "mass": 9.0, "hurt": 20.0, "snd": ["bodyfall_0", -7.0, 1.3]},
}
const LOOSE_MAX := 40
static var all: Array[Junk] = []
static var changed: Array = []            # street meshes with a piece missing
var id := ""
var size := Vector3.ONE                   # as it stands, scaled
var inner := Node3D.new()                 # the meshes, centred
var body: RigidBody3D = null              # while it lies or flies about by itself
var lies_in: Node3D = null
var lies_at := ""
var top := 0.0                            # how high it reaches where it is stowed
var foot := Vector2.ONE                   # half its width and length there
var flying := 0.0                         # seconds left in which it hurts whoever it meets
var quiet := 0.0
var full := 0.0                          # seconds until a bed without room is tried again


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE:
		all.erase(self)


## Called while a piece of city is put together: notes which instance is what.
static func note(place: Place, id_: String, t: Transform3D, name_: String, child: int, index: int, mesh: Mesh, x: Transform3D, seen: Dictionary) -> void:
	if not KINDS.has(id_):
		return
	var group := "rust" if name_.contains("rust") else ""
	var key := "%s|%s|%s" % [id_, group, t.origin]
	if not seen.has(key):
		var at := t * (Vector3(-0.5 if group == "rust" else 0.5, 0, 0) if id_ == "metal_trash_can" else Vector3.ZERO)
		seen[key] = {"id": id_, "t": t, "at": at, "parts": []}
		place.loose.append(seen[key])
	seen[key].parts.append([child, index, mesh, x, name_.ends_with("_lid") and id_ == "metal_trash_can"])


## Puts the street back as it was, all of it or below one node.
static func restore(under: Node = null) -> void:
	for m: Variant in changed.duplicate():
		if not is_instance_valid(m):
			changed.erase(m)
		elif under == null or under.is_ancestor_of(m):
			m.multimesh = m.get_meta("was")
			m.remove_meta("was")
			m.remove_meta("gone")
			changed.erase(m)


static func reset() -> void:
	restore()
	all.clear()


## Whether this piece still lies where the street had it.
static func there(root: Node, e: Dictionary) -> bool:
	var m := root.get_child(e.parts[0][0])
	return not (m.has_meta("gone") and m.get_meta("gone").has(e.parts[0][1]))


static func lift(root: Node, world: Transform3D, e: Dictionary) -> Junk:
	var j := Junk.new()
	j.id = e.id
	var t: Transform3D = e.t
	var scale_ := t.basis.get_scale().x
	j.size = (KINDS[j.id].size as Vector3) * scale_
	var turn := t.basis.orthonormalized()
	var base := Transform3D(turn, e.at)
	if j.id == "old_tyre": # it was noted lying flat, with its middle at the origin
		base.origin = t.origin - turn * Vector3(0, j.size.y * 0.5, 0)
	for q: Array in e.parts:
		var m: MultiMeshInstance3D = root.get_child(q[0])
		if not m.has_meta("was"): # this street gets its own list of what stands on it
			m.set_meta("was", m.multimesh)
			m.set_meta("gone", {})
			m.multimesh = m.multimesh.duplicate()
			changed.append(m)
		m.multimesh.set_instance_transform(q[1], Transform3D(Basis.from_scale(Vector3.ONE * 0.0001), Vector3(0, -50, 0)))
		m.get_meta("gone")[q[1]] = true
		var mi := MeshInstance3D.new()
		mi.mesh = q[2]
		mi.transform = Transform3D(Basis.IDENTITY, Vector3(0, 0.88 * scale_, 0)) if q[4] else base.affine_inverse() * (t * (q[3] as Transform3D))
		mi.position.y -= j.size.y * 0.5
		mi.visibility_range_end = 80.0
		j.inner.add_child(mi)
	j.add_child(j.inner)
	Game.world.add_child(j)
	j.global_transform = Transform3D((world * base).basis.orthonormalized(), world * base * Vector3(0, j.size.y * 0.5, 0))
	all.append(j)
	return j


## The nearest piece the player looks at: something already moved, or something on the pavement. {} when there is none.
static func nearest(p: Player, reach: float) -> Dictionary:
	var best := {}
	var score := 0.90
	var out := p.cam.outside()
	var eye := p.cam.eye
	var look := func(at: Vector3) -> float:
		if Vector2(at.x - p.global_position.x, at.z - p.global_position.z).length() > reach or absf(at.y - p.global_position.y - 0.4) > 1.4:
			return 0.0
		if out:
			var d := Vector3(at.x - p.global_position.x, 0, at.z - p.global_position.z)
			return p.forward().dot(d.normalized()) if d.length() > 0.2 else 0.95
		var to := at - eye.origin
		var exact := (-eye.basis.z).dot(to.normalized())
		if eye.basis.z.y > 0.22: # glancing down in its direction is enough
			exact = maxf(exact, p.forward().dot(Vector3(to.x, 0, to.z).normalized()) - 0.03)
		return exact
	for j in all:
		if not is_instance_valid(j) or not j.is_inside_tree() or not j.visible or (j.lies_in and j.lies_at != "bed") or j.flying > 0.0:
			continue
		var s: float = look.call(j.global_position)
		if s > score:
			score = s
			best = {"junk": j, "id": j.id}
	var city := Game.world.city
	var lists: Array = [[city.loose, city.static_root, Transform3D.IDENTITY]]
	for k: Vector2i in city.cells:
		var n: Node3D = city.cells[k].node
		if absf(n.position.x - p.global_position.x) < 70.0 and absf(n.position.z - p.global_position.z) < 45.0:
			lists.append([city.makers[city.cells[k].kind].loose, n.get_child(0), n.transform])
	for q: Array in lists:
		var me: Vector3 = (q[2] as Transform3D).affine_inverse() * p.global_position
		for e: Dictionary in q[0]:
			if absf(e.at.x - me.x) > reach or absf(e.at.z - me.z) > reach:
				continue
			var at: Vector3 = (q[2] as Transform3D) * (e.at as Vector3) + Vector3.UP * KINDS[e.id].size.y * 0.5
			var s: float = look.call(at)
			if s > score and there(q[1], e) and not _shut_in(at):
				score = s
				best = {"entry": e, "root": q[1], "world": q[2], "id": e.id}
	return best


## Under the lids of a dumpster.
static func _shut_in(at: Vector3) -> bool:
	for b: Dumpster in Game.world.get_tree().get_nodes_in_group("dumpsters"):
		if not b.shown() and b.global_position.distance_squared_to(at) < 2.6:
			var l := b.to_local(at)
			if absf(l.x) < 0.7 and absf(l.z) < 1.15:
				return true
	return false


func label() -> String:
	return KINDS[id].name


## In somebody's hands, or in a car: no body of its own.
func hold(parent: Node3D) -> void:
	var was := global_transform
	if body:
		var b := body
		body = null
		get_parent().remove_child(self)
		b.queue_free()
	else:
		get_parent().remove_child(self)
	parent.add_child(self)
	global_transform = was
	inner.scale = Vector3.ONE
	lies_in = null
	lies_at = ""
	flying = 0.0
	visible = true


## Let go, with a speed. From here on it falls, rolls and hits things.
func release(vel: Vector3, spin: Vector3, thrown: bool) -> void:
	var was := global_transform.orthonormalized()
	body = RigidBody3D.new()
	body.mass = KINDS[id].mass
	body.collision_layer = 32
	body.collision_mask = 1 | 2 | 32
	body.continuous_cd = true
	body.contact_monitor = true
	body.max_contacts_reported = 3
	body.angular_damp = 1.5
	var c := CollisionShape3D.new()
	if id in ["metal_trash_can", "trashbag"]:
		var s := CylinderShape3D.new()
		s.radius = size.x * 0.46
		s.height = size.y * 0.94
		c.shape = s
	else:
		var s := BoxShape3D.new()
		s.size = size * 0.96
		c.shape = s
	body.add_child(c)
	get_parent().remove_child(self)
	Game.world.add_child(body)
	body.global_transform = was
	body.add_child(self)
	transform = Transform3D.IDENTITY
	body.reset_physics_interpolation()
	body.linear_velocity = vel
	body.angular_velocity = spin
	body.body_entered.connect(_meets)
	flying = 2.5 if thrown else 0.0
	quiet = 0.0
	inner.scale = Vector3.ONE
	_tidy()


## Keeps the number of loose pieces down: the furthest one out of sight goes.
static func _tidy() -> void:
	all = all.filter(func(j: Variant) -> bool: return is_instance_valid(j))
	var loose := all.filter(func(j: Junk) -> bool: return j.body != null)
	if loose.size() <= LOOSE_MAX:
		return
	var me := Game.world.player.where()
	loose.sort_custom(func(a: Junk, b: Junk) -> bool: return a.global_position.distance_squared_to(me) > b.global_position.distance_squared_to(me))
	if loose[0].global_position.distance_to(me) > 25.0:
		all.erase(loose[0])
		loose[0].body.queue_free()


## Above the floor of this one's open bed.
func _over_bed(v: Vehicle) -> bool:
	if not v.d.has("bed"):
		return false
	var l := v.to_local(global_position)
	var b: Array = v.d.bed
	return absf(l.x) < float(b[2]) + 0.12 and l.z > float(b[0]) - 0.05 and l.z < float(b[1]) + 0.12 and l.y > float(b[3]) - 0.1 and l.y < float(b[3]) + 1.9


## What comes down in a truck bed is cargo from then on, and rides along like anything put there by hand.
func _settle() -> bool:
	for o in body.get_colliding_bodies():
		if o is Vehicle and _over_bed(o):
			if Game.world.player.haul.take_in(o, self):
				return true
			full = 1.0
	return false


## How fast somebody riding on it sees this go. A car on the hook moves with the tow truck.
func _speed_to(other: Node) -> float:
	var v := Vector3.ZERO
	if other is Vehicle:
		v = Game.world.traffic.tow.linear_velocity if other.hitched and is_instance_valid(Game.world.traffic.tow) else other.linear_velocity
	return (body.linear_velocity - v).length()


func _meets(other: Node) -> void:
	if body == null or quiet > 0.0:
		return
	if _speed_to(other) < 1.2 and flying <= 0.0:
		return
	quiet = 0.6 if other is Vehicle else 0.18
	var s: Array = KINDS[id].snd
	Sfx.at(s[0], global_position, float(s[1]) - (0.0 if flying > 0.0 else 7.0), s[2], 5.0)
	if other is Vehicle and _over_bed(other):
		flying = 0.0
	elif other is Vehicle and flying > 0.0:
		other.bump_alarm()
		if KINDS[id].hurt > 15.0:
			var at: Vector3 = other.to_local(global_position)
			if at.y > float(other.d.belt) + 0.03: # through the air into a window
				other.visual.smash(other.visual.pane(at), 0.4 + KINDS[id].mass * 0.02)
				Sfx.at(Sfx.rand("glass", 2), global_position, -4.0)
			else:
				other.visual.dent(at, 0.07)
			Sfx.at(Sfx.rand("crash", 4), global_position, -14.0, 1.4)
		flying = 0.0


func _physics_process(dt: float) -> void:
	if body == null:
		return
	quiet = maxf(0.0, quiet - dt)
	if body.global_position.y < -6.0:
		all.erase(self)
		body.queue_free()
		return
	full = maxf(0.0, full - dt)
	if full <= 0.0 and not body.sleeping and _settle():
		return
	if flying <= 0.0:
		return
	flying -= dt
	var v := body.linear_velocity
	if v.length() < 3.0:
		flying = minf(flying, 0.2)
		return
	for n in Game.world.crowd.npcs:
		if not is_instance_valid(n) or n.state == Npc.S.DOWN or n.state == Npc.S.DRIVE or not n.visible:
			continue
		var d := body.global_position - n.global_position
		if Vector2(d.x, d.z).length() < 0.32 + size.x * 0.5 and d.y > -0.2 and d.y < 2.0:
			var hurt: float = KINDS[id].hurt * clampf(v.length() / 11.0, 0.5, 1.2)
			n.take_hit(hurt, n.global_position - Vector3(v.x, 0, v.z), hurt < 12.0, hurt > 17.0, false, "heavy")
			var s: Array = KINDS[id].snd
			Sfx.at(s[0], global_position, s[1], s[2], 5.0)
			body.linear_velocity = v * -0.12 + Vector3.UP * 0.8
			flying = 0.0
			return
