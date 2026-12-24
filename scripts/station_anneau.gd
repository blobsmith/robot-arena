class_name StationAnneau
extends StationSalles
# Mission 2, l anneau : un long couloir courbe dont tout le côté extérieur est vitré, face à la Lune.
# Deux cloisons le coupent en trois. Repère d une tranche : X vers l extérieur, Y haut, -Z vers la suite.

const R := 95.0
const FIN := 78.0                  # degrés parcourus
const CLOISONS := [27.0, 53.0]
var cloisons: Array[SlideDoor] = []

func _init() -> void: super("anneau")

static func tranche(deg: float) -> Transform3D:
	var a := deg_to_rad(deg)
	return Transform3D(Basis(Vector3.UP, a), Vector3(-R + cos(a) * R, 0, Z0 - sin(a) * R))

static func pt(deg: float, x := 0.0, y := 0.0) -> Vector3: return tranche(deg) * Vector3(x, F + y, 0)

func _l(k: String, s: Vector3, x: float, y: float, z := 0.0, rot := Vector3.ZERO, bis := 0.06) -> void:
	_box(k, s, Vector3(x, F + y, z), rot, bis)

func _corps() -> void:
	var li := func(u: float) -> Transform3D: return tranche(u)
	var n := 39
	var tire := func(k: String, pts: Array) -> void: _nerf(k, pts.map(func(p: Array) -> Vector2: return Vector2(p[0], F + p[1])), li, 0.0, FIN, n)
	tire.call("sol", [[-6.8, -0.6], [7.4, -0.6], [7.4, 0.0], [-6.8, 0.0]])
	tire.call("mur", [[-7.6, -0.6], [-6.0, -0.6], [-6.0, 3.6], [-4.4, 5.8], [-4.4, 6.6], [-7.6, 6.6]])
	tire.call("fonce", [[-4.6, 5.8], [3.6, 5.8], [3.6, 6.5], [-4.6, 6.5]])
	tire.call("mur", [[6.0, -0.6], [7.4, -0.6], [7.2, 0.5], [6.4, 0.7], [6.0, 0.5]])
	tire.call("clair", [[6.45, 3.1], [6.9, 3.1], [6.9, 3.5], [6.45, 3.5]])      # traverse des vitres
	tire.call("titane", [[-5.98, 1.0], [-5.8, 1.0], [-5.8, 1.35], [-5.98, 1.35]])
	tire.call("temoin", [[-5.99, 2.62], [-5.95, 2.62], [-5.95, 2.7], [-5.99, 2.7]])
	tire.call("grille", [[-1.1, 0.0], [1.1, 0.0], [1.1, 0.03], [-1.1, 0.03]])
	for s: float in [-1.0, 1.0]: tire.call("danger", [[s * 1.35 - 0.12, 0.0], [s * 1.35 + 0.12, 0.0], [s * 1.35 + 0.12, 0.02], [s * 1.35 - 0.12, 0.02]])
	for x: float in [-3.6, -3.0, 2.4]: tire.call("acier", [[x - 0.14, 5.3], [x + 0.14, 5.3], [x + 0.14, 5.58], [x - 0.14, 5.58]])
	# arches et montants
	for i in 13:
		_rep = tranche(i * FIN / 12.0)
		_l("titane", Vector3(0.5, 3.7, 0.9), -5.85, 1.8)
		_l("titane", Vector3(0.5, 2.8, 0.9), -5.1, 4.6, 0, Vector3(0, 0, -0.63))
		_l("titane", Vector3(9.4, 0.55, 0.9), -0.6, 5.65)
		_l("titane", Vector3(0.6, 3.4, 0.9), 6.6, 1.7)
		_l("titane", Vector3(0.6, 4.1, 0.9), 5.1, 4.6, 0, Vector3(0, 0, 0.83))
		_l("rouge_p", Vector3(0.12, 0.9, 1.0), -5.58, 2.0)
	for i in 36:
		if i % 3 == 0: continue
		_rep = tranche(i * FIN / 36.0)
		_l("clair", Vector3(0.28, 2.8, 0.22), 6.6, 1.9)
		_l("clair", Vector3(0.28, 3.9, 0.22), 5.1, 4.6, 0, Vector3(0, 0, 0.83))
	for i in 12:      # entre deux arches : portes de cabines, armoires, banc, rampe au plafond
		_rep = tranche((i + 0.5) * FIN / 12.0)
		if i % 2 == 0:
			_l("orange_p", Vector3(0.2, 3.0, 2.6), -5.92, 1.5)
			_l("clair", Vector3(0.24, 2.7, 2.0), -5.88, 1.35)
			_l("fonce", Vector3(0.28, 0.5, 0.9), -5.86, 1.95)
			_l("temoin", Vector3(0.3, 0.1, 0.5), -5.85, 2.78)
		else:
			for z: float in [-1.7, 0.0, 1.7]:
				_l("clair" if z != 0.0 else "fonce", Vector3(0.8, 2.3, 1.5), -5.6, 1.15, z, Vector3.ZERO, 0.1)
				_l("temoin", Vector3(0.05, 0.05, 0.6), -5.19, 1.9, z, Vector3.ZERO, 0.01)
		_l("fonce", Vector3(0.9, 0.45, 5.0), 5.2, 0.24)
		_l("clair", Vector3(1.0, 0.1, 5.2), 5.2, 0.5)
		_l("fonce", Vector3(1.0, 0.16, 4.4), -0.6, 5.72)
		_l("rampe%d" % clampi(i / 4, 0, 2), Vector3(0.7, 0.05, 4.0), -0.6, 5.62)
	# raccords avec les sas, un peu moins larges
	for e: Array in [[0.0, 0.35], [FIN, -0.35]]:
		_rep = tranche(e[0])
		for s: float in [-1.0, 1.0]: _l("mur", Vector3(3.8, 6.6, 0.7), s * 5.9, 3.0, e[1])
		_l("mur", Vector3(15.0, 1.9, 0.7), 0, 5.7, e[1])
	# cloisons
	for c: float in CLOISONS:
		_rep = tranche(c)
		_cadre(Vector3(0, F, 0), 6.7, 5.4, 4.6, 0.8)
		_l("mur", Vector3(12.0, 1.8, 0.8), 0, 5.7)
		_l("danger", Vector3(5.4, 0.02, 1.2), 0, 0.03, 1.4, Vector3.ZERO, 0.005)
		cloisons.append(_porte(Vector3(0, F, 0), 5.4, 4.6))
	# abris : caisses et malles
	for e: Array in [[7.0, -2.4, 0.2, 0], [11.0, 2.8, -0.3, 1], [15.5, -1.0, 1.4, 2], [21.0, 2.6, 0.1, 0], [22.5, -3.6, 0.0, 1],
			[33.0, -3.8, 0.1, 1], [35.5, 3.4, 0.2, 0], [46.0, 3.6, -0.2, 2], [48.0, -3.8, 0.0, 0],
			[58.0, 1.6, 0.3, 1], [62.0, -2.6, -0.1, 0], [66.5, 2.8, 1.3, 2], [71.0, -2.0, 0.2, 1]]:
		_rep = tranche(e[0])
		_caisse(Vector3(e[1], F, 0), e[2], ["clair", "orange_p", "titane"][e[3]])
	_rep = tranche(30.0)
	_bouclier(Vector3(-4.6, F, 0))
	_rep = tranche(56.0)
	_bouclier(Vector3(-4.6, F, 0))
	_rep = Transform3D.IDENTITY
	_sas_sortie(tranche(FIN) * _tr(Vector3(0, 0, 36.5)))

func _caisse(p: Vector3, cap: float, k: String) -> void:
	var t := _tr(p, Vector3(0, cap, 0))
	_xbox(k, Vector3(2.7, 1.45, 1.35), t.translated_local(Vector3(0, 0.75, 0)), 0.09)
	for x: float in [-1.25, 0.0, 1.25]: _xbox("fonce", Vector3(0.22, 1.56, 1.46), t.translated_local(Vector3(x, 0.78, 0)), 0.05)
	_xbox("danger", Vector3(0.9, 0.16, 0.03), t.translated_local(Vector3(0.62, 1.1, 0.69)), 0.005)

func _apres() -> void:
	_st = {}
	var li := func(u: float) -> Transform3D: return tranche(u)
	_nerf("verre", [Vector2(6.66, F + 0.6), Vector2(6.74, F + 0.6), Vector2(6.74, F + 3.3), Vector2(3.6, F + 6.3), Vector2(3.52, F + 6.2), Vector2(6.66, F + 3.25)], li, 0.0, FIN, 39)
	var mi := MeshInstance3D.new()
	mi.mesh = _mesh()
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	var cs := CollisionShape3D.new()
	cs.shape = mi.mesh.create_trimesh_shape()
	add_child(cs)
	# derrière la vitre, une épaisseur invisible : on ne peut pas être poussé à travers
	for i in 39:
		_rep = tranche((i + 0.5) * FIN / 39.0)
		var lg := (R + 8.0) * deg_to_rad(FIN / 39.0) + 0.1
		_solide(Vector3(2.0, 4.6, lg), Vector3(7.74, F + 1.7, 0))
		var a := Vector2(6.74, 3.3)
		var b := Vector2(3.6, 6.3)
		var no := Vector2(3.0, 3.14).normalized()
		var m := (a + b) / 2.0 + no
		_solide(Vector3(2.0, a.distance_to(b) + 1.0, lg), Vector3(m.x, F + m.y, 0), Vector3(0, 0, atan2(no.y, no.x)))
	for i in 12:
		_rep = tranche((i + 0.5) * FIN / 12.0)
		_omni(Vector3(4.6, F + 2.4, 0), Color("b8c8e8"), 11.0, 1.3)      # clarté de la Lune
		if i % 2 == 0: _secours.append(_omni(Vector3(-5.0, F + 2.6, 0), Color("ff9a4a"), 9.0, 2.0))
		var o := _omni(Vector3(-0.6, F + 4.6, 0), Color("dce9f8"), 13.0, 0.0)
		_lampes[clampi(i / 4, 0, 2)].append(o)
	_rep = Transform3D.IDENTITY

func _regle(j: int, k: float) -> void:
	courant[j] = k
	_mlampe[j].emission_energy_multiplier = lerpf(0.02, 4.0, k)
	for o: OmniLight3D in _lampes[j]: o.light_energy = 3.0 * k
