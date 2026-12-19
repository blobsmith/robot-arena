class_name Heater
extends HardSurface
# Chauffage de survie (création originale) : on s y réchauffe pendant les nuits glaciales du niveau Difficile.
# Brûleur rougeoyant derrière des ailettes, chapeau, bouteilles de gaz, tuyaux et pancarte. Solide : on ne le traverse pas.

var coeur: StandardMaterial3D         # éclat réglé par Cold (chaud, vacillant, éteint)

func _mat(k: String) -> Material:
	match k:
		"jaune": return BuildingSkin.worn(Color("d08a1e"), 0.1, 0.5, 0.9, 0.5)
		"acier": return BuildingSkin.worn(Color("777b82"), 0.75, 0.4, 0.4, 0.4)
		"sombre": return BuildingSkin.worn(Color("2b2d31"), 0.5, 0.55, 0.5, 0.5)
		"rouge": return BuildingSkin.worn(Color("a5301f"), 0.1, 0.45, 0.7, 0.4)
		"coeur": return coeur
	return null

func _ready() -> void:
	coeur = StandardMaterial3D.new()
	coeur.albedo_color = Color("3a140a")
	coeur.emission_enabled = true
	coeur.emission = Color("ff6a1a")
	coeur.emission_energy_multiplier = 3.0
	# socle à vérins
	_box("sombre", Vector3(2.0, 0.16, 2.0), Vector3(0, 0.2, 0), Vector3.ZERO, 0.04)
	for a: float in [-1.0, 1.0]:
		for b: float in [-1.0, 1.0]:
			_cyl("acier", Vector3(a * 0.85, 0.0, b * 0.85), Vector3(a * 0.85, 0.42, b * 0.85), 0.07, 10)
			_cyl("sombre", Vector3(a * 0.85, 0.0, b * 0.85), Vector3(a * 0.85, 0.05, b * 0.85), 0.2, 14)
	# chambre basse
	_cyl("jaune", Vector3(0, 0.28, 0), Vector3(0, 0.95, 0), 0.62, 28)
	for y: float in [0.34, 0.9]: _cyl("sombre", Vector3(0, y - 0.04, 0), Vector3(0, y + 0.04, 0), 0.66, 28)
	# brûleur visible entre les ailettes
	_cyl("coeur", Vector3(0, 0.95, 0), Vector3(0, 2.25, 0), 0.30, 20)
	for i in 4: _cyl("acier", Vector3(0, 1.12 + i * 0.32, 0), Vector3(0, 1.15 + i * 0.32, 0), 0.47, 24)
	for i in 14:
		var a := i * TAU / 14
		_box("acier", Vector3(0.22, 1.32, 0.025), Vector3(cos(a) * 0.5, 1.6, sin(a) * 0.5), Vector3(0, -a, 0), 0.006)
	# chapeau et cheminée
	_cyl("jaune", Vector3(0, 2.25, 0), Vector3(0, 2.5, 0), 0.68, 28)
	_cyl("sombre", Vector3(0, 2.5, 0), Vector3(0, 2.58, 0), 0.76, 28)
	_cyl("acier", Vector3(0, 2.58, 0), Vector3(0, 2.95, 0), 0.16, 14)
	_cyl("sombre", Vector3(0, 3.0, 0), Vector3(0, 3.04, 0), 0.27, 16)
	for i in 3: _cyl("acier", Vector3(cos(i * 2.1) * 0.13, 2.9, sin(i * 2.1) * 0.13), Vector3(cos(i * 2.1) * 0.13, 3.0, sin(i * 2.1) * 0.13), 0.015, 6)
	# bouteilles de gaz, cerclées, et leurs tuyaux
	for s: float in [-1.0, 1.0]:
		var p := Vector3(s * 0.27, 0, -0.8)
		_cyl("rouge", p + Vector3(0, 0.28, 0), p + Vector3(0, 1.25, 0), 0.2, 18)
		_cyl("rouge", p + Vector3(0, 1.25, 0), p + Vector3(0, 1.33, 0), 0.13, 16)
		_cyl("acier", p + Vector3(0, 1.33, 0), p + Vector3(0, 1.5, 0), 0.05, 10)
		_cyl("acier", p + Vector3(0, 1.43, 0), Vector3(s * 0.27, 1.43, -0.58), 0.025, 8)
		_cyl("acier", Vector3(s * 0.27, 1.43, -0.58), Vector3(s * 0.27, 0.8, -0.52), 0.025, 8)
	_box("sombre", Vector3(0.98, 0.06, 0.44), Vector3(0, 0.95, -0.8), Vector3.ZERO, 0.015)
	# coffret de commande et pancarte
	_box("sombre", Vector3(0.5, 0.4, 0.14), Vector3(0, 0.62, 0.66), Vector3.ZERO, 0.03)
	_cyl("acier", Vector3(-0.12, 0.55, 0.72), Vector3(-0.12, 0.55, 0.77), 0.045, 14)
	_cyl("coeur", Vector3(0.12, 0.55, 0.72), Vector3(0.12, 0.55, 0.75), 0.03, 12)
	_finish()
	var l := Label3D.new()
	l.text = "CHAUFFAGE"
	l.font_size = 40
	l.pixel_size = 0.0021
	l.modulate = Color("ffcf8a")
	l.outline_size = 0
	l.position = Vector3(0, 0.73, 0.735)
	add_child(l)
	for e: Array in [[0.7, 2.6, Vector3(0, 1.3, 0)], [0.5, 1.4, Vector3(0, 0.7, -0.6)]]:
		var cs := CollisionShape3D.new()
		var sh := CylinderShape3D.new()
		sh.radius = e[0]
		sh.height = e[1]
		cs.shape = sh
		cs.position = e[2]
		add_child(cs)
