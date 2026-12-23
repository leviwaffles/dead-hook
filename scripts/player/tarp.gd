class_name Tarp extends Node3D
## A tarp over whatever lies in an open bed. Nobody sees what is under it, until it goes too fast and the wind has it.
const LOOSE := 25.0                        # metres a second: 56 miles an hour
var v: Vehicle
var mesh := MeshInstance3D.new()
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
	Save.keep()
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
	var b := Haul.box_of(v, "bed")
	var h := Game.world.player.haul
	var bumps: Array = []
	for n in h._aboard(v, "bed"):
		var e: Dictionary = Haul.places(v, "bed")[n.lies_no]
		for i in 5: # along the body
			bumps.append([Vector2(e.hip.x, e.hip.z + (i - 2) * 0.38), 0.26, float(e.hip.y) + 0.17])
	for j in h._things(v, "bed"):
		bumps.append([Vector2(j.position.x, j.position.z), maxf(j.foot.x, j.foot.y) + 0.10, j.top + 0.03])
	var rail: float = b[1] + 0.30
	var nx := 22
	var nz := 34
	var wide := b[0] + 0.05
	var at := func(i: int, k: int) -> Vector3:
		var x := lerpf(-wide, wide, float(i) / nx)
		var z := lerpf(b[2] - 0.03, b[3] + 0.06, float(k) / nz)
		var y := rail - 0.06 * (1.0 - pow(absf(x) / wide, 4.0))
		for q: Array in bumps:
			var d := (Vector2(x, z) - (q[0] as Vector2)).length()
			y = maxf(y, lerpf(rail - 0.06, q[2], 1.0 - smoothstep(q[1] * 0.7, q[1] * 1.9, d)))
		y += sin(x * 9.0 + z * 5.0) * 0.012 + sin(z * 13.0 - x * 7.0) * 0.008
		if i == 0 or i == nx or k == nz:
			y = minf(y, rail) - 0.12
		return Vector3(x, y, z)
	var s := SurfaceTool.new()
	s.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in nx + 1:
		for k in nz + 1:
			s.set_uv(Vector2(i, k) * 0.09)
			s.add_vertex(at.call(i, k))
	for i in nx:
		for k in nz:
			var p := i * (nz + 1) + k
			for q: int in [p, p + nz + 1, p + 1, p + 1, p + nz + 1, p + nz + 2]:
				s.add_index(q)
	s.generate_normals()
	mesh.mesh = s.commit()
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.035, 0.075, 0.10)
	m.roughness = 0.42
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	mesh.material_override = m
	add_child(mesh)


func _physics_process(dt: float) -> void:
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
