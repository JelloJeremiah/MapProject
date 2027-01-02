"""Otto's potions: three vials in the holder on his left thigh (thigh_l__vials), and a round flask for his right hand (hand_r__flask), which shows only while a habit holds it.
Saves characters/otto/gear.glb. What glows has the material Glow; its color is glow_color on his scene. After "make.py outfit otto":
blender -b --factory-startup --python-exit-code 1 work/outfit.blend -P gear.py
Its last line fits them to his proportions (proportions.json), as the build did with his body."""
import bpy, bmesh, os, math, numpy as np
H = os.path.dirname(os.path.dirname(os.path.abspath(__file__))).replace('\\', '/'); GAME = os.path.dirname(os.path.dirname(os.path.dirname(H)))
unit = lambda a: np.asarray(a, float) / np.linalg.norm(a); arm = next(o for o in bpy.data.objects if o.type == 'ARMATURE'); at = {b.name: np.array(b.head_local) for b in arm.data.bones}
CORK, CORK2, BRASS, GLASS, RIM, VIOLET = '9a6f47', '7d5636', 'cf9c38', 'cfe0df', 'eef6f4', '9a3fb0'
lin = lambda h: tuple((lambda c: c / 12.92 if c < .04045 else ((c + .055) / 1.055) ** 2.4)(int(h[i:i + 2], 16) / 255) for i in (0, 2, 4)); mats = {}
def mat(c):
    if c not in mats: m = bpy.data.materials.new('Glow' if c == 'Glow' else 'potion_' + c); m.use_nodes = True; m.node_tree.nodes['Principled BSDF'].inputs['Base Color'].default_value = (*lin('5fe08a' if c == 'Glow' else c), 1); mats[c] = m
    return mats[c]
class Thing:
    def __init__(s): s.v, s.f, s.c = [], [], []
    def turned(s, a, way, profile, n=22):      # [(how far along, radius, color from here on), ...]
        way = unit(way); u = unit(np.cross(way, (.3, 1, .1))); w = np.cross(way, u); k0 = len(s.v)
        for d, r, _ in profile: s.v += [tuple(a + way * d + (u * math.cos(2 * math.pi * k / n) + w * math.sin(2 * math.pi * k / n)) * max(r, .0003)) for k in range(n)]
        for i in range(len(profile) - 1): s.f += [(k0 + i * n + k, k0 + i * n + (k + 1) % n, k0 + (i + 1) * n + (k + 1) % n, k0 + (i + 1) * n + k) for k in range(n)]; s.c += [profile[i][2]] * n
    def save(s, name):
        me = bpy.data.meshes.new(name); me.from_pydata(s.v, [], s.f); o = bpy.data.objects.new(name, me); bpy.context.scene.collection.objects.link(o); names = sorted(set(s.c)); [me.materials.append(mat(q)) for q in names]
        for p, q in zip(me.polygons, s.c): p.material_index = names.index(q); p.use_smooth = True
        b = bmesh.new(); b.from_mesh(me); bmesh.ops.recalc_face_normals(b, faces=b.faces); b.to_mesh(me); b.free(); return o
up = np.array((0, 0, 1.)); vials = Thing()
for p, juice, fill in zip(np.load(H + '/work/slots.npz')['slots'], ('Glow', VIOLET, 'Glow'), (.070, .056, .062)):
    R = .0112; vials.turned(p - up * .050, up, [(0, .0005, juice), (.003, .0060, juice), (.007, .0098, juice), (.011, R, juice), (fill, R, RIM), (fill + .002, R, GLASS), (.082, R, GLASS), (.088, .0085, BRASS), (.088, .0094, BRASS), (.0945, .0094, BRASS), (.0945, .0074, CORK), (.108, .0082, CORK2), (.108, .0002, CORK2)])
vials = vials.save('thigh_l__vials')
R = lambda n: at[n + '_r']; knuckles = (R('index_01') + R('middle_01') + R('ring_01') + R('pinky_01')) / 4; across = unit(R('index_01') - R('pinky_01')); along = unit(knuckles - R('hand')); palm = np.cross(along, across); palm = palm if palm @ (R('thumb_02') - knuckles) > 0 else -palm
grip = R('hand') + (knuckles - R('hand')) * .92 + palm * .024; flask = Thing(); B, rn = .039, .0105      # held by its neck, the round belly below the little finger
ball = [(B - B * math.cos(a), B * math.sin(a)) for a in np.linspace(.02, math.pi - math.asin(rn / B), 22)]; level = B * 1.25
flask.turned(grip - across * .128, across, [(d, r, 'Glow' if d < level else RIM if d < level + .004 else GLASS) for d, r in ball] + [(.110, rn, GLASS), (.150, rn, BRASS), (.150, .0135, BRASS), (.157, .0135, BRASS), (.157, .0095, CORK), (.176, .0112, CORK2), (.176, .0002, CORK2)], 28); flask = flask.save('hand_r__flask')
bpy.ops.object.select_all(action='DESELECT'); vials.select_set(True); flask.select_set(True); bpy.context.view_layer.objects.active = vials
bpy.ops.export_scene.gltf(filepath=GAME + '/characters/otto/gear.glb', use_selection=True, export_materials='EXPORT', export_animations=False, export_image_format='NONE'); print('LOOK potions', len(vials.data.vertices), len(flask.data.vertices), 'palm', palm.round(2), 'across', across.round(2))
import sys, runpy; sys.argv = ['reproportion.py', 'otto']; runpy.run_path(os.path.dirname(H) + '/bases/reproportion.py')
