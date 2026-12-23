class_name Props
## Detailed street furniture, drawn into a Place's shared mesh so a whole block still costs a few draw calls.
## Everything stands on local y = 0 and faces local +Z unless it says otherwise.
const CELLS := {
	"pump": [0, 0, 640, 900], "topper": [640, 0, 640, 180], "price": [640, 180, 640, 720], "ice": [1280, 0, 512, 640], "cola": [1280, 640, 512, 900], "news": [0, 900, 320, 400],
	"newshead": [320, 900, 320, 100], "mail": [320, 1000, 320, 200], "dial": [320, 1200, 200, 200], "air": [640, 900, 320, 480], "nosmoke": [960, 900, 320, 320], "rates": [960, 1220, 320, 460],
	"oil": [640, 1380, 320, 100], "propane": [0, 1300, 320, 240], "board": [1280, 1540, 512, 300], "fascia": [0, 1700, 1280, 160], "self": [1792, 0, 256, 128], "pay": [1792, 128, 256, 128], "clean": [1792, 256, 256, 128], "coffee": [1792, 384, 256, 128],
}

static func ink(glow := 0.) -> StandardMaterial3D:
	var key := "print|%s" % glow
	if Mat.cache.has(key): return Mat.cache[key]
	var m := StandardMaterial3D.new(); m.albedo_texture = Mat.tex("prints_c"); m.vertex_color_use_as_albedo = true; m.albedo_color = Color(.72, .72, .72); m.roughness = .32; m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	if glow > 0.: m.emission_enabled = true; m.emission = Color.WHITE; m.emission_operator = BaseMaterial3D.EMISSION_OP_MULTIPLY; m.emission_texture = Mat.tex("prints_c"); m.emission_energy_multiplier = glow
	Mat.cache[key] = m; return m
## A printed panel, w by h metres, centred on t and facing its +Z.
static func face(k: Kit, n: String, t: Transform3D, w: float, h: float, glow := 0.) -> void:
	var c: Array = CELLS[n]; var was := k.xf; k.xf = was * t; w *= .5; h *= .5
	k.quad(ink(glow), Vector3(-w, -h, 0), Vector3(w, -h, 0), Vector3(w, h, 0), Vector3(-w, h, 0), Color.WHITE, Rect2((c[0] + 1.5) / 2048., (c[1] + 1.5) / 2048., (c[2] - 3.) / 2048., (c[3] - 3.) / 2048.)); k.xf = was
static func at(p: Vector3, yaw := 0.) -> Transform3D: return Transform3D(Basis(Vector3.UP, yaw), p)

static func enamel(c: Color, grime := .35) -> ShaderMaterial: return Mat.surf("plaster", 2., Color(minf(1., c.r * 1.7), minf(1., c.g * 1.7), minf(1., c.b * 1.7)), {"desat": .95, "rough_mul": .42, "normal_power": .12, "grime": grime})
static func steel(c := Color(.55, .56, .58)) -> ShaderMaterial: return Mat.surf("shutter", 1.1, c, {"metal": .85, "normal_power": .1, "rough_mul": .55, "desat": .8})
static func rubber() -> ShaderMaterial: return Mat.surf("leather", 1., Color(.035, .035, .038), {"grime": .3})
static func white() -> ShaderMaterial: return enamel(Color(.70, .70, .68))
static func red() -> ShaderMaterial: return enamel(Color(.46, .035, .025))
static func yellow() -> ShaderMaterial: return enamel(Color(.72, .48, .05), .5)

## Smooth line through the points.
static func bend(p: Array, n := 5) -> PackedVector3Array:
	var out := PackedVector3Array()
	for i in p.size() - 1:
		for j in n: out.append((p[i] as Vector3).cubic_interpolate(p[i + 1], p[maxi(i - 1, 0)], p[mini(i + 2, p.size() - 1)], float(j) / n))
	out.append(p[-1]); return out

# ---- gas station ---------------------------------------------------------------------------------------------
## Two-sided pump: grade buttons and price reels on both faces, a hose and nozzle at each end, a lit sign on top.
static func pump(pl: Place, t: Transform3D) -> void:
	var k := pl.late; k.xf = t; var wh := white(); var st := steel(); var rb := rubber(); var rd := red(); var dark := Mat.surf("leather", 1., Color(.07, .07, .08))
	k.rbox(dark, Vector3(-.50, 0, -.27), Vector3(1., .10, .54), .015); k.rbox(st, Vector3(-.46, .10, -.225), Vector3(.92, .55, .45), .02); k.rbox(wh, Vector3(-.46, .66, -.205), Vector3(.92, 1.12, .41), .035)
	for sx: float in [-1., 1.]: k.rbox(rd, Vector3(sx * .47 - .035, .10, -.24), Vector3(.07, 1.74, .48), .025)
	k.rbox(dark, Vector3(-.40, 1.78, -.12), Vector3(.80, .06, .24), .01); k.rbox(wh, Vector3(-.55, 1.84, -.17), Vector3(1.10, .33, .34), .04)
	for s: float in [-1., 1.]:
		k.xf = t; var f := at(Vector3.ZERO, 0. if s > 0. else PI)
		face(k, "pump", f * at(Vector3(0, 1.215, .2085)), .76, 1.069, .34); face(k, "topper", f * at(Vector3(0, 2.005, .1735)), .98, .276, 1.1)
		k.xf = t * f; k.rbox(st, Vector3(-.40, 1.745, .19), Vector3(.80, .03, .07), .01); k.rbox(st, Vector3(-.40, .665, .19), Vector3(.80, .025, .045), .008) # hood and sill round the face
		for i in 6: k.box(dark, Vector3(-.36, .20 + i * .035, .2255), Vector3(.40, .014, .002)) # vents
		k.rbox(st, Vector3(.14, .17, .222), Vector3(.24, .40, .012), .005); k.lathe(dark, Vector3(.34, .37, .2), PackedVector2Array([Vector2(.02, 0), Vector2(.02, .03)]), 8); face(k, "nosmoke", at(Vector3(.255, .42, .2365)), .16, .16)
		# hose from the top of the post, down in a loop, and up to the nozzle in its holster
		k.xf = t * (Transform3D.IDENTITY if s > 0. else Transform3D(Basis(Vector3.UP, PI), Vector3.ZERO)); var x := .505
		k.rbox(dark, Vector3(x, .86, -.085), Vector3(.075, .36, .17), .02); k.rbox(st, Vector3(x, 1.22, -.07), Vector3(.03, .16, .14), .01)
		k.tube(st, PackedVector3Array([Vector3(x - .03, 1.72, 0), Vector3(x + .06, 1.72, 0), Vector3(x + .09, 1.69, 0)]), .022, 8, Color.WHITE, -1., true)
		k.tube(rb, bend([Vector3(x + .09, 1.70, 0), Vector3(x + .17, 1.45, .01), Vector3(x + .24, .95, .04), Vector3(x + .24, .48, .06), Vector3(x + .18, .27, .05), Vector3(x + .13, .45, .02), Vector3(x + .125, .95, 0), Vector3(x + .12, 1.26, 0)]), .0165, 8)
		k.tube(rd if s > 0. else enamel(Color(.03, .22, .10)), bend([Vector3(x + .12, 1.26, 0), Vector3(x + .115, 1.33, 0), Vector3(x + .085, 1.38, 0)], 3), .027, 8, Color.WHITE, .024, true) # grip
		k.tube(st, bend([Vector3(x + .085, 1.38, 0), Vector3(x + .055, 1.36, 0), Vector3(x + .045, 1.24, 0), Vector3(x + .042, 1.10, 0)], 3), .012, 8)
		k.tube(dark, bend([Vector3(x + .12, 1.27, 0), Vector3(x + .19, 1.29, 0), Vector3(x + .185, 1.38, 0), Vector3(x + .10, 1.39, 0)], 3), .006, 5); k.tube(st, PackedVector3Array([Vector3(x + .13, 1.29, 0), Vector3(x + .155, 1.36, 0)]), .005, 5)
	k.xf = Transform3D.IDENTITY; pl.add_box(t * Vector3(0, 1.05, 0), Vector3(1.1, 2.1, .5), t.basis.get_euler().y)

static func bollard(pl: Place, p: Vector3, h := .95) -> void:
	var k := pl.late; k.lathe(yellow(), p, PackedVector2Array([Vector2(.095, 0), Vector2(.095, .03), Vector2(.078, .04), Vector2(.078, h - .05), Vector2(.055, h - .01), Vector2(0, h)]), 14)
	for y: float in [.55, .72]: k.lathe(red(), p, PackedVector2Array([Vector2(.0795, h * y), Vector2(.0795, h * y + .07)]), 14)
	pl.add_box(p + Vector3(0, h * .5, 0), Vector3(.18, h, .18))

## Bin with a lid, a bucket and squeegee hung on it, and paper towels.
static func service_bin(pl: Place, t: Transform3D) -> void:
	var k := pl.late; k.xf = t; var gn := enamel(Color(.04, .16, .10), 1.); var st := steel(); var blue := enamel(Color(.05, .16, .40)); var dark := rubber()
	k.rbox(gn, Vector3(-.21, .03, -.21), Vector3(.42, .72, .42), .04); k.rbox(gn, Vector3(-.225, .75, -.225), Vector3(.45, .22, .45), .06); k.rbox(dark, Vector3(-.15, .80, .19), Vector3(.30, .12, .04), .01); face(k, "clean", at(Vector3(0, .50, .2115)), .30, .15)
	k.rbox(blue, Vector3(.215, .42, -.11), Vector3(.17, .24, .22), .02); k.rbox(dark, Vector3(.235, .63, -.09), Vector3(.13, .035, .18), .005)
	k.tube(yellow(), PackedVector3Array([Vector3(.30, .55, .02), Vector3(.34, 1.08, -.03)]), .010, 6, Color.WHITE, -1., true); k.rbox(st, Vector3(.24, 1.07, -.05), Vector3(.20, .03, .03), .006)
	k.rbox(steel(Color(.75, .75, .76)), Vector3(-.16, .97, -.10), Vector3(.32, .24, .16), .015); k.rbox(white(), Vector3(-.12, .955, -.05), Vector3(.24, .02, .07), .003); k.xf = Transform3D.IDENTITY; pl.add_box(t.origin + Vector3(0, .5, 0), Vector3(.45, 1., .45))

## Little rack with rows of oil bottles.
static func oil_rack(pl: Place, t: Transform3D) -> void:
	var k := pl.late; k.xf = t; var st := steel(Color(.35, .35, .37)); var cols := [Color(.50, .33, .04), Color(.05, .16, .42), Color(.42, .04, .03), Color(.04, .22, .10)]
	for x: float in [-.36, .36]: k.rbox(st, Vector3(x - .015, 0, -.16), Vector3(.03, 1.15, .32), .006)
	for r in 3:
		var y := .12 + r * .34; k.rbox(st, Vector3(-.36, y, -.15), Vector3(.72, .02, .30), .004)
		for i in 7: var c := enamel(cols[(i + r) % 4], .3); var p := Vector3(-.30 + i * .10, y + .02, .06); k.rbox(c, p + Vector3(-.043, 0, -.03), Vector3(.086, .19, .065), .014); k.lathe(c, p + Vector3(.018, .185, 0), PackedVector2Array([Vector2(.02, 0), Vector2(.015, .025), Vector2(.015, .05), Vector2(0, .052)]), 7)
	for r in 3: for q in 2: face(k, "oil", at(Vector3(-.16 + q * .32, .12 + r * .34 + .115, .0965)), .33, .075)
	k.xf = Transform3D.IDENTITY; pl.add_box(t.origin + Vector3(0, .55, 0), Vector3(.75, 1.1, .4), t.basis.get_euler().y)

static func island(pl: Place, x: float, z0: float, z1: float) -> void:
	var k := pl.late; var y := Place.KERB; var c := Mat.surf("concrete", 2., Color(.62, .61, .58), {"desat": .8}); k.rbox(yellow(), Vector3(x - .72, y - .05, z0), Vector3(1.44, .185, z1 - z0), .05); k.rbox(c, Vector3(x - .69, y, z0 + .03), Vector3(1.38, .152, z1 - z0 - .06), .02)
	pl.add_box(Vector3(x, y + .07, (z0 + z1) * .5), Vector3(1.44, .16, z1 - z0)); y += .152
	for z: float in [9.0, 14.0]: pump(pl, at(Vector3(x, y, z), PI * .5))
	for z: float in [z0 + .28, z1 - .28]: bollard(pl, Vector3(x, y, z))
	service_bin(pl, at(Vector3(x + .02, y, 12.55), PI * .5)); oil_rack(pl, at(Vector3(x, y, 10.5), PI * .5 if x < 1. else -PI * .5))
	# canopy column with a wrapped foot
	k.rbox(white(), Vector3(x - .16, y, 11.34), Vector3(.32, 4.75, .32), .03); k.rbox(red(), Vector3(x - .19, y, 11.31), Vector3(.38, 1.05, .38), .03); k.rbox(steel(), Vector3(x - .20, y + 1.05, 11.30), Vector3(.40, .04, .40), .01)
	for s: float in [-1., 1.]: face(k, "self" if x < 5. else "pay", at(Vector3(x + s * .163, y + 2.35, 11.5), PI * .5 * s), .30, .15); face(k, "nosmoke", at(Vector3(x + s * .193, y + .72, 11.5), PI * .5 * s), .27, .27)
	k.tube(steel(Color(.4, .4, .4)), PackedVector3Array([Vector3(x + .05, y + .02, 11.24), Vector3(x + .05, 5., 11.24)]), .035, 8) # rain pipe
	pl.add_box(Vector3(x, 2.5, 11.5), Vector3(.4, 5., .4))

static func canopy(pl: Place, r: Rect2, y: float) -> void:
	var k := pl.late; var a := r.position; var b := r.end; var c := r.get_center(); var h := .80; var wh := white()
	k.box(Mat.surf("roof", 2.5, Color(.35, .35, .36)), Vector3(a.x + .05, y + .06, a.y + .05), Vector3(r.size.x - .1, h - .16, r.size.y - .1), Color.WHITE, 4)
	k.quad(Mat.surf("corrugated", 2.4, Color(.66, .67, .66), {"desat": .9, "expose": 0., "grime": .35, "normal_power": .6}), Vector3(a.x, y + .06, a.y), Vector3(b.x, y + .06, a.y), Vector3(b.x, y + .06, b.y), Vector3(a.x, y + .06, b.y))
	for s: float in [-1., 1.]:
		for i in 5: face(k, "fascia", at(Vector3(a.x + r.size.x * (i + .5) / 5., y + h * .5, c.y + s * (r.size.y * .5 + .02)), 0. if s > 0. else PI), r.size.x / 5., h, .55)
		for i in 2: face(k, "fascia", at(Vector3(c.x + s * (r.size.x * .5 + .02), y + h * .5, a.y + r.size.y * (i + .5) / 2.), PI * .5 * s), r.size.y / 2., h, .55)
		for q: Array in [[y - .035, .06], [y + h - .02, .06]]: k.rbox(steel(), Vector3(a.x - .06, q[0], c.y + s * (r.size.y * .5 + .03) - .04), Vector3(r.size.x + .12, q[1], .08), .015); k.rbox(steel(), Vector3(c.x + s * (r.size.x * .5 + .03) - .04, q[0], a.y - .06), Vector3(.08, q[1], r.size.y + .12), .015)
	var lens := Mat.emissive(Color(.86, .95, 1.), 5.)
	for x: float in [-13.4, -8.4, -2.7, 2.7, 8.4, 13.4]: for z: float in [6.6, 11.5, 16.4]:
		k.rbox(wh, Vector3(x - .42, y - .03, z - .42), Vector3(.84, .10, .84), .02); k.quad(lens, Vector3(x - .33, y - .034, z - .33), Vector3(x + .33, y - .034, z - .33), Vector3(x + .33, y - .034, z + .33), Vector3(x - .33, y - .034, z + .33))

static func price_sign(pl: Place, p: Vector3) -> void:
	var k := pl.late; k.xf = at(p); var st := steel(Color(.45, .46, .48)); var br := Mat.surf("brickRed", 1.6, Color(.75, .7, .68)); k.rbox(br, Vector3(-1.9, 0, -.55), Vector3(3.8, .62, 1.1), .02); k.rbox(Mat.surf("stone", 1.6, Color(.8, .8, .78), {"desat": .7}), Vector3(-1.95, .62, -.60), Vector3(3.9, .09, 1.2), .02)
	for x: float in [-1.3, 1.3]: k.rbox(st, Vector3(x - .11, .7, -.11), Vector3(.22, 6.5, .22), .02)
	k.rbox(st, Vector3(-1.72, 3.05, -.27), Vector3(3.44, 3.86, .54), .05); k.rbox(red(), Vector3(-1.80, 6.86, -.32), Vector3(3.60, .16, .64), .04); k.rbox(red(), Vector3(-1.80, 2.98, -.32), Vector3(3.60, .12, .64), .04)
	for s: float in [-1., 1.]: face(k, "price", at(Vector3(0, 4.97, s * .274), 0. if s > 0. else PI), 3.26, 3.67, .75)
	k.xf = Transform3D.IDENTITY; pl.add_box(p + Vector3(0, 1.5, 0), Vector3(3.8, 3., 1.1)); for s: float in [-1., 1.]: pl.add_light(p + Vector3(0, 4.4, s * 1.7), Color(1, .90, .80), 2.6, 9.)

static func ice_box(pl: Place, t: Transform3D) -> void:
	var k := pl.late; k.xf = t; var st := steel(); k.rbox(rubber(), Vector3(-.76, 0, -.36), Vector3(1.52, .12, .72), .01); k.rbox(white(), Vector3(-.80, .12, -.40), Vector3(1.60, 1.95, .80), .035); face(k, "ice", at(Vector3(0, 1.10, .405)), 1.50, 1.875, .10)
	for x: float in [-.12, .12]: k.tube(st, bend([Vector3(x, .72, .40), Vector3(x, .74, .45), Vector3(x, .98, .45), Vector3(x, 1.00, .40)], 3), .013, 6)
	k.rbox(st, Vector3(-.81, 1.41, .38), Vector3(1.62, .03, .05), .008); k.xf = Transform3D.IDENTITY; pl.add_box(t.origin + Vector3(0, 1., 0), Vector3(1.6, 2., .8), t.basis.get_euler().y)

static func vending(pl: Place, t: Transform3D) -> void:
	var k := pl.late; k.xf = t; k.rbox(enamel(Color(.28, .03, .05)), Vector3(-.50, .05, -.40), Vector3(1.0, 1.82, .78), .03); k.rbox(rubber(), Vector3(-.47, 0, -.36), Vector3(.94, .06, .70), .01); face(k, "cola", at(Vector3(0, .965, .3835)), .955, 1.68, .85)
	k.rbox(rubber(), Vector3(-.36, .13, .37), Vector3(.50, .13, .045), .01); k.xf = Transform3D.IDENTITY; pl.add_light(t * Vector3(0, 1.1, 1.), Color(1, .55, .45), 1.1, 4.); pl.add_box(t.origin + Vector3(0, .95, 0), Vector3(1., 1.9, .8), t.basis.get_euler().y)

## Wire cage of gas bottles.
static func propane(pl: Place, t: Transform3D) -> void:
	var k := pl.late; k.xf = t; var st := steel(Color(.40, .41, .43)); var tank := enamel(Color(.62, .62, .60), 1.)
	for x: float in [-.8, 0., .8]: for z: float in [-.33, .33]: k.rbox(st, Vector3(x - .02, 0, z - .02), Vector3(.04, 1.55, .04), .006)
	for y: float in [.08, .78, 1.52]: k.rbox(st, Vector3(-.82, y, -.35), Vector3(1.64, .03, .70), .006)
	for i in 23: var x := -.78 + i * .071; k.tube(st, PackedVector3Array([Vector3(x, .1, .345), Vector3(x, 1.52, .345)]), .004, 4)
	for y: float in [.30, .52, .98, 1.22]: k.tube(st, PackedVector3Array([Vector3(-.8, y, .345), Vector3(.8, y, .345)]), .004, 4)
	for r in 2: for i in 4: k.lathe(tank, Vector3(-.59 + i * .39, .11 + r * .70, 0), PackedVector2Array([Vector2(.12, 0), Vector2(.12, .03), Vector2(.155, .06), Vector2(.158, .30), Vector2(.12, .38), Vector2(.03, .41), Vector2(.03, .44)]), 14); k.lathe(tank, Vector3(-.59 + i * .39, .11 + r * .70, 0), PackedVector2Array([Vector2(.10, .40), Vector2(.10, .52)]), 12)
	face(k, "propane", at(Vector3(0, 1.80, .30)), .72, .54); k.rbox(st, Vector3(-.38, 1.52, .26), Vector3(.76, .56, .03), .01); k.xf = Transform3D.IDENTITY; pl.add_box(t.origin + Vector3(0, .8, 0), Vector3(1.64, 1.6, .7), t.basis.get_euler().y)

## Coin-operated air and water with a coiled hose.
static func air(pl: Place, t: Transform3D) -> void:
	var k := pl.late; k.xf = t; var blue := enamel(Color(.05, .15, .38)); k.rbox(Mat.surf("concrete", 1.5, Color(.6, .6, .58)), Vector3(-.45, 0, -.40), Vector3(.90, .12, .80), .03); k.rbox(blue, Vector3(-.27, .12, -.19), Vector3(.54, 1.40, .38), .04); k.rbox(steel(), Vector3(-.29, 1.52, -.21), Vector3(.58, .05, .42), .02); face(k, "air", at(Vector3(0, 1.06, .195)), .46, .69, .35)
	k.rbox(steel(), Vector3(.27, 1.10, -.05), Vector3(.14, .035, .10), .01); var coil := PackedVector3Array(); for i in 73: var a := i * TAU / 18.; coil.append(Vector3(.33 + i * .0011, .86 + cos(a) * .25, sin(a) * .17))
	k.tube(rubber(), coil, .012, 6); k.tube(rubber(), bend([Vector3(.33, 1.11, 0), Vector3(.40, .60, .16), Vector3(.45, .20, .30), Vector3(.62, .135, .42), Vector3(.80, .135, .30)]), .012, 6); k.xf = Transform3D.IDENTITY; pl.add_box(t.origin + Vector3(0, .8, 0), Vector3(.6, 1.6, .5), t.basis.get_euler().y)
	bollard(pl, t * Vector3(-.75, 0, .35)); bollard(pl, t * Vector3(.95, 0, .35))

## Filler caps for the tanks under the forecourt.
static func tank_lids(pl: Place, p: Vector3) -> void:
	for i in 4: pl.late.lathe([white(), enamel(Color(.05, .16, .40)), red(), yellow()][i], p + Vector3(i * 1.1, 0, 0), PackedVector2Array([Vector2(.31, 0), Vector2(.30, .008), Vector2(.24, .008)]), 24); pl.late.lathe(steel(Color(.22, .22, .23)), p + Vector3(i * 1.1, .001, 0), PackedVector2Array([Vector2(.24, .008), Vector2(.03, .010), Vector2(0, .010)]), 24)

# ---- streets -------------------------------------------------------------------------------------------------
static func mailbox(pl: Place, t: Transform3D) -> void:
	var k := pl.late; k.xf = t; var m := Mat.surf("paintedMetal", 1.1, Color(.10, .19, .42), {"desat": .95, "grime": .8, "normal_power": .4}); var st := steel(); var pr := PackedVector2Array([Vector2(-.25, .16), Vector2(-.25, 1.0)]); for i in range(1, 12): var a := PI - PI * i / 12.; pr.append(Vector2(cos(a) * .25, 1.0 + sin(a) * .25))
	pr.append(Vector2(.25, 1.0)); pr.append(Vector2(.25, .16)); k.extrude(m, pr, -.26, .26, true)
	var rim := PackedVector2Array(); for q in pr: rim.append(Vector2(q.x * 1.045, q.y * 1.012 - .004))
	for x: float in [-.275, .25]: k.extrude(m, rim, x, x + .025, true) # flanged sides
	for sx: float in [-.21, .21]: for sz: float in [-.19, .19]: k.rbox(m, Vector3(sx - .035, 0, sz - .035), Vector3(.07, .18, .07), .01); k.rbox(m, Vector3(sx - .05, 0, sz - .05), Vector3(.10, .015, .10), .004)
	k.rbox(m, Vector3(-.21, .93, .235), Vector3(.42, .16, .035), .012); k.tube(st, bend([Vector3(-.10, 1.055, .26), Vector3(-.09, 1.07, .30), Vector3(.09, 1.07, .30), Vector3(.10, 1.055, .26)], 3), .009, 6); face(k, "mail", at(Vector3(0, .74, .2525)), .30, .1875); k.rbox(m, Vector3(-.19, .24, .235), Vector3(.38, .34, .02), .006); k.lathe(st, Vector3(.14, .42, .25), PackedVector2Array([Vector2(.015, 0), Vector2(.015, .012), Vector2(0, .012)]), 8)
	k.xf = Transform3D.IDENTITY; pl.add_box(t.origin + Vector3(0, .65, 0), Vector3(.56, 1.3, .52), t.basis.get_euler().y)

## Newspaper box: coin head, sprung door with the morning edition behind glass.
static func newsbox(pl: Place, t: Transform3D, c: Color) -> void:
	var k := pl.late; k.xf = t; var m := Mat.surf("paintedMetal", 1., c * 1.6, {"desat": 1., "grime": .9, "normal_power": .4}); var st := steel(); var dark := rubber(); k.rbox(m, Vector3(-.21, 0, -.18), Vector3(.42, .035, .36), .012); k.tube(m, PackedVector3Array([Vector3(0, .03, 0), Vector3(0, .37, 0)]), .045, 10); k.rbox(m, Vector3(-.235, .35, -.20), Vector3(.47, .62, .40), .025)
	k.extrude(m, PackedVector2Array([Vector2(-.17, .96), Vector2(.17, .96), Vector2(.13, 1.20), Vector2(-.13, 1.20)]), -.215, .215); k.rbox(m, Vector3(-.22, 1.195, -.14), Vector3(.44, .025, .28), .01)
	k.rbox(m, Vector3(-.205, .42, .19), Vector3(.41, .50, .03), .012); k.rbox(dark, Vector3(-.165, .49, .212), Vector3(.33, .37, .012), .004); face(k, "news", at(Vector3(0, .675, .2255)), .285, .345, .05); k.quad(Mat.glass(.14), Vector3(-.16, .495, .2275), Vector3(.16, .495, .2275), Vector3(.16, .855, .2275), Vector3(-.16, .855, .2275)); k.rbox(st, Vector3(-.09, .875, .215), Vector3(.18, .022, .035), .008)
	face(k, "newshead", Transform3D(Basis(Vector3.RIGHT, -.165), Vector3(-.03, 1.09, .153)), .33, .103); k.xf = t * Transform3D(Basis(Vector3.RIGHT, -.165), Vector3(.165, 1.09, .15)); k.rbox(st, Vector3(-.03, -.07, 0), Vector3(.06, .14, .012), .004); k.box(dark, Vector3(-.003, .01, .0125), Vector3(.006, .035, .001)); k.xf = Transform3D.IDENTITY; pl.add_box(t.origin + Vector3(0, .6, 0), Vector3(.47, 1.2, .4), t.basis.get_euler().y)

static func meter(pl: Place, t: Transform3D) -> void:
	var k := pl.late; k.xf = t; var st := steel(Color(.40, .41, .43)); var hd := Mat.surf("shutter", .7, Color(.30, .32, .34), {"metal": .6, "normal_power": .15, "desat": .9}); k.tube(st, PackedVector3Array([Vector3(0, 0, 0), Vector3(0, 1.06, 0)]), .028, 8); k.lathe(st, Vector3.ZERO, PackedVector2Array([Vector2(.07, 0), Vector2(.065, .02), Vector2(.03, .035)]), 10); k.lathe(hd, Vector3(0, 1.03, 0), PackedVector2Array([Vector2(.034, 0), Vector2(.045, .03), Vector2(.06, .07)]), 10)
	k.rbox(hd, Vector3(-.075, 1.09, -.055), Vector3(.15, .17, .11), .022); k.xf = t * Transform3D(Basis(Vector3.UP, PI * .5), Vector3.ZERO); var dome := PackedVector2Array([Vector2(-.072, 1.24)]); for i in range(0, 11): var a := PI - PI * i / 10.; dome.append(Vector2(cos(a) * .072, 1.265 + sin(a) * .085))
	dome.append(Vector2(.072, 1.24)); k.extrude(hd, dome, -.045, .045, true); k.xf = t
	for s: float in [-1., 1.]: face(k, "dial", at(Vector3(0, 1.285, s * .0462), 0. if s > 0. else PI), .098, .098)
	k.rbox(st, Vector3(-.035, 1.16, .053), Vector3(.07, .05, .008), .003); k.box(rubber(), Vector3(-.002, 1.172, .0615), Vector3(.004, .026, .001)); k.lathe(st, Vector3(.0, 1.115, .06), PackedVector2Array([Vector2(.012, 0), Vector2(0, .008)]), 6); k.xf = Transform3D.IDENTITY

## Wire litter basket with rubbish showing over the rim.
static func basket(pl: Place, p: Vector3) -> void:
	var k := pl.late; k.xf = at(p); var st := Mat.surf("greenMetal", 1., Color(.16, .24, .20), {"metal": .4}); for i in 20: var a := TAU * i / 20.; var d := Vector3(cos(a), 0, sin(a)); k.tube(st, PackedVector3Array([d * .22 + Vector3(0, .03, 0), d * .29 + Vector3(0, .88, 0)]), .006, 4)
	for q: Array in [[.03, .22, .012], [.30, .243, .006], [.60, .267, .006], [.88, .29, .014]]: var ring := PackedVector3Array(); for i in 25: var a := TAU * i / 24.; ring.append(Vector3(cos(a) * q[1], q[0], sin(a) * q[1])); k.tube(st, ring, q[2], 5)
	k.lathe(Mat.surf("leather", .6, Color(.05, .05, .055), {"rough_mul": .5}), Vector3.ZERO, PackedVector2Array([Vector2(.205, .05), Vector2(.265, .80), Vector2(.20, .90), Vector2(.10, .84), Vector2(0, .89)]), 16)
	k.rbox(enamel(Color(.5, .45, .36), 1.), Vector3(-.10, .84, -.05), Vector3(.13, .10, .09), .01, Color.WHITE); k.lathe(white(), Vector3(.09, .85, .07), PackedVector2Array([Vector2(.028, 0), Vector2(.036, .10), Vector2(0, .101)]), 9); face(k, "clean", at(Vector3(0, .56, .272)), .26, .13); k.xf = Transform3D.IDENTITY; pl.add_box(p + Vector3(0, .45, 0), Vector3(.52, .9, .52))

## One traffic light head with three hooded lamps; mats are its red, amber and green.
static func signal_head(k: Kit, t: Transform3D, ym: Material, mats: Array) -> void:
	k.xf = t; k.rbox(Mat.surf("leather", 1., Color(.03, .03, .032)), Vector3(-.23, -.58, .055), Vector3(.46, 1.16, .02), .008)
	for i in 3:
		var y := .32 - i * .32; k.rbox(ym, Vector3(-.155, y - .158, .02), Vector3(.31, .316, .19), .035); k.xf = t * Transform3D(Basis(Vector3.RIGHT, PI / 2), Vector3(0, y, .205)); k.lathe(mats[i], Vector3.ZERO, PackedVector2Array([Vector2(.112, 0), Vector2(.10, .028), Vector2(.05, .043), Vector2(0, .047)]), 16); k.xf = t
		for j in 9: # hood: a sleeve open below
			var a0 := lerpf(-.45, PI + .45, j / 9.); var a1 := lerpf(-.45, PI + .45, (j + 1) / 9.); var p0 := Vector3(cos(a0) * .128, y + sin(a0) * .128, .20); var p1 := Vector3(cos(a1) * .128, y + sin(a1) * .128, .20); var o0 := Vector3(0, -.012, .10 + .12 * maxf(0., sin(a0))); var o1 := Vector3(0, -.012, .10 + .12 * maxf(0., sin(a1))); k.quad(ym, p0, p0 + o0, p1 + o1, p1); k.quad(ym, p1, p1 + o1, p0 + o0, p0, Color(.25, .25, .25))
	k.xf = Transform3D.IDENTITY

## Attendant's hut: glazed on all sides, with a lamp, stool and rate board.
static func booth(pl: Place, t: Transform3D) -> void:
	var k := pl.late; k.xf = t; var w := Mat.surf("paintedMetal", 1.5, Color(.50, .52, .48), {"desat": .6, "normal_power": .4}); var st := steel(); k.rbox(Mat.surf("concrete", 1.6, Color(.6, .6, .58)), Vector3(-1.35, 0, -1.35), Vector3(2.7, .14, 2.7), .03); k.rbox(rubber(), Vector3(-1.1, .14, -1.1), Vector3(2.2, .02, 2.2), .004)
	for x: float in [-1.12, 1.04]: for z: float in [-1.12, 1.04]: k.rbox(w, Vector3(x, .14, z), Vector3(.08, 2.36, .08), .012)
	for i in 4:
		var f := at(Vector3.ZERO, i * PI * .5); k.xf = t * f; k.rbox(w, Vector3(-1.08, 2.28, 1.05), Vector3(2.16, .20, .06), .012)
		if i == 1: k.rbox(w, Vector3(-.45, .16, 1.05), Vector3(.90, .95, .045), .012); k.rbox(st, Vector3(.30, 1.12, 1.09), Vector3(.10, .03, .05), .008); for x: float in [-.49, .42]: k.rbox(w, Vector3(x, .14, 1.04), Vector3(.07, 2.16, .07), .012)
		if i == 1: k.rbox(w, Vector3(-1.08, .14, 1.06), Vector3(.60, .98, .05), .012); k.rbox(w, Vector3(.48, .14, 1.06), Vector3(.60, .98, .05), .012)
		else: k.rbox(w, Vector3(-1.08, .14, 1.06), Vector3(2.16, .98, .05), .012); k.rbox(w, Vector3(-.03, 1.12, 1.06), Vector3(.05, 1.18, .05), .01)
		k.rbox(st, Vector3(-1.08, 1.11, 1.02), Vector3(2.16, .035, .14), .01); k.quad(Mat.glass(.16), Vector3(-1.05, 1.15, 1.085), Vector3(1.05, 1.15, 1.085), Vector3(1.05, 2.28, 1.085), Vector3(-1.05, 2.28, 1.085))
	k.xf = t; k.rbox(w, Vector3(-1.42, 2.46, -1.42), Vector3(2.84, .14, 2.84), .04); k.rbox(st, Vector3(-1.44, 2.55, -1.44), Vector3(2.88, .05, 2.88), .015); k.rbox(Mat.emissive(Color(1, .90, .72), 4.), Vector3(-.5, 2.43, -.06), Vector3(1., .03, .12), .01)
	k.rbox(Mat.surf("wood", 1., Color(.5, .4, .3)), Vector3(-1., .95, .55), Vector3(2., .04, .48), .01); k.tube(st, PackedVector3Array([Vector3(0, .16, -.1), Vector3(0, .72, -.1)]), .03, 8); k.lathe(rubber(), Vector3(0, .72, -.1), PackedVector2Array([Vector2(.17, 0), Vector2(.19, .04), Vector2(.17, .08), Vector2(0, .09)]), 14); k.rbox(rubber(), Vector3(.45, .99, .62), Vector3(.26, .16, .22), .02)
	k.xf = Transform3D.IDENTITY; pl.add_light(t * Vector3(0, 2.1, 0), Color(1, .86, .66), 3.2, 6.); pl.add_box(t.origin + Vector3(0, 1.3, 0), Vector3(2.4, 2.6, 2.4), t.basis.get_euler().y)

static func rate_board(pl: Place, t: Transform3D) -> void:
	var k := pl.late; k.xf = t; var st := steel(); for x: float in [-.42, .42]: k.tube(st, PackedVector3Array([Vector3(x, 0, 0), Vector3(x, 2.35, 0)]), .03, 8, Color.WHITE, -1., true)
	k.rbox(st, Vector3(-.50, .85, .02), Vector3(1., 1.44, .06), .02); face(k, "rates", at(Vector3(0, 1.57, .0835)), .94, 1.35, .10); k.xf = Transform3D.IDENTITY; pl.add_box(t.origin + Vector3(0, 1.2, 0), Vector3(1., 2.4, .12), t.basis.get_euler().y)

## A striped arm standing open beside the way in.
static func gate(pl: Place, p: Vector3) -> void:
	var k := pl.late; k.xf = at(p); k.rbox(yellow(), Vector3(-.17, 0, -.15), Vector3(.34, 1.05, .30), .03); k.rbox(steel(), Vector3(-.19, 1.05, -.17), Vector3(.38, .04, .34), .012); k.xf = at(p) * Transform3D(Basis(Vector3.BACK, 1.28), Vector3(.0, .90, .19))
	for i in 9: k.rbox(red() if i % 2 == 0 else white(), Vector3(-.25 + i * .42, -.05, -.02), Vector3(.42, .10, .04), .008)
	k.xf = Transform3D.IDENTITY; pl.add_box(p + Vector3(0, .5, 0), Vector3(.35, 1., .3))

## Backboard with a chain net. Faces local +Z.
static func hoop(pl: Place, t: Transform3D) -> void:
	var k := pl.late; k.xf = t; var st := steel(Color(.33, .33, .34)); k.tube(st, bend([Vector3(0, 0, -1.2), Vector3(0, 2.4, -1.2), Vector3(0, 3.15, -.95), Vector3(0, 3.4, -.1)], 5), .075, 10, Color.WHITE, .055); k.tube(st, PackedVector3Array([Vector3(0, 2.75, -1.12), Vector3(0, 3.1, -.08)]), .03, 7); for x: float in [-.5, .5]: k.tube(st, PackedVector3Array([Vector3(0, 3.38, -.35), Vector3(x, 3.75, -.05)]), .02, 6)
	k.rbox(white(), Vector3(-.92, 2.95, -.05), Vector3(1.84, 1.08, .05), .015); face(k, "board", at(Vector3(0, 3.49, .0035)), 1.80, 1.05); var ring := PackedVector3Array(); for i in 25: ring.append(Vector3(cos(TAU * i / 24.) * .23, 3.05, .40 + sin(TAU * i / 24.) * .23))
	var org := enamel(Color(.62, .16, .03)); k.tube(org, ring, .011, 6); k.rbox(org, Vector3(-.09, 2.99, 0), Vector3(.18, .10, .18), .01)
	for i in 12: for s: float in [-1., 1.]: # crossing strands
		var strand := PackedVector3Array(); for j in 5: var a := TAU * (i + s * j * .5) / 12.; var r := lerpf(.225, .13, pow(j / 4., .7)); strand.append(Vector3(cos(a) * r, 3.045 - j * .10, .40 + sin(a) * r))
		k.tube(st, strand, .0035, 3)
	k.xf = Transform3D.IDENTITY; pl.add_box(t * Vector3(0, 1.5, -1.2), Vector3(.2, 3, .2))
