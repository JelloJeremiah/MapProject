# repaint the coat's back and stitch the scarf, on front and back photographs of the model
import sys; sys.path.append('D:/ComfyUI-3D/opencv'); import cv2,numpy as np
W=sys.argv[1]; rg=np.random.default_rng(7)
def load(a):
    i=cv2.imread(f'{W}/sheet_{a}_color.png',-1).astype(np.float32)/257; al=i[...,3]>200; c=i[...,2::-1].copy(); return c,al
def noise(h,w,sx,sy):
    f=max(1,int(min(sx,sy)//4)); q=cv2.GaussianBlur(rg.normal(size=(h//f+1,w//f+1)).astype(np.float32),(0,0),sigmaX=sx/f,sigmaY=sy/f); q=cv2.resize(q,(w,h),interpolation=cv2.INTER_CUBIC); return q/q.std()
def pink(c,al):
    r,g,b=c[...,0],c[...,1],c[...,2]; m=(al&(r-g>.20*r)&(b-g>-2)&(r>78)).astype(np.uint8); m[:440]=0; m[1700:]=0; m=cv2.morphologyEx(m,cv2.MORPH_CLOSE,np.ones((21,21),np.uint8))&al.astype(np.uint8); k,l,s,_=cv2.connectedComponentsWithStats(m)
    for i in range(1,k):
        if s[i,4]<3000: m[l==i]=0
    cs,_=cv2.findContours(m,cv2.RETR_EXTERNAL,cv2.CHAIN_APPROX_NONE); cv2.drawContours(m,cs,-1,1,-1); return cv2.morphologyEx(m,cv2.MORPH_OPEN,cv2.getStructuringElement(cv2.MORPH_ELLIPSE,(25,25)))
def stitch(c,m,tail):
    h,w=m.shape; d=cv2.GaussianBlur(cv2.distanceTransform(m,cv2.DIST_L2,5),(0,0),2); gy,gx=np.gradient(d); th=np.zeros((h,w),np.float32); tm=np.zeros((h,w),np.uint8); cv2.fillPoly(tm,[np.array(tail,np.int32)],1)
    ok=lambda x,y:(tm[y,x] or -gy[y,x]>.45)
    for lev,kind in((9,'line'),(29,'line'),(19,'vine')):
        cs,_=cv2.findContours((d>lev).astype(np.uint8),cv2.RETR_EXTERNAL,cv2.CHAIN_APPROX_NONE)
        for q in cs:
            q=q[:,0]; n=len(q)
            if n<120: continue
            if kind=='line':
                for i in range(0,n-7,10):
                    a,b=q[i],q[i+7]
                    if ok(*a) and ok(*b): cv2.line(th,tuple(map(int,a)),tuple(map(int,b)),1.,2,cv2.LINE_AA)
            else:
                P=[]; st=34
                for i in range(0,n-st,st):
                    a,b=q[i].astype(float),q[min(i+st,n-1)].astype(float)
                    if not(ok(*q[i]) and ok(*q[min(i+st,n-1)])): continue
                    t=b-a; L=np.hypot(*t)
                    if L<18: continue
                    t/=L; nn=np.array((-t[1],t[0])); s=1 if (i//st)%2 else -1; mid=(a+b)/2
                    cv2.polylines(th,[np.array([a+t*L*u+nn*s*5*np.sin(np.pi*u) for u in np.linspace(0,1,9)]).round().astype(np.int32)],False,1.,2,cv2.LINE_AA)
                    ang=np.degrees(np.arctan2(*(t+nn*s*-.9)[::-1])); cv2.ellipse(th,tuple(map(int,mid-nn*s*3)),(7,3),ang,0,360,1.,-1,cv2.LINE_AA)
    return th
def thread(c,th,m):
    th=th*(m>0); g=(1+.10*noise(*m.shape,1.2,1.2))[...,None]; sh=cv2.GaussianBlur(np.roll(th,(2,2),(0,1)),(0,0),1.5)[...,None]*(m>0)[...,None]; lum=(c.mean(2,keepdims=True)/150).clip(.55,1.15); c=c*(1-.35*sh); return c*(1-.9*th[...,None])+np.array((240,208,150.))*g*lum*.9*th[...,None]
def flower(th,x,y,r):
    for k in range(6): a=k*60; p=(x+r*.55*np.cos(np.radians(a)),y+r*.55*np.sin(np.radians(a))); cv2.ellipse(th,tuple(map(int,p)),(int(r*.42),int(r*.17)),a,0,360,1.,2,cv2.LINE_AA)
    cv2.circle(th,(int(x),int(y)),max(2,int(r*.13)),1.,-1,cv2.LINE_AA)
# ---- back
c,al=load(180); H,Wd=al.shape; F=lambda p:[(780+x*1.363,340+y*1.3636) for x,y in p]; pk=pink(c,al)
poly=F([(262,150),(480,150),(490,250),(522,420),(552,500),(612,640),(716,905),(640,934),(560,954),(470,965),(380,968),(290,965),(200,953),(125,932),(48,905),(150,640),(219,500),(221,330),(214,262),(236,205)])
m=np.zeros((H,Wd),np.uint8); cv2.fillPoly(m,[np.array(poly,np.int32)],1); m&=(al&(cv2.dilate(pk,np.ones((7,7),np.uint8))==0)).astype(np.uint8); blue=(c[...,2]-c[...,0]>14)&(c[...,2]>105); m[cv2.dilate(blue.astype(np.uint8),np.ones((9,9),np.uint8))>0]=0
m[:int(340+500*1.3636)][(c[:int(340+500*1.3636)].mean(2)>135)&(np.mgrid[:int(340+500*1.3636),:Wd][1]<780+262*1.363)&(np.mgrid[:int(340+500*1.3636),:Wd][0]<340+300*1.3636)]=0     # shoulder pads
base=np.array((74,61,55.)); wash=base*(1+.10*noise(H,Wd,46,70)+.05*noise(H,Wd,9,26)+.03*noise(H,Wd,2,6))[...,None]; warm=np.clip(noise(H,Wd,55,80)-.6,0,1)[...,None]; wash=wash*(1-.35*warm)+np.array((92,66,52.))*.35*warm
ink=np.zeros((H,Wd),np.float32); L=lambda p,t:cv2.polylines(ink,[np.array(F(p)).round().astype(np.int32)],False,1.,t,cv2.LINE_AA)
L([(380,160),(381,300),(380,452)],4); L([(228,262),(300,252),(380,250),(478,254)],3); L([(292,252),(300,350),(290,455)],3); L([(470,254),(462,350),(472,455)],3)
L([(380,498),(381,800)],4); L([(280,500),(245,700),(195,965)],3); L([(482,500),(520,700),(566,965)],3); L([(376,800),(352,985)],5); L([(384,800),(404,985)],5)
vent=np.zeros((H,Wd),np.uint8); cv2.fillPoly(vent,[np.array(F([(380,802),(354,985),(402,985)]),np.int32)],1); wash[vent>0]*=.62
x0,y0=F([(296,449)])[0]; x1,y1=F([(464,500)])[0]; strap=np.zeros((H,Wd),np.float32); cv2.rectangle(strap,(int(x0),int(y0)),(int(x1),int(y1)),1.,-1); strap=cv2.GaussianBlur(strap,(0,0),1); wash=wash*(1+.13*strap[...,None]); cv2.rectangle(ink,(int(x0),int(y0)),(int(x1),int(y1)),1.,4,cv2.LINE_AA); cv2.rectangle(ink,(int(x0)+9,int(y0)+9),(int(x1)-9,int(y1)-9),.45,1,cv2.LINE_AA)
wash=wash*(1-.62*ink[...,None])
for bx in(322,438): p=tuple(map(int,F([(bx,474)])[0])); cv2.circle(wash,p,13,(30,26,26),-1,cv2.LINE_AA); cv2.circle(wash,p,10,(178,166,146),-1,cv2.LINE_AA); cv2.circle(wash,(p[0]-3,p[1]-3),4,(222,212,194),-1,cv2.LINE_AA)
mm=cv2.GaussianBlur(m.astype(np.float32),(0,0),2.0)[...,None]; c=c*(1-mm)+wash*mm
bt=np.zeros((H,Wd),bool); bt[2150:2560]=True; bl=(bt&al&(c.mean(2)>92)).astype(np.uint8); bl=cv2.dilate(bl,np.ones((13,13),np.uint8)); c=cv2.inpaint(np.clip(c,0,255).astype(np.uint8),bl,9,cv2.INPAINT_TELEA).astype(np.float32) if bl.any() else c
tail=F([(476,60),(560,60),(620,400),(730,700),(560,700),(478,300)]); th=stitch(c,pk,tail); c=thread(c,th,pk); cv2.imwrite(W+'/PaintBack.png',np.clip(c,0,255).astype(np.uint8)[...,::-1])
# ---- front
c,al=load(0); G=lambda p:[(700+(x-780)*1.3333,340+y*1.3333) for x,y in p]; pk=pink(c,al); r,g,b=c[...,0],c[...,1],c[...,2]
sm=np.zeros((H,Wd),np.uint8); cv2.fillPoly(sm,[np.array(G([(1098,300),(1157,322),(1150,382),(1098,362)]),np.int32)],1); sm&=(c.mean(2)>66).astype(np.uint8)|(c[...,0]-c[...,2]>30).astype(np.uint8); sm=cv2.dilate(sm,np.ones((5,5),np.uint8)); s2=cv2.GaussianBlur(sm.astype(np.float32),(0,0),3)[...,None]; c=c*(1-s2)+np.array((62,52,48.))*(1+.05*noise(H,Wd,6,14))[...,None]*s2
ye=np.clip((np.minimum(c[...,0],c[...,1])-c[...,2]-22)/22,0,1)*(np.mgrid[:H,:Wd][0]>620)*(np.abs(np.mgrid[:H,:Wd][1]-1300)<420)*(np.mgrid[:H,:Wd][0]<1650); lu=c.mean(2,keepdims=True); c=c*(1-ye[...,None])+lu*1.08*np.array((1.03,1.,.95))*ye[...,None]
tail=G([(890,340),(1062,340),(1062,700),(890,700)]); th=stitch(c,pk,tail); c=thread(c,th,pk); cv2.imwrite(W+'/PaintFront.png',np.clip(c,0,255).astype(np.uint8)[...,::-1])
a,b=[cv2.imread(W+f'/Paint{q}.png') for q in('Back','Front')]; o=np.zeros((1100,1700,3),np.uint8); o[:,:763]=cv2.resize(a[340:1840,780:1820],(763,1100)); o[:720,780:1680]=cv2.resize(b[340:1300,700:1900],(900,720)); cv2.imwrite(W+'/ref.png',o)
