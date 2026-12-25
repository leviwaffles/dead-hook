class_name Alleys
## What stands in the yards behind the houses. Each closed block type has an alley in from the south street and one in from the north,
## wide enough for a truck, and a yard of its own between them. The strip along the middle and both mouths stay clear for driving.
## Places are where something can be done in Free Roam (see Jobs); people are those who hang about there.
const Y := .15
const YARD := Rect2(-42, -16, 84, 32)
const MOUTHS := {0: [-18., 22.], 1: [26., -26.], 2: [-20., 16.], 3: [22., -20.], 10: [-18., 16.], 11: [22., -20.], 12: [-14., 22.]} # x of the south and north alley

static func build(b: Block) -> void:
	var gs: float = b.gap_s; var gn: float = b.gap_n
	b._yard(YARD, Mat.ground()); b._yard(Rect2(gs - 4., 16, 8, 14), Mat.ground()); b._yard(Rect2(gn - 4., -30, 8, 14), Mat.ground())
	_mouth(b, gs, 1.); _mouth(b, gn, -1.)
	match b.kind:
		0: _tenement(b)
		1: _stage_door(b)
		2: _body_shop(b)
		3: _warehouse(b)
		10: _canyon(b)
		11: _market(b)
		12, 13: _hotel(b)
		14: _body_shop(b)

# ---- the alleys themselves -------------------------------------------------------------------------------
static func _mouth(b: Block, x: float, s: float) -> void:
	var r := b.rng; var z := s * 23.
	for i in 2: # rubbish and steel along both walls, leaving the middle free
		var e := -1. if i == 0 else 1.; var wall := x + e * 3.45
		if r.randf() < .7: b._dumpster(Vector3(x + e * 3.05, Y, z + s * r.randf_range(-3., 0.)), 1.)
		for n in r.randi_range(2, 4): b.add_model("trashbag", Transform3D(Basis(Vector3.UP, r.randf() * TAU).scaled(Vector3.ONE * r.randf_range(1., 1.4)), Vector3(wall + r.randf_range(-.2, .2), Y, z + s * r.randf_range(2.4, 4.6))))
		if r.randf() < .6: b.add_model("metal_trash_can", Props.at(Vector3(wall, Y, z - s * 5.2), r.randf() * TAU))
		if r.randf() < .5: b.add_model("wooden_crate_01", Props.at(Vector3(wall, Y, z - s * 6.2), r.randf()))
		var n := Vector3(-e, 0, 0); var at := Vector3(x + e * 4.02, 0, 0)
		b.add_decal("graffiti", at + Vector3(0, 1.5, z + s * r.randf_range(-3., 5.)), n, Vector2(2.8, 1.8), .9, r.randi() % 16)
		b.add_wall_lamp(Transform3D(Basis(n.cross(Vector3.UP) * -1., Vector3.UP, n), at + Vector3(-e * .02, 3.6, z + s * (2. - i * 5.))), i == 1 and r.randf() < .4)
	b.add_light(Vector3(x, 3.4, z), Color(1, .70, .38), 5., 13., "flicker" if r.randf() < .35 else "")
	var wire := Mat.surf("leather", 1., Color(.03, .03, .03))
	for i in 3: var zz := z + s * (-5. + i * 4.6); var y := r.randf_range(6.5, 11.); b.late.tube(wire, PackedVector3Array([Vector3(x - 4., y, zz), Vector3(x, y - .35, zz + .2), Vector3(x + 4., y + r.randf_range(-.6, .6), zz)]), .018, 4)
	b.steam_spots.append(Vector3(x + 2.2, Y, z - s * 3.))
	b.drips.append([Vector3(x - 3.7, 6., z), Basis(Vector3.UP, PI * .5), 5.])

# ---- pieces ----------------------------------------------------------------------------------------------
static func fire(b: Block, p: Vector3) -> void: # an oil drum with a fire in it
	var k := b.late; var m := Mat.surf("rust", 1.2, Color(.42, .30, .24), {"metal": .4}); k.lathe(m, p, PackedVector2Array([Vector2(.27, 0), Vector2(.29, .02), Vector2(.29, .29), Vector2(.305, .30), Vector2(.29, .31), Vector2(.29, .58), Vector2(.305, .59), Vector2(.29, .60), Vector2(.29, .88), Vector2(.26, .88), Vector2(.25, .70), Vector2(0, .70)]), 18)
	for i in 5: var a := i * 1.26; k.lathe(Mat.emissive(Color(1, .36 + i * .05, .06), 7.), p + Vector3(cos(a) * .10, .72, sin(a) * .10), PackedVector2Array([Vector2(.09, 0), Vector2(.11, .10), Vector2(.06, .26 + i * .03), Vector2(0, .42 + i * .05)]), 7)
	b.add_light(p + Vector3(0, 1.35, 0), Color(1, .48, .16), 9., 10., "flicker"); b.add_box(p + Vector3(0, .45, 0), Vector3(.55, .9, .55))

static func bulbs(b: Block, a: Vector3, z: Vector3, sag := .7, lit := false) -> void: # a string of lights
	var pts := PackedVector3Array(); var n := maxi(6, int(a.distance_to(z) / .9))
	for i in n + 1: var f := float(i) / n; pts.append(a.lerp(z, f) - Vector3(0, sag * 4. * f * (1. - f), 0))
	b.late.tube(Props.rubber(), pts, .012, 4); var m := Mat.emissive(Color(1, .70, .34), 7.); for i in range(1, n): b.late.cbox(m, pts[i] - Vector3(0, .07, 0), Vector3(.07, .10, .07))
	if lit: b.add_light(a.lerp(z, .5) - Vector3(0, sag + .3, 0), Color(1, .72, .40), 13., 15.)

static func washing(b: Block, a: Vector3, z: Vector3) -> void:
	b.late.tube(Props.rubber(), PackedVector3Array([a, a.lerp(z, .5) - Vector3(0, .25, 0), z]), .010, 4); var d := (z - a).normalized(); var x := 1.; var l := a.distance_to(z)
	while x < l - 1.6:
		var w := b.rng.randf_range(.5, 1.3); var h := b.rng.randf_range(.6, 1.2); var f := (x + w * .5) / l; var c: Color = [Color(.62, .60, .56), Color(.20, .26, .38), Color(.42, .16, .14), Color(.50, .46, .34), Color(.16, .18, .18)][b.rng.randi() % 5]
		b.late.xf = Transform3D(Basis(d, Vector3.UP, d.cross(Vector3.UP)), a.lerp(z, f) - Vector3(0, f * (1. - f), 0)); b.late.rbox(Mat.surf("plaster", 1.4, c, {"grime": .2}), Vector3(-w * .5, -h, -.012), Vector3(w, h, .024), .01); x += w + b.rng.randf_range(.15, .7)
	b.late.xf = Transform3D.IDENTITY

static func container(b: Block, p: Vector3, yaw: float, c: Color, open := false) -> void: # a 6 m shipping container
	var k := b.late; k.xf = Props.at(p, yaw); var m := Mat.surf("corrugated", 2., c, {"desat": .5, "grime": .9}); var fr := Mat.surf("rust", 1.4, c * .8, {"desat": .5})
	k.box(m, Vector3(-3., .12, -1.16), Vector3(6., 2.36, .06)); k.box(m, Vector3(-3., .12, 1.10), Vector3(6., 2.36, .06)); k.box(m, Vector3(-3., 2.44, -1.18), Vector3(6., .06, 2.36)); k.box(m, Vector3(-3., .12, -1.14), Vector3(.06, 2.36, 2.28)); k.box(fr, Vector3(-3., .06, -1.14), Vector3(6., .08, 2.28))
	for x: float in [-3.04, 2.92]: for z: float in [-1.22, 1.10]: k.box(fr, Vector3(x, 0, z), Vector3(.12, 2.56, .12))
	for y: float in [.0, 2.42]: for z: float in [-1.22, 1.12]: k.box(fr, Vector3(-3., y, z), Vector3(6., .14, .10))
	if not open: k.box(m, Vector3(2.96, .12, -1.12), Vector3(.05, 2.34, 2.24)); for z: float in [-.75, -.32, .26, .70]: k.tube(Props.steel(), PackedVector3Array([Vector3(3.05, .16, z), Vector3(3.05, 2.42, z)]), .022, 6)
	k.xf = Transform3D.IDENTITY; b.add_box(p + Vector3(0, 1.28, 0), Vector3(6.1, 2.56, 2.44), yaw)

static func stall(b: Block, p: Vector3, yaw: float, c: Color, i: int) -> void: # market stall: table, goods in crates, a tarpaulin on poles
	var k := b.late; k.xf = Props.at(p, yaw); var wood := Mat.surf("wood", 1.2, Color(.42, .32, .22)); var st := Props.steel(Color(.4, .4, .42)); var tarp := Mat.surf("plaster", 1.8, c, {"grime": .6})
	k.rbox(wood, Vector3(-1.5, .78, -.55), Vector3(3., .06, 1.1), .01); k.rbox(tarp, Vector3(-1.5, .16, .50), Vector3(3., .62, .03), .01)
	for x: float in [-1.45, 1.40]: for z: float in [-1.0, .85]: k.tube(st, PackedVector3Array([Vector3(x, 0, z), Vector3(x, 2.65 if z < 0. else 2.25, z)]), .025, 6)
	k.xf = Props.at(p, yaw) * Transform3D(Basis(Vector3.RIGHT, .20), Vector3(0, 2.46, -.05)); k.rbox(tarp, Vector3(-1.75, -.02, -1.25), Vector3(3.5, .04, 2.6), .015); k.rbox(tarp, Vector3(-1.75, -.26, 1.33), Vector3(3.5, .26, .03), .01); k.xf = Props.at(p, yaw)
	var goods := [Color(.62, .20, .05), Color(.46, .05, .04), Color(.30, .42, .08), Color(.62, .48, .10), Color(.36, .16, .30)]
	for q in 5:
		var x := -1.42 + q * .58; k.box(wood, Vector3(x, .84, -.42), Vector3(.52, .16, .82), Color(.8, .8, .8)); var g := Props.enamel(goods[(q + i) % 5], .1)
		for u in 3: for v in 4: k.lathe(g, Vector3(x + .10 + u * .16, .95, -.32 + v * .20), PackedVector2Array([Vector2(.0, 0), Vector2(.075, .04), Vector2(.075, .10), Vector2(0, .15)]), 7)
	k.cbox(Mat.emissive(Color(1, .82, .55), 9.), Vector3(0, 2.12, 0), Vector3(.12, .14, .12)); k.xf = Transform3D.IDENTITY; b.add_box(p + Vector3(0, .55, 0), Vector3(3., 1.1, 1.2), yaw)
	if i % 2 == 0: b.add_light(p + Vector3(0, 1.95, 0), Color(1, .80, .52), 9., 10.)

static func junk(b: Block, p: Vector3, n: int, wide := 1.6) -> void:
	for i in n: var id: String = ["wooden_crate_01", "cardboard_box_01", "plastic_crate_01", "trashbag", "old_tyre", "cardboard_box_01"][b.rng.randi() % 6]; var flat := id == "old_tyre"; b.add_model(id, Transform3D((Basis(Vector3.UP, b.rng.randf() * TAU) * (Basis(Vector3.RIGHT, PI / 2) if flat else Basis.IDENTITY)).scaled(Vector3.ONE * b.rng.randf_range(1., 1.25)), p + Vector3(b.rng.randf_range(-wide, wide), .10 if flat else 0., b.rng.randf_range(-.5, .5))))

static func bed(b: Block, r: Rect2) -> void: # raised vegetable bed
	var wood := Mat.surf("wood", 1.4, Color(.40, .31, .22)); b.late.box(wood, Vector3(r.position.x, Y, r.position.y), Vector3(r.size.x, .34, r.size.y)); var soil := Mat.surf("roof", 2.2, Color(.24, .18, .12), {"desat": .2}); b.late.box(soil, Vector3(r.position.x + .06, Y + .30, r.position.y + .06), Vector3(r.size.x - .12, .06, r.size.y - .12))
	var leaf := Mat.surf("roof", .8, Color(.12, .22, .08), {"desat": 0.}); for i in int(r.size.x * r.size.y * 1.4): var h := b.rng.randf_range(.18, .5); b.late.lathe(leaf, Vector3(b.rng.randf_range(r.position.x + .2, r.end.x - .2), Y + .35, b.rng.randf_range(r.position.y + .2, r.end.y - .2)), PackedVector2Array([Vector2(.03, 0), Vector2(.16, h * .5), Vector2(.09, h * .8), Vector2(0, h)]), 6)
	b.add_box(Vector3(r.get_center().x, Y + .18, r.get_center().y), Vector3(r.size.x, .36, r.size.y))

static func cars(b: Block, x0: float, n: int, z: float, nose: float, fill := .6) -> void: # marked places along a back wall
	var wh := Mat.ground(true, Color(.74, .73, .68))
	for i in n + 1: var x := x0 + i * 2.9; b.late.quad(wh, Vector3(x - .05, .158, z + 2.6), Vector3(x + .05, .158, z + 2.6), Vector3(x + .05, .158, z - 2.6), Vector3(x - .05, .158, z - 2.6), Color(0, 1, 0))
	for i in n: if b.rng.randf() < fill: b.parking.append(Transform3D(Basis(Vector3.UP, nose), Vector3(x0 + (i + .5) * 2.9, .15, z)))

static func hut(b: Block, x: float, z: float, w: float, sign_: String, c: Color, light: Color, type := "deli") -> void: # one-storey shop with its front to the lane
	var s := 1. if z < 0. else -1.; var street := [Block.S, Block.N, "alley", "alley"] if s > 0. else [Block.N, Block.S, "alley", "alley"]
	b._b(x - w * .5, z - 4.2, x + w * .5, z + 4.2, 1, street, {0 if s > 0. else 1: {"type": type, "sign": sign_, "color": c, "light": light, "energy": 6.}})

static func place(b: Block, kind: String, p: Vector3, yaw := 0.) -> void: b.places.append({"kind": kind, "at": p, "yaw": yaw})
static func people(b: Block, c: Vector3, n: int, r: float, from := 0., to := TAU) -> void: # a loose ring of people facing something
	for i in n: var a := lerpf(from, to, (i + b.rng.randf_range(.2, .8)) / n); var d := Vector3(cos(a), 0, sin(a)); b.people.append({"at": c + d * r * b.rng.randf_range(.92, 1.15), "to": c})

## A workshop in the middle of the yard, so that lanes run round it instead of one wide court.
static func island(b: Block, x0: float, z0: float, x1: float, z1: float, fl: int, sign_ := "", c := Color.WHITE) -> void:
	b._b(x0, z0, x1, z1, fl, ["alley", "alley", "alley", "alley"]); var mx := (x0 + x1) * .5
	for i in 2: # a lamp, a door and rubbish on each long side
		var s := 1. if i == 0 else -1.; var z := z1 if i == 0 else z0; var face := Transform3D(Basis(Vector3.UP, 0. if s > 0. else PI), Vector3.ZERO)
		for q: float in [-.3, .3]: var x := mx + (x1 - x0) * q; b.add_wall_lamp(Transform3D(face.basis, Vector3(x, 3.5, z + s * .02)), false); b.add_light(Vector3(x, 3.4, z + s * 1.8), Color(1, .74, .44) if q < 0. else Color(.80, .92, 1.), 9., 13., "flicker" if q > 0. and i == 1 else "")
		b.late.quad(Mat.surf("shutterRust", 1.6, Color(.50, .46, .42), {"grime": 1., "metal": .35}), Vector3(mx - s * 1.6, Y, z + s * .03), Vector3(mx + s * 1.6, Y, z + s * .03), Vector3(mx + s * 1.6, 3., z + s * .03), Vector3(mx - s * 1.6, 3., z + s * .03))
		b.add_decal("graffiti", Vector3(mx + s * 3.4, 1.5, z), Vector3(0, 0, s), Vector2(2.6, 1.7), .95, b.rng.randi() % 16); junk(b, Vector3(x1 - 2., Y, z + s * .7), 3, 1.2); b.add_model("metal_trash_can", Props.at(Vector3(x0 + 1.2, Y, z + s * .5)))
		for k in 2: b.add_poster(Transform3D(face.basis, Vector3(mx - s * (2.6 + k * 1.05), 1.6, z + s * .03)), b.rng.randi() % 8, 1.)
	if sign_ != "": b.add_neon(Transform3D(Basis.IDENTITY, Vector3(mx, 4.6, z1 + .1)), sign_, c, .6, x1 - x0 - 2.)

## A house that fills one end of the yard, facing the lanes, with a lamp and a yard door.
static func annex(b: Block, x0: float, z0: float, x1: float, z1: float, fl: int) -> void:
	var s := 1. if x0 < 0. else -1.; b._b(x0, z0, x1, z1, fl, ["alley" if z1 < 15. else Block.N, "alley" if z0 > -15. else Block.N, "alley" if s > 0. else Block.N, "alley" if s < 0. else Block.N])
	var x := x1 if s > 0. else x0; var face := Basis(Vector3.UP, PI * .5 * s); var z := (z0 + z1) * .5
	for q: float in [-3.2, 3.2]: b.add_wall_lamp(Transform3D(face, Vector3(x + s * .02, 3.5, z + q)), q > 0.)
	b.add_light(Vector3(x + s * 2., 3.4, z), Color(1, .72, .40), 11., 14.); b.late.rbox(Props.enamel(Color(.12, .15, .13)), Vector3(x - .05, Y, z - .6), Vector3(.10, 2.2, 1.2), .02)
	b.add_decal("graffiti", Vector3(x, 1.6, z + 2.6), Vector3(s, 0, 0), Vector2(2.8, 1.8), .95, b.rng.randi() % 16); junk(b, Vector3(x + s * .8, Y, z - 3.4), 4, .5); b.add_model("metal_trash_can", Props.at(Vector3(x + s * .5, Y, z + 4.6)))

# ---- seven yards -----------------------------------------------------------------------------------------
static func _tenement(b: Block) -> void: # washing lines, a hoop on the wall, a dice game by the fire
	island(b, -9., -4., 13., 3.6, 3); annex(b, 32., -16., 42., 6., 3)
	for i in 4: washing(b, Vector3(-38. + i * 13., 5.4 + i % 2 * 2.8, 15.9), Vector3(-34. + i * 13., 5.8 + i % 2 * 2.6, -15.9))
	fire(b, Vector3(-1., Y, 11.4)); place(b, "dice", Vector3(1.2, Y, 9.2)); people(b, Vector3(1.2, Y, 9.2), 4, 1.7, .4, 3.4); junk(b, Vector3(-4.5, Y, 14.4), 7)
	Props.hoop(b, Props.at(Vector3(-41.3, Y, 0), PI * .5)); junk(b, Vector3(-33., Y, 14.6), 6); cars(b, -8., 6, -12.8, PI, .5); cars(b, 30.5, 3, 12.8, 0., .7)
	b._dumpster(Vector3(14., Y, 14.2), 0.); b._dumpster(Vector3(17., Y, 14.2), 0.); for x: float in [-26., 34.]: b._pole(Vector3(x, Y, -13.8), Color(1, .72, .42), 50.)
	b.add_fence(Vector3(-28, 0, -15.8), Vector3(-28, 0, -6.)); b._tree(Vector3(-35., Y, -11.), 9.); b._bench(Vector3(-31.5, Y, -14.6), PI); b.add_model("covered_car", Props.at(Vector3(24.5, Y, 12.6), .06)); b.add_box(Vector3(24.5, .8, 12.6), Vector3(2., 1.5, 4.8), .06)

static func _stage_door(b: Block) -> void: # behind the theater: stage door, a cellar bar, a bail office
	island(b, -20., -4., -6., 4., 2, "RIVOLI SCENERY", Color(1, .5, .2)); island(b, 11., -4., 20., 4., 3); annex(b, -42., -16., -32., 7., 3); annex(b, 31., -6., 42., 16., 2)
	hut(b, 3., -11.6, 11., "ACE BAIL BONDS", Color(1, .30, .16), Color(1, .86, .62), "pawn"); place(b, "bounty", Vector3(3., Y, -5.9)); people(b, Vector3(9.6, Y, -6.2), 2, 1.)
	b.add_neon(Transform3D(Basis(Vector3.UP, PI), Vector3(-9., 3.6, 15.86)), "STAGE DOOR", Color(1, .75, .35), .5, 4.); b.late.rbox(Props.enamel(Color(.16, .04, .03)), Vector3(-9.6, Y, 15.86), Vector3(1.2, 2.2, .10), .02); b.add_light(Vector3(-9., 3., 14.6), Color(1, .72, .42), 6., 9.)
	b.add_neon(Transform3D(Basis(Vector3.UP, PI), Vector3(8., 3.5, 15.86)), "THE CELLAR", Color(.35, .55, 1.), .62, 5., "Limelight", true); b.late.rbox(Props.enamel(Color(.03, .05, .12)), Vector3(7.3, Y, 15.86), Vector3(1.4, 2.2, .10), .02); b.add_light(Vector3(8., 2.8, 14.4), Color(.42, .55, 1.), 7., 10.); people(b, Vector3(10.6, Y, 13.2), 3, 1.3)
	for i in 7: b.add_poster(Transform3D(Basis(Vector3.UP, PI), Vector3(-1. - i * 1.05, 1.7, 15.88)), b.rng.randi() % 8, 1.1)
	bulbs(b, Vector3(-14., 5.4, 15.8), Vector3(-10., 5.2, -15.8), 1.1); bulbs(b, Vector3(14., 5.4, 15.8), Vector3(12., 5.2, -15.8), 1.1); cars(b, -40., 5, 12.8, 0., .6); cars(b, 20., 6, -12.8, PI, .55)
	container(b, Vector3(-17., Y, -13.4), 0., Color(.42, .30, .20)); junk(b, Vector3(-11.4, Y, -13.6), 6); b._pole(Vector3(-22.6, Y, -11.4), Color(1, .74, .45), 46.); b._pole(Vector3(20.6, Y, 14.6), Color(1, .74, .45), 46.)

static func _body_shop(b: Block) -> void: # gardens at one end, a garage that asks no questions at the other
	island(b, -12., -4., 8., 4., 3); annex(b, 35.4, -16., 42., 7., 3)
	var x := 26.; var z := -11.; var br := Mat.surf("brickPainted", 2., Color(.40, .42, .44)); var fl := Mat.surf("concreteDirty", 3., Color(.40, .40, .40)); var y := Y
	for w: Array in [[Vector3(x - 7., y, z - 4.8), Vector3(14., 4.4, .3)], [Vector3(x - 7., y, z - 4.8), Vector3(.3, 4.4, 9.6)], [Vector3(x + 6.7, y, z - 4.8), Vector3(.3, 4.4, 9.6)], [Vector3(x - .15, y, z - 4.5), Vector3(.3, 4.4, 4.)]]: b.late.box(br, w[0], w[1]); b.add_box(w[0] + w[1] * .5, w[1])
	b.late.box(Mat.surf("corrugated", 2.4, Color(.34, .36, .36), {"desat": .6}), Vector3(x - 7.3, y + 4.4, z - 5.1), Vector3(14.6, .18, 10.4)); b.late.box(br, Vector3(x - 7., y + 3.5, z + 4.5), Vector3(14., .9, .3)); b.late.quad(fl, Vector3(x - 6.7, y + .012, z + 4.8), Vector3(x + 6.7, y + .012, z + 4.8), Vector3(x + 6.7, y + .012, z - 4.5), Vector3(x - 6.7, y + .012, z - 4.5)); b.add_box(Vector3(x, y + 4.5, z), Vector3(14.6, .2, 10.4))
	for sx: float in [-3.5, 3.5]: b.late.cbox(Mat.emissive(Color(.86, .95, 1.), 7.), Vector3(x + sx, y + 4.25, z), Vector3(.24, .07, 3.4)); b.add_light(Vector3(x + sx, 3.9, z + .4), Color(.84, .93, 1.), 9., 11., "flicker" if sx > 0. else "")
	b.add_neon(Transform3D(Basis.IDENTITY, Vector3(x, y + 5.15, z + 4.9)), "NITE OWL BODY & PAINT", Color(.25, .95, 1.), .85, 13., "Tilt"); b.add_light(Vector3(x, 4.6, z + 7.), Color(.35, .9, 1.), 6., 12.)
	for i in 5: b.late.rbox(Props.red() if i < 3 else Props.enamel(Color(.05, .10, .24)), Vector3(x - 6.4 + i * 1.02, y, z - 4.4), Vector3(.94, 1.0 + (i % 2) * .5, .52), .02)
	for i in 6: b.late.lathe(Props.enamel([Color(.5, .03, .02), Color(.04, .12, .4), Color(.6, .45, .04), Color(.05, .3, .1), Color(.6, .6, .58), Color(.3, .05, .3)][i]), Vector3(x + 1.2 + (i % 3) * .42, y + (i / 3) * .34, z - 4.1), PackedVector2Array([Vector2(.15, 0), Vector2(.15, .30), Vector2(.13, .31), Vector2(0, .31)]), 14)
	for i in 5: b.add_model("old_tyre", Transform3D(Basis(Vector3.RIGHT, PI / 2), Vector3(x + 6., y + .09 + i * .165, z - 3.9)))
	place(b, "shop", Vector3(x - 3.4, Y, z + .6), 0.); people(b, Vector3(x + 1.4, Y, z + 5.6), 2, 1.)
	for i in 3: for j in 2: bed(b, Rect2(-39. + i * 5.4, 6.6 + j * 4., 4.2, 2.6))
	b.add_fence(Vector3(-41.8, 0, 5.4), Vector3(-26.5, 0, 5.4), 1.6); for q: Vector3 in [Vector3(-36, Y, -11), Vector3(-28, Y, -12.5), Vector3(-9., Y, 12.)]: b._tree(q, b.rng.randf_range(7., 10.))
	for i in 3: washing(b, Vector3(-14. + i * 9., 4.6 + i, 15.9), Vector3(-16. + i * 9., 5. + i, -15.9))
	b._bench(Vector3(-32., Y, -7.), PI); b._bench(Vector3(-5., Y, 14.4), 0.)
	if b.kind == 14: b._pole(Vector3(-23.6, Y, -13.6), Color(1, .74, .45), 50.); junk(b, Vector3(38.5, Y, 13.6), 5); return # room to turn a truck behind the bank
	cars(b, 4., 5, 12.8, 0., .55); junk(b, Vector3(36.5, Y, 13.6), 7); b._pole(Vector3(-23.6, Y, -13.6), Color(1, .74, .45), 50.); b._pole(Vector3(22., Y, 14.), Color(1, .74, .45), 50.)

static func _warehouse(b: Block) -> void: # containers, loading docks and a fight ring
	island(b, -4., -3.4, 14., 4.4, 2, "PIER 9 SALVAGE", Color(.35, .75, 1.)); annex(b, 34., -11., 42., 6., 3)
	var c := Vector3(-14., Y, 9.8); b.late.quad(Mat.surf("wood", 1.6, Color(.34, .28, .22)), c + Vector3(-4, .012, 4), c + Vector3(4, .012, 4), c + Vector3(4, .012, -4), c + Vector3(-4, .012, -4))
	for q: Array in [[Vector3(-4.2, 0, -4.2), Vector3(-1.2, 0, -4.2)], [Vector3(1.2, 0, -4.2), Vector3(4.2, 0, -4.2)], [Vector3(4.2, 0, -4.2), Vector3(4.2, 0, 4.2)], [Vector3(4.2, 0, 4.2), Vector3(-4.2, 0, 4.2)], [Vector3(-4.2, 0, 4.2), Vector3(-4.2, 0, -4.2)]]: b.add_fence(c * Vector3(1, 0, 1) + q[0], c * Vector3(1, 0, 1) + q[1], 2.2)
	b.add_light(c + Vector3(0, 4.6, 0), Color(1, .93, .80), 16., 13.); b.late.lathe(Props.steel(Color(.12, .22, .16)), c + Vector3(0, 4.8, 0), PackedVector2Array([Vector2(.42, 0), Vector2(.12, .26), Vector2(.05, .34), Vector2(0, .34)]), 18); b.late.cbox(Mat.emissive(Color(1, .9, .72), 14.), c + Vector3(0, 4.82, 0), Vector3(.16, .16, .16)); b.late.tube(Props.rubber(), PackedVector3Array([c + Vector3(0, 5.1, 6.2), c + Vector3(0, 5.12, 0), c + Vector3(-14., 7., -6.)]), .015, 4)
	place(b, "fights", c); people(b, c, 9, 5.6, -.35, PI + .35); fire(b, Vector3(-21.6, Y, 5.8)); junk(b, Vector3(-24.6, Y, 13.8), 8)
	for q: Array in [[Vector3(-36., Y, 13.), 0., Color(.10, .20, .30)], [Vector3(-36., Y, 9.9), 0., Color(.36, .12, .07)], [Vector3(-36., Y + 2.56, 13.), 0., Color(.32, .30, .24)], [Vector3(35., Y, 10.4), .1, Color(.12, .26, .17)], [Vector3(-39., Y, -11.), PI * .5, Color(.36, .28, .08)]]: container(b, q[0], q[1], q[2])
	var con := Mat.surf("concrete", 2.5, Color(.58, .58, .56)); b.late.box(con, Vector3(-10., Y, -16.), Vector3(46., 1.1, 3.2)); b.add_box(Vector3(13., Y + .55, -14.4), Vector3(46., 1.1, 3.2)); var yl := Props.yellow()
	for i in 9: # dock doors with rubber buffers and a lamp over each
		var x := -7.6 + i * 5.1; b.late.quad(Mat.surf("shutter", 1.6, [Color(.42, .45, .48), Color(.50, .46, .42)][i % 2], {"grime": 1., "metal": .35}), Vector3(x - 1.6, Y + 1.1, -15.9), Vector3(x + 1.6, Y + 1.1, -15.9), Vector3(x + 1.6, 4.3, -15.9), Vector3(x - 1.6, 4.3, -15.9)); b.late.box(yl, Vector3(x - 1.75, Y + 1.0, -12.82), Vector3(3.5, .10, .04)); for sx: float in [-1.3, 1.1]: b.late.rbox(Props.rubber(), Vector3(x + sx, Y + .45, -12.8), Vector3(.22, .5, .14), .02)
		if i % 3 == 1: b.add_light(Vector3(x, 4.2, -13.6), Color(1, .78, .48), 7., 11., "flicker" if i == 4 else "")
		if i in [0, 6]: b.parking.append(Transform3D(Basis(Vector3.UP, PI), Vector3(x, .15, -9.3)))
		if i % 2: junk(b, Vector3(x + 2.4, Y + 1.1, -14.6), 3, .7)
	b._pole(Vector3(8., Y, 13.6), Color(1, .72, .4), 58.); cars(b, -4.5, 3, 12.8, 0., .7); b._dumpster(Vector3(13., Y, 14.), 0.)

static func _canyon(b: Block) -> void: # deep between towers: neon, steam and a parcel office that never closes
	island(b, -10., -7., 9., 1.4, 4); annex(b, 32., -9., 42., 8., 6); annex(b, -42., -16., -31., 6., 5)
	hut(b, -2., 11.6, 11., "NITE EXPRESS PARCELS", Color(1, .55, .10), Color(.86, .95, 1.), "laundry"); place(b, "courier", Vector3(-2., Y, 5.8), PI); people(b, Vector3(5.8, Y, 6.8), 2, .9)
	var q := [["BATHS", Color(1, .25, .45), -30.], ["ROOMS", Color(.3, .9, 1.), -8.], ["NOODLES", Color(1, .72, .15), 30.], ["MAH JONG", Color(.3, 1., .45), 6.]]
	for i in 4: # signs on the back walls
		var nz := -15.86 if i % 2 == 0 else 15.86; b.add_neon(Transform3D(Basis(Vector3.UP, 0. if nz < 0. else PI), Vector3(q[i][2], 5. + i * .9, nz)), q[i][0], q[i][1], .9, 6., "Tilt", i == 2); b.add_light(Vector3(q[i][2], 4.6, nz * .88), q[i][1], 7., 11., "flicker" if i == 2 else "")
	for i in 4: b.steam_spots.append(Vector3(-32. + i * 21., Y, -7. + (i % 2) * 14.))
	for i in 7: b.add_ac(Transform3D(Basis(Vector3.UP, 0.).scaled(Vector3(.9, .8, 1.)), Vector3(-36. + i * 4.6, Y + .5 + (i % 2) * 2.4, -15.6)), i % 2 == 0)
	cars(b, 20., 6, 12.8, 0., .6); cars(b, -38., 4, 12.8, 0., .6); b._dumpster(Vector3(-22., Y, -14.2), 0.); b._dumpster(Vector3(3., Y, -14.2), 0.); junk(b, Vector3(-14., Y, -14.2), 9, 3.); junk(b, Vector3(33., Y, -13.8), 8, 3.); fire(b, Vector3(26.5, Y, -11.)); people(b, Vector3(26.5, Y, -11.), 3, 1.3); b._pole(Vector3(39.6, Y, -13.6), Color(1, .74, .45), 42.)

static func _market(b: Block) -> void: # night market under tarpaulins and strings of bulbs
	var tarps := [Color(.10, .22, .42), Color(.42, .09, .06), Color(.12, .30, .18), Color(.52, .40, .14), Color(.38, .38, .36)]
	for i in 7: stall(b, Vector3(-37. + i * 5.0, Y, 9.2), PI, tarps[i % 5], i)
	for i in 6: stall(b, Vector3(-8. + i * 5.0, Y, -9.2), 0., tarps[(i + 2) % 5], i + 1)
	for i in 6: bulbs(b, Vector3(-36. + i * 12.5, 5.6, 15.8), Vector3(-34. + i * 12.5, 5.4, -15.8), 1.5, true)
	hut(b, 34.5, 11.6, 10., "HOT DUMPLINGS", Color(1, .32, .12), Color(1, .80, .5)); place(b, "food", Vector3(34.5, Y, 5.8), PI); people(b, Vector3(30., Y, 6.2), 2, .9)
	for i in 5: people(b, Vector3(-34. + i * 7.4, Y, 6.7), 2, .8); 
	for i in 3: people(b, Vector3(-5. + i * 9., Y, -6.8), 2, .8)
	junk(b, Vector3(-20., Y, 13.6), 14, 14.); junk(b, Vector3(6., Y, -13.6), 14, 12.); container(b, Vector3(-36., Y, -12.6), 0., Color(.10, .22, .20), true); b._pole(Vector3(39.4, Y, -13.6), Color(1, .78, .5), 46.); b.parking.append(Transform3D(Basis(Vector3.UP, PI * .5), Vector3(32., .15, -10.4)))

static func _hotel(b: Block) -> void: # the hotel's court, where people with fast cars meet
	annex(b, -42., -7., -33., 7., 3); annex(b, 33., -9., 42., 8., 4); island(b, -7., -4., 13., 3.2, 3, "VALET", Color(1, .8, .3))
	place(b, "race", Vector3(6., Y, 9.2), PI * .5); cars(b, 14., 9, 12.8, 0., .75); cars(b, -40., 6, 12.8, 0., .7); cars(b, -38., 8, -12.8, PI, .6); people(b, Vector3(6., Y, 12.6), 5, 1.8, PI + .2, TAU - .2)
	b.add_neon(Transform3D(Basis(Vector3.UP, PI), Vector3(4., 4.6, 15.86)), "HOTEL GARAGE", Color(1, .3, .12), .7, 7.); b.add_light(Vector3(4., 3.8, 13.6), Color(1, .42, .22), 8., 12.); bulbs(b, Vector3(-9., 5.4, 15.8), Vector3(-7., 5.2, -15.8), 1.2); bulbs(b, Vector3(12., 5.4, 15.8), Vector3(14., 5.2, -15.8), 1.2)
	var stone := Mat.surf("stone", 1.8, Color(.62, .62, .6), {"desat": .7}); b.late.lathe(stone, Vector3(3., Y, -10.6), PackedVector2Array([Vector2(2.4, 0), Vector2(2.4, .5), Vector2(2.15, .55), Vector2(2.1, .32), Vector2(.5, .32), Vector2(.4, 1.3), Vector2(1., 1.55), Vector2(.2, 1.5), Vector2(0, 2.1)]), 24); b.add_box(Vector3(3., .7, -10.6), Vector3(3.8, 1.4, 3.8)); for x: float in [-3.5, 9.5]: b._tree(Vector3(x, Y, -12.5), 8.)
	b._bench(Vector3(3., Y, -14.6), PI); b._pole(Vector3(-20.6, Y, 13.6), Color(1, .78, .5), 54.); b._pole(Vector3(31., Y, -13.6), Color(1, .78, .5), 54.); junk(b, Vector3(36., Y, -13.8), 7, 2.4); b._dumpster(Vector3(28.6, Y, -14.), 0.)
