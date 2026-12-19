class_name Cold
extends Node3D
# La nuit martienne et les météorites (remplace la « zone qui rétrécit ») :
#  - le jour, puis le coucher de soleil (bleu, comme sur Mars) et la nuit ; les robots allument leurs phares
#  - dès que le froid arrive, un robot hors d'un refuge givre (jauge), puis perd de la vie de plus en plus vite
#  - refuges : les chauffages de la Base, de la Mine et du Pas de Tir… qui s'arrêtent un par un
#  - des météorites tombent (cercle rouge 5 s avant) : dégâts, constructions détruites, et un CRATÈRE BRÛLANT
#    qui reste un refuge chaud un moment, puis refroidit — il faut aller de refuge en refuge

# un cycle complet jour -> nuit -> jour dure PERIOD secondes, puis recommence
const PERIOD := 400.0
const SUNSET := [60.0, 150.0]       # début et fin du coucher de soleil (dans le cycle)
const DAWN := [320.0, 380.0]        # lever du soleil
const COLD_AT := 110.0              # le froid commence à mordre
const COLD_END := 335.0             # le froid recule
const METEOR_AT := 95.0             # premières météorites
const METEOR_END := 315.0           # plus de météorites au lever du jour
const CRATER_LIFE := 110.0          # durée d'un cratère chaud
const CRATER_R := 10.0
const WARN := 5.0                   # délai entre l'alerte et l'impact
const BLAST_R := 9.0
const BLAST_DMG := 80.0
const FROST_TIME := 6.0             # secondes dehors avant d'être gelé

var mars: Mars
var main: Node
var env: Dictionary
var speed := 1.0                    # accélération du temps (tests : --fast=6)
var t := 0.0
var night := 0.0                    # 0 = jour, 1 = nuit noire
var cold_on := false
var refuges: Array = []             # {pos, r, end, light, decal, name, heat}
var warnings: Array = []            # {pos, t, decal}
var meteors: Array = []             # {node, a, b, t}
var next_meteor := METEOR_AT
var ring_tex: ImageTexture
var crater_tex: Array = []
var _dmg_t := 0.0
var _rocks: Array = []
var ph := 0.0                       # temps dans le cycle en cours
var cycle := 0
var sleeping: Array = []            # chauffages arrêtés, rallumés au lever du jour

signal announce(text: String)

func _init(m: Mars, e: Dictionary, mn: Node) -> void:
	mars = m
	env = e
	main = mn

func _ready() -> void:
	add_to_group("cold")
	_make_textures()
	for i in 3: _rocks.append(mars._rock_mesh(90 + i)[0])
	# chauffages de départ (ils s'arrêtent un par un)
	_add_heater("le chauffage de la Base Arès", Vector3(-8, mars.ground_y(-8, 12), 12), 20.0, 340.0)
	_add_heater("le chauffage de la Mine de Fer", Vector3(26, mars.ground_y(26, 140), 140), 14.0, 260.0)
	_add_heater("le chauffage du Pas de Tir", Vector3(-60, mars.pad_y + 0.4, -99), 14.0, 190.0)

# ---------------- textures générées : anneau (alerte / refuge) et cratère (brûlé + fissures de lave)
func _make_textures() -> void:
	var S := 256
	var img := Image.create(S, S, false, Image.FORMAT_RGBA8)
	for y in S:
		for x in S:
			var r := Vector2(x - S / 2.0, y - S / 2.0).length() / (S / 2.0)
			var ring := smoothstep(0.86, 0.93, r) * (1.0 - smoothstep(0.96, 1.0, r))
			var fill := (1.0 - smoothstep(0.0, 1.0, r)) * 0.18 * float(r < 1.0)
			var k := clampf(ring + fill, 0, 1)
			# couleur = alpha : sinon l émission (qui ignore l alpha) allume tout le carré du décal
			img.set_pixel(x, y, Color(k, k, k, k))
	ring_tex = ImageTexture.create_from_image(img)
	var cell := FastNoiseLite.new()
	cell.noise_type = FastNoiseLite.TYPE_CELLULAR
	cell.cellular_return_type = FastNoiseLite.RETURN_DISTANCE2_SUB
	cell.frequency = 0.06
	var nz := FastNoiseLite.new()
	nz.frequency = 0.05
	var alb := Image.create(S, S, false, Image.FORMAT_RGBA8)
	var emi := Image.create(S, S, false, Image.FORMAT_RGBA8)
	for y in S:
		for x in S:
			var r := Vector2(x - S / 2.0, y - S / 2.0).length() / (S / 2.0)
			var n := nz.get_noise_2d(x, y) * 0.5 + 0.5
			var a := 1.0 - smoothstep(0.75 + n * 0.2, 1.0, r)
			var rim := exp(-pow((r - 0.62) / 0.12, 2.0))
			var v := lerpf(0.08, 0.3, rim) * (0.8 + 0.4 * n)
			alb.set_pixel(x, y, Color(v * 1.1, v * 0.8, v * 0.7, a))
			var c := absf(cell.get_noise_2d(x, y))
			var crack := (1.0 - smoothstep(0.0, 0.08, c)) * (1.0 - smoothstep(0.2, 0.6, r))
			crack = maxf(crack, (1.0 - smoothstep(0.0, 0.35, r)) * 0.8)
			emi.set_pixel(x, y, Color(1.0 * crack, 0.38 * crack, 0.08 * crack, 1))
	crater_tex = [ImageTexture.create_from_image(alb), ImageTexture.create_from_image(emi)]

func _decal(pos: Vector3, r: float, tex: Texture2D, col: Color, emit := 1.0) -> Decal:
	var d := Decal.new()
	d.size = Vector3(r * 2, 14, r * 2)
	d.position = pos
	d.texture_albedo = tex
	d.texture_emission = tex
	d.modulate = col
	d.emission_energy = emit
	d.cull_mask = Mars.GROUND_LAYER
	add_child(d)
	return d

func _add_heater(nm: String, p: Vector3, r: float, end: float) -> void:
	# borne chauffante : colonne métallique avec un cœur rougeoyant
	var body := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.5
	cm.bottom_radius = 0.7
	cm.height = 3.0
	body.mesh = cm
	var mm := StandardMaterial3D.new()
	mm.albedo_color = Color("3a3d44")
	mm.metallic = 0.7
	body.material_override = mm
	body.position = p + Vector3(0, 1.5, 0)
	add_child(body)
	var core := MeshInstance3D.new()
	var cc := CylinderMesh.new()
	cc.top_radius = 0.52
	cc.bottom_radius = 0.52
	cc.height = 1.2
	core.mesh = cc
	var em := StandardMaterial3D.new()
	em.albedo_color = Color("ff6a1a")
	em.emission_enabled = true
	em.emission = Color("ff6a1a")
	em.emission_energy_multiplier = 3.0
	core.material_override = em
	core.position = p + Vector3(0, 1.8, 0)
	add_child(core)
	_light_heater({"pos": p, "r": r, "name": nm, "heat": core, "mat": em, "dur": end}, end)

func _light_heater(hd: Dictionary, end: float) -> void:
	var l := OmniLight3D.new()
	l.light_color = Color("ff7a2e")
	l.light_energy = 3.0
	l.omni_range = hd.r * 1.1
	l.position = hd.pos + Vector3(0, 3.2, 0)
	add_child(l)
	var dc := _decal(hd.pos, hd.r, ring_tex, Color(1.0, 0.5, 0.15, 0.55), 0.8)
	var rf := hd.duplicate()
	rf.merge({"end": end, "light": l, "decal": dc}, true)
	refuges.append(rf)

# ---------------- refuges
func is_warm(p: Vector3) -> bool:
	for fr in get_tree().get_nodes_in_group("fires"):
		if (fr as Node3D).global_position.distance_to(p) < float(fr.get_meta("warm_r")): return true
	for m in get_tree().get_nodes_in_group("spawn_modules"):
		if Vector2(p.x - m.global_position.x, p.z - m.global_position.z).length() < 4.0: return true
	for rf in refuges:
		if Vector2(p.x - rf.pos.x, p.z - rf.pos.z).length() < rf.r: return true
	return false

func nearest_refuge(p: Vector3) -> Vector3:
	var best := Vector3.INF
	var bd := INF
	for rf in refuges:
		var d := Vector2(p.x - rf.pos.x, p.z - rf.pos.z).length()
		if d < bd:
			bd = d
			best = rf.pos
	return best

# position menacée par une météorite (pour que les bots s'écartent)
func danger(p: Vector3) -> Vector3:
	for w in warnings:
		var d := Vector2(p.x - w.pos.x, p.z - w.pos.z)
		if d.length() < BLAST_R + 2: return Vector3(d.x, 0, d.y).normalized() if d.length() > 0.1 else Vector3.RIGHT
	return Vector3.ZERO

func cold_dps() -> float:
	if not cold_on: return 0.0
	return 2.0 + floorf(maxf(0.0, ph - COLD_AT) / 60.0) * 1.5

# ---------------- déroulement
func _process(dt0: float) -> void:
	var dt := dt0 * speed
	if Settings.has_night():
		t += dt
	else:
		# Facile / Normal : pas de nuit (ni froid, ni météorites) — l horloge s arrête avant le coucher du soleil.
		# Si on passe en Facile / Normal pendant la nuit, le jour revient tout de suite.
		var day_end := floorf(t / PERIOD) * PERIOD + SUNSET[0] - 5.0
		if t > day_end + 5.0:
			t = (floorf(t / PERIOD) + 1.0) * PERIOD
			announce.emit("Le jour se lève !")
			for hd in sleeping: _light_heater(hd, t + float(hd.dur))
			sleeping.clear()
		else:
			t = minf(t + dt, maxf(t, day_end))
	# coucher de soleil, nuit, puis lever du jour ; le cycle recommence
	var cyc := int(t / PERIOD)
	var prev := ph
	ph = fmod(t, PERIOD)
	if cyc != cycle:
		cycle = cyc
		prev = -1.0
		# nouveau jour : les chauffages arrêtés redémarrent
		for hd in sleeping: _light_heater(hd, t + float(hd.dur))
		sleeping.clear()
		next_meteor = t - ph + METEOR_AT
	night = smoothstep(SUNSET[0], SUNSET[1], ph) * (1.0 - smoothstep(DAWN[0], DAWN[1], ph))
	_apply_sky()
	var want_cold := ph >= COLD_AT and ph < COLD_END
	if want_cold and not cold_on:
		cold_on = true
		announce.emit("Le froid arrive : reste près d'une source de chaleur !")
	elif cold_on and not want_cold:
		cold_on = false
		announce.emit("Le froid recule, la chaleur revient")
	if ph >= SUNSET[0] and prev < SUNSET[0]:
		announce.emit("Le soleil se couche…")
	elif ph >= DAWN[0] and prev < DAWN[0]:
		announce.emit("Le jour se lève !")
	elif ph >= DAWN[1] and prev < DAWN[1]:
		announce.emit("Les chauffages redémarrent")
	# chauffages et cratères qui s'éteignent
	for i in range(refuges.size() - 1, -1, -1):
		var rf: Dictionary = refuges[i]
		if rf.name != "" and not Settings.has_night(): rf.end = maxf(rf.end, t + 30.0)   # sans nuit, les chauffages ne s arrêtent pas
		var left: float = rf.end - t
		var k := clampf(left / 25.0, 0.0, 1.0)
		(rf.light as OmniLight3D).light_energy = 3.0 * k * (lerpf(0.25, 1.0, night) if Mars.lune() else 1.0)   # en plein soleil, on la voit à peine
		(rf.decal as Decal).modulate.a = 0.55 * k
		if rf.has("mat"): (rf.mat as StandardMaterial3D).emission_energy_multiplier = 3.0 * k
		if left <= 0:
			if rf.name != "":
				announce.emit(String(rf.name).substr(0, 1).to_upper() + String(rf.name).substr(1) + " s'est arrêté !")
				sleeping.append(rf)
			(rf.decal as Decal).queue_free()
			(rf.light as OmniLight3D).queue_free()
			refuges.remove_at(i)
	# météorites
	if t >= next_meteor and ph < METEOR_END:
		var n := 1 if ph < 220 else 2
		for k in n: _warn(_meteor_spot())
		next_meteor = t + randf_range(16.0, 28.0)
		if ph < METEOR_AT + 1: announce.emit("Pluie de météorites ! Les cratères restent chauds un moment")
	elif ph >= METEOR_END and next_meteor < t - ph + PERIOD:
		next_meteor = t - ph + PERIOD + METEOR_AT
	for i in range(warnings.size() - 1, -1, -1):
		var w: Dictionary = warnings[i]
		w.t -= dt
		(w.decal as Decal).modulate.a = 0.5 + 0.5 * absf(sin(w.t * 6.0))
		if w.t <= 1.4 and not w.has("m"):
			w["m"] = _launch(w.pos)
		if w.t <= 0:
			(w.decal as Decal).queue_free()
			warnings.remove_at(i)
			_impact(w.pos)
	for m in meteors:
		var mt: Dictionary = m
		mt.t += dt / 1.4
		(mt.node as Node3D).global_position = (mt.a as Vector3).lerp(mt.b, minf(mt.t, 1.0))
	meteors = meteors.filter(func(m):
		if m.t >= 1.0:
			# la fumée de la traînée finit de se dissiper sur place
			for c in (m.node as Node3D).get_children():
				if c.get_child_count() > 0 and c.get_child(0) is CPUParticles3D:
					c.reparent(self)
					Fx.extinguish(c, 2.5)
			(m.node as Node3D).queue_free()
			return false
		return true)
	# givre et dégâts du froid
	_dmg_t += dt
	var tick := _dmg_t >= 1.0
	if tick: _dmg_t -= 1.0
	for f in get_tree().get_nodes_in_group("fighters"):
		var fi := f as Fighter
		if not fi.alive or fi.dummy: continue
		fi.warm = is_warm(fi.global_position) or not cold_on
		if fi.warm: fi.frost = maxf(0.0, fi.frost - dt / 2.0)
		else: fi.frost = minf(1.0, fi.frost + dt / FROST_TIME)
		if tick and fi.frost >= 1.0:
			fi.last_cause = "froid"
			fi.damage(int(cold_dps()), null, false)

func _apply_sky() -> void:
	var sky: ProceduralSkyMaterial = env.sky_mat
	var n := night
	var lk := Mars.look()
	sky.sky_top_color = (lk.sky_top as Color).lerp(Color("04060e") if Mars.lune() else Color("0c1430"), n)
	if not Mars.lune(): sky.sky_horizon_color = Color("d9a878").lerp(Color("2c3d6e"), smoothstep(0.0, 0.6, n)).lerp(Color("1c2a55"), smoothstep(0.6, 1.0, n))
	sky.ground_horizon_color = sky.sky_horizon_color
	sky.ground_bottom_color = (lk.sky_bot as Color).lerp(Color("000000") if Mars.lune() else Color("0a0a12"), n)
	var e: Environment = env.env
	e.fog_light_color = (lk.fog as Color).lerp(Color("4a5f9a"), smoothstep(0.0, 0.5, n)).lerp(Color("1a2448"), smoothstep(0.5, 1.0, n))
	e.ambient_light_energy = lerpf(lk.amb, 0.3 if Mars.lune() else 0.5, n)
	for p in get_tree().get_nodes_in_group("reflets"): (p as ReflectionProbe).intensity = lerpf(1.0, 0.08, n)
	var sun: DirectionalLight3D = env.sun
	sun.light_energy = lerpf(lk.sun_e, 0.22, n)
	sun.light_color = (lk.sun as Color).lerp(Color("8fa8ff"), n)
	var el := lerpf(lk.sun_h, 9.0, n)
	sun.look_at_from_position(Vector3(70, el, 30), Vector3.ZERO, Vector3.UP)

# ---------------- météorites
func _meteor_spot() -> Vector3:
	for k in 20:
		var p := Vector2(randf_range(-150, 150), randf_range(-150, 150))
		# parfois près des robots, pour que ça bouge
		if randf() < 0.45:
			var fs := get_tree().get_nodes_in_group("fighters")
			if fs.size():
				var f := fs[randi() % fs.size()] as Node3D
				p = Vector2(f.global_position.x, f.global_position.z) + Vector2(randf_range(-25, 25), randf_range(-25, 25))
		if mars.lake_d(p.x, p.y) < 1.2: continue
		var ok := true
		for rf in refuges:
			if Vector2(rf.pos.x, rf.pos.z).distance_to(p) < 22: ok = false
		if ok: return Vector3(p.x, mars.ground_y(p.x, p.y), p.y)
	return Vector3(randf_range(-100, 100), 0, randf_range(-100, 100))

func _warn(p: Vector3) -> void:
	Sfx.at("alarm", p + Vector3(0, 1, 0), 0.0, 1.0, 14.0)
	warnings.append({"pos": p, "t": WARN, "decal": _decal(p, BLAST_R, ring_tex, Color(1, 0.12, 0.05, 1.0), 2.5)})

func _launch(p: Vector3) -> Node3D:
	var n := Node3D.new()
	var s := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.9
	sm.height = 1.8
	s.mesh = sm
	var em := StandardMaterial3D.new()
	em.albedo_color = Color("ffd08a")
	em.emission_enabled = true
	em.emission = Color("ff8a2e")
	em.emission_energy_multiplier = 6.0
	s.material_override = em
	n.add_child(s)
	var a := p + Vector3(60, 140, 25)
	var dir := (p - a).normalized()
	var tr := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.05
	cm.bottom_radius = 0.8
	cm.height = 18.0
	tr.mesh = cm
	var tm := StandardMaterial3D.new()
	tm.albedo_color = Color(1.0, 0.55, 0.2, 0.55)
	tm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	tm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	tm.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	tr.material_override = tm
	tr.basis = Basis(Quaternion(Vector3.UP, -dir))
	tr.position = -dir * 9.0
	n.add_child(tr)
	var l := OmniLight3D.new()
	l.light_color = Color("ff8a2e")
	l.light_energy = 5.0
	l.omni_range = 30.0
	n.add_child(l)
	# traînée de feu et de fumée derrière la météorite
	var fire := Fx.flames(2.2)
	n.add_child(fire)
	Sfx.attach("meteor", n, 8.0, 40.0).max_distance = 400.0
	add_child(n)
	n.global_position = a
	meteors.append({"node": n, "a": a, "b": p, "t": 0.0})
	return n

func _impact(p: Vector3) -> void:
	# le sol est creusé (sauf si une construction est trop près)
	if mars.dig(Vector2(p.x, p.z), 6.5, 2.6): p.y = mars.ground_y(p.x, p.z)
	# souffle : dégâts aux robots, constructions détruites
	for f in get_tree().get_nodes_in_group("fighters"):
		var fi := f as Fighter
		if not fi.alive: continue
		var d := fi.global_position.distance_to(p)
		if d < BLAST_R:
			var sd := SpawnDome.shelter(get_tree(), p, fi.global_position + Vector3(0, 1, 0))
			if sd:
				sd.absorb(sd.global_position + (p - sd.global_position).normalized() * sd.R, BLAST_DMG)
				continue
			fi.last_cause = "météorite"
			fi.damage(int(BLAST_DMG * (1.0 - d / BLAST_R)), null, false)
			fi.velocity += ((fi.global_position - p).normalized() + Vector3.UP) * 6.0
	for b in Build.pieces.values():
		if (b as Node3D).global_position.distance_to(p) < BLAST_R - 1: Build.remove_piece(b)
	Fx.explosion(p + Vector3(0, 1.0, 0), 3.0)
	for k in 6: Fx.debris(p + Vector3(randf_range(-2, 2), 1, randf_range(-2, 2)), Color("6b3a24"))
	var pl := get_tree().get_first_node_in_group("player") as Player
	if pl:
		var d := pl.global_position.distance_to(p)
		if d < 45:
			pl.cam_kick += 0.12 * (1.0 - d / 45.0)
			pl._rumble(1.0, 1.0, 0.4 * (1.0 - d / 45.0))
	# flash
	var fl := OmniLight3D.new()
	fl.light_color = Color("ffb060")
	fl.light_energy = 16.0
	fl.omni_range = 40.0
	fl.position = p + Vector3(0, 3, 0)
	add_child(fl)
	var tw := create_tween()
	tw.tween_property(fl, "light_energy", 0.0, 0.8)
	tw.tween_callback(fl.queue_free)
	# cratère brûlant = nouveau refuge
	var dc := _decal(p, CRATER_R, crater_tex[0], Color(1, 1, 1, 1), 4.0)
	dc.texture_emission = crater_tex[1]
	var l := OmniLight3D.new()
	l.light_color = Color("ff6a1a")
	l.light_energy = 3.0
	l.omni_range = CRATER_R * 1.4
	l.position = p + Vector3(0, 1.5, 0)
	add_child(l)
	# le cratère brûle tant qu il est chaud
	for k in 3:
		var fa := k * TAU / 3 + randf() * 1.0
		var fq := p + Vector3(cos(fa), 0, sin(fa)) * CRATER_R * randf_range(0.1, 0.35)
		fq.y = mars.ground_y(fq.x, fq.z)
		var ff := Fx.flames(randf_range(1.2, 1.6))
		add_child(ff)
		ff.global_position = fq
		get_tree().create_timer(CRATER_LIFE / speed, false).timeout.connect(func() -> void: Fx.extinguish(ff, 3.0))
	for k in 7:
		var a := k * TAU / 7 + randf() * 0.4
		var rm := MeshInstance3D.new()
		rm.mesh = _rocks[k % _rocks.size()]
		var sc := randf_range(0.6, 1.4)
		rm.scale = Vector3.ONE * sc
		var q := p + Vector3(cos(a), 0, sin(a)) * CRATER_R * 0.62
		q.y = mars.ground_y(q.x, q.z) - 0.1
		rm.position = q
		rm.rotation.y = randf() * TAU
		var rmat := StandardMaterial3D.new()
		rmat.albedo_color = Color("3a2a22")
		rmat.emission_enabled = true
		rmat.emission = Color("ff4a10")
		rmat.emission_energy_multiplier = 0.6
		rm.material_override = rmat
		add_child(rm)
		var tw2 := create_tween()
		tw2.tween_interval(CRATER_LIFE / speed)
		tw2.tween_property(rmat, "emission_energy_multiplier", 0.0, 3.0)
	refuges.append({"pos": p, "r": CRATER_R, "end": t + CRATER_LIFE, "light": l, "decal": dc, "name": ""})

func time_left_txt() -> String:
	if not cold_on: return "Jour" if night < 0.3 else "Crépuscule"
	return "Nuit"
