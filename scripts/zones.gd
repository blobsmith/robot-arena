class_name Zones
extends Node3D
# Décors des zones de la carte Mars (créations originales, en formes simples avec collisions) :
#   Base Arès (centre)      : modules d'habitation reliés, dôme-serre, hangar, champ de panneaux solaires,
#                             conteneurs, réservoirs, mât de communication
#   Pas de Tir (sud-ouest)  : dalle de béton, fusée sur son socle, tour de lancement, sphères de carburant, projecteurs
#   Mine de Fer (nord)      : fosse en gradins, derrick de forage, convoyeur, usine de traitement, tas de minerai, camion
#   Cratère Rouge (sud)     : rover d'exploration au fond du cratère
#   Mer de Dunes (nord-ouest) : capsule écrasée, parachute, débris

var mars: Mars
var _mats := {}
var tex: Texture2D

func _init(m: Mars) -> void:
	mars = m

func _ready() -> void:
	tex = mars.detail_tex
	_base_ares()
	_pas_de_tir()
	_mine()
	_cratere_rouge()
	_mer_de_dunes()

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
	cs.shape = mesh.create_trimesh_shape() if col == "trimesh" else mesh.create_convex_shape(true, true)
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
# Module d'habitation visitable : tube creux couché, sas avec porte coulissante sur le côté (+X local),
# rampe jusqu'au sol, intérieur meublé (couchettes, table, casiers, console) et une arme à ramasser.
# Repère local du module : axe du tube = Z, centre du tube à l'origine, plancher à y = FLOOR.
const HAB_R := 2.8
const HAB_FLOOR := -1.4
const HAB_DOOR_Z := 0.9          # demi-largeur de l'ouverture
const HAB_DOOR_TOP := 1.8        # haut de l'ouverture (y local)

func _habitat(c: Vector3, yaw: float, len := 10.0) -> void:
	var r := HAB_R
	var hab := Node3D.new()
	hab.position = Vector3(c.x, c.y + r + 1.0, c.z)
	hab.rotation.y = yaw
	add_child(hab)
	var out_m := mat("hab_out", Color("e6e2d8"), 0.5, 0.1)
	out_m.cull_mode = BaseMaterial3D.CULL_DISABLED
	var in_m := mat("hab_in", Color("c9ccd1"), 0.7, 0.05)
	in_m.cull_mode = BaseMaterial3D.CULL_DISABLED
	var floor_m := mat("hab_floor", Color("55585e"), 0.85, 0.3)
	var dk := dark()
	var org := orange()
	# coque : trois tronçons (celui du milieu a l ouverture de la porte)
	var a0 := asin(HAB_FLOOR / r)          # bas de l ouverture (niveau du plancher)
	var a1 := asin(HAB_DOOR_TOP / r)       # haut de l ouverture
	for sec in [[-len / 2, -HAB_DOOR_Z, 0.0, TAU], [-HAB_DOOR_Z, HAB_DOOR_Z, a1, a0 + TAU], [HAB_DOOR_Z, len / 2, 0.0, TAU]]:
		var shell := _tube_mesh(r, sec[0], sec[1], sec[2], sec[3], false)
		var b := _hab_part(hab, shell, out_m, Vector3.ZERO, Vector3.ZERO, "trimesh")
		((b.get_child(1) as CollisionShape3D).shape as ConcavePolygonShape3D).backface_collision = true
		_hab_part(hab, _tube_mesh(r - 0.08, sec[0], sec[1], sec[2], sec[3], true), in_m, Vector3.ZERO, Vector3.ZERO, "none")
	# fonds (murs pleins aux deux bouts) + calottes décoratives à l extérieur
	for e: float in [-1.0, 1.0]:
		_hab_part(hab, cyl(r, 0.12, 28), in_m, Vector3(0, 0, e * len / 2), Vector3(PI / 2, 0, 0))
		_hab_part(hab, sphere(r, true), out_m, Vector3(0, 0, e * len / 2), Vector3(e * PI / 2, 0, 0), "none", Vector3(1, 0.45, 1))   # demi-calotte tournée vers l extérieur
		var rz := e * (len / 2 - 0.6)
		_hab_part(hab, _tube_mesh(r + 0.04, rz - 0.18, rz + 0.18, 0.0, TAU, false), org, Vector3.ZERO, Vector3.ZERO, "none")   # anneau (bande, pas un disque plein)
	# hublots lumineux (traversent la coque : visibles dedans et dehors), interrompus par la porte
	var win := lamp(Color("ffe9b8"))
	for s: float in [-1.0, 1.0]:
		var segs := [[-len * 0.35, len * 0.35]] if s < 0 else [[-len * 0.35, -1.3], [1.3, len * 0.35]]
		for sg in segs:
			_hab_part(hab, box(Vector3(0.2, 0.5, sg[1] - sg[0])), win, Vector3(s * (r - 0.05) * cos(0.15), r * sin(0.15) + 0.1, (sg[0] + sg[1]) / 2), Vector3(0, 0, s * 0.15), "none")
	# plancher
	var hw := sqrt(r * r - HAB_FLOOR * HAB_FLOOR)
	_hab_part(hab, box(Vector3(hw * 2, 0.12, len - 0.1)), floor_m, Vector3(0, HAB_FLOOR - 0.06, 0))
	for k in int(len / 1.2):
		_hab_part(hab, box(Vector3(hw * 2 - 0.2, 0.01, 0.04)), dk, Vector3(0, HAB_FLOOR + 0.005, -len / 2 + 0.6 + k * 1.2), Vector3.ZERO, "none")
	# pieds
	for e: float in [-1.0, 1.0]:
		for s: float in [-1.0, 1.0]:
			var p := hab.to_global(Vector3(s * r * 0.7, 0, e * len * 0.35))
			p.y = gy(p.x, p.z)
			beam(p, Vector3(p.x, hab.position.y - r * 0.6, p.z), 0.25, metal())
	# ---- sas : couloir couvert jusqu à la porte extérieure
	var sx0 := 2.0
	var sx1 := r + 1.7
	var sh := 3.3
	var sl := sx1 - sx0
	_hab_part(hab, box(Vector3(sl, 0.2, HAB_DOOR_Z * 2 + 0.32)), floor_m, Vector3(sx0 + sl / 2, HAB_FLOOR - 0.106, 0))
	_hab_part(hab, box(Vector3(sl, 0.2, HAB_DOOR_Z * 2 + 0.32)), out_m, Vector3(sx0 + sl / 2, HAB_FLOOR + sh + 0.1, 0))
	for s: float in [-1.0, 1.0]:
		_hab_part(hab, box(Vector3(sl, sh, 0.16)), out_m, Vector3(sx0 + sl / 2, HAB_FLOOR + sh / 2, s * (HAB_DOOR_Z + 0.08)))
		_hab_part(hab, box(Vector3(0.06, sh, 0.18)), org, Vector3(sx1 - 0.02, HAB_FLOOR + sh / 2, s * (HAB_DOOR_Z + 0.08)), Vector3.ZERO, "none")
	_hab_part(hab, box(Vector3(0.12, 0.12, 4.4)), dk, Vector3(sx1 + 0.2, HAB_FLOOR + sh + 0.06, -1.1), Vector3.ZERO, "none")   # rail
	var sas_l := OmniLight3D.new()
	sas_l.position = Vector3(sx0 + sl / 2, HAB_FLOOR + sh - 0.4, 0)
	sas_l.light_color = Color("cfe8ff")
	sas_l.light_energy = 0.8
	sas_l.omni_range = 3.0
	hab.add_child(sas_l)
	var door := SlideDoor.make(hab, Vector3(sx1 + 0.09, HAB_FLOOR, 0), Vector3(HAB_DOOR_Z * 2 + 0.3, sh, 0.14), HAB_DOOR_Z * 2 + 0.4, white(), org)
	door.rotation.y = PI / 2
	# ---- rampe jusqu au sol
	var top := hab.position.y + HAB_FLOOR
	var L := 4.0
	var drop := 0.0
	for it in 3:
		var gp := hab.to_global(Vector3(sx1 + L, 0, 0))
		drop = top - gy(gp.x, gp.z)
		L = clampf(drop * 2.1, 1.0, 9.0)
	if drop > 0.1:
		var ang := atan2(drop, L)
		var rl := sqrt(L * L + drop * drop)
		_hab_part(hab, box(Vector3(rl + 0.3, 0.3, 2.2)), floor_m, Vector3(sx1 + L / 2, HAB_FLOOR - drop / 2 - 0.15, 0), Vector3(0, 0, -ang))
		for s: float in [-1.0, 1.0]:
			_hab_part(hab, box(Vector3(rl, 0.06, 0.06)), org, Vector3(sx1 + L / 2, HAB_FLOOR - drop / 2 + 0.9, s * 1.08), Vector3(0, 0, -ang), "none")
	# ---- intérieur
	var lt := lamp()
	for e: float in [-1.0, 1.0]:
		_hab_part(hab, box(Vector3(0.5, 0.05, len * 0.3)), lt, Vector3(0, r - 0.12, e * len * 0.22), Vector3.ZERO, "none")
		var il := OmniLight3D.new()
		il.position = Vector3(0, r - 0.8, e * len * 0.22)
		il.light_color = Color("dfeaff")
		il.light_energy = 1.3
		il.omni_range = 5.5
		il.shadow_enabled = e > 0
		hab.add_child(il)
	var fy := HAB_FLOOR
	var bed_m := mat("bunk", Color("3c5a7a"), 0.9)
	# couchettes superposées côté opposé à la porte
	for k in 2:
		var bz := -len / 2 + 1.4 + k * 2.3
		for lvl in 2:
			var y := fy + 0.45 + lvl * 1.3
			_hab_part(hab, box(Vector3(0.95, 0.12, 2.0)), dk, Vector3(-1.75, y, bz))
			_hab_part(hab, box(Vector3(0.85, 0.14, 1.9)), bed_m, Vector3(-1.75, y + 0.13, bz), Vector3.ZERO, "none")
		for pz: float in [-0.95, 0.95]:
			_hab_part(hab, box(Vector3(0.06, 1.95, 0.06)), metal(), Vector3(-1.3, fy + 0.97, bz + pz), Vector3.ZERO, "none")
	# table et tabourets
	var tz := len / 2 - 2.2
	_hab_part(hab, box(Vector3(1.0, 0.08, 1.6)), white(), Vector3(-0.9, fy + 0.85, tz))
	_hab_part(hab, cyl(0.08, 0.8, 8), metal(), Vector3(-0.9, fy + 0.4, tz), Vector3.ZERO, "none")
	for sz: float in [-0.6, 0.6]:
		_hab_part(hab, cyl(0.22, 0.06, 12), org, Vector3(-0.1, fy + 0.5, tz + sz), Vector3.ZERO, "none")
		_hab_part(hab, cyl(0.04, 0.5, 6), metal(), Vector3(-0.1, fy + 0.25, tz + sz), Vector3.ZERO, "none")
	# casiers contre le fond +Z
	for k in 4:
		var lx := -1.5 + k * 0.75
		_hab_part(hab, box(Vector3(0.7, 2.0, 0.5)), mat("locker", Color("7d8590"), 0.5, 0.5), Vector3(lx, fy + 1.0, len / 2 - 0.35))
		_hab_part(hab, box(Vector3(0.5, 0.05, 0.02)), org, Vector3(lx, fy + 1.6, len / 2 - 0.6), Vector3.ZERO, "none")
	# console et écran contre le fond -Z
	_hab_part(hab, box(Vector3(1.8, 0.9, 0.6)), dk, Vector3(0.6, fy + 0.45, -len / 2 + 0.4))
	_hab_part(hab, box(Vector3(1.6, 0.8, 0.04)), lamp(Color("49c2ff")), Vector3(0.6, fy + 1.6, -len / 2 + 0.1), Vector3.ZERO, "none")
	# borne de recharge des boucliers, dans le coin près des casiers
	ShieldStation.place(hab, Vector3(1.75, fy, len / 2 - 0.7))
	# une arme à ramasser au milieu du module (posée une fois les collisions en place)
	var lp := hab.to_global(Vector3(0.4, fy + 0.3, -0.8))
	var kinds := ["smg", "ar", "pump", "sniper", "mg"]
	var it := Weapons.new_weapon(kinds[randi() % kinds.size()], randi_range(1, 3))
	get_tree().create_timer(1.5, false).timeout.connect(func(): Pickup.spawn(self, it, lp))

# pièce rattachée au module (repère local du module)
func _hab_part(root: Node3D, mesh: Mesh, m: Material, pos: Vector3, rot := Vector3.ZERO, col := "convex", scl := Vector3.ONE) -> Node3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = m
	mi.scale = scl
	if col == "none":
		mi.position = pos
		mi.rotation = rot
		root.add_child(mi)
		return mi
	var b := StaticBody3D.new()
	b.position = pos
	b.rotation = rot
	b.add_child(mi)
	var cs := CollisionShape3D.new()
	cs.shape = mesh.create_trimesh_shape() if col == "trimesh" else mesh.create_convex_shape(true, true)
	cs.scale = scl
	b.add_child(cs)
	root.add_child(b)
	return b

# morceau de tube le long de Z (angles dans le plan XY : x = cos, y = sin), normales vers l extérieur ou l intérieur
func _tube_mesh(r: float, z0: float, z1: float, a0: float, a1: float, inward: bool) -> ArrayMesh:
	var seg := maxi(4, int(ceil((a1 - a0) / TAU * 32)))
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var idx := PackedInt32Array()
	for k in seg + 1:
		var a := a0 + (a1 - a0) * k / seg
		var d := Vector3(cos(a), sin(a), 0)
		for z in [z0, z1]:
			v.append(Vector3(d.x * r, d.y * r, z))
			n.append(-d if inward else d)
	for k in seg:
		var i := k * 2
		idx.append_array([i, i + 2, i + 1, i + 1, i + 2, i + 3])
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v
	arr[Mesh.ARRAY_NORMAL] = n
	arr[Mesh.ARRAY_INDEX] = idx
	var am := ArrayMesh.new()
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return am

func _base_ares() -> void:
	var g := gy(0, 0)
	# trois modules d'habitation reliés par un tunnel
	_habitat(Vector3(-26, g, 6), 0.0)
	_habitat(Vector3(-26, g, 22), 0.0)
	_habitat(Vector3(-14, g, 30), PI / 2, 8.0)
	part(cyl(1.0, 6.0, 16), metal(), Vector3(-26, g + 3.3, 14), Vector3(PI / 2, 0, 0))
	# dôme-serre en verre, plantes lumineuses à l'intérieur
	var dc := Vector3(-2, g, 34)
	part(cyl(6.4, 0.6, 32), concrete(), dc + Vector3(0, 0.3, 0))
	part(sphere(6.0, true), glass(), dc + Vector3(0, 0.6, 0), Vector3.ZERO, "convex")
	for i in 4:
		part(box(Vector3(7.0, 0.5, 0.9)), mat("plant", Color("3f8f3a"), 0.8, 0.0, 0.6), dc + Vector3(0, 1.0, -3.0 + i * 2.0), Vector3.ZERO, "none")
	beam(dc + Vector3(0, 0.6, 0), dc + Vector3(0, 6.6, 0), 0.15, metal(), false)
	# hangar en arc, ouvert aux deux bouts, avec un rover garé
	_hangar(Vector3(24, g, 20))
	_rover(Vector3(24, gy(24, 22), 22), 0.3, 0.8)
	# champ de panneaux solaires orientés vers le soleil
	for i in 4:
		for j in 4:
			var p := Vector3(14 + i * 4.5, 0, -14 - j * 3.6)
			p.y = gy(p.x, p.z)
			beam(p, p + Vector3(0, 1.3, 0), 0.15, metal())
			part(box(Vector3(3.6, 0.08, 2.2)), mat("solar", Color("1b2a4c"), 0.15, 0.7), p + Vector3(0, 1.45, 0), Vector3(0, 0, -0.45))
	# conteneurs empilés
	var cols := [Color("e2692a"), Color("e6e2d8"), Color("2f8f8a"), Color("8a8d93"), Color("c9a227")]
	var cp := [Vector3(6, 0, -32), Vector3(6, 0, -35), Vector3(6, 2.6, -33.5), Vector3(13, 0, -33), Vector3(-4, 0, -34)]
	for i in cp.size():
		var p: Vector3 = cp[i]
		p.y += gy(p.x, p.z) + 1.3
		part(box(Vector3(6, 2.6, 2.4)), mat("cont%d" % i, cols[i], 0.6, 0.4), p, Vector3(0, 0.05 * i, 0))
	# réservoirs
	for i in 3:
		var p := Vector3(-14 + i * 4.0, 0, -26)
		p.y = gy(p.x, p.z)
		part(cyl(1.6, 6.0), white(), p + Vector3(0, 3.0, 0))
		part(sphere(1.6, true), white(), p + Vector3(0, 6.0, 0))
		part(cyl(1.65, 0.3), orange(), p + Vector3(0, 4.5, 0), Vector3.ZERO, "none")
	beam(Vector3(-14, g + 1.0, -24.3), Vector3(-6, g + 1.0, -24.3), 0.3, metal())
	# mât de communication avec parabole et voyant
	var mp := Vector3(-34, gy(-34, -10), -10)
	beam(mp, mp + Vector3(0, 15, 0), 0.4, metal())
	for k in 4:
		var a := k * TAU / 4 + 0.4
		beam(mp + Vector3(0, 10, 0), mp + Vector3(cos(a) * 5, 0, sin(a) * 5), 0.06, dark(), false)
	part(sphere(2.0, true), white(), mp + Vector3(0.6, 12.0, 0), Vector3(0, 0, PI / 2 + 0.5), "none", Vector3(1, 0.35, 1))
	part(sphere(0.2), lamp(Color("ff3b2e")), mp + Vector3(0, 15.2, 0), Vector3.ZERO, "none")

# hangar : demi-tube (maillage maison), on peut entrer dedans
func _hangar(c: Vector3) -> void:
	var r := 6.0
	var len := 14.0
	var seg := 24
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var idx := PackedInt32Array()
	for k in seg + 1:
		var a := PI * k / seg
		var d := Vector3(cos(a), sin(a), 0)
		for e: float in [-1.0, 1.0]:
			v.append(Vector3(d.x * r, d.y * r, e * len / 2))
			n.append(d)
	for k in seg:
		var i := k * 2
		idx.append_array([i, i + 2, i + 1, i + 1, i + 2, i + 3])
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v
	arr[Mesh.ARRAY_NORMAL] = n
	arr[Mesh.ARRAY_INDEX] = idx
	var am := ArrayMesh.new()
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	var hm := mat("hangar", Color("9a9ca2"), 0.45, 0.7)
	hm.cull_mode = BaseMaterial3D.CULL_DISABLED
	var b := part(am, hm, c, Vector3(0, 0.3, 0), "trimesh")
	((b.get_child(1) as CollisionShape3D).shape as ConcavePolygonShape3D).backface_collision = true
	part(box(Vector3(12.4, 0.2, 14.4)), concrete(), c + Vector3(0, 0.1, 0), Vector3(0, 0.3, 0))
	# arceaux
	for e: float in [-1.0, 0.0, 1.0]:
		for k in 8:
			var a0 := PI * k / 8
			var a1 := PI * (k + 1) / 8
			var bb := Basis(Vector3.UP, 0.3)
			beam(c + bb * Vector3(cos(a0) * (r + 0.1), sin(a0) * (r + 0.1), e * len / 2), c + bb * Vector3(cos(a1) * (r + 0.1), sin(a1) * (r + 0.1), e * len / 2), 0.3, orange(), false)

# ================= ROVER D'EXPLORATION (générique, original) =================
func _rover(p: Vector3, yaw: float, k := 1.0) -> void:
	var root := Node3D.new()
	root.position = p
	root.rotation.y = yaw
	root.scale = Vector3.ONE * k
	add_child(root)
	_sub(root, box(Vector3(2.0, 0.6, 2.8)), white(), Vector3(0, 1.3, 0))
	_sub(root, box(Vector3(2.05, 0.12, 2.85)), mat("gold", Color("c9a227"), 0.3, 0.9), Vector3(0, 1.0, 0))
	_sub(root, box(Vector3(0.9, 0.7, 0.6)), dark(), Vector3(0, 1.4, -1.6), Vector3(0.3, 0, 0))   # générateur à l'arrière
	for f in 6:
		_sub(root, box(Vector3(1.2, 0.6, 0.04)), metal(), Vector3(0, 1.4, -1.45 - f * 0.08), Vector3(0.3, 0, 0))
	for sx: float in [-1.0, 1.0]:
		_sub(root, box(Vector3(0.12, 0.12, 2.6)), metal(), Vector3(sx * 1.15, 0.85, 0), Vector3(0.12 * sx, 0, 0))
		for z: float in [-1.1, 0.0, 1.1]:
			_sub(root, cyl(0.42, 0.36, 18), mat("tire", Color("6f6a64"), 0.7, 0.6), Vector3(sx * 1.35, 0.42, z), Vector3(0, 0, PI / 2))
	# mât et tête de caméras
	_sub(root, cyl(0.07, 1.6, 10), white(), Vector3(0.6, 2.4, 1.0))
	_sub(root, box(Vector3(0.6, 0.3, 0.35)), white(), Vector3(0.6, 3.25, 1.0))
	_sub(root, cyl(0.08, 0.06, 12), lamp(Color("6fd3ff")), Vector3(0.45, 3.28, 1.2), Vector3(PI / 2, 0, 0))
	_sub(root, cyl(0.08, 0.06, 12), lamp(Color("6fd3ff")), Vector3(0.75, 3.28, 1.2), Vector3(PI / 2, 0, 0))
	# bras articulé à l'avant
	_sub(root, box(Vector3(0.12, 0.12, 1.0)), metal(), Vector3(-0.5, 1.1, 1.8), Vector3(0.4, 0, 0))
	_sub(root, cyl(0.18, 0.3, 12), dark(), Vector3(-0.5, 0.75, 2.2))
	# antenne plate
	_sub(root, cyl(0.35, 0.05, 16), white(), Vector3(-0.6, 1.75, -0.5))
	# collision simple
	var b := StaticBody3D.new()
	b.position = p + Vector3(0, 1.0 * k, 0)
	b.rotation.y = yaw
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(3.0, 1.6, 3.4) * k
	cs.shape = bs
	b.add_child(cs)
	add_child(b)

# ================= PAS DE TIR =================
func _pas_de_tir() -> void:
	var c := Mars.PAD
	var g := mars.pad_y
	part(box(Vector3(34, 0.6, 34)), concrete(), Vector3(c.x, g + 0.1, c.y))
	# fosse d'évacuation des flammes
	part(box(Vector3(6, 0.1, 16)), mat("scorch", Color("1e1a18"), 1.0), Vector3(c.x, g + 0.42, c.y + 6), Vector3.ZERO, "none")
	# socle : 4 piliers + plateau
	var top := g + 5.0
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			part(box(Vector3(1.4, 4.6, 1.4)), concrete(), Vector3(c.x + sx * 3.5, g + 2.7, c.y + sz * 3.5))
	part(box(Vector3(9, 0.6, 9)), dark(), Vector3(c.x, top, c.y))
	# la fusée elle-même est construite par Endgame (elle décolle en fin de partie)
	# tour de lancement en treillis avec bras d'accès
	var tw := Vector3(c.x + 8.0, g + 0.4, c.y)
	var tws := 1.8
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			beam(tw + Vector3(sx * tws, 0, sz * tws), tw + Vector3(sx * tws, 38, sz * tws), 0.35, orange())
	for y in range(3, 39, 3):
		for e in [[Vector3(-1, 0, -1), Vector3(1, 0, -1)], [Vector3(1, 0, -1), Vector3(1, 0, 1)], [Vector3(1, 0, 1), Vector3(-1, 0, 1)], [Vector3(-1, 0, 1), Vector3(-1, 0, -1)]]:
			beam(tw + e[0] * tws + Vector3(0, y, 0), tw + e[1] * tws + Vector3(0, y, 0), 0.18, orange(), false)
		beam(tw + Vector3(-tws, y - 3, -tws), tw + Vector3(tws, y, tws), 0.12, dark(), false)
	for y: float in [16.0, 27.0]:
		part(box(Vector3(5.0, 0.4, 1.4)), dark(), tw + Vector3(-4.3, y, 0))
		part(box(Vector3(3.6, 3.6, 0.3)), dark(), tw + Vector3(0, y + 1.8, 0), Vector3.ZERO, "none")
	part(sphere(0.3), lamp(Color("ff3b2e")), tw + Vector3(0, 38.6, 0), Vector3.ZERO, "none")
	# sphères de carburant sur pieds
	for i in 2:
		var p := Vector3(c.x - 12.0, g + 4.4, c.y - 10 + i * 8.0)
		part(sphere(3.0), white(), p)
		for k in 4:
			var a := k * TAU / 4
			beam(p + Vector3(cos(a) * 2.2, -1.5, sin(a) * 2.2), Vector3(p.x + cos(a) * 2.8, g + 0.4, p.z + sin(a) * 2.8), 0.25, metal())
		beam(p + Vector3(3.0, -2.5, 0), Vector3(c.x - 3.5, g + 2.0, p.z * 0.5 + c.y * 0.5), 0.3, metal())
	# projecteurs
	for k in 4:
		var a := k * TAU / 4 + PI / 4
		var p := Vector3(c.x + cos(a) * 15.5, g + 0.4, c.y + sin(a) * 15.5)
		beam(p, p + Vector3(0, 9, 0), 0.25, dark())
		part(box(Vector3(1.6, 0.8, 0.4)), lamp(Color("fff2d0")), p + Vector3(0, 9.3, 0), Vector3(0, -a + PI / 2, 0), "none")

# ================= MINE DE FER =================
func _mine() -> void:
	var c := Mars.MINE
	var g := mars.mine_y
	var bottom := g - 4.5
	# derrick de forage au centre de la fosse
	var dc := Vector3(c.x, bottom, c.y)
	part(box(Vector3(6, 0.5, 6)), dark(), dc + Vector3(0, 0.25, 0))
	for k in 4:
		var a := k * TAU / 4 + PI / 4
		beam(dc + Vector3(cos(a) * 2.8, 0.5, sin(a) * 2.8), dc + Vector3(0, 16, 0), 0.35, rust())
	for y: float in [4.0, 8.0, 12.0]:
		var rr := 2.8 * (1.0 - y / 16.0)
		for k in 4:
			var a0 := k * TAU / 4 + PI / 4
			var a1 := (k + 1) * TAU / 4 + PI / 4
			beam(dc + Vector3(cos(a0) * rr, y, sin(a0) * rr), dc + Vector3(cos(a1) * rr, y, sin(a1) * rr), 0.15, rust(), false)
	part(cyl(0.25, 14.0, 10), metal(), dc + Vector3(0, 7.5, 0), Vector3.ZERO, "none")
	part(box(Vector3(2.0, 1.4, 2.0)), orange(), dc + Vector3(0, 1.2, 0))
	part(sphere(0.3), lamp(Color("ffb02e")), dc + Vector3(0, 16.3, 0), Vector3.ZERO, "none")
	# tas de minerai sombre
	var ore := mat("ore", Color("3a1f16"), 0.9, 0.35)
	for p: Vector3 in [Vector3(-7, 0, 5), Vector3(6, 0, -6), Vector3(-5, 0, -7)]:
		var q := dc + p
		part(cyl(0.0, 2.2, 10, 3.2), ore, Vector3(q.x, gy(q.x, q.z) + 1.0, q.z))
	# convoyeur incliné : du fond de la fosse jusqu'à l'usine (on peut marcher dessus)
	var a := dc + Vector3(4.0, 1.4, 0)
	var b := Vector3(c.x + 30.0, g + 6.0, c.y)
	var d := b - a
	var mid := (a + b) / 2
	var ang := atan2(d.y, Vector2(d.x, d.z).length())
	part(box(Vector3(d.length(), 0.25, 1.6)), mat("belt", Color("262628"), 0.9), mid, Vector3(0, 0, ang))
	for s: float in [-1.0, 1.0]:
		part(box(Vector3(d.length(), 0.5, 0.12)), orange(), mid + Vector3(0, 0.2, s * 0.86), Vector3(0, 0, ang), "none")
	for k in 7:
		var p := a + d * (k + 0.5) / 7.0
		var gyp := gy(p.x, p.z)
		if p.y - gyp > 0.6: beam(Vector3(p.x, gyp, p.z), p - Vector3(0, 0.2, 0), 0.25, metal())
	# usine de traitement + cheminée
	var u := Vector3(c.x + 36.0, 0, c.y)
	u.y = gy(u.x, u.z)
	part(box(Vector3(10, 8, 9)), rust(), u + Vector3(0, 4, 0))
	part(box(Vector3(10.2, 0.4, 9.2)), orange(), u + Vector3(0, 6.5, 0), Vector3.ZERO, "none")
	part(cyl(0.0, 3.0, 12, 2.4), metal(), u + Vector3(-5.5, 8.0, 0), Vector3(PI, 0, 0))   # trémie
	part(cyl(0.9, 16.0, 16), dark(), u + Vector3(3, 12, 2.5))
	part(cyl(0.95, 0.4, 16), lamp(Color("ff6a1a")), u + Vector3(3, 20.1, 2.5), Vector3.ZERO, "none")
	for w in 3:
		part(box(Vector3(0.05, 1.0, 1.6)), lamp(Color("ffd18a")), u + Vector3(5.03, 4.5, -3 + w * 3.0), Vector3.ZERO, "none")
	# camion-benne
	_truck(Vector3(c.x - 24, gy(c.x - 24, c.y + 8), c.y + 8), 0.8)

func _truck(p: Vector3, yaw: float) -> void:
	var root := StaticBody3D.new()
	root.position = p
	root.rotation.y = yaw
	add_child(root)
	var y := mat("yellow", Color("e0a526"), 0.5, 0.3)
	_sub(root, box(Vector3(3.6, 1.0, 7.0)), dark(), Vector3(0, 1.8, 0))
	_sub(root, box(Vector3(3.8, 2.2, 4.6)), y, Vector3(0, 3.3, -1.0), Vector3(-0.08, 0, 0))   # benne
	_sub(root, box(Vector3(3.0, 2.0, 1.8)), y, Vector3(0, 3.2, 2.4))                        # cabine
	_sub(root, box(Vector3(2.4, 0.8, 0.05)), lamp(Color("9fd8ff")), Vector3(0, 3.6, 3.31))
	for sx: float in [-1.0, 1.0]:
		for z: float in [-2.3, 2.3]:
			_sub(root, cyl(1.1, 0.9, 18), mat("tire", Color("6f6a64"), 0.7, 0.6), Vector3(sx * 1.9, 1.1, z), Vector3(0, 0, PI / 2))
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(4.6, 4.4, 7.2)
	cs.shape = bs
	cs.position.y = 2.3
	root.add_child(cs)

# ================= CRATÈRE ROUGE =================
func _cratere_rouge() -> void:
	var c := Vector2(20, -130)
	_rover(Vector3(c.x + 3, gy(c.x + 3, c.y - 2), c.y - 2), 2.2, 1.25)
	# instruments laissés sur place
	for k in 3:
		var a := k * 2.1
		var p := Vector3(c.x + cos(a) * 7, 0, c.y + sin(a) * 7)
		p.y = gy(p.x, p.z)
		beam(p, p + Vector3(0, 1.4, 0), 0.08, metal())
		part(box(Vector3(0.6, 0.35, 0.6)), white(), p + Vector3(0, 1.55, 0))
		part(sphere(0.09), lamp(Color("6fd3ff")), p + Vector3(0, 1.8, 0), Vector3.ZERO, "none")

# ================= MER DE DUNES : capsule écrasée =================
func _mer_de_dunes() -> void:
	var c := Vector3(-120, 0, 105)
	c.y = gy(c.x, c.z)
	var tilt := Vector3(0.6, 0.8, 0.25)
	var cap := part(cyl(1.3, 3.6, 28, 2.7), mat("capsule", Color("d9d4c7"), 0.6, 0.3), c + Vector3(0, 1.0, 0), tilt)
	var hs := part(cyl(2.8, 0.5, 28), mat("heatshield", Color("2a2220"), 0.95), Vector3.ZERO, Vector3.ZERO, "none")
	hs.reparent(cap, false)
	hs.position = Vector3(0, -2.0, 0)
	var win := part(cyl(0.3, 0.1, 16), lamp(Color("ffcf8a")), Vector3.ZERO, Vector3.ZERO, "none")
	win.reparent(cap, false)
	win.position = Vector3(0, 0.6, 1.92)
	win.rotation = Vector3(PI / 2 + 0.33, 0, 0)
	# parachute déployé sur le sable (tissu ondulé, rayures orange et blanches)
	var pw := 18
	var ph := 12
	var v := PackedVector3Array()
	var cols := PackedColorArray()
	var idx := PackedInt32Array()
	var org := c + Vector3(6, 0, 4)
	for j in ph + 1:
		for i in pw + 1:
			var x := org.x + i * 0.9
			var z := org.z + j * 0.9 + sin(i * 0.7) * 0.6
			var y := gy(x, z) + 0.12 + 0.25 * sin(i * 1.3 + j * 0.9) * sin(j * 0.6)
			v.append(Vector3(x, y, z))
			cols.append(Color("e2692a") if (i / 3) % 2 == 0 else Color("efe9df"))
	for j in ph:
		for i in pw:
			var a := j * (pw + 1) + i
			idx.append_array([a, a + 1, a + pw + 1, a + 1, a + pw + 2, a + pw + 1])
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v
	arr[Mesh.ARRAY_COLOR] = cols
	arr[Mesh.ARRAY_INDEX] = idx
	var st := SurfaceTool.new()
	st.create_from_arrays(arr)
	st.generate_normals()
	var cloth := StandardMaterial3D.new()
	cloth.vertex_color_use_as_albedo = true
	cloth.roughness = 0.9
	cloth.cull_mode = BaseMaterial3D.CULL_DISABLED
	var cm := MeshInstance3D.new()
	cm.mesh = st.commit()
	cm.material_override = cloth
	add_child(cm)
	# suspentes entre la capsule et le parachute
	for k in 5:
		beam(c + Vector3(0.5, 2.6, 0.6), org + Vector3(0.2, gy(org.x, org.z + k * 2.5) - org.y + 0.2, k * 2.5), 0.03, mat("rope", Color("d8d0c0"), 0.9), false)
	# débris
	var rng := RandomNumberGenerator.new()
	rng.seed = 77
	for k in 10:
		var p := c + Vector3(rng.randf_range(-14, 6), 0, rng.randf_range(-12, -2))
		p.y = gy(p.x, p.z) + 0.1
		part(box(Vector3(rng.randf_range(0.4, 1.6), 0.08, rng.randf_range(0.3, 1.0))), metal() if k % 2 else mat("capsule", Color("d9d4c7"), 0.6, 0.3), p, Vector3(rng.randf_range(-0.4, 0.4), rng.randf() * TAU, rng.randf_range(-0.4, 0.4)), "none")
