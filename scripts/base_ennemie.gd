class_name BaseEnnemie
extends Node3D
# La base ennemie creusée dans un astéroïde (mission 3, à pied). La roche est un modèle fabriqué par assets/base/source/roche.py ;
# les machines, ponts, portes et lampes de chaque endroit sont construits par BaseSalle.
# Repère : le sol de l aire d atterrissage est à y = 0, l espace vers +Z, on s enfonce vers -Z.

# le plan, le même que dans roche.py : le sol au milieu de chaque galerie
const G1 := [Vector3(0, 0, -18), Vector3(-12, 0, -44), Vector3(-10, 0, -66), Vector3(4, 0, -84), Vector3(7, 0, -104)]
const G2 := [Vector3(12, 0, -154), Vector3(28, -1, -178), Vector3(30, -2, -198), Vector3(16, -3, -218), Vector3(0, -4, -244)]
const G3 := [Vector3(-30, -4, -272), Vector3(-50, -4, -256), Vector3(-57, -3, -218), Vector3(-46, -1, -186), Vector3(-34, 0, -164), Vector3(-14, 0, -150)]
const ARENE := Vector3(0, -4, -278)
const MINE := Vector3(8, 0, -129)
const CARREFOUR := Vector3(30, -2, -198)

var roche: Node3D
var mat: ShaderMaterial
var fusion: ShaderMaterial
var salles := {}                      # nom -> BaseSalle
var battants: Array[BaseSalle] = []
var coulee := BaseSalle.COULEE: set = _coulee      # hauteur du minerai en fusion
var _nappe: MeshInstance3D
var ouvre := 0.0: set = _ouvre        # la grande porte du boss : 0 fermée, 1 ouverte

func _ready() -> void:
	BuildingSkin._make_noise()
	mat = ShaderMaterial.new()
	mat.shader = load("res://shaders/caverne.gdshader")
	mat.set_shader_parameter("couleur", load(Mars.SOL_LUNE + "rocaille_couleur.webp"))
	mat.set_shader_parameter("relief", load(Mars.SOL_LUNE + "rocaille_relief.webp"))
	mat.set_shader_parameter("bruit", BuildingSkin._noise)
	roche = (load("res://assets/base/roche.glb") as PackedScene).instantiate()
	add_child(roche)
	for mi: MeshInstance3D in roche.find_children("*", "MeshInstance3D", true, false):
		mi.material_override = mat
		var b := StaticBody3D.new()
		var cs := CollisionShape3D.new()
		cs.shape = mi.mesh.create_trimesh_shape()
		b.add_child(cs)
		mi.add_child(b)
	for l: String in ["aire", "g1", "mine", "g2", "carrefour", "arene", "g3", "foreuse"]: _salle(l)
	(salles.foreuse as BaseSalle).position = MINE
	(salles.foreuse as BaseSalle).foreuse = salles.foreuse
	for i in 2:
		var b := BaseSalle.new("battant")
		b.position = Vector3(0, -4.0, -314.4)
		b.rotation.y = PI * i
		add_child(b)
		battants.append(b)
	# le minerai en fusion au fond du gouffre
	var mi := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(90, 26)
	mi.mesh = pm
	fusion = ShaderMaterial.new()
	fusion.shader = load("res://shaders/fusion.gdshader")
	fusion.set_shader_parameter("bruit", BuildingSkin._noise)
	mi.material_override = fusion
	mi.position = Vector3(MINE.x, BaseSalle.COULEE, MINE.z)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	_nappe = mi

func _coulee(v: float) -> void:
	coulee = v
	_nappe.position.y = v

func alerte(oui: bool) -> void:
	for s: BaseSalle in salles.values(): s.alerte(oui)

func _salle(l: String) -> void:
	var s := BaseSalle.new(l)
	salles[l] = s
	add_child(s)

func _ouvre(v: float) -> void:
	ouvre = v
	for i in battants.size(): battants[i].position.x = (6.7 if i == 0 else -6.7) * v

func porte(nom: String) -> SlideDoor:
	for s: BaseSalle in salles.values():
		if s.portes.has(nom): return s.portes[nom]
	return null

# on ne garde que ce qui peut se voir d ici : les galeries tournent, la roche cache le reste
# carte de navigation des robots, calculée au chargement (portes ouvertes)
func navigation() -> void:
	var r := NavigationRegion3D.new()
	add_child(r)
	r.navigation_mesh = calcule_navigation()

func calcule_navigation() -> NavigationMesh:
	ouvre = 1.0
	for s: BaseSalle in salles.values():
		for d: SlideDoor in s.portes.values(): d.set_open(true, true)
	var nm := NavigationMesh.new()
	nm.geometry_parsed_geometry_type = NavigationMesh.PARSED_GEOMETRY_STATIC_COLLIDERS
	nm.geometry_collision_mask = 1
	nm.agent_radius = 0.75
	nm.agent_height = 3.0
	nm.agent_max_climb = 0.5
	nm.agent_max_slope = 42.0
	nm.region_min_size = 40.0
	nm.filter_baking_aabb = AABB(Vector3(-66, -5.5, -326), Vector3(114, 11, 374))
	var src := NavigationMeshSourceGeometryData3D.new()
	NavigationServer3D.parse_source_geometry_data(nm, src, self)
	NavigationServer3D.bake_from_source_geometry_data(nm, src)
	for s: BaseSalle in salles.values():
		for d: SlideDoor in s.portes.values(): d.set_open(false, true)
	ouvre = 0.0
	return nm

const VUES := {"aire": ["aire", "g1"], "g1": ["aire", "g1", "mine", "foreuse"], "mine": ["g1", "mine", "foreuse", "g2", "g3"],
	"g2": ["mine", "foreuse", "g2", "carrefour", "arene"], "carrefour": ["g2", "carrefour"], "arene": ["g2", "arene", "g3"], "g3": ["arene", "g3", "mine", "foreuse"]}
func lieu(p: Vector3) -> String:
	if p.z > -20.0: return "aire"
	if p.z > -98.0: return "g1"
	if p.x < -24.0 and p.z < -150.0 and p.z > -262.0: return "g3"
	if p.z > -160.0: return "mine"
	if Vector2(p.x - CARREFOUR.x, p.z - CARREFOUR.z).length() < 13.0: return "carrefour"
	return "g2" if p.z > -242.0 else "arene"

func montre(p: Vector3) -> void:
	var l: Array = VUES[lieu(p)]
	for k: String in salles: (salles[k] as BaseSalle).visible = l.has(k)

# lumière générale : presque rien, un peu de poussière chaude dans l air
func ambiance(env: Environment) -> void:
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("a59a94")
	env.ambient_light_energy = 0.22
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_EXPONENTIAL
	env.fog_light_color = Color("5a3d2a")
	env.fog_light_energy = 0.5
	env.fog_density = 0.0045
	env.fog_sky_affect = 0.0

# les métaux reflètent l endroit où l on est (le projet n admet qu une sonde à la fois)
const SONDES := {"aire": [Vector3(0, 8, 6), Vector3(60, 36, 80)], "g1": [Vector3(-9, 3, -56), Vector3(60, 24, 96)], "mine": [Vector3(4, 9, -118), Vector3(84, 40, 84)],
	"g2": [Vector3(20, 1, -170), Vector3(60, 24, 120)], "carrefour": [Vector3(30, 3, -192), Vector3(40, 24, 40)], "arene": [Vector3(4, 5, -272), Vector3(96, 58, 100)], "g3": [Vector3(-54, 0, -212), Vector3(70, 24, 120)]}
var _sonde: ReflectionProbe
var _ou := ""
func reflets(p: Vector3, force := false) -> void:
	var l := lieu(p)
	if l == _ou and not force: return
	_ou = l
	if _sonde == null:
		_sonde = ReflectionProbe.new()
		_sonde.interior = true
		_sonde.ambient_mode = ReflectionProbe.AMBIENT_DISABLED
		_sonde.max_distance = 80.0
		add_child(_sonde)
	_sonde.size = SONDES[l][1]
	_sonde.position = (SONDES[l][0] as Vector3) + Vector3.UP * randf() * 0.02      # la bouger la fait se refaire
