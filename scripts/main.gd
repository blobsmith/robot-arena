extends Node3D
# Scène principale (étape 1 du portage) : un terrain d'essai, le ciel, le soleil et le joueur.
# Options de test en ligne de commande (après « -- ») :
#   --shot=chemin.png  capture d'écran puis fermeture   --frames=N  nombre d'images avant la capture
#   --move=x,y         le joueur se déplace tout seul (y = avant, x = côté)   --yaw=a  --pitch=p
#   --fire  tir continu   --aim  visée   --slot=n  emplacement d'arme

var player: Player
var ui: Control
var args := {}
var frame := 0
var mars: Mars
var cur_zone := ""
var env: Dictionary
var cold: Cold
var modules: Array[SpawnModule] = []
var duel: Duel = null      # mode élimination (null : mission)

func gy(x: float, z: float) -> float:
	return mars.ground_y(x, z) if mars else 0.0

# tout objet ajouté à la partie reçoit la lumière de la même façon (une image plus tard : sa matière est alors posée)
func _star_lit(n: Node) -> void:
	if n is GeometryInstance3D and n.get_viewport() == get_viewport(): Mars.star_lit.call_deferred(n.get_instance_id())

func _ready() -> void:
	process_priority = 100
	for a in OS.get_cmdline_user_args():
		var kv := a.trim_prefix("--").split("=", true, 1)
		args[kv[0]] = kv[1] if kv.size() > 1 else ""
	if args.has("test"):
		_environment()
		_test_ground()
	else:
		if Mars.lune(): get_tree().node_added.connect(_star_lit)
		env = Mars.environment(self)
		mars = Mars.new()
		add_child(mars)
		add_child(Zones.new(mars))
		if not args.has("nobots"): _make_modules()
		Settings.apply_quality()
	player = Player.new()
	var dep := Mars.base(0, 34) if mars else Vector2(0, 34)      # devant la forteresse
	player.position = Vector3(dep.x, gy(dep.x, dep.y) + 0.2, dep.y)
	add_child(player)
	player.add_to_group("player")
	# droïdes d entretien qui se promènent dans la base
	if mars:
		for dp in [Mars.base(-8, 28), Mars.base(-20, -24), Mars.base(6, 33)]:
			var dr := Droid.new()
			dr.position = Vector3(dp.x, gy(dp.x, dp.y) + 0.2, dp.y)
			dr.add_to_group("droid")
			add_child(dr)
	# inventaire d'entraînement, munitions illimitées
	# une seule arme au départ (celle du robot choisi), munitions illimitées ; on en ramasse une 2e
	for k: String in Weapons.TYPES: ArmeModele.maillages(k)      # construites ici pour ne pas saccader en pleine partie
	player.give_start()
	if args.has("gun"):   # test : --gun=laser met cette arme en 2e place
		player.take_weapon(Weapons.new_weapon(args["gun"], 3))
	if args.has("slot"): player.slot = int(args["slot"])
	if args.has("cam"):
		var c: PackedStringArray = args["cam"].split(",")
		player.debug_cam = Vector3(float(c[0]), float(c[1]), float(c[2]))
	if args.has("pos"):
		var p: PackedStringArray = args["pos"].split(",")
		player.position = Vector3(float(p[0]), gy(float(p[0]), float(p[1])) + 0.3, float(p[1]))
	if modules.size() and not args.has("pos") and not args.has("lineup"): _spawn_in(player, START_WAIT)
	player.auto_fire = args.has("fire")
	player.auto_ecran = args.has("ecran")
	if args.has("drop"):
		player.position = Vector3(10, float(args["drop"]), 10)
	player.auto_aim = args.has("aim")
	# cibles d entraînement (seulement sans robots ennemis : --nobots, ou l ancien terrain --test)
	var n_dummies := 6 if (args.has("nobots") or not mars) else 0
	for i in n_dummies:
		var d := Fighter.new()
		d.set_script(load("res://scripts/dummy.gd"))
		var a := -0.9 + i * 0.36
		var dist := 12.0 + (i % 3) * 8.0
		var dz := cos(a) * dist + (34.0 if mars else 0.0)
		d.position = Vector3(sin(a) * dist, gy(sin(a) * dist, dz) + 0.3, dz)
		d.yaw = a + PI
		d.fname = "Cible " + str(i + 1)
		add_child(d)
		d.init_inv([Weapons.new_weapon("ar", 0)], {}, true)
		d.died.connect(func(by): ui.add_feed((by.fname + " a détruit " if by else "") + d.fname))
	# robots ennemis : 4 types, réapparaissent loin du joueur après leur destruction (en attendant le vrai battle royale)
	if mars and not args.has("nobots"):
		var kinds := ["eclaireur", "soldat", "tireur", "colosse", "commando", "r07", "fleau", "tireur"]      # les équipes de Duel piochent dedans
		if args.has("kinds"): kinds = Array(args["kinds"].split(","))   # test : --kinds=commando
		for i in int(args.get("bots", "8")):
			var b := Bot.new()
			b.kind = kinds[i % kinds.size()]
			b.position = _far_spot()
			add_child(b)
			if modules.size() and not args.has("near"): _spawn_in(b, START_WAIT)
			b.died.connect(_on_bot_died.bind(b))
	player.died.connect(_on_player_died)
	Net.partie_recue.connect(_on_partie)
	Net.perdu.connect(_on_perdu)
	# Bastions : robots tourelles qui gardent un poste
	if mars and not args.has("nobots") and not args.has("noturrets"):
		for tp: Vector2 in TURRETS.slice(0, int(args.get("turrets", str(TURRETS.size())))):
			var tu := Turret.new()
			tu.position = Vector3(tp.x, gy(tp.x, tp.y) - 0.05, tp.y)
			add_child(tu)
			if args.has("killturret"):   # test : détruit la tourelle au bout de N s
				get_tree().create_timer(float(args["killturret"])).timeout.connect(func() -> void: tu.hurt(999, null))
			tu.destroyed.connect(func(by: Fighter) -> void:
				print("FEED ", (by.fname if by else "-"), " -> tourelle")
				ui.add_feed("Tu as détruit un Bastion" if by == player else ((by.fname + " a détruit un Bastion") if by else "Un Bastion a explosé")))
	# drones de combat volants : chacun a sa station de recharge
	if mars and not args.has("nobots") and not args.has("nodrones"):
		for sp: Vector3 in STATIONS.slice(0, int(args.get("drones", str(STATIONS.size())))):
			var st := DroneStation.new()
			st.position = Vector3(sp.x, gy(sp.x, sp.z) - 0.05, sp.z)
			st.rotation.y = sp.y
			add_child(st)
			var dr := Drone.new()
			dr.mars = mars
			dr.station = st
			add_child(dr)
			dr.destroyed.connect(_on_drone_destroyed.bind(dr))
			if args.has("killdrone"):   # test : abat le drone au bout de N s
				get_tree().create_timer(float(args["killdrone"])).timeout.connect(func() -> void: dr.hurt(999, null))
			if args.has("dronebat"):   # test : drone en vol, batterie basse
				dr.battery = float(args["dronebat"])
				dr.state = Drone.PATROL
				st.busy = false
				dr.global_position += Vector3(14, 7, 10)
	if args.has("grenade"):   # test : grenade lancée devant le joueur au bout de N s
		get_tree().create_timer(float(args["grenade"])).timeout.connect(func() -> void:
			var fw := -player.cam.global_basis.z
			fw.y = 0.0
			fw = fw.normalized()
			Grenade.throw(player, player.global_position + Vector3(0, 2, 0), player.global_position + fw * 9.0, 0.9))
	# nuit martienne + météorites (pas à l entraînement)
	if mars and not args.has("nobots") and not args.has("nocold"):
		cold = Cold.new(mars, env, self)
		cold.speed = float(args.get("fast", "1"))
		if args.has("night"): cold.t = float(args["night"])
		if args.has("meteor"):   # test : météorite sur (-8, -20) au bout de N s
			get_tree().create_timer(float(args["meteor"])).timeout.connect(func() -> void: cold._warn(Vector3(float(args.get("mx", "-8")), gy(float(args.get("mx", "-8")), float(args.get("mz", "-20"))), float(args.get("mz", "-20")))))
		add_child(cold)
	# --lineup : les 6 types alignés devant le joueur, immobiles (test visuel)
	if args.has("lineup"):
		var ks := ["eclaireur", "soldat", "tireur", "colosse", "commando", "r07", "fleau"]
		for i in ks.size():
			var b := Bot.new()
			b.kind = ks[i]
			b.position = Vector3(-6.0 + i * 3.0, 0.3, 7)
			b.yaw = PI
			add_child(b)
			b.set_physics_process(false)
			if args.has("bigshield"): b.sh = int(args["bigshield"])   # test visuel du bouclier
	ui = load("res://scripts/hud.gd").new()
	ui.player = player
	player.hit_landed.connect(ui.hit)
	ui.cold = cold
	if cold: cold.announce.connect(ui.show_event)
	var layer := CanvasLayer.new()
	layer.add_child(ui)
	if mars:
		var mp := MapUI.new()
		mp.mars = mars
		mp.player = player
		mp.cold = cold
		mp.modules = modules
		layer.add_child(mp)
		ui.carte = mp
		if args.has("bigmap"): mp.big = true   # test
	add_child(layer)
	add_child(Musique.new(player))
	if mars: add_child(Chasse.new(player))
	if mars: add_child(SignalPerdu.new(player, layer))
	# fin de partie : code, boîte, fusée
	if mars and not args.has("noend"):
		var eg := Endgame.new(mars, player)
		eg.cold = cold
		eg.hud_layer = layer
		add_child(eg)
		player.endgame = eg
		ui.endgame = eg
		for c in layer.get_children():
			if c is MapUI: (c as MapUI).endgame = eg
		endgame = eg
		_endgame_tests.call_deferred()
	if args.has("move"):
		var m: PackedStringArray = args["move"].split(",")
		player.auto_move = Vector2(float(m[0]), float(m[1]))
	if args.has("yaw"): player.yaw = float(args["yaw"])
	if args.has("jumps"): player.auto_jumps = Array(args["jumps"].split(",")).map(func(x): return float(x))   # test : --jumps=3,3.4
	if args.has("pitch"): player.pitch = float(args["pitch"])
	# menu de départ (difficulté) : jeu en pause derrière ; sauté pendant les tests automatiques (--shot) sauf --menu
	if Settings.rejouer:
		Settings.rejouer = false
		player.apply_perso(Settings.perso)
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		_start_mode.call_deferred()
	elif args.has("net") and not Net.essaye: _test_net.call_deferred()
	elif not args.has("shot") or args.has("menu"): _open_menu.call_deferred()
	else: _start_mode.call_deferred()

# met en place le mode choisi ; la mission est déjà prête
func _start_mode() -> void:
	if Net.actif():
		Settings.mode = 1
		Settings.but = Net.but
	if Settings.mode > 0 and duel == null and modules.size():
		duel = DuelNet.new(self) if Net.actif() else (Capture.new(self) if Settings.mode == 2 else Duel.new(self))
		add_child(duel)
	elif Settings.mode == 0 and endgame:      # la mission continue dans la station
		endgame.titre = "Station orbitale"
		endgame.apres = _vers_station

# mission 2 : autre scène ; le chargement fige l image quelques secondes, alors on l annonce
func _vers_station(scene := "res://scenes/station.tscn", titre := "Station orbitale", sous := "Arrimage en cours") -> void:
	get_tree().paused = true
	var layer := CanvasLayer.new()
	layer.layer = 40
	add_child(layer)
	var c := _Attente.new()
	c.titre = titre
	c.sous = sous
	layer.add_child(c)
	for i in 3: await get_tree().process_frame
	get_tree().change_scene_to_file(scene)

class _Attente extends Control:
	var titre := ""
	var sous := ""
	func _draw() -> void:
		var s := get_viewport_rect().size
		draw_rect(Rect2(Vector2.ZERO, s), Color.BLACK)
		Ui.txt(self, s / 2, titre, 104, Ui.CLAIR, 0, true)
		draw_rect(Rect2(s.x / 2 - 330, s.y / 2 + 28, 660, 4), Ui.ORANGE)
		Ui.txt(self, s / 2 + Vector2(0, 74), sous, 26, Color(Ui.CLAIR, 0.8), 0)

# ---------------- jeu en ligne
var _menu: CanvasLayer = null
var _menu_cache: Array = []

# l hôte lance une partie : depuis le menu on y va tout de suite, sinon la scène repart de zéro
func _on_partie() -> void:
	if _menu and duel == null:
		var m := _menu
		_menu = null
		player.apply_perso(Settings.perso)
		_start_mode()
		_close_menu(m, _menu_cache)
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		return
	Settings.rejouer = true
	_recommence()

# test : --net=hote[,nombre de joueurs] crée une partie et la lance quand tout le monde est là ; --net=CODE la rejoint
func _test_net() -> void:
	Net.essaye = true
	var a: PackedStringArray = args["net"].split(",")
	Net.ouvre("" if a[0] == "hote" else a[0])
	while a[0] != "hote" and Net.etat != "partie":      # l autre jeu n est peut-être pas encore prêt
		if Net.etat == "": Net.ouvre(a[0])
		await get_tree().create_timer(0.5).timeout
	if Net.hote:
		while Net.joueurs.size() < (int(a[1]) if a.size() > 1 else 2): await get_tree().process_frame
		Net.lance()

func _on_perdu() -> void:
	Settings.rejouer = false
	_recommence()

func _recommence() -> void:
	get_tree().paused = false
	get_tree().reload_current_scene.call_deferred()

func _open_salon(menu: StartMenu, layer: CanvasLayer) -> void:
	menu.actif(false)
	var s := SalonMenu.new()
	layer.add_child(s)
	s.retour.connect(func() -> void:
		s.queue_free()
		menu.actif(true))

func _open_fin() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 30
	layer.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(layer)
	get_tree().paused = true
	_hide_ui(layer)
	var m := FinDuel.new()
	m.duel = duel
	layer.add_child(m)
	var repart := func(encore: bool) -> void:
		if Net.actif() and encore:
			Net.lance()      # l hôte relance pour tout le monde
			return
		if Net.actif(): Net.quitte()
		Settings.rejouer = encore
		get_tree().paused = false
		get_tree().reload_current_scene()
	m.rejouer.connect(repart.bind(true))
	m.to_menu.connect(repart.bind(false))

func _open_menu() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 30
	layer.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(layer)
	var m := StartMenu.new()
	layer.add_child(m)
	get_tree().paused = true
	# l interface du jeu (HUD, mini-carte, aide) est cachée tant que le menu est ouvert ; on ne réaffiche que ce qui était visible
	var shown := _hide_ui(layer)
	_menu = layer
	_menu_cache = shown
	m.en_ligne.connect(_open_salon.bind(m, layer))
	if Net.avis != "": m.en_ligne.emit.call_deferred()      # partie interrompue : retour au menu en ligne, avec la raison
	m.started.connect(func() -> void:
		if Settings.mode == 0 and Settings.mission > 0:
			if Settings.mission == 1: _vers_station()
			else: _vers_station("res://scenes/vol.tscn", "Chasseur", "Mise en route des réacteurs")
			return
		_menu = null
		player.apply_perso(Settings.perso)
		_start_mode()
		_close_menu(layer, shown))
	if args.has("menu") and args.has("shot"):   # test : capture du menu
		var t := get_tree().create_timer(float(args.get("secs", "4")), true)
		t.timeout.connect(func() -> void:
			get_viewport().get_texture().get_image().save_png(args["shot"])
			get_tree().quit())

# cache toute l interface sauf le menu ; renvoie ce qu il faudra réafficher
func _hide_ui(menu: CanvasLayer) -> Array:
	var shown: Array = []
	for n in get_tree().root.find_children("*", "CanvasLayer", true, false):
		if n != menu and (n as CanvasLayer).visible: shown.append(n)
	for n in shown: n.visible = false
	return shown

func _close_menu(menu: CanvasLayer, shown: Array) -> void:
	menu.queue_free()
	for n in shown:
		if is_instance_valid(n): n.visible = true
	# on laisse passer l appui qui a fermé le menu : sinon ✕ ferait sauter le robot et le clic le ferait tirer
	_en_pause = false
	if Net.actif(): get_tree().paused = false
	for i in 30:
		await get_tree().process_frame
		if i >= 3 and not Input.is_action_pressed("jump") and not Input.is_action_pressed("fire"): break
	get_tree().paused = false
	if Net.actif(): player.frozen = false

var _en_pause := false

# ---------------- menu pause (Options / Échap)
func _unhandled_input(e: InputEvent) -> void:
	if e.is_action_pressed("pause") and not get_tree().paused and not _en_pause and not (duel and duel.fini):
		get_viewport().set_input_as_handled()
		_open_pause()

func _open_pause() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 30
	layer.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(layer)
	var mouse := Input.mouse_mode
	_en_pause = true
	if Net.actif(): player.frozen = true      # en ligne, la partie continue sans nous attendre
	else: get_tree().paused = true
	var shown := _hide_ui(layer)
	var m := PauseMenu.new()
	layer.add_child(m)
	m.resumed.connect(func() -> void:
		Input.mouse_mode = mouse
		_close_menu(layer, shown))
	# nouvelle partie : la scène repart de zéro et rouvre le menu de départ
	m.to_menu.connect(func() -> void:
		Net.quitte()
		_au_menu())

func _au_menu() -> void:
	get_tree().paused = false
	get_tree().reload_current_scene()

# point libre loin du joueur (apparition des ennemis)
var endgame: Endgame = null

# tests : --endstage=1 code connu · 2 coffre ouvert · 3 boîte sur le dos · 4 ascenseur descendu · --launch : décollage
func _endgame_tests() -> void:
	var eg := endgame
	var st := int(args.get("endstage", "0"))
	if st >= 1: eg.knows_a = true
	if st >= 2:
		eg.vault_open = true
		eg.labo.ouvre(true)
	if st >= 3:
		eg._use = "take"
		eg.use()
	if st >= 4:
		eg.hatch_open = true
		eg.ascenseur.bas = 1.0
		eg.ascenseur.lumiere(true)
	if args.has("launch"):
		eg.done = true
		eg.start_launch()
	if args.has("botbox"):   # test : le premier robot porte la boîte
		for n in get_tree().get_nodes_in_group("fighters"):
			if n is Bot:
				eg.vault_open = true
				eg.dropped = true
				eg.take(n)
				if args.has("botstill"):   # test visuel : immobile devant le joueur, de dos
					var fw := Vector3(sin(player.yaw), 0, cos(player.yaw))
					var bp := player.global_position + fw * 4.5
					n.global_position = Vector3(bp.x, gy(bp.x, bp.z) + 0.2, bp.z)
					n.yaw = player.yaw
					n.set_physics_process(false)
				break
	if args.has("loot"):   # test : armes au sol devant le joueur
		var fw := Vector3(sin(player.yaw), 0, cos(player.yaw))
		var rt := Vector3(-fw.z, 0, fw.x)
		Pickup.spawn(self, Weapons.new_weapon("laser", 3), player.global_position + fw * 3.0 - rt * 1.2)
		Pickup.spawn(self, Weapons.new_weapon("minigun", 2), player.global_position + fw * 3.0 + rt * 1.2)
		Pickup.spawn(self, Weapons.new_weapon("sniper", 4), player.global_position + fw * 1.4)
	if args.has("vaultpad"):
		eg._use = "vault"
		eg.use()

func _far_spot() -> Vector3:
	for k in 30:
		var a := randf() * TAU
		var d := randf_range(55.0, 150.0) if not args.has("near") else randf_range(18.0, 35.0)
		var x := player.global_position.x + cos(a) * d if player.is_inside_tree() else cos(a) * d
		var z := player.global_position.z + sin(a) * d if player.is_inside_tree() else sin(a) * d
		if absf(x) < 160 and absf(z) < 160 and not (mars and mars.in_zone_build(x, z)):
			return Vector3(x, gy(x, z) + 0.5, z)
	return Vector3(120, gy(120, 0) + 0.5, 0)

# ---------------- modules de départ (on y apparaît, porte fermée, sous un dôme de protection)
const START_WAIT := 4.0      # début de partie : la porte s ouvre au bout de 4 s
const RESPAWN_WAIT := 1.5
const SPAWNS := Mars.SPAWNS

func _make_modules() -> void:
	for sp: Vector2 in SPAWNS:
		var m := SpawnModule.new()
		m.add_to_group("spawn_modules")
		m.genre = Mars.SORTIES[modules.size()]
		var dir := -sp.normalized()      # façade tournée vers le centre de la carte
		if m.genre == "usine": dir = -dir      # bras de l usine : vers l extérieur
		m.rotation.y = atan2(dir.x, dir.y)
		m.position = Vector3(sp.x, gy(sp.x + dir.x * 9.0, sp.y + dir.y * 9.0) + 0.02, sp.y)
		add_child(m)
		m.build()
		modules.append(m)

# met f dans un module libre (loin du joueur pour les robots), porte fermée pendant wait s
func _spawn_in(f: Fighter, wait: float) -> void:
	var free: Array[SpawnModule] = []
	for m in modules:
		if not m.free_for_spawn(): continue
		if f != player and player.is_inside_tree() and m.global_position.distance_to(player.global_position) < 35.0: continue
		free.append(m)
	if free.is_empty():
		for m in modules: if m.free_for_spawn(): free.append(m)
	if free.is_empty(): return
	var m: SpawnModule = free[randi() % free.size()]
	if duel:
		m = duel.module(f)
		if m == null:      # tous pris : il est déjà devant l un d eux
			duel.apparu(f, null, wait)
			return
	if args.has("module") and f == player: m = modules[int(args["module"]) % modules.size()]   # test : --module=N
	if args.has("botmodule") and f is Bot and not modules[int(args["botmodule"])].dome.active(): m = modules[int(args["botmodule"])]   # test
	m.occupy(f, wait)
	if duel: duel.apparu(f, m, wait)
	if f is Bot: (f as Bot).leave_module(m.exit_point(), wait + randf_range(0.2, 0.8))
	if f == player: _sas_msg.call_deferred(wait)   # le HUD n existe pas encore au tout début

func _sas_msg(wait: float) -> void:
	ui.center_msg = "Ouverture du sas"
	await get_tree().create_timer(wait, false).timeout
	if ui.center_msg == "Ouverture du sas": ui.center_msg = ""

# tourelles : x, z (entrées de la base, pas de tir, mine, cratère)
const TURRETS := Mars.TURRETS

# stations de drones : x, angle, z
const STATIONS := [Vector3(56, 0.6, -8), Vector3(-42, 2.2, 118), Vector3(50, -1.0, -112)]

func _on_drone_destroyed(by: Fighter, dr: Drone) -> void:
	print("FEED ", (by.fname if by else "-"), " -> drone t=", Time.get_ticks_msec() / 1000)
	ui.add_feed(("Tu as abattu un drone" if by == player else ((by.fname + " a abattu un drone") if by else "Un drone s’est écrasé")))
	await get_tree().create_timer(30.0, false).timeout
	if is_instance_valid(dr): dr.revive()

func _feed(by: Fighter, v: Fighter) -> void:
	if duel: duel.elimine(by, v)
	ui.feed_col = Duel.couleur(by.team) if duel and by else Ui.GRIS
	print("FEED ", (by.fname if by else "-"), " -> ", v.fname, " t=", Time.get_ticks_msec() / 1000)
	var who := "Tu" if v == player else v.fname
	if by and by != v:
		ui.add_feed(("Tu as détruit " if by == player else by.fname + " a détruit ") + ("toi" if v == player else who))
	elif v.last_cause == "froid":
		ui.add_feed(who + (" as gelé" if v == player else " a gelé"))
	elif v.last_cause == "signal":
		ui.add_feed(who + (" as perdu le signal" if v == player else " a perdu le signal"))
	elif v.last_cause == "vide":
		ui.add_feed(who + (" es tombé dans le vide" if v == player else " est tombé dans le vide"))
	elif v.last_cause == "tourelle":
		ui.add_feed(who + (" as été abattu par un Bastion" if v == player else " a été abattu par un Bastion"))
	elif v.last_cause == "drone":
		ui.add_feed(who + (" as été abattu par un drone" if v == player else " a été abattu par un drone"))
	elif v.last_cause == "météorite":
		ui.add_feed(who + (" as été écrasé par une météorite" if v == player else " a été écrasé par une météorite"))
	else:
		ui.add_feed(who + " a été détruit")

func _on_bot_died(by: Fighter, b) -> void:      # robot, ou joueur distant chez l hôte
	_feed(by, b)
	await get_tree().create_timer(duel.retour if duel else 6.0, false).timeout
	if not is_instance_valid(b) or b.is_queued_for_deletion(): return
	b.revive(duel.abri(b) if duel else _far_spot())
	if modules.size() and not args.has("near"): _spawn_in(b, RESPAWN_WAIT)

func _on_player_died(by: Fighter) -> void:
	_feed(by, player)
	var why := (" par " + by.fname) if by and by != player else (" par le froid" if player.last_cause == "froid" else (" par une météorite" if player.last_cause == "météorite" else (" par un drone" if player.last_cause == "drone" else (" par un Bastion" if player.last_cause == "tourelle" else ""))))
	ui.center_msg = ("Gelé" if player.last_cause == "froid" and not by else ("Signal perdu, robot éteint" if player.last_cause == "signal" and not by else "Détruit")) + why + " — réapparition dans " + ("%d secondes" % roundi(duel.retour) if duel else "un instant")
	if Net.client(): return      # l hôte dira où et quand on réapparaît
	await get_tree().create_timer(duel.retour if duel else 3.5, false).timeout
	ui.center_msg = ""
	var dep := Mars.base(0, 34)
	var rp := Vector3(dep.x, gy(dep.x, dep.y) + 0.5, dep.y)
	if cold and cold.refuges.size():
		var r: Dictionary = cold.refuges[randi() % cold.refuges.size()]
		rp = r.pos + Vector3(2, 1, 2)
	if duel: rp = duel.abri(player)
	player.revive(rp)
	player.frost = 0.0
	if modules.size(): _spawn_in(player, RESPAWN_WAIT)

func _environment() -> void:
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color("2f8ee0")
	sky_mat.sky_horizon_color = Color("c4dcea")
	sky_mat.ground_horizon_color = Color("c4dcea")
	sky_mat.ground_bottom_color = Color("5d6a3c")
	var sky := Sky.new()
	sky.sky_material = sky_mat
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.ssao_enabled = true
	env.fog_enabled = true
	env.fog_light_color = Color("c4dcea")
	env.fog_density = 0.0025
	env.fog_aerial_perspective = 0.4
	env.glow_enabled = true
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	var sun := DirectionalLight3D.new()
	sun.light_color = Color("ffe2bd")
	sun.light_energy = 1.6
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 120
	add_child(sun)
	sun.look_at_from_position(Vector3(60, 52, 26), Vector3.ZERO, Vector3.UP)

func _box(pos: Vector3, size: Vector3, col: Color, rot_x := 0.0) -> void:
	var b := StaticBody3D.new()
	b.position = pos
	b.rotation.x = rot_x
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = size
	cs.shape = sh
	b.add_child(cs)
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = 0.85
	mi.material_override = m
	b.add_child(mi)
	add_child(b)

# terrain d'essai : sol, caisses, plateforme et rampe (le vrai terrain viendra à une étape suivante)
func _test_ground() -> void:
	var g := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	cs.shape = WorldBoundaryShape3D.new()
	g.add_child(cs)
	var mi := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(400, 400)
	mi.mesh = pm
	var m := StandardMaterial3D.new()
	var nt := NoiseTexture2D.new()
	nt.noise = FastNoiseLite.new()
	nt.seamless = true
	nt.color_ramp = Gradient.new()
	nt.color_ramp.set_color(0, Color(0.26, 0.42, 0.18))
	nt.color_ramp.set_color(1, Color(0.42, 0.58, 0.26))
	m.albedo_texture = nt
	m.uv1_scale = Vector3(40, 40, 1)
	m.roughness = 0.95
	mi.material_override = m
	g.add_child(mi)
	add_child(g)
	_box(Vector3(4, 0.6, 6), Vector3(1.2, 1.2, 1.2), Color(0.72, 0.55, 0.36))
	_box(Vector3(5.3, 0.6, 6), Vector3(1.2, 1.2, 1.2), Color(0.72, 0.55, 0.36))
	_box(Vector3(-6, 1.5, 10), Vector3(6, 3, 6), Color(0.62, 0.62, 0.66))
	_box(Vector3(-6, 1.5, 4.6), Vector3(4, 0.3, 6.4), Color(0.55, 0.45, 0.35), -atan2(3.0, 6.0))
	for i in 8:
		var a := i * TAU / 8
		_box(Vector3(cos(a) * 22, 1.5, sin(a) * 22), Vector3(2, 3, 2), Color(0.8, 0.78, 0.72))

func _process(_dt: float) -> void:
	frame += 1
	# nom de la zone quand on y entre
	if mars and frame % 20 == 0:
		var zn := mars.zone_at(player.global_position.x, player.global_position.z)
		if zn != cur_zone:
			cur_zone = zn
			if zn != "": ui.show_zone(zn)
	if args.has("dbgpose") and frame % 30 == 0:   # test : hauteur des pieds et du bassin par rapport au joueur
		var sk := player.sk
		var f := func(n: String) -> float: return (sk.global_transform * sk.get_bone_global_pose(sk.find_bone("mixamorig_" + n)).origin).y - player.global_position.y
		print("POSE f=", frame, " anim=", player.cur, " hips=", snappedf(f.call("Hips"), 0.01), " foot=", snappedf(f.call("LeftFoot"), 0.01), " model_y=", snappedf(player.model.position.y, 0.01), " floor=", player.is_on_floor())
	if args.has("qualswap") and frame == 300:   # test : changement de graphismes en direct
		Settings.quality = clampi(int(args["qualswap"]), 0, 2)
		Settings.apply_quality()
	if args.has("swap") and frame == 40:   # test : changement de perso en cours de partie (comme après le menu)
		player.apply_perso(int(args["swap"]))
	if args.has("buggy") and frame == 30:   # test : à côté du buggy ; --buggy=ride monte dedans, --buggy=fire l abîme, --buggy=boom le détruit
		var bg: Buggy = get_tree().get_first_node_in_group("vehicles")
		player.global_position = bg.to_global(Vector3(-3.4, 0.6, 2.3))
		player.velocity = Vector3.ZERO
		player.yaw = bg.heading
		if args["buggy"] == "ride": bg.mount(player)
		if args["buggy"] == "fire": bg.take_damage(320)
		if args["buggy"] == "boom": bg.take_damage(600)
	if args.has("door") and frame == 30:   # test : devant la porte du laboratoire ; --door=open l ouvre ensuite
		var best: SlideDoor = null
		for n in get_tree().get_nodes_in_group("doors"):
			if best == null or (n as Node3D).global_position.distance_to(Vector3(-76, 0, 143)) < best.global_position.distance_to(Vector3(-76, 0, 143)): best = n
		player.global_position = best.to_global(Vector3(-0.6, 0.3, 2.0))
		var bk := best.global_basis.z
		player.yaw = atan2(-bk.x, -bk.z) + 0.25
		player.velocity = Vector3.ZERO
		if args["door"] == "open": best.toggle.call_deferred()
	if args.has("reload") and player.reload_t <= 0.0:   # test : rechargement en boucle
		var it = player.cur_item()
		if it != null: it.mag = 0
		player.start_reload()
	if args.has("animdbg") and frame % 60 == 0: print("ANIM hips=", snappedf(player.hips_h, 0.01), " ", player.cur, " spd=", snappedf(player.spd, 0.01), " ts=", snappedf(player.ap.speed_scale, 0.01), " natW=", snappedf(AnimLib.natural.get(player.cur, 0.0) * player.hips_h, 0.01))
	# --look=x,y,z,tx,ty,tz : caméra fixe de test
	if args.has("look"):
		var o: PackedStringArray = args["look"].split(",")
		player.cam.global_position = Vector3(float(o[0]), float(o[1]), float(o[2]))
		player.cam.look_at(Vector3(float(o[3]), float(o[4]), float(o[5])), Vector3.UP)
		player.cam.fov = 50
	# --droidcam=x,y,z : caméra de test braquée sur le premier droïde
	if args.has("dronecam"):
		var ds := get_tree().get_nodes_in_group("drones")
		if ds.size():
			var o2: PackedStringArray = args["dronecam"].split(",")
			var dd := ds[0] as Node3D
			var cam2 := get_viewport().get_camera_3d()
			cam2.global_position = dd.global_position + Vector3(float(o2[0]), float(o2[1]), float(o2[2]))
			cam2.look_at(dd.global_position)
	if args.has("droidcam"):
		var d := get_tree().get_nodes_in_group("droid")
		if d.size():
			var o: PackedStringArray = args["droidcam"].split(",")
			var dn := d[0] as Node3D
			player.cam.global_position = dn.global_position + dn.global_basis * Vector3(float(o[0]), float(o[1]), float(o[2]))
			player.cam.look_at(dn.global_position + Vector3(0, 0.6, 0), Vector3.UP)
			player.cam.fov = 50
	var shot_now: bool = (frame == int(args.get("frames", "90")) if not args.has("secs") else Time.get_ticks_msec() / 1000.0 >= float(args["secs"]))
	if args.has("shotlife"): shot_now = player.life_t >= float(args["shotlife"])   # test : temps de jeu du joueur
	if args.has("shotcin"): shot_now = endgame != null and endgame.cin_t >= float(args["shotcin"])   # test : temps de la cinématique
	if args.has("shot") and shot_now:
		get_viewport().get_texture().get_image().save_png(args["shot"])
		get_tree().quit()
