extends LevelBase
## 07 — motion. Platforms that glide across the void: patience and position.


func build() -> void:
	bot_speed = 4.6
	var p0 := Vector3(0, 0, 0)
	var p1 := Vector3(0, 0, -12)
	var p2 := Vector3(0, 0, -30)
	var p3 := Vector3(0, 0, -42.6)
	var p4 := Vector3(7, 0.4, -54)
	var p5 := Vector3(7, 0.4, -73)
	pad(p0, 3.0)
	start(p0, 0.0)
	bridge(p0, 3.0, p1, 2.8, 2.6)
	pad(p1, 2.8)
	# Shuttle across the first gap.
	var a1 := p1 + Vector3(0, 0, -(2.8 + 1.7 + 0.12))
	var b1 := p2 + Vector3(0, 0, 2.8 + 1.7 + 0.12)
	var m1 := mover(a1, b1, Vector2(1.7, 1.7), 3.2, 2.4, 0.0)
	hold(a1, 1.3, func(): return m1.at_a(1.0))
	ride_hold(m1, func(): return m1.at_b(0.8))
	pad(p2, 2.8, {"checkpoint": true})
	# A sliding bridge that only completes the way for a moment.
	var bz := p2.z - 2.8 - 0.12 - 3.2
	var a2 := Vector3(-5.5, 0, bz)
	var b2 := Vector3(0, 0, bz)
	var m2 := mover(a2, b2, Vector2(1.15, 3.2), 2.4, 4.2, 0.25, {"route": false})
	route.add_point(b2 + Vector3.UP * 0.5)
	hold(b2, 3.0, func(): return m2.at_b(2.6), 3.0)
	pad(p3, 2.8)
	bridge(p3, 2.8, p4, 2.6, 2.2, [Vector3(4.5, 0.2, -48)])
	pad(p4, 2.6, {"checkpoint": true})
	var a3 := p4 + Vector3(0, 0, -(2.6 + 1.7 + 0.12))
	var b3 := p5 + Vector3(0, 0, 3.2 + 1.7 + 0.12)
	var m3 := mover(a3, b3, Vector2(1.7, 1.7), 3.6, 2.4, 0.5)
	hold(a3, 1.3, func(): return m3.at_a(1.0))
	ride_hold(m3, func(): return m3.at_b(0.8))
	pad(p5, 3.2)
	goal_from(p5, p4)
	arch_piece("arch_portal", Vector3(-14, -9, -20), 0.3, 1.3, true)
	arch_piece("aqueduct", Vector3(20, -9, -40), 1.5, 1.0)
	arch_piece("pillar", Vector3(-9, -4, -62), 0.0, 1.2, true)
	scatter_architecture(22, 24.0, 100.0, 11.0)
	menu_view = {"center": Vector3(0, 0, -36), "radius": 20.0, "height": 9.0, "yaw0": 0.8, "look": Vector3(0, -1.5, 0)}
