class_name BatLabo
extends BaseLunaire
# Laboratoire cryogénique : c est ici qu on vient chercher la boîte.
# Dôme d observation vitré au centre, relié par des couloirs pressurisés au module de recherche (x < 0, où l on entre par la baie
# à rampe) et au module technique (x > 0, fermé). Derrière : tour des antennes et silos de refroidissement.
# Dedans : pupitre du code au milieu, porte de chambre froide au fond ; le bon code l ouvre et un plateau avance avec la boîte.
# Trois portes (baie, sas de côté, sas du dôme) : on n y est jamais enfermé. Façade du côté +Z, sol du terrain à y = 0.

const SOL := 0.5
const L := Vector3(-20.0, 0, 0)     # module de recherche : centre, puis demi-largeurs intérieures et hauteur
const LX := 7.0
const LZ := 6.6
const LH := 7.8
const EP := 0.75                    # épaisseur des murs
const COUPE := 2.0                  # coins coupés
const RI := 6.7                     # rayon intérieur du dôme
const RE := 7.6
const HD := 6.4                     # haut de la couronne
const MEZ := 3.75                   # passerelle de la salle
const VY := SOL + 2.1               # centre de la porte de la chambre froide

var plateau: Node3D                 # porte la boîte
var sorti := false                  # le plateau est arrivé : on peut prendre la boîte
var _vantaux: Array[Node3D] = []
var _bras: Node3D
var _froid: OmniLight3D

func _mat(k: String) -> Material:
	match k:
		"mur": return _panneau("a2a5a6", Vector2(2.6, 1.7), 0.2, 0.52)
		"dedans": return _panneau("8f9599", Vector2(1.9, 2.3), 0.25, 0.45, 0.0, 0, "0b0b0c", 0.25, 0.1)
		"sol": return _panneau("a4abb0", Vector2(1.6, 1.6), 0.12, 0.34, 0.0, 0, "0b0b0c", 0.2, 0.08)
		"plafond": return _panneau("858c92", Vector2(2.4, 1.2), 0.15, 0.6, 0.0, 0, "0b0b0c", 0.3, 0.1)
		"dore": return _baie()
		"or": return _lampe(k, Color("ffc36a"), 2.6)
		"ecran": return _lampe(k, Color("2fb6d0"), 1.5)
		"cadre": return BuildingSkin.worn(Color("c3c8cb"), 0.55, 0.36, 0.3, 0.25)
		"glace": return _glace()
		"cuivre": return BuildingSkin.worn(Color("b06a33"), 0.75, 0.38, 0.25, 0.3)
	return super(k)

static func _glace() -> StandardMaterial3D:      # glace : reflets, relief fin, à peine éclairée de l intérieur
	if _mats.has("glace"): return _mats["glace"]
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.5, 0.74, 0.84)
	m.roughness = 0.12
	m.metallic = 0.25
	m.metallic_specular = 0.9
	m.rim_enabled = true
	m.rim = 0.8
	m.emission_enabled = true
	m.emission = Color("3aa6c8")
	m.emission_energy_multiplier = 0.22
	var n := FastNoiseLite.new()
	n.frequency = 0.02
	n.fractal_octaves = 4
	var t := NoiseTexture2D.new()
	t.noise = n
	t.seamless = true
	t.as_normal_map = true
	t.bump_strength = 14.0
	m.normal_enabled = true
	m.normal_texture = t
	m.normal_scale = 0.9
	m.uv1_triplanar = true
	m.uv1_scale = Vector3.ONE * 0.7
	_mats["glace"] = m
	return m

func _ready() -> void:
	portee = 120.0
	_salle()
	_chambre()
	_meubles()
	_mezzanine()
	_dome()
	_couloirs()
	_technique()
	_arriere()
	_dehors()
	_eclairage()
	_finish()
	_mobiles()

# éclairage des façades (voir BaseLunaire._applique)
func _eclairage() -> void:
	_applique(Vector3(14.2, 3.75, 5.6), Vector3(0, 0, 1))
	_applique(Vector3(21.1, 3.75, 5.6), Vector3(0, 0, 1))
	_applique(Vector3(-1.2, 4.65, -14.1), Vector3(0, 0, -1))
	_applique(Vector3(-16.6, 5.2, -8.5), Vector3(0, 0, -1))
	_applique(Vector3(24.05, 3.9, 0), Vector3(1, 0, 0))
	_projecteur(Vector3(-12, 0, -18.5), Vector3(-12, 8, -12.2))
	_lueur(Vector3(0, 6.8, 0), 9.0, 5.0)

# ---------------- outils
func _bs(t: Transform3D, s: Vector3, p: Vector3) -> void:
	var q := t * _tr(p)
	_solide(s, q.origin, q.basis.get_euler())

# meuble : on le voit et il arrête aussi les tirs
func _bloc(k: String, s: Vector3, p: Vector3, b := 0.05) -> void:
	_box(k, s, p, Vector3.ZERO, b)
	_solide(s, p)

# dalle à coins coupés, de y0 à y1
func _dalle(k: String, c: Vector3, x: float, z: float, cut: float, y0: float, y1: float, solide := true) -> void:
	var p := []
	for v: Vector2 in [Vector2(x - cut, z), Vector2(x, z - cut), Vector2(x, cut - z), Vector2(x - cut, -z), Vector2(cut - x, -z), Vector2(-x, cut - z), Vector2(-x, z - cut), Vector2(cut - x, z)]: p.append(Vector2(v.x, -v.y))
	var t := Transform3D(Basis(Vector3.RIGHT, Vector3.FORWARD, Vector3.UP), c + Vector3.UP * (y0 + y1) / 2)
	_ext(k, p, t, y1 - y0, 0.05)
	if solide: _solide_ext(p, t, y1 - y0)

# mur droit vu du dehors (t : +Z vers l extérieur, z = 0 à la face intérieure), avec une ouverture [x0, x1, haut] ou aucune
func _mur(t: Transform3D, long: float, h: float, ouv := []) -> void:
	var hm := h - 1.4
	var bouts := [[-long / 2, long / 2, -1.0]]
	if ouv.size(): bouts = [[-long / 2, ouv[0], -1.0], [ouv[1], long / 2, -1.0], [ouv[0], ouv[1], ouv[2]]]
	for b: Array in bouts:
		var pr := [Vector2(0, b[2]), Vector2(EP, b[2]), Vector2(EP, hm), Vector2(0, hm)]
		var u := t * _long_x((b[0] + b[1]) / 2)
		_ext("mur", pr, u, b[1] - b[0], 0.03)
		_solide_ext(pr, u, b[1] - b[0])
	var pan := [Vector2(EP, hm), Vector2(-0.7, h), Vector2(-1.1, h), Vector2(-1.1, h - 0.4), Vector2(0, hm)]
	_ext("mur", pan, t * _long_x(0), long, 0.03)
	_solide_ext(pan, t * _long_x(0), long)

# sas : cadre épais en saillie, seuil et rampe jusqu au sol ; t : +Z vers l extérieur, z = 0 au nu du mur
func _sas(t: Transform3D, larg: float, haut: float, prof: float, rampe: float, danger := false) -> void:
	var y := SOL + haut
	for s: float in [-1.0, 1.0]:
		var pr := [Vector2(-0.3, -1.0), Vector2(prof, -1.0), Vector2(prof - 0.25, y - 0.3), Vector2(prof - 0.7, y), Vector2(-0.3, y)]
		var u := t * _long_x(s * (larg / 2 + 0.35))
		_ext("clair", pr, u, 0.7, 0.1)
		_solide_ext(pr, u, 0.7)
		_xbox("orange", Vector3(0.09, haut * 0.5, 0.06), t * _tr(Vector3(s * (larg / 2 + 0.35), SOL + haut * 0.52, prof - 0.11), Vector3(-0.07, 0, 0)), 0.01)
		_xbox("danger", Vector3(0.05, haut - 0.3, 0.22), t * _tr(Vector3(s * (larg / 2 - 0.01), SOL + haut / 2 - 0.1, prof - 0.5)), 0.01)
	var li := [Vector2(-0.3, y), Vector2(prof - 0.7, y), Vector2(prof - 0.95, y + 0.5), Vector2(-0.3, y + 0.8)]
	_ext("clair", li, t * _long_x(0), larg + 1.4, 0.1)
	_solide_ext(li, t * _long_x(0), larg + 1.4)
	_xbox("blanche", Vector3(larg * 0.6, 0.06, 0.2), t * _tr(Vector3(0, y - 0.03, prof - 1.0)), 0.01)
	# plancher du sas puis rampe
	var se := [Vector2(-EP - 0.1, -1.0), Vector2(prof, -1.0), Vector2(prof, SOL), Vector2(-EP - 0.1, SOL)]
	_ext("grille", se, t * _long_x(0), larg, 0.01)
	_solide_ext(se, t * _long_x(0), larg)
	var ra := [Vector2(prof, -1.0), Vector2(prof + rampe, -1.0), Vector2(prof + rampe, -0.02), Vector2(prof, SOL)]
	_ext("titane", ra, t * _long_x(0), larg, 0.01)
	_solide_ext(ra, t * _long_x(0), larg)
	var pente := atan2(SOL + 0.02, rampe)
	var m := t * _tr(Vector3(0, SOL / 2 + 0.0, prof + rampe / 2), Vector3(pente, 0, 0))
	for s: float in [-1.0, 1.0]: _xbox("danger" if danger else "jaune", Vector3(0.34 if danger else 0.12, 0.03, rampe * 0.97), m * _tr(Vector3(s * (larg / 2 - 0.22), 0.012, 0)), 0.005)
	for i in int(rampe / 0.55): _xbox("fonce", Vector3(larg - 1.0, 0.03, 0.09), m * _tr(Vector3(0, 0.012, -rampe / 2 + 0.4 + i * 0.55)), 0.005)

# ================= salle de recherche
static func _face(i: int) -> Transform3D:      # murs de la salle : 0 façade, 1 côté du dôme, 2 fond, 3 côté dehors
	var a := i * PI / 2
	return Transform3D(Basis(Vector3.UP, a), L + Vector3(sin(a), 0, cos(a)) * (LX if i % 2 else LZ))

func _salle() -> void:
	_dalle("sol", L, LX + 0.3, LZ + 0.3, COUPE, -1.0, SOL)
	_dalle("plafond", L, LX - 0.6, LZ - 0.6, COUPE - 0.3, LH - 0.4, LH - 0.1)
	_dalle("mur", L, LX - 0.75, LZ - 0.75, COUPE - 0.35, LH - 0.1, LH + 0.12)
	var pli := EP * tan(PI / 8) * 2.0      # les murs se rejoignent sur l arête du dehors
	var fz := 2 * (LX - COUPE) + pli
	var fx := 2 * (LZ - COUPE) + pli
	_mur(_face(0), fz, LH, [-2.6, 2.6, SOL + 4.4])
	_mur(_face(1), fx, LH, [-1.7, 1.7, SOL + 2.95])
	_mur(_face(2), fz, LH, [-2.0, 2.0, SOL + 4.2])
	_mur(_face(3), fx, LH, [-1.6, 1.6, SOL + 3.5])
	for i in 4:
		var a := PI / 4 + i * PI / 2
		var c := L + Vector3(signf(sin(a)) * (LX - COUPE / 2), 0, signf(cos(a)) * (LZ - COUPE / 2))
		var t := Transform3D(Basis(Vector3.UP, a), c)
		_mur(t, COUPE * sqrt(2.0) + pli, LH)
		# dehors : jambe de force ; dedans : colonne lumineuse
		_ext("nervure", [Vector2(EP - 0.1, -1.0), Vector2(EP + 0.6, -1.0), Vector2(EP + 0.5, 0.6), Vector2(EP + 0.04, 1.7), Vector2(EP - 0.1, 1.7)], t * _long_x(0), 1.7, 0.1)
		_xbox("fonce", Vector3(1.5, 5.2, 0.16), t * _tr(Vector3(0, SOL + 2.7, -0.06)), 0.05)
		_xbox("or", Vector3(0.12, 3.4, 0.06), t * _tr(Vector3(0, SOL + 2.8, -0.16)), 0.01)
	# bandeau et fenêtres hautes, dedans et dehors
	for i in 4:
		var t := _face(i)
		var w := (2 * (LX - COUPE) if i % 2 == 0 else 2 * (LZ - COUPE)) - 0.2
		_xbox("fonce", Vector3(w, 0.16, 0.12), t * _tr(Vector3(0, LH - 1.5, -0.04)), 0.03)
		for s: float in [-1.0, 0.0, 1.0]:
			var pan := t * _tr(Vector3(s * w * 0.32, LH - 0.93, -0.42), Vector3(-0.738, 0, 0))
			_xbox("or" if i == 2 and s == 0.0 else "blanche", Vector3(w * 0.22, 0.07, 0.4), t * _tr(Vector3(s * w * 0.32, LH - 0.98, -0.56), Vector3(-0.738, 0, 0)), 0.02)
			_xbox("dore" if i % 2 == 0 else "vitre", Vector3(w * 0.24, 0.08, 0.7), t * _tr(Vector3(s * w * 0.32, LH - 0.66, 0.06), Vector3(0.768, 0, 0)), 0.03)
	# façade : la baie à rampe, et le sas de côté
	_sas(_face(0) * _tr(Vector3(0, 0, EP)), 5.2, 4.4, 1.6, 3.6, true)
	_sas(_face(3) * _tr(Vector3(0, 0, EP)), 3.2, 3.5, 1.3, 2.6)
	# marquage au sol : du seuil au pupitre, et la zone du plateau
	for s: float in [-1.0, 1.0]:
		_xbox("danger", Vector3(0.3, 0.02, 4.0), _tr(L + Vector3(s * 2.0, SOL + 0.01, 4.3)), 0.004)
		_xbox("danger", Vector3(0.26, 0.02, 3.0), _tr(L + Vector3(s * 1.75, SOL + 0.01, -5.0)), 0.004)
	_xbox("danger", Vector3(3.76, 0.02, 0.26), _tr(L + Vector3(0, SOL + 0.011, -3.4)), 0.004)
	_lumiere(L + Vector3(-3.2, 6.2, 2.4), Color("e4f2ff"), 12.0, 3.0)
	_lumiere(L + Vector3(3.0, 6.4, -1.5), Color("e4f2ff"), 12.0, 2.8)
	# pont roulant : deux rails au plafond, chariot (le bras est animé, voir _mobiles)
	for z: float in [-1.9, -0.7]: _box("jaune", Vector3(11.4, 0.42, 0.22), L + Vector3(0, LH - 0.75, z), Vector3.ZERO, 0.04)
	for x: float in [-5.4, 5.4]: _box("titane", Vector3(0.5, 0.7, 2.2), L + Vector3(x, LH - 0.7, -1.3), Vector3.ZERO, 0.06)

# ---------------- chambre froide : cadre octogonal dans le mur du fond, puis le caisson qui dépasse derrière
func _chambre() -> void:
	var t := _face(2)
	var ax := t * Transform3D(Basis(Vector3.RIGHT, PI / 2), Vector3(0, VY, 0))      # +Y de ax = dehors
	# gros cadre octogonal, côté salle
	_revol("cadre", [Vector2(1.95, 0.35), Vector2(1.95, -0.3), Vector2(2.1, -0.46), Vector2(2.6, -0.46), Vector2(2.95, -0.28), Vector2(3.18, -0.02), Vector2(3.18, 0.35), Vector2(1.95, 0.35)], 8, ax * Transform3D(Basis(Vector3.UP, PI / 8), Vector3.ZERO), 0.0, TAU, true)
	_revol("or", [Vector2(1.93, 0.0), Vector2(1.93, -0.1)], 8, ax * Transform3D(Basis(Vector3.UP, PI / 8), Vector3.ZERO), 0.0, TAU, true)
	for i in 8:
		var r := ax * Transform3D(Basis(Vector3.UP, i * PI / 4 + PI / 8), Vector3.ZERO)
		_xbox("titane", Vector3(0.34, 0.22, 0.5), r * _tr(Vector3(0, -0.44, 2.33)), 0.05)
	_xbox("fonce", Vector3(3.0, 0.5, 0.3), t * _tr(Vector3(0, SOL + 5.0, -0.1)), 0.08)
	_xbox("or", Vector3(2.2, 0.16, 0.06), t * _tr(Vector3(0, SOL + 5.0, -0.27)), 0.01)
	# caisson derrière le mur : il cache les deux vantaux ouverts, puis la cuve
	var ca := [Vector2(EP, -1.0), Vector2(2.3, -1.0), Vector2(2.3, 4.9), Vector2(1.7, 5.6), Vector2(EP, 5.6)]
	_ext("mur", ca, t * _long_x(0), 9.0, 0.12)
	_revol("clair", [Vector2(2.35, 2.2), Vector2(2.35, 4.4), Vector2(2.2, 4.9), Vector2(1.6, 5.4), Vector2(0, 5.4)], 32, ax)
	for y: float in [2.6, 3.5, 4.4]: _revol("titane", [Vector2(2.34, y - 0.14), Vector2(2.52, y - 0.1), Vector2(2.52, y + 0.1), Vector2(2.34, y + 0.14)], 32, ax)
	_revol("orange", [Vector2(1.0, 5.41), Vector2(0.85, 5.42)], 32, ax)
	_solide_ext(ca, t * _long_x(0), 9.0)
	_bs(t, Vector3(4.6, 5.4, 3.4), Vector3(0, 1.9, 3.7))
	for s: float in [-1.0, 1.0]: _xbox("titane", Vector3(0.6, 1.6, 2.4), t * _tr(Vector3(s * 1.5, -0.2, 3.8)), 0.1)
	# l ouverture elle-même est toujours occupée (plateau, boîte ou vantaux)
	_bs(t, Vector3(4.0, 4.2, 0.5), Vector3(0, VY, 0.45))

# ---------------- équipement le long des murs, hors des passages
func _meubles() -> void:
	# de part et d autre de la chambre : armoires de contrôle à colonne lumineuse
	for s: float in [-1.0, 1.0]:
		var p := L + Vector3(s * 3.75, 0, -6.15)
		_bloc("clair", Vector3(1.1, 2.7, 0.9), p + Vector3(0, SOL + 1.35, 0), 0.08)
		_box("ecran", Vector3(0.8, 0.55, 0.05), p + Vector3(0, SOL + 1.95, 0.46), Vector3.ZERO, 0.01)
		_box("fonce", Vector3(0.86, 0.9, 0.06), p + Vector3(0, SOL + 0.85, 0.45), Vector3.ZERO, 0.02)
		for i in 4: _box(["orange", "cyan", "cyan", "orange"][i], Vector3(0.12, 0.05, 0.03), p + Vector3(-0.3 + i * 0.2, SOL + 1.5, 0.47), Vector3.ZERO, 0.005)
	# façade : bacs d échantillons bas, contre le mur, de chaque côté de la baie
	for s: float in [-1.0, 1.0]:
		var p := L + Vector3(s * 4.0, SOL, 6.1)
		_bloc("titane", Vector3(1.5, 1.0, 0.9), p + Vector3(0, 0.5, 0), 0.08)
		_box("vitre", Vector3(1.3, 0.12, 0.7), p + Vector3(0, 1.02, 0), Vector3.ZERO, 0.03)
		_box("cyan", Vector3(1.2, 0.05, 0.04), p + Vector3(0, 0.75, -0.46), Vector3.ZERO, 0.01)
	# côté dehors : fenêtres de confinement au fond, postes de mesure devant
	var g := L + Vector3(-LX, 0, 0)
	_bloc("clair", Vector3(1.1, 2.9, 2.3), g + Vector3(0.5, SOL + 1.45, -3.35), 0.1)
	_box("vitre", Vector3(0.08, 1.3, 1.8), g + Vector3(1.06, SOL + 1.8, -3.35), Vector3.ZERO, 0.03)
	_box("fonce", Vector3(0.1, 0.12, 2.0), g + Vector3(1.07, SOL + 1.05, -3.35), Vector3.ZERO, 0.02)
	for i in 3:
		_cyl("cyan", g + Vector3(1.02, SOL + 1.3, -3.95 + i * 0.6), g + Vector3(1.02, SOL + 2.2, -3.95 + i * 0.6), 0.09, 14)
	_bloc("fonce", Vector3(0.9, 1.0, 2.2), g + Vector3(0.4, SOL + 0.5, 3.4), 0.07)
	for i in 3:
		_xbox("noir", Vector3(0.08, 0.55, 0.62), _tr(g + Vector3(0.42, SOL + 1.42, 2.7 + i * 0.7), Vector3(0, 0, -0.18)), 0.02)
		_xbox("ecran", Vector3(0.02, 0.45, 0.52), _tr(g + Vector3(0.47, SOL + 1.42, 2.7 + i * 0.7), Vector3(0, 0, -0.18)), 0.005)
	# sous la passerelle, côté dôme : baies de serveurs de part et d autre du couloir
	var d := L + Vector3(LX, 0, 0)
	for s: float in [-1.0, 1.0]:
		_bloc("fonce", Vector3(0.9, 2.5, 2.1), d + Vector3(-0.4, SOL + 1.25, s * 3.35), 0.07)
		for i in 3:
			_box("titane", Vector3(0.05, 2.1, 0.56), d + Vector3(-0.86, SOL + 1.3, s * 3.35 - 0.65 + i * 0.65), Vector3.ZERO, 0.02)
			for j in 4: _box("cyan" if (i + j) % 3 else "orange", Vector3(0.03, 0.05, 0.3), d + Vector3(-0.89, SOL + 0.6 + j * 0.5, s * 3.35 - 0.65 + i * 0.65), Vector3.ZERO, 0.005)
	# petits écrans et câbles
	for p: Array in [[_face(3), -3.35], [_face(0), 3.9], [_face(0), -3.9]]:
		_xbox("noir", Vector3(1.3, 0.8, 0.08), (p[0] as Transform3D) * _tr(Vector3(p[1], SOL + 4.6, -0.05)), 0.03)
		_xbox("ecran", Vector3(1.15, 0.66, 0.02), (p[0] as Transform3D) * _tr(Vector3(p[1], SOL + 4.6, -0.1)), 0.005)

# passerelle haute, au-dessus du couloir du dôme : on y monte d un saut (3,2 m), rien contre le mur
func _mezzanine() -> void:
	var x0 := L.x + 4.7
	var x1 := L.x + LX
	_bloc("grille", Vector3(x1 - x0, 0.2, 8.6), Vector3((x0 + x1) / 2, MEZ - 0.1, 0), 0.02)
	_box("titane", Vector3(0.16, 0.42, 8.6), Vector3(x0, MEZ - 0.16, 0), Vector3.ZERO, 0.04)
	_box("cyan", Vector3(0.03, 0.05, 8.2), Vector3(x0 - 0.09, MEZ - 0.2, 0), Vector3.ZERO, 0.005)
	for z: float in [-4.2, 4.2]: _bloc("titane", Vector3(0.22, MEZ - SOL - 0.1, 0.22), Vector3(x0 + 0.1, (MEZ + SOL) / 2 - 0.05, z), 0.04)
	# garde-corps ouvert aux deux bouts : c est par là qu on monte et qu on descend
	_garde([Vector3(x0 + 0.05, MEZ, -2.6), Vector3(x0 + 0.05, MEZ, 2.6)])
	_solide(Vector3(0.1, 1.1, 5.2), Vector3(x0 + 0.05, MEZ + 0.55, 0))

# ================= dôme d observation
func _dome() -> void:
	# couronne, ouverte vers l avant (sas) et vers le couloir de la salle
	var av := asin(1.5 / RI)
	var co := asin(1.7 / RI)
	var prof := [Vector2(RI, -1.0), Vector2(RE + 0.35, -1.0), Vector2(RE + 0.3, 0.3), Vector2(RE, 0.8), Vector2(RE, HD - 0.7), Vector2(RE + 0.25, HD - 0.4), Vector2(RE + 0.25, HD), Vector2(RI, HD), Vector2(RI, -1.0)]
	for s: Array in [[av, 1.5 * PI - co], [1.5 * PI + co, TAU - av]]:
		var n := ceili((s[1] - s[0]) / 0.09)
		_revol("mur", prof, n, Transform3D.IDENTITY, s[0], s[1], false, true)
		var m := ceili((s[1] - s[0]) / 0.3)
		for i in m:
			var l := []
			for e in 2:
				var a := lerpf(s[0], s[1], float(i + e) / m)
				for p: Vector2 in [Vector2(RI, -1.0), Vector2(RE + 0.3, -1.0), Vector2(RE + 0.05, HD), Vector2(RI, HD)]: l.append(Vector3(sin(a) * p.x, p.y, cos(a) * p.x))
			_convexe(l)
	# linteaux des deux passages
	for e: Array in [[0.0, av, SOL + 3.5], [1.5 * PI, co, SOL + 2.95]]:
		var pr := [Vector2(RI, e[2]), Vector2(RE, e[2]), Vector2(RE, HD - 0.7), Vector2(RE + 0.25, HD - 0.4), Vector2(RE + 0.25, HD), Vector2(RI, HD), Vector2(RI, e[2])]
		_revol("mur", pr, 8, Transform3D.IDENTITY, e[0] - e[1], e[0] + e[1], false, true)
		var l := []
		for a: float in [e[0] - e[1], e[0], e[0] + e[1]]:
			for p: Vector2 in [Vector2(RI, e[2]), Vector2(RE, e[2]), Vector2(RE, HD), Vector2(RI, HD)]: l.append(Vector3(sin(a) * p.x, p.y, cos(a) * p.x))
		_convexe(l)
	_sas(_tr(Vector3(0, 0, RE - 0.15)), 3.0, 3.5, 1.5, 2.8)
	# verrière : bulle, méridiens et parallèles
	var c := Vector3(0, HD, 0)
	var h := 6.0
	_revol("titane", [Vector2(RI - 0.15, HD), Vector2(RE + 0.1, HD), Vector2(RE, HD + 0.3), Vector2(RI + 0.1, HD + 0.45), Vector2(RI - 0.15, HD + 0.45), Vector2(RI - 0.15, HD)], 72)
	_revol("cyan", [Vector2(RI - 0.16, HD + 0.2), Vector2(RI - 0.16, HD + 0.12)], 72)
	_revol("dome", _demi(RI, h, HD + 0.3, 14), 64)
	for i in 14:
		var a := i * TAU / 14
		var l := []
		for j in 11: l.append(c + Vector3(sin(a) * RI * cos(j * PI / 22) * 1.004, 0.3 + h * sin(j * PI / 22) * 1.004, cos(a) * RI * cos(j * PI / 22) * 1.004))
		_tube("titane", l, 0.085, 6)
	for y: float in [0.36, 0.68, 0.9]:
		var q := RI * cos(asin(y))
		_revol("titane", [Vector2(q, HD + 0.3 + h * y - 0.09), Vector2(q + 0.09, HD + 0.3 + h * y), Vector2(q, HD + 0.3 + h * y + 0.09), Vector2(q - 0.09, HD + 0.3 + h * y), Vector2(q, HD + 0.3 + h * y - 0.09)], 64)
	_revol("clair", [Vector2(1.3, HD + h + 0.1), Vector2(1.25, HD + h + 0.45), Vector2(0.6, HD + h + 0.6), Vector2(0, HD + h + 0.6)], 32)
	_feu(Vector3(0, HD + h + 0.6, 0))
	for i in 14:      # collision de la verrière
		for j in 3:
			var p0 := j * PI / 6
			var p1 := (j + 1) * PI / 6
			var l := []
			for a: float in [(i - 0.5) * TAU / 14, (i + 0.5) * TAU / 14]:
				for e: Array in [[p0, 1.0], [p1, 1.0], [p0, 1.05], [p1, 1.05]]: l.append(c + Vector3(sin(a) * cos(e[0]) * RI, 0.3 + sin(e[0]) * h, cos(a) * cos(e[0]) * RI) * Vector3(e[1], e[1], e[1]))
			_convexe(l.map(func(v: Vector3) -> Vector3: return v))
	# habillage de la couronne : bandeau, lucarnes dorées, trappes, jambes
	_revol("titane", [Vector2(RE - 0.02, 2.6), Vector2(RE + 0.07, 2.64), Vector2(RE + 0.07, 2.78), Vector2(RE - 0.02, 2.82)], 72, Transform3D.IDENTITY, av + 0.14, 1.5 * PI - co - 0.12)
	_revol("titane", [Vector2(RE - 0.02, 2.6), Vector2(RE + 0.07, 2.64), Vector2(RE + 0.07, 2.78), Vector2(RE - 0.02, 2.82)], 24, Transform3D.IDENTITY, 1.5 * PI + co + 0.12, TAU - av - 0.14)
	for i in 14:
		var a := (i + 0.5) * TAU / 14
		if absf(wrapf(a, -PI, PI)) < 0.5 or absf(wrapf(a - PI / 2, -PI, PI)) < 0.35 or absf(wrapf(a + PI / 2, -PI, PI)) < 0.35: continue
		var t := Transform3D(Basis(Vector3.UP, a), Vector3.ZERO)
		if i % 2 == 0:
			_xbox("fonce", Vector3(2.0, 0.8, 0.16), t * _tr(Vector3(0, 4.3, RE - 0.02)), 0.05)
			_xbox("dore", Vector3(1.7, 0.5, 0.08), t * _tr(Vector3(0, 4.3, RE + 0.08)), 0.03)
		else:
			_xbox("clair", Vector3(1.5, 1.4, 0.16), t * _tr(Vector3(0, 4.1, RE - 0.02)), 0.08)
			_xbox("orange", Vector3(0.5, 0.07, 0.05), t * _tr(Vector3(0, 4.55, RE + 0.08)), 0.01)
		var j := [Vector2(RE - 0.1, 2.3), Vector2(RE + 0.25, 2.2), Vector2(RE + 1.15, 0.3), Vector2(RE + 1.25, -1.0), Vector2(RE - 0.1, -1.0)]
		_ext("nervure", j, t * _long_x(0), 0.55, 0.08)
	# dedans : sol, allée, colonne cryogénique et capsules le long du mur
	_revol("sol", [Vector2(RI + 0.2, SOL), Vector2(0, SOL)], 64)
	_cylindre(Vector3(0, -1.0, 0), RI + 0.3, SOL + 1.0)
	_revol("danger", [Vector2(2.75, SOL + 0.015), Vector2(2.45, SOL + 0.015)], 64)
	_revol("cyan", [Vector2(5.0, SOL + 0.015), Vector2(4.93, SOL + 0.015)], 64)
	_revol("clair", [Vector2(1.9, SOL), Vector2(1.85, SOL + 0.5), Vector2(1.5, SOL + 0.8), Vector2(1.3, SOL + 0.8), Vector2(0, SOL + 0.8)], 40)
	_revol("dome", [Vector2(1.15, SOL + 0.8), Vector2(1.15, SOL + 4.0)], 40)
	_revol("clair", [Vector2(0, SOL + 3.95), Vector2(1.3, SOL + 3.95), Vector2(1.45, SOL + 4.15), Vector2(1.4, SOL + 4.5), Vector2(0.9, SOL + 4.8), Vector2(0, SOL + 4.8)], 40)
	_revol("cyan", [Vector2(1.52, SOL + 0.79), Vector2(1.36, SOL + 0.815)], 40)
	_cylindre(Vector3(0, SOL, 0), 1.8, 4.8)
	var g := RandomNumberGenerator.new()
	g.seed = 5
	for i in 15:      # cristal de glace dans la colonne
		var a := i * 2.4
		var b := Vector3(sin(a) * (0.2 + i * 0.035), SOL + 0.8, cos(a) * (0.2 + i * 0.035))
		var hc := lerpf(2.8, 0.7, i / 14.0) * g.randf_range(0.85, 1.1)
		_revol("glace", [Vector2(0.17, 0), Vector2(0.2, hc * 0.72), Vector2(0, hc)], 6, _tr(b, Vector3(cos(a) * (0.05 + i * 0.012), a, -sin(a) * (0.05 + i * 0.012))), 0.0, TAU, true)
	for i in 6:
		var a := [0.75, 1.55, 2.35, 3.14, 3.93, 5.5][i] as float
		var t := Transform3D(Basis(Vector3.UP, a), Vector3.ZERO)
		var q := t * Vector3(0, 0, RI - 0.62)
		_revol("titane", [Vector2(0.62, SOL), Vector2(0.6, SOL + 0.45), Vector2(0.5, SOL + 0.55), Vector2(0, SOL + 0.55)], 24, _tr(Vector3(q.x, 0, q.z)))
		_revol("dome", [Vector2(0.48, SOL + 0.55), Vector2(0.48, SOL + 2.3)], 24, _tr(Vector3(q.x, 0, q.z)))
		for r in 5:
			var hr := [1.5, 1.1, 0.9, 1.25, 0.7][r] as float
			_revol("glace", [Vector2(0.11, 0), Vector2(0.13, hr * 0.75), Vector2(0, hr)], 6, _tr(q * Vector3(1, 0, 1) + Vector3(sin(r * 1.9) * 0.2, SOL + 0.55, cos(r * 1.9) * 0.2), Vector3(cos(r * 1.9) * 0.1, r, -sin(r * 1.9) * 0.1)), 0.0, TAU, true)
		_revol("cyan", [Vector2(0.46, SOL + 0.56), Vector2(0.4, SOL + 0.57)], 24, _tr(Vector3(q.x, 0, q.z)))
		_revol("titane", [Vector2(0, SOL + 2.28), Vector2(0.52, SOL + 2.28), Vector2(0.6, SOL + 2.4), Vector2(0.55, SOL + 2.75), Vector2(0, SOL + 2.85)], 24, _tr(Vector3(q.x, 0, q.z)))
		_cylindre(Vector3(q.x, SOL, q.z), 0.62, 2.85)
		_xbox("blanche", Vector3(1.2, 0.07, 0.07), t * _tr(Vector3(0, SOL + 4.3, RI - 0.02)), 0.01)
	_lumiere(Vector3(0, 5.6, 0), Color("bfe8ff"), 13.0, 2.0)

# ================= couloirs vitrés
func _couloirs() -> void:
	var a := L.x + LX + EP - 0.05
	for e: Array in [[a, -RE + 0.55, true], [RE - 0.3, 11.2, false]]:
		var x0: float = e[0]
		var x1: float = e[1]
		var l := x1 - x0
		var m := (x0 + x1) / 2
		# plancher et soubassement
		var pl := [Vector2(-1.75, SOL), Vector2(1.75, SOL), Vector2(2.1, SOL - 0.1), Vector2(1.6, -0.35), Vector2(-1.6, -0.35), Vector2(-2.1, SOL - 0.1)]
		_ext("titane", pl, _tr(Vector3(m, 0, 0)) * _long_x(0), l, 0.02)
		_xbox("sol", Vector3(l, 0.04, 3.3), _tr(Vector3(m, SOL + 0.0, 0)), 0.005)
		_solide(Vector3(l, 0.9, 3.9), Vector3(m, SOL - 0.45, 0))
		# tube de verre, nervures
		var ax := Transform3D(Basis(Vector3.BACK, -PI / 2), Vector3(m, SOL + 1.0, 0))
		var arc := PI * 0.5 + 0.18
		_revol("dome", [Vector2(2.0, -l / 2), Vector2(2.0, l / 2)], 28, ax * Transform3D(Basis(Vector3.UP, -PI / 2), Vector3.ZERO), -arc, arc)
		var n := maxi(2, roundi(l / 1.3))
		for i in n + 1:
			var y := -l / 2 + l * i / n
			_revol("clair", [Vector2(1.96, y - 0.12), Vector2(2.16, y - 0.09), Vector2(2.16, y + 0.09), Vector2(1.96, y + 0.12), Vector2(1.96, y - 0.12)], 28, ax * Transform3D(Basis(Vector3.UP, -PI / 2), Vector3.ZERO), -arc, arc)
		for s: float in [-1.0, 1.0]:
			_box("orange", Vector3(l - 0.3, 0.06, 0.05), Vector3(m, SOL + 0.35, s * 1.86), Vector3.ZERO, 0.01)
			_solide(Vector3(l, 2.2, 0.3), Vector3(m, SOL + 1.0, s * 2.05))
			_solide(Vector3(l, 0.3, 1.7), Vector3(m, SOL + 2.75, s * 1.25), Vector3(s * 0.72, 0, 0))
		_solide(Vector3(l, 0.3, 1.5), Vector3(m, SOL + 3.15, 0))
		for s: float in [-1.0, 1.0]: _poutre("fonce", Vector3(m, -1.0, s * 1.2), Vector3(m, -0.2, s * 1.2), 0.5, 0.4, 0.4, 0.05)
		if e[2]: _lumiere(Vector3(m, SOL + 2.4, 0), Color("ffd9a0"), 5.0, 0.8)

# ================= module technique (fermé)
func _technique() -> void:
	var c := Vector3(17.6, 0, 0)
	var niv := [[6.7, 5.9, -1.0], [6.7, 5.9, 0.6], [6.4, 5.6, 4.4], [5.2, 4.4, 5.9]]
	_tronc("mur", c, niv, 1.8)
	_solide_tronc(c, niv)
	_tronc("titane", c, [[6.85, 6.05, -1.0], [6.85, 6.05, 0.35], [6.72, 5.92, 0.5]], 1.85)
	_tronc("clair", c + Vector3(0, 5.8, 0), [[4.6, 3.8, 0.0], [4.5, 3.7, 0.25]], 1.2)
	# porte de façade fermée, sous son cadre
	var f := c + Vector3(-1.0, 0, 5.75)
	_ext("clair", [Vector2(-0.6, -1.0), Vector2(0.9, -1.0), Vector2(0.75, 3.3), Vector2(0.35, 3.7), Vector2(-0.6, 3.9)], _tr(f) * _long_x(0), 3.4, 0.14)
	_solide(Vector3(3.4, 4.8, 1.5), f + Vector3(0, 1.4, 0.1))
	_xbox("fonce", Vector3(2.3, 2.7, 0.12), _tr(f + Vector3(0, 1.65, 0.83), Vector3(-0.035, 0, 0)), 0.05)
	_xbox("titane", Vector3(0.06, 2.6, 0.1), _tr(f + Vector3(0, 1.65, 0.88), Vector3(-0.035, 0, 0)), 0.01)
	for s: float in [-1.0, 1.0]: _xbox("vitre", Vector3(0.34, 0.8, 0.06), _tr(f + Vector3(s * 0.55, 2.1, 0.88), Vector3(-0.035, 0, 0)), 0.02)
	_xbox("orange", Vector3(1.6, 0.08, 0.06), _tr(f + Vector3(0, 3.3, 0.8)), 0.01)
	# sas arrondis sur le côté
	for z: float in [-2.6, 1.4]:
		var o := Vector3(c.x + 6.5, 0, z)
		_ext("clair", [Vector2(-0.5, -1.0), Vector2(1.7, -1.0), Vector2(1.7, 2.1), Vector2(1.2, 2.8), Vector2(-0.5, 3.0)], _tr(o) * Transform3D(Basis.IDENTITY, Vector3.ZERO), 2.4, 0.16)
		_solide(Vector3(2.2, 3.9, 2.4), o + Vector3(0.6, 0.95, 0))
		_xbox("fonce", Vector3(0.1, 2.0, 1.5), _tr(o + Vector3(1.7, 1.0, 0)), 0.04)
		_xbox("dore", Vector3(0.06, 0.4, 0.9), _tr(o + Vector3(1.75, 1.55, 0)), 0.02)
	for x: float in [-3.6, 3.4]: _aeration(Vector3(c.x + x, 2.6, 5.76), 1.5, 1.0, Vector3(0, 0.08, 1).normalized())
	for x: float in [-3.0, 0.0, 3.0]: _aeration(Vector3(c.x + x, 2.4, -5.78), 1.7, 1.1, Vector3(0, 0.08, -1).normalized())
	# toit : panneaux solaires à plat et deux orientables
	for x: float in [-2.6, 0.2]:
		_xbox("fonce", Vector3(2.4, 0.1, 3.0), _tr(c + Vector3(x, 6.12, 1.4)), 0.02)
		_xbox("solaire", Vector3(2.25, 0.05, 2.85), _tr(c + Vector3(x, 6.18, 1.4)), 0.01)
	for x: float in [-2.4, 0.8]: _solaire(c + Vector3(x, 6.05, -2.2), 2.2, 1.8, Vector3(0.75, 0.2, 0), 1.3)
	_box("titane", Vector3(1.2, 0.7, 1.6), c + Vector3(3.2, 6.35, -0.6), Vector3.ZERO, 0.1)
	_feu(c + Vector3(4.0, 6.1, 3.0))

# ================= derrière : tour des antennes, silos de refroidissement
func _arriere() -> void:
	var c := Vector3(1.0, 0, -11.4)
	var niv := [[3.9, 2.7, -1.0], [3.9, 2.7, 8.2], [3.3, 2.1, 9.2]]
	_tronc("mur", c, niv, 0.9)
	_solide_tronc(c, niv)
	_tronc("titane", c, [[4.05, 2.85, -1.0], [4.05, 2.85, 0.4], [3.92, 2.72, 0.6]], 0.95)
	for x: float in [-2.3, 2.3]:
		_xbox("fonce", Vector3(1.5, 1.0, 0.14), _tr(c + Vector3(x, 6.6, 2.7)), 0.05)
		_xbox("dore", Vector3(1.25, 0.65, 0.08), _tr(c + Vector3(x, 6.6, 2.78)), 0.03)
		_aeration(c + Vector3(x, 3.4, -2.72), 1.8, 1.4, Vector3.FORWARD)
	# liaison vitrée avec le dôme : le bloc bouche tout l intervalle
	_ext("clair", [Vector2(-9.0, -1.0), Vector2(-6.6, -1.0), Vector2(-6.6, 4.6), Vector2(-7.4, 5.3), Vector2(-9.0, 5.3)], _long_x(1.0), 5.0, 0.12)
	_solide(Vector3(5.0, 6.3, 2.4), Vector3(1.0, 2.15, -7.8))
	_treillis(c + Vector3(1.2, 9.1, 0), 9.0, 1.7)
	_solide(Vector3(1.5, 9.0, 1.5), c + Vector3(1.2, 13.6, 0))
	for i in 3: _box("clair", Vector3(0.32, 1.7, 0.22), c + Vector3(1.2 + sin(i * TAU / 3) * 0.75, 16.6, cos(i * TAU / 3) * 0.75), Vector3(0, i * TAU / 3, 0), 0.05)
	_antenne(c + Vector3(1.2, 18.0, 0), 4.0)
	_parabole(c + Vector3(-1.7, 9.15, 0.2), 1.6, Vector3(-0.6, 0.9, 0.5), 1.5)
	# gaine cuivrée de la tour au module technique
	_coude("cuivre", [c + Vector3(3.6, 5.6, 0.6), c + Vector3(8.6, 5.6, 0.6), c + Vector3(12.2, 5.6, 0.6), Vector3(13.2, 5.6, -7.6), Vector3(13.2, 4.6, -4.8)], 0.3)
	# deux silos jumeaux derrière la salle, soudés à leur dalle
	var s0 := Vector3(-13.4, 0, -10.6)
	for i in 2:
		var p := s0 + Vector3(i * 3.6, 0, 0)
		_revol("clair", [Vector2(1.75, -1.0), Vector2(1.75, 0.2), Vector2(1.55, 0.35), Vector2(1.55, 9.0), Vector2(1.35, 9.9), Vector2(0.8, 10.5), Vector2(0, 10.6)], 36, _tr(p))
		for y: float in [1.6, 4.0, 6.4, 8.8]: _revol("titane", [Vector2(1.54, y - 0.12), Vector2(1.66, y - 0.09), Vector2(1.66, y + 0.09), Vector2(1.54, y + 0.12)], 36, _tr(p))
		_revol("orange", [Vector2(1.565, 7.5), Vector2(1.565, 7.58)], 36, _tr(p))
		_cylindre(p - Vector3.UP, 1.7, 11.4)
		_feu(p + Vector3.UP * 10.65)
		_vapeur(p + Vector3(0.5, 10.3, 0), 0.8)
	_echelle(s0 + Vector3(-0.0, 0, -1.68), 9.6, Vector3.FORWARD)
	_bloc("titane", Vector3(3.6, 3.4, 1.6), s0 + Vector3(1.8, 0.7, 0), 0.1)
	_coude("acier", [s0 + Vector3(0.6, 8.0, 1.3), s0 + Vector3(0.6, 8.0, 2.9), s0 + Vector3(0.6, 6.6, 4.4)], 0.24)

# ---------------- conduites, balises et toit de la salle
func _dehors() -> void:
	# deux grosses conduites qui sortent du mur et plongent dans le sol, entre la baie et le dôme
	for x: float in [-15.7, -14.2]:
		_coude("clair", [Vector3(x, 3.5, 4.2 + (x + 15.7)), Vector3(x, 3.5, 8.6), Vector3(x, -0.6, 8.6)], 0.42)
		_solide(Vector3(0.95, 4.6, 0.95), Vector3(x, 1.6, 8.6))
		_solide(Vector3(0.95, 0.95, 2.4), Vector3(x, 3.5, 7.6))
		_ext("danger", [Vector2(-0.75, -1.0), Vector2(0.75, -1.0), Vector2(0.55, 0.45), Vector2(-0.55, 0.45)], _tr(Vector3(x, 0, 8.6)), 1.3, 0.05)
		_solide(Vector3(1.4, 1.4, 1.3), Vector3(x, -0.25, 8.6))
	# toit
	var y := LH + 0.12
	_box("titane", Vector3(2.6, 0.5, 1.8), L + Vector3(-3.6, y + 0.2, 2.6), Vector3.ZERO, 0.1)
	_box("fonce", Vector3(2.0, 0.12, 1.3), L + Vector3(-3.6, y + 0.48, 2.6), Vector3.ZERO, 0.03)
	_xbox("fonce", Vector3(3.0, 0.1, 2.2), _tr(L + Vector3(3.0, y + 0.05, 2.6)), 0.02)
	_xbox("solaire", Vector3(2.85, 0.05, 2.05), _tr(L + Vector3(3.0, y + 0.11, 2.6)), 0.01)
	_box("clair", Vector3(1.8, 0.7, 2.4), L + Vector3(3.6, y + 0.3, -2.8), Vector3.ZERO, 0.12)
	for i in 3: _antenne(L + Vector3(-1.2 + i * 0.9, y, -3.6 + i * 0.35), 3.4 - i * 0.7, i == 0)
	for p: Vector3 in [Vector3(-4.6, y - 0.05, 4.9), Vector3(4.6, y - 0.05, 4.9)]: _feu(L + p)
	# projecteurs de la baie
	for s: float in [-1.0, 1.0]:
		_xbox("fonce", Vector3(0.6, 0.4, 0.5), _face(0) * _tr(Vector3(s * 2.0, SOL + 5.55, EP + 0.55), Vector3(0.5, 0, 0)), 0.06)
		_xbox("phare", Vector3(0.46, 0.28, 0.04), _face(0) * _tr(Vector3(s * 2.0, SOL + 5.42, EP + 0.79), Vector3(0.5, 0, 0)), 0.02)
	_lumiere(_face(0) * Vector3(0, 4.2, 4.0), Color("ffe0b0"), 9.0, 1.4)

# ================= pièces mobiles : vantaux de la chambre, plateau, bras du pont roulant
func _part_mobile(nom: String, dessin: Callable, parent: Node3D, p: Vector3) -> Node3D:
	var cle := "labo:" + nom
	if not _faits.has(cle):
		_st = {}
		_petit = false
		dessin.call()
		_faits[cle] = _mesh()
	var mi := MeshInstance3D.new()
	mi.mesh = _faits[cle]
	mi.layers |= BuildingSkin.LAYER
	mi.position = p
	parent.add_child(mi)
	return mi

func _mobiles() -> void:
	for s: float in [-1.0, 1.0]:
		_vantaux.append(_part_mobile("vantail%d" % int(s), func() -> void:
			_box("titane", Vector3(2.02, 4.2, 0.3), Vector3.ZERO, Vector3.ZERO, 0.04)
			for y: float in [-1.35, 0.0, 1.35]: _box("clair", Vector3(1.5, 0.95, 0.12), Vector3(s * 0.08, y, 0.18), Vector3.ZERO, 0.08)
			_box("danger", Vector3(0.18, 4.1, 0.06), Vector3(-s * 0.9, 0, 0.17), Vector3.ZERO, 0.01)
			_cyl("fonce", Vector3(-s * 0.98, 0, 0.1), Vector3(-s * 0.98, 0, 0.26), 0.5, 24)
			_box("orange", Vector3(0.6, 0.07, 0.05), Vector3(s * 0.15, 0.62, 0.17), Vector3.ZERO, 0.01), self, L + Vector3(s * 1.01, VY, -LZ - 0.32)))
	# plateau élévateur : ciseaux, table, berceau de la boîte
	plateau = Node3D.new()
	plateau.position = L + Vector3(0, SOL, -LZ - 1.35)
	add_child(plateau)
	_part_mobile("plateau", func() -> void:
		_box("fonce", Vector3(1.7, 0.16, 1.9), Vector3(0, 0.1, 0), Vector3.ZERO, 0.04)
		for x: float in [-0.68, 0.68]:
			for d: float in [-1.0, 1.0]: _poutre("jaune", Vector3(x, 0.2, -0.75 * d), Vector3(x, 0.95, 0.75 * d), 0.12, 0.12, 0.07, 0.02)
		_cyl("acier", Vector3(-0.75, 0.57, 0), Vector3(0.75, 0.57, 0), 0.06, 12)
		_box("titane", Vector3(1.8, 0.14, 2.0), Vector3(0, 1.04, 0), Vector3.ZERO, 0.04)
		for x: float in [-0.86, 0.86]: _box("danger", Vector3(0.1, 0.16, 1.98), Vector3(x, 1.05, 0), Vector3.ZERO, 0.01)
		for x: float in [-0.52, 0.52]: _box("clair", Vector3(0.16, 0.3, 0.7), Vector3(x, 1.22, 0), Vector3.ZERO, 0.04)
		_box("or", Vector3(0.8, 0.03, 0.5), Vector3(0, 1.12, 0), Vector3.ZERO, 0.005), plateau, Vector3.ZERO)
	var b := AnimatableBody3D.new()
	b.collision_layer = 1
	b.collision_mask = 0
	b.sync_to_physics = false
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = Vector3(1.8, 1.15, 2.0)
	cs.shape = sh
	cs.position.y = 0.58
	b.add_child(cs)
	plateau.add_child(b)
	# fond doré de la chambre : visible quand les vantaux s écartent
	_part_mobile("fond", func() -> void:
		var ax := Transform3D(Basis(Vector3.RIGHT, -PI / 2), Vector3.ZERO)
		_revol("dedans", [Vector2(2.0, 0.0), Vector2(2.0, 1.75)].map(func(p: Vector2) -> Vector2: return Vector2(p.x, 1.75 - p.y)), 8, ax * Transform3D(Basis(Vector3.UP, PI / 8), Vector3.ZERO), 0.0, TAU, true)
		_box("or", Vector3(4.2, 4.2, 0.05), Vector3(0, 0, 0.02), Vector3.ZERO, 0.005)
		for x: float in [-1.2, 0.0, 1.2]: _box("fonce", Vector3(0.14, 4.0, 0.12), Vector3(x, 0, 0.08), Vector3.ZERO, 0.02), self, L + Vector3(0, VY, -LZ - 0.72))
	_froid = OmniLight3D.new()
	_froid.light_color = Color("ffc878")
	_froid.omni_range = 7.0
	_froid.light_energy = 0.0
	_froid.position = L + Vector3(0, VY + 0.8, -LZ + 0.6)
	add_child(_froid)
	# bras articulé pendu au pont roulant
	_bras = Node3D.new()
	_bras.position = L + Vector3(-2.6, LH - 0.95, -1.3)
	add_child(_bras)
	_part_mobile("bras", func() -> void:
		_box("fonce", Vector3(1.3, 0.4, 1.7), Vector3(0, 0, 0), Vector3.ZERO, 0.08)
		_cyl("titane", Vector3(0, -0.15, 0), Vector3(0, -0.6, 0), 0.3, 24)
		var p0 := Vector3(0, -0.7, 0)
		var p1 := Vector3(0.55, -1.35, 0)
		var p2 := Vector3(0.1, -2.05, 0)
		_poutre("jaune", p0, p1, 0.3, 0.24, 0.24, 0.05)
		_poutre("jaune", p1, p2, 0.24, 0.16, 0.2, 0.04)
		for e: Array in [[p0, 0.2], [p1, 0.18], [p2, 0.13]]: _cyl("fonce", e[0] - Vector3(0, 0, 0.2), e[0] + Vector3(0, 0, 0.2), e[1], 20)
		_cyl("acier", p2, p2 - Vector3(0, 0.3, 0), 0.07, 12)
		for i in 3:
			var a := i * TAU / 3
			_poutre("titane", p2 + Vector3(0, -0.28, 0), p2 + Vector3(sin(a) * 0.2, -0.55, cos(a) * 0.2), 0.07, 0.04, 0.06, 0.01), _bras, Vector3.ZERO)

# le bon code : les vantaux s écartent, la lumière dorée sort, puis le plateau avance avec la boîte
func ouvre(vite := false) -> void:
	var k := 0.01 if vite else 1.0
	var tw := create_tween().set_parallel()
	for i in 2: tw.tween_property(_vantaux[i], "position:x", L.x + (-3.5 if i == 0 else 3.5), 1.6 * k).set_trans(Tween.TRANS_SINE).set_delay(0.5 * k)
	tw.tween_property(_froid, "light_energy", 2.6, 1.0 * k).set_delay(0.7 * k)
	tw.tween_property(plateau, "position:z", L.z - LZ + 1.75, 2.0 * k).set_trans(Tween.TRANS_SINE).set_delay(1.8 * k)
	tw.chain().tween_callback(func() -> void: sorti = true)
	if not vite: Sfx.at("door", plateau.global_position + Vector3.UP * 2.0, 3.0, 0.75, 10.0)

func _process(dt: float) -> void:
	super(dt)
	if _bras:
		_bras.position.x = L.x - 1.6 + sin(_t * 0.22) * 2.6
		_bras.rotation.y = sin(_t * 0.37) * 1.2

# ================= chemin à pied des robots : graphe des portes et des coins, dans le repère du bâtiment vu de dessus (x, z)
const MURS := [Rect2(-28.0, -7.6, 1.2, 6.0), Rect2(-28.0, 1.6, 1.2, 6.0), Rect2(-28.0, 6.5, 5.4, 1.2), Rect2(-17.4, 6.5, 5.4, 1.2), Rect2(-29.0, 1.5, 1.2, 0.8), Rect2(-29.0, -2.3, 1.2, 0.8),
	Rect2(-23.3, 7.5, 0.8, 1.6), Rect2(-17.5, 7.5, 0.8, 1.6), Rect2(-28.0, -12.6, 16.0, 6.1), Rect2(-13.2, -7.6, 1.2, 5.9), Rect2(-13.2, 1.7, 1.2, 5.9), Rect2(-12.2, 1.7, 6.0, 0.7), Rect2(-12.2, -2.4, 6.0, 0.7),
	Rect2(-16.6, 7.0, 3.2, 2.6), Rect2(-7.0, 2.0, 1.6, 5.0), Rect2(-7.0, -7.0, 1.6, 5.0), Rect2(-7.0, 5.3, 5.5, 1.8), Rect2(1.5, 5.3, 5.5, 1.8), Rect2(5.4, -7.0, 2.4, 14.0), Rect2(-7.0, -9.0, 14.0, 3.0),
	Rect2(-2.2, 7.0, 0.8, 2.0), Rect2(1.4, 7.0, 0.8, 2.0), Rect2(7.0, -6.2, 19.6, 13.0), Rect2(-15.4, -12.6, 7.6, 4.0), Rect2(-3.2, -14.4, 8.4, 6.0), Rect2(-1.8, -1.8, 3.6, 3.6), Rect2(-20.7, -0.2, 1.4, 1.2), Rect2(-21.2, -6.6, 2.4, 2.9)]
const NOEUDS := [Vector2(-20, 14.5), Vector2(-20, 10.0), Vector2(-20, 5.0), Vector2(-23.5, 1.5), Vector2(-16.5, 1.5), Vector2(-23.5, -1.0), Vector2(-16.5, -1.0), Vector2(-25.5, 0), Vector2(-32.5, 0), Vector2(-14.6, 0), Vector2(-9.6, 0), Vector2(-4.0, 0),
	Vector2(-2.9, 2.9), Vector2(2.9, 2.9), Vector2(-2.9, -2.9), Vector2(2.9, -2.9), Vector2(0, 4.0), Vector2(0, 8.0), Vector2(0, 13.5), Vector2(-32, 13), Vector2(-32, -16.5), Vector2(-9.5, 11.5), Vector2(-6.0, -17.0), Vector2(29.5, -17.0), Vector2(29.5, 13.0), Vector2(8.5, 12.0)]
static var _d := []

static func _voit(a: Vector2, b: Vector2) -> bool:
	for m: Rect2 in MURS:
		var g := m.grow(0.55)
		if g.has_point(a) or g.has_point(b):
			if m.grow(0.1).has_point(b) or m.grow(0.1).has_point(a): continue
			g = m.grow(0.1)
		if not _libre(a, b, g): return false
	return true

static func _graphe() -> void:
	var n := NOEUDS.size()
	for i in n:
		_d.append([])
		for j in n: _d[i].append(NOEUDS[i].distance_to(NOEUDS[j]) if _voit(NOEUDS[i], NOEUDS[j]) else INF)
	for k in n:
		for i in n:
			for j in n: _d[i][j] = minf(_d[i][j], _d[i][k] + _d[k][j])

static func carte(v: Vector2) -> Vector2: return Mars.LABO + Vector2(-v.y, v.x)
static func local(v: Vector2) -> Vector2: return Vector2(v.y - Mars.LABO.y, Mars.LABO.x - v.x)

static func chemin(p0: Vector2, but0: Vector2) -> Vector2:
	var p := local(p0)
	var but := local(but0)
	if _libre(p, but, Rect2(-31, -15.5, 59, 28)): return but0
	if _voit(p, but): return but0
	if _d.is_empty(): _graphe()
	var fin := []
	for j in NOEUDS.size():
		if _voit(NOEUDS[j], but): fin.append(j)
	var mieux := INF
	var w := but
	for i in NOEUDS.size():
		var q: Vector2 = NOEUDS[i]
		if q.distance_to(p) < 0.9 or not _voit(p, q): continue
		for j: int in fin:
			var l: float = p.distance_to(q) + _d[i][j] + q.distance_to(but) * 0.0 + NOEUDS[j].distance_to(but)
			if l < mieux:
				mieux = l
				w = q
	return carte(w)
