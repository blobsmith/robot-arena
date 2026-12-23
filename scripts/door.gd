class_name SlideDoor
extends Node3D
# Porte coulissante qu'on ouvre et ferme (joueur : □ / R à côté ; les robots l'ouvrent en arrivant devant).
# Repère local : origine = milieu du bas de l'ouverture, la porte glisse de « slide » mètres selon « axe » (+X, ou vers le bas pour les sorties des robots).
# Le panneau est un vrai solide : porte fermée, on ne passe pas.

signal changed(open: bool)

const REACH := 2.6        # distance pour l'utiliser (depuis le milieu de l'ouverture, d'un côté ou de l'autre)
const TIME := 0.9         # durée de l'ouverture

var is_open := false
var locked := false       # module de départ pendant le compte à rebours
var w := 2.0
var h := 2.6
var slide := 2.1
var axe := Vector3.RIGHT
var panel: StaticBody3D
var _tw: Tween

static func make(parent: Node3D, pos: Vector3, size: Vector3, slide_by: float, body_m: Material, trim_m: Material, open := false, vers := Vector3.RIGHT) -> SlideDoor:
	var d := SlideDoor.new()
	d.w = size.x
	d.h = size.y
	d.slide = slide_by
	d.axe = vers
	d.position = pos
	parent.add_child(d)
	d._build(size.z, body_m, trim_m)
	if open: d.set_open(true, true)
	return d

func _build(th: float, body_m: Material, trim_m: Material) -> void:
	add_to_group("doors")
	panel = StaticBody3D.new()
	panel.collision_layer = 1
	add_child(panel)
	panel.position = Vector3(0, h / 2, 0)
	_box(Vector3(w, h, th), Vector3.ZERO, body_m, true)
	# bandeau, poignée verticale et hublot : on voit que c'est une porte
	_box(Vector3(w - 0.3, 0.22, 0.04), Vector3(0, -h * 0.17, th / 2 + 0.02), trim_m)
	_box(Vector3(w - 0.3, 0.22, 0.04), Vector3(0, -h * 0.17, -th / 2 - 0.02), trim_m)
	for s: float in [-1.0, 1.0]:
		_box(Vector3(0.1, h * 0.5, 0.05), Vector3(-signf(slide) * (w / 2 - 0.22), 0, s * (th / 2 + 0.025)), trim_m)
	var glass := StandardMaterial3D.new()
	glass.albedo_color = Color(0.5, 0.8, 1.0, 0.45)
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass.emission_enabled = true
	glass.emission = Color(0.3, 0.6, 0.9)
	glass.emission_energy_multiplier = 0.4
	_box(Vector3(w * 0.35, 0.35, th + 0.02), Vector3(0, h * 0.22, 0), glass)

func _box(size: Vector3, pos: Vector3, m: Material, col := false) -> void:
	var mi := MeshInstance3D.new()
	var b := BoxMesh.new()
	b.size = size
	mi.mesh = b
	mi.material_override = m
	mi.position = pos
	panel.add_child(mi)
	if col:
		var cs := CollisionShape3D.new()
		var s := BoxShape3D.new()
		s.size = size
		cs.shape = s
		cs.position = pos
		panel.add_child(cs)

# milieu de l'ouverture à hauteur de poitrine
func use_point() -> Vector3:
	return global_transform * Vector3(0, 1.2, 0)

func near(p: Vector3) -> bool:
	var u := use_point()
	return Vector2(p.x - u.x, p.z - u.z).length() < maxf(REACH, w / 2 + 1.0) and absf(p.y + 1.0 - u.y) < 2.2

func label() -> String:
	if locked: return ""
	return "fermer la porte" if is_open else "ouvrir la porte"

# quelqu'un dans l'encadrement ? on ne referme pas sur lui
func _blocked() -> bool:
	for f in get_tree().get_nodes_in_group("fighters"):
		var lp := to_local((f as Node3D).global_position)
		if absf(lp.x) < w / 2 + 0.4 and absf(lp.z) < 0.7 and lp.y > -1.0 and lp.y < h: return true
	return false

func toggle() -> bool:
	if locked: return false
	if is_open and _blocked():
		Sfx.at("refus", use_point(), -3.0, 1.0, 5.0)
		return false
	set_open(not is_open)
	Net.dit("porte", [self, is_open])
	return true

func set_open(o: bool, instant := false) -> void:
	if o == is_open and not instant: return
	is_open = o
	if _tw: _tw.kill()
	var x := Vector3(0, h / 2, 0) + (axe * slide if o else Vector3.ZERO)
	if instant:
		panel.position = x
	else:
		_tw = create_tween()
		_tw.tween_property(panel, "position", x, TIME).set_trans(Tween.TRANS_SINE)
		Sfx.at("door", use_point(), 0.0, 1.0 if o else 0.97, 6.0)
	changed.emit(o)
