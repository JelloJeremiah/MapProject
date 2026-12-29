"""Builds the battle form in the open Blender, into the collection YunaBattle. Through MCP: exec(open(<this file>).read()). Never saves over the open file."""
import bpy, sys, os, json
D = 'C:/MapProject/art/characters/yuna/battle'
for n in ('shapes', 'metal', 'katana', 'form', 'hard', 'armor', 'knight', 'head', 'chest', 'dress'): sys.modules.pop(n, None)
[sys.path.remove(p) for p in list(sys.path) if p == D]; sys.path.insert(0, D)
s = bpy.data.scenes['YunaBattle']; bpy.context.window_manager.windows[0].scene = s
rig = bpy.data.objects['YunaRig']; json.dump({b.name[:-2]: list(b.head_local) for b in rig.data.bones if b.name.endswith('_l')}, open(D + '/fingers.json', 'w'))
c = bpy.data.collections.get('YunaBattle') or bpy.data.collections.new('YunaBattle')
if c.name not in s.collection.children: s.collection.children.link(c)
for o in list(c.objects) + list(s.collection.objects):
    if o.type == 'MESH': bpy.data.meshes.remove(o.data)
import shapes
if not hasattr(shapes, 'slow'):      # finished pieces leave the scene at once, or every new one takes longer than the last
    shapes.slow = shapes.done
    def done(*a, **k):
        n = len(shapes.PARTS); o = shapes.slow(*a, **k)
        for q, _ in shapes.PARTS[n:]: [g.objects.unlink(q) for g in list(q.users_collection)]
        return o
    shapes.done = done
import form, knight
with bpy.context.temp_override(window=bpy.context.window_manager.windows[0], scene=s):
    knight.build()
DROP = ()
for o, w in list(form.PARTS):
    if o['of'] in DROP: form.PARTS.remove((o, w)); bpy.data.meshes.remove(o.data); continue
    [k.objects.unlink(o) for k in list(o.users_collection)]; c.objects.link(o); o.color = (*[x ** 1.0 for x in form.hexa(o['colour'])], 1)
bpy.data.collections['YunaBase'].hide_viewport = True
form.count = len(form.PARTS)
