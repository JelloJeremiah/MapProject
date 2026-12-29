"""Puts the painted battle form on the skeleton every animation uses and saves characters/yuna_battle/body.glb: Armor, Sword, Glass, Glow, and Scabbard, which is her own from ../work/rigged.blend, untouched, in her own paint.
blender -b --factory-startup --python-exit-code 1 -P game_rig.py"""
import sys, os; D = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, os.path.join(os.path.dirname(D), 'build'))
from shapes import *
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
for o in b.objects:      # the drawn sword is a mesh of its own, so it can be put away
    me = o.data; d = np.zeros(len(me.polygons), np.int32); me.attributes['drawn'].data.foreach_get('value', d)
    if o == body and d.any():
        for p, k in zip(me.polygons, d): p.select = bool(k)
        for q in list(me.edges) + list(me.vertices): q.select = False
        bpy.ops.object.select_all(action='DESELECT'); o.select_set(True); bpy.context.view_layer.objects.active = o; bpy.ops.object.mode_set(mode='EDIT'); bpy.context.tool_settings.mesh_select_mode = (False, False, True); bpy.ops.mesh.separate(type='SELECTED'); bpy.ops.object.mode_set(mode='OBJECT'); next(q for q in s.objects if q.type == 'MESH' and q.name not in ('Armor', 'Glass', 'Glow', 'Scabbard')).name = 'Sword'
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
