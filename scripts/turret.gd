class_name Turret
extends CharacterBody3D
# Bastion : robot tourelle à quatre pattes (minigun à gauche, pince à droite). Modèle fabriqué par assets/persos/bastion/source.
# Il garde un poste et choisit ce qu il fait selon ce qui se passe :
#   GUET     fait sa ronde autour du poste, s arrête, balaye du regard
#   ALERTE   a entendu tirer, a été touché ou a perdu sa cible : il marche vers l endroit et cherche
#   COMBAT   garde sa distance, tourne autour de la cible, tire par rafales ; de tout près, coup de pince
# Il ne s éloigne jamais trop de son poste. Détruit, il se répare au bout d une minute.
# Les pattes sont calculées : chaque pied reste planté au sol, puis fait un pas quand le corps s est assez éloigné.

signal destroyed(by: Fighter)

enum {GUET, ALERTE, COMBAT}
const MAX_HP := 420
const RANGE := 46.0
const ZONE := 26.0            # distance maximale au poste
const OUIE := 60.0            # il entend tirer jusque là
const YAW_SPEED := 1.5        # rad/s (tourelle)
const DMG := 5
const SPREAD := 0.03
const RATE := 0.11
const BURST := 16
const PINCE := 26             # dégâts du coup de pince
const PINCE_D := 4.6
const RAYON := 1.45
# articulations du modèle (voir modele.py) ; la patte est modelée le long de +X
const HANCHE := Vector3(0.60, 1.20, 0)
const FEMUR := Vector3(0.86, 1.18, 0)
const GENOU := Vector3(1.93, 1.66, 0)
const CHEV := Vector3(2.46, 0.44, 0)
const DUREE_PAS := 0.36

var fname := "Bastion"
var hp := MAX_HP
var repare := true             # se remet en marche au bout d une minute
var alive := true
var h := 2.7
var etat := GUET
var target: Fighter = null
var poste := Vector3.INF
var but := Vector3.INF         # où il va
var alerte_pos := Vector3.ZERO # où il regarde et cherche
var alerte_t := 0.0
var pause_t := 0.0
var think_t := 0.0
var cd := 0.0
var shots := 0
var t := randf() * 10.0
var hurt_t := 0.0
var dead_t := 0.0
var tourne := 1.0              # sens dans lequel il tourne autour de sa cible
var tourne_t := 0.0
var pince_t := 0.0             # > 0 : coup de pince en cours
var pince_cd := 0.0
var bloque_t := 0.0
var regard := 0.0              # guet : cap visé par la tourelle
var regard_t := 0.0

var corps: Node3D
var bas: Node3D                # moyeu et pattes : tourne lentement
var haut: Node3D               # tourelle
var bras_g: Node3D
var avant_g: Node3D
var canons: Node3D
var bras_d: Node3D
var avant_d: Node3D
var doigts: Array[Node3D] = []
var pattes: Array[Dictionary] = []
var coque: Membre
var mat: ShaderMaterial
var flash: OmniLight3D
var oeil: SpotLight3D
var flash_t := 0.0
var rot_canon := 0.0
var recul := 0.0
var fire: Node3D = null
var _sans: Array[RID] = []

# partie du robot qui arrête les tirs et les persos ; les dégâts vont au robot
class Membre extends AnimatableBody3D:
	var maitre: Turret
	var fname := "Bastion"
	func hurt(d: int, by: Fighter) -> void: maitre.hurt(d, by)
	func take_damage(d: float, m := false) -> void: maitre.take_damage(d, m)

func _ready() -> void:
	add_to_group("turrets")
	collision_layer = 0          # les autres rencontrent « coque »
	collision_mask = 1
	floor_snap_length = 0.8
	floor_max_angle = deg_to_rad(45)
	var c := CollisionShape3D.new()
	var cy := CapsuleShape3D.new()
	cy.radius = 1.15
	cy.height = 2.5
	c.shape = cy
	c.position.y = 1.25
	add_child(c)
	_modele()
	if poste == Vector3.INF: poste = global_position
	bas.rotation.y = randf() * TAU
	haut.rotation.y = bas.rotation.y
	regard = haut.rotation.y
	_planter()

# ---------------- assemblage
func _modele() -> void:
	var src := (load("res://assets/persos/bastion/bastion.glb") as PackedScene).instantiate() as Node3D
	mat = ShaderMaterial.new()
	mat.shader = load("res://shaders/robot.gdshader")
	BuildingSkin.fines(mat)
	for e: Array in [["couleur", "couleur"], ["relief", "relief"], ["matiere", "matiere"], ["lumieres", "lumieres"]]:
		mat.set_shader_parameter(e[0], load("res://assets/persos/bastion/bastion_%s.png" % e[1]))
	mat.set_shader_parameter("a_matiere", true)
	mat.set_shader_parameter("metal", 0.55)
	mat.set_shader_parameter("rugosite", 1.0)
	mat.set_shader_parameter("gain", 1.15)
	mat.set_shader_parameter("usure", 0.35)
	mat.set_shader_parameter("poudre", 0.3)
	mat.set_shader_parameter("finesse", 28.0)
	mat.set_shader_parameter("lueur", Color(1.0, 0.3, 0.2))
	mat.set_shader_parameter("lueur_e", 3.0)
	corps = Node3D.new()
	add_child(corps)
	bas = Node3D.new()
	corps.add_child(bas)
	haut = Node3D.new()
	haut.position.y = 1.80
	corps.add_child(haut)
	_piece(src, "Socle", bas, Vector3.ZERO)
	_piece(src, "Tourelle", haut, Vector3(0, 1.80, 0))
	bras_g = _piece(src, "BrasG", haut, Vector3(0, 1.80, 0))
	bras_d = _piece(src, "BrasD", haut, Vector3(0, 1.80, 0))
	avant_g = _piece(src, "AvantG", bras_g, _pos(src, "BrasG"))
	canons = _piece(src, "Canons", avant_g, _pos(src, "AvantG"))
	avant_d = _piece(src, "AvantD", bras_d, _pos(src, "BrasD"))
	for n: String in ["PinceH", "PinceB"]: doigts.append(_piece(src, n, avant_d, _pos(src, "AvantD")))
	for i in 4:
		var p := {"a": PI / 4 + i * PI / 2, "t": 1.0}
		p.hanche = _piece(src, "Hanche", corps, Vector3.ZERO)
		p.femur = _piece(src, "Femur", corps, Vector3.ZERO)
		p.tibia = _piece(src, "Tibia", corps, Vector3.ZERO)
		p.pied = _piece(src, "Pied", corps, Vector3.ZERO)
		pattes.append(p)
	src.free()
	flash = OmniLight3D.new()
	flash.light_color = Color("ffb35a")
	flash.omni_range = 7.0
	flash.light_energy = 0.0
	flash.position = Vector3(0, 0, 0.95)
	canons.add_child(flash)
	oeil = SpotLight3D.new()       # projecteur discret des capteurs : on voit où il regarde
	oeil.light_color = Color("ff5a3c")
	oeil.spot_range = 20.0
	oeil.spot_angle = 24.0
	oeil.light_energy = 1.2
	oeil.position = Vector3(-0.2, 0.35, 2.05)
	oeil.rotation = Vector3(-0.16, PI, 0)
	oeil.distance_fade_enabled = true
	oeil.distance_fade_begin = 50.0
	haut.add_child(oeil)
	# ce que rencontrent les tirs et les persos : le châssis, le museau et les quatre pattes
	coque = Membre.new()
	coque.maitre = self
	coque.sync_to_physics = false
	coque.collision_layer = 1 | 2
	coque.collision_mask = 0
	add_child(coque)
	var cyl := CylinderShape3D.new()
	cyl.radius = RAYON
	cyl.height = 0.8
	coque.add_child(_forme(cyl, Vector3(0, 2.25, 0)))
	var moyeu := CylinderShape3D.new()
	moyeu.radius = 0.62
	moyeu.height = 1.0
	coque.add_child(_forme(moyeu, Vector3(0, 1.3, 0)))
	var nez := BoxShape3D.new()
	nez.size = Vector3(1.0, 0.65, 0.9)
	haut.set_meta("nez", _forme(nez, Vector3(0, 2.15, 1.55)))
	coque.add_child(haut.get_meta("nez"))
	for p in pattes:
		var cap := CapsuleShape3D.new()
		cap.radius = 0.26
		cap.height = 1.75
		p.forme = _forme(cap, Vector3.ZERO)
		coque.add_child(p.forme)
	add_collision_exception_with(coque)
	_sans = [get_rid(), coque.get_rid()]

func _forme(s: Shape3D, p: Vector3) -> CollisionShape3D:
	var c := CollisionShape3D.new()
	c.shape = s
	c.position = p
	return c

func _pos(src: Node3D, n: String) -> Vector3:
	return (src.find_child(n, true, false) as Node3D).position

func _piece(src: Node3D, n: String, parent: Node3D, origine: Vector3) -> Node3D:
	var s := src.find_child(n, true, false) as MeshInstance3D
	var m := MeshInstance3D.new()
	m.mesh = s.mesh
	m.material_override = mat
	m.position = s.position - origine
	m.layers = 2 | BuildingSkin.LAYER
	parent.add_child(m)
	return m

# ---------------- pattes
func _sol(p: Vector3, defaut: float) -> Array:      # hauteur et pente du sol sous un pied
	var q := PhysicsRayQueryParameters3D.create(p + Vector3.UP * 1.6, p + Vector3.DOWN * 2.2, 1, _sans)
	var r := get_world_3d().direct_space_state.intersect_ray(q)
	if r.is_empty(): return [Vector3(p.x, defaut, p.z), Vector3.UP]
	return [r.position, r.normal if r.normal.y > 0.6 else Vector3.UP]

func _repos(i: int) -> Vector3:      # où le pied devrait être, à plat autour du corps
	var a: float = pattes[i].a + bas.rotation.y
	return global_position + Vector3(cos(a), 0, -sin(a)) * CHEV.x

func _planter() -> void:
	for i in 4:
		var s := _sol(_repos(i), global_position.y)
		pattes[i].pos = s[0]
		pattes[i].n = s[1]
		pattes[i].t = 1.0

func _marcher(dt: float) -> void:
	var v := Vector3(velocity.x, 0, velocity.z)
	var leve := -1      # les pieds en diagonale se lèvent ensemble, jamais les quatre
	for i in 4:
		if pattes[i].t < 1.0: leve = i % 2
	var pire := -1
	var ecart := 0.34 if v.length() > 0.3 else 0.16
	for i in 4:
		if pattes[i].t < 1.0: continue
		var r := _repos(i)
		var d := Vector2(r.x - pattes[i].pos.x, r.z - pattes[i].pos.z).length()
		if d > ecart:
			ecart = d
			pire = i
	if leve == -1 and pire >= 0:
		for i in [pire, (pire + 2) % 4]: _lever(i, v)
	for i in 4:
		var p: Dictionary = pattes[i]
		if p.t >= 1.0: continue
		p.t = minf(p.t + dt / (DUREE_PAS - 0.02 * v.length()), 1.0)      # pas plus vifs quand il se presse
		# le pied vise un point un peu en avant, corrigé pendant le pas
		if p.t < 0.6: _viser(i, v)
		var k: float = p.t * p.t * (3.0 - 2.0 * p.t)
		p.pos = (p.de as Vector3).lerp(p.vers, k) + Vector3.UP * sin(PI * pow(p.t, 0.8)) * 0.42
		p.n = (p.n0 as Vector3).lerp(p.n1, k).normalized()
		if p.t >= 1.0:
			Sfx.at("land", p.pos, -9.0, 0.55, 7.0)
			var c := get_viewport().get_camera_3d()
			if c and c.global_position.distance_to(p.pos) < 45.0: Fx.dust(p.pos)

func _lever(i: int, v: Vector3) -> void:
	var p: Dictionary = pattes[i]
	p.t = 0.0
	p.de = p.pos
	p.n0 = p.n
	_viser(i, v)

func _viser(i: int, v: Vector3) -> void:
	var s := _sol(_repos(i) + v * (1.0 - pattes[i].t) * DUREE_PAS + v * DUREE_PAS * 0.55, global_position.y)
	pattes[i].vers = s[0]
	pattes[i].n1 = s[1]

# place les os d une patte pour que la cheville arrive sur le pied (hanche, puis cuisse et tibia dans un même plan)
func _os(i: int, inv: Transform3D) -> void:
	var p: Dictionary = pattes[i]
	var a: float = p.a + bas.rotation.y
	var h0 := Vector3(cos(a), 0, -sin(a)) * HANCHE.x + Vector3.UP * HANCHE.y
	var n := (inv.basis * (p.n as Vector3)).normalized()
	var c: Vector3 = inv * (p.pos as Vector3) + n * CHEV.y
	var d := c - h0
	var f := atan2(-d.z, d.x)
	f = a + clampf(wrapf(f - a, -PI, PI), -0.75, 0.75)
	var bh := Basis(Vector3.UP, f)
	(p.hanche as Node3D).transform = Transform3D(bh, h0)
	var o := FEMUR - HANCHE
	var l1 := GENOU.distance_to(FEMUR)
	var l2 := CHEV.distance_to(GENOU)
	var x := Vector2(d.x, d.z).length() - o.x
	var y := d.y - o.y
	var l := clampf(sqrt(x * x + y * y), absf(l1 - l2) + 0.05, l1 + l2 - 0.01)
	var base := atan2(y, x)
	var ang1 := base + acos(clampf((l1 * l1 + l * l - l2 * l2) / (2.0 * l1 * l), -1.0, 1.0))
	var g := Vector2(cos(ang1), sin(ang1)) * l1
	var ch := Vector2(cos(base), sin(base)) * l
	var ang2 := (ch - g).angle()
	var e1 := GENOU - FEMUR
	var e2 := CHEV - GENOU
	var fem := h0 + bh * o
	(p.femur as Node3D).transform = Transform3D(bh * Basis(Vector3(0, 0, 1), ang1 - atan2(e1.y, e1.x)), fem)
	var ge := fem + bh * Vector3(g.x, g.y, 0)
	(p.tibia as Node3D).transform = Transform3D(bh * Basis(Vector3(0, 0, 1), ang2 - atan2(e2.y, e2.x)), ge)
	var cv := fem + bh * Vector3(ch.x, ch.y, 0)
	var ax := bh * Vector3.RIGHT
	var az := ax.cross(n).normalized()
	(p.pied as Node3D).transform = Transform3D(Basis(n.cross(az), n, az), cv)
	# collision du tibia, qui dépasse au dessus du genou
	var de := corps.transform * (ge + (ge - cv).normalized() * 0.3)
	var a2 := corps.transform * (cv - n * CHEV.y * 0.9)
	var u := (de - a2).normalized()
	var w := u.cross(Vector3.RIGHT if absf(u.x) < 0.9 else Vector3.BACK).normalized()
	(p.forme as CollisionShape3D).transform = Transform3D(Basis(w, u, w.cross(u)), (de + a2) / 2)

func _pose(dt: float) -> void:
	_marcher(dt)
	# le corps suit le plan des quatre pieds
	var moy := Vector3.ZERO
	for p in pattes: moy += p.pos / 4.0
	var n := ((pattes[0].pos - pattes[2].pos) as Vector3).cross(pattes[1].pos - pattes[3].pos)
	if n.y < 0: n = -n
	n = n.normalized().slerp(Vector3.UP, 0.35)
	var yb := clampf(moy.y - global_position.y, -0.7, 0.7) * 0.9 + sin(t * 1.3) * 0.02
	if not alive: yb -= 0.62 * smoothstep(0.0, 0.7, dead_t)
	elif pince_t > 0.0: yb -= 0.10
	var k := 1.0 - exp(-dt * 7.0)
	corps.position.y = lerpf(corps.position.y, yb, k)
	if not alive: n = (n + haut.basis.z * 0.18 + haut.basis.x * 0.10).normalized()
	else: n = (n - Vector3(velocity.x, 0, velocity.z) * 0.012 - haut.basis.z * recul * 0.5).normalized()
	var q := Quaternion(corps.basis.orthonormalized()).slerp(Quaternion(Vector3.UP, n) if n.y < 0.99999 else Quaternion.IDENTITY, k)
	corps.basis = Basis(q)
	var inv := corps.global_transform.affine_inverse()
	for i in 4: _os(i, inv)
	(haut.get_meta("nez") as CollisionShape3D).transform = corps.transform * Transform3D(Basis(Vector3.UP, haut.rotation.y), Vector3(0, 2.15, 0)).translated_local(Vector3(0, 0, 1.55))

# ---------------- perception
func _libre(a: Vector3, b: Vector3) -> bool:
	var q := PhysicsRayQueryParameters3D.create(a, b, 1, _sans)
	return get_world_3d().direct_space_state.intersect_ray(q).is_empty()

func _think() -> void:
	var best: Fighter = null
	var bd := RANGE
	var son: Fighter = null
	var sd := OUIE
	for f in get_tree().get_nodes_in_group("fighters"):
		var fi := f as Fighter
		if not fi.alive or fi.dummy or fi is BotStation: continue
		var d := fi.global_position.distance_to(global_position)
		if fi.fire_t > 0.0 and d < sd:
			sd = d
			son = fi
		if d > bd: continue
		if fi is Player and d > RANGE * Settings.diff(Settings.SPOT) * 1.3: continue   # difficulté : repère le joueur de moins loin
		# au guet il ne voit bien que devant lui ; tout près, ou en alerte, il sent tout
		if etat == GUET and d > 14.0:
			var v := fi.global_position - global_position
			if absf(wrapf(atan2(v.x, v.z) - haut.rotation.y, -PI, PI)) > 1.15: continue
		if not _libre(global_position + Vector3(0, 2.9, 0), fi.global_position + Vector3(0, fi.h * 0.6, 0)): continue
		bd = d
		best = fi
	if best != target:
		if best:
			cd = 0.7 * (2.0 if best is Player and Settings.difficulty == 0 else 1.0)      # temps de réaction
			if etat == GUET: Sfx.at("door", global_position + Vector3.UP * 2, -6.0, 0.6, 10.0)
		elif target and is_instance_valid(target): _alerter(target.global_position, 12.0)
		shots = 0
	target = best
	if target: etat = COMBAT
	elif etat == COMBAT: etat = ALERTE
	if etat != COMBAT and son and (alerte_t < 6.0): _alerter(son.global_position, 9.0)
	_decider()

func _alerter(p: Vector3, duree: float) -> void:
	if not alive: return
	alerte_pos = p
	alerte_t = duree
	if etat == GUET: etat = ALERTE

# ---------------- déplacements
func _dans_zone(p: Vector3) -> Vector3:
	var d := p - poste
	d.y = 0
	return poste + d.limit_length(ZONE)

func _place(p: Vector3) -> bool:      # assez de place pour le corps à cet endroit ?
	var s := _sol(p, INF)
	if s[0].y == INF or absf(s[0].y - global_position.y) > 3.0 or (s[1] as Vector3).y < 0.85: return false
	var q := PhysicsShapeQueryParameters3D.new()
	var c := CylinderShape3D.new()
	c.radius = 2.3
	c.height = 1.4
	q.shape = c
	q.transform.origin = s[0] + Vector3.UP * 2.0
	q.collision_mask = 1
	q.exclude = _sans
	return get_world_3d().direct_space_state.intersect_shape(q, 1).is_empty()

func _decider() -> void:
	match etat:
		COMBAT:
			var v := global_position - target.global_position
			v.y = 0
			var d := v.length()
			var r := v / maxf(d, 0.1)
			var lat := Vector3(r.z, 0, -r.x) * tourne
			var p := global_position
			if hp < MAX_HP * 0.35 and d > 7.0: p = poste + r * 4.0      # abîmé : il recule vers son poste sans cesser de tirer
			elif d < 3.6: p = Vector3.INF
			elif d < 6.5: p += -r * 4.0                               # il fonce pour frapper de sa pince
			elif d > 26.0: p += -r * 6.0 + lat * 2.0
			elif d < 13.0: p += r * 4.0 + lat * 3.0
			else: p += lat * 5.0
			but = _dans_zone(p) if p != Vector3.INF else p
		ALERTE:
			var p := _dans_zone(alerte_pos)
			but = p if p.distance_to(global_position) > 5.0 else Vector3.INF
			if alerte_t <= 0.0:
				etat = GUET
				but = Vector3.INF
				pause_t = 2.0
		GUET:
			if but == Vector3.INF and pause_t <= 0.0:
				for i in 6:
					var p := poste + Vector3.FORWARD.rotated(Vector3.UP, randf() * TAU) * randf_range(4.0, 13.0)
					if _place(p):
						but = p
						break
				pause_t = 1.0

func _cap(dir: Vector3) -> Vector3:      # contourne ce qui bloque : essaie de plus en plus sur les côtés
	for a: float in [0.0, 0.5, -0.5, 1.0, -1.0, 1.6, -1.6]:
		var d := dir.rotated(Vector3.UP, a * (1.0 if tourne > 0 else -1.0))
		if _place(global_position + d * 1.6): return d
	return Vector3.ZERO

func _bouger(dt: float) -> void:
	var veut := Vector3.ZERO
	if alive and but != Vector3.INF and pince_t <= 0.0:
		var d := but - global_position
		d.y = 0
		if d.length() < 0.8:
			if etat == GUET:
				but = Vector3.INF
				pause_t = randf_range(3.0, 7.0)
		else:
			veut = d.normalized() * minf(1.0, d.length() / 1.5) * [1.7, 3.6, 2.9][etat]
	if veut != Vector3.ZERO:
		_cap_t -= dt
		if _cap_t <= 0.0:
			_cap_t = 0.25
			_voie = _cap(veut.normalized())
			if _voie == Vector3.ZERO:
				if etat == GUET: but = Vector3.INF
				else: tourne = -tourne
		veut = _voie * veut.length()
	var plat := Vector3(velocity.x, 0, velocity.z).move_toward(veut, dt * 5.0)
	velocity = Vector3(plat.x, velocity.y - 9.8 * dt if not is_on_floor() else -0.5, plat.z)
	if plat.length_squared() > 0.0001 or not is_on_floor(): move_and_slide()
	# le moyeu s aligne doucement sur la tourelle ; les pieds suivent par petits pas
	var e := wrapf(haut.rotation.y - bas.rotation.y, -PI / 4, PI / 4)
	if absf(e) > 0.25 or plat.length() > 0.5: bas.rotation.y += clampf(e, -0.7 * dt, 0.7 * dt)

var _cap_t := 0.0
var _voie := Vector3.ZERO

# ---------------- coups reçus
func hurt(dmg: int, by: Fighter) -> void:
	if not alive: return
	hp -= dmg
	hurt_t = 0.12
	if by and not target: _alerter(by.global_position, 12.0)
	if hp <= 0: _die(by)

func take_damage(dmg: float, _melee := false) -> void:
	hurt(roundi(dmg), null)

func _die(by: Fighter) -> void:
	hp = 0
	alive = false
	dead_t = 0.0
	target = null
	but = Vector3.INF
	coque.collision_layer = 1      # l épave bloque encore le passage mais n est plus une cible
	var hp0 := haut.to_global(Vector3(0, 0.6, 0))
	Fx.explosion(hp0, 1.5)
	Fx.debris(hp0, Color(0.32, 0.32, 0.34))
	fire = Fx.flames(1.3)
	haut.add_child(fire)
	fire.position = Vector3(0.2, 0.85, -0.5)
	# le feu baisse au bout de 25 s (il reste une fumée d étincelles)
	get_tree().create_timer(25.0, false).timeout.connect(func() -> void:
		if not alive and fire:
			Fx.extinguish(fire, 3.0)
			fire = null)
	oeil.visible = false
	flash.light_energy = 0.0
	mat.set_shader_parameter("teinte", Color(0.32, 0.31, 0.30))
	# il lâche son canon rotatif : un minigun
	var fw := haut.global_basis.z
	Pickup.spawn(get_parent(), Weapons.new_weapon("minigun", 2), global_position + Vector3(fw.x, 0, fw.z).normalized() * 3.4 + Vector3.UP)
	destroyed.emit(by)
	if not repare:      # dans la station : l épave finit par sauter, elle boucherait un couloir ou une porte
		await get_tree().create_timer(3.2, false).timeout
		Fx.explosion(global_position + Vector3.UP * 1.2, 1.2)
		for i in 4: Fx.debris(global_position + Vector3(randf_range(-1, 1), 1.4, randf_range(-1, 1)), Color("30343a"))
		if fire: fire.queue_free()
		queue_free()
		return
	await get_tree().create_timer(60.0, false).timeout
	_repair()

func _repair() -> void:
	if fire: Fx.extinguish(fire, 1.0)
	fire = null
	hp = MAX_HP
	alive = true
	etat = GUET
	coque.collision_layer = 1 | 2
	oeil.visible = true
	mat.set_shader_parameter("teinte", Color.WHITE)

# ---------------- armes
func _tir() -> void:
	var mz := canons.to_global(Vector3(0, 0, 0.8))
	var tp := target.global_position + Vector3(0, target.h * 0.55, 0) + target.velocity * 0.06
	var d := (tp - mz).normalized()
	var disp := SPREAD * (1.0 + velocity.length() * 0.18)      # moins précis en marchant
	d = (d + Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)) * disp).normalized()
	var q := PhysicsRayQueryParameters3D.create(mz, mz + d * (RANGE + 10.0), 1 | 2, _sans)
	var hh := Ecran.rayon(get_world_3d().direct_space_state, q)
	var pt: Vector3 = hh.position if hh else mz + d * (RANGE + 10.0)
	var shielded: bool = hh and hh.collider is Fighter and (hh.collider as Fighter).sh > 0
	if shielded: pt = (hh.collider as Fighter).shield_block(mz, pt)
	Fx.tracer(mz, pt, Color(1.0, 0.45, 0.2), 1.5)
	if hh and hh.collider.has_method("absorb"):
		hh.collider.absorb(pt, DMG)
	elif hh:
		var c = hh.collider
		if shielded: Fx.spark(pt, -d, Color(0.4, 0.75, 1.0))
		else: Fx.impact(pt, hh.normal, c is Fighter, 1.5, Fx.trajet(mz.distance_to(pt)))
		if c is Fighter:
			(c as Fighter).last_cause = "tourelle"
			(c as Fighter).damage(DMG, null, false)
		elif c.has_method("take_damage") and not c is Membre:
			c.take_damage(DMG * 2.0, false)
	flash_t = 0.05
	recul = 0.06
	Sfx.at("turret", mz, 0.0, 1.0, 10.0)

func _coup_de_pince() -> void:      # au milieu du geste
	if not target or not target.alive: return
	var v := target.global_position - global_position
	if v.length() > PINCE_D + 0.6 or haut.global_basis.z.dot(v.normalized()) < 0.4: return
	target.last_cause = "tourelle"
	target.damage(PINCE, null, false)
	v.y = 0
	target.velocity += v.normalized() * 7.0 + Vector3.UP * 3.0
	Fx.spark(target.global_position + Vector3.UP * 1.3, -v.normalized(), Color(1, 0.8, 0.4), 12)
	Sfx.at("choc", target.global_position + Vector3.UP, 0.0, 0.9, 10.0)

func _viser_armes(dt: float) -> void:
	var cap := regard
	var pitch := 0.0
	var vit := 0.55
	if target and target.alive:
		var o := bras_g.global_position + Vector3.DOWN * 0.5
		var to := target.global_position + Vector3(0, target.h * 0.55, 0) - o
		cap = atan2(to.x, to.z)
		if to.length() > 3.0: cap -= asin(clampf(0.80 / Vector2(to.x, to.z).length(), 0.0, 0.4))      # le canon est sur le côté
		pitch = clampf(atan2(to.y, Vector2(to.x, to.z).length()), -0.55, 0.75)
		vit = YAW_SPEED
		regard = cap
	elif etat == ALERTE:
		var to := alerte_pos - global_position
		if to.length() > 5.0: cap = atan2(to.x, to.z) + sin(t * 0.9) * 0.45
		else: cap = regard + sin(t * 0.8) * 1.2
		vit = 1.1
	else:
		regard_t -= dt
		if regard_t <= 0.0:      # en marche il regarde plutôt devant ; arrêté, il balaye
			regard_t = randf_range(1.8, 4.0)
			var v := Vector2(velocity.x, velocity.z)
			regard = (atan2(v.x, v.y) + randf_range(-0.5, 0.5)) if v.length() > 0.5 else haut.rotation.y + randf_range(0.6, 1.7) * (1.0 if randf() < 0.5 else -1.0)
		cap = regard
	var dy := wrapf(cap - haut.rotation.y, -PI, PI)
	# vitesse amortie : pas d arrêt ni de départ brusques
	_vy = move_toward(_vy, clampf(dy * 4.0, -vit, vit), dt * 5.0)
	haut.rotation.y = wrapf(haut.rotation.y + _vy * dt, -PI, PI)
	# bras : le corps penche, l avant-bras rattrape
	var pc := asin(clampf((corps.basis * haut.basis.z).y, -1.0, 1.0))
	avant_g.rotation.x = lerp_angle(avant_g.rotation.x, -(pitch - pc) if target else 0.25 + sin(t * 0.7) * 0.05, 1.0 - exp(-dt * 8.0))
	bras_g.position.z = lerpf(bras_g.position.z, 1.02 - recul, 0.5)
	recul = move_toward(recul, 0.0, dt * 0.7)
	if target and target.alive and pince_t <= 0.0:
		cd -= dt
		if cd < 0.35: rot_canon = move_toward(rot_canon, 26.0, dt * 70.0)      # les canons se lancent avant le premier coup
		if cd <= 0 and absf(dy) < 0.09:
			_tir()
			shots += 1
			cd = RATE * (Settings.diff(Settings.TURRET_RATE) if target is Player else 1.0)
			if shots >= BURST:
				shots = 0
				cd = randf_range(1.2, 1.9)
	rot_canon = move_toward(rot_canon, 0.0, dt * 14.0)
	canons.rotation.z += rot_canon * dt
	# pince
	pince_cd -= dt
	if pince_t <= 0.0 and pince_cd <= 0.0 and target and target.alive and target.global_position.distance_to(global_position) < PINCE_D and absf(dy) < 0.5:
		pince_t = 0.8
		Sfx.at("door", bras_d.global_position, -4.0, 1.2, 8.0)
	var ouvre := 0.10 + 0.08 * sin(t * 1.1)
	var epaule := 0.12 * sin(t * 0.6)
	var coude := 0.15 + 0.06 * sin(t * 0.8)
	if pince_t > 0.0:
		var avant := pince_t
		pince_t -= dt
		if avant > 0.42 and pince_t <= 0.42: _coup_de_pince()
		if pince_t <= 0.0: pince_cd = 1.8
		if pince_t > 0.5: epaule = 0.7; coude = -0.3; ouvre = 0.5      # il arme son bras
		elif pince_t > 0.25: epaule = -1.0; coude = 0.75; ouvre = -0.05      # il frappe
	var kb := 1.0 - exp(-dt * (16.0 if pince_t > 0.0 else 5.0))
	bras_d.rotation.x = lerpf(bras_d.rotation.x, epaule, kb)
	avant_d.rotation.x = lerpf(avant_d.rotation.x, coude, kb)
	doigts[0].rotation.x = lerpf(doigts[0].rotation.x, -ouvre, kb)
	doigts[1].rotation.x = -doigts[0].rotation.x

var _vy := 0.0

func _physics_process(dt: float) -> void:
	t += dt
	hurt_t -= dt
	flash_t -= dt
	pause_t -= dt
	alerte_t -= dt
	flash.light_energy = 1.8 if flash_t > 0 else 0.0
	if not alive:
		dead_t += dt
		_bouger(dt)
		_pose(dt)
		for n: Node3D in [bras_g, bras_d]: n.rotation.x = move_toward(n.rotation.x, 0.35, dt * 0.8)
		avant_g.rotation.x = move_toward(avant_g.rotation.x, 0.75, dt * 1.5)
		avant_d.rotation.x = move_toward(avant_d.rotation.x, 0.65, dt * 1.2)
		if not fire and fmod(dead_t, 1.3) < dt: Fx.impact(haut.global_position + Vector3(0, 0.9, 0), Vector3.UP, true)
		return
	tourne_t -= dt
	if tourne_t <= 0.0:
		tourne_t = randf_range(3.0, 6.0)
		if randf() < 0.5: tourne = -tourne
	think_t -= dt
	if think_t <= 0:
		think_t = 0.3
		_think()
	if target and not is_instance_valid(target): target = null
	_viser_armes(dt)
	_bouger(dt)
	_pose(dt)

func _process(_dt: float) -> void:
	var e := 0.0
	if alive: e = [1.6, 3.2, 5.5][etat] * (0.85 + 0.15 * sin(t * [2.0, 7.0, 0.0][etat]))
	if hurt_t > 0: e = 11.0
	mat.set_shader_parameter("lueur_e", e)
