class_name Mars
extends Node3D
# Carte martienne (400 m × 400 m) : régolithe ocre, collines, cratères, mesas aux flancs striés,
# mer de dunes, lac gelé dans une cuvette (la glace fait glisser), rochers et blocs de glace.
# Le terrain est calculé une fois (hauteur tous les 1 m) : maillage + forme de collision HeightMap.

const MAP := 200            # demi-taille de la carte
const N := 2 * MAP + 1      # points par côté
const LAKE := Vector2(95, -75)
const LAKE_R := 34.0
const LAKE_Y := -1.5        # niveau de la glace
const MESAS := [[Vector2(-125, -95), 30.0, 17.0], [Vector2(55, 140), 24.0, 12.0], [Vector2(150, 40), 20.0, 21.0]]
const CRATERS := [[Vector2(-40, 85), 22.0, 6.0], [Vector2(-150, 20), 14.0, 4.0], [Vector2(20, -130), 30.0, 8.0],
	[Vector2(130, 130), 12.0, 3.5], [Vector2(-80, -20), 9.0, 2.5], [Vector2(60, 40), 7.0, 2.0], [Vector2(-20, -60), 11.0, 3.0]]
const DUNES := Vector2(-115, 110)
# zones nommées : [nom, centre, rayon] (le nom s affiche quand on y entre)
const ZONES := [["Base Arès", Vector2(0, 0), 46.0], ["Pas de Tir", Vector2(-60, -122), 36.0],
	["Mine de Fer", Vector2(-10, 140), 38.0], ["Cratère Rouge", Vector2(20, -130), 34.0],
	["Mer de Dunes", Vector2(-115, 110), 75.0], ["Lac Gelé", Vector2(95, -75), 46.0]]
const PAD := Vector2(-60, -122)      # dalle du pas de tir (terrain aplani)
const MINE := Vector2(-10, 140)      # fosse en gradins de la mine
var pad_y := 0.0
var mine_y := 0.0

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
	if dp < 40.0: h = lerpf(h, pad_y, 1.0 - smoothstep(22.0, 38.0, dp))
	# mine : fosse en gradins (4 marches de 1,5 m)
	var dm := Vector2(x, z).distance_to(MINE)
	if dm < 40.0:
		h = lerpf(h, mine_y, 1.0 - smoothstep(26.0, 38.0, dm))
		if dm < 22.0:
			var u := 1.0 - dm / 22.0
			var step := floorf(u * 4.0 + 0.6)
			var f := clampf((u * 4.0 + 0.6 - step) * 3.0, 0.0, 1.0)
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
	# base de départ : zone plate autour du centre
	var f := 1.0 - smoothstep(28.0, 46.0, Vector2(x, z).length())
	h = lerpf(h, 0.0, f)
	# lac gelé : alentours aplanis, cuvette sous la glace
	var ld := lake_d(x, z)
	if ld < 2.3:
		h = lerpf(h, LAKE_Y + 1.2, 1.0 - smoothstep(1.0, 2.3, ld))
		if ld < 1.12:
			h = lerpf(LAKE_Y - 2.5, LAKE_Y + 1.2, smoothstep(0.85, 1.12, ld))
	# bords de la carte : collines qui ferment l'arène
	var e := maxf(absf(x), absf(z))
	h += smoothstep(165.0, 200.0, e) * 28.0
	return h

# zones bâties (pas de rochers) : base, pas de tir, mine, fond du cratère rouge
func in_zone_build(x: float, z: float) -> bool:
	var p := Vector2(x, z)
	return p.length() < 48 or p.distance_to(PAD) < 38 or p.distance_to(MINE) < 40 or p.distance_to(Vector2(20, -130)) < 18 or p.distance_to(Vector2(-120, 105)) < 22

func zone_at(x: float, z: float) -> String:
	for zn in ZONES:
		if Vector2(x, z).distance_to(zn[1]) < zn[2]: return zn[0]
	return ""

func ground_y(x: float, z: float) -> float:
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
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	verts.resize(N * N)
	norms.resize(N * N)
	for j in N:
		for i in N:
			var k := j * N + i
			verts[k] = Vector3(i - MAP, heights[k], j - MAP)
			var hl := heights[k - 1] if i > 0 else heights[k]
			var hr := heights[k + 1] if i < N - 1 else heights[k]
			var hd := heights[k - N] if j > 0 else heights[k]
			var hu := heights[k + N] if j < N - 1 else heights[k]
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
	mat.shader = load("res://shaders/mars_ground.gdshader")
	mat.set_shader_parameter("detail", detail_tex)
	mat.set_shader_parameter("lake_c", LAKE)
	mat.set_shader_parameter("lake_r", LAKE_R)
	mat.set_shader_parameter("lake_y", LAKE_Y)
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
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
func _rock_mesh(seed: int) -> Array:
	var sm := SphereMesh.new()
	sm.radial_segments = 10
	sm.rings = 6
	var a := sm.get_mesh_arrays()
	var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var rn := FastNoiseLite.new()
	rn.seed = seed
	rn.frequency = 0.9
	for i in v.size():
		var p := v[i]
		p *= 1.0 + 0.38 * rn.get_noise_3dv(p * 1.3)
		p.y *= 0.62
		if p.y < -0.25: p.y = -0.25 - (p.y + 0.25) * 0.2   # base aplatie, posée au sol
		v[i] = p
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v
	arr[Mesh.ARRAY_INDEX] = a[Mesh.ARRAY_INDEX]
	var st := SurfaceTool.new()
	st.create_from_arrays(arr)
	st.deindex()
	st.generate_normals()
	return [st.commit(), v]

func _rocks() -> void:
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = detail_tex
	mat.albedo_color = Color(0.62, 0.36, 0.24)
	mat.uv1_triplanar = true
	mat.uv1_world_triplanar = true
	mat.uv1_scale = Vector3.ONE * 0.25
	mat.roughness = 0.9
	var meshes := []
	for s in 5: meshes.append(_rock_mesh(40 + s))
	var rng := RandomNumberGenerator.new()
	rng.seed = 9
	# gros rochers (on peut s'y abriter)
	var placed := 0
	while placed < 90:
		var x := rng.randf_range(-185, 185)
		var z := rng.randf_range(-185, 185)
		if in_zone_build(x, z) or lake_d(x, z) < 1.1: continue
		placed += 1
		var pick: Array = meshes[rng.randi() % meshes.size()]
		var sc := rng.randf_range(1.0, 3.6)
		var b := StaticBody3D.new()
		b.add_to_group("rocks")
		b.position = Vector3(x, height(x, z) - 0.15 * sc, z)
		b.rotation.y = rng.randf() * TAU
		var m := MeshInstance3D.new()
		m.mesh = pick[0]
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
			var t := Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * sc), Vector3(x, height(x, z) - 0.05 * sc, z))
			mm.set_instance_transform(i, t)
		var mmi := MultiMeshInstance3D.new()
		mmi.multimesh = mm
		mmi.material_override = mat
		add_child(mmi)

# ---------------- ciel, soleil et brume de poussière
static func environment(parent: Node) -> Dictionary:
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color("8a5a3c")
	sky_mat.sky_horizon_color = Color("d9a878")
	sky_mat.sky_curve = 0.12
	sky_mat.ground_horizon_color = Color("d9a878")
	sky_mat.ground_bottom_color = Color("5a3420")
	sky_mat.sun_angle_max = 12.0
	sky_mat.sun_curve = 0.08
	var sky := Sky.new()
	sky.sky_material = sky_mat
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.9
	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.ssao_enabled = true
	env.ssr_enabled = true
	env.fog_enabled = true
	env.fog_light_color = Color("cf9a6c")
	env.fog_density = 0.0055
	env.fog_aerial_perspective = 0.55
	env.fog_sky_affect = 0.35
	env.glow_enabled = true
	var we := WorldEnvironment.new()
	we.environment = env
	parent.add_child(we)
	var sun := DirectionalLight3D.new()
	sun.light_color = Color("fff0dc")
	sun.light_energy = 1.5
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 140
	sun.add_to_group("soleil")   # réglé par Settings.apply_quality
	parent.add_child(sun)
	sun.look_at_from_position(Vector3(70, 42, 30), Vector3.ZERO, Vector3.UP)
	return {"env": env, "sun": sun, "sky_mat": sky_mat}
