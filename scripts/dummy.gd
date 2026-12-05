extends Fighter
# Cible d'entraînement : un robot qui fait des allers-retours, réapparaît 1,5 s après avoir été détruit.

var center := Vector3.ZERO
var dir := 1.0
var turn_t := 0.0
var dead_t := 0.0
var walk := true

func _ready() -> void:
	perso_path = "res://assets/persos/robot/robot.fbx"
	height = 2.4
	dummy = true
	h_stand = 2.3
	h_crouch = 1.6
	radius = 0.48
	super()
	center = global_position
	turn_t = randf_range(1.5, 4.0)

func _tune_model() -> void:
	paint_robot(randf())

func _physics_process(dt: float) -> void:
	if not alive:
		dead_t += dt
		velocity = Vector3.ZERO
		if dead_t > 1.5: _respawn()
		return
	turn_t -= dt
	if turn_t <= 0:
		turn_t = randf_range(1.5, 4.0)
		dir = -dir
		walk = randf() < 0.75
	var r := Vector3(-cos(yaw), 0, sin(yaw))
	var v := r * dir * (1.2 if walk else 0.0)
	if global_position.distance_to(center) > 5: v = (center - global_position).normalized() * 1.2
	velocity.x = v.x
	velocity.z = v.z
	velocity.y -= GRAV * dt
	move_and_slide()
	var hv := Vector2(get_real_velocity().x, get_real_velocity().z)
	spd = lerpf(spd, hv.length(), 0.25)
	if hv.length() > 0.05: mdir = wrapf(atan2(hv.x, hv.y) - yaw, -PI, PI)
	air_t = 0.0 if is_on_floor() else air_t + dt

func _process(dt: float) -> void:
	animate(dt)

func _respawn() -> void:
	alive = true
	hp = 100
	dead_t = 0.0
	cur = ""
	global_position = center
	velocity = Vector3.ZERO
