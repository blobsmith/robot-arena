extends SceneTree
# Fabrique les images d armes de l interface à partir des modèles 3D (vue de profil, fond transparent).
#   godot --path . -s outils/icones_armes.gd
func _initialize() -> void:
	var W = load("res://scripts/weapons.gd")
	DirAccess.make_dir_recursive_absolute("res://assets/ui/armes")
	for k in W.TYPES:
		if k == "rpg": continue
		var vp := SubViewport.new()
		vp.own_world_3d = true
		vp.transparent_bg = true
		vp.msaa_3d = Viewport.MSAA_8X
		vp.size = Vector2i(512, 208)
		vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		root.add_child(vp)
		var env := Environment.new()
		env.background_mode = Environment.BG_CLEAR_COLOR
		env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
		env.ambient_light_color = Color.WHITE
		env.ambient_light_energy = 0.42
		var we := WorldEnvironment.new()
		we.environment = env
		vp.add_child(we)
		var sun := DirectionalLight3D.new()
		sun.rotation = Vector3(deg_to_rad(-48), deg_to_rad(-115), 0)
		sun.light_energy = 0.95
		vp.add_child(sun)
		var g: Node3D = W.model(k)
		var fl = g.get_node_or_null("Flash")
		if fl: fl.free()
		vp.add_child(g)
		var m := StandardMaterial3D.new()
		m.albedo_color = Color(0.95, 0.95, 0.93)
		m.roughness = 0.7
		var b := AABB()
		var premier := true
		for mi in g.find_children("*", "MeshInstance3D", true, false):
			mi.material_override = m
			var a: AABB = mi.global_transform * mi.get_aabb()
			b = a if premier else b.merge(a)
			premier = false
		var cam := Camera3D.new()
		cam.projection = Camera3D.PROJECTION_ORTHOGONAL
		cam.size = maxf(b.size.y, b.size.z * 208.0 / 512.0) * 1.04
		vp.add_child(cam)
		cam.look_at_from_position(b.get_center() + Vector3(-5, 0, 0), b.get_center(), Vector3.UP)
		for i in 4: await process_frame
		await RenderingServer.frame_post_draw
		var im := vp.get_texture().get_image()
		im = im.get_region(im.get_used_rect())
		im.save_png("res://assets/ui/armes/%s.png" % k)
		print(k, " ", im.get_size())
		vp.queue_free()
	quit()
