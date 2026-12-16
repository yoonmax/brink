class_name ProgressTrack
extends Control
## Minimal course indicator: a hairline with checkpoint circles and the goal ring.

const IVORY := Color(0.914, 0.886, 0.847)
const WARM := Color(1.0, 0.86, 0.68)

var markers: Array = []  # fractions with kinds
var value := 0.0
var shown := 0.0
var glow := 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func setup(route: Route) -> void:
	markers.clear()
	for m in route.markers:
		markers.append({"f": 0.0 if route.length <= 0.0 else float(m.s) / route.length, "kind": m.kind, "lit": false})
	value = 0.0
	shown = 0.0
	queue_redraw()


func set_value(f: float) -> void:
	value = maxf(value, clampf(f, 0.0, 1.0))


func pulse() -> void:
	glow = 1.0


func _process(delta: float) -> void:
	shown = lerpf(shown, value, 1.0 - exp(-4.0 * delta))
	glow = maxf(glow - delta * 1.2, 0.0)
	for m in markers:
		if not m.lit and shown >= m.f - 0.01 and m.kind == "checkpoint":
			m.lit = true
	queue_redraw()


func _draw() -> void:
	var y := size.y * 0.5
	var x0 := 6.0
	var x1 := size.x - 14.0
	draw_line(Vector2(x0, y), Vector2(x1, y), Color(IVORY, 0.32), 1.5, true)
	var xf := lerpf(x0, x1, shown)
	draw_line(Vector2(x0, y), Vector2(xf, y), Color(WARM, 0.9), 1.5, true)
	draw_circle(Vector2(x0, y), 4.5, IVORY, true, -1.0, true)
	for m in markers:
		var x := lerpf(x0, x1, m.f)
		if m.kind == "goal":
			var c := Color(WARM, 0.75 + glow * 0.25)
			draw_circle(Vector2(x1, y), 13.0, Color(WARM, 0.08 + glow * 0.1), true, -1.0, true)
			draw_arc(Vector2(x1, y), 9.5, 0, TAU, 48, c, 2.0, true)
		else:
			var lit: bool = m.lit
			draw_circle(Vector2(x, y), 5.0, Color(0.08, 0.11, 0.14, 0.9), true, -1.0, true)
			draw_arc(Vector2(x, y), 5.0, 0, TAU, 32, Color(WARM if lit else IVORY, 0.95 if lit else 0.55), 1.5, true)
			if lit:
				draw_circle(Vector2(x, y), 2.5, Color(WARM, 0.9), true, -1.0, true)
	# Current position.
	draw_circle(Vector2(xf, y), 3.0, Color(IVORY, 0.95), true, -1.0, true)
