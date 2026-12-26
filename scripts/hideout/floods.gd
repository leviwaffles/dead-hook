class_name Floods extends Node3D
## Four big lamps along the edge of the roof, over the yard and the walk-in door. One switch by the roof door and one downstairs. An officer who comes
## through the light in a raid sees nothing for a few seconds, once each. Left on, they also tell the whole street that somebody is in.
const PLACES := [13.0, 19.0, 25.0, 31.0]   # u along the edge
const HIGH := 1.42                         # over the roof
const AIM := Vector3(0.0, -9.5, -9.0)
const WIDE := 54.0
const REACH := 34.0
const BLIND := 5.0
const FIX := 45                            # dollars for a new bulb and glass
const LOUD := 1.0 / 2400.0                 # what an hour of light does to the neighbours' patience, a second
const SWITCH := [Vector3(16.35, 9.50, 4.13), Vector3(25.72, 1.42, -3.66)] # by the roof door, by the door to the yard
static var me: Floods
var h: Hideout
var set_: RoofSet
var lamps: Array[SpotLight3D] = []
var faces: Array[MeshInstance3D] = []
var bodies: Array[StaticBody3D] = []
var levers: Array[Node3D] = []
var hot := 0.0                             # 0 to 1, they need a moment
var was := false
var beat := 0.0
var blind := {}                            # officer -> seconds left
var hum: AudioStreamPlayer3D
var cold: Material
var bright: Material


static func built() -> bool:
	return is_instance_valid(me)


static func book() -> Dictionary:
	var d := Hideout.data()
	if not d.has("floods"):
		d["floods"] = {"on": false, "broken": [0, 0, 0, 0]}
	return d["floods"]


static func is_on() -> bool:
	return built() and book().on


func _init(house: Hideout) -> void:
	h = house
	me = self


func _exit_tree() -> void:
	for n: Variant in blind:
		_see(n)
	if me == self:
		me = null


static func spot(i: int) -> Vector3:
	return RoofSet.at(PLACES[i], -0.02, HIGH)


func _ready() -> void:
	set_ = RoofSet.new(h.w)
	add_child(set_)
	set_.global_transform = h.w.global_transform
	was = book().on
	hot = 1.0 if was else 0.0
	cold = Mat.surf("concrete", 2.5, Color(0.20, 0.21, 0.22), {"even": 0.9, "rough_mul": 0.3, "desat": 1.0})
	bright = Mat.emissive(Color(0.94, 0.97, 1.0), 26.0)
	var s := set_
	s.open("floods")
	var st := Furnish.iron(Color(0.13, 0.14, 0.14))
	for i in 4:
		var u: float = PLACES[i]
		for x: float in [-0.30, 0.30]: # up from the parapet
			s.rod(st, Vector3(u + x, 0.12, 0.93), Vector3(u + x, 0.12, HIGH), 0.022)
		s.rod(st, Vector3(u - 0.30, 0.12, HIGH), Vector3(u + 0.30, 0.12, HIGH), 0.022)
		s.rod(Mat.surf("leather", 2.0, Color(0.05, 0.05, 0.05)), Vector3(u + 0.1, 0.16, HIGH), Vector3(u + 0.1, 0.42, 0.03), 0.010)
	s.rod(Mat.surf("leather", 2.0, Color(0.05, 0.05, 0.05)), Vector3(PLACES[0] + 0.1, 0.42, 0.03), Vector3(PLACES[3] + 0.1, 0.42, 0.03), 0.014)
	s.done()
	for i in 4:
		_lamp(i, st)
	for q: Vector3 in SWITCH:
		_switch(q, st)
	hum = AudioStreamPlayer3D.new()
	hum.stream = Sfx.stream("hum") if ResourceLoader.exists("res://assets/audio/hum.wav") else null
	add_child(hum)
	_show()


func _lamp(i: int, st: Material) -> void:
	var b := StaticBody3D.new()
	b.collision_layer = 1
	b.collision_mask = 0
	b.set_meta("flood", i)
	add_child(b)
	b.global_position = spot(i)
	b.look_at(spot(i) + AIM, Vector3.UP)
	var cs := CollisionShape3D.new()
	var bx := BoxShape3D.new()
	bx.size = Vector3(0.62, 0.50, 0.34)
	cs.shape = bx
	b.add_child(cs)
	var k := Kit.new()
	k.rbox(st, Vector3(-0.31, -0.25, -0.10), Vector3(0.62, 0.50, 0.26), 0.03)
	for x: float in [-0.31, 0.27]:
		k.box(st, Vector3(x, -0.25, -0.17), Vector3(0.04, 0.50, 0.08))
	for y: float in [-0.25, 0.21]:
		k.box(st, Vector3(-0.31, y, -0.17), Vector3(0.62, 0.04, 0.08))
	for x: float in [-0.13, 0.0, 0.13]: # a guard in front of the glass, for all the good it does
		k.tube(st, PackedVector3Array([Vector3(x, -0.23, -0.17), Vector3(x, 0.23, -0.17)]), 0.006, 4)
	for j in 5: # fins behind
		k.box(st, Vector3(-0.24, -0.18 + j * 0.08, 0.16), Vector3(0.48, 0.02, 0.07))
	k.commit(b, "body", false, 0.0)
	var g := MeshInstance3D.new()
	var m := BoxMesh.new()
	m.size = Vector3(0.54, 0.42, 0.01)
	g.mesh = m
	g.position = Vector3(0, 0, -0.115)
	g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	b.add_child(g)
	faces.append(g)
	bodies.append(b)
	var l := SpotLight3D.new()
	l.light_color = Color(0.94, 0.97, 1.0)
	l.spot_range = REACH
	l.spot_angle = WIDE
	l.spot_angle_attenuation = 0.7
	l.spot_attenuation = 0.9
	l.light_volumetric_fog_energy = 0.45
	l.shadow_enabled = false
	l.position = Vector3(0, 0, -0.2)
	l.distance_fade_enabled = true
	l.distance_fade_begin = 120.0
	l.distance_fade_length = 30.0
	b.add_child(l)
	lamps.append(l)


## A box on the wall with a handle that goes up and down.
func _switch(at: Vector3, st: Material) -> void:
	var n := Node3D.new()
	add_child(n)
	n.global_position = at
	n.rotation.y = 0.0
	var k := Kit.new()
	k.rbox(st, Vector3(-0.09, -0.14, -0.02), Vector3(0.18, 0.28, 0.08), 0.012)
	k.tube(st, PackedVector3Array([Vector3(0, 0.14, 0.01), Vector3(0, 0.9, 0.01)]), 0.012, 6)
	k.commit(n, "box", false, 0.0)
	var v := Node3D.new()
	n.add_child(v)
	k = Kit.new()
	k.tube(Mat.surf("paintedMetal", 2.0, Color(0.55, 0.07, 0.04)), PackedVector3Array([Vector3(0, 0, 0.05), Vector3(0, 0, 0.17)]), 0.022, 10, Color.WHITE, -1.0, true)
	k.commit(v, "handle", false, 0.0)
	v.position.z = 0.0
	levers.append(v)


# ---------------------------------------------------------------- on and off

static func turn(on: bool) -> void:
	if book().on == on:
		return
	book().on = on
	Save.keep()


func run(p: Player) -> bool:
	if not p.can_act() or p.action != "" or p.haul.who:
		return false
	for q: Vector3 in SWITCH:
		var to := q - p.global_position
		if absf(to.y - 1.4) > 0.8:
			continue
		to.y = 0.0
		if to.length() < 1.25 and to.normalized().dot(p.forward()) > 0.6:
			p.prompt = "Floodlights off" if book().on else "Floodlights on"
			p.prompt_action = "interact"
			if Input.is_action_just_pressed("interact"):
				turn(not book().on)
			return true
	return false


func _show() -> void:
	var b := book()
	for i in 4:
		var ok: bool = int(b.broken[i]) == 0
		faces[i].material_override = bright if ok and hot > 0.05 else cold
		faces[i].visible = ok
		lamps[i].visible = ok and hot > 0.01
		lamps[i].light_energy = 15.0 * hot
	for v in levers:
		v.rotation.x = -0.55 if b.on else 0.55


func _process(dt: float) -> void:
	var on: bool = book().on
	if on != was:
		was = on
		for q: Vector3 in SWITCH + [spot(1)]:
			Sfx.at("clank", q, -6.0, 1.1 if on else 0.8, 6.0)
	var goal := 1.0 if on else 0.0
	if hot != goal:
		hot = move_toward(hot, goal, dt * (2.2 if on else 5.0))
		_show()


# ---------------------------------------------------------------- broken and mended

## A bullet, or something that was thrown.
static func smash(i: int) -> void:
	if not built() or int(book().broken[i]) != 0:
		return
	book().broken[i] = 1
	Sfx.at(Sfx.rand("glass", 2), spot(i), 0.0, 0.9, 10.0)
	Arms.puff(spot(i) + AIM.normalized() * 0.3, AIM.normalized(), 2.0)
	me._show()
	Save.keep()


static func struck(at: Vector3) -> void:
	if built() and at.y > Warehouse.ROOF:
		for i in 4:
			if at.distance_to(spot(i)) < 0.62:
				smash(i)


static func mend() -> void:
	var i := (book().broken as Array).find(1)
	if i < 0 or Save.cash < FIX:
		return
	Save.earn(-FIX, "Floodlight")
	book().broken[i] = 0
	Save.keep()
	me._show()


static func row() -> Array:
	if not built():
		return []
	var n := (book().broken as Array).count(1)
	if n == 0:
		return []
	return ["Floodlights, %d of 4 broken: a new bulb and glass for one. $%d" % [n, FIX], (func() -> void: mend(); Hideout.me.fix_page()) if Save.cash >= FIX else null]


# ---------------------------------------------------------------- what the light does

static func in_light(p: Vector3) -> bool:
	if not is_on() or me.hot < 0.6 or p.z > -3.9 or p.y > 4.0:
		return false
	for i in 4:
		if int(book().broken[i]) == 0:
			var to := p + Vector3.UP - spot(i)
			if to.length() < REACH * 0.8 and to.angle_to(AIM) < deg_to_rad(WIDE - 6.0):
				return true
	return false


## An officer who can't see just now.
static func holds(n: Npc) -> bool:
	return built() and me.blind.has(n)


func _physics_process(dt: float) -> void:
	if not is_instance_valid(Game.world):
		return
	for n: Variant in blind.keys():
		if not is_instance_valid(n) or n.state == Npc.S.DOWN or n.ghost:
			_see(n)
			continue
		blind[n] -= dt
		if blind[n] <= 0.0:
			_see(n)
			continue
		n.velocity = Vector3.ZERO
		n.human.play("idle")
		var s := sin(blind[n] * 5.0) * 0.03
		n.human.arm("L", Vector3(-0.06 + s, 1.66, -0.30), 1.0, {"fist": 0.1})
		n.human.pose.lean = Vector3(-0.10, 0.0, s)
	beat -= dt
	if beat > 0.0:
		return
	beat = 0.2
	var pp := Game.player_pos()
	var gap := pp.distance_to(Vector3(20, 0, -14))
	visible = gap < 190.0 and pp.y > -4.0
	for i in 4: # real shadows only from the middle two, and only for somebody who can see them
		lamps[i].shadow_enabled = i in [1, 2] and gap < 48.0 and Settings.quality > 0 and hot > 0.3
	if not book().on:
		return
	var raid: bool = h.guests.raid > 0.0
	if not raid and Homes.keeper() and h.m.roaming():
		Hideout.data().trouble = minf(0.98, float(Hideout.data().trouble) + 0.2 * LOUD)
	if not raid and Game.wanted == 0:
		return
	for n: Variant in Game.world.crowd.npcs:
		if is_instance_valid(n) and n.role == "cop" and not n.ghost and not n.tied and not n.held and not n.has_meta("dazzled") and n.state in [Npc.S.WAIT, Npc.S.PURSUE, Npc.S.FIGHT, Npc.S.WALK] and (raid or n.state != Npc.S.WAIT) and in_light(n.global_position):
			n.set_meta("dazzled", true)
			n.set_physics_process(false)
			blind[n] = BLIND + randf_range(-0.6, 0.8)


func _see(n: Variant) -> void:
	blind.erase(n)
	if is_instance_valid(n):
		n.set_physics_process(true)
		n.human.pose.lean = Vector3.ZERO
		n.human.arm("L", Vector3.ZERO, 0.0)
