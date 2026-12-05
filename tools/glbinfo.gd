extends SceneTree
# affiche nœuds, AABB et animations d'un .glb : godot --headless -s tools/glbinfo.gd -- res://x.glb
func _init() -> void:
	var p: String = OS.get_cmdline_user_args()[0]
	var n: Node = (load(p) as PackedScene).instantiate()
	root.add_child(n)
	_dump(n, "")
	for ap in n.find_children("*", "AnimationPlayer", true, false):
		for a in (ap as AnimationPlayer).get_animation_list():
			var an := (ap as AnimationPlayer).get_animation(a)
			print("ANIM ", a, " len=", an.length, " tracks=", an.get_track_count())
			for t in mini(an.get_track_count(), 12): print("   ", an.track_get_path(t), " k=", an.track_get_key_count(t))
	quit()
func _dump(n: Node, ind: String) -> void:
	var s := ind + n.name + " (" + n.get_class() + ")"
	if n is MeshInstance3D: s += " aabb=" + str((n as MeshInstance3D).get_aabb()) + " surf=" + str((n as MeshInstance3D).mesh.get_surface_count())
	if n is Node3D: s += " pos=" + str((n as Node3D).position)
	print(s)
	for c in n.get_children(): _dump(c, ind + "  ")
