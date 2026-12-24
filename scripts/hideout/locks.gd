class_name Locks extends RefCounted
## What keeps a door shut, made the way it is: cylinders, deadlocks, hasps with padlocks, and the double bar lock New York is known for.
## Everything is fixed to the leaf and swings with it. Only the keepers and brackets stay on the frame.

static func steel() -> Material:
	return Props.steel(Color(0.50, 0.51, 0.52))


static func dark() -> Material:
	return Mat.surf("metal", 2.2, Color(0.20, 0.20, 0.21), {"metal": 0.7, "rough_mul": 0.8, "desat": 0.9})


static func brass() -> Material:
	return Mat.surf("metal", 2.6, Color(0.95, 0.68, 0.26), {"metal": 0.45, "rough_mul": 0.7, "desat": 0.6, "normal_power": 0.3})


## Lies flat against the door: turns a lathe (which grows along +y) so it grows out of the face on side s.
static func _out(at: Vector3, s: float) -> Transform3D:
	return Transform3D(Basis(Vector3.RIGHT, PI * 0.5 * s), at)


static func round_(k: Kit, m: Material, at: Vector3, s: float, prof: PackedVector2Array, seg := 18) -> void:
	k.xf = _out(at, s)
	k.lathe(m, Vector3.ZERO, prof, seg)
	k.xf = Transform3D.IDENTITY


## A box by its middle, `out` thick, standing on the face at z on side s.
static func plate(k: Kit, m: Material, c: Vector2, size: Vector2, z: float, out: float, s: float, r := 0.004) -> void:
	k.rbox(m, Vector3(c.x - size.x * 0.5, c.y - size.y * 0.5, z * s if s > 0.0 else z * s - out), Vector3(size.x, size.y, out), minf(r, out * 0.45))


static func rivet(k: Kit, m: Material, at: Vector2, z: float, s: float, r := 0.007) -> void:
	round_(k, m, Vector3(at.x, at.y, z * s), s, PackedVector2Array([Vector2(r, 0.0), Vector2(r * 0.95, r * 0.35), Vector2(r * 0.55, r * 0.7), Vector2(0.0, r * 0.8)]), 10)


## The round face of a lock with its key slot, in a collar nobody gets a wrench on.
static func cylinder(k: Kit, at: Vector2, z: float, s: float) -> void:
	round_(k, steel(), Vector3(at.x, at.y, z * s), s, PackedVector2Array([Vector2(0.034, 0.0), Vector2(0.032, 0.009), Vector2(0.024, 0.017), Vector2(0.019, 0.017)]), 22)
	round_(k, brass(), Vector3(at.x, at.y, z * s), s, PackedVector2Array([Vector2(0.0185, 0.0), Vector2(0.0185, 0.0145), Vector2(0.0170, 0.0155), Vector2(0.0, 0.0155)]), 20)
	plate(k, Props.rubber(), at + Vector2(0, -0.001), Vector2(0.0030, 0.016), z + 0.0150, 0.0012, s, 0.0004)


## A lever on a long plate, on both faces.
static func handle(k: Kit, w: float, y: float, z: float) -> void:
	for s: float in [-1.0, 1.0]:
		var x := w - 0.075
		plate(k, steel(), Vector2(x, y), Vector2(0.044, 0.21), z, 0.006, s, 0.003)
		round_(k, steel(), Vector3(x, y + 0.045, (z + 0.006) * s), s, PackedVector2Array([Vector2(0.016, 0.0), Vector2(0.012, 0.012), Vector2(0.010, 0.040)]), 14)
		var o := (z + 0.050) * s
		k.tube(steel(), PackedVector3Array([Vector3(x, y + 0.045, (z + 0.02) * s), Vector3(x, y + 0.045, o - 0.008 * s), Vector3(x - 0.012, y + 0.045, o), Vector3(x - 0.10, y + 0.043, o), Vector3(x - 0.125, y + 0.040, o - 0.010 * s)]), 0.0095, 10, Color.WHITE, -1.0, true)
		plate(k, Props.rubber(), Vector2(x, y - 0.052), Vector2(0.005, 0.016), z + 0.0055, 0.0012, s, 0.0004)
		for q: float in [-0.092, 0.092]:
			rivet(k, dark(), Vector2(x, y + q), z + 0.006, s, 0.005)


## Body, bow, and a name nobody can read stamped into it.
static func padlock(k: Kit, at: Vector3, s: float) -> void:
	k.xf = Transform3D(Basis(Vector3.FORWARD, 0.05), at)
	k.tube(steel(), PackedVector3Array([Vector3(-0.014, -0.030, 0), Vector3(-0.014, -0.006, 0), Vector3(-0.010, 0.004, 0), Vector3(0, 0.008, 0), Vector3(0.010, 0.004, 0), Vector3(0.014, -0.006, 0), Vector3(0.014, -0.030, 0)]), 0.0042, 9)
	k.rbox(brass(), Vector3(-0.025, -0.074, -0.0105), Vector3(0.050, 0.046, 0.021), 0.005)
	k.rbox(steel(), Vector3(-0.0252, -0.037, -0.0107), Vector3(0.0504, 0.005, 0.0214), 0.001)
	k.rbox(steel(), Vector3(-0.0252, -0.069, -0.0107), Vector3(0.0504, 0.005, 0.0214), 0.001)
	k.xf = Transform3D.IDENTITY
	round_(k, dark(), at + Vector3(0.003, -0.052, 0.0105 * s), s, PackedVector2Array([Vector2(0.007, 0.0), Vector2(0.007, 0.0008), Vector2(0.0, 0.0008)]), 12)


## A bolt as thick as a thumb in its guides, with a hasp folded over a staple and a padlock through it. On one face of a door w wide.
static func bolt(k: Kit, w: float, y: float, z: float, s: float) -> void:
	var tip := w + 0.02
	w -= 0.07
	plate(k, dark(), Vector2(w - 0.17, y), Vector2(0.28, 0.076), z, 0.005, s, 0.002)
	var o := (z + 0.021) * s
	k.tube(steel(), PackedVector3Array([Vector3(w - 0.29, y, o), Vector3(tip, y, o)]), 0.0105, 12, Color.WHITE, -1.0, true)
	for x: float in [w - 0.262, w - 0.15, w - 0.045]:
		plate(k, dark(), Vector2(x, y), Vector2(0.026, 0.040), z + 0.004, 0.030, s, 0.006)
	k.tube(steel(), PackedVector3Array([Vector3(w - 0.205, y, o), Vector3(w - 0.205, y - 0.012, o + 0.018 * s), Vector3(w - 0.205, y - 0.036, o + 0.026 * s)]), 0.0075, 10, Color.WHITE, -1.0, true) # the knob that slides it
	for x: float in [w - 0.298, w - 0.042]:
		for q: float in [-0.028, 0.028]:
			rivet(k, steel(), Vector2(x, y + q), z + 0.005, s, 0.0055)
	var h := y - 0.105 # the hasp under it
	plate(k, dark(), Vector2(w - 0.235, h), Vector2(0.075, 0.050), z, 0.004, s, 0.0015)
	k.tube(dark(), PackedVector3Array([Vector3(w - 0.194, h - 0.025, (z + 0.005) * s), Vector3(w - 0.194, h + 0.025, (z + 0.005) * s)]), 0.006, 9, Color.WHITE, -1.0, true)
	plate(k, dark(), Vector2(w - 0.130, h), Vector2(0.125, 0.040), z + 0.004, 0.004, s, 0.0015)
	k.tube(steel(), PackedVector3Array([Vector3(w - 0.092, h + 0.012, (z + 0.004) * s), Vector3(w - 0.092, h + 0.012, (z + 0.024) * s), Vector3(w - 0.092, h - 0.012, (z + 0.024) * s), Vector3(w - 0.092, h - 0.012, (z + 0.004) * s)]), 0.0042, 8)
	padlock(k, Vector3(w - 0.092, h - 0.004, (z + 0.0215) * s), s)
	for x: float in [w - 0.258, w - 0.215]:
		for q: float in [-0.015, 0.015]:
			rivet(k, steel(), Vector2(x, h + q), z + 0.004, s, 0.0045)


## A deadlock screwed to the inside of the leaf, its keeper on the frame, and the cylinder outside.
static func deadlock(k: Kit, f: Kit, w: float, y: float, z: float, s: float) -> void:
	plate(k, dark(), Vector2(w - 0.066, y), Vector2(0.125, 0.098), z, 0.031, s, 0.007)
	plate(k, steel(), Vector2(w - 0.066, y), Vector2(0.100, 0.074), z + 0.0305, 0.0015, s, 0.0006)
	round_(k, brass(), Vector3(w - 0.074, y, (z + 0.031) * s), s, PackedVector2Array([Vector2(0.013, 0.0), Vector2(0.012, 0.010), Vector2(0.0, 0.010)]), 16)
	plate(k, brass(), Vector2(w - 0.074, y), Vector2(0.012, 0.040), z + 0.040, 0.013, s, 0.005) # the thumb turn
	for q: Vector2 in [Vector2(-0.114, -0.038), Vector2(-0.114, 0.038), Vector2(-0.018, -0.038), Vector2(-0.018, 0.038)]:
		rivet(k, steel(), Vector2(w, y) + q, z + 0.031, s, 0.0045)
	plate(f, dark(), Vector2(w * 0.5 + 0.030, y), Vector2(0.044, 0.098), z, 0.031, s, 0.007)
	cylinder(k, Vector2(w - 0.074, y), z, -s)


## A bar to each side out of one box in the middle. Returns the two bars, which slide home into the box when the door opens.
static func double_bar(leaf: Node3D, k: Kit, f: Kit, w: float, y: float, z: float, s: float) -> Array[Node3D]:
	var mid := w * 0.5
	plate(k, dark(), Vector2(mid, y), Vector2(0.20, 0.150), z, 0.012, s, 0.004)
	plate(k, Mat.surf("paintedMetal", 2.0, Color(0.16, 0.17, 0.17), {"desat": 1.0}), Vector2(mid, y), Vector2(0.168, 0.118), z + 0.011, 0.040, s, 0.012)
	round_(k, brass(), Vector3(mid, y, (z + 0.051) * s), s, PackedVector2Array([Vector2(0.021, 0.0), Vector2(0.019, 0.012), Vector2(0.0, 0.012)]), 18)
	plate(k, brass(), Vector2(mid, y), Vector2(0.060, 0.013), z + 0.062, 0.014, s, 0.005)
	for q: Vector2 in [Vector2(-0.090, -0.065), Vector2(-0.090, 0.065), Vector2(0.090, -0.065), Vector2(0.090, 0.065)]:
		rivet(k, steel(), Vector2(mid, y) + q, z + 0.012, s, 0.006)
	cylinder(k, Vector2(mid, y), z, -s)
	var out: Array[Node3D] = []
	for d: float in [-1.0, 1.0]:
		var b := Node3D.new()
		var q := Kit.new()
		var x0 := mid + d * 0.05
		var x1 := mid + d * (w * 0.5 + 0.052)
		q.rbox(steel(), Vector3(minf(x0, x1), y - 0.019, (z + 0.031) * s - 0.006), Vector3(absf(x1 - x0), 0.038, 0.012), 0.003)
		q.commit(b, "bar", false, 40.0)
		leaf.add_child(b)
		b.set_meta("way", -d)
		out.append(b)
		plate(k, dark(), Vector2(mid + d * (w * 0.5 - 0.07), y), Vector2(0.030, 0.066), z, 0.044, s, 0.005) # guide
		rivet(k, steel(), Vector2(mid + d * (w * 0.5 - 0.07), y + 0.026), z + 0.044, s, 0.0045)
		rivet(k, steel(), Vector2(mid + d * (w * 0.5 - 0.07), y - 0.026), z + 0.044, s, 0.0045)
		plate(f, dark(), Vector2(d * (w * 0.5 + 0.046), y), Vector2(0.036, 0.090), z, 0.050, s, 0.006) # and what it goes into
	return out
