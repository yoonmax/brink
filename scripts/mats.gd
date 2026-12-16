class_name Mats
extends RefCounted
## Shared materials and the Blender architecture kit.

static var _cache := {}
static var _kit := {}
static var base_y := 0.0


static func noise() -> Texture2D:
	if not _cache.has("noise"):
		_cache.noise = load("res://assets/textures/noise.png")
	return _cache.noise


static func clouds() -> Texture2D:
	if not _cache.has("clouds"):
		_cache.clouds = load("res://assets/textures/clouds.png")
	return _cache.clouds


static func _stone_base() -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/stone.gdshader")
	m.set_shader_parameter("noise_tex", noise())
	m.set_shader_parameter("base_y", base_y)
	return m


## Walkable stone. kind: "stone", "polished", "rough".
static func stone(kind: String = "stone") -> ShaderMaterial:
	var key := "stone_" + kind
	if not _cache.has(key):
		var m := _stone_base()
		match kind:
			"polished":
				m.set_shader_parameter("polish", 1.0)
				m.set_shader_parameter("glow_color", Color(0.80, 0.90, 1.0))
			"rough":
				m.set_shader_parameter("rough", 1.0)
				m.set_shader_parameter("groove_amt", 0.0)
		_cache[key] = m
	return _cache[key]


## Background architecture: no inlays, deeper fade.
static func arch() -> ShaderMaterial:
	if not _cache.has("arch"):
		var m := _stone_base()
		m.set_shader_parameter("glow_energy", 0.0)
		m.set_shader_parameter("groove_amt", 0.0)
		m.set_shader_parameter("fade_depth", 34.0)
		m.set_shader_parameter("albedo", Color(0.80, 0.78, 0.755))
		_cache.arch = m
	return _cache.arch


static func set_base_y(y: float) -> void:
	base_y = y
	for k in _cache:
		var m = _cache[k]
		if m is ShaderMaterial and (m as ShaderMaterial).shader.resource_path.ends_with("stone.gdshader"):
			m.set_shader_parameter("base_y", y)


static func halo(color: Color, intensity: float, ring := 0.0, width := 0.08, billboard := false) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/halo.gdshader")
	m.set_shader_parameter("color", color)
	m.set_shader_parameter("intensity", intensity)
	m.set_shader_parameter("ring_radius", ring)
	m.set_shader_parameter("ring_width", width)
	m.set_shader_parameter("billboard", billboard)
	return m


## Mesh from the Blender kit (assets/models/<name>.glb).
static func kit(name: String) -> Mesh:
	if _kit.has(name):
		return _kit[name]
	var mesh: Mesh = null
	var path := "res://assets/models/%s.glb" % name
	if ResourceLoader.exists(path):
		var scn: PackedScene = load(path)
		var inst := scn.instantiate()
		var mi := _find_mesh(inst)
		if mi:
			mesh = mi.mesh
		inst.free()
	_kit[name] = mesh
	return mesh


static func _find_mesh(n: Node) -> MeshInstance3D:
	if n is MeshInstance3D:
		return n
	for c in n.get_children():
		var r := _find_mesh(c)
		if r:
			return r
	return null


## Drop cached materials and meshes (called before quitting so nothing leaks).
static func clear_cache() -> void:
	_cache.clear()
	_kit.clear()
