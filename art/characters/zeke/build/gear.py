"""Zeke's bat: scuffed metal, with a worn reddish grip. Saves characters/zeke/gear.glb with the bat twice: on his back (spine_03__bat) and in his
right hand (hand_r__bat), which shows only while a habit holds it. Places come from BAT0 and BAT1 in shape.py. After "make.py outfit zeke":
blender -b --factory-startup --python-exit-code 1 work/outfit.blend -P gear.py        and then "make.py face zeke", which fits the bat to his proportions."""
import bpy, os, math, numpy as np
from mathutils import Vector as V
H = os.path.dirname(os.path.dirname(os.path.abspath(__file__))).replace('\\', '/'); GAME = os.path.dirname(os.path.dirname(os.path.dirname(H)))
unit = lambda a: np.asarray(a, float) / np.linalg.norm(a); arm = next(o for o in bpy.data.objects if o.type == 'ARMATURE'); at = {b.name: np.array(b.head_local) for b in arm.data.bones}
STEEL, DARK, SCUFF, GRIP, GRIP2, RING = 'a9adb2', '7f848b', 'cdd0d3', '7c4a40', '5e3a35', '2a2527'
line = [l for l in open(H + '/build/shape.py', encoding='utf-8') if l.startswith('BAT0')][0]; env = dict(np=np, unit=unit); exec(line, env); BAT0, BU = env['BAT0'], unit(env['BU'])
# along the bat from its knob: how far, how thick
SHAPE = [(0, .006), (.002, .0205), (.007, .0245), (.013, .0245), (.019, .0190), (.026, .0142), (.05, .0136), (.30, .0142), (.36, .0165), (.43, .0215), (.50, .0270), (.57, .0310), (.64, .0325), (.745, .0325), (.760, .0315), (.770, .0270), (.775, .0150), (.776, .001)]
lin = lambda h: tuple((lambda c: c / 12.92 if c < .04045 else ((c + .055) / 1.055) ** 2.4)(int(h[i:i + 2], 16) / 255) for i in (0, 2, 4)); mats = {}
def mat(c):
    if c not in mats: m = bpy.data.materials.new('bat_' + c); m.use_nodes = True; m.node_tree.nodes['Principled BSDF'].inputs['Base Color'].default_value = (*lin(c), 1); mats[c] = m
    return mats[c]
def bat(name, start, way, turn=0.):
    way = unit(way); u = unit(np.cross(way, (.2, 1, .1))); w = np.cross(way, u); n = 28; rng = np.random.default_rng(8)
    s = np.unique(np.r_[[q[0] for q in SHAPE], np.linspace(.03, .33, 41), np.linspace(.34, .76, 60)]); r = np.interp(s, [q[0] for q in SHAPE], [q[1] for q in SHAPE]); v, f, c = [], [], []
    for a, b in zip(s, r):
        for k in range(n):
            q = 2 * math.pi * k / n; wrap = ((a - .028) / .024 + k / n) % 1 if .028 < a < .315 else 0; rr = b + (.0024 - .0014 * abs(wrap * 2 - 1) ** 4 if .028 < a < .315 else 0); v.append(start + way * a + (u * math.cos(q) + w * math.sin(q)) * rr)
    dents = [(rng.uniform(.47, .75), rng.uniform(0, 1), rng.uniform(.010, .030), rng.uniform(.03, .10)) for _ in range(16)]
    for i in range(len(s) - 1):
        for k in range(n):
            f.append((i * n + k, i * n + (k + 1) % n, (i + 1) * n + (k + 1) % n, (i + 1) * n + k)); a = (s[i] + s[i + 1]) / 2
            if .028 < a < .315: g = ((a - .028) / .024 + k / n) % 1; col = GRIP2 if g > .84 or rng.random() < .05 else GRIP
            elif .315 <= a < .325 or a < .020 and False: col = RING
            elif a < .028: col = DARK
            else: col = STEEL if not any(abs(a - d[0]) < d[2] and abs((k / n - d[1] + .5) % 1 - .5) < d[3] * (1 - abs(a - d[0]) / d[2]) for d in dents) else (SCUFF if rng.random() < .6 else DARK); col = DARK if .455 < a < .462 or .757 < a < .762 else col
            c.append(col)
    f += [tuple(range(n)), tuple(range((len(s) - 1) * n, len(s) * n))]; c += [DARK, STEEL]; me = bpy.data.meshes.new(name); me.from_pydata([tuple(p) for p in v], [], f); o = bpy.data.objects.new(name, me); bpy.context.scene.collection.objects.link(o)
    names = sorted(set(c)); [me.materials.append(mat(q)) for q in names]
    for p, q in zip(me.polygons, c): p.material_index = names.index(q); p.use_smooth = True
    import bmesh; b = bmesh.new(); b.from_mesh(me); bmesh.ops.recalc_face_normals(b, faces=b.faces); b.to_mesh(me); b.free(); return o
back = bat('spine_03__bat', BAT0, BU)
# in the hand: across the palm, just inside the knuckles, the barrel on the thumb's side
R = lambda n: at[n + '_r']; knuckles = (R('index_01') + R('middle_01') + R('ring_01') + R('pinky_01')) / 4; across = unit(R('index_01') - R('pinky_01')); along = unit(knuckles - R('hand')); palm = np.cross(along, across); palm = palm if palm @ (R('thumb_02') - knuckles) > 0 else -palm
grip = R('hand') + (knuckles - R('hand')) * .92 + palm * .026; hand = bat('hand_r__bat', grip - across * .165, across)
bpy.ops.object.select_all(action='DESELECT'); back.select_set(True); hand.select_set(True); bpy.context.view_layer.objects.active = back
bpy.ops.export_scene.gltf(filepath=GAME + '/characters/' + os.path.basename(H) + '/gear.glb', use_selection=True, export_materials='EXPORT', export_animations=False, export_image_format='NONE'); print('LOOK bat', len(back.data.vertices), 'palm', palm.round(2), 'across', across.round(2))
