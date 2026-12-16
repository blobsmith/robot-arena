class_name Keypad
extends Control
# Pavé de saisie d'un code à 4 chiffres (consoles du coffre et de la fusée).
# Manette : ↑↓ (croix ou stick) change le chiffre, ←→ change de case, ✕ valide, ○ annule.
# Clavier : chiffres (rangée du haut ou pavé numérique), flèches, Retour arrière, Entrée valide, Échap annule.

signal submitted(code: String)
signal closed

var title := ""
var digits := [0, 0, 0, 0]
var cur := 0
var msg := ""
var msg_col := Color.WHITE
var msg_t := 0.0
var locked := false        # code accepté : on attend la fermeture
var stick_t := 0.0         # répétition du stick

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false

func open(t: String) -> void:
	title = t
	digits = [0, 0, 0, 0]
	cur = 0
	msg = ""
	locked = false
	visible = true
	Sfx.ui("beep", -8.0, 1.3)

func code() -> String:
	return "".join(digits.map(func(d: int) -> String: return str(d)))

# réponse de la console après validation
func result(ok: bool) -> void:
	msg_t = 1.2
	if ok:
		locked = true
		msg = "CODE ACCEPTÉ"
		msg_col = Color(0.4, 1.0, 0.5)
		Sfx.ui("beep", -4.0, 1.8)
		get_tree().create_timer(0.8, false).timeout.connect(_close)
	else:
		msg = "CODE FAUX"
		msg_col = Color(1.0, 0.3, 0.25)
		Sfx.ui("beep", -2.0, 0.5)
		digits = [0, 0, 0, 0]
		cur = 0

func _close() -> void:
	if not visible: return
	visible = false
	closed.emit()

func _type(d: int) -> void:
	digits[cur] = d
	cur = mini(cur + 1, 3)
	Sfx.ui("beep", -12.0, 1.0 + d * 0.05)

func _step(dd: int, dc: int) -> void:
	if dd != 0: digits[cur] = (digits[cur] + dd + 10) % 10
	if dc != 0: cur = clampi(cur + dc, 0, 3)
	Sfx.ui("beep", -14.0, 1.2)

func _input(e: InputEvent) -> void:
	if not visible or locked: return
	if e is InputEventKey and e.pressed and not e.echo:
		var k: int = e.physical_keycode
		if k >= KEY_0 and k <= KEY_9: _type(k - KEY_0)
		elif k >= KEY_KP_0 and k <= KEY_KP_9: _type(k - KEY_KP_0)
		elif k == KEY_BACKSPACE:
			if digits[cur] == 0: cur = maxi(cur - 1, 0)
			digits[cur] = 0
		elif k == KEY_LEFT: _step(0, -1)
		elif k == KEY_RIGHT: _step(0, 1)
		elif k == KEY_UP: _step(1, 0)
		elif k == KEY_DOWN: _step(-1, 0)
		elif k == KEY_ENTER or k == KEY_KP_ENTER or k == KEY_SPACE: submitted.emit(code())
		elif k == KEY_ESCAPE: _close()
		get_viewport().set_input_as_handled()
	elif e is InputEventJoypadButton and e.pressed:
		match e.button_index:
			JOY_BUTTON_DPAD_UP: _step(1, 0)
			JOY_BUTTON_DPAD_DOWN: _step(-1, 0)
			JOY_BUTTON_DPAD_LEFT: _step(0, -1)
			JOY_BUTTON_DPAD_RIGHT: _step(0, 1)
			JOY_BUTTON_A: submitted.emit(code())
			JOY_BUTTON_B: _close()
		get_viewport().set_input_as_handled()

func _process(dt: float) -> void:
	size = get_viewport_rect().size
	if not visible: return
	msg_t = maxf(0.0, msg_t - dt)
	# stick gauche : comme la croix, avec répétition
	var sx := Input.get_joy_axis(0, JOY_AXIS_LEFT_X)
	var sy := Input.get_joy_axis(0, JOY_AXIS_LEFT_Y)
	if absf(sx) < 0.6 and absf(sy) < 0.6: stick_t = 0.0
	elif not locked:
		stick_t -= dt
		if stick_t <= 0.0:
			stick_t = 0.25
			if absf(sy) > absf(sx): _step(-1 if sy > 0 else 1, 0)
			else: _step(0, 1 if sx > 0 else -1)
	queue_redraw()

func _draw() -> void:
	var font := get_theme_default_font()
	var S := size
	var W := 420.0
	var H := 280.0
	var o := (S - Vector2(W, H)) / 2
	draw_rect(Rect2(Vector2.ZERO, S), Color(0, 0, 0, 0.35))
	draw_rect(Rect2(o, Vector2(W, H)), Color(0.05, 0.09, 0.12, 0.92))
	draw_rect(Rect2(o, Vector2(W, H)), Color(0.35, 0.85, 1.0, 0.8), false, 2.0)
	draw_string(font, o + Vector2(0, 42), title, HORIZONTAL_ALIGNMENT_CENTER, W, 22, Color(0.6, 0.92, 1.0))
	for i in 4:
		var r := Rect2(o + Vector2(W / 2 - 150 + i * 78, 72), Vector2(66, 86))
		draw_rect(r, Color(0, 0, 0, 0.6))
		var sel := i == cur and not locked
		draw_rect(r, Color("ffd23f") if sel else Color(0.35, 0.85, 1.0, 0.5), false, 3.0 if sel else 1.5)
		draw_string(font, r.position + Vector2(0, 64), str(digits[i]), HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 52, Color.WHITE)
		if sel:
			draw_string(font, r.position + Vector2(0, -6), "▲", HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 14, Color("ffd23f"))
			draw_string(font, r.position + Vector2(0, r.size.y + 16), "▼", HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 14, Color("ffd23f"))
	if msg_t > 0.0 or locked:
		draw_string(font, o + Vector2(0, 208), msg, HORIZONTAL_ALIGNMENT_CENTER, W, 24, msg_col)
	draw_string(font, o + Vector2(0, 240), "↑↓ ou chiffres : changer · ←→ : case", HORIZONTAL_ALIGNMENT_CENTER, W, 14, Color(1, 1, 1, 0.75))
	draw_string(font, o + Vector2(0, 262), "✕ / Entrée : valider · ○ / Échap : annuler", HORIZONTAL_ALIGNMENT_CENTER, W, 14, Color(1, 1, 1, 0.75))
