"""Puts the painted battle form on the skeleton every animation uses and saves characters/yuna_battle/body.glb: Armor, Sword, Glow, and Scabbard, which is her own from ../work/rigged.blend, untouched, in her own paint.
blender -b --factory-startup --python-exit-code 1 -P game_rig.py"""
import sys, os; D = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, os.path.join(os.path.dirname(D), 'build'))
from shapes import *
import re
# Which plates fly together when she puts her armor on (scripts/suit_up.gd): the first pattern that fits. Everything else is the body underneath.
GROUPS = [('visor', 'helm_visor'), ('brow', 'helm_brow'), ('guard0', 'helm_guard0'), ('guard1', 'helm_guard1'), ('guard2', 'helm_guard2'), ('jaw', 'helm_jaw'), ('shell', 'helm_shell|helm_crest'), ('body', 'helm_'), ('foot', 'instep_plate|heel_guard|jet'), ('greave', 'greave'), ('calf', 'calf_out|calf_in'), ('knee', 'poleyn|knee_cap'), ('cuisse', 'cuisse_low|cuisse_under|cuisse_l|layer_cuisse_'), ('thigh', 'cuisse_side|cuisse_back'), ('hip', 'hip_plate|belt_plate'), ('tail', 'tail'),
    ('belly', 'belly'), ('rib', 'rib'), ('sternum', 'sternum'), ('breast', 'breast|crescent|sweep'), ('collar', 'collar|gorget'), ('spine', 'spine'), ('scapula', 'scapula'), ('wing', 'wing'), ('hand', 'handplate|thumb|index|middle|ring|pinky'), ('vambrace', 'vambrace'), ('catcher', 'catcher'), ('couter', 'couter'), ('rerebrace', 'rerebrace|hoop'),
    ('pauldron', 'pauldron|eave|rail'), ('vee0', 'vee0'), ('vee1', 'vee1'), ('vee2', 'vee2')]
WHOLE = ('visor', 'brow', 'jaw', 'shell')      # both sides of these move as one
def group_of(name, right):
    if not name.startswith('x_'): return 'body'
    k = next((g for g, w in GROUPS if re.search(w, name[2:])), 'body'); return k if k == 'body' or k in WHOLE or not name.endswith('_l') else k + ('_r' if right else '_l')
bpy.ops.wm.open_mainfile(filepath=W + '/rigged.blend'); s = bpy.context.scene; arm = next(o for o in s.objects if o.type == 'ARMATURE')
def only(o, keep):      # leaves the loose pieces of which most faces are wanted
    b = bmesh.new(); b.from_mesh(o.data); b.faces.ensure_lookup_table(); seen = set(); dead = []
    for f in b.faces:
        if f.index in seen: continue
        piece, todo = [], [f]; seen.add(f.index)
        while todo: q = todo.pop(); piece.append(q); new = [w for v in q.verts for w in v.link_faces if w.index not in seen]; seen.update(w.index for w in new); todo += {w.index: w for w in new}.values()
        votes = [keep[q.index] for q in piece if keep[q.index] is not None]
        if not votes or sum(votes) * 2 <= len(votes): dead += piece
    bmesh.ops.delete(b, geom=dead, context='FACES'); b.to_mesh(o.data); b.free()
scabbard = bpy.data.objects['Metal']; names = json.load(open(W + '/parts.json'))['names']; tags = np.load(W + '/map_Metal_tag.npy', mmap_mode='r'); size = tags.shape[0]; uv = scabbard.data.uv_layers['UVMap'].data; part_at = {}
for p in scabbard.data.polygons:
    c = np.mean([uv[l].uv for l in p.loop_indices], 0); t = tags[int(np.clip(c[1] * size, 0, size - 1)), int(np.clip(c[0] * size, 0, size - 1))]; part_at[p.index] = names[int(round(float(t[0])))] if t[3] > .5 else None
dark = next(tuple(uv[p.loop_indices[0]].uv.lerp(uv[p.loop_indices[2]].uv, .5)) for p in sorted(scabbard.data.polygons, key=lambda p: -p.area) if part_at[p.index] == 'sheath_drive')
only(scabbard, {i: None if n is None else n.startswith('sheath') for i, n in part_at.items()}); scabbard.name = 'Scabbard'; scabbard.data.materials[0].name = 'Metal_yuna'
import katana      # the sword is out: a dark slot where it goes in
b = bmesh.new(); b.from_mesh(scabbard.data); layer = b.loops.layers.uv['UVMap']; skin = b.verts.layers.deform.verify(); hole = b.faces.new([b.verts.new(katana.at(-.0048, u, o)) for u, o in katana.OCT(.0235, .0085)]); b.normal_update(); hole.normal.dot(V(katana.D)) > 0 and hole.normal_flip()
for l in hole.loops: l[layer].uv = dark; l.vert[skin][scabbard.vertex_groups['pelvis'].index] = 1.
b.to_mesh(scabbard.data); b.free()
[bpy.data.objects.remove(o) for o in list(s.objects) if o not in (arm, scabbard)]; [bpy.data.materials.remove(m) for m in list(bpy.data.materials) if m.name != 'Metal_yuna']
with bpy.data.libraries.load(W + '/battle_model.blend') as (a, b): b.objects = [n for n in a.objects if n in ('Armor', 'Glass', 'Glow')]
[s.collection.objects.link(o) for o in b.objects]; body = next(o for o in b.objects if o.name == 'Armor')
ours = json.load(open(W + '/battle_parts.json'))['names']; t = np.empty(len(body.data.loops) * 4, np.float32); body.data.attributes['tag'].data.foreach_get('color', t); t = np.round(t[::4]).astype(int); q = bmesh.new(); q.from_mesh(body.data); q.faces.ensure_lookup_table(); bmesh.ops.delete(q, geom=[q.faces[p.index] for p in body.data.polygons if ours[t[p.loop_start]].startswith('sheath')], context='FACES'); q.to_mesh(body.data); q.free()
glow = next(o for o in b.objects if o.name == 'Glow'); numbers = ['body']; where = {}
for o in (body,):
    me = o.data; t = np.empty(len(me.loops) * 4, np.float32); me.attributes['tag'].data.foreach_get('color', t); t = np.round(t.reshape(-1, 4)).astype(int); starts = np.array([p.loop_start for p in me.polygons]); mine = []
    for a in starts:
        g = group_of(ours[t[a, 0]], t[a, 2] > 0)
        if g not in numbers: numbers.append(g)
        mine.append(numbers.index(g))
    layer = me.uv_layers.new(name='group'); per = np.repeat(mine, [len(p.loop_indices) for p in me.polygons]); layer.data.foreach_set('uv', np.stack([per, np.zeros(len(per))], 1).astype(np.float32).ravel()); me.uv_layers.active = me.uv_layers['UVMap']
    for i, g in enumerate(numbers):
        vs = sorted({v for p, m in zip(me.polygons, mine) if m == i for v in p.vertices}); share = {}
        for v in vs:
            for w in me.vertices[v].groups: share[w.group] = share.get(w.group, 0) + w.weight
        where[g] = (o.vertex_groups[max(share, key=share.get)].name, np.mean([me.vertices[v].co for v in vs], 0))
for o in b.objects:      # the drawn sword is a mesh of its own, so it can be put away, and so is its light
    me = o.data; d = np.zeros(len(me.polygons), np.int32); me.attributes['drawn'].data.foreach_get('value', d)
    if o in (body, glow) and d.any():
        for p, k in zip(me.polygons, d): p.select = bool(k)
        for q in list(me.edges) + list(me.vertices): q.select = False
        bpy.ops.object.select_all(action='DESELECT'); o.select_set(True); bpy.context.view_layer.objects.active = o; bpy.ops.object.mode_set(mode='EDIT'); bpy.context.tool_settings.mesh_select_mode = (False, False, True); bpy.ops.mesh.separate(type='SELECTED'); bpy.ops.object.mode_set(mode='OBJECT'); next(q for q in s.objects if q.type == 'MESH' and q.name not in ('Armor', 'Glass', 'Glow', 'Scabbard', 'Sword', 'SwordGlow')).name = 'Sword' if o == body else 'SwordGlow'
meshes = [o for o in s.objects if o.type == 'MESH']
for m in {o.data.materials[0] for o in meshes}: m.name = m.name.split('.')[0]      # the game tells materials by name
for o in meshes:
    if 'along' in o.data.uv_layers: o.data.uv_layers.remove(o.data.uv_layers['along'])
    for n in ('tint', 'tag', 'edge', 'say', 'drawn'):
        if n in o.data.attributes: o.data.attributes.remove(o.data.attributes[n])
    o.modifiers.clear(); o.parent = arm; o.modifiers.new('Armature', 'ARMATURE').object = arm; o.data.name = o.name
B = {b.name: b.matrix_local.copy() for b in arm.data.bones}; par = {b.name: b.parent.name if b.parent else None for b in arm.data.bones}; order = [b.name for b in arm.data.bones]
before = set(bpy.data.objects); bpy.ops.import_scene.gltf(filepath=GAME + '/assets/quaternius/UAL1_Standard.glb', bone_heuristic='BLENDER'); new = [o for o in bpy.data.objects if o not in before]; src = next(o for o in new if o.type == 'ARMATURE'); rest = {b.name: (src.matrix_world @ b.matrix_local) for b in src.data.bones}; [bpy.data.objects.remove(o) for o in new]
# the shared rest pose, as in ../build/rig.py: straight legs, arms out, soles on the ground
local = lambda M_, a, b: M_[a].inverted() @ M_[b].translation; low = sum((rest[a].to_3x3().normalized() @ local(B, a, b)).z for a, b in (('pelvis', 'thigh_l'), ('thigh_l', 'calf_l'), ('calf_l', 'foot_l'))); lift = B['foot_l'].translation.z - (B['pelvis'].translation.z + low); bpy.context.view_layer.objects.active = arm; bpy.ops.object.mode_set(mode='POSE'); T = {}
for n in order: p = par[n]; at = T[p] @ local(B, p, n) if p else B[n].translation; at = at + V((0, 0, lift)) if n == 'pelvis' else at; T[n] = M.Translation(at) @ rest[n].to_3x3().normalized().to_4x4(); arm.pose.bones[n].matrix = T[n]; bpy.context.view_layer.update()
bpy.ops.object.mode_set(mode='OBJECT'); bpy.ops.object.select_all(action='DESELECT'); arm.select_set(True); [o.select_set(True) for o in meshes]; os.makedirs(GAME + '/characters/yuna_battle', exist_ok=True)
bpy.ops.export_scene.gltf(filepath=GAME + '/characters/yuna_battle/body.glb', use_selection=True, export_rest_position_armature=False, export_materials='EXPORT', export_animations=False, export_apply=False, export_image_format='NONE', export_all_influences=False)
g = lambda n: V(B[n].translation); u = (g('middle_01_r') - g('hand_r')).normalized(); side = g('index_01_r') - g('pinky_01_r'); side = (side - side.dot(u) * u).normalized(); way = (side + u * .22).normalized(); print('LOOK', [(o.name, sum(len(p.vertices) - 2 for p in o.data.polygons), [m.name for m in o.data.materials]) for o in meshes], 'blade in the hand bone', tuple(round(k, 3) for k in B['hand_r'].to_3x3().inverted() @ way), 'fingers', tuple(round(k, 3) for k in B['hand_r'].to_3x3().inverted() @ u))
# ---- what the game needs to know to let the plates fly (scripts/armor_plan.gd)
H = json.load(open(D + '/fingers.json')); g = lambda n: np.array(H[n]) * (-1, 1, 1); K = katana; u = unit(g('middle_01') - g('hand')); side = g('index_01') - g('pinky_01'); side = unit(side - (side @ u) * u); palm = np.cross(u, side); palm = palm if palm[0] > 0 else -palm      # as in form.py, sword
at = (g('index_01') + g('pinky_01')) / 2 - u * .012 + palm * .030; O = np.array(K.OUT); old = M((K.D, K.UP, O)).transposed(); D_ = unit(side + u * .22); U_ = unit(u - (u @ D_) * D_); X_ = np.cross(D_, U_) * (1 if np.cross(K.D, K.UP) @ O > 0 else -1); q = (M((D_, U_, X_)).transposed() @ old.inverted()).to_4x4(); home = (M.Translation(at) @ q @ M.Translation(-V(K.at(-.095)))).inverted()
wrist = home @ V(g('hand')); way = lambda v: tuple(round(c, 3) for c in home.to_3x3() @ V(v)); print('LOOK gripping the sheathed sword: wrist', tuple(round(c, 3) for c in wrist), 'fingers', way(u), 'palm', way(palm), 'blade', way(D_), 'in the rest pose: fingers', tuple(np.round(u, 3)), 'palm', tuple(np.round(palm, 3)))
turn = M(((1, 0, 0, 0), (0, 0, 1, 0), (0, -1, 0, 0), (0, 0, 0, 1))); t = turn @ home @ turn.inverted(); f = lambda v: ', '.join('%.6g' % c for c in v)
open(GAME + '/characters/yuna_battle/armor.tres', 'w', newline='\n').write('[gd_resource type="Resource" script_class="ArmorPlan" format=3]\n\n[ext_resource type="Script" path="res://scripts/armor_plan.gd" id="1"]\n\n[resource]\nscript = ExtResource("1")\ntitles = PackedStringArray(%s)\nbones = PackedStringArray(%s)\nmiddles = PackedVector3Array(%s)\nsheathed = Transform3D(%s)\n' % (
    ', '.join('"%s"' % n for n in numbers), ', '.join('"%s"' % where[n][0] for n in numbers), ', '.join(f((where[n][1][0], where[n][1][2], -where[n][1][1])) for n in numbers), f([t[r][c] for r in range(3) for c in range(3)] + [t[r][3] for r in range(3)])))
print('LOOK', len(numbers), 'groups', numbers)
