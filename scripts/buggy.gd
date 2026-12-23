class_name Buggy
extends CharacterBody3D
# Rover 08 : 8 roues à moteurs électriques, poste ouvert à quatre sièges, module cargo, hologramme qui montre le code du coffre.
# □ / R à côté : on monte et on conduit (gaz, frein et volant avec les touches de déplacement, voir Player) ; □ / R ou sauter : on descend.
# On peut l'abîmer : il fume, prend feu (et brûle de plus en plus), puis explose et reste en épave.
# Repère local : avant = +Z.

const HP := 500
const SPEED := 28.0       # 100 km/h
const RECUL := 9.0
const ACCEL := 15.0       # m/s² au démarrage
const PUISSANCE := 210.0  # au-delà de 14 m/s, l accélération baisse avec la vitesse
const GRAV := 22.0
const WHEEL_R := 0.825
const AXLE := 3.45        # du centre aux essieux extrêmes
const HALF := 4.7         # demi-longueur
const CABIN := Vector3(0, 0, 2.3)   # milieu du poste de conduite
const HOLO := Vector3(0, 3.42, -1.2)   # projecteur, sur le toit du module cargo
const REACH := 4.0        # distance au poste de conduite pour monter

var hp := HP
var dead := false
var code := "----"
var rider: Player = null
var heading := 0.0
var spd := 0.0
var accel := 0.0
var braque := 0.0                   # position du volant
var glisse := Vector2.ZERO          # vitesse au sol, travers compris
var glace := false
var regime := 0.0                   # moteur, de 0 à 1
var depart := Transform3D.IDENTITY
var _gaz := 0.0
var _volant := 0.0
var _cap := 0.0
var _vue := 0.0
var _regard := 0.0
var _perdu := 0.0
var _deja := false
var _tourne := 0.0
var _touches := {}
var _roues: Array[Basis] = []
var body: Node3D
var wheels: Array[Node3D] = []
var wheel_shapes: Array[CollisionShape3D] = []
var hull: Array[CollisionShape3D] = []   # boîtes qui penchent avec la caisse
var _own := {}
var mats: Array[StandardMaterial3D] = []
var fire: Node3D
var holo: HoloCode                  # absent sur le rover de la base
var avec_code := true
var gare := false                   # simple décor (modes par équipe) : ni conduite ni dégâts
var sifflet: AudioStreamPlayer3D    # moteurs : de plus en plus aigu
var onduleur: AudioStreamPlayer3D   # électronique de puissance : seulement sous l effort
var roulement: AudioStreamPlayer3D
var poussiere: CPUParticles3D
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
			_roues.append(mi.transform.basis)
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
	# code du coffre : hologramme projeté depuis le toit du module
	if avec_code:
		holo = HoloCode.new()
		holo.position = HOLO
		body.add_child(holo)
	for mi in body.find_children("*", "MeshInstance3D", true, false):
		(mi as MeshInstance3D).layers = 2
	set_code(code)
	sifflet = Sfx.attach("rover_sifflement", self, -60.0, 8.0)
	onduleur = Sfx.attach("rover_effort", self, -60.0, 8.0)
	roulement = Sfx.attach("rover_roulement", self, -60.0, 7.0)
	for a: AudioStreamPlayer3D in [sifflet, onduleur]: a.attenuation_filter_db = 0.0      # l aigu ne doit pas être étouffé
	var dc: Color = Mars.look().dust
	poussiere = Fx.smoke_puffs(1.5, 40, 1.3)
	poussiere.position = Vector3(0, 0.3, -3.4)
	poussiere.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	poussiere.emission_box_extents = Vector3(1.5, 0.1, 1.0)
	poussiere.direction = Vector3(0, 0.6, -1)
	poussiere.spread = 25.0
	poussiere.gravity = Vector3(0, -1.6, 0)
	poussiere.initial_velocity_min = 1.5
	poussiere.initial_velocity_max = 4.0
	poussiere.color_ramp = Fx._ramp([Color(dc, 0.0), Color(dc, 0.3), Color(dc, 0.0)])
	poussiere.emitting = false
	add_child(poussiere)

func set_code(c: String) -> void:
	code = c
	if holo: holo.set_code(c)

# garé pour toute la partie : il se pose sur ses roues puis ne bouge plus
func garer() -> void:
	gare = true
	remove_from_group("vehicles")
	get_tree().create_timer(2.0, false).timeout.connect(set_physics_process.bind(false))

# ---------------- montée / descente
func can_ride(p: Player) -> bool:
	return not dead and rider == null and p.alive and p.global_position.distance_to(to_global(CABIN)) < REACH

func mount(p: Player) -> void:
	if not can_ride(p): return
	rider = p
	p.riding = self
	p.ride_rid = shell.get_rid()
	p.add_collision_exception_with(shell)
	_cap = heading
	p.yaw = heading      # on s assoit en regardant la route
	p.pitch = clampf(p.pitch, -0.35, 0.1)
	_vue = p.yaw
	_regard = 1.0
	Sfx.at("valide", global_position + Vector3.UP, -2.0, 1.0, 6.0)
	var eg = get_tree().get_first_node_in_group("endgame")
	if eg and not _deja and eg.has_method("announce"):
		_deja = true
		eg.announce("À toi le volant : conduis avec les touches de déplacement")

func dismount() -> void:
	if rider == null: return
	var p := rider
	rider = null
	p.riding = null
	p.ride_rid = RID()
	p.global_position = _sortie()
	p.velocity = Vector3.ZERO
	p.crouch = false
	p.seated = false
	p.seat_floor = 0.0
	p.face_lock = false
	get_tree().create_timer(0.4, false).timeout.connect(func() -> void:
		if is_instance_valid(p) and p.riding != self:
			p.remove_collision_exception_with(shell))

# place libre à côté du rover, d abord à gauche du poste de conduite ; sinon sur le toit du module
func _sortie() -> Vector3:
	var q := PhysicsShapeQueryParameters3D.new()
	var c := CapsuleShape3D.new()
	c.radius = 0.5
	c.height = 1.9
	q.shape = c
	q.collision_mask = 1
	q.exclude = [shell.get_rid()]
	for l: Vector3 in [Vector3(-3.3, 0.6, 2.3), Vector3(3.3, 0.6, 2.3), Vector3(-3.3, 0.6, -2.5), Vector3(3.3, 0.6, -2.5), Vector3(0, 0.6, -6.6), Vector3(0, 0.6, 6.6)]:
		var g := to_global(l)
		g.y = maxf(g.y, _ground(g) + 0.3)
		q.transform = Transform3D(Basis.IDENTITY, g + Vector3.UP * 1.1)
		if g.y < global_position.y + 2.5 and get_world_3d().direct_space_state.intersect_shape(q, 1).is_empty(): return g
	return to_global(Vector3(0, 3.8, -2.4))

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
	return "conduire le rover"

# ---------------- conduite : le conducteur donne gaz et volant à chaque pas (gaz : 1 = à fond, -1 = frein puis marche arrière ; volant : 1 = à droite)
func conduire(gaz: float, volant: float) -> void:
	_gaz = clampf(gaz, -1.0, 1.0)
	_volant = clampf(volant, -1.0, 1.0)

func _physics_process(dt: float) -> void:
	if rider and (not is_instance_valid(rider) or not rider.alive): dismount()
	if holo: holo.allume = rider == null and not dead      # replié pendant le trajet : il cacherait la route
	if rider == null or dead:
		_gaz = 0.0
		_volant = 0.0
	var au_sol := is_on_floor()
	var adh := (5.0 if glace else 17.0) if au_sol else 0.0      # adhérence latérale (m/s²)
	# moteur électrique : tout le couple dès l arrêt, puis puissance constante
	var avant := spd
	if au_sol:
		var prise := 0.5 if glace else 1.0
		if _gaz > 0.05 and spd > -0.3: spd = move_toward(spd, SPEED * _gaz, dt * prise * (minf(ACCEL, PUISSANCE / maxf(spd, 1.0)) if spd < SPEED * _gaz else 6.0))
		elif _gaz < -0.05 and spd <= 0.3: spd = move_toward(spd, RECUL * _gaz, dt * prise * 9.0)
		elif absf(_gaz) > 0.05: spd = move_toward(spd, 0.0, dt * prise * 26.0 * absf(_gaz))
		else: spd = move_toward(spd, 0.0, dt * prise * (7.0 if rider else 14.0))      # frein moteur
	accel = lerpf(accel, (spd - avant) / dt, minf(1.0, dt * 8.0))
	# volant : serré à basse vitesse, large à pleine vitesse
	braque = move_toward(braque, _volant, dt * (5.0 if _volant != 0.0 else 7.0))
	if au_sol:
		var tour := -braque * signf(spd) * minf(absf(spd) / 6.5, 19.0 / maxf(absf(spd), 1.0))
		heading = wrapf(heading + tour * dt, -PI, PI)
	var f := Vector2(sin(heading), cos(heading))
	var cote := glisse - f * glisse.dot(f)      # ce qui reste de vitesse de travers : les pneus le mangent
	glisse = f * spd + cote.move_toward(Vector2.ZERO, adh * dt) if au_sol else glisse
	velocity.x = glisse.x
	velocity.z = glisse.y
	velocity.y -= GRAV * dt
	var elan := Vector3(velocity.x, 0, velocity.z)
	var marche := false
	_marche_t -= dt
	move_and_slide()
	if au_sol and is_on_wall() and elan.length() > 0.3 and _monte_marche(elan * dt):
		marche = true
		velocity.x = elan.x
		velocity.z = elan.z
	rotation.y = heading
	glace = false
	for i in get_slide_collision_count():
		var o := get_slide_collision(i).get_collider()
		if o is Node and (o as Node).is_in_group("ice"): glace = true
	var rv := Vector2(get_real_velocity().x, get_real_velocity().z)
	if is_on_wall() and not marche: _heurte(rv, f)
	_percute(f)
	_pose(dt, rv.length())
	if rider:
		# la vue tourne avec le rover ; sans toucher à la visée, elle revient doucement vers l avant
		rider.yaw += wrapf(heading - _cap, -PI, PI)
		var ecart := wrapf(heading - rider.yaw, -PI, PI)
		_regard = 0.0 if absf(wrapf(rider.yaw - _vue, -PI, PI) - wrapf(heading - _cap, -PI, PI)) > 0.0005 or rider.aiming or rider._act("fire") else _regard + dt
		if _regard > 1.6 and spd > 4.0: rider.yaw += ecart * minf(1.0, dt * 2.2)
		_vue = rider.yaw
		rider.global_position = seat_pos()
		rider.velocity = Vector3.ZERO
	_cap = heading
	_hors_limite(dt)

# rebord bas (dalle, trottoir) : les grandes roues le montent. La caisse, elle, rattrape la marche en douceur (voir _pose)
const MARCHE := 0.6
var _marche_t := 0.0      # une seule marche à la fois : il ne grimpe pas sur un tas de caisses
func _monte_marche(pas: Vector3) -> bool:
	var g := global_transform
	var av := pas.normalized() * maxf(pas.length(), 0.12)
	# il faut un vrai plancher derrière le rebord : ni escalier, ni caisse isolée
	var devant := _ground(g * Vector3(0, 0, 2.4 * signf(spd if spd != 0.0 else 1.0))) - g.origin.y
	if devant < 0.05 or devant > MARCHE + 0.15: return false
	if _marche_t > 0.0: return false
	for h: float in [0.25, 0.5, MARCHE]:
		var haut := g.translated(Vector3.UP * h)
		if test_move(g, Vector3.UP * h) or test_move(haut, av): continue
		global_position += av + Vector3.UP * h
		body.position.y -= h
		_marche_t = 0.4
		return true
	return false

# choc contre un mur ou un gros rocher : la vitesse tombe à ce qu il en reste vraiment
func _heurte(rv: Vector2, f: Vector2) -> void:
	var reste := rv.dot(f)
	var perdu := absf(spd) - absf(reste)
	if perdu < 1.5: return
	var sens := signf(spd)
	spd = reste
	glisse = rv
	if perdu > 2.5: Sfx.at("choc", to_global(Vector3(0, 1.0, sens * HALF)), remap(clampf(perdu, 2.5, 16.0), 2.5, 16.0, -13.0, 3.0), 1.0, 12.0)
	if perdu > 6.0:
		Fx.spark(to_global(Vector3(0, 1.4, sens * HALF)), Vector3.UP, Color(1, 0.8, 0.4), 8)
		if rider:
			rider._rumble(0.7, 0.8, 0.2)
			rider.cam_kick += 0.05
		# foncer dans un Bastion : la tôle souffre des deux côtés
		for i in get_slide_collision_count():
			var o := get_slide_collision(i).get_collider()
			if not o is Turret.Membre or Time.get_ticks_msec() < int(_touches.get(o, 0)): continue
			_touches[o] = Time.get_ticks_msec() + 900
			(o as Turret.Membre).hurt(int(perdu * 4.0), rider)
			if rider: rider.hit_landed.emit((o as Turret.Membre).maitre, int(perdu * 4.0), false)
			take_damage(perdu * 3.0)
			return

# un robot sur le passage est renversé
func _percute(f: Vector2) -> void:
	if absf(spd) < 5.0 or rider == null: return
	for e: Fighter in get_tree().get_nodes_in_group("fighters"):
		if e == rider or not e.alive or e.dummy or Time.get_ticks_msec() < int(_touches.get(e, 0)): continue
		var l := to_local(e.global_position)
		if absf(l.x) > 1.8 + e.radius or absf(l.y) > 2.5 or l.z * signf(spd) < 2.5 or l.z * signf(spd) > HALF + 1.2 + e.radius: continue
		_touches[e] = Time.get_ticks_msec() + 900
		var lat := Vector2(f.y, -f.x) * (1.0 if l.x > 0.0 else -1.0)
		var d := (f * signf(spd) + lat * 0.7).normalized() * (absf(spd) * 0.8 + 4.0)
		e.projete = Vector3(d.x, 0, d.y)
		e.velocity.y = 6.0
		# le choc abîme les deux ; un colosse encaisse mieux et cabosse bien plus le rover
		var gros := e.radius > 0.6
		var v := absf(spd)
		var deg := int(v * (1.8 if gros else 2.4))
		e.damage(deg, rider, false)
		rider.hit_landed.emit(e, deg, false)
		var ici := e.global_position + Vector3.UP * 1.2
		spd *= 0.7 if gros else 0.88
		Fx.spark(ici, Vector3.UP, Color(1, 0.8, 0.4), 10)
		Sfx.at("choc", ici, remap(clampf(v, 5.0, 18.0), 5.0, 18.0, -4.0, 3.0), 1.08, 12.0)
		take_damage(v * (2.6 if gros else 1.3))
		if dead: return      # détruit par le choc : plus de conducteur
		rider._rumble(0.5, 0.6, 0.15)

# abandonné au bord de la carte : il revient à son point de départ
func _hors_limite(dt: float) -> void:
	if rider or dead or maxf(absf(global_position.x), absf(global_position.z)) < 172.0:
		_perdu = 0.0
		return
	_perdu += dt
	if _perdu < 6.0: return
	global_position = depart.origin
	heading = depart.basis.get_euler().y
	spd = 0.0
	glisse = Vector2.ZERO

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
	body.rotation.x = lerpf(body.rotation.x, clampf(atan2(hb - hf, AXLE * 2.0) - accel * 0.0045, -0.5, 0.5), k)      # il se cabre en accélérant, plonge au freinage
	body.rotation.z = lerpf(body.rotation.z, clampf(atan2(hr - hl, 3.6) + braque * minf(absf(spd), 20.0) * 0.004, -0.4, 0.4), k)      # et penche dans les virages
	# caisse à la hauteur moyenne du sol sous les essieux ; l épave s affaisse
	var lift := clampf((hf + hb) * 0.5 - global_position.y, -1.2, 1.2) - (0.3 if dead else 0.0)
	if not dead: lift += sin(Time.get_ticks_msec() * 0.03) * 0.012 * minf(1.0, real / 5.0)
	body.position.y = lerpf(body.position.y, lift, k)
	for cs in hull: cs.transform = body.transform * Transform3D(Basis(), cs.get_meta("p"))
	# roues : elles tournent et suivent chacune le sol (suspension)
	_tourne = fmod(_tourne + (spd * dt) / WHEEL_R, TAU)
	for i in wheels.size():
		var w := wheels[i]
		# les deux trains avant braquent, les deux arrière à l opposé
		w.transform.basis = Basis(Vector3.UP, -braque * 0.42 * clampf(w.position.z / AXLE, -1.0, 1.0)) * Basis(Vector3.RIGHT, _tourne) * _roues[i]
		var g := w.global_position
		g.y = _ground(g)
		var y := clampf((body.global_transform.affine_inverse() * g).y + WHEEL_R, WHEEL_R - 0.3, WHEEL_R + 0.3)
		w.position.y = lerpf(w.position.y, y, minf(1.0, dt * 14.0))
		wheel_shapes[i].position = body.transform * w.position + Vector3.UP * 0.12
	poussiere.emitting = is_on_floor() and not glace and real > 5.0
	_son(dt, real)

# moteur électrique : pas de vitesses, un sifflement qui monte d un seul trait ; il devance un peu la vitesse quand on accélère
func _son(dt: float, real: float) -> void:
	var on := rider != null and not dead
	var v := clampf(absf(spd) / SPEED, 0.0, 1.0)
	var effort := clampf(absf(accel) / ACCEL, 0.0, 1.0) if on else 0.0
	regime = lerpf(regime, v + (0.05 * absf(_gaz) if on else 0.0), minf(1.0, dt * 9.0))
	var k := minf(1.0, dt * 9.0)
	sifflet.pitch_scale = 0.2 + regime * 1.0
	sifflet.volume_db = lerpf(sifflet.volume_db, (-21.0 + 12.0 * sqrt(regime) + 3.0 * effort) if on else -60.0, k)
	onduleur.pitch_scale = 0.45 + regime * 0.85
	onduleur.volume_db = lerpf(onduleur.volume_db, -40.0 + 31.0 * sqrt(effort) if on else -60.0, k)
	roulement.pitch_scale = 0.6 + regime * 0.6
	roulement.volume_db = lerpf(roulement.volume_db, -34.0 + 25.0 * sqrt(clampf(real / SPEED, 0.0, 1.0)) if is_on_floor() and real > 0.5 else -60.0, k)

# ---------------- dégâts, feu, explosion
func take_damage(dmg: float, _melee := false) -> void:
	if dead or gare: return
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
	if holo: holo.allume = false
	get_tree().create_timer(35.0, false).timeout.connect(func() -> void:
		if fire:
			Fx.extinguish(fire, 4.0)
			fire = null)
