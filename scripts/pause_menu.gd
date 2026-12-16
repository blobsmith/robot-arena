class_name PauseMenu
extends Control
# Menu pause (Options à la manette, Échap au clavier) : le jeu est figé derrière, visible pour comparer les graphismes.
# Manette : ▲ ▼ choisir, ◀ ▶ régler, ✕ valider, ○ ou Options reprendre. Clavier : flèches ou ZQSD, Entrée, Échap. Souris : clic.
# « Retour au menu » et « Quitter » demandent une 2e validation : la partie en cours est perdue.

signal resumed
signal to_menu

const ORANGE := Color("e2692a")
const ITEMS := ["Reprendre", "Difficulté", "Graphismes", "Retour au menu de départ", "Quitter le jeu"]
const PW := 470.0
const RH := 58.0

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
	Sfx.ui("beep", -12.0, 1.2)

# règle la ligne choisie (effet immédiat)
func _change(d: int) -> void:
	if sel == 1: Settings.set_difficulty(posmod(Settings.difficulty + d, 3))
	elif sel == 2: Settings.set_quality(posmod(Settings.quality + d, 3))
	else: return
	Sfx.ui("beep", -10.0, 1.4)

func _ok() -> void:
	match sel:
		0: _resume()
		1, 2: _change(1)
		_:
			if armed != sel:
				armed = sel
				Sfx.ui("beep", -10.0, 0.8)
				return
			_done = true
			if sel == 3: to_menu.emit()
			else: get_tree().quit()

func _resume() -> void:
	_done = true
	Sfx.ui("beep", -8.0, 1.5)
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
	var font := get_theme_default_font()
	draw_rect(Rect2(Vector2.ZERO, S), Color(0.05, 0.03, 0.02, 0.35))
	# panneau à gauche : le jeu reste visible à droite
	var ph := 120.0 + ITEMS.size() * (RH + 10.0) + 46.0
	var p := Rect2(S.x * 0.06, (S.y - ph) / 2, PW, ph)
	draw_rect(p, Color(0.06, 0.04, 0.04, 0.93))
	draw_rect(p, ORANGE, false, 2.0)
	draw_string(font, p.position + Vector2(0, 66), "PAUSE", HORIZONTAL_ALIGNMENT_CENTER, PW, 46, Color(1, 0.93, 0.85))
	_rows.clear()
	for i in ITEMS.size():
		var on := i == sel
		var r := Rect2(p.position + Vector2(24, 100 + i * (RH + 10.0)), Vector2(PW - 48, RH))
		_rows.append(r)
		var warn := armed == i
		draw_rect(r, Color(0.6, 0.1, 0.05, 0.6) if warn else (Color(ORANGE, 0.35) if on else Color(0, 0, 0, 0.35)))
		draw_rect(r, ORANGE if on else Color(1, 1, 1, 0.15), false, 3.0 if on else 1.0)
		var c := Color(1, 1, 1, 1.0 if on else 0.65)
		var txt: String = "Partie perdue : valide encore" if warn else ITEMS[i]
		draw_string(font, r.position + Vector2(18, 37), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 21, c)
		if i == 1 or i == 2:
			var v := Settings.diff_name() if i == 1 else String(Settings.QUAL_NAMES[Settings.quality])
			var ax := _arrow_x(r)
			draw_string(font, Vector2(ax - 10, r.position.y + 37), "◀", HORIZONTAL_ALIGNMENT_CENTER, 20, 18, ORANGE)
			draw_string(font, Vector2(ax + 10, r.position.y + 37), v, HORIZONTAL_ALIGNMENT_CENTER, 150, 21, c)
			draw_string(font, Vector2(r.end.x - 30, r.position.y + 37), "▶", HORIZONTAL_ALIGNMENT_CENTER, 20, 18, ORANGE)
	draw_string(font, Vector2(p.position.x, p.end.y - 22), "▲ ▼ choisir  ·  ◀ ▶ régler  ·  ✕ / Entrée : valider", HORIZONTAL_ALIGNMENT_CENTER, PW, 15, Color(1, 1, 1, 0.65))
