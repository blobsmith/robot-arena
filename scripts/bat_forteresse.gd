class_name BatForteresse
extends BaseLunaire
# Forteresse de commandement : deux ailes à contreforts, un bloc central avec un hall ouvert à l avant (+Z),
# et une tour de contrôle octogonale à coupole vitrée. 66 m de large, 48 m de haut avec les antennes.

const HA := 5.4          # hauteur des ailes
const HC := 7.4          # hauteur du bloc central
const AILE := [Vector2(-12.2, -1.5), Vector2(12.2, -1.5), Vector2(11.9, 0.6), Vector2(10.7, HA), Vector2(-10.7, HA), Vector2(-11.9, 0.6)]
const HALL := 4.6        # demi-largeur du hall
const HALL_H := 5.0

func _mat(k: String) -> Material:
	match k:
		"tour": return _panneau("858786", Vector2(1.9, 2.6), 0.2, 0.55)
		"couronne": return _panneau("8f9190", Vector2(2.36, 1.3), 0.25, 0.5, 7.5)
	return super(k)

func _ready() -> void:
	portee = 190.0
	for s: float in [-1.0, 1.0]: _aile(s)
	_centre()
	_tour()
	_toit_gauche()
	_toit_droit()
	_module()
	_conduites()
	_eclairage()
	_finish()

# éclairage des façades (voir BaseLunaire._applique)
func _eclairage() -> void:
	_applique(Vector3(13.55, 4.75, 11.05), Vector3(0, 0, 1))
	_applique(Vector3(21.6, 4.75, 11.05), Vector3(0, 0, 1))
	_applique(Vector3(-13.55, 4.75, 11.05), Vector3(0, 0, 1))
	_applique(Vector3(13.25, 4.75, -11), Vector3(0, 0, -1))
	_applique(Vector3(-13.25, 4.75, -11), Vector3(0, 0, -1))
	_applique(Vector3(-21.1, 4.75, -11), Vector3(0, 0, -1))
	# la tour, éclairée depuis les toits
	_projecteur(Vector3(9.5, 5.4, 8), Vector3(4.5, 20, 3))
	_projecteur(Vector3(-9.5, 5.4, 8), Vector3(-4.5, 20, 3))
	_projecteur(Vector3(-9.5, 5.4, -8), Vector3(-4.5, 20, -3))
	_projecteur(Vector3(9.5, 5.4, -8), Vector3(4.5, 20, -3))

func _aile(s: float) -> void:
	var x := s * 20.5
	_ext("beton", AILE, _long_x(x), 25.0, 0.15)
	_solide_ext(AILE, _long_x(x), 25.0)
	# contreforts, panneaux et aérations entre eux
	for i in 7:
		var xi := s * (9.6 + i * 3.75)
		for z: float in [-1.0, 1.0]:
			var p := [Vector2(z * 10.4, -1.5), Vector2(z * 13.1, -1.5), Vector2(z * 13.0, 0.7), Vector2(z * 11.5, HA + 0.35), Vector2(z * 10.4, HA + 0.35)]
			_ext("nervure", p, _long_x(xi), 0.85, 0.1)
			if i == 6: continue
			var xm := xi + s * 1.875
			var pente := atan2(1.2, HA - 0.6)
			var t := Transform3D(Basis.from_euler(Vector3(-z * pente, 0, 0)), Vector3(xm, 2.9, z * 11.32))
			_xbox("fonce", Vector3(2.5, 2.6, 0.16), t, 0.05)
			_xbox("clair", Vector3(2.2, 1.0, 0.2), t.translated_local(Vector3(0, 0.62, z * 0.05)), 0.05)
			if i % 3 == 1:
				for k in 5: _xbox("noir", Vector3(2.0, 0.07, 0.2), t.translated_local(Vector3(0, -0.9 + k * 0.2, z * 0.06)), 0.015)
			elif i % 3 == 2:
				_xbox("vitre", Vector3(1.9, 0.5, 0.2), t.translated_local(Vector3(0, -0.55, z * 0.05)), 0.05)
			else:
				_xbox("titane", Vector3(0.9, 0.9, 0.3), t.translated_local(Vector3(-0.5, -0.5, z * 0.05)), 0.05)
				_xbox("orange", Vector3(0.3, 0.06, 0.06), t.translated_local(Vector3(0.6, -0.3, z * 0.12)), 0.01)
	# acrotère, bandeau et bout de l aile
	for z: float in [-1.0, 1.0]:
		_box("clair", Vector3(25.0, 0.7, 0.55), Vector3(x, HA + 0.3, z * 10.4), Vector3.ZERO, 0.08)
		_box("jaune", Vector3(25.0, 0.1, 0.06), Vector3(x, HA + 0.1, z * 10.7), Vector3.ZERO, 0.01)
	_box("clair", Vector3(0.55, 0.7, 21.3), Vector3(s * 32.8, HA + 0.3, 0), Vector3.ZERO, 0.08)
	for i in 4:
		var zz := -8.4 + i * 5.6
		_ext("nervure", [Vector2(32.6, -1.5), Vector2(34.6, -1.5), Vector2(34.4, 0.7), Vector2(33.2, HA + 0.35), Vector2(32.6, HA + 0.35)],
			Transform3D(Basis(Vector3(s, 0, 0), Vector3.UP, Vector3.BACK), Vector3(0, 0, zz)), 0.85, 0.1)
		if i < 3: _aeration(Vector3(s * 33.05, 2.6, zz + 2.8), 2.6, 1.6, Vector3(s, 0, 0))
	# trappes et gaines sur le toit
	var g := RandomNumberGenerator.new()
	g.seed = 5 if s > 0 else 9
	for i in 16:
		var p := Vector3(s * g.randf_range(10.5, 31.5), HA, (1.0 if i % 2 else -1.0) * g.randf_range(8.6, 9.5))
		var q := Vector3(g.randf_range(0.7, 1.6), g.randf_range(0.2, 0.6), g.randf_range(0.6, 1.1))
		_box(["titane", "fonce", "clair"][i % 3], q, p + Vector3(0, q.y / 2, 0), Vector3.ZERO, 0.05)
	_coude("acier", [Vector3(s * 10, HA + 0.35, 0.2), Vector3(s * 31, HA + 0.35, 0.2)], 0.2)
	_coude("acier", [Vector3(s * 10, HA + 0.3, -0.35), Vector3(s * 26, HA + 0.3, -0.35), Vector3(s * 26, HA + 0.3, -7.5)], 0.14)

func _centre() -> void:
	# bloc arrière plein, puis les deux piliers et le toit du hall
	var ar := [Vector2(-16.6, -1.5), Vector2(1.0, -1.5), Vector2(1.0, HC), Vector2(-14.6, HC), Vector2(-16.2, 0.8)]
	_ext("beton", ar, _long_x(0), 17.4, 0.2)
	_solide_ext(ar, _long_x(0), 17.4)
	var av := [Vector2(0.8, -1.5), Vector2(17.4, -1.5), Vector2(17.0, 0.8), Vector2(14.2, HC), Vector2(0.8, HC)]
	for s: float in [-1.0, 1.0]:
		_ext("beton", av, _long_x(s * 6.6), 4.1, 0.2)
		_solide_ext(av, _long_x(s * 6.6), 4.1)
		# joues biaisées de l entrée
		var j := [Vector2(13.0, -1.5), Vector2(19.2, -1.5), Vector2(18.9, 0.7), Vector2(15.2, HC + 0.5), Vector2(13.0, HC + 0.5)]
		_ext("clair", j, _long_x(s * 5.2), 1.3, 0.14)
		_solide_ext(j, _long_x(s * 5.2), 1.3)
		_ext("clair", [Vector2(12.0, -1.5), Vector2(18.2, -1.5), Vector2(15.0, HC + 0.3), Vector2(12.0, HC + 0.3)], _long_x(s * 8.6), 0.9, 0.12)
		_box("danger", Vector3(0.12, 1.2, 1.7), Vector3(s * 4.52, 0.95, 17.2), Vector3.ZERO, 0.02)
		_box("orange", Vector3(0.35, 0.35, 0.2), Vector3(s * 5.2, 3.6, 17.55), Vector3(-0.47, 0, 0), 0.05)
		_lumiere(Vector3(s * 5.2, 3.6, 18.6), Color("ffa040"), 6.0, 1.2)
	var toit := [Vector2(0.8, HALL_H), Vector2(15.6, HALL_H), Vector2(14.6, HC), Vector2(0.8, HC)]
	_ext("beton", toit, _long_x(0), 9.3, 0.1)
	_solide_ext(toit, _long_x(0), 9.3)
	_ext("clair", [Vector2(13.4, HALL_H - 0.25), Vector2(16.6, HALL_H - 0.25), Vector2(15.3, HC + 0.5), Vector2(13.4, HC + 0.5)], _long_x(0), 9.2, 0.12)
	_box("cyan", Vector3(7.6, 0.12, 0.08), Vector3(0, HALL_H + 0.35, 16.36), Vector3(-0.48, 0, 0), 0.02)
	# hall : sol, arceaux éclairés, porte blindée au fond
	_box("grille", Vector3(HALL * 2, 0.5, 17.4), Vector3(0, -0.05, 9.2), Vector3.ZERO, 0.03)
	_solide(Vector3(HALL * 2, 0.5, 17.4), Vector3(0, -0.05, 9.2))
	for s: float in [-1.0, 1.0]:
		_ext("fonce", [Vector2(s * HALL, 0), Vector2(s * (HALL - 0.25), 0), Vector2(s * (HALL - 0.25), 3.3), Vector2(s * (HALL - 1.3), HALL_H), Vector2(s * HALL, HALL_H)], _tr(Vector3(0, 0, 8.2)), 14.0, 0.02)
		_box("cyan", Vector3(0.06, 0.08, 13.0), Vector3(s * (HALL - 0.28), 1.1, 8.0), Vector3.ZERO, 0.01)
	for i in 5:
		var z := 2.6 + i * 2.9
		for s: float in [-1.0, 1.0]:
			_box("titane", Vector3(0.4, 3.3, 0.55), Vector3(s * (HALL - 0.4), 1.75, z), Vector3.ZERO, 0.05)
			_xbox("titane", Vector3(0.4, 2.2, 0.55), _tr(Vector3(s * (HALL - 0.98), 4.05, z), Vector3(0, 0, s * 0.56)), 0.05)
			_box("blanche", Vector3(0.05, 1.4, 0.12), Vector3(s * (HALL - 0.62), 2.2, z), Vector3.ZERO, 0.01)
		_box("titane", Vector3(6.6, 0.35, 0.55), Vector3(0, HALL_H - 0.2, z), Vector3.ZERO, 0.05)
		_box("blanche", Vector3(2.4, 0.05, 0.16), Vector3(0, HALL_H - 0.4, z), Vector3.ZERO, 0.01)
	_box("titane", Vector3(8.4, HALL_H, 0.3), Vector3(0, HALL_H / 2, 1.2), Vector3.ZERO, 0.04)
	for s: float in [-1.0, 1.0]:
		_box("clair", Vector3(2.9, 4.1, 0.25), Vector3(s * 1.5, 2.2, 1.45), Vector3.ZERO, 0.1)
		_box("danger", Vector3(0.3, 4.0, 0.06), Vector3(s * 0.25, 2.2, 1.59), Vector3.ZERO, 0.01)
		_box("noir", Vector3(1.3, 0.5, 0.06), Vector3(s * 1.7, 3.2, 1.59), Vector3.ZERO, 0.03)
	_lumiere(Vector3(0, 4.0, 5.0), Color("9fe4f2"), 11.0, 2.2)
	_lumiere(Vector3(0, 4.0, 12.5), Color("bfeaf5"), 10.0, 1.6)
	# rampe d accès
	var r := [Vector2(17.6, -1.5), Vector2(24.0, -1.5), Vector2(24.0, 0.02), Vector2(17.8, 0.2), Vector2(17.6, 0.2)]
	_ext("grille", r, _long_x(0), 9.0, 0.04)
	_solide_ext(r, _long_x(0), 9.0)
	for s: float in [-1.0, 1.0]:
		_xbox("danger", Vector3(0.45, 0.16, 6.4), _tr(Vector3(s * 4.6, 0.14, 20.9), Vector3(0.029, 0, 0)), 0.03)
	# toit du bloc central
	for s: float in [-1.0, 1.0]:
		_box("clair", Vector3(0.6, 0.7, 28.6), Vector3(s * 8.4, HC + 0.3, 0), Vector3.ZERO, 0.08)
		for z: float in [-12.0, 11.8]:
			_serre_plate(Vector3(s * 6.0, HC, z))
			_box("vitre", Vector3(1.9, 0.12, 1.9), Vector3(s * 3.0, HC + 0.12, z), Vector3.ZERO, 0.04)
			_box("fonce", Vector3(2.2, 0.16, 2.2), Vector3(s * 3.0, HC + 0.06, z), Vector3.ZERO, 0.04)
	_box("clair", Vector3(17.0, 0.7, 0.6), Vector3(0, HC + 0.3, -14.4), Vector3.ZERO, 0.08)

func _serre_plate(p: Vector3) -> void:      # groupe technique à ventilateur
	_box("titane", Vector3(2.4, 0.9, 2.4), p + Vector3(0, 0.45, 0), Vector3.ZERO, 0.1)
	_revol("noir", [Vector2(0.95, 0.9), Vector2(0.95, 1.05), Vector2(0.8, 1.05), Vector2(0.8, 0.93), Vector2(0, 0.93)], 28, _tr(p))
	for i in 6: _xbox("acier", Vector3(0.22, 0.03, 0.75), Transform3D(Basis(Vector3.UP, i * TAU / 6) * Basis(Vector3.BACK, 0.4), p + Vector3(sin(i * TAU / 6) * 0.42, 0.98, cos(i * TAU / 6) * 0.42)), 0.01)

func _tour() -> void:
	# quatre jambes de force en diagonale
	for i in 4:
		var t := _radial(PI / 4 + i * PI / 2)
		for e: Array in [[Vector2(3.5, HC - 0.3), Vector2(11.4, HC - 0.3), Vector2(11.4, HC + 1.0), Vector2(6.7, 17.0), Vector2(3.5, 17.0)],
				[Vector2(3.5, 16.9), Vector2(6.7, 16.9), Vector2(5.4, 24.5), Vector2(3.5, 24.5)]]:
			_ext("nervure", e, t, 1.7, 0.14)
			_solide_ext(e, t, 1.7)
		_xbox("jaune", Vector3(0.24, 0.8, 1.82), t.translated_local(Vector3(7.44, 15.6, 0)) * Transform3D(Basis(Vector3.BACK, 0.5), Vector3.ZERO), 0.05)
		_cyl("titane", t * Vector3(9.9, HC + 1.6, -1.0), t * Vector3(9.9, HC + 1.6, 1.0), 0.45, 20)
		# faces nues entre les jambes : pied évasé
		var f := _radial(i * PI / 2)
		_ext("beton", [Vector2(3.5, HC - 0.3), Vector2(7.0, HC - 0.3), Vector2(7.0, HC + 1.2), Vector2(5.2, HC + 4.2), Vector2(3.5, HC + 4.2)], f, 5.2, 0.15)
		_aeration(f * Vector3(7.02, HC + 0.55, 0), 3.0, 0.8, f.basis.x)
	# noyau et piliers d angle ; vitrages verticaux dans les creux
	_revol("fonce", [Vector2(4.7, HC), Vector2(4.4, 34.5)], 8, _tr(Vector3.ZERO, Vector3(0, PI / 8, 0)), 0.0, TAU, true)
	for i in 8:
		var a := i * PI / 4
		var t := _radial(a + PI / 8)
		_ext("tour", [Vector2(3.9, HC), Vector2(5.5, HC), Vector2(5.1, 34.6), Vector2(3.9, 34.6)], t, 1.5, 0.12)
		var u := _radial(a)
		var tb := Basis(-u.basis.z, Vector3.UP, u.basis.x)
		_xbox("vitre", Vector3(1.5, 21.0, 0.2), Transform3D(tb, u * Vector3(4.28, 23.0, 0)), 0.03)
		for y in 11: _xbox("titane", Vector3(1.9, 0.22, 0.34), Transform3D(tb, u * Vector3(4.32, 12.8 + y * 2.05, 0)), 0.03)
		_xbox("titane", Vector3(0.12, 21.0, 0.32), Transform3D(tb, u * Vector3(4.32, 23.0, 0)), 0.02)
		if i % 2 == 0:      # blocs techniques à mi-hauteur
			_xbox("clair", Vector3(2.5, 2.7, 1.5), Transform3D(tb, u * Vector3(5.2, 21.4, 0)), 0.18)
			_xbox("jaune", Vector3(2.56, 0.22, 1.56), Transform3D(tb, u * Vector3(5.2, 20.5, 0)), 0.03)
			_xbox("noir", Vector3(1.6, 0.7, 0.1), Transform3D(tb, u * Vector3(5.95, 21.9, 0)), 0.03)
			_xbox("orange", Vector3(0.5, 0.08, 0.1), Transform3D(tb, u * Vector3(6.0, 21.2, 0)), 0.01)
	for y: float in [12.0, 27.5, 33.2]:
		_revol("titane", [Vector2(5.0, y), Vector2(5.75, y + 0.12), Vector2(5.75, y + 0.6), Vector2(5.0, y + 0.75)], 8, _tr(Vector3.ZERO, Vector3(0, 0, 0)), 0.0, TAU, true)
	_coude("acier", [Vector3(2.5, HC, 5.4), Vector3(2.5, 33.5, 4.9)], 0.13)
	_echelle(Vector3(-2.4, HC, -5.5), 26.0, Vector3(0, 0, -1))
	# couronne, salle de contrôle, toit, coupole
	_revol("couronne", [Vector2(4.4, 33.8), Vector2(5.2, 34.2), Vector2(7.9, 36.4), Vector2(8.2, 36.5), Vector2(8.2, 37.2), Vector2(7.5, 37.2)], 48)
	for i in 16: _ext("titane", [Vector2(5.0, 33.6), Vector2(5.5, 33.8), Vector2(8.1, 36.0), Vector2(7.7, 36.4), Vector2(5.0, 34.4)], _radial(i * TAU / 16), 0.28, 0.04)
	_revol("noir", [Vector2(7.45, 37.1), Vector2(7.45, 37.5)], 48)
	_revol("vitre", [Vector2(7.4, 37.4), Vector2(7.75, 39.9)], 32, Transform3D.IDENTITY, 0.0, TAU, true)
	for i in 32:
		var a := i * TAU / 32
		var d := Vector3(sin(a), 0, cos(a))
		_tube("titane", [d * 7.44 + Vector3.UP * 37.35, d * 7.8 + Vector3.UP * 39.95], 0.075 if i % 2 else 0.12, 6)
	_revol("titane", [Vector2(7.55, 38.55), Vector2(7.66, 38.55), Vector2(7.68, 38.68), Vector2(7.57, 38.68)], 32)
	_revol("couronne", [Vector2(7.6, 39.8), Vector2(8.5, 39.9), Vector2(8.6, 40.1), Vector2(8.6, 40.55), Vector2(8.3, 40.75), Vector2(5.6, 41.7), Vector2(4.4, 41.75)], 48)
	_revol("cyan", [Vector2(8.61, 40.24), Vector2(8.63, 40.3), Vector2(8.61, 40.36)], 48)
	for i in 12: _ext("titane", [Vector2(4.6, 41.5), Vector2(8.2, 40.6), Vector2(8.2, 40.95), Vector2(4.6, 42.1)], _radial(i * TAU / 12), 0.35, 0.05)
	_revol("clair", [Vector2(4.6, 41.6), Vector2(4.6, 42.5), Vector2(4.2, 42.7)], 32)
	_revol("vitre", _demi(4.15, 2.5, 42.6, 10), 32)
	for i in 8:
		var l := []
		for j in 7: l.append(Vector3(sin(i * PI / 4) * 4.18 * cos(j * PI / 12), 42.6 + 2.53 * sin(j * PI / 12), cos(i * PI / 4) * 4.18 * cos(j * PI / 12)))
		_tube("titane", l, 0.07, 6)
	_revol("titane", [Vector2(1.0, 44.95), Vector2(1.0, 45.5), Vector2(0, 45.5)], 20)
	_garde(range(17).map(func(i: int) -> Vector3: return Vector3(sin(i * TAU / 16) * 8.0, 37.2, cos(i * TAU / 16) * 8.0)), 1.0)
	_antenne(Vector3(0, 45.4, 0), 6.0)
	_antenne(Vector3(1.6, 44.6, -0.6), 3.6, false)
	_antenne(Vector3(-5.9, 41.4, 0.6), 4.6)
	_antenne(Vector3(5.9, 41.4, -1.2), 5.4)
	_parabole(Vector3(-5.6, 41.4, 3.0), 1.4, Vector3(-1, 0.6, 0.6), 1.3)
	var cs := CollisionShape3D.new()
	var c := CylinderShape3D.new()
	c.radius = 5.4
	c.height = 34.0
	cs.shape = c
	cs.position = Vector3(0, 20, 0)
	add_child(cs)
	var c2 := CylinderShape3D.new()
	c2.radius = 8.3
	c2.height = 5.6
	var cs2 := CollisionShape3D.new()
	cs2.shape = c2
	cs2.position = Vector3(0, 38.4, 0)
	add_child(cs2)

func _toit_gauche() -> void:
	for i in 3:
		for z: float in [-4.6, 4.6]: _solaire(Vector3(-30.0 + i * 3.1, HA, z), 2.8, 4.6, Vector3(0.38, 0, 0), 1.3)
	for z: float in [-4.8, 4.8]: _serre(Vector3(-18.6, HA, z), 3.0)
	# petite tour de guet
	var p := Vector3(-12.4, HA, -4.4)
	_revol("clair", [Vector2(1.9, 0), Vector2(1.7, 1.2), Vector2(1.15, 2.0), Vector2(1.05, 8.2), Vector2(2.2, 9.4), Vector2(2.3, 9.8)], 28, _tr(p))
	_revol("vitre", [Vector2(2.15, 9.8), Vector2(2.25, 10.9)], 16, _tr(p), 0.0, TAU, true)
	_revol("titane", [Vector2(2.3, 10.85), Vector2(2.5, 11.0), Vector2(2.4, 11.4), Vector2(1.0, 12.0), Vector2(0, 12.05)], 28, _tr(p))
	for i in 3: _revol("fonce", [Vector2(1.08, 3.0 + i * 1.7), Vector2(1.28, 3.1 + i * 1.7), Vector2(1.28, 3.35 + i * 1.7), Vector2(1.08, 3.45 + i * 1.7)], 28, _tr(p))
	_antenne(p + Vector3(0, 12.0, 0), 3.2)
	_solide(Vector3(2.6, 10, 2.6), p + Vector3(0, 5, 0))
	_treillis(Vector3(-24.0, HA, 0.4), 12.0, 1.1)
	_antenne(Vector3(-24.0, HA + 12.0, 0.4), 2.4)
	_box("titane", Vector3(2.6, 1.5, 2.0), Vector3(-12.6, HA + 0.75, 4.6), Vector3.ZERO, 0.12)
	_aeration(Vector3(-12.6, HA + 0.8, 5.62), 1.9, 0.9, Vector3.BACK)

func _toit_droit() -> void:
	for e: Array in [[Vector3(12.4, HA, 5.2), 1.55], [Vector3(16.2, HA, 5.2), 1.55], [Vector3(12.4, HA, -5.2), 1.55], [Vector3(16.2, HA, -5.2), 1.55]]:
		var r: float = e[1]
		var pr := [Vector2(r + 0.2, 0), Vector2(r + 0.2, 0.4), Vector2(r, 0.5), Vector2(r, 1.9)]
		pr.append_array(_demi(r, 0.8, 1.9, 6))
		_revol("clair", pr, 28, _tr(e[0]))
		_revol("titane", [Vector2(r, 1.75), Vector2(r + 0.1, 1.8), Vector2(r + 0.1, 2.0), Vector2(r, 2.05)], 28, _tr(e[0]))
		_revol("titane", [Vector2(0.35, 2.6), Vector2(0.35, 2.85), Vector2(0, 2.85)], 12, _tr(e[0]))
		_solide(Vector3(r * 1.8, 2.4, r * 1.8), (e[0] as Vector3) + Vector3(0, 1.2, 0))
	_coude("acier", [Vector3(14.3, HA + 0.6, 5.2), Vector3(14.3, HA + 0.6, -5.2)], 0.16)
	for z: float in [-4.9, 4.9]: _serre(Vector3(25.4, HA, z), 3.5)
	_parabole(Vector3(20.2, HA, 0.6), 2.1, Vector3(0.5, 1, 0.5), 4.6)
	_treillis(Vector3(20.6, HA, -7.4), 15.0, 1.3)
	_antenne(Vector3(20.6, HA + 15, -7.4), 3.0)
	for i in 3: _box("clair", Vector3(0.5, 1.3, 0.25), Vector3(20.6 + cos(i * TAU / 3) * 0.75, HA + 12.0, -7.4 + sin(i * TAU / 3) * 0.75), Vector3(0, -i * TAU / 3 + PI / 2, 0), 0.04)
	_parabole(Vector3(30.8, HA, 0), 2.0, Vector3(0.9, 0.7, 0.5), 1.9)

# module pressurisé posé devant l aile gauche
func _module() -> void:
	var c := Vector3(-24.5, 2.35, 19.0)
	var t := Transform3D(Basis(Vector3.BACK, PI / 2), c)      # axe Y du profil -> le long de x
	var pr := [Vector2(0, -5.6), Vector2(1.3, -5.5), Vector2(2.0, -4.9), Vector2(2.2, -4.2), Vector2(2.2, 4.2), Vector2(2.0, 4.9), Vector2(1.3, 5.5), Vector2(0, 5.6)]
	_revol("clair", pr, 36, t)
	for i in 6:
		var y := -4.1 + i * 1.64
		_revol("titane", [Vector2(2.18, y - 0.18), Vector2(2.38, y - 0.12), Vector2(2.38, y + 0.12), Vector2(2.18, y + 0.18)], 36, t)
	for s: float in [-1.0, 1.0]:
		_revol("fonce", [Vector2(0, s * 5.55 - 0.1), Vector2(0.95, s * 5.55 - 0.1), Vector2(0.95, s * 5.55 + 0.1), Vector2(0, s * 5.55 + 0.1)], 24, t)
		for i in 3:
			var q := c + Vector3(-3.3 + i * 3.3, 0, s * 1.5)
			_tube("titane", [q + Vector3(0, -1.2, 0), Vector3(q.x, 0.15, c.z + s * 2.3)], 0.12, 10)
			_box("fonce", Vector3(0.8, 0.5, 0.8), Vector3(q.x, -0.1, c.z + s * 2.3), Vector3.ZERO, 0.05)
	for i in 4: _box("vitre", Vector3(0.9, 0.6, 0.2), c + Vector3(-3.28 + i * 1.64 + 0.8, 0.45, 2.13), Vector3(-0.2, 0, 0), 0.08)
	_box("jaune", Vector3(1.0, 0.16, 0.12), c + Vector3(-3.3, 1.3, 1.82), Vector3(-0.7, 0, 0), 0.02)
	_solide(Vector3(11, 4.6, 4.4), c)
	# sas vers l aile
	_revol("titane", [Vector2(1.35, 0), Vector2(1.35, 5.2)], 28, Transform3D(Basis(Vector3.RIGHT, -PI / 2), c + Vector3(1.5, -0.4, -1.9)))
	for i in 4: _revol("fonce", [Vector2(1.33, 0.6 + i * 1.2), Vector2(1.5, 0.7 + i * 1.2), Vector2(1.5, 0.95 + i * 1.2), Vector2(1.33, 1.05 + i * 1.2)], 28, Transform3D(Basis(Vector3.RIGHT, -PI / 2), c + Vector3(1.5, -0.4, -1.9)))
	_solide(Vector3(2.7, 3.2, 5.4), c + Vector3(1.5, -0.4, -4.5))

func _conduites() -> void:
	for s: float in [-1.0, 1.0]:
		for i in 3:
			var z := 13.9 + i * 0.5
			var fin := 17.0 if s < 0 else 30.0
			_coude("acier" if i != 1 else "jaune", [Vector3(s * 9.7, 1.6, 12.4), Vector3(s * 9.7, 0.45, z), Vector3(s * fin, 0.45, z), Vector3(s * fin, 1.5, 12.0)], 0.15)
		for i in 4 if s > 0 else 2: _box("fonce", Vector3(0.4, 0.7, 1.9), Vector3(s * (12.5 + i * 4.6), 0.05, 14.4), Vector3.ZERO, 0.05)
