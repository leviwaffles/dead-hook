class_name RoofSet extends Furnish
## What stands on the roof, built with the same pieces as what stands inside. (u, v) as everywhere in the building.
func open(name_: String) -> void:
	_open(name_, true)
	y = Warehouse.ROOF


func done() -> void:
	_shut()


static func at(u: float, v: float, h := 0.0) -> Vector3:
	return Warehouse.at(u, v, Warehouse.ROOF + h)


static func up_here(p: Vector3) -> bool:
	return absf(p.y - Warehouse.ROOF) < 0.9 and p.x > 2.0 and p.x < 40.4 and p.z > -4.2 and p.z < 14.3


## Close to something and looking at it: its words, and true when the key was pressed.
static func offer(p: Player, place: Vector3, r: float, words: String, key := "interact") -> bool:
	if not near(p, place, r):
		return false
	p.prompt = words
	p.prompt_action = key
	return Input.is_action_just_pressed(key)


static func near(p: Player, place: Vector3, r: float) -> bool:
	var to := place - p.global_position
	if absf(to.y) > 1.6:
		return false
	to.y = 0.0
	return to.length() < r and (to.length() < 0.5 or to.normalized().dot(p.forward()) > 0.45)


## A lamp that is only a lamp close by.
func small_lamp(u: float, v: float, h: float, c: Color, e: float, far: float) -> OmniLight3D:
	var l := light(u, v, h, c, e, far)
	l.distance_fade_enabled = true
	l.distance_fade_begin = 42.0
	l.distance_fade_length = 14.0
	return l


static func glow(c: Color, e: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.emission_enabled = true
	m.emission = c
	m.emission_energy_multiplier = e
	return m

