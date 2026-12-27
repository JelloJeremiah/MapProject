import bpy,bmesh,sys,numpy as np
W=sys.argv[-1]
bpy.ops.wm.read_factory_settings(use_empty=True); bpy.ops.import_scene.gltf(filepath='C:/MapProject/art/characters/jericho/jericho_sculpt.glb')
o=[x for x in bpy.context.scene.objects if x.type=='MESH'][0]; bpy.context.view_layer.objects.active=o; o.select_set(True)
bpy.ops.object.parent_clear(type='CLEAR_KEEP_TRANSFORM'); bpy.ops.object.transform_apply(location=True,rotation=True,scale=True)
for x in list(bpy.data.objects):
    if x is not o: bpy.data.objects.remove(x)
o.name='Jericho'; me=o.data
im=[n.image for n in me.materials[0].node_tree.nodes if n.type=='TEX_IMAGE']; print('images',[(i.name,tuple(i.size)) for i in im])
bc=me.materials[0].node_tree.nodes['Principled BSDF'].inputs['Base Color'].links[0].from_node
while bc.type!='TEX_IMAGE': bc=bc.inputs[0].links[0].from_node if bc.inputs[0].links else [l.from_node for i in bc.inputs for l in i.links][0]
img=bc.image; w,h=img.size; px=np.array(img.pixels[:],dtype=np.float32).reshape(h,w,4)
bm=bmesh.new(); bm.from_mesh(me); n0=len(bm.verts); bmesh.ops.remove_doubles(bm,verts=bm.verts,dist=1e-6); print('verts',n0,len(bm.verts),'faces',len(bm.faces),'open edges',sum(e.is_boundary for e in bm.edges))
uv=bm.loops.layers.uv.active
def col(f):
    u=np.mean([l[uv].uv for l in f.loops],0); return px[int(u[1]*h)%h,int(u[0]*w)%w,:3]
top=max(v.co.z for v in bm.verts); bm.faces.ensure_lookup_table()
cand=[f for f in bm.faces if (lambda c:c.z>top-.135 and c.z<top-.07 and c.x<-.005 and c.y<-.05)(f.calc_center_median())]
C=np.array([col(f) for f in cand]); P=np.array([f.calc_center_median() for f in cand])
bl=(C[:,2]>C[:,0]+.03)&(C[:,2]>C[:,1]-.0)
print('cand',len(cand),'blue',bl.sum(),'range',P[bl].min(0),P[bl].max(0)); print('y percentiles',np.percentile(P[bl][:,1],[5,25,50,75,95]))
np.savez(W+'/cand.npz',C=C,P=P)
bm.to_mesh(me); bm.free(); bpy.ops.wm.save_as_mainfile(filepath=W+'/j1.blend')
