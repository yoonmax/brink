class_name CameraRig
extends Camera3D
## Smooth third-person follow camera.
##
## The camera never inherits the ball's spin. Its heading follows the level's
## authored route (looked up from the ball's progress along it) through heavy
## damping, so steering stays predictable: "forward" is always roughly "along
## the course ahead", and it changes gradually.

enum Mode { FOLLOW, FALL, CINEMATIC, ORBIT }

var mode := Mode.FOLLOW
var ball: Ball
var route: Route

var yaw := 0.0
var yaw_target := 0.0
var pitch := deg_to_rad(23.0)
var distance := 7.2
var height_bias := 0.35

var focus := Vector3.ZERO
var _look_ahead := Vector3.ZERO
var _vel := Vector3.ZERO
var _focus_y := 0.0
var _fall_anchor := Vector3.ZERO
var _cine_from: Transform3D
var _cine_to: Transform3D
var _cine_t := 0.0
var _cine_dur := 1.0
var _orbit_center := Vector3.ZERO
var _orbit_time := 0.0
var orbit_params := {"radius": 13.0, "height": 4.5, "speed": 0.035, "yaw0": 0.0, "look": Vector3.ZERO}
var shake := 0.0
var fov_base := 52.0


func _ready() -> void:
	fov = fov_base
	near = 0.1
	far = 900.0
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF


func ball_pos() -> Vector3:
	return ball.get_global_transform_interpolated().origin


func snap_behind(pos: Vector3, heading: float) -> void:
	yaw = heading
	yaw_target = heading
	focus = pos
	_focus_y = pos.y
	_look_ahead = Vector3.ZERO
	global_transform = _follow_transform(pos, 0.0)


func _follow_transform(f: Vector3, spd: float) -> Transform3D:
	var dist := distance + clampf(spd, 0.0, 12.0) * 0.11
	var back := Vector3(sin(yaw), 0.0, cos(yaw))
	var p := f + back * dist * cos(pitch) + Vector3.UP * (dist * sin(pitch))
	var t := Transform3D(Basis(), p)
	return t.looking_at(f + Vector3.UP * height_bias, Vector3.UP)


func _process(delta: float) -> void:
	if ball == null:
		return
	delta = minf(delta, 0.05)
	match mode:
		Mode.FOLLOW:
			_update_follow(delta)
		Mode.FALL:
			_update_fall(delta)
		Mode.CINEMATIC:
			_update_cine(delta)
		Mode.ORBIT:
			_update_orbit(delta)


func _update_follow(delta: float) -> void:
	var bp := ball_pos()
	var v := ball.linear_velocity
	var vh := Vector3(v.x, 0.0, v.z)
	if route:
		route.update_progress(bp)
		yaw_target = route.heading_at_progress()
	yaw = lerp_angle(yaw, yaw_target, 1.0 - exp(-1.5 * delta))
	ball.control_yaw = yaw
	# Gentle anticipation toward the direction of travel.
	var la := vh * 0.2
	if la.length() > 2.0:
		la = la.normalized() * 2.0
	_look_ahead = _look_ahead.lerp(la, 1.0 - exp(-2.5 * delta))
	# Vertical motion is followed more slowly to keep the horizon calm.
	var ky := 4.0 if ball.grounded else 2.2
	_focus_y = lerpf(_focus_y, bp.y, 1.0 - exp(-ky * delta))
	var target_focus := Vector3(bp.x, _focus_y, bp.z) + _look_ahead
	focus = focus.lerp(target_focus, 1.0 - exp(-9.0 * delta))
	var desired := _follow_transform(focus, vh.length())
	desired.origin = _avoid_occlusion(focus + Vector3.UP * 0.4, desired.origin, delta)
	var p := global_position.lerp(desired.origin, 1.0 - exp(-7.0 * delta))
	global_transform = Transform3D(Basis(), p).looking_at(focus + Vector3.UP * height_bias, Vector3.UP)
	_apply_shake(delta)


var _occl_scale := 1.0


## Pull the camera in when walkable geometry (e.g. the turn of a spiral above)
## would block the view of the ball. Quick to pull in, slow to ease back out.
func _avoid_occlusion(from: Vector3, to: Vector3, delta: float) -> Vector3:
	var full := from.distance_to(to)
	if full < 0.01:
		return to
	var target := 1.0
	var space := get_world_3d().direct_space_state
	if space:
		var q := PhysicsRayQueryParameters3D.create(from, to, 1)
		var hit := space.intersect_ray(q)
		if not hit.is_empty():
			var d := from.distance_to(hit.position) - 0.6
			target = clampf(d / full, 0.25, 1.0)
	var k := 12.0 if target < _occl_scale else 1.6
	_occl_scale = lerpf(_occl_scale, target, 1.0 - exp(-k * delta))
	return from + (to - from) * _occl_scale


func begin_fall() -> void:
	mode = Mode.FALL
	_fall_anchor = global_position


func _update_fall(delta: float) -> void:
	# Hold position (the platform recedes above) and keep the ball framed.
	var bp := ball_pos()
	focus = focus.lerp(bp, 1.0 - exp(-5.0 * delta))
	var p := global_position.lerp(_fall_anchor + Vector3.UP * 0.6, 1.0 - exp(-1.5 * delta))
	global_transform = Transform3D(Basis(), p).looking_at(focus, Vector3.UP)


func cinematic(to: Transform3D, duration: float, from: Transform3D = global_transform) -> void:
	mode = Mode.CINEMATIC
	_cine_from = from
	_cine_to = to
	_cine_t = 0.0
	_cine_dur = duration


func _update_cine(delta: float) -> void:
	_cine_t = minf(_cine_t + delta / _cine_dur, 1.0)
	var e := _cine_t
	# Ease in-out quint-ish: slow start, long graceful settle.
	e = e * e * e * (e * (e * 6.0 - 15.0) + 10.0)
	var a := _cine_from
	var b := _cine_to
	var p := a.origin.lerp(b.origin, e)
	var q := a.basis.get_rotation_quaternion().slerp(b.basis.get_rotation_quaternion(), e)
	global_transform = Transform3D(Basis(q), p)


func cinematic_done() -> bool:
	return _cine_t >= 1.0


func start_orbit(center: Vector3, params: Dictionary) -> void:
	mode = Mode.ORBIT
	_orbit_center = center
	orbit_params.merge(params, true)
	_orbit_time = 0.0
	global_transform = orbit_transform(0.0)


func orbit_transform(t: float) -> Transform3D:
	var a: float = orbit_params.yaw0 + sin(t * orbit_params.speed * TAU) * 0.22
	var r: float = orbit_params.radius
	var p := _orbit_center + Vector3(sin(a) * r, orbit_params.height + sin(t * 0.21) * 0.25, cos(a) * r)
	var look: Vector3 = _orbit_center + orbit_params.look
	return Transform3D(Basis(), p).looking_at(look, Vector3.UP)


func _update_orbit(delta: float) -> void:
	_orbit_time += delta
	global_transform = orbit_transform(_orbit_time)


func _apply_shake(delta: float) -> void:
	if shake <= 0.0:
		return
	shake = maxf(shake - delta * 2.5, 0.0)
	var s := shake * shake * 0.05
	global_position += Vector3(randf_range(-s, s), randf_range(-s, s), 0.0)
