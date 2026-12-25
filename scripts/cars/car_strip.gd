class_name CarStrip
## What else comes off a car on its way to the crusher: bumpers, lamps, glass, hood, fenders, seats, dashboard. Cut out of the body mesh by
## where they sit and what they are made of, the first time a car of that kind is taken apart. Under the hood there is something to see.
static var cut := {}                       # kind -> {"": what stays, name: the piece}, each [surface numbers, mesh]
const LOOSE := ["chrome", "trim", "rim", "steel", "glass", "glass_f", "lamp_head", "reflector", "lamp_turn", "lamp_tail", "lamp_rev", "mirror", "plate", "paint", "seat", "dash", "gauges", "radio", "wood", "black", "rubber"]


## Which piece a triangle belongs to. s: its material, c: its middle, n: the way it faces.
static func _of(s: String, c: Vector3, n: Vector3, d: Dictionary, q: Dictionary) -> String:
	var side := "l" if c.x < 0.0 else "r"
	var end: float = q.end
	var ax := absf(c.x)
	match s:
		"seat":
			return "seat_b" if c.z > q.bench else "seat_" + side
		"dash", "gauges", "wood":
			return "dash" if c.z < q.dash else ""
		"radio":
			return "radio"
		"glass_f":
			return "glass_f"
		"glass":
			return "glass_b" if ax < q.pane and c.z > q.back and absf(n.z) > 0.25 else ""
		"lamp_head", "reflector":
			return "head_" + side
		"lamp_tail", "lamp_rev":
			return "tail_" + side if c.z > end - 0.5 else ""
		"lamp_turn":
			return ("head_" if c.z < 0.0 else "tail_") + side
		"plate":
			return "plate_f" if c.z < 0.0 else "plate_b"
		"mirror":
			return "mirror_" + side if ax > q.wing else ""
	if s != "glass" and ax > q.wing and absf(c.z - q.mirror.z) < 0.30 and absf(c.y - q.mirror.y) < 0.28:
		return "mirror_" + side
	if s != "paint" or q.soft:
		if c.y < q.bump and c.y > q.low and absf(c.z) > end - 0.80 and (s != "paint" or absf(c.z) > end - 0.42) and not (c.z > 0.0 and q.truck):
			if s == "paint" and ax > q.hw - 0.02 and absf(c.z) < end - 0.35:
				return ""
			return "bumper_f" if c.z < 0.0 else "bumper_b"
	if s in ["chrome", "rim", "steel"] and c.z < -end + 0.22 and c.y >= q.bump and c.y < q.nose:
		return "grille" if ax < q.hw * 0.62 else ""
	if c.z > q.hood0 and c.z < q.hood1 and c.y > q.top:
		if ax < q.hw - 0.13 and (n.y > 0.35 or s != "paint"):
			return "hood"
	if s == "paint" and c.z > -end + 0.10 and c.z < q.door - 0.01 and ax > q.hw - 0.24 and absf(n.x) > 0.30:
		return "fender_" + side
	return ""


static func _limits(d: Dictionary) -> Dictionary:
	var end: float = float(d.length) * 0.5
	var w: Array = d.windshield
	var hw: float = d.half_width
	var m: Array = d.mirrors[0]
	return {"end": end, "hw": hw, "bench": float(d.driver[2]) + 0.42, "dash": float(d.driver[2]) - 0.10, "pane": float(d.glass_half[0]) - 0.06, "back": float(d.roof[1]) - 0.05,
		"wing": hw - 0.03, "mirror": Vector3(absf(m[0]), m[1], m[2]), "bump": float(d.rock) + 0.30, "low": float(d.rock) - 0.02, "nose": float(d.belt), "truck": bool(d.get("truck", false)),
		"hood0": -end + 0.13, "hood1": float(w[0]) - 0.03, "top": float(d.belt) - 0.26, "door": float(d.doors[0]), "soft": false}


## Takes the body in CarParts apart further. Gives back name -> node with that piece, hung in the shell.
static func open(p: CarParts) -> Dictionary:
	if not p.bits.is_empty():
		return p.bits
	if p.shell == null:
		p._take_apart()
	var kind := p.vis.kind
	if not cut.has(kind):
		cut[kind] = _split(p)
	var made: Dictionary = cut[kind]
	for mi in p.shell.get_children(): # the body itself, not what was bolted on
		if mi is MeshInstance3D and mi.mesh == CarParts.cut[kind][0][0][1]:
			mi.free()
			break
	for q: String in made:
		var n := Node3D.new()
		p.add_child(n)
		p._show(n, [made[q]], Vector3.ZERO)
		p.bits[q] = n
	return p.bits


static func _split(p: CarParts) -> Dictionary:
	var whole: Array = CarParts.cut[p.vis.kind][0][0]
	var m: ArrayMesh = whole[1]
	var d := p.vis.data
	var q := _limits(d)
	var names: Array[String] = []
	for i: int in whole[0]:
		names.append(p.vis.whole_name(i))
	var made := {}
	for go in 2:
		made.clear()
		for s in m.get_surface_count():
			var a := m.surface_get_arrays(s)
			var idx: PackedInt32Array = a[Mesh.ARRAY_INDEX]
			var by := {}
			if names[s] not in LOOSE:
				by[""] = idx
			else:
				var at: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
				var up: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
				for i in range(0, idx.size(), 3):
					var t := _of(names[s], (at[idx[i]] + at[idx[i + 1]] + at[idx[i + 2]]) / 3.0, up[idx[i]], d, q)
					if not by.has(t):
						by[t] = PackedInt32Array()
					by[t].append(idx[i])
					by[t].append(idx[i + 1])
					by[t].append(idx[i + 2])
			for t: String in by:
				if not made.has(t):
					made[t] = [[], ArrayMesh.new()]
				made[t][0].append(whole[0][s])
				(made[t][1] as ArrayMesh).add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, CarParts._with(a, by[t]) if t == "" else CarParts._only(a, by[t]))
		if q.soft or (made.has("bumper_f") and (made.bumper_f[1] as ArrayMesh).get_aabb().size.x > q.hw * 1.5):
			break
		q.soft = true # the bumper is painted like the rest
	return made


const NAMES := {"bumper_f": "front bumper", "bumper_b": "rear bumper", "grille": "grille", "head_l": "left headlight", "head_r": "right headlight", "tail_l": "left tail light", "tail_r": "right tail light",
	"glass_f": "windshield", "glass_b": "rear window", "hood": "hood", "fender_l": "left fender", "fender_r": "right fender", "seat_l": "driver's seat", "seat_r": "passenger seat", "seat_b": "back seat",
	"dash": "dashboard", "radio": "radio", "mirror_l": "left mirror", "mirror_r": "right mirror", "plate_f": "front plate", "plate_b": "rear plate"}
const KIND := {"bumper": "bumper", "grille": "grille", "head": "lamp", "tail": "lamp", "glass": "glass", "hood": "hood", "fender": "fender", "seat": "seats", "dash": "dash", "radio": "radio", "mirror": "mirror", "plate": "plate"}


## Everything there is on this car besides doors, lids and wheels: {name, bit, kind, at (where to stand)}.
static func list(v: Vehicle) -> Array:
	var bits := open(v.visual.doors())
	var out := []
	var d := v.d
	var end: float = float(d.length) * 0.5
	var hw: float = d.half_width
	for b: String in NAMES:
		if not bits.has(b):
			continue
		var box := AABB()
		for mi: MeshInstance3D in bits[b].get_children():
			box = mi.mesh.get_aabb()
		var least: float = {"hood": 0.7, "glass_f": 0.8, "glass_b": 0.6, "bumper_f": 0.8, "bumper_b": 0.8, "fender_l": 0.5, "fender_r": 0.5}.get(b, 0.0)
		if maxf(box.size.x, box.size.z) < least: # a scrap of trim, not the thing itself
			continue
		var c := box.get_center()
		var s := -1.0 if c.x < 0.0 else 1.0
		var at := Vector3(s * (hw + 0.7), 0, c.z)
		match KIND[b.get_slice("_", 0)]:
			"bumper", "grille", "lamp", "plate":
				at = Vector3(c.x, 0, signf(c.z) * (end + 0.7))
			"hood":
				at = Vector3(0.35, 0, -end - 0.7)
			"glass":
				at = Vector3(hw + 0.7, 0, c.z)
			"dash", "radio":
				at = Vector3(hw + 0.7, 0, float(d.driver[2]) - 0.25)
			"seats":
				at.z = c.z + 0.1
				if b == "seat_b":
					at.x = -hw - 0.7
		out.append({"name": NAMES[b], "bit": b, "kind": KIND[b.get_slice("_", 0)], "at": at, "off": false})
	return out


## What is under the hood, standing in a dark hole: {"engine": node, "battery": node, "radiator": node}.
static func bay(v: Vehicle, k0: Node3D) -> Dictionary:
	var d := v.d
	var end: float = float(d.length) * 0.5
	var z0 := -end + 0.20
	var z1: float = float(d.windshield[0]) - 0.02
	var top: float = float(d.belt) - 0.14
	var hw: float = float(d.half_width) - 0.16
	var out := {}
	var low: float = float(d.rock) + 0.06
	var dark := Mat.surf("paintedMetal", 1.0, Color(0.030, 0.030, 0.034), {"grime": 1.0})
	var k := Kit.new()
	k.box(dark, Vector3(-hw, low - 0.02, z0), Vector3(hw * 2.0, 0.02, z1 - z0))
	for x: float in [-hw, hw - 0.02]:
		k.box(dark, Vector3(x, low, z0), Vector3(0.02, top - low - 0.06, z1 - z0))
	k.box(dark, Vector3(-hw, low, z0 - 0.02), Vector3(hw * 2.0, top - low - 0.10, 0.02))
	k.box(dark, Vector3(-hw, low, z1), Vector3(hw * 2.0, top - low, 0.02))
	k.commit(k0, "bay", false, 40.0)
	for q: Array in [["engine", Vector3(0, top - 0.36, (z0 + z1) * 0.5 + 0.08)], ["battery", Vector3(hw - 0.22, top - 0.24, z0 + 0.32)], ["radiator", Vector3(0, top - 0.32, z0 + 0.07)]]:
		var n := Node3D.new()
		n.position = q[1]
		k0.add_child(n)
		thing(q[0], n)
		out[q[0]] = n
	return out


## The pieces nobody sees until they are out. Gives back how big they are.
static func thing(what: String, n: Node3D) -> Vector3:
	var k := Kit.new()
	var size_ := Vector3(0.5, 0.5, 0.64)
	var iron := Mat.surf("rust", 1.0, Color(0.16, 0.16, 0.17), {"metal": 0.6, "grime": 1.0})
	match what:
		"engine":
			k.rbox(iron, Vector3(-0.22, -0.24, -0.32), Vector3(0.44, 0.34, 0.64), 0.03)
			for s: float in [-1.0, 1.0]:
				k.rbox(Props.steel(Color(0.30, 0.30, 0.31)), Vector3(s * 0.17 - 0.08, 0.08, -0.28), Vector3(0.16, 0.12, 0.56), 0.02)
			k.lathe(Props.steel(), Vector3(0, 0.14, 0), PackedVector2Array([Vector2(0.0, 0.0), Vector2(0.17, 0.0), Vector2(0.17, 0.10), Vector2(0.0, 0.11)]), 16)
		"battery":
			k.rbox(Mat.surf("leather", 1.0, Color(0.03, 0.03, 0.035)), Vector3(-0.13, -0.10, -0.09), Vector3(0.26, 0.19, 0.18), 0.01)
			for s: float in [-1.0, 1.0]:
				k.rbox(Props.steel(Color(0.45, 0.43, 0.38)), Vector3(s * 0.08 - 0.012, 0.09, -0.012), Vector3(0.024, 0.02, 0.024), 0.004)
			size_ = Vector3(0.26, 0.22, 0.18)
		"radiator":
			k.rbox(Mat.surf("paintedMetal", 1.0, Color(0.07, 0.07, 0.07), {"grime": 1.0}), Vector3(-0.30, -0.20, -0.025), Vector3(0.60, 0.40, 0.05), 0.008)
			for y: float in [-0.21, 0.19]:
				k.rbox(Props.steel(Color(0.32, 0.27, 0.16)), Vector3(-0.31, y, -0.035), Vector3(0.62, 0.05, 0.07), 0.012)
			for i in 14:
				k.box(Props.steel(Color(0.20, 0.20, 0.20)), Vector3(-0.28 + i * 0.042, -0.16, -0.030), Vector3(0.006, 0.35, 0.06))
			size_ = Vector3(0.62, 0.46, 0.08)
		"gearbox":
			k.rbox(iron, Vector3(-0.17, -0.17, -0.30), Vector3(0.34, 0.32, 0.22), 0.05)
			k.rbox(iron, Vector3(-0.11, -0.12, -0.10), Vector3(0.22, 0.22, 0.42), 0.04)
			k.tube(Props.steel(), PackedVector3Array([Vector3(0, 0, 0.3), Vector3(0, 0, 0.42)]), 0.04, 10, Color.WHITE, -1.0, true)
			size_ = Vector3(0.36, 0.34, 0.72)
		"exhaust":
			k.tube(iron, PackedVector3Array([Vector3(0, 0, -0.75), Vector3(0, 0, -0.25)]), 0.03, 10, Color.WHITE, -1.0, true)
			k.rbox(iron, Vector3(-0.11, -0.07, -0.25), Vector3(0.22, 0.14, 0.50), 0.05)
			k.tube(iron, PackedVector3Array([Vector3(0.04, 0, 0.25), Vector3(0.04, 0.02, 0.5), Vector3(0.10, 0.0, 0.7)]), 0.028, 10, Color.WHITE, -1.0, true)
			size_ = Vector3(0.24, 0.16, 1.45)
	k.commit(n, "piece", true, 60.0)
	return size_
