extends Node
# Jeu en ligne (chargé automatiquement, nom « Net ») : liaison avec le relais (dossier relais/), salon, envoi et réception.
# Le PC qui crée la partie (joueur n° 1, « hôte ») est l arbitre : robots, dégâts, scores. Les autres (« clients ») affichent
# ce qu il envoie et lui signalent ce qu ils font. Tout ce qui concerne le combat lui-même est dans DuelNet.
#
# Un message = [numéro de partie, heure (ms), état (octets), événements], 20 fois par seconde au plus.
# Un événement = [destinataire, nom, ...] ; destinataire : 0 tous, +n seulement n, -n tous sauf n.

signal salon_change
signal partie_recue          # l hôte lance une partie (chez l hôte aussi)
signal perdu                 # liaison coupée pendant une partie (raison dans avis)

const VERSION := 3           # à augmenter quand les messages changent : tout le monde doit avoir le même jeu
const RELAIS := "wss://robot-arena.jpbiosmith.workers.dev"      # dossier relais/ ; relais sur ce PC : --relais=ws://127.0.0.1:8787
const CADENCE := 0.05
const MAX_JOUEURS := 8
const PAR_CAMP := 4
const REFUS := {"inconnu": "Aucune partie avec ce code", "complet": "Cette partie est complète", "en_cours": "Cette partie est déjà commencée",
	"version": "Vous n'avez pas la même version du jeu"}

var ws: WebSocketPeer = null
var etat := ""               # "" hors ligne, "connexion", "salon", "partie"
var hote := false
var moi := 0                 # numéro donné par le relais
var code := ""
var avis := ""               # dernier message à montrer dans le menu
var joueurs := {}            # numéro -> {nom, perso, camp} (camps vus par l hôte : 1 ou 2)
var but := 20
var num := 0                 # numéro de la partie en cours
var config := {}             # composition envoyée par l hôte
var duel: Node = null        # DuelNet de la partie en cours
var applique := false        # vrai pendant qu on applique un événement reçu : il ne doit pas repartir
var ping := 0
var essaye := false          # test (--net) : une seule fois

var _ev: Array = []          # événements à envoyer
var _file: Array = []        # événements reçus avant que la partie soit prête : [de, événement]
var _t := 0.0
var _attente := 0.0
var _ping_t := 0.0

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	process_priority = 200

func actif() -> bool: return etat == "partie"
func client() -> bool: return etat == "partie" and not hote
func maitre() -> bool: return etat == "partie" and hote

func _adresse() -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--relais="): return a.substr(9)
	return RELAIS

# code vide : crée une partie ; sinon rejoint celle-ci
func ouvre(c := "") -> void:
	quitte()
	avis = ""
	hote = c == ""
	but = Settings.but
	ws = WebSocketPeer.new()
	ws.inbound_buffer_size = 1 << 19
	ws.outbound_buffer_size = 1 << 18
	ws.max_queued_packets = 4096
	etat = "connexion"
	_attente = 0.0
	Input.ignore_joypad_on_unfocused_application = true      # deux jeux sur le même PC : la manette sert à la fenêtre active
	if ws.connect_to_url(_adresse() + "/partie" + ("" if hote else "?code=" + c)) != OK: _coupe("Le serveur de jeu ne répond pas")

func quitte() -> void:
	if ws: ws.close()
	ws = null
	etat = ""
	hote = false
	moi = 0
	code = ""
	joueurs = {}
	config = {}
	duel = null
	_ev.clear()
	_file.clear()
	Input.ignore_joypad_on_unfocused_application = false

func _coupe(raison: String) -> void:
	var en_jeu := actif()
	quitte()
	avis = raison
	if en_jeu: perdu.emit()
	else: salon_change.emit()

func envoie(pour: int, ev: Array) -> void:
	if ws: _ev.append([pour] + ev)

func _process(dt: float) -> void:
	if ws == null: return
	ws.poll()
	var s := ws.get_ready_state()
	while ws and ws.get_available_packet_count():
		var p := ws.get_packet()
		if ws.was_string_packet(): _relais(p.get_string_from_utf8())
		else: _recu(p)
	if ws == null: return
	if s == WebSocketPeer.STATE_CLOSED:
		_coupe("Le joueur qui a créé la partie est parti" if ws.get_close_code() == 4001 else ("Le serveur de jeu ne répond pas" if etat == "connexion" else "La connexion a été coupée"))
		return
	if etat == "connexion":
		_attente += dt
		if _attente > 12.0: _coupe("Le serveur de jeu ne répond pas")
		return
	_ping_t += dt
	if not hote and _ping_t > 2.0:
		_ping_t = 0.0
		envoie(1, ["ping", Time.get_ticks_msec()])
	_t += dt
	if _t >= CADENCE:
		_t = fmod(_t, CADENCE)
		_vide()

func _vide() -> void:
	if ws == null or ws.get_ready_state() != WebSocketPeer.STATE_OPEN: return
	var e := PackedByteArray()
	if actif() and duel and joueurs.size() > 1: e = duel.etat()
	if _ev.is_empty() and e.is_empty(): return
	if hote and joueurs.size() < 2:      # personne à qui parler
		_ev.clear()
		return
	var m := PackedByteArray([0])
	m.append_array(var_to_bytes([num, Time.get_ticks_msec(), e, _ev]))
	ws.send(m)
	_ev = []

# ---------------- messages du relais
func _relais(s: String) -> void:
	var m = JSON.parse_string(s)
	if not m is Dictionary: return
	match m.get("t"):
		"bienvenue":
			ws.set_no_delay(true)
			moi = int(m.id)
			code = str(m.code)
			etat = "salon"
			if hote:
				joueurs = {1: {"nom": "Joueur 1", "perso": Settings.perso, "camp": 1}}
				print("CODE ", code)
			else: envoie(1, ["salut", VERSION, Settings.perso])
			salon_change.emit()
		"fin": _coupe("Le joueur qui a créé la partie est parti")
		"refus": _coupe(REFUS.get(m.get("raison"), "Impossible de rejoindre cette partie"))
		"sort":
			var id := int(m.id)
			if not joueurs.has(id): return
			joueurs.erase(id)
			_diffuse_salon()
			if duel: duel.parti(id)

# ---------------- messages des joueurs
func _recu(p: PackedByteArray) -> void:
	if p.size() < 5: return
	var de := p[0]
	var m = bytes_to_var(p.slice(1))
	if not (m is Array and m.size() == 4 and m[0] is int and m[1] is int and m[2] is PackedByteArray and m[3] is Array): return
	if not hote and de != 1: return
	for e in m[3]:
		if not (e is Array and e.size() >= 2 and e[0] is int and e[1] is String): continue
		if not hote and not (e[0] == 0 or e[0] == moi or (e[0] < 0 and e[0] != -moi)): continue
		if _salon(de, e): continue
		if hote and (m[0] != num or not joueurs.has(de)): continue      # reste de la partie précédente
		if duel: duel.recoit(de, e)
		elif actif(): _file.append([de, e])
		if ws == null: return
	if duel and m[0] == num and not (m[2] as PackedByteArray).is_empty(): duel.recoit_etat(de, m[1], m[2])

# événements du salon ; vrai : traité ici
func _salon(de: int, e: Array) -> bool:
	match e[1]:
		"salut":
			if not hote or e.size() < 4 or not e[3] is int: return true
			if e[2] is int and e[2] == VERSION and etat == "salon":
				var n := [0, 0, 0]
				for j in joueurs.values(): n[j.camp] += 1
				joueurs[de] = {"nom": "Joueur %d" % de, "perso": clampi(e[3], 0, Perso.LIST.size() - 1), "camp": 1 if n[1] <= n[2] else 2}
				_diffuse_salon()
			else: envoie(de, ["refus", "version" if etat == "salon" else "en_cours"])
		"camp":
			if hote and etat == "salon": change_camp(de)
		"ping":
			if hote and e.size() > 2: envoie(de, ["pong", e[2]])
		"pong":
			if not hote and e.size() > 2 and e[2] is int: ping = Time.get_ticks_msec() - e[2]
		"salon":
			if not hote and e[2] is Dictionary:
				joueurs = e[2]
				but = int(e[3])
				salon_change.emit()
		"refus":
			if not hote: _coupe(REFUS.get(e[2], "Impossible de rejoindre cette partie"))
		"partie":
			if not hote and e[2] is Dictionary:
				config = e[2]
				num = int(config.num)
				but = int(config.but)
				duel = null
				_file.clear()
				etat = "partie"
				partie_recue.emit()
		_: return false
	return true

func _diffuse_salon() -> void:
	envoie(0, ["salon", joueurs, but])
	salon_change.emit()

# un joueur passe dans l autre camp, s il y reste une place
func change_camp(id: int) -> void:
	if not hote:
		envoie(1, ["camp"])
		return
	var c: int = 3 - int(joueurs[id].camp)
	var n := 0
	for j in joueurs.values(): if j.camp == c: n += 1
	if n >= PAR_CAMP: return
	joueurs[id].camp = c
	_diffuse_salon()

# l hôte lance la partie (ou la suivante) ; DuelNet envoie la composition aux autres quand elle est prête
func lance() -> void:
	if not hote: return
	num += 1
	but = Settings.but
	duel = null
	_file.clear()
	etat = "partie"
	partie_recue.emit()

func prete(d: Node) -> void:
	duel = d
	var l := _file
	_file = []
	for x: Array in l: d.recoit(x[0], x[1])

# ---------------- raccourcis pour les autres scripts : ne font rien hors ligne ou pendant qu on applique un événement reçu
func dit(quoi: String, args: Array) -> void:
	if duel and actif() and not applique: duel.callv(quoi, args)
