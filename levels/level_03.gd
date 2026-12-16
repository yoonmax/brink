extends LevelBase
## 03 — narrow. Elevated bridges and gentle corners.


func build() -> void:
	bot_speed = 5.0
	var p0 := Vector3(0, 0, 0)
	var p1 := Vector3(0, 0, -15)
	var p2 := Vector3(10, 0.3, -23)
	var p3 := Vector3(12, 0.6, -38)
	var p4 := Vector3(3, 0.8, -48)
	var p5 := Vector3(3, 1.0, -61)
	pad(p0, 3.0)
	start(p0, 0.0)
	bridge(p0, 3.0, p1, 2.3, 2.4)
	pad(p1, 2.3)
	bridge(p1, 2.3, p2, 2.4, 2.2, [Vector3(4.5, 0.15, -19.5)])
	pad(p2, 2.4, {"checkpoint": true})
	bridge(p2, 2.4, p3, 2.3, 2.1, [Vector3(12.5, 0.45, -30)])
	pad(p3, 2.3)
	bridge(p3, 2.3, p4, 2.3, 1.95, [Vector3(8, 0.7, -44.5)])
	pad(p4, 2.3, {"checkpoint": true})
	bridge(p4, 2.3, p5, 3.0, 1.9)
	pad(p5, 3.0)
	goal_from(p5, p4)
	arch_piece("arch_portal", Vector3(-8, -10, -30), 0.2, 1.4, true)
	arch_piece("aqueduct", Vector3(26, -8, -30), 1.6, 1.1)
	arch_piece("pillar", Vector3(-4, -5, -44), 0.0, 1.0, true)
	scatter_architecture(22, 24.0, 100.0, 11.0)
	menu_view = {"center": Vector3(6, 0, -28), "radius": 18.0, "height": 8.0, "yaw0": 0.9, "look": Vector3(0, -1.5, -4)}
