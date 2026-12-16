extends LevelBase
## 12 — the brink. Everything learned, in one choreographed ascent.


func build() -> void:
	bot_speed = 4.4
	var p0 := Vector3(0, 0, 0)
	var p1 := Vector3(8, 1.5, -22)
	var p2 := Vector3(2, 1.8, -34)
	var p3 := Vector3(8, 2.1, -45)
	var p4 := Vector3(8, 2.1, -62)
	var c := Vector3(8, 2.1, -76)
	var p5 := Vector3(1, 5.4, -107)
	pad(p0, 3.2)
	start(p0, 0.0)
	path([Vector3(0, 0, -2.6), Vector3(0.5, 0.1, -8), Vector3(5, 0.7, -13), Vector3(8, 1.3, -17.5), Vector3(8, 1.5, -19.6)], 2.6, {"glow": "left"})
	pad(p1, 2.6, {"checkpoint": true})
	bridge(p1, 2.6, p2, 2.3, 1.9, [], {"glow": "none"})
	pad(p2, 2.3)
	bridge(p2, 2.3, p3, 2.3, 1.85, [], {"glow": "none"})
	pad(p3, 2.3)
	var a := p3 + Vector3(0, 0, -(2.3 + 1.7 + 0.12))
	var b := p4 + Vector3(0, 0, 2.6 + 1.7 + 0.12)
	var m := mover(a, b, Vector2(1.7, 1.7), 3.2, 2.4, 0.3)
	hold(a, 1.3, func(): return m.at_a(1.0))
	ride_hold(m, func(): return m.at_b(0.8))
	pad(p4, 2.6, {"checkpoint": true})
	var r := 3.2
	var arm := 3.6
	path([Vector3(c.x, c.y, p4.z - 2.0), Vector3(c.x, c.y, c.z + r + arm + 0.15)], 2.1, {"supports": false})
	var rot := rotator(c, r, [{"angle": 0.0, "length": arm, "width": 2.1}, {"angle": PI, "length": arm, "width": 2.1}],
		{"rest": 4.0, "turn": 1.8})
	hold(Vector3(c.x, c.y, c.z + r + arm + 1.7), 1.0, func(): return rot.passable(0.0, 0.0, 2.8) or rot.passable(PI, 0.0, 2.8), 3.4, true)
	ride_hold(rot, func(): return rot.passable(0.0, PI, 2.4) or rot.passable(PI, PI, 2.4))
	path([Vector3(c.x, c.y, c.z - r - arm - 0.15), Vector3(8, 2.1, -86.5), Vector3(5.5, 3.3, -93), Vector3(2.5, 4.7, -99),
		Vector3(1.2, 5.3, -103.5), Vector3(1, 5.4, -104.6)], 2.0, {"glow": "both"})
	pad(p5, 3.2)
	goal_from(p5, Vector3(1.2, 5.3, -103.5))
	arch_piece("arch_portal", Vector3(-10, -6, -50), 0.5, 1.6, true)
	arch_piece("arch_portal", Vector3(20, -8, -80), -0.4, 1.5, true)
	arch_piece("aqueduct", Vector3(-14, -3, -96), 1.1, 1.1)
	arch_piece("arch_portal", Vector3(1, -2, -118), 0.0, 1.4, false)
	lamp_block(Vector3(-14, -2.6, -96), Vector3(2.2, 0.5, 1.6), 1.1)
	scatter_architecture(26, 26.0, 110.0, 11.0)
	menu_view = {"center": Vector3(4, 2, -60), "radius": 26.0, "height": 11.0, "yaw0": 0.6, "look": Vector3(0, -1, 0)}
