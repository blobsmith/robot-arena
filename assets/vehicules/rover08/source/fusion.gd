extends SceneTree
# Attention : les textures actuelles (couleur, relief, matière) ont été posées APRÈS cette fusion ; la relancer les retire du .scn.
# Fusionne les 391 pièces du rover : « Corps » et 8 roues centrées sur leur moyeu. Avant = +Z, posé sur y = 0, à la taille des robots.
# Remettre rover08.fbx dans assets/vehicules/rover08, importer, puis :
# godot --headless --path . -s assets/vehicules/rover08/source/fusion.gd
const DIR := "res://assets/vehicules/rover08/"
const K := 1.25   # conçu pour des humains, agrandi pour des robots de 2,3 m

func _initialize() -> void: run()
func run() -> void:
	var r: Node3D = load(DIR + "rover08.fbx").instantiate()
	root.add_child(r)
	await process_frame
	var base := Transform3D(Basis(Vector3.UP, PI / 2) * Basis.from_scale(Vector3.ONE * K), Vector3.ZERO)
	var st := {}
	var pos := {}
	var mats := {}
	for m: MeshInstance3D in r.find_children("*", "MeshInstance3D", true, false):
		if m.mesh == null: continue
		var xf := base * m.global_transform
		var g := "Corps"
		if str(m.name).begins_with("Roue"):
			g = str(m.name)
			pos[g] = (xf * m.mesh.get_aabb()).get_center()
			xf = Transform3D(Basis(), -pos[g]) * xf
		if not st.has(g): st[g] = {}
		for i in m.mesh.get_surface_count():
			var mt := m.mesh.surface_get_material(i) as StandardMaterial3D
			var n := mt.resource_name
			if not mats.has(n): mats[n] = _mat(n, mt)
			if not st[g].has(n): st[g][n] = SurfaceTool.new()
			(st[g][n] as SurfaceTool).append_from(m.mesh, i, xf)
	var out := Node3D.new()
	out.name = "Rover08"
	for g: String in st:
		var mesh := ArrayMesh.new()
		for n in st[g]:
			(st[g][n] as SurfaceTool).commit(mesh)
			mesh.surface_set_material(mesh.get_surface_count() - 1, mats[n])
		var mi := MeshInstance3D.new()
		mi.name = g
		mi.mesh = mesh
		mi.position = pos.get(g, Vector3.ZERO)
		out.add_child(mi)
		mi.owner = out
		print(g, " surfaces ", mesh.get_surface_count(), " pos ", mi.position, " ", mesh.get_aabb())
	var ps := PackedScene.new()
	print("pack ", ps.pack(out), " save ", ResourceSaver.save(ps, DIR + "rover08.scn", ResourceSaver.FLAG_COMPRESS))
	quit()

func _mat(n: String, s: StandardMaterial3D) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.resource_name = n
	m.albedo_color = s.albedo_color
	m.albedo_texture = s.albedo_texture
	m.cull_mode = s.cull_mode
	m.metallic = 0.6 if n == "Inox" else (0.3 if n in ["Basalte", "Jante"] else 0.05)
	m.roughness = 0.4 if n == "Inox" else (0.9 if n in ["Gomme", "Siège"] else 0.6)
	if n in ["Optique", "Feu"]:
		m.emission_enabled = true
		m.emission = s.albedo_color
		m.emission_energy_multiplier = 3.0
	return m
