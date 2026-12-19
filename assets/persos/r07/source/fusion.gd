extends SceneTree
# Attention : les textures actuelles (couleur, relief, matière) ont été posées APRÈS cette fusion ; la relancer les retire du .scn.
# Fusionne les pièces d un perso Mixamo en un seul maillage (une surface par matière) :
# remettre r07.fbx dans assets/persos/r07, importer, puis : godot --headless --path . -s assets/persos/r07/source/fusion.gd
const SRC := "res://assets/persos/r07/r07.fbx"
const DST := "res://assets/persos/r07/r07.scn"

func _process(_d: float) -> bool:
	var root: Node = load(SRC).instantiate()
	var sk: Skeleton3D = root.find_children("*", "Skeleton3D", true, false)[0]
	var skin := Skin.new()
	for b in sk.get_bone_count(): skin.add_named_bind(sk.get_bone_name(b), sk.get_bone_global_rest(b).affine_inverse())
	var by := {}   # matière -> tableaux
	var err := 0.0
	var loose := 0
	for mi: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
		if mi.mesh == null: continue
		if mi.skin == null:
			loose += 1
			continue
		var bone := []
		var tr: Array[Transform3D] = []   # espace de la pièce -> espace du squelette au repos, pour chaque os de la pièce
		for i in mi.skin.get_bind_count():
			var n := mi.skin.get_bind_name(i)
			var b := sk.find_bone(n) if n != "" else mi.skin.get_bind_bone(i)
			bone.append(b)
			tr.append(sk.get_bone_global_rest(b) * mi.skin.get_bind_pose(i))
		for s in mi.mesh.get_surface_count():
			var a: Array = mi.mesh.surface_get_arrays(s)
			var mt: Material = mi.mesh.surface_get_material(s)
			var key := mt.resource_name
			if not by.has(key): by[key] = {"m": mt, "v": PackedVector3Array(), "n": PackedVector3Array(), "u": PackedVector2Array(), "b": PackedInt32Array(), "w": PackedFloat32Array(), "i": PackedInt32Array()}
			var o: Dictionary = by[key]
			var base: int = o.v.size()
			var V: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
			var per: int = a[Mesh.ARRAY_BONES].size() / V.size()
			for j in V.size():
				var p := Vector3.ZERO
				var nn := Vector3.ZERO
				var first := Vector3.INF
				var ws := []
				for k in per:
					var w: float = a[Mesh.ARRAY_WEIGHTS][j * per + k]
					if w <= 0.0: continue
					var bi: int = a[Mesh.ARRAY_BONES][j * per + k]
					var q := tr[bi] * V[j]
					if first == Vector3.INF: first = q
					err = maxf(err, q.distance_to(first))
					p += q * w
					nn += (tr[bi].basis.inverse().transposed() * a[Mesh.ARRAY_NORMAL][j]).normalized() * w
					ws.append([w, bone[bi]])
				ws.sort_custom(func(x, y): return x[0] > y[0])
				ws = ws.slice(0, 4)
				var tot := 0.0
				for w in ws: tot += w[0]
				o.v.append(p / tot if per == 4 else p)
				o.n.append(nn.normalized())
				o.u.append(a[Mesh.ARRAY_TEX_UV][j] if a[Mesh.ARRAY_TEX_UV] else Vector2.ZERO)
				for k in 4:
					o.b.append(ws[k][1] if k < ws.size() else 0)
					o.w.append(ws[k][0] / tot if k < ws.size() else 0.0)
			var I = a[Mesh.ARRAY_INDEX]
			if I: for x in I: o.i.append(base + x)
			else: for x in V.size(): o.i.append(base + x)
	var mesh := ArrayMesh.new()
	var tris := 0
	for k in by:
		var o: Dictionary = by[k]
		var arr := []
		arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = o.v; arr[Mesh.ARRAY_NORMAL] = o.n; arr[Mesh.ARRAY_TEX_UV] = o.u
		arr[Mesh.ARRAY_BONES] = o.b; arr[Mesh.ARRAY_WEIGHTS] = o.w; arr[Mesh.ARRAY_INDEX] = o.i
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		mesh.surface_set_material(mesh.get_surface_count() - 1, o.m)
		tris += o.i.size() / 3
		var m: StandardMaterial3D = o.m
		print(k, " ", o.i.size() / 3, " tris metal=", m.metallic, " rough=", m.roughness, " emi=", m.emission, " x", m.emission_energy_multiplier, " emitex=", m.emission_texture != null, " cull=", m.cull_mode)
	var holders := {}
	for mi in root.find_children("*", "MeshInstance3D", true, false): mi.free()
	var out := MeshInstance3D.new()
	out.name = "R07"
	out.mesh = mesh
	out.skin = skin
	sk.add_child(out)
	out.skeleton = NodePath("..")
	root.scene_file_path = ""
	var own := func(f: Callable, n: Node) -> void:
		for c in n.get_children():
			c.owner = root
			c.scene_file_path = ""
			f.call(f, c)
	own.call(own, root)
	var ps := PackedScene.new()
	print("pack ", ps.pack(root), " save ", ResourceSaver.save(ps, DST, ResourceSaver.FLAG_COMPRESS))
	print("surfaces ", mesh.get_surface_count(), " tris ", tris, " sans os ", loose, " écart max ", err, " boîte ", mesh.get_aabb())
	var ap: AnimationPlayer = root.find_children("*", "AnimationPlayer", true, false)[0]
	for n in ap.get_animation_list(): print("anim ", n, " ", ap.get_animation(n).length, "s pistes ", ap.get_animation(n).get_track_count())
	return true
