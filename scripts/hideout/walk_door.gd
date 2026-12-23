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
		for s: float in [-1.0, 1.0]:
			k.rbox(st, Vector3(w - 0.30, 1.06, s * 0.045 - 0.02), Vector3(0.24, 0.05, 0.04), 0.008)
	else:
		k.rbox(m, Vector3(0, 0.02, -0.03), Vector3(w, t - 0.02, 0.06), 0.008)
		for y: float in [0.35, 1.25]:
			for s: float in [-1.0, 1.0]:
				k.rbox(m, Vector3(0.14, y, s * 0.034 - 0.008), Vector3(w - 0.28, 0.72, 0.016), 0.006)
		for s: float in [-1.0, 1.0]:
			k.rbox(st, Vector3(w - 0.17, 1.02, s * 0.06 - 0.02), Vector3(0.12, 0.03, 0.04), 0.008)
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
		if is_instance_valid(n) and n.state != Npc.S.DRIVE and n.is_inside_tree():
			var q := to_local(n.global_position)
			if absf(q.x) < wide * 0.5 + 0.2 and absf(q.z) < 0.7 and absf(q.y) < 1.5:
				return true
	return false
