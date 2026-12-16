class_name Rotator
extends AnimatableBody3D
## A circular platform that turns in quarter steps, pausing between turns so
## its bridges can be lined up with the paths around it.

var step_angle := PI * 0.5
var turn_time := 1.6
var rest := 2.0
var t := 0.0
var _omega := 0.0
var _angle := 0.0     # unwrapped; Node3D.rotation.y reads back wrapped to [-PI, PI]
var base_yaw := 0.0
var continuous_speed := 0.0


func setup(step: float, turn: float, rest_time: float, yaw0: float) -> void:
	step_angle = step
	turn_time = turn
	rest = rest_time
	base_yaw = yaw0
	sync_to_physics = true
	_angle = base_yaw
	rotation.y = base_yaw


func angle_at(time: float) -> float:
	if continuous_speed != 0.0:
		return base_yaw + time * continuous_speed
	var c := turn_time + rest
	var n := floorf(time / c)
	var r := fposmod(time, c)
	var f := 0.0 if r < rest else (r - rest) / turn_time
	f = f * f * (3.0 - 2.0 * f)
	return base_yaw + (n + f) * step_angle


func resting(margin := 0.3) -> bool:
	if continuous_speed != 0.0:
		return false
	var r := fposmod(t, turn_time + rest)
	return r < rest - margin


func rest_time_left() -> float:
	var r := fposmod(t, turn_time + rest)
	return maxf(rest - r, 0.0)


func _physics_process(delta: float) -> void:
	t += delta
	var y := angle_at(t)
	_omega = (y - _angle) / delta
	_angle = y
	rotation.y = wrapf(y, -PI, PI)


func velocity_at(p: Vector3) -> Vector3:
	var r := p - global_position
	return Vector3(0, _omega, 0).cross(r)


## True when the arm at local angle `local_ang` points along world angle `world_ang`.
func arm_aligned(local_ang: float, world_ang: float, tol := 0.06) -> bool:
	return absf(wrapf(rotation.y + local_ang - world_ang, -PI, PI)) < tol


## Ready to cross: resting, aligned, and enough rest time left to roll across.
func passable(local_ang: float, world_ang: float, need := 1.3) -> bool:
	return resting(0.0) and arm_aligned(local_ang, world_ang) and rest_time_left() > need
