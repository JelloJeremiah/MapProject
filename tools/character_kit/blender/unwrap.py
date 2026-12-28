# Lays a surface out flat, so that it can be painted finely. Set IN and OUT (.npz) first, or give them after "--". Works in the open Blender or without a window.
import bpy, sys, numpy as np, math
if 'IN' not in globals(): IN, OUT = sys.argv[sys.argv.index('--') + 1:][:2]
_d = np.load(IN); _m = bpy.data.meshes.new('Unwrap'); _m.from_pydata(_d['X'].tolist(), [], _d['t'].tolist()); _o = bpy.data.objects.new('Unwrap', _m); bpy.context.collection.objects.link(_o)
for o in bpy.context.selected_objects: o.select_set(False)
_o.select_set(True); bpy.context.view_layer.objects.active = _o; _m.uv_layers.new(name='UV'); bpy.ops.object.mode_set(mode='EDIT'); bpy.ops.mesh.select_all(action='SELECT')
bpy.ops.uv.smart_project(angle_limit=math.radians(72), island_margin=.004, area_weight=.3); bpy.ops.object.mode_set(mode='OBJECT')
_uv = np.empty(len(_m.loops) * 2); _m.uv_layers['UV'].data.foreach_get('uv', _uv); _v = np.empty(len(_m.loops), int); _m.loops.foreach_get('vertex_index', _v); np.savez(OUT, uv=_uv.reshape(-1, 3, 2), v=_v.reshape(-1, 3)); bpy.data.objects.remove(_o)
