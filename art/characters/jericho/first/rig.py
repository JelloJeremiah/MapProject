"""Puts painted Jericho on his own skeleton and saves characters/jericho/body.glb: his face, hair and neck as they were, and everything else from bake.py.
blender -b --factory-startup --python-exit-code 1 work/outfit.blend -P rig.py        Then "make.py face jericho"."""
import bpy, os, json, struct
H = os.path.dirname(os.path.dirname(os.path.abspath(__file__))).replace('\\', '/'); GAME = os.path.dirname(os.path.dirname(os.path.dirname(H)))
arm = next(o for o in bpy.data.objects if o.type == 'ARMATURE')
for o in list(bpy.data.objects):
    if o.type == 'MESH' and o.name not in ('Face', 'Hair', 'Locks', 'Neck', 'Body_new', 'Metal_new', 'Skin_new') or o.type in ('CAMERA', 'EMPTY'): bpy.data.objects.remove(o)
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
    o.data.name = o.name      # finish_head.py knows the hair by this ("hair_from" in planes.json)
    for m in o.modifiers: m.show_viewport = m.show_render = True
bpy.ops.object.select_all(action='DESELECT'); arm.hide_set(False); arm.select_set(True); [o.select_set(True) for o in arm.children]; bpy.context.view_layer.objects.active = arm
bpy.ops.export_scene.gltf(filepath=GAME + '/characters/' + os.path.basename(H) + '/body.glb', use_selection=True, export_rest_position_armature=False, export_materials='EXPORT', export_animations=False, export_morph_normal=False, export_apply=False, export_image_format='NONE', export_all_influences=False); print('LOOK saved', [(o.name, len(o.data.vertices)) for o in arm.children])
