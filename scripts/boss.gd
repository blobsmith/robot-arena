class_name Boss
extends Node3D
# Le boss de la base ennemie : 9 m, dessiné d après la planche « 9M END-LEVEL BOSS ». Corps en pièces rigides (BossPiece), jambes calculées.
# Points faibles : les deux refroidisseurs sur ses épaules, puis son cœur ; ailleurs le blindage arrête les trois quarts des tirs.
# Un refroidisseur détruit : il surchauffe quelques secondes, à genoux, le cœur grand ouvert (dégâts doublés).
# Attaques, toutes annoncées : canon rotatif, obus qui tombent sur des ronds rouges, coup de pied dont l onde se saute,
# rayon qui balaie la salle (les piliers en protègent). Il s énerve à 66 % et à 33 % : il appelle des robots et va plus vite.

signal vaincu
signal phase_change(n: int)

enum {REPOS, MARCHE, CANON, OBUS, PIED, RAYON, SURCHAUFFE, CRI, MORT}
const L1 := 1.95                    # cuisse
const L2 := 2.10                    # tibia
const CHEV := 0.75                  # cheville au-dessus de la semelle
const HANCHE := 4.72                # hauteur du bassin
const ECART := 1.62                 # pied : distance à l axe du corps
const AINE := Vector3(0.98, -0.10, -0.20)      # articulation de la hanche : plus près de l axe que le pied, les jambes sont en V à l envers
const OUVRE := 0.12                 # pieds et genoux un peu tournés vers dehors
const EPAULE := Vector3(2.22, 2.15, 0.0)
const TETE := Vector3(0, 2.05, 1.0)
const CHEMINEE := Vector3(1.0, 2.47, -0.80)
const COEUR := Vector3(0, 0.87, 1.21)
const RAYON_MAX := 17.0             # il reste entre les piliers

var fname := "Boss"
var hp_max := 6400.0
var hp := 6400.0
var alive := true
var actif := false                  # il se bat (sinon : cinématique d entrée)
var phase := 1
var centre := Vector3.ZERO
var cible: Fighter
var cd_refroid := [850.0, 850.0]    # vie de chaque refroidisseur
var etat := REPOS
var t := 0.0
var et := 0.0                       # temps dans l état
var v := Vector3.ZERO               # vitesse
var but := Vector3.INF
var cap := 0.0                      # direction des hanches
var cap_h := 0.0                    # direction du torse
var penche := 0.0                   # torse vers l avant
var bas := 0.0                      # descente du bassin
var secousse := 0.0                 # tremblement de la caméra
var dernier := -1
var flash_t := {}
var pieces: Array[BossPiece] = []
var bassin: BossPiece
var torse: BossPiece
var tete: BossPiece
var coeur: BossPiece
var bras: Array[BossPiece] = []     # gauche, droit
var avant: BossPiece
var canon: BossPiece
var rotor: BossPiece
var paume: BossPiece
var doigts: Array[BossPiece] = []     # quatre doigts et le pouce
var griffes: Array[BossPiece] = []    # leurs bouts
var chem: Array[BossPiece] = []
var jambes: Array[Dictionary] = []
var fumees: Array[CPUParticles3D] = []
var l_coeur: OmniLight3D
var l_oeil: SpotLight3D
var l_tir: OmniLight3D
var vit_rotor := 0.0
var tir_t := 0.0
var coup := 0                       # tirs, obus ou pas déjà faits dans l attaque
var visee := Vector3.ZERO           # point suivi par le canon
var ronds: Array[Dictionary] = []   # obus en route
var ondes: Array[Dictionary] = []
var rayon: MeshInstance3D
var rayon_gros: MeshInstance3D
var rayon_a := 0.0
var rayon_sens := 1.0
var rayon_dmg := 0.0
var laser: MeshInstance3D           # trait de visée du canon
var _sans: Array[RID] = []

func _ready() -> void:
	add_to_group("boss")
	bassin = _piece("bassin", self)
	torse = _piece("torse", bassin, Vector3(0, 0.95, 0))
	tete = _piece("tete", torse, TETE)
	coeur = _piece("coeur", torse, COEUR)
	coeur.faible = "coeur"
	for i in 2:
		var s := 1.0 - 2.0 * i
		var c := _piece("cheminee", torse, Vector3(CHEMINEE.x * s, CHEMINEE.y, CHEMINEE.z))
		c.rotation = Vector3(-0.27, 0, -0.26 * s)
		c.faible = "refroid%d" % i
		chem.append(c)
		var f := Fx.smoke_puffs(1.5, 16, 2.6)
		f.position = Vector3(0, 0.92, 0)
		f.direction = Vector3.UP
		f.spread = 12.0
		f.initial_velocity_min = 1.2
		f.initial_velocity_max = 2.2
		f.preprocess = 3.0
		f.color_ramp = Fx._ramp([Color(0.55, 0.30, 0.18, 0.30), Color(0.22, 0.20, 0.19, 0.26), Color(0.12, 0.12, 0.12, 0.0)])
		c.add_child(f)
		f.emitting = true
		fumees.append(f)
		var b := _piece("bras", torse, Vector3(EPAULE.x * s, EPAULE.y, EPAULE.z))
		b.rotation.y = PI * i
		bras.append(b)
		var m := "_d" if i else ""
		jambes.append({"cuisse": _piece("cuisse" + m, self), "tibia": _piece("tibia" + m, self), "pied": _piece("pied" + m, self), "s": s, "pos": Vector3.ZERO, "de": Vector3.ZERO, "vers": Vector3.ZERO, "t": 1.0, "cap": 0.0, "cap0": 0.0, "haut": 0.75})
	avant = _piece("avant", torse)
	paume = _piece("main", avant, Vector3(0, 0, 1.80))
	paume.rotation = Vector3(0.05, 0, -1.25)
	for i in 5:
		var d := _piece("doigt", paume, Vector3(-0.405 + i * 0.27, 0, 0.70) if i < 4 else Vector3(-0.37, -0.47, 0.38))
		if i == 4: d.rotation = Vector3(0.4, -0.10, PI)      # le pouce fait face aux doigts
		else: d.rotation.y = (i - 1.5) * 0.02
		doigts.append(d)
		griffes.append(_piece("griffe", d, Vector3(0, 0, 0.34)))
	canon = _piece("canon", torse)
	rotor = _piece("rotor", canon, Vector3(0, 0, 2.20))
	for p in pieces: _sans.append(p.get_rid())
	l_coeur = _lampe(Color(1.0, 0.10, 0.03), 6.0, 0.9)
	torse.add_child(l_coeur)
	l_coeur.position = COEUR + Vector3(0, 0, 1.25)
	l_tir = _lampe(Color(1.0, 0.62, 0.28), 20.0, 0.0)
	rotor.add_child(l_tir)
	l_tir.position = Vector3(0, 0, 3.2)
	l_oeil = SpotLight3D.new()
	l_oeil.light_color = Color(1.0, 0.09, 0.04)
	l_oeil.light_energy = 6.0
	l_oeil.spot_range = 34.0
	l_oeil.spot_angle = 17.0
	l_oeil.rotation.y = PI
	l_oeil.position = Vector3(0, 0.44, 1.05)
	tete.add_child(l_oeil)
	rayon = _faisceau(0.16, Color(1.0, 0.75, 0.55), 1.0)
	rayon_gros = _faisceau(0.55, Color(1.0, 0.12, 0.03), 0.5)
	laser = _faisceau(0.03, Color(1.0, 0.1, 0.05), 0.55)
	plante()

func _piece(l: String, parent: Node3D, p := Vector3.ZERO) -> BossPiece:
	var x := BossPiece.new(l)
	x.boss = self
	x.position = p
	parent.add_child(x)
	pieces.append(x)
	return x

func _lampe(c: Color, r: float, e: float) -> OmniLight3D:
	var l := OmniLight3D.new()
	l.light_color = c
	l.omni_range = r
	l.light_energy = e
	return l

func _faisceau(r: float, c: Color, a: float) -> MeshInstance3D:      # un trait de lumière de 1 m, le long de -Z
	var mi := MeshInstance3D.new()
	var cy := CylinderMesh.new()
	cy.top_radius = r
	cy.bottom_radius = r
	cy.height = 1.0
	cy.radial_segments = 16
	cy.cap_top = false
	cy.cap_bottom = false
	var arr := ArrayMesh.new()
	var st := SurfaceTool.new()
	st.append_from(cy, 0, Transform3D(Basis(Vector3.RIGHT, PI / 2), Vector3(0, 0, -0.5)))
	st.commit(arr)
	mi.mesh = arr
	mi.material_override = _lueur(c, a)
	mi.top_level = true
	mi.visible = false
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	return mi

static func _lueur(c: Color, a: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.albedo_color = Color(c * 2.2, a)
	return m

# ------------------------------------------------------------ dégâts
func _coef(p: BossPiece) -> float:
	if p.faible == "coeur": return 2.0 if etat == SURCHAUFFE else 1.0
	if p.faible.begins_with("refroid") and cd_refroid[int(p.faible[-1])] > 0.0: return 1.0
	return 0.28

func compte(p: BossPiece, d: int) -> int: return maxi(1, roundi(d * _coef(p))) if actif else 0

func touche(p: BossPiece, d: int, _by: Fighter) -> void:
	if not alive or not actif: return
	var n := compte(p, d)
	hp -= n
	flash_t[p] = 1.0
	if p.faible.begins_with("refroid"):
		var i := int(p.faible[-1])
		if cd_refroid[i] > 0.0:
			cd_refroid[i] -= n
			if cd_refroid[i] <= 0.0: _refroid_casse(i)
	if hp <= 0.0:
		hp = 0.0
		_meurt()
		return
	var ph := 3 if hp < hp_max * 0.33 else (2 if hp < hp_max * 0.66 else 1)
	if ph > phase and etat != SURCHAUFFE:
		phase = ph
		_va(CRI)
		phase_change.emit(phase)

func _refroid_casse(i: int) -> void:
	var p := chem[i].global_position + Vector3.UP
	chem[i].eteint()
	chem[i].faible = ""
	fumees[i].emitting = false
	Fx.explosion(p, 2.6)
	Fx.debris(p, Color(0.35, 0.33, 0.3))
	var f := Fx.flames(1.6)
	chem[i].add_child(f)
	f.position = Vector3(0, 0.75, 0)
	secousse = maxf(secousse, 0.5)
	if etat != MORT: _va(SURCHAUFFE)

func _va(e: int) -> void:
	etat = e
	et = 0.0
	coup = 0
	tir_t = 0.0
	rayon.visible = false
	rayon_gros.visible = false
	laser.visible = false
	match e:
		CANON:
			visee = _vise()
			Sfx.at("beam_charge", canon.global_position, 3.0, 0.55, 40.0)
		OBUS: Sfx.at("alarm", torse.global_position, -2.0, 0.6, 40.0)
		RAYON:
			Sfx.at("beam_charge", tete.global_position, 6.0, 0.38, 50.0)
			rayon_sens = 1.0 if randf() < 0.5 else -1.0
			var d := _vise() - tete.global_position
			rayon_a = atan2(d.x, d.z) - rayon_sens * 1.05
		SURCHAUFFE:
			Sfx.at("explosion", torse.global_position, 2.0, 0.5, 50.0)
			Sfx.at("jet_vanne", torse.global_position, 6.0, 0.5, 40.0)
		CRI: Sfx.at("alarm", torse.global_position, 6.0, 0.42, 60.0)

func _vise() -> Vector3: return cible.global_position + Vector3.UP * cible.h * 0.55

# ------------------------------------------------------------ choix de l attaque
func _choisit() -> void:
	var d := _plat(cible.global_position - global_position).length()
	var l := [CANON, OBUS]
	if d < 13.0: l.append_array([PIED, PIED])
	if phase >= 2: l.append(RAYON)
	l = l.filter(func(e: int) -> bool: return e != dernier)
	if not cible.alive: return
	dernier = l.pick_random()
	_va(dernier)

static func _plat(a: Vector3) -> Vector3: return Vector3(a.x, 0, a.z)
func _pause() -> float: return [0.0, 2.6, 2.0, 1.5][phase]
func _dur() -> float: return [0.75, 1.0, 1.25][clampi(Settings.difficulty, 0, 2)]      # dégâts selon la difficulté

func _frappe(f: Fighter, n: float) -> void:
	f.last_cause = "boss"
	f.damage(roundi(n * _dur()), null, false)

func _physics_process(dt: float) -> void:
	t += dt
	et += dt
	secousse = maxf(0.0, secousse - dt * 1.1)
	var vv := Vector3.ZERO
	var rot := 0.9
	if actif and alive and cible:
		var d := _plat(cible.global_position - global_position)
		match etat:
			REPOS, MARCHE:
				if d.length() > 12.0: vv = d.normalized() * [0.0, 2.3, 2.9, 3.6][phase]
				elif d.length() < 5.0: vv = -d.normalized() * 1.6
				if et > _pause(): _choisit()
			CANON:
				if d.length() > 12.0: vv = d.normalized() * 1.6      # il avance en tirant
				_canon(dt)
			OBUS: _obus()
			PIED: _pied()
			RAYON:
				rot = 0.3
				_rayon(dt)
			SURCHAUFFE:
				rot = 0.0
				if et > 6.0: _va(REPOS)
			CRI: if et > 2.6: _va(REPOS)
		if rot > 0.0 and etat != PIED:
			var a := atan2(d.x, d.z) if etat != RAYON else rayon_a
			var e := wrapf(a - cap_h, -PI, PI)
			cap_h += clampf(e, -dt * rot * 1.5, dt * rot * 1.5)
	elif but != Vector3.INF and alive:      # il marche où on lui dit (entrée)
		var d := _plat(but - global_position)
		if d.length() > 0.3: vv = d.normalized() * 3.0
		cap_h = lerp_angle(cap_h, atan2(d.x, d.z) if d.length() > 0.5 else cap_h, 1.0 - exp(-dt * 2.0))
	v = v.lerp(vv, 1.0 - exp(-dt * 3.0))
	var p := global_position + v * dt
	if actif:
		var c := _plat(p - centre)
		if c.length() > RAYON_MAX: p = centre + c.normalized() * RAYON_MAX + Vector3.UP * (p.y - centre.y)
	global_position = p
	var ec := wrapf(cap_h - cap, -PI, PI)      # les hanches suivent le torse
	if absf(ec) > 0.35 or v.length() > 0.4: cap += clampf(ec, -dt * 0.9, dt * 0.9)
	if alive: _marche(dt)
	_pose(dt)
	_ronds(dt)
	_ondes(dt)
	for q in flash_t.keys():
		flash_t[q] = maxf(0.0, flash_t[q] - dt * 7.0)
		(q as BossPiece).flash(flash_t[q])
		if flash_t[q] <= 0.0: flash_t.erase(q)

# ------------------------------------------------------------ jambes
func _repos(j: Dictionary) -> Vector3:
	var p := global_position + Basis(Vector3.UP, cap) * Vector3(j.s * ECART, 0, -0.38)
	return _sol(p)

func _sol(p: Vector3) -> Vector3:
	var q := PhysicsRayQueryParameters3D.create(p + Vector3.UP * 2.5, p + Vector3.DOWN * 3.0, 1, _sans)
	var h := get_world_3d().direct_space_state.intersect_ray(q)
	return h.position if h else p

func plante() -> void:      # les deux pieds là où il se trouve
	cap = cap_h
	for j in jambes:
		j.pos = _repos(j) if is_inside_tree() else global_position
		j.t = 1.0
		j.cap = cap
	_pose(1.0)

func _marche(dt: float) -> void:
	var duree := 0.78 if v.length() < 2.7 else 0.62
	if etat != PIED and jambes[0].t >= 1.0 and jambes[1].t >= 1.0:
		var pire := -1
		var e := 0.55 if v.length() > 0.3 else 0.3
		for i in 2:
			var d: float = _plat(_repos(jambes[i]) - jambes[i].pos).length() + absf(wrapf(cap - jambes[i].cap, -PI, PI)) * 0.8
			if d > e:
				e = d
				pire = i
		if pire >= 0:
			var j := jambes[pire]
			j.t = 0.0
			j.de = j.pos
			j.cap0 = j.cap
			j.haut = 0.8
	for j in jambes:
		if j.t >= 1.0: continue
		j.t = minf(j.t + dt / duree, 1.0)
		if etat != PIED or j.t < 0.9: j.vers = _repos(j) + v * duree * (0.55 + 1.0 - j.t) * (0.0 if etat == PIED else 1.0)
		var k := smoothstep(0.0, 1.0, j.t as float)
		j.pos = (j.de as Vector3).lerp(j.vers, k) + Vector3.UP * sin(PI * pow(j.t, 0.85)) * (j.haut as float)
		j.cap = lerp_angle(j.cap0, cap, k)
		if j.t >= 1.0: _pose_pied(j)

func _pose_pied(j: Dictionary) -> void:
	var p: Vector3 = j.pos
	Sfx.at("choc", p, 5.0, 0.42, 45.0)
	Fx.dust(p)
	if cible:
		var d := _plat(cible.global_position - p).length()
		secousse = maxf(secousse, 0.20 * clampf(1.0 - d / 45.0, 0.0, 1.0))
		if actif and cible.alive and d < 1.7 and cible.global_position.y - p.y < 2.0:
			_frappe(cible, 22)
			cible.velocity += _plat(cible.global_position - global_position).normalized() * 9.0 + Vector3.UP * 5.0

func _pose(dt: float) -> void:
	var k := 1.0 - exp(-dt * 5.0)
	var vise_bas := 0.0
	var vise_p := 0.05 + v.length() * 0.02
	match etat:
		SURCHAUFFE:
			vise_bas = 1.25
			vise_p = 0.34
		CANON: vise_bas = 0.25
		OBUS:
			vise_bas = 0.55
			vise_p = 0.42
		RAYON: vise_bas = 0.35
		CRI: vise_p = -0.28
		MORT:
			vise_bas = 2.35 * smoothstep(1.5, 3.4, et)
			vise_p = 0.75 * smoothstep(1.5, 3.6, et) + 0.06 * sin(et * 30.0) * (1.0 - smoothstep(2.6, 3.4, et))
	penche = lerpf(penche, vise_p, k)
	bas = lerpf(bas, vise_bas, k)
	var sol: float = (jambes[0].pos.y + jambes[1].pos.y) * 0.5 - (0.0 if jambes[0].t >= 1.0 and jambes[1].t >= 1.0 else 0.18)
	var pas := 0.0      # le poids passe d une jambe à l autre
	for j in jambes:
		if j.t < 1.0: pas = -j.s * sin(PI * j.t)
	var h := lerpf(bassin.global_position.y, sol + HANCHE - bas, 1.0 - exp(-dt * 9.0)) if dt < 0.9 else sol + HANCHE - bas
	var bc := Basis(Vector3.UP, cap)
	bassin.global_transform = Transform3D(bc * Basis(Vector3.BACK, pas * 0.05), Vector3(global_position.x, h, global_position.z) + bc.x * pas * 0.28)
	torse.basis = Basis(Vector3.UP, wrapf(cap_h - cap, -PI, PI)) * Basis(Vector3.RIGHT, penche) * Basis(Vector3.BACK, -pas * 0.05)
	for i in 2: _jambe(jambes[i], bc)
	_bras_pose(dt)
	# la tête suit la cible
	var vt := Vector3(0, 0.05, 0)
	if cible and alive and etat != SURCHAUFFE:
		var d := (torse.global_transform.affine_inverse() * _vise()) - TETE
		if etat == RAYON: d = torse.global_basis.inverse() * _dir_rayon()
		vt = Vector3(clampf(-atan2(d.y, Vector2(d.x, d.z).length()), -0.35, 0.6), clampf(atan2(d.x, d.z), -0.85, 0.85), 0)
	elif not alive or etat == SURCHAUFFE: vt = Vector3(0.5, 0, 0)
	tete.rotation = tete.rotation.lerp(vt, 1.0 - exp(-dt * 6.0))
	var pul := 0.75 + 0.25 * sin(t * (3.0 + 3.0 * phase))
	if etat == SURCHAUFFE: pul = 1.6 + 0.5 * sin(t * 22.0)
	if not alive: pul = (2.4 + sin(t * 40.0)) if et < 4.4 else 0.0
	coeur.pouls(pul)
	l_coeur.light_energy = 0.9 * pul
	l_oeil.light_energy = 6.0 if alive else 0.0

func _jambe(j: Dictionary, bc: Basis) -> void:
	var hx := bassin.global_transform * Vector3(j.s * AINE.x, AINE.y, AINE.z)
	bc = bc * Basis(Vector3.UP, j.s * OUVRE)
	var bp := Basis(Vector3.UP, (j.cap as float) + j.s * OUVRE)
	var bout := 0.0
	if j.t < 1.0: bout = 0.35 * sin(TAU * j.t)      # le pied bascule pendant le pas
	bp = bp * Basis(Vector3.RIGHT, bout)
	var ch: Vector3 = (j.pos as Vector3) + bp.y * CHEV
	var d := ch - hx
	var l := clampf(d.length(), 0.7, L1 + L2 - 0.02)
	d = d.normalized()
	ch = hx + d * l
	var f := (bc.z - d * bc.z.dot(d)).normalized()      # vers où plie le genou
	var a := acos(clampf((L1 * L1 + l * l - L2 * L2) / (2.0 * L1 * l), -1.0, 1.0))
	var g := hx + (d * cos(a) + f * sin(a)) * L1
	(j.cuisse as Node3D).global_transform = Transform3D(_os(hx - g, bc.x), hx)
	(j.tibia as Node3D).global_transform = Transform3D(_os(g - ch, bc.x), g)
	(j.pied as Node3D).global_transform = Transform3D(bp, ch)

static func _os(y: Vector3, x: Vector3) -> Basis:
	y = y.normalized()
	x = (x - y * x.dot(y)).normalized()
	return Basis(x, y, x.cross(y))

func _bras_pose(dt: float) -> void:
	var k := 1.0 - exp(-dt * 6.0)
	var bal := sin(t * 1.4) * 0.04
	# le haut des bras : un peu écartés, ils balancent en marchant
	var g := Vector3(0.12 + bal, 0, 0.16)
	var d := Vector3(-0.10 + bal, 0, 0.16)
	var ro := 0.13                       # les avant-bras s écartent comme les bras
	var av := Vector3(0.98 + bal, 0.10, 0)      # avant-bras gauche, dans le repère du torse
	match etat:
		CRI:
			g = Vector3(-0.5, 0, 1.0)
			av = Vector3(-0.9, 0.7, 0)
		PIED: g = Vector3(-0.3, 0, 0.7)
		SURCHAUFFE:
			g = Vector3(0.5, 0, 0.1)
			av = Vector3(1.0, 0.1, 0)
		OBUS: g = Vector3(0.45, 0, 0.3)
		MORT:
			g = Vector3(-0.2, 0, 0.6).lerp(Vector3(-0.5, 0, 0.12), smoothstep(1.5, 3.0, et))
			av = Vector3(-0.6, 0.3, 0).lerp(Vector3(1.25, 0, 0), smoothstep(1.5, 3.0, et))
	if etat in [CRI, SURCHAUFFE, MORT]: ro = 0.0
	bras[0].basis = bras[0].basis.slerp(Basis.from_euler(g), k).orthonormalized()
	bras[1].basis = bras[1].basis.slerp(Basis(Vector3.UP, PI) * Basis.from_euler(d), k).orthonormalized()
	avant.position = bras[0].transform * Vector3(0.1, -1.9, 0)
	avant.basis = avant.basis.slerp(Basis(Vector3.BACK, ro) * Basis.from_euler(av), k).orthonormalized()
	var plie := 0.55 + 0.12 * sin(t * 1.7)
	if etat == CRI: plie = 0.05
	for i in 5:
		doigts[i].rotation.x = lerpf(doigts[i].rotation.x, plie * (0.20 + 0.09 * i) if i < 4 else 0.42 - plie * 0.1, k)
		griffes[i].rotation.x = lerpf(griffes[i].rotation.x, plie * 0.95 + 0.03 if i < 4 else 0.0, k)
	canon.position = bras[1].transform * Vector3(0.1, -1.9, 0)
	var vb := Basis(Vector3.BACK, -0.16) * Basis.from_euler(Vector3(0.90 + bal, -0.07, 0))
	if etat == CANON:
		var q := torse.global_basis.inverse() * (visee - canon.global_position)
		vb = Basis.from_euler(Vector3(clampf(-atan2(q.y, Vector2(q.x, q.z).length()), -0.5, 1.0), clampf(atan2(q.x, q.z), -0.7, 0.7), 0))
	elif etat == MORT: vb = Basis.from_euler(Vector3(1.0, 0.2, 0))
	canon.basis = canon.basis.slerp(vb, k).orthonormalized()
	rotor.rotation.z += vit_rotor * dt
	vit_rotor = move_toward(vit_rotor, 26.0 if etat == CANON and et < 4.6 else 0.0, dt * 24.0)
	l_tir.light_energy = maxf(0.0, l_tir.light_energy - dt * 90.0)

# ------------------------------------------------------------ canon rotatif : il monte en régime (trait rouge), puis arrose en suivant avec retard
func _tire(a: Vector3, d: Vector3, portee: float) -> Dictionary:
	return Ecran.rayon(get_world_3d().direct_space_state, PhysicsRayQueryParameters3D.create(a, a + d * portee, 1 | 2, _sans))

func _canon(dt: float) -> void:
	var c := _vise()
	visee = visee.move_toward(c, dt * (30.0 if et < 1.2 else [0.0, 6.2, 7.2, 8.4][phase]))
	var mz := rotor.to_global(Vector3(0, 0, 2.38))
	var dir := rotor.global_basis.z
	laser.visible = et < 1.5
	if laser.visible:
		var hh := _tire(mz, dir, 80.0)
		_trace(laser, mz, hh.position if hh else mz + dir * 80.0)
	if et > 1.5 and et < 4.6:
		tir_t -= dt
		if tir_t <= 0.0:
			tir_t += 0.085
			coup += 1
			var e := 0.016
			var d := (dir + Vector3(randf_range(-e, e), randf_range(-e, e), randf_range(-e, e))).normalized()
			var hh := _tire(mz, d, 90.0)
			var pt: Vector3 = hh.position if hh else mz + d * 90.0
			if hh:
				var f = hh.collider
				if f.has_method("absorb"): f.absorb(pt, 9)
				elif f is Fighter:
					if (f as Fighter).sh > 0: pt = (f as Fighter).shield_block(mz, pt)
					_frappe(f, 7)
				else: Fx.impact(pt, hh.normal, false, 2.2, Fx.trajet(mz.distance_to(pt)))
			Fx.tracer(mz, pt, Color(1.0, 0.5, 0.2), 2.6)
			l_tir.light_energy = 16.0
			if coup % 2 == 0: Sfx.at("canon_rouge", mz, 1.0, randf_range(0.72, 0.8), 45.0)
	if et > 5.4: _va(REPOS)

func _trace(m: MeshInstance3D, a: Vector3, b: Vector3) -> void:
	var l := maxf(a.distance_to(b), 0.1)
	var bb := Basis.looking_at((b - a) / l, Vector3.UP)
	m.global_transform = Transform3D(Basis(bb.x, bb.y, bb.z * l), a)

# ------------------------------------------------------------ obus : des ronds rouges au sol, puis ça tombe
func _obus() -> void:
	var n: int = [0, 5, 7, 9][phase]
	if et > 0.8 + coup * 0.28 and coup < n:
		coup += 1
		var a := torse.global_transform * Vector3(0.75 * (1.0 if coup % 2 else -1.0), 3.6, -1.2)
		Sfx.at("rocket", a, 3.0, 0.7, 40.0)
		Fx.muzzle_smoke(a, Vector3.UP, 3.0)
		var p := _plat(cible.global_position + cible.velocity * 0.7)
		if coup > 1: p += Vector3(randf_range(-6.5, 6.5), 0, randf_range(-6.5, 6.5))
		p.y = centre.y
		_rond(_sol(p), 3.4, 1.7, a)
	if et > 1.6 + n * 0.28: _va(REPOS)

func _rond(p: Vector3, r: float, delai: float, depart: Vector3) -> void:
	var mi := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = r - 0.16
	tm.outer_radius = r
	tm.rings = 40
	tm.ring_segments = 6
	mi.mesh = tm
	mi.material_override = _lueur(Color(1.0, 0.12, 0.04), 0.9)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.top_level = true
	add_child(mi)
	mi.global_position = p + Vector3.UP * 0.1
	var o := MeshInstance3D.new()
	var cm := CapsuleMesh.new()
	cm.radius = 0.22
	cm.height = 1.2
	o.mesh = cm
	o.material_override = _lueur(Color(1.0, 0.45, 0.15), 1.0)
	o.top_level = true
	add_child(o)
	o.global_position = depart
	ronds.append({"m": mi, "o": o, "p": p, "r": r, "t": 0.0, "d": delai, "de": depart})

func _ronds(dt: float) -> void:
	for q: Dictionary in ronds.duplicate():
		q.t += dt
		var u: float = clampf(q.t / q.d, 0.0, 1.0)
		var o: MeshInstance3D = q.o
		var a: Vector3 = (q.de as Vector3).lerp(q.p, u) + Vector3.UP * 4.0 * u * (1.0 - u) * 11.0
		var dir := a - o.global_position
		if dir.length() > 0.01: o.global_basis = _os(dir, Vector3.RIGHT if absf(dir.normalized().x) < 0.9 else Vector3.BACK)
		o.global_position = a
		(q.m as Node3D).scale = Vector3.ONE * (1.0 + 0.05 * sin(q.t * 18.0))
		if u < 1.0: continue
		ronds.erase(q)
		(q.m as Node).queue_free()
		o.queue_free()
		Fx.explosion((q.p as Vector3) + Vector3.UP * 0.5, 2.0)
		Sfx.at("explosion", q.p, 2.0, 0.8, 45.0)
		if cible and alive:
			var e := cible.global_position - (q.p as Vector3)
			secousse = maxf(secousse, 0.3 * clampf(1.0 - e.length() / 30.0, 0.0, 1.0))
			if e.length() < (q.r as float) + 0.4 and cible.alive and not Ecran.abrite(cible, (q.p as Vector3) + Vector3.UP):
				_frappe(cible, 34)
				cible.velocity += _plat(e).normalized() * 6.0 + Vector3.UP * 5.0

# ------------------------------------------------------------ coup de pied : une onde court au sol, il faut sauter
func _pied() -> void:
	var j := jambes[1]
	if coup == 0:
		coup = 1
		j.de = j.pos
		Sfx.at("beam_charge", j.pos, 0.0, 0.7, 30.0)
	if coup == 1:      # la jambe monte lentement, puis s écrase
		var u := clampf(et / 1.0, 0.0, 1.0)
		var h := smoothstep(0.0, 0.75, u) * 2.0
		if et > 1.0: h = 2.0 * (1.0 - pow((et - 1.0) / 0.16, 2.0))
		j.t = 1.0
		j.pos = (j.de as Vector3) + Vector3.UP * maxf(h, 0.0) + Basis(Vector3.UP, cap).z * 0.6 * smoothstep(0.2, 0.9, u)
		if et > 1.16:
			coup = 2
			j.pos.y = j.de.y
			_onde(j.pos)
	if phase == 3 and coup == 2 and et > 1.8:
		coup = 3
		_onde(j.pos)
	if et > 2.4: _va(REPOS)

func _onde(p: Vector3) -> void:
	Sfx.at("explosion", p, 5.0, 0.5, 60.0)
	Fx.dust(p)
	Fx.debris(p, Color(0.3, 0.27, 0.25))
	secousse = 0.9
	var mi := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 0.93
	tm.outer_radius = 1.0
	tm.rings = 64
	tm.ring_segments = 8
	mi.mesh = tm
	mi.material_override = _lueur(Color(1.0, 0.35, 0.08), 0.9)
	mi.top_level = true
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	mi.global_position = p + Vector3.UP * 0.25
	ondes.append({"m": mi, "p": p, "r": 1.5, "fait": false})

func _ondes(dt: float) -> void:
	for o: Dictionary in ondes.duplicate():
		var avant_r: float = o.r
		o.r += dt * 15.0
		var m: MeshInstance3D = o.m
		m.scale = Vector3(o.r, 9.0, o.r)
		(m.material_override as StandardMaterial3D).albedo_color.a = 0.9 * (1.0 - o.r / 30.0)
		if cible and cible.alive and not o.fait:
			var d := _plat(cible.global_position - (o.p as Vector3)).length()
			if d >= avant_r - 0.6 and d <= (o.r as float) + 0.2 and cible.global_position.y - (o.p as Vector3).y < 0.75:
				o.fait = true
				_frappe(cible, 30)
				cible.velocity += _plat(cible.global_position - (o.p as Vector3)).normalized() * 5.0 + Vector3.UP * 6.0
		if o.r > 30.0:
			ondes.erase(o)
			m.queue_free()

# ------------------------------------------------------------ rayon : il part de l œil et balaie la salle ; se cacher derrière un pilier
func _dir_rayon() -> Vector3:
	var p := tete.global_position + Vector3.UP * 0.45
	var h := p.y - (cible.global_position.y + 1.1)
	var l := maxf(_plat(cible.global_position - p).length(), 4.0)
	return Vector3(sin(rayon_a) * l, -h, cos(rayon_a) * l).normalized()

func _rayon(dt: float) -> void:
	var charge := 1.6
	var duree: float = [3.4, 3.4, 3.4, 2.8][phase]
	var o := tete.to_global(Vector3(0, 0.45, 1.0))
	var d := _dir_rayon()
	if et > charge: rayon_a += rayon_sens * dt * 2.3 / duree
	var hh := _tire(o, d, 90.0)
	var pt: Vector3 = hh.position if hh else o + d * 90.0
	laser.visible = et < charge
	rayon.visible = et >= charge and et < charge + duree
	rayon_gros.visible = rayon.visible
	if laser.visible: _trace(laser, o, pt)
	if rayon.visible:
		if coup == 0:
			coup = 1
			Sfx.at("beam_fire", o, 8.0, 0.45, 70.0)
		_trace(rayon, o, pt)
		_trace(rayon_gros, o, pt)
		rayon_gros.scale *= Vector3(1.0 + 0.2 * sin(t * 50.0), 1.0 + 0.2 * sin(t * 50.0), 1.0)
		if randf() < 0.6: Fx.spark(pt, hh.normal if hh else Vector3.UP, Color(1.0, 0.4, 0.15), 6)
		secousse = maxf(secousse, 0.12)
		rayon_dmg -= dt
		if hh and rayon_dmg <= 0.0:
			var f = hh.collider
			rayon_dmg = 0.12
			if f.has_method("absorb"): f.absorb(pt, 24)
			elif f is Fighter: _frappe(f, 12)
	if et > charge + duree + 0.5: _va(REPOS)

# ------------------------------------------------------------ fin
func _meurt() -> void:
	alive = false
	_va(MORT)
	for q in ronds:
		(q.m as Node).queue_free()
		(q.o as Node).queue_free()
	ronds.clear()
	Sfx.at("alarm", torse.global_position, 6.0, 0.35, 70.0)
	for i in 9:
		get_tree().create_timer(0.25 + i * 0.42, false).timeout.connect(func() -> void:
			var p := torse.to_global(Vector3(randf_range(-2.2, 2.2), randf_range(0.2, 3.4), randf_range(-0.6, 1.6)))
			Fx.explosion(p, randf_range(1.4, 2.4))
			Sfx.at("explosion", p, 3.0, randf_range(0.6, 0.85), 60.0)
			secousse = 0.6)
	get_tree().create_timer(4.4, false).timeout.connect(func() -> void:
		var p := coeur.global_position
		Fx.explosion(p, 5.0)
		Fx.debris(p, Color(0.3, 0.28, 0.26))
		Sfx.at("explosion", p, 8.0, 0.42, 90.0)
		secousse = 1.6
		for q in pieces: q.eteint()
		coeur.visible = false
		coeur.collision_layer = 0
		for f in fumees: f.emitting = false
		var fl := Fx.flames(2.6)
		torse.add_child(fl)
		fl.position = COEUR
		vaincu.emit())
