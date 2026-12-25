class_name CarState
## Everything about a car that somebody could notice when they come back to it: dents, glass, dirt, what stands open, what is missing, the tarp,
## and what and who lies in it. Garage writes this down with every car it keeps.


static func read(v: Vehicle) -> Dictionary:
	var s := v.visual
	var out := {"dents": s.dents.duplicate(), "blows": s.blows.duplicate(true), "dirt": snappedf(float(s.body.get_instance_shader_parameter("dirt")), 0.001),
		"tilt": s.wheels.map(func(w: Node3D) -> float: return snappedf(w.rotation.z, 0.01))}
	var c := s.doors()
	var open := c.goal.keys().filter(func(q: String) -> bool: return c.goal[q] > 0.0)
	if not open.is_empty():
		out.open = open
	if v.has_meta("off"):
		out.off = (v.get_meta("off") as Array).duplicate()
	for q: String in ["uid", "mark", "done"]: # Danny's list knows it by this, the player wants it kept, and money went into it
		if v.get_meta(q, false):
			out[q] = v.get_meta(q)
	if Tarp.on(v):
		out.tarp = true
	var things := []
	for j: Variant in Junk.all:
		if is_instance_valid(j) and j.lies_in == v and j.goods == "" and j.id != "part" and Junk.KINDS.has(j.id):
			things.append({"id": j.id, "tag": j.tag, "worth": j.worth, "hot": j.hot, "where": j.lies_at, "tint": j.get_meta("tint", Color(0, 0, 0, 0))})
	if not things.is_empty():
		out.things = things
	var folk := []
	for n: Variant in Game.world.crowd.npcs:
		if is_instance_valid(n) and n.lies_in == v and n.has_meta("file"):
			folk.append([int(n.get_meta("file").id), n.lies_at, n.lies_no])
	if not folk.is_empty():
		out.folk = folk
	return out


## The car itself, right after it was put down.
static func apply(v: Vehicle, st: Dictionary) -> void:
	var s := v.visual
	for q: String in ["uid", "mark", "done"]:
		if st.has(q):
			v.set_meta(q, st[q])
	for i in mini(4, (st.get("dents", []) as Array).size()):
		s.dents[i] = st.dents[i]
		s.look("dent%d" % i, s.dents[i])
	s.blows = (st.get("blows", []) as Array).duplicate(true)
	if not s.blows.is_empty():
		s._show_blows()
	if st.get("dirt") != null:
		s.look("dirt", st.dirt)
	for i in mini(4, (st.get("tilt", []) as Array).size()):
		s.wheels[i].rotation.z = st.tilt[i]
	var c := s.doors()
	for q: Dictionary in s.data.get("parts", []):
		if q.name in st.get("open", []):
			if c.shell == null:
				c._take_apart()
			c.goal[q.name] = 1.0
			c.amount[q.name] = 1.0
			c._pose(q, 1.0)
	if not (st.get("off", []) as Array).is_empty():
		CrimeChop.bare(v, st.off)
		v.locked = true


## What lies in it, once the city around it is there.
static func load_up(v: Vehicle, st: Dictionary) -> void:
	var h := Game.world.player.haul
	for e: Dictionary in st.get("things", []):
		var j := Junk.make(e.id, v.global_position + Vector3.UP, 0.0, e.tag, e.tint)
		j.hot = e.hot
		j.worth = int(e.worth)
		j.set_meta("tint", e.tint)
		var at := {"node": v, "where": e.where}
		var room := h._room(at, j)
		if not room.is_empty():
			h._put_in(at, room, j)


static func cover(v: Vehicle) -> void:
	if Tarp.on(v):
		return
	var t := Tarp.new()
	t.name = "tarp"
	t.v = v
	v.add_child(t)


## How much of its price a car still brings with pieces missing.
static func left(off: int) -> float:
	return clampf(1.0 - off * 0.04, 0.08, 1.0)
