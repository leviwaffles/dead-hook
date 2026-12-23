class_name TowRig extends Node3D
## The moving parts on the back of the tow truck: two winch cables with hooks, and the lift that slides under a car and
## closes its claws behind the wheels. TowHitch says how far each part has got; this only draws it.
const TIP := Vector3(0.187, 2.865, 0.44)  # boom sheaves, measured from the back of the truck
const CLAW := 0.31                        # how far in front of and behind the axle the lift holds a tyre
var hitch: TowHitch
var truck: Vehicle
var back := 0.0
var carriage: Node3D
var arm: Node3D
var head: Node3D
var sides: Array[Node3D] = []
var fingers: Array[Node3D] = []
var hooks: Array[Node3D] = []
var cables: Array[Node3D] = []
var light: OmniLight3D
var sway := Vector3.ZERO
var was := Vector3.ZERO
var clock := 0.0


func setup(h: TowHitch) -> void:
	hitch = h
	truck = h.truck
	back = truck.d.length * 0.5
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF # drawn from smoothed positions every frame
	var steel := Mat.car("steel", "tow")
	var red := Mat.car("stripe", "tow")
	var dark := Mat.car("trim", "tow")
	var chrome := Mat.car("chrome", "tow")
	var yellow := Mat.surf("paintedMetal", 0.6, Color(0.85, 0.55, 0.06), {"desat": 0.8, "grime": 0.7})
	var k := Kit.new() # the slide the lift runs up and down on
	for x: float in [-0.15, 0.15]:
		k.rbox(steel, Vector3(x - 0.035, 0.22, back + 0.03), Vector3(0.07, 0.86, 0.09), 0.012)
	k.rbox(steel, Vector3(-0.2, 1.04, back + 0.02), Vector3(0.4, 0.07, 0.12), 0.015)
	k.rbox(steel, Vector3(-0.2, 0.19, back + 0.02), Vector3(0.4, 0.07, 0.12), 0.015)
	k.tube(chrome, PackedVector3Array([Vector3(0, 0.25, back + 0.07), Vector3(0, 1.05, back + 0.07)]), 0.024, 10)
	k.commit(self, "slide")
	carriage = _part(func(q: Kit) -> void:
		q.rbox(red, Vector3(-0.21, -0.12, -0.05), Vector3(0.42, 0.26, 0.12), 0.02)
		q.rbox(steel, Vector3(-0.1, -0.07, 0.02), Vector3(0.2, 0.15, 0.34), 0.015)
		for x: float in [-0.16, 0.16]:
			q.lathe(chrome, Vector3(x, 0.14, 0.0), PackedVector2Array([Vector2(0.022, 0), Vector2(0.022, 0.012), Vector2(0, 0.014)]), 6))
	arm = _part(func(q: Kit) -> void: q.rbox(steel, Vector3(-0.065, -0.05, 0.0), Vector3(0.13, 0.1, 1.0), 0.01))
	head = _part(func(q: Kit) -> void:
		q.rbox(red, Vector3(-0.72, -0.055, -0.06), Vector3(1.44, 0.11, 0.12), 0.018)
		q.lathe(steel, Vector3(0, 0.05, -0.02), PackedVector2Array([Vector2(0.09, 0), Vector2(0.09, 0.025), Vector2(0.04, 0.03), Vector2(0.04, 0.06), Vector2(0, 0.065)]), 14))
	for s: float in [-1.0, 1.0]:
		var side := _part(func(q: Kit) -> void:
			q.rbox(steel, Vector3(-0.68 if s > 0 else 0.0, -0.035, -0.04), Vector3(0.68, 0.07, 0.08), 0.01) # slides out of the crossbar
			q.rbox(red, Vector3(-0.045, -0.05, -0.07), Vector3(0.09, 0.1, CLAW * 2.0 + 0.12), 0.018)
			q.lathe(steel, Vector3(0, 0.045, CLAW * 2.0), PackedVector2Array([Vector2(0.055, 0), Vector2(0.055, 0.02), Vector2(0.025, 0.025), Vector2(0.025, 0.05), Vector2(0, 0.055)]), 12), head)
		sides.append(side)
		var finger := _part(func(q: Kit) -> void:
			q.rbox(steel, Vector3(-0.045, -0.045, 0.0), Vector3(0.09, 0.09, 0.32), 0.02)
			q.rbox(dark, Vector3(-0.05 if s > 0 else 0.03, -0.035, 0.05), Vector3(0.02, 0.07, 0.24), 0.006), side)
		finger.position = Vector3(0, 0, CLAW * 2.0)
		fingers.append(finger)
		hooks.append(_part(func(q: Kit) -> void:
			q.rbox(yellow, Vector3(-0.055, 0.02, -0.035), Vector3(0.11, 0.17, 0.07), 0.02)
			q.tube(steel, PackedVector3Array([Vector3(0, 0.05, -0.045), Vector3(0, 0.05, 0.045)]), 0.02, 10, Color.WHITE, -1.0, true)
			var bend := PackedVector3Array([Vector3(0, 0.04, 0), Vector3(0, -0.02, 0)])
			for i in 12:
				var a := -0.5 * PI + 0.6 + i / 11.0 * PI * 1.35
				bend.append(Vector3(0, -0.105 - sin(a) * 0.065, cos(a) * 0.065))
			q.tube(steel, bend, 0.019, 8, Color.WHITE, 0.010, true)
			q.tube(chrome, PackedVector3Array([Vector3(0, -0.025, 0.012), Vector3(0, -0.075, 0.055)]), 0.006, 6)))
		cables.append(_part(func(q: Kit) -> void: q.tube(steel, PackedVector3Array([Vector3.ZERO, Vector3.UP]), 0.011, 6)))
	light = OmniLight3D.new()
	light.light_color = Color(1.0, 0.5, 0.06)
	light.omni_range = 11.0
	light.light_energy = 0.0
	light.light_volumetric_fog_energy = 0.3
	light.position = Vector3(0, 2.75, 1.0)
	light.visible = false
	add_child(light)
	_process(0.0)


func _part(draw: Callable, under: Node3D = null) -> Node3D:
	var n := Node3D.new()
	(under if under else self).add_child(n)
	var k := Kit.new()
	draw.call(k)
	k.commit(n, "mesh")
	return n


func _process(dt: float) -> void:
	if hitch.state == TowHitch.S.REST and truck.freeze and dt > 0.0: # parked with nothing on it
		if light.visible:
			_flash(false)
		return
	clock += dt
	_flash(hitch.state != TowHitch.S.REST)
	if dt > 0.0: # hanging hooks lag behind the truck
		var push := truck.global_transform.basis.inverse() * (truck.linear_velocity - was) / dt
		was = truck.linear_velocity
		sway = sway.lerp(Vector3(clampf(-push.x * 0.03, -0.2, 0.2), 0, clampf(-push.z * 0.03, -0.12, 0.28)), 1.0 - exp(-dt * 4.0))
	var v := hitch.load
	var rel := Transform3D.IDENTITY
	if v and is_instance_valid(v):
		rel = truck.get_global_transform_interpolated().affine_inverse() * v.get_global_transform_interpolated()
	# the lift: down, back under the car, claws shut, up with the load
	var low := smoothstep(0.0, 1.0, hitch.low)
	var pivot := Vector3(0, lerpf(0.68, 0.13, low), back + 0.1)
	var goal := pivot + Vector3(0, 0, 0.34)
	var way := 0.0
	var wide := 0.66
	if v and is_instance_valid(v):
		var axle: float = v.d.axles[0 if hitch.end < 0.0 else 1]
		var under := rel * Vector3(0, 0, axle)
		pivot.y += clampf(under.y, 0.0, 0.5) * hitch.raise
		var flat := Vector3(under.x, 0, under.z - pivot.z)
		var dir := flat.normalized()
		var e := smoothstep(0.0, 1.0, hitch.under)
		goal = goal.lerp(pivot + dir * (flat.length() - CLAW), e)
		way = atan2(dir.x, dir.z) * e
		wide = lerpf(wide, (v.d.track if hitch.end < 0.0 else maxf(v.d.track2, v.d.track2 + v.d.dual * 0.5)) + v.d.wheel_half_width + 0.09, smoothstep(0.0, 0.5, hitch.under))
	carriage.position = pivot
	var reach := goal - pivot
	arm.transform = Transform3D(Basis(Vector3.UP, atan2(reach.x, reach.z)).scaled_local(Vector3(1, 1, maxf(reach.length(), 0.05))), pivot)
	head.transform = Transform3D(Basis(Vector3.UP, way), goal)
	for i in 2:
		var s := -1.0 if i == 0 else 1.0
		sides[i].position = Vector3(s * wide, 0, 0)
		fingers[i].rotation.y = -s * PI * 0.5 * smoothstep(0.0, 1.0, hitch.claw)
		# the cables and hooks
		var tip := Vector3(s * TIP.x, TIP.y, back + TIP.z)
		var at := tip + Vector3(0, -1.3, 0) + sway
		var turn := 0.0
		if v and is_instance_valid(v):
			var out: float = clampf(v.d.half_width * 0.5, 0.3, 0.55)
			var grip := rel * Vector3(s * out * -hitch.end, v.d.rock + 0.2, hitch.end * (v.d.length * 0.5 + 0.06))
			var r := smoothstep(0.0, 1.0, hitch.reach)
			var off := grip - tip
			at = at.lerp(grip, r) + Vector3(0, -sin(r * PI) * 0.25, sin(r * PI) * 0.3)
			turn = atan2(off.x, off.z) * r
		hooks[i].transform = Transform3D(Basis(Vector3.UP, turn), at)
		var line := tip - (at + Vector3(0, 0.17, 0))
		var l := maxf(line.length(), 0.05)
		var up := line / l
		var x := up.cross(Vector3.BACK if absf(up.z) < 0.9 else Vector3.RIGHT).normalized()
		cables[i].transform = Transform3D(Basis(x, up * l, x.cross(up)), at + Vector3(0, 0.17, 0))


## Amber beacons turn while the gear is in use.
func _flash(on: bool) -> void:
	light.visible = on
	var a := pow(maxf(0.0, sin(clock * 7.0)), 3.0) if on else 0.0
	light.light_energy = a * 3.2
	light.position.x = sin(clock * 7.0) * 0.5
	if truck.visual.beacon_mat:
		truck.visual.beacon_mat.set_shader_parameter("glow", a * 5.0)
