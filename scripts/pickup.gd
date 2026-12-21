class_name Pickup
extends Node3D
# Arme posée au sol (lâchée par un robot détruit, un drone abattu ou une tourelle détruite).
# Elle tourne sur elle-même au-dessus d'un anneau de la couleur de sa rareté.
# Le joueur la prend avec □ / R ; un robot la ramasse en passant dessus s'il lui reste une place.

const LIFE := 150.0        # disparaît au bout de ce temps

var item: Dictionary
var oid := -1              # numéro dans une partie en ligne
var pris_par: Fighter = null
var t := 0.0
var holder: Node3D
var ring_mat: StandardMaterial3D
var light: OmniLight3D

static func spawn(parent: Node, it: Dictionary, pos: Vector3) -> Pickup:
	if Net.client() and not Net.applique: return null      # en ligne, les objets viennent de l hôte
	var p := Pickup.new()
	p.item = it
	parent.add_child(p)
	p.global_position = pos
	p._settle.call_deferred()
	if Net.maitre(): Net.dit("objet_ne", [p])
	return p

func _ready() -> void:
	add_to_group("pickups")
	var col: Color = Weapons.RAR[item.r].c
	var ring := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 0.42
	tm.outer_radius = 0.5
	tm.rings = 24
	ring.mesh = tm
	ring_mat = StandardMaterial3D.new()
	ring_mat.albedo_color = Color.BLACK
	ring_mat.emission_enabled = true
	ring_mat.emission = col
	ring_mat.emission_energy_multiplier = 3.0
	ring.material_override = ring_mat
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ring.position.y = 0.05
	add_child(ring)
	light = OmniLight3D.new()
	light.light_color = col
	light.light_energy = 1.2
	light.omni_range = 2.5
	light.position.y = 0.6
	add_child(light)
	_make_model()

func _make_model() -> void:
	if holder: holder.queue_free()
	holder = Node3D.new()
	holder.position.y = 0.75
	add_child(holder)
	var g := Weapons.model(item.t, Weapons.TAILLE.get(item.t, 1.0) * 0.9)
	var fl := g.get_node_or_null("Flash")
	if fl: fl.queue_free()
	g.rotation.y = PI / 2
	g.position.x = -0.45
	holder.add_child(g)
	var col: Color = Weapons.RAR[item.r].c
	ring_mat.emission = col
	light.light_color = col

# posée au sol (rayon vers le bas)
func _settle() -> void:
	var o := global_position + Vector3.UP * 2.0
	var q := PhysicsRayQueryParameters3D.create(o, o + Vector3.DOWN * 40.0, 1)
	var hh := get_world_3d().direct_space_state.intersect_ray(q)
	if hh: global_position = hh.position + Vector3.UP * 0.05

func label() -> String:
	return Weapons.TYPES[item.t].n + " (" + String(Weapons.RAR[item.r].n).to_lower() + ")"

# prise par un combattant : s'il avait déjà 2 armes, celle qu'il tenait reste ici à la place
func collect(f: Fighter) -> void:
	if Net.client():
		Net.dit("veut", [self])
		return
	var old = f.take_weapon(item)
	Net.dit("pris", [self, f, item, old])
	Sfx.at("reload", global_position + Vector3.UP, -4.0, 1.3, 4.0)
	if old == null:
		queue_free()
		return
	item = old
	t = 0.0
	_make_model()

func _process(dt: float) -> void:
	t += dt
	holder.rotation.y += dt * 1.6
	holder.position.y = 0.75 + sin(t * 2.4) * 0.08
	if t > LIFE and not Net.client(): queue_free()
