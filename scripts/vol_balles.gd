class_name VolBalles
extends MultiMeshInstance3D
# Tirs du combat spatial : de vrais projectiles qui prennent du temps à arriver, donc on peut les esquiver.

const MAX := 260
const VIE := 2.6
var vol: Vol
var _l: Array = []            # [position, vitesse, âge, dégâts, tireur, couleur]

func _ready() -> void:
	var m := CapsuleMesh.new()
	m.radius = 0.16
	m.height = 9.0
	m.radial_segments = 8
	m.rings = 2
	var mt := StandardMaterial3D.new()
	mt.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mt.vertex_color_use_as_albedo = true
	mt.disable_fog = true
	m.material = mt
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_colors = true
	multimesh.mesh = m
	multimesh.instance_count = MAX
	multimesh.visible_instance_count = 0
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	custom_aabb = AABB(Vector3.ONE * -20000, Vector3.ONE * 40000)

func ajoute(p: Vector3, v: Vector3, deg: float, qui: Vaisseau) -> void:
	if _l.size() >= MAX: _l.pop_front()
	_l.append([p, v, 0.0, deg, qui, Color(5.0, 3.0, 1.2) if qui.genre == "nous" else Color(6.0, 0.55, 0.2)])

func vide() -> void: _l.clear()

func _physics_process(dt: float) -> void:
	for i in range(_l.size() - 1, -1, -1):
		var b: Array = _l[i]
		b[2] += dt
		var a: Vector3 = b[0]
		var z: Vector3 = a + b[1] * dt
		b[0] = z
		if b[2] > VIE or _heurte(b, a, z): _l.remove_at(i)

func _heurte(b: Array, a: Vector3, z: Vector3) -> bool:
	var ami: bool = is_instance_valid(b[4]) and b[4] is VolJoueur
	for v: Vaisseau in (vol.ennemis if ami else [vol.joueur]):
		if not v.vivant: continue
		var p := Geometry3D.get_closest_point_to_segment(v.global_position, a, z)
		if p.distance_to(v.global_position) > v.cible_r: continue
		if v is VolJoueur and (v as VolJoueur).vrille > 0.0:      # la vrille dévie les tirs
			b[1] = (b[1] as Vector3).bounce((p - v.global_position).normalized())
			b[2] = VIE - 0.4
			Fx.impact(p, (p - v.global_position).normalized(), true, 2.0)
			return false
		Fx.impact(p, -(b[1] as Vector3).normalized(), true, 3.0)
		v.blesse(b[3], b[4] if is_instance_valid(b[4]) else null)
		if ami: vol.a_touche(v, b[3])
		return true
	for q: Vector3 in [(a + z) / 2.0, z]:
		var i := vol.champ.touche(q, 0.3)
		if i < 0: continue
		var cam := get_viewport().get_camera_3d()
		if cam and cam.global_position.distance_to(q) < 900.0: Fx.impact(q, vol.champ.normale(i, q), false, 4.0)
		if vol.champ.blesse(i, b[3]) and ami: vol.rocher_detruit()
		return true
	return false

func _process(_dt: float) -> void:
	multimesh.visible_instance_count = _l.size()
	var cam := get_viewport().get_camera_3d()
	for i in _l.size():
		var d: Vector3 = (_l[i][1] as Vector3).normalized()
		var x := d.cross(Vector3.UP if absf(d.y) < 0.95 else Vector3.RIGHT).normalized()
		var g := maxf(1.0, cam.global_position.distance_to(_l[i][0]) / 170.0) if cam else 1.0      # de loin, le trait garde quelques pixels
		multimesh.set_instance_transform(i, Transform3D(Basis(x * g, d, x.cross(d) * g), _l[i][0]))
		multimesh.set_instance_color(i, _l[i][5])
