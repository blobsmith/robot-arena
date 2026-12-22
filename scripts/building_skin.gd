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
static var _noise: NoiseTexture2D
const LAYER := 16                    # couche des bâtiments : la sonde de reflets ne sert qu à eux

# ce que les bâtiments reflètent : le paysage photographié une fois au début (le ciel lunaire est noir, il ne renvoie rien)
static func add_probe(parent: Node3D, pos: Vector3) -> void:
	var p := ReflectionProbe.new()
	p.size = Vector3(420, 260, 420)
	p.max_distance = 400.0
	p.update_mode = ReflectionProbe.UPDATE_ONCE
	p.ambient_mode = ReflectionProbe.AMBIENT_DISABLED
	p.reflection_mask = LAYER
	p.position = pos
	p.add_to_group("reflets")   # baissés la nuit par Cold : la photo est prise de jour
	parent.add_child(p)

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
		l[i].layers |= LAYER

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

static func _material(nom: String, src: StandardMaterial3D) -> Material:
	var glass := src.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED
	var key := "%s%d%s" % [nom, src.cull_mode, glass]
	if _mats.has(key): return _mats[key]
	_mats[key] = _glass(nom) if glass else _paint(nom, src.cull_mode == BaseMaterial3D.CULL_DISABLED)
	return _mats[key]

# détails fins communs (assets/matieres, fabriqués par source/matieres.py)
const FIN := "res://assets/matieres/"
static func fines(m: ShaderMaterial) -> void:
	_make_noise()
	m.set_shader_parameter("bruit", _noise)
	for k: String in ["grain", "beton_n", "metal_n"]: m.set_shader_parameter(k, load(FIN + k + ".png"))

static func _make_noise() -> void:
	if _noise == null:
		_noise = NoiseTexture2D.new()
		_noise.width = 512
		_noise.height = 512
		_noise.seamless = true
		_noise.generate_mipmaps = true
		var n := FastNoiseLite.new()
		n.seed = 21
		n.frequency = 0.014
		n.fractal_octaves = 5
		_noise.noise = n

# pièces de couleur unie (sans place dans une texture) : usure, poussière et reflets, en gardant leur couleur
static func wear(root: Node3D, mats: Dictionary) -> void:
	var done := {}
	for k: String in mats:
		var s: StandardMaterial3D = mats[k]
		if s.emission_enabled or s.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED or k in ["concrete", "rope", "belt"]: continue
		done[s] = worn(s.albedo_color, s.metallic, s.roughness, 0.8, 0.6)
	for mi: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
		if not done.has(mi.material_override): continue
		mi.material_override = done[mi.material_override]
		mi.layers |= LAYER

static func worn(c: Color, metal: float, rough: float, chips: float, dust: float) -> ShaderMaterial:
	var key := "usure%s%.2f%.2f%.2f%.2f" % [c.to_html(), metal, rough, chips, dust]
	if _mats.has(key): return _mats[key]
	_make_noise()
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/wear.gdshader")
	m.set_shader_parameter("teinte", c)
	m.set_shader_parameter("metal", metal)
	m.set_shader_parameter("rugosite", rough)
	m.set_shader_parameter("ecaille", chips)
	m.set_shader_parameter("poussiereux", dust)
	fines(m)
	m.set_shader_parameter("poussiere", Color("8d8d90") if Mars.lune() else Color("b0714a"))
	_mats[key] = m
	return m

static func _paint(nom: String, two_sided: bool) -> ShaderMaterial:
	_make_noise()
	var sh: Shader = load("res://shaders/building_skin.gdshader")
	if two_sided:
		if not _mats.has("2faces"):
			var d := Shader.new()
			d.code = sh.code.replace("render_mode cull_back", "render_mode cull_disabled")
			_mats["2faces"] = d
		sh = _mats["2faces"]
	var m := ShaderMaterial.new()
	m.shader = sh
	m.set_shader_parameter("couleur", load(DIR + nom + "_couleur.jpg"))
	m.set_shader_parameter("relief", load(DIR + nom + "_relief.jpg"))
	m.set_shader_parameter("matiere", load(DIR + nom + "_matiere.jpg"))     # rouge : ombre des creux, vert : rugosité, bleu : métal
	m.set_shader_parameter("lumieres", load(DIR + nom + "_lumieres.png"))
	m.set_shader_parameter("bruit", _noise)
	m.set_shader_parameter("poussiere", Color("8d8d90") if Mars.lune() else Color("b0714a"))
	return m

static func _glass(nom: String) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_texture = load(DIR + nom + "_couleur.jpg")
	m.albedo_color = Color(0.8, 0.85, 0.9, 0.38)
	m.normal_enabled = true
	m.normal_texture = load(DIR + nom + "_relief.jpg")
	m.roughness = 0.07
	m.metallic_specular = 0.8
	return m
