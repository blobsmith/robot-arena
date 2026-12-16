class_name Buggy
extends CharacterBody3D
# Buggy martien autonome (création originale) : châssis bas, 4 grosses roues, deux sièges,
# phares, écran holographique qui affiche le code du coffre.
# □ / R à côté : on monte, il roule tout seul jusqu'au Bunker 7 ; □ / R (ou sauter) pendant le trajet : on descend.
# On peut l'abîmer : il fume, prend feu (et brûle de plus en plus), puis explose et reste en épave.
# Repère local : avant = +Z.

const HP := 500
const SPEED := 10.0
const GRAV := 22.0
const WHEEL_R := 0.5
const REACH := 3.2

var hp := HP
var dead := false
var code := "----"
var route: Array[Vector3] = []      # points de passage jusqu au bunker (le dernier = devant la porte)
var wp := 0
var rider: Player = null
var arrived := false
var heading := 0.0
var spd := 0.0
var stuck_t := 0.0
var back_t := 0.0
var back_steer := 1.0
var body: Node3D
var wheels: Array[Node3D] = []
var mats: Array[StandardMaterial3D] = []
var fire: Node3D
var holo: Label3D
var engine: AudioStreamPlayer3D
var lights: Array[SpotLight3D] = []

func _mat(c: Color, rough := 0.6, metal := 0.0, emit := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = rough
	m.metallic = metal
	if emit > 0:
		m.emission_enabled = true
		m.emission = c
		m.emission_energy_multiplier = emit
	mats.append(m)
	return m

func _box(parent: Node3D, s: Vector3, m: Material, p: Vector3, rot := Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var b := BoxMesh.new()
	b.size = s
	mi.mesh = b
	mi.material_override = m
	mi.position = p
	mi.rotation = rot
	parent.add_child(mi)
	return mi

func _cyl(parent: Node3D, r: float, h: float, m: Material, p: Vector3, rot := Vector3.ZERO, seg := 18) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var c := CylinderMesh.new()
	c.top_radius = r
	c.bottom_radius = r
	c.height = h
	c.radial_segments = seg
	mi.mesh = c
	mi.material_override = m
	mi.position = p
	mi.rotation = rot
	parent.add_child(mi)
	return mi

func _ready() -> void:
	add_to_group("vehicles")
	collision_layer = 1
	collision_mask = 1
	floor_snap_length = 0.8
	floor_max_angle = deg_to_rad(50)
	floor_block_on_wall = false
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(2.0, 1.1, 3.3)
	cs.shape = bs
	cs.position.y = 0.62
	add_child(cs)
	body = Node3D.new()
	add_child(body)
	var paint := _mat(Color("d9d3c4"), 0.5, 0.15)
	var stripe := _mat(Color("e2692a"), 0.5)
	var dark := _mat(Color("2b2d31"), 0.5, 0.7)
	var metal := _mat(Color("8a8d93"), 0.4, 0.8)
	var tire := _mat(Color("3a3836"), 0.9)
	var seat := _mat(Color("3c5a7a"), 0.85)
	var glow := _mat(Color("fff2d0"), 0.3, 0.0, 4.0)
	# châssis
	_box(body, Vector3(1.6, 0.3, 3.0), dark, Vector3(0, 0.6, 0))
	_box(body, Vector3(1.75, 0.35, 0.75), paint, Vector3(0, 0.85, 1.28))    # capot (laisse la place aux pieds)
	_box(body, Vector3(1.75, 0.06, 0.4), dark, Vector3(0, 0.78, 0.72))      # plancher sous les pieds
	_box(body, Vector3(1.75, 0.4, 0.9), paint, Vector3(0, 0.9, -1.15))      # moteur / batteries
	for s: float in [-1.0, 1.0]:
		_box(body, Vector3(0.08, 0.12, 3.05), stripe, Vector3(s * 0.84, 0.78, 0))
		_box(body, Vector3(0.5, 0.08, 1.0), dark, Vector3(s * 1.0, 1.05, 1.15))   # garde-boues
		_box(body, Vector3(0.5, 0.08, 1.0), dark, Vector3(s * 1.0, 1.05, -1.15))
	# sièges
	for s: float in [-1.0, 1.0]:
		_box(body, Vector3(0.5, 0.3, 0.5), dark, Vector3(s * 0.42, 0.9, -0.15))      # socle
		_box(body, Vector3(0.62, 0.16, 0.62), seat, Vector3(s * 0.42, SEAT_Y - 0.08, -0.15))
		_box(body, Vector3(0.62, 0.75, 0.12), seat, Vector3(s * 0.42, SEAT_Y + 0.33, -0.5), Vector3(-0.15, 0, 0))
	# phares
	for s: float in [-1.0, 1.0]:
		_box(body, Vector3(0.32, 0.16, 0.06), glow, Vector3(s * 0.55, 0.95, 1.66))
		var sl := SpotLight3D.new()
		sl.position = Vector3(s * 0.55, 0.95, 1.7)
		sl.rotation = Vector3(-0.12, PI, 0)
		sl.spot_range = 22.0
		sl.spot_angle = 32.0
		sl.light_energy = 1.6
		sl.light_color = Color("fff2d0")
		body.add_child(sl)
		lights.append(sl)
	# tableau de bord devant les sièges : écran incliné tourné vers le conducteur, avec le code du coffre
	var dash := Node3D.new()
	dash.position = Vector3(0, 1.22, 0.68)
	dash.rotation.x = 0.55          # penché vers le conducteur
	body.add_child(dash)
	_box(dash, Vector3(1.5, 0.42, 0.1), dark, Vector3.ZERO)
	_box(dash, Vector3(0.9, 0.34, 0.02), _mat(Color(0.05, 0.3, 0.45), 0.3, 0.0, 1.2), Vector3(0, 0, -0.06))
	var cap := Label3D.new()
	cap.text = "CODE DU COFFRE"
	cap.font_size = 28
	cap.pixel_size = 0.0035
	cap.modulate = Color(0.6, 0.95, 1.0)
	cap.outline_size = 0
	cap.position = Vector3(0, 0.1, -0.075)
	cap.rotation.y = PI
	dash.add_child(cap)
	holo = Label3D.new()
	holo.font_size = 64
	holo.pixel_size = 0.0035
	holo.modulate = Color(0.75, 1.0, 1.0)
	holo.outline_size = 6
	holo.outline_modulate = Color(0.1, 0.6, 1.0, 0.8)
	holo.position = Vector3(0, -0.045, -0.075)
	holo.rotation.y = PI
	dash.add_child(holo)
	for s: float in [-1.0, 1.0]:   # voyants
		_box(dash, Vector3(0.08, 0.08, 0.02), _mat(Color(0.3, 1.0, 0.5) if s < 0 else Color(1.0, 0.6, 0.2), 0.3, 0.0, 3.0), Vector3(s * 0.6, 0.05, -0.06))
	# roues
	for s: float in [-1.0, 1.0]:
		for z: float in [-1.15, 1.15]:
			var w := Node3D.new()
			w.position = Vector3(s * 1.02, WHEEL_R, z)
			body.add_child(w)
			_cyl(w, WHEEL_R, 0.42, tire, Vector3.ZERO, Vector3(0, 0, PI / 2), 20)
			_cyl(w, 0.24, 0.44, metal, Vector3.ZERO, Vector3(0, 0, PI / 2), 10)
			for k in 6:   # crampons
				var a := k * TAU / 6
				_box(w, Vector3(0.44, 0.08, 0.14), tire, Vector3(0, cos(a) * WHEEL_R, sin(a) * WHEEL_R), Vector3(a, 0, 0))
			wheels.append(w)
	for mi in body.find_children("*", "MeshInstance3D", true, false):
		(mi as MeshInstance3D).layers = 2
	set_code(code)
	engine = Sfx.attach("drone", self, -60.0, 6.0)   # moteur électrique : sifflement grave

func set_code(c: String) -> void:
	code = c
	if holo: holo.text = c

# ---------------- montée / descente
func can_ride(p: Player) -> bool:
	return not dead and rider == null and p.alive and p.global_position.distance_to(global_position) < REACH

func mount(p: Player) -> void:
	if not can_ride(p): return
	rider = p
	p.riding = self
	p.ride_rid = get_rid()
	p.add_collision_exception_with(self)
	add_collision_exception_with(p)
	arrived = false
	Sfx.at("beep", global_position + Vector3.UP, -4.0, 1.3, 5.0)

func dismount() -> void:
	if rider == null: return
	var p := rider
	rider = null
	p.riding = null
	p.ride_rid = RID()
	p.global_position = to_global(Vector3(-2.2, 0.4, -0.2))
	p.velocity = Vector3.ZERO
	p.crouch = false
	p.seated = false
	p.seat_floor = 0.0
	p.face_lock = false
	get_tree().create_timer(0.4, false).timeout.connect(func() -> void:
		if is_instance_valid(p) and p.riding != self:
			p.remove_collision_exception_with(self)
			remove_collision_exception_with(p))

# position du joueur assis : son bassin posé sur le coussin (dessus à 0,93 m), quelle que soit sa taille
const SEAT_Y := 1.15      # dessus du coussin (repère du châssis)
const FLOOR_Y := 0.81     # plancher où le conducteur pose les pieds

func seat_pos() -> Vector3:
	var off := rider.sit_offset() if rider else 1.0
	return body.global_transform * Vector3(-0.42, SEAT_Y, -0.12) - Vector3.UP * off

# inclinaison de la caisse (tangage + roulis), sans le cap : le conducteur penche avec elle
func tilt() -> Basis:
	return body.global_transform.basis.orthonormalized() * Basis(Vector3.UP, forward_yaw()).inverse()

# orientation du buggy (le conducteur regarde vers l avant)
func forward_yaw() -> float:
	var f := body.global_transform.basis.z
	return atan2(f.x, f.z)

func label() -> String:
	return "monter dans le buggy (il t emmène au coffre)"

# ---------------- conduite automatique
func _physics_process(dt: float) -> void:
	if rider and (not is_instance_valid(rider) or not rider.alive): dismount()
	var drive := rider != null and not dead and not arrived and wp < route.size()
	var want := Vector3.ZERO
	if drive:
		var tgt := route[wp]
		var to := tgt - global_position
		to.y = 0
		if to.length() < (4.0 if wp == route.size() - 1 else 7.0):
			wp += 1
			if wp >= route.size():
				arrived = true
				Sfx.at("beep", global_position + Vector3.UP, -2.0, 1.6, 6.0)
				var eg = get_tree().get_first_node_in_group("endgame")
				if eg and eg.has_method("announce"): eg.announce("Arrivé au Bunker 7 — □ / R pour descendre")
		else:
			var a := atan2(to.x, to.z)
			a += _avoid() * 0.9
			if back_t > 0.0:
				back_t -= dt
				heading = wrapf(heading + back_steer * dt * 1.2, -PI, PI)
				spd = move_toward(spd, -4.0, dt * 10.0)
			else:
				var turn := wrapf(a - heading, -PI, PI)
				heading = wrapf(heading + clampf(turn, -1.6 * dt, 1.6 * dt), -PI, PI)
				var top := SPEED * (0.45 if absf(turn) > 0.9 else 1.0)
				if wp == route.size() - 1: top = minf(top, maxf(3.0, to.length()))
				spd = move_toward(spd, top, dt * 5.0)
	else:
		spd = move_toward(spd, 0.0, dt * (14.0 if dead else 8.0))
	want = Vector3(sin(heading), 0, cos(heading)) * spd
	velocity.x = want.x
	velocity.z = want.z
	velocity.y -= GRAV * dt
	move_and_slide()
	rotation.y = heading
	# coincé contre un obstacle : marche arrière en braquant
	var real := Vector2(get_real_velocity().x, get_real_velocity().z).length()
	if drive and back_t <= 0.0 and spd > 3.0 and real < 1.0:
		stuck_t += dt
		if stuck_t > 0.8:
			stuck_t = 0.0
			back_t = 1.3
			back_steer = 1.0 if randf() < 0.5 else -1.0
			spd = 0.0
	else:
		stuck_t = maxf(0.0, stuck_t - dt)
	_pose(dt, real)
	if rider:
		rider.global_position = seat_pos()
		rider.velocity = Vector3.ZERO

# rayons « moustaches » devant : un obstacle (pente trop raide, rocher, bâtiment) fait braquer de l autre côté
func _avoid() -> float:
	var space := get_world_3d().direct_space_state
	var o := global_position + Vector3(0, 0.9, 0)
	var steer := 0.0
	for k in [-1, 0, 1]:
		var a: float = heading + k * 0.45
		var d := Vector3(sin(a), 0, cos(a))
		var q := PhysicsRayQueryParameters3D.create(o, o + d * 8.0, 1, [get_rid()])
		var hh := space.intersect_ray(q)
		if hh and (hh.normal as Vector3).y < 0.55 and not (hh.collider is Fighter):
			var w := 1.0 - o.distance_to(hh.position) / 8.0
			steer += (-1.0 if k > 0 else 1.0) * w if k != 0 else (1.0 if randf() < 0.5 else -1.0) * w * 0.5
	return clampf(steer, -1.0, 1.0)

# caisse inclinée selon le sol (avant/arrière, gauche/droite), roues qui tournent, son du moteur
func _pose(dt: float, real: float) -> void:
	var space := get_world_3d().direct_space_state
	var hs := []
	for p in [Vector3(0, 0, 1.2), Vector3(0, 0, -1.2), Vector3(-0.9, 0, 0), Vector3(0.9, 0, 0)]:
		var g := to_global(p)
		var q := PhysicsRayQueryParameters3D.create(g + Vector3.UP * 1.5, g + Vector3.DOWN * 3.0, 1, [get_rid()])
		var hh := space.intersect_ray(q)
		hs.append((hh.position.y as float) if hh else g.y)
	var pitch := atan2(hs[1] - hs[0], 2.4)
	var roll := atan2(hs[3] - hs[2], 1.8)
	body.rotation.x = lerpf(body.rotation.x, clampf(pitch, -0.5, 0.5), minf(1.0, dt * 8.0))
	body.rotation.z = lerpf(body.rotation.z, clampf(roll, -0.4, 0.4), minf(1.0, dt * 8.0))
	if not dead:
		body.position.y = sin(Time.get_ticks_msec() * 0.03) * 0.012 * minf(1.0, real / 5.0)
	var spin := (spd * dt) / WHEEL_R
	for w in wheels: w.rotate_x(spin)
	if engine:
		var on := rider != null and not dead
		engine.volume_db = lerpf(engine.volume_db, (-14.0 + real * 0.6) if on else -60.0, minf(1.0, dt * 3.0))
		engine.pitch_scale = 0.4 + real * 0.035

# ---------------- dégâts, feu, explosion
func take_damage(dmg: float, _melee := false) -> void:
	if dead: return
	hp -= int(dmg)
	Fx.spark(global_position + Vector3(randf_range(-0.8, 0.8), 1.0, randf_range(-1.2, 1.2)), Vector3.UP, Color(1, 0.8, 0.4), 5)
	if hp < HP * 0.4 and fire == null:
		fire = Fx.flames(0.7)
		body.add_child(fire)
		fire.position = Vector3(0, 1.1, -1.15)
		var eg = get_tree().get_first_node_in_group("endgame")
		if eg and rider and eg.has_method("announce"): eg.announce("Le buggy prend feu !")
	if hp <= 0: _explode()

func _process(dt: float) -> void:
	# en feu : il brûle et finit par exploser
	if fire and not dead:
		hp -= int(ceil(9.0 * dt)) if randf() < 0.9 else 0
		if hp <= 0: _explode()

func _explode() -> void:
	if dead: return
	dead = true
	hp = 0
	var p := global_position + Vector3(0, 1.0, 0)
	Fx.explosion(p, 1.8)
	Fx.debris(p, Color(0.85, 0.8, 0.72))
	Fx.debris(p, Color(0.2, 0.2, 0.22))
	if rider:
		var r := rider
		dismount()
		r.velocity = Vector3(0, 7, 0)
		r.last_cause = "buggy"
		r.damage(35, null, false)
	if fire: fire.queue_free()
	fire = Fx.flames(1.3)
	body.add_child(fire)
	fire.position = Vector3(0, 0.9, 0)
	for m in mats:
		m.albedo_color = m.albedo_color.darkened(0.8)
		m.emission_energy_multiplier *= 0.15
	for l in lights: l.light_energy = 0.0
	if holo: holo.modulate = Color(0.25, 0.3, 0.32)
	for w in wheels.slice(0, 2): w.position.y -= 0.18     # deux roues affaissées
	body.rotation.z = 0.1
	get_tree().create_timer(35.0, false).timeout.connect(func() -> void:
		if fire:
			Fx.extinguish(fire, 4.0)
			fire = null)
