class_name SignalPerdu
extends CanvasLayer
# Bord de la carte sans mur : loin du terrain, la liaison du robot faiblit. L image grésille de plus en plus, puis « signal
# perdu » : il reste DELAI secondes pour revenir, sinon le robot s éteint. Même règle pour tous (en ligne, l hôte décide).

const DEBUT := 172.0         # premiers grésillements (distance au centre, en x ou en z)
const DELAI := 6.0

var player: Player
var hud: CanvasLayer
var restes := {}             # combattant hors de portée -> secondes restantes
var force := 0.0
var _fond: ColorRect
var _txt: Control
var _son: AudioStreamPlayer
var _bip := 0

static func loin(p: Vector3) -> float: return maxf(absf(p.x), absf(p.z))

func _init(p: Player, h: CanvasLayer) -> void:
	player = p
	hud = h

func _ready() -> void:
	_fond = ColorRect.new()
	_fond.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_fond.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/signal.gdshader")
	_fond.material = m
	add_child(_fond)
	_txt = Control.new()
	_txt.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_txt.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_txt.draw.connect(_dessine)
	add_child(_txt)
	visible = false
	_son = AudioStreamPlayer.new()
	_son.stream = _friture()
	_son.bus = "Interface"
	add_child(_son)

# friture radio : souffle irrégulier et craquements, en boucle
static func _friture() -> AudioStreamWAV:
	var n := 22050 * 2
	var d := PackedByteArray()
	d.resize(n * 2)
	var rng := RandomNumberGenerator.new()
	rng.seed = 4
	var niv := 0.5
	var bas := 0.0
	var crac := 0.0
	for i in n:
		if i % 900 == 0: niv = rng.randf_range(0.25, 0.8)
		if rng.randf() < 0.0007: crac = 1.0
		crac *= 0.985
		var b := rng.randf_range(-1.0, 1.0)
		bas = lerpf(bas, b, 0.35)
		d.encode_s16(i * 2, int(clampf(bas * 0.55 * niv + b * crac * 0.7, -1.0, 1.0) * 20000.0))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = 22050
	w.data = d
	w.loop_mode = AudioStreamWAV.LOOP_FORWARD
	w.loop_end = n
	return w

func _physics_process(dt: float) -> void:
	for n in get_tree().get_nodes_in_group("fighters"):
		var f := n as Fighter
		if not f.alive or f.dummy or loin(f.global_position) < Mars.LIMITE:
			restes.erase(f)
			continue
		restes[f] = float(restes.get(f, DELAI)) - dt
		if restes[f] > 0.0: continue
		restes.erase(f)
		if Net.client(): continue
		f.sh = 0
		f.last_cause = "signal"
		f.damage(99999, null, false)

func _process(dt: float) -> void:
	var but := 0.0
	if player.alive:
		but = clampf((loin(player.global_position) - DEBUT) / (Mars.LIMITE - DEBUT), 0.0, 1.0)
		if restes.has(player): but = 1.0 + 0.9 * (1.0 - restes[player] / DELAI)
	force = move_toward(force, but, dt * 2.5)
	visible = force > 0.01 and hud.visible
	if visible:
		(_fond.material as ShaderMaterial).set_shader_parameter("force", force)
		_txt.queue_redraw()
	if visible and not _son.playing: _son.play(randf() * 1.5)
	elif not visible and _son.playing: _son.stop()
	_son.volume_db = linear_to_db(clampf(force * force * 0.35, 0.001, 0.6))
	var s := ceili(restes[player]) if restes.has(player) else 0
	if s != _bip and s > 0: Sfx.ui("alarm" if s <= 3 else "battement", -6.0, 1.0)
	_bip = s

func _dessine() -> void:
	var S := _txt.size
	var c := Vector2(S.x / 2.0, S.y * 0.30)
	if restes.has(player):
		var r := Rect2(c.x - 270, c.y - 78, 540, 186)
		Ui.plaque(_txt, r, Color(Ui.ENCRE, 0.8), 16.0)
		Ui.cadre(_txt, r, Ui.ROUGE, 2.0, 16.0)
		Ui.txt(_txt, c + Vector2(0, -20), "Signal perdu", 58, Ui.ROUGE, 0, true)
		Ui.txt(_txt, c + Vector2(0, 22), "Reviens vers le centre ou ton robot s'éteint", 21, Ui.CLAIR, 0)
		Ui.txt(_txt, c + Vector2(-34, 84), str(ceili(restes[player])), 54, Ui.CLAIR, 0, true)
		_retour(c + Vector2(34, 66))
	elif force > 0.12:
		Ui.txt(_txt, c, "Signal faible", 34, Ui.ORANGE, 0, true, true)
		Ui.txt(_txt, c + Vector2(0, 32), "%d %%" % roundi((1.0 - clampf(force, 0.0, 1.0)) * 100.0), 22, Ui.CLAIR, 0, false, true)

# flèche vers le centre de la carte
func _retour(p: Vector2) -> void:
	var cam := _txt.get_viewport().get_camera_3d()
	if cam == null: return
	var d := cam.global_basis.inverse() * (Vector3(0, player.global_position.y, 0) - player.global_position)
	Ui.fleche(_txt, p, Vector2(d.x, d.z).normalized(), 24.0, Ui.CLAIR)
