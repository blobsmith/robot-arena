class_name MissionBase
extends MissionStation
# Mission 4 : la base ennemie, creusée dans un astéroïde (BaseEnnemie). Le joueur s y pose en chasseur.
#   1. aire     : nettoyer la dalle d atterrissage
#   2. mine     : détruire les trois relais qui nourrissent la barrière
#   3. galerie  : un Bastion garde le carrefour
#   4. arène    : le boss, 9 m
#   5. fuite    : tout va sauter ; rejoindre le chasseur avant la fin du compte à rebours
# On réapparaît au dernier passage. Elle reprend les outils de MissionStation (voile, robots, repères).

enum {B_ARRIVEE, B_AIRE, B_GALERIE, B_MINE, B_CARREFOUR, B_ARENE, B_ENTREE, B_BOSS, B_CHUTE, B_FUITE, B_FIN}
const PLACES_AIRE := [["soldat", -10.0, -5.0], ["eclaireur", 7.0, -9.0], ["commando", 13.0, 1.0], ["soldat", -13.0, 1.0], ["tireur", 2.0, -15.0]]
const PLACES_G1 := [["eclaireur", -11.0, -50.0], ["soldat", -6.0, -70.0]]
const PLACES_MINE := [["soldat", -13.0, -108.0], ["r07", 14.0, -108.0], ["tireur", 30.0, -112.0], ["commando", 10.0, -150.0], ["soldat", 27.0, -147.0]]
const VAGUES_MINE := [["soldat", "eclaireur"], ["commando", "soldat", "eclaireur"], ["fleau", "r07"]]
const VAGUES_BOSS := [[], [], ["soldat", "eclaireur"], ["commando", "fleau", "eclaireur"]]
const PLACES_FUITE := [["soldat", -54.0, -3.0, -212.0], ["eclaireur", 24.0, 0.2, -112.0], ["commando", -8.0, 0.2, -108.0], ["soldat", 5.0, 0.2, -88.0]]
const DELAI := [100.0, 90.0, 75.0]
const POSE := Vector3(0, 2.05, 11.0)          # le chasseur posé
const MARCHE := Vector3(-6.5, 0.45, 8.0)      # où le robot atterrit
const VOL_BAS := 7.2                          # hauteur du chasseur (au-dessus de la dalle) quand son rayon travaille
const SOL := 0.27                             # dessus de la dalle
const T_RAYON := 3.7                          # arrivée : le rayon s allume,
const T_DEPOSE := [4.8, 6.9]                  # le robot descend,
const T_POSE := 9.8                           # le chasseur se range et se pose
const T_MONTE := 2.7                          # départ : le rayon remonte le robot
const SOLEIL_B := Vector3(0.30, 0.42, 1.0)
const NOM_BOSS := "Goliath"

var base: BaseEnnemie
var rayon: Rayon
var _pris := Vector3.ZERO
var chasseur: Node3D
var relais: Array[Relais] = []
var barriere: StaticBody3D
var champ: MeshInstance3D
var boss: Boss = null
var reste := 0.0                 # secondes avant l explosion
var _t := 0.0
var _boum_t := 0.0
var _lieu := ""
var _soleil_l: DirectionalLight3D
var _feux: Array[MeshInstance3D] = []
var _lueur: OmniLight3D
var _alarme_t := 0.0
var _tremble := 0.0
var _coque: MeshInstance3D       # l astéroïde vu de dehors
var _anneaux: Array[MeshInstance3D] = []

func _ready() -> void:
	_box_t = 0.0
	etape = B_ARRIVEE
	var layer := CanvasLayer.new()
	layer.layer = 5
	add_child(layer)
	keypad = Keypad.new()
	layer.add_child(keypad)
	voile = Voile.new()
	layer.add_child(voile)
	base = BaseEnnemie.new()
	add_child(base)
	_dehors()
	base.ambiance(env)
	base.navigation()
	for i in 3:
		var r := Relais.new()
		r.position = BaseSalle.RELAIS[i]
		add_child(r)
		r.casse.connect(_relais_casse)
		relais.append(r)
	_barriere()
	_chasseur()
	took = true
	reprise = MARCHE
	_reprise_yaw = PI      # vers le fond de la grotte
	Fx.poussiere = 0.30
	_atterrit_debut()
	for a in OS.get_cmdline_user_args():      # pour les essais : commencer plus loin
		if a.begins_with("--lieu="): _depart.call_deferred(clampi(int(a.trim_prefix("--lieu=")), 1, 4))

func _exit_tree() -> void: Fx.poussiere = 1.0

func _depart(l: int) -> void:
	_t = 99.0
	_atterrit(0.0)
	for b in ennemis: b.queue_free()
	ennemis.clear()
	var p := [Vector3.ZERO, Vector3(7, 0.3, -101), Vector3(16, -0.5, -160), Vector3(12, -2.6, -224), Vector3(0, -3.7, -262)][l] as Vector3
	if l >= 2:
		for r in relais: r.hurt(9999, null)
		for b in ennemis: b.queue_free()
		ennemis.clear()
		_eteint_barriere()
	if l >= 3: _ouvre_arene()
	if l == 1: _va(B_GALERIE)
	if l == 4:
		_boss_pret()
		boss.actif = true
		boss._meurt()
		_va(B_CHUTE)
	player.global_position = p
	reprise = p
	player.yaw = PI

func _va(e: int) -> void:
	etape = e
	_t = 0.0

# ------------------------------------------------------------ le vide au bout de la grotte
func _dehors() -> void:
	_sun_dir = SOLEIL_B.normalized()
	_soleil_l = get_tree().get_first_node_in_group("soleil") as DirectionalLight3D
	_soleil_l.look_at_from_position(_sun_dir, Vector3.ZERO, Vector3.UP)
	_soleil_l.light_energy = 2.6
	_soleil_l.light_color = Color("fff6ea")
	geante = Geante.new()
	add_child(geante)
	geante.placer(Vector3(-0.32, 0.16, 1.0), _sun_dir, -0.30, 5600.0, Vector3(0, 0, -400), 900.0)
	var sky := Sky.new()
	var skm := ShaderMaterial.new()
	skm.shader = load("res://shaders/stars.gdshader")
	skm.set_shader_parameter("soleil", _sun_dir)
	skm.set_shader_parameter("bruit", BuildingSkin._noise)
	sky.sky_material = skm
	env.sky = sky
	env.background_mode = Environment.BG_SKY
	ChampAsteroides.new().free()      # prépare la matière des rochers
	_coque = _rocher(2, 330.0, Vector3(0, 10, -285))
	_coque.visible = false

func _rocher(k: int, t: float, p: Vector3) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = ChampAsteroides.maille(k, 200 if t > 200.0 else 26)
	mi.material_override = ChampAsteroides._mat
	mi.scale = Vector3.ONE * t
	mi.position = p
	add_child(mi)
	return mi

func _barriere() -> void:
	barriere = StaticBody3D.new()
	barriere.collision_layer = 1
	barriere.transform = BaseSalle._repere(BaseSalle.BARRIERE + Vector3.UP * 2.7, Vector3(0.55, 0, -0.83))
	var cs := CollisionShape3D.new()
	var bx := BoxShape3D.new()
	bx.size = Vector3(11, 11, 0.6)
	cs.shape = bx
	barriere.add_child(cs)
	champ = MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(10.6, 10.6)
	champ.mesh = q
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/barriere.gdshader")
	champ.material_override = m
	champ.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	barriere.add_child(champ)
	var o := OmniLight3D.new()
	o.light_color = Color("ff6a22")
	o.light_energy = 6.0
	o.omni_range = 14.0
	o.position.z = 1.5
	barriere.add_child(o)
	add_child(barriere)

func _eteint_barriere() -> void:
	if not is_instance_valid(barriere) or barriere.collision_layer == 0: return
	barriere.collision_layer = 0
	Sfx.at("refus", barriere.global_position, 6.0, 0.4, 40.0)
	var tw := create_tween()
	tw.tween_method(func(v: float) -> void: (champ.material_override as ShaderMaterial).set_shader_parameter("force", v), 1.0, 0.0, 0.9)
	tw.tween_callback(barriere.queue_free)

# ------------------------------------------------------------ le chasseur du joueur
func _chasseur() -> void:
	chasseur = Node3D.new()
	add_child(chasseur)
	for g: String in ["nous_coque", "nous_verriere"]:
		var mi := MeshInstance3D.new()
		mi.mesh = ChasseurModele.maillage(g)
		if g == "nous_verriere": mi.name = "Verriere"
		chasseur.add_child(mi)
		_feux.append(mi)
	_lueur = OmniLight3D.new()
	_lueur.light_color = Color(0.4, 0.65, 1.0)
	_lueur.omni_range = 26.0
	_lueur.position = Vector3(0, 0.5, 9.0)
	chasseur.add_child(_lueur)
	# quatre jets vers le bas pendant qu il se pose
	for i in 4:
		var c := ChasseurModele.petit_jet()
		c.position = Vector3(1.9 * (1 if i % 2 else -1), -0.85, -1.2 if i < 2 else 4.0)
		chasseur.add_child(c)
		_anneaux.append(c)
	# train d atterrissage, posé sur la dalle avec le chasseur
	var tr := BaseSalle.new("train")
	chasseur.add_child(tr)
	# pour ne pas passer au travers
	var st := ChasseurModele.solide()
	for p: Vector3 in [Vector3(0, -1.2, -4.6), Vector3(-1.9, -1.2, 2.9), Vector3(1.9, -1.2, 2.9)]:      # jambes du train
		var cs := CollisionShape3D.new()
		var cy := CylinderShape3D.new()
		cy.radius = 0.36
		cy.height = 1.1
		cs.shape = cy
		cs.position = p
		st.add_child(cs)
	chasseur.add_child(st)
	rayon = Rayon.du_chasseur(VOL_BAS)
	chasseur.add_child(rayon)
	_moteur(1.0)

func _moteur(k: float) -> void:
	ChasseurModele.feux(_feux[0], k > 0.02)
	_lueur.light_energy = 14.0 * k
	for c in _anneaux: c.visible = k > 0.02

# ------------------------------------------------------------ arrivée
func _atterrit_debut() -> void:
	player.frozen = true
	player.visible = false
	player.set_physics_process(false)
	player.global_position = MARCHE
	cam = Camera3D.new()
	cam.far = 12000.0
	cam.fov = 58.0
	add_child(cam)
	cam.make_current()
	voile.vers(0.0, 1.4)
	voile.lieu("Base ennemie", "Un astéroïde creusé de galeries. Trouve le chef des robots rouges.")
	var s := Sfx.attach("propulseur", chasseur, 2.0, 30.0)
	if s: s.name = "Son"
	_atterrit(0.0)

func _vol_arrivee(t: float) -> Transform3D:      # du vide jusqu à la dalle
	var u := clampf(t / 3.9, 0.0, 1.0)
	var v := 1.0 - pow(1.0 - u, 2.4)
	var haut := SOL + VOL_BAS
	var p := Vector3(16.0, 24.0, 250.0).lerp(Vector3(MARCHE.x, haut, MARCHE.z - 0.4), v)
	# robot déposé : il glisse vers sa place, puis descend
	var cote := smoothstep(0.0, 1.0, (t - T_DEPOSE[1] - 0.3) / 1.6)
	var bas := smoothstep(0.0, 1.0, (t - T_DEPOSE[1] - 1.3) / (T_POSE - T_DEPOSE[1] - 1.3))
	p.x = lerpf(p.x, POSE.x, cote)
	p.z = lerpf(p.z, POSE.z, cote)
	p.y = lerpf(p.y, POSE.y, bas)
	return Transform3D(Basis.from_euler(Vector3(0.10 * (1.0 - u) + 0.07 * sin(PI * u), 0.0, 0.16 * sin(PI * u))), p)

func _atterrit(dt: float) -> void:
	var avant := _t
	_t += dt
	chasseur.transform = _vol_arrivee(_t)
	var pres := smoothstep(0.0, 1.0, (_t - 2.6) / 1.2) * (1.0 - smoothstep(T_POSE - 0.2, T_POSE + 0.5, _t))
	for c in _anneaux: c.scale = Vector3(1, 0.4 + pres * randf_range(1.3, 1.7), 1)
	if avant < T_POSE and _t >= T_POSE:
		Sfx.at("amarrage", POSE, 4.0, 0.7, 30.0)
		for i in 3: Fx.dust(Vector3(-2 + i * 2, 0.3, 8 + i * 3))
		_moteur(0.0)
		if chasseur.has_node("Son"): chasseur.get_node("Son").queue_free()
	if avant < T_RAYON and _t >= T_RAYON:
		rayon.sens(-1.0)
		rayon.allumer(true)
	if avant < T_DEPOSE[1] + 0.1 and _t >= T_DEPOSE[1] + 0.1: rayon.allumer(false)
	if avant < T_DEPOSE[0] and _t >= T_DEPOSE[0]: Sfx.at("rayon", MARCHE + Vector3.UP * 2.0, 2.0, 0.9, 16.0)
	# le robot descend dans la lumière et se pose
	var u := clampf((_t - T_DEPOSE[0]) / (T_DEPOSE[1] - T_DEPOSE[0]), 0.0, 1.0)
	u = 1.0 - lerpf(u, smoothstep(0.0, 1.0, u), 0.75)
	if _t >= T_DEPOSE[0]: _dans_rayon(u, _t if u > 0.0 else 0.0, MARCHE)
	player.yaw = PI + u * 1.6
	if _t < T_RAYON - 0.3:      # il arrive du vide
		cam.fov = 58.0
		cam.global_position = Vector3(-14.5 + _t * 0.4, 2.2, -8.5 + _t * 0.5)
		cam.look_at(chasseur.position)
	else:      # le rayon, puis le chasseur qui se range derrière le robot
		var w := smoothstep(0.0, 1.0, (_t - T_DEPOSE[1]) / 2.4)
		cam.global_position = Vector3(-13.6, 1.7, 0.4).lerp(Vector3(-12.4, 2.5, -2.6), w)
		cam.look_at(Vector3(-6.0, 4.1, 8.0).lerp(Vector3(-2.2, 2.2, 9.6), w))
	voile.passer = true
	if _t < T_POSE + 0.7 and not (_t > 0.6 and Input.is_action_just_pressed("jump")): return
	rayon.allumer(false, true)
	_dans_rayon(0.0, 0.0, MARCHE)
	chasseur.transform = Transform3D(Basis.IDENTITY, POSE)
	_moteur(0.0)
	if chasseur.has_node("Son"): chasseur.get_node("Son").queue_free()
	player.porte = false
	player.global_position = MARCHE
	player.yaw = PI
	_aux_commandes()
	_va(B_AIRE)
	for e: Array in PLACES_AIRE: _robot(e[0], Vector3(e[1], 0.4, e[2]), 11.0)
	announce("Nettoie l’aire d’atterrissage")

# robot porté par le rayon : u = 0 au sol, 1 dans le ventre du chasseur (coque mince : il fond dans la lumière en arrivant)
func _dans_rayon(u: float, t: float, sol: Vector3) -> void:
	var libre := smoothstep(0.0, 0.12, u)
	var y := rayon.loge * u
	var p := sol + Vector3(sin(t * 1.3) * 0.10 * libre, y + sin(t * 2.1) * 0.06 * libre * (1.0 - u), cos(t * 1.1) * 0.08 * libre)
	player.global_position = p
	player.porte = u > 0.0
	player.air_t = t if u > 0.0 else 0.0
	player.spd = 0.0
	player.velocity = Vector3.ZERO
	player.visible = u < 0.985
	player.reduit = rayon.fond(y, player.height) if u > 0.0 else 1.0

func _aux_commandes() -> void:
	player.reduit = 1.0
	player.visible = true
	player.set_physics_process(true)
	player.cam.make_current()
	if is_instance_valid(cam): cam.queue_free()
	voile.passer = false
	voile.vers(0.0, 0.3)
	if hud_layer: hud_layer.visible = true
	get_tree().create_timer(0.2, false).timeout.connect(func() -> void: player.frozen = false)

# ------------------------------------------------------------ déroulement
func _process(dt: float) -> void:
	var vue := get_viewport().get_camera_3d()
	if vue and etape != B_FIN:
		base.montre(vue.global_position)
		var l := base.lieu(vue.global_position)
		base.reflets(vue.global_position)
		if l != _lieu:
			_lieu = l
			_soleil_l.visible = l == "aire"
	_secoue(dt)
	if etape == B_ARRIVEE:
		_atterrit(dt)
		return
	_t += dt
	if etape == B_ENTREE:
		_entre_boss(dt)
		return
	if etape == B_FIN:
		_envol(dt)
		return
	_box_t += dt
	ennemis = ennemis.filter(func(b: Variant) -> bool: return is_instance_valid(b) and (b as Bot).alive)
	for n in get_tree().get_nodes_in_group("fighters"):
		var f := n as Fighter
		f.has_box = false
		if f.alive and (f.global_position.y < -16.0 or f.global_position.z > 62.0):
			f.last_cause = "vide"
			f.sh = 0
			f.damage(9999, null, false)
	prompt = ""
	_use = ""
	var pp := player.global_position
	match etape:
		B_AIRE:
			if ennemis.is_empty():
				_va(B_GALERIE)
				announce("L’aire est à toi : suis la galerie jusqu’à la mine")
				for e: Array in PLACES_G1: _robot(e[0], Vector3(e[1], 0.4, e[2]), 5.0)
		B_GALERIE:
			if pp.z < -97.0:
				_va(B_MINE)
				reprise = Vector3(7, 0.3, -100.5)
				voile.lieu("La mine", "Détruis les trois relais : ils nourrissent la barrière.")
				for e: Array in PLACES_MINE: _robot(e[0], Vector3(e[1], 0.4, e[2]), 9.0)
		B_MINE: _ferme_sortie()
		B_CARREFOUR: _ferme_sortie()
		B_ARENE:
			if pp.z < -246.0 and player.alive: _entree_debut()
		B_BOSS:
			if boss.phase >= 1 and base.ouvre > 0.0 and _t > 8.0 and not ennemis.any(func(b: Bot) -> bool: return b.global_position.z < -311.0) and pp.z > -309.0 and boss.global_position.z > -306.0:
				base.ouvre = maxf(0.0, base.ouvre - dt * 0.5)
		B_FUITE: _fuite(dt, pp)

func _secoue(dt: float) -> void:
	_tremble = maxf(0.0, _tremble - dt * 1.2)
	var s := _tremble + (boss.secousse if boss and is_instance_valid(boss) else 0.0)
	var c := get_viewport().get_camera_3d()
	if c == null: return
	c.h_offset = sin(_box_t * 61.0) * s * 0.16
	c.v_offset = sin(_box_t * 47.0 + 1.3) * s * 0.16

# --- la mine
func _relais_casse(_r: Relais) -> void:
	var n := _restants()
	_tremble = 0.6
	if etape == B_GALERIE or etape == B_AIRE: _va(B_MINE)
	if n > 0:
		announce("Relais détruit, il en reste %d. Des robots arrivent !" % n)
		_sortent(VAGUES_MINE[2 - n])
		return
	_eteint_barriere()
	_va(B_CARREFOUR)
	reprise = Vector3(13, 0.3, -154)
	announce("La barrière est tombée : un Bastion garde le carrefour")
	_sortent(VAGUES_MINE[2])
	var c := BaseEnnemie.CARREFOUR + Vector3.UP * 0.4
	_bastion(c, c, c + Vector3(0, 0, 14))
	for e: Array in [["commando", -5.0, -8.0], ["tireur", 5.0, 3.0]]: _robot(e[0], c + Vector3(e[1], 0.1, e[2]), 5.0)

func _restants() -> int:
	var n := 0
	for r in relais:
		if r.hp > 0: n += 1
	return n

func _sortent(l: Array) -> void:      # par la porte du fond de la mine
	var d := base.porte("sortie")
	d.set_open(true)
	for i in l.size():
		var b := _robot(l[i], d.global_transform * Vector3((i % 2) * 1.6 - 0.8, 0.3, -2.6 - i * 1.6), 9.0)
		b.yaw = d.global_rotation.y
		b.traque = player

func _ferme_sortie() -> void:
	if Engine.get_process_frames() % 20: return
	var d := base.porte("sortie")
	var c := d.global_transform * Vector3(0, 0, -4)
	if d.is_open and player.global_position.distance_to(c) > 7.0 and not ennemis.any(func(b: Bot) -> bool: return b.global_position.distance_to(c) < 7.0): d.set_open(false)

func _bastion_detruit(by: Fighter) -> void:
	get_parent().ui.add_feed("Tu as détruit le Bastion" if by == player else "Le Bastion a explosé")
	Sfx.ui("reussite", -2.0)
	if etape == B_CARREFOUR: _ouvre_arene()

func _ouvre_arene() -> void:
	_va(B_ARENE)
	base.porte("entree").set_open(true)
	reprise = BaseEnnemie.CARREFOUR + Vector3(-1, 0.5, 3)
	announce("La voie est libre : la grande porte s’ouvre au bout de la galerie")

# ------------------------------------------------------------ le boss
func _boss_pret() -> void:
	boss = Boss.new()
	boss.fname = NOM_BOSS
	boss.position = Vector3(0, BaseEnnemie.ARENE.y, -322.0)
	boss.centre = BaseEnnemie.ARENE
	boss.cible = player
	add_child(boss)
	boss.plante()
	for i in 2: RepairKit.spawn(get_parent(), BaseEnnemie.ARENE + Vector3(-31.0 + 62.0 * i, 0.6, 4.0))
	boss.vaincu.connect(_boss_vaincu)
	boss.phase_change.connect(func(n: int) -> void:
		base.ouvre = 1.0
		_t = 0.0
		announce("%s appelle des renforts !" % NOM_BOSS)
		var l: Array = VAGUES_BOSS[n]
		for i in l.size():
			var b := _robot(l[i], Vector3((i - (l.size() - 1) / 2.0) * 2.4, BaseEnnemie.ARENE.y + 0.4, -319.0 - i % 2), 12.0)
			b.yaw = 0.0
			b.traque = player)

func _entree_debut() -> void:
	_va(B_ENTREE)
	base.porte("entree").set_open(false)
	for b in ennemis: b.queue_free()
	ennemis.clear()
	_boss_pret()
	player.frozen = true
	player.velocity = Vector3.ZERO
	if hud_layer: hud_layer.visible = false
	cam = Camera3D.new()
	cam.fov = 60.0
	cam.far = 12000.0
	add_child(cam)
	cam.make_current()
	voile.passer = true
	Sfx.at("alarm", Vector3(0, 6, -312), 6.0, 0.5, 70.0)

func _entre_boss(dt: float) -> void:
	var avant := _t - dt
	base.ouvre = smoothstep(0.0, 1.0, (_t - 0.5) / 2.0)
	if avant < 0.5 and _t >= 0.5: Sfx.at("door", Vector3(0, 0, -314), 10.0, 0.4, 70.0)
	if avant < 1.6 and _t >= 1.6: boss.but = Vector3(0, BaseEnnemie.ARENE.y, -297.0)
	if avant < 8.4 and _t >= 8.4: boss._va(Boss.CRI)
	if avant < 5.0 and _t >= 5.0: voile.lieu(NOM_BOSS, "Vise les cheminées de ses épaules, puis le cœur.")
	var b := boss.global_position
	if _t < 4.6:
		cam.global_position = Vector3(-5.0 + _t * 0.5, -2.4, -303.5 + _t * 1.3)
		cam.look_at(Vector3(b.x, b.y + 5.6, b.z))
	else:
		var u := _t - 4.6
		cam.global_position = b + Vector3(5.0 - u * 0.5, 1.8 + u * 0.3, 9.6 + u * 0.35)
		cam.look_at(b + Vector3.UP * 5.3)
	if _t < 10.8 and not (_t > 0.6 and Input.is_action_just_pressed("jump")): return
	base.ouvre = 1.0
	boss.global_position = Vector3(0, BaseEnnemie.ARENE.y, -297.0)
	boss.but = Vector3.INF
	boss.cap_h = 0.0
	boss.v = Vector3.ZERO
	boss.plante()
	boss._va(Boss.REPOS)
	boss.actif = true
	reprise = Vector3(1.0, BaseEnnemie.ARENE.y + 0.4, -249.0)
	_aux_commandes()
	_va(B_BOSS)

func _boss_vaincu() -> void:
	_va(B_CHUTE)
	Sfx.ui("reussite", 0.0)
	for b in ennemis:      # leur chef est mort
		if b.alive: b.damage(9999, null, false)
	_tremble = 1.4
	get_tree().create_timer(2.4, false).timeout.connect(_debut_fuite)
	get_parent().ui.add_feed("Tu as vaincu %s" % NOM_BOSS)

# ------------------------------------------------------------ la fuite
func _debut_fuite() -> void:
	if etape >= B_FUITE: return
	_va(B_FUITE)
	reste = Settings.diff(DELAI)
	reprise = Vector3(-34.0, BaseEnnemie.ARENE.y + 0.5, -266.0)
	_reprise_yaw = -0.94
	base.alerte(true)
	env.fog_light_color = Color("7a2c14")
	base.porte("fuite").set_open(true)
	base.porte("sortie").set_open(true)
	for e: Array in PLACES_FUITE: _robot(e[0], Vector3(e[1], e[2] + 0.4, e[3]), 5.0)
	announce("La base va exploser : cours jusqu’au chasseur !")
	voile.lieu("La base va exploser", "Cours jusqu’au rayon bleu de ton chasseur, par la porte de gauche.")
	chasseur.transform = Transform3D(Basis.IDENTITY, Vector3(POSE.x, SOL + VOL_BAS, POSE.z))
	_moteur(1.0)
	rayon.sens(1.0)
	rayon.allumer(true, true)
	_alarme_t = 0.0

func _fuite(dt: float, pp: Vector3) -> void:
	reste -= dt
	_alarme_t -= dt
	if _alarme_t <= 0.0:
		_alarme_t = 2.6
		Sfx.ui("alarm", -7.0, 0.62)
	# le minerai monte dans le gouffre
	base.coulee = lerpf(BaseSalle.COULEE, -3.4, clampf(1.0 - reste / Settings.diff(DELAI), 0.0, 1.0))
	_boum_t -= dt
	if _boum_t <= 0.0:
		_boum_t = lerpf(0.7, 2.2, clampf(reste / 90.0, 0.0, 1.0)) * randf_range(0.7, 1.3)
		_boum(pp)
	if reste <= 0.0 and player.alive:
		reste = 0.0
		voile.noir = 1.0
		voile.vers(0.0, 2.5)
		Sfx.ui("explosion", 4.0, 0.5)
		player.last_cause = "base"
		player.sh = 0
		player.damage(9999, null, false)
		return
	if not player.alive: reste = maxf(reste, 0.0)
	chasseur.position.y = SOL + VOL_BAS + sin(_t * 1.7) * 0.08      # il flotte, moteurs en marche
	for c in _anneaux: c.scale = Vector3(1, randf_range(1.2, 1.6), 1)
	if player.alive and Vector2(pp.x - rayon.global_position.x, pp.z - rayon.global_position.z).length() < 1.7 and pp.y < SOL + 2.5: _embarque_chasseur()

# appelée quand le joueur repart : compte à rebours remis à zéro s il a sauté avec la base
func reparti() -> void:
	if etape == B_FUITE:
		reste = maxf(reste, Settings.diff(DELAI) if player.last_cause == "base" or reste < 45.0 else reste)
	if etape == B_BOSS and boss.alive: boss.hp = minf(boss.hp + boss.hp_max * 0.12, boss.hp_max * [0.0, 1.0, 0.66, 0.33][boss.phase])

func _boum(pp: Vector3) -> void:      # une explosion pas loin, jamais sur lui ; des pierres tombent de la voûte
	var a := randf() * TAU
	var o := pp + Vector3(sin(a), 0, cos(a)) * randf_range(7.0, 16.0) + Vector3.UP * randf_range(1.0, 4.0)
	var q := PhysicsRayQueryParameters3D.create(pp + Vector3.UP * 1.5, o, 1)
	var h := player.get_world_3d().direct_space_state.intersect_ray(q)
	if h: o = (h.position as Vector3).lerp(pp + Vector3.UP * 1.5, 0.08)
	if o.distance_to(pp) < 4.5: return
	Fx.explosion(o, randf_range(1.6, 2.8))
	Fx.debris(o, Color(0.3, 0.26, 0.23))
	Sfx.at("explosion", o, 2.0, randf_range(0.5, 0.75), 40.0)
	_tremble = maxf(_tremble, 0.7)

# ------------------------------------------------------------ départ : le chasseur sort, l astéroïde explose
const T_SORT := 2.2
const T_DEHORS := 5.2
const T_EXPLOSE := 8.0
var _morceaux: Array = []
var _boule: MeshInstance3D
var _choc: MeshInstance3D
var _flash: OmniLight3D
func _embarque_chasseur() -> void:
	_va(B_FIN)
	_t = -T_MONTE
	_pris = player.global_position
	player.frozen = true
	player.velocity = Vector3.ZERO
	player.set_physics_process(false)
	Sfx.at("rayon", _pris + Vector3.UP * 2.0, 2.0, 1.0, 16.0)
	for b in ennemis: b.queue_free()
	ennemis.clear()
	if hud_layer: hud_layer.visible = false
	cam = Camera3D.new()
	cam.far = 12000.0
	cam.fov = 62.0
	add_child(cam)
	cam.make_current()
	base.montre(Vector3(0, 5, 10))
	_soleil_l.visible = true
	chasseur.rotation = Vector3.ZERO
	_moteur(1.0)
	Sfx.attach("propulseur", chasseur, 4.0, 40.0)
	get_tree().call_group("musique", "couper", 5.0)
	voile.passer = true

func _envol(dt: float) -> void:
	var avant := _t - dt
	if _t < 0.0:      # le rayon emporte le robot
		var k := smoothstep(0.0, 0.5, _t + T_MONTE)
		var w := clampf((_t + T_MONTE - 0.35) / (T_MONTE - 0.55), 0.0, 1.0)
		w = lerpf(w * w, smoothstep(0.0, 1.0, w), 0.5)
		var s := Vector3(rayon.global_position.x, SOL + 0.03, rayon.global_position.z)
		_dans_rayon(w, _t + T_MONTE, _pris.lerp(s, k))
		player.yaw = lerp_angle(player.yaw, 0.35 + w * 1.5, 1.0 - exp(-dt * 3.0))
		cam.global_position = Vector3(-8.2, 1.7 + w * 0.5, 2.2)
		cam.look_at(Vector3(0, 2.6 + w * 2.2, 11.0))
		return
	if avant < 0.0:
		player.visible = false
		player.porte = false
		player.reduit = 1.0
		rayon.allumer(false)
	# il pivote vers la sortie et file
	var haut := smoothstep(0.0, 1.0, _t / 1.6)
	var u := maxf(0.0, _t - T_SORT)
	var p := Vector3(POSE.x, SOL + VOL_BAS, POSE.z + u * u * 13.0)
	p.y += maxf(0.0, p.z - 55.0) * 0.12
	chasseur.transform = Transform3D(Basis(Vector3.UP, PI * smoothstep(0.3, 2.3, _t)) * Basis(Vector3.RIGHT, 0.06 * haut), p)
	for c in _anneaux: c.scale = Vector3(1, 1.5 * (1.0 - smoothstep(2.0, 3.0, _t)) + 0.01, 1)
	if _t < T_DEHORS:
		cam.global_position = Vector3(-9.0, 3.6, -8.0 + _t * 0.6)
		cam.look_at(p + Vector3.UP * 0.5)
		_boum_t -= dt
		if _boum_t <= 0.0:
			_boum_t = 0.4
			_boum(Vector3(0, 2, 2))
	if avant < T_DEHORS and _t >= T_DEHORS:
		base.visible = false
		for r in relais: r.visible = false
		if boss: boss.visible = false
		env.fog_enabled = false
		env.ambient_light_energy = 0.12
		_coque.visible = true
	if _t >= T_DEHORS:
		var w := _t - T_DEHORS
		var q := Vector3(-70.0 - w * 34.0, 60.0 + w * 10.0, 620.0 + w * 95.0)      # il s éloigne vers nous
		chasseur.transform = Transform3D(Basis.looking_at(Vector3(-0.34, 0.1, 0.95), Vector3.UP) * Basis(Vector3.BACK, 0.25 * sin(w * 0.8)), q)
		cam.global_position = q + Vector3(15.0 - w * 0.6, 5.0, 27.0 + w * 0.8)
		cam.look_at(q.lerp(_coque.position, 0.10 + 0.05 * minf(w, 3.0)))
	if avant < T_EXPLOSE and _t >= T_EXPLOSE: _explose()
	if _t >= T_EXPLOSE: _eclats(dt, _t - T_EXPLOSE)
	if avant < 15.0 and _t >= 15.0: voile.vers(1.0, 1.4)
	if (avant < 16.6 and _t >= 16.6) or (_t > 0.8 and Input.is_action_just_pressed("jump") and _t < 15.0):
		_t = 20.0
		fini.emit()

func _explose() -> void:
	Sfx.ui("explosion", 8.0, 0.36)
	Sfx.ui("meteor", 4.0, 0.4)
	_tremble = 2.0
	_coque.visible = false
	var g := RandomNumberGenerator.new()
	g.seed = 5
	for i in 90:
		var d := Vector3(g.randfn(), g.randfn() * 0.8, g.randfn()).normalized()
		var t := 14.0 + 85.0 * pow(g.randf(), 3.0)
		var m := _rocher(i % 5, t, _coque.position + d * g.randf_range(60.0, 240.0))
		_morceaux.append([m, d * g.randf_range(26.0, 120.0) * (40.0 / (t + 20.0) + 0.5), Vector3(g.randfn(), g.randfn(), g.randfn()).normalized(), g.randf_range(0.2, 1.6)])
	_boule = _sphere(Color(1.0, 0.42, 0.12))
	_choc = MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 0.965
	tm.outer_radius = 1.0
	tm.rings = 96
	_choc.mesh = tm
	_choc.material_override = Boss._lueur(Color(1.0, 0.6, 0.35), 0.8)
	_choc.position = _coque.position
	_choc.rotation = Vector3(0.35, 0, 0.2)
	add_child(_choc)
	_flash = OmniLight3D.new()
	_flash.light_color = Color(1.0, 0.6, 0.3)
	_flash.omni_range = 1500.0
	_flash.omni_attenuation = 0.6
	_flash.position = _coque.position
	add_child(_flash)
	for i in 14:
		var d := Vector3(g.randfn(), g.randfn(), g.randfn()).normalized()
		get_tree().create_timer(g.randf() * 0.8, false).timeout.connect(func() -> void: Fx.explosion(_coque.position + d * 190.0, 60.0))

func _sphere(c: Color) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var s := SphereMesh.new()
	s.radius = 1.0
	s.height = 2.0
	mi.mesh = s
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/souffle.gdshader")
	m.set_shader_parameter("couleur", c)
	m.set_shader_parameter("bruit", BuildingSkin._noise)
	mi.material_override = m
	mi.position = _coque.position
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	return mi

func _eclats(dt: float, w: float) -> void:
	for e: Array in _morceaux:
		var m: MeshInstance3D = e[0]
		m.position += (e[1] as Vector3) * dt
		m.rotate(e[2], (e[3] as float) * dt)
	_boule.scale = Vector3.ONE * (120.0 + 330.0 * (1.0 - exp(-w * 2.2)) + w * 14.0)
	(_boule.material_override as ShaderMaterial).set_shader_parameter("age", w)
	_choc.scale = Vector3(1, 0.25, 1) * (100.0 + w * 420.0)
	(_choc.material_override as StandardMaterial3D).albedo_color.a = 0.8 * maxf(0.0, 1.0 - w / 2.6)
	_flash.light_energy = 60.0 * exp(-w * 1.1)

# ------------------------------------------------------------ pour le HUD
func use() -> void: pass

func objectives() -> Array:
	var r := " : %d robots" % ennemis.size() if ennemis.size() > 1 else (" : 1 robot" if ennemis.size() else "")
	if etape >= B_CHUTE or (boss and not boss.alive): return [["Vaincre %s" % NOM_BOSS, true], ["Rejoindre le chasseur", false]]
	if etape <= B_GALERIE: return [["Nettoyer l’aire d’atterrissage" + (r if etape == B_AIRE else ""), etape > B_AIRE], ["Suivre la galerie jusqu’à la mine", false]]
	return [
		["Détruire les relais : %d sur 3" % (3 - _restants()), etape > B_MINE],
		["Détruire le Bastion du carrefour", etape > B_CARREFOUR],
		["Entrer dans la grande salle", etape > B_ARENE],
		["Vaincre %s" % NOM_BOSS, false]]

func waypoints() -> Array:
	var w := []
	match etape:
		B_AIRE: _robots_restants(w)
		B_GALERIE: w.append([_vers_ici([Vector3(-11, 1.5, -46), Vector3(-7, 1.5, -72), Vector3(7, 1.5, -100)]), Ui.ORANGE, "Mine"])
		B_MINE:
			for r in relais:
				if r.hp > 0: w.append([r.position + Vector3.UP * 2.6, Ui.ORANGE, "Relais"])
		B_CARREFOUR:
			if bastion and is_instance_valid(bastion) and bastion.alive: w.append([bastion.global_position + Vector3.UP * 2.0, Ui.ROUGE, "Bastion"])
		B_ARENE: w.append([_vers_ici([Vector3(28, 0, -198), Vector3(16, -1.5, -217), Vector3(9.2, -1.5, -229)]), Ui.ORANGE, "Grande salle"])
		B_BOSS:
			if boss.alive and boss.phase == 1 and boss.cd_refroid[0] > 0.0 and boss.cd_refroid[1] > 0.0:
				for c in boss.chem: w.append([c.global_position + Vector3.UP * 0.8, Ui.ROUGE, ""])
		B_FUITE: w.append([_vers_ici([Vector3(-49, -2, -255), Vector3(-56, -1.5, -218), Vector3(-46, 0, -188), Vector3(-26, 1.5, -158), Vector3(-8, 1.5, -139), Vector3(-6, 1.5, -118), Vector3(7, 1.5, -102), Vector3(-6, 1.5, -72), Vector3(-12, 1.5, -46), Vector3(-1, 1.5, -20), POSE]), Ui.ORANGE, "Chasseur"])
	return w

var _etap := 0
var _etap_e := -1
func _vers_ici(l: Array) -> Vector3:      # le prochain point du chemin : les galeries tournent, on guide de proche en proche
	if _etap_e != etape:
		_etap_e = etape
		_etap = 0
	var pp := player.global_position
	for i in range(_etap, l.size()):
		if Vector2(pp.x - l[i].x, pp.z - l[i].z).length() < 11.0 and i < l.size() - 1: _etap = i + 1
	return l[_etap]
