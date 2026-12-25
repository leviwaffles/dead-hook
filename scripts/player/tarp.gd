class_name Tarp extends Node3D
## A tarp over whatever lies in an open bed. Nobody sees what is under it, until it goes too fast and the wind has it.
const LOOSE := 25.0                        # metres a second: 56 miles an hour
var v: Vehicle
var mesh := MeshInstance3D.new()
static var cloth: StandardMaterial3D
const NX := 20
const NZ := 28
var under: Array = []                      # whoever and whatever lies there, not drawn while it does
var count := 0
var look := 0.0
var flap := 0.0                            # how far it has worked itself loose


static func on(n: Variant) -> bool:
	return is_instance_valid(n) and n is Vehicle and n.has_node("tarp")


static func wanted(c: Vehicle) -> bool:
	if not Grab.allowed() or int(Hideout.data().tarp) <= 0 or on(c):
		return false
	var h := Game.world.player.haul
	return not h._aboard(c, "bed").is_empty() or not h._things(c, "bed").is_empty()


static func put(c: Vehicle) -> void:
	var t := Tarp.new()
	t.name = "tarp"
	t.v = c
	c.add_child(t)
	Hideout.data().tarp = maxi(0, int(Hideout.data().tarp) - 1)
	c.get_tree().create_timer(0.5).timeout.connect(Save.keep) # not in the same frame
	Sfx.at("step_3", c.global_position, -4.0, 0.6, 5.0)


## Folded up again and back under the seat.
static func off(c: Variant) -> void:
	if not on(c):
		return
	var t: Tarp = c.get_node("tarp")
	c.remove_child(t)
	t.queue_free()
	Hideout.data().tarp = int(Hideout.data().tarp) + 1
	Sfx.at("step_4", c.global_position, -6.0, 0.6, 5.0)


func _ready() -> void:
	mesh.material_override = skin()
	add_child(mesh)
	_drape()


func _exit_tree() -> void: # folded up, or gone with the wind: there they are
	_show_all()


## One material for all of them, drawn once while the game loads.
static func skin() -> StandardMaterial3D:
	if cloth == null:
		cloth = StandardMaterial3D.new()
		cloth.albedo_color = Color(0.035, 0.075, 0.10)
		cloth.roughness = 0.42
		cloth.cull_mode = BaseMaterial3D.CULL_DISABLED
	return cloth


## A scrap of it, made the same way as the real one, to be drawn while the game loads.
static func sample() -> ArrayMesh:
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = PackedVector3Array([Vector3(0, 0, 0), Vector3(1, 0, 0), Vector3(0, 1, 0)])
	a[Mesh.ARRAY_NORMAL] = PackedVector3Array([Vector3.BACK, Vector3.BACK, Vector3.BACK])
	a[Mesh.ARRAY_TEX_UV] = PackedVector2Array([Vector2.ZERO, Vector2.RIGHT, Vector2.DOWN])
	a[Mesh.ARRAY_INDEX] = PackedInt32Array([0, 1, 2])
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	return m


func _show_all() -> void:
	for n: Variant in under:
		if is_instance_valid(n):
			(n.human as Node3D if n is Npc else n as Node3D).visible = true
	under.clear()


## Lies over whatever is in the bed now. What is under it isn't drawn at all, so nothing can stick out: only the shape shows.
func _drape() -> void:
	_show_all()
	var b := Haul.box_of(v, "bed")
	var h := Game.world.player.haul
	var rail: float = b[1] + 0.30
	var wide := b[0] + 0.05
	var z0 := b[2] - 0.03
	var z1 := b[3] - 0.02
	var up := PackedFloat32Array()
	up.resize((NX + 1) * (NZ + 1))
	for i in NX + 1:
		var x := lerpf(-1.0, 1.0, float(i) / NX)
		for k in NZ + 1:
			up[i * (NZ + 1) + k] = rail - 0.06 * (1.0 - x * x * x * x)
	for n in h._aboard(v, "bed"):
		under.append(n)
		n.human.visible = false
		var parts: Dictionary = n.human.parts_in(v.global_transform)
		for q: Transform3D in parts.values():
			_lift(up, Vector2(q.origin.x, q.origin.z), 0.13, q.origin.y + 0.13, wide, z0, z1)
	for j in h._things(v, "bed"):
		under.append(j)
		j.visible = false
		_lift(up, Vector2(j.position.x, j.position.z), maxf(j.foot.x, j.foot.y) + 0.08, j.top + 0.03, wide, z0, z1)
	count = under.size()
	var at := PackedVector3Array()
	at.resize(up.size() + NX + 1)
	var uv := PackedVector2Array()
	uv.resize(at.size())
	for i in NX + 1:
		for k in NZ + 2: # the last row hangs down behind the tailgate
			var no := i * (NZ + 1) + k if k <= NZ else up.size() + i
			var x := lerpf(-wide, wide, float(i) / NX)
			var z := lerpf(z0, z1, minf(1.0, float(k) / NZ))
			var y := up[i * (NZ + 1) + mini(k, NZ)] + sin(x * 9.0 + z * 5.0) * 0.012 + sin(z * 13.0 - x * 7.0) * 0.008
			if i == 0 or i == NX:
				y = minf(y, rail) - 0.12
			if k > NZ:
				y = b[1] + 0.03
				z += 0.01
			at[no] = Vector3(x, y, z)
			uv[no] = Vector2(i, k) * 0.09
	var row := func(k: int, i: int) -> int: return i * (NZ + 1) + k if k <= NZ else up.size() + i
	var idx := PackedInt32Array()
	var out := PackedVector3Array()
	out.resize(at.size())
	for i in NX:
		for k in NZ + 1:
			var p: int = row.call(k, i)
			var q: int = row.call(k, i + 1)
			var p2: int = row.call(k + 1, i)
			var q2: int = row.call(k + 1, i + 1)
			idx.append_array([p, q, p2, p2, q, q2])
			var up_ := (at[p2] - at[q]).cross(at[q2] - at[p])
			if up_.y < 0.0:
				up_ = -up_
			for no: int in [p, q, p2, q2]:
				out[no] += up_
	for no in out.size():
		out[no] = out[no].normalized() if out[no].length_squared() > 0.0 else Vector3.UP
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = at
	a[Mesh.ARRAY_NORMAL] = out
	a[Mesh.ARRAY_TEX_UV] = uv
	a[Mesh.ARRAY_INDEX] = idx
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	mesh.mesh = m


## Raises the cloth over one thing: full height as far as it reaches, then down in a slope.
static func _lift(up: PackedFloat32Array, c: Vector2, reach: float, high: float, wide: float, z0: float, z1: float) -> void:
	var far := reach + 0.24
	var dx := wide * 2.0 / NX
	var dz := (z1 - z0) / NZ
	for i in range(maxi(0, ceili((c.x - far + wide) / dx)), mini(NX, floori((c.x + far + wide) / dx)) + 1):
		for k in range(maxi(0, ceili((c.y - far - z0) / dz)), mini(NZ, floori((c.y + far - z0) / dz)) + 1):
			var no := i * (NZ + 1) + k
			if up[no] < high:
				var d := Vector2(i * dx - wide - c.x, z0 + k * dz - c.y).length()
				up[no] = maxf(up[no], lerpf(up[no], high, 1.0 - smoothstep(reach, far, d)))


func _physics_process(dt: float) -> void:
	if get_parent() == v:
		look -= dt
		if look <= 0.0: # somebody was put in, or got out from under it
			look = 0.4
			var h := Game.world.player.haul
			if h._aboard(v, "bed").size() + h._things(v, "bed").size() != count or under.any(func(n: Variant) -> bool: return not is_instance_valid(n) or n.lies_in != v):
				_drape()
	var fast := Haul.pace(v)
	flap = clampf(flap + (dt * 0.12 if fast > LOOSE else -dt * 0.05), 0.0, 1.0)
	mesh.position.y = maxf(0.0, sin(Time.get_ticks_msec() * 0.03)) * 0.05 * flap * minf(1.0, fast / LOOSE)
	if flap < 1.0 or get_parent() != v:
		return
	Game.notice.emit("The tarp is gone. So is the secret")
	Sfx.at("whoosh", v.global_position, 2.0, 0.6, 8.0)
	set_physics_process(false)
	var up := global_position
	reparent(Game.world, true)
	name = "blown"
	var tw := create_tween()
	tw.tween_property(self, "global_position", up + v.linear_velocity * 0.5 + Vector3(randf_range(-3, 3), 4.0, 0), 0.7)
	tw.parallel().tween_property(self, "rotation", rotation + Vector3(2.0, 1.0, 2.5), 0.7)
	tw.tween_property(self, "global_position", up + v.linear_velocity * 0.6 + Vector3(randf_range(-4, 4), -0.6, 0), 1.2)
	tw.tween_interval(15.0)
	tw.tween_callback(queue_free)
