class_name StartMenu
extends Control
# Menu de départ : titre, choix du perso (aperçu 3D qui tourne), choix de la difficulté, bouton JOUER.
# Le jeu est en pause derrière.
# Manette : ◀ ▶ (croix ou stick) = perso, ▲ ▼ = difficulté, L1 R1 = graphismes, ✕ pour jouer.
# Clavier : ← → / Q D = perso, ↑ ↓ / Z S = difficulté, G = graphismes, Entrée ou Espace pour jouer.
# Souris : flèches ou clic sur l'aperçu = perso suivant, clic sur une difficulté ou un niveau de graphismes, clic sur JOUER.

signal started

const INFO := [
	"Dégâts reçus ÷2 · robots lents et peu précis · toujours le jour",
	"Dégâts normaux · robots normaux · toujours le jour",
	"Dégâts ×1,4 · robots précis · nuit glaciale et météorites",
]
const COLS := [Color("4fd14f"), Color("ffd23f"), Color("ff5a3c")]
const ORANGE := Color("e2692a")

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
var _box: SubViewportContainer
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
	_box = SubViewportContainer.new()
	_box.stretch = true
	_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_box)
	_vp = SubViewport.new()
	_vp.own_world_3d = true
	_vp.transparent_bg = true
	_vp.msaa_3d = Viewport.MSAA_4X
	_box.add_child(_vp)
	var env := Environment.new()
	env.background_mode = Environment.BG_CLEAR_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.55, 0.45, 0.42)
	env.ambient_light_energy = 0.7
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	var we := WorldEnvironment.new()
	we.environment = env
	_vp.add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation = Vector3(deg_to_rad(-40), deg_to_rad(-30), 0)
	sun.light_energy = 1.3
	sun.light_color = Color(1.0, 0.9, 0.82)
	sun.shadow_enabled = true
	_vp.add_child(sun)
	var rim := OmniLight3D.new()           # contre-jour orange de Mars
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
	glow.albedo_color = ORANGE
	glow.emission_enabled = true
	glow.emission = ORANGE
	glow.emission_energy_multiplier = 2.0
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

func _txt(font: Font, p: Vector2, s: String, w: float, fs: int, c: Color, outline := 0, al := HORIZONTAL_ALIGNMENT_CENTER) -> void:
	if outline > 0: draw_string_outline(font, p, s, al, w, fs, outline, Color(0, 0, 0, 0.8))
	draw_string(font, p, s, al, w, fs, c)

func _draw() -> void:
	var S := size
	var font := get_theme_default_font()
	# fond : voile sombre teinté Mars, bandeaux haut et bas
	draw_rect(Rect2(Vector2.ZERO, S), Color(0.08, 0.04, 0.03, 0.93))
	draw_rect(Rect2(0, 0, S.x, 4), ORANGE)
	draw_rect(Rect2(0, S.y - 4, S.x, 4), ORANGE)
	# titre
	var ty := S.y * 0.12
	_txt(font, Vector2(0, ty), "ROBOT ARENA", S.x, 60, Color(1, 0.93, 0.85), 10)
	_txt(font, Vector2(0, ty + 36), "Mars · fais décoller la fusée avant les autres robots", S.x, 20, Color(1, 0.75, 0.55), 6)
	var top := S.y * 0.25
	var bottom := S.y * 0.86
	var gap := S.x * 0.04
	var pw := S.x * 0.38
	var rw := S.x * 0.42
	var x0 := (S.x - pw - gap - rw) / 2
	# ---- perso
	_txt(font, Vector2(x0, top - 10), "TON PERSO", pw, 18, Color(1, 1, 1, 0.8), 5)
	_panel = Rect2(x0, top, pw, bottom - top)
	draw_rect(_panel, Color(0.05, 0.05, 0.07, 0.8))
	draw_rect(_panel, Color(ORANGE, 0.8), false, 2.0)
	var name_h := 74.0
	var aw := 46.0
	_left = Rect2(_panel.position.x, _panel.position.y, aw, _panel.size.y - name_h)
	_right = Rect2(_panel.end.x - aw, _panel.position.y, aw, _panel.size.y - name_h)
	_box.position = Vector2(_panel.position.x + aw, _panel.position.y + 4)
	_box.size = Vector2(_panel.size.x - aw * 2, _panel.size.y - name_h - 4)
	var bob := sin(t * 4.0) * 3.0
	var ac := Vector2(0, _left.get_center().y)
	draw_colored_polygon(PackedVector2Array([Vector2(_left.position.x + 12 - bob, ac.y), Vector2(_left.end.x - 8 - bob, ac.y - 22), Vector2(_left.end.x - 8 - bob, ac.y + 22)]), ORANGE)
	draw_colored_polygon(PackedVector2Array([Vector2(_right.end.x - 12 + bob, ac.y), Vector2(_right.position.x + 8 + bob, ac.y - 22), Vector2(_right.position.x + 8 + bob, ac.y + 22)]), ORANGE)
	var d := Perso.get_def(psel)
	var ny := _panel.end.y - name_h
	draw_rect(Rect2(_panel.position.x, ny, _panel.size.x, name_h), Color(0, 0, 0, 0.45))
	_txt(font, Vector2(_panel.position.x, ny + 34), String(d.n).to_upper(), _panel.size.x, 30, Color(1, 0.93, 0.85), 6)
	_txt(font, Vector2(_panel.position.x, ny + 58), d.info + "  ·  " + str(psel + 1) + " / " + str(Perso.LIST.size()), _panel.size.x, 15, Color(1, 1, 1, 0.75))
	# ---- difficulté
	var rx := x0 + pw + gap
	_txt(font, Vector2(rx, top - 10), "DIFFICULTÉ", rw, 18, Color(1, 1, 1, 0.8), 5)
	var play_h := 64.0
	var qh := 44.0
	var rh := (bottom - top - play_h - qh - 4 * 14.0) / 3.0
	_rows.clear()
	for i in 3:
		var on := i == sel
		var r := Rect2(rx, top + i * (rh + 14.0), rw, rh)
		if on: r = r.grow(3 + sin(t * 4.0) * 1.5)
		_rows.append(r)
		var col: Color = COLS[i]
		draw_rect(r, Color(0.05, 0.05, 0.07, 0.88 if on else 0.6))
		draw_rect(r, col if on else Color(col, 0.35), false, 4.0 if on else 2.0)
		draw_rect(Rect2(r.position, Vector2(8, r.size.y)), col if on else Color(col, 0.4))
		var nm: String = Settings.DIFF_NAMES[i]
		_txt(font, r.position + Vector2(26, r.size.y * 0.5 - 2), nm.to_upper(), r.size.x - 40, 30, col if on else Color(col, 0.6), 6, HORIZONTAL_ALIGNMENT_LEFT)
		_txt(font, r.position + Vector2(26, r.size.y * 0.5 + 24), INFO[i], r.size.x - 40, 15, Color(1, 1, 1, 0.85 if on else 0.45), 0, HORIZONTAL_ALIGNMENT_LEFT)
	# ---- graphismes : trois boutons sur une ligne
	var qy := bottom - play_h - 14.0 - qh
	var lw := 130.0
	_txt(font, Vector2(rx, qy + 28), "GRAPHISMES", lw, 18, Color(1, 1, 1, 0.8), 5, HORIZONTAL_ALIGNMENT_LEFT)
	var qw := (rw - lw - 2 * 10.0) / 3.0
	_quals.clear()
	for i in 3:
		var on := i == qsel
		var r := Rect2(rx + lw + i * (qw + 10.0), qy, qw, qh)
		_quals.append(r)
		draw_rect(r, Color(ORANGE, 0.35) if on else Color(0.05, 0.05, 0.07, 0.6))
		draw_rect(r, ORANGE if on else Color(1, 1, 1, 0.25), false, 3.0 if on else 2.0)
		_txt(font, r.position + Vector2(0, 29), Settings.QUAL_NAMES[i], qw, 19, Color(1, 1, 1, 1.0 if on else 0.55), 4)
	# ---- bouton JOUER
	_play = Rect2(rx, bottom - play_h, rw, play_h)
	var pulse := 0.75 + 0.25 * sin(t * 5.0)
	draw_rect(_play, ORANGE * Color(1, 1, 1, pulse))
	draw_rect(_play, Color(1, 0.9, 0.8), false, 3.0)
	_txt(font, _play.position + Vector2(0, 44), "JOUER", rw, 34, Color.WHITE, 6)
	_txt(font, Vector2(0, S.y - 26), "◀ ▶ perso   ·   ▲ ▼ difficulté   ·   L1 R1 / G : graphismes   ·   ✕ / Entrée : jouer   ·   en jeu : Options / Échap = pause", S.x, 15, Color(1, 1, 1, 0.7), 4)
