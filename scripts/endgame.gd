class_name Endgame
extends Node3D
# Fin de la partie :
#   1. le code du coffre s'affiche sur l'écran de bord du rover (Cratère Rouge)
#   2. on le saisit à la console du bunker (près de la Mine de Fer) : la grille du coffre s'ouvre
#   3. on prend la boîte (elle disparaît, la lumière du porteur devient bleue ; elle tombe si on est détruit) ; le code de lancement est écrit dessus
#   4. à la console de la fusée (Pas de Tir) on saisit ce code : la soute s'ouvre
#   5. on dépose la boîte : décollage (tour, allumage, vue large, montée, puis l espace)

const BUNKER := Mars.BUNKER
const ROVER_T := Vector2(14, -129)     # écran de bord à côté du rover

var mars: Mars
var player: Player
var cold: Cold
var hud_layer: CanvasLayer

var code_a := ""     # coffre
var code_b := ""     # lancement
var knows_a := false
var vault_open := false
var took := false
var hatch_open := false
var done := false
var carrier: Fighter = null
var dropped := false

var prompt := ""     # action proposée au joueur (□ / R), affichée par le HUD
var _use := ""
var _pad_kind := ""

var bunker: Node3D
var grille: Node3D
var box: Node3D
var beacon: MeshInstance3D
var vault_pt: Vector3
var rover_pt: Vector3
var rocket: Node3D
var rocket_base: Vector3
var console_pt: Vector3
var soute_pt: Vector3
var lid: Node3D
var keypad: Keypad
var titre := "Mission accomplie"      # fin de la cinématique
var apres := Callable()               # autre mode : ce qui suit la cinématique (écran des scores)
var actif := true     # faux dans les autres modes : la fusée et le bunker ne sont plus que du décor
var _mats := {}
var _box_t := 0.0
var vault_holo: Dictionary
var rocket_holo: Dictionary

func _init(m: Mars, p: Player) -> void:
	mars = m
	player = p

func _ready() -> void:
	add_to_group("endgame")
	code_a = "%04d" % randi_range(1000, 9999)
	code_b = "%04d" % randi_range(1000, 9999)
	_build_rocket()
	_build_launch_console()
	_build_bunker()
	_build_rover_screen()
	var layer := CanvasLayer.new()
	layer.layer = 5
	add_child(layer)
	keypad = Keypad.new()
	keypad.submitted.connect(_on_code)
	keypad.closed.connect(_on_pad_closed)
	layer.add_child(keypad)
	_ov = _Overlay.new()
	_ov.eg = self
	layer.add_child(_ov)

# ================= outils
func _m(key: String, c: Color, emit := 0.0, metal := 0.2, rough := 0.6) -> StandardMaterial3D:
	if _mats.has(key): return _mats[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.metallic = metal
	m.roughness = rough
	if emit > 0.0:
		m.emission_enabled = true
		m.emission = c
		m.emission_energy_multiplier = emit
	_mats[key] = m
	return m

func _bx(s: Vector3) -> BoxMesh:
	var b := BoxMesh.new()
	b.size = s
	return b

func _cy(r: float, h: float, r2 := -1.0, seg := 24) -> CylinderMesh:
	var c := CylinderMesh.new()
	c.top_radius = r
	c.bottom_radius = r if r2 < 0.0 else r2
	c.height = h
	c.radial_segments = seg
	return c

# pièce posée dans parent (coordonnées locales), avec collision en boîte si col
func _part(parent: Node3D, mesh: Mesh, m: Material, pos: Vector3, rot := Vector3.ZERO, col := true) -> Node3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = m
	if not col:
		mi.position = pos
		mi.rotation = rot
		parent.add_child(mi)
		return mi
	var b := StaticBody3D.new()
	b.position = pos
	b.rotation = rot
	b.add_child(mi)
	var cs := CollisionShape3D.new()
	cs.shape = Zones.solid(mesh)
	b.add_child(cs)
	parent.add_child(b)
	return b

func _label(parent: Node3D, txt: String, pos: Vector3, px := 48, col := Color.WHITE) -> Label3D:
	var l := Label3D.new()
	l.text = txt
	l.font_size = px
	l.pixel_size = 0.004
	l.modulate = col
	l.outline_size = 8
	l.position = pos
	parent.add_child(l)
	return l

func _clear_rocks(p: Vector3, r: float) -> void:
	for n in get_tree().get_nodes_in_group("rocks"):
		if (n as Node3D).global_position.distance_to(p) < r: n.queue_free()

# ================= navette Astréon (déplaçable pour le décollage)
const ROCKET_H := 100.0                                 # hauteur de la navette
const SHIP := ROCKET_H / 40.0                           # le modèle fait 40 m
const ENGINES := [Vector3(-3.74, 3.6, 0) * SHIP, Vector3(3.74, 3.6, 0) * SHIP]   # sortie des deux réacteurs
var rocket_body: StaticBody3D
var _soot: ShaderMaterial
const LEG_AT := 7.0       # début de la rétraction (secondes de cinématique, après le décollage à 5 s)
const LEG_TIME := 2.4
const LEG_COURSE := 4.6   # mètres, à l échelle du modèle
var legs: Array[MeshInstance3D] = []
var _legs_in := false

func _build_rocket() -> void:
	var c := Mars.PAD
	rocket_base = Vector3(c.x, mars.pad_y + 0.4, c.y)   # posée sur la dalle, sur ses propres pieds
	rocket = Node3D.new()
	add_child(rocket)
	rocket.position = rocket_base
	var ship := (load("res://assets/vehicules/astreon/astreon.scn") as PackedScene).instantiate()
	(ship as Node3D).scale = Vector3.ONE * SHIP
	rocket.add_child(ship)
	_soot = ShaderMaterial.new()
	_soot.shader = load("res://shaders/soot.gdshader")
	BuildingSkin._make_noise()
	_soot.set_shader_parameter("bruit", BuildingSkin._noise)
	_soot.set_shader_parameter("suie", 0.3)
	for mi: MeshInstance3D in ship.get_children(): mi.material_overlay = _soot
	# collision au plus juste : on peut marcher entre les pieds, sous les réacteurs
	rocket_body = StaticBody3D.new()
	for mi: MeshInstance3D in ship.get_children():
		var cs := CollisionShape3D.new()
		var faces := mi.mesh.get_faces()
		for i in faces.size(): faces[i] *= SHIP
		var sh := ConcavePolygonShape3D.new()
		sh.set_faces(faces)
		cs.shape = sh
		rocket_body.add_child(cs)
		if mi.has_meta("axe"): legs.append(mi)
	rocket.add_child(rocket_body)

# pieds télescopiques : le tube et sa semelle remontent dans le fourreau, la bague suit à mi-course
func _retract_legs() -> void:
	_legs_in = true
	Sfx.at("door", rocket.global_position, 6.0, 0.6, 30.0)
	for mi in legs:
		var course := LEG_COURSE if mi.name.ends_with("B") else LEG_COURSE * 0.45
		create_tween().tween_property(mi, "position", (mi.get_meta("axe") as Vector3) * course, LEG_TIME).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)

# console de lancement + soute sur la dalle
func _build_launch_console() -> void:
	var c := Mars.PAD
	var g := mars.pad_y + 0.4
	var root := Node3D.new()
	add_child(root)
	root.position = Vector3(c.x - 6.0, g, c.y + 21.0)
	rocket_holo = _console(root, Vector3.ZERO, "CONSOLE DE LANCEMENT")
	console_pt = root.to_global(Vector3(0, 1, 1.2))
	var s := Hold.new()
	s.position = Vector3(c.x - 3.0, g, c.y + 21.0)
	add_child(s)
	lid = s.lid
	soute_pt = s.to_global(Vector3(0, 1, 0))

# console futuriste : colonne effilée cerclée de lumière, pupitre incliné à touches lumineuses,
# écran holographique flottant (cadre, balayage, scintillement) et anneau qui tourne au-dessus. Face à +Z.
var _holos: Array = []

func _console(root: Node3D, p: Vector3, txt: String) -> Dictionary:
	var hull := _m("holohull", Color("1d2128"), 0.0, 0.9, 0.25)
	var cyan := Color(0.25, 0.85, 1.0)
	var glow := _m("hologlow", cyan, 4.0)
	# socle et colonne
	_part(root, _cy(0.42, 0.12, 0.48, 24), hull, p + Vector3(0, 0.06, 0))
	_part(root, _cy(0.16, 0.95, 0.26, 16), hull, p + Vector3(0, 0.55, 0))
	for y: float in [0.14, 0.5, 0.9]:
		var r := MeshInstance3D.new()
		var tm := TorusMesh.new()
		var rr := lerpf(0.27, 0.17, (y - 0.1) / 0.85)
		tm.inner_radius = rr
		tm.outer_radius = rr + 0.025
		r.mesh = tm
		r.material_override = glow
		r.position = p + Vector3(0, y, 0)
		root.add_child(r)
	# pupitre incliné avec touches lumineuses
	var deck := Node3D.new()
	deck.position = p + Vector3(0, 1.08, 0.05)
	deck.rotation.x = 0.45
	root.add_child(deck)
	_part(deck, _bx(Vector3(0.9, 0.06, 0.55)), hull, Vector3.ZERO)
	_part(deck, _bx(Vector3(0.92, 0.02, 0.57)), glow, Vector3(0, -0.035, 0), Vector3.ZERO, false)
	var keym := _m("holokey", Color(0.5, 0.9, 1.0), 2.2)
	for i in 12:
		var kx := (i % 3 - 1) * 0.11 - 0.17
		var kz := (i / 3 - 1.5) * 0.1
		_part(deck, _bx(Vector3(0.08, 0.02, 0.07)), keym, Vector3(kx, 0.04, kz), Vector3.ZERO, false)
	_part(deck, _bx(Vector3(0.26, 0.02, 0.36)), _m("holopad", Color(0.15, 0.45, 0.8), 1.2), Vector3(0.24, 0.04, 0), Vector3.ZERO, false)
	# faisceau projecteur vers l écran
	var beam := MeshInstance3D.new()
	var bm := _cy(0.5, 0.55, 0.04, 16)
	bm.cap_top = false
	bm.cap_bottom = false
	beam.mesh = bm
	var bmat := StandardMaterial3D.new()
	bmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	bmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	bmat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	bmat.cull_mode = BaseMaterial3D.CULL_DISABLED
	bmat.albedo_color = Color(cyan, 0.07)
	beam.material_override = bmat
	beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	beam.position = p + Vector3(0, 1.42, -0.12)
	root.add_child(beam)
	# écran holographique
	var scr := MeshInstance3D.new()
	var qm := QuadMesh.new()
	qm.size = Vector2(1.25, 0.72)
	scr.mesh = qm
	var hm := ShaderMaterial.new()
	hm.shader = load("res://shaders/holo.gdshader")
	scr.material_override = hm
	scr.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	scr.position = p + Vector3(0, 2.05, -0.15)
	scr.rotation.x = -0.12
	root.add_child(scr)
	var l := _label(root, txt + "
— CODE REQUIS —", p + Vector3(0, 2.07, -0.14), 30, Color(0.55, 0.92, 1.0))
	l.rotation.x = -0.12
	l.outline_size = 0
	l.double_sided = true
	var icon := _label(root, "◆", p + Vector3(0, 2.62, -0.15), 60, cyan)
	icon.outline_size = 0
	icon.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	# anneau qui tourne au-dessus de l écran
	var ring := MeshInstance3D.new()
	var rt := TorusMesh.new()
	rt.inner_radius = 0.2
	rt.outer_radius = 0.22
	ring.mesh = rt
	ring.material_override = glow
	ring.position = p + Vector3(0, 2.62, -0.15)
	root.add_child(ring)
	var lt := OmniLight3D.new()
	lt.light_color = cyan
	lt.light_energy = 1.4
	lt.omni_range = 4.0
	lt.position = p + Vector3(0, 1.8, 0.3)
	root.add_child(lt)
	var hd := {"mat": hm, "label": l, "ring": ring, "light": lt, "icon": icon, "beam": bmat}
	_holos.append(hd)
	return hd

# code accepté : l écran passe au vert
func _holo_ok(hd: Dictionary, txt: String) -> void:
	(hd.mat as ShaderMaterial).set_shader_parameter("ok", 1.0)
	(hd.label as Label3D).text = txt
	(hd.label as Label3D).modulate = Color(0.55, 1.0, 0.65)
	(hd.icon as Label3D).modulate = Color(0.4, 1.0, 0.55)
	(hd.light as OmniLight3D).light_color = Color(0.4, 1.0, 0.55)
	(hd.beam as StandardMaterial3D).albedo_color = Color(0.4, 1.0, 0.55, 0.07)

func _holo_anim(dt: float) -> void:
	for hd in _holos:
		(hd.ring as Node3D).rotation.y += dt * 1.6
		(hd.ring as Node3D).rotation.x = 0.4 + sin(_box_t * 0.8) * 0.25
		(hd.light as OmniLight3D).light_energy = 1.3 + 0.25 * sin(_box_t * 9.0)

# ================= bunker et coffre
func _build_bunker() -> void:
	var c := BUNKER
	# sol du bunker au plus haut point du terrain sous lui ; porte du côté le plus dégagé (terrain le moins accidenté)
	var hi := -1e9
	for dx in range(-5, 6):
		for dz in range(-5, 6):
			hi = maxf(hi, mars.ground_y(c.x + dx, c.y + dz))
	var best := 0.0
	var best_h := 1e9
	for k in 4:
		var a := k * PI / 2
		var hh := 0.0
		for d in range(5, 20):
			var q := c + Vector2(sin(a), cos(a)) * d
			hh = maxf(hh, absf(mars.ground_y(q.x, q.y) - hi))
		if hh < best_h:
			best_h = hh
			best = a
	var fy := hi + 0.15
	bunker = Node3D.new()
	add_child(bunker)
	bunker.position = Vector3(c.x, fy, c.y)
	bunker.rotation.y = best
	_clear_rocks(bunker.position, 9.0)
	var con := _m("concrete", Color("a39a8c"), 0.0, 0.0, 0.9)
	var dark := _m("dark", Color("34373d"), 0.0, 0.6, 0.5)
	var yel := _m("yellow", Color("f2c230"), 0.4)
	_part(bunker, _bx(Vector3(9, 8, 9)), con, Vector3(0, -4.0, 0))
	_part(bunker, _bx(Vector3(9, 3.6, 0.4)), con, Vector3(0, 1.8, -4.3))
	for s: float in [-1.0, 1.0]:
		_part(bunker, _bx(Vector3(0.4, 3.6, 9)), con, Vector3(s * 4.3, 1.8, 0))
		_part(bunker, _bx(Vector3(3.3, 3.6, 0.4)), con, Vector3(s * 2.85, 1.8, 4.3))
		_part(bunker, _bx(Vector3(0.15, 3.0, 0.45)), yel, Vector3(s * 1.25, 1.5, 4.3), Vector3.ZERO, false)
	_part(bunker, _bx(Vector3(2.4, 0.8, 0.4)), con, Vector3(0, 3.2, 4.3))
	_part(bunker, _bx(Vector3(9.4, 0.4, 9.4)), con, Vector3(0, 3.8, 0))
	_part(bunker, _bx(Vector3(2.5, 0.12, 0.42)), yel, Vector3(0, 2.75, 4.3), Vector3.ZERO, false)
	_label(bunker, "BUNKER 7", Vector3(0, 3.3, 4.56), 120, Color(1, 0.85, 0.4))
	# porte blindée coulissante, devant le mur (glisse vers +X), fermée au début
	SlideDoor.make(bunker, Vector3(0, 0, 4.64), Vector3(2.5, 2.9, 0.14), 2.55, _m("door_metal", Color("5d6168"), 0.0, 0.7, 0.45), yel)
	var l := OmniLight3D.new()
	l.position = Vector3(0, 3.2, 0)
	l.light_color = Color("dfeaff")
	l.light_energy = 1.6
	l.omni_range = 8.0
	bunker.add_child(l)
	_part(bunker, _bx(Vector3(1.6, 0.06, 0.3)), _m("lamp", Color("dfeaff"), 3.0), Vector3(0, 3.57, 0), Vector3.ZERO, false)
	# borne de recharge des boucliers près de l entrée
	ShieldStation.place(bunker, Vector3(-3.3, 0, 2.6))
	# coffre : socle, vitrine, grille qui pivote, voyant
	_part(bunker, _bx(Vector3(1.6, 0.9, 1.4)), dark, Vector3(0, 0.45, -3.3))
	for s: float in [-1.0, 1.0]:
		_part(bunker, _bx(Vector3(0.1, 1.6, 1.4)), dark, Vector3(s * 0.85, 1.7, -3.3))
	_part(bunker, _bx(Vector3(1.8, 0.12, 1.5)), dark, Vector3(0, 2.55, -3.3))
	grille = Node3D.new()
	grille.position = Vector3(-0.8, 0.9, -2.55)
	bunker.add_child(grille)
	var gb := StaticBody3D.new()
	grille.add_child(gb)
	var gcs := CollisionShape3D.new()
	var gsh := BoxShape3D.new()
	gsh.size = Vector3(1.6, 1.6, 0.08)
	gcs.shape = gsh
	gcs.position = Vector3(0.8, 0.8, 0)
	gb.add_child(gcs)
	var met := _m("metal", Color("8a8d93"), 0.0, 0.8, 0.4)
	for i in 8:
		_part(grille, _cy(0.025, 1.6, -1.0, 8), met, Vector3(0.1 + i * 0.2, 0.8, 0), Vector3.ZERO, false)
	for y: float in [0.03, 1.57]:
		_part(grille, _bx(Vector3(1.6, 0.06, 0.06)), met, Vector3(0.8, y, 0), Vector3.ZERO, false)
	box = _make_box()
	bunker.add_child(box)
	box.position = Vector3(0, 1.2, -3.3)
	# console à droite en entrant
	var cr := Node3D.new()
	cr.position = Vector3(2.9, 0, -1.6)
	cr.rotation.y = -PI / 2
	bunker.add_child(cr)
	vault_holo = _console(cr, Vector3.ZERO, "COFFRE — BUNKER 7")
	vault_pt = cr.to_global(Vector3(0, 1, 1.2))
	BuildingSkin.dress("bunker7", bunker)
	# marche ou rampe vers le sol devant la porte (après l habillage, qui compte les pièces)
	var front := bunker.to_global(Vector3(0, 0, 6.5))
	var step := fy - mars.ground_y(front.x, front.z)
	if step > 0.1:
		var L := maxf(step * 3.0, 1.0)
		var ang := atan2(step, L)
		_part(bunker, _bx(Vector3(2.6, 0.3, sqrt(L * L + step * step))), BuildingSkin.worn(Color("8f8b84"), 0.0, 0.9, 0.0, 0.8), Vector3(0, -step / 2 - 0.1, 4.5 + L / 2), Vector3(ang, 0, 0))

# boîte en verre : cadre métallique, filaments bleus lumineux qui ondulent à l intérieur
var fil: Node3D
var box_light: OmniLight3D
var _fil_mat: StandardMaterial3D

func _make_box() -> Node3D:
	var b := Node3D.new()
	var W := Vector3(0.8, 0.5, 0.5)
	var frame := _m("boxframe", Color("2b2f36"), 0.0, 0.85, 0.3)
	# arêtes du cadre
	for ax in 3:
		for sa: float in [-1.0, 1.0]:
			for sb: float in [-1.0, 1.0]:
				var sz := Vector3(0.035, 0.035, 0.035)
				sz[ax] = W[ax] + 0.035
				var p := Vector3.ZERO
				var o := [(ax + 1) % 3, (ax + 2) % 3]
				p[o[0]] = sa * W[o[0]] / 2
				p[o[1]] = sb * W[o[1]] / 2
				_part(b, _bx(sz), frame, p, Vector3.ZERO, false)
	# embouts (électrodes) d où partent les filaments
	for sx: float in [-1.0, 1.0]:
		_part(b, _bx(Vector3(0.05, W.y * 0.6, W.z * 0.6)), frame, Vector3(sx * (W.x / 2 - 0.03), 0, 0), Vector3.ZERO, false)
	# filaments
	_fil_mat = StandardMaterial3D.new()
	_fil_mat.albedo_color = Color.BLACK
	_fil_mat.emission_enabled = true
	_fil_mat.emission = Color(0.2, 0.55, 1.0)
	_fil_mat.emission_energy_multiplier = 6.0
	fil = Node3D.new()
	b.add_child(fil)
	for k in 7:
		var ph := k * 0.9
		var amp := randf_range(0.07, 0.15)
		var prev := Vector3.ZERO
		for i in 15:
			var u := float(i) / 14.0
			var env := sin(u * PI)
			var p := Vector3(lerpf(-0.34, 0.34, u), sin(u * TAU * 1.3 + ph) * amp * env, cos(u * TAU * 1.1 + ph * 1.7) * amp * env)
			if i > 0:
				var d := p - prev
				var mi := MeshInstance3D.new()
				var cm := _cy(0.011, d.length(), -1.0, 6)
				cm.cap_top = false
				cm.cap_bottom = false
				mi.mesh = cm
				mi.material_override = _fil_mat
				mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				mi.transform = Transform3D(Basis(Quaternion(Vector3.UP, d.normalized())), (p + prev) / 2)
				fil.add_child(mi)
			prev = p
	# verre légèrement bleuté (dessiné après les filaments)
	var gm := StandardMaterial3D.new()
	gm.albedo_color = Color(0.65, 0.85, 1.0, 0.16)
	gm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	gm.metallic = 0.2
	gm.roughness = 0.04
	gm.rim_enabled = true
	gm.rim = 0.6
	gm.render_priority = 1
	var glass := MeshInstance3D.new()
	glass.mesh = _bx(W)
	glass.material_override = gm
	glass.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	b.add_child(glass)
	box_light = OmniLight3D.new()
	box_light.light_color = Color(0.35, 0.7, 1.0)
	box_light.light_energy = 1.6
	box_light.omni_range = 4.0
	b.add_child(box_light)
	# code de lancement gravé sur les embouts
	for sx: float in [-1.0, 1.0]:
		var l := _label(b, "CODE
" + code_b, Vector3(sx * (W.x / 2 + 0.005), 0, 0), 22, Color(0.75, 0.92, 1.0))
		l.rotation.y = sx * PI / 2
		l.outline_size = 4
	# colonne de lumière quand la boîte est tombée au sol
	beacon = MeshInstance3D.new()
	var cm := _cy(0.5, 120.0, 0.35, 16)
	cm.cap_top = false
	cm.cap_bottom = false
	beacon.mesh = cm
	var bm := StandardMaterial3D.new()
	bm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	bm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	bm.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	bm.albedo_color = Color(0.3, 0.65, 1.0, 0.35)
	bm.cull_mode = BaseMaterial3D.CULL_DISABLED
	beacon.material_override = bm
	beacon.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	beacon.position.y = 60.0
	beacon.visible = false
	b.add_child(beacon)
	return b

# portée, la boîte ne se voit pas : seule la lumière bleue du porteur montre qu il l a
# (la colonne de lumière, enfant de la boîte, reste gérée à part)
func _show_box(v: bool) -> void:
	for c in box.get_children():
		if c != beacon: (c as Node3D).visible = v

func box_free() -> bool:
	return carrier == null and not done and (vault_open or dropped)

# un combattant prend la boîte (joueur avec □ / R, robot en passant dessus)
func take(f: Fighter) -> void:
	if not box_free(): return
	carrier = f
	dropped = false
	beacon.visible = false
	var gp := box.global_position
	box.get_parent().remove_child(box)
	add_child(box)
	box.global_position = gp
	_show_box(false)
	Sfx.at("build", gp, -2.0, 0.8)
	if f == player:
		took = true
		announce("Boîte récupérée ! Code de lancement inscrit dessus : " + code_b)
	else:
		announce(f.fname + " a pris la boîte ! Détruis-le pour la récupérer")

# ================= rover (Cratère Rouge) : il affiche le code du coffre, et le joueur le conduit où il veut
var buggy: Buggy
var rover_base: Buggy
func _build_rover_screen() -> void:
	var p := Vector3(ROVER_T.x, mars.ground_y(ROVER_T.x, ROVER_T.y) + 0.3, ROVER_T.y)
	_clear_rocks(p, 8.0)
	buggy = Buggy.new()
	add_child(buggy)
	buggy.global_position = p
	buggy.heading = atan2(-ROVER_T.x, -ROVER_T.y - 40.0)   # tourné vers la sortie du cratère
	buggy.set_code(code_a)
	buggy.depart = Transform3D(Basis(Vector3.UP, buggy.heading), p)
	rover_pt = p + Vector3.UP
	# un second rover attend devant la forteresse : le même, sans le code
	var r := Mars.base(28, 24)
	rover_base = Buggy.new()
	rover_base.avec_code = false
	add_child(rover_base)
	rover_base.global_position = Vector3(r.x, mars.ground_y(r.x, r.y) + 0.3, r.y)
	rover_base.heading = 0.3 - PI / 2
	rover_base.depart = Transform3D(Basis(Vector3.UP, rover_base.heading), rover_base.global_position)

# ================= déroulement
func announce(s: String) -> void:
	var hud = hud_layer.get_child(0) if hud_layer else null
	if hud and hud.has_method("show_event"): hud.show_event(s)

func _process(dt: float) -> void:
	if cin_t >= 0.0:
		_cinematic(dt)
		return
	if not actif:
		_holo_anim(dt)
		return
	var pp := player.global_position
	if buggy: rover_pt = buggy.global_position + Vector3.UP
	if knows_a and buggy: buggy.holo.reveler()
	if not knows_a and player.alive and pp.distance_to(rover_pt) < 7.5:
		knows_a = true
		announce("Code du coffre : " + code_a + " — prends le rover pour aller au Bunker 7")
		Sfx.ui("beep", -6.0, 1.6)
	# la boîte (invisible) suit celui qui la porte et tombe s il est détruit
	if carrier:
		if not carrier.alive or not is_instance_valid(carrier):
			_drop()
		else:
			var f := Vector3(sin(carrier.yaw), 0, cos(carrier.yaw))
			box.global_position = carrier.global_position + Vector3.UP * carrier.h * 0.6 - f * (carrier.radius * carrier.bulk + 0.3)
			box.rotation = Vector3(0, carrier.yaw + PI / 2, 0)
	if dropped: box.rotation.y += dt * 0.8
	# colonne de lumière bleue au-dessus de la boîte, visible de loin (sauf quand c est toi qui la portes)
	beacon.visible = carrier != player and not done
	# filaments qui ondulent, lumière qui palpite
	_box_t += dt
	_holo_anim(dt)
	fil.rotation.x += dt * 0.9
	_fil_mat.emission_energy_multiplier = 8.0 + 3.0 * sin(_box_t * 7.0) + randf() * 1.5
	box_light.light_energy = 1.4 + 0.4 * sin(_box_t * 7.0)
	for n in get_tree().get_nodes_in_group("fighters"): (n as Fighter).has_box = n == carrier   # sa lumière devient bleue
	# action proposée
	prompt = ""
	_use = ""
	if keypad.visible or not player.alive or player.frozen: return
	if not vault_open and pp.distance_to(vault_pt) < 2.0:
		prompt = "saisir le code du coffre"
		_use = "vault"
	elif box_free() and pp.distance_to(box.global_position) < 2.6:
		prompt = "prendre la boîte"
		_use = "take"
	elif not hatch_open and pp.distance_to(console_pt) < 2.0:
		prompt = "saisir le code de lancement"
		_use = "rocket"
	elif hatch_open and carrier == player and pp.distance_to(soute_pt) < 2.8:
		prompt = "mettre la boîte dans la soute"
		_use = "insert"

# appelé par le joueur (□ / R)
func use() -> void:
	match _use:
		"vault":
			_pad_kind = "vault"
			_freeze(true)
			keypad.open("Coffre du Bunker 7")
		"rocket":
			_pad_kind = "rocket"
			_freeze(true)
			keypad.open("Console de lancement")
		"take":
			take(player)
		"insert":
			carrier = null
			_show_box(true)
			box.global_position = soute_pt + Vector3.UP * 0.1
			box.rotation = Vector3.ZERO
			Sfx.at("door", soute_pt, 0.0, 0.8)
			create_tween().tween_property(box, "global_position", soute_pt - Vector3.UP * 0.6, 0.8)
			create_tween().tween_property(lid, "rotation:x", 0.0, 0.8).set_delay(0.6)
			done = true
			get_tree().create_timer(1.6, false).timeout.connect(start_launch)
	prompt = ""

func _on_code(c: String) -> void:
	var ok := c == (code_a if _pad_kind == "vault" else code_b)
	keypad.result(ok)
	if not ok: return
	if _pad_kind == "vault":
		_holo_ok(vault_holo, "COFFRE — BUNKER 7
ACCÈS AUTORISÉ")
		vault_open = true
		Sfx.at("door", vault_pt, 0.0, 1.0)
		create_tween().tween_property(grille, "rotation:y", 1.9, 1.2).set_delay(0.5)
		get_tree().create_timer(0.9, false).timeout.connect(func() -> void: announce("Coffre ouvert : prends la boîte et apporte-la à la fusée (Pas de Tir)"))
	else:
		_holo_ok(rocket_holo, "CONSOLE DE LANCEMENT
SOUTE OUVERTE")
		hatch_open = true
		Sfx.at("door", soute_pt, 0.0, 0.9)
		create_tween().tween_property(lid, "rotation:x", -1.9, 1.0).set_delay(0.5)
		get_tree().create_timer(0.9, false).timeout.connect(func() -> void:
			announce("Soute ouverte : dépose la boîte !" if carrier == player else "Soute ouverte : il faut maintenant la boîte du bunker"))

func _on_pad_closed() -> void:
	get_tree().create_timer(0.15, false).timeout.connect(func() -> void: _freeze(false))

func _freeze(on: bool) -> void:
	player.frozen = on

func _drop() -> void:
	var p := carrier.global_position if is_instance_valid(carrier) else box.global_position
	p = Vector3(clampf(p.x, -168, 168), p.y, clampf(p.z, -168, 168))      # jamais hors de portée du signal
	carrier = null
	dropped = true
	_show_box(true)
	box.global_position = Vector3(p.x, mars.ground_y(p.x, p.z) + 0.35, p.z)
	beacon.visible = true
	announce("La boîte est tombée ! Va la chercher (colonne bleue)")

# autre mode de jeu : le décor reste, la mission et le rover disparaissent
func mettre_de_cote() -> void:
	actif = false
	remove_from_group("endgame")
	prompt = ""
	beacon.visible = false
	_show_box(false)
	if buggy:
		buggy.remove_from_group("vehicles")
		buggy.queue_free()
		buggy = null
	rover_base.garer()

# objectifs pour le HUD : [texte, fait]
func objectives() -> Array:
	return [
		["Code du coffre : " + code_a if knows_a else "Trouver le code (rover, Cratère Rouge)", knows_a],
		["Ouvrir le coffre du Bunker 7" + (" : code " + code_a if knows_a else " (Mine de Fer)"), vault_open],   # le code reste lisible à l étape où on le tape
		[_box_txt(), carrier == player or (took and carrier == null and not dropped)],
		["Console de la fusée" + (" : code " + code_b if carrier == player else " : saisir le code"), hatch_open],
		["Mettre la boîte dans la soute", done]]

func _box_txt() -> String:
	if carrier == player: return "Boîte : code de lancement " + code_b
	if carrier: return "Un robot a la boîte : détruis-le !"
	if dropped: return "Récupérer la boîte (au sol)"
	return "Prendre la boîte"

# repères de la carte : [position, couleur, nom, objectif en cours]
func markers() -> Array:
	var m := []
	m.append([rover_pt, Ui.ORANGE, "Rover", not knows_a])
	if not rover_base.dead: m.append([rover_base.global_position, Ui.ORANGE, "Rover", false])
	m.append([bunker.global_position, Ui.ORANGE, "Bunker 7", false])
	if carrier != player and not done:
		m.append([box.global_position, Ui.GLACE, _box_name(), true])
	m.append([rocket_base, Ui.ORANGE, "Fusée", carrier == player])
	return m

func _box_name() -> String:
	if carrier: return "Boîte (robot)"
	if not vault_open: return "Boîte (coffre)"
	return "Boîte"

# repères affichés à l écran (HUD) : la boîte, et la prochaine étape : [position, couleur, nom]
func waypoints() -> Array:
	var w := []
	if done or cin_t >= 0.0: return w
	if carrier != player: w.append([box.global_position, Ui.GLACE, _box_name()])
	var y := Ui.ORANGE
	if not knows_a and not vault_open: w.append([rover_pt, y, "Code du coffre (rover)"])
	elif carrier == player: w.append([soute_pt if hatch_open else console_pt, y, "Soute de la fusée" if hatch_open else "Console de la fusée"])
	return w

# ================= décollage
var cin_t := -1.0
var cam: Camera3D
var rocket_v := 0.0
var rocket_h := 0.0
var flame: Node3D
var flame_l: OmniLight3D
var r_snd: AudioStreamPlayer3D
var _ov: _Overlay
var _env: Environment
var _fog0 := 0.0
var _ignited := false
var smoke: LaunchSmoke
var _puffs := 0.0
var _trail := 0.0
var _flames: Array[ShaderMaterial] = []
var _sun_dir := Vector3(0.84, 0.41, 0.36)
var _flakes: CPUParticles3D

func start_launch() -> void:
	if cin_t >= 0.0: return
	# images de l espace chargées d avance, pour ne pas saccader en sortant de l atmosphère
	for f: String in ["lune_couleur", "lune_relief", "terre_couleur"]: _cache.append(load("res://assets/espace/" + f + ".webp"))
	cin_t = 0.0
	player.frozen = true
	keypad.visible = false
	if hud_layer: hud_layer.visible = false
	# le reste du monde s arrête pendant la cinématique
	for gname in ["fighters", "drones", "turrets"]:
		for n in get_tree().get_nodes_in_group(gname):
			if n != player: n.process_mode = Node.PROCESS_MODE_DISABLED
	if cold: cold.process_mode = Node.PROCESS_MODE_DISABLED
	rocket_body.process_mode = Node.PROCESS_MODE_DISABLED   # plus de collision : la navette va bouger
	cam = Camera3D.new()
	cam.far = 4000.0
	cam.near = 0.2
	add_child(cam)
	cam.make_current()
	_env = get_world_3d().environment
	if _env: _fog0 = _env.fog_density
	# plaine au-delà du sol lointain (vue d en haut), même matière
	var gm: Material = null
	for ch in mars._body.get_children():
		if ch is MeshInstance3D: gm = (ch as MeshInstance3D).material_override
	var M := Lointain.FIN
	var E := 3000.0
	for r: Rect2 in [Rect2(-E, -E, 2 * E, E - M), Rect2(-E, M, 2 * E, E - M), Rect2(-E, -M, E - M, 2 * M), Rect2(M, -M, E - M, 2 * M)]:
		var mi := MeshInstance3D.new()
		var pm := PlaneMesh.new()
		pm.size = r.size + Vector2(2, 2)
		mi.mesh = pm
		mi.material_override = gm if gm else _m("farground", Color("a8643c"), 0.0, 0.0, 1.0)
		mi.position = Vector3(r.get_center().x, -0.4, r.get_center().y)
		add_child(mi)
	var sun := get_tree().get_first_node_in_group("soleil") as Node3D
	if sun: _sun_dir = sun.global_basis.z.normalized()
	smoke = LaunchSmoke.new()
	smoke.sol = mars.pad_y + 0.4
	add_child(smoke)
	smoke.sun(_sun_dir)
	# deux jets bleus par réacteur : une gaine qui s évase et un cœur très brillant
	flame = Node3D.new()
	rocket.add_child(flame)
	for j in 4:
		var mi := MeshInstance3D.new()
		mi.mesh = _jet_mesh()
		mi.position = ENGINES[j / 2]
		var fm := ShaderMaterial.new()
		fm.shader = load("res://shaders/flame.gdshader")
		fm.set_shader_parameter("bruit", BuildingSkin._noise)
		fm.set_shader_parameter("rayon", 1.45 * SHIP)
		fm.set_shader_parameter("coeur", float(j % 2))
		fm.set_shader_parameter("force", 0.0)
		fm.render_priority = j % 2 - 1          # la fumée passe devant
		mi.material_override = fm
		mi.custom_aabb = AABB(Vector3(-40, -260, -40), Vector3(80, 265, 80))
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		flame.add_child(mi)
		_flames.append(fm)
	flame_l = OmniLight3D.new()
	flame_l.light_color = Color("5aa2ff")
	flame_l.omni_range = 190.0
	flame_l.omni_attenuation = 0.8
	flame_l.light_energy = 0.0
	flame_l.position.y = 1.0
	rocket.add_child(flame_l)
	for z in get_tree().get_nodes_in_group("tour"): (z as LaunchTower).open_arms(2.4)
	Sfx.ui("alarm", -10.0, 0.8)

# tube ouvert de rayon 1, de y = 0 à y = -1 : le shader lui donne sa forme
static func _jet_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rows := 64
	var seg := 64
	for j in rows + 1:
		var y := -pow(float(j) / rows, 1.5)
		for i in seg + 1:
			var n := Vector3(cos(i * TAU / seg), 0, sin(i * TAU / seg))
			st.set_normal(n)
			st.set_uv(Vector2(float(i) / seg, -y))
			st.add_vertex(n + Vector3(0, y, 0))
	for j in rows:
		for i in seg:
			var a := j * (seg + 1) + i
			for k: int in [a, a + 1, a + seg + 1, a + 1, a + seg + 2, a + seg + 1]: st.add_index(k)
	return st.commit()

func _ignite() -> void:
	_ignited = true
	for fm in _flames: create_tween().tween_method(func(v: float) -> void: fm.set_shader_parameter("force", v), 0.0, 1.0, 0.5)
	create_tween().tween_property(flame_l, "light_energy", 22.0, 0.6)
	create_tween().tween_method(func(v: float) -> void: _soot.set_shader_parameter("suie", v), 0.3, 1.0, 6.0)
	r_snd = Sfx.attach("rocket", rocket, 8.0, 60.0)
	r_snd.max_distance = 4000.0
	r_snd.bus = "Sons"
	create_tween().tween_property(r_snd, "volume_db", 8.0, 1.2).from(-14.0)   # les réacteurs montent en puissance
	Sfx.at("explosion", rocket_base, 6.0, 0.55, 80.0)
	# éclats de glace qui se détachent de la coque
	_flakes = Fx._emitter(Fx._pmat(false), 0.5, 260, 5.0)
	_flakes.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	_flakes.emission_box_extents = Vector3(9, 34, 7)
	_flakes.position.y = 46.0
	_flakes.direction = Vector3.DOWN
	_flakes.spread = 60.0
	_flakes.gravity = Vector3(0, -7, 0)
	_flakes.initial_velocity_min = 2.0
	_flakes.initial_velocity_max = 11.0
	_flakes.scale_amount_min = 0.3
	_flakes.scale_amount_max = 1.2
	_flakes.color_ramp = Fx._ramp([Color(0.9, 0.95, 1, 0.9), Color(0.8, 0.88, 1, 0.8), Color(0.7, 0.8, 1, 0.0)])
	rocket.add_child(_flakes)

# fumée : gros nuage au sol tant que la navette est basse, puis colonne soufflée vers le bas, au bout des flammes
func _smoke(dt: float, h0: float) -> void:
	var q: float = [0.42, 0.65, 1.0][Settings.quality]
	var k := clampf((cin_t - 3.0) / 1.2, 0.0, 1.0) * (1.0 - smoothstep(60.0, 190.0, rocket_h))
	_puffs += dt * 52.0 * k * q
	while _puffs >= 1.0:
		_puffs -= 1.0
		smoke.ground(rocket_base, 1.0 - smoothstep(18.0, 70.0, rocket_h))
		if rocket_h < 45.0 and randf() < 0.5: smoke.blast(rocket_base)
	if rocket_h > 14.0:
		_trail += dt * (30.0 + rocket_v * 1.1) * q * smoothstep(14.0, 75.0, rocket_h)
		while _trail >= 1.0:
			_trail -= 1.0
			var e: Vector3 = ENGINES[randi() % 2]
			# elle naît au bout des flammes, chassée vers le bas par les réacteurs ; plus bas elle freine, s étale et gonfle
			var bas := randf_range(0.62, 1.0)
			var y := rocket_base.y + lerpf(h0, rocket_h, randf()) + e.y - bas * minf(_jet_len(), rocket_h + 2.0)
			var a := randf() * TAU
			var d := Vector3(cos(a), 0, sin(a))
			smoke.puff(Vector3(rocket_base.x + e.x * 0.8, y, rocket_base.z) + d * randf_range(0.5, 4.0), d * randf_range(3.0, 11.0) + Vector3(0, -randf_range(45.0, 95.0), 0),
				randf_range(8.0, 12.0), randf_range(19.0, 29.0), randf_range(8.0, 12.0), 0.55)
	smoke.foyer = Vector3(rocket_base.x, maxf(rocket.position.y - 14.0, rocket_base.y + 4.0), rocket_base.z)
	smoke.lueur = clampf((cin_t - 3.0) * 2.0, 0.0, 1.0) * (0.9 + 0.1 * sin(cin_t * 41.0))
	smoke.step(dt, cam, rocket_base)

func _jet_len() -> float:
	return lerpf(58.0, 125.0, smoothstep(0.0, 140.0, rocket_h))

func _cinematic(dt: float) -> void:
	cin_t += dt
	var t := cin_t
	if t >= 3.0 and not _ignited: _ignite()
	if t >= LEG_AT and not _legs_in: _retract_legs()
	# montée : lente au début, puis de plus en plus franche
	var h0 := rocket_h
	if t >= 5.0:
		rocket_v += minf(2.0 + (t - 5.0) * 0.55, 7.0) * dt
		rocket_h += rocket_v * dt
		rocket.position = rocket_base + Vector3.UP * rocket_h
	# sortie de l atmosphère : on passe dans l espace, au-dessus de la planète entière
	if t >= SPACE_AT and not _space: _go_space()
	if _space:
		_space_shot(t, dt)
	else:
		_camera(t)
		for fm in _flames: fm.set_shader_parameter("longueur", _jet_len())
		if _ignited: _smoke(dt, h0)
	_ov.queue_redraw()
	if apres.is_valid():
		if t >= END_AT + 2.8 or (t > 6.0 and Input.is_action_just_pressed("jump")):
			set_process(false)
			apres.call()
		return
	if t >= END_AT + 2.5 and Input.is_action_just_pressed("jump"):
		get_tree().reload_current_scene()

# les quatre plans avant l espace
func _camera(t: float) -> void:
	var b := rocket_base
	var shake := Vector3.ZERO
	if _ignited: shake = Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)) * clampf(0.35 - rocket_h * 0.003, 0.0, 0.35)
	if t < 3.0:
		# 1. au pied de la tour : les bras s écartent
		cam.fov = 62.0
		cam.global_position = _above(b + Vector3(-16.0 + t * 3.0, 5.0 + t * 1.5, 88.0), 2.0)
		cam.look_at(b + Vector3(12, 50, 0), Vector3.UP)
		_set_fog(1.0)
	elif t < 5.2:
		# 2. les réacteurs s allument, la fumée arrive sur nous
		cam.fov = 50.0
		cam.global_position = b + Vector3(-9.0, 5.0, 56.0 + (t - 3.0) * 4.0) + shake * 0.6
		cam.look_at(b + Vector3(1, 12, 0) + shake * 0.3, Vector3.UP)
	elif t < 11.5:
		# 3. vue large : le nuage avale le pas de tir, la navette en sort
		cam.fov = 47.0
		cam.global_position = _above(b + Vector3(-70.0 + (t - 5.2) * 3.0, 34.0, 215.0), 6.0) + shake * 0.25
		cam.look_at(b + Vector3(6, 58.0 + rocket_h * 0.62, 0), Vector3.UP)
		_set_fog(0.35)
	else:
		# 4. on monte avec elle : la colonne de fumée et la plaine en dessous
		cam.fov = 66.0
		cam.global_position = _above(b + Vector3(195.0, 22.0 + rocket_h * 0.22, 235.0), 6.0)
		cam.look_at(b + Vector3(0, 34.0 + rocket_h * 0.62, 0), Vector3.UP)
		_set_fog(0.2)

func _above(p: Vector3, d: float) -> Vector3:
	return Vector3(p.x, maxf(p.y, mars.ground_y(p.x, p.z) + d), p.z)

const SPACE_AT := 17.5
const END_AT := 23.5
const SPACE_O := Vector3(0, 20000, 0)   # centre de la planète, loin au-dessus de la carte
const PLANET_R := 3000.0
const EARTH_DIR := Vector3(-0.30, -0.10, -0.95)
var _space := false
var planet: Node3D
var _nav: Array = []
var _cache: Array = []

func _space_mat(shader: String) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/" + shader + ".gdshader")
	m.set_shader_parameter("light_dir", _sun_dir)
	return m

func _ball(r: float, m: Material, p: Vector3, seg := 160) -> MeshInstance3D:
	var sm := SphereMesh.new()
	sm.radius = r
	sm.height = r * 2.0
	sm.radial_segments = seg
	sm.rings = seg / 2
	var mi := MeshInstance3D.new()
	mi.mesh = sm
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	mi.position = p
	return mi

func _go_space() -> void:
	_space = true
	smoke.visible = false
	var pm := _space_mat("planet")
	pm.set_shader_parameter("grey", 1.0 if Mars.lune() else 0.0)
	pm.set_shader_parameter("couleur", load("res://assets/espace/lune_couleur.webp"))
	pm.set_shader_parameter("relief", load("res://assets/espace/lune_relief.webp"))
	pm.set_shader_parameter("roche", load(Mars.SOL_LUNE + "rocaille_couleur.webp"))
	pm.set_shader_parameter("roche_relief", load(Mars.SOL_LUNE + "rocaille_relief.webp"))
	pm.set_shader_parameter("bruit", BuildingSkin._noise)
	planet = _ball(PLANET_R, pm, SPACE_O, 256)
	planet.rotation = Vector3(1.0, 0.4, 0.35)     # on survole l équateur, pas la calotte
	if Mars.lune():
		var em := _space_mat("earth")
		em.set_shader_parameter("couleur", load("res://assets/espace/terre_couleur.webp"))
		var e := _ball(1150.0, em, SPACE_O + Vector3.UP * (PLANET_R + 600.0) + EARTH_DIR.normalized() * 15000.0, 96)
		e.rotation = Vector3(0.35, 1.9, 0.2)
	else:
		_ball(PLANET_R * 1.015, _space_mat("atmo"), SPACE_O, 160)
		var mm := _space_mat("planet")          # Phobos
		for k: String in ["couleur", "relief", "roche", "roche_relief", "bruit"]: mm.set_shader_parameter(k, pm.get_shader_parameter(k))
		mm.set_shader_parameter("grey", 1.0)
		_ball(170.0, mm, SPACE_O + Vector3.UP * (PLANET_R + 700.0) + EARTH_DIR.normalized() * 7000.0, 64).scale = Vector3(1.25, 0.9, 1.0)
	cam.far = 40000.0
	cam.near = 1.0
	if _env:
		_env.fog_enabled = false
		var sky := Sky.new()
		var skm := ShaderMaterial.new()
		skm.shader = load("res://shaders/stars.gdshader")
		skm.set_shader_parameter("soleil", _sun_dir)
		skm.set_shader_parameter("bruit", BuildingSkin._noise)
		sky.sky_material = skm
		_env.sky = sky
		_env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
		_env.ambient_light_color = Color(0.55, 0.6, 0.72)
		_env.ambient_light_energy = 0.16
	# lumière de la planète éclairée, par en dessous
	var bounce := DirectionalLight3D.new()
	bounce.light_color = Color("cfd2d8") if Mars.lune() else Color("e09a68")
	bounce.light_energy = 0.35
	bounce.sky_mode = DirectionalLight3D.SKY_MODE_LIGHT_ONLY
	add_child(bounce)
	bounce.look_at_from_position(Vector3(0.3, -1, 0.2), Vector3.ZERO, Vector3.BACK)
	# dans le vide le jet s étale
	for i in _flames.size():
		_flames[i].set_shader_parameter("longueur", 95.0)
		_flames[i].set_shader_parameter("evase", 1.9 if i % 2 == 0 else 1.0)
		_flames[i].set_shader_parameter("remous", 0.25)
		_flames[i].set_shader_parameter("force", 0.75 if i % 2 == 0 else 1.0)
	flame_l.light_energy = 9.0
	flame_l.omni_range = 70.0
	# glace et poussière qui partent en arrière, dans le repère de la navette
	_flakes.local_coords = true
	_flakes.amount = 170
	_flakes.emission_box_extents = Vector3(60, 90, 60)
	_flakes.position.y = 90.0
	_flakes.gravity = Vector3.ZERO
	_flakes.spread = 5.0
	_flakes.initial_velocity_min = 14.0
	_flakes.initial_velocity_max = 40.0
	_flakes.preprocess = 4.0
	_flakes.restart()
	# feux de position
	for e: Array in [[Vector3(-9.1, 5.6, 0), Color("ff2a1c")], [Vector3(9.1, 5.6, 0), Color("27ff5a")], [Vector3(0, 33.0, -2.6), Color("ffffff")]]:
		var m := StandardMaterial3D.new()
		m.albedo_color = e[1]
		m.emission_enabled = true
		m.emission = e[1]
		m.emission_energy_multiplier = 14.0
		var mi := _ball(0.45, m, Vector3.ZERO, 12)
		mi.reparent(rocket, false)
		mi.position = (e[0] as Vector3) * SHIP
		_nav.append(mi)

func _space_shot(t: float, dt: float) -> void:
	if r_snd:   # dans l espace : réacteurs feutrés, puis silence avec le fondu au noir
		var fin := clampf((t - END_AT + 1.2) / 2.5, 0.0, 1.0)
		r_snd.max_db = move_toward(r_snd.max_db, -8.0, dt * 12.0)
		r_snd.volume_db = lerpf(8.0, -90.0, fin)
	var u := t - SPACE_AT
	var side := Vector3(0.45, 0, 0.89).normalized()
	var droite := Vector3.UP.cross(side).normalized()
	planet.rotate_x(dt * 0.004)
	# la navette passe devant l horizon, la Terre derrière elle
	rocket.position = SPACE_O + Vector3.UP * (PLANET_R + 210.0 + u * 26.0)
	rocket.basis = Basis(side, -0.42 + u * 0.02) * Basis(Vector3.UP, 0.5 + u * 0.05)
	var mid := rocket.to_global(Vector3(0, 42, 0))
	cam.fov = 56.0
	cam.global_position = mid + side * (185.0 - u * 6.0) + Vector3.UP * (30.0 - u * 3.0) + droite * (u * 4.0)
	cam.look_at(mid + Vector3.DOWN * 22.0 + droite * 14.0, Vector3.UP)
	for i in 3: (_nav[i] as Node3D).visible = fmod(t + i * 0.33, 1.3) < 0.22

func _set_fog(k: float) -> void:
	if _env: _env.fog_density = _fog0 * k

# texte de la cinématique (bandes noires, compte à rebours, fondu, victoire)
class _Overlay extends Control:
	var eg: Endgame
	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
	func _process(_dt: float) -> void:
		size = get_viewport_rect().size
	func _draw() -> void:
		if eg == null or eg.cin_t < 0.0: return
		var S := size
		var t := eg.cin_t
		var bar := S.y * 0.1
		draw_rect(Rect2(0, 0, S.x, bar), Color.BLACK)
		draw_rect(Rect2(0, S.y - bar, S.x, bar), Color.BLACK)
		if t < 5.5:
			var n := maxi(0, 5 - int(t))
			var u := fmod(t, 1.0) if n > 0 else (t - 5.0) * 0.5
			var a := clampf((1.0 - u) * 2.5, 0.0, 1.0)
			Ui.txt(self, Vector2(S.x / 2, S.y * 0.34), "Décollage" if n == 0 else str(n), 120 if n == 0 else 170 - int(u * 20.0), Color(Ui.CLAIR, a), 0, true, true)
			for k in 5:
				draw_rect(Rect2(S.x / 2 - 128 + k * 52, S.y * 0.34 + 26, 46, 5), Ui.ORANGE if k < mini(5, int(t) + 1) else Color(1, 1, 1, 0.25))
		# fondus entre les plans et à la fin
		# traversée de l atmosphère : voile de poussière orangée
		var haze := clampf(1.0 - absf(t - Endgame.SPACE_AT) / 1.1, 0.0, 1.0)
		if haze > 0.0: draw_rect(Rect2(Vector2.ZERO, S), Color(Mars.look().haze as Color, smoothstep(0.0, 0.6, haze)))
		var fade := 0.0
		fade = maxf(fade, clampf((t - END_AT + 1.2) / 2.0, 0.0, 1.0))
		if fade > 0.0: draw_rect(Rect2(Vector2.ZERO, S), Color(0, 0, 0, clampf(fade, 0.0, 1.0)))
		if eg.apres.is_valid() and t > 6.0 and t < END_AT: Ui.aides(self, Vector2(S.x - 40, S.y - bar * 0.5), [["jump", "passer"]], 20, 1.0, 1)
		if t > END_AT:
			var a := clampf((t - END_AT) / 1.0, 0.0, 1.0)
			var y := S.y * 0.46
			Ui.txt(self, Vector2(S.x / 2, y), eg.titre, 104, Color(Ui.CLAIR, a), 0, true)
			var l := 330.0 * smoothstep(0.0, 1.0, (t - END_AT) / 1.2)
			draw_line(Vector2(S.x / 2 - l, y + 30), Vector2(S.x / 2 + l, y + 30), Color(Ui.ORANGE, a), 4.0)
			if eg.apres.is_valid(): return
			Ui.txt(self, Vector2(S.x / 2, y + 74), "La fusée a quitté " + ("la Lune" if Mars.lune() else "Mars") + " avec la boîte à bord", 26, Color(Ui.CLAIR, 0.8 * a), 0)
			if t > END_AT + 2.5: Ui.aides(self, Vector2(S.x / 2, y + 150), [["jump", "rejouer"]], 22, 1.0, 0)
