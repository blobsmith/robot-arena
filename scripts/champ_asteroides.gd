class_name ChampAsteroides
extends Node3D
# Le champ d astéroïdes entre lesquels on vole : gros rochers, moyens et petits. Les petits explosent quand on tire dessus.
# Tout est calculé d avance ; les collisions suivent la vraie forme de chaque rocher (Geante.rayon), sans moteur physique.

const CENTRE := Vector3(0, 40, -3300)
const DEMI := Vector3(2700, 760, 2400)      # demi-tailles du champ, en ellipse
const CASE := 260.0                         # grille de recherche des rochers
const BLOC := 760.0                         # grille d affichage
const FRAGILE := 10.0                       # sous cette taille (m), un rocher se détruit au canon

var pos := PackedVector3Array()
var ray := PackedFloat32Array()             # plus grand rayon possible
var _inv: Array[Basis] = []
var _ech := PackedFloat32Array()            # plus petite échelle
var _forme := PackedInt32Array()
var _place: Array = []                      # rocher -> [multimaillages, numéro]
var _pv := {}
var _grille := {}
static var _mailles := {}
static var _mat: ShaderMaterial

static func maille(k: int, seg: int) -> ArrayMesh:
	var c := k * 1000 + seg
	if not _mailles.has(c): _mailles[c] = Geante.forme(k, seg)
	return _mailles[c]

func _init() -> void:
	if _mat == null:
		BuildingSkin._make_noise()
		_mat = ShaderMaterial.new()
		_mat.shader = load("res://shaders/asteroide.gdshader")
		_mat.set_shader_parameter("couleur", load(Mars.SOL_LUNE + "rocaille_couleur.webp"))
		_mat.set_shader_parameter("relief", load(Mars.SOL_LUNE + "rocaille_relief.webp"))
		_mat.set_shader_parameter("bruit", BuildingSkin._noise)

func semer(depart: Vector3) -> void:
	var g := RandomNumberGenerator.new()
	g.seed = 77
	var blocs := {}
	# [nombre, taille mini, taille maxi, espace autour]
	for s: Array in [[74, 62.0, 150.0, 60.0], [330, 18.0, 52.0, 26.0], [2100, 3.0, 9.8, 6.0]]:
		for i in int(s[0]):
			for essai in 12:
				var u := Vector3(g.randfn(), g.randfn(), g.randfn()).normalized() * pow(g.randf(), 0.40)
				var p := CENTRE + u * DEMI
				var t := lerpf(s[1], s[2], pow(g.randf(), 2.0))
				if p.distance_to(depart) < 500.0 + t: continue
				if not _libre(p, t * 1.5 + float(s[3])): continue
				_ajoute(g, p, t, blocs)
				break
	for b: String in blocs: _affiche(blocs[b], b)

func _libre(p: Vector3, r: float) -> bool:
	for i in autour(p, r):
		if pos[i].distance_to(p) < r + ray[i]: return false
	return true

func _ajoute(g: RandomNumberGenerator, p: Vector3, t: float, blocs: Dictionary) -> void:
	var c := Vector3i((p / BLOC).floor())
	var k := posmod(c.x * 3 + c.y * 5 + c.z * 7, Geante.FORMES) if t < 55.0 else g.randi() % Geante.FORMES
	var e := Vector3(g.randf_range(0.92, 1.26), g.randf_range(0.82, 1.0), g.randf_range(0.88, 1.12)) * t
	var b := Basis.from_euler(Vector3(g.randf(), g.randf(), g.randf()) * TAU) * Basis.from_scale(e)
	var i := pos.size()
	pos.append(p)
	var r := maxf(e.x, maxf(e.y, e.z)) * 1.35
	ray.append(r)
	_inv.append(b.inverse())
	_ech.append(minf(e.x, minf(e.y, e.z)))
	_forme.append(k)
	_place.append(null)
	var a := Vector3i(((p - Vector3.ONE * r) / CASE).floor())
	var z := Vector3i(((p + Vector3.ONE * r) / CASE).floor())
	for x in range(a.x, z.x + 1):
		for y in range(a.y, z.y + 1):
			for w in range(a.z, z.z + 1):
				var cl := Vector3i(x, y, w)
				var l: PackedInt32Array = _grille.get(cl, PackedInt32Array())
				l.append(i)
				_grille[cl] = l
	var cle := "G%d" % i if t >= 55.0 else ("%s%d,%d,%d" % ["M" if t >= 15.0 else "P", c.x, c.y, c.z])
	if not blocs.has(cle): blocs[cle] = []
	blocs[cle].append([i, Transform3D(b, p), k])

func _affiche(l: Array, cle: String) -> void:
	var milieu := Vector3.ZERO
	for e: Array in l: milieu += (e[1] as Transform3D).origin / l.size()
	var niveaux: Array = {"G": [[84, 0.0, 900.0], [40, 900.0, 0.0]], "M": [[44, 0.0, 1050.0], [20, 1050.0, 0.0]], "P": [[24, 0.0, 900.0], [11, 900.0, 3300.0]]}[cle[0]]
	var mms := []
	for n: Array in niveaux:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = maille(l[0][2], n[0])
		mm.instance_count = l.size()
		var boite := AABB()
		for j in l.size():
			var t: Transform3D = l[j][1]
			t.origin -= milieu
			mm.set_instance_transform(j, t)
			var r: float = ray[l[j][0]]
			var bb := AABB(t.origin - Vector3.ONE * r, Vector3.ONE * r * 2.0)
			boite = bb if j == 0 else boite.merge(bb)
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = mm
		mi.material_override = _mat
		mi.custom_aabb = boite
		mi.position = milieu
		mi.visibility_range_begin = n[1]
		mi.visibility_range_end = n[2]
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if n[1] == 0.0 else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)
		mms.append(mm)
	for j in l.size(): _place[l[j][0]] = [mms, j]

# rochers dont la boule peut toucher la boule (p, r)
func autour(p: Vector3, r: float) -> PackedInt32Array:
	var o := PackedInt32Array()
	var a := Vector3i(((p - Vector3.ONE * r) / CASE).floor())
	var z := Vector3i(((p + Vector3.ONE * r) / CASE).floor())
	for x in range(a.x, z.x + 1):
		for y in range(a.y, z.y + 1):
			for w in range(a.z, z.z + 1):
				var l = _grille.get(Vector3i(x, y, w))
				if l == null: continue
				for i: int in l:
					if not o.has(i) and pos[i].distance_to(p) < ray[i] + r: o.append(i)
	return o

# distance entre p et la surface du rocher i (négative dedans)
func distance(i: int, p: Vector3) -> float:
	var q := _inv[i] * (p - pos[i])
	var L := q.length()
	if L < 0.001: return -_ech[i]
	return (L - Geante.rayon(_forme[i], q / L)) * (p - pos[i]).length() / L

# rocher touché par une boule de rayon r, ou -1
func touche(p: Vector3, r: float) -> int:
	for i in autour(p, r):
		if distance(i, p) < r: return i
	return -1

func normale(i: int, p: Vector3) -> Vector3:
	var e := 0.6
	var d := distance(i, p)
	return Vector3(distance(i, p + Vector3(e, 0, 0)) - d, distance(i, p + Vector3(0, e, 0)) - d, distance(i, p + Vector3(0, 0, e)) - d).normalized()

func fragile(i: int) -> bool: return ray[i] < FRAGILE * 1.9

# un tir sur un petit rocher ; vrai s il éclate
func blesse(i: int, deg: float) -> bool:
	if not fragile(i): return false
	_pv[i] = float(_pv.get(i, ray[i] * 4.0)) - deg
	if _pv[i] > 0.0: return false
	eclate(i)
	return true

func eclate(i: int) -> void:
	var a := Vector3i(((pos[i] - Vector3.ONE * ray[i]) / CASE).floor())
	var z := Vector3i(((pos[i] + Vector3.ONE * ray[i]) / CASE).floor())
	for x in range(a.x, z.x + 1):
		for y in range(a.y, z.y + 1):
			for w in range(a.z, z.z + 1):
				var c := Vector3i(x, y, w)
				var l: PackedInt32Array = _grille.get(c, PackedInt32Array())
				var k := l.find(i)
				if k >= 0: l.remove_at(k)
				_grille[c] = l
	for mm: MultiMesh in _place[i][0]: mm.set_instance_transform(_place[i][1], Transform3D(Basis.from_scale(Vector3.ONE * 0.0001), Vector3.ZERO))
	_morceaux(pos[i], ray[i] * 0.6)

func _morceaux(p: Vector3, t: float) -> void:
	Fx.explosion(p, clampf(t * 0.45, 1.5, 4.0))
	var c := CPUParticles3D.new()
	c.mesh = maille(randi() % Geante.FORMES, 11)
	c.material_override = _mat
	c.amount = 16
	c.lifetime = 2.6
	c.one_shot = true
	c.explosiveness = 1.0
	c.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	c.emission_sphere_radius = t * 0.5
	c.spread = 180.0
	c.gravity = Vector3.ZERO
	c.initial_velocity_min = 5.0
	c.initial_velocity_max = 26.0
	c.angle_max = 360.0
	c.angular_velocity_max = 200.0
	c.scale_amount_min = t * 0.05
	c.scale_amount_max = t * 0.26
	var cu := Curve.new()
	cu.add_point(Vector2(0, 1))
	cu.add_point(Vector2(0.7, 0.9))
	cu.add_point(Vector2(1, 0))
	c.scale_amount_curve = cu
	c.local_coords = false
	add_child(c)
	c.global_position = p
	c.emitting = true
	get_tree().create_timer(3.0, false).timeout.connect(c.queue_free)
