extends Node3D
# Constructions (chargé automatiquement, nom « Build ») : murs, sols, escaliers et toits sur une grille
# de 4 m × 4 m × 3 m, comme la version JavaScript (pieceSpec, planPiece, build, damageSolid).
# Chaque pièce est un vrai solide (StaticBody3D) : le moteur physique empêche de passer au travers,
# même en tombant très vite (correction du bug « on traverse les toits en atterrissant »).

const C := 4.0          # largeur d'une case
const H := 3.0          # hauteur d'un étage
const PHP := {"wall": 150, "floor": 140, "ramp": 140, "cone": 140}
const RYAW := [PI / 2, 0.0, -PI / 2, PI]
const DX := [1, 0, -1, 0]
const DZ := [0, 1, 0, -1]
const COL := Color(0.66, 0.40, 0.22)

var pieces := {}        # clé -> BuildPiece
var _mat_cache := {}

class BuildPiece extends StaticBody3D:
	var key := ""
	var kind := ""
	var hp := 150
	var maxhp := 150
	var owner_tag := ""
	var dir := 0
	var level := 0
	var mesh: MeshInstance3D

	func take_damage(dmg: float, _melee := false) -> void:
		if Net.client():      # l hôte décide si elle casse
			Net.dit("piece_touchee", [key, dmg])
			hp = maxi(1, hp - int(dmg))
		else: hp -= int(dmg)
		if hp <= 0:
			Build.remove_piece(self)
		else:
			# la pièce s'assombrit en perdant de la vie
			mesh.set_instance_shader_parameter("shade", 0.5 + 0.5 * float(hp) / maxhp)

# ---------------- matériau martien : cadre métal + panneaux de régolithe (shaders/build.gdshader)
var _build_mat: ShaderMaterial
func mat() -> ShaderMaterial:
	if _build_mat == null:
		_build_mat = ShaderMaterial.new()
		_build_mat.shader = load("res://shaders/build.gdshader")
		var t := NoiseTexture2D.new()
		t.seamless = true
		var fn := FastNoiseLite.new()
		fn.frequency = 0.03
		t.noise = fn
		_build_mat.set_shader_parameter("detail", t)
	return _build_mat

func ghost_mat(ok: bool) -> StandardMaterial3D:
	var k := "ghost" + str(ok)
	if not _mat_cache.has(k):
		var m := StandardMaterial3D.new()
		m.albedo_color = Color(0.3, 0.6, 1.0, 0.32) if ok else Color(1.0, 0.3, 0.3, 0.32)
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		_mat_cache[k] = m
	return _mat_cache[k]

# ---------------- géométrie d'une pièce planifiée {t, i, j, l, ax, dir}
func key_of(p: Dictionary) -> String:
	match p.t:
		"wall": return "w" + p.ax + str(p.i) + "," + str(p.j) + "," + str(p.l)
		"floor": return "f" + str(p.i) + "," + str(p.j) + "," + str(p.l)
		"ramp": return "r" + str(p.i) + "," + str(p.j) + "," + str(p.l)
	return "c" + str(p.i) + "," + str(p.j) + "," + str(p.l)

# renvoie [Mesh, Shape3D, Transform3D]
func geometry(p: Dictionary) -> Array:
	var i: int = p.i
	var j: int = p.j
	var l: int = p.l
	match p.t:
		"wall":
			var size := Vector3(0.3, H, C) if p.ax == "x" else Vector3(C, H, 0.3)
			var c := Vector3(i * C, l * H + H / 2, j * C + C / 2) if p.ax == "x" else Vector3(i * C + C / 2, l * H + H / 2, j * C)
			return [_box_mesh(size), _box_shape(size), Transform3D(Basis(), c)]
		"floor":
			var size := Vector3(C, 0.25, C)
			return [_box_mesh(size), _box_shape(size), Transform3D(Basis(), Vector3(i * C + C / 2, l * H - 0.075, j * C + C / 2))]
		"ramp":
			var size := Vector3(C, 0.2, Vector2(C, H).length())
			var b := Basis.from_euler(Vector3(-atan2(H, C), RYAW[p.dir], 0))
			return [_box_mesh(size), _box_shape(size), Transform3D(b, Vector3(i * C + C / 2, l * H + H / 2, j * C + C / 2))]
	# toit en pyramide
	var cm := CylinderMesh.new()
	cm.top_radius = 0.0
	cm.bottom_radius = C * sqrt(0.5)
	cm.height = 1.6
	cm.radial_segments = 4
	cm.rings = 1
	var sh := ConvexPolygonShape3D.new()
	sh.points = PackedVector3Array([Vector3(-C / 2, -0.8, -C / 2), Vector3(C / 2, -0.8, -C / 2), Vector3(C / 2, -0.8, C / 2), Vector3(-C / 2, -0.8, C / 2), Vector3(0, 0.8, 0)])
	return [cm, sh, Transform3D(Basis(Vector3.UP, PI / 4), Vector3(i * C + C / 2, l * H + 0.8, j * C + C / 2)), Basis(Vector3.UP, -PI / 4)]

var _meshes := {}
func _box_mesh(s: Vector3) -> BoxMesh:
	if not _meshes.has(s):
		var m := BoxMesh.new()
		m.size = s
		_meshes[s] = m
	return _meshes[s]

func _box_shape(s: Vector3) -> BoxShape3D:
	var b := BoxShape3D.new()
	b.size = s
	return b

# ---------------- poser / retirer
func can_build(p: Dictionary) -> bool:
	if p.is_empty() or p.l < 0 or p.l > 14: return false
	if pieces.has(key_of(p)): return false
	return absf(p.i * C) < 198 and absf(p.j * C) < 198

func build(p: Dictionary, owner_tag := "") -> BuildPiece:
	if not can_build(p): return null
	var g := geometry(p)
	var b := BuildPiece.new()
	b.key = key_of(p)
	b.kind = p.t
	b.hp = PHP[p.t]
	b.maxhp = b.hp
	b.owner_tag = owner_tag
	b.dir = p.get("dir", 0)
	b.level = p.l
	b.collision_layer = 1
	b.transform = g[2]
	var cs := CollisionShape3D.new()
	cs.shape = g[1]
	if g.size() > 3: cs.basis = g[3]   # la forme du toit est déjà alignée sur la grille
	b.add_child(cs)
	b.mesh = MeshInstance3D.new()
	b.mesh.mesh = g[0]
	b.mesh.material_override = mat()
	if p.t == "cone": b.mesh.set_instance_shader_parameter("pyramid", 1.0)
	elif g[0] is BoxMesh: b.mesh.set_instance_shader_parameter("size", (g[0] as BoxMesh).size)
	b.add_child(b.mesh)
	add_child(b)
	pieces[b.key] = b
	Net.dit("bati", [p])
	return b

func remove_piece(b: BuildPiece) -> void:
	pieces.erase(b.key)
	Net.dit("debati", [b.key])
	Fx.debris(b.global_position, COL)
	b.queue_free()

# nouvelle partie : tout disparaît d un coup, sans débris
func reset() -> void:
	for b in pieces.values():
		if is_instance_valid(b): b.free()
	pieces.clear()

func clear_owner(tag: String) -> void:
	for b in pieces.values():
		if b.owner_tag == tag: remove_piece(b)

# ---------------- où poser la pièce selon la position et le regard du joueur (planPiece en JS)
func facing_dir(yaw: float) -> int:
	var s := sin(yaw)
	var c := cos(yaw)
	if absf(s) > absf(c): return 0 if s > 0 else 2
	return 1 if c > 0 else 3

func plan(f: Fighter, t: String, ramp_rot: int, ramp: BuildPiece) -> Dictionary:
	var dir := facing_dir(f.yaw)
	var dx: int = DX[dir]
	var dz: int = DZ[dir]
	var x := f.global_position.x
	var y := f.global_position.y
	var z := f.global_position.z
	var cell := func(v: float) -> int: return floori(v / C)
	var up := ramp != null and ramp.dir == dir
	var rl := 0
	var ri0 := 0
	var rj0 := 0
	if up:
		rl = ramp.level
		ri0 = cell.call(ramp.global_position.x)
		rj0 = cell.call(ramp.global_position.z)
	var base := maxi(0, floori((y + 0.3) / H))
	var lvl_at := func(i: int, j: int) -> int: return rl + (i - ri0) * dx + (j - rj0) * dz if up else base
	var pitch := f.pitch
	if t == "wall":
		if up:
			var i: int = cell.call(x + dx * C * 0.75)
			var j: int = cell.call(z + dz * C * 0.75)
			var l: int = lvl_at.call(i, j)
			if dx != 0: return {"t": t, "ax": "x", "i": i + 1 if dx > 0 else i, "j": j, "l": l}
			return {"t": t, "ax": "z", "i": i, "j": j + 1 if dz > 0 else j, "l": l}
		var px := x + dx * C * 0.5
		var pz := z + dz * C * 0.5
		var l := base + (1 if pitch > 0.5 else 0)
		if dx != 0: return {"t": t, "ax": "x", "i": ceili(px / C - 1e-6) if dx > 0 else floori(px / C + 1e-6), "j": cell.call(z), "l": l}
		return {"t": t, "ax": "z", "i": cell.call(x), "j": ceili(pz / C - 1e-6) if dz > 0 else floori(pz / C + 1e-6), "l": l}
	if t == "ramp":
		var i: int = cell.call(x + dx * C * 0.75)
		var j: int = cell.call(z + dz * C * 0.75)
		return {"t": t, "i": i, "j": j, "l": lvl_at.call(i, j), "dir": (dir + ramp_rot) % 4}
	if t == "floor":
		if not up and pitch > 0.35: return {"t": t, "i": cell.call(x), "j": cell.call(z), "l": base + 1}
		var i: int = cell.call(x + dx * C * 0.75)
		var j: int = cell.call(z + dz * C * 0.75)
		return {"t": t, "i": i, "j": j, "l": lvl_at.call(i, j)}
	if pitch > 0: return {"t": "cone", "i": cell.call(x), "j": cell.call(z), "l": base + 1}
	var i: int = cell.call(x + dx * C * 0.75)
	var j: int = cell.call(z + dz * C * 0.75)
	return {"t": "cone", "i": i, "j": j, "l": lvl_at.call(i, j)}
