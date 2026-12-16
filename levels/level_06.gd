extends LevelBase
## 06 — spiral. A graceful climb around a central monument.


func build() -> void:
	bot_speed = 5.2
	var c := Vector3(0, 0, -16)
	var s := Vector3(0, 0, 0)
	pad(s, 3.0)
	start(s, 0.0)
	# Spiral centreline: 1.4 turns, radius easing from 12 to 8, rising 5 m.
	var pts: Array = [Vector3(0, 0, -2.4), Vector3(0.5, 0, -4.2)]
	var turns := 1.4
	var n := 22
	for i in range(1, n + 1):
		var t := float(i) / float(n)
		var ang := PI * 0.5 + t * turns * TAU
		var r := lerpf(11.6, 8.0, t)
		var y := lerpf(0.0, 5.0, t * t * (3.0 - 2.0 * t))
		pts.append(c + Vector3(-cos(ang) * r, y, sin(ang) * r) * Vector3(1, 1, 1))
	path(pts, 2.9, {"glow": "right", "support_spacing": 9.0})
	var last: Vector3 = pts[pts.size() - 1]
	var prev: Vector3 = pts[pts.size() - 2]
	var d := (last - prev).normalized()
	var endp := last + d * 2.4
	endp.y = last.y
	pad(endp, 3.0)
	goal_from(endp, last)
	# Mid-way checkpoint on a small terrace beside the path.
	var mid: Vector3 = pts[12]
	checkpoint(mid + Vector3(0, 0.06, 0), 0.0, 1.1)
	# The monument.
	arch_piece("pillar", c + Vector3(0, -2, 0), 0.0, 2.6, true)
	arch_piece("arch_portal", c + Vector3(0, -6, 0), 0.0, 1.0, true)
	arch_piece("arch_portal", c + Vector3(0, -6, 0), PI * 0.5, 1.0, true)
	lamp_block(c + Vector3(0, 8.4, 0), Vector3(2.6, 0.6, 2.6), 0.0)
	scatter_architecture(20, 30.0, 105.0, 12.0)
	menu_view = {"center": c, "radius": 24.0, "height": 10.0, "yaw0": 0.5, "look": Vector3(0, 0, 0)}
