class_name Distant
extends Fighter
# Combattant dirigé par un autre PC : un joueur (chez l hôte et chez les autres clients) ou un robot de l hôte (chez les clients).
# Il suit les positions reçues avec 0,1 s de retard, pour glisser entre deux messages au lieu de sauter.

const RETARD := 100.0       # ms

var peer := 0               # numéro du joueur qui le dirige (0 : robot)
var perso := 0
var kind := ""              # robot : type (Bot.KINDS)
var pv_max := 100
var bou_max := 50
var sol := true
var jets_on := false
var recharge := false
var calm_t := 0.0
var _regen := 0.0
var _tampon: Array = []     # [heure, position, yaw, pitch, vitesse, direction, drapeaux, cap du corps]
var _decal := INF
var _jets: Array[Node3D] = []

const VIVANT := 1
const ACCROUPI := 2
const AU_SOL := 4
const VISE := 8
const RECHARGE := 32
const JETS := 64
const CORPS := 128

static func joueur(id: int, p: int) -> Distant:
	var d := Distant.new()
	d.peer = id
	d.perso = p
	d.humain = true
	return d

static func robot(k: String) -> Distant:
	var d := Distant.new()
	d.kind = k
	return d

func _ready() -> void:
	var d: Dictionary = Perso.get_def(perso) if kind == "" else Bot.KINDS[kind]
	perso_path = d.get("model", "res://assets/persos/robot/robot.fbx")
	height = d.height
	h_stand = d.h
	h_crouch = d.hc
	radius = d.r
	bulk = d.bulk
	if kind != "":
		pv_max = d.hp
		bou_max = d.sh
	start_gun = [d.gun, 1] if kind == "" else d.guns[0]
	super()
	hp = pv_max
	sh = bou_max
	give_start()
	if humain:
		for i in 2:
			var j := Fx.jet()
			j.visible = false
			add_child(j)
			_jets.append(j)

func _tune_model() -> void:
	if kind == "":
		var d := Perso.get_def(perso)
		Perso.tune(model, d.id, d.paint, d.own)
	else: Perso.tune(model, kind, Bot.KINDS[kind].paint, Bot.KINDS[kind].has("model"))

func _robot_peint() -> bool: return kind != "" and not Bot.KINDS[kind].has("model")
func shield_max() -> int: return bou_max
func hp_max() -> int: return pv_max
func au_sol() -> bool: return sol

# chez l hôte : mêmes règles que pour le joueur (difficulté, bouclier qui remonte)
func damage(dmg: int, att: Fighter, head: bool) -> void:
	if humain and not (att and att.humain): dmg = maxi(1, roundi(dmg * Settings.diff(Settings.DMG_TAKEN)))
	calm_t = 0.0
	super(dmg, att, head)

func _physics_process(dt: float) -> void:
	calm_t += dt
	if not (Net.maitre() and humain) or not alive or sh <= 0 or sh >= bou_max or calm_t < Settings.diff(Settings.REGEN_DELAY): return
	_regen += Settings.diff(Settings.REGEN_RATE) * dt
	var n := int(_regen)
	_regen -= n
	sh = mini(bou_max, sh + n)

func revive(pos: Vector3) -> void:
	clear_death_fire()
	alive = true
	hp = pv_max
	sh = bou_max
	cur = ""
	reload_t = 0.0
	give_start()
	pose_en(pos)

# apparition : on oublie les anciennes positions
func pose_en(pos: Vector3) -> void:
	global_position = pos
	velocity = Vector3.ZERO
	spd = 0.0
	sol = true
	_tampon.clear()

# les dégâts de ses tirs sont comptés sur son PC : ici, le rayon du laser n est qu une image
func _apply_hit(_hh: Dictionary, _dmg: float, _melee := false) -> void:
	pass

func recoit(ms: int, e: Array) -> void:
	var r := float(Time.get_ticks_msec() - ms)
	if _decal == INF or r < _decal: _decal = r
	else: _decal = lerpf(_decal, r, 0.02)      # l écart des horloges et le trajet, au plus court
	if _tampon.size() and ms <= int(_tampon[-1][0]): return
	_tampon.append([ms] + e)
	if _tampon.size() > 40: _tampon.pop_front()

func _suit(dt: float) -> void:
	if _tampon.is_empty(): return
	var t := Time.get_ticks_msec() - _decal - RETARD
	while _tampon.size() > 2 and float(_tampon[1][0]) <= t: _tampon.pop_front()
	var a: Array = _tampon[0]
	var b: Array = _tampon[1] if _tampon.size() > 1 else a
	var k := 0.0
	if b[0] > a[0]:
		k = clampf((t - a[0]) / float(b[0] - a[0]), 0.0, 1.0)
		velocity = ((b[1] as Vector3) - (a[1] as Vector3)) / (float(b[0] - a[0]) / 1000.0)
	else: velocity = Vector3.ZERO
	global_position = (a[1] as Vector3).lerp(b[1], k)
	yaw = lerp_angle(a[2], b[2], k)
	pitch = lerpf(a[3], b[3], k)
	spd = lerpf(a[4], b[4], k)
	mdir = lerp_angle(a[5], b[5], k)
	var f: int = b[6] if k >= 0.5 else a[6]
	sol = f & AU_SOL != 0
	air_t = 0.0 if sol else air_t + dt
	aiming = f & VISE != 0
	if f & JETS != 0 and not jets_on and not sol: pousse_t = 0.0
	jets_on = f & JETS != 0
	face_lock = f & CORPS != 0
	if face_lock: face_yaw = b[7]
	crouch = f & ACCROUPI != 0
	var nh := h_crouch if crouch else h_stand
	if not is_equal_approx(nh, h):
		h = nh
		(shape.shape as CapsuleShape3D).height = h
		shape.position.y = h / 2
	var rc := f & RECHARGE != 0
	if rc and not recharge and cur_item() != null:
		cur_item().mag = 0
		start_reload()
	recharge = rc

func _process(dt: float) -> void:
	_suit(dt)
	animate(dt)
	for i in _jets.size():
		var p := "LeftFoot" if i == 0 else "RightFoot"
		_jets[i].visible = jets_on and alive and bones.get(p, -1) >= 0
		if _jets[i].visible:
			_jets[i].global_position = _hand(p) + Vector3.DOWN * 0.05
			_jets[i].global_basis = Basis.IDENTITY.scaled(Vector3(1.0, randf_range(0.8, 1.15), 1.0))

# il a tiré sur son PC : on refait l image du tir (flamme, balles, impacts, son)
func tir_vu(pts: PackedVector3Array, quoi: PackedByteArray) -> void:
	var it = cur_item()
	if it == null or pts.is_empty() or not alive: return
	SpawnDome.on_shot(self)
	fire_t = 0.45
	vise = pts[0]
	up_w = 1.0
	tient_w = 1.0
	_tenir_arme()
	var mz := muzzle_pos()
	if gun and gun.has_node("Flash"): (gun.get_node("Flash") as Flash).fire()
	var feu: float = Weapons.FEU.get(it.t, 1.0)
	kick = 1.0 if it.t == "pump" else (0.8 if it.t == "minigun" else 0.55)
	Fx.casing(mz - (pts[0] - mz).normalized() * 0.75, Vector3(-cos(yaw), 0, sin(yaw)), feu)
	Sfx.at({"minigun": "mg", "rpg": "pump"}.get(it.t, it.t), mz, 0.0, 1.08 if it.t == "minigun" else 1.0, 10.0)
	for i in pts.size():
		var p := pts[i]
		var n := (mz - p).normalized()
		var q := quoi[i] if i < quoi.size() else 0
		if q == T_DOME:
			for d in get_tree().get_nodes_in_group("spawn_domes"):
				var sd := d as SpawnDome
				if sd.active() and absf(p.distance_to(sd.global_position) - sd.R) < 0.6: sd.absorb(p, Weapons.stat(it).dmg)
			for e: Ecran in get_tree().get_nodes_in_group("ecrans"):
				if not e.protege(self) and e.touche(p): e.absorb(p, Weapons.stat(it).dmg)
		elif q == T_BOUCLIER: Fx.spark(p, n, Color(0.4, 0.75, 1.0))
		elif q != 0:
			Fx.impact(p, n, q == T_METAL, feu, Fx.trajet(mz.distance_to(p)))
			if i == 0: Sfx.at("hit_metal" if q == T_METAL else "hit_dirt", p, -8.0, 1.0, 4.0)
		Fx.tracer(mz, p, _couleur_tir(), feu, i == 0, false)
