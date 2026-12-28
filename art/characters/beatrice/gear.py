"""Beatrice's mechanic things, modeled around her resting figure: a spanner in her thigh pouch, a red rag, a screwdriver
through her bun, a smudge of grease on her cheek, and the spanner she works with. Each mesh is named <bone>__<thing>,
and scripts/ink_character.gd hangs it on that bone. Run after "make.py build beatrice":
blender -b --factory-startup --python-exit-code 1 -P gear.py -- <game folder>"""
import bpy, sys, json, math, os
import numpy as np
from mathutils import Vector as V, Matrix as M
from mathutils.bvhtree import BVHTree
GAME = sys.argv[sys.argv.index('--') + 1].replace('\\', '/'); HERE = GAME + '/art/characters/beatrice'
bpy.ops.wm.open_mainfile(filepath=HERE + '/work/rigged.blend'); s = bpy.context.scene; arm = bpy.data.objects['Armature']; J = json.load(open(HERE + '/character.json'))['joints']
at = {b.name: b.matrix_local.translation.copy() for b in arm.data.bones}; face = bpy.data.objects['Face']; body = bpy.data.objects['Body']
K = (at['Head'].z - at['foot_l'].z) / (J['head'][2] - J['ankle'][2]); G = lambda x, y, z: at['pelvis'] + (V((x, y, z)) - V(J['pelvis'])) * K      # drawing units to metres
new = []; rgb = lambda h: tuple(((int(h[i:i + 2], 16) / 255 + .055) / 1.055) ** 2.4 for i in (0, 2, 4)) + (1,)
def paint(o, colour):
    m = bpy.data.materials.get('Gear_' + colour) or bpy.data.materials.new('Gear_' + colour); m.use_nodes = True; m.node_tree.nodes['Principled BSDF'].inputs['Base Color'].default_value = rgb(colour); o.data.materials.append(m)
def mesh(verts, faces, colour, smooth=True):
    d = bpy.data.meshes.new('m'); d.from_pydata([tuple(v) for v in verts], [], faces); o = bpy.data.objects.new('m', d); s.collection.objects.link(o); paint(o, colour)
    import bmesh
    b = bmesh.new(); b.from_mesh(d); bmesh.ops.recalc_face_normals(b, faces=b.faces); b.to_mesh(d); b.free()
    for p in d.polygons: p.use_smooth = smooth
    return o
def turned(profile, a, b, colour, n=14):
    """A round thing from a to b: [(how far along, how thick), ...]."""
    z = (b - a).normalized(); x = z.orthogonal().normalized(); y = z.cross(x); v = [a + (b - a) * t + (x * math.cos(k * 2 * math.pi / n) + y * math.sin(k * 2 * math.pi / n)) * r for t, r in profile for k in range(n)]
    f = [(i * n + k, i * n + (k + 1) % n, (i + 1) * n + (k + 1) % n, (i + 1) * n + k) for i in range(len(profile) - 1) for k in range(n)] + [tuple(range(n)), tuple(range(len(v) - n, len(v)))]; return mesh(v, f, colour)
def spanner(L=.23, colour='a9adb0'):
    """A combination spanner lying along y, the ring at the far end, its middle at 0."""
    c = bpy.data.curves.new('c', 'CURVE'); c.dimensions = '2D'; c.fill_mode = 'BOTH'; c.extrude = .0022; c.bevel_depth = .0016; c.bevel_resolution = 2; w = .0068; h = L / 2; r = .0185
    def ring(pts): q = c.splines.new('POLY'); q.points.add(len(pts) - 1); q.use_cyclic_u = True; [setattr(q.points[i], 'co', (*p, 0, 1)) for i, p in enumerate(pts)]
    arc = lambda cy, r, a, b, n: [(r * math.sin(math.radians(a + (b - a) * i / n)), cy + r * math.cos(math.radians(a + (b - a) * i / n))) for i in range(n + 1)]
    top = arc(h, r, -158, 158, 30); jaw = lambda x, y, t=math.radians(15): (x * math.cos(t) - y * math.sin(t), -h + x * math.sin(t) + y * math.cos(t))
    low = [jaw(*p) for p in ((.012, .017), (.021, .004), (.020, -.010), (.0115, -.022), (.0095, -.004), (.004, .002), (-.004, .002), (-.0095, -.004), (-.0115, -.022), (-.020, -.010), (-.021, .004), (-.012, .017))]
    ring(top + [(w, h - .030), (w * .8, 0), (w, -h + .034)] + low + [(-w, -h + .034), (-w * .8, 0), (-w, h - .030)]); ring([(.0115 * math.sin(i * math.pi / 6), h + .0115 * math.cos(i * math.pi / 6)) for i in range(12)][::-1])
    o = bpy.data.objects.new('sp', c); s.collection.objects.link(o); d = bpy.data.meshes.new_from_object(o.evaluated_get(bpy.context.evaluated_depsgraph_get())); bpy.data.objects.remove(o); d.materials.clear(); o = bpy.data.objects.new('m', d); s.collection.objects.link(o); paint(o, colour); return o
def place(o, middle, along, flat): y = along.normalized(); z = (flat - y * flat.dot(y)).normalized(); o.data.transform(M.Translation(middle) @ M((y.cross(z), y, z)).transposed().to_4x4()); return o
def done(name, *parts):
    bpy.ops.object.select_all(action='DESELECT')
    for o in parts: o.select_set(True)
    bpy.context.view_layer.objects.active = parts[0]
    if len(parts) > 1: bpy.ops.object.join()
    parts[0].name = name; new.append(parts[0])
# in the pouch on her right thigh, ring end up
done('thigh_r__pouch_spanner', place(spanner(.20), G(-.1255, -.028, -.095), V((-.10, .10, 1)), V((-1, .25, 0))), place(spanner(.16, '8f8a80'), G(-.1255, -.046, -.105), V((-.05, -.16, 1)), V((-1, -.1, 0))))
# a rag hanging out from under her jacket
tree = BVHTree.FromPolygons([v.co for v in body.data.vertices], [tuple(p.vertices) for p in body.data.polygons]); nx, nz = 12, 16; v = []
def seat(x, z): h = tree.ray_cast(G(x, .2, z), V((0, -1, 0))); return h[0].y if h[0] else at['pelvis'].y
for j in range(nz + 1):
    t = j / nz; z = -.045 - .105 * t
    for i in range(nx + 1):
        u = i / nx * 2 - 1; x = .052 + u * (.013 + .017 * t); q = G(x, 0, z - .016 * t * abs(u) ** 1.5 + .008 * t * math.sin(u * 4 + 1)); v.append(V((q.x, np.mean([seat(x + e, min(z + k, -.078)) for e in (-.006, 0, .006) for k in (-.012, 0, .012)]) + .008 + .006 * t * math.sin(u * 7 + t * 2), q.z)))
rag = mesh(v, [(j * (nx + 1) + i, j * (nx + 1) + i + 1, (j + 1) * (nx + 1) + i + 1, (j + 1) * (nx + 1) + i) for j in range(nz) for i in range(nx)], 'a8382c'); m = rag.modifiers.new('t', 'SOLIDIFY'); m.thickness = .004; bpy.context.view_layer.objects.active = rag; bpy.ops.object.modifier_apply(modifier='t'); done('thigh_l__rag', rag)
# a screwdriver holding up her bun
a, b = G(-.078, .038, .474), G(.082, .060, .425); d = b - a
done('Head__screwdriver', turned([(0, .009), (.02, .0125), (.10, .0135), (.30, .0125), (.36, .0085), (.40, .0110), (.43, .0110)], a, b, 'c8622a'), turned([(.43, .0036), (.97, .0036), (1.0, .0052), (1.06, .0030)], a, b, 'a9adb0'))
# grease on her cheek and nose: thin patches that hug the skin
fm = face.data; skin = BVHTree.FromPolygons([q.co for q in fm.vertices], [tuple(p.vertices) for p in fm.polygons]); parts = []
for x, z, w, h, tilt, seed in ((.0235, .3085, .0068, .0022, -.35, 1), (.0215, .3040, .0040, .0013, -.25, 4)):
    c = []; n = 26
    for r in (0, .5, 1):
        for i in range(n):
            q = i * 2 * math.pi / n; e = r * (1 +   .10 * math.sin(3 * q + seed) + .04 * math.sin(7 * q + seed * 2)); X, Z = w * e * math.cos(q), h * e * math.sin(q); X, Z = X * math.cos(tilt) - Z * math.sin(tilt), X * math.sin(tilt) + Z * math.cos(tilt); p = G(x + X, -.4, z + Z); hit = skin.ray_cast(p, V((0, 1, 0))); c.append(hit[0] + hit[1] * .0007 * (1 if hit[1].y < 0 else -1))
    o = mesh(c, [(r * n + i, r * n + (i + 1) % n, (r + 1) * n + (i + 1) % n, (r + 1) * n + i) for r in range(2) for i in range(n)], 'b0948a')
    if sum((p.normal.y for p in o.data.polygons)) > 0: o.data.flip_normals()
    parts.append(o)
done('Head__grease', *parts)
# the spanner she works with, across her right palm, its jaws past the thumb
f1, f4, w = at['index_01_r'], at['pinky_01_r'], at['hand_r']; mid = (f1 + f4) / 2; across = (f1 - f4).normalized(); out = (mid - w).normalized(); palm = across.cross(out).normalized(); palm = palm if palm.dot(at['thumb_02_r'] - mid) > 0 else -palm
done('hand_r__spanner', place(spanner(.25), mid + out * .012 + palm * .026 + across * .065, -across, palm))
# the part she is mending: a small carburettor, held in her left fingers
f1, f4, w = at['index_01_l'], at['pinky_01_l'], at['hand_l']; mid = (f1 + f4) / 2; across = (f1 - f4).normalized(); out = (mid - w).normalized(); palm = across.cross(out).normalized(); palm = palm if palm.dot(at['thumb_02_l'] - mid) > 0 else -palm
c = mid + out * .030 + palm * .045; q = lambda a, b, d: c + across * a + out * b + palm * d
done('hand_l__part', turned([(0, .030), (.12, .031), (.12, .024), (.60, .024), (.62, .034), (.72, .034), (.74, .021), (1, .021)], q(-.050, 0, 0), q(.055, 0, 0), '8d9094', 18), turned([(0, .019), (.8, .019), (1, .012)], q(0, 0, .015), q(0, .004, .060), 'b08a4a'), turned([(0, .006), (1, .006)], q(-.01, -.045, .005), q(-.01, .050, .005), '5a5d60'), turned([(0, .012), (1, .012)], q(-.01, .046, .005), q(-.01, .054, .005), 'b08a4a'))
bpy.ops.object.select_all(action='DESELECT')
for o in new: o.select_set(True)
bpy.ops.export_scene.gltf(filepath=HERE + '/work/gear.glb', use_selection=True, export_animations=False, export_apply=True); print('LOOK', [(o.name, len(o.data.polygons)) for o in new])
json.dump({k: [round(q, 3) for q in p] for k, p in at.items() if k in ('pelvis', 'spine_03', 'neck_01', 'Head', 'upperarm_l', 'lowerarm_l', 'hand_l', 'middle_01_l', 'thigh_l', 'calf_l', 'foot_l', 'ball_l')}, sys.stdout); print()
for n, q in dict(eye=(0, -.0825, .330), chin=(0, -.08, .277), bun=(0, .05, .455), crown=(0, 0, .42), belt=(0, -.09, .02), hip_side=(.10, -.02, .03), mask=(0, -.09, .24), goggles=(0, -.1, .39)).items(): print('PLACE', n, [round(c, 3) for c in G(*q)])
