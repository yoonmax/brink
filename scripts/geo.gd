class_name Geo
extends RefCounted
## Procedural architectural geometry.
##
## Every builder returns both a render mesh and the triangle soup used for
## collision. The collision faces are taken from the very same triangles as
## the visible mesh, so what the player sees is exactly what the ball touches.

const UP := Vector3.UP

# Vertex colour channels carry per-vertex flags to the stone shader:
#   r = surface kind (1 top, 0.5 bevel, 0 side/bottom)
#   g = reserved
#   b = glow strength on the left / outline
#   a = glow strength on the right
# UV2.x carries the distance from the walkable edge (exact for paths & discs).


# ---------------------------------------------------------------------------
# Curves
# ---------------------------------------------------------------------------

## Centripetal Catmull-Rom through `pts`, densely sampled, then resampled at a
## uniform arc-length `step`. Returns positions, interpolated widths and
## cumulative distance.
static func sample_curve(pts: Array, widths: Array, step: float) -> Dictionary:
	var n := pts.size()
	assert(n >= 2)
	var p: Array = pts.duplicate()
	# Reflected phantom end points keep the ends straight.
	var first: Vector3 = p[0] * 2.0 - p[1]
	var last: Vector3 = p[n - 1] * 2.0 - p[n - 2]
	p.push_front(first)
	p.push_back(last)
	var dense := PackedVector3Array()
	var dense_w := PackedFloat32Array()
	var sub := 48
	for i in range(1, n):
		var p0: Vector3 = p[i - 1]
		var p1: Vector3 = p[i]
		var p2: Vector3 = p[i + 1]
		var p3: Vector3 = p[i + 2]
		var w1: float = widths[i - 1]
		var w2: float = widths[i]
		var steps := sub if n > 2 else 2
		for k in range(steps):
			var t := float(k) / float(steps)
			dense.append(_cr(p0, p1, p2, p3, t))
			var e := t * t * (3.0 - 2.0 * t)
			dense_w.append(lerpf(w1, w2, e))
	dense.append(pts[n - 1])
	dense_w.append(widths[n - 1])

	# Arc-length resample.
	var cum := PackedFloat32Array([0.0])
	for i in range(1, dense.size()):
		cum.append(cum[i - 1] + dense[i].distance_to(dense[i - 1]))
	var total: float = cum[cum.size() - 1]
	var count := maxi(2, int(ceil(total / step)) + 1)
	var out := PackedVector3Array()
	var out_w := PackedFloat32Array()
	var out_s := PackedFloat32Array()
	var j := 0
	for i in range(count):
		var s := total * float(i) / float(count - 1)
		while j < cum.size() - 2 and cum[j + 1] < s:
			j += 1
		var seg := cum[j + 1] - cum[j]
		var f := 0.0 if seg <= 0.00001 else (s - cum[j]) / seg
		out.append(dense[j].lerp(dense[j + 1], f))
		out_w.append(lerpf(dense_w[j], dense_w[j + 1], f))
		out_s.append(s)
	return {"pos": out, "w": out_w, "s": out_s, "length": total}


static func _cr(p0: Vector3, p1: Vector3, p2: Vector3, p3: Vector3, t: float) -> Vector3:
	# Barry–Goldman pyramidal formulation, alpha = 0.5 (centripetal).
	var t0 := 0.0
	var t1 := t0 + pow(maxf(p0.distance_to(p1), 0.0001), 0.5)
	var t2 := t1 + pow(maxf(p1.distance_to(p2), 0.0001), 0.5)
	var t3 := t2 + pow(maxf(p2.distance_to(p3), 0.0001), 0.5)
	var tt := lerpf(t1, t2, t)
	var a1 := p0 * ((t1 - tt) / (t1 - t0)) + p1 * ((tt - t0) / (t1 - t0))
	var a2 := p1 * ((t2 - tt) / (t2 - t1)) + p2 * ((tt - t1) / (t2 - t1))
	var a3 := p2 * ((t3 - tt) / (t3 - t2)) + p3 * ((tt - t2) / (t3 - t2))
	var b1 := a1 * ((t2 - tt) / (t2 - t0)) + a2 * ((tt - t0) / (t2 - t0))
	var b2 := a2 * ((t3 - tt) / (t3 - t1)) + a3 * ((tt - t1) / (t3 - t1))
	return b1 * ((t2 - tt) / (t2 - t1)) + b2 * ((tt - t1) / (t2 - t1))


static func tangents(pos: PackedVector3Array) -> PackedVector3Array:
	var t := PackedVector3Array()
	var n := pos.size()
	for i in range(n):
		var a := pos[maxi(i - 1, 0)]
		var b := pos[mini(i + 1, n - 1)]
		t.append((b - a).normalized())
	return t


# ---------------------------------------------------------------------------
# Mesh assembly helper
# ---------------------------------------------------------------------------

class MeshData:
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var uv := PackedVector2Array()
	var uv2 := PackedVector2Array()
	var col := PackedColorArray()
	var idx := PackedInt32Array()

	func add(p: Vector3, nrm: Vector3, uv_: Vector2, uv2_: Vector2, c: Color) -> int:
		v.append(p)
		n.append(nrm)
		uv.append(uv_)
		uv2.append(uv2_)
		col.append(c)
		return v.size() - 1

	## Adds a triangle facing along `facing` (Godot front faces are clockwise).
	func tri(a: int, b: int, c: int, facing: Vector3) -> void:
		var cr := (v[b] - v[a]).cross(v[c] - v[a])
		if cr.length_squared() < 1e-12:
			return
		if cr.dot(facing) > 0.0:
			idx.append_array([a, c, b])
		else:
			idx.append_array([a, b, c])

	func quad(a: int, b: int, c: int, d: int) -> void:
		# a-b along the length, a-c across; facing from averaged normals.
		var f := n[a] + n[b] + n[c] + n[d]
		tri(a, b, c, f)
		tri(b, d, c, f)

	func to_mesh(material: Material = null) -> ArrayMesh:
		var arr := []
		arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = v
		arr[Mesh.ARRAY_NORMAL] = n
		arr[Mesh.ARRAY_TEX_UV] = uv
		arr[Mesh.ARRAY_TEX_UV2] = uv2
		arr[Mesh.ARRAY_COLOR] = col
		arr[Mesh.ARRAY_INDEX] = idx
		var m := ArrayMesh.new()
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		if material:
			m.surface_set_material(0, material)
		return m

	func faces() -> PackedVector3Array:
		var f := PackedVector3Array()
		f.resize(idx.size())
		for i in range(idx.size()):
			f[i] = v[idx[i]]
		return f


# ---------------------------------------------------------------------------
# Paths: flowing beveled slabs along a spline
# ---------------------------------------------------------------------------

## Cross-section profile, as strips of [pos(Vector2), normal(Vector2), kind].
## Hard edges are expressed by starting a new strip.
static func _path_profile(hw: float, th: float, br: float) -> Array:
	var strip := []
	var bev := 5
	strip.append([Vector2(-hw, -th + br * 0.6), Vector2(-1, 0), 0.0])
	strip.append([Vector2(-hw, -br), Vector2(-1, 0), 0.0])
	for k in range(1, bev):
		var a := PI - (PI * 0.5) * float(k) / float(bev)
		strip.append([Vector2(-hw + br, -br) + Vector2(cos(a), sin(a)) * br, Vector2(cos(a), sin(a)), 0.5])
	strip.append([Vector2(-hw + br, 0), Vector2(0, 1), 1.0])
	strip.append([Vector2(0, 0), Vector2(0, 1), 1.0])
	strip.append([Vector2(hw - br, 0), Vector2(0, 1), 1.0])
	for k in range(1, bev):
		var a := (PI * 0.5) - (PI * 0.5) * float(k) / float(bev)
		strip.append([Vector2(hw - br, -br) + Vector2(cos(a), sin(a)) * br, Vector2(cos(a), sin(a)), 0.5])
	strip.append([Vector2(hw, -br), Vector2(1, 0), 0.0])
	strip.append([Vector2(hw, -th + br * 0.6), Vector2(1, 0), 0.0])
	# Small chamfer + underside as a second (hard-edged) strip.
	var under := []
	under.append([Vector2(hw, -th + br * 0.6), Vector2(0.7, -0.7), 0.0])
	under.append([Vector2(hw - br * 0.6, -th), Vector2(0.7, -0.7), 0.0])
	var under2 := []
	under2.append([Vector2(hw - br * 0.6, -th), Vector2(0, -1), 0.0])
	under2.append([Vector2(-hw + br * 0.6, -th), Vector2(0, -1), 0.0])
	var under3 := []
	under3.append([Vector2(-hw + br * 0.6, -th), Vector2(-0.7, -0.7), 0.0])
	under3.append([Vector2(-hw, -th + br * 0.6), Vector2(-0.7, -0.7), 0.0])
	return [strip, under, under2, under3]


## Builds a path. opt keys: thickness, bevel, step, glow_l, glow_r,
## cap_start, cap_end. Returns {mesh_data, samples, tangents, length}.
static func build_path(pts: Array, widths: Array, opt: Dictionary = {}) -> Dictionary:
	var th: float = opt.get("thickness", 0.7)
	var br: float = opt.get("bevel", 0.1)
	var step: float = opt.get("step", 0.25)
	var gl: float = opt.get("glow_l", 0.0)
	var gr: float = opt.get("glow_r", 0.0)
	var smp := sample_curve(pts, widths, step)
	var pos: PackedVector3Array = smp.pos
	var ws: PackedFloat32Array = smp.w
	var ss: PackedFloat32Array = smp.s
	var tan := tangents(pos)
	var md := MeshData.new()
	var rows := []  # rows[i][strip] -> Array of vertex indices
	var frames := []
	for i in range(pos.size()):
		var t: Vector3 = tan[i]
		var r := t.cross(UP).normalized()
		var u := r.cross(t).normalized()
		frames.append([r, u])
		var hw: float = ws[i] * 0.5
		var prof := _path_profile(hw, th, br)
		var row := []
		for strip in prof:
			var ids := []
			for pv in strip:
				var p2: Vector2 = pv[0]
				var n2: Vector2 = pv[1]
				var kind: float = pv[2]
				var wp: Vector3 = pos[i] + r * p2.x + u * p2.y
				var wn: Vector3 = (r * n2.x + u * n2.y).normalized()
				var uv: Vector2
				if kind > 0.0:
					uv = Vector2(p2.x, ss[i])
				else:
					uv = Vector2(ss[i], p2.y)
				var ed := maxf(hw - absf(p2.x), 0.0) if kind >= 1.0 else 0.0
				ids.append(md.add(wp, wn, uv, Vector2(ed, hw), Color(kind, 0.0, gl, gr)))
			row.append(ids)
		rows.append(row)
	for i in range(pos.size() - 1):
		for s in range(rows[i].size()):
			var a: Array = rows[i][s]
			var b: Array = rows[i + 1][s]
			for k in range(a.size() - 1):
				md.quad(a[k], b[k], a[k + 1], b[k + 1])
	if opt.get("cap_start", true):
		_cap(md, pos[0], -tan[0], frames[0], ws[0] * 0.5, th, br)
	if opt.get("cap_end", true):
		var e := pos.size() - 1
		_cap(md, pos[e], tan[e], frames[e], ws[e] * 0.5, th, br)
	return {"md": md, "samples": pos, "tangents": tan, "length": smp.length, "widths": ws}


static func _cap(md: MeshData, c: Vector3, facing: Vector3, frame: Array, hw: float, th: float, br: float) -> void:
	var r: Vector3 = frame[0]
	var u: Vector3 = frame[1]
	var prof := _path_profile(hw, th, br)
	var outline := []
	for strip in prof:
		for pv in strip:
			var p2: Vector2 = pv[0]
			if outline.is_empty() or (outline[outline.size() - 1] as Vector2).distance_to(p2) > 0.0001:
				outline.append(p2)
	var center := md.add(c + u * (-th * 0.5), facing, Vector2.ZERO, Vector2.ZERO, Color(0, 0, 0, 0))
	var ids := []
	for p2 in outline:
		var pp: Vector2 = p2
		ids.append(md.add(c + r * pp.x + u * pp.y, facing, Vector2(pp.x, pp.y), Vector2.ZERO, Color(0, 0, 0, 0)))
	for k in range(ids.size()):
		md.tri(center, ids[k], ids[(k + 1) % ids.size()], facing)


# ---------------------------------------------------------------------------
# Slabs: extruded outlines with a rounded top bevel (pads, platforms)
# ---------------------------------------------------------------------------

## outline(inset) must return [points: PackedVector2Array, normals: PackedVector2Array]
## with a constant point count, wound consistently. The outline lies in XZ.
static func build_slab(outline: Callable, th: float, br: float, opt: Dictionary = {}) -> MeshData:
	var md := MeshData.new()
	var glow: float = opt.get("glow", 0.0)
	var bev := 5
	var top: Array = outline.call(br)
	var tp: PackedVector2Array = top[0]
	var m := tp.size()
	# Distance of each top-ring vertex to the true edge is exactly `br`; the
	# centre carries the inradius so the fan interpolates edge distance.
	var inr: float = opt.get("inradius", 1.0)
	var c := md.add(Vector3.ZERO, UP, Vector2.ZERO, Vector2(inr, inr), Color(1, 0, glow, glow))
	var ring_top := []
	for k in range(m):
		var p := tp[k]
		ring_top.append(md.add(Vector3(p.x, 0, p.y), UP, p, Vector2(br, inr), Color(1, 0, glow, glow)))
	for k in range(m):
		md.tri(c, ring_top[k], ring_top[(k + 1) % m], UP)
	var prev := ring_top
	for b in range(1, bev + 1):
		var a := (PI * 0.5) * float(b) / float(bev)
		var inset := br - br * sin(a)
		var y := -br * (1.0 - cos(a))
		var o: Array = outline.call(inset)
		var op: PackedVector2Array = o[0]
		var on: PackedVector2Array = o[1]
		var ring := []
		for k in range(m):
			var nn := Vector3(on[k].x * sin(a), cos(a), on[k].y * sin(a)).normalized()
			ring.append(md.add(Vector3(op[k].x, y, op[k].y), nn, op[k], Vector2(0, inr), Color(0.5, 0, 0, 0)))
		for k in range(m):
			var k2 := (k + 1) % m
			md.quad(prev[k], prev[k2], ring[k], ring[k2])
		prev = ring
	# Sides.
	var o0: Array = outline.call(0.0)
	var p0: PackedVector2Array = o0[0]
	var n0: PackedVector2Array = o0[1]
	var bottom_ring := []
	var side_top := []
	for k in range(m):
		var nn := Vector3(n0[k].x, 0, n0[k].y)
		side_top.append(md.add(Vector3(p0[k].x, -br, p0[k].y), nn, Vector2(float(k), -br), Vector2.ZERO, Color(0, 0, 0, 0)))
		bottom_ring.append(md.add(Vector3(p0[k].x, -th, p0[k].y), nn, Vector2(float(k), -th), Vector2.ZERO, Color(0, 0, 0, 0)))
	for k in range(m):
		var k2 := (k + 1) % m
		md.quad(side_top[k], side_top[k2], bottom_ring[k], bottom_ring[k2])
	# Underside.
	var cb := md.add(Vector3(0, -th, 0), Vector3.DOWN, Vector2.ZERO, Vector2.ZERO, Color(0, 0, 0, 0))
	var under := []
	for k in range(m):
		under.append(md.add(Vector3(p0[k].x, -th, p0[k].y), Vector3.DOWN, p0[k], Vector2.ZERO, Color(0, 0, 0, 0)))
	for k in range(m):
		md.tri(cb, under[k], under[(k + 1) % m], Vector3.DOWN)
	return md


static func circle_outline(radius: float, segs: int) -> Callable:
	return func(inset: float) -> Array:
		var pts := PackedVector2Array()
		var nrm := PackedVector2Array()
		for k in range(segs):
			var a := TAU * float(k) / float(segs)
			var d := Vector2(cos(a), sin(a))
			pts.append(d * (radius - inset))
			nrm.append(d)
		return [pts, nrm]


static func rounded_rect_outline(half: Vector2, corner: float, per_corner: int = 6) -> Callable:
	return func(inset: float) -> Array:
		var pts := PackedVector2Array()
		var nrm := PackedVector2Array()
		var cr := maxf(corner - inset, 0.0)
		var hx := half.x - inset
		var hz := half.y - inset
		var centers := [Vector2(hx - cr, hz - cr), Vector2(-hx + cr, hz - cr), Vector2(-hx + cr, -hz + cr), Vector2(hx - cr, -hz + cr)]
		for ci in range(4):
			for k in range(per_corner + 1):
				var a := (PI * 0.5) * float(ci) + (PI * 0.5) * float(k) / float(per_corner)
				var d := Vector2(cos(a), sin(a))
				pts.append(centers[ci] + d * cr)
				nrm.append(d)
		return [pts, nrm]


# ---------------------------------------------------------------------------
# Node helpers
# ---------------------------------------------------------------------------

static func static_body(md: MeshData, material: Material, surface: String = "stone", friction: float = 1.0) -> StaticBody3D:
	var body := StaticBody3D.new()
	var mi := MeshInstance3D.new()
	mi.mesh = md.to_mesh(material)
	body.add_child(mi)
	var cs := CollisionShape3D.new()
	var shape := ConcavePolygonShape3D.new()
	shape.backface_collision = true
	shape.set_faces(md.faces())
	cs.shape = shape
	body.add_child(cs)
	var pm := PhysicsMaterial.new()
	pm.friction = friction
	pm.bounce = 0.0
	body.physics_material_override = pm
	body.set_meta("surface", surface)
	body.collision_layer = 1
	body.collision_mask = 0
	return body
