class_name Block extends Place
## Builds one of the generated block types around its own centre. City copies the result and slides the copies about.
const KINDS := 13
const ALL := 16 # and three that stand in one place only: 13 is the block of the precinct, 14 that of the bank, 15 the muddy lot
const LIKE := {13: 12, 14: 2}
const S := "street"
const N := ""
const SHOPS := {
	"mixed": [{"type": "shutter"}, {"type": "deli", "sign": "CORNER FRUIT & DELI", "style": "box", "color": Color(.92, .90, .78), "awning": true, "light": Color(.86, .96, 1.), "energy": 6.}, {"type": "stoop"}, {"type": "shutter"}, {"type": "liquor", "sign": "HALSTED LIQUORS", "color": Color(1, .2, .1), "light": Color(1, .9, .7)}, {"type": "stoop"}, {"type": "shutter", "sign": "BENNY'S HARDWARE", "style": "painted", "color": Color(.75, .7, .55)}],
	"neon": [{"type": "bar", "sign": "THE LANTERN", "color": Color(1, .45, .1), "light": Color(1, .5, .25), "energy": 3.}, {"type": "deli", "sign": "GOLDEN DUCK", "color": Color(1, .72, .1), "light": Color(1, .8, .55), "font": "Limelight"}, {"type": "bar", "sign": "POOL HALL", "color": Color(.15, 1., .55), "light": Color(.7, 1., .75), "energy": 3.}, {"type": "pawn", "sign": "CASH 4 GOLD", "color": Color(1, .85, .2), "flicker": true, "light": Color(.9, .95, 1.)}, {"type": "bar", "sign": "BLUE NOTE LOUNGE", "color": Color(.2, .5, 1.), "light": Color(.6, .5, 1.), "energy": 3.}, {"type": "diner", "sign": "24 HR DINER", "color": Color(1, .15, .3), "light": Color(1, .86, .66), "energy": 7.}],
	"homes": [{"type": "stoop"}, {"type": "stoop"}, {"type": "stoop"}, {"type": "laundry", "sign": "WASH & FOLD", "color": Color(.3, .9, 1.), "light": Color(.8, .95, 1.), "energy": 5.}, {"type": "stoop"}],
	"works": [{"type": "shutter"}, {"type": "shutter", "sign": "ATLAS COLD STORAGE", "style": "painted", "color": Color(.7, .72, .7)}, {"type": "shutter"}, {"type": "shutter", "sign": "HUDSON FREIGHT CO", "style": "painted", "color": Color(.75, .6, .4)}],
	"market": [{"type": "deli", "sign": "LA PALMA GROCERY", "style": "box", "color": Color(.95, .8, .3), "awning": true, "light": Color(1, .95, .8), "energy": 6.}, {"type": "laundry", "sign": "SPIN CYCLE", "color": Color(.4, 1., .8), "light": Color(.8, .95, 1.), "energy": 5.}, {"type": "shutter"}, {"type": "deli", "sign": "FISH MARKET", "style": "box", "color": Color(.6, .85, 1.), "awning": true, "light": Color(.85, .95, 1.), "energy": 5.}, {"type": "stoop"}, {"type": "liquor", "sign": "ELDRIDGE WINES", "color": Color(.9, .2, .5), "light": Color(1, .88, .7)}],
}
var places: Array[Dictionary] = []; var people: Array[Dictionary] = [] # things to do and people hanging about, see Alleys and Jobs
var gap_s := INF; var gap_n := INF # x of the alley through the south and the north row
var shop_list: Array; var shop_i := 0; var lo := 4; var hi := 6; var kind := 0

func pick() -> Dictionary: shop_i += 1; return shop_list[shop_i % shop_list.size()]
func _fl() -> int: return rng.randi_range(lo, hi)

func make(k: int) -> void:
	kind = k; var like: int = LIKE.get(k, k); open_site(400 + k * 31); merge = Kit.new(); bseed = 1000 + k * 60; shop_list = SHOPS[["mixed", "neon", "homes", "works", "mixed", "homes", "mixed", "works", "homes", "homes", "market", "market", "neon"][mini(like, 12)]]
	if Alleys.MOUTHS.has(like): gap_s = Alleys.MOUTHS[like][0]; gap_n = Alleys.MOUTHS[like][1]
	match k:
		0: _full()
		1: lo = 4; hi = 5; _full(); _cinema()
		2: lo = 4; hi = 5; _full()
		3: lo = 3; hi = 4; _full(24.)
		4: _north(); _sides(-16, 2); _car_park(); Alleys.place(self, "race", Vector3(0., KERB, 11.4), PI)
		5: _park()
		6: gap_n = 14.; _north(); _yard(Rect2(gap_n - 4., -30, 8, 14), Mat.ground()); _gas_station(); Alleys._mouth(self, gap_n, -1.); Alleys.place(self, "food", Vector3(-42., KERB, .4))
		7: _north(); _sides(-16, 0); _site()
		8: _north(); _sides(-16, 0); _court()
		9: _towers(); Alleys.place(self, "dice", Vector3(-13., KERB, 4.4)); Alleys.fire(self, Vector3(-15.4, KERB, 5.6)); Alleys.people(self, Vector3(-13., KERB, 4.4), 4, 1.7, .6, 3.6)
		10: lo = 8; hi = 12; _full(20.)
		11: _full()
		13: lo = 4; hi = 6; _full(); _blade(Vector3(-24.4, 12.5, 30.1), "HOTEL", Color(1, .3, .12))
		14: lo = 4; hi = 5; _full()
		15: _derby()
		12: lo = 6; hi = 8; _full(); _blade(Vector3(-24.4, 12.5, 30.1), "HOTEL", Color(1, .3, .12)); _scaffold(Vector3(12, KERB, 28.4), 16.)
	_kerbs(); _flush(); merge = null
	for d in drips: static_root.add_child(Weather.make_drip(d))
	for s in steam_spots: static_root.add_child(Weather.make_steam(s, .8))

## A copy that can be placed in the world, with its flickering lamps listed.
func copy() -> Node3D:
	Swing.beat()
	var n := Node3D.new(); var sr := static_root.duplicate(); n.add_child(sr); n.add_child(phys.duplicate()); var fx: Array[Dictionary] = []
	for e in lights: if e.fx != "": fx.append({"l": sr.get_child(e.l.get_index()), "e": e.e, "fx": e.fx, "s": e.s, "m": e.m, "me": e.me})
	for t in bins: var d := Dumpster.new(); d.transform = t; n.add_child(d) # each copy has lids of its own
	n.set_meta("fx", fx); return n

# ---- pieces ------------------------------------------------------------------------------------------------
func _line(a: float, b: float, wide: float, put: Callable) -> void:
	if wide <= 0.: _row(a, b, func(x, y, _f): put.call(x, y, _fl())); return
	var n := maxi(1, roundi((b - a) / wide)); for i in n: put.call(lerpf(a, b, float(i) / n), lerpf(a, b, float(i + 1) / n), _fl())
## A row of houses, with the alley left out of it.
func _split(gap: float, wide: float, put: Callable) -> void:
	if gap == INF: _line(-56, 56, wide, put); return
	var s := gap == gap_s
	if (kind == 14 and s) or (kind == 13 and not s): # a house of its own in the longer half
		var hl := [0]; var x0 := Halls.BANK_X if kind == 14 else Halls.STATION_X - Halls.WIDE; var x1 := x0 + Halls.WIDE; var west := gap > x1
		var a0 := -56. if west else gap + 4.; var a1 := gap - 4. if west else 56.
		if west: _line(a0, x0, wide, func(a, b, f): put.call(a, b, f)); _line(x1, a1, wide, func(a, b, f): hl[0] = f; put.call(a, b, f)); _line(gap + 4., 56, wide, func(a, b, f): put.call(a, b, hl[0]))
		else: _line(-56, gap - 4., wide, func(a, b, f): hl[0] = f; put.call(a, b, f)); var first := [true]; _line(a0, x0, wide, func(a, b, f): put.call(a, b, hl[0] if first[0] else f); first[0] = false); _line(x1, a1, wide, func(a, b, f): put.call(a, b, f))
		if kind == 14: Halls.build_bank(self)
		else: _b(x0, -30, x1, -16, 3, ["alley", S, N, N], {1: {"type": "station", "sign": "7TH PRECINCT", "style": "box", "color": Color(.86, .92, .82), "ink": Color(.03, .07, .14), "glass": [4.5, 19.5], "door": 11.4, "frame": Color(.16, .22, .20)}, "hollow": true})
		return
	var last := [0]; var right := [true] # both sides of the alley are the same height, so it can be jumped either way
	_line(-56, gap - 4., wide, func(a, b, f): last[0] = f; put.call(a, b, f))
	_line(gap + 4., 56, wide, func(a, b, f): put.call(a, b, last[0] if right[0] else f); right[0] = false)
func _end(x: float, gap: float, side: float) -> String: return S if x * side > 55. else ("alley" if absf(x - gap + side * 4.) < .1 else N)
func _south(wide := 0.) -> void: _split(gap_s, wide, func(a, b, f): _b(a, 16, b, 30, f, [S, N if gap_s == INF else "alley", _end(b, gap_s, 1.), _end(a, gap_s, -1.)], {0: pick(), 2: {"type": "shutter"}, 3: {"type": "shutter"}}))
func _north(wide := 0.) -> void: _split(gap_n, wide, func(a, b, f): _b(a, -30, b, -16, f, ["alley" if gap_n != INF or kind in [4, 6, 7, 8] else N, S, _end(b, gap_n, 1.), _end(a, gap_n, -1.)], {1: pick(), 2: {"type": "shutter"}, 3: {"type": "shutter"}}))
func _sides(z0 := -16., z1 := 16., wide := 0.) -> void:
	var open := "alley" if z1 < 16. else N; var inner := "alley" if gap_s != INF or z1 < 16. else N
	_line(z0, z1, wide, func(a, b, f): _b(42, a, 56, b, f, [open, N, S, inner], {2: pick()})); _line(z0, z1, wide, func(a, b, f): _b(-56, a, -42, b, f, [open, N, inner, S], {3: pick()}))
func _full(wide := 0.) -> void: _south(wide); _north(wide); _sides(-16., 16., wide); Alleys.build(self)

## Pavement, lamps, meters, rubbish and parking on all four sides.
func _kerbs() -> void:
	for r: Rect2 in [Rect2(-60, 30, 120, 4), Rect2(-60, -34, 120, 4), Rect2(-60, -30, 4, 60), Rect2(56, -30, 4, 60)]: _slab(late, r)
	var y := KERB; var dud := rng.randi() % 10; var i := 0
	for s: float in [-1., 1.]:
		var gap := gap_s if s > 0. else gap_n
		for x: float in [-42., 0., 42.]: _lamp(Vector3(x + s * 6., y, s * 33.4), Vector3(0, 0, s), 0 if i == dud else (2 if i == dud + 1 else 1)); i += 1
		for z: float in [-15., 15.]: _lamp(Vector3(s * 59.4, y, z), Vector3(s, 0, 0), 0 if i == dud else 1); i += 1
		for m in 14: if rng.randf() < .8 and absf(-48. + m * 7. + s - 2.9 * s - gap) > 4.6: _meter(Vector3(-48. + m * 7. + s - 2.9 * s, y, s * 33.55)) # one at the nose of each space
		for q in 3:
			var c := Vector3(rng.randf_range(-50, 50), y, s * 30.9); if absf(c.x - gap) < 7.: c.x += 14. * signf(-gap)
			for b in rng.randi_range(3, 7): add_model("trashbag", Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * rng.randf_range(1.0, 1.55)), c + Vector3(rng.randf_range(-.9, .9), 0. if b < 5 else .42, rng.randf_range(-.35, .35))))
			if rng.randf() < .6: add_model("cardboard_box_01", Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * 1.3), c + Vector3(1.2, 0, s * .4)))
			if rng.randf() < .5: add_model("metal_trash_can", Transform3D(Basis(Vector3.UP, rng.randf() * TAU), c + Vector3(-1.7, 0, 0)))
		var h := Vector3(rng.randf_range(-45, 45), y, s * 33.2); if absf(h.x - gap) < 5.: h.x += 10. * signf(-gap)
		add_model("fire_hydrant", Transform3D(Basis.IDENTITY, h + Vector3(.30, 0, 0)), "new"); add_box(h + Vector3(0, .4, 0), Vector3(.3, .8, .3))
		if rng.randf() < .6: _mailbox(Vector3(s * 52., y, s * 33.0))
		for bx: float in [-54.5, 20.]: if absf(bx * s - gap) > 4.6: Props.basket(self, Vector3(bx * s, y, s * 33.0))
		for n in 3: _newsbox(Vector3(s * -51. + n * .55, y, s * 33.2), PI if s < 0 else 0., [Color(.55, .08, .06), Color(.08, .2, .42), Color(.7, .5, .08)][n])
		var tee := Mat.ground(true, Color(.74, .73, .69))
		for m in 15: var x := -51.5 + m * 7. + s; for q: Array in [[.05, 34.95, 36.4], [.45, 36.4, 36.5]]: late.quad(tee, Vector3(x - q[0], .012, maxf(s * q[1], s * q[2])), Vector3(x + q[0], .012, maxf(s * q[1], s * q[2])), Vector3(x + q[0], .012, minf(s * q[1], s * q[2])), Vector3(x - q[0], .012, minf(s * q[1], s * q[2])), Color(0, 1, 0))
		for x in range(-48, 49, 7): if rng.randf() < .30 and absf(x + s - gap) > 7.: parking.append(Transform3D(Basis(Vector3.UP, PI / 2 * s), Vector3(x + s, 0, s * 35.25)))
		for z: float in [-21., -14., -7., 0., 7., 14.]: if rng.randf() < .26: parking.append(Transform3D(Basis(Vector3.UP, PI if s > 0 else 0.), Vector3(s * 61.25, 0, z)))

func _yard(r: Rect2, mat: Material, y := .152) -> void:
	late.quad(mat, Vector3(r.position.x, y, r.end.y), Vector3(r.end.x, y, r.end.y), Vector3(r.end.x, y, r.position.y), Vector3(r.position.x, y, r.position.y), Color(.15, 1, 0) if mat == Mat.ground() else Color.WHITE); add_box(Vector3(r.get_center().x, KERB * .5, r.get_center().y), Vector3(r.size.x, KERB, r.size.y))
func _pole(p: Vector3, col := Color(1, .74, .42), e := 34.) -> void:
	late.tube(Mat.surf("rust", 1.5, Color(.5, .45, .4), {"metal": .5}), PackedVector3Array([p, p + Vector3(0, 6.4, 0)]), .08, 8); late.rbox(Props.steel(Color(.25, .25, .26)), p + Vector3(-.34, 6.40, -.22), Vector3(.68, .16, .44), .04); late.rbox(Mat.emissive(col, 9.), p + Vector3(-.27, 6.385, -.16), Vector3(.54, .03, .32), .01); late.lathe(Props.steel(Color(.3, .3, .3)), p, PackedVector2Array([Vector2(.17, 0), Vector2(.17, .05), Vector2(.09, .07)]), 12); add_light(p + Vector3(0, 5.6, 0), col, e, 28.); add_box(p + Vector3(0, 2, 0), Vector3(.2, 4, .2))

## Bare winter tree.
func _tree(p: Vector3, h: float) -> void:
	var bark := Mat.surf("wood", 1.1, Color(.20, .18, .16), {"desat": .7}); var top := p + Vector3(rng.randf_range(-.3, .3), h * .42, rng.randf_range(-.3, .3)); late.tube(bark, PackedVector3Array([p, p.lerp(top, .5) + Vector3(rng.randf_range(-.1, .1), 0, 0), top]), h * .028, 7, Color.WHITE, h * .018); add_box(p + Vector3(0, 1.2, 0), Vector3(.35, 2.4, .35)); _limb(bark, top, Vector3.UP, h * .30, h * .016, 3)
func _limb(m: Material, p: Vector3, dir: Vector3, l: float, r: float, deep: int) -> void:
	for i in 3 if deep > 1 else 2:
		var d := (dir + Vector3(rng.randf_range(-1, 1), rng.randf_range(-.15, .5), rng.randf_range(-1, 1)) * .85).normalized(); var e := p + d * l * rng.randf_range(.7, 1.15); late.tube(m, PackedVector3Array([p, p.lerp(e, .5) + Vector3(0, l * .06, 0), e]), r, 4, Color.WHITE, r * .55); if deep > 1: _limb(m, e, d, l * .68, r * .58, deep - 1)
func _bench(p: Vector3, a: float) -> void:
	var wd := Mat.surf("wood", 1., Color(.34, .28, .22)); var ir := Mat.surf("rust", 1., Color(.14, .14, .15)); late.xf = Transform3D(Basis(Vector3.UP, a), p)
	for i in 4: late.rbox(wd, Vector3(-.9, .42, -.22 + i * .12), Vector3(1.8, .04, .10), .009)
	for i in 3: late.rbox(wd, Vector3(-.9, .55 + i * .13, .27 + i * .02), Vector3(1.8, .10, .035), .009)
	for x: float in [-.75, .75]: late.rbox(ir, Vector3(x - .03, 0, -.2), Vector3(.06, .42, .06), .009); late.rbox(ir, Vector3(x - .03, 0, .24), Vector3(.06, .92, .06), .009); late.rbox(ir, Vector3(x - .03, .38, -.2), Vector3(.06, .04, .46), .009)
	late.xf = Transform3D.IDENTITY; add_box(p + Vector3(0, .45, 0), Vector3(1.8, .9, .5), a)

# ---- block types ---------------------------------------------------------------------------------------------
func _cinema() -> void: # lit marquee over the south pavement
	var z := 30.; var x := -9.; var fr := Mat.surf("metal", 1., Color(.25, .2, .2), {"desat": .6}); late.box(fr, Vector3(x, 4.2, z), Vector3(18, 1.7, 3.2)); late.quad(Mat.emissive(Color(1, .9, .7), 1.3), Vector3(x + .3, 4.35, z + 3.22), Vector3(x + 17.7, 4.35, z + 3.22), Vector3(x + 17.7, 5.75, z + 3.22), Vector3(x + .3, 5.75, z + 3.22))
	var ink := Color(.12, .02, .02); add_text(Transform3D(Basis.IDENTITY, Vector3(0, 5.35, z + 3.24)), "PALADIN THEATRE", ink, .55, 15., "Limelight"); add_text(Transform3D(Basis.IDENTITY, Vector3(0, 4.68, z + 3.24)), "LAST TRAIN HOME  ·  8:10  10:30", ink, .34, 15., "Oswald")
	var bulb := Mat.emissive(Color(1, .72, .35), 9.); for i in 36: late.cbox(bulb, Vector3(x + .25 + i * .5, 4.17, z + 3.1), Vector3(.09, .09, .09))
	for i in 3: add_light(Vector3(-6. + i * 6., 3.7, z + 2.), Color(1, .72, .4), 5., 10., "hum" if i == 1 else "")
	_blade(Vector3(0, 11., 30.1), "PALADIN", Color(1, .22, .3)); drips.append([Vector3(0, 4.15, z + 3.2), Basis.IDENTITY, 17.])

## A row of parking stalls. Noses stand at z = head; dir is the way out of the stall. ok says which places are open, fill how many are taken.
const STALL := 2.75; const DEEP := 5.2
func _stalls(wh: Material, x0: float, n: int, head: float, dir: float, ok: Callable, fill: float) -> void:
	for i in n + 1:
		var x := x0 + i * STALL; var l: bool = i > 0 and ok.call(x - STALL * .5); var r: bool = i < n and ok.call(x + STALL * .5); if not l and not r: continue
		var z0 := minf(head, head + dir * DEEP); late.quad(wh, Vector3(x - .05, .158, z0 + DEEP), Vector3(x + .05, .158, z0 + DEEP), Vector3(x + .05, .158, z0), Vector3(x - .05, .158, z0), Color(0, 1, 0))
		if not r: continue
		late.rbox(Mat.surf("concrete", 1.2, Color(.62, .61, .58)), Vector3(x + STALL * .5 - .85, KERB, head + dir * .55 - .08), Vector3(1.7, .11, .16), .03) # wheel stop
		if rng.randf() < fill * (1.35 if absf(x) < 32. else .6): parking.append(Transform3D(Basis(Vector3.UP, 0. if dir > 0. else PI), Vector3(x + STALL * .5, .15, head + dir * (DEEP * .5 + .25))))
func _car_park() -> void:
	_yard(Rect2(-56, 2, 112, 28), Mat.ground()); _yard(Rect2(-42, -16, 84, 18), Mat.ground()); var wh := Mat.ground(true, Color(.80, .79, .74))
	# five rows of 2.75 m stalls with 5 to 6 m aisles between them, and a way through the middle from the gate to the back
	_stalls(wh, -41.25, 30, -14.8, 1., func(_x: float) -> bool: return true, .10)
	_stalls(wh, -41.25, 30, 1.2, -1., func(x: float) -> bool: return absf(x) > 6., .11)
	_stalls(wh, -55., 40, 3., 1., func(x: float) -> bool: return absf(x) > 7., .14)
	for sx: float in [-1., 1.]: # planted strip between the front and the back of the lot
		late.rbox(Mat.surf("stone", 1.6, Color(.8, .8, .8), {"desat": .6}), Vector3(minf(sx * 7.4, sx * 41.), KERB, 1.35), Vector3(33.6, .20, 1.45), .04); late.quad(Mat.surf("roof", 2.6, Color(.30, .34, .22), {"desat": .2}), Vector3(minf(sx * 7.6, sx * 40.8), .356, 2.65), Vector3(maxf(sx * 7.6, sx * 40.8), .356, 2.65), Vector3(maxf(sx * 7.6, sx * 40.8), .356, 1.5), Vector3(minf(sx * 7.6, sx * 40.8), .356, 1.5))
		add_box(Vector3(sx * 24.2, .25, 2.07), Vector3(33.6, .4, 1.45)); for i in 3: _tree(Vector3(sx * (12. + i * 13.), KERB, 2.05), rng.randf_range(6., 8.5))
	_stalls(wh, -55., 40, 19.4, -1., func(x: float) -> bool: return absf(x) > 7., .13)
	_stalls(wh, -55., 40, 19.4, 1., func(x: float) -> bool: return x < -7. or x > 17., .13)
	for x: float in [-55., -8.25, 8.25, 55.]: late.quad(wh, Vector3(x - .05, .158, 19.46), Vector3(x + .05, .158, 19.46), Vector3(x + .05, .158, 19.34), Vector3(x - .05, .158, 19.34), Color(0, 1, 0))
	add_fence(Vector3(-55.6, 0, 29.7), Vector3(-10, 0, 29.7)); add_fence(Vector3(10, 0, 29.7), Vector3(55.6, 0, 29.7)); add_fence(Vector3(55.6, 0, 2), Vector3(55.6, 0, 29.7)); add_fence(Vector3(-55.6, 0, 2), Vector3(-55.6, 0, 29.7))
	for q: Vector3 in [Vector3(-38.5, KERB, 19.4), Vector3(-19.25, KERB, 19.4), Vector3(19.25, KERB, 19.4), Vector3(-20, KERB, -15.4), Vector3(20, KERB, -15.4), Vector3(38.5, KERB, 19.4)]: _pole(q); late.rbox(Mat.surf("concrete", 1.5, Color(.6, .6, .58)), q + Vector3(-.3, 0, -.3), Vector3(.6, .75, .6), .04)
	Props.booth(self, Props.at(Vector3(11.9, KERB, 25.0))); Props.rate_board(self, Props.at(Vector3(14.6, KERB, 28.9))); Props.gate(self, Vector3(9.6, KERB, 28.6)); add_neon(Transform3D(Basis.IDENTITY, Vector3(11.9, 3.35, 26.4)), "PARK", Color(.2, .6, 1.), .8, 4.)

func _park() -> void:
	_yard(Rect2(-56, -30, 112, 60), Mat.surf("concreteDirty", 3., Color(.40, .40, .40))); var soil := Mat.surf("roof", 2.6, Color(.30, .34, .22), {"desat": .2}); var edge := Mat.surf("stone", 1.6, Color(.8, .8, .8), {"desat": .6})
	for x0: float in [-52., -14., 24.]: for z0: float in [-27., 5.]:
		late.box(edge, Vector3(x0 - .15, KERB, z0 - .15), Vector3(28.3, .22, 22.3)); late.quad(soil, Vector3(x0, .40, z0 + 22), Vector3(x0 + 28, .40, z0 + 22), Vector3(x0 + 28, .40, z0), Vector3(x0, .40, z0)); add_box(Vector3(x0 + 14, .2, z0 + 11), Vector3(28.3, .42, 22.3))
		for i in 4: _tree(Vector3(x0 + 4. + i * 6.7, .38, z0 + rng.randf_range(4, 18)), rng.randf_range(8., 12.))
		_bench(Vector3(x0 + 9, KERB, z0 + (22.7 if z0 < 0 else -.7)), PI if z0 < 0 else 0.); _bench(Vector3(x0 + 19, KERB, z0 + (22.7 if z0 < 0 else -.7)), PI if z0 < 0 else 0.)
	for x: float in [-48., -19., 19., 48.]: _pole(Vector3(x, KERB, 0), Color(1, .78, .5), 20.)
	var st := Mat.surf("stone", 1.8, Color(.62, .62, .6), {"desat": .7}); late.lathe(st, Vector3(0, KERB, 0), PackedVector2Array([Vector2(3.2, 0), Vector2(3.2, .55), Vector2(2.9, .6), Vector2(2.8, .35), Vector2(.7, .35), Vector2(.55, 1.6), Vector2(1.3, 1.9), Vector2(1.2, 2.), Vector2(.3, 1.9), Vector2(.2, 2.7), Vector2(0, 2.8)]), 28); add_box(Vector3(0, .8, 0), Vector3(5, 1.6, 5))

func _gas_station() -> void:
	_yard(Rect2(-56, -16, 112, 46), Mat.ground()); var y := KERB
	late.quad(Mat.surf("concreteDirty", 3.4, Color(.46, .46, .45), {"desat": .7}), Vector3(-17, .156, 20), Vector3(17, .156, 20), Vector3(17, .156, 3), Vector3(-17, .156, 3)) # concrete apron
	Props.canopy(self, Rect2(-16, 4, 32, 15), 5.0)
	for x: float in [-11., 0., 11.]: Props.island(self, x, 7.3, 15.7); add_light(Vector3(x, 4.5, 11.5), Color(.84, .93, 1.), 15., 17., "flicker" if x > 5. else "")
	_b(-54, -14, -30, -2, 1, [S, N, S, N], {0: {"type": "deli", "sign": "TRI-CITY GAS & SNACKS", "style": "box", "color": Color(1, .85, .5), "light": Color(.86, .96, 1.), "energy": 7.}, 2: {"type": "shutter"}})
	var z := -1.45; Props.ice_box(self, Props.at(Vector3(-31.5, y, z))); Props.vending(self, Props.at(Vector3(-33.6, y, z))); Props.propane(self, Props.at(Vector3(-37.0, y, z))); for i in 2: Props.newsbox(self, Props.at(Vector3(-29.8 + i * .55, y, z)), [Color(.55, .08, .06), Color(.08, .2, .42)][i])
	for x: float in [-28., -24.6, -39., -42.4]: Props.bollard(self, Vector3(x, y, -.4))
	Props.air(self, Props.at(Vector3(24., y, -3.), -.5)); Props.tank_lids(self, Vector3(20.5, .156, 9.)); Props.price_sign(self, Vector3(49, y, 26))
	for i in 4: add_model("old_tyre", Transform3D(Basis(Vector3.RIGHT, PI / 2), Vector3(-44.5, y + .09 + i * .165, -1.4)))
	var wh := Mat.ground(true, Color(.80, .79, .74)) # customer parking along both ends
	for e: float in [-1., 1.]:
		for i in 6: var lz := 4. + i * STALL; late.quad(wh, Vector3(minf(e * 54., e * 48.8), .158, lz + .05), Vector3(maxf(e * 54., e * 48.8), .158, lz + .05), Vector3(maxf(e * 54., e * 48.8), .158, lz - .05), Vector3(minf(e * 54., e * 48.8), .158, lz - .05), Color(0, 1, 0))
		for i in 5: if rng.randf() < .4: parking.append(Transform3D(Basis(Vector3.UP, -PI / 2 * e), Vector3(e * 51.2, .15, 4. + (i + .5) * STALL)))
	_pole(Vector3(40, KERB, -8)); _pole(Vector3(-46, KERB, 24))

func _site() -> void: # steel going up behind a plywood fence
	_yard(Rect2(-56, 0, 112, 30), Mat.surf("concreteDirty", 3., Color(.34, .30, .26))); _site_back(); var st := Mat.surf("rust", 1.4, Color(.55, .34, .24)); var ply := Mat.surf("wood", 1.5, Color(.28, .38, .33)); var slab := Mat.surf("concrete", 2.5, Color(.6, .6, .58))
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

## Behind the steel: the site office, pipe and beam stacks, a heap of dug-out earth and a skip.
func _site_back() -> void:
	_yard(Rect2(-42, -16, 84, 16), Mat.surf("concreteDirty", 3., Color(.34, .30, .26))); var y := KERB; var st := Mat.surf("rust", 1.4, Color(.50, .33, .24)); var pipe := Mat.surf("concrete", 2., Color(.6, .6, .58)); var wood := Mat.surf("wood", 1.4, Color(.62, .50, .36))
	for q: Array in [[-34., Color(.42, .42, .38)], [-22.5, Color(.16, .24, .30)]]: # two site cabins
		var c := Mat.surf("corrugated", 2., q[1], {"desat": .7}); late.rbox(c, Vector3(q[0], y + .35, -14.6), Vector3(9.4, 2.7, 3.), .06); late.rbox(Props.steel(Color(.3, .3, .3)), Vector3(q[0] - .1, y + 3.05, -14.7), Vector3(9.6, .12, 3.2), .03); late.rbox(Props.rubber(), Vector3(q[0] + .3, y, -14.2), Vector3(8.8, .36, 2.2), .02)
		for x: float in [1.2, 6.2]: late.rbox(Props.white(), Vector3(q[0] + x, y + 1.35, -11.62), Vector3(1.7, 1.05, .05), .01); late.quad(Mat.emissive(Color(1, .84, .58), 1.6 if x < 2. else .08), Vector3(q[0] + x + .07, y + 1.42, -11.565), Vector3(q[0] + x + 1.63, y + 1.42, -11.565), Vector3(q[0] + x + 1.63, y + 2.33, -11.565), Vector3(q[0] + x + .07, y + 2.33, -11.565))
		late.rbox(Props.enamel(Color(.14, .16, .15)), Vector3(q[0] + 3.9, y + .4, -11.62), Vector3(.95, 2.1, .06), .012); for i in 2: late.rbox(wood, Vector3(q[0] + 3.8, y, -11.6 + i * .3), Vector3(1.15, .36 - i * .18, .32), .01)
		add_box(Vector3(q[0] + 4.7, 1.7, -13.1), Vector3(9.4, 3.2, 3.))
	add_light(Vector3(-23.5, 3.4, -10.), Color(1, .8, .5), 4., 11.)
	for row in 3: for i in 5 - row: late.xf = Transform3D(Basis(Vector3.BACK, PI / 2), Vector3(4., y + .45 + row * .78, -13.5 + (i + row * .5) * .92)); late.lathe(pipe, Vector3.ZERO, PackedVector2Array([Vector2(.34, -3.), Vector2(.45, -3.), Vector2(.45, 3.), Vector2(.34, 3.), Vector2(.34, -3.)]), 18)
	late.xf = Transform3D.IDENTITY; add_box(Vector3(4., 1.1, -11.7), Vector3(6., 2.1, 4.6))
	for i in 12: late.box(st, Vector3(11., y + .12 + (i / 4) * .34, -13.6 + (i % 4) * .55), Vector3(9., .30, .30)) # beams
	for x: float in [12., 18.5]: late.box(wood, Vector3(x, y, -13.9), Vector3(.18, .12, 2.5))
	add_box(Vector3(15.5, .7, -12.6), Vector3(9., 1.2, 2.4)); var soil := Mat.surf("roof", 2.2, Color(.34, .25, .17), {"desat": .2, "normal_power": 1.8})
	for q: Array in [[Vector3(30., y - .1, -9.), 4.6, 2.7], [Vector3(34.6, y - .1, -11.4), 3.4, 1.9], [Vector3(25.8, y - .1, -11.8), 2.8, 1.3]]: var pr := PackedVector2Array(); for j in 9: var f := j / 8.; pr.append(Vector2(q[1] * (1. - f), q[2] * (1. - pow(1. - f, 1.7)) + sin(f * 11. + q[1]) * .10 * (1. - f))); late.lathe(soil, q[0], pr, 22); add_box(q[0] + Vector3(0, q[2] * .35, 0), Vector3(q[1] * 1.15, q[2] * .8, q[1] * 1.15), .6)
	_dumpster(Vector3(-8., y, -13.8), 1.); _pole(Vector3(0., y, -2.), Color(1, .8, .55)); _pole(Vector3(24., y, -4.), Color(1, .8, .55))

## Behind the ball court: swings, a slide, a sandpit and a handball wall among trees.
func _playground() -> void:
	_yard(Rect2(-42, -16, 84, 16), Mat.surf("concreteDirty", 3., Color(.36, .37, .38))); var y := KERB; var red := Props.red(); var blue := Props.enamel(Color(.05, .16, .40), 1.); var st := Props.steel(); var yel := Props.yellow(); var mat_ := Mat.surf("leather", 1.5, Color(.07, .07, .075))
	late.quad(mat_, Vector3(-30, y + .008, -3.), Vector3(-9, y + .008, -3.), Vector3(-9, y + .008, -13.), Vector3(-30, y + .008, -13.))
	for sz: float in [-1., 1.]: for x: float in [-28.5, -21.]: late.tube(red, PackedVector3Array([Vector3(x, y, -8. + sz * 1.3), Vector3(x, y + 2.7, -8.)]), .045, 8) # swing frame
	late.tube(red, PackedVector3Array([Vector3(-28.7, y + 2.7, -8.), Vector3(-20.8, y + 2.7, -8.)]), .05, 8, Color.WHITE, -1., true)
	for i in 4: var x := -27.4 + i * 1.75; for q: float in [-.24, .24]: late.tube(st, PackedVector3Array([Vector3(x + q, y + 2.68, -8.), Vector3(x + q, y + .55, -8. + (.12 if i % 2 else -.06))]), .008, 4)
	for i in 4: late.rbox(mat_, Vector3(-27.4 + i * 1.75 - .26, y + .52, -8.12 + (.12 if i % 2 else -.06)), Vector3(.52, .035, .22), .01)
	for x: float in [-28.5, -21.]: add_box(Vector3(x, 1.3, -8.), Vector3(.2, 2.6, 2.4))
	late.rbox(blue, Vector3(-13.6, y + 1.7, -9.6), Vector3(1.4, .1, 1.4), .02) # slide
	for x: float in [-13.5, -12.3]: for z: float in [-9.5, -8.3]: late.tube(blue, PackedVector3Array([Vector3(x, y, z), Vector3(x, y + 2.7, z)]), .035, 7, Color.WHITE, -1., true)
	late.xf = Transform3D(Basis(Vector3.RIGHT, .62), Vector3(-12.9, y + 1.76, -8.2)); late.rbox(st, Vector3(-.28, -.03, 0), Vector3(.56, .03, 2.95), .01); for x: float in [-.31, .27]: late.rbox(yel, Vector3(x, -.03, 0), Vector3(.04, .2, 2.95), .015)
	late.xf = Transform3D.IDENTITY; for i in 6: late.tube(yel, PackedVector3Array([Vector3(-13.4, y + .28 + i * .26, -9.75 - (5 - i) * .12), Vector3(-12.4, y + .28 + i * .26, -9.75 - (5 - i) * .12)]), .018, 6)
	add_box(Vector3(-12.9, .95, -8.), Vector3(1.5, 1.9, 3.8)); var wood := Mat.surf("wood", 1.4, Color(.50, .40, .30))
	for e: Array in [[Vector3(-4, y, -12), Vector3(6, .3, .22)], [Vector3(-4, y, -6.2), Vector3(6, .3, .22)], [Vector3(-4, y, -12), Vector3(.22, .3, 6)], [Vector3(1.78, y, -12), Vector3(.22, .3, 6)]]: late.rbox(wood, e[0], e[1], .03)
	late.quad(Mat.surf("roof", 2.2, Color(.62, .54, .40), {"desat": .3}), Vector3(-3.8, y + .16, -6.1), Vector3(1.8, y + .16, -6.1), Vector3(1.8, y + .16, -11.9), Vector3(-3.8, y + .16, -11.9))
	late.rbox(Mat.surf("concrete", 3., Color(.50, .55, .52)), Vector3(12, y, -14.4), Vector3(14, 4.4, .35), .03); add_box(Vector3(19, 2.2, -14.2), Vector3(14, 4.4, .4)); var wh := Mat.ground(true, Color(.80, .79, .74)) # handball wall and court
	for q: Rect2 in [Rect2(13, -14, .08, 10), Rect2(25, -14, .08, 10), Rect2(13, -9, 12, .08), Rect2(13, -4, 12.08, .08)]: late.quad(wh, Vector3(q.position.x, .158, q.end.y), Vector3(q.end.x, .158, q.end.y), Vector3(q.end.x, .158, q.position.y), Vector3(q.position.x, .158, q.position.y), Color(0, 1, 0))
	for q: Vector3 in [Vector3(-38, y, -11), Vector3(-37, y, -4), Vector3(6, y, -12), Vector3(31, y, -10), Vector3(38, y, -5)]: _tree(q, rng.randf_range(7., 10.))
	_bench(Vector3(-18., y, -2.4), PI); _bench(Vector3(-1., y, -4.6), PI); _pole(Vector3(-32.5, y, -3.), Color(1, .74, .42), 30.); _pole(Vector3(8.5, y, -3.), Color(1, .74, .42), 30.)

func _court() -> void:
	_yard(Rect2(-56, 0, 112, 30), Mat.surf("concreteDirty", 3., Color(.36, .37, .38))); _playground(); var wh := Mat.ground(true, Color(.80, .79, .74))
	for r: Rect2 in [Rect2(-14, 4, 28, .1), Rect2(-14, 26, 28, .1), Rect2(-14, 4, .1, 22), Rect2(14, 4, .1, 22), Rect2(0, 4, .1, 22), Rect2(-14, 12.5, 6, .1), Rect2(-14, 17.5, 6, .1), Rect2(8, 12.5, 6, .1), Rect2(8, 17.5, 6, .1)]: late.quad(wh, Vector3(r.position.x, .158, r.end.y), Vector3(r.end.x, .158, r.end.y), Vector3(r.end.x, .158, r.position.y), Vector3(r.position.x, .158, r.position.y), Color(0, 1, 0))
	for s: float in [-1., 1.]:
		Props.hoop(self, Props.at(Vector3(s * 14., KERB, 15), -PI * .5 * s)); add_fence(Vector3(s * 20, 0, 1), Vector3(s * 20, 0, 29.6)); _pole(Vector3(s * 21., KERB, 15), Color(.8, .92, 1.), 17.)
		for i in 3: _tree(Vector3(s * (28. + i * 9.), KERB, rng.randf_range(8, 22)), rng.randf_range(7., 10.)); _bench(Vector3(s * (32. + i * 8.), KERB, 27.5), 0.)
	add_fence(Vector3(-20, 0, 29.6), Vector3(-3, 0, 29.6)); add_fence(Vector3(3, 0, 29.6), Vector3(20, 0, 29.6))

## The muddy lot: a ring of old tyres and concrete, wire behind it, benches on two sides and four lamps on poles. See Derby.
func _derby() -> void:
	var y := KERB; var soil := Mat.surf("roof", 2.6, Color(.24, .185, .13), {"desat": .25, "normal_power": 1.6}); var mud := Mat.surf("roof", 3.4, Color(.17, .125, .085), {"desat": .2, "normal_power": 2.2, "rough_mul": .62}); var h := Derby.HALF
	_yard(Rect2(-56, -30, 112, 60), soil); late.quad(mud, Vector3(-h.x, y + .006, h.y), Vector3(h.x, y + .006, h.y), Vector3(h.x, y + .006, -h.y), Vector3(-h.x, y + .006, -h.y))
	var wet := StandardMaterial3D.new(); wet.albedo_color = Color(.055, .042, .032); wet.roughness = .06; wet.metallic_specular = .55
	for i in 11: # standing water
		var c := Vector3(rng.randf_range(-31., 31.), y + .012, rng.randf_range(-15., 15.)); var r := rng.randf_range(1.2, 3.2); var pr := []; for j in 18: pr.append(r * rng.randf_range(.72, 1.1))
		for j in 18: var a := TAU * j / 18.; var b := TAU * (j + 1) / 18.; late.quad(wet, c, c + Vector3(cos(b) * pr[(j + 1) % 18] * 1.5, 0, sin(b) * pr[(j + 1) % 18]), c + Vector3(cos(a) * pr[j] * 1.5, 0, sin(a) * pr[j]), c)
	var con := Mat.surf("concrete", 1.6, Color(.56, .55, .52), {"grime": .9}); var red := Props.red(); var tyre := Props.rubber(); var cut := 6.; var ring := [Vector2(-h.x + cut, -h.y), Vector2(h.x - cut, -h.y), Vector2(h.x, -h.y + cut), Vector2(h.x, h.y - cut), Vector2(h.x - cut, h.y), Vector2(-h.x + cut, h.y), Vector2(-h.x, h.y - cut), Vector2(-h.x, -h.y + cut)]
	for i in 8: # eight straight pieces, so nobody gets stuck in a corner
		var a2: Vector2 = ring[i]; var b2: Vector2 = ring[(i + 1) % 8]; var a := Vector3(a2.x, y, a2.y); var b := Vector3(b2.x, y, b2.y); var l := a.distance_to(b); var n := maxi(1, roundi(l / 3.)); var ang := atan2(-(b - a).z, (b - a).x)
		var out := Vector3((b - a).normalized().z, 0, -(b - a).normalized().x); if out.dot(a + b) < 0.: out = -out
		for j in n:
			late.xf = Transform3D(Basis(Vector3.UP, ang), a.lerp(b, float(j) / n) + out * .35); var w := l / n
			late.rbox(con, Vector3(.03, 0, -.3), Vector3(w - .06, .34, .6), .03); late.rbox(con if (i + j) % 4 else red, Vector3(.03, .30, -.17), Vector3(w - .06, .74, .34), .05)
		late.xf = Transform3D.IDENTITY
		for j in n * 2: # tyres in front, two high
			var q := a.lerp(b, (j + .5) / (n * 2.)) - out * .18
			for k in 2: late.lathe(tyre, q + Vector3(rng.randf_range(-.05, .05), .01 + k * .22, 0), PackedVector2Array([Vector2(.18, .02), Vector2(.31, 0), Vector2(.335, .06), Vector2(.335, .15), Vector2(.31, .21), Vector2(.18, .19)]), 12)
		add_box((a + b) * .5 + out * .35 + Vector3(0, 2., 0), Vector3(l + .3, 4., .9), ang)
		add_fence(a + out * 1.2, b + out * 1.2, 3.)
	var wood := Mat.surf("wood", 1.4, Color(.46, .38, .29)); var pipe := Mat.surf("shutter", 1.2, Color(.36, .37, .38), {"metal": .7})
	for q: Array in [[-1., -31., 31.], [1., -31., -9.], [1., 9., 31.]]: # benches, four rows
		for r in 4:
			var z: float = q[0] * (22.9 + r * 1.35) if q[0] > 0. else -(23.1 + r * 1.35); var top := y + .42 * (r + 1); var w: float = q[2] - q[1]
			late.rbox(wood, Vector3(q[1], top - .06, z - .55), Vector3(w, .06, 1.1), .012); late.rbox(wood, Vector3(q[1], top - .30, z - q[0] * .56 - .02), Vector3(w, .22, .04), .01)
			for i in int(w / 4.) + 1: late.box(pipe, Vector3(minf(q[1] + i * 4., q[2] - .08), y, z - .04), Vector3(.07, top - .06 - y, .07))
			add_box(Vector3((q[1] + q[2]) * .5, y + (top - y) * .5, z), Vector3(w, top - y, 1.1))
	for q: Array in [[Vector3(-37.8, y, -21.), Vector3(-8, 0, 3)], [Vector3(37.8, y, 21.), Vector3(8, 0, -3)], [Vector3(37.8, y, -21.), Vector3(8, 0, 3)], [Vector3(-37.8, y, 21.), Vector3(-8, 0, -3)]]:
		_yard_flood(q[0], q[1]); var s: SpotLight3D = static_root.get_child(static_root.get_child_count() - 1); s.spot_range = 62.; s.spot_angle = 62.; s.light_energy = 46.; s.light_color = Color(1., .88, .70); s.shadow_enabled = q[0].x * q[0].z > 0.; s.distance_fade_begin = 120.; s.distance_fade_length = 30.
	var ply := Mat.surf("wood", 1.5, Color(.52, .47, .38)); late.rbox(ply, Vector3(3.2, y, 25.4), Vector3(2.8, 1.05, .7), .02); late.rbox(ply, Vector3(3.0, y + 1.05, 25.3), Vector3(3.2, .05, .95), .01); add_box(Vector3(4.6, .6, 25.75), Vector3(2.8, 1.1, .8)) # the desk, a roof over it, the board
	for x: float in [3.05, 6.05]: late.box(wood, Vector3(x, y, 25.2), Vector3(.1, 2.7, .1))
	late.rbox(Mat.surf("corrugated", 1.4, Color(.46, .44, .40)), Vector3(2.8, y + 2.68, 24.9), Vector3(3.6, .07, 1.9), .01); add_light(Vector3(4.6, 2.6, 26.), Color(1, .82, .55), 5., 8.)
	for x: float in [-8.4, 8.4]: late.tube(pipe, PackedVector3Array([Vector3(x, y, 29.3), Vector3(x, 6.4, 29.3)]), .09, 8); add_box(Vector3(x, 2., 29.3), Vector3(.25, 4., .25))
	late.rbox(Mat.surf("wood", 2., Color(.10, .10, .11)), Vector3(-8.6, 4.3, 29.2), Vector3(17.2, 2.1, .16), .02); add_text(Transform3D(Basis.IDENTITY, Vector3(0, 5.45, 29.37)), "DEMOLITION DERBY", Color(.95, .72, .14), .92, 16., "Oswald"); add_text(Transform3D(Basis.IDENTITY, Vector3(0, 4.68, 29.37)), "LAST ONE MOVING WINS  ·  NO REFUNDS  ·  NO BRAKES NEEDED", Color(.86, .84, .78), .34, 16., "Oswald")
	for x: float in [-5.5, 0., 5.5]: add_light(Vector3(x, 6.2, 30.4), Color(1, .84, .58), 4., 7.)
	for s: float in [-1., 1.]: add_fence(Vector3(s * 55.6, 0, -29.7), Vector3(s * 55.6, 0, 29.7)); add_fence(Vector3(s * 9., 0, 29.7), Vector3(s * 55.6, 0, 29.7)); add_fence(Vector3(0, 0, -29.7), Vector3(s * 55.6, 0, -29.7))
	for i in 9: # what is left of earlier evenings
		var c := Vector3(-48. + rng.randf_range(-4., 4.), y, -20. + i * 5.); for j in rng.randi_range(3, 8): add_model("old_tyre", Transform3D(Basis(Vector3.UP, rng.randf() * TAU), c + Vector3(rng.randf_range(-.8, .8), 0, rng.randf_range(-.8, .8))))
	for z: float in [-12., -4., 6., 14.]: parking.append(Transform3D(Basis(Vector3.UP, PI * .5), Vector3(47.5, .15, z)))
	Alleys.place(self, "derby", Derby.DESK, PI); Alleys.people(self, Vector3(-3., y, 26.6), 3, 1.1); _pole(Vector3(-46., y, 22.), Color(1, .78, .5)); _pole(Vector3(46., y, -22.), Color(1, .78, .5))

func _towers() -> void: # housing project: two slabs in a wet plaza
	_yard(Rect2(-56, -30, 112, 60), Mat.surf("concreteDirty", 3., Color(.38, .38, .39)))
	_b(-46, -20, -8, -2, 13, [S, S, S, S], {0: {"type": "stoop"}, 1: {"type": "stoop"}, 2: {"type": "shutter"}, 3: {"type": "shutter"}}); _b(10, 2, 48, 20, 15, [S, S, S, S], {0: {"type": "stoop"}, 1: {"type": "stoop"}, 2: {"type": "shutter"}, 3: {"type": "shutter"}})
	for i in 7: _tree(Vector3(-50. + i * 8., KERB, 14. + rng.randf_range(-6, 8)), rng.randf_range(8., 12.)); if i < 5: _tree(Vector3(8. + i * 9.5, KERB, -16. + rng.randf_range(-7, 7)), rng.randf_range(8., 12.))
	for q: Vector3 in [Vector3(-30, KERB, 6), Vector3(0, KERB, 0), Vector3(30, KERB, -6), Vector3(-4, KERB, 24), Vector3(2, KERB, -26)]: _pole(q, Color(1, .72, .4), 12.)
	for i in 4: _bench(Vector3(-40. + i * 9., KERB, 9.), PI)
