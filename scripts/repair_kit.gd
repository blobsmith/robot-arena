class_name RepairKit
extends Node3D
# Kit de réparation : lâché par un robot détruit (seule façon d'en trouver).
# Mallette orange avec une croix verte lumineuse, qui flotte et tourne au-dessus d'un anneau vert.
# Ramassé en passant dessus par celui qui est abîmé (joueur ou robot) : +HEAL points de vie.

const HEAL := 40
const LIFE := 60.0
const REACH := 1.4

var t := 0.0
var oid := -1              # numéro dans une partie en ligne
var pris_par: Fighter = null
var holder: Node3D

static func spawn(parent: Node, pos: Vector3) -> RepairKit:
	var k := RepairKit.new()
	parent.add_child(k)
	k.global_position = pos
	k._settle.call_deferred()
	if Net.maitre(): Net.dit("objet_ne", [k])
	return k

func _box(p: Node3D, s: Vector3, m: Material, pos: Vector3) -> void:
	var mi := MeshInstance3D.new()
	var b := BoxMesh.new()
	b.size = s
	mi.mesh = b
	mi.material_override = m
	mi.position = pos
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.add_child(mi)

func _ready() -> void:
	add_to_group("repair_kits")
	var case_m := StandardMaterial3D.new()
	case_m.albedo_color = Color("e2692a")
	case_m.roughness = 0.5
	var dark := StandardMaterial3D.new()
	dark.albedo_color = Color("2b2d31")
	var green := StandardMaterial3D.new()
	green.albedo_color = Color(0.2, 1.0, 0.45)
	green.emission_enabled = true
	green.emission = Color(0.2, 1.0, 0.45)
	green.emission_energy_multiplier = 3.0
	holder = Node3D.new()
	holder.position.y = 0.6
	add_child(holder)
	_box(holder, Vector3(0.5, 0.32, 0.2), case_m, Vector3.ZERO)
	_box(holder, Vector3(0.22, 0.05, 0.05), dark, Vector3(0, 0.2, 0))        # poignée
	for s: float in [-1.0, 1.0]:
		_box(holder, Vector3(0.22, 0.06, 0.02), green, Vector3(0, 0, s * 0.105))   # croix des deux côtés
		_box(holder, Vector3(0.06, 0.22, 0.02), green, Vector3(0, 0, s * 0.105))
	var ring := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 0.3
	tm.outer_radius = 0.36
	ring.mesh = tm
	ring.material_override = green
	ring.position.y = 0.05
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(ring)
	var l := OmniLight3D.new()
	l.light_color = Color(0.3, 1.0, 0.5)
	l.light_energy = 1.0
	l.omni_range = 2.2
	l.position.y = 0.6
	add_child(l)

func _settle() -> void:
	var o := global_position + Vector3.UP * 1.5
	var q := PhysicsRayQueryParameters3D.create(o, o + Vector3.DOWN * 40.0, 1)
	var hh := get_world_3d().direct_space_state.intersect_ray(q)
	if hh: global_position = hh.position + Vector3.UP * 0.05

func _process(dt: float) -> void:
	t += dt
	holder.rotation.y += dt * 1.8
	holder.position.y = 0.6 + sin(t * 2.6) * 0.07
	if Net.client(): return      # l hôte dit qui l a ramassé
	if t > LIFE:
		queue_free()
		return
	var p := global_position
	for f in get_tree().get_nodes_in_group("fighters"):
		var fi := f as Fighter
		if not fi.alive or fi.hp >= fi.hp_max(): continue
		if fi.global_position.distance_to(p) < REACH + 0.4:
			fi.hp = mini(fi.hp_max(), fi.hp + HEAL)
			pris_par = fi
			effet(fi)
			queue_free()
			return

func effet(fi: Fighter) -> void:
	var p := global_position
	Sfx.at("reload", p + Vector3.UP * 0.5, -2.0, 1.6, 5.0)
	Fx.spark(p + Vector3.UP * 0.6, Vector3.UP, Color(0.3, 1.0, 0.5), 10)
	if fi is Player:
		var hud = get_tree().get_first_node_in_group("hud")
		if hud and hud.has_method("show_event"): hud.show_event("Kit de réparation : +" + str(HEAL) + " vie")
