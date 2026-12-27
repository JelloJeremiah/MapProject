import bpy,bmesh,sys,math,numpy as np
from mathutils import Vector,Matrix
from mathutils.bvhtree import BVHTree
W=sys.argv[-1]; bpy.ops.wm.open_mainfile(filepath=W+'/j3.blend'); s=bpy.context.scene
for n in('Eye','Eyepatch','Strap'): bpy.data.objects.remove(bpy.data.objects[n])
o=bpy.data.objects['Jericho']; bm=bmesh.new(); bm.from_mesh(o.data)
# --- cut out the old skin: face, ears, neck and the ragged hair glued to them
uvl=bm.loops.layers.uv.active; bc=o.data.materials[0].node_tree.nodes['Principled BSDF'].inputs['Base Color'].links[0].from_node
while bc.type!='TEX_IMAGE': bc=[l.from_node for i in bc.inputs for l in i.links][0]
im=bc.image; print('texture',im.name); iw,ih=im.size; px=np.array(im.pixels[:],dtype=np.float32).reshape(ih,iw,4)
def tone(f): u=np.mean([l[uvl].uv for l in f.loops],0); return px[int(u[1]*ih)%ih,int(u[0]*iw)%iw,:3]
def hairy(f): k=tone(f); return (k[0]-k[1])/(k[0]+.01)>.30
def skinny(f): k=tone(f); return k[0]>.42 and .08<(k[0]-k[1])/(k[0]+.01)<.36 and k[0]-k[2]>.07
def old(f):
    c=f.calc_center_median(); q=math.hypot(c.x,c.y+.035)
    if c.z<.3445: return (f.material_index in(1,2,3) and q<.0285) or (c.z>.332 and q<.034 and f.material_index==0 and skinny(f))
    if c.z<.358 and f.material_index==0 and np.ptp(tone(f))<.10: return False      # collar
    if f.material_index in(1,2,3): return True
    if c.z<.366 and q<.0365 and c.y<.001 and skinny(f): return True
    if .392<c.z<.452 and c.y<-.055 and not hairy(f): return True          # what is left of the blurry headband
    if c.z<.402 and abs(c.x)<.0405 and c.y<-.030 and q<.075 and not(c.x<-.030 and c.y<-.082): return True   # cheeks, fringe stub, sideburns
    if c.z<.3945 and c.y<-.010 and abs(c.x)>.030 and not(c.x<-.0395 and c.y<-.034): return True              # around the ears
    return False
good=next(l[uvl].uv.copy() for f in bm.faces if f.material_index==0 and f.calc_center_median().z>.44 for k in[tone(f)] if abs(k[0]-.62)+abs(k[1]-.30)+abs(k[2]-.24)<.05 for l in f.loops)
kill=[f for f in bm.faces if old(f)]; ks=set(kill)
for f in bm.faces:
    c=f.calc_center_median()
    if f not in ks and c.z>.358 and not hairy(f):
        for l in f.loops: l[uvl].uv=good
        f.material_index=0
bmesh.ops.delete(bm,geom=kill,context='FACES')
# drop small leftovers
seen=set(); n=0
for f0 in list(bm.faces):
    if f0 in seen: continue
    q=[f0]; seen.add(f0); g=[f0]
    while q:
        for e in q.pop().edges:
            for k in e.link_faces:
                if k not in seen: seen.add(k); q.append(k); g.append(k)
    if len(g)<400:
        c=sum((f.calc_center_median() for f in g),Vector())/len(g); print('piece',len(g),tuple(round(v,3) for v in c)); bmesh.ops.delete(bm,geom=g,context='FACES'); n+=1
bmesh.ops.delete(bm,geom=[v for v in bm.verts if not v.link_faces],context='VERTS')
# even out the torn edges
rim=[v for v in bm.verts if any(e.is_boundary for e in v.link_edges) and v.co.z>.3475]
for _ in range(40):
    new={}
    for v in rim:
        q=[e.other_vert(v).co for e in v.link_edges if e.is_boundary]
        if len(q)==2: new[v]=v.co*.5+(q[0]+q[1])*.25
    for v,c in new.items(): v.co=c
print('cut',len(kill),'pieces dropped',n); bm.to_mesh(o.data)
rows={}
for z in(.36,.375,.39,.40,.41,.42,.43,.44,.45):
    p=[v.co for v in bm.verts if abs(v.co.z-z)<.002 and abs(v.co.x)<.004 and v.co.y<-.04]; p2=[abs(v.co.x) for v in bm.verts if abs(v.co.z-z)<.002 and abs(v.co.y+.03)<.006]; rows[z]=(round(max((q.y for q in p),default=9),4),round(min(p2,default=9),4))
print('room at front (y) and sides (x) by height',rows); bm.free()
# --- the built face
with bpy.data.libraries.load(W+'/v1.blend') as (a,b): b.objects=['Face','Body']
F,N=b.objects
for q in(F,N): s.collection.objects.link(q)
SX,SY,SZ=.485,.60,.57; Y0=-.0705; Z0=1.629; TY=float(sys.argv[-2]); TZ=.3915
def T(p,neck=False):
    k=SX
    if neck and p.z<1.545: k=SX+.14*min((1.545-p.z)/.05,1)
    return Vector((p.x*k,(p.y-Y0)*SY+TY,(p.z-Z0)*SZ+TZ))
mw=F.matrix_world.copy()
for kb in F.data.shape_keys.key_blocks:
    for d in kb.data: d.co=T(mw@d.co)
for v in F.data.vertices: v.co=T(mw@v.co)
F.matrix_world=Matrix()
mw=N.matrix_world.copy()
for v in N.data.vertices: v.co=T(mw@v.co,True)
N.matrix_world=Matrix(); b2=bmesh.new(); b2.from_mesh(N.data); bmesh.ops.delete(b2,geom=[f for f in b2.faces if f.calc_center_median().z<.300 or abs(f.calc_center_median().x)>.034 and f.calc_center_median().z<.335 or f.calc_center_median().z>.374],context='FACES'); b2.to_mesh(N.data); b2.free()
F.name='Face'; N.name='Neck'
def mat(name,image=None,color=None,alpha=False):
    m=bpy.data.materials.new(name); m.use_nodes=True; b=m.node_tree.nodes['Principled BSDF']; b.inputs['Roughness'].default_value=.95; m.use_backface_culling=False
    if image:
        n=m.node_tree.nodes.new('ShaderNodeTexImage'); n.image=bpy.data.images.load(W+'/'+image+'.png'); n.image.pack(); m.node_tree.links.new(n.outputs[0],b.inputs['Base Color'])
        if alpha: m.node_tree.links.new(n.outputs[1],b.inputs['Alpha']); m.surface_render_method='BLENDED'
    else: b.inputs['Base Color'].default_value=(*[((c/255+.055)/1.055)**2.4 for c in color],1)
    return m
key=dict(EyeIris='iris',Eyeline='line',FaceBrow='brow',Face_00='skin',EyeWhite='white',Highlight='high',FaceMouth='mouth'); kind=[]
for i,m in enumerate(list(F.data.materials)):
    k=next(v for q,v in key.items() if q in m.name); kind.append(k); F.data.materials[i]=mat('Face_'+k,k,alpha=k in('iris','line','brow','high'))
N.data.materials.clear(); N.data.materials.append(mat('NeckSkin',color=(238,204,178)))
for q in N.data.polygons: q.material_index=0
keys0=F.data.shape_keys.key_blocks
# pull the ears in, then drop the hidden top and back of the skull and the lashes behind the patch
for kb in F.data.shape_keys.key_blocks:
    for d in kb.data:
        if abs(d.co.x)>.0425 and d.co.z<.402: d.co.x=math.copysign(.0425+(abs(d.co.x)-.0425)*.62,d.co.x)
bi={v for q in F.data.polygons if kind[q.material_index]=='brow' for v in q.vertices}
for kb in keys0:
    for v in bi: kb.data[v].co.z-=.0112; kb.data[v].co.y-=.0004
for v,d in zip(F.data.vertices,keys0[0].data): v.co=d.co.copy()
b=bmesh.new(); b.from_mesh(F.data)
sk=kind.index('skin'); bad=[f for f in b.faces if (lambda c:(f.material_index==sk and (c.z>.4150 or c.y>.018 and c.z>.35)) or (c.x<0 and kind[f.material_index] in('line','brow')) or kind[f.material_index]=='high')(f.calc_center_median())]
bmesh.ops.delete(b,geom=bad,context='FACES'); b.to_mesh(F.data); b.free()
for f in F.data.polygons: f.use_smooth=True
for f in N.data.polygons: f.use_smooth=True
keys=F.data.shape_keys.key_blocks; look=dict(Fcl_EYE_Close_L=.16,Fcl_MTH_Close=1.,Fcl_BRW_Sorrow=.25)
for k,v in look.items(): keys[k].value=v
dg=bpy.context.evaluated_depsgraph_get(); ev=F.evaluated_get(dg).to_mesh(); eb=bmesh.new(); eb.from_mesh(ev); bmesh.ops.delete(eb,geom=[f for f in eb.faces if f.material_index!=sk],context='FACES'); skin=BVHTree.FromBMesh(eb)
eb2=bmesh.new(); eb2.from_mesh(o.data); shell=BVHTree.FromBMesh(eb2)
def add(name,V,Fc,m,uvs=None):
    q=bpy.data.meshes.new(name); q.from_pydata([tuple(v) for v in V],[],Fc); ob=bpy.data.objects.new(name,q); s.collection.objects.link(ob); q.materials.append(m)
    if uvs is not None:
        l=q.uv_layers.new(name='UVMap')
        for i,lp in enumerate(q.loops): l.data[i].uv=uvs[lp.vertex_index]
    for g in q.polygons: g.use_smooth=True
    return ob
def fix(ob):
    b=bmesh.new(); b.from_mesh(ob.data); bmesh.ops.recalc_face_normals(b,faces=b.faces); b.to_mesh(ob.data); b.free()
# --- headband: hugs whatever is widest beneath the hair at each angle
AX=-.030; NA=96
def rad_in(th,z):
    d=Vector((math.sin(th),-math.cos(th),0)); c=Vector((0,AX,z)); best=0
    for tr in(skin,shell):
        h=tr.ray_cast(c,d,.075)
        if h[0]: best=max(best,(h[0]-c).length)
    return best
lo=lambda th:.4092-.0108*(1-math.cos(th))-.0015*math.sin(th); hi=lambda th:lo(th)+.0290-.0002*(1-math.cos(th)); R=[]
for tt in(0,.5,1):
    a=np.array([rad_in(-math.pi+2*math.pi*i/NA,lo(-math.pi+2*math.pi*i/NA)*(1-tt)+hi(-math.pi+2*math.pi*i/NA)*tt) for i in range(NA)]); ok=a>.02
    th=-math.pi+2*math.pi*np.arange(NA)/NA; B=np.stack([np.ones(NA)]+[g(k*th) for k in(1,2,3) for g in(np.cos,np.sin)],1); w=ok.astype(float)
    for _ in range(8): cf=np.linalg.lstsq(B*w[:,None],a*w,rcond=None)[0]; e=a-B@cf; w=ok*np.where(e>.0045,.02,np.where(e>0,1.6,.8))
    R.append(B@cf); print('band radius',tt,(R[-1][::12]*1000).round(1),'misses',(~ok).sum())
prof=[(0,-.0012),(0,.0010),(.06,.0016),(.5,.0019),(.94,.0014),(1,.0006),(1,-.0014)]; V=[];U=[];Fc=[]
for i in range(NA+1):
    th=-math.pi+2*math.pi*i/NA; k=i%NA
    for q,dr in prof:
        rr=float(np.interp(q,[0,.5,1],[R[0][k],R[1][k],R[2][k]]))+dr; z=lo(th)*(1-q)+hi(th)*q; V.append((math.sin(th)*rr,AX-math.cos(th)*rr,z)); U.append((i/NA,q))
m=len(prof)
for i in range(NA):
    for j in range(m-1): Fc.append((i*m+j,(i+1)*m+j,(i+1)*m+j+1,i*m+j+1))
band=add('Headband',V,Fc,mat('Headband','band'),U); fix(band)
bb=BVHTree.FromPolygons(V,Fc)
def band_r(th,q): k=((th+math.pi)/(2*math.pi)*NA)%NA; i=int(k); f=k-i; g=lambda j:float(np.interp(q,[0,.5,1],[R[a][j%NA] for a in range(3)])); return g(i)*(1-f)+g(i+1)*f
# press shallow bits of the sculpt back under the band
pushed=0
for v in o.data.vertices:
    th=math.atan2(v.co.x,-(v.co.y-AX)); l0,h0=lo(th),hi(th); q=(v.co.z-l0)/(h0-l0)
    if -.12<q<1.10:
        rb=band_r(th,min(1,max(0,q))); rr=math.hypot(v.co.x,v.co.y-AX)
        if rb-.0025<rr<rb+(.0045 if abs(th)>1.0 else .001): k=(rb-.0025)/rr; v.co.x*=k; v.co.y=AX+(v.co.y-AX)*k; pushed+=1
print('pressed under the band',pushed)
# --- eyepatch over a smooth fit of the brow and cheek
c0=np.array((-.0212,.3897)); X=np.linspace(-.0385,-.0050,34); Z=np.linspace(.372,.404,32); S=[]
for x in X:
    for z in Z:
        h=skin.ray_cast(Vector((x,-1,z)),Vector((0,1,0)))
        if h[0]: S.append(h[0])
S=np.array(S); G=lambda x,z:np.stack([np.ones_like(x),x,z-.388,x*x,x*(z-.388),(z-.388)**2],-1); w=np.ones(len(S))
for _ in range(15): KF=np.linalg.lstsq(G(S[:,0],S[:,2])*w[:,None],S[:,1]*w,rcond=None)[0]; r=S[:,1]-G(S[:,0],S[:,2])@KF; w=np.where(r<0,2.5,1/(1+(r/.0012)**2))
fit=lambda x,z:float(G(np.array(float(x)),np.array(float(z)))@KF); print('skin in front of patch base by',round(-r.min(),5)); gap=max(0,-r.min()-.0004)
out=np.array([(-60,34),(-30,57),(8,63),(44,59),(64,30),(62,-2),(47,-35),(8,-60),(-36,-46),(-62,-6)],float)*.000232; n=len(out); ol=[]
for i in range(n):
    a,b_,c,d=(out[(i+j)%n] for j in(-1,0,1,2))
    for t in np.linspace(0,1,7,endpoint=False): ol.append(.5*(2*b_+(c-a)*t+(2*a-5*b_+4*c-d)*t*t+(3*b_-a-3*c+d)*t**3))
ol=np.array(ol); M=len(ol); dome=lambda q:.0012+gap+.0022*(1-q*q)
RR=[0,.25,.5,.7,.82,.88,.93,1.0,1.03,1.0]; HH=[dome(0),dome(.25),dome(.5),dome(.7),dome(.82),dome(.86)+.0001,dome(.88)+.0006,dome(.95)+.0005,.0005,-.0016]; V=[];Fc=[]
for q,hh in zip(RR,HH):
    for p_ in ol: x,z=c0+p_*max(q,.001); V.append((x,fit(x,z)-hh,z))
for i in range(len(RR)-1):
    for j in range(M): Fc.append((i*M+j,i*M+(j+1)%M,(i+1)*M+(j+1)%M,(i+1)*M+j))
P=add('Eyepatch',V,Fc,mat('Patch',color=(52,47,54))); P.data.materials.append(mat('PatchRim',color=(82,70,70)))
for i,g in enumerate(P.data.polygons): g.material_index=1 if i//M>=5 else 0
fix(P)
def ribbon(name,pts,nor,wid,thk,m):
    V=[];Fc=[]; k=len(pts)
    for i in range(k):
        t=(pts[min(i+1,k-1)]-pts[max(i-1,0)]).normalized(); b_=t.cross(nor[i]).normalized()
        for a,c in((-1,-1),(-1,1),(1,1),(1,-1)): V.append(pts[i]+b_*a*wid/2+nor[i]*c*thk/2)
    for i in range(k-1):
        for j in range(4): Fc.append((i*4+j,i*4+(j+1)%4,i*4+4+(j+1)%4,i*4+4+j))
    ob=add(name,V,Fc,m); fix(ob); return ob
pts=[];nor=[]
for t in np.linspace(0,1,26):
    z=.3835-.0170*t; th=-math.radians(43+59*t); d=Vector((math.sin(th),-math.cos(th),0)); c=Vector((0,AX,z)); h=skin.ray_cast(c+d*.2,-d)
    if h[0]: pts.append(h[0]+d*.0009); nor.append(d)
for _ in range(60): pts=[pts[0]]+[(pts[i-1]+pts[i]*2+pts[i+1])/4 for i in range(1,len(pts)-1)]+[pts[-1]]
print('strap end',tuple(round(v,4) for v in pts[-1])); ribbon('Strap',pts,nor,.0026,.0008,P.data.materials[0])
# --- rough hair locks: flat tapering blades with a ridge, like the sculpted ones
hair=mat('HairLock','lock'); rg=np.random.default_rng(2); allV=[];allF=[];allU=[]
def lock(root,mid,tip,wid,thk,nrm):
    root,mid,tip,nrm=map(Vector,(root,mid,tip,nrm)); nrm.normalize(); b0=len(allV); k=12; u0=rg.uniform(0,.6)
    for i in range(k+1):
        t=i/k; p=root*(1-t)**2+mid*2*t*(1-t)+tip*t*t; ta=((mid-root)*(1-t)+(tip-mid)*t).normalized(); si=ta.cross(nrm).normalized(); nn=si.cross(ta).normalized()*(1 if si.cross(ta).dot(nrm)>0 else -1); w_=wid*(.92+.08*min(1,t*4))*(1-max(0,(t-.35)/.65)**1.5); w_=max(w_,.00012)
        for a,c in((-.5,0),(-.22,.55),(.08,1),(.32,.5),(.5,0),(0,-.45)): allV.append(p+si*a*w_+nn*c*thk*min(1,w_/wid+.15)); allU.append((u0+(a+.5)*.38,1-t*.98))
    for i in range(k):
        for j in range(6): allF.append((b0+i*6+j,b0+i*6+(j+1)%6,b0+i*6+6+(j+1)%6,b0+i*6+6+j))
def at(th_deg,z,off=.0012):      # a point on the skin or shell at an angle from the front
    th=math.radians(th_deg); d=Vector((math.sin(th),-math.cos(th),0)); c=Vector((0,AX,z)); return c+d*(max(rad_in(th,z),.030)+off),d
def side(th0,z0,th1,z1,wid,thk=.0026,off0=.002,off1=.0022,bulge=.002):
    a,d0=at(th0,z0,off0); b_,d1=at(th1,z1,off1); m_=(a+b_)/2+(d0+d1).normalized()*bulge; lock(a,m_,b_,wid,thk,d0+d1)
for sg in(1,-1):
    for q in((58,.412,62,.3725,.0105),(66,.412,67,.357,.0110),(75,.410,72,.366,.0100)): side(sg*q[0],q[1],sg*q[2],q[3],q[4],off0=.0008)
    for row,(z_,n_) in enumerate(((.0035,9),(-.010,8))):
        for i in range(n_):
            th0=122+(182-122)*(i+.5*row)/(n_-1); th1=th0+rg.uniform(0,7)*(th0<170); d=[Vector((math.sin(math.radians(sg*q)),-math.cos(math.radians(sg*q)),0)) for q in(th0,th1)]; w=(math.radians(sg*th0)+math.pi)%(2*math.pi)-math.pi; rb=band_r(w,0)
            a_=Vector((0,AX,lo(w)+z_))+d[0]*(rb*(.985 if row==0 else .95)-.0008); e_=Vector((0,AX,rg.uniform(.339,.352)+.006*(i==0)))+d[1]*(rb*rg.uniform(.74,.86)); m_=(a_+e_)/2+(d[0]+d[1]).normalized()*.0045
            lock(a_,m_,e_,rg.uniform(.0120,.0160),.0034,d[0]+d[1])
# fringe falling between the patch and the good eye, from under the band
for q in((-.0065,.4135,-.0125,.3885,.0085),(-.0005,.4135,-.0060,.3800,.0080),(.0050,.4135,.0010,.3930,.0065)):
    hh=[skin.ray_cast(Vector((x,-1,z)),Vector((0,1,0)))[0].y for x,z in((q[0],q[1]),(q[2],q[3]))]; lock((q[0],hh[0]+.0030,q[1]+.002),((q[0]+q[2])/2+.002,min(hh)-.0026,(q[1]+q[3])/2+.002),(q[2],hh[1]-.0045,q[3]),q[4],.0014,(0,-1,.1))
# a smooth scalp behind the locks, so no holes show at the nape or above the band
CV=[];CF=[];CU=[]; rows=[(-.045,.70),(-.033,.78),(-.020,.90),(-.008,.955),(.006,.965)]; CN=48; t0,t1=math.radians(119),math.radians(241)
for i in range(CN+1):
    th=t0+(t1-t0)*i/CN; w=(th+math.pi)%(2*math.pi)-math.pi
    for j,(dz,k) in enumerate(rows):
        rr=band_r(w,0)*k; CV.append((math.sin(th)*rr,AX-math.cos(th)*rr,lo(w)+dz)); CU.append((i/CN*3,.95-j*.1))
for i in range(CN):
    for j in range(len(rows)-1): a=i*len(rows)+j; CF.append((a,a+len(rows),a+len(rows)+1,a+1))
cap=add('Scalp',CV,CF,hair,CU); fix(cap)
hl=add('HairLocks',allV,allF,hair,allU); fix(hl)
# --- earrings: small brass rings under the lobes
for sg in(1,-1):
    L=min((v.co for v in F.data.shape_keys.key_blocks[0].data if v.co.x*sg>.044 and v.co.z<.402),key=lambda c:c.z); V=[];Fc=[]; r0,r1=.0031,.00065
    for i in range(20):
        a=2*math.pi*i/20
        for j in range(7): b_=2*math.pi*j/7; q=r0+r1*math.cos(b_); V.append((L.x+sg*(.0004+r1*math.sin(b_)),L.y+q*math.sin(a),L.z-.0020+q*math.cos(a)))
    for i in range(20):
        for j in range(7): Fc.append((i*7+j,i*7+(j+1)%7,(i+1)%20*7+(j+1)%7,(i+1)%20*7+j))
    print('lobe',tuple(round(v,4) for v in L)); e_=add('Earring_'+('L' if sg>0 else 'R'),V,Fc,mat('Brass',color=(196,150,70))); fix(e_)
bpy.ops.wm.save_as_mainfile(filepath=W+'/h2.blend')
