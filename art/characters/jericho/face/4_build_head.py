import bpy,bmesh,sys,math,numpy as np
from mathutils import Vector
from mathutils.bvhtree import BVHTree
W=sys.argv[-1]; bpy.ops.wm.open_mainfile(filepath=W+'/j2.blend'); o=bpy.data.objects['Jericho']; me=o.data; s=bpy.context.scene
nt=me.materials[0].node_tree; bs=nt.nodes['Principled BSDF']; bc=bs.inputs['Base Color'].links[0].from_node
while bc.type!='TEX_IMAGE': bc=[l.from_node for i in bc.inputs for l in i.links][0]
img=bc.image; w,h=img.size; px=np.array(img.pixels[:],dtype=np.float32).reshape(h,w,4)
def mat(name,image=None,color=None,alpha=False):
    m=bpy.data.materials.new(name); m.use_nodes=True; b=m.node_tree.nodes['Principled BSDF']; b.inputs['Roughness'].default_value=.9
    if image:
        n=m.node_tree.nodes.new('ShaderNodeTexImage'); n.image=bpy.data.images.load(image); n.image.pack(); n.extension='EXTEND'; m.node_tree.links.new(n.outputs[0],b.inputs['Base Color'])
        if alpha: m.node_tree.links.new(n.outputs[1],b.inputs['Alpha']); m.surface_render_method='BLENDED'
    else: b.inputs['Base Color'].default_value=(*[((c/255+.055)/1.055)**2.4 for c in color],1)
    return m
bm=bmesh.new(); bm.from_mesh(me); uv=bm.loops.layers.uv.active; bm.faces.ensure_lookup_table()
def col(f):
    u=np.mean([l[uv].uv for l in f.loops],0); return px[int(u[1]*h)%h,int(u[0]*w)%w,:3]
# pointed hair tips where the hoop was cut away
caps=[f for f in bm.faces if .4055<f.calc_center_median().z<.4105 and -.050<f.calc_center_median().x<-.0125 and f.calc_center_median().y<-.0905 and f.normal.z<-.3]
print('caps',len(caps))
grp=[]; left=set(caps)
while left:
    q=[left.pop()]; g=list(q)
    while q:
        for e in q.pop().edges:
            for k in e.link_faces:
                if k in left: left.remove(k); q.append(k); g.append(k)
    grp.append(g)
for g in grp:
    c=sum((f.calc_center_median() for f in g),Vector())/len(g); vs={v for f in g for v in f.verts}; rad=max((v.co-c).length for v in vs)
    if len(g)<6 : continue
    print('hole',len(g),tuple(round(x,4) for x in c),round(rad,4)); ed=[e for f in g for e in f.edges if sum(k in g for k in e.link_faces)==1]; ring=[(e.verts[0],e.verts[1]) for e in set(ed)]
    src=[l for e in ed for l in e.link_loops if l.face not in g]; cs=[(col(l.face),l[uv].uv.copy()) for l in src]; cs.sort(key=lambda a:abs(a[0][0]-.62)+abs(a[0][1]-.28)); good=cs[0][1]
    bmesh.ops.delete(bm,geom=g,context='FACES_ONLY'); tip=bm.verts.new(c+Vector((0,0,-.0015)))
    for a,b in ring:
        if not(a.is_valid and b.is_valid): continue
        f=bm.faces.new((a,b,tip)); f.smooth=True
        for l in f.loops: l[uv].uv=good
for f in bm.faces:
    c=f.calc_center_median()
    if .400<c.z<.4125 and -.050<c.x<-.0125 and c.y<-.0895:
        k=col(f); us=np.array([l[uv].uv for l in f.loops])
        if np.ptp(us,0).max()*w>40 or not((k[0]-k[1])/(k[0]+.004)>.36):
            for l in f.loops: l[uv].uv=good
vs=[v for v in bm.verts if .402<v.co.z<.4125 and -.050<v.co.x<-.0125 and v.co.y<-.0895]
core=[v for v in vs if any((v.co-Vector(q)).length<.0085 for q in((-.0399,-.094,.4084),(-.017,-.1052,.4091)))]
for _ in range(25): bmesh.ops.smooth_vert(bm,verts=core,factor=.5,use_axis_x=True,use_axis_y=True,use_axis_z=True)
for hc in((-.0399,-.094,.4084),(-.017,-.1052,.4091)):
    hc=Vector(hc); st=[v for v in core if (v.co-hc).length<.0085]; low=min(st,key=lambda v:v.co.z); z0=low.co.z; seen={low}; q=[low]
    while q:
        for e in q.pop().link_edges:
            b_=e.other_vert(low) if low in e.verts else None
            for b_ in e.verts:
                if b_ not in seen and b_.co.z<z0+.013 and (b_.co.xy-hc.xy).length<.0095: seen.add(b_); q.append(b_)
    cx=sum((v.co for v in seen),Vector())/len(seen); print('tip',len(seen),round(z0,4))
    for v in seen:
        k_=min(max((v.co.z-z0)/.013,0),1); g_=k_**.55; v.co.x=cx.x+(v.co.x-cx.x)*g_; v.co.y=cx.y+(v.co.y-cx.y)*g_; v.co.z-=.0055*(1-k_)
for _ in range(2): bmesh.ops.smooth_vert(bm,verts=vs,factor=.5,use_axis_x=True,use_axis_y=True,use_axis_z=True)
bmesh.ops.delete(bm,geom=[v for v in bm.verts if not v.link_faces],context='VERTS'); bmesh.ops.recalc_face_normals(bm,faces=bm.faces)
# --- eyepatch shape: a smooth fit of the cheek and brow beneath it
D=np.load(W+'/depth.npy'); X=-.055+(np.arange(220)+.5)*.0005; Z=.41-(np.arange(170)+.5)*.0005; XX,ZZ=np.meshgrid(X,Z)
reg=(XX>-.040)&(XX<-.006)&(ZZ>.371)&(ZZ<.404)&~np.isnan(D); x,z,y=XX[reg],ZZ[reg],D[reg]
F=lambda x,z:np.stack([np.ones_like(x),x,z-.388,x*x,x*(z-.388),(z-.388)**2],-1); keep=y>np.median(y)-.02
for _ in range(12): k=np.linalg.lstsq(F(x[keep],z[keep]),y[keep],rcond=None)[0]; r=y-F(x,z)@k; keep=(r>-.0009)&(r<.0015)
print('fit used',keep.mean().round(2),'rms',np.sqrt((r[keep]**2).mean()).round(5)); KF=k.copy(); fit=lambda x,z:float((F(np.array(float(x)),np.array(float(z)))@KF))
c0=np.array((-.0222,.3892)); out=np.array([(-62,34),(-30,58),(8,64),(44,60),(66,30),(64,-2),(48,-36),(8,-61),(-36,-46),(-64,-6)],float)*.000232
n=len(out); ol=[]
for i in range(n):
    a,b,c,d=(out[(i+j)%n] for j in(-1,0,1,2))
    for t in np.linspace(0,1,7,endpoint=False): ol.append(.5*(2*b+(c-a)*t+(2*a-5*b+4*c-d)*t*t+(3*b-a-3*c+d)*t**3))
ol=np.array(ol); N=len(ol); dome=lambda q:.0017+.0022*(1-q*q)
# the fringe and skin sit behind the patch
rad=lambda dx,dz:(lambda a:np.linalg.norm(ol[np.argmin(np.abs((np.arctan2(ol[:,1],ol[:,0])-a+np.pi)%(2*np.pi)-np.pi))]))(math.atan2(dz,dx))
moved=0
for v in bm.verts:
    dx,dz=v.co.x-c0[0],v.co.z-c0[1]
    if abs(dx)<.02 and abs(dz)<.02 and -.104<v.co.y<-.05:
        q=math.hypot(dx,dz)/rad(dx,dz)
        if q<1.3:
            lim=fit(v.co.x,v.co.z)-dome(min(q,1))+.0009
            if q>1.02: lim=fit(v.co.x,v.co.z)-.0006-.0075*(q-1.02)
            if v.co.y<lim: v.co.y=lim; moved+=1
print('tucked under patch',moved); bm.normal_update()
# --- project the painted face onto everything seen straight from the front
bv=BVHTree.FromBMesh(bm); cnt=0; me.materials.append(mat('Face',W+'/face.png'))
for f in bm.faces:
    c=f.calc_center_median()
    if not(-.0405<c.x<.0415 and .3345<c.z<.4075 and f.normal.y<-.12 and c.y<-.02) or (c.z<.354 and math.hypot(c.x,c.y+.035)<.0305): continue
    if any((lambda hh:hh[0] is None or hh[0].y<p.y-.0006)(bv.ray_cast(Vector((p.x,-1,p.z)),Vector((0,1,0)))) for p in [v.co.lerp(c,.15) for v in f.verts]): continue
    f.material_index=1; cnt+=1
    for l in f.loops: l[uv].uv=((l.vert.co.x+.055)/.11,(l.vert.co.z-.325)/.085)
print('face faces',cnt)
# --- even skin for the ears and neck
fs=[f for f in bm.faces if f.material_index==0 and .316<f.calc_center_median().z<.4 and abs(f.calc_center_median().x)<.056 and f.calc_center_median().y<.03]
sc={}
for f in fs:
    k=col(f); rr=(k[0]-k[1])/(k[0]+.004); c=f.calc_center_median()
    skin=rr<.355 and k[0]-k[2]>.075 and k[2]<k[1]+.004 and k[0]>.36
    neck=c.z<.352 and math.hypot(c.x,c.y+.035)<.0285 and c.y<-.022 and k[0]-k[2]>.05 and k[2]<k[1]+.02
    sc[f]=1. if skin or neck else 0.
for f in bm.faces:
    if f.material_index==1: sc[f]=.6
init=dict(sc)
def zone(c):
    q=math.hypot(c.x,c.y+.035)
    if c.z<.352: return q<.030 and c.y<.0
    if abs(c.x)>.034 and c.z<.3685: return False
    if c.z<.366: return c.y<-.004
    return c.y<-.0125 and (c.y<-.032 or c.z<.3935)
for _ in range(9):
    ns={}
    for f in fs:
        n=[sc.get(g,0.) for e in f.edges for g in e.link_faces if g is not f]; ns[f]=.4*sc[f]+.6*sum(n)/max(len(n),1)
    sc.update({f:(v if zone(f.calc_center_median()) else 0.) for f,v in ns.items()})
cand={f for f in fs if sc[f]>.5 or (f.calc_center_median().z<.352 and zone(f.calc_center_median()))}; keepf=set()
while cand:
    q=[cand.pop()]; g=list(q)
    while q:
        for e in q.pop().edges:
            for m_ in e.link_faces:
                if m_ in cand: cand.remove(m_); q.append(m_); g.append(m_)
    if len(g)>60: keepf|=set(g)
print('plain skin faces',len(keepf))
for f in fs:
    c=f.calc_center_median()
    if f not in keepf and c.z>.352 and c.y>-.058 and (init[f]>.5 or (abs(c.x)>.033 and c.z<.3685)) and not(c.z>.385 and c.y>-.0125):
        for l in f.loops: l[uv].uv=good
me.materials.append(mat('Skin',W+'/ramp.png')); bm.normal_update(); bm.verts.index_update()
for f in bm.faces:
    if f.material_index==1: sc[f]=1.
sv={}
for f in keepf: sc[f]=max(sc[f],.75)
reg={v for f in fs for v in f.verts}
for v in reg: sv[v]=sum(sc.get(f,0.) for f in v.link_faces)/len(v.link_faces)
for _ in range(4): sv={v:.5*q+.5*np.mean([sv.get(e.other_vert(v),q) for e in v.link_edges]) for v,q in sv.items()}
def shade(v):
    c=v.co; q=math.hypot(c.x,c.y+.035); s_=.5+(-v.normal.z-.66)*1.6 if c.z<.362 else 0.
    if q<.0305: s_=max(s_,.5+(.3585-c.z)*45)
    if abs(c.x)>.035 and -.036<c.y<-.0125 and c.z>.3685: s_=max(s_,.5+(.38-abs(v.normal.x))*1.2)
    return s_
sh={v:shade(v) for v in reg}
for _ in range(3): sh={v:.5*q+.5*np.mean([sh.get(e.other_vert(v),q) for e in v.link_edges]) for v,q in sh.items()}
cnt=0
for f in bm.faces:
    c=f.calc_center_median(); neck=c.z<.352 and zone(c)
    if f.material_index==1 and not(f.normal.z<-.6 and c.z<.362 and all(v in sh for v in f.verts)): continue
    kc=col(f) if f.material_index==0 and c.z<.3665 and c.y<-.02 and math.hypot(c.x,c.y+.035)<.062 and abs(c.x)<.0335 and (c.z>.3455 or abs(c.x)<.020) else None
    if kc is not None and kc[0]-kc[2]>.05 and kc[2]<kc[1]+.012 and all(v in sv for v in f.verts): neck=True
    if f.material_index==0 and not(f in keepf or neck or (c.z>.352 and zone(c) and (c.y>-.036 or c.z<.364) and any(sv.get(v,0)>.5 for v in f.verts))): continue
    if not all(v in sv for v in f.verts): continue
    one=neck or f.material_index==1; f.material_index=2; cnt+=1
    for l in f.loops: l[uv].uv=(.95 if one else min(max(sv[l.vert],.02),.98),min(max(sh[l.vert],.02),.98))
print('ramp faces',cnt)
bv=BVHTree.FromBMesh(bm); bm.to_mesh(me); bm.free()
def add(name,V,Fc,m,uvs=None):
    q=bpy.data.meshes.new(name); q.from_pydata([tuple(v) for v in V],[],Fc); ob=bpy.data.objects.new(name,q); s.collection.objects.link(ob); q.materials.append(m)
    if uvs is not None:
        l=q.uv_layers.new(name='UVMap')
        for i,lp in enumerate(q.loops): l.data[i].uv=uvs[lp.vertex_index]
    for g in q.polygons: g.use_smooth=True
    return ob
# --- eye laid over the face, 640x440 picture around (.0207,.3915)
V=[];U=[];nx,nz=48,33
for j in range(nz+1):
    for i in range(nx+1):
        a,b=i/nx,j/nz; X=.0207+(a*640-315)*5e-5; Zz=.3915-(b*440-235)*5e-5; hh=bv.ray_cast(Vector((X,-1,Zz)),Vector((0,1,0))); V.append((X,hh[0].y if hh[0] else np.nan,Zz)); U.append((a/2,1-b/2))
Y=np.array([v[1] for v in V]).reshape(nz+1,nx+1)
for _ in range(2): p2=np.pad(Y,1,mode='edge'); Y=np.minimum(Y,(p2[:-2,1:-1]+p2[2:,1:-1]+p2[1:-1,:-2]+p2[1:-1,2:])/4)
V=[(v[0],Y.ravel()[i]-.00045,v[2]) for i,v in enumerate(V)]
Fc=[(j*(nx+1)+i,(j+1)*(nx+1)+i,(j+1)*(nx+1)+i+1,j*(nx+1)+i+1) for j in range(nz) for i in range(nx)]
add('Eye',V,Fc,mat('Eye',W+'/eye.png',alpha=True),U)
# --- patch: domed leather with a raised rim
R=[0,.25,.5,.7,.82,.88,.93,1.0,1.03,1.0]; H=[dome(0),dome(.25),dome(.5),dome(.7),dome(.82),dome(.86)+.0001,dome(.88)+.0008,dome(.95)+.0007,.0006,-.0012]; V=[];Fc=[]
for q,hh in zip(R,H):
    for p_ in ol: X,Zz=c0+p_*max(q,.001); V.append((X,fit(X,Zz)-hh,Zz))
for i in range(len(R)-1):
    for j in range(N): Fc.append((i*N+j,i*N+(j+1)%N,(i+1)*N+(j+1)%N,(i+1)*N+j))
P=add('Eyepatch',V,Fc,mat('Patch',color=(44,40,50))); P.data.materials.append(mat('PatchRim',color=(74,62,66)))
for i,g in enumerate(P.data.polygons): g.material_index=1 if i//N>=5 else 0
# --- strap: from the patch's lower corner, along the skin and under the hair to behind the ear
ax=Vector((0,-.035,0)); path=[]
for t in np.linspace(0,1,34):
    zz=.3828-.0165*t; th=math.radians(57+45*t); d=Vector((-math.sin(th),-math.cos(th),0)); hh=bv.ray_cast(Vector((0,ax.y,zz)),d); path.append((th,zz,(hh[0]-Vector((0,ax.y,zz))).length if hh[0] else np.nan))
r=np.array([p_[2] for p_ in path]); print('strap radius',r.round(4)[::4]); r=np.where(np.isnan(r),np.nanmedian(r),r); T=np.arange(34)/33; kk=np.poly1d(np.polyfit(T,r,2)); r=kk(T)+max(0,np.percentile(r-kk(T),70))+.0010-.012*np.clip((T-.86)/.14,0,1)**2
V=[];Fc=[]
for i,(th,zz,_) in enumerate(path):
    for dz,dr in((.0014,-.0008),(.0014,.0004),(-.0014,.0004),(-.0014,-.0008)): V.append((-math.sin(th)*(r[i]+dr),ax.y-math.cos(th)*(r[i]+dr),zz+dz))
for i in range(33):
    for j in range(4): Fc.append((i*4+j,i*4+(j+1)%4,i*4+4+(j+1)%4,i*4+4+j))
add('Strap',V,Fc,P.data.materials[0])
for n_ in('Eyepatch','Strap'):
    q=bpy.data.objects[n_].data; b=bmesh.new(); b.from_mesh(q); bmesh.ops.remove_doubles(b,verts=b.verts,dist=1e-6); bmesh.ops.recalc_face_normals(b,faces=b.faces); b.to_mesh(q); b.free()
me.validate(); bpy.ops.wm.save_as_mainfile(filepath=W+'/j3.blend')
