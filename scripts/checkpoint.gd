class_name Checkpoint
extends Node3D
## Understated flat inlay; brightens with a soft ripple when reached.

signal activated(cp: Checkpoint)

var radius := 1.3
var active := false
var respawn_yaw := 0.0
var ring_mat: ShaderMaterial
var ripple_mat: ShaderMaterial
var ripple: MeshInstance3D


func _ready() -> void:
	var ring := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(radius * 2.4, radius * 2.4)
	ring.mesh = q
	ring_mat = Mats.halo(Color(1.0, 0.86, 0.68), 0.55, 0.83, 0.022)
	ring.material_override = ring_mat
	ring.rotation = Vector3(-PI * 0.5, 0, 0)
	ring.position = Vector3(0, 0.014, 0)
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(ring)

	ripple = MeshInstance3D.new()
	ripple.mesh = q
	ripple_mat = Mats.halo(Color(1.0, 0.86, 0.68), 0.0, 0.83, 0.05)
	ripple.material_override = ripple_mat
	ripple.rotation = Vector3(-PI * 0.5, 0, 0)
	ripple.position = Vector3(0, 0.016, 0)
	ripple.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(ripple)

	var area := Area3D.new()
	area.collision_layer = 0
	area.collision_mask = 2
	var cs := CollisionShape3D.new()
	var sh := CylinderShape3D.new()
	sh.radius = radius
	sh.height = 1.6
	cs.shape = sh
	cs.position = Vector3(0, 0.6, 0)
	area.add_child(cs)
	area.body_entered.connect(_on_body)
	add_child(area)


func _on_body(b: Node) -> void:
	if active or not (b is Ball):
		return
	activate()
	activated.emit(self)


func activate() -> void:
	active = true
	var tw := create_tween().set_parallel(true)
	tw.tween_method(func(v): ring_mat.set_shader_parameter("intensity", v), 0.55, 1.5, 0.5).set_trans(Tween.TRANS_SINE)
	ripple.scale = Vector3.ONE
	tw.tween_property(ripple, "scale", Vector3(2.2, 2.2, 2.2), 1.2).set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
	tw.tween_method(func(v): ripple_mat.set_shader_parameter("intensity", v), 1.4, 0.0, 1.2).set_trans(Tween.TRANS_SINE)


func spawn_point() -> Vector3:
	return global_position + Vector3(0, 0.55, 0)
