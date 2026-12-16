extends Node
## Audio: buses, one-shot effects, continuous rolling layers and music.

const DIR := "res://assets/audio/"
const ONE_SHOTS := ["thud", "chime", "goal", "ui_hover", "ui_click", "fall", "materialize", "begin", "tick"]

var _streams := {}
var _pool: Array[AudioStreamPlayer] = []
var _roll_stone: AudioStreamPlayer
var _roll_polished: AudioStreamPlayer
var _roll_rough: AudioStreamPlayer
var _wind: AudioStreamPlayer
var _music: AudioStreamPlayer
var _music_target := -6.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_setup_buses()
	for n in ONE_SHOTS:
		var s := _load(n)
		if s:
			_streams[n] = s
	for i in range(10):
		var p := AudioStreamPlayer.new()
		p.bus = "SFX"
		add_child(p)
		_pool.append(p)
	_roll_stone = _loop_player("roll_stone", "SFX")
	_roll_polished = _loop_player("roll_polished", "SFX")
	_roll_rough = _loop_player("roll_rough", "SFX")
	_wind = _loop_player("wind", "SFX")
	_music = _loop_player("music", "Music")
	Game.apply_settings()


func _setup_buses() -> void:
	for b in ["Music", "SFX"]:
		if AudioServer.get_bus_index(b) == -1:
			AudioServer.add_bus()
			var i := AudioServer.bus_count - 1
			AudioServer.set_bus_name(i, b)
			AudioServer.set_bus_send(i, "Master")
	# A gentle shared reverb gives the space its scale.
	var sfx := AudioServer.get_bus_index("SFX")
	if AudioServer.get_bus_effect_count(sfx) == 0:
		var rv := AudioEffectReverb.new()
		rv.room_size = 0.75
		rv.damping = 0.55
		rv.wet = 0.16
		rv.dry = 1.0
		rv.spread = 0.8
		AudioServer.add_bus_effect(sfx, rv)


func _load(n: String) -> AudioStream:
	for ext in [".ogg", ".wav"]:
		var p: String = DIR + n + ext
		if ResourceLoader.exists(p):
			return load(p)
	return null


func _loop_player(n: String, bus: String) -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	p.bus = bus
	p.stream = _load(n)
	if p.stream is AudioStreamOggVorbis:
		(p.stream as AudioStreamOggVorbis).loop = true
	elif p.stream is AudioStreamWAV:
		(p.stream as AudioStreamWAV).loop_mode = AudioStreamWAV.LOOP_FORWARD
	p.volume_db = -80.0
	add_child(p)
	return p


func play(n: String, volume_db: float = 0.0, pitch: float = 1.0) -> void:
	if not _streams.has(n):
		return
	for p in _pool:
		if not p.playing:
			p.stream = _streams[n]
			p.volume_db = volume_db
			p.pitch_scale = pitch
			p.play()
			return


## Continuous rolling layers, crossfaded by surface and scaled by speed.
func set_roll(speed: float, grounded: bool, surface: String, falling_speed: float = 0.0) -> void:
	var s := clampf(speed / 10.0, 0.0, 1.0)
	var base := s * 1.0 if grounded else 0.0
	_drive(_roll_stone, base * (1.0 if surface == "stone" else 0.0), 0.75 + s * 0.5)
	_drive(_roll_polished, base * (1.0 if surface == "polished" else 0.0), 0.8 + s * 0.6)
	_drive(_roll_rough, base * (1.0 if surface == "rough" else 0.0), 0.7 + s * 0.45)
	var w := clampf(falling_speed / 22.0, 0.0, 1.0)
	_drive(_wind, w, 0.8 + w * 0.4)


func _drive(p: AudioStreamPlayer, amount: float, pitch: float) -> void:
	if p.stream == null:
		return
	var target := linear_to_db(maxf(amount, 0.0001)) - 4.0
	if amount > 0.003 and not p.playing:
		p.play(randf() * maxf(p.stream.get_length() - 0.1, 0.0))
	p.volume_db = lerpf(p.volume_db, target, 0.18)
	p.pitch_scale = lerpf(p.pitch_scale, pitch, 0.12)
	if p.playing and p.volume_db < -60.0 and amount <= 0.003:
		p.stop()


func silence_roll() -> void:
	for p in [_roll_stone, _roll_polished, _roll_rough, _wind]:
		if p:
			p.volume_db = -80.0
			p.stop()


func start_music() -> void:
	if _music.stream == null or _music.playing:
		return
	_music.volume_db = -40.0
	_music.play()
	var tw := create_tween()
	tw.tween_property(_music, "volume_db", _music_target, 6.0).set_trans(Tween.TRANS_SINE)


func duck_music(amount_db: float, time: float) -> void:
	if _music.playing:
		var tw := create_tween()
		tw.tween_property(_music, "volume_db", _music_target + amount_db, time * 0.25)
		tw.tween_property(_music, "volume_db", _music_target, time * 0.75)
