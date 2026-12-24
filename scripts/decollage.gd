class_name Decollage
extends Node3D
# Départ de la mission 3 : le chasseur flotte au-dessus du rail, son rayon bleu emporte le robot, le chariot de catapulte vient
# se placer dessous, le chasseur s y pose, la porte s ouvre et la catapulte lance le chasseur dans le vide. Ensuite le joueur a les commandes, sans coupure. ✕ ou Espace pour passer.

signal parti      # le joueur a les commandes

const T_COURSE := 0.3        # il se met à courir
const VIT_COURSE := 5.2
const T_RAYON := 2.9         # le rayon s allume
const T_MONTE := 4.3         # il emporte le robot
const D_MONTE := 2.2
const T_POSE := 6.7          # le chariot arrive, le chasseur descend dessus
const T_CALE := 8.8          # verrouillé sur le chariot
const T_MOTEUR := 9.2        # allumage, la porte s ouvre
const T_POSTE := 12.2        # caméra de vol, derrière le chasseur
const T_TIR := 13.9
const PASSE := 125.0         # vitesse à la sortie (m/s)
# trajet au sol : par la gauche, jusque sous le ventre
const VOL_BAS := 7.4         # hauteur du chasseur pendant que le rayon travaille
const RECUL := 13.0          # le chariot attend plus loin sur le rail
const TRAJET := [Vector2(-12.5, 28.0), Vector2(-7.0, 37.0), Vector2(0.0, HangarVol.PLACE - 0.4)]

var vol: Vol
var hangar: HangarVol
var t := 0.0
var fini := false
var robot: Robot
var _cam: Camera3D
var _voile: MissionStation.Voile
var _couche: CanvasLayer
var _verriere: Node3D
var _pilote: Node3D
var _souffle: AudioStreamPlayer3D
var _rayon: Rayon
var _jets: Array[MeshInstance3D] = []
var _haut := 1.0             # 1 : en vol au-dessus du rail, 0 : posé sur le chariot
var _loin := 1.0             # 1 : le chariot attend plus loin
var _sonde: ReflectionProbe
var _sur_rail := 0.0         # mètres parcourus
var _v := 0.0
var _apres := 0.0
var lache := false          # la touche « passer » doit d abord être relâchée (menu, pause)

# le robot du joueur, animé comme en jeu mais déplacé par la scène
class Robot extends Fighter:
	var def: Dictionary
	var pose_sol := true
	func _init(d: Dictionary) -> void:
		def = d
		perso_path = d.model
		height = d.height
		h_stand = d.h
		h_crouch = d.hc
		radius = d.r
		bulk = d.bulk
	func _ready() -> void:
		super()
		remove_from_group("fighters")
		collision_layer = 0
		collision_mask = 0
		init_inv([Weapons.new_weapon(def.gun, 1)], {}, true)
		for i in 20: animate(0.05)
	func _tune_model() -> void: Perso.tune(model, def.id, def.paint, def.own)
	func au_sol() -> bool: return pose_sol
	func _aura_col() -> Color: return AURA_PLAYER

func _init(v: Vol, h: HangarVol) -> void:
	vol = v
	hangar = h

func _pt(x: float, y: float, z: float) -> Vector3: return hangar.global_transform * StationSalles.at(x, y, z)

func _ready() -> void:
	var j := vol.joueur
	vol.soleil.visible = false      # porte fermée : aucun rayon ne doit entrer
	j.gele = true
	j.gaz = 0.0
	j.vit = 0.0
	j.vel = Vector3.ZERO
	j.moteur.stop()
	j._coque_mi.mesh = ChasseurModele.maillage("nous_coque")
	ChasseurModele.feux(j._coque_mi, false)
	for x in j._flammes: x.visible = false
	j._lueur.visible = false
	_verriere = _morceau("nous_verriere")
	_pilote = _morceau("nous_pilote")
	_pilote.visible = false
	_rayon = Rayon.du_chasseur(VOL_BAS)
	j.modele.add_child(_rayon)
	for i in 4:      # petits jets vers le bas : ils le tiennent en l air
		var c := ChasseurModele.petit_jet()
		c.position = Vector3(1.9 * (1 if i % 2 else -1), -0.85, -1.2 if i < 2 else 4.0)
		j.modele.add_child(c)
		_jets.append(c)
	_souffle = Sfx.attach("propulseur", j, -6.0, 22.0)
	_place()
	robot = Robot.new(Perso.get_def(Settings.perso))
	add_child(robot)
	_marche(0.0, 0.0)
	_cam = Camera3D.new()
	_cam.far = 60000.0
	_cam.near = 0.1
	add_child(_cam)
	_cam.make_current()
	_couche = CanvasLayer.new()
	_couche.layer = 5
	add_child(_couche)
	_voile = MissionStation.Voile.new()
	_couche.add_child(_voile)
	_voile.vers(0.0, 1.2)
	_voile.lieu("Hangar des chasseurs", "Des vaisseaux rouges bloquent l’anneau. À toi de décoller.")
	_voile.passer = true
	hangar._regle(0, 0.15)
	hangar._regle(1, 0.15)
	hangar._regle(2, 0.05)
	hangar.allume(0)
	_plus_tard(0.5, hangar.allume.bind(1))
	_plus_tard(1.1, hangar.allume.bind(2))
	_plus_tard(2.4, _reflets)
	_reflets()

func _plus_tard(s: float, f: Callable) -> void:
	get_tree().create_timer(s, false).timeout.connect(func() -> void:
		if not fini: f.call())

func _morceau(g: String) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = ChasseurModele.maillage(g)
	vol.joueur.modele.add_child(mi)
	return mi

# les tôles reflètent le hangar
func _reflets() -> void:
	if _sonde == null:
		_sonde = ReflectionProbe.new()
		_sonde.interior = true
		_sonde.ambient_mode = ReflectionProbe.AMBIENT_DISABLED
		_sonde.max_distance = 140.0
		_sonde.box_projection = true
		_sonde.size = Vector3(HangarVol.LH * 2 + 1.0, HangarVol.HH + 1.0, HangarVol.PH + 1.0)
		add_child(_sonde)
	_sonde.global_position = _pt(0, HangarVol.HH / 2 + randf() * 0.02, HangarVol.PH / 2)

func _place() -> void:
	var j := vol.joueur
	j.global_transform = Transform3D(hangar.global_basis, _pt(0, lerpf(HangarVol.HAUT, VOL_BAS + sin(t * 1.7) * 0.07, _haut), HangarVol.PLACE + _sur_rail))
	hangar.chariot.position = StationSalles.at(0, 0, minf(HangarVol.PLACE + _sur_rail + RECUL * _loin, HangarVol.BUTEE))
	j.vise = Vector2.ZERO
	j.tour = Vector3.ZERO

# ------------------------------------------------------------ le robot
func _marche(dt: float, d: float) -> void:
	var a: Vector2 = TRAJET[0]
	var b := a
	for i in TRAJET.size() - 1:
		a = TRAJET[i]
		b = TRAJET[i + 1]
		var l := a.distance_to(b)
		if d <= l or i == TRAJET.size() - 2:
			var p := a.lerp(b, minf(d / l, 1.0))
			var bouge := d > 0.0 and d < l
			robot.spd = VIT_COURSE if bouge else 0.0
			robot.global_position = _pt(p.x, 0, p.y)
			var vers := (b - a) if d <= l else Vector2(-0.6, 1.0)      # arrivé : il attend dans la lumière
			robot.yaw = lerp_angle(robot.yaw, atan2(vers.x, -vers.y), 1.0 if dt <= 0.0 else 1.0 - exp(-dt * 7.0))
			break
		d -= l

func _monte(u: float, dt: float) -> void:
	u = lerpf(u * u, smoothstep(0.0, 1.0, u), 0.5)
	robot.global_position = _rayon.porte(u, t)
	robot.pose_sol = u <= 0.0
	robot.air_t += dt
	robot.spd = 0.0
	robot.yaw += dt * 0.6
	robot.reduit = _rayon.fond(robot.global_position.y - _rayon.sol().y, robot.height)

# ------------------------------------------------------------ déroulement
func _process(dt: float) -> void:
	if fini:
		_ensuite(dt)
		return
	var avant := t
	t += dt
	var j := vol.joueur
	if not Input.is_action_pressed("jump"): lache = true
	elif lache and t > 0.6:
		_passe()
		return
	var le := func(s: float) -> bool: return avant < s and t >= s
	# ---- robot
	if robot:
		if t < T_MONTE: _marche(dt, maxf(t - T_COURSE, 0.0) * VIT_COURSE)
		else: _monte(clampf((t - T_MONTE) / D_MONTE, 0.0, 1.0), dt)
		robot.animate(dt)
		if robot.spd > 1.0 and int(avant * 2.9) != int(t * 2.9): Sfx.at("step", robot.global_position, 2.0, 0.8, 12.0)
	if le.call(T_RAYON): _rayon.allumer(true)
	if le.call(T_MONTE): Sfx.at("rayon", _rayon.sol() + Vector3.UP * 2.0, 2.0, 1.0, 16.0)
	if le.call(T_MONTE + D_MONTE):
		robot.queue_free()
		robot = null
		_pilote.visible = true
		_rayon.allumer(false)
	# ---- le chariot vient dessous, le chasseur s y pose
	if le.call(T_POSE - 0.4): Sfx.at("door", _pt(0, 0.5, HangarVol.PLACE + 8.0), 2.0, 0.5, 30.0)
	_loin = 1.0 - smoothstep(T_POSE - 0.4, T_POSE + 0.8, t)
	_haut = 1.0 - smoothstep(T_POSE + 0.5, T_CALE, t)
	for c in _jets: c.scale = Vector3(1, randf_range(1.2, 1.6) * _haut + 0.01, 1)
	if le.call(T_CALE):
		Sfx.at("amarrage", j.global_position, 5.0, 0.7, 24.0)
		j.secousse = 0.3
		_arrete_jets()
	# ---- moteurs et porte
	if le.call(T_MOTEUR):
		_entier()
		hangar.alarme(true)
		Sfx.ui("alarm", -8.0, 0.6)
		Sfx.at("door", _pt(0, 5, HangarVol.PH), 8.0, 0.45, 60.0)
		create_tween().tween_property(hangar, "ouverture", 1.0, 3.6).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	if le.call(T_MOTEUR + 0.5):
		_allume()
		j.moteur.play()
		Sfx.at("rocket", j.global_position, 0.0, 0.7, 20.0)
	if t > T_MOTEUR + 0.5 and _v == 0.0:
		j.gaz = lerpf(j.gaz, 0.55 if t < T_TIR - 0.9 else 1.5, 1.0 - exp(-dt * 2.4))
		hangar.course = fposmod((t - T_MOTEUR) * 0.9, 1.0)
	if le.call(T_TIR - 0.9): j.secousse = 0.25
	# ---- catapulte
	if le.call(T_TIR):
		Sfx.at("canon_vol", j.global_position, 4.0, 0.7, 60.0)
		Sfx.ui("jet_vanne", 0.0, 0.5)
		Input.start_joy_vibration(0, 0.6, 1.0, 0.9)
	if t >= T_TIR:
		var long := HangarVol.PH - HangarVol.PLACE
		if _sur_rail < long: _v = minf(_v + PASSE * PASSE / (2.0 * long) * dt, PASSE)
		var a := _sur_rail
		_sur_rail += _v * dt
		if a < HangarVol.BUTEE - HangarVol.PLACE and _sur_rail >= HangarVol.BUTEE - HangarVol.PLACE:
			Sfx.at("amarrage", _pt(0, 0, HangarVol.BUTEE), 6.0, 0.6, 40.0)
		j.gaz = 1.5
		j.vit = _v
		j.vel = j.avant() * _v
		j.secousse = maxf(j.secousse, 0.42)
		_place()
		if _sur_rail > long + 45.0:
			_commandes()
			return
	else: _place()
	_cadre(j)

# plan par plan
func _cadre(j: VolJoueur) -> void:
	if t >= T_POSTE:
		if _cam.current:
			vol._cam_b = j.global_basis
			vol.cam.make_current()
			_voile.noir = 0.55      # petit fondu entre les plans
			_voile.vers(0.0, 0.25)
		return
	var u := 0.0
	if t < 3.4:      # le hangar, le robot qui court vers le rayon
		u = t / 3.4
		_cam.fov = 60.0
		_vue(_pt(lerpf(-15.0, -14.0, u), lerpf(3.0, 2.4, u), lerpf(57.0, 54.0, u)), _pt(lerpf(-4.5, -3.0, u), 4.2, lerpf(36.0, 39.0, u)))
	elif t < T_POSE - 0.5:      # le rayon l emporte
		u = (t - 3.4) / (T_POSE - 3.9)
		_cam.fov = 58.0
		_vue(_pt(lerpf(-8.6, -7.8, u), 1.6, lerpf(48.0, 47.0, u)), _pt(0, lerpf(3.0, 4.6, smoothstep(0.25, 0.9, u)), 40.0))
	elif t < T_MOTEUR:      # le chariot se glisse dessous, il se pose
		u = (t - T_POSE + 0.5) / (T_MOTEUR - T_POSE + 0.5)
		_cam.fov = 55.0
		_vue(_pt(lerpf(-13.0, -12.0, u), lerpf(2.6, 2.2, u), lerpf(53.0, 51.5, u)), _pt(0, lerpf(4.4, 2.8, u), 42.0))
	else:      # les réacteurs s allument, la porte s ouvre au fond
		u = (t - T_MOTEUR) / (T_POSTE - T_MOTEUR)
		_cam.fov = 55.0
		_vue(_pt(lerpf(-8.6, -7.0, u), lerpf(2.0, 3.0, u), lerpf(26.5, 25.5, u)), _pt(1.0, 4.2, 60.0))
	var s := j.secousse
	if s > 0.0: _cam.translate_object_local(Vector3(randf_range(-1, 1), randf_range(-1, 1), 0) * 0.08 * s)

func _vue(p: Vector3, vers: Vector3) -> void: _cam.look_at_from_position(p, vers, Vector3.UP)

func _entier() -> void:      # le chasseur redevient d une seule pièce
	if _verriere == null: return
	for i in vol.joueur._coque_mi.mesh.get_surface_count(): vol.joueur._coque_mi.set_surface_override_material(i, null)
	vol.joueur._coque_mi.mesh = ChasseurModele.maillage("nous")
	ChasseurModele.feux(vol.joueur._coque_mi, false)
	_verriere.queue_free()
	_pilote.queue_free()
	_verriere = null
	_pilote = null
	_haut = 0.0
	_loin = 0.0
	_arrete_jets()
	_rayon.queue_free()

func _arrete_jets() -> void:
	for c in _jets: c.queue_free()
	_jets.clear()
	if is_instance_valid(_souffle): _souffle.queue_free()
	_souffle = null

func _allume() -> void:
	ChasseurModele.feux(vol.joueur._coque_mi, true)
	vol.soleil.visible = true
	for x in vol.joueur._flammes: x.visible = true
	vol.joueur._lueur.visible = true

func _passe() -> void:
	_entier()
	_allume()
	if robot: robot.queue_free()
	robot = null
	hangar.ouverture = 1.0
	_sur_rail = HangarVol.PH - HangarVol.PLACE + 46.0
	_v = PASSE
	_place()
	vol._cam_b = vol.joueur.global_basis
	vol.cam.make_current()
	_voile.noir = 1.0
	_commandes()

func _commandes() -> void:
	fini = true
	var j := vol.joueur
	j.vit = _v
	j.vel = j.avant() * _v
	j.gele = false
	j._tient = true
	if not j.moteur.playing: j.moteur.play()
	hangar.course = -1.0
	if _sonde: _sonde.queue_free()
	_voile.passer = false
	_voile.a = 0.0
	_voile.vers(0.0, 0.5)
	parti.emit()

# le chasseur est loin : la porte se referme derrière lui
func _ensuite(dt: float) -> void:
	var avant := _apres
	_apres += dt
	if avant < 1.5 and _apres >= 1.5: create_tween().tween_property(hangar, "ouverture", 0.0, 4.0)
	if _apres > 6.0:
		hangar.eteint()
		queue_free()
