class_name BaseLunaire
extends HardSurface
# Outils communs aux bâtiments de la base lunaire (forteresse, silo, berceau, hangar) : matières à panneaux
# et pièces réutilisables. Repère de chaque bâtiment : le sol à y = 0, la façade du côté +Z.

static var _mats := {}
var clignotants: Array[StandardMaterial3D] = []
var _t := 0.0
var variante := ""            # plusieurs formes pour une même classe
var portee := 110.0          # au-delà, les petites pièces (barrières, échelles, câbles, grilles) ne sont plus dessinées
var _petit := false
static var _faits := {}      # maillages déjà construits : partagés par les bâtiments de la même sorte

func _surf(k: String) -> SurfaceTool:
	return super(k + "*" if _petit else k)

func _mesh() -> ArrayMesh:
	var am := ArrayMesh.new()
	for k: String in _st:
		(_st[k] as SurfaceTool).commit(am)
		am.surface_set_material(am.get_surface_count() - 1, _mat(k.trim_suffix("*")))
	_st.clear()
	return am

func _finish() -> MeshInstance3D:
	var tout := _st
	var gros: MeshInstance3D
	for petit: bool in [false, true]:
		var cle := str(get_script().resource_path, variante, petit)
		if not _faits.has(cle):
			_st = {}
			for k: String in tout:
				if k.ends_with("*") == petit: _st[k] = tout[k]
			_faits[cle] = _mesh()
		var mi := MeshInstance3D.new()
		mi.mesh = _faits[cle]
		mi.layers |= BuildingSkin.LAYER
		if petit: mi.visibility_range_end = portee
		else:
			gros = mi
			_dur(cle)
		add_child(mi)
	_st = {}
	return gros

# tout ce qui se voit en gros est solide pour les robots (couche DECOR, vue par eux seuls) : piliers, contreforts, machines.
# Les formes simples (_solide, _convexe) restent : elles arrêtent aussi les tirs et la caméra.
const DECOR := 1 << 20
static var _durs := {}
func _dur(cle: String) -> void:
	if not _durs.has(cle): _durs[cle] = (_faits[cle] as Mesh).create_trimesh_shape()
	if _durs[cle] == null: return
	var b := StaticBody3D.new()
	b.collision_layer = DECOR
	b.collision_mask = 0
	var cs := CollisionShape3D.new()
	cs.shape = _durs[cle]
	b.add_child(cs)
	add_child(b)

static func _panneau(c: String, taille: Vector2, metal := 0.15, rug := 0.6, rayon := 0.0, genre := 0, c2 := "0b0b0c", use := 0.6, sale := 0.6) -> ShaderMaterial:
	var key := str([c, taille, metal, rug, rayon, genre, c2, use, sale])
	if _mats.has(key): return _mats[key]
	BuildingSkin._make_noise()
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/panneaux.gdshader")
	m.set_shader_parameter("teinte", Color(c))
	m.set_shader_parameter("teinte2", Color(c2))
	m.set_shader_parameter("taille", taille)
	m.set_shader_parameter("metal", metal)
	m.set_shader_parameter("rugosite", rug)
	m.set_shader_parameter("rayon", rayon)
	m.set_shader_parameter("genre", genre)
	m.set_shader_parameter("ecaille", use)
	m.set_shader_parameter("poussiereux", sale)
	m.set_shader_parameter("poussiere", Color("8d8d90") if Mars.lune() else Color("b0714a"))
	BuildingSkin.fines(m)
	_mats[key] = m
	return m

func _mat(k: String) -> Material:
	match k:
		"beton": return _panneau("787a79", Vector2(3.2, 1.9))
		"clair": return _panneau("999b98", Vector2(2.2, 1.5), 0.2, 0.5)
		"titane": return _panneau("6a6e73", Vector2(1.7, 1.2), 0.55, 0.45)
		"fonce": return _panneau("43474d", Vector2(1.6, 1.1), 0.5, 0.5)
		"nervure": return _panneau("868887", Vector2(9.0, 2.6), 0.2, 0.55)
		"danger": return _panneau("e0a11e", Vector2(0.62, 1), 0.1, 0.55, 0.0, 1, "17181a", 0.9)
		"solaire": return _panneau("16305e", Vector2(0.52, 0.52), 0.35, 0.16, 0.0, 2, "0b0b0c", 0.0, 0.18)
		"grille": return _panneau("6a6d72", Vector2(0.16, 0.16), 0.7, 0.45, 0.0, 3, "0c0d0f", 0.5, 0.35)
		"noir": return BuildingSkin.worn(Color("1d1f23"), 0.4, 0.55, 0.3, 0.3)
		"acier": return BuildingSkin.worn(Color("a6aab0"), 0.85, 0.32, 0.1, 0.35)
		"jaune": return BuildingSkin.worn(Color("d39a22"), 0.15, 0.48, 0.75, 0.4)
		"cable": return BuildingSkin.worn(Color("17181a"), 0.0, 0.75, 0.0, 0.2)
		"vitre": return _verre("vitre", Color("0a1a20"), Color("2f8496"), 0.11)
		"dome": return _bulle()
		"plante": return BuildingSkin.worn(Color("2c5a24"), 0.0, 0.8, 0.0, 0.0)
		"rouge": return _lampe(k, Color("ff2a18"), 4.0)
		"phare": return _lampe(k, Color("ffe3b4"), 4.5)
		"orange": return _lampe(k, Color("ff9a2a"), 3.0)
		"blanche": return _lampe(k, Color("eaf6ff"), 3.5)
		"cyan": return _lampe(k, Color("6fe0f0"), 2.6)
		"hublot": return _lampe(k, CHAUD, 2.6)
	return null

static func _lampe(k: String, c: Color, e: float) -> StandardMaterial3D:
	if _mats.has(k): return _mats[k]
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.emission_enabled = true
	m.emission = c
	m.emission_energy_multiplier = e
	_mats[k] = m
	return m

static func _verre(k: String, c: Color, lueur: Color, e: float) -> StandardMaterial3D:
	var m := _lampe(k, c, e)
	m.emission = lueur
	m.metallic = 0.6
	m.roughness = 0.08
	return m

# vitrage doré des cabines : verre sombre très brillant, à peine éclairé de l intérieur
static func _baie() -> ShaderMaterial:
	if _mats.has("dore"): return _mats["dore"]
	BuildingSkin._make_noise()
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/baie.gdshader")
	m.set_shader_parameter("bruit", BuildingSkin._noise)
	_mats["dore"] = m
	return m

static func _bulle() -> StandardMaterial3D:
	if _mats.has("dome"): return _mats["dome"]
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.3, 0.55, 0.68, 0.3)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.roughness = 0.05
	m.metallic = 0.3
	m.metallic_specular = 0.9
	m.rim_enabled = true
	m.rim = 0.7
	m.rim_tint = 0.4
	m.emission_enabled = true
	m.emission = Color("4aa8c4")
	m.emission_energy_multiplier = 0.05
	_mats["dome"] = m
	return m

func _process(dt: float) -> void:
	_t += dt
	for i in clignotants.size(): clignotants[i].emission_energy_multiplier = 7.0 if fmod(_t + i * 0.37, 1.5) < 0.22 else 0.35

# ---------------- repères
static func _tr(pos: Vector3, rot := Vector3.ZERO) -> Transform3D:
	return Transform3D(Basis.from_euler(rot), pos)

# repère d un profil (z, y) tiré le long de x
static func _long_x(x: float) -> Transform3D:
	return Transform3D(Basis(Vector3(0, 0, 1), Vector3(0, 1, 0), Vector3(1, 0, 0)), Vector3(x, 0, 0))

# repère d un profil (distance à l axe, y) dans la direction a (0 = +Z)
static func _radial(a: float) -> Transform3D:
	var r := Vector3(sin(a), 0, cos(a))
	return Transform3D(Basis(r, Vector3.UP, r.cross(Vector3.UP)), Vector3.ZERO)

# ---------------- formes
# contour convexe (x, y) tiré le long de z sur la longueur e, arêtes des bouts cassées
func _ext(k: String, prof: Array, t: Transform3D, e: float, b := 0.06) -> void:
	var st := _surf(k)
	var c := Vector2.ZERO
	for p: Vector2 in prof: c += p / prof.size()
	var petit := prof.map(func(p: Vector2) -> Vector2: return p - (p - c).normalized() * b * 1.3)
	var n := prof.size()
	for s: float in [-1.0, 1.0]:
		var q := []
		for p: Vector2 in petit: q.append(t * Vector3(p.x, p.y, s * e / 2))
		_flat(st, q, (t.basis * Vector3(0, 0, s)).normalized())
	for i in n:
		var p0: Vector2 = prof[i]
		var p1: Vector2 = prof[(i + 1) % n]
		var d := (p1 - p0).normalized()
		var w := Vector2(d.y, -d.x)
		if w.dot((p0 + p1) / 2 - c) < 0: w = -w
		var z := e / 2 - b
		_flat(st, [t * Vector3(p0.x, p0.y, -z), t * Vector3(p1.x, p1.y, -z), t * Vector3(p1.x, p1.y, z), t * Vector3(p0.x, p0.y, z)], (t.basis * Vector3(w.x, w.y, 0)).normalized())
		for s: float in [-1.0, 1.0]:
			var g0: Vector2 = petit[i]
			var g1: Vector2 = petit[(i + 1) % n]
			_flat(st, [t * Vector3(p0.x, p0.y, s * z), t * Vector3(p1.x, p1.y, s * z), t * Vector3(g1.x, g1.y, s * e / 2), t * Vector3(g0.x, g0.y, s * e / 2)], (t.basis * Vector3(w.x, w.y, s)).normalized(), 1.0)

# profil (rayon, hauteur) tourné autour de Y, de l angle a0 à a1 (0 = +Z). Contour parcouru dans le sens inverse des aiguilles = normales dehors.
# facettes : pans coupés ; bouche : ferme les deux bouts (contour fermé seulement)
func _revol(k: String, prof: Array, seg: int, t := Transform3D.IDENTITY, a0 := 0.0, a1 := TAU, facettes := false, bouche := false) -> void:
	var st := _surf(k)
	for j in prof.size() - 1:
		var a: Vector2 = prof[j]
		var b: Vector2 = prof[j + 1]
		if a.is_equal_approx(b): continue
		var d := (b - a).normalized()
		for i in seg:
			var t0 := lerpf(a0, a1, float(i) / seg)
			var t1 := lerpf(a0, a1, float(i + 1) / seg)
			var e0 := Vector3(sin(t0), 0, cos(t0))
			var e1 := Vector3(sin(t1), 0, cos(t1))
			var n0 := (e0 * d.y - Vector3.UP * d.x).normalized()
			var n1 := (e1 * d.y - Vector3.UP * d.x).normalized()
			if facettes:
				n0 = ((n0 + n1) / 2).normalized()
				n1 = n0
			n0 = (t.basis * n0).normalized()
			n1 = (t.basis * n1).normalized()
			var p0 := t * (e0 * a.x + Vector3.UP * a.y)
			var p1 := t * (e1 * a.x + Vector3.UP * a.y)
			var q0 := t * (e0 * b.x + Vector3.UP * b.y)
			var q1 := t * (e1 * b.x + Vector3.UP * b.y)
			if b.x > 0.001: _tri(st, p0, q0, q1, n0, n0, n1)
			if a.x > 0.001: _tri(st, p0, q1, p1, n0, n1, n1)
	if not bouche: return
	var pts := PackedVector2Array(prof)
	if pts[0].is_equal_approx(pts[-1]): pts.remove_at(pts.size() - 1)
	var ix := Geometry2D.triangulate_polygon(pts)
	for e: Array in [[a0, -1.0], [a1, 1.0]]:
		var r := Vector3(sin(e[0]), 0, cos(e[0]))
		var n: Vector3 = (t.basis * (Vector3(cos(e[0]), 0, -sin(e[0])) * e[1])).normalized()
		for i in range(0, ix.size(), 3):
			var q := []
			for z in 3: q.append(t * (r * pts[ix[i + z]].x + Vector3.UP * pts[ix[i + z]].y))
			_tri(st, q[0], q[1], q[2], n, n, n)

static func _demi(r: float, h: float, y := 0.0, n := 8) -> Array:      # profil d un dôme
	var l := []
	for i in n + 1: l.append(Vector2(maxf(0.0, r * cos(i * PI / 2 / n)), y + h * sin(i * PI / 2 / n)))
	return l

func _bille(s: Vector3, c: Vector3) -> void:      # collision ronde
	var cs := CollisionShape3D.new()
	var sp := SphereShape3D.new()
	sp.radius = s.x
	cs.shape = sp
	cs.position = c
	add_child(cs)

func _solide(s: Vector3, p: Vector3, rot := Vector3.ZERO) -> void:
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = s
	cs.shape = bs
	cs.position = p
	cs.rotation = rot
	add_child(cs)

func _convexe(pts: Array) -> void:
	var cs := CollisionShape3D.new()
	var c := ConvexPolygonShape3D.new()
	c.points = PackedVector3Array(pts)
	cs.shape = c
	add_child(cs)

# collision du même volume que _ext
func _solide_ext(prof: Array, t: Transform3D, e: float) -> void:
	var l := []
	for p: Vector2 in prof:
		for s: float in [-0.5, 0.5]: l.append(t * Vector3(p.x, p.y, s * e))
	_convexe(l)

# ---------------- pièces
func _garde(pts: Array, h := 1.1, k := "jaune") -> void:       # garde-corps le long d une ligne
	var avant := _petit
	_petit = true
	for i in pts.size() - 1:
		var a: Vector3 = pts[i]
		var b: Vector3 = pts[i + 1]
		var n := maxi(1, roundi(a.distance_to(b) / 1.5))
		for j in n + 1:
			var p := a.lerp(b, float(j) / n)
			_cyl(k, p, p + Vector3.UP * h, 0.035, 8)
		for y: float in [h, h * 0.55]: _cyl(k, a + Vector3.UP * y, b + Vector3.UP * y, 0.035, 8)
		_cyl("titane", a + Vector3.UP * 0.06, b + Vector3.UP * 0.06, 0.05, 6)
	_petit = avant

func _escalier(a: Vector3, b: Vector3, larg: float, cote: Vector3) -> void:   # du bas a au haut b
	var avant := _petit
	_petit = true
	var n := maxi(2, roundi((b.y - a.y) / 0.24))
	var d := b - a
	var plat := Vector3(d.x, 0, d.z).normalized()
	for i in n:
		var p := a + d * ((i + 0.5) / n)
		_xbox("grille", Vector3(larg, 0.05, 0.3), Transform3D(Basis(cote, Vector3.UP, plat), p), 0.01)
	for s: float in [-1.0, 1.0]:
		var o := cote * s * larg / 2
		var l := d.length()
		_xbox("titane", Vector3(0.07, 0.26, l), Transform3D(Basis.looking_at(-d.normalized(), Vector3.UP), (a + b) / 2 + o), 0.02)
		_garde([a + o, b + o], 1.0)
	_petit = avant

func _echelle(p: Vector3, h: float, dehors: Vector3) -> void:
	var avant := _petit
	_petit = true
	var c := dehors.cross(Vector3.UP)
	for s: float in [-1.0, 1.0]: _cyl("jaune", p + c * 0.25 * s, p + c * 0.25 * s + Vector3.UP * h, 0.035, 8)
	for i in int(h / 0.32): _cyl("jaune", p + c * 0.25 + Vector3.UP * (0.2 + i * 0.32), p - c * 0.25 + Vector3.UP * (0.2 + i * 0.32), 0.022, 6)
	_petit = avant

func _verin(a: Vector3, b: Vector3, r: float) -> void:
	var m := a.lerp(b, 0.56)
	_cyl("fonce", a, m, r, 18)
	_cyl("jaune", a.lerp(m, 0.9), m + (m - a).normalized() * 0.05, r * 1.12, 18)
	_cyl("acier", m, b, r * 0.58, 16)
	var x := (b - a).normalized().cross(Vector3.UP).normalized() * r * 1.35
	for p: Vector3 in [a, b]: _cyl("titane", p - x, p + x, r * 1.15, 18)

func _cable(a: Vector3, b: Vector3, mou: float, r := 0.05, k := "cable") -> void:
	var avant := _petit
	_petit = true
	var l := []
	for i in 13:
		var u := i / 12.0
		l.append(a.lerp(b, u) - Vector3.UP * mou * 4.0 * u * (1.0 - u))
	_tube(k, l, r, 8)
	_petit = avant

func _coude(k: String, pts: Array, r: float) -> void:        # tuyau à angles arrondis, avec colliers
	var l := [pts[0]]
	for i in range(1, pts.size() - 1):
		var a: Vector3 = pts[i] + (pts[i - 1] - pts[i]).normalized() * r * 2.4
		var b: Vector3 = pts[i] + (pts[i + 1] - pts[i]).normalized() * r * 2.4
		for j in 6: l.append(a.lerp(pts[i], j / 5.0).lerp((pts[i] as Vector3).lerp(b, j / 5.0), j / 5.0))
	l.append(pts[-1])
	_tube(k, l, r, 14)
	for i in pts.size() - 1:
		var d: Vector3 = pts[i + 1] - pts[i]
		for j in int(d.length() / 2.2):
			var p: Vector3 = pts[i] + d.normalized() * (1.1 + j * 2.2)
			_cyl("fonce", p - d.normalized() * 0.07, p + d.normalized() * 0.07, r * 1.25, 14)

func _treillis(p: Vector3, h: float, l: float, k := "titane") -> void:      # mât en treillis
	var avant := _petit
	_petit = true
	var n := maxi(2, roundi(h / (l * 1.6)))
	for i in 4:
		var c := Vector3(1 if i in [0, 1] else -1, 0, 1 if i in [1, 2] else -1) * l / 2
		var d := Vector3(1 if i in [3, 0] else -1, 0, 1 if i in [0, 1] else -1) * l / 2
		_cyl(k, p + c, p + c * 0.55 + Vector3.UP * h, 0.05, 8)
		for j in n:
			var u := float(j) / n
			var w := float(j + 1) / n
			var c0 := p + c * lerpf(1, 0.55, u) + Vector3.UP * h * u
			var d1 := p + d * lerpf(1, 0.55, w) + Vector3.UP * h * w
			var c1 := p + c * lerpf(1, 0.55, w) + Vector3.UP * h * w
			_cyl(k, c0, d1, 0.028, 6)
			_cyl(k, c1, d1, 0.028, 6)
	_petit = avant

func _antenne(p: Vector3, h: float, feu := true) -> void:
	_cyl("fonce", p, p + Vector3.UP * 0.35, 0.16, 12)
	_cyl("acier", p, p + Vector3.UP * h * 0.55, 0.06, 10)
	_cyl("acier", p + Vector3.UP * h * 0.55, p + Vector3.UP * h, 0.03, 8)
	for i in 3: _cyl("acier", p + Vector3(-0.35 + i * 0.07, h * (0.5 + i * 0.14), 0), p + Vector3(0.35 - i * 0.07, h * (0.5 + i * 0.14), 0), 0.02, 6)
	if feu: _feu(p + Vector3.UP * h)

func _parabole(p: Vector3, r: float, vers: Vector3, pied := 1.5) -> void:
	_revol("titane", [Vector2(0.0, 0), Vector2(r * 0.34, 0), Vector2(r * 0.34, 0.25), Vector2(r * 0.16, 0.4), Vector2(r * 0.12, pied), Vector2(0.0, pied)], 20, _tr(p))
	var c := p + Vector3.UP * pied
	var y := vers.normalized()
	var x := y.cross(Vector3.UP).normalized()
	var t := Transform3D(Basis(x, y, x.cross(y)), c + y * r * 0.18)
	_xbox("fonce", Vector3(r * 0.42, r * 0.5, r * 0.42), Transform3D(t.basis, c), 0.05)
	var l := []
	for i in 9: l.append(Vector2(r * i / 8.0, r * 0.3 * pow(i / 8.0, 2)))
	var dos := l.duplicate()
	dos.append(Vector2(r * 1.02, r * 0.33))
	_revol("clair", dos, 36, t)
	var face := l.map(func(q: Vector2) -> Vector2: return q + Vector2(0, 0.05))
	face.reverse()
	_revol("nervure", face, 36, t)
	_revol("fonce", [Vector2(r * 0.98, r * 0.3), Vector2(r * 1.04, r * 0.3), Vector2(r * 1.04, r * 0.36), Vector2(r * 0.98, r * 0.36), Vector2(r * 0.98, r * 0.3)], 36, t)
	for i in 3:
		var a := i * TAU / 3
		_cyl("acier", t * Vector3(sin(a) * r * 0.75, r * 0.2, cos(a) * r * 0.75), t * Vector3(0, r * 0.75, 0), 0.03, 6)
	_revol("fonce", [Vector2(0, r * 0.68), Vector2(r * 0.1, r * 0.7), Vector2(r * 0.07, r * 0.84), Vector2(0, r * 0.84)], 12, t)

# panneau solaire sur pied : larg x prof, incliné de rot.x
func _solaire(p: Vector3, larg: float, prof: float, rot: Vector3, pied := 0.9) -> void:
	var t := _tr(p + Vector3.UP * pied, rot)
	_xbox("fonce", Vector3(larg, 0.08, prof), t, 0.02)
	_xbox("solaire", Vector3(larg - 0.14, 0.03, prof - 0.14), t.translated_local(Vector3(0, 0.05, 0)), 0.005)
	_cyl("acier", t * Vector3(-larg * 0.4, -0.08, 0), t * Vector3(larg * 0.4, -0.08, 0), 0.05, 8)
	for s: float in [-1.0, 1.0]:
		var h := t * Vector3(s * larg * 0.3, -0.05, 0)
		_cyl("titane", Vector3(h.x, p.y, h.z), h, 0.06, 8)
		_box("fonce", Vector3(0.4, 0.1, 0.4), Vector3(h.x, p.y + 0.05, h.z))

# serre sous bulle : anneau, armature, plantes
func _serre(p: Vector3, r: float) -> void:
	_revol("clair", [Vector2(r + 0.45, 0), Vector2(r + 0.4, 0.7), Vector2(r + 0.12, 0.85), Vector2(r - 0.1, 0.85), Vector2(r - 0.1, 0.45), Vector2(0, 0.45)], 40, _tr(p))
	var c := p + Vector3.UP * 0.8
	var h := r * 0.86
	_revol("dome", _demi(r, h, 0.0, 12), 40, _tr(c))
	for i in 10:
		var a := i * TAU / 10
		var l := []
		for j in 9: l.append(c + Vector3(sin(a) * r * cos(j * PI / 16) * 1.004, h * sin(j * PI / 16) * 1.004, cos(a) * r * cos(j * PI / 16) * 1.004))
		_tube("titane", l, 0.045, 6)
	for y: float in [0.38, 0.75]:
		var q := r * cos(asin(y))
		_revol("titane", [Vector2(q, h * y - 0.05), Vector2(q + 0.05, h * y), Vector2(q, h * y + 0.05), Vector2(q - 0.05, h * y), Vector2(q, h * y - 0.05)], 40, _tr(c))
	_revol("titane", [Vector2(0.4, h - 0.02), Vector2(0.4, h + 0.12), Vector2(0, h + 0.12)], 16, _tr(c))
	var g := RandomNumberGenerator.new()
	g.seed = int(p.x * 13 + p.z * 7)
	for i in int(r * 9):
		var a := g.randf() * TAU
		var d := sqrt(g.randf()) * r * 0.78
		var s := g.randf_range(0.25, 0.55)
		_boule("plante", p + Vector3(sin(a) * d, 0.45 + s * 0.6, cos(a) * d), s, 8)
	_bille(Vector3(r, 0, 0), p + Vector3.UP * 0.4)

func _feu(p: Vector3, r := 0.11) -> void:        # balise rouge qui clignote
	_cyl("noir", p - Vector3.UP * 0.05, p + Vector3.UP * 0.05, r * 1.2, 10)
	var mi := MeshInstance3D.new()
	var s := SphereMesh.new()
	s.radius = r
	s.height = r * 2.4
	s.radial_segments = 12
	s.rings = 6
	mi.mesh = s
	var m := StandardMaterial3D.new()
	m.albedo_color = Color("ff2a18")
	m.emission_enabled = true
	m.emission = m.albedo_color
	mi.material_override = m
	mi.position = p + Vector3.UP * r * 1.1
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.visibility_range_end = 350.0
	add_child(mi)
	clignotants.append(m)

func _lumiere(p: Vector3, c: Color, portee: float, e := 1.5) -> void:
	var o := OmniLight3D.new()
	o.position = p
	o.light_color = c
	o.omni_range = portee
	o.light_energy = e
	o.distance_fade_enabled = true
	o.distance_fade_begin = 70.0
	o.distance_fade_length = 20.0
	add_child(o)

# ---------------- éclairage des façades. Blanc chaud : ni vert, ni bleu, ni rouge, qui sont les couleurs des robots. Jamais d ombres (trop cher)
const CHAUD := Color("ffcf96")

func _spot(p: Vector3, d: Vector3, long: float, angle: float, e: float, fin := 75.0) -> void:
	var l := SpotLight3D.new()
	l.position = p
	l.basis = Basis.looking_at(d, Vector3.UP if absf(d.y) < 0.99 else Vector3.RIGHT)
	l.light_color = CHAUD
	l.light_energy = e
	l.spot_range = long
	l.spot_angle = angle
	l.spot_angle_attenuation = 1.4
	l.distance_fade_enabled = true
	l.distance_fade_begin = fin
	l.distance_fade_length = 25.0
	add_child(l)

# applique : auvent fixé au mur (p = point du mur, n = vers l extérieur), sa lumière rase le mur jusqu au sol
func _applique(p: Vector3, n: Vector3, larg := 1.5, e := 11.0, encastre := 0.2) -> void:      # encastre : ce qui entre dans le mur
	n = Vector3(n.x, 0, n.z).normalized()
	var x := Vector3.UP.cross(n).normalized()
	var t := Transform3D(Basis(x, Vector3.UP, n), p)
	var au := t.translated_local(Vector3(0, 0.12, 0.55 - encastre / 2.0))
	_xbox("fonce", Vector3(larg, 0.16, 1.1 + encastre), au, 0.04)
	_solide(Vector3(larg, 0.16, 1.1 + encastre), au.origin, au.basis.get_euler())
	_xbox("hublot", Vector3(larg - 0.2, 0.05, 0.2), t.translated_local(Vector3(0, 0.02, 0.92)), 0.01)
	_spot(p + n * 0.95 - Vector3.UP * 0.05, (Vector3.DOWN - n * 0.3).normalized(), maxf(9.5, p.y * 1.7), 66.0, e)

# projecteur plat, encastré dans le sol ou le toit en p, tourné vers le haut
func _projecteur(p: Vector3, cible: Vector3, e := 22.0) -> void:
	_revol("fonce", [Vector2(0.62, -0.3), Vector2(0.62, 0.02), Vector2(0.5, 0.1), Vector2(0.36, 0.1), Vector2(0.34, 0.05), Vector2(0, 0.05)], 24, _tr(p))
	_revol("hublot", [Vector2(0.33, 0.06), Vector2(0, 0.06)], 24, _tr(p))
	var o := p + Vector3(0, 0.25, 0)
	_spot(o, (cible - o).normalized(), o.distance_to(cible) * 1.9, 27.0, e, 140.0)

# lueur d un dôme allumé, visible de loin
func _lueur(p: Vector3, portee_l: float, e := 9.0) -> void:
	_lumiere(p, Color("ffe2bd"), portee_l, e)
	var o := get_child(get_child_count() - 1) as OmniLight3D
	o.distance_fade_begin = 160.0
	o.distance_fade_length = 40.0

# grille d aération : cadre et lames ; n = normale du mur
func _aeration(p: Vector3, larg: float, h: float, n: Vector3) -> void:
	var avant := _petit
	_petit = true
	var x := Vector3.UP.cross(n).normalized()
	var t := Transform3D(Basis(x, n.cross(x), n), p)
	_xbox("noir", Vector3(larg, h, 0.06), t, 0.01)
	for s: float in [-1.0, 1.0]:
		_xbox("titane", Vector3(larg + 0.16, 0.1, 0.16), t.translated_local(Vector3(0, s * h / 2, 0.02)), 0.02)
		_xbox("titane", Vector3(0.1, h + 0.1, 0.16), t.translated_local(Vector3(s * larg / 2, 0, 0.02)), 0.02)
	var l := int(h / 0.16)
	for i in l: _xbox("fonce", Vector3(larg - 0.08, 0.03, 0.13), t.translated_local(Vector3(0, -h / 2 + (i + 0.5) * h / l, 0.05)) * Transform3D(Basis(Vector3.RIGHT, 0.6), Vector3.ZERO), 0.008)
	_petit = avant

# bloc aux coins coupés : niveaux [demi-largeur x, demi-largeur z, hauteur], du bas vers le haut ; c = centre au sol, cut = coin coupé
func _tronc(k: String, c: Vector3, niv: Array, cut := 0.5) -> void:
	var st := _surf(k)
	var an := []
	for v: Array in niv:
		var x: float = v[0]
		var z: float = v[1]
		var q := minf(cut, minf(x, z) * 0.6)
		var l := []
		for p: Vector2 in [Vector2(x - q, z), Vector2(x, z - q), Vector2(x, -z + q), Vector2(x - q, -z), Vector2(-x + q, -z), Vector2(-x, -z + q), Vector2(-x, z - q), Vector2(-x + q, z)]:
			l.append(c + Vector3(p.x, v[2], p.y))
		an.append(l)
	for j in an.size() - 1:
		for i in 8:
			var a: Vector3 = an[j][i]
			var b: Vector3 = an[j][(i + 1) % 8]
			var d: Vector3 = an[j + 1][(i + 1) % 8]
			var e: Vector3 = an[j + 1][i]
			var n := (b - a).cross(e - a).normalized()
			var m := (a + b) / 2 - c
			m.y = 0
			if absf(n.y) > 0.95: n = Vector3.UP * signf(n.y) if niv[j + 1][2] <= niv[j][2] + 0.01 else n
			elif n.dot(m) < 0: n = -n
			_flat(st, [a, b, d, e], n)
	_flat(st, an[-1], Vector3.UP)
	# arêtes cassées : fines baguettes le long des angles
	for j in range(1, an.size()):
		for i in 8:
			var a: Vector3 = an[j][i]
			var b: Vector3 = an[j][(i + 1) % 8]
			var h := ((a + b) / 2 - c)
			h.y = 0
			h = h.normalized()
			_flat(st, [a + h * 0.02 - Vector3.UP * 0.06, b + h * 0.02 - Vector3.UP * 0.06, b - h * 0.05 + Vector3.UP * 0.012, a - h * 0.05 + Vector3.UP * 0.012], (h + Vector3.UP).normalized(), 1.0)

func _solide_tronc(c: Vector3, niv: Array) -> void:
	var l := []
	for v: Array in niv:
		for sx: float in [-1.0, 1.0]:
			for sz: float in [-1.0, 1.0]: l.append(c + Vector3(sx * v[0], v[2], sz * v[1]))
	_convexe(l)

# plaque à quatre coins (dans l ordre), épaisseur ep de part et d autre, arêtes cassées
func _plaque(k: String, q: Array, ep: float, b := 0.03) -> void:
	var st := _surf(k)
	var n: Vector3 = ((q[1] - q[0]) as Vector3).cross(q[3] - q[0]).normalized()
	var c: Vector3 = (q[0] + q[1] + q[2] + q[3]) / 4.0
	for s: float in [-1.0, 1.0]:
		var o := n * s * ep / 2
		var p := q.map(func(v: Vector3) -> Vector3: return v + (c - v).normalized() * b * 1.4 + o)
		_flat(st, p, n * s)
		for i in 4:
			var i1 := (i + 1) % 4
			var w: Vector3 = ((q[i1] - q[i]) as Vector3).cross(n).normalized()
			if w.dot((q[i] + q[i1]) / 2.0 - c) < 0: w = -w
			var oo := n * s * (ep / 2 - minf(b, ep * 0.4))
			_flat(st, [p[i], p[i1], q[i1] + oo, q[i] + oo], (w + n * s).normalized(), 1.0)
			if s > 0: _flat(st, [q[i] + oo, q[i1] + oo, q[i1] - oo, q[i] - oo], w)

# poutre d un point à l autre, de hauteur ha puis hb, épaisse de l
func _poutre(k: String, a: Vector3, b: Vector3, ha: float, hb: float, l: float, br := 0.05) -> void:
	var z := (b - a).normalized()
	var x := Vector3.UP.cross(z).normalized() if absf(z.y) < 0.98 else Vector3.RIGHT
	var y := z.cross(x)
	var t := Transform3D(Basis(z, y, z.cross(y)), a)
	var d := a.distance_to(b)
	_ext(k, [Vector2(0, -ha / 2), Vector2(d, -hb / 2), Vector2(d, hb / 2), Vector2(0, ha / 2)], t, l, br)

func _cylindre(c: Vector3, r: float, h: float) -> void:      # collision d une cuve, c = centre du pied
	var cs := CollisionShape3D.new()
	var s := CylinderShape3D.new()
	s.radius = r
	s.height = h
	cs.shape = s
	cs.position = c + Vector3.UP * h / 2
	add_child(cs)

# traînée de minerai : bande bombée et irrégulière, de z = -long/2 à +long/2 dans le repère t
func _minerai(t: Transform3D, larg: float, long: float, h: float, graine := 1) -> void:
	var n := FastNoiseLite.new()
	n.seed = graine
	n.frequency = 1.1
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(0)
	var g := RandomNumberGenerator.new()
	g.seed = graine
	var nz := int(long / 0.1)
	var nx := 15
	var pt := func(i: int, j: int) -> Vector3:
		var u := 2.0 * i / nx - 1.0
		var z := long * (float(j) / nz - 0.5)
		var f := smoothstep(0.0, 0.5, long / 2 - absf(z))
		return Vector3(u * larg / 2, f * (1.0 - u * u) * (h * (0.85 + 0.4 * n.get_noise_2d(z * 0.35, 9.0)) + minf(h, 0.4) * 0.5 * n.get_noise_2d(u * larg * 2.0, z * 2.0)) + f * (1.0 - u * u * u * u) * 0.32 * minf(h, 0.4) * absf(n.get_noise_2d(u * larg * 3.6 + 40.0, z * 3.6)) * 2.0, z)
	for j in nz:
		for i in nx:
			st.set_color(Color(g.randf(), 0, 0))
			for q: Vector2i in [Vector2i(i, j), Vector2i(i + 1, j), Vector2i(i + 1, j + 1), Vector2i(i, j), Vector2i(i + 1, j + 1), Vector2i(i, j + 1)]: st.add_vertex(pt.call(q.x, q.y))
	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = ore_material()
	mi.transform = t
	mi.visibility_range_end = portee
	add_child(mi)

# tapis roulant de a (bas) à b (haut) : bande, longerons, rouleaux, minerai ; sol(x, z) : hauteur du sol pour les pieds
func _tapis(a: Vector3, b: Vector3, larg: float, raye := false, sol := Callable(), charge := true) -> void:
	var z := (b - a).normalized()
	var x := Vector3.UP.cross(z).normalized()
	var t := Transform3D(Basis(x, z.cross(x), z), (a + b) / 2)
	var l := a.distance_to(b)
	_xbox("noir", Vector3(larg, 0.14, l), t, 0.03)
	for s: float in [-1.0, 1.0]:
		_xbox("titane", Vector3(0.14, 0.5, l), t.translated_local(Vector3(s * (larg / 2 + 0.07), 0.02, 0)), 0.03)
		if raye: _xbox("danger", Vector3(0.05, 0.34, l - 0.2), t.translated_local(Vector3(s * (larg / 2 + 0.16), 0.05, 0)), 0.01)
		else: _xbox("jaune", Vector3(0.05, 0.08, l - 0.2), t.translated_local(Vector3(s * (larg / 2 + 0.15), 0.18, 0)), 0.01)
		_cyl("acier", t * Vector3(-larg / 2, 0, s * l / 2), t * Vector3(larg / 2, 0, s * l / 2), 0.14, 16)
	for i in int(l / 0.9):
		var p := t.translated_local(Vector3(0, -0.16, -l / 2 + 0.5 + i * 0.9))
		_cyl("acier", p * Vector3(-larg / 2, 0, 0), p * Vector3(larg / 2, 0, 0), 0.06, 8)
	if charge: _minerai(t.translated_local(Vector3(0, 0.06, 0)), larg - 0.12, l - 0.3, 0.34, int(l * 7 + a.x * 3))
	_solide(Vector3(larg + 0.3, 0.5, l), t.origin, t.basis.get_euler())
	if not sol.is_valid(): return
	var n := int(l / 4.5)
	for i in n:
		var p := a.lerp(b, (i + 0.7) / n)
		for s: float in [-1.0, 1.0]:
			var h := p + x * s * (larg / 2 + 0.05) - Vector3.UP * 0.2
			var y: float = sol.call(h.x + x.x * s * 0.35, h.z + x.z * s * 0.35)
			if h.y - y < 0.5: continue
			_cyl("titane", Vector3(h.x, y - 0.3, h.z) + x * s * 0.35, h, 0.1, 12)
			_box("fonce", Vector3(0.6, 0.3, 0.6), Vector3(h.x, y + 0.02, h.z) + x * s * 0.35, Vector3.ZERO, 0.05)
			_solide(Vector3(0.3, h.y - y, 0.3), Vector3(h.x, (h.y + y) / 2, h.z) + x * s * 0.2)

# panache de vapeur
func _vapeur(p: Vector3, ech := 1.0) -> void:
	var g := GPUParticles3D.new()
	g.amount = 14
	g.lifetime = 2.6
	g.preprocess = 2.6
	g.position = p
	g.visibility_aabb = AABB(Vector3(-2, 0, -2) * ech, Vector3(4, 7, 4) * ech)
	g.visibility_range_end = 140.0 * ech
	var m := ParticleProcessMaterial.new()
	m.direction = Vector3.UP
	m.spread = 7.0
	m.initial_velocity_min = 1.2 * ech
	m.initial_velocity_max = 2.0 * ech
	m.gravity = Vector3.ZERO
	m.angle_min = 0.0
	m.angle_max = 360.0
	m.scale_min = 0.8 * ech
	m.scale_max = 1.3 * ech
	var cv := Curve.new()
	cv.add_point(Vector2(0, 0.25))
	cv.add_point(Vector2(1, 1.0))
	var ct := CurveTexture.new()
	ct.curve = cv
	m.scale_curve = ct
	var gr := Gradient.new()
	gr.offsets = PackedFloat32Array([0.0, 0.12, 1.0])
	gr.colors = PackedColorArray([Color(1, 1, 1, 0), Color(0.9, 0.93, 0.95, 0.16), Color(0.8, 0.84, 0.88, 0)])
	var gt := GradientTexture1D.new()
	gt.gradient = gr
	m.color_ramp = gt
	g.process_material = m
	var q := QuadMesh.new()
	q.size = Vector2(1.5, 1.5)
	var sm := StandardMaterial3D.new()
	sm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	sm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	sm.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	sm.vertex_color_use_as_albedo = true
	var rd := GradientTexture2D.new()
	rd.fill = GradientTexture2D.FILL_RADIAL
	rd.fill_from = Vector2(0.5, 0.5)
	rd.fill_to = Vector2(0.5, 0.0)
	var g2 := Gradient.new()
	g2.colors = PackedColorArray([Color.WHITE, Color(1, 1, 1, 0)])
	rd.gradient = g2
	sm.albedo_texture = rd
	q.material = sm
	g.draw_pass_1 = q
	g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(g)

# dôme géodésique (c = centre de la sphère, rd son rayon, yd le bas du verre) : icosaèdre redécoupé, montants en acier, verre teinté
func _geodesique(c: Vector3, rd: float, yd: float, n := 4) -> void:
	var af := acos((yd - c.y) / rd)      # le verre va du sommet à la collerette
	var pr := []
	for i in 19: pr.append(Vector2(rd * sin(af * (1.0 - i / 18.0)), c.y + rd * cos(af * (1.0 - i / 18.0))))
	_revol("dome", pr, 72, _tr(Vector3(c.x, 0, c.z)))
	var g := (1.0 + sqrt(5.0)) / 2.0
	var s: Array[Vector3] = []
	for v: Vector3 in [Vector3(-1, g, 0), Vector3(1, g, 0), Vector3(-1, -g, 0), Vector3(1, -g, 0), Vector3(0, -1, g), Vector3(0, 1, g), Vector3(0, -1, -g), Vector3(0, 1, -g), Vector3(g, 0, -1), Vector3(g, 0, 1), Vector3(-g, 0, -1), Vector3(-g, 0, 1)]:
		s.append(Basis(Vector3(0, 0, 1), atan2(1.0, g)) * v.normalized())
	var fait := {}
	for f: Array in [[0, 11, 5], [0, 5, 1], [0, 1, 7], [0, 7, 10], [0, 10, 11], [1, 5, 9], [5, 11, 4], [11, 10, 2], [10, 7, 6], [7, 1, 8], [3, 9, 4], [3, 4, 2], [3, 2, 6], [3, 6, 8], [3, 8, 9], [4, 9, 5], [2, 4, 11], [6, 2, 10], [8, 6, 7], [9, 8, 1]]:
		var pt := func(i: int, j: int) -> Vector3: return ((s[f[0]] * (n - i - j) + s[f[1]] * i + s[f[2]] * j) / n).normalized()
		for i in n:
			for j in n - i:
				var q := [pt.call(i, j), pt.call(i + 1, j), pt.call(i, j + 1)]
				for k in 3: _montant(c, q[k], q[(k + 1) % 3], fait, rd, yd)
	for i in 16:      # collision du verre
		for j in 3:
			var an := af * (1.0 - (j + 0.5) / 3.4)
			var a := i * TAU / 16
			var r := Vector3(sin(an) * sin(a), cos(an), sin(an) * cos(a))
			var y := r
			var x := Vector3.UP.cross(y).normalized()
			var b := Basis(x, y, x.cross(y))
			_solide(Vector3(TAU / 16 * rd * sin(an) * 1.08 + 0.3, 0.3, af * rd / 3.4 * 1.05), c + r * (rd + 0.05), b.get_euler())

func _montant(c: Vector3, a: Vector3, b: Vector3, fait: Dictionary, rd: float, yd: float) -> void:
	var m := ((a + b) * 50.0).round()
	if fait.has(m): return
	fait[m] = true
	var ha := c.y + a.y * rd
	var hb := c.y + b.y * rd
	if ha < yd and hb < yd: return
	if ha < yd: a = b.lerp(a, (hb - yd) / (hb - ha)).normalized()
	elif hb < yd: b = a.lerp(b, (ha - yd) / (ha - hb)).normalized()
	var p := c + a * (rd + 0.02)
	var q := c + b * (rd + 0.02)
	var z := (q - p).normalized()
	var y := (a + b).normalized()
	_xbox("titane", Vector3(0.17, 0.2, p.distance_to(q)), Transform3D(Basis(y.cross(z), y, z), (p + q) / 2), 0.03)
	_boule("acier", p, 0.16, 8)

# ================= chemin autour d un bâtiment plein (robots) : prochain point à viser pour aller de p à but sans traverser e
static func _libre(a: Vector2, b: Vector2, e: Rect2) -> bool:
	if e.has_point(a) or e.has_point(b): return false
	var o := e.position
	var f := e.end
	return Geometry2D.segment_intersects_segment(a, b, o, f) == null and Geometry2D.segment_intersects_segment(a, b, Vector2(o.x, f.y), Vector2(f.x, o.y)) == null

static func _contourne(p: Vector2, but: Vector2, e: Rect2) -> Vector2:
	var g := e.grow(3.5)
	if e.has_point(p):      # dans un recoin : on s écarte d abord
		var s := [Vector2(g.position.x, p.y), Vector2(g.end.x, p.y), Vector2(p.x, g.position.y), Vector2(p.x, g.end.y)]
		s.sort_custom(func(u: Vector2, v: Vector2) -> bool: return u.distance_to(p) < v.distance_to(p))
		return s[0]
	if e.has_point(but) or _libre(p, but, e): return but
	var coins := [g.position, Vector2(g.end.x, g.position.y), g.end, Vector2(g.position.x, g.end.y)]
	var mieux := INF
	var w := but
	for i in 4:
		var k: Vector2 = coins[i]
		if not _libre(p, k, e) or p.distance_to(k) < 1.5: continue
		var l := INF
		if _libre(k, but, e): l = k.distance_to(but)
		else:
			for j: int in [(i + 1) % 4, (i + 3) % 4]:
				var k2: Vector2 = coins[j]
				if _libre(k2, but, e): l = minf(l, k.distance_to(k2) + k2.distance_to(but))
		l += p.distance_to(k)
		if l < mieux:
			mieux = l
			w = k
	return w
