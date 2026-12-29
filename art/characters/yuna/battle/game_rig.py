"""Puts the painted battle form on the skeleton every animation uses and saves characters/yuna_battle/body.glb: Armor, Sword, Glass and Glow.
blender -b --factory-startup --python-exit-code 1 -P game_rig.py"""
import sys, os; D = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, os.path.join(os.path.dirname(D), 'build'))
from shapes import *
bpy.ops.wm.open_mainfile(filepath=W + '/rigged.blend'); s = bpy.context.scene; arm = next(o for o in s.objects if o.type == 'ARMATURE'); [bpy.data.objects.remove(o) for o in list(s.objects) if o != arm]; [bpy.data.materials.remove(m) for m in list(bpy.data.materials)]
with bpy.data.libraries.load(W + '/battle_model.blend') as (a, b): b.objects = [n for n in a.objects if n in ('Armor', 'Glass', 'Glow')]
[s.collection.objects.link(o) for o in b.objects]; body = next(o for o in b.objects if o.name == 'Armor')
for o in b.objects:      # the drawn sword is a mesh of its own, so it can be put away
    me = o.data; d = np.zeros(len(me.polygons), np.int32); me.attributes['drawn'].data.foreach_get('value', d)
    if o == body and d.any():
        for p, k in zip(me.polygons, d): p.select = bool(k)
        for q in list(me.edges) + list(me.vertices): q.select = False
        bpy.ops.object.select_all(action='DESELECT'); o.select_set(True); bpy.context.view_layer.objects.active = o; bpy.ops.object.mode_set(mode='EDIT'); bpy.context.tool_settings.mesh_select_mode = (False, False, True); bpy.ops.mesh.separate(type='SELECTED'); bpy.ops.object.mode_set(mode='OBJECT'); next(q for q in s.objects if q.type == 'MESH' and q.name not in ('Armor', 'Glass', 'Glow')).name = 'Sword'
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
