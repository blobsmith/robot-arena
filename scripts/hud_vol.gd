class_name HudVol
extends Control
# Écran du chasseur : viseur, ennemis encadrés avec le point à viser devant eux, flèches vers ceux qu on ne voit pas,
# arc rouge du côté d où viennent les tirs, bouclier, coque, vitesse et réserve d accélération.

const AIDES := [["v_dir", "Diriger"], ["v_mire", "Orienter le tir"], ["v_gaz", "Accélérer"], ["v_frein", "Freiner, virer plus court"], ["v_vrille", "Vrille : les tirs ricochent"], ["v_tir", "Tirer"], ["v_missile", "Missile"], ["v_cible", "Changer de cible"]]

var vol: Vol
var t := 0.0
var _gros := ""
var _petit := ""
var _depuis := 99.0
var _alertes: Array = []          # [position du tireur, durée restante]
var _marque := 0.0
var _tue := false
var _fil: Array = []              # [texte, durée]
var _blanc := 1.0                 # trace claire du bouclier et de la coque perdus
var _blanc2 := 1.0

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE

func annonce(a: String, b: String) -> void:
	_gros = a
	_petit = b
	_depuis = 0.0

func alerte(p: Vector3) -> void:
	for a: Array in _alertes:
		if (a[0] as Vector3).distance_to(p) < 60.0:
			a[0] = p
			a[1] = 1.4
			return
	_alertes.append([p, 1.4])

func touche(mort: bool) -> void:
	_marque = 1.0
	_tue = mort

func detruit_un(n: String, moi: bool) -> void:
	_fil.append([n + ((" détruit" if moi else " s'est écrasé") + ("e" if n in ["Lame", "Griffe", "Tourelle"] else "")), 4.0])
	if moi: touche(true)

func _process(dt: float) -> void:
	t += dt
	_depuis += dt
	_marque = maxf(_marque - dt * 4.0, 0.0)
	for l: Array in [_alertes, _fil]:
		for i in range(l.size() - 1, -1, -1):
			l[i][1] -= dt
			if l[i][1] <= 0.0: l.remove_at(i)
	var j := vol.joueur
	_blanc = maxf(move_toward(_blanc, j.bouclier / j.bouclier_max, dt * 0.5), j.bouclier / j.bouclier_max)
	_blanc2 = maxf(move_toward(_blanc2, j.coque / j.coque_max, dt * 0.5), j.coque / j.coque_max)
	queue_redraw()

func _draw() -> void:
	var S := size
	var c := S / 2
	if vol.joueur.vivant:
		_reperes(S)
		_viseur()
		_sens(c)
		_etat(S)
	if vol.croiseur and vol.croiseur.etat < VolCroiseur.FINI: _croiseur(c)
	elif vol.vague >= 0:
		var n := vol.ennemis.size()
		var r := Rect2(c.x - 150, 26, 300, 44)
		Ui.plaque(self, r)
		Ui.txt(self, Vector2(r.position.x + 22, 56), "Vague %d / %d" % [vol.vague + 1, vol.VAGUES.size()], 22, Ui.CLAIR, -1, true)
		for i in n: Ui.icone(self, "losange", Vector2(r.end.x - 26 - i * 22, 48), 7.0, Ui.ROUGE)
	for i in _fil.size(): Ui.txt(self, Vector2(S.x - Ui.MARGE, 60 + i * 28), _fil[i][0], 20, Color(Ui.CLAIR, minf(1.0, _fil[i][1])), 1, false, true)
	if _depuis < 5.0:
		var a := smoothstep(0.0, 0.25, _depuis) * smoothstep(5.0, 4.3, _depuis)
		Ui.txt(self, Vector2(c.x, S.y * 0.17), _gros, 50, Color(Ui.CLAIR, a), 0, true, true)
		draw_rect(Rect2(c.x - 40, S.y * 0.17 + 16, 80, 4), Color(Ui.ORANGE, a))
		Ui.txt(self, Vector2(c.x, S.y * 0.17 + 52), _petit, 22, Color(Ui.CLAIR, 0.85 * a), 0, false, true)
	if vol.hors > 0.0:
		Ui.txt(self, Vector2(c.x, S.y * 0.40), "Signal perdu", 58, Ui.ROUGE, 0, true, true)
		Ui.txt(self, Vector2(c.x, S.y * 0.40 + 40), "Fais demi-tour : %d s" % ceili(6.0 - vol.hors), 26, Ui.CLAIR, 0, false, true)
	if vol.vague < 0 and vol.joueur.vivant: Ui.aides(self, Vector2(c.x, S.y - 150), AIDES, 17, 1.0, 0)

# un point du monde à l écran ; x, y et z = 1 s il est devant
func _pt(p: Vector3) -> Vector3:
	var cam := vol.cam
	var dv := cam.is_position_behind(p)
	var q := cam.unproject_position(p) if not dv else Vector2.ZERO
	return Vector3(q.x, q.y, 0.0 if dv else 1.0)

func _reperes(S: Vector2) -> void:
	if vol.vague < 0:
		_marqueur(S, vol.repere, Ui.ORANGE, "%d m" % int(vol.joueur.global_position.distance_to(vol.repere)), false)
	for e in vol.ennemis:
		if not e.vivant: continue
		var d := vol.joueur.global_position.distance_to(e.global_position)
		var suivi := vol.joueur.verrou == e
		var piece := e as CroiseurCible
		if piece and not suivi:      # les pièces du croiseur : discrètes, pour ne pas couvrir l écran
			var pq := _pt(e.global_position)
			if pq.z == 0.0 or not piece.principale() and (d > 700.0 or not e.expose()): continue
			if piece.principale() and not e.expose():
				Ui.icone(self, "losange", Vector2(pq.x, pq.y), 6.0, Color(Ui.ROUGE, 0.45))
				continue
		var taille := clampf(4200.0 / maxf(d, 1.0), 13.0, 60.0)
		var vu := _marqueur(S, e.global_position, Ui.ORANGE if suivi else Color(Ui.ROUGE, 0.75), "%s  %d m" % [e.nom, int(d)] if piece == null or suivi else "", true, taille if piece == null or suivi else taille * 0.6, e.coque / e.coque_max)
		if vu and suivi: _accroche(e, taille)
		if vu and d < VolJoueur.PORTEE and (suivi or vol.joueur.cible == e):      # où viser pour toucher
			var q := _pt(vol.joueur.point_futur(e))
			if q.z > 0.0:
				var f := Vector2(q.x, q.y)
				var pris := vol.joueur.cible == e
				var g := _pt(e.global_position)
				draw_line(Vector2(g.x, g.y), f, Color(Ui.ROUGE, 0.35), 1.5, true)
				draw_arc(f, 9.0, 0, TAU, 24, Ui.ORANGE if pris else Color(Ui.CLAIR, 0.8), 3.0 if pris else 2.0, true)
				if pris: draw_circle(f, 3.0, Ui.ORANGE)

# le missile s accroche : l anneau se ferme, puis bat quand on peut tirer
func _accroche(e: Vaisseau, taille: float) -> void:
	var j := vol.joueur
	if j.missiles <= 0: return
	var q := _pt(e.global_position)
	var c := Vector2(q.x, q.y)
	var r := taille * 1.42 + 12.0
	if j.acquis >= 1.0:
		var b := 0.5 + 0.5 * sin(t * 14.0)
		for i in 4: draw_arc(c, r + 2.0 * b, i * PI / 2 + 0.22, (i + 1) * PI / 2 - 0.22, 16, Ui.ROUGE, 4.0, true)
		var l := Ui.larg_touche("v_missile", 26.0)
		Ui.touche(self, c + Vector2(r + 14.0, 0), "v_missile", 26.0)
		Ui.txt(self, c + Vector2(r + 22.0 + l, 6), "Missile", 17, Ui.CLAIR, -1, true, true)
	elif j.acquis > 0.02:
		draw_arc(c, r, 0, TAU, 40, Color(Ui.CLAIR, 0.16), 3.0, true)
		draw_arc(c, r, -PI / 2, -PI / 2 + TAU * j.acquis, 40, Ui.ORANGE, 4.0, true)

func _marqueur(S: Vector2, p: Vector3, col: Color, s: String, cadre: bool, taille := 14.0, pv := -1.0) -> bool:
	var q := _pt(p)
	var v := Vector2(q.x, q.y)
	if q.z > 0.0 and Rect2(Vector2(40, 40), S - Vector2(80, 80)).has_point(v):
		if cadre:
			for k: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
				var a := v + k * taille
				var l := maxf(taille * 0.4, 6.0)
				draw_line(a, a - Vector2(k.x * l, 0), col, 2.0, true)
				draw_line(a, a - Vector2(0, k.y * l), col, 2.0, true)
			if pv < 1.0: Ui.barre(self, Rect2(v.x - 22, v.y - taille - 12, 44, 4), pv, col)
		else: Ui.icone(self, "losange", v, 11.0 + sin(t * 4.0), col)
		Ui.txt(self, v + Vector2(0, taille + 22), s, 15, Color(Ui.CLAIR, 0.9), 0, false, true)
		return true
	# hors de l écran : flèche au bord
	var l := vol.cam.global_basis.inverse() * (p - vol.cam.global_position)
	var d := Vector2(l.x, -l.y)
	d = d.normalized() if d.length() > 0.01 else Vector2.DOWN
	var m := S / 2 + d * minf(S.x, S.y) * (0.40 if vol.croiseur == null else 0.33)
	Ui.fleche(self, m, d, 15.0, Color(0, 0, 0, 0.5))
	Ui.fleche(self, m, d, 12.0, col)
	return false

func _viseur() -> void:
	var j := vol.joueur
	var q := _pt(j.global_position + j.dir_tir() * 600.0)
	var c := Vector2(q.x, q.y)
	var qn := _pt(j.global_position + j.avant() * 600.0)
	var nez := Vector2(qn.x, qn.y)
	var col := Ui.ORANGE if j.cible else Ui.CLAIR
	for i in 4:
		var d := Vector2.RIGHT.rotated(i * PI / 2)
		draw_line(c + d * 14.0, c + d * 25.0, Color(0, 0, 0, 0.45), 4.0, true)
		draw_line(c + d * 14.0, c + d * 25.0, col, 2.0, true)
	draw_circle(c, 2.4, col)
	if nez.distance_to(c) > 30.0:      # tir orienté : le nez reste marqué, relié au viseur
		draw_line(nez + (c - nez).normalized() * 10.0, c - (c - nez).normalized() * 28.0, Color(col, 0.28), 1.5, true)
		draw_arc(nez, 5.0, 0, TAU, 20, Color(Ui.CLAIR, 0.7), 2.0, true)
	# le manche : où l on demande au nez d aller
	var v := nez + Vector2(j.vise.x, -j.vise.y) * 190.0
	if j.vise.length() > 0.04:
		var dir := (v - nez).normalized()
		if v.distance_to(nez) > 36.0: draw_line(nez + dir * 28.0, v - dir * 9.0, Color(Ui.GLACE, 0.30), 1.5, true)
		draw_arc(v, 8.0, 0, TAU, 24, Color(Ui.GLACE, 0.9), 2.0, true)
	if _marque > 0.0:
		var m := 12.0 + (1.0 - _marque) * 6.0
		var mc := Color(Ui.ROUGE if _tue else Ui.CLAIR, _marque)
		for k: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]: draw_line(c + k * m, c + k * (m + 10.0), mc, 3.0, true)

# le croiseur : son bouclier d abord, puis la vie de chaque module
func _croiseur(c: Vector2) -> void:
	var k := vol.croiseur
	var r := Rect2(c.x - 290, 24, 580, 74)
	Ui.plaque(self, r)
	Ui.txt(self, Vector2(c.x, 52), "Croiseur Ravager", 22, Ui.CLAIR, 0, true)
	if k.etat <= VolCroiseur.ENTIER:
		Ui.txt(self, Vector2(r.position.x + 24, 80), "Bouclier", 16, Ui.GRIS)
		Ui.barre(self, Rect2(r.position.x + 110, 68, 446, 13), k.vie("generateur"), Ui.ROUGE, 2)
	elif k.etat == VolCroiseur.SEPARE:
		if fmod(t, 0.7) < 0.45: Ui.txt(self, Vector2(c.x, 81), "Séparation en cours", 18, Ui.ORANGE, 0)
	else:
		for i in 2:
			var x := r.position.x + 24 + i * 274
			var v := k.vie("joint" if i == 0 else "reacteur")
			Ui.txt(self, Vector2(x, 80), "Avant" if i == 0 else "Arrière", 16, Ui.GRIS if v > 0.0 else Color(Ui.GRIS, 0.4))
			Ui.barre(self, Rect2(x + 62, 68, 196, 13), v, Ui.ROUGE, 1 if i == 0 else 4)

func _sens(c: Vector2) -> void:
	for a: Array in _alertes:
		var l: Vector3 = vol.cam.global_basis.inverse() * ((a[0] as Vector3) - vol.joueur.global_position)
		var d := Vector2(l.x, -l.y if absf(l.y) > absf(l.z) * 0.5 else l.z)
		var g := d.angle()
		var f := minf(1.0, a[1])
		draw_arc(c, 235.0, g - 0.30, g + 0.30, 24, Color(Ui.ROUGE, 0.85 * f), 9.0, true)
		Ui.fleche(self, c + Vector2.from_angle(g) * 256.0, Vector2.from_angle(g), 11.0, Color(Ui.ROUGE, f))

func _etat(S: Vector2) -> void:
	var j := vol.joueur
	var r := Rect2(Ui.MARGE, S.y - Ui.MARGE - 92, 350, 92)
	Ui.plaque(self, r)
	var x := r.position.x + 24
	var y := r.position.y
	Ui.icone(self, "bouclier", Vector2(x + 4, y + 30), 11.0, Ui.GLACE)
	Ui.barre(self, Rect2(x + 28, y + 22, 220, 16), j.bouclier / j.bouclier_max, Ui.GLACE, 4, _blanc)
	Ui.txt(self, Vector2(r.end.x - 20, y + 38), str(ceili(j.bouclier)), 24, Ui.CLAIR, 1, true)
	Ui.icone(self, "vie", Vector2(x + 4, y + 64), 10.0, Ui.CLAIR)
	var bas := j.coque < 35.0
	Ui.barre(self, Rect2(x + 28, y + 56, 220, 16), j.coque / j.coque_max, Ui.ROUGE if bas and fmod(t, 0.5) < 0.3 else Ui.VERT, 4, _blanc2)
	Ui.txt(self, Vector2(r.end.x - 20, y + 72), str(ceili(j.coque)), 24, Ui.ROUGE if bas else Ui.CLAIR, 1, true)
	var q := Rect2(S.x - Ui.MARGE - 300, S.y - Ui.MARGE - 92, 300, 92)
	Ui.plaque(self, q)
	var w := Ui.txt(self, Vector2(q.position.x + 24, q.position.y + 46), str(int(j.vit * 3.6)), 40, Ui.CLAIR, -1, true)
	Ui.txt(self, Vector2(q.position.x + 32 + w, q.position.y + 46), "km/h", 18, Ui.GRIS)
	Ui.icone(self, "jet", Vector2(q.position.x + 34, q.position.y + 70), 9.0, Ui.ORANGE)
	Ui.barre(self, Rect2(q.position.x + 54, q.position.y + 63, 212, 13), j.essence, Ui.ORANGE, 5)
	if j._repos <= 0.0: Ui.touche(self, Vector2(q.end.x - 22 - Ui.larg_touche("v_vrille", 26.0), q.position.y + 34), "v_vrille", 26.0)
	# ---- missiles : quatre silhouettes, la prochaine se remplit
	var m := Rect2(q.position.x, q.position.y - 58, 300, 48)
	Ui.plaque(self, m)
	var pret := j.acquis >= 1.0 and j.missiles > 0
	for i in VolJoueur.MISSILES:
		var p := Vector2(m.position.x + 24 + i * 44, m.position.y + 24)
		_missile(p, Color(Ui.CLAIR, 0.18))
		if i < j.missiles: _missile(p, Ui.ROUGE if pret else Ui.ORANGE)
		elif i == j.missiles: Ui.barre(self, Rect2(p.x, p.y + 12, 34, 4), j.recharge, Ui.ORANGE)
	Ui.touche(self, Vector2(m.end.x - 20 - Ui.larg_touche("v_missile", 26.0), m.position.y + 24), "v_missile", 26.0)
	if j.refus > 0.0:
		var a := minf(1.0, j.refus)
		Ui.txt(self, Vector2(S.x / 2, S.y * 0.70), "Garde l'ennemi dans le viseur pour accrocher le missile" if j.missiles > 0 else "Les missiles se rechargent", 22, Color(Ui.CLAIR, a), 0, false, true)

func _missile(p: Vector2, col: Color) -> void:
	draw_colored_polygon(PackedVector2Array([p + Vector2(0, -7), p + Vector2(5, -3), p + Vector2(25, -3), p + Vector2(34, 0), p + Vector2(25, 3), p + Vector2(5, 3), p + Vector2(0, 7)]), col)
