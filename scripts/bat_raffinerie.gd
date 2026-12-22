class_name BatRaffinerie
extends BaseLunaire
# Usine de pompage au bord du lac gelé : deux tours d extraction, rampes à minerai glacé, pavillons, cuves, galerie inclinée ;
# deux passerelles bordées de conduites chaudes en partent vers les plateformes de forage (BatPlateforme), et des camions citernes.
# Origine au centre du lac, au niveau de la glace ; l usine est du côté -Z, sur une terrasse à G de hauteur.

const DK := BatPlateforme.DK
const G := 2.5
const Z := -66.0
const PX := 14.0                     # les passerelles (et les plateformes) sont à x = -PX et +PX
const EMPRISE := Rect2(-27.5, -86, 55, 48)      # contournée par les robots
# plateformes : place par rapport au lac, côté de la rampe, côtés des passerelles
const FORAGES := [[Vector2(-PX, 0), -90, [180, 90]], [Vector2(PX, 0), 90, [180, -90]], [Vector2(0, 20.5), 90, [180]]]

static func chemin(p0: Vector2, but0: Vector2) -> Vector2:
	var p := p0 - Mars.LAKE
	var but := but0 - Mars.LAKE
	if Geometry2D.get_closest_point_to_segment(EMPRISE.get_center(), p, but).distance_to(EMPRISE.get_center()) > 45.0: return but0
	return Mars.LAKE + _contourne(p, but, EMPRISE)

# place prise sur la glace (pas de blocs de glace dessous)
static func occupe(q: Vector2) -> bool:
	for f: Array in FORAGES:
		var d := q - (f[0] as Vector2)
		if maxf(absf(d.x), absf(d.y)) < 10.0: return true
		if absf(d.y) < 4.0 and d.x * signf(f[1]) > 0.0 and absf(d.x) < 19.0: return true
	return (absf(absf(q.x) - PX) < 4.0 and q.y < 0.0) or absf(q.x) < 4.0

func _mat(k: String) -> Material:
	return BatPlateforme._mat_lac(self, k) if k in ["gaine", "braise", "eau", "pont", "cuivre"] else super(k)

func _ready() -> void:
	portee = 150.0
	_bloc()
	for s: float in [-1.0, 1.0]: _tour(s * 4.6)
	_pavillon_gauche()
	_pavillon_droit()
	_abords()
	for x: float in [-PX, PX]:
		_pont(Vector3(x, DK, -46.5), Vector3(x, DK, -7.1), 0.0)
		_acces(x)
	_pont(Vector3(-6.9, DK, 0), Vector3(6.9, DK, 0), 1.5)
	_pont(Vector3(0, DK, 1.4), Vector3(0, DK, 13.4), 0.0)
	_citerne(Transform3D(Basis(Vector3.UP, 0.5), Vector3(-1.0, 0, -14.5)))
	_citerne(Transform3D(Basis(Vector3.UP, -2.2), Vector3(22.5, 0, 14.5)))
	_eclairage()
	_finish()
	for f: Array in FORAGES:
		var b := BatPlateforme.new(f[1], f[2])
		b.position = Vector3(f[0].x, 0, f[0].y)
		add_child(b)

# éclairage des façades (voir BaseLunaire._applique)
func _eclairage() -> void:
	_applique(Vector3(18.65, 6.5, -58.55), Vector3(0, 0, 1))
	_applique(Vector3(-20, 5.2, -58.5), Vector3(0, 0, 1))
	_applique(Vector3(1.35, 7.6, -76.7), Vector3(0, 0, -1))
	_applique(Vector3(-7.95, 7.2, -76.75), Vector3(0, 0, -1))
	_applique(Vector3(-18.5, 5.5, -71.35), Vector3(0, 0, -1))
	_applique(Vector3(25.2, 5.5, -66), Vector3(1, 0, 0))

func _bs(t: Transform3D, s: Vector3, p: Vector3) -> void:
	var q := t * _tr(p)
	_solide(s, q.origin, q.basis.get_euler())

func _massif(k: String, c: Vector3, n: Array, cut := 0.8) -> void:
	_tronc(k, c, n, cut)
	_solide_tronc(c, n)

# ================= bloc central et ses deux rampes
func _bloc() -> void:
	var c := Vector3(0, G, Z - 3.0)
	_massif("beton", c, [[10.4, 8.6, -1.5], [10.2, 8.4, 0.6], [9.2, 7.6, 5.4], [8.4, 6.8, 6.4]], 1.6)
	_tronc("titane", c, [[10.8, 9.0, -1.5], [10.7, 8.9, 0.25], [10.3, 8.5, 0.5]], 1.7)
	for s: float in [-1.0, 1.0]:
		for z: float in [-5.0, 0.0, 5.0]:      # contreforts des flancs
			var u := Transform3D(Basis(Vector3.UP, s * PI / 2), c + Vector3(0, 0, z)) * _long_x(0)
			var p := [Vector2(8.6, -1.5), Vector2(12.0, -1.5), Vector2(11.8, 0.5), Vector2(9.9, 5.6), Vector2(8.4, 6.6), Vector2(7.6, 6.0)]
			_ext("clair", p, u, 1.1, 0.14)
			_solide_ext(p, u, 1.1)
	# joues des rampes : trois murs inclinés, et un tapis dans chaque couloir
	for x: float in [-7.4, 0.0, 7.4]:
		var p := [Vector2(-66.0, G - 1.0), Vector2(-52.6, G - 1.0), Vector2(-52.4, G + 1.4), Vector2(-54.0, G + 2.6), Vector2(-61.5, G + 9.2), Vector2(-66.0, G + 9.6)]
		_ext("clair", p, _long_x(x), 1.7, 0.18)
		_solide_ext(p, _long_x(x), 1.7)
		_ext("titane", [Vector2(-55.0, G + 2.0), Vector2(-52.2, G + 0.2), Vector2(-52.2, G + 1.0), Vector2(-54.2, G + 2.3)], _long_x(x), 1.9, 0.05)
		_xbox("orange", Vector3(0.9, 0.1, 0.06), _tr(Vector3(x, G + 1.0, -52.36)), 0.01)
	for x: float in [-3.7, 3.7]:
		var p := [Vector2(-66.0, G - 1.0), Vector2(-53.6, G - 1.0), Vector2(-53.6, G + 0.7), Vector2(-61.5, G + 7.0), Vector2(-66.0, G + 7.4)]
		_ext("fonce", p, _long_x(x), 5.8, 0.05)
		_solide_ext(p, _long_x(x), 5.8)
		_tapis(Vector3(x, G + 7.6, -61.6), Vector3(x, G + 1.3, -53.9), 3.6)
		_ext("clair", [Vector2(-66.0, G + 9.0), Vector2(-61.6, G + 9.0), Vector2(-60.4, G + 9.9), Vector2(-61.4, G + 11.2), Vector2(-66.0, G + 11.6)], _long_x(x), 5.8, 0.16)
		_xbox("danger", Vector3(4.8, 0.4, 0.08), _tr(Vector3(x, G + 9.5, -60.95), Vector3(-0.9, 0, 0)), 0.01)
		_lumiere(Vector3(x, G + 8.4, -60.0), Color("ff9a4a"), 8.0, 1.8)
		_xbox("phare", Vector3(3.0, 0.08, 0.2), _tr(Vector3(x, G + 8.95, -61.9)), 0.01)

# tour d extraction : base massive, fût en treillis, tête
func _tour(x: float) -> void:
	var c := Vector3(x, G, Z - 2.0)
	_massif("clair", c, [[3.4, 3.6, 5.8], [3.2, 3.4, 10.6], [2.4, 2.6, 11.8]], 0.7)
	for s: float in [-1.0, 1.0]:
		_box("titane", Vector3(0.5, 5.6, 1.6), c + Vector3(s * 3.35, 8.4, 0), Vector3.ZERO, 0.08)
	_box("titane", Vector3(2.6, 0.5, 0.3), c + Vector3(0, 11.0, 3.2), Vector3.ZERO, 0.06)
	var niv := [[1.9, 11.7], [1.75, 14.4], [1.65, 17.1], [1.55, 19.8]]
	for i in 4:
		var u := Basis(Vector3.UP, i * PI / 2)
		for k in 3:
			var a: float = niv[k][0]
			var b: float = niv[k + 1][0]
			var y0: float = niv[k][1]
			var y1: float = niv[k + 1][1]
			_poutre("titane", c + u * Vector3(a, y0, a), c + u * Vector3(b, y1, b), 0.42, 0.4, 0.42, 0.05)
			_cyl("titane", c + u * Vector3(-a, y0, a), c + u * Vector3(b, y1, b), 0.11, 8)
			_cyl("titane", c + u * Vector3(a, y0, a), c + u * Vector3(-b, y1, b), 0.11, 8)
			_poutre("fonce", c + u * Vector3(-b, y1, b), c + u * Vector3(b, y1, b), 0.25, 0.25, 0.25, 0.03)
		_xbox("orange", Vector3(1.6, 0.12, 0.06), Transform3D(u, c + u * Vector3(0, 21.0, 2.47)), 0.01)
		_aeration(c + u * Vector3(0, 22.6, 2.45), 2.2, 1.0, u * Vector3.BACK)
	# puits lumineux dans le fût
	_revol("gaine", [Vector2(0.75, 11.6), Vector2(0.75, 19.8)], 24, _tr(c))
	for y: float in [13.0, 15.7, 18.4]:
		_revol("braise", [Vector2(0.76, y - 0.4), Vector2(0.84, y - 0.34), Vector2(0.84, y + 0.34), Vector2(0.76, y + 0.4)], 24, _tr(c))
		for s: float in [-0.5, 0.5]: _revol("titane", [Vector2(0.76, y + s - 0.08), Vector2(0.96, y + s - 0.05), Vector2(0.96, y + s + 0.05), Vector2(0.76, y + s + 0.08)], 24, _tr(c))
	_tronc("clair", c, [[1.7, 1.7, 19.6], [2.4, 2.4, 20.3], [2.4, 2.4, 23.4], [1.8, 1.8, 24.4], [1.4, 1.4, 24.8]], 0.6)
	_solide(Vector3(4.6, 13.0, 4.6), c + Vector3(0, 18.2, 0))
	_box("titane", Vector3(1.2, 0.8, 1.2), c + Vector3(0.2, 25.1, 0), Vector3.ZERO, 0.12)
	_antenne(c + Vector3(-0.7, 24.8, 0.4), 4.0)
	_antenne(c + Vector3(0.9, 24.8, -0.6), 2.6, false)
	_echelle(c + Vector3(0, 11.8, -2.1), 8.0, Vector3.FORWARD)

# ================= pavillons
func _baies(c: Vector3, l: float, y: float, z: float, incl: float) -> void:      # bandeau de vitrages en façade
	var n := int(l / 2.2)
	for i in n:
		var t := _tr(c + Vector3((i - (n - 1) / 2.0) * 2.2, y, z), Vector3(-incl, 0, 0))
		_xbox("titane", Vector3(1.9, 1.3, 0.14), t, 0.05)
		_xbox("phare" if i % 3 == 1 else "vitre", Vector3(1.5, 0.8, 0.08), t * _tr(Vector3(0, 0, 0.08)), 0.02)

func _porte(p: Vector3, incl: float) -> void:      # porte de service blindée
	var t := _tr(p, Vector3(-incl, 0, 0))
	_xbox("titane", Vector3(2.5, 3.0, 0.4), t * _tr(Vector3(0, 1.4, 0)), 0.08)
	_xbox("fonce", Vector3(1.9, 2.5, 0.2), t * _tr(Vector3(0, 1.25, 0.16)), 0.05)
	for k in 4: _xbox("titane", Vector3(1.8, 0.08, 0.06), t * _tr(Vector3(0, 0.4 + k * 0.55, 0.28)), 0.01)
	_xbox("danger", Vector3(2.2, 0.22, 0.06), t * _tr(Vector3(0, 2.72, 0.2)), 0.01)
	_xbox("orange", Vector3(1.2, 0.09, 0.06), t * _tr(Vector3(0, 3.05, 0.12)), 0.01)

func _pavillon_gauche() -> void:
	var c := Vector3(-18.6, G, Z + 1.0)
	_massif("clair", c, [[7.2, 7.0, -1.5], [7.0, 6.8, 0.5], [6.4, 6.2, 3.6], [4.6, 5.2, 5.2]], 1.4)
	_tronc("titane", c, [[7.5, 7.3, -1.5], [7.4, 7.2, 0.2], [7.0, 6.8, 0.45]], 1.5)
	for x: float in [-4.6, 0.0, 4.6]:
		var p := [Vector2(5.0, -1.5), Vector2(8.0, -1.5), Vector2(7.8, 0.5), Vector2(6.7, 3.9), Vector2(5.4, 5.0), Vector2(4.6, 4.6)]
		_ext("nervure", p, _tr(c) * _long_x(x), 0.8, 0.1)
		_solide_ext(p, _tr(c) * _long_x(x), 0.8)
	for x: float in [-2.3, 2.3]: _baies(c + Vector3(x, 0, 0), 2.3, 2.0, 6.55, 0.19)
	for s: float in [-1.0, 1.0]:
		for z: float in [-2.4, 2.0]:
			var t := _tr(c + Vector3(s * 5.6, 4.62, z), Vector3(0, 0, -s * 0.72))
			_xbox("fonce", Vector3(2.0, 0.1, 3.6), t, 0.02)
			_xbox("solaire", Vector3(1.86, 0.05, 3.46), t * _tr(Vector3(0, 0.07, 0)), 0.01)
	_box("titane", Vector3(2.4, 0.8, 1.6), c + Vector3(0, 5.6, -2.0), Vector3.ZERO, 0.1)
	_revol("clair", [Vector2(0.7, 5.0), Vector2(0.7, 6.4), Vector2(0.95, 6.5), Vector2(0.9, 6.8), Vector2(0, 7.0)], 24, _tr(c + Vector3(1.0, 0, 2.6)))
	_porte(c + Vector3(-5.0, 0, 6.75), 0.1)
	# grosses conduites vers le bloc central
	for i in 2: BatPlateforme.conduite(self, [c + Vector3(3.6, 4.4, -3.2 + i * 2.2), c + Vector3(3.6, 7.2, -3.2 + i * 2.2), c + Vector3(10.5, 7.2, -3.2 + i * 2.2), c + Vector3(10.5, 5.4, -3.2 + i * 2.2)], 0.42)

func _pavillon_droit() -> void:
	var c := Vector3(18.4, G, Z)
	_massif("clair", c, [[7.4, 7.6, -1.5], [7.2, 7.4, 0.5], [6.5, 6.8, 5.0], [6.0, 6.2, 5.5]], 1.4)
	_tronc("titane", c, [[7.7, 7.9, -1.5], [7.6, 7.8, 0.2], [7.2, 7.4, 0.45]], 1.5)
	for x: float in [-5.0, 0.0, 5.0]:
		var p := [Vector2(5.6, -1.5), Vector2(8.6, -1.5), Vector2(8.4, 0.5), Vector2(7.2, 5.0), Vector2(6.0, 6.2), Vector2(5.0, 6.0)]
		_ext("nervure", p, _tr(c) * _long_x(x), 0.8, 0.1)
		_solide_ext(p, _tr(c) * _long_x(x), 0.8)
	for x: float in [-2.5, 2.5]: _baies(c + Vector3(x, 0, 0), 2.3, 3.2, 7.15, 0.133)
	for x: float in [-2.6, 2.6]: _solaire(c + Vector3(x, 5.5, 3.6), 4.2, 2.6, Vector3(0.45, 0, 0), 0.9)
	_porte(c + Vector3(4.9, 0, 7.42), 0.1)
	# étage
	var e := c + Vector3(0.6, 0, -2.6)
	_massif("beton", e, [[4.6, 3.0, 5.2], [4.4, 2.8, 9.4], [3.9, 2.4, 10.0]], 0.7)
	for i in 3: _box("orange", Vector3(1.2, 0.5, 0.08), e + Vector3(-2.6 + i * 2.6, 8.0, 2.86), Vector3(-0.05, 0, 0), 0.03)
	_box("fonce", Vector3(8.0, 0.25, 0.12), e + Vector3(0, 8.7, 2.84), Vector3.ZERO, 0.02)
	_garde([e + Vector3(-4.2, 10.0, 2.2), e + Vector3(4.2, 10.0, 2.2)], 1.0)
	# grande cuve verticale
	var u := e + Vector3(-1.9, 0, -0.3)
	_revol("clair", [Vector2(1.7, 9.8), Vector2(1.9, 10.0), Vector2(1.9, 15.4), Vector2(1.75, 16.2), Vector2(1.2, 17.0), Vector2(0.5, 17.4), Vector2(0, 17.4)], 40, _tr(u))
	for y: float in [11.2, 13.4, 15.3]: _revol("titane", [Vector2(1.89, y - 0.12), Vector2(2.0, y - 0.09), Vector2(2.0, y + 0.09), Vector2(1.89, y + 0.12)], 40, _tr(u))
	_cylindre(u + Vector3.UP * 9.8, 1.9, 7.4)
	_echelle(u + Vector3(0, 10.0, 2.0), 6.6, Vector3.BACK)
	_antenne(u + Vector3.UP * 17.3, 3.2)
	_parabole(e + Vector3(2.6, 10.0, -0.2), 1.3, Vector3(0.5, 0.8, 0.8), 1.5)
	BatPlateforme.conduite(self, [e + Vector3(4.0, 7.4, 0.4), e + Vector3(6.6, 7.4, 0.4), e + Vector3(6.6, 0.4, 0.4)], 0.4)
	# galerie inclinée vers la tour voisine
	var a := Vector3(13.2, G + 8.0, Z - 2.4)
	var b := Vector3(7.6, G + 10.4, Z - 2.4)
	_poutre("clair", a, b, 2.0, 2.0, 1.9, 0.1)
	for s: float in [-1.0, 1.0]: _poutre("vitre", a.lerp(b, 0.08) + Vector3(0, 0.25, s * 0.98), a.lerp(b, 0.92) + Vector3(0, 0.25, s * 0.98), 0.5, 0.5, 0.06, 0.01)

# ================= cuves, mât, panneaux au sol
func _abords() -> void:
	for i in 3:
		var p := Vector3(14.6 + i * 4.3, G, Z - 13.0)
		_revol("clair", [Vector2(1.6, 0.3), Vector2(1.75, 0.6), Vector2(1.75, 5.2), Vector2(1.5, 6.1), Vector2(0.8, 6.7), Vector2(0, 6.8)], 36, _tr(p))
		_revol("fonce", [Vector2(2.0, -1.5), Vector2(2.0, 0.3), Vector2(0, 0.35)], 36, _tr(p))
		for y: float in [1.6, 3.4, 5.1]: _revol("titane", [Vector2(1.74, y - 0.1), Vector2(1.84, y - 0.07), Vector2(1.84, y + 0.07), Vector2(1.74, y + 0.1)], 36, _tr(p))
		_cylindre(p - Vector3.UP, 1.95, 7.6)
		if i < 2: _cyl("gaine", p + Vector3(1.6, 4.4, 0), p + Vector3(2.7, 4.4, 0), 0.24, 14)
	BatPlateforme.conduite(self, [Vector3(14.6, G + 6.7, Z - 13.0), Vector3(14.6, G + 8.0, Z - 13.0), Vector3(6.0, G + 8.0, Z - 13.0), Vector3(6.0, G + 5.0, Z - 13.0), Vector3(6.0, G + 5.0, Z - 9.0)], 0.34)
	for i in 2:      # cheminées à vapeur
		var p := Vector3(-5.4 + i * 3.4, G + 6.0, Z - 6.6)
		_revol("titane", [Vector2(0.75, 0), Vector2(0.7, 3.6), Vector2(0.9, 3.8), Vector2(0.9, 4.3), Vector2(0.65, 4.3), Vector2(0.65, 3.9), Vector2(0, 3.9)], 24, _tr(p))
		_cylindre(p, 0.85, 4.3)
		_vapeur(p + Vector3.UP * 4.2, 1.7)
	var m := Vector3(-24.6, G, Z - 10.0)
	_box("beton", Vector3(2.6, 0.8, 2.6), m, Vector3.ZERO, 0.1)
	_treillis(m + Vector3.UP * 0.4, 13.0, 1.7)
	_antenne(m + Vector3.UP * 13.4, 3.0)
	_solide(Vector3(1.7, 14.0, 1.7), m + Vector3.UP * 7.0)
	for i in 3:
		var p := Vector3(-23.6 + i * 5.0, G, Z - 14.5)
		_solaire(p, 4.4, 2.8, Vector3(0.6, 0, 0), 1.5)
		_solide(Vector3(4.2, 2.4, 2.0), p + Vector3.UP * 1.2)

# ================= passerelles bordées de conduites chaudes ; trou = demi-ouverture au milieu du côté +X local (croisement)
func _pont(a: Vector3, b: Vector3, trou: float) -> void:
	var n := (b - a).normalized()
	var l := a.distance_to(b)
	var t := Transform3D(Basis(Vector3.UP.cross(n), Vector3.UP, n), a)
	_xbox("grille", Vector3(2.7, 0.1, l), t * _tr(Vector3(0, -0.05, l / 2)), 0.01)
	_bs(t, Vector3(2.8, 0.4, l), Vector3(0, -0.2, l / 2))
	for s: float in [-1.0, 1.0]:
		_xbox("titane", Vector3(0.18, 0.5, l), t * _tr(Vector3(s * 1.42, -0.22, l / 2)), 0.03)
		var bouts := [[0.0, l]]
		if trou > 0.0 and s < 0.0: bouts = [[0.0, l / 2 - trou], [l / 2 + trou, l]]
		for e: Array in bouts:
			var z0: float = e[0]
			var z1: float = e[1]
			_garde([t * Vector3(s * 1.42, 0, z0), t * Vector3(s * 1.42, 0, z1)], 1.1)
			_bs(t, Vector3(0.1, 1.1, z1 - z0), Vector3(s * 1.42, 0.55, (z0 + z1) / 2))
		if trou > 0.0 and s < 0.0: continue
		BatPlateforme.conduite(self, [t * Vector3(s * 2.0, -0.55, -0.2), t * Vector3(s * 2.0, -0.55, l + 0.2)], 0.4)
		_bs(t, Vector3(0.8, 0.8, l), Vector3(s * 2.0, -0.55, l / 2))
	var k := maxi(1, int(l / 9.0))
	for i in k if trou == 0.0 else 0:      # chevalets
		var z := l * (i + 0.5) / k
		_xbox("titane", Vector3(5.0, 0.36, 0.4), t * _tr(Vector3(0, -1.12, z)), 0.05)
		for s: float in [-1.0, 1.0]:
			_poutre("titane", t * Vector3(s * 1.5, -1.2, z), t * Vector3(s * 2.1, -DK - 1.0, z), 0.34, 0.34, 0.34, 0.04)
			_bs(t, Vector3(0.6, DK, 0.5), Vector3(s * 1.85, -1.2 - DK / 2, z))
			_revol("braise", [Vector2(0.3, 0.5), Vector2(0.34, 0.55), Vector2(0.34, 0.75), Vector2(0.3, 0.8)], 16, _tr(t * Vector3(s * 2.02, -DK, z)))
		for s: float in [-1.0, 1.0]: _cyl("titane", t * Vector3(s * 1.55, -1.4, z), t * Vector3(-s * 1.95, -3.6, z), 0.07, 8)

# montée depuis la terrasse de l usine, conduites jusqu à la façade
func _acces(x: float) -> void:
	var z0 := -52.4
	var z1 := -46.45
	var p := [Vector2(z0, G - 0.6), Vector2(z0, G + 0.02), Vector2(z1, DK), Vector2(z1, G - 1.8)]
	_ext("beton", p, _long_x(x), 2.9, 0.03)
	_solide_ext(p, _long_x(x), 2.9)
	var inc := atan2(DK - G, z1 - z0)
	_xbox("grille", Vector3(2.4, 0.04, 6.0), _tr(Vector3(x, (DK + G) / 2 + 0.03, (z0 + z1) / 2), Vector3(-inc, 0, 0)), 0.01)
	_xbox("danger", Vector3(2.7, 0.04, 0.4), _tr(Vector3(x, G + 0.12, z0 + 0.3), Vector3(-inc, 0, 0)), 0.01)
	for s: float in [-1.0, 1.0]:
		_garde([Vector3(x + s * 1.42, G + 0.1, z0 + 0.3), Vector3(x + s * 1.42, DK, z1)], 1.05)
		BatPlateforme.conduite(self, [Vector3(x + s * 2.0, DK - 0.55, z1 + 0.1), Vector3(x + s * 2.0, DK - 0.55, -59.5)], 0.4)
		_solide(Vector3(0.8, 2.6, 7.0), Vector3(x + s * 2.0, G + 1.2, -50.0))
		for z: float in [-48.0, -54.0]: _box("titane", Vector3(0.3, 2.2, 0.4), Vector3(x + s * 2.0, G + 0.4, z), Vector3.ZERO, 0.04)
	_box("fonce", Vector3(5.6, 0.3, 0.3), Vector3(x, DK + 2.6, -46.6), Vector3.ZERO, 0.05)      # portique d entrée
	for s: float in [-1.0, 1.0]:
		_box("fonce", Vector3(0.24, 4.6, 0.3), Vector3(x + s * 2.7, G + 2.2, -46.6), Vector3.ZERO, 0.04)
		_solide(Vector3(0.3, 4.6, 0.3), Vector3(x + s * 2.7, G + 2.2, -46.6))
	_box("orange", Vector3(2.2, 0.12, 0.06), Vector3(x, DK + 2.6, -46.42), Vector3.ZERO, 0.01)

# ================= camion citerne à six roues
func _citerne(t: Transform3D) -> void:
	for s: float in [-1.0, 1.0]:
		for z: float in [-1.9, 0.0, 1.9]:
			var q := t * Transform3D(Basis(Vector3.FORWARD, s * PI / 2), Vector3(s * 1.0, 0.62, z))
			_revol("cable", [Vector2(0.34, 0.1), Vector2(0.55, 0.12), Vector2(0.62, 0.2), Vector2(0.62, 0.48), Vector2(0.55, 0.56), Vector2(0.34, 0.54)], 28, q)
			_revol("acier", [Vector2(0.36, 0.14), Vector2(0.36, 0.5), Vector2(0.2, 0.56), Vector2(0.12, 0.62), Vector2(0, 0.62)], 20, q)
			for i in 14: _xbox("cable", Vector3(0.1, 0.36, 0.1), q * Transform3D(Basis(Vector3.UP, i * TAU / 14), Basis(Vector3.UP, i * TAU / 14) * Vector3(0, 0.34, 0.63)), 0.02)
			_cyl("fonce", t * Vector3(s * 0.5, 0.75, z), t * Vector3(s * 1.15, 0.62, z), 0.1, 10)
	_ext("fonce", [Vector2(-2.7, 0.8), Vector2(2.6, 0.8), Vector2(2.9, 1.1), Vector2(2.7, 1.3), Vector2(-2.7, 1.3)], t * _long_x(0), 1.5, 0.08)
	_ext("clair", [Vector2(1.2, 1.25), Vector2(2.9, 1.25), Vector2(3.0, 1.6), Vector2(2.5, 2.35), Vector2(1.5, 2.45), Vector2(1.2, 2.2)], t * _long_x(0), 1.9, 0.14)
	_xbox("dore", Vector3(1.6, 0.7, 0.08), t * _tr(Vector3(0, 1.98, 2.78), Vector3(-0.6, 0, 0)), 0.03)
	for s: float in [-1.0, 1.0]: _xbox("phare", Vector3(0.34, 0.16, 0.08), t * _tr(Vector3(s * 0.65, 1.42, 2.98)), 0.03)
	var ax := t * Transform3D(Basis(Vector3.RIGHT, PI / 2), Vector3(0, 2.05, 0))
	_revol("clair", [Vector2(0, -2.7), Vector2(0.5, -2.62), Vector2(0.82, -2.35), Vector2(0.92, -2.0), Vector2(0.92, 0.5), Vector2(0.8, 0.85), Vector2(0, 1.0)], 32, ax)
	for z: float in [-2.0, -0.8, 0.4]: _revol("titane", [Vector2(0.91, z - 0.09), Vector2(0.99, z - 0.06), Vector2(0.99, z + 0.06), Vector2(0.91, z + 0.09)], 32, ax)
	_revol("braise", [Vector2(0.925, -1.55), Vector2(0.96, -1.5), Vector2(0.96, -1.3), Vector2(0.925, -1.25)], 32, ax)
	_cyl("titane", t * Vector3(0, 2.9, -0.8), t * Vector3(0, 3.15, -0.8), 0.3, 18)
	_bs(t, Vector3(3.2, 1.3, 5.6), Vector3(0, 0.75, 0))
	_bs(t, Vector3(1.9, 1.7, 5.6), Vector3(0, 2.05, 0.1))
