class_name LaunchTower
extends HardSurface
# Tour de lancement (création originale), à l échelle de la navette de 100 m : charpente à quatre poteaux, planchers, escaliers,
# ascenseur, tuyaux de carburant, salles techniques, paratonnerre au sommet, trois bras qui s écartent avant le décollage,
# et trois pylônes paratonnerre reliés par des câbles. Le nœud est au centre de la dalle ; la navette est en x = 0.

const X := 33.0            # axe de la tour
const W := 6.0             # demi-largeur
const LEVEL := 9.0
const N := 12              # étages (108 m)
const BASE := 4.0          # haut du socle
const TOP := BASE + N * LEVEL
const ARMS := [[42.0, 13.8], [60.0, 9.4], [76.0, 6.6]]     # hauteur, x du fuselage à cette hauteur
const MASTS := [Vector2(-29, -25), Vector2(16, -27), Vector2(-29, 25)]
const MAST_H := 118.0

var arms: Array[Node3D] = []
var _lamp_mats := {}
var _red: StandardMaterial3D
var _t := 0.0

func _mat(k: String) -> Material:
	match k:
		"rouge": return BuildingSkin.worn(Color("a8341f"), 0.15, 0.5, 0.75, 0.4)
		"blanc": return BuildingSkin.worn(Color("d6d2c8"), 0.1, 0.5, 0.8, 0.5)
		"acier": return BuildingSkin.worn(Color("6d7178"), 0.75, 0.42, 0.4, 0.5)
		"sombre": return BuildingSkin.worn(Color("2c2f34"), 0.5, 0.5, 0.5, 0.5)
		"jaune": return BuildingSkin.worn(Color("d9a521"), 0.1, 0.5, 0.8, 0.4)
		"beton": return BuildingSkin.worn(Color("8f8b84"), 0.0, 0.9, 0.0, 0.8)
		"tuyau": return BuildingSkin.worn(Color("b9bcc0"), 0.85, 0.3, 0.2, 0.3)
		"cable": return BuildingSkin.worn(Color("17181a"), 0.0, 0.8, 0.0, 0.2)
	if not _lamp_mats.has(k):
		var m := StandardMaterial3D.new()
		m.albedo_color = Color("fff0cf") if k == "lampe" else Color("ff2a1c")
		m.emission_enabled = true
		m.emission = m.albedo_color
		m.emission_energy_multiplier = 5.0
		_lamp_mats[k] = m
	return _lamp_mats[k]

# poutre carrée sans arêtes cassées : 12 triangles, pour les pièces fines et nombreuses
func _bar(k: String, a: Vector3, b: Vector3, w: float, h := -1.0) -> void:
	if h < 0.0: h = w
	var st := _surf(k)
	var d := (b - a).normalized()
	var u := d.cross(Vector3.UP if absf(d.y) < 0.95 else Vector3.BACK).normalized()
	var v := u.cross(d).normalized()
	var c := [u * w / 2 + v * h / 2, -u * w / 2 + v * h / 2, -u * w / 2 - v * h / 2, u * w / 2 - v * h / 2]
	var n := [v, -u, -v, u]
	for i in 4: _flat(st, [a + c[i], a + c[(i + 1) % 4], b + c[(i + 1) % 4], b + c[i]], n[i])
	_flat(st, [a + c[0], a + c[1], a + c[2], a + c[3]], -d)
	_flat(st, [b + c[0], b + c[1], b + c[2], b + c[3]], d)

func _solid(s: Vector3, p: Vector3) -> void:
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = s
	cs.shape = bs
	cs.position = p
	add_child(cs)

func _ready() -> void:
	add_to_group("tour")
	_base()
	_frame()
	_top()
	for m: Vector2 in MASTS: _mast(m)
	_wires()
	_finish()
	for y in N: _floor(y)          # garde-corps, escaliers, petits détails : effacés de très loin
	var fine := _finish()
	fine.visibility_range_end = 420.0
	for a: Array in ARMS: _arm(a[0], a[1])

func _base() -> void:
	_box("beton", Vector3(W * 2 + 6, BASE, W * 2 + 8), Vector3(X, BASE / 2, 0), Vector3.ZERO, 0.25)
	_solid(Vector3(W * 2 + 6, BASE, W * 2 + 8), Vector3(X, BASE / 2, 0))
	for z: float in [-5.0, 0.0, 5.0]:                     # portes et grilles du local
		_box("sombre", Vector3(0.2, 2.6, 2.2), Vector3(X - W - 3.02, 1.35, z), Vector3.ZERO, 0.05)
		_box("lampe", Vector3(0.12, 0.14, 1.2), Vector3(X - W - 3.08, 3.0, z), Vector3.ZERO, 0.02)
	for s: float in [-1.0, 1.0]:                           # contreforts
		for i in 4: _box("beton", Vector3(1.0, BASE - 0.6, 1.2), Vector3(X - 7.0 + i * 4.6, (BASE - 0.6) / 2, s * (W + 4.5)), Vector3.ZERO, 0.15)
	# déflecteur incliné entre la navette et la tour
	for i in 5:
		var z := -8.0 + i * 4.0
		_box("sombre", Vector3(0.5, 7.0, 3.8), Vector3(X - W - 4.2, 2.8, z), Vector3(0, 0, -0.32), 0.08)
		_bar("acier", Vector3(X - W - 3.0, 0, z), Vector3(X - W - 3.3, 5.2, z), 0.35)
	_solid(Vector3(2.6, 6.0, 20.0), Vector3(X - W - 4.0, 3.0, 0))

func _col(y: int) -> String:
	return "rouge" if (y / 2) % 2 == 0 else "blanc"

func _frame() -> void:
	for y in N:
		var a := BASE + y * LEVEL
		var b := a + LEVEL
		var k := _col(y)
		for sx: float in [-1.0, 1.0]:
			for sz: float in [-1.0, 1.0]:
				_box(k, Vector3(1.15, LEVEL, 1.15), Vector3(X + sx * W, (a + b) / 2, sz * W), Vector3.ZERO, 0.12)
				_box("acier", Vector3(1.5, 0.5, 1.5), Vector3(X + sx * W, a + 0.1, sz * W), Vector3.ZERO, 0.06)
		# poutres de ceinture et croix : pas de croix côté navette aux étages des bras
		for s: float in [-1.0, 1.0]:
			_box(k, Vector3(W * 2, 0.75, 0.6), Vector3(X, b, s * W), Vector3.ZERO, 0.06)
			_box(k, Vector3(0.6, 0.75, W * 2), Vector3(X + s * W, b, 0), Vector3.ZERO, 0.06)
			var m := (a + b) / 2
			_bar(k, Vector3(X - W, a, s * W), Vector3(X, b, s * W), 0.45)
			_bar(k, Vector3(X + W, a, s * W), Vector3(X, b, s * W), 0.45)
			_bar(k, Vector3(X - W * 0.5, m, s * W), Vector3(X + W * 0.5, m, s * W), 0.32)
			if s > 0 or y % 2 == 0:
				_bar(k, Vector3(X + s * W, a, -W), Vector3(X + s * W, b, 0), 0.4)
				_bar(k, Vector3(X + s * W, a, W), Vector3(X + s * W, b, 0), 0.4)
		# plancher avec le vide de l ascenseur
		_box("sombre", Vector3(W * 2 + 2.4, 0.28, W * 2 + 2.4), Vector3(X, b + 0.4, 0), Vector3.ZERO, 0.04)
		_solid(Vector3(W * 2 + 2.4, 0.5, W * 2 + 2.4), Vector3(X, b + 0.3, 0))
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			_solid(Vector3(1.3, N * LEVEL, 1.3), Vector3(X + sx * W, BASE + N * LEVEL / 2, sz * W))
	# gaine d ascenseur, contre la face arrière
	var ex := X + W + 2.6
	_box("acier", Vector3(3.4, TOP + 2.0, 4.0), Vector3(ex, (TOP + 2.0) / 2, 0), Vector3.ZERO, 0.15)
	_solid(Vector3(3.4, TOP + 2.0, 4.0), Vector3(ex, (TOP + 2.0) / 2, 0))
	for y in N * 2:
		_box("sombre", Vector3(3.55, 0.25, 4.15), Vector3(ex, 3.0 + y * LEVEL / 2, 0), Vector3.ZERO, 0.05)
		if y % 2: _box("lampe", Vector3(0.1, 1.0, 0.5), Vector3(ex + 1.72, 5.0 + y * LEVEL / 2, 0), Vector3.ZERO, 0.02)
	_box("sombre", Vector3(4.2, 2.4, 4.8), Vector3(ex, TOP + 3.0, 0), Vector3.ZERO, 0.2)
	# tuyaux de carburant sur le côté, avec colliers
	for i in 4:
		var r: float = [0.42, 0.42, 0.28, 0.2][i]
		var p := Vector3(X - 3.6 + i * 1.3, 0, -W - 1.75)
		_cyl("tuyau", p, p + Vector3(0, TOP - 14.0 - i * 9.0, 0), r, 14)
		for y in N - 2 - i:
			_cyl("sombre", p + Vector3(0, BASE + 4 + y * LEVEL, 0), p + Vector3(0, BASE + 4.5 + y * LEVEL, 0), r + 0.1, 14)
	# salles techniques
	for e: Array in [[1, 1.0], [3, -1.0], [5, 1.0], [8, -1.0], [10, 1.0]]:
		var y := BASE + (e[0] as int) * LEVEL + 0.5
		var z := (e[1] as float) * 2.9
		_box("blanc", Vector3(7.0, 4.6, 4.6), Vector3(X + 1.2, y + 2.3, z), Vector3.ZERO, 0.15)
		_box("sombre", Vector3(7.2, 0.5, 4.8), Vector3(X + 1.2, y + 4.4, z), Vector3.ZERO, 0.08)
		for i in 3: _box("lampe", Vector3(1.2, 0.7, 0.1), Vector3(X - 0.8 + i * 2.0, y + 3.0, z + signf(z) * 2.32), Vector3.ZERO, 0.02)
		_box("sombre", Vector3(1.4, 1.2, 1.0), Vector3(X + 3.4, y + 1.2, z + signf(z) * 2.6), Vector3.ZERO, 0.1)

# garde-corps, volées d escalier, éclairage
func _floor(y: int) -> void:
	var fy := BASE + (y + 1) * LEVEL + 0.54
	var e := W + 1.1
	for s: float in [-1.0, 1.0]:
		for h: float in [0.55, 1.1]:
			_bar("jaune", Vector3(X - e, fy + h, s * e), Vector3(X + e, fy + h, s * e), 0.07)
			_bar("jaune", Vector3(X + s * e, fy + h, -e), Vector3(X + s * e, fy + h, e), 0.07)
		for i in 8:
			var q := -e + i * 2 * e / 7
			_bar("jaune", Vector3(X + q, fy, s * e), Vector3(X + q, fy + 1.1, s * e), 0.07)
			_bar("jaune", Vector3(X + s * e, fy, q), Vector3(X + s * e, fy + 1.1, q), 0.07)
		_box("lampe", Vector3(1.6, 0.12, 0.2), Vector3(X, fy - 0.85, s * (W + 0.4)), Vector3.ZERO, 0.02)
	_box("lampe", Vector3(0.2, 0.12, 1.6), Vector3(X - W - 0.4, fy - 0.85, 3.0), Vector3.ZERO, 0.02)
	# deux volées par étage, à l extérieur côté +Z
	var z := W + 2.2
	var b := fy - LEVEL
	var mid := b + LEVEL / 2
	for f: Array in [[-4.6, b, 4.2, mid, z - 0.0], [4.2, mid, -4.6, fy, z + 1.5]]:
		var p := Vector3(X + f[0], f[1], f[4])
		var q := Vector3(X + f[2], f[3], f[4])
		for s: float in [-0.62, 0.62]:
			_bar("acier", p + Vector3(0, 0, s), q + Vector3(0, 0, s), 0.1, 0.32)
			_bar("jaune", p + Vector3(0, 1.1, s), q + Vector3(0, 1.1, s), 0.07)
		for i in 14: _bar("sombre", p.lerp(q, (i + 0.5) / 14.0) + Vector3(0, 0.1, -0.6), p.lerp(q, (i + 0.5) / 14.0) + Vector3(0, 0.1, 0.6), 0.5, 0.06)
	_box("sombre", Vector3(1.8, 0.14, 3.2), Vector3(X + 5.1, mid, z + 0.75), Vector3.ZERO, 0.02)
	_box("sombre", Vector3(1.8, 0.14, 3.2), Vector3(X - 5.5, fy, z + 0.75), Vector3.ZERO, 0.02)
	_bar("acier", Vector3(X + 5.9, mid, z + 2.3), Vector3(X + 5.9, mid - 2.5, W), 0.16)
	_bar("acier", Vector3(X - 6.3, fy, z + 2.3), Vector3(X - 6.3, fy - 2.5, W), 0.16)

# treillis carré le long d un axe : quatre membrures, montants et diagonales
func _truss(k: String, a: Vector3, b: Vector3, w0: float, w1: float, step: float, t: float) -> void:
	var d := (b - a).normalized()
	var u := d.cross(Vector3.UP if absf(d.y) < 0.95 else Vector3.BACK).normalized()
	var v := u.cross(d).normalized()
	var n := maxi(1, roundi(a.distance_to(b) / step))
	var sg := [u + v, -u + v, -u - v, u - v]
	for i in n:
		var p := a.lerp(b, float(i) / n)
		var q := a.lerp(b, float(i + 1) / n)
		var wp := lerpf(w0, w1, float(i) / n) / 2
		var wq := lerpf(w0, w1, float(i + 1) / n) / 2
		for j in 4:
			var s: Vector3 = sg[j]
			var s2: Vector3 = sg[(j + 1) % 4]
			_bar(k if k != "alterne" else ("rouge" if (i / 3) % 2 == 0 else "blanc"), p + s * wp, q + s * wq, t)
			_bar(k if k != "alterne" else ("rouge" if (i / 3) % 2 == 0 else "blanc"), q + s * wq, q + s2 * wq, t * 0.6)
			var flip := (i + j) % 2 == 0
			_bar(k if k != "alterne" else ("rouge" if (i / 3) % 2 == 0 else "blanc"), p + (s if flip else s2) * wp, q + (s2 if flip else s) * wq, t * 0.6)

# sommet : paratonnerre et balises
func _top() -> void:
	var y := TOP + 0.5
	_box("sombre", Vector3(1.4, 0.5, 1.4), Vector3(X, y + 0.1, 0), Vector3.ZERO, 0.08)
	_cyl("acier", Vector3(X, y, 0), Vector3(X, y + 7.0, 0), 0.2, 10)
	_cyl("acier", Vector3(X, y + 7.0, 0), Vector3(X, y + 12.0, 0), 0.08, 8)
	_box("balise", Vector3(0.5, 0.5, 0.5), Vector3(X, y + 7.0, 0), Vector3.ZERO, 0.1)
	for s: Vector2 in [Vector2(-1, -1), Vector2(-1, 1), Vector2(1, -1), Vector2(1, 1)]:
		_box("balise", Vector3(0.5, 0.5, 0.5), Vector3(X + s.x * (W + 1.0), y + 1.6, s.y * (W + 1.0)), Vector3.ZERO, 0.1)

func _mast(m: Vector2) -> void:
	var b := Vector3(m.x, 0, m.y)
	_box("beton", Vector3(7.5, 1.6, 7.5), b + Vector3(0, 0.8, 0), Vector3.ZERO, 0.2)
	_solid(Vector3(7.5, 1.6, 7.5), b + Vector3(0, 0.8, 0))
	_truss("alterne", b + Vector3(0, 1.4, 0), b + Vector3(0, MAST_H - 12.0, 0), 5.2, 1.3, 5.2, 0.34)
	_solid(Vector3(3.6, MAST_H - 12.0, 3.6), b + Vector3(0, (MAST_H - 12.0) / 2, 0))
	_cyl("acier", b + Vector3(0, MAST_H - 12.5, 0), b + Vector3(0, MAST_H, 0), 0.16, 8)
	for y: float in [MAST_H * 0.5, MAST_H - 12.0]: _box("balise", Vector3(0.6, 0.6, 0.6), b + Vector3(0, y, 0), Vector3.ZERO, 0.1)

# câbles paratonnerre, en chaînette, d un sommet à l autre
func _wires() -> void:
	var tops := MASTS.map(func(m: Vector2) -> Vector3: return Vector3(m.x, MAST_H - 1.0, m.y))
	for e: Array in [[tops[0], tops[1], 5.0], [tops[0], tops[2], 5.0], [tops[1], Vector3(X, TOP + 12.0, 0), 1.5]]:
		var prev: Vector3 = e[0]
		for i in range(1, 15):
			var u := i / 14.0
			var p: Vector3 = (e[0] as Vector3).lerp(e[1], u) + Vector3.DOWN * (e[2] as float) * 4.0 * u * (1.0 - u)
			_bar("cable", prev, p, 0.1)
			prev = p

# bras d accès : passerelle en treillis accrochée à un poteau, tuyaux, soufflet au contact de la coque
func _arm(y: float, xf: float) -> void:
	var L := X - W - 0.8 - xf
	var crew := y == ARMS[1][0]
	var n := Node3D.new()
	n.position = Vector3(X - W - 0.8, y, -2.5)
	add_child(n)
	var w := 3.4 if crew else 2.4
	_truss("rouge" if not crew else "blanc", Vector3(0.6, 0, 0), Vector3(-L + 2.4, 0, 0), w, w, 2.6, 0.24)
	_box("sombre", Vector3(L - 1.5, 0.2, w), Vector3(-L / 2 + 0.6, -w / 2, 0), Vector3.ZERO, 0.04)
	_cyl("sombre", Vector3(0.5, -w * 0.9, 0), Vector3(0.5, w * 0.9, 0), 0.5, 16)              # charnière
	_bar("acier", Vector3(0.4, -w * 0.5 - 3.0, 0), Vector3(-L * 0.45, -w / 2, 0), 0.4)
	if crew:                                                                                   # passerelle fermée et salle blanche
		_box("blanc", Vector3(L - 4.0, 2.7, 2.6), Vector3(-L / 2 + 1.6, 0.1, 0), Vector3.ZERO, 0.12)
		for i in 5: _box("lampe", Vector3(1.3, 0.6, 0.08), Vector3(-1.6 - i * (L - 6.0) / 5.0, 0.5, 1.33), Vector3.ZERO, 0.02)
		_box("blanc", Vector3(4.2, 4.2, 4.6), Vector3(-L + 2.7, 0.2, 0), Vector3.ZERO, 0.3)
		_box("sombre", Vector3(4.4, 0.4, 4.8), Vector3(-L + 2.7, 1.6, 0), Vector3.ZERO, 0.08)
		_box("lampe", Vector3(1.6, 0.8, 0.1), Vector3(-L + 2.7, 0.5, 2.32), Vector3.ZERO, 0.02)
	for i in 3: _cyl("tuyau", Vector3(0.4, w / 2 + 0.3, -0.7 + i * 0.7), Vector3(-L + 2.0, w / 2 + 0.3, -0.7 + i * 0.7), 0.2 - i * 0.03, 10)
	for i in 5: _box("cable" if i % 2 else "sombre", Vector3(0.34, w * (0.85 - 0.05 * i), w * (0.85 - 0.05 * i)), Vector3(-L + 0.75 - i * 0.22, 0, 0), Vector3.ZERO, 0.1)
	_box("balise", Vector3(0.3, 0.3, 0.3), Vector3(-L + 2.5, w / 2 + (1.2 if crew else 0.7), 0), Vector3.ZERO, 0.06)
	var mi := _finish()
	mi.reparent(n, false)
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(L, w + 0.4, w)
	cs.shape = bs
	cs.position = n.position + Vector3(-L / 2, 0, 0)
	add_child(cs)
	arms.append(n)

# avant le décollage : les bras pivotent et dégagent la navette
func open_arms(time := 3.0) -> void:
	for i in arms.size():
		create_tween().tween_property(arms[i], "rotation:y", -1.75, time).set_delay(i * 0.25).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)

func _process(dt: float) -> void:
	_t += dt
	(_lamp_mats["balise"] as StandardMaterial3D).emission_energy_multiplier = 7.0 if fmod(_t, 1.6) < 0.5 else 0.4
