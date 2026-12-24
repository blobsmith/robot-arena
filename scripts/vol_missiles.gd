class_name VolMissiles
extends Node3D
# Missiles à tête chercheuse du joueur. Chacun se laisse tomber sous l aile, allume son moteur, puis tourne vers sa cible.
# Il explose sur elle, sur un rocher (on peut donc le gâcher), ou au bout de VIE secondes. La traînée est un ruban de fumée.

const VIE := 6.0
const VITE := 430.0
const TOURNE := 2.7            # rad/s
const DEGATS := 62.0
const SOUFFLE := 15.0          # il explose dès qu il passe à cette distance de sa cible
const TRAINE := 1.5            # secondes de fumée
var vol: Vol
var _l: Array[Dictionary] = []
var _fumee: ShaderMaterial
static var _forme: ArrayMesh

func _ready() -> void:
	BuildingSkin._make_noise()
	_fumee = ShaderMaterial.new()
	_fumee.shader = load("res://shaders/trainee.gdshader")
	_fumee.set_shader_parameter("bruit", BuildingSkin._noise)
	_modele()

static func _modele() -> ArrayMesh:      # corps fuselé et quatre ailettes, 3,4 m
	if _forme: return _forme
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var pr := [[-1.7, 0.0], [-1.55, 0.09], [-1.2, 0.17], [-0.8, 0.20], [1.35, 0.20], [1.5, 0.16], [1.6, 0.17], [1.7, 0.13]]
	for i in pr.size() - 1:
		for k in 16:
			var q: Array[Vector3] = []
			for c: Array in [[i, k], [i + 1, k], [i + 1, k + 1], [i, k + 1]]:
				var a: float = c[1] * TAU / 16.0
				q.append(Vector3(cos(a) * pr[c[0]][1], sin(a) * pr[c[0]][1], pr[c[0]][0]))
			for t: int in [0, 1, 2, 0, 2, 3]: st.add_vertex(q[t])
	for k in 4:
		var d := Vector3.RIGHT.rotated(Vector3.BACK, k * PI / 2 + PI / 4)
		var e := d.cross(Vector3.BACK) * 0.025
		var b: Array[Vector3] = [d * 0.17 + Vector3(0, 0, 0.75), d * 0.62 + Vector3(0, 0, 1.35), d * 0.62 + Vector3(0, 0, 1.62), d * 0.17 + Vector3(0, 0, 1.55)]
		for s: float in [1.0, -1.0]:
			for t: int in ([0, 1, 2, 0, 2, 3] if s > 0 else [0, 2, 1, 0, 3, 2]): st.add_vertex(b[t] + e * s)
	st.generate_normals()
	_forme = st.commit()
	return _forme

func lance(depuis: Vaisseau, cible: Vaisseau, cote: float) -> void:
	var n := MeshInstance3D.new()
	n.mesh = _modele()
	n.material_override = ChasseurModele.mat("coque", true)
	add_child(n)
	n.global_transform = Transform3D(depuis.global_basis, depuis.global_transform * Vector3(cote * 2.9, -1.5, -0.5))
	var o := OmniLight3D.new()
	o.light_color = Color(1.0, 0.62, 0.30)
	o.light_energy = 0.0
	o.omni_range = 55.0
	o.position.z = 2.4
	n.add_child(o)
	var r := MeshInstance3D.new()
	r.mesh = ImmediateMesh.new()
	r.material_override = _fumee
	r.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	r.custom_aabb = AABB(Vector3.ONE * -20000, Vector3.ONE * 40000)
	add_child(r)
	var moteur := Sfx.attach("rocket", n, -2.0, 24.0)
	moteur.pitch_scale = 0.8
	moteur.max_distance = 500.0
	_l.append({"n": n, "lum": o, "ruban": r, "pts": [], "cible": cible, "t": 0.0, "fin": -1.0, "de": depuis, "vit": depuis.vel.length(),
		"vel": depuis.vel + depuis.global_basis * Vector3(cote * 9.0, -13.0, 0)})
	Sfx.at("missile", depuis.global_position, 3.0, 1.0, 40.0)

func en_vol() -> int: return _l.filter(func(m: Dictionary) -> bool: return m.fin < 0.0).size()

func vide() -> void:
	for m in _l: _fini(m)

func _fini(m: Dictionary) -> void:
	if m.fin >= 0.0: return
	m.fin = 0.0
	m.n.queue_free()

func _physics_process(dt: float) -> void:
	for i in range(_l.size() - 1, -1, -1):
		var m := _l[i]
		m.t += dt
		if m.fin >= 0.0:
			m.fin += dt
			if m.fin > TRAINE:
				m.ruban.queue_free()
				_l.remove_at(i)
			continue
		var n: MeshInstance3D = m.n
		var p := n.global_position
		var allume: bool = m.t > 0.28
		var c: Vaisseau = m.cible if is_instance_valid(m.cible) and (m.cible as Vaisseau).vivant else null
		if allume:
			m.vit = lerpf(m.vit, VITE, 1.0 - exp(-dt * 2.6))
			var d := -n.global_basis.z
			if c:
				var veut := c.global_position + c.vel * minf(p.distance_to(c.global_position) / VITE, 1.5) - p
				var a := d.angle_to(veut)
				var ax := d.cross(veut)
				if a > 0.001 and ax.length() > 0.001: d = d.rotated(ax.normalized(), minf(a, TOURNE * dt))
			n.global_basis = Basis.looking_at(d, Vector3.UP if absf(d.y) < 0.95 else Vector3.RIGHT)
			m.vel = (m.vel as Vector3).lerp(d * m.vit, 1.0 - exp(-dt * 9.0))
		m.lum.light_energy = 14.0 * randf_range(0.8, 1.1) if allume else 0.0
		var z: Vector3 = p + m.vel * dt
		n.global_position = z
		if allume: m.pts.append([z + n.global_basis.z * 1.9, m.t])
		# ---- touche-t-il quelque chose ?
		if c:
			var pr := Geometry3D.get_closest_point_to_segment(c.global_position, p, z)
			if pr.distance_to(c.global_position) < SOUFFLE:
				_boum(c.global_position + (pr - c.global_position) * 0.4)
				c.blesse(DEGATS, m.de)
				vol.a_touche(c, DEGATS)
				_fini(m)
				continue
		if vol.croiseur:
			var rc := vol.croiseur.arrete(p, z)
			if rc.size():
				_boum(rc.position + rc.normal * 2.0)
				_fini(m)
				continue
		var r := vol.champ.touche(z, 0.8)
		if r >= 0:
			_boum(z)
			if vol.champ.blesse(r, DEGATS): vol.rocher_detruit()
			_fini(m)
		elif m.t > VIE:
			_boum(z)
			_fini(m)

func _boum(p: Vector3) -> void:
	Fx.explosion(p, 3.2)
	vol.balles.eclat(1, p, 22.0, 40.0, 0.26, 1.7, Color(1.0, 0.60, 0.25))
	vol.balles.eclat(0, p, 42.0, 18.0, 0.7, 0.8, Color(1.0, 0.42, 0.12))
	vol.balles.eclat(2, p, 4.0, 55.0, 0.7, 0.9, Color(1.0, 0.62, 0.35))
	Sfx.at("coup_vol", p, 6.0, 0.7, 110.0)

# le ruban : large et transparent au bout, il fait toujours face à la caméra
func _process(_dt: float) -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null: return
	var oeil := cam.global_position
	for m in _l:
		var im: ImmediateMesh = m.ruban.mesh
		im.clear_surfaces()
		var pts: Array = m.pts
		while pts.size() and m.t - pts[0][1] > TRAINE: pts.pop_front()
		if m.fin < 0.0 and m.t > 0.28: vol.balles.lueur(m.n.global_position + m.n.global_basis.z * 2.2, 5.5, Color(1.0, 0.55, 0.22))
		if pts.size() < 3: continue
		im.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
		for i in pts.size():
			var p: Vector3 = pts[i][0]
			var d: Vector3 = (pts[mini(i + 1, pts.size() - 1)][0] - pts[maxi(i - 1, 0)][0]).normalized()
			var x := d.cross(oeil - p).normalized()
			var u: float = (m.t - pts[i][1]) / TRAINE
			var w := 0.45 + 2.3 * sqrt(u)
			for s: float in [-1.0, 1.0]:
				im.surface_set_color(Color(1, 1, 1, u))
				im.surface_set_uv(Vector2(s, pts[i][1] * 5.0))
				im.surface_add_vertex(p + x * w * s)
		im.surface_end()
