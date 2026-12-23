class_name Drone
extends CharacterBody3D
# Drone de combat volant (modèle « Drone », Game Piggs, gratuit).
# Patrouille autour de sa station, attaque au laser avec ses 2 canons (tirs alternés gauche/droite),
# et rentre se recharger quand sa batterie est faible : posé sur sa station, il est vulnérable.

signal destroyed(by: Fighter)

const MAX_HP := 140
const SPEED := 8.0
const V_CHASSE := 34.0        # à la poursuite d un rover
const ALT := 6.0              # altitude de patrouille au-dessus du sol
const SIGHT := 46.0
const LEASH := 75.0           # ne s éloigne pas plus de sa station
const ORBIT := 15.0           # rayon autour de la cible
const DRAIN := 1.0 / 80.0     # batterie par seconde de vol
const DRAIN_SHOT := 0.004
const LOW := 0.18
const CHARGE_TIME := 9.0
const DMG := 6
# gros rayon : charge (les canons rougissent), puis rayon épais qui reste dans la direction visée
const CHARGE := 0.7
const BEAM_T := 1.0
const BEAM_TICK := 0.1
const BEAM_DMG := 3           # par tick et par rayon (≈ 60 dégâts si on reste dans les deux rayons tout du long)
const BEAM_CD := [3.5, 5.0]
const SPREAD := 0.035
const MUZZLE := [Vector3(1.1, -0.27, -0.55), Vector3(-1.1, -0.27, -0.55)]

enum { PATROL, ATTACK, RETURN, DOCK, DEAD }

var mars: Mars
var station: DroneStation
var fname := "Drone"
var state := PATROL
var hp := MAX_HP
var alive := true
var h := 0.6                  # pour le HUD (chiffres de dégâts)
var battery := 1.0
var target: Fighter = null
var wp := Vector3.ZERO
var yaw := 0.0
var orbit_a := 0.0
var strafe := 1.0
var think_t := 0.0
var chasse := 0.0             # poursuit un rover, même loin de sa station (voir Chasse)
var cd := 0.0
var charge_t := 0.0
var beam_t := 0.0
var beam_tick := 0.0
var beam_dir := Vector3.ZERO
var beam_pt := Vector3.ZERO      # point visé (les deux rayons y convergent)
var beams: Array[Node3D] = []
var beam_mats: Array[StandardMaterial3D] = []
var beam_light: OmniLight3D
var burst := 0
var gun := 0
var t := 0.0
var hurt_t := 0.0
var fall_v := 0.0
var dead_t := 0.0
var last_by: Fighter = null
var trail: Node3D = null      # feu et fumée pendant la chute
var wreck_fire: Node3D = null
var landed := false
var fall_h := Vector3.ZERO     # dérive horizontale pendant la chute
var spin := Vector3.ZERO     # y : virage, z : tonneau
var skid := false

var pivot: Node3D
var model: Node3D
var fires: Array[MeshInstance3D] = []
var glows: Array[MeshInstance3D] = []     # lueur des canons [droite, gauche]
var glow_t := [0.0, 0.0]
var eye_light: OmniLight3D
var shells: Array[MeshInstance3D] = []
const SHELL := preload("res://shaders/drone.gdshader")
var bar: Node3D
var bar_fill: MeshInstance3D
var bar_mat: StandardMaterial3D

var hum: AudioStreamPlayer3D

func _ready() -> void:
	add_to_group("drones")
	hum = Sfx.attach("drone", self, -10.0, 5.0)
	collision_layer = 2       # touché par les tirs comme les robots
	collision_mask = 1
	motion_mode = CharacterBody3D.MOTION_MODE_FLOATING
	var cs := CollisionShape3D.new()
	var b := BoxShape3D.new()
	b.size = Vector3(1.6, 1.0, 1.4)
	cs.shape = b
	add_child(cs)
	pivot = Node3D.new()
	add_child(pivot)
	model = (load("res://assets/persos/drone/drone.glb") as PackedScene).instantiate()
	pivot.add_child(model)
	for m in model.find_children("*", "MeshInstance3D", true, false):
		var mi := m as MeshInstance3D
		mi.layers = 2
		var n := String(mi.name)
		if n.begins_with("Laser_VFX__"): mi.visible = false          # longs rayons de l animation d origine
		elif n.begins_with("Laser_VFX_"): glows.append(mi); mi.visible = false
		elif n.begins_with("_FIRE"):
			fires.append(mi)
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		else:
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
			_shell(mi)
	glows.sort_custom(func(a: MeshInstance3D, c: MeshInstance3D) -> bool: return String(a.name).ends_with("R_"))
	eye_light = OmniLight3D.new()
	eye_light.light_color = Color("ff4a1c")
	eye_light.light_energy = 1.0
	eye_light.omni_range = 5.0
	eye_light.position = Vector3(0, -0.1, -2.2)
	pivot.add_child(eye_light)
	var under := OmniLight3D.new()
	under.light_color = Color("4fb8ff")
	under.light_energy = 1.5
	under.omni_range = 5.0
	under.position = Vector3(0, -0.8, 0.1)
	pivot.add_child(under)
	_make_bar()
	if station:
		global_position = station.dock_pos()
		yaw = station.global_rotation.y
		state = DOCK
		battery = 0.7
		station.busy = true
		station.open_u = 1.0
		station.set_open(1.0)

# matière de la coque : remplace la matière importée par le shader du drone
func _shell(mi: MeshInstance3D) -> void:
	for i in mi.mesh.get_surface_count():
		var src := mi.mesh.surface_get_material(i) as StandardMaterial3D
		if not src or not src.albedo_texture: continue
		var sm := ShaderMaterial.new()
		sm.shader = SHELL
		sm.set_shader_parameter("alb", src.albedo_texture)
		if src.roughness_texture:
			sm.set_shader_parameter("rough_t", src.roughness_texture)
			sm.set_shader_parameter("rough_ch", mini(int(src.roughness_texture_channel), 2))
		if src.normal_texture: sm.set_shader_parameter("nrm", src.normal_texture)
		if src.emission_texture: sm.set_shader_parameter("mask", src.emission_texture)
		mi.set_surface_override_material(i, sm)
	shells.append(mi)

# petite barre de batterie au-dessus du drone (visible de près)
func _make_bar() -> void:
	bar = Node3D.new()
	bar.top_level = true
	bar.visible = false      # tant qu elle n est pas placée au-dessus du drone
	add_child(bar)
	var bg := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(1.2, 0.12)
	bg.mesh = q
	var bm := StandardMaterial3D.new()
	bm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	bm.albedo_color = Color(0, 0, 0, 0.55)
	bm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	bm.no_depth_test = true
	bg.material_override = bm
	bar.add_child(bg)
	bar_fill = MeshInstance3D.new()
	var q2 := QuadMesh.new()
	q2.size = Vector2(1.16, 0.08)
	bar_fill.mesh = q2
	bar_mat = StandardMaterial3D.new()
	bar_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	bar_mat.no_depth_test = true
	bar_mat.render_priority = 1
	bar_fill.material_override = bar_mat
	bar_fill.position.z = 0.001
	bar.add_child(bar_fill)

func _gy(p: Vector3) -> float:
	return mars.ground_y(p.x, p.z) if mars else 0.0

func _los(a: Vector3, b: Vector3, ex: Array[RID]) -> bool:
	var q := PhysicsRayQueryParameters3D.create(a, b, 1, ex)
	return get_world_3d().direct_space_state.intersect_ray(q).is_empty()

func _home() -> Vector3:
	return station.global_position if station else Vector3.ZERO

func _pick_wp() -> void:
	var a := randf() * TAU
	var d := randf_range(10.0, 38.0)
	var p := _home() + Vector3(cos(a) * d, 0, sin(a) * d)
	p.y = _gy(p) + ALT + randf_range(-1.0, 2.0)
	wp = p

func _think() -> void:
	if state == DOCK or state == RETURN or state == DEAD: return
	if chasse > 0.0 and target and target.alive:
		state = ATTACK
		return
	var best: Fighter = null
	var bd := SIGHT
	for f in get_tree().get_nodes_in_group("fighters"):
		var fi := f as Fighter
		if not fi.alive or fi.dummy: continue
		var d := fi.global_position.distance_to(global_position)
		if d > bd or fi.global_position.distance_to(_home()) > LEASH: continue
		# difficulté : le joueur est repéré de moins loin, et peu de drones l attaquent à la fois
		if fi is Player and target != fi:
			if d > SIGHT * Settings.diff(Settings.SPOT): continue
			if Settings.on_player("drones", self) >= int(Settings.diff(Settings.MAX_DRONES_ON_PLAYER)): continue
		if not _los(global_position, fi.global_position + Vector3(0, fi.h * 0.6, 0), [get_rid()]): continue
		bd = d
		best = fi
	if best and best != target:
		orbit_a = atan2(global_position.z - best.global_position.z, global_position.x - best.global_position.x)
		strafe = 1.0 if randf() < 0.5 else -1.0
		cd = 0.6
	target = best
	state = ATTACK if target else PATROL

# dégâts reçus (tirs du joueur ou des robots)
func hurt(dmg: int, by: Fighter) -> void:
	if not alive: return
	if state == DOCK: dmg = roundi(dmg * 1.5)     # posé en recharge : bouclier coupé
	hp -= dmg
	hurt_t = 0.15
	last_by = by
	if by and state == PATROL and by.global_position.distance_to(_home()) < LEASH:
		target = by
		state = ATTACK
	if hp <= 0: _die(by)

# coups de mêlée ou chocs du décor
func take_damage(dmg: float, _melee := false) -> void:
	hurt(roundi(dmg), null)

func _die(by: Fighter) -> void:
	hum.stop()
	hp = 0
	alive = false
	state = DEAD
	# crash façon avion : il garde son cap, plane en piquant, part en tonneau et vire
	var hv := Vector3(velocity.x, 0, velocity.z)
	var dir := hv.normalized() if hv.length() > 1.0 else -global_basis.z
	dir = dir.rotated(Vector3.UP, randf_range(-0.5, 0.5))
	fall_h = dir * randf_range(10.0, 13.0)
	fall_v = -randf_range(1.0, 2.5)
	spin = Vector3(0, randf_range(0.25, 0.6) * (1.0 if randf() < 0.5 else -1.0), randf_range(2.5, 4.5) * (1.0 if randf() < 0.5 else -1.0))
	skid = false
	dead_t = 0.0
	if station: station.busy = false
	collision_layer = 0
	for f in fires: f.visible = false
	eye_light.light_energy = 0.0
	Fx.explosion(global_position, 0.7)
	Fx.debris(global_position, Color(0.85, 0.85, 0.88))
	trail = Fx.flames(0.6)
	add_child(trail)
	landed = false
	for s in shells: s.set_instance_shader_parameter("power", 0.0)
	destroyed.emit(by)

func revive() -> void:
	hum.play()
	hp = MAX_HP
	alive = true
	collision_layer = 2
	battery = 1.0
	visible = true
	landed = false
	if trail: trail.queue_free()
	trail = null
	if wreck_fire: Fx.extinguish(wreck_fire, 1.0)
	wreck_fire = null
	for f in fires: f.visible = true
	eye_light.light_energy = 1.2
	pivot.rotation = Vector3.ZERO
	global_position = station.dock_pos() + Vector3(0, 3, 0) if station else global_position + Vector3(0, 20, 0)
	state = PATROL
	target = null
	_pick_wp()

# ---- gros rayon laser
func _make_beams() -> void:
	for k in 2:
		var root := Node3D.new()
		root.top_level = true
		root.visible = false
		add_child(root)
		for j in 2:
			var mi := MeshInstance3D.new()
			var c := CylinderMesh.new()
			c.top_radius = 0.16 if j == 0 else 0.055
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
			m.albedo_color = Color(1.0, 0.15, 0.05, 0.75) if j == 0 else Color(1.0, 0.85, 0.7, 1.0)
			mi.material_override = m
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			root.add_child(mi)
			beam_mats.append(m)
		beams.append(root)
	beam_light = OmniLight3D.new()
	beam_light.top_level = true
	beam_light.light_color = Color(1.0, 0.25, 0.1)
	beam_light.omni_range = 6.0
	beam_light.light_energy = 0.0
	add_child(beam_light)

func _beam_update(dt: float) -> void:
	if beams.is_empty(): _make_beams()
	if charge_t > 0.0:
		charge_t -= dt
		glow_t[0] = 0.1
		glow_t[1] = 0.1
		if charge_t <= 0.0:
			if state != ATTACK or target == null or not target.alive:
				cd = 1.0
				return
			# tir : direction figée vers la cible (on peut l esquiver en bougeant)
			var tp := target.global_position + Vector3(0, target.h * 0.55, 0) + target.velocity * 0.15
			beam_dir = (tp - global_position).normalized()
			beam_pt = tp + beam_dir * 2.0
			beam_t = BEAM_T
			beam_tick = 0.0
			Sfx.at("beam_fire", global_position, 6.0, randf_range(0.92, 1.05), 18.0)
	if beam_t <= 0.0:
		for b in beams: b.visible = false
		beam_light.light_energy = 0.0
		return
	beam_t -= dt
	beam_tick -= dt
	var k := clampf(beam_t / BEAM_T, 0.0, 1.0)
	var w := (0.6 + 0.4 * sin(t * 60.0)) * (1.0 if k > 0.2 else k / 0.2)
	var end_pt := Vector3.ZERO
	for i in 2:
		var mz := to_global(_muzzle(i))
		var bd := (beam_pt - mz).normalized()
		var pt := _beam_hit(mz, bd, beam_tick <= 0.0)
		var L := maxf(mz.distance_to(pt), 0.1)
		beams[i].visible = true
		var bb := Basis.looking_at(bd, Vector3.UP)
		var sw := 1.0 + 0.3 * w
		beams[i].global_transform = Transform3D(Basis(bb.x * sw, bb.y * sw, bb.z * L), mz)
		end_pt = pt
		glow_t[i] = 0.1
	for m in beam_mats: m.albedo_color.a = (0.75 if m.albedo_color.g < 0.5 else 1.0) * (0.4 + 0.6 * w)
	beam_light.global_position = end_pt - beam_dir * 0.5
	beam_light.light_energy = 4.0 * w
	if randf() < 0.5: Fx.spark(end_pt, -beam_dir, Color(1.0, 0.4, 0.15), 3)
	if beam_tick <= 0.0:
		beam_tick = BEAM_TICK
	if beam_t <= 0.0:
		cd = randf_range(BEAM_CD[0], BEAM_CD[1]) * (Settings.diff(Settings.DRONE_CD) if target is Player else 1.0)
		battery = maxf(0.0, battery - DRAIN_SHOT * 6.0)

# point touché par le rayon ; dégâts si hurt
func _beam_hit(mz: Vector3, d: Vector3, hurt_now: bool) -> Vector3:
	var q := PhysicsRayQueryParameters3D.create(mz, mz + d * 90.0, 1 | 2, [get_rid()])
	var hh := Ecran.rayon(get_world_3d().direct_space_state, q)
	var pt: Vector3 = hh.position if hh else mz + d * 90.0
	if not hh: return pt
	var c = hh.collider
	if c is Fighter and (c as Fighter).sh > 0:
		if hurt_now:
			pt = (c as Fighter).shield_block(mz, pt)
		else:
			pt = mz + d * maxf(0.0, mz.distance_to(pt) - 0.6)
	if not hurt_now: return pt
	if c.has_method("absorb"):
		c.absorb(pt, BEAM_DMG)
	elif c is Fighter:
		(c as Fighter).last_cause = "drone"
		(c as Fighter).damage(BEAM_DMG, null, false)
	elif c.has_method("take_damage"):
		c.take_damage(BEAM_DMG * 3.0, false)
	return pt

func _fire() -> void:
	var tp := target.global_position + Vector3(0, target.h * 0.55, 0) + target.velocity * 0.08
	var mz := to_global(_muzzle(gun))
	var d := (tp - mz).normalized()
	d = (d + Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)) * SPREAD).normalized()
	var q := PhysicsRayQueryParameters3D.create(mz, mz + d * 80.0, 1 | 2, [get_rid()])
	var hh := Ecran.rayon(get_world_3d().direct_space_state, q)
	var pt: Vector3 = hh.position if hh else mz + d * 80.0
	var shielded: bool = hh and hh.collider is Fighter and (hh.collider as Fighter).sh > 0
	if shielded: pt = (hh.collider as Fighter).shield_block(mz, pt)
	Fx.tracer(mz, pt, Color(1.0, 0.18, 0.08))
	if hh and hh.collider.has_method("absorb"):
		hh.collider.absorb(pt, DMG)
	elif hh:
		var c = hh.collider
		if shielded: Fx.spark(pt, -d, Color(0.4, 0.75, 1.0))
		else: Fx.impact(pt, hh.normal, c is Fighter, 1.0, Fx.trajet(mz.distance_to(pt)))
		if c is Fighter:
			(c as Fighter).last_cause = "drone"
			(c as Fighter).damage(DMG, null, false)
		elif c.has_method("take_damage"):
			c.take_damage(DMG * 2.0, false)
	glow_t[gun] = 0.09
	Sfx.at("laser", mz, -2.0, 1.0, 9.0)
	gun = 1 - gun
	battery = maxf(0.0, battery - DRAIN_SHOT)

func _muzzle(i: int) -> Vector3:
	return pivot.transform * (MUZZLE[i] as Vector3)

func _physics_process(dt: float) -> void:
	t += dt
	hurt_t -= dt
	if state != DEAD: _beam_update(dt)
	elif beam_t > 0.0 or charge_t > 0.0:
		beam_t = 0.0
		charge_t = 0.0
		for b in beams: b.visible = false
		if beam_light: beam_light.light_energy = 0.0
	if state == DEAD:
		dead_t += dt
		if not landed:
			# vol plané qui pique : gravité douce, cap qui tourne, nez vers le bas, tonneaux
			fall_v += 7.0 * dt
			fall_h = fall_h.rotated(Vector3.UP, spin.y * dt) * (1.0 - 0.06 * dt)
			global_position += Vector3(fall_h.x, -fall_v, fall_h.z) * dt
			rotation.y = atan2(-fall_h.x, -fall_h.z)
			pivot.rotation.x = lerpf(pivot.rotation.x, -atan2(fall_v, fall_h.length()), minf(1.0, dt * 3.0))
			pivot.rotation.z += spin.z * dt
			if global_position.y < _gy(global_position) + 0.45:
				# impact : explosion, puis glissade sur le sol
				landed = true
				skid = true
				global_position.y = _gy(global_position) + 0.45
				# son laser se récupère sur l épave
				Pickup.spawn(get_parent(), Weapons.new_weapon("laser", 3), global_position + Vector3(randf_range(-1, 1), 0.5, randf_range(-1, 1)))
				Fx.explosion(global_position, 1.2)
				Fx.debris(global_position, Color(0.6, 0.6, 0.65))
				dead_t = 0.0
		elif skid:
			# raclement : ralentit vite, soulève de la poussière, finit à plat sur le flanc
			fall_h *= maxf(0.0, 1.0 - 2.2 * dt)
			global_position += fall_h * dt
			global_position.y = _gy(global_position) + 0.45
			pivot.rotation.x = lerpf(pivot.rotation.x, 0.15, minf(1.0, dt * 5.0))
			pivot.rotation.z = lerp_angle(pivot.rotation.z, 1.3 * signf(spin.z), minf(1.0, dt * 4.0))
			if randf() < dt * 12.0: Fx.debris(global_position + Vector3(0, -0.3, 0), Color("8a5a3a"))
			if fall_h.length() < 0.6:
				skid = false
				Fx.extinguish(trail, 2.0)
				trail = null
				wreck_fire = Fx.flames(1.4)
				get_parent().add_child(wreck_fire)
				wreck_fire.global_position = global_position
				dead_t = 0.0
		elif visible and dead_t > 9.0:
			Fx.extinguish(wreck_fire, 2.5)
			wreck_fire = null
			visible = false
		return
	think_t -= dt
	chasse -= dt
	if think_t <= 0:
		think_t = 0.35
		_think()
	if battery <= LOW and state != DOCK and state != RETURN and station:
		state = RETURN
		target = null
	var des := global_position
	var spd := SPEED
	var face := yaw
	match state:
		PATROL:
			if wp == Vector3.ZERO or global_position.distance_to(wp) < 3.0: _pick_wp()
			des = wp
			spd = 4.5
			face = atan2(-(wp.x - global_position.x), -(wp.z - global_position.z))
		ATTACK:
			if not target or not target.alive or (chasse <= 0.0 and target.global_position.distance_to(_home()) > LEASH * 1.2):
				target = null
				state = PATROL
			else:
				var tp := target.global_position
				orbit_a += strafe * dt * 0.45
				if randf() < dt * 0.25: strafe = -strafe
				des = tp + Vector3(cos(orbit_a) * ORBIT, 0, sin(orbit_a) * ORBIT)
				des.y = maxf(_gy(des), tp.y) + 5.0 + sin(t * 0.7) * 1.2
				if chasse > 0.0 and target is Player and (target as Player).riding:      # il suit l allure du rover et le devance un peu
					des += (target as Player).riding.velocity * 0.6
					spd = V_CHASSE
					if global_position.distance_to(tp) > 45.0: des.y += 30.0      # il coupe par-dessus les bâtiments
				var to := tp - global_position
				face = atan2(-to.x, -to.z)
				# tirs en rafales, canons alternés
				cd -= dt
				if cd <= 0 and charge_t <= 0.0 and beam_t <= 0.0 and absf(wrapf(face - yaw, -PI, PI)) < 0.35:
					if _los(global_position, tp + Vector3(0, target.h * 0.6, 0), [get_rid()]):
						charge_t = CHARGE
						Sfx.at("beam_charge", global_position, 2.0, 1.0, 14.0)
		RETURN:
			if global_position.distance_to(station.dock_pos()) < 18.0: station.busy = true
			des = station.dock_pos() + Vector3(0, 0.0 if global_position.distance_to(station.dock_pos()) < 6.0 else 4.0, 0)
			spd = 6.0
			var to2 := des - global_position
			face = atan2(-to2.x, -to2.z) if Vector2(to2.x, to2.z).length() > 2.0 else station.global_rotation.y + PI / 2
			if global_position.distance_to(station.dock_pos()) < 0.35:
				state = DOCK
				station.busy = true
		DOCK:
			des = station.dock_pos()
			spd = 2.0
			face = station.global_rotation.y + PI / 2
			battery = minf(1.0, battery + dt / CHARGE_TIME)
			if battery >= 1.0:
				station.busy = false
				state = PATROL
				_pick_wp()
	if state != DOCK and state != RETURN: battery = maxf(0.0, battery - DRAIN * dt)
	# vol : vitesse vers le point voulu, sol évité
	var v := des - global_position
	var want := v.limit_length(spd) if v.length() > 0.05 else Vector3.ZERO
	if state == DOCK or (state == RETURN and v.length() < 2.0): want = v * 3.0
	velocity = velocity.lerp(want, minf(1.0, dt * 2.2))
	var floor_y := _gy(global_position) + (0.9 if state == DOCK or state == RETURN else 2.2)
	if global_position.y < floor_y and state != DOCK: velocity.y = maxf(velocity.y, (floor_y - global_position.y) * 3.0)
	move_and_slide()
	yaw = lerp_angle(yaw, face, minf(1.0, dt * 4.0))
	rotation.y = yaw
	# inclinaison selon la vitesse, léger flottement
	var lv := global_basis.inverse() * velocity
	var bob := 0.0 if state == DOCK else sin(t * 2.3) * 0.08
	pivot.position.y = lerpf(pivot.position.y, bob, dt * 4.0)
	pivot.rotation.x = lerpf(pivot.rotation.x, clampf(lv.z * 0.04, -0.3, 0.3), dt * 4.0)
	pivot.rotation.z = lerpf(pivot.rotation.z, clampf(-lv.x * 0.05, -0.35, 0.35), dt * 4.0)

func _process(dt: float) -> void:
	if not alive:
		bar.visible = false
		return
	for i in 2:
		glow_t[i] -= dt
		if i < glows.size(): glows[i].visible = glow_t[i] > 0
	var th := 0.35 if state == DOCK else 1.0
	for f in fires:
		var k := th * (0.85 + 0.15 * sin(t * 40.0 + f.position.x * 9.0) + randf() * 0.1)
		f.scale = Vector3(1.0, 1.0, 1.0) * k
	eye_light.light_energy = (1.6 if state == ATTACK else 0.7) * (0.3 if state == DOCK else 1.0)
	for s in shells:
		s.set_instance_shader_parameter("hurt", maxf(0.0, hurt_t) * 6.0)
		s.set_instance_shader_parameter("power", 0.4 if state == DOCK else 1.0)
	# barre de batterie, tournée vers la caméra
	var cam := get_viewport().get_camera_3d()
	if cam:
		var d := cam.global_position.distance_to(global_position)
		bar.visible = d < 35.0
		bar.global_position = global_position + Vector3(0, 1.1, 0)
		bar.global_basis = cam.global_basis.scaled(Vector3.ONE * clampf(d / 14.0, 0.7, 2.0))
		bar_fill.scale.x = maxf(0.01, battery)
		bar_fill.position.x = -(1.0 - battery) * 0.58
		var c := Color("ff3b2f").lerp(Color("3fd4ff"), smoothstep(0.15, 0.6, battery))
		if state == DOCK: c = Color("7dff6a") if fmod(t, 0.8) < 0.5 else Color("3fd4ff")
		bar_mat.albedo_color = c
