"""Puts painted Beatrice on her own skeleton and saves characters/beatrice/body.glb: her face, hair and neck as they were, and everything else from bake.py.
blender -b --factory-startup --python-exit-code 1 work/outfit.blend -P rig.py        Then "make.py face beatrice"."""
import bpy, os, json, struct
H = os.path.dirname(os.path.dirname(os.path.abspath(__file__))).replace('\\', '/'); GAME = os.path.dirname(os.path.dirname(os.path.dirname(H)))
arm = next(o for o in bpy.data.objects if o.type == 'ARMATURE')
for o in list(bpy.data.objects):
    if o.type == 'MESH' and o.name not in ('Face', 'Hair', 'Neck', 'Body_new', 'Metal_new', 'Skin_new') or o.type in ('CAMERA', 'EMPTY'): bpy.data.objects.remove(o)
for o in [o for o in bpy.data.objects if o.type == 'MESH']:
    o.hide_set(False); o.hide_render = False
    if o.name.endswith('_new'):
        o.name = o.name[:-4]
        for a in ('tint', 'tag', 'edge', 'src'):
            if a in o.data.attributes: o.data.attributes.remove(o.data.attributes[a])
        if 'along' in o.data.uv_layers: o.data.uv_layers.remove(o.data.uv_layers['along'])
        for k in list(o.keys()): del o[k]
        for m in list(o.modifiers): o.modifiers.remove(m)
        o.parent = arm; m = o.modifiers.new('Armature', 'ARMATURE'); m.object = arm
    for m in o.modifiers: m.show_viewport = m.show_render = True
bpy.ops.object.select_all(action='DESELECT'); arm.hide_set(False); arm.select_set(True); [o.select_set(True) for o in arm.children]; bpy.context.view_layer.objects.active = arm
bpy.ops.export_scene.gltf(filepath=GAME + '/characters/' + os.path.basename(H) + '/body.glb', use_selection=True, export_rest_position_armature=False, export_materials='EXPORT', export_animations=False, export_morph_normal=False, export_apply=False, export_image_format='NONE', export_all_influences=False); print('LOOK saved', [(o.name, len(o.data.vertices)) for o in arm.children])
# the things she carries, moved to fit the new clothes (glTF: x her left, y up, z to her front)
MOVE = {'thigh_r__pouch_spanner': (.030, .012, 0), 'thigh_l__rag': (0, .006, -.034), 'thigh_l__charm24': (0, 0, -.004), 'thigh_l__charm25': (0, 0, -.002)}
G = H + '/gear_unfinished.glb'
if not os.path.exists(G): raise SystemExit      # nothing carried
d = open(G, 'rb').read(); n = struct.unpack('<I', d[12:16])[0]; j = json.loads(d[20:20 + n]); rest = d[20 + n:]
for q in j['nodes']:
    if q['name'] in MOVE: was = q.setdefault('extras', {}).setdefault('was', q.get('translation', [0, 0, 0])); q['translation'] = [a + b for a, b in zip(was, MOVE[q['name']])]
t = json.dumps(j).encode(); t += b' ' * (-len(t) % 4); open(G, 'wb').write(d[:8] + struct.pack('<II', 20 + len(t) + len(rest), len(t)) + d[16:20] + t + rest)
