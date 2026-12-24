class_name Ui
# Style commun à toute l interface : couleurs, polices, plaques à coins coupés, barres, icônes et boutons.
# Tout est dessiné sur une base de 900 de haut (voir [display] dans project.godot) : la taille suit l écran.

const ENCRE := Color(0.035, 0.045, 0.06)      # fond des plaques
const CLAIR := Color(0.93, 0.935, 0.915)         # texte
const GRIS := Color(0.66, 0.69, 0.71)         # texte secondaire
const ORANGE := Color(1.0, 0.54, 0.13)        # action, objectif, sélection
const GLACE := Color(0.45, 0.79, 1.0)         # bouclier, clef
const VERT := Color(0.50, 0.88, 0.56)         # fait, accepté
const ROUGE := Color(1.0, 0.29, 0.22)         # danger
const MARGE := 36.0

static var _t: Font
static var _g: Font
static var manette := false                   # dernier appareil utilisé : choisit les boutons affichés

static func police(titre := false) -> Font:
	if _t == null:
		_t = load("res://assets/ui/texte.tres")
		_g = load("res://assets/ui/titre.tres")
	return _g if titre else _t

# appelé pour chaque entrée (Settings) : manette ou clavier ?
static func entree(e: InputEvent) -> void:
	if e is InputEventJoypadButton or (e is InputEventJoypadMotion and absf((e as InputEventJoypadMotion).axis_value) > 0.5): manette = true
	elif e is InputEventKey or e is InputEventMouseButton: manette = false

static func larg(s: String, t: int, titre := false) -> float:
	return police(titre).get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, t).x

# p : point sur la ligne de base ; al : -1 le texte part de p, 0 centré sur p, 1 finit à p ; ombre pour le texte posé sur le jeu
static func txt(c: CanvasItem, p: Vector2, s: String, t: int, col := CLAIR, al := -1, titre := false, ombre := false) -> float:
	var f := police(titre)
	var w := f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, t).x
	if al == 0: p.x -= w / 2
	elif al == 1: p.x -= w
	if ombre:
		c.draw_string_outline(f, p + Vector2(0, 1), s, HORIZONTAL_ALIGNMENT_LEFT, -1, t, 5, Color(0, 0, 0, 0.5 * col.a))
	c.draw_string(f, p, s, HORIZONTAL_ALIGNMENT_LEFT, -1, t, col)
	return w

# contour d une plaque : coins haut-gauche et bas-droit coupés
static func forme(r: Rect2, cut := 12.0) -> PackedVector2Array:
	var a := r.position
	var b := r.end
	return PackedVector2Array([Vector2(a.x + cut, a.y), Vector2(b.x, a.y), Vector2(b.x, b.y - cut), Vector2(b.x - cut, b.y), Vector2(a.x, b.y), Vector2(a.x, a.y + cut)])

static func plaque(c: CanvasItem, r: Rect2, col := Color(ENCRE, 0.66), cut := 12.0) -> void:
	c.draw_colored_polygon(forme(r, cut), col)

static func cadre(c: CanvasItem, r: Rect2, col: Color, ep := 2.0, cut := 12.0) -> void:
	var p := forme(r, cut)
	p.append(p[0])
	c.draw_polyline(p, col, ep, true)

# barre penchée en n segments ; k = remplissage, k2 = trace claire (ce qui vient d être perdu)
static func barre(c: CanvasItem, r: Rect2, k: float, col: Color, n := 1, k2 := 0.0) -> void:
	var pen := r.size.y * 0.5
	var ec := 3.0
	var w := (r.size.x - ec * (n - 1)) / n
	for i in n:
		var x := r.position.x + i * (w + ec)
		_seg(c, x, w, r, pen, Color(1, 1, 1, 0.13))
		for lay: Array in [[k2, Color(1, 1, 1, 0.75)], [k, col]]:
			var f := clampf(float(lay[0]) * n - i, 0.0, 1.0)
			if f > 0.01: _seg(c, x, w * f, r, pen, lay[1])

static func _seg(c: CanvasItem, x: float, w: float, r: Rect2, pen: float, col: Color) -> void:
	var y := r.position.y
	var b := r.end.y
	c.draw_colored_polygon(PackedVector2Array([Vector2(x + pen, y), Vector2(x + w + pen, y), Vector2(x + w, b), Vector2(x, b)]), col)

# ---------------- boutons : [manette, clavier]
const TOUCHES := {"use": ["carre", "R"], "jump": ["croix", "Espace"], "ok": ["croix", "Entrée"], "back": ["rond", "Échap"],
	"bouclier": ["rond", "Q"], "fire": ["R2", "Clic"], "aim": ["L2", "Clic droit"], "next": ["R1", "E"], "prev": ["L1", "E"],
	"map": ["Créer", "M"], "pause": ["Options", "Échap"], "sprint": ["L3", "Maj"], "crouch": ["R3", "Ctrl"], "move": ["Stick G", "WASD"],
	"look": ["Stick D", "Souris"], "lr": ["◀ ▶", "◀ ▶"], "ud": ["▲ ▼", "▲ ▼"], "qual": ["L1 R1", "G"], "diff": ["triangle", "F"], "but": ["carre", "R"], "ligne": ["rond", "L"],
	"v_dir": ["Stick G", "Souris"], "v_gaz": ["R2", "W"], "v_frein": ["L2", "S"], "v_vrille": ["L1", "A D"], "v_tir": ["R1", "Clic"], "v_mire": ["Stick D", ""],
	"v_missile": ["carre", "Clic droit"], "v_cible": ["triangle", "E"]}

# touches repérées par leur place (la même main sur tous les claviers) : on affiche ce qui est écrit dessus ici
const PLACES := {"use": [KEY_R], "next": [KEY_E], "prev": [KEY_E], "bouclier": [KEY_Q], "map": [KEY_M], "move": [KEY_W, KEY_A, KEY_S, KEY_D],
	"v_gaz": [KEY_W], "v_frein": [KEY_S], "v_vrille": [KEY_A, KEY_D], "v_cible": [KEY_E]}
static var _noms := {}

static func nom(action: String) -> String:
	if manette or not PLACES.has(action): return TOUCHES[action][0 if manette else 1]
	if not _noms.has(action):
		var n := ""
		for k: Key in PLACES[action]:
			var l := DisplayServer.keyboard_get_label_from_physical(k)
			n += OS.get_keycode_string(l if l != KEY_NONE else k)
		_noms[action] = n
	return _noms[action]

# dessine le bouton, p = milieu du bord gauche ; renvoie sa largeur
static func touche(c: CanvasItem, p: Vector2, action: String, h := 28.0, a := 1.0) -> float:
	var n: String = nom(action)
	var col := Color(CLAIR, a)
	if n in ["carre", "croix", "rond", "triangle"]:
		var m := p + Vector2(h / 2, 0)
		c.draw_circle(m, h / 2, Color(ENCRE, 0.9 * a))
		c.draw_arc(m, h / 2 - 1, 0, TAU, 32, Color(CLAIR, 0.55 * a), 1.5, true)
		var s := h * 0.2
		if n == "carre": c.draw_rect(Rect2(m - Vector2(s, s), Vector2(s, s) * 2), col, false, 2.0)
		elif n == "triangle": c.draw_polyline(PackedVector2Array([m + Vector2(0, -s * 1.25), m + Vector2(s * 1.2, s * 0.8), m + Vector2(-s * 1.2, s * 0.8), m + Vector2(0, -s * 1.25)]), col, 2.0, true)
		elif n == "rond": c.draw_arc(m, s * 1.15, 0, TAU, 24, col, 2.0, true)
		else:
			c.draw_line(m - Vector2(s, s), m + Vector2(s, s), col, 2.2, true)
			c.draw_line(m + Vector2(-s, s), m + Vector2(s, -s), col, 2.2, true)
		return h
	var fs := int(h * 0.56)
	var fleches := n.contains("▲") or n.contains("◀") or n == "▼"
	var w := maxf(h, (h * 1.55 if n.length() > 1 else h) if fleches else larg(n, fs, true) + h * 0.6)
	var r := Rect2(p.x, p.y - h / 2, w, h)
	plaque(c, r, Color(ENCRE, 0.9 * a), 5.0)
	cadre(c, r, Color(CLAIR, 0.55 * a), 1.5, 5.0)
	if fleches:          # flèches dessinées : elles n existent pas dans toutes les polices
		var m := r.get_center()
		if n.contains("◀"):
			fleche(c, m - Vector2(h * 0.36, 0), Vector2.LEFT, h * 0.2, col)
			fleche(c, m + Vector2(h * 0.36, 0), Vector2.RIGHT, h * 0.2, col)
		elif n.length() > 1:
			fleche(c, m - Vector2(h * 0.36, 0), Vector2.UP, h * 0.2, col)
			fleche(c, m + Vector2(h * 0.36, 0), Vector2.DOWN, h * 0.2, col)
		else: fleche(c, m, Vector2.DOWN, h * 0.22, col)
	else: txt(c, Vector2(r.get_center().x, p.y + fs * 0.36), n, fs, col, 0, true)
	return w

# suite « bouton + mot » sur une ligne ; renvoie la largeur totale (dessin facultatif pour pouvoir centrer)
static func aides(c: CanvasItem, p: Vector2, l: Array, t := 17, a := 1.0, al := -1) -> void:
	l = l.filter(func(e: Array) -> bool: return nom(e[0]) != "")      # commande sans touche sur cet appareil
	var h := t * 1.5
	if al != -1:
		var tot := 0.0
		for e: Array in l: tot += larg_touche(e[0], h) + 8 + larg(e[1], t) + 26
		p.x -= (tot - 26) * (0.5 if al == 0 else 1.0)
	for e: Array in l:
		p.x += touche(c, p, e[0], h, a) + 8
		p.x += txt(c, p + Vector2(0, t * 0.36), e[1], t, Color(CLAIR, 0.85 * a), -1, false, true) + 26

static func larg_touche(action: String, h: float) -> float:
	var n: String = nom(action)
	if n in ["carre", "croix", "rond", "triangle"]: return h
	if n.contains("▲") or n.contains("◀") or n == "▼": return h * 1.55 if n.length() > 1 else h
	return maxf(h, larg(n, int(h * 0.56), true) + h * 0.6)

static func fleche(c: CanvasItem, p: Vector2, d: Vector2, s: float, col: Color) -> void:
	var n := Vector2(-d.y, d.x)
	c.draw_colored_polygon(PackedVector2Array([p + d * s, p - d * s * 0.7 + n * s, p - d * s * 0.7 - n * s]), col)

# ---------------- icônes
static func icone(c: CanvasItem, n: String, p: Vector2, s: float, col: Color) -> void:
	match n:
		"bouclier":
			c.draw_colored_polygon(PackedVector2Array([p + Vector2(0, -s), p + Vector2(s * 0.85, -s * 0.6), p + Vector2(s * 0.7, s * 0.35), p + Vector2(0, s), p + Vector2(-s * 0.7, s * 0.35), p + Vector2(-s * 0.85, -s * 0.6)]), col)
		"mur":
			c.draw_polyline(PackedVector2Array([p + Vector2(-s, s * 0.8), p + Vector2(-s, -s * 0.6), p + Vector2(0, -s), p + Vector2(s, -s * 0.6), p + Vector2(s, s * 0.8), p + Vector2(0, s * 0.45), p + Vector2(-s, s * 0.8)]), col, s * 0.24, true)
		"rampe":
			c.draw_colored_polygon(PackedVector2Array([p + Vector2(-s, s * 0.8), p + Vector2(s, -s * 0.8), p + Vector2(s, -s * 0.35), p + Vector2(-s * 0.45, s * 0.8)]), col)
		"etage":
			c.draw_colored_polygon(PackedVector2Array([p + Vector2(-s, s * 0.45), p + Vector2(-s * 0.4, -s * 0.35), p + Vector2(s, -s * 0.35), p + Vector2(s * 0.4, s * 0.45)]), col)
		"vie":
			c.draw_rect(Rect2(p - Vector2(s, s * 0.33), Vector2(s * 2, s * 0.66)), col)
			c.draw_rect(Rect2(p - Vector2(s * 0.33, s), Vector2(s * 0.66, s * 2)), col)
		"jet":
			for i in 2:
				var y := s * (-0.45 + i * 0.8)
				c.draw_polyline(PackedVector2Array([p + Vector2(-s * 0.8, y + s * 0.4), p + Vector2(0, y - s * 0.4), p + Vector2(s * 0.8, y + s * 0.4)]), col, s * 0.36, true)
		"fait":
			c.draw_polyline(PackedVector2Array([p + Vector2(-s * 0.7, 0), p + Vector2(-s * 0.15, s * 0.55), p + Vector2(s * 0.8, -s * 0.6)]), col, s * 0.32, true)
		"losange":
			c.draw_colored_polygon(PackedVector2Array([p + Vector2(0, -s), p + Vector2(s, 0), p + Vector2(0, s), p + Vector2(-s, 0)]), col)

static var _armes := {}
static func arme(k: String) -> Texture2D:     # images fabriquées par outils/icones_armes.gd
	if not _armes.has(k):
		var f := "res://assets/ui/armes/%s.png" % k
		_armes[k] = load(f) if ResourceLoader.exists(f) else null
	return _armes[k]

static func dessine_arme(c: CanvasItem, k: String, r: Rect2, col := Color.WHITE) -> void:
	var tx := arme(k)
	if tx == null: return
	var ts := tx.get_size()
	var e := minf(r.size.x / ts.x, r.size.y / ts.y)
	c.draw_texture_rect(tx, Rect2(r.get_center() - ts * e / 2, ts * e), false, col)

# voile dégradé de gauche (a0) à droite (a1)
static func voile(c: CanvasItem, r: Rect2, a0: float, a1: float) -> void:
	c.draw_polygon(PackedVector2Array([r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)]),
		PackedColorArray([Color(ENCRE, a0), Color(ENCRE, a1), Color(ENCRE, a1), Color(ENCRE, a0)]))
