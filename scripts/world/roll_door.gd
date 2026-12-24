class_name RollDoor extends Node3D
## A roller shutter that goes up behind its lintel. What is still down of it stops things: a car gets under as soon as it fits,
## and somebody on foot stoops and is through well before that.
const TIME := 1.5
const STOOP := 1.05                        # how high it has to be for the player to get under
static var all: Array[RollDoor] = []
var open := false
var amount := 0.0
var high := 2.95
var leaf: Node3D
var block: CollisionShape3D                # what hangs down, for cars and everybody else
var low: CollisionShape3D                  # shut for the player as well
var solid: StaticBody3D
var span := 4.0
var snd: AudioStreamPlayer3D
var lever: Node3D                          # beside it, on the inside
var lamp: Array[MeshInstance3D] = []       # red when it is locked, green when it works by itself, amber when it stays open


func setup(wide: float, tall: float) -> void:
	high = tall
	span = wide
	all.append(self)
	leaf = Node3D.new()
	add_child(leaf)
	var k := Kit.new(); k.listing = true
	var m := Mat.surf("shutter", 1.7, Color(.40, .43, .46), {"grime": .9, "metal": .4})
	k.box(m, Vector3(-wide * .5, .03, -.03), Vector3(wide, tall, .06), Color.WHITE, 4) # rolled up, its lower edge would lie in the rail
	k.rbox(Props.steel(), Vector3(-wide * .5, .02, -.045), Vector3(wide, .09, .09), .012)
	k.rbox(Props.steel(), Vector3(-.22, .35, -.08), Vector3(.44, .05, .05), .01)
	k.apart({})
	k.commit(leaf, "leaf", false)
	var b := StaticBody3D.new()
	b.collision_layer = 1
	b.collision_mask = 0
	block = CollisionShape3D.new()
	var s := BoxShape3D.new()
	s.size = Vector3(wide, tall, .16)
	block.shape = s
	block.position.y = tall * .5
	b.add_child(block)
	add_child(b)
	solid = b
	var b2 := StaticBody3D.new()
	b2.collision_layer = Player.UNDER
	b2.collision_mask = 0
	low = CollisionShape3D.new()
	low.shape = s.duplicate()
	low.position.y = tall * .5
	b2.add_child(low)
	add_child(b2)


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE:
		all.erase(self)


## How high its lower edge is.
func gap() -> float:
	return leaf.position.y


## How far the player's head has to come down for a door that is on its way, 0 when there is none over them.
static func stoop(at: Vector3, tall: float) -> float:
	for d in all:
		if d.amount > 0.0 and d.amount < 1.0 and d.is_inside_tree():
			var l := d.to_local(at)
			if absf(l.x) < d.span * 0.5 and absf(l.z) < 0.9 and absf(l.y) < 1.0:
				return clampf(tall - d.gap(), 0.0, 0.75) * smoothstep(0.9, 0.45, absf(l.z))
	return 0.0


## The lever that locks it: at `at`, seen from +z.
func add_lever(at: Vector3) -> void:
	var st := Props.steel(Color(0.30, 0.31, 0.32))
	var k := Kit.new()
	k.rbox(Mat.surf("plaster", 3.0, Color(0.62, 0.46, 0.08), {"desat": 0.3, "grime": 0.8}), at + Vector3(-0.17, -0.30, 0.0), Vector3(0.34, 0.60, 0.03), 0.01)
	k.rbox(st, at + Vector3(-0.09, -0.20, 0.03), Vector3(0.18, 0.40, 0.09), 0.02)
	k.rbox(st, at + Vector3(-0.012, 0.30, 0.0), Vector3(0.024, 2.2, 0.024), 0.006)
	k.commit(self, "lever_box", false, 40.0)
	lever = Node3D.new()
	lever.position = at + Vector3(0, 0, 0.09)
	add_child(lever)
	var h := Kit.new()
	h.tube(st, PackedVector3Array([Vector3.ZERO, Vector3(0, 0, 0.34)]), 0.014, 8)
	h.tube(Props.red(), PackedVector3Array([Vector3(0, 0, 0.30), Vector3(0, 0, 0.44)]), 0.024, 10, Color.WHITE, -1.0, true)
	h.commit(lever, "handle", false, 40.0)
	for c: Color in [Color(1.0, 0.10, 0.05), Color(0.15, 1.0, 0.30), Color(1.0, 0.55, 0.08)]:
		var l := MeshInstance3D.new()
		var m := SphereMesh.new()
		m.radius = 0.028
		m.height = 0.056
		l.mesh = m
		l.material_override = Mat.emissive(c, 5.0)
		l.position = at + Vector3(0, 0.25, 0.045)
		add_child(l)
		lamp.append(l)
	pull(0)


## 1 stays open, 0 by itself, -1 locked.
func pull(to: int) -> void:
	lever.rotation.x = -0.85 * to
	lamp[0].visible = to < 0
	lamp[1].visible = to == 0
	lamp[2].visible = to > 0


func swing(on: bool) -> void:
	if open == on:
		return
	open = on
	Sfx.at("winch", global_position + Vector3.UP * 2.0, -5.0, 1.15)


## Up or down at once, without a sound.
func set_open(on: bool) -> void:
	open = on
	amount = 1.0 if on else 0.0
	_show()
	_fit()


func _fit() -> void:
	var left := high - gap()
	block.disabled = left < 0.12
	if not block.disabled:
		(block.shape as BoxShape3D).size.y = left
		block.position.y = high - left * 0.5
	low.disabled = gap() > STOOP
	if Game.world and Game.world.player:
		Game.world.player.add_collision_exception_with(solid)


func _show() -> void: # it winds up under the lintel, so nothing of it is seen on the floor above
	var up := smoothstep(0.0, 1.0, amount) * .995
	leaf.position.y = high * up
	leaf.scale.y = 1.0 - up


func _physics_process(dt: float) -> void:
	var goal := 1.0 if open else 0.0
	if amount == goal:
		return
	amount = move_toward(amount, goal, dt / TIME)
	_show()
	_fit()
	if amount == goal:
		Sfx.at("clank", global_position, -8.0, .5)
