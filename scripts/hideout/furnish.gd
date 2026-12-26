class_name Furnish extends Node3D
## Everything that stands in the new part of the garage and upstairs. Each thing is built by itself, so what has just been paid for is there at once.
const CHAIR := Vector2(4.2, 23.2)          # the one in the shakedown room
const CART := Vector2(-12.1, 19.3)         # in the far corner of the elevator
const SPARE := [Vector2(1.5, 21.5), Vector2(0.2, 21.5), Vector2(-1.1, 21.5), Vector2(-2.4, 21.5),
	Vector2(0.2, 18.9), Vector2(-1.1, 18.9), Vector2(-2.4, 18.9), Vector2(-3.7, 21.5), Vector2(-3.7, 18.9)] # chairs downstairs for whoever has no room, in two rows
var house: Warehouse
var sets := {}                             # name -> the node that holds it
var k: Kit
var root: Node3D
var body: StaticBody3D
var lamp: SpotLight3D                      # over the chair
var y := 0.0
var fast := false


func _init(w: Warehouse) -> void:
	house = w


# ---------------------------------------------------------------- pieces

func _open(name_: String, upper: bool) -> void:
	if sets.has(name_):
		var old: Node3D = sets[name_]
		old.name = "old"
		old.queue_free()
		for c in old.find_children("*", "CollisionShape3D", true, false):
			c.disabled = true
	root = Node3D.new()
	root.name = name_
	root.set_meta("up", upper)
	add_child(root)
	sets[name_] = root
	k = Kit.new()
	k.listing = true
	y = Warehouse.HIGH if upper else Warehouse.LOW
	body = StaticBody3D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	root.add_child(body)


func _shut() -> void:
	k.apart(house.faces, root.name)
	k.commit(root, "set", false, 0.0)


func b(m: Material, u: float, v: float, w: float, d: float, y0: float, h: float, solid := false, r := 0.012) -> void:
	k.rbox(m, Warehouse.loc(u, v + d, y + y0), Vector3(w, h, d), minf(r, minf(w, minf(d, h)) * 0.45))
	if solid:
		block(u, v, w, d, y0, h)


func block(u: float, v: float, w: float, d: float, y0: float, h: float) -> void:
	var cs := CollisionShape3D.new()
	var s := BoxShape3D.new()
	s.size = Vector3(w, h, d)
	cs.shape = s
	cs.position = Warehouse.loc(u + w * 0.5, v + d * 0.5, y + y0 + h * 0.5)
	body.add_child(cs)


func rod(m: Material, a: Vector3, c: Vector3, r := 0.015, seg := 8) -> void:
	k.tube(m, PackedVector3Array([Warehouse.loc(a.x, a.y, y + a.z), Warehouse.loc(c.x, c.y, y + c.z)]), r, seg, Color.WHITE, -1.0, true)


func light(u: float, v: float, h: float, c: Color, e: float, far: float) -> OmniLight3D:
	var l := OmniLight3D.new()
	l.position = Warehouse.loc(u, v, y + h)
	l.light_color = c
	l.light_energy = e
	l.omni_range = far
	l.omni_attenuation = 1.2
	l.light_specular = 0.3
	l.light_volumetric_fog_energy = 0.3
	root.add_child(l)
	return l


func text(t: String, u: float, v: float, h: float, yaw: float, size_: float, c: Color, f := "Oswald") -> void:
	var l := Label3D.new()
	l.text = t
	l.font = Style.font(f)
	l.font_size = 64
	l.pixel_size = size_ / 64.0
	l.modulate = c
	l.shaded = true
	l.double_sided = false
	l.outline_size = 0
	l.transform = Transform3D(Basis(Vector3.UP, yaw), Warehouse.loc(u, v, y + h))
	root.add_child(l)


func model(id: String, u: float, v: float, h: float, yaw := 0.0, s := 1.0) -> void:
	var n: Node3D = load("res://assets/models/%s/%s.gltf" % [id, id]).instantiate()
	root.add_child(n)
	n.transform = Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3.ONE * s), Warehouse.loc(u, v, y + h))


static func wood(c := Color(0.36, 0.25, 0.16)) -> Material:
	return Mat.surf("wood", 1.3, c, {"expose": 0.0, "grime": 0.5})


static func cloth(c: Color) -> Material:
	return Mat.surf("denim", 1.2, c * 1.8, {"expose": 0.0, "grime": 0.25, "desat": 1.0})


static func iron(c := Color(0.20, 0.21, 0.22)) -> Material:
	return Mat.surf("concrete", 2.5, c * 1.25, {"expose": 0.0, "even": 0.85, "metal": 0.2, "normal_power": 0.06, "rough_mul": 0.6, "grime": 0.15, "desat": 1.0})


static func paper(c := Color(0.72, 0.68, 0.58)) -> Material:
	return Mat.surf("concrete", 1.5, c, {"expose": 0.0, "even": 0.7, "grime": 0.2, "normal_power": 0.15, "desat": 1.0})


func table(u: float, v: float, w: float, d: float, h: float, m: Material) -> void:
	b(m, u, v, w, d, h - 0.05, 0.05)
	for q: Vector2 in [Vector2(0.03, 0.03), Vector2(w - 0.09, 0.03), Vector2(0.03, d - 0.09), Vector2(w - 0.09, d - 0.09)]:
		b(m, u + q.x, v + q.y, 0.06, 0.06, 0.0, h - 0.05)
	block(u, v, w, d, 0.0, h)


## A chair whose seat is at c; whoever sits on it looks along (0, 1) turned by yaw.
func chair(c: Vector2, yaw: float, m: Material, solid := true) -> void:
	k.xf = Transform3D(Basis(Vector3.UP, yaw), Warehouse.loc(c.x, c.y, y))
	k.rbox(m, Vector3(-0.22, 0.42, -0.22), Vector3(0.44, 0.045, 0.44), 0.012)
	for x: float in [-0.21, 0.17]:
		k.rbox(m, Vector3(x, 0.0, -0.21), Vector3(0.04, 0.42, 0.04), 0.008)
		k.rbox(m, Vector3(x, 0.0, 0.18), Vector3(0.04, 0.94, 0.04), 0.008)
	for h: float in [0.62, 0.80]:
		k.rbox(m, Vector3(-0.18, h, 0.185), Vector3(0.36, 0.09, 0.025), 0.006)
	k.xf = Transform3D.IDENTITY
	if solid:
		block(c.x - 0.2, c.y - 0.2, 0.4, 0.4, 0.0, 0.5)


func bed(u: float, v: float, w: float, d: float, blanket: Color, frame := true) -> void:
	if frame:
		b(iron(), u, v, w, d, 0.18, 0.08)
		for q: Vector2 in [Vector2(0, 0), Vector2(w - 0.05, 0), Vector2(0, d - 0.05), Vector2(w - 0.05, d - 0.05)]:
			b(iron(), u + q.x, v + q.y, 0.05, 0.05, 0.0, 0.62 if q.y > 0.1 else 0.42)
	var h := 0.26 if frame else 0.0
	b(paper(Color(0.50, 0.48, 0.42)), u + 0.03, v + 0.03, w - 0.06, d - 0.06, h, 0.16, false, 0.05)
	b(cloth(blanket), u + 0.01, v + 0.02, w - 0.02, d * 0.66, h + 0.08, 0.11, false, 0.05)
	b(paper(Color(0.62, 0.60, 0.55)), u + 0.10, v + d - 0.46, w - 0.20, 0.36, h + 0.14, 0.10, false, 0.045)
	block(u, v, w, d, 0.0, h + 0.18)


## A couch or an easy chair. Its back is to the yard, or away from it when turned.
func sofa(u: float, v: float, w: float, c: Color, turned := false) -> void:
	var m := Mat.surf("leather", 0.9, c * 1.5, {"expose": 0.0, "grime": 0.2, "desat": 0.8})
	var d := 0.88
	b(m, u, v, w, d, 0.06, 0.24, false, 0.04)
	b(m, u, v + (d - 0.24 if turned else 0.0), w, 0.24, 0.10, 0.76, false, 0.09)
	for q: float in [u, u + w - 0.18]:
		b(m, q, v, 0.18, d, 0.06, 0.54, false, 0.07)
	var n := maxi(1, roundi((w - 0.36) / 0.75))
	var one := (w - 0.36) / n
	for i in n:
		b(m, u + 0.18 + i * one, v + (0.02 if turned else 0.22), one - 0.01, 0.64, 0.28, 0.17, false, 0.06)
	block(u, v, w, d, 0.0, 0.5)


static var photos := {}


static func photo(t: String) -> Material:
	if not photos.has(t):
		var m := StandardMaterial3D.new()
		m.albedo_texture = Mat.tex(t + "_c")
		m.albedo_color = Color(0.55, 0.52, 0.46)
		m.roughness = 0.8
		photos[t] = m
	return photos[t]


## A framed picture on a wall. way: 0 is seen from the back of the house, 1 from the yard side, 2 from the west, 3 from the east.
func pic(t: String, uv: Rect2, u: float, v: float, w: float, h0: float, h: float, way: int, frame := 0.05) -> void:
	var m := wood(Color(0.20, 0.13, 0.08))
	if way < 2:
		var out := 1.0 if way == 0 else -1.0
		b(m, u - frame, v if way == 0 else v - 0.03, w + frame * 2.0, 0.03, h0 - frame, h + frame * 2.0, false, 0.006)
		var x0 := u + w if way == 0 else u
		var x1 := u if way == 0 else u + w
		var z := v + out * 0.032
		k.quad(photo(t), Warehouse.loc(x0, z, y + h0), Warehouse.loc(x1, z, y + h0), Warehouse.loc(x1, z, y + h0 + h), Warehouse.loc(x0, z, y + h0 + h), Color.WHITE, uv)
	else:
		var out := 1.0 if way == 2 else -1.0
		b(m, u if way == 2 else u - 0.03, v - frame, 0.03, w + frame * 2.0, h0 - frame, h + frame * 2.0, false, 0.006)
		var z0 := v if way == 2 else v + w
		var z1 := v + w if way == 2 else v
		var x := u + out * 0.032
		k.quad(photo(t), Warehouse.loc(x, z0, y + h0), Warehouse.loc(x, z1, y + h0), Warehouse.loc(x, z1, y + h0 + h), Warehouse.loc(x, z0, y + h0 + h), Color.WHITE, uv)


## A lamp on a stand, for a corner somebody sits in.
func stand_lamp(u: float, v: float, e := 2.2) -> void:
	k.lathe(iron(Color(0.10, 0.09, 0.08)), Warehouse.loc(u, v, y), PackedVector2Array([Vector2(0.15, 0.0), Vector2(0.14, 0.025), Vector2(0.0, 0.04)]), 16)
	rod(iron(Color(0.10, 0.09, 0.08)), Vector3(u, v, 0.0), Vector3(u, v, 1.42), 0.014)
	k.lathe(Mat.emissive(Color(0.95, 0.62, 0.32), 1.3), Warehouse.loc(u, v, y + 1.32), PackedVector2Array([Vector2(0.21, 0.0), Vector2(0.13, 0.27)]), 18)
	light(u, v, 1.45, Color(1.0, 0.72, 0.42), e, 4.2)


func bulb(u: float, v: float, top_: float, e: float, far := 6.5, c := Color(1.0, 0.72, 0.42)) -> void:
	rod(iron(Color(0.03, 0.03, 0.03)), Vector3(u, v, top_), Vector3(u, v, top_ - 0.75), 0.008, 5)
	k.lathe(Mat.emissive(c, 9.0), Warehouse.loc(u, v, y + top_ - 0.88), PackedVector2Array([Vector2(0.0, 0.0), Vector2(0.032, 0.02), Vector2(0.038, 0.05), Vector2(0.018, 0.10), Vector2(0.0, 0.13)]), 10)
	light(u, v, top_ - 1.05, c, e, far)


func shade(u: float, v: float, top_: float, e: float, far: float, c := Color(1.0, 0.80, 0.55)) -> void:
	rod(iron(Color(0.03, 0.03, 0.03)), Vector3(u, v, top_), Vector3(u, v, top_ - 0.55), 0.010, 5)
	k.lathe(iron(Color(0.07, 0.13, 0.11)), Warehouse.loc(u, v, y + top_ - 0.80), PackedVector2Array([Vector2(0.26, 0.0), Vector2(0.25, 0.03), Vector2(0.10, 0.18), Vector2(0.04, 0.26), Vector2(0.0, 0.27)]), 18)
	k.cbox(Mat.emissive(c, 7.0), Warehouse.loc(u, v, y + top_ - 0.79), Vector3(0.13, 0.03, 0.13))
	light(u, v, top_ - 1.0, c, e, far)


# ---------------------------------------------------------------- putting it all up

func all() -> void:
	for n: String in ["lights", "ground", "shelves", "office", "computer", "cup", "wall", "phone", "count", "kitchen", "bedroom", "lounge", "armory", "shake", "cells", "heat", "sign", "locks", "board", "cart", "corners", "extras"]:
		put(n)


func put(n: String) -> void:
	call("_" + n)
	_shut()


func lv(what: String) -> int:
	return Hideout.fixed(what)


func _lights() -> void:
	var n := lv("lights")
	_open("lights", true)
	var tube := Mat.emissive(Color(1.0, 0.86, 0.66), 5.5)
	# upstairs: the front, the office, the hall behind it, the rooms, Nick's stair
	var e := 7.0 + n * 0.9
	var warm := Color(1.0, 0.84, 0.62)
	for q: Vector3 in [Vector3(3.4, 2.5, 1.0), Vector3(9.8, 2.5, 1.0), Vector3(16.6, 2.5, 1.0), Vector3(4.6, 7.9, 0.85), Vector3(4.6, 11.8, 0.8), Vector3(11.4, 11.8, 0.85), Vector3(24.0, 10.4, 0.9)]:
		shade(q.x, q.y, 3.4, e * q.z, 7.5, warm)
	for u: float in [1.3, 8.0, 14.6, 21.2, 26.8]:
		shade(u, 19.1, 3.4, e * 0.72, 6.5, Color(1.0, 0.88, 0.70))
	shade(26.8, 14.6, 3.4, e * 0.4, 4.5, warm)
	shade(1.2, 14.8, 3.4, e * 0.5, 5.0, warm)
	if n > 1: # small warm lamps where people sit
		stand_lamp(7.75, 0.75, 1.6)
		stand_lamp(4.85, 13.1, 1.6)
	bulb(-3.6, 19.0, 2.5, 1.3, 6.0)
	bulb(-10.0, 18.4, 2.95, 1.6, 6.0)
	_shut()
	# downstairs
	_open("lights_low", false)
	light(-8.0, 18.4, 3.0, Color(1.0, 0.80, 0.55), 4.2, 7.0) # in front of the elevator
	light(-1.6, 20.0, 2.7, Color(1.0, 0.80, 0.55), 3.6, 5.6) # over the chairs of those who wait
	if n == 0:
		bulb(-4.6, 7.6, 3.86, 4.2, 12.0)
		bulb(-5.4, 15.0, 3.86, 3.2, 10.0)
		bulb(-0.4, 14.2, 3.86, 2.2, 7.0)
		return
	for q: Vector2 in ([Vector2(-4.0, 3.0), Vector2(-4.6, 9.4), Vector2(-5.2, 14.2), Vector2(-0.6, 14.2)] if n < 3 else [Vector2(-4.0, 3.0), Vector2(-4.6, 9.4), Vector2(-5.2, 14.2), Vector2(-0.6, 14.2), Vector2(-9.6, 6.4), Vector2(-9.6, 17.0)]):
		b(iron(Color(0.4, 0.4, 0.4)), q.x - 0.75, q.y - 0.09, 1.5, 0.18, 3.79, 0.06)
		k.cbox(tube, Warehouse.loc(q.x, q.y, y + 3.77), Vector3(1.4, 0.04, 0.05))
		light(q.x, q.y, 3.2, Color(1.0, 0.87, 0.68), 3.4 + 0.5 * n, 9.0)


func _ground() -> void:
	_open("ground", false)
	# a few chairs along the back wall for whoever has to wait
	for q: Vector2 in SPARE:
		chair(q, PI, wood(Color(0.30, 0.20, 0.13)), false)
	# a workbench against the stair box, and what collects round one
	var wd := wood()
	b(wd, -0.62, 6.8, 0.75, 3.0, 0.84, 0.07)
	for v: float in [6.85, 9.68]:
		b(iron(), -0.57, v, 0.66, 0.08, 0.0, 0.84)
	block(-0.62, 6.8, 0.75, 3.0, 0.0, 0.92)
	b(iron(Color(0.45, 0.08, 0.05)), -0.37, 7.0, 0.42, 0.62, 0.91, 0.24, false, 0.02)
	b(iron(), -0.52, 9.1, 0.16, 0.30, 0.91, 0.18, false, 0.03)
	b(Mat.surf("wood", 1.2, Color(0.30, 0.22, 0.15), {"expose": 0.0}), 0.13, 6.8, 0.03, 3.0, 1.25, 0.95)
	for i in 7:
		rod(Props.steel(), Vector3(0.10, 7.1 + i * 0.36, 1.45), Vector3(0.10, 7.1 + i * 0.36, 1.85 + 0.05 * (i % 3)), 0.012 + 0.004 * (i % 2))
	for i in 3:
		model("old_tyre", -12.4, 21.5, 0.09 + i * 0.165)
	model("hand_truck", -5.6, 21.8, 0.0, PI)
	b(iron(Color(0.10, 0.16, 0.30)), -11.4, 21.3, 0.58, 0.58, 0.0, 0.88, true, 0.05)


func _shelves() -> void:
	_open("shelves", false)
	var st := iron(Color(0.24, 0.27, 0.30))
	for i in 2:
		var v := 12.7 + i * 3.2
		for h: float in [0.10, 0.95, 1.80]:
			b(st, 1.25, v, 0.9, 3.0, h, 0.05)
		for q: Vector2 in [Vector2(1.25, v), Vector2(2.1, v), Vector2(1.25, v + 2.95), Vector2(2.1, v + 2.95)]:
			b(st, q.x, q.y, 0.05, 0.05, 0.0, 2.35)
		block(1.25, v, 0.9, 3.0, 0.0, 0.14)
	text("FREIGHT ELEVATOR", -13.05, 18.4, 3.05, PI * 0.5, 0.34, Color(0.62, 0.58, 0.46))
	text("GOODS", 2.15, 15.8, 2.75, -PI * 0.5, 0.34, Color(0.62, 0.58, 0.46))


func _board() -> void:
	_open("board", true)
	var wd := wood(Color(0.26, 0.18, 0.12))
	b(wd, 2.15, 14.0, 0.04, 1.3, 0.95, 1.05)
	k.box(Mat.surf("plaster", 1.0, Color(0.05, 0.07, 0.06), {"expose": 0.0, "grime": 0.2}), Warehouse.loc(2.14, 15.25, y + 1.0), Vector3(0.02, 0.95, 1.2))
	text("ROOMS", 2.125, 14.65, 1.80, -PI * 0.5, 0.13, Color(0.86, 0.84, 0.76))
	var n := 0
	for i in 13:
		var g: Dictionary = Hideout.guest_in(i)
		text("%d  %s" % [i + 1, str(g.name).get_slice(" ", 0).to_upper() if not g.is_empty() else "-" if i < Hideout.rooms() else "x"], 2.125, 14.32 + 0.62 * (n / 7), 1.63 - 0.09 * (n % 7), -PI * 0.5, 0.075, Color(0.82, 0.80, 0.72, 0.9 if not g.is_empty() else 0.4), "BarlowCondBold")
		n += 1


## Nine old televisions on steel arms, high on the wall across from the door to the hall. What is on them is up to Cameras.
func _monitors() -> void:
	var shell := iron(Color(0.055, 0.06, 0.065))
	var rail := Props.steel(Color(0.30, 0.31, 0.33))
	for h: float in [1.38, 1.98, 2.58]:
		b(rail, 2.62, 4.945, 3.10, 0.05, h + 0.26, 0.06)
	for i in Cameras.VIEWS.size():
		var u := 2.70 + (2 - i % 3) * 1.02
		var h := 2.58 - (i / 3) * 0.60
		b(shell, u, 4.99, 0.94, 0.34, h, 0.58, false, 0.03)
		b(iron(Color(0.03, 0.032, 0.035)), u + 0.03, 5.32, 0.88, 0.02, h + 0.03, 0.52, false, 0.008)
		var pane := MeshInstance3D.new()
		var quad := QuadMesh.new()
		quad.size = Vector2(0.80, 0.47)
		pane.mesh = quad
		pane.material_override = Cameras.me.panes[i]
		pane.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		pane.position = Warehouse.loc(u + 0.47, 5.345, y + h + 0.29)
		pane.rotation.y = PI
		root.add_child(pane)
		k.lathe(Mat.emissive(Color(0.9, 0.12, 0.05), 2.5), Warehouse.loc(u + 0.89, 5.335, y + h + 0.045), PackedVector2Array([Vector2(0.008, 0.0), Vector2(0.0, 0.008)]), 8)
	light(4.2, 6.1, 1.9, Color(0.62, 0.78, 1.0), 0.55, 3.2)


func _office() -> void:
	_open("office", true)
	var n := lv("office")
	var wd := wood(Color(0.22, 0.12, 0.07) if n > 0 else Color(0.34, 0.26, 0.19))
	b(wd, 4.6, 6.8, 0.85, 1.9, 0.72, 0.06)
	b(wd, 4.65, 6.85, 0.75, 0.50, 0.0, 0.72)
	b(wd, 4.65, 8.15, 0.75, 0.50, 0.0, 0.72)
	block(4.6, 6.8, 0.85, 1.9, 0.0, 0.8)
	chair(Vector2(3.9, 7.7), -PI * 0.5, wood(Color(0.20, 0.13, 0.09)))
	# the safe
	b(iron(Color(0.09, 0.11, 0.12)), 2.25, 9.0, 0.75, 0.75, 0.0, 0.95, true, 0.03)
	k.lathe(Props.steel(), Warehouse.loc(2.62, 8.97, y + 0.55), PackedVector2Array([Vector2(0.06, 0.0), Vector2(0.06, 0.03), Vector2(0.0, 0.03)]), 14)
	b(Props.steel(), 2.80, 8.955, 0.035, 0.04, 0.46, 0.20)
	b(iron(Color(0.05, 0.06, 0.07)), 2.32, 8.985, 0.61, 0.02, 0.10, 0.76)
	_monitors()
	# newspapers on the desk
	b(paper(), 4.75, 6.88, 0.38, 0.52, 0.78, 0.012 + 0.006 * mini(10, Hideout.data().papers.size()))
	pic("citymap", Rect2(0.0, 0.0, 0.5, 0.5), 2.16, 6.75, 1.65, 1.35, 1.0, 2)
	if true:
		b(iron(Color(0.13, 0.24, 0.17)), 4.80, 8.29, 0.16, 0.26, 0.78, 0.02)
		k.lathe(Mat.emissive(Color(0.30, 0.85, 0.45), 1.6), Warehouse.loc(4.9, 8.42, y + 1.05), PackedVector2Array([Vector2(0.14, 0.0), Vector2(0.10, 0.08), Vector2(0.0, 0.10)]), 14)
		rod(Props.steel(Color(0.6, 0.45, 0.2)), Vector3(4.9, 8.42, 0.80), Vector3(4.9, 8.42, 1.10), 0.012)
		light(5.0, 8.34, 1.25, Color(1.0, 0.80, 0.48), 1.8, 4.2)
		b(iron(Color(0.22, 0.26, 0.24)), 2.17, 5.02, 0.5, 1.3, 0.0, 1.32, true)
		for i in 3:
			b(Props.steel(), 2.67, 5.15 + i * 0.42, 0.02, 0.18, 1.08, 0.03)
	if n > 0:
		b(cloth(Color(0.20, 0.05, 0.05)), 3.1, 6.1, 3.2, 3.2, 0.0, 0.012)
		b(cloth(Color(0.30, 0.22, 0.12)), 3.2, 6.2, 3.0, 3.0, 0.0, 0.014)
		b(cloth(Color(0.20, 0.05, 0.05)), 3.3, 6.3, 2.8, 2.8, 0.0, 0.016)
	if n > 1:
		sofa(4.6, 5.0, 1.0, Color(0.16, 0.08, 0.05))
		b(wood(Color(0.24, 0.14, 0.08)), 3.0, 9.54, 1.7, 0.3, 1.45, 0.04)
		for i in 9:
			b(cloth([Color(0.30, 0.08, 0.06), Color(0.08, 0.14, 0.22), Color(0.12, 0.20, 0.10), Color(0.35, 0.28, 0.12)][i % 4]), 3.1 + i * 0.12, 9.58, 0.09, 0.2, 1.49, 0.24 + 0.03 * (i % 3))


## On the desk, turned to the chair: a flat screen with the car finder on it, a low keyboard and a mouse.
func _computer() -> void:
	_open("computer", true)
	if lv("computer") == 0:
		return
	var shell := iron(Color(0.022, 0.023, 0.026))
	var alu := StandardMaterial3D.new() # plain, so the desk does not show in it
	alu.albedo_color = Color(0.050, 0.052, 0.057)
	alu.metallic = 0.15
	alu.roughness = 0.55
	var keys := paper(Color(0.10, 0.105, 0.115))
	b(alu, 4.92, 7.64, 0.20, 0.22, 0.780, 0.008) # a slim foot and neck
	b(alu, 5.03, 7.72, 0.018, 0.06, 0.785, 0.20)
	b(shell, 4.985, 7.44, 0.022, 0.62, 0.895, 0.365) # a flat, wide screen with hardly any edge
	b(shell, 5.005, 7.56, 0.030, 0.38, 0.96, 0.20)
	b(alu, 4.66, 7.52, 0.125, 0.36, 0.780, 0.009) # low keyboard
	for i in 5:
		for n in 12:
			b(keys, 4.667 + i * 0.0225, 7.528 + n * 0.0285, 0.0195, 0.0255, 0.789, 0.004)
	b(shell, 4.68, 7.42, 0.095, 0.055, 0.780, 0.022) # mouse
	# the page it is on: a dark map with the streets, four pins, and the list beside it
	var lit := func(c: Color, e: float) -> Material: return Mat.emissive(c, e)
	b(lit.call(Color(0.035, 0.050, 0.075), 0.5), 4.9835, 7.448, 0.002, 0.604, 0.903, 0.349)
	b(lit.call(Color(0.06, 0.09, 0.14), 0.7), 4.9825, 7.448, 0.002, 0.604, 1.217, 0.035)
	b(lit.call(Color(0.05, 0.075, 0.11), 0.6), 4.9825, 7.458, 0.002, 0.345, 0.915, 0.292)
	for i in 4:
		b(lit.call(Color(0.20, 0.27, 0.36), 0.7), 4.9815, 7.458, 0.002, 0.345, 0.965 + i * 0.066, 0.005 if i != 2 else 0.010)
	for i in 5:
		b(lit.call(Color(0.20, 0.27, 0.36), 0.7), 4.9815, 7.506 + i * 0.064, 0.002, 0.005 if i != 1 else 0.010, 0.915, 0.292)
	var mint := Color(0.36, 0.86, 0.62)
	for q: Vector2 in [Vector2(7.535, 1.09), Vector2(7.64, 1.155), Vector2(7.715, 0.985), Vector2(7.76, 1.06)]:
		b(lit.call(mint, 1.6), 4.9805, q.x, 0.002, 0.014, q.y, 0.014)
	for i in 4:
		b(lit.call(Color(0.075, 0.115, 0.17) if i else Color(0.10, 0.30, 0.22), 0.7), 4.9820, 7.815, 0.002, 0.225, 1.143 - i * 0.070, 0.058)
	for q: Array in [["CAR FINDER", 7.75, 1.234, 0.022, Color(0.85, 0.92, 1.0)], ["COUPE  240 m", 7.927, 1.172, 0.021, mint], ["SEDAN  410 m", 7.927, 1.102, 0.021, Color(0.75, 0.82, 0.90)], ["VAN  620 m", 7.927, 1.032, 0.021, Color(0.75, 0.82, 0.90)], ["WAGON  880 m", 7.927, 0.962, 0.021, Color(0.75, 0.82, 0.90)]]:
		text(q[0], 4.978, q[1], q[2], -PI * 0.5, q[3], q[4], "BarlowCondBold")
		var l := root.get_child(root.get_child_count() - 1) as Label3D
		l.shaded = false
		l.font_size = 26 # as big as it is seen, or the letters break up
		l.pixel_size = float(q[3]) / 26.0
		l.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	light(4.6, 7.75, 1.1, Color(0.62, 0.80, 1.0), 0.25, 1.6)


## The cup, on the corner of the desk, once somebody has won it. Whose it is stands on the foot.
func _cup() -> void:
	_open("cup", true)
	var d: Dictionary = Save.house.get("races", {})
	if str(d.get("cup", "")) == "":
		return
	var gold := StandardMaterial3D.new()
	gold.albedo_color = Color(0.78, 0.56, 0.20)
	gold.metallic = 0.9
	gold.roughness = 0.28
	var at := Warehouse.loc(4.90, 8.28, y + 0.78)
	k.lathe(wood(Color(0.10, 0.06, 0.04)), at, PackedVector2Array([Vector2(0.0, 0.0), Vector2(0.060, 0.0), Vector2(0.060, 0.045), Vector2(0.050, 0.052), Vector2(0.0, 0.052)]), 20)
	k.lathe(gold, at + Vector3(0, 0.052, 0), PackedVector2Array([Vector2(0.040, 0.0), Vector2(0.036, 0.010), Vector2(0.010, 0.026), Vector2(0.008, 0.060), Vector2(0.016, 0.070), Vector2(0.044, 0.092), Vector2(0.056, 0.130), Vector2(0.060, 0.175), Vector2(0.057, 0.176), Vector2(0.052, 0.130), Vector2(0.038, 0.096), Vector2(0.0, 0.086)]), 22)
	for s: float in [-1.0, 1.0]: # ears
		k.tube(gold, PackedVector3Array([at + Vector3(0, 0.205, s * 0.056), at + Vector3(0, 0.215, s * 0.085), at + Vector3(0, 0.185, s * 0.096), at + Vector3(0, 0.150, s * 0.078), at + Vector3(0, 0.143, s * 0.046)]), 0.0045, 7)
	text(str(d.cup), 4.835, 8.28, 0.803, -PI * 0.5, 0.020, Color(0.90, 0.74, 0.38), "BarlowCondBold")


func _wall() -> void:
	_open("wall", true)
	var cork := Mat.surf("concrete", 0.6, Color(0.50, 0.33, 0.18), {"expose": 0.0, "grime": 0.3, "desat": 1.0})
	b(wood(Color(0.24, 0.16, 0.10)), 0.33, 0.75, 0.05, 3.1, 0.85, 1.75)
	b(cork, 0.36, 0.82, 0.03, 2.96, 0.92, 1.61)
	# the same as in the menu: what is next on top, tips on the left, the map, work on the right
	var ink := Color(0.10, 0.09, 0.08)
	var l := Tips.entries()
	var now := Tips.next(l)
	b(paper(Color(0.80, 0.46, 0.16) if not now.is_empty() else Color(0.60, 0.56, 0.46)), 0.392, 0.90, 0.004, 2.80, 2.24, 0.23)
	_line("NEXT:  %s" % str(now.title).to_upper() if not now.is_empty() else "NOTHING PLANNED", 0.96, 2.385, 0.095, ink, 1.75, "BarlowCondBold")
	if not now.is_empty() and now.place != "":
		_line(now.place, 0.96, 2.290, 0.066, ink, 2.6)
	b(paper(), 0.392, 1.88, 0.004, 0.84, 1.10, 0.84)
	k.quad(photo("citymap"), Warehouse.loc(0.398, 1.90, y + 1.12), Warehouse.loc(0.398, 2.70, y + 1.12), Warehouse.loc(0.398, 2.70, y + 1.92), Warehouse.loc(0.398, 1.90, y + 1.92))
	for side in 2:
		var v := 0.90 if side == 0 else 2.80
		b(wood(Color(0.12, 0.10, 0.08)), 0.392, v, 0.006, 0.90, 2.03, 0.13)
		_line("TIPS" if side == 0 else "WORK", v + 0.04, 2.095, 0.095, Color(0.62, 0.59, 0.50), 0.8, "BarlowCondBold")
		var rows: Array = l[side].rows
		if rows.is_empty():
			_line("nothing yet" if side == 0 else "nothing tonight", v + 0.04, 1.93, 0.06, Color(0.62, 0.58, 0.48), 0.8)
		var most := 6
		for i in mini(most, rows.size()):
			var e: Dictionary = rows[i]
			var h := 1.84 - i * 0.175
			b(paper(Color(0.80, 0.46, 0.16) if e.id == now.get("id", "") else Color(0.74, 0.70, 0.58)), 0.392, v, 0.004, 0.90, h, 0.155)
			b(paper(Color(e.tint) * 0.75), 0.394, v, 0.006, 0.035, h, 0.155)
			if i == most - 1 and rows.size() > most:
				_line("and %d more" % (rows.size() - i), v + 0.06, h + 0.078, 0.06, ink, 0.8)
				break
			_line(e.title, v + 0.06, h + 0.108, 0.070, ink, 0.82, "BarlowCondBold")
			_line(e.right, v + 0.06, h + 0.040, 0.060, ink, 0.82)
	root.set_meta("n", Tips.mark(l))


## One line of writing on the planning wall, from v to the right, made smaller when it would run over.
func _line(t: String, v: float, h: float, size_: float, c: Color, wide: float, f := "BarlowCond") -> void:
	var l := Label3D.new()
	l.text = t
	l.font = Style.font(f)
	l.font_size = 64
	var long := l.font.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, 64).x
	l.pixel_size = minf(size_ / 64.0, wide / maxf(1.0, long))
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	l.modulate = c
	l.shaded = true
	l.double_sided = false
	l.outline_size = 0
	l.transform = Transform3D(Basis(Vector3.UP, PI * 0.5), Warehouse.loc(0.404, v, y + h))
	l.visibility_range_end = 14.0
	root.add_child(l)


func _phone() -> void:
	_open("phone", true)
	table(8.6, 0.42, 1.5, 0.6, 0.76, wood())
	b(iron(Color(0.03, 0.03, 0.035)), 8.75, 0.55, 0.22, 0.24, 0.76, 0.09, false, 0.02)
	b(iron(Color(0.03, 0.03, 0.035)), 8.72, 0.52, 0.28, 0.07, 0.86, 0.05, false, 0.02)
	if Garage.level("scanner") > 0:
		b(iron(Color(0.12, 0.13, 0.13)), 9.45, 0.52, 0.46, 0.28, 0.76, 0.17, false, 0.012)
		for i in 6:
			k.cbox(Mat.emissive(Color(1.0, 0.15, 0.08) if i != 2 else Color(0.25, 1.0, 0.35), 3.0), Warehouse.loc(9.52 + i * 0.06, 0.805, y + 0.89), Vector3(0.018, 0.012, 0.008))
		rod(Props.steel(), Vector3(9.86, 0.58, 0.93), Vector3(9.95, 0.50, 1.40), 0.004, 5)
	b(paper(), 9.05, 0.60, 0.2, 0.28, 0.76, 0.01)


func _count() -> void:
	_open("count", true)
	table(12.2, 0.42, 1.9, 1.0, 0.76, iron(Color(0.20, 0.23, 0.21)))
	b(iron(Color(0.10, 0.10, 0.11)), 13.7, 0.97, 0.32, 0.34, 0.76, 0.20, false, 0.02)
	var green := paper(Color(0.30, 0.44, 0.28))
	var band := paper(Color(0.70, 0.66, 0.52))
	var n := clampi(int((Save.cash + int(Hideout.data().safe)) / 250.0), 0, 96)
	root.set_meta("n", n)
	for i in n: # bundles, eight to a layer
		var lay := i / 24
		var u := 12.28 + (i % 8) * 0.17
		var v := 0.50 + ((i / 8) % 3) * 0.20
		b(green, u + 0.01 * (i % 3), v, 0.15, 0.17 if (i * 7) % 5 else 0.16, 0.762 + lay * 0.045, 0.040, false, 0.004)
		b(band, u + 0.05 + 0.01 * (i % 3), v - 0.001, 0.04, 0.172, 0.762 + lay * 0.045, 0.0405, false, 0.004)


func _kitchen() -> void:
	_open("kitchen", true)
	var n := lv("kitchen")
	var front := iron(Color(0.62, 0.58, 0.46) if n == 0 else Color(0.40, 0.56, 0.50))
	b(front, 14.8, 4.35, 0.8, 0.62, 0.0, 0.88, true)
	b(Props.steel(), 14.8, 4.35, 0.8, 0.62, 0.88, 0.03)
	for q: Vector2 in [Vector2(15.0, 4.55), Vector2(15.4, 4.55), Vector2(15.0, 4.80), Vector2(15.4, 4.80)]:
		k.lathe(iron(Color(0.03, 0.03, 0.03)), Warehouse.loc(q.x, q.y, y + 0.91), PackedVector2Array([Vector2(0.08, 0.0), Vector2(0.08, 0.02), Vector2(0.0, 0.02)]), 12)
	k.lathe(Props.steel(), Warehouse.loc(15.0, 4.55, y + 0.93), PackedVector2Array([Vector2(0.09, 0.0), Vector2(0.10, 0.14), Vector2(0.095, 0.14), Vector2(0.085, 0.02), Vector2(0.0, 0.02)]), 16)
	b(front, 15.65, 4.35, 0.62, 0.62, 0.0, 1.45 if n == 0 else 1.75, true, 0.04) # the refrigerator
	b(Props.steel(), 15.72, 4.33, 0.03, 0.03, 0.85, 0.35)
	if n == 0:
		b(front, 16.35, 4.35, 1.2, 0.62, 0.0, 0.86, true)
		b(wood(Color(0.42, 0.30, 0.18)), 16.32, 4.32, 1.26, 0.66, 0.86, 0.04)
		b(Props.steel(), 16.7, 4.45, 0.5, 0.42, 0.88, 0.03)
		rod(Props.steel(), Vector3(16.95, 4.85, 0.90), Vector3(16.95, 4.70, 1.18), 0.012)
	if n > 0:
		b(front, 16.35, 4.35, 2.2, 0.62, 0.0, 0.86, true)
		b(wood(Color(0.42, 0.30, 0.18)), 16.32, 4.32, 2.26, 0.66, 0.86, 0.04)
		b(front, 16.35, 4.65, 2.2, 0.32, 1.45, 0.62)
		b(Props.steel(), 17.2, 4.45, 0.55, 0.42, 0.88, 0.03)
		rod(Props.steel(), Vector3(17.48, 4.85, 0.90), Vector3(17.48, 4.70, 1.18), 0.012)
	if n > 1:
		table(16.0, 2.0, 1.4, 0.85, 0.75, wood(Color(0.40, 0.28, 0.17)))
		for q: Array in [[Vector2(16.35, 1.75), PI], [Vector2(17.05, 3.1), 0.0]]:
			chair(q[0], q[1], wood(Color(0.40, 0.28, 0.17)))
	if lv("coffee") > 0:
		var u := 18.1 if n > 0 else 15.75
		var h := 0.90 if n > 0 else 1.45
		b(iron(Color(0.04, 0.04, 0.045)), u, 4.55, 0.24, 0.30, h, 0.34, false, 0.02)
		k.lathe(Mat.surf("leather", 1.0, Color(0.06, 0.03, 0.02), {"expose": 0.0}), Warehouse.loc(u + 0.12, 4.52, y + h + 0.03), PackedVector2Array([Vector2(0.06, 0.0), Vector2(0.075, 0.08), Vector2(0.05, 0.15)]), 14)
		k.cbox(Mat.emissive(Color(1.0, 0.2, 0.08), 4.0), Warehouse.loc(u + 0.20, 4.545, y + h + 0.27), Vector3(0.02, 0.02, 0.01))


func _bedroom() -> void:
	_open("bedroom", true)
	var n := lv("bedroom")
	bed(25.9, 3.9, 1.5 if n > 0 else 1.0, 2.1, Color(0.10, 0.13, 0.20) if n > 0 else Color(0.24, 0.28, 0.22))
	# the closet
	var wd := wood(Color(0.27, 0.18, 0.11))
	b(wd, 20.6, 0.45, 0.62, 1.7, 0.0, 2.05, true)
	for v: float in [0.50, 1.31]:
		b(wd, 21.22, v, 0.03, 0.78, 0.08, 1.88)
	b(Props.steel(), 21.25, 1.24, 0.02, 0.02, 0.95, 0.18)
	b(Props.steel(), 21.25, 1.35, 0.02, 0.02, 0.95, 0.18)
	shade(24.0, 2.5, 3.4, 6.5, 7.0, Color(1.0, 0.80, 0.56))
	pic("prints", Rect2(0.312, 0.44, 0.156, 0.31), 24.0, 6.26, 0.62, 1.25, 1.2, 1)
	if n > 0:
		table(25.2, 5.3, 0.5, 0.5, 0.52, wd)
		k.lathe(cloth(Color(0.56, 0.40, 0.22)), Warehouse.loc(25.45, 5.55, y + 0.78), PackedVector2Array([Vector2(0.15, 0.0), Vector2(0.10, 0.18)]), 14)
		light(25.45, 5.45, 1.0, Color(1.0, 0.66, 0.36), 1.4, 3.6)
		b(cloth(Color(0.10, 0.12, 0.16)), 23.2, 2.6, 2.4, 2.6, 0.0, 0.012)
	if n > 1:
		sofa(22.2, 5.35, 1.0, Color(0.14, 0.18, 0.15), true)
		b(wd, 26.9, 0.5, 0.7, 1.4, 0.0, 0.72, true)
		model("boombox", 27.2, 1.2, 0.72, -PI * 0.5)


func _lounge() -> void:
	_open("lounge", true)
	var n := lv("lounge")
	b(cloth(Color(0.26, 0.10, 0.07) if n > 0 else Color(0.20, 0.17, 0.12)), 3.3, 0.9, 3.8, 2.6, 0.0, 0.012)
	if n > 0:
		b(cloth(Color(0.36, 0.27, 0.15)), 3.45, 1.05, 3.5, 2.3, 0.0, 0.014)
		b(cloth(Color(0.26, 0.10, 0.07)), 3.55, 1.15, 3.3, 2.1, 0.0, 0.016)
	sofa(3.9 if n > 0 else 4.1, 0.42, 2.6 if n > 0 else 2.0, Color(0.20, 0.09, 0.05) if n > 0 else Color(0.17, 0.20, 0.13))
	table(4.5, 1.75, 1.3, 0.6, 0.42, wood())
	b(paper(), 4.8, 1.95, 0.22, 0.28, 0.42, 0.012)
	if n > 1:
		b(wood(Color(0.20, 0.13, 0.08)), 4.2, 4.2, 1.7, 0.45, 0.0, 0.55, true)
		b(iron(Color(0.05, 0.05, 0.055)), 4.6, 4.22, 0.85, 0.42, 0.55, 0.62, false, 0.03)
		k.quad(Mat.emissive(Color(0.35, 0.48, 0.70), 1.7), Warehouse.loc(4.68, 4.215, y + 0.66), Warehouse.loc(5.36, 4.215, y + 0.66), Warehouse.loc(5.36, 4.215, y + 1.10), Warehouse.loc(4.68, 4.215, y + 1.10))
		light(5.0, 3.7, 0.95, Color(0.45, 0.58, 0.90), 1.0, 3.4)


## What the corners are for: somewhere to read, a bench by the stairs, a pool table in the hall, a place to train, something cold to drink.
func _corners() -> void:
	_open("corners", true)
	var wd := wood(Color(0.32, 0.20, 0.12))
	# by the last window of the front room
	b(cloth(Color(0.16, 0.22, 0.24)), 18.3, 0.6, 1.9, 1.9, 0.0, 0.012)
	sofa(18.6, 0.42, 1.0, Color(0.26, 0.13, 0.07))
	stand_lamp(20.0, 0.70)
	b(wd, 20.0, 1.45, 0.34, 1.5, 0.0, 1.05, true)
	for i in 14:
		b(cloth([Color(0.30, 0.08, 0.06), Color(0.08, 0.14, 0.22), Color(0.12, 0.20, 0.10), Color(0.35, 0.28, 0.12)][(i * 3 + i / 4) % 4]), 20.05, 1.55 + i * 0.075, 0.22, 0.06, 1.05, 0.20 + 0.025 * (i % 3), false, 0.004)
	pic("prints", Rect2(0.0, 0.44, 0.156, 0.19), 20.33, 1.85, 0.62, 1.55, 0.75, 3)
	# where the stairs come up: a bench and coats
	b(wd, 2.6, 12.90, 1.8, 0.40, 0.42, 0.05)
	for u: float in [2.7, 4.2]:
		b(wd, u, 12.94, 0.07, 0.32, 0.0, 0.42)
	block(2.6, 12.90, 1.8, 0.40, 0.0, 0.47)
	b(wd, 2.6, 13.35, 1.8, 0.03, 1.62, 0.12)
	for i in 5:
		rod(Props.steel(), Vector3(2.8 + i * 0.35, 13.35, 1.68), Vector3(2.8 + i * 0.35, 13.27, 1.70), 0.010, 5)
	for q: Array in [[2.70, Color(0.10, 0.11, 0.13)], [3.40, Color(0.24, 0.16, 0.08)]]:
		b(cloth(q[1]), q[0], 13.20, 0.34, 0.14, 0.80, 0.88, false, 0.06)
	# the pool table
	var c := Rect2(16.5, 11.05, 2.5, 1.4)
	b(wd, c.position.x, c.position.y, c.size.x, c.size.y, 0.62, 0.20, false, 0.03)
	b(cloth(Color(0.05, 0.22, 0.13)), c.position.x + 0.12, c.position.y + 0.12, c.size.x - 0.24, c.size.y - 0.24, 0.79, 0.034, false, 0.002)
	for q: Vector2 in [Vector2(0.10, 0.10), Vector2(c.size.x - 0.26, 0.10), Vector2(0.10, c.size.y - 0.26), Vector2(c.size.x - 0.26, c.size.y - 0.26)]:
		b(wd, c.position.x + q.x, c.position.y + q.y, 0.16, 0.16, 0.0, 0.62)
	for i in 6:
		k.lathe(iron(Color(0.01, 0.01, 0.01)), Warehouse.loc(c.position.x + 0.13 + (i % 3) * (c.size.x * 0.5 - 0.13), c.position.y + (0.13 if i < 3 else c.size.y - 0.13), y + 0.822), PackedVector2Array([Vector2(0.062, 0.0), Vector2(0.0, 0.004)]), 14)
	var balls := [Color(0.75, 0.55, 0.05), Color(0.05, 0.12, 0.50), Color(0.60, 0.04, 0.03), Color(0.02, 0.02, 0.02), Color(0.80, 0.78, 0.70), Color(0.03, 0.25, 0.10), Color(0.65, 0.22, 0.02)]
	for i in balls.size():
		var at_ := Vector2(c.position.x + 0.45 + fmod(i * 0.67, 1.6), c.position.y + 0.32 + fmod(i * 0.41, 0.78))
		k.lathe(Mat.surf("tiles", 0.5, balls[i], {"expose": 0.0, "normal_power": 0.0, "grime": 0.0}), Warehouse.loc(at_.x, at_.y, y + 0.824), PackedVector2Array([Vector2(0.0, 0.0), Vector2(0.022, 0.006), Vector2(0.030, 0.030), Vector2(0.022, 0.053), Vector2(0.0, 0.060)]), 10)
	rod(wood(Color(0.55, 0.38, 0.20)), Vector3(17.0, 11.2, 0.845), Vector3(18.35, 11.75, 0.845), 0.010, 6)
	block(c.position.x, c.position.y, c.size.x, c.size.y, 0.0, 0.84)
	for u: float in [17.0, 18.5]:
		rod(iron(Color(0.03, 0.03, 0.03)), Vector3(u, 11.75, 3.5), Vector3(u, 11.75, 1.95), 0.008, 5)
	b(iron(Color(0.05, 0.16, 0.10)), 16.8, 11.60, 1.9, 0.30, 1.80, 0.16, false, 0.05)
	k.cbox(Mat.emissive(Color(1.0, 0.86, 0.62), 6.0), Warehouse.loc(17.75, 11.75, y + 1.795), Vector3(1.75, 0.02, 0.20))
	light(17.75, 11.75, 1.70, Color(1.0, 0.86, 0.62), 3.4, 5.5)
	b(wd, 17.2, 13.33, 1.1, 0.05, 0.75, 0.06)
	b(wd, 17.2, 13.33, 1.1, 0.05, 1.55, 0.06)
	for i in 4:
		rod(wood(Color(0.55, 0.38, 0.20)), Vector3(17.35 + i * 0.27, 13.29, 0.62), Vector3(17.35 + i * 0.27, 13.29, 2.0), 0.011, 6)
	pic("prints", Rect2(0.635, 0.3225, 0.171, 0.42), 14.95, 13.37, 0.72, 1.25, 1.3, 1)
	# beside the stair to the roof: a bag to hit and weights
	b(iron(Color(0.05, 0.05, 0.055)), 22.9, 7.95, 4.6, 2.1, 0.0, 0.015)
	var bag := Mat.surf("leather", 0.8, Color(0.34, 0.09, 0.06), {"expose": 0.0})
	var swing := PunchBag.new(Warehouse.loc(23.8, 9.3, y))
	root.add_child(swing)
	b(wd, 24.45, 7.92, 1.2, 0.03, 1.22, 0.76)
	b(paper(Color(0.05, 0.07, 0.06)), 24.50, 7.94, 1.1, 0.02, 1.27, 0.66)
	swing.board(Transform3D(Basis(Vector3.UP, PI), Warehouse.loc(25.05, 7.965, y + 1.60)))
	b(bag, 26.0, 8.55, 1.25, 0.30, 0.38, 0.10, false, 0.03)
	for u: float in [26.1, 27.0]:
		b(iron(Color(0.12, 0.12, 0.13)), u, 8.62, 0.06, 0.16, 0.0, 0.38)
	for v: float in [8.22, 9.12]:
		b(iron(Color(0.12, 0.12, 0.13)), 27.0, v, 0.06, 0.06, 0.0, 1.02)
	rod(Props.steel(), Vector3(27.03, 7.98, 1.05), Vector3(27.03, 9.42, 1.05), 0.014)
	for v: float in [8.04, 9.30]:
		rod(iron(Color(0.03, 0.03, 0.03)), Vector3(27.03, v, 1.05), Vector3(27.03, v + 0.06, 1.05), 0.20, 20)
	block(26.0, 8.2, 1.2, 1.0, 0.0, 1.05)
	# a machine by the way round to the rooms
	b(iron(Color(0.40, 0.05, 0.05)), 24.75, 12.62, 0.9, 0.74, 0.0, 1.85, true, 0.03)
	var face := StandardMaterial3D.new()
	face.albedo_texture = Mat.tex("prints_c")
	face.emission_enabled = true
	face.emission_texture = face.albedo_texture
	face.emission_energy_multiplier = 0.35
	k.quad(face, Warehouse.loc(24.79, 12.612, y + 0.10), Warehouse.loc(25.61, 12.612, y + 0.10), Warehouse.loc(25.61, 12.612, y + 1.80), Warehouse.loc(24.79, 12.612, y + 1.80), Color.WHITE, Rect2(0.627, 0.316, 0.246, 0.434))
	light(25.2, 12.2, 1.2, Color(1.0, 0.60, 0.42), 0.8, 2.6)
	pic("citymap", Rect2(0.5, 0.25, 0.5, 0.75), 27.67, 18.0, 1.9, 1.3, 1.1, 3)


## What was bought for up here, piece by piece.
func _extras() -> void:
	_open("extras", true)
	var wd := wood(Color(0.24, 0.14, 0.08))
	var black := iron(Color(0.03, 0.03, 0.035))
	var gold := Props.steel(Color(0.62, 0.45, 0.18))
	if Goods.has("records"):
		b(wd, 3.05, 4.22, 0.95, 0.46, 0.0, 0.70, true)
		b(wd, 3.28, 4.26, 0.50, 0.38, 0.70, 0.10, false, 0.012)
		k.lathe(black, Warehouse.loc(3.50, 4.45, y + 0.80), PackedVector2Array([Vector2(0.155, 0.0), Vector2(0.155, 0.006), Vector2(0.0, 0.006)]), 26)
		k.lathe(cloth(Color(0.55, 0.12, 0.05)), Warehouse.loc(3.50, 4.45, y + 0.806), PackedVector2Array([Vector2(0.05, 0.0), Vector2(0.05, 0.002), Vector2(0.0, 0.002)]), 16)
		rod(Props.steel(), Vector3(3.72, 4.33, 0.83), Vector3(3.59, 4.40, 0.82), 0.005, 5)
		for i in 9:
			b(cloth([Color(0.30, 0.08, 0.06), Color(0.08, 0.14, 0.22), Color(0.35, 0.28, 0.12)][i % 3]), 3.83, 4.27 + i * 0.024, 0.14, 0.018, 0.70, 0.29, false, 0.002)
	if Goods.has("plant"):
		k.lathe(iron(Color(0.30, 0.12, 0.06)), Warehouse.loc(2.55, 4.38, y), PackedVector2Array([Vector2(0.13, 0.0), Vector2(0.19, 0.34), Vector2(0.17, 0.34), Vector2(0.15, 0.28), Vector2(0.0, 0.28)]), 18)
		rod(wd, Vector3(2.55, 4.38, 0.28), Vector3(2.53, 4.36, 1.35), 0.012, 6)
		var leaf := Mat.surf("plaster", 0.7, Color(0.03, 0.13, 0.04), {"expose": 0.0, "grime": 0.0})
		for i in 16:
			var base := Warehouse.loc(2.545 - i * 0.001, 4.375 - i * 0.001, y + 0.50 + i * 0.056)
			var out := Vector3(cos(i * 2.4), 0.35 + i * 0.05, sin(i * 2.4)).normalized() * (0.30 - i * 0.007)
			var side := out.cross(Vector3.UP).normalized() * 0.055
			k.quad(leaf, base, base + out * 0.55 - side, base + out, base + out * 0.55 + side)
			k.quad(leaf, base + out * 0.55 + side, base + out, base + out * 0.55 - side, base)
	if Goods.has("tank"):
		b(wd, 22.4, 0.42, 1.1, 0.44, 0.0, 0.74, true)
		b(black, 22.45, 0.45, 1.0, 0.38, 0.74, 0.04)
		k.cbox(Mat.emissive(Color(0.05, 0.30, 0.42), 0.9), Warehouse.loc(22.95, 0.64, y + 0.98), Vector3(0.96, 0.38, 0.34))
		b(black, 22.45, 0.45, 1.0, 0.38, 1.17, 0.05)
		b(cloth(Color(0.42, 0.34, 0.20)), 22.465, 0.462, 0.97, 0.356, 0.78, 0.045, false, 0.002)
		for q: Array in [[22.70, 1.02, Color(1.0, 0.35, 0.05)], [23.02, 0.92, Color(1.0, 0.62, 0.08)], [23.24, 1.07, Color(0.95, 0.90, 0.80)]]:
			k.cbox(Mat.emissive(q[2], 1.0), Warehouse.loc(q[0], 0.818, y + float(q[1])), Vector3(0.075, 0.034, 0.012))
			k.cbox(Mat.emissive(q[2], 0.7), Warehouse.loc(float(q[0]) + 0.05, 0.818, y + float(q[1])), Vector3(0.022, 0.05, 0.006))
		for i in 5:
			rod(Mat.emissive(Color(0.05, 0.35, 0.10), 0.5), Vector3(22.55 + i * 0.045, 0.816, 0.82), Vector3(22.55 + i * 0.045, 0.816, 0.95 + 0.03 * (i % 3)), 0.006, 4)
		light(22.95, 1.15, 1.05, Color(0.25, 0.65, 0.95), 1.3, 3.2)
	if Goods.has("neon"):
		var l := Label3D.new()
		l.text = "OPEN LATE"
		l.font = Style.font("Tilt")
		l.font_size = 96
		l.pixel_size = 0.0024
		l.modulate = Color(3.2, 0.35, 0.55)
		l.outline_modulate = Color(0.5, 0.02, 0.06)
		l.outline_size = 10
		l.shaded = false
		l.double_sided = false
		l.transform = Transform3D(Basis.IDENTITY, Warehouse.loc(19.35, 13.33, y + 2.05))
		root.add_child(l)
		light(19.35, 12.95, 2.0, Color(1.0, 0.22, 0.35), 1.6, 3.6)
	if Goods.has("darts"):
		k.xf = Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Warehouse.loc(16.35, 13.37, y + 1.73))
		k.lathe(black, Vector3.ZERO, PackedVector2Array([Vector2(0.225, 0.0), Vector2(0.225, 0.035), Vector2(0.0, 0.035)]), 28)
		for i in 5:
			var r0 := [0.170, 0.162, 0.105, 0.097, 0.016][i] as float
			k.lathe(cloth([Color(0.40, 0.04, 0.03), Color(0.55, 0.48, 0.34), Color(0.03, 0.22, 0.08), Color(0.10, 0.09, 0.08), Color(0.50, 0.03, 0.03)][i]), Vector3(0, 0.035 + i * 0.001, 0), PackedVector2Array([Vector2(r0, 0.0), Vector2(r0, 0.001), Vector2(0.0, 0.001)]), 28)
		k.xf = Transform3D.IDENTITY
		for q: Vector2 in [Vector2(16.31, 1.80), Vector2(16.42, 1.69), Vector2(16.36, 1.735)]:
			rod(gold, Vector3(q.x, 13.33, q.y), Vector3(q.x + 0.008, 13.19, q.y + 0.015), 0.005, 5)
	if Goods.has("globe"):
		for i in 3:
			rod(wd, Vector3(2.55 + cos(i * 2.1) * 0.2, 7.5 + sin(i * 2.1) * 0.2, 0.0), Vector3(2.55, 7.5, 0.52), 0.014, 6)
		var ball := PackedVector2Array()
		for i in 13:
			var a := -PI * 0.5 + PI * i / 12.0
			ball.append(Vector2(cos(a) * 0.19, sin(a) * 0.19))
		k.lathe(cloth(Color(0.10, 0.22, 0.30)), Warehouse.loc(2.55, 7.5, y + 0.75), ball, 26)
		k.lathe(gold, Warehouse.loc(2.55, 7.5, y + 0.74), PackedVector2Array([Vector2(0.205, 0.0), Vector2(0.23, 0.0), Vector2(0.23, 0.015), Vector2(0.205, 0.015)]), 26)
		block(2.35, 7.3, 0.4, 0.4, 0.0, 0.95)
	if Goods.has("clock"):
		b(wd, 8.7, 13.07, 0.52, 0.30, 0.0, 0.42, true, 0.02)
		b(wd, 8.77, 13.11, 0.38, 0.26, 0.42, 1.10, true, 0.015)
		b(black, 8.83, 13.095, 0.26, 0.02, 0.52, 0.88)
		b(wd, 8.7, 13.07, 0.52, 0.30, 1.52, 0.56, true, 0.03)
		k.lathe(gold, Warehouse.loc(8.96, 13.09, y + 0.68), PackedVector2Array([Vector2(0.0, 0.0), Vector2(0.03, 0.03), Vector2(0.0, 0.06)]), 14)
		rod(gold, Vector3(8.96, 13.09, 0.74), Vector3(8.96, 13.09, 1.38), 0.005, 5)
		k.xf = Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Warehouse.loc(8.96, 13.07, y + 1.79))
		k.lathe(paper(), Vector3.ZERO, PackedVector2Array([Vector2(0.18, 0.0), Vector2(0.18, 0.012), Vector2(0.0, 0.012)]), 28)
		k.xf = Transform3D.IDENTITY
		rod(black, Vector3(8.96, 13.053, 1.79), Vector3(8.90, 13.053, 1.86), 0.006, 4)
		rod(black, Vector3(8.96, 13.053, 1.79), Vector3(9.03, 13.053, 1.92), 0.004, 4)
	if Goods.has("guitar"):
		k.xf = Transform3D(Basis(Vector3.FORWARD, 0.10) * Basis(Vector3.RIGHT, -0.20), Warehouse.loc(10.4, 13.02, y + 0.02))
		var body_ := wood(Color(0.52, 0.27, 0.09))
		for q: Array in [[0.20, 0.19], [0.44, 0.145]]:
			k.xf = k.xf * Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0, q[0], 0))
			k.lathe(body_, Vector3(0, -0.05, 0), PackedVector2Array([Vector2(0.0, 0.0), Vector2(q[1], 0.0), Vector2(q[1], 0.09), Vector2(0.0, 0.09)]), 24)
			k.xf = k.xf * Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0, q[0], 0)).affine_inverse()
		k.rbox(wd, Vector3(-0.025, 0.50, 0.03), Vector3(0.05, 0.46, 0.025), 0.004)
		k.rbox(wd, Vector3(-0.035, 0.95, 0.03), Vector3(0.07, 0.15, 0.02), 0.004)
		k.xf = Transform3D.IDENTITY
	if Goods.has("marlin"):
		b(wd, 11.45, 13.34, 1.5, 0.03, 1.62, 0.34, false, 0.02)
		var blue := Mat.surf("plaster", 1.0, Color(0.02, 0.10, 0.34), {"expose": 0.0, "grime": 0.0})
		var pale := Mat.surf("plaster", 1.0, Color(0.50, 0.55, 0.58), {"expose": 0.0, "grime": 0.0})
		k.tube(blue, PackedVector3Array([Warehouse.loc(11.62, 13.24, y + 1.80), Warehouse.loc(11.95, 13.24, y + 1.83)]), 0.03, 12, Color.WHITE, 0.10)
		k.tube(blue, PackedVector3Array([Warehouse.loc(11.95, 13.24, y + 1.83), Warehouse.loc(12.45, 13.24, y + 1.81)]), 0.10, 12, Color.WHITE, 0.075)
		k.tube(blue, PackedVector3Array([Warehouse.loc(12.45, 13.24, y + 1.81), Warehouse.loc(12.62, 13.24, y + 1.78)]), 0.075, 12, Color.WHITE, 0.03)
		k.tube(pale, PackedVector3Array([Warehouse.loc(12.60, 13.24, y + 1.78), Warehouse.loc(13.00, 13.24, y + 1.80)]), 0.022, 8, Color.WHITE, 0.003)
		k.tube(pale, PackedVector3Array([Warehouse.loc(11.9, 13.22, y + 1.765), Warehouse.loc(12.45, 13.22, y + 1.755)]), 0.055, 10)
		var fin := func(q: Array) -> void: # flat, seen from the room and from under it
			var c: Array = q.map(func(v: Vector2) -> Vector3: return Warehouse.loc(v.x, 13.24, y + v.y))
			k.quad(blue, c[0], c[1], c[2], c[3])
			k.quad(blue, c[3], c[2], c[1], c[0])
		fin.call([Vector2(12.48, 1.86), Vector2(12.40, 2.10), Vector2(12.20, 2.02), Vector2(12.05, 1.90)])
		fin.call([Vector2(12.10, 1.92), Vector2(12.05, 1.97), Vector2(11.80, 1.91), Vector2(11.75, 1.84)])
		fin.call([Vector2(11.64, 1.80), Vector2(11.46, 2.08), Vector2(11.52, 1.84), Vector2(11.56, 1.80)])
		fin.call([Vector2(11.64, 1.80), Vector2(11.56, 1.80), Vector2(11.52, 1.76), Vector2(11.46, 1.52)])
		fin.call([Vector2(12.40, 1.75), Vector2(12.30, 1.74), Vector2(12.12, 1.58), Vector2(12.24, 1.66)])
	if Goods.has("pinball"):
		b(iron(Color(0.05, 0.08, 0.26)), 5.95, 12.10, 0.68, 1.16, 0.72, 0.24, true, 0.02)
		for q: Vector2 in [Vector2(5.98, 12.14), Vector2(6.55, 12.14), Vector2(5.98, 13.18), Vector2(6.55, 13.18)]:
			rod(Props.steel(), Vector3(q.x + 0.025, q.y, 0.0), Vector3(q.x + 0.025, q.y, 0.74), 0.018, 6)
		block(5.95, 12.10, 0.68, 1.25, 0.0, 0.72)
		b(iron(Color(0.32, 0.04, 0.04)), 5.93, 13.12, 0.72, 0.22, 0.90, 0.92, true, 0.02)
		k.cbox(Mat.emissive(Color(0.12, 0.35, 0.55), 1.3), Warehouse.loc(6.29, 12.66, y + 0.963), Vector3(0.58, 0.006, 0.92))
		for q: Array in [[6.12, 12.95, Color(1.0, 0.3, 0.1)], [6.44, 12.95, Color(1.0, 0.8, 0.2)], [6.28, 12.75, Color(0.9, 0.9, 1.0)], [6.10, 12.5, Color(0.2, 1.0, 0.4)], [6.47, 12.5, Color(0.2, 1.0, 0.4)]]:
			k.lathe(Mat.emissive(q[2], 2.6), Warehouse.loc(q[0], q[1], y + 0.966), PackedVector2Array([Vector2(0.034, 0.0), Vector2(0.030, 0.022), Vector2(0.0, 0.026)]), 12)
		k.cbox(Mat.emissive(Color(0.95, 0.42, 0.10), 1.5), Warehouse.loc(6.29, 13.115, y + 1.42), Vector3(0.62, 0.62, 0.006))
		var t := Label3D.new()
		t.text = "FLAT TIRE"
		t.font = Style.font("Limelight")
		t.font_size = 80
		t.pixel_size = 0.0014
		t.modulate = Color(0.06, 0.03, 0.12)
		t.outline_size = 0
		t.double_sided = false
		t.transform = Transform3D(Basis.IDENTITY, Warehouse.loc(6.29, 13.105, y + 1.50))
		root.add_child(t)
		light(6.29, 12.3, 1.5, Color(1.0, 0.55, 0.30), 1.1, 2.6)


func _armory() -> void:
	_open("armory", true)
	var r := Warehouse.ARMORY
	shade(17.4, 7.5, 3.4, 6.0, 7.0, Color(1.0, 0.90, 0.74))
	light(18.5, 7.3, 2.5, Color(1.0, 0.90, 0.74), 7.5, 5.0)
	b(Mat.surf("wood", 1.2, Color(0.66, 0.58, 0.44), {"expose": 0.0}), r.end.x - 0.05, r.position.y + 0.3, 0.04, 4.0, 0.85, 1.60) # what hangs on it is Arms' business
	var n := lv("armory")
	b(iron(Color(0.26, 0.28, 0.28)), 15.0, r.end.y - 0.95, 2.6, 0.75, 0.84, 0.07)
	for u: float in [15.05, 17.45]:
		b(iron(), u, r.end.y - 0.9, 0.08, 0.66, 0.0, 0.84)
	block(15.0, r.end.y - 0.95, 2.6, 0.75, 0.0, 0.92)
	b(iron(Color(0.10, 0.16, 0.10)), 15.2, r.end.y - 0.75, 0.42, 0.25, 0.91, 0.18)
	b(iron(), 16.9, r.end.y - 0.6, 0.18, 0.22, 0.91, 0.16)
	# the target, on a post
	var c := Vector2(14.95, 5.75)
	rod(wood(), Vector3(c.x, c.y, 0.02), Vector3(c.x, c.y, 1.35), 0.05)
	k.lathe(Props.rubber(), Warehouse.loc(c.x, c.y, y), PackedVector2Array([Vector2(0.34, 0.0), Vector2(0.30, 0.14), Vector2(0.0, 0.16)]), 18)
	b(cloth(Color(0.36, 0.30, 0.20)), c.x - 0.22, c.y - 0.13, 0.44, 0.26, 0.85, 0.75, false, 0.09)
	b(cloth(Color(0.36, 0.30, 0.20)), c.x - 0.11, c.y - 0.11, 0.22, 0.22, 1.60, 0.26, false, 0.08)
	block(c.x - 0.2, c.y - 0.15, 0.4, 0.3, 0.0, 1.8)
	if n > 0:
		b(iron(Color(0.12, 0.18, 0.14)), 18.6, r.end.y - 0.85, 1.3, 0.65, 0.0, 1.9, true)
		for i in 3:
			b(Props.steel(), 18.7 + i * 0.42, r.end.y - 0.87, 0.02, 0.03, 0.85, 0.22)
		b(cloth(Color(0.07, 0.08, 0.08)), 15.6, 6.2, 3.6, 2.2, 0.0, 0.014)


func _shake() -> void:
	_open("shake", true)
	var n := lv("shake")
	chair(CHAIR, PI, wood(Color(0.26, 0.17, 0.11)), false)
	chair(CHAIR - Vector2(0, 1.75), 0.0, wood(Color(0.26, 0.17, 0.11)))
	table(5.9, 23.9, 1.3, 0.75, 0.78, iron(Color(0.22, 0.23, 0.22)))
	model("cardboard_box_01", 7.2, 21.5, 0.0, 0.4, 1.3)
	bottles.clear()
	for i in 3: # things that break nicely
		var q := Kit.new()
		q.lathe(Mat.surf("tiles", 0.5, [Color(0.20, 0.34, 0.24), Color(0.55, 0.50, 0.42), Color(0.30, 0.18, 0.10)][i], {"expose": 0.0}), Warehouse.loc(6.15 + i * 0.32, 24.3, y + 0.78), PackedVector2Array([Vector2(0.0, 0.0), Vector2(0.045, 0.0), Vector2(0.05, 0.16), Vector2(0.018, 0.22), Vector2(0.018, 0.30), Vector2(0.0, 0.30)]), 10)
		bottles.append(q.commit(root, "bottle", false, 40.0))
	rod(iron(Color(0.03, 0.03, 0.03)), Vector3(CHAIR.x, CHAIR.y - 0.25, 3.3), Vector3(CHAIR.x, CHAIR.y - 0.25, 2.35), 0.010, 5)
	k.lathe(iron(Color(0.06, 0.11, 0.10)), Warehouse.loc(CHAIR.x, CHAIR.y - 0.25, y + 2.10), PackedVector2Array([Vector2(0.25, 0.0), Vector2(0.24, 0.03), Vector2(0.10, 0.18), Vector2(0.03, 0.26), Vector2(0.0, 0.27)]), 18)
	k.cbox(Mat.emissive(Color(1.0, 0.82, 0.55), 9.0), Warehouse.loc(CHAIR.x, CHAIR.y - 0.25, y + 2.11), Vector3(0.12, 0.03, 0.12))
	lamp = SpotLight3D.new()
	lamp.position = Warehouse.loc(CHAIR.x, CHAIR.y - 0.25, y + 2.1)
	lamp.rotation.x = -PI * 0.5
	lamp.light_color = Color(1.0, 0.82, 0.55)
	lamp.light_energy = 9.0
	lamp.spot_range = 4.5
	lamp.spot_angle = 52.0
	lamp.light_volumetric_fog_energy = 1.6
	lamp.shadow_enabled = true
	root.add_child(lamp)
	light(CHAIR.x, CHAIR.y - 0.6, 2.0, Color(1.0, 0.80, 0.55), 3.0, 6.5)
	if n > 0:
		b(iron(Color(0.18, 0.20, 0.19)), 0.5, 21.2, 0.45, 1.6, 0.0, 1.35, true)
		b(paper(), 6.0, 24.0, 0.30, 0.22, 0.78, 0.03)
		b(cloth(Color(0.10, 0.10, 0.10)), 2.4, 20.9, 3.6, 3.8, 0.0, 0.012)
	if n > 1: # a clock that ticks, right where they can see it
		k.lathe(iron(Color(0.05, 0.05, 0.05)), Warehouse.loc(4.2, 20.65, y + 2.15), PackedVector2Array([Vector2(0.0, 0.0), Vector2(0.17, 0.0), Vector2(0.17, 0.06), Vector2(0.0, 0.06)]), 20)


## A mat, or a real bed and a table, in every room that has been opened. Rooms still to be opened are boarded up.
func _cells() -> void:
	_open("cells", true)
	var n := lv("cots")
	var open := Hideout.rooms()
	for q: Array in [[0, 12.05], [2, 19.85], [5, 5.2], [7, 11.1], [9, 17.0], [11, 22.9]]: # one lamp for two rooms
		if q[0] < open:
			light(q[1], 22.9 if q[0] < 5 else 15.4, 2.7, Color(1.0, 0.82, 0.58), 6.0, 5.0)
	for i in 13:
		var r := Warehouse.cell(i)
		if i >= open:
			var d: Array = Warehouse.cell_door(i)
			var c: Vector2 = d[0]
			var out: float = d[1]
			for h: float in [0.5, 1.1, 1.7]:
				b(wood(Color(0.38, 0.29, 0.20)), c.x - 0.75, c.y + out * 0.13 - 0.02, 1.7, 0.04, h, 0.18)
			continue
		var v := r.end.y - 2.05 if i < 5 else r.position.y + 0.1
		if n == 0:
			b(cloth(Color(0.24, 0.23, 0.20)), r.position.x + 0.12, v, 0.80, 1.9, 0.0, 0.11, false, 0.04)
		else:
			bed(r.position.x + 0.10, v, 0.85, 1.95, [Color(0.20, 0.16, 0.12), Color(0.11, 0.16, 0.14), Color(0.13, 0.13, 0.19)][i % 3])
		if n > 1:
			table(r.end.x - 0.60, v + 0.5, 0.5, 0.5, 0.6, wood())
			b(paper(), r.end.x - 0.52, v + 0.60, 0.2, 0.28, 0.6, 0.03)
		k.lathe(iron(Color(0.30, 0.32, 0.34)), Warehouse.loc(r.end.x - 0.32, r.end.y - 0.35 if i < 5 else r.position.y + 0.35, y), PackedVector2Array([Vector2(0.11, 0.0), Vector2(0.15, 0.27), Vector2(0.0, 0.27)]), 14)
		k.cbox(Mat.emissive(Color(1.0, 0.72, 0.42), 3.0), Warehouse.loc(r.get_center().x, r.get_center().y, y + 3.05), Vector3(0.10, 0.05, 0.10))
		var d2: Array = Warehouse.cell_door(i)
		var c2: Vector2 = d2[0]


func _heat() -> void:
	_open("heat", true)
	var n := lv("heat")
	if n == 0:
		return
	var st := iron(Color(0.44, 0.42, 0.37))
	var spots: Array[Vector2] = [Vector2(6.4, 0.42), Vector2(11.0, 0.42), Vector2(23.4, 0.42)]
	if n > 1:
		spots.append_array([Vector2(6.0, 13.24), Vector2(12.0, 13.24), Vector2(19.2, 10.05)])
	for q in spots:
		for i in 9:
			b(st, q.x + i * 0.085, q.y, 0.06, 0.12, 0.08, 0.62, false, 0.02)
		rod(st, Vector3(q.x - 0.05, q.y + 0.06, 0.12), Vector3(q.x + 0.85, q.y + 0.06, 0.12), 0.018)


func _sign() -> void:
	_open("sign", false)
	root.set_meta("out", true)
	if lv("sign") == 0:
		return
	house.outer.add_neon(Transform3D(Basis.IDENTITY, Warehouse.loc(20.84, -0.10, 8.12)), "HOOK & SON", Color(1.0, 0.32, 0.10), 0.95, 7.0)
	for i in 2:
		var n := house.outer.static_root.get_child(house.outer.static_root.get_child_count() - 1)
		house.outer.static_root.remove_child(n)
		root.add_child(n)
	house.outer.lights.pop_back()


func _locks() -> void:
	var d := Game.world.city.side_door
	d.fit(lv("locks"), signf(d.to_local(d.global_position + Vector3(0, 0, -1)).z)) # inside is north of it
	for i in 13:
		var c: WalkDoor = house.doors["cell%d" % i]
		var hall := Warehouse.at(0.0, (Warehouse.CORRIDOR.x + Warehouse.CORRIDOR.y) * 0.5).z
		var s := signf(c.to_local(Vector3(c.global_position.x, c.global_position.y, hall)).z)
		c.fit("bolt", s)
		c.number(i + 1, s)


func _cart() -> void:
	_open("cart", false)
	if lv("lift") == 0:
		return
	var st := iron(Color(0.46, 0.34, 0.07))
	# it stands on the platform and rides with it
	var n := Node3D.new()
	var c := Kit.new()
	var at := Warehouse.loc(CART.x, CART.y, 0.0)
	c.rbox(st, at + Vector3(-0.72, 0.18, -1.0), Vector3(1.44, 0.07, 2.0), 0.012)
	for x: float in [-0.66, 0.66]:
		c.tube(st, PackedVector3Array([at + Vector3(x, 0.22, 0.95), at + Vector3(x, 1.05, 0.95)]), 0.02, 6)
		for z: float in [-0.8, 0.8]:
			c.cbox(Props.rubber(), at + Vector3(x * 0.92, 0.09, z), Vector3(0.06, 0.18, 0.18))
	c.tube(st, PackedVector3Array([at + Vector3(-0.66, 1.05, 0.95), at + Vector3(0.66, 1.05, 0.95)]), 0.02, 6)
	c.commit(n, "cart", false, 40.0)
	var old := house.platform.get_node_or_null("Cart")
	if old:
		old.free()
	n.name = "Cart"
	house.platform.add_child(n)
	n.position = -house.platform.position * Vector3(1, 0, 1)


var bottles: Array = []
## One of the things on the shakedown table, in pieces on the floor.
func crack(n: int) -> void:
	if n > bottles.size() or not is_instance_valid(bottles[n - 1]):
		return
	bottles[n - 1].visible = false
	var q := Kit.new()
	var m := Mat.surf("tiles", 0.5, Color(0.22, 0.30, 0.22), {"expose": 0.0})
	for i in 9:
		q.rbox(m, Warehouse.loc(6.0 + n * 0.3 + randf_range(-0.35, 0.35), 23.6 + randf_range(-0.5, 0.2), Warehouse.HIGH + 0.005), Vector3(randf_range(0.02, 0.06), 0.012, randf_range(0.02, 0.05)), 0.002)
	q.commit(sets.shake, "bits", false, 30.0)


## A new evening, new bottles.
func mend() -> void:
	for b_: Variant in bottles:
		if is_instance_valid(b_):
			b_.visible = true


func show_floors(ground: bool, upper: bool) -> void:
	for n: String in sets:
		var s: Node3D = sets[n]
		if s.has_meta("out"):
			continue
		s.visible = upper if s.get_meta("up") else ground
