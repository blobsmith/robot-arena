class_name HoloCode
extends Node3D
# Hologramme projeté au-dessus du rover : montre le code du coffre, lisible de loin et tourné vers le joueur.
# Code caché tant que le joueur est loin ; reveler() arrête les chiffres un par un. L origine est le projecteur.

const L := 3.8            # largeur du panneau (m)
const PX := Vector2i(680, 310)
const HAUT := 1.82        # centre du panneau au-dessus du projecteur

var code := "----"
var montre := false       # code dévoilé
var allume := true
var _t := 0.0
var _ouv := 0.0
var _vp: SubViewport
var _img: _Image
var _mat: ShaderMaterial
var _fx: ShaderMaterial
var _panneau: MeshInstance3D
var _faisceau: MeshInstance3D
var _lum: OmniLight3D

class _Image extends Control:
	var h: HoloCode
	func _draw() -> void:
		var R := Rect2(Vector2(6, 6), Vector2(PX) - Vector2(12, 12))
		var col := Ui.GLACE
		Ui.plaque(self, R, Color(0.02, 0.07, 0.11, 0.80), 30.0)
		Ui.cadre(self, R, col, 4.0, 30.0)
		var fini := h.montre and h._t > 1.3
		Ui.txt(self, Vector2(PX.x / 2.0, 76), "Code du coffre", 62, Ui.CLAIR, 0, true)
		for i in 4:
			var r := Rect2(32 + i * 156, 98, 148, 186)
			var fixe := h.montre and h._t > 0.4 + i * 0.3
			Ui.plaque(self, r, Color(col, 0.30 if fixe else 0.12), 16.0)
			if fixe: Ui.cadre(self, r, Ui.CLAIR if fini else col, 3.0, 16.0)
			if fixe: Ui.txt(self, Vector2(r.get_center().x, r.position.y + 157), h.code[i], 182, Color.WHITE, 0, true)
			elif h.montre: Ui.txt(self, Vector2(r.get_center().x, r.position.y + 157), str(randi() % 10), 182, Color(col, 0.55), 0, true)
			else: draw_rect(Rect2(r.get_center() - Vector2(32, 9), Vector2(64, 18)), Color(col, 0.8))

func _ready() -> void:
	_vp = SubViewport.new()
	_vp.size = PX
	_vp.transparent_bg = true
	_vp.disable_3d = true
	_vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	add_child(_vp)
	_img = _Image.new()
	_img.h = self
	_img.size = PX
	_vp.add_child(_img)
	_mat = ShaderMaterial.new()
	_mat.shader = load("res://shaders/holo_code.gdshader")
	_mat.set_shader_parameter("image", _vp.get_texture())
	_mat.set_shader_parameter("demi_h", L * PX.y / PX.x / 2.0)
	_panneau = MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(L, L * PX.y / PX.x)
	_panneau.mesh = q
	_panneau.material_override = _mat
	_panneau.position.y = HAUT
	_panneau.extra_cull_margin = 6.0
	_panneau.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_panneau)
	# projecteur : socle sombre, lentille lumineuse
	var sombre := StandardMaterial3D.new()
	sombre.albedo_color = Color("26282c")
	sombre.metallic = 0.7
	sombre.roughness = 0.45
	var vif := StandardMaterial3D.new()
	vif.albedo_color = Ui.GLACE
	vif.emission_enabled = true
	vif.emission = Ui.GLACE
	vif.emission_energy_multiplier = 2.5
	for e: Array in [[0.40, 0.46, 0.12, 0.06, sombre], [0.30, 0.34, 0.08, 0.15, sombre], [0.22, 0.22, 0.03, 0.20, vif]]:
		var m := MeshInstance3D.new()
		var c := CylinderMesh.new()
		c.top_radius = e[0]
		c.bottom_radius = e[1]
		c.height = e[2]
		c.radial_segments = 24
		m.mesh = c
		m.position.y = e[3]
		m.material_override = e[4]
		add_child(m)
	_fx = ShaderMaterial.new()
	_fx.shader = load("res://shaders/holo_faisceau.gdshader")
	_faisceau = MeshInstance3D.new()
	var cone := CylinderMesh.new()
	cone.bottom_radius = 0.2
	cone.top_radius = 1.25
	cone.height = 0.75
	cone.cap_top = false
	cone.cap_bottom = false
	cone.radial_segments = 40
	_faisceau.mesh = cone
	_faisceau.position.y = 0.21 + 0.375
	_faisceau.material_override = _fx
	_faisceau.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_faisceau)
	_lum = OmniLight3D.new()
	_lum.light_color = Ui.GLACE
	_lum.omni_range = 5.0
	_lum.position.y = 0.9
	add_child(_lum)

func set_code(c: String) -> void:
	code = c
	_refaire()

func reveler() -> void:
	if montre: return
	montre = true
	_t = 0.0

func _refaire() -> void:
	if _img == null: return
	_img.queue_redraw()
	_vp.render_target_update_mode = SubViewport.UPDATE_ONCE

# l image n est redessinée que pendant le défilement des chiffres
func _process(dt: float) -> void:
	if montre and _t < 1.6:
		for i in 4:
			if _t <= 0.4 + i * 0.3 and _t + dt > 0.4 + i * 0.3: Sfx.ui("beep", -14.0, 1.2 + i * 0.15)
		_t += dt
		_refaire()
	_ouv = move_toward(_ouv, 1.0 if allume else 0.0, dt * 3.0)
	var k := smoothstep(0.0, 1.0, _ouv)
	_panneau.visible = k > 0.0
	_faisceau.visible = k > 0.0
	_mat.set_shader_parameter("ouverture", k)
	_fx.set_shader_parameter("force", k * (0.95 + 0.05 * sin(Time.get_ticks_msec() * 0.013)))
	_lum.light_energy = 0.9 * k
