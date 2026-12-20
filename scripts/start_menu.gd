class_name StartMenu
extends Control
# Menu de départ : titre, choix du perso (aperçu 3D qui tourne), choix de la difficulté, bouton JOUER.
# Le jeu est en pause derrière.
# Manette : ◀ ▶ (croix ou stick) = perso, ▲ ▼ = difficulté, L1 R1 = graphismes, ✕ pour jouer.
# Clavier : ← → / Q D = perso, ↑ ↓ / Z S = difficulté, G = graphismes, Entrée ou Espace pour jouer.
# Souris : flèches ou clic sur l'aperçu = perso suivant, clic sur une difficulté ou un niveau de graphismes, clic sur JOUER.

signal started

const INFO := [
	"Moitié moins de dégâts, robots lents, toujours le jour",
	"Dégâts et robots normaux, toujours le jour",
	"Plus de dégâts, robots précis, nuit glaciale et météorites",
]

var sel := 0          # difficulté
var psel := 0         # perso
var qsel := 2         # graphismes
var _quals: Array[Rect2] = []
var t := 0.0
var _rows: Array[Rect2] = []
var _play := Rect2()
var _panel := Rect2()
var _left := Rect2()
var _right := Rect2()
var _stick_x := true
var _stick_y := true

# aperçu 3D
var _vp: SubViewport
var _turn: Node3D
var _shown: Node3D
var _ap: AnimationPlayer

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	sel = Settings.difficulty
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
	var cam := Camera3D.new()
	cam.fov = 30
	cam.position = Vector3(0, 1.75, 8.6)
	cam.rotation.x = deg_to_rad(-4)
	_vp.add_child(cam)
	# socle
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
	_vp.add_child(disc)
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
	_vp.add_child(ring)
	_turn = Node3D.new()
	_turn.rotation.y = 0.5
	_vp.add_child(_turn)

# met le modèle du perso choisi sur le socle, à sa taille (même calcul que dans le jeu), en pose d'attente
func _show_perso() -> void:
	if _shown: _shown.queue_free()
	var d := Perso.get_def(psel)
	var holder := Node3D.new()
	_turn.add_child(holder)
	_shown = holder
	var model := (load(d.model) as PackedScene).instantiate() as Node3D
	holder.add_child(model)
	_ap = model.find_children("*", "AnimationPlayer", true, false)[0]
	var sk := model.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
	var own: Animation = _ap.get_animation(_ap.get_animation_list()[0])
	var lib := AnimLib.build(own, sk.get_bone_rest(sk.find_bone("mixamorig_Hips")).origin.y)
	for l in _ap.get_animation_library_list(): _ap.remove_animation_library(l)
	_ap.add_animation_library("", lib)
	Perso.tune(model, d.id, d.paint, d.own)
	_ap.play("idle")
	_ap.advance(0.0)
	var y := func(n: String) -> float:
		var b := sk.find_bone("mixamorig_" + n)
		return sk.get_bone_global_pose(b).origin.y if b >= 0 else NAN
	var top: float = y.call("HeadTop_End")
	if is_nan(top): top = y.call("Head") * 1.08
	var bot: float = minf(y.call("LeftToe_End"), y.call("RightToe_End"))
	if is_nan(bot): bot = y.call("LeftFoot") - 0.05 * top
	var k: float = d.height / (top - bot)
	model.scale = Vector3(k * d.bulk, k, k * d.bulk)
	model.position.y = -bot * k
	# tous les persos tiennent dans le cadre : on recule un peu la caméra pour les grands
	holder.scale = Vector3.ONE * (2.4 / maxf(2.4, d.height))

func _process(dt: float) -> void:
	t += dt
	size = get_viewport_rect().size
	_turn.rotation.y += dt * 0.6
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
	var n := clampi(sel + d, 0, 2)
	if n != sel:
		sel = n
		Sfx.ui("beep", -10.0, 1.2 + sel * 0.15)

func _perso(d: int) -> void:
	psel = posmod(psel + d, Perso.LIST.size())
	Sfx.ui("beep", -10.0, 1.0 + psel * 0.1)
	_show_perso()

# appliqué tout de suite
func _qual(q: int) -> void:
	if q == qsel or q < 0 or q > 2: return
	qsel = q
	Settings.set_quality(q)
	Sfx.ui("beep", -10.0, 1.1 + q * 0.15)

func _go() -> void:
	Settings.set_difficulty(sel)
	Settings.set_perso(psel)
	Sfx.ui("beep", -4.0, 1.6)
	started.emit()

func _input(e: InputEvent) -> void:
	if e is InputEventKey and e.pressed and not e.echo:
		match e.physical_keycode:
			KEY_LEFT, KEY_A: _perso(-1)
			KEY_RIGHT, KEY_D: _perso(1)
			KEY_UP, KEY_W: _move(-1)
			KEY_DOWN, KEY_S: _move(1)
			KEY_G: _qual((qsel + 1) % 3)
			KEY_ENTER, KEY_KP_ENTER, KEY_SPACE: _go()
	elif e is InputEventJoypadButton and e.pressed:
		match e.button_index:
			JOY_BUTTON_DPAD_LEFT: _perso(-1)
			JOY_BUTTON_DPAD_RIGHT: _perso(1)
			JOY_BUTTON_DPAD_UP: _move(-1)
			JOY_BUTTON_DPAD_DOWN: _move(1)
			JOY_BUTTON_LEFT_SHOULDER: _qual(qsel - 1)
			JOY_BUTTON_RIGHT_SHOULDER: _qual(qsel + 1)
			JOY_BUTTON_A: _go()
	elif e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
		if _play.has_point(e.position): _go()
		elif _left.has_point(e.position): _perso(-1)
		elif _right.has_point(e.position) or _panel.has_point(e.position): _perso(1)
		for i in _quals.size():
			if _quals[i].has_point(e.position): _qual(i)
		for i in _rows.size():
			if _rows[i].has_point(e.position):
				if e.double_click: _go()
				else: _move(i - sel)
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
	Ui.txt(self, Vector2(x - 4, h0 + 170), "Robot Arena", 124, Ui.CLAIR, -1, true)
	draw_rect(Rect2(x, h0 + 196, 96, 5), Ui.ORANGE)
	Ui.txt(self, Vector2(x, h0 + 238), "Fais décoller la fusée avant les autres robots", 22, Ui.GRIS)
	# ---- difficulté
	var y := h0 + 306.0
	Ui.txt(self, Vector2(x, y), "Difficulté", 24, Ui.CLAIR, -1, true)
	Ui.touche(self, Vector2(x + w - Ui.larg_touche("ud", 24.0), y - 8), "ud", 24.0, 0.8)
	y += 16
	_rows.clear()
	for i in 3:
		var on := i == sel
		var r := Rect2(x, y, w, 78)
		_rows.append(r)
		Ui.plaque(self, r, Color(1, 1, 1, 0.13) if on else Color(1, 1, 1, 0.045))
		if on: Ui.cadre(self, r, Ui.ORANGE, 2.5)
		Ui.txt(self, r.position + Vector2(24, 36), Settings.DIFF_NAMES[i], 30, Ui.CLAIR if on else Ui.GRIS, -1, true)
		Ui.txt(self, r.position + Vector2(24, 61), INFO[i], 17, Color(Ui.CLAIR, 0.8) if on else Color(Ui.GRIS, 0.75))
		for k in 3:          # niveau : une, deux ou trois barres
			var h := 9.0 + k * 6.0
			draw_rect(Rect2(r.end.x - 60 + k * 13, r.position.y + 43 - h, 8, h), (Ui.ORANGE if on else Ui.GRIS) if k <= i else Color(1, 1, 1, 0.13))
		y += 88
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
	_play = Rect2(x, y + 78, w, 80)
	Ui.plaque(self, _play, Ui.ORANGE.lerp(Color.WHITE, 0.10 + 0.10 * sin(t * 4.0)), 16.0)
	Ui.txt(self, _play.get_center() + Vector2(0, 14), "Jouer", 44, Ui.ENCRE, 0, true)
	Ui.touche(self, Vector2(_play.end.x - Ui.larg_touche("ok", 34.0) - 26, _play.get_center().y), "ok", 34.0)
	# ---- perso : en grand à droite
	var cx := (x + w + S.x) / 2.0
	var cote := minf(S.y * 0.86, S.x - x - w - 60.0)
	var ap := Rect2(cx - cote / 2, (S.y * 0.9 - cote) / 2, cote, cote)
	var ech := get_viewport().get_screen_transform().get_scale().x      # aperçu net quelle que soit la taille de l écran
	var px := Vector2i(Vector2.ONE * clampf(cote * ech, 256.0, 2048.0))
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
	Ui.txt(self, Vector2(cx, ny + 30), d.info, 20, Color(Ui.CLAIR, 0.75), 0, false, true)
	var n := Perso.LIST.size()
	for i in n:
		var r := Rect2(cx - n * 17 + i * 34 + 2, ny + 50, 30, 5)
		draw_rect(r, Ui.ORANGE if i == psel else Color(1, 1, 1, 0.28))
