extends SceneTree
# godot --headless --path . -s assets/espace/source/convertir.gd -- <dossier des images brutes>
func _initialize() -> void:
	var dir: String = OS.get_cmdline_user_args()[0]
	for e: Array in [["lune_couleur", 4096], ["lune_relief", 4096], ["terre_couleur", 2048]]:
		var im := Image.create_from_data(e[1], e[1] / 2, false, Image.FORMAT_RGB8, FileAccess.get_file_as_bytes(dir + "/" + e[0] + ".raw"))
		im.save_webp("res://assets/espace/" + e[0] + ".webp", true, 0.9)
	quit()
