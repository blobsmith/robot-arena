class_name VolCroiseur
extends Node3D
# Le combat contre le croiseur Ravager, à la place de la troisième vague.
#   ARRIVE  il vient barrer la route
#   ENTIER  un bouclier couvre la coque ; seuls les deux générateurs (les boules rouges) dépassent
#   SEPARE  bouclier tombé : alarme, le joint s ouvre dans les éclairs, le vaisseau se sépare en deux modules
#   DEUX    l avant charge avec sa gueule et ses tourelles, l arrière reste en retrait et lance des chasseurs
#           points faibles : le joint ouvert à l arrière du module avant, les quatre réacteurs du module arrière
#   FINI    les deux sont détruits
# La coque est solide : on la heurte, elle arrête les tirs et cache ce qui est derrière.

enum { ARRIVE, ENTIER, SEPARE, DEUX, FINI }
const COUCHE := 1 << 9
const BALLE := 400.0
const PV := {"generateur": 520.0, "tourelle": 120.0, "joint": 540.0, "reacteur": 170.0}
const DUR := [0.75, 1.0, 1.25]              # vie des pièces selon la difficulté
const CHASSEURS := [2, 3, 5]                # chasseurs que le hangar peut lancer en tout
const ENSEMBLE := [1, 2, 2]                 # … et en même temps
const OFFERT := [13.0, 11.0, 9.0]           # secondes où le module avant nous tourne le dos après une charge
const JOINT := Vector3(0, 2.75, 1.6)
const GUEULE := Vector3(0, 0.0, -100.0)
const MILIEU_AV := Vector3(0, 0, -62)       # centre de chaque module, dans son repère
const MILIEU_AR := Vector3(0, 2, 58)
const ROUGE := Color(1.0, 0.16, 0.04)

var vol: Vol
var modele := CroiseurModele.new()
var etat := ARRIVE
var cibles: Array[CroiseurCible] = []
var avant_vivant := true
var arriere_vivant := true
var _t := 0.0
var _but := Transform3D.IDENTITY
var _depart := Vector3.ZERO
var _tour_de := []                          # par tourelle : [lacet, hausse, attente, coups restants, ligne de tir libre, prochain contrôle]
var _boucliers: ShaderMaterial
var _impacts: Array[Vector4] = []
var _n_imp := 0
var _flammes_ar: Array[MeshInstance3D] = []
var _flammes_av: Array[MeshInstance3D] = []
var _eclairs := MeshInstance3D.new()
var _t_ecl := 0.0
var _lums: Array[OmniLight3D] = []
var _sol := {}                              # module -> StaticBody3D
var _vit := {}                              # module -> vitesse mesurée
var _avpos := {}
# module avant
var _av_vel := 0.0
var _av_mode := "charge"
var _av_t := 0.0
var _g_t := 4.0                             # gueule : attente, puis charge, puis salve
var _g_n := 0
var _g_charge := 0.0
# module arrière
var _h_t := 5.0
var _h_n := 0
var _agonie := {}                           # module -> secondes depuis le coup fatal
static var _formes := {}
static var _mats_e := {}

static func forme_dure(n: String) -> Shape3D:
	if not _formes.has(n):
		var s := CroiseurModele.forme(n).mesh.create_trimesh_shape()
		s.backface_collision = true
		_formes[n] = s
	return _formes[n]

# le modèle entier et ses débris, minuscules devant la caméra pendant quelques images : la carte graphique prépare tout
# au chargement au lieu de figer l image à la première explosion
static func rodage(v: Vol) -> void:
	var r := Node3D.new()
	v.add_child(r)
	var m := CroiseurModele.new()
	r.add_child(m)
	var ov := ShaderMaterial.new()
	ov.shader = load("res://shaders/croiseur_bouclier.gdshader")
	for k: Node3D in [m.avant, m.arriere]:
		var s := k.get_child(0) as MeshInstance3D
		var g := MeshInstance3D.new()
		g.mesh = s.mesh
		for i in g.mesh.get_surface_count():
			var nm: String = g.mesh.surface_get_material(i).resource_name
			g.set_surface_override_material(i, _debris_mat(nm if nm in ["coque", "meca", "acier", "sol", "rouge"] else "noir"))
		g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		r.add_child(g)
		s.material_overlay = ov
	for i in 8:
		var c := v.get_viewport().get_camera_3d()
		if c: r.global_transform = c.global_transform * Transform3D(Basis.from_scale(Vector3.ONE * 0.0004), Vector3(0, 0, -1.2))
		await v.get_tree().process_frame
		if not is_instance_valid(v): return
	r.queue_free()

# préparé pendant le chargement, pour ne rien figer en plein vol
static func prepare() -> void:
	for n: String in ["avant", "arriere", "generateur"]: forme_dure(n)
	for n: String in ["coque", "meca", "acier", "noir", "sol", "rouge"]: _debris_mat(n)

func _init(v: Vol) -> void: vol = v

func _ready() -> void:
	add_child(modele)
	add_child(_eclairs)
	_eclairs.mesh = ImmediateMesh.new()
	_eclairs.top_level = true
	_eclairs.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_eclairs.custom_aabb = AABB(Vector3.ONE * -20000, Vector3.ONE * 40000)
	var em := ShaderMaterial.new()
	em.shader = load("res://shaders/eclair_vol.gdshader")
	_eclairs.material_override = em
	for i in 2:
		var o := OmniLight3D.new()
		o.light_color = Color(1.0, 0.14, 0.06)
		o.omni_range = 60.0
		o.light_energy = 0.0
		o.position.z = 3.0
		add_child(o)
		_lums.append(o)
	# ---- coque solide
	for m: Node3D in [modele.avant, modele.arriere]:
		var b := StaticBody3D.new()
		b.collision_layer = COUCHE
		b.collision_mask = 0
		_solide(b, forme_dure("avant" if m == modele.avant else "arriere"), Transform3D.IDENTITY)
		m.add_child(b)
		_sol[m] = b
		_vit[m] = Vector3.ZERO
	for g in modele.generateurs: _solide(_sol[modele.avant], forme_dure("generateur"), Transform3D(Basis.from_scale(Vector3(signf(g.scale.x), 1, 1)), Vector3.ZERO))
	for i in CroiseurModele.TOURELLES.size():
		var n := modele.tourelles[i]
		var sp := SphereShape3D.new()
		sp.radius = 4.6 * CroiseurModele.TOURELLES[i][2]
		_solide(_sol[n.get_parent()], sp, Transform3D(Basis.IDENTITY, n.transform * Vector3(0, 3.0, 0)))
		_tour_de.append([0.0, 0.0, 2.0 + i * 0.7, 0, false, 0.0])
	# ---- bouclier
	_boucliers = ShaderMaterial.new()
	_boucliers.shader = load("res://shaders/croiseur_bouclier.gdshader")
	_boucliers.set_shader_parameter("bruit", BuildingSkin._noise)
	for i in 8: _impacts.append(Vector4(0, 0, 0, -1))
	_boucliers.set_shader_parameter("impacts", _impacts)
	for m: Node3D in [modele.avant, modele.arriere]: (m.get_child(0) as MeshInstance3D).material_overlay = _boucliers
	# ---- flammes
	for p: Vector3 in CroiseurModele.REACTEURS: _flammes_ar.append(_flamme(modele.arriere, p - Vector3(0, 0, 4.5), 3.7, 5.5))
	for s: float in [1.0, -1.0]:
		for p: Vector3 in [Vector3(15.2, 6.1, 1.0), Vector3(16.8, -8.2, 1.0)]: _flammes_av.append(_flamme(modele.avant, p * Vector3(s, 1, 1), 1.7, 3.2))
	for f in _flammes_av: f.visible = false
	# ---- place : au-dessus du champ, en travers de la route
	var j := vol.joueur.global_position
	var v := Vector3(Vol.MILIEU.x - j.x, 0, Vol.MILIEU.z - j.z)
	if v.length() < 50.0: v = Vector3(vol.joueur.avant().x, 0, vol.joueur.avant().z)
	var p := Vector3(j.x, 0, j.z) + v.normalized() * 750.0
	var ec := Vector3(p.x - Vol.MILIEU.x, 0, p.z - Vol.MILIEU.z).limit_length(1500.0)
	p = Vector3(Vol.MILIEU.x + ec.x, 1060.0, Vol.MILIEU.z + ec.z)
	for i in 12:
		if vol.champ.autour(p, 300.0).is_empty(): break
		p.y += 50.0
	var nez := (Vector3(j.x, p.y, j.z) - p).normalized().cross(Vector3.UP)
	_but = Transform3D(Basis.looking_at(nez), p)
	_depart = p - nez * 2300.0
	modele.global_transform = Transform3D(_but.basis, _depart)
	for m: Node3D in [modele.avant, modele.arriere]: _avpos[m] = m.global_position
	var bruit := Sfx.attach("croiseur_moteur", modele.arriere, 4.0, 190.0)
	bruit.max_distance = 1500.0
	bruit.position = Vector3(0, 0, 90)
	var d: float = Settings.diff(DUR)
	for i in 2: _cible("generateur", modele.avant, Vector3(19.0 * (1 - 2 * i), 0, -12.73), Vector3(1 - 2 * i, 0.12, 0), d, 12.6, i, modele.generateurs[i])

func _solide(b: StaticBody3D, s: Shape3D, t: Transform3D) -> void:
	var c := CollisionShape3D.new()
	c.shape = s
	c.transform = t
	b.add_child(c)

func _flamme(m: Node3D, p: Vector3, r: float, l: float) -> MeshInstance3D:
	var f := MeshInstance3D.new()
	f.mesh = Endgame._jet_mesh()
	var mt := ShaderMaterial.new()
	mt.shader = load("res://shaders/poussee.gdshader")
	mt.set_shader_parameter("couleur", Color(1.0, 0.13, 0.04))
	mt.set_shader_parameter("bruit", BuildingSkin._noise)
	mt.set_shader_parameter("r0", r)
	f.material_override = mt
	f.rotation.x = -PI / 2
	f.scale = Vector3(1, l, 1)
	f.position = p
	f.custom_aabb = AABB(Vector3(-6, -11, -6), Vector3(12, 11.5, 12))
	f.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	m.add_child(f)
	return f

func _cible(s: String, m: Node3D, p: Vector3, d: Vector3, dur: float, r: float, n: int, piece: GeometryInstance3D = null) -> CroiseurCible:
	var c := CroiseurCible.new(self, s, m, p, d, float(PV[s]) * dur, r, n)
	c.piece = piece
	c.detruit.connect(_perdue)
	vol.add_child(c)
	c.suis(0.0)
	cibles.append(c)
	vol.ennemis.append(c)
	return c

# ------------------------------------------------------------ collisions
func _espace() -> PhysicsDirectSpaceState3D: return get_world_3d().direct_space_state

func _pres(p: Vector3, r: float) -> bool:
	return etat < FINI and (p.distance_to(modele.avant.global_transform * MILIEU_AV) < 78.0 + r or p.distance_to(modele.arriere.global_transform * MILIEU_AR) < 80.0 + r)

# premier point de coque entre a et z, ou rien
func rayon(a: Vector3, z: Vector3) -> Dictionary:
	if etat == FINI: return {}
	var q := PhysicsRayQueryParameters3D.create(a, z, COUCHE)
	return _espace().intersect_ray(q)

# rien ne cache-t-il ce point ? « marge » : ce qui touche la pièce elle-même ne compte pas
func degage(de: Vector3, p: Vector3, marge: float) -> bool:
	var r := rayon(de, p)
	return r.is_empty() or (r.position as Vector3).distance_to(p) < marge

# tir qui arrive sur la coque
func arrete(a: Vector3, z: Vector3) -> Dictionary:
	if not _pres(z, 30.0): return {}
	var r := rayon(a, z)
	if r.size() and etat <= ENTIER: impact(r.position)
	return r

func impact(p: Vector3) -> void:
	var l := modele.to_local(p)
	_impacts[_n_imp] = Vector4(l.x, l.y, l.z, 0.0)
	_n_imp = (_n_imp + 1) % 8

# le chasseur touche-t-il la coque ? il rebondit dessus ; renvoie la force du choc
func heurte(v: Vaisseau) -> float:
	if not _pres(v.global_position, 12.0): return 0.0
	var s := SphereShape3D.new()
	s.radius = v.rayon
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = s
	q.transform.origin = v.global_position
	q.collision_mask = COUCHE
	var r := _espace().get_rest_info(q)
	if r.is_empty(): return 0.0
	var ec: Vector3 = v.global_position - r.point
	var n: Vector3 = ec.normalized() if ec.length() > 0.3 else r.normal
	var corps := instance_from_id(r.collider_id) as Node
	var u: Vector3 = _vit.get(corps.get_parent(), Vector3.ZERO)
	var vers := -(v.vel - u).dot(n)
	v.global_position = r.point + n * (v.rayon + 0.25)
	if vers > 0.0: v.vel += n * vers * 1.55
	if v is VolJoueur:
		_colle = _colle + 1.0 if _t_colle < 0.5 else 1.0
		_t_colle = 0.0
		if _colle > 22.0: _decolle(v)
	return maxf(vers, 12.0)

# pris dans un recoin : on le renvoie, nez compris, du côté le plus dégagé
var _colle := 0.0
var _t_colle := 9.0
func _decolle(v: Vaisseau) -> void:
	_colle = 0.0
	var p := v.global_position
	var mieux := -1.0
	var ou := Vector3.UP
	for x: float in [-1.0, -0.5, 0.0, 0.5, 1.0]:
		for y: float in [-1.0, -0.5, 0.0, 0.5, 1.0]:
			for z: float in [-1.0, 0.0, 1.0]:
				var d := Vector3(x, y, z)
				if d.length() < 0.4: continue
				d = d.normalized()
				var l := 260.0
				var u := d.cross(Vector3.UP if absf(d.y) < 0.9 else Vector3.RIGHT).normalized() * v.rayon
				for o: Vector3 in [Vector3.ZERO, u, -u, d.cross(u), -d.cross(u)]:      # il faut la place de toute l aile
					var r := rayon(p + o, p + o + d * 260.0)
					if r.size(): l = minf(l, (p + o).distance_to(r.position))
				l += d.dot(-v.global_basis.z) * 12.0
				if l > mieux:
					mieux = l
					ou = d
	v.global_basis = Basis.looking_at(ou, Vector3.UP if absf(ou.y) < 0.95 else Vector3.RIGHT)
	v.vel = ou * 95.0
	v.vit = 95.0

# la caméra ne traverse pas la coque
func libre(de: Vector3, p: Vector3) -> Vector3:
	if not _pres(p, 15.0): return p
	var r := rayon(de, p)
	return p if r.is_empty() else (r.position as Vector3).lerp(de, 0.08) + (r.normal as Vector3) * 0.8

# les chasseurs rouges contournent les modules : direction à ajouter à leur cap
func ecarte(p: Vector3, f: Vector3, L: float) -> Vector3:
	var o := Vector3.ZERO
	for m: Node3D in _vivants():
		var a := m.global_transform * (Vector3(0, 0, -125) if m == modele.avant else Vector3(0, 2, 0))
		var z := m.global_transform * (Vector3.ZERO if m == modele.avant else Vector3(0, 2, 120))
		var c := Geometry3D.get_closest_points_between_segments(p, p + f * L, a, z)
		var e := c[0] - c[1]
		var k := 1.0 - e.length() / 75.0
		if k > 0.0: o += (e.normalized() if e.length() > 2.0 else m.global_basis.y) * (0.7 + k) * 2.8
	return o

func _vivants() -> Array:
	var l := []
	if avant_vivant and not _agonie.has(modele.avant): l.append(modele.avant)
	if arriere_vivant and not _agonie.has(modele.arriere): l.append(modele.arriere)
	return l

func centre() -> Vector3:
	var l := _vivants()
	if l.is_empty(): return modele.global_position
	return l[0].global_transform * (MILIEU_AV if l[0] == modele.avant else MILIEU_AR) if l.size() == 1 else (modele.avant.global_position + modele.arriere.global_position) / 2.0

# ------------------------------------------------------------ déroulement
func _physics_process(dt: float) -> void:
	_t += dt
	_t_colle += dt
	match etat:
		ARRIVE:
			var k := minf(_t / 7.0, 1.0)
			modele.global_transform = Transform3D(_but.basis, _depart.lerp(_but.origin, 1.0 - pow(1.0 - k, 3.0)))
			if k >= 1.0: _passe(ENTIER)
		ENTIER, SEPARE:
			modele.global_basis = (Basis(Vector3.UP, 0.022 * dt) * modele.global_basis).orthonormalized()
			modele.global_position -= modele.global_basis.z * 13.0 * dt
			if etat == SEPARE: _separe(dt)
		DEUX:
			if avant_vivant and not _agonie.has(modele.avant): _module_avant(dt)
			if arriere_vivant and not _agonie.has(modele.arriere): _module_arriere(dt)
	for m: Node3D in [modele.avant, modele.arriere]:
		_vit[m] = (m.global_position - _avpos[m]) / dt
		_avpos[m] = m.global_position
	for c in cibles: c.suis(dt)
	if etat in [ENTIER, DEUX] and vol.joueur.vivant:
		for i in modele.tourelles.size(): _tourelle(i, dt)
		_gueule(dt)
	for m: Node3D in _agonie.keys(): _meurt(m, dt)

func _passe(e: int) -> void:
	etat = e
	_t = 0.0

func _perdue(v: Vaisseau, par: Vaisseau) -> void:
	var c := v as CroiseurCible
	cibles.erase(c)
	vol.ennemis.erase(c)
	vol._tireurs.erase(c)
	vol.hud.detruit_un(c.nom, par == vol.joueur)
	var p := c.global_position
	var b := vol.balles
	Fx.explosion(p, 7.0 if c.sorte == "tourelle" else 11.0)
	b.boum(p)
	vol.debris(p, _vit[c.sur], "griffe")
	Sfx.at("explosion", p, 6.0, 0.62, 120.0)
	vol.joueur.secousse = maxf(vol.joueur.secousse, clampf(320.0 / maxf(p.distance_to(vol.joueur.global_position), 1.0), 0.2, 0.9))
	match c.sorte:
		"generateur":
			c.piece.set_instance_shader_parameter("force", 0.0)
			c.piece.set_instance_shader_parameter("braise", 0.45)
			(c.piece.get_child(0) as OmniLight3D).visible = false
			b.eclat(2, p, 10.0, 170.0, 1.4, 1.2, ROUGE)
			_feu(c.sur, c.place + c.dehors * 11.0, 5.0)
			if _reste("generateur") == 0: _ouvre()
			else: vol.hud.annonce("Premier générateur détruit", "Le second est de l'autre côté")
		"tourelle":
			var n := modele.tourelles[c.numero]
			var k := n.get_node("corps/canons") as Node3D
			_hausse(k, -0.22)
			(n.get_node("corps") as Node3D).rotation.z = 0.13
			for g: Node in [n, n.get_node("corps"), k]: (g as GeometryInstance3D).set_instance_shader_parameter("braise", 0.45)
			_feu(c.sur, c.place, 3.2)
		"joint": _condamne(modele.avant)
		"reacteur":
			_flammes_ar[c.numero].visible = false
			var bo := MeshInstance3D.new()          # la tuyère éteinte
			var cy := CylinderMesh.new()
			cy.top_radius = 4.0
			cy.bottom_radius = 4.3
			cy.height = 1.0
			bo.mesh = cy
			bo.material_override = CroiseurModele.matiere("noir")
			bo.rotation.x = PI / 2
			bo.position = (CroiseurModele.REACTEURS[c.numero] as Vector3) - Vector3(0, 0, 3.0)
			c.sur.add_child(bo)
			_feu(c.sur, bo.position + Vector3(0, 0, 3), 5.5)
			if _reste("reacteur") == 0: _condamne(modele.arriere)
	c.queue_free()

func _reste(s: String) -> int: return cibles.filter(func(c: CroiseurCible) -> bool: return c.sorte == s).size()

# état d un groupe de pièces pour l écran : 0 à 1
func vie(s: String) -> float:
	var a := 0.0
	for c in cibles:
		if c.sorte == s: a += c.coque / c.coque_max
	return a / {"generateur": 2.0, "reacteur": 4.0, "joint": 1.0, "tourelle": 5.0}[s]

static var _feu_m: ShaderMaterial
func _feu(m: Node3D, p: Vector3, t: float) -> void:
	var f := Fx.smoke_puffs(t * 1.9, 40, 1.6)
	f.gravity = Vector3.ZERO
	f.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	f.emission_sphere_radius = t * 0.55
	f.direction = Vector3.UP
	f.spread = 180.0
	f.initial_velocity_min = t * 0.3
	f.initial_velocity_max = t * 1.5
	f.lifetime_randomness = 0.6
	f.scale_amount_min = 0.35
	f.scale_amount_max = 1.25
	f.color_ramp = Fx._ramp([Color(1.0, 0.42, 0.10, 0.9), Color(0.80, 0.14, 0.02, 0.65), Color(0.07, 0.06, 0.055, 0.55), Color(0.10, 0.09, 0.085, 0.0)])
	f.angle_min = 0.0
	f.angle_max = 360.0
	if _feu_m == null:
		_feu_m = ShaderMaterial.new()
		_feu_m.shader = load("res://shaders/feu_vol.gdshader")
		_feu_m.set_shader_parameter("bruit", BuildingSkin._noise)
		_feu_m.render_priority = 1
	f.material_override = _feu_m
	f.position = p
	f.emitting = true
	m.add_child(f)

# ------------------------------------------------------------ séparation
func _ouvre() -> void:
	_passe(SEPARE)
	var j := vol.joueur
	j.coque = j.coque_max
	j.missiles = VolJoueur.MISSILES
	vol.hud.annonce("Bouclier détruit !", "Alerte : le croiseur se sépare en deux modules")
	Sfx.ui("alarm", -4.0, 0.5)
	Sfx.at("dome_break", modele.global_position, 6.0, 0.55, 160.0)
	create_tween().tween_method(func(k: float) -> void: _boucliers.set_shader_parameter("tombe", k), 0.01, 1.0, 1.5)

var _a_ouvert := false
func _separe(_dt: float) -> void:
	if _t > 1.6:
		for m: Node3D in [modele.avant, modele.arriere]: (m.get_child(0) as MeshInstance3D).material_overlay = null
	if _t > 2.0 and not _a_ouvert:
		_a_ouvert = true
		Sfx.at("croiseur_joint", modele.global_position, 8.0, 1.0, 170.0)
		vol.joueur.secousse = maxf(vol.joueur.secousse, 0.5)
		for f in _flammes_av: f.visible = true
		for i in 14:
			var a := i * TAU / 14.0
			var p := modele.global_transform * Vector3(cos(a) * 19.0, sin(a) * 11.0 + 1.0, 0)
			vol.balles.eclat(1, p, 12.0, 26.0, 0.35, 1.6, ROUGE)
			Fx.explosion(p, 3.0)
	# les verrous lâchent (petit jeu), puis les modules s éloignent de plus en plus vite
	var k := clampf((_t - 2.0) / 7.0, 0.0, 1.0)
	modele.ecarte(minf((_t - 2.0) * 1.2, 1.6) + 78.0 * k * k * (3.0 - 2.0 * k) if _t > 2.0 else 0.0)
	if _t >= 9.0:
		_passe(DEUX)
		_av_vel = 14.0
		_av_t = 7.0
		var d: float = Settings.diff(DUR)
		_cible("joint", modele.avant, JOINT, Vector3(0, 0.05, 1), d, 10.5, 0)
		for i in 4: _cible("reacteur", modele.arriere, CroiseurModele.REACTEURS[i], Vector3(0, 0, 1), d, 6.8, i)
		for i in 5:
			var n := modele.tourelles[i]
			_cible("tourelle", n.get_parent(), n.transform * Vector3(0, 3.4, 0), n.transform.basis.y, d, 6.8 if i < 3 else 5.6, i, n.get_node("corps"))
		vol.hud.annonce("Détruis les deux modules", "À l'avant, vise le joint rouge dans son dos. À l'arrière, les quatre réacteurs")

# ------------------------------------------------------------ module avant : il charge, nous dépasse, et montre son dos
func _module_avant(dt: float) -> void:
	var m := modele.avant
	var c := m.global_transform * MILIEU_AV
	var f := -m.global_basis.z
	var j := vol.joueur
	var vers := j.global_position - c
	_av_t -= dt
	if _av_mode == "charge":
		if (vers.length() < 330.0 and _av_t < 0.0) or _av_t < -16.0:
			_av_mode = "passe"
			_av_t = Settings.diff(OFFERT)
	elif _av_t <= 0.0:
		_av_mode = "charge"
		_av_t = 1.0
	var veut := vers.normalized() if _av_mode == "charge" and j.vivant else f
	# il reste au-dessus du champ, loin de l autre module et du bord de la zone
	var bas := _but.origin.y - 60.0
	if c.y < bas: veut.y += (bas - c.y) / 120.0
	elif c.y > bas + 420.0: veut.y -= 0.6
	else: veut.y *= 0.7
	var ar := modele.arriere.global_transform * MILIEU_AR
	if arriere_vivant and c.distance_to(ar) < 330.0: veut += (c - ar).normalized() * (1.0 - c.distance_to(ar) / 330.0) * 3.0
	var bord := c - Vector3(Vol.MILIEU.x, c.y, Vol.MILIEU.z)
	if bord.length() > 2300.0: veut -= bord.normalized() * 2.0
	veut = veut.normalized()
	var ax := f.cross(veut)
	var b := m.global_basis
	if ax.length() > 0.002: b = Basis(ax.normalized(), minf(f.angle_to(veut), 0.17 * dt)) * b
	var droite := (-b.z).cross(Vector3.UP + b.x * -ax.y * 0.0).normalized()      # il garde le pont vers le haut
	b = Basis(-b.z, b.x.signed_angle_to(droite, -b.z) * minf(dt * 0.5, 1.0)) * b
	b = b.orthonormalized()
	_av_vel = lerpf(_av_vel, 52.0 if _av_mode == "passe" else (72.0 if vers.length() > 500.0 else 50.0), 1.0 - exp(-dt * 0.5))
	c += -b.z * _av_vel * dt
	m.global_transform = Transform3D(b, c - b * MILIEU_AV)
	for i in vol.champ.autour(m.global_transform * Vector3(0, 0, -100), 30.0):      # les cailloux éclatent sur sa mâchoire
		if vol.champ.fragile(i): vol.champ.eclate(i)

# ------------------------------------------------------------ module arrière : il tourne lentement et lance des chasseurs
func _module_arriere(dt: float) -> void:
	var m := modele.arriere
	var b := (Basis(Vector3.UP, 0.030 * dt) * m.global_basis).orthonormalized()
	var c := m.global_transform * MILIEU_AR - b.z * 9.0 * dt
	m.global_transform = Transform3D(b, c - b * MILIEU_AR)
	_h_t -= dt
	var la := vol.ennemis.filter(func(e: Vaisseau) -> bool: return e is VolEnnemi).size()
	if _h_t > 0.0 or _h_n >= Settings.diff(CHASSEURS) or la >= Settings.diff(ENSEMBLE) or not vol.joueur.vivant: return
	_h_t = 11.0
	var s := signf((b.inverse() * (vol.joueur.global_position - c)).x + 0.01)      # il sort du côté du joueur
	var t := m.global_transform * Transform3D(Basis.looking_at(Vector3(s, 0, 0)), Vector3(s * 17.0, 1.6, 22.0))
	var e := vol.chasseur("lame" if _h_n % 2 == 0 else "griffe", t)
	e.sortie = 1.7
	_h_n += 1
	Sfx.at("jet_gaz", t.origin, 4.0, 0.6, 70.0)

# ------------------------------------------------------------ armes
func _hausse(k: Node3D, a: float) -> void:
	k.transform = Transform3D(Basis.IDENTITY, CroiseurModele.PIVOT) * Transform3D(Basis(Vector3.RIGHT, a), Vector3.ZERO) * Transform3D(Basis.IDENTITY, -CroiseurModele.PIVOT)

func _vise(de: Vector3, v: float) -> Vector3:      # où sera le joueur quand le tir arrivera
	var j := vol.joueur
	var p := j.global_position
	for i in 2: p = j.global_position + j.vel * minf(de.distance_to(p) / v, 2.5)
	return p

func _tireur(i: int) -> Vaisseau:      # qui signe le tir
	for c in cibles:
		if c.sorte == "tourelle" and c.numero == i: return c
	return cibles[0] if cibles.size() else null

func _tourelle(i: int, dt: float) -> void:
	var n := modele.tourelles[i]
	var m := n.get_parent() as Node3D
	if _agonie.has(m) or not (avant_vivant if m == modele.avant else arriere_vivant): return
	var qui := _tireur(i)
	if qui == null or etat == DEUX and (qui as CroiseurCible).sorte != "tourelle": return      # celle-ci est détruite
	var s: Array = _tour_de[i]
	var corps := n.get_node("corps") as Node3D
	var canons := corps.get_node("canons") as Node3D
	var pivot := n.global_transform * CroiseurModele.PIVOT
	var but := _vise(pivot, BALLE)
	var d := pivot.distance_to(but)
	var l := (n.global_basis.orthonormalized().inverse() * (but - pivot)).normalized()
	var hausse := asin(clampf(l.y, -1.0, 1.0))
	s[0] = rotate_toward(s[0], atan2(-l.x, -l.z), 0.95 * dt)
	s[1] = move_toward(s[1], clampf(hausse, -0.06, 1.3), 0.8 * dt)
	corps.rotation.y = s[0]
	_hausse(canons, s[1])
	s[2] -= dt
	s[5] -= dt
	if d > 900.0 or s[2] > 0.0: return
	var bon := absf(angle_difference(s[0], atan2(-l.x, -l.z))) < 0.07 and absf(s[1] - hausse) < 0.07
	if not bon: return
	if s[5] <= 0.0:
		s[5] = 0.2
		s[4] = degage(canons.global_transform * Vector3(0, 3.6, -19.5), vol.joueur.global_position, 1.0)
	if not s[4] or not vol.peut_tirer(qui): return
	if s[3] <= 0: s[3] = 3
	s[3] -= 1
	s[2] = 0.34 if s[3] > 0 else randf_range(2.2, 3.6) * maxf(Settings.diff(Settings.BOT_REACT), 1.0)
	var e := 0.020 * Settings.diff(Settings.BOT_ERR)
	for c: float in [1.0, -1.0]:
		var q := Vector3(2.15 * c, 3.6, -18.8)
		var p := canons.global_transform * q
		var dir := ((but - p).normalized() + Vector3(randfn(0, e), randfn(0, e), randfn(0, e))).normalized()
		vol.balles.ajoute(p, dir * BALLE, 6.0 * Settings.diff(Settings.DMG_TAKEN), qui, 1.7)
		vol.balles.bouche(q, canons, 1.9, ROUGE)
	Sfx.at("canon_rouge", pivot, 7.0, 0.62, 95.0)

# la gueule : une lueur grossit une bonne seconde dans la mâchoire, puis trois boules très puissantes partent. On a le temps d esquiver.
func _gueule(dt: float) -> void:
	if not avant_vivant or _agonie.has(modele.avant) or cibles.is_empty(): return
	var m := modele.avant
	var p := m.global_transform * GUEULE
	var but := _vise(p, 330.0)
	var ang := (-m.global_basis.z).angle_to(but - p)
	if _g_charge > 0.0:
		_g_charge += dt
		var k := minf(_g_charge / 1.5, 1.0)
		vol.balles.lueur(p, 4.0 + 17.0 * k * randf_range(0.9, 1.1), ROUGE)
		if k < 1.0: return
		_g_t -= dt
		if _g_t > 0.0: return
		_g_t = 0.36
		_g_n -= 1
		var dir := (-m.global_basis.z).slerp((but - p).normalized(), minf(1.0, 0.34 / maxf(ang, 0.01)))
		vol.balles.ajoute(p, dir * 330.0, 17.0 * Settings.diff(Settings.DMG_TAKEN), cibles[0], 4.2)
		vol.balles.bouche(p, null, 4.0, ROUGE)
		Sfx.at("canon_rouge", p, 9.0, 0.45, 130.0)
		if _g_n <= 0:
			_g_charge = 0.0
			_g_t = randf_range(5.0, 7.5) * Settings.diff(Settings.BOT_REACT)
		return
	_g_t -= dt
	var d := p.distance_to(but)
	if _g_t <= 0.0 and ang < 0.30 and d < 950.0 and d > 120.0:
		_g_charge = 0.001
		_g_n = 3
		_g_t = 0.0
		Sfx.at("croiseur_charge", p, 6.0, 1.0, 120.0)

# ------------------------------------------------------------ mort d un module
func _condamne(m: Node3D) -> void:
	_agonie[m] = 0.0
	for c: CroiseurCible in cibles.duplicate():
		if c.sur != m: continue
		cibles.erase(c)
		vol.ennemis.erase(c)
		vol._tireurs.erase(c)
		c.vivant = false
		c.queue_free()
	vol.hud.annonce("Module avant touché à mort" if m == modele.avant else "Module arrière touché à mort", "Éloigne-toi, il va exploser")

var _prochain_b := 0.0
func _meurt(m: Node3D, dt: float) -> void:
	_agonie[m] += dt
	var t: float = _agonie[m]
	var ar := m == modele.arriere
	(m.get_child(0) as GeometryInstance3D).set_instance_shader_parameter("braise", clampf(t / 3.0, 0.0, 1.0))
	(m.get_child(0) as GeometryInstance3D).set_instance_shader_parameter("force", randf_range(0.3, 2.0))
	m.global_basis = (Basis(m.global_basis.x, (0.05 if ar else -0.07) * dt) * Basis(m.global_basis.z, 0.05 * dt) * m.global_basis).orthonormalized()
	m.global_position += -m.global_basis.z * 12.0 * dt + Vector3.DOWN * 5.0 * t * dt
	_prochain_b -= dt
	if _prochain_b <= 0.0 and t < 3.4:
		_prochain_b = lerpf(0.34, 0.11, t / 3.4)
		var z := randf_range(6, 112) if ar else randf_range(-108, -4)
		var de := m.global_transform * Vector3(randf_range(-60, 60), randf_range(-50, 50), z)
		var r := rayon(de, m.global_transform * Vector3(0, 0, z))
		var p: Vector3 = r.position if r.size() else m.global_transform * Vector3(0, 8, z)
		Fx.explosion(p, randf_range(4.0, 8.0))
		vol.balles.eclat(1, p, 26.0, 52.0, 0.3, 1.7, Color(1.0, 0.5, 0.18))
		vol.balles.eclat(0, p, 60.0, 26.0, 0.8, 0.8, Color(1.0, 0.32, 0.08))
	if t < 3.6: return
	_agonie.erase(m)
	_eclate(m)

func _eclate(m: Node3D) -> void:
	var ar := m == modele.arriere
	var c := m.global_transform * (MILIEU_AR if ar else MILIEU_AV)
	var b := vol.balles
	b.eclat(1, c, 190.0, 340.0, 0.55, 2.6, Color(1.0, 0.62, 0.30))
	b.eclat(0, c, 260.0, 90.0, 1.3, 1.3, Color(1.0, 0.30, 0.06))
	b.eclat(2, c, 30.0, 520.0, 1.5, 0.38, Color(1.0, 0.36, 0.12))
	b.eclat(2, c, 20.0, 300.0, 2.1, 0.40, Color(0.55, 0.65, 1.0))
	for i in 9:
		var p := m.global_transform * Vector3(randf_range(-14, 14), randf_range(-8, 12), (randf_range(4, 112) if ar else randf_range(-110, 0)))
		Fx.explosion(p, randf_range(10.0, 16.0))
		b.eclat(1, p, 60.0, 120.0, randf_range(0.4, 0.9), 1.6, Color(1.0, 0.5, 0.2))
		vol.debris(p, _vit[m] + (p - c) * 0.6, "griffe")
	Sfx.at("croiseur_eclate", c, 10.0, 1.0 if ar else 1.08, 260.0)
	var j := vol.joueur
	var d := j.global_position.distance_to(c)
	j.secousse = maxf(j.secousse, clampf(500.0 / maxf(d, 1.0), 0.35, 1.6))
	Input.start_joy_vibration(0, 0.8, 1.0, 0.9)
	if d < 130.0 and j.vivant:
		j.vel += (j.global_position - c).normalized() * 90.0
		j.blesse(22.0 * Settings.diff(Settings.DMG_TAKEN), null)
	_morceaux(m)
	m.visible = false
	(_sol[m] as StaticBody3D).collision_layer = 0
	for a in m.find_children("*", "AudioStreamPlayer3D", true, false): (a as AudioStreamPlayer3D).stop()
	if ar: arriere_vivant = false
	else: avant_vivant = false
	if avant_vivant or arriere_vivant:
		vol.hud.annonce("Module arrière détruit" if ar else "Module avant détruit", "Il reste le module avant : vise le joint rouge dans son dos" if ar else "Il reste le module arrière : vise les réacteurs")
		return
	vol.hud.annonce("Croiseur détruit", "La route de la base est libre")
	for e: Vaisseau in vol.ennemis.duplicate():      # privés de leur vaisseau, les derniers chasseurs s enfuient
		if e is VolEnnemi: (e as VolEnnemi).fuit()
	get_tree().create_timer(5.0, false).timeout.connect(func() -> void: _passe(FINI))

# la coque se brise en tronçons : le même maillage, dont chaque morceau ne montre qu une tranche au bord déchiré et brûlant
static func _debris_mat(n: String) -> ShaderMaterial:
	if not _mats_e.has(n):
		if not _mats_e.has(""):
			var s := Shader.new()
			s.code = (load("res://shaders/croiseur.gdshader") as Shader).code.replace("shader_type spatial;", "shader_type spatial;\nrender_mode cull_disabled;\n#define TRANCHE")
			_mats_e[""] = s
		var m := CroiseurModele.matiere(n).duplicate() as ShaderMaterial
		m.shader = _mats_e[""]
		_mats_e[n] = m
	return _mats_e[n]

func _morceaux(m: Node3D) -> void:
	var src := m.get_child(0) as MeshInstance3D
	var c: Array = [0.0, 26.0, 52.0, 84.0, 122.0] if m == modele.arriere else [-126.0, -84.0, -52.0, -26.0, 0.0]
	var mi := m.global_transform * (MILIEU_AR if m == modele.arriere else MILIEU_AV)
	for i in 4:
		var g := MeshInstance3D.new()
		g.mesh = src.mesh
		for k in g.mesh.get_surface_count():
			var nm: String = g.mesh.surface_get_material(k).resource_name
			g.set_surface_override_material(k, _debris_mat(nm if nm in ["coque", "meca", "acier", "sol", "rouge"] else "noir"))
		g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		g.set_instance_shader_parameter("tranche", Vector2(c[i] if i > 0 else -9000.0, c[i + 1] if i < 3 else 9000.0))
		g.set_instance_shader_parameter("chaleur", 1.0)
		var o := Vector3(0, 0, (float(c[i]) + float(c[i + 1])) / 2.0)
		var pi := Node3D.new()
		vol.add_child(pi)
		pi.global_transform = m.global_transform * Transform3D(Basis.IDENTITY, o)
		g.position = -o
		pi.add_child(g)
		_feu(pi, Vector3(0, 4, 0), 9.0)
		var v: Vector3 = _vit[m] * 0.5 + (pi.global_position - mi) * 0.20 + Vector3(randfn(0, 1), randfn(0, 1), randfn(0, 1)) * 4.0
		var r := Vector3(randf_range(-0.9, 0.9), randf_range(-0.7, 0.7), randf_range(-1.2, 1.2))
		var tw := pi.create_tween().set_parallel()
		tw.tween_property(pi, "global_position", pi.global_position + v * 13.0, 13.0)
		tw.tween_property(pi, "rotation", pi.rotation + r * 2.4, 13.0)
		tw.tween_method(func(k: float) -> void: g.set_instance_shader_parameter("chaleur", k), 1.0, 0.12, 9.0)
		tw.tween_method(func(k: float) -> void: g.set_instance_shader_parameter("fond", k), 0.0, 1.0, 5.0).set_delay(8.0)
		tw.chain().tween_callback(pi.queue_free)

# ------------------------------------------------------------ image : bouclier, flammes, éclairs du joint
func _process(dt: float) -> void:
	if etat <= SEPARE:
		for i in 8:
			if _impacts[i].w >= 0.0: _impacts[i].w = _impacts[i].w + dt if _impacts[i].w < 2.0 else -1.0
		_boucliers.set_shader_parameter("impacts", _impacts)
	var pousse := 1.5 if etat == ARRIVE else (0.8 if etat < DEUX else 0.55)
	for f in _flammes_ar: f.set_instance_shader_parameter("force", pousse * randf_range(0.94, 1.06))
	for f in _flammes_av: f.set_instance_shader_parameter("force", (1.25 if _av_mode == "charge" else 0.7) * randf_range(0.9, 1.1))
	if avant_vivant and not _agonie.has(modele.avant):      # le cœur du joint et les boules battent
		(modele.avant.get_child(0) as GeometryInstance3D).set_instance_shader_parameter("force", 1.0 if etat < DEUX else 1.5 + 0.5 * sin(_t * 6.0))
	_t_ecl -= dt
	if _t_ecl > 0.0: return
	_t_ecl = 0.045
	var im := _eclairs.mesh as ImmediateMesh
	im.clear_surfaces()
	var ouvert := etat == SEPARE and _t > 1.2
	var fort := 0.0
	if ouvert:
		var gap := modele.avant.global_position.distance_to(modele.arriere.global_position)
		fort = clampf(1.3 - gap / 60.0, 0.0, 1.0)
		for i in int(ceilf(9.0 * fort)):
			var a := randf() * TAU
			var p := Vector3(cos(a) * randf_range(6, 20), sin(a) * randf_range(5, 11) + 1.5, 0)
			_eclair(im, modele.avant.global_transform * p, modele.arriere.global_transform * (p + Vector3(randfn(0, 3), randfn(0, 3), 0)), 0.28 + gap * 0.006, 0.9)
	elif etat == DEUX and avant_vivant and not _agonie.has(modele.avant):
		fort = 0.35
		for i in 3:
			var a := randf() * TAU
			var q := a + randf_range(0.6, 1.6)
			var t := modele.avant.global_transform
			_eclair(im, t * (JOINT + Vector3(cos(a) * 5.5, sin(a) * 5.5, 1)), t * (JOINT + Vector3(cos(q) * 7.5, sin(q) * 7.5, randf_range(1, 5))), 0.16, 0.8)
	for i in 2:
		var m: Node3D = modele.avant if i == 0 else modele.arriere
		_lums[i].global_position = m.global_transform * Vector3(randf_range(-8, 8), randf_range(-4, 8), 5.0 if i == 0 else -5.0)
		_lums[i].light_energy = 60.0 * fort * randf_range(0.2, 1.0) if i == 0 or ouvert else 0.0

func _eclair(im: ImmediateMesh, a: Vector3, z: Vector3, large: float, force: float) -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null: return
	var L := a.distance_to(z)
	large *= maxf(1.0, cam.global_position.distance_to(a) / 260.0)
	# ligne brisée par moitiés successives : de grands détours, puis des petits
	var pts := PackedVector3Array([a, z])
	var amp := L * 0.13
	while pts.size() < 33:
		var q := PackedVector3Array()
		for i in pts.size() - 1:
			q.append(pts[i])
			q.append((pts[i] + pts[i + 1]) / 2.0 + Vector3(randfn(0, 1), randfn(0, 1), randfn(0, 1)) * amp * 0.6)
		q.append(pts[-1])
		pts = q
		amp *= 0.52
	var n := pts.size() - 1
	im.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	for i in pts.size():
		var d := (pts[mini(i + 1, n)] - pts[maxi(i - 1, 0)]).normalized()
		var x := d.cross(cam.global_position - pts[i]).normalized() * large * 5.5
		for s: float in [-1.0, 1.0]:
			im.surface_set_color(Color(force, force, force))
			im.surface_set_uv(Vector2(s, float(i) / n))
			im.surface_add_vertex(pts[i] + x * s)
	im.surface_end()
	vol.balles.lueur(a, 5.0, ROUGE)
	vol.balles.lueur(z, 5.0, ROUGE)
