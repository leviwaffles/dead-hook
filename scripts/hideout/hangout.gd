class_name Hangout extends Node3D
static var me: Hangout


static func built() -> bool:
	return is_instance_valid(me)


static func danny_spot() -> Vector3:
	return RoofSet.at(27.5, 11.9)


func danny(_man: Npc, _dt: float) -> void:
	pass
