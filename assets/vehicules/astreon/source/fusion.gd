extends SceneTree
# Attention : les textures actuelles (couleur, relief, matière) ont été posées APRÈS cette fusion ; la relancer les retire du .scn.
# Fusionne les 554 pièces de la navette (une surface par matière), à la taille du jeu, posée sur y = 0.
# Résultat : « Corps », et pour chaque pied une bague (PiedNA) et le tube avec sa semelle (PiedNB), qui coulissent le long
# de l axe du pied (méta « axe ») pour se rétracter. Le fourreau du haut reste avec le corps.
# Remettre astreon.fbx dans assets/vehicules/astreon, importer, puis :
# godot --headless --path . -s assets/vehicules/astreon/source/fusion.gd
const DIR := "res://assets/vehicules/astreon/"
const H := 40.0   # hauteur en mètres

func _initialize() -> void: run()
func run() -> void:
	var r: Node3D = load(DIR + "astreon.fbx").instantiate()
	root.add_child(r)
	await process_frame
	var k := H / 200.0
	var groups := {}   # nom -> {matière -> SurfaceTool}
	var mats := {}
	var pts := {}      # pied -> points du tube, pour trouver son axe
	var count := {}
	for m: MeshInstance3D in r.find_children("*", "MeshInstance3D", true, false):
		if m.mesh == null: continue
		var xf := Transform3D(Basis.from_scale(Vector3.ONE * k), Vector3.ZERO) * m.global_transform
		var b: AABB = xf * m.mesh.get_aabb()
		var c := b.get_center()
		var leg := (1 if c.x > 0 else 0) + (2 if c.z > 0 else 0)
		var g := "Corps"
		if str(m.name).begins_with("Train") and b.end.y < 9.0 and b.position.y < 4.4:
			g = "Pied%d%s" % [leg, "A" if b.position.y > 2.0 else "B"]
		elif str(m.name).begins_with("Blindage") and b.end.y < 2.0:
			g = "Pied%dB" % leg
		if not groups.has(g): groups[g] = {}
		count[g] = count.get(g, 0) + 1
		for i in m.mesh.get_surface_count():
			var mt := m.mesh.surface_get_material(i) as StandardMaterial3D
			var n := mt.resource_name
			if not mats.has(n): mats[n] = _mat(n, mt)
			if not groups[g].has(n): groups[g][n] = SurfaceTool.new()
			(groups[g][n] as SurfaceTool).append_from(m.mesh, i, xf)
			if g.ends_with("B") and b.size.y > 5.0:
				if not pts.has(leg): pts[leg] = []
				for v: Vector3 in m.mesh.surface_get_arrays(i)[Mesh.ARRAY_VERTEX]: pts[leg].append(xf * v)
	var out := Node3D.new()
	out.name = "Astreon"
	var names := groups.keys()
	names.sort()
	for g: String in names:
		var mesh := ArrayMesh.new()
		for n in groups[g]:
			(groups[g][n] as SurfaceTool).commit(mesh)
			mesh.surface_set_material(mesh.get_surface_count() - 1, mats[n])
		var mi := MeshInstance3D.new()
		mi.name = g
		mi.mesh = mesh
		out.add_child(mi)
		mi.owner = out
		if g != "Corps":
			var leg := int(g.substr(4, 1))
			var hi := Vector3.ZERO; var nh := 0
			var lo := Vector3.ZERO; var nl := 0
			for p: Vector3 in pts[leg]:
				if p.y > 5.0: hi += p; nh += 1
				elif p.y < 3.0: lo += p; nl += 1
			mi.set_meta("axe", (hi / nh - lo / nl).normalized())
		print(g, " pieces ", count[g], " surfaces ", mesh.get_surface_count(), " ", mesh.get_aabb(), " axe ", mi.get_meta("axe", "-"))
	var ps := PackedScene.new()
	print("pack ", ps.pack(out), " save ", ResourceSaver.save(ps, DIR + "astreon.scn", ResourceSaver.FLAG_COMPRESS))
	quit()

func _mat(n: String, s: StandardMaterial3D) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.resource_name = n
	m.albedo_color = s.albedo_color
	m.albedo_texture = s.albedo_texture
	m.cull_mode = s.cull_mode
	m.metallic = 0.5 if n in ["Acier", "Graphite"] else 0.08
	m.roughness = 0.5 if n in ["Acier", "Graphite"] else 0.65
	if n == "Balise":
		m.emission_enabled = true
		m.emission = s.albedo_color
		m.emission_energy_multiplier = 3.0
	elif n == "Verrière":   # hublots éclairés de l intérieur
		m.emission_enabled = true
		m.emission_texture = s.albedo_texture
		m.emission_energy_multiplier = 1.2
	return m
