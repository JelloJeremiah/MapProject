import sys, os; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from shapes import *; import metal
bpy.ops.wm.read_factory_settings(use_empty=True); metal.build()
for o, _ in PARTS: o.color = (*[c ** 2.2 for c in hexa(o['colour'])], 1)
print('LOOK', len(PARTS), 'pieces', sum(len(o.data.polygons) for o, _ in PARTS), 'faces', sum(sum(len(p.vertices) - 2 for p in o.data.polygons) for o, _ in PARTS), 'tris', [o.name for o, _ in PARTS if len(o.data.polygons) < 5])
for n, a in (('f', 0), ('l', 90), ('b', 180), ('q', 35)): shot(W + f'/me_{n}.png', a, 1.12, (0, 0, .53), (460, 1100))
