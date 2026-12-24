class_name StationSalles
extends StationOrbitale
# Intérieur de la station où l on marche et se bat (mission 2). Une instance par lieu :
#   lieu = "quai"  : l extérieur du sas posé au bord du quai d amarrage, la rambarde et le fret (origine = centre du quai)
#   lieu = "usine" : le même sas, puis le hall de l usine de robots
# Le sas est au même endroit dans les deux : on passe de l un à l autre porte fermée, sans rien voir.
# L usine : sol en y = F, elle s étend de z = Z0 vers -Z. Au rez de chaussée deux chaînes de montage ; à 6 m une passerelle en boucle.

const F := 1.0             # hauteur du plancher
const SAS := -41.0         # z du milieu du sas
const Z0 := -45.5          # mur sud du hall
const L := 24.0            # demi-largeur du hall
const P := 66.0            # profondeur
const H := 17.0
const Y1 := 6.0            # passerelles
const VOLETS := [-15.5, 15.5]     # x des deux sorties de robots, au fond

var lieu := "usine"
var porte_ext: SlideDoor
var porte_int: SlideDoor
var porte_nord: SlideDoor
var volets: Array[SlideDoor] = []
var generateurs: Array[Dictionary] = []      # {p, coeur, lampe}
var courant := [0.0, 0.0, 0.0]               # par tiers du hall : 0 éteint, 1 allumé
var _lampes: Array = [[], [], []]
var _mlampe: Array[StandardMaterial3D] = []
var _secours: Array[OmniLight3D] = []
var _bras: Array[Dictionary] = []
var _pieces: Array[Dictionary] = []
static var _mu := {}
var _rep := Transform3D.IDENTITY             # repère où l on construit : permet de poser une pièce de biais
var _sortie := Transform3D.IDENTITY          # où est placé le sas de sortie (même plan que celui d entrée)
var sortie_ext: SlideDoor
var sortie_int: SlideDoor

# tout ce qui est construit passe par ce repère : faces, collisions, lampes, portes
func _tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, na: Vector3, nb: Vector3, nc: Vector3, edge := 0.0) -> void:
	var m := _rep.basis
	super(st, _rep * a, _rep * b, _rep * c, m * na, m * nb, m * nc, edge)

func _cylindre(c: Vector3, r: float, h: float) -> void: super(_rep * c, r, h)      # le repère ne fait que tourner autour de Y

func _lumiere(p: Vector3, c: Color, portee_l: float, e := 1.5) -> void: super(_rep * p, c, portee_l, e)

func _projo(p: Vector3, vers: Vector3, long: float, angle: float, e: float, c := CHAUD) -> SpotLight3D:
	return super(_rep * p, _rep * vers, long, angle, e, c)

func _bouclier(p: Vector3) -> void: ShieldStation.place(self, _rep * p)

func _omni(p: Vector3, c: Color, r: float, e: float) -> OmniLight3D:
	var o := OmniLight3D.new()
	o.position = _rep * p
	o.light_color = c
	o.omni_range = r
	o.light_energy = e
	add_child(o)
	return o

func _sas_sortie(t: Transform3D) -> void:
	_sortie = t
	_rep = t
	var d := _sas()
	_rep = Transform3D.IDENTITY
	sortie_ext = d[0]
	sortie_int = d[1]

# les autres lieux (station_anneau, station_poste, station_reacteur) remplacent ces deux fonctions
func _corps() -> void:
	if lieu == "quai": _dehors()
	else: _hall()

func _apres() -> void:
	if lieu == "usine":
		_mecanique()
		_eclaire()

func _init(l := "usine") -> void:
	lieu = l
	variante = l

func _ready() -> void:
	portee = 220.0
	collision_layer = 1
	for i in 3:
		var m := StandardMaterial3D.new()
		m.albedo_color = Color("e6f2ff")
		m.emission_enabled = true
		m.emission = Color("e2f0ff")
		m.emission_energy_multiplier = 0.02
		_mlampe.append(m)
	var d := _sas()
	porte_ext = d[0]
	porte_int = d[1]
	_corps()
	var g := _finish()
	for i in g.mesh.get_surface_count():      # chaque tiers du hall a ses propres lampes
		for j in 3:
			if g.mesh.surface_get_material(i) == _mat("rampe%d" % j): g.set_surface_override_material(i, _mlampe[j])
	_verre_a_part()
	_apres()

# ------------------------------------------------------------ matières : les tôles de la station, à l échelle d un robot
func _mat(k: String) -> Material:
	if not _mu.has(k): _mu[k] = _fait_mat(k)
	return _mu[k]

func _fait_mat(k: String) -> Material:
	match k:
		"mur": return _tole("7d8187", Vector2(5.0, 3.4), 0.45, 0.48, 0.0, 0.8)
		"sol": return _tole("4a4e54", Vector2(3.0, 3.0), 0.6, 0.42, 0.0, 0.7)
		"coque": return _tole("8b8f94", Vector2(6.0, 4.0), 0.5, 0.45, 0.0, 0.8)
		"clair": return _tole("b0b2b2", Vector2(2.6, 1.8), 0.4, 0.42, 0.0, 0.5)
		"titane": return _tole("5d6268", Vector2(2.4, 1.6), 0.7, 0.38, 0.0, 0.7)
		"fonce": return _tole("30343a", Vector2(2.2, 1.6), 0.6, 0.42, 0.0, 0.7)
		"nervure": return _tole("70757b", Vector2(3.0, 0.9), 0.6, 0.42, 0.0, 0.7)
		"rouge_p": return _tole("8a2f1e", Vector2(2.4, 1.8), 0.3, 0.48, 0.0, 0.5)
		"orange_p": return _tole("a5602a", Vector2(2.4, 1.8), 0.3, 0.48, 0.0, 0.5)
		"danger": return _panneau("d99a1e", Vector2(0.62, 1), 0.1, 0.55, 0.0, 1, "17181a", 0.8, 0.2)
		"grille": return _panneau("7a7e84", Vector2(0.16, 0.16), 0.7, 0.45, 0.0, 3, "0c0d0f", 0.5, 0.2)
		"feu": return _lampe("us_feu", Color("ff7a22"), 5.0)
		"secours": return _lampe("us_secours", Color("ff9a3c"), 4.0)
		"temoin": return _lampe("us_temoin", Color("ffc27a"), 1.6)
		"rampe0", "rampe1", "rampe2": return _uni("cfd8e0")
		"pupitre": return _piece(Vector3(4.0, 3.2, 4.0), 1.2, 2.0)
	return super(k)

# tout est solide, pour les robots, les tirs, la caméra et la carte de navigation ; les petites pièces ont leurs boîtes
func _dur(cle: String) -> void:
	if not _durs.has(cle): _durs[cle] = (_faits[cle] as Mesh).create_trimesh_shape()
	if _durs[cle] == null: return
	var cs := CollisionShape3D.new()
	cs.shape = _durs[cle]
	add_child(cs)

func _solide(s: Vector3, p: Vector3, rot := Vector3.ZERO) -> void:
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = s
	cs.shape = bs
	cs.transform = _rep * _tr(p, rot)
	add_child(cs)

static func at(x: float, y: float, z: float) -> Vector3: return Vector3(x, F + y, Z0 - z)      # z = profondeur dans le hall

func _b(k: String, s: Vector3, x: float, y: float, z: float, bis := 0.06, rot := Vector3.ZERO) -> void:
	_xbox(k, s, _tr(at(x, y, z), rot), bis)

# rambarde qu on ne traverse pas
func _rambarde(a: Vector3, b: Vector3) -> void:
	_garde([a, b], 1.1)
	var d := b - a
	_solide(Vector3(0.12, 1.15, d.length()), (a + b) / 2 + Vector3.UP * 0.57, Basis.looking_at(d.normalized(), Vector3.UP).get_euler())

# ------------------------------------------------------------ le sas (commun)
func _sas() -> Array:
	var z := SAS
	var hw := 4.0
	var hp := 4.5      # demi-longueur
	_box("sol", Vector3(hw * 2, 0.6, hp * 2), Vector3(0, F - 0.3, z), Vector3.ZERO, 0.02)
	for s: float in [-1.0, 1.0]:
		_ext("mur", [Vector2(hw, F - 1.4), Vector2(hw + 1.2, F - 1.4), Vector2(hw + 1.2, F + 3.4), Vector2(hw - 0.4, F + 5.0), Vector2(hw - 1.4, F + 5.0), Vector2(hw - 1.4, F + 4.4), Vector2(hw, F + 3.0)].map(func(p: Vector2) -> Vector2: return Vector2(p.x * s, p.y)), _tr(Vector3(0, 0, z)), hp * 2, 0.06)
		for i in 3:
			var c := z + (i - 1) * 3.0
			_box("titane", Vector3(0.36, 3.0, 0.5), Vector3(s * (hw - 0.12), F + 1.5, c), Vector3.ZERO, 0.06)
			_box("titane", Vector3(0.36, 1.9, 0.5), Vector3(s * (hw - 0.72), F + 3.68, c), Vector3(0, 0, s * 0.76), 0.06)
			if i < 2:
				_box("temoin", Vector3(0.05, 0.12, 1.8), Vector3(s * (hw - 0.03), F + 2.3, c + 1.5), Vector3.ZERO, 0.01)
				_box("fonce", Vector3(0.24, 1.0, 1.9), Vector3(s * (hw - 0.08), F + 0.9, c + 1.5), Vector3.ZERO, 0.05)
				_coude("acier", [Vector3(s * (hw - 0.3), F + 0.2, c + 0.4), Vector3(s * (hw - 0.3), F + 0.2, c + 2.6)], 0.09)
		_box("danger", Vector3(0.3, 0.02, hp * 2 - 0.6), Vector3(s * (hw - 0.8), F + 0.012, z), Vector3.ZERO, 0.005)
	_box("fonce", Vector3(hw * 2 - 2.4, 0.5, hp * 2), Vector3(0, F + 4.75, z), Vector3.ZERO, 0.05)
	_box("temoin", Vector3(1.1, 0.06, 4.6), Vector3(0, F + 4.47, z), Vector3.ZERO, 0.01)
	_box("grille", Vector3(2.4, 0.03, hp * 2 - 1.2), Vector3(0, F + 0.012, z), Vector3.ZERO, 0.005)
	for e: float in [hp, -hp]: _cadre(Vector3(0, F, z + e - signf(e) * 0.35), hw, 3.6, 3.6, 0.7)
	_lumiere(Vector3(0, F + 3.8, z + 2.0), CHAUD, 9.0, 1.6)
	_lumiere(Vector3(0, F + 3.8, z - 2.2), CHAUD, 9.0, 1.6)
	return [_porte(Vector3(0, F, z + hp - 0.35), 3.6, 3.6), _porte(Vector3(0, F, z - hp + 0.35), 3.6, 3.6)]

func _porte(p: Vector3, l: float, h: float) -> SlideDoor:
	var d := SlideDoor.make(self, _rep * p, Vector3(l, h, 0.3), h + 0.1, _mat("titane"), _mat("danger"), false, Vector3.UP)
	d.basis = _rep.basis
	d.locked = true
	return d

# mur percé d une porte (l x h), avec son encadrement
func _cadre(p: Vector3, hw: float, l: float, h: float, e: float) -> void:
	for s: float in [-1.0, 1.0]:
		_box("mur", Vector3(hw - l / 2, 5.0, e), p + Vector3(s * (hw + l / 2) / 2, 2.5, 0), Vector3.ZERO, 0.03)
		_box("rouge_p", Vector3(0.4, h + 0.4, e + 0.3), p + Vector3(s * (l / 2 + 0.2), (h + 0.4) / 2, 0), Vector3.ZERO, 0.08)
	_box("mur", Vector3(l, 5.0 - h, e), p + Vector3(0, (5.0 + h) / 2, 0), Vector3.ZERO, 0.03)
	_box("rouge_p", Vector3(l + 0.8, 0.45, e + 0.3), p + Vector3(0, h + 0.2, 0), Vector3.ZERO, 0.08)
	for s: float in [-1.0, 1.0]: _box("temoin", Vector3(1.6, 0.08, 0.06), p + Vector3(0, h + 0.2, s * (e / 2 + 0.17)), Vector3.ZERO, 0.01)

# ------------------------------------------------------------ dehors : façade du sas, rampe, rambarde, fret
func _dehors() -> void:
	var zf := SAS + 4.5      # façade, à -36.5
	_ext("titane", [Vector2(zf + 0.05, -0.3), Vector2(zf + 5.0, -0.3), Vector2(zf + 5.0, 0.01), Vector2(zf + 0.05, F)], _long_x(0), 5.0, 0.03)
	for s: float in [-1.0, 1.0]:
		_ext("clair", [Vector2(zf - 9.0, -1.0), Vector2(zf + 1.4, -1.0), Vector2(zf + 1.0, 4.6), Vector2(zf - 0.2, 7.0), Vector2(zf - 9.0, 7.0)], _long_x(s * 5.6), 1.0, 0.15)
		_box("danger", Vector3(0.9, 1.0, 0.05), Vector3(s * 5.6, 1.6, zf + 1.24), Vector3(-0.07, 0, 0), 0.01)
		_box("chaud", Vector3(0.7, 0.16, 0.06), Vector3(s * 5.6, 4.0, zf + 1.08), Vector3(-0.07, 0, 0), 0.01)
	_box("coque", Vector3(10.6, 1.2, 9.2), Vector3(0, F + 5.55, SAS), Vector3.ZERO, 0.2)
	_box("rouge_p", Vector3(9.6, 1.0, 0.5), Vector3(0, F + 5.4, zf + 0.35), Vector3.ZERO, 0.12)
	for i in 5: _box("nervure", Vector3(9.8, 0.3, 0.5), Vector3(0, F + 6.25, zf - 1.0 - i * 1.7), Vector3.ZERO, 0.06)
	_projo(Vector3(0, F + 5.2, zf + 1.6), Vector3(0, 0, zf + 7.0), 18.0, 55.0, 9.0)
	# le plateau du quai, et sa rambarde ouverte seulement devant le sas
	var cs := CollisionShape3D.new()
	var cy := CylinderShape3D.new()
	cy.radius = 35.5
	cy.height = 4.0
	cs.shape = cy
	cs.position.y = -2.0
	add_child(cs)
	var n := 48
	var pt := func(i: int) -> Vector3: return Vector3(sin(i * TAU / n) * 34.2, 0, cos(i * TAU / n) * 34.2)
	for i in n:
		var a: Vector3 = pt.call(i)
		var b: Vector3 = pt.call(i + 1)
		if absf((a.x + b.x) / 2) < 5.6 and a.z < 0: continue
		_rambarde(a, b)
	for s: float in [-1.0, 1.0]: _rambarde(Vector3(s * 6.4, 0, -33.6), Vector3(s * 6.4, 0, zf + 1.2))
	# fret : conteneurs arrimés, rangés autour des zones marquées ; ils servent d abri
	for e: Array in [[-13.5, -21.0, 0.3, 0, 1], [-17.0, -17.5, 0.3, 2, 0], [14.5, -22.0, -0.5, 1, 1], [22.0, -5.0, 1.5, 0, 0], [24.5, 4.0, 1.5, 2, 1], [-24.0, 3.0, 1.7, 1, 0], [6.5, -14.0, 1.2, 2, 0], [-7.0, 19.0, 0.2, 0, 0], [9.0, 22.0, -0.3, 1, 1]]:
		_conteneur(Vector3(e[0], 0, e[1]), e[2], ["orange_p", "clair", "rouge_p"][e[3]])
		if e[4]: _conteneur(Vector3(e[0], 2.5, e[1]), e[2] + 0.05, ["clair", "titane", "orange_p"][e[3]])
	# bornes de carburant, tuyaux vers la navette
	for s: float in [-1.0, 1.0]:
		var p := Vector3(s * 26.0, 0, -15.0)
		_revol("fonce", [Vector2(1.5, 0), Vector2(1.5, 0.3), Vector2(1.2, 0.5), Vector2(1.1, 2.6), Vector2(0.8, 3.0), Vector2(0, 3.0)], 24, _tr(p))
		for y: float in [0.9, 1.7]: _revol("orange_p", [Vector2(1.22, y - 0.12), Vector2(1.3, y - 0.08), Vector2(1.28, y + 0.08), Vector2(1.18, y + 0.12)], 24, _tr(p))
		_tube("cable", [p + Vector3(-s, 0.6, 0.6), p + Vector3(-s * 3, 0.16, 2.0), p + Vector3(-s * 7, 0.16, 6.0), Vector3(s * 14.0, 0.16, -8.0)], 0.16, 10)

func _conteneur(p: Vector3, cap: float, k: String) -> void:
	var t := _tr(p, Vector3(0, cap, 0))
	var s := Vector3(6.0, 2.5, 2.5)
	_xbox(k, s - Vector3(0.16, 0.2, 0.16), t.translated_local(Vector3(0, s.y / 2, 0)), 0.05)
	for x: float in [-1.0, 1.0]:
		for z: float in [-1.0, 1.0]:
			_xbox("fonce", Vector3(0.24, s.y, 0.24), t.translated_local(Vector3(x * (s.x / 2 - 0.12), s.y / 2, z * (s.z / 2 - 0.12))), 0.04)
			for y: float in [0.12, s.y - 0.12]: _xbox("titane", Vector3(0.34, 0.24, 0.34), t.translated_local(Vector3(x * (s.x / 2 - 0.14), y, z * (s.z / 2 - 0.14))), 0.05)
	for z: float in [-1.0, 1.0]:
		for y: float in [0.1, s.y - 0.1]: _xbox("fonce", Vector3(s.x - 0.4, 0.2, 0.2), t.translated_local(Vector3(0, y, z * (s.z / 2 - 0.1))), 0.03)
		for i in 9: _xbox(k, Vector3(0.24, s.y - 0.5, 0.12), t.translated_local(Vector3(-2.4 + i * 0.6, s.y / 2, z * (s.z / 2 - 0.05))), 0.04)
	for x: float in [-0.28, 0.28]:
		_xbox("acier", Vector3(0.06, s.y - 0.4, 0.06), t.translated_local(Vector3(s.x / 2 - 0.02, s.y / 2, x)), 0.01)
		_xbox("fonce", Vector3(0.1, 0.12, 0.34), t.translated_local(Vector3(s.x / 2, 1.1, x)), 0.02)

# ------------------------------------------------------------ le hall de l usine
func _hall() -> void:
	var m := P / 2
	_b("sol", Vector3(L * 2 + 2, 1.0, P + 2), 0, -0.5, m, 0.02)
	_b("fonce", Vector3(L * 2 + 2, 0.8, P + 2), 0, H + 0.4, m, 0.02)
	# murs : ouest plein, est avec la grande baie, sud avec le sas, nord avec la porte de l anneau et deux sorties de robots
	_b("mur", Vector3(1.0, H, P), -L - 0.5, H / 2, m, 0.02)
	_b("mur", Vector3(1.0, Y1 + 1.6, P), L + 0.5, (Y1 + 1.6) / 2, m, 0.02)
	_b("mur", Vector3(1.0, H - 14.6, P), L + 0.5, (H + 14.6) / 2, m, 0.02)
	for z: float in [4.0, P - 4.0]: _b("mur", Vector3(1.0, 7.0, 8.0), L + 0.5, 11.1, z, 0.02)
	for s: float in [-1.0, 1.0]: _b("mur", Vector3(L - 3.4, H, 1.0), s * (L + 3.4) / 2, H / 2, -0.5, 0.02)
	_b("mur", Vector3(7.0, H - 4.6, 1.0), 0, (H + 4.6) / 2, -0.5, 0.02)
	for x: Array in [[-L, -17.6], [-13.4, -3.0], [3.0, 13.4], [17.6, L]]: _b("mur", Vector3(x[1] - x[0], H, 1.0), (x[0] + x[1]) / 2, H / 2, P + 0.5, 0.02)
	_b("mur", Vector3(6.0, H - 5.4, 1.0), 0, (H + 5.4) / 2, P + 0.5, 0.02)
	for x: float in VOLETS: _b("mur", Vector3(4.2, H - 4.0, 1.0), x, (H + 4.0) / 2, P + 0.5, 0.02)
	# piliers, contrefiches, fermes du toit
	for i in 9:
		var z := 1.0 + i * (P - 2.0) / 8.0
		for s: float in [-1.0, 1.0]:
			if s > 0 and i in [0, 8] or s < 0: _b("titane", Vector3(1.0, H, 1.2), s * (L - 0.4), H / 2, z, 0.1)
			else:
				_b("titane", Vector3(1.0, 7.6, 1.2), s * (L - 0.4), 3.8, z, 0.1)
				_b("titane", Vector3(0.7, 7.4, 0.6), s * (L - 0.1), 11.1, z, 0.08)
			_poutre("titane", at(s * (L - 0.4), H - 5.5, z), at(s * (L - 6.0), H - 1.6, z), 0.7, 0.5, 0.6, 0.06)
		_b("nervure", Vector3(L * 2, 0.6, 0.7), 0, H - 0.4, z, 0.05)
		_b("nervure", Vector3(L * 2 - 11.0, 0.4, 0.5), 0, H - 2.2, z, 0.05)
		var av := _petit
		_petit = true
		for j in 12: _cyl("titane", at(-18.0 + j * 3.0, H - (0.6 if j % 2 else 2.1), z), at(-15.0 + j * 3.0, H - (2.1 if j % 2 else 0.6), z), 0.11, 8)
		_petit = av
	# la grande baie : verre, montants et traverse
	for i in 15: _b("clair", Vector3(0.5, 7.2, 0.3), L + 0.3, 11.1, 8.0 + i * (P - 16.0) / 14.0, 0.06)
	for y: float in [7.7, 11.1, 14.5]: _b("clair", Vector3(0.7, 0.35, P - 15.0), L + 0.3, y, m, 0.06)
	_passerelles()
	_chaines()
	_murs()
	# porte de l anneau, au fond
	_cadre(at(0, 0, P + 0.4), 3.0, 5.4, 4.6, 0.9)
	_b("rouge_p", Vector3(9.0, 1.2, 1.2), 0, 6.2, P - 0.2, 0.2)
	_b("clair", Vector3(1.2, 6.8, 1.4), -3.9, 3.4, P - 0.2, 0.2)
	_b("clair", Vector3(1.2, 6.8, 1.4), 3.9, 3.4, P - 0.2, 0.2)
	porte_nord = _porte(at(0, 0, P + 0.4), 5.4, 4.6)
	_b("sol", Vector3(8.0, 0.6, 9.0), 0, -0.3, P + 5.4, 0.02)
	for s: float in [-1.0, 1.0]: _b("mur", Vector3(1.0, 6.0, 9.0), s * 4.4, 3.0, P + 5.4, 0.03)
	_b("fonce", Vector3(9.0, 0.6, 9.0), 0, 5.6, P + 5.4, 0.03)
	_b("fonce", Vector3(9.0, 0.7, 0.6), 0, 5.3, P + 9.9, 0.03)
	_sas_sortie(_tr(Vector3(0, 0, Z0 - P - 9.9 + 36.5)))      # le sas qui mène à l anneau
	for i in 3: _b("temoin", Vector3(5.0, 0.12, 0.3), 0, 5.26, P + 2.6 + i * 2.8, 0.02)
	_lumiere(at(0, 4.2, P + 5.4), Color("dcebff"), 13.0, 4.0)
	# sorties des robots : réduits fermés par un volet
	for x: float in VOLETS:
		_b("sol", Vector3(5.4, 0.6, 8.0), x, -0.3, P + 4.9, 0.02)
		for s: float in [-1.0, 1.0]:
			_b("mur", Vector3(0.6, 4.6, 8.0), x + s * 2.6, 2.3, P + 4.9, 0.03)
			_b("orange_p", Vector3(0.4, 4.2, 1.3), x + s * 2.1, 2.1, P + 0.4, 0.08)
		_b("fonce", Vector3(5.8, 0.6, 8.0), x, 4.3, P + 4.9, 0.03)
		_b("fonce", Vector3(5.8, 4.6, 0.6), x, 2.3, P + 9.0, 0.03)
		_b("orange_p", Vector3(4.6, 0.5, 1.3), x, 4.2, P + 0.4, 0.08)
		_b("secours", Vector3(2.4, 0.1, 0.06), x, 4.2, P - 0.28, 0.01)
		_b("danger", Vector3(3.8, 0.02, 1.4), x, 0.012, P - 0.9, 0.005)
		_lumiere(at(x, 3.4, P + 4.4), Color("ff9a4a"), 7.0, 2.5)
		volets.append(_porte(at(x, 0, P + 0.4), 3.8, 4.0))

func _passerelles() -> void:
	var y := Y1 - 0.1
	_b("grille", Vector3(4.6, 0.2, 60.0), -L + 2.8, y, 32.0, 0.03)
	_b("grille", Vector3(4.6, 0.2, 60.0), L - 2.8, y, 32.0, 0.03)
	_b("grille", Vector3(L * 2 - 10.2, 0.2, 4.0), 0, y, 31.0, 0.03)
	_b("grille", Vector3(L * 2 - 10.2, 0.2, 5.0), 0, y, 59.5, 0.03)
	var xi := L - 5.1      # bord intérieur des passerelles
	for s: float in [-1.0, 1.0]:      # longerons et poteaux
		_b("orange_p", Vector3(0.2, 0.5, 60.0), s * xi, y - 0.1, 32.0, 0.04)
		for i in 8:
			var z := 5.0 + i * 8.0
			_poutre("titane", at(s * (L - 0.6), y - 2.6, z), at(s * xi, y - 0.25, z), 0.4, 0.3, 0.3, 0.04)
			_b("titane", Vector3(4.6, 0.3, 0.3), s * (L - 2.8), y - 0.25, z, 0.04)
	for e: Array in [[31.0, 2.0], [59.5, 2.5]]:
		for s: float in [-1.0, 1.0]:
			_b("orange_p", Vector3(xi * 2, 0.5, 0.2), 0, y - 0.1, e[0] + s * e[1], 0.04)
			for x: float in ([-12.5, 0.0, 12.5] if e[0] < 40.0 else [-12.5, 12.5]): _b("titane", Vector3(0.5, y - 0.1, 0.5), x, (y - 0.1) / 2, e[0] + s * (e[1] - 0.4), 0.07)
	# rambardes : ouvertes au débouché des ponts et des escaliers
	for s: float in [-1.0, 1.0]:
		var esc := [16.6, 19.4] if s < 0 else [41.6, 44.4]
		var z := 2.0
		var trous := [[esc[0], esc[1]], [29.0, 33.0], [57.0, 62.0]]
		trous.sort()
		for t: Array in trous:
			_rambarde(at(s * xi, Y1, z), at(s * xi, Y1, t[0]))
			z = t[1]
		_rambarde(at(s * xi, Y1, 2.0), at(s * (L - 0.9), Y1, 2.0))
		_rambarde(at(s * xi, Y1, 62.0), at(s * (L - 0.9), Y1, 62.0))
	for z: float in [29.0, 33.0, 57.0]: _rambarde(at(-xi, Y1, z), at(xi, Y1, z))
	_rambarde(at(-xi, Y1, 62.0), at(xi, Y1, 62.0))
	# escaliers : à l ouest il monte vers le fond, à l est il redescend vers le fond
	for s: float in [-1.0, 1.0]:
		var x := s * (xi - 1.3)
		var bas := 5.0 if s < 0 else 56.0
		var haut := 16.6 if s < 0 else 44.4
		var a := at(x, 0, bas)
		var b := at(x, Y1, haut)
		_escalier(a, b, 2.2, Vector3.RIGHT)
		var d := b - a
		var bs := Basis.looking_at(d.normalized(), Vector3.UP)
		_solide(Vector3(2.2, 0.2, d.length() + 0.3), (a + b) / 2 - bs.y * 0.08, bs.get_euler())
		for c: float in [-1.0, 1.0]: _solide(Vector3(0.1, 1.1, d.length()), (a + b) / 2 + Vector3(c * 1.15, 0.55, 0), bs.get_euler())
		var zm := 18.0 if s < 0 else 43.0
		_b("grille", Vector3(2.7, 0.2, 2.8), s * (xi - 1.35), y, zm, 0.03)
		_b("titane", Vector3(0.4, y - 0.1, 0.4), s * (xi - 2.4), (y - 0.1) / 2, zm, 0.05)
		var z2 := 19.4 if s < 0 else 41.6
		_rambarde(at(s * xi, Y1, z2), at(s * (xi - 2.65), Y1, z2))
		_rambarde(at(s * (xi - 2.65), Y1, 16.6 if s < 0 else 41.6), at(s * (xi - 2.65), Y1, 19.4 if s < 0 else 44.4))

# deux chaînes de montage, coupées au milieu pour laisser passer ; à chaque bout, une presse et un four
func _chaines() -> void:
	for x: float in [-7.5, 7.5]:
		for e: Array in [[10.0, 26.0], [36.0, 51.0]]:
			_tapis(at(x, 1.0, e[0]), at(x, 1.0, e[1]), 2.6, true, Callable(), false)
			for i in 5:
				var z := lerpf(e[0] + 1.0, e[1] - 1.0, i / 4.0)
				_b("fonce", Vector3(3.0, 0.8, 0.6), x, 0.4, z, 0.06)
			for s: float in [-1.0, 1.0]: _b("danger", Vector3(0.24, 0.02, e[1] - e[0] + 1.0), x + s * 2.9, 0.012, (e[0] + e[1]) / 2, 0.005)
		# presse à l entrée, four au bout
		var c := at(x, 0, 8.2)
		_tronc("fonce", c, [[2.4, 1.5, 0.0], [2.4, 1.5, 0.7], [2.1, 1.3, 0.9]], 0.4)
		for s: float in [-1.0, 1.0]:
			_b("clair", Vector3(0.8, 5.0, 1.8), x + s * 2.0, 2.5, 8.2, 0.12)
			_b("danger", Vector3(0.05, 1.2, 1.4), x + s * 2.42, 1.4, 8.2, 0.01)
			_verin(at(x + s * 0.9, 4.6, 8.2), at(x + s * 0.9, 2.7, 8.2), 0.2)
		_b("rouge_p", Vector3(5.0, 1.4, 2.4), x, 5.2, 8.2, 0.2)
		_b("titane", Vector3(2.8, 0.7, 1.6), x, 2.4, 8.2, 0.1)
		var f := at(x, 0, 53.2)
		_tronc("coque", f, [[2.9, 2.2, 0.0], [2.9, 2.2, 3.4], [2.1, 1.6, 4.6], [1.4, 1.2, 4.9]], 0.7)
		_b("fonce", Vector3(3.4, 2.0, 0.3), x, 1.7, 51.0, 0.1)
		_b("feu", Vector3(2.6, 1.1, 0.1), x, 1.75, 50.84, 0.03)
		for s: float in [-1.0, 1.0]:
			for i in 3: _b("feu", Vector3(0.06, 0.12, 2.2), x + s * 2.9, 1.2 + i * 0.6, 53.2, 0.01)
			_coude("acier", [at(x + s * 1.0, 4.4, 53.2), at(x + s * 1.0, 5.5, 53.2)], 0.3)
		# rail suspendu au dessus de la chaîne
		_b("orange_p", Vector3(0.4, 0.5, 44.0), x, 10.4, 30.0, 0.05)
		for i in 6: _b("titane", Vector3(0.2, H - 13.0, 0.2), x, (H + 8.4) / 2 + 1.0, 9.0 + i * 8.4, 0.03)

func _murs() -> void:
	# mur ouest : armoires, tuyaux, grilles, câbles
	for i in 8:
		var z := 5.0 + i * 8.0
		if i % 2 == 0:
			_b("clair", Vector3(0.9, 2.6, 3.4), -L + 0.4, 1.3, z, 0.08)
			for j in 3:
				_b("fonce", Vector3(0.1, 1.9, 0.95), -L + 0.88, 1.35, z - 1.08 + j * 1.08, 0.03)
				_b("temoin", Vector3(0.04, 0.06, 0.4), -L + 0.95, 2.05, z - 1.08 + j * 1.08, 0.01)
		else:
			_b("titane", Vector3(1.6, 1.8, 2.6), -L + 0.8, 0.9, z, 0.12)
			_cyl("fonce", at(-L + 0.8, 1.8, z - 0.6), at(-L + 0.8, 2.9, z - 0.6), 0.45, 18)
			_cyl("fonce", at(-L + 0.8, 1.8, z + 0.6), at(-L + 0.8, 2.6, z + 0.6), 0.45, 18)
		_aeration(at(-L + 0.05, 10.0, z), 3.0, 1.6, Vector3.RIGHT)
		_b("rouge_p", Vector3(0.1, 0.5, 5.6), -L + 0.05, 12.6, z, 0.02)
	for j in 3: _coude(["acier", "fonce", "acier"][j], [at(-L + 0.6, 4.2 + j * 0.45, 2.0), at(-L + 0.6, 4.2 + j * 0.45, P - 2.0)], 0.16)
	for j in 2: _coude("acier", [at(-L + 0.9, 14.0 + j * 0.8, 2.0), at(-L + 0.9, 14.0 + j * 0.8, P - 2.0)], 0.3)
	# mur est, sous la baie : établis
	for i in 5:
		var z := 9.0 + i * 8.0
		if absf(z - 25.0) < 1.0: continue
		_b("fonce", Vector3(1.3, 1.0, 4.4), L - 0.8, 0.5, z, 0.08)
		_b("clair", Vector3(1.5, 0.12, 4.6), L - 0.85, 1.06, z, 0.03)
		_b("titane", Vector3(0.2, 1.6, 4.4), L - 0.1, 2.1, z, 0.04)
		for j in 4: _b("temoin" if j == 1 else "nervure", Vector3(0.12, 0.7, 0.8), L - 0.26, 2.2, z - 1.6 + j * 1.05, 0.03)
	# poste de contrôle sur la passerelle du fond : baie vitrée en saillie dans le mur
	_b("clair", Vector3(16.0, 0.7, 1.6), 0, Y1 + 0.35, P - 0.6, 0.1)
	_b("pupitre", Vector3(15.4, 3.2, 1.2), 0, Y1 + 2.3, P - 0.6, 0.04)
	_b("rouge_p", Vector3(16.0, 0.6, 1.8), 0, Y1 + 4.2, P - 0.6, 0.12)
	for s: float in [-1.0, 1.0]: _b("clair", Vector3(0.6, 4.4, 1.8), s * 8.0, Y1 + 2.2, P - 0.6, 0.1)
	# caisses de pièces, en abri le long de l allée centrale et contre les murs
	for e: Array in [[0.0, 14.0, 1.57, "clair"], [0.6, 23.0, 1.4, "orange_p"], [-0.8, 41.0, 1.7, "titane"], [0.4, 49.0, 1.57, "rouge_p"], [-14.6, 26.5, 0.1, "titane"], [14.4, 21.0, 0.0, "orange_p"], [-14.5, 47.0, 0.0, "clair"], [14.6, 13.0, 0.08, "rouge_p"]]:
		_conteneur(at(e[0], 0, e[1]), e[2], e[3])
	# bandes au sol
	for s: float in [-1.0, 1.0]: _b("danger", Vector3(0.2, 0.02, P - 6.0), s * 3.0, 0.011, P / 2, 0.005)
	# générateurs
	_generateur(at(-19.0, 0, 36.0))
	_generateur(at(L - 3.0, Y1, 12.0))
	_generateur(at(0, Y1, 60.4))
	ShieldStation.place(self, at(-6.5, 0, 1.8))
	ShieldStation.place(self, at(L - 2.4, Y1, 50.0))

func _generateur(p: Vector3) -> void:
	_revol("fonce", [Vector2(1.5, 0), Vector2(1.5, 0.25), Vector2(1.15, 0.5), Vector2(0.95, 0.5)], 32, _tr(p))
	_revol("clair", [Vector2(0.95, 2.6), Vector2(1.25, 2.6), Vector2(1.3, 2.9), Vector2(0.9, 3.3), Vector2(0, 3.3)], 32, _tr(p))
	_revol("fonce", [Vector2(0, 2.6), Vector2(0.95, 2.6)], 32, _tr(p))
	for i in 4:
		var a := i * TAU / 4 + PI / 4
		var t := Transform3D(Basis(Vector3.UP, a), p)
		_ext("titane", [Vector2(0.95, 0.3), Vector2(1.5, 0.3), Vector2(1.35, 1.5), Vector2(1.4, 2.7), Vector2(1.0, 2.8), Vector2(1.05, 1.5)], t, 0.3, 0.05)
		_xbox("danger", Vector3(0.03, 0.5, 0.2), t.translated_local(Vector3(1.44, 0.9, 0)), 0.005)
	_cylindre(p, 1.2, 3.2)
	var m := StandardMaterial3D.new()
	m.albedo_color = Color("20262c")
	m.emission_enabled = true
	m.emission = Color("ffd9a0")
	m.emission_energy_multiplier = 0.0
	m.roughness = 0.2
	var tours := Node3D.new()
	tours.position = p
	add_child(tours)
	for i in 5:
		var mi := MeshInstance3D.new()
		var tm := TorusMesh.new()
		tm.inner_radius = 0.52
		tm.outer_radius = 0.82
		tm.rings = 32
		tm.ring_segments = 12
		mi.mesh = tm
		mi.material_override = m
		mi.position.y = 0.75 + i * 0.4
		tours.add_child(mi)
	var o := OmniLight3D.new()
	o.position = p + Vector3.UP * 1.6
	o.light_color = Color("ffd9a0")
	o.omni_range = 11.0
	o.light_energy = 0.0
	add_child(o)
	generateurs.append({"p": p, "coeur": m, "lampe": o, "tours": tours})

# ------------------------------------------------------------ verre, éclairage
func _verre_a_part() -> void:      # la grande baie : à part, elle ne doit pas arrêter le Soleil
	if lieu != "usine": return
	_st = {}
	_b("verre", Vector3(0.12, 7.0, P - 15.8), L + 0.4, 11.1, P / 2, 0.02)
	var mi := MeshInstance3D.new()
	mi.mesh = _mesh()
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	_solide(Vector3(2.3, 7.4, P - 15.0), at(L + 1.4, 11.1, P / 2))

func _eclaire() -> void:
	_st = {}
	for j in 3:
		for i in 2:
			var z := P * (j + (i + 0.5) / 2.0) / 3.0
			for x: float in [-15.0, 0.0, 15.0]:
				_b("fonce", Vector3(1.0, 0.24, 6.0), x, H - 2.75, z, 0.05)
				_b("rampe%d" % j, Vector3(0.7, 0.08, 5.6), x, H - 2.9, z, 0.01)
				var o := OmniLight3D.new()
				o.position = at(x, H - 5.0, z)
				o.light_color = Color("dce9f8")
				o.omni_range = 21.0
				o.light_energy = 0.0
				add_child(o)
				_lampes[j].append(o)
	var mi := MeshInstance3D.new()
	mi.mesh = _mesh()
	for i in mi.mesh.get_surface_count():
		for j in 3:
			if mi.mesh.surface_get_material(i) == _mat("rampe%d" % j): mi.set_surface_override_material(i, _mlampe[j])
	add_child(mi)
	# éclairage de secours : ambre, bas sur les murs
	_st = {}
	for i in 8:
		var s := -1.0 if i % 2 else 1.0
		var p := at(s * (L - 1.0), 3.2, 5.0 + i * 8.0)
		_xbox("fonce", Vector3(0.3, 0.5, 0.9), _tr(p), 0.05)
		_xbox("secours", Vector3(0.1, 0.24, 0.6), _tr(p - Vector3(s * 0.18, 0, 0)), 0.02)
		var o := OmniLight3D.new()
		o.position = p - Vector3(s * 0.9, 0, 0)
		o.light_color = Color("ff9a4a")
		o.omni_range = 14.0
		o.light_energy = 3.2
		add_child(o)
		_secours.append(o)
	var ms := MeshInstance3D.new()
	ms.mesh = _mesh()
	add_child(ms)
	for x: float in [-7.5, 7.5]: _lumiere(at(x, 1.8, 49.6), Color("ff7a2a"), 10.0, 5.0)      # gueule des fours

func allume(j: int) -> void:      # un tiers du hall se rallume, lampe après lampe
	Sfx.at("borne", at(0, 8, P * (j + 0.5) / 3.0), 4.0, 0.6, 30.0)
	var tw := create_tween()
	for v: float in [0.6, 0.05, 0.9, 0.3, 1.0]: tw.tween_method(func(k: float) -> void: _regle(j, k), courant[j], v, 0.12 if v < 1.0 else 0.6)

func _regle(j: int, k: float) -> void:
	courant[j] = k
	_mlampe[j].emission_energy_multiplier = lerpf(0.02, 5.0, k)
	for o: OmniLight3D in _lampes[j]: o.light_energy = 4.8 * k
	for i in _secours.size():
		if i * 3 / _secours.size() == j: _secours[i].light_energy = lerpf(3.2, 1.0, k)

# ------------------------------------------------------------ ce qui bouge : bras de montage, pièces de Bastion sur les tapis
func _mecanique() -> void:
	var meshes := {}
	_st = {}
	_revol("orange_p", [Vector2(0.55, 0), Vector2(0.6, 0.3), Vector2(0.45, 0.7), Vector2(0, 0.8)], 24)
	_box("fonce", Vector3(0.7, 0.5, 0.5), Vector3(0, 0.75, 0), Vector3.ZERO, 0.08)
	meshes.socle = _mesh()
	_ext("orange_p", [Vector2(-0.24, -0.1), Vector2(0.24, -0.1), Vector2(0.17, 2.0), Vector2(-0.17, 2.0)], Transform3D.IDENTITY, 0.34, 0.05)
	_cyl("fonce", Vector3(0, 0, -0.3), Vector3(0, 0, 0.3), 0.32, 20)
	_cyl("fonce", Vector3(0, 2.0, -0.26), Vector3(0, 2.0, 0.26), 0.26, 20)
	_cyl("acier", Vector3(-0.26, 0.3, 0.1), Vector3(-0.2, 1.7, 0.1), 0.05, 8)
	meshes.bras = _mesh()
	_ext("clair", [Vector2(-0.16, 0.0), Vector2(0.16, 0.0), Vector2(0.1, 1.7), Vector2(-0.1, 1.7)], Transform3D.IDENTITY, 0.26, 0.04)
	_cyl("titane", Vector3(0, 1.7, -0.16), Vector3(0, 1.7, 0.16), 0.16, 16)
	_cyl("acier", Vector3(0, 1.75, 0), Vector3(0, 2.2, 0), 0.06, 10)
	_cyl("fonce", Vector3(0, 1.75, 0), Vector3(0, 1.98, 0), 0.12, 12)
	meshes.avant = _mesh()
	for x: float in [-7.5, 7.5]:
		for z: float in [14.0, 21.0, 39.0, 46.0]:
			var s := -1.0 if int(z) % 2 else 1.0
			var r := Node3D.new()
			r.position = at(x + s * 2.35, 0.55, z)
			r.rotation.y = PI / 2 if s > 0 else -PI / 2
			add_child(r)
			var n := [r]
			for e: Array in [["socle", Vector3.ZERO], ["bras", Vector3(0, 0.75, 0)], ["avant", Vector3(0, 2.0, 0)]]:
				var mi := MeshInstance3D.new()
				mi.mesh = meshes[e[0]]
				mi.position = e[1]
				(n[-1] as Node3D).add_child(mi)
				n.append(mi)
			_cylindre(at(x + s * 2.35, 0, z), 0.6, 1.6)
			_b("fonce", Vector3(1.3, 0.55, 1.3), x + s * 2.35, 0.275, z)
			var o := OmniLight3D.new()
			o.light_color = Color("cfe0ff")
			o.omni_range = 9.0
			o.light_energy = 0.0
			o.position.y = 2.25
			(n[3] as Node3D).add_child(o)
			_bras.append({"socle": n[1], "a": n[2], "b": n[3], "arc": o, "ph": randf() * 10.0, "j": 0 if z < 22.0 else 1})
	var so := MeshInstance3D.new()
	so.mesh = _mesh()
	add_child(so)
	# les pièces sont celles des Bastions : l usine en fabrique
	var src := (load("res://assets/persos/bastion/bastion.glb") as PackedScene).instantiate() as Node3D
	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/robot.gdshader")
	BuildingSkin.fines(mat)
	for e: String in ["couleur", "relief", "matiere", "lumieres"]: mat.set_shader_parameter(e, load("res://assets/persos/bastion/bastion_%s.png" % e))
	for e: Array in [["a_matiere", true], ["metal", 0.55], ["rugosite", 1.0], ["gain", 1.15], ["usure", 0.35], ["poudre", 0.0], ["finesse", 28.0], ["lueur", Color.BLACK], ["lueur_e", 0.0]]: mat.set_shader_parameter(e[0], e[1])
	var noms := ["Socle", "Tourelle", "Femur", "Tibia", "AvantG", "Pied"]
	var k := 0
	for x: float in [-7.5, 7.5]:
		for e: Array in [[10.0, 26.0], [36.0, 51.0]]:
			for i in 4:
				var mi := MeshInstance3D.new()
				mi.mesh = (src.find_child(noms[k % noms.size()], true, false) as MeshInstance3D).mesh
				mi.material_override = mat
				var bb := mi.mesh.get_aabb()
				var taille := maxf(bb.size.x, bb.size.z)
				mi.scale = Vector3.ONE * minf(1.0, 2.1 / taille)
				add_child(mi)
				k += 1
				_pieces.append({"n": mi, "x": x, "a": e[0] + 0.6, "b": e[1] - 1.0, "u": i / 4.0, "o": Vector3(bb.get_center().x, bb.position.y, bb.get_center().z) * mi.scale.x, "j": 0 if e[0] < 20.0 else 1})
	src.free()
	_place_pieces(0.0)

func _place_pieces(dt: float) -> void:
	for p in _pieces:
		p.u = fmod(p.u + dt * 0.045 * courant[p.j], 1.0)
		var n := p.n as Node3D
		n.position = at(p.x, 1.2, lerpf(p.a, p.b, p.u)) - (p.o as Vector3)

func _process(dt: float) -> void:
	super(dt)
	if lieu != "usine" or not visible: return
	_place_pieces(dt)
	for b in _bras:
		var k: float = courant[b.j]
		b.ph += dt * k
		var u: float = sin(b.ph * 0.9) * 0.5 + 0.5
		(b.socle as Node3D).rotation.y = sin(b.ph * 0.55) * 0.5
		(b.a as Node3D).rotation.x = 0.25 + u * 0.35
		(b.b as Node3D).rotation.x = 1.35 + (1.0 - u) * 0.5
		(b.arc as OmniLight3D).light_energy = randf_range(1.0, 5.0) if k > 0.9 and u > 0.8 and randf() < 0.8 else 0.0
	for g in generateurs:
		if g.has("marche"): (g.tours as Node3D).rotation.y += dt * 2.0
