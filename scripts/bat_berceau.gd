class_name BatBerceau
extends BaseLunaire
# Berceau de capsule orbitale : une capsule à facettes, ouverte à l avant (+Z), tenue par deux grands bras
# contre une tour de service à deux ailerons, avec escaliers, câbles ombilicaux et rampe. 13 m de haut.

const SOL := 0.9          # plancher de la capsule
const Z := 1.2            # axe de la capsule

func _ready() -> void:
	_socle()
	_tour()
	_capsule()
	for s: float in [-1.0, 1.0]: _bras(s)
	_escaliers()
	_annexes()
	_eclairage()
	_finish()

# éclairage des façades (voir BaseLunaire._applique)
func _eclairage() -> void:
	_applique(Vector3(-0.45, 5, -6.65), Vector3(0, 0, -1), 1.1, 9.0, 0.9)

func _socle() -> void:
	var p := [Vector2(-5.6, -7.0), Vector2(5.6, -7.0), Vector2(6.4, -6.2), Vector2(6.4, 3.6), Vector2(4.9, 5.4), Vector2(-4.9, 5.4), Vector2(-6.4, 3.6), Vector2(-6.4, -6.2)]
	var t := Transform3D(Basis(Vector3.RIGHT, Vector3.BACK, Vector3.UP), Vector3(0, -0.4, 0))
	_ext("fonce", p, t, 1.2, 0.1)
	_solide_ext(p, t, 1.2)
	for s: float in [-1.0, 1.0]:
		_box("danger", Vector3(0.35, 0.04, 8.6), Vector3(s * 6.05, 0.21, -1.4), Vector3.ZERO, 0.005)
		_box("grille", Vector3(2.2, 0.05, 8.0), Vector3(s * 4.5, 0.22, -1.2), Vector3.ZERO, 0.01)
	# fosse de souffle sous la capsule
	_revol("titane", [Vector2(3.4, 0.15), Vector2(3.4, 0.45), Vector2(3.0, 0.55), Vector2(2.6, 0.3), Vector2(0, 0.25)], 8, _tr(Vector3(0, 0, Z), Vector3(0, PI / 8, 0)), 0.0, TAU, true)
	_lumiere(Vector3(0, 0.7, Z + 2.6), Color("ffb050"), 4.0, 0.8)

func _tour() -> void:
	var c := Vector3(0, 0, -4.8)
	# corps, renfoncement central, ailerons
	_box("beton", Vector3(6.6, 10.6, 3.2), c + Vector3(0, 5.4, 0), Vector3.ZERO, 0.35)
	_solide(Vector3(6.8, 11.0, 3.6), c + Vector3(0, 5.5, 0))
	_ext("clair", [Vector2(-3.3, 10.5), Vector2(3.3, 10.5), Vector2(2.6, 11.5), Vector2(-2.6, 11.5)], _tr(c), 2.8, 0.15)
	for s: float in [-1.0, 1.0]:
		for x: float in [1.35, 2.75]:
			var a := [Vector2(-2.0, 0.0), Vector2(1.9, 0.0), Vector2(2.1, 1.0), Vector2(2.1, 10.6), Vector2(1.2, 12.7 if x > 2.0 else 12.2), Vector2(-1.2, 12.7 if x > 2.0 else 12.2), Vector2(-2.0, 11.4)]
			_ext("nervure", a, Transform3D(_long_x(0).basis, Vector3(s * x, 0.1, -4.8)), 0.8, 0.16)
		_box("noir", Vector3(0.42, 10.4, 0.3), Vector3(s * 2.05, 6.0, -3.1), Vector3.ZERO, 0.04)
		_box("cyan", Vector3(0.1, 8.6, 0.06), Vector3(s * 2.05, 6.4, -2.94), Vector3.ZERO, 0.01)
		_coude("acier", [Vector3(s * 3.45, 0.2, -5.6), Vector3(s * 3.45, 10.2, -5.6)], 0.13)
		_coude("jaune", [Vector3(s * 3.45, 0.2, -5.2), Vector3(s * 3.45, 8.4, -5.2)], 0.09)
		_aeration(Vector3(s * 1.35, 3.2, -6.45), 1.7, 1.4, Vector3.FORWARD)
	# porte de service haute, avec croisillon
	_box("fonce", Vector3(1.7, 3.4, 0.2), Vector3(0, 9.2, -3.12), Vector3.ZERO, 0.06)
	for s: float in [-1.0, 1.0]: _xbox("titane", Vector3(0.16, 3.4, 0.12), _tr(Vector3(0, 9.2, -3.0), Vector3(0, 0, s * 0.42)), 0.03)
	_box("jaune", Vector3(1.9, 0.14, 0.4), Vector3(0, 7.4, -3.05), Vector3.ZERO, 0.03)
	_antenne(Vector3(1.0, 11.5, -5.2), 4.0)
	_antenne(Vector3(1.9, 11.5, -5.5), 2.8, false)
	_antenne(Vector3(-1.4, 11.5, -5.4), 3.0)
	_box("titane", Vector3(1.4, 0.7, 1.2), Vector3(-0.2, 11.8, -4.6), Vector3.ZERO, 0.1)

func _capsule() -> void:
	var t := _tr(Vector3(0, 0, Z), Vector3(0, 0, 0))
	var o := PI / 4        # demi-angle de l ouverture : deux pans sur huit
	var bas := [Vector2(1.5, 0.55), Vector2(2.2, 0.95), Vector2(2.95, 2.4), Vector2(3.1, 3.8), Vector2(2.95, 4.7)]
	_revol("clair", bas, 6, t, o, TAU - o, true)
	var dedans := [Vector2(2.75, 4.7), Vector2(2.85, 3.8), Vector2(2.7, 2.4), Vector2(2.05, SOL)]
	_revol("fonce", dedans, 6, t, o, TAU - o, true)
	var haut := [Vector2(2.95, 4.65), Vector2(2.55, 6.1), Vector2(1.75, 7.6), Vector2(1.2, 8.1), Vector2(0, 8.15)]
	_revol("clair", haut, 8, t, 0.0, TAU, true)
	_revol("noir", [Vector2(0, 4.72), Vector2(2.95, 4.65)], 8, t, 0.0, TAU, true)
	# plancher
	_revol("grille", [Vector2(2.6, SOL - 0.25), Vector2(2.6, SOL), Vector2(0, SOL)], 8, t, 0.0, TAU, true)
	_solide(Vector3(3.8, 0.7, 4.7), Vector3(0, SOL - 0.35, Z - 0.3))
	_solide(Vector3(1.7, 3.0, 0.4), Vector3(0, 2.5, Z - 2.2))
	for i in 6:
		var a := o + PI / 8 + i * PI / 4
		if i < 6: _solide(Vector3(2.4, 7.2, 0.5), Vector3(sin(a) * 2.75, 4.0, Z + cos(a) * 2.75), Vector3(0, a, 0))
	_solide(Vector3(4.6, 3.2, 4.6), Vector3(0, 6.4, Z))
	# arêtes, plaques et joints
	for i in 8:
		var a := i * PI / 4
		var d := Vector3(sin(a), 0, cos(a))
		var l := haut.slice(0, 4).map(func(q: Vector2) -> Vector3: return Vector3(0, 0, Z) + d * (q.x + 0.02) + Vector3.UP * q.y)
		_tube("titane", l, 0.09, 8)
		if i > 0 and i < 8 and not i in [0]:
			var b := bas.map(func(q: Vector2) -> Vector3: return Vector3(0, 0, Z) + d * (q.x + 0.02) + Vector3.UP * q.y)
			_tube("titane", b, 0.1 if i in [1, 7] else 0.08, 8)
		# plaque blindée sur chaque pan haut ; numéro, voyants
		var am := a + PI / 8
		var r := _radial(am)
		var cb := cos(PI / 8)
		var tb := Basis(-r.basis.z, Vector3.UP, r.basis.x) * Basis(Vector3.RIGHT, -0.27)
		_xbox("titane", Vector3(1.55, 1.05, 0.12), Transform3D(tb, Vector3(0, 0, Z) + r * Vector3(2.78 * cb, 5.35, 0)), 0.05)
		if i % 2: _xbox("jaune", Vector3(0.9, 0.12, 0.08), Transform3D(tb, Vector3(0, 0, Z) + r * Vector3(2.72 * cb + 0.12, 5.7, 0)), 0.01)
		else: _xbox("vitre", Vector3(0.7, 0.34, 0.1), Transform3D(tb, Vector3(0, 0, Z) + r * Vector3(2.8 * cb + 0.06, 5.4, 0)), 0.03)
		if i > 0 and i < 7:
			var tc := Basis(-r.basis.z, Vector3.UP, r.basis.x)
			_xbox("titane", Vector3(1.6, 1.5, 0.12), Transform3D(tc, Vector3(0, 0, Z) + r * Vector3(3.02 * cb, 3.15, 0)), 0.06)
			_xbox("fonce", Vector3(1.0, 0.5, 0.16), Transform3D(tc, Vector3(0, 0, Z) + r * Vector3(3.02 * cb + 0.02, 3.4, 0)), 0.04)
	_revol("fonce", [Vector2(2.98, 4.5), Vector2(3.14, 4.55), Vector2(3.14, 4.8), Vector2(2.94, 4.85)], 8, t, 0.0, TAU, true)
	_revol("titane", [Vector2(1.05, 8.1), Vector2(1.05, 8.35), Vector2(0.7, 8.5), Vector2(0, 8.5)], 24, t)
	# deux volets ouverts comme des pétales
	for s: float in [-1.0, 1.0]:
		var ch := Vector3(s * 2.12, 0, Z + 2.12)
		var tv := Transform3D(Basis(Vector3.UP, s * 0.95), ch)
		var v := [Vector2(0, 1.0), Vector2(1.35, 1.35), Vector2(1.55, 3.9), Vector2(1.05, 4.9), Vector2(0, 4.7)]
		if s < 0: v = v.map(func(q: Vector2) -> Vector2: return Vector2(-q.x, q.y))
		_ext("clair", v, tv, 0.24, 0.07)
		_xbox("titane", Vector3(0.9, 2.0, 0.1), tv.translated_local(Vector3(s * 0.72, 2.8, 0.13)), 0.05)
		_xbox("fonce", Vector3(1.0, 2.6, 0.1), tv.translated_local(Vector3(s * 0.7, 2.9, -0.13)), 0.05)
		_verin(ch + Vector3(-s * 0.35, 4.4, 0.1), tv * Vector3(s * 0.8, 4.3, 0.1), 0.07)
		for y: float in [1.4, 2.9, 4.4]: _cyl("fonce", ch + Vector3(0, y - 0.18, 0), ch + Vector3(0, y + 0.18, 0), 0.15, 12)
		_cyl("cyan", Vector3(s * 1.7, 1.4, Z - 1.55), Vector3(s * 1.7, 4.2, Z - 1.55), 0.05, 8)
	# dossier du robot, éclairage
	_box("titane", Vector3(1.7, 3.0, 0.35), Vector3(0, 2.5, Z - 2.2), Vector3.ZERO, 0.1)
	_box("blanche", Vector3(1.4, 0.08, 0.3), Vector3(0, 4.55, Z + 0.9), Vector3.ZERO, 0.02)
	_lumiere(Vector3(0, 4.1, Z + 0.4), Color("c9eef7"), 5.0, 1.8)
	# rampe
	var r := [Vector2(Z + 2.0, SOL - 0.25), Vector2(Z + 2.0, SOL), Vector2(Z + 7.0, 0.0), Vector2(Z + 7.0, -0.3), Vector2(Z + 6.4, -0.3)]
	_ext("titane", r, _long_x(0), 2.7, 0.04)
	_solide_ext(r, _long_x(0), 2.7)
	var inc := atan2(SOL, 5.0)
	for s: float in [-1.0, 1.0]: _xbox("danger", Vector3(0.24, 0.07, 5.0), _tr(Vector3(s * 1.2, SOL / 2 + 0.03, Z + 4.5), Vector3(inc, 0, 0)), 0.01)
	for i in 9: _xbox("fonce", Vector3(2.0, 0.06, 0.1), _tr(Vector3(0, SOL - 0.07 - i * 0.093, Z + 2.5 + i * 0.52), Vector3(inc, 0, 0)), 0.01)

# grand bras oblique : pied à l avant, articulation à la tour, pince sur la capsule
func _bras(s: float) -> void:
	var x := s * 4.35
	var pied := Vector3(x, 0.55, 4.0)
	var haut := Vector3(x, 7.4, -3.2)
	var v := haut - pied
	var b := Basis.looking_at(-v.normalized(), Vector3.UP)
	_xbox("clair", Vector3(0.95, 1.25, v.length()), Transform3D(b, (pied + haut) / 2), 0.16)
	_xbox("fonce", Vector3(1.05, 0.5, v.length() * 0.62), Transform3D(b, pied.lerp(haut, 0.5)), 0.08)
	_xbox("titane", Vector3(0.6, 0.2, v.length() * 0.8), Transform3D(b, pied.lerp(haut, 0.5) + b.y * 0.68), 0.05)
	_solide(Vector3(1.0, 1.3, v.length()), (pied + haut) / 2, b.get_euler())
	for j: Array in [[pied, 0.95], [haut, 0.95], [pied.lerp(haut, 0.52), 0.6]]:
		_cyl("titane", j[0] - Vector3(0.62, 0, 0), j[0] + Vector3(0.62, 0, 0), j[1], 32)
		_cyl("fonce", j[0] - Vector3(0.68, 0, 0), j[0] + Vector3(0.68, 0, 0), j[1] * 0.68, 28)
		_cyl("jaune", j[0] - Vector3(0.72, 0, 0), j[0] + Vector3(0.72, 0, 0), j[1] * 0.3, 20)
	_ext("beton", [Vector2(2.4, 0), Vector2(5.8, 0), Vector2(5.3, 0.9), Vector2(2.9, 0.9)], _long_x(x), 1.9, 0.12)
	_box("titane", Vector3(1.4, 2.0, 2.0), Vector3(s * 3.9, 7.3, -4.4), Vector3.ZERO, 0.15)
	_verin(Vector3(x, 0.7, -1.6), pied.lerp(haut, 0.6) - b.y * 0.55, 0.22)
	# pince hydraulique jaune
	var e := Vector3(s * 3.7, 7.5, -2.0)
	var m := Vector3(s * 3.1, 7.9, 0.0)
	var f := Vector3(s * 2.25, 6.9, Z + 0.2)
	_xbox("jaune", Vector3(0.5, 0.62, e.distance_to(m) + 0.4), Transform3D(Basis.looking_at((e - m).normalized(), Vector3.UP), (e + m) / 2), 0.1)
	_xbox("jaune", Vector3(0.42, 0.5, m.distance_to(f) + 0.3), Transform3D(Basis.looking_at((m - f).normalized(), Vector3.UP), (m + f) / 2), 0.08)
	for q: Vector3 in [e, m]: _cyl("fonce", q - Vector3(0.36, 0, 0), q + Vector3(0.36, 0, 0), 0.36, 20)
	_xbox("noir", Vector3(0.3, 0.9, 1.1), Transform3D(Basis(Vector3.BACK, s * 0.45), f), 0.08)
	_verin(e + Vector3(0, 0.45, 0.2), m.lerp(f, 0.5) + Vector3(0, 0.3, 0), 0.09)
	# rail de portique relevé, à l avant
	_ext("nervure", [Vector2(1.6, 0.2), Vector2(2.7, 0.2), Vector2(3.3, 3.4), Vector2(2.9, 3.9), Vector2(2.5, 3.6)], _long_x(s * 5.75), 0.5, 0.1)
	_box("orange", Vector3(0.1, 0.5, 0.1), Vector3(s * 5.75, 3.2, 3.2), Vector3.ZERO, 0.02)

func _escaliers() -> void:      # côté droit : trois paliers
	var x := 5.1
	var pal := [[3.1, -6.2], [6.0, -3.4], [8.9, -6.2]]
	for i in 3:
		var y: float = pal[i][0]
		var z: float = pal[i][1]
		_box("grille", Vector3(3.0, 0.12, 2.5), Vector3(x - 0.1, y, z), Vector3.ZERO, 0.02)
		_box("jaune", Vector3(3.04, 0.2, 0.1), Vector3(x - 0.1, y - 0.06, z + 1.25), Vector3.ZERO, 0.02)
		_box("jaune", Vector3(3.04, 0.2, 0.1), Vector3(x - 0.1, y - 0.06, z - 1.25), Vector3.ZERO, 0.02)
		_solide(Vector3(3.0, 0.2, 2.5), Vector3(x - 0.1, y, z))
		var bout := -1.25 if z < -5.0 else 1.25
		_garde([Vector3(3.7, y, z + bout), Vector3(6.4, y, z + bout), Vector3(6.4, y, z - bout)], 1.1)
		for zz: float in [z - 0.8, z + 0.8]: _xbox("titane", Vector3(0.14, 0.14, 2.6), Transform3D(Basis.looking_at(Vector3(1, 0.62, 0).normalized(), Vector3.UP), Vector3(4.7, y - 0.8, zz)), 0.02)
	var marches := [[Vector3(5.2, 0.2, -0.95), Vector3(5.2, 3.1, -4.95)]]
	_escalier(marches[0][0], marches[0][1], 1.1, Vector3.RIGHT)
	_solide(Vector3(1.1, 0.2, 5.0), Vector3(5.2, 1.6, -2.95), Vector3(atan2(2.9, 4.0), 0, 0))
	# étages suivants : échelles à crinoline, plus étroites
	for e: Array in [[Vector3(6.1, 3.1, -4.88), 2.9], [Vector3(6.1, 6.0, -4.75), 2.9]]:
		_echelle(e[0], e[1] + 1.0, Vector3(0, 0, 1))
		for j in 3:
			var l := []
			for k in 9: l.append((e[0] as Vector3) + Vector3(0.36 * cos(k * PI / 8), 1.6 + j * 0.75, 0.62 * sin(k * PI / 8)))
			_tube("jaune", l, 0.025, 6)
	for q: Vector3 in [Vector3(6.35, 0.1, -7.3), Vector3(6.35, 0.1, -2.5)]:
		_cyl("titane", q, Vector3(q.x, 8.9 if q.z < -5.0 else 6.0, q.z), 0.09, 10)

func _annexes() -> void:
	# câbles ombilicaux entre la tour et la capsule
	for i in 5: _cable(Vector3(-1.4 + i * 0.7, 9.4 + (i % 2) * 0.7, -3.0), Vector3(-0.9 + i * 0.45, 7.9, Z - 0.6), 0.5 + 0.2 * (i % 3), 0.07 if i % 2 else 0.05, "cable" if i != 2 else "jaune")
	for s: float in [-1.0, 1.0]: _cable(Vector3(s * 3.3, 4.2, -3.2), Vector3(s * 2.6, 2.6, Z - 1.6), 0.7, 0.09)
	# échafaudage à gauche
	var o := Vector3(-9.4, 0, 1.4)
	for ix in 3:
		for iz in 2:
			var p := o + Vector3(ix * 1.5, 0, iz * 1.4)
			_cyl("jaune", p, p + Vector3.UP * 3.7, 0.05, 8)
			_box("fonce", Vector3(0.3, 0.06, 0.3), p + Vector3.UP * 0.03, Vector3.ZERO, 0.01)
			for y: float in [1.7, 3.4]:
				if ix < 2: _cyl("jaune", p + Vector3.UP * y, p + Vector3(1.5, y, 0), 0.04, 6)
				if iz < 1: _cyl("jaune", p + Vector3.UP * y, p + Vector3(0, y, 1.4), 0.04, 6)
				if ix < 2: _cyl("jaune", p + Vector3.UP * (y - 1.6), p + Vector3(1.5, y, 0), 0.028, 6)
	for y: float in [1.75, 3.45]: _box("grille", Vector3(3.1, 0.06, 1.4), o + Vector3(1.5, y, 0.7), Vector3.ZERO, 0.01)
	_solide(Vector3(3.1, 3.5, 1.5), o + Vector3(1.5, 1.75, 0.7))
	_box("titane", Vector3(1.1, 0.8, 0.8), Vector3(-8.0, 0.4, 4.4), Vector3(0, 0.4, 0), 0.08)
	_box("jaune", Vector3(0.8, 0.6, 0.6), Vector3(-9.2, 0.3, 4.6), Vector3(0, -0.2, 0), 0.06)
