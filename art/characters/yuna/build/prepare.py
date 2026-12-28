"""Once: sets the sculpt to metres and saves it as work/sculpt.blend, for the garments to be measured from. Then "make.py head yuna" fits the face."""
import sys, os; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from shapes import *
import bpy
bpy.ops.wm.read_factory_settings(use_empty=True); bpy.ops.import_scene.gltf(filepath=HERE + '/sculpt.glb')
o = max((x for x in bpy.data.objects if x.type == 'MESH'), key=lambda x: len(x.data.polygons)); bpy.context.view_layer.objects.active = o; o.select_set(True)
bpy.ops.object.parent_clear(type='CLEAR_KEEP_TRANSFORM'); bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
for x in list(bpy.data.objects):
    if x is not o: bpy.data.objects.remove(x)
P = points(o); k = 1.68 / np.ptp(P[:, 2]); P = (P - ((P[:, 0].min() + P[:, 0].max()) / 2, 0, P[:, 2].min())) * k; near = (np.abs(P[:, 0]) < .16) & (P[:, 2] > .5) & (P[:, 2] < .53); P[:, 1] -= (P[near, 1].min() + P[near, 1].max()) / 2 + .003
o.data.vertices.foreach_set('co', P.ravel()); o.data.update(); b = bmesh.new(); b.from_mesh(o.data); bmesh.ops.delete(b, geom=[v for v in b.verts if abs(v.co.y) > .24 or v.co.z < .01], context='VERTS'); b.to_mesh(o.data); b.free()      # the floor it added
o.name = 'Sculpt'; [i.pack() for i in bpy.data.images if i.size[0]]; bpy.ops.wm.save_as_mainfile(filepath=W + '/sculpt.blend'); print('LOOK sculpt', len(o.data.vertices))
