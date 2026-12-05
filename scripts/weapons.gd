class_name Weapons
# Caractéristiques des armes (identiques à la version JavaScript : TYPES, RAR, AMMO, SWORD) et modèles 3D.

const RAR := [
	{"n": "Commune", "c": Color("b9b9b9"), "k": 1.0},
	{"n": "Peu commune", "c": Color("4fd14f"), "k": 1.05},
	{"n": "Rare", "c": Color("4f9bff"), "k": 1.1},
	{"n": "Épique", "c": Color("c05cff"), "k": 1.16},
	{"n": "Légendaire", "c": Color("ffab2e"), "k": 1.22},
]
const AMMO := {
	"leg": {"n": "Munitions légères", "q": 36}, "moy": {"n": "Munitions moyennes", "q": 30},
	"lou": {"n": "Munitions lourdes", "q": 6}, "car": {"n": "Cartouches", "q": 8}, "roq": {"n": "Roquettes", "q": 2},
}
# dmg dégâts, hs multiplicateur tête, rate tirs/s, mag chargeur, rel rechargement (s),
# sh dispersion hanche, sa dispersion en visée, range portée, pel plombs, auto tir continu, scope lunette
const TYPES := {
	"pistol": {"n": "Pistolet", "dmg": 24, "hs": 1.5, "rate": 6.75, "mag": 16, "rel": 1.4, "sh": .022, "sa": .01, "range": 150, "ammo": "leg"},
	"smg": {"n": "Mitraillette", "dmg": 17, "hs": 1.75, "rate": 11, "mag": 30, "rel": 2.0, "sh": .042, "sa": .024, "range": 110, "ammo": "leg", "auto": true},
	"ar": {"n": "Fusil d'assaut", "dmg": 30, "hs": 1.5, "rate": 5.5, "mag": 30, "rel": 2.2, "sh": .03, "sa": .007, "range": 260, "ammo": "moy", "auto": true},
	"mg": {"n": "Mitrailleuse", "dmg": 26, "hs": 1.5, "rate": 8, "mag": 50, "rel": 3.4, "sh": .04, "sa": .016, "range": 220, "ammo": "moy", "auto": true},
	"pump": {"n": "Pompe", "dmg": 10, "pel": 9, "hs": 2.0, "rate": .9, "mag": 5, "rel": 4.4, "sh": .075, "sa": .06, "range": 50, "ammo": "car"},
	"sniper": {"n": "Sniper", "dmg": 105, "hs": 2.5, "rate": .4, "mag": 1, "rel": 2.6, "sh": .09, "sa": 0.0, "range": 500, "ammo": "lou", "scope": true},
	"rpg": {"n": "Lance-roquettes", "dmg": 100, "rate": .6, "mag": 1, "rel": 3.0, "sh": .01, "sa": 0.0, "range": 300, "ammo": "roq", "rocket": true},
	# laser de drone : gros rayon qui dure 0,9 s (dmg = dégâts par 0,1 s passé dedans), un tir toutes les ~3 s
	"laser": {"n": "Laser de drone", "dmg": 9, "hs": 1.0, "rate": 0.35, "mag": 5, "rel": 3.0, "sh": .0, "sa": 0.0, "range": 120, "ammo": "lou", "beam": true},
	"minigun": {"n": "Minigun", "dmg": 18, "hs": 1.5, "rate": 12, "mag": 100, "rel": 4.5, "sh": .055, "sa": .04, "range": 180, "ammo": "moy", "auto": true},
}
const SWORD := {"n": "Épée", "melee": true, "dmg": 20, "rate": 1.8, "range": 3.3}

static func new_weapon(t: String, r: int) -> Dictionary:
	return {"t": t, "r": r, "mag": TYPES[t].mag}

# statistiques d'un objet selon sa rareté
static func stat(it) -> Dictionary:
	if it == null: return {}
	var s: Dictionary = TYPES[it.t].duplicate()
	s.dmg = roundi(s.dmg * RAR[it.r].k)
	s.rel = s.rel * (1.0 - 0.04 * it.r)
	return s

# ---- modèles 3D (exportés de la version JS : canon vers +Z, poignée à l'origine)
static var _info := {}
static var _meshes := {}

static func info() -> Dictionary:
	if _info.is_empty():
		_info = JSON.parse_string(FileAccess.get_file_as_string("res://assets/armes/armes.json"))
	return _info

# laser récupéré sur un drone : corps sombre, deux canons, bandes bleues lumineuses (canon vers +Z)
static func _laser_model() -> Node3D:
	var g := Node3D.new()
	var dark := StandardMaterial3D.new()
	dark.albedo_color = Color("2a2d33")
	dark.metallic = 0.7
	dark.roughness = 0.35
	var glow := StandardMaterial3D.new()
	glow.albedo_color = Color.BLACK
	glow.emission_enabled = true
	glow.emission = Color(0.3, 0.85, 1.0)
	glow.emission_energy_multiplier = 4.0
	var parts := [
		[Vector3(0.07, 0.13, 0.42), Vector3(0, 0.02, 0.12), dark],
		[Vector3(0.05, 0.1, 0.08), Vector3(0, -0.07, -0.02), dark],
		[Vector3(0.075, 0.02, 0.3), Vector3(0, 0.09, 0.14), glow],
	]
	for p in parts:
		var mi := MeshInstance3D.new()
		var b := BoxMesh.new()
		b.size = p[0]
		mi.mesh = b
		mi.position = p[1]
		mi.material_override = p[2]
		g.add_child(mi)
	for s: float in [-1.0, 1.0]:
		var c := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 0.018
		cm.bottom_radius = 0.022
		cm.height = 0.3
		c.mesh = cm
		c.material_override = dark
		c.rotation.x = PI / 2
		c.position = Vector3(s * 0.03, 0.03, 0.45)
		g.add_child(c)
		var tipm := MeshInstance3D.new()
		var tm := CylinderMesh.new()
		tm.top_radius = 0.02
		tm.bottom_radius = 0.02
		tm.height = 0.02
		tipm.mesh = tm
		tipm.material_override = glow
		tipm.rotation.x = PI / 2
		tipm.position = Vector3(s * 0.03, 0.03, 0.6)
		g.add_child(tipm)
	var fl := Flash.new()
	fl.position = Vector3(0, 0.03, 0.62)
	fl.name = "Flash"
	g.add_child(fl)
	return g

static func _tex(f: String) -> Texture2D:
	return load("res://assets/armes/" + f)

static func model(k: String) -> Node3D:
	if k == "laser": return _laser_model()
	if not _meshes.has(k):
		var mesh: Mesh = load("res://assets/armes/" + k + ".obj")
		var m := StandardMaterial3D.new()
		var inf: Dictionary = info()[k]
		if k == "epee":
			var mp: Dictionary = inf.maps
			m.albedo_texture = _tex(mp.map)
			m.normal_enabled = true
			m.normal_texture = _tex(mp.normalMap)
			m.metallic = 1.0
			m.metallic_texture = _tex(mp.metalRough)
			m.metallic_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_BLUE
			m.roughness_texture = _tex(mp.metalRough)
			m.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_GREEN
			m.emission_enabled = true
			m.emission_texture = _tex(mp.emissiveMap)
			m.emission_energy_multiplier = 1.4
		elif k == "mg":
			var mp: Dictionary = inf.maps
			m.albedo_texture = _tex(mp.map)
			m.normal_enabled = true
			m.normal_texture = _tex(mp.normalMap)
			m.metallic = 1.0
			m.metallic_texture = _tex(mp.metalnessMap)
			m.roughness_texture = _tex(mp.roughnessMap)
			m.emission_enabled = true
			m.emission_texture = _tex(mp.emissiveMap)
		else:
			m.albedo_texture = _tex(inf.tex)
			m.roughness = 0.55
			m.metallic = 0.25
		mesh.surface_set_material(0, m)
		_meshes[k] = mesh
	var g := Node3D.new()
	var mi := MeshInstance3D.new()
	mi.mesh = _meshes[k]
	g.add_child(mi)
	if k != "epee":
		var tip: Array = info()[k].tip
		var fl := Flash.new()
		fl.position = Vector3(tip[0], tip[1], tip[2])
		fl.scale = Vector3.ONE * (0.6 if k == "pistol" else (1.3 if k in ["minigun", "sniper"] else 1.0))
		fl.name = "Flash"
		g.add_child(fl)
	return g
