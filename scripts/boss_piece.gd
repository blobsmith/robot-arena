class_name BossPiece
extends StaticBody3D
# Une pièce rigide du boss, fabriquée par assets/persos/boss/source/fabrique.py ; elle tourne autour de son origine, qui est l articulation.
# Le boss regarde vers +Z, sa gauche est vers +X. Les membres pendent vers -Y ; les avant-bras sont construits le long de +Z.

const FORMES := preload("res://assets/persos/boss/formes.gd")
static var _meshes := {}         # nom -> Mesh, partagé
static var _mats := {}
static var _env := {}            # nom -> formes de collision

var boss: Boss
var lieu := ""
var fname := "Boss"
var faible := ""                 # nom du point faible ("" : simple blindage)
var _mi: MeshInstance3D
var _oeil: MeshInstance3D
var _halo: Node3D

func _init(l: String) -> void: lieu = l

func _ready() -> void:
	collision_layer = 1
	collision_mask = 0
	_mi = MeshInstance3D.new()
	add_child(_mi)
	if lieu == "coeur":
		var s := SphereMesh.new()
		s.radius = 0.756
		s.height = 1.512
		s.radial_segments = 72
		s.rings = 36
		s.material = _mat("coeur")
		_mi.mesh = s
		var cs := CollisionShape3D.new()
		var b := SphereShape3D.new()
		b.radius = 0.84      # il dépasse un peu de sa cage : c est lui qu on touche
		cs.shape = b
		add_child(cs)
		return
	if _meshes.is_empty():
		var n := (load("res://assets/persos/boss/goliath.glb") as PackedScene).instantiate()
		for mi: MeshInstance3D in n.find_children("*", "MeshInstance3D", true, false): _meshes[String(mi.name)] = mi.mesh
		n.free()
	_mi.mesh = _meshes[lieu]
	if lieu == "tete":      # l œil : une petite braise ronde, comme le cœur
		var o := MeshInstance3D.new()
		var s := SphereMesh.new()
		s.radius = 0.15
		s.height = 0.3
		s.material = _mat("oeil")
		o.mesh = s
		o.position = Vector3(0, 0.43, 0.60)
		o.scale.z = 0.8
		add_child(o)
		_oeil = o
		_halo = Node3D.new()      # le rouge déborde dans la visière
		add_child(_halo)
		var hm := MeshInstance3D.new()
		var q := QuadMesh.new()
		q.size = Vector2(1.0, 0.86)
		q.material = _mat("halo")
		hm.mesh = q
		hm.position = Vector3(0, 0.42, 0.765)
		hm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_halo.add_child(hm)
		var li := OmniLight3D.new()
		li.light_color = Color(1.0, 0.07, 0.035)
		li.light_energy = 0.7
		li.omni_range = 0.8
		li.position = Vector3(0, 0.42, 0.86)
		_halo.add_child(li)
	_mi.material_override = _mat("blindage")
	if lieu == "cheminee":      # point faible : un peu plus large que la pièce, pour qu on le touche d en bas
		var cs := CollisionShape3D.new()
		var b := CylinderShape3D.new()
		b.radius = 0.50
		b.height = 1.10
		cs.shape = b
		cs.position = Vector3(0, 0.52, 0)
		add_child(cs)
		return
	if not _env.has(lieu):
		_env[lieu] = []
		for l: Array in FORMES.F[lieu]:
			var pts := PackedVector3Array()
			for i in range(0, l.size(), 3): pts.append(Vector3(l[i], l[i + 1], l[i + 2]))
			var c := ConvexPolygonShape3D.new()
			c.points = pts
			_env[lieu].append(c)
	for c: Shape3D in _env[lieu]:
		var cs := CollisionShape3D.new()
		cs.shape = c
		add_child(cs)

func hurt(d: int, by: Fighter) -> void: boss.touche(self, d, by)
func take_damage(_d: float, _m := false) -> void: pass
func reel(d: int) -> int: return boss.compte(self, d)      # les dégâts vraiment faits (affichés par la visée)

func eteint() -> void:      # détruit : plus rien ne brille
	if lieu == "coeur": return
	if _oeil: _oeil.material_override = _mat("noir")
	if _halo: _halo.visible = false
	_mi.set_instance_shader_parameter("feu", 0.0)

func flash(v: float) -> void:
	_mi.set_instance_shader_parameter("touche", v)

static func _mat(k: String) -> Material:
	if not _mats.has(k): _mats[k] = _fait_mat(k)
	return _mats[k]

static func _fait_mat(k: String) -> Material:
	match k:
		"blindage":
			var g := ShaderMaterial.new()
			g.shader = load("res://shaders/goliath.gdshader")
			BuildingSkin.fines(g)
			for e: String in ["couleur", "relief", "matiere", "lumieres"]: g.set_shader_parameter(e, load("res://assets/persos/boss/goliath_%s.png" % e))
			return g
		"halo":
			var h := ShaderMaterial.new()
			h.shader = load("res://shaders/oeil_halo.gdshader")
			return h
		"coeur", "oeil":
			if k == "oeil":
				var o := ShaderMaterial.new()
				o.shader = load("res://shaders/oeil_diffus.gdshader")
				return o
			BuildingSkin._make_noise()
			var c := ShaderMaterial.new()
			c.shader = load("res://shaders/coeur_verre.gdshader")
			c.set_shader_parameter("bruit", BuildingSkin._noise)
			return c
	var s := StandardMaterial3D.new()
	s.albedo_color = Color(0.012, 0.011, 0.011)
	s.roughness = 0.9
	return s

# le cœur bat : la lumière dans le verre suit
func pouls(v: float) -> void: _mi.set_instance_shader_parameter("pouls", v)
