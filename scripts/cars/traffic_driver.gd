class_name TrafficDriver extends Node
## Ordinary driver: keeps right, obeys signals, brakes for people and cars, honks, panics when hit.
var v: Vehicle; var tr: Traffic; var heading: Vector3; var path: Array[Vector3] = []; var done := false; var stuck := 0.; var panic := 0.; var honk_cd := 0.; var cruise := 9.; var stopped_by_player := 0.; var wait_line := {}; var long := false; var served := Vector3.INF; var dwell := 0. # city buses pull up once in every block
func setup(vh: Vehicle, t: Traffic, h: Vector3) -> void: v = vh; tr = t; heading = h; cruise = randf_range(8., 11.5); long = v.d.length > 8.; if v.kind == "citybus": cruise = 8.5
func _lane(p: Vector3, h: Vector3) -> Vector3: # nearest point on the lane centre for this heading
	var r := h.cross(Vector3.UP) * 1.8
	return Vector3(p.x, 0, City.street_z(p.z) + r.z) if absf(h.x) > .5 else Vector3(City.avenue_x(p.x) + r.x, 0, p.z)
func _next_cross(p: Vector3) -> Vector3:
	var a := City.CX if absf(heading.x) > .5 else City.CZ; var s := City.PX if absf(heading.x) > .5 else City.PZ; var d := heading.x + heading.z; var q := p.x if absf(heading.x) > .5 else p.z
	var line := a + s * (ceilf((q - 4. - a) / s) if d > 0 else floorf((q + 4. - a) / s))
	return Vector3(line, 0, City.street_z(p.z)) if absf(heading.x) > .5 else Vector3(City.avenue_x(p.x), 0, line)
func _physics_process(dt: float) -> void:
	if v == null or v.driver == null: return
	honk_cd -= dt; panic = maxf(0., panic - dt); var p := v.global_position; var f := -v.global_transform.basis.z; var want := cruise * (1.7 if panic > 0 else 1.)
	if v.hp <= 0: v.hold(); return
	var goal: Vector3
	if not path.is_empty():
		goal = path[0]; if Vector2(goal.x - p.x, goal.z - p.z).length() < 3.2 or (goal - p).dot(f) < -.5: path.pop_front()
		want = minf(want, 6.2)
	else:
		var c := _next_cross(p); var look := clampf(absf(v.speed) * .8, 5., 12.)
		if c != Vector3.INF:
			var whole := (c - p).dot(heading); var dist := whole - maxf(0., v.d.length * .5 - 2.7)
			if v.kind == "citybus" and c != served and panic <= 0.:
				var to := whole - (City.PX if absf(heading.x) > .5 else City.PZ) * .5
				if to < -6.: served = c
				elif to < 14.:
					want = minf(want, maxf(0., to * .8))
					if absf(v.speed) < .4 and to < 1.5: dwell += dt
					if dwell > 4.5: dwell = 0.; served = c
			if dist < 16.5 and dist > 10.4 and tr.city.signal_state(absf(heading.z) > .5) != 2 and panic <= 0: want = minf(want, maxf(0., (dist - 13.) * 1.5)) if dist > 12.2 else want
			elif dist <= 10.4 and dist > -2.: _choose(c)
		goal = _lane(p + heading * look, heading)
	# obstacles ahead
	var ss := v.get_world_3d().direct_space_state; var reach := 3.5 + absf(v.speed) * .95; var o = p + Vector3(0, .65, 0) + f * (v.d.length * .5 - .1); var blocked := 1e9; var who: Object = null
	for sx: float in [-.75, 0., .75]:
		var a = o + v.global_transform.basis.x * sx; var q := PhysicsRayQueryParameters3D.create(a, a + f.rotated(Vector3.UP, v.steer_now * .8) * reach, 2 | 4 | 8); q.exclude = [v.get_rid()]; var h := ss.intersect_ray(q)
		if h: var dd = a.distance_to(h.position); if dd < blocked: blocked = dd; who = h.collider
	if blocked < 1e8: want = minf(want, maxf(0., (blocked - 1.9) * 1.15))
	if want < .6 and absf(v.speed) < .8 and blocked < 5.: stuck += dt
	else: stuck = maxf(0., stuck - dt * 2.)
	if stuck > 2.2 and honk_cd < 0: v.honk(); honk_cd = randf_range(2.5, 6.)
	var rev := false
	if stuck > 7. and who is Vehicle and (who.driver == null or who.is_player): rev = stuck < 8.6; if not rev and stuck > 10.: stuck = 2.5
	var lg := v.to_local(goal + Vector3(0, p.y - goal.y, 0)); var ang := atan2(-lg.x, -lg.z); if stuck > 8.6: ang += .55; want = 2.5
	v.steer = clampf(ang * 1.9, -1, 1); var e := want - v.speed
	if rev: v.throttle = 0.; v.brake = .7; v.steer = -v.steer; return
	v.throttle = clampf(e * .35, 0., .75 if panic <= 0 else 1.); v.brake = clampf(-e * .32, 0., 1.) if v.speed > .5 else (1. if want < .3 and v.speed > .05 else 0.); v.blink = 1. if not path.is_empty() and fmod(v.clock, .8) < .4 else 0.
func _choose(c: Vector3) -> void:
	var r := heading.cross(Vector3.UP); var opts := ([heading] if long and City.inside(c + heading * 40.) else [heading, heading, r, r, -r]).filter(func(o: Vector3) -> bool: return City.inside(c + o * 40.)); var h: Vector3 = opts.pick_random() if not opts.is_empty() else heading; var in_ := _lane(c - heading * 7.5, heading); var hh := heading; heading = h; var out := _lane(c + h * 9., h)
	if h == hh: path = [out]; return
	var corner := in_ + hh * (out - in_).dot(hh); path = []; for i in 5: var t := (i + 1) / 5.; path.append(in_.lerp(corner, t).lerp(corner.lerp(out, t), t))
func hit_by_player(f: float) -> void: panic = 7.; if f > 3.5 and v.driver and v.driver.has_method("road_rage"): v.driver.road_rage()
