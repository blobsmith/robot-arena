class_name Flash
extends Node3D
# Flamme au bout du canon : étoile face caméra + langue de feu dans l axe du tir, éclair de lumière et fumée.
# « force » règle tout d un coup (voir Weapons.FEU) : 0,7 pour un pistolet, 1,9 pour le minigun.

static var _mats: Array[ShaderMaterial] = []
static var _langue: ArrayMesh

static func _prepare() -> void:
	if _mats.size(): return
	var nt := NoiseTexture2D.new()
	nt.width = 128
	nt.height = 128
	nt.seamless = true
	var fn := FastNoiseLite.new()
	fn.frequency = 0.045
	nt.noise = fn
	for i in 2:
		var m := ShaderMaterial.new()
		m.shader = load("res://shaders/muzzle.gdshader")
		m.set_shader_parameter("mode", i)
		m.set_shader_parameter("bruit", nt)
		m.render_priority = 2
		_mats.append(m)
	# deux plans croisés, de la bouche (z = 0) vers l avant (z = 1)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for k in 3:
		var d := Vector3.RIGHT.rotated(Vector3.BACK, PI * k / 3.0) * 0.22
		for v: Array in [[0, -1], [1, -1], [1, 1], [0, -1], [1, 1], [0, 1]]:
			st.set_uv(Vector2(v[0], (v[1] + 1) * 0.5))
			st.add_vertex(Vector3(0, 0, v[0]) + d * float(v[1]))
	_langue = st.commit()

var force := 1.0
var rafale := false       # minigun : la flamme tient presque jusqu au coup suivant
var light: OmniLight3D
var t := 0.0
var _dur := 0.07
var _etoile: MeshInstance3D
var _feu: MeshInstance3D

func _ready() -> void:
	_prepare()
	var q := QuadMesh.new()
	q.size = Vector2.ONE
	_etoile = _piece(q, 0)
	_etoile.extra_cull_margin = 2.0
	_feu = _piece(_langue, 1)
	light = OmniLight3D.new()
	light.light_color = Color(1.0, 0.66, 0.32)
	light.omni_range = 7.0 + 4.0 * force
	light.omni_attenuation = 1.2
	light.position.z = 0.35
	light.visible = false
	add_child(light)

func _piece(m: Mesh, i: int) -> MeshInstance3D:
	var p := MeshInstance3D.new()
	p.mesh = m
	p.material_override = _mats[i]
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.visible = false
	add_child(p)
	return p

func fire() -> void:
	t = _dur
	rotation.z = randf() * TAU
	_dur = 0.11 if rafale else 0.075
	var h := randf()
	_etoile.set_instance_shader_parameter("etat", Vector4(1.0, h, force * randf_range(0.85, 1.2), 0))
	_feu.set_instance_shader_parameter("etat", Vector4(1.0, h, 1.0, 0))
	_feu.scale = Vector3(force, force, force * randf_range(0.75, 1.25))
	_etoile.visible = true
	_feu.visible = true
	light.visible = true
	light.light_energy = 9.0 * force
	Fx.muzzle_smoke(global_position, global_basis.z.normalized(), force)

func _process(dt: float) -> void:
	if t <= 0.0: return
	t -= dt
	var k := clampf(t / _dur, 0.0, 1.0)
	light.light_energy = 9.0 * force * (k if rafale else k * k)
	if rafale:               # entre deux coups la flamme se rétracte au lieu de s éteindre
		_feu.scale.z = force * (0.35 + 0.75 * k)
		_etoile.set_instance_shader_parameter("etat", Vector4(0.35 + 0.65 * k, rotation.z, force * (0.45 + 0.6 * k), 0))
	if t < _dur * (0.12 if rafale else 0.35):      # la flamme disparaît avant la lumière
		_etoile.visible = false
		_feu.visible = false
	if t <= 0.0: light.visible = false
