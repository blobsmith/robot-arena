class_name FinDuel
extends Control
# Fin d une partie « Élimination » ou « Drapeau » : victoire ou défaite, score, tableau des deux camps, rejouer ou revenir au menu.
# Manette : ◀ ▶ choisir, ✕ valider. Clavier : flèches ou Q D, Entrée. Souris : clic.

signal rejouer
signal to_menu

const ITEMS := ["Rejouer", "Menu de départ"]

var duel: Duel
var sel := 0
var t := 0.0
var _btn: Array[Rect2] = []
var _stick := false
var _done := false

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	Input.stop_joy_vibration(0)
	get_tree().call_group("musique", "couper", 2.0)
	Sfx.ui("reussite", 0.0, 1.0 if duel.gagne else 0.8)

func _process(dt: float) -> void:
	t += dt
	size = get_viewport_rect().size
	var ax := Input.get_joy_axis(0, JOY_AXIS_LEFT_X)
	if absf(ax) < 0.3: _stick = true
	elif _stick and absf(ax) > 0.6:
		_stick = false
		_choix(0 if ax < 0 else 1)
	queue_redraw()

func _choix(i: int) -> void:
	if i == sel: return
	sel = i
	Sfx.ui("clic", -5.0)

func _ok() -> void:
	if t < 0.8: return      # l appui du combat ne doit pas valider
	if sel == 0 and Net.client(): return      # c est celui qui a créé la partie qui relance
	_done = true
	Sfx.ui("valide", -4.0)
	if sel == 0: rejouer.emit()
	else: to_menu.emit()

func _input(e: InputEvent) -> void:
	get_viewport().set_input_as_handled()
	if _done: return
	if e is InputEventKey and e.pressed and not e.echo:
		match e.physical_keycode:
			KEY_LEFT, KEY_A: _choix(0)
			KEY_RIGHT, KEY_D: _choix(1)
			KEY_ENTER, KEY_KP_ENTER, KEY_SPACE: _ok()
	elif e is InputEventJoypadButton and e.pressed:
		match e.button_index:
			JOY_BUTTON_DPAD_LEFT: _choix(0)
			JOY_BUTTON_DPAD_RIGHT: _choix(1)
			JOY_BUTTON_A: _ok()
	elif e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
		for i in _btn.size():
			if _btn[i].has_point(e.position):
				sel = i
				_ok()

func _draw() -> void:
	var S := size
	var cx := S.x / 2
	draw_rect(Rect2(Vector2.ZERO, S), Color(Ui.ENCRE, 0.8 * clampf(t * 3.0, 0.0, 1.0)))
	var y := (S.y - 700.0) / 2.0
	var col := Ui.VERT if duel.gagne else Ui.ROUGE
	Ui.txt(self, Vector2(cx, y + 92), "Victoire" if duel.gagne else "Défaite", 116, col, 0, true)
	if duel is Capture: Ui.txt(self, Vector2(cx, y + 164), "Ton camp a fait décoller la navette" if duel.gagne else "Les adversaires ont fait décoller la navette", 30, Duel.couleur(Duel.NOUS if duel.gagne else Duel.EUX), 0, true)
	else: _scores(cx, y)
	# les deux camps côte à côte
	var w := 430.0
	var ty := y + 222
	for c: int in [Duel.NOUS, Duel.EUX]:
		var x := cx - w - 14 if c == Duel.NOUS else cx + 14
		var l := duel.tableau(c)
		var r := Rect2(x, ty, w, 274)
		Ui.plaque(self, r, Color(1, 1, 1, 0.06), 16.0)
		draw_rect(Rect2(x + 16, ty, w - 16, 4), Duel.couleur(c))
		Ui.txt(self, Vector2(x + 22, ty + 42), "Ton camp" if c == Duel.NOUS else "Adversaires", 26, Duel.couleur(c), -1, true)
		Ui.txt(self, Vector2(x + w - 118, ty + 40), "Éliminations", 15, Ui.GRIS, 1)
		Ui.txt(self, Vector2(x + w - 22, ty + 40), "Pertes", 15, Ui.GRIS, 1)
		for i in l.size():
			var ly := ty + 60 + i * 50
			var moi: bool = l[i][3]
			if moi: draw_rect(Rect2(x + 8, ly, w - 16, 44), Color(Ui.ORANGE, 0.18))
			var tc := Ui.CLAIR if moi else Color(Ui.CLAIR, 0.8)
			Ui.txt(self, Vector2(x + 22, ly + 30), l[i][0], 22, Ui.ORANGE if moi else tc, -1, true)
			Ui.txt(self, Vector2(x + w - 118, ly + 31), str(l[i][1]), 26, tc, 1, true)
			Ui.txt(self, Vector2(x + w - 22, ly + 31), str(l[i][2]), 26, Color(tc, 0.65), 1, true)
	_btn.clear()
	var by := ty + 310
	for i in 2:
		var on := i == sel
		var r := Rect2(cx - 320 + i * 330, by, 310, 72)
		_btn.append(r)
		Ui.plaque(self, r, Ui.ORANGE if on else Color(1, 1, 1, 0.08), 14.0)
		var att := i == 0 and Net.client()
		Ui.txt(self, r.get_center() + Vector2(0, 8 if att else 11), "En attente du créateur" if att else ITEMS[i], 22 if att else 32, Ui.ENCRE if on else Ui.CLAIR, 0, true)
	Ui.aides(self, Vector2(cx, by + 106), [["lr", "choisir"], ["ok", "valider"]], 16, 1.0, 0)

func _scores(cx: float, y: float) -> void:
	var sn := str(duel.score[Duel.NOUS])
	var se := str(duel.score[Duel.EUX])
	Ui.txt(self, Vector2(cx - 34, y + 178), sn, 64, Duel.couleur(Duel.NOUS), 1, true)
	Ui.txt(self, Vector2(cx, y + 168), "à", 26, Ui.GRIS, 0)
	Ui.txt(self, Vector2(cx + 34, y + 178), se, 64, Duel.couleur(Duel.EUX), -1, true)
