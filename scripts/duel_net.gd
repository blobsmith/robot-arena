class_name DuelNet
extends Duel
# Mode « Élimination » en ligne : les joueurs prennent la place de robots, 4 contre 4.
# L hôte fait tourner la partie normale et raconte ce qui se passe ; les clients la recopient avec des Distant.
# Chacun se voit dans le camp vert : chez un client du camp d en face, les deux camps sont échangés (voir _camp).
# Celui qui tire décide s il a touché (il vise ce qu il voit) ; l hôte calcule et applique les dégâts.

const ROBOTS := ["soldat", "eclaireur", "tireur", "commando"]
const ARMES := ["pistol", "smg", "ar", "mg", "pump", "sniper", "rpg", "laser", "minigun"]

var par_nid := {}           # numéro du combattant -> combattant
var par_peer := {}          # joueur -> combattant (chez l hôte)
var portes: Array = []
var objets := {}            # armes et kits au sol : numéro -> nœud
var inverse := false        # client du camp d en face
var _oid := 0

func _camp(c: int) -> int:
	return 3 - c if inverse else c

func _ready() -> void:
	_range_mission()
	for m: SpawnModule in main.modules: m.vider()
	portes = get_tree().get_nodes_in_group("doors")
	var libres := []
	for n in get_tree().get_nodes_in_group("fighters"):
		if n is Bot: libres.append(n)
	if Net.hote: _compose(libres)
	else: _recopie()
	for b: Bot in libres:
		b.remove_from_group("fighters")
		b.queue_free()
	Net.prete(self)
	if Net.hote:
		for f: Fighter in stats:
			f.global_position = abri(f)
			main._spawn_in(f, main.START_WAIT)

func _exit_tree() -> void:
	if Net.duel == self: Net.duel = null

func _inscrit(f: Fighter, nid: int, camp: int) -> void:
	f.nid = nid
	par_nid[nid] = f
	_enrole(f, camp)

# ---------------- hôte : les joueurs du salon, complétés par des robots
func _compose(libres: Array) -> void:
	var ouest := randf() < 0.5
	_cotes(ouest)
	var mien: int = Net.joueurs[1].camp
	var nid := 0
	for c: int in [NOUS, EUX]:
		var n := 0
		for id: int in Net.joueurs:
			var j: Dictionary = Net.joueurs[id]
			if (NOUS if j.camp == mien else EUX) != c: continue
			var f: Fighter = player
			if id != 1:
				f = Distant.joueur(id, j.perso)
				main.add_child(f)
				f.fname = j.nom
				f.died.connect(main._on_bot_died.bind(f))
			par_peer[id] = f
			_inscrit(f, nid, c)
			nid += 1
			n += 1
		for k: String in ROBOTS.slice(0, Net.PAR_CAMP - n):
			for b: Bot in libres:
				if b.kind == k:
					libres.erase(b)
					b.duel = self
					_inscrit(b, nid, c)
					nid += 1
					break
	var l := []
	for i: int in par_nid:
		var f: Fighter = par_nid[i]
		var id := 0
		for p: int in par_peer: if par_peer[p] == f: id = p
		l.append([i, id, Net.joueurs[id].perso if id else (f as Bot).kind, f.team, Net.joueurs[id].nom if id else f.fname])
	Net.config = {"num": Net.num, "but": Settings.but, "ouest": ouest, "liste": l}
	Net.envoie(0, ["partie", Net.config])

# ---------------- client : la même composition
func _recopie() -> void:
	for e: Array in Net.config.liste:
		if e[1] == Net.moi: inverse = e[3] == EUX
	_cotes(Net.config.ouest != inverse)
	for e: Array in Net.config.liste:
		var f: Fighter = player
		if e[1] != Net.moi:
			f = Distant.joueur(e[1], e[2]) if e[1] else Distant.robot(e[2])
			main.add_child(f)
			f.fname = e[4]
		_inscrit(f, e[0], _camp(e[3]))

# ---------------- état envoyé 20 fois par seconde
func etat() -> PackedByteArray:
	var b := StreamPeerBuffer.new()
	if Net.hote:
		for i: int in par_nid: _ecrit(b, par_nid[i])
	else: _ecrit(b, player)
	return b.data_array

func _angle(a: float) -> int: return roundi(wrapf(a, -PI, PI) * 10000.0)

func _arme(it) -> int: return 0 if it == null else (ARMES.find(it.t) + 1) * 8 + int(it.r)

func _ecrit(b: StreamPeerBuffer, f: Fighter) -> void:
	var fl := 0
	if f.alive: fl |= Distant.VIVANT
	if f.crouch: fl |= Distant.ACCROUPI
	if f.au_sol(): fl |= Distant.AU_SOL
	if f.aiming: fl |= Distant.VISE
	if f.building: fl |= Distant.CONSTRUIT
	if f.reload_t > 0.0: fl |= Distant.RECHARGE
	if f.get("jet_on") or f.get("jets_on"): fl |= Distant.JETS
	if f.face_lock: fl |= Distant.CORPS
	b.put_u8(f.nid)
	b.put_u8(f.vies & 255)
	b.put_float(f.global_position.x)
	b.put_float(f.global_position.y)
	b.put_float(f.global_position.z)
	b.put_16(_angle(f.yaw))
	b.put_16(_angle(f.pitch))
	b.put_u8(clampi(roundi(f.spd * 8.0), 0, 255))
	b.put_16(_angle(f.mdir))
	b.put_16(_angle(f.face_yaw))
	b.put_u8(fl)
	b.put_u8(clampi(f.hp, 0, 255))
	b.put_u8(clampi(f.sh, 0, 255))
	b.put_u8(_arme(f.inv[1]))
	b.put_u8(_arme(f.inv[2]))
	b.put_u8(f.slot)

const TAILLE := 29

func recoit_etat(de: int, ms: int, d: PackedByteArray) -> void:
	var b := StreamPeerBuffer.new()
	b.data_array = d
	while b.get_available_bytes() >= TAILLE:
		var f: Fighter = par_nid.get(b.get_u8())
		var vies := b.get_u8()
		var p := Vector3(b.get_float(), b.get_float(), b.get_float())
		var y := b.get_16() / 10000.0
		var pi := b.get_16() / 10000.0
		var v := b.get_u8() / 8.0
		var md := b.get_16() / 10000.0
		var fy := b.get_16() / 10000.0
		var fl := b.get_u8()
		var hp := b.get_u8()
		var sh := b.get_u8()
		var a1 := b.get_u8()
		var a2 := b.get_u8()
		var sl := b.get_u8()
		if f == null or not is_instance_valid(f) or vies != f.vies & 255: continue      # état d avant sa dernière apparition
		if Net.hote and par_peer.get(de) != f: continue              # un joueur ne parle que pour lui
		if not p.is_finite() or p.length() > 1000.0: continue
		if not Net.hote: _vie(f, hp, sh)
		if f is Distant:
			(f as Distant).recoit(ms, [p, y, pi, v, md, fl, fy])
			if f.alive:
				_tient(f, 1, a1)
				_tient(f, 2, a2)
				f.slot = clampi(sl, 0, 2)

func _tient(f: Fighter, i: int, a: int) -> void:
	if _arme(f.inv[i]) == a: return
	var t := (a >> 3) - 1
	f.inv[i] = Weapons.new_weapon(ARMES[t], clampi(a & 7, 0, 4)) if t >= 0 and t < ARMES.size() else null

# client : vie et bouclier donnés par l hôte
func _vie(f: Fighter, hp: int, sh: int) -> void:
	if not f.alive: return
	if hp + sh < f.hp + f.sh:
		f.hurt_t = 0.5
		if sh < f.sh: f.bubble_flash = maxf(f.bubble_flash, 0.7)
		if f == player:
			player.calm_t = 0.0
			player._rumble(0.7, 0.5, 0.14)
	f.hp = hp
	f.sh = sh

# ---------------- ce qui se passe ici et qu il faut raconter (appelé par les autres scripts avec Net.dit)
func tire(f: Fighter, pts: PackedVector3Array, quoi: PackedByteArray) -> void:
	Net.envoie(0, ["tir", f.nid, pts, quoi])

func rayon(f: Fighter) -> void:
	Net.envoie(0, ["rayon", f.nid])

func bati(p: Dictionary) -> void:
	Net.envoie(0, ["bati", p])

func debati(cle: String) -> void:
	Net.envoie(0, ["debati", cle])

func porte(d: Node, ouverte: bool) -> void:
	Net.envoie(0, ["porte", portes.find(d), ouverte])

# client : demandes à l hôte
func touche(c: Fighter, it: Dictionary, tete: bool, k: float) -> void:
	Net.envoie(1, ["touche", c.nid, it.t, it.r, tete, k])

func piece_touchee(cle: String, dmg: float) -> void:
	Net.envoie(1, ["piece", cle, dmg])

func veut(p: Pickup) -> void:
	Net.envoie(1, ["veut", p.oid])

# hôte : apparitions, objets, grenades
func apparu(f: Fighter, m: SpawnModule, attente: float) -> void:
	f.vies += 1
	if f is Distant: (f as Distant).pose_en(f.global_position)
	Net.envoie(0, ["apparait", f.nid, main.modules.find(m) if m else -1, attente, f.global_position, f.vies])

func grenade(pos: Vector3, vel: Vector3) -> void:
	Net.envoie(0, ["grenade", pos, vel])

func pousse(f: Distant, v: Vector3) -> void:
	if f.peer: Net.envoie(f.peer, ["pousse", v])

func objet_ne(o: Node3D) -> void:
	_oid += 1
	o.oid = _oid
	objets[_oid] = o
	var it: Dictionary = (o as Pickup).item if o is Pickup else {}
	Net.envoie(0, ["objet", _oid, it, o.global_position])
	o.tree_exiting.connect(func() -> void:
		objets.erase(o.oid)
		var par: Fighter = o.get("pris_par")
		Net.envoie(0, ["fin_objet", o.oid, par.nid if par else -1]))

func pris(o: Pickup, f: Fighter, donne: Dictionary, reste) -> void:
	if f is Distant and (f as Distant).peer: Net.envoie((f as Distant).peer, ["donne", donne])
	if reste != null: Net.envoie(0, ["change", o.oid, reste])

func elimine(by: Fighter, v: Fighter) -> void:
	if Net.hote: Net.envoie(0, ["mort", v.nid, by.nid if by else -1, v.last_cause])
	super(by, v)

# un joueur s en va : un robot prend sa place, avec son score
func parti(id: int) -> void:
	var f: Fighter = par_peer.get(id)
	if f == null or fini: return
	par_peer.erase(id)
	var b := Bot.new()
	b.kind = "soldat"
	b.duel = self
	b.position = abri(f)
	main.add_child(b)
	b.died.connect(main._on_bot_died.bind(b))
	_inscrit(b, f.nid, f.team)
	b.vies = f.vies
	stats[b] = stats[f]
	stats.erase(f)
	for x: Fighter in stats: if x is Bot and (x as Bot).target == f: (x as Bot).target = null
	main.ui.add_feed(f.fname + " a quitté la partie")
	f.remove_from_group("fighters")
	f.queue_free()
	Net.envoie(0, ["remplace", b.nid, b.fname])
	main._spawn_in(b, main.RESPAWN_WAIT)

# ---------------- événements reçus
func recoit(de: int, e: Array) -> void:
	Net.applique = true
	if Net.hote: _demande(de, e)
	else: _raconte(e)
	Net.applique = false

func _types(e: Array, l: Array) -> bool:
	if e.size() < l.size() + 2: return false
	for i in l.size(): if typeof(e[i + 2]) != l[i]: return false
	return true

# hôte : ce qu un joueur a fait. On le vérifie, on l applique, on le répète aux autres.
func _demande(de: int, e: Array) -> void:
	var f := par_peer.get(de) as Distant
	if f == null: return
	match e[1]:
		"tir":
			if not _types(e, [TYPE_INT, TYPE_PACKED_VECTOR3_ARRAY, TYPE_PACKED_BYTE_ARRAY]) or (e[3] as PackedVector3Array).size() > 16: return
			f.tir_vu(e[3], e[4])
			Net.envoie(-de, ["tir", f.nid, e[3], e[4]])
		"rayon":
			f.beam_t = BEAM
			Net.envoie(-de, ["rayon", f.nid])
		"touche":
			if not _types(e, [TYPE_INT, TYPE_STRING, TYPE_INT, TYPE_BOOL, TYPE_FLOAT]) or not Weapons.TYPES.has(e[3]): return
			var c: Fighter = par_nid.get(e[2])
			if c == null or c == f or not is_instance_valid(c): return
			var w := Weapons.stat({"t": e[3], "r": clampi(e[4], 0, 4)})
			# elle compte comme un tir normal, même pendant l application du message
			Net.applique = false
			c.damage(roundi(w.dmg * clampf(e[6], 0.0, 1.0) * (w.get("hs", 1.0) if e[5] else 1.0)), f, e[5])
		"piece":
			if not _types(e, [TYPE_STRING, TYPE_FLOAT]): return
			Net.applique = false
			if Build.pieces.has(e[2]): Build.pieces[e[2]].take_damage(clampf(e[3], 0.0, 200.0))
		"veut":
			if not _types(e, [TYPE_INT]): return
			var o = objets.get(e[2])
			Net.applique = false
			if o is Pickup and is_instance_valid(o) and not o.is_queued_for_deletion() and f.alive and o.global_position.distance_to(f.global_position) < 5.0: o.collect(f)
		"bati":
			if not _types(e, [TYPE_DICTIONARY]) or not _plan_ok(e[2]): return
			if Build.build(e[2], "r%d" % de): Net.envoie(-de, ["bati", e[2]])
		"debati":
			if not _types(e, [TYPE_STRING]) or not Build.pieces.has(e[2]): return
			Build.remove_piece(Build.pieces[e[2]])
			Net.envoie(-de, ["debati", e[2]])
		"porte":
			if _types(e, [TYPE_INT, TYPE_BOOL]) and e[2] >= 0 and e[2] < portes.size():
				(portes[e[2]] as SlideDoor).set_open(e[3])
				Net.envoie(-de, ["porte", e[2], e[3]])

const BEAM := 0.9

func _plan_ok(p: Dictionary) -> bool:
	if not Build.PHP.has(p.get("t")): return false
	for k: String in ["i", "j", "l"]: if not p.get(k) is int: return false
	if p.t == "wall" and not p.get("ax") in ["x", "z"]: return false
	return p.t != "ramp" or (p.get("dir") is int and p.dir >= 0 and p.dir < 4)

# client : ce que l hôte raconte
func _raconte(e: Array) -> void:
	match e[1]:
		"apparait":
			var f: Fighter = par_nid[e[2]]
			f.vies = e[6]
			if not f.alive or f.vies > 1: f.revive(e[5])
			var m: SpawnModule = main.modules[e[3]] if e[3] >= 0 else null
			if m: m.occupy(f, e[4])
			else: f.global_position = e[5]
			if f is Distant: (f as Distant).pose_en(f.global_position)
			if f == player:
				main.ui.center_msg = ""
				if m: main._sas_msg.call_deferred(e[4])
		"mort":
			var v: Fighter = par_nid[e[2]]
			var by: Fighter = par_nid.get(e[3])
			v.last_cause = e[4]
			v.meurt()
			v.inv = [null, null, null, null, null, null]
			v.slot = 0
			if by == player: main.ui.confirme(v)
			if v == player: main._on_player_died(by)
			else: main._feed(by, v)
		"tir":
			var f := par_nid[e[2]] as Distant
			if f: f.tir_vu(e[3], e[4])
		"rayon":
			var f := par_nid[e[2]] as Distant
			if f: f.beam_t = BEAM
		"grenade": Grenade.vue(main, e[2], e[3])
		"objet":
			var o: Node3D = RepairKit.spawn(main, e[4]) if e[3].is_empty() else Pickup.spawn(main, e[3], e[4])
			o.oid = e[2]
			objets[e[2]] = o
		"fin_objet":
			var o = objets.get(e[2])
			objets.erase(e[2])
			if o == null or not is_instance_valid(o): return
			if o is RepairKit and e[3] >= 0: (o as RepairKit).effet(par_nid[e[3]])
			o.queue_free()
		"change":
			var o = objets.get(e[2])
			if o is Pickup and is_instance_valid(o):
				o.item = e[3]
				o._make_model()
		"donne":
			if player.alive:
				player.take_weapon(e[2])
				Sfx.at("reload", player.global_position + Vector3.UP, -4.0, 1.3, 4.0)
		"bati": Build.build(e[2], "r")
		"debati":
			if Build.pieces.has(e[2]): Build.remove_piece(Build.pieces[e[2]])
		"porte":
			if e[2] >= 0 and e[2] < portes.size(): (portes[e[2]] as SlideDoor).set_open(e[3])
		"pousse": player.velocity += e[2]
		"remplace":
			main.ui.add_feed(par_nid[e[2]].fname + " a quitté la partie")
			par_nid[e[2]].fname = e[3]
