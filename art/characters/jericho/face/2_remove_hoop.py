import bpy,bmesh,sys,math,numpy as np
from mathutils import Vector
from mathutils.bvhtree import BVHTree
W=sys.argv[-1]; bpy.ops.wm.open_mainfile(filepath=W+'/j1.blend'); o=bpy.data.objects['Jericho']; me=o.data
nt=me.materials[0].node_tree; bc=nt.nodes['Principled BSDF'].inputs['Base Color'].links[0].from_node
while bc.type!='TEX_IMAGE': bc=[l.from_node for i in bc.inputs for l in i.links][0]
img=bc.image; w,h=img.size; px=np.array(img.pixels[:],dtype=np.float32).reshape(h,w,4)
bm=bmesh.new(); bm.from_mesh(me); uv=bm.loops.layers.uv.active; bm.faces.ensure_lookup_table()
def col(f):
    u=np.mean([l[uv].uv for l in f.loops],0); return px[int(u[1]*h)%h,int(u[0]*w)%w,:3]
def box(c): return -.050<c.x<-.0125 and .381<c.z<.4085 and c.y<-.0905
seed=[f for f in bm.faces if box(f.calc_center_median()) and (lambda c:c[2]>c[0]+.03)(col(f))]
S=set(seed); st=list(seed)
while st:
    f=st.pop()
    for e in f.edges:
        for g in e.link_faces:
            if g not in S and box(g.calc_center_median()): S.add(g); st.append(g)
c=np.array([f.calc_center_median() for f in S]); print('hoop faces',len(S),c.min(0),c.max(0))
bmesh.ops.delete(bm,geom=list(S),context='FACES')
bmesh.ops.delete(bm,geom=[v for v in bm.verts if not v.link_faces],context='VERTS')
be=[e for e in bm.edges if e.is_boundary]; print('open edges',len(be))
r=bmesh.ops.holes_fill(bm,edges=be,sides=0); nf=r['faces']
for f in nf:
    for l in f.loops:
        q=[k for k in l.vert.link_loops if k.face not in nf]; l[uv].uv=q[0][uv].uv if q else (0,0)
    f.smooth=True
bmesh.ops.triangulate(bm,faces=nf); print('filled',len(nf),'still open',sum(e.is_boundary for e in bm.edges))
# loose islands left behind
seen=set(); isl=[]
for v in bm.verts:
    if v in seen: continue
    q=[v]; seen.add(v); k=[v]
    while q:
        a=q.pop()
        for e in a.link_edges:
            b=e.other_vert(a)
            if b not in seen: seen.add(b); q.append(b); k.append(b)
    isl.append(k)
isl.sort(key=len); print('islands',[len(k) for k in isl][-12:],len(isl))
# flatten the eyelid lumps on both sides
for sx in(1,-1):
    vs=[v for v in bm.verts if ((v.co.x-sx*.0215)/.0165)**2+((v.co.z-.3925)/.0095)**2<1 and v.normal.y<-.2 and -.100<v.co.y<-.04]
    for _ in range(60): bmesh.ops.smooth_vert(bm,verts=vs,factor=.5,use_axis_x=False,use_axis_y=True,use_axis_z=False)
    print('smoothed',len(vs))
bm.normal_update(); bm.to_mesh(me); bm.free(); bpy.ops.wm.save_as_mainfile(filepath=W+'/j2.blend')
# flat pictures: colour, normal-free, straight from the front
s=bpy.context.scene; s.render.engine='BLENDER_EEVEE'; s.eevee.taa_render_samples=8; s.view_settings.view_transform='Standard'
em=nt.nodes.new('ShaderNodeEmission'); nt.links.new(bc.outputs[0],em.inputs[0]); nt.links.new(em.outputs[0],[n for n in nt.nodes if n.type=='OUTPUT_MATERIAL'][0].inputs[0])
cam=bpy.data.objects.new('c',bpy.data.cameras.new('c')); s.collection.objects.link(cam); s.camera=cam; cam.data.type='ORTHO'; cam.data.ortho_scale=.11
cam.location=(0,-4,.3675); cam.rotation_euler=(math.pi/2,0,0); s.render.resolution_x=2200; s.render.resolution_y=1700; s.render.film_transparent=True; s.render.filepath=W+'/flat.png'; bpy.ops.render.render(write_still=True)
bv=BVHTree.FromObject(o,bpy.context.evaluated_depsgraph_get()); D=np.full((170,220),np.nan)
for j in range(170):
    for i in range(220):
        hit=bv.ray_cast(Vector((-.055+(i+.5)*.0005,-1,.41-(j+.5)*.0005)),Vector((0,1,0)))
        if hit[0]: D[j,i]=hit[0].y
np.save(W+'/depth.npy',D)
