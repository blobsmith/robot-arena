class_name DroneStation
extends StaticBody3D
# Station de recharge des drones (modèle « Drone Charging », Game Piggs, gratuit).
# La plateforme se déplie quand un drone vient se poser dessus, et se replie quand il repart.

const SCALE := 1.8

var model: Node3D
var ap: AnimationPlayer
var anim := ""
var light: OmniLight3D
var busy := false     # un drone est posé ou arrive
var open_u := 0.0

func _ready() -> void:
	collision_layer = 1
	collision_mask = 0
	model = (load("res://assets/persos/drone/station.glb") as PackedScene).instantiate()
	model.scale = Vector3.ONE * SCALE
	add_child(model)
	for m in model.find_children("*", "MeshInstance3D", true, false):
		(m as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	ap = model.find_children("*", "AnimationPlayer", true, false)[0]
	anim = ap.get_animation_list()[0]
	# colonnes de la station (la plateforme dépliée ne bloque pas : le drone s y pose)
	_col(Vector3(-0.15, 0.68, 0), Vector3(0.75, 1.36, 1.2))
	_col(Vector3(-0.6, 1.45, 0), Vector3(1.2, 0.25, 0.5))
	light = OmniLight3D.new()
	light.light_color = Color("5fd8ff")
	light.light_energy = 0.0
	light.omni_range = 6.0
	light.position = dock_local() + Vector3(0, 0.4, 0)
	add_child(light)
	set_open(0.0)
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--stopen="): set_open(float(a.split("=")[1]))

func _col(p: Vector3, s: Vector3) -> void:
	var cs := CollisionShape3D.new()
	var b := BoxShape3D.new()
	b.size = s * SCALE
	cs.shape = b
	cs.position = p * SCALE
	add_child(cs)

# position du drone posé (au-dessus de la plateforme dépliée)
func dock_local() -> Vector3:
	return Vector3(-1.55, 0.32, 0) * SCALE + Vector3(0, 0.62, 0)

func dock_pos() -> Vector3:
	return to_global(dock_local())

# u : 0 = replié, 1 = déplié (on fige l animation au bon instant)
func set_open(u: float) -> void:
	var L := ap.get_animation(anim).length
	ap.play(anim)
	ap.seek((1.0 - clampf(u, 0.0, 1.0)) * L, true)
	ap.pause()

func _process(dt: float) -> void:
	var target := 1.0 if busy else 0.0
	if not is_equal_approx(open_u, target):
		open_u = move_toward(open_u, target, dt / 2.5)
		set_open(open_u)
	light.light_energy = move_toward(light.light_energy, 1.6 if busy else 0.0, dt * 2.0)
