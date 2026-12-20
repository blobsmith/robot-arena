class_name Turret
extends StaticBody3D
# Tourelle de défense (modèle « turret_003 », sans textures : matières maison).
# Fixe : elle ne fait que pivoter (plateforme) et lever / baisser la tête, puis tirer avec ses 2 canons.
# Lente à tourner : on peut la contourner. Détruite, elle est réparée au bout d une minute.

signal destroyed(by: Fighter)

const MAX_HP := 260
const RANGE := 42.0
const YAW_SPEED := 1.3        # rad/s
const PITCH_SPEED := 1.0
const DMG := 6
const SPREAD := 0.03
const RATE := 0.16
const BURST := 10
const MUZZLE := [Vector3(1.62, 0.223, -0.215), Vector3(1.62, 0.223, 0.215)]   # bouts des canons (repère de la tête)

var fname := "Tourelle"
var hp := MAX_HP
var alive := true
var h := 1.9
var target: Fighter = null
var think_t := 0.0
var cd := 0.0
var shots := 0
var gun := 0
var t := 0.0
var hurt_t := 0.0
var sweep := 1.0
var dead_t := 0.0

var platform: Node3D
var head: Node3D
var lamp_mat: StandardMaterial3D
var lamp_light: OmniLight3D
var flashes: Array[OmniLight3D] = []
var flash_t := [0.0, 0.0]
var shell_mats: Array[StandardMaterial3D] = []
var fire: Node3D = null      # la tête brûle après la destruction

func _mat(c: Color, rough: float, metal: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = rough
	m.metallic = metal
	return m

func _ready() -> void:
	add_to_group("turrets")
	collision_layer = 1 | 2     # bloque les persos et reçoit les tirs
	collision_mask = 0
	var model := (load("res://assets/persos/turret/turret.glb") as PackedScene).instantiate() as Node3D
	add_child(model)
	var base := model.find_child("Stabilizing Base*", true, false) as Node3D
	platform = model.find_child("Rotational Platform*", true, false) as Node3D
	head = model.find_child("Turret Head*", true, false) as Node3D
	# la tête suit la plateforme : on la rattache à elle
	var hx := head.global_transform
	head.get_parent().remove_child(head)
	platform.add_child(head)
	head.global_transform = hx
	var cols := {base: _mat(Color("3b3732"), 0.65, 0.55), platform: _mat(Color("7f7b74"), 0.4, 0.75), head: _mat(Color("d9d2c3"), 0.45, 0.15)}
	for n: Node3D in cols:
		var mi := (n if n is MeshInstance3D else n.find_children("*", "MeshInstance3D", true, false)[0]) as MeshInstance3D
		var mt: StandardMaterial3D = cols[n]
		mi.material_override = mt
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		mi.layers = 2
		shell_mats.append(mt)
	# capteur sur le dessus de la tête : vert au repos, rouge quand elle vise
	var lamp := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.07
	sm.height = 0.14
	lamp.mesh = sm
	lamp_mat = StandardMaterial3D.new()
	lamp_mat.emission_enabled = true
	lamp_mat.emission_energy_multiplier = 4.0
	lamp.material_override = lamp_mat
	lamp.position = Vector3(0.55, 0.86, 0)
	head.add_child(lamp)
	lamp_light = OmniLight3D.new()
	lamp_light.omni_range = 2.5
	lamp_light.light_energy = 0.3
	lamp_light.position = lamp.position + Vector3(0, 0.2, 0)
	head.add_child(lamp_light)
	for i in 2:
		var fl := OmniLight3D.new()
		fl.light_color = Color("ffb35a")
		fl.omni_range = 5.0
		fl.light_energy = 0.0
		fl.position = MUZZLE[i] + Vector3(0.2, 0, 0)
		head.add_child(fl)
		flashes.append(fl)
	# collisions : socle plat + fût central
	var c1 := CollisionShape3D.new()
	var b1 := BoxShape3D.new()
	b1.size = Vector3(2.6, 0.32, 2.6)
	c1.shape = b1
	c1.position.y = 0.16
	add_child(c1)
	var c2 := CollisionShape3D.new()
	var b2 := CylinderShape3D.new()
	b2.radius = 0.95
	b2.height = 1.6
	c2.shape = b2
	c2.position.y = 1.1
	add_child(c2)
	platform.rotation.y = randf() * TAU

func _los(a: Vector3, b: Vector3) -> bool:
	var q := PhysicsRayQueryParameters3D.create(a, b, 1, [get_rid()])
	return get_world_3d().direct_space_state.intersect_ray(q).is_empty()

func _eye() -> Vector3:
	return global_position + Vector3(0, 1.3, 0)

func _think() -> void:
	var best: Fighter = null
	var bd := RANGE
	for f in get_tree().get_nodes_in_group("fighters"):
		var fi := f as Fighter
		if not fi.alive or fi.dummy: continue
		var d := fi.global_position.distance_to(global_position)
		if d > bd: continue
		if fi is Player and d > RANGE * Settings.diff(Settings.SPOT) * 1.3: continue   # difficulté : repère le joueur de moins loin
		if not _los(_eye() + Vector3(0, 0.6, 0), fi.global_position + Vector3(0, fi.h * 0.6, 0)): continue
		bd = d
		best = fi
	if best != target:
		cd = 0.5 * (2.0 if best is Player and Settings.difficulty == 0 else 1.0)      # temps de réaction
		shots = 0
	target = best

func hurt(dmg: int, by: Fighter) -> void:
	if not alive: return
	hp -= dmg
	hurt_t = 0.12
	if by and not target and by.global_position.distance_to(global_position) < RANGE * 1.3:
		target = by
	if hp <= 0: _die(by)

func take_damage(dmg: float, _melee := false) -> void:
	hurt(roundi(dmg), null)

func _die(by: Fighter) -> void:
	hp = 0
	alive = false
	dead_t = 0.0
	target = null
	collision_layer = 1      # l épave bloque encore le passage mais n est plus une cible
	var hp0 := head.to_global(Vector3(0.3, 0.4, 0))
	Fx.explosion(hp0, 1.1)
	Fx.debris(hp0, Color(0.85, 0.82, 0.76))
	fire = Fx.flames(1.0)
	head.add_child(fire)
	fire.position = Vector3(0.4, 0.9, 0)
	# le feu baisse au bout de 25 s (il reste une fumée d étincelles)
	get_tree().create_timer(25.0, false).timeout.connect(func() -> void:
		if not alive and fire:
			Fx.extinguish(fire, 3.0)
			fire = null)
	lamp_light.light_energy = 0.0
	lamp_mat.emission = Color.BLACK
	lamp_mat.albedo_color = Color(0.1, 0.1, 0.1)
	for m in shell_mats: m.albedo_color = m.albedo_color.darkened(0.6)
	# une tourelle détruite lâche son canon rotatif : un minigun
	var fw := -global_basis.z
	Pickup.spawn(get_parent(), Weapons.new_weapon("minigun", 2), global_position + Vector3(fw.x, 0, fw.z).normalized() * 2.0 + Vector3.UP)
	destroyed.emit(by)
	await get_tree().create_timer(60.0, false).timeout
	_repair()

func _repair() -> void:
	if fire: Fx.extinguish(fire, 1.0)
	fire = null
	hp = MAX_HP
	alive = true
	collision_layer = 1 | 2
	head.rotation.z = 0.0
	shell_mats[0].albedo_color = Color("3b3732")
	shell_mats[1].albedo_color = Color("7f7b74")
	shell_mats[2].albedo_color = Color("d9d2c3")

func _fire() -> void:
	var mz := head.to_global(MUZZLE[gun])
	var tp := target.global_position + Vector3(0, target.h * 0.55, 0) + target.velocity * 0.06
	var d := (tp - mz).normalized()
	d = (d + Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)) * SPREAD).normalized()
	var q := PhysicsRayQueryParameters3D.create(mz, mz + d * (RANGE + 10.0), 1 | 2, [get_rid()])
	var hh := get_world_3d().direct_space_state.intersect_ray(q)
	var pt: Vector3 = hh.position if hh else mz + d * (RANGE + 10.0)
	var shielded: bool = hh and hh.collider is Fighter and (hh.collider as Fighter).sh > 0
	if shielded: pt = (hh.collider as Fighter).shield_block(mz, pt)
	Fx.tracer(mz, pt, Color(1.0, 0.55, 0.2), 1.5)
	if hh and hh.collider is SpawnDome:
		(hh.collider as SpawnDome).absorb(pt, DMG)
	elif hh:
		var c = hh.collider
		if shielded: Fx.spark(pt, -d, Color(0.4, 0.75, 1.0))
		else: Fx.impact(pt, hh.normal, c is Fighter, 1.5, Fx.trajet(mz.distance_to(pt)))
		if c is Fighter:
			(c as Fighter).last_cause = "tourelle"
			(c as Fighter).damage(DMG, null, false)
		elif c.has_method("take_damage"):
			c.take_damage(DMG * 2.0, false)
	flash_t[gun] = 0.06
	Sfx.at("turret", mz, 0.0, 1.0, 10.0)
	gun = 1 - gun

func _physics_process(dt: float) -> void:
	t += dt
	hurt_t -= dt
	for i in 2:
		flash_t[i] -= dt
		flashes[i].light_energy = 3.0 if flash_t[i] > 0 else 0.0
	if not alive:
		# tête affaissée, fumée d étincelles de temps en temps
		head.rotation.z = move_toward(head.rotation.z, -0.35, dt * 0.8)
		dead_t += dt
		if not fire and fmod(dead_t, 1.3) < dt: Fx.impact(head.global_position + Vector3(0, 0.6, 0), Vector3.UP, true)
		return
	think_t -= dt
	if think_t <= 0:
		think_t = 0.3
		_think()
	var want_yaw := platform.rotation.y
	var want_pitch := 0.0
	if target and target.alive:
		var to := target.global_position + Vector3(0, target.h * 0.55, 0) - head.global_position
		want_yaw = atan2(-to.z, to.x) - rotation.y
		want_pitch = clampf(atan2(to.y, Vector2(to.x, to.z).length()), -0.25, 0.6)
	else:
		# guet : balaye lentement
		want_yaw = platform.rotation.y + sweep * 0.6
		if randf() < dt * 0.15: sweep = -sweep
		want_pitch = sin(t * 0.4) * 0.08
	var dy := wrapf(want_yaw - platform.rotation.y, -PI, PI)
	var ys := YAW_SPEED if target else 0.35
	platform.rotation.y += clampf(dy, -ys * dt, ys * dt)
	head.rotation.z = move_toward(head.rotation.z, want_pitch, PITCH_SPEED * dt)
	if target and target.alive:
		cd -= dt
		if cd <= 0 and absf(dy) < 0.07 and absf(head.rotation.z - want_pitch) < 0.08:
			_fire()
			shots += 1
			cd = RATE * (Settings.diff(Settings.TURRET_RATE) if target is Player else 1.0)
			if shots >= BURST:
				shots = 0
				cd = randf_range(1.2, 1.8)

func _process(_dt: float) -> void:
	if not alive: return
	var c := Color("ff3b2f") if target else Color("4dff7a")
	if hurt_t > 0: c = Color.WHITE
	lamp_mat.albedo_color = c
	lamp_mat.emission = c
	lamp_light.light_color = c
