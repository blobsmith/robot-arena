class_name Fighter
extends CharacterBody3D
# Combattant (joueur, cible ou bot) : modèle animé, vie, inventaire, arme en main, tir et dégâts.
# Reprend la version JavaScript : animEnt, updateHeld, twistBody, shoot, applyHit, damageEnt.

signal hit_landed(target: Node3D, dmg: int, head: bool)   # ce combattant a touché quelqu'un
signal died(by: Fighter)

const GRAV := 22.0
const H_STAND := 1.85
const H_CROUCH := 1.3
const UPPER := ["Spine1", "Spine2", "Neck", "Head", "Shoulder", "Arm", "Hand"]   # bones du haut du corps

@export var perso_path := "res://assets/persos/robot/robot.fbx"
@export var height := 1.85        # taille voulue du perso (mesurée sur sa pose d attente)
var fname := "?"
var yaw := 0.0
var face_lock := false      # le corps regarde face_yaw (grimpe) au lieu de la visée
var face_yaw := 0.0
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
var anim_k := 1.0               # >1 : animations de marche/course plus lentes
var hips_h := 1.0                # hauteur des hanches dans le monde (règle la vitesse des animations)
var warm := true                 # près d une source de chaleur (nuit martienne)
var frost := 0.0                 # givre 0..1 (à 1 : le froid fait des dégâts)
var last_cause := ""            # cause des derniers dégâts sans attaquant (froid, météorite)
var headlight: SpotLight3D
var aura: OmniLight3D          # lumière autour du robot : verte (joueur), rouge (ennemis), bleue pour celui qui porte la boîte
var has_box := false
var _aura_t := randf() * TAU
const AURA_BOX := Color(0.25, 0.55, 1.0)
const AURA_PLAYER := Color(0.2, 1.0, 0.35)
const AURA_ENEMY := Color(1.0, 0.12, 0.08)
var err := 0.0                   # imprécision ajoutée (bots)
var h := H_STAND
var tw := 0.0
var dummy := false

# vie et inventaire (emplacement 0 = épée, 1..5 = objets)
var hp := 100
var sh := 0
var alive := true
var inv: Array = [null, null, null, null, null, null]
const MAX_GUNS := 2              # 2 armes au plus (emplacements 1 et 2), en plus de l épée
var start_gun := ["ar", 1]       # arme de départ (selon le type de robot)
var slot := 0
var ammo := {"leg": 0, "moy": 0, "lou": 0, "car": 0, "roq": 0}
var ammo_inf := false
var cd := 0.0
var reload_t := 0.0
var reload_slot := 0
var fire_t := 0.0
var swing_t := 0.0
var kick := 0.0
var bloom := 0.0
var aiming := false
var holster := false
var building := false   # mode construction : armes rangées

var model: Node3D
var ap: AnimationPlayer
var sk: Skeleton3D
var cur := ""
var shape: CollisionShape3D
var bones := {}
var held := {}          # modèles d'armes déjà créés
var gun: Node3D = null  # arme affichée
var sword: Node3D
var up_w := 0.0         # poids de la posture de tir (haut du corps)
var sw_w := 0.0
var up_t := 0.0
var tint := Color.WHITE

const SH_MAX := 100.0
var bubble: MeshInstance3D      # bulle de bouclier (visible quand elle arrête un tir)
var bubble_flash := 0.0
var bubble_hit_t := 1.0

func _ready() -> void:
	add_to_group("fighters")
	collision_layer = 2
	collision_mask = 1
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
	sword = Weapons.model("epee")
	for hm in sword.find_children("*", "MeshInstance3D", true, false): (hm as MeshInstance3D).layers = 2
	sword.top_level = true
	add_child(sword)

# charge le modèle du perso (perso_path) avec ses animations ; peut être rappelé pour changer de perso
func _load_model() -> void:
	if model:
		model.free()
		bones.clear()
		_rl_cal = false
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
	for b in ["Hips", "Spine", "Spine1", "Spine2", "RightHand", "LeftHand", "LeftArm", "RightForeArm", "Head", "LeftFoot", "RightFoot", "LeftToeBase", "RightToeBase"]:
		bones[b] = sk.find_bone("mixamorig_" + b)
	for m in model.find_children("*", "MeshInstance3D", true, false):
		(m as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		(m as MeshInstance3D).layers = 2   # les décalques au sol (cercles, cratères) ne se projettent pas sur les robots
	_tune_model()
	_play("idle", 1.0)
	ap.advance(0.0)
	_fit_height()

func _tune_model() -> void:
	pass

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

# arme de départ seule (début de partie, réapparition)
func give_start() -> void:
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
	return Weapons.SWORD if slot == 0 else Weapons.stat(inv[slot])

func reserve(a: String) -> float:
	return INF if ammo_inf else float(ammo.get(a, 0))

func switch_slot(s: int) -> void:
	slot = s
	reload_t = 0.0
	cd = maxf(cd, 0.2)

func next_slot(dir: int) -> void:
	for k in range(1, 7):
		var s := posmod(slot + dir * k, 6)
		if s == 0 or inv[s] != null:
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
		if fl: return fl.global_position
	var f := Vector3(sin(yaw), 0, cos(yaw))
	var r := Vector3(-cos(yaw), 0, sin(yaw))
	return global_position + r * 0.3 + f * 0.5 + Vector3(0, h - 0.5, 0)

# o, d : origine et direction de visée (caméra pour le joueur) ; t_min : ignore ce qui est entre la caméra et le perso
func shoot(o: Vector3, d: Vector3, t_min := 0.0, ads := false) -> bool:
	var w := wpn()
	var it = cur_item()
	if cd > 0 or reload_t > 0 or not w.has("dmg"): return false
	if w.get("melee", false):
		cd = 1.0 / w.rate
		swing_t = 0.32
		Sfx.at("sword", global_position + Vector3(0, 1.4, 0), -2.0)
		var hh := _ray(o + d * t_min, d, w.range)
		if hh: _apply_hit(hh, w.dmg, true)
		return true
	if it.mag <= 0:
		start_reload()
		return false
	it.mag -= 1
	cd = 1.0 / w.rate
	SpawnDome.on_shot(self)   # tirer depuis un dôme de départ le brise
	fire_t = 0.45
	var sp: float = w.sa if ads else w.sh
	if not is_on_floor(): sp *= 1.6
	if crouch: sp *= 0.75
	sp += err
	var mz := muzzle_pos()
	if gun and gun.has_node("Flash"): (gun.get_node("Flash") as Flash).fire()
	kick = 1.0 if w.has("pel") else 0.55
	var snd: String = {"minigun": "mg", "rpg": "pump"}.get(it.t, it.t)
	var tcol := Color(1, 0.85, 0.45) if self is Player else Color(1, 0.45, 0.3)
	# laser de drone : un gros rayon qui suit la visée pendant 0,9 s
	if w.get("beam", false):
		beam_t = BEAM_T
		beam_tick = 0.0
		beam_dmg = w.dmg
		Sfx.at("beam_fire", mz, 4.0, 1.08, 14.0)
		return true
	Sfx.at(snd, mz, 3.0 if it.t == "laser" else 0.0, 1.25 if it.t == "minigun" else (0.55 if it.t == "laser" else 1.0), 10.0)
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
		if hh and hh.collider is SpawnDome:
			var dmg0: float = w.dmg
			(hh.collider as SpawnDome).absorb(pt, dmg0)
			Fx.tracer(mz, pt, Color(1, 0.85, 0.45) if self is Player else Color(1, 0.45, 0.3))
			continue
		if hh and hh.collider is Fighter and (hh.collider as Fighter).sh > 0:
			pt = (hh.collider as Fighter).shield_block(mz, pt)
			blocked = true
		if hh:
			if blocked: Fx.spark(pt, (pt - mz).normalized() * -1.0, Color(0.4, 0.75, 1.0))
			else:
				Fx.impact(pt, hh.normal, hh.collider is Fighter)
				if k == 0: Sfx.at("hit_metal" if (hh.collider is Fighter or hh.collider.has_method("hurt")) else "hit_dirt", pt, -8.0, 1.0, 4.0)
			var dmg: float = w.dmg
			if w.has("pel"): dmg *= clampf(1.0 - (pt.distance_to(mz) - 6.0) / 30.0, 0.25, 1.0)
			_apply_hit(hh, dmg)
		Fx.tracer(mz, pt, tcol)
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
	if not alive or building or it == null or it.t != "laser":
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
			if c is SpawnDome: (c as SpawnDome).absorb(pt, beam_dmg)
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
	var q := PhysicsRayQueryParameters3D.create(o, o + d * dist, 1 | 2, [get_rid(), ride_rid] if ride_rid.is_valid() else [get_rid()])
	return get_world_3d().direct_space_state.intersect_ray(q)

func _apply_hit(hh: Dictionary, dmg: float, melee := false) -> void:
	var c = hh.collider
	if c.has_method("hurt"):   # drones, tourelles
		var nd := roundi(dmg)
		c.hurt(nd, self)
		hit_landed.emit(c, nd, false)
		return
	if c.has_method("take_damage"):
		c.take_damage(dmg, melee)
		return
	if c is Fighter:
		var head: bool = hh.position.y > c.global_position.y + c.h - 0.42
		var m: float = wpn().get("hs", 1.0) if head else 1.0
		var n := roundi(dmg * m)
		c.damage(n, self, head)
		hit_landed.emit(c, n, head)

func damage(dmg: int, att: Fighter, _head: bool) -> void:
	if not alive: return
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
		hp = 0
		alive = false
		Sfx.at("death", global_position + Vector3(0, 1.2, 0), 0.0, 1.0, 10.0)
		if not dummy:
			drop_weapons()
			_death_blast()
			if not (self is Player):   # un robot détruit lâche un kit de réparation
				RepairKit.spawn(get_parent(), global_position + Vector3(randf_range(-0.8, 0.8), 0.5, randf_range(-0.8, 0.8)))
		died.emit(att)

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
	if slot == 0: return "s_"
	var it = cur_item()
	if it != null and it.t == "pistol": return "p_"
	return ""

func animate(dt: float) -> void:
	_update_bubble(dt)
	_beam_update(dt)
	fire_t -= dt
	hurt_t -= dt
	swing_t -= dt
	kick = maxf(0.0, kick - dt * 9.0)
	bloom = maxf(0.0, bloom - dt * 2.2)
	cd -= dt
	if reload_t > 0:
		reload_t -= dt
		if reload_t <= 0: _finish_reload()
	var nat := AnimLib.natural
	var n := "idle"
	var ts := 1.0
	var t := 0.0
	var ar := absf(mdir)
	if not alive: n = "die"
	elif not is_on_floor() and air_t > 0.12: n = "jump"
	elif spd > 0.3:
		if crouch: n = "crouch_walk"
		elif spd > 5.0: n = "sprint"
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
	if spd > 0.3 and alive and is_on_floor():
		ts = spd / maxf(nat.get(n, 1.0) * hips_h * anim_k, 0.3)
		if (n.ends_with("run") or n.ends_with("walk") or n == "sprint" or n == "crouch_walk") and ar > 1.9: ts = -ts
		ts = signf(ts) * clampf(absf(ts), 0.25, 1.8)
	holster = n == "sprint"
	tw = lerp_angle(tw, t, minf(1.0, dt * 10))
	model.transform = Transform3D(Basis(Vector3.UP, face_yaw if face_lock else yaw + tw) * Basis.from_scale(_mscale), Vector3(0, _my, 0))
	_play(n, ts)
	ap.advance(dt)
	if seated and alive:
		_sit_legs()
		# le corps penche avec le buggy : rotation autour du bassin (qui reste sur le coussin)
		var piv := to_local(sk.global_transform * sk.get_bone_global_pose(bones.Hips).origin)
		model.transform = Transform3D(seat_tilt, piv) * Transform3D(Basis(), -piv) * model.transform
	# lumière du robot : elle palpite, et passe au bleu avec la boîte
	_aura_t += dt
	aura.visible = alive
	aura.light_energy = 3.0 + 0.8 * sin(_aura_t * 4.0)
	aura.light_color = aura.light_color.lerp(AURA_BOX if has_box else (AURA_PLAYER if self is Player else AURA_ENEMY), minf(1.0, dt * 5.0))
	# phares la nuit
	var cd_ := get_tree().get_first_node_in_group("cold")
	var nt: float = cd_.get("night") if cd_ else 0.0
	headlight.visible = nt > 0.35 and alive
	if headlight.visible:
		headlight.light_energy = (nt - 0.35) * 5.0
		headlight.global_position = global_position + Vector3(0, h - 0.5, 0) + Vector3(sin(yaw), 0, cos(yaw)) * 0.6
		headlight.look_at(headlight.global_position + Vector3(sin(yaw) * cos(pitch), sin(pitch) - 0.15, cos(yaw) * cos(pitch)), Vector3.UP)
	_upper_body(dt)
	_grip_lh = _hand("LeftHand") if alive else Vector3.ZERO
	_reload_anim()
	_update_held()

# posture de tir / coup d'épée sur le haut du corps, puis torsion et inclinaison vers la visée
func _upper_body(dt: float) -> void:
	if not alive: return
	if not _rl_cal: _calib_reload()
	var w := wpn()
	var gunh: bool = w.has("dmg") and not w.get("melee", false)
	var want := 1.0 if (gunh and alive and not holster and not building and (fire_t > 0 or aiming) and not cur.ends_with("fire")) else 0.0
	up_w = lerpf(up_w, want, minf(1.0, dt * 12))
	var pre := _posture()
	up_t += dt
	if up_w > 0.01:
		var fa := "p_fire" if pre == "p_" else "fire"
		if ap.has_animation(fa): _overlay(fa, fmod(up_t, ap.get_animation(fa).length), up_w)
	var swing := slot == 0 and swing_t > -0.18
	sw_w = lerpf(sw_w, 1.0 if swing else 0.0, minf(1.0, dt * 20))
	if sw_w > 0.01 and ap.has_animation("s_attack"):
		var a := ap.get_animation("s_attack")
		_overlay("s_attack", clampf(1.0 - swing_t / 0.5, 0.0, 1.0) * a.length * 0.6 + a.length * 0.2, sw_w)
	# torsion : le haut du corps regarde dans la direction de visée même si les jambes vont ailleurs
	var spines := [bones.Spine, bones.Spine1, bones.Spine2]
	var aim_turn := -tw if not holster else 0.0
	var right := Basis(Vector3.UP, aim_turn) * Vector3(-1, 0, 0)
	var bend := pitch * (0.8 if gunh and not holster else 0.3)
	for b in spines:
		if b < 0: continue
		_rotate_bone(b, Quaternion(Vector3.UP, aim_turn / 3.0))
		_rotate_bone(b, Quaternion(right, bend / 3.0))

func _overlay(anim: String, time: float, wgt: float) -> void:
	if not ap.has_animation(anim): return
	var a := ap.get_animation(anim)
	for i in a.get_track_count():
		if a.track_get_type(i) != Animation.TYPE_ROTATION_3D: continue
		var bn := String(a.track_get_path(i)).get_slice(":", 1)
		var ok := false
		for u in UPPER:
			if bn.contains(u): ok = true; break
		if not ok: continue
		var b := sk.find_bone(bn)
		if b < 0: continue
		var q := a.rotation_track_interpolate(i, time)
		sk.set_bone_pose_rotation(b, sk.get_bone_pose_rotation(b).slerp(q, wgt))

# comme _overlay mais seulement les bras (le buste garde la torsion de visée)
func _overlay_arms(anim: String, time: float, wgt: float) -> void:
	if wgt <= 0.001: return
	var a := ap.get_animation(anim)
	for i in a.get_track_count():
		if a.track_get_type(i) != Animation.TYPE_ROTATION_3D: continue
		var bn := String(a.track_get_path(i)).get_slice(":", 1)
		if not (bn.contains("Arm") or bn.contains("Hand") or bn.contains("Shoulder")): continue
		var b := sk.find_bone(bn)
		if b < 0: continue
		sk.set_bone_pose_rotation(b, sk.get_bone_pose_rotation(b).slerp(a.rotation_track_interpolate(i, time), wgt))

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
var _grip_lh := Vector3.ZERO
var _mag_out := false
var _mag_in := false
var _mag_hand: MeshInstance3D
var _rl_cal := false       # clip : décalage main droite -> arme mesuré au début du rechargement
var _rl_rel := Basis()

func _reload_u() -> float:
	return 1.0 - reload_t / maxf(reload_dur, 0.01) if reload_t > 0.0 and reload_slot == slot else -1.0

# 0 -> 1 -> 0 pendant le rechargement
func _reload_env() -> float:
	var u := _reload_u()
	if u < 0.0: return 0.0
	return smoothstep(0.0, 0.15, u) * (1.0 - smoothstep(0.85, 1.0, u))

# point du chargeur sur l arme (sous la carcasse ; dans la poignée pour le pistolet)
func _mag_point() -> Vector3:
	if gun == null: return global_position + Vector3.UP * h * 0.6
	var it = cur_item()
	var z := 0.0
	if it != null and it.t != "pistol":
		var inf: Dictionary = Weapons.info().get(it.t, {})
		z = float(inf.get("tip", [0, 0, 0.5])[2]) * 0.3
	return gun.global_transform * Vector3(0, -0.12, z)

func _mag_mesh(sz: Vector3) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var b := BoxMesh.new()
	b.size = sz
	mi.mesh = b
	var m := StandardMaterial3D.new()
	m.albedo_color = Color("2a2c30")
	m.metallic = 0.6
	m.roughness = 0.4
	mi.material_override = m
	return mi

# chargeur vide qui tombe au sol puis disparaît
func _drop_mag(p: Vector3) -> void:
	var rb := RigidBody3D.new()
	rb.collision_layer = 0
	rb.collision_mask = 1
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(0.04, 0.14, 0.07)
	cs.shape = bs
	rb.add_child(cs)
	rb.add_child(_mag_mesh(bs.size))
	get_parent().add_child(rb)
	rb.global_position = p
	rb.linear_velocity = Vector3(randf_range(-0.5, 0.5), -1.0, randf_range(-0.5, 0.5)) + velocity * 0.5
	rb.angular_velocity = Vector3(randf_range(-6, 6), randf_range(-6, 6), randf_range(-6, 6))
	get_tree().create_timer(4.0, false).timeout.connect(rb.queue_free)

# bras gauche : va au chargeur, le retire, en prend un neuf à la ceinture, l enclenche, revient sur l arme
func _reload_anim() -> void:
	var u := _reload_u()
	if _mag_hand: _mag_hand.visible = false
	if u < 0.0 or not alive or building or bones.get("LeftArm", -1) < 0: return
	var mp := _mag_point()
	var rt := Vector3(-cos(yaw), 0, sin(yaw))
	var fw := Vector3(sin(yaw), 0, cos(yaw))
	var pouch := global_position + Vector3.UP * h * 0.48 - rt * (radius * bulk * 0.8) + fw * 0.12
	var grip := _grip_lh
	var target := grip
	if u < 0.3: target = grip.lerp(mp, smoothstep(0.15, 0.3, u))
	elif u < 0.48: target = mp.lerp(pouch, smoothstep(0.3, 0.48, u))
	elif u < 0.7: target = pouch.lerp(mp, smoothstep(0.5, 0.7, u))
	else: target = mp.lerp(grip, smoothstep(0.72, 0.88, u))
	# chargeur vide qui tombe, chargeur neuf dans la main, clic quand il s enclenche
	if u >= 0.3 and not _mag_out:
		_mag_out = true
		_drop_mag(mp)
	if u >= 0.7 and not _mag_in:
		_mag_in = true
		kick = maxf(kick, 0.5)
		Sfx.at("hit_metal", mp, -10.0, 0.7, 3.0)
	# clip Mixamo « reload » présent dans assets/anims : il pilote les bras (épaules, bras, mains, doigts)
	var rc := _reload_clip()
	if rc != "":
		var ra := ap.get_animation(rc)
		_overlay_arms(rc, u * ra.length, _reload_env())
		_show_new_mag(u)
		return
	var wgt := smoothstep(0.12, 0.25, u) * (1.0 - smoothstep(0.75, 0.9, u))
	if wgt <= 0.001: return
	# rotation de l épaule pour amener la main vers la cible
	var sh_b: int = bones.LeftArm
	var sp := sk.global_transform * sk.get_bone_global_pose(sh_b).origin
	var hp := _hand("LeftHand")
	var a := (hp - sp)
	var b2 := (target - sp)
	if a.length() < 0.01 or b2.length() < 0.01: return
	var q_world := Quaternion(a.normalized(), b2.normalized())
	var sk_basis := sk.global_transform.basis.get_rotation_quaternion()
	var q_sk := sk_basis.inverse() * q_world * sk_basis
	_rotate_bone(sh_b, Quaternion.IDENTITY.slerp(q_sk, wgt))
	_show_new_mag(u)

# une fois par perso : on pose le clip de tir (arme en joue droit devant), on lit l orientation de la main droite,
# on en déduit le décalage main -> arme, puis on remet la pose comme avant
func _calib_reload() -> void:
	_rl_cal = true
	if _reload_clip() == "" or not ap.has_animation("fire") or bones.get("RightHand", -1) < 0: return
	var saved := {}
	for b in sk.get_bone_count(): saved[b] = sk.get_bone_pose_rotation(b)
	_overlay("fire", 0.0, 1.0)
	var hb := (sk.global_transform.basis.orthonormalized() * sk.get_bone_global_pose(bones.RightHand).basis.orthonormalized())
	var fw := sk.global_transform.basis.orthonormalized() * Vector3(0, 0, 1)
	fw.y = 0
	_rl_rel = hb.inverse() * Basis.looking_at(fw.normalized(), Vector3.UP, true)
	for b in saved: sk.set_bone_pose_rotation(b, saved[b])

func _reload_clip() -> String:
	var rc := "p_reload" if _posture() == "p_" and ap.has_animation("p_reload") else "reload"
	return rc if ap.has_animation(rc) else ""

# chargeur neuf dans la main gauche entre la ceinture et l arme
func _show_new_mag(u: float) -> void:
	if u >= 0.48 and u < 0.7:
		if _mag_hand == null:
			_mag_hand = _mag_mesh(Vector3(0.04, 0.14, 0.07))
			_mag_hand.top_level = true
			add_child(_mag_hand)
		_mag_hand.visible = true
		_mag_hand.global_transform = Transform3D(Basis(Vector3.UP, yaw), _hand("LeftHand") + Vector3.UP * 0.05)

func _hand(b: String) -> Vector3:
	return sk.global_transform * sk.get_bone_global_pose(bones[b]).origin

# arme dans la main droite, orientée vers la main gauche et la visée (comme updateHeld en JS)
func _update_held() -> void:
	var it = cur_item()
	var k: String = it.t if it != null else ""
	var want_gun: Node3D = null
	if k != "":
		if not held.has(k):
			held[k] = Weapons.model(k)
			held[k].top_level = true
			for hm in (held[k] as Node).find_children("*", "MeshInstance3D", true, false): (hm as MeshInstance3D).layers = 2
			add_child(held[k])
		want_gun = held[k]
	if gun and gun != want_gun: gun.visible = false
	gun = want_gun
	var show := alive and not building
	var melee := slot == 0
	sword.visible = show and melee
	if gun: gun.visible = show and not melee and not holster
	var rh := _hand("RightHand")
	var lh := _grip_lh if _grip_lh != Vector3.ZERO else _hand("LeftHand")
	var cp := cos(pitch)
	var f := Vector3(sin(yaw) * cp, sin(pitch), cos(yaw) * cp)
	if melee:
		var t := 1.0 - swing_t / 0.32 if swing_t > 0 else -1.0
		var kk := 0.0 if t < 0 else sin(t * PI / 2)
		var a := yaw + (-0.25 if t < 0 else 1.1 - 2.3 * kk)
		var el := 1.1 if t < 0 else 0.9 - 1.2 * kk
		var dir := Vector3(sin(a) * cos(el), sin(el), cos(a) * cos(el))
		sword.global_transform = Transform3D(Basis.looking_at(dir, Vector3.UP, true), rh)
	elif gun and gun.visible:
		var aim_dir := ((lh - rh).normalized() * 0.45 + f).normalized()
		var dir := aim_dir
		# hors visée / tir : l arme suit l avant-bras (coude -> main), poignet un peu cassé vers l avant
		if bones.get("RightForeArm", -1) >= 0 and up_w < 0.99:
			var fa := (rh - _hand("RightForeArm")).normalized()
			var fw := Vector3(sin(yaw), 0, cos(yaw))
			var rest := (fa + fw * 0.7).normalized()
			dir = rest.slerp(aim_dir, up_w).normalized()
		var upv := (Vector3.UP + Vector3(sin(yaw), 0, cos(yaw)) * 0.6).normalized() if absf(dir.y) > 0.8 else Vector3.UP
		var tr := Transform3D(Basis.looking_at(dir, upv, true), rh)
		if kick > 0:
			tr = tr.translated_local(Vector3(0, 0, -kick * 0.08)).rotated_local(Vector3.RIGHT, -kick * 0.14)
		# rechargement : l arme s incline (canon vers le bas) et pivote pour présenter le chargeur
		var e := _reload_env()
		var rh_b := sk.get_bone_global_pose(bones.RightHand).basis.orthonormalized()
		rh_b = sk.global_transform.basis.orthonormalized() * rh_b
		if e > 0.0 and _reload_clip() != "":
			# avec le clip : l arme suit la rotation de la main droite (décalage main -> arme mesuré sur la pose de tir)
			if _rl_cal:
				var hb := (rh_b * _rl_rel).orthonormalized()
				tr.basis = Basis(tr.basis.get_rotation_quaternion().slerp(hb.get_rotation_quaternion(), e))
		elif e > 0.0:
			tr = tr.translated_local(Vector3(0, -0.04 * e, -0.06 * e)).rotated_local(Vector3.RIGHT, 0.5 * e).rotated_local(Vector3(0, 0, 1), -0.7 * e)
		gun.global_transform = tr
