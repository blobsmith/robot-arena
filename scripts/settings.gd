extends Node
# Réglages et commandes (chargé automatiquement au démarrage, accessible partout sous le nom « Settings »)
# Boutons identiques à la version JavaScript (disposition proche de « Builder Pro ») :
# ✕ sauter · L3 courir · R3 s'accroupir · R2 tirer · L2 viser · R1/L1 objet suivant/précédent · □ recharger · △ épée
# ○ mode construction : R2 mur · L2 escalier · R1 sol · L1 toit · □ pivoter l'escalier · ↓ tout effacer (entraînement)

var sens_h := 5.0
var sens_v := 5.0
var ads := 0.6          # multiplicateur de sensibilité en visée
var invert := false
var auto_run := false
var vibration := true

# ---------------- difficulté (Options / Tab pour changer, gardée d une partie à l autre)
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
var perso := 0          # perso du joueur (index dans Perso.LIST), choisi dans le menu

# combien de membres du groupe visent déjà le joueur (hors celui qui demande)
func on_player(group: String, me: Node) -> int:
	var n := 0
	for e in get_tree().get_nodes_in_group(group):
		if e != me and e.get("target") is Player: n += 1
	return n
const CFG := "user://settings.cfg"

func diff(table: Array) -> float:
	return float(table[clampi(difficulty, 0, 2)])

# la nuit glaciale (froid + météorites) n existe qu en Difficile
func has_night() -> bool:
	return difficulty >= 2

func diff_name() -> String:
	return DIFF_NAMES[clampi(difficulty, 0, 2)]

func cycle_difficulty() -> void:
	set_difficulty((difficulty + 1) % 3)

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
	c.set_value("jeu", "perso", perso)
	c.save(CFG)

func _ready() -> void:
	var c := ConfigFile.new()
	if c.load(CFG) == OK:
		difficulty = int(c.get_value("jeu", "difficulte", 0))
		perso = clampi(int(c.get_value("jeu", "perso", 0)), 0, Perso.LIST.size() - 1)
	for a in OS.get_cmdline_user_args():   # test : --diff=0|1|2
		if a.begins_with("--diff="): difficulty = clampi(int(a.substr(7)), 0, 2)
		if a.begins_with("--perso="): perso = clampi(int(a.substr(8)), 0, Perso.LIST.size() - 1)
	_bind("difficulty", [JOY_BUTTON_START], [KEY_TAB])
	_bind("jump", [JOY_BUTTON_A], [KEY_SPACE])
	_bind("sprint", [JOY_BUTTON_LEFT_STICK], [KEY_SHIFT])
	_bind("crouch", [JOY_BUTTON_RIGHT_STICK], [KEY_CTRL])
	_bind("next", [JOY_BUTTON_RIGHT_SHOULDER], [KEY_E])
	_bind("prev", [JOY_BUTTON_LEFT_SHOULDER], [KEY_Q])
	_bind("reload", [JOY_BUTTON_X], [KEY_R])
	_bind("pick", [JOY_BUTTON_Y], [KEY_F])
	_bind("build", [JOY_BUTTON_B], [KEY_B])
	_bind("reset", [JOY_BUTTON_DPAD_DOWN], [KEY_X])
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
