class_name Ecran
extends StaticBody3D
# Bouclier que l on modèle (○ / B) : une nappe d alvéoles d énergie projetée en MUR, en RAMPE ou en ETAGE, qui reste où
# elle est et se désagrège alvéole par alvéole. Une alvéole tombée laisse un vrai trou.
# Elle ne sert qu à celui qui l a lancée et à ses alliés : eux seuls marchent dessus (couche de leur camp), eux seuls
# sont protégés (voir rayon et abrite) ; leurs tirs la traversent. Pour tous les autres, on passe au travers.

enum { MUR, RAMPE, ETAGE }
const NOMS := ["Mur", "Rampe", "Étage"]
const VOL := 0.14             # temps pour aller de la main à sa place
const RECHARGE := 5.0         # secondes par charge
const CHARGES := 3
const SEUIL := 0.2            # ○ maintenu plus longtemps que ça : on modèle
const PORTEE := 3.6           # mur : distance devant le robot
const R := 3.0                # mur : rayon de courbure
const PENTE := 0.62           # rampe : 35 degrés
const C := 0.44               # rayon d une alvéole
const EPAIS := 0.09
const PV := 45.0              # dégâts qu une alvéole encaisse avant de se détacher
const TAILLE := [Vector2(5.5, 3.6), Vector2(3.4, 7.6), Vector2(4.6, 5.0)]
const FIN := [3.0, 4.5, 4.5]  # dernière alvéole tombée
const BLEU := Color(0.25, 0.62, 1.0)
const ROUGE := Color(1.0, 0.33, 0.12)

static var _formes := {}      # forme -> [maillage, centres, triangles par alvéole, heures de chute]

var porteur: Fighter
var forme := MUR
var num := 0                  # le combienième de son porteur (en ligne)
var age := 0.0
var fini := false
var _eclat := 0.0
var _coup_t := 1.0
var _depart := Vector3.ZERO
var _mesh: MeshInstance3D
var _mat: ShaderMaterial
var _sh: ConcavePolygonShape3D
var _cs: CollisionShape3D
var _lampe: OmniLight3D
var _son: AudioStreamPlayer3D
var _mort: PackedFloat32Array      # heure de chute de chaque alvéole
var _pv: PackedFloat32Array
var _debout := -1                  # nombre d alvéoles dans la collision actuelle

static func _hasard(n: float) -> float: return fposmod(sin(n * 12.9898) * 43758.5453, 1.0)

# point (x, y) de la nappe, en mètres : x en travers, y du bas (ou du bord proche) vers le haut (ou le bord loin)
static func _pt(f: int, p: Vector2) -> Vector3:
	if f != MUR: return Vector3(p.x, 0, p.y)
	var a := p.x / R
	var e := (p.y - TAILLE[MUR].y * 0.5) / R
	return Vector3(sin(a) * cos(e), sin(e), cos(a) * cos(e)) * R

static func _fabrique(f: int) -> Array:
	if _formes.has(f): return _formes[f]
	var T: Vector2 = TAILLE[f]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_custom_format(0, SurfaceTool.CUSTOM_RGB_FLOAT)
	var centres := PackedVector3Array()
	var tris: Array[PackedVector3Array] = []
	var mort := PackedFloat32Array()
	var px := C * sqrt(3.0)
	var ny := int((T.y - C * 0.5) / (C * 1.5))
	var nx := int(T.x / px)
	for j in ny:
		for i in nx + (j % 2):
			var c := Vector2((i - (nx - 1 + j % 2) * 0.5) * px, C + j * C * 1.5)
			var k := centres.size()
			var pc := _pt(f, c)
			var u := Vector2(c.x / T.x * 2.0, c.y / T.y * 2.0 - 1.0)
			var tr := PackedVector3Array()
			for s in 6:
				var q: Array[Vector2] = [c, c + Vector2(0, C).rotated(s * TAU / 6.0), c + Vector2(0, C).rotated((s + 1) * TAU / 6.0)]
				for v in 3:
					var p := _pt(f, q[v])
					st.set_uv(Vector2(q[v].x / T.x * 2.0, q[v].y / T.y * 2.0 - 1.0))
					st.set_uv2(Vector2(0.0 if v == 0 else 1.0, k))
					st.set_custom(0, Color(pc.x, pc.y, pc.z))
					st.set_normal(p / R if f == MUR else Vector3.UP)
					st.add_vertex(p)
					tr.append(p)
			centres.append(pc)
			tris.append(tr)
			# tranche lumineuse sur le pourtour, pour voir la pièce de profil
			for s in 6:
				var a := c + Vector2(0, C).rotated(s * TAU / 6.0)
				var b := c + Vector2(0, C).rotated((s + 1) * TAU / 6.0)
				var vj := (a + b - c - Vector2(0, C)).y / (C * 1.5)      # centre de l alvéole voisine
				var j2 := roundi(vj)
				var x2 := (a + b - c).x / px + (nx - 1 + posmod(j2, 2)) * 0.5
				if j2 >= 0 and j2 < ny and x2 > -0.3 and x2 < nx + j2 % 2 - 0.7: continue
				var pa := _pt(f, a)
				var pb := _pt(f, b)
				var ea := -pa / R * EPAIS if f == MUR else Vector3.DOWN * EPAIS
				var eb := -pb / R * EPAIS if f == MUR else Vector3.DOWN * EPAIS
				for v: Vector3 in [pa, pb, pb + eb, pa, pb + eb, pa + ea]:
					st.set_uv(Vector2(0.99, 0.0))
					st.set_uv2(Vector2(1.0, k))
					st.set_custom(0, Color(pc.x, pc.y, pc.z))
					st.set_normal(Vector3.UP)
					st.add_vertex(v)
			# le mur tient puis tombe par les bords ; rampe et étage s effacent depuis le bord par où on est arrivé
			var h := _hasard(k + 1.0)
			if f == MUR: mort.append(3.0 - 0.9 * clampf(0.6 * maxf(absf(u.x), absf(u.y)) + 0.4 * h, 0.0, 1.0))
			else: mort.append(1.3 + 2.8 * c.y / T.y + 0.4 * h)
	var m := st.commit()
	var g := AABB(Vector3(-T.x, -8, -1), Vector3(T.x * 2, 12, T.y + 2))      # les alvéoles tombent hors de la forme
	m.custom_aabb = g if f != MUR else AABB(Vector3(-4, -8, -2), Vector3(8, 12, 6))
	_formes[f] = [m, centres, tris, mort]
	return _formes[f]

static func matiere(col: Color, f: int, montre := false) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = preload("res://shaders/ecran.gdshader")
	m.set_shader_parameter("couleur", col)
	m.set_shader_parameter("plein", 0.0 if f == MUR else 1.0)
	m.set_shader_parameter("apercu", 1.0 if montre else 0.0)
	return m

# forme voulue selon le regard : en face le mur, vers le haut la rampe, vers le bas l étage
static func regard(pitch: float, avant := MUR) -> int:
	if pitch > (0.12 if avant == RAMPE else 0.2): return RAMPE
	if pitch < (-0.24 if avant == ETAGE else -0.34): return ETAGE
	return MUR

# où la pièce va se placer
static func pose(f: Fighter, fo: int) -> Transform3D:
	var av := Vector3(sin(f.yaw), 0, cos(f.yaw))
	var p := f.global_position
	if fo == RAMPE:      # la pente passe sous ses pieds : on enchaîne les rampes sans marche
		return Transform3D(Basis.from_euler(Vector3(-PENTE, f.yaw, 0)), p - av * 0.8 - Vector3(0, 0.8 * tan(PENTE) + 0.02, 0))
	if fo == ETAGE:
		return Transform3D(Basis.from_euler(Vector3(0, f.yaw, 0)), p - av * 1.3 + Vector3(0, 0.03, 0))
	var e := f.get_world_3d().direct_space_state
	var o := p + Vector3(0, 1.1, 0)
	var sans: Array[RID] = [f.get_rid()]
	if f.ride_rid.is_valid(): sans.append(f.ride_rid)
	var h := e.intersect_ray(PhysicsRayQueryParameters3D.create(o, o + av * PORTEE, 1, sans))
	var d := PORTEE
	if h and (h.normal as Vector3).y < 0.6: d = maxf(o.distance_to(h.position) - 0.2, 1.4)
	var c := o + av * (d - R)
	var b := p + av * d
	var g := e.intersect_ray(PhysicsRayQueryParameters3D.create(b + Vector3.UP * 2.5, b + Vector3.DOWN * 4.0, 1, sans))
	if g: c.y = (g.position as Vector3).y + 1.45
	return Transform3D(Basis.from_euler(Vector3(-clampf(f.pitch * 0.5, -0.2, 0.2), f.yaw, 0)), c)

# couche de déplacement réservée à un camp ; sans équipe, seul le joueur a la sienne
static func couche(f: Fighter) -> int: return 1 << (8 + f.team)

func _init(f: Fighter, fo: int, n: int) -> void:
	porteur = f
	forme = fo
	num = n

func _ready() -> void:
	add_to_group("ecrans")
	top_level = true
	collision_layer = 0
	collision_mask = 0

func leve(ou: Transform3D) -> void:
	var g := _fabrique(forme)
	var col := BLEU if porteur is Player or porteur.team == Duel.NOUS else ROUGE
	_mort = (g[3] as PackedFloat32Array).duplicate()
	_pv.resize(_mort.size())
	_pv.fill(PV)
	_mesh = MeshInstance3D.new()
	_mesh.mesh = g[0]
	_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_mat = matiere(col, forme)
	_mat.set_shader_parameter("mort", _mort)
	_mesh.material_override = _mat
	add_child(_mesh)
	_sh = ConcavePolygonShape3D.new()
	_sh.backface_collision = true
	_cs = CollisionShape3D.new()
	_cs.shape = _sh
	add_child(_cs)
	_lampe = OmniLight3D.new()
	_lampe.omni_range = 6.0
	_lampe.light_color = col
	_lampe.light_energy = 0.0
	_lampe.position = _milieu() + (Vector3.ZERO if forme == MUR else Vector3(0, 0.8, 0))
	add_child(_lampe)
	global_transform = ou
	_depart = ou.affine_inverse() * (porteur.global_position + Vector3(0, porteur.h * 0.65, 0))
	if forme != MUR:      # son camp pourra marcher dessus
		var bit := couche(porteur)
		for f: Fighter in get_tree().get_nodes_in_group("fighters"):
			if f == porteur or f.allied(porteur): f.collision_mask |= bit
	_place()
	_son = Sfx.attach("ecran", self, 2.0, 9.0)
	_son.position = _milieu()

func _milieu() -> Vector3: return _pt(forme, Vector2(0, TAILLE[forme].y * 0.5))

func baisse() -> void:
	if fini: return
	fini = true
	collision_layer = 0
	remove_from_group("ecrans")
	queue_free()

func protege(f: Fighter) -> bool: return f != null and is_instance_valid(porteur) and (f == porteur or f.allied(porteur))

# pendant le vol : de la main à sa place, de plus en plus grand
func _place() -> void:
	var k := 1.0 - pow(1.0 - clampf(age / VOL, 0.0, 1.0), 2.0)
	var e := lerpf(0.1, 1.0, k)
	_mesh.transform = Transform3D(Basis.from_scale(Vector3.ONE * e), (_depart - _milieu() * e).lerp(Vector3.ZERO, k))

# la collision suit les alvéoles encore en place
func _refait() -> void:
	var g := _fabrique(forme)
	var n := 0
	var l := PackedVector3Array()
	for k in _mort.size():
		if _mort[k] > age:
			n += 1
			l.append_array(g[2][k])
	if n == _debout: return
	_debout = n
	if n == 0:
		collision_layer = 0
		_cs.disabled = true
		return
	_sh.set_faces(l)
	collision_layer = 2 | (0 if forme == MUR else couche(porteur))

func _physics_process(dt: float) -> void:
	var a0 := age
	age += dt
	if age < VOL: return
	if a0 < VOL: _eclat = 1.0
	if a0 < FIN[forme] - 0.5 and age >= FIN[forme] - 0.5: Sfx.at("ecran_fin", to_global(_milieu()), -2.0, 1.0, 8.0)
	_refait()
	if _debout == 0 and age > 1.0 + _derniere(): baisse()

func _derniere() -> float:
	var m := 0.0
	for v in _mort: m = maxf(m, v)
	return m

func _process(dt: float) -> void:
	if age < VOL + 0.1: _place()
	_eclat = maxf(0.0, _eclat - dt * 3.0)
	_coup_t = minf(1.0, _coup_t + dt * 2.2)
	_lampe.light_energy = (0.8 + 2.0 * _eclat) * clampf(float(_debout) / _mort.size(), 0.0, 1.0)
	_mat.set_shader_parameter("t", age)
	_mat.set_shader_parameter("eclat", _eclat)
	_mat.set_shader_parameter("coup_t", _coup_t)

# un tir arrêté au point p : il use l alvéole touchée, puis ses voisines
func absorb(p: Vector3, dmg: float) -> void:
	var l := global_transform.affine_inverse() * p
	_coup_t = 0.0
	_eclat = maxf(_eclat, 0.4)
	_mat.set_shader_parameter("coup", l)
	Fx.spark(p, (global_transform.basis * (l if forme == MUR else Vector3.UP)).normalized(), _lampe.light_color.lightened(0.3))
	Sfx.at("dome_hit", p, -1.0, 1.15, 10.0)
	if porteur is Player: (porteur as Player)._rumble(0.3, 0.2, 0.06)
	if Net.client(): return      # l hôte décide de ce qui se détache (trou)
	var cs: PackedVector3Array = _fabrique(forme)[1]
	var ot := PackedInt32Array()
	while dmg > 0.0:
		var b := -1
		var bd := 1.6
		for k in cs.size():
			var d := cs[k].distance_to(l)
			if _mort[k] > age and d < bd:
				bd = d
				b = k
		if b < 0 or _pv[b] <= 0.0: break
		var pris := minf(dmg, _pv[b])
		_pv[b] -= pris
		dmg -= pris
		if _pv[b] <= 0.0:
			_mort[b] = age - 0.001      # nettement avant : arrondie, l heure pourrait sinon passer après maintenant
			ot.append(b)
	_dit(ot)

# ce point est-il sur la nappe ?
func touche(p: Vector3) -> bool:
	var l := global_transform.affine_inverse() * p
	for c in _fabrique(forme)[1] as PackedVector3Array:
		if c.distance_to(l) < C * 1.3: return true
	return false

func _dit(ot: PackedInt32Array) -> void:
	if ot.is_empty(): return
	_mat.set_shader_parameter("mort", _mort)
	if Net.maitre(): Net.envoie(0, ["trou", porteur.nid, num, ot])

func trou(ot: PackedInt32Array) -> void:
	for k in ot:
		if k >= 0 and k < _mort.size(): _mort[k] = minf(_mort[k], age - 0.001)
	_mat.set_shader_parameter("mort", _mort)

# un tir : premier obstacle rencontré. Les boucliers ne l arrêtent que s ils protègent celui qu il allait toucher ;
# un robot de l autre camp caché derrière n est pas à l abri
static func rayon(e: PhysicsDirectSpaceState3D, q: PhysicsRayQueryParameters3D) -> Dictionary:
	var vus: Array[Dictionary] = []
	var sans := q.exclude
	for i in 12:
		var h := e.intersect_ray(q)
		if h and h.collider is Ecran:
			vus.append(h)
			sans.append((h.collider as Ecran).get_rid())
			q.exclude = sans
			continue
		if vus.is_empty(): return h
		if h:
			var c: Object = h.collider
			var but := c as Fighter
			if c is Node and (c as Node).get_parent() is Buggy: but = ((c as Node).get_parent() as Buggy).rider
			elif but == null and not c.has_method("hurt"): return vus[0]      # décor : l impact se voit sur le bouclier
			for v in vus:
				if (v.collider as Ecran).protege(but): return v
			return h
		return vus[0]
	return vus[0]

# souffle d une explosion en « de » : arrêté si un bouclier de son camp est entre les deux
static func abrite(f: Fighter, de: Vector3) -> bool:
	var q := PhysicsRayQueryParameters3D.create(de + Vector3.UP * 0.2, f.global_position + Vector3(0, f.h * 0.5, 0), 2)
	var sans: Array[RID] = []
	for i in 12:
		var h := f.get_world_3d().direct_space_state.intersect_ray(q)
		if not h: return false
		if h.collider is Ecran and (h.collider as Ecran).protege(f): return true
		sans.append(h.rid)
		q.exclude = sans
	return false

# une explosion arrache les alvéoles proches
static func souffle(tree: SceneTree, p: Vector3, r := 2.6) -> void:
	if Net.client(): return
	for e: Ecran in tree.get_nodes_in_group("ecrans"):
		var l := e.global_transform.affine_inverse() * p
		var cs: PackedVector3Array = _fabrique(e.forme)[1]
		var ot := PackedInt32Array()
		for k in cs.size():
			if e._mort[k] > e.age and cs[k].distance_to(l) < r:
				e._mort[k] = e.age - 0.001
				ot.append(k)
		e._dit(ot)
