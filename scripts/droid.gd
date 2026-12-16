class_name Droid
extends CharacterBody3D
# Droïde d'entretien martien (création originale, élément de décor) :
# petit châssis bas à 6 roues, mât télescopique avec une tête-caméra à deux objectifs ambre,
# panneau solaire replié sur le dos, bras outil à l'avant, antenne avec voyant clignotant.
# Il roule tranquillement d'un point à l'autre dans la base, scanne les alentours et tourne
# la tête vers le joueur quand il passe près de lui. Si on lui tire dessus : étincelles et petit bond ;
# trop de dégâts : il explose, prend feu et reste en épave carbonisée.

const GRAV := 22.0
const SPEED := 1.3
const WHEEL_R := 0.17

var home := Vector3.ZERO
var roam := 24.0
var target := Vector3.ZERO
var heading := 0.0
var stuck_t := 0.0
var pause_t := 0.0
var t := 0.0
var wheels: Array[Node3D] = []
var head: Node3D
var mast: Node3D
var beacon: MeshInstance3D
var beacon_mat: StandardMaterial3D
var body: Node3D
var hop := 0.0
const HP := 80
var hp := HP
var dead := false
var fire: Node3D
var mats: Array[StandardMaterial3D] = []

func _mat(c: Color, rough := 0.6, metal := 0.0, emit := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	mats.append(m)
	m.albedo_color = c
	m.roughness = rough
	m.metallic = metal
	if emit > 0:
		m.emission_enabled = true
		m.emission = c
		m.emission_energy_multiplier = emit
	return m

func _part(parent: Node3D, mesh: Mesh, mat: Material, pos: Vector3, rot := Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	mi.rotation = rot
	parent.add_child(mi)
	return mi

func _box(x: float, y: float, z: float) -> BoxMesh:
	var b := BoxMesh.new()
	b.size = Vector3(x, y, z)
	return b

func _cyl(r: float, h: float, seg := 16) -> CylinderMesh:
	var c := CylinderMesh.new()
	c.top_radius = r
	c.bottom_radius = r
	c.height = h
	c.radial_segments = seg
	return c

func _ready() -> void:
	collision_layer = 1
	collision_mask = 1
	floor_snap_length = 0.5
	floor_max_angle = deg_to_rad(40)
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(0.95, 0.75, 1.15)
	cs.shape = bs
	cs.position.y = 0.42
	add_child(cs)

	var paint := _mat(Color("e9e4d8"), 0.45, 0.1)          # blanc cassé poussiéreux
	var stripe := _mat(Color("2f8f8a"), 0.4, 0.2)          # bande bleu-vert
	var dark := _mat(Color("2b2d31"), 0.5, 0.7)
	var steel := _mat(Color("8d9096"), 0.35, 0.85)
	var tire := _mat(Color("1c1c1e"), 0.9)
	var solar := _mat(Color("1d2a4a"), 0.2, 0.6)
	var lens := _mat(Color("ffb02e"), 0.1, 0.0, 2.2)
	body = Node3D.new()
	add_child(body)
	# châssis bas et caisson
	_part(body, _box(0.78, 0.26, 1.05), paint, Vector3(0, 0.42, 0))
	_part(body, _box(0.8, 0.06, 1.07), stripe, Vector3(0, 0.5, 0))
	_part(body, _box(0.6, 0.18, 0.5), paint, Vector3(0, 0.63, -0.18))
	_part(body, _box(0.5, 0.08, 0.2), dark, Vector3(0, 0.45, 0.54))            # pare-chocs avant
	# suspension : balanciers de chaque côté + 6 roues
	for sx in [-1.0, 1.0]:
		_part(body, _box(0.05, 0.06, 0.95), steel, Vector3(sx * 0.43, 0.3, 0), Vector3(0.0, 0.0, 0.0))
		for z in [-0.38, 0.0, 0.38]:
			var w := Node3D.new()
			w.position = Vector3(sx * 0.5, WHEEL_R, z)
			body.add_child(w)
			_part(w, _cyl(WHEEL_R, 0.13, 14), tire, Vector3.ZERO, Vector3(0, 0, PI / 2))
			_part(w, _cyl(WHEEL_R * 0.55, 0.14, 6), steel, Vector3.ZERO, Vector3(0, 0, PI / 2))
			wheels.append(w)
	# panneau solaire incliné sur le dos
	var sp := _part(body, _box(0.86, 0.03, 0.5), solar, Vector3(0, 0.82, -0.22), Vector3(-0.35, 0, 0))
	_part(sp, _box(0.88, 0.035, 0.02), steel, Vector3(0, 0, 0))
	_part(sp, _box(0.02, 0.035, 0.52), steel, Vector3(0, 0, 0))
	# mât et tête-caméra
	mast = Node3D.new()
	mast.position = Vector3(0.18, 0.72, 0.2)
	body.add_child(mast)
	_part(mast, _cyl(0.035, 0.6, 10), steel, Vector3(0, 0.3, 0))
	_part(mast, _cyl(0.06, 0.06, 12), dark, Vector3(0, 0.02, 0))
	head = Node3D.new()
	head.position = Vector3(0, 0.62, 0)
	mast.add_child(head)
	_part(head, _box(0.34, 0.13, 0.15), paint, Vector3(0, 0.06, 0))
	_part(head, _box(0.36, 0.03, 0.16), stripe, Vector3(0, 0.0, 0))
	for lx in [-0.08, 0.08]:
		_part(head, _cyl(0.045, 0.05, 14), dark, Vector3(lx, 0.07, 0.09), Vector3(PI / 2, 0, 0))
		_part(head, _cyl(0.03, 0.052, 14), lens, Vector3(lx, 0.07, 0.092), Vector3(PI / 2, 0, 0))
	# antenne et voyant
	_part(body, _cyl(0.012, 0.5, 6), steel, Vector3(-0.28, 0.97, -0.38))
	beacon_mat = _mat(Color("ff3b2e"), 0.3, 0.0, 3.0)
	beacon = _part(body, _sphere(0.035), beacon_mat, Vector3(-0.28, 1.23, -0.38))
	# bras outil replié à l'avant
	var arm := Node3D.new()
	arm.position = Vector3(-0.2, 0.55, 0.5)
	body.add_child(arm)
	_part(arm, _box(0.06, 0.06, 0.3), steel, Vector3(0, 0.0, 0.12), Vector3(0.6, 0, 0))
	_part(arm, _box(0.05, 0.05, 0.25), dark, Vector3(0, -0.13, 0.26), Vector3(-0.5, 0, 0))
	_part(arm, _cyl(0.04, 0.06, 10), steel, Vector3(0, -0.24, 0.32))
	for m in find_children("*", "MeshInstance3D", true, false):
		(m as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	home = global_position
	heading = randf() * TAU
	_pick_target()

func _sphere(r: float) -> SphereMesh:
	var s := SphereMesh.new()
	s.radius = r
	s.height = r * 2
	return s

func _pick_target() -> void:
	var a := randf() * TAU
	var d := randf_range(4.0, roam)
	target = home + Vector3(cos(a) * d, 0, sin(a) * d)
	stuck_t = 0.0

func _physics_process(dt: float) -> void:
	t += dt
	if dead:
		velocity = Vector3(0, velocity.y - GRAV * dt, 0)
		move_and_slide()
		return
	var to := target - global_position
	to.y = 0
	var v := Vector3.ZERO
	if pause_t > 0:
		pause_t -= dt
	elif to.length() < 0.8:
		pause_t = randf_range(1.5, 5.0)     # s'arrête pour « analyser » le sol
		_pick_target()
	else:
		var want := atan2(to.x, to.z)
		heading = lerp_angle(heading, want, 1.0 - exp(-dt * 1.8))
		var fwd := Vector3(sin(heading), 0, cos(heading))
		var align := maxf(0.0, fwd.dot(to.normalized()))
		v = fwd * SPEED * (0.25 + 0.75 * align)
	velocity.x = v.x
	velocity.z = v.z
	velocity.y -= GRAV * dt
	move_and_slide()
	rotation.y = heading
	var real := Vector2(get_real_velocity().x, get_real_velocity().z).length()
	if v.length() > 0.3 and real < 0.15:
		stuck_t += dt
		if stuck_t > 1.2: _pick_target()     # bloqué contre un obstacle : nouvelle destination
	# roues
	var spin := real * dt / WHEEL_R
	for w in wheels: w.rotate_x(spin)

func _process(dt: float) -> void:
	if dead: return
	# la tête scanne ; elle regarde le joueur s'il est tout près
	var yaw_h := sin(t * 0.7) * 1.1
	var pl := get_tree().get_first_node_in_group("player") as Node3D
	if pl and pl.global_position.distance_to(global_position) < 9.0:
		var l := global_transform.affine_inverse() * (pl.global_position + Vector3(0, 1.8, 0))
		yaw_h = atan2(l.x, l.z)
		head.rotation.x = lerpf(head.rotation.x, -clampf(atan2(l.y - 1.3, Vector2(l.x, l.z).length()), -0.6, 0.6), 0.1)
	else:
		head.rotation.x = lerpf(head.rotation.x, 0.15 * sin(t * 0.37), 0.05)
	head.rotation.y = lerp_angle(head.rotation.y, yaw_h, 1.0 - exp(-dt * 3.0))
	mast.position.y = 0.72 + 0.04 * sin(t * 0.5)
	beacon.visible = fmod(t, 1.4) < 0.12
	# petit bond après un tir
	hop = maxf(0.0, hop - dt * 3.0)
	body.position.y = sin(hop * PI) * 0.12
	body.rotation.z = sin(t * 40.0) * 0.05 * hop

func take_damage(dmg: float, _melee := false) -> void:
	if dead: return
	hp -= int(dmg)
	if hp <= 0:
		_die()
		return
	if hp < HP * 0.4 and fire == null:   # abîmé : il fume et crache de petites flammes
		fire = Fx.flames(0.35)
		add_child(fire)
		fire.position = Vector3(0, 0.75, -0.3)
	hop = 1.0
	Fx.impact(global_position + Vector3(0, 0.7, 0), Vector3.UP, false)
	pause_t = 0.0
	_pick_target()

# détruit : explosion, débris, il brûle un moment puis il reste une épave noircie
func _die() -> void:
	dead = true
	hp = 0
	var p := global_position + Vector3(0, 0.6, 0)
	Fx.explosion(p, 0.8)
	Fx.debris(p, Color(0.9, 0.88, 0.82))
	if fire: fire.queue_free()
	fire = Fx.flames(0.7)
	add_child(fire)
	fire.position = Vector3(0, 0.6, 0)
	for m in mats:
		m.albedo_color = m.albedo_color.darkened(0.75)
		m.emission_enabled = false
	beacon.visible = false
	head.rotation = Vector3(0.7, 0.4, 0.3)
	body.rotation.z = 0.12
	get_tree().create_timer(30.0, false).timeout.connect(func() -> void:
		if fire:
			Fx.extinguish(fire, 3.0)
			fire = null)
