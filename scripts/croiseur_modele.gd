class_name CroiseurModele
extends Node3D
# Le croiseur ennemi RAVAGER (250 m) en deux modules qui s emboîtent : nez vers -Z, dessus +Y, joint des modules en Z = 0.
#   avant : la mâchoire, deux tourelles dessus, deux dessous, les deux générateurs de bouclier
#   arriere : la troisième tourelle, le hangar, la tour, les ailes, les quatre réacteurs
# Le modèle vient de assets/croiseur/source (python fabrique.py).

const FICHIER := "res://assets/croiseur/croiseur.glb"
# tourelles : [module, position, grandeur, retournée]
const TOURELLES := [["avant", Vector3(0, 11.5, -38.3), 1.0, false], ["avant", Vector3(0, 11.6, -10.0), 1.0, false],
	["arriere", Vector3(0, 15.9, 17.5), 1.0, false],
	["avant", Vector3(16.6, -11.4, -37.0), 0.72, true], ["avant", Vector3(-16.6, -11.4, -37.0), 0.72, true]]
const PIVOT := Vector3(0, 3.6, -3.4)            # articulation des canons dans la tourelle
const REACTEURS := [Vector3(12.4, 7.4, 117), Vector3(-12.4, 7.4, 117), Vector3(12.4, -6.6, 117), Vector3(-12.4, -6.6, 117)]
static var _mats := {}
static var _formes := {}
var avant := Node3D.new()
var arriere := Node3D.new()
var generateurs: Array[MeshInstance3D] = []
var tourelles: Array[Node3D] = []               # chacune a les enfants « corps » (tourne) et « corps/canons » (se lève)

static func matiere(n: String) -> Material:
	if _mats.has(n): return _mats[n]
	BuildingSkin._make_noise()
	var m: Material
	if n in ["lampe", "fenetre"]:
		var s := StandardMaterial3D.new()
		s.albedo_color = Color(0.03, 0.01, 0.01)
		s.emission_enabled = true
		s.emission = Color(1.0, 0.012, 0.008) if n == "lampe" else Color(1.0, 0.16, 0.035)
		s.emission_energy_multiplier = 1.9 if n == "lampe" else 1.2
		s.roughness = 0.35
		m = s
	elif n == "feu":
		var s := ShaderMaterial.new()
		s.shader = load("res://shaders/croiseur_feu.gdshader")
		s.set_shader_parameter("bruit", BuildingSkin._noise)
		m = s
	else:
		var s := ShaderMaterial.new()
		s.shader = load("res://shaders/croiseur.gdshader")
		var d: Dictionary = {"coque": [Color("55534f"), 0.45, 0.58, 0.55, Vector2(11.0, 5.6)], "rouge": [Color("605e5a"), 0.45, 0.58, 0.55, Vector2(8.0, 5.0)], "meca": [Color("454341"), 0.60, 0.52, 0.55, Vector2(3.0, 1.7)],
			"acier": [Color("66635f"), 0.80, 0.42, 0.45, Vector2(5.0, 9.0)], "noir": [Color("191817"), 0.4, 0.75, 0.3, Vector2(2.4, 1.2)], "sol": [Color("4c4946"), 0.45, 0.6, 0.6, Vector2(4.0, 4.0)]}
		var v: Array = d[n]
		s.set_shader_parameter("teinte", v[0])
		s.set_shader_parameter("metal", v[1])
		s.set_shader_parameter("rugosite", v[2])
		s.set_shader_parameter("usure", v[3])
		s.set_shader_parameter("taille", v[4])
		s.set_shader_parameter("peint", (1.0 if n == "coque" else (2.0 if n == "rouge" else 0.0)))
		s.set_shader_parameter("bandes", 1.0 if n == "sol" else 0.0)
		s.set_shader_parameter("peinture", load("res://assets/croiseur/peinture.png"))
		s.set_shader_parameter("bruit", BuildingSkin._noise)
		s.set_shader_parameter("grain", load("res://assets/matieres/grain.png"))
		s.set_shader_parameter("metal_n", load("res://assets/matieres/metal_n.png"))
		m = s
	_mats[n] = m
	return m

static func forme(n: String) -> MeshInstance3D:
	if _formes.is_empty():
		var s := (load(FICHIER) as PackedScene).instantiate()
		for mi: MeshInstance3D in s.find_children("*", "MeshInstance3D", true, false): _formes[String(mi.name)] = mi.mesh
		s.free()
	var r := MeshInstance3D.new()
	r.mesh = _formes[n]
	for i in r.mesh.get_surface_count():
		var nm: String = r.mesh.surface_get_material(i).resource_name
		# les tourelles et les boules n ont pas la peinture rouge de la coque
		r.set_surface_override_material(i, _uni() if nm == "coque" and n not in ["avant", "arriere"] else matiere(nm))
	return r

static func _uni() -> Material:
	if not _mats.has("uni"):
		var m := matiere("coque").duplicate() as ShaderMaterial
		m.set_shader_parameter("peint", 0.0)
		m.set_shader_parameter("teinte", Color("595753"))
		m.set_shader_parameter("taille", Vector2(5.2, 3.0))
		_mats["uni"] = m
	return _mats["uni"]

func _init() -> void:
	avant.name = "avant"
	arriere.name = "arriere"
	add_child(avant)
	add_child(arriere)
	avant.add_child(forme("avant"))
	arriere.add_child(forme("arriere"))
	for s: float in [1.0, -1.0]:
		var g := forme("generateur")
		g.scale.x = s
		avant.add_child(g)
		_lampe(g, Vector3(33.5, 0, -12.7), Color(1.0, 0.12, 0.07), 9.0, 26.0)
		for z: float in [14.5, 29.5]: _lampe(arriere, Vector3(s * 17.0, 2.6, z), Color(1.0, 0.16, 0.07), 26.0, 21.0)      # le hangar baigne dans le rouge
		generateurs.append(g)
	for t: Array in TOURELLES:
		var n := forme("socle")
		var c := forme("corps")
		var k := forme("canons")
		c.name = "corps"
		k.name = "canons"
		n.add_child(c)
		c.add_child(k)
		n.position = t[1]
		n.scale = Vector3.ONE * float(t[2])
		if t[3]: n.rotation.z = PI
		(avant if t[0] == "avant" else arriere).add_child(n)
		tourelles.append(n)

func _lampe(sur: Node3D, p: Vector3, c: Color, force: float, portee: float) -> OmniLight3D:
	var o := OmniLight3D.new()
	o.light_color = c
	o.light_energy = force
	o.omni_range = portee
	o.position = p
	sur.add_child(o)
	return o

# 0 : emboîtés ; sinon distance en mètres entre les deux modules
func ecarte(d: float) -> void:
	avant.position.z = -d * 0.5
	arriere.position.z = d * 0.5
