extends LevelBase
## 02 — the curve. A broad, flowing S: learn to carry momentum through turns.


func build() -> void:
	bot_speed = 6.5
	glow_default = "left"
	var a := Vector3(0, 0, 0)
	var b := Vector3(-5, 1.2, -62)
	pad(a, 3.4)
	start(a, 0.0)
	path([Vector3(0, 0, -2.8), Vector3(1.5, 0, -12), Vector3(8, 0.2, -20), Vector3(11.5, 0.4, -29),
		Vector3(7, 0.6, -39), Vector3(-1, 0.9, -46), Vector3(-4.5, 1.1, -53), Vector3(-5, 1.2, -58.8)], 4.4)
	pad(b, 3.6)
	goal_from(b, Vector3(-4.5, 1.1, -53))
	arch_piece("arch_portal", Vector3(-9, -9, -20), 0.5, 1.3, true)
	arch_piece("arch_portal", Vector3(19, -7, -42), -0.6, 1.2, true)
	arch_piece("aqueduct", Vector3(-24, -5, -38), 1.4, 1.0)
	arch_piece("pillar", Vector3(-14, -4, -66), 0.2, 1.2, true)
	lamp_block(Vector3(-14, -3.6, -66), Vector3(2.0, 0.5, 1.6), 0.2)
	scatter_architecture(22, 26.0, 105.0, 13.0)
	menu_view = {"center": Vector3(2, 0, -30), "radius": 20.0, "height": 7.0, "yaw0": -0.6, "look": Vector3(0, -1.0, -6)}
