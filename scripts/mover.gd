class_name Mover
extends AnimatableBody3D
## A platform that glides between two points with eased motion and rests.

var a := Vector3.ZERO
var b := Vector3.ZERO
var travel := 3.0
var rest := 1.4
var phase := 0.0
var t := 0.0
var _prev := Vector3.ZERO
var _vel := Vector3.ZERO


func setup(from: Vector3, to: Vector3, travel_time: float, rest_time: float, phase_offset: float) -> void:
	a = from
	b = to
	travel = travel_time
	rest = rest_time
	phase = phase_offset
	sync_to_physics = true
	t = phase * cycle()
	position = _pos_at(t)
	_prev = position


func cycle() -> float:
	return 2.0 * (travel + rest)


func _pos_at(time: float) -> Vector3:
	var c := fposmod(time, cycle())
	var f: float
	if c < rest:
		f = 0.0
	elif c < rest + travel:
		f = (c - rest) / travel
	elif c < 2.0 * rest + travel:
		f = 1.0
	else:
		f = 1.0 - (c - 2.0 * rest - travel) / travel
	f = f * f * (3.0 - 2.0 * f)
	return a.lerp(b, f)


## 0 at A (resting), 1 at B (resting).
func at_a(margin := 0.25) -> bool:
	var c := fposmod(t, cycle())
	return c < rest - margin


func at_b(margin := 0.25) -> bool:
	var c := fposmod(t, cycle())
	return c > rest + travel and c < 2.0 * rest + travel - margin


func _physics_process(delta: float) -> void:
	t += delta
	var p := _pos_at(t)
	_vel = (p - position) / delta
	position = p


func velocity_at(_p: Vector3) -> Vector3:
	return _vel
