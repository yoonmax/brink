extends LevelBase
## 09 — friction. Polished stone glides; rough stone drags. Read the surface.


func build() -> void:
	bot_speed = 4.4
	var p0 := Vector3(0, 0, 0)
	var p1 := Vector3(6, 0, -24)
	var p2 := Vector3(6, 3.0, -43)
	var p3 := Vector3(-4, 1.4, -57)
	var p4 := Vector3(-4, 1.4, -70)
	pad(p0, 3.2)
	start(p0, 0.0)
	path([Vector3(0, 0, -2.6), Vector3(0.5, 0, -9), Vector3(4.5, 0, -15), Vector3(6, 0, -21.6)], 4.2, {"surface": "polished", "glow": "both"})
	pad(p1, 3.0, {"checkpoint": true})
	path([Vector3(6, 0, -26.4), Vector3(6, 0, -29), Vector3(6, 1.2, -34), Vector3(6, 2.6, -38.5), Vector3(6, 3.0, -40.6)], 3.2, {"surface": "rough", "glow": "none"})
	pad(p2, 2.8, {"checkpoint": true})
	path([Vector3(6, 3.0, -45.4), Vector3(5, 2.9, -49), Vector3(1, 2.2, -53), Vector3(-2, 1.6, -56), Vector3(-3.3, 1.4, -56.4)], 3.4, {"surface": "polished", "glow": "both"})
	pad(p3, 2.8)
	path([Vector3(-4, 1.4, -59.2), Vector3(-4, 1.4, -67.4)], 3.0, {"surface": "rough", "glow": "none"})
	pad(p4, 3.2)
	goal_from(p4, p3)
	arch_piece("arch_portal", Vector3(-12, -10, -20), 0.3, 1.3, true)
	arch_piece("aqueduct", Vector3(22, -7, -50), 1.4, 1.0)
	arch_piece("pillar", Vector3(14, -2, -30), 0.0, 1.1, true)
	scatter_architecture(22, 24.0, 100.0, 11.0)
	menu_view = {"center": Vector3(3, 0, -32), "radius": 20.0, "height": 9.0, "yaw0": -0.7, "look": Vector3(0, -1, -2)}
