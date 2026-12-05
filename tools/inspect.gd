extends SceneTree
# Outil : affiche l'arbre, le squelette et les pistes d'animation des FBX passés en argument
func _init():
	for path in OS.get_cmdline_user_args():
		var n: Node = load(path).instantiate()
		print("=== ", path)
		_tree(n, "")
		for ap in n.find_children("*", "AnimationPlayer", true, false):
			for a in ap.get_animation_list():
				var an: Animation = ap.get_animation(a)
				print("  anim ", a, " len=", an.length, " tracks=", an.get_track_count())
				for i in min(3, an.get_track_count()):
					print("    ", an.track_get_path(i), " type=", an.track_get_type(i))
		for sk in n.find_children("*", "Skeleton3D", true, false):
			var h = sk.find_bone("mixamorig_Hips")
			print("  skeleton bones=", sk.get_bone_count(), " hips=", h, " hipsRest=", sk.get_bone_rest(max(h, 0)).origin, " scale=", sk.global_transform.basis.get_scale() if sk.is_inside_tree() else sk.transform.basis.get_scale())
		var aabb := AABB()
		for m in n.find_children("*", "MeshInstance3D", true, false):
			aabb = aabb.merge(m.get_aabb())
		print("  mesh aabb=", aabb)
		n.free()
	quit()

func _tree(n: Node, ind: String):
	var extra = ""
	if n is Node3D: extra = " pos=" + str(n.position) + " scale=" + str(n.scale)
	print(ind, n.name, " <", n.get_class(), ">", extra)
	if ind.length() < 8:
		for c in n.get_children(): _tree(c, ind + "  ")
