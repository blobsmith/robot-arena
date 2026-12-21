class_name Duel
extends Node
# Mode « Élimination » : deux camps de 4 (le joueur et 3 robots alliés contre 4 robots). Le premier camp qui atteint
# le nombre d éliminations choisi dans le menu (Settings.but) gagne.
# La carte est celle de la mission ; la mission, les tourelles, les drones et le rover sont seulement mis de côté.

const NOUS := 1      # camp du joueur (vert)
const EUX := 2       # camp adverse (rouge)
const EQUIPES := {NOUS: ["soldat", "eclaireur", "tireur"], EUX: ["soldat", "eclaireur", "tireur", "commando"]}
# modules de départ de chaque côté de la Base Arès (indices dans Mars.SPAWNS), à peu près à la même distance du centre
const OUEST := [1, 5, 7, 9]
const EST := [0, 4, 8, 10]

var retour := 3.5    # secondes avant de réapparaître (joueur et robots)
var main: Node3D
var player: Player
var score := {NOUS: 0, EUX: 0}
var stats := {}      # combattant -> [éliminations, pertes]
var camps := {}      # camp -> modules de départ
var fini := false
var gagne := false

static func couleur(camp: int) -> Color:
	return Ui.VERT if camp == NOUS else Ui.ROUGE

func _init(m: Node3D) -> void:
	main = m
	player = m.player

func _ready() -> void:
	_range_mission()
	for m: SpawnModule in main.modules: m.vider()
	_cotes(randf() < 0.5)
	# équipes : on reprend les robots déjà créés, ceux qui restent sont retirés
	var libres := []
	for n in main.get_tree().get_nodes_in_group("fighters"):
		if n is Bot: libres.append(n)
	_enrole(player, NOUS)
	for c: int in [NOUS, EUX]:
		for k: String in EQUIPES[c]:
			for b: Bot in libres:
				if b.kind == k:
					libres.erase(b)
					b.duel = self
					_enrole(b, c)
					break
	for b: Bot in libres:
		b.remove_from_group("fighters")
		b.queue_free()
	for f: Fighter in stats:
		f.global_position = abri(f)
		main._spawn_in(f, main.START_WAIT)

# de quel côté de la carte part chaque camp
func _cotes(nous_ouest: bool) -> void:
	var mods: Array = main.modules
	for c: int in [NOUS, EUX]:
		camps[c] = []
		for i: int in (OUEST if (c == NOUS) == nous_ouest else EST):
			camps[c].append(mods[i])
			(mods[i] as SpawnModule).camp = c

func _enrole(f: Fighter, c: int) -> void:
	f.team = c
	f.habille_camp()
	stats[f] = [0, 0]

# la mission et les dangers neutres : seuls les deux camps comptent
func _range_mission() -> void:
	var eg: Endgame = main.endgame
	if eg: eg.mettre_de_cote()
	main.endgame = null
	player.endgame = null
	main.ui.endgame = null
	main.ui.carte.endgame = null
	main.ui.duel = self
	main.ui.carte.duel = self
	for n in main.get_children():
		if n is Turret or n is Drone or n is DroneStation:
			for g in n.get_groups(): n.remove_from_group(g)
			n.queue_free()

# module de départ libre de ce camp, le plus loin possible des adversaires
func module(f: Fighter) -> SpawnModule:
	var best: SpawnModule = null
	var bd := -1.0
	for m: SpawnModule in camps[f.team]:
		if not m.free_for_spawn(): continue
		var d := 400.0 + randf() * 30.0
		for e: Fighter in stats:
			if e.alive and e.team != f.team: d = minf(d, e.global_position.distance_to(m.global_position) + randf() * 30.0)
		if d > bd:
			bd = d
			best = m
	return best

# f vient d être placé (dans le module m, ou devant si m est null) ; sert au jeu en ligne
func apparu(_f: Fighter, _m: SpawnModule, _attente: float) -> void:
	pass

# tous les modules du camp sont pris : on réapparaît devant l un d eux
func abri(f: Fighter) -> Vector3:
	var m: SpawnModule = camps[f.team].pick_random()
	return m.exit_point() + Vector3(randf_range(-2, 2), 1.0, randf_range(-2, 2))

# où va un robot qui ne voit personne : vers un adversaire, à peu près
func cap(b: Bot) -> Vector3:
	var best := Vector3.ZERO
	var bd := INF
	for e: Fighter in stats:
		if e.team == b.team or not e.alive: continue
		var d := e.global_position.distance_to(b.global_position) * randf_range(0.7, 1.4)
		if d < bd:
			bd = d
			best = e.global_position
	return best + Vector3(randf_range(-12, 12), 0, randf_range(-12, 12))

# pour le mode Drapeau (voir Capture) : délai entre deux directions, foncer en se battant, ignorer les armes au sol
func cadence() -> float: return randf_range(4.0, 7.0)
func fonce(_b: Bot) -> bool: return false
func sans_butin(_b: Bot) -> bool: return false
func portee(_b: Bot) -> float: return Bot.VIEW      # distance à laquelle il engage le combat

func elimine(by: Fighter, v: Fighter) -> void:
	if fini: return
	stats[v][1] += 1
	if by == null or not stats.has(by) or by.team == v.team: return
	stats[by][0] += 1
	score[by.team] += 1
	var but := Settings.but
	var reste: int = but - score[by.team]
	if reste == 5 or reste == 1:
		main.ui.show_event(("Plus que %d pour " % reste if reste > 1 else "Dernière élimination pour ") + ("gagner" if by.team == NOUS else "les adversaires"))
	if reste <= 0: _fin(by.team == NOUS)

func _fin(g: bool) -> void:
	fini = true
	gagne = g
	print("DUEL ", score[NOUS], "-", score[EUX], " en ", Time.get_ticks_msec() / 1000, " s")
	await get_tree().create_timer(1.4, false).timeout
	main._open_fin()

# tableau d un camp, meilleurs d abord : [nom, éliminations, pertes, c est le joueur]
func tableau(c: int) -> Array:
	var l := []
	for f: Fighter in stats:
		if f.team == c: l.append(["Toi" if f == player else f.fname, stats[f][0], stats[f][1], f == player])
	l.sort_custom(func(a: Array, b: Array) -> bool: return a[1] > b[1] or (a[1] == b[1] and a[2] < b[2]))
	return l
