class_name Handles extends Node
## Door and trunk handles: the one the player points at lights up, and a click opens or shuts what it belongs to.
## With the crowbar out or somebody to fight in front, a click is a blow as always.
const REACH := 1.75
const MISS := 0.13                         # how far off the handle the aim may be
var p: Player
var hot := {}                              # car, part and place of the handle pointed at, or empty
var glow := MeshInstance3D.new()
var halo := MeshInstance3D.new()
var shine := 0.0


func setup(player: Player) -> void:
	p = player
	for q: Array in [[glow, 0.62, 1.3], [halo, 0.10, 0.5]]:
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.albedo_color = Color(1.0, 0.66, 0.26, q[1])
		m.emission_enabled = true
		m.emission = Color(1.0, 0.58, 0.18)
		m.emission_energy_multiplier = q[2]
		var b := BoxMesh.new()
		b.material = m
		q[0].mesh = b
		q[0].cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		q[0].top_level = true
		q[0].visible = false
		add_child(q[0])


## Where a handle is right now, on its hinge when the part stands open.
static func place(v: Vehicle, e: Dictionary) -> Transform3D:
	var at := Vector3(e.at[0], e.at[1], e.at[2])
	var t := v.global_transform
	var c := v.visual.parts
	if c and c.hinges.has(e.part):
		var h: Node3D = c.hinges[e.part]
		for q: Dictionary in v.d.parts:
			if q.name == e.part:
				return t * h.transform * Transform3D(Basis.IDENTITY, at - Vector3(q.pivot[0], q.pivot[1], q.pivot[2]))
	return t * Transform3D(Basis.IDENTITY, at)


## Finds the handle under the crosshair. True when a click on it was made and used.
func run() -> bool:
	hot = {}
	if not p.can_act() or p.armed or p.action != "" or p.charge > 0.0 or p.blocking or p.combat > 2.0:
		return false
	var cam := p.get_viewport().get_camera_3d()
	if cam == null or Game.world.crowd.nearest_in_front(p.global_position, p.forward(), 1.75, 0.62) != null:
		return false
	var from := cam.global_position
	var dir := -cam.global_basis.z
	var best := MISS
	for v: Vehicle in Game.world.traffic.cars:
		if not is_instance_valid(v) or v.global_position.distance_squared_to(p.global_position) > 64.0 or not Haul.same_floor(v.global_position, p.global_position) or v.hp <= 0.0 or Haul.pace(v) > 0.8:
			continue
		if v.hitched and Haul.gear().busy():
			continue
		var me := v.to_local(from)
		for e: Dictionary in v.d.get("handles", []):
			if e.part != "driver" and (v.driver or v.is_police):
				continue
			var opened: bool = v.visual.parts != null and v.visual.parts.is_open(e.part)
			var flank: bool = e.part == "driver" or str(e.part).begins_with("door")
			if not opened and ((me.x - float(e.at[0])) * signf(e.at[0]) < 0.05 if flank else me.z < float(e.at[2]) + 0.05): # on the far side
				continue
			var t := place(v, e)
			if Vector2(t.origin.x - p.global_position.x, t.origin.z - p.global_position.z).length() > REACH:
				continue
			var along := (t.origin - from).dot(dir)
			if along <= 0.05:
				continue
			var off := (from + dir * along).distance_to(t.origin)
			if off < best * (1.0 if along < 1.6 else 1.35):
				best = off
				hot = {"car": v, "handle": e, "flank": flank, "open": opened}
	if hot.is_empty() or hot.handle.part == "driver" or not Input.is_action_just_pressed("punch"):
		return false
	p.click_used = true
	p.haul.open_part(hot.car, hot.handle.part, not hot.open)
	return true


## A click on the driver's door is the same as the key for getting in.
func on_driver(v: Vehicle) -> bool:
	return not hot.is_empty() and hot.car == v and hot.handle.part == "driver"


## Says what the click does, unless the prompt already does.
func say() -> void:
	if hot.is_empty() or hot.handle.part == "driver" or p.haul.who or p.haul.thing:
		return
	for w: String in ["Open the", "Close the", "Take ", "Pick up"]:
		if p.prompt.begins_with(w):
			return
	p.prompt = "%s the %s" % ["Close" if hot.open else "Open", Haul.NAMES.get(hot.handle.part, "back")]
	p.prompt_action = "punch"


func _process(dt: float) -> void:
	var on: bool = not hot.is_empty() and is_instance_valid(hot.car) and p.state == Player.State.FOOT and Game.mode == Game.Mode.PLAY
	shine = move_toward(shine, 1.0 if on else 0.0, dt / 0.10)
	glow.visible = on
	halo.visible = on
	if not on:
		return
	var tall: bool = str(hot.handle.part).begins_with("back") and not hot.car.d.parts.any(func(q: Dictionary) -> bool: return q.name == hot.handle.part and q.kind == "roll")
	var size := Vector3(0.042, 0.034, 0.158) if hot.flank else Vector3(0.034, 0.158, 0.038) if tall else Vector3(0.158, 0.034, 0.038)
	var t := place(hot.car, hot.handle)
	t.origin += hot.car.get_global_transform_interpolated().origin - hot.car.global_position
	t.basis = t.basis.orthonormalized()
	(glow.mesh as BoxMesh).size = size * lerpf(0.9, 1.0, shine)
	(halo.mesh as BoxMesh).size = size + Vector3.ONE * 0.016 * shine
	glow.global_transform = t
	halo.global_transform = t
