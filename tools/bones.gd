extends SceneTree
func _init():
	var n: Node = load(OS.get_cmdline_user_args()[0]).instantiate()
	var sk: Skeleton3D = n.find_children("*", "Skeleton3D", true, false)[0]
	var s := ""
	for i in sk.get_bone_count(): s += sk.get_bone_name(i) + " "
	print(s)
	n.free()
	quit()
