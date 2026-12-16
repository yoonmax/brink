"""Builds brink.'s monumental architecture kit in Blender and exports GLB.

Run:  blender -b -P tools/blender_kit.py -- <out_dir> <blend_out>

Every piece is modelled with real bevels so edges catch the key light, and
legs descend ~40 m so structures dissolve into the void below.
"""
import math
import sys

import bmesh
import bpy

argv = sys.argv[sys.argv.index("--") + 1:]
OUT = argv[0]
BLEND = argv[1] if len(argv) > 1 else None

DEPTH_BELOW = 42.0


def reset():
    bpy.ops.wm.read_factory_settings(use_empty=True)


def new_obj(name, bm):
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    ob = bpy.data.objects.new(name, me)
    bpy.context.scene.collection.objects.link(ob)
    return ob


def extrude_outline(name, outline, depth, bevel=0.07, segs=3):
    """outline: list of (x, y) in the XY plane (simple polygon); extruded along Z."""
    bm = bmesh.new()
    verts = [bm.verts.new((x, -depth / 2, y)) for x, y in outline]  # Blender is Z-up
    face = bm.faces.new(verts)
    bmesh.ops.recalc_face_normals(bm, faces=[face])
    res = bmesh.ops.extrude_face_region(bm, geom=[face])
    top = [g for g in res["geom"] if isinstance(g, bmesh.types.BMVert)]
    bmesh.ops.translate(bm, verts=top, vec=(0, depth, 0))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    # Bevel the sharp silhouette edges only.
    edges = [e for e in bm.edges if e.calc_face_angle(0) > math.radians(30)]
    bmesh.ops.bevel(bm, geom=edges, offset=bevel, segments=segs, profile=0.5, affect="EDGES", clamp_overlap=True)
    bmesh.ops.triangulate(bm, faces=bm.faces[:])
    return new_obj(name, bm)


def arc(cx, cy, r, a0, a1, n):
    return [(cx + math.cos(a0 + (a1 - a0) * i / n) * r, cy + math.sin(a0 + (a1 - a0) * i / n) * r) for i in range(n + 1)]


def arch_portal():
    w, h, ow, spring = 6.0, 14.0, 3.4, 8.2
    r = ow / 2
    out = [(-w / 2, -DEPTH_BELOW), (-w / 2, h), (w / 2, h), (w / 2, -DEPTH_BELOW),
           (r, -DEPTH_BELOW), (r, spring)]
    out += arc(0, spring, r, 0, math.pi, 28)[1:-1]
    out += [(-r, spring), (-r, -DEPTH_BELOW)]
    return extrude_outline("arch_portal", out, 1.8, 0.09)


def aqueduct():
    n, bay, pier, deck, spring = 5, 4.2, 1.6, 1.4, -3.4
    total = n * bay + (n + 1) * pier
    x0 = -total / 2
    out = [(x0, -DEPTH_BELOW), (x0, 0.0), (x0 + total, 0.0), (x0 + total, -DEPTH_BELOW)]
    x = x0 + total - pier
    for i in range(n):
        r = bay / 2
        cx = x - r
        out += [(x, -DEPTH_BELOW), (x, spring)]
        out += arc(cx, spring, r, 0, math.pi, 22)[1:-1]
        out += [(x - bay, spring), (x - bay, -DEPTH_BELOW)]
        x -= bay + pier
    return extrude_outline("aqueduct", out, 1.6, 0.08)


def pier():
    # Unit-width viaduct support: two legs and a tall arch, top at y = 0.
    w, ow, spring = 1.0, 0.56, -3.0
    r = ow / 2
    out = [(-w / 2, -DEPTH_BELOW), (-w / 2, 0.0), (w / 2, 0.0), (w / 2, -DEPTH_BELOW),
           (r, -DEPTH_BELOW), (r, spring)]
    out += arc(0, spring, r, 0, math.pi, 20)[1:-1]
    out += [(-r, spring), (-r, -DEPTH_BELOW)]
    return extrude_outline("pier", out, 1.1, 0.05)


def lathe(name, profile, segs=56):
    """profile: list of (radius, y) from top to bottom."""
    bm = bmesh.new()
    rings = []
    for r, y in profile:
        ring = []
        for k in range(segs):
            a = 2 * math.pi * k / segs
            ring.append(bm.verts.new((math.cos(a) * r, math.sin(a) * r, y)))
        rings.append(ring)
    for i in range(len(rings) - 1):
        for k in range(segs):
            k2 = (k + 1) % segs
            bm.faces.new((rings[i][k], rings[i][k2], rings[i + 1][k2], rings[i + 1][k]))
    top = bm.verts.new((0, 0, profile[0][1]))
    for k in range(segs):
        bm.faces.new((top, rings[0][(k + 1) % segs], rings[0][k]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    bmesh.ops.triangulate(bm, faces=bm.faces[:])
    return new_obj(name, bm)


def column_flared():
    # Trumpet-shaped support: radius 1 at the top, flowing into a slim shaft.
    prof = [(0.98, -0.02), (1.0, -0.06), (1.0, -0.16), (0.97, -0.22)]
    for i in range(1, 15):
        t = i / 14
        r = 0.42 + 0.55 * (1 - t) ** 2.6
        prof.append((r, -0.22 - t * 2.9))
    prof += [(0.42, -6.0), (0.42, -DEPTH_BELOW)]
    return lathe("column_flared", prof)


def pillar():
    # Tall square pillar with a stepped capital.
    out = [(-0.8, -DEPTH_BELOW), (-0.8, -1.2), (-1.05, -1.0), (-1.05, 0.0),
           (1.05, 0.0), (1.05, -1.0), (0.8, -1.2), (0.8, -DEPTH_BELOW)]
    ob = extrude_outline("pillar", out, 1.6, 0.06)
    return ob


def finish(ob):
    bpy.ops.object.select_all(action="DESELECT")
    ob.select_set(True)
    bpy.context.view_layer.objects.active = ob
    try:
        bpy.ops.object.shade_smooth_by_angle(angle=math.radians(38))
    except Exception:
        bpy.ops.object.shade_smooth()
    mat = bpy.data.materials.get("stone") or bpy.data.materials.new("stone")
    if not ob.data.materials:
        ob.data.materials.append(mat)


reset()
pieces = [arch_portal(), aqueduct(), pier(), column_flared(), pillar()]
for i, ob in enumerate(pieces):
    finish(ob)
    ob.location.x = i * 14.0

for ob in pieces:
    bpy.ops.object.select_all(action="DESELECT")
    ob.select_set(True)
    loc = ob.location.copy()
    ob.location = (0, 0, 0)
    bpy.ops.export_scene.gltf(filepath=f"{OUT}/{ob.name}.glb", export_format="GLB", use_selection=True,
                              export_yup=True, export_apply=True, export_materials="NONE")
    ob.location = loc
    print("exported", ob.name, len(ob.data.polygons), "tris")

if BLEND:
    bpy.ops.wm.save_as_mainfile(filepath=BLEND)
