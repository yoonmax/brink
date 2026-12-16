class_name LevelBase
extends Node3D
## Builder API used by the handcrafted level scripts.
##
## Each level overrides build() and composes paths, pads, moving pieces and
## architecture. Build order defines the main route (camera heading, HUD
## progress and autopilot waypoints).

signal goal_reached
signal checkpoint_reached(cp: Checkpoint)

var level_index := 0
var route := Route.new()
var start_pos := Vector3(0, 0.6, 0)
var start_yaw := 0.0
var goal: Goal
var checkpoints: Array[Checkpoint] = []
var kill_y := -30.0
var base_y := 0.0
var min_y := INF
var glow_default := "both"
var _scatter_args: Array = []
var bot_holds: Array = []    # [{at: Vector3, radius: float, until: Callable}]
var bot_speed := 6.5         # autopilot cruise speed, tuned per level
var light_yaw := INF        # key light heading (defaults to the start heading)
var menu_view := {}          # optional camera framing for the title screen
var _occupied: Array = []    # route sample points for background placement
var rng := RandomNumberGenerator.new()
var walk_root: Node3D
var deco_root: Node3D


func _init() -> void:
	walk_root = Node3D.new()
	walk_root.name = "Walkable"
	deco_root = Node3D.new()
	deco_root.name = "Architecture"


func build() -> void:
	pass


func setup(index: int) -> void:
	level_index = index
	rng.seed = 1000 + index * 77
	add_child(walk_root)
	add_child(deco_root)
	Mats.set_base_y(base_y)
	build()
	route.finalize()
	if not _scatter_args.is_empty():
		_do_scatter(_scatter_args[0], _scatter_args[1], _scatter_args[2], _scatter_args[3])
	_clear_menu_orbit()
	kill_y = min_y - 24.0
	Mats.set_base_y(base_y)
	_route_markers()


## Push decorative architecture out of the title-screen camera's orbit band so
## the slow orbit never passes through a wall.
func _clear_menu_orbit() -> void:
	if menu_view.is_empty():
		return
	var c: Vector3 = menu_view.center
	var r: float = menu_view.radius
	for n in deco_root.get_children():
		if not (n is MeshInstance3D):
			continue
		var mi := n as MeshInstance3D
		var off := Vector2(mi.position.x - c.x, mi.position.z - c.z)
		var d := off.length()
		var reach := 6.0 + mi.get_aabb().size.x * mi.transform.basis.get_scale().x * 0.5
		if absf(d - r) < reach and d > 0.01:
			var nd := r + reach + 2.0
			var np := off / d * nd
			mi.position.x = c.x + np.x
			mi.position.z = c.z + np.y


func _route_markers() -> void:
	route.markers.clear()
	for cp in checkpoints:
		route.markers.append({"s": route.nearest_s(cp.global_position), "kind": "checkpoint"})
	if goal:
		route.markers.append({"s": route.length, "kind": "goal"})


func _track_y(y: float) -> void:
	min_y = minf(min_y, y)


# ---------------------------------------------------------------------------
# Walkable pieces
# ---------------------------------------------------------------------------

func _glow_flags(g: String) -> Vector2:
	match g:
		"both":
			return Vector2(1, 1)
		"left":
			return Vector2(1, 0)
		"right":
			return Vector2(0, 1)
	return Vector2.ZERO


## A flowing path through `pts`. `width` may be a float or an Array per point.
func path(pts: Array, width = 3.0, opt := {}) -> StaticBody3D:
	var widths := []
	for i in range(pts.size()):
		widths.append(width[i] if width is Array else float(width))
	var g := _glow_flags(opt.get("glow", glow_default))
	var o := {
		"thickness": opt.get("thickness", 0.7),
		"glow_l": g.x * float(opt.get("glow_strength", 1.0)),
		"glow_r": g.y * float(opt.get("glow_strength", 1.0)),
		"cap_start": opt.get("cap_start", true),
		"cap_end": opt.get("cap_end", true),
	}
	var res := Geo.build_path(pts, widths, o)
	var surface: String = opt.get("surface", "stone")
	var friction := 1.0
	if surface == "polished":
		friction = 0.06
	var body := Geo.static_body(res.md, Mats.stone(surface), surface, friction)
	walk_root.add_child(body)
	var samples: PackedVector3Array = res.samples
	for p in samples:
		_track_y(p.y)
	if opt.get("route", true):
		var rp := PackedVector3Array()
		for i in range(0, samples.size(), 2):
			rp.append(samples[i] + Vector3.UP * 0.5)
		rp.append(samples[samples.size() - 1] + Vector3.UP * 0.5)
		route.add_points(rp)
	for i in range(0, samples.size(), 4):
		_occupied.append(samples[i])
	if opt.get("supports", true):
		_path_supports(res, opt)
	return body


func _path_supports(res: Dictionary, opt: Dictionary) -> void:
	var pier := Mats.kit("pier")
	if pier == null:
		return
	var samples: PackedVector3Array = res.samples
	var tans: PackedVector3Array = res.tangents
	var ws: PackedFloat32Array = res.widths
	var spacing: float = opt.get("support_spacing", 11.0)
	var length: float = res.length
	var n := int(floor(length / spacing))
	if n < 1:
		return
	var th: float = opt.get("thickness", 0.7)
	for k in range(n):
		var s := (float(k) + 0.5) * length / float(n)
		var i := clampi(int(s / length * float(samples.size() - 1)), 0, samples.size() - 1)
		var t := tans[i]
		if absf(t.y) > 0.25:
			continue
		var mi := MeshInstance3D.new()
		mi.mesh = pier
		mi.material_override = Mats.arch()
		var yaw := atan2(t.x, t.z)
		var w: float = ws[i] * 0.86
		mi.transform = Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3(w, 1.0, 0.7)), samples[i] + Vector3.DOWN * (th - 0.02))
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		deco_root.add_child(mi)


## A circular pad. Its top sits 4 mm above paths so overlaps never z-fight.
func pad(center: Vector3, radius := 3.0, opt := {}) -> StaticBody3D:
	var th: float = opt.get("thickness", 0.9)
	var glow: float = opt.get("glow", 0.0)
	var md := Geo.build_slab(Geo.circle_outline(radius, 72), th, 0.11, {"glow": glow, "inradius": radius})
	var surface: String = opt.get("surface", "stone")
	var body := Geo.static_body(md, Mats.stone(surface), surface, 0.06 if surface == "polished" else 1.0)
	body.position = center + Vector3.UP * 0.004
	walk_root.add_child(body)
	_track_y(center.y)
	_occupied.append(center)
	if opt.get("route", true):
		route.add_point(center + Vector3.UP * 0.5)
	if opt.get("support", true):
		var col := Mats.kit("column_flared")
		if col:
			var mi := MeshInstance3D.new()
			mi.mesh = col
			mi.material_override = Mats.arch()
			var s := radius * 0.92
			mi.transform = Transform3D(Basis().scaled(Vector3(s, 1.0, s)), center + Vector3.DOWN * (th - 0.03))
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			deco_root.add_child(mi)
	if opt.get("checkpoint", false):
		checkpoint(center, opt.get("yaw", 0.0), radius * 0.62)
	return body


## A rounded rectangular platform (static).
func slab(center: Vector3, half: Vector2, yaw := 0.0, opt := {}) -> StaticBody3D:
	var th: float = opt.get("thickness", 0.8)
	var md := Geo.build_slab(Geo.rounded_rect_outline(half, opt.get("corner", 0.6)), th, 0.1, {"glow": opt.get("glow", 0.0), "inradius": minf(half.x, half.y)})
	var surface: String = opt.get("surface", "stone")
	var body := Geo.static_body(md, Mats.stone(surface), surface, 0.06 if surface == "polished" else 1.0)
	body.position = center + Vector3.UP * 0.004
	body.rotation.y = yaw
	walk_root.add_child(body)
	_track_y(center.y)
	_occupied.append(center)
	if opt.get("route", true):
		route.add_point(center + Vector3.UP * 0.5)
	return body


## Platform gliding between a and b (both are top-centre positions).
func mover(a: Vector3, b: Vector3, half: Vector2, travel := 3.0, rest := 1.6, phase := 0.0, opt := {}) -> Mover:
	var m := Mover.new()
	var th: float = opt.get("thickness", 0.6)
	var md := Geo.build_slab(Geo.rounded_rect_outline(half, opt.get("corner", 0.5)), th, 0.1, {"glow": opt.get("glow", 0.7), "inradius": minf(half.x, half.y)})
	var mi := MeshInstance3D.new()
	mi.mesh = md.to_mesh(Mats.stone())
	m.add_child(mi)
	var cs := CollisionShape3D.new()
	var shape := ConcavePolygonShape3D.new()
	shape.backface_collision = true
	shape.set_faces(md.faces())
	cs.shape = shape
	m.add_child(cs)
	var pm := PhysicsMaterial.new()
	pm.friction = 1.0
	m.physics_material_override = pm
	m.collision_layer = 1
	m.collision_mask = 0
	m.rotation.y = opt.get("yaw", 0.0)
	walk_root.add_child(m)
	m.setup(a + Vector3.UP * 0.004, b + Vector3.UP * 0.004, travel, rest, phase)
	_track_y(minf(a.y, b.y))
	_occupied.append(a)
	_occupied.append(b)
	if opt.get("route", true):
		route.add_point(a + Vector3.UP * 0.5)
		route.add_point(b + Vector3.UP * 0.5)
	return m


## A turning disc with bridges. arms: [{"angle": radians, "length": m, "width": m}]
func rotator(center: Vector3, radius: float, arms: Array, opt := {}) -> Rotator:
	var r := Rotator.new()
	var th: float = opt.get("thickness", 0.8)
	var md := Geo.build_slab(Geo.circle_outline(radius, 72), th, 0.11, {"glow": 0.0, "inradius": radius})
	var shapes: Array = [md]
	for arm in arms:
		var ang: float = arm.angle
		var d := Vector3(sin(ang), 0, cos(ang))
		var p0 := d * (radius - 0.6) + Vector3.DOWN * 0.004
		var p1 := d * (radius + float(arm.length))
		var res := Geo.build_path([p0, p1], [arm.width, arm.width], {"thickness": th * 0.8, "glow_l": 1.0, "glow_r": 1.0})
		shapes.append(res.md)
	for s in shapes:
		var mi := MeshInstance3D.new()
		mi.mesh = s.to_mesh(Mats.stone())
		r.add_child(mi)
		var cs := CollisionShape3D.new()
		var shape := ConcavePolygonShape3D.new()
		shape.backface_collision = true
		shape.set_faces(s.faces())
		cs.shape = shape
		r.add_child(cs)
	var pm := PhysicsMaterial.new()
	pm.friction = 1.0
	r.physics_material_override = pm
	r.collision_layer = 1
	r.collision_mask = 0
	r.position = center + Vector3.UP * 0.006
	walk_root.add_child(r)
	if opt.get("route", true):
		route.add_point(center + Vector3.UP * 0.5)
	r.setup(opt.get("step", PI * 0.5), opt.get("turn", 1.6), opt.get("rest", 2.4), opt.get("yaw", 0.0))
	if opt.has("speed"):
		r.continuous_speed = opt.speed
	var col := Mats.kit("column_flared")
	if col:
		var mi := MeshInstance3D.new()
		mi.mesh = col
		mi.material_override = Mats.arch()
		var s := radius * 0.5
		mi.transform = Transform3D(Basis().scaled(Vector3(s, 1.0, s)), center + Vector3.DOWN * (th + 0.05))
		deco_root.add_child(mi)
	_track_y(center.y)
	_occupied.append(center)
	if opt.get("route", true):
		route.add_point(center + Vector3.UP * 0.5)
	return r


## A path from pad a (radius ra) to pad b (radius rb) through optional mid
## points; its ends tuck 0.6 m inside each pad so the seam is hidden.
func bridge(a: Vector3, ra: float, b: Vector3, rb: float, width = 2.4, mids: Array = [], opt := {}) -> StaticBody3D:
	var first: Vector3 = mids[0] if mids.size() > 0 else b
	var last: Vector3 = mids[mids.size() - 1] if mids.size() > 0 else a
	var da := Vector3(first.x - a.x, 0, first.z - a.z).normalized()
	var db := Vector3(last.x - b.x, 0, last.z - b.z).normalized()
	var pts: Array = [a + da * (ra - 0.6)]
	pts.append_array(mids)
	pts.append(b + db * (rb - 0.6))
	if not (width is Array):
		return path(pts, width, opt)
	return path(pts, width, opt)


## Goal ring on a pad, facing the direction the ball arrives from.
func goal_from(pos: Vector3, from: Vector3) -> void:
	var d := pos - from
	place_goal(pos, atan2(d.x, d.z))


func start_toward(pos: Vector3, toward: Vector3) -> void:
	var d := toward - pos
	start(pos, atan2(-d.x, -d.z))


func start(pos: Vector3, yaw: float) -> void:
	start_pos = pos + Vector3.UP * 0.55
	start_yaw = yaw


func place_goal(pos: Vector3, yaw: float) -> void:
	goal = Goal.new()
	goal.position = pos
	goal.rotation.y = yaw
	add_child(goal)
	goal.reached.connect(func(): goal_reached.emit())
	route.add_point(pos + Vector3.UP * 0.5)


func checkpoint(pos: Vector3, yaw := 0.0, radius := 1.3) -> Checkpoint:
	var cp := Checkpoint.new()
	cp.radius = radius
	cp.position = pos
	cp.respawn_yaw = yaw
	add_child(cp)
	cp.activated.connect(func(c): checkpoint_reached.emit(c))
	checkpoints.append(cp)
	return cp


func hold(at: Vector3, radius: float, until: Callable, approach_speed := 2.6, commit := false) -> void:
	bot_holds.append({"at": at, "radius": radius, "until": until, "speed": approach_speed, "commit": commit})


## Bot waits while riding `body` until `until` is true (e.g. a lift reaching the top).
func ride_hold(body: Node, until: Callable) -> void:
	bot_holds.append({"at": Vector3.INF, "radius": 0.0, "until": until, "speed": 99.0, "ride": body, "commit": true})


# ---------------------------------------------------------------------------
# Architecture
# ---------------------------------------------------------------------------

func arch_piece(kind: String, pos: Vector3, yaw: float, scale := 1.0, shadow := false) -> MeshInstance3D:
	var mesh := Mats.kit(kind)
	if mesh == null:
		return null
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = Mats.arch()
	mi.transform = Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3.ONE * scale), pos)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	deco_root.add_child(mi)
	return mi


## Lit block with a thin warm slit, like the lamps on the reference ledges.
func lamp_block(pos: Vector3, size: Vector3, yaw := 0.0) -> void:
	var md := Geo.build_slab(Geo.rounded_rect_outline(Vector2(size.x, size.z) * 0.5, 0.08, 2), size.y, 0.06, {"inradius": 0.0})
	var mi := MeshInstance3D.new()
	mi.mesh = md.to_mesh(Mats.arch())
	mi.position = pos
	mi.rotation.y = yaw
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	deco_root.add_child(mi)
	var lamp := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(size.x * 0.5, 0.9)
	lamp.mesh = q
	lamp.material_override = Mats.halo(Color(1.0, 0.82, 0.6), 0.9, 0.0, 0.08, true)
	lamp.position = pos + Vector3(0, 0.05, 0)
	deco_root.add_child(lamp)


## Scatter monumental arches, aqueducts and pillars around the course,
## keeping a clear corridor around the playable route.
func scatter_architecture(count := 26, rmin := 16.0, rmax := 95.0, clear := 9.0) -> void:
	# Deferred until build() has finished so the full route and menu camera
	# are known and can be kept clear.
	_scatter_args = [count, rmin, rmax, clear]


func _do_scatter(count: int, rmin: float, rmax: float, clear: float) -> void:
	if _occupied.is_empty():
		return
	count = int(round(count * 0.6))
	clear = maxf(clear, 12.0)
	var center := Vector3.ZERO
	for p in _occupied:
		center += p
	center /= float(_occupied.size())
	# Everything the camera travels near: route samples plus the menu orbit.
	var keep_out: Array[Vector3] = []
	for i in range(0, route.points.size(), 3):
		keep_out.append(route.points[i])
	var kinds := ["arch_portal", "arch_portal", "aqueduct", "pillar", "arch_portal"]
	var placed := 0
	var tries := 0
	while placed < count and tries < count * 40:
		tries += 1
		var ang := rng.randf() * TAU
		var dist := lerpf(rmin, rmax, pow(rng.randf(), 0.7))
		var anchor: Vector3 = _occupied[rng.randi() % _occupied.size()]
		var pos := anchor + Vector3(sin(ang) * dist, 0, cos(ang) * dist)
		var kind: String = kinds[rng.randi() % kinds.size()]
		var size := 14.0 if kind == "aqueduct" else 5.0
		var ok := true
		for q in keep_out:
			if Vector2(q.x - pos.x, q.z - pos.z).length() < clear + size:
				ok = false
				break
		if ok and not menu_view.is_empty():
			var mc: Vector3 = menu_view.center
			var dr := absf(Vector2(pos.x - mc.x, pos.z - mc.z).length() - float(menu_view.radius))
			if dr < size + 7.0:
				ok = false
		if not ok:
			continue
		var yaw := atan2(center.x - pos.x, center.z - pos.z) + rng.randf_range(-0.5, 0.5)
		if rng.randf() < 0.5:
			yaw += PI * 0.5
		var scale := rng.randf_range(0.9, 1.4) * (1.0 + dist / 120.0)
		# Mostly rising from the void below the paths; a few crown above.
		pos.y = base_y + (rng.randf_range(-16.0, -2.0) if kind == "arch_portal" else rng.randf_range(-14.0, 2.0)) * scale
		if kind == "aqueduct":
			pos.y = base_y + rng.randf_range(-9.0, -1.0)
		arch_piece(kind, pos, yaw, scale, dist < 30.0)
		if rng.randf() < 0.3:
			var top := pos + Vector3.UP * (14.0 * scale if kind == "arch_portal" else 0.0)
			if kind == "pillar":
				top = pos
			lamp_block(top + Vector3.UP * 0.4, Vector3(1.6, 0.5, 1.2) * scale, yaw)
		placed += 1
