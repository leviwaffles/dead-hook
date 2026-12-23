class_name WayArrows extends MultiMeshInstance3D
## Arrows lying on the street that lead from the player to the waypoint set on the map.
const GAP := 6.0      # metres between arrows
const SHOWN := 16
const LANE := 1.9     # right of the middle of the street

var path := PackedVector3Array()
var goal := Vector3.INF
var flow := 0.0


func _ready() -> void:
	top_level = true
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.vertex_color_use_as_albedo = true
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	var st := SurfaceTool.new() # a chevron pointing to -Z
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_material(m)
	for s: float in [-1.0, 1.0]:
		var q := [Vector3(0, 0, -0.75), Vector3(s * 0.85, 0, 0.20), Vector3(s * 0.85, 0, 0.72), Vector3(0, 0, -0.23)]
		for i: int in [0, 1, 2, 0, 2, 3]:
			st.set_normal(Vector3.UP)
			st.add_vertex(q[i])
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_colors = true
	multimesh.mesh = st.commit()
	multimesh.instance_count = SHOWN
	custom_aabb = AABB(Vector3(-5000, -5, -5000), Vector3(10000, 20, 10000))
	visible = false


func _process(dt: float) -> void:
	var p: Player = Game.player()
	var to: Vector3 = Game.world.mission.waypoint if Game.world and Game.world.mission else Vector3.INF
	visible = p != null and to != Vector3.INF
	if not visible:
		goal = Vector3.INF
		return
	var at := p.where()
	if not to.is_equal_approx(goal) or path.size() < 2 or _off(at) > 16.0:
		goal = to
		_plan(at)
	flow = fmod(flow + dt * 3.0, GAP)
	_lay(at)


func _plan(at: Vector3) -> void:
	path = PackedVector3Array()
	for q: Vector2 in CityMap.way(Vector2(at.x, at.z), Vector2(goal.x, goal.z)):
		var v := Vector3(q.x, 0, q.y)
		if path.is_empty() or path[-1].distance_to(v) > 0.5:
			path.append(v)


## How far from the planned way.
func _off(at: Vector3) -> float:
	var best := INF
	for i in path.size() - 1:
		var c := Geometry3D.get_closest_point_to_segment(Vector3(at.x, 0, at.z), path[i], path[i + 1])
		best = minf(best, Vector2(at.x - c.x, at.z - c.z).length())
	return best


## Lays the arrows out from the place on the way nearest to the player.
func _lay(at: Vector3) -> void:
	var here := Vector3(at.x, 0, at.z)
	var best := INF
	var along := 0.0
	var start := 0.0
	var total := 0.0
	for i in path.size() - 1:
		var c := Geometry3D.get_closest_point_to_segment(here, path[i], path[i + 1])
		if c.distance_to(here) < best:
			best = c.distance_to(here)
			start = total + path[i].distance_to(c)
		total += path[i].distance_to(path[i + 1])
	along = start - fmod(start, GAP) + GAP + flow
	if along - start < 3.0:
		along += GAP
	for n in SHOWN:
		var s := along + n * GAP
		var far := s - start
		var near := smoothstep(3.0, 9.0, far)
		var end := 1.0 - smoothstep(0.62, 1.0, far / (GAP * SHOWN))
		if s > total - 1.0:
			multimesh.set_instance_color(n, Color(0, 0, 0, 0))
			multimesh.set_instance_transform(n, Transform3D(Basis.from_scale(Vector3.ONE * 0.001), here))
			continue
		var a := _point(s - 2.5)
		var b := _point(s + 2.5) # across a corner this turns the arrow smoothly
		var dir := (b - a).normalized() if a.distance_to(b) > 0.1 else Vector3.FORWARD
		var mid := (a + b) * 0.5 + dir.cross(Vector3.UP) * LANE
		multimesh.set_instance_transform(n, Transform3D(Basis.looking_at(dir, Vector3.UP), mid + Vector3.UP * _ground(mid)))
		multimesh.set_instance_color(n, Color(Style.COP_BLUE.lightened(0.25), 0.85 * near * end))


func _point(s: float) -> Vector3:
	s = maxf(0.0, s)
	for i in path.size() - 1:
		var l := path[i].distance_to(path[i + 1])
		if s <= l:
			return path[i].move_toward(path[i + 1], s)
		s -= l
	return path[-1]


func _ground(at: Vector3) -> float:
	var q := PhysicsRayQueryParameters3D.create(at + Vector3.UP * 1.2, at + Vector3.DOWN, 1)
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	return (hit.position.y if hit and hit.normal.y > 0.8 else 0.0) + 0.05
