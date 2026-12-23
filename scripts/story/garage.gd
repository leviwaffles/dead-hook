class_name Garage extends Node
## Kessler's garage in the tow yard: stolen cars worth keeping stand here, and cash turns into a better tow truck. All of it is saved.
const DOOR := Vector3(21.0, 0.0, -4.1)
const SPACES := 8
const UPGRADES := {
	"engine": {"name": "Engine", "what": "more pull and a higher top speed", "cost": [900, 2000, 4000]},
	"winch": {"name": "Winch", "what": "hooks up faster and takes heavier cars", "cost": [600, 1400, 2800]},
	"armor": {"name": "Armor", "what": "takes less damage", "cost": [800, 1800, 3600]},
	"ram": {"name": "Ram bar", "what": "throws other cars aside", "cost": [700, 1600, 3200]},
}


func _ready() -> void:
	for e: Dictionary in Save.garage: # whatever was out last time is back inside
		e.out = false


static func level(what: String) -> int:
	return clampi(int(Save.truck.get(what, 0)), 0, 3)


## What the next step costs, or 0 when there is none.
static func cost(what: String) -> int:
	return UPGRADES[what].cost[level(what)] if level(what) < 3 else 0


## Gives the tow truck what has been paid for.
static func fit(v: Vehicle) -> void:
	var s := CarSpecs.of(v.kind).duplicate()
	var e := level("engine")
	s.push *= 1.0 + 0.17 * e
	s.top += 4.0 * e
	s.grip += 0.04 * e
	s.hurt *= [1.0, 0.70, 0.48, 0.30][level("armor")]
	s.ram += [0.0, 0.5, 1.0, 1.7][level("ram")]
	v.spec = s
	var old := v.get_node_or_null("fitted")
	if old:
		old.free()
	var n := Node3D.new()
	n.name = "fitted"
	v.add_child(n)
	var k := Kit.new()
	_armor(k, v.d, level("armor"))
	_ram_bar(k, v.d, level("ram"))
	if level("armor") + level("ram") > 0:
		k.commit(n, "plates")


static func _armor(k: Kit, d: Dictionary, n: int) -> void:
	if n == 0:
		return
	var st := Mat.surf("paintedMetal", 1.1, Color(0.24, 0.25, 0.26), {"desat": 0.9, "grime": 0.8, "metal": 0.5})
	var hw: float = d.half_width
	for s: float in [-1.0, 1.0]: # skirts between the wheels, then plates on the doors, then bars across the side windows
		k.rbox(st, Vector3(s * (hw + 0.03) - 0.02, d.rock - 0.20, -1.62), Vector3(0.04, 0.30, 1.9), 0.012)
		if n > 1:
			k.rbox(st, Vector3(s * (hw + 0.025) - 0.018, d.rock + 0.12, -1.50), Vector3(0.036, 0.30, 1.05), 0.012)
			for z: float in [-1.44, -1.0, -0.56]:
				for y: float in [d.rock + 0.17, d.rock + 0.37]:
					k.rbox(st, Vector3(s * (hw + 0.05) - 0.012, y, z), Vector3(0.024, 0.026, 0.026), 0.006)
		if n > 2:
			for i in 3:
				k.tube(st, PackedVector3Array([Vector3(s * (hw + 0.02), 1.56 + i * 0.16, -1.42 + i * 0.09), Vector3(s * (hw + 0.02), 1.56 + i * 0.16, -0.46)]), 0.013, 6)
			k.tube(st, PackedVector3Array([Vector3(s * (hw + 0.02), 1.50, -0.46), Vector3(s * (hw + 0.02), 1.94, -0.46)]), 0.015, 6)


static func _ram_bar(k: Kit, d: Dictionary, n: int) -> void:
	if n == 0:
		return
	var st := Mat.surf("rust", 1.3, Color(0.30, 0.27, 0.25), {"metal": 0.5})
	var yl := Mat.surf("paintedMetal", 1.1, Color(0.62, 0.42, 0.05), {"desat": 0.9, "grime": 0.9})
	var hw: float = d.half_width
	var z: float = -d.length * 0.5 - 0.20
	k.rbox(st, Vector3(-hw - 0.04, 0.50, z - 0.10), Vector3(hw * 2.0 + 0.08, 0.26, 0.14), 0.02) # a length of steel channel on two arms
	for s: float in [-0.55, 0.55]:
		k.rbox(st, Vector3(s - 0.07, 0.52, z), Vector3(0.14, 0.20, 0.42), 0.015)
	if n > 1:
		k.rbox(st, Vector3(-hw + 0.05, 0.80, z - 0.07), Vector3(hw * 2.0 - 0.10, 0.12, 0.10), 0.02)
		for s: float in [-0.80, -0.27, 0.27, 0.80]:
			k.rbox(st, Vector3(s - 0.05, 0.36, z - 0.16), Vector3(0.10, 0.62, 0.07), 0.015)
	if n > 2: # a wedge out of plate, striped at the edge
		for s: float in [-1.0, 1.0]:
			var a := Vector3(0, 0.26, z - 0.62)
			var b := Vector3(s * (hw + 0.10), 0.26, z - 0.12)
			var up := Vector3(0, 0.44, 0.10)
			for face: float in [0.0, 0.03]:
				var o := Vector3(0, 0, face)
				if (s > 0.0) == (face == 0.0):
					k.quad(st, b + o, a + o, a + up + o, b + up + o)
				else:
					k.quad(st, a + o, b + o, b + up + o, a + up + o)
			k.tube(yl, PackedVector3Array([a + up, b + up]), 0.022, 6)
			k.tube(st, PackedVector3Array([b + up * 0.6, Vector3(s * 0.55, 0.6, z + 0.1)]), 0.03, 6)


## True when it has set the prompt.
func run() -> bool:
	var p := Game.world.player
	var at := p.where()
	if Vector2(at.x - DOOR.x, at.z - DOOR.z).length() > (7.5 if p.car else 3.0) or p.haul.who:
		return false
	if p.prompt != "" and p.prompt_action == "shove":
		return false
	if p.car and (absf(p.car.speed) > 1.5 or (p.car.hitch and p.car.hitch.load)):
		return false
	if Game.wanted > 0:
		p.prompt = "Not with the police behind you"
		p.prompt_action = ""
		return true
	p.prompt = "Open the garage"
	p.prompt_action = "shove"
	if Input.is_action_just_pressed("shove"):
		Game.garage_opened.emit()
	return true


func _physics_process(_dt: float) -> void:
	for v: Variant in out_now():
		if v.hp <= 0.0:
			var e: Dictionary = v.get_meta("slot")
			Save.garage.erase(e)
			Save.keep()
			v.remove_meta("slot")
			v.keep = false
			Game.notice.emit("The %s is wrecked. That space in the garage is free" % v.spec.name)


func out_now() -> Array:
	return Game.world.traffic.cars.filter(func(v: Variant) -> bool: return is_instance_valid(v) and v.has_meta("slot"))


## Whether the car the player sits in can be put away: "" when it can, otherwise why not.
func refuses(v: Vehicle) -> String:
	if v == null or v == Game.world.traffic.tow:
		return "Drive a car in to keep it"
	if v.has_meta("mine"):
		return "Your pickup has its own spot at the kerb"
	if v.d.length > 6.4 or v.mass > 4000.0:
		return "That won't fit through the door"
	if v.hp <= 0.0:
		return "Nobody can save that one"
	if not v.has_meta("slot") and Save.garage.size() >= SPACES:
		return "All %d spaces are taken" % SPACES
	return ""


func put_away(v: Vehicle) -> void:
	var e: Dictionary = v.get_meta("slot") if v.has_meta("slot") else {}
	var fresh := e.is_empty()
	e.kind = v.kind
	e.color = v.color
	e.opts = v.opts.duplicate()
	e.opts.age = v.visual.body.get_instance_shader_parameter("age")
	e.hp = v.hp
	e.out = false
	if fresh:
		Save.garage.append(e)
	Save.keep()
	Game.world.player._exit_car()
	Game.world.player.place(DOOR + Vector3(0, 0.1, -2.0), PI)
	Game.world.traffic.remove(v)
	Sfx.at("door_close", DOOR, -2.0, 0.6)


func take_out(e: Dictionary) -> Vehicle:
	var tr := Game.world.traffic
	var spot := DOOR + Vector3(0, 0.06, -5.6)
	for o: Vehicle in tr.cars:
		if is_instance_valid(o) and o.global_position.distance_to(spot) < 5.0:
			if o != Game.world.player.car and not o.hitched and not o.has_meta("slot"):
				o.wake()
				o.global_position += Vector3(-6.0, 0.05, -3.0)
				o.reset_physics_interpolation()
	var v := tr.spawn(e.kind, Transform3D(Basis.IDENTITY, spot), e.color, e.opts)
	v.hp = e.hp
	v.locked = false
	v.has_alarm = false
	v.stolen = true
	v.keep = true
	v.set_meta("slot", e)
	e.out = true
	Sfx.at("door_open", DOOR, -2.0, 0.6)
	return v


## Sold or handed over: it isn't yours any more.
static func gone(v: Vehicle) -> void:
	if v.has_meta("slot"):
		Save.garage.erase(v.get_meta("slot"))
		v.remove_meta("slot")
		Save.keep()


func upgrade(what: String) -> bool:
	var c := cost(what)
	if c == 0 or Save.cash < c:
		return false
	Save.truck[what] = level(what) + 1
	Save.earn(-c)
	fit(Game.world.traffic.tow)
	Sfx.at("winch", DOOR, -4.0, 1.4)
	return true
