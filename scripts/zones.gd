class_name Zones
extends Node3D
# Décors des zones de la carte Mars (créations originales, en formes simples avec collisions) :
#   Base Arès (est)         : forteresse de commandement (BatForteresse), champ de panneaux solaires,
#                             conteneurs, réservoirs
#   Pas de Tir (sud-ouest)  : dalle de béton, fusée sur son socle, tour de lancement (LaunchTower), sphères de carburant, projecteurs
#   Mine de Fer (nord)      : fosse en gradins, usine d extraction et son tapis (BatUsine), tas de minerai, camion foreur (MineTruck)
#   Lac Gelé (nord-est)     : trois plateformes de forage et leur usine de pompage sur la rive nord (BatRaffinerie, BatPlateforme)
#   Station de Transmission (coin sud-est de la carte) : grand radar et salle de contrôle (BatStation)
#   Cratère Rouge (sud)     : le rover y attend (voir Endgame), rien d autre pour ne pas gêner son départ
#   Mer de Dunes (nord-ouest) : capsule écrasée, parachute, débris (CrashCapsule)

var mars: Mars
var _mats := {}
var tex: Texture2D
var tower: LaunchTower
const CONT := [Vector3(118, 0, 53), Vector3(118, 0, 56), Vector3(118, 2.6, 54.5), Vector3(119, 0, 61), Vector3(119, 0, 47)]

func _init(m: Mars) -> void:
	mars = m

func _ready() -> void:
	tex = mars.detail_tex
	_usine_robots()
	_base_ares()
	_pas_de_tir()
	_mine()
	_mer_de_dunes()
	_station()
	_pompage()
	_dress()

# textures peintes sur les bâtiments
func _dress() -> void:
	BuildingSkin.add_probe(self, Vector3(40, gy(40, 46) + 9.0, 46))
	for i in 3: BuildingSkin.dress("reservoir", self, Vector3(114, 32 + i * 4.0, 1))
	for p: Vector3 in CONT: BuildingSkin.dress("conteneur", self, Vector3(p.x, p.z, 0.5))
	for i in 2: BuildingSkin.dress("sphere_carburant", self, Vector3(Mars.PAD.x - 30.5, Mars.PAD.y - 10 + i * 8.0, 1))
	BuildingSkin.wear(self, _mats)      # et l usure sur tout le reste (rampes, barres, tuyaux, derrick...)

# ---------------- usine de construction de robots, au centre (ses quatre sorties sont des SpawnModule)
func _usine_robots() -> void:
	var u := BatRobots.new()
	u.position = Vector3(Mars.CENTRE.x, gy(Mars.CENTRE.x, Mars.CENTRE.y) + 0.02, Mars.CENTRE.y)
	add_child(u)

# ---------------- station de transmission, au sud-est
func _station() -> void:
	var s := BatStation.new()
	s.position = Vector3(Mars.STATION.x, gy(Mars.STATION.x, Mars.STATION.y) + 0.02, Mars.STATION.y)
	s.rotation.y = -PI / 2
	add_child(s)

# ---------------- plateformes de forage sur le lac et usine de pompage
func _pompage() -> void:
	var u := BatRaffinerie.new()
	u.position = Vector3(Mars.LAKE.x, Mars.LAKE_Y, Mars.LAKE.y)
	add_child(u)

# ---------------- outils
func mat(key: String, c: Color, rough := 0.6, metal := 0.0, emit := 0.0, alpha := 1.0) -> StandardMaterial3D:
	if _mats.has(key): return _mats[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(c, alpha)
	m.roughness = rough
	m.metallic = metal
	if emit > 0:
		m.emission_enabled = true
		m.emission = c
		m.emission_energy_multiplier = emit
	if alpha < 1.0:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
	elif emit == 0.0 and key in ["concrete", "rust", "metal", "dark", "ore", "hangar", "heatshield"]:
		m.detail_enabled = true
		m.detail_albedo = tex
		m.detail_blend_mode = BaseMaterial3D.BLEND_MODE_MUL
		m.uv1_triplanar = true
		m.uv1_world_triplanar = true
		m.uv1_scale = Vector3.ONE * 0.3
	_mats[key] = m
	return m

func white() -> StandardMaterial3D: return mat("white", Color("e6e2d8"), 0.5, 0.1)
func metal() -> StandardMaterial3D: return mat("metal", Color("8a8d93"), 0.4, 0.8)
func dark() -> StandardMaterial3D: return mat("dark", Color("34373d"), 0.5, 0.6)
func orange() -> StandardMaterial3D: return mat("orange", Color("e2692a"), 0.5, 0.1)
func rust() -> StandardMaterial3D: return mat("rust", Color("7a3f24"), 0.85, 0.3)
func concrete() -> StandardMaterial3D: return mat("concrete", Color("a39a8c"), 0.95)
# béton en plaques ; avec grille : fosse à flammes sous la navette
func slab(centre: Vector2, grille: Vector2) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/pad.gdshader")
	BuildingSkin._make_noise()
	m.set_shader_parameter("bruit", BuildingSkin._noise)
	m.set_shader_parameter("centre", centre)
	m.set_shader_parameter("grille", grille)
	if not Mars.lune(): m.set_shader_parameter("beton", Color("a08a78"))
	return m
func glass() -> StandardMaterial3D: return mat("glass", Color(0.55, 0.85, 0.8), 0.05, 0.2, 0.0, 0.3)
func lamp(c := Color("bfe6ff")) -> StandardMaterial3D: return mat("lamp" + c.to_html(), c, 0.3, 0.0, 3.0)

func box(s: Vector3) -> BoxMesh:
	var b := BoxMesh.new()
	b.size = s
	return b

func cyl(r: float, h: float, seg := 20, r2 := -1.0) -> CylinderMesh:
	var c := CylinderMesh.new()
	c.top_radius = r
	c.bottom_radius = r if r2 < 0 else r2
	c.height = h
	c.radial_segments = seg
	c.rings = 1
	return c

func sphere(r: float, half := false) -> SphereMesh:
	var s := SphereMesh.new()
	s.radius = r
	s.height = r if half else r * 2
	s.is_hemisphere = half
	return s

# collision d une pièce pleine : boîte exacte (la forme simplifiée d une grande dalle gonfle de plusieurs dizaines de cm)
static func solid(mesh: Mesh) -> Shape3D:
	if mesh is BoxMesh:
		var b := BoxShape3D.new()
		b.size = (mesh as BoxMesh).size
		return b
	return mesh.create_convex_shape(true, false)

# pièce de décor : maillage + collision (convexe, « trimesh » pour les formes creuses, ou aucune)
func part(mesh: Mesh, m: Material, pos: Vector3, rot := Vector3.ZERO, col := "convex", scl := Vector3.ONE) -> Node3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = m
	if col == "none":
		mi.position = pos
		mi.rotation = rot
		mi.scale = scl
		add_child(mi)
		return mi
	var b := StaticBody3D.new()
	b.position = pos
	b.rotation = rot
	mi.scale = scl
	b.add_child(mi)
	var cs := CollisionShape3D.new()
	cs.shape = mesh.create_trimesh_shape() if col == "trimesh" else solid(mesh)
	cs.scale = scl
	b.add_child(cs)
	add_child(b)
	return b

func _sub(root: Node3D, mesh: Mesh, m: Material, pos: Vector3, rot := Vector3.ZERO) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = m
	mi.position = pos
	mi.rotation = rot
	root.add_child(mi)

func gy(x: float, z: float) -> float:
	return mars.ground_y(x, z)

# poutre entre deux points (structures en treillis)
func beam(a: Vector3, b: Vector3, w: float, m: Material, col := true) -> void:
	var d := b - a
	var mi := MeshInstance3D.new()
	mi.mesh = box(Vector3(w, d.length(), w))
	mi.material_override = m
	var t := Transform3D(Basis(Quaternion(Vector3.UP, d.normalized())), (a + b) / 2)
	if not col:
		mi.transform = t
		add_child(mi)
		return
	var sb := StaticBody3D.new()
	sb.transform = t
	sb.add_child(mi)
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(w, d.length(), w)
	cs.shape = bs
	sb.add_child(cs)
	add_child(sb)

# ================= BASE ARÈS =================
func _base_ares() -> void:
	var g := gy(Mars.BASE.x, Mars.BASE.y)
	# forteresse de commandement : on peut entrer dans le hall, il y a trois bornes de bouclier et trois armes
	var f := BatForteresse.new()
	f.position = Vector3(Mars.BASE.x, g + 0.02, Mars.BASE.y)
	f.rotation.y = -PI / 2
	add_child(f)
	for p: Vector3 in [Vector3(-3.4, 0.2, 2.6), Vector3(3.4, 0.2, 2.6), Vector3(-3.6, 0.2, 9.6)]: ShieldStation.place(f, p)
	var kinds := ["smg", "ar", "pump", "sniper", "mg"]
	for z: float in [4.0, 8.0, 12.0]:
		var it := Weapons.new_weapon(kinds[randi() % kinds.size()], randi_range(1, 3))
		var lp := f.transform * Vector3(1.6 if z == 8.0 else -1.2, 0.5, z)
		get_tree().create_timer(1.5, false).timeout.connect(func(): Pickup.spawn(self, it, lp))      # une fois les collisions en place
	# champ de panneaux solaires orientés vers le soleil
	for i in 4:
		for j in 4:
			var p := Vector3(109 + j * 3.9, 0, 66 + i * 4.5)
			p.y = gy(p.x, p.z)
			beam(p, p + Vector3(0, 1.3, 0), 0.15, metal())
			part(box(Vector3(3.6, 0.08, 2.2)), BaseLunaire._panneau("16305e", Vector2(0.52, 0.52), 0.35, 0.16, 0.0, 2, "0b0b0c", 0.0, 0.18), p + Vector3(0, 1.45, 0), Vector3(0, 0, 0.45))
	# conteneurs empilés
	var cols := [Color("e2692a"), Color("e6e2d8"), Color("2f8f8a"), Color("8a8d93"), Color("c9a227")]
	for i in CONT.size():
		var p: Vector3 = CONT[i]
		p.y += gy(p.x, p.z) + 1.3
		part(box(Vector3(6, 2.6, 2.4)), mat("cont%d" % i, cols[i], 0.6, 0.4), p, Vector3(0, 0.05 * i, 0))
	# réservoirs
	for i in 3:
		var p := Vector3(114, 0, 32 + i * 4.0)
		p.y = gy(p.x, p.z)
		part(cyl(1.6, 6.0), white(), p + Vector3(0, 3.0, 0))
		part(sphere(1.6, true), white(), p + Vector3(0, 6.0, 0))
		part(cyl(1.65, 0.3), orange(), p + Vector3(0, 4.5, 0), Vector3.ZERO, "none")
	beam(Vector3(112.3, g + 1.0, 32), Vector3(112.3, g + 1.0, 40), 0.3, metal())

# ================= PAS DE TIR =================
func _pas_de_tir() -> void:
	var c := Mars.PAD
	var g := mars.pad_y
	part(box(Vector3(78, 3.0, 62)), slab(c, Vector2(17, 10)), Vector3(c.x + 4.0, g - 1.1, c.y))
	# la navette elle-même est construite par Endgame (elle est posée sur ses pieds et décolle en fin de partie)
	tower = LaunchTower.new()
	tower.position = Vector3(c.x, g + 0.4, c.y)
	add_child(tower)
	# sphères de carburant sur pieds
	for i in 2:
		var p := Vector3(c.x - 30.5, g + 4.4, c.y - 10 + i * 8.0)
		part(sphere(3.0), white(), p)
		for k in 4:
			var a := k * TAU / 4
			beam(p + Vector3(cos(a) * 2.2, -1.5, sin(a) * 2.2), Vector3(p.x + cos(a) * 2.8, g + 0.4, p.z + sin(a) * 2.8), 0.25, metal())
		beam(p + Vector3(1.6, -2.5, 0), Vector3(p.x + 3.2, g + 0.4, p.z), 0.3, metal())
	# projecteurs
	for k in 4:
		var a := k * TAU / 4 + PI / 4
		var p := Vector3(c.x + cos(a) * 34.0, g + 0.4, c.y + sin(a) * 41.0)
		beam(p, p + Vector3(0, 14, 0), 0.35, dark())
		part(box(Vector3(1.6, 0.8, 0.4)), lamp(Color("fff2d0")), p + Vector3(0, 14.3, 0), Vector3(0, -a + PI / 2, 0), "none")

# ================= MINE DE FER =================
func _mine() -> void:
	var c := Mars.MINE
	var g := mars.mine_y
	var bottom := g - 4.5
	var dc := Vector3(c.x, bottom, c.y)
	# tas de minerai sombre
	var hs := 11
	for p: Vector3 in [Vector3(-5, 0, 2.2), Vector3(0.8, 0, 5.4), Vector3(-1.6, 0, -5.2)]:
		var q := dc + p
		var low := gy(q.x, q.z)
		var relief := func(x: float, z: float) -> float: return gy(q.x + x, q.z + z) - low      # le tas épouse la pente
		part(HardSurface.heap(3.0, 1.9, hs, relief), HardSurface.ore_material(), Vector3(q.x, low, q.z), Vector3.ZERO, "none")
		var corps := StaticBody3D.new()
		var cs := CollisionShape3D.new()
		cs.shape = HardSurface.heap(3.0, 1.9, hs, relief, false).create_trimesh_shape()
		corps.position = Vector3(q.x, low, q.z)
		corps.add_child(cs)
		add_child(corps)
		var lu := OmniLight3D.new()            # lueur violette du minerai sur le sol autour
		lu.light_color = Color(0.55, 0.22, 1.0)
		lu.light_energy = 0.5
		lu.omni_range = 6.5
		lu.position = Vector3(q.x, low + 2.9, q.z)
		lu.distance_fade_enabled = true
		lu.distance_fade_begin = 70.0
		lu.distance_fade_length = 15.0
		add_child(lu)
		hs += 1
	# usine d extraction, façade vers la fosse ; son tapis descend jusqu au fond
	var u := BatUsine.new()
	var o := Mars.USINE
	u.position = Vector3(o.x, g + 0.02, o.y)
	u.rotation.y = -PI / 2
	u.fosse = true
	u.sol = func(x: float, z: float) -> float: return gy(o.x - z, o.y + x) - g
	add_child(u)
	_truck(Mars.CAMION, -PI / 4)

# camion posé sur la pente : le châssis suit le plan moyen du sol, chaque train de chenilles suit le relief sous lui
func _truck(c: Vector2, yaw: float) -> void:
	var t := MineTruck.new()
	var p := Vector3(c.x, 0, c.y)
	var b := Basis(Vector3.UP, yaw)
	var h: Array[float] = []
	for w: Vector3 in MineTruck.TRAINS:
		var q := p + b * w
		h.append((gy(q.x, q.z) * 2.0 + gy(q.x + b.z.x * 1.6, q.z + b.z.z * 1.6) + gy(q.x - b.z.x * 1.6, q.z - b.z.z * 1.6)) / 4.0)
	var ax := Vector3(5.7, (h[1] + h[3] - h[0] - h[2]) / 2.0, 0).normalized()
	var az := Vector3(0, (h[0] + h[1] - h[2] - h[3]) / 2.0, 6.8)
	var up := az.cross(ax).normalized()
	t.basis = b * Basis(ax, up, ax.cross(up))
	t.position = Vector3(p.x, (h[0] + h[1] + h[2] + h[3]) / 4.0 + az.y / 6.8 * 0.3 - 0.06, p.z)
	for i in 4:
		var w: Vector3 = MineTruck.TRAINS[i]
		var av := t.transform * (w + Vector3(0, 0, 1.6))
		var ar := t.transform * (w - Vector3(0, 0, 1.6))
		var da := gy(av.x, av.z) - av.y
		var dr := gy(ar.x, ar.z) - ar.y
		t.debat[i] = clampf((da + dr) / 2.0 - 0.05, -0.4, 0.4)
		t.pente[i] = clampf(atan2(dr - da, 3.2), -0.2, 0.2)
	add_child(t)

# ================= MER DE DUNES : capsule écrasée =================
func _mer_de_dunes() -> void:
	var w := CrashCapsule.new()
	w.zones = self
	w.position = Vector3(-120, gy(-120, 105), 105)
	add_child(w)
