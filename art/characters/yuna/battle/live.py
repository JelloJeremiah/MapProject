"""Builds the battle form in the open Blender, into the collection YunaBattle. Through MCP: exec(open(<this file>).read()). Never saves over the open file."""
import bpy, sys, os, json
D = 'C:/MapProject/art/characters/yuna/battle'
for n in ('shapes', 'metal', 'katana', 'form', 'hard', 'armor', 'knight', 'head', 'chest', 'refine', 'dress'): sys.modules.pop(n, None)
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
if not hasattr(shapes, 'plain_loft'):      # soft parts remember how far round and along each place lies, in threads, for the woven fibres game.py paints
    shapes.plain_loft = shapes.loft
    def loft(rings, name='loft', caps=True, thread=.0021):
        o = shapes.plain_loft(rings, name, caps); np = shapes.np; R = np.array([[tuple(p) for p in r] for r in rings], float); n = R.shape[1]; mid = R.mean(1); far = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(mid, axis=0), axis=1))]) / thread
        turns = max(4, round(float(np.median(np.linalg.norm(R - np.roll(R, 1, 1), axis=2).sum(1))) / thread)); uv = o.data.uv_layers.new(name='along')
        for f in o.data.polygons:
            k = [v % n for v in f.vertices]; wrap = max(k) - min(k) > n / 2
            for l, v, a in zip(f.loop_indices, f.vertices, k): uv.data[l].uv = ((a + n if wrap and a < n / 2 else a) / n * turns, far[v // n])
        return o
    shapes.loft = loft
import form, knight, refine
with bpy.context.temp_override(window=bpy.context.window_manager.windows[0], scene=s):
    knight.build(); refine.refine()
DROP = ()
for o, w in list(form.PARTS):
    if o['of'] in DROP: form.PARTS.remove((o, w)); bpy.data.meshes.remove(o.data); continue
    [k.objects.unlink(o) for k in list(o.users_collection)]; c.objects.link(o); o.color = (*[x ** 1.0 for x in form.hexa(o['colour'])], 1)
bpy.data.collections['YunaBase'].hide_viewport = True
form.count = len(form.PARTS)
