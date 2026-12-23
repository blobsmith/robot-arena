class_name BatRobots
extends BaseLunaire
# Usine de construction de robots, au centre de la carte : dôme géodésique vitré sur un anneau de béton, une entrée toujours
# ouverte en façade (+Z), quatre sorties blindées en étoile d où sortent les robots (voir SpawnModule, genre « usine »),
# deux bras latéraux avec leur capsule. Dedans : noyau de plasma, bras de soudure, robots en montage, passerelle, ponts roulants.

const RI := 12.5                    # rayon du hall
const SOL := 0.3
const HP := 4.3                     # hauteur des couloirs
const LP := 2.6                     # leur demi-largeur
const SORTIES := [52.0, 125.0, -125.0, -52.0]     # angles des quatre sorties (0 = +Z, vers +X)
const SECTEURS := [[12.5, 39.5], [64.5, 112.5], [137.5, 222.5], [247.5, 295.5], [320.5, 347.5]]      # murs pleins entre les couloirs
const YD := 9.2                     # bas du dôme
const RD := 13.9
const CD := 6.3                     # hauteur du centre de la sphère
const PASS := 5.2                   # passerelle

var _anneaux: Array[MeshInstance3D] = []
var _soudures: Array[OmniLight3D] = []
var _plasma: StandardMaterial3D

func _mat(k: String) -> Material:
	match k:
		"mur": return _panneau("7e807f", Vector2(3.0, 1.9), 0.15, 0.6, 18.0)
		"col": return _panneau("9b9d9a", Vector2(2.4, 1.3), 0.25, 0.5, 14.0)
		"sol": return _panneau("4b4f54", Vector2(2.2, 2.2), 0.45, 0.42, 0.0, 0, "0b0b0c", 0.5, 0.15)
		"dore": return _baie()
		"cuivre": return BuildingSkin.worn(Color("a8673a"), 0.8, 0.38, 0.2, 0.4)
	return super(k)

func _ready() -> void:
	portee = 130.0
	_couronne()
	_geodesique(Vector3(0, CD, 0), RD, YD)
	_solide(Vector3(8.0, 0.4, 8.0), Vector3(0, CD + RD - 0.45, 0))
	_bras_porte(0.0, true)
	for a: float in SORTIES: _bras_porte(a, false)
	for s: float in [-1.0, 1.0]:
		_bras_capsule(s * 90.0)
		_grue(s)
	_arriere()
	_hall()
	_passerelle()
	_ponts()
	_noyau()
	_eclairage()
	_finish()
	_robots()

static func _dir(deg: float) -> Transform3D:      # repère d un bras : +Z vers l extérieur
	return Transform3D(Basis(Vector3.UP, deg_to_rad(deg)), Vector3.ZERO)

func _bs(t: Transform3D, s: Vector3, p: Vector3, rot := Vector3.ZERO) -> void:
	var q := t * _tr(p, rot)
	_solide(s, q.origin, q.basis.get_euler())

# chemin à pied pour aller de p à but (repère de la carte) : contourne l usine, ou sort du hall par la porte la plus proche du but
static func chemin(p0: Vector2, but0: Vector2) -> Vector2:
	var p := p0 - Mars.CENTRE
	var but := but0 - Mars.CENTRE
	var r := p.length()
	if r > 70.0 and Geometry2D.get_closest_point_to_segment(Vector2.ZERO, p, but).length() > 40.0: return but0
	var dedans := but.length() < RI
	var vers := Vector2.ZERO          # direction du couloir où il se trouve
	var sortie := Vector2.ZERO        # direction de la porte la plus proche du but
	var mieux := -INF
	for a: float in [0.0] + SORTIES:
		var d := Vector2(sin(deg_to_rad(a)), cos(deg_to_rad(a)))
		if d.dot(but) > mieux:
			mieux = d.dot(but)
			sortie = d
		if r > RI - 1.0 and r < 36.0 and d.dot(p) > 0.0 and absf(d.cross(p)) < 2.7: vers = d
	if r < RI:
		if dedans: return but0
		if sortie.dot(p) > 0.0 and absf(sortie.cross(p)) < 1.2: return Mars.CENTRE + sortie * 38.0
		if r > 5.2: return Mars.CENTRE + p.normalized() * 4.0
		return Mars.CENTRE + p.normalized().rotated(signf(p.cross(sortie)) * minf(0.6, absf(p.angle_to(sortie)))) * 4.1
	if vers != Vector2.ZERO: return Mars.CENTRE + vers * (4.0 if dedans else 38.0)
	if dedans: return Mars.CENTRE + sortie * 38.0
	if r < 35.0: return Mars.CENTRE + p.normalized() * 38.0
	if Geometry2D.get_closest_point_to_segment(Vector2.ZERO, p, but).length() > 35.5 or but.length() < 36.0: return but0
	return Mars.CENTRE + p.normalized().rotated((1.0 if p.cross(but) > 0.0 else -1.0) * (0.35 if r < 48.0 else 0.6)) * 39.0

# ================= dehors
func _couronne() -> void:
	var prof := [Vector2(RI, -1.0), Vector2(21.6, -1.0), Vector2(21.4, 0.6), Vector2(20.2, 4.0), Vector2(17.6, 5.4), Vector2(15.4, 5.9), Vector2(15.4, 8.0), Vector2(RI, 8.0), Vector2(RI, -1.0)]
	for s: Array in SECTEURS:
		var a0 := deg_to_rad(s[0])
		var a1 := deg_to_rad(s[1])
		var n := int((s[1] - s[0]) / 3.0)
		_revol("mur", prof, n, Transform3D.IDENTITY, a0, a1, false, true)
		_revol("titane", [Vector2(21.5, -1.0), Vector2(21.95, -1.0), Vector2(21.85, 0.35), Vector2(21.45, 0.5)], n, Transform3D.IDENTITY, a0, a1)
		_revol("jaune", [Vector2(20.36, 3.62), Vector2(20.42, 3.62), Vector2(20.36, 3.78), Vector2(20.3, 3.78)], n, Transform3D.IDENTITY, a0, a1)
		_revol("clair", [Vector2(17.4, 5.35), Vector2(17.9, 5.35), Vector2(17.8, 5.75), Vector2(17.4, 5.8), Vector2(17.4, 5.35)], n, Transform3D.IDENTITY, a0, a1, false, true)
		var m := ceili((s[1] - s[0]) / 9.0)
		for i in m:      # collisions, par petits secteurs
			var l := []
			var h := []
			for e in 2:
				var a := lerpf(a0, a1, float(i + e) / m)
				var r := Vector3(sin(a), 0, cos(a))
				for p: Vector2 in [Vector2(RI, -1.0), Vector2(21.7, -1.0), Vector2(21.4, 0.6), Vector2(20.2, 4.0), Vector2(17.6, 5.4), Vector2(RI, 5.9)]: l.append(r * p.x + Vector3.UP * p.y)
				for p: Vector2 in [Vector2(RI, 5.8), Vector2(15.4, 5.8), Vector2(15.4, 9.2), Vector2(13.2, 9.2)]: h.append(r * p.x + Vector3.UP * p.y)
			_convexe(l)
			_convexe(h)
		var k := roundi((s[1] - s[0]) / 9.0)
		for i in k + 1:      # contreforts et panneaux solaires sur le pan
			var t := _dir(lerpf(s[0], s[1], (i + 0.0) / k)) if i in [0, k] else _dir(lerpf(s[0], s[1], float(i) / k))
			if i > 0 and i < k: _ext("nervure", [Vector2(20.0, -1.0), Vector2(22.4, -1.0), Vector2(22.2, 0.7), Vector2(20.6, 4.3), Vector2(18.6, 5.75), Vector2(17.8, 5.75), Vector2(19.6, 4.0)], t * _long_x(0), 0.6, 0.09)
			if i == k: continue
			var u := _dir(lerpf(s[0], s[1], (i + 0.5) / k))
			var pan := u * _tr(Vector3(0, 4.92, 19.05), Vector3(0.494, 0, 0))
			if i % 3 != 1:
				_xbox("fonce", Vector3(2.35, 0.08, 1.9), pan, 0.02)
				_xbox("solaire", Vector3(2.2, 0.05, 1.75), pan.translated_local(Vector3(0, 0.05, 0)), 0.01)
			else:
				_xbox("titane", Vector3(2.2, 0.16, 1.7), pan, 0.05)
				for r: float in [-1.0, 1.0]: _xbox("fonce", Vector3(2.4, 0.06, 0.1), pan.translated_local(Vector3(0, 0.1, 0)) * Transform3D(Basis(Vector3.UP, r * 0.62), Vector3.ZERO), 0.01)
			var face := u * _tr(Vector3(0, 2.2, 20.95), Vector3(-0.339, 0, 0))
			if absf(fposmod(lerpf(s[0], s[1], (i + 0.5) / k) + 180.0, 360.0) - 180.0) < 32.0 and i == 1: _quai(u)
			elif i % 2 == 0: _aeration(face * Vector3(0, 0, 0.04), 1.7, 1.2, face.basis.z)
			else:
				_xbox("fonce", Vector3(1.9, 1.5, 0.12), face, 0.05)
				_xbox("dore", Vector3(1.6, 0.5, 0.1), face.translated_local(Vector3(0, 0.35, 0.05)), 0.03)
				_xbox("titane", Vector3(1.6, 0.4, 0.14), face.translated_local(Vector3(0, -0.4, 0.05)), 0.04)
	# collerette du dôme
	_revol("col", [Vector2(12.9, 7.9), Vector2(15.7, 7.9), Vector2(15.9, 8.3), Vector2(15.6, 8.9), Vector2(14.4, YD + 0.1), Vector2(13.3, YD + 0.1), Vector2(12.9, 8.6), Vector2(12.9, 7.9)], 96)
	_revol("noir", [Vector2(15.86, 8.36), Vector2(15.92, 8.4), Vector2(15.76, 8.72), Vector2(15.7, 8.7)], 96)
	for i in 36:
		if i % 3 == 0: _xbox("orange", Vector3(0.7, 0.1, 0.05), _dir(i * 10.0 + 5.0) * _tr(Vector3(0, 8.55, 15.84), Vector3(-0.4, 0, 0)), 0.01)

# quai à convoyeur, entre deux bras : petite porte fermée, tapis rayé
func _quai(t: Transform3D) -> void:
	_xbox("noir", Vector3(2.5, 2.4, 0.4), t * _tr(Vector3(0, 1.2, 21.1)), 0.02)
	for s: float in [-1.0, 1.0]: _ext("clair", [Vector2(20.0, -1.0), Vector2(22.7, -1.0), Vector2(22.5, 0.8), Vector2(21.5, 3.1), Vector2(20.0, 3.1)], t * _long_x(s * 1.4), 0.45, 0.07)
	_ext("clair", [Vector2(20.0, 2.4), Vector2(21.95, 2.4), Vector2(21.5, 3.15), Vector2(20.0, 3.15)], t * _long_x(0), 3.2, 0.06)
	_xbox("danger", Vector3(2.4, 0.3, 0.06), t * _tr(Vector3(0, 2.7, 21.83), Vector3(-0.5, 0, 0)), 0.01)
	var a := t * Vector3(0, 0.35, 26.4)
	var b := t * Vector3(0, 0.95, 21.4)
	var z := (b - a).normalized()
	var x := Vector3.UP.cross(z).normalized()
	var u := Transform3D(Basis(x, z.cross(x), z), (a + b) / 2)
	var l := a.distance_to(b)
	_xbox("grille", Vector3(1.6, 0.12, l), u, 0.02)
	for s: float in [-1.0, 1.0]:
		_xbox("titane", Vector3(0.16, 0.5, l), u.translated_local(Vector3(s * 0.88, 0, 0)), 0.03)
		_xbox("danger", Vector3(0.05, 0.32, l - 0.1), u.translated_local(Vector3(s * 0.98, 0.02, 0)), 0.01)
	for i in 3: _xbox(["titane", "clair", "fonce"][i], Vector3(0.9, 0.6 + i * 0.12, 0.8), u.translated_local(Vector3(0, 0.38 + i * 0.06, -1.5 + i * 1.5)), 0.08)
	_solide(Vector3(2.0, 1.3, l), u.origin + Vector3.UP * 0.3, u.basis.get_euler())
	_bs(t, Vector3(3.3, 3.2, 1.2), Vector3(0, 1.4, 21.6))

# bras à portail : couloir de 5 m vers le hall. ouvert : c est l entrée de façade
func _bras_porte(deg: float, ouvert: bool) -> void:
	var t := _dir(deg)
	var mur := [Vector2(RI - 0.1, -1.0), Vector2(29.8, -1.0), Vector2(29.5, 0.5), Vector2(26.9, 5.4), Vector2(24.8, 6.5), Vector2(16.0, 8.1), Vector2(RI - 0.1, 8.1)]
	var toit := [Vector2(RI - 0.1, HP), Vector2(27.5, HP), Vector2(26.9, 5.4), Vector2(24.8, 6.45), Vector2(16.0, 8.05), Vector2(RI - 0.1, 8.05)]
	for s: float in [-1.0, 1.0]:
		var u := t * _long_x(s * (LP + 0.9))
		_ext("clair", mur, u, 1.8, 0.16)
		_solide_ext(mur, u, 1.8)
		_ext("titane", [Vector2(28.0, -1.0), Vector2(31.2, -1.0), Vector2(31.0, 0.4), Vector2(28.6, 3.6), Vector2(27.6, 3.6)], t * _long_x(s * (LP + 1.1)), 0.8, 0.1)
		_solide_ext([Vector2(28.0, -1.0), Vector2(31.2, -1.0), Vector2(31.0, 0.4), Vector2(28.6, 3.6)], t * _long_x(s * (LP + 1.1)), 0.8)
		for i in 3: _ext("nervure", [Vector2(22.4 + i * 2.2, -1.0), Vector2(23.2 + i * 2.2, -1.0), Vector2(23.2 + i * 2.2, 5.0 - i * 0.5), Vector2(22.4 + i * 2.2, 5.4 - i * 0.5)], t * _long_x(s * (LP + 1.95)), 0.4, 0.09)
		for i in 2: _aeration(t * Vector3(s * (LP + 1.82), 2.5, 24.0 + i * 2.2), 1.1, 1.2, t.basis.x * s)
		# cornes qui montent s appuyer sur le dôme
		_ext("clair", [Vector2(14.2, 7.6), Vector2(20.2, 7.0), Vector2(19.4, 8.6), Vector2(16.6, 10.9), Vector2(15.2, 11.3), Vector2(14.5, 10.6)], t * _long_x(s * 1.55), 1.05, 0.16)
		_solide_ext([Vector2(14.2, 7.6), Vector2(20.2, 7.0), Vector2(19.4, 8.6), Vector2(16.6, 10.9), Vector2(14.5, 10.9)], t * _long_x(s * 1.55), 1.05)
		_xbox("cyan", Vector3(0.08, 3.4, 0.07), t * _tr(Vector3(s * (LP + 0.12), 2.2, 28.57), Vector3(-0.488, 0, 0)), 0.01)
		_xbox("danger", Vector3(1.4, 0.7, 0.06), t * _tr(Vector3(s * (LP + 0.9), 1.0, 29.27), Vector3(-0.488, 0, 0)), 0.01)
		_xbox("danger", Vector3(0.36, 0.08, 4.2), t * _tr(Vector3(s * 2.45, 0.2, 32.0), Vector3(0.066, 0, 0)), 0.02)
		# couloir
		_xbox("cyan", Vector3(0.05, 0.08, 14.0), t * _tr(Vector3(s * (LP - 0.02), 1.0, 20.0)), 0.01)
		_coude("acier" if s > 0 else "cuivre", [t * Vector3(s * (LP - 0.24), 3.2, 27.0), t * Vector3(s * (LP - 0.24), 3.2, 13.2)], 0.1)
	_ext("beton", toit, t * _long_x(0), LP * 2 + 0.2, 0.05)
	_solide_ext(toit, t * _long_x(0), LP * 2 + 0.2)
	# linteau, trappe en croix, lampe
	_ext("clair", [Vector2(26.0, HP - 0.35), Vector2(28.0, HP - 0.35), Vector2(27.05, 5.6), Vector2(26.0, 5.9)], t * _long_x(0), LP * 2 + 0.1, 0.1)
	_xbox("noir", Vector3(3.6, 0.36, 0.06), t * _tr(Vector3(0, 4.6, 27.66), Vector3(-0.54, 0, 0)), 0.02)
	_xbox("orange" if ouvert else "blanche", Vector3(3.0, 0.1, 0.06), t * _tr(Vector3(0, 5.15, 27.33), Vector3(-0.54, 0, 0)), 0.01)
	var pan := t * _tr(Vector3(0, 6.28, 25.85), Vector3(0.482, 0, 0))
	_xbox("titane", Vector3(3.0, 0.14, 1.5), pan, 0.05)
	for r: float in [-1.0, 1.0]: _xbox("fonce", Vector3(3.1, 0.07, 0.12), pan.translated_local(Vector3(0, 0.09, 0)) * Transform3D(Basis(Vector3.UP, r * 0.42), Vector3.ZERO), 0.02)
	for i in 2:
		var so := t * _tr(Vector3(0, 6.95 + i * 0.4, 22.9 - i * 2.2), Vector3(0.18, 0, 0))
		_xbox("fonce", Vector3(4.6, 0.1, 1.9), so, 0.03)
		_xbox("solaire", Vector3(4.4, 0.05, 1.75), so.translated_local(Vector3(0, 0.06, 0)), 0.01)
	# sol, rampe et rails
	_xbox("fonce", Vector3(LP * 2, 0.6, 18.0), t * _tr(Vector3(0, 0.0, 21.0)), 0.03)
	_bs(t, Vector3(LP * 2, 0.6, 18.0), Vector3(0, 0.0, 21.0))
	var ra := [Vector2(29.9, -1.0), Vector2(34.4, -1.0), Vector2(34.4, 0.02), Vector2(29.9, SOL)]
	_ext("titane", ra, t * _long_x(0), LP * 2, 0.05)
	_solide_ext(ra, t * _long_x(0), LP * 2)
	for s: float in [-1.0, 1.0]:
		_xbox("acier", Vector3(0.15, 0.1, 17.6), t * _tr(Vector3(s * 0.95, SOL + 0.04, 21.0)), 0.02)
		_xbox("acier", Vector3(0.15, 0.14, 4.6), t * _tr(Vector3(s * 0.95, 0.2, 32.1), Vector3(0.066, 0, 0)), 0.02)
		_xbox("acier", Vector3(0.15, 0.16, 3.4), t * _tr(Vector3(s * 0.95, 0.04, 36.0)), 0.02)
		_xbox("grille", Vector3(1.4, 0.05, 17.4), t * _tr(Vector3(s * 1.85, SOL + 0.01, 21.0)), 0.01)
	for i in 4: _xbox("beton", Vector3(2.6, 0.2, 0.45), t * _tr(Vector3(0, -0.06, 34.9 + i * 0.8)), 0.04)
	for i in 5:
		var z := 26.2 - i * 3.1
		for s: float in [-1.0, 1.0]:
			_xbox("titane", Vector3(0.36, 3.3, 0.55), t * _tr(Vector3(s * (LP - 0.16), 1.9, z)), 0.06)
			_xbox("titane", Vector3(0.36, 1.5, 0.55), t * _tr(Vector3(s * (LP - 0.6), 3.85, z), Vector3(0, 0, s * 0.75)), 0.06)
			_xbox("blanche", Vector3(0.05, 1.5, 0.12), t * _tr(Vector3(s * (LP - 0.36), 1.9, z)), 0.01)
		_xbox("titane", Vector3(3.6, 0.3, 0.55), t * _tr(Vector3(0, HP - 0.13, z)), 0.05)
		_xbox("blanche", Vector3(1.5, 0.05, 0.16), t * _tr(Vector3(0, HP - 0.31, z)), 0.01)
	_lumiere(t * Vector3(0, 3.3, 21.0), Color("bfeaf5"), 9.0, 1.7)

# bras latéral : bloc plein, tube vitré et capsule octogonale
func _bras_capsule(deg: float) -> void:
	var t := _dir(deg)
	var p := [Vector2(14.0, -1.0), Vector2(26.2, -1.0), Vector2(26.0, 0.6), Vector2(24.6, 5.0), Vector2(23.0, 6.0), Vector2(16.0, 7.6), Vector2(14.0, 7.6)]
	_ext("clair", p, t * _long_x(0), 5.6, 0.18)
	_solide_ext(p, t * _long_x(0), 5.6)
	for i in 3:
		for s: float in [-1.0, 1.0]: _ext("nervure", [Vector2(20.6 + i * 1.9, -1.0), Vector2(21.4 + i * 1.9, -1.0), Vector2(21.4 + i * 1.9, 5.0 - i * 0.3), Vector2(20.6 + i * 1.9, 5.3 - i * 0.3)], t * _long_x(s * 2.95), 0.45, 0.09)
	_ext("clair", [Vector2(14.2, 7.2), Vector2(19.6, 6.6), Vector2(18.6, 8.4), Vector2(16.4, 10.4), Vector2(14.6, 10.4)], t * _long_x(0), 1.6, 0.16)
	_solide_ext([Vector2(14.2, 7.2), Vector2(19.6, 6.6), Vector2(18.6, 8.4), Vector2(16.4, 10.4), Vector2(14.6, 10.4)], t * _long_x(0), 1.6)
	var so := t * _tr(Vector3(0, 6.45, 21.6), Vector3(0.225, 0, 0))
	_xbox("fonce", Vector3(3.6, 0.1, 2.0), so, 0.03)
	_xbox("solaire", Vector3(3.4, 0.05, 1.8), so.translated_local(Vector3(0, 0.06, 0)), 0.01)
	# tube
	var ax := t * Transform3D(Basis(Vector3.RIGHT, PI / 2), Vector3(0, 2.6, 0))
	_revol("dome", [Vector2(1.45, 25.2), Vector2(1.45, 29.0)], 32, ax)
	for i in 5: _revol("titane", [Vector2(1.44, 25.3 + i * 0.8), Vector2(1.62, 25.34 + i * 0.8), Vector2(1.62, 25.5 + i * 0.8), Vector2(1.44, 25.54 + i * 0.8)], 32, ax)
	_xbox("grille", Vector3(1.6, 0.1, 4.2), t * _tr(Vector3(0, 1.6, 27.2)), 0.02)
	_xbox("cyan", Vector3(0.12, 0.08, 4.0), t * _tr(Vector3(0, 1.72, 27.2)), 0.01)
	_bs(t, Vector3(3.1, 3.2, 4.0), Vector3(0, 2.6, 27.2))
	for z: float in [26.8, 28.4]: _xbox("titane", Vector3(1.0, 2.2, 0.4), t * _tr(Vector3(0, 0.2, z)), 0.08)
	# capsule
	var c := t * Vector3(0, 0, 31.0)
	var oc := [[2.7, 2.7, -1.0], [2.7, 2.7, 0.5], [2.45, 2.45, 0.9], [2.45, 2.45, 1.2]]
	_tronc("titane", c, oc, 1.2)
	_tronc("fonce", c, [[2.3, 2.3, 1.2], [2.3, 2.3, 3.5]], 1.1)
	_tronc("dore", c, [[2.4, 2.4, 1.75], [2.4, 2.4, 3.0], [2.35, 2.35, 3.02]], 1.15)
	_tronc("clair", c, [[2.6, 2.6, 3.3], [2.6, 2.6, 3.9], [1.7, 1.7, 4.7]], 1.2)
	for i in 8:
		var r := t * Transform3D(Basis(Vector3.UP, i * PI / 4 + PI / 8), Vector3(0, 0, 31.0))
		_xbox("clair", Vector3(0.3, 2.3, 0.3), r * _tr(Vector3(0, 2.3, 2.55)), 0.06)
	_cylindre(c - Vector3.UP, 2.65, 5.6)
	_revol("noir", [Vector2(0.6, 4.7), Vector2(0.6, 4.95), Vector2(0, 5.0)], 20, _tr(Vector3(c.x, 0, c.z)))
	_feu(c + Vector3.UP * 5.05)

# grue jaune à flèche horizontale, posée sur l anneau
func _grue(s: float) -> void:
	var p := _dir(s * 72.0) * Vector3(0, 5.5, 16.8)
	var h := 13.0
	var v := _dir(s * 72.0).basis.z
	var x := v.cross(Vector3.UP)
	_box("fonce", Vector3(2.0, 0.7, 2.0), p + Vector3(0, 0.2, 0), Vector3(0, atan2(v.x, v.z), 0), 0.1)
	var pt := func(i: int, y: float) -> Vector3: return p + (v * (1 if i in [0, 1] else -1) + x * (1 if i in [1, 2] else -1)) * 0.55 + Vector3.UP * y
	for i in 4:
		_poutre("jaune", pt.call(i, 0.0), pt.call(i, h), 0.16, 0.16, 0.16, 0.03)
		for j in 9:
			_cyl("jaune", pt.call(i, j * h / 9), pt.call((i + 1) % 4, (j + 1) * h / 9), 0.045, 6)
			_cyl("jaune", pt.call(i, (j + 1) * h / 9), pt.call((i + 1) % 4, (j + 1) * h / 9), 0.045, 6)
	var o := p + Vector3.UP * (h + 0.3)
	_xbox("titane", Vector3(1.7, 0.6, 1.7), Transform3D(Basis(x, Vector3.UP, -v), o), 0.1)
	_xbox("clair", Vector3(1.1, 1.3, 1.4), Transform3D(Basis(x, Vector3.UP, -v), o + v * 1.1 + x * 0.9 + Vector3.UP * 0.4), 0.12)
	_xbox("dore", Vector3(1.0, 0.6, 0.06), Transform3D(Basis(x, Vector3.UP, -v), o + v * 1.83 + x * 0.9 + Vector3.UP * 0.6), 0.02)
	var y0 := Vector3.UP * 0.5
	for e: float in [-0.45, 0.45]: _poutre("jaune", o + y0 + x * e - v * 4.0, o + y0 + x * e + v * 10.5, 0.18, 0.18, 0.16, 0.03)
	_poutre("jaune", o + Vector3.UP * 1.6 - v * 3.0, o + Vector3.UP * 1.3 + v * 9.5, 0.16, 0.16, 0.16, 0.03)
	for i in 15:
		var a := -4.0 + i * 0.95
		for e: float in [-0.45, 0.45]: _cyl("jaune", o + y0 + x * e + v * a, o + Vector3.UP * 1.45 + v * clampf(a + (0.47 if i % 2 else -0.47), -3.0, 9.5), 0.045, 6)
	_poutre("jaune", o, o + Vector3.UP * 3.4, 0.3, 0.2, 0.3, 0.04)
	for b: Vector3 in [o + y0 + v * 9.0, o + y0 - v * 3.8]: _cable(o + Vector3.UP * 3.3, b + Vector3.UP * 0.4, 0.02, 0.035)
	_xbox("beton", Vector3(1.5, 1.4, 1.5), Transform3D(Basis(x, Vector3.UP, -v), o - v * 3.6 - Vector3.UP * 0.2), 0.1)
	var c := o + v * 8.0
	_xbox("titane", Vector3(1.1, 0.35, 0.9), Transform3D(Basis(x, Vector3.UP, -v), c + Vector3.UP * 0.2), 0.06)
	_cyl("cable", c, c - Vector3.UP * 4.5, 0.035, 6)
	_xbox("jaune", Vector3(0.4, 0.6, 0.3), Transform3D(Basis(x, Vector3.UP, -v), c - Vector3.UP * 4.7), 0.08)
	_revol("acier", [Vector2(0.14, -0.04), Vector2(0.22, 0), Vector2(0.14, 0.04), Vector2(0.09, 0), Vector2(0.14, -0.04)], 14, Transform3D(Basis(v, PI / 2), c - Vector3.UP * 5.2))
	_feu(o + Vector3.UP * 3.45)
	_solide(Vector3(1.4, h, 1.4), p + Vector3.UP * h / 2, Vector3(0, atan2(v.x, v.z), 0))

func _arriere() -> void:
	# deux cheminées jumelles
	for s: float in [-1.0, 1.0]:
		var p := _dir(180.0 + s * 6.0) * Vector3(0, 0, 18.2)
		_tronc("beton", p, [[2.0, 2.2, -1.0], [2.0, 2.2, 7.4], [1.7, 1.8, 8.6]], 0.5)
		_revol("clair", [Vector2(1.55, 8.4), Vector2(1.4, 14.0), Vector2(1.35, 24.5)], 12, _tr(Vector3(p.x, 0, p.z)), 0.0, TAU, true)
		for y: float in [11.0, 14.6, 18.2, 21.8]: _revol("titane", [Vector2(1.38, y - 0.2), Vector2(1.62, y - 0.12), Vector2(1.62, y + 0.12), Vector2(1.36, y + 0.2)], 12, _tr(Vector3(p.x, 0, p.z)), 0.0, TAU, true)
		_revol("fonce", [Vector2(1.36, 24.3), Vector2(1.75, 24.6), Vector2(1.75, 25.9), Vector2(1.35, 26.1), Vector2(1.1, 26.1), Vector2(1.1, 25.0), Vector2(0, 25.0)], 12, _tr(Vector3(p.x, 0, p.z)), 0.0, TAU, true)
		_revol("orange", [Vector2(1.77, 25.1), Vector2(1.79, 25.15), Vector2(1.77, 25.3)], 24, _tr(Vector3(p.x, 0, p.z)))
		_vapeur(Vector3(p.x, 26.0, p.z), 2.4)
		_cylindre(Vector3(p.x, 7.0, p.z), 1.6, 19.0)
		_solide(Vector3(4.0, 9.4, 4.4), Vector3(p.x, 3.7, p.z))
		_echelle(Vector3(p.x, 8.6, p.z - 1.55), 15.5, Vector3.FORWARD)
		_feu(Vector3(p.x, 26.1, p.z - 1.5), 0.1)
	_coude("cuivre", [Vector3(-4.4, 1.6, -19.6), Vector3(-4.4, 1.6, -23.2), Vector3(4.4, 1.6, -23.2), Vector3(4.4, 1.6, -19.6)], 0.3)
	_solide(Vector3(9.6, 2.4, 0.8), Vector3(0, 0.9, -23.2))
	for x: float in [-3.0, 0.0, 3.0]: _box("titane", Vector3(0.4, 2.2, 0.6), Vector3(x, 0.4, -23.2), Vector3.ZERO, 0.05)
	# tour de communication, paraboles, blocs techniques sur le toit
	var q := _dir(-152.0) * Vector3(0, 5.5, 17.0)
	_box("fonce", Vector3(2.4, 0.8, 2.4), q + Vector3(0, 0.3, 0), Vector3.ZERO, 0.1)
	_treillis(q + Vector3(0, 0.6, 0), 14.0, 1.6)
	_tronc("clair", q + Vector3(0, 9.0, 0), [[0.9, 0.9, 0.0], [0.9, 0.9, 1.4], [0.6, 0.6, 1.8]], 0.3)
	_antenne(q + Vector3(0, 14.4, 0), 5.0)
	for i in 3: _box("clair", Vector3(0.3, 1.5, 0.2), q + Vector3(sin(i * TAU / 3) * 0.75, 12.6, cos(i * TAU / 3) * 0.75), Vector3(0, i * TAU / 3, 0), 0.05)
	_solide(Vector3(1.6, 14.0, 1.6), q + Vector3.UP * 7.0)
	# les creux entre deux bras sont comblés par un socle à hauteur des toits voisins : on ne peut pas y tomber
	for s: float in [-1.0, 1.0]:
		var socle := [Vector2(15.0, 4.0), Vector2(19.4, 4.0), Vector2(19.4, 5.9), Vector2(18.6, 7.1), Vector2(15.0, 7.4)]
		_ext("clair", socle, _dir(s * 104.0) * _long_x(0), 4.4, 0.14)
		_solide_ext(socle, _dir(s * 104.0) * _long_x(0), 4.4)
	for e: Array in [[104.0, 1.5, 1.7, 7.1], [-104.0, 1.5, 1.7, 7.1], [152.0, 2.0, 2.2, 5.6]]:
		var p := _dir(e[0]) * Vector3(0, e[3], 16.6)
		_parabole(p, e[1], (_dir(e[0]).basis.z + Vector3.UP * 0.9), e[2])
	for a: float in [70.0, 84.0, 98.0, 163.0, -70.0, -84.0, -98.0, -163.0, 26.0, -26.0]:
		var u := _dir(a) * _tr(Vector3(0, 5.65, 16.5))
		_xbox("titane", Vector3(1.3, 0.8, 0.9), u.translated_local(Vector3(0, 0.3, 0)), 0.08)

# ================= éclairage extérieur : appliques, hublots, projecteurs (sans ombres, éteints de loin)
func _eclairage() -> void:
	for a: float in [0.0] + SORTIES:
		var t := _dir(a)
		for s: float in [-1.0, 1.0]:      # appliques sur les flancs des bras : la lumière rase le mur
			_applique(t * Vector3(s * (LP + 1.8), 4.6, 25.1), t.basis.x * s)
		_spot(t * Vector3(0, 4.3, 28.6), (Vector3.DOWN + t.basis.z * 0.55).normalized(), 13.0, 56.0, 9.0)      # rampe
	# hublots allumés sous le dôme
	for s: Array in SECTEURS:
		var n := int((s[1] - s[0]) / 7.0)
		for i in n:
			var t := _dir(lerpf(s[0], s[1], (i + 0.5) / n))
			_xbox("titane", Vector3(1.3, 0.72, 0.1), t * _tr(Vector3(0, 7.0, 15.42)), 0.05)
			_xbox("hublot", Vector3(1.06, 0.48, 0.1), t * _tr(Vector3(0, 7.0, 15.45)), 0.04)
	# projecteurs au pied des deux cheminées, et lueur du hall à travers le dôme (visible de loin)
	for s: float in [-1.0, 1.0]:
		var b := _dir(180.0 + s * 6.0) * Vector3(0, 0, 18.2)
		_projecteur(b + Vector3(s * 2.1, 8.45, -1.9), b + Vector3(0, 19.0, 0))
	_lueur(Vector3(0, 12.0, 0), 15.0)

# ================= dedans
func _hall() -> void:
	_revol("sol", [Vector2(RI + 0.2, SOL), Vector2(0, SOL)], 72)
	_cylindre(Vector3(0, -0.9, 0), RI + 0.3, SOL + 0.9)
	for e: Array in [[5.0, "cyan", 0.07], [10.1, "jaune", 0.12], [3.3, "danger", 0.5]]:
		_revol(e[1], [Vector2(e[0] + e[2], SOL + 0.015), Vector2(e[0], SOL + 0.015)], 72)
	for i in 5:      # chemins vers les portes
		var t := _dir([0.0, 52.0, 125.0, -125.0, -52.0][i])
		for s: float in [-1.0, 1.0]: _xbox("cyan", Vector3(0.07, 0.03, 6.8), t * _tr(Vector3(s * 1.7, SOL + 0.01, 8.8)), 0.005)
		_xbox("grille", Vector3(2.6, 0.03, 6.8), t * _tr(Vector3(0, SOL + 0.005, 8.8)), 0.005)
	# paroi : pilastres, panneaux lumineux, écrans
	for s: Array in SECTEURS:
		var k := roundi((s[1] - s[0]) / 11.0)
		for i in k + 1:
			var t := _dir(lerpf(s[0] + 1.5, s[1] - 1.5, float(i) / k))
			_xbox("clair", Vector3(0.5, 8.0, 0.5), t * _tr(Vector3(0, 4.1, RI - 0.15)), 0.1)
			if i == k: continue
			var u := _dir(lerpf(s[0] + 1.5, s[1] - 1.5, (i + 0.5) / k))
			_xbox("fonce", Vector3(1.7, 2.6, 0.14), u * _tr(Vector3(0, 2.1, RI - 0.05)), 0.04)
			_xbox("blanche", Vector3(1.3, 0.09, 0.08), u * _tr(Vector3(0, 3.65, RI - 0.12)), 0.01)
			_xbox("vitre" if i % 2 else "titane", Vector3(1.4, 1.0, 0.1), u * _tr(Vector3(0, 2.5, RI - 0.14)), 0.03)
			for r in 3: _xbox(["cyan", "orange", "cyan"][r], Vector3(0.22, 0.06, 0.05), u * _tr(Vector3(-0.4 + r * 0.4, 1.35, RI - 0.13)), 0.01)
			_xbox("fonce", Vector3(1.7, 1.5, 0.14), u * _tr(Vector3(0, 6.9, RI - 0.05)), 0.04)
			_xbox("cyan", Vector3(1.3, 0.07, 0.08), u * _tr(Vector3(0, 7.75, RI - 0.12)), 0.01)
	for a: float in [45.0, 135.0, 225.0, 315.0]: _lumiere(_dir(a) * Vector3(0, 7.4, 8.0), Color("dff1ff"), 13.0, 1.5)
	# postes de montage : socle, bras de soudure
	for e: Array in [[26.0, 1.0], [88.0, -1.0], [-88.0, 1.0], [-26.0, -1.0]]:
		var t := _dir(e[0])
		var p := t * Vector3(0, 0, 9.0)
		_revol("titane", [Vector2(1.55, SOL), Vector2(1.5, SOL + 0.22), Vector2(1.3, SOL + 0.28), Vector2(0, SOL + 0.28)], 40, _tr(Vector3(p.x, 0, p.z)))
		_revol("cyan", [Vector2(1.42, SOL + 0.26), Vector2(1.34, SOL + 0.285)], 40, _tr(Vector3(p.x, 0, p.z)))
		_cylindre(Vector3(p.x, SOL, p.z), 1.5, 0.28)
		_cylindre(Vector3(p.x, SOL, p.z), 0.7, 2.7)
		_robotique(t * Vector3(e[1] * 2.3, SOL, 7.6), p + Vector3.UP * 2.1)
	# arrière : cuve d essai vitrée couchée et caisses
	var ax := Transform3D(Basis(Vector3.BACK, PI / 2), Vector3(0, 1.75, -6.6))
	_revol("dome", [Vector2(1.0, -2.0), Vector2(1.0, 2.0)], 32, ax)
	for s: float in [-1.0, 1.0]:
		_revol("clair", [Vector2(0, -0.35), Vector2(0.9, -0.35), Vector2(1.12, -0.15), Vector2(1.12, 0.25), Vector2(0.95, 0.3), Vector2(0, 0.3)], 32, ax * _tr(Vector3(0, s * 2.1, 0)))
		_box("titane", Vector3(0.5, 0.9, 1.7), Vector3(s * 1.5, 0.7, -6.6), Vector3.ZERO, 0.08)
	_cyl("cyan", Vector3(-1.7, 1.75, -6.6), Vector3(1.7, 1.75, -6.6), 0.12, 16)
	_solide(Vector3(5.0, 2.6, 2.2), Vector3(0, 1.5, -6.6))

# bras robotisé orange et gris, posé en b, qui travaille au point v
func _robotique(b: Vector3, v: Vector3) -> void:
	_revol("fonce", [Vector2(0.75, 0), Vector2(0.7, 0.3), Vector2(0.5, 0.42), Vector2(0.5, 0.75), Vector2(0, 0.75)], 28, _tr(b))
	var d := v - b
	d.y = 0
	var u := d.normalized()
	var x := u.cross(Vector3.UP)
	var p0 := b + Vector3.UP * 0.95
	var p1 := p0 - u * 0.55 + Vector3.UP * 1.75
	var p2 := p0 + u * (d.length() * 0.45) + Vector3.UP * 2.35
	var p3 := v - u * 0.75 + Vector3.UP * 0.35
	_poutre("jaune", p0, p1, 0.5, 0.42, 0.34, 0.07)
	_poutre("jaune", p1, p2, 0.42, 0.3, 0.3, 0.06)
	_poutre("clair", p2, p3, 0.28, 0.18, 0.2, 0.04)
	for e: Array in [[p0, 0.34, 0.32], [p1, 0.3, 0.28], [p2, 0.22, 0.24], [p3, 0.13, 0.16]]:
		_cyl("fonce", e[0] - x * e[2], e[0] + x * e[2], e[1], 24)
		_cyl("acier", e[0] - x * (e[2] + 0.04), e[0] + x * (e[2] + 0.04), e[1] * 0.5, 18)
	var f := (v - p3).normalized()
	_cyl("acier", p3, p3 + f * 0.4, 0.05, 10)
	_cable(p1 + Vector3.UP * 0.3, p3 + Vector3.UP * 0.12, 0.12, 0.035)
	_cylindre(b, 0.75, 2.4)
	var l := OmniLight3D.new()
	l.position = p3 + f * 0.45
	l.light_color = Color("9fd8ff")
	l.omni_range = 4.5
	l.distance_fade_enabled = true
	l.distance_fade_begin = 45.0
	add_child(l)
	_soudures.append(l)
	var mi := MeshInstance3D.new()
	var s := SphereMesh.new()
	s.radius = 0.06
	s.height = 0.12
	mi.mesh = s
	mi.material_override = _lampe("arc", Color("d8f2ff"), 9.0)
	mi.visibility_range_end = 60.0
	l.add_child(mi)

# passerelle ronde à 5 m, avec son escalier au fond
func _passerelle() -> void:
	var avant := _petit
	_revol("grille", [Vector2(10.3, PASS - 0.18), Vector2(RI, PASS - 0.18), Vector2(RI, PASS), Vector2(10.3, PASS), Vector2(10.3, PASS - 0.18)], 72)
	_revol("titane", [Vector2(10.2, PASS - 0.32), Vector2(10.34, PASS - 0.32), Vector2(10.34, PASS + 0.12), Vector2(10.2, PASS + 0.12), Vector2(10.2, PASS - 0.32)], 72)
	_revol("cyan", [Vector2(10.19, PASS - 0.12), Vector2(10.19, PASS - 0.18)].map(func(p: Vector2) -> Vector2: return p), 72)
	_petit = true
	for i in 72:
		var a := i * 5.0
		if a > 184.0 and a < 200.0: continue        # arrivée de l escalier
		var p := _dir(a) * Vector3(0, PASS, 10.3)
		var q := _dir(a + 5.0) * Vector3(0, PASS, 10.3)
		if i % 2 == 0: _cyl("jaune", p, p + Vector3.UP * 1.1, 0.035, 8)
		for y: float in [1.1, 0.6]: _cyl("jaune", p + Vector3.UP * y, q + Vector3.UP * y, 0.035, 6)
	_petit = avant
	for i in 36:
		var t := _dir(i * 10.0 + 5.0)
		_bs(t, Vector3(2.25, 0.3, 2.3), Vector3(0, PASS - 0.15, 11.4))
		if not (i in [18, 19]): _bs(t, Vector3(1.85, 1.1, 0.1), Vector3(0, PASS + 0.55, 10.3))
		if i % 2 == 0: _xbox("titane", Vector3(0.2, 0.3, 2.1), t * _tr(Vector3(0, PASS - 0.35, 11.4)), 0.04)
	# escalier droit le long du fond
	var a := Vector3(5.0, SOL, -9.5)
	var b := Vector3(-1.6, PASS, -9.5)
	_escalier(a, b, 1.5, Vector3.BACK)
	var l := a.distance_to(b)
	_solide(Vector3(l, 0.3, 1.5), (a + b) / 2 - Vector3(0, 0.12, 0), Vector3(0, 0, -atan2(b.y - a.y, a.x - b.x)))
	_box("grille", Vector3(1.9, 0.16, 1.7), Vector3(-2.5, PASS - 0.08, -9.6), Vector3.ZERO, 0.02)
	_solide(Vector3(1.9, 0.3, 1.7), Vector3(-2.5, PASS - 0.15, -9.6))
	for z: float in [-8.85]: _garde([Vector3(-1.6, PASS, z), Vector3(-3.4, PASS, z)], 1.1)
	_box("titane", Vector3(0.24, PASS, 0.24), Vector3(-3.2, PASS / 2, -8.9), Vector3.ZERO, 0.04)

# deux ponts roulants jaunes sous le dôme, un châssis de robot pend au crochet
func _ponts() -> void:
	for s: float in [-1.0, 1.0]:
		var z := s * 5.2
		var l := sqrt(13.0 * 13.0 - z * z)
		for e: float in [-0.5, 0.5]:
			_box("jaune", Vector3(l * 2, 0.6, 0.28), Vector3(0, 8.7, z + e), Vector3.ZERO, 0.06)
			for i in 9: _box("titane", Vector3(0.12, 0.5, 0.34), Vector3(-l * 0.9 + i * l * 0.225, 8.7, z + e), Vector3.ZERO, 0.02)
		for e: float in [-1.0, 1.0]: _box("titane", Vector3(0.7, 0.8, 1.7), Vector3(e * (l - 0.2), 8.5, z), Vector3.ZERO, 0.08)
		var x := -4.6 * s
		_box("danger", Vector3(1.8, 0.4, 0.06), Vector3(x, 8.75, z + s * -0.68), Vector3.ZERO, 0.01)
		_box("fonce", Vector3(1.6, 0.8, 1.5), Vector3(x, 8.3, z), Vector3.ZERO, 0.1)
		_cyl("cable", Vector3(x, 8.0, z), Vector3(x, 6.9, z), 0.04, 8)
		_box("jaune", Vector3(0.35, 0.5, 0.3), Vector3(x, 6.8, z), Vector3.ZERO, 0.07)
		# châssis : buste, épaules, bassin
		_tronc("clair", Vector3(x, 5.55, z), [[0.3, 0.26, 0.0], [0.62, 0.4, 0.45], [0.55, 0.36, 0.95], [0.25, 0.2, 1.1]], 0.14)
		_cyl("fonce", Vector3(x - 0.85, 6.3, z), Vector3(x + 0.85, 6.3, z), 0.17, 16)
		_box("titane", Vector3(0.6, 0.3, 0.4), Vector3(x, 5.4, z), Vector3.ZERO, 0.06)
		_box("rouge", Vector3(0.24, 0.05, 0.05), Vector3(x, 6.2, z + 0.4), Vector3.ZERO, 0.01)

# noyau de plasma au centre : socle, colonne lumineuse, anneaux laser rouges qui montent et descendent
func _noyau() -> void:
	_revol("clair", [Vector2(2.5, SOL), Vector2(2.4, SOL + 0.5), Vector2(1.9, SOL + 0.85), Vector2(1.6, SOL + 0.85), Vector2(1.5, SOL + 0.6), Vector2(0, SOL + 0.6)], 48)
	_revol("orange", [Vector2(2.44, SOL + 0.32), Vector2(2.46, SOL + 0.36), Vector2(2.42, SOL + 0.42)], 48)
	_revol("cyan", [Vector2(1.84, SOL + 0.86), Vector2(1.66, SOL + 0.86)], 48)
	for i in 8: _xbox("titane", Vector3(0.4, 0.75, 0.5), _dir(i * 45.0 + 22.5) * _tr(Vector3(0, SOL + 0.35, 2.4)), 0.08)
	_revol("fonce", [Vector2(1.0, 7.3), Vector2(1.7, 7.5), Vector2(1.8, 7.9), Vector2(1.2, 8.35), Vector2(0, 8.35)], 40)
	_revol("cyan", [Vector2(0, 7.28), Vector2(1.0, 7.29)], 40)
	for s: float in [-1.0, 1.0]: _poutre("titane", Vector3(s * 1.2, 8.2, 0), Vector3(s * 3.0, 8.65, 5.0 * s), 0.25, 0.25, 0.25, 0.04)
	_cylindre(Vector3(0, SOL, 0), 2.3, 7.0)
	_plasma = StandardMaterial3D.new()
	_plasma.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_plasma.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_plasma.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_plasma.cull_mode = BaseMaterial3D.CULL_DISABLED
	_plasma.albedo_color = Color(0.25, 0.8, 1.0, 0.3)
	for e: Array in [[1.35, 0.95], [0.75, 0.55], [0.3, 0.2]]:
		var c := CylinderMesh.new()
		c.bottom_radius = e[0]
		c.top_radius = e[1]
		c.height = 6.4
		c.cap_top = false
		c.cap_bottom = false
		var mi := MeshInstance3D.new()
		mi.mesh = c
		mi.material_override = _plasma
		mi.position = Vector3(0, SOL + 3.8, 0)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)
	for i in 2:
		var to := TorusMesh.new()
		to.inner_radius = 1.62
		to.outer_radius = 1.7
		to.rings = 48
		to.ring_segments = 8
		var mi := MeshInstance3D.new()
		mi.mesh = to
		mi.material_override = _lampe("laser", Color("ff4a3a"), 5.0)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.position.y = 3.0 + i * 2.0
		add_child(mi)
		_anneaux.append(mi)
	_lumiere(Vector3(0, 4.0, 0), Color("5fd0ff"), 14.0, 3.0)

func _process(dt: float) -> void:
	super(dt)
	for i in _anneaux.size(): _anneaux[i].position.y = 4.2 + sin(_t * 0.7 + i * PI) * 2.3
	if _plasma: _plasma.albedo_color.a = 0.26 + 0.05 * sin(_t * 5.0) + 0.03 * sin(_t * 13.0)
	for i in _soudures.size():
		var on := fmod(_t + i * 1.7, 4.4) < 2.2
		_soudures[i].visible = on
		if on: _soudures[i].light_energy = randf_range(0.8, 3.2)

# robots en montage, debout sur leur socle (modèles des persos, figés ; pas dessinés de loin)
func _robots() -> void:
	for e: Array in [[26.0, "titan"], [88.0, "centurion"], [-88.0, "fleau"], [-26.0, "mastodonte"]]:
		var o: Node3D = load("res://assets/persos/%s/%s.scn" % [e[1], e[1]]).instantiate()
		add_child(o)
		var ap: AnimationPlayer = o.find_children("*", "AnimationPlayer", true, false)[0]
		var sk: Skeleton3D = o.find_children("*", "Skeleton3D", true, false)[0]
		var lib: AnimationLibrary = load("res://scripts/anim_lib.gd").build(ap.get_animation(ap.get_animation_list()[0]), sk.get_bone_rest(sk.find_bone("mixamorig_Hips")).origin.y)
		for l in ap.get_animation_library_list(): ap.remove_animation_library(l)
		ap.add_animation_library("", lib)
		ap.play("idle")
		ap.advance(0.1)
		ap.pause()
		load("res://scripts/persos.gd").tune(o, e[1], [0.0, 0.0, 1.0], true)
		var bas := INF
		var haut := -INF
		for i in sk.get_bone_count():
			var y := (sk.global_transform * sk.get_bone_global_pose(i).origin).y
			bas = minf(bas, y)
			haut = maxf(haut, y)
		o.scale *= 2.4 / (haut - bas)
		var t := _dir(e[0])
		o.position = t * Vector3(0, SOL + 0.28, 9.0)
		o.rotation.y = deg_to_rad(e[0]) + PI
		for m: MeshInstance3D in o.find_children("*", "MeshInstance3D", true, false): m.visibility_range_end = 60.0
