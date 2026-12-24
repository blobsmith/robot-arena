class_name FinVol
extends FinDuel
# Fin de l essai de vol. Mêmes commandes que les autres écrans de fin.

var vol: Vol

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	Input.stop_joy_vibration(0)
	Sfx.ui("reussite")

func _draw() -> void:
	var c := size / 2
	draw_rect(Rect2(Vector2.ZERO, size), Color(Ui.ENCRE, clampf(t * 2.0, 0.0, 0.82)))
	Ui.txt(self, c + Vector2(0, -110), "Secteur dégagé", 104, Ui.CLAIR, 0, true)
	draw_rect(Rect2(c.x - 48, c.y - 84, 96, 5), Ui.ORANGE)
	Ui.txt(self, c + Vector2(0, -28), "Croiseur Ravager détruit, avec %d chasseur%s et %d rocher%s, en %d min %02d. La base ennemie est droit devant" % [vol.abattus, "s" if vol.abattus > 1 else "", vol.rochers, "s" if vol.rochers > 1 else "", int(vol.temps) / 60, int(vol.temps) % 60], 26, Color(Ui.CLAIR, 0.8), 0)
	_btn.clear()
	for i in 2:
		var r := Rect2(c.x - 320 + i * 330, c.y + 40, 310, 72)
		_btn.append(r)
		Ui.plaque(self, r, Ui.ORANGE if i == sel else Color(1, 1, 1, 0.08), 14.0)
		Ui.txt(self, r.get_center() + Vector2(0, 11), FinStation.SUITE[i], 32, Ui.ENCRE if i == sel else Ui.CLAIR, 0, true)
	Ui.aides(self, c + Vector2(0, 146), [["lr", "choisir"], ["ok", "valider"]], 16, 1.0, 0)
