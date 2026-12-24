extends SceneTree
# Branche mastodonte.glb (fabriqué par fabrique.py, bras baissés) sur les animations Mixamo du jeu : mêmes noms d os et mêmes
# orientations au repos que le squelette de référence (walk.fbx), articulations de Mastodonte. Même méthode que pour Titan.
# godot --headless --path . -s assets/persos/mastodonte/source/squelette.gd
const DIR := "res://assets/persos/mastodonte/"
const M := {"Hips": "Hips", "Spine": "Spine", "Chest": "Spine2", "Neck": "Neck", "Head": "Head",
	"Shoulder": "Shoulder", "UpperArm": "Arm", "LowerArm": "ForeArm", "Hand": "Hand", "UpperLeg": "UpLeg", "LowerLeg": "Leg", "Foot": "Foot", "Toes": "ToeBase",
	"ThumbProximal": "HandThumb1", "ThumbDistal": "HandThumb2"}
const F := {"Index": "Index", "Middle": "Middle", "Ring": "Ring", "Little": "Pinky"}
const SEG := {"Proximal": "1", "Intermediate": "2", "Distal": "3"}
# os tournés vers la direction de référence -> os qui donne cette direction
const DIRECTION := {"Arm": "ForeArm", "ForeArm": "Hand", "Hand": "HandMiddle1", "UpLeg": "Leg", "Leg": "Foot", "HandThumb1": "HandThumb2"}

func nom(n: String) -> String:
	if M.has(n): return "mixamorig_" + M[n]
	for s in ["Left", "Right"]:
		if not n.begins_with(s): continue
		var r := n.trim_prefix(s)
		if M.has(r): return "mixamorig_" + s + M[r]
		for f in F:
			for g in SEG:
				if r == f + g: return "mixamorig_" + s + "Hand" + F[f] + SEG[g]
	return ""

func _initialize() -> void:
	var gd := GLTFDocument.new(); var gs := GLTFState.new()
	gd.append_from_file(ProjectSettings.globalize_path(DIR + "source/mastodonte.glb"), gs)
	var src := gd.generate_scene(gs)
	var sk: Skeleton3D = src.find_children("*", "Skeleton3D", true, false)[0]
	var mi: MeshInstance3D = src.find_children("*", "MeshInstance3D", true, false)[0]
	var ref: Skeleton3D = load("res://assets/anims/walk.fbx").instantiate().find_children("*", "Skeleton3D", true, false)[0]
	var rr := func(n: String) -> Quaternion: return ref.get_bone_global_rest(ref.find_bone(n)).basis.get_rotation_quaternion()
	var rp := func(n: String) -> Vector3: return ref.get_bone_global_rest(ref.find_bone(n)).origin
	var old := {}; var par := {}; var ordre := []; var bouts := {}
	for b in sk.get_bone_count():
		var n := nom(sk.get_bone_name(b))
		if String(sk.get_bone_name(b)).ends_with("Tip"): bouts[nom(sk.get_bone_name(sk.get_bone_parent(b)))] = sk.get_bone_global_rest(b).origin; continue      # bout du doigt : direction de la dernière phalange
		if n == "": print("os ignoré ", sk.get_bone_name(b)); continue
		old[n] = sk.get_bone_global_rest(b).origin
		par[n] = nom(sk.get_bone_name(sk.get_bone_parent(b))) if sk.get_bone_parent(b) >= 0 else ""
		if n == "mixamorig_Spine2":
			old["mixamorig_Spine1"] = (old[par[n]] + old[n]) / 2.0
			par["mixamorig_Spine1"] = par[n]
			par[n] = "mixamorig_Spine1"
			ordre.append("mixamorig_Spine1")
		ordre.append(n)
	# pose en T : rotation D et position de chaque os
	var rot := {}; var pos := {}
	for n: String in ordre:
		var p: String = par[n]
		var d: Quaternion = rot[p] if p != "" else Quaternion.IDENTITY
		pos[n] = pos[p] + (rot[p] as Quaternion) * (old[n] - old[p]) if p != "" else old[n]
		var c := n.trim_prefix("mixamorig_"); var cote := "Left" if c.begins_with("Left") else ("Right" if c.begins_with("Right") else "")
		c = c.trim_prefix(cote)
		var to := ""
		if cote != "":
			if DIRECTION.has(c): to = DIRECTION[c]
			elif c.begins_with("Hand") and c.ends_with("1"): to = c.trim_suffix("1") + "2"
			elif c.begins_with("Hand") and c.ends_with("2") and c != "HandThumb2": to = c.trim_suffix("2") + "3"
		if bouts.has(n) and cote != "":      # poing fermé au modelage : on redresse aussi la dernière phalange
			var fin: String = n.left(-1) + str(int(n.right(1)) + 1)
			var v: Vector3 = (rp.call(fin) - rp.call(n)) if ref.find_bone(fin) >= 0 else (rp.call(n) - rp.call(n.left(-1) + str(int(n.right(1)) - 1)))
			d = Quaternion((d * (bouts[n] - old[n])).normalized(), v.normalized()) * d
		elif c in ["UpLeg", "Leg", "Foot", "ToeBase"]: d = Quaternion.IDENTITY   # jambes en V à l envers comme sur la planche, semelle à plat
		elif to != "":
			to = "mixamorig_" + cote + to
			d = Quaternion((d * (old[to] - old[n])).normalized(), (rp.call(to) - rp.call(n)).normalized()) * d
		rot[n] = d
	var bb := mi.mesh.get_aabb()
	var bas: float = pos["mixamorig_LeftFoot"].y - old["mixamorig_LeftFoot"].y   # jambes redressées : la semelle descend un peu
	for n in pos: pos[n] -= Vector3(0, bas, 0)
	for e in [["HeadTop_End", "Head", Vector3(0, (1480.0 - 162.0) / 450.0 - bas, 0.5)], ["LeftToe_End", "LeftToeBase", null], ["RightToe_End", "RightToeBase", null]]:
		var n: String = "mixamorig_" + e[0]; var p: String = "mixamorig_" + e[1]
		ordre.append(n); par[n] = p
		pos[n] = e[2] if e[2] != null else Vector3(pos[p].x, 0.0, bb.end.z)
	# squelette du jeu
	var out := Node3D.new(); out.name = "mastodonte"
	var ns := Skeleton3D.new(); ns.name = "Skeleton3D"
	out.add_child(ns); ns.owner = out
	var glob := {}
	for n: String in ordre:
		var i := ns.add_bone(n)
		glob[n] = Transform3D(Basis(rr.call(n)), pos[n])
		if par[n] != "": ns.set_bone_parent(i, ns.find_bone(par[n]))
		ns.set_bone_rest(i, (glob[par[n]] as Transform3D).affine_inverse() * glob[n] if par[n] != "" else glob[n])
	ns.reset_bone_poses()
	var skin := Skin.new(); var ecart := 0.0
	for i in mi.skin.get_bind_count():
		var bn := mi.skin.get_bind_name(i)
		var b := sk.find_bone(bn) if bn != "" else mi.skin.get_bind_bone(i)
		var neutre := sk.get_bone_global_rest(b) * mi.skin.get_bind_pose(i)
		ecart = maxf(ecart, neutre.origin.length())
		var n := nom(sk.get_bone_name(b))
		if n == "": n = "mixamorig_Hips"
		var vers_t := Transform3D(Basis(rot[n]), pos[n]) * Transform3D(Basis(), -old[n])
		skin.add_named_bind(n, (glob[n] as Transform3D).affine_inverse() * vers_t * neutre)
	# matières avec les textures importées
	var st := SurfaceTool.new(); st.create_from(mi.mesh, 0); st.generate_tangents()
	var im := ImporterMesh.new(); im.add_surface(Mesh.PRIMITIVE_TRIANGLES, st.commit_to_arrays(), [], {}, mi.mesh.surface_get_material(0))
	im.generate_lods(25.0, 60.0, [])
	var mesh: ArrayMesh = im.get_mesh()
	for i in mesh.get_surface_count():
		var m: StandardMaterial3D = mesh.surface_get_material(i).duplicate()
		m.resource_name = "Blindage"
		m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
		m.albedo_texture = load(DIR + "mastodonte_couleur.png")
		m.normal_enabled = true
		m.normal_texture = load(DIR + "mastodonte_relief.png")
		m.emission_enabled = true
		m.emission = Color.WHITE
		m.emission_energy_multiplier = 1.9
		m.emission_texture = load(DIR + "mastodonte_lumieres.png")
		m.metallic_texture = load(DIR + "mastodonte_matiere.png")
		m.roughness_texture = m.metallic_texture
		mesh.surface_set_material(i, m)
	var nm := MeshInstance3D.new(); nm.name = "Mastodonte"
	nm.mesh = mesh; nm.skin = skin
	ns.add_child(nm); nm.owner = out; nm.skeleton = NodePath("..")
	# pose fixe : le jeu la remplace par l attente partagée, il a juste besoin de la position des hanches
	var an := Animation.new(); an.length = 1.0
	var t := an.add_track(Animation.TYPE_POSITION_3D)
	an.track_set_path(t, "Skeleton3D:mixamorig_Hips")
	an.position_track_insert_key(t, 0.0, pos["mixamorig_Hips"])
	var lib := AnimationLibrary.new(); lib.add_animation("pose", an)
	var ap := AnimationPlayer.new(); ap.name = "AnimationPlayer"
	out.add_child(ap); ap.owner = out; ap.add_animation_library("", lib)
	var ps := PackedScene.new()
	print("MASTODONTE pack ", ps.pack(out), " save ", ResourceSaver.save(ps, DIR + "mastodonte.scn", ResourceSaver.FLAG_COMPRESS), " os ", ns.get_bone_count(), " écart repos ", ecart, " semelle ", bas)
	quit()
