class_name BatPlateforme
extends BaseLunaire
# Plateforme de forage posée sur le lac gelé : pilotis chauffants qui font fondre la glace, derrick dont le train de tiges tourne,
# grue, transformateur, cabine et conduites chaudes. On y monte par une rampe ; des passerelles la relient à l usine (BatRaffinerie).
# Origine au centre, au niveau de la glace. Côtés en degrés : 0 = +Z, 90 = +X, 180 = -Z, -90 = -X.

const DK := 4.6                     # dessus du pont
const H := 7.2                      # demi-largeur
const RL := 9.0                     # longueur de la rampe

var rampe := 0
var ponts := []
var _grue: Node3D
var _tige: Node3D
var _palan: Node3D
static var _pieces := {}

func _init(r := 0, p := []) -> void:
	rampe = r
	ponts = p
	variante = str(r, p)

func _mat(k: String) -> Material: return _mat_lac(self, k) if k in ["gaine", "braise", "eau", "pont", "cuivre"] else super(k)

static func _mat_lac(b: BaseLunaire, k: String) -> Material:
	match k:
		"gaine": return BuildingSkin.worn(Color("8d8f92"), 0.7, 0.36, 0.12, 0.3)
		"braise": return _lampe(k, Color("ff7a2a"), 2.6)
		"cuivre": return BuildingSkin.worn(Color("a8673a"), 0.8, 0.38, 0.2, 0.4)
		"pont": return _panneau("5d6166", Vector2(1.8, 1.8), 0.5, 0.45, 0.0, 0, "0b0b0c", 0.7, 0.2)
	if _mats.has("eau"): return _mats["eau"]
	var m := StandardMaterial3D.new()
	m.albedo_color = Color("0d2c3a")
	m.roughness = 0.06
	m.metallic_specular = 0.9
	_mats["eau"] = m
	return m

func _ready() -> void:
	portee = 120.0
	_tablier()
	_pilotis()
	_derrick()
	_equipement()
	_rampe(deg_to_rad(rampe))
	_finish()
	_mobiles()

func _bs(t: Transform3D, s: Vector3, p: Vector3) -> void:
	var q := t * _tr(p)
	_solide(s, q.origin, q.basis.get_euler())

# conduite isolée à manchons rougeoyants
static func conduite(b: BaseLunaire, pts: Array, r: float) -> void:
	b._coude("gaine", pts, r)
	for i in pts.size() - 1:
		var a: Vector3 = pts[i]
		var d: Vector3 = (pts[i + 1] as Vector3) - a
		var n := d.normalized()
		var l := d.length()
		for j in maxi(1, int(l / 5.5)) if l > 2.6 else 0:
			var p := a + n * (l * (j + 0.5) / maxi(1, int(l / 5.5)))
			b._cyl("braise", p - n * 0.42, p + n * 0.42, r * 1.08, 18)
			for s: float in [-0.5, 0.5]: b._cyl("titane", p + n * (s - 0.07), p + n * (s + 0.07), r * 1.28, 18)

func _tablier() -> void:
	var n := [[H, H, DK - 0.5], [H, H, DK]]
	_tronc("pont", Vector3.ZERO, n, 1.5)
	_solide_tronc(Vector3.ZERO, n)
	_tronc("titane", Vector3.ZERO, [[H + 0.12, H + 0.12, DK - 0.42], [H + 0.12, H + 0.12, DK - 0.12]], 1.55)
	_box("fonce", Vector3(H * 2 - 0.4, 0.1, H * 2 - 3.0), Vector3(0, DK - 0.52, 0), Vector3.ZERO, 0.01)
	_box("fonce", Vector3(H * 2 - 3.0, 0.1, H * 2 - 0.4), Vector3(0, DK - 0.53, 0), Vector3.ZERO, 0.01)
	for i in 4:
		var u := Transform3D(Basis(Vector3.UP, i * PI / 2), Vector3.ZERO)
		# poutre treillis sous chaque bord
		_poutre("titane", u * Vector3(-6.4, 3.62, 6.4), u * Vector3(6.4, 3.62, 6.4), 0.2, 0.2, 0.24, 0.03)
		for k in 8:
			var x := -5.6 + k * 1.4
			_cyl("titane", u * Vector3(x, 3.62 if k % 2 else 4.1, 6.4), u * Vector3(x + 1.4, 4.1 if k % 2 else 3.62, 6.4), 0.07, 8)
		_poutre("fonce", u * Vector3(-6.4, 3.85, 2.2), u * Vector3(6.4, 3.85, 2.2), 0.45, 0.45, 0.2, 0.03)
		# garde-corps, ouvert devant la rampe et les passerelles
		var ang := wrapi(i * 90, -90, 270)
		var g := 0.0
		if ang == rampe: g = 2.0
		elif ang in ponts or (ang == 180 and -180 in ponts): g = 1.5
		var bords := [[-5.7, 5.7]] if g == 0.0 else [[-5.7, -g], [g, 5.7]]
		for e: Array in bords:
			_garde([u * Vector3(e[0], DK, H - 0.1), u * Vector3(e[1], DK, H - 0.1)], 1.1)
			_bs(u, Vector3((e[1] as float) - (e[0] as float), 1.1, 0.1), Vector3(((e[0] as float) + (e[1] as float)) / 2, DK + 0.55, H - 0.1))
		_garde([u * Vector3(5.7, DK, H - 0.1), u * Vector3(H - 0.1, DK, 5.7)], 1.1)
		_bs(u * Transform3D(Basis(Vector3.UP, PI / 4), Vector3(6.4, DK + 0.55, 6.4)), Vector3(2.0, 1.1, 0.1), Vector3.ZERO)
		if g > 0.0: _xbox("danger", Vector3(g * 2, 0.03, 0.4), u * _tr(Vector3(0, DK + 0.01, H - 0.45)), 0.005)
		_xbox("grille", Vector3(2.4, 0.03, 3.4), u * _tr(Vector3(0, DK + 0.008, 4.6)), 0.005)
		_xbox("orange", Vector3(1.4, 0.09, 0.05), u * _tr(Vector3(4.2, DK - 0.27, H + 0.13)), 0.01)

func _pilotis() -> void:
	for x: float in [-5.3, 5.3]:
		for z: float in [-5.3, 5.3]:
			var t := _tr(Vector3(x, 0, z))
			_revol("beton", [Vector2(1.05, -2.0), Vector2(1.05, 2.7), Vector2(1.55, 3.4), Vector2(1.55, 4.15), Vector2(0, 4.15)], 32, t)
			_revol("titane", [Vector2(1.06, 0.7), Vector2(1.34, 0.76), Vector2(1.34, 1.05), Vector2(1.2, 1.1), Vector2(1.2, 1.5), Vector2(1.34, 1.55), Vector2(1.34, 1.84), Vector2(1.06, 1.9)], 32, t)
			_revol("braise", [Vector2(1.22, 1.12), Vector2(1.27, 1.2), Vector2(1.27, 1.4), Vector2(1.22, 1.48)], 32, t)
			for i in 8: _box("fonce", Vector3(0.16, 1.2, 0.2), Vector3(x + sin(i * TAU / 8) * 1.3, 1.3, z + cos(i * TAU / 8) * 1.3), Vector3(0, i * TAU / 8, 0), 0.03)
			_revol("fonce", [Vector2(1.06, 0.42), Vector2(1.5, 0.3), Vector2(1.65, -0.1)], 32, t)
			_revol("eau", [Vector2(2.35, 0.025), Vector2(0, 0.025)], 40, t)      # glace fondue
			_cylindre(Vector3(x, -1.0, z), 1.3, 5.0)
	for p: Vector3 in [Vector3(-5.3, 0.1, 7.0), Vector3(5.3, 0.1, -7.0), Vector3(1.0, 0.1, 0.6)]: _vapeur(p, 1.1)

func _derrick() -> void:
	# puits dans la glace
	_revol("eau", [Vector2(2.0, 0.03), Vector2(0, 0.03)], 40)
	_revol("acier", [Vector2(0.62, -1.0), Vector2(0.62, DK - 0.5)], 28)
	for y: float in [0.5, 2.0, 3.4]: _revol("fonce", [Vector2(0.62, y - 0.16), Vector2(0.86, y - 0.12), Vector2(0.86, y + 0.12), Vector2(0.62, y + 0.16)], 28)
	_revol("braise", [Vector2(0.63, 1.1), Vector2(0.68, 1.16), Vector2(0.68, 1.4), Vector2(0.63, 1.46)], 28)
	_cylindre(Vector3(0, -1, 0), 0.8, DK)
	# socle et pieds
	_tronc("clair", Vector3.ZERO, [[2.3, 2.3, DK], [2.25, 2.25, DK + 0.25], [1.95, 1.95, DK + 0.5]], 0.5)
	_solide_tronc(Vector3.ZERO, [[2.3, 2.3, DK], [2.25, 2.25, DK + 0.25], [1.95, 1.95, DK + 0.5]])
	_solide(Vector3(2.6, 12.0, 2.6), Vector3(0, DK + 6.5, 0))
	var niv := [[1.75, DK + 0.5], [1.2, DK + 5.4], [1.0, DK + 6.8], [0.9, DK + 10.2], [0.82, DK + 13.4]]
	for i in 4:
		var u := Basis(Vector3.UP, i * PI / 2)
		_box("fonce", Vector3(0.7, 0.3, 0.7), u * Vector3(1.75, DK + 0.55, 1.75), Vector3.ZERO, 0.05)
		for k in 4:
			var r0: float = niv[k][0]
			var y0: float = niv[k][1]
			var r1: float = niv[k + 1][0]
			var y1: float = niv[k + 1][1]
			_poutre("titane", u * Vector3(r0, y0, r0), u * Vector3(r1, y1, r1), 0.26, 0.24, 0.26, 0.03)
			if k == 1: continue
			var m := 3
			for j in m:
				var a := lerpf(r0, r1, float(j) / m)
				var b := lerpf(r0, r1, float(j + 1) / m)
				var ya := lerpf(y0, y1, float(j) / m)
				var yb := lerpf(y0, y1, float(j + 1) / m)
				_cyl("titane", u * Vector3(-a, ya, a), u * Vector3(b, yb, b), 0.055, 8)
				_cyl("titane", u * Vector3(a, ya, a), u * Vector3(-b, yb, b), 0.055, 8)
				_cyl("titane", u * Vector3(-b, yb, b), u * Vector3(b, yb, b), 0.07, 8)
		_xbox("orange", Vector3(1.0, 0.08, 0.05), Transform3D(u, u * Vector3(0, DK + 6.45, 1.38)), 0.01)
		_aeration(u * Vector3(0, DK + 5.9, 1.36), 1.4, 0.7, u * Vector3.BACK)
	_tronc("clair", Vector3.ZERO, [[1.2, 1.2, DK + 5.2], [1.36, 1.36, DK + 5.4], [1.36, 1.36, DK + 6.7], [1.1, 1.1, DK + 6.95]], 0.3)
	_tronc("clair", Vector3.ZERO, [[0.95, 0.95, DK + 13.2], [1.15, 1.15, DK + 13.4], [1.15, 1.15, DK + 14.3], [0.8, 0.8, DK + 14.7]], 0.3)
	_cyl("titane", Vector3(-1.4, DK + 14.0, 0), Vector3(1.4, DK + 14.0, 0), 0.45, 20)
	_antenne(Vector3(0.4, DK + 14.7, 0.3), 2.8)
	_echelle(Vector3(0, DK + 0.5, -1.72), 4.8, Vector3.FORWARD)
	# ombilical
	_souple([Vector3(-1.3, DK + 6.2, 0.4), Vector3(-2.3, DK + 6.6, 0.6), Vector3(-2.8, DK + 5.4, 0.9), Vector3(-2.75, DK + 3.2, 1.6), Vector3(-3.0, DK + 1.6, 2.7), Vector3(-3.9, DK + 1.3, 3.8)], 0.13, 10)
	_souple([Vector3(-1.3, DK + 5.9, 0.0), Vector3(-2.5, DK + 6.0, 0.1), Vector3(-3.0, DK + 4.8, 0.6), Vector3(-3.0, DK + 2.8, 1.6), Vector3(-3.3, DK + 1.4, 2.8), Vector3(-4.0, DK + 1.0, 3.9)], 0.1, 10)

func _souple(pts: Array, r: float, seg: int) -> void:      # flexible bien arrondi
	var l := []
	for i in pts.size() - 1:
		var a: Vector3 = pts[maxi(i - 1, 0)]
		var b: Vector3 = pts[i]
		var c: Vector3 = pts[i + 1]
		var d: Vector3 = pts[mini(i + 2, pts.size() - 1)]
		for j in 6: l.append(b.cubic_interpolate(c, a, d, j / 6.0))
	l.append(pts[-1])
	_tube("cable", l, r, seg)

func _equipement() -> void:
	# cabine de commande
	var c := Vector3(-5.2, DK, 5.0)
	var n := [[1.5, 1.6, 0.0], [1.5, 1.6, 1.7], [1.25, 1.35, 2.5]]
	_tronc("clair", c, n, 0.4)
	_solide_tronc(c, n)
	_box("vitre", Vector3(0.08, 0.7, 2.0), c + Vector3(1.5, 1.2, 0), Vector3.ZERO, 0.02)
	_box("vitre", Vector3(1.8, 0.7, 0.08), c + Vector3(0, 1.2, -1.6), Vector3.ZERO, 0.02)
	_box("orange", Vector3(0.06, 0.07, 1.6), c + Vector3(1.52, 1.68, 0), Vector3.ZERO, 0.01)
	_aeration(c + Vector3(0, 0.45, -1.62), 1.4, 0.5, Vector3.FORWARD)
	_revol("titane", [Vector2(0.4, 2.4), Vector2(0.4, 2.9), Vector2(0.55, 2.95), Vector2(0.5, 3.1), Vector2(0, 3.15)], 18, _tr(c + Vector3(0.3, 0, 0.4)))
	_cyl("titane", c + Vector3(-0.6, 2.4, -0.4), c + Vector3(-0.6, 4.1, -0.4), 0.16, 14)
	_vapeur(c + Vector3(-0.6, 4.1, -0.4), 0.7)
	# transformateur haute tension
	c = Vector3(5.1, DK, -5.1)
	_box("fonce", Vector3(3.0, 0.24, 2.6), c + Vector3(0, 0.12, 0), Vector3.ZERO, 0.04)
	_box("titane", Vector3(2.5, 1.7, 1.7), c + Vector3(0, 1.05, 0), Vector3.ZERO, 0.12)
	_box("clair", Vector3(2.7, 0.2, 1.9), c + Vector3(0, 1.95, 0), Vector3.ZERO, 0.06)
	for i in 11:
		for s: float in [-1.0, 1.0]: _box("fonce", Vector3(0.08, 1.35, 0.34), c + Vector3(-1.1 + i * 0.22, 1.0, s * 1.0), Vector3.ZERO, 0.02)
	for i in 3:
		var q := c + Vector3(-0.8 + i * 0.8, 2.05, 0)
		for k in 5: _revol("cable", [Vector2(0.09, k * 0.2), Vector2(0.2, k * 0.2 + 0.04), Vector2(0.09, k * 0.2 + 0.14)], 16, _tr(q))
		_cyl("cuivre", q + Vector3.UP * 0.95, q + Vector3.UP * 1.35, 0.05, 10)
		_boule("acier", q + Vector3.UP * 1.38, 0.1, 10)
		_cable(q + Vector3.UP * 1.35, Vector3(1.1, DK + 5.6, -1.1), 0.5, 0.03)
	_solide(Vector3(2.9, 2.2, 2.5), c + Vector3(0, 1.1, 0))
	# conduites qui descendent dans la glace
	for x: float in [4.1, 5.5]:
		conduite(self, [Vector3(x, DK, 4.0), Vector3(x, DK + 1.7, 4.0), Vector3(x, DK + 1.7, 8.3), Vector3(x, -0.6, 8.3)], 0.38)
		_revol("fonce", [Vector2(0.38, 0.4), Vector2(0.62, 0.34), Vector2(0.7, 0.0)], 20, _tr(Vector3(x, 0, 8.3)))
		_revol("fonce", [Vector2(0.38, 0.3), Vector2(0.6, 0.25), Vector2(0.6, 0.0)], 20, _tr(Vector3(x, DK, 4.0)))
		_cylindre(Vector3(x, -0.5, 8.3), 0.45, DK + 2.4)
	_solide(Vector3(2.3, 2.1, 4.6), Vector3(4.8, DK + 1.05, 5.9))
	_revol("eau", [Vector2(1.7, 0.028), Vector2(0, 0.028)], 32, _tr(Vector3(4.8, 0, 8.3)))
	# socle de la grue
	c = Vector3(-5.1, DK, -5.1)
	_tronc("titane", c, [[1.5, 1.5, 0.0], [1.4, 1.4, 0.5], [1.0, 1.0, 1.1]], 0.5)
	_solide(Vector3(2.8, 3.4, 2.8), c + Vector3(0, 1.7, 0))
	# projecteurs
	for p: Vector3 in [Vector3(6.6, DK, -2.6), Vector3(-6.6, DK, 2.6)]:
		_cyl("fonce", p, p + Vector3.UP * 4.0, 0.07, 10)
		_box("fonce", Vector3(0.5, 0.3, 0.9), p + Vector3(0, 4.05, 0), Vector3.ZERO, 0.05)
		_box("phare", Vector3(0.4, 0.05, 0.75), p + Vector3(0, 3.89, 0), Vector3.ZERO, 0.01)
	_lumiere(Vector3(0, DK + 3.6, 3.6), Color("ffd7a0"), 11.0, 1.3)
	_lumiere(Vector3(0, 1.6, 0), Color("ff8a3c"), 10.0, 1.6)

func _rampe(a: float) -> void:
	var t := Transform3D(Basis(Vector3.UP, a), Vector3.ZERO)
	var x0 := H - 0.05
	var x1 := H + RL
	var y := func(x: float) -> float: return DK * (1.0 - (x - x0) / (x1 - x0))
	var dalle := [Vector2(x0, DK - 0.3), Vector2(x0, DK), Vector2(x1, 0.02), Vector2(x1, -0.3)]
	_ext("pont", dalle, t * _long_x(0), 4.0, 0.02)
	_solide_ext(dalle, t * _long_x(0), 4.0)
	var pied := [Vector2(x0 + 5.6, -0.6), Vector2(x0 + 5.6, y.call(x0 + 5.6) - 0.1), Vector2(x1 - 0.2, -0.05), Vector2(x1 - 0.2, -0.6)]
	_ext("beton", pied, t * _long_x(0), 3.5, 0.06)
	_solide_ext(pied, t * _long_x(0), 3.5)
	for s: float in [-1.0, 1.0]:
		var e := [Vector2(x0, DK - 0.45), Vector2(x0, DK + 0.12), Vector2(x1, 0.14), Vector2(x1, -0.4)]
		_ext("titane", e, t * _long_x(s * 2.05), 0.16, 0.03)
		_garde([t * Vector3(s * 2.05, DK + 0.1, x0), t * Vector3(s * 2.05, y.call(x1 - 0.6) + 0.1, x1 - 0.6)], 1.05)
		var l := Vector2(RL, DK).length()
		var m := t * Transform3D(Basis(Vector3.RIGHT, atan2(DK, RL)), Vector3(s * 2.05, DK / 2 + 0.55, (x0 + x1) / 2))
		_solide(Vector3(0.1, 1.1, l), m.origin, m.basis.get_euler())
		_poutre("fonce", t * Vector3(s * 1.7, -0.5, x0 + 3.0), t * Vector3(s * 1.7, y.call(x0 + 3.0) - 0.2, x0 + 3.0), 0.3, 0.3, 0.3, 0.04)
		_bs(t, Vector3(0.3, 3.4, 0.3), Vector3(s * 1.7, 1.2, x0 + 3.0))
	for i in 22:      # nervures antidérapantes
		var x := x0 + 0.3 + i * 0.4
		_xbox("fonce" if i % 7 else "danger", Vector3(3.8, 0.05, 0.08 if i % 7 else 0.3), t * _tr(Vector3(0, y.call(x) + 0.01, x), Vector3(atan2(DK, RL), 0, 0)), 0.008)

func _garder(k: String) -> MeshInstance3D:      # pièce mobile, commune à toutes les plateformes
	if not _pieces.has(k): _pieces[k] = _mesh()
	_st = {}
	var mi := MeshInstance3D.new()
	mi.mesh = _pieces[k]
	mi.layers |= BuildingSkin.LAYER
	add_child(mi)
	return mi

func _mobiles() -> void:
	# grue : tourelle, cabine, flèche en treillis, câble et crochet (origine sur l axe)
	if not _pieces.has("grue"):
		_revol("jaune", [Vector2(1.0, 0), Vector2(1.05, 0.1), Vector2(1.05, 0.5), Vector2(0.8, 0.65), Vector2(0, 0.65)], 28)
		_ext("jaune", [Vector2(-1.5, 0.6), Vector2(0.9, 0.6), Vector2(1.0, 1.4), Vector2(0.4, 2.5), Vector2(-0.6, 2.5), Vector2(-1.5, 1.8)], _long_x(0), 1.5, 0.12)
		_box("fonce", Vector3(1.7, 0.9, 0.7), Vector3(0, 1.15, -1.5), Vector3.ZERO, 0.08)
		_box("vitre", Vector3(1.2, 0.7, 0.08), Vector3(0, 1.75, 0.82), Vector3(-0.45, 0, 0), 0.02)
		var a := Vector3(0, 1.3, 0.8)
		var b := Vector3(0, 6.4, 6.4)
		var n := (b - a).normalized()
		var h := Vector3.RIGHT.cross(n).normalized()
		for i in 4:
			var o := Vector3(0.38 if i % 2 else -0.38, 0, 0) + h * (0.36 if i < 2 else -0.36)
			_cyl("jaune", a + o, b + o * 0.4, 0.075, 10)
		for j in 9:
			for s: float in [-1.0, 1.0]:
				var u := j / 9.0
				var w := (j + 1) / 9.0
				var x := Vector3(0.38 * s, 0, 0)
				var g := h * 0.36 * (1.0 if j % 2 else -1.0)
				_cyl("jaune", a.lerp(b, u) + (x + g) * lerpf(1, 0.4, u), a.lerp(b, w) + (x - g) * lerpf(1, 0.4, w), 0.04, 6)
		_verin(Vector3(0, 0.9, 0.8), a.lerp(b, 0.4), 0.16)
		_cyl("titane", b - Vector3.RIGHT * 0.3, b + Vector3.RIGHT * 0.3, 0.3, 18)
		for s: float in [-0.12, 0.12]:
			_cyl("cable", b + Vector3(s, 0, 0.25), b + Vector3(s, -3.4, 0.25), 0.025, 6)
			_cyl("cable", b + Vector3(s, 0.25, 0), Vector3(s, 2.5, -0.4), 0.025, 6)
		_box("jaune", Vector3(0.4, 0.55, 0.32), b + Vector3(0, -3.6, 0.25), Vector3.ZERO, 0.07)
		_tube("fonce", [b + Vector3(0, -3.9, 0.25), b + Vector3(0, -4.2, 0.25), b + Vector3(0, -4.4, 0.4), b + Vector3(0, -4.32, 0.58)], 0.06, 8)
	_grue = _garder("grue")
	_grue.position = Vector3(-5.1, DK + 1.1, -5.1)
	# train de tiges et table de rotation
	if not _pieces.has("tige"):
		_cyl("acier", Vector3(0, 0, 0), Vector3(0, 12.6, 0), 0.17, 14)
		for i in 5: _cyl("titane", Vector3(0, 0.9 + i * 2.6, 0), Vector3(0, 1.3 + i * 2.6, 0), 0.25, 14)
		_revol("fonce", [Vector2(1.1, 0), Vector2(1.1, 0.25), Vector2(0.5, 0.4), Vector2(0.45, 0.9), Vector2(0, 0.9)], 24)
		for i in 4: _box("jaune", Vector3(0.4, 0.2, 0.4), Basis(Vector3.UP, i * PI / 2) * Vector3(0, 0.36, 0.78), Vector3(0, i * PI / 2, 0), 0.05)
	_tige = _garder("tige")
	_tige.position = Vector3(0, DK + 0.5, 0)
	if not _pieces.has("palan"):
		_box("jaune", Vector3(0.9, 0.9, 0.7), Vector3.ZERO, Vector3.ZERO, 0.1)
		_box("fonce", Vector3(0.5, 0.5, 0.8), Vector3(0, -0.5, 0), Vector3.ZERO, 0.06)
	_palan = _garder("palan")

func _process(dt: float) -> void:
	super(dt)
	var k := _t + position.x
	_tige.rotation.y = k * 2.4
	_palan.position.y = DK + 10.4 + sin(k * 0.35) * 1.9
	_grue.rotation.y = -PI * 0.75 + sin(k * 0.17) * 0.6
