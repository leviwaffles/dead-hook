class_name Blackout extends Node3D
## The raid switch: one big lever on the office wall, under a cover. Down, and the garage shuts itself: both doors locked, the lights out one room
## after another, the floodlights on, the shelf open, the bridges in, Danny off his work. Up again, and every door and light is as it was.
## What hasn't been bought isn't there, so it is left out. What it did is part of the saved house, so every PC in the network sees the same.
const AT := Vector3(5.35, 9.875, 1.40)                 # u, v and height: on the wall behind the desk, beside the door
const DARK_TIME := 16.0                                # seconds longer that officers need for the rooms
const LOCK_TIME := 9.0                                 # and for the door
const PACE := 1.9
const OPEN_SHELF := 25.0
const EXITS := [[25.15, 2.50, -3.60, 0.0], [17.0, 6.95, -3.55, 0.0], [1.4, 6.95, 14.0, 0.5], [15.6, 6.9, 15.4, 0.5]]
const PARTS := [["floods", "floodlights"], ["tunnel", "the shelf"], ["bridges", "the bridges"]]
static var me: Blackout
var h: Hideout
var lever := Node3D.new()
var cover := Node3D.new()
var lift := 0.0                                        # how long the cover stays up yet
var was := false
var t := 99.0                                          # since the switch moved
var out: Array = []                                    # {l: a light or null, m: a mesh, on: surfaces, at: when it goes}
var found := 0.0
var gap := 0.0                                         # the lever is heavy: nobody pulls it twice in a second
var shelf := 0.0
var exits: Array[OmniLight3D] = []
var torches := {}                                      # officer -> his light


static func built() -> bool:
	return is_instance_valid(me)


static func book() -> Dictionary:
	var d := Hideout.data()
	if not d.has("blackout"):
		d["blackout"] = {"on": false, "was": {}}
	return d["blackout"]


static func is_on() -> bool:
	return built() and bool(book().on)


## What it would do more, if it were there.
static func missing() -> String:
	var l: Array = []
	for q: Array in PARTS:
		if Hideout.fixed(q[0]) == 0:
			l.append(q[1])
	return "" if l.is_empty() else ", ".join(l.slice(0, -1)) + (" and " if l.size() > 1 else "") + str(l[-1])


func _init(house: Hideout) -> void:
	h = house
	me = self


func _exit_tree() -> void:
	_light_all()
	if me == self:
		me = null


# ---------------------------------------------------------------- what hangs there

func _ready() -> void:
	var at := Warehouse.at(AT.x, AT.y, Warehouse.HIGH + AT.z)
	var n := Node3D.new()
	add_child(n)
	n.global_position = at
	n.rotation.y = PI # looks into the room
	var gray := Furnish.iron(Color(0.17, 0.19, 0.18))
	var dark := Furnish.iron(Color(0.05, 0.05, 0.055))
	var copper := Props.steel(Color(0.62, 0.34, 0.16))
	var k := Kit.new()
	k.rbox(gray, Vector3(-0.23, -0.34, 0.0), Vector3(0.46, 0.68, 0.07), 0.014)
	for q: Vector2 in [Vector2(-0.20, -0.31), Vector2(0.18, -0.31), Vector2(-0.20, 0.29), Vector2(0.18, 0.29)]:
		k.cbox(dark, Vector3(q.x + 0.01, q.y + 0.01, 0.075), Vector3(0.025, 0.025, 0.012))
	for x: float in [-0.10, 0.08]: # the jaws the blades go into, above and below
		for y: float in [0.17, -0.20]:
			k.box(copper, Vector3(x, y, 0.07), Vector3(0.022, 0.06, 0.055))
		k.box(dark, Vector3(x - 0.012, -0.03, 0.07), Vector3(0.046, 0.05, 0.03))
	k.tube(dark, PackedVector3Array([Vector3(-0.12, 0.34, 0.03), Vector3(-0.12, 1.9, 0.03)]), 0.022, 8)
	k.tube(dark, PackedVector3Array([Vector3(0.12, 0.34, 0.03), Vector3(0.12, 1.9, 0.03)]), 0.022, 8)
	k.rbox(Mat.surf("paintedMetal", 1.0, Color(0.62, 0.50, 0.08), {"grime": 0.4}), Vector3(-0.17, -0.46, 0.0), Vector3(0.34, 0.09, 0.012), 0.004)
	k.commit(n, "box", false, 30.0)
	var l := Label3D.new()
	l.text = "EVERYTHING"
	l.font = Style.font("BarlowCondBold")
	l.font_size = 64
	l.pixel_size = 0.00095
	l.modulate = Color(0.03, 0.03, 0.03)
	l.outline_size = 0
	l.shaded = true
	l.position = Vector3(0, -0.416, 0.014)
	l.visibility_range_end = 14.0
	n.add_child(l)
	n.add_child(lever)
	lever.position = Vector3(0, 0, 0.085)
	k = Kit.new()
	for x: float in [-0.089, 0.091]:
		k.box(copper, Vector3(x - 0.006, 0.0, -0.012), Vector3(0.012, 0.21, 0.024))
	k.box(dark, Vector3(-0.10, 0.17, -0.014), Vector3(0.20, 0.03, 0.028))
	k.tube(dark, PackedVector3Array([Vector3(0, 0.18, 0), Vector3(0, 0.23, 0.05), Vector3(0, 0.24, 0.13)]), 0.014, 8)
	k.tube(Mat.surf("paintedMetal", 2.0, Color(0.55, 0.05, 0.03)), PackedVector3Array([Vector3(-0.09, 0.24, 0.13), Vector3(0.09, 0.24, 0.13)]), 0.024, 12, Color.WHITE, -1.0, true)
	k.commit(lever, "lever", false, 30.0)
	n.add_child(cover) # a cage on a hinge at the top
	cover.position = Vector3(0, 0.35, 0.03)
	k = Kit.new()
	for x: float in [-0.21, -0.105, 0.0, 0.105, 0.21]:
		k.tube(gray, PackedVector3Array([Vector3(x, 0, 0), Vector3(x, 0.0, 0.29), Vector3(x, -0.68, 0.29), Vector3(x, -0.68, 0.04)]), 0.007, 6)
	for q: Vector2 in [Vector2(0.0, 0.29), Vector2(-0.22, 0.29), Vector2(-0.45, 0.29), Vector2(-0.68, 0.29), Vector2(0, 0.14)]:
		k.tube(gray, PackedVector3Array([Vector3(-0.21, q.x, q.y), Vector3(0.21, q.x, q.y)]), 0.007, 6)
	k.commit(cover, "cover", false, 30.0)
	_exits()
	was = is_on()
	lever.rotation.x = PI * 0.86 if was else 0.0
	if was:
		t = 90.0


## Small green ones over the ways out, which burn when nothing else does.
func _exits() -> void:
	for q: Array in EXITS:
		var n := Node3D.new()
		add_child(n)
		n.global_position = Vector3(q[0], q[1], q[2])
		n.rotation.y = PI * float(q[3])
		var k := Kit.new()
		k.rbox(Furnish.iron(Color(0.10, 0.11, 0.10)), Vector3(-0.19, -0.09, 0.0), Vector3(0.38, 0.18, 0.06), 0.008)
		k.box(Mat.emissive(Color(0.10, 0.62, 0.30), 1.5), Vector3(-0.17, -0.07, 0.06), Vector3(0.34, 0.14, 0.003))
		k.commit(n, "exit", false, 40.0)
		var l := Label3D.new()
		l.text = "EXIT"
		l.font = Style.font("BarlowCondBold")
		l.font_size = 64
		l.pixel_size = 0.0019
		l.modulate = Color(0.92, 1.0, 0.94)
		l.outline_size = 0
		l.position = Vector3(0, 0, 0.066)
		l.visibility_range_end = 30.0
		n.add_child(l)
		var o := OmniLight3D.new()
		o.light_color = Color(0.36, 1.0, 0.56)
		o.light_energy = 0.0
		o.omni_range = 7.5
		o.distance_fade_enabled = true
		o.distance_fade_begin = 40.0
		o.distance_fade_length = 10.0
		n.add_child(o)
		o.position = Vector3(0, -0.15, 0.35)
		exits.append(o)


# ---------------------------------------------------------------- the hand on it

func run(p: Player) -> bool:
	if not Warehouse.upstairs(p.global_position) or p.haul.who or p.haul.thing:
		return false
	var to := Warehouse.at(AT.x, AT.y, Warehouse.HIGH) - p.global_position
	to.y = 0.0
	if to.length() > 1.35 or to.normalized().dot(p.forward()) < 0.62:
		return false
	p.prompt_action = "interact"
	if lift <= 0.0:
		p.prompt = "Lift the cover"
		if Input.is_action_just_pressed("interact"):
			lift = 5.0
			Sfx.at("clank", cover.global_position, -16.0, 1.5, 3.0)
		return true
	lift = maxf(lift, 1.2)
	p.prompt = "Push it up: everything as it was" if is_on() else "Pull it down"
	if Input.is_action_just_pressed("interact") and gap <= 0.0:
		pull(not is_on())
		p.cam.kick(Vector3(0.02, 0.0, 0.0))
	return true


## One of them decides. Asked for twice at once, it still moves only once.
static func pull(on: bool) -> void:
	if not built() or Homes.ask("blackout", [on]) or bool(book().on) == on or me.gap > 0.0:
		return
	me.gap = 1.0
	var d := Hideout.data()
	var b := book()
	if on:
		b.was = {"barred": bool(d.get("barred", false)), "propped": bool(d.get("propped", false))}
		if Floods.built():
			b.was.floods = bool(Floods.book().on)
		if Bridges.built():
			b.was.steel = bool(Bridges.book().steel)
			b.was.planks = bool(Bridges.book().planks)
		d.barred = true
		d.propped = false
		Floods.turn(true) if Floods.built() else null
	else:
		var w: Dictionary = b.was
		d.barred = bool(w.get("barred", false))
		d.propped = bool(w.get("propped", false))
		if Floods.built() and w.has("floods"):
			Floods.turn(bool(w.floods))
	b.on = on
	Save.keep()
	Game.world.city.garage_door.pull(Garage.lever())
	var no := missing()
	var note := ("Everything is dark and locked%s" % (". Not bought yet: %s" % no if no != "" else "")) if on else "Everything is as it was"
	Game.notice.emit(note)
	Homes.tell(note)
	if on and Helper.hired() and is_instance_valid(Helper.me.man) and Helper.me.man.state == Npc.S.WAIT:
		var hand := Helper.me
		me.get_tree().create_timer(3.4).timeout.connect(func() -> void:
			if is_instance_valid(hand) and is_instance_valid(hand.man) and is_on() and hand.h.guests.raid <= 0.0:
				RoofTalk.danny(hand.man, "switch"))


## The bridges only move while nobody stands on them, so this is tried until they have.
func _bridges() -> void:
	if not Bridges.built() or not Homes.keeper():
		return
	var b := book()
	for what: String in ["steel", "planks"]:
		if b.on:
			Bridges.me.set_out(what, false)
		elif (b.was as Dictionary).has(what):
			if Bridges.me.set_out(what, bool(b.was[what])):
				b.was.erase(what)


# ---------------------------------------------------------------- the lights

## Every lamp of the garage and the floor above it, nearest to the switch first. Not the screens, not what somebody carries, not the exit lamps.
func _find() -> void:
	var from := Warehouse.at(AT.x, AT.y, Warehouse.HIGH)
	var have := {}
	for q: Dictionary in out:
		if is_instance_valid(q.n):
			have[q.n] = true
	out = out.filter(func(q: Dictionary) -> bool: return is_instance_valid(q.n))
	_look_in(h.w, from, have)
	var city := Game.world.city # the hall below is built into the city itself, so only its own tubes are looked for there
	var tubes := [Mat.emissive(Color(0.86, 0.95, 1.0), 8.0), Mat.emissive(Color(1.0, 0.84, 0.60), 7.0)]
	for n in city.static_root.get_children():
		if n is Light3D:
			_look_in(n, from, have)
		elif n is MeshInstance3D and n.mesh and not have.has(n):
			var list: Array = range(n.mesh.get_surface_count()).filter(func(i: int) -> bool: return n.get_active_material(i) in tubes)
			if not list.is_empty():
				out.append({"n": n, "on": list, "at": 2.6, "off": false})
	for d: WalkDoor in WalkDoor.all:
		if is_instance_valid(d.lamp) and not have.has(d.lamp) and Warehouse.inside(d.lamp.global_position):
			out.append({"n": d.lamp, "at": 2.0, "off": false})


func _look_in(n: Node, from: Vector3, have: Dictionary) -> void:
	if n is Vehicle or n is CharacterBody3D or n == self or n is Floods or n is Hangout or n is Antenna or n is Lookout or n is Bridges or n is Tunnel or n is RoofSet or str(n.name).begins_with("computer") or n.has_meta("screen"):
		return
	if not have.has(n):
		if n is Light3D and not n is DirectionalLight3D:
			var q: Vector3 = n.global_position
			if q.y < Warehouse.ROOF and (Warehouse.inside(q) or Garage.inside(q)) and n.light_energy >= 0.5:
				out.append({"n": n, "at": q.distance_to(from) * 0.10 + (0.8 if q.y < 4.0 else 0.0), "off": false})
		elif n is MeshInstance3D and n.mesh:
			var list: Array = []
			for i in n.mesh.get_surface_count():
				var m: Material = n.get_active_material(i)
				if m is StandardMaterial3D and m.emission_enabled and m.emission_energy_multiplier >= 0.9 and m.emission.g > m.emission.r * 0.4: # the small red ones stay
					list.append(i)
			var box: AABB = n.global_transform * n.mesh.get_aabb()
			if not list.is_empty() and box.position.y < Warehouse.ROOF - 0.3 and box.get_center().z > -4.4:
				out.append({"n": n, "on": list, "at": 1.4 if box.get_center().y > 4.0 else 2.6, "off": false})
	for c in n.get_children():
		_look_in(c, from, have)


static var glass: StandardMaterial3D
func _set_one(q: Dictionary, off: bool) -> void:
	q.off = off
	if not is_instance_valid(q.n):
		return
	if q.n is Light3D:
		q.n.visible = not off
		return
	if glass == null:
		glass = StandardMaterial3D.new()
		glass.albedo_color = Color(0.20, 0.19, 0.17)
		glass.roughness = 0.35
	if off:
		q.old = (q.on as Array).map(func(i: int) -> Material: return q.n.get_surface_override_material(i))
	for j in (q.on as Array).size():
		q.n.set_surface_override_material(q.on[j], glass if off else (q.old[j] if q.has("old") else null))


## How many lamps are out because of it.
func gone() -> int:
	return out.filter(func(q: Dictionary) -> bool: return bool(q.off)).size()


func _light_all() -> void:
	for q: Dictionary in out:
		if q.off:
			_set_one(q, false)
	out.clear()


func _process(dt: float) -> void:
	t += dt
	gap = maxf(0.0, gap - dt)
	lift = maxf(0.0, lift - dt)
	cover.rotation.x = lerp_angle(cover.rotation.x, -2.0 if lift > 0.0 else 0.0, 1.0 - exp(-dt * 9.0))
	var on := is_on()
	if on != was:
		was = on
		t = 0.0
		lift = maxf(lift, 1.6)
		shelf = OPEN_SHELF if on else 0.0
		Sfx.at("breaker", lever.global_position, 2.0, 1.0 if on else 1.12, 14.0)
		Sfx.at("breaker", Vector3(20.0, 2.0, 6.0), -8.0, 0.7, 14.0, 0.25)
		if on:
			for i in 6: # one room after another
				Sfx.at("clank", Warehouse.at(8.0 + i * 3.6, 12.0, 6.0 if i < 4 else 2.0), -12.0 - i, 0.55 - 0.03 * i, 7.0, 0.35 + i * 0.42)
		_find()
	lever.rotation.x = lerp_angle(lever.rotation.x, PI * 0.86 if on else 0.0, 1.0 - exp(-dt * 16.0))
	var some := false
	for q: Dictionary in out:
		if bool(q.off) != on and t > float(q.at):
			_set_one(q, on)
			some = true
	if not on and t > 6.0 and not out.is_empty():
		_light_all()
	for o in exits:
		o.light_energy = move_toward(o.light_energy, 0.9 if on and t > 1.5 else 0.0, dt * 0.8)


func _physics_process(dt: float) -> void:
	if not is_instance_valid(Game.world):
		return
	found -= dt
	if found <= 0.0:
		found = 1.5
		_bridges()
		if is_on() and t > 5.0:
			_find() # something new may hang there since
	if shelf > 0.0:
		shelf -= dt
		if Tunnel.built():
			if _somebody_sees():
				shelf = 0.0
			elif t > 1.0:
				if not Tunnel.me.open:
					Tunnel.me.swing()
				Tunnel.me.stay = maxf(Tunnel.me.stay, 0.6)
	_officers()


func _somebody_sees() -> bool:
	return h.guests.squad.any(func(n: Variant) -> bool: return is_instance_valid(n) and n.state != Npc.S.DOWN and Garage.inside(n.global_position))


# ---------------------------------------------------------------- who has to find his way in the dark

static func dark() -> bool:
	return is_on() and me.t > 1.0


static func in_dark(p: Vector3) -> bool:
	return dark() and p.y < Warehouse.ROOF - 0.5 and (Warehouse.inside(p) or Garage.inside(p))


## Those inside carry a flashlight, and walk as people do who can't see their feet.
func _officers() -> void:
	for n: Variant in torches.keys():
		if not is_instance_valid(n) or not in_dark(n.global_position) or n.state == Npc.S.DOWN:
			if is_instance_valid(torches[n]):
				torches[n].queue_free()
			if is_instance_valid(n):
				n.human.free_arm("L")
			torches.erase(n)
	if not is_on():
		return
	for n: Variant in Game.world.crowd.npcs:
		if not is_instance_valid(n) or n.role != "cop" or n.tied or n.guest or n.state == Npc.S.DOWN or not in_dark(n.global_position):
			continue
		if not torches.has(n):
			var l := SpotLight3D.new()
			l.light_color = Color(1.0, 0.95, 0.85)
			l.light_energy = 16.0
			l.spot_range = 15.0
			l.spot_angle = 22.0
			l.light_volumetric_fog_energy = 0.22
			l.shadow_enabled = false
			n.add_child(l)
			l.position = Vector3(-0.18, 1.42, -0.42)
			torches[n] = l
		var s: float = Time.get_ticks_msec() * 0.001 + n.get_instance_id() % 7
		(torches[n] as SpotLight3D).rotation = Vector3(-0.16 + 0.10 * sin(s * 1.1), 0.55 * sin(s * 0.9), 0)
		if n.state == Npc.S.WAIT:
			n.human.arm("L", Vector3(-0.16, 1.36, -0.40), 1.0, {"fist": 0.9})
