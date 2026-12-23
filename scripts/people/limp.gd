class_name Limp
## A body that is out cold and being handled. The pose is a set of directions, one for each part, and the skeleton is built up from the
## hips along them. Every limb keeps its length whatever the directions are, so nothing can stretch, and two poses blend cleanly.
const PARTS := ["up", "front", "spine", "head", "Lu", "Lf", "Ru", "Rf", "Lt", "Lc", "Rt", "Rc"]
const LIMBS := {"Lu": ["L UpperArm", "L Forearm"], "Lf": ["L Forearm", "L Hand"], "Ru": ["R UpperArm", "R Forearm"], "Rf": ["R Forearm", "R Hand"], "Lt": ["L Thigh", "L Calf"], "Lc": ["L Calf", "L Foot"], "Rt": ["R Thigh", "R Calf"], "Rc": ["R Calf", "R Foot"]}


static func _rest(sk: Skeleton3D, n: String) -> Transform3D:
	return sk.get_bone_global_rest(sk.find_bone("Bip01 " + n))


static func _axes(up: Vector3, front: Vector3) -> Basis:
	var u := up.normalized()
	var f := front - u * front.dot(u)
	f = f.normalized() if f.length() > 0.01 else u.cross(Vector3.RIGHT).normalized()
	return Basis(u.cross(f), u, f)


static func _arc(a: Vector3, b: Vector3) -> Basis:
	if a.dot(b) < -0.9999:
		return Basis(a.cross(Vector3.UP if absf(a.y) < 0.9 else Vector3.RIGHT).normalized(), PI)
	return Basis(Quaternion(a, b))


## Places for the parts of the body, in the space the pose is given in.
static func build(sk: Skeleton3D, p: Dictionary) -> Dictionary:
	var out := {}
	var size := sk.global_transform.basis.get_scale().x
	var hip := _rest(sk, "Pelvis")
	var chest := _rest(sk, "Spine2")
	var low := _axes(p.up, p.front)
	var high := _axes(p.spine, p.front)
	var put := func(n: String, b: Basis, o: Vector3) -> void: out[sk.find_bone("Bip01 " + n)] = Transform3D(b.orthonormalized(), o)
	put.call("Pelvis", low * hip.basis, p.hip)
	var at: Vector3 = p.hip + high * (chest.origin - hip.origin) * size
	put.call("Spine2", high * chest.basis, at)
	var head := _rest(sk, "Head")
	put.call("Head", _axes(p.head, high.z + high.y * 0.2) * head.basis, at + high * (head.origin - chest.origin) * size)
	for s: Array in [["Lu", "Lf", high, chest.origin, at], ["Ru", "Rf", high, chest.origin, at], ["Lt", "Lc", low, hip.origin, p.hip], ["Rt", "Rc", low, hip.origin, p.hip]]:
		var a := _rest(sk, LIMBS[s[0]][0])
		var b := _rest(sk, LIMBS[s[1]][0])
		var c := _rest(sk, LIMBS[s[1]][1])
		var base: Basis = s[2]
		var joint: Vector3 = s[4] + base * (a.origin - (s[3] as Vector3)) * size
		var turn := _arc((base * (b.origin - a.origin)).normalized(), (p[s[0]] as Vector3).normalized()) * base
		put.call(LIMBS[s[0]][0], turn * a.basis, joint)
		var knee := joint + turn * (b.origin - a.origin) * size
		var bend := _arc((turn * (c.origin - b.origin)).normalized(), (p[s[1]] as Vector3).normalized()) * turn
		put.call(LIMBS[s[1]][0], bend * b.basis, knee)
	return out


## The pose somebody lies in now, read from places like those build() gives.
static func read(sk: Skeleton3D, at: Dictionary) -> Dictionary:
	var turn := func(n: String) -> Basis: return (at[sk.find_bone("Bip01 " + n)] as Transform3D).basis.orthonormalized() * _rest(sk, n).basis.orthonormalized().inverse()
	var low: Basis = turn.call("Pelvis")
	var out := {"hip": (at[sk.find_bone("Bip01 Pelvis")] as Transform3D).origin, "up": low.y, "front": low.z, "spine": (turn.call("Spine2") as Basis).y, "head": (turn.call("Head") as Basis).y}
	for k: String in LIMBS:
		var d := (_rest(sk, LIMBS[k][1]).origin - _rest(sk, LIMBS[k][0]).origin).normalized()
		out[k] = (turn.call(LIMBS[k][0]) as Basis) * d
	return out


## The same pose turned about the hips.
static func turned(p: Dictionary, yaw: float) -> Dictionary:
	var b := Basis(Vector3.UP, yaw)
	return moved(p, Transform3D(b, (p.hip as Vector3) - b * (p.hip as Vector3)))


static func moved(p: Dictionary, t: Transform3D) -> Dictionary:
	var out := {"hip": t * (p.hip as Vector3)}
	for k: String in PARTS:
		out[k] = t.basis * (p[k] as Vector3)
	return out


static func blend(a: Dictionary, b: Dictionary, f: float) -> Dictionary:
	var out := {"hip": (a.hip as Vector3).lerp(b.hip, f)}
	for k: String in PARTS:
		var x := (a[k] as Vector3).normalized()
		var y := (b[k] as Vector3).normalized()
		out[k] = (_arc(x, y) * x if f >= 1.0 else (x.slerp(y, f) if x.dot(y) > -0.999 else (x.slerp((x.cross(Vector3.UP) + Vector3(0.01, 0, 0.02)).normalized(), f * 2.0) if f < 0.5 else y)))
	return out


## The poses below are written with the left side toward -x. Turns them round for a skeleton that has it toward +x.
static func sided(sk: Skeleton3D, p: Dictionary) -> Dictionary:
	if _rest(sk, "L UpperArm").origin.x > _rest(sk, "R UpperArm").origin.x:
		for k: String in LIMBS:
			p[k] = (p[k] as Vector3) * Vector3(-1, 1, 1)
	return p


## Over a right shoulder: forward is -z, the shoulder is at `hip`. swing moves what hangs free as the carrier walks.
static func shoulder(hip: Vector3, swing: float, bob: float) -> Dictionary:
	var s := swing * 0.10
	return {"hip": hip + Vector3(0, bob, 0), "up": Vector3(0, 0.10, 1), "front": Vector3(0, -1, 0.10), "spine": Vector3(0, -0.50, 0.86), "head": Vector3(s * 0.6, -0.94, 0.34),
		"Lu": Vector3(-0.16 + s, -1, 0.14), "Lf": Vector3(-0.04 + s * 1.6, -1, -0.05), "Ru": Vector3(0.16 + s, -1, 0.10), "Rf": Vector3(0.06 + s * 1.6, -1, -0.02),
		"Lt": Vector3(-0.07, -0.52, -0.85), "Lc": Vector3(-0.02 + s * 0.5, -1, -0.06 - s * 0.4), "Rt": Vector3(0.10, -0.46, -0.88), "Rc": Vector3(0.04 + s * 0.5, -1, -0.02 + s * 0.4)}


## Upright, or part of the way: low is 0 on the feet and 1 crouched with a hand on the ground. Forward is -z.
static func upright(sk: Skeleton3D, low: float) -> Dictionary:
	var tall: float = _rest(sk, "Pelvis").origin.y * sk.global_transform.basis.get_scale().x
	return {"hip": Vector3(0, tall * lerpf(1.0, 0.48, low), 0.10 * low), "up": Vector3(0, 1, -0.5 * low), "front": Vector3(0, -0.5 * low, -1), "spine": Vector3(0, 1, -0.9 * low), "head": Vector3(0, 1, -0.5 * low),
		"Lu": Vector3(-0.14, -1, -0.5 * low), "Lf": Vector3(-0.05, -1, -0.15 - 0.3 * low), "Ru": Vector3(0.14, -1, -0.6 * low), "Rf": Vector3(0.05, -1, -0.15),
		"Lt": Vector3(-0.08, -1.0 + 0.9 * low, -0.02 - 0.9 * low), "Lc": Vector3(-0.03, -1, 0.04 + 0.5 * low), "Rt": Vector3(0.08, -1.0 + 0.6 * low, -0.02 - 0.6 * low), "Rc": Vector3(0.03, -1.0 + 0.4 * low, 0.04 + 0.9 * low)}


## Sitting up in a truck bed, holding on. Where the hips lie stays as it was.
static func sat_up(hip: Vector3) -> Dictionary:
	return {"hip": hip + Vector3(0, 0.04, 0), "up": Vector3(0, 1, 0.35), "front": Vector3(0, 0.35, -1), "spine": Vector3(0, 1, 0.12), "head": Vector3(0.05, 1, -0.1),
		"Lu": Vector3(-0.5, -0.8, 0.25), "Lf": Vector3(-0.3, -0.9, -0.1), "Ru": Vector3(0.5, -0.8, 0.2), "Rf": Vector3(0.3, -0.9, -0.1),
		"Lt": Vector3(-0.2, 0.45, -0.9), "Lc": Vector3(-0.08, -0.75, -0.6), "Rt": Vector3(0.2, 0.30, -0.95), "Rc": Vector3(0.05, -0.6, -0.8)}


## On the back on a flat floor, head toward -z. Three ways to lie, and knees drawn up where it is short.
static func flat(hip: Vector3, way: int, tight: bool) -> Dictionary:
	var p := {"hip": hip, "up": Vector3(0, 0, -1), "front": Vector3.UP, "spine": Vector3(0, 0.03, -1), "head": Vector3(0.10, 0.02, -1),
		"Lu": Vector3(-0.42, -0.06, 0.9), "Lf": Vector3(-0.10, 0.02, 1), "Ru": Vector3(0.50, -0.06, 0.86), "Rf": Vector3(0.22, 0.02, 1),
		"Lt": Vector3(-0.14, 0.02, 1), "Lc": Vector3(-0.10, -0.03, 1), "Rt": Vector3(0.20, 0.10, 1), "Rc": Vector3(0.02, -0.12, 1)}
	if way % 3 == 1: # one arm across the belly
		p.Ru = Vector3(0.40, 0.05, 0.9)
		p.Rf = Vector3(-0.80, 0.30, 0.52)
		p.head = Vector3(-0.22, 0.02, -1)
	elif way % 3 == 2: # arms flung out
		p.Lu = Vector3(-0.9, -0.05, 0.2)
		p.Lf = Vector3(-0.35, 0.03, -0.9)
	if tight:
		p.Lt = Vector3(-0.22, 0.72, 0.66)
		p.Lc = Vector3(-0.06, -0.86, 0.50)
		p.Rt = Vector3(0.30, 0.66, 0.70)
		p.Rc = Vector3(0.10, -0.80, 0.60)
	return p


## On one side with the knees pulled up, head toward +x and face toward +z: for a trunk.
static func curled(hip: Vector3, way: int) -> Dictionary:
	var w := 0.10 if way % 2 == 0 else -0.08
	return {"hip": hip, "up": Vector3(1, 0.02, 0.10), "front": Vector3(-0.10, 0.30 + w, 1), "spine": Vector3(0.93, 0.05, 0.30), "head": Vector3(0.72, -0.05, 0.62),
		"Lu": Vector3(-0.35, -0.10, 0.90), "Lf": Vector3(0.62, 0.02, 0.60), "Ru": Vector3(-0.55, 0.22, 0.72), "Rf": Vector3(-0.15, -0.30, 0.85),
		"Lt": Vector3(0.42, 0.06, 0.90), "Lc": Vector3(-0.92, -0.04, -0.30), "Rt": Vector3(0.22, 0.20 + w, 0.95), "Rc": Vector3(-0.90, -0.16, -0.36)}


## Out cold in a car seat, facing -z: the first against the backrest with the chin down, the next on their lap, folded forward.
## Under a low roof (low = 1) they sag further, the first toward the middle of the car.
static func slumped(hip: Vector3, way: int, low := 0.0) -> Dictionary:
	if way % 2 == 0:
		return {"hip": hip, "up": Vector3(0.04, 0.96, 0.26), "front": Vector3(0, 0.26, -0.96), "spine": Vector3(0.10, 0.97, 0.18).lerp(Vector3(-0.44, 0.78, 0.12), low), "head": Vector3(0.40, 0.78, -0.46).lerp(Vector3(-0.72, 0.36, -0.55), low),
			"Lu": Vector3(-0.24, -0.92, -0.20), "Lf": Vector3(0.22, -0.40, -0.88), "Ru": Vector3(0.20, -0.95, -0.14), "Rf": Vector3(-0.10, -0.62, -0.78),
			"Lt": Vector3(-0.18, 0.05, -1), "Lc": Vector3(-0.02, -0.92, -0.32), "Rt": Vector3(0.18, 0.03, -1), "Rc": Vector3(0.05, -0.94, -0.26)}
	return {"hip": hip, "up": Vector3(0.05, 0.86, -0.50), "front": Vector3(0, -0.50, -0.86), "spine": Vector3(0.16, 0.66, -0.72).lerp(Vector3(0.12, 0.30, -0.95), low), "head": Vector3(0.30, -0.10, -0.94).lerp(Vector3(0.20, -0.62, -0.76), low),
		"Lu": Vector3(-0.22, -0.96, -0.16), "Lf": Vector3(0.10, -0.92, -0.36), "Ru": Vector3(0.16, -0.97, -0.10), "Rf": Vector3(-0.06, -0.96, -0.26),
		"Lt": Vector3(-0.30, -0.02, -0.95), "Lc": Vector3(-0.06, -0.96, -0.20), "Rt": Vector3(0.26, -0.04, -0.96), "Rc": Vector3(0.05, -0.97, -0.16)}


## On the back across a car seat, head toward -x, legs hanging off the front edge (-z).
static func on_seat(hip: Vector3, way: int) -> Dictionary:
	var p := {"hip": hip, "up": Vector3(-1, 0.06, 0), "front": Vector3(0, 1, -0.25), "spine": Vector3(-0.98, 0.12, 0.05), "head": Vector3(-0.90, 0.32, -0.10),
		"Lu": Vector3(0.75, -0.10, -0.55), "Lf": Vector3(0.70, 0.12, -0.30), "Ru": Vector3(0.62, -0.05, 0.20), "Rf": Vector3(0.55, 0.45, -0.60),
		"Lt": Vector3(0.62, 0.42, -0.62), "Lc": Vector3(0.10, -0.92, -0.30), "Rt": Vector3(0.80, 0.52, -0.20), "Rc": Vector3(0.12, -0.95, -0.12)}
	if way % 2 == 1:
		p.head = Vector3(-0.92, 0.05, -0.38)
	return p


## The same pose with the hands tied together, and the feet. ahead: how far the hands are held in front of the body.
static func bound(sk: Skeleton3D, p: Dictionary, ahead := 0.32) -> Dictionary:
	var out := p.duplicate()
	var left := _axes(p.spine, p.front) * (_rest(sk, "L UpperArm").origin - _rest(sk, "R UpperArm").origin).normalized()
	var f := (p.front as Vector3).normalized() * ahead
	var u := (((p.Lu as Vector3).normalized() + (p.Ru as Vector3).normalized()) * 0.5 + (p.spine as Vector3) * -0.02).normalized()
	var d := (((p.Lf as Vector3).normalized() + (p.Rf as Vector3).normalized()) * 0.5 + (p.spine as Vector3) * -0.02).normalized()
	var t := ((p.Lt as Vector3).normalized() + (p.Rt as Vector3).normalized()).normalized()
	var c := ((p.Lc as Vector3).normalized() + (p.Rc as Vector3).normalized()).normalized()
	for s: Array in [["L", 1.0], ["R", -1.0]]:
		out[s[0] + "u"] = (u + f * 0.8).normalized()
		out[s[0] + "f"] = (d * 0.78 + f - left * 0.60 * float(s[1])).normalized()
		out[s[0] + "t"] = (t - left * 0.06 * float(s[1])).normalized()
		out[s[0] + "c"] = (c - left * 0.02 * float(s[1])).normalized()
	return out


## Points of a built pose that stick out furthest, each with the room it takes: [place, half its thickness, what turns it, where that hangs from].
static func _tips(sk: Skeleton3D, p: Dictionary, at: Dictionary) -> Array:
	var size := sk.global_transform.basis.get_scale().x
	var o := func(n: String) -> Vector3: return (at[sk.find_bone("Bip01 " + n)] as Transform3D).origin
	var hip: Vector3 = p.hip
	var out := [[hip, 0.13, "", hip], [o.call("Spine2"), 0.14, "spine", hip], [(o.call("Head") as Vector3) + (p.head as Vector3).normalized() * 0.17 * size, 0.08, "head", o.call("Head")], [o.call("Head"), 0.10, "spine", hip]]
	for k: String in LIMBS:
		var from: Vector3 = o.call(LIMBS[k][0])
		var long := (_rest(sk, LIMBS[k][1]).origin - _rest(sk, LIMBS[k][0]).origin).length() * size
		var last := k.ends_with("f") or k.ends_with("c")
		out.append([from + (p[k] as Vector3).normalized() * (long + (0.13 * size if k.ends_with("f") else 0.05 * size if last else 0.0)), 0.09 if k.ends_with("c") else 0.06, k, from])
	return out


## The nearest place inside a room. Its walls may lean in above the belt line, as they do in a car.
static func within(q: Vector3, m: float, r: Dictionary) -> Vector3:
	var y := clampf(q.y, float(r.y0) + m * 0.8, maxf(float(r.y0) + m * 0.8, float(r.y1) - m))
	var up := clampf((y + m - float(r.belt)) / maxf(0.05, float(r.y1) - float(r.belt)), 0.0, 1.0) if r.has("belt") else 0.0
	var wall := func(k: String) -> float: return lerpf(r[k], r.get("t" + k, r[k]), up)
	var x0: float = wall.call("x0")
	var x1: float = wall.call("x1")
	var z0: float = wall.call("z0")
	var z1: float = wall.call("z1")
	return Vector3(clampf(q.x, x0 + m, x1 - m) if x1 - x0 > m * 2.0 else (x0 + x1) * 0.5, y, clampf(q.z, z0 + m, z1 - m) if z1 - z0 > m * 2.0 else (z0 + z1) * 0.5)


## How far the furthest part of a pose reaches out of a room.
static func outside(sk: Skeleton3D, p: Dictionary, r: Dictionary) -> float:
	var most := 0.0
	for t: Array in _tips(sk, p, build(sk, p)):
		most = maxf(most, (t[0] as Vector3).distance_to(within(t[0], t[1], r)))
	return most


## The same pose moved and folded up until all of it is inside.
static func fit(sk: Skeleton3D, pose: Dictionary, r: Dictionary) -> Dictionary:
	var p := pose.duplicate()
	var best := p
	var least := 1e9
	for go in 14:
		var low := Vector3.ZERO
		var high := Vector3.ZERO
		var tips := _tips(sk, p, build(sk, p))
		var over := 0.0
		for t: Array in tips:
			var d := within(t[0], t[1], r) - (t[0] as Vector3)
			low = low.min(d)
			high = high.max(d)
			over = maxf(over, d.length())
		if over < least:
			least = over
			best = p
		if over < 0.015:
			break
		p = p.duplicate()
		if go % 2 == 0: # all of it, away from the walls it is in
			p.hip += low + high
			continue
		for t: Array in tips: # and what still is in a wall turns away from it
			if t[2] == "":
				continue
			var d := within(t[0], t[1], r) - (t[0] as Vector3)
			if d.length() < 0.01:
				continue
			var arm := (t[0] as Vector3) - (t[3] as Vector3)
			var to := arm + d * 1.25
			if to.length() < arm.length() * 0.6: # it has to go somewhere: along the wall, where there is most room
				var side := (within(t[3] + Vector3(0, 0, 9), 0.0, r) + within(t[3] - Vector3(0, 0, 9), 0.0, r)) * 0.5 - (t[3] as Vector3)
				if absf(side.z) < 0.05:
					side = (within(t[3] + Vector3(9, 0, 0), 0.0, r) + within(t[3] - Vector3(9, 0, 0), 0.0, r)) * 0.5 - (t[3] as Vector3)
				to += (side + Vector3(0.01, 0.02, 0.01)).normalized() * arm.length() * 0.7
			p[t[2]] = to.normalized()
			if t[2] == "spine":
				p.up = (p.up as Vector3).normalized().lerp(to.normalized(), 0.5)
	return best
