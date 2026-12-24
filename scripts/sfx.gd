extends Node
# Sons du jeu (chargé automatiquement sous le nom « Sfx »).
# Les fichiers de assets/sons sont fabriqués par assets/sons/source/sons.py (couches graves + corps + claquement + écho).
# nom.wav = un seul son ; nom_1.wav, nom_2.wav… = variantes tirées au hasard, pour ne jamais entendre deux fois le même coup.
#   Sfx.at("ar", position)            son placé dans le monde (s atténue avec la distance)
#   Sfx.ui("hitmarker")               son d interface (sans position)
#   Sfx.attach("fire", noeud)         son en boucle qui suit un nœud (feu, drone…)

const NOMS := ["pistol", "smg", "ar", "mg", "pump", "sniper", "turret", "laser", "beam_charge", "beam_fire", "reload",
	"hit_metal", "hit_dirt", "hitmarker", "bounce", "shield_hit", "dome_hit", "dome_break", "death",
	"explosion", "meteor", "alarm", "jump", "land", "step", "build", "ecran", "ecran_fin", "choc", "reussite", "door",
	"clic", "valide", "refus", "signal", "battement", "prise", "soin", "propulseur", "amarrage", "jet_gaz", "jet_vanne", "musique_fin", "musique_calme", "musique_combat", "canon_vol", "missile", "canon_rouge", "coup_vol", "croiseur_eclate", "croiseur_joint", "croiseur_charge", "croiseur_moteur", "rayon", "rayon_fond",
	"fire", "drone", "rover_sifflement", "rover_effort", "rover_roulement", "borne", "jet", "rocket", "wind", "lune", "loin_leger", "loin_lourd", "loin_explosion"]
# de loin, le claquement disparaît et il ne reste que le roulement renvoyé par le relief
const LOIN := {"pistol": "loin_leger", "smg": "loin_leger", "ar": "loin_leger", "laser": "loin_leger",
	"mg": "loin_lourd", "pump": "loin_lourd", "sniper": "loin_lourd", "turret": "loin_lourd", "beam_fire": "loin_lourd",
	"canon_rouge": "loin_lourd", "explosion": "loin_explosion", "dome_break": "loin_explosion"}
const PRES := 30.0      # distance (m) où le son lointain commence à prendre le relais
const TRES_LOIN := 130.0

var lib := {}           # nom -> liste de variantes
var last := {}          # nom -> dernière variante jouée
var pool: Array[AudioStreamPlayer3D] = []
var pool2: Array[AudioStreamPlayer] = []
var next3 := 0
var next2 := 0
var rng := RandomNumberGenerator.new()
var wind: AudioStreamPlayer

func _ready() -> void:
	rng.randomize()
	for n: String in NOMS:
		var l: Array[AudioStream] = []
		if ResourceLoader.exists("res://assets/sons/%s.wav" % n): l.append(load("res://assets/sons/%s.wav" % n))
		var k := 1
		while ResourceLoader.exists("res://assets/sons/%s_%d.wav" % [n, k]):
			l.append(load("res://assets/sons/%s_%d.wav" % [n, k]))
			k += 1
		if l.is_empty(): push_warning("son manquant : " + n)
		else: lib[n] = l
	_mixage()
	for i in 56:
		var p := AudioStreamPlayer3D.new()
		p.bus = "Sons"
		p.attenuation_filter_cutoff_hz = 3500.0   # plus c est loin, plus c est sourd
		p.attenuation_filter_db = -20.0
		add_child(p)
		pool.append(p)
	for i in 8:
		var p := AudioStreamPlayer.new()
		p.bus = "Interface"
		add_child(p)
		pool2.append(p)
	# fond : vent sur Mars ; sur la Lune (pas d air), une nappe grave et lointaine
	wind = AudioStreamPlayer.new()
	wind.stream = _pick("lune" if Settings.planet == 1 else "wind")
	wind.volume_db = -22.0 if Settings.planet == 1 else -18.0
	wind.bus = "Ambiance"
	add_child(wind)
	wind.play()

# ---------------- mixage
# Sons (tirs, explosions, pas) : compressés ensemble, ils se soudent au lieu de s empiler.
# Ambiance (boucles : feu, moteurs, vent) : s efface un instant derrière les gros coups, qui paraissent ainsi plus puissants.

func _bus(nom: String) -> int:
	var i := AudioServer.bus_count
	AudioServer.add_bus(i)
	AudioServer.set_bus_name(i, nom)
	AudioServer.set_bus_send(i, "Master")
	return i

func _mixage() -> void:
	var sons := _bus("Sons")
	var amb := _bus("Ambiance")
	_bus("Interface")
	var c := AudioEffectCompressor.new()
	c.threshold = -6.0
	c.ratio = 2.0
	c.attack_us = 2000.0      # laisse passer le claquement avant de serrer
	c.release_ms = 180.0
	c.gain = 1.0
	AudioServer.add_bus_effect(sons, c)
	var d := AudioEffectCompressor.new()
	d.sidechain = "Sons"
	d.threshold = -10.0
	d.ratio = 2.5
	d.attack_us = 2000.0
	d.release_ms = 350.0
	AudioServer.add_bus_effect(amb, d)
	var lim := AudioEffectHardLimiter.new()   # plusieurs tirs en même temps : pas de saturation
	lim.ceiling_db = -0.5
	AudioServer.add_bus_effect(0, lim)

# ---------------- lecture

func _pick(name: String) -> AudioStream:   # une variante au hasard, jamais deux fois de suite la même
	var l: Array = lib[name]
	if l.size() == 1: return l[0]
	var i := rng.randi_range(0, l.size() - 2)
	if i >= int(last.get(name, l.size())): i += 1
	last[name] = i
	return l[i]

func _voix() -> AudioStreamPlayer3D:       # une voix libre, sinon la plus ancienne : les queues d explosion ne sont pas coupées
	for k in pool.size():
		var p := pool[(next3 + k) % pool.size()]
		if not p.playing:
			next3 = (next3 + k + 1) % pool.size()
			return p
	var q := pool[next3]
	next3 = (next3 + 1) % pool.size()
	q.stop()
	return q

func _joue(name: String, pos: Vector3, db: float, pitch: float, unit: float, portee: float) -> void:
	var p := _voix()
	p.stream = _pick(name)
	p.global_position = pos
	p.volume_db = db
	p.unit_size = unit
	p.max_distance = portee
	p.pitch_scale = pitch
	p.play()

func at(name: String, pos: Vector3, db := 0.0, pitch := 1.0, unit := 8.0) -> void:
	if not lib.has(name): return
	var portee := maxf(220.0, unit * 12.0)
	var cam := get_viewport().get_camera_3d()
	var d := cam.global_position.distance_to(pos) if cam else 0.0
	var pi := pitch * rng.randf_range(0.93, 1.02)
	var f := 0.0
	if LOIN.has(name):
		f = smoothstep(PRES, TRES_LOIN, d)
		if f > 0.02 and d < 600.0: _joue(LOIN[name], pos, db + linear_to_db(f), clampf(pi, 0.7, 1.2), unit * 2.5, 600.0)
	if d < portee and f < 0.99: _joue(name, pos, db + linear_to_db(1.0 - 0.8 * f), pi, unit, portee)

func ui(name: String, db := 0.0, pitch := 1.0) -> void:
	if not lib.has(name): return
	var p := pool2[next2]
	next2 = (next2 + 1) % pool2.size()
	p.process_mode = Node.PROCESS_MODE_ALWAYS   # les sons d interface jouent aussi pendant la pause (menu)
	p.stream = _pick(name)
	p.volume_db = db
	p.pitch_scale = pitch
	p.play()

func attach(name: String, n: Node3D, db := 0.0, unit := 8.0) -> AudioStreamPlayer3D:
	var p := AudioStreamPlayer3D.new()
	p.stream = _pick(name)
	p.bus = "Ambiance"
	p.volume_db = db
	p.unit_size = unit
	p.max_distance = 120.0
	p.attenuation_filter_cutoff_hz = 3500.0
	p.attenuation_filter_db = -20.0
	p.autoplay = true
	n.add_child(p)
	return p
