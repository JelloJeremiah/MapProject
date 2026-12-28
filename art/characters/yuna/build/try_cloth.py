import sys, os; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from shapes import *; import metal, cloth
bpy.ops.wm.read_factory_settings(use_empty=True); metal.hips(); metal.waist(); metal.neck(); metal.cuffs(); cloth.build()
if os.path.exists(W + '/head.blend'):
    with bpy.data.libraries.load(W + '/head.blend') as (a, b): b.objects = ['Face']
    f = b.objects[0]; bpy.context.scene.collection.objects.link(f); f.color = (.9, .72, .62, 1)
if '--hair' in sys.argv: import hair; hair.build()
for o, _ in PARTS: o.color = (*[c ** 2.2 for c in hexa(o['colour'])], 1)
print('LOOK', len(PARTS), 'pieces', sum(sum(len(p.vertices) - 2 for p in o.data.polygons) for o, _ in PARTS), 'tris')
for n, a in (('h', 12), ('f', 0), ('q', 35), ('l', 90), ('b', 180)): shot(W + f'/cl_{n}.png', a, .92 if n != 'h' else .42, (0, 0, 1.26 if n != 'h' else 1.5), (900, 720) if n in 'fb' else (560, 720))
