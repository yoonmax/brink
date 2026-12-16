extends LevelBase
## 08 — rotation. Discs that turn in quarter steps; cross when the way aligns.


func build() -> void:
	bot_speed = 4.6
	var p0 := Vector3(0, 0, 0)
	var p1 := Vector3(0, 0, -12)
	var c1 := Vector3(0, 0, -30)
	var p2 := Vector3(0, 0, -46)
	var c2 := Vector3(0, 0, -62)
	var p3 := Vector3(-16, 0, -62)
	var p4 := Vector3(-16, 0.6, -77)
	pad(p0, 3.0)
	start(p0, 0.0)
	bridge(p0, 3.0, p1, 2.6, 2.6)
	pad(p1, 2.6)
	var arm := 4.0
	var r1 := 3.2
	path([Vector3(0, 0, p1.z - 2.0), Vector3(0, 0, c1.z + r1 + arm + 0.15)], 2.2, {"supports": false})
	var rot1 := rotator(c1, r1, [{"angle": 0.0, "length": arm, "width": 2.2}, {"angle": PI, "length": arm, "width": 2.2}],
		{"rest": 4.2, "turn": 1.8})
	path([Vector3(0, 0, c1.z - r1 - arm - 0.15), Vector3(0, 0, p2.z + 2.2)], 2.2, {"supports": false})
	hold(Vector3(0, 0, c1.z + r1 + arm + 1.7), 1.0, func(): return rot1.passable(0.0, 0.0, 3.0) or rot1.passable(PI, 0.0, 3.0), 3.4, true)
	ride_hold(rot1, func(): return rot1.passable(0.0, PI, 2.6) or rot1.passable(PI, PI, 2.6))
	pad(p2, 2.8, {"checkpoint": true})
	var r2 := 3.4
	path([Vector3(0, 0, p2.z - 2.2), Vector3(0, 0, c2.z + r2 + arm + 0.15)], 2.2, {"supports": false})
	var rot2 := rotator(c2, r2, [{"angle": 0.0, "length": arm, "width": 2.2}, {"angle": -PI * 0.5, "length": arm, "width": 2.2}],
		{"rest": 4.2, "turn": 1.8, "yaw": PI * 0.5})
	path([Vector3(c2.x - r2 - arm - 0.15, 0, c2.z), Vector3(p3.x + 2.2, 0, p3.z)], 2.2, {"supports": false})
	hold(Vector3(0, 0, c2.z + r2 + arm + 1.7), 1.0, func(): return rot2.passable(0.0, 0.0, 3.0) or rot2.passable(-PI * 0.5, 0.0, 3.0), 3.4, true)
	ride_hold(rot2, func(): return rot2.passable(0.0, -PI * 0.5, 2.6) or rot2.passable(-PI * 0.5, -PI * 0.5, 2.6))
	pad(p3, 2.8, {"checkpoint": true})
	bridge(p3, 2.8, p4, 3.2, 2.2, [Vector3(-18, 0.3, -70)])
	pad(p4, 3.2)
	goal_from(p4, p3)
	arch_piece("arch_portal", Vector3(14, -10, -30), -0.2, 1.4, true)
	arch_piece("arch_portal", Vector3(-14, -12, -36), 0.4, 1.2, true)
	arch_piece("aqueduct", Vector3(12, -6, -78), 1.0, 1.0)
	scatter_architecture(22, 26.0, 105.0, 12.0)
	menu_view = {"center": c1, "radius": 16.0, "height": 8.0, "yaw0": 0.7, "look": Vector3(0, -1, 0)}
