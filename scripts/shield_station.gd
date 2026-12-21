class_name ShieldStation
extends Node3D
# Borne de recharge des boucliers (dans les bâtiments : modules d'habitation, bunker, modules de départ).
# Il suffit de rester à côté : le bouclier remonte, même s'il était complètement vide.
# Colonne sombre, anneaux bleus qui tournent, cœur lumineux qui pulse plus fort pendant une recharge.

const REACH := 1.9
const RATE := 22.0          # points de bouclier par seconde

var core_mat: StandardMaterial3D
var light: OmniLight3D
var rings: Array[Node3D] = []
var busy := 0.0
var t := 0.0
var _acc := {}              # combattant -> fraction de point en attente
var hum: AudioStreamPlayer3D

static func place(parent: Node3D, pos: Vector3, yaw := 0.0) -> ShieldStation:
	var s := ShieldStation.new()
	s.position = pos
	s.rotation.y = yaw
	parent.add_child(s)
	return s

func _mesh(m: Mesh, mat: Material, p: Vector3, rot := Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = m
	mi.material_override = mat
	mi.position = p
	mi.rotation = rot
	add_child(mi)
	return mi

func _ready() -> void:
	add_to_group("shield_stations")
	var dark := StandardMaterial3D.new()
	dark.albedo_color = Color("2b2f36")
	dark.metallic = 0.7
	dark.roughness = 0.4
	var blue := StandardMaterial3D.new()
	blue.albedo_color = Color(0.1, 0.3, 0.6)
	blue.emission_enabled = true
	blue.emission = Color(0.3, 0.7, 1.0)
	blue.emission_energy_multiplier = 2.5
	core_mat = StandardMaterial3D.new()
	core_mat.albedo_color = Color(0.6, 0.9, 1.0, 0.7)
	core_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	core_mat.emission_enabled = true
	core_mat.emission = Color(0.35, 0.75, 1.0)
	core_mat.emission_energy_multiplier = 2.0
	# socle + colonne + chapeau (solide)
	var body := StaticBody3D.new()
	add_child(body)
	var cs := CollisionShape3D.new()
	var cy := CylinderShape3D.new()
	cy.radius = 0.32
	cy.height = 1.7
	cs.shape = cy
	cs.position.y = 0.85
	body.add_child(cs)
	var base := CylinderMesh.new()
	base.top_radius = 0.38
	base.bottom_radius = 0.45
	base.height = 0.2
	_mesh(base, dark, Vector3(0, 0.1, 0))
	var col := CylinderMesh.new()
	col.top_radius = 0.16
	col.bottom_radius = 0.2
	col.height = 1.5
	_mesh(col, dark, Vector3(0, 0.9, 0))
	var cap := CylinderMesh.new()
	cap.top_radius = 0.2
	cap.bottom_radius = 0.32
	cap.height = 0.14
	_mesh(cap, dark, Vector3(0, 1.72, 0))
	# cœur lumineux
	var core := SphereMesh.new()
	core.radius = 0.17
	core.height = 0.34
	_mesh(core, core_mat, Vector3(0, 1.95, 0))
	# anneaux
	for k in 3:
		var tm := TorusMesh.new()
		tm.inner_radius = 0.26 - k * 0.03
		tm.outer_radius = 0.3 - k * 0.03
		tm.rings = 24
		var r := Node3D.new()
		r.position.y = 0.6 + k * 0.45
		add_child(r)
		var mi := MeshInstance3D.new()
		mi.mesh = tm
		mi.material_override = blue
		r.add_child(mi)
		rings.append(r)
	# panneau « BOUCLIER »
	var l := Label3D.new()
	l.text = "BOUCLIER"
	l.font_size = 40
	l.pixel_size = 0.004
	l.modulate = Color(0.55, 0.85, 1.0)
	l.outline_size = 6
	l.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	l.position.y = 2.35
	add_child(l)
	light = OmniLight3D.new()
	light.light_color = Color(0.4, 0.75, 1.0)
	light.light_energy = 0.8
	light.omni_range = 3.5
	light.position.y = 1.9
	add_child(light)
	for mi in find_children("*", "MeshInstance3D", true, false):
		(mi as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func _process(dt: float) -> void:
	t += dt
	busy = maxf(0.0, busy - dt)
	var p := global_position
	for f in get_tree().get_nodes_in_group("fighters"):
		var fi := f as Fighter
		if not fi.alive or fi.shield_max() <= 0 or fi.sh >= fi.shield_max(): continue
		var fp := fi.global_position
		if Vector2(fp.x - p.x, fp.z - p.z).length() > REACH or absf(fp.y - p.y) > 1.5: continue
		var a: float = _acc.get(fi, 0.0) + RATE * dt
		var n := int(a)
		_acc[fi] = a - n
		if not Net.client(): fi.sh = mini(fi.shield_max(), fi.sh + n)      # en ligne, l hôte compte
		busy = 0.3
		if fi is Player:
			(fi as Player).charging_t = 0.2
			if fi.sh >= fi.shield_max(): Sfx.ui("beep", -8.0, 1.5)
	# animation : plus rapide et plus lumineux pendant une recharge
	var k := 1.0 if busy > 0.0 else 0.0
	for i in rings.size():
		rings[i].rotation.y += dt * (1.0 + 4.0 * k) * (1.0 if i % 2 == 0 else -1.0)
		rings[i].position.y = 0.6 + i * 0.45 + sin(t * 2.0 + i) * 0.03
	core_mat.emission_energy_multiplier = 2.0 + 3.0 * k + sin(t * (3.0 + 8.0 * k)) * 0.6
	light.light_energy = 0.8 + 1.6 * k
	if k > 0.0 and hum == null:
		hum = Sfx.attach("borne", self, -8.0, 3.0)
	elif k == 0.0 and hum != null:
		hum.queue_free()
		hum = null
