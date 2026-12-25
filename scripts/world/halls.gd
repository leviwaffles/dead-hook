class_name Halls
## Two houses that can be walked into, away from the story block: the Mercer Savings Bank and the 7th Precinct. This makes the walls, once,
## as part of their block. Whatever moves in them, people included, belongs to Bank and Station.
## Places are given as u, metres from the wall at the left when one stands in the street and looks at the house, and v, metres in from the street.
const BANK := Vector2i(3, 0)
const STATION := Vector2i(5, 0)
const FLOOR := 0.16
const WIDE := 24.0
const DEEP := 14.0
const TOP := 7.35                          # the roof of the bank
const TALL := 6.5                          # its hall
const LOW := 3.2                           # and the rooms behind
const HOLE := Rect2(11.0, 8.3, 2.0, 1.4)   # the skylight: u, v
const VAULT := Rect2(7.5, 10.5, 9.0, 3.1)
const PLATE := 12.0                        # u of the steel door between the vault and the yard
const BACK := 20.5                         # and of the staff door beside it
const BANK_X := 4.0                        # where the house stands in its row
const STATION_X := 10.0


## In the space of the block.
static func bank(u: float, v: float, y := 0.0) -> Vector3:
	return Vector3(BANK_X + u, y, 30.0 - v)


static func station(u: float, v: float, y := 0.0) -> Vector3:
	return Vector3(STATION_X - u, y, -30.0 + v)


## A frame for a kit: a box between two places in u and v.
static func _span(f: Callable, u: float, v: float, w: float, d: float, y: float, h: float) -> Array:
	var a: Vector3 = f.call(u, v, y)
	var e: Vector3 = f.call(u + w, v + d, y + h)
	return [Vector3(minf(a.x, e.x), y, minf(a.z, e.z)), Vector3(w, h, d)]


static func block(b: Place, f: Callable, m: Material, u: float, v: float, w: float, d: float, y: float, h: float, solid := true, c := Color.WHITE) -> void:
	var s := _span(f, u, v, w, d, y, h)
	if m:
		b.late.box(m, s[0], s[1], c)
	if solid:
		b.add_box(s[0] + s[1] * 0.5, s[1])


## A wall with openings in it. along: true when it runs across the front (u), false when it runs inwards (v). holes: [from, to, low, high].
static func wall(b: Place, f: Callable, m: Material, along: bool, at: float, a: float, e: float, thick: float, y0: float, y1: float, holes := []) -> void:
	var xs := [a, e]
	var ys := [y0, y1]
	for h: Array in holes:
		xs.append_array([h[0], h[1]])
		ys.append_array([clampf(h[2], y0, y1), clampf(h[3], y0, y1)])
	xs.sort()
	ys.sort()
	for i in xs.size() - 1:
		if xs[i + 1] - xs[i] < 0.01:
			continue
		var from := -1.0
		for k in ys.size():
			var full := false
			if k < ys.size() - 1:
				if ys[k + 1] - ys[k] < 0.01:
					continue
				var c := Vector2((xs[i] + xs[i + 1]) * 0.5, (ys[k] + ys[k + 1]) * 0.5)
				full = not holes.any(func(h: Array) -> bool: return c.x > h[0] and c.x < h[1] and c.y > h[2] and c.y < h[3])
			if full and from < -0.5:
				from = ys[k]
			elif not full and from > -0.5:
				if along:
					block(b, f, m, xs[i], at, xs[i + 1] - xs[i], thick, from, ys[k] - from)
				else:
					block(b, f, m, at, xs[i], thick, xs[i + 1] - xs[i], from, ys[k] - from)
				from = -1.0


## A sheet of glass, with something solid in it.
static func glass(b: Place, f: Callable, along: bool, at: float, a: float, e: float, y0: float, y1: float) -> void:
	var c: Vector3 = f.call((a + e) * 0.5, at, (y0 + y1) * 0.5) if along else f.call(at, (a + e) * 0.5, (y0 + y1) * 0.5)
	b.add_glass(c, Basis.IDENTITY if along else Basis(Vector3.UP, PI * 0.5), Vector2(e - a, y1 - y0))
	b.add_box(c, Vector3(e - a, y1 - y0, 0.08) if along else Vector3(0.08, y1 - y0, e - a))


# ---------------------------------------------------------------- the bank

static func build_bank(b: Block) -> void:
	var k := b.late
	var f := bank
	var lime := Mat.surf("stone", 2.6, Color(0.80, 0.75, 0.66), {"desat": 0.35, "grime": 0.7})
	var pale := Mat.surf("concrete", 2.4, Color(0.86, 0.80, 0.70), {"desat": 0.4, "grime": 0.5})
	var brick := Mat.surf("brickDark", 2.0, Color(0.70, 0.66, 0.62))
	var plaster := Mat.surf("concrete", 2.6, Color(1.0, 0.93, 0.74), {"grime": 0.25, "desat": 1.0, "normal_power": 0.25})
	var green := Mat.surf("concrete", 2.0, Color(0.36, 0.46, 0.38), {"grime": 0.35, "desat": 1.0, "normal_power": 0.25})
	var marble := Mat.surf("tiles", 2.4, Color(0.62, 0.58, 0.50), {"expose": 0.0, "grime": 0.35, "rough_mul": 0.45})
	var dark := Mat.surf("tiles", 1.8, Color(0.16, 0.20, 0.17), {"expose": 0.0, "grime": 0.3, "rough_mul": 0.45})
	var wood := Mat.surf("wood", 1.5, Color(0.36, 0.20, 0.11), {"expose": 0.0, "grime": 0.25})
	var brass := Props.steel(Color(0.62, 0.46, 0.20))
	var steel := Props.steel(Color(0.36, 0.38, 0.40))
	# ---- the front: four columns, tall windows and a door between them
	var wins := [[2.9, 5.1], [6.7, 8.9], [15.1, 17.3], [18.9, 21.1]]
	var holes: Array = wins.map(func(w: Array) -> Array: return [w[0], w[1], 1.3, 5.0])
	wall(b, f, lime, true, 0.0, 0.0, WIDE, 0.4, 0.0, TOP + 0.9, holes + [[11.0, 13.0, 0.0, 3.1]])
	for w: Array in wins:
		glass(b, f, true, 0.22, w[0], w[1], 1.3, 5.0)
		block(b, f, pale, w[0] - 0.12, -0.14, w[1] - w[0] + 0.24, 0.2, 1.14, 0.16, false)
		block(b, f, pale, w[0] - 0.12, -0.08, w[1] - w[0] + 0.24, 0.12, 5.0, 0.24, false)
		for i in 7:
			var u := lerpf(w[0] + 0.12, w[1] - 0.12, i / 6.0)
			k.tube(brass, PackedVector3Array([f.call(u, 0.06, 1.3), f.call(u, 0.06, 5.0)]), 0.016, 5)
		for y: float in [2.2, 3.15, 4.1]:
			block(b, f, brass, w[0], 0.05, w[1] - w[0], 0.03, y, 0.04, false)
	for u: float in [1.6, 9.9, 14.1, 22.4]:
		k.lathe(pale, f.call(u, -0.36, 0.15), PackedVector2Array([Vector2(0.50, 0), Vector2(0.50, 0.30), Vector2(0.44, 0.36), Vector2(0.38, 0.46), Vector2(0.37, 2.8), Vector2(0.32, 5.1), Vector2(0.36, 5.16), Vector2(0.48, 5.34), Vector2(0.50, 5.5), Vector2(0, 5.5)]), 20)
		b.add_box(f.call(u, -0.36, 2.9), Vector3(0.8, 5.6, 0.8))
	block(b, f, pale, 0.0, -0.92, WIDE, 0.94, 5.65, 0.86, false)
	block(b, f, pale, -0.0, -1.05, WIDE, 1.07, 6.51, 0.2, false)
	block(b, f, lime, 6.0, -0.5, 12.0, 0.5, 6.71, 1.5, false)
	block(b, f, pale, 5.8, -0.6, 12.4, 0.62, 8.2, 0.16, false)
	var gilt := StandardMaterial3D.new() # the lamps by the door reach it a little
	gilt.albedo_color = Color(0.80, 0.60, 0.30)
	gilt.emission_enabled = true
	gilt.emission = Color(1.0, 0.72, 0.36)
	gilt.emission_energy_multiplier = 0.55
	b._text(Transform3D(Basis.IDENTITY, f.call(12.0, -0.94, 6.08)), "MERCER SAVINGS BANK", gilt, 0.50, 16.0, "Limelight", 0.02)
	b.add_text(Transform3D(Basis.IDENTITY, f.call(12.0, -0.52, 7.45)), "SINCE 1911", Color(0.62, 0.48, 0.27), 0.44, 8.0, "Limelight")
	block(b, f, pale, 10.75, -0.16, 0.25, 0.2, 0.0, 3.35, false)
	block(b, f, pale, 13.0, -0.16, 0.25, 0.2, 0.0, 3.35, false)
	block(b, f, pale, 10.75, -0.16, 2.5, 0.2, 3.1, 0.3, false)
	for u: float in [10.45, 13.55]:
		k.lathe(Mat.emissive(Color(1, 0.82, 0.55), 5.0), f.call(u, -0.12, 2.5), PackedVector2Array([Vector2(0.0, 0), Vector2(0.11, 0.05), Vector2(0.13, 0.2), Vector2(0.08, 0.32), Vector2(0, 0.34)]), 12)
	b.add_light(f.call(12.0, -1.3, 2.8), Color(1, 0.80, 0.52), 4.0, 8.0)
	b.fronts.append({"at": f.call(12.0, 0.0), "out": Vector3(0, 0, 1), "w": 2.0, "type": "bank", "sign": "MERCER SAVINGS BANK", "inside": true})
	# ---- round the back, and the walls it shares with its neighbours
	wall(b, f, brick, true, DEEP - 0.35, 0.0, WIDE, 0.35, 0.0, TOP + 0.35, [[PLATE - 1.4, PLATE + 1.4, 0.0, 2.8], [BACK - 0.55, BACK + 0.55, 0.0, 2.35]])
	for u: float in [0.0, WIDE - 0.3]:
		wall(b, f, brick, false, u, 0.4, DEEP - 0.35, 0.3, 0.0, TOP)
	for u: float in [PLATE - 1.7, PLATE + 1.4]:
		block(b, f, steel, u, DEEP - 0.40, 0.3, 0.52, 0.0, 3.1, false)
	block(b, f, steel, PLATE - 1.7, DEEP - 0.40, 3.4, 0.52, 2.8, 0.3, false)
	b.add_text(Transform3D(Basis(Vector3.UP, PI), f.call(PLATE, DEEP + 0.14, 2.95)), "DELIVERIES BY APPOINTMENT", Color(0.62, 0.54, 0.38), 0.15, 3.0)
	b.add_wall_lamp(Transform3D(Basis(Vector3.UP, PI), f.call(PLATE + 2.6, DEEP + 0.02, 3.2)), false)
	b.add_wall_lamp(Transform3D(Basis(Vector3.UP, PI), f.call(BACK, DEEP + 0.02, 2.75)), false)
	for i in 2:
		b.add_decal("leak_%d" % i, f.call(4.0 + i * 13.0, DEEP, 4.5), Vector3(0, 0, -1), Vector2(3, 4), 0.8)
	# ---- the floor, the hall and its ceiling
	block(b, f, marble, 0.3, 0.1, WIDE - 0.6, 7.2, FLOOR - 0.2, 0.2)
	block(b, f, dark, 0.3, 7.3, WIDE - 0.6, DEEP - 7.6, FLOOR - 0.2, 0.2)
	for i in 3: # a pattern of dark stone, worn in the middle
		block(b, f, dark, 4.0 + i * 0.5, 1.3 + i * 0.5, 16.0 - i, 0.16, FLOOR - 0.01, 0.016, false)
		block(b, f, dark, 4.0 + i * 0.5, 5.7 - i * 0.5, 16.0 - i, 0.16, FLOOR - 0.01, 0.016, false)
	for side: Array in [[true, 0.40, 0.3, WIDE - 0.3, holes + [[11.0, 13.0, 0.0, 3.1]]]]: # the inside of the front
		wall(b, f, plaster, side[0], side[1], side[2], side[3], 0.05, FLOOR, TALL, side[4])
	for u: float in [0.3, WIDE - 0.35]:
		block(b, f, plaster, u, 0.45, 0.05, 9.75, FLOOR, TALL - FLOOR, false)
	block(b, f, wood, 0.3, 0.45, 0.08, 9.6, FLOOR, 1.15, false)
	block(b, f, wood, WIDE - 0.38, 0.45, 0.08, 5.0, FLOOR, 1.15, false)
	# the roof, left open under the skylight
	var tar := Mat.surf("roof", 3.0, Color(0.6, 0.6, 0.62))
	for r: Rect2 in [Rect2(0, 0, WIDE, HOLE.position.y), Rect2(0, HOLE.end.y, WIDE, DEEP - HOLE.end.y), Rect2(0, HOLE.position.y, HOLE.position.x, HOLE.size.y), Rect2(HOLE.end.x, HOLE.position.y, WIDE - HOLE.end.x, HOLE.size.y)]:
		block(b, f, tar, r.position.x, r.position.y, r.size.x, r.size.y, TOP - 0.3, 0.3)
		var low := r.intersection(Rect2(0.3, 0.4, WIDE - 0.6, 9.8))
		if low.has_area():
			block(b, f, plaster, low.position.x, low.position.y, low.size.x, low.size.y, TALL, 0.12, false, Color(0.8, 0.8, 0.8))
	for s: Array in [[HOLE.position.x - 0.08, HOLE.position.y - 0.08, HOLE.size.x + 0.16, 0.08], [HOLE.position.x - 0.08, HOLE.end.y, HOLE.size.x + 0.16, 0.08], [HOLE.position.x - 0.08, HOLE.position.y, 0.08, HOLE.size.y], [HOLE.end.x, HOLE.position.y, 0.08, HOLE.size.y]]:
		block(b, f, pale, s[0], s[1], s[2], s[3], TALL - 0.06, TOP - TALL + 0.40, false)
	for i in 5: # beams
		block(b, f, pale, 0.35, 1.3 + i * 1.5, WIDE - 0.7, 0.28, TALL - 0.22, 0.22, false, Color(0.86, 0.86, 0.86))
	block(b, f, pale, 0.35, 0.45, WIDE - 0.7, 0.18, TALL - 0.45, 0.24, false)
	# ---- the counter and its grille, with a gap at the right
	block(b, f, wood, 3.4, 7.1, 13.2, 0.7, FLOOR, 1.05)
	block(b, f, dark, 3.3, 7.0, 13.4, 0.9, FLOOR + 1.05, 0.06, false)
	block(b, f, wood, 0.3, 7.1, 3.1, 0.3, FLOOR, 2.6)
	for i in 5:
		block(b, f, wood, 3.4 + i * 3.25, 7.36, 0.2, 0.2, FLOOR + 1.1, 1.35, false)
	block(b, f, wood, 3.4, 7.32, 13.2, 0.28, FLOOR + 2.42, 0.2, false)
	b.add_box(f.call(10.0, 7.45, 2.0), Vector3(13.2, 1.7, 0.1)) # nobody climbs through it
	for i in 60:
		var u := 3.7 + i * 0.216
		if fposmod(u - 3.5, 3.25) > 0.25 and absf(fposmod(u - 3.5, 3.25) - 1.72) > 0.42:
			k.tube(brass, PackedVector3Array([f.call(u, 7.46, FLOOR + 1.1), f.call(u, 7.46, FLOOR + 2.42)]), 0.009, 4)
	for i in 4:
		b.add_text(Transform3D(Basis.IDENTITY, f.call(5.2 + i * 3.25, 7.30, FLOOR + 2.52)), ["DEPOSITS", "WITHDRAWALS", "ACCOUNTS", "NEXT WINDOW"][i], Color(0.75, 0.62, 0.34), 0.11, 2.2)
	# ---- the manager's office: glass from the hip up
	wall(b, f, wood, true, 6.0, 18.3, WIDE - 0.3, 0.1, FLOOR, 1.1)
	glass(b, f, true, 6.05, 18.3, WIDE - 0.3, 1.1, 2.9)
	block(b, f, wood, 18.3, 5.98, WIDE - 18.6, 0.14, 2.9, 0.16, false)
	wall(b, f, wood, false, 18.2, 6.0, 10.2, 0.1, FLOOR, 1.1, [[8.5, 9.6, 0.0, 2.9]])
	glass(b, f, false, 18.25, 6.0, 8.5, 1.1, 2.9)
	block(b, f, wood, 18.18, 6.0, 0.14, 4.2, 2.9, 0.16, false)
	b.add_text(Transform3D(Basis.IDENTITY, f.call(21.0, 5.95, 2.98)), "MANAGER", Color(0.75, 0.62, 0.34), 0.12, 2.0)
	# ---- the rooms at the back: the guards, the vault, the staff door
	var thick := 0.3
	wall(b, f, plaster, true, 10.2, 0.3, VAULT.position.x - 0.5, thick, FLOOR, TALL, [[4.4, 5.6, 0.0, 2.4]])
	wall(b, f, plaster, true, 10.2, VAULT.end.x + 0.5, WIDE - 0.3, thick, FLOOR, TALL, [[17.6, 18.8, 0.0, 2.4]])
	var vault := Mat.surf("concrete", 1.6, Color(0.60, 0.60, 0.60), {"expose": 0.0, "grime": 0.3})
	wall(b, f, marble, true, 10.05, VAULT.position.x - 0.5, VAULT.end.x + 0.5, 0.45, FLOOR, TALL, [[PLATE - 1.05, PLATE + 1.05, 0.0, 2.45]])
	for u: float in [VAULT.position.x - 0.5, VAULT.end.x]:
		wall(b, f, vault, false, u, 10.5, DEEP - 0.35, 0.5, FLOOR, LOW)
	block(b, f, vault, 0.3, 10.5, WIDE - 0.6, DEEP - 10.85, LOW, 0.3) # one ceiling over all of it
	block(b, f, green, 0.3, DEEP - 0.42, VAULT.position.x - 0.8, 0.07, FLOOR, LOW, false)
	for q: Array in [[VAULT.end.x + 0.5, BACK - 0.55], [BACK + 0.55, WIDE - 0.3]]:
		block(b, f, green, q[0], DEEP - 0.42, q[1] - q[0], 0.07, FLOOR, LOW, false)
	block(b, f, green, BACK - 0.55, DEEP - 0.42, 1.1, 0.07, 2.35, LOW - 2.35, false)
	for q: Array in [[VAULT.position.x, PLATE - 1.4], [PLATE + 1.4, VAULT.end.x]]: # boxes with numbers on, from the floor up
		var n := int((q[1] - q[0]) / 0.42)
		for i in n:
			for j in 6:
				block(b, f, steel, q[0] + i * 0.42 + 0.02, DEEP - 0.50, 0.38, 0.15, FLOOR + 0.15 + j * 0.46, 0.42, false, Color(0.7, 0.7, 0.7) if (i + j) % 3 else Color(0.85, 0.85, 0.85))
				block(b, f, brass, q[0] + i * 0.42 + 0.17, DEEP - 0.52, 0.07, 0.03, FLOOR + 0.34 + j * 0.46, 0.05, false)
	for s: float in [VAULT.position.x, VAULT.end.x - 0.55]: # shelves at both ends
		for y: float in [0.5, 1.15, 1.8]:
			block(b, f, steel, s, 10.7, 0.55, 2.4, y, 0.04, false)
		block(b, f, null, s, 10.6, 0.55, 2.6, 0.0, 2.2)
	block(b, f, steel, PLATE - 1.0, 12.1, 2.0, 0.9, FLOOR, 0.9) # and a table to count on
	for u: float in [3.6, 8.4, 15.6]: # tables to write at
		block(b, f, wood, u - 0.7, 3.2, 1.4, 0.5, FLOOR + 1.02, 0.06, false)
		block(b, f, wood, u - 0.12, 3.33, 0.24, 0.24, FLOOR, 1.02, false)
		block(b, f, null, u - 0.6, 3.2, 1.2, 0.5, 0.0, 1.2)
		block(b, f, Props.white(), u - 0.4, 3.3, 0.22, 0.3, FLOOR + 1.08, 0.03, false)
	for i in 5: # ropes to queue between
		k.lathe(brass, f.call(4.0 + i * 1.7, 5.4, FLOOR), PackedVector2Array([Vector2(0.15, 0), Vector2(0.15, 0.03), Vector2(0.025, 0.06), Vector2(0.025, 0.92), Vector2(0.05, 0.96), Vector2(0, 1.0)]), 12)
		if i:
			var line := PackedVector3Array()
			for j in 9:
				line.append(f.call(2.3 + i * 1.7 + j * 1.7 / 8.0, 5.4, FLOOR + 0.90 - 0.18 * sin(j * PI / 8.0)))
			k.tube(Mat.surf("fabric", 1.0, Color(0.34, 0.04, 0.05)), line, 0.022, 6)
	block(b, f, wood, 19.8, 7.5, 2.4, 1.0, FLOOR, 0.78) # the manager's desk
	block(b, f, Mat.surf("leather", 1.0, Color(0.05, 0.12, 0.08)), 20.2, 7.62, 1.3, 0.7, FLOOR + 0.78, 0.01, false)
	block(b, f, Props.white(), 20.5, 7.75, 0.3, 0.42, FLOOR + 0.79, 0.03, false)
	k.lathe(brass, f.call(21.9, 7.75, FLOOR + 0.78), PackedVector2Array([Vector2(0.09, 0), Vector2(0.09, 0.02), Vector2(0.012, 0.04), Vector2(0.012, 0.32), Vector2(0, 0.33)]), 12)
	k.lathe(Mat.emissive(Color(0.25, 0.75, 0.35), 2.0), f.call(21.9, 7.75, FLOOR + 1.06), PackedVector2Array([Vector2(0.14, 0), Vector2(0.10, 0.08), Vector2(0.0, 0.10)]), 14)
	block(b, f, wood, 1.6, 12.75, 3.0, 0.75, FLOOR, 0.76) # where the guards sit: three screens, a flask, and the hooks for the keys
	for i in 3:
		block(b, f, Props.enamel(Color(0.10, 0.10, 0.10)), 1.75 + i * 0.62, 12.95, 0.56, 0.46, FLOOR + 0.76, 0.46, false)
		block(b, f, Mat.emissive(Color(0.40, 0.55, 0.52), 1.6), 1.80 + i * 0.62, 12.93, 0.42, 0.02, FLOOR + 0.84, 0.32, false)
	k.lathe(Props.enamel(Color(0.12, 0.26, 0.16)), f.call(3.9, 13.0, FLOOR + 0.76), PackedVector2Array([Vector2(0.05, 0), Vector2(0.05, 0.24), Vector2(0.035, 0.27), Vector2(0.035, 0.33), Vector2(0, 0.33)]), 12)
	block(b, f, wood, 5.6, 13.46, 1.0, 0.04, FLOOR + 1.35, 0.45, false)
	for i in 6:
		block(b, f, brass, 5.7 + i * 0.15, 13.43, 0.02, 0.03, FLOOR + 1.56 - 0.12, 0.13, false)
	for i in 3: # lockers and a coffee machine for the staff
		block(b, f, steel, 21.4 + i * 0.62, 10.55, 0.58, 0.5, FLOOR, 1.9)
	b.add_light(f.call(7.0, 3.4, 5.2), Color(1, 0.84, 0.60), 11.0, 12.0)
	b.add_light(f.call(17.0, 3.4, 5.2), Color(1, 0.84, 0.60), 11.0, 12.0)
	b.add_light(f.call(12.0, 8.9, 4.4), Color(1.0, 0.88, 0.68), 5.0, 9.0)
	b.add_light(f.call(PLATE, 12.0, 2.8), Color(0.88, 0.95, 1.0), 7.0, 6.5)
	b.add_light(f.call(4.0, 12.0, 2.8), Color(1, 0.86, 0.62), 4.5, 6.5)
	b.add_light(f.call(20.8, 12.0, 2.8), Color(0.88, 0.95, 1.0), 4.5, 6.5)
	b.add_light(f.call(21.2, 8.2, 2.6), Color(1, 0.72, 0.42), 4.5, 6.0)
	for q: Array in [[7.0, 3.4], [17.0, 3.4]]: # hanging lamps
		var at: Vector3 = f.call(q[0], q[1], 0.0)
		k.tube(brass, PackedVector3Array([at + Vector3(0, TALL, 0), at + Vector3(0, 5.3, 0)]), 0.02, 6)
		for i in 6:
			var a := i * TAU / 6.0
			var e := at + Vector3(cos(a) * 0.55, 5.1, sin(a) * 0.55)
			k.tube(brass, PackedVector3Array([at + Vector3(0, 5.2, 0), e]), 0.015, 5)
			k.lathe(Mat.emissive(Color(1, 0.84, 0.58), 6.0), e, PackedVector2Array([Vector2(0, -0.09), Vector2(0.08, -0.03), Vector2(0.08, 0.03), Vector2(0, 0.09)]), 10)
	for u: float in [3.0, PLATE, 20.8]:
		block(b, f, Mat.emissive(Color(0.90, 0.96, 1.0), 6.0), u - 0.7, 11.8, 1.4, 0.12, LOW - 0.06, 0.05, false)
	b.solid.append(AABB(f.call(0.4, DEEP - 0.4, TOP - 0.35), Vector3(WIDE - 0.8, 0.3, 5.0)))
	b.roofs.append({"rect": Rect2(BANK_X, 16.0, WIDE, DEEP), "top": TOP, "floors": 2, "kinds": ["street", "alley", "", ""], "brick": lime, "stone": pale, "seed": 11, "tower": Vector3.INF, "vents": [], "solid": [], "lit": [], "skylights": [], "folk": [], "next": [], "door": {}, "bank": true})


## What stands on the roof of the bank: a low rim where the skylight sits, two fans, and the box the alarm line runs into.
static func on_roof(k: Kit, r: Dictionary) -> void:
	var steel := Mat.surf("paintedMetal", 1.5, Color(0.40, 0.41, 0.42), {"desat": 0.7})
	for i in 2:
		var p := bank(4.0 + i * 1.3, 4.4, TOP)
		k.box(steel, p + Vector3(-0.45, 0.12, -0.45), Vector3(0.9, 0.85, 0.9))
		k.lathe(Mat.surf("paintedMetal", 1.0, Color(0.10, 0.10, 0.11)), p + Vector3(0, 0.97, 0), PackedVector2Array([Vector2(0.38, 0), Vector2(0.38, 0.06), Vector2(0.30, 0.06), Vector2(0.06, 0.02), Vector2(0, 0.05)]), 14)
		r.solid.append([p + Vector3(0, 0.5, 0), Vector3(0.95, 1.0, 0.95)])
	r.solid.append([bank(HOLE.get_center().x, HOLE.position.y - 0.08, TOP + 0.05), Vector3(HOLE.size.x + 0.3, 0.1, 0.1)])
	var b := bank(20.5, 12.6, TOP) # the box, and the pipe with the wire in it
	k.rbox(Props.enamel(Color(0.42, 0.06, 0.05), 0.5), b + Vector3(-0.3, 0.2, -0.12), Vector3(0.6, 0.85, 0.24), 0.03)
	k.box(steel, b + Vector3(-0.04, 0, -0.04), Vector3(0.08, 0.25, 0.08))
	k.tube(steel, PackedVector3Array([b + Vector3(0, 1.05, 0), b + Vector3(0, 1.4, 0), b + Vector3(0, 1.4, 0.6), b + Vector3(0, 0.12, 0.6), bank(13.4, 9.0, TOP + 0.12)]), 0.022, 6)
	r.solid.append([b + Vector3(0, 0.6, 0), Vector3(0.6, 1.2, 0.3)])


# ---------------------------------------------------------------- the precinct

## Its walls are those of any other house. Only the ground floor is hollow.
static func hollow_station(b: Place, rect: Rect2, top: float) -> void:
	var f := station
	b.solid.append(AABB(Vector3(rect.position.x + 0.3, Building.GH, rect.position.y + 0.3), Vector3(rect.size.x - 0.6, top - Building.GH, rect.size.y - 0.6)))
	b.add_box(Vector3(rect.get_center().x, (3.5 + top) * 0.5, rect.get_center().y), Vector3(rect.size.x, top - 3.5, rect.size.y))
	for q: Array in [[0.0, 0.45, 4.0, 13.55], [20.0, 0.45, 4.0, 13.55]]:
		block(b, f, null, q[0], q[1], q[2], q[3], 0.0, 3.5)
	var wall_ := Mat.surf("concrete", 1.8, Color(0.34, 0.48, 0.40), {"grime": 0.45, "desat": 1.0, "normal_power": 0.25})
	var upper := Mat.surf("concrete", 1.8, Color(0.78, 0.76, 0.62), {"grime": 0.45, "desat": 1.0, "normal_power": 0.25})
	var lino := Mat.surf("tiles", 1.6, Color(0.36, 0.33, 0.28), {"expose": 0.0, "grime": 0.7})
	var plaster := Mat.surf("concrete", 2.0, Color(0.66, 0.65, 0.58), {"grime": 0.4, "desat": 1.0, "normal_power": 0.25})
	var wood := Mat.surf("wood", 1.4, Color(0.34, 0.21, 0.12), {"expose": 0.0, "grime": 0.4})
	var steel := Props.steel(Color(0.30, 0.34, 0.32))
	var h := 3.3
	block(b, f, lino, 4.0, 0.0, 16.0, 13.7, FLOOR - 0.2, 0.2)
	block(b, f, plaster, 4.0, 0.2, 16.0, 13.6, h, 0.1, false)
	block(b, f, null, 4.0, 13.65, 16.0, 0.35, 0.0, 3.5)
	for q: Array in [[4.0, 0.3, 0.06, 13.4], [19.94, 0.3, 0.06, 13.4], [4.0, 13.6, 16.0, 0.06]]:
		block(b, f, wall_, q[0], q[1], q[2], q[3], FLOOR, 1.4, false)
		block(b, f, upper, q[0], q[1], q[2], q[3], FLOOR + 1.4, h - 1.4, false)
	# the wall behind the desk: left to the squad room, right to the files
	for y: Array in [[wall_, FLOOR, FLOOR + 1.4], [upper, FLOOR + 1.4, h]]:
		wall(b, f, y[0], true, 8.2, 4.0, 20.0, 0.16, y[1], y[2], [[6.0, 7.3, 0.0, 2.3], [16.2, 17.3, 0.0, 2.3]])
		wall(b, f, y[0], false, 13.4, 8.36, 13.6, 0.14, y[1], y[2])
	# the desk, on its step
	block(b, f, wood, 8.6, 5.2, 6.0, 1.0, FLOOR, 1.25)
	block(b, f, wood, 8.4, 5.05, 6.4, 1.2, FLOOR + 1.25, 0.07, false)
	block(b, f, wood, 8.6, 6.2, 6.0, 1.7, FLOOR, 0.18, false)
	for i in 5:
		block(b, f, wood, 8.8 + i * 1.18, 5.16, 0.9, 0.05, FLOOR + 0.2, 0.85, false, Color(0.8, 0.8, 0.8))
	for x: float in [4.3, 18.6]: # benches
		block(b, f, wood, x, 1.6, 0.5 if x < 10.0 else 1.0, 3.0, FLOOR + 0.42, 0.05, false)
		block(b, f, null, x, 1.6, 0.5 if x < 10.0 else 1.0, 3.0, 0.0, 0.62)
	for i in 5: # file cabinets along the back of the file room
		block(b, f, steel, 14.0 + i * 0.62, 12.95, 0.58, 0.6, FLOOR, 1.36 + 0.02 * (i % 2))
		for j in 4:
			block(b, f, Props.steel(Color(0.20, 0.23, 0.22)), 14.03 + i * 0.62, 12.93, 0.52, 0.02, FLOOR + 0.05 + j * 0.33, 0.29, false)
			block(b, f, Props.steel(), 14.2 + i * 0.62, 12.90, 0.16, 0.03, FLOOR + 0.24 + j * 0.33, 0.03, false)
	block(b, f, wood, 18.3, 9.6, 1.5, 2.2, FLOOR, 0.78) # a table under a lamp
	for q: Array in [[4.9, 10.2], [8.4, 10.2], [10.9, 11.8]]: # desks of the squad
		block(b, f, steel, q[0], q[1], 1.6, 0.8, FLOOR, 0.76)
		block(b, f, Props.white(), q[0] + 0.3, q[1] + 0.2, 0.3, 0.4, FLOOR + 0.76, 0.05, false)
		block(b, f, Props.enamel(Color(0.05, 0.06, 0.06)), q[0] + 0.9, q[1] + 0.25, 0.42, 0.34, FLOOR + 0.76, 0.2, false)
	for q: Array in [[12.0, 3.0, 11.0], [8.0, 11.0, 8.0], [17.0, 11.0, 6.5]]:
		block(b, f, Mat.emissive(Color(0.90, 0.97, 0.92), 6.0), float(q[0]) - 1.0, q[1], 2.0, 0.12, h - 0.06, 0.05, false)
		b.add_light(f.call(q[0], q[1], 2.8), Color(0.88, 0.97, 0.90), q[2], 10.0, "flicker" if q[0] > 16.0 else "")
	b.add_text(Transform3D(Basis(Vector3.UP, PI), f.call(11.6, 5.14, FLOOR + 1.12)), "ALL VISITORS MUST SIGN IN", Color(0.72, 0.60, 0.34), 0.12, 4.0)
	b.add_text(Transform3D(Basis(Vector3.UP, PI), f.call(16.75, 8.18, 2.45)), "RECORDS", Color(0.80, 0.80, 0.72), 0.14, 1.4)
	b.add_text(Transform3D(Basis(Vector3.UP, PI), f.call(6.65, 8.18, 2.45)), "SQUAD", Color(0.80, 0.80, 0.72), 0.14, 1.4)
	for u: float in [10.6, 13.35]: # two green lamps beside the door
		b.late.tube(steel, PackedVector3Array([f.call(u, 0.0, 2.3), f.call(u, -0.35, 2.3), f.call(u, -0.35, 2.4)]), 0.03, 6)
		b.late.lathe(Mat.emissive(Color(0.20, 1.0, 0.45), 4.0), f.call(u, -0.35, 2.4), PackedVector2Array([Vector2(0.06, 0), Vector2(0.17, 0.10), Vector2(0.17, 0.24), Vector2(0.07, 0.36), Vector2(0, 0.38)]), 14)
	b.add_light(f.call(12.0, -1.2, 2.6), Color(0.35, 1.0, 0.55), 3.4, 7.0)


## Under the roof of the bank or of the precinct, where it doesn't rain.
static func under(p: Vector3) -> bool:
	if p.y > TALL + FLOOR or p.y < -1.0:
		return false
	var q := Bank.uv(p)
	if q.x > 0.0 and q.x < WIDE and q.y > 0.0 and q.y < DEEP:
		return true
	var l := Transform3D(Basis(Vector3.UP, PI if City.turned(STATION) else 0.0), City.cell_pos(STATION)).affine_inverse() * p
	var u := STATION_X - l.x
	var v := l.z + 30.0
	return p.y < LOW + FLOOR and u > 0.0 and u < 20.0 and v > 0.0 and v < 13.6
