class_name Furnish extends Node3D
## Everything that stands in the new part of the garage and upstairs. Each thing is built by itself, so what has just been paid for is there at once.
const CHAIR := Vector2(4.2, 23.2)          # the one in the shakedown room
const SPARE := [Vector2(1.5, 21.5), Vector2(0.2, 21.5), Vector2(-1.1, 21.5), Vector2(-2.4, 21.5)] # chairs downstairs for whoever has no room
const DRIPS := [Vector3(-1.6, 12.4, 0), Vector3(-4.6, 21.2, 0), Vector3(-2.2, 3.4, 0), Vector3(5.4, 2.6, 1), Vector3(16.8, 3.0, 1), Vector3(17.5, 11.6, 1), Vector3(10.2, 19.0, 1)]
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
	y = Warehouse.HIGH if upper else Warehouse.LOW
	body = StaticBody3D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	root.add_child(body)


func _shut() -> void:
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
	return Mat.surf("fabric", 0.8, c, {"expose": 0.0, "grime": 0.4})


static func iron(c := Color(0.20, 0.21, 0.22)) -> Material:
	return Mat.surf("paintedMetal", 1.2, c, {"expose": 0.0, "desat": 0.6})


static func paper(c := Color(0.72, 0.68, 0.58)) -> Material:
	return Mat.surf("plaster", 1.0, c, {"expose": 0.0, "grime": 0.3})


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
	for n: String in ["leaks", "lights", "ground", "shelves", "office", "wall", "phone", "count", "kitchen", "bedroom", "lounge", "armory", "shake", "cells", "heat", "sign", "locks", "board", "cart"]:
		put(n)


func put(n: String) -> void:
	call("_" + n)
	_shut()


func lv(what: String) -> int:
	return Hideout.fixed(what)


func _leaks() -> void:
	_open("leaks", false)
	if lv("roof") > 0:
		return
	for d: Vector3 in DRIPS:
		y = Warehouse.HIGH if d.z > 0.5 else Warehouse.LOW
		k.lathe(iron(Color(0.36, 0.37, 0.38)), Warehouse.loc(d.x, d.y, y), PackedVector2Array([Vector2(0.11, 0.0), Vector2(0.16, 0.28), Vector2(0.17, 0.29), Vector2(0.155, 0.28), Vector2(0.14, 0.20), Vector2(0.0, 0.20)]), 16)
		var drip := Weather.make_drip([Warehouse.loc(d.x, d.y, y + (3.3 if d.z > 0.5 else 3.8)), Basis.IDENTITY, 0.06])
		drip.set_meta("up", d.z > 0.5)
		root.add_child(drip)


func _lights() -> void:
	var n := lv("lights")
	_open("lights", true)
	var tube := Mat.emissive(Color(1.0, 0.86, 0.66), 5.5)
	# upstairs
	if n == 0:
		bulb(10.0, 2.6, 3.4, 2.6, 8.0)
		bulb(12.6, 11.8, 3.4, 1.9, 8.0)
		bulb(6.0, 19.0, 3.4, 1.6, 7.0)
		bulb(17.0, 19.0, 3.4, 1.9, 8.0)
		bulb(5.0, 7.4, 3.4, 1.7, 5.5)
		bulb(3.4, 2.6, 3.4, 1.7, 6.5)
	else:
		shade(5.0, 2.4, 3.4, 3.0 + n * 0.5, 7.5)
		shade(12.0, 2.4, 3.4, 3.0 + n * 0.5, 7.5)
		shade(17.6, 2.4, 3.4, 2.6 + n * 0.5, 7.0)
		for u: float in [5.0, 13.6, 22.6]:
			shade(u, 11.8, 3.4, 2.2 + n * 0.4, 7.0, Color(0.95, 0.90, 0.72))
		for u: float in [4.6, 12.0, 19.4, 25.6]:
			shade(u, 19.0, 3.4, 2.0 + n * 0.4, 6.5, Color(0.90, 0.92, 0.76))
	bulb(24.4, 9.0, 3.4, 1.4, 5.0)
	if n > 1: # small warm lamps where people sit
		for q: Vector2 in [Vector2(18.9, 0.8), Vector2(2.6, 9.3)]:
			k.lathe(cloth(Color(0.60, 0.42, 0.22)), Warehouse.loc(q.x, q.y, y + 1.25), PackedVector2Array([Vector2(0.20, 0.0), Vector2(0.13, 0.26)]), 16)
			rod(iron(), Vector3(q.x, q.y, 0.0), Vector3(q.x, q.y, 1.4), 0.014)
			light(q.x, q.y, 1.45, Color(1.0, 0.70, 0.40), 1.6, 3.6)
	_shut()
	# downstairs
	_open("lights_low", false)
	light(-0.4, 20.6, 2.5, Color(1.0, 0.80, 0.55), 3.0, 4.6) # over the chairs of those who wait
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
	model("hand_truck", -4.2, 21.8, 0.0, PI)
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
	# newspapers on the desk
	b(paper(), 4.75, 7.4, 0.38, 0.52, 0.78, 0.012 + 0.006 * mini(10, Hideout.data().papers.size()))
	if n > 0:
		b(cloth(Color(0.20, 0.05, 0.05)), 3.1, 6.1, 4.0, 3.0, 0.0, 0.012)
		b(iron(Color(0.13, 0.24, 0.17)), 4.80, 8.05, 0.16, 0.26, 0.78, 0.02)
		k.lathe(Mat.emissive(Color(0.30, 0.85, 0.45), 1.6), Warehouse.loc(4.9, 8.18, y + 1.05), PackedVector2Array([Vector2(0.14, 0.0), Vector2(0.10, 0.08), Vector2(0.0, 0.10)]), 14)
		rod(Props.steel(Color(0.6, 0.45, 0.2)), Vector3(4.9, 8.18, 0.80), Vector3(4.9, 8.18, 1.10), 0.012)
		light(5.0, 8.1, 1.25, Color(1.0, 0.80, 0.48), 1.8, 4.2)
		b(iron(Color(0.22, 0.26, 0.24)), 2.25, 5.2, 0.5, 1.3, 0.0, 1.32, true)
		for i in 3:
			b(Props.steel(), 2.76, 5.35 + i * 0.42, 0.02, 0.18, 1.08, 0.03)
	if n > 1:
		b(cloth(Color(0.16, 0.08, 0.05)), 5.4, 5.05, 0.8, 0.8, 0.0, 0.42, true, 0.08)
		b(cloth(Color(0.16, 0.08, 0.05)), 5.4, 5.05, 0.8, 0.22, 0.40, 0.45, false, 0.08)
		b(wood(Color(0.24, 0.14, 0.08)), 3.0, 9.5, 1.7, 0.3, 1.25, 0.04)
		for i in 9:
			b(cloth([Color(0.30, 0.08, 0.06), Color(0.08, 0.14, 0.22), Color(0.12, 0.20, 0.10), Color(0.35, 0.28, 0.12)][i % 4]), 3.1 + i * 0.12, 9.55, 0.09, 0.2, 1.29, 0.24 + 0.03 * (i % 3))


func _wall() -> void:
	_open("wall", true)
	var cork := Mat.surf("fabric", 0.5, Color(0.42, 0.28, 0.16), {"expose": 0.0, "grime": 0.6})
	b(wood(Color(0.24, 0.16, 0.10)), 0.33, 0.75, 0.05, 3.1, 0.85, 1.75)
	b(cork, 0.36, 0.82, 0.03, 2.96, 0.92, 1.61)
	# the map in the middle, with streets on it
	b(paper(Color(0.60, 0.62, 0.56)), 0.392, 1.55, 0.006, 1.5, 1.15, 1.15)
	var ink := iron(Color(0.22, 0.24, 0.26))
	for i in 8:
		b(ink, 0.399, 1.60 + i * 0.19, 0.002, 0.008, 1.18, 1.09, false, 0.0005)
		b(ink, 0.399, 1.58, 0.002, 1.44, 1.22 + i * 0.13, 0.006, false, 0.0005)
	var tips: Array = Hideout.data().tips
	var red := Mat.surf("fabric", 0.4, Color(0.55, 0.03, 0.03), {"expose": 0.0, "grime": 0.0})
	var last := Vector3.ZERO
	for i in mini(9, tips.size() + 2):
		var a := i * 2.4
		var v := 2.3 + cos(a) * (0.98 + 0.25 * (i % 2)) * 1.05
		var h := 1.70 + sin(a) * 0.62
		v = clampf(v, 1.0, 3.5)
		b(paper(Color(0.70, 0.64, 0.50) if i % 3 else Color(0.25, 0.27, 0.30)), 0.402, v, 0.004, 0.16, h, 0.20)
		var at_ := Vector3(0.412, v + 0.08, h + 0.17)
		k.lathe(red, Warehouse.loc(at_.x, at_.y, y + at_.z), PackedVector2Array([Vector2(0.0, -0.012), Vector2(0.012, 0.0), Vector2(0.0, 0.012)]), 6)
		var pin := Vector3(0.412, 1.75 + 0.16 * (i % 7), 1.3 + 0.21 * ((i * 3) % 5))
		rod(red, at_, pin, 0.0025, 4)
		if last != Vector3.ZERO and i % 2:
			rod(red, last, at_, 0.0025, 4)
		last = at_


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
	table(12.2, 3.0, 1.9, 1.0, 0.76, iron(Color(0.20, 0.23, 0.21)))
	b(iron(Color(0.10, 0.10, 0.11)), 13.7, 3.55, 0.32, 0.34, 0.76, 0.20, false, 0.02)
	var green := Mat.surf("fabric", 0.35, Color(0.22, 0.32, 0.20), {"expose": 0.0, "grime": 0.3})
	var band := paper(Color(0.70, 0.66, 0.52))
	var n := clampi(int((Save.cash + int(Hideout.data().safe)) / 250.0), 0, 96)
	root.set_meta("n", n)
	for i in n: # bundles, eight to a layer
		var lay := i / 24
		var u := 12.28 + (i % 8) * 0.17
		var v := 3.08 + ((i / 8) % 3) * 0.20
		b(green, u + 0.01 * (i % 3), v, 0.15, 0.17 if (i * 7) % 5 else 0.16, 0.762 + lay * 0.045, 0.040, false, 0.004)
		b(band, u + 0.05 + 0.01 * (i % 3), v - 0.001, 0.04, 0.172, 0.762 + lay * 0.045, 0.0405, false, 0.004)


func _kitchen() -> void:
	_open("kitchen", true)
	var n := lv("kitchen")
	var front := iron(Color(0.36, 0.36, 0.30) if n == 0 else Color(0.30, 0.42, 0.38))
	b(front, 14.8, 4.35, 0.8, 0.62, 0.0, 0.88, true)
	b(Props.steel(), 14.8, 4.35, 0.8, 0.62, 0.88, 0.03)
	for q: Vector2 in [Vector2(15.0, 4.55), Vector2(15.4, 4.55), Vector2(15.0, 4.80), Vector2(15.4, 4.80)]:
		k.lathe(iron(Color(0.03, 0.03, 0.03)), Warehouse.loc(q.x, q.y, y + 0.91), PackedVector2Array([Vector2(0.08, 0.0), Vector2(0.08, 0.02), Vector2(0.0, 0.02)]), 12)
	k.lathe(Props.steel(), Warehouse.loc(15.0, 4.55, y + 0.93), PackedVector2Array([Vector2(0.09, 0.0), Vector2(0.10, 0.14), Vector2(0.095, 0.14), Vector2(0.085, 0.02), Vector2(0.0, 0.02)]), 16)
	b(front, 15.65, 4.35, 0.62, 0.62, 0.0, 1.45 if n == 0 else 1.75, true, 0.04) # the refrigerator
	b(Props.steel(), 15.72, 4.33, 0.03, 0.03, 0.85, 0.35)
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
	bed(25.9, 3.9, 1.5 if n > 0 else 1.0, 2.1, Color(0.10, 0.13, 0.20) if n > 0 else Color(0.22, 0.20, 0.15), n > 0)
	# the closet
	var wd := wood(Color(0.27, 0.18, 0.11))
	b(wd, 20.6, 0.45, 0.62, 1.7, 0.0, 2.05, true)
	for v: float in [0.50, 1.31]:
		b(wd, 21.22, v, 0.03, 0.78, 0.08, 1.88)
	b(Props.steel(), 21.25, 1.24, 0.02, 0.02, 0.95, 0.18)
	b(Props.steel(), 21.25, 1.35, 0.02, 0.02, 0.95, 0.18)
	bulb(24.0, 3.2, 3.4, 1.7, 6.0)
	if n > 0:
		table(25.2, 5.3, 0.5, 0.5, 0.52, wd)
		k.lathe(cloth(Color(0.56, 0.40, 0.22)), Warehouse.loc(25.45, 5.55, y + 0.78), PackedVector2Array([Vector2(0.15, 0.0), Vector2(0.10, 0.18)]), 14)
		light(25.45, 5.45, 1.0, Color(1.0, 0.66, 0.36), 1.4, 3.6)
		b(cloth(Color(0.10, 0.12, 0.16)), 23.2, 2.6, 2.4, 2.6, 0.0, 0.012)
	if n > 1:
		b(cloth(Color(0.14, 0.18, 0.15)), 22.4, 5.3, 0.85, 0.8, 0.0, 0.44, true, 0.09)
		b(cloth(Color(0.14, 0.18, 0.15)), 22.4, 5.9, 0.85, 0.22, 0.4, 0.5, false, 0.09)
		b(wd, 26.9, 0.5, 0.7, 1.4, 0.0, 0.72, true)
		model("boombox", 27.2, 1.2, 0.72, -PI * 0.5)


func _lounge() -> void:
	_open("lounge", true)
	var n := lv("lounge")
	if n == 0:
		b(cloth(Color(0.17, 0.14, 0.10)), 4.2, 0.42, 1.9, 0.75, 0.0, 0.36, true, 0.06)
		model("plastic_crate_01", 5.1, 2.0, 0.0, 0.3)
		return
	var c := cloth(Color(0.20, 0.09, 0.05))
	b(cloth(Color(0.12, 0.10, 0.09)), 3.3, 0.5, 4.0, 2.9, 0.0, 0.012)
	b(c, 3.9, 0.42, 2.4, 0.9, 0.0, 0.42, true, 0.08)
	b(c, 3.9, 0.42, 2.4, 0.25, 0.4, 0.48, false, 0.09)
	for u: float in [3.8, 6.12]:
		b(c, u, 0.42, 0.24, 0.9, 0.0, 0.62, false, 0.08)
	table(4.4, 1.9, 1.3, 0.6, 0.42, wood())
	if n > 1:
		b(wood(Color(0.20, 0.13, 0.08)), 4.2, 4.2, 1.7, 0.45, 0.0, 0.55, true)
		b(iron(Color(0.05, 0.05, 0.055)), 4.6, 4.22, 0.85, 0.42, 0.55, 0.62, false, 0.03)
		k.quad(Mat.emissive(Color(0.35, 0.48, 0.70), 1.7), Warehouse.loc(5.36, 4.215, y + 0.66), Warehouse.loc(4.68, 4.215, y + 0.66), Warehouse.loc(4.68, 4.215, y + 1.10), Warehouse.loc(5.36, 4.215, y + 1.10))
		light(5.0, 3.7, 0.95, Color(0.45, 0.58, 0.90), 1.0, 3.4)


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
	rod(wood(), Vector3(c.x, c.y, 0.0), Vector3(c.x, c.y, 1.35), 0.05)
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
	light(CHAIR.x, CHAIR.y - 0.6, 1.2, Color(1.0, 0.76, 0.48), 0.7, 4.0)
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
		text(str(i + 1), c2.x + 0.95, c2.y + d2[1] * 0.02, 1.62, PI if i >= 5 else 0.0, 0.26, Color(0.74, 0.72, 0.64))


func _heat() -> void:
	_open("heat", true)
	var n := lv("heat")
	if n == 0:
		return
	var st := iron(Color(0.44, 0.42, 0.37))
	var spots: Array[Vector2] = [Vector2(6.4, 0.42), Vector2(11.0, 0.42), Vector2(23.4, 0.42)]
	if n > 1:
		spots.append_array([Vector2(3.5, 11.0), Vector2(16.0, 13.18), Vector2(19.2, 10.1)])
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
	_open("locks", false)
	root.set_meta("out", true)
	var n := lv("locks")
	for i in n:
		b(Props.steel(), 16.95, 0.32, 1.10, 0.06, 0.55 + i * 0.55, 0.07)
		b(iron(Color(0.45, 0.34, 0.08)), 17.44, 0.36, 0.12, 0.08, 0.53 + i * 0.55, 0.11)


func _cart() -> void:
	_open("cart", false)
	if lv("lift") == 0:
		return
	var st := iron(Color(0.46, 0.34, 0.07))
	# it stands on the platform and rides with it
	var n := Node3D.new()
	var c := Kit.new()
	var at := Warehouse.loc(-1.8, 18.95, 0.0)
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
		if n == "leaks":
			s.visible = ground or upper
			for c in s.get_children():
				if c.has_meta("up"):
					c.visible = upper if c.get_meta("up") else ground
			continue
		s.visible = upper if s.get_meta("up") else ground
