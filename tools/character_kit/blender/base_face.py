# Once per plain face: keeps the face and neck of a VRoid Studio model and brings them to the kit's own size.
import sys, os; sys.path.append(os.path.dirname(os.path.abspath(__file__))); from common import *
import bmesh
src, out = ARGS[1:3]
bpy.ops.wm.read_factory_settings(use_empty=True); bpy.ops.import_scene.gltf(filepath=src)
arm = next(o for o in bpy.data.objects if o.type == 'ARMATURE'); joint = lambda n: arm.matrix_world @ arm.data.bones[n].head_local; eye, neck = joint('J_Adj_L_FaceEye'), joint('J_Bip_C_Neck')
f = next(o for o in bpy.data.objects if o.type == 'MESH' and o.data.shape_keys); b = next(o for o in bpy.data.objects if o.type == 'MESH' and o is not f and any('Body' in m.name for m in o.data.materials))
for o in (f, b):
    m = o.matrix_world.copy(); o.parent = None; o.matrix_world = m
    for q in list(o.modifiers): o.modifiers.remove(q)
for o in list(bpy.data.objects):
    if o not in (f, b): bpy.data.objects.remove(o)
sk = next(i for i, m in enumerate(f.data.materials) if '_Face_00' in m.name); body = next(i for i, m in enumerate(b.data.materials) if 'Body' in m.name); mw = f.matrix_world
P = np.array([mw @ f.data.vertices[v].co for q in f.data.polygons if q.material_index == sk for v in q.vertices]); chin = P[np.abs(P[:, 0]) < .01][:, 2].min(); near = P[np.abs(P[:, 2] - eye.z) < .006]; wide = np.percentile(np.abs(near[:, 0]), 90); front = near[np.abs(near[:, 0]) < .006][:, 1].min()
print('BASE', dict(eye=round(eye.z, 4), chin=round(float(chin), 4), wide=round(float(wide), 4), front=round(float(front), 4), neck=round(neck.z, 4)))
# every plain face is brought to these sizes, so the later steps fit any of them
kz = (1.6351 - 1.5305) / (eye.z - chin); kx = .1008 / wide; fit = lambda p: Vector((p.x * kx, -.069 + (p.y - front) * kz, 1.6351 + (p.z - eye.z) * kz))
bm = bmesh.new(); bm.from_mesh(b.data); mb = b.matrix_world
bmesh.ops.delete(bm, geom=[q for q in bm.faces if q.material_index != body or (mb @ q.calc_center_median()).z < neck.z - .06], context='FACES'); bmesh.ops.delete(bm, geom=[v for v in bm.verts if not v.link_faces], context='VERTS'); bm.to_mesh(b.data); bm.free()
for o in (f, b):
    m = o.matrix_world.copy(); o.matrix_world = Matrix()
    for v in o.data.vertices: v.co = fit(m @ v.co)
    for k in (o.data.shape_keys.key_blocks if o.data.shape_keys else []):
        for d in k.data: d.co = fit(m @ d.co)
f.name = 'Face'; b.name = 'Body'
for m in f.data.materials:
    im = [n.image for n in m.node_tree.nodes if n.type == 'TEX_IMAGE' and n.image]; k = next((v for q, v in dict(EyeIris='iris', Eyeline='line', Eyelash='line', FaceBrow='brow', Face_00='skin', EyeWhite='white', Highlight='high', FaceMouth='mouth').items() if q in m.name), None); print('PART', m.name, k)
    if k and im: im[0].filepath_raw = f'{out}/src_{k}.png'; im[0].file_format = 'PNG'; im[0].save()
bpy.ops.wm.save_as_mainfile(filepath=out + '/face.blend')
