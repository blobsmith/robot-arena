class_name Chasse
extends Node
# Un rover lancé s entend de loin. Au bout de quelques secondes les robots placés devant viennent lui couper la route
# et un ou plusieurs drones le prennent en chasse : contourner la carte au volant ne suffit plus à éviter le combat.
# Mission seulement (dans les modes à deux camps, les rovers ne roulent pas).

const VITE := 8.0                      # m/s : au-dessous, le rover est discret
const DELAI := [9.0, 6.0, 4.0]         # secondes à vive allure avant l alerte (selon la difficulté)
const ROBOTS := [3, 4, 6]
const DRONES := [1, 1, 2]
const RENFORT := [12.0, 9.0, 6.0]      # secondes entre deux robots qui sortent du bâtiment devant lequel le rover va passer
const PORTEE := 150.0                  # un drone plus loin que ça ne vient pas

var joueur: Player
var bruit := 0.0
var alerte := false
var _t := 0.0
var _renfort := 0.0

func _init(p: Player) -> void:
	joueur = p

func _physics_process(dt: float) -> void:
	if Settings.mode != 0 or not is_instance_valid(joueur): return
	var r := joueur.riding if joueur.alive else null
	var max_b := float(Settings.diff(DELAI))
	if r and absf(r.spd) > VITE: bruit = minf(bruit + dt, max_b + 6.0)
	else: bruit = maxf(bruit - dt * 1.5, 0.0)      # à l arrêt ou à pied, on se fait oublier
	if bruit <= 0.0 or r == null: alerte = false
	elif bruit >= max_b and not alerte:
		alerte = true
		_t = 0.0
		_renfort = 0.0
		var eg = get_tree().get_first_node_in_group("endgame")
		if eg and eg.has_method("announce"): eg.announce("Le rover s’entend de loin : ils te prennent en chasse !")
	if not alerte: return
	_t -= dt
	_renfort -= dt
	if _t > 0.0: return
	_t = 1.0
	_couper(r)
	_drones()
	if _renfort <= 0.0 and _sortir(r): _renfort = float(Settings.diff(RENFORT))

# les robots les plus proches de l endroit où le rover va passer, dans quelques secondes
func _couper(r: Buggy) -> void:
	var ici := r.global_position
	var l := []
	for n in get_tree().get_nodes_in_group("fighters"):
		var b := n as Bot
		if b == null or not b.alive or b.target or b.exit_pt != Vector3.INF: continue
		var but := Vector3.INF
		var retard := INF
		for s: float in [3.0, 5.0, 8.0, 12.0]:      # premier point de la route qu il peut atteindre à temps, sinon le moins en retard
			var p := ici + r.velocity * s
			p.x = clampf(p.x, -160.0, 160.0)
			p.z = clampf(p.z, -160.0, 160.0)
			var e := maxf(0.0, p.distance_to(b.global_position) - 35.0) / float(b.K.speed) - s
			if e < retard:
				retard = e
				but = p
			if e <= 0.0: break
		l.append([retard, b, but])
	l.sort_custom(func(a: Array, c: Array) -> bool: return a[0] < c[0])
	for e: Array in l.slice(0, int(Settings.diff(ROBOTS))):
		var b: Bot = e[1]
		b.chasse = 2.5
		b.wx = e[2].x
		b.wz = e[2].z

# un robot inoccupé et loin de tout est rappelé : il ressort du bâtiment le plus proche de la route, devant le rover
func _sortir(r: Buggy) -> bool:
	var ici := r.global_position
	var cap := r.velocity.normalized()
	var mod: SpawnModule = null
	var dm := 75.0
	for m: SpawnModule in get_tree().get_nodes_in_group("spawn_modules"):
		var v := m.global_position - ici
		var loin := v.dot(cap)
		if loin < 70.0 or loin > 190.0 or not m.free_for_spawn(): continue
		var ecart := (v - cap * loin).length()
		if ecart < dm:
			dm = ecart
			mod = m
	if mod == null: return false
	var bot: Bot = null
	var db := 110.0
	for n in get_tree().get_nodes_in_group("fighters"):
		var b := n as Bot
		if b == null or not b.alive or b.target or b.has_box or b.exit_pt != Vector3.INF: continue
		var d := b.global_position.distance_to(ici)
		if d > db and b.global_position.distance_to(mod.global_position) > 60.0:
			db = d
			bot = b
	if bot == null: return false
	mod.occupy(bot, 0.6)
	bot.leave_module(mod.exit_point(), 0.9)
	return true

func _drones() -> void:
	var l := []
	for n in get_tree().get_nodes_in_group("drones"):
		var d := n as Drone
		if d == null or not d.alive or d.state == Drone.DOCK or d.state == Drone.RETURN: continue
		var e := d.global_position.distance_to(joueur.global_position)
		if e < PORTEE and (d.target == null or d.target == joueur): l.append([e - (60.0 if d.chasse > 0.0 else 0.0), d])      # on garde le même
	l.sort_custom(func(a: Array, c: Array) -> bool: return a[0] < c[0])
	for e: Array in l.slice(0, int(Settings.diff(DRONES))):
		var d: Drone = e[1]
		d.target = joueur
		d.chasse = 2.5
