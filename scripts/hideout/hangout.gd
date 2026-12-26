class_name Hangout extends Node3D
## The nice part of the roof: a fire in a barrel, a grill, two old couches under an awning, chairs, a table with a radio, strings of light, plants.
## A seat is taken with E and left with any step. Everything is where it is; who sits where is seen from where he is.
const FIRE := Vector2(27.5, 13.2)
const GRILL := Vector2(21.5, 12.6)
const RADIO := Vector2(23.1, 13.55)
const RUG := Vector2(28.75, 14.05)
const WARM := Vector2(27.5, 11.95)                    # where Danny stands
const COOK := Vector2(21.5, 11.65)
const HEAL := 22.0
const PAN := 6.0                                      # seconds on the grill
const ZONES := [Rect2(5.2, 10.2, 30.8, 7.5), Rect2(5.2, 1.0, 16.3, 9.2)]
## u, v, which way he looks (0 is over the yard), how high the seat is
const SEATS := [
	[25.12, 16.20, 0.0, 0.45], [25.75, 16.20, 0.0, 0.45], [26.38, 16.20, 0.0, 0.45], [28.72, 16.20, 0.0, 0.45], [29.35, 16.20, 0.0, 0.45], [29.98, 16.20, 0.0, 0.45],
	[25.0, 12.5, -1.87, 0.44], [30.0, 12.3, 1.94, 0.44], [9.0, 3.2, 0.10, 0.40], [10.6, 3.0, -0.12, 0.40], [11.0, 12.6, -PI * 0.5, 0.42], [13.0, 12.6, PI * 0.5, 0.42]]
static var me: Hangout
var h: Hideout
var set_: RoofSet
var seat := -1
var sat := 0.0
var low := 0.0                                        # how far his eyes have come down
var flames: Array[MeshInstance3D] = []
var glow_: OmniLight3D
var pan := 0.0
var meat: Node3D
var smoke: GPUParticles3D
var grill_smoke: GPUParticles3D
var spray: GPUParticles3D
var fire_snd: AudioStreamPlayer3D
var hiss_snd: AudioStreamPlayer3D
var pan_snd: AudioStreamPlayer3D
var box := Node3D.new()                               # what the radio sounds from
var radio: Radio
var playing := -1
var beat := 0.0
var t := 0.0
var talk := 25.0
var chore := 45.0                                     # Danny: until he goes to the grill
var at_grill := false
var path: Array = []


static func built() -> bool:
	return is_instance_valid(me)


static func book() -> Dictionary:
	var d := Hideout.data()
	if not d.has("hangout"):
		d["hangout"] = {"radio": 0}
	return d["hangout"]


static func seated() -> bool:
	return built() and me.seat >= 0


static func danny_spot() -> Vector3:
	return RoofSet.at(WARM.x, WARM.y)


static func place_of(i: int) -> Vector3:
	return RoofSet.at(SEATS[i][0], SEATS[i][1])


## How much higher or lower than a chair somebody sits there: for the others on the network.
static func lift(at: Vector3) -> float:
	if built():
		for i in SEATS.size():
			if place_of(i).distance_to(at) < 0.4:
				return float(SEATS[i][3]) - 0.46
	return 0.0


func _init(house: Hideout) -> void:
	h = house
	me = self


func _exit_tree() -> void:
	if seat >= 0 and is_instance_valid(Game.world) and is_instance_valid(Game.world.player):
		_up(Game.world.player)
	if me == self:
		me = null


# ---------------------------------------------------------------- what stands there

func _ready() -> void:
	set_ = RoofSet.new(h.w)
	add_child(set_)
	set_.global_transform = h.w.global_transform
	_fire()
	_awning()
	_seats()
	_grill()
	_table()
	_plants()
	_lights()
	add_child(box)
	box.global_position = RoofSet.at(RADIO.x, RADIO.y, 1.0)
	fire_snd = Sfx.loop3d("fire", self, -11.0, 4.0, 30.0)
	fire_snd.position = RoofSet.at(FIRE.x, FIRE.y, 0.8)
	hiss_snd = Sfx.loop3d("steam", self, -80.0, 2.0, 12.0)
	hiss_snd.position = fire_snd.position
	pan_snd = Sfx.loop3d("sizzle", self, -80.0, 3.0, 20.0)
	pan_snd.position = RoofSet.at(GRILL.x, GRILL.y, 0.9)


func _fire() -> void:
	var s := set_
	s.open("fire")
	var m := Mat.surf("rust", 1.2, Color(0.42, 0.30, 0.24), {"metal": 0.4})
	var o := Warehouse.loc(FIRE.x, FIRE.y, s.y)
	s.k.lathe(m, o, PackedVector2Array([Vector2(0.27, 0), Vector2(0.29, 0.02), Vector2(0.29, 0.29), Vector2(0.305, 0.30), Vector2(0.29, 0.31), Vector2(0.29, 0.58), Vector2(0.305, 0.59), Vector2(0.29, 0.60), Vector2(0.29, 0.88), Vector2(0.26, 0.88), Vector2(0.25, 0.66), Vector2(0, 0.66)]), 20)
	for a in 8: # holes for the air, glowing
		s.k.cbox(Mat.emissive(Color(1.0, 0.24, 0.03), 1.6), o + Vector3(cos(a * TAU / 8.0) * 0.288, 0.16, sin(a * TAU / 8.0) * 0.288), Vector3(0.035, 0.035, 0.035))
	for a in 5: # boards sticking out
		var d := Vector3(cos(a * 1.3), 0, sin(a * 1.3))
		s.k.tube(Furnish.wood(Color(0.10, 0.07, 0.05)), PackedVector3Array([o + d * 0.05 + Vector3.UP * 0.62, o + d * 0.25 + Vector3.UP * (0.98 + 0.03 * a)]), 0.03, 5)
	s.block(FIRE.x - 0.28, FIRE.y - 0.28, 0.56, 0.56, 0.0, 0.95)
	for i in 4: # firewood beside it
		s.b(Furnish.wood(Color(0.30, 0.21, 0.13)), 26.45, 13.55 + 0.10 * i, 0.55, 0.09, 0.0, 0.09)
	for i in 3:
		s.b(Furnish.wood(Color(0.26, 0.18, 0.12)), 26.47, 13.60 + 0.10 * i, 0.53, 0.09, 0.09, 0.09)
	s.done()
	for i in 6:
		var g := MeshInstance3D.new()
		var k := Kit.new()
		k.lathe(Mat.emissive(Color(1.0, 0.34 + i * 0.05, 0.06), 6.0), Vector3.ZERO, PackedVector2Array([Vector2(0.075, 0), Vector2(0.10, 0.09), Vector2(0.055, 0.24), Vector2(0, 0.40 + i * 0.03)]), 7)
		g.mesh = k.mesh()
		g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(g)
		g.position = RoofSet.at(FIRE.x, FIRE.y, 0.70) + Vector3(cos(i * 1.26), 0, sin(i * 1.26)) * (0.12 if i else 0.0)
		flames.append(g)
	glow_ = OmniLight3D.new()
	glow_.light_color = Color(1.0, 0.50, 0.18)
	glow_.omni_range = 10.5
	glow_.light_volumetric_fog_energy = 0.4
	glow_.distance_fade_enabled = true
	glow_.distance_fade_begin = 60.0
	glow_.distance_fade_length = 15.0
	add_child(glow_)
	glow_.position = RoofSet.at(FIRE.x, FIRE.y, 1.35)
	smoke = Weather.smoke(18, 3.6, 0.9, Color(0.35, 0.33, 0.32, 0.16), 1.1)
	smoke.visibility_range_end = 60.0
	smoke.visibility_aabb = AABB(Vector3(-4, -1, -4), Vector3(9, 9, 8))
	add_child(smoke)
	smoke.position = RoofSet.at(FIRE.x, FIRE.y, 1.25)


## Poles, a sagging sheet with a striped edge, and the water that runs off in front.
func _awning() -> void:
	var s := set_
	s.open("awning")
	var st := Furnish.iron(Color(0.22, 0.22, 0.21))
	var red := Furnish.cloth(Color(0.34, 0.05, 0.04))
	var pale := Furnish.cloth(Color(0.52, 0.48, 0.40))
	for u: float in [23.65, 27.5, 31.35]:
		s.rod(st, Vector3(u, 15.0, 0.0), Vector3(u, 15.0, 2.34), 0.028)
		s.rod(st, Vector3(u, 17.5, 0.0), Vector3(u, 17.5, 2.74), 0.028)
		s.rod(st, Vector3(u, 14.85, 2.32), Vector3(u, 17.6, 2.76), 0.020)
		if u != 27.5:
			s.block(u - 0.05, 14.95, 0.1, 0.1, 0.0, 2.3)
	s.rod(st, Vector3(23.5, 14.9, 2.33), Vector3(31.5, 14.9, 2.33), 0.020)
	s.rod(st, Vector3(23.5, 17.55, 2.75), Vector3(31.5, 17.55, 2.75), 0.020)
	var n := 16
	for i in n: # stripes, each hanging a little in the middle
		var u0 := 23.5 + 8.0 * i / n
		var m: Material = red if i % 2 == 0 else pale
		for j in 6:
			var f0 := j / 6.0
			var f1 := (j + 1) / 6.0
			var y0 := lerpf(2.36, 2.78, f0) - 0.10 * sin(f0 * PI)
			var y1 := lerpf(2.36, 2.78, f1) - 0.10 * sin(f1 * PI)
			var a := Warehouse.loc(u0, lerpf(14.85, 17.6, f0), s.y + y0)
			var b := Warehouse.loc(u0 + 0.5, lerpf(14.85, 17.6, f0), s.y + y0)
			var c := Warehouse.loc(u0 + 0.5, lerpf(14.85, 17.6, f1), s.y + y1)
			var d := Warehouse.loc(u0, lerpf(14.85, 17.6, f1), s.y + y1)
			s.k.quad(m, a, d, c, b)
			var dn := Vector3(0, -0.015, 0)
			s.k.quad(m, a + dn, b + dn, c + dn, d + dn)
		s.b(m, u0, 14.83, 0.5, 0.02, 2.14 + 0.05 * absf(sin(i * 1.7)), 0.24)
	s.block(23.5, 14.85, 8.0, 2.75, 2.62, 0.08)
	s.done()
	spray = Weather.make_drip([RoofSet.at(27.5, 14.82, 2.16), Basis.IDENTITY, 8.0])
	spray.amount = 110
	spray.lifetime = 0.62
	spray.visibility_aabb = AABB(Vector3(-5, -3, -2), Vector3(10, 4, 4))
	add_child(spray)


func _seats() -> void:
	var s := set_
	s.open("seats")
	s.sofa(24.62, 15.85, 2.30, Color(0.17, 0.10, 0.06), true)
	s.sofa(28.22, 15.85, 2.30, Color(0.08, 0.12, 0.10), true)
	s.b(Furnish.cloth(Color(0.26, 0.10, 0.07)), 24.75, 16.42, 0.8, 0.30, 0.80, 0.03, false, 0.02) # a blanket over the back
	s.b(Furnish.wood(Color(0.30, 0.22, 0.14)), 26.98, 15.95, 1.18, 0.50, 0.0, 0.34, true) # a crate between them
	s.b(Furnish.wood(Color(0.24, 0.17, 0.11)), 26.94, 15.92, 1.26, 0.56, 0.34, 0.03)
	for q: Array in [[27.2, Color(0.10, 0.22, 0.10)], [27.32, Color(0.24, 0.12, 0.04)], [27.86, Color(0.10, 0.22, 0.10)]]:
		s.k.lathe(Mat.surf("leather", 1.0, q[1], {"rough_mul": 0.2}), Warehouse.loc(q[0], 16.2, s.y + 0.37), PackedVector2Array([Vector2(0, 0), Vector2(0.032, 0), Vector2(0.032, 0.14), Vector2(0.013, 0.19), Vector2(0.013, 0.25), Vector2(0, 0.25)]), 10)
	s.b(Furnish.cloth(Color(0.16, 0.13, 0.10)), 24.2, 14.98, 6.7, 1.75, 0.0, 0.012)
	s.b(Furnish.cloth(Color(0.24, 0.09, 0.06)), 24.35, 15.10, 6.4, 1.5, 0.0, 0.016)
	s.b(Furnish.cloth(Color(0.20, 0.17, 0.13)), RUG.x - 0.55, RUG.y - 0.38, 1.1, 0.76, 0.0, 0.03, false, 0.03) # the dog's
	for i: int in [6, 7]:
		s.chair(Vector2(SEATS[i][0], SEATS[i][1]), SEATS[i][2], Furnish.wood(Color(0.26, 0.17, 0.10) if i == 6 else Color(0.10, 0.14, 0.12)))
	for i: int in [8, 9]:
		_lawn(Vector2(SEATS[i][0], SEATS[i][1]), SEATS[i][2], Color(0.10, 0.28, 0.24) if i == 8 else Color(0.40, 0.17, 0.05))
	s.b(Furnish.wood(), 9.60, 2.95, 0.42, 0.42, 0.0, 0.40, true)
	# two crates and a drum end: a table for dominoes
	s.k.lathe(Furnish.iron(Color(0.12, 0.16, 0.20)), Warehouse.loc(12.0, 12.6, s.y), PackedVector2Array([Vector2(0.27, 0), Vector2(0.27, 0.70), Vector2(0, 0.70)]), 18)
	s.k.lathe(Furnish.wood(Color(0.32, 0.23, 0.15)), Warehouse.loc(12.0, 12.6, s.y + 0.70), PackedVector2Array([Vector2(0.0, 0.0), Vector2(0.48, 0), Vector2(0.48, 0.035), Vector2(0, 0.035)]), 22)
	s.block(11.62, 12.22, 0.76, 0.76, 0.0, 0.74)
	for i in 9:
		s.k.xf = Transform3D(Basis(Vector3.UP, 1.57 * (i % 2) + 0.1 * i), Warehouse.loc(11.78 + (i % 5) * 0.10, 12.46 + (i / 5) * 0.18, s.y + 0.735))
		s.k.box(Furnish.paper(Color(0.80, 0.78, 0.70)), Vector3(-0.012, 0, -0.024), Vector3(0.024, 0.008, 0.048))
	s.k.xf = Transform3D.IDENTITY
	for i: int in [10, 11]:
		s.b(Furnish.wood(Color(0.34, 0.25, 0.16)), SEATS[i][0] - 0.21, SEATS[i][1] - 0.21, 0.42, 0.42, 0.0, 0.40, true)
	s.done()


## A folding chair with woven straps.
func _lawn(c: Vector2, yaw: float, col: Color) -> void:
	var k := set_.k
	k.xf = Transform3D(Basis(Vector3.UP, yaw), Warehouse.loc(c.x, c.y, set_.y))
	var st := Furnish.iron(Color(0.52, 0.53, 0.54))
	for x: float in [-0.27, 0.27]:
		k.tube(st, PackedVector3Array([Vector3(x, 0, -0.26), Vector3(x, 0.60, -0.20), Vector3(x, 0.60, 0.24)]), 0.013, 6)
		k.tube(st, PackedVector3Array([Vector3(x, 0, 0.32), Vector3(x, 0.40, -0.24)]), 0.013, 6)
		k.tube(st, PackedVector3Array([Vector3(x, 0.38, 0.20), Vector3(x, 0.98, 0.42)]), 0.013, 6)
	for q: Vector3 in [Vector3(0, 0.40, -0.24), Vector3(0, 0.38, 0.20), Vector3(0, 0.98, 0.42)]:
		k.tube(st, PackedVector3Array([q - Vector3(0.27, 0, 0), q + Vector3(0.27, 0, 0)]), 0.013, 6)
	var pale := Furnish.cloth(Color(0.55, 0.53, 0.47))
	var m := Furnish.cloth(col)
	for i in 6:
		var x := -0.225 + i * 0.09
		k.box(m if i % 2 else pale, Vector3(x - 0.036, 0.385, -0.24), Vector3(0.072, 0.008, 0.44))
		k.tube(m if i % 2 else pale, PackedVector3Array([Vector3(x, 0.38, 0.205), Vector3(x, 0.97, 0.415)]), 0.030, 4)
	for i in 4:
		k.box(m, Vector3(-0.26, 0.392, -0.20 + i * 0.11), Vector3(0.52, 0.006, 0.055))
	k.xf = Transform3D.IDENTITY
	set_.block(c.x - 0.24, c.y - 0.24, 0.48, 0.48, 0.0, 0.45)


func _grill() -> void:
	var s := set_
	s.open("grill")
	var dark := Furnish.iron(Color(0.035, 0.035, 0.038))
	var st := Furnish.iron(Color(0.40, 0.40, 0.40))
	var u := GRILL.x
	var v := GRILL.y
	s.k.lathe(dark, Warehouse.loc(u, v, s.y + 0.52), PackedVector2Array([Vector2(0.0, 0.0), Vector2(0.14, 0.02), Vector2(0.27, 0.12), Vector2(0.32, 0.28), Vector2(0.30, 0.28), Vector2(0.24, 0.14), Vector2(0, 0.12)]), 22)
	s.k.lathe(Mat.emissive(Color(1.0, 0.26, 0.04), 2.2), Warehouse.loc(u, v, s.y + 0.67), PackedVector2Array([Vector2(0.24, 0.0), Vector2(0, 0.02)]), 14)
	for i in 3:
		var a := i * TAU / 3.0 + 0.4
		s.rod(st, Vector3(u + cos(a) * 0.20, v + sin(a) * 0.20, 0.60), Vector3(u + cos(a) * 0.34, v + sin(a) * 0.34, 0.0), 0.012)
	for i in 11:
		var x := -0.28 + i * 0.056
		var w := sqrt(maxf(0.0, 0.29 * 0.29 - x * x))
		s.rod(st, Vector3(u + x, v - w, 0.80), Vector3(u + x, v + w, 0.80), 0.004, 5)
	s.k.xf = Transform3D(Basis(Vector3.RIGHT, 1.15), Warehouse.loc(u, v + 0.34, s.y + 1.00)) # the lid hangs behind
	s.k.lathe(dark, Vector3.ZERO, PackedVector2Array([Vector2(0.32, 0.0), Vector2(0.28, 0.14), Vector2(0.14, 0.23), Vector2(0, 0.25)]), 22)
	s.k.xf = Transform3D.IDENTITY
	s.block(u - 0.33, v - 0.33, 0.66, 0.72, 0.0, 0.85)
	# the cooler, and a sack of coal
	s.b(Furnish.cloth(Color(0.46, 0.05, 0.04)), 20.35, 13.05, 0.62, 0.38, 0.0, 0.32, true, 0.03)
	s.b(Furnish.paper(Color(0.78, 0.78, 0.76)), 20.33, 13.03, 0.66, 0.42, 0.32, 0.07, false, 0.03)
	s.b(Furnish.paper(Color(0.26, 0.20, 0.13)), 22.05, 12.72, 0.26, 0.20, 0.0, 0.42, false, 0.06)
	s.done()
	meat = Node3D.new()
	add_child(meat)
	meat.position = RoofSet.at(u, v, 0.815)
	var k := Kit.new()
	for i in 5:
		var x := -0.16 + i * 0.08
		k.tube(Mat.surf("leather", 1.0, Color(0.42, 0.13, 0.06), {"rough_mul": 0.4}), PackedVector3Array([Vector3(x, 0, -0.10), Vector3(x + 0.004, 0.006, 0.0), Vector3(x, 0, 0.09)]), 0.015, 8, Color.WHITE, -1.0, true)
	k.commit(meat, "meat", false, 0.0)
	meat.visible = false
	grill_smoke = Weather.smoke(14, 2.4, 0.7, Color(0.62, 0.62, 0.62, 0.20), 0.9)
	grill_smoke.visibility_range_end = 45.0
	grill_smoke.emitting = false
	add_child(grill_smoke)
	grill_smoke.position = RoofSet.at(u, v, 1.0)


func _table() -> void:
	var s := set_
	s.open("table")
	s.table(22.35, 13.30, 1.5, 0.55, 0.76, Furnish.wood(Color(0.32, 0.22, 0.14)))
	for q: Vector2 in [Vector2(22.60, 13.50), Vector2(23.55, 13.62)]: # plates
		s.k.lathe(Furnish.paper(Color(0.75, 0.74, 0.70)), Warehouse.loc(q.x, q.y, s.y + 0.76), PackedVector2Array([Vector2(0, 0.003), Vector2(0.07, 0.003), Vector2(0.11, 0.018), Vector2(0.11, 0.014), Vector2(0.07, 0), Vector2(0, 0)]), 16)
	s.k.lathe(Mat.surf("leather", 1.0, Color(0.42, 0.05, 0.03), {"rough_mul": 0.3}), Warehouse.loc(22.82, 13.66, s.y + 0.76), PackedVector2Array([Vector2(0, 0), Vector2(0.03, 0), Vector2(0.03, 0.13), Vector2(0.008, 0.18), Vector2(0, 0.18)]), 10)
	s.model("boombox", RADIO.x, RADIO.y, 0.76, PI)
	s.done()


## What grows on a roof when somebody waters it: tomatoes in buckets, something in a bathtub. And the washing.
func _plants() -> void:
	var s := set_
	s.open("plants")
	var soil := Mat.surf("concrete", 1.0, Color(0.06, 0.045, 0.035))
	var leaf := [Mat.surf("plaster", 1.0, Color(0.07, 0.15, 0.05)), Mat.surf("plaster", 1.0, Color(0.10, 0.20, 0.06))]
	var tomato := Mat.surf("leather", 1.0, Color(0.50, 0.05, 0.03), {"rough_mul": 0.3})
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	for i in 3:
		var u := 15.2 + i * 1.75
		s.b(Furnish.wood(Color(0.27, 0.20, 0.14)), u, 2.0, 1.45, 0.55, 0.0, 0.42, true, 0.02)
		s.b(soil, u + 0.05, 2.05, 1.35, 0.45, 0.42, 0.012)
		for j in 5:
			var x := u + 0.18 + j * 0.27
			var top := rng.randf_range(0.45, 0.85)
			s.rod(Furnish.wood(Color(0.30, 0.24, 0.15)), Vector3(x, 2.27, 0.42), Vector3(x, 2.27, 0.42 + top), 0.008, 4)
			for n in 7:
				var y := 0.42 + top * (0.25 + 0.12 * n)
				var a := rng.randf() * TAU
				var at := Warehouse.loc(x + cos(a) * 0.05, 2.27 + sin(a) * 0.05, s.y + y)
				s.k.xf = Transform3D(Basis.from_euler(Vector3(rng.randf_range(0.2, 0.8), a, 0)), at)
				s.k.rbox(leaf[n % 2], Vector3(-0.05, -0.004, 0.0), Vector3(0.10, 0.008, 0.17), 0.004)
				if n % 3 == 1 and i < 2:
					s.k.lathe(tomato, Vector3(0.03, -0.07, 0.05), PackedVector2Array([Vector2(0, 0), Vector2(0.028, 0.015), Vector2(0.030, 0.035), Vector2(0, 0.055)]), 8)
			s.k.xf = Transform3D.IDENTITY
	var post := Furnish.iron(Color(0.30, 0.29, 0.28))
	for u: float in [8.2, 17.2]:
		s.rod(post, Vector3(u, 6.6, 0.0), Vector3(u, 6.6, 2.05), 0.028)
		s.rod(post, Vector3(u, 6.2, 2.0), Vector3(u, 7.0, 2.0), 0.020)
		s.block(u - 0.05, 6.55, 0.1, 0.1, 0.0, 2.0)
	for v: float in [6.25, 6.95]:
		s.k.tube(Props.rubber(), PackedVector3Array([Warehouse.loc(8.2, v, s.y + 2.0), Warehouse.loc(12.7, v, s.y + 1.86), Warehouse.loc(17.2, v, s.y + 2.0)]), 0.006, 4)
	var x := 8.9
	var i := 0
	while x < 16.2:
		var w := rng.randf_range(0.45, 1.1)
		var c: Color = [Color(0.55, 0.53, 0.48), Color(0.16, 0.22, 0.34), Color(0.38, 0.13, 0.11), Color(0.46, 0.42, 0.30), Color(0.14, 0.16, 0.16)][i % 5]
		var hang := rng.randf_range(0.55, 1.0)
		s.b(Furnish.cloth(c), x, 6.24 if i % 2 else 6.94, w, 0.02, 1.90 - hang, hang, false, 0.008)
		x += w + rng.randf_range(0.15, 0.6)
		i += 1
	s.done()


## Strings of bulbs, from the hut to poles and back to the awning.
func _lights() -> void:
	var s := set_
	s.open("strings")
	var post := Furnish.iron(Color(0.24, 0.24, 0.23))
	var bulb := Mat.emissive(Color(1.0, 0.70, 0.34), 5.0)
	for q: Vector2 in [Vector2(19.2, 14.6), Vector2(33.6, 13.0), Vector2(10.4, 10.9), Vector2(7.2, 4.6), Vector2(16.6, 4.0)]:
		s.rod(post, Vector3(q.x, q.y, 0.0), Vector3(q.x, q.y, 2.75), 0.026)
		s.b(Mat.surf("concrete", 1.0, Color(0.4, 0.4, 0.4)), q.x - 0.16, q.y - 0.16, 0.32, 0.32, 0.0, 0.18, true)
	for q: Array in [[Vector3(22.3, 8.05, 2.5), Vector3(19.2, 14.6, 2.7)], [Vector3(19.2, 14.6, 2.7), Vector3(23.6, 15.0, 2.45)], [Vector3(27.75, 8.05, 2.5), Vector3(33.6, 13.0, 2.7)], [Vector3(33.6, 13.0, 2.7), Vector3(31.4, 15.0, 2.45)], [Vector3(19.2, 14.6, 2.7), Vector3(10.4, 10.9, 2.7)], [Vector3(10.4, 10.9, 2.7), Vector3(7.2, 4.6, 2.7)], [Vector3(7.2, 4.6, 2.7), Vector3(16.6, 4.0, 2.7)], [Vector3(16.6, 4.0, 2.7), Vector3(22.25, 6.3, 2.5)]]:
		var a: Vector3 = q[0]
		var z: Vector3 = q[1]
		var n := maxi(5, int(a.distance_to(z) / 0.85))
		var pts := PackedVector3Array()
		for i in n + 1:
			var f := float(i) / n
			var c := a.lerp(z, f)
			pts.append(Warehouse.loc(c.x, c.y, s.y + c.z - 0.42 * 4.0 * f * (1.0 - f)))
		s.k.tube(Props.rubber(), pts, 0.007, 4)
		for i in range(1, n):
			s.k.cbox(bulb, pts[i] - Vector3(0, 0.055, 0), Vector3(0.05, 0.075, 0.05))
	for q: Array in [[21.2, 12.2, 2.1, 1.5], [9.6, 4.6, 2.2, 1.3], [12.2, 12.2, 2.2, 1.3], [27.5, 15.9, 2.15, 2.2]]:
		s.small_lamp(q[0], q[1], q[2], Color(1.0, 0.72, 0.40), q[3], 6.5)
	s.done()


# ---------------------------------------------------------------- to use

func run(p: Player) -> bool:
	if seat >= 0:
		p.prompt = "Get up"
		p.prompt_action = "interact"
		if sat > 0.4 and Input.is_action_just_pressed("interact"):
			_up(p)
		return true
	if not RoofSet.up_here(p.global_position):
		return false
	if RoofSet.near(p, RoofSet.at(GRILL.x, GRILL.y), 1.35) and not p.haul.who:
		p.prompt = "It's on the fire" if pan > 0.0 else "Cook something"
		p.prompt_action = "interact"
		if pan <= 0.0 and Input.is_action_just_pressed("interact"):
			cook()
		return true
	if RoofSet.near(p, RoofSet.at(RADIO.x, RADIO.y), 1.25) and not p.haul.who:
		var i := int(book().radio)
		p.prompt = "Radio: %s" % (Radio.STATIONS[i + 1].name if i + 1 < Radio.STATIONS.size() else "off")
		p.prompt_action = "interact"
		if Input.is_action_just_pressed("interact"):
			book().radio = i + 1 if i + 1 < Radio.STATIONS.size() else -1
			Sfx.at("ui", box.global_position, -6.0, 0.7, 3.0)
			Save.keep()
		return true
	if p.haul.who or p.haul.thing or p.grab.stage != "":
		return false
	var best := -1
	var gap := 1.35
	for i in SEATS.size():
		var to := place_of(i) - p.global_position
		to.y = 0.0
		var d := to.length() - to.normalized().dot(p.forward()) * 0.5
		if to.length() < 1.7 and to.normalized().dot(p.forward()) > 0.3 and d < gap and not taken(i):
			best = i
			gap = d
	if best < 0:
		return false
	p.prompt = "Sit down"
	p.prompt_action = "interact"
	if Input.is_action_just_pressed("interact"):
		_down(p, best)
	return true


static func taken(i: int) -> bool:
	var at := place_of(i)
	if Net.me:
		for id: int in Net.me.nicks:
			if (Net.me.nicks[id].where() as Vector3).distance_to(at) < 0.35:
				return true
	return false


func _down(p: Player, i: int) -> void:
	seat = i
	sat = 0.0
	p.velocity = Vector3.ZERO
	p.global_position = place_of(i)
	p.reset_physics_interpolation()
	p.cam.yaw = SEATS[i][2]
	p.cam.pitch = -0.04
	p.blocking = false
	p.combat = 0.0
	Sfx.at("cloth" if ResourceLoader.exists("res://assets/audio/cloth.wav") else "step_1", p.global_position, -14.0, 0.7, 3.0)


func _up(p: Player) -> void:
	var i := seat
	seat = -1
	if i < 0:
		return
	var u := p.body
	u.pose.sit = 0.0
	u.pose.lean = Vector3.ZERO
	u.free_arm("L")
	u.free_arm("R")
	if p.global_position.distance_to(place_of(i)) < 0.6: # otherwise somebody has moved him already
		var yaw: float = SEATS[i][2]
		var f := Vector3(-sin(yaw), 0, -cos(yaw))
		p.global_position = place_of(i) + f * (0.80 if i < 6 else 0.62) + Vector3(0, 0.02, 0)
		p.reset_physics_interpolation()


## Every tick, instead of walking.
func keep_seat(p: Player, dt: float) -> void:
	sat += dt
	p.velocity = Vector3.ZERO
	p.grounded = true
	p.fall = 0.0
	p.stamina = minf(1.0, p.stamina + dt * 0.3)
	var off := p.global_position.distance_to(place_of(seat)) > 0.6
	if off or p.state != Player.State.FOOT or p.since_hurt < 0.3 or p.arrest > 0.05 or sat > 0.4 and p.can_act() and Input.get_vector("left", "right", "fwd", "back").length() > 0.5:
		_up(p)


## And every frame: the body on the seat, hands on the knees.
func pose(p: Player, seen: bool) -> void:
	var u := p.body
	var yaw: float = SEATS[seat][2]
	var high: float = SEATS[seat][3]
	u.play("sit", 0.6)
	u.pose.sit = 1.0
	u.pose.legs.clear()
	u.pose.stand = 0.0
	u.pose.hide_head = not seen
	u.global_transform = Transform3D(Basis(Vector3.UP, yaw), place_of(seat) + Vector3(0, high - 0.46, 0))
	if not seen: # his own collar stays behind his eyes
		var ahead := -(u.global_transform.affine_inverse() * u.pose.head_at).z if u.pose.head_at != Vector3.ZERO else 0.0
		u.global_position += u.global_basis.z * clampf(ahead + 0.10, 0.08, 0.30)
	u.pose.lean = Vector3(0.02, 0, 0)
	u.pose.head_look = Vector2(clampf(p.cam.pitch, -0.5, 0.5), clampf(wrapf(p.cam.yaw - yaw, -PI, PI), -1.1, 1.1)) if seen else Vector2.ZERO
	for s: String in ["L", "R"]:
		var o := 1.0 if s == "R" else -1.0
		u.arm(s, Vector3(o * 0.16, 0.64, -0.36), 1.0, {"fist": 0.3, "dir": Vector3(-o * 0.3, -0.2, -1), "palm": Vector3(0, -1, 0), "pole": Vector3(o * 0.8, -0.6, 0.4)})


# ---------------------------------------------------------------- the grill

static func cook(badly := false) -> void:
	if not built() or me.pan > 0.0:
		return
	if Net.me:
		Net.me.tell(0, "grill", [badly])
	me.on_the_grill(badly)


var bad := false
func on_the_grill(badly: bool) -> void:
	if pan > 0.0:
		return
	pan = PAN * (1.6 if badly else 1.0)
	bad = badly
	meat.visible = true
	grill_smoke.emitting = true
	Sfx.at("steam", meat.global_position, -14.0, 1.6, 3.0)


func _done() -> void:
	meat.visible = false
	grill_smoke.emitting = false
	var p := Game.world.player
	if p.state == Player.State.FOOT and p.global_position.distance_to(meat.global_position) < 7.5:
		var less := p.hp < 99.5
		p.hp = minf(100.0, p.hp + HEAL * (0.5 if bad else 1.0))
		p.breath = maxf(p.breath, 40.0)
		Game.notice.emit(("Danny's hot dog. Half of it was one" if bad else "A hot dog off the grill") + (". You feel a little better" if less else ""))


# ---------------------------------------------------------------- all of it goes on by itself

func _process(dt: float) -> void:
	t += dt
	var pp := Game.player_pos()
	var gap := pp.distance_to(RoofSet.at(22.0, 11.0))
	visible = gap < 170.0 and pp.y > -4.0
	if seat < 0 or not is_instance_valid(Game.world):
		low = move_toward(low, 0.0, dt * 2.2)
	else:
		low = move_toward(low, 0.52, dt * 1.6)
	if gap > 90.0:
		return
	for i in flames.size():
		var g := flames[i]
		g.scale = Vector3(0.9 + 0.25 * sin(t * 7.0 + i * 2.1), 0.75 + 0.35 * sin(t * (9.0 + i) + i) + 0.2 * sin(t * 23.0 + i * 5.0), 0.9 + 0.25 * cos(t * 6.0 + i * 1.7))
		g.rotation = Vector3(0.12 * sin(t * 5.0 + i), t * 0.7 + i, 0.12 * cos(t * 6.3 + i * 3.0))
	glow_.light_energy = 8.5 + 1.2 * sin(t * 11.0) + 0.9 * sin(t * 17.3 + 1.0) + 0.6 * sin(t * 31.0)
	glow_.position = RoofSet.at(FIRE.x, FIRE.y, 1.35) + Vector3(sin(t * 9.0), 0.5 * sin(t * 13.0), cos(t * 8.0)) * 0.03


func _physics_process(dt: float) -> void:
	if not Game.playing() or not is_instance_valid(Game.world) or Game.world.player == null:
		return
	var p := Game.world.player
	if pan > 0.0:
		pan -= dt
		if pan <= 0.0:
			_done()
	pan_snd.volume_db = -10.0 if pan > 0.0 else -80.0
	beat -= dt
	if beat <= 0.0:
		beat = 0.3
		var gap := p.global_position.distance_to(RoofSet.at(FIRE.x, FIRE.y))
		var close := gap < 40.0 and p.global_position.y > Warehouse.ROOF - 1.5
		glow_.shadow_enabled = close and Settings.quality > 0
		fire_snd.volume_db = -11.0 if gap < 32.0 else -80.0
		var rain := Weather.rain
		hiss_snd.volume_db = linear_to_db(maxf(0.0001, 0.12 * rain)) if gap < 14.0 else -80.0
		spray.emitting = rain > 0.15
		spray.amount_ratio = clampf(rain, 0.1, 1.0)
		var i := int(book().radio) if gap < 45.0 else -1
		if i != playing:
			playing = i
			if is_instance_valid(radio):
				radio.queue_free()
			radio = null
			if i >= 0:
				radio = Radio.new(clampi(i, 0, Radio.STATIONS.size() - 1), box)
				radio.speaker.unit_size = 4.0
		if gap < 3.4 and close and p.state == Player.State.FOOT: # warm, dry
			p.stamina = minf(1.0, p.stamina + 0.05)
			if p.since_hurt > 5.0 and p.hp < 80.0:
				p.hp = minf(80.0, p.hp + 0.6)
	_evening(p, dt)


## What is said up here, when two sit together.
func _evening(p: Player, dt: float) -> void:
	if seat < 0 or Game.wanted > 0:
		return
	talk -= dt
	if talk > 0.0:
		return
	talk = randf_range(32.0, 60.0)
	var man: Npc = Helper.me.man if Helper.hired() and is_instance_valid(Helper.me.man) and Helper.me.man.global_position.distance_to(p.global_position) < 9.0 else null
	var others := Net.me != null and Share.near_others(p.global_position, 7.0)
	if man == null and not others:
		return
	if man and randf() < 0.55:
		RoofTalk.danny(man, "fire")
	else:
		Game.say("NICK", RoofTalk.pick(RoofTalk.NICK), 3.4, true)


# ---------------------------------------------------------------- Danny

func danny(man: Npc, dt: float) -> void:
	var u := man.human
	if not path.is_empty():
		u.free_arm("L")
		u.free_arm("R")
		u.pose.lean = Vector3.ZERO
		if Helper.me._walk(man, path, 1.5, dt):
			path.clear()
			chore = 9.5 if at_grill else randf_range(50.0, 90.0)
			if at_grill:
				cook(true)
				RoofTalk.danny(man, "cook")
		return
	chore -= dt
	if chore <= 0.0:
		at_grill = not at_grill
		path = [RoofSet.at(25.9, 11.5), RoofSet.at(COOK.x, COOK.y)] if at_grill else [RoofSet.at(25.9, 11.5), danny_spot()]
		return
	var to := RoofSet.at(GRILL.x, GRILL.y) if at_grill else RoofSet.at(FIRE.x, FIRE.y)
	man.velocity = Vector3.ZERO
	man._turn_to(to, dt)
	u.play("idle")
	if at_grill: # turns them over, one after the other
		u.arm("R", Vector3(0.10 + 0.06 * sin(t * 3.0), 1.02 + 0.05 * absf(sin(t * 2.3)), -0.52), 1.0, {"fist": 0.8})
		u.free_arm("L")
		u.pose.lean = Vector3(0.16, 0, 0)
		return
	for s: String in ["L", "R"]:
		var o := 1.0 if s == "R" else -1.0
		u.arm(s, Vector3(o * (0.13 + 0.02 * sin(t * 2.6)), 1.10 + 0.02 * sin(t * 2.6 + o), -0.46), 1.0, {"fist": 0.05, "dir": Vector3(-o * 0.2, 0.2, -1), "palm": Vector3(0, -1, 0), "pole": Vector3(o * 0.8, -0.8, 0.2)})
	u.pose.lean = Vector3(0.10, 0, 0)
	if seat < 0 and man.dist_to_player() < 9.0:
		talk -= dt
		if talk <= 0.0:
			talk = randf_range(40.0, 75.0)
			RoofTalk.danny(man, "fire")


func danny_leaves() -> void:
	path.clear()
	at_grill = false
	chore = 45.0


# ---------------------------------------------------------------- how much of the roof it takes

## Of the part where nothing stood before: how much is this, counted in squares of 20 cm.
static func share() -> float:
	var taken_: Array[Rect2] = [Rect2(22.2, 6.2, 5.6, 2.0), Rect2(6.4, 12.6, 3.2, 3.2), Rect2(16.2, 13.9, 1.6, 1.2), Rect2(11.7, 10.7, 0.6, 0.6), Rect2(29.7, 5.7, 0.6, 0.6), Rect2(32.7, 13.7, 0.6, 0.6), Rect2(34.0, 0.3, 3.7, 3.2)]
	var free_ := 0
	var ours := 0
	var u := 2.3
	while u < 37.9:
		var v := 0.4
		while v < 18.0:
			var q := Vector2(u, v)
			if not taken_.any(func(r: Rect2) -> bool: return r.has_point(q)):
				free_ += 1
				if ZONES.any(func(r: Rect2) -> bool: return r.has_point(q)):
					ours += 1
			v += 0.2
		u += 0.2
	return float(ours) / free_
