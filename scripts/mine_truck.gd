class_name MineTruck
extends HardSurface
# Porteur de minerai lunaire (création originale) : coque galbée, cockpit en bulle, six roues métalliques sans air sur bras articulés,
# benne remplie de minerai violet. Tout est construit ici, puis fondu en un seul maillage, une surface par matière.
# L avant regarde vers +Z.

const R := 1.15           # rayon des roues
const AXES := [Vector3(-2.05, R, -3.2), Vector3(2.05, R, -3.2), Vector3(-2.05, R, -0.55), Vector3(2.05, R, -0.55), Vector3(-2.05, R, 2.9), Vector3(2.05, R, 2.9)]
var debat := [0.0, 0.0, 0.0, 0.0, 0.0, 0.0]     # hauteur de chaque roue par rapport au châssis (relief)

func _ready() -> void:
	_chassis()
	_cockpit()
	_benne()
	for i in 6: _roue(AXES[i] + Vector3.UP * debat[i], signf(AXES[i].x))
	_finish()
	var tas := MeshInstance3D.new()
	tas.mesh = heap(1.95, 1.0, 5)
	tas.material_override = ore_material()
	tas.scale = Vector3(1, 1, 1.22)
	tas.position = Vector3(0, 4.0, -1.95)
	add_child(tas)
	for sx: float in [-1.0, 1.0]:
		var l := Label3D.new()
		l.text = "T-12"
		l.font = Ui.police(true)
		l.font_size = 128
		l.pixel_size = 0.0052
		l.outline_size = 0
		l.modulate = Color("23252a")
		l.shaded = true
		var v := 1.3 if sx > 0 else 7.7
		var n := _nor(_b, false, 2.3, v)
		var x := Vector3(0, 0, -sx)
		l.transform = Transform3D(Basis(x, n.cross(x), n), _pt(_b, false, 2.3, v) + n * 0.085)
		add_child(l)
	var sl := SpotLight3D.new()
	sl.position = Vector3(0, 2.3, 4.9)
	sl.rotation = Vector3(-0.25, PI, 0)
	sl.spot_range = 18.0
	sl.spot_angle = 42.0
	sl.light_energy = 2.5
	sl.light_color = Color("dff1ff")
	sl.distance_fade_enabled = true
	sl.distance_fade_begin = 80.0
	add_child(sl)
	for e: Array in [[Vector3(5.1, 2.3, 8.6), Vector3(0, 1.35, -0.15)], [Vector3(4.7, 2.2, 5.8), Vector3(0, 3.55, -2.1)],
			[Vector3(4.1, 2.2, 2.3), Vector3(0, 3.3, 2.75)], [Vector3(2.6, 1.6, 1.1), Vector3(0, 2.2, 4.45)]]:
		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = e[0]
		cs.shape = bs
		cs.position = e[1]
		add_child(cs)

func _mat(k: String) -> Material:
	match k:
		"blanc": return BuildingSkin.worn(Color("dcd9d0"), 0.1, 0.42, 0.55, 0.5)
		"gris": return BuildingSkin.worn(Color("a9a8a3"), 0.2, 0.45, 0.6, 0.5)
		"orange": return BuildingSkin.worn(Color("d9601c"), 0.1, 0.42, 0.7, 0.5)
		"sombre": return BuildingSkin.worn(Color("2a2d33"), 0.45, 0.45, 0.5, 0.5)
		"acier": return BuildingSkin.worn(Color("a6aab0"), 0.85, 0.3, 0.0, 0.35)
		"or": return BuildingSkin.worn(Color("d79a3a"), 0.95, 0.25, 0.0, 0.2)
		"vitre": return BuildingSkin.worn(Color("170d05"), 0.6, 0.08, 0.0, 0.1)
	var m := StandardMaterial3D.new()
	m.albedo_color = {"bleu": Color("6fd0ff"), "phare": Color("eef8ff"), "ambre": Color("ff9a2a")}.get(k, Color("ff2a18"))
	m.emission_enabled = true
	m.emission = m.albedo_color
	m.emission_energy_multiplier = 2.2
	return m

# coupe symétrique : demi-contour (x, y) du bas vers le haut, à la profondeur z
static func _sec(z: float, d: Array) -> Array:
	var o := []
	for p: Vector2 in d: o.append(Vector3(p.x, p.y, z))
	for i in range(d.size() - 1, -1, -1): o.append(Vector3(-d[i].x, d[i].y, z))
	return o

# même panneau à droite et à gauche (le point v du contour a pour miroir 9 - v)
func _duo(k: String, secs: Array, ferme: bool, u0: float, u1: float, v0: float, v1: float, e := 0.04, rond := 0.2) -> void:
	_peau(k, secs, ferme, u0, u1, v0, v1, e, rond)
	_peau(k, secs, ferme, u0, u1, 9.0 - v1, 9.0 - v0, e, rond)

func _chassis() -> void:
	# poutre centrale
	var d := [Vector2(0.55, 1.3), Vector2(0.95, 1.55), Vector2(0.95, 2.05), Vector2(0.6, 2.35)]
	var ar := [Vector2(0.4, 1.6), Vector2(0.7, 1.75), Vector2(0.7, 2.1), Vector2(0.5, 2.25)]
	_coque("sombre", [_sec(-4.8, ar), _sec(-4.3, d), _sec(0.0, d), _sec(3.9, d), _sec(4.5, ar)])
	for z: float in [-4.1, -2.0, 0.7]: _coque("acier", [_sec(z, _gonfle(d, 0.06)), _sec(z + 0.16, _gonfle(d, 0.06))])
	# arrière : feux et crochet
	for sx: float in [-1.0, 1.0]:
		_box("rouge", Vector3(0.46, 0.09, 0.05), Vector3(sx * 0.36, 2.1, -4.82))
		_box("ambre", Vector3(0.12, 0.09, 0.05), Vector3(sx * 0.1, 1.95, -4.82))
	_box("acier", Vector3(0.3, 0.16, 0.5), Vector3(0, 1.72, -4.9))
	_cyl("acier", Vector3(0, 1.62, -5.08), Vector3(0, 1.98, -5.08), 0.09, 14)
	# bras articulés et amortisseurs
	for i in 6:
		var a: Vector3 = AXES[i] + Vector3.UP * debat[i]
		var sx := signf(a.x)
		var piv := Vector3(sx * 0.95, 1.8, a.z + 0.75)
		var moy := Vector3(sx * 1.42, a.y, a.z)
		_cyl("acier", piv - Vector3(sx * 0.1, 0, 0), piv + Vector3(sx * 0.42, 0, 0), 0.2, 18)
		var h0 := piv + Vector3(sx * 0.25, 0, 0)
		_tube("blanc", [h0, h0.lerp(moy, 0.5) + Vector3(0, 0.12, 0), moy], 0.17, 14)
		_cyl("acier", moy - Vector3(sx * 0.16, 0, 0), moy + Vector3(sx * 0.3, 0, 0), 0.27, 20)
		_cyl("sombre", moy + Vector3(-sx * 0.1, 0.1, -0.1), Vector3(sx * 1.05, 2.0, a.z - 0.45), 0.1, 12)
		_cyl("acier", moy + Vector3(-sx * 0.1, 0.1, -0.1), Vector3(sx * 1.0, 2.2, a.z - 0.6), 0.055, 10)
	# compartiment technique entre le cockpit et la benne : réservoirs dorés, tuyaux, radiateurs
	_cyl("sombre", Vector3(0, 2.85, 0.6), Vector3(0, 2.85, 1.9), 0.95, 36)
	for sx: float in [-1.0, 1.0]:
		var c := Vector3(sx * 1.62, 3.0, 1.22)
		var pr := []
		for k in 9: pr.append(Vector2(sin(k * PI / 8 - PI / 2) * 0.46, maxf(0.001, cos(k * PI / 8 - PI / 2) * 0.46)))
		_lathe("or", c, pr, 24)
		_lathe("acier", c, [Vector2(-0.05, 0.48), Vector2(0.05, 0.48)], 24)
		_cyl("acier", c - Vector3(0, 0.4, 0), c - Vector3(sx * 0.35, 0.75, 0), 0.06, 10)
		for k in 3: _cyl("orange" if k == 1 else "acier", Vector3(sx * (0.35 + k * 0.17), 3.78 - k * 0.12, 0.6), Vector3(sx * (0.35 + k * 0.17), 3.78 - k * 0.12, 1.9), 0.045, 8)

static func _gonfle(d: Array, e: float) -> Array:
	var c := Vector2(0, (d[0].y + d[-1].y) / 2.0)
	return d.map(func(p: Vector2) -> Vector2: return p + Vector2(signf(p.x), signf(p.y - c.y)) * e)

func _cockpit() -> void:
	var c := [
		_sec(1.45, [Vector2(0.7, 2.3), Vector2(0.95, 2.5), Vector2(1.25, 2.9), Vector2(1.15, 3.5), Vector2(0.6, 3.9)]),
		_sec(1.75, [Vector2(0.95, 2.1), Vector2(1.4, 2.45), Vector2(1.85, 2.9), Vector2(1.72, 3.65), Vector2(0.85, 4.2)]),
		_sec(2.7, [Vector2(0.95, 2.0), Vector2(1.45, 2.4), Vector2(2.02, 2.85), Vector2(1.88, 3.7), Vector2(0.92, 4.4)]),
		_sec(3.7, [Vector2(0.9, 1.9), Vector2(1.35, 2.2), Vector2(1.85, 2.6), Vector2(1.62, 3.25), Vector2(0.8, 3.8)]),
		_sec(4.55, [Vector2(0.75, 1.85), Vector2(1.1, 2.0), Vector2(1.42, 2.3), Vector2(1.2, 2.65), Vector2(0.6, 2.9)]),
		_sec(4.95, [Vector2(0.4, 2.0), Vector2(0.6, 2.08), Vector2(0.78, 2.25), Vector2(0.65, 2.42), Vector2(0.33, 2.5)])]
	_coque("blanc", c)
	# contour : 0-1 dessous, 1-2 bas du flanc, 2-3 flanc, 3-4 épaule, 4-5 dessus
	_peau("sombre", c, true, 1.93, 3.42, 2.48, 6.52, 0.03, 0.22)      # joint puis visière d un seul tenant
	_peau("vitre", c, true, 2.0, 3.34, 2.56, 6.44, 0.06, 0.22)
	_peau("orange", c, true, 3.47, 3.82, 2.1, 6.9, 0.04, 0.05)        # bande du nez
	_duo("gris", c, true, 1.15, 1.85, 1.55, 3.0, 0.04, 0.15)          # portes
	_duo("vitre", c, true, 1.3, 1.75, 2.55, 3.35, 0.07, 0.35)
	_duo("bleu", c, true, 1.22, 1.27, 1.7, 2.4, 0.06, 0.0)
	_duo("sombre", c, true, 1.62, 1.76, 2.12, 2.28, 0.08, 0.3)
	_duo("gris", c, true, 2.1, 3.1, 1.45, 2.2, 0.035, 0.2)
	_duo("ambre", c, true, 3.0, 3.35, 1.95, 2.08, 0.05, 0.2)
	_peau("gris", c, true, 1.1, 1.8, 3.75, 5.25, 0.035, 0.2)
	# bandeau de phares qui épouse le nez
	_peau("sombre", c, true, 4.05, 4.55, 1.9, 7.1, 0.05, 0.12)
	_duo("phare", c, true, 4.17, 4.40, 2.2, 3.1, 0.08, 0.3)
	_peau("phare", c, true, 4.26, 4.32, 3.4, 5.6, 0.08, 0.0)
	# pare-chocs tubulaire
	var pc := []
	for k in 13:
		var x := (k - 6) / 6.0
		pc.append(Vector3(x * 1.35, 1.55, 4.95 - 0.55 * x * x))
	_tube("sombre", pc, 0.15, 14)
	_tube("orange", pc.slice(3, 10).map(func(p: Vector3) -> Vector3: return p + Vector3(0, 0.02, 0.06)), 0.13, 14)
	for sx: float in [-1.0, 1.0]: _tube("acier", [Vector3(sx * 0.5, 1.75, 4.0), Vector3(sx * 0.6, 1.6, 4.8)], 0.07, 10)
	# toit : rampe lumineuse courbe, capteur tournant, parabole, antenne
	var rl := []
	for k in 13:
		var x := (k - 6) / 6.0
		rl.append(Vector3(x * 1.05, 4.66 - 0.22 * x * x, 2.45 - 0.12 * x * x))
	_tube("sombre", rl, 0.1, 12)
	for k in 5:
		var p: Vector3 = rl[2 + k * 2]
		_cyl("phare", p, p + Vector3(0, 0, 0.125), 0.075, 14)
	for k: int in [2, 10]: _cyl("acier", rl[k], rl[k] - Vector3(0, 0.35, 0), 0.035, 8)
	_cyl("acier", Vector3(-0.8, 4.1, 1.85), Vector3(-0.8, 4.7, 1.85), 0.05, 10)
	_boule("blanc", Vector3(-0.8, 4.82, 1.85), 0.21, 20)
	_cyl("bleu", Vector3(-0.8, 4.79, 1.85), Vector3(-0.8, 4.85, 1.85), 0.216, 22)
	_cyl("acier", Vector3(0.8, 4.1, 1.85), Vector3(0.8, 5.0, 1.85), 0.05, 10)
	var ax := Vector3(0.3, 0.62, 0.72).normalized()
	var o := Vector3(0.8, 5.02, 1.85)
	for k in 8: _cyl("blanc", o + ax * k * 0.026, o + ax * (k * 0.026 + 0.03), 0.10 + 0.125 * sqrt(k), 28)
	_cyl("acier", o, o + ax * 0.5, 0.025, 8)
	_boule("ambre", o + ax * 0.52, 0.055, 12)
	_cyl("acier", Vector3(1.0, 4.0, 1.75), Vector3(1.0, 5.7, 1.7), 0.018, 6)

var _b: Array = []
# cuve : contour ouvert, du bord droit au bord gauche en passant dessous
func _cuve(z: float, l: float, bas: float, bord: float) -> Array:
	var h := bord - bas
	var d := [Vector2(1.0, 1.0), Vector2(1.02, 0.66), Vector2(0.90, 0.30), Vector2(0.62, 0.07), Vector2(0.22, 0.0)]
	var o := []
	for p: Vector2 in d: o.append(Vector3(p.x * l, bas + p.y * h, z))
	for i in range(4, -1, -1): o.append(Vector3(-d[i].x * l, bas + d[i].y * h, z))
	return o

func _benne() -> void:
	_b = [_cuve(-4.95, 1.75, 3.15, 4.5), _cuve(-4.65, 2.1, 2.8, 4.5), _cuve(-3.7, 2.35, 2.45, 4.5), _cuve(-0.5, 2.35, 2.45, 4.5), _cuve(0.45, 2.15, 2.65, 4.62), _cuve(0.8, 1.8, 2.95, 4.68)]
	_coque("blanc", _b, false)
	# parois intérieures, fond et gros rebord rond
	for v: Array in [[0.0, 1.6], [7.4, 9.0]]: _peau("sombre", _b, false, 0.0, 5.0, v[0], v[1], -0.12, 0.0, false)
	for e: Array in [[0, 1.0], [5, -1.0]]:
		var a: Vector3 = _b[e[0]][0] + Vector3(0, 0, e[1] * 0.1)
		var c: Vector3 = _b[e[0]][9] + Vector3(0, 0, e[1] * 0.1)
		_flat(_surf("sombre"), [a, c, c + Vector3.DOWN, a + Vector3.DOWN], Vector3(0, 0, e[1]))
	_box("sombre", Vector3(3.5, 0.1, 5.5), Vector3(0, 3.85, -2.05))
	var rb := []
	for k in 26: rb.append(_pt(_b, false, k * 0.2, 0.0))
	for k in 26: rb.append(_pt(_b, false, 5.0 - k * 0.2, 9.0))
	rb.append(rb[0])
	_tube("orange", rb, 0.13, 14)
	# flancs : panneaux, nervures, ouïes, filet lumineux
	_duo("gris", _b, false, 2.06, 2.50, 0.45, 0.62, 0.05, 0.1)
	_duo("blanc", _b, false, 2.04, 2.56, 0.75, 2.5, 0.055, 0.12)      # panneau du numéro
	_duo("gris", _b, false, 1.35, 1.92, 0.5, 2.5, 0.05, 0.2)
	_duo("gris", _b, false, 2.68, 2.97, 0.5, 2.5, 0.05, 0.15)
	_duo("orange", _b, false, 3.1, 3.75, 0.5, 2.5, 0.05, 0.2)
	for u: float in [1.99, 2.62, 3.035]: _duo("sombre", _b, false, u - 0.014, u + 0.014, 0.3, 3.2, 0.11, 0.0)
	for k in 5: _duo("sombre", _b, false, 2.72, 2.93, 0.8 + k * 0.3, 0.92 + k * 0.3, 0.08, 0.1)
	_duo("bleu", _b, false, 1.4, 3.7, 2.78, 2.88, 0.045, 0.0)
	_duo("orange", _b, false, 1.5, 1.8, 0.75, 0.95, 0.08, 0.1)
	# arrière : porte ronde et feux
	for k in 3: _cyl(["sombre", "gris", "orange"][k], Vector3(0, 3.82, -4.9 - k * 0.035), Vector3(0, 3.82, -4.99 - k * 0.035), [0.56, 0.47, 0.14][k], 36)
	for k in 8:
		var an := k * TAU / 8 + 0.2
		_cyl("acier", Vector3(cos(an) * 0.515, 3.82 + sin(an) * 0.515, -4.95), Vector3(cos(an) * 0.515, 3.82 + sin(an) * 0.515, -5.03), 0.03, 8)
	for sx: float in [-1.0, 1.0]:
		var f := []
		for k in 7: f.append(Vector3(sx * (1.1 + 0.22 * sin(k * PI / 6)), 3.6 + k * 0.11, -4.97))
		_tube("rouge", f, 0.045, 10)
		_boule("ambre", Vector3(sx * 1.72, 4.86, 0.72), 0.1, 14)
		_cyl("sombre", Vector3(sx * 0.75, 2.15, -0.3), Vector3(sx * 0.9, 2.45, -2.0), 0.15, 14)      # vérins
		_cyl("acier", Vector3(sx * 0.85, 2.38, -1.6), Vector3(sx * 1.0, 2.6, -3.2), 0.09, 12)

# roue sans air : bande de roulement en treillis d acier, rayons en ressort, moteur dans le moyeu
func _roue(c: Vector3, sx: float) -> void:
	var h := 0.46
	_lathe("sombre", c, [Vector2(-h, R - 0.16), Vector2(-h, R - 0.07), Vector2(-h * 0.75, R - 0.02), Vector2(h * 0.75, R - 0.02), Vector2(h, R - 0.07), Vector2(h, R - 0.16)], 48)
	_lathe("acier", c, [Vector2(h, R - 0.16), Vector2(-h, R - 0.16)], 48, 1.0)
	for i in 24:                      # lames en chevrons
		for s: float in [-1.0, 1.0]:
			var a := (i + (0.5 if s > 0 else 0.0)) * TAU / 24
			_xbox("acier", Vector3(h * 1.05, 0.09, 0.07), Transform3D(Basis(Vector3.RIGHT, a), c) * Transform3D(Basis(Vector3.UP, s * 0.5), Vector3(s * h * 0.5, R - 0.015, 0)), 0.015)
	for f: float in [-0.75, 0.75]:    # deux rangs de rayons coudés
		for i in 12:
			var a := i * TAU / 12 + (0.13 if f > 0 else 0.0)
			var p := func(r: float, b: float) -> Vector3: return c + Vector3(h * f, cos(a + b) * r, sin(a + b) * r)
			var v := [p.call(0.38, 0.0), p.call(0.72, 0.28 * f), p.call(R - 0.17, 0.0)]
			for k in 2:
				var z: Vector3 = (v[k + 1] - v[k]).normalized()
				_xbox("acier", Vector3(0.16, 0.035, v[k].distance_to(v[k + 1]) + 0.02), Transform3D(Basis(Vector3.RIGHT, z.cross(Vector3.RIGHT), z), (v[k] + v[k + 1]) / 2.0), 0.01)
	_lathe("sombre", c, [Vector2(-h * 0.95, 0.0), Vector2(-h * 0.95, 0.36), Vector2(-h * 0.85, 0.42), Vector2(h * 0.85, 0.42), Vector2(h * 0.95, 0.36), Vector2(h * 0.95, 0.0)], 28)
	var o := sx * h                   # face extérieure : enjoliveur orange et anneau lumineux
	_lathe("orange", c, [Vector2(o * 0.96, 0.40), Vector2(o * 1.12, 0.33), Vector2(o * 1.12, 0.25)], 28, sx)
	_lathe("bleu", c, [Vector2(o * 1.06, 0.25), Vector2(o * 1.06, 0.20)], 28, sx)
	_lathe("acier", c, [Vector2(o * 1.0, 0.20), Vector2(o * 1.2, 0.17), Vector2(o * 1.24, 0.0)], 20, sx)
