class_name Mars
extends Node3D
# Carte martienne (400 m × 400 m) : régolithe ocre, collines, cratères, mesas aux flancs striés,
# mer de dunes, lac gelé dans une cuvette (la glace fait glisser), rochers et blocs de glace.
# Le terrain est calculé une fois (hauteur tous les 1 m) : maillage + forme de collision HeightMap.

const MAP := 200            # demi-taille de la carte
const N := 2 * MAP + 1      # points par côté
const LIMITE := 200.0       # au-delà le robot perd le signal (voir SignalPerdu) ; le sol, lui, continue (voir Lointain)
const LAKE := Vector2(95, -75)
const LAKE_R := 34.0
const LAKE_Y := -1.5        # niveau de la glace
const MESAS := [[Vector2(-125, -95), 30.0, 17.0], [Vector2(55, 140), 24.0, 12.0], [Vector2(150, 40), 20.0, 21.0]]
const CRATERS := [[Vector2(-40, 85), 22.0, 6.0], [Vector2(-150, 20), 14.0, 4.0], [Vector2(20, -130), 30.0, 8.0],
	[Vector2(158, -112), 12.0, 3.5], [Vector2(-80, -20), 9.0, 2.5], [Vector2(-64, 32), 7.0, 2.0], [Vector2(-20, -60), 11.0, 3.0]]
const DUNES := Vector2(-115, 110)
# zones nommées : [nom, centre, rayon] (le nom s affiche quand on y entre)
const ZONES := [["Base Arès", BASE, 46.0], ["Pas de Tir", Vector2(-60, -122), 44.0],
	["Usine de Robots", CENTRE, 42.0], ["Mine de Fer", Vector2(-10, 140), 38.0], ["Cratère Rouge", Vector2(20, -130), 34.0],
	["Laboratoire Cryogénique", LABO, 29.0], ["Mer de Dunes", Vector2(-115, 110), 75.0], ["Lac Gelé", Vector2(95, -75), 46.0], ["Station de Transmission", STATION - Vector2(0, 3), 43.0], ["Usine de Pompage", RAFF, 31.0]]
# couleurs et lumière de chaque planète (Settings.planet)
const LOOKS := [
	{"sky_top": Color("8a5a3c"), "sky_hor": Color("d9a878"), "sky_bot": Color("5a3420"), "fog": Color("cf9a6c"), "fog_d": 0.0055,
		"sun": Color("fff0dc"), "sun_e": 1.5, "sun_h": 42.0, "amb": 0.9, "rock": Color(0.62, 0.36, 0.24),
		"map_lo": Color("5a2616"), "map_hi": Color("e8b07a"), "dust": Color(0.75, 0.53, 0.37), "haze": Color(0.86, 0.56, 0.36)},
	{"sky_top": Color("000000"), "sky_hor": Color("000000"), "sky_bot": Color("000000"), "fog": Color("101114"), "fog_d": 0.0,
		"sun": Color("ffffff"), "sun_e": 2.6, "sun_h": 34.0, "amb": 0.24, "rock": Color(1.0, 0.92, 0.84),
		"map_lo": Color("2a2a2d"), "map_hi": Color("d6d6d8"), "dust": Color(0.6, 0.6, 0.62), "haze": Color(0.0, 0.0, 0.0)}]
static func look() -> Dictionary:
	return LOOKS[Settings.planet]
static func lune() -> bool:
	return Settings.planet == 1
const GROUND_LAYER := 4     # les cercles au sol (chauffages, météorites) ne se projettent que sur le terrain
const SOL_LUNE := "res://assets/sols/lune/"
const BASE := Vector2(88, 46)       # forteresse ; sa façade regarde le centre de la carte (-X)
const PAD := Vector2(-60, -122)      # dalle du pas de tir (terrain aplani)
const MINE := Vector2(-10, 140)      # fosse en gradins de la mine
# constructions : le terrain est aplani sous chacune (voir _plots)
# les quatre premières places « usine » sont les bras de l usine de robots : point du bras à BRAS mètres du centre
const CENTRE := Vector2(0, 0)        # usine de robots, entrée vers la mine (+Z)
const BRAS := 22.0
const SPAWNS := [Vector2(17.336, 13.545), Vector2(-18.021, -12.619), Vector2(-17.336, 13.545), Vector2(-10, -78), Vector2(18.021, -12.619),
	Vector2(-92, 55), Vector2(58, 98), Vector2(-60, -60), Vector2(40, -88), Vector2(-150, -30),
	Vector2(122, -12), Vector2(-84, 132)]
# quel bâtiment sur chaque emplacement (voir SpawnModule) et place à aplanir : [rayon plat, rayon du raccord, décalage vers la façade]
const SORTIES := ["usine", "usine", "usine", "hangar", "usine", "silo", "berceau", "hangar", "hangar", "silo", "silo", "berceau"]
const PLACES := {"berceau": [11.0, 17.0, 0.0], "silo": [16.0, 22.0, 0.0], "hangar": [18.5, 25.0, 1.0]}
const TURRETS := [Vector2(55, 22), Vector2(55, 72), Vector2(-46, -104), Vector2(-2, 112), Vector2(36, -128)]
const LABO := Vector2(-63, 163)      # laboratoire cryogénique (on y prend la boîte) ; façade au soleil (-X), voir BatLabo
const LABO_SOL := Rect2(-77, 132, 32, 56)
const USINE := Vector2(26, 144)       # usine de la mine, dos à la falaise, façade vers la fosse (-X)
const USINE_SOL := Rect2(10, 122, 25, 42)      # sol aplani dessous
const STATION := Vector2(130, 126)     # station de transmission, tournée comme la forteresse : façade au soleil (-X)
const STATION_SOL := Rect2(107, 86, 47, 77)
const RAFF := Vector2(95, -141)        # usine de pompage, au nord du lac, face aux plateformes de forage (+Z)
const RAFF_SOL := Rect2(67, -161, 56, 39)
const RAFF_Y := LAKE_Y + 2.5
const CAMION := Vector2(16, 114)     # foreur garé au bord de la fosse
const SOLEIL := Vector2(-50, 58)     # d où vient la lumière : elle éclaire les façades de la forteresse et de l usine
static func base(x: float, z: float) -> Vector2: return Vector2(BASE.x - z, BASE.y + x)      # du repère de la forteresse à la carte
var _built := PackedByteArray()      # 1 : case aplanie sous une construction (pas de rochers)
var pad_y := 0.0
var base_y := 0.0
var mine_y := 0.0
var loin: Lointain

var big := FastNoiseLite.new()
var det := FastNoiseLite.new()
var warp := FastNoiseLite.new()
signal terrain_changed(r: Rect2i)   # zone (en cases) modifiée par dig()

var heights := PackedFloat32Array()
var _verts := PackedVector3Array()
var _norms := PackedVector3Array()
var _idx := PackedInt32Array()
var _mesh: ArrayMesh
var _shape: HeightMapShape3D
var _body: StaticBody3D
var detail_tex: NoiseTexture2D

func _init() -> void:
	big.seed = 3
	big.frequency = 0.005
	big.fractal_octaves = 5
	det.seed = 11
	det.frequency = 0.045
	det.fractal_octaves = 3
	warp.seed = 5
	warp.frequency = 0.012
	for i in 25: base_y += big.get_noise_2d(BASE.x - 32 + (i % 5) * 16, BASE.y - 32 + (i / 5) * 16) * 10.0 / 25.0
	pad_y = _raw(PAD.x, PAD.y)
	mine_y = _raw(MINE.x, MINE.y)

func _ready() -> void:
	detail_tex = NoiseTexture2D.new()
	detail_tex.width = 512
	detail_tex.height = 512
	detail_tex.seamless = true
	detail_tex.generate_mipmaps = true
	var dn := FastNoiseLite.new()
	dn.frequency = 0.012
	dn.fractal_octaves = 5
	detail_tex.noise = dn
	_terrain()
	_lake()
	_rocks()
	if lune():      # la planète géante, et l anneau dont notre lune fait partie
		var g := Geante.new()
		add_child(g)
		g.placer(Geante.SOL, Vector3(SOLEIL.x, look().sun_h, SOLEIL.y), -0.36, 2350.0)

# ---------------- hauteur du sol (sans le maillage)
func lake_d(x: float, z: float) -> float:
	var p := Vector2(x, z) - LAKE
	var a := p.angle()
	var r := LAKE_R * (1.0 + 0.22 * big.get_noise_2d(cos(a) * 60.0 + 400.0, sin(a) * 60.0))
	return p.length() / r

func height(x: float, z: float) -> float:
	var h := _raw(x, z)
	# pas de tir : grande zone plate
	var dp := Vector2(x, z).distance_to(PAD)
	if dp < 62.0: h = lerpf(h, pad_y, 1.0 - smoothstep(51.0, 62.0, dp))
	# mine : fosse en gradins (3 marches de 1,5 m, fond plat)
	var dm := Vector2(x, z).distance_to(MINE)
	if dm < 40.0:
		h = lerpf(h, mine_y, 1.0 - smoothstep(26.0, 38.0, dm))
		if dm < 22.0:
			var u := 1.0 - dm / 22.0
			var v := minf(u * 4.0 + 0.6, 3.99)      # fond plat sous le derrick
			var step := floorf(v)
			var f := clampf((v - step) * 3.0, 0.0, 1.0)
			h = mine_y - (step - 1.0 + f) * 1.5 if step >= 1.0 else h
	return h

func _raw(x: float, z: float) -> float:
	var h := big.get_noise_2d(x, z) * 10.0 + det.get_noise_2d(x, z) * 0.9
	# mer de dunes : longues crêtes ondulées
	var dd := Vector2(x, z).distance_to(DUNES) / 85.0
	if dd < 1.0:
		var w := 1.0 - smoothstep(0.55, 1.0, dd)
		var u := x * 0.55 + z * 0.83 + warp.get_noise_2d(x, z) * 22.0
		h += w * (pow(absf(sin(u * 0.09)), 1.6) * 3.2 + 0.6 * sin(u * 0.31))
	# base : zone plate sous tous les bâtiments
	h = lerpf(h, base_y, 1.0 - smoothstep(42.0, 60.0, Vector2(x, z).distance_to(BASE)))
	# mesas : plateaux aux bords abrupts
	for m in MESAS:
		var c: Vector2 = m[0]
		var d := Vector2(x, z).distance_to(c) / (m[1] as float) + warp.get_noise_2d(x * 2.0, z * 2.0) * 0.12
		if d < 1.05:
			var t := 1.0 - smoothstep(0.86, 1.02, d)
			h = lerpf(h, maxf(h, (m[2] as float) + det.get_noise_2d(x, z) * 0.8), t)
	# cratères : cuvette + bourrelet
	for c in CRATERS:
		var d := Vector2(x, z).distance_to(c[0]) / (c[1] as float)
		if d < 2.2:
			var dep: float = c[2]
			var rim := dep * 0.4 * exp(-pow((d - 1.0) / 0.28, 2.0))
			if d < 1.0:
				h = lerpf(h, h * 0.3, 1.0 - d) + dep * (d * d - 1.0) + dep * 0.4 * exp(-pow((d - 1.0) / 0.28, 2.0))
			else:
				h += rim
	# lac gelé : alentours aplanis, cuvette sous la glace
	var ld := lake_d(x, z)
	if ld < 2.3:
		h = lerpf(h, LAKE_Y + 1.2, 1.0 - smoothstep(1.0, 2.3, ld))
		if ld < 1.12:
			h = lerpf(LAKE_Y - 2.5, LAKE_Y + 1.2, smoothstep(0.85, 1.12, ld))
	return h

# zones bâties (pas de rochers) : base, pas de tir, mine, fond du cratère rouge
func in_zone_build(x: float, z: float) -> bool:
	var p := Vector2(x, z)
	if _built.size() and _built[clampi(roundi(z) + MAP, 0, N - 1) * N + clampi(roundi(x) + MAP, 0, N - 1)]: return true
	return p.distance_to(CENTRE) < 43 or p.distance_to(BASE) < 48 or STATION_SOL.has_point(p) or RAFF_SOL.has_point(p) or LABO_SOL.grow(4.0).has_point(p) or p.distance_to(CAMION) < 11 or p.distance_to(PAD) < 58 or p.distance_to(MINE) < 40 or p.distance_to(Vector2(20, -130)) < 18 or p.distance_to(Vector2(-120, 105)) < 22

func zone_at(x: float, z: float) -> String:
	for zn in ZONES:
		if Vector2(x, z).distance_to(zn[1]) < zn[2]: return zn[0]
	return ""

func ground_y(x: float, z: float) -> float:
	if loin and maxf(absf(x), absf(z)) > MAP: return loin.hauteur(x, z)
	var i := clampi(roundi(x) + MAP, 0, N - 1)
	var j := clampi(roundi(z) + MAP, 0, N - 1)
	var h := heights[j * N + i] if heights.size() else height(x, z)
	if lake_d(x, z) < 1.1: h = maxf(h, LAKE_Y)   # sur la glace, pas dessous
	return h

# ---------------- maillage + collision
func _terrain() -> void:
	heights.resize(N * N)
	for j in N:
		for i in N:
			heights[j * N + i] = height(i - MAP, j - MAP)
	_plots()
	loin = Lointain.new(self)
	add_child(loin)
	for j in N:      # le bord rejoint le sol lointain
		for i in N:
			var e := maxi(absi(i - MAP), absi(j - MAP))
			if e > MAP - 12: heights[j * N + i] = lerpf(heights[j * N + i], loin.hauteur(i - MAP, j - MAP), smoothstep(MAP - 12.0, MAP, e))
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	verts.resize(N * N)
	norms.resize(N * N)
	for j in N:
		for i in N:
			var k := j * N + i
			verts[k] = Vector3(i - MAP, heights[k], j - MAP)
			var hl := heights[k - 1] if i > 0 else loin.hauteur(-MAP - 1, j - MAP)
			var hr := heights[k + 1] if i < N - 1 else loin.hauteur(MAP + 1, j - MAP)
			var hd := heights[k - N] if j > 0 else loin.hauteur(i - MAP, -MAP - 1)
			var hu := heights[k + N] if j < N - 1 else loin.hauteur(i - MAP, MAP + 1)
			norms[k] = Vector3(hl - hr, 2.0, hd - hu).normalized()
	var idx := PackedInt32Array()
	idx.resize((N - 1) * (N - 1) * 6)
	var n := 0
	for j in N - 1:
		for i in N - 1:
			var a := j * N + i
			idx[n] = a; idx[n + 1] = a + 1; idx[n + 2] = a + N
			idx[n + 3] = a + 1; idx[n + 4] = a + N + 1; idx[n + 5] = a + N
			n += 6
	_verts = verts
	_norms = norms
	_idx = idx
	var mesh := ArrayMesh.new()
	_mesh = mesh
	_upload()
	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/moon_ground.gdshader" if lune() else "res://shaders/mars_ground.gdshader")
	if lune():
		for e in [["rock_c", "rocaille_couleur"], ["rock_n", "rocaille_relief"]]:
			mat.set_shader_parameter(e[0], load(SOL_LUNE + e[1] + ".webp"))
		for e in [["crat_n", "crateres_n"], ["grain_n", "poussiere_n"], ["sol", "sol"]]:
			mat.set_shader_parameter(e[0], load(BuildingSkin.FIN + e[1] + ".png"))
	mat.set_shader_parameter("detail", detail_tex)
	mat.set_shader_parameter("lake_c", LAKE)
	mat.set_shader_parameter("lake_r", LAKE_R)
	mat.set_shader_parameter("lake_y", LAKE_Y)
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.layers = 1 | GROUND_LAYER
	var body := StaticBody3D.new()
	body.add_child(mi)
	var shape := HeightMapShape3D.new()
	shape.map_width = N
	shape.map_depth = N
	shape.map_data = heights
	_shape = shape
	_body = body
	var cs := CollisionShape3D.new()
	cs.shape = shape
	body.add_child(cs)
	add_child(body)
	loin.construit(mat)

# plateforme plate sous chaque construction, à la hauteur médiane du sol (une falaise voisine ne compte pas), raccordée en pente douce
func _plots() -> void:
	_built.resize(N * N)
	_built.fill(0)
	var l := []              # [centre, rayon plat, rayon du raccord]
	for p: Vector2 in TURRETS: l.append([p, 3.0, 7.0])
	l.append([CENTRE, 41.0, 56.0])
	for i in SPAWNS.size():
		if SORTIES[i] == "usine": continue
		var e: Array = PLACES[SORTIES[i]]
		l.append([SPAWNS[i] - SPAWNS[i].normalized() * e[2], e[0], e[1]])
	l.append([CAMION, 10.0, 15.0])
	for e: Array in l:
		var c: Vector2 = e[0]
		var plat: float = e[1]
		var bord: float = e[2]
		var i0 := clampi(floori(c.x - bord) + MAP, 0, N - 1)
		var i1 := clampi(ceili(c.x + bord) + MAP, 0, N - 1)
		var j0 := clampi(floori(c.y - bord) + MAP, 0, N - 1)
		var j1 := clampi(ceili(c.y + bord) + MAP, 0, N - 1)
		var hs := PackedFloat32Array()
		for j in range(j0, j1 + 1):
			for i in range(i0, i1 + 1):
				if Vector2(i - MAP, j - MAP).distance_to(c) <= plat:
					hs.append(heights[j * N + i])
		hs.sort()
		var y := hs[hs.size() / 2]
		for j in range(j0, j1 + 1):
			for i in range(i0, i1 + 1):
				var d := Vector2(i - MAP, j - MAP).distance_to(c)
				if d >= bord: continue
				var k := j * N + i
				heights[k] = lerpf(y, heights[k], smoothstep(plat, bord, d))
				if d < plat + 1.0: _built[k] = 1
	# usine de la mine : rectangle à la hauteur du bord de la fosse, taillé dans le pied de la falaise
	for j in range(int(USINE_SOL.position.y) - 7 + MAP, int(USINE_SOL.end.y) + 8 + MAP):
		for i in range(int(USINE_SOL.position.x) - 7 + MAP, int(USINE_SOL.end.x) + 8 + MAP):
			var p := Vector2(i - MAP, j - MAP)
			if p.distance_to(MINE) < 23.0: continue
			var d := p.distance_to(p.clamp(USINE_SOL.position, USINE_SOL.end))
			heights[j * N + i] = lerpf(mine_y, heights[j * N + i], smoothstep(0.0, 6.0, d))
			if d < 1.0: _built[j * N + i] = 1
	_terrasse(STATION_SOL, INF)
	_terrasse(RAFF_SOL, RAFF_Y)
	var vb: Vector2 = SPAWNS[11]      # le berceau est juste à côté : même hauteur, sinon son sol pencherait
	_terrasse(LABO_SOL, heights[(roundi(vb.y) + MAP) * N + roundi(vb.x) + MAP])
	# fosses des silos : le sol passe sous le fond ; la paroi et le mur cachent la pente
	for n in SPAWNS.size():
		if SORTIES[n] != "silo": continue
		var c: Vector2 = SPAWNS[n]
		var y := heights[(roundi(c.y) + MAP) * N + roundi(c.x) + MAP] - BatSilo.FOND - 1.2
		for j in range(roundi(c.y) + MAP - 8, roundi(c.y) + MAP + 9):
			for i in range(roundi(c.x) + MAP - 8, roundi(c.x) + MAP + 9):
				if Vector2(i - MAP, j - MAP).distance_to(c) < 6.9: heights[j * N + i] = y

# aplanit un grand rectangle (y = INF : à la hauteur médiane du sol), raccordé en pente douce
func _terrasse(sol: Rect2, y: float) -> void:
	var hm := PackedFloat32Array()
	for j in range(int(sol.position.y) + MAP, int(sol.end.y) + MAP):
		for i in range(int(sol.position.x) + MAP, int(sol.end.x) + MAP): hm.append(heights[j * N + i])
	hm.sort()
	if y == INF: y = hm[hm.size() / 2]
	for j in range(int(sol.position.y) - 14 + MAP, mini(int(sol.end.y) + 15 + MAP, N)):
		for i in range(int(sol.position.x) - 14 + MAP, int(sol.end.x) + 15 + MAP):
			var p := Vector2(i - MAP, j - MAP)
			if lake_d(p.x, p.y) < 1.12 or p.distance_to(BASE) < 43.0: continue
			var d := p.distance_to(p.clamp(sol.position, sol.end))
			heights[j * N + i] = lerpf(y, heights[j * N + i], smoothstep(1.0, 13.0, d))
			if d < 1.0: _built[j * N + i] = 1

func _upload() -> void:
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = _verts
	arr[Mesh.ARRAY_NORMAL] = _norms
	arr[Mesh.ARRAY_INDEX] = _idx
	_mesh.clear_surfaces()
	_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)

# creuse un cratère (cuvette + bourrelet) : maillage et collision mis à jour
# Renvoie false (rien creusé) si une construction est trop près : elle resterait en l air.
func dig(c: Vector2, r: float, depth: float) -> bool:
	var rim := r * 1.45
	if maxf(absf(c.x), absf(c.y)) + rim > MAP - 2: return false
	var q := PhysicsShapeQueryParameters3D.new()
	var sp := SphereShape3D.new()
	sp.radius = rim + 1.0
	q.shape = sp
	q.transform = Transform3D(Basis.IDENTITY, Vector3(c.x, ground_y(c.x, c.y), c.y))
	q.collision_mask = 1
	q.exclude = [_body.get_rid()]
	var rocks: Array[Node3D] = []
	for hit in get_world_3d().direct_space_state.intersect_shape(q, 64):
		var o = hit.collider
		if o is Node and (o as Node).is_in_group("rocks"):
			if not rocks.has(o): rocks.append(o)
		elif o is StaticBody3D:
			return false
	var before: Array[float] = []
	for rk in rocks: before.append(ground_y(rk.global_position.x, rk.global_position.z))
	var i0 := clampi(floori(c.x - rim) + MAP, 1, N - 2)
	var i1 := clampi(ceili(c.x + rim) + MAP, 1, N - 2)
	var j0 := clampi(floori(c.y - rim) + MAP, 1, N - 2)
	var j1 := clampi(ceili(c.y + rim) + MAP, 1, N - 2)
	var base := ground_y(c.x, c.y)
	for j in range(j0, j1 + 1):
		for i in range(i0, i1 + 1):
			var k := j * N + i
			var d := Vector2(i - MAP, j - MAP).distance_to(c) / r
			if d > 1.45: continue
			var h := heights[k]
			if d < 1.0:
				# fond arrondi, sous le niveau d origine du point d impact
				var bowl := base - depth * (1.0 - d * d)
				h = minf(h, lerpf(bowl, h, smoothstep(0.8, 1.0, d) * 0.5))
			h += depth * 0.3 * exp(-pow((d - 1.05) / 0.17, 2.0))   # bourrelet de terre éjectée
			heights[k] = h
			_verts[k].y = h
	for j in range(maxi(j0 - 1, 1), mini(j1 + 2, N - 1)):
		for i in range(maxi(i0 - 1, 1), mini(i1 + 2, N - 1)):
			var k := j * N + i
			_norms[k] = Vector3(heights[k - 1] - heights[k + 1], 2.0, heights[k - N] - heights[k + N]).normalized()
	_upload()
	_shape.map_data = heights
	terrain_changed.emit(Rect2i(i0 - 1, j0 - 1, i1 - i0 + 3, j1 - j0 + 3))
	# les rochers suivent le sol
	for n in rocks.size():
		var rk := rocks[n]
		rk.global_position.y += ground_y(rk.global_position.x, rk.global_position.z) - before[n]
	return true

# ---------------- lac gelé : disque de glace au contour irrégulier, fissures, blocs de glace
func _lake() -> void:
	var seg := 160
	var verts := PackedVector3Array([Vector3(LAKE.x, LAKE_Y, LAKE.y)])
	var norms := PackedVector3Array([Vector3.UP])
	var idx := PackedInt32Array()
	for rings: float in [0.35, 0.7, 1.08]:
		for s in seg:
			var a := TAU * s / seg
			var dir := Vector2(cos(a), sin(a))
			var r: float = LAKE_R * (1.0 + 0.22 * big.get_noise_2d(cos(a) * 60.0 + 400.0, sin(a) * 60.0)) * rings
			verts.append(Vector3(LAKE.x + dir.x * r, LAKE_Y, LAKE.y + dir.y * r))
			norms.append(Vector3.UP)
	for s in seg:
		var s2 := (s + 1) % seg
		idx.append_array([0, 1 + s, 1 + s2])
		for ring in 2:
			var a0 := 1 + ring * seg
			var a1 := 1 + (ring + 1) * seg
			idx.append_array([a0 + s, a1 + s, a0 + s2, a0 + s2, a1 + s, a1 + s2])
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = verts
	arr[Mesh.ARRAY_NORMAL] = norms
	arr[Mesh.ARRAY_INDEX] = idx
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	var cells := NoiseTexture2D.new()
	cells.width = 1024
	cells.height = 1024
	cells.seamless = true
	var cn := FastNoiseLite.new()
	cn.noise_type = FastNoiseLite.TYPE_CELLULAR
	cn.frequency = 0.02
	cn.cellular_return_type = FastNoiseLite.RETURN_DISTANCE2_SUB
	cn.fractal_type = FastNoiseLite.FRACTAL_NONE
	cells.noise = cn
	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/ice.gdshader")
	mat.set_shader_parameter("detail", detail_tex)
	mat.set_shader_parameter("cells", cells)
	if lune(): mat.set_shader_parameter("dust_col", Vector3(0.5, 0.5, 0.51))
	var body := StaticBody3D.new()
	body.add_to_group("ice")
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	body.add_child(mi)
	var cs := CollisionShape3D.new()
	var sh := mesh.create_trimesh_shape()
	sh.backface_collision = true
	cs.shape = sh
	body.add_child(cs)
	add_child(body)
	# blocs de glace soulevés (crêtes de pression), surtout près des bords
	var rng := RandomNumberGenerator.new()
	rng.seed = 21
	var slab := StandardMaterial3D.new()
	slab.albedo_color = Color(0.62, 0.8, 0.9)
	slab.roughness = 0.15
	slab.metallic_specular = 0.8
	slab.rim_enabled = true
	slab.rim = 0.4
	for k in 34:
		var a := rng.randf() * TAU
		var rr := rng.randf_range(0.45, 0.95)
		var p := LAKE + Vector2(cos(a), sin(a)) * LAKE_R * rr * (1.0 + 0.22 * big.get_noise_2d(cos(a) * 60.0 + 400.0, sin(a) * 60.0))
		var size := Vector3(rng.randf_range(0.8, 3.2), rng.randf_range(0.25, 0.6), rng.randf_range(0.8, 2.6))
		if BatRaffinerie.occupe(p - LAKE): continue
		var b := StaticBody3D.new()
		b.add_to_group("ice")
		b.position = Vector3(p.x, LAKE_Y + size.y * 0.2, p.y)
		b.rotation = Vector3(rng.randf_range(-0.5, 0.5), rng.randf() * TAU, rng.randf_range(-0.5, 0.5))
		var bm := BoxMesh.new()
		bm.size = size
		var m := MeshInstance3D.new()
		m.mesh = bm
		m.material_override = mat
		b.add_child(m)
		var c := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = size
		c.shape = bs
		b.add_child(c)
		add_child(b)

# ---------------- rochers : maillages de sphères déformées, gros avec collision, petits en masse
# fin : gros rochers vus de près, cassés par des faces planes aux arêtes émoussées
func _rock_mesh(seed: int, fin := false) -> Array:
	var sm := SphereMesh.new()
	sm.radial_segments = 40 if fin else 10
	sm.rings = 24 if fin else 6
	var rr := RandomNumberGenerator.new()
	rr.seed = seed
	var faces: Array[Plane] = []
	for i in 13: faces.append(Plane(Vector3(rr.randfn(), rr.randfn() * 0.8, rr.randfn()).normalized(), rr.randf_range(0.30, 0.44)))
	var a := sm.get_mesh_arrays()
	var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var rn := FastNoiseLite.new()
	rn.seed = seed
	rn.frequency = 0.9
	for i in v.size():
		var p := v[i]
		p *= 1.0 + 0.38 * rn.get_noise_3dv(p * 1.3)
		for f in faces:
			var e := f.normal.dot(p) - f.d
			if e > 0.0: p -= f.normal * e * 0.92
		if fin: p *= 1.0 + 0.05 * rn.get_noise_3dv(p * 7.0) + 0.025 * rn.get_noise_3dv(p * 19.0)
		p.y *= 0.62
		if p.y < -0.25: p.y = -0.25 - (p.y + 0.25) * 0.2   # base aplatie, posée au sol
		v[i] = p
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v
	arr[Mesh.ARRAY_INDEX] = a[Mesh.ARRAY_INDEX]
	var st := SurfaceTool.new()
	st.create_from_arrays(arr)
	if not fin: st.deindex()
	st.generate_normals()
	return [st.commit(), v]

func _rocks() -> void:
	if lune():
		var r := ShaderMaterial.new()
		r.shader = load("res://shaders/roche.gdshader")
		r.set_shader_parameter("rock_c", load(SOL_LUNE + "rocaille_couleur.webp"))
		r.set_shader_parameter("rock_n", load(SOL_LUNE + "rocaille_relief.webp"))
		r.set_shader_parameter("grain_n", load(BuildingSkin.FIN + "poussiere_n.png"))
		r.set_shader_parameter("teinte", look().rock)
		_seme(r)
		return
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = detail_tex
	mat.albedo_color = look().rock
	mat.uv1_triplanar = true
	mat.uv1_world_triplanar = true
	mat.uv1_scale = Vector3.ONE * 0.25
	mat.roughness = 0.9
	_seme(mat)

# pose un rocher de taille sc dans la pente : incliné comme le sol, enfoncé tant qu un bord reste en l air
static func pose_rocher(sol: Callable, x: float, z: float, tour: float, sc: float) -> Transform3D:
	var r := 0.42 * sc
	var y: float = sol.call(x, z)
	var n := Vector3(sol.call(x - r, z) - sol.call(x + r, z), 2.0 * r, sol.call(x, z - r) - sol.call(x, z + r)).normalized()
	var b := Basis(Vector3.UP, tour)
	var axe := Vector3.UP.cross(n)
	if axe.length() > 0.001: b = Basis(axe.normalized(), Vector3.UP.angle_to(n)) * b
	var bas := 0.0
	for i in 8:
		var q := b * (Vector3(cos(i * TAU / 8.0), 0, sin(i * TAU / 8.0)) * r)
		bas = minf(bas, float(sol.call(x + q.x, z + q.z)) - y - q.y)
	return Transform3D(b, Vector3(x, y - 0.15 * sc + bas, z))

func _seme(mat: Material) -> void:
	var meshes := []
	var fins := []
	for s in 5:
		meshes.append(_rock_mesh(40 + s))
		fins.append(_rock_mesh(40 + s, true)[0])
	var rng := RandomNumberGenerator.new()
	rng.seed = 9
	# gros rochers (on peut s'y abriter)
	var placed := 0
	while placed < 90:
		var x := rng.randf_range(-185, 185)
		var z := rng.randf_range(-185, 185)
		if in_zone_build(x, z) or lake_d(x, z) < 1.1: continue
		placed += 1
		var choix := rng.randi() % meshes.size()
		var pick: Array = meshes[choix]
		var sc := rng.randf_range(1.0, 3.6)
		var b := StaticBody3D.new()
		b.add_to_group("rocks")
		b.transform = pose_rocher(ground_y, x, z, rng.randf() * TAU, sc)
		var m := MeshInstance3D.new()
		m.mesh = fins[choix]
		m.scale = Vector3.ONE * sc
		m.material_override = mat
		b.add_child(m)
		var cs := CollisionShape3D.new()
		var sh := ConvexPolygonShape3D.new()
		var pts := PackedVector3Array()
		for p in (pick[1] as PackedVector3Array): pts.append(p * sc)
		sh.points = pts
		cs.shape = sh
		b.add_child(cs)
		add_child(b)
	# cailloux (décor sans collision)
	for mk in meshes.size():
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = meshes[mk][0]
		mm.instance_count = 500
		for i in mm.instance_count:
			var x := rng.randf_range(-195, 195)
			var z := rng.randf_range(-195, 195)
			if lake_d(x, z) < 1.0: x += 90.0
			var sc := rng.randf_range(0.08, 0.5)
			var t := pose_rocher(ground_y, x, z, rng.randf() * TAU, sc).scaled_local(Vector3.ONE * sc)
			mm.set_instance_transform(i, t)
		var mmi := MultiMeshInstance3D.new()
		mmi.multimesh = mm
		mmi.material_override = mat
		add_child(mmi)
	loin.rochers(meshes, mat)
	if lune(): _rubble(mat)

# Lune : pierraille dense, par carrés de 25 m affichés seulement de près (léger pour les petites puces)
func _rubble(mat: Material) -> void:
	var sm := SphereMesh.new()
	sm.radial_segments = 6
	sm.rings = 2
	var base := sm.get_mesh_arrays()
	var rng := RandomNumberGenerator.new()
	rng.seed = 77
	var meshes: Array[Mesh] = []
	for k in 3:
		var v: PackedVector3Array = (base[Mesh.ARRAY_VERTEX] as PackedVector3Array).duplicate()
		var rn := FastNoiseLite.new()
		rn.seed = 200 + k
		rn.frequency = 1.1
		for i in v.size(): v[i] = v[i] * (1.0 + 0.7 * rn.get_noise_3dv(v[i] * 2.0)) * Vector3(1.0, 0.7, 1.0)
		var arr := []
		arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = v
		arr[Mesh.ARRAY_INDEX] = base[Mesh.ARRAY_INDEX]
		var st := SurfaceTool.new()
		st.create_from_arrays(arr)
		st.deindex()
		st.generate_normals()
		meshes.append(st.commit())
	const SQ := 25.0
	for gz in 19:
		for gx in 19:
			var o := Vector2(gx - 9, gz - 9) * SQ
			var pts: Array[Transform3D] = []
			for i in 260:
				var x := o.x + rng.randf_range(-0.5, 0.5) * SQ
				var z := o.y + rng.randf_range(-0.5, 0.5) * SQ
				var sc := 0.05 + 0.5 * pow(rng.randf(), 4.0)
				var yaw := rng.randf() * TAU
				if lake_d(x, z) < 1.05 or in_zone_build(x, z): continue
				pts.append(Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3.ONE * sc), Vector3(x - o.x, ground_y(x, z) + 0.05 * sc, z - o.y)))
			if pts.is_empty(): continue
			var mm := MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.mesh = meshes[(gx + gz) % 3]
			mm.instance_count = pts.size()
			for i in pts.size(): mm.set_instance_transform(i, pts[i])
			var mmi := MultiMeshInstance3D.new()
			mmi.multimesh = mm
			mmi.material_override = mat
			mmi.position = Vector3(o.x, 0, o.y)
			mmi.visibility_range_end = 75.0
			mmi.visibility_range_end_margin = 8.0
			add_child(mmi)

# ---------------- ciel, soleil et brume de poussière
static func environment(parent: Node) -> Dictionary:
	var sky_mat := ProceduralSkyMaterial.new()
	var lk := look()
	sky_mat.sky_top_color = lk.sky_top
	sky_mat.sky_horizon_color = lk.sky_hor
	sky_mat.sky_curve = 0.12
	sky_mat.ground_horizon_color = lk.sky_hor
	sky_mat.ground_bottom_color = lk.sky_bot
	sky_mat.sun_angle_max = 12.0
	sky_mat.sun_curve = 0.08
	if lune():   # pas d'atmosphère : ciel noir, étoiles, soleil net
		sky_mat.sun_angle_max = 2.5
		sky_mat.sky_cover = _stars()
	var sky := Sky.new()
	sky.sky_material = sky_mat
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = lk.amb
	if lune():   # ciel noir : la lumière des ombres vient du sol éclairé
		env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
		env.ambient_light_color = Color("c9ced8")
	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.ssao_enabled = true
	env.ssr_enabled = true
	env.fog_enabled = not lune()
	env.fog_light_color = lk.fog
	env.fog_density = lk.fog_d
	env.fog_aerial_perspective = 0.55
	env.fog_sky_affect = 0.35
	env.glow_enabled = true
	if lune(): env.glow_hdr_threshold = 2.4   # seules les vraies lampes brillent, pas les murs blancs au soleil
	var we := WorldEnvironment.new()
	we.environment = env
	parent.add_child(we)
	var sun := DirectionalLight3D.new()
	sun.light_color = lk.sun
	sun.light_energy = lk.sun_e
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 140
	sun.add_to_group("soleil")   # réglé par Settings.apply_quality
	parent.add_child(sun)
	sun.look_at_from_position(Vector3(SOLEIL.x, lk.sun_h, SOLEIL.y), Vector3.ZERO, Vector3.UP)
	return {"env": env, "sun": sun, "sky_mat": sky_mat}

# Lune : une seule étoile éclaire tout, donc toutes les matières réagissent pareil à sa lumière.
# Les métaux ne renverraient que le ciel noir : on les rend mats, comme le reste. Verre, lampes et effets ne changent pas.
# Les bâtiments peints non plus : ils ont leur shader et une sonde qui leur donne le paysage à refléter (BuildingSkin).
# (numéro de l objet et non l objet : un effet très bref peut avoir disparu entre-temps)
static func star_lit(id: int) -> void:
	var n := instance_from_id(id) as GeometryInstance3D
	if n == null: return
	var l: Array = [n.material_override]
	if n is MeshInstance3D and (n as MeshInstance3D).mesh:
		for i in (n as MeshInstance3D).mesh.get_surface_count(): l.append((n as MeshInstance3D).get_active_material(i))
	for m in l:
		var s := m as StandardMaterial3D
		if s == null or s.shading_mode == BaseMaterial3D.SHADING_MODE_UNSHADED or s.transparency == BaseMaterial3D.TRANSPARENCY_ALPHA: continue
		s.metallic = minf(s.metallic, 0.2)
		s.metallic_specular = minf(s.metallic_specular, 0.35)
		s.roughness = maxf(s.roughness, 0.6)

static func _stars() -> ImageTexture:
	var im := Image.create(2048, 1024, false, Image.FORMAT_RGB8)
	var rng := RandomNumberGenerator.new()
	rng.seed = 4
	for i in 2600:
		var b := 0.25 + 0.75 * pow(rng.randf(), 3.0)
		var y := int((0.5 - asin(rng.randf_range(-1.0, 1.0)) / PI) * 1023.0)
		var x := rng.randi() % 2047
		im.set_pixel(x, y, Color(b, b, b * rng.randf_range(0.9, 1.0)))
		if b > 0.8: im.set_pixel(x + 1, y, Color(b, b, b) * 0.6)
	return ImageTexture.create_from_image(im)
