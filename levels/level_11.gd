extends LevelBase
## 11 — precision. Long, slender lines over the abyss.


func build() -> void:
	bot_speed = 4.0
	var p0 := Vector3(0, 0, 0)
	var p1 := Vector3(-4, 1.6, -47)
	var p2 := Vector3(8, -2.4, -70)
	var p3 := Vector3(16, -2.4, -96)
	pad(p0, 3.0)
	start(p0, 0.0)
	path([Vector3(0, 0, -2.4), Vector3(0, 0, -8), Vector3(3, 0.3, -14), Vector3(6, 0.8, -20), Vector3(5, 1.2, -27),
		Vector3(1, 1.4, -32), Vector3(-3, 1.5, -38), Vector3(-4, 1.6, -44.8)], 1.85, {"glow": "both", "glow_strength": 0.8})
	pad(p1, 2.4, {"checkpoint": true})
	path([Vector3(-4, 1.6, -49.2), Vector3(-4, 1.4, -52), Vector3(-3.4, 0.2, -56), Vector3(-1.5, -1.3, -61), Vector3(2.5, -2.1, -66),
		Vector3(5.8, -2.4, -69.2)], 1.75, {"glow": "both", "glow_strength": 0.8})
	pad(p2, 2.4, {"checkpoint": true})
	path([Vector3(10.2, -2.4, -70.6), Vector3(13.5, -2.4, -74), Vector3(13, -2.4, -80), Vector3(15.5, -2.4, -86), Vector3(16, -2.4, -93.6)], 1.7, {"glow": "both", "glow_strength": 0.8})
	pad(p3, 3.0)
	goal_from(p3, Vector3(15.5, -2.4, -86))
	arch_piece("arch_portal", Vector3(-12, -10, -20), 0.3, 1.4, true)
	arch_piece("arch_portal", Vector3(18, -14, -44), -0.5, 1.5, true)
	arch_piece("aqueduct", Vector3(-16, -12, -80), 1.0, 1.0)
	scatter_architecture(24, 24.0, 105.0, 10.0)
	menu_view = {"center": Vector3(2, 0, -40), "radius": 22.0, "height": 10.0, "yaw0": -0.8, "look": Vector3(0, -2, 0)}
