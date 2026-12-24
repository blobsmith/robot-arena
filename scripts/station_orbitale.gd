class_name StationOrbitale
extends BaseLunaire
# Station orbitale « Robot Arena », en mètres : anneau de gravité autour du noyau, réacteur à fusion suspendu dessous, usine et
# réserve de pièces à l ouest, poste de commandement au sud, quai d amarrage de la navette, chantier naval, arc d entraînement
# à l est, silos de minerai, dôme laboratoire et pylône de transmission au nord. Origine = centre de l anneau, +X est, +Z sud.
# leger : la même silhouette en quelques milliers de triangles, pour le ciel de la Lune.
# batir() peut tourner dans un fil à part, avant d ajouter la station à la scène.

const QUAI := Vector3(-78, -20, 186)      # où se pose la navette
const ANNEAU := 95.0
const ARC := 212.0
const COEUR := Vector3(0, -95, 0)

var leger := false
var pinces: Array[Node3D] = []            # bras du quai : fermés = 0, ouverts = 1
var feux_quai: Array[StandardMaterial3D] = []
var suiveurs: Array[SpotLight3D] = []     # projecteurs braqués sur la navette pendant toute l approche
var _tourne: Node3D
var _plasma: StandardMaterial3D
var _soudures: Array[OmniLight3D] = []
var _navettes: Array[Node3D] = []
var _g := RandomNumberGenerator.new()
static var _mm := {}

# ------------------------------------------------------------ matières
func _pan(c: String, t: Vector2, metal: float, rug: float, genre := 0, c2 := "0b0b0c") -> Material:
	var m: ShaderMaterial = _panneau(c, t, metal, rug, 0.0, genre, c2, 0.45, 0.0).duplicate()
	m.set_shader_parameter("echelle", 3.2)
	return m

# tôles : t = plus grande pièce en mètres, hublots = part des tôles percées de petites fenêtres allumées
func _tole(c: String, t: Vector2, metal: float, rug: float, hublots := 0.0, contraste := 1.0) -> ShaderMaterial:
	var m := _nuance("coque", ["bruit", "grain", "metal_n"])
	m.set_shader_parameter("teinte", Color(c))
	m.set_shader_parameter("taille", t)
	m.set_shader_parameter("metal", metal)
	m.set_shader_parameter("rugosite", rug)
	m.set_shader_parameter("hublots", hublots)
	m.set_shader_parameter("contraste", contraste)
	return m

func _nuance(sh: String, img := ["bruit"]) -> ShaderMaterial:
	BuildingSkin._make_noise()
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/station_%s.gdshader" % sh)
	for i: String in img: m.set_shader_parameter(i, BuildingSkin._noise if i == "bruit" else load("res://assets/matieres/%s.png" % i))
	return m

func _piece(salle: Vector3, force: float, monte: float, eteint := 0.16, chaud := 0.55, decal := Vector2.ZERO) -> ShaderMaterial:      # vitre avec des pièces derrière
	var m := _nuance("vitre")
	m.set_shader_parameter("salle", salle)
	m.set_shader_parameter("force", force)
	m.set_shader_parameter("monte", monte)
	m.set_shader_parameter("eteint", eteint)
	m.set_shader_parameter("chaud", chaud)
	m.set_shader_parameter("decal", decal)
	return m

func _uni(c: String, metal := 0.4, rug := 0.5) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(c)
	m.metallic = metal
	m.roughness = rug
	return m

func _mat(k: String) -> Material:
	var cle := k + ("~" if leger else "")
	if not _mm.has(cle): _mm[cle] = _fait_mat(k)
	return _mm[cle]

func _fait_mat(k: String) -> Material:
	if leger:
		match k:
			"coque", "clair", "titane", "acier": return _tole("9a9da0", Vector2(24.0, 15.0), 0.25, 0.6, 0.35)
			"fonce", "noir", "nervure", "int": return _tole("50545a", Vector2(18.0, 12.0), 0.3, 0.6, 0.15)
			"rouge_p", "danger", "caisse", "jaune": return _uni("a8583a", 0.1, 0.6)
			"solaire": return _uni("1b3a78", 0.4, 0.3)
			"fenetre", "verre", "dome": return _piece(Vector3(7.0, 3.6, 7.5), 2.2, 7.0)
	match k:
		"coque": return _tole("8b8f94", Vector2(16.0, 10.0), 0.55, 0.42, 0.24)
		"clair": return _tole("a9acae", Vector2(9.0, 6.0), 0.55, 0.38, 0.0, 0.7)
		"titane": return _tole("5d6268", Vector2(8.0, 5.0), 0.75, 0.38, 0.05)
		"fonce": return _tole("30343a", Vector2(7.0, 5.0), 0.65, 0.42, 0.06)
		"nervure": return _tole("70757b", Vector2(12.0, 3.0), 0.65, 0.40, 0.18)
		"rouge_p": return _tole("8a2f1e", Vector2(7.0, 5.0), 0.35, 0.45, 0.0, 0.6)
		"danger": return _pan("d99a1e", Vector2(0.9, 1), 0.1, 0.55, 1, "17181a")
		"solaire": return _pan("16305e", Vector2(0.9, 0.9), 0.35, 0.16, 2)
		"caisse": return _pan("a5672c", Vector2(1.1, 0.8), 0.2, 0.6)
		"int":
			var m := _nuance("salle")
			m.set_shader_parameter("force", 2.1)
			return m
		"verre": return _nuance("verre")
		"dome":
			var m := _nuance("verre")
			m.set_shader_parameter("teinte", Color("3c5f7a"))
			m.set_shader_parameter("opaque", 0.12)
			m.set_shader_parameter("maille", Vector2(400, 400))      # le dôme a déjà ses arceaux
			return m
		"plafonnier": return _lampe("st_plaf", Color("dff4ff"), 5.0)
		"chaud": return _lampe("st_chaud", CHAUD, 5.0)
		"plasma": return _lampe("st_plasma", Color("7f98ff"), 3.4)
		"violet": return _lampe("st_violet", Color("c58cff"), 4.0)
		"fenetre": return _piece(Vector3(7.0, H_VITRE, 7.5), 1.7, 2.33)
		"baie": return _piece(Vector3(4.2, 2.6, 4.0), 1.8, 4.2, 0.12, 0.8, Vector2(2.1, 1.3))      # petites fenêtres des couloirs, centrées
		"halo":
			var m := StandardMaterial3D.new()
			m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
			m.albedo_color = Color(0.25, 0.32, 1.0, 0.35)
			return m
	return super._mat(k)

const H_VITRE := 3.6      # hauteur d une pièce derrière les vitres du poste de commandement

# toutes les faces reçoivent des coordonnées de texture en mètres, posées à plat sur la face (mètres le long de la ligne pour _bande)
var _uv := []                 # donnés d avance par _bande, dans l ordre des points
var _boite = null             # repère de la boîte en cours : ses textures partent de son centre
var _uv_y := Vector2(0, 1)    # hauteur de départ et étirement (vitres : une pièce par étage)

func _tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, na: Vector3, nb: Vector3, nc: Vector3, edge := 0.0) -> void:
	var l := [[a, na], [b, nb], [c, nc]]
	if _uv.size() == 3:
		for i in 3: l[i].append(_uv[i])
	else:
		var n := (na + nc).normalized()
		var o := Vector3.ZERO
		var h := Vector3.UP
		if _boite != null:
			o = (_boite as Transform3D).origin
			h = (_boite as Transform3D).basis.y.normalized()
		var x := h.cross(n)
		x = x.normalized() if x.length() > 0.35 else ((_boite as Transform3D).basis.x.normalized() if _boite != null else Vector3.RIGHT)
		var y := n.cross(x).normalized()
		for e: Array in l: e.append(Vector2((e[0] - o).dot(x), ((e[0] - o).dot(y) - _uv_y.x) * _uv_y.y))
	if (c - a).cross(b - a).dot(na + nb + nc) < 0: l = [l[0], l[2], l[1]]
	for e: Array in l:
		st.set_color(Color(edge, 0, 0))
		st.set_normal(e[1])
		st.set_uv(e[2])
		st.add_vertex(e[0])

func _xbox(k: String, s: Vector3, t: Transform3D, bevel: float) -> void:
	# les petites boîtes montrent chacune un autre morceau de tôle ; les vitres restent centrées
	_boite = t if k == "baie" else t.translated_local(Vector3(fmod(t.origin.x, 17.0), fmod(t.origin.y, 13.0), fmod(t.origin.z, 19.0)))
	super(k, s, t, bevel)
	_boite = null

# les lampes portent loin : la caméra passe à des centaines de mètres
func _lumiere(p: Vector3, c: Color, portee_l: float, e := 1.5) -> void:
	var o := OmniLight3D.new()
	o.position = p
	o.light_color = c
	o.omni_range = portee_l
	o.light_energy = e
	add_child(o)

func _projo(p: Vector3, vers: Vector3, long: float, angle: float, e: float, c := CHAUD) -> SpotLight3D:      # projecteur qui rase la coque
	var l := SpotLight3D.new()
	l.position = p
	var d := vers - p
	l.basis = Basis.looking_at(d, Vector3.UP if absf(d.normalized().y) < 0.95 else Vector3.RIGHT)
	l.light_color = c
	l.light_energy = e
	l.spot_range = long
	l.spot_angle = angle
	l.spot_attenuation = 0.8
	add_child(l)
	return l

# rend solide tout ce qui se trouve à moins de r mètres de c (à plat) : on peut grimper sur la tour, les mâts, les couloirs
func solidifie(c: Vector3, r: float) -> void:
	var f := PackedVector3Array()
	for mi: MeshInstance3D in find_children("*", "MeshInstance3D", true, false):
		if mi.mesh == null: continue
		var g := mi.transform
		var n := mi.get_parent() as Node3D
		while n and n != self:
			g = n.transform * g
			n = n.get_parent() as Node3D
		var v := g * mi.mesh.get_faces()
		for i in range(0, v.size(), 3):
			var p := v[i]
			if absf(p.x - c.x) < r and absf(p.z - c.z) < r:
				f.append(p)
				f.append(v[i + 1])
				f.append(v[i + 2])
	var s := ConcavePolygonShape3D.new()
	s.backface_collision = true
	s.set_faces(f)
	var cs := CollisionShape3D.new()
	cs.shape = s
	add_child(cs)
	collision_layer = 1

func _dur(_cle: String) -> void: pass      # décor de cinématique : aucune collision
func _solide(_s: Vector3, _p: Vector3, _r := Vector3.ZERO) -> void: pass

# ------------------------------------------------------------ volumes le long d une ligne (droite ou courbe)
# ligne : u -> repère de la coupe (X vers l extérieur, Y haut, Z le long)
static func _cercle(r: float, y: float) -> Callable:
	return func(a: float) -> Transform3D:
		var d := Vector3(sin(a), 0, cos(a))
		return Transform3D(Basis(d, Vector3.UP, d.cross(Vector3.UP)), d * r + Vector3.UP * y)

static func _droite(a: Vector3, b: Vector3) -> Callable:      # u = distance depuis a
	var z := (b - a).normalized()
	var x := Vector3.UP.cross(z).normalized() if absf(z.y) < 0.95 else Vector3.RIGHT
	var t := Basis(x, z.cross(x), z)
	return func(u: float) -> Transform3D: return Transform3D(t, a + z * u)

static func _octo(hw: float, hh: float, c := 0.58, b := 0.2) -> Array:      # coupe à huit pans, dans le sens inverse des aiguilles
	return [Vector2(-hw * c, -hh), Vector2(hw * c, -hh), Vector2(hw, -hh * b), Vector2(hw, hh * b), Vector2(hw * c, hh), Vector2(-hw * c, hh), Vector2(-hw, hh * b), Vector2(-hw, -hh * b)]

func _bande(k: String, pr: Array, l: Callable, u0: float, u1: float, seg: int) -> void:
	var st := _surf(k)
	var z0 := 0.0
	for i in seg:
		var a: Transform3D = l.call(lerpf(u0, u1, float(i) / seg))
		var b: Transform3D = l.call(lerpf(u0, u1, float(i + 1) / seg))
		if i == 0: z0 = u0 * a.origin.distance_to(b.origin) / maxf(absf(u1 - u0) / seg, 0.0001)
		var z1 := z0 + a.origin.distance_to(b.origin)
		var v := 0.0
		for j in pr.size() - 1:
			var p: Vector2 = pr[j]
			var q: Vector2 = pr[j + 1]
			var d := (q - p).normalized()
			var n := Vector3(d.y, -d.x, 0)
			var na := a.basis * n
			var nb := b.basis * n
			var p0 := a * Vector3(p.x, p.y, 0)
			var q0 := a * Vector3(q.x, q.y, 0)
			var p1 := b * Vector3(p.x, p.y, 0)
			var q1 := b * Vector3(q.x, q.y, 0)
			var w := v + p.distance_to(q)
			_uv = [Vector2(z0, v), Vector2(z0, w), Vector2(z1, w)]
			_tri(st, p0, q0, q1, na, na, nb)
			_uv = [Vector2(z0, v), Vector2(z1, w), Vector2(z1, v)]
			_tri(st, p0, q1, p1, na, nb, nb)
			v = w
		z0 = z1
	_uv = []

func _nerf(k: String, pr: Array, l: Callable, u0: float, u1: float, seg := 1) -> void:      # anneau plein, fermé aux deux bouts
	_bande(k, pr + [pr[0]], l, u0, u1, seg)
	for s: float in [-1.0, 1.0]:
		var t: Transform3D = l.call(u0 if s < 0 else u1)
		_flat(_surf(k), pr.map(func(p: Vector2) -> Vector3: return t * Vector3(p.x, p.y, 0)), t.basis.z * s * (1.0 if u1 > u0 else -1.0))

func _sur(k: String, s: Vector3, l: Callable, u: float, x: float, y: float, rot := 0.0, b := 0.12) -> void:      # boîte posée sur la coupe
	_xbox(k, s, (l.call(u) as Transform3D) * _tr(Vector3(x, y, 0), Vector3(0, 0, rot)), b)

# module habité : coque à huit pans, cadres épais, grandes baies sur les pans choisis, étages visibles dedans
# m = longueur en mètres pour une unité de u ; vitres : côtés vitrés (1 = +X, -1 = -X) ; contenu : appelé pour chaque travée
func _module(l: Callable, u0: float, u1: float, hw: float, hh: float, n: int, m: float, vitres: Array, contenu := Callable(), seg := 4) -> void:
	var o := _octo(hw, hh)
	if leger:
		_nerf("coque", o, l, u0, u1, n * 2)
		for i in n + 1: _nerf("titane", _octo(hw * 1.05, hh * 1.05), l, lerpf(u0, u1, float(i) / n) - 1.6 / m, lerpf(u0, u1, float(i) / n) + 1.6 / m)
		for s: float in vitres: _bande("verre", [Vector2(o[3].x * 1.01, o[3].y), o[4] * 1.01] if s > 0 else [o[5] * 1.01, Vector2(o[6].x * 1.01, o[6].y)], l, u0, u1, n * 2)
		return
	var sg := n * seg
	_bande("coque", [o[0], o[1]], l, u0, u1, sg)
	_bande("coque", [o[4], o[5]], l, u0, u1, sg)
	var e := _octo(hw - 1.2, hh - 1.2)
	e.reverse()
	_bande("int", e.slice(3, 5), l, u0, u1, sg)      # plafond
	_bande("int", e.slice(6, 8) + [e[0]], l, u0, u1, sg)
	for s: float in [1.0, -1.0]:
		var bas := [o[1], o[2]] if s > 0 else [o[7], o[0]]
		var haut := [o[3], o[4]] if s > 0 else [o[5], o[6]]
		_bande("coque", [o[2], o[3]] if s > 0 else [o[6], o[7]], l, u0, u1, sg)      # ceinture
		for p: Array in [bas, haut]:
			_bande("verre" if s in vitres else "coque", p, l, u0, u1, sg)
			if not s in vitres: _bande("int", [p[1] * 0.95, p[0] * 0.95], l, u0, u1, sg)
	_nerf("titane", [Vector2(-hw + 1.4, -0.7), Vector2(hw - 1.4, -0.7), Vector2(hw - 1.4, 0.7), Vector2(-hw + 1.4, 0.7)], l, u0, u1, sg)      # plancher de l étage
	for y: float in [hh - 2.2, -1.3]:
		for x: float in [-0.25, 0.25]: _nerf("plafonnier", [Vector2(x * hw - 0.5, y), Vector2(x * hw + 0.5, y), Vector2(x * hw + 0.5, y + 0.4), Vector2(x * hw - 0.5, y + 0.4)], l, u0, u1, sg)
	var pas := (u1 - u0) / n
	for i in n + 1:      # cadres
		var u := u0 + pas * i
		_nerf("clair", _octo(hw * 1.06, hh * 1.07), l, u - 1.7 / m, u + 1.7 / m)
		_nerf("fonce", _octo(hw * 1.085, hh * 1.09), l, u - 0.45 / m, u + 0.45 / m)
		for s: float in [1.0, -1.0]: _sur("fonce", Vector3(1.6, hh * 0.5, 4.6), l, u, s * hw * 1.06, 0, 0, 0.3)
	for i in n:
		var u := u0 + pas * (i + 0.5)
		for s: float in vitres:      # montants et cadres des baies
			for p: Array in ([[o[1], o[2]], [o[3], o[4]]] if s > 0 else [[o[7], o[0]], [o[5], o[6]]]):
				var c: Vector2 = (p[0] + p[1]) / 2
				var an := (p[1] - p[0] as Vector2).angle() - PI / 2
				var lg := (p[0] as Vector2).distance_to(p[1])
				for du: float in [-0.5, 0.0, 0.5]:
					_sur("clair" if du != 0.0 else "titane", Vector3(1.0, lg, 1.3 if du == 0.0 else 5.0), l, u + du * pas * (1.0 if du == 0.0 else 0.93), c.x, c.y, an, 0.25)
				for v: Vector2 in p: _nerf("clair", _carre(v * 1.004, 0.9), l, u - pas / 2, u + pas / 2, seg)
		for s: float in [1.0, -1.0]:      # ceinture : trappes, feux, tuyaux
			for j in 4: _sur(["titane", "fonce", "coque", "rouge_p"][_g.randi() % 4], Vector3(0.7, hh * 0.26, pas * m * 0.13), l, u + (j - 1.5) * pas * 0.22, s * hw * 1.005, 0, 0, 0.15)
			_sur("chaud", Vector3(0.5, 0.5, 3.0), l, u, s * (hw + 0.55), hh * 0.17, 0, 0.05)
		# toit et ventre : rails, caissons, tuyaux
		for f: float in [1.0, -1.0]:
			for j in 9:
				var h := _g.randf_range(0.6, 2.6)
				_sur(["titane", "fonce", "clair", "nervure", "coque"][_g.randi() % 5], Vector3(_g.randf_range(1.5, hw * 0.34), h, _g.randf_range(2.0, pas * m * 0.3)), l, u + _g.randf_range(-0.36, 0.36) * pas, _g.randf_range(-0.48, 0.48) * hw, f * (hh + h * 0.4), 0, 0.2)
			_sur("rouge_p", Vector3(hw * 0.22, 0.4, 5.0), l, u + 0.3 * pas, hw * 0.36, f * (hh + 0.1), 0, 0.05)
		if contenu.is_valid(): contenu.call(l, u, pas * m, hw, hh)
	for x: float in [-0.52, -0.40, 0.44]: _nerf("fonce", _carre(Vector2(x * hw, hh + 0.5), 0.9), l, u0, u1, sg)

static func _carre(c: Vector2, d: float) -> Array:
	var h := d / 2
	return [c + Vector2(-h, -h), c + Vector2(h, -h), c + Vector2(h, h), c + Vector2(-h, h)]

func _bout(l: Callable, u: float, sens: float, hw: float, hh: float, m: float) -> void:      # fermeture d un module : cadre, moyeu, volets
	for q: Array in [[1.06, 0.0, 4.0, "clair"], [0.92, 4.0, 7.0, "titane"], [0.62, 7.0, 9.0, "coque"], [0.34, 9.0, 13.0, "fonce"], [0.24, 13.0, 15.0, "titane"]]:
		_nerf(q[3], _octo(hw * q[0], hh * q[0]), l, u + sens * q[1] / m, u + sens * q[2] / m)
	if leger: return
	for i in 8:
		var a := i * TAU / 8 + 0.39
		_sur("fonce", Vector3(hw * 0.12, hh * 0.42, 1.2), l, u + sens * 7.2 / m, cos(a) * hw * 0.74, sin(a) * hh * 0.74, a + PI / 2, 0.3)
		_sur("chaud", Vector3(1.2, 1.2, 0.5), l, u + sens * 9.1 / m, cos(a) * hw * 0.5, sin(a) * hh * 0.5, a, 0.1)
		for j in 5:      # coffrets, échangeurs et trappes sur la couronne
			var b := a + _g.randf_range(-0.34, 0.34)
			var r := _g.randf_range(0.5, 0.84)
			_sur(["titane", "fonce", "clair", "nervure", "rouge_p"][_g.randi() % 5], Vector3(_g.randf_range(2.0, hw * 0.13), _g.randf_range(2.0, hh * 0.16), _g.randf_range(1.0, 3.2)), l, u + sens * (7.0 if r > 0.62 else 9.0) / m, cos(b) * hw * r, sin(b) * hh * r, b, 0.2)
	for s: float in [-1.0, 1.0]:
		var pts := []
		for j in 13: pts.append((l.call(u + sens * 8.4 / m) as Transform3D) * Vector3(cos(s * (0.5 + j * 0.17)) * hw * 0.68, sin(s * (0.5 + j * 0.17)) * hh * 0.68, 0))
		_tube("fonce", pts, hw * 0.018, 8)

# couloir pressurisé à soufflets
func _couloir(a: Vector3, b: Vector3, r: float, k := "coque") -> void:
	var l := _droite(a, b)
	var d := a.distance_to(b)
	_nerf(k, _octo(r, r, 0.5, 0.42), l, 0, d)
	if leger: return
	var n := maxi(2, int(d / 7.0))
	for i in n + 1: _nerf("titane" if i % 2 else "clair", _octo(r * 1.13, r * 1.13, 0.5, 0.42), l, d * i / n - 0.8, d * i / n + 0.8)
	for i in n:
		var u := d * (i + 0.5) / n
		for s: float in [-1.0, 1.0]:
			_sur("baie", Vector3(0.3, 1.7, d / n * 0.56), l, u, s * r * 1.0, r * 0.1, 0, 0.05)
			_sur("fonce", Vector3(0.9, r * 0.35, d / n * 0.5), l, u, s * r * 0.98, -r * 0.5, 0, 0.1)
	for s: float in [-1.0, 1.0]: _cyl("fonce", (l.call(0.0) as Transform3D) * Vector3(s * r * 0.4, r * 1.15, 0), (l.call(d) as Transform3D) * Vector3(s * r * 0.4, r * 1.15, 0), r * 0.09, 8)

# poutre en treillis carrée
func _treille(a: Vector3, b: Vector3, w: float, k := "titane", ep := 0.55) -> void:
	var l := _droite(a, b)
	var d := a.distance_to(b)
	if leger:
		_nerf(k, _carre(Vector2.ZERO, w * 0.6), l, 0, d)
		return
	var n := maxi(1, roundi(d / w))
	var c := _carre(Vector2.ZERO, w)
	for i in 4:
		var p: Vector2 = c[i]
		var q: Vector2 = c[(i + 1) % 4]
		_cyl(k, (l.call(0.0) as Transform3D) * Vector3(p.x, p.y, 0), (l.call(d) as Transform3D) * Vector3(p.x, p.y, 0), ep, 8)
		for j in n:
			var t0: Transform3D = l.call(d * j / n)
			var t1: Transform3D = l.call(d * (j + 1) / n)
			_cyl(k, t0 * Vector3(p.x, p.y, 0), t0 * Vector3(q.x, q.y, 0), ep * 0.6, 6)
			if (i + j) % 2: _cyl(k, t0 * Vector3(p.x, p.y, 0), t1 * Vector3(q.x, q.y, 0), ep * 0.55, 6)
			else: _cyl(k, t0 * Vector3(q.x, q.y, 0), t1 * Vector3(p.x, p.y, 0), ep * 0.55, 6)

func _aile_solaire(p: Vector3, d: Vector3, larg: float, n: int) -> void:      # panneaux enfilés sur un mât
	var l := _droite(p, p + d)
	_cyl("titane", p, p + d.normalized() * (n * 13.0 + 6.0), 0.7, 8)
	for i in n:
		for s: float in [-1.0, 1.0]:
			_sur("solaire", Vector3(larg, 0.35, 11.5), l, 11.0 + i * 13.0, s * (larg / 2 + 1.4), 0.2, 0, 0.05)
			if not leger: _sur("fonce", Vector3(larg + 0.5, 0.3, 12.0), l, 11.0 + i * 13.0, s * (larg / 2 + 1.4), -0.1, 0, 0.05)

func _feux(l: Array, r := 0.9) -> void:
	if leger: return
	for p: Vector3 in l: _feu(p, r)

# ------------------------------------------------------------ construction
func batir() -> void:
	portee = 6000.0
	variante = "leger" if leger else "plein"
	_g.seed = 11
	_anneau()
	_noyau()
	_reacteur()
	_eclairage()
	_usine()
	_commandement()
	_quai()
	_chantier()
	_arc()
	_nord()
	_finish()
	for x in get_children():
		if x is GeometryInstance3D:
			(x as GeometryInstance3D).visibility_range_end = 0.0
			if leger: (x as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if not leger:
		_bras_quai()
		_trafic()

# projecteurs et lampes intérieures : hors du Soleil, c est la station elle même qui s éclaire
func _eclairage() -> void:
	if leger: return
	var froid := Color("cfe2ff")
	for i in 12:      # chaque travée de l anneau, derrière sa baie
		var a := (i + 0.5) * TAU / 12
		_lumiere(Vector3(sin(a) * 98.0, 9.0, cos(a) * 98.0), CHAUD if i % 3 else froid, 26.0, 5.0)
	for i in 6:       # toit de l anneau, rasé depuis le moyeu
		var a := (i + 0.25) * TAU / 6
		var d := Vector3(sin(a), 0, cos(a))
		_projo(d * 44.0 + Vector3.UP * 13.0, d * 100.0 + Vector3.UP * 13.0, 95.0, 44.0, 26.0, froid)
	# usine : grande face ronde, toit et flanc tourné vers le quai
	_projo(Vector3(-222, -52, 196), Vector3(-222, 0, 163), 100.0, 54.0, 34.0)
	_projo(Vector3(-190, 62, 190), Vector3(-222, 20, 160), 100.0, 46.0, 16.0, froid)
	for z: float in [-70.0, 10.0, 90.0]: _projo(Vector3(-214, 66, z), Vector3(-206, 40, z + 44.0), 100.0, 54.0, 18.0, froid)
	for z: float in [60.0, 120.0]: _projo(Vector3(-150, -12, z), Vector3(-176, 14, z + 10.0), 80.0, 52.0, 9.0)
	# poste de commandement : terrasses éclairées d en haut, ventre par le chantier
	for s: float in [-1.0, 1.0]:
		_projo(Vector3(4 + s * 16.0, 24, 192), Vector3(4 + s * 40.0, -10, 200), 80.0, 52.0, 16.0)
		_projo(Vector3(4 + s * 40.0, -38, 214), Vector3(4 + s * 20.0, -14, 196), 60.0, 48.0, 8.0, froid)
	_projo(Vector3(4, 26, 206), Vector3(4, -10, 236), 70.0, 52.0, 9.0)
	# la navette en approche : un projecteur chaud depuis le bout de l usine, un froid depuis le poste de commandement
	suiveurs.append(_projo(Vector3(-214, 52, 262), QUAI + Vector3(-34, 111, 92), 340.0, 26.0, 34.0))
	suiveurs.append(_projo(Vector3(-30, 14, 222), QUAI + Vector3(-34, 111, 92), 340.0, 26.0, 26.0, froid))
	# tour du quai, dôme et parabole
	_projo(QUAI + Vector3(14, 2, -30), QUAI + Vector3(0, 74, -52), 120.0, 24.0, 22.0)
	_projo(Vector3(-60, 0, -118), Vector3(-100, 8, -150), 90.0, 45.0, 12.0, froid)
	_projo(Vector3(30, 16, -140), Vector3(46, 34, -152), 60.0, 50.0, 10.0)

func _anneau() -> void:
	var l := _cercle(ANNEAU, 0.0)
	_module(l, 0.0, TAU, 20.0, 15.0, 12, ANNEAU, [1.0], _bureau, 5)
	var li := _cercle(42.0, 3.0)
	_nerf("coque", _octo(6.0, 4.6), li, 0.0, TAU, 24 if leger else 72)
	if not leger:
		for i in 24:
			_nerf("titane", _octo(6.6, 5.2), li, i * TAU / 24 - 0.018, i * TAU / 24 + 0.018)
			_sur("plafonnier", Vector3(0.4, 0.8, 6.0), li, (i + 0.5) * TAU / 24, 6.05, 0.6, 0, 0.05)
	for i in 8:
		var d := Vector3(sin(i * TAU / 8), 0, cos(i * TAU / 8))
		_couloir(d * 46.0 + Vector3.UP * 3.0, d * 78.0 + Vector3.UP * 1.0, 4.4 if i % 2 == 0 else 3.0)
		if i % 2 == 0 and not leger: _treille(d * 47.0 + Vector3.DOWN * 5.0, d * 78.0 + Vector3.DOWN * 7.0, 3.0, "fonce", 0.3)
	_feux([Vector3(0, 18.5, ANNEAU), Vector3(ANNEAU, 18.5, 0), Vector3(-ANNEAU, 18.5, 0), Vector3(0, 18.5, -ANNEAU)])

func _bureau(l: Callable, u: float, lg: float, hw: float, hh: float) -> void:      # ce qu on devine derrière les vitres : pupitres, machines, cloisons
	for e: float in [0.7, -hh + 1.2]:
		for j in 6:
			var h := _g.randf_range(1.6, 4.6)
			_sur(["fonce", "titane", "clair", "caisse"][_g.randi() % 4], Vector3(_g.randf_range(2, 5), h, _g.randf_range(2, 5)), l, u + (j - 2.5) * lg * 0.15 / (ARC if hw > 25 else ANNEAU), _g.randf_range(-0.1, 0.5) * hw, e + h / 2, 0, 0.2)
			if j % 2: _sur("cyan", Vector3(0.2, 1.4, 2.4), l, u + (j - 2.5) * lg * 0.15 / (ARC if hw > 25 else ANNEAU), _g.randf_range(-0.2, 0.3) * hw, e + h + 1.0, 0, 0.03)
	_sur("int", Vector3(hw * 1.2, hh * 0.86, 0.6), l, u, -hw * 0.2, hh * 0.5, 0, 0.05)

func _noyau() -> void:      # noyau de gravité, au centre : dôme de verre, anneaux, colonne de plasma
	_revol("fonce", [Vector2(20, -18), Vector2(34, -8), Vector2(37, 0), Vector2(35, 7), Vector2(26, 9), Vector2(24, 12), Vector2(0, 12)], 16 if leger else 48)
	_revol("dome", _demi(23, 24, 12, 5 if leger else 12), 16 if leger else 48)
	_revol("plasma", [Vector2(5, 12), Vector2(3.2, 20), Vector2(3.2, 34), Vector2(0, 36)], 12 if leger else 24)
	if leger: return
	for i in 10:
		var a := i * TAU / 10
		var pts := []
		for j in 11: pts.append(Vector3(sin(a) * 23.3 * cos(j * PI / 21), 12 + 24.3 * sin(j * PI / 21), cos(a) * 23.3 * cos(j * PI / 21)))
		_tube("clair", pts, 0.8, 8)
		_box("titane", Vector3(4, 6, 5), Vector3(sin(a), 0, cos(a)) * 30.0 + Vector3.UP * 10.0, Vector3(0, a, 0), 0.4)
	_revol("clair", [Vector2(7, 35), Vector2(8, 38), Vector2(6.5, 41), Vector2(0, 41)], 32)
	_antenne_g(Vector3(0, 41, 0), 16.0)
	for y: float in [15.0, 19.0]: _revol("plasma", [Vector2(12.6, y), Vector2(13.2, y + 0.4), Vector2(12.6, y + 0.8), Vector2(12.0, y + 0.4), Vector2(12.6, y)], 48)
	_lumiere(Vector3(0, 30, 0), Color("8c9cff"), 90.0, 14.0)

func _reacteur() -> void:
	var c := COEUR
	var s := 12 if leger else 40
	_revol("plasma", [Vector2(9, -52), Vector2(9, -16)], s)
	_revol("dome", [Vector2(15, -52), Vector2(15, -18)], s)
	for y: float in [-20.0, -34.0, -48.0]: _revol("fonce", [Vector2(14, y - 3), Vector2(18, y - 2), Vector2(18, y + 2), Vector2(14, y + 3)], s)
	var b := []
	for i in 13: b.append(Vector2(maxf(0.0, 35.0 * sin(PI * i / 12.0)), -35.0 * cos(PI * i / 12.0)))
	_revol("plasma", b, s, _tr(c))
	var v := []
	for i in 17: v.append(Vector2(maxf(0.0, 44.0 * sin(PI * i / 16.0)), -44.0 * cos(PI * i / 16.0)))
	if not leger: _revol("halo", v, s, _tr(c))
	# cage : coques aux deux pôles, douze membrures, deux ceintures
	_revol("coque", [Vector2(12, -68), Vector2(19, -60), Vector2(20, -50), Vector2(30, -40), Vector2(29, -36)], s, _tr(c))
	_revol("coque", [Vector2(29, 36), Vector2(30, 40), Vector2(20, 47), Vector2(18, 58), Vector2(15, 60)], s, _tr(c))
	for i in (6 if leger else 12):
		var a := i * TAU / (6 if leger else 12)
		var l := func(u: float) -> Transform3D:      # méridien : X vers l extérieur
			var d := Vector3(sin(a) * cos(u), sin(u), cos(a) * cos(u))
			var tg := Vector3(-sin(a) * sin(u), cos(u), -cos(a) * sin(u))
			return Transform3D(Basis(d, tg.cross(d), tg), c + d * 47.0)
		_nerf("coque", [Vector2(-3, -3.4), Vector2(2, -3.4), Vector2(3.4, -2), Vector2(3.4, 2), Vector2(2, 3.4), Vector2(-3, 3.4)], l, -0.95, 0.95, 5 if leger else 18)
		if leger: continue
		_nerf("fonce", [Vector2(3, -1.2), Vector2(4.4, -1.2), Vector2(4.4, 1.2), Vector2(3, 1.2)], l, -0.7, 0.7, 14)
		for u: float in [-0.55, 0.55]: _nerf("titane", [Vector2(-3.4, -4.6), Vector2(4.6, -4.6), Vector2(4.6, 4.6), Vector2(-3.4, 4.6)], l, u - 0.05, u + 0.05)
		_nerf("violet", [Vector2(3.6, 1.9), Vector2(4.0, 1.9), Vector2(4.0, 2.7), Vector2(3.6, 2.7)], l, -0.4, 0.4, 6)
		for u: float in [-0.62, 0.0, 0.62]:      # injecteurs qui dépassent
			if (i % 2 == 0) != (u == 0.0): continue
			var t: Transform3D = l.call(u)
			_cyl("titane", t * Vector3(2, 0, 0), t * Vector3(16, 0, 0), 2.6, 14)
			_cyl("clair", t * Vector3(9, 0, 0), t * Vector3(12, 0, 0), 3.3, 14)
			_cyl("fonce", t * Vector3(16, 0, 0), t * Vector3(24, 0, 0), 1.3, 10)
	for y: float in ([0.0] if leger else [-14.0, 14.0]):
		var r := sqrt(48.0 * 48.0 - y * y)
		_revol("titane", [Vector2(r - 1, y - 2.2), Vector2(r + 2.6, y - 1.6), Vector2(r + 2.6, y + 1.6), Vector2(r - 1, y + 2.2)], s, _tr(c))
	_revol("fonce", [Vector2(5, -86), Vector2(9, -84), Vector2(13, -72), Vector2(12, -68)], s, _tr(c))
	if not leger:
		for i in 8: _box("titane", Vector3(3, 12, 3), c + Vector3(sin(i * TAU / 8) * 13, -74, cos(i * TAU / 8) * 13), Vector3(0, i * TAU / 8, 0), 0.4)
		_lumiere(c, Color("8494ff"), 170.0, 26.0)
		for i in 4:      # étais vers l anneau
			var d := Vector3(sin(i * TAU / 4 + 0.785), 0, cos(i * TAU / 4 + 0.785))
			_treille(d * 40.0 + Vector3(0, -66, 0), d * 88.0 + Vector3(0, -16, 0), 5.0)

func _usine() -> void:      # usine de robots (nord) et réserve de pièces ouverte (sud)
	var x := -222.0
	var l := _droite(Vector3(x, 0, -112), Vector3(x, 0, 160))
	_module(l, 8.0, 122.0, 52.0, 44.0, 3, 1.0, [1.0, -1.0], _atelier, 1)
	_module(l, 122.0, 146.0, 52.0, 44.0, 1, 1.0, [], Callable(), 1)
	_bout(l, 8.0, -1.0, 52.0, 44.0, 1.0)
	_bout(l, 262.0, 1.0, 52.0, 44.0, 1.0)
	var o := _octo(52.0, 44.0)
	if leger: _nerf("fonce", _octo(48.0, 40.0), l, 146.0, 262.0)
	else:
		# réserve : toit et ventre pleins, flancs ouverts sur les rayonnages
		_nerf("coque", [o[5] * 0.98, Vector2(o[4].x, o[4].y - 5) * 0.98, o[4] * 0.98, o[5] * 0.98 + Vector2(0, 0.01)], l, 146.0, 262.0)
		_nerf("coque", [o[0] * 0.98, o[1] * 0.98, Vector2(o[1].x, o[1].y + 5) * 0.98, Vector2(o[0].x, o[0].y + 5) * 0.98], l, 146.0, 262.0)
		_nerf("titane", [Vector2(-46, -1), Vector2(46, -1), Vector2(46, 1), Vector2(-46, 1)], l, 146.0, 262.0)
		for i in 4:
			var u := 146.0 + i * 38.67
			_nerf_creux("clair", 52.0 * 1.05, 44.0 * 1.05, 6.0, l, u - 2.2, u + 2.2)
		for s: float in [-1.0, 1.0]:
			for i in 3:
				var u := 165.3 + i * 38.67
				for e: Array in [[3, 4], [1, 2]]:
					var p0: Vector2 = o[e[0]]
					var p1: Vector2 = o[e[1]]
					for w: float in [-1.0, 1.0]: _cyl("titane", (l.call(u - 17.0 * w) as Transform3D) * Vector3(s * p0.x, p0.y, 0), (l.call(u + 17.0 * w) as Transform3D) * Vector3(s * p1.x, p1.y, 0), 0.5, 6)
				_nerf("danger", _carre(Vector2(s * 51.0, 8.8), 1.6), l, u - 17.2, u + 17.2)
				_nerf("fonce", _carre(Vector2(s * 51.0, -8.8), 1.6), l, u - 17.2, u + 17.2)
			for i in 9: _rayonnage(l, 152.0 + i * 13.0, s * 31.0)
		_nerf("plafonnier", _carre(Vector2(-20, 36), 1.0), l, 150.0, 258.0)
		_nerf("plafonnier", _carre(Vector2(20, 36), 1.0), l, 150.0, 258.0)
		for z: float in [165.0, 205.0, 245.0]: _lumiere((l.call(z) as Transform3D) * Vector3(38, 24, 0), Color("ffd9a0"), 60.0, 9.0)
		for z: float in [30.0, 68.0, 106.0]: _lumiere((l.call(z) as Transform3D) * Vector3(38, 26, 0), Color("ffe0b4"), 55.0, 9.0)
		# dos : pipelines, réservoirs, cheminées d échange
		for s: float in [-1.0, 1.0]:
			_coude("titane", [Vector3(x + s * 14, 48, -96), Vector3(x + s * 14, 51, -60), Vector3(x + s * 20, 51, 60), Vector3(x + s * 20, 48, 142)], 1.8)
		for i in 7: _boule("clair", Vector3(x - 4, 49, -84 + i * 11.0), 4.4, 20)
		for i in 5: _box(["titane", "fonce", "clair"][i % 3], Vector3(18, 7, 14), Vector3(x + 2, 48, 30 + i * 24), Vector3.ZERO, 0.8)
		_antenne_g(Vector3(x + 20, 47, -90), 26.0)
		_antenne_g(Vector3(x - 14, 47, 20), 30.0)
		_antenne_g(Vector3(x + 14, 47, 150), 24.0)
	_treille(Vector3(x, 0, 175), Vector3(x, 0, 250), 14.0, "titane", 0.9)
	_aile_solaire(Vector3(x - 50, 0, 20), Vector3(-1, 0, 0), 22.0, 4)
	_aile_solaire(Vector3(x, 0, -126), Vector3(0, 0, -1), 20.0, 4)
	_aile_solaire(Vector3(x, 0, 250), Vector3(0, 0, 1), 20.0, 3)
	_couloir(Vector3(-171, 2, 0), Vector3(-113, 1, 0), 9.0)
	_couloir(Vector3(-171, 6, -60), Vector3(-104, 4, -42), 6.0)

func _nerf_creux(k: String, hw: float, hh: float, ep: float, l: Callable, u0: float, u1: float) -> void:      # cadre ouvert, comme une arche
	var e := _octo(hw, hh)
	var i := _octo(hw - ep, hh - ep)
	for j in 8:
		var n := (j + 1) % 8
		_nerf(k, [e[j], e[n], i[n], i[j]], l, u0, u1)

func _rayonnage(l: Callable, u: float, x: float) -> void:
	for e: float in [1.0, -34.0]:
		var h := 28.0 if e > 0 else 30.0
		for s: float in [-1.0, 1.0]: _sur("fonce", Vector3(0.8, h, 0.8), l, u + s * 4.4, x, e + h / 2, 0, 0.05)
		for j in 5:
			_sur("titane", Vector3(17, 0.5, 9), l, u, x, e + 1.0 + j * h / 5, 0, 0.05)
			for i in 3:
				if _g.randf() < 0.82: _sur(["caisse", "caisse", "jaune", "titane", "rouge_p"][_g.randi() % 5], Vector3(4.6, _g.randf_range(2.4, 4.2), _g.randf_range(4, 7)), l, u, x + (i - 1) * 5.4, e + 3.2 + j * h / 5, 0, 0.2)

func _atelier(l: Callable, u: float, lg: float, hw: float, hh: float) -> void:      # chaîne de montage : bras jaunes, robots suspendus, tapis
	for e: float in [0.7, -hh + 1.2]:
		for s: float in [-1.0, 1.0]:
			_sur("noir", Vector3(9, 1.6, lg), l, u, s * hw * 0.58, e + 0.9, 0, 0.2)
			_sur("danger", Vector3(0.4, 0.8, lg), l, u, s * (hw * 0.58 + 4.7), e + 1.5, 0, 0.05)
			for j in 3:
				var t: Transform3D = (l.call(u + (j - 1) * lg * 0.31) as Transform3D) * _tr(Vector3(s * hw * 0.58, e + 1.7, 0), Vector3(0, PI / 2 * s, 0))
				_automate(t)
				_bras_robot(t.translated_local(Vector3(5.5, -1.0, -8.0)), t * Vector3(1.6, 7.5, 0))
	_sur("titane", Vector3(hw * 1.5, 1.4, 1.4), l, u + lg * 0.2, 0, hh * 0.8, 0, 0.2)
	_sur("int", Vector3(4.0, hh * 1.5, lg), l, u, 0, 0, 0, 0.1)

func _automate(t: Transform3D) -> void:      # robot en montage, silhouette de 10 m vue de loin
	for s: float in [-1.0, 1.0]:
		_xbox("clair", Vector3(1.3, 3.6, 1.6), t.translated_local(Vector3(s * 1.1, 1.9, 0)), 0.3)
		_xbox("fonce", Vector3(1.1, 3.6, 1.2), t.translated_local(Vector3(s * 2.7, 5.6, 0)), 0.3)
		_xbox("titane", Vector3(1.9, 1.7, 2.0), t.translated_local(Vector3(s * 2.6, 7.6, 0)), 0.5)
	_xbox("coque", Vector3(3.8, 4.0, 2.4), t.translated_local(Vector3(0, 5.8, 0)), 0.6)
	_xbox("fonce", Vector3(1.5, 1.5, 1.6), t.translated_local(Vector3(0, 8.8, 0)), 0.4)

func _bras_robot(t: Transform3D, vers: Vector3) -> void:
	var p := t.origin
	_cyl("fonce", p, p + Vector3.UP * 1.6, 1.7, 14)
	var a := p + Vector3.UP * 2.2
	var b := a.lerp(vers, 0.35) + Vector3.UP * 6.5
	_poutre("jaune", a, b, 1.6, 1.2, 1.3, 0.2)
	_poutre("jaune", b, vers, 1.2, 0.7, 0.9, 0.15)
	for q: Vector3 in [a, b]: _boule("fonce", q, 1.1, 12)

func _commandement() -> void:      # poste de commandement : trois niveaux vitrés, au bout du couloir sud
	_couloir(Vector3(0, 0, 113), Vector3(0, -2, 160), 11.0)
	var c := Vector3(4, -16, 192)
	for q: Array in [[0.0, 38, 32, 9, 10], [10.0, 33, 27, 8, 9], [19.0, 23, 18, 6, 7]]:
		var x: float = q[1]
		var z: float = q[2]
		var h: float = q[3]
		_tronc("coque", c, [[x * 0.86, z * 0.86, q[0] - 1.0], [x, z, q[0] + 1.6], [x, z, q[0] + 2.6]], q[4])
		_uv_y = Vector2(c.y + q[0] + 2.6, H_VITRE / (h - 4.6))
		_tronc("fenetre", c, [[x - 0.9, z - 0.9, q[0] + 2.6], [x - 1.6, z - 1.6, q[0] + h - 2.0]], q[4] - 0.6)
		_uv_y = Vector2(0, 1)
		_tronc("clair", c, [[x + 0.6, z + 0.6, q[0] + h - 2.0], [x + 0.6, z + 0.6, q[0] + h - 0.8], [x * 0.9, z * 0.9, q[0] + h + 1.0]], q[4])
		if leger: continue
		for i in 28:      # meneaux
			var a := i * TAU / 28
			var d := Vector3(sin(a), 0, cos(a))
			var k := minf((x - 0.9) / maxf(absf(d.x), 0.001), (z - 0.9) / maxf(absf(d.z), 0.001))
			k = minf(k, (x + z - q[4] - 1.2) / (absf(d.x) + absf(d.z)))
			_box("titane", Vector3(0.5, h - 4.0, 0.7), c + d * k + Vector3.UP * (q[0] + h / 2 + 0.3), Vector3(0, a, 0), 0.1)
	_tronc("titane", c, [[14, 14, -20], [26, 22, -8], [33, 28, -1]], 9)
	_tronc("coque", c + Vector3(38, -3, 12), [[12, 14, 0], [14, 16, 2], [14, 16, 7], [11, 13, 9]], 5)
	_uv_y = Vector2(c.y, H_VITRE / 2.6)
	_tronc("fenetre", c + Vector3(38, -3, 12), [[14.15, 16.15, 3], [14.15, 16.15, 5.6]], 5)
	_uv_y = Vector2(0, 1)
	if leger: return
	for i in 14: _box(["titane", "fonce", "clair"][i % 3], Vector3(_g.randf_range(2, 6), _g.randf_range(1, 3), _g.randf_range(2, 6)), c + Vector3(_g.randf_range(-15, 15), 26.5, _g.randf_range(-11, 11)), Vector3.ZERO, 0.3)
	for p: Vector3 in [Vector3(-10, 26, -4), Vector3(12, 26, 6), Vector3(4, 26, -9)]: _antenne_g(c + p, 12.0 + p.x * 0.2)
	_parabole(c + Vector3(-6, 26, 8), 4.5, Vector3(-0.3, 0.8, 0.5), 3.0)
	_lumiere(c + Vector3(0, 6, 46), CHAUD, 55.0, 6.0)

func _quai() -> void:      # quai d amarrage : plateau rond, tour à bras, couloir vers l usine et vers le poste de commandement
	var q := QUAI
	_revol("fonce", [Vector2(10, -16), Vector2(22, -11), Vector2(33, -6), Vector2(36, -4)], 16 if leger else 48, _tr(q))
	_revol("coque", [Vector2(36, -4), Vector2(37, -3), Vector2(37, -1), Vector2(35.5, 0), Vector2(0, 0)], 16 if leger else 48, _tr(q))
	_couloir(Vector3(-170, -14, 120), q + Vector3(-28, -5, -12), 7.0, "nervure")
	_couloir(q + Vector3(34, -5, 2), Vector3(-30, -14, 190), 7.0)
	var y := q + Vector3(0, 0, -52)
	_box("coque", Vector3(26, 12, 22), y + Vector3(0, -5, 4), Vector3.ZERO, 1.2)
	_box("titane", Vector3(16, 8, 24), y + Vector3(0, -5, 20), Vector3.ZERO, 1.0)
	_treille(y, y + Vector3.UP * 104.0, 12.0, "rouge_p", 0.75)
	if leger: return
	_revol("danger", [Vector2(34.6, 0.05), Vector2(32.2, 0.05)], 64, _tr(q))
	_revol("danger", [Vector2(12.6, 0.05), Vector2(11.4, 0.05)], 48, _tr(q))
	for i in 8:
		var a := i * TAU / 8
		_box("titane", Vector3(1.2, 0.3, 17), q + Vector3(sin(a), 0, cos(a)) * 22.0 + Vector3.UP * 0.05, Vector3(0, a, 0), 0.05)
	for i in 16:      # balises du quai : ambre pendant l approche, blanches une fois la navette tenue
		var a := i * TAU / 16
		var m := StandardMaterial3D.new()
		m.albedo_color = Color("ffb040")
		m.emission_enabled = true
		m.emission = m.albedo_color
		feux_quai.append(m)
		var mi := MeshInstance3D.new()
		var s := CylinderMesh.new()
		s.top_radius = 0.5
		s.bottom_radius = 0.7
		s.height = 0.6
		mi.mesh = s
		mi.material_override = m
		mi.position = q + Vector3(sin(a) * 35.0, 0.4, cos(a) * 35.0)
		add_child(mi)
	for i in 6:      # étages de la tour
		var p := y + Vector3.UP * (12.0 + i * 17.0)
		_box("fonce", Vector3(15, 0.8, 15), p, Vector3.ZERO, 0.1)
		_garde_g([p + Vector3(-7.4, 0.4, 7.4), p + Vector3(7.4, 0.4, 7.4), p + Vector3(7.4, 0.4, -7.4), p + Vector3(-7.4, 0.4, -7.4), p + Vector3(-7.4, 0.4, 7.4)])
		_box("plafonnier", Vector3(5, 0.3, 0.6), p + Vector3(0, -0.6, 6.6), Vector3.ZERO, 0.05)
	_box("fonce", Vector3(5, 100, 5), y + Vector3(-1, 50, -2), Vector3.ZERO, 0.4)
	_antenne_g(y + Vector3.UP * 104.0, 16.0)
	for s: float in [-1.0, 1.0]:      # projecteurs du quai
		var p := q + Vector3(s * 33.0, 0, 16.0)
		_cyl("titane", p, p + Vector3.UP * 12.0, 0.6, 10)
		_box("chaud", Vector3(3.4, 2.0, 0.6), p + Vector3(-s * 0.6, 12.4, -0.5), Vector3(-0.3, -s * 1.1, 0), 0.1)
		var l := SpotLight3D.new()
		l.position = p + Vector3(-s * 1.4, 12.6, -1.0)
		l.basis = Basis.looking_at(q + Vector3(0, 46, 0) - l.position)
		l.light_color = Color("ffe2bd")
		l.light_energy = 26.0
		l.spot_range = 130.0
		l.spot_angle = 38.0
		add_child(l)
	_lumiere(q + Vector3(0, 9, 0), CHAUD, 48.0, 6.0)

func _garde_g(pts: Array) -> void:
	for i in pts.size() - 1:
		for h: float in [1.4, 2.8]: _cyl("jaune", pts[i] + Vector3.UP * h, pts[i + 1] + Vector3.UP * h, 0.14, 6)
		for j in 5: _cyl("jaune", (pts[i] as Vector3).lerp(pts[i + 1], j / 5.0), (pts[i] as Vector3).lerp(pts[i + 1], j / 5.0) + Vector3.UP * 2.8, 0.14, 6)

# bras de la tour : deux pinces à chaque hauteur, qui se referment sur la coque ; et une passerelle qui avance
func _bras_quai() -> void:
	for e: Array in [[32.0, 24.0], [66.0, 15.0]]:
		for s: float in [-1.0, 1.0]:
			var n := Node3D.new()
			n.position = QUAI + Vector3(s * 7.0, e[0], -45.0)
			n.set_meta("sens", s)
			add_child(n)
			pinces.append(n)
			_st = {}
			var r: float = e[1]
			_cyl("fonce", Vector3(0, -2.4, 0), Vector3(0, 2.4, 0), 1.7, 16)
			_treille(Vector3(0, 0, 1), Vector3(s * (r - 5.0), 0, 40.0 - r), 3.2, "rouge_p", 0.34)
			_poutre("clair", Vector3(s * (r - 5.0), 0, 39.0 - r), Vector3(s * (r - 4.0), 0, 47.0), 4.0, 3.0, 2.0, 0.3)
			_box("noir", Vector3(1.4, 3.6, 8.0), Vector3(s * (r - 5.4), 0, 43.0), Vector3.ZERO, 0.3)
			_box("chaud", Vector3(0.5, 0.5, 5.0), Vector3(s * (r - 2.8), 0, 43.0), Vector3.ZERO, 0.05)
			var mi := MeshInstance3D.new()
			mi.mesh = _mesh()
			n.add_child(mi)
	ouvre(1.0)

func ouvre(k: float) -> void:
	for n in pinces: n.rotation.y = float(n.get_meta("sens")) * k * 1.15

func _chantier() -> void:      # chantier naval : grande cage ouverte sous le poste de commandement, vaisseaux en montage
	var c := Vector3(14, -78, 226)
	var h := Vector3(56, 24, 38)
	_box("titane", Vector3(24, 34, 24), Vector3(4, -46, 192), Vector3.ZERO, 1.5)
	if not leger:      # habillage du pied du poste de commandement
		for i in 26:
			var f := _g.randi() % 4
			var d: Vector3 = [Vector3.RIGHT, Vector3.LEFT, Vector3.BACK, Vector3.FORWARD][f]
			var w := d.cross(Vector3.UP)
			_box(["fonce", "clair", "nervure", "coque", "rouge_p"][_g.randi() % 5], Vector3(_g.randf_range(2, 7), _g.randf_range(2, 9), _g.randf_range(2, 7)), Vector3(4, 0, 192) + d * 12.0 + w * _g.randf_range(-9, 9) + Vector3.UP * _g.randf_range(-60, -33), Vector3.ZERO, 0.3)
		for s: float in [-1.0, 1.0]: _coude("fonce", [Vector3(4 + s * 9, -30, 205), Vector3(4 + s * 9, -44, 206.5), Vector3(4 + s * 9, -62, 206.5)], 1.2)
	_box("fonce", Vector3(h.x * 2, 2.0, h.z * 2), c - Vector3(0, h.y, 0), Vector3.ZERO, 0.3)
	for s: float in [-1.0, 1.0]:
		for y: float in [-1.0, 1.0]:
			_treille(c + Vector3(-h.x, y * h.y, s * h.z), c + Vector3(h.x + 34, y * h.y, s * h.z), 5.0, "fonce", 0.5)
		for i in (3 if leger else 6):
			var x := -h.x + i * (h.x * 2 + 34) / (2.0 if leger else 5.0)
			_treille(c + Vector3(x, -h.y, s * h.z), c + Vector3(x, h.y, s * h.z), 4.0, "titane", 0.45)
			if s > 0: _treille(c + Vector3(x, h.y, -h.z), c + Vector3(x, h.y, h.z), 4.0, "titane", 0.45)
	_treille(c + Vector3(h.x + 34, 0, 0), c + Vector3(h.x + 95, 0, 10), 8.0, "titane", 0.6)
	if leger: return
	_box("coque", Vector3(h.x * 1.1, h.y * 1.6, 2.0), c + Vector3(-h.x * 0.3, 0, -h.z), Vector3.ZERO, 0.4)
	for i in 3: _nerf("danger", _carre(Vector2(0, -h.y + 1.2), 1.0), _droite(c + Vector3(-34 + i * 34, 0, -h.z + 4), c + Vector3(-34 + i * 34, 0, h.z - 4)), 0, 68)
	for x: float in [-30.0, 18.0, 52.0]:      # ponts roulants
		_treille(c + Vector3(x, h.y - 6, -h.z), c + Vector3(x, h.y - 6, h.z), 3.4, "jaune", 0.4)
		_box("jaune", Vector3(6, 4, 7), c + Vector3(x, h.y - 9, _g.randf_range(-16, 16)), Vector3.ZERO, 0.5)
	for i in 3: _chasseur(_tr(c + Vector3(-36 + i * 36, -h.y + 8, 0), Vector3(0, PI + (i - 1) * 0.12, 0)), i == 2)
	for i in 5: _bras_robot(_tr(c + Vector3(-50 + i * 23, -h.y + 1, 22 * (1 if i % 2 else -1))), c + Vector3(-44 + i * 20, -h.y + 13, 5 * (1 if i % 2 else -1)))
	for i in 5:
		var o := OmniLight3D.new()
		o.position = c + Vector3(-44 + i * 20, -h.y + 14.5, 5 * (1 if i % 2 else -1))
		o.light_color = Color("cfe6ff") if i % 2 else Color("ffc27a")
		o.omni_range = 34.0
		o.set_meta("ph", _g.randf() * 9.0)
		add_child(o)
		_soudures.append(o)
		var b := MeshInstance3D.new()
		var sp := SphereMesh.new()
		sp.radius = 0.7
		sp.height = 1.4
		b.mesh = sp
		b.material_override = _lampe("st_arc%d" % (i % 2), o.light_color, 30.0)
		o.add_child(b)
	_lumiere(c + Vector3(0, 12, 0), Color("ffd9a0"), 80.0, 7.0)

func _chasseur(t: Transform3D, nu := false) -> void:      # petit vaisseau de combat, nez vers -Z
	var k := "titane" if nu else "clair"
	_ext(k, [Vector2(-2.6, -1.2), Vector2(2.6, -1.2), Vector2(1.7, 1.8), Vector2(-1.7, 1.8)], t, 17.0, 0.8)
	_xbox(k, Vector3(2.6, 1.6, 9.0), t.translated_local(Vector3(0, -0.1, -11.5)), 0.7)
	_xbox("noir", Vector3(2.0, 1.4, 5.0), t.translated_local(Vector3(0, 2.0, -4.6)), 0.5)
	for s: float in [-1.0, 1.0]:
		_plaque("rouge_p" if not nu else "fonce", [t * Vector3(s * 2.2, 0, -3), t * Vector3(s * 12, -0.6, 5), t * Vector3(s * 12, -0.6, 9), t * Vector3(s * 2.2, 0, 8)], 0.6, 0.15)
		_cyl("fonce", t * Vector3(s * 3.0, 0.2, 1), t * Vector3(s * 3.0, 0.2, 11), 1.6, 14)
		_cyl("plasma" if not nu else "noir", t * Vector3(s * 3.0, 0.2, 10.8), t * Vector3(s * 3.0, 0.2, 11.2), 1.2, 14)
		_plaque(k, [t * Vector3(s * 2.0, 1.4, 4), t * Vector3(s * 3.4, 5.4, 8), t * Vector3(s * 3.4, 5.4, 10), t * Vector3(s * 2.0, 1.4, 9)], 0.4, 0.1)

func _arc() -> void:      # module d entraînement et de commandement : grand arc vitré, de l est au sud-est
	var l := _cercle(ARC, -14.0)
	var a0 := deg_to_rad(28.0)
	var a1 := deg_to_rad(94.0)
	_module(l, a0, a1, 31.0, 25.0, 5, ARC, [1.0, -1.0], _bureau, 5)
	_bout(l, a0, -1.0, 31.0, 25.0, ARC)
	_bout(l, a1, 1.0, 31.0, 25.0, ARC)
	for i in 3:
		var a := deg_to_rad(42.0 + i * 19.0)
		var d := Vector3(sin(a), 0, cos(a))
		_treille(d * 114.0 + Vector3.DOWN * 3.0, d * 184.0 + Vector3.DOWN * 12.0, 8.0, "titane", 0.6)
		if not leger: _couloir(d * 113.0 + Vector3.DOWN * 3.0, d * 184.0 + Vector3.DOWN * 12.0, 2.6, "nervure")
	var f: Transform3D = l.call(a0 - 14.0 / ARC)
	_treille(f.origin, Vector3(44, -20, 206), 8.0, "titane", 0.6)
	var g: Transform3D = l.call(deg_to_rad(80.0))
	_aile_solaire(g * Vector3(31, 0, 0), g.basis.x, 16.0, 4)
	if leger: return
	for i in 4: _antenne_g((l.call(deg_to_rad(36.0 + i * 16.0)) as Transform3D) * Vector3(-10, 25, 0), 14.0 + 3.0 * (i % 2))
	for i in 5: _lumiere((l.call(a0 + (a1 - a0) * (i + 0.5) / 5) as Transform3D) * Vector3(12, 14, 0), Color("d8f0f4"), 44.0, 5.0)

func _nord() -> void:
	# silos de minerai (nord-est), avec leur grue
	var c := Vector3(158, -16, -92)
	_couloir(Vector3(90, 0, -56), c + Vector3(-22, 8, 12), 5.0)
	_box("fonce", Vector3(66, 5, 60), c + Vector3(0, -3, 0), Vector3.ZERO, 0.8)
	_treille(c + Vector3(-40, -8, 34), (_cercle(ARC, -14.0).call(deg_to_rad(94.0)) as Transform3D).origin + Vector3(0, 0, -6), 7.0)
	for i in 4:
		var p := c + Vector3(-16 + 32 * (i % 2), 0, -15 + 30 * (i / 2))
		_revol("nervure", [Vector2(14, 0), Vector2(14, 34)], 14 if leger else 32, _tr(p))
		_revol("coque", [Vector2(14.4, 34), Vector2(14.4, 36), Vector2(5, 43), Vector2(0, 43)], 14 if leger else 32, _tr(p))
		if leger: continue
		for y: float in [2.0, 12.0, 22.0, 32.0]: _revol("titane", [Vector2(14, y - 0.8), Vector2(14.8, y - 0.5), Vector2(14.8, y + 0.5), Vector2(14, y + 0.8)], 32, _tr(p))
		_revol("fonce", [Vector2(3.4, 42), Vector2(3.4, 46), Vector2(0, 46)], 20, _tr(p))
		for s: float in [-1.0, 1.0]: _cyl("jaune", p + Vector3(s * 0.8, 1, 14.9), p + Vector3(s * 0.8, 36, 14.9), 0.14, 6)
	if not leger:
		var g := c + Vector3(40, 0, 22)
		_treille(g + Vector3(0, -4, 0), g + Vector3(0, 40, 0), 4.0, "jaune", 0.4)
		_treille(g + Vector3(0, 40, 0), g + Vector3(34, 56, 14), 3.0, "jaune", 0.34)
		_cyl("cable", g + Vector3(34, 56, 14), g + Vector3(34, 22, 14), 0.2, 6)
		_box("caisse", Vector3(7, 5, 5), g + Vector3(34, 20, 14), Vector3.ZERO, 0.4)
	# dôme laboratoire (nord-ouest)
	var d := Vector3(-100, 4, -152)
	_couloir(Vector3(-62, 0, -94), d + Vector3(24, -4, 34), 9.0)
	_revol("coque", [Vector2(18, -26), Vector2(34, -16), Vector2(44, -8), Vector2(47, 0), Vector2(47, 6), Vector2(43, 9), Vector2(40, 9)], 18 if leger else 56, _tr(d))
	if leger: _revol("dome", _demi(41, 36, 9, 6), 18, _tr(d))
	else:
		_geodesique(d + Vector3(0, 5, 0), 42.0, d.y + 9.0, 5)
		_revol("clair", [Vector2(47, 1), Vector2(48.4, 2), Vector2(48.4, 5), Vector2(47, 6)], 56, _tr(d))
		_revol("int", [Vector2(40, 9), Vector2(0, 9)], 40, _tr(d))
		for i in 3: _revol("titane", [Vector2(24 - i * 7, 9 + i * 7), Vector2(24 - i * 7, 15 + i * 7), Vector2(17 - i * 7, 15 + i * 7)], 32, _tr(d))
		for i in 3: _revol("plafonnier", [Vector2(24.2 - i * 7, 12 + i * 7), Vector2(24.2 - i * 7, 13 + i * 7)], 32, _tr(d))
		for i in 14: _box("fonce", Vector3(5, 5, 3), d + Vector3(sin(i * TAU / 14) * 46.5, -5, cos(i * TAU / 14) * 46.5), Vector3(0, i * TAU / 14, 0), 0.5)
		_lumiere(d + Vector3(0, 30, 0), Color("bfeaf0"), 60.0, 9.0)
	# transmission (nord) : base, mât et grande parabole
	var t := Vector3(28, 4, -160)
	_couloir(Vector3(12, 0, -113), t + Vector3(0, -2, 20), 8.0)
	_tronc("coque", t, [[18, 22, -14], [22, 26, -6], [22, 26, 6], [16, 20, 11]], 7)
	_treille(t + Vector3(-6, 10, 0), t + Vector3(-6, 74, 0), 6.0, "titane", 0.5)
	if leger:
		_revol("clair", [Vector2(0, 0), Vector2(12, 2), Vector2(22, 8)], 16, Transform3D(Basis(Vector3.RIGHT, 0.7) * Basis(Vector3.BACK, -0.5), t + Vector3(20, 36, 8)))
		return
	for i in 4: _box(["fonce", "clair"][i % 2], Vector3(11, 3, 11), t + Vector3(-6, 22 + i * 14, 0), Vector3(0, i * 0.4, 0), 0.5)
	_antenne_g(t + Vector3(-6, 74, 0), 34.0)
	_antenne_g(t + Vector3(-16, 10, 12), 26.0)
	_cyl("titane", t + Vector3(14, 8, 4), t + Vector3(18, 26, 6), 3.0, 16)
	_parabole(t + Vector3(18, 22, 6), 24.0, Vector3(0.5, 0.62, 0.6), 8.0)
	_aile_solaire(t + Vector3(-14, 0, -20), Vector3(-0.35, 0, -1), 20.0, 4)

func _antenne_g(p: Vector3, h: float) -> void:
	_cyl("fonce", p, p + Vector3.UP * h * 0.12, h * 0.045, 12)
	_cyl("acier", p, p + Vector3.UP * h * 0.6, h * 0.018, 8)
	_cyl("acier", p + Vector3.UP * h * 0.6, p + Vector3.UP * h, h * 0.008, 6)
	for i in 4: _cyl("acier", p + Vector3(-h * 0.08, h * (0.3 + i * 0.12), 0), p + Vector3(h * 0.08, h * (0.3 + i * 0.12), 0), h * 0.007, 6)
	_feux([p + Vector3.UP * h], 0.75)

func _trafic() -> void:      # quelques vaisseaux qui passent
	_st = {}
	_chasseur(Transform3D.IDENTITY)
	var m := _mesh()
	for i in 5:
		var mi := MeshInstance3D.new()
		mi.mesh = m
		add_child(mi)
		_navettes.append(mi)

# version légère : un point fixe du ciel, à deux kilomètres, presque à plat, avec ses feux
const CIEL := Vector3(0.80, 0.62, -0.54)      # au-dessus du lac, face au Soleil, à l écart du pas de tir
func placer_ciel() -> void:
	position = CIEL.normalized() * 2050.0
	# à plat pour qui la regarde du sol : horizontale à l image, on devine à peine le dessus
	basis = Basis(Vector3.UP.cross(-CIEL).normalized(), 0.74) * Basis(Vector3.UP, 0.62) * Basis.from_scale(Vector3.ONE * 0.30)
	for p: Vector3 in [Vector3(-222, 50, -110), Vector3(-222, 50, 160), Vector3(22, 100, -160), QUAI + Vector3(0, 108, -52), Vector3(200, 20, 90)]:
		var mi := MeshInstance3D.new()
		var s := SphereMesh.new()
		s.radius = 3.2
		s.height = 6.4
		s.radial_segments = 8
		s.rings = 4
		mi.mesh = s
		mi.material_override = _lampe("st_ciel", Color("ffd9a8"), 12.0)
		mi.position = p
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)
		_navettes.append(mi)

func _process(dt: float) -> void:
	if leger:
		_t += dt
		rotate_object_local(Vector3.UP, dt * 0.003)
		for i in _navettes.size(): _navettes[i].visible = fmod(_t + i * 0.31, 2.2) < 0.5
		return
	super(dt)
	for o in _soudures:      # l arc saute, s arrête, reprend
		var k := sin(_t * 1.3 + o.get_meta("ph")) > -0.1 and randf() < 0.85
		o.light_energy = randf_range(9.0, 22.0) if k else 0.0
		(o.get_child(0) as Node3D).visible = k
	for i in _navettes.size():
		var a := _t * (0.045 + i * 0.008) + i * 1.7
		var r := 300.0 + i * 46.0
		var f := func(b: float) -> Vector3: return Vector3(sin(b) * r, 70.0 - i * 45.0 + sin(b * 2.0 + i) * 24.0, cos(b) * r)
		var p: Vector3 = f.call(a)
		_navettes[i].transform = Transform3D(Basis.looking_at(f.call(a + 0.02) - p), p)
