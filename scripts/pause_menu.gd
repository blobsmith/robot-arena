class_name PauseMenu
extends Control
# Menu pause (Options à la manette, Échap au clavier) : le jeu est figé derrière, visible pour comparer les graphismes.
# Manette : ▲ ▼ choisir, ◀ ▶ régler, ✕ valider, ○ ou Options reprendre. Clavier : flèches ou ZQSD, Entrée, Échap. Souris : clic.
# « Retour au menu » et « Quitter » demandent une 2e validation : la partie en cours est perdue.

signal resumed
signal to_menu

const ITEMS := ["Reprendre", "Difficulté", "Graphismes", "Retour au menu de départ", "Quitter le jeu"]
const PW := 480.0
const RH := 60.0
const AIDES := [["move", "Bouger"], ["look", "Regarder"], ["jump", "Sauter, deux fois pour voler"], ["sprint", "Courir"], ["crouch", "S'accroupir"],
	["fire", "Tirer"], ["aim", "Viser"], ["next", "Changer d'arme"], ["use", "Recharger, utiliser"], ["bouclier", "Bouclier (tenir : le modeler)"],
	["map", "Carte et mission"]]

var aides: Array = AIDES      # le vol en chasseur montre les siennes
var sel := 0
var armed := -1        # ligne en attente de confirmation
var t := 0.0
var _rows: Array[Rect2] = []
var _stick_x := false  # faux au début : un stick déjà poussé en jeu ne bouge pas le menu
var _stick_y := false
var _done := false

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	Input.stop_joy_vibration(0)

func _process(dt: float) -> void:
	t += dt
	size = get_viewport_rect().size
	var ax := Input.get_joy_axis(0, JOY_AXIS_LEFT_X)
	var ay := Input.get_joy_axis(0, JOY_AXIS_LEFT_Y)
	if absf(ax) < 0.3: _stick_x = true
	elif _stick_x and absf(ax) > 0.6 and absf(ax) > absf(ay):
		_stick_x = false
		_change(1 if ax > 0 else -1)
	if absf(ay) < 0.3: _stick_y = true
	elif _stick_y and absf(ay) > 0.6:
		_stick_y = false
		_move(1 if ay > 0 else -1)
	queue_redraw()

func _move(d: int) -> void:
	sel = posmod(sel + d, ITEMS.size())
	armed = -1
	Sfx.ui("clic", -5.0)

# règle la ligne choisie (effet immédiat)
func _change(d: int) -> void:
	if sel == 1: Settings.set_difficulty(posmod(Settings.difficulty + d, 3))
	elif sel == 2: Settings.set_quality(posmod(Settings.quality + d, 3))
	else: return
	Sfx.ui("clic", -3.0, 0.9)

func _ok() -> void:
	match sel:
		0: _resume()
		1, 2: _change(1)
		_:
			if armed != sel:
				armed = sel
				Sfx.ui("refus", -6.0)
				return
			_done = true
			if sel == 3: to_menu.emit()
			else: get_tree().quit()

func _resume() -> void:
	_done = true
	Sfx.ui("valide", -5.0)
	resumed.emit()

func _input(e: InputEvent) -> void:
	get_viewport().set_input_as_handled()
	if _done: return
	if e is InputEventKey and e.pressed and not e.echo:
		match e.physical_keycode:
			KEY_UP, KEY_W: _move(-1)
			KEY_DOWN, KEY_S: _move(1)
			KEY_LEFT, KEY_A: _change(-1)
			KEY_RIGHT, KEY_D: _change(1)
			KEY_ENTER, KEY_KP_ENTER, KEY_SPACE: _ok()
			KEY_ESCAPE: _resume()
	elif e is InputEventJoypadButton and e.pressed:
		match e.button_index:
			JOY_BUTTON_DPAD_UP: _move(-1)
			JOY_BUTTON_DPAD_DOWN: _move(1)
			JOY_BUTTON_DPAD_LEFT: _change(-1)
			JOY_BUTTON_DPAD_RIGHT: _change(1)
			JOY_BUTTON_A: _ok()
			JOY_BUTTON_B, JOY_BUTTON_START: _resume()
	elif e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
		for i in _rows.size():
			if not _rows[i].has_point(e.position): continue
			if sel != i:
				sel = i
				armed = -1
			# réglages : clic sur ◀ = précédent, ailleurs = suivant
			if i == 1 or i == 2: _change(-1 if absf(e.position.x - _arrow_x(_rows[i])) < 22.0 else 1)
			else: _ok()
			return

func _arrow_x(r: Rect2) -> float:
	return r.end.x - 190.0

func _draw() -> void:
	var S := size
	# bande sombre à gauche, commandes à droite : le jeu reste visible au milieu pour comparer les graphismes
	Ui.voile(self, Rect2(0, 0, 560, S.y), 0.95, 0.88)
	Ui.voile(self, Rect2(560, 0, 160, S.y), 0.88, 0.0)
	var x := 72.0
	var y := (S.y - 520.0) / 2.0
	if Net.actif(): Ui.txt(self, Vector2(x, y - 14), "En ligne, la partie continue", 20, Ui.ORANGE)
	Ui.txt(self, Vector2(x - 2, y + 62), "Pause", 84, Ui.CLAIR, -1, true)
	draw_rect(Rect2(x, y + 86, 96, 5), Ui.ORANGE)
	y += 126
	_rows.clear()
	for i in ITEMS.size():
		var on := i == sel
		var r := Rect2(x, y + i * (RH + 10.0), PW, RH)
		_rows.append(r)
		var warn := armed == i
		Ui.plaque(self, r, Color(Ui.ROUGE, 0.35) if warn else Color(1, 1, 1, 0.13 if on else 0.045))
		if on: Ui.cadre(self, r, Ui.ROUGE if warn else Ui.ORANGE, 2.5)
		var c := Ui.CLAIR if on else Ui.GRIS
		Ui.txt(self, r.position + Vector2(22, 39), ("Tu quittes la partie, valide encore" if Net.actif() else "La partie sera perdue, valide encore") if warn else ITEMS[i], 26, c, -1, true)
		if i == 1 or i == 2:
			var ax := _arrow_x(r)
			var m := r.get_center().y
			Ui.fleche(self, Vector2(ax, m), Vector2.LEFT, 8, Ui.ORANGE if on else Ui.GRIS)
			Ui.fleche(self, Vector2(r.end.x - 22, m), Vector2.RIGHT, 8, Ui.ORANGE if on else Ui.GRIS)
			Ui.txt(self, Vector2((ax + r.end.x - 22) / 2.0, r.position.y + 39), Settings.diff_name() if i == 1 else String(Settings.QUAL_NAMES[Settings.quality]), 26, c, 0, true)
	Ui.aides(self, Vector2(x, y + ITEMS.size() * (RH + 10.0) + 34), [["ud", "choisir"], ["lr", "régler"], ["ok", "valider"], ["back", "reprendre"]], 16)
	# commandes
	var aides: Array = self.aides.filter(func(e: Array) -> bool: return Ui.nom(e[0]) != "")
	var h := 78.0 + aides.size() * 38.0
	var p := Rect2(S.x - Ui.MARGE - 384, (S.y - h) / 2, 384, h)
	Ui.plaque(self, p, Color(Ui.ENCRE, 0.84), 18.0)
	Ui.txt(self, p.position + Vector2(28, 46), "Commandes", 28, Ui.CLAIR, -1, true)
	for i in aides.size():
		var m := p.position.y + 84 + i * 38
		Ui.touche(self, Vector2(p.position.x + 28, m), aides[i][0], 27.0)
		Ui.txt(self, Vector2(p.position.x + 124, m + 6), aides[i][1], 18, Color(Ui.CLAIR, 0.85))
