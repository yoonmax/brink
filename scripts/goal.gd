class_name Goal
extends Node3D
## The luminous goal ring: thin, vertical, made of light.

signal reached

const RADIUS := 1.15

var ring_mat: ShaderMaterial
var halo_mat: ShaderMaterial
var pool_mat: ShaderMaterial
var light: OmniLight3D
var done := false
var _pulse := 0.0


func _ready() -> void:
	var ring := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = RADIUS - 0.045
	tm.outer_radius = RADIUS + 0.045
	tm.rings = 96
	tm.ring_segments = 12
	ring.mesh = tm
	ring_mat = ShaderMaterial.new()
	ring_mat.shader = load("res://shaders/glow_ring.gdshader")
	ring.material_override = ring_mat
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ring.rotation = Vector3(PI * 0.5, 0, 0)
	ring.position = Vector3(0, RADIUS + 0.02, 0)
	add_child(ring)

	var halo := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(RADIUS * 3.6, RADIUS * 3.6)
	halo.mesh = q
	halo_mat = Mats.halo(Color(1.0, 0.82, 0.62), 0.55, 0.64, 0.05, true)
	halo.material_override = halo_mat
	halo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	halo.position = Vector3(0, RADIUS + 0.02, 0)
	add_child(halo)

	var pool := MeshInstance3D.new()
	var pq := QuadMesh.new()
	pq.size = Vector2(5.0, 5.0)
	pool.mesh = pq
	pool_mat = Mats.halo(Color(1.0, 0.80, 0.58), 0.22)
	pool.material_override = pool_mat
	pool.rotation = Vector3(-PI * 0.5, 0, 0)
	pool.position = Vector3(0, 0.012, 0)
	pool.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(pool)

	light = OmniLight3D.new()
	light.light_color = Color(1.0, 0.84, 0.64)
	light.light_energy = 1.4
	light.omni_range = 6.0
	light.omni_attenuation = 1.6
	light.position = Vector3(0, RADIUS, 0)
	light.shadow_enabled = false
	add_child(light)

	var area := Area3D.new()
	area.collision_layer = 0
	area.collision_mask = 2
	var cs := CollisionShape3D.new()
	var sh := CylinderShape3D.new()
	sh.radius = 0.95
	sh.height = 2.0
	cs.shape = sh
	cs.position = Vector3(0, 0.9, 0)
	area.add_child(cs)
	area.body_entered.connect(_on_body)
	add_child(area)


func _on_body(b: Node) -> void:
	if done or not (b is Ball):
		return
	done = true
	reached.emit.call_deferred()  # listeners may free the level


func celebrate() -> void:
	var tw := create_tween().set_parallel(true)
	tw.tween_method(_set_pulse, 0.0, 1.0, 0.35).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tw.tween_property(light, "light_energy", 4.0, 0.35)
	tw.chain().tween_method(_set_pulse, 1.0, 0.25, 1.6).set_trans(Tween.TRANS_SINE)
	tw.parallel().tween_property(light, "light_energy", 2.0, 1.6)


func _set_pulse(v: float) -> void:
	_pulse = v
	ring_mat.set_shader_parameter("pulse", v)
	halo_mat.set_shader_parameter("pulse", v * 2.0)
	pool_mat.set_shader_parameter("pulse", v * 1.5)
