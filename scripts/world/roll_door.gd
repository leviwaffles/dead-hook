class_name RollDoor extends Node3D
## A roller shutter that goes up behind its lintel, and stops everything while it is down.
const TIME := 1.7
var open := false
var amount := 0.0
var high := 2.95
var leaf: Node3D
var block: CollisionShape3D
var snd: AudioStreamPlayer3D


func setup(wide: float, tall: float) -> void:
	high = tall
	leaf = Node3D.new()
	add_child(leaf)
	var k := Kit.new()
	var m := Mat.surf("shutter", 1.7, Color(.40, .43, .46), {"grime": .9, "metal": .4})
	k.box(m, Vector3(-wide * .5, .03, -.03), Vector3(wide, tall, .06), Color.WHITE)
	k.rbox(Props.steel(), Vector3(-wide * .5, .02, -.045), Vector3(wide, .09, .09), .012)
	k.rbox(Props.steel(), Vector3(-.22, .35, -.08), Vector3(.44, .05, .05), .01)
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
	block.disabled = on


func _show() -> void: # it winds up under the lintel, so nothing of it is seen on the floor above
	var up := smoothstep(0.0, 1.0, amount) * .985
	leaf.position.y = high * up
	leaf.scale.y = 1.0 - up


func _physics_process(dt: float) -> void:
	var goal := 1.0 if open else 0.0
	if amount == goal:
		return
	amount = move_toward(amount, goal, dt / TIME)
	_show()
	block.disabled = amount > .82
	if amount == goal:
		Sfx.at("clank", global_position, -8.0, .5)
