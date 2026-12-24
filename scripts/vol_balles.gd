class_name VolBalles
extends Node3D
# Tirs du combat spatial : de vrais projectiles qui prennent du temps à arriver, donc on peut les esquiver.
# Chaque tir est un gros trait d énergie avec un halo ; les plus proches portent une vraie lumière qui éclaire rochers et vaisseaux au passage.
# Ce fichier dessine aussi les éclairs des canons, les coups au but et les ondes de choc.

const MAX := 200
const MAX_E := 420
const VIE := 2.6
const NOUS := Color(0.16, 0.50, 1.0)
const ROUGES := Color(1.0, 0.16, 0.04)
const LAMPES := [5, 9, 14]        # lumières en même temps : Bas, Moyen, Élevé
var vol: Vol
var _l: Array = []            # [position, vitesse, âge, dégâts, tireur, couleur, grosseur]
var _e: Array = []            # éclats : [genre, position, taille début, taille fin, âge, durée, force, couleur, hasard, porteur]
var _traits: MultiMesh
var _halos: MultiMesh
var _lampes: Array[OmniLight3D] = []
var _lueurs: Array = []       # halos demandés pour cette image : [position, taille, couleur]

func _ready() -> void:
	BuildingSkin._make_noise()
	var q := QuadMesh.new()
	q.size = Vector2.ONE
	_traits = _multi(q, "res://shaders/tir_vol.gdshader", MAX, false)
	var q2 := QuadMesh.new()
	q2.size = Vector2(2, 2)
	_halos = _multi(q2, "res://shaders/eclat_vol.gdshader", MAX_E, true)
	for i in LAMPES[-1]:
		var o := OmniLight3D.new()
		o.omni_attenuation = 1.1
		o.light_specular = 1.2
		o.visible = false
		add_child(o)
		_lampes.append(o)

func _multi(m: Mesh, sh: String, n: int, perso: bool) -> MultiMesh:
	var mt := ShaderMaterial.new()
	mt.shader = load(sh)
	if perso: mt.set_shader_parameter("bruit", BuildingSkin._noise)
	mt.render_priority = 2
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.use_custom_data = perso
	mm.mesh = m
	mm.instance_count = n
	mm.visible_instance_count = 0
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.material_override = mt
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.custom_aabb = AABB(Vector3.ONE * -20000, Vector3.ONE * 40000)
	add_child(mi)
	return mm

static func teinte(qui: Vaisseau) -> Color: return NOUS if qui.genre == "nous" else ROUGES

func ajoute(p: Vector3, v: Vector3, deg: float, qui: Vaisseau, gros := 1.0) -> void:
	if _l.size() >= MAX: _l.pop_front()
	_l.append([p, v, 0.0, deg, qui, teinte(qui), gros])

func vide() -> void: _l.clear()

func lueur(p: Vector3, taille: float, col: Color) -> void: _lueurs.append([p, taille, col])

# éclat : genre 0 halo, 1 éclair en étoile, 2 onde de choc ; porteur : il suit ce vaisseau (position dans son repère)
func eclat(genre: int, p: Vector3, t0: float, t1: float, duree: float, force: float, col: Color, porteur: Node3D = null) -> void:
	if _e.size() >= MAX_E - MAX: _e.pop_front()
	_e.append([genre, p, t0, t1, 0.0, duree, force, col, randf(), porteur])

# l éclair au bout du canon
func bouche(p: Vector3, porteur: Node3D, gros: float, col: Color) -> void:
	eclat(1, p, 6.5 * gros, 8.5 * gros, 0.09, 1.15, col, porteur)
	eclat(0, p, 11.0 * gros, 4.0 * gros, 0.18, 0.6, col, porteur)

# un coup qui porte
func au_but(p: Vector3, gros: float, col: Color, onde := true) -> void:
	eclat(1, p, 9.0 * gros, 16.0 * gros, 0.17, 1.8, col)
	eclat(0, p, 20.0 * gros, 8.0 * gros, 0.36, 0.9, col.lerp(Color(1.0, 0.5, 0.15), 0.5))
	if onde: eclat(2, p, 2.0 * gros, 19.0 * gros, 0.40, 0.8, col)

# un chasseur explose
func boum(p: Vector3) -> void:
	eclat(1, p, 34.0, 60.0, 0.30, 1.8, Color(1.0, 0.55, 0.20))
	eclat(0, p, 60.0, 30.0, 1.0, 0.8, Color(1.0, 0.38, 0.10))
	eclat(2, p, 6.0, 95.0, 0.95, 1.0, Color(1.0, 0.50, 0.22))
	eclat(2, p, 4.0, 60.0, 1.3, 0.6, Color(0.45, 0.60, 1.0))

func _physics_process(dt: float) -> void:
	for i in range(_l.size() - 1, -1, -1):
		var b: Array = _l[i]
		b[2] += dt
		var a: Vector3 = b[0]
		var z: Vector3 = a + b[1] * dt
		b[0] = z
		if b[2] > VIE or _heurte(b, a, z): _l.remove_at(i)

func _heurte(b: Array, a: Vector3, z: Vector3) -> bool:
	var ami: bool = is_instance_valid(b[4]) and b[4] is VolJoueur
	for v: Vaisseau in (vol.ennemis if ami else [vol.joueur]):
		if not v.vivant: continue
		var p := Geometry3D.get_closest_point_to_segment(v.global_position, a, z)
		if p.distance_to(v.global_position) > v.cible_r: continue
		if v is VolJoueur and (v as VolJoueur).vrille > 0.0:      # la vrille dévie les tirs
			b[1] = (b[1] as Vector3).bounce((p - v.global_position).normalized())
			b[2] = VIE - 0.4
			Fx.impact(p, (p - v.global_position).normalized(), true, 2.0)
			au_but(p, 0.45, b[5], false)
			return false
		var q := v.global_position + (p - v.global_position) * 0.45      # sur la coque, pas à côté
		Fx.impact(q, -(b[1] as Vector3).normalized(), true, 5.0)
		au_but(q, b[6] * (1.0 if ami else 0.55), b[5])
		if ami: Sfx.at("coup_vol", q, 4.0, 1.0, 90.0)
		v.blesse(b[3], b[4] if is_instance_valid(b[4]) else null)
		if ami: vol.a_touche(v, b[3])
		return true
	if vol.croiseur and (ami or b[2] > 0.12):      # la coque du croiseur arrête tout ; son bouclier s allume
		var r := vol.croiseur.arrete(a, z)
		if r.size():
			var bou := vol.croiseur.etat <= VolCroiseur.ENTIER
			if not bou: Fx.impact(r.position, r.normal, true, 6.0)
			au_but(r.position + r.normal * 1.2, b[6] * (0.7 if bou else 0.9), b[5], not bou)
			if ami: Sfx.at("dome_hit" if bou else "coup_vol", r.position, 1.0, 0.6, 80.0)
			return true
	for q: Vector3 in [(a + z) / 2.0, z]:
		var i := vol.champ.touche(q, 0.5)
		if i < 0: continue
		var cam := get_viewport().get_camera_3d()
		if cam and cam.global_position.distance_to(q) < 1000.0:
			var n := vol.champ.normale(i, q)
			Fx.impact(q, n, false, 7.0)
			au_but(q + n * 1.5, b[6] * 1.1, b[5])
			Sfx.at("coup_vol", q, 0.0, 0.85, 60.0)
		if vol.champ.blesse(i, b[3]) and ami: vol.rocher_detruit()
		return true
	return false

func _process(dt: float) -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null: return
	var oeil := cam.global_position
	var lum: Array = []           # [importance, position, couleur, énergie, portée]
	_traits.visible_instance_count = _l.size()
	var k := 0
	for i in _l.size():
		var b: Array = _l[i]
		var vit: float = (b[1] as Vector3).length()
		var d: Vector3 = b[1] / vit
		var dist: float = oeil.distance_to(b[0])
		var g: float = b[6] * maxf(1.0, dist / 130.0)                          # de loin, le trait garde quelques pixels
		var lg: float = minf((60.0 if vit > 600.0 else 30.0) * b[6] * minf(g / b[6], 2.0), vit * b[2] + 3.0)      # il s allonge en sortant du canon
		var x := d.cross(Vector3.UP if absf(d.y) < 0.95 else Vector3.RIGHT).normalized()
		_traits.set_instance_transform(i, Transform3D(Basis(x * 5.0 * g, d * lg, x.cross(d)), (b[0] as Vector3) - d * lg * 0.5))
		_traits.set_instance_color(i, b[5])
		_pose(k, (b[0] as Vector3) - d * 1.5, 6.0 * g, b[5], 0, 1.0, 0.0)
		k += 1
		lum.append([dist, b[0], b[5], 26.0 * b[6], 95.0 * b[6]])
	for h: Array in _lueurs:
		_pose(k, h[0], h[1] * maxf(1.0, oeil.distance_to(h[0]) / 160.0), h[2], 0, 1.1, 0.0)
		k += 1
	_lueurs.clear()
	for i in range(_e.size() - 1, -1, -1):
		var e: Array = _e[i]
		e[4] += dt
		var u: float = e[4] / e[5]
		if u >= 1.0 or (e[9] != null and not is_instance_valid(e[9])):
			_e.remove_at(i)
			continue
		var p: Vector3 = (e[9] as Node3D).global_transform * (e[1] as Vector3) if e[9] != null else e[1]
		var s := 1.0 - (1.0 - u) * (1.0 - u)
		var f: float = e[6] * (1.0 - u) * (1.0 - u)
		if k < MAX_E: _pose(k, p, lerpf(e[2], e[3], s), e[7], e[0], f, e[8])
		k += 1
		if e[0] == 0:      # le halo de chaque éclat éclaire autour de lui
			var gd: float = maxf(e[2], e[3])
			lum.append([oeil.distance_to(p) - gd * 12.0, p, e[7], 22.0 * f, 25.0 + gd * 5.0])
	_halos.visible_instance_count = mini(k, MAX_E)
	lum.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	var nb := mini(lum.size(), LAMPES[clampi(Settings.quality, 0, 2)])
	for i in _lampes.size():
		var o := _lampes[i]
		o.visible = i < nb and lum[i][0] < 700.0
		if not o.visible: continue
		o.global_position = lum[i][1]
		o.light_color = (lum[i][2] as Color).lerp(Color.WHITE, 0.25)
		o.light_energy = lum[i][3]
		o.omni_range = lum[i][4]

func _pose(k: int, p: Vector3, t: float, col: Color, genre: int, force: float, h: float) -> void:
	_halos.set_instance_transform(k, Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * t), p))
	_halos.set_instance_color(k, col)
	_halos.set_instance_custom_data(k, Color(genre, force, h, 0.0))
