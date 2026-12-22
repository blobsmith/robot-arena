class_name MineTruck
extends BaseLunaire
# Foreur de minerai lunaire : camion lourd sur quatre trains de chenilles triangulaires, cabine à vitrage doré,
# bras articulé à tête de forage, grande benne pleine de minerai. 13 m sans le bras. L avant regarde vers +Z.

const TRAINS := [Vector3(-2.85, 0, 3.1), Vector3(2.85, 0, 3.1), Vector3(-2.85, 0, -3.7), Vector3(2.85, 0, -3.7)]
var debat := [0.0, 0.0, 0.0, 0.0]      # hauteur de chaque train par rapport au châssis (relief)
var pente := [0.0, 0.0, 0.0, 0.0]      # et son inclinaison

func _mat(k: String) -> Material:
	match k:
		"dore": return _baie()
		"tole": return _panneau("85888b", Vector2(1.5, 1.1), 0.45, 0.45, 0.0, 0, "0b0b0c", 0.75, 0.5)
		"benne": return _panneau("74777a", Vector2(2.1, 1.5), 0.55, 0.45, 0.0, 0, "0b0b0c", 0.95, 0.55)
		"patin": return BuildingSkin.worn(Color("2b2c2f"), 0.35, 0.62, 0.55, 0.75)
		"foret": return BuildingSkin.worn(Color("7c7f84"), 0.9, 0.34, 0.2, 0.5)
	return super(k)

func _ready() -> void:
	_chassis()
	for i in 4: _train(i)
	_cabine()
	_bras()
	_benne()
	_finish()
	_chocs()
	var sl := SpotLight3D.new()
	sl.position = Vector3(0, 2.6, 5.6)
	sl.rotation = Vector3(-0.2, PI, 0)
	sl.spot_range = 20.0
	sl.spot_angle = 44.0
	sl.light_energy = 2.5
	sl.light_color = Color("ffe2b0")
	sl.distance_fade_enabled = true
	sl.distance_fade_begin = 80.0
	add_child(sl)
	_lumiere(Vector3(2.0, 6.0, 1.6), Color("ff9a2a"), 5.0, 1.2)

# profil arrondi (z, y) : chaque coin est remplacé par une petite courbe
static func _rond(prof: Array, r := 0.25, n := 4) -> Array:
	var l := []
	for i in prof.size():
		var p: Vector2 = prof[i]
		var a: Vector2 = prof[posmod(i - 1, prof.size())]
		var b: Vector2 = prof[(i + 1) % prof.size()]
		var d := minf(r, minf(p.distance_to(a), p.distance_to(b)) * 0.45)
		var pa := p.move_toward(a, d)
		var pb := p.move_toward(b, d)
		for j in n + 1: l.append(pa.lerp(p, float(j) / n).lerp(p.lerp(pb, float(j) / n), float(j) / n))
	return l

func _chassis() -> void:
	for s: float in [-1.0, 1.0]:
		_ext("fonce", _rond([Vector2(-6.0, 2.0), Vector2(5.0, 2.0), Vector2(5.4, 2.35), Vector2(5.2, 2.75), Vector2(-6.2, 2.75)], 0.15), _long_x(s * 0.95), 0.5, 0.06)
	for z: float in [-5.8, -3.7, -1.6, 0.6, 3.1]: _cyl("titane", Vector3(-1.2, 2.35, z), Vector3(1.2, 2.35, z), 0.24, 20)
	_ext("fonce", _rond([Vector2(-1.2, 1.6), Vector2(1.2, 1.6), Vector2(1.6, 2.6), Vector2(-1.6, 2.6)], 0.2), _long_x(0), 1.9, 0.08)
	# essieux et suspensions vers les trains
	for i in 4:
		var c: Vector3 = TRAINS[i]
		var s := signf(c.x)
		var y: float = 1.35 + debat[i]
		_cyl("titane", Vector3(0, 2.2, c.z), Vector3(c.x - s * 0.5, y, c.z), 0.3, 22)
		_cyl("acier", Vector3(c.x - s * 1.0, y, c.z), Vector3(c.x + s * 0.2, y, c.z), 0.36, 26)
		for e: float in [-0.75, 0.75]: _verin(Vector3(s * 1.15, 2.75, c.z + e), Vector3(c.x - s * 0.72, y + 0.05, c.z + e * 0.6), 0.13)
	# réservoirs et coffres entre les trains, échelles d accès
	for s: float in [-1.0, 1.0]:
		var t := Transform3D(Basis(Vector3.RIGHT, PI / 2), Vector3(s * 1.95, 2.25, -0.35))
		_revol("tole", [Vector2(0, -0.95), Vector2(0.34, -0.95), Vector2(0.52, -0.8), Vector2(0.52, 0.8), Vector2(0.34, 0.95), Vector2(0, 0.95)], 28, t)
		for z: float in [-0.5, 0.5]: _revol("jaune", [Vector2(0.52, z - 0.06), Vector2(0.56, z - 0.05), Vector2(0.56, z + 0.05), Vector2(0.52, z + 0.06)], 28, t)
		_echelle(Vector3(s * 2.62, 0.75, 0.05), 2.2, Vector3(s, 0, 0))
		_cyl("titane", Vector3(s * 1.0, 2.3, 0.05), Vector3(s * 2.6, 2.3, 0.05), 0.07, 10)
		_coude("noir", [Vector3(s * 1.35, 2.85, 1.0), Vector3(s * 1.35, 2.85, -5.6)], 0.07)
	# pare chocs avant : berceau à deux gros tubes, crochets et bande de danger
	for y: float in [1.35, 2.05]: _cyl("titane", Vector3(-1.75, y, 5.75), Vector3(1.75, y, 5.75), 0.2, 20)
	for s: float in [-1.0, 1.0]:
		_ext("fonce", _rond([Vector2(4.6, 1.1), Vector2(5.9, 1.05), Vector2(6.05, 1.5), Vector2(5.95, 2.3), Vector2(4.8, 2.6)], 0.2), _long_x(s * 1.35), 0.34, 0.06)
		_revol("acier", [Vector2(0.12, -0.05), Vector2(0.2, 0), Vector2(0.12, 0.05), Vector2(0.07, 0), Vector2(0.12, -0.05)], 16, _tr(Vector3(s * 0.8, 1.35, 6.05), Vector3(0, 0, PI / 2)))
	_box("danger", Vector3(2.2, 0.4, 0.08), Vector3(0, 1.7, 5.9), Vector3.ZERO, 0.02)

# train de chenille : bande à patins autour de trois roues, galets, longeron de côté
func _train(i: int) -> void:
	var o: Vector3 = TRAINS[i]
	var s := signf(o.x)
	var t := Transform3D(Basis(Vector3.RIGHT, pente[i]), Vector3(o.x, debat[i], o.z))
	var roues := [[Vector2(0, 1.98), 0.42], [Vector2(1.72, 0.66), 0.52], [Vector2(-1.72, 0.66), 0.52]]      # (z, y), rayon
	var nuage := PackedVector2Array()
	for r: Array in roues:
		for k in 48: nuage.append(r[0] + Vector2.from_angle(k * TAU / 48) * (r[1] + 0.08))
	var tour := Geometry2D.convex_hull(nuage)
	var lg := 0.0
	for k in tour.size() - 1: lg += tour[k].distance_to(tour[k + 1])
	var n := 46
	var pas := lg / n
	var k := 0
	var fait := 0.0
	var pts: Array[Vector2] = []
	for j in n:
		while k < tour.size() - 2 and fait + tour[k].distance_to(tour[k + 1]) < j * pas:
			fait += tour[k].distance_to(tour[k + 1])
			k += 1
		pts.append(tour[k].move_toward(tour[k + 1], j * pas - fait))
	for j in n:
		var a := pts[j]
		var b := pts[(j + 1) % n]
		var d := (b - a).normalized()
		var w := Vector2(d.y, -d.x)
		if w.dot((a + b) / 2 - Vector2(0, 1.0)) < 0: w = -w
		var y := Vector3(0, w.y, w.x)
		var z := Vector3(0, d.y, d.x)
		var tp := t * Transform3D(Basis(y.cross(z), y, z), Vector3(0, (a.y + b.y) / 2, (a.x + b.x) / 2))
		_xbox("patin", Vector3(1.42, 0.1, pas * 0.93), tp, 0.02)
		for e: float in [-1.0, 1.0]:      # crampons en chevron
			_xbox("patin", Vector3(0.7, 0.13, pas * 0.34), tp * Transform3D(Basis(Vector3.UP, e * 0.36), Vector3(e * 0.35, 0.1, 0)), 0.025)
		if j % 2 == 0: _xbox("acier", Vector3(0.16, 0.12, pas * 0.5), tp.translated_local(Vector3(0, -0.09, 0)), 0.02)
	for r: Array in roues:
		var c: Vector2 = r[0]
		var ra: float = r[1]
		for e: float in [-1.0, 1.0]:
			var tr := t * Transform3D(Basis(Vector3(0, 0, 1), Vector3(e, 0, 0), Vector3(0, 1, 0)), Vector3(e * 0.36, c.y, c.x))
			_revol("tole", [Vector2(ra, -0.2), Vector2(ra, 0.2), Vector2(ra * 0.86, 0.25), Vector2(ra * 0.74, 0.14), Vector2(ra * 0.42, 0.14), Vector2(ra * 0.36, 0.28), Vector2(0, 0.28)], 36, tr)
			for q in 8: _cyl("acier", tr * Vector3(sin(q * TAU / 8) * ra * 0.58, 0.12, cos(q * TAU / 8) * ra * 0.58), tr * Vector3(sin(q * TAU / 8) * ra * 0.58, 0.18, cos(q * TAU / 8) * ra * 0.58), 0.035, 8)
	for q in 4: _cyl("titane", t * Vector3(-0.5, 0.4, -0.93 + q * 0.62), t * Vector3(0.5, 0.4, -0.93 + q * 0.62), 0.27, 22)
	# longeron extérieur ajouré, moyeu, repères jaunes
	for e: float in [-1.0, 1.0]:
		var lo := _rond([Vector2(-1.75, 0.45), Vector2(1.75, 0.45), Vector2(1.7, 0.85), Vector2(0.35, 1.75), Vector2(-0.35, 1.75), Vector2(-1.7, 0.85)], 0.3)
		_ext("tole", lo, t * _long_x(e * 0.62), 0.14, 0.04)
		_ext("fonce", _rond([Vector2(-1.1, 0.62), Vector2(1.1, 0.62), Vector2(1.0, 0.85), Vector2(0.3, 1.25), Vector2(-0.3, 1.25), Vector2(-1.0, 0.85)], 0.2), t * _long_x(e * 0.68), 0.06, 0.02)
	_cyl("fonce", t * Vector3(s * 0.6, 1.3, 0), t * Vector3(s * 0.86, 1.3, 0), 0.34, 28)
	_cyl("acier", t * Vector3(s * 0.8, 1.3, 0), t * Vector3(s * 0.92, 1.3, 0), 0.2, 24)
	for e: float in [-1.0, 1.0]: _xbox("danger", Vector3(0.04, 0.2, 0.55), t * Transform3D(Basis(Vector3.RIGHT, e * 0.6), Vector3(s * 0.71, 1.08, e * 0.95)), 0.01)

func _cabine() -> void:
	# plateforme et ailes au dessus des chenilles
	_ext("tole", _rond([Vector2(0.9, 2.7), Vector2(5.3, 2.7), Vector2(5.5, 3.0), Vector2(5.2, 3.25), Vector2(0.9, 3.25)], 0.12), _long_x(0), 4.6, 0.1)
	for s: float in [-1.0, 1.0]:
		_ext("tole", _rond([Vector2(1.3, 3.0), Vector2(4.2, 3.0), Vector2(5.35, 2.55), Vector2(5.6, 2.75), Vector2(5.4, 3.1), Vector2(4.4, 3.35), Vector2(1.3, 3.35)].slice(0, 3) + [Vector2(5.55, 2.8), Vector2(4.35, 3.32), Vector2(1.3, 3.32)], 0.15), _long_x(s * 2.95), 1.35, 0.08)
		_box("grille", Vector3(1.2, 0.04, 2.8), Vector3(s * 2.95, 3.35, 2.8), Vector3.ZERO, 0.01)
		_garde([Vector3(s * 3.55, 3.34, 1.4), Vector3(s * 3.55, 3.34, 4.2)], 1.0)
		_garde([Vector3(s * 3.55, 3.34, 4.2), Vector3(s * 2.5, 3.34, 4.2)], 1.0)
		# phares doubles
		var t := _tr(Vector3(s * 2.95, 2.72, 5.52), Vector3(0.15, 0, 0))
		_xbox("fonce", Vector3(1.0, 0.42, 0.24), t, 0.08)
		for e: float in [-0.24, 0.24]: _cyl("phare", t * Vector3(e, 0, 0.1), t * Vector3(e, 0, 0.15), 0.14, 20)
	# cabine à facettes, à gauche du conducteur : bas rentrant, grande vitre, haut fuyant
	var cx := 1.15
	var prof := [Vector2(1.7, 3.2), Vector2(4.75, 3.2), Vector2(5.35, 4.15), Vector2(4.6, 5.45), Vector2(4.1, 5.72), Vector2(1.7, 5.72)]
	_ext("tole", prof, _long_x(cx), 2.35, 0.16)
	for e: Array in [[Vector2(5.35, 4.15), Vector2(4.6, 5.45), 0.0], [Vector2(4.75, 3.2), Vector2(5.35, 4.15), 0.0]]:
		var a: Vector2 = e[0]
		var b: Vector2 = e[1]
		var u := (b - a).normalized()
		var m := (a + b) / 2
		var nn := Vector2(u.y, -u.x)
		if nn.x < 0: nn = -nn
		var t := Transform3D(Basis(Vector3.RIGHT, Vector3(0, u.y, u.x), Vector3(0, nn.y, nn.x)), Vector3(cx, m.y, m.x))
		var h := a.distance_to(b)
		_xbox("fonce", Vector3(2.12, h - 0.1, 0.08), t.translated_local(Vector3(0, 0, 0.02)), 0.04)
		for s: float in [-1.0, 1.0]: _xbox("dore", Vector3(0.94, h - 0.28, 0.06), t.translated_local(Vector3(s * 0.5, 0, 0.06)), 0.03)
	for s: float in [-1.0, 1.0]:      # vitres de côté, taillées en pointe
		var x := cx + s * 1.18
		_ext("fonce", [Vector2(3.05, 3.95), Vector2(4.85, 3.95), Vector2(5.05, 4.2), Vector2(4.45, 5.3), Vector2(3.05, 5.3)], _long_x(x), 0.08, 0.02)
		_ext("dore", [Vector2(3.17, 4.07), Vector2(4.75, 4.07), Vector2(4.9, 4.24), Vector2(4.37, 5.18), Vector2(3.17, 5.18)], _long_x(x + s * 0.03), 0.07, 0.02)
		_box("fonce", Vector3(0.06, 1.7, 0.05), Vector3(x + s * 0.02, 4.35, 2.95), Vector3.ZERO, 0.01)
		_box("acier", Vector3(0.08, 0.08, 0.35), Vector3(x + s * 0.06, 4.2, 2.6), Vector3.ZERO, 0.02)
	_box("danger", Vector3(2.0, 0.26, 0.06), Vector3(cx, 3.12, 5.36), Vector3(-0.1, 0, 0), 0.01)
	# capot moteur entre le bras et la cabine, toit technique
	_ext("tole", _rond([Vector2(1.0, 3.2), Vector2(4.3, 3.2), Vector2(4.3, 4.7), Vector2(3.8, 5.3), Vector2(1.0, 5.5)], 0.2), _long_x(-0.95), 1.9, 0.12)
	_aeration(Vector3(-0.35, 4.0, 4.33), 0.62, 1.1, Vector3.BACK)
	for i in 2: _aeration(Vector3(-1.92, 4.2, 1.7 + i * 1.15), 0.9, 1.0, Vector3.LEFT)
	_ext("tole", _rond([Vector2(0.75, 3.2), Vector2(1.9, 3.2), Vector2(1.9, 5.45), Vector2(0.75, 5.3)], 0.12), _long_x(0.2), 4.1, 0.12)
	_tronc("fonce", Vector3(-0.8, 5.35, 2.2), [[0.75, 0.6, 0.0], [0.75, 0.6, 0.2], [0.5, 0.4, 0.38]], 0.2)
	_tronc("titane", Vector3(1.15, 5.7, 3.3), [[0.8, 0.45, 0.0], [0.8, 0.45, 0.14], [0.65, 0.3, 0.24]], 0.15)
	for s: float in [-1.0, 1.0]:      # rampe de projecteurs
		for e in 2:
			var p := Vector3(cx + s * (0.35 + e * 0.5), 5.86, 4.05)
			_revol("fonce", [Vector2(0, -0.2), Vector2(0.09, -0.16), Vector2(0.13, 0.1), Vector2(0.1, 0.1)], 18, Transform3D(Basis(Vector3.RIGHT, PI / 2), p))
			_cyl("phare", p + Vector3(0, 0, 0.05), p + Vector3(0, 0, 0.09), 0.1, 18)
	# gyrophare orange et antennes
	_cyl("noir", Vector3(2.0, 5.7, 2.1), Vector3(2.0, 5.85, 2.1), 0.2, 20)
	_revol("orange", [Vector2(0.15, 5.85), Vector2(0.15, 6.08), Vector2(0.1, 6.17), Vector2(0, 6.19)], 20, _tr(Vector3(2.0, 0, 2.1)))
	_antenne(Vector3(-0.8, 5.7, 2.2), 2.6)
	_antenne(Vector3(0.6, 5.7, 2.0), 1.9, false)

# bras : pied, flèche coudée, balancier, poignet, tête de forage
func _bras() -> void:
	var x := -1.75
	var a := Vector3(x, 3.75, 4.35)
	var b := Vector3(x, 6.9, 5.5)
	var c := Vector3(x, 6.75, 8.0)
	var d := Vector3(x, 3.45, 9.1)
	_tronc("titane", Vector3(x, 3.2, 4.35), [[0.72, 0.75, 0.0], [0.72, 0.75, 0.2], [0.55, 0.55, 0.5]], 0.25)
	for s: float in [-1.0, 1.0]: _ext("fonce", _rond([Vector2(3.85, 3.3), Vector2(4.85, 3.3), Vector2(4.65, 4.05), Vector2(4.05, 4.05)], 0.2), _long_x(x + s * 0.42), 0.16, 0.04)
	_poutre("tole", a, b, 0.62, 0.95, 0.58, 0.09)
	_poutre("tole", b, c, 0.95, 0.66, 0.58, 0.09)
	_poutre("tole", c + Vector3(0, 0.35, -0.12), d, 0.85, 0.46, 0.5, 0.08)
	for e: Array in [[a, 0.32, 0.66], [b, 0.46, 0.4], [c, 0.34, 0.42], [d, 0.26, 0.36]]:
		_cyl("fonce", e[0] - Vector3(e[2], 0, 0), e[0] + Vector3(e[2], 0, 0), e[1], 28)
		_cyl("acier", e[0] - Vector3(e[2] + 0.06, 0, 0), e[0] + Vector3(e[2] + 0.06, 0, 0), e[1] * 0.5, 22)
	for s: float in [-1.0, 1.0]:      # bandes de danger sur les flancs
		var u := (c - b).normalized()
		_xbox("danger", Vector3(0.04, 0.42, 1.0), Transform3D(Basis(Vector3.RIGHT, u.cross(Vector3.RIGHT), u), b.lerp(c, 0.52) + Vector3(s * 0.3, 0, 0)), 0.01)
		var v := (d - c).normalized()
		_xbox("danger", Vector3(0.04, 0.36, 0.95), Transform3D(Basis(Vector3.RIGHT, v.cross(Vector3.RIGHT), v), c.lerp(d, 0.42) + Vector3(s * 0.26, 0.12, -0.02)), 0.01)
		_verin(Vector3(x + s * 0.44, 3.75, 5.15), Vector3(x + s * 0.44, 6.1, 5.75), 0.13)
	_verin(b + Vector3(0, 0.62, 0.2), c + Vector3(0, 0.72, 0.15), 0.13)
	_verin(c.lerp(d, 0.18) + Vector3(0, 0.1, 0.55), d + Vector3(0, 0.35, 0.42), 0.11)
	for s: float in [-1.0, 1.0]:      # flexibles
		var l := []
		for q: Vector3 in [Vector3(0, 4.0, 4.0), Vector3(0, 5.6, 4.6), Vector3(0, 7.35, 5.2), Vector3(0, 7.4, 7.2), Vector3(0, 6.9, 7.9), Vector3(0, 5.2, 8.0), Vector3(0, 3.6, 8.7)]: l.append(q + Vector3(x + s * 0.14, 0, 0))
		_coude("cable", l, 0.05)
	# poignet et tête : carter à griffes, couronne, vis conique
	var w := Transform3D(Basis(Vector3.RIGHT, 0.12), d)
	_revol("fonce", [Vector2(0.3, 0.1), Vector2(0.42, -0.1), Vector2(0.42, -0.5), Vector2(0.62, -0.68), Vector2(0.62, -1.0), Vector2(0, -1.0)].map(func(p: Vector2) -> Vector2: return p), 30, w)
	for i in 6:
		var r := w * Transform3D(Basis(Vector3.UP, i * TAU / 6), Vector3.ZERO)
		_ext("tole", _rond([Vector2(0.45, -0.55), Vector2(0.8, -0.7), Vector2(0.88, -1.2), Vector2(0.62, -1.62), Vector2(0.52, -1.1)], 0.08), r * Transform3D(Basis(Vector3(0, 0, 1), Vector3(0, 1, 0), Vector3(-1, 0, 0)), Vector3.ZERO), 0.3, 0.04)
		_cyl("acier", r * Vector3(-0.2, -0.78, 0.66), r * Vector3(0.2, -0.78, 0.66), 0.07, 12)
	var cone := func(y: float) -> float: return lerpf(0.5, 0.04, pow(clampf((-y - 1.0) / 1.75, 0.0, 1.0), 1.15))      # rayon de l âme
	var am := []
	for i in 13: am.append(Vector2(cone.call(-1.0 - i * 1.75 / 12), -1.0 - i * 1.75 / 12))
	am.reverse()
	_revol("foret", [Vector2(0, -2.8)] + am, 30, w)
	var st := _surf("foret")
	for q in 2:      # deux filets tranchants
		var pr := []
		for i in 73:
			var y := -1.05 - i * 1.6 / 72
			var an := q * PI + i * TAU * 2.6 / 72
			var ra: float = cone.call(y)
			var r := Vector3(sin(an), 0, cos(an))
			pr.append([w * (r * ra * 0.9 + Vector3.UP * (y + 0.09)), w * (r * (ra + 0.05 + ra * 0.45) + Vector3.UP * (y - 0.03)), w * (r * ra * 0.9 + Vector3.UP * (y - 0.09)), (w.basis * (r * 0.4 + Vector3.UP)).normalized(), (w.basis * (r * 0.4 - Vector3.UP)).normalized()])
		for i in 72:
			_flat(st, [pr[i][0], pr[i + 1][0], pr[i + 1][1], pr[i][1]], pr[i][3], 0.6)
			_flat(st, [pr[i][1], pr[i + 1][1], pr[i + 1][2], pr[i][2]], pr[i][4], 0.6)
	_lumiere(w * Vector3(0, -0.6, 1.2), Color("ffd9a0"), 5.0, 1.0)

# benne évasée : parois épaisses, nervures, casquette au dessus de la cabine, bec arrière relevé
func _benne() -> void:
	var zb := -5.3
	var zh := -7.1
	var bas := 1.75      # demi-largeurs
	var hau := 2.75
	var yb := 2.95
	var yh := 5.75
	var fa := 0.55       # avant
	var fh := 1.1
	for s: float in [-1.0, 1.0]:
		_plaque("benne", [Vector3(s * bas, yb, zb), Vector3(s * bas, yb, fa), Vector3(s * hau, yh, fh), Vector3(s * hau, yh, zh)], 0.18, 0.05)
		var n := Vector3(yh - yb, -(hau - bas), 0).normalized() * Vector3(s, 1, 1)
		for i in 6:      # nervures
			var z0 := lerpf(zb + 0.25, fa - 0.2, i / 5.0)
			var z1 := lerpf(zh + 0.55, fh - 0.3, i / 5.0)
			_poutre("tole", Vector3(s * bas, yb, z0) + n * 0.16, Vector3(s * hau, yh - 0.1, z1) + n * 0.16, 0.24, 0.24, 0.26, 0.05)
		_xbox("tole", Vector3(0.42, 0.36, fh - zh + 0.1), _tr(Vector3(s * (hau + 0.06), yh, (fh + zh) / 2)), 0.09)
		_xbox("danger", Vector3(0.05, 0.24, 1.3), _tr(Vector3(s * (hau + 0.28), yh, zh + 1.0)), 0.01)
		_xbox("danger", Vector3(0.05, 0.24, 1.0), _tr(Vector3(s * (hau + 0.28), yh, fh - 0.9)), 0.01)
		_box("rouge", Vector3(0.5, 0.12, 0.06), Vector3(s * 1.2, 2.45, -6.24), Vector3.ZERO, 0.01)
		_verin(Vector3(s * 0.5, 2.3, 0.2), Vector3(s * 0.5, 3.1, -2.2), 0.18)
	_plaque("benne", [Vector3(-bas, yb, fa), Vector3(bas, yb, fa), Vector3(hau, yh, fh), Vector3(-hau, yh, fh)], 0.18, 0.05)
	_plaque("benne", [Vector3(-bas, yb, zb), Vector3(bas, yb, zb), Vector3(hau, yh, zh), Vector3(-hau, yh, zh)], 0.18, 0.05)
	_plaque("fonce", [Vector3(-bas, yb, zb), Vector3(bas, yb, zb), Vector3(bas, yb, fa), Vector3(-bas, yb, fa)], 0.3, 0.05)
	for z: float in [-4.4, -2.4, -0.4]: _box("fonce", Vector3(3.7, 0.3, 0.3), Vector3(0, 2.82, z), Vector3.ZERO, 0.05)
	_xbox("tole", Vector3(hau * 2 + 0.5, 0.36, 0.42), _tr(Vector3(0, yh, zh)), 0.09)
	for i in 4: _poutre("tole", Vector3(-1.2 + i * 0.8, yb, zb - 0.12), Vector3(-1.8 + i * 1.2, yh - 0.1, zh - 0.14), 0.22, 0.22, 0.24, 0.05)
	# casquette
	_plaque("benne", [Vector3(-hau - 0.1, yh + 0.02, fh - 0.1), Vector3(hau + 0.1, yh + 0.02, fh - 0.1), Vector3(hau - 0.15, yh + 0.62, fh + 1.25), Vector3(-hau + 0.15, yh + 0.62, fh + 1.25)], 0.2, 0.06)
	for i in 5: _plaque("tole", [Vector3(-2.0 + i - 0.06, yh - 0.12, fh), Vector3(-2.0 + i + 0.06, yh - 0.12, fh), Vector3(-2.0 + i + 0.06, yh + 0.46, fh + 1.15), Vector3(-2.0 + i - 0.06, yh + 0.46, fh + 1.15)], 0.14, 0.02)
	var tas := MeshInstance3D.new()
	tas.mesh = heap(2.5, 1.5, 5)
	tas.material_override = ore_material()
	tas.scale = Vector3(1.0, 1, 1.45)
	tas.position = Vector3(0, 5.2, -3.0)
	add_child(tas)
	# fond de minerai sous le tas, jusqu aux parois
	_minerai(_tr(Vector3(0, 5.1, -3.0)), 5.2, 7.9, 0.75, 8)

func _chocs() -> void:
	for i in 4:
		var c: Vector3 = TRAINS[i]
		_solide(Vector3(1.45, 1.5, 4.4), Vector3(c.x, 0.75 + debat[i], c.z), Vector3(pente[i], 0, 0))
		_solide(Vector3(1.45, 1.1, 2.0), Vector3(c.x, 1.9 + debat[i], c.z), Vector3(pente[i], 0, 0))
	_solide(Vector3(4.4, 1.5, 12.0), Vector3(0, 2.1, -0.2))
	_solide(Vector3(4.7, 2.5, 4.2), Vector3(0, 4.45, 3.0))
	_solide(Vector3(7.1, 0.7, 4.2), Vector3(0, 3.05, 3.4))
	var l := []
	for s: float in [-1.0, 1.0]: l.append_array([Vector3(s * 1.85, 2.8, -5.4), Vector3(s * 1.85, 2.8, 0.65), Vector3(s * 3.0, 5.9, 1.2), Vector3(s * 3.0, 5.9, -7.3), Vector3(s * 0.8, 6.7, -3.0)])
	_convexe(l)
	_solide(Vector3(5.4, 0.5, 1.6), Vector3(0, 6.1, 1.8), Vector3(-0.42, 0, 0))
	# bras et foret
	_solide(Vector3(0.9, 3.6, 0.9), Vector3(-1.75, 5.3, 4.95), Vector3(0.35, 0, 0))
	_solide(Vector3(0.9, 1.0, 3.2), Vector3(-1.75, 6.85, 6.75))
	_solide(Vector3(0.9, 3.8, 0.9), Vector3(-1.75, 5.1, 8.55), Vector3(-0.32, 0, 0))
	_solide(Vector3(1.5, 2.9, 1.5), Vector3(-1.75, 1.95, 8.95))
