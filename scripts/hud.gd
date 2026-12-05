extends Control
# Interface : viseur (qui s'écarte avec la dispersion), barre d'objets, munitions, vie, marqueur de touche,
# chiffres de dégâts au-dessus des cibles et fil des éliminations.

var player: Player
var cold: Cold
var event_msg := ""
var event_t := 0.0
var hm_t := 0.0
var hm_head := false
var nums: Array = []     # [Label, position 3D, durée]
var feed: Array = []     # [texte, durée]
var font_big := 22
var zone_msg := ""
var zone_t := 0.0
var endgame: Endgame = null
var center_msg := ""   # message au centre (élimination)

var frost_fx: ColorRect
var hurt_fx: ColorRect

func _vignette(c: Color, crystals: float) -> ColorRect:
	var r := ColorRect.new()
	r.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/vignette.gdshader")
	m.set_shader_parameter("col", c)
	m.set_shader_parameter("crystals", crystals)
	r.material = m
	add_child(r)
	return r

func _ready() -> void:
	add_to_group("hud")
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	frost_fx = _vignette(Color(0.78, 0.92, 1.0, 0.75), 1.0)
	hurt_fx = _vignette(Color(0.85, 0.0, 0.0, 0.6), 0.0)

func hit(target: Node3D, dmg: int, head: bool) -> void:
	hm_t = 0.15
	hm_head = head
	Sfx.ui("hitmarker", -8.0, 1.4 if head else 1.0)
	var l := Label.new()
	l.text = str(dmg)
	l.add_theme_font_size_override("font_size", 30 if head else 24)
	l.add_theme_color_override("font_color", Color("ffd23f") if head else Color.WHITE)
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, .8))
	l.add_theme_constant_override("outline_size", 6)
	add_child(l)
	nums.append([l, target.global_position + Vector3(randf_range(-.3, .3), float(target.get("h")) + 0.3, randf_range(-.3, .3)), 0.9])

func show_event(s: String) -> void:
	event_msg = s
	event_t = 4.5

func show_zone(n: String) -> void:
	zone_msg = n
	zone_t = 3.5

func add_feed(t: String) -> void:
	feed.push_front([t, 6.0])
	if feed.size() > 6: feed.pop_back()

func _process(dt: float) -> void:
	hm_t -= dt
	zone_t -= dt
	if player:
		(frost_fx.material as ShaderMaterial).set_shader_parameter("amount", player.frost)
		(hurt_fx.material as ShaderMaterial).set_shader_parameter("amount", clampf(player.hurt_t * 0.9, 0.0, 0.45))
	event_t -= dt
	var cam := get_viewport().get_camera_3d()
	for i in range(nums.size() - 1, -1, -1):
		var n: Array = nums[i]
		n[2] -= dt
		n[1] += Vector3(0, dt * 0.8, 0)
		var l: Label = n[0]
		if n[2] <= 0 or cam == null or cam.is_position_behind(n[1]):
			l.queue_free(); nums.remove_at(i); continue
		l.position = cam.unproject_position(n[1]) - l.size / 2
		l.modulate.a = clampf(n[2] * 2.5, 0, 1)
	for f in feed: f[1] -= dt
	feed = feed.filter(func(f): return f[1] > 0)
	queue_redraw()

func _draw() -> void:
	if player == null: return
	var S := size
	var c := S / 2
	var font := get_theme_default_font()
	# --- température (en bas à gauche, au-dessus de la vie)
	if cold:
		var tc := -20.0 - cold.night * 60.0
		var st := ""
		var scol := Color.WHITE
		if not cold.cold_on:
			st = ("☀ Jour  " if cold.night < 0.2 else "🌆 Coucher de soleil  ") + str(roundi(tc)) + " °C"
		elif player.warm:
			st = "🔥 Refuge chaud"
			scol = Color(1, 0.7, 0.35)
		else:
			st = "❄ " + str(roundi(tc)) + " °C — " + ("GELÉ : -%d PV/s" % roundi(cold.cold_dps()) if player.frost >= 1.0 else "givre %d %%" % roundi(player.frost * 100))
			scol = Color(0.7, 0.88, 1.0)
		draw_string_outline(font, Vector2(24, S.y - 100), st, HORIZONTAL_ALIGNMENT_LEFT, -1, 20, 6, Color.BLACK)
		draw_string(font, Vector2(24, S.y - 100), st, HORIZONTAL_ALIGNMENT_LEFT, -1, 20, scol)
		if cold.cold_on and not player.warm:
			draw_rect(Rect2(24, S.y - 93, 300, 6), Color(0, 0, 0, 0.5))
			draw_rect(Rect2(24, S.y - 93, 300 * player.frost, 6), Color(0.7, 0.9, 1.0))
	# --- annonce (nuit, météorites, chauffages)
	if event_t > 0:
		var ea := clampf(event_t, 0.0, 1.0) * clampf((4.5 - event_t) * 3.0, 0.0, 1.0)
		var es := font.get_string_size(event_msg, HORIZONTAL_ALIGNMENT_LEFT, -1, 26)
		var ep := Vector2(c.x - es.x / 2, S.y * 0.4)
		draw_string_outline(font, ep, event_msg, HORIZONTAL_ALIGNMENT_LEFT, -1, 26, 7, Color(0, 0, 0, 0.8 * ea))
		draw_string(font, ep, event_msg, HORIZONTAL_ALIGNMENT_LEFT, -1, 26, Color(1, 0.85, 0.6, ea))

	if center_msg != "":
		var ts := font.get_string_size(center_msg, HORIZONTAL_ALIGNMENT_LEFT, -1, 34)
		draw_string_outline(font, Vector2(c.x - ts.x / 2, c.y - 60), center_msg, HORIZONTAL_ALIGNMENT_LEFT, -1, 34, 8, Color.BLACK)
		draw_string(font, Vector2(c.x - ts.x / 2, c.y - 60), center_msg, HORIZONTAL_ALIGNMENT_LEFT, -1, 34, Color(1, 0.85, 0.3))
	# --- viseur
	var w := player.wpn()
	if player.alive and player.building:
		draw_circle(c, 3, Color.WHITE)
	elif player.alive and w.has("dmg"):
		if player.scoped:
			draw_circle(c, S.y * 0.42, Color(0, 0, 0, 0), false, 3)
			draw_line(Vector2(c.x - S.y * .42, c.y), Vector2(c.x + S.y * .42, c.y), Color(0, 0, 0, .8), 2)
			draw_line(Vector2(c.x, c.y - S.y * .42), Vector2(c.x, c.y + S.y * .42), Color(0, 0, 0, .8), 2)
		elif w.get("melee", false):
			draw_circle(c, 3, Color.WHITE)
		else:
			var sp: float = (w.sa if player.aiming else w.sh) + player.bloom * 0.01
			var g := 6.0 + sp * S.y * 0.9
			for d in [Vector2(1, 0), Vector2(-1, 0), Vector2(0, 1), Vector2(0, -1)]:
				draw_line(c + d * g, c + d * (g + 10), Color(0, 0, 0, .6), 4)
				draw_line(c + d * g, c + d * (g + 10), Color.WHITE, 2)
			draw_circle(c, 1.6, Color.WHITE)
	if hm_t > 0:
		var col := Color("ffd23f") if hm_head else Color.WHITE
		for d in [Vector2(1, 1), Vector2(-1, 1), Vector2(1, -1), Vector2(-1, -1)]:
			draw_line(c + d * 7, c + d * 15, col, 3)
	# --- barre d'objets (en bas à droite) : épée + 5 emplacements
	var bw := 104.0
	var bh := 58.0
	var x0 := S.x - 3 * (bw + 6) - 20
	var y0 := S.y - bh - 24
	if player.building:
		_draw_build(font, S, bw, bh)
		return
	for i in 3:
		var it = player.inv[i] if i > 0 else null
		var r := Rect2(x0 + i * (bw + 6), y0, bw, bh)
		var rar_col: Color = Color(.75, .75, .78) if i == 0 else (Weapons.RAR[it.r].c if it != null else Color(.3, .3, .32))
		draw_rect(r, Color(0, 0, 0, .45))
		draw_rect(Rect2(r.position + Vector2(0, bh - 5), Vector2(bw, 5)), rar_col)
		if i == player.slot: draw_rect(r.grow(2), Color("ffd23f"), false, 3)
		var nm: String = "Épée" if i == 0 else (Weapons.TYPES[it.t].n if it != null else "")
		draw_string(font, r.position + Vector2(8, 20), nm, HORIZONTAL_ALIGNMENT_LEFT, bw - 12, 14, Color.WHITE)
		if it != null:
			var st := Weapons.stat(it)
			var res := player.reserve(st.ammo)
			var txt := str(it.mag) + " | " + ("∞" if is_inf(res) else str(int(res)))
			draw_string(font, r.position + Vector2(8, 42), txt, HORIZONTAL_ALIGNMENT_LEFT, bw - 12, 16, Color(1, 1, 1, .9))
	# --- rechargement
	if player.reload_t > 0:
		var st := Weapons.stat(player.inv[player.reload_slot]) if player.inv[player.reload_slot] != null else {}
		var k := 1.0 - player.reload_t / float(st.get("rel", 1.0))
		draw_rect(Rect2(c + Vector2(-60, 40), Vector2(120, 6)), Color(0, 0, 0, .5))
		draw_rect(Rect2(c + Vector2(-60, 40), Vector2(120 * k, 6)), Color.WHITE)
		draw_string(font, c + Vector2(-60, 64), "Rechargement…", HORIZONTAL_ALIGNMENT_CENTER, 120, 15)
	# --- vie et bouclier (en bas à gauche)
	var hx := 24.0
	var hy := S.y - 48
	draw_rect(Rect2(hx, hy, 300, 18), Color(0, 0, 0, .5))
	draw_rect(Rect2(hx, hy, 3.0 * player.hp, 18), Color("4fd14f"))
	draw_string(font, Vector2(hx + 6, hy + 14), "Vie " + str(player.hp), HORIZONTAL_ALIGNMENT_LEFT, -1, 14)
	draw_rect(Rect2(hx, hy - 14, 300, 10), Color(0, 0, 0, .5))
	draw_rect(Rect2(hx, hy - 14, 300.0 * player.sh / Player.MAX_SH, 10), Color("4f9bff"))   # bouclier plein = barre pleine
	draw_string_outline(font, Vector2(hx + 6, hy - 5), "Bouclier " + str(player.sh), HORIZONTAL_ALIGNMENT_LEFT, -1, 11, 3, Color.BLACK)
	draw_string(font, Vector2(hx + 6, hy - 5), "Bouclier " + str(player.sh), HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(0.85, 0.93, 1.0))
	# état du bouclier : vide (il faut une borne), en recharge à une borne, ou qui remonte tout seul
	var stx := ""
	var stc := Color(0.55, 0.78, 1.0)
	if player.charging_t > 0.0: stx = "Recharge du bouclier…"
	elif player.sh <= 0 and player.alive:
		stx = "Bouclier vide : borne de recharge dans un bâtiment"
		stc = Color(1.0, 0.55, 0.35) if fmod(Time.get_ticks_msec() / 1000.0, 1.0) < 0.6 else Color(1.0, 0.8, 0.6)
	elif player.sh < Player.MAX_SH and player.calm_t >= Settings.diff(Settings.REGEN_DELAY): stx = "Bouclier : régénération"
	if stx != "":
		draw_string_outline(font, Vector2(hx + 308, hy - 4), stx, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, 4, Color.BLACK)
		draw_string(font, Vector2(hx + 308, hy - 4), stx, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, stc)
	var dtx := "Difficulté : " + Settings.diff_name() + "  (Options / Tab)"
	draw_string_outline(font, Vector2(hx + 308, hy + 14), dtx, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, 4, Color.BLACK)
	draw_string(font, Vector2(hx + 308, hy + 14), dtx, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(1, 1, 1, 0.75))
	# --- jauge des réacteurs (double saut)
	var jy := hy - 27
	var jcol := Color(0.75, 0.93, 1.0)
	if player.jet_fuel < Player.FUEL_BOOST: jcol = Color(1.0, 0.6, 0.25)
	if player.fuel_deny > 0.0 and fmod(player.fuel_deny, 0.2) < 0.1: jcol = Color(1.0, 0.2, 0.15)
	draw_rect(Rect2(hx, jy, 220, 8), Color(0, 0, 0, .5))
	draw_rect(Rect2(hx, jy, 220 * player.jet_fuel, 8), jcol)
	draw_line(Vector2(hx + 220 * Player.FUEL_BOOST, jy), Vector2(hx + 220 * Player.FUEL_BOOST, jy + 8), Color(0, 0, 0, 0.7), 2)
	draw_string_outline(font, Vector2(hx + 228, jy + 9), "Réacteurs", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, 4, Color.BLACK)
	draw_string(font, Vector2(hx + 228, jy + 9), "Réacteurs", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, jcol)
	_draw_waypoints(font, S)
	# --- fin de partie : action possible et objectifs
	var upr := player.use_prompt()
	if upr != "":
		var pt := "□ / R : " + upr
		draw_string_outline(font, Vector2(0, S.y - 150), pt, HORIZONTAL_ALIGNMENT_CENTER, S.x, 24, 7, Color.BLACK)
		draw_string(font, Vector2(0, S.y - 150), pt, HORIZONTAL_ALIGNMENT_CENTER, S.x, 24, Color("ffd23f"))
	if endgame:
		var ox := S.x - 336.0
		var oy := 250.0
		var obs: Array = endgame.objectives()
		draw_rect(Rect2(ox - 8, oy - 4, 336, 30 + obs.size() * 22), Color(0, 0, 0, 0.45))
		draw_string(font, Vector2(ox, oy + 16), "MISSION : faire décoller la fusée", HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color("ffd23f"))
		var first := true
		for i in obs.size():
			var ok: bool = obs[i][1]
			var col := Color(0.55, 0.95, 0.6) if ok else (Color.WHITE if first else Color(1, 1, 1, 0.45))
			if not ok: first = false
			draw_string(font, Vector2(ox, oy + 38 + i * 22), ("✓ " if ok else "• ") + String(obs[i][0]), HORIZONTAL_ALIGNMENT_LEFT, 326, 14, col)
	# --- fil des éliminations
	for i in feed.size():
		draw_string(font, Vector2(S.x - 420, 400 + i * 24), feed[i][0], HORIZONTAL_ALIGNMENT_RIGHT, 400, 16, Color(1, 1, 1, clampf(feed[i][1], 0, 1)))

# barre de construction : les 4 pièces avec leur bouton, et les matériaux
# repères de mission à l écran : losange + nom + distance ; collé au bord avec une flèche quand c est hors champ
func _draw_waypoints(font: Font, S: Vector2) -> void:
	if endgame == null or not player.alive: return
	var cam := get_viewport().get_camera_3d()
	if cam == null: return
	var rect := Rect2(Vector2(70, 110), S - Vector2(420, 250))   # pas sous la mini-carte ni la mission
	var c := rect.get_center()
	for wp in endgame.waypoints():
		var p: Vector3 = wp[0] + Vector3.UP * 1.2
		var col: Color = wp[1]
		var dist := player.global_position.distance_to(wp[0])
		var behind := cam.is_position_behind(p)
		var sp := cam.unproject_position(p)
		var off := behind or not rect.has_point(sp)
		if off:
			var d := sp - c
			if behind: d = -d
			if d.length() < 1.0: d = Vector2(0, 1)
			var kx := absf(rect.size.x / 2 / d.x) if absf(d.x) > 0.001 else INF
			var ky := absf(rect.size.y / 2 / d.y) if absf(d.y) > 0.001 else INF
			sp = c + d * minf(kx, ky)
			var n := d.normalized()
			var tip := sp + n * 26
			var side := Vector2(-n.y, n.x)
			draw_colored_polygon(PackedVector2Array([tip, sp + n * 12 + side * 9, sp + n * 12 - side * 9]), col)
		var s := 11.0
		var dia := PackedVector2Array([sp + Vector2(0, -s), sp + Vector2(s, 0), sp + Vector2(0, s), sp + Vector2(-s, 0)])
		draw_colored_polygon(dia, col)
		draw_polyline(dia + PackedVector2Array([dia[0]]), Color.BLACK, 2.0)
		var txt := String(wp[2]) + " · " + str(roundi(dist)) + " m"
		var tw := font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x
		var tp := sp + Vector2(-tw / 2, 32)
		tp.x = clampf(tp.x, 8, S.x - tw - 8)
		draw_string_outline(font, tp, txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, 6, Color.BLACK)
		draw_string(font, tp, txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, col)

func _draw_build(font: Font, S: Vector2, bw: float, bh: float) -> void:
	var P := [["wall", "Mur", "R2"], ["ramp", "Escalier", "L2"], ["floor", "Sol", "R1"], ["cone", "Toit", "L1"]]
	var x0 := S.x - 4 * (bw + 6) - 20
	var y0 := S.y - bh - 24
	for i in 4:
		var r := Rect2(x0 + i * (bw + 6), y0, bw, bh)
		draw_rect(r, Color(0.1, 0.25, 0.5, .55))
		if P[i][0] == player.sel_piece: draw_rect(r.grow(2), Color("4d9bff"), false, 3)
		draw_string(font, r.position + Vector2(8, 22), P[i][1], HORIZONTAL_ALIGNMENT_LEFT, bw - 12, 16, Color.WHITE)
		draw_string(font, r.position + Vector2(8, 44), P[i][2], HORIZONTAL_ALIGNMENT_LEFT, bw - 12, 14, Color(1, 1, 1, .7))
	var m := "∞" if is_inf(player.mats) else str(int(player.mats))
	draw_string(font, Vector2(x0, y0 - 14), "MODE CONSTRUCTION  ·  Bois : " + m + "  ·  □ pivoter l'escalier  ·  ○ retour au combat", HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color.WHITE)
