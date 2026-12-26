class_name Docks extends Node3D
## South Pier: the gate and its watchman, ships that come and go, rented containers full of other people's cars, the crane, and
## everybody who might look inside. Built by Waterfront; this is what happens there. The clock only runs while somebody plays.
const PORT := 840.0                        # seconds a ship lies here
const AWAY := 90.0
const CHECK := 480.0                       # when customs walks the rows
const ENTRY := 40
const SLIP := 150                          # to have customs look elsewhere
const WATCH := 90
const MOVE := 60
const ABOARD := 9                          # the row for a container that already is on the ship
const OVERSEAS := 1.6                      # of what the alley pays
const TIRED := 0.75                        # how much of the price goes when they have had all they can use
const EACH := 0.20                         # what one car does about that
const FRESH := 5400.0                      # seconds until they want everything again
const WANTED := 1.9                        # and of that, for a car on the list
const SHIPS := ["ELLEN MARSH", "SANTA RITA", "BALTIC PEARL", "OTTO HAHNE", "LADY CONSTANCE", "KESTREL BAY", "ANNA KRISTINA", "MONROVIA STAR"]
const RENT := {3: [250, 0], 5: [450, 1], 8: [700, 3]}   # how many cars: what it costs until the ship sails, and how many must have sailed before
const LONG := {3: 17.8, 5: 17.8, 8: 23.6}
const LINES := {
	"gate": ["Forty dollars. I never saw you, and I've never seen anybody.", "Pier's closed. Forty opens it.", "You're not on the list. Forty dollars is on the list."],
	"paid": ["Mind the rails.", "Have a good night. Whoever you aren't."],
	"cop": ["Evening, officer. Quiet as a church.", "Go right in. Nobody tells me anything."],
	"out": ["Hey! You. This is a closed pier.", "Hold it. Who let you in?", "That fence is there for a reason."],
	"last": ["That's it. I'm calling somebody.", "You had your chance to walk out."],
	"clerk": ["Name, weight, contents. You can make up two of them.", "She sails when she sails. That's on the board.", "Cars go over, cash comes back. Don't tell me the middle."],
	"knock": ["There's somebody knocking in there. I do cars. I don't do somebody.", "That one's breathing. Take it out, then we'll talk."],
	"customs": ["Customs. We're just looking.", "Open this one."],
	"thief": ["Nobody's watching this one.", "Beat it, pal. We were here first."],
}


# ---------------------------------------------------------------- a container for cars

class Box extends AnimatableBody3D:
	const WIDE := 3.7
	const TALL := 4.5
	var size := Vector3(WIDE, TALL, 17.8)
	var rack := 0                           # for how many cars. 0: an ordinary one, full of somebody else's freight
	var doors: Array[Node3D] = []
	var bar: CollisionShape3D
	var shut := 0.0
	var shown: Array[Node3D] = []
	var bulb: OmniLight3D

	func _init(cars: int, paint: int) -> void:
		rack = cars
		sync_to_physics = false
		collision_layer = 1
		collision_mask = 0
		if cars == 0:
			size = Vector3(2.44, 2.6, 12.2)
			var k0 := Kit.new()
			k0.xf = Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3.ZERO)
			Waterfront.container(k0, Vector3.ZERO, Vector3(12.2, 2.6, 2.44), paint)
			k0.commit(self, "steel")
			_solid(Vector3(0, 1.3, 0), size)
			return
		size.z = LONG[cars]
		var m := Waterfront.coat(paint)
		var dark := Mat.surf("paintedMetal", 1.0, Color(0.16, 0.16, 0.17), {"desat": 0.8})
		var wood := Mat.surf("wood", 1.6, Color(0.30, 0.24, 0.18))
		var h := size * 0.5
		var k := Kit.new()
		for s: float in [-1.0, 1.0]:
			k.box(m, Vector3(s * h.x - (0.0 if s < 0.0 else 0.08), 0.1, -h.z), Vector3(0.08, TALL - 0.1, size.z))
			for i in 8:
				k.box(m, Vector3(s * (h.x + 0.02) - 0.03, 0.1, -h.z + size.z * i / 8.0), Vector3(0.06, TALL - 0.1, 0.18))
			_solid(Vector3(s * (h.x - 0.04), TALL * 0.5, 0), Vector3(0.1, TALL, size.z))
		k.box(m, Vector3(-h.x, 0.1, h.z - 0.08), Vector3(WIDE, TALL - 0.1, 0.08))
		k.box(m, Vector3(-h.x, TALL - 0.08, -h.z), Vector3(WIDE, 0.08, size.z))
		k.box(wood, Vector3(-h.x, 0.0, -h.z), Vector3(WIDE, 0.10, size.z))
		k.quad(dark, Vector3(-h.x, 0.0, -h.z - 0.9), Vector3(-h.x, 0.1, -h.z), Vector3(h.x, 0.1, -h.z), Vector3(h.x, 0.0, -h.z - 0.9))
		for z: float in [-h.z, h.z - 0.14]:
			for x: float in [-h.x - 0.02, h.x - 0.12]:
				k.box(dark, Vector3(x, 0, z), Vector3(0.14, TALL, 0.14))
			k.box(dark, Vector3(-h.x, TALL - 0.12, z), Vector3(WIDE, 0.14, 0.14))
		_solid(Vector3(0, TALL * 0.5, h.z - 0.04), Vector3(WIDE, TALL, 0.1))
		_solid(Vector3(0, TALL - 0.04, 0), Vector3(WIDE, 0.1, size.z))
		_solid(Vector3(0, 0.05, 0), Vector3(WIDE, 0.10, size.z))
		if cars > 3: # the upper deck, along the back of it
			for z: float in ([4.4, 8.6] if cars == 5 else [-10.4, -5.0, 0.4, 5.8, 11.2]):
				for s: float in [-1.0, 1.0]:
					k.box(dark, Vector3(s * 1.55 - 0.04, 0.1, z), Vector3(0.08, 2.1, 0.08))
		k.commit(self, "steel")
		for s: float in [-1.0, 1.0]:
			var d := Node3D.new()
			d.position = Vector3(s * h.x, 0.1, -h.z)
			add_child(d)
			var kd := Kit.new()
			var w := h.x - 0.02
			kd.box(m, Vector3(-w if s > 0.0 else 0.0, 0, -0.07), Vector3(w, TALL - 0.16, 0.07))
			for x: float in [0.35, 1.2]:
				kd.tube(dark, PackedVector3Array([Vector3(-s * x, 0.1, -0.11), Vector3(-s * x, TALL - 0.3, -0.11)]), 0.025, 6)
			kd.commit(d, "door")
			doors.append(d)
		bulb = OmniLight3D.new()
		bulb.position = Vector3(0, TALL - 0.5, -h.z + 2.5)
		bulb.light_color = Color(1, 0.85, 0.62)
		bulb.light_energy = 1.6
		bulb.omni_range = 13.0
		bulb.distance_fade_enabled = true
		bulb.distance_fade_begin = 40.0
		add_child(bulb)
		bar = _solid(Vector3(0, TALL * 0.5, -h.z), Vector3(WIDE, TALL, 0.12))
		_pose()

	func _solid(c: Vector3, s: Vector3) -> CollisionShape3D:
		var cs := CollisionShape3D.new()
		var b := BoxShape3D.new()
		b.size = s
		cs.shape = b
		cs.position = c
		add_child(cs)
		return cs

	func _pose() -> void:
		for i in doors.size():
			doors[i].rotation.y = (-1.0 if i else 1.0) * lerpf(2.5, 0.0, smoothstep(0.0, 1.0, shut)) * -1.0
		if bulb:
			bulb.visible = shut < 0.6
		if bar:
			bar.disabled = shut < 0.9

	func swing(to: bool, dt: float) -> void:
		var goal := 1.0 if to else 0.0
		if shut != goal:
			shut = move_toward(shut, goal, dt * 0.9)
			_pose()

	func lifted() -> void:
		pass

	## Why the crane leaves it alone.
	func refuses() -> String:
		return LINES.knock[0] if rack > 0 and not Docks.me.inside(self).is_empty() else ""

	## Where car number i stands: the upper deck first, from the back.
	func slot(i: int) -> Transform3D:
		var top: int = {3: 0, 5: 2, 8: 4}[rack]
		var y := 0.1
		var j := i
		if i < top:
			y = 2.2
		else:
			j = i - top
		var gap := (size.z - 0.6) / (3.0 if rack < 8 else 4.0)
		return Transform3D(Basis(Vector3.UP, PI), Vector3(0, y, size.z * 0.5 - 0.3 - gap * (j + 0.5)))

	func show_cars(list: Array) -> void:
		for n in shown:
			n.queue_free()
		shown.clear()
		for i in list.size():
			var e: Dictionary = list[i]
			var v := CarVisual.new()
			v.setup(e.kind, e.color, int(e.opts.get("seed", i + 3)), e.opts.get("color2", Color(0, 0, 0, 0)), e.opts.get("age", -1.0))
			add_child(v)
			v.transform = slot(i)
			shown.append(v)


# ---------------------------------------------------------------- what there is

static var me: Docks
static var lent := false                   # a night of the story has the gate open
var sail := 500.0                          # and its own ship, that waits for it
var m: Mission
var boxes: Array = []                      # everything the crane can lift: the rented one and a few others
var mine: Box
var ship: Node3D
var hull: AnimatableBody3D
var gate: Node3D                           # the arm
var gate_body: CollisionShape3D
var leaf: Node3D                           # steel gate for the nights that have no business here
var open_t := 0.0
var folk := {}                             # gate, clerk, guards: people here now
var guards: Array = []
var active := false
var tick := 0.0
var warned := 0.0
var trespass := 0.0
var haze: Array[OmniLight3D] = []
var spot_a: Array[SpotLight3D] = []
var thieves: Array = []
var theft := 0.0
var inspector: Npc
var told := {}


func _init(mission: Mission) -> void:
	me = self
	lent = false
	m = mission


func _exit_tree() -> void:
	if me == self:
		me = null


static func data() -> Dictionary:
	var d: Dictionary = Hideout.data()
	if not d.has("docks") or d.docks.is_empty():
		d["docks"] = {"no": 0, "clock": PORT, "wants": [], "check": 1, "checked": false, "theft": -1.0, "entry": -1, "slip": -1, "watch": -1, "sent": 0, "box": {}, "earned": 0}
	var q: Dictionary = d.docks
	if q.wants.is_empty():
		_new_ship(q)
	return q


static func _new_ship(q: Dictionary) -> void:
	var r := RandomNumberGenerator.new()
	r.seed = int(q.no) * 911 + 17
	var all: Array = CarSpecs.ALL.keys().filter(func(k: String) -> bool:
		var s: Dictionary = CarSpecs.ALL[k]
		return s.pay >= 500 and s.pay <= 2600 and s.parked >= 3 and s.driven >= 3 and fits(k))
	q.wants = []
	while q.wants.size() < 3:
		var k: String = all[r.randi() % all.size()]
		if k not in q.wants:
			q.wants.append(k)
	q.check = r.randi() % 3
	q.checked = false
	q.theft = r.randf_range(140.0, 640.0) if r.randf() < 0.6 else -1.0


static func fits(kind: String) -> bool:
	return kind not in ["tow", "limo", "hearse", "boxtruck", "freight", "flatbed", "ambulance", "garbage", "step", "armored", "citybus", "bus", "dually", "crewcab"]


static func ship_name(no: int) -> String:
	if lent:
		return "DOROTHEA"
	return SHIPS[posmod(no, SHIPS.size())]


## The ship is alongside until this many seconds from now. Below zero: gone, and the next one is that far off.
static func in_port() -> bool:
	return float(data().clock) > 0.0


static func value(e: Dictionary) -> int:
	var s: Dictionary = CarSpecs.of(e.kind)
	return roundi((1.0 - Work.CUT if e.get("by", 0) else 1.0) * s.pay * Crimes.ALLEY * OVERSEAS * (1.0 - TIRED * float(data().get("stale", 0.0))) * clampf(float(e.hp) / 100.0, 0.1, 1.0) * CarState.left((e.get("st", {}).get("off", []) as Array).size()) * (WANTED if e.kind in data().wants else 1.0) / 10.0) * 10


## What the whole container brings: [sum, what for].
static func total() -> Array:
	var b: Dictionary = data().box
	var sum := 0
	var words: Array = []
	if b.is_empty():
		return [0, ""]
	for e: Dictionary in b.cars:
		sum += value(e)
	var kinds := {}
	for e: Dictionary in b.cars:
		kinds[e.kind] = int(kinds.get(e.kind, 0)) + 1
	var bonus := 0.0
	if b.cars.size() >= int(b.size):
		bonus += 0.15
		words.append("full")
	if data().wants.all(func(k: String) -> bool: return kinds.has(k)):
		bonus += 0.25
		words.append("all three she wants")
	elif kinds.size() == 1 and b.cars.size() >= 3:
		bonus += 0.15
		words.append("a matching set")
	return [roundi(sum * (1.0 + bonus) / 10.0) * 10, " and ".join(words)]


func _ready() -> void:
	add_child(Harbor.new())
	var crane := Crane.new()
	add_child(crane)
	_build_ship()
	_build_gate()
	var key := 0
	for q: Array in [[Vector3(52, 0.0, Waterfront.PAD_Z - 2.0), 0], [Vector3(52, 2.6, Waterfront.PAD_Z - 2.0), 3], [Vector3(66, 0.0, Waterfront.PAD_Z + 12.0), 1], [Vector3(-14, 2.64, Waterfront.PAD_Z - 4.0), 4]]:
		var b := Box.new(0, q[1])
		add_child(b)
		b.global_position = q[0]
		b.set_meta("key", str(key))
		key += 1
		boxes.append(b)
	for q: Array in [[Vector3(-34, 22, Waterfront.PAD_Z + 8.0), 3.0], [Vector3(40, 22, Waterfront.PAD_Z), 3.0], [Vector3(-10, 13, Waterfront.QUAY - 5.0), 4.5]]: # what all the floodlights together leave in the fog
		var o := OmniLight3D.new()
		o.position = q[0]
		o.light_color = Color(0.86, 0.90, 0.92)
		o.light_energy = q[1]
		o.omni_range = 58.0
		o.omni_attenuation = 0.7
		o.light_specular = 0.2
		o.light_volumetric_fog_energy = 0.15
		o.visible = false
		add_child(o)
		haze.append(o)
	for i in 4:
		var l := SpotLight3D.new()
		l.light_color = Color(1, 0.94, 0.82)
		l.light_energy = 44.0
		l.spot_range = 44.0
		l.spot_angle = 64.0
		l.spot_attenuation = 0.8
		l.rotation.x = -PI * 0.5
		l.shadow_enabled = i == 0 and Settings.quality > 0
		l.light_volumetric_fog_energy = 1.4
		l.visible = false
		add_child(l)
		spot_a.append(l)
	if Rooftops.me:
		Rooftops.me.more = Game.world.city.pier.ways.duplicate(true)
		for w: Dictionary in Rooftops.me.more:
			w.long = Rooftops._length(w.path)
		Rooftops.me.more.append(crane.climb)
	if open():
		_restore()


func open() -> bool:
	return lent or m.roaming()


func _restore() -> void:
	var b: Dictionary = data().box
	if b.is_empty():
		return
	b.cars = b.cars.filter(func(e: Dictionary) -> bool: return CarSpecs.knows(e.kind))
	_put_box(b)


func _put_box(b: Dictionary) -> void:
	mine = Box.new(int(b.size), 1 + int(b.size) % 5)
	add_child(mine)
	mine.global_position = b.at
	mine.shut = 1.0 if b.shut else 0.0
	mine._pose()
	mine.show_cars(b.cars)
	boxes.append(mine)


# ---------------------------------------------------------------- the ship

func _build_ship() -> void:
	ship = Node3D.new()
	add_child(ship)
	ship.position = Vector3(-30, Waterfront.LEVEL, Waterfront.QUAY + 11.5)
	var k := Kit.new()
	var black := Mat.surf("paintedMetal", 2.4, Color(0.075, 0.085, 0.10), {"desat": 0.7, "grime": 0.6})
	var red := Mat.surf("rust", 2.4, Color(0.38, 0.13, 0.10))
	var deck := Mat.surf("rust", 2.0, Color(0.28, 0.25, 0.23))
	var white := Mat.surf("plaster", 2.4, Color(0.62, 0.62, 0.58), {"grime": 0.6, "desat": 0.8})
	var line := [] # half width along the ship
	for i in 25:
		var x := -58.0 + i * 5.0
		var f := clampf((62.0 - x) / 24.0, 0.0, 1.0)
		line.append([x, 9.2 * sqrt(f) * (1.0 if x > -52.0 else 0.88)])
	for i in line.size() - 1:
		var a: Array = line[i]
		var b: Array = line[i + 1]
		var ha := 5.0 + maxf(0.0, a[0] - 34.0) * 0.10
		var hb := 5.0 + maxf(0.0, b[0] - 34.0) * 0.10
		for s: float in [-1.0, 1.0]:
			for q: Array in [[red, -2.0, 0.5, -2.0, 0.5], [black, 0.5, ha, 0.5, hb]]:
				var p := [Vector3(a[0], q[1], s * a[1]), Vector3(b[0], q[3], s * b[1]), Vector3(b[0], q[4], s * b[1]), Vector3(a[0], q[2], s * a[1])]
				if s > 0.0:
					k.quad(q[0], p[0], p[1], p[2], p[3])
				else:
					k.quad(q[0], p[1], p[0], p[3], p[2])
		k.quad(deck, Vector3(a[0], 4.9, a[1]), Vector3(b[0], 4.9, b[1]), Vector3(b[0], 4.9, -b[1]), Vector3(a[0], 4.9, -a[1]))
	k.quad(black, Vector3(-58, -2, -8.1), Vector3(-58, -2, 8.1), Vector3(-58, 5, 8.1), Vector3(-58, 5, -8.1))
	# the house at the stern, the funnel, two masts with derricks
	k.box(white, Vector3(-55, 4.9, -7.0), Vector3(13, 6.0, 14.0))
	k.box(white, Vector3(-54, 10.9, -5.6), Vector3(10, 3.0, 11.2))
	k.box(white, Vector3(-52.5, 13.9, -7.4), Vector3(6.5, 2.6, 14.8))
	k.box(black, Vector3(-53.6, 13.9, -1.6), Vector3(3.4, 6.0, 3.2))
	k.box(Mat.surf("paintedMetal", 1.0, Color(0.45, 0.10, 0.06)), Vector3(-53.65, 17.4, -1.65), Vector3(3.5, 1.2, 3.3))
	var glow := Mat.emissive(Color(1, 0.80, 0.50), 1.5)
	var dim := Mat.surf("paintedMetal", 1.0, Color(0.03, 0.035, 0.04))
	for r in 3:
		for i in 7:
			var y := 6.4 + r * 2.2 if r < 2 else 12.0
			k.box(glow if (i * 5 + r * 3) % 4 == 0 else dim, Vector3(-41.98 if r < 2 else -43.98, y, -5.6 + i * 1.7 if r < 2 else -4.6 + i * 1.4), Vector3(0.05, 0.75, 0.6))
	for i in 7:
		k.box(glow if i in [2, 3] else dim, Vector3(-45.98, 14.7, -6.2 + i * 1.85), Vector3(0.05, 1.1, 1.5))
	for x: float in [-20.0, 26.0]:
		k.tube(white, PackedVector3Array([Vector3(x, 4.9, 0), Vector3(x, 20.0, 0)]), 0.42, 10, Color.WHITE, 0.26)
		for s: float in [-1.0, 1.0]:
			k.tube(white, PackedVector3Array([Vector3(x, 6.5, 0), Vector3(x + s * 14.0, 15.0, s * 3.0)]), 0.16, 8)
			k.tube(dim, PackedVector3Array([Vector3(x, 19.6, 0), Vector3(x + s * 14.0, 15.0, s * 3.0)]), 0.03, 5)
	var r := RandomNumberGenerator.new()
	r.seed = 8
	for x: float in [-33.0, 6.0, 14.5, 38.0]:
		for z: float in [-4.6, -1.5, 1.6, 4.7]:
			if x == -33.0 and z < 0.0 or absf(z) > 4.0 and x > 30.0:
				continue
			for i in r.randi_range(1, 2):
				Waterfront.container(k, Vector3(x, 4.92 + i * 2.62, z), Vector3(8.0 if x < 0.0 else 7.0, 2.6, 2.44), r.randi())
	for x in range(-56, 60, 4): # rail
		var w := 9.0 * sqrt(clampf((62.0 - x) / 24.0, 0.0, 1.0)) - 0.2
		for s: float in [-1.0, 1.0]:
			k.box(white, Vector3(x, 4.9, s * w - 0.03), Vector3(0.06, 1.0, 0.06))
	k.commit(ship, "ship")
	for q: Array in [[Vector3(-40.5, 9.5, 0), Color(1, 0.84, 0.6), 7.0, 26.0], [Vector3(26, 15, 0), Color(1, 0.92, 0.8), 6.0, 24.0]]:
		var l := OmniLight3D.new()
		l.position = q[0]
		l.light_color = q[1]
		l.light_energy = q[2]
		l.omni_range = q[3]
		l.distance_fade_enabled = true
		l.distance_fade_begin = 130.0
		ship.add_child(l)
	for s: float in [-1.0, 1.0]:
		var t := Label3D.new()
		t.name = "name%d" % int(s)
		t.font = load("res://assets/fonts/Overpass.ttf")
		t.font_size = 96
		t.pixel_size = 0.011
		t.outline_size = 0
		t.shaded = true
		t.double_sided = false
		t.modulate = Color(0.75, 0.75, 0.7)
		t.position = Vector3(30.0, 3.6, s * 9.28)
		t.rotation.y = 0.0 if s > 0.0 else PI
		ship.add_child(t)
	hull = AnimatableBody3D.new()
	hull.sync_to_physics = false
	hull.collision_layer = 1
	hull.collision_mask = 0
	for q: Array in [[Vector3(-8, 1.4, 0), Vector3(100, 7.0, 18.2)], [Vector3(-48.5, 9.0, 0), Vector3(13, 8.0, 14)]]:
		var cs := CollisionShape3D.new()
		var b := BoxShape3D.new()
		b.size = q[1]
		cs.shape = b
		cs.position = q[0]
		hull.add_child(cs)
	ship.add_child(hull)


func deck_spot() -> Vector3:
	return Vector3(ship.position.x + 0.0, Waterfront.LEVEL + 4.92, Waterfront.QUAY + 9.5)


func on_deck(p: Vector3) -> bool:
	return ship != null and ship.visible and absf(p.x - ship.position.x + 8.0) < 52.0 and absf(p.z - ship.position.z) < 9.6 and p.y > 0.5


## The clock comes from the host once a second; in between it runs on here.
var shown_t := 0.0
func _time() -> float:
	var c := float(data().clock)
	if not Net.guest():
		return c
	shown_t -= get_physics_process_delta_time()
	shown_t = c if absf(shown_t - c) > 3.0 else lerpf(shown_t, c, 0.02)
	return shown_t


## Where she lies: alongside, on her way in, or on her way out.
func _place_ship() -> void:
	var c := sail if lent else _time()
	var x := -30.0
	if c <= 0.0:
		var gone := -c
		x = -30.0 + gone * gone * 0.06 if gone < AWAY * 0.62 else -30.0 - pow(maxf(0.0, AWAY - gone), 2.0) * 0.22
	ship.position.x = x
	ship.visible = absf(x + 30.0) < 260.0
	var there := absf(x + 30.0) < 0.5
	if hull.collision_layer != (1 if there else 0):
		hull.collision_layer = 1 if there else 0
	var no := int(data().no) + (0 if c > 0.0 or -c < AWAY * 0.62 else 1)
	for l: Node in ship.get_children():
		if l is Label3D and l.text != ship_name(no):
			l.text = ship_name(no)


# ---------------------------------------------------------------- the gate

func _build_gate() -> void:
	var g := Waterfront.GATE
	var z := Waterfront.WALL + 1.2
	gate = Node3D.new()
	gate.position = Vector3(g + Waterfront.GAP - 0.2, 1.0, z)
	add_child(gate)
	var k := Kit.new()
	for i in 12:
		k.box(Props.red() if i % 2 == 0 else Props.white(), Vector3(-9.6 + i * 0.8, -0.06, -0.03), Vector3(0.8, 0.12, 0.06))
	k.commit(gate, "arm")
	var post := Kit.new()
	post.rbox(Props.yellow(), Vector3(g + Waterfront.GAP - 0.4, 0, z - 0.2), Vector3(0.4, 1.15, 0.4), 0.03)
	post.commit(self, "post")
	var body := StaticBody3D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	gate_body = CollisionShape3D.new()
	var b := BoxShape3D.new()
	b.size = Vector3(Waterfront.GAP * 2.0, 1.1, 0.2)
	gate_body.shape = b
	gate_body.position = Vector3(g, 0.6, z)
	body.add_child(gate_body)
	add_child(body)
	leaf = Node3D.new()
	add_child(leaf)
	var st := Mat.surf("shutter", 0.8, Color(0.24, 0.27, 0.28), {"grime": 0.6})
	var kl := Kit.new()
	kl.box(st, Vector3(g - Waterfront.GAP, 0.05, Waterfront.WALL - 0.05), Vector3(Waterfront.GAP * 2.0, 2.9, 0.1))
	kl.commit(leaf, "leaf")
	var lb := StaticBody3D.new()
	lb.collision_layer = 1
	lb.collision_mask = 0
	var lc := CollisionShape3D.new()
	var ls := BoxShape3D.new()
	ls.size = Vector3(Waterfront.GAP * 2.0, 8.0, 0.3)
	lc.shape = ls
	lc.position = Vector3(g, 4.0, Waterfront.WALL)
	lb.add_child(lc)
	lb.name = "shut"
	leaf.add_child(lb)
	if open():
		leaf.queue_free()
		leaf = null


## Whether he has any business in here, as far as anybody can tell.
static func allowed() -> bool:
	return lent or int(data().entry) == int(data().no) or Badge.uniform()


func _mind_gate(p: Player, dt: float) -> void:
	var at := p.where()
	var g := Vector3(Waterfront.GATE, 0, Waterfront.WALL)
	var gap := Vector2(at.x - g.x, at.z - g.z).length()
	var up := false
	if gap < 13.0 and (allowed() or at.z > Waterfront.WALL + 1.5):
		up = true
	if Game.wanted > 0 and Game.world.police.units.any(func(u: Variant) -> bool: return is_instance_valid(u) and u.global_position.distance_to(g) < 26.0):
		up = true # they don't wait for an arm
	if Net.me and int(data().entry) == int(data().no):
		for n: Nick in Net.me.nicks.values():
			up = up or Vector2(n.where().x - g.x, n.where().z - g.z).length() < 13.0
	if has_meta("broken"):
		up = true
	elif not up and p.car and gap < 5.5 and absf(p.car.speed) > 6.5 and at.z < Waterfront.WALL + 1.6:
		set_meta("broken", true)
		if Net.me:
			Net.me.tell(0, "pier arm", [])
		up = true
		open_t = 0.6
		Sfx.at(Sfx.rand("crash", 4), gate.global_position, 0.0, 1.5, 12.0)
		Game.crime(0.5, at)
		_shout("gate", LINES.out[0])
		trespass = 6.0
	open_t = move_toward(open_t, 1.0 if up else 0.0, dt * 0.9)
	gate.rotation.z = -smoothstep(0.0, 1.0, open_t) * 1.32
	gate_body.disabled = open_t > 0.35
	if gap < 8.0 and at.z < Waterfront.WALL + 1.5:
		if not allowed():
			if not told.has("gate"):
				told.gate = true
				_shout("gate", LINES.gate.pick_random())
			if p.prompt == "" and p.can_act():
				p.prompt = "Pay the watchman $%d" % ENTRY if Save.cash >= ENTRY else "The watchman wants $%d" % ENTRY
				p.prompt_action = "shove" if Save.cash >= ENTRY else ""
				if Save.cash >= ENTRY and Input.is_action_just_pressed("shove"):
					Save.earn(-ENTRY, "The watchman")
					data().entry = data().no
					Save.keep()
					Sfx.ui("ui", -8.0, 1.2)
					_shout("gate", LINES.paid.pick_random())
		elif Badge.uniform() and not told.has("cop"):
			told.cop = true
			_shout("gate", LINES.cop.pick_random())
	elif gap > 40.0:
		told.erase("gate")
		told.erase("cop")


func _shout(who: String, text: String) -> void:
	var n: Variant = folk.get(who)
	if is_instance_valid(n) and n.state != Npc.S.DOWN:
		Game.shout(n, text, 3.0)


# ---------------------------------------------------------------- who works here

func _man(look: Array, role: String, at: Vector3, face: Vector3) -> Npc:
	var n := Game.world.crowd.spawn_at(look.duplicate(true), role, at)
	n.keep = true
	n.state = Npc.S.WAIT
	n.timer = 1e9
	n.floor_y = at.y
	n.global_position = at
	n.facing = atan2(at.x - face.x, at.z - face.z)
	n.rotation.y = n.facing
	n.reset_physics_interpolation()
	return n


func _wake_up(on: bool) -> void:
	if on == active:
		return
	active = on
	for l in spot_a:
		l.visible = on
	for l in haze:
		l.visible = on
	if not on:
		send_home()
		remove_meta("broken") if has_meta("broken") else null
		return
	if open() and Wharf.me == null:
		people()


func send_home() -> void:
	for n: Variant in folk.values() + guards + thieves + [inspector]:
		if is_instance_valid(n) and n.state != Npc.S.DOWN and not n.held and not n.ghost:
			Game.world.crowd.npcs.erase(n)
			n.queue_free()
	folk.clear()
	guards.clear()
	thieves.clear()
	inspector = null


func people() -> void:
	folk.gate = _man(["coat", {"beanie": true}], "ped", Vector3(Waterfront.GATE + Waterfront.GAP + 0.2, 0.05, Waterfront.WALL + 2.6), Vector3(Waterfront.GATE, 0, Waterfront.WALL - 4.0))
	folk.clerk = _man(["worker", {"tint": Color(0.5, 0.55, 0.6)}], "ped", Waterfront.DESK + Vector3(2.6, -0.1, 0.5), Waterfront.DESK + Vector3(0, 0, -6))
	for i in 2:
		var way: Array = [[Vector3(-78, 0, 547), Vector3(24, 0, 547), Vector3(24, 0, 593), Vector3(-78, 0, 593)], [Vector3(78, 0, 545), Vector3(44, 0, 545), Vector3(44, 0, 594), Vector3(112, 0, 594), Vector3(112, 0, 545)]][i]
		var n := _man(Crowd.COP, "cop", way[0], way[1])
		n.led = true
		n.set_meta("way", way)
		n.set_meta("at", 1)
		guards.append(n)


## The two on their rounds. Somebody without a pass gets told once, and then the police hear about it.
func _rounds(p: Player, dt: float) -> void:
	var seen := false
	for n: Variant in guards.duplicate():
		if not is_instance_valid(n):
			guards.erase(n)
			continue
		if n.state != Npc.S.WAIT:
			n.led = false
			continue
		if n.ghost: # his way is somebody else's business, but he sees me too
			if not allowed() and Waterfront.in_yard(p.where(), -0.5) and n.global_position.distance_to(p.where()) < 17.0 and p.global_position.y < 6.0 and _clear(n, p):
				seen = true
				if trespass > 1.2 and warned <= 0.0:
					warned = 14.0
					Game.shout(n, LINES.out.pick_random(), 2.8)
			continue
		if Game.wanted > 0 and n.dist_to_player() < 45.0:
			n.led = false
			n.state = Npc.S.PURSUE
			continue
		n.led = true
		var way: Array = n.get_meta("way")
		var gap: float = n.global_position.distance_to(p.where())
		var sees: bool = not allowed() and Waterfront.in_yard(p.where(), -0.5) and gap < 17.0 and p.global_position.y < 6.0 and _clear(n, p)
		if sees:
			seen = true
			n._turn_to(p.where(), dt)
			n.human.play("idle")
			n.velocity = Vector3.ZERO
			if trespass > 1.2 and warned <= 0.0:
				warned = 14.0
				Game.shout(n, LINES.out.pick_random(), 2.8)
			continue
		if n.march(way[int(n.get_meta("at"))], dt, 1.25):
			n.set_meta("at", (int(n.get_meta("at")) + 1) % way.size())
	if seen:
		trespass += dt
		if trespass > 9.0 and Game.wanted == 0:
			trespass = 0.0
			for n: Variant in guards:
				if is_instance_valid(n) and n.state == Npc.S.WAIT and n.dist_to_player() < 20.0:
					Game.shout(n, LINES.last.pick_random(), 2.6)
					break
			Game.set_wanted(1)
	else:
		trespass = maxf(0.0, trespass - dt * 0.4)
	warned = maxf(0.0, warned - dt)


func _clear(n: Npc, p: Player) -> bool:
	return get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(n.global_position + Vector3.UP * 1.6, p.where() + Vector3.UP * 1.2, 1)).is_empty()


# ---------------------------------------------------------------- every step

func _physics_process(dt: float) -> void:
	if not Game.playing():
		return
	var p := Game.world.player
	var at := p.where()
	tick -= dt
	if tick <= 0.0:
		tick = 0.5
		var gap := maxf(0.0, Waterfront.WALL - at.z) + maxf(0.0, absf(at.x) - Waterfront.EAST)
		_wake_up(gap < 90.0)
		if Wharf.me and open():
			Wharf.me.mind(self)
		if active:
			_place_lamps(at)
	if open():
		_clock(dt)
	if not active:
		return
	_place_ship()
	if not open():
		return
	if leaf and open(): # a night of the story has got to the part with the pier
		leaf.queue_free()
		leaf = null
		active = false
	_mind_gate(p, dt)
	_rounds(p, dt)
	_mind_box(p, dt)
	_visitors(p, dt)


func _place_lamps(at: Vector3) -> void:
	var masts: Array = Game.world.city.pier.masts.duplicate()
	masts.sort_custom(func(a: Vector3, b: Vector3) -> bool: return a.distance_squared_to(at) < b.distance_squared_to(at))
	for i in spot_a.size():
		if spot_a[i].global_position.distance_to(masts[i]) > 0.1:
			spot_a[i].global_position = masts[i]
			spot_a[i].rotation.x = -PI * (0.5 if masts[i].z < Waterfront.QUAY - 20.0 else 0.66) # the ones on the quay lean over to the ship


func _clock(dt: float) -> void:
	var d := data()
	if lent or Net.guest():
		return
	var was := float(d.clock)
	d.clock = was - dt
	if d.get("stale", 0.0) > 0.0:
		d.stale = maxf(0.0, float(d.stale) - dt / FRESH)
	if was > 0.0:
		var t := PORT - float(d.clock)
		if was > 60.0 and d.clock <= 60.0 and not d.box.is_empty() and not d.box.cars.is_empty():
			_all("The %s sails in a minute%s" % [ship_name(d.no).capitalize(), "" if d.box.shut else ". Your container is still open"])
		if not d.checked and t >= CHECK:
			d.checked = true
			if not Wharf.pass_on("customs"):
				_customs()
		if float(d.theft) > 0.0 and t >= float(d.theft):
			d.theft = -1.0
			if not Wharf.pass_on("thieves"):
				_thieves()
		if d.clock <= 0.0:
			_sail()
	elif d.clock <= -AWAY:
		d.no = int(d.no) + 1
		d.clock = PORT
		_new_ship(d)
		Save.keep()
	if d.clock > 0.0 and d.clock < 45.0 and mine and not d.box.is_empty() and d.box.shut and not d.box.cars.is_empty() and int(d.box.row) != ABOARD and (active or not Wharf.runs()) and Crane.me.quiet() and not d.has("tried"):
		d.tried = d.no
		if not Wharf.pass_on("aboard"):
			load_up()
	if d.has("tried") and d.tried != d.no:
		d.erase("tried")


## Something that everybody has to know.
func _all(text: String) -> void:
	Game.notice.emit(text)
	Homes.tell(text)


## The crane man puts it on board.
func load_up() -> void:
	if mine and active and Crane.me.quiet() and inside(mine).is_empty():
		Crane.me.order(mine, deck_spot())


## The container is gone from here: with the ship, or for good.
func cast_off(sails: bool) -> void:
	if Crane.me.load == mine:
		Crane.me.load = null
		Crane.me.job = {}
	boxes.erase(mine)
	Crane.me.falling.erase(mine)
	var gone := mine
	mine = null
	if not sails:
		gone.queue_free()
		return
	gone.reparent(ship)
	gone.collision_layer = 0
	gone.global_position = deck_spot()
	get_tree().create_timer(AWAY * 0.6, false).timeout.connect(func() -> void:
		if is_instance_valid(gone):
			gone.queue_free())


## She goes. What is in a closed container is paid for.
func _sail() -> void:
	var d := data()
	var b: Dictionary = d.box
	Sfx.at("horn", ship.global_position + Vector3(0, 14, 0), 6.0, 0.28, 90.0)
	if b.is_empty() or b.cars.is_empty():
		return
	if not b.shut:
		_all("She sailed without your container. The doors were open")
		return
	if mine and not inside(mine).is_empty() or Wharf.me and not Wharf.runs() and Wharf.me.boss != 0 and Wharf.me.alive > 0:
		b.shut = false
		Game.say("CRANE MAN", LINES.knock[0], 3.6)
		_all("She sailed without your container. There's somebody in it")
		return
	var sum := total()
	d.sent = int(d.sent) + 1
	d.stale = minf(1.0, float(d.get("stale", 0.0)) + EACH * b.cars.size())
	d.earned = int(d.earned) + int(sum[0])
	d.box = {}
	if mine:
		cast_off(true)
	Crimes.warm("cars", 0.05 * b.cars.size())
	Save.earn(int(sum[0]), "Cars on the ship")
	_all("The %s has sailed. %d car%s%s: $%s" % [ship_name(d.no).capitalize(), b.cars.size(), "" if b.cars.size() == 1 else "s", ", " + sum[1] if sum[1] != "" else "", Style.money(int(sum[0]))])
	Sfx.ui("ui", -6.0, 1.3)


# ---------------------------------------------------------------- the container

## Everybody who is in it, on their feet or not.
func inside(b: Box) -> Array:
	return Game.world.crowd.npcs.filter(func(n: Variant) -> bool:
		if not is_instance_valid(n) or n.state == Npc.S.DRIVE:
			return false
		var l: Vector3 = b.to_local(n.lying_at() if n.state == Npc.S.DOWN and not n.human.rag.is_empty() else n.global_position)
		return absf(l.x) < b.size.x * 0.5 and absf(l.z) < b.size.z * 0.5 and l.y > -0.5 and l.y < b.size.y)


func row_of(at: Vector3) -> int:
	for i in 3:
		if absf(at.x - Waterfront.ROWS[i]) < 9.0 and absf(at.z - Waterfront.PAD_Z) < 26.0:
			return i
	return -1


func put_down(n: Box) -> void:
	if n != mine:
		return
	var b: Dictionary = data().box
	if b.is_empty():
		return
	if Wharf.me and not n.has_meta("by_me"): # he who let it down writes it into the book
		return
	b.at = n.global_position
	b.row = ABOARD if on_deck(n.global_position + Vector3.UP) else row_of(n.global_position)
	if int(b.row) == ABOARD:
		Game.notice.emit("On board. Nobody looks into that one any more")
	Save.keep()


func sunk(n: Box) -> void:
	boxes.erase(n)
	if n == mine and Wharf.me and not n.has_meta("by_me"):
		mine = null
	elif n == mine:
		mine = null
		var had: int = data().box.get("cars", []).size()
		data().box = {}
		Save.keep()
		_all("Your container is at the bottom of the harbor" + (". So are %d cars" % had if had > 1 else ""))
	n.queue_free()


func rent(size: int) -> void:
	var c: int = RENT[size][0]
	Save.earn(-c, "A container")
	var i := _free_row()
	var b := {"size": size, "cars": [], "at": Vector3(Waterfront.ROWS[i], 0.0, Waterfront.PAD_Z), "row": i, "shut": false}
	data().box = b
	_put_box(b)
	Save.keep()
	Game.notice.emit("Row %s. Drive them in, close the doors, and be patient" % "ABC"[i])


## A pad nothing stands on, and not the one customs is going to look at.
func _free_row() -> int:
	var order := [0, 1, 2]
	order.sort_custom(func(a: int, _b: int) -> bool: return a != int(data().check))
	for i: int in order:
		if _is_free(i):
			return i
	return order[0]


func _is_free(i: int) -> bool:
	var at := Vector3(Waterfront.ROWS[i], 0, Waterfront.PAD_Z)
	for b: Variant in boxes:
		if is_instance_valid(b) and b != mine and absf(b.global_position.x - at.x) < 3.6 and absf(b.global_position.z - at.z) < 18.0:
			return false
	for v: Variant in Game.world.traffic.cars:
		if is_instance_valid(v) and absf(v.global_position.x - at.x) < 3.4 and absf(v.global_position.z - at.z) < 14.0:
			return false
	return true


func door(b: Box) -> Vector3:
	return b.to_global(Vector3(0, 0, -b.size.z * 0.5))


func _mind_box(p: Player, dt: float) -> void:
	if mine == null or not is_instance_valid(mine):
		return
	var b: Dictionary = data().box
	if b.is_empty():
		return
	mine.swing(b.shut, dt)
	if Crane.me.load == mine or Crane.me.falling.has(mine) or int(b.row) == ABOARD or Wharf.me and str(Wharf.me.crane.get("load")) == "mine":
		return
	var at := door(mine)
	if p.state == Player.State.FOOT and p.can_act() and p.prompt == "" and p.haul.who == null and p.global_position.distance_to(at) < 3.4 and mine.to_local(p.global_position).z < -mine.size.z * 0.5 + 0.8:
		if b.shut:
			p.prompt = "Open the doors"
		else:
			p.prompt = "Close the doors. %d of %d cars" % [b.cars.size(), b.size]
		p.prompt_action = "shove"
		if Input.is_action_just_pressed("shove"):
			b.shut = not b.shut
			if b.shut:
				for v: Variant in Game.world.traffic.cars.duplicate():
					if is_instance_valid(v) and _in_box(v):
						_strap(v, b)
			Sfx.at("door_close" if b.shut else "door_open", at, 3.0, 0.45, 10.0)
			Save.keep()
	if b.shut:
		return
	for v: Variant in Game.world.traffic.cars.duplicate():
		if is_instance_valid(v) and _in_box(v):
			_strap(v, b)


func _in_box(v: Vehicle) -> bool:
	if v.ghost or v.is_player or v.hitched or v.driver != null or v.linear_velocity.length() > 0.35 or v.hp <= 0.0:
		return false
	var l := mine.to_local(v.global_position)
	return absf(l.x) < 1.6 and l.z > -mine.size.z * 0.5 + float(v.d.length) * 0.5 - 1.2 and l.z < mine.size.z * 0.5 and absf(l.y) < 1.0


## A car that stands in there gets tied down and pushed up to the others.
func _strap(v: Vehicle, b: Dictionary) -> void:
	var no := ""
	if v == Game.world.traffic.tow or v == Game.world.traffic.spare:
		no = "Not the truck. You need the truck"
	elif not fits(v.kind):
		no = "A %s doesn't go in there" % String(v.spec.type).to_lower()
	elif b.cars.size() >= int(b.size):
		no = "It's full"
	elif Game.world.crowd.npcs.any(func(n: Variant) -> bool: return is_instance_valid(n) and (n.lies_in == v or (n.state == Npc.S.DRIVE and v.is_ancestor_of(n)))):
		no = "Somebody is still in it. Cars and goods only"
	elif not v.stolen and not v.has_meta("mine"):
		v.stolen = true
	if no != "":
		if not v.has_meta("refused"):
			v.set_meta("refused", true)
			Game.notice.emit(no)
		return
	if Net.guest() and Work.kept(v): # that one the host wants to keep
		if not v.has_meta("asked"):
			v.set_meta("asked", true)
			Ask.first(0, "ship the %s, which is marked keep" % v.spec.name, func() -> void: if is_instance_valid(v): v.set_meta("may", true), true)
		if not v.has_meta("may"):
			return
	var e := {}
	Garage._write(e, v)
	e.erase("at")
	e.erase("yaw")
	Garage.gone(v)
	b.cars.append(e)
	Game.world.traffic.remove(v)
	mine.show_cars(b.cars)
	Save.keep()
	Sfx.at("chain", mine.global_position, -4.0, 1.0, 8.0)
	Game.notice.emit("Strapped down: %d of %d.%s $%s if she takes it" % [b.cars.size(), b.size, " She wants that one." if e.kind in data().wants else "", Style.money(value(e))])


## The last one in comes out again, in front of the doors.
func unload() -> void:
	var b: Dictionary = data().box
	if b.is_empty() or b.cars.is_empty() or mine == null:
		return
	var e: Dictionary = b.cars.pop_back()
	var at := mine.to_global(Vector3(0, 0.1, -mine.size.z * 0.5 - 10.4))
	var v := Game.world.traffic.spawn(e.kind, Transform3D(Basis(Vector3.UP, mine.global_rotation.y), at), e.color, e.opts)
	v.hp = e.hp
	v.locked = false
	v.has_alarm = false
	v.stolen = true
	v.keep = true
	v.set_meta("refused", true) # until it has been driven
	mine.show_cars(b.cars)
	Save.keep()


# ---------------------------------------------------------------- those who look inside

func _customs() -> void:
	var d := data()
	var b: Dictionary = d.box
	var row := int(d.check)
	var hit: bool = not b.is_empty() and not b.cars.is_empty() and int(b.row) == row and int(d.slip) != int(d.no)
	if active and mine:
		inspector = _man(Crowd.COP, "cop", Vector3(Waterfront.ROWS[row] + 4.5, 0.05, Waterfront.PAD_Z - 16.0), Vector3(Waterfront.ROWS[row], 0, Waterfront.PAD_Z - 12.0))
		Game.shout(inspector, LINES.customs[1 if hit else 0], 3.0)
		var n := inspector
		get_tree().create_timer(16.0, false).timeout.connect(func() -> void:
			if is_instance_valid(n) and n.state != Npc.S.DOWN:
				Game.world.crowd.npcs.erase(n)
				n.queue_free())
	if not hit:
		if not b.is_empty() and not b.cars.is_empty():
			_all("Customs went through row %s. Not yours" % "ABC"[row])
		return
	var had: int = b.cars.size()
	b.cars = []
	b.shut = false
	if mine:
		mine.show_cars([])
	Save.keep()
	_all("Customs opened your container in row %s. They kept %s" % ["ABC"[row], "the car" if had == 1 else "all %d cars" % had])
	if Net.me:
		Net.me.tell(0, "pier hit", [])
	caught()


## Standing next to it when they looked inside.
func caught() -> void:
	if active and Game.player_pos().distance_to(door(mine) if mine else Vector3.ZERO) < 40.0 and not Badge.uniform():
		Game.set_wanted(maxi(1, Game.wanted))


## Two men with a bolt cutter. With somebody there they have to be sent away; with nobody there they may get one.
func _thieves() -> void:
	var d := data()
	var b: Dictionary = d.box
	if b.is_empty() or b.cars.is_empty() or int(b.row) == ABOARD or int(d.watch) == int(d.no):
		return
	if active and mine:
		for i in 2:
			var at := door(mine) + Vector3(-1.0 + i * 2.0, 0.05, -9.0 - i)
			var n := _man(Crowd.THUGS[i], "thug", at, door(mine))
			n.led = true
			thieves.append(n)
		theft = 26.0
		Game.shout(thieves[0], LINES.thief[0], 2.4)
		_all("Somebody is at your container")
	elif randf() < 0.5:
		_take_one()


func _take_one() -> void:
	var b: Dictionary = data().box
	if b.is_empty() or b.cars.is_empty():
		return
	var e: Dictionary = b.cars.pop_back()
	b.shut = false
	if mine:
		mine.show_cars(b.cars)
	Save.keep()
	_all("Somebody got into your container. The %s is gone" % CarSpecs.of(e.kind).name)


func _visitors(p: Player, dt: float) -> void:
	if thieves.is_empty() or not Wharf.runs():
		return
	thieves = thieves.filter(func(n: Variant) -> bool: return is_instance_valid(n) and n.state != Npc.S.DOWN)
	if thieves.is_empty() or mine == null:
		theft = 0.0
		return
	theft -= dt
	var close := false
	for i in thieves.size():
		var n: Npc = thieves[i]
		if n.state != Npc.S.WAIT:
			close = true
			continue
		if n.dist_to_player() < 4.5 and p.car == null:
			n.led = false
			n._start_fight()
			if not told.has("thief"):
				told.thief = true
				Game.shout(n, LINES.thief[1], 2.4)
			close = true
			continue
		if Share.near_others(n.global_position, 4.5): # one of the others walks up: that will do
			for o: Npc in thieves:
				o.led = false
				o.panic(0.0)
			Game.shout(n, LINES.thief[1], 2.4)
			thieves.clear()
			return
		if n.march(door(mine) + Vector3(-0.8 + i * 1.6, 0, -0.7), dt, 1.7):
			n._turn_to(door(mine) + Vector3(0, 0, 4), dt)
			n.human.play("idle")
			if theft < 14.0 and fmod(theft, 1.6) < dt:
				Sfx.at("clank", n.global_position, -4.0, 1.4, 8.0)
	if theft <= 0.0 and not close:
		_take_one()
		for n: Npc in thieves:
			n.led = false
			n.panic(0.0)
		thieves.clear()


# ---------------------------------------------------------------- the office

func at_desk(p: Player) -> bool:
	if p.state != Player.State.FOOT or not p.can_act() or p.global_position.distance_to(Waterfront.DESK) > 2.1 or p.haul.who:
		return false
	p.prompt = "Pier office"
	if Input.is_action_just_pressed("interact"):
		if not told.has("clerk"):
			told.clerk = true
			_shout("clerk", LINES.clerk.pick_random())
		page()
	return true


static func minutes(s: float) -> String:
	var n := ceili(s / 60.0)
	return "a minute" if n <= 1 else "%d minutes" % n


func page() -> void:
	var d := data()
	var rows: Array = []
	var pay := func(text: String, cost: int, what: Callable, when := true) -> void:
		rows.append([text, (func() -> void:
			Save.earn(-cost, "At the pier office")
			what.call()
			Save.keep()
			page()) if when and Save.cash >= cost else null])
	var b: Dictionary = d.box
	if not in_port():
		rows.append(["The %s is due in %s" % [ship_name(int(d.no) + 1).capitalize(), minutes(AWAY + float(d.clock))], null])
	else:
		if float(d.get("stale", 0.0)) > 0.12:
			rows.append(["They've had a lot of your cars lately: %d%% off. It wears off" % roundi(TIRED * float(d.stale) * 100.0), null])
		rows.append(["She wants: %s. %s times the money" % [", ".join(d.wants.map(func(k: String) -> String: return CarSpecs.of(k).name)), str(WANTED)], null])
		var t := CHECK - (PORT - float(d.clock))
		rows.append(["Customs looks into row %s in %s" % ["ABC"[int(d.check)], minutes(t)] if not d.checked else "Customs has been through. Row %s" % "ABC"[int(d.check)], null])
	if b.is_empty():
		for s: int in RENT:
			var need: int = RENT[s][1]
			if int(d.sent) < need:
				rows.append(["A container for %d cars. After %d %s with you" % [s, need, "sailing" if need == 1 else "sailings"], null])
			else:
				pay.call("A container for %d cars, until she sails. $%d" % [s, RENT[s][0]], RENT[s][0], rent.bind(s))
	else:
		var sum := total()
		rows.append(["Your container: %d of %d cars, %s, doors %s" % [b.cars.size(), b.size, "on board" if int(b.row) == ABOARD else ("row " + "ABC"[int(b.row)] if int(b.row) >= 0 else "not in any row"), "closed" if b.shut else "open"], null])
		for e: Dictionary in b.cars:
			rows.append(["%s, $%s%s" % [CarSpecs.of(e.kind).name, Style.money(value(e)), ". She wants it" if e.kind in d.wants else ""], null])
		if not b.cars.is_empty():
			rows.append(["Worth $%s when she sails%s" % [Style.money(int(sum[0])), ", " + sum[1] if sum[1] != "" else ""], null])
			if int(b.row) != ABOARD:
				rows.append(["Take the last one out again", func() -> void:
					b.shut = false
					unload()
					page()])
		if int(b.row) != ABOARD and Crane.me.quiet() and not Crane.me.falling.has(mine):
			for i in 3:
				if i != int(b.row):
					var free := _is_free(i)
					pay.call("Have it moved to row %s. $%d" % ["ABC"[i], MOVE] if free else "Row %s is taken" % "ABC"[i], MOVE, (func() -> void: Crane.me.order(mine, Vector3(Waterfront.ROWS[i], 0, Waterfront.PAD_Z))), free and inside(mine).is_empty())
		if in_port() and not d.checked and int(d.slip) != int(d.no):
			pay.call("Customs could look somewhere else. $%d" % SLIP, SLIP, func() -> void: d.slip = d.no)
		if int(d.watch) != int(d.no):
			pay.call("The watchman could stand by it tonight. $%d" % WATCH, WATCH, func() -> void: d.watch = d.no)
	Hideout.page("Pier office", "The %s sails in %s. $%s in your pocket" % [ship_name(d.no).capitalize(), minutes(float(d.clock)), Style.money(Save.cash)] if in_port() else "No ship. $%s in your pocket" % Style.money(Save.cash), rows)


## Everything a person on foot can do here. True when there is a prompt.
func run(p: Player) -> bool:
	if not active or not open():
		return false
	return at_desk(p) or Crane.me.offer(p)
