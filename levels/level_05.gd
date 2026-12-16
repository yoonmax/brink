extends LevelBase
## 05 — islands. Circular pads joined by slender bridges.


func build() -> void:
	bot_speed = 4.8
	var pads := [
		[Vector3(0, 0, 0), 3.2],
		[Vector3(0, 0.2, -13), 2.6],
		[Vector3(-9, 0.4, -21), 2.4],
		[Vector3(-8, 0.6, -33), 2.6],
		[Vector3(2, 0.8, -40), 2.3],
		[Vector3(4, 1.0, -52), 2.4],
		[Vector3(-3, 1.2, -61), 3.2],
	]
	start(pads[0][0], 0.0)
	var widths := [2.2, 1.9, 1.9, 1.8, 1.8, 1.8]
	for i in range(pads.size()):
		var opt := {"checkpoint": i == 3}
		pad(pads[i][0], pads[i][1], opt)
		if i > 0:
			pass
		if i < pads.size() - 1:
			bridge(pads[i][0], pads[i][1], pads[i + 1][0], pads[i + 1][1], widths[i], [], {"glow": "none"})
	# Decorative inlays echo the concept art (not checkpoints).
	for i in [1, 2, 4, 5]:
		_inlay(pads[i][0], pads[i][1])
	goal_from(pads[6][0], pads[5][0])
	arch_piece("arch_portal", Vector3(-20, -9, -10), 0.4, 1.4, true)
	arch_piece("aqueduct", Vector3(18, -8, -26), 1.3, 1.0)
	arch_piece("pillar", Vector3(14, -4, -50), 0.3, 1.1, true)
	arch_piece("arch_portal", Vector3(-18, -12, -54), 0.9, 1.5)
	scatter_architecture(24, 24.0, 100.0, 10.0)
	menu_view = {"center": Vector3(-3, 0, -30), "radius": 19.0, "height": 9.0, "yaw0": -0.8, "look": Vector3(0, -1.5, -4)}


func _inlay(c: Vector3, r: float) -> void:
	var mi := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(r * 1.5, r * 1.5)
	mi.mesh = q
	mi.material_override = Mats.halo(Color(1.0, 0.86, 0.68), 0.32, 0.83, 0.02)
	mi.rotation = Vector3(-PI * 0.5, 0, 0)
	mi.position = c + Vector3(0, 0.016, 0)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
