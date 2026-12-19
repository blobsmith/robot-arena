class_name CrashCapsule
extends HardSurface
# Capsule écrasée de la Mer de Dunes (création originale) : coque en plaques dont certaines arrachées, bouclier thermique
# brûlé, trappe ouverte, terre soulevée, grand parachute posé sur le relief, suspentes et débris.
# Le nœud est au point d impact, sans rotation ; la capsule penche vers le parachute.

const H := 1.8             # demi-hauteur de la coque
const RB := 2.7            # rayon en bas
const RT := 1.3            # et en haut
const SECT := 14
const ROWS := [-1.72, -0.62, 0.62, 1.62]
const HATCH := 10          # plaques remplacées par la trappe : 10 et 11, rangée du milieu
const GONE := [Vector2i(0, 8), Vector2i(1, 7), Vector2i(2, 12), Vector2i(0, 3), Vector2i(1, 2)]
const CHUTE := Vector2(15.0, 10.0)
const CHUTE_R := 7.0
const GORES := 20

var zones: Zones
var _tilt: Transform3D

func gyl(x: float, z: float) -> float:     # sol, dans le repère du nœud
	var wx := position.x + x
	var wz := position.z + z
	var x0 := floorf(wx)
	var z0 := floorf(wz)
	var a := lerpf(zones.gy(x0, z0), zones.gy(x0 + 1, z0), wx - x0)      # gy() donne le point de la grille le plus proche
	var b := lerpf(zones.gy(x0, z0 + 1), zones.gy(x0 + 1, z0 + 1), wx - x0)
	return lerpf(a, b, wz - z0) - position.y

# sol le plus haut autour du point : une toile posée ne passe pas sous les bosses entre deux sommets
func top(x: float, z: float, r := 0.3) -> float:
	var y := gyl(x, z)
	for k in 6: y = maxf(y, gyl(x + cos(k * TAU / 6) * r, z + sin(k * TAU / 6) * r))
	return y

func _ready() -> void:
	var yaw := atan2(CHUTE.x, CHUTE.y)
	_tilt = Transform3D(Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, 0.72), Vector3(0, 1.15, 0))
	_hull()
	_hatch()
	_gear()
	var mi := _finish()
	mi.transform = _tilt
	var l := Label3D.new()
	l.text = "S-03"
	l.font_size = 96
	l.pixel_size = 0.0034
	l.outline_size = 0
	l.modulate = Color("22242a")
	l.shaded = true
	add_child(l)
	l.transform = _tilt * _on(12.5 * TAU / SECT, 0.1, 0.085)
	var cs := CollisionShape3D.new()
	cs.shape = zones.cyl(RT, H * 2, 24, RB).create_convex_shape(true, false)
	cs.transform = _tilt
	add_child(cs)
	_soil()
	_chute()
	_debris()

func _mat(k: String) -> Material:
	match k:
		"coque": return _burnt(Color("d8d3c8"), 0.15, 0.45, 1.0, Vector2(-2.3, 0.5))
		"orange": return _burnt(Color("d8622a"), 0.1, 0.5, 1.0, Vector2(-2.3, 0.5))
		"dessous": return BuildingSkin.worn(Color("5a4a30"), 0.75, 0.42, 0.3, 0.2)      # isolant cuivré sous les plaques
		"bouclier": return _burnt(Color("3a2a20"), 0.0, 0.9, 0.5, Vector2(-2.6, -0.9))
		"sombre": return BuildingSkin.worn(Color("24262a"), 0.4, 0.5, 0.6, 0.4)
		"noir": return BuildingSkin.worn(Color("060708"), 0.0, 0.9, 0.0, 0.0)
		"acier": return BuildingSkin.worn(Color("9a9da2"), 0.85, 0.32, 0.4, 0.3)
		"vitre": return BuildingSkin.worn(Color("0b1216"), 0.0, 0.1, 0.0, 0.2)
		"corde": return BuildingSkin.worn(Color("cfc7b4"), 0.0, 0.9, 0.0, 0.3)
	var m := StandardMaterial3D.new()
	m.albedo_color = Color("ffb45a") if k == "voyant" else Color("7fdcff")
	m.emission_enabled = true
	m.emission = m.albedo_color
	m.emission_energy_multiplier = 2.2
	return m

func _burnt(c: Color, metal: float, rough: float, chips: float, b: Vector2) -> ShaderMaterial:
	var m := BuildingSkin.worn(c, metal, rough, chips, 0.45).duplicate() as ShaderMaterial
	m.set_shader_parameter("brule", b)
	return m

# ---------------- coque
func _r(y: float) -> float:
	return lerpf(RB, RT, (y + H) / (2 * H))

func _n(a: float) -> Vector3:
	return Vector3(cos(a) * 2 * H, RB - RT, sin(a) * 2 * H).normalized()

func _p(a: float, y: float, o: float) -> Vector3:
	return Vector3(cos(a) * _r(y), y, sin(a) * _r(y)) + _n(a) * o

# repère posé sur la coque : Z vers l extérieur, Y le long de la pente
func _on(a: float, y: float, o: float) -> Transform3D:
	var z := _n(a)
	var x := Vector3.UP.cross(z).normalized()
	return Transform3D(Basis(x, z.cross(x), z), _p(a, y, o))

func _plate(k: String, a0: float, a1: float, y0: float, y1: float, o0: float, o1: float) -> void:
	var st := _surf(k)
	var n := 5
	var b := 0.025
	for i in n:
		var t0 := lerpf(a0, a1, float(i) / n)
		var t1 := lerpf(a0, a1, float(i + 1) / n)
		_tri(st, _p(t0, y0 + b, o1), _p(t0, y1 - b, o1), _p(t1, y1 - b, o1), _n(t0), _n(t0), _n(t1))
		_tri(st, _p(t0, y0 + b, o1), _p(t1, y1 - b, o1), _p(t1, y0 + b, o1), _n(t0), _n(t1), _n(t1))
		for s: float in [-1.0, 1.0]:
			var ye := y0 if s < 0 else y1
			var nn := (_n((t0 + t1) / 2) + Vector3.UP * s).normalized()
			_flat(st, [_p(t0, ye, o0), _p(t1, ye, o0), _p(t1, ye - s * b, o1), _p(t0, ye - s * b, o1)], nn, 1.0)
	for s: float in [-1.0, 1.0]:
		var ae := a0 if s < 0 else a1
		var side := Vector3(-sin(ae), 0, cos(ae)) * s
		_flat(st, [_p(ae, y0, o0), _p(ae, y1, o0), _p(ae, y1 - b, o1), _p(ae, y0 + b, o1)], side, 1.0)

func _hull() -> void:
	_turn("dessous", [Vector2(RB - 0.06, -H), Vector2(RT - 0.06, H)], 56)
	for row in 3:
		for i in SECT:
			if Vector2i(row, i) in GONE or (row == 1 and i in [HATCH, HATCH + 1]): continue
			var g := 0.02
			var k := "orange" if (row == 2 and i % 7 in [2, 3]) or (row == 0 and i % 7 == 5) else "coque"
			_plate(k, (i + 0.0) * TAU / SECT + g / 2, (i + 1.0) * TAU / SECT - g / 2, ROWS[row] + 0.025, ROWS[row + 1] - 0.025, -0.03, 0.06)
			for e: Vector2 in [Vector2(0.12, 0.1), Vector2(0.88, 0.1), Vector2(0.12, 0.9), Vector2(0.88, 0.9)]:   # rivets
				var a := (i + e.x) * TAU / SECT
				var y := lerpf(ROWS[row], ROWS[row + 1], e.y)
				_cyl("acier", _p(a, y, 0.05), _p(a, y, 0.075), 0.025, 6)
	# membrures visibles là où les plaques manquent
	for g: Vector2i in GONE:
		for q in 3:
			var a := (g.y + 0.2 + q * 0.3) * TAU / SECT
			_cyl("sombre", _p(a, ROWS[g.x] + 0.05, 0.0), _p(a, ROWS[g.x + 1] - 0.05, 0.0), 0.035, 8)
		var ym: float = (ROWS[g.x] + ROWS[g.x + 1]) / 2
		_cyl("acier", _p(g.y * TAU / SECT, ym, 0.0), _p((g.y + 1) * TAU / SECT, ym, 0.0), 0.03, 8)
	# plaque tordue, encore accrochée par un bord
	var t := _on(8.5 * TAU / SECT, -0.75, 0.3)
	_xbox("coque", Vector3(1.0, 0.8, 0.05), t * Transform3D(Basis(Vector3.RIGHT, 0.75), Vector3(0, -0.2, 0.12)), 0.02)
	# bouclier thermique : jante puis calotte
	_turn("bouclier", [Vector2(0.0, -2.62), Vector2(0.8, -2.58), Vector2(1.6, -2.42), Vector2(2.25, -2.18), Vector2(2.68, -1.98), Vector2(2.82, -1.86), Vector2(2.78, -1.74), Vector2(2.6, -1.7)], 56)
	for i in 56:
		if i % 2 == 0: _xbox("acier", Vector3(0.05, 0.1, 0.05), _on(i * TAU / 56, -1.66, 0.08), 0.01)
	# col, logement du parachute (vide)
	_turn("sombre", [Vector2(RT + 0.08, 1.6), Vector2(RT + 0.1, 1.78), Vector2(1.12, 1.9), Vector2(1.06, 2.2), Vector2(0.96, 2.24), Vector2(0.9, 2.2), Vector2(0.88, 1.75)], 40)
	_turn("noir", [Vector2(0.95, 1.8), Vector2(0.001, 1.8)], 40)
	for i in 8:
		var a := i * TAU / 8
		_cyl("acier", Vector3(cos(a) * 1.12, 1.85, sin(a) * 1.12), Vector3(cos(a) * 1.08, 2.2, sin(a) * 1.08), 0.04, 8)

func _hatch() -> void:
	var t := _on((HATCH + 1.0) * TAU / SECT, 0.0, 0.0)
	_xbox("noir", Vector3(1.2, 1.0, 0.04), t * Transform3D(Basis(), Vector3(0, 0, 0.0)), 0.01)
	for s: float in [-1.0, 1.0]:
		_xbox("acier", Vector3(0.14, 1.26, 0.2), t * Transform3D(Basis(), Vector3(s * 0.66, 0, 0.02)), 0.03)
		_xbox("acier", Vector3(1.46, 0.14, 0.2), t * Transform3D(Basis(), Vector3(0, s * 0.58, 0.02)), 0.03)
		_xbox("coque", Vector3(0.16, 1.16, 0.1), t * Transform3D(Basis(), Vector3(s * 0.82, 0, -0.06)), 0.02)
	for i in 4: _xbox("voyant" if i % 3 else "ecran", Vector3(0.12, 0.05, 0.02), t * Transform3D(Basis(), Vector3(-0.35 + i * 0.22, 0.32, 0.025)), 0.005)
	_xbox("ecran", Vector3(0.34, 0.2, 0.02), t * Transform3D(Basis(), Vector3(0.2, 0.08, 0.025)), 0.005)
	# porte, ouverte sur ses charnières
	var d := t * Transform3D(Basis(Vector3.UP, -2.0), Vector3(0.74, 0, 0.14))
	_xbox("coque", Vector3(1.26, 1.1, 0.12), d * Transform3D(Basis(), Vector3(-0.66, 0, 0)), 0.04)
	_xbox("sombre", Vector3(1.0, 0.86, 0.06), d * Transform3D(Basis(), Vector3(-0.66, 0, -0.08)), 0.02)
	_xbox("acier", Vector3(0.5, 0.06, 0.06), d * Transform3D(Basis(Vector3.BACK, 0.5), Vector3(-0.66, 0, -0.15)), 0.01)
	for s: float in [-1.0, 1.0]:
		var h := t * Vector3(0.74, s * 0.35, 0.14)
		_cyl("acier", h - t.basis.y * 0.1, h + t.basis.y * 0.1, 0.05, 10)

func _gear() -> void:
	# hublots
	for i: int in [1, 5, 13]:
		var t := _on((i + 0.5) * TAU / SECT, 0.05, 0.06)
		if i == 13: t = _on(13.5 * TAU / SECT, 1.1, 0.06)
		var z := t.basis.z
		_cyl("acier", t.origin, t.origin + z * 0.07, 0.31, 24)
		_cyl("vitre", t.origin + z * 0.05, t.origin + z * 0.085, 0.23, 24)
		for q in 8:
			var o := t * Vector3(cos(q * TAU / 8) * 0.27, sin(q * TAU / 8) * 0.27, 0.06)
			_cyl("sombre", o, o + z * 0.03, 0.02, 6)
	# petits moteurs d orientation
	for i: int in [1, 4, 9, 12]:
		var t := _on((i + 0.0) * TAU / SECT, -1.15, 0.06)
		_xbox("sombre", Vector3(0.5, 0.36, 0.14), t * Transform3D(Basis(), Vector3(0, 0, 0.05)), 0.03)
		for s: float in [-1.0, 1.0]:
			_cyl("acier", t * Vector3(s * 0.12, 0, 0.08), t * Vector3(s * 0.12, 0, 0.24), 0.08, 14)
			_cyl("noir", t * Vector3(s * 0.12, 0, 0.235), t * Vector3(s * 0.12, 0, 0.245), 0.06, 14)
	# poignées et antenne pliée
	for q in 3:
		var t := _on(9.5 * TAU / SECT, 0.75 + q * 0.28, 0.06)
		_cyl("acier", t * Vector3(-0.2, 0, 0.1), t * Vector3(0.2, 0, 0.1), 0.02, 8)
		for s: float in [-1.0, 1.0]: _cyl("acier", t * Vector3(s * 0.2, 0, 0), t * Vector3(s * 0.2, 0, 0.1), 0.02, 8)
	var an := Vector3(0.7, 2.2, -0.7)
	_cyl("acier", an, an + Vector3(0.1, 0.7, -0.1), 0.025, 8)
	_cyl("acier", an + Vector3(0.1, 0.7, -0.1), an + Vector3(0.7, 1.0, -0.5), 0.02, 8)

# ---------------- sol labouré et brûlé
func _soil() -> void:
	var back := -Vector3(CHUTE.x, 0, CHUTE.y).normalized()
	var side := back.cross(Vector3.UP)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color("ffecd6") if Mars.lune() else Color("c07a4c")
	mat.albedo_texture = load("res://assets/sols/lune/rocaille_couleur.webp")
	mat.normal_enabled = true
	mat.normal_texture = load("res://assets/sols/lune/rocaille_relief.webp")
	mat.roughness = 0.95
	mat.uv1_triplanar = true
	mat.uv1_scale = Vector3.ONE * 0.3
	# bourrelet de terre devant le bouclier
	for e: Array in [[2.6, 0.0, 2.3, 1.0], [1.9, 2.3, 1.8, 0.8], [1.9, -2.3, 1.9, 0.85], [0.3, 3.2, 1.3, 0.5], [0.3, -3.2, 1.2, 0.45]]:
		var p: Vector3 = back * e[0] + side * e[1]
		var m := MeshInstance3D.new()
		m.mesh = heap(e[2], e[3], int(e[2] * 10 + e[1] * 7))
		m.material_override = mat
		m.position = Vector3(p.x, gyl(p.x, p.z) - 0.05, p.z)
		add_child(m)
	# trace de brûlé
	var g := Gradient.new()
	g.set_color(0, Color(0.02, 0.018, 0.016, 0.9))
	g.set_color(1, Color(0.02, 0.018, 0.016, 0.0))
	g.add_point(0.45, Color(0.02, 0.018, 0.016, 0.6))
	var gt := GradientTexture2D.new()
	gt.gradient = g
	gt.fill = GradientTexture2D.FILL_RADIAL
	gt.fill_from = Vector2(0.5, 0.5)
	gt.fill_to = Vector2(1.0, 0.5)
	var d := Decal.new()
	d.texture_albedo = gt
	d.size = Vector3(9, 8, 17)
	d.cull_mask = 1
	d.position = back * 3.5
	d.rotation.y = atan2(back.x, back.z)
	d.distance_fade_enabled = true
	d.distance_fade_begin = 120.0
	add_child(d)

# ---------------- parachute
func _cloth_y(a: float, d: float) -> float:     # hauteur de la toile au-dessus du sol (jamais négative)
	var rid := absf(sin(a * GORES / 2.0))                     # bourrelets entre les fuseaux
	var y := 0.05 + 0.16 * rid * smoothstep(0.05, 0.5, d)
	y += 0.22 * pow(absf(sin(a * 3.0 + d * 5.0)), 2.0) * d
	y += 0.75 * exp(-pow((d - 0.45) * 4.0, 2.0)) * pow(maxf(0.0, sin(a * 1.0 + 0.6)), 2.0)   # poche encore gonflée
	y += 0.35 * exp(-pow((d - 0.7) * 5.0, 2.0)) * pow(maxf(0.0, sin(a * 2.0 - 1.0)), 3.0)
	return y

func _edge(a: float) -> float:      # contour irrégulier, un peu étiré
	return CHUTE_R * (1.0 + 0.10 * sin(a * 3.0 + 1.0) + 0.05 * sin(a * 7.0) - 0.05 * absf(cos(a * GORES / 2.0)))

func _cloth(a: float, d: float) -> Vector3:
	var r := _edge(a) * d
	var x := CHUTE.x + cos(a) * r
	var z := CHUTE.y + sin(a) * r * 0.82
	return Vector3(x, top(x, z) + _cloth_y(a, d), z)

func _chute() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var sub := 6
	var nr := 26
	for f in GORES:
		var col := Color("d9602a") if f % 4 < 2 else Color("ece7dc")
		col.a = float(f) / GORES
		var g := []
		for i in sub + 1:
			var a := (f + float(i) / sub) * TAU / GORES
			var row := []
			for j in nr + 1: row.append(_cloth(a, lerpf(0.06, 1.0, float(j) / nr)))
			g.append(row)
		for i in sub:
			for j in nr:
				for e: Vector2i in [Vector2i(0, 0), Vector2i(1, 1), Vector2i(0, 1), Vector2i(0, 0), Vector2i(1, 0), Vector2i(1, 1)]:
					st.set_color(col)
					st.set_uv(Vector2(float(i + e.x) / sub, float(j + e.y) / nr))
					st.set_smooth_group(0)
					st.add_vertex(g[i + e.x][j + e.y])
	st.generate_normals()
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/parachute.gdshader")
	BuildingSkin._make_noise()
	m.set_shader_parameter("bruit", BuildingSkin._noise)
	m.set_shader_parameter("poussiere", Color("8d8d90") if Mars.lune() else Color("b0714a"))
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = m
	add_child(mi)
	# suspentes : tendues au départ, puis posées au sol jusqu au bord de la toile
	var from := _tilt * Vector3(0, 2.1, 0.3)
	for f in GORES:
		var a := f * TAU / GORES
		var to := _cloth(a, 0.99)
		if Vector2(to.x, to.z).length() > Vector2(CHUTE.x, CHUTE.y).length() + 2.0: continue   # celles de derrière sont sous la toile
		var prev := from
		for s in range(1, 17):
			var t := s / 16.0
			var p := from.lerp(to, t)
			p += Vector3(-CHUTE.y, 0, CHUTE.x).normalized() * sin(t * PI) * sin(f * 2.4) * 0.9
			p.y = maxf(lerpf(from.y, to.y, minf(t * 2.2, 1.0)) - sin(minf(t * 2.2, 1.0) * PI) * 0.35, top(p.x, p.z, 0.15) + 0.03)
			if s == 16: p = to
			_cyl("corde", prev, p, 0.018, 5)
			prev = p

func _debris() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 77
	var back := -Vector3(CHUTE.x, 0, CHUTE.y).normalized()
	for k in 18:
		var dir := back.rotated(Vector3.UP, rng.randf_range(-1.5, 1.5))
		var p := dir * rng.randf_range(4.5, 14.0)
		var b := Basis(Vector3.UP, rng.randf() * TAU) * Basis(Vector3.RIGHT, rng.randf_range(-0.35, 0.35))
		var t := Transform3D(b, Vector3(p.x, gyl(p.x, p.z) + 0.12, p.z))
		match k % 6:
			0, 1, 2:         # plaque pliée
				var w := rng.randf_range(0.5, 1.0)
				var c := "orange" if k % 5 == 0 else "coque"
				_xbox(c, Vector3(w, 0.05, 0.7), t, 0.015)
				_xbox(c, Vector3(w, 0.05, 0.5), t * Transform3D(Basis(Vector3.RIGHT, -0.7), Vector3(0, 0.15, 0.53)), 0.015)
			3:               # poutrelle
				for s: float in [-1.0, 1.0]: _cyl("acier", t * Vector3(-0.8, 0, s * 0.14), t * Vector3(0.8, 0, s * 0.14), 0.03, 8)
				for q in 5: _cyl("acier", t * Vector3(-0.8 + q * 0.35, 0, -0.14), t * Vector3(-0.6 + q * 0.35, 0, 0.14), 0.02, 6)
			4:               # réservoir
				_cyl("acier", t * Vector3(-0.35, 0.12, 0), t * Vector3(0.35, 0.12, 0), 0.24, 20)
				for s: float in [-1.0, 1.0]: _cyl("sombre", t * Vector3(s * 0.25 - 0.03, 0.12, 0), t * Vector3(s * 0.25 + 0.03, 0.12, 0), 0.26, 20)
			5:               # boîtier électronique
				_xbox("sombre", Vector3(0.5, 0.3, 0.36), t, 0.03)
				for q in 3: _cyl("acier", t * Vector3(-0.15 + q * 0.15, 0, 0.18), t * Vector3(-0.1 + q * 0.2, -0.05, 0.5), 0.015, 6)
	_finish()
