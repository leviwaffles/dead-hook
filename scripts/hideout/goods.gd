class_name Goods
## Everything small that money buys: something to eat now, something for the pocket, things to wear that keep working, junk for the truck
## and furniture for upstairs. All of it helps a little and none of it is needed.

## Eaten on the spot. hp: how much better he feels, breath: seconds in which running tires him less, numb: seconds in which blows hurt less.
const NOW := {
	"coffee": ["Coffee", 3, 10, 60, 0], "cola": ["Cola, mostly ice", 2, 5, 40, 0], "shake": ["Chocolate milkshake", 5, 20, 40, 0], "pie": ["Pie, today's", 6, 30, 0, 0],
	"soup": ["Soup of the day. Same as yesterday's", 5, 30, 40, 0], "cheese": ["Grilled cheese", 7, 40, 0, 0], "pancakes": ["Pancakes, a stack", 9, 55, 90, 0], "burger": ["Burger and fries", 11, 70, 60, 0],
	"loaf": ["Meatloaf. Nobody asks", 12, 80, 60, 0], "eggs": ["Eggs and hash", 12, 100, 0, 0], "blue": ["The Blue Plate: all of it, and coffee", 18, 100, 180, 0],
	"ginger": ["Ginger ale", 3, 5, 60, 0], "beer": ["Beer", 4, 8, 0, 25], "whiskey": ["Whiskey", 7, 15, 0, 40], "boiler": ["Beer and a whiskey in it", 10, 15, 0, 75],
	"nuts": ["Peanuts. Other hands were in there", 2, 8, 0, 0], "egg": ["Pickled egg, vintage", 2, 12, 0, 0], "chili": ["Chili from the back", 8, 60, 0, 0],
	"dog": ["Hot dog, everything on it", 3, 25, 0, 0], "pretzel": ["Pretzel, big as a wheel", 2, 15, 30, 0], "knish": ["Knish", 3, 25, 0, 0], "cup": ["Paper cup of soup", 4, 30, 40, 0], "warm": ["Honey nuts, still warm", 3, 12, 40, 0], "plate": ["Hot plate, the works", 10, 100, 60, 0],
}
## Kept in the pocket until it is wanted.
const POCKET := {
	"bandage": ["Bandages", 15, 25, 0, 0], "aid": ["First aid kit", 45, 70, 0, 0], "aspirin": ["Aspirin", 8, 5, 0, 60], "thermos": ["Thermos of coffee", 9, 15, 180, 0],
	"sub": ["Sandwich in foil", 10, 45, 0, 0], "slice": ["Pie in a box", 8, 30, 0, 0], "donuts": ["Doughnuts, a bag", 6, 25, 40, 0], "flask": ["Hip flask, filled", 20, 15, 0, 90],
	"chips": ["Potato chips", 2, 8, 0, 0], "candy": ["Candy bar", 2, 5, 60, 0], "soda": ["Can of soda", 2, 5, 45, 0], "jerky": ["Beef jerky", 4, 15, 30, 0], "gum": ["Chewing gum", 1, 0, 30, 0],
}
## Bought once, works from then on.
const KIT := {
	"shoes": ["Running shoes", 90, "Sprinting tires you a fifth less"], "boots": ["Steel-toe boots", 110, "Kicks and knees land a quarter harder"], "gloves": ["Work gloves", 40, "Bare fists hit a bit harder"],
	"belt": ["Back belt", 70, "Run faster with somebody on your shoulder"], "scarf": ["Wool scarf", 45, "Witnesses remember you worse"], "padding": ["Padded lining", 120, "Everything hurts a tenth less"],
	"pouch": ["Belt pouch", 55, "Ten things in your pockets, not six"],
	"torch": ["Flashlight", 35, "Lights the way on foot"], "picks": ["Lockpicks", 160, "Car locks open in half a second"], "ties": ["Zip ties, a bucket", 60, "Tie people up nearly twice as fast"], "grip": ["Grip tape", 30, "Swinging a weapon tires you less"],
	"vest": ["Ballistic vest", 650, "Everything hurts a fifth less"], "shells": ["Shell belt", 180, "Carry 120 shots, not 60"], "loader": ["Speed loader", 140, "The revolver reloads twice as fast"],
}
## For the tow truck.
const TRUCK := {
	"dice": ["Fuzzy dice", 12, "Hang from the mirror"], "pine": ["Pine tree air freshener", 3, "It can't win, but it tries"], "dog": ["Nodding dog", 18, "On the dash. Agrees with everything"],
	"sticker": ["Bumper sticker", 5, "HOW'S MY TOWING?"], "horn": ["Air horn", 120, "Deep, loud, and heard further off"], "glow": ["Lights underneath, blue", 260, "Nobody will call it subtle"],
	"whip": ["Whip antenna with a flag", 25, "Find your truck in any lot"], "bar": ["Roof spotlights", 220, "Headlights reach half as far again"],
}
## For upstairs.
const HOUSE := {
	"records": ["Record player", 180, "On a cabinet in the lounge"], "plant": ["Rubber plant", 25, "Lounge. Needs no light, or love"], "tank": ["Fish tank", 210, "Bedroom. Three fish, no names"],
	"neon": ["Neon sign, OPEN LATE", 160, "Over by the pool table"], "darts": ["Dartboard", 30, "By the pool table"], "globe": ["Globe on a stand", 95, "Office. Some countries are gone"],
	"clock": ["Grandfather clock", 340, "In the hall. Somebody's grandfather's"], "guitar": ["Guitar, five strings", 60, "In the hall"], "marlin": ["Stuffed marlin", 130, "In the hall. It saw everything"], "pinball": ["Pinball machine", 480, "In the hall. TILT is stuck on"],
}


# ---------------------------------------------------------------- what he has

static func own() -> Dictionary:
	var d := Save.house
	if not d.has("kit"):
		d.kit = []
	if not d.has("pocket"):
		d.pocket = {}
	return d


static func has(id: String) -> bool:
	return id in own().kit


static func count() -> int:
	var n := 0
	for q: String in own().pocket:
		n += int(own().pocket[q])
	return n


static func room() -> int:
	return 10 if has("pouch") else 6


## How much of a blow gets through what he wears.
static func soft() -> float:
	return (0.8 if has("vest") else 1.0) * (0.9 if has("padding") else 1.0)


static func _feel(e: Array) -> void:
	var p := Game.world.player
	p.hp = maxf(p.hp, minf(100.0, p.hp + float(e[2])))
	p.stamina = 1.0
	p.breath = maxf(p.breath, float(e[3]))
	p.numb = maxf(p.numb, float(e[4]))


static func _does(e: Array) -> String:
	var out: Array[String] = []
	if int(e[2]) >= 100:
		out.append("back to full health")
	elif int(e[2]) > 0:
		out.append("+%d health" % e[2])
	if int(e[3]) > 0:
		out.append("run longer for %d s" % e[3])
	if int(e[4]) > 0:
		out.append("feel less for %d s" % e[4])
	return ", ".join(out)


# ---------------------------------------------------------------- rows for a counter

static func eat(ids: Array, back: Callable) -> Array:
	var rows := []
	for id: String in ids:
		var e: Array = NOW[id]
		rows.append(["%s. $%d  (%s)" % [e[0], e[1], _does(e)], (func() -> void:
			Save.earn(-int(e[1]))
			_feel(e)
			Sfx.ui("ui", -10.0, 0.9)
			_again(back)) if Save.cash >= int(e[1]) else null])
	return rows


static func pocket(ids: Array, back: Callable) -> Array:
	var rows := []
	for id: String in ids:
		var e: Array = POCKET[id]
		var n := int(own().pocket.get(id, 0))
		rows.append(["%s. $%d  (%s)%s" % [e[0], e[1], _does(e), ". You have %d" % n if n > 0 else ""], (func() -> void:
			Save.earn(-int(e[1]))
			own().pocket[id] = int(own().pocket.get(id, 0)) + 1
			Save.keep()
			Sfx.ui("ui", -10.0, 1.1)
			_again(back)) if Save.cash >= int(e[1]) and count() < room() else null])
	return rows


static func _once(list: Dictionary, ids: Array, back: Callable, then: Callable) -> Array:
	var rows := []
	for id: String in ids:
		var e: Array = list[id]
		if has(id):
			rows.append(["%s. Yours" % e[0], null])
			continue
		rows.append(["%s. %s. $%s" % [e[0], e[2], Style.money(int(e[1]))], (func() -> void:
			if has(id):
				return
			Save.earn(-int(e[1]), str(e[0]))
			own().kit.append(id)
			Save.keep()
			Sfx.ui("ui", -8.0, 1.2)
			then.call()
			_again(back)) if Save.cash >= int(e[1]) else null])
	return rows


static func kit(ids: Array, back: Callable) -> Array:
	return _once(KIT, ids, back, func() -> void:
		if own().kit[-1] == "torch":
			Game.notice.emit("On foot, %s turns the flashlight on and off" % Controls.label("lights")))


static func truck(back: Callable) -> Array:
	return _once(TRUCK, TRUCK.keys(), back, func() -> void:
		var t: Variant = Game.world.traffic.tow
		if is_instance_valid(t):
			dress(t))


static func house(back: Callable) -> Array:
	return _once(HOUSE, HOUSE.keys(), back, func() -> void:
		if Hideout.me and is_instance_valid(Hideout.me.stuff):
			Hideout.me.stuff.put("extras"))


## The page again, with what is left. It stays where it was: see Menus.
static func _again(back: Callable) -> void:
	if Game.mode == Game.Mode.PAUSE:
		back.call()


static func purse() -> String:
	return "$%s in your pocket" % Style.money(Save.cash)


static func pockets_sub() -> String:
	return "%s. You carry %d of %d. Press %s anywhere to use them" % [purse(), count(), room(), Controls.label("pocket")]


# ---------------------------------------------------------------- the pockets

static func page() -> void:
	var p := Game.world.player
	var rows := []
	for id: String in POCKET:
		var n := int(own().pocket.get(id, 0))
		if n > 0:
			var e: Array = POCKET[id]
			rows.append(["%s, %d  (%s)" % [e[0], n, _does(e)], (func() -> void:
				use(id)
				_again(page))])
	if rows.is_empty():
		rows.append(["Nothing. The diner, the pawnshop and the machine at the Suds-O-Mat sell things to carry", null])
	var worn: Array = own().kit.filter(func(q: String) -> bool: return KIT.has(q)).map(func(q: String) -> String: return str(KIT[q][0]).get_slice(",", 0).to_lower())
	if not worn.is_empty():
		rows.append(["Always on you: %s" % ", ".join(worn), null])
	Hideout.page("Pockets", "%d of %d. %d%% health" % [count(), room(), roundi(p.hp)], rows)


static func use(id: String) -> bool:
	var h: Dictionary = own().pocket
	if int(h.get(id, 0)) <= 0:
		return false
	h[id] = int(h[id]) - 1
	if int(h[id]) == 0:
		h.erase(id)
	_feel(POCKET[id])
	Save.keep()
	Sfx.ui("ui", -10.0, 0.9)
	return true


# ---------------------------------------------------------------- the truck

static func dress(v: Vehicle) -> void:
	var was := v.get_node_or_null("junk")
	if was:
		v.remove_child(was)
		was.queue_free()
	if v.kind != "tow":
		return
	for i in v.head_lights.size():
		v.head_lights[i].spot_range = 51.0 if has("bar") else 34.0
	if not TRUCK.keys().any(has):
		return
	var r := Node3D.new()
	r.name = "junk"
	v.add_child(r)
	var k := Kit.new()
	var m: Array = v.d.mirrors[2]
	var at := Vector3(0, float(m[1]) - 0.03, float(m[2]) + 0.05)
	var black := Mat.surf("plaster", 1.0, Color(0.03, 0.03, 0.03), {"expose": 0.0})
	var steel := Props.steel()
	if has("dice"):
		var fluff := Mat.surf("denim", 0.4, Color(0.95, 0.05, 0.05), {"expose": 0.0, "grime": 0.0, "desat": 1.0})
		var dot := Mat.surf("plaster", 0.6, Color(0.85, 0.85, 0.80), {"expose": 0.0, "grime": 0.0})
		for i in 2:
			var c := at + Vector3(0.045 + i * 0.05, -0.15 - i * 0.05, 0.0)
			k.tube(black, PackedVector3Array([at + Vector3(0.05, 0, 0), c]), 0.002, 5)
			k.rbox(fluff, c - Vector3.ONE * 0.026, Vector3.ONE * 0.052, 0.008)
			for q: Vector2 in ([Vector2(-1, -1), Vector2(1, 1), Vector2.ZERO] if i == 0 else [Vector2(-1, -1), Vector2(1, 1), Vector2(-1, 1), Vector2(1, -1)]):
				k.cbox(dot, c + Vector3(q.x * 0.013, q.y * 0.013, 0.0265), Vector3(0.009, 0.009, 0.002))
	if has("pine"):
		var green := Mat.surf("plaster", 0.6, Color(0.02, 0.22, 0.06), {"expose": 0.0, "grime": 0.0})
		var c := at + Vector3(-0.07, -0.08, 0.0)
		k.tube(black, PackedVector3Array([at + Vector3(-0.05, 0, 0), c]), 0.0015, 5)
		for i in 5:
			k.cbox(green, c + Vector3(0, -0.012 - i * 0.017, 0), Vector3(0.018 + i * 0.012, 0.018, 0.003))
		k.cbox(green, c + Vector3(0, -0.105, 0), Vector3(0.012, 0.022, 0.003))
	if has("sticker"):
		var l := Label3D.new()
		l.text = "HOW'S MY TOWING?"
		l.font = Style.font("Oswald")
		l.font_size = 64
		l.pixel_size = 0.0011
		l.modulate = Color(0.90, 0.85, 0.25)
		l.outline_size = 0
		l.shaded = true
		l.double_sided = false
		l.position = Vector3(0, float(v.d.belt) - 0.10, float(v.d.roof[1]) + 0.36)
		r.add_child(l)
	if has("whip"):
		var a := Vector3(-0.80, float(v.d.belt), float(v.d.deck[0]) + 0.02)
		k.tube(black, PackedVector3Array([a, a + Vector3(0, 0.8, 0.03), a + Vector3(0, 1.55, 0.12)]), 0.005, 6)
		k.cbox(Mat.surf("plaster", 0.6, Color(0.75, 0.24, 0.02), {"expose": 0.0, "grime": 0.0}), a + Vector3(0, 1.46, 0.22), Vector3(0.006, 0.14, 0.22))
	if has("bar"):
		var y := float(v.d.height) + 0.10
		var z := float(v.d.roof[0]) + 0.16
		k.rbox(steel, Vector3(-0.60, y - 0.05, z - 0.015), Vector3(1.20, 0.03, 0.03), 0.01)
		for i in 4:
			var x := -0.48 + i * 0.32
			k.rbox(black, Vector3(x - 0.075, y - 0.03, z - 0.05), Vector3(0.15, 0.13, 0.10), 0.03)
			k.cbox(Mat.emissive(Color(1.0, 0.92, 0.75), 1.6), Vector3(x, y + 0.035, z - 0.052), Vector3(0.115, 0.095, 0.006))
	k.commit(r, "m", false)
	if has("dog"):
		r.add_child(Dog.new(Vector3(0.36, float(v.d.belt) + 0.005, float(v.d.windshield[0]) + 0.42)))
	if has("glow"):
		for z: float in [-1.5, 1.4]: # down at the road, so the cab stays dark
			var l := SpotLight3D.new()
			l.position = Vector3(0, 0.62, z)
			l.rotation.x = -PI * 0.5
			l.light_color = Color(0.10, 0.28, 1.0)
			l.light_energy = 16.0
			l.spot_range = 2.6
			l.spot_angle = 72.0
			l.spot_angle_attenuation = 0.6
			l.shadow_enabled = false
			l.light_volumetric_fog_energy = 0.3
			l.distance_fade_enabled = true
			l.distance_fade_begin = 45.0
			r.add_child(l)


## A small dog on the dashboard whose head never stops.
class Dog extends Node3D:
	var head := Node3D.new()
	var clock := 0.0
	var sway := 0.0
	var was := 0.0
	func _init(at_: Vector3) -> void:
		position = at_
		var fur := Mat.surf("plaster", 0.6, Color(0.34, 0.19, 0.08), {"expose": 0.0, "grime": 0.0})
		var dark := Mat.surf("plaster", 0.6, Color(0.05, 0.03, 0.02), {"expose": 0.0, "grime": 0.0})
		var k := Kit.new()
		k.rbox(fur, Vector3(-0.022, 0.018, -0.045), Vector3(0.044, 0.036, 0.09), 0.012)
		for x: float in [-0.016, 0.016]:
			for z: float in [-0.034, 0.034]:
				k.rbox(fur, Vector3(x - 0.007, 0.0, z - 0.007), Vector3(0.014, 0.026, 0.014), 0.004)
		k.commit(self, "b", false)
		k = Kit.new() # it looks at the driver
		k.rbox(fur, Vector3(-0.02, -0.005, -0.005), Vector3(0.04, 0.036, 0.036), 0.012)
		k.rbox(fur, Vector3(-0.011, -0.002, 0.025), Vector3(0.022, 0.018, 0.022), 0.006)
		k.rbox(dark, Vector3(-0.005, 0.008, 0.044), Vector3(0.010, 0.008, 0.006), 0.002)
		for x: float in [-0.024, 0.018]:
			k.rbox(dark, Vector3(x, 0.0, 0.004), Vector3(0.006, 0.03, 0.016), 0.002)
		for x: float in [-0.010, 0.010]:
			k.cbox(dark, Vector3(x, 0.021, 0.0315), Vector3(0.006, 0.006, 0.003))
		k.commit(head, "h", false)
		head.position = Vector3(0, 0.054, 0.045)
		add_child(head)
	func _process(dt: float) -> void:
		var v := get_parent().get_parent() as Vehicle
		if v == null or not v.is_player:
			return
		clock += dt
		sway = lerpf(sway, clampf(absf(v.speed - was) / maxf(dt, 0.004) * 0.03 + minf(absf(v.speed), 12.0) * 0.010, 0.0, 0.3), minf(1.0, dt * 2.0))
		was = v.speed
		head.rotation = Vector3(sin(clock * 9.0) * (0.04 + sway), sin(clock * 3.1) * 0.10, 0)


# ---------------------------------------------------------------- the flashlight

## In the left hand, more or less: it follows where he looks, a little late.
class Torch extends SpotLight3D:
	var p: Player
	func _init(player: Player) -> void:
		p = player
		top_level = true
		physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		spot_range = 20.0
		spot_angle = 24.0
		spot_angle_attenuation = 1.3
		light_color = Color(1.0, 0.93, 0.80)
		light_energy = 26.0
		light_volumetric_fog_energy = 0.4
		shadow_enabled = false
		visible = false
	func _process(dt: float) -> void:
		if not visible:
			return
		if p.state != Player.State.FOOT:
			visible = false
			return
		var e := p.cam.eye
		var b := Basis.from_euler(Vector3(p.cam.pitch - 0.05, p.cam.yaw, 0))
		global_transform = Transform3D(global_basis.orthonormalized().slerp(b, 1.0 - exp(-dt * 16.0)), e.origin + b * Vector3(-0.18, -0.22, -0.25))
	func flip() -> void:
		visible = not visible
		if visible:
			global_basis = Basis.from_euler(Vector3(p.cam.pitch, p.cam.yaw, 0))
		Sfx.at("lock", p.global_position, -14.0, 1.8, 2.0)
