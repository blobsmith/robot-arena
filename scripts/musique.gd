class_name Musique
extends Node
# Musique discrète des parties : une nappe toujours là, et un pouls grave qui monte seulement quand le joueur se bat.
# Les deux couches avancent ensemble (fabriquées par assets/sons/source/ambiance.py). Le bus « Ambiance » les baisse derrière les tirs.
# Le jeu en pause (menus) la met en pause aussi.

const CALME := -5.0        # volume de la nappe (dB)
const COMBAT := -4.0       # volume du pouls en plein combat
const TIENT := 6.0         # secondes de combat après le dernier tir donné ou reçu

var joueur: Player
var force := 0.0           # 0 : calme, 1 : combat
var _reste := 0.0
var _flux := AudioStreamSynchronized.new()
var _lect := AudioStreamPlayer.new()
var _fini := false
var _slot := -1
var _mag := -1

func _init(p: Player) -> void:
	joueur = p

func _ready() -> void:
	add_to_group("musique")
	_flux.stream_count = 2
	_flux.set_sync_stream(0, Sfx.lib["musique_calme"][0])
	_flux.set_sync_stream(1, Sfx.lib["musique_combat"][0])
	_flux.set_sync_stream_volume(0, CALME)
	_flux.set_sync_stream_volume(1, -60.0)
	_lect.stream = _flux
	_lect.bus = "Ambiance"
	_lect.volume_db = -40.0
	add_child(_lect)
	_lect.play()
	create_tween().tween_property(_lect, "volume_db", 0.0, 5.0)

func _process(dt: float) -> void:
	if _fini or not is_instance_valid(joueur): return
	var it = joueur.cur_item()
	var m: int = it.mag if it is Dictionary and it.has("mag") else -1
	var tire := joueur.slot == _slot and m < _mag      # une balle de moins dans la même arme
	_slot = joueur.slot
	_mag = m
	if joueur.alive and (tire or joueur.hurt_t > 0.0): _reste = TIENT
	else: _reste = maxf(_reste - dt, 0.0)
	force = move_toward(force, 1.0 if _reste > 0.0 else 0.0, dt / (2.0 if _reste > 0.0 else 6.0))
	_flux.set_sync_stream_volume(1, COMBAT + linear_to_db(maxf(force, 0.002)))

func couper(s: float) -> void:
	if _fini: return
	_fini = true
	var tw := create_tween()
	tw.tween_property(_lect, "volume_db", -60.0, s)
	tw.tween_callback(_lect.stop)
