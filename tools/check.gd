extends SceneTree
# Outil : compile tous les scripts du projet et affiche les erreurs
func _init():
	for f in DirAccess.get_files_at("res://scripts"):
		if f.ends_with(".gd"):
			var s: GDScript = load("res://scripts/" + f)
			print(f, " -> ", "ok" if s and s.can_instantiate() else "ERREUR")
	quit()
