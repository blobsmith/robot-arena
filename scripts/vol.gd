class_name Vol
extends Node3D
# Mission 3 (scenes/vol.tscn) : on décolle du hangar de la station (Decollage), on traverse le champ d astéroïdes, puis trois
# vagues : deux de chasseurs rouges, puis le croiseur Ravager (VolCroiseur). Vaisseaux : VolJoueur, VolEnnemi. Rochers : ChampAsteroides. Écran : HudVol.
# Tests : --shot=image.png --secs=N, --vague=1|2|3 pour commencer à une vague, --direct sans le décollage.

const DEPART := Vector3(60, 90, -520)
const MILIEU := Vector3(0, 40, -2700)       # centre de la zone de vol
const LIMITE := 3700.0
const VAGUES := [["lame", "lame"], ["griffe", "griffe", "lame", "delta"], []]      # la dernière : le croiseur
const TITRES := ["Deux Lames en approche", "Les Griffes virent très court, le Delta a de gros canons", "Un croiseur Ravager barre la route, au-dessus du champ"]
const LUNE_R := 16000.0
static var assiste := true       # essais : false coupe l aide au pilotage

var args := {}
var joueur: VolJoueur
var ennemis: Array[Vaisseau] = []       # chasseurs, et pièces du croiseur que l on peut viser
var croiseur: VolCroiseur
var champ: ChampAsteroides
var balles: VolBalles
var missiles: VolMissiles
var station: StationOrbitale
var geante: Geante
var hud: HudVol
var hangar: HangarVol
var depart: Decollage            # tant qu on n a pas les commandes
var _poussiere_mi: MultiMeshInstance3D
var cam: Camera3D
var env: Environment
var layer: CanvasLayer
var vague := -1                  # -1 : on rejoint le champ
var repere := ChampAsteroides.CENTRE + Vector3(0, 60, 1750)
var abattus := 0
var rochers := 0
var temps := 0.0
var hors := 0.0                  # secondes passées hors de la zone
var _cam_b := Basis.IDENTITY
var _entre := 0.0
var _fini := false
var _poussiere: ShaderMaterial
var _friture: ShaderMaterial
var _souffle: AudioStreamPlayer
var _tireurs := {}
var _musique := AudioStreamSynchronized.new()
var _combat := 0.0
var _sun := Vector3.ZERO
var soleil: DirectionalLight3D

func _ready() -> void:
	get_tree().paused = false
	for a in OS.get_cmdline_user_args():
		var kv := a.trim_prefix("--").split("=", true, 1)
		args[kv[0]] = kv[1] if kv.size() > 1 else ""
	_decor()
	Settings.apply_quality()
	champ = ChampAsteroides.new()
	add_child(champ)
	champ.semer(DEPART)
	for g: String in ChasseurModele.GENRES: ChasseurModele.maillage(g)      # prêts d avance : aucune saccade en plein vol
	VolCroiseur.prepare()
	balles = VolBalles.new()
	balles.vol = self
	add_child(balles)
	missiles = VolMissiles.new()
	missiles.vol = self
	add_child(missiles)
	joueur = VolJoueur.new()
	joueur.vol = self
	joueur.position = DEPART
	joueur.detruit.connect(_joueur_perdu)
	add_child(joueur)
	cam = Camera3D.new()
	cam.far = 60000.0
	cam.near = 0.4
	cam.fov = 68.0
	add_child(cam)
	cam.make_current()
	_cam_b = joueur.global_basis
	_ecran()
	_son()
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	if args.has("vague") or args.has("direct"): hangar.eteint()
	else:
		depart = Decollage.new(self, hangar)
		hud.visible = false
		_poussiere_mi.visible = false
		depart.parti.connect(_aux_commandes)
		add_child(depart)
	if depart == null: hud.annonce("Rejoins le champ d'astéroïdes", "Suis le repère orange")
	VolCroiseur.rodage(self)
	if args.has("vague"):
		joueur.revient(Transform3D(Basis.IDENTITY, repere))
		vague = int(args["vague"]) - 2
		_vague_suivante()

# ------------------------------------------------------------ décor
func _decor() -> void:
	var d := Mars.environment(self)
	env = d.env
	_sun = Arrimage.SOLEIL.normalized()
	var sun: DirectionalLight3D = d.sun
	soleil = sun
	sun.look_at_from_position(_sun, Vector3.ZERO, Vector3.UP)
	sun.light_energy = 3.2
	sun.light_color = Color("fff6ea")
	BuildingSkin._make_noise()
	var sky := Sky.new()
	var skm := ShaderMaterial.new()
	skm.shader = load("res://shaders/stars.gdshader")
	skm.set_shader_parameter("soleil", _sun)
	skm.set_shader_parameter("bruit", BuildingSkin._noise)
	sky.sky_material = skm
	env.sky = sky
	env.fog_enabled = false
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.60, 0.62, 0.70)
	env.ambient_light_energy = 0.20
	# la Lune, très grande et loin derrière : on ne peut pas l atteindre
	var pm := ShaderMaterial.new()
	pm.shader = load("res://shaders/planet.gdshader")
	pm.set_shader_parameter("light_dir", _sun)
	pm.set_shader_parameter("grey", 1.0)
	pm.set_shader_parameter("couleur", load("res://assets/espace/lune_couleur.webp"))
	pm.set_shader_parameter("relief", load("res://assets/espace/lune_relief.webp"))
	pm.set_shader_parameter("roche", load(Mars.SOL_LUNE + "rocaille_couleur.webp"))
	pm.set_shader_parameter("roche_relief", load(Mars.SOL_LUNE + "rocaille_relief.webp"))
	pm.set_shader_parameter("bruit", BuildingSkin._noise)
	var sm := SphereMesh.new()
	sm.radius = LUNE_R
	sm.height = LUNE_R * 2.0
	sm.radial_segments = 256
	sm.rings = 128
	var lune := MeshInstance3D.new()
	lune.mesh = sm
	lune.material_override = pm
	lune.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	lune.position = Vector3(-0.42, -0.86, -0.30).normalized() * (LUNE_R + 6500.0)
	lune.rotation = Vector3(1.0, 0.4, 0.35)
	add_child(lune)
	station = StationOrbitale.new()
	station.batir()
	add_child(station)
	station.solidifie(Vector3.ZERO, 500.0)
	hangar = HangarVol.new()
	hangar.position = HangarVol.ICI
	add_child(hangar)
	geante = Geante.new()
	add_child(geante)
	geante.placer(Vector3(0.10, 0.20, -1.0), _sun, -0.30, 14000.0)
	# poussière qui file
	var q := QuadMesh.new()
	q.size = Vector2(1, 1)
	_poussiere = ShaderMaterial.new()
	_poussiere.shader = load("res://shaders/poussiere_vol.gdshader")
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = q
	mm.instance_count = 420
	for i in mm.instance_count: mm.set_instance_transform(i, Transform3D(Basis.IDENTITY, Vector3(randf(), randf(), randf()) * 130.0))
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.material_override = _poussiere
	mi.custom_aabb = AABB(Vector3.ONE * -20000, Vector3.ONE * 40000)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	_poussiere_mi = mi

func _aux_commandes() -> void:
	depart = null
	hud.visible = true
	_poussiere_mi.visible = true
	hud.annonce("Rejoins le champ d'astéroïdes", "Suis le repère orange")

func _ecran() -> void:
	layer = CanvasLayer.new()
	add_child(layer)
	var f := ColorRect.new()
	f.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	f.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_friture = ShaderMaterial.new()
	_friture.shader = load("res://shaders/signal.gdshader")
	f.material = _friture
	f.visible = false
	layer.add_child(f)
	hud = HudVol.new()
	hud.vol = self
	layer.add_child(hud)

func _son() -> void:
	_souffle = AudioStreamPlayer.new()
	_souffle.stream = SignalPerdu._friture()
	_souffle.bus = "Interface"
	add_child(_souffle)
	_musique.stream_count = 2
	_musique.set_sync_stream(0, Sfx.lib["musique_calme"][0])
	_musique.set_sync_stream(1, Sfx.lib["musique_combat"][0])
	_musique.set_sync_stream_volume(1, -60.0)
	var m := AudioStreamPlayer.new()
	m.stream = _musique
	m.bus = "Ambiance"
	m.volume_db = 2.0
	add_child(m)
	m.play()

# ------------------------------------------------------------ déroulement
func _physics_process(dt: float) -> void:
	if _fini or depart: return
	if joueur.vivant: temps += dt
	if vague == -1 and joueur.global_position.distance_to(repere) < 260.0: _vague_suivante()
	elif vague >= 0 and vague < VAGUES.size() and ennemis.is_empty() and (croiseur == null or croiseur.etat == VolCroiseur.FINI) and _entre <= 0.0 and joueur.vivant:
		_entre = 4.0
		if vague == VAGUES.size() - 1: hud.annonce("Secteur dégagé", "Cap sur la base ennemie")
		else:
			hud.annonce("Vague %d repoussée" % (vague + 1), "Ton chasseur est réparé, les missiles sont rechargés")
			joueur.coque = joueur.coque_max
			joueur.missiles = VolJoueur.MISSILES
		Sfx.ui("valide", 0.0, 0.7)
	if _entre > 0.0:
		_entre -= dt
		if _entre <= 0.0:
			if vague == VAGUES.size() - 1: _gagne()
			else: _vague_suivante()
	_bord(dt)

func _vague_suivante() -> void:
	vague += 1
	var l: Array = VAGUES[vague].duplicate()
	if Settings.difficulty == 2 and l.size(): l.append("lame")
	hud.annonce("Vague %d sur %d" % [vague + 1, VAGUES.size()], TITRES[vague])
	Sfx.ui("alarm", -8.0, 0.6)
	if l.is_empty():
		croiseur = VolCroiseur.new(self)
		add_child(croiseur)
		return
	# ils arrivent de devant, du côté du milieu du champ
	var a := (MILIEU + Vector3(0, 0, -300) - joueur.global_position)
	a = (a.normalized() + joueur.avant() * 0.6).normalized()
	for i in l.size():
		var x := a.cross(Vector3.UP).normalized()
		var p := joueur.global_position + a * (1050.0 + i * 60.0) + x * (i - (l.size() - 1) / 2.0) * 110.0 + Vector3.UP * (30.0 + 40.0 * (i % 2))
		for essai in 40:
			if champ.touche(p, 40.0) < 0: break
			p += Vector3(randf_range(-60, 60), randf_range(-40, 60), randf_range(-60, 60))
		chasseur(l[i], Transform3D(Basis.looking_at(joueur.global_position - p), p))

func chasseur(g: String, t: Transform3D) -> VolEnnemi:
	var e := VolEnnemi.new(g)
	e.vol = self
	e.transform = t
	e.detruit.connect(_ennemi_perdu)
	add_child(e)
	ennemis.append(e)
	return e

func _ennemi_perdu(v: Vaisseau, par: Vaisseau) -> void:
	ennemis.erase(v)
	_tireurs.erase(v)
	abattus += 1
	hud.detruit_un(v.nom, par == joueur)
	get_tree().create_timer(0.1, false).timeout.connect(v.queue_free)

func _joueur_perdu(_v: Vaisseau, par: Vaisseau) -> void:
	hud.annonce("Détruit" + (" par " + par.nom if par else ""), "Un nouveau chasseur arrive")
	joueur.secousse = 1.0
	await get_tree().create_timer(3.2, false).timeout
	if _fini: return
	balles.vide()
	missiles.vide()
	hors = 0.0
	var p := repere if vague >= 0 else DEPART
	var vers := MILIEU
	if croiseur and croiseur.etat < VolCroiseur.FINI:      # on revient en vue du croiseur
		vers = croiseur.centre()
		p = vers + ((p - vers) * Vector3(1, 0, 1)).normalized() * 1000.0 + Vector3(0, 60, 0)
	joueur.revient(Transform3D(Basis.looking_at(vers - p), p))
	_cam_b = joueur.global_basis

# jamais plus de quelques ennemis qui tirent en même temps
func peut_tirer(e: Vaisseau) -> bool:
	for k in _tireurs.keys():
		_tireurs[k] -= 1
		if _tireurs[k] <= 0 or not is_instance_valid(k): _tireurs.erase(k)
	if not _tireurs.has(e) and _tireurs.size() >= mini(Settings.diff(Settings.MAX_BOTS_ON_PLAYER) as int, 3): return false
	_tireurs[e] = 40
	return true

func a_touche(v: Vaisseau, _deg: float) -> void:
	hud.touche(not v.vivant)
	Sfx.ui("hitmarker", -2.0, 0.7)

func alerte(par: Vaisseau) -> void: hud.alerte(par.global_position)
func rocher_detruit() -> void: rochers += 1

# la station est solide : on la heurte vraiment
func contre_station(v: Vaisseau, dt: float) -> float:
	if v.global_position.length() > 620.0: return 0.0
	var d := v.vel.normalized()
	var q := PhysicsRayQueryParameters3D.create(v.global_position - d * 4.0, v.global_position + d * (v.rayon + 3.0) + v.vel * dt, 1)
	q.hit_back_faces = true
	var r := get_world_3d().direct_space_state.intersect_ray(q)
	if r.is_empty(): return 0.0
	var n: Vector3 = r.normal
	if n.dot(d) > 0.0: n = -n
	var fort := maxf(-v.vel.dot(n), 12.0)
	v.vel -= n * v.vel.dot(n) * 1.6
	v.global_position = r.position + n * (v.rayon + 3.5)
	return fort

func debris(p: Vector3, v: Vector3, genre: String) -> void:
	for i in 9:
		var m := MeshInstance3D.new()
		var b: PrimitiveMesh = PrismMesh.new() if i % 2 else BoxMesh.new()
		b.set("size", Vector3(randf_range(0.5, 2.6), randf_range(0.08, 0.35), randf_range(0.8, 3.2)))
		m.mesh = b
		m.material_override = ChasseurModele.mat("coque" if i % 3 else "meca", genre == "nous")
		add_child(m)
		m.global_position = p
		m.rotation = Vector3(randf(), randf(), randf()) * TAU
		var tw := m.create_tween().set_parallel()
		var va := v * 0.5 + Vector3(randfn(0, 1), randfn(0, 1), randfn(0, 1)) * 26.0
		tw.tween_property(m, "global_position", p + va * 2.6, 2.6)
		tw.tween_property(m, "rotation", m.rotation + Vector3(randf_range(-9, 9), randf_range(-9, 9), 0), 2.6)
		tw.tween_property(m, "scale", Vector3.ONE * 0.01, 0.6).set_delay(2.0)
		tw.chain().tween_callback(m.queue_free)

# trop loin : l image grésille, puis on perd le signal
func _bord(dt: float) -> void:
	var d := joueur.global_position.distance_to(MILIEU)
	var f := clampf((d - LIMITE * 0.93) / (LIMITE * 0.07), 0.0, 1.0) if joueur.vivant else 0.0
	hors = hors + dt if d > LIMITE and joueur.vivant else 0.0
	f += 0.9 * clampf(hors / 6.0, 0.0, 1.0)
	_friture.set_shader_parameter("force", f)
	(layer.get_child(0) as ColorRect).visible = f > 0.01
	if f > 0.01 and not _souffle.playing: _souffle.play()
	elif f <= 0.01 and _souffle.playing: _souffle.stop()
	_souffle.volume_db = linear_to_db(maxf(f, 0.001)) - 14.0
	if hors > 6.0:
		joueur.bouclier = 0.0
		joueur.blesse(9999.0, null)

func _gagne() -> void:
	_fini = true
	var l := CanvasLayer.new()
	l.layer = 30
	l.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(l)
	get_tree().paused = true
	layer.visible = false
	var m := FinVol.new()
	m.vol = self
	l.add_child(m)
	m.rejouer.connect(func() -> void:
		Settings.set_mission(3)      # la mission suivante : la base ennemie
		get_tree().paused = false
		_vers_base())
	m.to_menu.connect(_au_menu)

# le chargement fige l image quelques secondes : on l annonce
func _vers_base() -> void:
	var l := CanvasLayer.new()
	l.layer = 40
	get_tree().root.add_child(l)
	var c := (load("res://scripts/main.gd") as GDScript).get_script_constant_map()["_Attente"].new() as Control
	c.titre = "Base ennemie"
	c.sous = "Approche de l’astéroïde"
	l.add_child(c)
	for i in 3: await get_tree().process_frame
	get_tree().change_scene_to_file("res://scenes/base.tscn")
	l.queue_free()

func _au_menu() -> void:
	Settings.rejouer = false
	get_tree().paused = false
	get_tree().change_scene_to_file("res://scenes/main.tscn")

# ------------------------------------------------------------ caméra, musique
func _process(dt: float) -> void:
	var k := 1.0 - exp(-dt * 6.5)
	if joueur.vivant:
		_cam_b = _cam_b.slerp(joueur.global_basis, k).orthonormalized()
		var recul := 21.0 + clampf((joueur.vit - 115.0) / 115.0, -0.4, 1.0) * 5.0
		var p := joueur.global_position + _cam_b * Vector3(0, 5.6, recul)
		var i := champ.touche(p, 1.2)      # jamais dans un rocher
		if i >= 0: p += champ.normale(i, p) * (1.4 - champ.distance(i, p))
		if croiseur: p = croiseur.libre(joueur.global_position, p)
		cam.global_transform = Transform3D(_cam_b * Basis(Vector3.RIGHT, -0.10), p)
	var s := joueur.secousse
	if s > 0.0: cam.global_transform = cam.global_transform.rotated_local(Vector3.FORWARD, randf_range(-1, 1) * 0.020 * s).translated_local(Vector3(randf_range(-1, 1), randf_range(-1, 1), 0) * 0.42 * s)
	cam.fov = lerpf(cam.fov, 68.0 + 15.0 * clampf((joueur.vit - 115.0) / 115.0, 0.0, 1.0), 1.0 - exp(-dt * 4.0))
	geante.global_position = cam.global_position
	_poussiere.set_shader_parameter("vit", joueur.vel if joueur.vivant else Vector3.ZERO)
	_combat = move_toward(_combat, 1.0 if ennemis.size() else 0.0, dt / 3.0)
	_musique.set_sync_stream_volume(1, 1.0 + linear_to_db(maxf(_combat, 0.002)))
	if args.has("shot") and Time.get_ticks_msec() / 1000.0 >= float(args.get("secs", "8")):
		get_viewport().get_texture().get_image().save_png(args["shot"])
		get_tree().quit()

# ------------------------------------------------------------ pause
func _unhandled_input(e: InputEvent) -> void:
	if not e.is_action_pressed("pause") or get_tree().paused or _fini: return
	get_viewport().set_input_as_handled()
	var l := CanvasLayer.new()
	l.layer = 30
	l.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(l)
	get_tree().paused = true
	layer.visible = false
	var m := PauseMenu.new()
	m.aides = HudVol.AIDES
	l.add_child(m)
	m.resumed.connect(func() -> void:
		l.queue_free()
		layer.visible = true
		joueur._tient = true
		if depart: depart.lache = false
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		get_tree().paused = false)
	m.to_menu.connect(_au_menu)
