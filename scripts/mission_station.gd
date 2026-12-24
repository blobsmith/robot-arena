class_name MissionStation
extends Endgame
# Mission 2 : la station ne répond plus, les robots rouges l occupent. Le joueur y apporte la clef pour relancer le réacteur.
#   1. quai      : la navette est posée ; il en descend avec la clef et nettoie le quai
#   2. usine     : dans le noir ; trois générateurs à relancer, une vague à chaque fois, puis un Bastion
#   3. anneau    : long couloir vitré en trois tronçons ; un Bastion garde celui du milieu
#   4. poste     : quatre terminaux donnent chacun un chiffre du code du réacteur
#   5. réacteur  : poser la clef dans le berceau et tenir la salle pendant qu il redémarre
# Les lieux sont loin les uns des autres : on passe de l un à l autre dans un sas, portes fermées.

signal fini

const DECALE := Vector3(110, 0, 0)
const PLACES_QUAI := [["soldat", -15.0, -12.0], ["eclaireur", 11.0, -24.0], ["commando", 19.0, -9.0], ["soldat", -8.0, -27.0]]
const PLACES_USINE := [["soldat", -12.5, 0.0, 30.0], ["r07", 0.5, 0.0, 33.0], ["tireur", 0.0, StationSalles.Y1, 31.0], ["commando", 21.2, StationSalles.Y1, 34.0], ["eclaireur", 12.0, 0.0, 30.0]]
const VAGUES := [["eclaireur", "soldat", "soldat"], ["commando", "soldat", "fleau"], ["fleau", "r07", "commando"]]
const DESCENTE := 5.4
const PLACES_ANNEAU := [
	[["soldat", 12.0, 0.0], ["eclaireur", 17.0, -3.0], ["soldat", 20.0, 0.5], ["tireur", 25.0, 3.0]],
	[["soldat", 45.0, -2.0], ["eclaireur", 50.0, 3.0]],
	[["commando", 60.0, 3.5], ["r07", 65.0, -1.0], ["soldat", 69.0, 0.0], ["fleau", 73.0, 2.0]]]
const PLACES_POSTE := [["soldat", -9.0, 0.0, 12.0], ["tireur", 3.5, 0.0, 28.0], ["commando", 11.0, StationPoste.FOSSE, 28.0], ["eclaireur", -11.0, StationPoste.FOSSE, 26.0], ["r07", 0.0, StationPoste.FOSSE, 37.0]]
const VAGUES_POSTE := [["soldat", "eclaireur"], ["commando", "soldat"], ["r07", "soldat", "eclaireur"], ["fleau", "commando", "fleau"]]
const PLACES_REACTEUR := [["soldat", 100.0, 18.0], ["r07", 180.0, 12.0], ["commando", 260.0, 18.0]]
const VAGUES_REACTEUR := [["soldat", "eclaireur", "soldat"], ["commando", "r07", "soldat"], ["fleau", "eclaireur", "soldat", "commando"], ["fleau", "r07", "commando", "fleau"]]
const TENIR_S := 80.0
const LUNE := [Vector3.ZERO, Vector3.ZERO, Vector3(0.80, -0.38, -0.75), Vector3(0.14, -0.36, -1.0), Vector3.ZERO]      # où est la Lune, vue de chaque lieu
const SOLEIL_HAUT := [Vector3.ZERO, Vector3.ZERO, Vector3(0.35, 0.72, 0.62), Vector3(0.5, 0.75, 0.45)]      # derrière les vitres, il éclaire la face de la Lune qu on voit
const GEANTE := [Vector3(-0.42, 0.56, -1.0), Vector3.ZERO, Vector3(-0.10, 0.27, -1.0), Vector3(-0.62, 0.22, -1.0)]      # la planète à anneau, à côté de la Lune
const TITRES := [["", ""], ["Usine de robots", "Plus de courant. Relance les trois générateurs."], ["L’anneau", "Rejoins le poste de commandement."],
	["Poste de commandement", "Trouve le code du réacteur sur les quatre terminaux."], ["Le réacteur", "Pose la clef dans le berceau."]]

enum {ARRIVEE, QUAI, OUVERT, USINE, BASTION, SORTIE, ANNEAU, POSTE, CODE, REACTEUR, TENIR, FIN}
var etape: int = ARRIVEE
var env: Environment
var station: StationOrbitale
var quai: StationSalles
var usine: StationSalles
var anneau: StationAnneau
var poste: StationPoste
var reacteur: StationReacteur
var lieux: Array[StationSalles] = []
var ici := 0                      # le lieu où l on est
var passage := false              # on est en train de passer un sas
var troncon := 0                  # anneau : tronçon ouvert
var code := ""
var lus := [false, false, false, false]
var tenu := 0.0                   # secondes de redémarrage du réacteur
var _vagues := 0
var _bloque := false
var _dit_t := 0.0
var _terminaux: Array[Dictionary] = []
var _pupitre: Dictionary
var _pupitre_pt := Vector3.ZERO
var _fin_t := 0.0
var ennemis: Array[Bot] = []
var bastion: Turret = null
var allumes := 0
var reprise := Vector3.ZERO      # où l on réapparaît
var voile: Voile
var _sonde: ReflectionProbe        # une seule pour toute la mission : le projet n en permet pas deux à la fois
var _sas_t := 0.0
var _arr_t := 0.0
var _choisi := -1
var _reprise_yaw := PI
var _garde := false               # l appui qui passe l arrivée ne doit pas servir deux fois

# fondu au noir et titre du lieu
class Voile extends Control:
	var noir := 1.0
	var titre := ""
	var sous := ""
	var a := 0.0
	var passer := false
	func _ready() -> void: mouse_filter = Control.MOUSE_FILTER_IGNORE
	func _process(_dt: float) -> void:
		size = get_viewport_rect().size
		queue_redraw()
	func vers(n: float, s: float) -> void: create_tween().tween_property(self, "noir", n, s)
	func lieu(t: String, s: String) -> void:
		titre = t
		sous = s
		var tw := create_tween()
		tw.tween_property(self, "a", 1.0, 0.8)
		tw.tween_interval(2.6)
		tw.tween_property(self, "a", 0.0, 0.8)
	func _draw() -> void:
		if noir > 0.0: draw_rect(Rect2(Vector2.ZERO, size), Color(0, 0, 0, noir))
		if a > 0.0:
			var y := size.y * 0.72
			Ui.txt(self, Vector2(size.x / 2, y), titre, 76, Color(Ui.CLAIR, a), 0, true, true)
			draw_rect(Rect2(size.x / 2 - 130 * a, y + 22, 260 * a, 4), Color(Ui.ORANGE, a))
			Ui.txt(self, Vector2(size.x / 2, y + 62), sous, 26, Color(Ui.CLAIR, a * 0.85), 0, false, true)
		if passer: Ui.aides(self, Vector2(size.x - 40, size.y - 50), [["jump", "passer"]], 20, 1.0, 1)

func _init(p: Player, e: Environment) -> void:
	super(null, p)
	env = e

func _ready() -> void:
	_box_t = 0.0
	var layer := CanvasLayer.new()
	layer.layer = 5
	add_child(layer)
	keypad = Keypad.new()
	keypad.submitted.connect(_on_code)
	keypad.closed.connect(_on_pad_closed)
	layer.add_child(keypad)
	voile = Voile.new()
	layer.add_child(voile)
	_espace()
	rocket_base = Vector3.ZERO
	_pose_navette()
	quai = StationSalles.new("quai")
	add_child(quai)
	usine = StationSalles.new("usine")
	usine.position = DECALE
	add_child(usine)
	anneau = StationAnneau.new()
	anneau.position = Vector3(330, 0, 0)
	add_child(anneau)
	poste = StationPoste.new()
	poste.position = Vector3(480, 0, 0)
	add_child(poste)
	reacteur = StationReacteur.new()
	reacteur.position = Vector3(640, 0, 0)
	add_child(reacteur)
	lieux = [quai, usine, anneau, poste, reacteur]
	_consoles()
	_navigue(quai, [rocket_body], AABB(Vector3(-37, -1, -46), Vector3(74, 9, 84)))
	_navigue(usine, [], AABB(Vector3(-25, 0, -122), Vector3(50, 9.5, 86)))
	_navigue(anneau, [], AABB(Vector3(-112, 0, -152), Vector3(122, 6.5, 116)))
	_navigue(poste, [], AABB(Vector3(-32, -2.5, -90), Vector3(66, 9, 54)))
	_navigue(reacteur, [], AABB(Vector3(-40, 0, -115), Vector3(80, 10, 79)))
	station.solidifie(StationOrbitale.QUAI, 2000.0)      # toute la station : sinon, en marchant sur les toits, on traverse les vitres du bout
	for i in range(1, 5): _montre(i, false)
	carrier = player
	took = true
	for i in 4: code += str(randi_range(0, 9))
	for a in OS.get_cmdline_user_args():      # pour les essais : commencer dans un lieu donné
		if a.begins_with("--lieu="): _depart.call_deferred(clampi(int(a.trim_prefix("--lieu=")), 1, 4))
	_arrivee()

func _depart(l: int) -> void:
	_arr_t = DESCENTE + 1.0
	_descend(0.0)
	for b in ennemis: b.queue_free()
	ennemis.clear()
	_montre(l, true)
	_passe(l)
	player.global_position = reprise
	player.yaw = PI
	_entre()

func _montre(i: int, oui: bool) -> void:
	lieux[i].visible = oui
	lieux[i].process_mode = Node.PROCESS_MODE_INHERIT if oui else Node.PROCESS_MODE_DISABLED

# les tôles reflètent la salle où l on est, et non les étoiles
func _place_sonde() -> void:
	if ici == 0: return
	if _sonde == null:
		_sonde = ReflectionProbe.new()
		_sonde.interior = true
		_sonde.ambient_mode = ReflectionProbe.AMBIENT_DISABLED
		_sonde.max_distance = 90.0
		add_child(_sonde)
	var p := Vector3.ZERO
	match ici:
		1:
			p = StationSalles.at(0, StationSalles.H / 2, StationSalles.P / 2)
			_sonde.size = Vector3(StationSalles.L * 2 + 1.0, StationSalles.H + 1.0, StationSalles.P + 1.0)
		2:
			p = StationAnneau.pt([13.0, 39.0, 66.0, 66.0][troncon], 0, 2.6)
			_sonde.size = Vector3(70, 12, 70)
		3:
			p = StationSalles.at(0, 5, StationPoste.PF / 2)
			_sonde.size = Vector3(StationPoste.W * 2 + 1, 15, StationPoste.PF + 1)
		4:
			p = StationReacteur.centre() + Vector3(9, 7, 9)
			_sonde.size = Vector3(StationReacteur.RS * 2 + 20, 34, StationReacteur.RS * 2 + 20)
	_sonde.box_projection = ici == 1 or ici == 3
	_sonde.position = lieux[ici].position + p + Vector3.UP * randf() * 0.02      # bouger la sonde la fait se refaire

# terminaux du poste de commandement et pupitre de la porte du réacteur
func _consoles() -> void:
	for i in 4:
		var e: Array = StationPoste.TERMINAUX[i]
		var p := StationSalles.at(e[0], e[1], e[2])
		var n := Node3D.new()
		n.position = p
		poste.add_child(n)
		var h := _console(n, Vector3.ZERO, "")
		(h.label as Label3D).text = "TERMINAL %d\nVERROUILLÉ" % (i + 1)
		poste._cylindre(p, 0.5, 1.2)
		_terminaux.append({"h": h, "p": poste.position + p})
	var p := StationSalles.at(StationPoste.W - 2.4, 0, StationPoste.PORTE_Z - 5.4)
	var n := Node3D.new()
	n.position = p
	n.rotation.y = -PI / 2
	poste.add_child(n)
	_pupitre = _console(n, Vector3.ZERO, "RÉACTEUR")
	poste._cylindre(p, 0.5, 1.2)
	_pupitre_pt = poste.position + p
	box = _make_box()
	box.visible = false
	box.position = StationReacteur.centre() + StationReacteur.PIED + Vector3.UP * 1.62
	reacteur.add_child(box)

# ------------------------------------------------------------ le vide, le Soleil, la Lune, la station
func _espace() -> void:
	station = StationOrbitale.new()
	station.batir()
	station.position = -StationOrbitale.QUAI - Vector3(0, 0.05, 0)
	add_child(station)
	_sun_dir = Arrimage.SOLEIL.normalized()
	var sun := get_tree().get_first_node_in_group("soleil") as DirectionalLight3D
	sun.look_at_from_position(_sun_dir, Vector3.ZERO, Vector3.UP)
	sun.light_energy = 3.2
	sun.light_color = Color("fff6ea")
	var pm := _space_mat("planet")
	pm.set_shader_parameter("grey", 1.0)
	pm.set_shader_parameter("couleur", load("res://assets/espace/lune_couleur.webp"))
	pm.set_shader_parameter("relief", load("res://assets/espace/lune_relief.webp"))
	pm.set_shader_parameter("roche", load(Mars.SOL_LUNE + "rocaille_couleur.webp"))
	pm.set_shader_parameter("roche_relief", load(Mars.SOL_LUNE + "rocaille_relief.webp"))
	pm.set_shader_parameter("bruit", BuildingSkin._noise)
	planet = _ball(PLANET_R, pm, -StationOrbitale.QUAI - Vector3.UP * (PLANET_R + 330.0), 256)
	planet.rotation = Vector3(1.0, 0.4, 0.35)
	geante = Geante.new()
	add_child(geante)
	geante.placer(GEANTE[0], _sun_dir, -0.30, 5600.0, planet.position, PLANET_R)
	var sky := Sky.new()
	var skm := ShaderMaterial.new()
	skm.shader = load("res://shaders/stars.gdshader")
	skm.set_shader_parameter("soleil", _sun_dir)
	skm.set_shader_parameter("bruit", BuildingSkin._noise)
	sky.sky_material = skm
	env.sky = sky
	env.fog_enabled = false
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.42, 0.52, 0.78)
	env.ambient_light_energy = 0.2

# carte de navigation, calculée une fois à partir de tout ce qui est solide (portes ouvertes)
func _navigue(s: StationSalles, autres: Array, zone: AABB) -> void:
	var portes: Array = s.find_children("*", "SlideDoor", true, false)
	for d: SlideDoor in portes: d.set_open(true, true)
	var nm := NavigationMesh.new()
	nm.geometry_parsed_geometry_type = NavigationMesh.PARSED_GEOMETRY_STATIC_COLLIDERS
	nm.geometry_collision_mask = 1
	nm.agent_radius = 0.75
	nm.agent_height = 3.0
	nm.agent_max_climb = 0.5
	nm.agent_max_slope = 42.0
	nm.region_min_size = 22.0      # sans le dessus des tapis et des caisses
	nm.filter_baking_aabb = zone
	var src := NavigationMeshSourceGeometryData3D.new()
	NavigationServer3D.parse_source_geometry_data(nm, src, s)
	for a: Node in autres:
		var b := NavigationMeshSourceGeometryData3D.new()
		NavigationServer3D.parse_source_geometry_data(nm, b, a)
		src.merge(b)
	for d: SlideDoor in portes: d.set_open(false, true)
	var r := NavigationRegion3D.new()
	r.transform = s.transform
	add_child(r)
	# tout de suite, pendant l écran de chargement : en arrière-plan, le résultat pouvait arriver après la fermeture de la scène
	NavigationServer3D.bake_from_source_geometry_data(nm, src)
	r.navigation_mesh = nm

# ------------------------------------------------------------ arrivée : le rayon de la navette le dépose sur le quai
func _arrivee() -> void:
	faisceau.sens(-1.0)
	faisceau.allumer(true, true)
	Sfx.at("rayon", faisceau.sol() + Vector3.UP * 3.0, 0.0, 0.94, 16.0)
	player.frozen = true
	player.set_physics_process(false)
	player.yaw = PI
	reprise = Vector3(0, 0.3, 0)
	cam = Camera3D.new()
	cam.far = 12000.0
	cam.fov = 52.0
	add_child(cam)
	cam.make_current()
	voile.vers(0.0, 1.6)
	voile.lieu("Station orbitale", "Elle ne répond plus. Les robots rouges l’occupent.")

func _descend(dt: float) -> void:
	_arr_t += dt
	var u := clampf((_arr_t - 0.8) / (DESCENTE - 0.8), 0.0, 1.0)      # il flotte dans la lumière et se pose en douceur
	u = 1.0 - lerpf(u, smoothstep(0.0, 1.0, u), 0.75)
	player.global_position = faisceau.porte(u, _arr_t)
	player.visible = player.global_position.y < Rayon.VENTRE - 0.4
	player.porte = u > 0.0
	player.air_t = _arr_t if player.porte else 0.0
	player.yaw = PI + u * 1.6
	player.spd = 0.0
	var y := player.global_position.y
	cam.global_position = Vector3(-4.6 + _arr_t * 0.35, 1.3 + y * 0.10, -10.5 + _arr_t * 0.3)
	cam.look_at(Vector3(0, 1.8 + y * 0.9, 0))
	voile.passer = true
	if _arr_t > DESCENTE + 0.5 or (_arr_t > 0.6 and Input.is_action_just_pressed("jump")):
		faisceau.allumer(false)
		player.porte = false
		player.yaw = PI
		player.global_position = faisceau.sol() + Vector3.UP * 0.1
		player.visible = true
		player.set_physics_process(true)
		player.cam.make_current()
		cam.queue_free()
		voile.passer = false
		voile.vers(0.0, 0.3)
		if hud_layer: hud_layer.visible = true
		get_tree().create_timer(0.2, false).timeout.connect(func() -> void: player.frozen = false)
		etape = QUAI
		for e: Array in PLACES_QUAI: _robot(e[0], Vector3(e[1], 0.3, e[2]), 11.0)
		announce("Nettoie le quai, puis entre dans la station")

# ------------------------------------------------------------ ennemis
func _robot(kind: String, p: Vector3, rayon: float) -> BotStation:
	var b := BotStation.new()
	b.kind = kind
	b.position = p
	b.yaw = randf() * TAU
	get_parent().add_child(b)
	b.garde = p
	b.rayon = rayon
	b.died.connect(get_parent()._on_bot_died.bind(b))
	ennemis.append(b)
	return b

func _vague(l: Array) -> void:      # ils sortent des volets du lieu et marchent vers le joueur
	var s := lieux[ici]
	for v in s.volets: v.set_open(true)
	for i in l.size():
		var v := s.volets[i % s.volets.size()]
		var b := _robot(l[i], v.global_transform * Vector3(0, 0.2, -2.6 - (i / s.volets.size()) * 2.4), 10.0)
		b.yaw = v.global_rotation.y + PI
		b.traque = player

func _ferme_volets() -> void:
	for v in lieux[ici].volets:
		var c := v.global_transform * Vector3(0, 0, -4)
		if v.is_open and not ennemis.any(func(b: Bot) -> bool: return b.alive and b.global_position.distance_to(c) < 6.5) \
			and player.global_position.distance_to(c) > 6.5: v.set_open(false)

# ------------------------------------------------------------ déroulement
func _process(dt: float) -> void:
	if etape == ARRIVEE:
		player.has_box = true
		_descend(dt)
		return
	if etape == FIN:
		_final(dt)
		return
	_holo_anim(dt)
	_box_t += dt
	ennemis = ennemis.filter(func(b: Variant) -> bool: return is_instance_valid(b) and (b as Bot).alive)
	for n in get_tree().get_nodes_in_group("fighters"):
		var f := n as Fighter
		f.has_box = f == carrier
		if f.alive and f.global_position.y < -14.0:      # tombé dans le vide
			f.last_cause = "vide"
			f.sh = 0
			f.damage(9999, null, false)
	prompt = ""
	_use = ""
	var pp := player.global_position
	if Engine.get_process_frames() % 20 == 0: _ferme_volets()
	if passage: _sas(dt, pp)
	else:
		match etape:
			QUAI:
				if ennemis.is_empty():
					etape = OUVERT
					announce("Le quai est à toi : ouvre le sas")
			USINE:
				_choisi = -1
				for i in 3:
					var g := usine.generateurs[i]
					if not g.has("marche") and pp.distance_to(DECALE + (g.p as Vector3)) < 3.4:
						prompt = "relancer le générateur"
						_use = "gen"
						_choisi = i
			ANNEAU: _anneau(pp)
			POSTE:
				for i in 4:
					if not lus[i] and pp.distance_to(_terminaux[i].p) < 2.8:
						prompt = "lire le terminal"
						_use = "terminal"
						_choisi = i
			CODE:
				if not _ouvert() and pp.distance_to(_pupitre_pt) < 2.8:
					prompt = "entrer le code du réacteur"
					_use = "code"
			REACTEUR:
				if pp.distance_to(_berceau()) < 3.6:
					prompt = "poser la clef"
					_use = "clef"
			TENIR: _tenir(dt)
		if _ouvert():
			var d := _porte_sortie()
			if pp.distance_to(d.global_position) < 3.4:
				prompt = "ouvrir le sas"
				_use = "sas"
	if player.frozen or not player.alive: prompt = ""

# la sortie du lieu est-elle libre ?
var _code_ok := false
func _ouvert() -> bool:
	return etape == OUVERT or etape == SORTIE or (etape == ANNEAU and troncon == 3) or (etape == CODE and _code_ok)

func _porte_sortie() -> SlideDoor: return quai.porte_ext if ici == 0 else lieux[ici].sortie_ext

func _berceau() -> Vector3: return reacteur.position + StationReacteur.centre() + StationReacteur.PIED

func reparti() -> void: pass      # le joueur vient de réapparaître

func use() -> void:
	match _use:
		"sas":
			passage = true
			_sas_t = -1.0
			_porte_sortie().set_open(true)
		"gen": _generateur(_choisi)
		"terminal": _terminal(_choisi)
		"code":
			_freeze(true)
			keypad.open("Porte du réacteur")
		"clef": _pose_clef()
	prompt = ""

# ------------------------------------------------------------ l anneau
func _anneau(pp: Vector3) -> void:
	if troncon == 3: return
	if not ennemis.is_empty() or (bastion and is_instance_valid(bastion) and bastion.alive): return
	troncon += 1
	if troncon == 3:
		announce("L’anneau est à toi : ouvre le sas du poste de commandement")
		return
	var c: float = StationAnneau.CLOISONS[troncon - 1]
	reprise = anneau.position + StationAnneau.pt(c - 4.0, 0, 0.3)
	_reprise_yaw = PI + deg_to_rad(c - 4.0)
	anneau.cloisons[troncon - 1].set_open(true)
	_lampes(anneau, troncon)
	_ambiance()
	for e: Array in PLACES_ANNEAU[troncon]: _robot(e[0], anneau.position + StationAnneau.pt(e[1], e[2], 0.3), 9.0)
	if troncon == 1:
		_bastion(anneau.position + StationAnneau.pt(42.0), anneau.position + StationAnneau.pt(47.0, 0, 0.05), pp)
		announce("La cloison s’ouvre : un Bastion garde le couloir")
	else: announce("Dernier tronçon : le poste de commandement est au bout")

func _lampes(s: StationSalles, j: int) -> void:
	Sfx.at("borne", player.global_position + Vector3.UP * 3.0, 3.0, 0.6, 30.0)
	s.allume(j)

func _bastion(poste_b: Vector3, p: Vector3, vers: Vector3) -> void:
	bastion = Turret.new()
	bastion.repare = false
	bastion.poste = poste_b
	bastion.position = p
	get_parent().add_child(bastion)
	bastion._alerter(vers, 14.0)
	bastion.destroyed.connect(_bastion_detruit)

# ------------------------------------------------------------ le poste de commandement
func _terminal(i: int) -> void:
	if lus[i]: return
	lus[i] = true
	_holo_ok(_terminaux[i].h, "CHIFFRE %d\n%s" % [i + 1, code[i]])
	Sfx.ui("valide", -2.0, 0.9)
	var n := lus.count(true)
	if n < 4:
		_lampes(poste, n - 1)
		_ambiance()
		announce("Chiffre %d du code : %s. Des robots arrivent !" % [i + 1, code[i]])
	else:
		etape = CODE
		announce("Code complet : %s. Entre-le au pupitre de la porte du réacteur" % code)
	_vague(VAGUES_POSTE[n - 1])

func _code_lu() -> String:
	var t := ""
	for i in 4: t += code[i] if lus[i] else "–"
	return t

func _on_code(c: String) -> void:
	var ok := c == code
	keypad.result(ok)
	if not ok: return
	_code_ok = true
	_holo_ok(_pupitre, "RÉACTEUR\nACCÈS AUTORISÉ")
	announce("Accès autorisé : passe le sas du réacteur")

# ------------------------------------------------------------ le réacteur
func _pose_clef() -> void:
	etape = TENIR
	carrier = null
	box.visible = true
	Sfx.at("beam_charge", _berceau() + Vector3.UP, 4.0, 0.45, 25.0)
	announce("Le réacteur redémarre : empêche les robots d’approcher de la clef !")

func _tenir(dt: float) -> void:
	var c := _berceau()
	fil.rotation.x += dt * (1.0 + tenu * 0.1)
	box_light.light_energy = 2.0 + 0.8 * sin(_box_t * 7.0)
	_bloque = ennemis.any(func(b: Bot) -> bool: return b.global_position.distance_to(c) < 4.5)
	_dit_t -= dt
	if _bloque:
		if _dit_t <= 0.0:
			_dit_t = 9.0
			announce("Un robot est près de la clef : le redémarrage est arrêté !")
	else: tenu += dt
	reacteur.puissance = 0.85 * tenu / TENIR_S
	env.ambient_light_energy = lerpf(0.13, 0.28, tenu / TENIR_S)
	if _vagues < VAGUES_REACTEUR.size() and tenu >= _vagues * 18.0 + 2.0 and ennemis.size() < 5:
		_vagues += 1
		_vague(VAGUES_REACTEUR[_vagues - 1])
		for i in ennemis.size():      # le dernier sorti va droit sur la clef
			if i == ennemis.size() - 1:
				ennemis[i].traque = null
				ennemis[i].garde = c
				ennemis[i].rayon = 3.0
		if _vagues > 1: announce("Encore des robots ! Tiens bon")
	if tenu < TENIR_S: return
	etape = FIN
	_fin_t = 0.0
	Sfx.at("beam_charge", c, 6.0, 0.35, 40.0)
	create_tween().tween_property(reacteur, "puissance", 1.0, 1.4)
	for b in ennemis:      # privés d ordres, les robots rouges s arrêtent
		if b.alive: b.damage(9999, null, false)
	player.frozen = true

func _final(dt: float) -> void:      # la salle s illumine, on prend du recul
	var avant := _fin_t
	_fin_t += dt
	fil.rotation.x += dt * 12.0
	if avant < 1.4 and _fin_t >= 1.4:
		_figer()
		cam = Camera3D.new()
		cam.fov = 60.0
		add_child(cam)
		cam.make_current()
		voile.lieu("Station reprise", "Le réacteur tourne. Les robots rouges sont hors service.")
		get_tree().call_group("musique", "couper", 6.0)
	if _fin_t >= 1.4:
		var u := _fin_t - 1.4
		var c := reacteur.position + StationReacteur.centre()
		var a := 0.35 + u * 0.09
		cam.global_position = c + Vector3(sin(a) * (18.5 + u * 0.35), 3.4 + u * 0.75, cos(a) * (18.5 + u * 0.35))
		cam.look_at(c + Vector3.UP * (4.0 + u * 0.55))
	if avant < 7.0 and _fin_t >= 7.0: voile.vers(1.0, 1.3)
	if avant < 8.5 and _fin_t >= 8.5: fini.emit()

# ------------------------------------------------------------ les sas
func _sas(dt: float, pp: Vector3) -> void:
	var s := lieux[ici]
	var t := s.global_transform * s._sortie      # le sas de sortie, dans le même plan que celui d entrée
	var dedans := t.affine_inverse() * pp
	if _sas_t < 0.0:      # on attend qu il soit entré
		if player.alive and dedans.z < StationSalles.SAS + 2.6 and dedans.z > StationSalles.SAS - 5.0 and absf(dedans.x) < 4.0 and dedans.y > 0.5:
			_sas_t = 0.0
			_porte_sortie().set_open(false)
			_montre(ici + 1, true)
		return
	var avant := _sas_t
	_sas_t += dt
	if avant < 1.0 and _sas_t >= 1.0: Sfx.at("jet_vanne", pp + Vector3.UP * 2.0, 2.0, 0.8, 12.0)
	if avant < 2.0 and _sas_t >= 2.0:      # les lampes sautent : on est passé dans le lieu suivant
		voile.noir = 1.0
		voile.vers(0.0, 0.5)
		var u := lieux[ici + 1].global_transform * t.affine_inverse()
		player.global_position = u * player.global_position
		player.cam.global_position = u * player.cam.global_position
		player.yaw = wrapf(player.yaw + u.basis.get_euler().y, -PI, PI)
		player.velocity = u.basis * player.velocity
		_passe(ici + 1)
		Sfx.at("borne", player.global_position, 0.0, 0.6, 12.0)
	if avant < 3.6 and _sas_t >= 3.6: _entre()

func _entre() -> void:
	passage = false
	lieux[ici].porte_int.set_open(true)
	etape = [QUAI, USINE, ANNEAU, POSTE, REACTEUR][ici]
	voile.lieu(TITRES[ici][0], TITRES[ici][1])

func _passe(l: int) -> void:
	var avant := ici
	ici = l
	reprise = lieux[l].position + Vector3(0, StationSalles.F + 0.3, StationSalles.SAS)
	_reprise_yaw = PI
	for b in ennemis: b.queue_free()      # personne ne suit
	ennemis.clear()
	bastion = null
	_montre(avant, false)
	station.visible = false
	station.process_mode = Node.PROCESS_MODE_DISABLED
	rocket.visible = false
	rocket.process_mode = Node.PROCESS_MODE_DISABLED
	if LUNE[l] != Vector3.ZERO:
		_soleil(SOLEIL_HAUT[l])
		planet.position = lieux[l].position + (LUNE[l] as Vector3).normalized() * (PLANET_R + 1900.0)
		geante.position = lieux[l].position
		geante.placer(GEANTE[l], _sun_dir, -0.30, 5600.0, planet.position - geante.position, PLANET_R)
	_place_sonde()
	_ambiance()
	match l:
		1:
			for e: Array in PLACES_USINE: _robot(e[0], DECALE + StationSalles.at(e[1], e[2] + 0.3, e[3]), 13.0)
		2:
			for e: Array in PLACES_ANNEAU[0]: _robot(e[0], anneau.position + StationAnneau.pt(e[1], e[2], 0.3), 9.0)
			anneau.allume(0)
		3:
			for e: Array in PLACES_POSTE: _robot(e[0], poste.position + StationSalles.at(e[1], e[2] + 0.3, e[3]), 10.0)
		4:
			for e: Array in PLACES_REACTEUR: _robot(e[0], reacteur.position + StationReacteur.autour(e[1], e[2], 0.3), 9.0)

func _soleil(d: Vector3) -> void:
	_sun_dir = d.normalized()
	(get_tree().get_first_node_in_group("soleil") as DirectionalLight3D).look_at_from_position(_sun_dir, Vector3.ZERO, Vector3.UP)
	(planet.material_override as ShaderMaterial).set_shader_parameter("light_dir", _sun_dir)
	(env.sky.sky_material as ShaderMaterial).set_shader_parameter("soleil", _sun_dir)

func _ambiance() -> void:
	env.ambient_light_color = Color(0.62, 0.68, 0.80)
	var e: float = [0.2, 0.15 + 0.06 * allumes, 0.2, 0.17 + 0.06 * lus.count(true), 0.13][ici]
	create_tween().tween_property(env, "ambient_light_energy", e, 1.5)
	get_tree().create_timer(1.6, false).timeout.connect(_place_sonde)      # une fois les lampes allumées

func _generateur(i: int) -> void:
	var g := usine.generateurs[i]
	if g.has("marche"): return
	g.marche = true
	var p: Vector3 = DECALE + g.p
	Sfx.at("beam_charge", p + Vector3.UP * 1.5, 3.0, 0.5, 16.0)
	create_tween().tween_property(g.coeur, "emission_energy_multiplier", 5.0, 1.6)
	create_tween().tween_property(g.lampe, "light_energy", 4.0, 1.6)
	await get_tree().create_timer(1.4, false).timeout
	usine.allume(clampi(int((StationSalles.Z0 - g.p.z) / (StationSalles.P / 3.0)), 0, 2))
	allumes += 1
	_ambiance()
	_vague(VAGUES[allumes - 1])
	if allumes < 3:
		announce("Générateur relancé (%d sur 3) : des robots sortent des chaînes !" % allumes)
		return
	etape = BASTION
	announce("Courant rétabli ! Un Bastion arrive par la porte de l’anneau")
	_bastion(DECALE + StationSalles.at(0, 0, 57.0), DECALE + StationSalles.at(0, 0.05, StationSalles.P + 5.0), DECALE + StationSalles.at(0, 0, 50.0))
	usine.porte_nord.set_open(true)

func _bastion_detruit(by: Fighter) -> void:
	get_parent().ui.add_feed("Tu as détruit le Bastion" if by == player else "Le Bastion a explosé")
	Sfx.ui("reussite", -2.0)
	if ici != 1: return
	etape = SORTIE
	announce("La voie est libre : passe la porte et ouvre le sas de l’anneau")

# ------------------------------------------------------------ pour le HUD et les robots
func box_free() -> bool: return false

func objectives() -> Array:
	var r := " : %d robots" % ennemis.size() if ennemis.size() > 1 else (" : 1 robot" if ennemis.size() else "")
	match ici:
		0: return [["Nettoyer le quai" + r, etape > QUAI], ["Entrer dans la station par le sas", false]]
		1: return [
			["Relancer les générateurs : %d sur 3" % allumes, etape > USINE],
			["Détruire le Bastion", etape > BASTION],
			["Ouvrir le sas de l’anneau", false]]
		2: return [
			["Libérer le premier tronçon" + r, troncon > 0],
			["Détruire le Bastion" + (" et ses robots" if ennemis.size() else ""), troncon > 1],
			["Libérer le dernier tronçon" + r, troncon > 2],
			["Ouvrir le sas du poste de commandement", false]]
		3: return [
			["Lire les terminaux — code : " + _code_lu(), etape > POSTE],
			["Entrer le code au pupitre : " + code, _code_ok],
			["Ouvrir le sas du réacteur", false]]
	return [
		["Poser la clef dans le berceau du réacteur", etape > REACTEUR],
		["Redémarrage arrêté : chasse le robot de la clef" if _bloque else "Défendre la clef : réacteur à %d %%" % int(100.0 * tenu / TENIR_S), etape > TENIR]]

func markers() -> Array: return []

func _robots_restants(w: Array) -> void:
	if ennemis.size() <= 2:
		for b in ennemis: w.append([b.global_position + Vector3.UP, Ui.ROUGE, "Robot"])

func waypoints() -> Array:
	var w := []
	if passage: return w
	if _ouvert():
		w.append([_porte_sortie().global_position + Vector3.UP, Ui.ORANGE, "Sas"])
		return w
	if bastion and is_instance_valid(bastion) and bastion.alive: w.append([bastion.global_position + Vector3.UP * 2.0, Ui.ROUGE, "Bastion"])
	match etape:
		QUAI, ANNEAU: _robots_restants(w)
		USINE:
			for g in usine.generateurs:
				if not g.has("marche"): w.append([DECALE + (g.p as Vector3) + Vector3.UP, Ui.ORANGE, "Générateur"])
		POSTE:
			for i in 4:
				if not lus[i]: w.append([_terminaux[i].p + Vector3.UP, Ui.ORANGE, "Terminal %d" % (i + 1)])
		CODE: w.append([_pupitre_pt + Vector3.UP, Ui.ORANGE, "Pupitre"])
		REACTEUR: w.append([_berceau() + Vector3.UP, Ui.ORANGE, "Berceau"])
		TENIR: w.append([_berceau() + Vector3.UP * 1.5, Ui.ROUGE if _bloque else Ui.ORANGE, "Clef"])
	return w
