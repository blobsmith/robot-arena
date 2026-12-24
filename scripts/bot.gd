class_name Bot
extends Fighter
# Robots ennemis (IA portée de la version JavaScript : updateBot, botPick, botReact).
# Ils repèrent la cible visible la plus proche, tournent vers elle à vitesse limitée, tirent en rafales,
# se décalent de côté et sautent quand ils sont bloqués.
# 7 types (même squelette Mixamo) : taille, carrure, peinture, armes, vie, tactique et CAPACITÉ différentes :
#   Éclaireur : sprints éclair et grands bonds, fonce au contact — ne construit pas
#   Soldat    : le seul bâtisseur, pose murs et sols quand on le touche
#   Tireur    : s accroupit et s immobilise pour viser (très précis), puis change de position — ne construit pas
#   Colosse   : très résistant, ne saute pas, longues rafales
#   Commando  : robot militaire, lance des grenades en cloche (même derrière un mur) — ne construit pas
#   R07       : armure lourde, avance au contact avec son fusil à pompe
#   Fléau     : guerrier à pointes, rapide et agressif, arrose à la mitrailleuse en avançant

const KINDS := {
	"eclaireur": {"n": "Éclaireur", "height": 1.9, "h": 1.8, "hc": 1.3, "r": 0.4, "bulk": 0.9,
		"hp": 75, "sh": 0, "speed": 9.5, "near": 3.0, "far": 10.0, "err": 0.05, "ecran": 0.12, "jump": 0.45,
		"guns": [["smg", 1], ["pump", 1]], "paint": [0.13, 0.85, 0.92],
		"model": "res://assets/persos/saddy/saddy.fbx"},
	"soldat": {"n": "Soldat", "height": 2.4, "h": 2.3, "hc": 1.6, "r": 0.48, "bulk": 1.0,
		"hp": 100, "sh": 50, "speed": 7.5, "near": 8.0, "far": 30.0, "err": 0.05, "ecran": 0.35, "jump": 0.3,
		"guns": [["ar", 1], ["pistol", 0]], "paint": [0.6, 0.55, 0.75]},
	"tireur": {"n": "Tireur d'élite", "height": 2.4, "h": 2.3, "hc": 1.6, "r": 0.48, "bulk": 0.92,
		"hp": 90, "sh": 0, "speed": 6.6, "near": 35.0, "far": 90.0, "err": 0.015, "ecran": 0.2, "jump": 0.0,
		"guns": [["sniper", 2], ["pistol", 1]], "paint": [0.3, 0.5, 0.42]},
	"colosse": {"n": "Colosse", "height": 3.2, "h": 3.05, "hc": 2.2, "r": 0.75, "bulk": 1.0,
		"hp": 220, "sh": 100, "speed": 5.0, "near": 6.0, "far": 25.0, "err": 0.07, "ecran": 0.12, "jump": 0.0,
		"guns": [["minigun", 2], ["mg", 1]], "paint": [0.05, 0.15, 0.42],
		"model": "res://assets/persos/mrv03/mrv03.fbx"},
	"commando": {"n": "Commando", "height": 2.3, "h": 2.2, "hc": 1.55, "r": 0.46, "bulk": 1.0,
		"hp": 110, "sh": 25, "speed": 7.8, "near": 7.0, "far": 26.0, "err": 0.045, "ecran": 0.25, "jump": 0.35,
		"guns": [["ar", 2], ["pump", 1]], "paint": [0.25, 0.0, 1.0],
		"model": "res://assets/persos/militaire/militaire.fbx"},
	"r07": {"n": "R07", "height": 2.35, "h": 2.25, "hc": 1.6, "r": 0.6, "bulk": 1.0,
		"hp": 130, "sh": 50, "speed": 7.0, "near": 4.0, "far": 14.0, "err": 0.05, "ecran": 0.3, "jump": 0.2,
		"guns": [["pump", 2], ["ar", 1]], "paint": [0.0, 0.0, 1.0],
		"model": "res://assets/persos/r07/r07.scn"},
	"fleau": {"n": "Fléau", "height": 2.4, "h": 2.3, "hc": 1.65, "r": 0.6, "bulk": 1.0,
		"hp": 120, "sh": 50, "speed": 8.2, "near": 3.5, "far": 13.0, "err": 0.05, "ecran": 0.3, "jump": 0.35,
		"guns": [["mg", 1], ["pump", 1]], "paint": [0.0, 0.0, 1.0],
		"model": "res://assets/persos/fleau/fleau.scn"},
}
const TURN := 5.0         # vitesse de rotation (difficulté « Normal » en JS)
const REACT := 0.75
const PAUSE := 1.15
const VIEW := 70.0

var kind := "soldat"
var bornes := 168.0     # limite du signal
var K: Dictionary
var max_hp := 100
var max_sh := 0
var target: Fighter = null
var mem := 0.0
var think := 0.0
var vis := false
var wx := 0.0
var wz := 0.0
var strafe := 1.0
var strafe_t := 0.0
var burst := 0
var pause_t := 0.0
var react := 0.0
var bcd := 0.0
var ecran_cd := 0.0      # avant de pouvoir relever son bouclier
var abri_t := 0.0        # reste derrière son bouclier
var stuck := 0.0
var dash_t := 0.0       # éclaireur : durée du sprint éclair en cours
var dash_cd := 2.0
var snipe_t := 0.0      # tireur : temps passé posté au même endroit
var exit_pt := Vector3.INF   # sortie du module de départ (INF = pas de sortie en cours)
var exit_wait := 0.0
var chasse := 0.0       # a entendu un rover : il va lui couper la route pendant ce temps (voir Chasse)
var duel: Duel = null   # mode élimination : va vers les adversaires au lieu de se promener
var _repere := Vector3.ZERO   # modes à deux camps : où il était il y a 2 s, pour voir s il est coincé
var _repere_t := 0.0
var _bloque := 0            # secondes passées à pousser contre un obstacle sans avancer
var _bloque_t := 0.0
var _bloque_p := Vector3.ZERO
var _fuite := 0.0          # il se dégage : marche vers _fuite_d pendant ce temps
var _fuite_d := Vector2.ZERO
var _butin_t := 0.0     # temps passé à courir après la même arme ; négatif : il y a renoncé pour un moment
var cap_t := 0.0        # avant de choisir une nouvelle direction
var gren_cd := 3.0      # commando : délai avant la prochaine grenade

func _ready() -> void:
	K = KINDS[kind]
	perso_path = K.get("model", "res://assets/persos/robot/robot.fbx")
	height = K.height
	h_stand = K.h
	h_crouch = K.hc
	radius = K.r
	bulk = K.bulk
	err = K.err
	max_hp = K.hp
	max_sh = K.sh
	super()
	hp = max_hp
	sh = max_sh
	fname = K.n + " " + str(randi_range(10, 99))
	start_gun = K.guns[0]
	give_start()
	wx = global_position.x
	wz = global_position.z

func _robot_peint() -> bool: return not K.has("model")

func _tune_model() -> void:
	Perso.tune(model, kind, K.paint, K.has("model"))

# ---------------- vue : rien de solide entre les yeux et la cible
func _eye() -> Vector3:
	return global_position + Vector3(0, h - 0.4, 0)

func _aim_point(t: Fighter) -> Vector3:
	return t.global_position + Vector3(0, t.h * 0.6, 0)

func _los(a: Vector3, b: Vector3) -> bool:
	var q := PhysicsRayQueryParameters3D.create(a, b, 1)
	return get_world_3d().direct_space_state.intersect_ray(q).is_empty()

# meilleure arme selon la distance (botPick en JS)
func _endgame() -> Endgame:
	return get_tree().get_first_node_in_group("endgame") as Endgame

func _loot_goal() -> Vector3:
	var eg := _endgame()
	if eg and eg.box_free() and eg.box.global_position.distance_to(global_position) < 70.0: return eg.box.global_position
	# abîmé : va chercher un kit de réparation proche
	if hp < max_hp * 0.6:
		for n in get_tree().get_nodes_in_group("repair_kits"):
			if (n as Node3D).global_position.distance_to(global_position) < 30.0: return (n as Node3D).global_position
	if free_slot() < 0: return Vector3.INF
	var best := Vector3.INF
	var bd := 35.0
	for n in get_tree().get_nodes_in_group("pickups"):
		var d := (n as Node3D).global_position.distance_to(global_position)
		if d < bd:
			bd = d
			best = (n as Node3D).global_position
	return best

# ramasse ce qui est sous ses pieds
# porte fermée juste devant : le robot l ouvre (et la laisse ouverte)
var _door_t := 0.0
func _open_doors(dt: float) -> void:
	_door_t -= dt
	if _door_t > 0.0: return
	_door_t = 0.3
	for n in get_tree().get_nodes_in_group("doors"):
		var d := n as SlideDoor
		if not d.is_open and not d.locked and d.near(global_position):
			d.toggle()

func _grab_loot() -> void:
	var eg := _endgame()
	if eg and eg.box_free() and eg.box.global_position.distance_to(global_position) < 1.8: eg.take(self)
	if free_slot() < 0: return
	for n in get_tree().get_nodes_in_group("pickups"):
		if (n as Node3D).global_position.distance_to(global_position) < 1.6:
			(n as Pickup).collect(self)
			return

func _pick(dist: float) -> int:
	var best := 1
	var bs := -1e9
	for i in range(1, 6):
		var it = inv[i]
		if it == null: continue
		var s := 6.0
		match it.t:
			"pump": s = 10.0 if dist < 10 else (4.0 if dist < 18 else 0.0)
			"smg": s = 8.0 if dist < 22 else 4.0
			"sniper": s = 9.0 if dist > 30 else 1.0
			"pistol": s = 3.0
		s += it.r * 0.3
		if it.mag <= 0 and reload_t <= 0: s -= 1
		if s > bs:
			bs = s
			best = i
	return best

func damage(dmg: int, att: Fighter, head: bool) -> void:
	super(dmg, att, head)
	if alive and att and att != self and not allied(att):
		target = att
		mem = 5.0
		_react_ecran(att)

# touché par quelqu un qu il a devant lui : il lève parfois son bouclier (ecran : chance à chaque fois, voir KINDS)
func _react_ecran(att: Fighter) -> void:
	if bcd > 0 or ecran_cd > 0.0: return
	bcd = 0.8
	var v := att.global_position - global_position
	if absf(wrapf(atan2(v.x, v.z) - yaw, -PI, PI)) > 0.9 or v.length() < 3.0: return
	if randf() > K.ecran * [0.6, 1.0, 1.4][Settings.difficulty] or not leve_ecran(): return
	abri_t = 2.6
	ecran_cd = randf_range(13.0, 17.0)      # moins souvent que le joueur

func shield_max() -> int: return max_sh
func hp_max() -> int: return max_hp

func revive(pos: Vector3) -> void:
	clear_death_fire()
	global_position = pos
	velocity = Vector3.ZERO
	alive = true
	hp = max_hp
	sh = max_sh
	cur = ""
	reload_t = 0.0
	target = null
	give_start()
	wx = pos.x
	wz = pos.z

func _physics_process(dt: float) -> void:
	if not alive:
		velocity = Vector3(0, velocity.y - GRAV * dt, 0)
		move_and_slide()
		return
	if exit_pt != Vector3.INF:
		_exit_module(dt)
		return
	bcd -= dt
	ecran_cd -= dt
	abri_t -= dt
	mem -= dt
	think -= dt
	cap_t -= dt
	chasse -= dt
	if _butin_t < 0.0: _butin_t = minf(0.0, _butin_t + dt)
	if duel: _degage(dt)
	if think <= 0:
		think = randf_range(0.3, 0.6)
		var eye := _eye()
		var best: Fighter = null
		var bd := duel.portee(self) if duel and target == null else VIEW
		for e in get_tree().get_nodes_in_group("fighters"):
			var f := e as Fighter
			if f == self or not f.alive or f.dummy or allied(f): continue
			var d := f.global_position.distance_to(global_position)
			# difficulté : le joueur est repéré de moins loin, et peu de robots l attaquent à la fois
			if f.humain and target != f:
				if d > VIEW * (1.0 if chasse > 0.0 else Settings.diff(Settings.SPOT)): continue
				if Settings.on_player("fighters", self, f) >= int(Settings.diff(Settings.MAX_BOTS_ON_PLAYER)): continue
			if f.has_flag: d *= 0.5           # le porteur du drapeau d abord
			if d < bd and _los(eye, _aim_point(f)):
				bd = d
				best = f
		if best:
			if target != best or mem <= 0: react = REACT * randf_range(0.7, 1.3) * (Settings.diff(Settings.BOT_REACT) if best.humain else 1.0)
			target = best
			mem = 4.0
			vis = true
		else:
			vis = false
			if mem <= 0: target = null
		# sans ennemi en vue : va chercher la boîte au sol ou une arme s il lui reste une place
		var goal := _loot_goal() if target == null and chasse <= 0.0 and _butin_t >= 0.0 and not (duel and (cap_t > 1.0 or duel.sans_butin(self))) else Vector3.INF
		if goal != Vector3.INF:
			_butin_t += 0.45
			if _butin_t > 7.0: _butin_t = -20.0
			wx = goal.x
			wz = goal.z
		elif duel and (target == null or duel.fonce(self)) and (cap_t <= 0.0 or stuck > 1.5 or Vector2(wx - global_position.x, wz - global_position.z).length() < 4):
			var coince := stuck > 1.5
			stuck = 0.0
			cap_t = 2.5 if coince else duel.cadence()      # coincé : petit détour avant de repartir
			var c := global_position + Vector3(randf_range(-25, 25), 0, randf_range(-25, 25)) if coince else duel.cap(self)
			wx = clampf(c.x, -165, 165)
			wz = clampf(c.z, -165, 165)
		elif target == null and not duel and chasse <= 0.0 and (Vector2(wx - global_position.x, wz - global_position.z).length() < 4 or stuck > 1.5):
			stuck = 0.0
			var c := _flane()
			wx = c.x
			wz = c.z
	_grab_loot()
	_open_doors(dt)
	var mv := Vector2.ZERO
	var sp: float = K.speed
	var t := target if target and target.alive else null
	aiming = false
	if t:
		var tp := _aim_point(t)
		var eye := _eye()
		var dx := tp.x - global_position.x
		var dz := tp.z - global_position.z
		var dist := Vector2(dx, dz).length()
		var ty := atan2(dx, dz)
		var dyaw := wrapf(ty - yaw, -PI, PI)
		yaw += clampf(dyaw, -TURN * dt, TURN * dt)
		pitch = lerpf(pitch, atan2(tp.y - eye.y, dist), minf(1.0, TURN * dt))
		strafe_t -= dt
		if strafe_t <= 0:
			strafe = 1.0 if randf() < 0.5 else -1.0
			strafe_t = randf_range(0.5, 1.6)
			if dist < 22 and randf() < K.jump and is_on_floor(): velocity.y = 7.4
		var fwd := 1.0 if dist > K.far else (-0.6 if dist < K.near else 0.0)
		# éclaireur : sprint éclair vers la cible, avec un grand bond
		if kind == "eclaireur":
			dash_cd -= dt
			if dash_cd <= 0 and dist > 6 and dist < 40 and is_on_floor():
				dash_cd = randf_range(3.0, 5.0)
				dash_t = 0.8
				velocity.y = 9.5
			if dash_t > 0:
				dash_t -= dt
				fwd = 1.0
				sp = 15.0
		# tireur : posté accroupi quand il voit sa cible, se déplace après un moment
		if kind == "tireur":
			if vis and dist > 15:
				snipe_t += dt
				fwd = 0.0
				strafe_t = 1.0
				crouch = snipe_t < 9.0
				if snipe_t > 11.0: snipe_t = 0.0
			else:
				crouch = false
		# commando : grenade en cloche, même sur une cible cachée derrière un mur
		if kind == "commando":
			gren_cd -= dt
			if gren_cd <= 0 and dist > 8 and dist < 30 and (not vis or randf() < 0.4):
				gren_cd = randf_range(6.0, 10.0)
				var hand := global_position + Vector3(0, h * 0.85, 0) + Vector3(sin(yaw), 0, cos(yaw)) * 0.5
				Grenade.throw(self, hand, t.global_position + t.velocity * 0.5, clampf(dist / 18.0, 0.7, 1.4))
		var f := Vector2(sin(yaw), cos(yaw))
		var r := Vector2(-cos(yaw), sin(yaw))
		var side := 0.0 if crouch else (0.4 if kind == "colosse" else 0.8)
		if abri_t > 0.0:      # reste à l abri derrière son bouclier
			fwd = 0.0
			side *= 0.25
		mv = f * fwd + r * strafe * side
		if duel and duel.fonce(self):      # avance vers l objectif sans cesser de se battre
			var o := _vers(wx, wz)
			crouch = false
			if o.length() > 1.0: mv = o.normalized() + r * strafe * side * 0.35
		mv = _approche(t, mv)
		var want := _pick(dist)
		if slot != want: switch_slot(want)
		var it = cur_item()
		if it != null and it.has("mag") and it.mag <= 0: start_reload()
		aiming = vis
		react -= dt
		if react <= 0 and absf(dyaw) < 0.2 and vis:
			if burst > 0:
				err = K.err * (0.3 if crouch else 1.0) * (Settings.diff(Settings.BOT_ERR) if target.humain else 1.0)
				if shoot(eye, (tp - eye).normalized(), 0.5, false): burst -= 1
			else:
				pause_t -= dt
				if pause_t <= 0:
					burst = randi_range(3, 6) if wpn().get("auto", false) else 1
					if kind == "colosse": burst *= 3
					pause_t = randf_range(0.5, 1.1) * PAUSE
	else:
		crouch = false
		var d := _vers(wx, wz)
		if chasse > 0.0: sp *= 1.7
		if d.length() > 0.1:
			yaw = lerp_angle(yaw, atan2(d.x, d.y), minf(1.0, 4.0 * dt))
			mv += d.normalized()
	# nuit martienne : s écarter des impacts annoncés, rejoindre un refuge chaud quand il fait froid
	var cold := get_tree().get_first_node_in_group("cold") as Cold
	if cold:
		var dg := cold.danger(global_position)
		if dg != Vector3.ZERO:
			mv = Vector2(dg.x, dg.z) * 2.0
			sp = K.speed * 1.2
		elif cold.cold_on and not warm:
			var rp := cold.nearest_refuge(global_position)
			if rp != Vector3.INF:
				var d := _vers(rp.x, rp.z)
				mv = d.normalized() + mv * 0.3
				sp = K.speed * 1.1
				if not t: yaw = lerp_angle(yaw, atan2(d.x, d.y), minf(1.0, 4.0 * dt))
	if absf(global_position.x) > bornes: mv.x = -signf(global_position.x)      # il ne sort pas de la zone de signal
	if absf(global_position.z) > bornes: mv.y = -signf(global_position.z)
	mv = _debloque(dt, mv)
	sp *= 1.0 - 0.35 * frost
	if mv.length() > 1: mv = mv.normalized()
	var fd := Vector2(sin(yaw), cos(yaw)).dot(mv.normalized()) if mv.length() > 0.01 else 1.0
	if fd < 0.7: sp = minf(sp, 5.5 if duel and duel.fonce(self) else 3.6)
	if aiming and dash_t <= 0: sp = minf(sp, 5.5 if duel and duel.fonce(self) else 4.0)
	if has_flag: sp = minf(K.speed, Capture.V_PORTEUR)
	_set_h(h_crouch if crouch else h_stand)
	velocity.x = mv.x * sp
	velocity.z = mv.y * sp
	velocity += projete
	projete = projete.move_toward(Vector3.ZERO, dt * 26.0)
	velocity.y -= GRAV * dt
	move_and_slide()
	var hv := Vector2(get_real_velocity().x, get_real_velocity().z)
	if mv.length() > 0.3 and hv.length() < sp * 0.3:
		stuck += dt
		if is_on_floor() and stuck > 0.3 and kind != "colosse": velocity.y = 7.4
	else:
		stuck = maxf(0.0, stuck - dt)
	spd = lerpf(spd, hv.length(), 0.25)
	if hv.length() > 0.05: mdir = wrapf(atan2(hv.x, hv.y) - yaw, -PI, PI)
	air_t = 0.0 if is_on_floor() else air_t + dt
	if global_position.y < -30: revive(Vector3(0, 5, 0))

# coincé contre un mur ou dans un recoin : au bout de 3 s il en sort en courant (par la porte s il est dans un bâtiment
# de départ), au bout de 8 s il est reposé dehors
func _debloque(dt: float, mv: Vector2) -> Vector2:
	_bloque_t += dt
	if _bloque_t >= 1.0:
		_bloque_t = 0.0
		if global_position.distance_to(_bloque_p) > 0.7 or mv.length() < 0.3: _bloque = 0
		else: _bloque += 1
		_bloque_p = global_position
		if _bloque >= 3:
			_butin_t = -20.0
			var m := _pres_module()
			_fuite = 1.6
			_fuite_d = Vector2.from_angle(randf() * TAU)
			if m and _bloque < 5: _fuite_d = _vers(m.exit_point().x, m.exit_point().z).normalized()
			if _bloque >= 8:
				_bloque = 0
				_fuite = 0.0
				if m: global_position = m.exit_point() + Vector3.UP * 0.4
				else: global_position += Vector3(_fuite_d.x * 3.0, 3.0, _fuite_d.y * 3.0)
				velocity = Vector3.ZERO
	if _fuite <= 0.0: return mv
	_fuite -= dt
	if is_on_floor() and _bloque >= 4: velocity.y = 8.5
	return _fuite_d

# où se promener quand il ne voit personne ; et comment rejoindre une cible (BotStation : par les couloirs et les escaliers)
func _flane() -> Vector3:
	return Vector3(clampf(global_position.x + randf_range(-45, 45), -165, 165), 0, clampf(global_position.z + randf_range(-45, 45), -165, 165))

func _approche(_cible: Fighter, mv: Vector2) -> Vector2: return mv

func _pres_module() -> SpawnModule:
	var best: SpawnModule = null
	var bd := INF
	for m: SpawnModule in get_tree().get_nodes_in_group("spawn_modules"):
		var d := m.global_position.distance_to(global_position)
		if d < float(m.G.rayon) + (8.0 if m.genre == "usine" else 4.0) and d < bd:
			bd = d
			best = m
	return best

# direction à suivre pour rejoindre (x, z) : tout droit, sauf autour et à l intérieur de l usine de robots et de la station, et autour de l usine de pompage
func _vers(x: float, z: float) -> Vector2:
	var p := Vector2(global_position.x, global_position.z)
	return BatLabo.chemin(p, BatRaffinerie.chemin(p, BatStation.chemin(p, BatRobots.chemin(p, Vector2(x, z))))) - p

# deux camps : un robot qui n avance plus vers son but s écarte franchement pendant 2 s
func _degage(dt: float) -> void:
	_repere_t += dt
	if _repere_t < 2.0: return
	_repere_t = 0.0
	var loin := Vector2(wx - global_position.x, wz - global_position.z).length() > 4.0
	if loin and (target == null or duel.fonce(self)) and global_position.distance_to(_repere) < 1.5:
		var a := randf() * TAU
		wx = clampf(global_position.x + cos(a) * 12.0, -165, 165)
		wz = clampf(global_position.z + sin(a) * 12.0, -165, 165)
		cap_t = 1.8
		if is_on_floor(): velocity.y = 8.5
	_repere = global_position

# sortie du module de départ : attend la porte, puis marche jusqu au point de sortie
func leave_module(pt: Vector3, wait: float) -> void:
	exit_pt = pt
	exit_wait = wait
	target = null
	wx = pt.x
	wz = pt.z

func _exit_module(dt: float) -> void:
	exit_wait -= dt
	var d := Vector2(exit_pt.x - global_position.x, exit_pt.z - global_position.z)
	var mv := Vector2.ZERO
	if exit_wait <= 0.0:
		if d.length() < 1.6 or exit_wait < -9.0:
			exit_pt = Vector3.INF
		else:
			yaw = lerp_angle(yaw, atan2(d.x, d.y), minf(1.0, 6.0 * dt))
			mv = d.normalized()
	velocity.x = mv.x * K.speed
	velocity.z = mv.y * K.speed
	velocity += projete
	projete = projete.move_toward(Vector3.ZERO, dt * 26.0)
	velocity.y -= GRAV * dt
	move_and_slide()
	var hv := Vector2(get_real_velocity().x, get_real_velocity().z)
	spd = lerpf(spd, hv.length(), 0.25)
	if hv.length() > 0.05: mdir = wrapf(atan2(hv.x, hv.y) - yaw, -PI, PI)
	air_t = 0.0 if is_on_floor() else air_t + dt

func _set_h(nh: float) -> void:
	if is_equal_approx(nh, h): return
	h = nh
	(shape.shape as CapsuleShape3D).height = h
	shape.position.y = h / 2

func _process(dt: float) -> void:
	animate(dt)
