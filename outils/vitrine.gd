extends SceneTree
# Photos d un bâtiment seul, sur un sol lunaire : godot --path . -s outils/vitrine.gd -- forteresse out/photo
# Donne les vues trois-quarts, face, profil, dessus et de près.
const VUES := {
	"forteresse": [Vector3(0, 21, 0), 70.0, "BatForteresse"], "silo": [Vector3(0, 2.6, 0), 25.0, "BatSilo"],
	"berceau": [Vector3(0, 5.8, 0), 22.0, "BatBerceau"], "hangar": [Vector3(0, 2.4, 0), 27.0, "BatHangar"],
	"usine": [Vector3(-1, 7.5, 0), 38.0, "BatUsine"], "mine_truck": [Vector3(0, 3.0, 1.0), 16.0, "MineTruck"],
	"robots": [Vector3(0, 8.0, 0), 62.0, "BatRobots"],
	"station": [Vector3(0, 7.5, 0), 60.0, "BatStation"],
	"plateforme": [Vector3(0, 7.5, 0), 27.0, "BatPlateforme"], "raffinerie": [Vector3(0, 5, -26), 82.0, "BatRaffinerie"]}
const NUIT := Color("05070c")

func _initialize() -> void: _run()

func _run() -> void:
	var a := OS.get_cmdline_user_args()
	var v: Array = VUES[a[0]]
	var w := Node3D.new()
	root.add_child(w)
	var we := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = NUIT
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color("c9ced8")
	e.ambient_light_energy = 0.34
	e.tonemap_mode = Environment.TONE_MAPPER_AGX
	e.ssao_enabled = true
	e.glow_enabled = true
	e.glow_intensity = 0.35
	we.environment = e
	w.add_child(we)
	var sun := DirectionalLight3D.new()
	sun.light_energy = 2.6
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = v[1] * 3.2
	w.add_child(sun)
	sun.look_at_from_position(Vector3(55, 48, 60), Vector3.ZERO)
	var b: Node3D = load("res://scripts/%s.gd" % (a[0] if a[0].contains("_") else "bat_" + a[0])).new()
	w.add_child(b)
	await process_frame
	var tris := 0
	for q: MeshInstance3D in b.find_children("*", "MeshInstance3D", true, false):
		tris += q.mesh.get_faces().size() / 3
	print("VITRINE ", a[0], " ", tris, " triangles")
	_robot(w, {"forteresse": Vector3(1.0, 0.2, 13.0), "silo": Vector3(0, 0.35, 0.3), "berceau": Vector3(0, 0.9, 1.6), "hangar": Vector3(0, 0.26, 3.6), "usine": Vector3(4.5, 0.12, 9.6), "mine_truck": Vector3(5.4, 0, 2.0), "robots": Vector3(1.6, 0.05, 33.5), "station": Vector3(15.5, 0.05, 21.0), "plateforme": Vector3(1.2, 1.55, 13.2), "raffinerie": Vector3(-14, 4.65, -20)}[a[0]])
	var g := MeshInstance3D.new()
	g.mesh = _sol(b.get_meta("trou", 0.0))
	var gm := StandardMaterial3D.new()
	gm.albedo_texture = load("res://assets/sols/lune/rocaille_couleur.webp")
	gm.normal_enabled = true
	gm.normal_texture = load("res://assets/sols/lune/rocaille_relief.webp")
	gm.uv1_triplanar = true
	gm.uv1_scale = Vector3.ONE * 0.07
	gm.roughness = 1.0
	g.material_override = gm
	w.add_child(g)
	var sonde := ReflectionProbe.new()
	sonde.size = Vector3.ONE * v[1] * 4.0
	sonde.position = Vector3(0, 6, 0)
	sonde.ambient_mode = ReflectionProbe.AMBIENT_DISABLED
	w.add_child(sonde)
	var c := Camera3D.new()
	w.add_child(c)
	c.current = true
	var m: Vector3 = v[0]
	var d: float = v[1]
	for p: Array in [["34", Vector3(0.62, 0.34, 0.95), 1.12, 40.0], ["34b", Vector3(-0.75, 0.42, 0.85), 1.12, 40.0], ["face", Vector3(0, 0.03, 1), 2.6, 17.0], ["profil", Vector3(1, 0.03, 0), 2.6, 17.0], ["dessus", Vector3(0, 1, 0.001), 2.6, 17.0], ["pres", Vector3(0.28, 0.02, 1), 0.62, 55.0], ["dedans", Vector3(0, 0, 0), 0.0, 85.0]]:
		if a.size() > 2 and not p[0] in a[2].split(","): continue
		c.fov = p[3]
		var o: Vector3 = m + (p[1] as Vector3).normalized() * d * p[2]
		if p[0] == "pres": o.y = 1.9
		if p[0] == "dedans":
			if not a[0] in ["robots", "station"]: continue
			o = Vector3(-6.5, 6.9, -9.3) if a[0] == "robots" else Vector3(20.5, 5.4, 7.6)
		c.look_at_from_position(o, (Vector3(1.5, 3.2, 2.0) if a[0] == "robots" else Vector3(15.5, 3.4, -4.0)) if p[0] == "dedans" else m if p[0] != "pres" else Vector3(0, m.y * 0.8, 0), Vector3.UP if p[0] != "dessus" else Vector3.FORWARD)
		for i in 12: await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("%s_%s.png" % [a[1], p[0]])
	quit()

# un robot Titan au repos, haut de 2,5 m, pour l échelle
func _robot(w: Node3D, p: Vector3) -> void:
	var o: Node3D = load("res://assets/persos/titan/titan.scn").instantiate()
	w.add_child(o)
	var ap: AnimationPlayer = o.find_children("*", "AnimationPlayer", true, false)[0]
	var sk: Skeleton3D = o.find_children("*", "Skeleton3D", true, false)[0]
	var lib: AnimationLibrary = load("res://scripts/anim_lib.gd").build(ap.get_animation(ap.get_animation_list()[0]), sk.get_bone_rest(sk.find_bone("mixamorig_Hips")).origin.y)
	for l in ap.get_animation_library_list(): ap.remove_animation_library(l)
	ap.add_animation_library("", lib)
	ap.play("idle")
	ap.advance(0.1)
	load("res://scripts/persos.gd").tune(o, "titan", [0.0, 0.0, 1.0], true)
	var bas := INF
	var haut := -INF
	for i in sk.get_bone_count():
		var y := (sk.global_transform * sk.get_bone_global_pose(i).origin).y
		bas = minf(bas, y)
		haut = maxf(haut, y)
	o.scale *= 2.4 / (haut - bas)
	o.position = p

# sol légèrement bosselé, avec un trou rond au centre pour le silo
func _sol(trou: float) -> ArrayMesh:
	var n := FastNoiseLite.new()
	n.seed = 4
	n.frequency = 0.02
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(0)
	var r: Array[float] = [maxf(trou, 0.01)]
	while r[-1] < 420.0: r.append(r[-1] * 1.12 + 0.6)
	var pt := func(j: int, i: int) -> Vector3:
		var q: Vector2 = Vector2.from_angle(i * TAU / 96) * r[j]
		var k := smoothstep(35.0, 110.0, r[j])
		return Vector3(q.x, (n.get_noise_2d(q.x, q.y) * 16.0 + 3.0) * k + n.get_noise_2d(q.x * 9, q.y * 9) * 0.1 * smoothstep(30.0, 45.0, r[j]), q.y)
	for j in r.size() - 1:
		for i in 96:
			for p: Vector3 in [pt.call(j, i), pt.call(j + 1, i), pt.call(j + 1, i + 1), pt.call(j, i), pt.call(j + 1, i + 1), pt.call(j, i + 1)]: st.add_vertex(p)
	st.generate_normals()
	return st.commit()
