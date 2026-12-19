class_name Droid
extends CharacterBody3D
# Droïde d'entretien martien (création originale, élément de décor) :
# petit châssis à 6 roues sur balanciers, mât avec une tête-caméra à deux objectifs ambre, panneau solaire sur le dos,
# antennes, voyant clignotant, et un bras outil qui se déplie pour sonder le sol aux arrêts. Pièces : DroidParts.
# Il roule tranquillement d'un point à l'autre dans la base, scanne les alentours et tourne
# la tête vers le joueur quand il passe près de lui. Si on lui tire dessus : étincelles et petit bond ;
# trop de dégâts : il explose, prend feu et reste en épave carbonisée.

const GRAV := 22.0
const SPEED := 1.3
const WHEEL_R := DroidParts.WHEEL_R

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
var body: Node3D
var hop := 0.0
const HP := 80
var hp := HP
var dead := false
var fire: Node3D
var arm: Node3D
var forearm: Node3D
var arm_k := 0.0      # 0 = bras replié, 1 = posé au sol

func _piece(n: String, parent: Node3D, pos: Vector3) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = DroidParts.get_mesh(n)
	mi.position = pos
	mi.layers |= BuildingSkin.LAYER
	parent.add_child(mi)
	return mi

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

	body = Node3D.new()
	add_child(body)
	_piece("body", body, Vector3.ZERO)
	for sx: float in [-1.0, 1.0]:
		for z: float in [-0.42, 0.0, 0.42]: wheels.append(_piece("wheel", body, Vector3(sx * 0.5, WHEEL_R, z)))
	mast = _piece("mast", body, Vector3(0.18, 0.72, 0.2))
	head = _piece("head", mast, Vector3(0, 0.62, 0))
	arm = _piece("arm", body, Vector3(-0.2, 0.55, 0.58))
	forearm = _piece("forearm", arm, Vector3(0, 0, DroidParts.ARM_L))
	_pose_arm()
	beacon = MeshInstance3D.new()
	var bm := SphereMesh.new()
	bm.radius = 0.02
	bm.height = 0.04
	bm.radial_segments = 12
	bm.rings = 6
	var bmat := StandardMaterial3D.new()
	bmat.albedo_color = Color("ff3b2e")
	bmat.emission_enabled = true
	bmat.emission = bmat.albedo_color
	bmat.emission_energy_multiplier = 4.0
	beacon.mesh = bm
	beacon.material_override = bmat
	beacon.position = Vector3(-0.31, 1.23, -0.44)
	body.add_child(beacon)
	home = global_position
	heading = randf() * TAU
	_pick_target()

# replié contre l avant quand il roule, déplié jusqu au sol quand il s arrête
func _pose_arm() -> void:
	var k := smoothstep(0.0, 1.0, arm_k)
	arm.rotation.x = lerpf(-1.35, 0.75, k)
	forearm.rotation.x = lerpf(2.75, 0.6, k)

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
	# il sonde le sol pendant ses arrêts, et replie le bras juste avant de repartir
	arm_k = move_toward(arm_k, 1.0 if pause_t > 0.8 else 0.0, dt * 1.3)
	_pose_arm()
	if arm_k > 0.95: forearm.rotation.x += sin(t * 9.0) * 0.02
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
	_burn()
	beacon.visible = false
	head.rotation = Vector3(0.7, 0.4, 0.3)
	body.rotation.z = 0.12
	get_tree().create_timer(30.0, false).timeout.connect(func() -> void:
		if fire:
			Fx.extinguish(fire, 3.0)
			fire = null)

# épave : tout est couvert de suie, les lampes sont éteintes
func _burn() -> void:
	var done := {}
	for mi: MeshInstance3D in body.find_children("*", "MeshInstance3D", true, false):
		if mi == beacon: continue
		for i in mi.mesh.get_surface_count():
			var src := mi.mesh.surface_get_material(i)
			if not done.has(src):
				var m := (src if src is ShaderMaterial else BuildingSkin.worn(Color("141414"), 0.0, 0.4, 0.0, 0.2)).duplicate() as ShaderMaterial
				m.set_shader_parameter("brule", Vector2(0.9, 2.6))
				m.set_shader_parameter("poussiereux", 0.12)
				done[src] = m
			mi.set_surface_override_material(i, done[src])
