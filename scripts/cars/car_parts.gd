class_name CarParts extends Node3D
## The lids and doors of one car. The body is a single mesh until somebody opens something; then the marked pieces are taken out of it
## and hung on hinges. When everything is shut again, the whole mesh goes back and this costs nothing.
static var cut := {}                       # kind -> [body without the pieces, {tag: piece}], each a list of [surface index, mesh]
var vis: CarVisual
var hinges := {}                           # name -> the node that turns
var amount := {}                           # name -> 0 shut, 1 open
var goal := {}
var whole: Mesh
var shell: Node3D                          # the body without its pieces
var bits := {}                             # what else has been cut out of the shell, once the car is for the crusher (CarStrip)
var moved: Array = []                      # lettering that rides on an open door: [label, where it was]
static var halves := {}                    # bolted-on mesh and the car it is on -> [what stays, {tag: what rides on that piece}]


func _init(v: CarVisual) -> void:
	vis = v
	whole = v.body.mesh
	set_process(false)
	for p: Dictionary in v.data.get("parts", []):
		amount[p.name] = 0.0
		goal[p.name] = 0.0


func has(part: String) -> bool:
	return amount.has(part)


func is_open(part: String) -> bool:
	return goal.get(part, 0.0) > 0.0


func names(kinds: Array) -> Array:
	return vis.data.get("parts", []).filter(func(p: Dictionary) -> bool: return p.kind in kinds).map(func(p: Dictionary) -> String: return p.name)


func swing(part: String, open: bool) -> void:
	if not has(part) or is_open(part) == open:
		return
	goal[part] = 1.0 if open else 0.0
	if shell == null:
		_take_apart()
	set_process(true)


func shut_all() -> void:
	for k: String in goal:
		swing(k, false)


func _process(dt: float) -> void:
	var busy := false
	for p: Dictionary in vis.data.parts:
		var n: String = p.name
		if amount[n] == goal[n]:
			continue
		amount[n] = move_toward(amount[n], goal[n], dt / (0.55 if goal[n] > 0.0 else 0.38))
		busy = true
		var f: float = amount[n]
		f = sin(f * PI * 0.5) if goal[n] > 0.0 else f * f * (3.0 - 2.0 * f)
		_pose(p, f)
		if amount[n] == goal[n] and goal[n] == 0.0:
			var at: Array = p.pivot
			Sfx.at("door_close", vis.to_global(Vector3(at[0], 0.9, at[2])), -4.0, 0.82 if p.kind != "door" else 1.0)
	if busy:
		return
	set_process(false)
	if amount.values().max() == 0.0:
		_put_back()


func _pose(p: Dictionary, f: float) -> void:
	var h: Node3D = hinges[p.name]
	match p.axis:
		"x": h.rotation.x = p.angle * f
		"y": h.rotation.y = p.angle * f
		"roll": h.scale.y = maxf(0.05, 1.0 - p.angle * f)


func _take_apart() -> void:
	if not cut.has(vis.kind):
		cut[vis.kind] = _split(whole)
	var c: Array = cut[vis.kind]
	shell = Node3D.new()
	add_child(shell)
	_show(shell, c[0], Vector3.ZERO)
	for p: Dictionary in vis.data.parts:
		var h := Node3D.new()
		h.position = Vector3(p.pivot[0], p.pivot[1], p.pivot[2])
		add_child(h)
		hinges[p.name] = h
		_show(h, c[1].get(int(p.tag), []), -h.position)
	vis.body.visible = false
	_share_out(c[1])


## Lettering and armor plates on a door go with it.
func _share_out(pieces: Dictionary) -> void:
	var area := {} # tag -> the space that piece takes up
	for p: Dictionary in vis.data.parts:
		for e: Array in pieces.get(int(p.tag), []):
			area[int(p.tag)] = (e[1] as ArrayMesh).get_aabb().grow(0.06)
	for l in vis.get_children():
		if not l is Label3D:
			continue
		for p: Dictionary in vis.data.parts:
			if area.has(int(p.tag)) and (area[int(p.tag)] as AABB).has_point(l.position):
				var h: Node3D = hinges[p.name]
				moved.append([l, l.position])
				l.reparent(h, false)
				l.position -= h.position
				break
	for x in vis.extras:
		var key := [x.mesh, vis.kind]
		if not halves.has(key):
			halves[key] = _divide(x.mesh, area)
		var two: Array = halves[key]
		if two[1].is_empty():
			continue
		x.visible = false
		_show(shell, two[0], Vector3.ZERO, x)
		for p: Dictionary in vis.data.parts:
			var h: Node3D = hinges[p.name]
			_show(h, two[1].get(int(p.tag), []), -h.position, x)


## Which triangles of something bolted on lie within the space of a piece.
static func _divide(m: Mesh, area: Dictionary) -> Array:
	var made := {}
	for s in m.get_surface_count():
		var a := m.surface_get_arrays(s)
		var at: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var idx: PackedInt32Array = a[Mesh.ARRAY_INDEX]
		var by := {}
		for i in range(0, idx.size(), 3):
			var t := 0
			for q: int in area:
				if (area[q] as AABB).has_point((at[idx[i]] + at[idx[i + 1]] + at[idx[i + 2]]) / 3.0):
					t = q
			if not by.has(t):
				by[t] = PackedInt32Array()
			by[t].append_array([idx[i], idx[i + 1], idx[i + 2]])
		a[Mesh.ARRAY_COLOR] = null
		for t: int in by:
			if not made.has(t):
				made[t] = [[], ArrayMesh.new()]
			made[t][0].append(s)
			(made[t][1] as ArrayMesh).add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, _only(a, by[t]))
	var parts := {}
	for t: int in made:
		if t > 0:
			parts[t] = [made[t]]
	return [[made[0]] if made.has(0) else [], parts]


## Everything shut at once, for work on the car itself.
func slam() -> void:
	for k: String in goal:
		goal[k] = 0.0
		amount[k] = 0.0
	set_process(false)
	if shell:
		_put_back()


func _put_back() -> void:
	if shell == null or not bits.is_empty() or hinges.values().any(func(h: Node3D) -> bool: return not h.visible): # a piece of it lies on the bench
		return
	for e: Array in moved:
		if is_instance_valid(e[0]):
			(e[0] as Node3D).reparent(vis, false)
			(e[0] as Node3D).position = e[1]
	moved.clear()
	for x in vis.extras:
		x.visible = true
	vis.body.visible = true
	shell.queue_free()
	shell = null
	for h: Node3D in hinges.values():
		h.queue_free()
	hinges.clear()


const LOOKS := ["col", "col2", "dirt", "age", "wet_local", "dent0", "dent1", "dent2", "dent3", "serial", "cracked", "wiper", "speed", "inside"]


## Hangs the pieces under a node, looking just like the body they came from.
func _show(under: Node3D, list: Array, at: Vector3, src: MeshInstance3D = vis.body) -> void:
	for e: Array in list:
		var mi := MeshInstance3D.new()
		mi.mesh = e[1]
		mi.position = at
		for i in (e[0] as Array).size():
			mi.set_surface_override_material(i, src.get_surface_override_material(e[0][i]))
		for q: String in LOOKS:
			var v: Variant = src.get_instance_shader_parameter(q)
			if v != null:
				mi.set_instance_shader_parameter(q, v)
		mi.layers = src.layers
		under.add_child(mi)


## Keeps what has been taken apart looking like the body.
func look(what: String, v: Variant) -> void:
	if shell == null:
		return
	for h: Node in [shell] + hinges.values() + bits.values():
		for mi in h.get_children():
			if mi is MeshInstance3D:
				mi.set_instance_shader_parameter(what, v)


## Sorts the triangles of a body by the part marked in their colour.
static func _split(m: Mesh) -> Array:
	var made := {} # tag -> [surface numbers, ArrayMesh]
	for s in m.get_surface_count():
		var a := m.surface_get_arrays(s)
		var tint: PackedColorArray = a[Mesh.ARRAY_COLOR]
		var idx: PackedInt32Array = a[Mesh.ARRAY_INDEX]
		var by := {}
		if tint.is_empty():
			by[0] = idx
		else:
			var tag := PackedByteArray()
			tag.resize(tint.size())
			for i in tint.size():
				tag[i] = roundi(tint[i].r * 12.75)
			for i in range(0, idx.size(), 3):
				var t := tag[idx[i]]
				if not by.has(t):
					by[t] = PackedInt32Array()
				by[t].append(idx[i])
				by[t].append(idx[i + 1])
				by[t].append(idx[i + 2])
		a[Mesh.ARRAY_COLOR] = null
		for t: int in by:
			if not made.has(t):
				made[t] = [[], ArrayMesh.new()]
			made[t][0].append(s)
			(made[t][1] as ArrayMesh).add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, _only(a, by[t]) if t > 0 else _with(a, by[t]))
	var parts := {}
	for t: int in made:
		if t > 0:
			parts[t] = [made[t]]
	return [[made.get(0, [[], ArrayMesh.new()])], parts]


static func _with(a: Array, idx: PackedInt32Array) -> Array:
	var b := a.duplicate()
	b[Mesh.ARRAY_INDEX] = idx
	return b


## The same, with only the points it uses.
static func _only(a: Array, idx: PackedInt32Array) -> Array:
	var map := {}
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var u := PackedVector2Array()
	var tg := PackedFloat32Array()
	var out := PackedInt32Array()
	var has_t: bool = a[Mesh.ARRAY_TANGENT] != null and not (a[Mesh.ARRAY_TANGENT] as PackedFloat32Array).is_empty()
	for i in idx:
		if not map.has(i):
			map[i] = v.size()
			v.append(a[Mesh.ARRAY_VERTEX][i])
			n.append(a[Mesh.ARRAY_NORMAL][i])
			u.append(a[Mesh.ARRAY_TEX_UV][i])
			if has_t:
				for q in 4:
					tg.append(a[Mesh.ARRAY_TANGENT][i * 4 + q])
		out.append(map[i])
	var b := []
	b.resize(Mesh.ARRAY_MAX)
	b[Mesh.ARRAY_VERTEX] = v
	b[Mesh.ARRAY_NORMAL] = n
	b[Mesh.ARRAY_TEX_UV] = u
	if has_t:
		b[Mesh.ARRAY_TANGENT] = tg
	b[Mesh.ARRAY_INDEX] = out
	return b
