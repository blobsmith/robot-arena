class_name StationPoste
extends StationSalles
# Mission 2, le poste de commandement : une grande salle devant une baie géante. Au milieu, une avancée avec la carte de la station
# en hologramme ; autour, la fosse des opérateurs, deux mètres plus bas. Quatre terminaux donnent chacun un chiffre du code.

const W := 21.0
const PF := 42.0
const HT := 12.0
const FOSSE := -2.0
const Z1 := 14.0            # bord de la fosse
const PORTE_Z := 7.0        # sorties de côté : à l est vers le réacteur, à l ouest celle des robots
const TERMINAUX := [[-17.0, 0.0, 11.5], [15.0, FOSSE, 35.0], [-15.0, FOSSE, 35.0], [0.0, 0.0, 30.6]]
var _holo: Node3D

func _init() -> void: super("poste")

func _corps() -> void:
	var m := PF / 2
	# sols
	_b("sol", Vector3(W * 2 + 2, 3.4, Z1 + 1.0), 0, -1.7, Z1 / 2 - 0.5, 0.03)
	_b("sol", Vector3(W * 2 + 2, 0.8, PF - Z1 + 1.0), 0, FOSSE - 0.4, (PF + Z1) / 2 + 0.5, 0.02)
	_b("titane", Vector3(6.0, 2.0, 7.0), 0, -1.0, Z1 + 3.4, 0.04)
	_revol("titane", [Vector2(7.0, FOSSE - 0.1), Vector2(7.0, -0.25), Vector2(7.2, -0.2), Vector2(7.2, 0.0), Vector2(0, 0.0)], 48, _tr(at(0, 0, 26.0)))
	_revol("temoin", [Vector2(7.21, -0.14), Vector2(7.23, -0.14), Vector2(7.23, -0.08), Vector2(7.21, -0.08)], 48, _tr(at(0, 0, 26.0)))
	_b("fonce", Vector3(W * 2 + 2, 0.8, PF + 1), 0, HT + 0.4, m, 0.02)
	# murs
	for s: float in [-1.0, 1.0]:
		_b("mur", Vector3(W - 3.4, HT, 1.0), s * (W + 3.4) / 2, HT / 2, -0.5, 0.02)
		_b("mur", Vector3(1.0, HT + 3.0, PF - PORTE_Z - 5.0), s * (W + 0.5), HT / 2 - 1.5, (PF + PORTE_Z + 5.0) / 2, 0.02)
		_b("mur", Vector3(1.0, HT, PORTE_Z - 5.0), s * (W + 0.5), HT / 2, (PORTE_Z - 5.0) / 2, 0.02)
		_b("mur", Vector3(1.0, HT - 4.9, 10.0), s * (W + 0.5), (HT + 4.9) / 2, PORTE_Z, 0.02)
	_b("mur", Vector3(7.0, HT - 4.6, 1.0), 0, (HT + 4.6) / 2, -0.5, 0.02)
	# rampes vers la fosse
	for s: float in [-1.0, 1.0]:
		_ext("titane", [Vector2(0, 0), Vector2(0, FOSSE - 0.1), Vector2(-6.0, FOSSE - 0.1), Vector2(-6.0, FOSSE)].map(func(p: Vector2) -> Vector2: return Vector2(p.x + Z0 - Z1, p.y + F)), _long_x(s * 11.0), 5.0, 0.02)
		for x: float in [8.4, 13.6]: _b("danger", Vector3(0.16, 0.02, 5.6), s * x, -0.96, Z1 + 3.0, 0.004, Vector3(-0.3217, 0, 0))
		for x: float in [8.35, 13.65]:      # parapets de la rampe
			_b("clair", Vector3(0.3, 1.1, 6.4), s * x, -0.62, Z1 + 3.05, 0.06, Vector3(-0.3217, 0, 0))
			_b("orange_p", Vector3(0.4, 0.14, 6.5), s * x, -0.05, Z1 + 3.05, 0.04, Vector3(-0.3217, 0, 0))
		_rambarde(at(s * 3.0, 0, Z1), at(s * 8.4, 0, Z1))
		_rambarde(at(s * 13.6, 0, Z1), at(s * (W - 0.1), 0, Z1))
		_rambarde(at(s * 3.0, 0, Z1), at(s * 3.0, 0, 19.6))
	for i in 24:      # garde-corps de l avancée
		var a := PI + (i - 12) * TAU / 24 * 0.83
		var b := PI + (i - 11) * TAU / 24 * 0.83
		_rambarde(at(sin(a) * 7.0, 0, 26.0 - cos(a) * 7.0), at(sin(b) * 7.0, 0, 26.0 - cos(b) * 7.0))
	# la baie géante
	for i in 5: _b("clair", Vector3(0.6, HT + 2.0, 0.8), -W + 4.0 + i * (W - 4.0) / 2.0, HT / 2 - 1.0, PF + 0.2, 0.08)
	for y: float in [7.4]: _b("clair", Vector3(W * 2, 0.4, 0.6), 0, y, PF + 0.2, 0.08)
	_b("mur", Vector3(W * 2 + 2, 1.6, 1.2), 0, FOSSE + 0.4, PF + 0.2, 0.05)
	_b("mur", Vector3(W * 2 + 2, 1.2, 1.2), 0, HT - 0.4, PF + 0.2, 0.05)
	# structure : grandes arches
	for i in 5:
		var z := 1.5 + i * (PF - 3.0) / 4.0
		for s: float in [-1.0, 1.0]:
			if i > 0: _b("titane", Vector3(1.0, HT + 2.0, 1.3), s * (W - 0.3), HT / 2 - 1.0, z, 0.1)
			_poutre("titane", at(s * (W - 0.3), HT - 5.0, z), at(s * (W - 6.0), HT - 0.6, z), 0.8, 0.6, 0.7, 0.06)
		_b("nervure", Vector3(W * 2, 0.8, 1.0), 0, HT - 0.4, z, 0.06)
	for x: float in [-13.0, 0.0, 13.0]:
		for i in 3:
			_b("fonce", Vector3(1.2, 0.24, 7.0), x, HT - 0.9, 7.0 + i * 13.5, 0.05)
			_b("rampe%d" % i, Vector3(0.9, 0.06, 6.6), x, HT - 1.05, 7.0 + i * 13.5, 0.01)
	# pupitres des opérateurs, en arc devant la baie
	for r: Array in [[14.0, 3], [19.5, 5]]:
		for i in int(r[1]):
			for s: float in [-1.0, 1.0]:
				var a := deg_to_rad(28.0 + i * (62.0 / (r[1] - 1))) * s
				var p := at(sin(a) * r[0], FOSSE, 22.0 + cos(a) * r[0] * 0.86)
				if absf(p.x) > W - 2.6 or Z0 - p.z > PF - 2.0: continue
				if TERMINAUX.any(func(t: Array) -> bool: return Vector2(t[0], t[2]).distance_to(Vector2(p.x, Z0 - p.z)) < 3.2): continue
				_pupitre(_tr(p, Vector3(0, PI - a, 0)))
	# murs latéraux : baies d ordinateurs, écrans
	for s: float in [-1.0, 1.0]:
		for i in 6:
			var z := 19.0 + i * 3.4
			_b("fonce", Vector3(1.0, 3.4, 2.8), s * (W - 0.6), FOSSE + 1.7, z, 0.08)
			for j in 4: _b("temoin" if (i + j) % 3 else "secours", Vector3(0.05, 0.06, 1.6), s * (W - 1.12), FOSSE + 0.8 + j * 0.7, z, 0.01)
		_b("pupitre", Vector3(0.5, 3.0, 17.0), s * (W - 0.3), 5.0, 28.0, 0.04)
		_b("clair", Vector3(0.7, 0.3, 17.4), s * (W - 0.3), 3.4, 28.0, 0.05)
		_b("clair", Vector3(0.7, 0.3, 17.4), s * (W - 0.3), 6.6, 28.0, 0.05)
	# table de la carte
	_revol("fonce", [Vector2(2.3, 0.0), Vector2(2.3, 0.2), Vector2(1.7, 0.5), Vector2(1.9, 0.95), Vector2(2.5, 1.1), Vector2(2.5, 1.2), Vector2(0, 1.2)], 40, _tr(at(0, 0, 25.0)))
	_revol("temoin", [Vector2(2.52, 1.12), Vector2(2.54, 1.12), Vector2(2.54, 1.17), Vector2(2.52, 1.17)], 40, _tr(at(0, 0, 25.0)))
	for e: Array in [[-9.0, 6.0, 0.3, "conteneur"], [9.5, 11.0, 0.0, "c"], [-6.0, 11.0, 1.4, "c"]]: _caisse_p(at(e[0], 0, e[1]), e[2])
	# à l est le sas du réacteur, à l ouest le réduit d où sortent les robots
	for s: float in [-1.0, 1.0]:
		for z: float in [PORTE_Z - 4.8, PORTE_Z + 4.8]: _b("rouge_p" if s > 0 else "orange_p", Vector3(0.7, 5.2, 0.8), s * (W - 0.2), 2.6, z, 0.12)
	_rep = _tr(at(-W, -F, PORTE_Z), Vector3(0, PI / 2, 0))
	volets.append(_reduit())
	_rep = Transform3D.IDENTITY
	_bouclier(at(-6.5, 0, 1.8))
	_bouclier(at(17.5, FOSSE, 17.5))
	_sas_sortie(_tr(at(W, -F, PORTE_Z), Vector3(0, -PI / 2, 0)) * _tr(Vector3(0, 0, 36.5)))

func _caisse_p(p: Vector3, cap: float) -> void:
	var t := _tr(p, Vector3(0, cap, 0))
	_xbox("clair", Vector3(2.9, 1.5, 1.4), t.translated_local(Vector3(0, 0.75, 0)), 0.09)
	for x: float in [-1.3, 1.3]: _xbox("fonce", Vector3(0.22, 1.6, 1.5), t.translated_local(Vector3(x, 0.8, 0)), 0.05)

func _pupitre(t: Transform3D) -> void:
	_xbox("fonce", Vector3(2.6, 0.9, 0.9), t.translated_local(Vector3(0, 0.45, 0)), 0.1)
	_xbox("clair", Vector3(2.8, 0.12, 1.2), t.translated_local(Vector3(0, 0.95, 0.1)) * _tr(Vector3.ZERO, Vector3(0.25, 0, 0)), 0.04)
	for x: float in [-0.85, 0.0, 0.85]:
		_xbox("fonce", Vector3(0.8, 0.55, 0.07), t.translated_local(Vector3(x, 1.5, -0.3)), 0.03)
		_xbox("ecran", Vector3(0.7, 0.45, 0.02), t.translated_local(Vector3(x, 1.5, -0.25)), 0.005)

# réduit fermé par un volet : ouverture en z = 0, le fond vers -Z
func _reduit() -> SlideDoor:
	_box("sol", Vector3(5.4, 0.6, 8.0), Vector3(0, F - 0.3, -4.5), Vector3.ZERO, 0.02)
	for s: float in [-1.0, 1.0]:
		_box("mur", Vector3(3.2, 5.0, 1.0), Vector3(s * 3.5, F + 2.5, -0.5), Vector3.ZERO, 0.03)
		_box("mur", Vector3(0.6, 4.6, 8.0), Vector3(s * 2.6, F + 2.3, -4.9), Vector3.ZERO, 0.03)
		_box("orange_p", Vector3(0.4, 4.2, 1.3), Vector3(s * 2.1, F + 2.1, -0.4), Vector3.ZERO, 0.08)
	_box("mur", Vector3(4.2, 1.0, 1.0), Vector3(0, F + 4.5, -0.5), Vector3.ZERO, 0.03)
	_box("fonce", Vector3(5.8, 0.6, 8.0), Vector3(0, F + 4.3, -4.9), Vector3.ZERO, 0.03)
	_box("fonce", Vector3(5.8, 4.6, 0.6), Vector3(0, F + 2.3, -9.0), Vector3.ZERO, 0.03)
	_box("orange_p", Vector3(4.6, 0.5, 1.3), Vector3(0, F + 4.2, -0.4), Vector3.ZERO, 0.08)
	_box("secours", Vector3(2.4, 0.1, 0.06), Vector3(0, F + 4.2, 0.28), Vector3.ZERO, 0.01)
	_box("danger", Vector3(3.8, 0.02, 1.4), Vector3(0, F + 0.012, 0.9), Vector3.ZERO, 0.005)
	_lumiere(Vector3(0, F + 3.4, -4.4), Color("ff9a4a"), 7.0, 2.5)
	return _porte(Vector3(0, F, -0.4), 3.8, 4.0)

func _fait_mat(k: String) -> Material:
	if k == "ecran":
		var m := ShaderMaterial.new()
		m.shader = load("res://shaders/ecran_poste.gdshader")
		return m
	return super(k)

func _apres() -> void:
	_st = {}
	_b("verre", Vector3(W * 2, HT + 1.0, 0.1), 0, HT / 2 - 0.7, PF + 0.3, 0.02)
	var mi := MeshInstance3D.new()
	mi.mesh = _mesh()
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	_solide(Vector3(W * 2 + 2, HT + 3.0, 2.4), at(0, HT / 2 - 1.0, PF + 1.4))
	for i in 3:
		for x: float in [-13.0, 0.0, 13.0]: _lampes[i].append(_omni(at(x, HT - 3.0, 7.0 + i * 13.5), Color("dce9f8"), 17.0, 0.0))
	for e: Array in [[-W + 1.2, 3.0, 13.0], [W - 1.2, 3.0, 13.0], [-W + 1.6, 0.6, 26.0], [W - 1.6, 0.6, 26.0], [-6.0, 3.4, 1.0], [6.0, 3.4, 1.0]]:
		_secours.append(_omni(at(e[0], e[1], e[2]), Color("ff9a4a"), 13.0, 2.6))
	for x: float in [-12.0, 0.0, 12.0]: _omni(at(x, 3.0, PF - 3.5), Color("b8c8e8"), 15.0, 1.5)      # clarté de la Lune
	_omni(at(0, 3.0, 25.0), Color("49b8ff"), 11.0, 2.2)
	# la station en hologramme
	var st := StationOrbitale.new()
	st.leger = true
	st.batir()
	_holo = Node3D.new()
	_holo.position = at(0, 3.2, 25.0)
	_holo.rotation.x = 0.4      # penchée vers l entrée : on voit l anneau
	add_child(_holo)
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/holo_station.gdshader")
	for g: MeshInstance3D in st.find_children("*", "MeshInstance3D", true, false):
		if g.mesh == null: continue
		var h := MeshInstance3D.new()
		h.mesh = g.mesh
		h.material_override = m
		h.scale = Vector3.ONE * 0.0108
		h.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_holo.add_child(h)
	st.free()

func _process(dt: float) -> void:
	super(dt)
	if visible: _holo.rotate_object_local(Vector3.UP, dt * 0.25)

func _regle(j: int, k: float) -> void:
	courant[j] = k
	_mlampe[j].emission_energy_multiplier = lerpf(0.02, 4.0, k)
	for o: OmniLight3D in _lampes[j]: o.light_energy = 5.5 * k
