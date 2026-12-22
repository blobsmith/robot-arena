class_name Perso
# Persos jouables (choisis dans le menu de départ) et peinture des modèles.
# Tous les persos ont la même vie, le même bouclier et la même vitesse : le look, la taille et l arme de départ (gun) changent.
# (Le Colosse joueur est plus petit que le Colosse ennemi pour passer les portes et entrer dans les habitats.)

const LIST := [
	{"id": "robot", "gun": "ar", "n": "Yéti", "info": "Grand robot blanc, à l'aise partout", "model": "res://assets/persos/robot/robot.fbx",
		"height": 2.4, "h": 2.3, "hc": 1.6, "r": 0.48, "bulk": 1.0, "paint": [0.0, 0.0, 0.92], "own": false},
	{"id": "eclaireur", "gun": "smg", "n": "Éclaireur", "info": "Petit et agile, plus dur à toucher", "model": "res://assets/persos/saddy/saddy.fbx",
		"height": 1.9, "h": 1.8, "hc": 1.3, "r": 0.4, "bulk": 0.9, "paint": [0.13, 0.85, 0.92], "own": true},
	{"id": "commando", "gun": "sniper", "n": "Commando", "info": "Robot militaire en armure", "model": "res://assets/persos/militaire/militaire.fbx",
		"height": 2.3, "h": 2.2, "hc": 1.55, "r": 0.46, "bulk": 1.0, "paint": [0.25, 0.0, 1.0], "own": true},
	{"id": "colosse", "gun": "minigun", "n": "Colosse", "info": "Gros robot lourd et massif", "model": "res://assets/persos/mrv03/mrv03.fbx",
		"height": 2.55, "h": 2.45, "hc": 1.75, "r": 0.55, "bulk": 1.1, "paint": [0.05, 0.15, 0.42], "own": true},
	{"id": "r07", "gun": "pump", "n": "R07", "info": "Armure lourde gris et orange", "model": "res://assets/persos/r07/r07.scn",
		"height": 2.35, "h": 2.25, "hc": 1.6, "r": 0.48, "bulk": 1.0, "paint": [0.0, 0.0, 1.0], "own": true},
	{"id": "centurion", "gun": "mg", "n": "Centurion", "info": "Garde en céramique, lumières ambre", "model": "res://assets/persos/centurion/centurion.scn",
		"height": 2.45, "h": 2.35, "hc": 1.65, "r": 0.5, "bulk": 1.0, "paint": [0.0, 0.0, 1.0], "own": true},
	{"id": "titan", "gun": "laser", "n": "Titan", "info": "Blindage gris, visière rouge, lumières bleues", "model": "res://assets/persos/titan/titan.scn",
		"height": 2.5, "h": 2.4, "hc": 1.7, "r": 0.52, "bulk": 1.0, "paint": [0.0, 0.0, 1.0], "own": true},
]

# Robots aux gros pieds et au dos rond : les animations (faites pour un humain) leur croisent les pieds.
# pieds = demi-écart des chevilles, bras = écart en plus des bras au repos (en hauteurs de hanches)
const CARRURE := {
	"res://assets/persos/robot/robot.fbx": {"pieds": 0.215, "bras": 0.03},
	"res://assets/persos/mrv03/mrv03.fbx": {"pieds": 0.27, "bras": 0.12},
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
					mt.roughness = 0.36; mt.metallic = 0.12
				2:
					mt.albedo_color = Color("9dff3a")
					mt.emission_enabled = true; mt.emission = Color("9dff3a"); mt.emission_energy_multiplier = 2.5
				3:
					mt.albedo_color = Color("3a3d44"); mt.roughness = 0.4; mt.metallic = 0.75
				_:
					mt.albedo_color = Color("9a9ea6"); mt.roughness = 0.32; mt.metallic = 0.85
			if src and src.normal_texture:
				mt.normal_enabled = true; mt.normal_texture = src.normal_texture
			mi.set_surface_override_material(i, mt)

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
			if kind in ["r07", "centurion", "titan"]:   # textures complètes (couleur, relief, matière, lumières) ; la visière brille en orange
				mt.metallic = minf(mt.metallic, 0.35)   # sinon il reflète surtout le ciel noir
				if kind == "titan":      # carte très métallique et couleur grise : à l ombre, son dos devenait noir
					mt.metallic = 0.12
					mt.albedo_color = Color(1.25, 1.25, 1.27)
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
			mi.set_surface_override_material(i, mt)
