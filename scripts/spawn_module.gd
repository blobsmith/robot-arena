class_name SpawnModule
extends Node3D
# Sortie des robots : bâtiment où un combattant apparaît (début de partie et réapparition). Quatre sortes :
# bras de l usine de robots (un sas entre le hall et le dehors ; le bâtiment est posé par Zones), capsule sur son berceau, silo (un plateau remonte le robot du fond de la fosse) et hangar à rampe.
# Au bout de quelques secondes la porte descend dans le sol (ou le plateau arrive en haut) ; un dôme bleu protège
# les abords pendant la sortie (voir SpawnDome). Repère local : la façade est du côté +Z, le sol à y = 0.

const GENRES := {
	"usine": {"depart": Vector3(0, 0.35, -2.0), "sortie": 16.5, "rayon": 16.0,
		"porte": [Vector3(0, 0.3, 5.0), Vector3(5.2, 3.9, 0.2), 4.1], "porte2": [Vector3(0, 0.3, -7.6), Vector3(5.2, 3.98, 0.2), 4.2],
		"dome": [6.0, 13.0], "borne": Vector3(-1.9, 0.32, -3.7), "voyant": Vector3(0, 4.6, 5.76), "chaud": Rect2(-2.7, -9.5, 5.4, 15.5)},
	"berceau": {"bat": "res://scripts/bat_berceau.gd", "depart": Vector3(0, 0.95, 1.0), "sortie": 10.5, "rayon": 9.5,
		"porte": [Vector3(0, 0.9, 3.32), Vector3(3.9, 3.75, 0.16), 4.5], "dome": [1.5, 10.5],
		"borne": Vector3(-1.6, 0.9, 0.1), "voyant": Vector3(0, 5.0, 4.12), "chaud": Rect2(-3, -2, 6, 5.5)},
	"silo": {"bat": "res://scripts/bat_silo.gd", "depart": Vector3(0, 0.4, 0), "sortie": 15.5, "rayon": 13.0,
		"dome": [3.0, 14.0], "borne": Vector3(0, 0.02, -2.7), "voyant": Vector3(0, 7.85, -4.55), "chaud": Rect2(-5, -5, 10, 11)},
	"hangar": {"bat": "res://scripts/bat_hangar.gd", "depart": Vector3(0, 0.3, -2.5), "sortie": 15.8, "rayon": 15.0,
		"porte": [Vector3(0, 0.26, 3.1), Vector3(6.38, 4.12, 0.18), 4.3], "dome": [4.0, 14.5],
		"borne": Vector3(2.3, 0.28, -6.6), "voyant": Vector3(0, 4.66, 4.62), "chaud": Rect2(-3.2, -8, 6.4, 12)},
}

var genre := "berceau"
var G: Dictionary
var bat: Node3D
var door: SlideDoor            # null pour le silo
var door2: SlideDoor           # usine : porte du côté du hall
var door_lamp: StandardMaterial3D
var door_light: OmniLight3D
var dome: SpawnDome
var open_t := -1.0     # compte à rebours avant ouverture
var duree := 1.0       # sa valeur de départ
var is_open := false
var occupant: Fighter = null
var camp := 0          # camp à qui il sert (mode élimination)
var _fond := {}        # combattant tombé dans la fosse -> depuis combien de temps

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

func build() -> void:
	G = GENRES[genre]
	if G.has("bat"):
		bat = load(G.bat).new()
		add_child(bat)
	ShieldStation.place((bat as BatSilo).plateforme if bat is BatSilo else self, G.borne)
	for k: String in ["porte2", "porte"]:
		if not G.has(k): continue
		var p: Array = G[k]
		door2 = door
		door = SlideDoor.make(self, p[0], p[1], p[2], BaseLunaire._panneau("999b98", Vector2(1.9, 1.35), 0.3, 0.5),
			BaseLunaire._panneau("e0a11e", Vector2(0.62, 1), 0.1, 0.55, 0.0, 1, "17181a", 0.9), false, Vector3.DOWN)
	if door: door.changed.connect(_set_lamp)
	# voyant au-dessus de la sortie : rouge fermé, vert ouvert
	door_lamp = StandardMaterial3D.new()
	door_lamp.emission_enabled = true
	door_lamp.emission_energy_multiplier = 4.0
	var v := MeshInstance3D.new()
	var b := BoxMesh.new()
	b.size = Vector3(0.9, 0.16, 0.12)
	v.mesh = b
	v.material_override = door_lamp
	v.position = G.voyant
	add_child(v)
	door_light = OmniLight3D.new()
	door_light.omni_range = 4.5
	door_light.light_energy = 1.2
	door_light.position = G.voyant + Vector3(0, -0.1, 0.6)
	door_light.distance_fade_enabled = true
	door_light.distance_fade_begin = 70.0
	add_child(door_light)
	_set_lamp(false)
	dome = SpawnDome.new()
	dome.R = G.dome[1]
	dome.position = Vector3(0, 1.0, G.dome[0])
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
	return global_transform * Vector3(0, 0, G.sortie)

# à l abri du froid ?
func chaud(p: Vector3) -> bool:
	var l := to_local(p)
	return absf(l.y) < 6.5 and (G.chaud as Rect2).has_point(Vector2(l.x, l.z))

# place f dans le bâtiment, porte fermée (ou plateau en bas), et allume le dôme
func occupy(f: Fighter, wait: float) -> void:
	occupant = f
	_close()
	open_t = wait
	duree = maxf(wait, 0.1)
	var d: Vector3 = G.depart
	if bat is BatSilo:
		(bat as BatSilo).monte(0.0)
		d.y = (bat as BatSilo).plateforme.position.y + 0.05
	f.global_position = global_transform * d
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
	if bat is BatSilo: (bat as BatSilo).monte(1.0)

func _close() -> void:
	is_open = false
	_set_lamp(false)
	for d: SlideDoor in [door, door2]:
		if d == null: continue
		d.locked = true
		d.set_open(false, true)

func _physics_process(dt: float) -> void:
	if bat is BatSilo: _silo(dt)
	if open_t < 0.0: return
	open_t -= dt
	if open_t >= 0.0: return
	is_open = true
	Sfx.at("signal", global_transform * (G.voyant as Vector3), -2.0, 1.0, 5.0)
	for d: SlideDoor in [door, door2]:
		if d == null: continue
		d.locked = false
		d.set_open(true)
	if door == null: _set_lamp(true)

# le plateau remonte pendant l attente ; et celui qui a sauté dans la fosse est ramené devant la rampe
func _silo(dt: float) -> void:
	var s := bat as BatSilo
	if open_t >= 0.0:
		s.monte(smoothstep(0.0, 1.0, 1.0 - maxf(open_t - dt, 0.0) / duree))
		if is_instance_valid(occupant) and not occupant is Distant:
			var l := to_local(occupant.global_position)
			if Vector2(l.x, l.z).length() < 5.0 and l.y < s.plateforme.position.y:
				l.y = s.plateforme.position.y + 0.01
				occupant.global_position = to_global(l)
				occupant.velocity.y = maxf(occupant.velocity.y, 0.0)
		return
	if Engine.get_physics_frames() % 6: return
	for n in get_tree().get_nodes_in_group("fighters"):
		var f := n as Fighter
		var l := to_local(f.global_position)
		if f is Distant or not f.alive or l.y > -3.0 or Vector2(l.x, l.z).length() > 6.5:
			_fond.erase(f)
			continue
		_fond[f] = float(_fond.get(f, 0.0)) + dt * 6.0
		if _fond[f] > 0.8:
			_fond.erase(f)
			f.global_position = to_global(Vector3(0, 0.5, 9.0))
			f.velocity = Vector3.ZERO
			Sfx.at("signal", f.global_position, -4.0, 1.0, 5.0)
