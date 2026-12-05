class_name Flash
extends Node3D
# Flamme au bout du canon : deux plans croisés + un disque face caméra, additifs, et une petite lumière.

static var _mat: StandardMaterial3D

static func _material() -> StandardMaterial3D:
	if _mat: return _mat
	var img := Image.create(128, 128, false, Image.FORMAT_RGBA8)
	for y in 128:
		for x in 128:
			var dx := (x - 63.5) / 64.0
			var dy := (y - 63.5) / 64.0
			var d := sqrt(dx * dx + dy * dy)
			var a := atan2(dy, dx)
			var star := 0.55 + 0.45 * pow(absf(cos(a * 3.0)), 6.0)
			var v := clampf(1.0 - d / star, 0.0, 1.0)
			v = v * v
			img.set_pixel(x, y, Color(1.0, 0.85 + 0.15 * v, 0.5 + 0.5 * v, v))
	_mat = StandardMaterial3D.new()
	_mat.albedo_texture = ImageTexture.create_from_image(img)
	_mat.albedo_color = Color(1.0, 0.75, 0.4)
	_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_mat.no_depth_test = false
	_mat.emission_enabled = false
	return _mat

var light: OmniLight3D
var t := 0.0

func _ready() -> void:
	var q := QuadMesh.new()
	q.size = Vector2(0.22, 0.22)
	q.material = _material()
	for r in [0.0, PI / 2]:
		var p := MeshInstance3D.new()
		p.mesh = q
		p.rotation = Vector3(0, PI / 2, r)
		p.scale = Vector3(1, 1, 1)
		p.position.z = 0.08
		p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(p)
	var front := MeshInstance3D.new()
	front.mesh = q
	front.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(front)
	light = OmniLight3D.new()
	light.light_color = Color(1.0, 0.7, 0.38)
	light.omni_range = 6.0
	light.light_energy = 0.0
	add_child(light)
	visible = false

func fire() -> void:
	t = 0.055
	visible = true
	rotation.z = randf() * TAU
	var s := 0.8 + randf() * 0.5
	for c in get_children():
		if c is MeshInstance3D: c.scale = Vector3.ONE * s

func _process(dt: float) -> void:
	if t <= 0.0: return
	t -= dt
	light.light_energy = 3.0 if t > 0 else 0.0
	if t <= 0.0: visible = false
