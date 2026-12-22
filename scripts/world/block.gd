class_name Block extends Place
## Builds one of the generated block types around its own centre. City copies the result and slides the copies about.
const KINDS := 13
const S := "street"
const N := ""
const SHOPS := {
	"mixed": [{"type": "shutter"}, {"type": "deli", "sign": "CORNER FRUIT & DELI", "style": "box", "color": Color(.92, .90, .78), "awning": true, "light": Color(.86, .96, 1.), "energy": 6.}, {"type": "stoop"}, {"type": "shutter"}, {"type": "liquor", "sign": "HALSTED LIQUORS", "color": Color(1, .2, .1), "light": Color(1, .9, .7)}, {"type": "stoop"}, {"type": "shutter", "sign": "BENNY'S HARDWARE", "style": "painted", "color": Color(.75, .7, .55)}],
	"neon": [{"type": "bar", "sign": "THE LANTERN", "color": Color(1, .45, .1), "light": Color(1, .5, .25), "energy": 3.}, {"type": "deli", "sign": "GOLDEN DUCK", "color": Color(1, .72, .1), "light": Color(1, .8, .55), "font": "Limelight"}, {"type": "bar", "sign": "POOL HALL", "color": Color(.15, 1., .55), "light": Color(.7, 1., .75), "energy": 3.}, {"type": "pawn", "sign": "CASH 4 GOLD", "color": Color(1, .85, .2), "flicker": true, "light": Color(.9, .95, 1.)}, {"type": "bar", "sign": "BLUE NOTE LOUNGE", "color": Color(.2, .5, 1.), "light": Color(.6, .5, 1.), "energy": 3.}, {"type": "diner", "sign": "24 HR DINER", "color": Color(1, .15, .3), "light": Color(1, .86, .66), "energy": 7.}],
	"homes": [{"type": "stoop"}, {"type": "stoop"}, {"type": "stoop"}, {"type": "laundry", "sign": "WASH & FOLD", "color": Color(.3, .9, 1.), "light": Color(.8, .95, 1.), "energy": 5.}, {"type": "stoop"}],
	"works": [{"type": "shutter"}, {"type": "shutter", "sign": "ATLAS COLD STORAGE", "style": "painted", "color": Color(.7, .72, .7)}, {"type": "shutter"}, {"type": "shutter", "sign": "HUDSON FREIGHT CO", "style": "painted", "color": Color(.75, .6, .4)}],
	"market": [{"type": "deli", "sign": "LA PALMA GROCERY", "style": "box", "color": Color(.95, .8, .3), "awning": true, "light": Color(1, .95, .8), "energy": 6.}, {"type": "laundry", "sign": "SPIN CYCLE", "color": Color(.4, 1., .8), "light": Color(.8, .95, 1.), "energy": 5.}, {"type": "shutter"}, {"type": "deli", "sign": "FISH MARKET", "style": "box", "color": Color(.6, .85, 1.), "awning": true, "light": Color(.85, .95, 1.), "energy": 5.}, {"type": "stoop"}, {"type": "liquor", "sign": "ELDRIDGE WINES", "color": Color(.9, .2, .5), "light": Color(1, .88, .7)}],
}
var shop_list: Array; var shop_i := 0; var lo := 4; var hi := 6; var kind := 0

func pick() -> Dictionary: shop_i += 1; return shop_list[shop_i % shop_list.size()]
func _fl() -> int: return rng.randi_range(lo, hi)

func make(k: int) -> void:
	kind = k; open_site(400 + k * 31); merge = Kit.new(); bseed = 1000 + k * 60; shop_list = SHOPS[["mixed", "neon", "homes", "works", "mixed", "homes", "mixed", "works", "homes", "homes", "market", "market", "neon"][k]]
	match k:
		0: _full()
		1: lo = 4; hi = 5; _full(); _cinema()
		2: lo = 4; hi = 5; _full()
		3: lo = 3; hi = 4; _full(24.)
		4: _north(); _sides(-16, 2); _car_park()
		5: _park()
		6: _north(); _gas_station()
		7: _north(); _sides(-16, 0); _site()
		8: _north(); _sides(-16, 0); _court()
		9: _towers()
		10: lo = 8; hi = 12; _full(20.)
		11: _full()
		12: lo = 6; hi = 8; _full(); _blade(Vector3(-24.4, 12.5, 30.1), "HOTEL", Color(1, .3, .12)); _scaffold(Vector3(12, KERB, 28.4), 16.)
	_kerbs(); _flush(); merge = null
	for d in drips: static_root.add_child(Weather.make_drip(d))

## A copy that can be placed in the world, with its flickering lamps listed.
func copy() -> Node3D:
	var n := Node3D.new(); var sr := static_root.duplicate(); n.add_child(sr); n.add_child(phys.duplicate()); var fx: Array[Dictionary] = []
	for e in lights: if e.fx != "": fx.append({"l": sr.get_child(e.l.get_index()), "e": e.e, "fx": e.fx, "s": e.s, "m": e.m, "me": e.me})
	n.set_meta("fx", fx); return n

# ---- pieces ------------------------------------------------------------------------------------------------
func _line(a: float, b: float, wide: float, put: Callable) -> void:
	if wide <= 0.: _row(a, b, func(x, y, _f): put.call(x, y, _fl())); return
	var n := maxi(1, roundi((b - a) / wide)); for i in n: put.call(lerpf(a, b, float(i) / n), lerpf(a, b, float(i + 1) / n), _fl())
func _south(wide := 0.) -> void: _line(-56, 56, wide, func(a, b, f): _b(a, 16, b, 30, f, [S, N, S if b > 55 else N, S if a < -55 else N], {0: pick(), 2: {"type": "shutter"}, 3: {"type": "shutter"}}))
func _north(wide := 0.) -> void: _line(-56, 56, wide, func(a, b, f): _b(a, -30, b, -16, f, ["alley" if kind in [4, 6, 7, 8] else N, S, S if b > 55 else N, S if a < -55 else N], {1: pick(), 2: {"type": "shutter"}, 3: {"type": "shutter"}}))
func _sides(z0 := -16., z1 := 16., wide := 0.) -> void:
	var open := "alley" if z1 < 16. else N
	_line(z0, z1, wide, func(a, b, f): _b(42, a, 56, b, f, [open, N, S, open], {2: pick()})); _line(z0, z1, wide, func(a, b, f): _b(-56, a, -42, b, f, [open, N, open, S], {3: pick()}))
func _full(wide := 0.) -> void: _south(wide); _north(wide); _sides(-16., 16., wide)

## Pavement, lamps, meters, rubbish and parking on all four sides.
func _kerbs() -> void:
	for r: Rect2 in [Rect2(-60, 30, 120, 4), Rect2(-60, -34, 120, 4), Rect2(-60, -30, 4, 60), Rect2(56, -30, 4, 60)]: _slab(late, r)
	var y := KERB; var dud := rng.randi() % 10; var i := 0
	for s: float in [-1., 1.]:
		for x: float in [-42., 0., 42.]: _lamp(Vector3(x + s * 6., y, s * 33.4), Vector3(0, 0, s), 0 if i == dud else (2 if i == dud + 1 else 1)); i += 1
		for z: float in [-15., 15.]: _lamp(Vector3(s * 59.4, y, z), Vector3(s, 0, 0), 0 if i == dud else 1); i += 1
		for m in 12: var x := -50. + m * 6.6 + s; if rng.randf() < .75: _meter(Vector3(x, y, s * 33.55))
		for q in 3:
			var c := Vector3(rng.randf_range(-50, 50), y, s * 30.9)
			for b in rng.randi_range(3, 7): add_model("trashbag", Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * rng.randf_range(1.0, 1.55)), c + Vector3(rng.randf_range(-.9, .9), 0. if b < 5 else .42, rng.randf_range(-.35, .35))))
			if rng.randf() < .6: add_model("cardboard_box_01", Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * 1.3), c + Vector3(1.2, 0, s * .4)))
			if rng.randf() < .5: add_model("metal_trash_can", Transform3D(Basis(Vector3.UP, rng.randf() * TAU), c + Vector3(-1.7, 0, 0)))
		var h := Vector3(rng.randf_range(-45, 45), y, s * 33.2); add_model("fire_hydrant", Transform3D(Basis.IDENTITY, h + Vector3(.30, 0, 0)), "new"); add_box(h + Vector3(0, .4, 0), Vector3(.3, .8, .3))
		if rng.randf() < .6: _mailbox(Vector3(s * 52., y, s * 33.0))
		for n in 3: _newsbox(Vector3(s * -51. + n * .55, y, s * 33.2), 0. if s > 0 else PI, [Color(.55, .08, .06), Color(.08, .2, .42), Color(.7, .5, .08)][n])
		for x in range(-48, 49, 7): if rng.randf() < .30: parking.append(Transform3D(Basis(Vector3.UP, PI / 2 * s), Vector3(x + s, 0, s * 35.25)))
		for z: float in [-19., -11., -3., 5., 13.]: if rng.randf() < .30: parking.append(Transform3D(Basis(Vector3.UP, PI if s > 0 else 0.), Vector3(s * 61.25, 0, z)))

func _yard(r: Rect2, mat: Material, y := .152) -> void:
	late.quad(mat, Vector3(r.position.x, y, r.end.y), Vector3(r.end.x, y, r.end.y), Vector3(r.end.x, y, r.position.y), Vector3(r.position.x, y, r.position.y), Color(.15, 1, 0)); add_box(Vector3(r.get_center().x, KERB * .5, r.get_center().y), Vector3(r.size.x, KERB, r.size.y))
func _pole(p: Vector3, col := Color(1, .74, .42), e := 15.) -> void:
	late.tube(Mat.surf("rust", 1.5, Color(.5, .45, .4), {"metal": .5}), PackedVector3Array([p, p + Vector3(0, 6.4, 0)]), .08, 8); late.cbox(Mat.emissive(col, 20.), p + Vector3(0, 6.45, 0), Vector3(.5, .12, .3)); add_light(p + Vector3(0, 5.6, 0), col, e, 24.); add_box(p + Vector3(0, 2, 0), Vector3(.2, 4, .2))

## Bare winter tree.
func _tree(p: Vector3, h: float) -> void:
	var bark := Mat.surf("wood", 1.1, Color(.20, .18, .16), {"desat": .7}); var top := p + Vector3(rng.randf_range(-.3, .3), h * .42, rng.randf_range(-.3, .3)); late.tube(bark, PackedVector3Array([p, p.lerp(top, .5) + Vector3(rng.randf_range(-.1, .1), 0, 0), top]), h * .028, 7, Color.WHITE, h * .018); add_box(p + Vector3(0, 1.2, 0), Vector3(.35, 2.4, .35)); _limb(bark, top, Vector3.UP, h * .30, h * .016, 3)
func _limb(m: Material, p: Vector3, dir: Vector3, l: float, r: float, deep: int) -> void:
	for i in 3 if deep > 1 else 2:
		var d := (dir + Vector3(rng.randf_range(-1, 1), rng.randf_range(-.15, .5), rng.randf_range(-1, 1)) * .85).normalized(); var e := p + d * l * rng.randf_range(.7, 1.15); late.tube(m, PackedVector3Array([p, p.lerp(e, .5) + Vector3(0, l * .06, 0), e]), r, 4, Color.WHITE, r * .55); if deep > 1: _limb(m, e, d, l * .68, r * .58, deep - 1)
func _bench(p: Vector3, a: float) -> void:
	var wd := Mat.surf("wood", 1., Color(.34, .28, .22)); var ir := Mat.surf("rust", 1., Color(.14, .14, .15)); late.xf = Transform3D(Basis(Vector3.UP, a), p)
	for i in 4: late.box(wd, Vector3(-.9, .42, -.22 + i * .12), Vector3(1.8, .04, .10))
	for i in 3: late.box(wd, Vector3(-.9, .55 + i * .13, .27 + i * .02), Vector3(1.8, .10, .035))
	for x: float in [-.75, .75]: late.box(ir, Vector3(x - .03, 0, -.2), Vector3(.06, .42, .06)); late.box(ir, Vector3(x - .03, 0, .24), Vector3(.06, .92, .06)); late.box(ir, Vector3(x - .03, .38, -.2), Vector3(.06, .04, .46))
	late.xf = Transform3D.IDENTITY; add_box(p + Vector3(0, .45, 0), Vector3(1.8, .9, .5), a)

# ---- block types ---------------------------------------------------------------------------------------------
func _cinema() -> void: # lit marquee over the south pavement
	var z := 30.; var x := -9.; var fr := Mat.surf("metal", 1., Color(.25, .2, .2), {"desat": .6}); late.box(fr, Vector3(x, 4.2, z), Vector3(18, 1.7, 3.2)); late.quad(Mat.emissive(Color(1, .9, .7), 1.3), Vector3(x + .3, 4.35, z + 3.22), Vector3(x + 17.7, 4.35, z + 3.22), Vector3(x + 17.7, 5.75, z + 3.22), Vector3(x + .3, 5.75, z + 3.22))
	var ink := Color(.12, .02, .02); add_text(Transform3D(Basis.IDENTITY, Vector3(0, 5.35, z + 3.24)), "PALADIN THEATRE", ink, .55, 15., "Limelight"); add_text(Transform3D(Basis.IDENTITY, Vector3(0, 4.68, z + 3.24)), "LAST TRAIN HOME  ·  8:10  10:30", ink, .34, 15., "Oswald")
	var bulb := Mat.emissive(Color(1, .72, .35), 9.); for i in 36: late.cbox(bulb, Vector3(x + .25 + i * .5, 4.17, z + 3.1), Vector3(.09, .09, .09))
	for i in 3: add_light(Vector3(-6. + i * 6., 3.7, z + 2.), Color(1, .72, .4), 5., 10., "hum" if i == 1 else "")
	_blade(Vector3(0, 11., 30.1), "PALADIN", Color(1, .22, .3)); drips.append([Vector3(0, 4.15, z + 3.2), Basis.IDENTITY, 17.])

func _car_park() -> void:
	_yard(Rect2(-56, 2, 112, 28), Mat.ground()); var wh := Mat.ground(true, Color(.80, .79, .74))
	for i in 17: var x := -48. + i * 6.; for z: float in [5., 20.]: late.quad(wh, Vector3(x, .158, z + 5.), Vector3(x + .12, .158, z + 5.), Vector3(x + .12, .158, z), Vector3(x, .158, z), Color(0, 1, 0))
	for i in 16: for z: float in [7.5, 22.5]: if rng.randf() < .38: parking.append(Transform3D(Basis(Vector3.UP, 0. if z < 10. else PI), Vector3(-45. + i * 6., .15, z)))
	add_fence(Vector3(-55.6, 0, 29.7), Vector3(-10, 0, 29.7)); add_fence(Vector3(10, 0, 29.7), Vector3(55.6, 0, 29.7)); add_fence(Vector3(55.6, 0, 2), Vector3(55.6, 0, 29.7)); add_fence(Vector3(-55.6, 0, 2), Vector3(-55.6, 0, 29.7))
	for x: float in [-38., 0., 38.]: _pole(Vector3(x, KERB, 15))
	var w := Mat.surf("paintedMetal", 1.5, Color(.55, .55, .5), {"desat": .6}); late.box(w, Vector3(10.5, KERB, 24), Vector3(2.4, 2.5, 2.4)); add_box(Vector3(11.7, 1.3, 25.2), Vector3(2.4, 2.6, 2.4)); add_pane(Transform3D(Basis.IDENTITY.scaled(Vector3(1.5, .6, 1)), Vector3(11.7, 1.75, 26.43)), .4, 1.2); add_neon(Transform3D(Basis.IDENTITY, Vector3(11.7, 3.1, 26.5)), "PARK", Color(.2, .6, 1.), .8, 4.)

func _park() -> void:
	_yard(Rect2(-56, -30, 112, 60), Mat.surf("concreteDirty", 3., Color(.40, .40, .40))); var soil := Mat.surf("roof", 2.6, Color(.30, .34, .22), {"desat": .2}); var edge := Mat.surf("stone", 1.6, Color(.8, .8, .8), {"desat": .6})
	for x0: float in [-52., -14., 24.]: for z0: float in [-27., 5.]:
		late.box(edge, Vector3(x0 - .15, KERB, z0 - .15), Vector3(28.3, .22, 22.3)); late.quad(soil, Vector3(x0, .40, z0 + 22), Vector3(x0 + 28, .40, z0 + 22), Vector3(x0 + 28, .40, z0), Vector3(x0, .40, z0)); add_box(Vector3(x0 + 14, .2, z0 + 11), Vector3(28.3, .42, 22.3))
		for i in 4: _tree(Vector3(x0 + 4. + i * 6.7, .38, z0 + rng.randf_range(4, 18)), rng.randf_range(8., 12.))
		_bench(Vector3(x0 + 9, KERB, z0 + (22.7 if z0 < 0 else -.7)), PI if z0 < 0 else 0.); _bench(Vector3(x0 + 19, KERB, z0 + (22.7 if z0 < 0 else -.7)), PI if z0 < 0 else 0.)
	for x: float in [-48., -19., 19., 48.]: _pole(Vector3(x, KERB, 0), Color(1, .78, .5), 11.)
	var st := Mat.surf("stone", 1.8, Color(.62, .62, .6), {"desat": .7}); late.lathe(st, Vector3(0, KERB, 0), PackedVector2Array([Vector2(3.2, 0), Vector2(3.2, .55), Vector2(2.9, .6), Vector2(2.8, .35), Vector2(.7, .35), Vector2(.55, 1.6), Vector2(1.3, 1.9), Vector2(1.2, 2.), Vector2(.3, 1.9), Vector2(.2, 2.7), Vector2(0, 2.8)]), 28); add_box(Vector3(0, .8, 0), Vector3(5, 1.6, 5))

func _gas_station() -> void:
	_yard(Rect2(-56, -16, 112, 46), Mat.ground()); var wh := Mat.surf("plaster", 2., Color(.62, .63, .62), {"desat": .9, "rough_mul": .6}); var red := Mat.surf("plaster", 2., Color(.50, .05, .035), {"desat": .6, "rough_mul": .6})
	late.box(wh, Vector3(-16, 5.0, 4), Vector3(32, .8, 15)); late.box(red, Vector3(-16.05, 5.2, 3.95), Vector3(32.1, .35, 15.1)); var tube := Mat.emissive(Color(.85, .95, 1.), 7.)
	for x: float in [-11., 0., 11.]:
		for z: float in [7.5, 15.5]: late.cbox(tube, Vector3(x, 4.98, z), Vector3(2.4, .05, .5))
		add_light(Vector3(x, 4.5, 11.5), Color(.82, .93, 1.), 14., 18., "flicker" if x > 5. else ""); late.box(wh, Vector3(x - .15, KERB, 11.3), Vector3(.3, 4.9, .3))
		_slab(late, Rect2(x - .8, 7.6, 1.6, 7.8)); add_box(Vector3(x, 1, 11.5), Vector3(1.2, 2, 6.5))
		for z: float in [9., 14.]: late.box(red, Vector3(x - .45, KERB, z - .3), Vector3(.9, 1.7, .6)); late.box(wh, Vector3(x - .4, 1.0, z - .32), Vector3(.8, .6, .64)); late.tube(Mat.surf("leather", 1., Color(.02, .02, .02)), PackedVector3Array([Vector3(x + .46, 1.5, z), Vector3(x + .7, .9, z), Vector3(x + .5, .5, z), Vector3(x + .47, 1.1, z + .1)]), .02, 5)
	_b(-54, -14, -30, -2, 1, [S, N, S, N], {0: {"type": "deli", "sign": "TRI-CITY GAS & SNACKS", "style": "box", "color": Color(1, .85, .5), "light": Color(.86, .96, 1.), "energy": 7.}, 2: {"type": "shutter"}})
	late.tube(wh, PackedVector3Array([Vector3(50, 0, 26), Vector3(50, 8, 26)]), .16, 10); late.box(wh, Vector3(47, 7, 25.7), Vector3(6, 3, .6)); add_box(Vector3(50, 2, 26), Vector3(.4, 4, .4)); for s: float in [-1., 1.]: add_neon(Transform3D(Basis(Vector3.UP, 0. if s > 0 else PI), Vector3(50, 9.1, 26 + s * .34)), "TRI-CITY", Color(1, .25, .1), 1.2, 5.4); add_text(Transform3D(Basis(Vector3.UP, 0. if s > 0 else PI), Vector3(50, 7.7, 26 + s * .34)), "REGULAR 1.09", Color(.05, .05, .05), .6, 5.)
	for q: Vector3 in [Vector3(30, .15, 22), Vector3(-34, .15, 6), Vector3(36, .15, -6)]: parking.append(Transform3D(Basis(Vector3.UP, 1.2 + q.x * .01), q))
	_pole(Vector3(40, KERB, -8))

func _site() -> void: # steel going up behind a plywood fence
	_yard(Rect2(-56, 0, 112, 30), Mat.surf("concreteDirty", 3., Color(.34, .30, .26))); var st := Mat.surf("rust", 1.4, Color(.55, .34, .24)); var ply := Mat.surf("wood", 1.5, Color(.28, .38, .33)); var slab := Mat.surf("concrete", 2.5, Color(.6, .6, .58))
	for f in 5:
		var y := KERB + f * 3.6
		if f > 0: for x in 6: late.box(st, Vector3(-30.2 + x * 12, y - .4, 4), Vector3(.35, .4, 20)); 
		if f > 0: for z in 3: late.box(st, Vector3(-30, y - .4, 4 + z * 9.8), Vector3(60, .4, .35))
		if f > 0 and f < 4: late.box(slab, Vector3(-30, y, 4), Vector3(60 - f * 12, .18, 20))
		for x in 6: for z in 3: if f < 4 or x < 3: late.box(st, Vector3(-30.2 + x * 12, y, 3.9 + z * 9.8), Vector3(.38, 3.6, .38)); if f == 0: add_box(Vector3(-30 + x * 12, 1.8, 4.1 + z * 9.8), Vector3(.4, 3.6, .4))
	for r: Array in [[Vector3(-56, KERB, 29.7), Vector3(112, 2.5, .08)], [Vector3(-56, KERB, 0), Vector3(.08, 2.5, 29.7)], [Vector3(55.9, KERB, 0), Vector3(.08, 2.5, 29.7)]]: late.box(ply, r[0], r[1]); add_box(r[0] + r[1] * .5, r[1] + Vector3(.1, 0, .1))
	for i in 26: add_poster(Transform3D(Basis.IDENTITY, Vector3(-52. + i * 4.1 + rng.randf(), 1.5, 29.80)), rng.randi() % 8, 1.1)
	_yard_flood(Vector3(44, 0, 6), Vector3(0, 6, 14)); for x: float in [-20., 4., 28.]: add_light(Vector3(x, 6.6, 14), Color(1, .8, .5), 5., 13., "flicker" if x == 4. else ""); late.cbox(Mat.emissive(Color(1, .8, .5), 12.), Vector3(x, 6.9, 14), Vector3(.12, .16, .12))
	add_text(Transform3D(Basis.IDENTITY, Vector3(0, 2.25, 29.80)), "MARCHETTI BROS CONSTRUCTION  ·  POST NO BILLS", Color(.8, .78, .7), .34, 24.)

func _court() -> void:
	_yard(Rect2(-56, 0, 112, 30), Mat.surf("concreteDirty", 3., Color(.36, .37, .38))); var wh := Mat.ground(true, Color(.80, .79, .74)); var ir := Mat.surf("rust", 1., Color(.35, .33, .32))
	for r: Rect2 in [Rect2(-14, 4, 28, .1), Rect2(-14, 26, 28, .1), Rect2(-14, 4, .1, 22), Rect2(14, 4, .1, 22), Rect2(0, 4, .1, 22), Rect2(-14, 12.5, 6, .1), Rect2(-14, 17.5, 6, .1), Rect2(8, 12.5, 6, .1), Rect2(8, 17.5, 6, .1)]: late.quad(wh, Vector3(r.position.x, .158, r.end.y), Vector3(r.end.x, .158, r.end.y), Vector3(r.end.x, .158, r.position.y), Vector3(r.position.x, .158, r.position.y), Color(0, 1, 0))
	for s: float in [-1., 1.]:
		var p := Vector3(s * 15.2, KERB, 15); late.tube(ir, PackedVector3Array([p, p + Vector3(0, 3, 0), p + Vector3(-s * 1., 3.4, 0)]), .07, 8); late.cbox(Mat.surf("paintedMetal", 1.2, Color(.7, .7, .68), {"desat": .8}), p + Vector3(-s * 1.05, 3.5, 0), Vector3(.06, 1.05, 1.8)); var ring := PackedVector3Array(); for i in 13: ring.append(p + Vector3(-s * 1.36 + cos(i * TAU / 12) * .23, 3.1, sin(i * TAU / 12) * .23)); 
		late.tube(Mat.surf("rust", .6, Color(.8, .3, .12)), ring, .015, 5); add_box(p + Vector3(0, 1.5, 0), Vector3(.2, 3, .2)); add_fence(Vector3(s * 20, 0, 1), Vector3(s * 20, 0, 29.6)); _pole(Vector3(s * 21., KERB, 15), Color(.8, .92, 1.), 17.)
		for i in 3: _tree(Vector3(s * (28. + i * 9.), KERB, rng.randf_range(8, 22)), rng.randf_range(7., 10.)); _bench(Vector3(s * (32. + i * 8.), KERB, 27.5), 0.)
	add_fence(Vector3(-20, 0, 29.6), Vector3(-3, 0, 29.6)); add_fence(Vector3(3, 0, 29.6), Vector3(20, 0, 29.6))

func _towers() -> void: # housing project: two slabs in a wet plaza
	_yard(Rect2(-56, -30, 112, 60), Mat.surf("concreteDirty", 3., Color(.38, .38, .39)))
	_b(-46, -20, -8, -2, 13, [S, S, S, S], {0: {"type": "stoop"}, 1: {"type": "stoop"}, 2: {"type": "shutter"}, 3: {"type": "shutter"}}); _b(10, 2, 48, 20, 15, [S, S, S, S], {0: {"type": "stoop"}, 1: {"type": "stoop"}, 2: {"type": "shutter"}, 3: {"type": "shutter"}})
	for i in 7: _tree(Vector3(-50. + i * 8., KERB, 14. + rng.randf_range(-6, 8)), rng.randf_range(8., 12.)); if i < 5: _tree(Vector3(8. + i * 9.5, KERB, -16. + rng.randf_range(-7, 7)), rng.randf_range(8., 12.))
	for q: Vector3 in [Vector3(-30, KERB, 6), Vector3(0, KERB, 0), Vector3(30, KERB, -6), Vector3(-4, KERB, 24), Vector3(2, KERB, -26)]: _pole(q, Color(1, .72, .4), 12.)
	for i in 4: _bench(Vector3(-40. + i * 9., KERB, 9.), PI)
