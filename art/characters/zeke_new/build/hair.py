"""Zeke's hair for his new head: the same ~190 strands laid by hand for the first Zeke (art/characters/zeke/hair_strands.py), grown anew over this skull,
and hung on bones that swing by themselves. shape.py runs it in Blender, after the clothes.
Places: az = way round the head (0 front, 90 his left), phi = degrees down from the swirl. Metres, z up, front is -y."""
import bpy, os, math, numpy as np
from mathutils import Vector as Vec
from mathutils.kdtree import KDTree as Kd
C=np.array((0,.045,1.738)); S=np.array((.080,.106,.112)); rng=np.random.default_rng(4); unit=lambda a:a/np.maximum(np.linalg.norm(a,axis=-1,keepdims=True),1e-9)
def plain_head():      # the finished head of the base: face, closed skull and neck
    before=set(bpy.data.objects); bpy.ops.import_scene.gltf(filepath=GAME+'/characters/base_man/body.glb'); new=[o for o in bpy.data.objects if o not in before]; P,N=[],[]
    for o in new:
        if o.type!='MESH' or not o.name.startswith(('Face','Skull','Skin')): continue
        v=np.array([p.co for p in o.data.vertices]); n=np.array([p.normal for p in o.data.vertices]); k=v[:,1]>.02 if o.name.startswith('Skull') else v[:,2]>1.53 if o.name.startswith('Skin') else np.ones(len(v),bool); P.append(v[k]); N.append(n[k])      # in front the skin counts, not the skull behind it
    for o in new: bpy.data.objects.remove(o)
    return np.concatenate(P),np.concatenate(N)
V0,N0=plain_head(); _kd=Kd(len(V0)); [_kd.insert(Vec(p),i) for i,p in enumerate(V0)]; _kd.balance()
class tree:
    def query(P): h=[_kd.find(Vec(p)) for p in P]; return np.array([q[2] for q in h]),np.array([q[1] for q in h])
print('LOOK face',len(V0),V0.min(0).round(3),V0.max(0).round(3)); 
def clear(P,gap):      # never inside the skin
    for _ in range(3):
        d,i=tree.query(P); s=((P-V0[i])*N0[i]).sum(1); k=(d<.03)&(s<gap); P=P+N0[i]*np.where(k,gap-s,0)[:,None]
    return P
CR=math.radians(3); K_,E1,E2=np.array((0,math.sin(CR),math.cos(CR))),np.array((1.,0,0)),np.array((0,-math.cos(CR),math.sin(CR))); side=lambda az:abs((az+180)%360-180)
def over(az,phi,off):
    a=math.radians(az); q=math.radians(phi); d=lambda q:K_*math.cos(q)+(E1*math.sin(a)+E2*math.cos(a))*math.sin(q); e=d(q); drop=0.
    if e[2]<0 and q>.5:
        lo,hi=0.,q
        for _ in range(24):
            mid=(lo+hi)/2
            if d(mid)[2]>0: lo=mid
            else: hi=mid
        s=q-lo; e=d(lo)*math.cos(min(s,1.1)*float(np.interp(side(az),[0,60,100,140],[.10,.20,.45,.80]))); drop=s*.106
    n=unit(e/S); return C+S*e+n*off-np.array((0,0,drop)),n
def curve(q,n):
    q=np.asarray(q,float); L=np.r_[0,np.cumsum(np.linalg.norm(np.diff(q,axis=0),axis=1))]; at=np.interp(np.linspace(0,L[-1],n),L,np.arange(len(q))); i=np.clip(at.astype(int),0,len(q)-2); u=(at-i)[:,None]; e=np.vstack([2*q[0]-q[1],q,2*q[-1]-q[-2]]); a,b,c,d=e[i],e[i+1],e[i+2],e[i+3]; return .5*(2*b+(c-a)*u+(2*a-5*b+4*c-d)*u**2+(3*b-a-3*c+d)*u**3)
parts=[]
def lock(pts,nor,width,thick=.34,root=.5,full=.42,point=.80,gap=.004,n=22,m=10):
    X=curve(pts,n); D=clear(X,.0008+(gap-.0008)*np.clip(np.linspace(0,1,n)*6-.3,0,1))-X
    for _ in range(6): D[1:-1]=.25*D[:-2]+.5*D[1:-1]+.25*D[2:]
    X=X+D; O=unit(curve(nor,n)); T=unit(np.gradient(X,axis=0)); O=unit(O-(O*T).sum(1)[:,None]*T); W=np.cross(T,O); f=np.linspace(0,1,n); t=np.clip(f/full,0,1); w=width/2*np.where(f<full,root+(1-root)*t*t*(3-2*t),np.clip((1-f)/(1-full),0,1)**point); w=np.maximum(w,.0002)
    g=2*np.pi*np.arange(m)/m; V=(X[:,None]+W[:,None]*(np.cos(g)[None,:,None]*w[:,None,None])+O[:,None]*(np.sin(g)*np.where(np.sin(g)>0,1.1,.5))[None,:,None]*(w*thick*2*.6)[:,None,None]).reshape(-1,3)
    F=[(i*m+k,i*m+(k+1)%m,(i+1)*m+(k+1)%m,(i+1)*m+k) for i in range(n-1) for k in range(m)]; F=[t for a,b,c,d in F for t in ((a,b,c),(a,c,d))]+[(0,k+1,k) for k in range(1,m-1)]; az_=np.degrees(np.arctan2(V[:,0]-C[0],-(V[:,1]-C[1]))); mid=math.degrees(math.atan2(np.sin(np.radians(az_)).mean(),np.cos(np.radians(az_)).mean())); az_=mid+(az_-mid+180)%360-180; parts.append((V,np.array(F),np.stack([az_/360+.5,(V[:,2]-1.548)/.34],1)))
def strand(az0,phi0,az1,phi1,width,lift,hook,up,turn=0.,ease=.75,bend=.55,**k):
    """The last part swings away from the head in one smooth curve. hook: how far out the tip ends, up: how far it curls up, turn: sideways"""
    P,N=[],[]; vol=lambda phi:.008*math.exp(-(phi/48)**2)
    for t in np.linspace(0,1,12):
        phi=phi0+(phi1-phi0)*t; p,n=over(az0+(az1-az0)*t**ease,phi,-.002+.005*min(t*6,1)+vol(phi)+lift*math.sin(min(t*1.6,1)*math.pi/2)); q=max(t-bend,0)/(1-bend); d=np.array((0,0,-1.))-n*(-n[2]); r=unit(np.cross(n,d)) if np.linalg.norm(d)>1e-6 else E1
        P.append(p+n*hook*q**2+r*turn*q**1.6+np.array((0,0,up*q**3))); N.append(n)
    lock(P,N,width,**k)
u=rng.uniform
LOW=([0,10,25,42,58,68,78,90,104,120,180],[59,68,77,85,94,114,100,94,114,130,138]); low=lambda s:float(np.interp(s,*LOW))
def shell(p0,p1,gap,n=26,m=96,name='lock'):      # a skin of hair round the head, from p0 to p1 of the way to the hairline
    V,U=[],[]
    for i in range(n):
        for j in range(m+1): az=360*j/m-180; f=i/(n-1); ph=p0(side(az))+(p1(side(az))-p0(side(az)))*f; p,_=over(az,ph,(.0075*(1-f**4)+.0145*math.exp(-(ph/34)**2)) if name=='lock' else 0); V.append(p); U.append((az/360+.5,1-f if name!='lock' else (p[2]-1.548)/.34))
    V=clear(np.array(V),np.repeat(gap(np.arange(n)/(n-1)),m+1)); return V,np.array([t for i in range(n-1) for j in range(m) for a,b,c,d in ((i*(m+1)+j,i*(m+1)+j+1,(i+1)*(m+1)+j+1,(i+1)*(m+1)+j),) for t in ((a,b,c),(a,c,d))]),np.array(U)
parts.append(shell(lambda s:1.,low,lambda f:.0050*(1-f**8)+.0004))
FADE=shell(lambda s:low(s)-3,lambda s:low(s)+float(np.interp(s,[0,40,60,80,110,180],[7,7,5,5,8,9])),lambda f:.0007+0*f,n=8,m=240,name='fade')      # scalp color that thins out into the skin
u=rng.uniform
for az in np.r_[np.arange(-56,57,4.5),np.arange(108,253,6)]:      # fine short hairs growing out of the hairline
    s=1 if (az%360)<180 else -1; h=low(side(az)); strand(az,h-9,az+s*u(3,10),h+u(3,9),u(.005,.009),.0015,.001,0,0,gap=.0012,point=.9)
# the neck: three rows, longest underneath, flicking out at the sides
for row,(ph0,ph1,w,lift,step) in enumerate(((88,166,.024,.007,9.5),(70,148,.025,.011,10.5),(52,128,.027,.014,11.5))):
    for az in np.arange(115+row,246-row,step):
        s=1 if az<180 else -1; e=np.interp(side(az),[104,140,180],[1,.8,.25]); strand(az,min(ph0,low(side(az))-26)+u(-4,4),az-s*u(2,12)*e+u(-5,5),ph1+u(-9,7),w*u(.75,1.2),lift,u(.018,.040)*(.35+.65*e),u(.004,.020)*e,s*u(-.004,.016))
# over the ears, and sideburns lying on the skin
for s in (1,-1):
    for az,p1,w in ((62,134,.015),(68,142,.013),(74,128,.013)): strand(s*(az-8),78,s*az,p1+u(-4,4),w,.003,.004,-.002,-s*.003,gap=.002)
    for az,p0,p1 in ((64,52,112),(73,48,106),(82,50,111),(91,52,104),(99,54,113),(107,56,124),(115,58,136),(69,34,92),(80,32,97),(92,32,88),(104,34,98),(116,36,106)): strand(s*(az-16),p0,s*(az+u(-3,5)),p1+u(-5,5),.025*u(.8,1.15),.012+.004*(p0<40),u(.020,.038),u(.006,.020),s*u(.002,.016))
# back of the head, mid and upper layers
for ph0,ph1,step,lift in ((34,104,13,.015),(16,78,16,.016)):
    for az in np.arange(122,240,step): s=1 if az<180 else -1; strand(az+u(-6,6),ph0,az+u(-10,10),ph1+u(-9,9),.029*u(.8,1.15),lift,u(.014,.030),u(.004,.014),s*u(-.008,.014))
# the fringe: from the parting down and out. Under row long, upper rows shorter
FR=((4,52,21,94,.014),(6,54,28,104,.016),(8,56,36,98,.017),(12,52,44,110,.018),(16,48,52,103,.019),(20,44,60,118,.020),(26,42,67,109,.020),
    (3,40,26,84,.018),(5,38,36,95,.021),(8,34,46,88,.023),(12,32,56,99,.024),(18,30,66,93,.025),
    (4,12,33,70,.022),(8,12,46,79,.026),(14,12,60,74,.028),(24,12,73,82,.028))
for s in (1,-1):
    for i,(a0,p0,a1,p1,w) in enumerate(FR): r=0 if i<7 else 1 if i<12 else 2; strand(s*a0,p0+u(-3,3),s*(a1+u(-4,4)),p1+u(-5,5),w*u(.85,1.2),(.007,.011,.015)[r],(.006,.012,.022)[r]*u(.7,1.3),(0,.002,.008)[r],s*u(.004,.014)*(-1 if i in (1,4) else 1),ease=1.05,point=.78)
strand(4,56,-6,100,.014,.010,.005,0,.010,ease=2.)      # one loose strand falls across the parting
# the crown: strands lie flat, start at different places round the whorl and turn the same way. Nothing stands up from the middle
for i,(az,p0,p1,w) in enumerate(((28,9,50,.026),(52,3,58,.030),(78,12,54,.028),(102,4,62,.031),(128,10,56,.029),(153,2,60,.031),(178,11,54,.029),(204,3,62,.031),(230,10,57,.029),(255,4,60,.031),(281,12,54,.028),(307,3,58,.030),(332,9,50,.026),(65,20,72,.027),(116,22,74,.028),(166,21,72,.028),(217,22,75,.028),(268,20,72,.027),(296,22,68,.026))):
    tw=0 if side(az)<40 else 16; strand(az-tw,p0,az+tw*.5+u(-6,6)+(14 if az==28 else -14 if az==332 else 0),p1+u(-7,7),w*u(.85,1.15),(.0125 if p0<15 else .0125)+.0035*(i%3),u(.008,.022),u(0,.007),u(-.008,.012),root=.35,point=.8,bend=.6)
print('LOOK',len(parts),'locks')
CHAINS=[68,112,150,180,210,248,292]; SIDE=97      # hair further round the head than SIDE swings
WIDE=.76; _step=lambda a,b,x:(lambda q:q*q*(3-2*q))(np.clip((np.asarray(x,float)-a)/(b-a),0,1))      # WIDE: how much of the picture's width one trip round the head takes
def into_blender(arm):
    bpy.context.view_layer.objects.active=arm; arm.hide_set(False); arm.select_set(True); bpy.ops.object.mode_set(mode='EDIT'); eb=arm.data.edit_bones
    for i,a in enumerate(CHAINS):
        r=math.radians(a); d=np.array((math.sin(r)*.100,-math.cos(r)*.118,0)); last=eb['Head']
        for k,(z0,z1) in enumerate(((1.715,1.662),(1.662,1.605))): b=eb.new(f'hair_lock{i}_{k+1}'); b.head=C*(1,1,0)+d+(0,0,z0); b.tail=C*(1,1,0)+d+(0,0,z1); b.parent=last; last=b
    bpy.ops.object.mode_set(mode='OBJECT'); V,F,U,W2=[],[],[],[]; at_=0; names=['Head']+[f'hair_lock{i}_{k}' for i in range(len(CHAINS)) for k in (1,2)]; Wg=[]
    for i,(v,f,u) in enumerate(parts):
        shell_=len(v)>1000; a,b,c=v[f[:,0]],v[f[:,1]],v[f[:,2]]; n=np.cross(b-a,c-a)
        if (((a+b+c)/3-(C if shell_ else v.mean(0)))*n).sum()<0: f=f[:,::-1]
        e=v[-10:].mean(0)-C; way=math.degrees(math.atan2(e[0],-e[1]))%360; sd=side(way); ch=int(np.argmin([side(way-q) for q in CHAINS])); on=sd>SIDE and not shell_
        one=1-_step(1.660,1.720,v[:,2]) if on else np.zeros(len(v)); two=1-_step(1.610,1.660,v[:,2]); w=np.zeros((len(v),len(names))); w[:,0]=1-one; w[:,1+ch*2]=one*(1-two); w[:,2+ch*2]=one*two; Wg.append(w)
        V.append(v); F.append(f+at_); at_+=len(v); U.append(np.stack([(u[:,0]-.5)*WIDE+.5,u[:,1]],1)); W2.append(np.tile([.45 if shell_ else 0,1-(i*.618)%1],(len(v),1)))
    V,F,U,W2,Wg=map(np.concatenate,(V,F,U,W2,Wg)); me=bpy.data.meshes.new('Hair'); me.from_pydata([tuple(p) for p in V],[],[tuple(map(int,q)) for q in F]); o=bpy.data.objects.new('Hair',me); bpy.context.scene.collection.objects.link(o); li=np.empty(len(me.loops),np.int32); me.loops.foreach_get('vertex_index',li)
    for n,u in (('UVMap',U),('kind',W2)): me.uv_layers.new(name=n).data.foreach_set('uv',u[li].astype(np.float32).ravel())
    me.polygons.foreach_set('use_smooth',np.ones(len(me.polygons),bool)); me.materials.append(bpy.data.materials.new('Hair'))
    for k,n in enumerate(names):
        ii=np.nonzero(Wg[:,k]>.004)[0]
        if len(ii): g=o.vertex_groups.new(name=n); [g.add([int(i)],float(Wg[i,k]),'REPLACE') for i in ii]
    o.parent=arm; m=o.modifiers.new('Armature','ARMATURE'); m.object=arm; m.show_viewport=m.show_render=False; np.savez(W_+'/hairline.npz',lx=LOW[0],ly=LOW[1],C=C,S=S); print('LOOK hair',len(V),'points, from',V.min(0).round(3),'to',V.max(0).round(3)); return o
