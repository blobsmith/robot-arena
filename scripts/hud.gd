extends Control
# Interface de jeu. Style commun dans ui_kit.gd (Ui).
#   bas gauche : bouclier, vie, réacteurs · bas droite : armes · haut droite : mini-carte (map_ui.gd) puis mission
#   centre : viseur, rechargement, touches, dégâts · haut gauche : éliminations · haut centre : zones et annonces

const MINI_BAS := 262.0     # bas de la mini-carte

var player: Player
var cold: Cold
var carte: MapUI = null
var endgame: Endgame = null
var duel: Duel = null
var feed_col := Ui.GRIS     # couleur du camp pour la prochaine ligne du fil
var center_msg := ""        # message au centre (élimination, ouverture du sas)
var event_msg := ""
var event_t := 0.0
var zone_msg := ""
var zone_t := 0.0
var hm_t := 0.0
var hm_head := false
var hm_kill := false
var nums: Array = []        # dégâts affichés : {cible, pos, val, tete, bouclier, mort, t, saut}
var feed: Array = []        # [texte, durée, âge]
var t := 0.0

var _vie := 1.0             # trace claire des barres : rejoint lentement la vraie valeur
var _bou := 1.0
var _foc := [0.0, 0.0]      # 0 = petite carte d arme, 1 = grande
var _etape := -1
var _etape_t := 0.0
var _saut_mun := 0.0
var _mun := -1

var frost_fx: ColorRect
var hurt_fx: ColorRect

func _vignette(c: Color, crystals: float) -> ColorRect:
	var r := ColorRect.new()
	r.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	r.show_behind_parent = true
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

# ---------------- ce que le jeu envoie

func hit(target: Node3D, dmg: int, head: bool) -> void:
	var mort: bool = target.get("alive") == false
	hm_t = 0.3 if mort else 0.16
	hm_head = head
	hm_kill = mort
	Sfx.ui("hitmarker", -5.0 if head else -8.0, 0.75 if head else 1.0)
	var bl: bool = target.get("sh") != null and int(target.get("sh")) > 0
	var p := target.global_position + Vector3(0, float(target.get("h") if target.get("h") != null else 1.0) + 0.35, 0)
	# une rafale sur la même cible s additionne dans un seul chiffre
	for n: Dictionary in nums:
		if n.id == target.get_instance_id() and n.t < 0.7 and not n.mort:
			n.val += dmg
			n.t = 0.0
			n.saut = 1.0
			n.pos = p
			n.tete = head
			n.bouclier = bl
			n.mort = mort
			return
	nums.append({"id": target.get_instance_id(), "pos": p, "val": dmg, "tete": head, "bouclier": bl, "mort": mort, "t": 0.0, "saut": 1.0})

# en ligne : l hôte confirme que ma cible est détruite
func confirme(v: Fighter) -> void:
	hm_t = 0.3
	hm_kill = true
	for n: Dictionary in nums:
		if n.id == v.get_instance_id():
			n.mort = true
			n.t = 0.0

func show_event(s: String) -> void:
	event_msg = s
	event_t = 4.5

func show_zone(n: String) -> void:
	zone_msg = n
	zone_t = 3.5

func add_feed(txt: String) -> void:
	feed.push_front([txt, 6.0, 0.0, feed_col])
	feed_col = Ui.GRIS
	if feed.size() > 5: feed.pop_back()

func _process(dt: float) -> void:
	t += dt
	hm_t -= dt
	zone_t -= dt
	event_t -= dt
	_etape_t -= dt
	_saut_mun = maxf(0.0, _saut_mun - dt * 8.0)
	if player:
		(frost_fx.material as ShaderMaterial).set_shader_parameter("amount", player.frost)
		(hurt_fx.material as ShaderMaterial).set_shader_parameter("amount", clampf(player.hurt_t * 0.9, 0.0, 0.45))
		var v := player.hp / 100.0
		var b := float(player.sh) / Player.MAX_SH
		_vie = v if v > _vie else move_toward(_vie, v, dt * 0.45)
		_bou = b if b > _bou else move_toward(_bou, b, dt * 0.6)
		for i in 2: _foc[i] = move_toward(_foc[i], 1.0 if player.slot == i + 1 else 0.0, dt * 7.0)
		var it = player.cur_item()
		if it != null and it.has("mag"):
			if it.mag < _mun: _saut_mun = 1.0
			_mun = it.mag
	for i in range(nums.size() - 1, -1, -1):
		var n: Dictionary = nums[i]
		n.t += dt
		n.saut = maxf(0.0, n.saut - dt * 7.0)
		if n.t > (1.3 if n.mort else 0.95): nums.remove_at(i)
	for f: Array in feed:
		f[1] -= dt
		f[2] += dt
	feed = feed.filter(func(f: Array) -> bool: return f[1] > 0)
	queue_redraw()

# ---------------- dessin

func _draw() -> void:
	if player == null: return
	var S := size
	if carte and carte.big: return      # la grande carte prend tout l écran
	_reperes(S)
	_degats()
	_viseur(S / 2, S)
	_constantes(S)
	_armes(S)
	_mission(S)
	if endgame is MissionBase: _base(S, endgame)
	if duel:
		_allies(S)
		if duel is Capture: _drapeaux(S, duel)
		else: _score(S)
	_fil()
	_annonces(S)
	_action(S)

# --- bouclier, vie, réacteurs
func _constantes(S: Vector2) -> void:
	var r := Rect2(Ui.MARGE, S.y - Ui.MARGE - 96, 372, 96)
	Ui.plaque(self, r)
	var bas := player.hp <= 30
	var cv := Ui.CLAIR
	if bas: cv = Ui.ROUGE.lerp(Color(1, 0.65, 0.6), 0.5 + 0.5 * sin(t * 9.0))
	Ui.txt(self, r.position + Vector2(50, 64), str(player.hp), 50, cv, 0, true)
	var x := r.position.x + 124
	var w := r.end.x - x - 22
	var y := r.position.y
	var bouc := Ui.GLACE if player.sh > 0 else Color(Ui.GLACE, 0.4)
	Ui.icone(self, "bouclier", Vector2(x - 17, y + 24), 8, bouc)
	Ui.barre(self, Rect2(x, y + 18, w - 36, 11), float(player.sh) / Player.MAX_SH, Ui.GLACE, 5, _bou)
	Ui.txt(self, Vector2(r.end.x - 18, y + 31), str(player.sh), 22, bouc, 1, true)
	Ui.icone(self, "vie", Vector2(x - 17, y + 50), 7.5, cv)
	Ui.barre(self, Rect2(x, y + 40, w, 20), player.hp / 100.0, cv, 4, _vie)
	# boucliers à projeter : trois charges
	var re := Rect2(r.end.x + 10, r.position.y, 172, 40)
	var ce := Ui.GLACE if player.charges >= 1.0 else Color(Ui.CLAIR, 0.45)
	if player.ecran_non > 0.0 and fmod(player.ecran_non, 0.2) > 0.1: ce = Ui.ROUGE
	Ui.plaque(self, re)
	Ui.icone(self, "bouclier", re.position + Vector2(24, 20), 10, ce)
	Ui.barre(self, Rect2(re.position + Vector2(44, 15), Vector2(78, 10)), player.charges / Ecran.CHARGES, ce, Ecran.CHARGES)
	Ui.touche(self, re.position + Vector2(132, 20), "bouclier", 24.0, 1.0 if player.charges >= 1.0 else 0.45)
	if player.riding and is_instance_valid(player.riding):      # état du rover, à côté
		var k := clampf(float(player.riding.hp) / Buggy.HP, 0.0, 1.0)
		var cr := Ui.CLAIR if k > 0.4 else Ui.ORANGE.lerp(Ui.ROUGE, 0.5 + 0.5 * sin(t * 9.0))
		var rr := Rect2(r.end.x + 10, r.end.y - 52, 172, 52)
		Ui.plaque(self, rr)
		Ui.txt(self, rr.position + Vector2(16, 24), "Rover", 18, cr)
		Ui.barre(self, Rect2(rr.position + Vector2(16, 32), Vector2(rr.size.x - 32, 9)), k, cr, 5)
	var cj := Color(Ui.CLAIR, 0.8)
	if player.jet_fuel < Player.FUEL_BOOST: cj = Ui.ORANGE
	if player.fuel_deny > 0.0 and fmod(player.fuel_deny, 0.2) < 0.1: cj = Ui.ROUGE
	Ui.icone(self, "jet", Vector2(x - 17, y + 76), 7, cj)
	Ui.barre(self, Rect2(x, y + 73, w, 6), player.jet_fuel, cj)
	var bx := x + w * Player.FUEL_BOOST          # carburant minimum pour un double saut
	draw_line(Vector2(bx + 2, y + 70), Vector2(bx + 2, y + 82), Color(Ui.CLAIR, 0.55), 1.5)
	# au-dessus : état du bouclier, puis température
	var yy := y - 16
	var s := ""
	var c := Ui.GLACE
	if player.charging_t > 0.0: s = "Recharge du bouclier"
	elif player.sh <= 0 and player.alive:
		s = "Bouclier vide, trouve une borne dans un bâtiment"
		c = Ui.ORANGE if fmod(t, 1.0) < 0.6 else Ui.CLAIR
	elif player.sh < Player.MAX_SH and player.calm_t >= Settings.diff(Settings.REGEN_DELAY): s = "Le bouclier se régénère"
	if s != "":
		var ps := Rect2(r.position.x, y - 42, Ui.larg(s, 18) + 34, 32)
		Ui.plaque(self, ps, Color(Ui.ENCRE, 0.66), 8.0)
		draw_rect(Rect2(ps.position + Vector2(0, 8), Vector2(4, 24)), c)
		Ui.txt(self, ps.position + Vector2(17, 22), s, 18, c)
		yy -= 44
	if cold and Settings.has_night():
		var tc := str(roundi(-20.0 - cold.night * 60.0)) + " °C"
		c = Ui.CLAIR
		if not cold.cold_on: s = "Jour" if cold.night < 0.2 else "Le soleil se couche"
		elif player.warm:
			s = "Refuge chaud"
			c = Ui.ORANGE
		else:
			s = "Gelé, -%d vie par seconde" % roundi(cold.cold_dps()) if player.frost >= 1.0 else "Givre %d %%" % roundi(player.frost * 100)
			c = Ui.ROUGE if player.frost >= 1.0 else Color(0.78, 0.92, 1.0)
		if cold.cold_on and not player.warm:
			Ui.barre(self, Rect2(r.position.x + 4, yy - 2, 220, 6), player.frost, c)
			yy -= 14
		var wt := Ui.txt(self, Vector2(r.position.x + 4, yy), tc, 26, c, -1, true, true)
		Ui.txt(self, Vector2(r.position.x + 16 + wt, yy), s, 18, c, -1, false, true)

# --- les deux armes : celle en main est grande, l autre petite ; elles échangent leur taille en glissant
func _armes(S: Vector2) -> void:
	var bas := S.y - Ui.MARGE
	var x := S.x - Ui.MARGE
	for i in [1, 0]:
		var f := smoothstep(0.0, 1.0, float(_foc[i]))
		var w := lerpf(150.0, 316.0, f)
		var h := lerpf(62.0, 96.0, f)
		var r := Rect2(x - w, bas - h, w, h)
		x -= w + 10
		var it = player.inv[i + 1]
		Ui.plaque(self, r, Color(Ui.ENCRE, lerpf(0.45, 0.7, f)))
		if it == null:
			Ui.txt(self, r.get_center() + Vector2(0, 6), "Libre", 17, Color(Ui.GRIS, 0.7), 0)
			continue
		var rar: Dictionary = Weapons.RAR[it.r]
		draw_rect(Rect2(r.position.x + 12, r.position.y, w - 12, 3), Color(rar.c, lerpf(0.55, 1.0, f)))
		var st := Weapons.stat(it)
		var vide: bool = it.mag <= 0
		var peu: bool = it.mag <= ceili(st.mag * 0.25)
		var cm := Ui.ROUGE if vide else (Ui.ORANGE if peu else Ui.CLAIR)
		if f > 0.5:
			var a := (f - 0.5) * 2.0
			Ui.dessine_arme(self, it.t, Rect2(r.position + Vector2(18, 35), Vector2(162, 42)), Color(1, 1, 1, a))
			Ui.txt(self, r.position + Vector2(18, 25), Weapons.TYPES[it.t].n, 19, Color(Ui.CLAIR, a), -1, true)
			Ui.txt(self, r.position + Vector2(26 + Ui.larg(Weapons.TYPES[it.t].n, 19, true), 25), rar.n, 14, Color(rar.c, a))
			var res := player.reserve(st.ammo)
			var rs := "∞" if is_inf(res) else str(int(res))
			Ui.txt(self, Vector2(r.end.x - 18, r.position.y + 70), rs, 22, Color(Ui.GRIS, a), 1, true)
			Ui.txt(self, Vector2(r.end.x - 50, r.position.y + 70), str(it.mag), 50 + roundi(_saut_mun * 4.0), Color(cm, a), 1, true)
			if st.mag > 1: Ui.barre(self, Rect2(r.position.x + 18, r.end.y - 13, w - 52, 4), float(it.mag) / st.mag, Color(cm, a), st.mag if st.mag <= 16 else 1)
		else:
			var a := 1.0 - f * 2.0
			Ui.dessine_arme(self, it.t, Rect2(r.position + Vector2(14, 14), Vector2(82, 36)), Color(1, 1, 1, 0.75 * a))
			Ui.txt(self, Vector2(r.end.x - 14, r.position.y + 42), str(it.mag), 26, Color(cm, 0.85 * a), 1, true)
			Ui.touche(self, Vector2(r.position.x, r.position.y - 20), "next", 24.0, 0.8 * a)

# --- ○ tenu : les trois formes, choisies avec le regard (en haut la rampe, en face le mur, en bas l étage)
func _modelage(c: Vector2) -> void:
	for i in 3:
		var f: int = [Ecran.RAMPE, Ecran.MUR, Ecran.ETAGE][i]
		var oui: bool = player.forme == f
		var r := Rect2(c + Vector2(150, -69 + i * 48), Vector2(136 if oui else 122, 42))
		Ui.plaque(self, r, Color(Ui.ENCRE, 0.8 if oui else 0.5))
		if oui: draw_rect(Rect2(r.position + Vector2(0, 8), Vector2(4, 34)), Ui.GLACE)
		var col := Ui.GLACE if oui else Color(Ui.CLAIR, 0.55)
		Ui.icone(self, ["mur", "rampe", "etage"][f], r.position + Vector2(28, 21), 11, col)
		Ui.txt(self, r.position + Vector2(52, 28), Ecran.NOMS[f], 20 if oui else 18, col, -1, true)

# --- viseur, touche et rechargement
func _viseur(c: Vector2, S: Vector2) -> void:
	if not player.alive: return
	if player.modelage(): _modelage(c)
	var w := player.wpn()
	if w.has("dmg"):
		if player.scoped: _lunette(c, S)
		else:
			var sp: float = (w.sa if player.aiming else w.sh) + player.bloom * 0.01
			var g := 6.0 + sp * S.y * 0.9
			var it = player.cur_item()
			if w.has("pel"):           # pompe : un cercle, la gerbe tombe dedans
				for k in 4:
					var a := PI / 4 + k * PI / 2
					draw_arc(c, g + 4, a - 0.5, a + 0.5, 16, Color(0, 0, 0, 0.45), 5.0, true)
					draw_arc(c, g + 4, a - 0.5, a + 0.5, 16, Ui.CLAIR, 2.2, true)
			elif it != null and it.t == "minigun":     # minigun : trois branches larges
				for k in 3:
					var d := Vector2.UP.rotated(k * TAU / 3.0)
					var n := Vector2(-d.y, d.x) * 6.0
					var l := PackedVector2Array([c + d * (g + 5) - n, c + d * g, c + d * (g + 5) + n])
					draw_polyline(l, Color(0, 0, 0, 0.45), 5.0, true)
					draw_polyline(l, Ui.CLAIR, 2.2, true)
			else:
				for d: Vector2 in [Vector2.RIGHT, Vector2.LEFT, Vector2.DOWN, Vector2.UP]:
					draw_line(c + d * (g - 1), c + d * (g + 10), Color(0, 0, 0, 0.45), 5)
					draw_line(c + d * g, c + d * (g + 9), Ui.CLAIR, 2.2)
			draw_circle(c, 2.8, Color(0, 0, 0, 0.45))
			draw_circle(c, 1.7, Ui.CLAIR)
	if hm_t > 0.0:
		var k := clampf(hm_t / (0.3 if hm_kill else 0.16), 0.0, 1.0)
		var col := Ui.ROUGE if hm_kill else (Ui.ORANGE if hm_head else Color.WHITE)
		var a := 9.0 + (1.0 - k) * (10.0 if hm_kill else 5.0)
		for d: Vector2 in [Vector2(1, 1), Vector2(-1, 1), Vector2(1, -1), Vector2(-1, -1)]:
			var n := d.normalized()
			draw_line(c + n * a, c + n * (a + 12), Color(0, 0, 0, 0.5 * k), 6, true)
			draw_line(c + n * a, c + n * (a + 12), Color(col, k), 3.4 if hm_kill else 2.6, true)
	if player.reload_t > 0 and player.inv[player.reload_slot] != null:
		var st := Weapons.stat(player.inv[player.reload_slot])
		var k := clampf(1.0 - player.reload_t / float(st.get("rel", 1.0)), 0.0, 1.0)
		draw_arc(c, 46, 0, TAU, 64, Color(0, 0, 0, 0.4), 7.0, true)
		draw_arc(c, 46, -PI / 2, -PI / 2 + TAU * k, 64, Ui.ORANGE, 4.0, true)
		Ui.txt(self, c + Vector2(0, 78), "Recharge", 18, Ui.CLAIR, 0, true, true)

func _lunette(c: Vector2, S: Vector2) -> void:
	var R := S.y * 0.43
	var ep := S.length()
	draw_arc(c, R + ep / 2, 0, TAU, 96, Color(0, 0, 0, 0.93), ep)
	draw_arc(c, R, 0, TAU, 96, Color(0, 0, 0, 1), 5.0, true)
	draw_arc(c, R - 8, 0, TAU, 96, Color(Ui.CLAIR, 0.16), 1.5, true)
	var n := Color(0.02, 0.02, 0.03, 0.9)
	for d: Vector2 in [Vector2.RIGHT, Vector2.LEFT, Vector2.DOWN, Vector2.UP]:
		draw_line(c + d * 12, c + d * R, n, 1.6)
		draw_line(c + d * R * 0.55, c + d * R, n, 6.0)
		for k in range(1, 6):
			var p := c + d * R * 0.09 * k
			var e := Vector2(-d.y, d.x) * (7.0 if k % 2 == 0 else 4.5)
			draw_line(p - e, p + e, n, 1.6)
	draw_circle(c, 2.4, Ui.ROUGE)

# point du monde visible à l écran ? Tout près de la caméra, la projection part à des millions de pixels :
# rien ne doit être dessiné là-bas (formes invalides envoyées à la carte graphique)
func _a_l_ecran(cam: Camera3D, p: Vector3) -> bool:
	if not p.is_finite() or (p - cam.global_position).dot(-cam.global_basis.z) < 0.3: return false
	return Rect2(Vector2.ZERO, size).grow(120.0).has_point(cam.unproject_position(p))

# --- dégâts au-dessus des cibles
func _degats() -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null: return
	for n: Dictionary in nums:
		if not _a_l_ecran(cam, n.pos): continue
		var fin := 1.3 if n.mort else 0.95
		var a := clampf((fin - n.t) * 4.0, 0.0, 1.0)
		var p := cam.unproject_position(n.pos) + Vector2(0, -22.0 * minf(1.0, n.t * 1.6))
		var col := Ui.ROUGE if n.mort else (Ui.ORANGE if n.tete else (Ui.GLACE if n.bouclier else Color.WHITE))
		var f := Ui.police(true)
		var s := str(n.val)
		var fs := 34 if n.tete or n.mort else 28
		var k: float = 1.0 + n.saut * 0.35
		var w := f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		draw_set_transform(p, 0.0, Vector2(k, k))
		draw_string_outline(f, Vector2(-w / 2, 0), s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 7, Color(Ui.ENCRE, 0.85 * a))
		draw_string(f, Vector2(-w / 2, 0), s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(col, a))
		if n.tete and not n.mort: Ui.fleche(self, Vector2(-w / 2 - 14, -11), Vector2.DOWN, 7, Color(col, a))
		draw_set_transform(Vector2.ZERO)
		if n.mort: Ui.txt(self, p + Vector2(0, 22), "Détruit", 18, Color(Ui.CLAIR, a), 0, true, true)

# --- élimination : score des deux camps, en haut au centre
var _pts := [0, 0]
var _saut_pts := [0.0, 0.0]
func _score(S: Vector2) -> void:
	var cx := S.x / 2
	var y := 22.0
	var w := 236.0
	for i in 2:
		var c := Duel.NOUS if i == 0 else Duel.EUX
		var p: int = duel.score[c]
		if p != _pts[i]:
			_pts[i] = p
			_saut_pts[i] = 1.0
		_saut_pts[i] = maxf(0.0, _saut_pts[i] - get_process_delta_time() * 3.0)
		var sg := -1.0 if i == 0 else 1.0
		var r := Rect2(cx - 38 - w if i == 0 else cx + 38, y, w, 60)
		var col := Duel.couleur(c)
		Ui.plaque(self, r, Color(Ui.ENCRE, 0.7).lerp(Color(col, 0.6), _saut_pts[i] * 0.7))
		var ext := r.position.x + 16 if i == 0 else r.end.x - 16
		Ui.txt(self, Vector2(ext, y + 29), "Ton camp" if i == 0 else "Adversaires", 18, Color(Ui.CLAIR, 0.85), -1 if i == 0 else 1)
		Ui.txt(self, Vector2(cx + sg * 54, y + 43), str(p), 46, col, 1 if i == 0 else -1, true)
		# jauge : part du bord et avance vers le centre
		var lw := w - 92
		var k := clampf(float(p) / Settings.but, 0.0, 1.0)
		var bx := ext if i == 0 else ext - lw
		draw_rect(Rect2(bx, y + 42, lw, 5), Color(1, 1, 1, 0.14))
		draw_rect(Rect2(bx if i == 0 else bx + lw * (1.0 - k), y + 42, lw * k, 5), col)
	Ui.plaque(self, Rect2(cx - 32, y, 64, 60), Color(Ui.ENCRE, 0.82))
	Ui.txt(self, Vector2(cx, y + 23), "But", 15, Ui.GRIS, 0)
	Ui.txt(self, Vector2(cx, y + 49), str(Settings.but), 28, Ui.CLAIR, 0, true)
	if Net.client() and Net.ping > 0:      # aller-retour jusqu à l hôte
		Ui.txt(self, Vector2(cx, y + 80), "%d ms" % Net.ping, 16, Ui.VERT if Net.ping < 90 else (Ui.ORANGE if Net.ping < 180 else Ui.ROUGE), 0, true, true)

# --- élimination : une flèche verte au-dessus des alliés, même derrière un mur
func _allies(S: Vector2) -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null: return
	for f: Fighter in duel.stats:
		if f == player or f.team != Duel.NOUS or not f.alive: continue
		var p := f.global_position + Vector3.UP * (f.h + 0.55)
		if not _a_l_ecran(cam, p): continue
		var sp := cam.unproject_position(p)
		var a := clampf((sp.distance_to(S / 2) - 20.0) / 80.0, 0.25, 0.95)
		Ui.fleche(self, sp, Vector2.DOWN, 9.0, Color(Ui.ENCRE, 0.7 * a))
		Ui.fleche(self, sp, Vector2.DOWN, 6.5, Color(Ui.VERT, a))
		var d := f.global_position.distance_to(player.global_position)
		if d > 15.0: Ui.txt(self, sp - Vector2(0, 13), "%d m" % roundi(d), 15, Color(Ui.CLAIR, 0.8 * a), 0, true, true)

# --- drapeau : état des deux drapeaux, puis décompte du décollage ; objectif en cours sous la mini-carte
func _drapeaux(S: Vector2, cp: Capture) -> void:
	var cx := S.x / 2
	var y := 22.0
	if cp.tenant == 0:
		var w := 250.0
		for i in 2:
			var c := Duel.NOUS if i == 0 else Duel.EUX
			var col := Duel.couleur(c)
			var r := Rect2(cx - 6 - w if i == 0 else cx + 6, y, w, 60)
			var parti: bool = cp.drapeaux[c].etat != Drapeau.BASE
			Ui.plaque(self, r, Color(Ui.ENCRE, 0.7).lerp(Color(col, 0.55), (0.35 + 0.25 * sin(t * 6.0)) if parti else 0.0))
			var m := Vector2(r.position.x + 26, r.position.y + 14)      # petit fanion
			draw_line(m, m + Vector2(0, 33), Ui.CLAIR, 2.5)
			draw_colored_polygon(PackedVector2Array([m + Vector2(2, 0), m + Vector2(27, 8), m + Vector2(2, 17)]), col)
			Ui.txt(self, r.position + Vector2(66, 26), "Ton drapeau" if i == 0 else "Drapeau adverse", 17, Color(Ui.CLAIR, 0.85))
			Ui.txt(self, r.position + Vector2(66, 49), cp.statut(c), 22, Ui.CLAIR if parti else col, -1, true)
	else:
		var col := Duel.couleur(cp.tenant)
		var w := 440.0
		var r := Rect2(cx - w / 2, y, w, 74)
		Ui.plaque(self, r, Color(Ui.ENCRE, 0.74))
		draw_rect(Rect2(r.position + Vector2(0, 12), Vector2(5, 62)), col)
		var s := ceili(maxf(0.0, cp.compte))
		Ui.txt(self, Vector2(r.position.x + 24, y + 54), "%d:%02d" % [s / 60, s % 60], 50, col, -1, true)
		Ui.txt(self, Vector2(r.position.x + 140, y + 26), "Décollage", 16, Ui.GRIS)
		Ui.txt(self, Vector2(r.position.x + 140, y + 49), cp.statut_zone(), 19, Ui.CLAIR)
		var b := Rect2(r.position.x + 140, y + 58, w - 160, 5)
		draw_rect(b, Color(1, 1, 1, 0.14))
		draw_rect(Rect2(b.position, Vector2(b.size.x * clampf(1.0 - cp.compte / Capture.DUREE, 0.0, 1.0), 5)), col)
		if cp.prise > 0.0: draw_rect(Rect2(b.position, Vector2(b.size.x * cp.prise, 5)), Duel.couleur(Capture.autre(cp.tenant)))
	# objectif
	var x := S.x - Ui.MARGE
	y = MINI_BAS + 14
	var lignes := _coupe(cp.objectif(), 24, 330.0)
	var lw := 102.0
	for l in lignes: lw = maxf(lw, Ui.larg(l, 24, true))
	Ui.plaque(self, Rect2(x - lw - 18, y - 14, lw + 22, 60 + (lignes.size() - 1) * 26), Color(Ui.ENCRE, 0.62))
	for i in 3: draw_rect(Rect2(x - 10 - (3 - i) * 34.0 + 4, y, 30, 5), Ui.VERT if i < cp.etape() else (Ui.ORANGE if i == cp.etape() else Color(1, 1, 1, 0.28)))
	for i in lignes.size(): Ui.txt(self, Vector2(x - 10, y + 34 + i * 26), lignes[i], 24, Ui.CLAIR, 1, true)

# --- mission : avancement et objectif en cours (la liste complète est sur la grande carte)
func _mission(S: Vector2) -> void:
	if endgame == null: return
	var obs: Array = endgame.objectives()
	var cur := 0
	var faits := 0
	while cur < obs.size() and obs[cur][1]: cur += 1
	for o: Array in obs: faits += int(o[1])
	if cur != _etape:
		if _etape >= 0 and cur > _etape: _etape_t = 2.5
		_etape = cur
	var x := S.x - Ui.MARGE
	var y := (MINI_BAS if carte else Ui.MARGE) + 14
	var s := String(obs[cur][0]) if cur < obs.size() else "Mission accomplie"
	var lignes := _coupe(s, 24, 330.0)
	var lw := obs.size() * 34.0
	for l in lignes: lw = maxf(lw, Ui.larg(l, 24, true))
	Ui.plaque(self, Rect2(x - lw - 18, y - 14, lw + 22, 60 + (lignes.size() - 1) * 26), Color(Ui.ENCRE, 0.62))
	var fl := clampf(_etape_t, 0.0, 1.0)
	for i in obs.size():
		var r := Rect2(x - 10 - (obs.size() - i) * 34.0 + 4, y, 30, 5)
		var col := Ui.VERT if obs[i][1] else (Ui.ORANGE if i == cur else Color(1, 1, 1, 0.28))
		draw_rect(r, col)
	for i in lignes.size():
		Ui.txt(self, Vector2(x - 10, y + 34 + i * 26), lignes[i], 24, Ui.CLAIR.lerp(Ui.VERT, fl), 1, true)

func _coupe(s: String, fs: int, w: float) -> PackedStringArray:
	var out := PackedStringArray()
	var l := ""
	for m in s.split(" "):
		var e := (l + " " + m).strip_edges()
		if l != "" and Ui.larg(e, fs, true) > w:
			out.append(l)
			l = m
		else: l = e
	out.append(l)
	return out

# --- repères de mission dans le décor ; au bord de l écran avec une flèche quand ils sont hors champ
func _reperes(S: Vector2) -> void:
	var src: Node = endgame if endgame else (duel as Capture)
	if src == null or not player.alive: return
	var cam := get_viewport().get_camera_3d()
	if cam == null: return
	var c := S / 2
	var ray := Vector2(S.x / 2 - 150, S.y / 2 - 150)     # ellipse qui évite les coins occupés
	for wp: Array in src.waypoints():
		var p: Vector3 = wp[0] + Vector3.UP * 1.2
		var col: Color = wp[1]
		var dist := str(roundi(player.global_position.distance_to(wp[0]))) + " m"
		var dos := cam.is_position_behind(p)
		var sp := cam.unproject_position(p)
		if not sp.is_finite(): continue
		sp = sp.clamp(Vector2.ONE * -1e5, Vector2.ONE * 1e5)
		var d := sp - c
		if dos: d = -d
		var e := Vector2(d.x / ray.x, d.y / ray.y).length()
		if dos or e > 1.0:
			if d.length() < 1.0: d = Vector2.DOWN
			e = maxf(0.001, Vector2(d.x / ray.x, d.y / ray.y).length())
			sp = c + d / e
			var n := d.normalized()
			draw_circle(sp, 19, Color(Ui.ENCRE, 0.75))
			draw_arc(sp, 19, 0, TAU, 40, col, 2.0, true)
			Ui.icone(self, "losange", sp, 7, col)
			Ui.fleche(self, sp + n * 29, n, 8, col)
			Ui.txt(self, sp + Vector2(0, 40 if n.y < 0.6 else -28), dist, 18, Ui.CLAIR, 0, true, true)
			continue
		# dans le champ : s efface quand on vise dessus
		var a := clampf((sp.distance_to(c) - 30.0) / 90.0, 0.3, 1.0)
		var q := sp + Vector2(0, -20)
		draw_line(sp, q + Vector2(0, 8), Color(col, 0.8 * a), 2.0)
		Ui.icone(self, "losange", q, 12, Color(Ui.ENCRE, 0.8 * a))
		Ui.icone(self, "losange", q, 8.5, Color(col, a))
		var nm := String(wp[2])
		var w1 := Ui.larg(nm, 17)
		var w2 := Ui.larg(dist, 20, true)
		var r := Rect2(q.x - (w1 + w2 + 34) / 2, q.y - 46, w1 + w2 + 34, 27)
		Ui.plaque(self, r, Color(Ui.ENCRE, 0.66 * a), 7.0)
		Ui.txt(self, Vector2(r.position.x + 12, r.position.y + 19), nm, 17, Color(Ui.CLAIR, a))
		Ui.txt(self, Vector2(r.end.x - 11, r.position.y + 20), dist, 20, Color(col, a), 1, true)

# --- éliminations (haut gauche) ; celles qui concernent le joueur ont une barre orange
func _fil() -> void:
	for i in feed.size():
		var f: Array = feed[i]
		var a := clampf(f[1], 0.0, 1.0)
		var gl := 1.0 - pow(1.0 - clampf(f[2] * 5.0, 0.0, 1.0), 3.0)
		var s: String = f[0]
		var moi := s.begins_with("Tu ") or s.ends_with(" toi")
		var r := Rect2(Ui.MARGE - (1.0 - gl) * 60.0, Ui.MARGE + i * 38, Ui.larg(s, 18) + 34, 32)
		Ui.plaque(self, r, Color(Ui.ENCRE, 0.62 * a * gl), 8.0)
		draw_rect(Rect2(r.position + Vector2(0, 8), Vector2(4, 24)), Color(Ui.ORANGE if moi else f[3], a * gl * (0.5 if f[3] == Ui.GRIS and not moi else 1.0)))
		Ui.txt(self, r.position + Vector2(17, 22), s, 18, Color(Ui.CLAIR, a * gl * (1.0 if moi else 0.8)))

# --- nom de la zone, annonces, message central
func _annonces(S: Vector2) -> void:
	var cx := S.x / 2
	if zone_t > 0.0 and event_t <= 0.0 and center_msg == "":
		var a := clampf(zone_t * 1.5, 0.0, 1.0) * clampf((3.5 - zone_t) * 3.0, 0.0, 1.0)
		var w := Ui.larg(zone_msg, 46, true)
		Ui.txt(self, Vector2(cx, 130), zone_msg, 46, Color(Ui.CLAIR, a), 0, true, true)
		var l := (w / 2 + 24) * smoothstep(0.0, 0.5, 3.5 - zone_t)
		draw_line(Vector2(cx - l, 148), Vector2(cx + l, 148), Color(Ui.ORANGE, a), 3.0)
	if event_t > 0.0:
		var a := clampf(event_t, 0.0, 1.0) * clampf((4.5 - event_t) * 3.0, 0.0, 1.0)
		var w := Ui.larg(event_msg, 26, true)
		var r := Rect2(cx - w / 2 - 30, 104, w + 60, 50)
		Ui.plaque(self, r, Color(Ui.ENCRE, 0.75 * a))
		draw_rect(Rect2(r.position + Vector2(0, 12), Vector2(5, 38)), Color(Ui.ORANGE, a))
		Ui.txt(self, Vector2(cx, 138), event_msg, 26, Color(Ui.CLAIR, a), 0, true)
	if center_msg != "":
		var p := center_msg.split(" — ")
		var mort := p.size() > 1
		Ui.txt(self, Vector2(cx, S.y * 0.34), p[0], 64 if mort else 40, Ui.ROUGE if mort else Ui.CLAIR, 0, true, true)
		if mort: Ui.txt(self, Vector2(cx, S.y * 0.34 + 36), p[1].substr(0, 1).to_upper() + p[1].substr(1), 22, Ui.CLAIR, 0, false, true)

# --- base ennemie : vie du boss, compte à rebours
var _vboss := 1.0
func _base(S: Vector2, m: MissionBase) -> void:
	var cx := S.x / 2
	var b := m.boss
	if m.etape == MissionBase.B_BOSS and b and is_instance_valid(b):
		var r := Rect2(cx - 330, 40, 660, 58)
		Ui.plaque(self, r)
		var u := b.hp / b.hp_max
		_vboss = maxf(u, lerpf(_vboss, u, 0.04))
		var ouvert := b.etat == Boss.SURCHAUFFE
		Ui.txt(self, r.position + Vector2(22, 24), b.fname, 24, Ui.CLAIR, -1, true)
		Ui.txt(self, Vector2(r.end.x - 22, r.position.y + 23), "Surchauffe : tire dans le cœur !" if ouvert else ("Vise les cheminées" if b.cd_refroid.max() > 0.0 else "Vise le cœur"), 17, Ui.ORANGE if ouvert else Color(Ui.CLAIR, 0.75), 1, ouvert)
		var q := Rect2(r.position + Vector2(22, 34), Vector2(616, 12))
		draw_rect(q, Color(1, 1, 1, 0.12))
		draw_rect(Rect2(q.position, Vector2(q.size.x * _vboss, q.size.y)), Color(1, 1, 1, 0.55))
		draw_rect(Rect2(q.position, Vector2(q.size.x * u, q.size.y)), Ui.ROUGE)
		for k: float in [0.33, 0.66]: draw_rect(Rect2(q.position.x + q.size.x * k - 1, q.position.y, 2, q.size.y), Ui.ENCRE)
	elif m.etape == MissionBase.B_FUITE:
		var s := ceili(m.reste)
		var vif := m.reste < 20.0
		var r := Rect2(cx - 110, 34, 220, 68)
		Ui.plaque(self, r)
		var c := Ui.ROUGE.lerp(Color(1, 0.7, 0.62), 0.5 + 0.5 * sin(t * 9.0)) if vif else Ui.CLAIR
		Ui.txt(self, Vector2(cx, r.position.y + 51), "%d:%02d" % [s / 60, s % 60], 52, c, 0, true)

# --- action possible : bouton + texte
func _action(S: Vector2) -> void:
	var s := player.use_prompt()
	if s == "": return
	s = s.substr(0, 1).to_upper() + s.substr(1)
	var wb := Ui.larg_touche("use", 34.0)
	var w := wb + 14 + Ui.larg(s, 24, true)
	var r := Rect2(S.x / 2 - w / 2 - 16, S.y - 208, w + 38, 52)
	Ui.plaque(self, r, Color(Ui.ENCRE, 0.75))
	Ui.touche(self, Vector2(r.position.x + 14, r.get_center().y), "use", 34.0)
	Ui.txt(self, Vector2(r.position.x + 14 + wb + 14, r.get_center().y + 9), s, 24, Ui.CLAIR, -1, true)
