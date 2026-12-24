class_name ChasseurModele
extends RefCounted
# Les chasseurs, construits par le code, en mètres : nez vers -Z, dessus +Y.
#   "nous"  : le nôtre, blanc et rouge, 14 m
#   "lame"  : ennemi A, ailes en avant, rapide
#   "delta" : ennemi B, long nez pointu, cœur rouge à nu, solide
#   "griffe": ennemi C, deux griffes devant, vire court
# Chaque maillage est fait une fois puis gardé. Bords arrondis, normales lissées sous ANGLE.

const ANGLE := 0.80          # cos : au-delà, l arête reste vive
const GENRES := ["nous", "lame", "delta", "griffe"]
# bouches des canons, tuyères et leur rayon
const CANONS := {"nous": [Vector3(4.1, -1.38, -4.3), Vector3(-4.1, -1.38, -4.3)],
	"lame": [Vector3(1.75, -0.95, -7.0), Vector3(-1.75, -0.95, -7.0)],
	"delta": [Vector3(1.95, -1.0, -6.0), Vector3(-1.95, -1.0, -6.0)],
	"griffe": [Vector3(3.7, -1.05, -3.6), Vector3(-3.7, -1.05, -3.6)]}
const TUYERES := {"nous": [Vector3(1.95, 0.12, 6.7), 0.70], "lame": [Vector3(1.42, 0.15, 6.2), 0.55],
	"delta": [Vector3(1.42, 0.15, 6.2), 0.55], "griffe": [Vector3(1.42, 0.15, 6.2), 0.55]}

static var _faits := {}
static var _mats := {}
var _tr := {}                # matière -> triangles
var _mir := false            # ajoute aussi la pièce symétrique
var _part := ""              # notre chasseur au hangar, en trois morceaux : coque (cockpit ouvert), verriere, pilote

static func maillage(genre: String) -> ArrayMesh:
	if not _faits.has(genre):
		var b := ChasseurModele.new()
		if genre.begins_with("nous"):
			b._part = genre.trim_prefix("nous_") if genre != "nous" else ""
			b._nous()
		else: b._ennemi(genre)
		_faits[genre] = b._finit(genre.begins_with("nous"))
	return _faits[genre]

# ------------------------------------------------------------ matières
static func _peint(c: String, c2: String, schema: int, metal: float, rug: float, usure: float, t := Vector2(2.4, 1.5)) -> ShaderMaterial:
	BuildingSkin._make_noise()
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/chasseur.gdshader")
	m.set_shader_parameter("teinte", Color(c))
	m.set_shader_parameter("teinte2", Color(c2))
	m.set_shader_parameter("schema", schema)
	m.set_shader_parameter("metal", metal)
	m.set_shader_parameter("rugosite", rug)
	m.set_shader_parameter("usure", usure)
	m.set_shader_parameter("taille", t)
	m.set_shader_parameter("bruit", BuildingSkin._noise)
	m.set_shader_parameter("grain", load("res://assets/matieres/grain.png"))
	m.set_shader_parameter("metal_n", load("res://assets/matieres/metal_n.png"))
	return m

static func _lampe(c: Color, e: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.02, 0.02, 0.02)
	m.emission_enabled = true
	m.emission = c
	m.emission_energy_multiplier = e
	return m

static func mat(k: String, nous: bool) -> Material:
	var cle := k + ("+" if nous else "-")
	if _mats.has(cle): return _mats[cle]
	var m: Material
	match k:
		"coque": m = _peint("aaa294", "6a2015", 1, 0.12, 0.52, 0.78) if nous else _peint("3a3c40", "ff0d04", 2, 0.55, 0.40, 0.50)
		"accent": m = _peint("6a2015", "6a2015", 0, 0.12, 0.50, 0.75) if nous else _peint("26272a", "ff2410", 0, 0.6, 0.42, 0.40)
		"meca": m = _peint("3d3b38", "3d3b38", 0, 0.75, 0.42, 0.50, Vector2(0.9, 0.6)) if nous else _peint("222327", "222327", 0, 0.75, 0.40, 0.40, Vector2(0.9, 0.6))
		"canon": m = _peint("2b2b2c", "2b2b2c", 0, 0.85, 0.36, 0.55, Vector2(1.6, 0.5))
		"laiton": m = _peint("7a5a2c", "7a5a2c", 0, 0.85, 0.36, 0.45, Vector2(0.6, 0.4))
		"trou":
			var s := StandardMaterial3D.new()
			s.albedo_color = Color(0.012, 0.012, 0.014)
			s.roughness = 0.9
			m = s
		"verre":
			var s := StandardMaterial3D.new()
			s.albedo_color = Color(0.10, 0.15, 0.19, 0.62) if nous else Color(0.16, 0.015, 0.01, 0.80)
			s.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			s.roughness = 0.06
			s.metallic = 0.3
			s.metallic_specular = 0.9
			m = s
		"feu": m = _lampe(Color(0.32, 0.62, 1.0) if nous else Color(1.0, 0.05, 0.015), 7.0)
		"lueur": m = _lampe(Color(0.35, 0.75, 1.0) if nous else Color(1.0, 0.05, 0.015), 2.0)
	_mats[cle] = m
	return m

# réacteurs coupés (hangar) ou allumés
static func feux(mi: MeshInstance3D, oui: bool) -> void:
	for i in mi.mesh.get_surface_count():
		if mi.mesh.surface_get_material(i) == mat("feu", true): mi.set_surface_override_material(i, null if oui else mat("trou", true))

# ------------------------------------------------------------ triangles, tournés vers l extérieur (loin de c)
func _t(k: String, a: Vector3, b: Vector3, c: Vector3, dedans: Vector3) -> void:
	if not _tr.has(k): _tr[k] = PackedVector3Array()
	var n := (c - a).cross(b - a)
	if n.length_squared() < 1e-12: return
	if n.dot((a + b + c) / 3.0 - dedans) < 0.0:
		var x := b
		b = c
		c = x
	var l: PackedVector3Array = _tr[k]
	l.append_array([a, b, c])
	if _mir:
		var f := Vector3(-1, 1, 1)
		l.append_array([a * f, c * f, b * f])
	_tr[k] = l

func _finit(nous: bool) -> ArrayMesh:
	var am := ArrayMesh.new()
	for k: String in _tr:
		var l: PackedVector3Array = _tr[k]
		var nb := l.size() / 3
		var fn := PackedVector3Array()
		fn.resize(nb)
		var autour := {}
		for i in nb:
			var w := (l[i * 3 + 2] - l[i * 3]).cross(l[i * 3 + 1] - l[i * 3])      # longueur = surface : les grandes faces pèsent plus
			fn[i] = w
			for j in 3:
				var h := Vector3i((l[i * 3 + j] * 500.0).round())
				if autour.has(h): (autour[h] as PackedInt32Array).append(i)
				else: autour[h] = PackedInt32Array([i])
		var no := PackedVector3Array()
		var co := PackedColorArray()
		var uv := PackedVector2Array()
		for i in nb:
			var f := fn[i].normalized()
			var a := f.abs()
			for j in 3:
				var p := l[i * 3 + j]
				var s := Vector3.ZERO
				var vif := 0.0
				for o: int in autour[Vector3i((p * 500.0).round())]:
					var g := fn[o].normalized()
					var d := g.dot(f)
					if d > ANGLE: s += fn[o]
					vif = maxf(vif, 1.0 - d)
				no.append(s.normalized())
				co.append(Color(clampf(vif * 2.2, 0.0, 1.0), 0, 0))
				uv.append(Vector2(p.x, p.z) if a.y >= a.x and a.y >= a.z else (Vector2(p.z, p.y) if a.x >= a.z else Vector2(p.x, p.y)))
		var ar := []
		ar.resize(Mesh.ARRAY_MAX)
		ar[Mesh.ARRAY_VERTEX] = l
		ar[Mesh.ARRAY_NORMAL] = no
		ar[Mesh.ARRAY_COLOR] = co
		ar[Mesh.ARRAY_TEX_UV] = uv
		am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, ar)
		am.surface_set_material(am.get_surface_count() - 1, mat(k, nous))
	return am

# ------------------------------------------------------------ formes
# contour aux coins arrondis
static func _rond(pts: Array, r: float) -> Array:
	var o := []
	var n := pts.size()
	for i in n:
		var p: Vector2 = pts[i]
		var a: Vector2 = pts[(i + n - 1) % n]
		var b: Vector2 = pts[(i + 1) % n]
		var ra := minf(r, p.distance_to(a) * 0.4)
		var rb := minf(r, p.distance_to(b) * 0.4)
		var u := p + (a - p).normalized() * ra
		var v := p + (b - p).normalized() * rb
		for k in 4:
			var t := k / 3.0
			o.append(u.lerp(p, t).lerp(p.lerp(v, t), t))
	return o

static func _rect(w: float, h: float) -> Array: return [Vector2(-w, -h), Vector2(w, -h), Vector2(w, h), Vector2(-w, h)]

func _loft(k: String, an: Array, bouts := true) -> void:
	var ce := []
	for r: Array in an:
		var c := Vector3.ZERO
		for p: Vector3 in r: c += p / r.size()
		ce.append(c)
	for j in an.size() - 1:
		var c: Vector3 = (ce[j] + ce[j + 1]) / 2.0
		var n: int = an[j].size()
		for i in n:
			var a: Vector3 = an[j][i]
			var b: Vector3 = an[j][(i + 1) % n]
			var d: Vector3 = an[j + 1][i]
			var e: Vector3 = an[j + 1][(i + 1) % n]
			_t(k, a, b, e, c)
			_t(k, a, e, d, c)
	if bouts:
		for e: Array in [[0, 1], [an.size() - 1, an.size() - 2]]: _bouchon(k, an[e[0]], ce[e[0]], ce[e[1]])

func _bouchon(k: String, r: Array, c: Vector3, dedans: Vector3) -> void:
	for i in r.size(): _t(k, c, r[i], r[(i + 1) % r.size()], dedans)

# corps le long de Z : coupes [z, x, y, contour]
func _corps(k: String, coupes: Array, r := 0.12, bouts := true) -> void:
	var an := []
	for c: Array in coupes:
		var l := []
		for p: Vector2 in _rond(c[3], r): l.append(Vector3(c[1] + p.x, c[2] + p.y, c[0]))
		an.append(l)
	_loft(k, an, bouts)

# coupe de fuselage : largeur w, dessus wt, dessous wb, hauteurs
static func _fus(w: float, wt: float, wb: float, bas: float, m0: float, m1: float, haut: float) -> Array:
	return [Vector2(-wb, bas), Vector2(wb, bas), Vector2(w, m0), Vector2(w, m1), Vector2(wt, haut), Vector2(-wt, haut), Vector2(-w, m1), Vector2(-w, m0)]

# aile, dérive, lame : [bord d attaque, bord de fuite, épaisseur] de la racine au bout
func _aile(k: String, st: Array) -> void:
	var an := []
	for i in st.size():
		var s: Array = st[i]
		var le: Vector3 = s[0]
		var te: Vector3 = s[1]
		var o: Array = st[mini(i + 1, st.size() - 1)]
		var o0: Array = st[maxi(i - 1, 0)]
		var env: Vector3 = (o[0] + o[1] - o0[0] - o0[1]).normalized()
		var n := (te - le).cross(env).normalized()
		var e: float = s[2] / 2.0
		var l := []
		for q: Array in [[0.0, 0.0], [0.012, 0.35], [0.07, 0.72], [0.28, 1.0], [0.62, 0.92], [0.97, 0.22], [1.0, 0.0]]: l.append(le.lerp(te, q[0]) + n * e * float(q[1]))
		for q: Array in [[0.97, 0.22], [0.62, 0.92], [0.28, 1.0], [0.07, 0.72], [0.012, 0.35]]: l.append(le.lerp(te, q[0]) - n * e * float(q[1]))
		an.append(l)
	_loft(k, an)

func _bloc(k: String, c: Vector3, s: Vector3, rot := Vector3.ZERO, b := 0.05) -> void:
	var t := Transform3D(Basis.from_euler(rot), c)
	var h := s / 2.0
	b = minf(b, minf(h.x, minf(h.y, h.z)) * 0.6)
	var an := []
	for e: Array in [[-h.z, b], [-h.z + b * 0.4, b * 0.3], [-h.z + b, 0.0], [h.z - b, 0.0], [h.z - b * 0.4, b * 0.3], [h.z, b]]:
		var l := []
		for p: Vector2 in _rond(_rect(h.x - e[1], h.y - e[1]), b): l.append(t * Vector3(p.x, p.y, e[0]))
		an.append(l)
	_loft(k, an)

# solide de révolution : profil [avancée le long de d, rayon]
func _tour(k: String, o: Vector3, d: Vector3, prof: Array, seg := 20, bouts := true, creux := false) -> void:
	d = d.normalized()
	var x := d.cross(Vector3.UP if absf(d.y) < 0.9 else Vector3.RIGHT).normalized()
	var y := d.cross(x)
	var an := []
	for p: Array in prof:
		var l := []
		for i in seg: l.append(o + d * float(p[0]) + (x * cos(i * TAU / seg) + y * sin(i * TAU / seg)) * float(p[1]))
		an.append(l)
	if not creux:
		_loft(k, an, bouts)
		return
	for j in an.size() - 1:      # paroi intérieure : tournée vers l axe
		for i in seg:
			var a: Vector3 = an[j][i]
			var b: Vector3 = an[j][(i + 1) % seg]
			var c: Vector3 = an[j + 1][i]
			var e: Vector3 = an[j + 1][(i + 1) % seg]
			var hors := (a + b + c + e) / 4.0
			hors += (hors - (o + d * (hors - o).dot(d))) * 0.5
			_t(k, a, b, e, hors)
			_t(k, a, e, c, hors)

func _tube(k: String, a: Vector3, b: Vector3, r: float, seg := 10) -> void:
	var L := a.distance_to(b)
	var c := minf(r * 0.35, L * 0.2)
	_tour(k, a, b - a, [[0.0, r - c], [c, r], [L - c, r], [L, r - c]], seg)

func _tuyau(k: String, pts: Array, r: float, seg := 8) -> void:
	for i in pts.size() - 1: _tube(k, pts[i], pts[i + 1], r, seg)

# entrée d air : bord épais, conduit sombre, lamelles
func _entree(z: float, c: Vector2, w: float, h: float, pente: float, bord: String, lames: int, fond := "trou") -> void:
	var ex := _rond(_rect(w, h), 0.09)
	var ii := _rond(_rect(w - 0.10, h - 0.10), 0.05)
	var an := []
	for e: Array in [[ex, 0.55], [ex, 0.06], [_rond(_rect(w - 0.03, h - 0.03), 0.08), 0.0], [ii, 0.02], [ii, 0.5]]:
		var l := []
		for p: Vector2 in e[0]: l.append(Vector3(c.x + p.x, c.y + p.y, z + e[1] - p.y * pente))
		an.append(l)
	_loft(bord, an.slice(0, 4), false)
	for i in ex.size():      # conduit : vu de l intérieur
		var a: Vector3 = an[3][i]
		var b: Vector3 = an[3][(i + 1) % ex.size()]
		var d: Vector3 = an[4][i]
		var e: Vector3 = an[4][(i + 1) % ex.size()]
		var hors := (a + b + d + e) / 4.0
		hors += (hors - Vector3(c.x, c.y, hors.z)) * 0.5
		_t("trou", a, b, e, hors)
		_t("trou", a, e, d, hors)
	_bouchon(fond, an[4], Vector3(c.x, c.y, z + 0.5), Vector3(c.x, c.y, z + 2.0))
	for i in lames:
		var x := c.x + (w - 0.14) * (2.0 * (i + 0.5) / lames - 1.0)
		_bloc("meca", Vector3(x, c.y, z + 0.36), Vector3(0.05, (h - 0.09) * 2.0, 0.30), Vector3(atan(-pente), 0, 0), 0.012)

func _reacteur(c: Vector3, r: float, l: float) -> void:
	_tour("meca", c, Vector3.BACK, [[-0.35, r * 0.98], [0.0, r * 1.06], [0.10, r * 1.06], [0.13, r * 0.98], [0.30, r * 0.98], [0.33, r * 1.05], [0.45, r * 1.05], [0.48, r * 0.96]], 40, false)
	_tour("canon", c, Vector3.BACK, [[0.46, r * 0.97], [l * 0.62, r * 0.93], [l * 0.97, r * 0.76], [l, r * 0.73], [l, r * 0.70]], 40, false)
	_tour("meca", c, Vector3.BACK, [[l, r * 0.70], [l * 0.75, r * 0.80], [l * 0.45, r * 0.78]], 40, false, true)
	_tour("feu", c, Vector3.BACK, [[l * 0.40, 0.02], [l * 0.45, r * 0.55], [l * 0.45, r * 0.78]], 32, false, true)
	for i in r_plis:      # volets de la tuyère
		var a := (i + 0.5) * TAU / r_plis
		var dir := Vector3(cos(a), sin(a), 0)
		var p0 := c + dir * r * 0.965 + Vector3.BACK * 0.52
		var p1 := c + dir * r * 0.775 + Vector3.BACK * l * 0.96
		_loft("meca", [_lame_de(p0, dir, r * 0.055), _lame_de(p0.lerp(p1, 0.55) + dir * r * 0.05, dir, r * 0.05), _lame_de(p1, dir, r * 0.03)])
const r_plis := 18
static func _lame_de(p: Vector3, d: Vector3, e: float) -> Array:
	var t := Vector3(-d.y, d.x, 0)
	return [p + t * e, p + d * e * 0.9 + t * e * 0.6, p + d * e * 0.9 - t * e * 0.6, p - t * e]

# canon lourd : culasse, tambour, gros tube, petit tube dessous, frein de bouche ajouré
func _canon(c: Vector3, z0: float, z1: float, r: float) -> void:      # z0 : bouche, z1 : arrière
	var L := z1 - z0
	var cu := z1 - L * 0.36
	_tour("meca", Vector3(c.x, c.y, z1), Vector3.FORWARD, [[0.0, r * 0.9], [0.08, r * 1.15], [L * 0.10, r * 1.2], [L * 0.11, r * 1.0], [L * 0.17, r * 1.0], [L * 0.18, r * 1.3], [L * 0.28, r * 1.3], [L * 0.30, r * 1.05], [L * 0.36, r * 0.9]], 20)
	_bloc("meca", Vector3(c.x, c.y + r * 0.7, z1 - L * 0.17), Vector3(r * 1.1, r * 1.3, L * 0.27))
	_bloc("canon", Vector3(c.x + r * 0.95, c.y - r * 0.2, z1 - L * 0.13), Vector3(r * 0.8, r * 1.0, L * 0.16))
	_tour("laiton", Vector3(c.x, c.y, cu), Vector3.FORWARD, [[-0.02, r * 0.80], [0.0, r * 0.88], [0.09, r * 0.88], [0.11, r * 0.8]], 20)
	_tour("canon", Vector3(c.x, c.y, cu), Vector3.FORWARD, [[0.0, r * 0.70], [L * 0.16, r * 0.66], [L * 0.17, r * 0.54], [L * 0.50, r * 0.48]], 18)
	_tour("laiton", Vector3(c.x, c.y, cu - L * 0.17), Vector3.FORWARD, [[0.0, r * 0.58], [0.02, r * 0.66], [0.07, r * 0.66], [0.09, r * 0.58]], 18)
	_tube("canon", Vector3(c.x, c.y - r * 0.85, cu + 0.1), Vector3(c.x, c.y - r * 0.85, z0 + L * 0.10), r * 0.25, 10)
	for q: float in [0.10, 0.34]: _bloc("meca", Vector3(c.x, c.y - r * 0.45, cu - L * q), Vector3(r * 0.7, r * 1.1, 0.10), Vector3.ZERO, 0.02)
	# frein de bouche
	var fb := Vector3(c.x, c.y, z0 + L * 0.15)
	_tour("canon", fb, Vector3.FORWARD, [[-0.04, r * 0.5], [0.0, r * 0.74], [L * 0.13, r * 0.74], [L * 0.15, r * 0.66], [L * 0.15, r * 0.40]], 18, false)
	_tour("trou", fb, Vector3.FORWARD, [[L * 0.15, r * 0.40], [L * 0.07, r * 0.38], [L * 0.07, 0.01]], 14, false, true)
	for i in 6:
		var a := i * TAU / 6.0 + 0.5
		for q: float in [0.035, 0.085]: _bloc("trou", fb + Vector3(cos(a), sin(a), 0) * r * 0.70 + Vector3.FORWARD * L * q, Vector3(r * 0.12, r * 0.24, L * 0.033), Vector3(0, 0, a), 0.01)

# ------------------------------------------------------------ notre chasseur
const CHARNIERE := Vector3(0, 1.04, -0.75)      # la verrière bascule autour de son bord arrière
func _nous() -> void:
	if _part in ["", "verriere"]: _verriere()
	if _part in ["", "pilote"]: _pilote()
	if _part in ["", "coque"]: _avion()

func _verriere() -> void:      # bord, vitres, montants
	var vz := [[-4.75, 0.50, 0.50, 0.06], [-3.75, 0.68, 0.66, 0.52], [-2.75, 0.78, 0.84, 0.80], [-1.85, 0.78, 0.96, 0.84], [-0.75, 0.62, 1.04, 0.52]]
	var ve := []
	for v: Array in vz: ve.append([v[0], 0, v[2], [Vector2(-v[1], -0.10), Vector2(v[1], -0.10), Vector2(v[1] * 0.92, v[3] * 0.42), Vector2(v[1] * 0.48, v[3]), Vector2(-v[1] * 0.48, v[3]), Vector2(-v[1] * 0.92, v[3] * 0.42)]])
	_corps("verre", ve, 0.06)
	for s: float in [-1.0, 1.0]:
		for q: Array in [[1.0, -0.02], [0.93, 0.43], [0.50, 1.02]]:
			var l := []
			for v: Array in vz: l.append(Vector3(s * v[1] * q[0], v[2] + v[3] * q[1], v[0]))
			_tuyau("coque", l, 0.045)
	for v: Array in vz:
		_tuyau("coque", [Vector3(v[1], v[2] - 0.05, v[0]), Vector3(v[1] * 0.93, v[2] + v[3] * 0.43, v[0]), Vector3(v[1] * 0.49, v[2] + v[3] * 1.01, v[0]), Vector3(-v[1] * 0.49, v[2] + v[3] * 1.01, v[0]), Vector3(-v[1] * 0.93, v[2] + v[3] * 0.43, v[0]), Vector3(-v[1], v[2] - 0.05, v[0])], 0.05)

func _pilote() -> void:
	_bloc("canon", Vector3(0, 1.28, -2.15), Vector3(0.42, 0.40, 0.42), Vector3.ZERO, 0.12)
	_bloc("lueur", Vector3(0, 1.30, -2.37), Vector3(0.30, 0.06, 0.03), Vector3.ZERO, 0.01)
	_bloc("canon", Vector3(0, 0.90, -2.15), Vector3(0.78, 0.45, 0.5), Vector3.ZERO, 0.12)

func _avion() -> void:
	_corps("coque", [[-6.72, 0, 0, _fus(0.66, 0.44, 0.44, -0.60, -0.34, -0.06, 0.14)], [-5.6, 0, 0, _fus(0.90, 0.54, 0.58, -0.76, -0.34, 0.08, 0.36)],
		[-4.4, 0, 0, _fus(1.12, 0.66, 0.72, -0.88, -0.34, 0.20, 0.60)], [-2.8, 0, 0, _fus(1.36, 0.86, 0.84, -1.0, -0.36, 0.30, 0.86)],
		[-1.0, 0, 0, _fus(1.48, 0.90, 0.92, -1.06, -0.40, 0.40, 1.05)], [1.6, 0, 0, _fus(1.42, 0.82, 0.90, -1.06, -0.45, 0.45, 1.12)],
		[4.0, 0, 0, _fus(1.10, 0.66, 0.74, -0.92, -0.45, 0.45, 0.98)], [5.4, 0, 0, _fus(0.82, 0.56, 0.58, -0.72, -0.40, 0.35, 0.70)]], 0.10)
	_corps("meca", [[-7.0, 0, -0.22, _rect(0.44, 0.24)], [-6.92, 0, -0.22, _rect(0.56, 0.32)], [-6.70, 0, -0.22, _rect(0.62, 0.36)]], 0.12)      # bout du nez
	_bloc("trou", Vector3(0, -0.22, -7.0), Vector3(0.62, 0.24, 0.06))
	# siège et pupitre
	_bloc("meca", Vector3(0, 0.98, -1.75), Vector3(0.62, 0.95, 0.22), Vector3(-0.25, 0, 0))
	_bloc("meca", Vector3(0, 0.80, -3.45), Vector3(0.80, 0.26, 0.5), Vector3(0.4, 0, 0))
	_bloc("lueur", Vector3(0, 0.95, -3.28), Vector3(0.46, 0.03, 0.12), Vector3(0.5, 0, 0), 0.01)
	# dos : bosse derrière la verrière puis mécanique à nu
	_corps("coque", [[-0.95, 0, 1.0, _rect(0.60, 0.42)], [0.0, 0, 1.05, _rect(0.62, 0.42)], [1.1, 0, 1.05, _rect(0.52, 0.30)], [1.5, 0, 1.0, _rect(0.46, 0.18)]], 0.18)
	_corps("meca", [[1.2, 0, 1.0, _rect(0.44, 0.26)], [3.6, 0, 0.95, _rect(0.40, 0.24)], [5.6, 0, 0.65, _rect(0.34, 0.16)]], 0.06)
	for i in 7: _bloc("canon", Vector3(0, 1.24 - i * 0.030, 1.75 + i * 0.36), Vector3(0.62, 0.10, 0.16), Vector3.ZERO, 0.03)
	_mir = true
	_tuyau("canon", [Vector3(0.50, 1.10, 1.3), Vector3(0.62, 1.22, 2.0), Vector3(0.60, 1.12, 3.2), Vector3(0.50, 0.92, 4.6)], 0.075)
	_tuyau("laiton", [Vector3(0.74, 1.04, 1.6), Vector3(0.78, 1.12, 2.4), Vector3(0.72, 0.98, 3.9)], 0.05)
	# nacelles : entrée d air basse, corps, entrée haute
	_entree(-1.95, Vector2(2.12, -0.12), 0.98, 0.52, -0.55, "accent", 6)
	_corps("coque", [[-1.55, 2.12, -0.12, _rect(0.95, 0.52)], [-0.4, 2.10, 0.0, _fus(1.02, 0.80, 0.78, -0.72, -0.40, 0.32, 0.72)], [1.4, 2.04, 0.08, _fus(1.10, 0.76, 0.76, -0.88, -0.42, 0.42, 0.90)],
		[3.4, 1.98, 0.12, _fus(1.08, 0.66, 0.66, -0.96, -0.46, 0.46, 0.96)], [4.9, 1.95, 0.12, _fus(0.98, 0.48, 0.48, -0.96, -0.45, 0.45, 0.96)]], 0.10)
	_corps("coque", [[-2.5, 1.30, -0.05, _rect(0.08, 0.30)], [-1.5, 1.45, 0.0, _rect(0.30, 0.46)], [-0.2, 1.5, 0.05, _rect(0.5, 0.55)]], 0.08)
	_entree(-0.10, Vector2(1.98, 1.06), 0.60, 0.30, -0.45, "accent", 4)
	_corps("coque", [[0.25, 1.98, 1.06, _rect(0.585, 0.29)], [1.6, 1.97, 1.02, _rect(0.56, 0.26)], [4.2, 1.95, 0.88, _rect(0.44, 0.16)]], 0.09)
	_bloc("coque", Vector3(2.55, 0.95, 2.1), Vector3(0.12, 0.20, 1.3), Vector3(0, 0, 0.5))
	_bloc("meca", Vector3(1.98, 1.24, 2.9), Vector3(0.42, 0.10, 0.9), Vector3(0.05, 0, 0))
	# ailes : tombantes, pastille et mât au bout
	_aile("coque", [[Vector3(2.7, 0.18, -0.75), Vector3(2.7, 0.10, 4.35), 0.46], [Vector3(4.6, -0.10, -0.10), Vector3(4.6, -0.14, 3.85), 0.33], [Vector3(7.55, -0.62, 0.95), Vector3(7.55, -0.62, 3.05), 0.17]])
	_bloc("accent", Vector3(7.62, -0.63, 2.0), Vector3(0.20, 0.26, 2.3), Vector3.ZERO, 0.08)
	_tour("canon", Vector3(7.62, -0.63, 1.3), Vector3.FORWARD, [[0.0, 0.12], [0.55, 0.11], [0.6, 0.05], [1.6, 0.035], [1.62, 0.055], [1.8, 0.05]], 10)
	_bloc("lueur", Vector3(7.72, -0.58, 2.7), Vector3(0.06, 0.08, 0.22), Vector3.ZERO, 0.02)
	_bloc("meca", Vector3(4.9, -0.02, 3.72), Vector3(3.4, 0.10, 0.05), Vector3(0, 0.10, -0.115), 0.015)      # charnière du volet
	for x: float in [3.7, 5.9]: _bloc("coque", Vector3(x, 0.02 - (x - 2.7) * 0.15 - 0.16, 3.6), Vector3(0.14, 0.22, 1.1), Vector3.ZERO, 0.05)
	# dérives penchées vers l extérieur, plans arrière
	_aile("coque", [[Vector3(2.15, 0.95, 2.35), Vector3(2.25, 0.85, 5.25), 0.26], [Vector3(3.25, 3.05, 4.65), Vector3(3.25, 3.05, 5.95), 0.10]])
	_bloc("coque", Vector3(2.22, 1.02, 3.7), Vector3(0.36, 0.30, 2.6), Vector3(0, 0, -0.45), 0.10)
	_aile("coque", [[Vector3(2.55, -0.20, 4.2), Vector3(2.45, -0.20, 6.1), 0.20], [Vector3(4.35, -1.05, 6.0), Vector3(4.35, -1.05, 7.0), 0.08]])
	_reacteur(Vector3(1.95, 0.12, 4.9), 0.98, 2.1)
	# canons lourds sous les ailes
	_canon(Vector3(4.1, -1.38, 0), -4.3, 2.5, 0.44)
	_corps("coque", [[0.2, 4.1, -0.60, _rect(0.10, 0.42)], [0.7, 4.1, -0.60, _rect(0.17, 0.48)], [2.0, 4.1, -0.62, _rect(0.17, 0.46)], [2.6, 4.1, -0.52, _rect(0.09, 0.32)]], 0.08)
	# canons du nez, antennes, détails du ventre
	_bloc("meca", Vector3(1.02, -0.72, -4.7), Vector3(0.30, 0.30, 1.2))
	_tour("canon", Vector3(1.05, -0.74, -5.2), Vector3.FORWARD, [[0.0, 0.09], [1.0, 0.08], [1.05, 0.05], [2.1, 0.045], [2.12, 0.07], [2.4, 0.07]], 10)
	_tube("canon", Vector3(1.02, 0.92, -0.6), Vector3(1.32, 1.9, -0.2), 0.022, 6)
	_bloc("coque", Vector3(0.95, 0.72, -1.4), Vector3(0.22, 0.12, 0.6), Vector3(0, 0, -0.5))
	_bloc("coque", Vector3(1.40, -0.02, -3.0), Vector3(0.08, 0.28, 0.9), Vector3(0, 0.12, 0), 0.03)
	_bloc("meca", Vector3(1.55, -0.95, 1.0), Vector3(0.6, 0.22, 2.4), Vector3.ZERO, 0.08)
	_bloc("lueur", Vector3(0.20, 0.10, 5.72), Vector3(0.14, 0.14, 0.05), Vector3.ZERO, 0.03)
	_bloc("coque", Vector3(0.52, 0.42, -5.35), Vector3(0.30, 0.04, 0.5), Vector3(0.20, 0, 0), 0.015)
	_mir = false
	_corps("meca", [[5.2, 0, 0.0, _rect(0.74, 0.62)], [5.7, 0, 0.0, _rect(0.55, 0.46)]], 0.12)
	_bloc("meca", Vector3(0, -1.08, -1.2), Vector3(0.8, 0.14, 2.2), Vector3.ZERO, 0.06)
	_bloc("coque", Vector3(0, -1.08, 2.0), Vector3(1.0, 0.12, 2.0), Vector3.ZERO, 0.05)
	_tube("canon", Vector3(-0.25, 1.42, 0.1), Vector3(-0.25, 2.3, 0.55), 0.022, 6)

# ------------------------------------------------------------ les ennemis : même famille, trois silhouettes
func _ennemi(g: String) -> void:
	var delta := g == "delta"
	var nez := -7.7 if delta else -5.9
	_corps("coque", [[nez, 0, -0.18, _fus(0.05, 0.03, 0.03, -0.05, -0.02, 0.02, 0.05)], [lerpf(nez, -3.0, 0.35), 0, -0.10, _fus(0.46, 0.20, 0.22, -0.34, -0.10, 0.04, 0.28)],
		[-3.0, 0, 0, _fus(0.90, 0.42, 0.42, -0.62, -0.18, 0.04, 0.56)], [-1.0, 0, 0, _fus(1.10, 0.52, 0.56, -0.78, -0.24, 0.10, 0.92)], [1.5, 0, 0, _fus(1.02, 0.44, 0.52, -0.78, -0.26, 0.16, 1.0)],
		[4.0, 0, 0, _fus(0.68, 0.26, 0.34, -0.58, -0.22, 0.18, 0.80)], [5.7, 0, 0, _fus(0.30, 0.10, 0.14, -0.28, -0.12, 0.12, 0.42)]], 0.07)
	_corps("coque", [[-0.6, 0, 0.95, _rect(0.26, 0.14)], [1.4, 0, 1.02, _rect(0.20, 0.24)], [4.6, 0, 0.78, _rect(0.07, 0.16)], [6.0, 0, 0.62, _rect(0.02, 0.03)]], 0.05)      # arête du dos
	# verrière rouge, basse et longue
	var vz := [[-5.0, 0.24, 0.10, 0.04], [-4.1, 0.42, 0.26, 0.38], [-3.0, 0.52, 0.44, 0.58], [-2.0, 0.52, 0.62, 0.56], [-0.7, 0.36, 0.86, 0.20]]
	var ve := []
	for v: Array in vz: ve.append([v[0], 0, v[2], [Vector2(-v[1], -0.12), Vector2(v[1], -0.12), Vector2(v[1] * 0.86, v[3] * 0.45), Vector2(v[1] * 0.34, v[3]), Vector2(-v[1] * 0.34, v[3]), Vector2(-v[1] * 0.86, v[3] * 0.45)]])
	_corps("verre", ve, 0.05)
	for s: float in [-1.0, 1.0]:
		for q: Array in [[1.02, -0.02], [0.36, 1.03]]:
			var l := []
			for v: Array in vz: l.append(Vector3(s * v[1] * q[0], v[2] + v[3] * q[1], v[0]))
			_tuyau("coque", l, 0.04)
	for i in [1, 2, 3]:
		var v: Array = vz[i]
		_tuyau("coque", [Vector3(v[1], v[2], v[0]), Vector3(v[1] * 0.87, v[2] + v[3] * 0.46, v[0]), Vector3(v[1] * 0.35, v[2] + v[3] * 1.02, v[0]), Vector3(-v[1] * 0.35, v[2] + v[3] * 1.02, v[0]), Vector3(-v[1] * 0.87, v[2] + v[3] * 0.46, v[0]), Vector3(-v[1], v[2], v[0])], 0.035)
	_bloc("canon", Vector3(0, 0.72, -2.6), Vector3(0.34, 0.36, 0.36), Vector3.ZERO, 0.1)
	_bloc("lueur", Vector3(0, 0.76, -2.80), Vector3(0.26, 0.05, 0.03), Vector3.ZERO, 0.01)
	_mir = true
	# nacelles et réacteurs
	_entree(-1.55, Vector2(1.58, 0.05), 0.56, 0.42, 0.75, "accent", 3, "lueur")
	_corps("coque", [[-1.2, 1.58, 0.05, _rect(0.54, 0.41)], [0.4, 1.52, 0.10, _fus(0.76, 0.42, 0.42, -0.60, -0.26, 0.26, 0.66)], [2.6, 1.45, 0.14, _fus(0.82, 0.42, 0.42, -0.72, -0.32, 0.32, 0.76)], [4.6, 1.42, 0.15, _fus(0.74, 0.34, 0.34, -0.72, -0.32, 0.32, 0.72)]], 0.07)
	_reacteur(Vector3(1.42, 0.15, 4.6), 0.76, 1.8)
	_aile("coque", [[Vector3(1.60, 0.55, 1.6), Vector3(1.60, 0.50, 4.7), 0.22], [Vector3(2.65, 2.85, 4.35), Vector3(2.65, 2.85, 5.35), 0.05]])
	_aile("accent", [[Vector3(2.02, 1.40, 2.95), Vector3(2.02, 1.40, 4.3), 0.20], [Vector3(2.45, 2.36, 3.95), Vector3(2.45, 2.36, 4.75), 0.13]])
	var bas := -2.5 if delta else -1.75
	_aile("coque", [[Vector3(1.75, -0.35, 2.7), Vector3(1.75, -0.35, 4.9), 0.18], [Vector3(2.5 if delta else 2.2, bas, 5.0), Vector3(2.5 if delta else 2.2, bas, 6.0), 0.05]])
	_aile("coque", [[Vector3(2.0, 0.1, 3.7), Vector3(2.0, 0.1, 5.0), 0.12], [Vector3(3.0, 0.15, 5.4), Vector3(3.0, 0.15, 6.0), 0.04]])
	if delta:
		_aile("coque", [[Vector3(0.75, -0.05, -4.1), Vector3(0.75, 0.0, 3.4), 0.34], [Vector3(2.2, 0.0, -1.7), Vector3(2.2, 0.0, 3.5), 0.40], [Vector3(6.3, -0.45, 0.75), Vector3(6.3, -0.45, 2.75), 0.12]])
		_aile("coque", [[Vector3(6.1, -0.42, 0.7), Vector3(6.1, -0.42, 2.8), 0.16], [Vector3(6.65, -0.50, -0.9), Vector3(6.65, -0.50, 3.1), 0.16], [Vector3(6.95, -0.55, -1.5), Vector3(6.95, -0.55, 3.5), 0.03]])
		# cœur à nu : tuyaux rouges dans un creux sombre
		_corps("trou", [[-1.0, 1.42, 0.66, _rect(0.44, 0.10)], [1.7, 1.42, 0.74, _rect(0.44, 0.12)]], 0.04)
		var g2 := RandomNumberGenerator.new()
		g2.seed = 5
		for i in 11:
			var l := []
			var x := 1.08 + i * 0.07
			for j in 7: l.append(Vector3(x + g2.randf_range(-0.10, 0.10), 0.80 + j * 0.012 + g2.randf_range(-0.03, 0.08), -0.95 + j * 0.43))
			_tuyau("lueur" if i % 2 == 0 else "canon", l, 0.036 if i % 2 == 0 else 0.05, 6)
		for x: float in [0.98, 1.88]: _bloc("coque", Vector3(x, 0.76, 0.35), Vector3(0.10, 0.26, 3.0), Vector3(-0.03, 0, 0), 0.03)
		# lames sous les ailes
		_corps("coque", [[-3.0, 4.3, -1.0, _rect(0.01, 0.01)], [-1.0, 4.3, -1.0, _rect(0.11, 0.10)], [0.9, 4.3, -1.0, _rect(0.15, 0.15)], [2.4, 4.3, -1.0, _rect(0.06, 0.16)]], 0.05)
		_bloc("meca", Vector3(4.3, -0.62, 0.9), Vector3(0.12, 0.62, 0.9))
		_canon(Vector3(1.95, -1.0, 0), -6.0, 1.2, 0.36)
		_bloc("meca", Vector3(1.95, -0.62, 0.2), Vector3(0.30, 0.55, 1.3))
	else:
		_aile("coque", [[Vector3(1.9, 0.10, -0.55), Vector3(1.9, 0.10, 3.5), 0.38], [Vector3(3.6, 0.0, -0.40), Vector3(3.6, 0.0, 2.7), 0.28], [Vector3(6.0, -0.38, -0.75), Vector3(6.0, -0.38, 1.6), 0.15]])
		_aile("coque", [[Vector3(5.85, -0.36, -0.75), Vector3(5.85, -0.36, 1.65), 0.17], [Vector3(6.35, -0.44, -1.75), Vector3(6.35, -0.44, 2.05), 0.16], [Vector3(6.8, -0.60, -3.0), Vector3(6.8, -0.60, 2.5), 0.10], [Vector3(7.0, -0.72, -3.9), Vector3(7.0, -0.72, 2.9), 0.02]])
		_aile("coque", [[Vector3(0.72, -0.35, -3.9), Vector3(0.80, -0.35, -2.2), 0.24], [Vector3(0.74, -0.75, -5.2), Vector3(0.78, -0.72, -3.0), 0.12], [Vector3(0.62, -0.98, -6.1), Vector3(0.68, -0.95, -5.0), 0.02]])      # crocs sous le nez
		if g == "lame":
			_canon(Vector3(1.75, -0.95, 0), -7.0, 1.4, 0.38)
			_bloc("meca", Vector3(1.75, -0.60, 0.4), Vector3(0.30, 0.55, 1.4))
			_canon(Vector3(3.5, -0.80, 0), -2.7, 1.2, 0.24)
			_bloc("meca", Vector3(3.5, -0.38, 0.6), Vector3(0.18, 0.55, 0.9))
		else:
			_canon(Vector3(3.7, -1.05, 0), -3.6, 1.9, 0.38)
			_bloc("meca", Vector3(3.7, -0.52, 0.9), Vector3(0.24, 0.75, 1.3))
			# griffes : elles partent des flancs et se referment devant
			var ax := [[Vector3(1.75, -0.10, -0.2), 0.50, 0.40], [Vector3(2.45, -0.15, -1.6), 0.52, 0.36], [Vector3(2.85, -0.20, -3.0), 0.48, 0.30], [Vector3(2.70, -0.26, -4.6), 0.38, 0.22], [Vector3(2.15, -0.34, -6.2), 0.22, 0.13], [Vector3(1.45, -0.42, -7.7), 0.02, 0.02]]
			var an := []
			for i in ax.size():
				var d: Vector3 = (ax[mini(i + 1, ax.size() - 1)][0] - ax[maxi(i - 1, 0)][0]).normalized()
				var cote := d.cross(Vector3.UP).normalized()
				var l := []
				for p: Vector2 in _rond([Vector2(-1, 0), Vector2(-0.35, -1), Vector2(0.55, -0.8), Vector2(1, 0), Vector2(0.55, 0.8), Vector2(-0.35, 1)], 0.1): l.append(ax[i][0] + cote * p.x * ax[i][1] + Vector3.UP * p.y * ax[i][2])
				an.append(l)
			_loft("coque", an)
			for i in 3: _bloc("lueur", (ax[2][0] as Vector3).lerp(ax[4][0], 0.10 + i * 0.26) + Vector3(-0.02, 0.27 - i * 0.045, 0), Vector3(0.07, 0.05, 0.55), Vector3(0, 0.10 + i * 0.1, 0), 0.015)
	_mir = false

# ------------------------------------------------------------ la coque solide : on ne traverse ni les réacteurs, ni les ailes, ni les canons
static func solide() -> StaticBody3D:
	var st := StaticBody3D.new()
	var boite := func(c: Vector3, t: Vector3, r := Vector3.ZERO) -> void:
		var cs := CollisionShape3D.new()
		var bx := BoxShape3D.new()
		bx.size = t
		cs.shape = bx
		cs.transform = Transform3D(Basis.from_euler(r), c)
		st.add_child(cs)
	var tube := func(c: Vector3, r: float, l: float) -> void:
		var cs := CollisionShape3D.new()
		var cy := CylinderShape3D.new()
		cy.radius = r
		cy.height = l
		cs.shape = cy
		cs.transform = Transform3D(Basis(Vector3.RIGHT, PI / 2), c)
		st.add_child(cs)
	boite.call(Vector3(0, -0.2, -5.6), Vector3(1.6, 1.0, 2.9))      # nez
	boite.call(Vector3(0, 0.05, -0.6), Vector3(2.8, 2.3, 7.4))      # fuselage
	boite.call(Vector3(0, 1.4, -2.2), Vector3(1.5, 0.9, 3.4))       # verrière
	boite.call(Vector3(0, 0.0, 4.4), Vector3(2.0, 1.9, 2.8))
	for s: float in [-1.0, 1.0]:
		boite.call(Vector3(s * 2.05, 0.15, 1.5), Vector3(2.2, 2.4, 7.0))      # nacelle
		tube.call(Vector3(s * 1.95, 0.12, 5.9), 1.06, 2.5)      # réacteur, tuyère fermée
		boite.call(Vector3(s * 5.15, -0.22, 1.9), Vector3(5.1, 0.42, 4.4), Vector3(0, 0, -s * 0.155))      # aile
		tube.call(Vector3(s * 4.1, -1.38, -0.9), 0.46, 7.0)       # canon lourd
		boite.call(Vector3(s * 4.1, -0.7, 1.4), Vector3(0.4, 0.9, 2.4))      # son pylône
		boite.call(Vector3(s * 2.75, 1.95, 4.4), Vector3(0.35, 2.5, 3.2), Vector3(0, 0, -s * 0.46))      # dérive
		boite.call(Vector3(s * 3.45, -0.62, 5.8), Vector3(2.1, 0.25, 2.0), Vector3(0, 0, -s * 0.43))      # plan arrière
	return st

# petit propulseur qui tient le chasseur en l air (longueur 1 : l échelle Y donne la longueur ; il part de l origine vers le bas)
static func petit_jet() -> MeshInstance3D:
	var cy := CylinderMesh.new()
	cy.top_radius = 0.24
	cy.bottom_radius = 0.10
	cy.height = 1.0
	cy.radial_segments = 20
	cy.rings = 6
	cy.cap_top = false
	cy.cap_bottom = false
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/petit_jet.gdshader")
	var mi := MeshInstance3D.new()
	mi.mesh = cy
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.position.y = -0.5
	var n := MeshInstance3D.new()
	n.add_child(mi)
	return n
