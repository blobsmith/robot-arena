class_name Geante
extends Node3D
# La planète géante à anneau. Notre lune fait partie de l anneau : on le voit par la tranche, avec les astéroïdes voisins autour de nous.
# La planète et l anneau sont dessinés au fond du ciel (geante.gdshader) ; les rochers proches sont de vrais volumes.

const SOL := Vector3(-0.42, 0.30, -0.95)          # où elle est dans le ciel, vue de la carte
const ESPACE := Vector3(-0.20, -0.06, -1.0)        # vue de la station, dans la cinématique et sur le quai
const PENCHE := 0.12                              # hauteur au-dessus du plan de l anneau (radians)
const FORMES := 5
static var _formes: Array[ArrayMesh] = []
static var _roche: StandardMaterial3D

var _m: ShaderMaterial
var _essaim: Node3D
var _axe := Vector3.UP
var derive := 0.0004          # les rochers glissent lentement le long de l anneau

# vers : direction de la planète ; soleil : direction du Soleil ; roulis : inclinaison de l anneau à l image ;
# portee : distance des rochers ; lune, rl : boule qu ils doivent éviter
func placer(vers: Vector3, soleil: Vector3, roulis: float, portee: float, lune := Vector3.ZERO, rl := 0.0) -> void:
	var v := vers.normalized()
	var x := v.cross(Vector3.UP).normalized()
	var haut := x.cross(v).rotated(v, roulis)
	_axe = (haut * cos(PENCHE) - v * sin(PENCHE)).normalized()
	if _m == null: _ciel()
	_m.set_shader_parameter("vers", v)
	_m.set_shader_parameter("axe", _axe)
	_m.set_shader_parameter("soleil", soleil.normalized())
	_rochers(v, portee, lune, rl)

func _ciel() -> void:
	BuildingSkin._make_noise()
	_m = ShaderMaterial.new()
	_m.shader = load("res://shaders/geante.gdshader")
	_m.set_shader_parameter("bruit", BuildingSkin._noise)
	_m.render_priority = -128      # avant les vitres et les fumées
	var mi := MeshInstance3D.new()
	var s := SphereMesh.new()
	s.radius = 1.0
	s.height = 2.0
	s.radial_segments = 24
	s.rings = 12
	mi.mesh = s
	mi.material_override = _m
	mi.custom_aabb = AABB(Vector3.ONE * -30000.0, Vector3.ONE * 60000.0)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)

func _process(dt: float) -> void:
	if _essaim and derive != 0.0: _essaim.rotate(_axe, dt * derive)

# ------------------------------------------------------------ les astéroïdes voisins
func _rochers(v: Vector3, portee: float, lune: Vector3, rl: float) -> void:
	if _essaim: _essaim.queue_free()
	_essaim = Node3D.new()
	add_child(_essaim)
	if _formes.is_empty(): _modeles()
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	var y := _axe.cross(v).normalized()
	var x := y.cross(_axe).normalized()
	var places: Array = []
	for i in FORMES: places.append([])
	for i in 420:
		var gros := i < 26
		var a := rng.randf() * TAU
		var d := portee * (rng.randf_range(0.72, 1.0) if gros else sqrt(rng.randf_range(0.45, 1.0)))
		var h := portee * rng.randfn(-0.045, 0.05 if gros else 0.07)
		var p := (x * cos(a) + y * sin(a)) * d + _axe * h
		var t := portee * (rng.randf_range(0.007, 0.020) if gros else 0.0012 + 0.0055 * pow(rng.randf(), 3.0))
		if rl > 0.0 and p.distance_to(lune) < rl + t * 3.0: continue
		if gros and p.normalized().dot(v) > 0.955: continue      # rien d énorme juste devant la planète
		var b := Basis.from_euler(Vector3(rng.randf(), rng.randf(), rng.randf()) * TAU)
		b = b * Basis.from_scale(Vector3(rng.randf_range(0.75, 1.35), rng.randf_range(0.65, 1.0), rng.randf_range(0.8, 1.2)) * t)
		places[i % FORMES].append(Transform3D(b, p))
	for i in FORMES:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = _formes[i]
		mm.instance_count = places[i].size()
		for j in places[i].size(): mm.set_instance_transform(j, places[i][j])
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = mm
		mi.material_override = _roche
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_essaim.add_child(mi)

static func _modeles() -> void:
	_roche = StandardMaterial3D.new()
	_roche.albedo_texture = load(Mars.SOL_LUNE + "rocaille_couleur.webp")
	_roche.normal_enabled = true
	_roche.normal_texture = load(Mars.SOL_LUNE + "rocaille_relief.webp")
	_roche.normal_scale = 1.6
	_roche.uv1_triplanar = true
	_roche.uv1_scale = Vector3.ONE * 0.55
	_roche.roughness = 1.0
	_roche.metallic_specular = 0.1
	_roche.disable_fog = true
	_roche.disable_ambient_light = true      # dans le vide, le côté à l ombre est noir
	for k in FORMES: _formes.append(forme(k, 40))

# les mêmes formes servent aux astéroïdes entre lesquels on vole (ChampAsteroides), plus ou moins fines
static var _bruits: Array[FastNoiseLite] = []
static var _crat := []
static func _graines() -> void:
	for k in FORMES:
		var no := FastNoiseLite.new()
		no.seed = 40 + k
		no.frequency = 0.55
		no.fractal_octaves = 3
		no.fractal_gain = 0.38
		_bruits.append(no)
		var cr := []      # cratères : direction, largeur
		var rng := RandomNumberGenerator.new()
		rng.seed = 90 + k
		for i in 22: cr.append([Vector3(rng.randfn(), rng.randfn(), rng.randfn()).normalized(), lerpf(0.09, 0.40, pow(rng.randf(), 1.8))])
		_crat.append(cr)

# distance du centre à la surface dans la direction u (1 en moyenne)
static func rayon(k: int, u: Vector3) -> float:
	if _bruits.is_empty(): _graines()
	var no := _bruits[k]
	# un gros galet : deux ou trois bosses larges, une surface à peine ondulée, des cratères en cuvette au bord arrondi
	var r := 1.0 + no.get_noise_3dv(u * 1.05) * 0.36 + no.get_noise_3dv(u * 4.2 + Vector3.ONE * 5.0) * 0.035
	for c: Array in _crat[k]:
		var e: float = u.distance_to(c[0]) / float(c[1])
		if e < 1.7: r += float(c[1]) * (-0.17 * (1.0 - smoothstep(0.0, 1.0, e)) + 0.045 * exp(-pow((e - 1.05) * 3.6, 2.0)))
	return r

static func forme(k: int, seg: int) -> ArrayMesh:
	var sm := SphereMesh.new()
	sm.radius = 1.0
	sm.height = 2.0
	sm.radial_segments = seg
	sm.rings = seg / 2
	var ar := sm.get_mesh_arrays()
	var pts: PackedVector3Array = ar[Mesh.ARRAY_VERTEX]
	for i in pts.size():
		var u := pts[i].normalized()
		pts[i] = u * rayon(k, u)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var ix: PackedInt32Array = ar[Mesh.ARRAY_INDEX]
	for i in ix: st.add_vertex(pts[i])
	st.index()      # soude les bords pour un ombrage continu
	st.generate_normals()
	return st.commit()
