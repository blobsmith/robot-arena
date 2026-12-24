class_name VolEnnemi
extends Vaisseau
# Chasseurs rouges. Ils se placent derrière nous, tirent en visant un peu devant, puis dégagent avant de revenir.
#   lame : rapide, passe et repasse · griffe : vire très court · delta : lent, solide, gros canons
# Ils évitent les rochers… pas toujours à temps : on peut les y attirer.

const TYPES := {
	"lame": {"n": "Lame", "vit": 142.0, "tour": 1.15, "pv": 60.0, "cd": 0.22, "salve": 7, "deg": 7.0, "loin": 750.0},
	"griffe": {"n": "Griffe", "vit": 124.0, "tour": 1.70, "pv": 84.0, "cd": 0.20, "salve": 6, "deg": 7.0, "loin": 600.0},
	"delta": {"n": "Delta", "vit": 104.0, "tour": 0.85, "pv": 156.0, "cd": 0.42, "salve": 5, "deg": 14.0, "loin": 850.0}}
const BALLE := 430.0
# selon la difficulté : ils zigzaguent plus ou moins, et restent plus ou moins longtemps devant nous après une passe
const ZIGZAG := [0.16, 0.30, 0.50]
const OFFERT := [5.5, 4.5, 3.0]        # secondes
const PRUDENT := [250.0, 200.0, 95.0]  # distance où ils cessent de foncer sur nous
const TAILLE := 1.35          # un peu agrandis : en combat on les voit surtout de loin

var def: Dictionary
var etat := "attaque"
var _t := 0.0
var _but := Vector3.ZERO
var _cd := 1.5
var _salve := 0
var _erreur := Vector3.ZERO
var _decal := Vector3.ZERO     # place visée devant le joueur
var sortie := 0.0             # secondes où il file tout droit : il sort du hangar du croiseur
var _phase := randf() * TAU
var _ecarte := Vector3.ZERO
var _pense := randf() * 0.1
var _panache: CPUParticles3D
var _son: AudioStreamPlayer3D

func _init(g: String) -> void:
	genre = g
	def = TYPES[g]
	nom = def.n
	coque = def.pv
	coque_max = def.pv
	cible_r = 8.5

func _ready() -> void:
	add_to_group("chasseurs")
	monter()
	modele.scale = Vector3.ONE * TAILLE
	for f in _flammes: f.add_child(_halo())
	vit = def.vit
	vel = avant() * vit
	_son = Sfx.attach("jet", self, 0.0, 34.0)
	_son.pitch_scale = 0.55
	_son.max_distance = 420.0

# lueur des réacteurs : de loin, un point rouge qui se voit devant les rochers
static var _hm: StandardMaterial3D
static func _halo() -> MeshInstance3D:
	if _hm == null:
		_hm = Fx._pmat(true)
		_hm.vertex_color_use_as_albedo = false
		_hm.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		_hm.albedo_color = Color(2.6, 0.32, 0.10, 0.85)
	var mi := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2.ONE * 4.6
	mi.mesh = q
	mi.material_override = _hm
	mi.position.y = -0.8
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi

func _physics_process(dt: float) -> void:
	if not vivant: return
	if sortie > 0.0:
		sortie -= dt
		gaz = 1.5
		vit = lerpf(vit, def.vit, dt * 2.0)
		vel = avant() * vit * (0.35 + 0.65 * smoothstep(1.7, 0.6, sortie))
		global_position += vel * dt
		return
	var j := vol.joueur
	_t -= dt
	_cd -= dt
	var vers := j.global_position - global_position
	var d := vers.length()
	# ---- que faire ?
	match etat:
		"attaque":
			if d < (Settings.diff(PRUDENT) if j.avant().dot(-vers) < 0.0 else 95.0) or not j.vivant or _t < -14.0: _degage(j)
		"degage":
			_but = j.global_position + j.global_basis * _decal      # il file devant nous : c est le moment de le prendre en chasse
			if _t <= 0.0:
				etat = "attaque"
				_t = 0.0
	var futur := j.global_position      # où viser : le tir part avec une partie de notre vitesse
	for i in 2: futur = j.global_position + (j.vel - vel * 0.6) * minf(global_position.distance_to(futur) / BALLE, 2.0)
	var veut := (futur if etat == "attaque" else _but) - global_position
	# poursuivi de près : il zigzague
	var suivi := j.vivant and d < 650.0 and j.avant().angle_to(-vers) < 0.22
	_phase += dt * (2.6 if suivi else 0.7)
	veut = veut.normalized() + (global_basis.x * sin(_phase) + global_basis.y * cos(_phase * 0.8)) * (Settings.diff(ZIGZAG) if suivi and etat != "attaque" else (0.20 if etat == "attaque" and d > 320.0 else 0.05))
	# ---- rochers et copains
	_pense -= dt
	if _pense <= 0.0:
		_pense = 0.08
		_ecarte = _evite()
	veut += _ecarte
	_tourne(veut.normalized(), dt)
	var loin := d > 1100.0
	var devant := etat == "degage" and j.vivant and d < 700.0 and j.avant().angle_to(-vers) < 0.6 and avant().dot(j.avant()) > 0.3
	vit = lerpf(vit, minf(def.vit, maxf(j.vit * (0.88 if d > 260.0 else 1.05), 75.0)) if devant else def.vit * (1.45 if loin else (clampf(j.vit / float(def.vit), 0.55, 1.0) if etat == "attaque" and d < 330.0 else 1.0)), 1.0 - exp(-dt * 1.4))
	gaz = lerpf(gaz, 1.3 if loin or etat == "degage" else 0.75, 1.0 - exp(-dt * 3.0))
	vel = vel.lerp(avant() * vit, 1.0 - exp(-dt * 2.6))
	var fort := _avance(dt)
	if vol.croiseur and fort == 0.0: fort = vol.croiseur.heurte(self) * 3.0
	if fort > 30.0:
		blesse(9999.0, null)
		return
	# ---- tir : par salves, et pas tous en même temps
	var angle := avant().angle_to(futur - global_position)
	if etat == "attaque" and j.vivant and angle < 0.16 and d < float(def.loin) and _cd <= 0.0 and vol.peut_tirer(self):
		if _salve <= 0:
			_salve = def.salve
			var e := 0.022 * Settings.diff(Settings.BOT_ERR)
			_erreur = Vector3(randfn(0, e), randfn(0, e), randfn(0, e))
		_salve -= 1
		_cd = def.cd if _salve > 0 else randf_range(1.3, 2.4) * Settings.diff(Settings.BOT_REACT)
		var dir := (futur - global_position).normalized() + _erreur + Vector3(randfn(0, 0.006), randfn(0, 0.006), randfn(0, 0.006))
		tire(global_position + dir.normalized() * maxf(d, 60.0), BALLE, float(def.deg) * Settings.diff(Settings.DMG_TAKEN), 1.3 if genre == "delta" else 0.85)
		Sfx.at("canon_rouge", global_position, 4.0 if genre == "delta" else 1.0, 0.75 if genre == "delta" else 1.0, 45.0)

# le croiseur est perdu : il file droit devant, on ne le compte plus
func fuit() -> void:
	vol.ennemis.erase(self)
	vivant = false
	_son.stop()
	var tw := create_tween().set_parallel()
	tw.tween_property(self, "global_position", global_position + (avant() + Vector3.UP * 0.3) * 1900.0, 6.0).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_property(self, "scale", Vector3.ONE * 0.01, 0.6).set_delay(5.4)
	tw.chain().tween_callback(queue_free)

func _degage(j: Vaisseau) -> void:
	etat = "degage"
	_salve = 0
	_t = Settings.diff(OFFERT) * randf_range(0.8, 1.25)
	_decal = Vector3(randf_range(-150, 150), randf_range(-60, 90), randf_range(-650, -430))
	_but = j.global_position + j.global_basis * _decal

func _evite() -> Vector3:
	var o := Vector3.ZERO
	var f := vel.normalized()
	var L := vit * 2.3
	var vus := PackedInt32Array()
	for q: float in [0.2, 0.55, 1.0]:
		for i in vol.champ.autour(global_position + f * L * q, 45.0):
			if not vus.has(i): vus.append(i)
	for i in vus:
		var w := vol.champ.pos[i] - global_position
		var s := clampf(w.dot(f), 0.0, L)
		var ec := f * s - w                          # du rocher vers notre trajectoire
		var marge := vol.champ.ray[i] * 0.95 + 16.0
		var k := 1.0 - ec.length() / marge
		if k <= 0.0: continue
		var cote := ec.normalized() if ec.length() > 2.0 else global_basis.y
		o += cote * (0.6 + k) * 2.6 * (1.0 - 0.6 * s / L)
	for e in vol.ennemis:
		if e == self or not e.vivant: continue
		var w := global_position - e.global_position
		if w.length() < 45.0: o += w.normalized() * 0.7
	if vol.croiseur: o += vol.croiseur.ecarte(global_position, f, L)
	# le bord du champ
	var c := global_position - Vol.MILIEU
	if c.length() > Vol.LIMITE * 0.92: o -= c.normalized() * 2.0
	return o

func _tourne(dir: Vector3, dt: float) -> void:
	var f := avant()
	var ang := f.angle_to(dir)
	if ang < 0.0005: return
	var ax := f.cross(dir)
	ax = ax.normalized() if ax.length() > 0.001 else global_basis.y
	var lim: float = def.tour * (1.25 if _ecarte.length() > 0.8 else 1.0)
	var vr := ax * minf(ang * 2.6, lim)
	tour = tour.lerp(vr, 1.0 - exp(-dt * 4.5))
	var w := tour.length()
	var b := global_basis
	if w > 0.001: b = Basis(tour / w, w * dt) * b
	# il se couche dans le virage
	var haut := (Vector3.UP * 0.45 + tour.cross(-b.z) * -1.6).normalized()
	var nf := -b.z
	var droite := nf.cross(haut)
	if droite.length() > 0.05:
		var a := b.x.signed_angle_to(droite.normalized(), nf)
		b = Basis(nf, a * minf(dt * 3.0, 1.0)) * b
	global_basis = b.orthonormalized()

func _process(dt: float) -> void:
	if vivant: _apparence(dt, 0.0)

func blesse(deg: float, par: Vaisseau) -> void:
	super(deg, par)
	if not vivant: return
	if coque < coque_max * 0.5 and _panache == null:      # il fume
		_panache = Fx.smoke_puffs(2.4, 26, 1.3)
		_panache.gravity = Vector3.ZERO
		_panache.color_ramp = Fx._ramp([Color(1.0, 0.45, 0.12, 0.8), Color(0.16, 0.14, 0.13, 0.6), Color(0.2, 0.19, 0.18, 0.0)])
		_panache.position = Vector3(0.8, 0.4, 4.5)
		_panache.emitting = true
		add_child(_panache)
	if etat == "attaque" and randf() < 0.18: _degage(vol.joueur)
