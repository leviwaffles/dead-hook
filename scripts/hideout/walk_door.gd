class_name WalkDoor extends Node3D
## A door for people: E opens it at once, also with somebody over the shoulder. It falls shut and locks behind whoever went through.
static var all: Array[WalkDoor] = []
var title := ""
var wide := 1.2
var tall := 2.2
var open := false
var amount := 0.0
var way := 1.0                             # which way it swings: always away from who opens it
var locked := Callable()                   # says why it stays shut, or ""
var words := "Open the door"
var stay := 0.0                            # how long it stands open yet
var held := false                          # kept open by the game
var hinge := Node3D.new()
var block := CollisionShape3D.new()
var lamp: OmniLight3D
var bars: Array[Node3D] = []               # of a double bar lock, which slide out of the way
var bolted := false                        # it has a bolt or a deadlock to hear


func setup(name_: String, w: float, t: float, color: Color, light: bool, hatch: bool) -> void:
	title = name_
	wide = w
	tall = t
	all.append(self)
	hinge.position.x = -w * 0.5
	add_child(hinge)
	var k := Kit.new()
	var m := Mat.surf("paintedMetal", 1.4, color, {"desat": 0.4, "expose": 0.3})
	var st := Props.steel(Color(0.42, 0.43, 0.44))
	if hatch: # steel, with a barred hatch at the height of a face
		var y0 := 1.42
		var y1 := 1.80
		k.rbox(m, Vector3(0, 0.02, -0.025), Vector3(w, y0 - 0.02, 0.05), 0.008)
		k.rbox(m, Vector3(0, y1, -0.025), Vector3(w, t - y1, 0.05), 0.008)
		k.rbox(m, Vector3(0, y0, -0.025), Vector3(w * 0.5 - 0.24, y1 - y0, 0.05), 0.004)
		k.rbox(m, Vector3(w * 0.5 + 0.24, y0, -0.025), Vector3(w * 0.5 - 0.24, y1 - y0, 0.05), 0.004)
		for i in 5:
			k.tube(st, PackedVector3Array([Vector3(w * 0.5 - 0.19 + i * 0.095, y0, 0), Vector3(w * 0.5 - 0.19 + i * 0.095, y1, 0)]), 0.010, 6)
	else:
		k.rbox(m, Vector3(0, 0.02, -0.03), Vector3(w, t - 0.02, 0.06), 0.008)
		for y: float in [0.35, 1.25]:
			for s: float in [-1.0, 1.0]:
				k.rbox(m, Vector3(0.14, y, s * 0.034 - 0.008), Vector3(w - 0.28, 0.72, 0.016), 0.006)
		Locks.handle(k, w, 1.03, 0.030)
	k.commit(hinge, "leaf", false, 60.0)
	var b := StaticBody3D.new()
	b.collision_layer = 1
	b.collision_mask = 0
	var s := BoxShape3D.new()
	s.size = Vector3(w, t, 0.10)
	block.shape = s
	block.position.y = t * 0.5
	b.add_child(block)
	add_child(b)
	if light:
		var f := Kit.new()
		for z: float in [0.16]:
			f.rbox(st, Vector3(-0.09, t + 0.20, z - 0.06), Vector3(0.18, 0.07, 0.18), 0.02)
			f.cbox(Mat.emissive(Color(1.0, 0.82, 0.54), 8.0), Vector3(0, t + 0.185, z + 0.03), Vector3(0.11, 0.03, 0.11))
		f.commit(self, "lamp", false, 80.0)
		lamp = OmniLight3D.new()
		lamp.position = Vector3(0, t + 0.05, 0.5)
		lamp.light_color = Color(1.0, 0.80, 0.52)
		lamp.light_energy = 2.2
		lamp.omni_range = 4.2
		lamp.distance_fade_enabled = true
		lamp.distance_fade_begin = 40.0
		lamp.distance_fade_length = 10.0
		add_child(lamp)
	set_physics_process(false)


## Puts on what keeps it shut. kind: "bolt" for a room somebody is kept in, on the side `s` people walk past;
## otherwise how good the locks of the way in are, 0 to 3, with `s` the inside.
func fit(kind: Variant, s: float) -> void:
	for n: Node in [hinge.get_node_or_null("locks"), get_node_or_null("keepers")] + bars:
		if n:
			n.name = "old"
			n.queue_free()
	bars.clear()
	var k := Kit.new()
	var f := Kit.new()
	bolted = kind is String or int(kind) > 0
	if kind is String:
		Locks.bolt(k, wide, 1.22, 0.025, s)
	else:
		if int(kind) >= 1:
			Locks.deadlock(k, f, wide, 1.36, 0.042, s)
		if int(kind) >= 2: # a plate over the edge, where a crowbar would go, and a second one
			Locks.plate(k, Locks.steel(), Vector2(wide - 0.055, 1.18), Vector2(0.11, 0.86), 0.042, 0.004, -s, 0.0015)
			for i in 9:
				for x: float in [0.095, 0.014]:
					Locks.rivet(k, Locks.dark(), Vector2(wide - x, 0.80 + i * 0.095), 0.046, -s, 0.0065)
			Locks.deadlock(k, f, wide, 1.62, 0.042, s)
		if int(kind) >= 3:
			bars = Locks.double_bar(hinge, k, f, wide, 0.80, 0.042, s)
	if bolted:
		k.commit(hinge, "locks", false, 45.0)
		f.commit(self, "keepers", false, 45.0)


## Its number: painted on the leaf, and on a plate over it that sticks out, to be read from along the passage.
func number(n: int, s: float) -> void:
	if has_node("number"):
		return
	words = "Open room %d" % n
	var k := Kit.new()
	var ivory := Color(0.34, 0.32, 0.26)
	var plate := Mat.surf("paintedMetal", 2.0, Color(0.62, 0.59, 0.48), {"desat": 1.0, "expose": 0.0})
	k.rbox(plate, Vector3(-0.009, tall + 0.10, 0.10 if s > 0.0 else -0.40), Vector3(0.018, 0.30, 0.30), 0.004)
	k.tube(Locks.dark(), PackedVector3Array([Vector3(0, tall + 0.34, 0.03 * s), Vector3(0, tall + 0.34, 0.12 * s)]), 0.008, 8)
	k.tube(Locks.dark(), PackedVector3Array([Vector3(0, tall + 0.16, 0.03 * s), Vector3(0, tall + 0.16, 0.12 * s)]), 0.008, 8)
	k.commit(self, "number", false, 45.0)
	for d: float in [-1.0, 1.0]:
		_digits(self, n, Vector3(d * 0.012, tall + 0.25, 0.25 * s), d * PI * 0.5, 0.30, Color(0.05, 0.05, 0.05))
	_digits(hinge, n, Vector3(wide * 0.36, 0.72, 0.028 * s), 0.0 if s > 0.0 else PI, 0.55, ivory)


func _digits(on: Node3D, n: int, at: Vector3, yaw: float, size_: float, c: Color) -> void:
	var l := Label3D.new()
	l.text = str(n)
	l.font = Style.font("Oswald")
	l.font_size = 128
	l.pixel_size = size_ / 190.0
	l.modulate = c
	l.shaded = true
	l.double_sided = false
	l.outline_size = 0
	l.position = at
	l.rotation.y = yaw
	l.visibility_range_end = 45.0
	on.add_child(l)


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE:
		all.erase(self)


## The door the player stands at and looks at, when it is shut.
static func near(p: Player) -> WalkDoor:
	var best: WalkDoor = null
	var gap := 1.7
	for d in all:
		if d.open or not d.is_visible_in_tree():
			continue
		var l := d.to_local(p.global_position)
		if absf(l.y) > 1.2 or absf(l.x) > d.wide * 0.5 + 0.35 or absf(l.z) > gap:
			continue
		var to := d.global_position - p.global_position
		to.y = 0.0
		if to.length() > 0.4 and to.normalized().dot(p.forward()) < 0.45:
			continue
		gap = absf(l.z)
		best = d
	return best


## True when it has the player's attention.
static func run(p: Player) -> bool:
	var d := near(p)
	if d == null or not p.can_act():
		return false
	var no: String = d.locked.call() if d.locked.is_valid() else ""
	if no == "-": # nothing to say about it
		return false
	if no != "":
		p.prompt = no
		p.prompt_action = ""
		return true
	p.prompt = d.words
	p.prompt_action = "interact"
	if Input.is_action_just_pressed("interact"):
		d.swing(d.to_local(p.global_position).z)
	return true


func swing(from: float) -> void:
	way = 1.0 if from > 0.0 else -1.0
	open = true
	stay = 1.3
	if Homes.me and not Homes.me.hush:
		Net.me.tell(0, "swing", [global_position, from])
	Sfx.at("lock", global_position + Vector3.UP, -14.0, 1.2, 3.0)
	Sfx.at("door_open", global_position + Vector3.UP, -13.0, 0.85, 4.0)
	set_physics_process(true)


func shut() -> void:
	open = false
	held = false
	set_physics_process(true)


func _physics_process(dt: float) -> void:
	if open and not held:
		var busy := _taken()
		stay = 0.9 if busy else stay - dt
		if stay <= 0.0:
			open = false
	var goal := 1.0 if open else 0.0
	if amount != goal:
		amount = move_toward(amount, goal, dt / 0.32)
		for b in bars:
			b.position.x = float(b.get_meta("way")) * (wide * 0.5 - 0.10) * smoothstep(0.0, 0.18, amount)
		hinge.rotation.y = -way * 1.75 * smoothstep(0.0, 1.0, amount)
		if amount == 0.0:
			Sfx.at("door_close", global_position + Vector3.UP, -15.0, 0.9, 4.0)
	block.disabled = open or amount > 0.55
	if amount == 0.0 and not open:
		set_physics_process(false)


## Somebody stands in it, or carries somebody through.
func _taken() -> bool:
	var w := Game.world
	if w == null or w.player == null:
		return false
	var l := to_local(w.player.global_position)
	if absf(l.x) < wide * 0.5 + 0.4 and absf(l.z) < 1.15 and absf(l.y) < 1.5:
		return true
	for n in w.crowd.npcs:
		if is_instance_valid(n) and n.state != Npc.S.DRIVE and n.is_inside_tree() and not n.held:
			var q := to_local(n.lying_at() if n.state == Npc.S.DOWN else n.global_position)
			if absf(q.x) < wide * 0.5 + 0.2 and absf(q.z) < 0.7 and absf(q.y) < 1.5:
				return true
	return false
