class_name BatHangar
extends BaseLunaire
# Hangar à demi enterré : portail biaisé, couloir éclairé, deux ailes basses à nervures, talus de régolithe
# et rampe de déploiement à rails du côté +Z. 26 m de large.

const L := 3.2            # demi-largeur du portail
const H := 4.4            # hauteur du passage

func _ready() -> void:
	_portail()
	_couloir()
	for s: float in [-1.0, 1.0]: _aile(s)
	_toit()
	_rampe()
	_eclairage()
	_finish()
	_talus()

# éclairage des façades (voir BaseLunaire._applique)
func _eclairage() -> void:
	for s: float in [-1.0, 1.0]: _applique(Vector3(s * 9.0, 3.25, 1.62), Vector3.BACK, 1.1, 8.0)

func _portail() -> void:
	var j := [Vector2(-9.5, -1.0), Vector2(6.4, -1.0), Vector2(6.2, 0.4), Vector2(3.4, 6.0), Vector2(-6.5, 6.0), Vector2(-9.2, 3.6)]
	for s: float in [-1.0, 1.0]:
		_ext("clair", j, _long_x(s * (L + 0.75)), 1.5, 0.18)
		_solide_ext(j, _long_x(s * (L + 0.75)), 1.5)
		# renfort extérieur et liseré lumineux
		_ext("titane", [Vector2(3.0, -1.0), Vector2(7.2, -1.0), Vector2(7.0, 0.3), Vector2(4.9, 4.4), Vector2(3.0, 4.4)], _long_x(s * (L + 1.75)), 0.55, 0.1)
		_xbox("cyan", Vector3(0.08, 4.2, 0.06), _tr(Vector3(s * (L + 0.12), 2.5, 5.13), Vector3(-0.464, 0, 0)), 0.01)
		_xbox("danger", Vector3(1.3, 0.8, 0.06), _tr(Vector3(s * (L + 0.75), 0.75, 6.07), Vector3(-0.464, 0, 0)), 0.01)
		_xbox("noir", Vector3(0.7, 0.9, 0.08), _tr(Vector3(s * (L + 0.75), 3.0, 4.93), Vector3(-0.464, 0, 0)), 0.03)
		_xbox("orange", Vector3(0.4, 0.1, 0.08), _tr(Vector3(s * (L + 0.75), 3.75, 4.57), Vector3(-0.464, 0, 0)), 0.01)
	_ext("beton", [Vector2(-8.0, H), Vector2(4.0, H), Vector2(3.4, 5.7), Vector2(-6.6, 5.7)], _long_x(0), L * 2 + 0.2, 0.05)
	_solide_ext([Vector2(-8.0, H), Vector2(4.0, H), Vector2(3.4, 5.7), Vector2(-6.6, 5.7)], _long_x(0), L * 2 + 0.2)
	_ext("beton", [Vector2(-9.4, -1.0), Vector2(-8.0, -1.0), Vector2(-8.0, H), Vector2(-6.8, 5.6), Vector2(-9.0, 3.6)], _long_x(0), L * 2 + 0.2, 0.05)
	_solide_ext([Vector2(-9.4, -1.0), Vector2(-8.0, -1.0), Vector2(-8.0, H), Vector2(-9.0, 3.6)], _long_x(0), L * 2 + 0.2)
	# linteau et visière
	_ext("clair", [Vector2(2.4, H - 0.15), Vector2(4.75, H - 0.15), Vector2(3.9, 5.95), Vector2(2.4, 5.95)], _long_x(0), L * 2 + 0.1, 0.12)
	_xbox("cyan", Vector3(4.6, 0.1, 0.06), _tr(Vector3(0, 5.1, 4.38), Vector3(-0.5, 0, 0)), 0.01)
	_xbox("noir", Vector3(5.4, 0.36, 0.06), _tr(Vector3(0, 4.66, 4.57), Vector3(-0.5, 0, 0)), 0.02)

func _couloir() -> void:
	_box("fonce", Vector3(L * 2, 0.6, 14.4), Vector3(0, -0.05, -0.9), Vector3.ZERO, 0.03)
	_solide(Vector3(L * 2, 0.6, 14.4), Vector3(0, -0.05, -0.9))
	for s: float in [-1.0, 1.0]:
		_box("acier", Vector3(0.16, 0.14, 14.2), Vector3(s * 1.1, 0.3, -0.8), Vector3.ZERO, 0.02)
		_box("grille", Vector3(1.7, 0.05, 14.0), Vector3(s * 2.25, 0.27, -0.9), Vector3.ZERO, 0.01)
		_box("cyan", Vector3(0.05, 0.08, 12.0), Vector3(s * (L - 0.03), 1.0, -1.8), Vector3.ZERO, 0.01)
		_coude("acier", [Vector3(s * (L - 0.25), 3.0, 3.0), Vector3(s * (L - 0.25), 3.0, -7.8)], 0.1)
		_coude("jaune", [Vector3(s * (L - 0.22), 2.72, 3.0), Vector3(s * (L - 0.22), 2.72, -7.8)], 0.07)
	for i in 5:
		var z := 2.4 - i * 2.35
		for s: float in [-1.0, 1.0]:
			_box("titane", Vector3(0.42, 3.4, 0.6), Vector3(s * (L - 0.18), 1.9, z), Vector3.ZERO, 0.06)
			_xbox("titane", Vector3(0.42, 1.75, 0.6), _tr(Vector3(s * (L - 0.68), 3.9, z), Vector3(0, 0, s * 0.7)), 0.06)
			_box("blanche", Vector3(0.05, 1.6, 0.12), Vector3(s * (L - 0.41), 1.9, z), Vector3.ZERO, 0.01)
		_box("titane", Vector3(4.4, 0.34, 0.6), Vector3(0, H - 0.15, z), Vector3.ZERO, 0.05)
		_box("blanche", Vector3(1.7, 0.05, 0.16), Vector3(0, H - 0.34, z), Vector3.ZERO, 0.01)
	# porte blindée du fond, en deux battants à dents
	for s: float in [-1.0, 1.0]:
		_box("clair", Vector3(L - 0.1, H, 0.3), Vector3(s * (L / 2), 2.2, -7.85), Vector3.ZERO, 0.08)
		for i in 3: _box("titane", Vector3(L - 0.5, 0.5, 0.14), Vector3(s * (L / 2 + 0.1), 0.9 + i * 1.3, -7.65), Vector3.ZERO, 0.06)
		_box("danger", Vector3(0.26, H, 0.05), Vector3(s * 0.2, 2.2, -7.68), Vector3.ZERO, 0.01)
	_box("rouge", Vector3(0.7, 0.14, 0.08), Vector3(0, 3.9, -7.62), Vector3.ZERO, 0.02)
	_lumiere(Vector3(0, 3.4, 0.8), Color("bfeaf5"), 8.0, 1.8)
	_lumiere(Vector3(0, 3.4, -5.0), Color("8fdcec"), 8.0, 2.0)

func _aile(s: float) -> void:
	var p := [Vector2(-7.4, -1.0), Vector2(2.7, -1.0), Vector2(2.5, 0.3), Vector2(1.5, 3.7), Vector2(-5.9, 3.7), Vector2(-7.2, 0.4)]
	var x := s * 8.7
	_ext("beton", p, _long_x(x), 8.0, 0.2)
	_solide_ext(p, _long_x(x), 8.0)
	for i in 4:
		var xi := s * (5.4 + i * 2.35)
		_ext("nervure", [Vector2(-7.9, -1.0), Vector2(3.2, -1.0), Vector2(3.0, 0.4), Vector2(1.95, 4.05), Vector2(-6.2, 4.05), Vector2(-7.6, 0.4)], _long_x(xi), 0.62, 0.14)
		if i == 3: continue
		var t := _tr(Vector3(xi + s * 1.175, 1.95, 2.1), Vector3(-0.286, 0, 0))
		if i == 0:
			_xbox("fonce", Vector3(1.3, 2.3, 0.14), t, 0.05)
			_xbox("vitre", Vector3(0.7, 0.35, 0.16), t.translated_local(Vector3(0, 0.6, 0.03)), 0.04)
			_xbox("orange", Vector3(0.24, 0.08, 0.1), t.translated_local(Vector3(0.42, 0, 0.06)), 0.01)
		else: _aeration(t * Vector3(0, 0.1, 0.05), 1.35, 1.2, t.basis.z)
	_ext("titane", [Vector2(-6.6, -1.0), Vector2(1.9, -1.0), Vector2(1.7, 0.4), Vector2(0.8, 3.2), Vector2(-5.2, 3.2), Vector2(-6.4, 0.4)], _long_x(s * 12.85), 0.5, 0.12)
	_aeration(Vector3(s * 13.12, 1.6, -2.4), 3.0, 1.4, Vector3(s, 0, 0))
	# caisses et coffrets au pied du portail
	_box("fonce", Vector3(0.9, 1.3, 0.7), Vector3(s * 5.9, 0.6, 3.6), Vector3(0, 0.1, 0), 0.08)
	_box("titane", Vector3(0.7, 0.8, 0.6), Vector3(s * 6.8, 0.38, 3.5), Vector3(0, -0.2, 0), 0.06)
	_solide(Vector3(1.8, 1.4, 0.8), Vector3(s * 6.3, 0.6, 3.6))

func _toit() -> void:
	for x: float in [-1.6, 1.6]:
		for z: float in [-4.6, -2.0]:
			_box("fonce", Vector3(1.9, 0.12, 1.9), Vector3(x, 5.75, z), Vector3.ZERO, 0.04)
			_box("clair", Vector3(1.6, 0.14, 1.6), Vector3(x, 5.8, z), Vector3.ZERO, 0.05)
			_cyl("jaune", Vector3(x - 0.3, 5.92, z), Vector3(x + 0.3, 5.92, z), 0.03, 8)
	_box("titane", Vector3(5.6, 0.1, 1.5), Vector3(0, 5.74, 1.2), Vector3.ZERO, 0.03)
	for i in 6: _box("noir", Vector3(0.7, 0.06, 1.2), Vector3(-2.25 + i * 0.9, 5.8, 1.2), Vector3.ZERO, 0.02)
	# mâts à droite
	_treillis(Vector3(5.6, 3.7, -3.2), 6.5, 0.9)
	_antenne(Vector3(5.6, 10.2, -3.2), 2.6)
	_antenne(Vector3(6.6, 4.0, -4.4), 6.4)
	# groupes électrogènes à droite, ventilation à gauche
	for i in 3:
		var c := Vector3(8.0 + i * 1.75, 4.45, -1.6)
		_revol("titane", [Vector2(0, -1.5), Vector2(0.5, -1.5), Vector2(0.68, -1.3), Vector2(0.68, 1.3), Vector2(0.5, 1.5), Vector2(0, 1.5)], 24, Transform3D(Basis(Vector3.RIGHT, PI / 2), c))
		for z: float in [-0.9, 0.0, 0.9]: _revol("fonce", [Vector2(0.67, z - 0.08), Vector2(0.75, z - 0.05), Vector2(0.75, z + 0.05), Vector2(0.67, z + 0.08)], 24, Transform3D(Basis(Vector3.RIGHT, PI / 2), c))
		_box("fonce", Vector3(1.0, 0.4, 2.4), c - Vector3(0, 0.6, 0), Vector3.ZERO, 0.05)
	_coude("acier", [Vector3(11.5, 5.0, -3.2), Vector3(7.0, 5.0, -3.2), Vector3(7.0, 3.6, -3.2)], 0.1)
	for i in 3:
		var c := Vector3(-7.2 - i * 2.1, 3.7, -2.2)
		_box("titane", Vector3(1.5, 0.9, 2.6), c + Vector3(0, 0.45, 0), Vector3.ZERO, 0.1)
		_aeration(c + Vector3(0, 0.45, 1.32), 1.2, 0.55, Vector3.BACK)
		_revol("noir", [Vector2(0.5, 0.9), Vector2(0.5, 1.02), Vector2(0.4, 1.02), Vector2(0.4, 0.92), Vector2(0, 0.92)], 20, _tr(c))

func _rampe() -> void:
	var p := [Vector2(6.2, -1.0), Vector2(14.2, -1.0), Vector2(14.2, 0.02), Vector2(6.2, 0.25)]
	_ext("titane", p, _long_x(0), 7.6, 0.06)
	_solide_ext(p, _long_x(0), 7.6)
	var inc := atan2(0.23, 8.0)
	for i in 4:
		for s: float in [-1.0, 1.0]: _xbox("grille", Vector3(1.5, 0.05, 1.7), _tr(Vector3(s * 2.35, 0.225 - i * 0.056, 7.4 + i * 1.95), Vector3(inc, 0, 0)), 0.01)
		_xbox("grille", Vector3(1.7, 0.05, 1.7), _tr(Vector3(0, 0.225 - i * 0.056, 7.4 + i * 1.95), Vector3(inc, 0, 0)), 0.01)
	for s: float in [-1.0, 1.0]:
		_xbox("acier", Vector3(0.18, 0.16, 8.0), _tr(Vector3(s * 1.1, 0.18, 10.2), Vector3(inc, 0, 0)), 0.02)
		_box("acier", Vector3(0.18, 0.2, 4.4), Vector3(s * 1.1, 0.02, 16.3), Vector3.ZERO, 0.02)
		_xbox("danger", Vector3(0.36, 0.08, 8.0), _tr(Vector3(s * 3.55, 0.16, 10.2), Vector3(inc, 0, 0)), 0.02)
		_garde([Vector3(s * 3.7, 0.2, 6.8), Vector3(s * 3.7, 0.04, 13.6)], 1.05)
		_solide(Vector3(0.12, 1.2, 6.9), Vector3(s * 3.7, 0.6, 10.2))
		# bornes lumineuses
		for z: float in [14.6]:
			_revol("noir", [Vector2(0.26, -0.2), Vector2(0.26, 0.12), Vector2(0.12, 0.2), Vector2(0.12, 0.85), Vector2(0, 0.85)], 14, _tr(Vector3(s * 4.1, 0, z)))
			_revol("jaune", [Vector2(0.125, 0.4), Vector2(0.14, 0.42), Vector2(0.14, 0.58), Vector2(0.125, 0.6)], 14, _tr(Vector3(s * 4.1, 0, z)))
			_feu(Vector3(s * 4.1, 0.88, z), 0.12)
	for i in 4: _box("beton", Vector3(3.0, 0.2, 0.5), Vector3(0, -0.06, 15.0 + i * 1.05), Vector3.ZERO, 0.05)

# talus de régolithe contre l arrière et les bouts des ailes
func _talus() -> void:
	var n := FastNoiseLite.new()
	n.seed = 12
	n.frequency = 0.12
	var h := func(x: float, z: float) -> float:
		var bord := maxf(maxf(absf(x) - 13.2, 0.0), 0.0)
		var ar := maxf(-7.6 - z, 0.0)
		var d := sqrt(bord * bord + ar * ar)
		var avant := smoothstep(2.4, -3.5, z + n.get_noise_2d(x * 2, 5) * 1.5)      # rien devant la façade
		return 3.5 * avant * (1.0 - smoothstep(0.0, 5.0, d + n.get_noise_2d(x * 1.5, z * 1.5) * 2.0)) + n.get_noise_2d(x * 5, z * 5) * 0.35 * avant - 0.35 - maxf(d - 3.5, 0.0) * 0.9      # les bords plongent sous le sol, même s il descend
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(0)
	var pas := 0.6
	for i in 72:
		for j in 34:
			var x := -21.6 + i * pas
			var z := -17.0 + j * pas
			var c := Vector2(x + pas / 2, z + pas / 2)
			if absf(c.x) < 12.4 and c.y > -6.2: continue        # sous le bâtiment
			for q: Vector2 in [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 0), Vector2(1, 1), Vector2(0, 1)]:
				var px := x + q.x * pas
				var pz := z + q.y * pas
				st.add_vertex(Vector3(px, h.call(px, pz), pz))
	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = sol()
	add_child(mi)
	var cs := CollisionShape3D.new()
	cs.shape = mi.mesh.create_trimesh_shape()
	add_child(cs)

static func sol() -> StandardMaterial3D:
	if _mats.has("sol"): return _mats["sol"]
	var m := StandardMaterial3D.new()
	m.albedo_texture = load("res://assets/sols/lune/rocaille_couleur.webp")
	m.normal_enabled = true
	m.normal_texture = load("res://assets/sols/lune/rocaille_relief.webp")
	m.uv1_triplanar = true
	m.uv1_world_triplanar = true
	m.uv1_scale = Vector3.ONE * 0.07
	m.roughness = 1.0
	_mats["sol"] = m
	return m
