class_name HardSurface
extends StaticBody3D
# Outils pour construire un engin ou une épave par le code : boîtes aux arêtes cassées, plaques, tubes, formes tournées,
# fondus en un seul maillage avec une surface par matière (_mat, à définir dans chaque engin).
# Aussi : heap() et ore_material() pour les tas de roches.

var _st := {}

func _mat(_k: String) -> Material:
	return null

func _mesh() -> ArrayMesh:
	var am := ArrayMesh.new()
	for k: String in _st:
		(_st[k] as SurfaceTool).commit(am)
		am.surface_set_material(am.get_surface_count() - 1, _mat(k))
	_st.clear()
	return am

func _finish() -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = _mesh()
	mi.layers |= BuildingSkin.LAYER
	add_child(mi)
	return mi

# ---------------- géométrie
func _surf(k: String) -> SurfaceTool:
	if not _st.has(k):
		_st[k] = SurfaceTool.new()
		(_st[k] as SurfaceTool).begin(Mesh.PRIMITIVE_TRIANGLES)
	return _st[k]

# triangle tourné vers sa normale, quel que soit l ordre des points
func _tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, na: Vector3, nb: Vector3, nc: Vector3, edge := 0.0) -> void:
	var l := [[a, na], [b, nb], [c, nc]]
	if (c - a).cross(b - a).dot(na + nb + nc) < 0: l = [[a, na], [c, nc], [b, nb]]
	for e: Array in l:
		st.set_color(Color(edge, 0, 0))
		st.set_normal(e[1])
		st.add_vertex(e[0])

func _flat(st: SurfaceTool, pts: Array, n: Vector3, edge := 0.0) -> void:
	for i in range(1, pts.size() - 1): _tri(st, pts[0], pts[i], pts[i + 1], n, n, n, edge)

func _box(k: String, s: Vector3, pos: Vector3, rot := Vector3.ZERO, bevel := 0.03) -> void:
	_xbox(k, s, Transform3D(Basis.from_euler(rot), pos), bevel)

# boîte aux arêtes cassées
func _xbox(k: String, s: Vector3, t: Transform3D, bevel: float) -> void:
	var st := _surf(k)
	var h := s / 2
	var b := minf(bevel, minf(h.x, minf(h.y, h.z)) * 0.5)
	var pt := func(ax: int, sg: Vector3) -> Vector3:      # coin sg, sur la face d axe ax
		var v := (h - Vector3.ONE * b) * sg
		v[ax] = h[ax] * sg[ax]
		return t * v
	for ax in 3:
		var u := (ax + 1) % 3
		var w := (ax + 2) % 3
		for s0: float in [-1.0, 1.0]:
			var q := []
			for e: Array in [[-1.0, -1.0], [1.0, -1.0], [1.0, 1.0], [-1.0, 1.0]]:
				var sg := Vector3.ZERO
				sg[ax] = s0; sg[u] = e[0]; sg[w] = e[1]
				q.append(pt.call(ax, sg))
			var n := Vector3.ZERO
			n[ax] = s0
			_flat(st, q, (t.basis * n).normalized())
			for s1: float in [-1.0, 1.0]:                 # arête entre les faces ax et u, le long de w
				var g0 := Vector3.ZERO
				g0[ax] = s0; g0[u] = s1; g0[w] = -1.0
				var g1 := g0
				g1[w] = 1.0
				n = Vector3.ZERO
				n[ax] = s0; n[u] = s1
				_flat(st, [pt.call(ax, g0), pt.call(ax, g1), pt.call(u, g1), pt.call(u, g0)], (t.basis * n).normalized(), 1.0)
	for i in 8:
		var sg := Vector3(1 if i & 1 else -1, 1 if i & 2 else -1, 1 if i & 4 else -1)
		_flat(st, [pt.call(0, sg), pt.call(1, sg), pt.call(2, sg)], (t.basis * sg).normalized(), 1.0)

# plaque : contour convexe (z, y) épaissi le long de x
func _slab(k: String, prof: PackedVector2Array, x: float, e: float) -> void:
	var st := _surf(k)
	var c := Vector2.ZERO
	for p in prof: c += p / prof.size()
	for s: float in [-1.0, 1.0]:
		var q := []
		for p in prof: q.append(Vector3(x + s * e / 2, p.y, p.x))
		_flat(st, q, Vector3(s, 0, 0))
	for i in prof.size():
		var a := prof[i]
		var b := prof[(i + 1) % prof.size()]
		var d := (b - a).normalized()
		var n := Vector2(d.y, -d.x)
		if n.dot((a + b) / 2 - c) < 0: n = -n
		_flat(st, [Vector3(x - e / 2, a.y, a.x), Vector3(x + e / 2, a.y, a.x), Vector3(x + e / 2, b.y, b.x), Vector3(x - e / 2, b.y, b.x)], Vector3(0, n.y, n.x), 1.0)

func _cyl(k: String, a: Vector3, b: Vector3, r: float, seg := 12) -> void:
	var st := _surf(k)
	var d := (b - a).normalized()
	var u := d.cross(Vector3.UP if absf(d.y) < 0.9 else Vector3.RIGHT).normalized()
	var w := d.cross(u)
	var ca := []
	var cb := []
	for i in seg:
		var n0 := u * cos(i * TAU / seg) + w * sin(i * TAU / seg)
		var n1 := u * cos((i + 1) * TAU / seg) + w * sin((i + 1) * TAU / seg)
		_tri(st, a + n0 * r, b + n0 * r, b + n1 * r, n0, n0, n1)
		_tri(st, a + n0 * r, b + n1 * r, a + n1 * r, n0, n1, n1)
		ca.append(a + n0 * r)
		cb.append(b + n0 * r)
	_flat(st, ca, -d)
	_flat(st, cb, d)

# forme tournée autour de l axe de la roue : points (x, rayon) ; sens = -1 pour retourner les normales
func _lathe(k: String, c: Vector3, prof: Array, seg: int, sens := 0.0) -> void:
	var st := _surf(k)
	if sens == 0.0: sens = signf((prof[-1] as Vector2).x - (prof[0] as Vector2).x)
	for j in prof.size() - 1:
		var a: Vector2 = prof[j]
		var b: Vector2 = prof[j + 1]
		var d := (b - a).normalized()
		var n := Vector2(-d.y, d.x) * sens       # vers l extérieur du profil
		for i in seg:
			var e0 := Vector3(0, cos(i * TAU / seg), sin(i * TAU / seg))
			var e1 := Vector3(0, cos((i + 1) * TAU / seg), sin((i + 1) * TAU / seg))
			var n0 := Vector3(n.x, 0, 0) + e0 * n.y
			var n1 := Vector3(n.x, 0, 0) + e1 * n.y
			var p0 := c + Vector3(a.x, 0, 0) + e0 * a.y
			var p1 := c + Vector3(a.x, 0, 0) + e1 * a.y
			var q0 := c + Vector3(b.x, 0, 0) + e0 * b.y
			var q1 := c + Vector3(b.x, 0, 0) + e1 * b.y
			_tri(st, p0, q0, q1, n0, n0, n1)
			_tri(st, p0, q1, p1, n0, n1, n1)

# forme tournée autour de l axe Y : points (rayon, hauteur), du bas vers le haut, normales vers l extérieur
func _turn(k: String, prof: Array, seg: int) -> void:
	var st := _surf(k)
	for j in prof.size() - 1:
		var a: Vector2 = prof[j]
		var b: Vector2 = prof[j + 1]
		var d := (b - a).normalized()
		for i in seg:
			var e0 := Vector3(cos(i * TAU / seg), 0, sin(i * TAU / seg))
			var e1 := Vector3(cos((i + 1) * TAU / seg), 0, sin((i + 1) * TAU / seg))
			var n0 := e0 * d.y - Vector3.UP * d.x
			var n1 := e1 * d.y - Vector3.UP * d.x
			var ya := Vector3.UP * a.y
			var yb := Vector3.UP * b.y
			_tri(st, e0 * a.x + ya, e0 * b.x + yb, e1 * b.x + yb, n0, n0, n1)
			if a.x > 0.001: _tri(st, e0 * a.x + ya, e1 * b.x + yb, e1 * a.x + ya, n0, n1, n1)

# coque galbée : coupes (mêmes nombres de points) le long de z, reliées par des courbes. ferme = contour qui boucle.
# u = position le long des coupes (0 à coupes-1), v = position le long du contour (0 à points)
static func _cr(a: Vector3, b: Vector3, c: Vector3, d: Vector3, t: float) -> Vector3:
	return 0.5 * (2.0 * b + (c - a) * t + (2.0 * a - 5.0 * b + 4.0 * c - d) * t * t + (3.0 * b - a - 3.0 * c + d) * t * t * t)

func _pt(secs: Array, ferme: bool, u: float, v: float) -> Vector3:
	var n: int = secs[0].size()
	var m := secs.size()
	var j := clampi(floori(u), 0, m - 2)
	var i := floori(v) if ferme else clampi(floori(v), 0, n - 2)
	var q := []
	for dj in 4:
		var l: Array = secs[clampi(j + dj - 1, 0, m - 1)]
		var k := []
		for di in 4: k.append(l[posmod(i + di - 1, n) if ferme else clampi(i + di - 1, 0, n - 1)])
		q.append(_cr(k[0], k[1], k[2], k[3], v - i))
	return _cr(q[0], q[1], q[2], q[3], u - j)

func _nor(secs: Array, ferme: bool, u: float, v: float) -> Vector3:
	var n: int = secs[0].size()
	var m := secs.size()
	var e := 0.02
	var va := v - e if ferme else maxf(v - e, 0.0)
	var vb := v + e if ferme else minf(v + e, n - 1.0)
	var du := _pt(secs, ferme, minf(u + e, m - 1.0), v) - _pt(secs, ferme, maxf(u - e, 0.0), v)
	var dv := _pt(secs, ferme, u, vb) - _pt(secs, ferme, u, va)
	var w := dv.cross(du).normalized()
	# centre de la coupe à cet endroit, sur la même courbe : il dit où est l extérieur
	var j := clampi(floori(u), 0, m - 2)
	var q := []
	for dj in 4:
		var c0 := Vector3.ZERO
		for p: Vector3 in secs[clampi(j + dj - 1, 0, m - 1)]: c0 += p / n
		q.append(c0)
	var c := _cr(q[0], q[1], q[2], q[3], u - j)
	var p0 := _pt(secs, ferme, u, v)
	return w if w.dot(p0 - c) > 0 else -w

func _coque(k: String, secs: Array, ferme := true, bouts := true) -> void:
	var n: int = secs[0].size()
	var fin := float(n) if ferme else n - 1.0
	_peau(k, secs, ferme, 0.0, secs.size() - 1.0, 0.0, fin, 0.0, 0.0, false)
	if not bouts: return
	for e: Array in [[0.0, Vector3.FORWARD], [secs.size() - 1.0, Vector3.BACK]]:
		var l := []
		for i in int(fin * 5) + (0 if ferme else 1): l.append(_pt(secs, ferme, e[0], i / 5.0))
		_flat(_surf(k), l, e[1])

# panneau posé sur une coque galbée : il en suit la courbe. e = épaisseur (négative : paroi intérieure), rond = coins arrondis
func _peau(k: String, secs: Array, ferme: bool, u0: float, u1: float, v0: float, v1: float, e := 0.04, rond := 0.2, tranche := true) -> void:
	var st := _surf(k)
	var nu := maxi(2, ceili((u1 - u0) * 9.0))
	var nv := maxi(2, ceili((v1 - v0) * 6.0))
	var g := []
	for a in nu + 1:
		var l := []
		for b in nv + 1:
			var x := 2.0 * a / nu - 1.0
			var y := 2.0 * b / nv - 1.0
			var u := lerpf(u0, u1, 0.5 + 0.5 * x * sqrt(1.0 - rond * y * y))
			var v := lerpf(v0, v1, 0.5 + 0.5 * y * sqrt(1.0 - rond * x * x))
			var w := _nor(secs, ferme, u, v)
			var p := _pt(secs, ferme, u, v)
			l.append([p + w * e, w if e >= 0.0 else -w, p - w * 0.02, w])
		g.append(l)
	for a in nu:
		for b in nv:
			var q := [g[a][b], g[a + 1][b], g[a + 1][b + 1], g[a][b + 1]]
			_tri(st, q[0][0], q[1][0], q[2][0], q[0][1], q[1][1], q[2][1])
			_tri(st, q[0][0], q[2][0], q[3][0], q[0][1], q[2][1], q[3][1])
	if not tranche: return
	var bord := []
	for a in nu: bord.append(g[a][0])
	for b in nv: bord.append(g[nu][b])
	for a in nu: bord.append(g[nu - a][nv])
	for b in nv: bord.append(g[0][nv - b])
	var c: Vector3 = g[nu / 2][nv / 2][0]
	for i in bord.size():
		var p: Array = bord[i]
		var q: Array = bord[(i + 1) % bord.size()]
		var d := ((q[0] - p[0]) as Vector3).cross(p[3]).normalized()
		if d.dot((p[0] + q[0]) / 2.0 - c) < 0: d = -d
		_flat(st, [p[2], q[2], q[0], p[0]], (d + p[3] * 0.4).normalized(), 1.0)

# tube qui suit une suite de points
func _tube(k: String, pts: Array, ray: float, seg := 12) -> void:
	var st := _surf(k)
	var an := []
	for i in pts.size():
		var d := ((pts[mini(i + 1, pts.size() - 1)] - pts[maxi(i - 1, 0)]) as Vector3).normalized()
		var x := d.cross(Vector3.UP if absf(d.y) < 0.9 else Vector3.RIGHT).normalized()
		var y := d.cross(x)
		var l := []
		for s in seg: l.append(x * cos(s * TAU / seg) + y * sin(s * TAU / seg))
		an.append(l)
	for i in pts.size() - 1:
		for s in seg:
			var t := (s + 1) % seg
			var q := [[pts[i], an[i][s]], [pts[i + 1], an[i + 1][s]], [pts[i + 1], an[i + 1][t]], [pts[i], an[i][t]]]
			_tri(st, q[0][0] + q[0][1] * ray, q[1][0] + q[1][1] * ray, q[2][0] + q[2][1] * ray, q[0][1], q[1][1], q[2][1])
			_tri(st, q[0][0] + q[0][1] * ray, q[2][0] + q[2][1] * ray, q[3][0] + q[3][1] * ray, q[0][1], q[2][1], q[3][1])
	for e: int in [0, pts.size() - 1]:      # bouts arrondis
		_boule(k, pts[e], ray * 0.995)

func _boule(k: String, c: Vector3, ray: float, seg := 14) -> void:
	var st := _surf(k)
	var f := func(a: int, b: int) -> Vector3:
		var t := a * PI / (seg / 2)
		return Vector3(sin(t) * cos(b * TAU / seg), cos(t), sin(t) * sin(b * TAU / seg))
	for a in seg / 2:
		for b in seg:
			var q := [f.call(a, b), f.call(a + 1, b), f.call(a + 1, b + 1), f.call(a, b + 1)]
			_tri(st, c + q[0] * ray, c + q[1] * ray, c + q[2] * ray, q[0], q[1], q[2])
			_tri(st, c + q[0] * ray, c + q[2] * ray, c + q[3] * ray, q[0], q[2], q[3])

# ---------------- minerai
static var _ore: ShaderMaterial
static func ore_material() -> ShaderMaterial:
	if _ore: return _ore
	_ore = ShaderMaterial.new()
	_ore.shader = load("res://shaders/minerai.gdshader")
	_ore.set_shader_parameter("relief", load("res://assets/sols/lune/rocaille_couleur.webp"))
	return _ore

# tas de minerai : un cône bosselé, de petits éclats posés dessus et autour (le grain fin est dans la matière)
# sol(x, z) = hauteur du terrain sous le tas, par rapport à son centre (facultatif) ; eclats = false : forme seule, pour les collisions
static func heap(r: float, h: float, seed_: int, sol := Callable(), eclats := true) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_
	var nz := FastNoiseLite.new()
	nz.seed = seed_
	nz.frequency = 0.55
	var top := func(x: float, z: float) -> float:
		var d := Vector2(x, z).length() / r
		var y0: float = sol.call(x, z) if sol.is_valid() else 0.0
		if d > 1.0: return y0 - 0.4       # le bord plonge sous le sol
		# pente d éboulis régulière, sommet arrondi, quelques coulées
		return y0 + h * (1.12 - sqrt(d * d + 0.03)) + (nz.get_noise_2d(x * 2.0, z * 2.0) * 0.16 + nz.get_noise_2d(x * 9.0, z * 9.0) * 0.03) * h * (1.0 - d * 0.8) - 0.4 * smoothstep(0.9, 1.0, d)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(0)            # tas lisse
	var nr := 26
	var ns := 96
	var g := []
	for j in nr + 1:
		var row := []
		for i in ns:
			var a := (i + 0.5 * (j % 2)) * TAU / ns
			var d := r * j / nr * (1.0 + 0.1 * nz.get_noise_2d(cos(a) * 3.0, sin(a) * 3.0))
			row.append(Vector3(cos(a) * d, top.call(cos(a) * d, sin(a) * d), sin(a) * d))
		g.append(row)
	for j in nr:
		for i in ns:
			var k := (i + 1) % ns
			st.set_color(Color(rng.randf(), 0, 0))
			for p: Vector3 in [g[j][i], g[j + 1][i], g[j + 1][k], g[j][i], g[j + 1][k], g[j][k]]: st.add_vertex(p)
	st.set_smooth_group(-1)           # éclats à facettes nettes, éparpillés aussi autour du pied
	for b in (int(300 * r) if eclats else 0):
		var a := rng.randf() * TAU
		var d := r * (sqrt(rng.randf()) if b % 2 else 0.88 + 0.3 * pow(rng.randf(), 2.0))
		var s := r * (0.003 + 0.008 * pow(rng.randf(), 2.5))
		var c := Vector3(cos(a) * d, (top.call(cos(a) * d, sin(a) * d) if d < r * 0.93 else (sol.call(cos(a) * d, sin(a) * d) if sol.is_valid() else 0.0)) + s * 0.3, sin(a) * d)
		var bs := Basis.from_euler(Vector3(rng.randf() * TAU, rng.randf() * TAU, rng.randf() * TAU)).scaled(Vector3(s, s * rng.randf_range(0.6, 1.0), s * rng.randf_range(0.7, 1.3)))
		st.set_color(Color(rng.randf(), 0, 0))
		var v := []
		for e: Vector3 in [Vector3.UP, Vector3.DOWN, Vector3.RIGHT, Vector3.LEFT, Vector3.BACK, Vector3.FORWARD]:
			v.append(c + bs * (e * rng.randf_range(0.8, 1.2) + Vector3(rng.randf_range(-0.3, 0.3), rng.randf_range(-0.3, 0.3), rng.randf_range(-0.3, 0.3))))
		for f: Array in [[0, 2, 4], [0, 4, 3], [0, 3, 5], [0, 5, 2], [1, 4, 2], [1, 3, 4], [1, 5, 3], [1, 2, 5]]:
			var p0: Vector3 = v[f[0]]
			var p1: Vector3 = v[f[1]]
			var p2: Vector3 = v[f[2]]
			if (p2 - p0).cross(p1 - p0).dot((p0 + p1 + p2) / 3 - c) < 0:
				var t := p1
				p1 = p2
				p2 = t
			for p: Vector3 in [p0, p1, p2]: st.add_vertex(p)
	st.generate_normals()
	return st.commit()
