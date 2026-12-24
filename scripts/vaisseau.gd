class_name Vaisseau
extends Node3D
# Ce que tous les chasseurs ont en commun : modèle, réacteurs, vie, bouclier, tirs, chocs contre les rochers.

signal detruit(v: Vaisseau, par: Vaisseau)

var genre := "nous"
var vol: Vol                       # la scène de vol
var nom := ""
var coque := 100.0
var coque_max := 100.0
var bouclier := 0.0
var bouclier_max := 0.0
var vit := 100.0                   # vitesse voulue (m/s)
var vel := Vector3.ZERO            # vitesse réelle : elle traîne un peu derrière le nez
var vivant := true
var rayon := 6.0                   # pour les chocs
var cible_r := 8.0                 # pour les tirs reçus
var tour := Vector3.ZERO           # rotation en cours (rad/s), dans le repère du chasseur
var modele: Node3D                 # se penche dans les virages
var gaz := 0.6
var _coque_mi: MeshInstance3D
var _flammes: Array[MeshInstance3D] = []
var _lueur: OmniLight3D
var _canon := 0
var _choc := 0.0
var _touche := 0.0
static var _fm := {}

func monter() -> void:
	modele = Node3D.new()
	add_child(modele)
	_coque_mi = MeshInstance3D.new()
	_coque_mi.mesh = ChasseurModele.maillage(genre)
	modele.add_child(_coque_mi)
	var nous := genre == "nous"
	var tu: Array = ChasseurModele.TUYERES[genre]
	if not _fm.has(nous):
		BuildingSkin._make_noise()
		var m := ShaderMaterial.new()
		m.shader = load("res://shaders/poussee.gdshader")
		m.set_shader_parameter("couleur", Color(0.26, 0.56, 1.0) if nous else Color(1.0, 0.10, 0.03))
		m.set_shader_parameter("bruit", BuildingSkin._noise)
		m.set_shader_parameter("r0", tu[1])
		_fm[nous] = m
	for s: float in [1.0, -1.0]:
		var f := MeshInstance3D.new()
		f.mesh = Endgame._jet_mesh()
		f.material_override = _fm[nous]
		f.position = (tu[0] as Vector3) * Vector3(s, 1, 1)
		f.rotation.x = -PI / 2      # vers l arrière
		f.custom_aabb = AABB(Vector3(-1.5, -11, -1.5), Vector3(3, 11.5, 3))
		f.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		modele.add_child(f)
		_flammes.append(f)
	_lueur = OmniLight3D.new()
	_lueur.light_color = Color(0.35, 0.62, 1.0) if nous else Color(1.0, 0.16, 0.06)
	_lueur.omni_range = 13.0
	_lueur.position = Vector3(0, 0.8, 7.6)
	modele.add_child(_lueur)

func avant() -> Vector3: return -global_basis.z

# commun à chaque image : flammes, éclair des coups reçus
func _apparence(dt: float, penche: float) -> void:
	for f in _flammes: f.set_instance_shader_parameter("force", gaz * randf_range(0.94, 1.06))
	_lueur.light_energy = 1.0 + 3.5 * gaz
	modele.rotation.z = lerp_angle(modele.rotation.z, penche, 1.0 - exp(-dt * 5.0))
	_touche = maxf(_touche - dt * 5.0, 0.0)
	_coque_mi.set_instance_shader_parameter("touche", _touche)

# avance, puis rebondit sur ce qui est touché ; renvoie la force du choc
func _avance(dt: float) -> float:
	_choc = maxf(_choc - dt, 0.0)
	var p := global_position + vel * dt
	var fort := 0.0
	for pas in 2:
		var i := vol.champ.touche(p, rayon)
		if i < 0: break
		if vol.champ.fragile(i) and vel.length() > 60.0 and vol.champ.ray[i] < 9.0:      # un caillou : il éclate sur la coque
			vol.champ.eclate(i)
			fort = maxf(fort, 34.0)
			continue
		var n := vol.champ.normale(i, p)
		fort = maxf(fort, maxf(-vel.dot(n), 12.0))
		p += n * (rayon - vol.champ.distance(i, p) + 0.2)
		if vel.dot(n) < 0.0: vel -= n * vel.dot(n) * 1.55
	global_position = p
	return fort

func tire(d: Vector3, vitesse: float, deg: float) -> void:
	var c: Array = ChasseurModele.CANONS[genre]
	var p := modele.global_transform * (c[_canon % c.size()] as Vector3)
	_canon += 1
	vol.balles.ajoute(p, d * vitesse + vel * 0.6, deg, self)
	_eclair(p)

func _eclair(p: Vector3) -> void:
	var l := OmniLight3D.new()
	l.light_color = Color(1.0, 0.72, 0.40) if genre == "nous" else Color(1.0, 0.2, 0.08)
	l.light_energy = 7.0
	l.omni_range = 11.0
	add_child(l)
	l.global_position = p
	var tw := l.create_tween()
	tw.tween_property(l, "light_energy", 0.0, 0.07)
	tw.tween_callback(l.queue_free)

func blesse(deg: float, par: Vaisseau) -> void:
	if not vivant: return
	_touche = 1.0
	var b := minf(bouclier, deg)
	bouclier -= b
	coque -= deg - b
	if coque <= 0.0:
		coque = 0.0
		_explose(par)

func _explose(par: Vaisseau) -> void:
	vivant = false
	visible = false
	Fx.explosion(global_position, 6.0)
	vol.debris(global_position, vel, genre)
	detruit.emit(self, par)
