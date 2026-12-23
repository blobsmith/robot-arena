class_name Player
extends Fighter
# Joueur : manette / clavier-souris, caméra à la 3e personne, visée et tir.
# Mêmes valeurs que la version JavaScript (updatePlayer, updateCam).

const JUMP := 10.5     # bond de robot sur Mars : ~3,5 m de haut
const AIR_G := 0.7     # gravité réduite en l air (vol plus long, plus flottant)

var sprint := false
var auto_move := Vector2.ZERO    # tests automatiques (x = côté, y = avant)
var auto_fire := false
var auto_aim := false
var cam: Camera3D
var step_t := 0.0
var cam_t := 0.0                 # distance caméra -> perso le long de la visée (les tirs l'ignorent)
var cam_kick := 0.0
var cam_roll := 0.0      # secousse du tir : l image s incline un peu, le viseur reste au centre
var fov := 72.0
var scoped := false
var mouse := Vector2.ZERO
var auto_ecran := false          # tests : bouclier relancé dès qu il est prêt
var modele := -1.0               # depuis combien de temps ○ est tenu (-1 : non)
var forme := Ecran.MUR           # forme choisie avec le regard
var apercu: MeshInstance3D
var ecran_non := 0.0             # l indicateur clignote : pas encore rechargé
var on_ice := false              # sur la glace du lac : on glisse
# double saut : contre un mur on grimpe aux réacteurs, sinon poussée vers l avant
const CLIMB_SPEED := 6.5
const CLIMB_MAX := 1.6           # durée max de grimpe (~10 m)
const BOOST_T := 0.9
const BOOST_SPEED := 22.0
const V_COURSE := 5.2       # vitesses au sol (m/s)
const V_SPRINT := 11.5
var air_jump := false            # double saut encore disponible pendant ce saut
var climb_t := -1.0              # >= 0 : en train de grimper
var mantle_t := 0.0              # passage du rebord
var wall_n := Vector3.ZERO
var boost_t := 0.0
var boost_dir := Vector3.ZERO
var spark_t := 0.0
var jets: Array[Node3D] = []
var jet_light: OmniLight3D
var jet_on := false
var dust_t := 0.0
var jet_snd: AudioStreamPlayer3D
var auto_jumps: Array = []       # tests : instants (s) où appuyer sur saut
var life_t := 0.0
# réserve des réacteurs (jauge) : la poussée en coûte une part, la grimpe la vide peu à peu
const FUEL_BOOST := 0.4
const FUEL_CLIMB := 0.55         # par seconde de grimpe
const FUEL_REFILL := 0.3         # par seconde au sol
var jet_fuel := 1.0
var fuel_wait := 0.0             # pause avant la recharge
var fuel_deny := 0.0             # la jauge clignote : pas assez de réserve
var frozen := false              # console ouverte ou cinématique : le perso ne bouge plus
var endgame: Endgame = null      # objectifs de fin de partie (□ / R : utiliser)
var near_pick: Pickup = null     # arme au sol à portée
var near_door: SlideDoor = null  # porte de bâtiment à portée
var near_vehicle: Buggy = null   # rover à portée (on peut monter)
var riding: Buggy = null         # buggy où l on est assis

func _ready() -> void:
	humain = true
	# perso choisi dans le menu de départ (robot blanc par défaut)
	_set_def(Settings.perso)
	super()
	sh = 50
	fname = "Toi"
	cam = Camera3D.new()
	cam.fov = 72
	cam.near = 0.08
	cam.far = 2600
	cam.top_level = true
	add_child(cam)
	cam.make_current()
	for i in 2:
		var j := Fx.jet()
		add_child(j)
		jets.append(j)
	jet_light = OmniLight3D.new()
	jet_light.light_color = Color("9fc8ff")
	jet_light.omni_range = 5.0
	jet_light.light_energy = 0.0
	add_child(jet_light)
	jet_snd = Sfx.attach("jet", self, -80.0, 6.0)

func grimpe() -> bool: return climb_t >= 0.0

func _dz(v: float, d := 0.12) -> float:
	var a := absf(v)
	if a < d: return 0.0
	return signf(v) * (a - d) / (1.0 - d)

func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.pressed and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		get_viewport().set_input_as_handled()
	elif e is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		mouse += e.relative

# ---------------- perso choisi (Perso.LIST) : modèle, taille, peinture
var pdef: Dictionary

func _set_def(i: int) -> void:
	pdef = Perso.get_def(i)
	perso_path = pdef.model
	height = pdef.height
	h_stand = pdef.h
	h_crouch = pdef.hc
	radius = pdef.r
	bulk = pdef.bulk
	start_gun = [pdef.gun, 1]

# change de perso en cours de route (après le menu de départ)
func apply_perso(i: int) -> void:
	if Perso.get_def(i).id == pdef.id: return
	_set_def(i)
	_load_model()
	(shape.shape as CapsuleShape3D).radius = radius
	h = -1.0
	_set_height(h_stand)
	give_start()

func _tune_model() -> void:
	Perso.tune(model, pdef.id, pdef.paint, pdef.own)

# touché : vibration ; réapparition après une élimination
const MAX_HP := 100
const MAX_SH := 50
var calm_t := 0.0          # temps depuis le dernier coup reçu
var charging_t := 0.0      # > 0 : on est à une borne de recharge
var _regen := 0.0

func damage(dmg: int, att: Fighter, head: bool) -> void:
	if (att != self and allied(att)) or Net.client(): return
	if not (att and att.humain): dmg = maxi(1, roundi(dmg * Settings.diff(Settings.DMG_TAKEN)))   # difficulté (pas entre joueurs en ligne)
	calm_t = 0.0
	super(dmg, att, head)
	_rumble(0.7, 0.5, 0.14)

func revive(pos: Vector3) -> void:
	clear_death_fire()
	global_position = pos
	velocity = Vector3.ZERO
	alive = true
	hp = 100
	sh = 50
	cur = ""
	reload_t = 0.0
	surs.clear()
	ancre = Vector3.INF
	modele = -1.0
	give_start()

# action proposée avec □ / R (affichée par le HUD)
func use_prompt() -> String:
	if not alive or frozen: return ""
	if riding: return "descendre du rover"
	if endgame and endgame.prompt != "": return endgame.prompt
	if near_pick and is_instance_valid(near_pick):
		return ("prendre " if free_slot() > 0 else "échanger contre ") + near_pick.label()
	if near_door and is_instance_valid(near_door): return near_door.label()
	if near_vehicle and is_instance_valid(near_vehicle): return near_vehicle.label()
	return ""

func _act(a: String) -> bool:
	return Input.is_action_pressed(a)

# bouclier : remonte tout seul après quelques secondes sans être touché… sauf s il est complètement vide
# (il faut alors une borne de recharge dans un bâtiment)
func _shield_regen(dt: float) -> void:
	calm_t += dt
	if Net.client() or not alive or sh <= 0 or sh >= MAX_SH or calm_t < Settings.diff(Settings.REGEN_DELAY): return
	_regen += Settings.diff(Settings.REGEN_RATE) * dt
	var n := int(_regen)
	if n > 0:
		_regen -= n
		sh = mini(MAX_SH, sh + n)

func shield_max() -> int: return MAX_SH
func hp_max() -> int: return MAX_HP

# stick gauche + ZQSD (y : -1 = vers l avant)
func _deplacement() -> Vector2:
	var mx := _dz(Input.get_joy_axis(0, JOY_AXIS_LEFT_X), 0.1)
	var my := _dz(Input.get_joy_axis(0, JOY_AXIS_LEFT_Y), 0.1)
	if Input.is_physical_key_pressed(KEY_D): mx += 1
	if Input.is_physical_key_pressed(KEY_A): mx -= 1
	if Input.is_physical_key_pressed(KEY_W): my -= 1
	if Input.is_physical_key_pressed(KEY_S): my += 1
	if auto_move != Vector2.ZERO:
		mx = auto_move.x
		my = -auto_move.y
	return Vector2(mx, my)

func _physics_process(dt: float) -> void:
	var S := Settings
	_shield_regen(dt)
	charging_t = maxf(0.0, charging_t - dt)
	if not alive:
		velocity = Vector3(0, velocity.y - GRAV * dt, 0)
		move_and_slide()
		return
	if frozen:
		velocity = Vector3(0, velocity.y - GRAV * dt, 0)
		spd = 0.0
		mouse = Vector2.ZERO
		aiming = false
		move_and_slide()
		return
	# --- visée (stick droit + souris + flèches)
	var rx := _dz(Input.get_joy_axis(0, JOY_AXIS_RIGHT_X))
	var ry := _dz(Input.get_joy_axis(0, JOY_AXIS_RIGHT_Y))
	if Input.is_physical_key_pressed(KEY_LEFT): rx -= 0.7
	if Input.is_physical_key_pressed(KEY_RIGHT): rx += 0.7
	if Input.is_physical_key_pressed(KEY_UP): ry -= 0.6
	if Input.is_physical_key_pressed(KEY_DOWN): ry += 0.6
	var curve := func(v: float) -> float: return 0.35 * v + 0.65 * v * absf(v)
	var k: float = (S.ads * (0.4 if scoped else 1.0)) if aiming else 1.0
	var kx := k * 0.65 if aiming else k
	var lx: float = curve.call(rx) * S.sens_h * 0.75 * dt * kx + mouse.x * 0.0022 * S.sens_h / 5.0 * kx
	var ly: float = curve.call(ry) * S.sens_v * 0.6 * dt * k + mouse.y * 0.0022 * S.sens_v / 5.0 * k
	mouse = Vector2.ZERO
	if S.invert: ly = -ly
	yaw -= lx
	pitch = clampf(pitch - ly, -1.45, 1.45)

	# --- bouclier (○) : appui court, un mur ; tenu, on le modèle avec le regard et il part quand on relâche
	ecran_non = maxf(0.0, ecran_non - dt)
	if auto_ecran: leve_ecran()
	if Input.is_action_just_pressed("bouclier"):
		if charges >= 1.0:
			modele = 0.0
			forme = Ecran.MUR
		else: ecran_non = 0.4
	if modele >= 0.0:
		modele += dt
		if modelage(): forme = Ecran.regard(pitch, forme)
		if not Input.is_action_pressed("bouclier"):
			modele = -1.0
			if leve_ecran(forme): _rumble(0.35, 0.3, 0.12)
	_montre()
	var w := wpn()
	var gunh: bool = w.has("dmg")
	_recharge_vides(dt)
	if Input.is_action_just_pressed("next"): next_slot(1)
	if Input.is_action_just_pressed("prev"): next_slot(-1)
	aiming = (_act("aim") or auto_aim) and gunh and reload_t <= 0
	scoped = aiming and w.get("scope", false)
	near_pick = null
	var pd := 2.2
	for n in get_tree().get_nodes_in_group("pickups"):
		var d := (n as Node3D).global_position.distance_to(global_position)
		if d < pd:
			pd = d
			near_pick = n
	near_door = null
	for n in get_tree().get_nodes_in_group("doors"):
		if (n as SlideDoor).near(global_position) and not (n as SlideDoor).locked:
			near_door = n
			break
	near_vehicle = null
	if not riding:
		for n in get_tree().get_nodes_in_group("vehicles"):
			if (n as Buggy).can_ride(self):
				near_vehicle = n
				break
	if Input.is_action_just_pressed("reload"):
		if riding: riding.dismount()
		elif endgame and endgame.prompt != "": endgame.use()
		elif near_pick: near_pick.collect(self)
		elif near_door: near_door.toggle()
		elif near_vehicle: near_vehicle.mount(self)
		else: start_reload()
	if _act("fire") or auto_fire:
		if w.get("auto", false) or Input.is_action_just_pressed("fire") or auto_fire:
			if shoot(cam.global_position, _aim_dir(), cam_t, aiming):
				var big: bool = w.has("pel") or w.has("scope")
				var mini: bool = cur_item().t == "minigun"
				cam_kick += 0.035 if big else (0.014 if mini else 0.009)
				cam_roll = (-1.0 if cam_roll > 0.0 else 1.0) * randf_range(0.5, 1.0) * (0.011 if mini else (0.012 if big else 0.005))
				pitch = clampf(pitch + (0.035 if w.has("pel") else 0.005), -1.45, 1.45)
				_rumble(0.8 if w.has("pel") else (0.6 if mini else 0.35), 0.5 if (w.has("pel") or mini) else 0.25, 0.11 if w.has("pel") else (0.07 if mini else 0.045))

	# --- assis dans le buggy : on conduit avec les touches de déplacement, on vise et on tire ; sauter = descendre
	if riding:
		if not is_instance_valid(riding) or riding.dead:
			riding = null
			seated = false
			face_lock = false
		else:
			crouch = false
			seated = true
			seat_floor = Buggy.SEAT_Y - Buggy.FLOOR_Y
			face_lock = true
			face_yaw = riding.forward_yaw()
			seat_tilt = riding.tilt()
			sprint = false
			_set_height(h_crouch)
			var c := _deplacement()
			riding.conduire(-c.y, c.x)
			if Input.is_action_just_pressed("jump"): riding.dismount()
			return

	# --- déplacement (stick gauche + ZQSD)
	var dep := _deplacement()
	var mx := dep.x
	var my := dep.y
	var mag := Vector2(mx, my).length()
	if mag > 1:
		mx /= mag; my /= mag; mag = 1
	if Input.is_action_just_pressed("sprint"):
		sprint = true; crouch = false
	if S.auto_run and mag > 0.9 and my < -0.5 and not crouch: sprint = true
	if mag < 0.2: sprint = false
	var fwd := -my >= mag * 0.7
	if has_flag: sprint = false        # le drapeau est encombrant
	var sprinting := sprint and fwd and not aiming and not (_act("fire") and gunh)
	if Input.is_action_just_pressed("crouch"):
		crouch = not crouch
		if crouch: sprint = false
	var sp := 2.2 if crouch else (V_SPRINT if sprinting else V_COURSE)
	if aiming: sp = minf(sp, 3.6)
	sp *= 1.0 - 0.35 * frost   # le givre ralentit
	life_t += dt
	var jp := Input.is_action_just_pressed("jump")
	if auto_jumps.size() and life_t >= float(auto_jumps[0]):
		auto_jumps.pop_front()
		jp = true
	if is_on_floor() and climb_t < 0.0: air_jump = true
	fuel_deny = maxf(0.0, fuel_deny - dt)
	if boost_t > 0.0 or climb_t >= 0.0: fuel_wait = 0.6
	elif is_on_floor():
		fuel_wait -= dt
		if fuel_wait <= 0.0: jet_fuel = minf(1.0, jet_fuel + FUEL_REFILL * dt)
	if jp:
		if is_on_floor():
			velocity.y = JUMP
			crouch = false
			Sfx.at("jump", global_position, -4.0)
		elif air_jump and climb_t < 0.0:
			air_jump = false
			_air_action(mx, my)
	_set_height(h_crouch if crouch else h_stand)

	var f2 := Vector3(sin(yaw), 0, cos(yaw))
	var r := Vector3(-cos(yaw), 0, sin(yaw))
	var v := (f2 * -my + r * mx) * sp
	if on_ice and is_on_floor():
		var g := 1.0 - exp(-dt * 1.4)
		velocity.x = lerpf(velocity.x, v.x * 1.15, g)
		velocity.z = lerpf(velocity.z, v.z * 1.15, g)
	else:
		velocity.x = v.x
		velocity.z = v.z
	velocity.y -= GRAV * (AIR_G if not is_on_floor() else 1.0) * dt
	if boost_t > 0.0:
		boost_t -= dt
		var bk := boost_t / BOOST_T
		var bv := boost_dir * BOOST_SPEED
		velocity.x = lerpf(v.x, bv.x, 0.35 + 0.65 * bk)
		velocity.z = lerpf(v.z, bv.z, 0.35 + 0.65 * bk)
		velocity.y += GRAV * AIR_G * dt * 0.5 * bk   # les réacteurs portent un peu
		if is_on_floor() and boost_t < BOOST_T - 0.15: boost_t = 0.0
	if climb_t >= 0.0: _climb(dt)
	_update_jets(dt)
	move_and_slide()
	_debloque(Vector2(v.x, v.z), dt)
	on_ice = false
	for i in get_slide_collision_count():
		var c := get_slide_collision(i)
		var o := c.get_collider()
		if o is Node and (o as Node).is_in_group("ice") and c.get_normal().y > 0.5: on_ice = true

	var hv := Vector2(get_real_velocity().x, get_real_velocity().z)
	spd = lerpf(spd, hv.length(), 0.25)
	if hv.length() > 0.05: mdir = wrapf(atan2(hv.x, hv.y) - yaw, -PI, PI)
	# pas et atterrissages
	if is_on_floor():
		if air_t > 0.35: Sfx.at("land", global_position, -4.0)
		var hs := Vector2(get_real_velocity().x, get_real_velocity().z).length()
		if hs > 1.0:
			step_t -= dt
			if step_t <= 0.0:
				step_t = pas_t if hs > 1.7 else 0.5
				Sfx.at("step", global_position, -12.0, 1.0, 3.0)
	air_t = 0.0 if is_on_floor() else air_t + dt
	if global_position.y < -30: global_position = Vector3(0, 2, 0)

# double saut en l air : grimpe si un mur est devant, sinon poussée des réacteurs
func _air_action(mx: float, my: float) -> void:
	var f2 := Vector3(sin(yaw), 0, cos(yaw))
	var r := Vector3(-cos(yaw), 0, sin(yaw))
	var dir := f2 * -my + r * mx
	dir = dir.normalized() if dir.length() > 0.2 else f2
	var hh := _wall_ray(global_position + Vector3.UP * h * 0.55, dir, radius + 1.0)
	if hh and absf(hh.normal.y) < 0.45:
		if jet_fuel < 0.08:
			_no_fuel()
			return
		wall_n = Vector3(hh.normal.x, 0, hh.normal.z).normalized()
		climb_t = 0.0
		mantle_t = 0.0
		boost_t = 0.0
		Sfx.at("jump", global_position, -4.0, 1.2)
	else:
		if jet_fuel < FUEL_BOOST - 0.001:
			_no_fuel()
			return
		jet_fuel -= FUEL_BOOST
		boost_t = BOOST_T
		boost_dir = dir
		pousse_t = 0.0
		velocity.y = maxf(velocity.y, 0.0) * 0.4 + 7.5   # vraie impulsion vers le haut
		Sfx.at("jump", global_position, -2.0, 0.8)

# sécurité : coincé dans un recoin. S il pousse dans tous les sens pendant 4 s sans avancer, retour au dernier endroit libre
var surs: Array[Vector3] = []       # derniers endroits où il a marché, tous les 2 m
var ancre := Vector3.INF
var ancre_t := 0.0
var ancre_cotes := 0                # directions essayées (un bit par quart de tour)
func _debloque(v: Vector2, dt: float) -> void:
	var p := global_position
	if is_on_floor() and (surs.is_empty() or surs[-1].distance_to(p) > 2.0):
		surs.append(p)
		if surs.size() > 8: surs.pop_front()
	if ancre.distance_to(p) > 0.9:
		ancre = p
		ancre_t = 0.0
		ancre_cotes = 0
	if v.length() < 1.0: return
	ancre_t += dt
	ancre_cotes |= 1 << (int(floorf(v.angle() / (PI / 2))) & 3)
	if ancre_t < 4.0 or ancre_cotes != 15: return
	for i in range(surs.size() - 1, -1, -1):
		if surs[i].distance_to(p) < 1.8: continue
		global_position = surs[i] + Vector3.UP * 0.1
		velocity = Vector3.ZERO
		surs.resize(i)
		ancre = Vector3.INF
		Sfx.at("signal", global_position, -4.0, 1.0, 5.0)
		return

# une arme vide se recharge toute seule, sans attendre qu on tire ; celle qui est rangée aussi
var range_t := 0.0
func _recharge_vides(dt: float) -> void:
	var it = cur_item()
	if it != null and it.has("mag") and it.mag <= 0 and beam_t <= 0.0: start_reload()
	var vide := -1
	for i in range(1, inv.size()):
		if i != slot and inv[i] != null and inv[i].has("mag") and inv[i].mag <= 0: vide = i
	if vide < 0:
		range_t = 0.0
		return
	range_t += dt
	var st := Weapons.stat(inv[vide])
	if range_t < float(st.rel): return
	range_t = 0.0
	var n := int(minf(st.mag, reserve(st.ammo)))
	inv[vide].mag += n
	if not ammo_inf: ammo[st.ammo] -= n

# ○ tenu assez longtemps : la forme se choisit (dans le rover, toujours un mur)
func modelage() -> bool: return modele > Ecran.SEUIL and not riding

# la forme choisie, en transparence là où elle ira
func _montre() -> void:
	var v := alive and modelage()
	if apercu: apercu.visible = v
	if not v: return
	if apercu == null:
		apercu = MeshInstance3D.new()
		apercu.top_level = true
		apercu.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(apercu)
	if apercu.get_meta("forme", -1) != forme:
		apercu.set_meta("forme", forme)
		apercu.mesh = Ecran._fabrique(forme)[0]
		apercu.material_override = Ecran.matiere(Ecran.BLEU, forme, true)
	apercu.global_transform = Ecran.pose(self, forme)

func _no_fuel() -> void:
	fuel_deny = 0.8
	Sfx.at("refus", global_position, -4.0)

func _wall_ray(o: Vector3, d: Vector3, dist: float) -> Dictionary:
	var q := PhysicsRayQueryParameters3D.create(o, o + d * dist, 1, [get_rid()])
	return get_world_3d().direct_space_state.intersect_ray(q)

func _end_climb() -> void:
	climb_t = -1.0
	mantle_t = 0.0
	face_lock = false

func _climb(dt: float) -> void:
	climb_t += dt
	face_lock = true
	face_yaw = atan2(-wall_n.x, -wall_n.z)
	if mantle_t > 0.0:
		# passage du rebord : on monte jusqu à ce que les pieds dépassent, puis on avance par-dessus
		var feet := _wall_ray(global_position + Vector3.UP * 0.3, -wall_n, radius + 0.8)
		if feet:
			velocity = Vector3.UP * CLIMB_SPEED - wall_n * 0.5
			if climb_t > CLIMB_MAX + 0.6:
				_end_climb()
				velocity = wall_n * 2.0
		else:
			mantle_t -= dt
			velocity = -wall_n * 4.5 + Vector3.UP * 1.0
			if mantle_t <= 0.0: _end_climb()
		return
	var body := _wall_ray(global_position + Vector3.UP * h * 0.5, -wall_n, radius + 1.0)
	if not body:
		_end_climb()
		return
	var hand := _wall_ray(global_position + Vector3.UP * (h + 0.3), -wall_n, radius + 1.0)
	if not hand:
		mantle_t = 0.35   # plus de mur à hauteur des mains : on est en haut
		Sfx.at("land", global_position, -6.0, 1.3)
		return
	jet_fuel = maxf(0.0, jet_fuel - FUEL_CLIMB * dt)
	if climb_t > CLIMB_MAX or jet_fuel <= 0.0:
		if jet_fuel <= 0.0: fuel_deny = 0.8
		_end_climb()   # trop haut : les réacteurs lâchent
		velocity = wall_n * 2.0
		return
	velocity = Vector3.UP * CLIMB_SPEED - wall_n * 1.5
	spark_t -= dt
	if spark_t <= 0.0:
		spark_t = 0.07
		Fx.spark(body.position + Vector3.UP * randf_range(0.3, 0.9), wall_n, Color(1.0, 0.7, 0.3), 3)

# flammes des réacteurs dans le dos, lumière et son
func _update_jets(dt: float) -> void:
	var on := alive and (boost_t > 0.0 or climb_t >= 0.0)
	jet_on = on
	jet_light.light_energy = move_toward(jet_light.light_energy, 1.2 if on else 0.0, dt * 20.0)
	# poussière soulevée quand le sol est proche
	if on:
		dust_t -= dt
		if dust_t <= 0.0:
			dust_t = 0.12
			var g := _wall_ray(global_position + Vector3.UP * 0.5, Vector3.DOWN, 4.0)
			if g: Fx.dust(g.position)
	jet_snd.volume_db = move_toward(jet_snd.volume_db, -4.0 if on else -80.0, dt * (300.0 if on else 120.0))

# jets d air collés sous les pieds (os du squelette, après l animation), toujours vers le bas
func _place_jets() -> void:
	var feet := ["LeftToeBase", "RightToeBase"] if bones.get("LeftToeBase", -1) >= 0 else ["LeftFoot", "RightFoot"]
	for i in jets.size():
		# après la poussée, de petits coups de réacteur, un pied puis l autre, le tiennent en l air
		var petit := not jet_on and alive and vol_w > 0.5 and pousse_t < 8.0 and fmod(vol_t + i * 0.42, 0.84) < 0.20
		jets[i].visible = jet_on or petit
		if not jets[i].visible or bones.get(feet[i], -1) < 0: continue
		var a := _hand(feet[i])
		var b := _hand(["LeftFoot", "RightFoot"][i])
		jets[i].global_position = a.lerp(b, 0.5) + Vector3.DOWN * 0.05
		jets[i].global_basis = Basis.IDENTITY.scaled(Vector3(1.0, randf_range(0.8, 1.15), 1.0) * (0.55 if petit else 1.0))
	jet_light.global_position = global_position + Vector3.UP * 0.2

# le rayon va vers ce qui est sous le viseur
func beam_target() -> Vector3:
	var d := _aim_dir()
	var o := cam.global_position + d * cam_t
	var hh := _ray(o, d, 150.0)
	return hh.position if hh else o + d * 150.0

# l arme se règle sur ce qui est sous le viseur (jamais plus près que le bout du canon)
func aim_point() -> Vector3:
	var d := _aim_dir()
	var o := cam.global_position + d * cam_t
	var hh := _ray(o, d, 150.0)
	return o + d * maxf(o.distance_to(hh.position) if hh else 150.0, 5.0)

func _aim_dir() -> Vector3:
	var cp := cos(pitch)
	return Vector3(sin(yaw) * cp, sin(pitch), cos(yaw) * cp)

func _rumble(weak: float, strong: float, dur: float) -> void:
	if Settings.vibration: Input.start_joy_vibration(0, weak, strong, dur)

func _set_height(nh: float) -> void:
	if is_equal_approx(nh, h): return
	h = nh
	(shape.shape as CapsuleShape3D).height = h
	shape.position.y = h / 2

func _process(dt: float) -> void:
	animate(dt)
	_place_jets()
	# caméra : derrière l'épaule droite, rapprochée si un mur gêne (comme updateCam en JS)
	var f := _aim_dir()
	var r := Vector3(-cos(yaw), 0, sin(yaw))
	var pv := global_position + Vector3(0, h - 0.15, 0)
	var dist := 2.7 if aiming else 3.6
	var want := pv + r * (1.15 if aiming else 0.95) - f * dist + Vector3(0, 0.6, 0)
	if riding:   # en rover : plus haut et plus loin, par-dessus le module cargo
		want = pv + r * 0.6 - f * (4.2 if aiming else 5.6) + Vector3(0, 2.1, 0)
	var q := PhysicsRayQueryParameters3D.create(pv, want, 1, [get_rid(), ride_rid] if ride_rid.is_valid() else [get_rid()])
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	var pos := want
	if hit:
		pos = pv + (want - pv).normalized() * maxf(0.2, pv.distance_to(hit.position) - 0.25)
	cam.global_position = pos
	cam.look_at(pos + f, Vector3.UP)
	if cam_kick > 0:
		cam.rotate_object_local(Vector3.RIGHT, cam_kick)
		cam_kick *= exp(-dt * 16)
	if absf(cam_roll) > 0.0002:
		cam.rotate_object_local(Vector3.BACK, cam_roll)
		cam_roll *= exp(-dt * 14)
	cam_t = maxf(0.0, (pv - pos).dot(f)) + 0.3
	if debug_cam != Vector3.ZERO:
		cam.global_position = global_position + debug_cam
		cam.look_at(global_position + Vector3(0, 1.3, 0), Vector3.UP)
	fov = lerpf(fov, (16.0 if scoped else 48.0) if aiming else (72.0 + 16.0 * clampf(absf(riding.spd) / Buggy.SPEED, 0.0, 1.0) if riding else 82.0 if sprint and spd > 6 else 72.0), 0.15)
	cam.fov = fov

# caméra de test (--cam=x,y,z) : regarde le perso depuis un point fixe relatif à lui
var debug_cam := Vector3.ZERO
