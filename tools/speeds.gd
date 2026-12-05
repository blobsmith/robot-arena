extends SceneTree
# Outil : affiche la vitesse naturelle de chaque animation partagée (en hauteurs de hanches par seconde)
func _init():
	var m: Node = load("res://assets/persos/soldat.fbx").instantiate()
	var sk: Skeleton3D = m.find_children("*", "Skeleton3D", true, false)[0]
	var ap: AnimationPlayer = m.find_children("*", "AnimationPlayer", true, false)[0]
	var lib := AnimLib.build(ap.get_animation(ap.get_animation_list()[0]), sk.get_bone_rest(0).origin.y)
	for k in AnimLib.natural: print(k, " ", snappedf(AnimLib.natural[k], 0.01), " h/s  durée ", snappedf(lib.get_animation(k).length, 0.01))
	m.free()
	quit()
