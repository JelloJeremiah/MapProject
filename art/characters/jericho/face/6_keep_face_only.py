# keep the face (and neck/head skin of the body), normalised to the sculpt's space
import bpy,bmesh,sys,numpy as np
from mathutils import Matrix,Vector
W=sys.argv[-1]; bpy.ops.wm.open_mainfile(filepath=W+'/base.blend')
f=bpy.data.objects['Face']; b=bpy.data.objects['Body']
for o in(f,b):
    m=o.matrix_world.copy(); o.parent=None; o.matrix_world=m
    for q in list(o.modifiers): o.modifiers.remove(q)
for o in list(bpy.data.objects):
    if o not in(f,b): bpy.data.objects.remove(o)
bm=bmesh.new(); bm.from_mesh(b.data); mw=b.matrix_world
bmesh.ops.delete(bm,geom=[q for q in bm.faces if q.material_index!=0 or (mw@q.calc_center_median()).z<1.40],context='FACES')
bm.to_mesh(b.data); bm.free(); P=[mw@v.co for v in b.data.vertices if v.select or True]
print('body skin left',len(b.data.polygons),[round(min(p[i] for p in P),3) for i in range(3)],[round(max(p[i] for p in P),3) for i in range(3)])
me=f.data; mw=f.matrix_world; names=[m.name.split('_00_')[1] for m in me.materials]
for i,n in enumerate(names):
    vs={v for q in me.polygons if q.material_index==i for v in q.vertices}; P=np.array([mw@me.vertices[v].co for v in vs]); print(n,len(vs),P.min(0).round(4),P.max(0).round(4))
P=np.array([mw@v.co for v in me.vertices]); c=P[(abs(P[:,0])<.004)&(P[:,1]<.0)]; c=c[np.argsort(c[:,2])]; print('profile z,y'); 
for z in np.arange(1.53,1.765,.01):
    q=c[(abs(c[:,2]-z)<.005)]; print(round(z,3),q[:,1].min().round(4) if len(q) else None)
bpy.ops.wm.save_as_mainfile(filepath=W+'/v1.blend')
