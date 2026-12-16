extends LevelBase
## 04 — descent. Ramps and changes of level; mind your speed downhill.


func build() -> void:
	bot_speed = 5.0
	var top := Vector3(0, 0, 0)
	var mid := Vector3(4, -4.2, -24)
	var low := Vector3(-6, -8.0, -46)
	var end := Vector3(-6, -6.2, -66)
	base_y = -4.0
	pad(top, 3.2)
	start(top, 0.0)
	# Gentle first ramp: flat lead-in, ease into the slope, ease out.
	path([Vector3(0, 0, -2.6), Vector3(0, 0, -6), Vector3(1, -1.2, -11), Vector3(3, -3.2, -16.5), Vector3(4, -4.2, -21.4)], 3.4)
	pad(mid, 3.0, {"checkpoint": true})
	path([Vector3(4, -4.2, -26.6), Vector3(3, -4.6, -31), Vector3(-1, -6.4, -36), Vector3(-5, -7.7, -40.5), Vector3(-6, -8.0, -43.4)], 3.0)
	pad(low, 3.0, {"checkpoint": true})
	# A short climb to finish: needs a committed push.
	path([Vector3(-6, -8.0, -48.6), Vector3(-6, -8.0, -51), Vector3(-6, -7.3, -55), Vector3(-6, -6.4, -59.5), Vector3(-6, -6.2, -63.0)], 2.8)
	pad(end, 3.2)
	goal_from(end, low)
	arch_piece("arch_portal", Vector3(12, -14, -14), -0.3, 1.3, true)
	arch_piece("arch_portal", Vector3(-15, -16, -32), 0.6, 1.4, true)
	arch_piece("aqueduct", Vector3(10, -12, -58), 1.2, 1.0)
	scatter_architecture(22, 26.0, 100.0, 12.0)
	menu_view = {"center": Vector3(0, -4, -30), "radius": 21.0, "height": 9.0, "yaw0": 1.0, "look": Vector3(0, -2, -2)}
