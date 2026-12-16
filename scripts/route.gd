class_name Route
extends RefCounted
## The authored main line through a level: drives camera heading, HUD
## progress and the autopilot used for testing / attract mode.

var points := PackedVector3Array()
var cum := PackedFloat32Array()
var index := 0
var s := 0.0
var length := 0.0
var markers: Array = []  # [{s, kind}] checkpoints and goal for the HUD


func add_points(pts: PackedVector3Array) -> void:
	for p in pts:
		if points.size() > 0 and points[points.size() - 1].distance_to(p) < 0.3:
			continue
		points.append(p)


func add_point(p: Vector3) -> void:
	add_points(PackedVector3Array([p]))


func finalize() -> void:
	# Densify to ~0.5 m so lookups are smooth.
	var dense := PackedVector3Array()
	for i in range(points.size() - 1):
		var a := points[i]
		var b := points[i + 1]
		var n := maxi(1, int(ceil(a.distance_to(b) / 0.5)))
		for k in range(n):
			dense.append(a.lerp(b, float(k) / float(n)))
	if points.size() > 0:
		dense.append(points[points.size() - 1])
	points = dense
	cum = PackedFloat32Array([0.0])
	for i in range(1, points.size()):
		cum.append(cum[i - 1] + points[i].distance_to(points[i - 1]))
	length = cum[cum.size() - 1] if cum.size() > 0 else 0.0
	index = 0
	s = 0.0


func nearest_s(p: Vector3) -> float:
	var best := INF
	var bi := 0
	for i in range(points.size()):
		var d := points[i].distance_squared_to(p)
		if d < best:
			best = d
			bi = i
	return cum[bi]


func reset_to(p: Vector3) -> void:
	var best := INF
	for i in range(points.size()):
		var d := points[i].distance_squared_to(p)
		if d < best:
			best = d
			index = i
	s = cum[index]


func update_progress(p: Vector3) -> void:
	if points.size() < 2:
		return
	var lo := maxi(0, index - 24)
	var hi := mini(points.size() - 1, index + 40)
	var best := INF
	var bi := index
	for i in range(lo, hi + 1):
		# Bias slightly against large vertical mismatch (stacked routes).
		var q := points[i]
		var d := Vector2(q.x - p.x, q.z - p.z).length_squared() + pow((q.y - p.y) * 1.5, 2.0)
		if d < best:
			best = d
			bi = i
	index = bi
	s = cum[index]


func point_at(dist: float) -> Vector3:
	dist = clampf(dist, 0.0, length)
	var lo := 0
	var hi := cum.size() - 1
	while hi - lo > 1:
		var mid := (lo + hi) >> 1
		if cum[mid] < dist:
			lo = mid
		else:
			hi = mid
	var seg := cum[hi] - cum[lo]
	var f := 0.0 if seg <= 0.0001 else (dist - cum[lo]) / seg
	return points[lo].lerp(points[hi], f)


func heading_at(dist: float) -> float:
	var a := point_at(dist - 1.5)
	var b := point_at(dist + 6.0)
	var d := b - a
	if Vector2(d.x, d.z).length() < 0.01:
		return 0.0
	return atan2(-d.x, -d.z)


func heading_at_progress() -> float:
	return heading_at(s)


func fraction() -> float:
	return 0.0 if length <= 0.0 else s / length
