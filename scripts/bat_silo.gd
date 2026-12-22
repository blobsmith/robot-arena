class_name BatSilo
extends BaseLunaire
# Silo de lancement : anneau de béton autour d une fosse, plateforme élévatrice qui remonte le robot, portique, bras robotisé,
# porte ronde blindée roulée sur le côté et rampe à l avant (+Z). 19 m de diamètre.
# plateforme : le plateau mobile ; monte(k) le règle, k = 0 au fond, 1 au niveau du seuil.

const RI := 5.2          # rayon intérieur
const FOND := 6.0
const SEUIL := 0.35        # hauteur du seuil et du plateau en haut de course
const OUV := 0.5        # demi-angle de l ouverture avant
var plateforme: AnimatableBody3D

func _mat(k: String) -> Material:
	match k:
		"mur": return _panneau("787a79", Vector2(2.75, 1.7), 0.18, 0.6, 8.75)
		"puits": return _panneau("5c6166", Vector2(2.04, 1.5), 0.4, 0.5, 5.2)
	return super(k)

func _ready() -> void:
	set_meta("trou", RI + 0.6)
	_anneau()
	_fosse()
	_entree()
	_portique()
	_bras()
	_autour()
	_eclairage()
	_finish()
	_plateau()

# éclairage des façades (voir BaseLunaire._applique)
func _eclairage() -> void:
	_applique(Vector3(-2.95, 4.55, 6.35), Vector3(0.8, 0, 0.6), 1.1, 8.0, 0.9)
	_applique(Vector3(6.75, 3.6, 5.75), Vector3(0.85, 0, 0.55), 1.1, 8.0, 0.9)

func monte(k: float) -> void:
	plateforme.position.y = lerpf(-FOND + 0.9, SEUIL, k)

func _anneau() -> void:
	var pr := [Vector2(RI, -1.0), Vector2(9.9, -1.0), Vector2(9.8, 0.3), Vector2(9.0, 0.9), Vector2(8.75, 1.2), Vector2(8.75, 4.0), Vector2(8.3, 4.7), Vector2(7.6, 5.0), Vector2(6.1, 5.0), Vector2(RI, 4.55), Vector2(RI, -1.0)]
	_revol("mur", pr, 72, Transform3D.IDENTITY, OUV, TAU - OUV, false, true)
	# lisse supérieure, bandeau rainuré, éclairage du bord
	var a0 := OUV + 0.06
	var a1 := TAU - OUV - 0.06
	_revol("clair", [Vector2(6.35, 4.95), Vector2(7.5, 4.95), Vector2(7.45, 5.25), Vector2(6.5, 5.25), Vector2(6.35, 4.95)], 72, Transform3D.IDENTITY, a0, a1, false, true)
	_revol("noir", [Vector2(8.72, 3.0), Vector2(8.82, 3.0), Vector2(8.82, 3.3), Vector2(8.72, 3.3)], 72, Transform3D.IDENTITY, a0, a1)
	_revol("orange", [Vector2(5.3, 4.62), Vector2(5.18, 4.55), Vector2(5.18, 4.45)], 72, Transform3D.IDENTITY, a1, a0)
	# collisions du mur
	for i in 16:
		var a := lerpf(OUV + 0.17, TAU - OUV - 0.17, i / 15.0)
		_solide(Vector3(3.2, 6.0, 3.6), Vector3(sin(a) * 7.0, 2.0, cos(a) * 7.0), Vector3(0, a, 0))
	# huit mâchoires à cheval sur le mur, avec vérin dehors
	for i in 8:
		var a := PI / 8 + i * PI / 4
		var t := _radial(a)
		if i in [0, 7]: t = _radial(OUV + 0.11 if i == 0 else -OUV - 0.11)
		_ext("nervure", [Vector2(8.6, -1.0), Vector2(10.4, -1.0), Vector2(10.3, 0.6), Vector2(9.3, 4.9), Vector2(8.6, 5.3)], t, 1.25, 0.1)
		_ext("titane", [Vector2(5.0, 4.6), Vector2(6.0, 5.1), Vector2(9.2, 5.1), Vector2(8.9, 5.6), Vector2(5.9, 5.6), Vector2(5.0, 5.2)], t, 1.0, 0.08)
		_xbox("jaune", Vector3(0.9, 0.14, 1.04), t.translated_local(Vector3(6.6, 5.6, 0)), 0.03)
		_solide_ext([Vector2(8.6, -1.0), Vector2(10.4, -1.0), Vector2(9.3, 5.3), Vector2(8.6, 5.3)], t, 1.25)
		if i in [0, 1, 6, 7]:
			_ext("beton", [Vector2(10.0, -1.0), Vector2(12.6, -1.0), Vector2(12.4, 0.35), Vector2(11.6, 0.7), Vector2(10.0, 0.7)], t, 1.5, 0.1)
			_solide_ext([Vector2(10.0, -1.0), Vector2(12.6, -1.0), Vector2(12.4, 0.35), Vector2(11.6, 0.7), Vector2(10.0, 0.7)], t, 1.5)
			for s: float in [-0.36, 0.36]: _verin(t * Vector3(11.7, 0.75, s), t * Vector3(9.75, 3.9, s), 0.17)
	# évents
	for i in 4:
		var a: float = [1.15, 2.2, TAU - 2.2, TAU - 1.15][i]
		var p := Vector3(sin(a) * 7.0, 5.2, cos(a) * 7.0)
		_revol("fonce", [Vector2(0.55, 0), Vector2(0.55, 0.5), Vector2(0.42, 0.55), Vector2(0.42, 0.2), Vector2(0, 0.2)], 20, _tr(p))
		_revol("rouge", [Vector2(0.56, 0.3), Vector2(0.59, 0.34), Vector2(0.56, 0.38)], 20, _tr(p))
		_vapeur(p + Vector3.UP * 0.5)
	for i in 5:
		var a := 1.5 + i * 0.82
		var t := _radial(a)
		_aeration(t * Vector3(8.8, 1.9, 0), 1.7, 0.9, t.basis.x)

func _fosse() -> void:
	# la paroi regarde vers le centre : profil parcouru de haut en bas
	_revol("puits", [Vector2(RI, 0.4), Vector2(RI, -FOND)], 72)
	for y: float in [-0.35, -2.4, -4.4]:
		_revol("titane", [Vector2(RI, y + 0.25), Vector2(RI - 0.22, y + 0.17), Vector2(RI - 0.22, y - 0.17), Vector2(RI, y - 0.25)], 72)
		_revol("cyan", [Vector2(RI - 0.23, y + 0.05), Vector2(RI - 0.23, y - 0.05)], 72)
	for i in 12:
		var t := _radial(i * TAU / 12 + 0.26)
		_xbox("fonce", Vector3(0.35, FOND, 0.7), t.translated_local(Vector3(RI - 0.12, -FOND / 2, 0)), 0.05)
		if i > 0 and i < 11 and i % 2:       # colonnes lumineuses à l intérieur du mur
			_xbox("titane", Vector3(0.3, 4.2, 1.1), t.translated_local(Vector3(RI - 0.05, 2.3, 0)), 0.06)
			_xbox("cyan", Vector3(0.06, 3.0, 0.14), t.translated_local(Vector3(RI - 0.22, 2.4, 0)), 0.01)
	# fond : iris à huit lames autour d un moyeu
	_revol("fonce", [Vector2(RI, -FOND), Vector2(0, -FOND)].duplicate(), 72, Transform3D(Basis(Vector3(1, 0, 0), Vector3(0, 1, 0), Vector3(0, 0, 1)), Vector3.ZERO))
	for i in 8:
		var t := Transform3D(Basis(Vector3.UP, i * PI / 4), Vector3(0, -FOND + 0.03 + i * 0.004, 0))
		_xbox("titane", Vector3(0.14, 0.06, 4.0), t * Transform3D(Basis(Vector3.UP, 0.5), Vector3(1.55, 0, 2.6)), 0.02)
	_revol("titane", [Vector2(1.6, -FOND), Vector2(1.6, -FOND + 0.35), Vector2(1.3, -FOND + 0.45), Vector2(0, -FOND + 0.45)], 32)
	_solide(Vector3(11, 0.5, 11), Vector3(0, -FOND - 0.25, 0))
	for i in 16:      # paroi de la fosse
		var a := i * TAU / 16
		_solide(Vector3(2.4, FOND - 0.6, 0.8), Vector3(sin(a) * (RI + 0.35), -FOND / 2 - 0.6, cos(a) * (RI + 0.35)), Vector3(0, a, 0))
	for x: float in [-1.0, 1.0]:      # garde-corps du seuil, de chaque côté de la passerelle
		_garde([Vector3(x * 1.4, SEUIL, 5.1), Vector3(x * 2.45, SEUIL, 5.1)], 1.05)
		_solide(Vector3(1.1, 1.1, 0.12), Vector3(x * 1.93, SEUIL + 0.55, 5.1))
	_echelle(Vector3(-RI + 0.25, -FOND, 0.4), FOND + 0.4, Vector3(1, 0, 0))
	_lumiere(Vector3(0, -3.2, 0), Color("6fd6e6"), 8.0, 2.4)
	_lumiere(Vector3(0, 3.4, -2.4), Color("a9e6f2"), 8.0, 1.5)

func _entree() -> void:
	# socle sous le seuil : ferme le sol entre les deux montants ; et butée sous le seuil quand le plateau est en bas
	_revol("clair", [Vector2(RI - 0.05, -1.0), Vector2(9.2, -1.0), Vector2(9.2, 0.1), Vector2(RI - 0.05, 0.1), Vector2(RI - 0.05, -1.0)], 10, Transform3D.IDENTITY, -OUV, OUV, false, true)
	_solide(Vector3(8.0, 1.1, 4.2), Vector3(0, -0.45, 7.25))
	_solide(Vector3(5.2, FOND, 0.3), Vector3(0, SEUIL - 0.05 - FOND / 2, 5.12))
	# seuil et rampe
	var s := [Vector2(RI - 0.3, -0.9), Vector2(11.0, -0.9), Vector2(11.0, SEUIL), Vector2(RI - 0.3, SEUIL)]
	_ext("grille", s, _radial(0), 5.0, 0.03)
	_solide_ext(s, _radial(0), 5.0)
	var r := [Vector2(11.0, -0.9), Vector2(14.4, -0.9), Vector2(14.4, 0.0), Vector2(11.0, SEUIL)]
	_ext("clair", r, _radial(0), 6.4, 0.05)
	_solide_ext(r, _radial(0), 6.4)
	for x: float in [-1.0, 1.0]:
		_xbox("danger", Vector3(0.5, 0.1, 3.3), _tr(Vector3(x * 2.9, 0.2, 12.7), Vector3(0.103, 0, 0)), 0.02)
		# montants de l ouverture
		var t := _radial(x * OUV)
		_ext("clair", [Vector2(RI - 0.15, -0.9), Vector2(9.2, -0.9), Vector2(9.0, 4.2), Vector2(8.4, 5.2), Vector2(RI - 0.15, 4.8)], t, 0.7, 0.1)
		_xbox("danger", Vector3(3.2, 0.5, 0.06), t.translated_local(Vector3(7.2, 1.0, -x * 0.37)), 0.01)
		_xbox("cyan", Vector3(0.1, 3.0, 0.05), t.translated_local(Vector3(6.0, 2.5, -x * 0.36)), 0.01)
	_box("danger", Vector3(4.6, 0.05, 0.35), Vector3(0, SEUIL + 0.01, 5.2), Vector3.ZERO, 0.01)
	# grande porte ronde, roulée à gauche de l ouverture sur son rail
	var c := Vector3(-6.9, 2.35, 9.0)
	var t2 := Transform3D(Basis(Vector3.UP, -0.6) * Basis(Vector3.RIGHT, PI / 2), c)
	_revol("clair", [Vector2(0, -0.45), Vector2(2.3, -0.45), Vector2(2.55, -0.3), Vector2(2.55, 0.3), Vector2(2.3, 0.45), Vector2(1.9, 0.45), Vector2(1.8, 0.3), Vector2(0, 0.3)], 48, t2)
	for i in 16: _xbox("titane", Vector3(0.42, 0.7, 0.4), t2 * Transform3D(Basis(Vector3.UP, i * TAU / 16), Vector3.ZERO) * Transform3D(Basis.IDENTITY, Vector3(0, 0, 2.62)), 0.07)
	for i in 6: _xbox("fonce", Vector3(0.34, 0.2, 1.25), t2 * Transform3D(Basis(Vector3.UP, i * TAU / 6), Vector3.ZERO) * Transform3D(Basis.IDENTITY, Vector3(0, 0.36, 1.15)), 0.05)
	_revol("jaune", [Vector2(0.62, 0.3), Vector2(0.62, 0.52), Vector2(0.5, 0.6), Vector2(0, 0.6)], 28, t2)
	_revol("noir", [Vector2(0.24, 0.6), Vector2(0.24, 0.68), Vector2(0, 0.68)], 16, t2)
	_xbox("fonce", Vector3(6.4, 0.4, 1.3), Transform3D(Basis(Vector3.UP, -0.6), Vector3(-6.9, -0.25, 9.05)), 0.06)
	_solide(Vector3(5.2, 5.2, 1.0), c, Vector3(0, -0.6, 0))

func _portique() -> void:      # derrière la plateforme : deux montants et une traverse à treuil
	for x: float in [-1.0, 1.0]:
		_box("nervure", Vector3(0.75, 12.6, 0.95), Vector3(x * 1.75, 1.9, -5.35), Vector3.ZERO, 0.1)
		_box("jaune", Vector3(0.79, 0.5, 0.99), Vector3(x * 1.75, 7.2, -5.35), Vector3.ZERO, 0.04)
		_box("acier", Vector3(0.16, 12.0, 0.18), Vector3(x * 1.75, 1.6, -4.82), Vector3.ZERO, 0.03)
		_solide(Vector3(0.8, 8.4, 1.0), Vector3(x * 1.75, 4.2, -5.35))
	_box("clair", Vector3(4.9, 0.9, 1.5), Vector3(0, 8.45, -5.35), Vector3.ZERO, 0.14)
	_box("danger", Vector3(4.6, 0.34, 0.06), Vector3(0, 8.45, -4.58), Vector3.ZERO, 0.01)
	_cyl("fonce", Vector3(-0.9, 7.7, -5.3), Vector3(0.9, 7.7, -5.3), 0.32, 20)
	for x: float in [-0.5, 0.5]: _cyl("cable", Vector3(x, 0.4, -4.9), Vector3(x, 7.7, -5.0), 0.035, 6)
	_box("titane", Vector3(2.7, 0.5, 0.7), Vector3(0, 5.4, -5.35), Vector3.ZERO, 0.08)
	_feu(Vector3(1.9, 8.95, -5.35), 0.14)
	_feu(Vector3(-1.9, 8.95, -5.35), 0.14)

func _bras() -> void:         # bras de maintenance posé sur l anneau, à gauche
	var a := -2.15
	var p := Vector3(sin(a) * 7.0, 5.1, cos(a) * 7.0)
	_revol("titane", [Vector2(1.05, 0), Vector2(1.05, 0.35), Vector2(0.8, 0.55), Vector2(0.75, 1.1), Vector2(0, 1.1)], 28, _tr(p))
	_revol("jaune", [Vector2(1.0, 0.36), Vector2(1.08, 0.4), Vector2(1.0, 0.46)], 28, _tr(p))
	var d := Vector3(-sin(a), 0, -cos(a))
	var lat := d.cross(Vector3.UP)
	var e := p + Vector3.UP * 1.5
	var c := e + d * 0.4 + Vector3.UP * 3.0
	var q := c + d * 3.4 + Vector3.UP * 0.5
	var m := q + d * 0.5 - Vector3.UP * 1.3
	for s: float in [-1.0, 1.0]: _xbox("clair", Vector3(0.22, 1.1, 0.8), Transform3D(Basis(lat, Vector3.UP, d), p + Vector3.UP * 1.45 + lat * s * 0.45), 0.08)
	for l: Array in [[e, c, 0.62, "clair"], [c, q, 0.48, "clair"]]:
		var v: Vector3 = l[1] - l[0]
		_xbox(l[3], Vector3(0.5, l[2], v.length() + 0.3), Transform3D(Basis.looking_at(-v.normalized(), Vector3.UP if absf(v.normalized().y) < 0.95 else d), (l[0] + l[1]) / 2), 0.1)
	for j: Array in [[e, 0.52], [c, 0.46], [q, 0.34]]:
		_cyl("fonce", j[0] - lat * 0.42, j[0] + lat * 0.42, j[1], 24)
		_cyl("jaune", j[0] - lat * 0.46, j[0] + lat * 0.46, j[1] * 0.55, 20)
	_verin(p + Vector3.UP * 1.0 + d * 0.75, e.lerp(c, 0.62) + d * 0.3, 0.13)
	_cable(e - d * 0.4, c.lerp(q, 0.4) + Vector3.UP * 0.35, -0.5, 0.05)
	_cyl("titane", q, m, 0.15, 14)
	_cyl("fonce", m + Vector3.UP * 0.1, m - Vector3.UP * 0.3, 0.36, 20)
	for i in 3:
		var r := Vector3(sin(i * TAU / 3), 0, cos(i * TAU / 3))
		_tube("titane", [m - Vector3.UP * 0.25 + r * 0.28, m - Vector3.UP * 0.55 + r * 0.62, m - Vector3.UP * 1.05 + r * 0.3], 0.075, 8)

func _autour() -> void:
	for x: float in [-1.0, 1.0]:
		# murs de soutènement de part et d autre
		for i in 2:
			var h := 2.7 - i * 0.55
			var p := Vector3(x * (11.4 + i * 2.7), h / 2 - 0.6, -1.4 - i * 0.7)
			_box("beton", Vector3(2.6, h + 1.2, 2.4), p, Vector3(0, x * 0.16, 0), 0.16)
			_solide(Vector3(2.6 + i * 1.0, h + 1.2, 2.4), p - Vector3(x * i * 0.5, 0, 0), Vector3(0, x * 0.16, 0))
			_box("titane", Vector3(0.5, h + 1.4, 2.6), p + Vector3(x * 1.35, 0, -x * 0.0), Vector3(0, x * 0.16, 0), 0.08)
		_solaire(Vector3(x * 12.9, 0, 4.6), 3.0, 2.2, Vector3(0.55, 0, 0), 1.2)
		_coude("acier", [Vector3(x * 9.4, 1.2, 4.0), Vector3(x * 11.4, 1.2, 4.0), Vector3(x * 11.4, 0.2, 4.0), Vector3(x * 13.2, 0.2, 4.4)], 0.09)
		_box("titane", Vector3(1.5, 1.3, 1.0), Vector3(x * 11.8, 0.5, 2.4), Vector3(0, x * 0.3, 0), 0.1)
		_solide(Vector3(1.5, 1.3, 1.0), Vector3(x * 11.8, 0.5, 2.4), Vector3(0, x * 0.3, 0))
		# massif entre l anneau et le mur : pas de recoin où rester coincé
		_box("beton", Vector3(2.4, 2.6, 2.0), Vector3(x * 9.4, 0.5, -1.35), Vector3.ZERO, 0.16)
		_solide(Vector3(2.4, 2.6, 2.0), Vector3(x * 9.4, 0.5, -1.35))
	_coude("acier", [Vector3(-3.2, 1.6, -8.6), Vector3(-3.2, 1.6, -10.8), Vector3(-3.2, 0.2, -10.8), Vector3(-9.0, 0.2, -12.4)], 0.2)
	_coude("jaune", [Vector3(-2.5, 1.6, -8.6), Vector3(-2.5, 1.6, -11.3), Vector3(-2.5, 0.2, -11.3), Vector3(-9.0, 0.2, -13.0)], 0.14)

func _plateau() -> void:
	var R := 3.6
	_revol("grille", [Vector2(R, -0.12), Vector2(R, 0.0), Vector2(0, 0.0)], 8, _tr(Vector3.ZERO, Vector3(0, PI / 8, 0)), 0.0, TAU, true)
	_revol("titane", [Vector2(R - 0.5, -0.7), Vector2(R + 0.12, -0.35), Vector2(R + 0.12, 0.02), Vector2(R - 0.05, 0.05)], 8, _tr(Vector3.ZERO, Vector3(0, PI / 8, 0)), 0.0, TAU, true)
	_revol("fonce", [Vector2(0, -0.75), Vector2(R - 0.5, -0.7)], 8, _tr(Vector3.ZERO, Vector3(0, PI / 8, 0)), 0.0, TAU, true)
	var c := func(i: int, r: float) -> Vector3: return Vector3(sin(PI / 8 + i * PI / 4) * r, 0.02, cos(PI / 8 + i * PI / 4) * r)
	for i in 7:
		_garde([c.call(i, R - 0.05), c.call(i + 1, R - 0.05)], 1.05)
		var m: Vector3 = ((c.call(i, R - 0.3) as Vector3) + c.call(i + 1, R - 0.3)) / 2
		_xbox("danger", Vector3(2.5, 0.03, 0.4), Transform3D(Basis(Vector3.UP, (i + 1) * PI / 4), m), 0.005)
	# passerelle vers la sortie
	_box("grille", Vector3(2.6, 0.12, 1.7), Vector3(0, -0.06, 4.1), Vector3.ZERO, 0.02)
	for x: float in [-1.0, 1.0]: _garde([Vector3(x * 1.36, 0.02, 3.35), Vector3(x * 1.36, 0.02, 4.8)], 1.05)
	for i in 4:
		var a := PI / 4 + i * PI / 2
		_cyl("acier", Vector3(sin(a) * 2.0, -FOND, cos(a) * 2.0), Vector3(sin(a) * 2.0, -0.6, cos(a) * 2.0), 0.2, 16)
	var mi := MeshInstance3D.new()
	mi.mesh = _mesh()
	mi.layers |= BuildingSkin.LAYER
	plateforme = AnimatableBody3D.new()
	plateforme.sync_to_physics = false
	plateforme.collision_layer = 1
	plateforme.add_child(mi)
	var solides := [[Vector3(6.6, 0.7, 6.6), Vector3(0, -0.35, 0), 0.0], [Vector3(2.6, 0.7, 1.7), Vector3(0, -0.35, 4.1), 0.0]]
	for i in 7: solides.append([Vector3(2.8, 1.1, 0.12), ((c.call(i, R - 0.05) as Vector3) + c.call(i + 1, R - 0.05)) / 2 + Vector3(0, 0.55, 0), (i + 1) * PI / 4])
	for x: float in [-1.36, 1.36]: solides.append([Vector3(0.12, 1.1, 1.5), Vector3(x, 0.55, 4.1), 0.0])
	for e: Array in solides:
		var cs := CollisionShape3D.new()
		var b := BoxShape3D.new()
		b.size = e[0]
		cs.shape = b
		cs.position = e[1]
		cs.rotation.y = e[2]
		plateforme.add_child(cs)
	add_child(plateforme)
	monte(1.0)

# petit jet de gaz : bouffées fines qui montent et se dissipent
