class_name Rayon
extends HardSurface
# Rayon porteur de la navette : une large colonne de lumière bleue, diffuse, où passent d autres couleurs. Elle tombe du ventre
# jusqu au sol, enveloppe le robot et le porte à bord (ou le dépose dans la station).
# L origine est au sol, sous le centre de la navette.

const R := 2.1
const VENTRE := 10.1      # hauteur du ventre de la navette
const LOGE := 11.2        # passager à bord : caché dans la coque
const PRISE := 1.9        # distance du centre où le rayon attrape le robot
const TEINTES := [Color("ffc62a"), Color("8a2cff"), Color("22e066"), Color("ff4d9a"), Color("a5622a")]

var fin := 1.0              # finesse : 1 pour la navette, 0.36 sous un chasseur
var ventre := VENTRE       # hauteur de l émetteur au-dessus du sol
var loge := LOGE
var allume := false
var _force := 0.0
var _front := 0.0
var _mat_r: ShaderMaterial
var _vol: MeshInstance3D
var _lueur: StandardMaterial3D
var _lampes: Array[OmniLight3D] = []
var _grains: CPUParticles3D
var _fond: AudioStreamPlayer3D
var _t := 0.0

func _mat(k: String) -> Material:
	match k:
		"sombre": return BuildingSkin.worn(Color("2b2d31"), 0.6, 0.45, 0.5, 0.4)
		"acier": return BuildingSkin.worn(Color("8d9198"), 0.85, 0.32, 0.4, 0.3)
		"lueur": return _lueur
	return null

func _ready() -> void:
	collision_layer = 0
	_lueur = StandardMaterial3D.new()
	_lueur.albedo_color = Color("0b1830")
	_lueur.emission_enabled = true
	_lueur.emission = Color("1e62ff")
	_lueur.emission_energy_multiplier = 0.0
	# l émetteur dans le ventre : collerette épaisse, lentille, griffes
	_turn("sombre", [Vector2(fin * (R + 0.15), ventre - 0.16), Vector2(fin * (R + 0.2), ventre - 0.42), Vector2(fin * (R + 0.65), ventre - 0.36), Vector2(fin * (R + 0.8), ventre + 0.3)], 48)
	_turn("acier", [Vector2(fin * (R + 0.28), ventre - 0.43), Vector2(fin * (R + 0.48), ventre - 0.41)], 48)
	_turn("lueur", [Vector2(0.0, ventre - 0.16), Vector2(fin * (R + 0.15), ventre - 0.16)], 48)
	for r: float in [0.55 * fin, 1.1 * fin, 1.65 * fin]: _turn("sombre", [Vector2(r - 0.05, ventre - 0.165), Vector2(r - 0.02, ventre - 0.22), Vector2(r + 0.02, ventre - 0.22), Vector2(r + 0.05, ventre - 0.165)], 40)
	for i in 6:
		var a := i * TAU / 6
		_box("sombre", Vector3(R * fin, 0.05, 0.06), Vector3(cos(a) * R * fin * 0.55, ventre - 0.19, -sin(a) * R * fin * 0.55), Vector3(0, a, 0), 0.01)
		_box("acier", Vector3(0.5 * fin, 0.16, 0.34 * fin), Vector3(cos(a) * (R + 0.45) * fin, ventre - 0.42, -sin(a) * (R + 0.45) * fin), Vector3(0, a, 0), 0.03)
	_finish()
	# la colonne
	BuildingSkin._make_noise()
	_mat_r = ShaderMaterial.new()
	_mat_r.shader = load("res://shaders/rayon.gdshader")
	_mat_r.set_shader_parameter("bruit", BuildingSkin._noise)
	_mat_r.set_shader_parameter("haut", ventre - 0.2)
	if fin < 1.0:
		_mat_r.set_shader_parameter("r_bas", 1.75)
		_mat_r.set_shader_parameter("r_haut", 0.95)
		_mat_r.set_shader_parameter("dense", 1.9)
	_mat_r.render_priority = 2
	var cm := CylinderMesh.new()
	cm.top_radius = 4.8
	cm.bottom_radius = 4.8
	cm.height = ventre - 0.2
	cm.radial_segments = 32
	_vol = MeshInstance3D.new()
	_vol.mesh = cm
	_vol.material_override = _mat_r
	_vol.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var porteur := Node3D.new()      # le shader compte les hauteurs depuis le sol
	add_child(porteur)
	var am := ArrayMesh.new()
	var st := SurfaceTool.new()
	st.append_from(cm, 0, Transform3D(Basis(), Vector3(0, cm.height / 2, 0)))
	st.commit(am)
	_vol.mesh = am
	porteur.add_child(_vol)
	for y: float in [1.6, ventre * 0.51, ventre - 1.2]:
		var l := OmniLight3D.new()
		l.omni_range = 9.0
		l.position.y = y
		l.light_energy = 0.0
		add_child(l)
		_lampes.append(l)
	# grains de lumière portés par le rayon
	_grains = CPUParticles3D.new()
	_grains.amount = 70
	_grains.lifetime = 3.6
	_grains.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	_grains.emission_box_extents = Vector3(1.5, 0.6, 1.5) * lerpf(0.4, 1.0, fin)
	_grains.spread = 6.0
	_grains.gravity = Vector3.ZERO
	_grains.initial_velocity_min = 1.4
	_grains.initial_velocity_max = 2.6
	_grains.scale_amount_min = 0.4
	_grains.scale_amount_max = 1.2
	var c := Curve.new()
	for p: Vector2 in [Vector2(0, 0), Vector2(0.2, 1), Vector2(0.75, 1), Vector2(1, 0)]: c.add_point(p)
	_grains.scale_amount_curve = c
	var g := Gradient.new()
	g.interpolation_mode = Gradient.GRADIENT_INTERPOLATE_CONSTANT
	g.offsets = PackedFloat32Array([0.0, 0.55, 0.64, 0.73, 0.82, 0.91])
	g.colors = PackedColorArray([Color("7cc0ff"), TEINTES[0], TEINTES[1].lightened(0.3), TEINTES[2], TEINTES[3], TEINTES[4]])
	_grains.color_initial_ramp = g
	var q := QuadMesh.new()
	q.size = Vector2(0.09, 0.09)
	var rond := GradientTexture2D.new()
	rond.width = 32
	rond.height = 32
	rond.fill = GradientTexture2D.FILL_RADIAL
	rond.fill_from = Vector2(0.5, 0.5)
	rond.fill_to = Vector2(0.5, 0.0)
	rond.gradient = Gradient.new()
	rond.gradient.colors = PackedColorArray([Color.WHITE, Color(1, 1, 1, 0)])
	var gm := StandardMaterial3D.new()
	gm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	gm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	gm.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	gm.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	gm.billboard_keep_scale = true
	gm.vertex_color_use_as_albedo = true
	gm.albedo_color = Color(1.6, 1.6, 1.6)
	gm.albedo_texture = rond
	gm.render_priority = 3
	q.material = gm
	_grains.mesh = q
	_grains.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_grains.emitting = false
	add_child(_grains)
	_fond = Sfx.attach("rayon_fond", self, -60.0, 9.0)
	_fond.autoplay = false
	_fond.position.y = 3.0
	sens(1.0)
	_applique()

# la lumière monte (1 : elle emporte) ou descend (-1 : elle dépose)
func sens(s: float) -> void:
	_mat_r.set_shader_parameter("sens", s)
	_grains.direction = Vector3(0, s, 0)
	_grains.position.y = 0.6 if s > 0.0 else ventre - 1.4

func allumer(oui: bool, vite := false) -> void:
	if oui == allume and not vite: return
	allume = oui
	_grains.emitting = oui
	if oui and not _fond.playing: _fond.play()
	if vite:
		_force = float(oui)
		_front = float(oui)
		_applique()
	elif oui: Sfx.at("rayon", global_position + Vector3.UP * 3.0, -3.0, 1.15, 16.0)

func _process(dt: float) -> void:
	_t += dt
	if not allume and _force <= 0.0: return
	_front = move_toward(_front, 1.0 if allume else _front, dt / 1.1)
	_force = move_toward(_force, float(allume), dt / 0.9)
	if _force <= 0.0:
		_front = 0.0
		_fond.stop()
	_applique()

func _applique() -> void:
	var f := smoothstep(0.0, 1.0, _force) * (0.94 + 0.06 * sin(_t * 2.3))
	_vol.visible = _force > 0.0
	_mat_r.set_shader_parameter("force", f)
	_mat_r.set_shader_parameter("front", _front)
	_lueur.emission_energy_multiplier = 1.5 * f
	_fond.volume_db = linear_to_db(maxf(f, 0.001)) - 4.0
	for i in _lampes.size():      # bleue, avec un reflet de la couleur qui passe
		var l := _lampes[i]
		var u := fposmod(_t * 0.22 + i * 1.7, TEINTES.size())
		var c := (TEINTES[int(u)] as Color).lerp(TEINTES[(int(u) + 1) % TEINTES.size()], smoothstep(0.2, 0.8, fposmod(u, 1.0)))
		l.light_color = Color("4a97ff").lerp(c, 0.25)
		l.light_energy = 3.2 * f * smoothstep(0.0, 0.25, _front - (1.0 - l.position.y / ventre) + 0.25)
		l.visible = f > 0.0

func pret() -> bool: return allume and _front >= 1.0      # la lumière touche le sol

func sol() -> Vector3: return global_position + Vector3.UP * 0.02

# place du passager : u = 0 au sol, 1 dans la coque ; il flotte un peu
func porte(u: float, t: float) -> Vector3:
	var libre := smoothstep(0.0, 0.12, u)
	return sol() + Vector3(sin(t * 1.3) * 0.12 * libre, loge * u + sin(t * 2.1) * 0.07 * libre * (1.0 - u), cos(t * 1.1) * 0.10 * libre)

func dedans(p: Vector3) -> bool:
	var d := p - global_position
	return d.y > -0.5 and d.y < 3.0 and Vector2(d.x, d.z).length() < PRISE

# chasseur : la coque est mince, le robot fond dans la lumière en arrivant au ventre (taille voulue, 1 = entier)
func fond(y: float, taille: float) -> float: return clampf((ventre - 0.25 - y) / taille, 0.02, 1.0)

static func du_chasseur(vol_y: float) -> Rayon:      # à accrocher au chasseur, qui vole à vol_y au-dessus du sol
	var r := Rayon.new()
	r.fin = 0.36
	r.ventre = vol_y - 1.0
	r.loge = r.ventre - 0.3
	r.position = Vector3(0, -vol_y, 0.4)
	return r
