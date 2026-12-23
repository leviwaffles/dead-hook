class_name Dumpster extends Node3D
## The two lids of a dumpster, long side along z and hinged at -x. People can be thrown in, and the lids closed over them.
const LIFT := 1.50                         # how far a lid swings back over the hinge
static var lid: Mesh
var open := true
var flaps: Array[Node3D] = []
var at := [0.0, 1.0]                       # how far each lid is up


func _init() -> void:
	add_to_group("dumpsters")
	if lid == null:
		var k := Kit.new()
		k.rbox(Mat.surf("leather", 1.0, Color(0.06, 0.06, 0.07)), Vector3(-0.02, 0.0, -0.53), Vector3(1.28, 0.05, 1.06), 0.02)
		for z: float in [-0.35, 0.0, 0.35]:
			k.rbox(Mat.surf("leather", 1.0, Color(0.06, 0.06, 0.07)), Vector3(0.08, 0.04, z - 0.04), Vector3(1.05, 0.025, 0.08), 0.01)
		lid = k.mesh()
	for z: float in [-0.54, 0.54]:
		var h := Node3D.new()
		h.position = Vector3(-0.64, 1.29, z)
		var mi := MeshInstance3D.new()
		mi.mesh = lid
		mi.visibility_range_end = 70.0
		h.add_child(mi)
		add_child(h)
		flaps.append(h)
	_pose()
	set_process(false)


## This piece of city goes away, with whatever was thrown in here.
static func empty(under: Node3D) -> void:
	for d in under.get_children():
		if not d is Dumpster:
			continue
		for j in Junk.all.duplicate():
			if is_instance_valid(j) and j.lies_in == d:
				j.queue_free()
		if Game.world and Game.world.crowd:
			for n in Game.world.crowd.npcs.duplicate():
				if is_instance_valid(n) and n.lies_in == d:
					Game.world.crowd.npcs.erase(n)
					n.queue_free()


## Whether anyone could see what lies in it.
func shown() -> bool:
	return at[0] + at[1] > 0.02


func swing(on: bool) -> void:
	open = on
	set_process(true)
	Sfx.at("clank", global_position, -6.0, 0.7)


func _process(dt: float) -> void:
	var goal := 1.0 if open else 0.0
	for i in 2:
		at[i] = move_toward(at[i], goal, dt / (0.6 + i * 0.12))
	_pose()
	if at[0] == goal and at[1] == goal:
		set_process(false)
		if not open:
			Sfx.at("door_close", global_position, 0.0, 0.55)


func _pose() -> void:
	for i in 2:
		flaps[i].rotation.z = LIFT * smoothstep(0.0, 1.0, at[i])
