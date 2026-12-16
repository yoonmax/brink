class_name TouchControls
extends Control
## Floating thumb-stick for touch screens. Put a finger down anywhere during
## play and drag: the ring appears under the finger and the knob follows it.
## Dragging past the ring pulls the ring along, so the stick never "runs out".

static var vector := Vector2.ZERO

const RADIUS := 78.0
const KNOB := 24.0
const DEAD := 0.12
const IVORY := Color(0.96, 0.94, 0.9)

var active := false        ## true while the HUD is up and the game is not paused
var blocked: Array[Control] = []   ## touches starting on these controls are left to them

var _index := -1
var _origin := Vector2.ZERO
var _knob := Vector2.ZERO
var _alpha := 0.0


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		var local: Vector2 = make_input_local(event).position
		if event.pressed:
			if _index == -1 and active and Game.touch_mode and not _on_blocked(local):
				_index = event.index
				_origin = local
				_knob = local
				_update_vector()
		elif event.index == _index:
			_release()
	elif event is InputEventScreenDrag and event.index == _index:
		var local: Vector2 = make_input_local(event).position
		var off := local - _origin
		if off.length() > RADIUS:
			_origin = local - off.normalized() * RADIUS
		_knob = local
		_update_vector()


func _process(delta: float) -> void:
	active = is_visible_in_tree() and not get_tree().paused
	if not active and _index != -1:
		_release()
	var target := 0.0
	if Game.touch_mode and active:
		target = 1.0 if _index != -1 else 0.75
	_alpha = move_toward(_alpha, target, delta * 4.0)
	queue_redraw()


func _draw() -> void:
	if _alpha <= 0.001:
		return
	var c := _origin
	var k := _knob
	if _index == -1:
		# Resting hint in the lower left, where a left thumb naturally lands.
		c = Vector2(RADIUS + 110.0, size.y - RADIUS - 120.0)
		k = c
	draw_circle(c, RADIUS, Color(0.05, 0.07, 0.09, 0.3 * _alpha))
	draw_arc(c, RADIUS, 0.0, TAU, 72, Color(IVORY, 0.5 * _alpha), 2.0, true)
	draw_circle(k, KNOB, Color(IVORY, 0.55 * _alpha))
	draw_arc(k, KNOB + 6.0, 0.0, TAU, 48, Color(IVORY, 0.18 * _alpha), 1.5, true)


func _update_vector() -> void:
	var v := (_knob - _origin) / RADIUS
	var m := v.length()
	if m < DEAD:
		vector = Vector2.ZERO
	else:
		vector = v / m * clampf((m - DEAD) / (1.0 - DEAD), 0.0, 1.0)


func _release() -> void:
	_index = -1
	vector = Vector2.ZERO


func _on_blocked(pos: Vector2) -> bool:
	for b in blocked:
		if b.is_visible_in_tree() and b.get_global_rect().has_point(pos):
			return true
	return false
