extends SceneTree
# Outil : liste les matériaux (et textures) des maillages d'un modèle
func _init():
	var n: Node = load(OS.get_cmdline_user_args()[0]).instantiate()
	for m in n.find_children("*", "MeshInstance3D", true, false):
		for i in m.mesh.get_surface_count():
			var mt = m.mesh.surface_get_material(i)
			print(m.name, " #", i, " ", mt.resource_name if mt else "-", " col=", mt.albedo_color if mt else "", " tex=", mt.albedo_texture.resource_path if mt and mt.albedo_texture else "none", " tris=", m.mesh.surface_get_array_len(i))
	n.free(); quit()
