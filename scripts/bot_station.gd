class_name BotStation
extends Bot
# Robot de la station : il suit une carte de navigation (escaliers, passerelles) au lieu des chemins de la Lune.

var garde := Vector3.INF     # le poste autour duquel il se promène
var rayon := 16.0
var traque: Fighter = null   # il se promène autour de lui et non d un poste
var _but := Vector3.INF
var _route := PackedVector3Array()
var _route_t := 0.0

func _ready() -> void:
	bornes = INF
	super()

func allied(f: Fighter) -> bool: return f is Bot      # tous du même camp ici

func _flane() -> Vector3:
	if garde == Vector3.INF: garde = global_position
	if traque and traque.alive: garde = traque.global_position
	var p := garde + Vector3(randf_range(-rayon, rayon), 0, randf_range(-rayon, rayon))
	if NavigationServer3D.map_get_iteration_id(get_world_3d().navigation_map) == 0: return global_position      # la carte n est pas encore prête
	_but = NavigationServer3D.map_get_closest_point(get_world_3d().navigation_map, p)
	_route_t = 0.0
	return _but

func _loot_goal() -> Vector3:
	var g := super()
	if g != Vector3.INF: _but = g
	return g

func _vers(x: float, z: float) -> Vector2:
	var b := _but if _but != Vector3.INF and Vector2(_but.x - x, _but.z - z).length() < 1.0 else Vector3(x, global_position.y, z)
	return _pas(b)

# direction du prochain point de la route vers b
func _pas(b: Vector3) -> Vector2:
	var ici := global_position
	_route_t -= get_physics_process_delta_time()
	if _route_t <= 0.0 or _route.is_empty():
		_route_t = randf_range(0.4, 0.6)
		_route = NavigationServer3D.map_get_path(get_world_3d().navigation_map, ici, b, true)
	while _route.size() > 1 and Vector2(_route[0].x - ici.x, _route[0].z - ici.z).length() < 0.8: _route.remove_at(0)
	var c := _route[0] if _route.size() else b
	return Vector2(c.x - ici.x, c.z - ici.z)

# la cible est cachée : il la rejoint par la route au lieu de pousser contre un mur
func _approche(cible: Fighter, mv: Vector2) -> Vector2:
	if vis or abri_t > 0.0: return mv
	var d := _pas(cible.global_position)
	return d.normalized() if d.length() > 0.5 else mv
