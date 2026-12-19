extends Node3D
# Effets visuels du tir (chargé automatiquement, nom « Fx ») : traînées de balles et impacts.

var _tracer_mat: StandardMaterial3D
var _box := BoxMesh.new()
var _mats := {}

func _mat(c: Color) -> StandardMaterial3D:
	if not _mats.has(c):
		var m: StandardMaterial3D = _tracer_mat.duplicate()
		m.albedo_color = c
		_mats[c] = m
	return _mats[c]
var items: Array = []   # [noeud, durée restante, durée totale, type, données]

func _ready() -> void:
	_tracer_mat = StandardMaterial3D.new()
	_tracer_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_tracer_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_tracer_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_box.size = Vector3.ONE

# traînée : un trait lumineux qui part du canon et file vers le point touché
func tracer(a: Vector3, b: Vector3, col: Color) -> void:
	var L := a.distance_to(b)
	if L < 0.3: return
	var m := MeshInstance3D.new()
	m.mesh = _box
	m.material_override = _mat(col * 2.5)
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(m)
	var T := minf(0.14, L / 320.0 + 0.035)
	items.append([m, T, T, "tr", [a, b, col]])

# impact : éclats (orange sur un perso, gris sur le décor)
func impact(p: Vector3, n: Vector3, flesh: bool) -> void:
	for i in 6:
		var m := MeshInstance3D.new()
		m.mesh = _box
		m.material_override = _mat(Color(1, 0.55, 0.25) * 2.0 if flesh else Color(0.85, 0.82, 0.75))
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		m.position = p + n * 0.03
		m.scale = Vector3.ONE * randf_range(0.03, 0.06)
		add_child(m)
		var v := (n + Vector3(randf_range(-.8, .8), randf_range(-.3, .9), randf_range(-.8, .8))).normalized() * randf_range(2, 5)
		items.append([m, 0.25, 0.25, "sp", [v]])

# étincelles d une couleur donnée (bouclier touché, bouclier brisé)
func spark(p: Vector3, n: Vector3, col: Color, count := 6) -> void:
	for i in count:
		var m := MeshInstance3D.new()
		m.mesh = _box
		m.material_override = _mat(col * 2.5)
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		m.position = p + n * 0.03
		m.scale = Vector3.ONE * randf_range(0.025, 0.05)
		add_child(m)
		var v := (n + Vector3(randf_range(-.9, .9), randf_range(-.5, .9), randf_range(-.9, .9))).normalized() * randf_range(2, 6)
		items.append([m, 0.3, 0.3, "sp", [v]])

func _process(dt: float) -> void:
	for i in range(items.size() - 1, -1, -1):
		var it: Array = items[i]
		var m: MeshInstance3D = it[0]
		it[1] -= dt
		if it[1] <= 0:
			m.queue_free()
			items.remove_at(i)
			continue
		var u: float = 1.0 - it[1] / it[2]
		if it[3] == "tr":
			var a: Vector3 = it[4][0]
			var b: Vector3 = it[4][1]
			var L := a.distance_to(b)
			var head := minf(L, u * L * 1.25 + 0.5)
			var tail := maxf(0.0, head - minf(5.0, L * 0.45))
			var d := (b - a) / L
			m.global_position = a + d * (head + tail) / 2
			m.global_basis = Basis.looking_at(d, Vector3.UP if absf(d.y) < 0.99 else Vector3.RIGHT) * Basis.from_scale(Vector3(0.03, 0.03, maxf(0.01, head - tail)))
		else:
			var v: Vector3 = it[4][0]
			v.y -= 12 * dt
			it[4][0] = v
			m.position += v * dt
			m.transparency = u

# débris d'une construction détruite : morceaux de bois qui tombent
func debris(p: Vector3, col: Color) -> void:
	for i in 10:
		var m := MeshInstance3D.new()
		m.mesh = _box
		var mt := StandardMaterial3D.new()
		mt.albedo_color = col * randf_range(0.6, 1.0)
		mt.albedo_color.a = 1.0
		mt.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.material_override = mt
		m.position = p + Vector3(randf_range(-1.5, 1.5), randf_range(-1, 1), randf_range(-1.5, 1.5))
		m.scale = Vector3(randf_range(.1, .5), randf_range(.05, .12), randf_range(.1, .4))
		m.rotation = Vector3(randf(), randf(), randf()) * TAU
		add_child(m)
		items.append([m, 0.8, 0.8, "sp", [Vector3(randf_range(-2, 2), randf_range(1, 4), randf_range(-2, 2))]])

# ---------------- feu, fumée, explosions (particules)
var _flame_mat: StandardMaterial3D
var _smoke_mat: StandardMaterial3D

func _pmat(add: bool) -> StandardMaterial3D:
	var g := Gradient.new()
	g.set_color(0, Color(1, 1, 1, 1))
	g.set_color(1, Color(1, 1, 1, 0))
	var tx := GradientTexture2D.new()
	tx.gradient = g
	tx.fill = GradientTexture2D.FILL_RADIAL
	tx.fill_from = Vector2(0.5, 0.5)
	tx.fill_to = Vector2(0.5, 0.0)
	tx.width = 64
	tx.height = 64
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.vertex_color_use_as_albedo = true
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD if add else BaseMaterial3D.BLEND_MODE_MIX
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.albedo_texture = tx
	return m

func _ramp(cols: Array) -> Gradient:
	var g := Gradient.new()
	g.offsets = PackedFloat32Array(range(cols.size()).map(func(i: int) -> float: return float(i) / (cols.size() - 1)))
	g.colors = PackedColorArray(cols)
	return g

func _curve(a: float, b: float) -> Curve:
	var c := Curve.new()
	c.max_value = maxf(a, b)
	c.add_point(Vector2(0, a))
	c.add_point(Vector2(1, b))
	return c

func _emitter(mat: StandardMaterial3D, size: float, amount: int, life: float) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	var q := QuadMesh.new()
	q.size = Vector2.ONE * size
	q.material = mat
	p.mesh = q
	p.amount = amount
	p.lifetime = life
	p.local_coords = false
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF   # pas d ombres de particules (disques noirs)
	return p

# flammes + fumée qui suivent leur nœud parent (à éteindre avec extinguish)
func flames(size := 1.0) -> Node3D:
	if not _flame_mat:
		_flame_mat = _pmat(false)
		_flame_mat.render_priority = 1
		_smoke_mat = _pmat(false)
	var root := Node3D.new()
	# un feu réchauffe autour de lui (la nuit, voir Cold.is_warm)
	root.add_to_group("fires")
	root.set_meta("warm_r", 2.5 + 2.0 * size)
	var s := _emitter(_smoke_mat, 1.1 * size, 22, 2.2)
	s.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	s.emission_sphere_radius = 0.3 * size
	s.position.y = 0.7 * size
	s.direction = Vector3.UP
	s.spread = 20.0
	s.gravity = Vector3(0, 1.6, 0)
	s.initial_velocity_min = 0.6
	s.initial_velocity_max = 1.4
	s.scale_amount_curve = _curve(0.5, 1.8)
	s.color_ramp = _ramp([Color(0.12, 0.11, 0.1, 0.0), Color(0.14, 0.13, 0.12, 0.55), Color(0.24, 0.22, 0.2, 0.4), Color(0.32, 0.29, 0.26, 0.0)])
	root.add_child(s)
	var f := _emitter(_flame_mat, 0.75 * size, 34, 0.7)
	f.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	f.emission_sphere_radius = 0.35 * size
	f.direction = Vector3.UP
	f.spread = 25.0
	f.gravity = Vector3(0, 4.0, 0)
	f.initial_velocity_min = 0.4
	f.initial_velocity_max = 1.4
	f.scale_amount_curve = _curve(1.0, 0.2)
	f.color_ramp = _ramp([Color(1, 0.95, 0.7, 1), Color(1, 0.55, 0.1, 1), Color(0.9, 0.2, 0.03, 0.8), Color(0.4, 0.08, 0.02, 0.0)])
	root.add_child(f)
	var l := OmniLight3D.new()
	l.light_color = Color("ff7a2a")
	l.light_energy = 2.5 * size
	l.omni_range = 7.0 * size
	l.position.y = 0.5
	root.add_child(l)
	Sfx.attach("fire", root, -8.0 + 3.0 * size, 3.0 + 2.0 * size)
	return root

# jet d air sous un pied (deux cônes translucides emboîtés) pointant vers le bas
func jet() -> Node3D:
	var root := Node3D.new()
	for k in 2:
		var mi := MeshInstance3D.new()
		var c := CylinderMesh.new()
		c.top_radius = 0.07 if k == 0 else 0.04
		c.bottom_radius = 0.22 if k == 0 else 0.1
		c.height = 0.9 if k == 0 else 0.55
		c.radial_segments = 14
		c.rings = 1
		c.cap_top = false
		c.cap_bottom = false
		mi.mesh = c
		mi.position.y = -c.height / 2
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.blend_mode = BaseMaterial3D.BLEND_MODE_MIX if k == 0 else BaseMaterial3D.BLEND_MODE_ADD
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		m.albedo_color = Color(0.85, 0.93, 1.0, 0.28) if k == 0 else Color(0.55, 0.75, 1.0, 0.5)
		m.render_priority = k
		mi.material_override = m
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(mi)
	root.visible = false
	return root

# bouffée de poussière soulevée par un jet d air
func dust(p: Vector3) -> void:
	var dc: Color = Mars.look().dust
	if not _flame_mat:
		_flame_mat = _pmat(false)
		_flame_mat.render_priority = 1
		_smoke_mat = _pmat(false)
	var s := _emitter(_smoke_mat, 0.9, 8, 0.9)
	s.one_shot = true
	s.explosiveness = 0.9
	s.direction = Vector3.UP
	s.spread = 80.0
	s.gravity = Vector3(0, 0.6, 0)
	s.initial_velocity_min = 1.5
	s.initial_velocity_max = 3.0
	s.damping_min = 2.0
	s.damping_max = 3.0
	s.scale_amount_curve = _curve(0.5, 1.6)
	s.color_ramp = _ramp([Color(dc, 0.0), Color(dc, 0.45), Color(dc.lightened(0.15), 0.0)])
	add_child(s)
	s.global_position = p + Vector3.UP * 0.2
	s.emitting = true
	get_tree().create_timer(1.2, false).timeout.connect(s.queue_free)

# arrête les particules, laisse la fumée finir, puis supprime
func extinguish(n: Node3D, wait := 2.5) -> void:
	if not is_instance_valid(n): return
	n.remove_from_group("fires")
	for c in n.get_children():
		if c is CPUParticles3D: (c as CPUParticles3D).emitting = false
		if c is OmniLight3D: create_tween().tween_property(c, "light_energy", 0.0, 0.6)
		if c is AudioStreamPlayer3D: create_tween().tween_property(c, "volume_db", -60.0, 1.5)
	get_tree().create_timer(wait, false).timeout.connect(func() -> void:
		if is_instance_valid(n): n.queue_free())

# boule de feu instantanée + bouffée de fumée + éclair
func explosion(p: Vector3, size := 1.0) -> void:
	Sfx.at("explosion", p, 2.0 + size * 2.0, clampf(1.35 - size * 0.25, 0.7, 1.3), 10.0 + size * 8.0)
	if not _flame_mat:
		_flame_mat = _pmat(false)
		_flame_mat.render_priority = 1
		_smoke_mat = _pmat(false)
	var root := Node3D.new()
	add_child(root)
	root.global_position = p
	var f := _emitter(_flame_mat, 1.2 * size, 36, 0.55)
	f.one_shot = true
	f.explosiveness = 1.0
	f.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	f.emission_sphere_radius = 0.4 * size
	f.direction = Vector3.UP
	f.spread = 180.0
	f.gravity = Vector3(0, 2.0, 0)
	f.initial_velocity_min = 2.0 * size
	f.initial_velocity_max = 6.0 * size
	f.damping_min = 6.0
	f.damping_max = 9.0
	f.scale_amount_curve = _curve(1.0, 0.3)
	f.color_ramp = _ramp([Color(1, 1, 0.8, 1), Color(1, 0.6, 0.15, 1), Color(0.8, 0.2, 0.05, 0.0)])
	root.add_child(f)
	var s := _emitter(_smoke_mat, 1.6 * size, 18, 1.8)
	s.one_shot = true
	s.explosiveness = 0.9
	s.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	s.emission_sphere_radius = 0.6 * size
	s.spread = 180.0
	s.gravity = Vector3(0, 1.2, 0)
	s.initial_velocity_min = 1.0 * size
	s.initial_velocity_max = 2.5 * size
	s.damping_min = 2.0
	s.damping_max = 3.0
	s.scale_amount_curve = _curve(0.6, 1.8)
	s.color_ramp = _ramp([Color(0.2, 0.18, 0.16, 0.0), Color(0.18, 0.16, 0.15, 0.7), Color(0.35, 0.3, 0.27, 0.0)])
	root.add_child(s)
	f.emitting = true
	s.emitting = true
	var l := OmniLight3D.new()
	l.light_color = Color("ffb060")
	l.light_energy = 9.0 * size
	l.omni_range = 12.0 * size
	root.add_child(l)
	var tw := create_tween()
	tw.tween_property(l, "light_energy", 0.0, 0.5)
	get_tree().create_timer(2.5, false).timeout.connect(root.queue_free)
	for k in 2: impact(p, Vector3.UP, true)
