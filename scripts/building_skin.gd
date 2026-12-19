class_name BuildingSkin
# Habillage des bâtiments avec leurs textures peintes (assets/batiments : couleur, relief, matière, lumières).
# Les bâtiments restent construits en pièces par le code (collisions, portes qui coulissent) : on donne seulement
# à chaque pièce ses coordonnées de texture. Les pièces sont reconnues par leur ordre de construction :
# si on en ajoute une dans un bâtiment, il faut la mettre après les autres, sinon l habillage est refusé.

const DIR := "res://assets/batiments/"
const PLANT := Color("3f8f3a")       # plantes de la serre : elles gardent leur vert
const SKIP := ["shield_station.gd", "spawn_dome.gd", "pickup.gd", "cold.gd"]

static var _uv: BuildingUV
static var _mats := {}
static var _meshes := {}

# pièces d un bâtiment. around : (x, z, rayon) quand elles sont rangées en vrac dans root ; glass : avec les vitres
static func pieces(root: Node3D, around = null, glass := false) -> Array[MeshInstance3D]:
	var out: Array[MeshInstance3D] = []
	for mi: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
		if mi.mesh == null or _skipped(mi, root): continue
		if around != null:
			var c := mi.global_transform * mi.mesh.get_aabb().get_center()
			if Vector2(c.x - around.x, c.z - around.y).length() > around.z: continue
		var m := mi.get_active_material(0) as StandardMaterial3D
		if m == null or (m.emission_enabled and m.albedo_color != PLANT): continue
		if m.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED and not glass: continue
		var s := mi.mesh.get_aabb().size * mi.scale
		var e := [s.x, s.y, s.z]
		e.sort()
		if e[1] < 0.2 or e[2] < 0.5: continue      # trop petit pour avoir une place dans la texture
		out.append(mi)
	return out

static func _skipped(n: Node, root: Node) -> bool:
	while n and n != root:
		if n.scene_file_path != "": return true
		if n.get_script() and n.get_script().resource_path.get_file() in SKIP: return true
		n = n.get_parent()
	return false

static func dress(nom: String, root: Node3D, around = null, glass := false) -> void:
	if _uv == null: _uv = load(DIR + "uv.res")
	var l := pieces(root, around, glass)
	var uvs: Array = _uv.d.get(nom, [])
	if l.size() != uvs.size():
		push_warning("Habillage %s : %d pièces au lieu de %d" % [nom, l.size(), uvs.size()])
		return
	for i in l.size():
		var m := l[i].get_active_material(0) as StandardMaterial3D
		if m.emission_enabled: continue
		var am := _mesh("%s%d" % [nom, i], l[i].mesh, uvs[i])
		if am == null:
			push_warning("Habillage %s : la pièce %d a changé de forme" % [nom, i])
			continue
		l[i].mesh = am
		l[i].material_override = _material(nom, m)

static func _mesh(key: String, src: Mesh, uv: PackedVector2Array) -> ArrayMesh:
	var a := src.surface_get_arrays(0)
	var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var n: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
	var ix: PackedInt32Array = a[Mesh.ARRAY_INDEX]
	if ix.size() != uv.size(): return null
	key += str(hash(v))
	if _meshes.has(key): return _meshes[key]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for k in ix.size():
		st.set_normal(n[ix[k]])
		st.set_uv(uv[k])
		st.add_vertex(v[ix[k]])
	st.index()
	st.generate_tangents()
	_meshes[key] = st.commit()
	return _meshes[key]

static func _material(nom: String, src: StandardMaterial3D) -> StandardMaterial3D:
	var glass := src.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED
	var key := "%s%d%s" % [nom, src.cull_mode, glass]
	if _mats.has(key): return _mats[key]
	var m := StandardMaterial3D.new()
	m.cull_mode = src.cull_mode
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	m.albedo_texture = load(DIR + nom + "_couleur.jpg")
	m.normal_enabled = true
	m.normal_texture = load(DIR + nom + "_relief.jpg")
	var orm: Texture2D = load(DIR + nom + "_matiere.jpg")     # rouge : ombre des creux, vert : rugosité, bleu : métal
	m.ao_enabled = true
	m.ao_texture = orm
	m.roughness = 1.0
	m.roughness_texture = orm
	m.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_GREEN
	m.metallic = 1.0
	m.metallic_texture = orm
	m.metallic_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_BLUE
	if glass:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.albedo_color.a = 0.45
	else:
		m.emission_enabled = true
		m.emission = Color.BLACK
		m.emission_texture = load(DIR + nom + "_lumieres.png")
		m.emission_energy_multiplier = 1.5
	_mats[key] = m
	return m
