extends Node
# Sons du jeu (chargé automatiquement sous le nom « Sfx »).
# Les sons sont fabriqués ici par calcul (bruit filtré, sinus, enveloppes), sauf le fusil d assaut (assets/sons/tir_ar.wav).
#   Sfx.at("ar", position)            son placé dans le monde (s atténue avec la distance)
#   Sfx.ui("hitmarker")               son d interface (sans position)
#   Sfx.attach("fire", noeud)         son en boucle qui suit un nœud (feu, drone…)

const SR := 22050
var lib := {}
var pool: Array[AudioStreamPlayer3D] = []
var pool2: Array[AudioStreamPlayer] = []
var next3 := 0
var next2 := 0
var rng := RandomNumberGenerator.new()
var wind: AudioStreamPlayer

func _ready() -> void:
	rng.seed = 7
	var t0 := Time.get_ticks_msec()
	_make_all()
	print("SFX ", lib.size(), " sons en ", Time.get_ticks_msec() - t0, " ms")
	if OS.get_cmdline_user_args().has("--dumpsfx"):   # test : exporte chaque son en .wav dans out/sons
		DirAccess.make_dir_recursive_absolute("res://out/sons")
		for k in lib: (lib[k] as AudioStreamWAV).save_to_wav("res://out/sons/" + k + ".wav")
	var lim := AudioEffectHardLimiter.new()   # plusieurs tirs en même temps : pas de saturation
	lim.ceiling_db = -0.5
	AudioServer.add_bus_effect(0, lim)
	for i in 40:
		var p := AudioStreamPlayer3D.new()
		p.max_distance = 220.0
		p.attenuation_filter_cutoff_hz = 6000.0
		p.attenuation_filter_db = -12.0
		add_child(p)
		pool.append(p)
	for i in 8:
		var p := AudioStreamPlayer.new()
		add_child(p)
		pool2.append(p)
	# vent martien en fond
	wind = AudioStreamPlayer.new()
	wind.stream = lib["wind"]
	wind.volume_db = -20.0
	add_child(wind)
	wind.play()

# ---------------- lecture

func at(name: String, pos: Vector3, db := 0.0, pitch := 1.0, unit := 8.0) -> void:
	if not lib.has(name): return
	var p := pool[next3]
	next3 = (next3 + 1) % pool.size()
	p.stop()
	p.stream = lib[name]
	p.global_position = pos
	p.volume_db = db
	p.unit_size = unit
	p.pitch_scale = pitch * rng.randf_range(0.94, 1.06)
	p.play()

func ui(name: String, db := 0.0, pitch := 1.0) -> void:
	if not lib.has(name): return
	var p := pool2[next2]
	next2 = (next2 + 1) % pool2.size()
	p.process_mode = Node.PROCESS_MODE_ALWAYS   # les sons d interface jouent aussi pendant la pause (menu)
	p.stream = lib[name]
	p.volume_db = db
	p.pitch_scale = pitch
	p.play()

func attach(name: String, n: Node3D, db := 0.0, unit := 8.0) -> AudioStreamPlayer3D:
	var p := AudioStreamPlayer3D.new()
	p.stream = lib[name]
	p.volume_db = db
	p.unit_size = unit
	p.max_distance = 120.0
	p.autoplay = true
	n.add_child(p)
	return p

# ---------------- outils de synthèse

func _n() -> float:
	return rng.randf_range(-1.0, 1.0)

func _k(fc: float) -> float:   # coefficient d un filtre passe-bas à un pôle
	return 1.0 - exp(-TAU * fc / SR)

func _buf(sec: float) -> PackedFloat32Array:
	var b := PackedFloat32Array()
	b.resize(int(sec * SR))
	return b

func _norm(b: PackedFloat32Array, peak: float) -> PackedFloat32Array:
	var m := 0.0001
	for v in b: m = maxf(m, absf(v))
	for i in b.size(): b[i] *= peak / m
	return b

# fondu de la fin dans le début : boucle sans clic
func _loopify(b: PackedFloat32Array, xf: float) -> PackedFloat32Array:
	var n := int(xf * SR)
	var out := b.slice(0, b.size() - n)
	for i in n:
		var u := float(i) / n
		out[i] = out[i] * u + b[b.size() - n + i] * (1.0 - u)
	return out

func _wav(b: PackedFloat32Array, loop := false) -> AudioStreamWAV:
	var bytes := PackedByteArray()
	bytes.resize(b.size() * 2)
	for i in b.size(): bytes.encode_s16(i * 2, int(clampf(b[i], -1.0, 1.0) * 32767.0))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = SR
	w.stereo = false
	w.data = bytes
	if loop:
		w.loop_mode = AudioStreamWAV.LOOP_FORWARD
		w.loop_begin = 0
		w.loop_end = b.size()
	return w

# coup de feu : claquement (bruit filtré qui s assombrit) + corps grave
func _shot(sec: float, crack: float, f0: float, body: float, cut: float, tail := 0.0) -> PackedFloat32Array:
	var b := _buf(sec)
	var y := 0.0
	var y2 := 0.0
	for i in b.size():
		var t := float(i) / SR
		var n := _n()
		y += _k(cut * exp(-t * 9.0) + 250.0) * (n - y)
		y2 += _k(400.0) * (n - y2)
		var v := y * exp(-t / crack) * 1.4
		v += sin(TAU * f0 * t * (1.0 - 0.4 * t)) * exp(-t / body) * 0.9
		if tail > 0.0: v += y2 * exp(-t / tail) * 0.8   # écho / roulement
		if t < 0.002: v += n * 0.8
		b[i] = v
	return _norm(b, 0.9)

func _make_all() -> void:
	# armes
	lib["pistol"] = _wav(_shot(0.3, 0.025, 160.0, 0.04, 6000.0, 0.08))
	lib["smg"] = _wav(_shot(0.22, 0.018, 190.0, 0.03, 7000.0, 0.05))
	lib["ar"] = load("res://assets/sons/tir_ar.wav")
	lib["mg"] = _wav(_shot(0.36, 0.03, 110.0, 0.05, 4200.0, 0.1))
	lib["pump"] = _wav(_shot(0.6, 0.06, 75.0, 0.1, 3800.0, 0.2))
	lib["sniper"] = _wav(_shot(1.1, 0.04, 90.0, 0.09, 8000.0, 0.4))
	lib["turret"] = _wav(_shot(0.4, 0.035, 95.0, 0.07, 3500.0, 0.12))
	lib["laser"] = _laser()
	lib["beam_charge"] = _beam_charge()
	lib["beam_fire"] = _beam_fire()
	lib["reload"] = _reload()
	lib["sword"] = _sword()
	# impacts
	lib["hit_metal"] = _ping([2400.0, 3700.0, 5100.0], 0.03, 0.14, 0.5)
	lib["hit_dirt"] = _thud(900.0, 0.04, 0.0, 0.15)
	lib["hitmarker"] = _ping([2600.0, 1800.0], 0.018, 0.07, 0.0)
	lib["bounce"] = _ping([1900.0, 2700.0, 4300.0], 0.04, 0.15, 0.2)
	lib["shield_hit"] = _zap(1500.0, 1100.0, 60.0, 0.06, 0.24)
	lib["dome_hit"] = _zap(900.0, 700.0, 40.0, 0.1, 0.4)
	lib["dome_break"] = _shatter()
	lib["death"] = _death()
	# explosions, météorites
	lib["explosion"] = _explosion()
	lib["meteor"] = _meteor()
	lib["alarm"] = _alarm()
	# perso
	lib["jump"] = _jump()
	lib["land"] = _thud(450.0, 0.04, 70.0, 0.22)
	lib["step"] = _step()
	lib["build"] = _build()
	# sas
	lib["door"] = _door()
	lib["beep"] = _beep()
	# boucles
	lib["fire"] = _fire_loop()
	lib["drone"] = _drone_loop()
	lib["wind"] = _wind_loop()
	lib["jet"] = _jet_loop()
	lib["rocket"] = _rocket_loop()

# ---------------- sons

func _laser() -> AudioStreamWAV:
	var b := _buf(0.2)
	var ph := 0.0
	for i in b.size():
		var t := float(i) / SR
		var f := 1500.0 * exp(-t * 16.0) + 240.0
		ph += TAU * f / SR
		b[i] = (sin(ph) * 0.6 + signf(sin(ph)) * 0.25 + _n() * 0.1) * exp(-t / 0.07)
	return _wav(_norm(b, 0.7))

# gros laser : charge qui monte (grondement + sifflement grave qui accélère)
func _beam_charge() -> AudioStreamWAV:
	var b := _buf(0.75)
	var ph := 0.0
	var ph2 := 0.0
	var lo := 0.0
	for i in b.size():
		var t := float(i) / SR
		var u := t / 0.75
		var f := 45.0 + 110.0 * u * u
		ph += TAU * f / SR
		ph2 += TAU * (f * 4.02 + 40.0 * u) / SR
		lo += _k(120.0) * (_n() - lo)
		var saw := fmod(ph / TAU, 1.0) * 2.0 - 1.0
		var v := saw * 0.55 + sin(ph) * 0.6 + sin(ph2) * 0.18 * u + lo * 4.0 * u
		var env := u * u * (1.0 if u < 0.92 else (1.0 - u) / 0.08 * 0.6 + 0.4)
		b[i] = tanh(v * 1.6) * env
	return _wav(_norm(b, 0.85))

# gros laser : déflagration grave puis bourdonnement lourd et saturé qui tient pendant le rayon (~1 s)
func _beam_fire() -> AudioStreamWAV:
	var sec := 1.25
	var b := _buf(sec)
	var ph := 0.0
	var ph2 := 0.0
	var ph3 := 0.0
	var lo := 0.0
	var mid := 0.0
	for i in b.size():
		var t := float(i) / SR
		var n := _n()
		lo += _k(90.0) * (n - lo)
		mid += _k(900.0 * exp(-t * 5.0) + 150.0) * (n - mid)
		# sous-grave qui plonge (impact)
		var fsub := 38.0 + 90.0 * exp(-t * 9.0)
		ph += TAU * fsub / SR
		# bourdonnement : deux scies légèrement désaccordées + vibrato
		var fb := 62.0 + 4.0 * sin(TAU * 7.0 * t)
		ph2 += TAU * fb / SR
		ph3 += TAU * fb * 1.012 / SR
		var saw := (fmod(ph2 / TAU, 1.0) * 2.0 - 1.0) + (fmod(ph3 / TAU, 1.0) * 2.0 - 1.0)
		var hold := 1.0 if t < 0.95 else maxf(0.0, 1.0 - (t - 0.95) / 0.3)
		var v := sin(ph) * 1.4 * exp(-t * 3.0)               # coup grave
		v += saw * 0.45 * hold * minf(1.0, t / 0.03)         # bourdon
		v += sin(ph2 * 0.5) * 0.5 * hold                     # octave en dessous
		v += lo * 5.0 * (0.4 + 0.6 * exp(-t * 4.0)) * hold   # grondement
		v += mid * 2.2 * exp(-t * 7.0)                       # souffle de départ
		if t < 0.004: v += n * 0.9                            # claquement
		v *= 0.85 + 0.15 * sin(TAU * 31.0 * t)               # crépitement d énergie
		b[i] = tanh(v * 1.3)
	return _wav(_norm(b, 0.95))

func _click(b: PackedFloat32Array, at: float, f: float, amp: float) -> void:
	var s := int(at * SR)
	for i in int(0.04 * SR):
		if s + i >= b.size(): break
		var t := float(i) / SR
		b[s + i] += (sin(TAU * f * t) * 0.7 + _n() * (0.6 if t < 0.004 else 0.0)) * exp(-t / 0.012) * amp

func _reload() -> AudioStreamWAV:
	var b := _buf(0.55)
	var y := 0.0
	for i in b.size():
		var t := float(i) / SR
		y += _k(1500.0) * (_n() - y)
		if t > 0.1 and t < 0.28: b[i] = y * 0.25 * sin(PI * (t - 0.1) / 0.18)   # glissement
	_click(b, 0.05, 3200.0, 1.0)
	_click(b, 0.33, 2600.0, 1.2)
	_click(b, 0.37, 4100.0, 0.6)
	return _wav(_norm(b, 0.6))

func _sword() -> AudioStreamWAV:
	var b := _buf(0.3)
	var lo := 0.0
	var hi := 0.0
	for i in b.size():
		var t := float(i) / SR
		var n := _n()
		hi += _k(500.0 + 3000.0 * t / 0.3) * (n - hi)
		lo += _k(250.0) * (n - lo)
		b[i] = (hi - lo) * sin(PI * t / 0.3)
	return _wav(_norm(b, 0.55))

func _ping(fs: Array, dec: float, sec: float, noise: float) -> AudioStreamWAV:
	var b := _buf(sec)
	for i in b.size():
		var t := float(i) / SR
		var v := 0.0
		for k in fs.size(): v += sin(TAU * float(fs[k]) * t) * exp(-t / (dec / (1.0 + k * 0.4)))
		if t < 0.005: v += _n() * noise * 2.0
		b[i] = v
	return _wav(_norm(b, 0.6))

func _thud(cut: float, dec: float, f0: float, sec: float) -> AudioStreamWAV:
	var b := _buf(sec)
	var y := 0.0
	for i in b.size():
		var t := float(i) / SR
		y += _k(cut) * (_n() - y)
		b[i] = y * 2.0 * exp(-t / dec) + (sin(TAU * f0 * t) * exp(-t / (dec * 1.6)) if f0 > 0 else 0.0)
	return _wav(_norm(b, 0.6))

func _zap(f0: float, f1: float, trem: float, dec: float, sec: float) -> AudioStreamWAV:
	var b := _buf(sec)
	var ph := 0.0
	var y := 0.0
	for i in b.size():
		var t := float(i) / SR
		ph += TAU * lerpf(f0, f1, minf(1.0, t / sec)) / SR
		var n := _n()
		y += _k(3000.0) * (n - y)
		b[i] = (sin(ph) * 0.7 + sin(ph * 2.01) * 0.25 + (n - y) * 0.25) * (0.6 + 0.4 * sin(TAU * trem * t)) * exp(-t / dec)
	return _wav(_norm(b, 0.6))

func _shatter() -> AudioStreamWAV:
	var b := _buf(1.3)
	for k in 30:
		var st := int(rng.randf_range(0.0, 0.45) * SR)
		var f := rng.randf_range(1800.0, 5200.0)
		var dc := rng.randf_range(0.04, 0.2)
		var a := rng.randf_range(0.3, 1.0)
		for i in int(dc * 5.0 * SR):
			if st + i >= b.size(): break
			var t := float(i) / SR
			b[st + i] += sin(TAU * f * t) * exp(-t / dc) * a
	var y := 0.0
	for i in b.size():
		var t := float(i) / SR
		y += _k(2500.0) * (_n() - y)
		b[i] += y * 2.5 * exp(-t / 0.25) + sin(TAU * (200.0 * exp(-t * 3.0) + 50.0) * t) * exp(-t / 0.35) * 1.5
	return _wav(_norm(b, 0.7))

func _death() -> AudioStreamWAV:
	var b := _buf(1.1)
	var ph := 0.0
	var y := 0.0
	for i in b.size():
		var t := float(i) / SR
		ph += TAU * (380.0 * exp(-t * 2.4) + 38.0) / SR
		var saw := fmod(ph / TAU, 1.0) * 2.0 - 1.0
		y += _k(1200.0) * (_n() - y)
		b[i] = saw * 0.5 * (1.0 - t / 1.1) + y * 2.0 * exp(-t / 0.06)
	return _wav(_norm(b, 0.6))

func _explosion() -> AudioStreamWAV:
	var b := _buf(2.6)
	var y := 0.0
	var y2 := 0.0
	for i in b.size():
		var t := float(i) / SR
		var n := _n()
		y += _k(1600.0 * exp(-t * 2.5) + 120.0) * (n - y)
		y2 += _k(90.0) * (n - y2)
		var env := minf(1.0, t / 0.004) * exp(-t / 0.7)
		var v := y * env * 1.6 + y2 * 6.0 * exp(-t / 1.0)
		v += sin(TAU * (75.0 * exp(-t * 1.5) + 30.0) * t) * exp(-t / 0.45) * 0.9
		if t > 0.15 and rng.randf() < 0.0015: v += _n() * 0.6 * exp(-t / 0.8)   # crépitements
		b[i] = v
	return _wav(_norm(b, 0.95))

func _meteor() -> AudioStreamWAV:
	var b := _buf(1.6)
	var y := 0.0
	var ph := 0.0
	for i in b.size():
		var t := float(i) / SR
		var u := minf(1.0, t / 1.4)
		y += _k(300.0 + 2200.0 * u) * (_n() - y)
		ph += TAU * (1300.0 - 800.0 * u) / SR
		b[i] = (y * 2.0 + sin(ph) * 0.15) * u * u * (1.0 - smoothstep(1.4, 1.6, t))
	return _wav(_norm(b, 0.8))

func _alarm() -> AudioStreamWAV:
	var b := _buf(1.3)
	for i in b.size():
		var t := float(i) / SR
		var k := int(t / 0.22)
		if fmod(t, 0.22) > 0.16 or k > 5: continue
		var f := 760.0 if k % 2 == 0 else 560.0
		b[i] = signf(sin(TAU * f * t)) * 0.35 + sin(TAU * f * t) * 0.4
	return _wav(_norm(b, 0.45))

func _jump() -> AudioStreamWAV:
	var b := _buf(0.5)
	var lo := 0.0
	var hi := 0.0
	for i in b.size():
		var t := float(i) / SR
		var n := _n()
		hi += _k(1800.0) * (n - hi)
		lo += _k(250.0) * (n - lo)
		b[i] = ((hi - lo) * 1.2 + sin(TAU * 80.0 * t) * 0.3) * minf(1.0, t / 0.03) * exp(-t / 0.15)
	return _wav(_norm(b, 0.55))

func _step() -> AudioStreamWAV:
	var b := _buf(0.12)
	var y := 0.0
	for i in b.size():
		var t := float(i) / SR
		y += _k(600.0) * (_n() - y)
		b[i] = y * 2.0 * exp(-t / 0.02) + sin(TAU * 110.0 * t) * exp(-t / 0.03) * 0.6 + sin(TAU * 900.0 * t) * exp(-t / 0.01) * 0.15
	return _wav(_norm(b, 0.4))

func _build() -> AudioStreamWAV:
	var b := _buf(0.3)
	var y := 0.0
	for i in b.size():
		var t := float(i) / SR
		y += _k(1200.0) * (_n() - y)
		b[i] = sin(TAU * 160.0 * t) * exp(-t / 0.07) + y * 1.5 * exp(-t / 0.03) + sin(TAU * 620.0 * t) * exp(-t / 0.02) * 0.4
	return _wav(_norm(b, 0.6))

# porte pneumatique : souffle « chhh » qui monte et accélère pendant la course (0,9 s), puis coupure nette
# à la butée avec un petit choc sourd
func _door() -> AudioStreamWAV:
	var run := 0.9
	var b := _buf(run + 0.12)
	var lo := 0.0
	var hi := 0.0
	var bd := 0.0
	for i in b.size():
		var t := float(i) / SR
		var n := _n()
		var v := 0.0
		if t < run:
			var u := t / run
			# souffle : bruit passe-bande dont l aigu monte (le « ch » devient plus sifflant en accélérant)
			hi += _k(1800.0 + 4200.0 * u * u) * (n - hi)
			lo += _k(700.0 + 900.0 * u) * (n - lo)
			bd = hi - lo
			var env := pow(u, 1.6) * 0.85 + 0.15 * smoothstep(0.0, 0.05, t)
			env *= 1.0 - smoothstep(run - 0.006, run, t)     # coupure brusque
			v = bd * 3.2 * env * (0.92 + 0.08 * sin(TAU * 37.0 * t))
		else:
			# butée : choc sourd très court
			var tt := t - run
			v = sin(TAU * 70.0 * tt) * exp(-tt / 0.025) * 0.55 + n * exp(-tt / 0.004) * 0.25
		b[i] = v
	return _wav(_norm(b, 0.75))

func _beep() -> AudioStreamWAV:
	var b := _buf(0.24)
	for i in b.size():
		var t := float(i) / SR
		var f := 880.0 if t < 0.11 else 1320.0
		var e := 0.0 if absf(t - 0.115) < 0.01 else 1.0
		b[i] = (sin(TAU * f * t) * 0.8 + signf(sin(TAU * f * t)) * 0.1) * e * (1.0 - t / 0.26)
	return _wav(_norm(b, 0.4))

func _fire_loop() -> AudioStreamWAV:
	var b := _buf(3.2)
	var y := 0.0
	for i in b.size():
		y += _k(450.0) * (_n() - y)
		b[i] = y * 1.2
	for k in 110:   # crépitements
		var st := rng.randi_range(0, b.size() - 400)
		var a := rng.randf_range(0.2, 0.9)
		for i in rng.randi_range(40, 300):
			var t := float(i) / SR
			b[st + i] += _n() * a * exp(-t / 0.002)
	return _wav(_loopify(_norm(b, 0.6), 0.2), true)

func _drone_loop() -> AudioStreamWAV:
	var b := _buf(1.0)
	for i in b.size():
		var t := float(i) / SR
		var v := sin(TAU * 120.0 * t) * 0.5 + sin(TAU * 240.0 * t) * 0.3 + sin(TAU * 361.0 * t) * 0.12
		b[i] = v * (0.8 + 0.2 * sin(TAU * 6.0 * t))
	return _wav(_norm(b, 0.5), true)

# grondement des moteurs de la fusée (boucle)
func _rocket_loop() -> AudioStreamWAV:
	var b := _buf(3.0)
	var lo := 0.0
	var mid := 0.0
	var y := 0.0
	for i in b.size():
		var n := _n()
		lo += _k(60.0) * (n - lo)
		mid += _k(700.0) * (n - mid)
		y += _k(180.0) * (n - y)
		var crackle := _n() * 0.6 if rng.randf() < 0.004 else 0.0
		b[i] = lo * 9.0 + y * 2.5 + (mid - y) * 0.6 + crackle
	return _wav(_loopify(_norm(b, 0.8), 0.3), true)

func _jet_loop() -> AudioStreamWAV:
	var b := _buf(2.0)
	var lo := 0.0
	var hi := 0.0
	var y := 0.0
	for i in b.size():
		var t := float(i) / SR
		var n := _n()
		hi += _k(2600.0) * (n - hi)
		lo += _k(400.0) * (n - lo)
		y += _k(90.0) * (n - y)
		b[i] = (hi - lo) * (0.85 + 0.15 * sin(TAU * 23.0 * t)) + y * 3.0
	return _wav(_loopify(_norm(b, 0.6), 0.2), true)

func _wind_loop() -> AudioStreamWAV:
	var b := _buf(8.5)
	var y := 0.0
	var y2 := 0.0
	for i in b.size():
		var t := float(i) / SR
		var n := _n()
		y += _k(380.0) * (n - y)
		y2 += _k(120.0) * (n - y2)
		b[i] = (y * 1.5 + y2 * 3.0) * (0.55 + 0.3 * sin(TAU * t / 8.0) + 0.15 * sin(TAU * t * 3.0 / 8.0))
	return _wav(_loopify(_norm(b, 0.7), 0.5), true)
