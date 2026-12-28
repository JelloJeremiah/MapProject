# pictures of the painted model, for checking: blender -b --factory-startup -P look.py -- <pictures folder>
import sys, os; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from shapes import *
T = sys.argv[sys.argv.index('--') + 1]; bpy.ops.wm.open_mainfile(filepath=W + '/model.blend'); s = bpy.context.scene
with bpy.data.libraries.load(W + '/head.blend') as (a, b): b.objects = ['Face']
s.collection.objects.link(b.objects[0])
for n in ('Body', 'Metal', 'Hair'):
    m = bpy.data.objects[n].data.materials[0]; m.use_nodes = True; t = m.node_tree.nodes.new('ShaderNodeTexImage'); t.image = bpy.data.images.load(f'{T}/{dict(Body="paint", Metal="metal", Hair="hair")[n]}.png'); t.image.alpha_mode = 'CHANNEL_PACKED'; m.node_tree.nodes.active = t; o = bpy.data.objects[n]; o.data.uv_layers.active = o.data.uv_layers['UVMap']; o.data.uv_layers['UVMap'].active_render = True
s.render.engine = 'BLENDER_WORKBENCH'
for n, a, z, at, r in (('head', 8, .40, (0, 0, 1.5), (760, 760)), ('f', 0, 1.75, (0, 0, .84), (640, 1000)), ('q', 50, 1.75, (0, .1, .84), (640, 1000)), ('b', 180, 1.75, (0, 0, .84), (640, 1000)), ('l', 90, 1.75, (0, .15, .84), (640, 1000)), ('chest', 20, .62, (0, 0, 1.25), (760, 760)), ('sword', 95, 1.15, (0, .2, .85), (760, 640))):
    shot(W + f'/lk_{n}.png', a, z, at, r, flat=True) if 0 else None
    s.display.shading.light = 'STUDIO'; shot(W + f'/lk_{n}.png', a, z, at, r, flat=True)
