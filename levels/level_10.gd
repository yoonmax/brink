extends LevelBase
## 10 — elevation. Terraces, slopes and lifts between levels.


func build() -> void:
	bot_speed = 4.6
	var p0 := Vector3(0, 0, 0)
	var t1 := Vector3(0, 1.5, -14)
	var t2 := Vector3(-6, 3.0, -24)
	var la := Vector3(-6, 3.0, -24 - 2.6 - 1.8 - 0.12)
	var lb := la + Vector3(0, 4.5, 0)
	var u1 := Vector3(-6, 7.5, lb.z - 1.8 - 0.12 - 3.0)
	var d1 := Vector3(6, 5.0, -48)
	var l2a := Vector3(6 + 2.6 + 1.8 + 0.12, 5.0, -48)
	var l2b := l2a + Vector3(0, 4.0, 0)
	var u2 := Vector3(l2b.x + 1.8 + 0.12 + 3.0, 9.0, -48)
	var g := Vector3(u2.x, 9.4, -64)
	pad(p0, 3.0)
	start(p0, 0.0)
	path([Vector3(0, 0, -2.4), Vector3(0, 0.1, -6), Vector3(0, 1.3, -10.5), Vector3(0, 1.5, -11.8)], 3.0)
	pad(t1, 2.6)
	path([Vector3(-1.2, 1.5, -15.9), Vector3(-3, 2.0, -19), Vector3(-5.2, 2.9, -21.8), Vector3(-6, 3.0, -22.0)], 2.8)
	pad(t2, 2.6, {"checkpoint": true})
	var lift1 := mover(la, lb, Vector2(1.8, 1.8), 3.0, 2.6, 0.0)
	hold(la, 1.4, func(): return lift1.at_a(1.0))
	ride_hold(lift1, func(): return lift1.at_b(0.9))
	pad(u1, 3.0)
	path([Vector3(-5, 7.5, u1.z - 2.2), Vector3(-3, 7.4, -40), Vector3(2, 6.2, -44), Vector3(5.2, 5.1, -46.6), Vector3(6, 5.0, -46.2)], 2.6)
	pad(d1, 2.6, {"checkpoint": true})
	var lift2 := mover(l2a, l2b, Vector2(1.8, 1.8), 3.0, 2.6, 0.4)
	hold(l2a, 1.4, func(): return lift2.at_a(1.0))
	ride_hold(lift2, func(): return lift2.at_b(0.9))
	pad(u2, 3.0)
	bridge(u2, 3.0, g, 3.2, 2.4, [Vector3(u2.x - 1.5, 9.2, -56)])
	pad(g, 3.2)
	goal_from(g, u2)
	# Stepped terraces for silhouette.
	slab(Vector3(6, -1.0, -10), Vector2(2.5, 2.0), 0.3, {"route": false})
	slab(Vector3(9, 1.0, -16), Vector2(2.2, 1.8), 0.3, {"route": false})
	arch_piece("arch_portal", Vector3(-17, -6, -34), 0.5, 1.4, true)
	arch_piece("aqueduct", Vector3(24, -3, -38), 1.6, 1.1)
	arch_piece("pillar", Vector3(2, -2, -60), 0.0, 1.2, true)
	scatter_architecture(22, 26.0, 105.0, 12.0)
	menu_view = {"center": Vector3(0, 4, -34), "radius": 22.0, "height": 9.0, "yaw0": 0.9, "look": Vector3(0, 0, 0)}
