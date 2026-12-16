class_name Ball
extends RigidBody3D
## The player: a frosted-resin sphere driven by torque.
##
## Movement is physically motivated: input produces torque about the axis
## perpendicular to the desired direction and the ground normal, so the ball
## genuinely rolls and traction comes from friction. A small amount of
## carefully limited assistance (a modest central force, drift damping and
## low-speed steering help) keeps it predictable without feeling on rails.

signal landed(impact: float)

const RADIUS := 0.5

# Tuning: see docs/TUNING.md for what each value does and how to verify changes.
@export var torque_strength := 7.2       # N·m at full input
@export var assist_force := 4.2          # N, central force along input
@export var air_control := 2.2           # N while airborne
@export var max_speed := 9.5             # m/s soft cap for input drive
@export var drift_damping := 1.35        # lateral velocity correction under input
@export var coast_angular_damp := 0.32   # rolling resistance while coasting
@export var brake_angular_damp := 3.2    # deliberate braking (space)
@export var idle_angular_damp := 1.05    # no input: smooth, predictable slow-down

var control_yaw := 0.0                   # camera yaw used for camera-relative input
var input_enabled := false
var bot_input := Vector2.ZERO
var bot_brake := false
var use_bot := false

var grounded := false
var ground_normal := Vector3.UP
var ground_body: Object = null
var surface := "stone"
var last_ground_y := 0.0
var last_ground_pos := Vector3.ZERO
var air_time := 0.0
var speed := 0.0

var _was_grounded := false
var _prev_vy := 0.0
var visual: MeshInstance3D
var material: ShaderMaterial


func _init() -> void:
	mass = 1.0
	gravity_scale = 1.0
	can_sleep = false
	continuous_cd = true
	linear_damp_mode = RigidBody3D.DAMP_MODE_REPLACE
	linear_damp = 0.02
	angular_damp_mode = RigidBody3D.DAMP_MODE_REPLACE
	angular_damp = coast_angular_damp
	collision_layer = 2
	collision_mask = 1
	var pm := PhysicsMaterial.new()
	pm.friction = 1.0
	pm.bounce = 0.04
	pm.rough = false
	physics_material_override = pm


func _ready() -> void:
	var cs := CollisionShape3D.new()
	var sh := SphereShape3D.new()
	sh.radius = RADIUS
	cs.shape = sh
	add_child(cs)
	visual = MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = RADIUS
	sm.height = RADIUS * 2.0
	sm.radial_segments = 64
	sm.rings = 32
	visual.mesh = sm
	material = ShaderMaterial.new()
	material.shader = load("res://shaders/ball.gdshader")
	material.set_shader_parameter("noise_tex", load("res://assets/textures/noise.png"))
	visual.material_override = material
	visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	add_child(visual)
	apply_color()
	Game.settings_changed.connect(apply_color)


func apply_color() -> void:
	var c: Color = Game.BALL_COLORS.get(Game.settings.ball, Game.BALL_COLORS.pearl)
	material.set_shader_parameter("tint", c)


func read_input() -> Vector2:
	if use_bot:
		return bot_input.limit_length(1.0)
	if not input_enabled:
		return Vector2.ZERO
	return (Input.get_vector("left", "right", "forward", "back") + TouchControls.vector).limit_length(1.0)


func wants_brake() -> bool:
	if use_bot:
		return bot_brake
	return input_enabled and Input.is_action_pressed("brake")


func _physics_process(delta: float) -> void:
	_probe_ground()
	var inp := read_input()
	# Camera-relative directions on the horizontal plane.
	var fwd := Vector3(-sin(control_yaw), 0.0, -cos(control_yaw))
	var right := Vector3(cos(control_yaw), 0.0, -sin(control_yaw))
	var dir := (right * inp.x - fwd * inp.y)
	var amount := minf(dir.length(), 1.0)
	if amount > 0.001:
		dir = dir.normalized()

	var plat_vel := _platform_velocity()
	var rel := linear_velocity - plat_vel
	var rel_h := Vector3(rel.x, 0.0, rel.z)
	speed = rel_h.length()
	var grip := _surface_grip()

	if grounded:
		air_time = 0.0
		if amount > 0.001:
			# Project the desired direction onto the ground plane.
			var d := (dir - ground_normal * dir.dot(ground_normal)).normalized()
			var along := rel.dot(d)
			var drive := clampf(1.0 - along / max_speed, 0.0, 1.0)
			drive = sqrt(drive)
			# Slightly stronger response at low speed for crisp starts and turns.
			var low_boost := 1.0 + 0.35 * clampf(1.0 - speed / 3.0, 0.0, 1.0)
			var axis := ground_normal.cross(d)
			apply_torque(axis * torque_strength * amount * drive * low_boost)
			apply_central_force(d * assist_force * amount * drive * grip * low_boost)
			# Reduce unintended sideways drift relative to the intended line.
			var lateral := rel_h - d * rel_h.dot(d)
			apply_central_force(-lateral * drift_damping * amount * grip)
			angular_damp = coast_angular_damp
		else:
			angular_damp = idle_angular_damp
			# Settle: kill residual creep at very low speed so it comes to rest.
			if speed < 0.25:
				angular_damp = 4.0
		if wants_brake():
			angular_damp = brake_angular_damp
			apply_central_force(-rel_h * 1.8 * grip)
		# Rough surfaces add rolling drag.
		if surface == "rough":
			apply_central_force(-rel_h * 1.1)
			angular_damp += 0.6
	else:
		air_time += delta
		angular_damp = 0.05
		if amount > 0.001:
			apply_central_force(dir * air_control * amount)

	# Hard safety cap so slopes can't produce absurd speeds.
	if speed > 16.0:
		apply_central_force(-rel_h.normalized() * (speed - 16.0) * 4.0)

	# Landing feedback.
	if grounded and not _was_grounded and air_time == 0.0:
		var impact := -_prev_vy
		if impact > 1.2:
			landed.emit(impact)
	_was_grounded = grounded
	_prev_vy = linear_velocity.y


func _probe_ground() -> void:
	var space := get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.create(global_position, global_position + Vector3.DOWN * (RADIUS + 0.22), 1)
	q.exclude = [get_rid()]
	var hit := space.intersect_ray(q)
	if hit.is_empty():
		# Fall back to a slightly wider probe so bevels and seams still count.
		var sq := PhysicsShapeQueryParameters3D.new()
		var sh := SphereShape3D.new()
		sh.radius = RADIUS * 0.96
		sq.shape = sh
		sq.transform = Transform3D(Basis(), global_position + Vector3.DOWN * 0.1)
		sq.collision_mask = 1
		sq.exclude = [get_rid()]
		var res := space.get_rest_info(sq)
		if res.is_empty():
			grounded = false
			ground_body = null
			return
		grounded = true
		ground_normal = (res.normal as Vector3).normalized()
		ground_body = instance_from_id(res.collider_id)
	else:
		grounded = true
		ground_normal = hit.normal
		ground_body = hit.collider
	if ground_normal.y < 0.5:
		grounded = false
		return
	surface = "stone"
	if ground_body and ground_body.has_meta("surface"):
		surface = ground_body.get_meta("surface")
	last_ground_y = global_position.y - RADIUS
	if not (ground_body is AnimatableBody3D):
		last_ground_pos = global_position


func _surface_grip() -> float:
	match surface:
		"polished":
			return 0.22
		"rough":
			return 1.0
	return 1.0


func _platform_velocity() -> Vector3:
	if grounded and ground_body and ground_body.has_method("velocity_at"):
		return ground_body.velocity_at(global_position)
	return Vector3.ZERO


func reset_to(pos: Vector3) -> void:
	linear_velocity = Vector3.ZERO
	angular_velocity = Vector3.ZERO
	var t := global_transform
	t.origin = pos
	global_transform = t
	PhysicsServer3D.body_set_state(get_rid(), PhysicsServer3D.BODY_STATE_TRANSFORM, t)
	PhysicsServer3D.body_set_state(get_rid(), PhysicsServer3D.BODY_STATE_LINEAR_VELOCITY, Vector3.ZERO)
	PhysicsServer3D.body_set_state(get_rid(), PhysicsServer3D.BODY_STATE_ANGULAR_VELOCITY, Vector3.ZERO)
	reset_physics_interpolation()
	grounded = false
	air_time = 0.0
	_was_grounded = true


## Last-resort guard against solver blow-ups (e.g. a kinematic edge pinching
## the ball): never let a single contact launch it across the map.
func _integrate_forces(state: PhysicsDirectBodyState3D) -> void:
	var v := state.linear_velocity
	if v.length() > 20.0:
		state.linear_velocity = v.normalized() * 20.0
	var w := state.angular_velocity
	if w.length() > 48.0:
		state.angular_velocity = w.normalized() * 48.0
