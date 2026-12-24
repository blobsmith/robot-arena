class_name Fighter
extends CharacterBody3D
# Combattant (joueur, cible ou bot) : modèle animé, vie, inventaire, arme en main, tir et dégâts.
# Reprend la version JavaScript : animEnt, updateHeld, twistBody, shoot, applyHit, damageEnt.

signal hit_landed(target: Node3D, dmg: int, head: bool)   # ce combattant a touché quelqu'un
signal died(by: Fighter)

const GRAV := 22.0
const H_STAND := 1.85
const H_CROUCH := 1.3

@export var perso_path := "res://assets/persos/robot/robot.fbx"
@export var height := 1.85        # taille voulue du perso (mesurée sur sa pose d attente)
var fname := "?"
var yaw := 0.0
var face_lock := false      # le corps regarde face_yaw (grimpe) au lieu de la visée
var face_yaw := 0.0
var projete := Vector3.ZERO   # élan reçu d un rover qui l a heurté (robots)
var seated := false        # assis (buggy) : jambes pliées vers l avant, seul le buste vise
var seat_floor := 0.35     # assis : hauteur du coussin au-dessus du plancher (m)
var seat_tilt := Basis()    # assis : inclinaison du véhicule (sans son cap), appliquée au corps autour du bassin
var _mscale := Vector3.ONE  # échelle et hauteur du modèle (réglées par _fit_height)
var _my := 0.0
var pitch := 0.0
var crouch := false
var spd := 0.0
var mdir := 0.0
var air_t := 0.0
var h_stand := H_STAND          # hauteur de la capsule debout / accroupi (plus grande pour un robot)
var h_crouch := H_CROUCH
var radius := 0.4
var bulk := 1.0                  # carrure : élargit le modèle (robots lourds)
var hurt_t := 0.0                # touché récemment (bord rouge à l écran pour le joueur)
var foulee := 1.0              # course : ouverture des jambes (1 = celle du clip)
# en l air (voir _vol) et à la réception (voir _reception)
var vol_t := 0.0               # temps passé en l air
var vol_w := 0.0               # poids de la pose de vol
var pousse_t := 9.0            # temps depuis la poussée des réacteurs (double saut)
var chute := 0.0               # vitesse de chute la plus forte pendant ce vol
var penche := Vector3.ZERO     # vitesse lissée : le corps penche du côté où il va
var choc_t := 9.0              # temps depuis l atterrissage
var choc := 0.0                # force de l atterrissage (0..1)
var pas_t := 0.3               # course : durée d un pas (pour le bruit des pas)
var anim_k := 1.0               # >1 : animations de marche/course plus lentes
var hips_h := 1.0                # hauteur des hanches dans le monde (règle la vitesse des animations)
var warm := true                 # près d une source de chaleur (nuit martienne)
var frost := 0.0                 # givre 0..1 (à 1 : le froid fait des dégâts)
var last_cause := ""            # cause des derniers dégâts sans attaquant (froid, météorite)
var headlight: SpotLight3D
var aura: OmniLight3D          # lumière autour du robot : verte (joueur), rouge (ennemis), bleue pour celui qui porte la clef
var has_box := false
var has_flag := false            # porte le drapeau adverse (mode Drapeau)
var _aura_t := randf() * TAU
const AURA_BOX := Color(0.25, 0.55, 1.0)
const AURA_PLAYER := Color(0.2, 1.0, 0.35)
const AURA_ENEMY := Color(1.0, 0.12, 0.08)
var err := 0.0                   # imprécision ajoutée (bots)
var h := H_STAND
var tw := 0.0
var dummy := false
var humain := false              # dirigé par une personne (ce PC ou un autre)
var nid := -1                    # numéro dans une partie en ligne (voir DuelNet)
var vies := 0                    # en ligne : nombre d apparitions
var team := 0                    # camp (0 : chacun pour soi ; voir Duel)

# vie et inventaire (emplacement 0 = mains vides, 1..5 = objets)
var hp := 100
var sh := 0
var alive := true
var inv: Array = [null, null, null, null, null, null]
const MAX_GUNS := 2              # 2 armes au plus (emplacements 1 et 2)
var start_gun := ["ar", 1]       # arme de départ (selon le type de robot)
var slot := 0
var ammo := {"leg": 0, "moy": 0, "lou": 0, "car": 0, "roq": 0}
var ammo_inf := false
var cd := 0.0
var reload_t := 0.0
var reload_slot := 0
var fire_t := 0.0
var kick := 0.0
var bloom := 0.0
var aiming := false
var geste := 0.0          # la main libre se tend pour le lancer
var charges := 3.0        # boucliers disponibles (Ecran.CHARGES), remontent avec le temps
var ecran_n := 0          # nombre de boucliers lancés

var model: Node3D
var ap: AnimationPlayer
var sk: Skeleton3D
var cur := ""
var shape: CollisionShape3D
var bones := {}
var carrure := {}                # robots larges : écart des pieds et des bras (Perso.CARRURE)
var held := {}          # modèles d'armes déjà créés
var gun: Node3D = null  # arme affichée
var up_w := 0.0         # poids de la posture de tir (haut du corps)
var droit_w := 0.0      # poids de la posture debout (jambes tendues)
var tient_w := 0.0      # poids de la prise en main de l arme
var vise := Vector3.ZERO   # point visé par le dernier tir
var tint := Color.WHITE

const SH_MAX := 100.0
var bubble: MeshInstance3D      # bulle de bouclier (visible quand elle arrête un tir)
var bubble_flash := 0.0
var bubble_hit_t := 1.0

func allied(f: Fighter) -> bool:
	return team != 0 and f != null and f.team == team

# posé au sol (un combattant distant le sait par son PC)
var porte := false      # soulevé par le rayon de la navette
var reduit := 1.0       # taille du robot quand il fond dans le rayon d un chasseur
func au_sol() -> bool: return is_on_floor() and not porte
func grimpe() -> bool: return false      # contre un mur, aux réacteurs

func _aura_col() -> Color:
	if has_box: return AURA_BOX
	return AURA_PLAYER if self is Player or team == Duel.NOUS else AURA_ENEMY

func _ready() -> void:
	add_to_group("fighters")
	collision_layer = 2
	collision_mask = 1 | BaseLunaire.DECOR
	shape = CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	h = h_stand
	cap.radius = radius
	cap.height = h_stand
	shape.shape = cap
	shape.position.y = h_stand / 2
	add_child(shape)
	floor_snap_length = 0.4
	floor_max_angle = deg_to_rad(50)

	headlight = SpotLight3D.new()
	headlight.light_color = Color("dfe8ff")
	headlight.light_energy = 0.0
	headlight.spot_range = 38.0
	headlight.spot_angle = 28.0
	headlight.top_level = true
	add_child(headlight)
	aura = OmniLight3D.new()
	aura.light_color = AURA_PLAYER if self is Player else AURA_ENEMY
	aura.omni_range = 5.0
	aura.position.y = h_stand * 0.6
	aura.distance_fade_enabled = true   # trop loin pour se voir : la lumière est coupée
	aura.distance_fade_begin = 70.0
	aura.distance_fade_length = 20.0
	add_child(aura)
	_load_model()
	_make_bubble()

# charge le modèle du perso (perso_path) avec ses animations ; peut être rappelé pour changer de perso
func _load_model() -> void:
	if model:
		for k in held: held[k].queue_free()      # autre perso, autre taille d armes
		held.clear()
		gun = null
		model.free()
		bones.clear()
		cur = ""
	model = (load(perso_path) as PackedScene).instantiate()
	add_child(model)
	ap = model.find_children("*", "AnimationPlayer", true, false)[0]
	sk = model.find_children("*", "Skeleton3D", true, false)[0]
	var own: Animation = ap.get_animation(ap.get_animation_list()[0])
	var lib := AnimLib.build(own, sk.get_bone_rest(sk.find_bone("mixamorig_Hips")).origin.y)
	for l in ap.get_animation_library_list(): ap.remove_animation_library(l)
	ap.add_animation_library("", lib)
	ap.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	for b in ["Hips", "Spine", "Spine1", "Spine2", "RightHand", "LeftHand", "LeftArm", "RightForeArm", "Head", "RightArm", "LeftForeArm", "LeftUpLeg", "RightUpLeg", "LeftLeg", "RightLeg", "LeftFoot", "RightFoot", "LeftToeBase", "RightToeBase"]:
		bones[b] = sk.find_bone("mixamorig_" + b)
	for m in model.find_children("*", "MeshInstance3D", true, false):
		(m as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		(m as MeshInstance3D).layers = 2   # les décalques au sol (cercles, cratères) ne se projettent pas sur les robots
	_tune_model()
	habille_camp()
	_play("idle", 1.0)
	ap.advance(0.0)
	_fit_height()
	carrure = Perso.CARRURE.get(perso_path, {})
	_mesure_repos()
	_calib_mains()

func _tune_model() -> void:
	pass

func _robot_peint() -> bool: return false

# modes à deux camps : tout le robot prend la couleur de son camp, vert pour le joueur et ses alliés, rouge en face
func habille_camp() -> void:
	if team == 0: return
	if _robot_peint(): paint_robot(0.36 if team == Duel.NOUS else 0.0, 0.18, 0.42)      # robot peint : gris à peine teinté
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/camp.gdshader")
	m.set_shader_parameter("couleur", AURA_PLAYER if team == Duel.NOUS else AURA_ENEMY)
	m.set_shader_parameter("teinte", 0.05 if self is Player else 0.2)      # plus discret sur le joueur, vu de près
	for n in model.find_children("*", "MeshInstance3D", true, false):
		(n as MeshInstance3D).material_overlay = m

# matières du robot (comme tuneChar en JS) : peinture de couleur sur les 2 premières matières,
# voyants lumineux verts, métal sombre et métal brossé
func paint_robot(hue: float, sat := 0.75, val := 0.8) -> void:
	Perso.paint_robot(model, hue, sat, val)

# met le perso à la taille voulue : sommet de la tête et bout des pieds mesurés dans la pose animée
func _fit_height() -> void:
	var y := func(n: String) -> float:
		var b := sk.find_bone("mixamorig_" + n)
		return sk.get_bone_global_pose(b).origin.y if b >= 0 else NAN
	var top: float = y.call("HeadTop_End")
	if is_nan(top): top = y.call("Head") * 1.08
	var bot: float = minf(y.call("LeftToe_End"), y.call("RightToe_End"))
	if is_nan(bot): bot = y.call("LeftFoot") - 0.05 * top
	var k := height / (top - bot)
	model.scale = Vector3(k * bulk, k, k * bulk)
	model.position.y = -bot * k
	_mscale = model.scale
	_my = model.position.y
	hips_h = sk.get_bone_rest(sk.find_bone("mixamorig_Hips")).origin.y * k

# ---------------- bouclier : bulle d énergie bleue
func _make_bubble() -> void:
	bubble = MeshInstance3D.new()
	var s := SphereMesh.new()
	s.radius = 0.5
	s.height = 1.0
	s.radial_segments = 40
	s.rings = 20
	bubble.mesh = s
	var m := ShaderMaterial.new()
	m.shader = preload("res://shaders/shield.gdshader")
	bubble.material_override = m
	bubble.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	bubble.layers = 2
	add_child(bubble)

# demi-axes de la bulle (ellipsoïde autour de la capsule)
func _bubble_axes() -> Vector3:
	var r := radius * bulk + 0.38
	return Vector3(r, h / 2 + 0.3, r)

# un tir allant de o vers pt touche ce combattant : s il a du bouclier, la bulle l arrête avant le corps.
# Renvoie le point d impact sur la bulle (ou pt sans bouclier).
func shield_block(o: Vector3, pt: Vector3) -> Vector3:
	if sh <= 0 or not alive: return pt
	var ax := _bubble_axes()
	var c := global_position + Vector3(0, h / 2, 0)
	var o2 := (o - c) / ax
	var d2 := (pt - o) / ax
	var A := d2.dot(d2)
	var B := 2.0 * o2.dot(d2)
	var C := o2.dot(o2) - 1.0
	var disc := B * B - 4.0 * A * C
	var p := pt
	if C > 0 and disc > 0 and A > 0.0001:
		var tt := (-B - sqrt(disc)) / (2.0 * A)
		if tt >= 0.0 and tt <= 1.0: p = o + (pt - o) * tt
	bubble_flash = 1.0
	bubble_hit_t = 0.0
	Sfx.at("shield_hit", p, -4.0, 1.0, 6.0)
	(bubble as GeometryInstance3D).set_instance_shader_parameter("hit", (p - c) / ax)
	return p

func _update_bubble(dt: float) -> void:
	if not bubble: return
	bubble_flash = maxf(0.0, bubble_flash - dt * 2.2)
	bubble_hit_t = minf(1.0, bubble_hit_t + dt * 1.8)
	# toujours affichée (shader déjà compilé quand le 1er tir arrive) ; invisible à flash 0
	bubble.visible = alive
	if not alive: return
	var ax := _bubble_axes()
	bubble.scale = ax * 2.0
	bubble.position = Vector3(0, h / 2, 0)
	bubble.global_basis = Basis.from_scale(ax * 2.0)
	bubble.set_instance_shader_parameter("flash", bubble_flash)
	bubble.set_instance_shader_parameter("hit_t", bubble_hit_t)
	bubble.set_instance_shader_parameter("strength", clampf(sh / SH_MAX, 0.0, 1.0))

# ---------------- inventaire ----------------
func init_inv(items: Array, am := {}, inf := false) -> void:
	inv = [null, null, null, null, null, null]
	for i in items.size(): inv[i + 1] = items[i]
	ammo = {"leg": 0, "moy": 0, "lou": 0, "car": 0, "roq": 0}
	ammo.merge(am, true)
	ammo_inf = inf
	slot = 0
	for i in range(1, 6):
		if inv[i] != null:
			slot = i
			break

# projette son bouclier, modelé en mur, rampe ou étage ; faux s il n a plus de charge (ou, n : donnés par un autre PC)
func leve_ecran(forme := Ecran.MUR, ou = null, n := -1) -> bool:
	if not alive or charges < 1.0: return false
	charges -= 1.0
	ecran_n = ecran_n + 1 if n < 0 else n
	var place: Transform3D = Ecran.pose(self, forme) if ou == null else ou
	var e := Ecran.new(self, forme, ecran_n)
	add_child(e)
	e.leve(place)
	geste = 0.55
	fire_t = maxf(fire_t, 0.3)
	Net.dit("ecran", [self, forme, place, ecran_n])
	return true

func ses_ecrans() -> Array[Ecran]:
	var l: Array[Ecran] = []
	for c in get_children():
		if c is Ecran and not (c as Ecran).fini: l.append(c)
	return l

# arme de départ seule (début de partie, réapparition)
func give_start() -> void:
	charges = Ecran.CHARGES
	for e in ses_ecrans(): e.baisse()
	init_inv([Weapons.new_weapon(start_gun[0], start_gun[1])], {}, true)
	slot = 1

func free_slot() -> int:
	for i in range(1, MAX_GUNS + 1):
		if inv[i] == null: return i
	return -1

# prend une arme : place libre, sinon remplace celle en main (rendue à l appelant pour la laisser au sol)
func take_weapon(it: Dictionary):
	var s := free_slot()
	var old = null
	if s < 0:
		s = slot if slot >= 1 and slot <= MAX_GUNS else 1
		old = inv[s]
	inv[s] = it
	switch_slot(s)
	return old

# détruit : ses armes tombent au sol, un autre peut les ramasser
func drop_weapons() -> void:
	var n := 0
	for i in range(1, 6):
		if inv[i] == null: continue
		var a := randf() * TAU
		Pickup.spawn(get_parent(), inv[i], global_position + Vector3(cos(a), 0.5, sin(a)) * (0.6 + n * 0.5))
		inv[i] = null
		n += 1
	slot = 0

func cur_item():
	return inv[slot] if slot > 0 else null

func wpn() -> Dictionary:
	return Weapons.stat(cur_item())      # {} : mains vides

func reserve(a: String) -> float:
	return INF if ammo_inf else float(ammo.get(a, 0))

func switch_slot(s: int) -> void:
	slot = s
	reload_t = 0.0
	cd = maxf(cd, 0.2)

func next_slot(dir: int) -> void:
	for k in range(1, 7):
		var s := posmod(slot + dir * k, 6)
		if s > 0 and inv[s] != null:
			switch_slot(s)
			return

func start_reload() -> void:
	var it = cur_item()
	if it == null: return
	var w := wpn()
	if reload_t > 0 or it.mag >= w.mag: return
	if reserve(w.ammo) <= 0: return
	reload_t = w.rel
	reload_dur = w.rel
	reload_slot = slot
	_mag_out = false
	_mag_in = false
	Sfx.at("reload", global_position + Vector3(0, 1.2, 0), -6.0, 1.0, 3.0)

func _finish_reload() -> void:
	var it = inv[reload_slot]
	if it == null: return
	var w := Weapons.stat(it)
	var take := int(minf(w.mag - it.mag, reserve(w.ammo)))
	if take <= 0: return
	it.mag += take
	if not ammo_inf: ammo[w.ammo] -= take

# ---------------- tir ----------------
func muzzle_pos() -> Vector3:
	if gun and gun.visible:
		var fl := gun.get_node_or_null("Flash")
		if fl:
			# l arme est longue : si un mur (ou un ennemi) est plus près que le bout du canon, le tir part de devant lui
			var c := global_position + Vector3(0, h - 0.5, 0)
			var v: Vector3 = fl.global_position - c
			if v.length() < 0.2: return fl.global_position
			var hh := _ray(c, v.normalized(), v.length())
			return hh.position - v.normalized() * 0.1 if hh else fl.global_position
	var f := Vector3(sin(yaw), 0, cos(yaw))
	var r := Vector3(-cos(yaw), 0, sin(yaw))
	return global_position + r * 0.3 + f * 0.5 + Vector3(0, h - 0.5, 0)

func _couleur_tir() -> Color:
	return Color(1, 0.66, 0.26) if self is Player else (Color(0.35, 1.0, 0.45) if team == Duel.NOUS else Color(1, 0.36, 0.2))

# ce qu une balle a touché (pour l image du tir chez les autres joueurs)
const T_SOL := 1
const T_METAL := 2
const T_BOUCLIER := 3
const T_DOME := 4

# o, d : origine et direction de visée (caméra pour le joueur) ; t_min : ignore ce qui est entre la caméra et le perso
func shoot(o: Vector3, d: Vector3, t_min := 0.0, ads := false) -> bool:
	var w := wpn()
	var it = cur_item()
	if cd > 0 or reload_t > 0 or not w.has("dmg"): return false
	if it.mag <= 0:
		start_reload()
		return false
	it.mag -= 1
	cd = 1.0 / w.rate
	SpawnDome.on_shot(self)   # tirer depuis un dôme de départ le brise
	fire_t = 0.45
	var sp: float = w.sa if ads else w.sh
	if not au_sol(): sp *= 1.6
	if crouch: sp *= 0.75
	sp += err
	# l arme se met en joue tout de suite : même la première balle part du canon
	vise = aim_point() if self is Player else o + d * 60.0
	up_w = 1.0
	tient_w = 1.0
	if sk and is_inside_tree(): _tenir_arme()
	var mz := muzzle_pos()
	if gun and gun.has_node("Flash"): (gun.get_node("Flash") as Flash).fire()
	kick = 1.0 if w.has("pel") else (0.8 if it.t == "minigun" else 0.55)
	var feu: float = Weapons.FEU.get(it.t, 1.0)
	if not w.get("beam", false) and it.t != "rpg":
		Fx.casing(mz - d * 0.75, Vector3(-cos(yaw), 0, sin(yaw)), feu)
	var snd: String = {"minigun": "mg", "rpg": "pump"}.get(it.t, it.t)
	var tcol := _couleur_tir()
	var pts := PackedVector3Array()      # en ligne : ce que les autres doivent voir
	var quoi := PackedByteArray()
	# laser de drone : un gros rayon qui suit la visée pendant 0,9 s
	if w.get("beam", false):
		beam_t = BEAM_T
		beam_tick = 0.0
		beam_dmg = w.dmg
		Net.dit("rayon", [self])
		Sfx.at("beam_fire", mz, 4.0, 1.08, 14.0)
		return true
	Sfx.at(snd, mz, 3.0 if it.t == "laser" else 0.0, 1.08 if it.t == "minigun" else (0.8 if it.t == "laser" else 1.0), 10.0)
	bloom = minf(1.6, bloom + (1.0 if (w.has("pel") or w.has("scope")) else 0.25))
	for k in int(w.get("pel", 1)):
		var dd := _jitter(d, sp)
		var hh := _ray(o + dd * t_min, dd, w.range)
		var pt: Vector3 = hh.position if hh else o + dd * (t_min + w.range)
		# vérifie que rien ne bloque entre le canon et le point visé
		var v := pt - mz
		if v.length() > 0.6:
			var h2 := _ray(mz, v.normalized(), v.length() - 0.05)
			if h2:
				hh = h2
				pt = h2.position
		var blocked := false
		if hh and hh.collider.has_method("absorb"):      # dôme de départ ou bouclier projeté
			var dmg0: float = w.dmg
			hh.collider.absorb(pt, dmg0)
			Fx.tracer(mz, pt, tcol, feu, k == 0, self is Player)
			pts.append(pt)
			quoi.append(T_DOME)
			continue
		if hh and hh.collider is Fighter and (hh.collider as Fighter).sh > 0:
			pt = (hh.collider as Fighter).shield_block(mz, pt)
			blocked = true
		if hh:
			if blocked: Fx.spark(pt, (pt - mz).normalized() * -1.0, Color(0.4, 0.75, 1.0))
			else:
				Fx.impact(pt, hh.normal, hh.collider is Fighter or hh.collider.has_method("hurt"), feu, Fx.trajet(mz.distance_to(pt)))
				if k == 0: Sfx.at("hit_metal" if (hh.collider is Fighter or hh.collider.has_method("hurt")) else "hit_dirt", pt, -8.0, 1.0, 4.0)
			var dmg: float = w.dmg
			if w.has("pel"): dmg *= clampf(1.0 - (pt.distance_to(mz) - 6.0) / 30.0, 0.25, 1.0)
			_apply_hit(hh, dmg)
		Fx.tracer(mz, pt, tcol, feu, k == 0, self is Player)
		pts.append(pt)
		quoi.append(0 if not hh else (T_BOUCLIER if blocked else (T_METAL if hh.collider is Fighter or hh.collider.has_method("hurt") else T_SOL)))
	Net.dit("tire", [self, pts, quoi])
	return true

# ---------------- gros rayon (laser de drone ramassé)
const BEAM_T := 0.9
var beam_t := 0.0
var beam_tick := 0.0
var beam_dmg := 0
var beam_fx: Node3D
var beam_mats: Array[StandardMaterial3D] = []
var beam_light: OmniLight3D

func _make_beam() -> void:
	beam_fx = Node3D.new()
	beam_fx.top_level = true
	add_child(beam_fx)
	for j in 2:
		var mi := MeshInstance3D.new()
		var c := CylinderMesh.new()
		c.top_radius = 0.13 if j == 0 else 0.045
		c.bottom_radius = c.top_radius
		c.height = 1.0
		c.radial_segments = 10
		c.rings = 1
		c.cap_top = false
		c.cap_bottom = false
		mi.mesh = c
		mi.rotation.x = PI / 2
		mi.position.z = -0.5
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		m.albedo_color = Color(0.15, 0.6, 1.0, 0.75) if j == 0 else Color(0.85, 0.97, 1.0, 1.0)
		mi.material_override = m
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		beam_fx.add_child(mi)
		beam_mats.append(m)
	beam_light = OmniLight3D.new()
	beam_light.top_level = true
	beam_light.light_color = Color(0.3, 0.7, 1.0)
	beam_light.omni_range = 6.0
	add_child(beam_light)

# point que l arme doit viser (le joueur le remplace par ce qui est sous le viseur)
func aim_point() -> Vector3:
	if fire_t > 0 and vise != Vector3.ZERO: return vise
	var cp := cos(pitch)
	return global_position + Vector3(0, h - 0.5, 0) + Vector3(sin(yaw) * cp, sin(pitch), cos(yaw) * cp) * 60.0

# point visé par le rayon (le joueur le remplace par le point sous le viseur)
func beam_target() -> Vector3:
	var cp := cos(pitch)
	return muzzle_pos() + Vector3(sin(yaw) * cp, sin(pitch), cos(yaw) * cp) * 120.0

func _beam_update(dt: float) -> void:
	if beam_t <= 0.0:
		if beam_fx and beam_fx.visible:
			beam_fx.visible = false
			beam_light.light_energy = 0.0
		return
	if beam_fx == null: _make_beam()
	beam_t -= dt
	beam_tick -= dt
	var it = cur_item()
	if not alive or it == null or it.t != "laser":
		beam_t = 0.0
		return
	var mz := muzzle_pos()
	var d := (beam_target() - mz).normalized()
	var hh := _ray(mz, d, 120.0)
	var pt: Vector3 = hh.position if hh else mz + d * 120.0
	var hurt_now := beam_tick <= 0.0
	if hurt_now: beam_tick = 0.1
	if hh:
		var c = hh.collider
		if c is Fighter and (c as Fighter).sh > 0:
			if hurt_now: pt = (c as Fighter).shield_block(mz, pt)
			else: pt = mz + d * maxf(0.0, mz.distance_to(pt) - 0.6)
		if hurt_now:
			if c.has_method("absorb"): c.absorb(pt, beam_dmg)
			else: _apply_hit(hh, beam_dmg)
		if randf() < 0.5: Fx.spark(pt, -d, Color(0.4, 0.8, 1.0), 3)
	var k := clampf(beam_t / BEAM_T, 0.0, 1.0)
	var w := (0.6 + 0.4 * sin(Time.get_ticks_msec() * 0.06)) * (1.0 if k > 0.2 else k / 0.2)
	var L := maxf(mz.distance_to(pt), 0.1)
	var bb := Basis.looking_at(d, Vector3.UP)
	var sw := 1.0 + 0.3 * w
	beam_fx.visible = true
	beam_fx.global_transform = Transform3D(Basis(bb.x * sw, bb.y * sw, bb.z * L), mz)
	for i in beam_mats.size(): beam_mats[i].albedo_color.a = (0.75 if i == 0 else 1.0) * (0.4 + 0.6 * w)
	beam_light.global_position = pt - d * 0.5
	beam_light.light_energy = 4.0 * w
	fire_t = 0.45
	if gun and gun.has_node("Flash") and randf() < 0.3: (gun.get_node("Flash") as Flash).fire()

func _jitter(d: Vector3, s: float) -> Vector3:
	if s <= 0: return d
	return (d + Vector3(randf_range(-s, s), randf_range(-s, s), randf_range(-s, s))).normalized()

func _ray(o: Vector3, d: Vector3, dist: float) -> Dictionary:
	var sans: Array[RID] = [get_rid()]
	if ride_rid.is_valid(): sans.append(ride_rid)
	for e: Ecran in get_tree().get_nodes_in_group("ecrans"):      # on tire à travers les boucliers de son camp
		if e.protege(self): sans.append(e.get_rid())
	if team != 0 or self is BotStation:      # les tirs traversent les alliés
		for f in get_tree().get_nodes_in_group("fighters"):
			if f != self and allied(f):
				sans.append((f as Fighter).get_rid())
	var q := PhysicsRayQueryParameters3D.create(o, o + d * dist, 1 | 2, sans)
	return Ecran.rayon(get_world_3d().direct_space_state, q)

func _apply_hit(hh: Dictionary, dmg: float, melee := false) -> void:
	var c = hh.collider
	if c.has_method("hurt"):   # drones, tourelles
		var nd := roundi(dmg)
		var vrai: int = c.reel(nd) if c.has_method("reel") else nd      # blindage : ce qu il a vraiment subi
		c.hurt(nd, self)
		nd = vrai
		hit_landed.emit(c, nd, false)
		return
	if c.has_method("take_damage"):
		c.take_damage(dmg, melee)
		return
	if c is Fighter:
		var head: bool = hh.position.y > c.global_position.y + c.h - 0.42
		var m: float = wpn().get("hs", 1.0) if head else 1.0
		var n := roundi(dmg * m)
		if Net.client(): Net.dit("touche", [c, cur_item(), head, dmg / wpn().dmg])      # l hôte compte les dégâts
		else: c.damage(n, self, head)
		hit_landed.emit(c, n, head)

func damage(dmg: int, att: Fighter, _head: bool) -> void:
	if not alive or (att != self and allied(att)) or Net.client(): return
	hurt_t = 0.5
	if att: last_cause = ""
	if sh > 0:
		var a := mini(sh, dmg)
		sh -= a
		hp -= dmg - a
		if last_cause != "froid": bubble_flash = maxf(bubble_flash, 0.7)
		if sh <= 0 and bubble:   # bouclier brisé : éclats bleus
			Fx.spark(global_position + Vector3(0, h / 2, 0), Vector3.UP, Color(0.35, 0.7, 1.0), 14)
	else: hp -= dmg
	if hp <= 0:
		meurt()
		if not dummy:
			drop_weapons()
			if not humain:   # un robot détruit lâche un kit de réparation
				RepairKit.spawn(get_parent(), global_position + Vector3(randf_range(-0.8, 0.8), 0.5, randf_range(-0.8, 0.8)))
		died.emit(att)

func meurt() -> void:
	hp = 0
	alive = false
	Sfx.at("death", global_position + Vector3(0, 1.2, 0), 0.0, 1.0, 10.0)
	if not dummy: _death_blast()

# robot détruit : explosion, débris, il brûle jusqu à sa réapparition
var death_fire: Node3D
var ride_rid := RID()
func shield_max() -> int: return 0
func hp_max() -> int: return 100      # véhicule où l on est assis : nos tirs le traversent
func _death_blast() -> void:
	var p := global_position + Vector3(0, h * 0.55, 0)
	Fx.explosion(p, 1.0 + 0.3 * bulk)
	Fx.debris(p, Color(0.75, 0.72, 0.66))
	clear_death_fire()
	death_fire = Fx.flames(0.6 + 0.3 * bulk)
	add_child(death_fire)
	death_fire.position = Vector3(0, 0.4, 0)
	var fid := death_fire.get_instance_id()   # identifiant (pas le nœud) : il peut être supprimé avant la fin du délai
	get_tree().create_timer(14.0, false).timeout.connect(func() -> void:
		if death_fire and is_instance_valid(death_fire) and death_fire.get_instance_id() == fid:
			Fx.extinguish(death_fire, 3.0)
			death_fire = null)

func clear_death_fire() -> void:
	if death_fire and is_instance_valid(death_fire): death_fire.queue_free()
	death_fire = null

# ---------------- animation ----------------
func _play(n: String, ts: float) -> void:
	if not ap.has_animation(n): return
	ap.speed_scale = ts
	if cur == n: return
	ap.play(n, 0.1 if n == "die" else 0.18)
	cur = n

func _posture() -> String:
	var it = cur_item()
	if it != null and it.t == "pistol": return "p_"
	return ""

func animate(dt: float) -> void:
	_update_bubble(dt)
	_beam_update(dt)
	fire_t -= dt
	hurt_t -= dt
	kick = maxf(0.0, kick - dt * 9.0)
	bloom = maxf(0.0, bloom - dt * 2.2)
	cd -= dt
	charges = minf(Ecran.CHARGES, charges + dt / Ecran.RECHARGE)
	geste = maxf(0.0, geste - dt)
	if reload_t > 0:
		reload_t -= dt
		if reload_t <= 0: _finish_reload()
	var nat := AnimLib.natural
	var n := "idle"
	var ts := 1.0
	var t := 0.0
	var ar := absf(mdir)
	if not alive: n = "die"
	elif not au_sol() and air_t > 0.12: n = "jump"
	elif spd > 0.3:
		if crouch: n = "crouch_walk"
		elif spd > 6.0: n = "sprint"
		elif spd > 1.7: n = "run"
		elif ar > 2.3: n = "back"
		elif ar > 0.6: n = "strafe_l" if mdir > 0 else "strafe_r"
		else: n = "walk"
		match n:
			"back": t = wrapf(mdir - PI, -PI, PI)
			"strafe_l", "strafe_r": t = wrapf(mdir - signf(mdir) * PI / 2, -PI, PI)
			_:
				if ar > 1.9: t = wrapf(mdir - PI, -PI, PI)
				else: t = clampf(mdir, -1.6, 1.6)
	elif crouch: n = "crouch"
	if seated and alive:
		n = "idle"
		ts = 1.0
		# le bassin reste face au buggy, le buste tourne vers la visée (jusqu à ~80° de chaque côté)
		t = clampf(wrapf(face_yaw - yaw, -PI, PI), -1.4, 1.4)
	# posture selon l'arme tenue (clips p_… / s_… s'ils existent)
	var pre := _posture()
	if alive and ap.has_animation(pre + n): n = pre + n
	if spd > 0.3 and alive and au_sol():
		ts = spd / maxf(nat.get(n, 1.0) * hips_h * anim_k, 0.3)
		if (n.ends_with("run") or n.ends_with("walk") or n == "sprint" or n == "crouch_walk") and ar > 1.9: ts = -ts
		# course : plutôt que d accélérer le clip, le robot allonge ses foulées (moins de pas, même vitesse) ;
		# une petite part de l allongement vient du temps passé en l air
		var ouvre := 1.0
		if n.ends_with("run") or n == "sprint":
			var long := clampf(absf(ts) / CADENCE, 1.0, FOULEE)
			ts /= long
			ouvre = 1.0 + (long - 1.0) * 0.65
		foulee = lerpf(foulee, ouvre, minf(1.0, dt * 8))
		ts = signf(ts) * clampf(absf(ts), 0.25, 1.8)
		pas_t = clampf(ap.get_animation(n).length / absf(ts) * 0.5, 0.2, 0.7) if ap.has_animation(n) else 0.3
	else: foulee = lerpf(foulee, 1.0, minf(1.0, dt * 8))
	tw = lerp_angle(tw, t, minf(1.0, dt * 10))
	model.transform = Transform3D(Basis(Vector3.UP, face_yaw if face_lock else yaw + tw) * Basis.from_scale(_mscale), Vector3(0, _my, 0))
	_play(n, ts)
	ap.advance(dt)
	_grandes_foulees()
	_debout(dt)
	_ecarte()
	_vol(dt)
	_reception(dt)
	if seated and alive:
		_sit_legs()
		# le corps penche avec le buggy : rotation autour du bassin (qui reste sur le coussin)
		var piv := to_local(sk.global_transform * sk.get_bone_global_pose(bones.Hips).origin)
		model.transform = Transform3D(seat_tilt, piv) * Transform3D(Basis(), -piv) * model.transform
	# lumière du robot : elle palpite, et passe au bleu avec la clef
	_aura_t += dt
	aura.visible = alive
	aura.light_energy = (1.5 + 0.4 * sin(_aura_t * 4.0)) * (0.45 if team != 0 else 1.0)      # deux camps : le robot est déjà teinté
	aura.light_color = aura.light_color.lerp(_aura_col(), minf(1.0, dt * 5.0))
	# phares la nuit
	var cd_ := get_tree().get_first_node_in_group("cold")
	var nt: float = cd_.get("night") if cd_ else 0.0
	headlight.visible = nt > 0.35 and alive
	if headlight.visible:
		headlight.light_energy = (nt - 0.35) * 5.0
		headlight.global_position = global_position + Vector3(0, h - 0.5, 0) + Vector3(sin(yaw), 0, cos(yaw)) * 0.6
		headlight.look_at(headlight.global_position + Vector3(sin(yaw) * cos(pitch), sin(pitch) - 0.15, cos(yaw) * cos(pitch)), Vector3.UP)
	_upper_body(dt)
	_update_held(dt)
	tient_w = lerpf(tient_w, 1.0 if gun and gun.visible else 0.0, minf(1.0, dt * 12))
	_reload_anim()
	_tenir_arme()
	if reduit < 1.0:      # il fond dans la lumière du rayon, son arme avec lui
		var r := Transform3D(Basis.from_scale(Vector3.ONE * reduit), Vector3.ZERO)
		model.transform = r * model.transform
		if gun: gun.global_transform = global_transform * r * global_transform.affine_inverse() * gun.global_transform

# torsion et inclinaison du buste vers la visée
func _upper_body(dt: float) -> void:
	if not alive: return
	var gunh: bool = wpn().has("dmg")
	var want := 1.0 if (gunh and (fire_t > 0 or aiming)) else 0.0
	up_w = lerpf(up_w, want, minf(1.0, dt * 16))
	# le haut du corps regarde dans la direction de visée même si les jambes vont ailleurs ;
	# en joue, l épaule droite avance avec le bras qui tient l arme
	var profil := 0.35 * up_w
	var aim_turn := -tw + profil
	var right := Basis(Vector3.UP, aim_turn - profil) * Vector3(-1, 0, 0)
	var bend := pitch * lerpf(0.3, 0.38, up_w)      # le bras fait le reste (voir _tenir_arme)
	for b: int in [bones.Spine, bones.Spine1, bones.Spine2]:
		if b < 0: continue
		_rotate_bone(b, Quaternion(Vector3.UP, aim_turn / 3.0))
		_rotate_bone(b, Quaternion(right, bend / 3.0))
	if bones.Head >= 0: _rotate_bone(bones.Head, Quaternion(Vector3.UP, -profil))      # la tête reste face à la cible

# ---------------- debout à l arrêt : les clips d attente gardent les genoux pliés, on rapproche les pieds et on déplie les jambes
func _debout(dt: float) -> void:
	var ok := alive and not seated and not crouch and spd <= 0.3 and cur.ends_with("idle")
	droit_w = lerpf(droit_w, 1.0 if ok else 0.0, minf(1.0, dt * 8))
	if droit_w < 0.01 or not alive or seated: return
	if carrure: _dos_droit(droit_w * 0.85)
	var pieds := []
	var monte := INF      # hauteur que le bassin peut prendre avec les deux pieds au sol
	for c: String in ["Left", "Right"]:
		if bones[c + "UpLeg"] < 0 or bones[c + "Leg"] < 0 or bones[c + "Foot"] < 0: return
		var a := _os(c + "UpLeg")
		var b := _os(c + "Leg")
		var p := _os(c + "Foot")
		var L := (a.distance_to(b) + b.distance_to(p)) * 0.996
		# pied ramené vers la verticale de la hanche
		p = Vector3(lerpf(p.x, a.x, 0.35 * droit_w), p.y, lerpf(p.z, a.z, 0.6 * droit_w))
		if carrure:
			# pied à plat, largement écarté, un pied à peine devant l autre
			var sg := 1.0 if c == "Left" else -1.0
			var bas := -_my / _mscale.y + _cheville(c)
			p = p.lerp(Vector3(sg * carrure.pieds * hips_h / _mscale.x, bas, a.z + sg * 0.04 * hips_h / _mscale.z), droit_w)
		pieds.append(p)
		monte = minf(monte, sqrt(maxf(L * L - Vector2(p.x - a.x, p.z - a.z).length_squared(), 0.0)) - (a.y - p.y))
	monte = maxf(monte, 0.0) * droit_w
	for i in 2:
		var c: String = ["Left", "Right"][i]
		var pied := sk.get_bone_global_pose(bones[c + "Foot"]).basis.get_rotation_quaternion()
		_membre(bones[c + "UpLeg"], bones[c + "Leg"], bones[c + "Foot"], pieds[i] - Vector3(0, monte, 0), Vector3(0, 0, 1), 1.0)
		if carrure:
			var plat := Quaternion(Vector3.UP, 0.2 if i == 0 else -0.2) * sk.get_bone_global_rest(bones[c + "Foot"]).basis.get_rotation_quaternion()
			pied = pied.slerp(plat, droit_w)
		_oriente(bones[c + "Foot"], pied, 1.0)
	model.position.y += monte * _mscale.y

# hauteur de la cheville au-dessus du sol, pied à plat (repère du squelette)
func _cheville(c: String) -> float:
	var y := sk.get_bone_global_rest(bones[c + "Foot"]).origin.y
	var bout := INF
	for n: String in ["ToeBase", "Toe_End"]:
		var b := sk.find_bone("mixamorig_" + c + n)
		if b >= 0: bout = minf(bout, sk.get_bone_global_rest(b).origin.y)
	return y - bout if bout < INF else y

# remet le bassin, le dos et la tête dans la position droite d origine du modèle
func _dos_droit(w: float) -> void:
	for n: String in ["Hips", "Spine", "Spine1", "Spine2", "Neck", "Head", "LeftShoulder", "RightShoulder"]:
		var b := sk.find_bone("mixamorig_" + n)
		if b >= 0: sk.set_bone_pose_rotation(b, sk.get_bone_pose_rotation(b).slerp(sk.get_bone_rest(b).basis.get_rotation_quaternion(), w))

# ---------------- en l air : jambes ramassées puis tendues à la poussée, corps penché du côté où il va, jambes qui
# traînent et battent doucement pendant qu il flotte, puis qui se préparent au sol
const LISSE := 0.16
func _vol(dt: float) -> void:
	var haut := alive and not seated and air_t > 0.0 and not au_sol() and not grimpe()      # air_t reste à 0 pour les robots posés sans physique (menu)
	pousse_t += dt
	if haut:
		vol_t += dt
		chute = maxf(chute, -velocity.y)
	else:
		if vol_t > 0.35 and alive and not seated and au_sol():
			choc_t = 0.0
			choc = clampf((chute - 5.0) / 9.0, 0.25, 1.0)
			_poussiere_pieds()
		vol_t = 0.0
		chute = 0.0
		pousse_t = 9.0
	var pousse := pousse_t < 8.0
	var but := 0.0
	if haut: but = 1.0 if pousse else smoothstep(0.2, 0.55, vol_t) * 0.75
	vol_w = move_toward(vol_w, but, dt / (LISSE if haut else 0.12))
	penche = penche.lerp(Vector3(velocity.x, 0, velocity.z) if haut else Vector3.ZERO, 1.0 - exp(-dt * 7.0))
	if vol_w < 0.01 or not alive or seated: return
	var w := smoothstep(0.0, 1.0, vol_w)
	for n: String in ["LeftUpLeg", "LeftLeg", "LeftFoot", "RightUpLeg", "RightLeg", "RightFoot", "Hips"]: if bones.get(n, -1) < 0: return
	# corps entier autour du bassin
	var v := penche.length()
	var ang := minf(v * 0.034, 0.58) * w
	if pousse: ang *= 1.0 + 0.30 * exp(-pousse_t * 2.5)
	var axe := Vector3.UP.cross(penche / v) if v > 0.3 else Vector3.RIGHT
	var piv := to_local(sk.global_transform * sk.get_bone_global_pose(bones.Hips).origin)
	model.transform = Transform3D(Basis(axe, ang), piv) * Transform3D(Basis(), -piv) * model.transform
	var rep := model.global_basis.orthonormalized().inverse()
	# le buste et la tête se redressent : il regarde toujours où il vise
	var axs := (rep * axe).normalized()
	var respire := sin(vol_t * 3.0) * 0.11 * w      # le buste pivote à l opposé des jambes
	for b: int in [bones.Spine, bones.Spine1, bones.Spine2]:
		if b >= 0: _rotate_bone(b, Quaternion(axs, -ang * 0.17) * Quaternion(Vector3.UP, respire))
	if bones.Head >= 0: _rotate_bone(bones.Head, Quaternion(axs, -ang * 0.35))
	# jambes, en longueurs de jambe depuis la hanche : [vers le bas, vers l avant]
	var vl := rep * penche
	var ramasse := smoothstep(0.0, 0.08, pousse_t) * smoothstep(0.32, 0.17, pousse_t) if pousse else 0.0
	var tendu := smoothstep(0.17, 0.33, pousse_t) * smoothstep(0.95, 0.50, pousse_t) if pousse else 0.0
	var pret := smoothstep(2.5, 8.0, -velocity.y)      # il redescend : pieds devant, prêts à encaisser
	for c: String in ["Left", "Right"]:
		var sg := 1.0 if c == "Left" else -1.0
		var a := _os(c + "UpLeg")
		var L := a.distance_to(_os(c + "Leg")) + _os(c + "Leg").distance_to(_os(c + "Foot"))
		var bat := sin(vol_t * 3.0 + (0.0 if sg > 0.0 else PI * 0.85))
		var p := Vector2(0.76 - 0.13 * bat, (0.20 if sg < 0.0 else -0.26) + 0.30 * bat - clampf(vl.z, -10.0, 14.0) * 0.012)
		p = p.lerp(Vector2(0.88, 0.14 + 0.16 * sg), pret)
		p = p.lerp(Vector2(0.95, -0.30 - 0.14 * sg), tendu)
		p = p.lerp(Vector2(0.44, 0.24 + 0.08 * sg), ramasse)
		var x := sg * (0.10 + 0.10 * (1.0 - tendu)) - clampf(vl.x, -10.0, 10.0) * 0.010
		_membre(bones[c + "UpLeg"], bones[c + "Leg"], bones[c + "Foot"], a + Vector3(x, -p.x, p.y) * L, Vector3(sg * 0.15, 0, 1), w)
		# pointe du pied vers le bas, à plat avant de toucher
		var pointe := lerpf(0.55 + 0.35 * tendu + 0.12 * bat, -0.05, pret * (1.0 - tendu))
		_oriente(bones[c + "Foot"], Quaternion(Vector3.RIGHT, pointe) * sk.get_bone_global_rest(bones[c + "Foot"]).basis.get_rotation_quaternion(), w)

# ---------------- réception : le bassin descend, les pieds restent au sol, puis il se relève
const RECEPTION := 0.6
func _reception(dt: float) -> void:
	choc_t += dt
	if choc_t > RECEPTION or not alive or seated or not au_sol(): return
	var k := choc_t / RECEPTION
	var bas := smoothstep(0.0, 0.22, k) * (1.0 - smoothstep(0.30, 1.0, k)) * choc * (0.55 if spd > 3.0 else 1.0)
	if bas < 0.01: return
	for n: String in ["LeftUpLeg", "LeftLeg", "LeftFoot", "RightUpLeg", "RightLeg", "RightFoot"]: if bones.get(n, -1) < 0: return
	var L := _os("LeftUpLeg").distance_to(_os("LeftLeg")) + _os("LeftLeg").distance_to(_os("LeftFoot"))
	var d := L * 0.40 * bas
	for c: String in ["Left", "Right"]:
		var q := sk.get_bone_global_pose(bones[c + "Foot"]).basis.get_rotation_quaternion()
		_membre(bones[c + "UpLeg"], bones[c + "Leg"], bones[c + "Foot"], _os(c + "Foot") + Vector3(0, d, 0), Vector3(0.15 if c == "Left" else -0.15, 0, 1), 1.0)
		_oriente(bones[c + "Foot"], q, 1.0)
	model.position.y -= d * _mscale.y
	for b: int in [bones.Spine, bones.Spine1]:
		if b >= 0: _rotate_bone(b, Quaternion(Vector3.RIGHT, 0.18 * bas))

func _poussiere_pieds() -> void:
	Fx.dust(global_position)
	if choc > 0.45:
		for i in 3: Fx.dust(global_position + Vector3(radius * 1.3, 0, 0).rotated(Vector3.UP, TAU * i / 3.0 + yaw))

# grandes foulées : les jambes s ouvrent plus que dans le clip, autour de la hanche
const FOULEE := 1.85      # allongement maximal des pas en course
const CADENCE := 0.84     # vitesse de lecture du clip visée en course (plus petit : moins de pas, plus longs)
func _grandes_foulees() -> void:
	if foulee < 1.01 or not alive or seated or not au_sol(): return
	for c: String in ["Left", "Right"]:
		if bones[c + "UpLeg"] < 0 or bones[c + "Foot"] < 0: return
		var v := _os(c + "Foot") - _os(c + "UpLeg")
		_rotate_bone(bones[c + "UpLeg"], Quaternion(Vector3(1, 0, 0), -(foulee - 1.0) * atan2(v.z, -v.y)))

# en marche et en course : jambes un peu écartées pour que les gros pieds ne se croisent pas
func _ecarte() -> void:
	if carrure.is_empty() or carrure.has("v") or not alive or seated or droit_w > 0.99: return
	for c: String in ["Left", "Right"]:
		var h0 := bones[c + "UpLeg"] as int
		var f0 := bones[c + "Foot"] as int
		if h0 < 0 or f0 < 0: return
		var pied := sk.get_bone_global_pose(f0).basis.get_rotation_quaternion()
		var sg := 1.0 if c == "Left" else -1.0
		var manque: float = (carrure.pieds - absf(sk.get_bone_global_rest(h0).origin.x) * _mscale.x / hips_h) / 0.8      # 0.8 : longueur de jambe
		_rotate_bone(h0, Quaternion(Vector3(0, 0, 1), sg * maxf(manque, 0.0) * (1.0 - droit_w)))
		_oriente(f0, pied, 1.0)

# position d un os dans le repère du squelette
func _os(n: String) -> Vector3:
	return sk.get_bone_global_pose(bones[n]).origin

# donne à un os une orientation voulue (repère du squelette)
func _oriente(b: int, q: Quaternion, w: float) -> void:
	var g := sk.get_bone_global_pose(b).basis.get_rotation_quaternion()
	_rotate_bone(b, Quaternion.IDENTITY.slerp((q * g.inverse()).normalized(), w))

# membre à deux os (bras ou jambe) : amène son bout sur la cible, le coude ou le genou se plie du côté « pole »
func _membre(a: int, b: int, c: int, cible: Vector3, pole: Vector3, w: float) -> void:
	var pa := sk.get_bone_global_pose(a).origin
	var pb := sk.get_bone_global_pose(b).origin
	var pc := sk.get_bone_global_pose(c).origin
	var l1 := pa.distance_to(pb)
	var l2 := pb.distance_to(pc)
	var v := cible - pa
	var d := clampf(v.length(), absf(l1 - l2) * 1.02 + 0.001, (l1 + l2) * 0.998)
	var u := v.normalized()
	var ca := clampf((l1 * l1 + d * d - l2 * l2) / (2.0 * l1 * d), -1.0, 1.0)
	var cote := (pole - u * pole.dot(u)).normalized()
	var coude := pa + u * ca * l1 + cote * sqrt(1.0 - ca * ca) * l1
	_rotate_bone(a, Quaternion.IDENTITY.slerp(Quaternion((pb - pa).normalized(), (coude - pa).normalized()), w))
	pb = sk.get_bone_global_pose(b).origin
	pc = sk.get_bone_global_pose(c).origin
	_rotate_bone(b, Quaternion.IDENTITY.slerp(Quaternion((pc - pb).normalized(), (pa + u * d - pb).normalized()), w))

# ---------------- pose assise : cuisses vers l avant (légèrement écartées), tibias vers le bas et l avant, pieds à plat
func _sit_legs() -> void:
	for sd in [["Left", 1.0], ["Right", -1.0]]:
		var side: String = sd[0]
		var x: float = sd[1] * 0.12      # +X = gauche du perso (il regarde vers +Z)
		_aim_bone(side + "UpLeg", side + "Leg", Vector3(x, 0.05, 1.0))
		# tibia : assez penché pour que la cheville arrive juste au-dessus du plancher (grands persos : plus à la verticale)
		var kb := sk.find_bone("mixamorig_" + side + "Leg")
		var fb := sk.find_bone("mixamorig_" + side + "Foot")
		if kb >= 0 and fb >= 0:
			var s := maxf(model.scale.y, 1e-4)
			var hy := sk.get_bone_global_pose(bones.Hips).origin.y
			var floor_y := hy - (_sit_lift() + seat_floor) / s
			var L := (sk.get_bone_global_pose(fb).origin - sk.get_bone_global_pose(kb).origin).length()
			var drop := clampf(sk.get_bone_global_pose(kb).origin.y - floor_y - 0.1 / s, 0.2 * L, L)
			_aim_bone(side + "Leg", side + "Foot", Vector3(x * 0.5, -drop, sqrt(maxf(L * L - drop * drop, 0.0))))
		_aim_bone(side + "Foot", side + "ToeBase", Vector3(0, -0.25, 1.0))

# tourne un os pour que la direction os -> enfant pointe vers dir (espace du squelette)
func _aim_bone(bn: String, child: String, dir: Vector3) -> void:
	var b := sk.find_bone("mixamorig_" + bn)
	var c := sk.find_bone("mixamorig_" + child)
	if b < 0 or c < 0: return
	var d := sk.get_bone_global_pose(c).origin - sk.get_bone_global_pose(b).origin
	if d.length() < 1e-4: return
	_rotate_bone(b, Quaternion(d.normalized(), dir.normalized()))

# hauteur du bassin au-dessus des pieds, moins l épaisseur des fesses : sert à asseoir le perso sur un siège
func sit_offset() -> float:
	# mesuré sans l inclinaison : hauteur du bassin dans la pose droite
	var p := model.global_transform.affine_inverse() * (sk.global_transform * sk.get_bone_global_pose(bones.Hips).origin)
	return (_mscale.y * p.y + _my) - _sit_lift()

# bassin au-dessus du coussin (épaisseur des fesses)
func _sit_lift() -> float:
	return hips_h * 0.1

# applique une rotation exprimée dans l'espace du squelette à un os
func _rotate_bone(b: int, r: Quaternion) -> void:
	var p := sk.get_bone_parent(b)
	var pg := sk.get_bone_global_pose(p).basis.get_rotation_quaternion() if p >= 0 else Quaternion.IDENTITY
	var local := sk.get_bone_pose_rotation(b)
	sk.set_bone_pose_rotation(b, (pg.inverse() * r * pg) * local)

# ---------------- rechargement animé (sans clip : l arme et le bras gauche sont animés par le code)
var reload_dur := 1.0
var _mag_out := false
var _mag_in := false
var _mag_hand: Node3D
var _mag_type := ""
var _gauche := Vector3.ZERO      # où va la main gauche pendant le rechargement (zéro : sur l arme)
var _mains := {}                 # orientation de chaque main par rapport à l arme (lue sur le clip de tir)
# main au repos : les clips ne plient que deux doigts, et de travers ; ici les quatre se replient ensemble, poignet dans l axe du bras
const REPLI := {"1": 0.62, "2": 1.05, "3": 0.85}
var _repos_d := []               # [os, rotation au repos, axe de pliage, angle, main gauche]
func _mesure_repos() -> void:
	_repos_d.clear()
	for c: String in ["Left", "Right"]:
		var s := 1.0 if c == "Left" else -1.0
		for f: String in ["Index", "Middle", "Ring", "Pinky", "Thumb"]:
			for k: String in ["1", "2", "3"]:
				var b := sk.find_bone("mixamorig_%sHand%s%s" % [c, f, k])
				if b < 0: continue
				var axe := (sk.get_bone_global_rest(b).basis.get_rotation_quaternion().inverse() * Vector3(0, 0, -s)).normalized()
				var a: float = REPLI[k] * {"Index": 0.86, "Middle": 1.0, "Ring": 1.08, "Pinky": 1.14, "Thumb": 0.0}[f] * float(carrure.get("poing", 1.0))
				_repos_d.append([b, sk.get_bone_rest(b).basis.get_rotation_quaternion(), axe, a, c == "Left"])

func _mains_au_repos(ouvre: float) -> void:
	for d: Array in _repos_d: sk.set_bone_pose_rotation(d[0], (d[1] as Quaternion) * Quaternion(d[2], d[3] * (1.0 - ouvre if d[4] else 1.0)))
	for c: String in ["LeftHand", "RightHand"]:
		if bones[c] >= 0: sk.set_bone_pose_rotation(bones[c], sk.get_bone_rest(bones[c]).basis.get_rotation_quaternion())

var _doigts := []                # doigts refermés sur l arme : [os, rotation]

func _reload_u() -> float:
	return 1.0 - reload_t / maxf(reload_dur, 0.01) if reload_t > 0.0 and reload_slot == slot else -1.0

# 0 -> 1 -> 0 pendant le rechargement
func _reload_env() -> float:
	var u := _reload_u()
	if u < 0.0: return 0.0
	return smoothstep(0.0, 0.15, u) * (1.0 - smoothstep(0.85, 1.0, u))

# point du chargeur sur l arme
func _mag_point() -> Vector3:
	var it = cur_item()
	if gun == null or it == null: return global_position + Vector3.UP * h * 0.6
	return gun.global_transform * (Weapons.chargeur(it.t) * _taille(it.t))

# copie du chargeur de l arme en main, centrée sur son milieu
func _mag_mesh() -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var t: String = cur_item().t
	mi.mesh = (gun.get_node("Mag") as MeshInstance3D).mesh
	mi.scale = Vector3.ONE * _taille(t)
	mi.position = -Weapons.chargeur(t) * _taille(t)
	mi.layers = 2
	return mi

# chargeur vide qui tombe au sol puis disparaît
func _drop_mag(p: Vector3) -> void:
	var rb := RigidBody3D.new()
	rb.collision_layer = 0
	rb.collision_mask = 1
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(0.07, 0.22, 0.12)
	cs.shape = bs
	rb.add_child(cs)
	rb.add_child(_mag_mesh())
	get_parent().add_child(rb)
	rb.global_transform = Transform3D(gun.global_basis.orthonormalized(), p)
	rb.linear_velocity = Vector3(randf_range(-0.5, 0.5), -1.0, randf_range(-0.5, 0.5)) + velocity * 0.5
	rb.angular_velocity = Vector3(randf_range(-6, 6), randf_range(-6, 6), randf_range(-6, 6))
	get_tree().create_timer(4.0, false).timeout.connect(rb.queue_free)

# main gauche : va au chargeur, le retire, en prend un neuf à la ceinture, l enclenche, revient sur l arme
func _reload_anim() -> void:
	var u := _reload_u()
	_gauche = Vector3.ZERO
	if _mag_hand: _mag_hand.visible = false
	if u < 0.0 or not alive or gun == null or not gun.visible: return
	var mp := _mag_point()
	var rt := Vector3(-cos(yaw), 0, sin(yaw))
	var fw := Vector3(sin(yaw), 0, cos(yaw))
	var pouch := global_position + Vector3.UP * h * 0.48 - rt * (radius * bulk * 0.8) + fw * 0.12
	var grip := _prise_avant
	if u < 0.3: _gauche = grip.lerp(mp, smoothstep(0.1, 0.3, u))
	elif u < 0.48: _gauche = mp.lerp(pouch, smoothstep(0.3, 0.48, u))
	elif u < 0.7: _gauche = pouch.lerp(mp, smoothstep(0.5, 0.7, u))
	else: _gauche = mp.lerp(grip, smoothstep(0.72, 0.92, u))
	# chargeur vide qui tombe, chargeur neuf dans la main, clic quand il s enclenche
	if u >= 0.3 and not _mag_out:
		_mag_out = true
		if gun.has_node("Mag") and cur_item().t != "rpg": _drop_mag(mp)      # la roquette, elle, est partie
	if u >= 0.7 and not _mag_in:
		_mag_in = true
		kick = maxf(kick, 0.5)
		Sfx.at("hit_metal", mp, -10.0, 0.7, 3.0)
	_show_new_mag(u)

# une fois par perso : on pose le clip de tir (arme en joue droit devant) pour lire comment les mains et les doigts
# se placent autour d une arme, puis on remet la pose comme avant
func _calib_mains() -> void:
	_mains.clear()
	_doigts.clear()
	if not ap.has_animation("fire"): return
	var saved := {}
	for b in sk.get_bone_count(): saved[b] = sk.get_bone_pose_rotation(b)
	var a := ap.get_animation("fire")
	for i in a.get_track_count():
		if a.track_get_type(i) != Animation.TYPE_ROTATION_3D: continue
		var bn := String(a.track_get_path(i)).get_slice(":", 1)
		var b := sk.find_bone(bn)
		if b < 0: continue
		var q := a.rotation_track_interpolate(i, 0.0)
		sk.set_bone_pose_rotation(b, q)
		if bn.contains("Hand") and not bn.ends_with("Hand"): _doigts.append([b, q, bn.contains("Left")])
	for c: String in ["LeftHand", "RightHand"]:
		if bones[c] >= 0: _mains[c] = sk.get_bone_global_pose(bones[c]).basis.get_rotation_quaternion()
	for b in saved: sk.set_bone_pose_rotation(b, saved[b])

# chargeur neuf dans la main gauche entre la ceinture et l arme
func _show_new_mag(u: float) -> void:
	if u < 0.48 or u >= 0.7 or not gun.has_node("Mag"): return
	var t: String = cur_item().t
	if _mag_hand == null or _mag_type != t:
		if _mag_hand: _mag_hand.queue_free()
		_mag_type = t
		_mag_hand = Node3D.new()
		_mag_hand.top_level = true
		_mag_hand.add_child(_mag_mesh())
		add_child(_mag_hand)
	_mag_hand.visible = true
	_mag_hand.global_transform = Transform3D(Basis(Vector3.UP, yaw), _hand("LeftHand") + Vector3.UP * 0.05)

func _hand(b: String) -> Vector3:
	return sk.global_transform * sk.get_bone_global_pose(bones[b]).origin

# arme proportionnée au robot qui la tient
func _taille(k: String) -> float:
	return Weapons.TAILLE.get(k, 1.0) * clampf(height / 2.4, 0.8, 1.25)

# choisit l arme affichée (une par type, créée au premier usage)
var _tours := 0.0
func _update_held(dt: float) -> void:
	var it = cur_item()
	var k: String = it.t if it != null else ""
	var want_gun: Node3D = null
	if k != "":
		if not held.has(k):
			held[k] = Weapons.model(k, _taille(k))
			held[k].top_level = true
			for hm in (held[k] as Node).find_children("*", "MeshInstance3D", true, false): (hm as MeshInstance3D).layers = 2
			add_child(held[k])
		want_gun = held[k]
	if gun and gun != want_gun: gun.visible = false
	gun = want_gun
	if gun == null: return
	gun.visible = alive
	# chargeur absent pendant qu on le change ; roquette absente une fois tirée
	var mg := gun.get_node_or_null("Mag") as Node3D
	if mg:
		var u := _reload_u()
		mg.visible = not (u >= 0.3 and u < 0.7) and not (k == "rpg" and it.mag <= 0 and u < 0.7)
	# canons du minigun : ils s emballent au tir et ralentissent doucement
	var ro := gun.get_node_or_null("Rotor") as Node3D
	if ro:
		_tours = move_toward(_tours, 26.0 if fire_t > 0.25 else 0.0, dt * (90.0 if fire_t > 0.25 else 18.0))
		ro.rotation.z = wrapf(ro.rotation.z + _tours * dt, -PI, PI)

# L arme est placée d abord (au repos : au bout du bras droit, le long du corps ; en joue : pointée exactement sur la cible),
# puis les bras viennent la tenir : un seul suffit, même pour tirer (ce sont des robots) ; la main gauche ne sert qu à recharger.
var _prise_avant := Vector3.ZERO
func _tenir_arme() -> void:
	if not alive or bones.RightArm < 0 or bones.LeftArm < 0 or bones.RightForeArm < 0 or bones.LeftForeArm < 0: return
	var st := sk.global_transform
	var inv_st: Transform3D = st.affine_inverse()
	var sq := st.basis.orthonormalized().get_rotation_quaternion()
	var fw := Vector3(sin(yaw), 0, cos(yaw))
	var rt := Vector3(-cos(yaw), 0, sin(yaw))
	var la := _hand("RightArm").distance_to(_hand("RightForeArm")) + _hand("RightForeArm").distance_to(_hand("RightHand"))
	var arme := gun != null and gun.visible
	# à l arrêt, un bras qui ne tient rien pend le long du corps
	var deux := _reload_env()      # la main gauche aide
	_mains_au_repos(smoothstep(0.0, 0.2, geste))
	for c: String in ["Left", "Right"]:
		var vide := (1.0 if seated else droit_w) * (1.0 - tient_w * (1.0 if c == "Right" else deux))
		if vide > 0.01 and not (arme and c == "Right"):
			var sg := 1.0 if c == "Right" else -1.0
			var large: float = carrure.get("bras", 0.0)
			var m := _hand(c + "Arm") + (rt * sg * (0.26 + large) + Vector3.DOWN * (0.66 if seated else 0.91) + fw * (0.55 if seated else 0.12)) * la      # assis : main vers le genou
			_membre(bones[c + "Arm"], bones[c + "ForeArm"], bones[c + "Hand"], inv_st * m, sq.inverse() * (rt * sg * 0.6 - fw), vide)
	if vol_w > 0.01 and not seated:      # en l air, le bras libre s écarte et balance pour l équilibre
		var bal := sin(vol_t * 2.9 + 0.6)
		var haut := smoothstep(0.10, 0.30, pousse_t) * smoothstep(0.9, 0.45, pousse_t) if pousse_t < 8.0 else 0.0
		var mg := _hand("LeftArm") + (-rt * (0.66 + float(carrure.get("bras", 0.0)) + 0.10 * bal) + Vector3.DOWN * (0.18 + 0.36 * bal + 0.35 * haut) - fw * (0.05 + 0.30 * bal + 0.40 * haut)) * la
		_membre(bones.LeftArm, bones.LeftForeArm, bones.LeftHand, inv_st * mg, sq.inverse() * (-rt * 0.3 - fw + Vector3.DOWN * 0.4), smoothstep(0.0, 1.0, vol_w) * (1.0 - deux))
	if geste > 0.0:      # la main libre, tendue devant, projette le bouclier
		var ga := _hand("LeftArm")
		var cp := cos(pitch)
		var vers := (Vector3(sin(yaw) * cp, sin(pitch), cos(yaw) * cp) - rt * 0.12 + Vector3.DOWN * 0.08).normalized()
		_membre(bones.LeftArm, bones.LeftForeArm, bones.LeftHand, inv_st * (ga + vers * la * 0.95), sq.inverse() * (-rt * 0.7 + Vector3.DOWN), smoothstep(0.0, 0.25, geste) * smoothstep(0.55, 0.47, geste) * (1.0 - deux))
	if not arme: return
	var t: String = cur_item().t
	var ech := _taille(t)
	# place de la main droite, depuis l épaule, en longueurs de bras : [à droite, en haut, devant]
	var bas := Vector3(0.34 + float(carrure.get("bras", 0.0)), -0.86, 0.22)
	var joue := Vector3(0.04, -0.22, 0.76)
	if t == "minigun": joue = Vector3(0.12, -0.52, 0.66)
	elif t == "rpg":
		bas = Vector3(0.05, -0.16, 0.36)
		joue = Vector3(-0.10, -0.12, 0.48)
	elif t == "pistol": joue = Vector3(0.0, -0.10, 0.92)
	if seated: bas = joue
	var e := _reload_env()
	var pl: Vector3 = bas.lerp(joue, maxf(up_w, e * 0.7))
	# en joue, tout le bras monte et descend avec le regard : l arme reste dans son prolongement
	var pp := pitch * up_w
	var vf := fw * cos(pp) + Vector3.UP * sin(pp)
	var vh := Vector3.UP * cos(pp) - fw * sin(pp)
	var m := _hand("RightArm") + (rt * pl.x + vh * pl.y + vf * pl.z) * la - vf * kick * 0.05 * ech
	_membre(bones.RightArm, bones.RightForeArm, bones.RightHand, inv_st * m, sq.inverse() * (rt * 0.7 - vh - vf * 0.5), tient_w)
	var o := _hand("RightHand")
	# direction au repos : devant, un peu vers la gauche et vers le bas ; en joue : du bout du canon vers le point visé
	var repos := (fw - rt * 0.06 + Vector3.DOWN * 0.30).normalized()
	if t == "rpg": repos = (fw + Vector3.UP * 0.3).normalized()
	elif seated: repos = (fw - rt * 0.1).normalized()
	var cible := aim_point() if up_w > 0.01 else o + repos * 30.0
	var bout: Vector3 = (gun.get_node("Flash") as Node3D).position if gun.has_node("Flash") else Vector3(0, 0, 0.5)
	var dir := (cible - o).normalized()
	for k in 3: dir = (cible - Basis.looking_at(dir, _haut(dir), true) * Vector3(bout.x, bout.y, 0) - o).normalized()
	if up_w < 0.999: dir = repos.slerp(dir, up_w).normalized()
	var bg := Basis.looking_at(dir, _haut(dir), true)
	if e > 0.0:      # rechargement : canon vers le haut, arme basculée pour présenter le chargeur
		bg = bg * Basis(Vector3.RIGHT, -0.35 * e) * Basis(Vector3(0, 0, 1), -0.5 * e)
	gun.global_transform = Transform3D(bg, o)
	var gq := sq.inverse() * bg.get_rotation_quaternion()
	if _mains.has("RightHand"): _oriente(bones.RightHand, gq * _mains.RightHand, tient_w)
	# main gauche : le plus loin possible sous le canon, sans dépasser la longueur du bras
	var pr := Weapons.prise(t) * ech
	var ep := _hand("LeftArm")
	var lg := (ep.distance_to(_hand("LeftForeArm")) + _hand("LeftForeArm").distance_to(_hand("LeftHand"))) * 0.97
	for k in 8:
		_prise_avant = o + bg * Vector3(pr.x, pr.y, lerpf(pr.z, 0.06 * ech, k / 7.0))
		if _prise_avant.distance_to(ep) <= lg: break
	var g := _gauche if _gauche != Vector3.ZERO else _prise_avant
	# arme hors de portée de la main gauche : le bras reste le long du corps au lieu de se tendre dans le vide
	g = g.lerp(ep + (Vector3.DOWN * 0.92 + fw * 0.18 - rt * 0.18) * lg, smoothstep(1.04, 1.2, g.distance_to(ep) / lg))
	_membre(bones.LeftArm, bones.LeftForeArm, bones.LeftHand, inv_st * g, sq.inverse() * (-rt * 0.6 + Vector3.DOWN), tient_w * deux)
	if _mains.has("LeftHand"): _oriente(bones.LeftHand, gq * _mains.LeftHand, tient_w * deux)
	for d: Array in _doigts: sk.set_bone_pose_rotation(d[0], sk.get_bone_pose_rotation(d[0]).slerp(d[1], tient_w * (deux if d[2] else 1.0)))

static func _haut(d: Vector3) -> Vector3:
	return Vector3.UP if absf(d.y) < 0.95 else Vector3(-d.x, 0.2, -d.z).normalized()
