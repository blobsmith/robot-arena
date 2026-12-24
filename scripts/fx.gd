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

	_ruban = PlaneMesh.new()
	_ruban.size = Vector2.ONE
	_ruban.subdivide_depth = 10
	_balle_mat = ShaderMaterial.new()
	_balle_mat.shader = load("res://shaders/tracer.gdshader")
	_balle_mat.render_priority = 1

# ---------------- balles
# Une balle = un ruban lumineux (shader tracer) + une lumière qui voyage avec elle et éclate à l impact.
const VITESSE := 300.0                    # m/s à l écran (le tir touche tout de suite, seul le dessin voyage)
const SILLAGE := 0.32                     # durée du sillage après l arrivée
const MAX_LUMIERES := [6, 10, 16]         # lumières de balles en même temps : Bas, Moyen, Élevé
var _ruban: PlaneMesh
var _balle_mat: ShaderMaterial
var _libres: Array[MeshInstance3D] = []
var balles: Array = []                    # [ruban, départ, direction, longueur, temps, trajet, force, couleur, lumière]
var _lampes: Array[OmniLight3D] = []
var _prises := {}                         # lumière -> balle qui l utilise

var poussiere := 1.0      # clarté de la poussière : plus sombre sous terre (voir MissionBase)

func trajet(L: float) -> float:
	return 0.02 + L / VITESSE

# force : 1 = fusil d assaut (voir Weapons.FEU) ; joueur : ses balles passent avant les autres pour la lumière
func tracer(a: Vector3, b: Vector3, col: Color, force := 1.0, eclaire := true, joueur := false) -> void:
	var L := a.distance_to(b)
	if L < 0.3: return
	var m: MeshInstance3D
	if _libres.size(): m = _libres.pop_back()
	else:
		m = MeshInstance3D.new()
		m.mesh = _ruban
		m.material_override = _balle_mat
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(m)
	var d := (b - a) / L
	m.global_transform = Transform3D(Basis.looking_at(d, Vector3.UP if absf(d.y) < 0.99 else Vector3.RIGHT, true), a)
	m.custom_aabb = AABB(Vector3(-2, -2, 0), Vector3(4, 4, L))
	m.set_instance_shader_parameter("teinte", col)
	m.set_instance_shader_parameter("taille", Vector2(L, 0.13 + 0.09 * force))
	m.set_instance_shader_parameter("etat", Vector4(0.5, 0, 1, 0))
	m.visible = true
	var bl := [m, a, d, L, 0.0, trajet(L), force, col, null]
	if eclaire: bl[8] = _lampe(a, b, joueur, bl)
	balles.append(bl)

func _lampe(a: Vector3, b: Vector3, joueur: bool, bl: Array) -> OmniLight3D:
	var cam := get_viewport().get_camera_3d()
	if cam and Geometry3D.get_closest_point_to_segment(cam.global_position, a, b).distance_to(cam.global_position) > 70.0: return null
	var l: OmniLight3D
	for x in _lampes:
		if not _prises.has(x):
			l = x
			break
	if l == null and _lampes.size() < MAX_LUMIERES[Settings.quality]:
		l = OmniLight3D.new()
		l.omni_attenuation = 1.1
		l.light_specular = 0.6
		add_child(l)
		_lampes.append(l)
	if l == null:
		if not joueur: return null
		l = _prises.keys()[0]             # la plus ancienne
		_prises[l][8] = null
		_prises.erase(l)
	_prises[l] = bl
	l.visible = true
	return l

func _avance_balles(dt: float) -> void:
	for i in range(balles.size() - 1, -1, -1):
		var bl: Array = balles[i]
		var m: MeshInstance3D = bl[0]
		bl[4] += dt
		var t: float = bl[4]
		var T: float = bl[5]
		var L: float = bl[3]
		var force: float = bl[6]
		var apres := t - T
		var l: OmniLight3D = bl[8]
		if apres >= SILLAGE:
			m.visible = false
			_libres.append(m)
			balles.remove_at(i)
			if l:
				l.visible = false
				_prises.erase(l)
			continue
		var tete := minf(L, t / T * L)
		var longueur := minf(6.0 + 5.0 * force, L * 0.6 + 1.0)
		var queue := maxf(0.0, t / T * L - longueur)
		var sil := 1.0 - maxf(0.0, apres) / SILLAGE
		m.set_instance_shader_parameter("etat", Vector4(tete, queue, 1.0 if queue < L else 0.0, sil * sil * minf(1.0, 0.45 + 0.4 * force)))
		if l:
			l.global_position = bl[1] + bl[2] * maxf(0.2, tete - 0.5)
			l.light_color = bl[7]
			l.omni_range = 6.5 + 3.5 * force
			# pendant le vol : pleine lumière ; à l arrivée : éclat bref puis extinction
			var e := 8.0 * force
			if apres > 0.0:
				var k := 1.0 - apres / 0.13
				e = 13.0 * force * k * k if k > 0.0 else 0.0
				if k <= 0.0:
					l.visible = false
					_prises.erase(l)
					bl[8] = null
			l.light_energy = e

# ---------------- impacts (réserve d émetteurs réutilisés : rien n est créé pendant une rafale)
const N_IMPACTS := 24
var _impacts: Array = []                  # [racine, éclair, étincelles, poussière]
var _imp := 0
var _eclats: Array = []                   # éclairs d impact allumés [quad, temps]

func _cree_impacts() -> void:
	Flash._prepare()
	var q := QuadMesh.new()
	q.size = Vector2.ONE
	var trait_m := BoxMesh.new()
	trait_m.size = Vector3(0.022, 0.26, 0.022)
	trait_m.material = _etincelle_mat()
	for i in N_IMPACTS:
		var n := Node3D.new()
		var e := MeshInstance3D.new()
		e.mesh = q
		e.material_override = Flash._mats[0]
		e.extra_cull_margin = 2.0
		e.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		e.visible = false
		n.add_child(e)
		var s := CPUParticles3D.new()
		s.mesh = trait_m
		s.amount = 12
		s.lifetime = 0.38
		s.one_shot = true
		s.emitting = false
		s.explosiveness = 1.0
		s.local_coords = false
		s.particle_flag_align_y = true
		s.spread = 52.0
		s.initial_velocity_min = 4.0
		s.initial_velocity_max = 13.0
		s.gravity = Vector3(0, -12, 0)
		s.scale_amount_min = 0.5
		s.scale_amount_curve = _curve(1.0, 0.1)
		s.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		n.add_child(s)
		var p := smoke_puffs(0.55, 7, 0.85)
		p.one_shot = true
		p.emitting = false
		p.explosiveness = 1.0      # toutes nées en même temps : une particule pas encore née s affiche en noir
		p.spread = 32.0
		p.initial_velocity_min = 1.0
		p.initial_velocity_max = 4.2
		p.damping_min = 3.0
		p.damping_max = 5.0
		n.add_child(p)
		add_child(n)
		_impacts.append([n, e, s, p])

func _etincelle_mat() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.vertex_color_use_as_albedo = true
	m.albedo_color = Color(7.0, 7.0, 7.0)
	return m

# volutes de fumée ou de poussière (réglées ensuite par celui qui les demande)
func smoke_puffs(size: float, amount: int, life: float) -> CPUParticles3D:
	if not _smoke_mat:
		_flame_mat = _pmat(false)
		_flame_mat.render_priority = 1
		_smoke_mat = _pmat(false)
	var s := _emitter(_smoke_mat, size, amount, life)
	s.gravity = Vector3(0, 0.5, 0)
	s.scale_amount_min = 0.6
	s.scale_amount_curve = _curve(0.5, 2.2)
	s.color_ramp = _ramp([Color(1.15, 1.08, 1.0, 0.26), Color(1.0, 1.0, 1.0, 0.13), Color(0.95, 0.95, 0.95, 0.0)])
	return s

# bouffée de fumée au bout du canon
const N_BOUFFEES := 20
var _bouffees: Array[CPUParticles3D] = []
var _bouf := 0
func muzzle_smoke(p: Vector3, d: Vector3, force: float) -> void:
	var cam := get_viewport().get_camera_3d()
	if cam and cam.global_position.distance_to(p) > 45.0: return
	if _bouffees.is_empty():
		for i in N_BOUFFEES:
			var n := smoke_puffs(0.3, 4, 0.8)
			n.one_shot = true
			n.emitting = false
			n.explosiveness = 1.0
			n.spread = 16.0
			n.initial_velocity_min = 0.8
			n.damping_min = 1.5
			n.damping_max = 2.5
			add_child(n)
			_bouffees.append(n)
	var s := _bouffees[_bouf]
	_bouf = (_bouf + 1) % N_BOUFFEES
	s.global_position = p + d * 0.1
	s.direction = d + Vector3.UP * 0.25
	s.initial_velocity_max = 1.5 + 2.0 * force
	s.scale_amount_max = 0.7 + 0.6 * force
	s.restart()

# impact : éclair, gerbe d étincelles, et nuage de poussière du sol (sauf sur un robot) ; force comme pour tracer
func impact(p: Vector3, n: Vector3, flesh: bool, force := 1.0, retard := 0.0) -> void:
	if retard > 0.03:      # la balle dessinée n est pas encore arrivée
		get_tree().create_timer(retard, false).timeout.connect(impact.bind(p, n, flesh, force))
		return
	if _impacts.is_empty(): _cree_impacts()
	var im: Array = _impacts[_imp]
	_imp = (_imp + 1) % N_IMPACTS
	(im[0] as Node3D).global_position = p + n * 0.06
	var e: MeshInstance3D = im[1]
	var tl := (0.75 if flesh else 0.55) * sqrt(force) * randf_range(0.85, 1.2)
	e.set_instance_shader_parameter("etat", Vector4(1.0, randf(), tl, 0))
	e.visible = true
	_eclats.append([e, 0.055])
	var s: CPUParticles3D = im[2]
	s.direction = n
	s.color = Color(1.0, 0.5, 0.16) if flesh else Color(1.0, 0.72, 0.38)
	s.initial_velocity_max = 9.0 + 5.0 * force
	s.restart()
	if not flesh:
		var d: CPUParticles3D = im[3]
		var dc: Color = Mars.look().dust * 1.45 * poussiere
		dc.a = 1.0
		d.direction = n
		d.color_ramp = _ramp([Color(dc, 0.55), Color(dc.lightened(0.1), 0.3), Color(dc, 0.0)])
		d.initial_velocity_max = 2.5 + 2.5 * force
		d.scale_amount_max = 0.8 + 0.5 * force
		d.restart()

# ---------------- douilles : laiton qui saute sur le côté et rebondit hors de vue
var _douille: CylinderMesh
func casing(p: Vector3, cote: Vector3, force := 1.0) -> void:
	if _douille == null:
		_douille = CylinderMesh.new()
		_douille.top_radius = 0.012
		_douille.bottom_radius = 0.016
		_douille.height = 0.085
		_douille.radial_segments = 6
		_douille.rings = 1
		var mt := StandardMaterial3D.new()
		mt.albedo_color = Color(0.95, 0.68, 0.25)
		mt.metallic = 0.5
		mt.roughness = 0.35
		mt.emission_enabled = true
		mt.emission = Color(1.0, 0.45, 0.1)
		mt.emission_energy_multiplier = 0.5
		_douille.material = mt
	var m := MeshInstance3D.new()
	m.mesh = _douille
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	m.scale = Vector3.ONE * (0.8 + 0.35 * force)
	add_child(m)
	m.global_position = p
	m.rotation = Vector3(randf(), randf(), randf()) * TAU
	var v := cote * randf_range(2.0, 3.4) + Vector3(randf_range(-.4, .4), randf_range(1.6, 2.8), randf_range(-.4, .4))
	items.append([m, 0.7, 0.7, "do", [v]])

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
	_avance_balles(dt)
	for i in range(_eclats.size() - 1, -1, -1):
		_eclats[i][1] -= dt
		if _eclats[i][1] <= 0.0:
			(_eclats[i][0] as Node3D).visible = false
			_eclats.remove_at(i)
	for i in range(items.size() - 1, -1, -1):
		var it: Array = items[i]
		var m: MeshInstance3D = it[0]
		it[1] -= dt
		if it[1] <= 0:
			m.queue_free()
			items.remove_at(i)
			continue
		var u: float = 1.0 - it[1] / it[2]
		if it[3] == "do":
			var vd: Vector3 = it[4][0]
			vd.y -= 12.0 * dt
			it[4][0] = vd
			m.position += vd * dt
			m.rotate_x(dt * 17.0)
			m.rotate_y(dt * 11.0)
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
	# à la toute première image, les particules pas encore calculées seraient dessinées en noir : invisibles jusque-là
	p.transparency = 1.0
	p.tree_entered.connect(_montre.bind(p), CONNECT_ONE_SHOT)
	return p

func _montre(p: CPUParticles3D) -> void:
	for i in 4: await get_tree().process_frame
	if is_instance_valid(p): p.transparency = 0.0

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
