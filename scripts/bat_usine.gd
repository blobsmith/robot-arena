class_name BatUsine
extends BaseLunaire
# Usine d extraction et de raffinage du minerai : deux tours de forage sur leurs blocs, tapis roulants, cuves, tuyauterie,
# atelier à deux portes où l on peut entrer, bloc de contrôle à baies dorées. 36 m de large, façade du côté +Z.

const TA := -10.5         # axe de la première tour
const TB := -5.5
const HX := 7.0           # axe de l atelier
var sol := func(_x: float, _z: float) -> float: return 0.0      # relief autour, dans le repère de l usine
var fosse := false        # vrai : le tapis de la tour B descend jusqu au fond de la mine

func _mat(k: String) -> Material:
	match k:
		"dore": return _baie()
		"cuivre": return BuildingSkin.worn(Color("a8673a"), 0.8, 0.38, 0.2, 0.4)
		"cuve": return _panneau("a2a4a3", Vector2(2.4, 2.1), 0.45, 0.42)
	return super(k)

func _ready() -> void:
	portee = 150.0
	_tour(TA)
	_tour(TB)
	_annexe()
	_atelier()
	_controle()
	_cuves()
	_tuyaux()
	_eclairage()
	_finish()

# éclairage des façades (voir BaseLunaire._applique)
func _eclairage() -> void:
	_applique(Vector3(12.55, 4.6, 0), Vector3(1, 0, 0))
	_applique(Vector3(8.2, 9.4, -7), Vector3(0, 0, -1))
	# les deux tours, de face et de dos
	_projecteur(Vector3(-9, 8.45, -15.5), Vector3(-9, 19, -3))

# encadrement de porte en relief : cadre clair, fond noir, bandeau orange
func _porte(x: float, z: float, l: float, h: float, y := 0.0) -> void:
	_box("noir", Vector3(l, h, 0.5), Vector3(x, y + h / 2, z), Vector3.ZERO, 0.02)
	for s: float in [-1.0, 1.0]:
		_ext("clair", [Vector2(z - 0.6, y - 0.6 if y == 0.0 else y), Vector2(z + 1.05, y - 0.6 if y == 0.0 else y), Vector2(z + 0.95, y + h * 0.5), Vector2(z + 0.55, y + h + 0.45), Vector2(z - 0.6, y + h + 0.45)], _long_x(x + s * (l / 2 + 0.22)), 0.45, 0.07)
	_ext("clair", [Vector2(z - 0.6, y + h), Vector2(z + 0.68, y + h), Vector2(z + 0.5, y + h + 0.55), Vector2(z - 0.6, y + h + 0.55)], _long_x(x), l + 0.9, 0.07)
	_box("orange", Vector3(l * 0.5, 0.12, 0.08), Vector3(x, y + h + 0.28, z + 0.62), Vector3(-0.3, 0, 0), 0.02)

func _tour(x: float) -> void:
	# socle
	var c := Vector3(x, 0, 0.4)
	var niv := [[2.42, 7.4, -1.0], [2.42, 7.4, 0.5], [2.36, 6.9, 3.6], [2.0, 5.9, 5.0]]
	_tronc("beton", c, niv, 0.55)
	_solide_tronc(c, niv)
	_tronc("titane", c, [[2.47, 7.55, -1.0], [2.47, 7.55, 0.28], [2.42, 7.45, 0.4]], 0.6)
	_porte(x, 7.3, 2.5, 2.8)
	# épaule, avec sa bouche et son tapis court
	var e := Vector3(x, 5.0, -1.2)
	var n2 := [[2.1, 3.6, -0.1], [2.1, 3.6, 2.2], [1.6, 2.7, 3.5]]
	_tronc("clair", e, n2, 0.5)
	_solide_tronc(e, n2)
	_porte(x, 2.35, 1.9, 1.7, 5.4)
	_tapis(Vector3(x, 4.95, 6.6), Vector3(x, 6.0, 2.7), 1.5)
	for s: float in [-1.0, 1.0]:
		_ext("nervure", [Vector2(-5.2, 4.8), Vector2(2.8, 4.8), Vector2(2.4, 6.8), Vector2(1.2, 8.2), Vector2(-4.0, 8.2), Vector2(-5.0, 7.0)], _long_x(x + s * 1.75), 0.4, 0.1)
		_xbox("cyan", Vector3(0.05, 1.4, 0.08), _tr(Vector3(x + s * 1.75, 6.0, 2.62), Vector3(-0.2, 0, 0)), 0.01)
	# socle du derrick, colonne en treillis à quatre montants et gaines
	var z := -1.2
	var y0 := 8.4
	var y1 := 14.6
	_tronc("titane", Vector3(x, y0, z), [[1.75, 1.75, 0.0], [1.75, 1.75, 0.35], [1.6, 1.6, 0.5]], 0.35)
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			_box("titane", Vector3(0.34, y1 - y0, 0.34), Vector3(x + sx * 1.15, (y0 + y1) / 2, z + sz * 1.15), Vector3.ZERO, 0.06)
	for i in 4:
		var a := y0 + 0.4 + i * 1.5
		for s: float in [-1.0, 1.0]:
			for r: float in [-1.0, 1.0]:
				_cyl("titane", Vector3(x - r * 1.15, a, z + s * 1.15), Vector3(x + r * 1.15, a + 1.5, z + s * 1.15), 0.075, 8)
				_cyl("titane", Vector3(x + s * 1.15, a, z - r * 1.15), Vector3(x + s * 1.15, a + 1.5, z + r * 1.15), 0.075, 8)
			_box("fonce", Vector3(2.3, 0.2, 0.2), Vector3(x, a + 1.5, z + s * 1.15), Vector3.ZERO, 0.03)
			_box("fonce", Vector3(0.2, 0.2, 2.3), Vector3(x + s * 1.15, a + 1.5, z), Vector3.ZERO, 0.03)
	_cyl("acier", Vector3(x, y0, z), Vector3(x, y1, z), 0.42, 24)      # tige de forage
	for i in 9: _cyl("fonce", Vector3(x, y0 + 0.5 + i * 0.65, z), Vector3(x, y0 + 0.64 + i * 0.65, z), 0.52, 24)
	for s: float in [-1.0, 1.0]: _coude("noir", [Vector3(x + s * 0.72, y0, z - 0.6), Vector3(x + s * 0.72, y1, z - 0.6)], 0.11)
	# tête motrice
	var h := Vector3(x, y1, z)
	_tronc("clair", h, [[1.3, 1.3, -0.35], [1.75, 1.75, 0.25], [1.75, 1.75, 2.7], [1.35, 1.35, 3.6]], 0.45)
	_tronc("fonce", h, [[1.8, 1.8, 0.75], [1.8, 1.8, 1.0], [1.78, 1.78, 1.02]], 0.47)
	_ext("titane", [Vector2(0.9, 0.9), Vector2(1.98, 0.9), Vector2(1.98, 2.5), Vector2(1.45, 3.75), Vector2(0.5, 3.75)], _long_x(x).translated(Vector3(0, y1, z)), 1.5, 0.1)
	_aeration(h + Vector3(0, 1.7, 2.0), 1.05, 0.9, Vector3.BACK)
	for s: float in [-1.0, 1.0]:
		_box("dore", Vector3(0.06, 0.22, 0.9), h + Vector3(s * 1.76, 2.1, 0.2), Vector3.ZERO, 0.01)
		_box("titane", Vector3(0.3, 1.5, 0.9), h + Vector3(s * 1.8, 1.3, -0.8), Vector3.ZERO, 0.08)
	_garde([h + Vector3(-1.2, 3.6, -1.2), h + Vector3(1.2, 3.6, -1.2)], 0.8)
	_antenne(h + Vector3(0.6, 3.6, -0.6), 3.4)
	_antenne(h + Vector3(-0.5, 3.6, -0.7), 2.2, false)
	_solide(Vector3(3.5, 10.0, 3.5), Vector3(x, 13.3, z))
	_echelle(Vector3(x + 1.45, y0 + 0.3, z), y1 - y0, Vector3.RIGHT if x == TB else Vector3.LEFT)
	# sortie basse
	if x == TB and fosse:
		_tapis(Vector3(x, 1.4, 15.2), Vector3(x, 1.7, 7.6), 1.9, true, sol)
		_tapis(Vector3(x, float(sol.call(x, 28.6)) + 0.95, 28.6), Vector3(x, 1.4, 15.2), 1.9, true, sol)
		var p := Vector3(x, float(sol.call(x, 29.5)), 29.5)      # trémie de chargement au fond de la fosse
		for s: float in [-1.0, 1.0]:
			_plaque("clair", [p + Vector3(s * 1.15, 0.7, -1.6), p + Vector3(s * 1.15, 0.7, 1.4), p + Vector3(s * 2.0, 2.3, 2.0), p + Vector3(s * 2.0, 2.3, -1.9)], 0.16)
			_solide(Vector3(0.7, 2.4, 3.6), p + Vector3(s * 1.6, 1.1, 0.0))
			for w: float in [-1.3, 1.2]: _box("titane", Vector3(0.28, 2.3, 0.28), p + Vector3(s * 1.75, 0.75, w), Vector3.ZERO, 0.05)
		_plaque("clair", [p + Vector3(-1.15, 0.7, 1.4), p + Vector3(1.15, 0.7, 1.4), p + Vector3(2.0, 2.3, 2.0), p + Vector3(-2.0, 2.3, 2.0)], 0.16)
		_solide(Vector3(3.4, 2.4, 0.7), p + Vector3(0, 1.1, 1.7))
		_box("danger", Vector3(4.1, 0.2, 0.08), p + Vector3(0, 2.2, 2.08), Vector3.ZERO, 0.02)
		_minerai(_tr(p + Vector3(0, 1.0, 0.1)), 2.6, 3.2, 1.1, 21)
		_solide(Vector3(2.8, 1.6, 3.0), p + Vector3(0, 0.8, 0.1))
	else:
		_tapis(Vector3(x, 0.45, 12.0), Vector3(x, 1.5, 7.6), 1.9, true)
		_rails(x, 11.5, 14.4)

func _rails(x: float, z0: float, z1: float) -> void:
	for s: float in [-1.0, 1.0]: _box("acier", Vector3(0.14, 0.18, z1 - z0), Vector3(x + s * 0.8, 0.09, (z0 + z1) / 2), Vector3.ZERO, 0.03)
	for i in int((z1 - z0) / 0.75): _box("fonce", Vector3(2.4, 0.14, 0.32), Vector3(x, -0.01, z0 + 0.4 + i * 0.75), Vector3.ZERO, 0.03)

# petit bloc à gauche : deux rampes rayées qui sortent par le côté
func _annexe() -> void:
	var c := Vector3(-14.9, 0, 1.6)
	var niv := [[2.3, 4.6, -1.0], [2.3, 4.6, 2.2], [1.6, 3.8, 3.7]]
	_tronc("beton", c, niv, 0.7)
	_solide_tronc(c, niv)
	_tronc("titane", c, [[2.36, 4.7, -1.0], [2.36, 4.7, 0.25], [2.3, 4.6, 0.35]], 0.75)
	_box("titane", Vector3(1.6, 0.12, 1.6), c + Vector3(0, 3.72, 1.4), Vector3.ZERO, 0.05)
	_aeration(c + Vector3(0.2, 1.4, 4.62), 1.7, 1.2, Vector3.BACK)
	for i in 2: _tronc("fonce", c + Vector3(-1.1 + i * 2.3, 0, 5.0), [[0.5, 0.5, -0.4], [0.5, 0.5, 1.0], [0.35, 0.35, 1.3]], 0.15)
	_solide(Vector3(3.4, 1.6, 1.0), c + Vector3(0, 0.5, 5.0))
	for s: float in [-1.0, 1.0]:
		var z := c.z + s * 1.75
		_box("noir", Vector3(0.4, 2.0, 2.1), Vector3(-17.1, 1.0, z), Vector3.ZERO, 0.02)
		for r: float in [-1.0, 1.0]: _box("clair", Vector3(0.9, 2.5, 0.3), Vector3(-17.2, 0.95, z + r * 1.2), Vector3.ZERO, 0.08)
		_box("clair", Vector3(0.9, 0.35, 2.7), Vector3(-17.2, 2.2, z), Vector3.ZERO, 0.08)
		_box("orange", Vector3(0.06, 0.1, 1.0), Vector3(-17.67, 2.2, z), Vector3.ZERO, 0.01)
		_tapis(Vector3(-20.8, 0.4, z), Vector3(-17.3, 0.95, z), 1.7, true)

# atelier : trois piliers à pan incliné, deux portes, une salle de 9 m sur 7
func _atelier() -> void:
	var toit := [Vector2(-7.6, 4.1), Vector2(6.3, 4.1), Vector2(5.4, 5.5), Vector2(-7.6, 5.5)]
	_ext("beton", toit, _long_x(HX), 10.6, 0.1)
	_solide_ext(toit, _long_x(HX), 10.6)
	var pil := [Vector2(1.6, -1.0), Vector2(8.6, -1.0), Vector2(8.4, 0.5), Vector2(6.3, 4.4), Vector2(5.6, 5.7), Vector2(1.6, 5.7)]
	for x: float in [HX - 4.9, HX, HX + 4.9]:
		var p := pil if x != HX else [Vector2(5.0, -1.0), Vector2(8.6, -1.0), Vector2(8.4, 0.5), Vector2(6.3, 4.4), Vector2(5.0, 4.4)]
		_ext("clair", p, _long_x(x), 1.25, 0.14)
		_solide_ext(p, _long_x(x), 1.25)
		_ext("titane", [Vector2(8.0, -1.0), Vector2(9.4, -1.0), Vector2(9.2, 0.4), Vector2(8.1, 1.9)], _long_x(x), 0.7, 0.08)
		_solide(Vector3(0.7, 1.4, 1.2), Vector3(x, 0.4, 8.8))
	# murs, fond, sol
	for s: float in [-1.0, 1.0]:
		_ext("beton", [Vector2(-7.6, -1.0), Vector2(1.7, -1.0), Vector2(1.7, 4.2), Vector2(-7.6, 4.2)], _long_x(HX + s * 4.95), 0.9, 0.05)
		for i in 3:
			_ext("nervure", [Vector2(-7.0 + i * 3.2, -1.0), Vector2(-6.2 + i * 3.2, -1.0), Vector2(-6.2 + i * 3.2, 5.0), Vector2(-7.0 + i * 3.2, 5.0)], _long_x(HX + s * 5.5), 0.5, 0.12)
		_solide(Vector3(1.4, 6.0, 9.3), Vector3(HX + s * 5.1, 1.5, -2.95))
	_box("beton", Vector3(10.0, 5.2, 6.4), Vector3(HX, 1.6, -4.4), Vector3.ZERO, 0.1)
	_solide(Vector3(10.0, 5.2, 6.4), Vector3(HX, 1.6, -4.4))
	_box("grille", Vector3(9.4, 0.3, 9.6), Vector3(HX, -0.05, 3.6), Vector3.ZERO, 0.02)
	_solide(Vector3(9.4, 0.3, 9.6), Vector3(HX, -0.05, 3.6))
	for s: float in [-1.0, 1.0]:
		var x := HX + s * 2.45
		# linteau avec sa trappe en croix et sa lampe
		var li := [Vector2(5.2, 3.5), Vector2(6.9, 3.5), Vector2(6.35, 4.5), Vector2(5.7, 5.6), Vector2(5.2, 5.6)]
		_ext("clair", li, _long_x(x), 3.7, 0.08)
		_solide_ext(li, _long_x(x), 3.7)
		_xbox("orange", Vector3(1.7, 0.1, 0.08), _tr(Vector3(x, 3.95, 6.7), Vector3(-0.5, 0, 0)), 0.02)
		var t := _tr(Vector3(x, 4.98, 6.12), Vector3(-0.53, 0, 0))
		_xbox("titane", Vector3(2.3, 0.85, 0.1), t, 0.04)
		for r: float in [-1.0, 1.0]: _xbox("fonce", Vector3(2.3, 0.07, 0.08), t.translated_local(Vector3(0, 0, 0.06)) * Transform3D(Basis(Vector3.BACK, r * 0.34), Vector3.ZERO), 0.02)
		for r: float in [-1.0, 1.0]: _box("danger", Vector3(0.06, 2.6, 0.5), Vector3(x + r * 1.86, 1.5, 6.7), Vector3.ZERO, 0.01)
		_rails(x, 8.2, 14.0)
		for r: float in [-1.0, 1.0]: _box("acier", Vector3(0.14, 0.12, 8.6), Vector3(x + r * 0.8, 0.14, 3.9), Vector3.ZERO, 0.03)
		# fond de la salle : broyeurs
		_box("titane", Vector3(3.2, 2.7, 0.8), Vector3(x, 1.4, -0.9), Vector3.ZERO, 0.12)
		_solide(Vector3(3.2, 2.7, 0.8), Vector3(x, 1.4, -0.9))
		for r: float in [-1.0, 1.0]:
			_revol("fonce", [Vector2(0, 0.0), Vector2(0.62, 0.0), Vector2(0.62, 0.22), Vector2(0.4, 0.3), Vector2(0, 0.3)], 28, Transform3D(Basis(Vector3.RIGHT, PI / 2), Vector3(x + r * 0.72, 1.5, -0.52)))
			_revol("cuivre", [Vector2(0.3, 0.3), Vector2(0.3, 0.34), Vector2(0, 0.34)], 24, Transform3D(Basis(Vector3.RIGHT, PI / 2), Vector3(x + r * 0.72, 1.5, -0.52)))
		_box("blanche", Vector3(2.4, 0.05, 0.18), Vector3(x, 4.06, 3.2), Vector3.ZERO, 0.01)
		_lumiere(Vector3(x, 3.5, 3.0), Color("ffd9a0"), 7.5, 1.6)
	_chariot(Vector3(HX + 2.45, 0.2, 11.4))
	_coude("cuivre", [Vector3(HX - 4.3, 3.3, 4.6), Vector3(HX - 4.3, 3.3, -0.9)], 0.13)
	_coude("acier", [Vector3(HX + 4.3, 3.3, 4.6), Vector3(HX + 4.3, 3.3, -0.9)], 0.13)
	# panneaux solaires sur le pan du toit
	for i in 3:
		var t := _tr(Vector3(HX - 3.1 + i * 3.1, 6.45, 3.9), Vector3(0.62, 0, 0))
		_xbox("fonce", Vector3(2.85, 0.1, 2.5), t, 0.03)
		_xbox("solaire", Vector3(2.65, 0.05, 2.3), t.translated_local(Vector3(0, 0.05, 0)), 0.01)
		for r: float in [-1.0, 1.0]: _cyl("titane", Vector3(HX - 3.1 + i * 3.1 + r, 5.4, 3.1), Vector3(HX - 3.1 + i * 3.1 + r, 6.9, 3.1), 0.06, 8)

# wagonnet chargé, sur les rails
func _chariot(p: Vector3) -> void:
	_box("fonce", Vector3(1.5, 0.22, 2.5), p + Vector3(0, 0.42, 0), Vector3.ZERO, 0.05)
	for s: float in [-1.0, 1.0]:
		for z: float in [-0.8, 0.8]: _cyl("acier", p + Vector3(s * 0.72, 0.24, z), p + Vector3(s * 0.9, 0.24, z), 0.24, 20)
		_plaque("clair", [p + Vector3(s * 0.7, 0.5, -1.1), p + Vector3(s * 0.7, 0.5, 1.1), p + Vector3(s * 1.05, 1.5, 1.45), p + Vector3(s * 1.05, 1.5, -1.45)], 0.1)
		_plaque("clair", [p + Vector3(-0.7, 0.5, s * 1.1), p + Vector3(0.7, 0.5, s * 1.1), p + Vector3(1.05, 1.5, s * 1.45), p + Vector3(-1.05, 1.5, s * 1.45)], 0.1)
		_box("danger", Vector3(2.0, 0.14, 0.06), p + Vector3(0, 1.38, s * 1.47), Vector3.ZERO, 0.01)
	_minerai(_tr(p + Vector3(0, 1.15, 0)), 2.0, 2.8, 0.75, 33)
	_solide(Vector3(2.1, 1.7, 3.0), p + Vector3(0, 0.8, 0))

# bloc de contrôle au dessus de l atelier, à baies dorées
func _controle() -> void:
	var c := Vector3(5.2, 5.4, -3.0)
	var niv := [[3.5, 4.0, 0.0], [3.5, 4.0, 3.0], [2.9, 3.4, 4.1]]
	_tronc("clair", c, niv, 0.6)
	_solide_tronc(c, niv)
	_tronc("titane", c, [[3.56, 4.06, 1.0], [3.56, 4.06, 1.18], [3.5, 4.0, 1.2]], 0.62)
	for s: float in [-1.0, 1.0]:
		_box("fonce", Vector3(2.5, 1.05, 0.16), c + Vector3(s * 1.45, 2.25, 4.0), Vector3.ZERO, 0.05)
		_box("dore", Vector3(2.25, 0.8, 0.1), c + Vector3(s * 1.45, 2.25, 4.06), Vector3.ZERO, 0.03)
		for i in 2: _box("fonce", Vector3(0.07, 0.8, 0.14), c + Vector3(s * 1.45 - 0.37 + i * 0.75, 2.25, 4.07), Vector3.ZERO, 0.01)
		_box("dore", Vector3(0.1, 0.7, 2.2), c + Vector3(s * 3.5, 2.25, 1.3), Vector3.ZERO, 0.03)
		_aeration(c + Vector3(s * 3.52, 2.2, -1.6), 1.6, 1.1, Vector3(s, 0, 0))
	var y := 9.5
	_parabole(Vector3(3.7, y, -1.6), 1.25, Vector3(-0.5, 0.75, 0.6), 1.3)
	for i in 2:
		var p := Vector3(5.7, y, -4.6 + i * 1.9)
		_tronc("titane", p, [[0.95, 0.7, 0.0], [0.95, 0.7, 0.75], [0.8, 0.55, 0.95]], 0.2)
		_aeration(p + Vector3(0, 0.42, 0.72), 1.3, 0.45, Vector3.BACK)
	_garde([Vector3(2.5, y, 0.2), Vector3(7.6, y, 0.2)], 0.9)
	_echelle(Vector3(1.62, 5.5, -4.4), 4.6, Vector3.LEFT)
	# passerelles à minerai entre les tours et le bloc
	_tapis(Vector3(-3.6, 5.7, -1.0), Vector3(1.9, 8.0, -1.0), 1.4, false, Callable(), true)
	_tapis(Vector3(-3.6, 5.6, -4.0), Vector3(1.9, 6.9, -4.0), 1.4, false, Callable(), true)
	for z: float in [-1.0, -4.0]:
		for s: float in [-1.0, 1.0]: _cyl("titane", Vector3(-0.8, -0.4, z + s * 0.8), Vector3(-0.8, 6.3, z + s * 0.6), 0.11, 12)
		_cyl("titane", Vector3(-0.8, 0.4, z - 0.8), Vector3(-0.8, 5.6, z + 0.6), 0.06, 8)
		_cyl("titane", Vector3(-0.8, 0.4, z + 0.8), Vector3(-0.8, 5.6, z - 0.6), 0.06, 8)
		_solide(Vector3(0.4, 6.0, 1.9), Vector3(-0.8, 2.9, z))

# cuve droite : jupe, viroles cerclées, dôme, événement
func _cuve(p: Vector3, r: float, h: float, pieds := false) -> void:
	var y0 := 0.9 if pieds else -0.6
	if pieds:
		for i in 4:
			var a := PI / 4 + i * PI / 2
			_box("titane", Vector3(0.24, 1.9, 0.24), p + Vector3(sin(a) * r * 0.85, 0.3, cos(a) * r * 0.85), Vector3.ZERO, 0.04)
		_revol("fonce", [Vector2(0.2, 0.5), Vector2(r * 0.9, y0 + 0.1)], 28, _tr(p))
	_revol("cuve", [Vector2(r, y0), Vector2(r, h)], 44, _tr(p))
	_revol("clair", _demi(r, r * 0.5, h, 7), 44, _tr(p))
	for i in int((h - y0) / 2.1) + 1:
		var y := h - i * 2.1
		_revol("titane", [Vector2(r, y - 0.12), Vector2(r + 0.07, y - 0.08), Vector2(r + 0.07, y + 0.08), Vector2(r, y + 0.12)], 44, _tr(p))
	_revol("fonce", [Vector2(r * 0.3, h + r * 0.42), Vector2(r * 0.3, h + r * 0.62), Vector2(r * 0.2, h + r * 0.7), Vector2(0, h + r * 0.7)], 20, _tr(p))
	_cylindre(p - Vector3.UP * 0.5, r + 0.05, h + r * 0.4 + 0.5)

func _cuves() -> void:
	var g := Vector3(11.0, 0, -5.4)      # la grande
	_cuve(g, 2.1, 12.4)
	_antenne(g + Vector3(0.3, 13.8, 0), 3.2)
	_antenne(g + Vector3(-0.35, 13.8, 0), 2.4, false)
	_revol("clair", [Vector2(2.12, 9.4), Vector2(2.2, 9.5), Vector2(2.2, 10.3), Vector2(2.12, 10.4)], 44, _tr(g))
	_echelle(g + Vector3(0, 5.5, 2.12), 7.2, Vector3.BACK)
	for z: float in [-3.6, 1.0]:
		var p := Vector3(15.4, 0, z)
		_cuve(p, 1.65, 7.4)
		_echelle(p + Vector3(0.0, 0.2, 1.68), 7.6, Vector3.BACK)
		_feu(p + Vector3(0, 8.6, 0), 0.09)
	_cuve(Vector3(-0.3, 0, 5.4), 1.3, 3.9, true)
	_echelle(Vector3(-0.3, 0.3, 6.73), 3.6, Vector3.BACK)

func _tuyaux() -> void:
	var g := Vector3(11.0, 0, -5.4)
	_coude("cuivre", [g + Vector3(1.2, 11.2, 1.75), g + Vector3(1.2, 11.2, 2.7), g + Vector3(1.2, 5.6, 2.7)], 0.24)
	for i in 2:      # du bloc de contrôle vers le toit
		var x := 7.4 + i * 0.95
		_coude("acier", [Vector3(x, 7.0 - i * 0.5, 0.4), Vector3(x, 7.0 - i * 0.5, 1.9), Vector3(x, 5.4, 1.9)], 0.26)
	for i in 2:      # tours → atelier
		var y := 3.0 - i * 1.1
		_coude("cuivre" if i == 0 else "acier", [Vector3(-3.3, y, 2.2), Vector3(2.0, y, 2.2)], 0.24)
	_coude("acier", [Vector3(-0.3, 1.4, 4.2), Vector3(-0.3, 1.4, 3.2), Vector3(2.0, 1.4, 3.2)], 0.18)
	_coude("cuivre", [Vector3(0.7, 1.0, 6.0), Vector3(1.35, 1.0, 6.0), Vector3(1.35, -0.3, 6.0)], 0.15)
	_solide(Vector3(5.4, 2.4, 0.7), Vector3(-0.6, 2.2, 2.3))
	for i in 2:      # descentes à droite des cuves
		var z := -3.6 + i * 4.6
		for k in 2:
			var y := 3.4 - k * 1.0
			_coude("acier", [Vector3(16.8, y, z - 0.3 + k * 0.6), Vector3(18.0 + k * 0.4, y, z - 0.3 + k * 0.6), Vector3(18.0 + k * 0.4, -0.4, z - 0.3 + k * 0.6)], 0.18)
		_solide(Vector3(1.6, 3.8, 1.2), Vector3(17.8, 1.7, z))
	_coude("acier", [Vector3(12.5, 3.0, 1.0), Vector3(14.0, 3.0, 1.0)], 0.2)
	# coude de l annexe à la première tour
	_coude("acier", [Vector3(-15.0, 3.4, 0.0), Vector3(-15.0, 5.9, 0.0), Vector3(-12.5, 5.9, 0.0)], 0.42)
