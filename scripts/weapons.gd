class_name Weapons
# Caractéristiques des armes (identiques à la version JavaScript : TYPES, RAR, AMMO) et modèles 3D.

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

# puissance visuelle du tir : taille de la flamme, de la balle, de sa lumière et de l impact
const FEU := {"pistol": 0.75, "smg": 0.8, "ar": 1.0, "mg": 1.35, "pump": 0.75, "sniper": 2.0, "rpg": 1.8, "laser": 1.2, "minigun": 1.8}

# taille des armes tenues par les robots (1 = taille réelle du modèle) : grosses, mais à la mesure du robot
const TAILLE := {"pistol": 2.5, "smg": 2.1, "ar": 2.15, "mg": 1.7, "pump": 1.9, "sniper": 1.65, "rpg": 1.85, "laser": 2.1, "minigun": 1.9}

static func new_weapon(t: String, r: int) -> Dictionary:
	return {"t": t, "r": r, "mag": TYPES[t].mag}

# statistiques d'un objet selon sa rareté
static func stat(it) -> Dictionary:
	if it == null: return {}
	var s: Dictionary = TYPES[it.t].duplicate()
	s.dmg = roundi(s.dmg * RAR[it.r].k)
	s.rel = s.rel * (1.0 - 0.04 * it.r)
	return s

# ---- modèles 3D (construits par ArmeModele : canon vers +Z, poignée à l origine)
# dessous de l arme là où la main gauche la tient (taille 1)
static func prise(k: String) -> Vector3:
	return ArmeModele.POINTS[k].prise

# milieu du chargeur (taille 1)
static func chargeur(k: String) -> Vector3:
	return ArmeModele.POINTS[k].mag

# ech = échelle (le bout du canon suit) ; enfants : Corps, Mag (s il se retire), Rotor (minigun), Flash
static func model(k: String, ech := 1.0) -> Node3D:
	var g := Node3D.new()
	var d := ArmeModele.maillages(k)
	for n: String in ["corps", "mag", "rotor"]:
		if d[n] == null: continue
		var mi := MeshInstance3D.new()
		mi.name = n.capitalize()
		mi.mesh = d[n]
		mi.scale = Vector3.ONE * ech
		if n == "rotor": mi.position = ArmeModele.AXE_ROTOR * ech
		g.add_child(mi)
	var fl := Flash.new()
	fl.position = ArmeModele.POINTS[k].tip * ech
	fl.force = FEU.get(k, 1.0) * (1.6 if k == "pump" else 1.0) * (1.2 if ech > 1.0 else 1.0)
	fl.rafale = k == "minigun"
	fl.name = "Flash"
	g.add_child(fl)
	return g
