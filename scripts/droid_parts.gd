class_name DroidParts
extends HardSurface
# Pièces du petit robot d entretien (création originale) : construites une seule fois, partagées par tous les robots.
# Avant = +Z, sol à y = 0. Chaque pièce mobile est centrée sur son articulation.

const WHEEL_R := 0.18
const ARM_L := 0.3
static var _cache := {}

static func get_mesh(n: String) -> ArrayMesh:
	if _cache.is_empty():
		var p := DroidParts.new()
		for k: String in ["body", "wheel", "mast", "head", "arm", "forearm"]:
			p.call("_" + k)
			_cache[k] = p._mesh()
		p.free()
	return _cache[n]

func _mat(k: String) -> Material:
	match k:
		"blanc": return _small(Color("dedad0"), 0.1, 0.42, 0.9, 0.5)
		"bleu": return _small(Color("1f7f7b"), 0.15, 0.42, 0.9, 0.4)
		"orange": return _small(Color("d8622a"), 0.1, 0.45, 0.6, 0.3)
		"sombre": return _small(Color("26282c"), 0.4, 0.5, 0.6, 0.5)
		"acier": return _small(Color("a0a3a8"), 0.85, 0.3, 0.2, 0.3)
		"or": return _small(Color("b98a34"), 0.9, 0.28, 0.0, 0.25)
		"cellule": return _small(Color("0c1838"), 0.35, 0.14, 0.0, 0.3)
		"vitre": return _small(Color("07090c"), 0.0, 0.07, 0.0, 0.0)
		"cable": return _small(Color("141416"), 0.0, 0.75, 0.0, 0.4)
	var m := StandardMaterial3D.new()
	m.albedo_color = {"ambre": Color("ffb02e"), "phare": Color("eaf4ff"), "feu": Color("ff3a22")}[k]
	m.emission_enabled = true
	m.emission = m.albedo_color
	m.emission_energy_multiplier = 2.4
	return m

# même usure que les gros engins, mais à l échelle d un objet d un mètre
func _small(c: Color, metal: float, rough: float, chips: float, dust: float) -> ShaderMaterial:
	var m := BuildingSkin.worn(c, metal, rough, chips, dust).duplicate() as ShaderMaterial
	m.set_shader_parameter("echelle", 3.2)
	return m

func _b(k: String, s: Vector3, p: Vector3, rot := Vector3.ZERO, bevel := 0.008) -> void:
	_box(k, s, p, rot, bevel)

func _tube(k: String, pts: Array, r: float, seg := 8) -> void:
	for i in pts.size() - 1: _cyl(k, pts[i], pts[i + 1], r, seg)

# ---------------- caisse
func _body() -> void:
	_b("sombre", Vector3(0.56, 0.1, 0.92), Vector3(0, 0.29, -0.02))
	_b("or", Vector3(0.66, 0.1, 0.96), Vector3(0, 0.355, -0.02), Vector3.ZERO, 0.02)       # isolant doré
	for i in 7: _b("or", Vector3(0.675, 0.085, 0.012), Vector3(0, 0.355, -0.44 + i * 0.14), Vector3(0.12, 0, 0), 0.004)
	var prof := PackedVector2Array([Vector2(-0.52, 0.41), Vector2(0.46, 0.41), Vector2(0.56, 0.47), Vector2(0.47, 0.59), Vector2(-0.5, 0.59)])
	_slab("blanc", prof, 0.0, 0.7)
	for sx: float in [-1.0, 1.0]:
		for i in 3:                         # panneaux de flanc, joints et vis
			var z := -0.35 + i * 0.3
			_b("bleu" if i == 1 else "blanc", Vector3(0.014, 0.14, 0.28), Vector3(sx * 0.354, 0.5, z), Vector3.ZERO, 0.005)
			for e: Vector2 in [Vector2(-0.12, -0.05), Vector2(0.12, -0.05), Vector2(-0.12, 0.05), Vector2(0.12, 0.05)]:
				_cyl("acier", Vector3(sx * 0.358, 0.5 + e.y, z + e.x), Vector3(sx * 0.365, 0.5 + e.y, z + e.x), 0.008, 6)
		for i in 5: _b("sombre", Vector3(0.012, 0.01, 0.16), Vector3(sx * 0.362, 0.47 + i * 0.016, -0.35), Vector3.ZERO, 0.003)
		_b("orange", Vector3(0.012, 0.022, 0.1), Vector3(sx * 0.363, 0.53, 0.25), Vector3.ZERO, 0.003)
		# phares avant
		_cyl("sombre", Vector3(sx * 0.25, 0.5, 0.48), Vector3(sx * 0.25, 0.5, 0.56), 0.042, 16)
		_cyl("phare", Vector3(sx * 0.25, 0.5, 0.555), Vector3(sx * 0.25, 0.5, 0.564), 0.032, 16)
		_b("feu", Vector3(0.07, 0.02, 0.01), Vector3(sx * 0.25, 0.54, -0.524), Vector3.ZERO, 0.003)
		_suspension(sx)
	_b("sombre", Vector3(0.6, 0.05, 0.05), Vector3(0, 0.38, 0.57), Vector3.ZERO, 0.015)     # pare-chocs tubulaire
	for x: float in [-0.2, 0.2]: _cyl("acier", Vector3(x, 0.38, 0.45), Vector3(x, 0.38, 0.56), 0.014, 8)
	# pont supérieur
	_b("sombre", Vector3(0.62, 0.02, 0.9), Vector3(0, 0.6, -0.03))
	_b("blanc", Vector3(0.44, 0.13, 0.36), Vector3(0, 0.67, -0.24), Vector3.ZERO, 0.02)
	_b("bleu", Vector3(0.45, 0.025, 0.37), Vector3(0, 0.7, -0.24), Vector3.ZERO, 0.006)
	# radiateur à ailettes à l arrière
	_b("sombre", Vector3(0.36, 0.13, 0.05), Vector3(0, 0.5, -0.54))
	for i in 10: _b("acier", Vector3(0.008, 0.14, 0.07), Vector3(-0.162 + i * 0.036, 0.5, -0.575), Vector3.ZERO, 0.002)
	# râtelier d échantillons
	_b("acier", Vector3(0.2, 0.035, 0.09), Vector3(0.0, 0.628, 0.36), Vector3.ZERO, 0.005)
	for i in 4:
		var x := -0.072 + i * 0.048
		_cyl("acier", Vector3(x, 0.62, 0.36), Vector3(x, 0.71, 0.36), 0.015, 12)
		_cyl("orange" if i != 2 else "bleu", Vector3(x, 0.71, 0.36), Vector3(x, 0.73, 0.36), 0.018, 12)
	# boîtier électronique et câbles
	_b("acier", Vector3(0.12, 0.07, 0.14), Vector3(-0.22, 0.645, 0.1), Vector3.ZERO, 0.008)
	_b("ambre", Vector3(0.012, 0.01, 0.004), Vector3(-0.24, 0.665, 0.172), Vector3.ZERO, 0.001)
	_tube("cable", [Vector3(-0.17, 0.64, 0.08), Vector3(-0.08, 0.618, 0.1), Vector3(0.06, 0.618, 0.17), Vector3(0.15, 0.63, 0.2)], 0.009)
	_tube("cable", [Vector3(-0.22, 0.64, 0.04), Vector3(-0.25, 0.62, -0.06), Vector3(-0.2, 0.65, -0.16)], 0.008)
	# panneau solaire : cadre, cellules, charnières et bras de levage
	var t := Transform3D(Basis(Vector3.RIGHT, -0.35), Vector3(0, 0.86, -0.22))
	_xbox("acier", Vector3(0.94, 0.018, 0.58), t, 0.005)
	for i in 6:
		for j in 4:
			_xbox("cellule", Vector3(0.138, 0.008, 0.126), t * Transform3D(Basis(), Vector3(-0.3725 + i * 0.149, 0.011, -0.2055 + j * 0.137)), 0.003)
	for sx: float in [-1.0, 1.0]:
		_xbox("sombre", Vector3(0.03, 0.03, 0.6), t * Transform3D(Basis(), Vector3(sx * 0.24, -0.02, 0)), 0.005)
		_cyl("acier", Vector3(sx * 0.2, 0.7, -0.1), t * Vector3(sx * 0.24, -0.02, 0.12), 0.013, 8)
		_cyl("sombre", Vector3(sx * 0.2, 0.72, -0.36), t * Vector3(sx * 0.24, -0.02, -0.18), 0.016, 8)
	# antenne plate orientable et antenne fouet
	var ab := Vector3(-0.28, 0.61, 0.28)
	_cyl("acier", ab, ab + Vector3(0, 0.17, 0), 0.012, 8)
	var at := Transform3D(Basis.from_euler(Vector3(0.7, -0.5, 0)), ab + Vector3(0, 0.2, 0))
	_cyl("blanc", at * Vector3(0, -0.01, 0), at * Vector3(0, 0.012, 0), 0.095, 6)
	_cyl("or", at * Vector3(0, 0.012, 0), at * Vector3(0, 0.016, 0), 0.078, 6)
	_cyl("sombre", Vector3(-0.31, 0.6, -0.44), Vector3(-0.31, 0.66, -0.44), 0.02, 10)
	_cyl("acier", Vector3(-0.31, 0.66, -0.44), Vector3(-0.31, 1.22, -0.44), 0.006, 6)
	# embase du mât et de l épaule
	_cyl("sombre", Vector3(0.18, 0.6, 0.2), Vector3(0.18, 0.7, 0.2), 0.06, 20)
	_cyl("acier", Vector3(0.18, 0.665, 0.2), Vector3(0.18, 0.685, 0.2), 0.066, 20)
	_b("sombre", Vector3(0.12, 0.1, 0.1), Vector3(-0.2, 0.55, 0.52), Vector3.ZERO, 0.015)

# balancier : un bras vers la roue avant, un bogie pour les deux autres
func _suspension(sx: float) -> void:
	var x := sx * 0.4
	var piv := Vector3(x, 0.4, 0.1)
	var bog := Vector3(x, 0.31, -0.21)
	_cyl("acier", Vector3(sx * 0.33, 0.4, 0.1), Vector3(sx * 0.425, 0.4, 0.1), 0.04, 18)
	_cyl("sombre", Vector3(sx * 0.425, 0.4, 0.1), Vector3(sx * 0.433, 0.4, 0.1), 0.026, 6)
	_tube("acier", [piv, Vector3(x, 0.42, 0.36), Vector3(x, 0.3, 0.42)], 0.02, 10)
	_tube("acier", [piv, bog], 0.02, 10)
	_tube("acier", [Vector3(x, 0.26, 0.0), bog, Vector3(x, 0.26, -0.42)], 0.018, 10)
	_cyl("sombre", bog - Vector3(sx * 0.025, 0, 0), bog + Vector3(sx * 0.03, 0, 0), 0.03, 14)
	for z: float in [-0.42, 0.0, 0.42]:
		_cyl("sombre", Vector3(x, 0.31, z), Vector3(x, WHEEL_R - 0.03, z), 0.026, 12)      # pivot de direction
		_cyl("acier", Vector3(x, WHEEL_R, z), Vector3(sx * 0.46, WHEEL_R, z), 0.03, 12)      # moteur
	_tube("cable", [Vector3(sx * 0.35, 0.44, 0.16), Vector3(sx * 0.43, 0.45, 0.3), Vector3(sx * 0.425, 0.32, 0.42)], 0.006, 6)

func _wheel() -> void:
	var h := 0.075
	var r := WHEEL_R - 0.012
	_lathe("acier", Vector3.ZERO, [Vector2(-h, 0.135), Vector2(-h, r - 0.006), Vector2(-h * 0.8, r), Vector2(h * 0.8, r), Vector2(h, r - 0.006), Vector2(h, 0.135)], 36)
	var st := _surf("sombre")
	for i in 36:                                  # intérieur de la jante
		var e0 := Vector3(0, cos(i * TAU / 36), sin(i * TAU / 36))
		var e1 := Vector3(0, cos((i + 1) * TAU / 36), sin((i + 1) * TAU / 36))
		var o := Vector3(h, 0, 0)
		_tri(st, e0 * 0.135 - o, e0 * 0.135 + o, e1 * 0.135 + o, -e0, -e0, -e1)
		_tri(st, e0 * 0.135 - o, e1 * 0.135 + o, e1 * 0.135 - o, -e0, -e1, -e1)
	for i in 20:                                  # crampons
		var b := Basis(Vector3.RIGHT, i * TAU / 20)
		_xbox("sombre", Vector3(h * 1.96, 0.024, 0.012), Transform3D(b, b * Vector3(0, r + 0.004, 0)), 0.003)
	for i in 6:                                   # rayons souples
		var b := Basis(Vector3.RIGHT, i * TAU / 6)
		_xbox("acier", Vector3(h * 0.9, 0.1, 0.01), Transform3D(b * Basis(Vector3.RIGHT, 0.4), b * Vector3(0, 0.088, 0)), 0.002)
	_cyl("sombre", Vector3(-h * 0.85, 0, 0), Vector3(h * 0.85, 0, 0), 0.052, 20)
	for s: float in [-1.0, 1.0]:
		_cyl("bleu", Vector3(s * h * 0.8, 0, 0), Vector3(s * h * 0.95, 0, 0), 0.036, 16)
		for i in 5:
			var q := Vector3(s * h * 0.85, cos(i * TAU / 5) * 0.044, sin(i * TAU / 5) * 0.044)
			_cyl("acier", q, q + Vector3(s * 0.006, 0, 0), 0.005, 6)

# ---------------- mât et tête
func _mast() -> void:
	_cyl("sombre", Vector3(0, -0.06, 0), Vector3(0, 0.2, 0), 0.038, 18)
	_cyl("acier", Vector3(0, 0.2, 0), Vector3(0, 0.58, 0), 0.026, 18)
	for y: float in [0.2, 0.4]: _cyl("bleu" if y > 0.3 else "acier", Vector3(0, y - 0.012, 0), Vector3(0, y + 0.012, 0), 0.044 if y < 0.3 else 0.032, 18)
	var pts := []                                  # câble enroulé autour du tube
	for i in 33: pts.append(Vector3(cos(i * 0.75) * 0.033, 0.2 + i * 0.0112, sin(i * 0.75) * 0.033))
	_tube("cable", pts, 0.006, 6)
	_cyl("sombre", Vector3(0, 0.56, 0), Vector3(0, 0.62, 0), 0.045, 20)

func _head() -> void:
	for s: float in [-1.0, 1.0]: _b("sombre", Vector3(0.016, 0.09, 0.05), Vector3(s * 0.05, 0.03, -0.01), Vector3.ZERO, 0.004)
	var y := 0.09
	_b("blanc", Vector3(0.34, 0.13, 0.17), Vector3(0, y, 0), Vector3.ZERO, 0.022)
	_b("bleu", Vector3(0.346, 0.024, 0.176), Vector3(0, y - 0.045, 0), Vector3.ZERO, 0.005)
	_b("sombre", Vector3(0.3, 0.1, 0.02), Vector3(0, y, 0.08), Vector3.ZERO, 0.008)
	_b("blanc", Vector3(0.35, 0.012, 0.09), Vector3(0, y + 0.07, 0.085), Vector3(0.12, 0, 0), 0.004)     # visière
	for e: Array in [[-0.085, 0.048], [0.085, 0.04]]:       # deux objectifs différents
		var c := Vector3(e[0], y, 0.08)
		var r: float = e[1]
		_cyl("acier", c, c + Vector3(0, 0, 0.03), r + 0.006, 28)
		_cyl("sombre", c, c + Vector3(0, 0, 0.055), r, 28)
		_cyl("ambre", c, c + Vector3(0, 0, 0.0565), r * 0.82, 28)
		_cyl("vitre", c, c + Vector3(0, 0, 0.058), r * 0.64, 28)
		_cyl("ambre", c, c + Vector3(0, 0, 0.0595), r * 0.24, 16)
	_cyl("acier", Vector3(0, y + 0.02, 0.08), Vector3(0, y + 0.02, 0.1), 0.014, 14)          # télémètre
	_cyl("feu", Vector3(0, y + 0.02, 0.1), Vector3(0, y + 0.02, 0.102), 0.008, 12)
	for s: float in [-1.0, 1.0]:
		_cyl("sombre", Vector3(s * 0.168, y, 0), Vector3(s * 0.186, y, 0), 0.04, 18)
		for i in 4: _b("acier", Vector3(0.006, 0.07, 0.006), Vector3(s * 0.19, y, -0.024 + i * 0.016), Vector3.ZERO, 0.001)
	for i in 6: _b("sombre", Vector3(0.2, 0.006, 0.01), Vector3(0, y - 0.03 + i * 0.013, -0.086), Vector3.ZERO, 0.002)
	_cyl("acier", Vector3(0.12, y + 0.06, -0.05), Vector3(0.12, y + 0.17, -0.05), 0.004, 6)

# ---------------- bras (il pointe vers +Z)
func _arm() -> void:
	_cyl("sombre", Vector3(-0.045, 0, 0), Vector3(0.045, 0, 0), 0.036, 18)
	for s: float in [-1.0, 1.0]: _b("blanc", Vector3(0.012, 0.045, ARM_L - 0.02), Vector3(s * 0.024, 0, ARM_L / 2), Vector3.ZERO, 0.004)
	_cyl("acier", Vector3(0, 0.012, 0.03), Vector3(0, 0.012, ARM_L - 0.04), 0.012, 10)
	_tube("cable", [Vector3(0.034, 0.02, 0.02), Vector3(0.036, 0.034, 0.14), Vector3(0.034, 0.02, ARM_L - 0.01)], 0.006, 6)
	_cyl("sombre", Vector3(-0.04, 0, ARM_L), Vector3(0.04, 0, ARM_L), 0.03, 18)

func _forearm() -> void:
	_b("blanc", Vector3(0.032, 0.036, 0.2), Vector3(0, 0, 0.12), Vector3.ZERO, 0.006)
	_b("bleu", Vector3(0.034, 0.038, 0.03), Vector3(0, 0, 0.17), Vector3.ZERO, 0.004)
	_cyl("sombre", Vector3(0, 0, 0.21), Vector3(0, 0, 0.25), 0.042, 18)           # tourelle d outils
	_cyl("acier", Vector3(0, 0, 0.25), Vector3(0, 0, 0.335), 0.01, 10)             # foret
	for i in 5: _cyl("acier", Vector3(0, 0, 0.262 + i * 0.015), Vector3(0, 0, 0.267 + i * 0.015), 0.016, 10)
	_cyl("phare", Vector3(0.026, 0.012, 0.25), Vector3(0.026, 0.012, 0.256), 0.009, 10)
	for s: float in [-1.0, 1.0]: _b("acier", Vector3(0.008, 0.02, 0.06), Vector3(s * 0.034, -0.012, 0.275), Vector3(0, -s * 0.2, 0), 0.002)
