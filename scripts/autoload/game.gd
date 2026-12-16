extends Node
## Global state: level registry, input map, settings and persistent progress.

signal settings_changed

const SAVE_PATH := "user://brink_save.cfg"

const LEVELS := [
	{"name": "first steps", "script": "res://levels/level_01.gd"},
	{"name": "the curve", "script": "res://levels/level_02.gd"},
	{"name": "narrow", "script": "res://levels/level_03.gd"},
	{"name": "descent", "script": "res://levels/level_04.gd"},
	{"name": "islands", "script": "res://levels/level_05.gd"},
	{"name": "spiral", "script": "res://levels/level_06.gd"},
	{"name": "motion", "script": "res://levels/level_07.gd"},
	{"name": "rotation", "script": "res://levels/level_08.gd"},
	{"name": "friction", "script": "res://levels/level_09.gd"},
	{"name": "elevation", "script": "res://levels/level_10.gd"},
	{"name": "precision", "script": "res://levels/level_11.gd"},
	{"name": "the brink", "script": "res://levels/level_12.gd"},
]

const BALL_COLORS := {
	"pearl": Color(0.95, 0.925, 0.89),
	"frost": Color(0.80, 0.87, 0.93),
	"lavender": Color(0.86, 0.83, 0.93),
	"sage": Color(0.83, 0.89, 0.83),
	"rose": Color(0.94, 0.84, 0.84),
}

var progress := {
	"unlocked": 1,
	"completed": {},
	"best": {},
	"falls": {},
}

var settings := {
	"master": 0.85,
	"music": 0.6,
	"sfx": 0.8,
	"quality": "high",
	"ball": "pearl",
	"fullscreen": false,
	"show_timer": true,
}

var storage_ok := true

## True on phones and tablets, or once the player touches the screen; false
## again as soon as they press a key. The UI swaps hints and shows the stick.
var touch_mode := false
signal touch_mode_changed


func _ready() -> void:
	_setup_input()
	touch_mode = _coarse_pointer()
	if touch_mode:
		# Larger type and buttons for fingers; 3D rendering is unaffected.
		get_tree().root.content_scale_factor = 1.3
	load_data()


func _coarse_pointer() -> bool:
	if OS.has_feature("web"):
		return bool(JavaScriptBridge.eval("window.matchMedia('(pointer: coarse)').matches", true))
	return OS.has_feature("mobile")


func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch and not touch_mode:
		set_touch_mode(true)
	elif event is InputEventKey and event.pressed and not event.echo and touch_mode:
		set_touch_mode(false)


func set_touch_mode(on: bool) -> void:
	if touch_mode == on:
		return
	touch_mode = on
	touch_mode_changed.emit()


func _setup_input() -> void:
	var map := {
		"forward": [KEY_W, KEY_UP],
		"back": [KEY_S, KEY_DOWN],
		"left": [KEY_A, KEY_LEFT],
		"right": [KEY_D, KEY_RIGHT],
		"brake": [KEY_SPACE, KEY_SHIFT],
		"pause": [KEY_ESCAPE, KEY_P],
		"restart": [KEY_R],
	}
	for action in map:
		if not InputMap.has_action(action):
			InputMap.add_action(action, 0.2)
		for key in map[action]:
			var ev := InputEventKey.new()
			ev.physical_keycode = key
			InputMap.action_add_event(action, ev)
	# Gamepad support comes almost for free.
	var pad := {
		"forward": JOY_AXIS_LEFT_Y, "back": JOY_AXIS_LEFT_Y,
		"left": JOY_AXIS_LEFT_X, "right": JOY_AXIS_LEFT_X,
	}
	for action in pad:
		var jm := InputEventJoypadMotion.new()
		jm.axis = pad[action]
		jm.axis_value = -1.0 if action in ["forward", "left"] else 1.0
		InputMap.action_add_event(action, jm)
	var jb := InputEventJoypadButton.new()
	jb.button_index = JOY_BUTTON_START
	InputMap.action_add_event("pause", jb)


func level_count() -> int:
	return LEVELS.size()


func level_name(i: int) -> String:
	return LEVELS[i].name


func is_unlocked(i: int) -> bool:
	return i < int(progress.unlocked)


func complete_level(i: int, time: float, falls: int) -> bool:
	var key := str(i)
	var best := false
	progress.completed[key] = true
	if not progress.best.has(key) or time < float(progress.best[key]):
		progress.best[key] = time
		best = true
	progress.falls[key] = falls
	progress.unlocked = clampi(maxi(int(progress.unlocked), i + 2), 1, LEVELS.size())
	save_data()
	return best


func best_time(i: int) -> float:
	return float(progress.best.get(str(i), -1.0))


func set_setting(key: String, value) -> void:
	settings[key] = value
	apply_settings()
	save_data()
	settings_changed.emit()


func apply_settings() -> void:
	_bus_volume("Master", settings.master)
	_bus_volume("Music", settings.music)
	_bus_volume("SFX", settings.sfx)
	if not OS.has_feature("web"):
		var mode := DisplayServer.WINDOW_MODE_FULLSCREEN if settings.fullscreen else DisplayServer.WINDOW_MODE_WINDOWED
		if DisplayServer.window_get_mode() != mode and DisplayServer.get_name() != "headless":
			DisplayServer.window_set_mode(mode)


func _bus_volume(bus: String, v: float) -> void:
	var idx := AudioServer.get_bus_index(bus)
	if idx >= 0:
		AudioServer.set_bus_volume_db(idx, linear_to_db(maxf(v, 0.0001)))
		AudioServer.set_bus_mute(idx, v <= 0.001)


func load_data() -> void:
	var cfg := ConfigFile.new()
	var err := cfg.load(SAVE_PATH)
	if err == OK:
		for k in progress.keys():
			progress[k] = cfg.get_value("progress", k, progress[k])
		for k in settings.keys():
			settings[k] = cfg.get_value("settings", k, settings[k])
	elif err == ERR_FILE_NOT_FOUND:
		if touch_mode:
			settings.quality = "medium"   # phones: a gentler first impression
	else:
		storage_ok = false


func save_data() -> void:
	var cfg := ConfigFile.new()
	for k in progress.keys():
		cfg.set_value("progress", k, progress[k])
	for k in settings.keys():
		cfg.set_value("settings", k, settings[k])
	if cfg.save(SAVE_PATH) != OK:
		storage_ok = false


static func format_time(t: float) -> String:
	if t < 0.0:
		return "—"
	var m := int(t / 60.0)
	var s := fmod(t, 60.0)
	return "%d:%05.2f" % [m, s]
