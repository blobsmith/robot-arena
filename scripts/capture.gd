class_name Capture
extends Duel
# Mode « Drapeau » : chaque camp a un drapeau dans sa base, et la navette est entre les deux.
#   1. voler le drapeau adverse et le planter au pied de la navette : le décompte part pour ce camp
#   2. tenir la zone : le décompte n avance que si le camp y est seul ; un adversaire dedans le bloque,
#      et si les adversaires l occupent seuls quelques secondes, il continue pour eux
#   3. à zéro la navette décolle : le camp qui tient la zone gagne

const DUREE := 90.0          # secondes à tenir
const PRISE := 4.0           # secondes seul dans la zone pour la prendre à l autre camp
const RAYON := 14.0          # zone à tenir
const ZONE := Vector2(-60, -101)     # devant la navette, sur la dalle
const V_PORTEUR := 5.2       # vitesse d un robot qui porte le drapeau (le joueur, lui, ne peut plus sprinter)
# bases de chaque côté de la navette, à la même distance : [drapeau, modules de départ]
const BASES := [[Vector2(-98, -6), [5, 9]], [Vector2(45, -50), [4, 8]]]
# obstacles à contourner pour les robots : [centre, rayon]
const OBSTACLES := [[Vector2(-125, -95), 36.0], [Vector2(-60, -127), 13.0], [Vector2(-26, -122), 12.0], [Mars.BASE, 44.0]]

var drapeaux := {}           # camp -> Drapeau
var tenant := 0              # camp pour qui tourne le décompte (0 : aucun drapeau planté)
var compte := DUREE
var prise := 0.0             # 0..1 : avancée des adversaires qui prennent la zone
var dedans := {NOUS: 0, EUX: 0}
var centre := Vector3.ZERO
var role := {}               # robot -> "attaque" ou "defense"
var _eg: Endgame
var _paroi: ShaderMaterial
var _bip := 99
var _voie := {}              # attaquant -> point de passage de son itinéraire (INF : il y est passé)
var _ecart := {}             # robot -> petit décalage, pour qu ils ne marchent pas tous au même endroit
var _etat := ""
var _f0 := Engine.get_physics_frames()

func _init(m: Node3D) -> void:
	super(m)
	retour = 8.0

func _ready() -> void:
	_eg = main.endgame
	compte = float(main.args.get("duree", str(DUREE)))     # test : --duree=10
	centre = Vector3(ZONE.x, main.mars.pad_y + 0.4, ZONE.y)
	super()
	_zone()
	for f: Fighter in stats:
		_ecart[f] = Vector2.from_angle(randf() * TAU) * randf_range(2.0, 7.0)
		if f is Bot: role[f] = "defense" if (f as Bot).kind == "tireur" else "attaque"
	_dis("Vole le drapeau adverse et plante-le à la navette")

func _cotes(_nous_ouest: bool) -> void:
	var nous := randi() % 2
	for c: int in [NOUS, EUX]:
		var b: Array = BASES[nous if c == NOUS else 1 - nous]
		camps[c] = []
		for i: int in b[1]:
			camps[c].append(main.modules[i])
			(main.modules[i] as SpawnModule).camp = c
		var p := Vector3(b[0].x, main.gy(b[0].x, b[0].y), b[0].y)
		_socle(p, couleur(c))
		var d := Drapeau.new(c, p + Vector3.UP * 0.3)
		drapeaux[c] = d
		main.add_child(d)

# socle du drapeau : disque sombre cerclé de lumière
func _socle(p: Vector3, col: Color) -> void:
	var b := StaticBody3D.new()
	for e: Array in [[1.5, 1.7, 1.0, -0.2, SpawnModule._m("socle_fond", Color("24272c"), 0.7, 0.3)],
			[1.56, 1.56, 0.07, 0.24, SpawnModule._m("socle" + col.to_html(), col, 0.4, 0.0, 3.0)]]:
		var mi := MeshInstance3D.new()
		var cy := CylinderMesh.new()
		cy.top_radius = e[0]
		cy.bottom_radius = e[1]
		cy.height = e[2]
		mi.mesh = cy
		mi.position.y = e[3]
		mi.material_override = e[4]
		b.add_child(mi)
	var cs := CollisionShape3D.new()
	var s := CylinderShape3D.new()
	s.radius = 1.6
	s.height = 1.0
	cs.shape = s
	cs.position.y = -0.2
	b.add_child(cs)
	main.add_child(b)
	b.global_position = p

func _zone() -> void:
	var mi := MeshInstance3D.new()
	var cy := CylinderMesh.new()
	cy.top_radius = RAYON
	cy.bottom_radius = RAYON
	cy.height = 2.4
	cy.radial_segments = 96
	cy.rings = 1
	cy.cap_top = false
	cy.cap_bottom = false
	mi.mesh = cy
	_paroi = ShaderMaterial.new()
	_paroi.shader = load("res://shaders/zone.gdshader")
	mi.material_override = _paroi
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.add_to_group("zone_navette")
	main.add_child(mi)
	mi.global_position = centre + Vector3.UP * 1.2

func _dis(s: String) -> void:
	main.ui.show_event(s)

func dans_zone(p: Vector3) -> bool:
	return Vector2(p.x - centre.x, p.z - centre.z).length() < RAYON and absf(p.y - centre.y) < 12.0

static func autre(c: int) -> int:
	return EUX if c == NOUS else NOUS

# ================= règles
func _physics_process(dt: float) -> void:
	if fini: return
	for c: int in [NOUS, EUX]: _drapeau(drapeaux[c], dt)
	if tenant != 0: _decompte(dt)
	_paroi.set_shader_parameter("couleur", Ui.ORANGE if tenant == 0 else couleur(tenant))
	_paroi.set_shader_parameter("alerte", 1.0 if tenant != 0 and dedans[autre(tenant)] > 0 else 0.0)

func _process(_dt: float) -> void:
	for c: int in [NOUS, EUX]:
		var d: Drapeau = drapeaux[c]
		if d.etat == Drapeau.PORTE: d.suis()

func _drapeau(d: Drapeau, dt: float) -> void:
	var voleur := autre(d.camp)
	match d.etat:
		Drapeau.PORTE:
			if not d.porteur.alive: _lache(d)
			elif tenant == 0 and d.porteur.global_position.distance_to(centre) < 6.0: _plante(d, voleur)
		Drapeau.BASE, Drapeau.SOL:
			if tenant != 0: return      # un drapeau est planté : l autre ne sert plus
			if d.etat == Drapeau.SOL:
				d.sol_t -= dt
				if d.sol_t <= 0.0:
					d.rentre()
					_dis("Ton drapeau est rentré" if d.camp == NOUS else "Le drapeau adverse est rentré à sa base")
					return
			for f: Fighter in stats:
				if not f.alive or f.global_position.distance_to(d.global_position) > 2.4: continue
				if f.team == voleur:
					_vole(d, f)
					return
				if d.etat == Drapeau.SOL:      # touché par son propre camp : il rentre aussitôt
					d.rentre()
					_dis("Ton drapeau est repris" if d.camp == NOUS else "Les adversaires ont repris leur drapeau")
					Sfx.ui("signal", -4.0, 1.0 if d.camp == NOUS else 0.8)
					print("DRAPEAU repris camp ", d.camp)
					return

func _vole(d: Drapeau, f: Fighter) -> void:
	d.prends(f)
	f.has_flag = true
	if f == player:
		_dis("Tu as le drapeau ! Plante-le à la navette")
		player._rumble(0.5, 0.5, 0.25)
	elif f.team == NOUS: _dis(f.fname + " a volé le drapeau adverse : escorte-le")
	else: _dis("Ton drapeau est volé : détruis " + f.fname)
	Sfx.ui("signal", -2.0, 1.0 if f.team == NOUS else 0.75)
	print("DRAPEAU vole par ", f.fname, " camp ", f.team)

func _lache(d: Drapeau) -> void:
	var p := d.porteur.global_position
	d.porteur.has_flag = false
	d.global_position = p
	d.tombe(maxf(main.gy(p.x, p.z), centre.y if p.distance_to(centre) < 30.0 else -99.0))
	_dis("Le drapeau adverse est tombé : ramasse-le" if d.camp == EUX else "Ton drapeau est tombé : touche-le pour le rendre")
	print("DRAPEAU tombe")

func _plante(d: Drapeau, c: int) -> void:
	var f := d.porteur
	f.has_flag = false
	d.plante(centre)
	d.teinte(couleur(c))
	tenant = c
	prise = 0.0
	var l: Drapeau = drapeaux[c]
	if l.etat != Drapeau.BASE:
		if l.porteur: l.porteur.has_flag = false
		l.rentre()
	_dis("Drapeau planté ! Tiens la zone jusqu’au décollage" if c == NOUS else "Les adversaires ont planté le drapeau : reprends la zone")
	Sfx.ui("alarm", -8.0, 1.0)
	print("PLANTE par ", f.fname, " camp ", c, " t=", snappedf(temps(), 0.1))

func _decompte(dt: float) -> void:
	dedans = {NOUS: 0, EUX: 0}
	for f: Fighter in stats:
		if f.alive and dans_zone(f.global_position): dedans[f.team] += 1
	var lui := autre(tenant)
	var avant := _etat
	if dedans[tenant] > 0 and dedans[lui] == 0:
		_etat = "tenu"
		prise = maxf(0.0, prise - dt / PRISE)
		compte -= dt
	elif dedans[tenant] > 0: _etat = "dispute"
	elif dedans[lui] > 0:
		_etat = "prise"
		prise += dt / PRISE
		if prise >= 1.0: _change(lui)
	else:
		_etat = "vide"
		prise = maxf(0.0, prise - dt / PRISE)
	if _etat == "dispute" and avant != "dispute" and tenant == NOUS: Sfx.ui("refus", -5.0)
	var s := ceili(compte)
	if s != _bip:
		if s <= 10 and s > 0: Sfx.ui("battement", -4.0)
		if s == 60 or s == 30: _dis("Décollage dans %d secondes" % s)
	_bip = s
	if compte <= 0.0: _decolle()

func _change(c: int) -> void:
	tenant = c
	prise = 0.0
	for k: int in drapeaux:
		if drapeaux[k].etat == Drapeau.PLANTE: drapeaux[k].teinte(couleur(c))
	_dis("Zone prise ! Le décompte continue pour ton camp" if c == NOUS else "Les adversaires ont pris la zone")
	Sfx.ui("alarm", -8.0, 1.0 if c == NOUS else 0.8)
	print("ZONE prise camp ", c, " reste ", snappedf(compte, 0.1))

func _decolle() -> void:
	fini = true
	gagne = tenant == NOUS
	print("DECOLLAGE camp ", tenant, " en ", snappedf(temps(), 0.1), " s de jeu")
	main.ui.center_msg = ""
	for c: int in drapeaux: drapeaux[c].visible = false
	for n in get_tree().get_nodes_in_group("zone_navette"): n.visible = false
	if _eg == null:
		main._open_fin()
		return
	_eg.titre = "Victoire" if gagne else "Défaite"
	_eg.apres = main._open_fin
	_eg.start_launch()

func temps() -> float:
	return (Engine.get_physics_frames() - _f0) / float(Engine.physics_ticks_per_second)

func elimine(by: Fighter, v: Fighter) -> void:
	if fini: return
	stats[v][1] += 1
	if by and stats.has(by) and by.team != v.team: stats[by][0] += 1

# ================= robots
# les n robots vivants de ce camp les plus proches de p (sans le porteur)
func _pres(c: int, p: Vector3, n: int) -> Array:
	var l := []
	for f: Fighter in stats:
		if f is Bot and f.alive and f.team == c and not f.has_flag: l.append(f)
	l.sort_custom(func(a: Fighter, b: Fighter) -> bool: return a.global_position.distance_squared_to(p) < b.global_position.distance_squared_to(p))
	return l.slice(0, n)

# ce que le robot doit faire maintenant : un point à rejoindre
func vise(b: Bot) -> Vector3:
	var e: Vector2 = _ecart[b]
	var dec := Vector3(e.x, 0, e.y)
	if tenant != 0: return centre + dec
	if b.has_flag: return centre
	var mien: Drapeau = drapeaux[b.team]
	var sien: Drapeau = drapeaux[autre(b.team)]
	# notre drapeau est parti : les deux plus proches le poursuivent, en lui coupant la route s ils sont loin
	if mien.etat != Drapeau.BASE and b in _pres(b.team, mien.global_position, 2):
		if mien.etat == Drapeau.PORTE and mien.global_position.distance_to(b.global_position) > 35.0: return mien.global_position.lerp(centre, 0.35)
		return mien.global_position
	match sien.etat:
		Drapeau.SOL:
			if b in _pres(b.team, sien.global_position, 2): return sien.global_position
		Drapeau.PORTE:      # escorte : un peu en avant du porteur
			if role[b] == "attaque": return sien.global_position.move_toward(centre, 9.0) + dec * 0.7
			return centre + dec
	if role[b] == "attaque": return _detour(b)
	return mien.maison.move_toward(centre, 14.0) + dec      # défense : entre son drapeau et la navette

# deux itinéraires pour aller voler : par le nord (près de la navette) ou par le centre de la carte
const VOIES := [Vector2(-15, -58), Vector2(-6, 46)]
func _detour(b: Bot) -> Vector3:
	var but: Vector3 = drapeaux[autre(b.team)].maison
	if b.global_position.distance_to(drapeaux[b.team].maison) < 45.0 and not _voie.has(b): _voie[b] = VOIES[0 if randf() < 0.6 else 1]
	if not _voie.has(b): return but
	var v: Vector2 = _voie[b]
	if v.distance_to(Vector2(b.global_position.x, b.global_position.z)) < 14.0 or b.global_position.distance_to(but) < 70.0:
		_voie.erase(b)
		return but
	return Vector3(v.x, 0, v.y)

func portee(b: Bot) -> float:
	if b.has_flag: return 25.0
	return 30.0 if tenant == 0 and role[b] == "attaque" else Bot.VIEW

func cap(b: Bot) -> Vector3:
	return _contourne(b.global_position, vise(b))

func cadence() -> float: return randf_range(0.3, 0.6)

# avance vers l objectif même en se battant
func fonce(b: Bot) -> bool:
	if b.has_flag: return true
	if tenant != 0:
		var d := b.global_position.distance_to(centre)
		return d > RAYON - 3.0 and (d < 70.0 or b.kind != "tireur")
	return role[b] == "attaque" or drapeaux[b.team].etat == Drapeau.SOL

# ils ne font pas de détour pour une arme : ils ramassent seulement ce qui est sur leur chemin
func sans_butin(_b: Bot) -> bool: return true

# point de passage qui évite les gros obstacles entre a et b
func _contourne(a: Vector3, b: Vector3) -> Vector3:
	var p := Vector2(a.x, a.z)
	var q := Vector2(b.x, b.z)
	var l := OBSTACLES.duplicate()
	for m: SpawnModule in main.modules: if m.genre != "usine": l.append([Vector2(m.global_position.x, m.global_position.z), float(m.G.rayon)])
	var ou := q
	var pres := INF
	for o: Array in l:
		var c: Vector2 = o[0]
		var r: float = o[1]
		if q.distance_to(c) < r: continue
		var s := Geometry2D.get_closest_point_to_segment(c, p, q)
		if s.distance_to(c) >= r or p.distance_to(s) > pres: continue
		pres = p.distance_to(s)
		var v := p - c
		var cote := 1.0 if v.cross(q - c) > 0.0 else -1.0
		# tourne autour de l obstacle du côté le plus court
		ou = c + v.normalized().rotated(cote * (0.6 if v.length() < r * 1.5 else 1.0)) * (r + 2.5)
	return Vector3(ou.x, b.y, ou.y)

# ================= affichage
func objectif() -> String:
	if tenant == NOUS: return "Chasse les adversaires de la zone" if dedans[EUX] > 0 else "Tiens la zone"
	if tenant == EUX: return "Reprends la zone de la navette"
	if player.has_flag: return "Plante le drapeau à la navette"
	var mien: Drapeau = drapeaux[NOUS]
	var sien: Drapeau = drapeaux[EUX]
	if sien.etat == Drapeau.PORTE: return "Escorte " + sien.porteur.fname
	if sien.etat == Drapeau.SOL: return "Ramasse le drapeau adverse"
	if mien.etat == Drapeau.PORTE: return "Détruis " + mien.porteur.fname + ", il a ton drapeau"
	if mien.etat == Drapeau.SOL: return "Touche ton drapeau pour le rendre"
	return "Vole le drapeau adverse"

# 0 voler, 1 planter, 2 tenir
func etape() -> int:
	if tenant != 0: return 2
	return 1 if drapeaux[EUX].etat == Drapeau.PORTE else 0

func statut(c: int) -> String:
	var d: Drapeau = drapeaux[c]
	match d.etat:
		Drapeau.PORTE: return "Porté par toi" if d.porteur == player else "Volé"
		Drapeau.SOL: return "Au sol, %d s" % ceili(d.sol_t)
	return "À sa base"

func statut_zone() -> String:
	match _etat:
		"tenu": return "Ton camp tient la zone" if tenant == NOUS else "Les adversaires tiennent la zone"
		"dispute": return "Zone disputée, décompte bloqué"
		"prise": return "Ton camp prend la zone" if tenant == EUX else "Les adversaires prennent la zone"
	return "Personne dans la zone"

func waypoints() -> Array:
	if fini: return []
	if tenant != 0: return [] if dans_zone(player.global_position) else [[centre, couleur(tenant), "Navette"]]
	if player.has_flag: return [[centre, Ui.ORANGE, "Navette"]]
	var w := []
	var mien: Drapeau = drapeaux[NOUS]
	var sien: Drapeau = drapeaux[EUX]
	w.append([sien.global_position + Vector3.UP * 2.0, couleur(EUX), "Escorte" if sien.etat == Drapeau.PORTE else "Drapeau à voler"])
	if mien.etat != Drapeau.BASE: w.append([mien.global_position + Vector3.UP * 2.0, couleur(NOUS), "Ton drapeau"])
	return w

# repères de la carte : [position, couleur, nom, en cours]
func markers() -> Array:
	var m := [[centre, Ui.ORANGE if tenant == 0 else couleur(tenant), "Navette", tenant != 0 or player.has_flag]]
	if tenant != 0: return m
	m.append([drapeaux[NOUS].global_position, couleur(NOUS), "Ton drapeau", drapeaux[NOUS].etat != Drapeau.BASE])
	if not player.has_flag: m.append([drapeaux[EUX].global_position, couleur(EUX), "Drapeau adverse", true])
	return m
