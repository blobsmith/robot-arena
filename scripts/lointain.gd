class_name Lointain
extends Node3D
# La Lune au-delà de la carte : le sol continue sans mur jusqu à 1200 m, plaine et cratères d abord, massifs arrondis ensuite.
# Deux couronnes carrées de plus en plus grossières ; à chaque raccord les hauteurs sont celles de la couronne suivante (pas de fente).
# On marche sur la première ; au-delà de Mars.LIMITE le robot perd le signal (voir SignalPerdu).

const FIN := 1200.0
const COURONNES := [[400.0, 200.0, 4.0], [FIN, 400.0, 16.0]]      # [demi-côté, demi-trou, pas]

var mars: Mars
var _mont := FastNoiseLite.new()
var _h: Array[PackedFloat32Array] = []

func _init(m: Mars) -> void:
	mars = m
	_mont.seed = 8
	_mont.frequency = 0.0017
	_mont.fractal_octaves = 4
	_mont.fractal_gain = 0.36
	var rng := RandomNumberGenerator.new()
	rng.seed = 31
	var crat := []          # [centre, rayon, profondeur]
	for i in 46:
		var r := rng.randf_range(12.0, 34.0) if i < 24 else rng.randf_range(40.0, 120.0)
		var d := rng.randf_range(228.0 + r * 1.6, 390.0) if i < 24 else rng.randf_range(440.0 + r, 1000.0)
		crat.append([Vector2.from_angle(rng.randf() * TAU) * d * (1.1 if i < 24 else 1.0), r, r * rng.randf_range(0.14, 0.22)])
	for c: Array in COURONNES: _h.append(_hauteurs(c, crat))
	# le bord extérieur de la première couronne rejoint la seconde
	var n := _cote(0)
	for j in n:
		for i in n:
			var p := _point(0, i, j)
			var e := maxf(absf(p.x), absf(p.y))
			if e > 360.0: _h[0][j * n + i] = lerpf(_h[0][j * n + i], _lit(1, p.x, p.y), smoothstep(360.0, 400.0, e))

static func _cote(k: int) -> int: return int(COURONNES[k][0] * 2.0 / COURONNES[k][2]) + 1
static func _point(k: int, i: int, j: int) -> Vector2: return Vector2(i, j) * COURONNES[k][2] - Vector2.ONE * COURONNES[k][0]

func _hauteurs(c: Array, crat: Array) -> PackedFloat32Array:
	var pas: float = c[2]
	var n := int(c[0] * 2.0 / pas) + 1
	var h := PackedFloat32Array()
	h.resize(n * n)
	for j in n:
		for i in n:
			var x: float = i * pas - c[0]
			var z: float = j * pas - c[0]
			var e := maxf(absf(x), absf(z))
			if e < c[1] - pas * 1.5: continue
			var y := mars.big.get_noise_2d(x, z) * 10.0
			if pas < 8.0: y += mars.det.get_noise_2d(x, z) * 0.9
			var r := Vector2(x, z).length()
			var k := smoothstep(340.0, 900.0, r)
			if k > 0.0:
				var m := clampf(_mont.get_noise_2d(x, z) * 1.25 + 0.45, 0.0, 1.0)
				y += k * smoothstep(0.1, 1.0, m) * 125.0
			h[j * n + i] = y * (1.0 - smoothstep(930.0, 1190.0, e))
	for q: Array in crat:
		var o: Vector2 = q[0]
		var r: float = q[1]
		for j in range(maxi(0, int((o.y - r * 1.9 + c[0]) / pas)), mini(n, int((o.y + r * 1.9 + c[0]) / pas) + 1)):
			for i in range(maxi(0, int((o.x - r * 1.9 + c[0]) / pas)), mini(n, int((o.x + r * 1.9 + c[0]) / pas) + 1)):
				var d: float = (Vector2(i, j) * pas - Vector2.ONE * c[0]).distance_to(o) / r
				if d >= 1.9: continue
				var bord := 0.35 * exp(-pow((d - 1.0) / 0.28, 2.0)) * (1.0 - smoothstep(1.5, 1.9, d))
				h[j * n + i] += q[2] * (bord + (d * d - 1.0 if d < 1.0 else 0.0))
	return h

func _lit(k: int, x: float, z: float) -> float:
	var n := _cote(k)
	var u := clampf((x + COURONNES[k][0]) / COURONNES[k][2], 0.0, n - 1.001)
	var v := clampf((z + COURONNES[k][0]) / COURONNES[k][2], 0.0, n - 1.001)
	var i := int(u)
	var j := int(v)
	var h := _h[k]
	return lerpf(lerpf(h[j * n + i], h[j * n + i + 1], u - i), lerpf(h[(j + 1) * n + i], h[(j + 1) * n + i + 1], u - i), v - j)

# hauteur du sol hors de la carte
func hauteur(x: float, z: float) -> float:
	return _lit(0 if maxf(absf(x), absf(z)) < 400.0 else 1, x, z)

func construit(mat: Material) -> void:
	for k in COURONNES.size():
		var trou: float = COURONNES[k][1]
		var pas: float = COURONNES[k][2]
		var n := _cote(k)
		var h := _h[k]
		var no := {}
		var v := PackedVector3Array()
		var nm := PackedVector3Array()
		var idx := PackedInt32Array()
		var num := func(i: int, j: int) -> int:
			var q := j * n + i
			if no.has(q): return no[q]
			no[q] = v.size()
			var p := _point(k, i, j)
			v.append(Vector3(p.x, h[q], p.y))
			var g := Vector3(h[j * n + maxi(i - 1, 0)] - h[j * n + mini(i + 1, n - 1)], pas * 2.0, h[maxi(j - 1, 0) * n + i] - h[mini(j + 1, n - 1) * n + i])
			nm.append(g.normalized())
			return no[q]
		for j in n - 1:
			for i in n - 1:
				var c := _point(k, i, j) + Vector2.ONE * pas / 2.0
				if maxf(absf(c.x), absf(c.y)) < trou: continue
				var a: int = num.call(i, j)
				var b: int = num.call(i + 1, j)
				var d: int = num.call(i, j + 1)
				var e: int = num.call(i + 1, j + 1)
				idx.append_array([a, b, d, b, e, d])
		var arr := []
		arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = v
		arr[Mesh.ARRAY_NORMAL] = nm
		arr[Mesh.ARRAY_INDEX] = idx
		var me := ArrayMesh.new()
		me.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		var mi := MeshInstance3D.new()
		mi.mesh = me
		mi.material_override = mat
		mi.layers = 1 | Mars.GROUND_LAYER
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if k > 0:
			add_child(mi)
			continue
		var b := StaticBody3D.new()
		b.add_child(mi)
		var cs := CollisionShape3D.new()
		cs.shape = me.create_trimesh_shape()
		b.add_child(cs)
		add_child(b)

# rochers dispersés dans la plaine (les gros arrêtent le robot, là où il peut aller)
func rochers(meshes: Array, mat: Material) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 52
	for k in meshes.size():
		var l: Array[Transform3D] = []
		for i in 330:
			var gros := i < 22
			var e := rng.randf_range(202.0, 330.0) if i < 200 else rng.randf_range(330.0, 620.0)
			var t := rng.randf_range(-e, e)
			var p: Vector2 = [Vector2(e, t), Vector2(-e, t), Vector2(t, e), Vector2(t, -e)][rng.randi() % 4]
			var s := rng.randf_range(1.2, 4.2) if gros else (rng.randf_range(0.1, 0.55) if i < 200 else rng.randf_range(0.8, 4.0))
			var tr := Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * s), Vector3(p.x, hauteur(p.x, p.y) - 0.15 * s, p.y))
			l.append(tr)
			if not gros: continue
			var b := StaticBody3D.new()
			var cs := CollisionShape3D.new()
			var sh := ConvexPolygonShape3D.new()
			var pts := PackedVector3Array()
			for q: Vector3 in meshes[k][1]: pts.append(tr * q)
			sh.points = pts
			cs.shape = sh
			b.add_child(cs)
			add_child(b)
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = meshes[k][0]
		mm.instance_count = l.size()
		for i in l.size(): mm.set_instance_transform(i, l[i])
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = mm
		mi.material_override = mat
		add_child(mi)
