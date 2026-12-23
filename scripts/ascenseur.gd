class_name Ascenseur
extends HardSurface
# Ascenseur de la navette : un plateau rond suspendu à trois guides, qui descend du ventre éclairé jusqu au sol.
# L origine est au sol, sous le centre de la navette. bas : 0 = rentré dans la coque, 1 = posé au sol.

const R := 2.1
const VENTRE := 10.1      # hauteur du ventre de la navette
const LOGE := 11.2        # plateau rentré : caché dans la coque

var bas := 0.0: set = _regle
var plateau: AnimatableBody3D
var _guides: Array[MeshInstance3D] = []
var _lueur: StandardMaterial3D
var _puits: OmniLight3D
var _tw: Tween

func _mat(k: String) -> Material:
	match k:
		"coque": return BuildingSkin.worn(Color("b9b6ae"), 0.3, 0.45, 0.8, 0.4)
		"sombre": return BuildingSkin.worn(Color("2b2d31"), 0.6, 0.45, 0.5, 0.4)
		"acier": return BuildingSkin.worn(Color("8d9198"), 0.85, 0.32, 0.4, 0.3)
		"jaune": return BuildingSkin.worn(Color("d39a1c"), 0.1, 0.5, 0.8, 0.4)
		"lueur": return _lueur
	return null

func _ready() -> void:
	collision_layer = 0
	_lueur = StandardMaterial3D.new()
	_lueur.albedo_color = Color("eaf4ff")
	_lueur.emission_enabled = true
	_lueur.emission = Color("dcebff")
	_lueur.emission_energy_multiplier = 0.0
	# l ouverture dans le ventre : collerette épaisse et puits de lumière
	_turn("sombre", [Vector2(R + 0.15, VENTRE - 0.16), Vector2(R + 0.2, VENTRE - 0.42), Vector2(R + 0.65, VENTRE - 0.36), Vector2(R + 0.8, VENTRE + 0.3)], 48)
	_turn("jaune", [Vector2(R + 0.28, VENTRE - 0.43), Vector2(R + 0.48, VENTRE - 0.41)], 48)
	_turn("lueur", [Vector2(0.0, VENTRE - 0.16), Vector2(R + 0.15, VENTRE - 0.16)], 48)
	for i in 6:
		var a := i * TAU / 6
		_box("acier", Vector3(0.5, 0.16, 0.34), Vector3(cos(a) * (R + 0.45), VENTRE - 0.42, -sin(a) * (R + 0.45)), Vector3(0, a, 0), 0.03)
	_finish()
	_puits = OmniLight3D.new()
	_puits.light_color = Color("dcebff")
	_puits.omni_range = 13.0
	_puits.light_energy = 0.0
	_puits.position.y = VENTRE - 1.4
	add_child(_puits)
	# le plateau : disque strié, bord lumineux, deux garde-corps
	plateau = AnimatableBody3D.new()
	plateau.sync_to_physics = false
	_turn("sombre", [Vector2(0.0, -0.12), Vector2(R - 0.25, -0.12), Vector2(R, 0.02), Vector2(R, 0.08)], 48)
	_turn("jaune", [Vector2(R, 0.08), Vector2(R - 0.05, 0.12), Vector2(R - 0.28, 0.12)], 48)
	_turn("acier", [Vector2(R - 0.28, 0.12), Vector2(0.0, 0.12)], 48)
	_turn("lueur", [Vector2(R - 0.36, 0.125), Vector2(R - 0.44, 0.125)], 48)
	_turn("lueur", [Vector2(1.0, -0.13), Vector2(1.14, -0.13)], 48)
	for i in 9: _box("sombre", Vector3(0.05, 0.012, 2.0 * sqrt(maxf(0.0, 1.55 * 1.55 - pow(-1.4 + i * 0.35, 2)))), Vector3(-1.4 + i * 0.35, 0.126, 0), Vector3.ZERO, 0.004)
	for s: float in [0.0, PI]:
		var l := []
		for i in 9:
			var a := s - 0.75 + i * 1.5 / 8
			l.append(Vector3(cos(a) * (R - 0.12), 0.12, -sin(a) * (R - 0.12)))
		for i in 8:
			for y: float in [0.55, 1.05]: _cyl("jaune", l[i] + Vector3.UP * y, l[i + 1] + Vector3.UP * y, 0.035, 8)
		for i: int in [0, 4, 8]: _cyl("jaune", l[i], l[i] + Vector3.UP * 1.05, 0.04, 8)
	var mi := MeshInstance3D.new()
	mi.mesh = _mesh()
	mi.layers |= BuildingSkin.LAYER
	plateau.add_child(mi)
	var cs := CollisionShape3D.new()
	var cy := CylinderShape3D.new()
	cy.radius = R
	cy.height = 0.24
	cs.shape = cy
	plateau.add_child(cs)
	add_child(plateau)
	# les guides s allongent avec la descente
	for i in 3:
		var a := PI / 2 + i * TAU / 3
		var g := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 0.055
		cm.bottom_radius = 0.055
		cm.height = 1.0
		cm.radial_segments = 12
		g.mesh = cm
		g.material_override = _mat("acier")
		g.position = Vector3(cos(a) * (R - 0.1), 0, -sin(a) * (R - 0.1))
		add_child(g)
		_guides.append(g)
	_regle(bas)

func _regle(v: float) -> void:
	bas = v
	if plateau == null: return
	var y := lerpf(LOGE, 0.0, v)
	plateau.position.y = y
	var sorti := y < VENTRE - 0.2
	plateau.visible = sorti
	for g in _guides:
		g.visible = sorti
		g.position.y = (y + VENTRE) / 2
		g.scale.y = maxf(VENTRE - y, 0.01)

func lumiere(oui: bool, s := 0.8) -> void:
	var tw := create_tween().set_parallel()
	tw.tween_property(_lueur, "emission_energy_multiplier", 0.4 if oui else 0.0, s)
	tw.tween_property(_puits, "light_energy", 2.6 if oui else 0.0, s)

func va(v: float, s: float) -> void:
	if _tw: _tw.kill()
	_tw = create_tween()
	_tw.tween_property(self, "bas", v, s).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	Sfx.at("door", global_position + Vector3.UP * 2.0, 2.0, 0.6, 14.0)

func sol() -> Vector3:      # où se tient le passager
	return plateau.global_position + Vector3.UP * 0.12
