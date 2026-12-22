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
var duel: Duel = null
var img: Image
var tex: ImageTexture
var big := false
var seen := {}            # Fighter -> temps restant
var t := 0.0
var _zone: Control        # contenu de la carte, coupé au cadre
var _ctr := Vector2.ZERO
var _half := MINI_R

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)
	img = Image.create(Mars.N, Mars.N, false, Image.FORMAT_RGB8)
	_render(Rect2i(0, 0, Mars.N, Mars.N))
	_zone = Control.new()
	_zone.clip_contents = true
	_zone.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_zone)
	_zone.draw.connect(_contenu)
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
		if fi == player or not fi.alive or player.allied(fi): continue
		if fi.fire_t > 0.3 and fi.global_position.distance_to(player.global_position) < SEEN_R: seen[fi] = SEEN
	for f in seen.keys():
		seen[f] -= dt
		if seen[f] <= 0.0 or not is_instance_valid(f) or not (f as Fighter).alive: seen.erase(f)
	if big:
		var cote := size.y - 140.0
		_zone.position = Vector2((size.x - cote - 420.0) / 2.0 + 420.0, 56.0)
		_zone.size = Vector2(cote, cote)
		_ctr = Vector2.ZERO
		_half = float(Mars.MAP)
	else:
		_zone.position = Vector2(size.x - MINI - Ui.MARGE, Ui.MARGE)
		_zone.size = Vector2(MINI, MINI)
		_ctr = Vector2(player.global_position.x, player.global_position.z)
		_half = MINI_R
	queue_redraw()
	_zone.queue_redraw()

# ---------------- dessin
# fond et cadre ; à gauche de la grande carte : la mission et la légende
func _draw() -> void:
	if player == null: return
	var S := size
	var R := Rect2(_zone.position, _zone.size)
	if not big:
		draw_rect(R.grow(4), Color(Ui.ENCRE, 0.7))
		return
	draw_rect(Rect2(Vector2.ZERO, S), Color(Ui.ENCRE, 0.86))
	draw_rect(R.grow(4), Color(0, 0, 0, 0.6))
	var x := R.position.x - 420.0
	var y := R.position.y + 34.0
	if endgame:
		Ui.txt(self, Vector2(x, y), "Mission", 44, Ui.CLAIR, -1, true)
		Ui.txt(self, Vector2(x, y + 30), "Faire décoller la fusée", 19, Ui.GRIS)
		y += 76
		var cur := true
		for o: Array in endgame.objectives():
			var fait: bool = o[1]
			var on := cur and not fait
			if on: cur = false
			var c := Vector2(x + 12, y)
			if fait: Ui.icone(self, "fait", c, 11, Ui.VERT)
			elif on: Ui.icone(self, "losange", c, 10, Ui.ORANGE)
			else: draw_arc(c, 6, 0, TAU, 24, Color(Ui.GRIS, 0.7), 1.5, true)
			Ui.txt(self, Vector2(x + 36, y + 7), o[0], 20, Ui.CLAIR if on else (Color(Ui.VERT, 0.9) if fait else Color(Ui.GRIS, 0.8)))
			y += 38
		y += 34
	if duel:
		var cp := duel as Capture
		Ui.txt(self, Vector2(x, y), "Drapeau" if cp else "Élimination", 44, Ui.CLAIR, -1, true)
		Ui.txt(self, Vector2(x, y + 30), "Vole, plante à la navette, tiens la zone" if cp else "Le premier camp à %d gagne" % Settings.but, 19, Ui.GRIS)
		y += 76
		for c: int in [Duel.NOUS, Duel.EUX]:
			Ui.txt(self, Vector2(x, y), ("Ton camp" if c == Duel.NOUS else "Adversaires") + ("" if cp else "  " + str(duel.score[c])), 24, Duel.couleur(c), -1, true)
			y += 30
			for e: Array in duel.tableau(c):
				Ui.txt(self, Vector2(x + 14, y), e[0], 18, Ui.ORANGE if e[3] else Color(Ui.CLAIR, 0.85))
				Ui.txt(self, Vector2(x + 330, y), "%d / %d" % [e[1], e[2]], 18, Color(Ui.CLAIR, 0.7), 1)
				y += 26
			y += 18
		y += 16
	Ui.txt(self, Vector2(x, y), "Légende", 26, Ui.CLAIR, -1, true)
	y += 34
	var l := [["joueur", "Toi", Ui.CLAIR], ["losange", "Objectif", Ui.ORANGE], ["module", "Module de départ", Ui.CLAIR], ["ennemi", "Robot qui tire", Ui.ROUGE],
		["tourelle", "Tourelle", Ui.ROUGE], ["drone", "Drone", Color(0.8, 0.5, 1.0)]]
	if duel: l = [["joueur", "Toi", Ui.CLAIR], ["ennemi", "Allié", Ui.VERT], ["ennemi", "Adversaire qui tire", Ui.ROUGE],
		["module", "Ton camp", Ui.VERT], ["module", "Camp adverse", Ui.ROUGE]]
	if cold and Settings.has_night(): l.append(["refuge", "Refuge chaud", Ui.ORANGE])
	for i in l.size():
		var c := Vector2(x + 12 + (i % 2) * 190, y + (i / 2) * 34)
		_signe(self, l[i][0], c, l[i][2], 0.0)
		Ui.txt(self, c + Vector2(24, 6), l[i][1], 18, Color(Ui.CLAIR, 0.85))
	Ui.aides(self, Vector2(x, S.y - 46), [["map", "fermer la carte"]], 17)

func _signe(c: CanvasItem, n: String, p: Vector2, col: Color, ang: float) -> void:
	match n:
		"joueur":
			var f := Vector2(0, -1).rotated(ang)
			var r := Vector2(-f.y, f.x)
			c.draw_circle(p, 13, Color(Ui.ENCRE, 0.55))
			c.draw_colored_polygon(PackedVector2Array([p + f * 11, p - f * 7 + r * 7.5, p - f * 3, p - f * 7 - r * 7.5]), col)
		"losange": Ui.icone(c, "losange", p, 8, col)
		"module":
			c.draw_rect(Rect2(p - Vector2(5, 5), Vector2(10, 10)), Color(Ui.ENCRE, 0.8))
			c.draw_rect(Rect2(p - Vector2(3.5, 3.5), Vector2(7, 7)), col)
		"tourelle":
			Ui.fleche(c, p + Vector2(0, 1), Vector2.UP, 8, Color(Ui.ENCRE, 0.8))
			Ui.fleche(c, p + Vector2(0, 1), Vector2.UP, 5.5, col)
		"drone":
			c.draw_circle(p, 4.5, Color(Ui.ENCRE, 0.8))
			c.draw_arc(p, 4, 0, TAU, 20, col, 2.2, true)
		"ennemi":
			c.draw_circle(p, 6.5, Color(Ui.ENCRE, 0.8 * col.a))
			c.draw_circle(p, 4.8, col)
		"refuge":
			c.draw_circle(p, 8, Color(col, 0.25))
			c.draw_arc(p, 8, 0, TAU, 24, col, 1.5, true)

# tout ce qui est sur la carte (coordonnées locales de _zone)
func _contenu() -> void:
	if player == null or _zone.size.x <= 0.0: return
	var z := _zone
	var R := Rect2(Vector2.ZERO, z.size)
	var sc := R.size.x / (_half * 2.0)
	var to := func(w: Vector3) -> Vector2: return (Vector2(w.x, w.z) - _ctr + Vector2(_half, _half)) * sc
	var dans := func(p: Vector2, m: float) -> bool: return R.grow(m).has_point(p)
	z.draw_rect(R, Color(0.05, 0.055, 0.065))
	z.draw_texture_rect_region(tex, R, Rect2(_ctr.x + Mars.MAP - _half, _ctr.y + Mars.MAP - _half, _half * 2.0, _half * 2.0), Color(0.62, 0.66, 0.72))
	if big:
		# quadrillage de 50 m
		for k in range(-4, 5):
			var g := (k * 50.0 + _half) * sc
			if g < 0 or g > R.size.x: continue
			z.draw_line(Vector2(g, 0), Vector2(g, R.size.y), Color(1, 1, 1, 0.07), 1.0)
			z.draw_line(Vector2(0, g), Vector2(R.size.x, g), Color(1, 1, 1, 0.07), 1.0)
		for zn: Array in Mars.ZONES:
			var zp: Vector2 = to.call(Vector3(zn[1].x, 0, zn[1].y))
			z.draw_arc(zp, float(zn[2]) * sc, 0, TAU, 64, Color(Ui.CLAIR, 0.22), 1.5, true)
	# limite du signal
	var l0: Vector2 = to.call(Vector3(-Mars.LIMITE, 0, -Mars.LIMITE))
	z.draw_rect(Rect2(l0, Vector2.ONE * Mars.LIMITE * 2.0 * sc).grow(-1.5), Color(Ui.ROUGE, 0.75), false, 2.0)
	# refuges chauds (chauffages, cratères) et alertes de météorite
	if cold:
		for rf in cold.refuges:
			if not (rf.decal as Decal).visible: continue          # chauffage éteint (pas de nuit)
			var p: Vector2 = to.call(rf.pos)
			if dans.call(p, rf.r * sc):
				z.draw_circle(p, rf.r * sc, Color(Ui.ORANGE, 0.2))
				z.draw_arc(p, rf.r * sc, 0, TAU, 32, Color(Ui.ORANGE, 0.8), 1.5, true)
		for w in cold.warnings:
			var p: Vector2 = to.call(w.pos)
			if dans.call(p, 20.0) and fmod(t, 0.5) < 0.32: z.draw_arc(p, Cold.BLAST_R * sc, 0, TAU, 32, Ui.ROUGE, 2.5, true)
	Ui.txt(z, Vector2(R.size.x / 2, 22), "N", 20, Color(Ui.CLAIR, 0.85), 0, true, true)
	# modules de départ (bleu tant que leur dôme tient)
	for m in modules:
		var md := m as SpawnModule
		var p: Vector2 = to.call(md.global_position)
		if not dans.call(p, 20): continue
		if md.dome.active():
			z.draw_circle(p, md.dome.R * sc, Color(Ui.GLACE, 0.25))
			z.draw_arc(p, md.dome.R * sc, 0, TAU, 32, Color(Ui.GLACE, 0.8), 1.5, true)
		_signe(z, "module", p, Duel.couleur(md.camp) if md.camp != 0 else Ui.CLAIR, 0.0)
	for n in get_tree().get_nodes_in_group("turrets"):
		var tu := n as Turret
		var p: Vector2 = to.call(tu.global_position)
		if dans.call(p, 8): _signe(z, "tourelle", p, Ui.ROUGE if tu.alive else Color(0.5, 0.5, 0.52), 0.0)
	for n in get_tree().get_nodes_in_group("drones"):
		var dr := n as Drone
		if dr.state == Drone.DEAD: continue
		var p: Vector2 = to.call(dr.global_position)
		if dans.call(p, 8): _signe(z, "drone", p, Color(0.8, 0.5, 1.0), 0.0)
	if duel:
		for f: Fighter in duel.stats:
			if f == player or f.team != Duel.NOUS or not f.alive: continue
			var p: Vector2 = to.call(f.global_position)
			if dans.call(p, 8): _signe(z, "ennemi", p, Ui.VERT, 0.0)
	# ennemis repérés parce qu ils tirent
	for f in seen:
		var p: Vector2 = to.call((f as Fighter).global_position)
		if dans.call(p, 8):
			var a := clampf(float(seen[f]) / SEEN, 0.0, 1.0)
			_signe(z, "ennemi", p, Color(Ui.ROUGE, a), 0.0)
			z.draw_arc(p, 5.0 + (1.0 - a) * 9.0, 0, TAU, 20, Color(Ui.ROUGE, a * 0.7), 1.5, true)
	if big:
		for zn: Array in Mars.ZONES:
			Ui.txt(z, to.call(Vector3(zn[1].x, 0, zn[1].y)) + Vector2(0, 30 - float(zn[2]) * sc), zn[0], 22, Color(Ui.CLAIR, 0.9), 0, true, true)
	# objectifs : celui en cours bat et reste au bord de la mini-carte
	var src: Node = endgame if endgame else (duel as Capture)
	if src:
		for mk: Array in src.markers():
			var p: Vector2 = to.call(mk[0])
			var cur: bool = mk[3]
			if not dans.call(p, -8):
				if not cur: continue
				p = p.clamp(Vector2(13, 13), R.size - Vector2(13, 13))
			var s := (8.0 + sin(t * 5.0) * 1.2) if cur else 6.0
			Ui.icone(z, "losange", p, s + 3.0, Color(Ui.ENCRE, 0.85))
			Ui.icone(z, "losange", p, s, mk[1] if cur else Color(mk[1], 0.75))
			if big:
				var w := Ui.larg(mk[2], 17)
				# nom à droite du repère ; à gauche s il manque de place ou pour le laboratoire, que la boîte recouvre
				var dr: bool = p.x + 24 + w < R.end.x and mk[2] != "Laboratoire"
				Ui.txt(z, p + (Vector2(18, 6) if dr else Vector2(-18 - w, 6)), mk[2], 17, mk[1], -1, false, true)
	# joueur
	var pp: Vector2 = to.call(player.global_position)
	_signe(z, "joueur", pp, Ui.CLAIR, PI - player.yaw)
