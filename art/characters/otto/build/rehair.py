"""Only Otto's hair again, after a change in hair.py, without building his clothes (1 minute with the second line):
blender -b --factory-startup --python-exit-code 1 work/outfit.blend -P rehair.py
then "make.py face otto"."""
import bpy, os
W_ = os.path.dirname(bpy.data.filepath).replace('\\', '/'); B_ = os.path.dirname(os.path.abspath(__file__)).replace('\\', '/'); GAME = os.path.abspath(B_ + '/../../../..').replace('\\', '/')
arm = next(o for o in bpy.data.objects if o.type == 'ARMATURE')
for o in [o for o in bpy.data.objects if o.type == 'MESH' and o.name == 'Hair']: bpy.data.objects.remove(o)
for m in [m for m in bpy.data.materials if m.name.startswith('Hair')]: bpy.data.materials.remove(m)      # the game knows the hair by this name
for o in bpy.data.objects: o.select_set(False)
bpy.context.view_layer.objects.active = arm; arm.hide_set(False); bpy.ops.object.mode_set(mode='EDIT'); [arm.data.edit_bones.remove(b) for b in list(arm.data.edit_bones) if b.name.startswith('hair_lock')]; bpy.ops.object.mode_set(mode='OBJECT')
e = {'GAME': GAME, 'W_': W_, '__file__': B_ + '/hair.py'}; exec(compile(open(B_ + '/hair.py', encoding='utf-8').read(), 'hair.py', 'exec'), e); e['into_blender'](arm)
bpy.ops.wm.save_mainfile(); exec(compile(open(B_ + '/rig.py', encoding='utf-8').read(), 'rig.py', 'exec'), {'__file__': B_ + '/rig.py'})
