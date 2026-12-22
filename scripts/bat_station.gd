class_name BatStation
extends BaseLunaire
# Station de transmission : c est elle qui envoie le signal aux robots (voir SignalPerdu). Socle de béton à contreforts, grand radar
# qui balaie le ciel, mât hélicoïdal, pylône émetteur, petites paraboles, et à droite (+X) un dôme vitré : la salle de contrôle,
# où l on entre par devant (+Z) ou par derrière. Dedans : noyau quantique, hologrammes, pupitres, passerelle, pont roulant.

const D := Vector3(17, 0, 0)        # centre de la salle
const RI := 9.6                     # son rayon
const SOL := 0.3
const HP := 3.55                    # hauteur des couloirs
const LP := 2.1                     # leur demi-largeur
const YD := 7.6
const RD := 10.6
const CD := 4.6
const PASS := 3.85                  # passerelle
const RADAR := Vector3(-6, 0, -0.5)
const CORPS := [[14.4, 14.4, -1.0], [14.2, 14.2, 0.6], [12.4, 12.2, 4.4], [11.9, 11.7, 4.7]]

var _tete: Node3D
var _holo: Array[Node3D] = []
var _mt_holo: StandardMaterial3D

func _mat(k: String) -> Material:
	match k:
		"mur": return _panneau("7e807f", Vector2(3.0, 1.9), 0.15, 0.6, 14.0)
		"col": return _panneau("9b9d9a", Vector2(2.4, 1.3), 0.25, 0.5, 10.5)
		"sol": return _panneau("4b4f54", Vector2(2.2, 2.2), 0.45, 0.42, 0.0, 0, "0b0b0c", 0.5, 0.15)
		"antenne": return _panneau("c4c6c3", Vector2(1.5, 1.5), 0.15, 0.45, 0.0, 0, "0b0b0c", 0.25, 0.25)
		"ecran": return _lampe(k, Color("2fb4d8"), 1.5)
		"cuivre": return BuildingSkin.worn(Color("a8673a"), 0.8, 0.38, 0.2, 0.4)
		"planete": return _lampe(k, Color("e08a4a"), 0.9)
	return super(k)

func _ready() -> void:
	portee = 130.0
	_radar()
	_corps()
	_aile()
	_mat_helice()
	_pylone()
	_anneau()
	_geodesique(D + Vector3.UP * CD, RD, YD)
	_solide(Vector3(6.0, 0.4, 6.0), D + Vector3.UP * (CD + RD - 0.35))
	_portail(Transform3D(Basis.IDENTITY, D))
	_portail(Transform3D(Basis(Vector3.UP, PI), D))
	_salle()
	_passerelle()
	_noyau()
	_eclairage()
	_finish()
	_hologrammes()
	ShieldStation.place(self, D + Vector3(8.3, SOL, 3.6))

# éclairage des façades (voir BaseLunaire._applique)
func _eclairage() -> void:
	_applique(Vector3(23.6, 4.4, 11.9), Vector3(0.6, 0, 0.8))
	_applique(Vector3(10.4, 4.4, 11.9), Vector3(-0.6, 0, 0.8))
	_applique(Vector3(-16.3, 4.3, -12.25), Vector3(0, 0, -1))
	_applique(Vector3(-24.6, 3.4, -8.95), Vector3(0, 0, -1))
	_applique(Vector3(-12, 4.3, 12.25), Vector3(0, 0, 1))
	_applique(Vector3(31.4, 4.2, 0), Vector3(1, 0, 0))
	# la grande parabole, éclairée par derrière
	_projecteur(Vector3(-11, 0, -19), Vector3(-11.3, 13.6, -12.7), 60.0)
	_lueur(D + Vector3(0, 9.5, 0), 14.0)

# prochain point à viser pour aller de p0 à but0 (coordonnées de la carte) : contourne la station, ou passe par ses deux portes
const EMPRISE := Rect2(-39.5, -20.0, 74.0, 40.0)

static func _carte(v: Vector2) -> Vector2: return Mars.STATION + Vector2(-v.y, v.x)      # du repère de la station à la carte
static func _local(v: Vector2) -> Vector2: return Vector2(v.y - Mars.STATION.y, Mars.STATION.x - v.x)

static func chemin(p0: Vector2, but0: Vector2) -> Vector2:
	var p := _local(p0)
	var but := _local(but0)
	if Geometry2D.get_closest_point_to_segment(Vector2(-3, 0), p, but).distance_to(Vector2(-3, 0)) > 48.0: return but0
	var c := Vector2(D.x, D.z)
	var q := p - c
	var r := q.length()
	var dedans := but.distance_to(c) < RI
	var s := signf((but.y if absf(but.y) > 0.5 else p.y) + 0.01)      # porte à prendre pour sortir
	if r < RI - 0.4:
		if dedans: return but0
		if absf(q.x) < 1.2 and q.y * s > 0.0: return _carte(c + Vector2(0, s * 25.0))
		var a := atan2(q.x, q.y)      # 0 = porte avant
		if r > 6.2 and absf(a) > 0.33 and absf(a) < 1.5: return _carte(c + Vector2(0, 7.5).rotated(-signf(a) * maxf(0.0, absf(a) - 0.4)))
		if r > 5.2: return _carte(c + q.normalized() * 4.2)
		var porte := Vector2(0, s)
		return _carte(c + q.normalized().rotated(signf(q.cross(porte)) * minf(0.6, absf(q.angle_to(porte)))) * 4.4)
	if absf(q.x) < (1.4 if dedans else LP + 0.5) and absf(q.y) < (27.0 if dedans else 22.5):      # dans un couloir
		return _carte(c + Vector2(0, signf(q.y) * (4.4 if dedans else 25.0)))
	return _carte(_contourne(p, c + Vector2(0, signf(p.y + 0.01) * 25.0) if dedans else but, EMPRISE))

func _bs(t: Transform3D, s: Vector3, p: Vector3) -> void:
	var q := t * _tr(p)
	_solide(s, q.origin, q.basis.get_euler())

# ================= le grand radar
func _radar() -> void:
	# tête mobile (repère : axe de rotation à l origine), construite à part
	var y0 := 6.6
	_revol("fonce", [Vector2(3.0, -6.6), Vector2(3.2, -6.4), Vector2(3.2, -5.7), Vector2(2.6, -5.4), Vector2(0, -5.4)], 48)
	_revol("orange", [Vector2(3.21, -6.1), Vector2(3.24, -6.05), Vector2(3.21, -6.0)], 48)
	for s: float in [-1.0, 1.0]:
		# flasques de la fourche
		_ext("clair", [Vector2(-2.6, -5.5), Vector2(2.4, -5.5), Vector2(2.1, -3.4), Vector2(1.3, -1.0), Vector2(1.35, 0.5), Vector2(0.6, 1.35), Vector2(-0.6, 1.35), Vector2(-1.35, 0.5), Vector2(-1.5, -1.6), Vector2(-2.6, -3.8)], _long_x(s * 2.55), 0.9, 0.14)
		_ext("titane", [Vector2(-1.5, -5.0), Vector2(1.4, -5.0), Vector2(0.9, -2.6), Vector2(-0.9, -2.6)], _long_x(s * 3.08), 0.24, 0.07)
		_cyl("fonce", Vector3(s * 2.0, 0, 0), Vector3(s * 3.35, 0, 0), 0.95, 36)
		_cyl("acier", Vector3(s * 3.3, 0, 0), Vector3(s * 3.5, 0, 0), 0.6, 28)
		_cyl("jaune", Vector3(s * 3.05, 0, 0), Vector3(s * 3.2, 0, 0), 1.05, 36)
		for i in 8: _cyl("noir", Vector3(s * 3.34, sin(i * TAU / 8) * 0.78, cos(i * TAU / 8) * 0.78), Vector3(s * 3.42, sin(i * TAU / 8) * 0.78, cos(i * TAU / 8) * 0.78), 0.07, 8)
		_verin(Vector3(s * 1.5, -5.0, -1.9), Vector3(s * 1.5, -1.0, -2.0), 0.24)
	_cyl("titane", Vector3(-2.2, 0, 0), Vector3(2.2, 0, 0), 0.7, 28)
	# antenne : axe +Y de t, penché vers l avant
	var b := Basis(Vector3.RIGHT, deg_to_rad(48.0))
	var t := Transform3D(b, b * Vector3(0, 1.6, 0))
	_tronc_t("fonce", t * _tr(Vector3(0, -2.4, 0)), Vector3(3.2, 2.2, 2.8))
	_tronc_t("titane", t * _tr(Vector3(0, -3.6, 0)), Vector3(2.2, 1.6, 2.0))
	_xbox("beton", Vector3(2.8, 1.0, 2.4), t * _tr(Vector3(0, -4.4, 0)), 0.12)
	var R := 10.0
	var y := func(r: float) -> float: return 3.0 * pow(r / R, 2)
	var dos := []
	var face := []
	for i in 15:
		var r := R * i / 14.0
		dos.append(Vector2(r, y.call(r) - 0.16))
		face.append(Vector2(r, y.call(r)))
	face.reverse()
	_revol("nervure", dos, 96, t)
	_revol("antenne", face, 96, t)
	_revol("titane", [Vector2(R - 0.12, 2.75), Vector2(R + 0.2, 2.8), Vector2(R + 0.2, 3.12), Vector2(R - 0.12, 3.12), Vector2(R - 0.12, 2.75)], 96, t)
	_revol("clair", [Vector2(0, -1.4), Vector2(1.9, -1.4), Vector2(3.0, 0.1), Vector2(2.4, 0.1)], 40, t)
	for i in 24:      # nervures au dos, joints sur la face
		var u := t * Transform3D(Basis(Vector3.UP, i * TAU / 24), Vector3.ZERO)
		var q := []
		for k in 7: q.append(Vector2(2.4 + k * 1.24, y.call(2.4 + k * 1.24) - 0.12))
		for k in 7: q.append(Vector2(2.4 + (6 - k) * 1.24, y.call(2.4 + (6 - k) * 1.24) - 0.2 - 0.75 * (k + 0.6) / 7.0))
		_ext("titane", q, u * _long_x(0), 0.12, 0.02)
		for k in 6:
			var r0 := 1.4 + k * 1.4
			var a := Vector3(0, y.call(r0) + 0.015, r0)
			var c := Vector3(0, y.call(r0 + 1.4) + 0.015, r0 + 1.4)
			_cyl("fonce", u * a, u * c, 0.018, 4)
	for r: float in [2.8, 4.6, 6.4, 8.2]:
		_revol("fonce", [Vector2(r + 0.03, y.call(r) + 0.012), Vector2(r, y.call(r) + 0.03), Vector2(r - 0.03, y.call(r) + 0.012)], 96, t)
	for r: float in [4.6, 7.4]: _revol("titane", [Vector2(r - 0.1, y.call(r) - 0.8), Vector2(r + 0.1, y.call(r) - 0.8), Vector2(r + 0.1, y.call(r) - 0.55), Vector2(r - 0.1, y.call(r) - 0.55), Vector2(r - 0.1, y.call(r) - 0.8)], 64, t)
	# trépied et source
	var fo := Vector3(0, 8.2, 0)
	for i in 4:
		var u := Basis(Vector3.UP, i * TAU / 4 + PI / 4)
		var p := u * Vector3(0, y.call(6.6), 6.6)
		_poutre("titane", t * p, t * (fo + u * Vector3(0, 0, 0.45)), 0.3, 0.34, 0.24, 0.05)
		_xbox("fonce", Vector3(0.7, 0.3, 0.7), t * Transform3D(u, p), 0.08)
	_revol("clair", [Vector2(0, 7.3), Vector2(0.45, 7.3), Vector2(0.95, 7.7), Vector2(0.95, 8.5), Vector2(0.5, 9.0), Vector2(0, 9.0)], 28, t)
	_revol("cyan", [Vector2(0, 7.27), Vector2(0.4, 7.28)], 24, t)
	_revol("orange", [Vector2(0.96, 8.05), Vector2(0.99, 8.12), Vector2(0.96, 8.2)], 28, t)
	_cyl("acier", t * Vector3(0, 9.0, 0), t * Vector3(0, 11.2, 0), 0.09, 10)
	_cyl("acier", t * Vector3(0, 11.2, 0), t * Vector3(0, 12.8, 0), 0.04, 8)
	_revol("clair", [Vector2(0, 0.3), Vector2(1.1, 0.12), Vector2(1.3, 0.05)], 32, t * _tr(Vector3(0, 0.05, 0)))
	_cyl("acier", t * Vector3(0, 0.3, 0), t * Vector3(0, 1.3, 0), 0.3, 18)
	for i in 6: _xbox("rouge", Vector3(0.22, 0.14, 0.14), t * Transform3D(Basis(Vector3.UP, i * TAU / 6), Vector3.ZERO) * _tr(Vector3(0, 3.0, R + 0.26)), 0.03)
	_tete = Node3D.new()
	_tete.position = RADAR + Vector3.UP * (8.0 + y0)
	var mi := MeshInstance3D.new()
	mi.mesh = _mesh()
	mi.layers |= BuildingSkin.LAYER
	_tete.add_child(mi)
	add_child(_tete)
	_st = {}
	# piédestal fixe
	var c := RADAR
	_tronc("beton", c, [[7.0, 7.0, 4.5], [6.6, 6.6, 5.4], [5.6, 5.6, 6.3]], 2.6)
	_revol("clair", [Vector2(5.2, 6.2), Vector2(5.2, 6.8), Vector2(4.4, 7.3), Vector2(3.9, 7.3), Vector2(3.7, 8.0), Vector2(0, 8.0)], 64, _tr(c))
	_revol("noir", [Vector2(5.21, 6.4), Vector2(5.25, 6.45), Vector2(5.21, 6.65)], 64, _tr(c))
	for i in 12:
		var u := Transform3D(Basis(Vector3.UP, i * TAU / 12), c)
		_ext("titane", [Vector2(3.7, 6.7), Vector2(5.3, 6.7), Vector2(5.1, 7.1), Vector2(4.0, 7.95), Vector2(3.7, 7.95)], u * _long_x(0), 0.4, 0.06)
	for i in 8:
		var u := Transform3D(Basis(Vector3.UP, i * TAU / 8 + PI / 8), c)
		_xbox("fonce", Vector3(1.8, 0.5, 0.2), u * _tr(Vector3(0, 5.0, 6.65), Vector3(-0.4, 0, 0)), 0.05)
	_solide_tronc(c, [[7.0, 7.0, 4.5], [6.6, 6.6, 5.4], [5.6, 5.6, 6.3]])
	_cylindre(c + Vector3.UP * 6.2, 4.6, 1.8)
	_cylindre(c + Vector3.UP * 8.0, 3.0, 7.4)
	_bille(Vector3(15.0, 9.0, 15.0), c + Vector3(0, 17.5, 1.2))
	_garde([c + Vector3(-5.2, 6.3, 5.2), c + Vector3(5.2, 6.3, 5.2)], 1.0)

func _tronc_t(k: String, t: Transform3D, s: Vector3) -> void:
	_xbox(k, s, t, 0.3)

# ================= le socle
func _corps() -> void:
	var c := Vector3(-6, 0, 0)
	_tronc("mur", c, CORPS, 6.0)
	_solide_tronc(c, CORPS)
	_tronc("titane", c, [[14.75, 14.75, -1.0], [14.65, 14.65, 0.25], [14.2, 14.2, 0.5]], 6.1)
	_tronc("clair", c, [[11.6, 11.4, 4.6], [11.4, 11.2, 5.0]], 5.0)
	for z: float in [-1.0, 1.0]:
		var pente := z * -0.476
		for i in 4:      # contreforts massifs
			var x: float = -6.0 + [-7.9, -3.2, 3.2, 7.9][i]
			var p := [Vector2(z * 11.0, -1.0), Vector2(z * 16.0, -1.0), Vector2(z * 15.8, 0.7), Vector2(z * 13.4, 5.0), Vector2(z * 12.6, 5.6), Vector2(z * 10.6, 5.6)]
			_ext("clair", p, _long_x(x), 1.25, 0.16)
			_solide_ext(p, _long_x(x), 1.25)
			_xbox("titane", Vector3(0.7, 1.6, 0.14), _tr(Vector3(x, 2.9, z * 14.67), Vector3(-z * 0.508, 0, 0)), 0.04)
		# entre eux : portes, panneaux solaires, aérations
		for i in 3:
			var x: float = -6.0 + [-5.55, 0.0, 5.55][i]
			var f := _tr(Vector3(x, 2.3, z * 13.42), Vector3(-z * 0.476, 0, 0))
			if i == 1:
				_ext("noir", [Vector2(z * 12.0, 0), Vector2(z * 14.45, 0), Vector2(z * 13.2, 3.0), Vector2(z * 12.0, 3.0)], _long_x(x), 3.6, 0.02)
				_xbox("fonce", Vector3(3.3, 2.8, 0.12), _tr(Vector3(x, 1.5, z * 14.05), Vector3(-z * 0.4, 0, 0)), 0.03)
				for k in 5: _xbox("titane", Vector3(3.2, 0.12, 0.1), _tr(Vector3(x, 0.4 + k * 0.52, z * (14.5 - k * 0.22)), Vector3(-z * 0.4, 0, 0)), 0.02)
				_xbox("danger", Vector3(3.6, 0.35, 0.1), _tr(Vector3(x, 3.1, z * 13.25), Vector3(-z * 0.476, 0, 0)), 0.01)
				_xbox("orange", Vector3(1.6, 0.1, 0.08), _tr(Vector3(x, 3.6, z * 13.0), Vector3(-z * 0.476, 0, 0)), 0.01)
				for r: float in [-0.9, 0.9]: _box("acier", Vector3(0.15, 0.14, 6.0), Vector3(x + r, 0.05, z * 17.4), Vector3.ZERO, 0.02)
				for k in 6: _box("beton", Vector3(2.5, 0.16, 0.4), Vector3(x, -0.04, z * (15.2 + k * 0.9)), Vector3.ZERO, 0.04)
			else:
				_aeration(f * Vector3(-0.7, 0.1, z * 0.05), 1.5, 1.5, f.basis.z * z)
				for k in 3: _capsule_x("acier" if k != 1 else "cuivre", f * Vector3(0.75 + k * 0.42, 0, z * 0.12), f.basis.y, 1.5, 0.16)
				_xbox("orange", Vector3(1.4, 0.08, 0.08), f * _tr(Vector3(0, 1.35, z * 0.04)), 0.01)
			# panneaux solaires, sur le bord du toit
			if i != 1 or z < 0:
				var so := _tr(Vector3(x, 5.5, z * 9.7), Vector3(z * 0.34, 0, 0))
				_xbox("fonce", Vector3(3.9, 0.12, 2.5), so, 0.03)
				_xbox("solaire", Vector3(3.7, 0.05, 2.3), so.translated_local(Vector3(0, 0.08, 0)), 0.01)
		_box("jaune", Vector3(16.0, 0.1, 0.06), Vector3(-6, 4.42, z * 12.28), Vector3.ZERO, 0.01)
	var g := RandomNumberGenerator.new()
	g.seed = 12
	for i in 14:      # trappes et coffrets sur le toit
		var s := Vector3(g.randf_range(0.7, 1.5), g.randf_range(0.25, 0.7), g.randf_range(0.6, 1.2))
		var a := g.randf() * TAU
		var p := Vector3(-6 + cos(a) * 9.2, 5.0, sin(a) * 8.4)
		_box(["titane", "fonce", "clair"][i % 3], s, p + Vector3.UP * s.y / 2, Vector3.ZERO, 0.05)
	_coude("cuivre", [Vector3(-14.0, 5.25, 8.0), Vector3(-14.0, 5.25, 2.0), Vector3(-10, 5.25, 2.0)], 0.16)
	_echelle(Vector3(-14.6, 4.9, -14.0), 0.6, Vector3.FORWARD)

func _capsule_x(k: String, p: Vector3, d: Vector3, l: float, r: float) -> void:
	_cyl(k, p - d * l / 2, p + d * l / 2, r, 16)
	for s: float in [-1.0, 1.0]: _boule(k, p + d * s * l / 2, r, 10)

# aile gauche, plus basse, avec les petites paraboles
func _aile() -> void:
	var c := Vector3(-25, 0, 0)
	var n := [[8.6, 10.6, -1.0], [8.4, 10.4, 0.5], [7.2, 8.9, 3.4], [6.9, 8.6, 3.65]]
	_tronc("mur", c, n, 4.0)
	_solide_tronc(c, n)
	_tronc("titane", c, [[8.9, 10.9, -1.0], [8.8, 10.8, 0.2], [8.4, 10.4, 0.45]], 4.1)
	for z: float in [-1.0, 1.0]:
		for x: float in [-28.6, -24.4, -20.4]:
			var p := [Vector2(z * 8.0, -1.0), Vector2(z * 11.8, -1.0), Vector2(z * 11.6, 0.6), Vector2(z * 9.7, 4.2), Vector2(z * 8.0, 4.2)]
			_ext("nervure", p, _long_x(x), 0.9, 0.12)
			_solide_ext(p, _long_x(x), 0.9)
		for x: float in [-26.5, -22.4]:
			var f := _tr(Vector3(x, 1.95, z * 9.68), Vector3(-z * 0.477, 0, 0))
			_xbox("fonce", Vector3(2.6, 2.1, 0.14), f, 0.05)
			_xbox("titane", Vector3(2.2, 0.9, 0.12), f * _tr(Vector3(0, 0.45, z * 0.06)), 0.04)
			_xbox("vitre", Vector3(2.0, 0.4, 0.1), f * _tr(Vector3(0, -0.4, z * 0.06)), 0.03)
	for z: float in [-4.4, 0.0, 4.4]:
		var p := [Vector2(7.0, -1.0), Vector2(9.6, -1.0), Vector2(9.4, 0.6), Vector2(8.0, 4.0), Vector2(6.6, 4.0)]
		var u := Transform3D(Basis(Vector3.UP, -PI / 2), Vector3(-25, 0, z)) * _long_x(0)
		_ext("nervure", p, u, 0.9, 0.12)
		_solide_ext(p, u, 0.9)
		if z != 0.0: _box("solaire", Vector3(2.6, 0.08, 1.9), Vector3(-29.6, 4.1, z * 0.52), Vector3(0, 0, 0.2), 0.02)
	# rails et tube vers l ouest
	for z: float in [-2.2, 2.2]:
		_xbox("titane", Vector3(3.6, 1.6, 1.7), _tr(Vector3(-34.6, 0.5, z)), 0.14)
		_xbox("cyan", Vector3(3.0, 0.08, 0.06), _tr(Vector3(-34.6, 0.9, z + 0.87)), 0.01)
		_cyl("acier", Vector3(-36.3, 0.6, z), Vector3(-38.6, 0.6, z), 0.34, 18)
		_solide(Vector3(5.6, 1.9, 1.7), Vector3(-35.6, 0.35, z))
	_parabole(Vector3(-28.8, 3.65, -5.0), 1.9, Vector3(-0.7, 0.9, 0.5), 1.7)
	_parabole(Vector3(-27.4, 3.65, 4.6), 3.1, Vector3(-0.5, 0.8, 0.9), 2.4)
	_parabole(Vector3(-20.6, 3.65, 5.6), 1.7, Vector3(0.3, 0.9, 0.8), 1.9)
	for e: Array in [[Vector3(-28.8, 4.6, -5.0), 1.2], [Vector3(-27.4, 5.0, 4.6), 1.8], [Vector3(-20.6, 4.7, 5.6), 1.2]]: _cylindre(e[0] - Vector3.UP, e[1] * 0.6, 3.0)

# mât hélicoïdal : cœur lumineux, deux hélices d acier
func _mat_helice() -> void:
	var c := Vector3(-22.4, 0, -3.0)
	_tronc("beton", c, [[3.0, 3.0, 3.4], [2.8, 2.8, 6.4], [2.1, 2.1, 7.4]], 1.1)
	for a in 4: _aeration(c + Basis(Vector3.UP, a * PI / 2) * Vector3(0, 5.0, 2.9), 1.6, 0.9, Basis(Vector3.UP, a * PI / 2) * Vector3.BACK)
	var t := _tr(c)
	_revol("clair", [Vector2(2.0, 7.3), Vector2(1.9, 8.0), Vector2(1.3, 8.5), Vector2(0, 8.5)], 32, t)
	_revol("cyan", [Vector2(0.42, 8.5), Vector2(0.42, 18.2)], 24, t)
	for y: float in [10.2, 13.3, 16.4]: _revol("titane", [Vector2(0.4, y - 0.14), Vector2(0.62, y - 0.1), Vector2(0.62, y + 0.1), Vector2(0.4, y + 0.14)], 24, t)
	for h in 2:
		var av := Vector3.ZERO
		for i in 73:
			var a := h * PI + i * TAU / 24
			var p := c + Vector3(cos(a) * 1.15, 8.5 + i * 0.134, sin(a) * 1.15)
			if i > 0: _cyl("acier", av, p, 0.17, 10)
			if i % 6 == 3: _cyl("titane", c + Vector3(0, p.y - c.y, 0), p, 0.07, 8)
			av = p
	_revol("clair", [Vector2(0, 18.1), Vector2(1.5, 18.1), Vector2(1.7, 18.5), Vector2(1.5, 19.1), Vector2(0.8, 19.6), Vector2(0.6, 20.6), Vector2(0, 20.6)], 32, t)
	_revol("rouge", [Vector2(1.71, 18.45), Vector2(1.74, 18.5), Vector2(1.7, 18.58)], 32, t)
	_antenne(c + Vector3.UP * 20.5, 5.0)
	for i in 3: _cyl("acier", c + Vector3(cos(i * 2.1) * 1.1, 19.2, sin(i * 2.1) * 1.1), c + Vector3(cos(i * 2.1) * 1.1, 21.6, sin(i * 2.1) * 1.1), 0.04, 6)
	_solide(Vector3(5.8, 4.2, 5.8), c + Vector3.UP * 5.4)
	_cylindre(c + Vector3.UP * 7.4, 1.4, 13.0)

# pylône émetteur : tube de verre plein de lumière
func _pylone() -> void:
	var c := Vector3(5.2, 0, -10.6)
	var t := _tr(c)
	_tronc("beton", c, [[3.2, 3.2, -1.0], [3.0, 3.0, 5.6], [2.4, 2.4, 6.4]], 1.2)
	_solide(Vector3(6.2, 7.4, 6.2), c + Vector3.UP * 2.7)
	_revol("clair", [Vector2(2.3, 6.3), Vector2(2.3, 7.4), Vector2(1.7, 8.0), Vector2(1.7, 9.6), Vector2(2.0, 9.9), Vector2(2.0, 10.4), Vector2(0, 10.4)], 40, t)
	_revol("noir", [Vector2(1.71, 8.4), Vector2(1.75, 8.5), Vector2(1.71, 9.2)], 40, t)
	_revol("cyan", [Vector2(0.75, 10.4), Vector2(0.75, 16.4)], 28, t)
	_revol("dome", [Vector2(1.45, 10.4), Vector2(1.45, 16.4)], 40, t)
	for i in 6: _cyl("titane", c + Vector3(cos(i * TAU / 6) * 1.6, 10.2, sin(i * TAU / 6) * 1.6), c + Vector3(cos(i * TAU / 6) * 1.6, 16.6, sin(i * TAU / 6) * 1.6), 0.1, 8)
	for y: float in [12.4, 14.4]: _revol("titane", [Vector2(1.44, y - 0.12), Vector2(1.72, y - 0.1), Vector2(1.72, y + 0.1), Vector2(1.44, y + 0.12)], 40, t)
	_revol("clair", [Vector2(0, 16.4), Vector2(2.0, 16.4), Vector2(2.0, 17.2), Vector2(1.5, 17.7), Vector2(1.4, 18.6), Vector2(0.7, 19.2), Vector2(0, 19.2)], 40, t)
	_revol("orange", [Vector2(2.01, 16.75), Vector2(2.04, 16.8), Vector2(2.01, 16.86)], 40, t)
	_antenne(c + Vector3.UP * 19.1, 4.4)
	for i in 4: _cyl("acier", c + Vector3(cos(i * TAU / 4 + 0.6) * 1.5, 17.4, sin(i * TAU / 4 + 0.6) * 1.5), c + Vector3(cos(i * TAU / 4 + 0.6) * 1.5, 20.6, sin(i * TAU / 4 + 0.6) * 1.5), 0.07, 8)
	_cylindre(c + Vector3.UP * 6.4, 1.8, 12.8)
	_lumiere(c + Vector3(0, 13.4, 0), Color("6fe0f0"), 12.0, 2.0)
	# deux petites cheminées
	for x: float in [-0.6, -3.0]:
		var p := Vector3(x, 0, -11.0)
		_revol("clair", [Vector2(0.85, 4.6), Vector2(0.8, 8.4), Vector2(1.0, 8.6), Vector2(1.0, 9.2), Vector2(0.75, 9.2), Vector2(0.75, 8.8), Vector2(0, 8.8)], 24, _tr(p))
		_cylindre(p + Vector3.UP * 4.6, 0.95, 4.6)
		_vapeur(p + Vector3.UP * 9.1, 1.4)

# ================= la salle de contrôle, dehors
func _anneau() -> void:
	var t := _tr(D)
	var prof := [Vector2(RI, -1.0), Vector2(15.0, -1.0), Vector2(14.8, 0.6), Vector2(13.2, 4.3), Vector2(11.8, 5.2), Vector2(11.8, 6.6), Vector2(RI, 6.6), Vector2(RI, -1.0)]
	for k in 2:
		var a0 := deg_to_rad(13.0 + k * 180.0)
		var a1 := deg_to_rad(167.0 + k * 180.0)
		_revol("mur", prof, 52, t, a0, a1, false, true)
		_revol("titane", [Vector2(14.9, -1.0), Vector2(15.3, -1.0), Vector2(15.2, 0.3), Vector2(14.85, 0.45)], 52, t, a0, a1)
		_revol("jaune", [Vector2(13.42, 3.86), Vector2(13.48, 3.86), Vector2(13.42, 4.02), Vector2(13.36, 4.02)], 52, t, a0, a1)
		for i in 18:
			var l := []
			var h := []
			for e in 2:
				var a := lerpf(a0, a1, (i + e) / 18.0)
				var r := Vector3(sin(a), 0, cos(a))
				for p: Vector2 in [Vector2(RI, -1.0), Vector2(15.1, -1.0), Vector2(14.8, 0.6), Vector2(13.2, 4.3), Vector2(RI, 5.2)]: l.append(D + r * p.x + Vector3.UP * p.y)
				for p: Vector2 in [Vector2(RI, 5.1), Vector2(11.8, 5.1), Vector2(11.8, 7.7), Vector2(9.9, 7.7)]: h.append(D + r * p.x + Vector3.UP * p.y)
			_convexe(l)
			_convexe(h)
	for i in 9:      # contreforts, du côté libre
		var a := 26.0 + i * 16.0
		var u := Transform3D(Basis(Vector3.UP, deg_to_rad(a)), D)
		_ext("clair", [Vector2(13.4, -1.0), Vector2(16.4, -1.0), Vector2(16.2, 0.7), Vector2(14.2, 4.5), Vector2(12.4, 5.7), Vector2(11.7, 5.7), Vector2(12.6, 4.4)], u * _long_x(0), 0.9, 0.12)
		_solide_ext([Vector2(13.4, -1.0), Vector2(16.4, -1.0), Vector2(16.2, 0.7), Vector2(14.2, 4.5), Vector2(13.0, 4.5)], u * _long_x(0), 0.9)
		if i == 8: continue
		var f := Transform3D(Basis(Vector3.UP, deg_to_rad(a + 8.0)), D) * _tr(Vector3(0, 2.35, 14.1), Vector3(-0.408, 0, 0))
		if i % 3 == 1: _aeration(f * Vector3(0, 0, 0.05), 1.7, 1.2, f.basis.z)
		else:
			_xbox("fonce", Vector3(2.0, 1.5, 0.12), f, 0.05)
			_xbox("vitre" if i % 3 == 0 else "titane", Vector3(1.6, 0.6, 0.12), f * _tr(Vector3(0, 0.25, 0.05)), 0.03)
			_xbox("cyan", Vector3(0.7, 0.07, 0.06), f * _tr(Vector3(0, -0.45, 0.07)), 0.01)
	_revol("col", [Vector2(9.7, 6.4), Vector2(12.1, 6.4), Vector2(12.3, 6.8), Vector2(12.0, 7.3), Vector2(11.0, YD + 0.1), Vector2(10.0, YD + 0.1), Vector2(9.7, 7.1), Vector2(9.7, 6.4)], 84, t)
	_revol("noir", [Vector2(12.26, 6.84), Vector2(12.32, 6.88), Vector2(12.16, 7.16), Vector2(12.1, 7.14)], 84, t)
	for i in 14: _xbox("cyan", Vector3(0.7, 0.09, 0.05), Transform3D(Basis(Vector3.UP, i * TAU / 14 + 0.2), D) * _tr(Vector3(0, 7.0, 12.24), Vector3(-0.4, 0, 0)), 0.01)

# entrée : couloir droit vers la salle (+Z de t vers l extérieur)
func _portail(t: Transform3D) -> void:
	var mur := [Vector2(RI - 0.1, -1.0), Vector2(18.4, -1.0), Vector2(18.2, 0.5), Vector2(16.2, 4.6), Vector2(14.8, 5.4), Vector2(11.6, 6.5), Vector2(RI - 0.1, 6.5)]
	var toit := [Vector2(RI - 0.1, HP), Vector2(16.7, HP), Vector2(16.2, 4.6), Vector2(14.8, 5.35), Vector2(11.6, 6.45), Vector2(RI - 0.1, 6.45)]
	for s: float in [-1.0, 1.0]:
		var u := t * _long_x(s * (LP + 0.7))
		_ext("clair", mur, u, 1.4, 0.14)
		_solide_ext(mur, u, 1.4)
		_ext("titane", [Vector2(17.0, -1.0), Vector2(19.6, -1.0), Vector2(19.4, 0.4), Vector2(17.4, 3.1), Vector2(16.6, 3.1)], t * _long_x(s * (LP + 0.9)), 0.7, 0.09)
		_solide_ext([Vector2(17.0, -1.0), Vector2(19.6, -1.0), Vector2(19.4, 0.4), Vector2(17.4, 3.1)], t * _long_x(s * (LP + 0.9)), 0.7)
		_xbox("cyan", Vector3(0.08, 2.8, 0.07), t * _tr(Vector3(s * (LP + 0.1), 1.9, 17.55), Vector3(-0.454, 0, 0)), 0.01)
		_xbox("cyan", Vector3(0.05, 0.07, 6.4), t * _tr(Vector3(s * (LP - 0.02), 1.0, 13.2)), 0.01)
		_xbox("danger", Vector3(0.3, 0.08, 3.2), t * _tr(Vector3(s * 1.95, 0.17, 19.9), Vector3(0.085, 0, 0)), 0.02)
		for i in 3:
			_xbox("titane", Vector3(0.3, 2.8, 0.45), t * _tr(Vector3(s * (LP - 0.13), 1.7, 10.6 + i * 2.4)), 0.05)
			_xbox("blanche", Vector3(0.05, 1.2, 0.1), t * _tr(Vector3(s * (LP - 0.3), 1.7, 10.6 + i * 2.4)), 0.01)
		_ext("clair", [Vector2(10.9, 6.0), Vector2(14.0, 5.6), Vector2(13.4, 6.8), Vector2(11.9, 8.4), Vector2(11.0, 8.6), Vector2(10.6, 8.2)], t * _long_x(s * 1.3), 0.8, 0.12)
	_ext("beton", toit, t * _long_x(0), LP * 2 + 0.2, 0.05)
	_solide_ext(toit, t * _long_x(0), LP * 2 + 0.2)
	_xbox("noir", Vector3(3.0, 0.32, 0.06), t * _tr(Vector3(0, 4.0, 16.52), Vector3(-0.454, 0, 0)), 0.02)
	_xbox("orange", Vector3(2.4, 0.09, 0.06), t * _tr(Vector3(0, 4.35, 16.36), Vector3(-0.454, 0, 0)), 0.01)
	_xbox("fonce", Vector3(LP * 2, 0.6, 9.4), t * _tr(Vector3(0, 0, 13.9)), 0.03)
	_bs(t, Vector3(LP * 2, 0.6, 9.4), Vector3(0, 0, 13.9))
	var ra := [Vector2(18.5, -1.0), Vector2(21.8, -1.0), Vector2(21.8, 0.02), Vector2(18.5, SOL)]
	_ext("titane", ra, t * _long_x(0), LP * 2, 0.05)
	_solide_ext(ra, t * _long_x(0), LP * 2)
	_xbox("grille", Vector3(1.6, 0.04, 8.8), t * _tr(Vector3(0, SOL + 0.01, 13.9)), 0.01)
	_lumiere(t * Vector3(0, 2.8, 14.0), Color("bfeaf5"), 7.0, 1.5)

# ================= dedans
func _salle() -> void:
	var t := _tr(D)
	_revol("sol", [Vector2(RI + 0.2, SOL), Vector2(0, SOL)], 72, t)
	_cylindre(D + Vector3.UP * -0.9, RI + 0.3, SOL + 0.9)
	for e: Array in [[3.9, "cyan", 0.06], [6.9, "blanche", 0.05], [2.9, "danger", 0.4]]: _revol(e[1], [Vector2(e[0] + e[2], SOL + 0.015), Vector2(e[0], SOL + 0.015)], 72, t)
	for s: float in [-1.0, 1.0]:      # chemins rayés vers les deux portes
		for x: float in [-1.0, 1.0]: _box("danger", Vector3(0.3, 0.03, 5.8), D + Vector3(x * 1.5, SOL + 0.01, s * 6.6), Vector3.ZERO, 0.005)
		_box("grille", Vector3(2.4, 0.03, 5.8), D + Vector3(0, SOL + 0.005, s * 6.6), Vector3.ZERO, 0.005)
	for i in 28:      # paroi : pilastres, écrans, lampes
		var a := i * 360.0 / 28.0 + 6.43
		var pres := minf(absf(wrapf(a, -180, 180)), 180.0 - absf(wrapf(a, -180, 180)))
		var u := Transform3D(Basis(Vector3.UP, deg_to_rad(a)), D)
		if pres > 14.0:
			_xbox("clair", Vector3(0.4, 6.4, 0.4), Transform3D(Basis(Vector3.UP, deg_to_rad(a - 6.43)), D) * _tr(Vector3(0, 3.4, RI - 0.1)), 0.08)
			_xbox("fonce", Vector3(1.5, 2.3, 0.14), u * _tr(Vector3(0, 1.9, RI - 0.05)), 0.04)
			_xbox("ecran" if i % 3 else "titane", Vector3(1.15, 0.7, 0.08), u * _tr(Vector3(0, 2.3, RI - 0.13)), 0.02)
			for r in 3: _xbox(["cyan", "orange", "cyan"][r], Vector3(0.2, 0.05, 0.05), u * _tr(Vector3(-0.35 + r * 0.35, 1.35, RI - 0.13)), 0.01)
		_xbox("fonce", Vector3(1.6, 1.7, 0.14), u * _tr(Vector3(0, 5.35, RI - 0.05)), 0.04)
		if i % 2: _xbox("ecran", Vector3(1.2, 0.75, 0.08), u * _tr(Vector3(0, 5.2, RI - 0.13)), 0.02)
		_xbox("blanche", Vector3(1.1, 0.07, 0.08), u * _tr(Vector3(0, 6.35, RI - 0.12)), 0.01)
	# pupitres en arc, de part et d autre du chemin d entrée
	for s: float in [-1.0, 1.0]:
		for i in 4:
			var u := Transform3D(Basis(Vector3.UP, s * deg_to_rad(32.0 + i * 13.0)), D)
			_pupitre(u * _tr(Vector3(0, SOL, 6.1)), i)
		var l := []
		for i in 2: for r: float in [5.6, 6.7]: for y: float in [SOL, SOL + 1.1]: l.append(D + Basis(Vector3.UP, s * deg_to_rad(26.0 + i * 25.5)) * Vector3(0, y, r))
		_convexe(l)
		l = []
		for i in 2: for r: float in [5.6, 6.7]: for y: float in [SOL, SOL + 1.1]: l.append(D + Basis(Vector3.UP, s * deg_to_rad(51.5 + i * 26.0)) * Vector3(0, y, r))
		_convexe(l)
	# caisses et câbles au sol
	for e: Array in [[Vector3(-7.0, 0, -4.6), 1.3, 0.3], [Vector3(-5.9, 0, -5.9), 1.0, 0.8], [Vector3(6.6, 0, -5.2), 1.2, -0.5]]:
		var p: Vector3 = D + e[0] + Vector3.UP * (SOL + e[1] / 2)
		_box("titane", Vector3.ONE * e[1], p, Vector3(0, e[2], 0), 0.1)
		_box("jaune", Vector3(e[1] * 1.02, 0.1, e[1] * 1.02), p, Vector3(0, e[2], 0), 0.02)
		_solide(Vector3.ONE * e[1], p, Vector3(0, e[2], 0))
	for i in 3: _coude("cable" if i != 1 else "cuivre", [D + Vector3(-5.0, SOL + 0.07, 2.6 - i * 0.3), D + Vector3(-2.2, SOL + 0.07, 1.2 - i * 0.3)], 0.07)
	for a: float in [60.0, 180.0, 300.0]: _lumiere(D + Basis(Vector3.UP, deg_to_rad(a)) * Vector3(0, 6.0, 6.2), Color("dff1ff"), 10.0, 1.3)

func _pupitre(t: Transform3D, i: int) -> void:
	_ext("fonce", [Vector2(-0.5, 0), Vector2(0.5, 0), Vector2(0.5, 1.0), Vector2(0.1, 1.05), Vector2(-0.5, 0.8)], t * _long_x(0), 1.34, 0.05)
	_xbox("clair", Vector3(1.36, 0.08, 0.7), t * _tr(Vector3(0, 0.93, -0.2), Vector3(-0.4, 0, 0)), 0.02)
	_xbox("cyan", Vector3(1.0, 0.03, 0.3), t * _tr(Vector3(0, 0.985, -0.2), Vector3(-0.4, 0, 0)), 0.005)
	for s: float in [-0.34, 0.34]:
		_xbox("noir", Vector3(0.62, 0.42, 0.06), t * _tr(Vector3(s, 1.35, 0.18), Vector3(-0.15, s * 0.3, 0)), 0.02)
		_xbox("ecran", Vector3(0.55, 0.35, 0.03), t * _tr(Vector3(s, 1.35, 0.145), Vector3(-0.15, s * 0.3, 0)), 0.005)
	if i % 2 == 0: _xbox("orange", Vector3(0.8, 0.05, 0.04), t * _tr(Vector3(0, 0.25, 0.51)), 0.005)
	if i % 2: return
	var c := t * Vector3(0, 0, -1.15)      # fauteuil
	_revol("noir", [Vector2(0.32, 0), Vector2(0.3, 0.06), Vector2(0.06, 0.1), Vector2(0.06, 0.45), Vector2(0, 0.45)], 16, _tr(c))
	_xbox("fonce", Vector3(0.56, 0.12, 0.54), t * _tr(Vector3(0, 0.52, -1.15)), 0.05)
	_xbox("fonce", Vector3(0.54, 0.8, 0.12), t * _tr(Vector3(0, 0.98, -1.42), Vector3(-0.15, 0, 0)), 0.05)

# passerelle sur la moitié du fond, deux escaliers, pont roulant
func _passerelle() -> void:
	var t := _tr(D)
	var a0 := deg_to_rad(98.0)
	var a1 := deg_to_rad(262.0)
	_revol("grille", [Vector2(7.3, PASS - 0.16), Vector2(RI, PASS - 0.16), Vector2(RI, PASS), Vector2(7.3, PASS), Vector2(7.3, PASS - 0.16)], 48, t, a0, a1, false, true)
	_revol("titane", [Vector2(7.2, PASS - 0.28), Vector2(7.34, PASS - 0.28), Vector2(7.34, PASS + 0.1), Vector2(7.2, PASS + 0.1), Vector2(7.2, PASS - 0.28)], 48, t, a0, a1, false, true)
	_revol("cyan", [Vector2(7.19, PASS - 0.1), Vector2(7.19, PASS - 0.16)], 48, t, a0, a1)
	var g := []
	for i in 21:
		var a := lerpf(a0, a1, i / 20.0)
		g.append(D + Vector3(sin(a) * 7.3, PASS, cos(a) * 7.3))
		if i == 20: continue
		var u := Transform3D(Basis(Vector3.UP, lerpf(a0, a1, (i + 0.5) / 20.0)), D)
		_bs(u, Vector3(1.4, 0.3, 2.4), Vector3(0, PASS - 0.15, 8.45))
		_bs(u, Vector3(1.1, 1.1, 0.1), Vector3(0, PASS + 0.55, 7.3))
		if i % 2 == 0 and not (i in [8, 10, 12]): _xbox("titane", Vector3(0.16, 0.24, 2.2), u * _tr(Vector3(0, PASS - 0.28, 8.4)), 0.03)
	_garde(g, 1.05)
	for s: float in [-1.0, 1.0]:
		var b := D + Vector3(s * 8.05, PASS, -1.05)
		var a := D + Vector3(s * 7.35, SOL, 4.5)
		_escalier(a, b, 1.3, Vector3.RIGHT)
		var l := a.distance_to(b)
		var d := (b - a).normalized()
		var x := Vector3.UP.cross(d).normalized()
		_solide(Vector3(1.4, 0.25, l), (a + b) / 2 - Vector3.UP * 0.1, Basis(x, d.cross(x), d).get_euler())
	for z: float in [-0.35, 0.35]:
		_poutre("jaune", D + Vector3(-9.3, 7.3, 3.0 + z), D + Vector3(9.3, 7.3, 3.0 + z), 0.14, 0.14, 0.14, 0.02)
		_poutre("jaune", D + Vector3(-9.3, 6.7, 3.0 + z), D + Vector3(9.3, 6.7, 3.0 + z), 0.14, 0.14, 0.14, 0.02)
		for i in 18: _cyl("jaune", D + Vector3(-9.0 + i, 6.7 if i % 2 else 7.3, 3.0 + z), D + Vector3(-8.0 + i, 7.3 if i % 2 else 6.7, 3.0 + z), 0.045, 6)
	_box("jaune", Vector3(1.2, 0.9, 1.2), D + Vector3(-4.2, 6.9, 3.0), Vector3.ZERO, 0.1)
	_cyl("cable", D + Vector3(-4.2, 6.5, 3.0), D + Vector3(-4.2, 5.0, 3.0), 0.035, 6)
	_box("jaune", Vector3(0.35, 0.5, 0.3), D + Vector3(-4.2, 4.8, 3.0), Vector3.ZERO, 0.07)

# noyau quantique : socle à gradins, griffes, colonne de lumière, culasse suspendue
func _noyau() -> void:
	var t := _tr(D)
	_revol("clair", [Vector2(2.6, SOL), Vector2(2.5, SOL + 0.4), Vector2(2.0, SOL + 0.45), Vector2(1.95, SOL + 0.8), Vector2(1.5, SOL + 0.85), Vector2(1.45, SOL + 1.2), Vector2(0, SOL + 1.2)], 48, t)
	_revol("cyan", [Vector2(2.3, SOL + 0.435), Vector2(2.15, SOL + 0.445)], 48, t)
	_revol("cyan", [Vector2(1.2, SOL + 1.21), Vector2(0.9, SOL + 1.215)], 48, t)
	for i in 6:
		var u := Transform3D(Basis(Vector3.UP, i * TAU / 6 + PI / 6), D)
		_ext("titane", [Vector2(1.3, SOL), Vector2(2.9, SOL), Vector2(2.8, SOL + 0.6), Vector2(1.7, SOL + 1.5), Vector2(1.45, SOL + 2.4), Vector2(1.1, SOL + 2.4), Vector2(1.2, SOL + 1.3)], u * _long_x(0), 0.42, 0.07)
		_ext("titane", [Vector2(1.1, 6.0), Vector2(1.45, 6.0), Vector2(1.7, 7.0), Vector2(1.5, 9.8), Vector2(1.25, 9.8), Vector2(1.2, 7.2)], u * _long_x(0), 0.36, 0.06)
	_revol("fonce", [Vector2(0.8, 6.2), Vector2(1.2, 6.4), Vector2(1.3, 7.4), Vector2(1.0, 7.9), Vector2(1.1, 8.6), Vector2(0.7, 9.3), Vector2(0, 9.3)], 36, t)
	_revol("orange", [Vector2(1.31, 6.9), Vector2(1.34, 6.98), Vector2(1.31, 7.06)], 36, t)
	_revol("cyan", [Vector2(0, 6.18), Vector2(0.8, 6.19)], 32, t)
	for i in 4: _cyl("titane", D + Basis(Vector3.UP, i * PI / 2) * Vector3(0, 9.6, 1.35), D + Basis(Vector3.UP, i * PI / 2) * Vector3(0, CD + RD - 0.25, 1.35), 0.12, 10)
	_revol("titane", [Vector2(1.9, CD + RD - 0.42), Vector2(2.3, CD + RD - 0.36), Vector2(2.3, CD + RD + 0.05), Vector2(1.9, CD + RD + 0.1), Vector2(1.9, CD + RD - 0.42)], 48, t)
	_cylindre(D + Vector3.UP * SOL, 2.3, 9.0)
	_lumiere(D + Vector3(0, 3.8, 0), Color("5fd0ff"), 12.0, 2.8)

func _hologrammes() -> void:
	_mt_holo = StandardMaterial3D.new()
	_mt_holo.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_mt_holo.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_mt_holo.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_mt_holo.cull_mode = BaseMaterial3D.CULL_DISABLED
	_mt_holo.albedo_color = Color(0.25, 0.8, 1.0, 0.5)
	for r: Array in [[0.85, 0.6], [0.5, 0.36], [0.22, 0.16]]:
		var c := CylinderMesh.new()
		c.bottom_radius = r[0]
		c.top_radius = r[1]
		c.height = 4.8
		c.cap_top = false
		c.cap_bottom = false
		_piece(self, c, _mt_holo, D + Vector3(0, SOL + 3.5, 0))
	# orbites qui tournent autour du noyau, avec leurs astres
	for i in 4:
		var o := Node3D.new()
		o.position = D + Vector3(0, 3.6 + i * 0.35, 0)
		o.rotation = Vector3(0.12 * (i - 1.5), i, 0.1 * (1.5 - i))
		add_child(o)
		_holo.append(o)
		_piece(o, _tore(1.9 + i * 0.55, 0.018), _mt_holo, Vector3.ZERO)
		var s := SphereMesh.new()
		s.radius = 0.1 + 0.03 * i
		s.height = s.radius * 2.0
		_piece(o, s, _mt_holo, Vector3(1.9 + i * 0.55, 0, 0))
	# planète à anneaux et cible de calibrage, en l air de chaque côté
	var pl := Node3D.new()
	pl.position = D + Vector3(4.6, 4.7, 0.4)
	pl.rotation.z = 0.35
	add_child(pl)
	_holo.append(pl)
	var s := SphereMesh.new()
	s.radius = 0.55
	s.height = 1.1
	_piece(pl, s, _mat("planete"), Vector3.ZERO)
	for r: float in [0.8, 0.92, 1.04]: _piece(pl, _tore(r, 0.025), _mt_holo, Vector3.ZERO)
	var ci := Node3D.new()
	ci.position = D + Vector3(-4.6, 4.7, 0.4)
	add_child(ci)
	_holo.append(ci)
	for r: float in [0.35, 0.65, 0.95]: _piece(ci, _tore(r, 0.018), _mt_holo, Vector3.ZERO).rotation.x = PI / 2
	for k in 2:
		var b := BoxMesh.new()
		b.size = Vector3(2.3, 0.02, 0.02) if k == 0 else Vector3(0.02, 2.3, 0.02)
		_piece(ci, b, _mt_holo, Vector3.ZERO)

func _tore(r: float, e: float) -> TorusMesh:
	var t := TorusMesh.new()
	t.inner_radius = r - e
	t.outer_radius = r + e
	t.rings = 56
	t.ring_segments = 6
	return t

func _piece(o: Node3D, m: Mesh, mt: Material, p: Vector3) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = m
	mi.material_override = mt
	mi.position = p
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.visibility_range_end = 90.0
	o.add_child(mi)
	return mi

func _process(dt: float) -> void:
	super(dt)
	# le radar balaie lentement le ciel ; les hologrammes tournent
	if _tete: _tete.rotation.y = -0.35 + sin(_t * 0.11) * 0.7
	for i in _holo.size(): _holo[i].rotate_object_local(Vector3.UP, dt * [0.5, -0.36, 0.28, -0.2, 0.3, 0.7][i])
	if _mt_holo: _mt_holo.albedo_color.a = 0.46 + 0.05 * sin(_t * 6.0) + 0.03 * sin(_t * 17.0)
