extends SceneTree
func _init() -> void:
	for m in ["modular_fire_escape","rollershutter_door","korean_public_payphone_01","street_lamp_02","security_light","exterior_aircon_unit","metal_trash_can","trashbag","fire_hydrant","utility_box_01","utility_box_02","power_box_01","cardboard_box_01","wooden_crate_01","plastic_crate_01","old_tyre","hand_truck","industrial_wall_sconce","concrete_road_barrier","covered_car","water_manhole_cover","street_rat","boombox"]:
		var s: Node = load("res://assets/models/%s/%s.gltf" % [m, m]).instantiate(); var o: String = m + ": "
		for n in s.find_children("*", "MeshInstance3D", true, false):
			var x: Transform3D = n.transform; var p := n.get_parent() as Node3D
			while p and p != s: x = p.transform * x; p = p.get_parent() as Node3D
			var a: AABB = x * n.mesh.get_aabb(); o += "%s[%.2f,%.2f,%.2f > %.2f,%.2f,%.2f] " % [String(n.name).replace(m, "~"), a.position.x, a.position.y, a.position.z, a.end.x, a.end.y, a.end.z]
		print(o); s.free()
	for p in ["res://assets/people/Male_Adult_18/Male_Adult_18.fbx", "res://assets/people/anim/m_walk_neutral_01.fbx"]:
		if ResourceLoader.exists(p):
			var s: Node = load(p).instantiate(); s.print_tree_pretty()
			for sk in s.find_children("*", "Skeleton3D", true, false):
				var o := ""
				for i in sk.get_bone_count(): o += "%s(%s) " % [sk.get_bone_name(i), sk.get_bone_parent(i)]
				print(o); print("pelvis ", sk.get_bone_global_rest(0), " head ", sk.get_bone_global_rest(sk.find_bone("Bip01 Head")))
			for mi in s.find_children("*", "MeshInstance3D", true, false): print(mi.name, " ", mi.mesh.get_aabb(), " surf ", mi.mesh.get_surface_count(), " ", mi.global_transform if mi.is_inside_tree() else mi.transform); for i in mi.mesh.get_surface_count(): print("  ", mi.mesh.surface_get_material(i).resource_name)
			for ap in s.find_children("*", "AnimationPlayer", true, false): for an in ap.get_animation_list(): var A: Animation = ap.get_animation(an); print(an, " len ", A.length, " tracks ", A.get_track_count(), " ", A.track_get_path(0), " type ", A.track_get_type(0), " ", A.track_get_path(3), " ", A.track_get_type(3))
			s.free()
	quit()
