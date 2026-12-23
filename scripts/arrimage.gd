class_name Arrimage
extends Node3D
# Fin de la cinématique, dans l espace : la navette rejoint la station, se redresse, se place au-dessus du quai et s y pose.
# Le mouvement est écrit d avance ; les petits propulseurs se déduisent de lui : pour aller à gauche, le gaz sort à droite,
# et pour s arrêter il sort à gauche. Le reste du temps elle glisse, sans aucun jet.

const REVELE := 23.0        # premier plan sur la station
const DEVANT := 34.2        # à la verticale, devant le quai
const DESSUS := 45.2        # au-dessus du quai
const CONTACT := 55.0       # posée, les pinces se referment
const CENTRE := Vector3(0, 45, 0)      # centre de gravité de la navette
const COUPE := 21.6         # arrêt des réacteurs
const SOLEIL := Vector3(0.85, 0.30, 0.30)

var station: StationOrbitale
var navette: Node3D
var _fil: Thread
var _jets: Array[Dictionary] = []
var _son := 0.0
var _touche := false
var _souffle: AudioStreamPlayer3D      # le gaz qui sort, tant qu un jet est allumé
var _pinces := 1.0

func preparer() -> void:      # pendant le décollage, dans un fil à part
	station = StationOrbitale.new()
	_fil = Thread.new()
	_fil.start(station.batir)

# le fil a besoin de l affichage pour créer ses maillages : on le laisse avancer en attendant, sinon tout se fige
func _attendre() -> void:
	if _fil == null or not _fil.is_started(): return
	while _fil.is_alive():
		RenderingServer.force_sync()
		OS.delay_usec(300)
	_fil.wait_to_finish()

func _exit_tree() -> void:
	_attendre()
	if station and not station.is_inside_tree(): station.free()

func entrer(n: Node3D) -> void:
	navette = n
	_attendre()
	add_child(station)
	_souffle = AudioStreamPlayer3D.new()
	_souffle.stream = Sfx.lib["jet_gaz"][0]
	_souffle.bus = "Sons"
	_souffle.unit_size = 500.0      # entendu à travers la coque : la distance ne l étouffe pas
	_souffle.attenuation_filter_db = 0.0
	_souffle.volume_db = -80.0
	_souffle.autoplay = true
	navette.add_child(_souffle)
	# seize tuyères : quatre faces en haut, quatre en bas, plus celles qui poussent dans l axe
	for e: Array in [[78.0, 6.6, 6.0], [25.0, 19.5, 13.0]]:
		for s: float in [-1.0, 1.0]:
			_tuyere(Vector3(s * e[1], e[0], -3.0), Vector3(s, 0, 0))
			_tuyere(Vector3(s * 3.0, e[0], s * e[2]), Vector3(0, 0, s))
			_tuyere(Vector3(s * e[1] * 0.92, e[0] - 5.0, 0), Vector3(s * 0.25, -1, 0).normalized())
			_tuyere(Vector3(s * e[1] * 0.92, e[0] + 4.0, 0), Vector3(s * 0.25, 1, 0).normalized())

func _tuyere(p: Vector3, d: Vector3) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = Endgame._jet_mesh()
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/propulseur.gdshader")
	m.set_shader_parameter("bruit", BuildingSkin._noise)
	mi.material_override = m
	mi.custom_aabb = AABB(Vector3(-5, -16, -5), Vector3(10, 17, 10))
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var b := Basis(Quaternion(Vector3.DOWN, d))
	mi.transform = Transform3D(b, p)
	navette.add_child(mi)
	var c := Fx._emitter(Fx._pmat(true), 4.0, 30, 0.55)
	c.one_shot = false
	c.emitting = false
	c.local_coords = false
	c.explosiveness = 0.0
	c.direction = Vector3.DOWN
	c.spread = 13.0
	c.gravity = Vector3.ZERO
	c.initial_velocity_min = 22.0
	c.initial_velocity_max = 46.0
	c.damping_min = 14.0
	c.damping_max = 26.0
	c.scale_amount_min = 0.7
	c.scale_amount_max = 1.5
	c.scale_amount_curve = Fx._curve(0.3, 2.6)
	c.color_ramp = Fx._ramp([Color(0.75, 0.83, 1, 0.16), Color(0.7, 0.8, 1, 0.05), Color(0.6, 0.7, 1, 0.0)])
	c.transform = mi.transform
	navette.add_child(c)
	_jets.append({"p": p, "d": d, "m": m, "c": c, "f": 0.0, "mi": mi})

# ------------------------------------------------------------ trajectoire
# une masse énorme : la poussée s installe peu à peu, la navette file longtemps sur sa lancée, puis s arrête aussi doucement
static func _palier(a: float, b: float, t: float, k := 0.22) -> float:      # 0 -> 1
	var u := clampf((t - a) / (b - a), 0.0, 1.0)
	var v := 1.0 / (1.0 - k)
	if u < k: return v * k * _elan(u / k)
	if u > 1.0 - k: return 1.0 - v * k * _elan((1.0 - u) / k)
	return v * (u - k / 2.0)

static func _elan(s: float) -> float: return s * s * s - s * s * s * s / 2.0      # distance parcourue pendant la mise en vitesse

# chaque poussée fait pencher la coque, qui se balance lentement avant de se calmer : [instant, axe, angle]
const BALANCE := [[29.9, Vector3.BACK, 0.022], [33.6, Vector3.BACK, -0.026], [38.4, Vector3.BACK, 0.020], [37.0, Vector3.RIGHT, 0.020], [44.0, Vector3.RIGHT, -0.026], [CONTACT, Vector3.BACK, 0.007]]
static func _balance(t: float) -> Basis:
	var b := Basis.IDENTITY
	for e: Array in BALANCE:
		var s: float = t - e[0]
		if s <= 0.0 or s > 14.0: continue
		var a: float = e[2] * (1.0 - exp(-s * 1.4)) * exp(-s / 2.8) * sin(s * 1.15) * 1.6
		if e[0] < CONTACT: a *= 1.0 - smoothstep(CONTACT - 4.5, CONTACT - 1.0, t)      # bien droite pour se poser
		else: a *= 1.6
		b = Basis(e[1], a) * b
	return b

func pose(t: float) -> Transform3D:      # dans le repère de la station
	var q := StationOrbitale.QUAI
	if t < REVELE:      # encore loin, réacteurs allumés
		var u := t - Endgame.SPACE_AT
		var n := Vector3(0.90, 0.32, -0.20).normalized()
		var x := n.cross(Vector3.UP).normalized()
		return Transform3D(Basis(x, n, x.cross(n)) * Basis(Vector3.UP, 0.5 + u * 0.05), Vector3(-3250, -330, 420) + n * (u * 24.0 - u * u * 0.6))
	# un seul mouvement à la fois, chacun lancé par une poussée et arrêté par la poussée inverse ; entre les deux, elle glisse
	var haut := q + Vector3(0, 66, 0)
	var p := haut + Vector3(-34, 0, 92)
	const V := 30.0                               # elle arrive de la gauche, moteurs coupés
	const FREIN := 4.3
	if t < DEVANT: p.x -= V * maxf(DEVANT - FREIN - t, 0.0) + V * FREIN * _elan(minf((DEVANT - t) / FREIN, 1.0))      # freinage
	p.x += 34.0 * _palier(DEVANT - 0.4, DEVANT + 5.4, t, 0.22)         # vers la droite
	p.z -= 92.0 * _palier(DEVANT + 2.4, DESSUS + 0.2, t, 0.18)         # vers la tour
	p.y -= 66.0 * _palier(DESSUS, CONTACT, t, 0.22)                    # descente
	if t > CONTACT: p.y -= 0.55 * exp(-(t - CONTACT) * 1.7) * sin((t - CONTACT) * 4.0)      # les amortisseurs encaissent
	var couche := 1.0 - _palier(24.2, 30.0, t, 0.25)
	var bs := Basis(Vector3.UP.cross(Vector3.RIGHT), couche * 1.38)    # nez vers la station, puis vers le haut
	bs = _balance(t) * bs
	return Transform3D(bs, p + bs * -CENTRE + CENTRE)

func _rotation(a: Basis, b: Basis) -> Vector3:
	var q := (b * a.inverse()).get_rotation_quaternion()
	return q.get_axis() * wrapf(q.get_angle(), -PI, PI)

func image(t: float, dt: float) -> void:
	var o := pose(t)
	navette.global_transform = global_transform * o
	for l in station.suiveurs:      # les projecteurs du quai la gardent dans leur faisceau
		var d := o * CENTRE - l.position
		if d.length() > 1.0: l.basis = Basis.looking_at(d, Vector3.UP if absf(d.normalized().y) < 0.95 else Vector3.RIGHT)
	var h := 0.12
	var avant := pose(t - h)
	var apres := pose(t + h)
	var acc := (apres * CENTRE - 2.0 * (o * CENTRE) + avant * CENTRE) / (h * h)
	var rot := (_rotation(o.basis, apres.basis) - _rotation(avant.basis, o.basis)) / (h * h)
	var al := o.basis.inverse() * acc
	var rl := o.basis.inverse() * rot
	# la poussée du moment : dans l axe principal du mouvement, sinon la rotation (par le nez seulement)
	var sens := Vector3.ZERO
	if t > REVELE + 0.3 and t < CONTACT - 0.25 and acc.length() > 1.6:
		var k := al.abs().max_axis_index()
		sens[k] = signf(al[k])
	var pousse := clampf(sqrt(acc.length() / 9.0), 0.4, 1.0)      # petit filet de gaz au début et à la fin, plein jet au milieu
	var tourne := t > REVELE + 0.3 and sens == Vector3.ZERO and rot.length() > 0.12
	_son -= dt
	var fort := 0.0
	var lieu := Vector3.ZERO
	var poids := 0.0
	for i in _jets.size():
		var j := _jets[i]
		var f := -(j.d as Vector3)      # le gaz sort d un côté, la navette part de l autre
		var but := 0.0
		if sens != Vector3.ZERO: but = pousse if f.dot(sens) > 0.9 else 0.0
		elif tourne and j.p.y > 50.0 and absf(f.y) < 0.5: but = 1.0 if (j.p - CENTRE).cross(f).normalized().dot(rl.normalized()) > 0.8 else 0.0
		var v: float = move_toward(j.f, but * randf_range(0.85, 1.0), dt * (8.0 if but > j.f else 5.0))
		if but > 0.25 and j.f < 0.05 and _son <= 0.0:
			Sfx.at("jet_vanne", navette.to_global(j.p), -6.0, 0.85 if absf(sens.y) > 0.5 else 1.0, 500.0)      # la vanne s ouvre
			_son = 0.7
		j.f = v
		fort = maxf(fort, v)
		lieu += j.p * v
		poids += v
		(j.m as ShaderMaterial).set_shader_parameter("force", v)
		(j.mi as Node3D).visible = v > 0.01
		(j.c as CPUParticles3D).emitting = v > 0.2
	# le souffle vient du côté d où sort le gaz et dure exactement autant que lui ; plus sourd pour les gros jets de la descente
	_souffle.volume_db = linear_to_db(maxf(fort, 0.0001)) - 5.0
	if poids > 0.01: _souffle.position = lieu / poids
	_souffle.pitch_scale = (0.82 if absf(sens.y) > 0.5 else 1.0) * (0.86 + 0.14 * fort)
	if t >= CONTACT and not _touche:
		_touche = true
		Sfx.ui("amarrage", -9.0)
	_pinces = move_toward(_pinces, 0.0 if t > CONTACT + 0.35 else 1.0, dt / 2.0)
	station.ouvre(smoothstep(0.0, 1.0, _pinces))
	var pris := _touche and _pinces <= 0.02
	for i in station.feux_quai.size():
		var m := station.feux_quai[i]
		m.emission = Color("fff0d8") if pris else Color("ffa030")
		m.emission_energy_multiplier = 7.0 if pris else (14.0 if fmod(t * 1.2 - i / 16.0 * 2.0, 1.0) < 0.3 and t > REVELE else 0.8)

func camera(c: Camera3D, t: float) -> void:
	var q := StationOrbitale.QUAI
	var o := pose(t)
	var m := o * Vector3(0, 48, 0)
	var ph := Vector3(SOLEIL.x, 0, SOLEIL.z).normalized()
	var p: Vector3
	var v: Vector3
	if t < REVELE:      # la navette au premier plan, le Soleil derrière
		var u := t - Endgame.SPACE_AT
		var d := ph.rotated(Vector3.UP, 0.30)
		c.fov = 58.0
		p = m - d * (178.0 + u * 5.0) + Vector3.DOWN * (6.0 - u * 2.0) + ph.cross(Vector3.UP) * (u * 5.0)
		v = m + d * 100.0 + Vector3.UP * 34.0 + Vector3.UP.cross(d) * -40.0
	elif t < DEVANT:      # la station entière ; la navette arrive par la gauche
		var u := smoothstep(0.0, 1.0, (t - REVELE) / (DEVANT - REVELE))
		c.fov = lerpf(54.0, 46.0, u)
		p = Vector3(-150, 232, 640).lerp(Vector3(-190, 150, 520), u)
		v = Vector3(-10, -16, 40).lerp(Vector3(-60, 20, 140), u)
	elif t < DESSUS + 1.6:      # de près : elle se présente au-dessus du quai à petits coups de gaz
		var u := (t - DEVANT) / (DESSUS + 1.6 - DEVANT)
		c.fov = 52.0
		p = Vector3(-250, 64, 366).lerp(Vector3(-206, 40, 306), u)
		v = m.lerp(q + Vector3(6, 72, 0), 0.35)
	elif t < CONTACT + 2.6:      # au ras du quai : descente, contact, pinces
		var u := (t - DESSUS - 1.6) / (CONTACT + 1.0 - DESSUS)
		c.fov = 64.0
		p = q + Vector3(-62, 9, 74).lerp(Vector3(-50, 13, 76), u)
		v = m.lerp(q + Vector3(0, 42, -8), 0.45)
		if _touche: p += Vector3(randf_range(-1, 1), randf_range(-1, 1), 0) * 0.35 * maxf(0.0, 1.0 - (t - CONTACT) * 1.6)
	else:      # on s éloigne : la station à contre-jour, le Soleil au bord
		var u := (t - CONTACT - 2.6) / 6.0
		c.fov = 60.0
		p = Vector3(-330, 84, 372).lerp(Vector3(-540, 112, 452), u)
		v = Vector3(30, 130, 268)
	c.global_position = to_global(p)
	c.look_at(to_global(v), Vector3.UP)
