extends LevelBase
## 01 — first steps. A broad, straight promenade: learn to roll and to stop.


func build() -> void:
	base_y = 0.0
	bot_speed = 7.0
	pad(Vector3(0, 0, 0), 3.6)
	start(Vector3(0, 0, 0), 0.0)
	path([Vector3(0, 0, -2.9), Vector3(0, 0, -16), Vector3(0, 0, -31.0)], 5.2, {"glow": "both"})
	pad(Vector3(0, 0, -34.5), 3.8)
	place_goal(Vector3(0, 0, -34.5), 0.0)
	# Monumental frame.
	arch_piece("arch_portal", Vector3(-16, -7, -22), 0.3, 1.25, true)
	arch_piece("arch_portal", Vector3(18, -12, -50), -0.4, 1.5, false)
	arch_piece("aqueduct", Vector3(-34, -6, -58), 0.9, 1.0)
	arch_piece("pillar", Vector3(14, -3, -10), 0.2, 1.1, true)
	lamp_block(Vector3(14, -2.6, -10), Vector3(2.0, 0.5, 1.6), 0.2)
	scatter_architecture(20, 30.0, 110.0, 16.0)
	menu_view = {"center": Vector3(0, 0, -16), "radius": 17.0, "height": 5.5, "yaw0": 0.75, "look": Vector3(0, -0.5, -4)}
