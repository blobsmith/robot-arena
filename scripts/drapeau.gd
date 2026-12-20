class_name Drapeau
extends Node3D
# Drapeau d un camp (mode Drapeau). Il est à la base, porté par un adversaire, tombé au sol ou planté à la navette.

enum {BASE, PORTE, SOL, PLANTE}
const OUBLI := 25.0          # secondes au sol avant de rentrer tout seul

var camp := 1
var etat := BASE
var porteur: Fighter = null
var maison := Vector3.ZERO
var sol_t := 0.0
var _toile: ShaderMaterial
var _rayon: MeshInstance3D
var _lum: OmniLight3D

func _init(c: int, p: Vector3) -> void:
	camp = c
	maison = p

func _ready() -> void:
	var mat := MeshInstance3D.new()
	var cy := CylinderMesh.new()
	cy.top_radius = 0.045
	cy.bottom_radius = 0.06
	cy.height = 3.6
	cy.radial_segments = 10
	mat.mesh = cy
	mat.position.y = 1.8
	mat.material_override = SpawnModule._m("hampe", Color("c9ccd2"), 0.35, 0.8)
	add_child(mat)
	var pl := PlaneMesh.new()
	pl.size = Vector2(1.9, 1.15)
	pl.subdivide_width = 20
	pl.subdivide_depth = 4
	pl.orientation = PlaneMesh.FACE_Z
	pl.center_offset = Vector3(0.97, 0, 0)
	var t := MeshInstance3D.new()
	t.mesh = pl
	t.position.y = 2.95
	_toile = ShaderMaterial.new()
	_toile.shader = load("res://shaders/drapeau.gdshader")
	t.material_override = _toile
	add_child(t)
	# colonne de lumière : on le repère de loin
	_rayon = MeshInstance3D.new()
	var r := CylinderMesh.new()
	r.top_radius = 0.3
	r.bottom_radius = 0.12
	r.height = 90.0
	r.radial_segments = 16
	r.cap_top = false
	r.cap_bottom = false
	_rayon.mesh = r
	_rayon.position.y = 49.0      # commence au-dessus de la toile
	_rayon.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	_rayon.material_override = m
	add_child(_rayon)
	_lum = OmniLight3D.new()
	_lum.omni_range = 7.0
	_lum.light_energy = 1.6
	_lum.position.y = 2.6
	add_child(_lum)
	teinte(Duel.couleur(camp))
	global_position = maison

func teinte(c: Color) -> void:
	_toile.set_shader_parameter("couleur", c)
	(_rayon.material_override as StandardMaterial3D).albedo_color = Color(c, 0.13)
	_lum.light_color = c

func rentre() -> void:
	etat = BASE
	porteur = null
	_pose(maison)

func tombe(y: float) -> void:
	etat = SOL
	porteur = null
	sol_t = OUBLI
	_pose(Vector3(global_position.x, y, global_position.z))

func prends(f: Fighter) -> void:
	etat = PORTE
	porteur = f

func plante(p: Vector3) -> void:
	etat = PLANTE
	porteur = null
	_pose(p)

func _pose(p: Vector3) -> void:
	transform = Transform3D(Basis.IDENTITY, p)
	_rayon.visible = true

# porté : dans le dos, penché vers l arrière et vers la gauche, pour ne pas gêner la visée
func suis() -> void:
	var f := porteur
	var b := Basis(Vector3.UP, f.yaw)         # z = devant, x = gauche
	global_position = f.global_position + Vector3.UP * f.h * 0.5 - b.z * f.radius * f.bulk * 0.7 + b.x * 0.3
	global_basis = (b * Basis(Vector3.FORWARD, 0.3) * Basis(Vector3.RIGHT, -0.15)).scaled(Vector3.ONE * 0.55)
	_rayon.visible = false
