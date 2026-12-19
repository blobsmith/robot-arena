class_name MineTruck
extends HardSurface
# Tombereau de la mine (création originale) : tout est construit ici, puis fondu en un seul maillage, une surface par matière.
# L avant regarde vers +Z.

func _ready() -> void:
	_chassis()
	_cab()
	_bed()
	for sx: float in [-1.0, 1.0]:
		_wheel(Vector3(sx * 1.85, 1.25, 2.35), sx, 0.95)
		_wheel(Vector3(sx * 1.75, 1.25, -2.1), sx, 1.2)
	_finish()
	var load_ := MeshInstance3D.new()
	load_.mesh = heap(1.75, 1.15, 5)
	load_.material_override = ore_material()
	load_.scale = Vector3(1, 1, 1.25)
	load_.position = Vector3(0, 3.85, -1.2)
	add_child(load_)
	for sx: float in [-1.0, 1.0]:
		var l := Label3D.new()
		l.text = "T-12"
		l.font_size = 96
		l.pixel_size = 0.006
		l.outline_size = 0
		l.modulate = Color("20211f")
		l.shaded = true
		l.position = Vector3(sx * 2.225, 3.85, -1.1)
		l.rotation.y = sx * PI / 2
		add_child(l)
	for e: Array in [[Vector3(4.8, 2.6, 7.6), Vector3(0, 1.5, 0.1)], [Vector3(4.1, 2.2, 5.0), Vector3(0, 3.8, -1.2)], [Vector3(4.2, 2.2, 2.4), Vector3(0, 3.95, 2.6)]]:
		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = e[0]
		cs.shape = bs
		cs.position = e[1]
		add_child(cs)

func _mat(k: String) -> Material:
	match k:
		"jaune": return BuildingSkin.worn(Color("d99a1c"), 0.1, 0.45, 1.0, 0.6)
		"sombre": return BuildingSkin.worn(Color("2c2e32"), 0.35, 0.5, 0.8, 0.6)
		"acier": return BuildingSkin.worn(Color("9a9da2"), 0.85, 0.3, 0.3, 0.3)
		"pneu": return BuildingSkin.worn(Color("1b1b1c"), 0.0, 0.85, 0.0, 1.0)
		"vitre": return BuildingSkin.worn(Color("0b1216"), 0.0, 0.1, 0.0, 0.25)
	var m := StandardMaterial3D.new()
	m.albedo_color = Color("fff0cf") if k == "phare" else (Color("ff8a1a") if k == "gyro" else Color("ff2a18"))
	m.emission_enabled = true
	m.emission = m.albedo_color
	m.emission_energy_multiplier = 2.5
	return m

# ---------------- pièces
func _chassis() -> void:
	for sx: float in [-1.0, 1.0]:
		_box("sombre", Vector3(0.4, 0.6, 7.2), Vector3(sx * 0.75, 1.55, 0))
		_cyl("acier", Vector3(sx * 0.5, 1.6, 0.9), Vector3(sx * 0.5, 2.75, -0.6), 0.16)      # vérins de la benne
		_cyl("sombre", Vector3(sx * 0.5, 1.5, 1.05), Vector3(sx * 0.5, 2.2, 0.12), 0.23)
		_cyl("sombre", Vector3(sx * 1.45, 1.45, -0.6), Vector3(sx * 1.45, 1.45, 0.85), 0.46, 24)   # réservoirs
		for z: float in [-0.35, 0.6]: _cyl("acier", Vector3(sx * 1.45, 1.45, z - 0.04), Vector3(sx * 1.45, 1.45, z + 0.04), 0.48, 24)
		_box("sombre", Vector3(1.2, 1.0, 0.06), Vector3(sx * 1.75, 1.55, -3.5), Vector3(0.12, 0, 0))   # bavettes
		_box("rouge", Vector3(0.3, 0.14, 0.06), Vector3(sx * 0.75, 1.7, -3.63))
		_box("phare", Vector3(0.42, 0.24, 0.06), Vector3(sx * 1.55, 1.42, 4.0))
		_box("sombre", Vector3(0.54, 0.36, 0.1), Vector3(sx * 1.55, 1.42, 3.95))
		_cyl("sombre", Vector3(sx * 1.3, 1.5, 2.35), Vector3(sx * 1.3, 2.9, 2.35), 0.2)       # suspension avant
	for z: float in [-3.4, -2.1, 0.9, 2.35]: _box("sombre", Vector3(1.5, 0.4, 0.4), Vector3(0, 1.5, z))
	for z: float in [-2.1, 2.35]: _cyl("sombre", Vector3(-1.6, 1.25, z), Vector3(1.6, 1.25, z), 0.26)
	_box("jaune", Vector3(4.3, 0.7, 0.4), Vector3(0, 1.35, 3.75))             # pare-chocs
	_box("sombre", Vector3(4.4, 0.16, 0.5), Vector3(0, 0.98, 3.75))
	_box("jaune", Vector3(2.2, 1.5, 1.7), Vector3(0, 2.4, 2.95))              # capot
	_box("sombre", Vector3(1.8, 1.15, 0.1), Vector3(0, 2.42, 3.8))
	for i in 9: _box("acier", Vector3(1.66, 0.05, 0.1), Vector3(0, 1.96 + i * 0.115, 3.86), Vector3(0.5, 0, 0))
	for sx: float in [-1.0, 1.0]: _box("jaune", Vector3(0.1, 1.2, 0.18), Vector3(sx * 0.92, 2.42, 3.85))

func _cab() -> void:
	_box("sombre", Vector3(4.4, 0.14, 2.4), Vector3(0, 3.2, 2.75))            # plateforme
	_box("jaune", Vector3(4.46, 0.2, 0.12), Vector3(0, 3.2, 3.97))
	for sx: float in [-1.0, 1.0]:
		_box("jaune", Vector3(0.12, 0.2, 2.4), Vector3(sx * 2.2, 3.2, 2.75))
		_box("jaune", Vector3(1.0, 0.1, 0.75), Vector3(sx * 1.72, 2.95, 1.3), Vector3(-0.75, 0, 0))   # ailes
	var c := Vector3(-0.95, 0, 2.7)
	_box("jaune", Vector3(1.9, 0.65, 1.6), c + Vector3(0, 3.58, 0))
	_box("vitre", Vector3(1.78, 0.72, 1.48), c + Vector3(0, 4.2, 0), Vector3.ZERO, 0.02)
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]: _box("jaune", Vector3(0.14, 0.76, 0.14), c + Vector3(sx * 0.88, 4.2, sz * 0.73))
	_box("jaune", Vector3(0.09, 0.74, 0.1), c + Vector3(-0.9, 4.2, 0.1))
	_box("jaune", Vector3(2.06, 0.14, 1.8), c + Vector3(0, 4.62, 0.05))
	_box("acier", Vector3(0.05, 0.05, 0.26), c + Vector3(-0.98, 3.75, -0.35))   # poignée
	_cyl("sombre", c + Vector3(-0.3, 3.95, 0.79), c + Vector3(0.25, 4.4, 0.79), 0.018, 6)   # essuie-glace
	for x: float in [0.45, 1.05]:                                                # filtres à air
		_cyl("jaune", Vector3(x, 3.27, 2.2), Vector3(x, 4.1, 2.2), 0.26, 20)
		_cyl("sombre", Vector3(x, 4.1, 2.2), Vector3(x, 4.28, 2.2), 0.31, 20)
	_box("jaune", Vector3(0.6, 0.85, 1.1), Vector3(1.75, 3.69, 2.2))
	for i in 5: _box("sombre", Vector3(0.04, 0.05, 0.8), Vector3(2.06, 3.5 + i * 0.12, 2.2))
	# rambardes
	for h: float in [3.75, 4.2]:
		_cyl("jaune", Vector3(0.1, h, 3.9), Vector3(2.15, h, 3.9), 0.03, 8)
		_cyl("jaune", Vector3(2.15, h, 3.9), Vector3(2.15, h, 2.85), 0.03, 8)
	for p: Vector2 in [Vector2(0.1, 3.9), Vector2(1.1, 3.9), Vector2(2.15, 3.9), Vector2(2.15, 2.85)]:
		_cyl("jaune", Vector3(p.x, 3.25, p.y), Vector3(p.x, 4.2, p.y), 0.03, 8)
	# échelle
	for sx: float in [-1.0, 1.0]: _cyl("jaune", Vector3(-1.2 + sx * 0.24, 0.6, 4.2), Vector3(-1.2 + sx * 0.24, 3.75, 4.0), 0.03, 8)
	for i in 8: _cyl("acier", Vector3(-1.44, 0.75 + i * 0.33, 4.19 - i * 0.021), Vector3(-0.96, 0.75 + i * 0.33, 4.19 - i * 0.021), 0.022, 8)
	# rétroviseurs
	for sx: float in [-1.0, 1.0]:
		_cyl("sombre", Vector3(sx * 2.15, 3.3, 3.85), Vector3(sx * 2.4, 4.0, 4.0), 0.025, 6)
		_box("sombre", Vector3(0.3, 0.5, 0.08), Vector3(sx * 2.42, 4.15, 4.0))
	# échappements
	for x: float in [0.2, 1.45]:
		_cyl("sombre", Vector3(x, 3.2, 1.65), Vector3(x, 4.55, 1.65), 0.1, 14)

func _bed() -> void:
	_box("jaune", Vector3(3.9, 0.2, 4.7), Vector3(0, 2.98, -1.25), Vector3(0.12, 0, 0))
	for z: float in [-3.0, -1.9, -0.8, 0.3]: _box("sombre", Vector3(3.6, 0.2, 0.2), Vector3(0, 2.83 - z * 0.12 - 0.15, z))
	var prof := PackedVector2Array([Vector2(-3.7, 3.25), Vector2(1.1, 2.68), Vector2(1.3, 4.85), Vector2(-3.4, 4.6)])
	for sx: float in [-1.0, 1.0]:
		_slab("jaune", prof, sx * 1.95, 0.16)
		for i in 6:
			var z := -3.35 + i * 0.9
			_box("jaune", Vector3(0.2, 1.75, 0.2), Vector3(sx * 2.08, 3.82 - z * 0.03, z))
		_box("jaune", Vector3(0.3, 0.2, 4.85), Vector3(sx * 2.0, 4.74, -1.05), Vector3(-0.053, 0, 0))
		_box("jaune", Vector3(0.28, 0.18, 4.8), Vector3(sx * 2.04, 2.97, -1.28), Vector3(0.118, 0, 0))
	for sx: float in [-1.0, 1.0]: _box("jaune", Vector3(0.06, 0.8, 1.7), Vector3(sx * 2.19, 3.85, -1.1))     # plaque du numéro
	_box("jaune", Vector3(3.9, 2.15, 0.16), Vector3(0, 3.8, 1.2), Vector3(0.09, 0, 0))
	_box("jaune", Vector3(4.2, 0.14, 2.9), Vector3(0, 4.97, 2.55), Vector3(-0.04, 0, 0))     # casquette au-dessus de la cabine
	for x: float in [-1.6, -0.55, 0.55, 1.6]: _box("jaune", Vector3(0.16, 0.14, 2.8), Vector3(x, 5.1, 2.55), Vector3(-0.04, 0, 0))
	_box("jaune", Vector3(4.24, 0.26, 0.14), Vector3(0, 5.05, 4.0))
	for sx: float in [-1.0, 1.0]: _box("gyro", Vector3(0.18, 0.16, 0.18), Vector3(sx * 1.9, 5.25, 3.9))

func _wheel(c: Vector3, sx: float, w: float) -> void:
	var h := w / 2
	var R := 1.25
	_lathe("pneu", c, [Vector2(-h * 0.8, 0.62), Vector2(-h, 0.8), Vector2(-h, 1.02), Vector2(-h * 0.82, R - 0.09), Vector2(h * 0.82, R - 0.09), Vector2(h, 1.02), Vector2(h, 0.8), Vector2(h * 0.8, 0.62)], 40)
	for i in 26:                      # crampons en chevrons
		for s: float in [-1.0, 1.0]:
			var a := (i + (0.5 if s > 0 else 0.0)) * TAU / 26
			var t := Transform3D(Basis(Vector3.RIGHT, a), c) * Transform3D(Basis(Vector3.UP, s * 0.45), Vector3(s * w * 0.23, R - 0.11, 0))
			_xbox("pneu", Vector3(w * 0.46, 0.22, 0.15), t, 0.025)
	# jante creuse et moyeu, côté extérieur
	var o := sx * h
	_lathe("jaune", c, [Vector2(o * 0.86, 0.66), Vector2(o * 0.98, 0.64), Vector2(o * 0.96, 0.57), Vector2(o * 0.5, 0.5), Vector2(o * 0.45, 0.26), Vector2(o * 0.8, 0.22), Vector2(o * 0.84, 0.0)], 32)
	for i in 10:
		var b := i * TAU / 10
		var q := c + Vector3(o * 0.46, cos(b) * 0.39, sin(b) * 0.39)
		_cyl("acier", q, q + Vector3(sx * 0.07, 0, 0), 0.035, 6)
