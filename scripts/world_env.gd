class_name WorldEnv
extends Node3D
## Lighting, sky, fog and layered mist. Everything here is chosen to work on
## the Compatibility renderer (WebGL 2): exponential + height fog, glow,
## a sky shader, shadowed directional key light and cheap transparent cards.

var env: Environment
var we: WorldEnvironment
var key: DirectionalLight3D
var fill: DirectionalLight3D
var mist_root: Node3D
var _layers: Array[MeshInstance3D] = []
var _cards: Array[MeshInstance3D] = []


func _ready() -> void:
	env = Environment.new()
	env.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	var sm := ShaderMaterial.new()
	sm.shader = load("res://shaders/sky.gdshader")
	sm.set_shader_parameter("clouds", Mats.clouds())
	sky.sky_material = sm
	sky.radiance_size = Sky.RADIANCE_SIZE_64
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.50, 0.56, 0.64)
	env.ambient_light_energy = 0.42
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = 0.94
	env.tonemap_white = 6.0
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_EXPONENTIAL
	env.fog_light_color = Color(0.205, 0.25, 0.30)
	env.fog_light_energy = 1.0
	env.fog_density = 0.017
	env.fog_sky_affect = 0.0
	env.fog_height = -6.0
	env.fog_height_density = 0.07
	env.glow_enabled = true
	env.glow_intensity = 0.7
	env.glow_strength = 1.0
	env.glow_bloom = 0.04
	env.glow_hdr_threshold = 0.95
	env.glow_hdr_scale = 2.0
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SCREEN
	env.set_glow_level(0, 0.0)
	env.set_glow_level(1, 0.6)
	env.set_glow_level(2, 1.0)
	env.set_glow_level(3, 0.8)
	env.set_glow_level(4, 0.5)
	env.adjustment_enabled = true
	env.adjustment_contrast = 1.06
	env.adjustment_saturation = 0.92
	we = WorldEnvironment.new()
	we.environment = env
	add_child(we)

	key = DirectionalLight3D.new()
	key.light_color = Color(1.0, 0.95, 0.88)
	key.light_energy = 1.25
	key.shadow_enabled = true
	key.shadow_blur = 3.2
	key.shadow_opacity = 0.82
	key.shadow_bias = 0.04
	key.shadow_reverse_cull_face = true
	key.shadow_normal_bias = 0.8
	key.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	key.directional_shadow_max_distance = 34.0
	key.directional_shadow_split_1 = 0.22
	key.directional_shadow_fade_start = 0.85
	add_child(key)

	fill = DirectionalLight3D.new()
	fill.light_color = Color(0.62, 0.72, 0.85)
	fill.light_energy = 0.32
	fill.shadow_enabled = false
	fill.rotation = Vector3(deg_to_rad(-20.0), deg_to_rad(35.0), 0.0)
	add_child(fill)
	set_light_heading(0.0)

	mist_root = Node3D.new()
	add_child(mist_root)
	_build_mist()
	apply_quality(Game.settings.quality)
	Game.settings_changed.connect(func(): apply_quality(Game.settings.quality))


func _build_mist() -> void:
	var depths := [-7.0, -15.0, -27.0, -44.0]
	var opac := [0.16, 0.3, 0.5, 0.75]
	for i in range(depths.size()):
		var mi := MeshInstance3D.new()
		var pm := PlaneMesh.new()
		pm.size = Vector2(900, 900)
		mi.mesh = pm
		var m := ShaderMaterial.new()
		m.shader = load("res://shaders/mist_layer.gdshader")
		m.set_shader_parameter("clouds", Mats.clouds())
		m.set_shader_parameter("opacity", opac[i])
		m.set_shader_parameter("scale", 0.010 + i * 0.002)
		m.set_shader_parameter("drift", Vector2(0.004 + i * 0.001, 0.0015 - i * 0.0007))
		m.set_shader_parameter("color", Color(0.25, 0.30, 0.36).lerp(Color(0.13, 0.17, 0.21), float(i) / 3.0))
		m.render_priority = -i
		mi.material_override = m
		mi.position.y = depths[i]
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mist_root.add_child(mi)
		_layers.append(mi)


## Fog cards drifting between the architecture, placed around the level.
func populate_cards(points: Array, base_y: float, seed_: int) -> void:
	for c in _cards:
		c.queue_free()
	_cards.clear()
	if points.is_empty():
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_
	var count := 22 if Game.settings.quality == "high" else (14 if Game.settings.quality == "medium" else 6)
	var q := QuadMesh.new()
	q.size = Vector2(1, 1)
	for i in range(count):
		var anchor: Vector3 = points[rng.randi() % points.size()]
		var ang := rng.randf() * TAU
		var d := rng.randf_range(14.0, 70.0)
		var mi := MeshInstance3D.new()
		mi.mesh = q
		var m := ShaderMaterial.new()
		m.shader = load("res://shaders/mist_card.gdshader")
		m.set_shader_parameter("clouds", Mats.clouds())
		m.set_shader_parameter("seed", rng.randf() * 10.0)
		m.set_shader_parameter("opacity", rng.randf_range(0.18, 0.4))
		mi.material_override = m
		var s := rng.randf_range(18.0, 46.0)
		mi.scale = Vector3(s * 1.6, s * 0.7, 1.0)
		mi.position = anchor + Vector3(sin(ang) * d, rng.randf_range(-14.0, 2.0), cos(ang) * d)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mist_root.add_child(mi)
		_cards.append(mi)


## Back-light the course: the key comes from ahead of the start heading so
## the ball's shadow falls toward the camera, as in the concept art.
func set_light_heading(yaw: float) -> void:
	key.rotation = Vector3(deg_to_rad(-34.0), yaw + PI + 0.62, 0.0)
	fill.rotation = Vector3(deg_to_rad(-25.0), yaw - 0.5, 0.0)


func set_base(y: float) -> void:
	env.fog_height = y - 5.0
	var depths := [-7.0, -15.0, -27.0, -44.0]
	for i in range(_layers.size()):
		_layers[i].position.y = y + depths[i]


func follow(cam_pos: Vector3) -> void:
	# Keep the mist planes centred under the camera so they never end.
	for l in _layers:
		l.position.x = cam_pos.x
		l.position.z = cam_pos.z


func apply_quality(q: String) -> void:
	match q:
		"high":
			key.shadow_enabled = true
			key.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
			env.glow_enabled = true
			get_viewport().msaa_3d = Viewport.MSAA_4X
			RenderingServer.directional_shadow_atlas_set_size(4096, true)
			for l in _layers:
				l.visible = true
		"medium":
			key.shadow_enabled = true
			key.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
			env.glow_enabled = true
			get_viewport().msaa_3d = Viewport.MSAA_2X
			RenderingServer.directional_shadow_atlas_set_size(2048, true)
			for i in range(_layers.size()):
				_layers[i].visible = i != 0
		"low":
			key.shadow_enabled = true
			key.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
			env.glow_enabled = false
			get_viewport().msaa_3d = Viewport.MSAA_DISABLED
			RenderingServer.directional_shadow_atlas_set_size(1024, true)
			for i in range(_layers.size()):
				_layers[i].visible = i == 1 or i == 3
