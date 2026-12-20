class_name Buggy
extends CharacterBody3D
# Rover 08 autonome : 8 roues, poste ouvert à quatre sièges, module cargo, écran qui affiche le code du coffre.
# □ / R à côté : on monte, il roule tout seul jusqu'au Bunker 7 ; □ / R (ou sauter) pendant le trajet : on descend.
# On peut l'abîmer : il fume, prend feu (et brûle de plus en plus), puis explose et reste en épave.
# Repère local : avant = +Z.

const HP := 500
const SPEED := 10.0
const GRAV := 22.0
const WHEEL_R := 0.825
const AXLE := 3.45        # du centre aux essieux extrêmes
const HALF := 4.7         # demi-longueur
const CABIN := Vector3(0, 0, 2.3)   # milieu du poste de conduite
const REACH := 4.0        # distance au poste de conduite pour monter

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
var wheel_shapes: Array[CollisionShape3D] = []
var hull: Array[CollisionShape3D] = []   # boîtes qui penchent avec la caisse
var _own := {}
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

# enveloppe de collision (coque et roues) : arrête les tirs, les robots et la caméra, mais ne frotte pas sur le relief.
# Le rover lui-même ne roule que sur une boîte et deux pare-chocs : tester aussi les roues coûtait jusqu à 20 ms par pas.
class Shell extends AnimatableBody3D:
	var rover: Buggy
	func take_damage(dmg: float, melee := false) -> void: rover.take_damage(dmg, melee)

var shell: Shell

func _shape(size: Vector3, p: Vector3) -> CollisionShape3D:
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = size
	cs.shape = bs
	cs.position = p
	cs.set_meta("p", p)
	shell.add_child(cs)
	hull.append(cs)
	return cs

func _ready() -> void:
	add_to_group("vehicles")
	collision_layer = 0        # invisible pour les autres : ils rencontrent l enveloppe
	collision_mask = 1
	shell = Shell.new()
	shell.rover = self
	shell.sync_to_physics = false
	shell.collision_layer = 1
	shell.collision_mask = 0
	add_child(shell)
	add_collision_exception_with(shell)
	floor_snap_length = 0.8
	floor_max_angle = deg_to_rad(50)
	floor_block_on_wall = false
	# appui au sol : une boîte courte, toujours à plat (le long châssis ne doit pas accrocher les bosses)
	var foot := _shape(Vector3(2.2, 1.1, 3.3), Vector3(0, 0.62, 0))
	hull.erase(foot)
	add_child(foot.duplicate())
	for s: float in [-1.0, 1.0]:      # pare-chocs : murs et gros rochers
		var pc := CollisionShape3D.new()
		var ps := SphereShape3D.new()
		ps.radius = 0.9
		pc.shape = ps
		pc.position = Vector3(0, 2.1, s * 3.8)
		add_child(pc)
	# coque : suit l'inclinaison de la caisse
	_shape(Vector3(2.7, 0.9, 9.2), Vector3(0, 1.75, 0))          # châssis et habitacle
	_shape(Vector3(2.7, 1.7, 4.2), Vector3(0, 2.6, -2.45))       # module cargo
	body = Node3D.new()
	add_child(body)
	var ship := (load("res://assets/vehicules/rover08/rover08.scn") as PackedScene).instantiate()
	body.add_child(ship)
	for mi: MeshInstance3D in ship.get_children():
		for i in mi.mesh.get_surface_count():   # matières propres à ce rover (il noircit quand il explose)
			var src := mi.mesh.surface_get_material(i) as StandardMaterial3D
			if not _own.has(src):
				_own[src] = src.duplicate()
				mats.append(_own[src])
			mi.set_surface_override_material(i, _own[src])
		if mi.name.begins_with("Roue"):
			wheels.append(mi)
			var ws := CollisionShape3D.new()
			var sp := SphereShape3D.new()
			sp.radius = 0.5
			ws.shape = sp
			ws.position = mi.position
			shell.add_child(ws)
			wheel_shapes.append(ws)
	var dark := _mat(Color("2b2d31"), 0.5, 0.7)
	# phares
	for s: float in [-1.0, 1.0]:
		var sl := SpotLight3D.new()
		sl.position = Vector3(s * 0.87, 2.0, 4.75)
		sl.rotation = Vector3(-0.12, PI, 0)
		sl.spot_range = 26.0
		sl.spot_angle = 34.0
		sl.light_energy = 1.8
		sl.light_color = Color("fff2d0")
		body.add_child(sl)
		lights.append(sl)
	# tableau de bord devant les sièges : écran incliné tourné vers le conducteur, avec le code du coffre
	var dash := Node3D.new()
	dash.position = Vector3(0, 2.62, 3.42)
	dash.rotation.x = 0.55          # penché vers le conducteur
	body.add_child(dash)
	_box(dash, Vector3(1.1, 0.42, 0.08), dark, Vector3.ZERO)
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
		_box(dash, Vector3(0.08, 0.08, 0.02), _mat(Color(0.3, 1.0, 0.5) if s < 0 else Color(1.0, 0.6, 0.2), 0.3, 0.0, 3.0), Vector3(s * 0.5, 0.0, -0.05))
	for mi in body.find_children("*", "MeshInstance3D", true, false):
		(mi as MeshInstance3D).layers = 2
	set_code(code)
	engine = Sfx.attach("moteur", self, -60.0, 6.0)   # moteur électrique : grondement + sifflement

func set_code(c: String) -> void:
	code = c
	if holo: holo.text = c

# ---------------- montée / descente
func can_ride(p: Player) -> bool:
	return not dead and rider == null and p.alive and p.global_position.distance_to(to_global(CABIN)) < REACH

func mount(p: Player) -> void:
	if not can_ride(p): return
	rider = p
	p.riding = self
	p.ride_rid = shell.get_rid()
	p.add_collision_exception_with(shell)
	arrived = false
	Sfx.at("beep", global_position + Vector3.UP, -4.0, 1.3, 5.0)

func dismount() -> void:
	if rider == null: return
	var p := rider
	rider = null
	p.riding = null
	p.ride_rid = RID()
	p.global_position = to_global(Vector3(-3.3, 0.6, CABIN.z))
	p.velocity = Vector3.ZERO
	p.crouch = false
	p.seated = false
	p.seat_floor = 0.0
	p.face_lock = false
	get_tree().create_timer(0.4, false).timeout.connect(func() -> void:
		if is_instance_valid(p) and p.riding != self:
			p.remove_collision_exception_with(shell))

# position du joueur assis : son bassin posé sur le coussin , quelle que soit sa taille
const SEAT_Y := 2.37      # dessus du coussin (repère du châssis)
const FLOOR_Y := 2.04     # plancher où le conducteur pose les pieds

func seat_pos() -> Vector3:
	var off := rider.sit_offset() if rider else 1.0
	return body.global_transform * Vector3(-0.6, SEAT_Y, 2.6) - Vector3.UP * off

# inclinaison de la caisse (tangage + roulis), sans le cap : le conducteur penche avec elle
func tilt() -> Basis:
	return body.global_transform.basis.orthonormalized() * Basis(Vector3.UP, forward_yaw()).inverse()

# orientation du rover (le conducteur regarde vers l avant)
func forward_yaw() -> float:
	var f := body.global_transform.basis.z
	return atan2(f.x, f.z)

func label() -> String:
	return "monter dans le rover (il t emmène au coffre)"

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
				heading = wrapf(heading + clampf(turn, -1.1 * dt, 1.1 * dt), -PI, PI)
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
	var side := Vector3(cos(heading), 0, -sin(heading))
	var far := HALF + 9.0
	var steer := 0.0
	for k: float in [-1.0, 0.0, 1.0]:
		var a: float = heading + k * 0.3
		var o := global_position + Vector3(0, 1.2, 0) + side * k * 1.6
		var d := Vector3(sin(a), 0, cos(a))
		var q := PhysicsRayQueryParameters3D.create(o, o + d * far, 1, [shell.get_rid()])
		var hh := space.intersect_ray(q)
		if hh and (hh.normal as Vector3).y < 0.55 and not (hh.collider is Fighter):
			var w := clampf(1.0 - (o.distance_to(hh.position) - HALF) / (far - HALF), 0.0, 1.0)
			steer += (-1.0 if k > 0 else 1.0) * w if k != 0 else (1.0 if randf() < 0.5 else -1.0) * w * 0.5
	return clampf(steer, -1.0, 1.0)

func _ground(g: Vector3) -> float:
	var q := PhysicsRayQueryParameters3D.create(Vector3(g.x, global_position.y + 3.0, g.z), Vector3(g.x, global_position.y - 4.0, g.z), 1, [shell.get_rid()])
	var hh := get_world_3d().direct_space_state.intersect_ray(q)
	return hh.position.y if hh else global_position.y

# caisse inclinée selon le sol (avant/arrière, gauche/droite), roues qui tournent, son du moteur
func _pose(dt: float, real: float) -> void:
	var hf := _ground(to_global(Vector3(0, 0, AXLE)))
	var hb := _ground(to_global(Vector3(0, 0, -AXLE)))
	var hl := _ground(to_global(Vector3(-1.8, 0, 0)))
	var hr := _ground(to_global(Vector3(1.8, 0, 0)))
	var k := minf(1.0, dt * 8.0)
	body.rotation.x = lerpf(body.rotation.x, clampf(atan2(hb - hf, AXLE * 2.0), -0.5, 0.5), k)
	body.rotation.z = lerpf(body.rotation.z, clampf(atan2(hr - hl, 3.6), -0.4, 0.4), k)
	# caisse à la hauteur moyenne du sol sous les essieux ; l épave s affaisse
	var lift := clampf((hf + hb) * 0.5 - global_position.y, -1.2, 1.2) - (0.3 if dead else 0.0)
	if not dead: lift += sin(Time.get_ticks_msec() * 0.03) * 0.012 * minf(1.0, real / 5.0)
	body.position.y = lerpf(body.position.y, lift, k)
	for cs in hull: cs.transform = body.transform * Transform3D(Basis(), cs.get_meta("p"))
	# roues : elles tournent et suivent chacune le sol (suspension)
	var spin := (spd * dt) / WHEEL_R
	for i in wheels.size():
		var w := wheels[i]
		w.rotate_x(spin)
		var g := w.global_position
		g.y = _ground(g)
		var y := clampf((body.global_transform.affine_inverse() * g).y + WHEEL_R, WHEEL_R - 0.3, WHEEL_R + 0.3)
		w.position.y = lerpf(w.position.y, y, minf(1.0, dt * 14.0))
		wheel_shapes[i].position = body.transform * w.position + Vector3.UP * 0.12
	if engine:
		var on := rider != null and not dead
		engine.volume_db = lerpf(engine.volume_db, (-11.0 + minf(real, 20.0) * 0.4) if on else -60.0, minf(1.0, dt * 3.0))
		engine.pitch_scale = 0.4 + real * 0.035

# ---------------- dégâts, feu, explosion
func take_damage(dmg: float, _melee := false) -> void:
	if dead: return
	hp -= int(dmg)
	Fx.spark(to_global(Vector3(randf_range(-1.3, 1.3), 2.0, randf_range(-4.0, 4.0))), Vector3.UP, Color(1, 0.8, 0.4), 5)
	if hp < HP * 0.4 and fire == null:
		fire = Fx.flames(1.2)
		body.add_child(fire)
		fire.position = Vector3(0, 3.4, -2.6)
		var eg = get_tree().get_first_node_in_group("endgame")
		if eg and rider and eg.has_method("announce"): eg.announce("Le rover prend feu !")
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
	var p := global_position + Vector3(0, 2.0, 0)
	Fx.explosion(p, 2.8)
	Fx.debris(p, Color(0.85, 0.8, 0.72))
	Fx.debris(p, Color(0.2, 0.2, 0.22))
	if rider:
		var r := rider
		dismount()
		r.velocity = Vector3(0, 7, 0)
		r.last_cause = "buggy"
		r.damage(35, null, false)
	if fire: fire.queue_free()
	fire = Fx.flames(2.2)
	body.add_child(fire)
	fire.position = Vector3(0, 2.2, 0)
	for m in mats:
		m.albedo_color = m.albedo_color.darkened(0.8)
		m.emission_energy_multiplier *= 0.15
	for l in lights: l.light_energy = 0.0
	if holo: holo.modulate = Color(0.25, 0.3, 0.32)
	get_tree().create_timer(35.0, false).timeout.connect(func() -> void:
		if fire:
			Fx.extinguish(fire, 4.0)
			fire = null)
