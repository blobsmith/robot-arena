class_name BaseSalle
extends StationSalles
# Ce que les robots rouges ont construit dans la roche : un morceau par endroit (lieu).
#   aire : la dalle d atterrissage et le dépôt      g1, g2, g3 : les galeries
#   mine : les deux ponts, la grande foreuse au-dessus du gouffre de minerai en fusion
#   carrefour : la croisée gardée par le Bastion     arene : la salle du boss et sa grande porte
# Tout est en coordonnées de la base (BaseEnnemie).

const PONTS := [-8.0, 24.0]             # x des ponts de la mine
const GOUFFRE := [-121.0, -137.0]       # bords sud et nord
const RELAIS := [Vector3(-17, 0, -114), Vector3(32, 0, -142), Vector3(-15, 0, -139)]
const BARRIERE := Vector3(20.5, -0.5, -167)
const COULEE := -24.0                   # hauteur du minerai en fusion

var portes := {}                        # nom -> SlideDoor
var rouges: Array[OmniLight3D] = []     # gyrophares de l alerte
var blanches: Array[OmniLight3D] = []
var foreuse: Node3D
var _alerte := false

func _init(l: String) -> void:
	super(l)
	variante = "base_" + l

func _ready() -> void:
	portee = 95.0
	collision_layer = 1
	_corps()
	if not _st.is_empty(): _finish()
	_apres()

func _fait_mat(k: String) -> Material:
	match k:
		"roux": return _tole("5b3b2c", Vector2(2.6, 1.8), 0.45, 0.62, 0.0, 0.9)
		"poutre": return _tole("3f4146", Vector2(2.8, 1.4), 0.65, 0.5, 0.0, 0.9)
		"plancher": return _panneau("4c4f54", Vector2(1.4, 1.4), 0.65, 0.5, 0.0, 0, "131416", 0.7, 0.7)
		"lampe": return _lampe("ba_lampe", Color("ffdcae"), 5.0)
		"rouge_l": return _lampe("ba_rouge", Color("ff2c14"), 3.0)
		"braise": return _lampe("ba_braise", Color("ff6a1c"), 3.2)
	return super(k)

func _corps() -> void:
	match lieu:
		"aire": _aire()
		"g1": _galerie(BaseEnnemie.G1, 5.2, 3.0, -1.0)
		"g2": _galerie(BaseEnnemie.G2, 5.2, 5.0, 1.0)
		"g3": _galerie(BaseEnnemie.G3, 4.9, 9.0, 1.0)
		"mine": _mine()
		"carrefour": _carrefour()
		"arene": _arene()
		"foreuse": _tige()
		"train": _train()
		"battant": _battant()

func _apres() -> void: pass

# ------------------------------------------------------------ lampes
func _blanche(p: Vector3, r: float, e: float, c := Color("ffd9ac")) -> void:
	var o := _omni(p, c, r * 1.15, e * 2.6)
	o.omni_attenuation = 0.85
	blanches.append(o)

func alerte(oui: bool) -> void:      # la base va sauter : tout passe au rouge
	_alerte = oui
	for l in blanches:
		if not l.has_meta("e"): l.set_meta("e", [l.light_energy, l.light_color])
		l.light_color = Color("ff3a1c") if oui else l.get_meta("e")[1]

func _process(dt: float) -> void:
	super(dt)
	if foreuse: foreuse.rotation.y += dt * 0.35
	if _alerte:
		for i in blanches.size(): blanches[i].light_energy = blanches[i].get_meta("e")[0] * (0.35 + 1.1 * pow(0.5 + 0.5 * sin(_t * 5.0 + i * 0.9), 2.0))

# ------------------------------------------------------------ pièces de chantier
# un point de la galerie à d mètres de son début : [position au sol, direction]
static func pas_de(pts: Array, d: float) -> Array:
	for i in pts.size() - 1:
		var a: Vector3 = pts[i]
		var b: Vector3 = pts[i + 1]
		var l := a.distance_to(b)
		if d <= l or i == pts.size() - 2: return [a.lerp(b, clampf(d / l, 0.0, 1.0)), (b - a).normalized()]
		d -= l
	return []

static func longueur(pts: Array) -> float:
	var l := 0.0
	for i in pts.size() - 1: l += (pts[i] as Vector3).distance_to(pts[i + 1])
	return l

static func _repere(p: Vector3, d: Vector3) -> Transform3D:      # -Z vers d, à plat
	return Transform3D(Basis.looking_at(Vector3(d.x, 0, d.z).normalized(), Vector3.UP), p)

# arche d acier à pans coupés, centrée à c mètres du sol ; elle descend jusque dans le sol
func _arche(t: Transform3D, rx: float, ry: float, c: float, e := 0.5, k := "poutre", n := 12) -> void:
	var l: Array[Vector3] = []
	var a0 := -asin(clampf((c + 0.3) / ry, 0.0, 0.95))
	for i in n + 1:
		var a := lerpf(a0, PI - a0, float(i) / n)
		l.append(Vector3(cos(a) * rx, c + sin(a) * ry, 0))
	for i in n:
		var a := l[i]
		var b := l[i + 1]
		var d := (b - a).normalized()
		var z := Vector3(0, 0, 1)
		_xbox(k, Vector3(a.distance_to(b) + e * 0.5, e, e * 0.75), t * Transform3D(Basis(d, z.cross(d), z), (a + b) / 2), e * 0.12)
		if i % 2 == 0: _xbox("roux", Vector3(e * 0.9, e * 1.18, e * 1.05), t * Transform3D(Basis(d, z.cross(d), z), a), e * 0.12)
	for s: float in [-1.0, 1.0]:
		_xbox("fonce", Vector3(e * 2.2, 0.5, e * 2.2), t * _tr(Vector3(cos(a0) * rx * s, 0.1, 0)), 0.08)

func _galerie(pts: Array, r: float, d0: float, cote: float) -> void:
	var L := longueur(pts)
	var n := int((L - d0 - 3.0) / 7.5)
	var tuyaux := [[], [], []]
	for i in n + 1:
		var q := pas_de(pts, d0 + i * 7.5)
		var t := _repere(q[0], q[1])
		_arche(t, r - 0.55, r - 0.55, 2.7, 0.42)
		for j in 3:
			var a: float = [0.30, 0.44, 0.60][j]
			(tuyaux[j] as Array).append(t * Vector3(cos(a) * (r - 0.98) * cote, 2.7 + sin(a) * (r - 0.98), 0))
		if i % 2 == 0:      # lampe de chantier accrochée à l arche
			var p := Vector3(-cote * (r - 1.35) * 0.62, 2.7 + (r - 1.35) * 0.78, 0)
			_xbox("fonce", Vector3(0.62, 0.26, 0.95), t * _tr(p, Vector3(0, 0, cote * 0.67)), 0.05)
			_xbox("lampe", Vector3(0.44, 0.08, 0.76), t * _tr(p + Vector3(cote * 0.09, -0.13, 0), Vector3(0, 0, cote * 0.67)), 0.02)
			_blanche(t * (p + Vector3(cote * 0.5, -0.7, 0)), 15.0, 2.3)
		else: _xbox("rouge_l", Vector3(0.14, 0.5, 0.2), t * _tr(Vector3(-cote * (r - 0.85), 2.2, 0)), 0.02)
	for j in 3: _tube(["acier", "roux", "cable"][j], tuyaux[j], [0.17, 0.12, 0.08][j], 10)
	# voie étroite des wagonnets : traverses et rails, trop bas pour gêner
	var av := _petit
	_petit = true
	var m := int((L - 2.0) / 1.1)
	var avant: Transform3D
	for i in m:
		var q := pas_de(pts, 1.0 + i * 1.1)
		var t := _repere((q[0] as Vector3) + Vector3.UP * 0.12, q[1])
		_xbox("roux", Vector3(2.0, 0.14, 0.26), t, 0.02)
		if i > 0:
			for s: float in [-0.62, 0.62]: _poutre("acier", avant * Vector3(s, 0.12, 0), t * Vector3(s, 0.12, 0), 0.12, 0.12, 0.07, 0.01)
		avant = t
	_petit = av

# mât d éclairage : trépied et quatre projecteurs
func _mat_lampes(p: Vector3, cap: float, h := 6.5, r := 26.0, e := 5.0) -> void:
	var t := _tr(p, Vector3(0, cap, 0))
	_xbox("orange_p", Vector3(1.5, 0.7, 1.1), t.translated_local(Vector3(0, 0.45, 0)), 0.1)
	_cyl("titane", t * Vector3(0, 0.6, 0), t * Vector3(0, h, 0), 0.11, 10)
	for i in 3:
		var a := i * TAU / 3
		_cyl("poutre", t * Vector3(0, 1.4, 0), t * Vector3(sin(a) * 1.5, 0, cos(a) * 1.5), 0.07, 8)
	_xbox("fonce", Vector3(2.4, 0.18, 0.18), t.translated_local(Vector3(0, h, 0)), 0.03)
	for i in 4:
		var q := t.translated_local(Vector3(-0.9 + i * 0.6, h + 0.05, 0.12)).rotated_local(Vector3.RIGHT, 0.45)
		_xbox("fonce", Vector3(0.52, 0.5, 0.34), q, 0.05)
		_xbox("lampe", Vector3(0.42, 0.4, 0.04), q.translated_local(Vector3(0, 0, 0.18)), 0.01)
	_cylindre(p, 0.8, 1.6)
	_blanche(t * Vector3(0, h - 0.3, 1.6), r, e)

func _wagonnet(p: Vector3, cap: float, plein := true) -> void:
	var t := _tr(p, Vector3(0, cap, 0))
	_ext("roux", [Vector2(-0.75, 0.75), Vector2(0.75, 0.75), Vector2(1.15, 1.9), Vector2(-1.15, 1.9)], t, 2.6, 0.08)
	for z: float in [-1.0, 1.0]:
		_xbox("poutre", Vector3(2.45, 0.14, 0.14), t.translated_local(Vector3(0, 1.88, z * 1.3)), 0.03)
		_xbox("poutre", Vector3(1.5, 0.3, 0.22), t.translated_local(Vector3(0, 0.6, z * 0.8)), 0.04)
		for s: float in [-1.0, 1.0]: _cyl("fonce", t * Vector3(s * 0.52, 0.42, z * 0.8), t * Vector3(s * 0.72, 0.42, z * 0.8), 0.3, 14)
	for s: float in [-1.0, 1.0]: _xbox("poutre", Vector3(0.14, 0.14, 2.7), t.translated_local(Vector3(s * 1.15, 1.88, 0)), 0.03)
	if plein: _tas(p + Vector3.UP * 1.72, 1.02, 0.55)
	_solide(Vector3(2.3, 1.9, 2.7), p + Vector3.UP * 0.95, Vector3(0, cap, 0))

func _tas(p: Vector3, r: float, h: float) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = HardSurface.heap(r, h, int(absf(p.x * 31 + p.z * 17)) + 3)
	mi.material_override = HardSurface.ore_material()
	mi.position = p
	add_child(mi)
	if r > 2.0:
		var cs := CollisionShape3D.new()
		cs.shape = HardSurface.heap(r, h, int(absf(p.x * 31 + p.z * 17)) + 3, Callable(), false).create_trimesh_shape()
		cs.position = p
		add_child(cs)

# cloison d acier scellée dans la roche, avec une porte qui monte (l x h)
func _cloison(nom: String, p: Vector3, d: Vector3, l: float, h: float, large := 7.0, haut := 9.5) -> void:
	var t := _repere(p, d)
	var e := 0.8
	for s: float in [-1.0, 1.0]:
		_xbox("nervure", Vector3(large - l / 2, haut + 1.0, e), t.translated_local(Vector3(s * (large + l / 2) / 2, (haut - 1.0) / 2, 0)), 0.05)
		_xbox("rouge_p", Vector3(0.6, h + 0.5, e + 0.5), t.translated_local(Vector3(s * (l / 2 + 0.3), (h + 0.3) / 2, 0)), 0.1)
		for z: float in [-1.0, 1.0]:
			_xbox("poutre", Vector3(0.5, haut + 0.8, 0.4), t.translated_local(Vector3(s * (l / 2 + 1.6), (haut - 1.0) / 2, z * (e / 2 + 0.12))), 0.06)
			_xbox("rouge_l", Vector3(0.12, 1.4, 0.06), t.translated_local(Vector3(s * (l / 2 + 0.3), h * 0.62, z * (e / 2 + 0.27))), 0.01)
	_xbox("nervure", Vector3(l, haut - h, e), t.translated_local(Vector3(0, (haut + h) / 2, 0)), 0.05)
	_xbox("rouge_p", Vector3(l + 1.2, 0.7, e + 0.5), t.translated_local(Vector3(0, h + 0.3, 0)), 0.1)
	for z: float in [-1.0, 1.0]: _xbox("danger", Vector3(l + 0.4, 0.3, 0.05), t.translated_local(Vector3(0, h + 0.3, z * (e / 2 + 0.27))), 0.01)
	_xbox("poutre", Vector3(l + 0.6, 0.5, e + 0.4), t.translated_local(Vector3(0, -0.2, 0)), 0.05)
	var g := SlideDoor.make(self, p, Vector3(l, h, 0.36), h + 0.15, _mat("titane"), _mat("danger"), false, Vector3.UP)
	g.basis = t.basis
	g.locked = true
	portes[nom] = g

# ------------------------------------------------------------ l aire d atterrissage
func _aire() -> void:
	# la dalle, à huit pans, balisée ; un peu plus haute que la roche
	_revol("plancher", [Vector2(12.4, -0.6), Vector2(12.4, 0.16), Vector2(12.1, 0.26), Vector2(0, 0.26)], 8, _tr(Vector3(0, 0, 10), Vector3(0, PI / 8, 0)), 0.0, TAU, true)
	for i in 8:
		var a := i * TAU / 8
		var t := Transform3D(Basis(Vector3.UP, a), Vector3(0, 0.27, 10))
		_xbox("danger", Vector3(8.4, 0.02, 0.45), t.translated_local(Vector3(0, 0, 10.7)), 0.005)
		_xbox("lampe", Vector3(0.34, 0.12, 0.34), t.translated_local(Vector3(4.4, 0.02, 10.7)), 0.04)
	for s: float in [-1.0, 1.0]: _xbox("clair", Vector3(0.35, 0.02, 9.0), _tr(Vector3(s * 3.4, 0.27, 10)), 0.005)
	_xbox("clair", Vector3(6.4, 0.02, 0.35), _tr(Vector3(0, 0.27, 10)), 0.005)
	# les grandes arches qui tiennent la voûte
	for e: Array in [[-16.0, 21.5, 13.0], [-3.0, 25.6, 14.6], [11.0, 25.0, 14.2], [24.0, 18.6, 12.2]]:
		_arche(_tr(Vector3(0, 0, e[0])), e[1], e[2], 7.0, 1.1, "poutre", 16)
		for s: float in [-1.0, 1.0]:
			var p := Vector3(s * float(e[1]) * 0.55, 7.0 + float(e[2]) * 0.76, e[0])
			_xbox("fonce", Vector3(1.7, 0.6, 1.5), _tr(p, Vector3(0, 0, -s * 0.5)), 0.08)
			_xbox("lampe", Vector3(1.3, 0.1, 1.1), _tr(p + Vector3(-s * 0.14, -0.3, 0), Vector3(0, 0, -s * 0.5)), 0.02)
	for p: Vector3 in [Vector3(-11, 12, -9), Vector3(12, 12, -9), Vector3(-11, 12, 14), Vector3(12, 12, 14)]: _blanche(p, 30.0, 4.2)
	# réservoirs et conduites
	for i in 3:
		var p := Vector3(17.5, 0, -10.0 + i * 5.4)
		_revol("roux" if i == 1 else "clair", [Vector2(0, 0.5), Vector2(1.9, 0.5), Vector2(2.1, 0.8), Vector2(2.1, 5.2), Vector2(1.5, 6.2), Vector2(0, 6.5)], 28, _tr(p))
		for y: float in [1.4, 4.4]: _revol("poutre", [Vector2(2.1, y), Vector2(2.24, y + 0.06), Vector2(2.24, y + 0.3), Vector2(2.1, y + 0.36)], 28, _tr(p))
		for j in 4:
			var a := j * TAU / 4 + 0.5
			_xbox("poutre", Vector3(0.4, 1.3, 0.4), _tr(p + Vector3(cos(a) * 1.8, 0.4, sin(a) * 1.8)), 0.05)
		_coude("acier", [p + Vector3(-1.9, 1.0, 0), p + Vector3(-3.0, 1.0, 0), p + Vector3(-3.0, 0.35, 0), p + Vector3(-3.0, 0.35, 4.6)], 0.2)
		_cylindre(p, 2.15, 6.4)
	# le poste des dockers : une cabine vitrée sur pilotis
	var c := Vector3(-18.0, 0, -8.0)
	_xbox("nervure", Vector3(5.0, 3.2, 7.0), _tr(c + Vector3.UP * 5.2), 0.2)
	_xbox("roux", Vector3(5.6, 0.5, 7.6), _tr(c + Vector3.UP * 3.5), 0.1)
	_xbox("poutre", Vector3(5.6, 0.5, 7.6), _tr(c + Vector3.UP * 6.95), 0.1)
	_xbox("baie", Vector3(0.12, 1.5, 6.0), _tr(c + Vector3(2.52, 5.5, 0)), 0.02)
	for x: float in [-1.0, 1.0]:
		for z: float in [-1.0, 1.0]: _xbox("poutre", Vector3(0.6, 3.6, 0.6), _tr(c + Vector3(x * 2.2, 1.6, z * 3.0)), 0.08)
	_xbox("fonce", Vector3(3.4, 2.6, 3.0), _tr(c + Vector3(-0.2, 1.3, 0)), 0.12)
	# le dépôt : caisses et conteneurs, des abris
	for e: Array in [[-9.5, -9.0, 0.3, 0, 1], [8.5, -12.5, -0.5, 2, 0], [-16.5, 7.0, 1.4, 1, 0], [-17.5, 13.5, 1.7, 0, 1], [15.5, 10.0, 1.2, 1, 0], [1.0, -19.0, 0.1, 2, 0]]:
		_conteneur(Vector3(e[0], 0, e[1]), e[2], ["roux", "orange_p", "nervure"][e[3]])
		if e[4]: _conteneur(Vector3(e[0], 2.5, e[1]), e[2] + 0.06, ["nervure", "roux", "orange_p"][e[3]])
	_mat_lampes(Vector3(-13.0, 0, 21.0), 2.4, 6.0, 20.0, 3.0)
	_mat_lampes(Vector3(12.5, 0, 22.0), -2.4, 6.0, 20.0, 3.0)
	_bouclier(Vector3(-4.5, 0, -17.0))
	# garde-corps au bord du vide
	_rambarde(Vector3(-11.0, 0, 45), Vector3(-3.6, 0, 47))
	_rambarde(Vector3(3.6, 0, 47), Vector3(11.0, 0, 45))
	for s: float in [-1.0, 1.0]: _xbox("rouge_l", Vector3(0.3, 0.5, 0.3), _tr(Vector3(s * 3.6, 1.4, 47)), 0.05)

# ------------------------------------------------------------ la mine
func _mine() -> void:
	var c := BaseEnnemie.MINE
	# les ponts
	for x: float in PONTS:
		var a := Vector3(x, 0.08, GOUFFRE[0] + 2.2)
		var b := Vector3(x, 0.08, GOUFFRE[1] - 2.2)
		var L := a.z - b.z
		_xbox("grille", Vector3(4.2, 0.12, L), _tr((a + b) / 2 + Vector3.UP * 0.02), 0.02)
		for s: float in [-1.0, 1.0]:
			_xbox("poutre", Vector3(0.35, 0.9, L), _tr((a + b) / 2 + Vector3(s * 2.1, -0.42, 0)), 0.05)
			_rambarde(Vector3(x + s * 2.1, 0.1, a.z - 0.4), Vector3(x + s * 2.1, 0.1, b.z + 0.4))
			_xbox("danger", Vector3(0.36, 0.9, 0.36), _tr(Vector3(x + s * 2.1, 0.5, a.z)), 0.05)
			_xbox("danger", Vector3(0.36, 0.9, 0.36), _tr(Vector3(x + s * 2.1, 0.5, b.z)), 0.05)
			_poutre("poutre", Vector3(x + s * 1.9, -0.8, a.z - 6.4), Vector3(x + s * 1.9, -8.0, a.z - 1.0), 0.5, 0.5, 0.4)
			_poutre("poutre", Vector3(x + s * 1.9, -0.8, b.z + 6.4), Vector3(x + s * 1.9, -8.0, b.z + 1.0), 0.5, 0.5, 0.4)
		for i in 7: _xbox("poutre", Vector3(4.2, 0.4, 0.3), _tr(Vector3(x, -0.35, lerpf(a.z - 1.0, b.z + 1.0, i / 6.0))), 0.04)
	# garde-corps le long du gouffre
	for e: Array in [[GOUFFRE[0] + 1.6], [GOUFFRE[1] - 1.6]]:
		_rambarde(Vector3(PONTS[0] + 2.6, 0, e[0]), Vector3(PONTS[1] - 2.6, 0, e[0]))
		_rambarde(Vector3(PONTS[1] + 2.6, 0, e[0]), Vector3(39.5, 0, e[0]))
		_rambarde(Vector3(-23.5, 0, e[0]), Vector3(PONTS[0] - 2.6, 0, e[0]))
	_bouclier(Vector3(14.5, 0, -100.0))
	_bouclier(Vector3(3.0, 0, -156.0))
	# la grande foreuse : bâti accroché à la voûte (la tige tourne, voir _apres)
	var f := Vector3(c.x, 0, c.z)
	_revol("poutre", [Vector2(4.6, 27.0), Vector2(4.6, 21.0), Vector2(3.4, 17.5), Vector2(2.6, 17.0), Vector2(2.6, 27.0)], 10, _tr(f), 0.0, TAU, true)
	_revol("roux", [Vector2(5.2, 20.2), Vector2(5.2, 21.6), Vector2(4.4, 21.6)], 10, _tr(f), 0.0, TAU, true)
	for i in 6:
		var a := i * TAU / 6 + 0.26
		var r := Vector3(sin(a), 0, cos(a))
		_poutre("poutre", f + r * 4.6 + Vector3.UP * 19.0, f + r * 15.0 + Vector3.UP * 23.0, 1.0, 0.7, 0.7)
		_verin(f + r * 4.4 + Vector3.UP * 20.5, f + r * 2.9 + Vector3.UP * 14.4, 0.32)
		_xbox("lampe", Vector3(0.9, 0.12, 0.9), _tr(f + r * 6.2 + Vector3.UP * 18.7, Vector3(0, a, 0)), 0.03)
		_xbox("fonce", Vector3(1.2, 0.5, 1.2), _tr(f + r * 6.2 + Vector3.UP * 19.0, Vector3(0, a, 0)), 0.06)
	_revol("orange_p", [Vector2(2.3, 13.2), Vector2(3.4, 13.2), Vector2(3.5, 14.6), Vector2(2.3, 14.9)], 10, _tr(f), 0.0, TAU, true)
	_tube("roux", [Vector3(12.6, 20, -129), Vector3(20, 17, -127), Vector3(28, 13, -121), Vector3(35, 8, -118)], 0.45, 14)
	_tube("cable", [Vector3(3.6, 19, -130), Vector3(-6, 15, -133), Vector3(-15, 10, -135), Vector3(-23, 7, -138)], 0.22, 10)
	# tas de minerai, wagonnets, conteneurs : les abris
	for e: Array in [[26.0, -104.0, 5.0, 3.2], [-19.5, -126.5, 3.6, 2.2], [37.0, -150.0, 4.2, 2.8], [1.0, -160.0, 3.4, 2.0], [38.5, -115.5, 3.4, 2.2]]: _tas(Vector3(e[0], -0.1, e[1]), e[2], e[3])
	for e: Array in [[5.5, -110.0, 0.2], [9.5, -113.2, 1.7], [18.0, -146.5, 0.9], [-4.0, -145.0, -0.4], [28.0, -117.0, 0.4]]: _wagonnet(Vector3(e[0], 0, e[1]), e[2])
	for e: Array in [[-10.5, -109.0, 0.5, 0, 0], [18.5, -110.5, -0.3, 2, 1], [8.5, -143.5, 1.5, 1, 0], [25.0, -151.0, 0.3, 0, 1], [-1.0, -152.0, -0.7, 2, 0], [33.0, -126.0 + 16.5, 1.3, 1, 0]]:
		_conteneur(Vector3(e[0], 0, e[1]), e[2], ["roux", "orange_p", "nervure"][e[3]])
		if e[4]: _conteneur(Vector3(e[0], 2.5, e[1]), e[2] + 0.05, ["nervure", "orange_p", "roux"][e[3]])
	_mat_lampes(Vector3(-2.0, 0, -106.0), 2.6, 7.0, 28.0, 4.6)
	_mat_lampes(Vector3(20.0, 0, -101.5), 3.4, 7.0, 28.0, 4.6)
	_mat_lampes(Vector3(35.0, 0, -122.8 + 8.0), -1.6, 7.0, 26.0, 4.0)
	_mat_lampes(Vector3(-20.0, 0, -146.0), 1.1, 7.0, 26.0, 4.0)
	_mat_lampes(Vector3(8.0, 0, -160.0), 0.3, 7.0, 28.0, 4.6)
	for x: float in [-14.0, 8.0, 28.0]: _omni(Vector3(x, -15.0, -129), Color("ff6a22"), 40.0, 16.0)
	# câbles qui amènent l énergie des relais à la barrière
	_tube("cable", [RELAIS[1] + Vector3(-1.5, 0.12, -1), Vector3(30, 0.12, -150), Vector3(27, 0.12, -158), BARRIERE + Vector3(4.0, 0.4, 3.4)], 0.14, 8)
	_tube("cable", [RELAIS[2] + Vector3(1, 0.12, -1.5), Vector3(-10, 0.12, -149.5), Vector3(3, 0.12, -155), Vector3(11, 0.12, -160), BARRIERE + Vector3(-4.0, 0.5, -1.2)], 0.14, 8)
	_arche(_repere(BARRIERE, Vector3(0.55, 0, -0.83)), 4.9, 4.9, 2.7, 0.8, "rouge_p", 12)
	_cloison("sortie", Vector3(-26, 0, -158.4), Vector3(-0.82, 0, -0.57), 4.0, 4.2, 6.5, 8.5)

# la tige et la couronne de forage : elles tournent (origine au niveau du sol, au milieu du gouffre)
func _tige() -> void:
	_revol("titane", [Vector2(1.5, 0), Vector2(1.5, 17.5)], 20)
	for i in 9: _revol("poutre", [Vector2(1.5, i * 2.0 + 0.6), Vector2(1.85, i * 2.0 + 0.7), Vector2(1.85, i * 2.0 + 1.1), Vector2(1.5, i * 2.0 + 1.2)], 20)
	_revol("titane", [Vector2(1.15, -16.5), Vector2(1.15, 0), Vector2(1.5, 0)], 18)
	_revol("roux", [Vector2(0.2, -22.5), Vector2(1.4, -20.4), Vector2(3.0, -18.4), Vector2(3.2, -16.8), Vector2(1.6, -15.8), Vector2(1.15, -15.6)], 14, Transform3D.IDENTITY, 0.0, TAU, true)
	for i in 14:
		var a := i * TAU / 7
		var r := Vector3(sin(a), 0, cos(a))
		_xbox("acier", Vector3(0.5, 0.7, 0.9), Transform3D(Basis(Vector3.UP, a), r * (1.2 + (i % 7) * 0.3) + Vector3.UP * (-21.0 + (i % 7) * 0.55)), 0.12)
	for i in 4: _xbox("orange_p", Vector3(0.5, 3.0, 0.5), Transform3D(Basis(Vector3.UP, i * TAU / 4), Vector3(sin(i * TAU / 4), 0, cos(i * TAU / 4)) * 1.6 + Vector3.UP * 8.0), 0.08)

# train d atterrissage du chasseur : trois jambes (origine : le centre du chasseur, posé à 1,8 m)
func _train() -> void:
	for p: Vector3 in [Vector3(0, 0, -4.6), Vector3(-1.7, 0, 2.8), Vector3(1.7, 0, 2.8)]:
		_cyl("acier", p + Vector3(0, -0.7, 0), p + Vector3(p.x * 0.25, -1.55, 0.15), 0.12, 14)
		_cyl("poutre", p + Vector3(0, -0.5, 0), p + Vector3(p.x * 0.12, -1.1, 0.08), 0.19, 14)
		_xbox("poutre", Vector3(0.75, 0.2, 1.15), _tr(p + Vector3(p.x * 0.25, -1.67, 0.15)), 0.06)

# un battant de la grande porte : 6,6 m sur 11,6 m, dents au milieu (origine : bas du bord intérieur, le battant part vers +X)
func _battant() -> void:
	_box("titane", Vector3(6.6, 11.8, 0.9), Vector3(3.3, 5.8, 0), Vector3.ZERO, 0.1)
	for y in 4:
		_box("poutre", Vector3(6.2, 0.7, 0.5), Vector3(3.3, 1.2 + y * 3.1, 0.55), Vector3.ZERO, 0.12)
		_box("roux", Vector3(5.2, 1.6, 0.3), Vector3(3.4, 2.75 + y * 3.1, 0.5), Vector3.ZERO, 0.1) if y < 3 else null
		for x: float in [0.7, 3.3, 5.9]: _cyl("acier", Vector3(x, 1.2 + y * 3.1, 0.7), Vector3(x, 1.2 + y * 3.1, 0.92), 0.2, 10)
	_box("danger", Vector3(0.5, 11.4, 0.06), Vector3(0.3, 5.8, 0.48), Vector3.ZERO, 0.01)
	_box("rouge_l", Vector3(0.12, 9.0, 0.08), Vector3(0.72, 5.8, 0.5), Vector3.ZERO, 0.02)
	_poutre("poutre", Vector3(0.9, 0.8, 0.62), Vector3(6.1, 10.8, 0.62), 0.6, 0.6, 0.4, 0.06)

# ------------------------------------------------------------ le carrefour
func _carrefour() -> void:
	var c := BaseEnnemie.CARREFOUR
	_arche(_tr(c + Vector3(0, 0, 5.5)), 12.2, 8.6, 3.2, 0.8, "poutre", 14)
	_arche(_tr(c + Vector3(0, 0, -5.5)), 12.2, 8.6, 3.2, 0.8, "poutre", 14)
	_revol("plancher", [Vector2(6.2, -0.6), Vector2(6.2, 0.1), Vector2(6.0, 0.18), Vector2(0, 0.18)], 10, _tr(c), 0.0, TAU, true)
	_revol("danger", [Vector2(5.6, 0.19), Vector2(5.0, 0.19)], 10, _tr(c), 0.0, TAU, true)
	for e: Array in [[-9.0, 3.0, 1.2, 0], [8.5, -5.0, 0.4, 2], [7.5, 6.5, -0.5, 1]]: _conteneur(c + Vector3(e[0], -0.05, e[1]), e[2], ["roux", "orange_p", "nervure"][e[3]])
	_wagonnet(c + Vector3(-6.5, 0, -6.5), 0.6)
	_mat_lampes(c + Vector3(10.5, 0, 0.5), -1.6, 5.0, 20.0, 3.0)
	_blanche(c + Vector3(0, 7.0, 0), 20.0, 2.6)
	_bouclier(c + Vector3(-9.5, 0, -2.0))

# ------------------------------------------------------------ l arène du boss
func _arene() -> void:
	var c := BaseEnnemie.ARENE
	_cloison("entree", Vector3(9.2, -3.4, -229), Vector3(-0.524, 0, -0.852), 4.2, 4.6)
	_cloison("fuite", Vector3(-51.5, -3.8, -248), Vector3(-0.18, 0, 0.98), 4.2, 4.4)
	# la grille ronde au centre, au-dessus du minerai chaud
	_revol("plancher", [Vector2(13.0, -0.6), Vector2(13.0, 0.1), Vector2(12.6, 0.2), Vector2(9.0, 0.2)], 20, _tr(c), 0.0, TAU, true)
	_revol("grille", [Vector2(9.0, 0.17), Vector2(0, 0.17)], 20, _tr(c), 0.0, TAU, true)
	_revol("danger", [Vector2(9.7, 0.215), Vector2(9.1, 0.215)], 20, _tr(c), 0.0, TAU, true)
	for i in 8:
		var a := i * TAU / 8
		_xbox("poutre", Vector3(0.4, 0.1, 9.0), Transform3D(Basis(Vector3.UP, a), c + Vector3(sin(a) * 4.5, 0.17, cos(a) * 4.5)), 0.02)
		_xbox("braise", Vector3(0.5, 0.05, 1.6), Transform3D(Basis(Vector3.UP, a + PI / 8), c + Vector3(sin(a + PI / 8) * 11.0, 0.21, cos(a + PI / 8) * 11.0)), 0.01)
	# colliers et lampes autour des piliers de roche
	for i in 6:
		var a := deg_to_rad(30 + 60 * i)
		var p := c + Vector3(25 * sin(a), 0, 25 * cos(a))
		for y: float in [1.2, 6.0]: _revol("roux", [Vector2(3.3, y), Vector2(3.9, y + 0.15), Vector2(3.9, y + 0.75), Vector2(3.3, y + 0.9)], 9, _tr(p), 0.0, TAU, true)
		for j in 3:
			var b := a + PI + (j - 1) * 0.9
			_xbox("poutre", Vector3(0.5, 6.2, 0.35), Transform3D(Basis(Vector3.UP, b), p + Vector3(sin(b) * 3.75, 3.4, cos(b) * 3.75)), 0.06)
		var b := a + PI
		_xbox("lampe", Vector3(1.3, 0.35, 0.12), Transform3D(Basis(Vector3.UP, b), p + Vector3(sin(b) * 4.0, 6.4, cos(b) * 4.0)), 0.03)
		_blanche(p + Vector3(sin(b) * 5.4, 6.6, cos(b) * 5.4), 25.0, 3.4)
	# la couronne de projecteurs sous la voûte
	_revol("poutre", [Vector2(10.4, 21.0), Vector2(11.6, 21.0), Vector2(11.6, 22.0), Vector2(10.4, 22.0), Vector2(10.4, 21.0)], 16, _tr(c), 0.0, TAU, true)
	for i in 8:
		var a := i * TAU / 8 + 0.2
		var r := Vector3(sin(a), 0, cos(a))
		_xbox("fonce", Vector3(1.8, 0.7, 1.3), Transform3D(Basis(Vector3.UP, a), c + r * 11.0 + Vector3.UP * 20.7), 0.08)
		_xbox("lampe", Vector3(1.5, 0.1, 1.0), Transform3D(Basis(Vector3.UP, a), c + r * 11.0 + Vector3.UP * 20.32), 0.02)
		_cyl("cable", c + r * 11.0 + Vector3.UP * 22.0, c + r * 15.0 + Vector3.UP * 30.0, 0.12, 8)
	_blanche(c + Vector3(0, 18.0, 0), 46.0, 5.5)
	_omni(c + Vector3(0, 1.6, 0), Color("ff7a2c"), 18.0, 5.0)
	for s: float in [-1.0, 1.0]: _bouclier(c + Vector3(s * 33.0, 0, 7.0))
	_omni(Vector3(-5.5, 5.0, -318.5), Color("ff5a2a"), 17.0, 7.0)
	_blanche(Vector3(0, 6.5, -307.0), 20.0, 3.2)
	# la grande porte du boss : deux battants de 10 m au fond
	for s: float in [-1.0, 1.0]:
		_xbox("nervure", Vector3(5.0, 15.0, 1.6), _tr(Vector3(s * 9.6, 2.5, -314.4)), 0.15)
		_xbox("rouge_p", Vector3(1.4, 12.4, 2.4), _tr(Vector3(s * 7.1, 1.8, -314.4)), 0.25)
		_xbox("poutre", Vector3(1.2, 13.0, 0.7), _tr(Vector3(s * 9.6, 2.0, -313.4)), 0.12)
		for y in 4: _xbox("rouge_l", Vector3(0.3, 1.5, 0.1), _tr(Vector3(s * 7.1, -1.6 + y * 2.6, -313.15)), 0.03)
	_xbox("nervure", Vector3(24.0, 8.0, 1.6), _tr(Vector3(0, 11.6, -314.4)), 0.15)
	_xbox("rouge_p", Vector3(15.6, 1.4, 2.4), _tr(Vector3(0, 8.1, -314.4)), 0.25)
	_xbox("danger", Vector3(14.0, 0.6, 0.06), _tr(Vector3(0, 8.1, -313.16)), 0.01)
	for e: Array in [[-33.0, -291.0, 0.5, 0, 0], [33.5, -290.0, -0.4, 2, 1], [35.0, -262.0, 0.9, 1, 0], [-20.0, -247.5, 0.4, 2, 0], [22.0, -246.0, -0.5, 0, 0]]:
		_conteneur(Vector3(e[0], -4.05, e[1]), e[2], ["roux", "orange_p", "nervure"][e[3]])
		if e[4]: _conteneur(Vector3(e[0], -1.55, e[1]), e[2] + 0.05, ["nervure", "orange_p", "roux"][e[3]])
