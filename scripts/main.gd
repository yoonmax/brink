extends Node
## Game flow: title screen → intro glide → play → fall / respawn → goal →
## seamless transition to the next level.

enum State { BOOT, MENU, INTRO, PLAY, FALL, COMPLETE, TRANSITION }

var state := State.BOOT
var world: Node3D
var env: WorldEnv
var cam: CameraRig
var ball: Ball
var level: LevelBase
var ui: GameUI
var bot: Bot
var shadow_blob: MeshInstance3D
var warm_blob: MeshInstance3D

var level_index := 0
var level_time := 0.0
var falls := 0
var respawn_point := Vector3.ZERO
var respawn_yaw := 0.0
var _state_t := 0.0
var _fall_started := false
var _args := {}
var _test_results: Array = []
var _test_mode := false
var _attract := false


func _ready() -> void:
	_parse_args()
	world = Node3D.new()
	world.name = "World"
	add_child(world)
	env = WorldEnv.new()
	world.add_child(env)
	ball = Ball.new()
	ball.name = "Ball"
	world.add_child(ball)
	ball.landed.connect(_on_landed)
	cam = CameraRig.new()
	cam.ball = ball
	world.add_child(cam)
	cam.make_current()
	_make_blobs()
	bot = Bot.new()
	ui = GameUI.new()
	add_child(ui)
	ui.begin_pressed.connect(_on_begin)
	ui.level_chosen.connect(_on_level_chosen)
	ui.resume_pressed.connect(_resume)
	ui.restart_pressed.connect(_restart_level)
	ui.menu_pressed.connect(_to_menu)
	Game.apply_settings()
	if _args.has("touch"):
		Game.set_touch_mode(true)
	if _args.has("noshadow"):
		env.key.shadow_enabled = false
	if _args.has("noglow"):
		env.env.glow_enabled = false
	if _args.has("quality"):
		env.apply_quality(str(_args.quality))
	if _args.has("nomist"):
		for l in env._layers:
			l.visible = false
	if _args.has("nofog"):
		env.env.fog_enabled = false
	if _args.has("msaa"):
		get_viewport().msaa_3d = int(_args.msaa) as Viewport.MSAA
	if _args.has("scale"):
		get_viewport().scaling_3d_scale = float(_args.scale)
	if _args.has("fps"):
		var lbl := Label.new()
		lbl.position = Vector2(12, 12)
		add_child(lbl)
		get_tree().process_frame.connect(func(): lbl.text = "%d fps  process %.1f ms  physics %.1f ms  nav %.1f" % [Engine.get_frames_per_second(), Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0, Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0, Performance.get_monitor(Performance.TIME_NAVIGATION_PROCESS) * 1000.0])

	if _args.has("test"):
		_test_mode = true
		_run_tests()
		return
	var start_level := clampi(int(Game.progress.unlocked) - 1, 0, Game.level_count() - 1)
	if _args.has("level"):
		start_level = clampi(int(_args.level) - 1, 0, Game.level_count() - 1)
	load_level(start_level)
	if _args.has("play") or _args.has("bot"):
		ui.hide_menu(true)
		_start_intro(true)
		if _args.has("bot"):
			ball.use_bot = true
	else:
		_enter_menu()
		if _args.has("panel"):
			get_tree().create_timer(2.5).timeout.connect(func(): ui.call("_show_" + str(_args.panel)))
	if _args.has("shot"):
		_schedule_shot()


func _parse_args() -> void:
	for a in OS.get_cmdline_user_args():
		var s: String = a.trim_prefix("--")
		var kv := s.split("=", true, 1)
		_args[kv[0]] = kv[1] if kv.size() > 1 else "1"


func _make_blobs() -> void:
	shadow_blob = MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(1.7, 1.7)
	shadow_blob.mesh = q
	var sm := ShaderMaterial.new()
	sm.shader = load("res://shaders/contact_shadow.gdshader")
	shadow_blob.material_override = sm
	shadow_blob.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	world.add_child(shadow_blob)
	warm_blob = MeshInstance3D.new()
	var q2 := QuadMesh.new()
	q2.size = Vector2(1.5, 1.5)
	warm_blob.mesh = q2
	warm_blob.material_override = Mats.halo(Color(1.0, 0.82, 0.62), 0.10)
	warm_blob.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	world.add_child(warm_blob)
	for b in [shadow_blob, warm_blob]:
		b.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF


# ---------------------------------------------------------------------------
# Level management
# ---------------------------------------------------------------------------

func load_level(i: int) -> void:
	if level:
		level.queue_free()
		world.remove_child(level)
		level = null
	level_index = i
	var script: GDScript = load(Game.LEVELS[i].script)
	level = script.new()
	level.name = "Level%02d" % (i + 1)
	world.add_child(level)
	level.setup(i)
	level.goal_reached.connect(_on_goal)
	level.checkpoint_reached.connect(_on_checkpoint)
	env.set_base(level.base_y)
	env.set_light_heading(level.light_yaw if level.light_yaw != INF else level.start_yaw)
	var pts: Array = []
	for k in range(0, level.route.points.size(), 6):
		pts.append(level.route.points[k])
	env.populate_cards(pts, level.base_y, 33 + i)
	cam.route = level.route
	respawn_point = level.start_pos
	respawn_yaw = level.start_yaw
	ball.reset_to(level.start_pos)
	ball.input_enabled = false
	level.route.reset_to(level.start_pos)
	bot.reset(level)
	level_time = 0.0
	falls = 0
	ui.set_level(i, Game.level_name(i), level.route)


func _enter_menu() -> void:
	state = State.MENU
	ball.input_enabled = false
	ball.use_bot = false
	cam.start_orbit(_menu_center(), _menu_params())
	ui.show_menu()


func _menu_center() -> Vector3:
	if level.menu_view.has("center"):
		return level.menu_view.center
	return level.route.point_at(level.route.length * 0.35)


func _menu_params() -> Dictionary:
	var p := {
		"radius": 15.0, "height": 6.0, "speed": 0.03,
		"yaw0": level.start_yaw + 0.9, "look": Vector3(0, -1.0, 0),
	}
	p.merge(level.menu_view, true)
	return p


func _on_begin() -> void:
	if state != State.MENU:
		return
	Sfx.play("begin", -4.0)
	Sfx.start_music()
	ui.hide_menu()
	_start_intro(false)


func _on_level_chosen(i: int) -> void:
	get_tree().paused = false
	Sfx.start_music()
	_transition_to_level(i, false)


func _start_intro(fast: bool) -> void:
	state = State.INTRO
	_state_t = 0.0
	ball.input_enabled = false
	cam.snap_behind(level.start_pos, level.start_yaw)
	var target := cam.global_transform
	var from: Transform3D
	if cam.mode == CameraRig.Mode.ORBIT and not fast:
		from = cam.orbit_transform(cam._orbit_time)
	else:
		# Pull back high above the course, then glide down behind the ball.
		var back := Vector3(sin(level.start_yaw), 0, cos(level.start_yaw))
		var p := level.start_pos + back * 15.0 + Vector3.UP * 9.0
		from = Transform3D(Basis(), p).looking_at(level.start_pos + Vector3.UP * 0.4 - back * 6.0, Vector3.UP)
	cam.cinematic(target, 0.9 if fast else 2.0, from)
	ball.material.set_shader_parameter("materialize", 0.0)
	var tw := create_tween()
	tw.tween_interval(0.5 if fast else 1.1)
	tw.tween_callback(func(): Sfx.play("materialize", -8.0))
	tw.tween_method(func(v): ball.material.set_shader_parameter("materialize", v), 0.0, 1.0, 0.7).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	ui.show_hud()
	ui.announce_level(level_index, Game.level_name(level_index))


func _transition_to_level(i: int, from_goal: bool) -> void:
	state = State.TRANSITION
	ball.input_enabled = false
	ui.hide_menu(true)
	ui.veil_in(0.7, func():
		Sfx.silence_roll()
		load_level(i)
		cam.mode = CameraRig.Mode.FOLLOW
		_start_intro(false)
		ui.veil_out(0.9)
	)


func _restart_level() -> void:
	get_tree().paused = false
	ui.hide_pause()
	_transition_to_level(level_index, false)


func _to_menu() -> void:
	get_tree().paused = false
	ui.hide_pause()
	state = State.TRANSITION
	ui.veil_in(0.6, func():
		Sfx.silence_roll()
		load_level(level_index)
		ui.hide_hud()
		_enter_menu()
		ui.veil_out(0.8)
	)


func _resume() -> void:
	get_tree().paused = false
	ui.hide_pause()


# ---------------------------------------------------------------------------
# Main loop
# ---------------------------------------------------------------------------

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("pause") and state in [State.PLAY, State.INTRO, State.FALL]:
		if get_tree().paused:
			_resume()
		else:
			get_tree().paused = true
			ui.show_pause()
	elif event.is_action_pressed("restart") and state == State.PLAY and not get_tree().paused:
		_respawn_now()


func _process(delta: float) -> void:
	_state_t += delta
	_poll_shot()
	_update_blobs()
	env.follow(cam.global_position)
	match state:
		State.INTRO:
			if cam.cinematic_done():
				cam.mode = CameraRig.Mode.FOLLOW
				cam.snap_behind(ball.global_position, level.start_yaw)
				state = State.PLAY
				_state_t = 0.0
				ball.input_enabled = true
		State.PLAY:
			level_time += delta
			ui.set_time(level_time)
			ui.set_progress(level.route.fraction())
			_check_fall()
		State.FALL:
			_update_fall()
	var surf := ball.surface
	var fall_speed := maxf(-ball.linear_velocity.y, 0.0) if state == State.FALL else 0.0
	if state in [State.PLAY, State.FALL, State.INTRO, State.COMPLETE]:
		Sfx.set_roll(ball.angular_velocity.length() * Ball.RADIUS, ball.grounded, surf, fall_speed)
	else:
		Sfx.set_roll(0.0, false, surf, 0.0)


var _trace_t := 0.0


func _physics_process(delta: float) -> void:
	if ball.use_bot and level and state == State.PLAY:
		bot.update(ball, level, delta)
		if _args.has("trace"):
			_trace_t += delta
			if _trace_t > float(_args.get("trace_dt", "1.0")):
				_trace_t = 0.0
				for m in level.walk_root.get_children():
					if m is Rotator:
						print("   rot yaw=", snappedf(wrapf((m as Rotator).rotation.y, -PI, PI), 0.01), " left=", snappedf((m as Rotator).rest_time_left(), 0.1), " resting=", (m as Rotator).resting(0.0))
					if m is Mover:
						print("   mover t=", snappedf((m as Mover).t, 0.1), " pos=", (m as Mover).position.snapped(Vector3.ONE * 0.1), " at_a=", (m as Mover).at_a(1.0))
				print("t=", snappedf(level_time, 0.1), " pos=", ball.global_position.snapped(Vector3.ONE * 0.1), " wi=", bot.wi, "/", level.route.points.size(), " hold=", bot.holding, bot.hold_index, " jh..", Array(level.route.points.slice(bot.wi, bot.wi+8)).map(func(q): return q.snapped(Vector3.ONE*0.1)), " in=", ball.bot_input.snapped(Vector2.ONE * 0.01), " v=", snappedf(ball.speed, 0.1))


func _update_blobs() -> void:
	var bp := ball.get_global_transform_interpolated().origin
	var space := ball.get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.create(bp, bp + Vector3.DOWN * 6.0, 1)
	var hit := space.intersect_ray(q)
	if hit.is_empty() or state == State.FALL:
		shadow_blob.visible = false
		warm_blob.visible = false
		return
	var h: float = bp.y - (hit.position as Vector3).y
	var n: Vector3 = hit.normal
	var b := Basis.looking_at(-n, Vector3.FORWARD if absf(n.y) < 0.99 else Vector3.FORWARD)
	b = Basis(Quaternion(Vector3.BACK, n))
	var fade := clampf(1.0 - (h - 0.5) / 3.0, 0.0, 1.0)
	shadow_blob.visible = fade > 0.01
	warm_blob.visible = fade > 0.01
	shadow_blob.global_transform = Transform3D(b, hit.position + n * 0.008)
	warm_blob.global_transform = Transform3D(b, hit.position + n * 0.01)
	var s := 1.0 + (h - 0.5) * 0.5
	shadow_blob.scale = Vector3.ONE * s
	(shadow_blob.material_override as ShaderMaterial).set_shader_parameter("strength", 0.42 * fade)
	(warm_blob.material_override as ShaderMaterial).set_shader_parameter("intensity", 0.10 * fade)


func _check_fall() -> void:
	var y := ball.global_position.y
	if y < ball.last_ground_y - 3.5 or y < level.kill_y:
		_begin_fall()


func _begin_fall() -> void:
	if _args.has("trace"):
		print("FALL at ", ball.global_position.snapped(Vector3.ONE * 0.1), " wi=", bot.wi, " hold=", bot.holding, bot.hold_index, " jh..", Array(level.route.points.slice(bot.wi, bot.wi+8)).map(func(q): return q.snapped(Vector3.ONE*0.1)), " last_ground=", ball.last_ground_pos.snapped(Vector3.ONE * 0.1), " t=", snappedf(level_time, 0.1))
	state = State.FALL
	_state_t = 0.0
	ball.input_enabled = false
	cam.begin_fall()
	falls += 1
	Sfx.play("fall", -6.0)
	ui.set_falling(true)


func _update_fall() -> void:
	if _state_t > 1.15 and not _fall_started:
		_fall_started = true
		ui.veil_in(0.35, func():
			_respawn_now()
			ui.veil_out(0.55)
		)


func _respawn_now() -> void:
	_fall_started = false
	ui.set_falling(false)
	Sfx.silence_roll()
	ball.reset_to(respawn_point)
	level.route.reset_to(respawn_point)
	bot.reset(level, respawn_point)
	cam.mode = CameraRig.Mode.FOLLOW
	cam.snap_behind(respawn_point, respawn_yaw)
	cam.yaw = level.route.heading_at_progress()
	cam.yaw_target = cam.yaw
	cam.snap_behind(respawn_point, cam.yaw)
	ball.material.set_shader_parameter("materialize", 0.0)
	var tw := create_tween()
	tw.tween_method(func(v): ball.material.set_shader_parameter("materialize", v), 0.0, 1.0, 0.45).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	Sfx.play("materialize", -10.0)
	state = State.PLAY
	ball.input_enabled = true


func _on_checkpoint(cp: Checkpoint) -> void:
	respawn_point = cp.spawn_point()
	respawn_yaw = cam.yaw
	Sfx.play("chime", -6.0)
	ui.pulse_progress()


func _on_landed(impact: float) -> void:
	if state in [State.PLAY, State.INTRO]:
		Sfx.play("thud", linear_to_db(clampf(impact / 8.0, 0.08, 1.0)) - 3.0, randf_range(0.92, 1.06))


func _on_goal() -> void:
	if state != State.PLAY:
		return
	state = State.COMPLETE
	ball.input_enabled = false
	level.goal.celebrate()
	Sfx.play("goal", -3.0)
	Sfx.duck_music(-8.0, 3.0)
	var t := level_time
	if _test_mode:
		_test_results.append({"level": level_index + 1, "time": t, "falls": falls, "ok": true})
		_next_test()
		return
	var best := Game.complete_level(level_index, t, falls)
	# A brief, gentle slow-down as the ring resolves.
	Engine.time_scale = 0.45
	var tw := create_tween().set_ignore_time_scale(true)
	tw.tween_method(func(v): Engine.time_scale = v, 0.45, 1.0, 1.2).set_trans(Tween.TRANS_SINE).set_delay(0.5)
	ui.show_complete(level_index, Game.level_name(level_index), t, best, falls)
	var next := level_index + 1
	var tw2 := create_tween().set_ignore_time_scale(true)
	tw2.tween_interval(2.8)
	tw2.tween_callback(func():
		ui.hide_complete()
		if next >= Game.level_count():
			_finale()
		else:
			_transition_to_level(next, true)
	)


func _finale() -> void:
	state = State.TRANSITION
	ui.veil_in(1.0, func():
		load_level(0)
		ui.hide_hud()
		_enter_menu()
		ui.show_finale()
		ui.veil_out(1.4)
	)


# ---------------------------------------------------------------------------
# Dev: screenshots & automated playthroughs
# ---------------------------------------------------------------------------

var _shot_at := -1.0
var _shot_taken := false


func _schedule_shot() -> void:
	# macOS skips drawing occluded windows; keep the capture window visible.
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_ALWAYS_ON_TOP, true)
	_shot_at = Time.get_ticks_msec() / 1000.0 + float(_args.get("delay", "3.0"))


func _poll_shot() -> void:
	if _shot_at < 0.0 or _shot_taken or Time.get_ticks_msec() / 1000.0 < _shot_at:
		return
	_shot_taken = true
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	img.save_png(_args.shot)
	print("shot saved ", _args.shot)
	get_tree().quit()


func _run_tests() -> void:
	_test_results.clear()
	ui.visible = false
	var only := int(_args.get("level", "0"))
	_test_queue = []
	for i in range(Game.level_count()):
		if only == 0 or only == i + 1:
			_test_queue.append(i)
	_next_test()


var _test_queue: Array = []
var _test_timer: SceneTreeTimer


func _next_test() -> void:
	if _test_queue.is_empty():
		var ok := true
		print("\n=== brink. autopilot results ===")
		for r in _test_results:
			print("level %02d  %s  time %6.2fs  falls %d" % [r.level, "PASS" if r.ok else "FAIL", r.time, r.falls])
			ok = ok and r.ok
		print("ALL PASS" if ok else "SOME FAILED")
		if level:
			level.queue_free()
			level = null
		Mats.clear_cache()
		get_tree().quit.call_deferred(0 if ok else 1)
		return
	var i: int = _test_queue.pop_front()
	load_level(i)
	ball.use_bot = true
	cam.mode = CameraRig.Mode.FOLLOW
	cam.snap_behind(level.start_pos, level.start_yaw)
	state = State.PLAY
	ball.input_enabled = true
	var my := i
	var limit := float(_args.get("limit", "240"))
	get_tree().create_timer(limit, true, true).timeout.connect(func():
		if state != State.COMPLETE and level_index == my:
			_test_results.append({"level": my + 1, "time": level_time, "falls": falls, "ok": false})
			_next_test()
	)
