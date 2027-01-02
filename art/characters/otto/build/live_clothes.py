"""Otto's clothes live in the open Blender, through the Blender MCP, in the pose he really stands in and beside Jericho, who has the same body. In execute_blender_code:
    ns = {'__file__': r'<project>/art/characters/otto/build/live_clothes.py'}; exec(open(ns['__file__'], encoding='utf-8').read(), ns); result = ns['compare']()
It empties the open scene first and runs shape.py (20 seconds). Needs poses.json (tests/save_poses.gd). Saves work/c_<who>_<view>.png and gives back how wide each of them is, in cm, at every height:
across both arms, and the trunk or legs alone."""
import bpy, json, math, os, sys, numpy as np
from mathutils import Matrix, Vector
B = os.path.dirname(os.path.abspath(__file__)).replace('\\', '/'); H = os.path.dirname(B); GAME = os.path.dirname(os.path.dirname(os.path.dirname(H))); W = H + '/work'
VIEWS = (('front', 0), ('back', 180), ('side', 90), ('slant', -38))
def stand(arm, pose):      # only the directions of the bones, so it fits shoulders of any width
    C = Matrix(((1, 0, 0), (0, 0, -1), (0, 1, 0))); now = {}; arm.data.pose_position = 'POSE'
    for b in arm.pose.bones:
        rest, up = b.bone.matrix_local, b.parent; usual = now[up.name] @ up.bone.matrix_local.inverted() @ rest if up else rest.copy()
        if b.name in pose: q = pose[b.name]; m = (C @ Matrix((q[0:3], q[4:7], q[8:11])) @ C.inverted() @ rest.to_3x3()).to_4x4(); m.translation = usual.translation; now[b.name] = m
        else: now[b.name] = usual
        b.matrix_basis = usual.inverted() @ now[b.name]
    bpy.context.view_layer.update()
def proportion(arm, objects, want):      # the same sum as the last step of the build, bases/reproportion.py
    sys.path.insert(0, GAME + '/art/characters/bases'); sys.modules.pop('proportions', None); from proportions import Proportions, LIMB
    game = lambda p: np.stack([p[:, 0], p[:, 2], -p[:, 1]], 1); back = lambda p: np.stack([p[:, 0], -p[:, 2], p[:, 1]], 1); limb = lambda n: n.split('_')[0] in LIMB
    T = Proportions({b.name: game(np.array([b.head_local[:]]))[0] for b in arm.data.bones}, **want); drop = np.array((0, 0, -T.trunk))
    for o in objects:
        me = o.data; p = np.zeros(len(me.vertices) * 3); me.vertices.foreach_get('co', p); p = p.reshape(-1, 3); names = {g.index: limb(g.name) for g in o.vertex_groups}; w = np.array([sum(g.weight for g in v.groups if names[g.group]) / max(sum(g.weight for g in v.groups), 1e-9) for v in me.vertices])[:, None]
        new = back(T.go(game(p))) * (1 - w) + (p + drop) * w
        if me.shape_keys:
            for k in me.shape_keys.key_blocks: q = np.zeros(p.size); k.data.foreach_get('co', q); k.data.foreach_set('co', (q.reshape(-1, 3) + new - p).ravel())
        me.vertices.foreach_set('co', new.ravel()); me.update()
    bpy.context.view_layer.objects.active = arm; arm.hide_set(False); bpy.ops.object.mode_set(mode='EDIT')
    for b in arm.data.edit_bones: b.use_connect = False
    for b in arm.data.edit_bones: h = np.array([b.head[:]]); d = Vector((h + drop if limb(b.name) else back(T.go(game(h))))[0] - h[0]); b.head, b.tail = b.head + d, b.tail + d
    bpy.ops.object.mode_set(mode='OBJECT')
def shoot(who, objects, kind):
    s = bpy.context.scene; c = bpy.data.objects.get('look') or bpy.data.objects.new('look', bpy.data.cameras.new('look'))
    if c.name not in s.collection.objects: s.collection.objects.link(c)
    s.camera = c; c.data.type = 'ORTHO'; c.data.ortho_scale = 1.95; s.render.engine = 'BLENDER_WORKBENCH'; d = s.display.shading; d.light = 'STUDIO'; d.color_type = kind; d.show_cavity = True; d.cavity_type = 'BOTH'; d.show_object_outline = True; d.background_type = 'VIEWPORT'; d.background_color = (.85, .87, .88); s.view_settings.view_transform = 'Standard'; s.render.resolution_x, s.render.resolution_y, s.render.resolution_percentage = 420, 900, 100
    for o in s.objects: o.hide_render = o not in objects
    for name, a in VIEWS: v = Vector((math.sin(math.radians(a)), -math.cos(math.radians(a)), .06)).normalized(); c.location = Vector((0, 0, .93)) + v * 5; c.rotation_euler = v.to_track_quat('Z', 'Y').to_euler(); s.render.filepath = f'{W}/c_{who}_{name}.png'; bpy.ops.render.render(write_still=True)
def widths(objects):
    dep = bpy.context.evaluated_depsgraph_get(); P, A = [], []
    for o in objects:
        if o.name.startswith(('Hair', 'Locks', 'Face', 'Skull', 'Metal')): continue
        names = {g.index: g.name for g in o.vertex_groups}; e = o.evaluated_get(dep); me = e.to_mesh()
        if len(me.vertices) != len(o.data.vertices): e.to_mesh_clear(); continue
        for v, w in zip(o.data.vertices, me.vertices): P.append((o.matrix_world @ w.co)[:]); A.append(sum(g.weight for g in v.groups if names[g.group].split('_')[0] in ('upperarm', 'lowerarm', 'hand', 'index', 'middle', 'ring', 'pinky', 'thumb')))
        e.to_mesh_clear()
    P, A = np.array(P), np.array(A); out = {}
    for z in range(150, 20, -10): k = abs(P[:, 2] * 100 - z) < 1.5; t = k & (A < .5); out[z] = [round(float(np.ptp(P[q, 0])) * 100, 1) if q.any() else None for q in (k, t)]
    return out
def guest(path):
    old = set(bpy.data.objects); bpy.ops.import_scene.gltf(filepath=path); new = [o for o in bpy.data.objects if o not in old]; return next(o for o in new if o.type == 'ARMATURE'), [o for o in new if o.type == 'MESH' and not o.name.startswith('Ico')]
def q0(o): q = np.zeros(len(o.data.vertices) * 3); o.data.vertices.foreach_get('co', q); return q.reshape(-1, 3)
def compare(others=('jericho', 'before'), want=None):
    pose = json.load(open(H + '/poses.json'))['stand_0']; sys.argv = ['blender', '--', 'layout']; e = {'__file__': B + '/bake.py', '__name__': '__main__'}; exec(compile(open(B + '/bake.py', encoding='utf-8').read(), B + '/bake.py', 'exec'), e)      # shape.py, joined and tied to the bones
    arm = next(o for o in bpy.context.scene.objects if o.type == 'ARMATURE'); mine = [o for o in bpy.context.scene.objects if o.type == 'MESH' and (o.name.endswith('_new') or o.name in ('Face', 'Hair'))]
    for o in mine:
        m = next((q for q in o.modifiers if q.type == 'ARMATURE'), None) or o.modifiers.new('Armature', 'ARMATURE'); m.object = arm; m.show_render = m.show_viewport = True
        if 'tint' in o.data.attributes: o.data.color_attributes.active_color = o.data.color_attributes['tint']; o.data.color_attributes.render_color_index = o.data.color_attributes.active_color_index
    taste = json.load(open(H + '/planes.json')); J = np.array((0, .033, 1.640))      # finish_head.py sets the head so afterwards
    for o in mine:
        if o.name in ('Face', 'Hair'):
            for at in [k.data for k in o.data.shape_keys.key_blocks] if o.data.shape_keys else [o.data.vertices]: q = np.zeros(len(at) * 3); at.foreach_get('co', q); at.foreach_set('co', (J + (q.reshape(-1, 3) - J) * taste['head_size'] - (0, 0, taste['head_down'])).ravel())
            if o.data.shape_keys: o.data.vertices.foreach_set('co', (J + (q0(o) - J) * taste['head_size'] - (0, 0, taste['head_down'])).ravel())
    if want is None and os.path.exists(H + '/proportions.json'): want = json.load(open(H + '/proportions.json'))
    if want: proportion(arm, mine, want)
    stand(arm, pose); shoot('now', mine, 'VERTEX'); out = {'now': widths(mine)}
    for who in others:
        a, m = guest(f'{W}/before_body.glb' if who == 'before' else f'{GAME}/characters/{who}/body.glb'); stand(a, pose); shoot(who, m, 'TEXTURE'); out[who] = widths(m)
    return out
