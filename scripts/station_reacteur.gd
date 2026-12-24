class_name StationReacteur
extends StationPoste
# Mission 2, la salle du réacteur : ronde, haute, la colonne de plasma au centre, une galerie à 6 m, trois sorties de robots.
# puissance (0 à 1) : la colonne s allume et les lampes reviennent l une après l autre.

const RS := 28.0
const HR := 23.0
const CZ := 28.0            # le centre, en profondeur depuis l entrée
const PIED := Vector3(0, 0, 8.6)      # le socle où l on pose la boîte (depuis le centre, vers l entrée)
const SORTIES := [90.0, 180.0, 270.0]
const MONTEES := [135.0, 315.0]
var puissance := 0.0: set = _puissance
var _coeur: ShaderMaterial
var _anneaux: Array[Node3D] = []
var _gros: OmniLight3D
var _ronde: Array[OmniLight3D] = []
var _phase := 0.0

func _init() -> void:
	super()
	lieu = "reacteur"
	variante = "reacteur"

static func centre() -> Vector3: return at(0, 0, CZ)
static func autour(deg: float, r: float, y := 0.0) -> Vector3: return centre() + Vector3(sin(deg_to_rad(deg)) * r, y, cos(deg_to_rad(deg)) * r)

func _corps() -> void:
	var c := centre()
	var tc := _tr(c)
	_revol("sol", [Vector2(RS + 1, -1.0), Vector2(RS + 1, 0.0), Vector2(0, 0.0)], 72, tc)
	_revol("fonce", [Vector2(0, HR), Vector2(RS + 1, HR)], 72, tc)
	_revol("fonce", [Vector2(RS + 1, HR + 1), Vector2(0, HR + 1)], 72, tc)
	# mur, ouvert à l entrée et aux trois sorties
	var ouv := [[-10.2, 10.2], [79.5, 100.5], [169.5, 190.5], [259.5, 280.5]]
	for i in 4:
		var a: float = ouv[i][1]
		var b: float = ouv[(i + 1) % 4][0] + (360.0 if i == 3 else 0.0)
		_revol("mur", [Vector2(RS, -1), Vector2(RS + 1.4, -1), Vector2(RS + 1.4, 5.2), Vector2(RS, 5.2), Vector2(RS, -1)], 18, tc, deg_to_rad(a), deg_to_rad(b), false, true)
	_revol("mur", [Vector2(RS, 5.0), Vector2(RS + 1.4, 5.0), Vector2(RS + 1.4, HR + 0.5), Vector2(RS, HR + 0.5), Vector2(RS, 5.0)], 72, tc)
	_revol("rouge_p", [Vector2(RS - 0.12, 9.6), Vector2(RS + 0.1, 9.6), Vector2(RS + 0.1, 10.2), Vector2(RS - 0.12, 10.2), Vector2(RS - 0.12, 9.6)], 72, tc)
	# membrures
	for i in 24:
		var d := i * 15.0 + 7.5
		_rep = Transform3D(Basis(Vector3.UP, deg_to_rad(d)), c)
		_box("titane", Vector3(1.0, HR - 5.6, 0.9), Vector3(0, (HR + 5.6) / 2 , RS - 0.35), Vector3.ZERO, 0.1)
		_poutre("titane", Vector3(0, HR - 6.0, RS - 0.4), Vector3(0, HR - 0.8, RS - 7.0), 0.8, 0.6, 0.7, 0.06)
		_box("nervure", Vector3(0.6, 0.7, 14.0), Vector3(0, HR - 0.4, RS - 9.0), Vector3.ZERO, 0.05)
		if i % 2 == 0:
			_box("fonce", Vector3(1.6, 0.3, 0.9), Vector3(1.9, 12.0, RS - 0.3), Vector3.ZERO, 0.05)
			_box("rampe%d" % (i / 2 % 3), Vector3(1.4, 0.06, 0.7), Vector3(1.9, 11.84, RS - 0.35), Vector3.ZERO, 0.01)
		else: _aeration(Vector3(1.9, 14.5, RS - 0.05), 2.4, 1.6, Vector3.FORWARD)
	_rep = Transform3D.IDENTITY
	# galerie
	_revol("grille", [Vector2(22.0, Y1 - 0.2), Vector2(RS, Y1 - 0.2), Vector2(RS, Y1), Vector2(22.0, Y1), Vector2(22.0, Y1 - 0.2)], 72, tc)
	_revol("orange_p", [Vector2(21.8, Y1 - 0.45), Vector2(22.05, Y1 - 0.45), Vector2(22.05, Y1 + 0.02), Vector2(21.8, Y1 + 0.02), Vector2(21.8, Y1 - 0.45)], 72, tc)
	for i in 60:
		var a := i * 6.0
		if MONTEES.any(func(e: float) -> bool: return a + 6.0 > e - 4.0 and a < e + 4.0): continue
		_rambarde(autour(a, 22.0, Y1), autour(a + 6.0, 22.0, Y1))
	for i in 16:
		var a := i * 22.5 + 11.25
		_rep = Transform3D(Basis(Vector3.UP, deg_to_rad(a)), c)
		_poutre("titane", Vector3(0, Y1 - 3.0, RS), Vector3(0, Y1 - 0.35, 22.3), 0.45, 0.3, 0.35, 0.04)
	# deux volées d escalier
	for a: float in MONTEES:
		_rep = Transform3D(Basis(Vector3.UP, deg_to_rad(a)), c)
		var p := Vector3(0, 0, 10.6)
		var q := Vector3(0, Y1, 22.0)
		_escalier(p, q, 2.6, Vector3.RIGHT)
		var d := q - p
		var bs := Basis.looking_at(d.normalized(), Vector3.UP)
		_solide(Vector3(2.6, 0.2, d.length() + 0.4), (p + q) / 2 - bs.y * 0.08, bs.get_euler())
		for s: float in [-1.0, 1.0]: _solide(Vector3(0.1, 1.1, d.length()), (p + q) / 2 + Vector3(s * 1.35, 0.55, 0), bs.get_euler())
	# sorties des robots
	for a: float in SORTIES:
		_rep = Transform3D(Basis(Vector3.UP, deg_to_rad(a) + PI), c + Vector3(sin(deg_to_rad(a)), 0, cos(deg_to_rad(a))) * (RS + 0.3) - Vector3.UP * F)
		volets.append(_reduit())
	_rep = Transform3D.IDENTITY
	for s: float in [-1.0, 1.0]: _b("mur", Vector3(2.4, 5.4, 1.6), s * 5.2, 2.7, 0.2, 0.05)
	_b("mur", Vector3(11.0, 0.8, 1.6), 0, 5.2, 0.2, 0.05)
	# la colonne : socle, cage, chapeau
	_revol("fonce", [Vector2(6.4, 0), Vector2(6.4, 0.5), Vector2(5.6, 0.9), Vector2(5.6, 1.5), Vector2(4.6, 2.0), Vector2(0, 2.0)], 48, tc)
	_revol("orange_p", [Vector2(5.62, 1.0), Vector2(5.72, 1.05), Vector2(5.72, 1.3), Vector2(5.62, 1.35)], 48, tc)
	_revol("fonce", [Vector2(0, 17.6), Vector2(4.6, 17.6), Vector2(5.8, 18.4), Vector2(5.8, 20.0), Vector2(7.2, 21.4), Vector2(7.2, HR)], 48, tc)
	for i in 8:
		_rep = Transform3D(Basis(Vector3.UP, i * TAU / 8 + PI / 8), c)
		_box("titane", Vector3(0.55, 16.0, 0.8), Vector3(0, 9.8, 4.7), Vector3.ZERO, 0.1)
		for y: float in [5.0, 9.8, 14.6]: _box("clair", Vector3(0.9, 1.0, 1.2), Vector3(0, y, 4.8), Vector3.ZERO, 0.12)
		_box("nervure", Vector3(0.9, 0.8, 3.4), Vector3(0, 0.4, 7.6 if i % 2 else 7.0), Vector3.ZERO, 0.1)
	_rep = Transform3D.IDENTITY
	for y: float in [5.0, 9.8, 14.6]: _revol("titane", [Vector2(4.3, y - 0.3), Vector2(5.0, y - 0.3), Vector2(5.0, y + 0.3), Vector2(4.3, y + 0.3), Vector2(4.3, y - 0.3)], 48, tc)
	# condensateurs : abris autour de la colonne ; gros câbles vers le socle
	for a: float in [30.0, 72.0, 110.0, 160.0, 200.0, 250.0, 288.0, 330.0]:
		var r := 15.0 if int(a) % 4 else 17.0
		var p := autour(a, r)
		_revol("fonce", [Vector2(1.35, 0), Vector2(1.35, 0.3), Vector2(1.1, 0.5), Vector2(1.1, 2.1), Vector2(1.3, 2.3), Vector2(1.3, 2.6), Vector2(0.7, 2.9), Vector2(0, 2.9)], 28, _tr(p))
		for y: float in [0.9, 1.4]: _revol("clair", [Vector2(1.12, y), Vector2(1.24, y + 0.06), Vector2(1.24, y + 0.26), Vector2(1.12, y + 0.32)], 28, _tr(p))
		_tube("cable", [p + Vector3.UP * 0.2, autour(a, r - 3.0, 0.1), autour(a, r - 6.0, 0.1), autour(a, 6.0, 0.4)], 0.13, 8)
	# le berceau de la boîte
	var b := c + PIED
	_revol("titane", [Vector2(0.9, 0), Vector2(0.9, 0.15), Vector2(0.5, 0.35), Vector2(0.42, 0.9), Vector2(0.8, 1.1), Vector2(0.8, 1.2), Vector2(0, 1.2)], 32, _tr(b))
	for i in 4: _box("orange_p", Vector3(0.14, 0.5, 0.14), b + Vector3(sin(i * PI / 2 + PI / 4) * 0.7, 1.4, cos(i * PI / 2 + PI / 4) * 0.7), Vector3(0, i * PI / 2 + PI / 4, 0), 0.03)
	_revol("danger", [Vector2(2.6, 0.01), Vector2(2.35, 0.01)], 48, _tr(b))
	_bouclier(autour(25.0, 25.6))
	_bouclier(autour(215.0, 25.4, Y1))

func _apres() -> void:
	# plasma : colonne et trois anneaux qui tournent
	BuildingSkin._make_noise()
	_coeur = ShaderMaterial.new()
	_coeur.shader = load("res://shaders/coeur.gdshader")
	_coeur.set_shader_parameter("bruit", BuildingSkin._noise)
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 2.3
	cm.bottom_radius = 2.3
	cm.height = 15.8
	cm.radial_segments = 40
	cm.rings = 40
	mi.mesh = cm
	mi.material_override = _coeur
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.position = centre() + Vector3.UP * 9.8
	add_child(mi)
	_cylindre(centre(), 4.9, 19.0)
	_st = {}
	_revol("dome", [Vector2(4.2, 2.0), Vector2(4.2, 17.6)], 48)
	var v := MeshInstance3D.new()
	v.mesh = _mesh()
	v.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	v.position = centre()
	add_child(v)
	for i in 3:
		var n := Node3D.new()
		n.position = centre() + Vector3.UP * (7.4 + i * 2.4)
		_st = {}
		for j in 3: _revol("acier", [Vector2(3.1, -0.16), Vector2(3.5, -0.1), Vector2(3.5, 0.1), Vector2(3.1, 0.16), Vector2(3.1, -0.16)], 14, Transform3D.IDENTITY, j * TAU / 3, j * TAU / 3 + 1.6, false, true)
		var a := MeshInstance3D.new()
		a.mesh = _mesh()
		n.add_child(a)
		add_child(n)
		_anneaux.append(n)
	_gros = _omni(centre() + Vector3.UP * 10.0, Color("8fa0ff"), 34.0, 0.0)
	for i in 12:
		_ronde.append(_omni(autour(i * 30.0 + 12.0, 23.5, 10.0), Color("dce9f8"), 17.0, 0.0))
	for i in 8: _secours.append(_omni(autour(i * 45.0 + 22.0, 25.5, 3.2), Color("ff9a4a"), 13.0, 2.6))
	_st = {}
	for i in 8: _box("secours", Vector3(0.8, 0.22, 0.14), autour(i * 45.0 + 22.0, RS - 0.05, 3.2), Vector3(0, deg_to_rad(i * 45.0 + 22.0), 0), 0.03)
	var ms := MeshInstance3D.new()
	ms.mesh = _mesh()
	add_child(ms)
	_puissance(0.0)

func _puissance(p: float) -> void:
	puissance = p
	if _coeur == null: return
	_coeur.set_shader_parameter("force", 0.04 + 0.96 * p)
	_gros.light_energy = 14.0 * p
	for i in _ronde.size(): _ronde[i].light_energy = 6.0 * smoothstep(0.0, 1.0, p * 12.0 - i)
	for j in 3: _mlampe[j].emission_energy_multiplier = lerpf(0.02, 4.0, smoothstep(0.25 * j, 0.25 * j + 0.4, p))
	for o in _secours: o.light_energy = lerpf(2.6, 0.9, p)

func _process(dt: float) -> void:
	_phase += dt
	if not visible: return
	for i in 3: _anneaux[i].rotation.y += dt * (0.1 + puissance * 3.0) * (1.0 if i % 2 else -1.0)
	_coeur.set_shader_parameter("temps", _phase * (0.3 + puissance))
