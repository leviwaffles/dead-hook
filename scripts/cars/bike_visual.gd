class_name BikeVisual extends CarVisual
## The visible motorcycle: frame, tank, saddle, engine and pipes as pieces of their own, a front end that turns round the steering head, two wheels.
## Everything hangs under this node, so leaning is one rotation about the line where the tyres meet the road.
const PIECES := ["tank", "saddle", "exhaust", "fender_b", "lamp", "extra", "fairing", "engine"]
var bits := {}                             # name -> a node with that piece's mesh in it
var front: Node3D                          # the front end, turning round the steering head
var spins: Array[Node3D] = []
var painted: Array[MeshInstance3D] = []    # everything besides the frame that takes the colour, the dirt and the rain


func setup(k: String, color: Color, seed_ := 1, color2 := Color(0, 0, 0, 0), age := -1.0) -> void:
	kind = k
	Mat.car("paint", k)
	data = Mat.car_data[k]
	if not scenes.has(k):
		scenes[k] = load("res://assets/cars/%s.glb" % k)
	var src: Node = scenes[k].instantiate()
	var r := RandomNumberGenerator.new()
	r.seed = seed_ * 7919
	body = _take(src, "body")
	add_child(body)
	for q: String in PIECES:
		if src.get_node_or_null(q) == null:
			continue
		var n := Node3D.new()
		var mi := _take(src, q)
		n.add_child(mi)
		add_child(n)
		bits[q] = n
		painted.append(mi)
	var rake := Node3D.new()
	var head: Array = data.steering
	rake.position = Vector3(head[0], head[1], head[2])
	rake.rotation.x = data.rake
	add_child(rake)
	front = Node3D.new()
	rake.add_child(front)
	var bars := _take(src, "steering")
	bars.position = Vector3.ZERO
	steering = Node3D.new() # what comes off as the handlebars
	front.add_child(steering)
	steering.add_child(bars)
	painted.append(bars)
	for i in 2:
		var w := Node3D.new()
		var spin := Node3D.new()
		w.add_child(spin)
		var mi := _take(src, "wheel" if i == 0 else "wheel2")
		spin.add_child(mi)
		spins.append(spin)
		if i == 0: # it hangs in the fork
			w.position = Vector3(data.front[0], data.front[1], data.front[2])
			w.rotation.x = -float(data.rake)
			front.add_child(w)
		else:
			w.position = Vector3(0, data.wheel_radius, data.axles[1])
			add_child(w)
		wheels.append(w)
	src.free()
	var ag := r.randf_range(0.1, 0.8) if age < 0 else age
	for p in [["col", color], ["col2", color2], ["dirt", r.randf_range(0.4, 1.0)], ["age", ag], ["serial", float(seed_ % 97) + 0.31]]:
		look(p[0], p[1])


func _take(src: Node, n: String) -> MeshInstance3D:
	var mi: MeshInstance3D = src.get_node(n)
	mi.owner = null
	src.remove_child(mi)
	mi.position = Vector3.ZERO
	_materials(mi)
	return mi


func look(what: String, value: Variant) -> void:
	super.look(what, value)
	if what.begins_with("dent"):
		for q: String in ["tank", "fairing"]:
			if bits.has(q):
				(bits[q].get_child(0) as MeshInstance3D).set_instance_shader_parameter(what, value)
		return
	for mi in painted:
		if is_instance_valid(mi):
			mi.set_instance_shader_parameter(what, value)


## The pieces are apart already. What takes cars to bits finds them in the same place.
func doors() -> CarParts:
	if parts == null:
		parts = CarParts.new(self)
		add_child(parts)
		parts.bits = bits
	return parts


func dent(local_pos: Vector3, amount: float) -> void:
	for i in 4:
		if dents[i].w > 0 and Vector3(dents[i].x, dents[i].y, dents[i].z).distance_to(local_pos) < 0.4:
			dents[i].w = minf(dents[i].w + amount * 0.4, 0.13)
			look("dent%d" % i, dents[i])
			return
	dents[dent_i] = Vector4(local_pos.x, local_pos.y, local_pos.z, minf(amount * 0.6, 0.11))
	look("dent%d" % dent_i, dents[dent_i])
	dent_i = (dent_i + 1) % 4


## No windows to break.
func smash(_at: Vector3, _hard: float) -> bool:
	return false


func pane(p: Vector3, _up := -1.0) -> Vector3:
	return p


## Where a hand or a foot belongs, in the space of this node. The bars turn, so the grips go with them.
func grip(s: float) -> Vector3:
	var g: Array = data.grips
	var head: Array = data.steering
	var h := Vector3(head[0], head[1], head[2])
	var tilt := Basis(Vector3.RIGHT, data.rake)
	return h + tilt * (front.basis * (tilt.inverse() * (Vector3(float(g[0]) * s, g[1], g[2]) - h)))


func peg(s: float, back := false) -> Vector3:
	var g: Array = data.pegs2 if back else data.pegs
	return Vector3(float(g[0]) * s, float(g[1]), g[2])
