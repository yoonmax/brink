class_name GameUI
extends CanvasLayer
## Minimal interface. Typography: Outfit (OFL), variable weight.

signal begin_pressed
signal level_chosen(i: int)
signal resume_pressed
signal restart_pressed
signal menu_pressed

const IVORY := Color(0.914, 0.886, 0.847)
const WARM := Color(1.0, 0.898, 0.776)
const DIM := Color(0.914, 0.886, 0.847, 0.55)

var font_base: FontFile
var f_mark: FontVariation
var f_ui: FontVariation
var f_light: FontVariation

var menu: Control
var menu_main: VBoxContainer
var panel_holder: Control
var levels_panel: Control
var settings_panel: Control
var credits_panel: Control
var hud: Control
var hud_level: Label
var hud_time: Label
var hud_hint: Label
var touch: TouchControls
var touch_pause: Button
var credits_keys: Label
var progress: ProgressTrack
var announce: VBoxContainer
var complete: VBoxContainer
var pause: Control
var pause_box: VBoxContainer
var veil: ColorRect
var veil_mat: ShaderMaterial
var vignette_mat: ShaderMaterial
var finale_label: Label
var begin_btn: Button
var _current_panel: Control
var _pause_panel_mode := false
var menu_holder: Control


func _ready() -> void:
	layer = 10
	process_mode = Node.PROCESS_MODE_ALWAYS
	font_base = load("res://assets/fonts/Outfit.ttf")
	f_mark = _font(540, 9)
	f_ui = _font(470, 2)
	f_light = _font(400, 1)
	_build_vignette()
	_build_hud()
	_build_menu()
	_build_pause()
	_build_overlays()
	_build_veil()
	_apply_touch_mode()


func _font(weight: int, spacing: int) -> FontVariation:
	var f := FontVariation.new()
	f.base_font = font_base
	f.variation_opentype = {TextServerManager.get_primary_interface().name_to_tag("weight"): weight}
	f.spacing_glyph = spacing
	return f


func _label(text: String, font: Font, size: int, color := IVORY) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_override("font", font)
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	# Soft shadow so small type survives bright stone behind it.
	l.add_theme_color_override("font_shadow_color", Color(0.05, 0.07, 0.09, 0.45))
	l.add_theme_constant_override("shadow_offset_x", 0)
	l.add_theme_constant_override("shadow_offset_y", 1)
	l.add_theme_constant_override("shadow_outline_size", 6)
	return l


func _full(c: Control) -> Control:
	c.set_anchors_preset(Control.PRESET_FULL_RECT)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return c


# ---------------------------------------------------------------------------
# Buttons
# ---------------------------------------------------------------------------

func _pill_button(text: String) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(250, 54)
	b.add_theme_font_override("font", _font(470, 5))
	b.add_theme_font_size_override("font_size", 22)
	for st in ["font_color", "font_hover_color", "font_focus_color", "font_pressed_color"]:
		b.add_theme_color_override(st, IVORY)
	var normal := StyleBoxFlat.new()
	normal.bg_color = Color(0.105, 0.14, 0.17, 0.92)
	normal.border_color = Color(1.0, 0.88, 0.74, 0.85)
	normal.set_border_width_all(2)
	normal.set_corner_radius_all(27)
	normal.shadow_color = Color(1.0, 0.78, 0.52, 0.16)
	normal.shadow_size = 10
	normal.anti_aliasing = true
	var hover := normal.duplicate() as StyleBoxFlat
	hover.bg_color = Color(0.15, 0.17, 0.19, 0.95)
	hover.border_color = Color(1.0, 0.92, 0.82, 1.0)
	hover.shadow_color = Color(1.0, 0.8, 0.56, 0.3)
	hover.shadow_size = 16
	b.add_theme_stylebox_override("normal", normal)
	b.add_theme_stylebox_override("hover", hover)
	b.add_theme_stylebox_override("pressed", hover)
	b.add_theme_stylebox_override("focus", hover)
	_wire_button(b)
	return b


func _text_button(text: String, size := 18) -> Button:
	var b := Button.new()
	b.text = text
	b.flat = true
	b.add_theme_font_override("font", f_ui)
	b.add_theme_font_size_override("font_size", size)
	b.add_theme_color_override("font_color", DIM)
	b.add_theme_color_override("font_hover_color", WARM)
	b.add_theme_color_override("font_focus_color", WARM)
	b.add_theme_color_override("font_pressed_color", WARM)
	b.add_theme_color_override("font_shadow_color", Color(0.05, 0.07, 0.09, 0.5))
	b.add_theme_constant_override("shadow_outline_size", 6)
	b.add_theme_constant_override("shadow_offset_y", 1)
	var empty := StyleBoxEmpty.new()
	for s in ["normal", "hover", "pressed", "focus"]:
		b.add_theme_stylebox_override(s, empty)
	_wire_button(b)
	return b


func _wire_button(b: Button) -> void:
	b.focus_mode = Control.FOCUS_ALL
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.mouse_entered.connect(func():
		Sfx.play("ui_hover", -16.0, randf_range(0.97, 1.03))
		if not Game.touch_mode:
			b.grab_focus()
	)
	b.focus_entered.connect(func():
		b.pivot_offset = b.size * 0.5
		var tw := b.create_tween()
		tw.tween_property(b, "scale", Vector2(1.03, 1.03), 0.18).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	)
	b.focus_exited.connect(func():
		var tw := b.create_tween()
		tw.tween_property(b, "scale", Vector2.ONE, 0.22).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	)
	b.pressed.connect(func(): Sfx.play("ui_click", -10.0))


# ---------------------------------------------------------------------------
# Title screen
# ---------------------------------------------------------------------------

func _build_menu() -> void:
	menu = _full(Control.new())
	add_child(menu)
	# A soft wash of void colour behind the title column keeps type legible
	# over bright stone without boxing it in.
	var wash := TextureRect.new()
	var gt := GradientTexture2D.new()
	var gr := Gradient.new()
	gr.set_color(0, Color(0.075, 0.095, 0.12, 0.62))
	gr.set_color(1, Color(0.075, 0.095, 0.12, 0.0))
	gr.add_point(0.45, Color(0.075, 0.095, 0.12, 0.42))
	gt.gradient = gr
	gt.width = 256
	gt.height = 4
	wash.texture = gt
	wash.stretch_mode = TextureRect.STRETCH_SCALE
	wash.set_anchors_preset(Control.PRESET_LEFT_WIDE)
	wash.offset_right = 900
	wash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	menu.add_child(wash)
	var holder := Control.new()
	menu_holder = holder
	holder.set_anchors_preset(Control.PRESET_CENTER_LEFT)
	holder.position = Vector2(170, -190)
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	menu.add_child(holder)

	menu_main = VBoxContainer.new()
	menu_main.add_theme_constant_override("separation", 0)
	holder.add_child(menu_main)
	var mark := _label("brink.", f_mark, 118, IVORY)
	menu_main.add_child(mark)
	var line := ColorRect.new()
	line.color = Color(IVORY, 0.75)
	line.custom_minimum_size = Vector2(96, 2)
	var line_wrap := MarginContainer.new()
	line_wrap.add_theme_constant_override("margin_left", 8)
	line_wrap.add_theme_constant_override("margin_top", 6)
	line_wrap.add_theme_constant_override("margin_bottom", 46)
	line_wrap.add_child(line)
	line.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	menu_main.add_child(line_wrap)
	begin_btn = _pill_button("begin")
	begin_btn.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	begin_btn.pressed.connect(func(): begin_pressed.emit())
	var bwrap := MarginContainer.new()
	bwrap.add_theme_constant_override("margin_left", 6)
	bwrap.add_child(begin_btn)
	menu_main.add_child(bwrap)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 26)
	var rwrap := MarginContainer.new()
	rwrap.add_theme_constant_override("margin_left", 14)
	rwrap.add_theme_constant_override("margin_top", 26)
	rwrap.add_child(row)
	menu_main.add_child(rwrap)
	for item in [["levels", _show_levels], ["settings", _show_settings], ["credits", _show_credits]]:
		var tb := _text_button(item[0], 17)
		tb.pressed.connect(item[1])
		row.add_child(tb)

	panel_holder = Control.new()
	panel_holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.add_child(panel_holder)
	levels_panel = _build_levels_panel()
	settings_panel = _build_settings_panel()
	credits_panel = _build_credits_panel()
	for p in [levels_panel, settings_panel, credits_panel]:
		p.visible = false
		panel_holder.add_child(p)

	finale_label = _label("", f_light, 18, Color(WARM, 0.9))
	finale_label.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	finale_label.position = Vector2(-300, -110)
	finale_label.custom_minimum_size = Vector2(600, 30)
	finale_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	finale_label.modulate.a = 0.0
	menu.add_child(finale_label)
	menu.visible = false


func _panel_title(text: String) -> Label:
	return _label(text, _font(520, 4), 44, IVORY)


func _back_button(box: Container) -> void:
	var b := _text_button("back", 17)
	b.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	b.pressed.connect(_back_to_main)
	box.add_child(b)


## Frosted dark card behind a menu panel: keeps type legible over bright stone.
func _card(content: Control) -> PanelContainer:
	var pc := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.07, 0.09, 0.115, 0.7)
	sb.set_corner_radius_all(22)
	sb.set_content_margin_all(30)
	sb.content_margin_left = 34
	sb.content_margin_right = 38
	sb.border_color = Color(1.0, 0.92, 0.82, 0.08)
	sb.set_border_width_all(1)
	sb.shadow_color = Color(0.02, 0.03, 0.04, 0.25)
	sb.shadow_size = 30
	pc.add_theme_stylebox_override("panel", sb)
	pc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pc.add_child(content)
	pc.position = Vector2(-34, -30)
	return pc


func _build_levels_panel() -> Control:
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 18)
	box.add_child(_panel_title("levels"))
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 14)
	grid.add_theme_constant_override("v_separation", 12)
	grid.name = "Grid"
	box.add_child(grid)
	_back_button(box)
	return _card(box)


func _refresh_levels() -> void:
	var grid: GridContainer = levels_panel.find_child("Grid", true, false)
	for c in grid.get_children():
		c.queue_free()
	for i in range(Game.level_count()):
		var unlocked := Game.is_unlocked(i)
		var b := Button.new()
		b.custom_minimum_size = Vector2(196, 64)
		b.disabled = not unlocked
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(0.09, 0.12, 0.15, 0.35)
		sb.border_color = Color(IVORY, 0.22 if unlocked else 0.08)
		sb.set_border_width_all(1)
		sb.set_corner_radius_all(14)
		sb.anti_aliasing = true
		var sh := sb.duplicate() as StyleBoxFlat
		sh.border_color = Color(WARM, 0.9)
		sh.bg_color = Color(1.0, 0.9, 0.78, 0.07)
		sh.shadow_color = Color(1.0, 0.8, 0.56, 0.25)
		sh.shadow_size = 8
		b.add_theme_stylebox_override("normal", sb)
		b.add_theme_stylebox_override("disabled", sb)
		b.add_theme_stylebox_override("hover", sh)
		b.add_theme_stylebox_override("focus", sh)
		b.add_theme_stylebox_override("pressed", sh)
		var v := VBoxContainer.new()
		v.mouse_filter = Control.MOUSE_FILTER_IGNORE
		v.set_anchors_preset(Control.PRESET_FULL_RECT)
		v.offset_left = 16
		v.offset_top = 9
		v.add_theme_constant_override("separation", -2)
		var a := 1.0 if unlocked else 0.3
		var top := _label("%02d   %s" % [i + 1, Game.level_name(i)], f_ui, 17, Color(IVORY, a))
		top.mouse_filter = Control.MOUSE_FILTER_IGNORE
		v.add_child(top)
		var bt := Game.best_time(i)
		var sub := _label(Game.format_time(bt) if bt > 0.0 else ("—" if unlocked else "locked"), f_light, 14, Color(IVORY, 0.45 * a))
		sub.mouse_filter = Control.MOUSE_FILTER_IGNORE
		v.add_child(sub)
		b.add_child(v)
		if unlocked:
			_wire_button(b)
			var idx := i
			b.pressed.connect(func(): level_chosen.emit(idx))
		grid.add_child(b)


func _build_settings_panel() -> Control:
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 14)
	box.add_child(_panel_title("settings"))
	for s in [["master", "volume"], ["music", "music"], ["sfx", "effects"]]:
		box.add_child(_slider_row(s[0], s[1]))
	box.add_child(_choice_row("quality", "quality", ["high", "medium", "low"]))
	box.add_child(_choice_row("ball", "ball", Game.BALL_COLORS.keys()))
	box.add_child(_toggle_row("show_timer", "timer"))
	if not OS.has_feature("web"):
		box.add_child(_toggle_row("fullscreen", "fullscreen"))
	_back_button(box)
	return _card(box)


func _row(name_: String) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 18)
	var l := _label(name_, f_ui, 17, DIM)
	l.custom_minimum_size = Vector2(120, 0)
	h.add_child(l)
	return h


func _slider_row(key: String, label: String) -> Control:
	var h := _row(label)
	var s := HSlider.new()
	s.min_value = 0.0
	s.max_value = 1.0
	s.step = 0.05
	s.value = Game.settings[key]
	s.custom_minimum_size = Vector2(260, 24)
	s.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var track := StyleBoxFlat.new()
	track.bg_color = Color(IVORY, 0.18)
	track.content_margin_top = 1
	track.content_margin_bottom = 1
	track.set_corner_radius_all(2)
	var fill := track.duplicate() as StyleBoxFlat
	fill.bg_color = Color(WARM, 0.85)
	s.add_theme_stylebox_override("slider", track)
	s.add_theme_stylebox_override("grabber_area", fill)
	s.add_theme_stylebox_override("grabber_area_highlight", fill)
	var grab := _dot_texture(14, IVORY)
	s.add_theme_icon_override("grabber", grab)
	s.add_theme_icon_override("grabber_highlight", _dot_texture(16, WARM))
	s.value_changed.connect(func(v): Game.set_setting(key, v))
	s.drag_ended.connect(func(_c): Sfx.play("tick", -10.0))
	h.add_child(s)
	return h


func _dot_texture(d: int, c: Color) -> Texture2D:
	var img := Image.create(d, d, false, Image.FORMAT_RGBA8)
	var r := d * 0.5
	for y in range(d):
		for x in range(d):
			var dist := Vector2(x + 0.5 - r, y + 0.5 - r).length()
			img.set_pixel(x, y, Color(c, clampf(r - dist, 0.0, 1.0)))
	return ImageTexture.create_from_image(img)


func _choice_row(key: String, label: String, options: Array) -> Control:
	var h := _row(label)
	var buttons := []
	for o in options:
		var b := _text_button(o, 16)
		buttons.append(b)
		h.add_child(b)
	var refresh := func():
		for k in range(options.size()):
			var on: bool = Game.settings[key] == options[k]
			buttons[k].add_theme_color_override("font_color", WARM if on else Color(IVORY, 0.4))
	for k in range(options.size()):
		var val = options[k]
		buttons[k].pressed.connect(func():
			Game.set_setting(key, val)
			refresh.call()
		)
	refresh.call()
	return h


func _toggle_row(key: String, label: String) -> Control:
	return _choice_row_bool(key, label)


func _choice_row_bool(key: String, label: String) -> Control:
	var h := _row(label)
	var on_b := _text_button("on", 16)
	var off_b := _text_button("off", 16)
	h.add_child(on_b)
	h.add_child(off_b)
	var refresh := func():
		on_b.add_theme_color_override("font_color", WARM if Game.settings[key] else Color(IVORY, 0.4))
		off_b.add_theme_color_override("font_color", Color(IVORY, 0.4) if Game.settings[key] else WARM)
	on_b.pressed.connect(func():
		Game.set_setting(key, true)
		refresh.call()
	)
	off_b.pressed.connect(func():
		Game.set_setting(key, false)
		refresh.call()
	)
	refresh.call()
	return h


func _build_credits_panel() -> Control:
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 14)
	box.add_child(_panel_title("credits"))
	var lines := [
		"design, code, levels, audio  —  maqs",
		"built with godot engine 4 (mit licence)",
		"typeface  —  outfit, by the outfit project authors (sil ofl 1.1)",
		"architecture modelled procedurally in blender",
		"all sound and music synthesised for this game",
	]
	for t in lines:
		box.add_child(_label(t, f_light, 17, Color(IVORY, 0.7)))
	var sp := Control.new()
	sp.custom_minimum_size = Vector2(0, 8)
	box.add_child(sp)
	credits_keys = _label("", f_light, 15, Color(IVORY, 0.45))
	box.add_child(credits_keys)
	_back_button(box)
	return _card(box)


func _swap_panel(to: Control) -> void:
	var from: Control = _current_panel if _current_panel else menu_main
	if from == to:
		return
	var tw := create_tween()
	tw.tween_property(from, "modulate:a", 0.0, 0.18).set_trans(Tween.TRANS_SINE)
	tw.tween_callback(func():
		from.visible = false
		to.visible = true
		to.modulate.a = 0.0
		to.position.y = 12
	)
	tw.tween_property(to, "modulate:a", 1.0, 0.32).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(to, "position:y", 0.0, 0.4).set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
	tw.tween_callback(func(): _focus_first(to))
	_current_panel = null if to == menu_main else to


func _focus_first(c: Control) -> void:
	if Game.touch_mode:
		return   # no keyboard focus ring on touch screens: it reads as a selection
	for n in c.find_children("*", "Button", true, false):
		var b := n as Button
		if b.visible and not b.disabled:
			b.grab_focus()
			return


func _show_levels() -> void:
	_refresh_levels()
	_swap_panel(levels_panel)


func _show_settings() -> void:
	_swap_panel(settings_panel)


func _show_credits() -> void:
	_swap_panel(credits_panel)


func _back_to_main() -> void:
	if _pause_panel_mode:
		_pause_panel_mode = false
		var p: Control = _current_panel
		_current_panel = null
		p.visible = false
		panel_holder.reparent(menu_holder)
		pause_box.visible = true
		_focus_first(pause_box)
		menu.visible = false
		return
	_swap_panel(menu_main)


func show_menu() -> void:
	menu.visible = true
	menu_main.visible = true
	for p in [levels_panel, settings_panel, credits_panel]:
		p.visible = false
	_current_panel = null
	menu_main.modulate.a = 0.0
	menu_main.position.y = 16
	var tw := create_tween().set_parallel(true)
	tw.tween_property(menu_main, "modulate:a", 1.0, 1.4).set_trans(Tween.TRANS_SINE).set_delay(0.3)
	tw.tween_property(menu_main, "position:y", 0.0, 1.6).set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT).set_delay(0.3)
	if not Game.touch_mode:
		begin_btn.grab_focus.call_deferred()


func hide_menu(instant := false) -> void:
	if instant:
		menu.visible = false
		return
	var target: Control = _current_panel if _current_panel else menu_main
	var tw := create_tween().set_parallel(true)
	tw.tween_property(target, "modulate:a", 0.0, 0.6).set_trans(Tween.TRANS_SINE)
	tw.tween_property(target, "position:y", -18.0, 0.7).set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_IN)
	tw.tween_property(finale_label, "modulate:a", 0.0, 0.4)
	tw.chain().tween_callback(func(): menu.visible = false)


func show_finale() -> void:
	finale_label.text = "you reached the brink.  thank you for playing."
	var tw := create_tween()
	tw.tween_interval(1.5)
	tw.tween_property(finale_label, "modulate:a", 1.0, 1.5)


# ---------------------------------------------------------------------------
# HUD
# ---------------------------------------------------------------------------

func _build_hud() -> void:
	hud = _full(Control.new())
	add_child(hud)
	var tl := VBoxContainer.new()
	tl.position = Vector2(64, 46)
	tl.add_theme_constant_override("separation", 2)
	hud.add_child(tl)
	tl.add_child(_label("brink.", _font(540, 4), 34, IVORY))
	var line := ColorRect.new()
	line.color = Color(IVORY, 0.6)
	line.custom_minimum_size = Vector2(44, 1.5)
	line.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	var lw := MarginContainer.new()
	lw.add_theme_constant_override("margin_left", 3)
	lw.add_theme_constant_override("margin_top", 4)
	lw.add_theme_constant_override("margin_bottom", 10)
	lw.add_child(line)
	tl.add_child(lw)
	hud_level = _label("", f_ui, 15, Color(IVORY, 0.6))
	var hl := MarginContainer.new()
	hl.add_theme_constant_override("margin_left", 3)
	hl.add_child(hud_level)
	tl.add_child(hl)

	hud_time = _label("0:00.00", f_light, 18, Color(IVORY, 0.6))
	hud_time.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	hud_time.position = Vector2(-190, 52)
	hud_time.custom_minimum_size = Vector2(130, 0)
	hud_time.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	hud.add_child(hud_time)

	progress = ProgressTrack.new()
	progress.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	progress.position = Vector2(-300, -82)
	progress.size = Vector2(236, 30)
	hud.add_child(progress)

	hud_hint = _label("esc  pause      r  restart", f_light, 14, Color(IVORY, 0.35))
	hud_hint.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	hud_hint.position = Vector2(66, -76)
	hud.add_child(hud_hint)

	touch = TouchControls.new()
	hud.add_child(touch)
	touch_pause = Button.new()
	touch_pause.text = "pause"
	touch_pause.flat = true
	touch_pause.focus_mode = Control.FOCUS_NONE
	touch_pause.alignment = HORIZONTAL_ALIGNMENT_RIGHT
	touch_pause.add_theme_font_override("font", f_ui)
	touch_pause.add_theme_font_size_override("font_size", 20)
	for st in ["font_color", "font_hover_color", "font_focus_color"]:
		touch_pause.add_theme_color_override(st, Color(IVORY, 0.6))
	touch_pause.add_theme_color_override("font_pressed_color", IVORY)
	touch_pause.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	touch_pause.position = Vector2(-200, 84)
	touch_pause.size = Vector2(140, 64)
	touch_pause.pressed.connect(func():
		var ev := InputEventAction.new()
		ev.action = "pause"
		ev.pressed = true
		Input.parse_input_event(ev))
	hud.add_child(touch_pause)
	touch.blocked.append(touch_pause)
	Game.touch_mode_changed.connect(_apply_touch_mode)

	announce = VBoxContainer.new()
	announce.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	announce.alignment = BoxContainer.ALIGNMENT_CENTER
	announce.offset_left = -400
	announce.offset_right = 400
	announce.offset_top = -250
	announce.offset_bottom = -130
	announce.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.add_child(announce)
	var a1 := _label("", f_ui, 16, Color(IVORY, 0.6))
	a1.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var a2 := _label("", _font(500, 5), 46, IVORY)
	a2.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	announce.add_child(a1)
	announce.add_child(a2)
	announce.modulate.a = 0.0
	hud.modulate.a = 0.0
	hud.visible = false


func set_level(i: int, name_: String, route: Route) -> void:
	hud_level.text = "%02d   %s" % [i + 1, name_]
	progress.setup(route)


func set_time(t: float) -> void:
	hud_time.text = Game.format_time(t)
	hud_time.visible = Game.settings.show_timer


func set_progress(f: float) -> void:
	progress.set_value(f)


func pulse_progress() -> void:
	progress.pulse()


func show_hud() -> void:
	hud.visible = true
	var tw := create_tween()
	tw.tween_property(hud, "modulate:a", 1.0, 1.0).set_trans(Tween.TRANS_SINE).set_delay(0.6)
	hud_hint.modulate.a = 1.0
	var th := create_tween()
	th.tween_interval(7.0)
	th.tween_property(hud_hint, "modulate:a", 0.0, 2.0)


func hide_hud() -> void:
	var tw := create_tween()
	tw.tween_property(hud, "modulate:a", 0.0, 0.5)
	tw.tween_callback(func(): hud.visible = false)


func announce_level(i: int, name_: String) -> void:
	(announce.get_child(0) as Label).text = "level %02d" % (i + 1)
	(announce.get_child(1) as Label).text = name_
	announce.modulate.a = 0.0
	var base_y := announce.position.y
	announce.position.y = base_y + 10.0
	var tw := create_tween()
	tw.tween_interval(0.9)
	tw.tween_property(announce, "modulate:a", 1.0, 0.8).set_trans(Tween.TRANS_SINE)
	tw.parallel().tween_property(announce, "position:y", base_y, 1.0).set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
	tw.tween_interval(1.4)
	tw.tween_property(announce, "modulate:a", 0.0, 0.9).set_trans(Tween.TRANS_SINE)


func set_falling(f: bool) -> void:
	var tw := create_tween()
	tw.tween_method(func(v): vignette_mat.set_shader_parameter("fall", v), 1.0 - float(f), float(f), 0.6)


# ---------------------------------------------------------------------------
# Completion, pause, overlays
# ---------------------------------------------------------------------------

func _build_overlays() -> void:
	complete = VBoxContainer.new()
	# Upper third, centred: clear of the ball and the goal ring.
	complete.set_anchors_preset(Control.PRESET_CENTER_TOP)
	complete.custom_minimum_size = Vector2(800, 200)
	complete.offset_left = -400
	complete.offset_right = 400
	complete.offset_top = 96
	complete.alignment = BoxContainer.ALIGNMENT_CENTER
	complete.add_theme_constant_override("separation", 6)
	complete.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(complete)
	for spec in [["", f_ui, 16, Color(WARM, 0.85)], ["", _font(500, 5), 50, IVORY], ["", f_light, 24, Color(IVORY, 0.75)], ["", f_ui, 15, Color(WARM, 0.9)]]:
		var l := _label(spec[0], spec[1], spec[2], spec[3])
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		complete.add_child(l)
	complete.modulate.a = 0.0
	complete.visible = false


func show_complete(i: int, name_: String, t: float, best: bool, falls_: int) -> void:
	(complete.get_child(0) as Label).text = "level %02d complete" % (i + 1)
	(complete.get_child(1) as Label).text = name_
	(complete.get_child(2) as Label).text = Game.format_time(t) + ("" if falls_ == 0 else "    ·    %d %s" % [falls_, "fall" if falls_ == 1 else "falls"])
	(complete.get_child(3) as Label).text = "new best" if best else ""
	complete.visible = true
	complete.position.y = 116
	var tw := create_tween().set_ignore_time_scale(true)
	tw.tween_property(complete, "modulate:a", 1.0, 0.7).set_trans(Tween.TRANS_SINE).set_delay(0.35)
	tw.parallel().tween_property(complete, "position:y", 96.0, 0.9).set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT).set_delay(0.35)
	var th := create_tween().set_ignore_time_scale(true)
	th.tween_property(hud, "modulate:a", 0.25, 0.6)


func hide_complete() -> void:
	var tw := create_tween().set_ignore_time_scale(true)
	tw.tween_property(complete, "modulate:a", 0.0, 0.5).set_trans(Tween.TRANS_SINE)
	tw.tween_callback(func(): complete.visible = false)
	var th := create_tween()
	th.tween_property(hud, "modulate:a", 1.0, 0.6).set_delay(1.4)


func _build_pause() -> void:
	pause = _full(Control.new())
	pause.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(pause)
	var dim := ColorRect.new()
	dim.color = Color(0.06, 0.09, 0.11, 0.55)
	_full(dim)
	pause.add_child(dim)
	pause_box = VBoxContainer.new()
	pause_box.set_anchors_preset(Control.PRESET_CENTER_LEFT)
	pause_box.position = Vector2(170, -170)
	pause_box.add_theme_constant_override("separation", 8)
	pause.add_child(pause_box)
	pause_box.add_child(_label("paused", _font(520, 4), 52, IVORY))
	var sp := Control.new()
	sp.custom_minimum_size = Vector2(0, 14)
	pause_box.add_child(sp)
	for item in [["resume", func(): resume_pressed.emit()], ["restart", func(): restart_pressed.emit()],
			["levels", func(): _pause_panel(levels_panel)], ["settings", func(): _pause_panel(settings_panel)],
			["main menu", func(): menu_pressed.emit()]]:
		var b := _text_button(item[0], 22)
		b.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		b.pressed.connect(item[1])
		pause_box.add_child(b)
	pause.visible = false


func _pause_panel(p: Control) -> void:
	if p == levels_panel:
		_refresh_levels()
	_pause_panel_mode = true
	pause_box.visible = false
	panel_holder.reparent(pause)
	panel_holder.position = pause_box.position
	panel_holder.set_anchors_preset(Control.PRESET_CENTER_LEFT)
	panel_holder.position = Vector2(170, -190)
	for q in [levels_panel, settings_panel, credits_panel]:
		q.visible = false
	p.visible = true
	p.modulate.a = 1.0
	_current_panel = p
	_focus_first(p)


func show_pause() -> void:
	pause.visible = true
	pause_box.visible = true
	pause.modulate.a = 0.0
	var tw := create_tween()
	tw.tween_property(pause, "modulate:a", 1.0, 0.25).set_trans(Tween.TRANS_SINE)
	_focus_first(pause_box)


func hide_pause() -> void:
	if _pause_panel_mode:
		_back_to_main()
	var tw := create_tween()
	tw.tween_property(pause, "modulate:a", 0.0, 0.2).set_trans(Tween.TRANS_SINE)
	tw.tween_callback(func(): pause.visible = false)


func _build_veil() -> void:
	veil = ColorRect.new()
	_full(veil)
	veil_mat = ShaderMaterial.new()
	veil_mat.shader = load("res://shaders/veil.gdshader")
	veil_mat.set_shader_parameter("clouds", Mats.clouds())
	veil_mat.set_shader_parameter("progress", 0.0)
	veil.material = veil_mat
	veil.visible = false
	add_child(veil)


func _build_vignette() -> void:
	var v := ColorRect.new()
	_full(v)
	vignette_mat = ShaderMaterial.new()
	vignette_mat.shader = load("res://shaders/vignette.gdshader")
	v.material = vignette_mat
	add_child(v)


func veil_in(duration: float, then: Callable) -> void:
	veil.visible = true
	var tw := create_tween().set_ignore_time_scale(true)
	tw.tween_method(func(v): veil_mat.set_shader_parameter("progress", v), 0.0, 1.0, duration).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tw.tween_callback(then)


func veil_out(duration: float) -> void:
	var tw := create_tween().set_ignore_time_scale(true)
	tw.tween_interval(0.08)
	tw.tween_method(func(v): veil_mat.set_shader_parameter("progress", v), 1.0, 0.0, duration).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tw.tween_callback(func(): veil.visible = false)


func _apply_touch_mode() -> void:
	var t := Game.touch_mode
	hud_hint.text = "drag anywhere to roll" if t else "esc  pause      r  restart"
	touch_pause.visible = t
	if credits_keys:
		credits_keys.text = "drag anywhere  roll      pause  menu, restart" if t \
			else "wasd / arrows  roll      space  brake      r  restart      esc  pause"
