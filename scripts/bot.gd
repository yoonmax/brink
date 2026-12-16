class_name Bot
extends RefCounted
## Autopilot that drives the ball through the same input interface as the
## player. Used to prove every level is completable with the shipped physics,
## and to record gameplay footage.

var wi := 0
var holding := false
var anchor := Vector3.INF
var hold_index := -1
var _prev_hold := -1
var _commit := {}   # hold index -> seconds during which it may not re-engage


func reset(level: LevelBase, at: Vector3 = Vector3.INF) -> void:
	var p := level.start_pos if at == Vector3.INF else at
	var best := INF
	wi = 0
	anchor = Vector3.INF
	_prev_hold = -1
	_commit.clear()
	for i in range(level.route.points.size()):
		var d := level.route.points[i].distance_squared_to(p)
		if d < best:
			best = d
			wi = i


func _hd(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


func update(ball: Ball, level: LevelBase, delta: float) -> void:
	var pts := level.route.points
	var n := pts.size()
	if n < 2:
		return
	var pos := ball.global_position
	# Re-sync forward to the nearest route point (handles riding platforms).
	var best := INF
	var bi := wi
	for i in range(wi, mini(n, wi + 60)):
		var d := _hd(pts[i], pos) + absf(pts[i].y - pos.y) * 0.6
		if d < best:
			best = d
			bi = i
	wi = bi
	var spd := Vector2(ball.linear_velocity.x, ball.linear_velocity.z).length()
	var look := 1.6 + spd * 0.22
	var j := wi
	while j < n - 1 and _hd(pts[j], pos) < look:
		j += 1
	# Holds: wait for platforms to line up. Scan ahead in 3D so a vertical
	# lift column doesn't count as "right in front".
	var jh := wi
	while jh < n - 1 and pts[jh].distance_to(pos) < look:
		jh += 1
	holding = false
	hold_index = -1
	for key in _commit.keys():
		_commit[key] -= delta
		if _commit[key] <= 0.0:
			_commit.erase(key)
	for hi in range(level.bot_holds.size()):
		if _commit.has(hi):
			continue
		var h: Dictionary = level.bot_holds[hi]
		var at: Vector3 = h.at
		var r: float = h.radius
		var hit := false
		if h.has("ride"):
			hit = ball.ground_body == h.ride
		else:
			for k in range(wi, mini(jh + 1, n)):
				if pts[k].distance_to(at) < r:
					hit = true
					break
		if hit and not (h.until as Callable).call():
			holding = true
			hold_index = hi
			break
	# Once a wait ends, commit to the crossing instead of hesitating mid-way.
	if _prev_hold >= 0 and hold_index != _prev_hold and level.bot_holds[_prev_hold].get("commit", false) \
			and (level.bot_holds[_prev_hold].until as Callable).call():
		_commit[_prev_hold] = 3.5
	_prev_hold = hold_index
	# Approach timed platforms gently.
	var near_hold := false
	var hold_speed := 99.0
	for h in level.bot_holds:
		# Only ease in when we'll actually have to stop.
		if h.has("ride") or (h.until as Callable).call():
			continue
		var at2: Vector3 = h.at
		for k in range(wi, mini(wi + 18, n)):
			if pts[k].distance_to(at2) < float(h.radius) + 1.5:
				near_hold = true
				hold_speed = minf(hold_speed, float(h.speed))
				break
	# Slow down for curvature ahead.
	var target := pts[j]
	var ahead := pts[mini(j + 10, n - 1)]
	var d1 := Vector3(target.x - pos.x, 0, target.z - pos.z)
	var d2 := Vector3(ahead.x - target.x, 0, ahead.z - target.z)
	var curv := 0.0
	if d1.length() > 0.01 and d2.length() > 0.01:
		curv = 1.0 - d1.normalized().dot(d2.normalized())
	var desired_speed := level.bot_speed * clampf(1.0 - curv * 1.6, 0.35, 1.0)
	# Slow down near the end of the route.
	desired_speed = minf(desired_speed, 2.0 + (n - 1 - wi) * 0.5)
	if near_hold:
		desired_speed = minf(desired_speed, hold_speed)
	var plat := ball._platform_velocity()
	var vel := ball.linear_velocity - plat
	var vel_h := Vector3(vel.x, 0, vel.z)
	var desired := Vector3.ZERO
	if not holding and d1.length() > 0.01:
		desired = d1.normalized() * desired_speed
	var steer := (desired - vel_h) * 0.55
	if holding:
		steer = -vel_h * 0.9
		if _on_platform(ball):
			# Riding: stay centred on the platform.
			var c: Vector3 = (ball.ground_body as Node3D).global_position
			var to_c := Vector3(c.x - pos.x, 0, c.z - pos.z)
			steer += to_c * 0.5
			anchor = Vector3.INF
		else:
			# Waiting on solid ground: hold the spot where the wait began.
			if anchor == Vector3.INF and ball.grounded:
				anchor = pos
			if anchor != Vector3.INF:
				var back := Vector3(anchor.x - pos.x, 0, anchor.z - pos.z)
				steer += back * 0.7
	else:
		anchor = Vector3.INF
	steer = steer.limit_length(1.0)
	var yaw := ball.control_yaw
	var fwd := Vector3(-sin(yaw), 0.0, -cos(yaw))
	var right := Vector3(cos(yaw), 0.0, -sin(yaw))
	ball.bot_input = Vector2(steer.dot(right), -steer.dot(fwd))
	ball.bot_brake = holding and vel_h.length() > 0.6


func _on_platform(ball: Ball) -> bool:
	return ball.ground_body is AnimatableBody3D
