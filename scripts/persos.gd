class_name Perso
# Persos jouables (choisis dans le menu de départ) et peinture des modèles.
# Tous les persos ont la même vie, le même bouclier et la même vitesse : le look et la taille changent. Ils partent tous avec la même arme (gun).
# (Les robots ennemis ont leurs propres modèles, voir Bot.KINDS.)

const LIST := [
	{"id": "mastodonte", "gun": "mg", "n": "Mastodonte", "info": "Robot d'assaut lourd, acier gris et bandes rouges", "model": "res://assets/persos/mastodonte/mastodonte.scn",
		"height": 2.7, "h": 2.6, "hc": 1.8, "r": 0.6, "bulk": 1.0, "paint": [0.0, 0.0, 1.0], "own": true},
	{"id": "centurion", "gun": "mg", "n": "Centurion", "info": "Garde en céramique, lumières ambre", "model": "res://assets/persos/centurion/centurion.scn",
		"height": 2.45, "h": 2.35, "hc": 1.65, "r": 0.6, "bulk": 1.0, "paint": [0.0, 0.0, 1.0], "own": true},
	{"id": "titan", "gun": "mg", "n": "Titan", "info": "Blindage gris, visière rouge, lumières bleues", "model": "res://assets/persos/titan/titan.scn",
		"height": 2.5, "h": 2.4, "hc": 1.7, "r": 0.6, "bulk": 1.0, "paint": [0.0, 0.0, 1.0], "own": true},
]

# Robots aux gros pieds et au dos rond : les animations (faites pour un humain) leur croisent les pieds.
# pieds = demi-écart des chevilles, bras = écart en plus des bras au repos (en hauteurs de hanches)
const CARRURE := {
	"res://assets/persos/robot/robot.fbx": {"pieds": 0.215, "bras": 0.03},
	"res://assets/persos/mrv03/mrv03.fbx": {"pieds": 0.27, "bras": 0.12},
	"res://assets/persos/mastodonte/mastodonte.scn": {"pieds": 0.47, "bras": 0.04, "v": true, "poing": 1.25},      # v : jambes déjà écartées par le modèle
}

static func get_def(i: int) -> Dictionary:
	return LIST[clampi(i, 0, LIST.size() - 1)]

# peint un modèle selon son type de perso (kind = id du perso ou type de robot ennemi)
static func tune(model: Node3D, kind: String, paint: Array, own: bool) -> void:
	if own: tune_own(model, kind, paint)
	else: paint_robot(model, paint[0], paint[1], paint[2])

# matières du robot (comme tuneChar en JS) : peinture de couleur sur les 2 premières matières,
# voyants lumineux verts, métal sombre et métal brossé
static func paint_robot(model: Node3D, hue: float, sat := 0.75, val := 0.8) -> void:
	sat *= 0.5      # peinture militaire passée, pas plastique
	val *= 0.72
	var paint := Color.from_hsv(hue, sat, val)
	var paint2 := Color.from_hsv(fmod(hue + 0.08, 1.0), sat * 0.8, val * 0.7)
	for m in model.find_children("*", "MeshInstance3D", true, false):
		var mi := m as MeshInstance3D
		for i in mi.mesh.get_surface_count():
			var src := mi.mesh.surface_get_material(i) as StandardMaterial3D
			var mt := StandardMaterial3D.new()
			match i:
				0, 1:
					mt.albedo_color = paint if i == 0 else paint2
					mt.roughness = 0.48; mt.metallic = 0.35
				2:
					mt.albedo_color = Color("9dff3a")
					mt.emission_enabled = true; mt.emission = Color("9dff3a"); mt.emission_energy_multiplier = 2.5
				3:
					mt.albedo_color = Color("3a3d44"); mt.roughness = 0.4; mt.metallic = 0.75
				_:
					mt.albedo_color = Color("9a9ea6"); mt.roughness = 0.32; mt.metallic = 0.85
			if src and src.normal_texture:
				mt.normal_enabled = true; mt.normal_texture = src.normal_texture
			_blinde(mi, i, mt)

# modèle avec ses propres textures (Saddy, militaire, MRV03) : on garde la texture, teinte légère, yeux lumineux
static func tune_own(model: Node3D, kind: String, p: Array) -> void:
	var tint := Color.from_hsv(p[0], p[1] * 0.5, 1.0)
	for m in model.find_children("*", "MeshInstance3D", true, false):
		var mi := m as MeshInstance3D
		if mi.mesh == null:
			mi.visible = false
			continue
		for i in mi.mesh.get_surface_count():
			var src := mi.mesh.surface_get_material(i) as StandardMaterial3D
			if src == null: continue
			var mt := src.duplicate() as StandardMaterial3D
			var nm := src.resource_name.to_lower()
			if kind in ["mastodonte", "fleau", "centurion", "titan", "r07"]:   # textures complètes (couleur, relief, matière, lumières) ; la visière brille en orange
				mt.metallic = minf(mt.metallic, 0.7)
				if kind == "titan":      # carte très métallique et couleur grise : à l ombre, son dos devenait noir
					mt.metallic = 0.35
					mt.albedo_color = Color(1.25, 1.25, 1.27)
				if kind == "mastodonte":      # acier brossé : un peu plus clair et moins miroir, pour garder ses gris à l ombre
					mt.metallic = 0.4
					mt.albedo_color = Color(1.05, 1.04, 1.02)
				if nm == "miroir":
					mt.emission_enabled = true
					mt.emission = Color("ff8a2a")
					mt.emission_energy_multiplier = 0.9
					mt.metallic = 0.8
					mt.roughness = 0.15
			elif kind == "commando":
				if nm.contains("glass"):
					mt.emission_enabled = true
					mt.emission = Color("ff3a1a")
					mt.emission_energy_multiplier = 1.2
				elif nm.contains("mech"):
					mt.metallic = 0.7
					mt.roughness = 0.38
				else:
					mt.metallic = 0.12
					mt.roughness = 0.75
			elif nm.contains("eye") or nm.contains("glass"):
				mt.emission_enabled = true
				mt.emission = Color("ffb02e") if nm.contains("eye") else Color("3a8cff")
				mt.emission_energy_multiplier = 2.0
			else:
				mt.albedo_color = mt.albedo_color * tint
				mt.metallic = 0.55
				mt.roughness = 0.45 if kind == "colosse" else 0.35
			_blinde(mi, i, mt)

# matière finale : le blindage détaillé (shaders/robot), avec les textures et couleurs réglées plus haut
static var _tailles := {}      # maillage + surface -> mètres couverts par une unité de texture
static var _codes := {}
static func _blinde(mi: MeshInstance3D, i: int, s: StandardMaterial3D) -> void:
	if s.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED or s.shading_mode == BaseMaterial3D.SHADING_MODE_UNSHADED:
		mi.set_surface_override_material(i, s)
		return
	var m := ShaderMaterial.new()
	m.shader = _code(s.cull_mode == BaseMaterial3D.CULL_DISABLED)
	BuildingSkin.fines(m)
	var gain := maxf(1.0, maxf(s.albedo_color.r, maxf(s.albedo_color.g, s.albedo_color.b)))
	m.set_shader_parameter("teinte", s.albedo_color / gain)
	m.set_shader_parameter("gain", gain)
	if s.albedo_texture: m.set_shader_parameter("couleur", s.albedo_texture)
	if s.albedo_texture and (s.albedo_texture.resource_path.contains("/fleau/") or s.albedo_texture.resource_path.contains("/mastodonte/")): m.set_shader_parameter("poudre", 0.4)      # sur du noir, la poussière claire se voit trop
	if s.normal_enabled and s.normal_texture:
		m.set_shader_parameter("relief", s.normal_texture)
		m.set_shader_parameter("force", s.normal_scale)
	if s.metallic_texture or s.roughness_texture:
		m.set_shader_parameter("matiere", s.metallic_texture if s.metallic_texture else s.roughness_texture)
		m.set_shader_parameter("a_matiere", true)
	m.set_shader_parameter("metal", s.metallic)
	m.set_shader_parameter("rugosite", s.roughness)
	if s.emission_enabled:
		m.set_shader_parameter("lueur", s.emission)
		m.set_shader_parameter("lueur_e", s.emission_energy_multiplier)
		if s.emission_texture: m.set_shader_parameter("lumieres", s.emission_texture)
		m.set_shader_parameter("usure", 0.0)
	m.set_shader_parameter("finesse", clampf(_metres(mi.mesh, i) / 0.45, 0.5, 60.0))
	mi.set_surface_override_material(i, m)
	mi.layers |= BuildingSkin.LAYER      # il reflète le paysage, comme les bâtiments

static func _code(deux_faces: bool) -> Shader:
	var s: Shader = load("res://shaders/robot.gdshader")
	if not deux_faces: return s
	if not _codes.has(1):
		var d := Shader.new()
		d.code = s.code.replace("render_mode cull_back", "render_mode cull_disabled")
		_codes[1] = d
	return _codes[1]

static func _metres(mesh: Mesh, i: int) -> float:
	var k := "%s/%d" % [mesh.get_rid().get_id(), i]
	if _tailles.has(k): return _tailles[k]
	var a := mesh.surface_get_arrays(i)
	var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var u = a[Mesh.ARRAY_TEX_UV]
	var ix = a[Mesh.ARRAY_INDEX]
	var r := 1.0
	if u != null and ix != null:
		var su := 0.0
		var sv := 0.0
		var pas := maxi(3, (ix.size() / 3 / 1500) * 3)      # un échantillon suffit
		for t in range(0, ix.size() - 2, pas):
			var p := v[ix[t]]
			var q: Vector2 = u[ix[t]]
			sv += (v[ix[t + 1]] - p).cross(v[ix[t + 2]] - p).length()
			su += absf((u[ix[t + 1]] - q).cross(u[ix[t + 2]] - q))
		if su > 0.0: r = sqrt(sv / su) * 2.4 / maxf(mesh.get_aabb().get_longest_axis_size(), 0.001)      # robots d environ 2,4 m
	_tailles[k] = r
	return r
