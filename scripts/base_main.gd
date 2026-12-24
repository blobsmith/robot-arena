extends "res://scripts/station_main.gd"
# Scène de la mission 4 (scenes/base.tscn) : la base ennemie. Tout vient de station_main.gd, sauf la mission et la fin.

func _mission() -> MissionStation: return MissionBase.new(player, env.env)

func _cause(by: Fighter) -> String:
	match player.last_cause:
		"boss": return "Détruit par " + MissionBase.NOM_BOSS
		"base": return "La base a explosé"
	return super(by)

func _fin() -> void:
	var layer := _couche_fin()
	var m := FinBase.new()
	layer.add_child(m)
	m.rejouer.connect(func() -> void:
		get_tree().paused = false
		get_tree().reload_current_scene())
	m.to_menu.connect(_au_menu)
