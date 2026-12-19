class_name LaunchSmoke
extends MultiMeshInstance3D
# Nuage du décollage : les réacteurs soufflent sur la dalle, la fumée file au ras du sol puis gonfle et monte ;
# ensuite une colonne reste derrière la navette, bleue et brûlante près des tuyères, blanche plus bas.
# Simulé ici (et non en particules) pour trier les bouffées de l arrière vers l avant et garder un volume net.

const MAXI := [340, 560, 1000]       # selon les graphismes
const GROS := [1.45, 1.18, 1.0]     # moins de bouffées, mais plus grosses

var sol := 0.0                      # hauteur de la dalle
var foyer := Vector3.ZERO
var lueur := 0.0
var _p: Array[PackedFloat32Array] = []      # x y z vx vy vz taille0 taille1 âge durée graine chaleur
var _n := 0
var _mat: ShaderMaterial

func _ready() -> void:
	_n = MAXI[Settings.quality]
	var q := QuadMesh.new()
	q.size = Vector2(2, 2)
	_mat = ShaderMaterial.new()
	_mat.shader = load("res://shaders/launch_smoke.gdshader")
	BuildingSkin._make_noise()
	_mat.set_shader_parameter("bruit", BuildingSkin._noise)
	if not Mars.lune():
		_mat.set_shader_parameter("clair", Color("f0dccb"))
		_mat.set_shader_parameter("sombre", Color("8a5f48"))
	_mat.render_priority = 1
	q.material = _mat
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_colors = true
	multimesh.use_custom_data = true
	multimesh.mesh = q
	multimesh.instance_count = _n
	multimesh.visible_instance_count = 0
	custom_aabb = AABB(Vector3(-600, -100, -600), Vector3(1200, 1500, 1200))
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func sun(dir: Vector3) -> void:
	_mat.set_shader_parameter("soleil", dir)

func puff(p: Vector3, v: Vector3, s0: float, s1: float, life: float, heat := 0.0, part := 1.0) -> void:
	if _p.size() >= _n * part: return
	var g: float = GROS[Settings.quality]
	_p.append(PackedFloat32Array([p.x, p.y, p.z, v.x, v.y, v.z, s0 * g, s1 * g, 0.0, life, randf(), heat]))

# au pied de la navette. canal = 1 : la fosse rejette tout sur les deux côtés (et un peu derrière), on voit les réacteurs ;
# canal = 0 : la fumée revient de partout, quand la navette est déjà haute
func ground(c: Vector3, canal: float) -> void:
	var cote := -1.0 if randf() < 0.5 else 1.0
	var a := randfn(0.0, lerpf(1.1, 0.26, canal))
	var d := Vector3(cos(a) * cote, 0, sin(a) - 0.22 * canal).normalized()
	var sp := randf_range(20.0, 95.0) * lerpf(0.6, 1.0, canal)
	var depart := lerpf(8.0, 23.0, canal) * randf_range(0.85, 1.25)
	puff(c + d * depart + Vector3(0, randf_range(1.0, 5.0), 0), d * sp + Vector3(0, randf_range(4.0, 24.0), 0),
		randf_range(4.0, 7.0), randf_range(22.0, 38.0), randf_range(13.0, 18.0), 0.6, 0.48)

# souffle bleu et bref qui jaillit de la grille
func blast(c: Vector3) -> void:
	var cote := -1.0 if randf() < 0.5 else 1.0
	var d := Vector3(cote, randf_range(0.05, 0.3), randf_range(-0.45, 0.3))
	puff(c + Vector3(cote * randf_range(6.0, 13.0), 1.0, randf_range(-5.0, 5.0)), d * randf_range(35.0, 60.0), randf_range(1.6, 2.6), randf_range(6.0, 10.0), randf_range(0.35, 0.7), 1.3, 0.6)

func _size(e: PackedFloat32Array) -> float:
	return e[6] + (e[7] - e[6]) * (1.0 - exp(-e[8] * 0.55))

func step(dt: float, cam: Camera3D, axe: Vector3) -> void:
	var frein := exp(-dt * 0.62)
	var i := 0
	while i < _p.size():
		var e := _p[i]
		e[8] += dt
		if e[8] >= e[9]:
			_p[i] = _p[-1]
			_p.pop_back()
			continue
		e[3] *= frein
		e[5] *= frein
		e[4] = e[4] * exp(-dt * 0.45) + dt * 3.4 * (1.0 - e[8] / e[9])              # chaud : il monte
		var tb := e[10] * 40.0 + e[8] * 0.7
		e[0] += (e[3] + sin(tb) * 1.6) * dt
		e[1] += e[4] * dt
		e[2] += (e[5] + cos(tb * 1.3) * 1.6) * dt
		e[1] = maxf(e[1], sol + _size(e) * 0.22)
		_p[i] = e
		i += 1
	var cp := cam.global_position
	var cd := -cam.global_basis.z
	var ordre: Array[Vector2] = []
	for j in _p.size(): ordre.append(Vector2(-(Vector3(_p[j][0], _p[j][1], _p[j][2]) - cp).dot(cd), j))
	ordre.sort()
	multimesh.visible_instance_count = ordre.size()
	for j in ordre.size():
		var e := _p[int(ordre[j].y)]
		var pos := Vector3(e[0], e[1], e[2])
		multimesh.set_instance_transform(j, Transform3D(Basis.from_scale(Vector3.ONE * _size(e)), pos))
		var o := (pos - Vector3(axe.x, minf(pos.y - 4.0, sol + 12.0), axe.z)).normalized() * 0.5 + Vector3(0.5, 0.5, 0.5)
		multimesh.set_instance_color(j, Color(o.x, o.y, o.z))
		var op := minf(1.0, e[8] * (6.0 if e[9] < 1.0 else 1.8)) * (1.0 - smoothstep(0.6, 1.0, e[8] / e[9]))
		multimesh.set_instance_custom_data(j, Color(op, e[10], e[11] * exp(-e[8] * 1.5), e[10] * 6.28 + e[8] * (e[10] - 0.5) * 0.25))
	_mat.set_shader_parameter("foyer", foyer)
	_mat.set_shader_parameter("lueur", lueur)
