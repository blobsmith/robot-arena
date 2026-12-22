class_name Grenade
extends Node3D
# Grenade lancée en cloche (capacité du Commando) : vole en arc vers un point, rebondit une fois,
# puis explose : dégâts dégressifs autour, souffle.

const RADIUS := 5.0
const DMG := 70
const FUSE := 2.4
const GRAV := 22.0

var owner_f: Fighter
var vel := Vector3.ZERO
var t := 0.0
var bounced := false
var image := false         # en ligne : grenade de l hôte, sans dégâts ici
var mesh: MeshInstance3D
var blink: OmniLight3D

# lance de a vers b (temps de vol ~ fly s)
static func throw(by: Fighter, a: Vector3, b: Vector3, fly := 1.1) -> Grenade:
	var g := Grenade.new()
	g.owner_f = by
	g.vel = Vector3((b.x - a.x) / fly, (b.y - a.y) / fly + 0.5 * GRAV * fly, (b.z - a.z) / fly)
	by.get_tree().current_scene.add_child(g)
	g.global_position = a
	if Net.maitre(): Net.dit("grenade", [a, g.vel, by])
	return g

static func vue(parent: Node, a: Vector3, v: Vector3, par: Fighter) -> void:
	var g := Grenade.new()
	g.owner_f = par
	g.image = true
	g.vel = v
	parent.add_child(g)
	g.global_position = a

func _ready() -> void:
	mesh = MeshInstance3D.new()
	var s := SphereMesh.new()
	s.radius = 0.11
	s.height = 0.26
	mesh.mesh = s
	var m := StandardMaterial3D.new()
	m.albedo_color = Color("3d4630")
	m.roughness = 0.5
	m.metallic = 0.4
	mesh.material_override = m
	add_child(mesh)
	blink = OmniLight3D.new()
	blink.light_color = Color("ff3020")
	blink.omni_range = 1.6
	add_child(blink)

func _physics_process(dt: float) -> void:
	t += dt
	blink.light_energy = 2.0 if fmod(t * (3.0 + t * 4.0), 1.0) < 0.5 else 0.0
	vel.y -= GRAV * dt
	var nxt := global_position + vel * dt
	for d in get_tree().get_nodes_in_group("spawn_domes"):
		var sd := d as SpawnDome
		if sd.active() and sd.contains(nxt) and not sd.contains(global_position):
			var n := (global_position - sd.global_position).normalized()
			vel = vel.bounce(n) * 0.5
			sd.absorb(global_position, 4.0)
			nxt = global_position + vel * dt
	var qe := PhysicsRayQueryParameters3D.create(global_position, nxt, 2)      # rebondit sur les boucliers de l autre camp
	var he := get_world_3d().direct_space_state.intersect_ray(qe)
	if he and he.collider is Ecran and not (is_instance_valid(owner_f) and (he.collider as Ecran).protege(owner_f)):
		var n: Vector3 = he.normal
		if vel.dot(n) > 0.0: n = -n
		vel = vel.bounce(n) * 0.5
		(he.collider as Ecran).absorb(he.position, 0.0)
		nxt = global_position + vel * dt
	var q := PhysicsRayQueryParameters3D.create(global_position, nxt, 1)
	var hh := get_world_3d().direct_space_state.intersect_ray(q)
	if hh:
		global_position = hh.position + hh.normal * 0.12
		if bounced:
			vel = Vector3.ZERO
		else:
			bounced = true
			Sfx.at("bounce", global_position, -4.0)
			vel = vel.bounce(hh.normal) * 0.35
	else:
		global_position = nxt
	mesh.rotation += Vector3(7, 3, 5) * dt * minf(1.0, vel.length() * 0.2)
	if t >= FUSE: _explode()

func _explode() -> void:
	var p := global_position
	if not image: _degats(p)
	_eclate(p)

func _degats(p: Vector3) -> void:
	for f in get_tree().get_nodes_in_group("fighters"):
		var fi := f as Fighter
		if not fi.alive: continue
		var d := fi.global_position.distance_to(p)
		if d < RADIUS:
			if Ecran.abrite(fi, p): continue
			var sd := SpawnDome.shelter(get_tree(), p, fi.global_position + Vector3(0, 1, 0))
			if sd:
				sd.absorb(fi.global_position + (p - fi.global_position).normalized() * 2.0, DMG * 0.5)
				continue
			var by := owner_f if is_instance_valid(owner_f) else null
			if not by: fi.last_cause = "grenade"
			fi.damage(int(DMG * (1.0 - d / RADIUS)), by, false)
			var v := ((fi.global_position - p).normalized() + Vector3.UP * 0.6) * 5.0
			if fi is Distant: Net.dit("pousse", [fi, v])
			else: fi.velocity += v
	Ecran.souffle(get_tree(), p)
	for g in get_tree().get_nodes_in_group("drones") + get_tree().get_nodes_in_group("turrets"):
		var n := g as Node3D
		if n.global_position.distance_to(p) < RADIUS and n.has_method("hurt"):
			n.hurt(int(DMG * 0.6), owner_f if is_instance_valid(owner_f) else null)

func _eclate(p: Vector3) -> void:
	Fx.explosion(p + Vector3(0, 0.3, 0), 1.5)
	Fx.debris(p, Color("6b3a24"))
	var pl := get_tree().get_first_node_in_group("player") as Player
	if pl:
		var d := pl.global_position.distance_to(p)
		if d < 25:
			pl.cam_kick += 0.06 * (1.0 - d / 25.0)
			pl._rumble(0.8, 0.8, 0.3 * (1.0 - d / 25.0))
	# petit feu au sol quelques secondes
	var fire := Fx.flames(0.55)
	get_parent().add_child(fire)
	fire.global_position = p
	get_tree().create_timer(4.0, false).timeout.connect(func() -> void: Fx.extinguish(fire, 2.5))
	queue_free()
