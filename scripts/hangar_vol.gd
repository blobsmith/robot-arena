class_name HangarVol
extends StationSalles
# Le hangar des chasseurs, accroché au nord de la station : un long hall, une catapulte au milieu, et au bout une grande porte
# à deux battants qui donne sur le vide. Même repère que les autres salles : at(x, hauteur, profondeur), la sortie vers -Z.

const LH := 26.0           # demi-largeur
const PH := 110.0          # profondeur
const HH := 15.0           # hauteur
const PLACE := 40.0        # profondeur où attend le chasseur
const HAUT := 2.9          # hauteur du chasseur sur son chariot
const OUV := Vector2(12.0, 11.0)      # ouverture : demi-largeur, hauteur
const BUTEE := 92.0        # le chariot s arrête là, le chasseur continue
const ICI := Vector3(102, -10, -94.5)      # où il est accroché dans la station

var chariot: Node3D
var battants: Array[Node3D] = []
var ouverture := 0.0: set = _ouvre
var course := -1.0         # vague de lumière le long du rail (-1 : éteinte)
var _rail: Array[StandardMaterial3D] = []
var _gyros: Array[SpotLight3D] = []
var _toutes: Array[OmniLight3D] = []
var _gares: Array[Node3D] = []

func _init() -> void: super("hangar")

func _fait_mat(k: String) -> Material:
	if k == "secours": return _lampe("hv_ambre", Color("ff9a3c"), 2.2)
	return super(k)

func _corps() -> void:
	var m := PH / 2
	_b("sol", Vector3(LH * 2 + 2, 1.0, PH + 2), 0, -0.5, m, 0.02)
	_b("fonce", Vector3(LH * 2 + 2, 0.8, PH + 2), 0, HH + 0.4, m, 0.02)
	for s: float in [-1.0, 1.0]:
		_b("mur", Vector3(1.0, HH, PH), s * (LH + 0.5), HH / 2, m, 0.02)
		_b("mur", Vector3(LH - 3.4, HH, 1.0), s * (LH + 3.4) / 2, HH / 2, -0.5, 0.02)
		_b("mur", Vector3(LH - OUV.x + 1.0, HH, 1.2), s * (LH + OUV.x + 1.0) / 2, HH / 2, PH + 0.4, 0.04)
	_b("mur", Vector3(7.0, HH - 4.6, 1.0), 0, (HH + 4.6) / 2, -0.5, 0.02)
	_b("mur", Vector3(OUV.x * 2, HH - OUV.y, 1.2), 0, (HH + OUV.y) / 2, PH + 0.4, 0.04)
	_structure()
	_murs_h()
	_piste()
	_dehors_h()

func _structure() -> void:
	for i in 12:
		var z := 1.5 + i * (PH - 3.0) / 11.0
		for s: float in [-1.0, 1.0]:
			_b("titane", Vector3(1.3, HH, 1.5), s * (LH - 0.5), HH / 2, z, 0.12)
			_b("rouge_p", Vector3(0.14, 1.5, 1.1), s * (LH - 1.2), 2.6, z, 0.03)
			_b("secours", Vector3(0.08, 0.7, 0.2), s * (LH - 1.3), 4.2, z, 0.01)
			_poutre("titane", at(s * (LH - 0.5), HH - 6.0, z), at(s * (LH - 8.0), HH - 1.4, z), 0.9, 0.7, 0.8, 0.08)
		_b("nervure", Vector3(LH * 2, 0.7, 1.0), 0, HH - 0.4, z, 0.06)
		_b("nervure", Vector3(LH * 2 - 14.0, 0.45, 0.7), 0, HH - 2.0, z, 0.05)
		var av := _petit
		_petit = true
		for j in 12: _cyl("titane", at(-18.0 + j * 3.0, HH - (0.7 if j % 2 else 1.9), z), at(-15.0 + j * 3.0, HH - (1.9 if j % 2 else 0.7), z), 0.12, 8)
		_petit = av
	# rampes du plafond, par tiers
	for i in 9:
		for x: float in [-15.0, 0.0, 15.0]:
			var z := 7.0 + i * 12.0
			_b("fonce", Vector3(1.5, 0.3, 8.0), x, HH - 2.45, z, 0.05)
			_b("rampe%d" % (i / 3), Vector3(1.1, 0.08, 7.6), x, HH - 2.63, z, 0.01)
	# pont roulant, avec son palan
	for s: float in [-1.0, 1.0]: _b("orange_p", Vector3(0.6, 0.7, PH - 12.0), s * (LH - 5.0), HH - 3.6, m_(), 0.06)
	_b("orange_p", Vector3(LH * 2 - 9.0, 1.1, 1.4), 0, HH - 3.0, 76.0, 0.1)
	_b("fonce", Vector3(3.0, 1.3, 2.4), 13.0, HH - 3.9, 76.0, 0.12)
	_cyl("cable", at(13.0, HH - 4.5, 76.0), at(13.0, 7.4, 76.0), 0.06, 8)
	_b("orange_p", Vector3(0.7, 0.9, 0.5), 13.0, 7.2, 76.0, 0.12)

static func m_() -> float: return PH / 2

func _murs_h() -> void:
	# salle de contrôle au-dessus du sas : baie vitrée en saillie
	_b("clair", Vector3(20.0, 0.8, 3.0), 0, 6.6, 1.2, 0.12)
	_b("pupitre", Vector3(19.2, 3.0, 2.4), 0, 8.5, 1.2, 0.04)
	_b("rouge_p", Vector3(20.0, 0.7, 3.2), 0, 10.3, 1.2, 0.12)
	for s: float in [-1.0, 1.0]:
		_b("clair", Vector3(0.7, 4.4, 3.2), s * 10.0, 8.5, 1.2, 0.1)
		_poutre("titane", at(s * 7.0, 3.6, 0.0), at(s * 7.0, 6.2, 2.2), 0.6, 0.5, 0.6, 0.05)
	for i in 11:
		var z := 6.4 + i * (PH - 3.0) / 11.0
		for s: float in [-1.0, 1.0]:
			match (i + (1 if s > 0 else 0)) % 3:
				0:      # armoires
					for j in 3:
						_b("clair" if j != 1 else "fonce", Vector3(1.1, 2.8, 1.9), s * (LH - 0.6), 1.4, z - 2.1 + j * 2.1, 0.1)
						_b("temoin", Vector3(0.05, 0.06, 0.8), s * (LH - 1.17), 2.3, z - 2.1 + j * 2.1, 0.01)
				1:      # réservoirs couchés
					for y: float in [1.1, 3.0]:
						_cyl("clair" if y < 2.0 else "orange_p", at(s * (LH - 1.4), y, z - 2.6), at(s * (LH - 1.4), y, z + 2.6), 0.85, 24)
						for q: float in [-1.5, 1.5]: _cyl("fonce", at(s * (LH - 1.4), y, z + q - 0.15), at(s * (LH - 1.4), y, z + q + 0.15), 0.92, 24)
				2:      # établi et panneau d outils
					_b("fonce", Vector3(1.6, 1.0, 5.2), s * (LH - 0.9), 0.5, z, 0.08)
					_b("titane", Vector3(1.8, 0.12, 5.4), s * (LH - 0.95), 1.06, z, 0.03)
					_b("titane", Vector3(0.2, 1.7, 5.2), s * (LH - 0.1), 2.2, z, 0.04)
					for j in 5: _b("temoin" if j == 2 else "nervure", Vector3(0.14, 0.8, 0.7), s * (LH - 0.26), 2.3, z - 2.0 + j * 1.0, 0.03)
			_aeration(at(s * (LH - 0.05), 9.4, z), 3.4, 1.8, Vector3(-s, 0, 0))
	for s: float in [-1.0, 1.0]:
		for j in 3: _coude(["acier", "fonce", "acier"][j], [at(s * (LH - 1.5), 5.6 + j * 0.5, 2.0), at(s * (LH - 1.5), 5.6 + j * 0.5, PH - 2.0)], 0.17)
		_coude("acier", [at(s * (LH - 2.6), HH - 1.6, 2.0), at(s * (LH - 2.6), HH - 1.6, PH - 2.0)], 0.42)
	# caisses et conteneurs, contre les murs
	for e: Array in [[-20.5, 10.0, 0.1, "clair"], [-20.8, 14.2, 0.0, "orange_p"], [20.4, 9.0, 1.5, "rouge_p"], [15.8, 8.6, 1.62, "titane"], [-20.6, 47.0, 0.06, "titane"], [20.8, 48.0, 0.0, "clair"], [20.6, 84.0, 0.1, "orange_p"], [-20.6, 86.0, 0.0, "rouge_p"]]:
		_conteneur(at(e[0], 0, e[1]), e[2], e[3])
	_conteneur(at(-20.6, 2.5, 12.0), 0.05, "titane")
	_conteneur(at(20.7, 2.5, 84.2), 0.0, "clair")
	# chariots d outils et bouteilles près du chasseur
	for e: Array in [[10.6, 33.0, 0.4], [11.5, 47.5, -0.3], [-19.0, 33.0, 1.3]]:
		var t := _tr(at(e[0], 0, e[1]), Vector3(0, e[2], 0))
		_xbox("rouge_p", Vector3(1.9, 0.95, 0.95), t.translated_local(Vector3(0, 0.75, 0)), 0.08)
		_xbox("fonce", Vector3(2.0, 0.08, 1.05), t.translated_local(Vector3(0, 1.26, 0)), 0.02)
		for j in 3: _xbox("acier", Vector3(1.7, 0.04, 0.03), t.translated_local(Vector3(0, 0.5 + j * 0.27, 0.49)), 0.01)
		for x: float in [-0.75, 0.75]: _xbox("noir", Vector3(0.22, 0.28, 0.9), t.translated_local(Vector3(x, 0.14, 0)), 0.06)
	for s: float in [-1.0, 1.0]:      # borne de carburant et son tuyau jusqu au chasseur
		var p := at(s * 15.6, 0, 38.5)
		_revol("fonce", [Vector2(1.0, 0), Vector2(1.0, 0.25), Vector2(0.75, 0.45), Vector2(0.7, 2.1), Vector2(0.5, 2.4), Vector2(0, 2.4)], 24, _tr(p))
		_revol("orange_p", [Vector2(0.78, 1.3), Vector2(0.84, 1.34), Vector2(0.82, 1.56), Vector2(0.74, 1.6)], 24, _tr(p))
		_tube("cable", [p + Vector3(-s * 0.6, 0.6, 0), p + Vector3(-s * 2.0, 0.13, 0.6), p + Vector3(-s * 6.0, 0.13, 1.4), p + Vector3(-s * 11.4, 0.13, 0.4), p + Vector3(-s * 13.0, 0.5, 0)], 0.12, 10)

func _piste() -> void:
	# rail de la catapulte : deux longerons d acier et la fente au milieu, du chariot jusqu à la porte
	var long := PH - 31.0
	var mi := 31.0 + long / 2
	_b("fonce", Vector3(3.4, 0.05, long), 0, 0.02, mi, 0.01)
	_b("noir", Vector3(0.7, 0.03, long), 0, 0.05, mi, 0.005)
	for s: float in [-1.0, 1.0]:
		_b("acier", Vector3(0.22, 0.12, long), s * 1.15, 0.08, mi, 0.02)
		_b("danger", Vector3(0.5, 0.02, long), s * 2.3, 0.012, mi, 0.005)
		_b("danger", Vector3(0.35, 0.02, PH - 30.0), s * 9.0, 0.012, mi, 0.005)
	_b("danger", Vector3(18.0, 0.02, 0.5), 0, 0.012, 30.0, 0.005)
	_b("danger", Vector3(OUV.x * 2, 0.02, 1.6), 0, 0.012, PH - 1.4, 0.005)
	_b("titane", Vector3(4.0, 0.7, 1.2), 0, 0.2, BUTEE + 6.0, 0.15)      # butoir du chariot, à moitié dans le sol
	# écran incliné qui renvoie le souffle des réacteurs vers le plafond
	_b("titane", Vector3(13.0, 0.35, 5.0), 0, 1.7, 23.0, 0.08, Vector3(0.75, 0, 0))
	for x: float in [-4.6, -1.5, 1.5, 4.6]:
		_b("nervure", Vector3(2.5, 0.1, 4.6), x, 1.88, 23.15, 0.03, Vector3(0.75, 0, 0))
		_verin(at(x, 0.1, 20.4), at(x, 2.0, 22.3), 0.16)
	_b("fonce", Vector3(13.6, 0.12, 6.4), 0, 0.05, 22.6, 0.03)

func _dehors_h() -> void:
	# cadre de la grande porte, vu de l espace
	for s: float in [-1.0, 1.0]:
		_b("rouge_p", Vector3(1.6, HH + 2.0, 3.2), s * (LH + 1.0), HH / 2, PH + 0.6, 0.3)
		_b("clair", Vector3(1.4, OUV.y + 0.6, 1.0), s * (OUV.x + 0.4), OUV.y / 2, PH - 0.4, 0.12)
		_b("temoin", Vector3(0.12, OUV.y - 1.0, 0.16), s * (OUV.x - 0.32), OUV.y / 2, PH - 0.5, 0.02)
	_b("rouge_p", Vector3(LH * 2 + 3.0, 1.8, 4.2), 0, HH + 1.0, PH + 0.9, 0.3)
	_b("rouge_p", Vector3(LH * 2 + 3.0, 1.4, 4.2), 0, -1.2, PH + 0.9, 0.3)
	_b("danger", Vector3(OUV.x * 2 + 2.0, 0.9, 0.7), 0, OUV.y + 0.5, PH - 0.4, 0.08)
	for y: float in [OUV.y + 0.35, 0.1]: _b("titane", Vector3(LH * 2 - 1.0, 0.3, 1.5), 0, y - 0.2, PH + 1.7, 0.05)      # rails des battants
	# coque : nervures et caissons sur le toit, le ventre et les flancs
	var g := RandomNumberGenerator.new()
	g.seed = 4
	for i in 8:
		var z := 6.0 + i * 14.0
		_b("clair", Vector3(LH * 2 + 4.4, 1.4, 3.0), 0, HH + 1.3, z, 0.25)
		_b("clair", Vector3(LH * 2 + 4.4, 1.4, 3.0), 0, -1.5, z, 0.25)
		for s: float in [-1.0, 1.0]:
			_b("clair", Vector3(1.4, HH + 4.0, 3.0), s * (LH + 1.6), HH / 2, z, 0.25)
			_b("chaud", Vector3(0.2, 0.4, 2.0), s * (LH + 2.4), HH * 0.62, z, 0.03)
		if i == 7: continue
		for j in 4:
			var h := g.randf_range(0.8, 2.4)
			_b(["titane", "fonce", "nervure", "coque"][g.randi() % 4], Vector3(g.randf_range(4, 12), h, g.randf_range(3, 9)), g.randf_range(-19, 19), HH + 0.8 + h / 2, z + 7.0, 0.2)
			_b(["titane", "fonce", "nervure"][g.randi() % 3], Vector3(g.randf_range(4, 12), h, g.randf_range(3, 9)), g.randf_range(-19, 19), -1.0 - h / 2, z + 7.0, 0.2)
	# couloirs vers les silos, l anneau et la base de transmission (repère de la station)
	var o := func(x: float, y: float, z: float) -> Vector3: return Vector3(x, y, z) - ICI
	_couloir(o.call(102.0, -4.0, -133.0), o.call(82.0, -2.0, -80.0), 6.5)
	_couloir(o.call(76.0, -2.0, -166.0), o.call(47.0, 0.0, -160.0), 5.0, "nervure")

# ------------------------------------------------------------ ce qui bouge et ce qui éclaire
func _apres() -> void:
	for i in 9:
		for x: float in [-15.0, 0.0, 15.0]:
			var l := _omni(at(x, HH - 5.0, 7.0 + i * 12.0), Color("dce9f8"), 21.0, 0.0)
			_lampes[i / 3].append(l)
	for i in 8:
		var s := -1.0 if i % 2 else 1.0
		_secours.append(_omni(at(s * (LH - 2.6), 3.6, 6.0 + i * 14.0), Color("ff9a4a"), 13.0, 3.0))
	_omni(at(0, 8.4, 4.0), Color("ffd9a8"), 13.0, 2.0)      # salle de contrôle
	for s: float in [-1.0, 1.0]:      # projecteurs de travail sur le chasseur
		_projo(at(s * 15.0, 9.0, 56.0), at(0, 2.4, 41.0), 34.0, 26.0, 16.0, Color("e8f0ff"))
	for o in find_children("*", "OmniLight3D", true, false): _toutes.append(o)
	_fait_battants()
	_fait_chariot()
	_fait_gares()
	# lampes du rail
	for i in 26:
		var m := StandardMaterial3D.new()
		m.albedo_color = Color("1a1410")
		m.emission_enabled = true
		m.emission = Color("ffb45a")
		m.emission_energy_multiplier = 0.5
		_rail.append(m)
		for s: float in [-1.0, 1.0]:
			var mi := MeshInstance3D.new()
			var b := BoxMesh.new()
			b.size = Vector3(0.34, 0.07, 0.9)
			mi.mesh = b
			mi.material_override = m
			mi.position = at(s * 3.2, 0.03, 32.0 + i * 3.0)
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(mi)
	for s: float in [-1.0, 1.0]:      # gyrophares de la porte
		var l := _projo(at(s * (OUV.x + 1.6), OUV.y + 1.0, PH - 1.6), at(0, 3, PH - 14.0), 32.0, 34.0, 0.0, Color("ff8a2a"))
		_gyros.append(l)
		var sp := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = 0.35
		sm.height = 0.7
		sp.mesh = sm
		sp.material_override = _lampe("hv_ambre", Color("ff9a3c"), 2.2)
		sp.position = l.position
		add_child(sp)
	_ouvre(0.0)

func _maille(parent: Node3D) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = _mesh()
	mi.layers |= BuildingSkin.LAYER
	parent.add_child(mi)
	return mi

func _fait_battants() -> void:
	for s: float in [-1.0, 1.0]:
		_st = {}
		var w := OUV.x + 0.5
		_box("coque", Vector3(w, OUV.y + 0.3, 0.5), Vector3(s * w / 2, OUV.y / 2, 0), Vector3.ZERO, 0.04)
		for f: float in [-1.0, 1.0]:
			for i in 4: _box("titane", Vector3(0.5, OUV.y, 0.3), Vector3(s * (1.2 + i * 3.3), OUV.y / 2, f * 0.32), Vector3.ZERO, 0.06)
			for y: float in [0.6, OUV.y / 2, OUV.y - 0.5]: _box("nervure", Vector3(w - 0.4, 0.55, 0.26), Vector3(s * w / 2, y, f * 0.34), Vector3.ZERO, 0.05)
			_box("danger", Vector3(0.7, OUV.y - 0.4, 0.62 if f > 0 else 0.6), Vector3(s * 0.36, OUV.y / 2, 0), Vector3.ZERO, 0.03)
		var c := AnimatableBody3D.new()
		c.sync_to_physics = false
		c.collision_layer = 1
		add_child(c)
		_maille(c)
		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = Vector3(w, OUV.y + 0.3, 1.0)
		cs.shape = bs
		cs.position = Vector3(s * w / 2, OUV.y / 2, 0)
		c.add_child(cs)
		battants.append(c)

func _ouvre(k: float) -> void:
	ouverture = k
	for i in battants.size(): battants[i].position = at((-1.0 if i == 0 else 1.0) * k * (OUV.x + 0.2), 0, PH + 1.6)

# chariot : il porte le chasseur sous le ventre et court dans le rail
func _fait_chariot() -> void:
	_st = {}
	_berceau_v(0.14)
	chariot = Node3D.new()
	add_child(chariot)
	_maille(chariot)
	chariot.position = at(0, 0, PLACE)

func _berceau_v(bas: float) -> void:
	_box("fonce", Vector3(2.7, 0.42, 7.4), Vector3(0, bas + 0.24, 0.2), Vector3.ZERO, 0.1)
	_box("orange_p", Vector3(2.2, 0.16, 6.6), Vector3(0, bas + 0.50, 0.2), Vector3.ZERO, 0.05)
	for z: float in [-2.2, 2.4]:
		_box("titane", Vector3(1.2, 1.1, 1.0), Vector3(0, bas + 1.05, z), Vector3.ZERO, 0.12)
		_box("noir", Vector3(2.0, 0.2, 1.3), Vector3(0, HAUT - 1.24, z), Vector3.ZERO, 0.06)
		for s: float in [-1.0, 1.0]: _verin(Vector3(s * 1.05, bas + 0.5, z + 0.9), Vector3(s * 0.75, HAUT - 1.3, z), 0.12)
	for s: float in [-1.0, 1.0]:
		for z: float in [-2.8, 0.0, 3.0]: _cyl("noir", Vector3(s * 1.05, bas + 0.06, z), Vector3(s * 1.38, bas + 0.06, z), 0.24, 18)

func _fait_gares() -> void:      # trois autres chasseurs, garés de côté
	for e: Array in [[-16.2, 66.0, 0.0], [16.4, 24.0, 0.0], [16.2, 64.0, 0.0]]:
		var n := Node3D.new()
		n.position = at(e[0], 0, e[1])
		n.rotation.y = e[2]
		add_child(n)
		_st = {}
		_berceau_v(0.0)
		_maille(n)
		var mi := MeshInstance3D.new()
		mi.mesh = ChasseurModele.maillage("nous")
		ChasseurModele.feux(mi, false)
		mi.position.y = HAUT
		n.add_child(mi)
		_gares.append(n)

func _regle(j: int, k: float) -> void:
	courant[j] = k
	_mlampe[j].emission_energy_multiplier = lerpf(0.02, 3.6, k)
	for o: OmniLight3D in _lampes[j]: o.light_energy = 4.2 * k
	for i in _secours.size():
		if i * 3 / _secours.size() == j: _secours[i].light_energy = lerpf(3.2, 1.2, k)

func alarme(oui: bool) -> void:
	for l in _gyros: l.light_energy = 26.0 if oui else 0.0

# une fois le chasseur parti, porte refermée : plus rien à éclairer dedans
func eteint() -> void:
	alarme(false)
	course = -1.0
	for o in _toutes: o.visible = false
	for n in _gares: n.visible = false
	set_process(false)

func _process(dt: float) -> void:
	super(dt)
	for i in _gyros.size():
		var a := _t * 5.0 + i * PI
		_gyros[i].basis = Basis(Vector3.UP, a) * Basis(Vector3.RIGHT, -0.45)
	for i in _rail.size():
		var e := 0.5
		if course >= 0.0:
			var d := fposmod(course * 26.0 - i, 26.0)
			e = 0.6 + 7.0 * exp(-d * 0.35)
		_rail[i].emission_energy_multiplier = e
