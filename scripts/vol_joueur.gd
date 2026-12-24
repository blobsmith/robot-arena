class_name VolJoueur
extends Vaisseau
# Le chasseur du joueur, piloté comme dans un jeu d arcade.
# Clavier : souris diriger, W accélérer, S freiner, A et D vrille, clic tirer
# Manette : stick gauche diriger, stick droit orienter le tir, R2 accélérer, L2 freiner, R1 (ou croix) tirer, L1 vrille du côté où l on tourne

const CROISIERE := 115.0
const PLEIN := 230.0
const LENT := 45.0
const VIRE := Vector2(1.30, 1.45)      # tangage, lacet (rad/s)
const VRILLE_S := 0.62
const PORTEE := 900.0
const MIRE := Vector2(0.50, 0.32)      # débattement des canons, en radians (côtés, haut et bas)
const BALLE := 720.0                   # m/s

var vise := Vector2.ZERO               # où pointe le pilote : -1 à 1, x à droite, y vers le haut
var mire := Vector2.ZERO               # tir orienté au stick droit : écart avec le nez, -1 à 1
var essence := 1.0                     # réserve d accélération
var vrille := 0.0
var _vsens := 1.0
var _repos := 0.0
var _cd := 0.0
var _depuis := 99.0                    # secondes depuis le dernier coup reçu
var secousse := 0.0
var recul := 0.0                        # le chasseur encaisse le départ du coup
var cible: Vaisseau                    # chasseur le mieux placé dans le viseur
var devant := Vector3.ZERO             # où viser pour toucher la cible
var _tient := false                    # le bouton de tir était déjà enfoncé au départ
var moteur: AudioStreamPlayer
var auto := {}                         # essais automatiques : commandes imposées
var gele := false

func _ready() -> void:
	genre = "nous"
	nom = "Toi"
	bouclier = 100.0
	bouclier_max = 100.0
	rayon = 5.0
	cible_r = 5.5
	monter()
	vel = avant() * vit
	moteur = AudioStreamPlayer.new()
	moteur.stream = Sfx.lib["rocket"][0]
	moteur.bus = "Ambiance"
	moteur.volume_db = -16.0
	add_child(moteur)
	moteur.play()

func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		vise += Vector2(e.relative.x, -e.relative.y) * 0.00042 * Settings.sens_h
		vise = vise.limit_length(1.0)

func _commandes() -> Dictionary:
	if auto.size(): return auto
	var c := {"gaz": 0.0, "tir": false, "vrille": 0.0}
	var st := Vector2(Input.get_joy_axis(0, JOY_AXIS_LEFT_X), -Input.get_joy_axis(0, JOY_AXIS_LEFT_Y))
	if Ui.manette:
		var f := clampf((st.length() - 0.12) / 0.83, 0.0, 1.0)
		vise = st.normalized() * pow(f, 1.4)
	c.gaz = Input.get_joy_axis(0, JOY_AXIS_TRIGGER_RIGHT) - Input.get_joy_axis(0, JOY_AXIS_TRIGGER_LEFT)
	if Input.is_physical_key_pressed(KEY_W): c.gaz = 1.0
	if Input.is_physical_key_pressed(KEY_S): c.gaz = -1.0
	c.tir = Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) or Input.is_joy_button_pressed(0, JOY_BUTTON_A) or Input.is_joy_button_pressed(0, JOY_BUTTON_RIGHT_SHOULDER)
	var sd := Vector2(Input.get_joy_axis(0, JOY_AXIS_RIGHT_X), -Input.get_joy_axis(0, JOY_AXIS_RIGHT_Y))
	c.mire = sd.normalized() * pow(clampf((sd.length() - 0.12) / 0.83, 0.0, 1.0), 1.3) if Ui.manette else Vector2.ZERO
	if Input.is_joy_button_pressed(0, JOY_BUTTON_LEFT_SHOULDER): c.vrille = -1.0 if vise.x < -0.1 else 1.0
	if Input.is_physical_key_pressed(KEY_A): c.vrille = -1.0
	if Input.is_physical_key_pressed(KEY_D): c.vrille = 1.0
	return c

func _physics_process(dt: float) -> void:
	if not vivant or gele: return
	var c := _commandes()
	if auto.size() and auto.has("vise"): vise = auto.vise
	mire = mire.lerp(c.get("mire", Vector2.ZERO), 1.0 - exp(-dt * 11.0))      # lâché, le viseur revient devant le nez
	# ---- direction : le nez suit le viseur avec un peu de retard
	var fr: float = clampf(-c.gaz, 0.0, 1.0)
	var ac: float = clampf(c.gaz, 0.0, 1.0)
	var pousse := ac > 0.05 and essence > 0.0
	var agile := 1.0 + 0.30 * fr - (0.28 * ac if pousse else 0.0)      # plus lent, on vire plus court
	var v := vise * smoothstep(0.03, 0.14, vise.length())
	var veut := Vector3(v.y * VIRE.x * (-1.0 if Settings.invert else 1.0), -v.x * VIRE.y, 0.0) * agile
	tour = tour.lerp(veut, 1.0 - exp(-dt * 6.0))
	var b := global_basis
	b = b * Basis(Vector3.RIGHT, tour.x * dt) * Basis(Vector3.UP, tour.y * dt)
	# l horizon revient doucement : on ne se perd pas la tête en bas
	var f := -b.z
	var plat := 1.0 - f.y * f.y
	if plat > 0.12:
		var droite := f.cross(Vector3.UP).normalized()
		var ang := b.x.signed_angle_to(droite, f)
		b = Basis(f, ang * minf(dt * 1.1 * plat, 1.0)) * b
	global_basis = b.orthonormalized()
	# ---- vitesse
	if pousse: essence = maxf(essence - dt / 5.0 * ac, 0.0)
	elif ac < 0.05: essence = minf(essence + dt / 6.0, 1.0)
	var but := lerpf(CROISIERE, PLEIN, ac) if pousse else lerpf(CROISIERE, LENT, fr)
	vit = lerpf(vit, but, 1.0 - exp(-dt * 1.8))
	gaz = lerpf(gaz, 1.5 if pousse else lerpf(0.7, 0.15, fr), 1.0 - exp(-dt * 6.0))
	vel = vel.lerp(avant() * vit, 1.0 - exp(-dt * 3.2))
	# ---- vrille : pas de côté rapide, et les tirs ricochent
	_repos = maxf(_repos - dt, 0.0)
	if c.vrille != 0.0 and vrille <= 0.0 and _repos <= 0.0:
		vrille = VRILLE_S
		_vsens = signf(c.vrille)
		_repos = VRILLE_S + 0.55
		Sfx.ui("jet_vanne", -3.0, 0.7)
	if vrille > 0.0:
		vrille -= dt
		vel += global_basis.x * _vsens * 210.0 * dt
	# ---- chocs
	var fort := _avance(dt)
	if fort == 0.0: fort = vol.contre_station(self, dt)
	if fort > 0.0 and _choc <= 0.0:
		_choc = 0.45
		secousse = 1.0
		Sfx.at("choc", global_position, 6.0, 0.7, 30.0)
		Input.start_joy_vibration(0, 0.6, 1.0, 0.35)
		blesse(clampf(fort * 0.42, 10.0, 75.0) * Settings.diff(Settings.DMG_TAKEN), null)
		if not vivant: return
	# ---- bouclier
	_depuis += dt
	if _depuis > Settings.diff(Settings.REGEN_DELAY): bouclier = minf(bouclier + Settings.diff(Settings.REGEN_RATE) * 1.5 * dt, bouclier_max)
	# ---- tir
	_choisit()
	_cd -= dt
	if not c.tir: _tient = false
	if c.tir and not _tient and _cd <= 0.0:
		_cd = 0.25                       # les deux gros canons ensemble : moins de coups, mais chacun compte
		var point := devant if cible else global_position + dir_tir() * 600.0
		for i in 2: tire(point, BALLE, 11.5, 1.15)
		Sfx.at("canon_vol", global_position, 3.0, 1.0, 40.0)
		recul = 1.0
		secousse = maxf(secousse, 0.20)
		Input.start_joy_vibration(0, 0.25, 0.55, 0.10)

# direction des canons : le nez, plus ce que demande le stick droit
func dir_tir() -> Vector3:
	return (global_basis * (Basis(Vector3.UP, -mire.x * MIRE.x) * Basis(Vector3.RIGHT, mire.y * MIRE.y)) * Vector3.FORWARD).normalized()

# aide à la visée : si l endroit à viser est tout près du centre, les canons convergent dessus
func _choisit() -> void:
	cible = null
	var mieux := deg_to_rad(5.0)
	for e in vol.ennemis:
		if not e.vivant: continue
		var d := global_position.distance_to(e.global_position)
		if d > PORTEE * 1.2: continue
		var p := point_futur(e)
		var a := dir_tir().angle_to(p - global_position)
		if a < mieux:
			mieux = a
			cible = e
			devant = p

func point_futur(e: Vaisseau) -> Vector3:
	var p := e.global_position
	for i in 2:
		var t := global_position.distance_to(p) / BALLE
		p = e.global_position + (e.vel - vel * 0.6) * t
	return p

func _process(dt: float) -> void:
	if not vivant: return
	var tourne := 0.0
	if vrille > 0.0: tourne = -_vsens * TAU * smoothstep(0.0, 1.0, 1.0 - vrille / VRILLE_S)
	if vrille > 0.0:
		_apparence(dt, modele.rotation.z)
		modele.rotation.z = tourne
	else: _apparence(dt, -vise.x * 0.85 * (0.5 + absf(tour.y) * 0.5))
	modele.rotation.x = lerpf(modele.rotation.x, tour.x * 0.10, 1.0 - exp(-dt * 6.0))
	secousse = maxf(secousse - dt * 2.4, 0.0)
	recul = maxf(recul - dt * 5.5, 0.0)
	modele.position.z = 0.55 * recul * recul
	moteur.pitch_scale = lerpf(moteur.pitch_scale, 0.62 + 0.42 * gaz, 1.0 - exp(-dt * 5.0))
	moteur.volume_db = lerpf(moteur.volume_db, -17.0 + 8.0 * gaz, 1.0 - exp(-dt * 5.0))

func blesse(deg: float, par: Vaisseau) -> void:
	if not vivant or vrille > 0.0 and par: return
	_depuis = 0.0
	secousse = maxf(secousse, clampf(deg / 30.0, 0.25, 0.8))
	if par: vol.alerte(par)
	Sfx.at("dome_hit" if bouclier > 1.0 else "hit_metal", global_position, 2.0, 0.75, 30.0)
	Input.start_joy_vibration(0, 0.3, 0.6, 0.15)
	super(deg, par)

func _explose(par: Vaisseau) -> void:
	moteur.stop()
	super(par)

func revient(t: Transform3D) -> void:
	global_transform = t
	vivant = true
	visible = true
	coque = coque_max
	bouclier = bouclier_max
	essence = 1.0
	vise = Vector2.ZERO
	mire = Vector2.ZERO
	tour = Vector3.ZERO
	vrille = 0.0
	secousse = 0.0
	_tient = true
	vit = CROISIERE
	vel = avant() * vit
	moteur.play()
