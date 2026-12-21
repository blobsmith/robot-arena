class_name SalonMenu
extends Control
# Menu « En ligne » (ouvert depuis le menu de départ) : créer une partie ou en rejoindre une avec son code, puis le salon.
# Manette : ▲ ▼ choisir (ou changer la lettre), ◀ ▶ lettre suivante, ✕ valider, □ changer de camp, ○ retour.
# Clavier : flèches, Entrée, Échap, R ; le code se tape directement (ou Ctrl+V).

signal retour

const CHOIX := [["Créer une partie", "Tu reçois un code à donner à tes amis"], ["Rejoindre une partie", "Tape le code reçu"]]
const LETTRES := "ABCDEFGHJKLMNPQRSTUVWXYZ23456789"      # comme le relais (relais/src/coeur.js)

var page := "choix"          # choix, code, attente, salon
var sel := 0
var lettres := "AAAA"
var pos := 0
var t := 0.0
var _zones := {}             # action -> Rect2 (souris)
var _stick := false

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	Net.salon_change.connect(_change)

func _change() -> void:
	match Net.etat:
		"salon":
			if page != "salon": Sfx.ui("beep", -6.0, 1.5)
			page = "salon"
		"":
			if page != "choix": Sfx.ui("beep", -8.0, 0.6)
			page = "choix"

func _process(dt: float) -> void:
	t += dt
	size = get_viewport_rect().size
	var a := Vector2(Input.get_joy_axis(0, JOY_AXIS_LEFT_X), Input.get_joy_axis(0, JOY_AXIS_LEFT_Y))
	if a.length() < 0.3: _stick = true
	elif _stick and a.length() > 0.6:
		_stick = false
		if absf(a.x) > absf(a.y): _cote(1 if a.x > 0 else -1)
		else: _haut(1 if a.y > 0 else -1)
	queue_redraw()

func _haut(d: int) -> void:
	if page == "choix":
		var n := clampi(sel + d, 0, 1)
		if n == sel: return
		sel = n
	elif page == "code": lettres[pos] = LETTRES[posmod(LETTRES.find(lettres[pos]) + d, LETTRES.length())]
	else: return
	Sfx.ui("beep", -12.0, 1.2)

func _cote(d: int) -> void:
	if page == "code": pos = clampi(pos + d, 0, 3)

func _ok() -> void:
	match page:
		"choix":
			Sfx.ui("beep", -8.0, 1.4)
			Net.avis = ""
			if sel == 0:
				page = "attente"
				Net.ouvre()
			else: page = "code"
		"code":
			Sfx.ui("beep", -8.0, 1.4)
			page = "attente"
			Net.ouvre(lettres)
		"salon":
			if Net.hote and Net.joueurs.size() > 1: Net.lance()

func _retour() -> void:
	Sfx.ui("beep", -10.0, 0.8)
	Net.avis = ""
	if page == "choix":
		retour.emit()
		return
	Net.quitte()
	page = "choix"

func _camp() -> void:
	if page != "salon": return
	Sfx.ui("beep", -10.0, 1.3)
	Net.change_camp(Net.moi)

func _tape(s: String) -> void:
	for c in s.to_upper():
		if not c in LETTRES: continue
		lettres[pos] = c
		pos = mini(3, pos + 1)

func _input(e: InputEvent) -> void:
	get_viewport().set_input_as_handled()
	if e is InputEventKey and e.pressed and not e.echo:
		match e.keycode:
			KEY_UP: _haut(-1)
			KEY_DOWN: _haut(1)
			KEY_LEFT: _cote(-1)
			KEY_RIGHT: _cote(1)
			KEY_ENTER, KEY_KP_ENTER: _ok()
			KEY_ESCAPE: _retour()
			KEY_BACKSPACE: _cote(-1)
			_:
				if page == "code":
					if e.ctrl_pressed and e.keycode == KEY_V:
						pos = 0
						_tape(DisplayServer.clipboard_get().strip_edges().left(4))
					elif e.unicode > 32: _tape(char(e.unicode))
				elif e.keycode == KEY_R: _camp()
	elif e is InputEventJoypadButton and e.pressed:
		match e.button_index:
			JOY_BUTTON_DPAD_UP: _haut(-1)
			JOY_BUTTON_DPAD_DOWN: _haut(1)
			JOY_BUTTON_DPAD_LEFT: _cote(-1)
			JOY_BUTTON_DPAD_RIGHT: _cote(1)
			JOY_BUTTON_A: _ok()
			JOY_BUTTON_B: _retour()
			JOY_BUTTON_X: _camp()
	elif e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
		for k: String in _zones:
			if not (_zones[k] as Rect2).has_point(e.position): continue
			match k:
				"c0", "c1":
					sel = int(k[1])
					_ok()
				"l0", "l1", "l2", "l3": pos = int(k[1])
				"ok": _ok()
				"camp": _camp()
				"retour": _retour()
				"copie":
					DisplayServer.clipboard_set(Net.code)
					Sfx.ui("beep", -10.0, 1.5)
			return

# ---------------- dessin
func _bouton(k: String, r: Rect2, s: String, touche: String, fort: bool) -> void:
	_zones[k] = r
	Ui.plaque(self, r, Ui.ORANGE.lerp(Color.WHITE, 0.1 + 0.1 * sin(t * 4.0)) if fort else Color(1, 1, 1, 0.09), 14.0)
	Ui.txt(self, r.get_center() + Vector2(-16, 10), s, 28, Ui.ENCRE if fort else Ui.CLAIR, 0, true)
	Ui.touche(self, Vector2(r.end.x - Ui.larg_touche(touche, 28.0) - 18, r.get_center().y), touche, 28.0)

func _draw() -> void:
	var S := size
	_zones.clear()
	draw_rect(Rect2(Vector2.ZERO, S), Color(Ui.ENCRE, 0.86))
	var cx := S.x / 2
	var y := (S.y - 760.0) / 2.0
	Ui.txt(self, Vector2(cx, y + 84), "En ligne", 88, Ui.CLAIR, 0, true)
	draw_rect(Rect2(cx - 48, y + 106, 96, 5), Ui.ORANGE)
	Ui.txt(self, Vector2(cx, y + 150), "Élimination, 4 contre 4 : les robots prennent les places libres", 20, Color(Ui.CLAIR, 0.8), 0)
	y += 200
	match page:
		"choix":
			for i in 2:
				var r := Rect2(cx - 300, y + i * 112, 600, 98)
				_zones["c%d" % i] = r
				Ui.plaque(self, r, Color(1, 1, 1, 0.13 if i == sel else 0.045))
				if i == sel: Ui.cadre(self, r, Ui.ORANGE, 2.5)
				Ui.txt(self, r.position + Vector2(30, 46), CHOIX[i][0], 34, Ui.CLAIR if i == sel else Ui.GRIS, -1, true)
				Ui.txt(self, r.position + Vector2(30, 76), CHOIX[i][1], 19, Color(Ui.CLAIR, 0.8 if i == sel else 0.5))
			if Net.avis != "": Ui.txt(self, Vector2(cx, y + 276), Net.avis, 24, Ui.ROUGE, 0, true)
			_aides(S, [["ud", "choisir"], ["ok", "valider"], ["back", "retour"]])
		"code":
			Ui.txt(self, Vector2(cx, y + 10), "Code de la partie", 26, Ui.CLAIR, 0, true)
			for i in 4:
				var r := Rect2(cx - 236 + i * 122, y + 66, 106, 130)
				_zones["l%d" % i] = r
				Ui.plaque(self, r, Color(1, 1, 1, 0.13 if i == pos else 0.06))
				if i == pos:
					Ui.cadre(self, r, Ui.ORANGE, 2.5)
					Ui.fleche(self, Vector2(r.get_center().x, r.position.y - 18), Vector2.UP, 9, Ui.ORANGE)
					Ui.fleche(self, Vector2(r.get_center().x, r.end.y + 18), Vector2.DOWN, 9, Ui.ORANGE)
				Ui.txt(self, r.get_center() + Vector2(0, 30), lettres[i], 84, Ui.CLAIR, 0, true)
			_bouton("ok", Rect2(cx - 200, y + 260, 400, 70), "Rejoindre", "ok", true)
			_aides(S, [["ud", "changer la lettre"], ["lr", "lettre suivante"], ["back", "retour"]])
		"attente":
			Ui.txt(self, Vector2(cx, y + 120), "Connexion" + ".".repeat(1 + int(t * 2.5) % 3), 36, Ui.CLAIR, 0, true)
			_aides(S, [["back", "annuler"]])
		"salon": _salon(S, cx, y)

func _aides(S: Vector2, l: Array) -> void:
	Ui.aides(self, Vector2(S.x / 2, S.y - 60), l, 17, 1.0, 0)

func _salon(S: Vector2, cx: float, y: float) -> void:
	var rc := Rect2(cx - 160, y - 14, 320, 92)
	_zones["copie"] = rc
	Ui.plaque(self, rc, Color(1, 1, 1, 0.08))
	Ui.txt(self, Vector2(cx, y + 8), "Code à donner (clic pour copier)", 15, Ui.GRIS, 0)
	Ui.txt(self, Vector2(cx, y + 66), " ".join(Net.code.split("")), 58, Ui.ORANGE, 0, true)
	var mien: int = Net.joueurs[Net.moi].camp if Net.joueurs.has(Net.moi) else 1
	var w := 400.0
	for k in 2:
		var c := mien if k == 0 else 3 - mien      # son camp à gauche, en vert, comme dans la partie
		var col := Duel.couleur(Duel.NOUS if k == 0 else Duel.EUX)
		var r := Rect2(cx - w - 12 if k == 0 else cx + 12, y + 104, w, 250)
		Ui.plaque(self, r, Color(1, 1, 1, 0.06), 16.0)
		draw_rect(Rect2(r.position + Vector2(16, 0), Vector2(w - 16, 4)), col)
		Ui.txt(self, r.position + Vector2(24, 44), "Ton camp" if k == 0 else "Adversaires", 26, col, -1, true)
		var l := []
		for id: int in Net.joueurs:
			var j: Dictionary = Net.joueurs[id]
			if j.camp == c: l.append([("Toi" if id == Net.moi else j.nom) + (" (créateur)" if id == 1 else ""), Perso.get_def(j.perso).n, id == Net.moi])
		for i in Net.PAR_CAMP:
			var ly := r.position.y + 86 + i * 44
			if i < l.size():
				Ui.txt(self, Vector2(r.position.x + 24, ly), l[i][0], 23, Ui.ORANGE if l[i][2] else Ui.CLAIR, -1, true)
				Ui.txt(self, Vector2(r.end.x - 24, ly), l[i][1], 19, Ui.GRIS, 1)
			else: Ui.txt(self, Vector2(r.position.x + 24, ly), "Robot", 21, Color(Ui.GRIS, 0.55))
	var by := y + 376
	_bouton("camp", Rect2(cx - w - 12, by, w, 70), "Changer de camp", "but", false)
	var r2 := Rect2(cx + 12, by, w, 70)
	if Net.hote and Net.joueurs.size() > 1: _bouton("ok", r2, "Lancer", "ok", true)
	else:
		Ui.plaque(self, r2, Color(1, 1, 1, 0.05), 14.0)
		Ui.txt(self, r2.get_center() + Vector2(0, 8), "En attente d'un ami" if Net.hote else "Le créateur va lancer la partie", 22, Ui.GRIS, 0, true)
	Ui.txt(self, Vector2(cx, by + 106), "Premier camp à %d éliminations" % (Net.but if not Net.hote else Settings.but), 20, Color(Ui.CLAIR, 0.8), 0)
	_aides(S, [["back", "quitter le salon"]])
