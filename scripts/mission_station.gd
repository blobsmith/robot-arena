class_name MissionStation
extends Endgame
# Mission 2, première partie : la station ne répond plus, les robots rouges l occupent.
#   1. la navette est posée au quai : le joueur en descend avec la boîte et nettoie le quai
#   2. par le sas, il entre dans l usine plongée dans le noir
#   3. il relance trois générateurs : à chaque fois un tiers du hall se rallume et une vague sort des chaînes
#   4. un Bastion garde la porte de l anneau ; derrière, la suite (à venir)
# Le quai est à l origine, l usine 110 m plus loin : le passage de l un à l autre se fait dans le sas, portes fermées.

signal fini

const DECALE := Vector3(110, 0, 0)
const PLACES_QUAI := [["soldat", -15.0, -12.0], ["eclaireur", 11.0, -24.0], ["commando", 19.0, -9.0], ["soldat", -8.0, -27.0]]
const PLACES_USINE := [["soldat", -12.5, 0.0, 30.0], ["r07", 0.5, 0.0, 33.0], ["tireur", 0.0, StationSalles.Y1, 31.0], ["commando", 21.2, StationSalles.Y1, 34.0], ["eclaireur", 12.0, 0.0, 30.0]]
const VAGUES := [["eclaireur", "soldat", "soldat"], ["commando", "soldat", "fleau"], ["fleau", "r07", "commando"]]
const DESCENTE := 5.4

enum {ARRIVEE, QUAI, OUVERT, SAS, USINE, BASTION, SORTIE, FIN}
var etape := ARRIVEE
var env: Environment
var station: StationOrbitale
var quai: StationSalles
var usine: StationSalles
var ennemis: Array[Bot] = []
var bastion: Turret = null
var allumes := 0
var reprise := Vector3.ZERO      # où l on réapparaît
var voile: Voile
var _sonde: ReflectionProbe
var _sas_t := 0.0
var _arr_t := 0.0
var _choisi := -1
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
	keypad = Keypad.new()      # non utilisé ici, mais attendu par la classe mère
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
	_sonde = ReflectionProbe.new()      # les tôles reflètent le hall et non les étoiles
	_sonde.size = Vector3(StationSalles.L * 2 + 1.0, StationSalles.H + 1.0, StationSalles.P + 1.0)
	_sonde.interior = true
	_sonde.box_projection = true
	_sonde.ambient_mode = ReflectionProbe.AMBIENT_DISABLED
	_sonde.position = StationSalles.at(0, StationSalles.H / 2, StationSalles.P / 2)
	_sonde.max_distance = 90.0
	usine.add_child(_sonde)
	_navigue(quai, [rocket_body], AABB(Vector3(-37, -1, -46), Vector3(74, 9, 84)))
	_navigue(usine, [], AABB(Vector3(-25, 0, -122), Vector3(50, 9.5, 86)))
	usine.visible = false
	carrier = player
	took = true
	_arrivee()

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

# ------------------------------------------------------------ arrivée : l ascenseur le dépose sur le quai
func _arrivee() -> void:
	ascenseur.bas = 0.0
	ascenseur.lumiere(true, 0.1)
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
	var avant := _arr_t
	_arr_t += dt
	if avant < 0.8 and _arr_t >= 0.8: ascenseur.va(1.0, DESCENTE - 0.8)
	player.global_position = ascenseur.sol()
	player.visible = player.global_position.y < Ascenseur.VENTRE - 0.6
	player.air_t = 0.0
	player.spd = 0.0
	var y := player.global_position.y
	cam.global_position = Vector3(-4.6 + _arr_t * 0.35, 1.3 + y * 0.10, -10.5 + _arr_t * 0.3)
	cam.look_at(Vector3(0, 1.8 + y * 0.9, 0))
	voile.passer = true
	if _arr_t > DESCENTE + 0.5 or (_arr_t > 0.6 and Input.is_action_just_pressed("jump")):
		if ascenseur._tw: ascenseur._tw.kill()
		ascenseur.bas = 1.0
		player.global_position = ascenseur.sol() + Vector3.UP * 0.1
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

func _vague(l: Array) -> void:      # ils sortent des deux volets du fond et marchent vers le joueur
	for v in usine.volets: v.set_open(true)
	for i in l.size():
		var x: float = StationSalles.VOLETS[i % 2]
		var b := _robot(l[i], DECALE + StationSalles.at(x, 0.2, StationSalles.P + 3.0 + (i / 2) * 2.6), 10.0)
		b.yaw = 0.0
		b.traque = player

func _ferme_volets() -> void:
	for v in usine.volets:
		if v.is_open and not ennemis.any(func(b: Bot) -> bool: return b.alive and b.global_position.distance_to(v.global_position + Vector3(0, 0, -4)) < 6.5) \
			and player.global_position.distance_to(v.global_position + Vector3(0, 0, -4)) > 6.5: v.set_open(false)

# ------------------------------------------------------------ déroulement
func _process(dt: float) -> void:
	if etape == ARRIVEE:
		player.has_box = true
		_descend(dt)
		return
	_box_t += dt
	ennemis = ennemis.filter(func(b: Variant) -> bool: return is_instance_valid(b) and (b as Bot).alive)
	for n in get_tree().get_nodes_in_group("fighters"):
		var f := n as Fighter
		f.has_box = f == player
		if f.alive and f.global_position.y < -14.0:      # tombé dans le vide
			f.last_cause = "vide"
			f.sh = 0
			f.damage(9999, null, false)
	prompt = ""
	_use = ""
	var pp := player.global_position
	match etape:
		QUAI:
			if ennemis.is_empty():
				etape = OUVERT
				announce("Le quai est à toi : ouvre le sas")
		OUVERT:
			if pp.distance_to(quai.porte_ext.global_position) < 3.4 and player.alive:
				prompt = "ouvrir le sas"
				_use = "sas"
		SAS: _sas(dt, pp)
		USINE:
			if Engine.get_process_frames() % 20 == 0: _ferme_volets()
			_choisi = -1
			for i in 3:
				var g := usine.generateurs[i]
				if not g.has("marche") and player.alive and pp.distance_to(DECALE + (g.p as Vector3)) < 3.4:
					prompt = "relancer le générateur"
					_use = "gen"
					_choisi = i
		BASTION:
			if Engine.get_process_frames() % 20 == 0: _ferme_volets()
		SORTIE:
			if player.alive and pp.z < StationSalles.Z0 - StationSalles.P - 4.0 and absf(pp.x - DECALE.x) < 4.0:
				etape = FIN
				_figer()
				voile.vers(1.0, 1.2)
				get_tree().create_timer(1.4, false).timeout.connect(func() -> void: fini.emit())
	if player.frozen or not player.alive: prompt = ""

func use() -> void:
	match _use:
		"sas":
			etape = SAS
			_sas_t = -1.0
			quai.porte_ext.set_open(true)
		"gen": _generateur(_choisi)
	prompt = ""

func _sas(dt: float, pp: Vector3) -> void:
	if _sas_t < 0.0:      # on attend qu il soit entré
		if player.alive and pp.z < StationSalles.SAS + 2.6 and absf(pp.x) < 4.0 and pp.y > 0.5:
			_sas_t = 0.0
			quai.porte_ext.set_open(false)
		return
	var avant := _sas_t
	_sas_t += dt
	if avant < 1.0 and _sas_t >= 1.0: Sfx.at("jet_vanne", pp + Vector3.UP * 2.0, 2.0, 0.8, 12.0)
	if avant < 2.0 and _sas_t >= 2.0:      # les lampes sautent : on est passé dans l usine
		voile.noir = 1.0
		voile.vers(0.0, 0.5)
		Sfx.at("borne", pp, 0.0, 0.6, 12.0)
		_passe()
	if avant < 3.6 and _sas_t >= 3.6:
		usine.porte_int.set_open(true)
		etape = USINE
		voile.lieu("Usine de robots", "Plus de courant. Relance les trois générateurs.")

func _passe() -> void:
	player.global_position += DECALE
	player.cam.global_position += DECALE
	reprise = DECALE + Vector3(0, StationSalles.F + 0.3, StationSalles.SAS)
	usine.visible = true
	quai.visible = false
	quai.process_mode = Node.PROCESS_MODE_DISABLED
	station.visible = false
	station.process_mode = Node.PROCESS_MODE_DISABLED
	rocket.visible = false
	_ambiance()
	for e: Array in PLACES_USINE: _robot(e[0], DECALE + StationSalles.at(e[1], e[2] + 0.3, e[3]), 13.0)

func _ambiance() -> void:
	env.ambient_light_color = Color(0.62, 0.68, 0.80)
	create_tween().tween_property(env, "ambient_light_energy", 0.15 + 0.06 * allumes, 1.5)
	get_tree().create_timer(1.6, false).timeout.connect(func() -> void: _sonde.position.y += 0.01)      # la sonde se refait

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
	bastion = Turret.new()
	bastion.repare = false
	bastion.poste = DECALE + StationSalles.at(0, 0, 57.0)
	bastion.position = DECALE + StationSalles.at(0, 0.05, StationSalles.P + 5.0)
	get_parent().add_child(bastion)
	bastion._alerter(DECALE + StationSalles.at(0, 0, 50.0), 14.0)
	bastion.destroyed.connect(_bastion_detruit)
	usine.porte_nord.set_open(true)

func _bastion_detruit(by: Fighter) -> void:
	get_parent().ui.add_feed("Tu as détruit le Bastion" if by == player else "Le Bastion a explosé")
	etape = SORTIE
	announce("La voie est libre : passe la porte de l’anneau")
	Sfx.ui("reussite", -2.0)

# ------------------------------------------------------------ pour le HUD et les robots
func box_free() -> bool: return false

func objectives() -> Array:
	return [
		["Nettoyer le quai" + (" : %d robots" % ennemis.size() if ennemis.size() > 1 else (" : 1 robot" if ennemis.size() else "")), etape > QUAI],
		["Entrer dans la station par le sas", etape > SAS],
		["Relancer les générateurs : %d sur 3" % allumes, etape > USINE],
		["Détruire le Bastion", etape > BASTION],
		["Passer la porte de l’anneau", etape > SORTIE]]

func markers() -> Array: return []

func waypoints() -> Array:
	var w := []
	match etape:
		QUAI:
			if ennemis.size() <= 2:
				for b in ennemis: w.append([b.global_position + Vector3.UP, Ui.ROUGE, "Robot"])
		OUVERT, SAS: w.append([quai.porte_ext.global_position + Vector3.UP, Ui.ORANGE, "Sas"])
		USINE:
			for g in usine.generateurs:
				if not g.has("marche"): w.append([DECALE + (g.p as Vector3) + Vector3.UP, Ui.ORANGE, "Générateur"])
		BASTION: w.append([bastion.global_position + Vector3.UP * 2.0, Ui.ROUGE, "Bastion"])
		SORTIE: w.append([DECALE + StationSalles.at(0, 1.5, StationSalles.P + 2.0), Ui.ORANGE, "Anneau"])
	return w
