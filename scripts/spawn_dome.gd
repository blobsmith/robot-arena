class_name SpawnDome
extends StaticBody3D
# Dôme de protection d un module de départ.
# - arrête les tirs venus de l extérieur (il est sur la couche des tirs, pas sur celle des déplacements)
# - pâlit avec le temps, et chaque tir arrêté l use (il pâlit plus vite si on le mitraille)
# - se brise aussitôt si quelqu un tire depuis l intérieur : il sert à sortir, pas à camper

const LIFE := 12.0          # durée sans tirs (après ouverture de la porte)
const WEAR := 1.0 / 450.0   # usure par point de dégât arrêté

var R := 10.0
var strength := 0.0          # 0..1 : 0 = plus de dôme
var hold := 0.0              # tant que la porte est fermée, le dôme ne faiblit pas
var flash := 0.0
var hit_t := 1.0
var breaking := 0.0
var owner_f: Fighter = null
var mesh: MeshInstance3D
var cs: CollisionShape3D

func _ready() -> void:
	add_to_group("spawn_domes")
	collision_layer = 0
	collision_mask = 0
	mesh = MeshInstance3D.new()
	var s := SphereMesh.new()
	s.radius = 1.0
	s.height = 2.0
	s.radial_segments = 64
	s.rings = 32
	mesh.mesh = s
	var m := ShaderMaterial.new()
	m.shader = preload("res://shaders/spawn_dome.gdshader")
	mesh.material_override = m
	mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mesh.scale = Vector3.ONE * R
	add_child(mesh)
	cs = CollisionShape3D.new()
	var sp := SphereShape3D.new()
	sp.radius = R
	cs.shape = sp
	add_child(cs)
	mesh.visible = false

func active() -> bool:
	return strength > 0.0 and breaking <= 0.0

func contains(p: Vector3) -> bool:
	return p.distance_to(global_position) < R - 0.05

# allume le dôme pour un nouvel occupant (porte fermée pendant wait s)
func raise(f: Fighter, wait: float) -> void:
	owner_f = f
	strength = 1.0
	hold = wait
	breaking = 0.0
	flash = 1.0
	hit_t = 1.0
	collision_layer = 2     # même couche que les persos : les tirs le touchent, les déplacements non
	mesh.visible = true

# un tir (ou un souffle) arrêté au point p
func absorb(p: Vector3, dmg: float) -> void:
	if not active(): return
	strength -= dmg * WEAR
	flash = 1.0
	hit_t = 0.0
	mesh.set_instance_shader_parameter("hit", (p - global_position) / R)
	Fx.spark(p, (p - global_position).normalized(), Color(0.4, 0.75, 1.0))
	Sfx.at("dome_hit", p, 0.0, 1.0, 12.0)
	if strength <= 0.0: collapse()

func take_damage(dmg: float, _melee := false) -> void:
	absorb(global_position + Vector3(0, R * 0.6, 0), dmg)

func collapse() -> void:
	if breaking > 0.0 or not mesh.visible: return
	breaking = 0.45
	Sfx.at("dome_break", global_position + Vector3(0, 3, 0), 4.0, 1.0, 20.0)
	collision_layer = 0
	flash = 1.6
	for k in 10:
		var a := randf() * TAU
		var e := randf_range(0.1, 1.2)
		var p := global_position + Vector3(cos(a) * cos(e), sin(e), sin(a) * cos(e)) * R
		Fx.spark(p, (p - global_position).normalized(), Color(0.45, 0.8, 1.0), 4)

func _process(dt: float) -> void:
	if not mesh.visible: return
	hit_t = minf(1.0, hit_t + dt * 1.5)
	flash = maxf(0.0, flash - dt * 2.0)
	if breaking > 0.0:
		breaking -= dt
		strength = maxf(0.0, strength - dt * 3.0)
		if breaking <= 0.0:
			strength = 0.0
			mesh.visible = false
	elif hold > 0.0:
		hold -= dt
	else:
		strength -= dt / LIFE
		if strength <= 0.0:
			strength = 0.0
			collision_layer = 0
			mesh.visible = false
	# les autres combattants ne peuvent pas entrer tant que le dôme tient
	if active():
		for f in get_tree().get_nodes_in_group("fighters"):
			var fi := f as Fighter
			if fi == owner_f or not fi.alive: continue
			var d := fi.global_position - global_position
			d.y = 0.0
			if d.length() < R - 0.2:
				var n := d.normalized() if d.length() > 0.01 else Vector3.RIGHT
				fi.global_position = Vector3(global_position.x, fi.global_position.y, global_position.z) + n * (R - 0.2)
	mesh.set_instance_shader_parameter("strength", strength)
	mesh.set_instance_shader_parameter("flash", flash)
	mesh.set_instance_shader_parameter("hit_t", hit_t)

# ---------------- aides pour les autres scripts

# un combattant tire : s il est dans un dôme actif, le dôme se brise
static func on_shot(f: Fighter) -> void:
	for d in f.get_tree().get_nodes_in_group("spawn_domes"):
		var sd := d as SpawnDome
		if sd.active() and sd.contains(f.global_position + Vector3(0, 1, 0)): sd.collapse()

# dôme actif qui protège « to » d un souffle venu de « from » (null sinon)
static func shelter(tree: SceneTree, from: Vector3, to: Vector3) -> SpawnDome:
	for d in tree.get_nodes_in_group("spawn_domes"):
		var sd := d as SpawnDome
		if sd.active() and sd.contains(to) and not sd.contains(from): return sd
	return null
