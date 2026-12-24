class_name Rooftops extends Node3D
## Up on the houses: climbing there, getting from one to the next, falling off, lowering people on a rope, who lives up there,
## and how the police follow. What stands on the roofs is made by Roofs; this makes it solid for the block the player is in.
static var me: Rooftops
static var lent := false                   # a night that uses the roofs
const HIGH := 3.2
const LEAP := 8.7                          # a run and a jump clears an alley: 8 m
const SPRING := 4.9
const HURTS := 8.8                         # metres a second at which a landing starts to cost something
const LINES := {
	"smoker": ["Nice night, if you don't look at it.", "I come up here to quit. It isn't going well.", "Door sticks. Most people give up.", "You can see my mother's place from here. So I sit on this side."],
	"pigeons": ["Don't run. They hate running.", "That one's Eleanor. She's been to Jersey.", "Forty-one birds. Forty, and one that's just visiting.", "They always come back. My kids moved to Tampa."],
	"couple_a": ["You said you'd fix the antenna.", "Your brother can sleep on somebody else's roof.", "I'm not shouting. This is how the wind makes it sound.", "Eleven years, and you still can't fold a sheet."],
	"couple_b": ["I said I'd look at it. I looked at it.", "He's between roofs right now.", "They can hear you in Queens.", "Nobody can fold that kind. It's got elastic."],
	"passing": ["Evening. Don't mind us.", "He's not with me either."],
	"sleeper": ["Five more minutes.", "Tell them I left."],
	"police": ["Up there! On the roof!", "Which door goes up? Try all of them.", "Watch the front. We'll take the stairs.", "He has to come down some time."],
	"danny_low": ["I'll be down here. Somebody should stay with the truck.", "I don't do roofs. Send them down, I'll load."],
}

var cell := Vector2i(9999, 9999)
var xf := Transform3D.IDENTITY             # of the block the roofs belong to
var roofs: Array = []
var climbs: Array = []
var soft: Array = []                       # what breaks a fall: [place, how far round it]
var awnings: Array = []
var body: StaticBody3D
var more: Array = []                       # ways that have nothing to do with roofs: over the wall of the docks, up the crane
var climb := {}                            # path, d, long, face, low, high
var ledge := {}                            # pulling himself up: from, over, to, t, long
var leap := Vector3.ZERO
var daze := 0.0
var folk: Array[Npc] = []
var up: Array[Npc] = []                    # everybody who has to stay on the roofs: people, officers, Danny on a night
var at_roof := {}                          # which roof each of them is on
var movers: Array = []                     # somebody on a ladder or over a wall: n, path, d, speed, then
var rope := {}                             # somebody going down on it: n, from, to, y, hook, mesh
var hunted := 0.0
var waves := 0
var lamps: Array[OmniLight3D] = []
var glow: OmniLight3D                       # what comes up from the streets
var tick := 0.0
var asked := -99                           # the last frame there was a ladder to climb
var fade: ColorRect
var said := 0.0
var from_y := 0.0                          # where a fall began


func _init() -> void:
	me = self
	lent = false


func _exit_tree() -> void:
	if me == self:
		me = null


func _ready() -> void:
	process_physics_priority = 3
	glow = OmniLight3D.new()
	glow.light_color = Color(0.86, 0.66, 0.5)
	glow.light_energy = 1.5
	glow.omni_range = 15.0
	glow.omni_attenuation = 0.7
	glow.light_specular = 0.2
	glow.light_volumetric_fog_energy = 0.0
	glow.visible = false
	add_child(glow)
	for i in 3:
		var l := OmniLight3D.new()
		l.light_color = Color(1, 0.72, 0.42)
		l.light_energy = 5.0
		l.omni_range = 9.0
		l.light_volumetric_fog_energy = 0.4
		l.visible = false
		add_child(l)
		lamps.append(l)


static func on() -> bool:
	return me != null and (lent or (Game.world.mission != null and Game.world.mission.roaming()))


## Off the ground for good: on a roof, a fire escape or a ladder.
static func high(p: Player) -> bool:
	return on() and p.state == Player.State.FOOT and p.global_position.y > HIGH and not Warehouse.inside(p.global_position) and not Garage.inside(p.global_position) and not Warehouse.on_roof(p.global_position)


static func busy() -> bool:
	return me != null and (not me.climb.is_empty() or not me.ledge.is_empty() or me.daze > 0.0)


# ---------------------------------------------------------------- the block

func _look_up(p: Vector3) -> void:
	var k := City.cell_of(p)
	if k == cell:
		return
	var city := Game.world.city
	if not City.by_hand(k) and not city.cells.has(k):
		return
	cell = k
	_clear()
	var from: Place = city if City.by_hand(k) else city.makers[city.cells[k].kind]
	xf = Transform3D.IDENTITY if City.by_hand(k) else (city.cells[k].node as Node3D).transform
	var mid := City.cell_pos(k)
	var index := {}
	for i in from.roofs.size():
		var r: Dictionary = from.roofs[i]
		var a := xf * Vector3(r.rect.position.x, 0, r.rect.position.y)
		var e := xf * Vector3(r.rect.end.x, 0, r.rect.end.y)
		var q := Rect2(minf(a.x, e.x), minf(a.z, e.z), absf(a.x - e.x), absf(a.z - e.z))
		if City.by_hand(k) and (absf(q.get_center().y - mid.z) > City.PZ * 0.5 or absf(q.get_center().x - mid.x) > City.PX * 0.5):
			continue
		index[i] = roofs.size()
		roofs.append({"rect": q, "top": r.top, "floors": r.floors, "solid": r.solid, "next": r.next.duplicate(), "folk": r.folk, "kinds": r.kinds,
			"door": {} if r.door.is_empty() else {"at": xf * (r.door.at as Vector3), "out": xf.basis * (r.door.out as Vector3)},
			"lit": r.lit.map(func(s: Vector3) -> Vector3: return xf * s), "skylights": r.skylights.map(func(s: Vector3) -> Vector3: return xf * s)})
	for r: Dictionary in roofs:
		r.next = r.next.filter(func(n: int) -> bool: return index.has(n)).map(func(n: int) -> int: return index[n])
	for c: Dictionary in from.climbs:
		if not index.has(c.high) or (c.low >= 0 and not index.has(c.low)):
			continue
		var path := PackedVector3Array()
		for v in c.path:
			path.append(xf * v)
		climbs.append({"kind": c.kind, "low": index.get(c.low, -1), "high": index[c.high], "path": path, "face": xf.basis * (c.face as Vector3), "long": _length(path)})
	for b in from.bins:
		soft.append([xf * b.origin, 1.5])
	for id: String in from.models:
		if id.begins_with("trashbag"):
			for t: Transform3D in from.models[id]:
				soft.append([xf * t.origin, 0.9])
	for a in from.awnings:
		awnings.append((xf * a).grow(0.1))


func _clear() -> void:
	roofs.clear()
	climbs.clear()
	soft.clear()
	awnings.clear()
	at_roof.clear()
	if body:
		body.queue_free()
		body = null
	for n: Variant in folk + up:
		if is_instance_valid(n) and is_instance_valid(Game.world) and (n.state != Npc.S.DOWN or n.pinned) and not n.has_meta("stay") and not n.held:
			Game.world.crowd.npcs.erase(n)
			n.queue_free()
	folk.clear()
	up.clear()
	movers.clear()


static func _length(path: PackedVector3Array) -> float:
	var l := 0.0
	for i in path.size() - 1:
		l += path[i].distance_to(path[i + 1])
	return l


## Everything up here that can be walked into. Made once somebody goes up, and gone with the block.
func _make_solid() -> void:
	if body:
		return
	body = StaticBody3D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	for r: Dictionary in roofs:
		for s: Array in r.solid:
			var cs := CollisionShape3D.new()
			var b := BoxShape3D.new()
			b.size = s[1]
			cs.shape = b
			cs.transform = Transform3D(xf.basis, xf * (s[0] as Vector3))
			body.add_child(cs)
	add_child(body)
	_people()


## Which roof a place is on, or over. -1 for none.
func roof_at(v: Vector3, slack := 0.05) -> int:
	for i in roofs.size():
		if (roofs[i].rect as Rect2).grow(slack).has_point(Vector2(v.x, v.z)) and v.y > roofs[i].top - 1.0:
			return i
	return -1


# ---------------------------------------------------------------- every step

func _physics_process(dt: float) -> void:
	if not Game.playing():
		return
	var p := Game.world.player
	tick -= dt
	said = maxf(0.0, said - dt)
	if tick <= 0.0:
		tick = 0.25
		if on() and p.state == Player.State.FOOT:
			_look_up(p.global_position)
		var far := body == null or not high(p)
		for i in lamps.size():
			lamps[i].visible = not far
		glow.visible = not far
		if not far:
			_light(p.global_position)
	_move_all(dt)
	if body == null:
		return
	_hold_all(p, dt)
	_lower(dt)
	_talk(p)
	_hunt(p, dt)


func _light(p: Vector3) -> void:
	var near: Array[Vector3] = []
	for r: Dictionary in roofs:
		if (r.rect as Rect2).get_center().distance_to(Vector2(p.x, p.z)) > 40.0:
			continue
		if not r.door.is_empty():
			near.append(r.door.at + Vector3(0.86, 1.95, 0) + r.door.out * 0.2)
		for s: Vector3 in r.lit:
			near.append(s + Vector3.UP * 1.3)
	near.sort_custom(func(a: Vector3, b: Vector3) -> bool: return a.distance_to(p) < b.distance_to(p))
	for i in lamps.size():
		lamps[i].visible = i < near.size()
		if i < near.size():
			lamps[i].global_position = near[i]
	glow.global_position = p + Vector3(0, 3.4, 0)


# ---------------------------------------------------------------- climbing

static func offer_to(p: Player) -> bool:
	return me != null and me.offer(p)


## A way up or down within reach. True when it is what the player would use now.
func offer(p: Player) -> bool:
	if not (on() or Docks.lent) or not p.can_act() or p.action != "" or p.grab.stage != "" or p.haul.thing or not p.grounded or (Wagon.mine and Wagon.mine.held):
		return false
	if not rope.is_empty():
		return false
	var at := p.global_position
	var load: bool = p.haul.who != null
	for c: Dictionary in climbs + more:
		if c.path.is_empty():
			continue
		for top: bool in [false, true]:
			var end: Vector3 = c.path[-1] if top else c.path[0]
			if Vector2(end.x - at.x, end.z - at.z).length() > (1.25 if top else 1.75) or absf(end.y - at.y) > (0.8 if top else 1.5) or p.forward().dot(-c.face if top else c.face) < 0.35:
				continue
			asked = Engine.get_physics_frames()
			p.prompt = c.get("back" if top else "name", "Climb") if c.has("name") else ("Climb down" if top else "Climb the fire escape" if c.kind == "escape" else "Climb the ladder") if not load else ("Carry them down" if top else "Carry them up")
			if load and c.has("name"):
				p.prompt = "Not with somebody on your shoulder"
				p.prompt_action = ""
			elif Input.is_action_just_pressed("interact"):
				start(p, c, top)
			return true
	var i := roof_at(at, -0.02) if high(p) else -1
	if i >= 0:
		var r: Dictionary = roofs[i]
		if load and _edge(p, r):
			return true
		if not r.door.is_empty() and r.door.at.distance_to(at) < 1.2 and p.forward().dot(-r.door.out) > 0.4:
			p.prompt = "Take the stairs down" if not load else "Carry them down the stairs"
			if Input.is_action_just_pressed("interact"):
				_stairs(p, _street_door(r), r.door.out)
			return true
	elif not high(p):
		for r: Dictionary in roofs:
			if not r.has("service"):
				r.service = _service(r)
			if r.service != Vector3.INF and r.service.distance_to(at) < 1.6:
				p.prompt = "Take the service stairs up" if not load else "Carry them up the service stairs"
				if Input.is_action_just_pressed("interact"):
					_make_solid()
					_stairs(p, r.door.at + Vector3(0, 0.05, 0), r.door.out)
				return true
	return false


## The back stairs of a house nobody can climb: the towers.
func _service(r: Dictionary) -> Vector3:
	var i := roofs.find(r)
	if r.door.is_empty() or r.floors < 9 or climbs.any(func(c: Dictionary) -> bool: return c.high == i):
		return Vector3.INF
	return Vector3(r.rect.end.x + 0.7, 0.15, r.rect.position.y + 2.2)


## Where the stairs of a house come out: a clear piece of ground along one of its sides.
func _street_door(r: Dictionary) -> Vector3:
	var q: Rect2 = r.rect
	var c := q.get_center()
	var tries: Array[Vector3] = []
	for f: float in [0.0, 0.3, -0.3]:
		tries.append_array([Vector3(c.x + q.size.x * f, 0.2, q.end.y + 1.1), Vector3(c.x + q.size.x * f, 0.2, q.position.y - 1.1), Vector3(q.end.x + 1.1, 0.2, c.y + q.size.y * f), Vector3(q.position.x - 1.1, 0.2, c.y + q.size.y * f)])
	for t in tries:
		if roofs.any(func(o: Dictionary) -> bool: return (o.rect as Rect2).has_point(Vector2(t.x, t.z))):
			continue
		var s := SphereShape3D.new()
		s.radius = 0.45
		var u := PhysicsShapeQueryParameters3D.new()
		u.shape = s
		u.transform.origin = t + Vector3.UP * 0.85
		u.collision_mask = 1 | 2
		if get_world_3d().direct_space_state.intersect_shape(u, 1).is_empty():
			return t
	return Vector3(c.x, 0.2, q.end.y + 1.1)


func _stairs(p: Player, to: Vector3, out: Vector3) -> void:
	p.locked_input = true
	Sfx.at("door_open", p.global_position, -6.0, 0.8)
	var layer := CanvasLayer.new()
	layer.layer = 40
	fade = ColorRect.new()
	fade.color = Color(0, 0, 0, 0)
	fade.set_anchors_preset(Control.PRESET_FULL_RECT)
	fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(fade)
	add_child(layer)
	var tw := create_tween()
	tw.tween_property(fade, "color:a", 1.0, 0.35)
	tw.tween_interval(0.5 if p.haul.who == null else 1.6)
	tw.tween_callback(func() -> void:
		p.place(to, atan2(-out.x, -out.z))
		p.fall = 0.0
		Sfx.at("door_close", to, -6.0, 0.8))
	tw.tween_property(fade, "color:a", 0.0, 0.4)
	tw.tween_callback(func() -> void:
		p.locked_input = false
		layer.queue_free())


func start(p: Player, c: Dictionary, top: bool) -> void:
	if not c.has("name"):
		_make_solid()
	climb = c.duplicate()
	climb.d = c.long - 0.02 if top else 0.02
	climb.pace = 0.0
	climb.last = p.global_position
	p.velocity = Vector3.ZERO
	p.draw("")
	if not top:
		_danny_stays(p)
	Sfx.at("clank", p.global_position, -14.0, 0.8)


static func along(path: PackedVector3Array, d: float) -> Array: # [place, which way it goes there]
	for i in path.size() - 1:
		var l := path[i].distance_to(path[i + 1])
		if d <= l or i == path.size() - 2:
			return [path[i].lerp(path[i + 1], clampf(d / maxf(l, 0.001), 0.0, 1.0)), (path[i + 1] - path[i]).normalized()]
		d -= l
	return [path[-1], Vector3.UP]


## The player is on a ladder or a fire escape, or pulling himself up, or flat on his face. Nothing else happens meanwhile.
func step(p: Player, dt: float) -> void:
	if daze > 0.0:
		daze -= dt
		p.velocity = Vector3.ZERO
		p.bend = 1.0
		p._ground(dt)
		return
	if not ledge.is_empty():
		_pull_up(p, dt)
		return
	var load: bool = p.haul.who != null
	var want := 1.0 if climb.has("out") else Input.get_axis("back", "fwd") if p.can_act() else 0.0
	var way: Vector3 = along(climb.path, climb.d)[1]
	var steep := absf(way.y) > 0.9
	var fast := Input.is_action_pressed("sprint") and p.stamina > 0.05 and not load
	var top := (2.1 if steep else 2.6) * (1.5 if fast else 1.0) * (0.5 if load else 1.0)
	p.stamina = clampf(p.stamina + dt * (-0.05 if fast and want != 0.0 else 0.06), 0.0, 1.0)
	climb.pace = move_toward(climb.pace, want * top, dt * 9.0)
	climb.d += climb.pace * dt
	climb.steep = steep
	if climb.d >= climb.long or climb.d <= 0.0:
		var end: Vector3 = climb.path[-1] if climb.d > 0.0 else climb.path[0]
		var up_here: bool = climb.d > 0.0
		climb = {}
		p.global_position = end + Vector3.UP * 0.03
		p.velocity = Vector3.ZERO
		_free(p)
		if up_here and end.y > HIGH:
			Hints.tell("roof")
		return
	var now: Array = along(climb.path, climb.d)
	p.global_position = now[0]
	p.velocity = Vector3(now[1].x, 0, now[1].z) * climb.pace if not steep else Vector3.ZERO
	_free(p)
	if p.global_position.distance_to(climb.last) > (0.42 if steep else 0.7):
		climb.last = p.global_position
		Sfx.at("clank" if steep else Sfx.rand("step", 6), p.global_position, -22.0 if steep else -12.0, randf_range(1.3, 1.6) if steep else 1.3, 3.0)
	if Input.is_action_just_pressed("handbrake") and p.can_act() and not load and not climb.has("out"): # lets go
		var off: Vector3 = -climb.face
		climb = {}
		p.knock = off * 2.2
		p.grounded = false
		from_y = p.global_position.y


func _free(p: Player) -> void:
	p.fall = 0.0
	p.aloft = 0.0
	p.grounded = true
	from_y = p.global_position.y


## Hand over hand on the rungs. True when it has the arms.
func hands(p: Player) -> bool:
	if climb.is_empty() and ledge.is_empty():
		return false
	if not climb.is_empty() and not climb.get("steep", false):
		return false
	if p.haul.who:
		return false
	var swing := sin(p.global_position.y * 5.2) * 0.17
	if not ledge.is_empty():
		swing = 0.0
	var seen := p.cam.outside()
	for s: String in ["L", "R"]:
		var o := 1.0 if s == "R" else -1.0
		if seen:
			p.body.arm(s, Vector3(o * 0.20, 1.55 + o * swing, -0.40), 1.0, {"fist": 0.9})
		else:
			p._hand(s, Vector3(o * 0.21, -0.10 + o * swing, -0.42), 1.0, 0.9)
	return true


# ---------------------------------------------------------------- jumping

## Called for every jump. True when it is a long one.
func jumped(p: Player, sprinting: bool) -> bool:
	if not high(p) or not sprinting:
		return false
	leap = p.forward() * LEAP
	p.fall = -SPRING
	return true


## Something to hold on to, or to step over. Called while the player moves by himself.
func feel(p: Player, wish: Vector3) -> void:
	if not on() or p.haul.who or p.global_position.y < HIGH - 0.4 or not high(p) or p.haul.thing or wish.length() < 0.3 or not p.can_act():
		return
	var dir := wish.normalized()
	if not p.grounded and leap != Vector3.ZERO:
		dir = leap.normalized()
	var space := get_world_3d().direct_space_state
	var at := p.global_position
	for far: float in ([0.5, 0.85] if p.grounded else [0.45, 0.8, 1.15]):
		var a := at + dir * far
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(a + Vector3.UP * 2.35, a + Vector3.UP * 0.12, 1, [p.get_rid()]))
		if hit.is_empty() or hit.normal.y < 0.7:
			continue
		var h: float = hit.position.y - at.y
		var beyond := a + dir * 0.62
		var floor_ := space.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(beyond.x, hit.position.y + 0.3, beyond.z), Vector3(beyond.x, hit.position.y - 1.3, beyond.z), 1, [p.get_rid()]))
		if p.grounded: # over a low wall without a thought, but never off the edge
			if h < 0.36 or h > 1.05 or floor_.is_empty():
				return
		elif h < 0.05 or p.fall < -2.6:
			return
		var to: Vector3 = floor_.position if not floor_.is_empty() and floor_.position.y < hit.position.y - 0.15 else hit.position + dir * 0.12
		var room := PhysicsShapeQueryParameters3D.new()
		var s := SphereShape3D.new()
		s.radius = 0.24
		room.shape = s
		room.collision_mask = 1
		room.transform.origin = Vector3(to.x, hit.position.y + 0.95, to.z)
		if not space.intersect_shape(room, 1).is_empty():
			continue
		ledge = {"from": at, "over": Vector3(hit.position.x, hit.position.y + 0.04, hit.position.z) - dir * 0.1, "to": to + Vector3.UP * 0.02, "t": 0.0, "long": 0.24 + h * 0.22, "dir": dir, "hung": not p.grounded and h > 0.6}
		leap = Vector3.ZERO
		if ledge.hung:
			Sfx.at(Sfx.rand("bodyfall", 3), at, -10.0, 1.3, 4.0)
			Sfx.voice("effort", Player.VOICE, at + Vector3.UP * 1.5, -8.0)
			p.cam.shake(0.3)
			p.stamina = maxf(0.0, p.stamina - 0.12)
			ledge.long += 0.35
		return


func _pull_up(p: Player, dt: float) -> void:
	ledge.t += dt
	var f := clampf(ledge.t / ledge.long, 0.0, 1.0)
	var a: Vector3 = ledge.from
	var o: Vector3 = ledge.over
	if f < 0.65:
		var g := smoothstep(0.0, 1.0, f / 0.65)
		p.global_position = Vector3(lerpf(a.x, o.x, g * g), lerpf(a.y, o.y, g), lerpf(a.z, o.z, g * g))
	else:
		p.global_position = o.lerp(ledge.to, smoothstep(0.0, 1.0, (f - 0.65) / 0.35))
	p.velocity = ledge.dir * 2.0
	_free(p)
	if f >= 1.0:
		ledge = {}


## How fast the feet go while in a long jump, and what stops it.
func flying(p: Player) -> Vector3:
	if p.grounded:
		leap = Vector3.ZERO
	return leap


## A fall slowed by a shop's awning.
func slowed(p: Player, fall: float) -> float:
	if fall < 5.0 or not on():
		return fall
	for a: AABB in awnings:
		if a.has_point(p.global_position + Vector3.UP * 0.2):
			Sfx.at("whoosh", p.global_position, 0.0, 0.5, 6.0)
			p.cam.shake(0.5)
			return 3.4
	return fall


## Feet on the ground again, at this many metres a second.
func landed(p: Player, fall: float) -> void:
	leap = Vector3.ZERO
	if not on() or fall < 5.0:
		return
	var at := p.global_position
	var ease := 1.0
	for n in Game.world.crowd.npcs: # right on top of somebody
		if not is_instance_valid(n) or n.state in [Npc.S.DOWN, Npc.S.DRIVE] or not n.visible or Sidekick.is_him(n):
			continue
		var d: Vector3 = n.global_position - at
		if Vector2(d.x, d.z).length() < 1.05 and absf(d.y) < 1.4:
			n.take_hit(300.0, at - p.forward() * 0.4, false, true, false, "heavy")
			ease = 0.3
			Game.notice.emit("Broke somebody's evening, and the fall")
			break
	if ease == 1.0:
		for s: Array in soft:
			if Vector2(s[0].x - at.x, s[0].z - at.z).length() < s[1] and absf(s[0].y - at.y) < 1.6:
				ease = 0.12
				Sfx.at(Sfx.rand("bodyfall", 3), at, 0.0, 0.7, 6.0)
				break
	if p.haul.who:
		p.haul.drop()
	var cost := maxf(0.0, fall - HURTS) * 8.5 * ease
	if cost > 0.0:
		if p.hp > 25.0: # it hurts a lot, but it isn't the end
			cost = minf(cost, p.hp - 6.0)
		p.hurt(cost)
	if fall > 12.0 and ease > 0.5 and p.state == Player.State.FOOT:
		daze = clampf((fall - 9.0) * 0.32, 1.0, 2.6)
		p.velocity = Vector3.ZERO
		p.cam.kick(Vector3(-0.5, 0.2, 0.5))
		p.cam.shake(1.2)
		Sfx.at(Sfx.rand("bodyfall", 3), at, 3.0, 0.6, 8.0)


# ---------------------------------------------------------------- the rope

## With somebody tied on his shoulder, at an edge with nothing under it.
func _edge(p: Player, r: Dictionary) -> bool:
	var n: Npc = p.haul.who
	var q: Rect2 = r.rect
	var at := p.global_position
	var out := Vector3.ZERO
	var gap := 1.0
	for i in 4:
		var d: float = [q.end.y - at.z, at.z - q.position.y, q.end.x - at.x, at.x - q.position.x][i]
		if d < gap and p.forward().dot(Roofs.SIDES[i]) > 0.45:
			gap = d
			out = Roofs.SIDES[i]
	if out == Vector3.ZERO:
		return false
	var over := at + out * (gap + 0.75)
	var hit := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(over.x, r.top + 1.0, over.z), Vector3(over.x, -1.0, over.z), 1 | 2, [p.get_rid()]))
	if hit.is_empty() or r.top - hit.position.y < 3.0:
		return false
	if not n.tied:
		p.prompt = "They aren't tied. They'd let go of the rope"
		p.prompt_action = ""
		return true
	p.prompt = "Lower them on the rope"
	p.prompt_action = "shove"
	if Input.is_action_just_pressed("shove"):
		_let_down(p, n, over, hit.position.y)
	return true


func _let_down(p: Player, n: Npc, over: Vector3, low: float) -> void:
	var hook := Node3D.new()
	hook.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(hook)
	hook.global_position = Vector3(over.x, p.global_position.y + 0.2, over.z)
	p.haul.who = null
	p.haul.heave = -1.0
	n.hold(true)
	n.human.attach(hook)
	var pose := Limp.read(n.human.sk, n.human.parts_in(hook.global_transform))
	n.human.pose.in_frame = Limp.build(n.human.sk, Limp.sided(n.human.sk, Limp.shoulder(Vector3(0, 0.9, 0), 0.0, 0.0)))
	var line := MeshInstance3D.new()
	var m := CylinderMesh.new()
	m.top_radius = 0.014
	m.bottom_radius = 0.014
	m.height = 1.0
	line.mesh = m
	line.material_override = Mat.surf("wood", 0.4, Color(0.62, 0.54, 0.38))
	line.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(line)
	rope = {"n": n, "hook": hook, "line": line, "top": p.global_position.y + 0.95, "low": low, "pose": pose, "by": p.global_position}
	Sfx.at("whoosh", over, -10.0, 0.6)


func _lower(dt: float) -> void:
	if rope.is_empty():
		return
	var n: Variant = rope.n
	var hook: Node3D = rope.hook
	hook.global_position.y -= dt * 2.3
	var y := hook.global_position.y
	var l: MeshInstance3D = rope.line
	l.global_position = Vector3(hook.global_position.x, (rope.top + y + 1.0) * 0.5, hook.global_position.z)
	l.scale.y = maxf(0.05, rope.top - y - 1.0)
	hook.rotation.y = sin(y * 0.7) * 0.5
	if is_instance_valid(n) and y > float(rope.low) + 0.15:
		return
	l.queue_free()
	hook.queue_free()
	var at := hook.global_position
	rope = {}
	if not is_instance_valid(n):
		return
	var haul := Game.world.player.haul
	for v: Vehicle in Game.world.traffic.cars: # straight into the bed of a truck that stands under it
		if is_instance_valid(v) and v.d.has("bed") and absf(v.speed) < 1.0 and v.global_position.distance_to(at) < 6.0:
			var l_ := v.to_local(at)
			var spot := {"node": v, "where": "bed", "parts": []}
			var no := haul._free_place(spot)
			if no >= 0 and absf(l_.x) < v.d.half_width + 0.4 and absf(l_.z) < v.d.length * 0.5 + 0.4:
				haul._lay(n, spot, no)
				Game.notice.emit("Down in the truck bed")
				return
	n.hold(false)
	n.down_age = 0.0
	n.mine = true
	n.human.release(Vector3.ZERO)


# ---------------------------------------------------------------- who is up there

func _spawn(look: Array, role: String, at: Vector3, face: Vector3, keep := false) -> Npc:
	var n := Game.world.crowd.spawn_at(look, role, at)
	n.floor_y = at.y
	n.global_position = at
	n.state = Npc.S.WAIT
	n.timer = 1e9
	n.keep = true # nobody else takes them away
	if keep:
		n.set_meta("stay", true)
	n.facing = atan2(at.x - face.x, at.z - face.z)
	n.rotation.y = n.facing
	n.reset_physics_interpolation()
	up.append(n)
	return n


func _people() -> void:
	if not Game.world.mission.roaming():
		return
	var spots: Array = []
	for r: Dictionary in roofs:
		for f: Dictionary in r.folk:
			spots.append({"kind": f.kind, "at": xf * (f.at as Vector3), "to": xf * (f.to as Vector3)})
	var rng := RandomNumberGenerator.new()
	rng.seed = cell.x * 71 + cell.y * 13 + int(Save.cash) % 7
	var had := {}
	for i in mini(9, spots.size() * 2):
		if folk.size() >= 5:
			break
		var s: Dictionary = spots[rng.randi() % spots.size()]
		if had.has(s.at) or (had.has(s.kind) and s.kind != "smoker"):
			continue
		had[s.at] = true
		had[s.kind] = true
		var look: Array = Crowd.LOOKS[rng.randi() % Crowd.LOOKS.size()].duplicate(true)
		look[1].erase("umbrella")
		var n := _spawn(look, "ped", s.at, s.to)
		n.set_meta("roof", s.kind)
		folk.append(n)
		match s.kind:
			"couple":
				var o: Array = Crowd.LOOKS[3 if i % 2 else 10].duplicate(true)
				o[1].erase("umbrella")
				var m := _spawn(o, "ped", s.at + xf.basis.x * 1.1, s.at)
				n._turn_to(m.global_position, 9.0)
				m.set_meta("roof", "couple_b")
				n.set_meta("roof", "couple_a")
				n.set_meta("with", m)
				folk.append(m)
			"sleeper":
				n.pinned = true
				n.go_limp(1e9)
				n.pinned = true


func _talk(p: Player) -> void:
	if said > 0.0:
		return
	for n: Variant in folk:
		if not is_instance_valid(n) or n.has_meta("talked") or n.dist_to_player() > 5.5 or absf(n.global_position.y - p.global_position.y) > 1.5:
			continue
		var kind := str(n.get_meta("roof"))
		if kind == "couple_b" or (n.state != Npc.S.WAIT and kind != "sleeper"):
			continue
		n.set_meta("talked", true)
		said = 5.0
		if kind == "couple_a":
			var m: Variant = n.get_meta("with")
			var i := randi() % LINES.couple_a.size()
			Game.shout(n, LINES.couple_a[i], 2.6)
			if is_instance_valid(m):
				get_tree().create_timer(3.0, false).timeout.connect(func() -> void:
					if is_instance_valid(m) and m.state == Npc.S.WAIT:
						Game.shout(m, LINES.couple_b[i], 2.6))
		else:
			Game.shout(n, LINES[kind].pick_random(), 2.8)
		return


## Everybody up here stays on the roofs, whatever they do. Over a low wall to the next one, but never off the edge.
func _hold_all(p: Player, _dt: float) -> void:
	up.assign(up.filter(func(n: Variant) -> bool: return is_instance_valid(n)))
	folk.assign(folk.filter(func(n: Variant) -> bool: return is_instance_valid(n)))
	for n: Npc in up.duplicate():
		if n.state == Npc.S.DOWN or n.state == Npc.S.DRIVE or n.held:
			up.erase(n)
			continue
		if movers.any(func(m: Dictionary) -> bool: return m.n == n):
			continue
		var at: Vector3 = n.global_position
		var i: int = at_roof.get(n, -1)
		if i < 0 or i >= roofs.size():
			i = roof_at(at, 0.3)
			if i < 0:
				up.erase(n)
				continue
			at_roof[n] = i
		var q: Rect2 = (roofs[i].rect as Rect2).grow(-0.42)
		if not q.has_point(Vector2(at.x, at.z)):
			for j: int in roofs[i].next:
				if (roofs[j].rect as Rect2).grow(-0.3).has_point(Vector2(at.x, at.z)) and absf(roofs[j].top - roofs[i].top) < 0.1:
					at_roof[n] = j
					q = Rect2()
			if q.has_area():
				at.x = clampf(at.x, q.position.x, q.end.x)
				at.z = clampf(at.z, q.position.y, q.end.y)
				n.global_position = at
		var fl: float = roofs[at_roof[n]].top
		if at.y < fl - 0.4 or n.floor_y < fl - 0.4:
			n.floor_y = fl
			n.global_position.y = fl
		if n.state == Npc.S.FLEE and not n.has_meta("stay") and n.dist_to_player() > 9.0 and not roofs[at_roof[n]].door.is_empty() and p.global_position.distance_to(n.global_position) > 9.0: # out through the stair house
			up.erase(n)
			folk.erase(n)
			Game.world.crowd.npcs.erase(n)
			n.queue_free()


## Sends somebody along a path: a ladder, or over a wall.
func send(n: Npc, path: PackedVector3Array, speed: float, then := Callable()) -> void:
	movers.append({"n": n, "path": path, "d": 0.0, "long": _length(path), "speed": speed, "then": then, "led": n.led, "state": n.state})
	n.led = true
	n.state = Npc.S.WAIT


func moving(n: Npc) -> bool:
	return movers.any(func(m: Dictionary) -> bool: return m.n == n)


func _move_all(dt: float) -> void:
	for m: Dictionary in movers.duplicate():
		var n: Variant = m.n
		if not is_instance_valid(n) or n.state != Npc.S.WAIT:
			movers.erase(m)
			continue
		m.d += m.speed * dt
		var now := along(m.path, m.d)
		n.global_position = now[0]
		n.floor_y = now[0].y
		n.velocity = now[1] * m.speed
		if absf(now[1].y) < 0.9:
			n._turn_to(n.global_position + now[1] * Vector3(1, 0, 1), dt)
			n._gait(m.speed)
			n.human.free_arm("L")
			n.human.free_arm("R")
		else:
			n.human.play("idle")
			var swing: float = sin(now[0].y * 5.2) * 0.17
			n.human.arm("L", Vector3(-0.2, 1.55 - swing, -0.4), 1.0, {"fist": 0.9})
			n.human.arm("R", Vector3(0.2, 1.55 + swing, -0.4), 1.0, {"fist": 0.9})
		if m.d >= m.long:
			movers.erase(m)
			n.human.free_arm("L")
			n.human.free_arm("R")
			n.led = m.led
			n.state = m.state
			at_roof.erase(n)
			if (m.then as Callable).is_valid():
				m.then.call()


## The way from one roof to another for somebody who doesn't jump: the next piece of it, as a path. Empty when there is none, or he is there.
func way(i: int, goal: int, from: Vector3) -> PackedVector3Array:
	if i < 0 or goal < 0 or i == goal:
		return PackedVector3Array()
	var back := {goal: -1}
	var line := [goal]
	while not line.is_empty() and not back.has(i):
		var c: int = line.pop_front()
		for o in links(c):
			if not back.has(o):
				back[o] = c
				line.append(o)
	if not back.has(i):
		return PackedVector3Array()
	return hop(i, back[i], from)


func links(i: int) -> Array:
	var out: Array = roofs[i].next.duplicate()
	for c: Dictionary in climbs:
		if c.kind == "ladder":
			if c.low == i:
				out.append(c.high)
			elif c.high == i:
				out.append(c.low)
	return out


func hop(i: int, j: int, from: Vector3) -> PackedVector3Array:
	for c: Dictionary in climbs:
		if c.kind == "ladder" and ((c.low == i and c.high == j) or (c.low == j and c.high == i)):
			var path: PackedVector3Array = c.path.duplicate()
			if c.high == i:
				path.reverse()
			path.insert(0, Vector3(from.x, path[0].y, from.z))
			return path
	var a: Rect2 = roofs[i].rect
	var b: Rect2 = roofs[j].rect
	var m := Roofs.meets(a, b)
	var y: float = roofs[i].top
	if m.is_empty(): # across the boards
		var z := a.get_center().y + 4.0 * xf.basis.z.z
		var right := b.position.x > a.position.x
		var x0 := a.end.x if right else a.position.x
		var x1 := b.position.x if right else b.end.x
		var s := 1.0 if right else -1.0
		return PackedVector3Array([Vector3(from.x, y, from.z), Vector3(x0 - s * 1.6, y, z), Vector3(x0 - s * 0.7, y + 0.42, z), Vector3(x1 + s * 0.7, y + 0.42, z), Vector3(x1 + s * 1.6, y, z)])
	var n := Roofs.SIDES[m[0]]
	var c := clampf(from.x if m[0] < 2 else from.z, m[1] + 0.7, m[2] - 0.7)
	var e := Vector3(c, y, a.end.y if m[0] == 0 else a.position.y) if m[0] < 2 else Vector3(a.end.x if m[0] == 2 else a.position.x, y, c)
	return PackedVector3Array([Vector3(from.x, y, from.z), e - n * 0.7, e - n * 0.35 + Vector3.UP * 0.95, e + n * 0.35 + Vector3.UP * 0.95, e + n * 0.8])


# ---------------------------------------------------------------- the police

## They lose him quickly up here. Then somebody finds the stairs.
func _hunt(p: Player, dt: float) -> void:
	var here := high(p)
	if Game.wanted == 0 or not here or not Game.world.mission.roaming():
		hunted = maxf(0.0, hunted - dt * 0.5)
		if Game.wanted == 0:
			waves = 0
			for n in up.duplicate():
				if is_instance_valid(n) and n.role == "cop" and not n.has_meta("stay") and n.dist_to_player() > 7.0:
					up.erase(n)
					Game.world.crowd.npcs.erase(n)
					n.queue_free()
		return
	hunted += dt
	if hunted > 5.0 and hunted - dt <= 5.0:
		Game.say("OFFICER", LINES.police[0 if waves == 0 else 3], 2.6)
	if hunted > (15.0 if waves == 0 else 34.0) and waves < 4:
		hunted = 5.1
		if send_up(p, 2 if Game.wanted < 3 else 3) > 0:
			waves += 1
	var goal := roof_at(p.global_position, 0.4)
	if goal < 0 or not climb.is_empty():
		return
	for n in up:
		if not is_instance_valid(n) or n.role != "cop" or n.state != Npc.S.PURSUE or moving(n) or n.stun > 0.0:
			continue
		var i: int = at_roof.get(n, -1)
		if i < 0 or i == goal:
			continue
		var path := way(i, goal, n.global_position)
		if path.is_empty(): # the other side of an alley: he stands there and shouts
			n.velocity = Vector3.ZERO
			if said <= 0.0:
				said = 9.0
				Game.shout(n, "Which door goes up? Try all of them.", 2.4)
		else:
			send(n, path, 3.0)


## Officers out of the nearest stair house on the same row. How many came.
func send_up(p: Player, count: int) -> int:
	var goal := roof_at(p.global_position, 0.4)
	if goal < 0 or up.filter(func(n: Variant) -> bool: return is_instance_valid(n) and n.role == "cop").size() >= 4:
		return 0
	var seen := {goal: 0}
	var line := [goal]
	var best := -1
	while not line.is_empty():
		var c: int = line.pop_front()
		if not roofs[c].door.is_empty() and roofs[c].door.at.distance_to(p.global_position) > 8.0:
			best = c
			break
		for o in links(c):
			if not seen.has(o):
				seen[o] = seen[c] + 1
				line.append(o)
	if best < 0:
		return 0
	var d: Dictionary = roofs[best].door
	for i in count:
		var n := _spawn(Crowd.COP, "cop", d.at + d.out.cross(Vector3.UP) * (i * 0.7 - 0.35) + d.out * 0.2 * i, d.at + d.out * 3.0)
		n.state = Npc.S.PURSUE
	Sfx.at("door_open", d.at, 2.0, 0.7, 10.0)
	Game.say("OFFICER", LINES.police[2], 2.6)
	return count


## Danny doesn't like heights.
func _danny_stays(p: Player) -> void:
	if not Sidekick.along() or lent or not is_instance_valid(Helper.me.man):
		return
	var man := Helper.me.man
	if man.global_position.distance_to(p.global_position) < 16.0 and man.state == Npc.S.WAIT and Time.get_ticks_msec() > int(get_meta("danny", -90000)) + 90000:
		set_meta("danny", Time.get_ticks_msec())
		Game.shout(man, LINES.danny_low[randi() % 2], 3.0)
