class_name Hold
extends HardSurface
# Soute de chargement (création originale) : sas blindé posé sur la dalle, puits éclairé où l on dépose la boîte,
# couvercle à charnières et vérins. Le couvercle (lid) tourne autour de x : 0 fermé, -1.9 ouvert.

const R := 0.95          # demi-largeur
const H := 1.05
const T := 0.58          # demi-largeur du puits
var lid: Node3D
var _lueur: StandardMaterial3D

func _mat(k: String) -> Material:
	match k:
		"coque": return BuildingSkin.worn(Color("c9c6bd"), 0.1, 0.5, 0.9, 0.5)
		"orange": return BuildingSkin.worn(Color("cf5a22"), 0.1, 0.5, 0.9, 0.4)
		"sombre": return BuildingSkin.worn(Color("2b2d31"), 0.5, 0.5, 0.5, 0.4)
		"acier": return BuildingSkin.worn(Color("7c8087"), 0.8, 0.35, 0.4, 0.3)
		"jaune": return BuildingSkin.worn(Color("d39a1c"), 0.1, 0.5, 0.8, 0.4)
		"lueur": return _lueur
	return null

func _ready() -> void:
	_lueur = StandardMaterial3D.new()
	_lueur.albedo_color = Color("9fe8ff")
	_lueur.emission_enabled = true
	_lueur.emission = Color("5fd0ff")
	_lueur.emission_energy_multiplier = 3.0
	_box("sombre", Vector3(2.2, 0.14, 2.2), Vector3(0, 0.07, 0), Vector3.ZERO, 0.04)
	# quatre parois épaisses autour du puits
	var e := R - T
	var m := (R + T) / 2
	for s: float in [-1.0, 1.0]:
		_box("coque", Vector3(R * 2, H - 0.22, e), Vector3(0, 0.12 + (H - 0.22) / 2, s * m), Vector3.ZERO, 0.04)
		_box("coque", Vector3(e, H - 0.22, T * 2), Vector3(s * m, 0.12 + (H - 0.22) / 2, 0), Vector3.ZERO, 0.02)
		# cadre du haut, joint et bandes lumineuses dans le puits
		_box("acier", Vector3(R * 2 + 0.04, 0.12, e), Vector3(0, H - 0.06, s * m), Vector3.ZERO, 0.02)
		_box("acier", Vector3(e, 0.12, T * 2), Vector3(s * m, H - 0.06, 0), Vector3.ZERO, 0.02)
		_box("lueur", Vector3(0.9, 0.035, 0.02), Vector3(0, 0.8, s * (T - 0.005)), Vector3.ZERO, 0.004)
		_box("lueur", Vector3(0.02, 0.035, 0.9), Vector3(s * (T - 0.005), 0.8, 0), Vector3.ZERO, 0.004)
		# montants d angle, panneaux vissés et poignées
		for z: float in [-1.0, 1.0]:
			_box("orange", Vector3(0.2, H - 0.1, 0.2), Vector3(s * (R - 0.04), H / 2, z * (R - 0.04)), Vector3.ZERO, 0.05)
		_box("sombre", Vector3(0.05, 0.5, 1.15), Vector3(s * (R + 0.01), 0.55, 0), Vector3.ZERO, 0.015)
		for i in 5: _box("acier", Vector3(0.03, 0.035, 0.95), Vector3(s * (R + 0.045), 0.39 + i * 0.08, 0), Vector3(0, 0, s * 0.5), 0.005)
		# vérins du couvercle
		_cyl("sombre", Vector3(s * (R + 0.1), 0.25, -0.5), Vector3(s * (R + 0.1), 0.78, -0.72), 0.055, 12)
		_cyl("acier", Vector3(s * (R + 0.1), 0.78, -0.72), Vector3(s * (R + 0.1), 1.08, -0.84), 0.03, 10)
		_cyl("acier", Vector3(s * 0.62, H + 0.03, -0.8), Vector3(s * 0.28, H + 0.03, -0.8), 0.07, 14)
	_box("sombre", Vector3(T * 2, 0.05, T * 2), Vector3(0, 0.2, 0), Vector3.ZERO, 0.0)
	_box("acier", Vector3(0.8, 0.04, 0.8), Vector3(0, 0.24, 0), Vector3.ZERO, 0.01)
	# façade : plaque, voyants et bande de danger
	_box("sombre", Vector3(1.2, 0.36, 0.05), Vector3(0, 0.66, R + 0.01), Vector3.ZERO, 0.015)
	for i in 7: _box("jaune" if i % 2 == 0 else "sombre", Vector3(0.2, 0.12, 0.03), Vector3(-0.6 + i * 0.2, 0.3, R + 0.01), Vector3.ZERO, 0.004)
	for i in 3: _box("lueur", Vector3(0.07, 0.035, 0.03), Vector3(0.36 + i * 0.1, 0.54, R + 0.035), Vector3.ZERO, 0.006)
	# gaines vers le sol de la dalle
	for x: float in [-0.35, 0.0, 0.35]:
		_cyl("sombre", Vector3(x, 0.45, -R), Vector3(x, 0.45, -R - 0.2), 0.06, 10)
		_cyl("sombre", Vector3(x, 0.5, -R - 0.2), Vector3(x, 0.0, -R - 0.2), 0.06, 10)
	_finish()
	# couvercle
	lid = Node3D.new()
	lid.position = Vector3(0, H + 0.03, -0.8)
	add_child(lid)
	_box("coque", Vector3(1.56, 0.1, 1.56), Vector3(0, 0.05, 0.84), Vector3.ZERO, 0.035)
	_box("sombre", Vector3(1.1, 0.06, 1.1), Vector3(0, -0.01, 0.84), Vector3.ZERO, 0.01)
	_box("orange", Vector3(1.2, 0.05, 1.2), Vector3(0, 0.115, 0.84), Vector3.ZERO, 0.02)
	for s: float in [-1.0, 1.0]:
		_box("acier", Vector3(0.08, 0.07, 1.4), Vector3(s * 0.4, 0.16, 0.84), Vector3.ZERO, 0.015)
		_box("acier", Vector3(0.06, 0.1, 0.06), Vector3(s * 0.22, 0.18, 1.42), Vector3.ZERO, 0.01)
		_box("sombre", Vector3(0.18, 0.1, 0.16), Vector3(s * 0.62, 0.02, 1.6), Vector3.ZERO, 0.02)
	_cyl("sombre", Vector3(-0.25, 0.24, 1.42), Vector3(0.25, 0.24, 1.42), 0.025, 10)
	var mi := MeshInstance3D.new()
	mi.mesh = _mesh()
	mi.layers |= BuildingSkin.LAYER
	lid.add_child(mi)
	var l := Label3D.new()
	l.text = "SOUTE"
	l.font_size = 64
	l.pixel_size = 0.0032
	l.modulate = Color("ffd9a0")
	l.outline_size = 0
	l.position = Vector3(-0.1, 0.69, R + 0.04)
	add_child(l)
	var o := OmniLight3D.new()
	o.light_color = Color("7fdcff")
	o.light_energy = 1.2
	o.omni_range = 1.6
	o.position = Vector3(0, 0.8, 0)
	add_child(o)
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(R * 2, H, R * 2)
	cs.shape = bs
	cs.position.y = H / 2
	add_child(cs)
