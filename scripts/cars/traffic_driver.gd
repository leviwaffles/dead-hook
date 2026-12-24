class_name TrafficDriver extends Node
## Ordinary driver: keeps right, obeys signals, brakes for people and cars, honks, panics when hit.
var v: Vehicle; var tr: Traffic; var heading: Vector3; var path: Array[Vector3] = []; var done := false; var stuck := 0.; var panic := 0.; var honk_cd := 0.; var cruise := 9.; var stopped_by_player := 0.; var wait_line := {}; var long := false; var planned := Vector3.INF; var turn := Vector3.ZERO; var served := Vector3.INF; var dwell := 0.; var pulled := 0. # city buses pull up once in every block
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
		var ahead := 3.6 + absf(v.speed) * .25 # looks this far along the arc
		while path.size() > 1 and (Vector2(path[0].x - p.x, path[0].z - p.z).length() < ahead or (path[0] - p).dot(f) < .5): path.pop_front()
		goal = path[0]; if path.size() == 1 and (Vector2(goal.x - p.x, goal.z - p.z).length() < 3.6 or (goal - p).dot(f) < -.5): path.pop_front()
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
			if dist < 34. and dist > 10.4:
				_plan(c)
				if turn.dot(heading) < .9: want = minf(want, sqrt(36. + 2. * 2.4 * maxf(0., dist - 11.))) # down to walking-the-corner speed by the time it starts
			if dist < 16.5 and dist > 10.4 and tr.city.signal_state(absf(heading.z) > .5) != 2 and panic <= 0: want = minf(want, maxf(0., (dist - 13.) * 1.5)) if dist > 12.2 else want
			elif dist <= 10.4 and dist > -2.: _choose(c)
		goal = _lane(p + heading * look, heading)
	if pulled > 0.: # lights behind: over to the right, in the middle of the block
		var ahead_ := _next_cross(p)
		if path.is_empty() and (ahead_ - p).dot(heading) > 15.: pulled += dt; goal += heading.cross(Vector3.UP) * .9; want = minf(want, 0. if pulled > 1.6 else 4.5)
		else: want = minf(want, 6.)
	want = minf(want, Checkpoint.guide(self))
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
	v.steer = clampf(ang * 1.9, -1, 1)
	if path.size() > 1 and stuck <= 7.: # exactly the lock that leads the back axle to the next point of the arc
		var back := lg - Vector3(0, 0, v.d.axles[1]); v.steer = clampf(atan(2. * absf(v.d.axles[1] - v.d.axles[0]) * sin(atan2(-back.x, -back.z)) / maxf(Vector2(back.x, back.z).length(), 1.)) / v.lock(), -1., 1.)
	var e := want - v.speed
	if rev: v.throttle = 0.; v.brake = .7; v.steer = -v.steer; return
	v.throttle = clampf(e * .35, 0., .75 if panic <= 0 else 1.); v.brake = clampf(-e * .32, 0., 1.) if v.speed > .5 else (1. if want < .3 and v.speed > .05 else 0.); v.blink = 1. if not path.is_empty() and fmod(v.clock, .8) < .4 else 0.
## Which way to go at a crossing. Made up well before it, so there is time to slow down for a turn.
func _plan(c: Vector3) -> void:
	if planned == c: return
	planned = c; var r := heading.cross(Vector3.UP); var opts := ([heading] if long and City.inside(c + heading * 40.) else [heading, heading, r, r, -r]).filter(func(o: Vector3) -> bool: return City.inside(c + o * 40.)); turn = opts.pick_random() if not opts.is_empty() else heading
func _choose(c: Vector3) -> void:
	_plan(c); var hh := heading; var h := turn; heading = h; planned = Vector3.INF
	if h.dot(hh) > .9: path = [_lane(c + h * 9., h)]; return
	if h.dot(hh) < -.9: # nowhere else to go
		var a := _lane(c - hh * 7.5, hh); var b := _lane(c + h * 9., h); path = [a.lerp(b, .5) + hh * 5., b]; return
	# round the corner on a true arc, from the middle of one lane to the middle of the other
	var in_ := _lane(c - hh * 20., hh); var out := _lane(c + h * 20., h); var corner := in_ + hh * (out - in_).dot(hh); var R := radius(h.dot(hh.cross(Vector3.UP)) > 0.); var mid := corner - hh * R + h * R; path = []
	for i in 10: var t := (i + 1) / 10. * PI * .5; path.append(mid - h * R * cos(t) + hh * R * sin(t))
	path.append(corner + h * (R + 5.))
## The turn that suits the car: a right turn as tight as the kerb asks for, a left turn wider.
func radius(right: bool) -> float:
	var wide := clampf((absf(v.d.axles[1] - v.d.axles[0]) - 2.9) * .9, 0., 2.); return (8. if right else 9.4) + wide
func hit_by_player(f: float) -> void: panic = 7.; if f > 3.5 and v.driver and v.driver.has_method("road_rage"): v.driver.road_rage()
