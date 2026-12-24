class_name FinStation
extends FinDuel
# Fin de la mission 2 : la station est reprise, et l aventure continue en chasseur. Mêmes commandes que la fin d une partie à deux camps.

const SUITE := ["Mission suivante", "Menu de départ"]

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	Input.stop_joy_vibration(0)
	get_tree().call_group("musique", "couper", 2.0)
	Sfx.ui("reussite")

func _draw() -> void:
	var c := size / 2
	draw_rect(Rect2(Vector2.ZERO, size), Color(Ui.ENCRE, clampf(t * 3.0, 0.0, 1.0)))
	Ui.txt(self, c + Vector2(0, -110), "Mission accomplie", 104, Ui.CLAIR, 0, true)
	draw_rect(Rect2(c.x - 48, c.y - 84, 96, 5), Ui.ORANGE)
	Ui.txt(self, c + Vector2(0, -28), "Le réacteur tourne, la station est à toi. Un chasseur t'attend au hangar", 26, Color(Ui.CLAIR, 0.8), 0)
	_btn.clear()
	for i in 2:
		var r := Rect2(c.x - 320 + i * 330, c.y + 40, 310, 72)
		_btn.append(r)
		Ui.plaque(self, r, Ui.ORANGE if i == sel else Color(1, 1, 1, 0.08), 14.0)
		Ui.txt(self, r.get_center() + Vector2(0, 11), SUITE[i], 32, Ui.ENCRE if i == sel else Ui.CLAIR, 0, true)
	Ui.aides(self, c + Vector2(0, 146), [["lr", "choisir"], ["ok", "valider"]], 16, 1.0, 0)
