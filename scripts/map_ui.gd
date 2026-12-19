class_name MapUI
extends Control
# Carte : mini-carte en haut à droite (nord en haut, centrée sur le joueur)
# et grande carte de toute la planète (touche M, bouton Créer ou pavé tactile de la manette).
# Le relief est dessiné une fois depuis les hauteurs du terrain, puis mis à jour quand une météorite creuse.

const MINI := 210.0       # taille de la mini-carte (pixels)
const MINI_R := 70.0      # demi-largeur couverte par la mini-carte (mètres)
const SEEN := 2.5         # un ennemi qui tire reste affiché ce temps (s)
const SEEN_R := 90.0      # … s il est à moins de cette distance

var mars: Mars
var player: Player
var cold: Cold
var modules: Array = []
var endgame: Endgame = null
var img: Image
var tex: ImageTexture
var big := false
var seen := {}            # Fighter -> temps restant
var t := 0.0

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)
	img = Image.create(Mars.N, Mars.N, false, Image.FORMAT_RGB8)
	_render(Rect2i(0, 0, Mars.N, Mars.N))
	tex = ImageTexture.create_from_image(img)
	mars.terrain_changed.connect(func(r: Rect2i) -> void:
		_render(r)
		tex.update(img))

# ---------------- relief
func _render(r: Rect2i) -> void:
	var H := mars.heights
	var N := Mars.N
	var lo: Color = Mars.look().map_lo
	var hi: Color = Mars.look().map_hi
	for j in range(maxi(r.position.y, 1), mini(r.end.y, N - 1)):
		for i in range(maxi(r.position.x, 1), mini(r.end.x, N - 1)):
			var k := j * N + i
			var x := float(i - Mars.MAP)
			var z := float(j - Mars.MAP)
			var c: Color
			if mars.lake_d(x, z) < 1.1:
				c = Color("bcd6e0")
			else:
				c = lo.lerp(hi, clampf((H[k] + 8.0) / 30.0, 0.0, 1.0))
				# ombrage : lumière venant du nord-ouest
				var sl := (H[k - 1] - H[k + 1]) + (H[k - N] - H[k + N])
				c = c * clampf(1.0 + sl * 0.35, 0.45, 1.35)
			img.set_pixel(i, j, c)

# ---------------- mise à jour
func _process(dt: float) -> void:
	t += dt
	size = get_viewport_rect().size
	if Input.is_action_just_pressed("map"): big = not big
	for f in get_tree().get_nodes_in_group("fighters"):
		var fi := f as Fighter
		if fi == player or not fi.alive: continue
		if fi.fire_t > 0.3 and fi.global_position.distance_to(player.global_position) < SEEN_R: seen[fi] = SEEN
	for f in seen.keys():
		seen[f] -= dt
		if seen[f] <= 0.0 or not is_instance_valid(f) or not (f as Fighter).alive: seen.erase(f)
	queue_redraw()

# ---------------- dessin
func _draw() -> void:
	if player == null or size.x < 400: return
	var S := size
	if big:
		var side := minf(S.y - 130.0, S.x - 240.0)
		var o := Vector2((S.x - side) / 2, (S.y - side) / 2 + 10)
		draw_rect(Rect2(Vector2.ZERO, S), Color(0, 0, 0, 0.55))
		_map(Rect2(o, Vector2(side, side)), Vector2.ZERO, float(Mars.MAP), true)
	else:
		_map(Rect2(Vector2(S.x - MINI - 16, 16), Vector2(MINI, MINI)), Vector2(player.global_position.x, player.global_position.z), MINI_R, false)

# dessine la zone [centre ± demi] (mètres) dans le rectangle R
func _map(R: Rect2, ctr: Vector2, half: float, full: bool) -> void:
	var font := get_theme_default_font()
	var sc := R.size.x / (half * 2.0)
	draw_rect(R.grow(3), Color(0, 0, 0, 0.6))
	var src := Rect2(ctr.x + Mars.MAP - half, ctr.y + Mars.MAP - half, half * 2.0, half * 2.0)
	draw_texture_rect_region(tex, R, src)
	var to := func(w: Vector3) -> Vector2: return R.position + (Vector2(w.x, w.z) - ctr + Vector2(half, half)) * sc
	var inside := func(p: Vector2, m: float) -> bool: return R.grow(-m).has_point(p)
	# noms des zones (grande carte)
	if full:
		for zn in Mars.ZONES:
			var zp: Vector2 = to.call(Vector3(zn[1].x, 0, zn[1].y))
			draw_arc(zp, float(zn[2]) * sc, 0, TAU, 48, Color(1, 1, 1, 0.25), 1.5)
			var ts := font.get_string_size(zn[0], HORIZONTAL_ALIGNMENT_LEFT, -1, 15)
			draw_string_outline(font, zp - Vector2(ts.x / 2, 0), zn[0], HORIZONTAL_ALIGNMENT_LEFT, -1, 15, 5, Color(0, 0, 0, 0.8))
			draw_string(font, zp - Vector2(ts.x / 2, 0), zn[0], HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color(1, 0.95, 0.85))
	# refuges chauds (chauffages, cratères)
	if cold:
		for rf in cold.refuges:
			if not (rf.decal as Decal).visible: continue          # chauffage éteint (pas de nuit)
			var p: Vector2 = to.call(rf.pos)
			if inside.call(p, -rf.r * sc):
				draw_circle(p, rf.r * sc, Color(1, 0.5, 0.15, 0.22))
				draw_arc(p, rf.r * sc, 0, TAU, 32, Color(1, 0.6, 0.2, 0.7), 1.5)
		# alertes de météorite : cercle rouge qui clignote
		for w in cold.warnings:
			var p: Vector2 = to.call(w.pos)
			if inside.call(p, 0.0) and fmod(t, 0.5) < 0.32:
				draw_arc(p, Cold.BLAST_R * sc, 0, TAU, 32, Color(1, 0.15, 0.1), 2.5)
	# modules de départ (bleu tant que leur dôme tient)
	for m in modules:
		var md := m as SpawnModule
		var p: Vector2 = to.call(md.global_position)
		if not inside.call(p, 3): continue
		if md.dome.active(): draw_circle(p, md.dome.R * sc, Color(0.25, 0.6, 1.0, 0.45))
		draw_rect(Rect2(p - Vector2(3.5, 3.5), Vector2(7, 7)), Color(0.95, 0.95, 0.92))
		draw_rect(Rect2(p - Vector2(3.5, 3.5), Vector2(7, 7)), Color(0, 0, 0, 0.7), false, 1.0)
	# tourelles (rouge foncé), stations et drones (violet)
	for n in get_tree().get_nodes_in_group("turrets"):
		var tu := n as Turret
		var p: Vector2 = to.call(tu.global_position)
		if inside.call(p, 3):
			var col := Color(0.85, 0.15, 0.1) if tu.alive else Color(0.35, 0.3, 0.3)
			draw_colored_polygon(PackedVector2Array([p + Vector2(0, -5), p + Vector2(4.5, 4), p + Vector2(-4.5, 4)]), col)
	for n in get_tree().get_nodes_in_group("drones"):
		var dr := n as Drone
		if dr.state == Drone.DEAD: continue
		var p: Vector2 = to.call(dr.global_position)
		if inside.call(p, 3): draw_circle(p, 3.5, Color(0.75, 0.35, 1.0))
	# ennemis repérés parce qu ils tirent
	for f in seen:
		var p: Vector2 = to.call((f as Fighter).global_position)
		if inside.call(p, 3):
			var a := clampf(float(seen[f]) / SEEN, 0.0, 1.0)
			draw_circle(p, 4.5, Color(1, 0.2, 0.15, a))
			draw_arc(p, 4.5 + (1.0 - a) * 8.0, 0, TAU, 16, Color(1, 0.2, 0.15, a * 0.7), 1.5)
	# objectifs de fin de partie (losanges ; l objectif en cours clignote et reste au bord de la mini-carte)
	if endgame:
		for mk in endgame.markers():
			var p: Vector2 = to.call(mk[0])
			var cur: bool = mk[3]
			if not inside.call(p, 6):
				if not cur: continue
				var rr := R.grow(-8)
				p = Vector2(clampf(p.x, rr.position.x, rr.end.x), clampf(p.y, rr.position.y, rr.end.y))
			var s := 7.0 if cur else 5.0
			var col: Color = mk[1]
			if cur and fmod(t, 0.8) > 0.55: col = Color.WHITE
			var dia := PackedVector2Array([p + Vector2(0, -s), p + Vector2(s, 0), p + Vector2(0, s), p + Vector2(-s, 0)])
			draw_colored_polygon(dia, col)
			draw_polyline(dia + PackedVector2Array([dia[0]]), Color.BLACK, 1.5)
			if full or cur:
				var tw := font.get_string_size(mk[2], HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x
				var lp := p + (Vector2(10, 5) if p.x + 12 + tw < R.end.x else Vector2(-12 - tw, 5))
				lp.y = clampf(lp.y, R.position.y + 14, R.end.y - 4)
				draw_string_outline(font, lp, mk[2], HORIZONTAL_ALIGNMENT_LEFT, -1, 13, 4, Color.BLACK)
				draw_string(font, lp, mk[2], HORIZONTAL_ALIGNMENT_LEFT, -1, 13, col)
	# joueur : flèche jaune dans la direction du regard
	var pp: Vector2 = to.call(player.global_position)
	if inside.call(pp, 0.0):
		var f := Vector2(sin(player.yaw), cos(player.yaw))
		var r := Vector2(-f.y, f.x)
		var tri := PackedVector2Array([pp + f * 9, pp - f * 5 + r * 6, pp - f * 2, pp - f * 5 - r * 6])
		draw_colored_polygon(tri, Color("ffd23f"))
		draw_polyline(tri + PackedVector2Array([tri[0]]), Color.BLACK, 1.5)
	# nord
	draw_string_outline(font, R.position + Vector2(R.size.x / 2 - 5, 16), "N", HORIZONTAL_ALIGNMENT_LEFT, -1, 15, 5, Color.BLACK)
	draw_string(font, R.position + Vector2(R.size.x / 2 - 5, 16), "N", HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color.WHITE)
	if full:
		# légende en couleurs
		var items := [["■", "module de départ", Color(0.95, 0.95, 0.92)], ["●", "dôme", Color(0.35, 0.7, 1.0)],
			["●", "refuge chaud", Color(1, 0.6, 0.2)], ["▲", "tourelle", Color(0.85, 0.15, 0.1)],
			["●", "drone", Color(0.75, 0.35, 1.0)], ["●", "ennemi qui tire", Color(1, 0.2, 0.15)], ["◆", "mission", Color("ffd23f")], ["", "M / Créer : fermer", Color(1, 1, 1, 0.7)]]
		var x := R.position.x
		var y := R.position.y + R.size.y + 26
		for it in items:
			for part in [[it[0], it[2]], [" " + it[1] + "    ", Color(1, 1, 1, 0.9)]]:
				if part[0] == "": continue
				draw_string_outline(font, Vector2(x, y), part[0], HORIZONTAL_ALIGNMENT_LEFT, -1, 15, 5, Color.BLACK)
				draw_string(font, Vector2(x, y), part[0], HORIZONTAL_ALIGNMENT_LEFT, -1, 15, part[1])
				x += font.get_string_size(part[0], HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x
