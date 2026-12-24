class_name Relais
extends BaseSalle
# Relais d énergie de la mine : trois bobines autour d un cœur brûlant. Il se détruit au tir ; quand les trois sont tombés, la barrière s éteint.

signal casse(r: Relais)

const VIE := 420
var fname := "Relais"
var hp := VIE
var _mi: MeshInstance3D
var _lum: OmniLight3D

func _init() -> void: super("relais")

func _corps() -> void:
	_revol("roux", [Vector2(1.7, -0.3), Vector2(1.7, 0.35), Vector2(1.5, 0.5), Vector2(0, 0.5)], 10, Transform3D.IDENTITY, 0.0, TAU, true)
	_revol("danger", [Vector2(1.72, 0.05), Vector2(1.72, 0.25)], 10, Transform3D.IDENTITY, 0.0, TAU, true)
	_revol("braise", [Vector2(0.42, 0.5), Vector2(0.42, 3.4)], 18)
	for i in 6: _revol("acier", [Vector2(0.42, 0.75 + i * 0.45), Vector2(0.72, 0.80 + i * 0.45), Vector2(0.72, 0.94 + i * 0.45), Vector2(0.42, 0.99 + i * 0.45)], 18)
	for i in 3:
		var a := i * TAU / 3
		var r := Vector3(sin(a), 0, cos(a))
		_xbox("poutre", Vector3(0.34, 3.4, 0.5), Transform3D(Basis(Vector3.UP, a), r * 1.2 + Vector3.UP * 2.0), 0.08)
		_xbox("orange_p", Vector3(0.44, 0.9, 0.6), Transform3D(Basis(Vector3.UP, a), r * 1.2 + Vector3.UP * 1.5), 0.08)
		_tube("cable", [r * 1.3 + Vector3.UP * 0.6, r * 1.75 + Vector3.UP * 1.4, r * 1.5 + Vector3.UP * 2.6, r * 0.6 + Vector3.UP * 3.5], 0.09, 10)
	_revol("roux", [Vector2(1.5, 3.4), Vector2(1.5, 3.8), Vector2(0.9, 4.1), Vector2(0, 4.2)], 10, Transform3D.IDENTITY, 0.0, TAU, true)
	_cyl("acier", Vector3(0, 4.1, 0), Vector3(0, 5.2, 0), 0.09, 10)
	_xbox("rouge_l", Vector3(0.24, 0.3, 0.24), _tr(Vector3(0, 5.3, 0)), 0.04)

func _apres() -> void:
	_mi = null
	for c in get_children():
		if c is MeshInstance3D: _mi = c
	_lum = _omni(Vector3(0, 2.4, 0), Color("ff6a1c"), 11.0, 6.0)

func hurt(d: int, _by: Fighter) -> void:
	if hp <= 0: return
	hp -= d
	if randf() < 0.4: Fx.spark(global_position + Vector3(randf_range(-0.7, 0.7), randf_range(1, 3.4), randf_range(-0.7, 0.7)), Vector3.UP, Color(1.0, 0.6, 0.2), 6)
	if hp > 0: return
	hp = 0
	var p := global_position + Vector3.UP * 2.4
	Fx.explosion(p, 2.6)
	Fx.debris(p, Color(0.35, 0.3, 0.26))
	for i in _mi.mesh.get_surface_count():
		if _mi.mesh.surface_get_material(i) == _mat("braise"): _mi.set_surface_override_material(i, _mat("noir"))
	_lum.light_energy = 0.0
	var f := Fx.flames(1.3)
	add_child(f)
	f.position.y = 1.2
	casse.emit(self)

func take_damage(d: float, _m := false) -> void: hurt(roundi(d), null)
