class_name AnimLib
# Animations Mixamo partagées par tous les persos humains.
# Toutes les sources ont les mêmes noms d'os (Skeleton3D:mixamorig_*), donc une animation
# se branche telle quelle sur n'importe quel perso Mixamo. Il reste deux corrections :
#  - la position des hanches est à l'échelle du squelette source : on la ramène à celle du perso ;
#  - la dérive au sol (le perso avance pendant le clip) est supprimée, c'est le jeu qui déplace le perso.

# Chaque fichier de assets/anims devient une animation du même nom (walk.fbx -> « walk »).
# Préfixes : p_ = posture pistolet, s_ = posture épée.
const DIR := "res://assets/anims/"
const ONCE := ["jump", "die", "s_attack"]
static var SRC := {}

static func _list() -> void:
	if not SRC.is_empty(): return
	for f in DirAccess.get_files_at(DIR):
		f = f.trim_suffix(".import")
		if f.ends_with(".fbx"): SRC[f.get_basename()] = DIR + f
const HIPS := "Skeleton3D:mixamorig_Hips"

static var _cache := {}   # nom -> [Animation, hauteur des hanches au repos de la source]
# vitesse « naturelle » de chaque clip, en hauteurs de hanches par seconde (indépendante de la taille du perso) :
# distance parcourue par les hanches / durée / hauteur des hanches. Le perso la multiplie par SA hauteur de hanches.
# Le jeu règle la vitesse de lecture = vitesse réelle / vitesse naturelle, pour que les pieds ne glissent pas.
static var natural := {}

# Clip exporté depuis un autre perso Mixamo (os orientés autrement au repos) : on le convertit vers le squelette
# de référence. Pour chaque os, rotation globale cible = rotation globale source * (repos source)^-1 * repos cible.
const REF := "walk"
static var _ref_rest := {}   # nom d os -> [rotation globale au repos, nom du parent]

static func _ref() -> Dictionary:
	if not _ref_rest.is_empty(): return _ref_rest
	var sc: Node = load(SRC[REF]).instantiate()
	var sk: Skeleton3D = sc.find_children("*", "Skeleton3D", true, false)[0]
	for b in sk.get_bone_count():
		var p := sk.get_bone_parent(b)
		_ref_rest[sk.get_bone_name(b)] = [sk.get_bone_global_rest(b).basis.get_rotation_quaternion(), sk.get_bone_name(p) if p >= 0 else ""]
	sc.free()
	return _ref_rest

static func _retarget(a: Animation, sk: Skeleton3D) -> void:
	var ref := _ref()
	# même squelette que la référence ? rien à faire
	var same := true
	for b in sk.get_bone_count():
		var bn := sk.get_bone_name(b)
		if not ref.has(bn) or not (ref[bn][0] as Quaternion).is_equal_approx(sk.get_bone_global_rest(b).basis.get_rotation_quaternion()):
			same = false
			break
	if same: return
	var tracks := {}   # os -> piste de rotation
	for i in a.get_track_count():
		if a.track_get_type(i) == Animation.TYPE_ROTATION_3D:
			tracks[String(a.track_get_path(i)).get_slice(":", 1)] = i
	var fps := 30.0
	var nk := int(ceil(a.length * fps)) + 1
	var out := {}   # os -> Array de quaternions (local cible)
	for k in nk:
		var t := minf(k / fps, a.length)
		var g := {}   # rotation globale source à l instant t
		for b in sk.get_bone_count():   # les parents viennent avant les enfants
			var bn := sk.get_bone_name(b)
			var l: Quaternion = a.rotation_track_interpolate(tracks[bn], t) if tracks.has(bn) else sk.get_bone_rest(b).basis.get_rotation_quaternion()
			var p := sk.get_bone_parent(b)
			g[bn] = (g[sk.get_bone_name(p)] * l) if p >= 0 else l
		for bn in tracks:
			if not ref.has(bn): continue
			var b := sk.find_bone(bn)
			var gt: Quaternion = g[bn] * sk.get_bone_global_rest(b).basis.get_rotation_quaternion().inverse() * ref[bn][0]
			var pn: String = ref[bn][1]
			var gp := Quaternion.IDENTITY
			if pn != "":
				var pb := sk.find_bone(pn)
				gp = (g[pn] * sk.get_bone_global_rest(pb).basis.get_rotation_quaternion().inverse() * ref[pn][0]) if pb >= 0 and g.has(pn) else ref[pn][0]
			if not out.has(bn): out[bn] = []
			out[bn].append((gp.inverse() * gt).normalized())
	for bn in out:
		var i: int = tracks[bn]
		while a.track_get_key_count(i) > 0: a.track_remove_key(i, 0)
		for k in out[bn].size():
			a.rotation_track_insert_key(i, minf(k / fps, a.length), out[bn][k])

static func _source(n: String, path := "") -> Array:
	if _cache.has(n): return _cache[n]
	var sc: Node = load(path if path != "" else SRC[n]).instantiate()
	var ap: AnimationPlayer = sc.find_children("*", "AnimationPlayer", true, false)[0]
	var a: Animation = ap.get_animation(ap.get_animation_list()[0]).duplicate(true)
	var sk: Skeleton3D = sc.find_children("*", "Skeleton3D", true, false)[0]
	var r := [a, sk.get_bone_rest(sk.find_bone("mixamorig_Hips")).origin.y]
	if n != REF: _retarget(a, sk)
	sc.free()
	_cache[n] = r
	return r

# Bibliothèque complète pour un perso : « idle » vient de son propre FBX, le reste est partagé
static func build(own_idle: Animation, hips_rest_y: float) -> AnimationLibrary:
	_list()
	var lib := AnimationLibrary.new()
	if _still(own_idle):
		# pose d attente figée (robot blanc) : on prend celle du robot militaire, qui respire et regarde autour de lui
		var s := _source("idle_alt", IDLE_ALT)
		lib.add_animation("idle", _prep(_rebase_hips((s[0] as Animation).duplicate(true), own_idle, hips_rest_y / s[1]), 1.0, true))
	else:
		lib.add_animation("idle", _prep(own_idle.duplicate(true), 1.0, true))
	for n in SRC:
		var s := _source(n)
		lib.add_animation(n, _prep((s[0] as Animation).duplicate(true), hips_rest_y / s[1], not ONCE.has(n), n, hips_rest_y))
	return lib

# hanches du clip emprunté : on garde la position des hanches de la pose du perso (ses unités), seul le léger balancement vient du clip
static func _rebase_hips(a: Animation, own: Animation, k: float) -> Animation:
	var t := a.find_track(NodePath(HIPS), Animation.TYPE_POSITION_3D)
	var to := own.find_track(NodePath(HIPS), Animation.TYPE_POSITION_3D)
	if t < 0 or a.track_get_key_count(t) == 0: return a
	if to < 0 or own.track_get_key_count(to) == 0:
		a.remove_track(t)
		return a
	var base: Vector3 = own.track_get_key_value(to, 0)
	var p0: Vector3 = a.track_get_key_value(t, 0)
	for i in a.track_get_key_count(t):
		a.track_set_key_value(t, i, base + ((a.track_get_key_value(t, i) as Vector3) - p0) * k)
	return a

const IDLE_ALT := "res://assets/persos/militaire/militaire.fbx"

# animation qui ne bouge (presque) pas : aucun os ne tourne de plus d un degré
static func _still(a: Animation) -> bool:
	for i in a.get_track_count():
		if a.track_get_type(i) != Animation.TYPE_ROTATION_3D: continue
		var q0 := a.rotation_track_interpolate(i, 0.0)
		for k in 12:
			if q0.angle_to(a.rotation_track_interpolate(i, a.length * k / 12.0)) > deg_to_rad(1.0): return false
	return true

static func _prep(a: Animation, k: float, loop: bool, name := "", hips := 1.0) -> Animation:
	a.loop_mode = Animation.LOOP_LINEAR if loop else Animation.LOOP_NONE
	var t := a.find_track(NodePath(HIPS), Animation.TYPE_POSITION_3D)
	if t >= 0:
		var n := a.track_get_key_count(t)
		if n >= 2:
			var p0: Vector3 = a.track_get_key_value(t, 0) * k
			var p1: Vector3 = a.track_get_key_value(t, n - 1) * k
			var t0 := a.track_get_key_time(t, 0)
			var t1 := a.track_get_key_time(t, n - 1)
			if name != "": natural[name] = Vector2(p1.x - p0.x, p1.z - p0.z).length() / maxf(t1 - t0, 1e-6) / hips
			for i in n:
				var u := (a.track_get_key_time(t, i) - t0) / maxf(t1 - t0, 1e-6)
				var p: Vector3 = a.track_get_key_value(t, i) * k
				# on retire la translation horizontale accumulée (ligne entre la 1re et la dernière clé)
				p.x -= lerpf(p0.x, p1.x, u)
				p.z -= lerpf(p0.z, p1.z, u)
				a.track_set_key_value(t, i, p)
	return a
