extends Node
# Réglages et commandes (chargé automatiquement au démarrage, accessible partout sous le nom « Settings »)
# Boutons identiques à la version JavaScript (disposition proche de « Builder Pro ») :
# ✕ sauter · L3 courir · R3 s'accroupir · R2 tirer · L2 viser · R1/L1 objet suivant/précédent · □ recharger
# ○ bouclier : appui court, un mur ; tenu, on choisit mur, rampe ou étage avec le regard (voir Ecran)

var sens_h := 5.0
var sens_v := 5.0
var ads := 0.6          # multiplicateur de sensibilité en visée
var invert := false
var auto_run := false
var vibration := true

# ---------------- difficulté (menu de départ ou menu pause, gardée d une partie à l autre)
const DIFF_NAMES := ["Facile", "Normal", "Difficile"]
const DMG_TAKEN := [0.5, 1.0, 1.4]       # dégâts reçus par le joueur (robots, drones, tourelles, froid…)
const BOT_ERR := [1.8, 1.0, 0.7]         # imprécision des robots
const BOT_REACT := [1.6, 1.0, 0.75]      # temps de réaction des robots
const REGEN_DELAY := [3.5, 5.0, 7.0]     # secondes sans être touché avant que le bouclier remonte
const REGEN_RATE := [14.0, 10.0, 7.0]    # points de bouclier par seconde
const SPOT := [0.5, 1.0, 1.1]            # distance à laquelle drones, tourelles et robots repèrent le joueur
const DRONE_CD := [2.2, 1.0, 0.8]        # attente entre deux gros lasers de drone (sur le joueur)
const TURRET_RATE := [1.8, 1.0, 0.9]     # cadence des tourelles (plus grand = plus lent) sur le joueur
const MAX_DRONES_ON_PLAYER := [1, 2, 3]  # drones qui peuvent attaquer le joueur en même temps
const MAX_BOTS_ON_PLAYER := [2, 4, 99]   # robots qui peuvent attaquer le joueur en même temps
var difficulty := 0
# planète de la carte (essai) : 0 = Mars, 1 = Lune ; test : --planet=0|1
var planet := 1
var perso := 0          # perso du joueur (index dans Perso.LIST), choisi dans le menu

# mode de jeu : 0 = mission (fusée), 1 = élimination (deux camps, voir duel.gd), 2 = drapeau (capture.gd) ; test : --mode=1 --but=20
var mode := 0
var but := 20           # éliminations à atteindre
const BUTS := [20, 30]
var mission := 0        # mode mission : 0 = la Lune, 1 = la station orbitale (scenes/station.tscn), 2 = le vol en chasseur (scenes/vol.tscn), 3 = la base ennemie (scenes/base.tscn) ; test : --mission=1
var rejouer := false    # la scène repart dans le même mode, sans repasser par le menu

func set_mode(m: int, b: int) -> void:
	mode = clampi(m, 0, 2)
	but = b
	var c := ConfigFile.new()
	c.load(CFG)
	c.set_value("jeu", "mode", mode)
	c.set_value("jeu", "but", but)
	c.save(CFG)

# combien de membres du groupe visent déjà ce joueur (hors celui qui demande)
func on_player(group: String, me: Node, qui: Fighter = null) -> int:
	var n := 0
	for e in get_tree().get_nodes_in_group(group):
		if e == me: continue
		if (e.get("target") == qui) if qui else (e.get("target") is Player): n += 1
	return n
func set_mission(m: int) -> void:
	mission = clampi(m, 0, 3)
	var c := ConfigFile.new()
	c.load(CFG)
	c.set_value("jeu", "mission", mission)
	c.save(CFG)

const CFG := "user://settings.cfg"

func diff(table: Array) -> float:
	return float(table[clampi(difficulty, 0, 2)])

# la nuit glaciale (froid + météorites) n existe qu en Difficile, dans la mission
func has_night() -> bool:
	return difficulty >= 2 and mode == 0

func diff_name() -> String:
	return DIFF_NAMES[clampi(difficulty, 0, 2)]

func set_difficulty(d: int) -> void:
	difficulty = clampi(d, 0, 2)
	var c := ConfigFile.new()
	c.load(CFG)
	c.set_value("jeu", "difficulte", difficulty)
	c.save(CFG)

func set_perso(i: int) -> void:
	perso = clampi(i, 0, Perso.LIST.size() - 1)
	var c := ConfigFile.new()
	c.load(CFG)
	c.set_value("jeu", "heros", Perso.LIST[perso].id)
	c.save(CFG)

# ---------------- graphismes (menu de départ ou menu pause, gardés sur chaque ordinateur)
const QUAL_NAMES := ["Bas", "Moyen", "Élevé"]
const Q_SCALE := [0.67, 0.85, 1.0]       # résolution de la 3D (les textes et le HUD restent nets)
const Q_SHADOW := [4096, 4096, 8192]     # finesse des ombres du soleil
const Q_FILTER := [RenderingServer.SHADOW_QUALITY_SOFT_LOW, RenderingServer.SHADOW_QUALITY_SOFT_MEDIUM, RenderingServer.SHADOW_QUALITY_SOFT_HIGH]
const Q_SUN := [0.0, 0.35, 0.35]         # taille du soleil (degrés) : ombre nette au contact, à peine adoucie au loin
const Q_SPLITS := [[0.22, 0.3, 0.5], [0.06, 0.17, 0.42], [0.06, 0.17, 0.42]]   # plus de finesse près du joueur
const Q_SHADOW_DIST := [70.0, 110.0, 140.0]
var quality := 2

# premier lancement : Bas sur une puce intégrée, Moyen sur un Mac Apple Silicon, Élevé sur une vraie carte graphique
func _auto_quality() -> int:
	if RenderingServer.get_video_adapter_name().begins_with("Apple"): return 1
	return 0 if RenderingServer.get_video_adapter_type() == RenderingDevice.DEVICE_TYPE_INTEGRATED_GPU else 2

func set_quality(q: int) -> void:
	quality = clampi(q, 0, 2)
	var c := ConfigFile.new()
	c.load(CFG)
	c.set_value("jeu", "graphismes", quality)
	c.save(CFG)
	apply_quality()

# applique le niveau choisi à la partie en cours
func apply_quality() -> void:
	var vp := get_tree().root
	vp.scaling_3d_scale = Q_SCALE[quality]
	vp.msaa_3d = [Viewport.MSAA_DISABLED, Viewport.MSAA_2X, Viewport.MSAA_4X][quality]
	vp.screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA if quality == 0 else Viewport.SCREEN_SPACE_AA_DISABLED
	RenderingServer.directional_shadow_atlas_set_size(Q_SHADOW[quality], true)
	RenderingServer.directional_soft_shadow_filter_set_quality(Q_FILTER[quality])
	var env := vp.world_3d.environment
	if env:
		env.ssr_enabled = quality == 2     # reflets
		env.ssao_enabled = quality >= 1    # ombres douces dans les creux
	for s in get_tree().get_nodes_in_group("soleil"):
		var sun := s as DirectionalLight3D
		sun.directional_shadow_max_distance = Q_SHADOW_DIST[quality]
		sun.light_angular_distance = Q_SUN[quality]
		sun.shadow_normal_bias = 1.0
		sun.directional_shadow_split_1 = Q_SPLITS[quality][0]
		sun.directional_shadow_split_2 = Q_SPLITS[quality][1]
		sun.directional_shadow_split_3 = Q_SPLITS[quality][2]
		sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS if quality == 0 else DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS

func _ready() -> void:
	get_tree().root.window_input.connect(Ui.entree)   # boutons affichés : manette ou clavier
	Ui.manette = Input.get_connected_joypads().size() > 0
	var c := ConfigFile.new()
	quality = _auto_quality()
	if c.load(CFG) == OK:
		difficulty = int(c.get_value("jeu", "difficulte", 0))
		# avant, le réglage « perso » était un numéro dans une liste de 7 : les 3 derniers sont restés
		perso = clampi(int(c.get_value("jeu", "perso", 0)) - 4, 0, Perso.LIST.size() - 1)
		for i in Perso.LIST.size(): if Perso.LIST[i].id == c.get_value("jeu", "heros", ""): perso = i
		quality = clampi(int(c.get_value("jeu", "graphismes", quality)), 0, 2)
		mode = clampi(int(c.get_value("jeu", "mode", 0)), 0, 2)
		but = int(c.get_value("jeu", "but", 20))
		if not but in BUTS: but = BUTS[0]
		mission = clampi(int(c.get_value("jeu", "mission", 0)), 0, 3)
	if Array(OS.get_cmdline_user_args()).any(func(a: String) -> bool: return a.begins_with("--shot")):      # tests : mission par défaut
		mode = 0
		mission = 0
	for a in OS.get_cmdline_user_args():   # test : --diff=0|1|2
		if a.begins_with("--diff="): difficulty = clampi(int(a.substr(7)), 0, 2)
		if a.begins_with("--qual="): quality = clampi(int(a.substr(7)), 0, 2)
		if a.begins_with("--mode="): mode = clampi(int(a.substr(7)), 0, 2)
		if a.begins_with("--mission="): mission = clampi(int(a.substr(10)), 0, 3)
		if a.begins_with("--but="): but = int(a.substr(6))
		if a.begins_with("--planet="): planet = clampi(int(a.substr(9)), 0, 1)
		if a.begins_with("--perso="): perso = clampi(int(a.substr(8)), 0, Perso.LIST.size() - 1)
	_bind("pause", [JOY_BUTTON_START], [KEY_ESCAPE])
	_bind("jump", [JOY_BUTTON_A], [KEY_SPACE])
	_bind("sprint", [JOY_BUTTON_LEFT_STICK], [KEY_SHIFT])
	_bind("crouch", [JOY_BUTTON_RIGHT_STICK], [KEY_CTRL])
	_bind("next", [JOY_BUTTON_RIGHT_SHOULDER], [KEY_E])
	_bind("prev", [JOY_BUTTON_LEFT_SHOULDER], [])      # au clavier, E suffit : il n y a que deux armes
	_bind("reload", [JOY_BUTTON_X], [KEY_R])
	_bind("bouclier", [JOY_BUTTON_B], [KEY_Q])
	_bind("map", [JOY_BUTTON_BACK, JOY_BUTTON_TOUCHPAD], [KEY_M])
	_bind("fire", [], [], JOY_AXIS_TRIGGER_RIGHT, MOUSE_BUTTON_LEFT)
	_bind("aim", [], [], JOY_AXIS_TRIGGER_LEFT, MOUSE_BUTTON_RIGHT)

func _bind(action: String, buttons: Array, keys: Array, axis := -1, mouse := -1) -> void:
	if not InputMap.has_action(action): InputMap.add_action(action, 0.4)
	for b in buttons:
		var e := InputEventJoypadButton.new()
		e.button_index = b
		e.device = -1
		InputMap.action_add_event(action, e)
	for k in keys:
		var e := InputEventKey.new()
		e.physical_keycode = k
		InputMap.action_add_event(action, e)
	if axis >= 0:
		var e := InputEventJoypadMotion.new()
		e.axis = axis
		e.axis_value = 1.0
		e.device = -1
		InputMap.action_add_event(action, e)
	if mouse >= 0:
		var e := InputEventMouseButton.new()
		e.button_index = mouse
		InputMap.action_add_event(action, e)
