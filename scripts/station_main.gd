extends "res://scripts/main.gd"
# Scène de la mission 2 (scenes/station.tscn). Même jeu que main.gd, sans la Lune : pas de modules, de drones ni de nuit.


var mission: MissionStation

func _ready() -> void:
	process_priority = 100
	get_tree().paused = false
	for a in OS.get_cmdline_user_args():
		var kv := a.trim_prefix("--").split("=", true, 1)
		args[kv[0]] = kv[1] if kv.size() > 1 else ""
	get_tree().node_added.connect(_star_lit)
	env = Mars.environment(self)
	Settings.apply_quality()
	for k: String in Weapons.TYPES: ArmeModele.maillages(k)
	player = Player.new()
	player.position = Vector3(0, 0.5, 0)
	add_child(player)
	player.add_to_group("player")
	player.give_start()
	player.cam.far = 12000.0
	player.died.connect(_on_player_died)
	ui = load("res://scripts/hud.gd").new()
	ui.player = player
	player.hit_landed.connect(ui.hit)
	var layer := CanvasLayer.new()
	layer.add_child(ui)
	add_child(layer)
	layer.visible = false      # pendant l arrivée
	add_child(Musique.new(player))
	mission = _mission()
	mission.hud_layer = layer
	add_child(mission)
	player.endgame = mission
	ui.endgame = mission
	endgame = mission
	mission.fini.connect(_fin)
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func _mission() -> MissionStation: return MissionStation.new(player, env.env)

func _au_menu() -> void:
	Settings.rejouer = false
	get_tree().paused = false
	get_tree().change_scene_to_file("res://scenes/main.tscn")

func _on_bot_died(by: Fighter, b) -> void:      # ici, un robot détruit ne revient pas
	_feed(by, b)
	await get_tree().create_timer(9.0, false).timeout
	if is_instance_valid(b): b.queue_free()

func _on_player_died(by: Fighter) -> void:
	_feed(by, player)
	ui.center_msg = _cause(by) + " — tu repars du dernier passage"
	await get_tree().create_timer(3.0, false).timeout
	ui.center_msg = ""
	player.velocity = Vector3.ZERO
	player.revive(mission.reprise)
	player.yaw = mission._reprise_yaw
	mission.reparti()

func _cause(by: Fighter) -> String:
	if player.last_cause == "vide": return "Tombé dans le vide"
	return "Détruit" + (" par " + by.fname if by and by != player else (" par le Bastion" if player.last_cause == "tourelle" else ""))

func _couche_fin() -> CanvasLayer:
	var layer := CanvasLayer.new()
	layer.layer = 30
	layer.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(layer)
	get_tree().paused = true
	_hide_ui(layer)
	return layer

func _fin() -> void:
	var layer := _couche_fin()
	var m := FinStation.new()
	layer.add_child(m)
	m.rejouer.connect(func() -> void:      # la mission 3 : on décolle du hangar de la station
		Settings.set_mission(2)
		_vers_station("res://scenes/vol.tscn", "Chasseur", "En route vers le hangar"))
	m.to_menu.connect(_au_menu)
