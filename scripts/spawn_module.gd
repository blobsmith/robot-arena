class_name SpawnModule
extends Node3D
# Module de départ : petit bâtiment fermé où un combattant apparaît (début de partie et réapparition).
# La porte coulissante s ouvre au bout de quelques secondes ; un dôme bleu protège les abords
# pendant la sortie (voir SpawnDome). Repère local : la porte est du côté +Z, le sol intérieur à y = 0.

const W := 3.0        # demi-largeur intérieure
const H := 4.2        # hauteur intérieure
const DOOR_W := 2.8
const DOOR_H := 3.6
const T := 0.3        # épaisseur des murs

var door: SlideDoor
var door_lamp: StandardMaterial3D
var door_light: OmniLight3D
var dome: SpawnDome
var open_t := -1.0     # compte à rebours avant ouverture
var is_open := false
var occupant: Fighter = null
var camp := 0          # camp à qui il sert (mode élimination)

static var _mats := {}

static func _m(key: String, c: Color, rough := 0.6, metal := 0.0, emit := 0.0) -> StandardMaterial3D:
	if _mats.has(key): return _mats[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = rough
	m.metallic = metal
	if emit > 0.0:
		m.emission_enabled = true
		m.emission = c
		m.emission_energy_multiplier = emit
	_mats[key] = m
	return m

func _box(body: Node3D, size: Vector3, pos: Vector3, mat: Material, rot := Vector3.ZERO, col := true) -> void:
	var mi := MeshInstance3D.new()
	var b := BoxMesh.new()
	b.size = size
	mi.mesh = b
	mi.material_override = mat
	mi.position = pos
	mi.rotation = rot
	body.add_child(mi)
	if col:
		var cs := CollisionShape3D.new()
		var s := BoxShape3D.new()
		s.size = size
		cs.shape = s
		cs.position = pos
		cs.rotation = rot
		body.add_child(cs)

# ground : hauteur du sol (x, z monde) -> y
func build(ground: Callable) -> void:
	var white := _m("white", Color("e3ded3"), 0.5, 0.1)
	var dark := _m("dark", Color("34373d"), 0.5, 0.6)
	var orange := _m("orange", Color("e2692a"), 0.55)
	var floor_m := _m("floor", Color("55585e"), 0.8, 0.3)
	var lamp := _m("lamp", Color("bfe6ff"), 0.3, 0.0, 3.0)
	var body := StaticBody3D.new()
	body.collision_layer = 1
	add_child(body)
	var o := W + T
	# socle (descend sous le sol pour suivre le terrain)
	_box(body, Vector3(o * 2 + 0.6, 3.0, o * 2 + 0.6), Vector3(0, -1.5, 0), dark)
	_box(body, Vector3(W * 2, 0.04, W * 2), Vector3(0, 0.02, 0), floor_m, Vector3.ZERO, false)
	# murs
	_box(body, Vector3(o * 2, H, T), Vector3(0, H / 2, -W - T / 2), white)
	_box(body, Vector3(T, H, o * 2), Vector3(-W - T / 2, H / 2, 0), white)
	_box(body, Vector3(T, H, o * 2), Vector3(W + T / 2, H / 2, 0), white)
	var side := (o * 2 - DOOR_W) / 2
	for sx in [-1, 1]:
		_box(body, Vector3(side, H, T), Vector3(sx * (DOOR_W / 2 + side / 2), H / 2, W + T / 2), white)
	_box(body, Vector3(DOOR_W, H - DOOR_H, T), Vector3(0, DOOR_H + (H - DOOR_H) / 2, W + T / 2), white)
	# toit + bandeau orange
	_box(body, Vector3(o * 2 + 0.3, 0.35, o * 2 + 0.3), Vector3(0, H + 0.17, 0), dark)
	for k in 4:
		var a := k * PI / 2
		_box(body, Vector3(o * 2 + 0.02, 0.35, 0.05), Vector3(sin(a), 0, cos(a)) * (o + 0.01) + Vector3(0, H - 0.6, 0), orange, Vector3(0, a, 0), false)
	# cadre de porte
	# (décalé de 3 cm vers l ouverture et un peu plus haut : aucune face au même endroit que le mur -> pas de scintillement)
	var frame_m := _m("frame", Color("3a3d44"), 0.65, 0.25)
	for sx in [-1, 1]:
		_box(body, Vector3(0.18, DOOR_H + 0.03, 0.45), Vector3(sx * (DOOR_W / 2 + 0.06), DOOR_H / 2 + 0.015, W + T / 2), frame_m, Vector3.ZERO, false)
	# plafonnier
	_box(body, Vector3(2.0, 0.06, 0.4), Vector3(0, H - 0.04, 0), lamp, Vector3.ZERO, false)
	var il := OmniLight3D.new()
	il.light_color = Color("cfe8ff")
	il.light_energy = 1.4
	il.omni_range = 7.0
	il.position = Vector3(0, H - 0.6, 0)
	add_child(il)
	# borne de recharge des boucliers dans le coin du fond
	ShieldStation.place(self, Vector3(W - 0.55, 0.04, -W + 0.55))
	# porte coulissante (glisse vers +X, devant le mur)
	door = SlideDoor.make(self, Vector3(0, 0, W + T + 0.1), Vector3(DOOR_W, DOOR_H, 0.16), DOOR_W + 0.1, white, orange)
	door.changed.connect(_set_lamp)
	# voyant au-dessus de la porte : rouge fermé, vert ouvert
	door_lamp = StandardMaterial3D.new()
	door_lamp.emission_enabled = true
	door_lamp.emission_energy_multiplier = 4.0
	_box(body, Vector3(0.9, 0.16, 0.12), Vector3(0, DOOR_H + 0.25, W + T + 0.08), door_lamp, Vector3.ZERO, false)
	door_light = OmniLight3D.new()
	door_light.omni_range = 4.0
	door_light.light_energy = 1.2
	door_light.position = Vector3(0, DOOR_H + 0.4, W + T + 0.6)
	add_child(door_light)
	_set_lamp(false)
	# rampe jusqu au sol devant la porte
	var out := global_transform * Vector3(0, 0, W + T + 3.0)
	var drop := global_position.y - (ground.call(out.x, out.z) as float)
	if drop > 0.15:
		var L := sqrt(9.0 + drop * drop)
		var ang := atan2(drop, 3.0)
		_box(body, Vector3(DOOR_W + 0.4, 0.3, L), Vector3(0, -drop / 2 - 0.15, W + T + 1.5), floor_m, Vector3(ang, 0, 0))
	BuildingSkin.dress("sas_de_depart", self)
	# dôme
	dome = SpawnDome.new()
	dome.position = Vector3(0, 1.0, 0)
	add_child(dome)

func _set_lamp(open: bool) -> void:
	var c := Color("4dff7a") if open else Color("ff3b2f")
	door_lamp.albedo_color = c
	door_lamp.emission = c
	door_light.light_color = c

func free_for_spawn() -> bool:
	return not dome.active() and open_t < 0.0

# point de sortie, devant la rampe
func exit_point() -> Vector3:
	return global_transform * Vector3(0, 0, W + T + 5.5)

# place f dans le module, porte fermée, et allume le dôme
func occupy(f: Fighter, wait: float) -> void:
	occupant = f
	_close()
	open_t = wait
	f.global_position = global_transform * Vector3(0, 0.3, -0.8)
	f.velocity = Vector3.ZERO
	var fw := global_basis.z
	f.yaw = atan2(fw.x, fw.z)
	dome.raise(f, wait)

# remet le module au repos (changement de mode juste avant le début de la partie)
func vider() -> void:
	occupant = null
	open_t = -1.0
	dome.owner_f = null
	dome.strength = 0.0
	dome.collision_layer = 0
	dome.mesh.visible = false

func _close() -> void:
	is_open = false
	door.locked = true
	door.set_open(false, true)

func _process(dt: float) -> void:
	if open_t >= 0.0:
		open_t -= dt
		if open_t < 0.0:
			is_open = true
			door.locked = false
			Sfx.at("beep", door.use_point() + Vector3(0, 1, 0), -2.0, 1.0, 5.0)
			door.set_open(true)
