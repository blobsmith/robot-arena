class_name StartMenu
extends Control
# Menu de départ : titre, mode de jeu, difficulté, graphismes, choix du perso (aperçu 3D qui tourne), bouton JOUER.
# Le jeu est en pause derrière.
# Manette : ◀ ▶ (croix ou stick) = perso, ▲ ▼ = mode, △ = difficulté, □ = mission ou éliminations, L1 R1 = graphismes, ✕ pour jouer.
# ○ ou L = jouer en ligne (salon_menu.gd).
# Clavier : ← → / Q D = perso, ↑ ↓ / Z S = mode, F = difficulté, R = mission ou éliminations, G = graphismes, Entrée ou Espace pour jouer.
# Souris : clic sur ce qu on veut ; flèches ou aperçu = perso suivant.

signal started
signal en_ligne

const INFO := [
	"Moitié moins de dégâts, robots lents, toujours le jour",
	"Dégâts et robots normaux, toujours le jour",
	"Plus de dégâts, robots précis, nuit glaciale et météorites",
]
const MISSIONS := [["Lune", "Fais décoller la fusée"], ["Station", "Reprends la station orbitale"],
	["Vol", "Décolle en chasseur"], ["Base", "Détruis la base ennemie"]]
const MODES := [["Mission", ""], ["Élimination", "4 contre 4, le premier camp au but gagne"],
	["Drapeau", "Vole le drapeau, plante-le à la navette, tiens la zone"]]

var msel := 0         # mode de jeu
var xsel := 0         # mission
var _miss: Array[Rect2] = []
var bsel := 20        # éliminations à atteindre
var sel := 0          # difficulté
var _diffs: Array[Rect2] = []
var _buts: Array[Rect2] = []
var psel := 0         # perso
var qsel := 2         # graphismes
var _quals: Array[Rect2] = []
var t := 0.0
var _rows: Array[Rect2] = []
var _play := Rect2()
var _net := Rect2()
var _panel := Rect2()
var _left := Rect2()
var _right := Rect2()
var _stick_x := true
var _stick_y := true

# aperçu 3D
var _vp: SubViewport
var _cam: Camera3D
var _socle: Node3D
var _shown: Modele
var _yaw := 0.5

# le robot du jeu lui-même (posture, arme tenue à deux mains), mais à part de la partie en cours
class Modele extends Fighter:
	var def: Dictionary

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
		remove_from_group("fighters")      # ni cible, ni compté dans la partie
		collision_layer = 0
		collision_mask = 0
		init_inv([Weapons.new_weapon(def.gun, 1)], {}, true)
		for i in 30: pose(0.05)            # posture déjà en place à la première image

	func _tune_model() -> void:
		Perso.tune(model, def.id, def.paint, def.own)

	func pose(dt: float) -> void:
		animate(dt)
		aura.visible = false

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	sel = Settings.difficulty
	msel = Settings.mode
	bsel = Settings.but
	xsel = Settings.mission
	psel = Settings.perso
	qsel = Settings.quality
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_build_preview()
	_show_perso()

# ---------------- aperçu : petit monde à part (fond transparent), socle, lumières, caméra fixe
func _build_preview() -> void:
	_vp = SubViewport.new()
	_vp.own_world_3d = true
	_vp.transparent_bg = true
	_vp.msaa_3d = Viewport.MSAA_4X
	_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_vp.size = Vector2i(900, 900)
	add_child(_vp)
	var env := Environment.new()
	env.background_mode = Environment.BG_CLEAR_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.5, 0.55, 0.62)
	env.ambient_light_energy = 0.7
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	var we := WorldEnvironment.new()
	we.environment = env
	_vp.add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation = Vector3(deg_to_rad(-40), deg_to_rad(-30), 0)
	sun.light_energy = 1.3
	sun.light_color = Color(1.0, 0.98, 0.95)
	sun.shadow_enabled = true
	_vp.add_child(sun)
	var rim := OmniLight3D.new()           # contre-jour orange
	rim.position = Vector3(-1.6, 2.4, -2.2)
	rim.light_color = Color(1.0, 0.5, 0.25)
	rim.light_energy = 2.5
	rim.omni_range = 6.0
	_vp.add_child(rim)
	_cam = Camera3D.new()
	_cam.fov = 30
	_cam.rotation.x = deg_to_rad(-4)
	_vp.add_child(_cam)
	# socle
	_socle = Node3D.new()
	_vp.add_child(_socle)
	var base_m := StandardMaterial3D.new()
	base_m.albedo_color = Color("2b2f36")
	base_m.metallic = 0.6
	base_m.roughness = 0.4
	var disc := MeshInstance3D.new()
	var cy := CylinderMesh.new()
	cy.top_radius = 1.05
	cy.bottom_radius = 1.15
	cy.height = 0.12
	disc.mesh = cy
	disc.material_override = base_m
	disc.position.y = -0.06
	_socle.add_child(disc)
	var glow := StandardMaterial3D.new()
	glow.albedo_color = Ui.ORANGE
	glow.emission_enabled = true
	glow.emission = Ui.ORANGE
	glow.emission_energy_multiplier = 0.6
	var ring := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 1.05
	tm.outer_radius = 1.11
	ring.mesh = tm
	ring.material_override = glow
	ring.position.y = 0.0
	_socle.add_child(ring)

# met le perso choisi sur le socle, arme en main, dans la même posture que dans le jeu
func _show_perso() -> void:
	if _shown:
		_shown.hide()
		_shown.queue_free()
	var d := Perso.get_def(psel)
	_shown = Modele.new(d)
	_shown.yaw = _yaw
	_vp.add_child(_shown)
	# tous les persos tiennent dans le cadre : la caméra recule pour les grands, et le socle grandit avec eux
	var f := maxf(1.0, d.height / 2.4)
	_cam.position = Vector3(0, 1.75, 8.6) * f
	_socle.scale = Vector3.ONE * f

func _process(dt: float) -> void:
	t += dt
	size = get_viewport_rect().size
	_yaw = wrapf(_yaw + dt * 0.6, -PI, PI)
	_shown.yaw = _yaw
	_shown.pose(dt)
	# stick gauche : un cran par poussée
	var ax := Input.get_joy_axis(0, JOY_AXIS_LEFT_X)
	if absf(ax) < 0.3: _stick_x = true
	elif _stick_x:
		_stick_x = false
		_perso(1 if ax > 0 else -1)
	var ay := Input.get_joy_axis(0, JOY_AXIS_LEFT_Y)
	if absf(ay) < 0.3: _stick_y = true
	elif _stick_y:
		_stick_y = false
		_move(1 if ay > 0 else -1)
	queue_redraw()

func _move(d: int) -> void:
	var n := clampi(msel + d, 0, MODES.size() - 1)
	if n != msel:
		msel = n
		Sfx.ui("clic", -4.0)

func _diff(i: int) -> void:
	if i == sel: return
	sel = i
	Sfx.ui("clic", -4.0)

func _but(b: int) -> void:
	if msel != 1 or b == bsel: return
	bsel = b
	Sfx.ui("clic", -4.0)

func _mission(i: int) -> void:
	if msel != 0 or i == xsel: return
	xsel = i
	Sfx.ui("clic", -4.0)

func _but_suivant() -> void:
	_mission((xsel + 1) % MISSIONS.size())
	_but(Settings.BUTS[(Settings.BUTS.find(bsel) + 1) % Settings.BUTS.size()])

func _perso(d: int) -> void:
	psel = posmod(psel + d, Perso.LIST.size())
	Sfx.ui("clic", -3.0, 0.85)
	_show_perso()

# appliqué tout de suite
func _qual(q: int) -> void:
	if q == qsel or q < 0 or q > 2: return
	qsel = q
	Settings.set_quality(q)
	Sfx.ui("clic", -4.0)

func _garde() -> void:
	Settings.set_difficulty(sel)
	Settings.set_mode(msel, bsel)
	Settings.set_mission(xsel)
	Settings.set_perso(psel)

func _ligne() -> void:
	_garde()
	Sfx.ui("valide", -4.0)
	en_ligne.emit()

# caché pendant le menu en ligne
func actif(oui: bool) -> void:
	visible = oui
	set_process(oui)
	set_process_input(oui)
	_stick_x = false
	_stick_y = false

func _go() -> void:
	_garde()
	Sfx.ui("valide", -1.0, 0.9)
	started.emit()

func _input(e: InputEvent) -> void:
	if e is InputEventKey and e.pressed and not e.echo:
		match e.physical_keycode:
			KEY_LEFT, KEY_A: _perso(-1)
			KEY_RIGHT, KEY_D: _perso(1)
			KEY_UP, KEY_W: _move(-1)
			KEY_DOWN, KEY_S: _move(1)
			KEY_G: _qual((qsel + 1) % 3)
			KEY_F: _diff((sel + 1) % 3)
			KEY_R: _but_suivant()
			KEY_L: _ligne()
			KEY_ENTER, KEY_KP_ENTER, KEY_SPACE: _go()
	elif e is InputEventJoypadButton and e.pressed:
		match e.button_index:
			JOY_BUTTON_DPAD_LEFT: _perso(-1)
			JOY_BUTTON_DPAD_RIGHT: _perso(1)
			JOY_BUTTON_DPAD_UP: _move(-1)
			JOY_BUTTON_DPAD_DOWN: _move(1)
			JOY_BUTTON_LEFT_SHOULDER: _qual(qsel - 1)
			JOY_BUTTON_RIGHT_SHOULDER: _qual(qsel + 1)
			JOY_BUTTON_Y: _diff((sel + 1) % 3)
			JOY_BUTTON_X: _but_suivant()
			JOY_BUTTON_B: _ligne()
			JOY_BUTTON_A: _go()
	elif e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
		if _play.has_point(e.position): _go()
		elif _net.has_point(e.position): _ligne()
		elif _left.has_point(e.position): _perso(-1)
		elif _right.has_point(e.position) or _panel.has_point(e.position): _perso(1)
		for i in _quals.size():
			if _quals[i].has_point(e.position): _qual(i)
		for i in _diffs.size():
			if _diffs[i].has_point(e.position): _diff(i)
		for i in _rows.size():
			if _rows[i].has_point(e.position): _move(i - msel)
		for i in _miss.size():
			if _miss[i].has_point(e.position): _mission(i)
		for i in _buts.size():
			if _buts[i].has_point(e.position): _but(Settings.BUTS[i])
	get_viewport().set_input_as_handled()

func _draw() -> void:
	var S := size
	# le décor du jeu reste visible à droite, derrière le perso
	draw_rect(Rect2(Vector2.ZERO, S), Color(Ui.ENCRE, 0.62))
	Ui.voile(self, Rect2(0, 0, S.x * 0.62, S.y), 0.96, 0.0)
	var x := 96.0
	var w := 560.0
	# ---- titre
	var h0 := maxf(0.0, (S.y - 900.0) / 2.0)      # écran plus haut que 16:9 : la colonne reste centrée
	Ui.txt(self, Vector2(x - 4, h0 + 128), "Robot Arena", 104, Ui.CLAIR, -1, true)
	draw_rect(Rect2(x, h0 + 150, 96, 5), Ui.ORANGE)
	# ---- mode de jeu
	var y := h0 + 198.0
	Ui.txt(self, Vector2(x, y), "Mode de jeu", 24, Ui.CLAIR, -1, true)
	Ui.touche(self, Vector2(x + w - Ui.larg_touche("ud", 24.0), y - 8), "ud", 24.0, 0.8)
	y += 16
	_rows.clear()
	_buts.clear()
	_miss.clear()
	for i in MODES.size():
		var on := i == msel
		var r := Rect2(x, y, w, 74)
		_rows.append(r)
		Ui.plaque(self, r, Color(1, 1, 1, 0.13) if on else Color(1, 1, 1, 0.045))
		if on: Ui.cadre(self, r, Ui.ORANGE, 2.5)
		Ui.txt(self, r.position + Vector2(24, 36), MODES[i][0], 30, Ui.CLAIR if on else Ui.GRIS, -1, true)
		Ui.txt(self, r.position + Vector2(24, 61), MISSIONS[xsel][1] if i == 0 else MODES[i][1], 17, Color(Ui.CLAIR, 0.8) if on else Color(Ui.GRIS, 0.75))
		if i == 0:          # quelle mission
			for k in MISSIONS.size():
				var bo := k == xsel
				var b := Rect2(r.end.x - 20 - (MISSIONS.size() - k) * 74, r.position.y + 20, 69, 38)
				_miss.append(b)
				Ui.plaque(self, b, Color(Ui.ORANGE if on else Ui.GRIS, 0.9 if on else 0.35) if bo else Color(1, 1, 1, 0.08), 8.0)
				Ui.txt(self, b.get_center() + Vector2(0, 7), MISSIONS[k][0], 20, Ui.ENCRE if bo else Ui.GRIS, 0, true)
			if on: Ui.touche(self, Vector2(_miss[0].position.x - Ui.larg_touche("but", 24.0) - 10, r.position.y + 39), "but", 24.0, 0.8)
		if i == 1:          # nombre d éliminations à atteindre
			for k in Settings.BUTS.size():
				var bo: bool = Settings.BUTS[k] == bsel
				var b := Rect2(r.end.x - 20 - (Settings.BUTS.size() - k) * 60, r.position.y + 20, 54, 38)
				_buts.append(b)
				Ui.plaque(self, b, Color(Ui.ORANGE if on else Ui.GRIS, 0.9 if on else 0.35) if bo else Color(1, 1, 1, 0.08), 8.0)
				Ui.txt(self, b.get_center() + Vector2(0, 8), str(Settings.BUTS[k]), 23, Ui.ENCRE if bo else Ui.GRIS, 0, true)
			if on: Ui.touche(self, Vector2(_buts[0].position.x - Ui.larg_touche("but", 24.0) - 10, r.position.y + 39), "but", 24.0, 0.8)
		y += 82
	# ---- difficulté
	y += 34
	Ui.txt(self, Vector2(x, y), "Difficulté", 24, Ui.CLAIR, -1, true)
	Ui.touche(self, Vector2(x + w - Ui.larg_touche("diff", 24.0), y - 8), "diff", 24.0, 0.8)
	y += 16
	var dw := (w - 20.0) / 3.0
	_diffs.clear()
	for i in 3:
		var on := i == sel
		var r := Rect2(x + i * (dw + 10.0), y, dw, 48)
		_diffs.append(r)
		Ui.plaque(self, r, Color(1, 1, 1, 0.13) if on else Color(1, 1, 1, 0.045))
		if on: Ui.cadre(self, r, Ui.ORANGE, 2.5)
		Ui.txt(self, r.get_center() + Vector2(0, 8), Settings.DIFF_NAMES[i], 23, Ui.CLAIR if on else Ui.GRIS, 0, true)
	y += 72
	var inf: String = INFO[sel]
	if msel > 0: inf = inf.replace(", toujours le jour", "").replace(", nuit glaciale et météorites", "")
	Ui.txt(self, Vector2(x, y), inf, 17, Color(Ui.CLAIR, 0.75))
	# ---- graphismes
	y += 38
	Ui.txt(self, Vector2(x, y), "Graphismes", 24, Ui.CLAIR, -1, true)
	Ui.touche(self, Vector2(x + w - Ui.larg_touche("qual", 24.0), y - 8), "qual", 24.0, 0.8)
	y += 16
	var qw := (w - 20.0) / 3.0
	_quals.clear()
	for i in 3:
		var on := i == qsel
		var r := Rect2(x + i * (qw + 10.0), y, qw, 48)
		_quals.append(r)
		Ui.plaque(self, r, Color(1, 1, 1, 0.13) if on else Color(1, 1, 1, 0.045))
		if on: Ui.cadre(self, r, Ui.ORANGE, 2.5)
		Ui.txt(self, r.get_center() + Vector2(0, 8), Settings.QUAL_NAMES[i], 23, Ui.CLAIR if on else Ui.GRIS, 0, true)
	# ---- jouer
	_play = Rect2(x, y + 74, w - 232, 80)
	_net = Rect2(x + w - 220, y + 74, 220, 80)
	Ui.plaque(self, _net, Color(1, 1, 1, 0.13), 16.0)
	Ui.txt(self, _net.get_center() + Vector2(-20, 9), "En ligne", 28, Ui.CLAIR, 0, true)
	Ui.touche(self, Vector2(_net.end.x - Ui.larg_touche("ligne", 28.0) - 16, _net.get_center().y), "ligne", 28.0)
	Ui.plaque(self, _play, Ui.ORANGE.lerp(Color.WHITE, 0.10 + 0.10 * sin(t * 4.0)), 16.0)
	Ui.txt(self, _play.get_center() + Vector2(0, 14), "Jouer", 44, Ui.ENCRE, 0, true)
	Ui.touche(self, Vector2(_play.end.x - Ui.larg_touche("ok", 34.0) - 26, _play.get_center().y), "ok", 34.0)
	# ---- perso : en grand à droite
	var cx := (x + w + S.x) / 2.0
	var cote := minf(S.y * 0.86, S.x - x - w - 60.0)
	var larg := cote * 1.45      # cadre plus large que haut : le canon n est pas coupé quand le robot tourne
	var ap := Rect2(cx - larg / 2, (S.y * 0.9 - cote) / 2, larg, cote)
	var ech := get_viewport().get_screen_transform().get_scale().x      # aperçu net quelle que soit la taille de l écran
	var px := Vector2i(Vector2(1.45, 1.0) * clampf(cote * ech, 256.0, 2048.0))
	if _vp.size != px: _vp.size = px
	draw_texture_rect(_vp.get_texture(), ap, false)
	_panel = Rect2(cx - cote * 0.28, ap.position.y, cote * 0.56, cote)
	var bob := sin(t * 4.0) * 3.0
	var ay := ap.get_center().y
	_left = Rect2(cx - cote * 0.43, ay - 46, 76, 92)
	_right = Rect2(cx + cote * 0.43 - 76, ay - 46, 76, 92)
	Ui.plaque(self, _left, Color(Ui.ENCRE, 0.6))
	Ui.plaque(self, _right, Color(Ui.ENCRE, 0.6))
	Ui.fleche(self, _left.get_center() - Vector2(bob, 0), Vector2.LEFT, 16, Ui.CLAIR)
	Ui.fleche(self, _right.get_center() + Vector2(bob, 0), Vector2.RIGHT, 16, Ui.CLAIR)
	var d := Perso.get_def(psel)
	var ny := S.y - 98.0
	Ui.txt(self, Vector2(cx, ny), d.n, 58, Ui.CLAIR, 0, true, true)
	Ui.txt(self, Vector2(cx, ny + 30), d.info + "  ·  " + Weapons.TYPES[d.gun].n, 20, Color(Ui.CLAIR, 0.75), 0, false, true)
	var n := Perso.LIST.size()
	for i in n:
		var r := Rect2(cx - n * 17 + i * 34 + 2, ny + 50, 30, 5)
		draw_rect(r, Ui.ORANGE if i == psel else Color(1, 1, 1, 0.28))
