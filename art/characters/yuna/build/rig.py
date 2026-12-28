"""Puts painted Yuna on the skeleton every animation uses, with her face's expressions, and saves characters/yuna/body.glb.
blender -b --factory-startup --python-exit-code 1 -P rig.py"""
import sys, os; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from shapes import *
bpy.ops.wm.open_mainfile(filepath=W + '/model.blend'); s = bpy.context.scene; JT = json.load(open(W + '/parts.json'))['joints']; C = json.load(open(HERE + '/character.json'))
with bpy.data.libraries.load(W + '/head.blend') as (a, b): b.objects = ['Face']
face = b.objects[0]; s.collection.objects.link(face); face.name = 'Face'
before = set(bpy.data.objects); bpy.ops.import_scene.gltf(filepath=GAME + '/assets/quaternius/UAL1_Standard.glb', bone_heuristic='BLENDER'); new = [o for o in bpy.data.objects if o not in before]; src = next(o for o in new if o.type == 'ARMATURE')
rest = {b.name: (src.matrix_world @ b.matrix_local) for b in src.data.bones}; par = {b.name: b.parent.name if b.parent else None for b in src.data.bones}; order = [b.name for b in src.data.bones]; [bpy.data.objects.remove(o) for o in new]
fit = {'root': V((0, 0, 0))}
for k, (x, y, z) in JT.items():
    if k in ('pelvis', 'spine_01', 'spine_02', 'spine_03', 'neck_01', 'Head'): fit[k] = V((x, y, z))
    else: fit[k + '_l'] = V((x, y, z)); fit[k + '_r'] = V((-x, y, z))
aim = {'upperarm': 'lowerarm', 'lowerarm': 'hand', 'thigh': 'calf', 'calf': 'foot', 'foot': 'ball'}; B, turned_ = {}, {}
for n in order:      # each bone keeps the shared layout, turned to lie along her own limb
    r = rest[n]; b, side = n[:-2], n[-2:]; p = par[n]
    if b in aim: q = (rest[aim[b] + side].translation - r.translation).rotation_difference(fit[aim[b] + side] - fit[n]).to_matrix()
    elif b == 'hand':
        def frame(at): x = (at['middle_01' + side] - at['hand' + side]).normalized(); z = x.cross(at['pinky_01' + side] - at['index_01' + side]).normalized(); return M((x, z.cross(x), z)).transposed()
        q = frame(fit) @ frame({k: v.translation for k, v in rest.items()}).inverted()
    elif b[-3:] in ('_01', '_02', '_03') and n in fit and b.startswith(('index', 'middle', 'ring', 'pinky', 'thumb')):
        q = turned_[p]
        if b[-3:] != '_03': k = b[:-1] + str(int(b[-1]) + 1) + side; q = (q @ (rest[k].translation - r.translation)).rotation_difference(fit[k] - fit[n]).to_matrix() @ q
    elif p and b.startswith(('ball', 'index', 'middle', 'ring', 'pinky', 'thumb')): q = turned_[p]
    else: q = M.Identity(3)
    turned_[n] = q; at = fit[n] if n in fit else B[p].translation + q @ (r.translation - rest[p].translation) * .92; B[n] = M.Translation(at) @ (q @ r.to_3x3().normalized()).to_4x4()
arm = bpy.data.objects.new('Armature', bpy.data.armatures.new('Armature')); s.collection.objects.link(arm); bpy.context.view_layer.objects.active = arm; bpy.ops.object.mode_set(mode='EDIT')
for n in order:
    e = arm.data.edit_bones.new(n); e.length = .06; e.matrix = B[n]
    if par[n]: e.parent = arm.data.edit_bones[par[n]]
bpy.ops.object.mode_set(mode='OBJECT'); g = face.vertex_groups; [g.remove(q) for q in list(g)]; face.vertex_groups.new(name='Head').add(list(range(len(face.data.vertices))), 1, 'REPLACE')
# expressions, as every character from the kit has them
kb = face.data.shape_keys.key_blocks; get = lambda n: np.array([d.co for d in kb[n].data]); b0 = get(kb[0].name); look = {k.name: k.value for k in kb if k.value > 0 and k != kb[0]}; base = b0 + sum(v * (get(k) - b0) for k, v in look.items()); dl = lambda n: get(n) - b0; less = lambda n, k: dl(n) * k - sum(v * dl(m) for m, v in look.items() if m[:7] == n[:7]) * k; L_ = lambda n: look.get(n, 0)
mouth = sum(v * dl(m) for m, v in look.items() if m.startswith('Fcl_MTH')); shapes = dict(blink=less('Fcl_EYE_Close', 1.), talk=dl('Fcl_MTH_A') * .6 - mouth, smirk=dl('Fcl_MTH_Fun') * .9 - mouth * .6, focus=dl('Fcl_BRW_Angry') * .7 - dl('Fcl_BRW_Sorrow') * L_('Fcl_BRW_Sorrow') + dl('Fcl_EYE_Angry') * .4, grit=dl('Fcl_MTH_I') * .55 + dl('Fcl_MTH_Angry') * .2 - mouth, brows_up=dl('Fcl_BRW_Surprised') * .6 + dl('Fcl_EYE_Spread') * .3,
    smile=less('Fcl_MTH_Fun', 1.), joy=less('Fcl_MTH_Joy', .8) + less('Fcl_EYE_Joy', 1.) + dl('Fcl_BRW_Joy') * .4, wink=less('Fcl_EYE_Close_L', 1.), surprise=less('Fcl_MTH_O', .6) + dl('Fcl_BRW_Surprised') * .7 + dl('Fcl_EYE_Surprised') * .5)
face.shape_key_clear(); face.data.vertices.foreach_set('co', base.ravel()); face.shape_key_add(name='Basis')
for k, v in shapes.items(): q = face.shape_key_add(name=k, from_mix=False); q.data.foreach_set('co', (base + v).ravel()); q.value = 0
c = V((0, C['face']['front_y'] + .122, C['face']['eye_z'] - .011)); face.data.update(); N = []      # her face is lit as one simple rounded form
for v in face.data.vertices: p = v.co - c; p.z *= .22; N.append((p.normalized() * .78 + v.normal * .22).normalized())
face.data.normals_split_custom_set_from_vertices(N)
meshes = [o for o in s.objects if o.type == 'MESH']
for o in meshes:
    if 'along' in o.data.uv_layers: o.data.uv_layers.remove(o.data.uv_layers['along'])
    for a in ('tint', 'tag', 'edge', 'src', 'weight'):
        if a in o.data.attributes and o.data.attributes[a].domain != 'POINT' or a == 'src' and a in o.data.attributes: o.data.attributes.remove(o.data.attributes[a])
    for m in list(o.modifiers): o.modifiers.remove(m)
    o.parent = arm; m = o.modifiers.new('Armature', 'ARMATURE'); m.object = arm
used = {m for o in meshes for m in o.data.materials}; [bpy.data.materials.remove(m) for m in list(bpy.data.materials) if m not in used]
for m in bpy.data.materials: m.name = m.name.split('.')[0]
print('LOOK materials', sorted(m.name for m in bpy.data.materials))
bpy.ops.wm.save_as_mainfile(filepath=W + '/rigged.blend')
# the shared rest pose: straight legs, arms out. Her hips are lifted so her soles stay on the ground
local = lambda M_, a, b: M_[a].inverted() @ M_[b].translation; low = sum((rest[a].to_3x3().normalized() @ local(B, a, b)).z for a, b in (('pelvis', 'thigh_l'), ('thigh_l', 'calf_l'), ('calf_l', 'foot_l'))); lift = B['foot_l'].translation.z - (B['pelvis'].translation.z + low); bpy.context.view_layer.objects.active = arm; bpy.ops.object.mode_set(mode='POSE'); T = {}
for n in order: p = par[n]; at = T[p] @ local(B, p, n) if p else B[n].translation; at = at + V((0, 0, lift)) if n == 'pelvis' else at; T[n] = M.Translation(at) @ rest[n].to_3x3().normalized().to_4x4(); arm.pose.bones[n].matrix = T[n]; bpy.context.view_layer.update()
bpy.ops.object.mode_set(mode='OBJECT'); print('LOOK hips', round(T['pelvis'].translation.z, 3), 'lift', round(lift, 3), 'meshes', [(o.name, len(o.data.vertices)) for o in meshes]); bpy.ops.object.select_all(action='DESELECT'); arm.select_set(True); [o.select_set(True) for o in meshes]
bpy.ops.export_scene.gltf(filepath=GAME + '/characters/yuna/body.glb', use_selection=True, export_rest_position_armature=False, export_materials='EXPORT', export_animations=False, export_morph_normal=False, export_apply=False, export_image_format='NONE', export_all_influences=False)
