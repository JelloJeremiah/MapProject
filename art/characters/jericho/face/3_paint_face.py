# Paints Jericho's face picture (1 px = 0.00005 of his height; x=(u-1100)*5e-5, z=.41-v*5e-5) and his eye sheet
import sys; sys.path.append('D:/ComfyUI-3D/opencv')
import cv2,numpy as np
W=sys.argv[1]
def spline(P,n=40):
    P=np.array(P,float); Q=np.vstack([2*P[0]-P[1],P,2*P[-1]-P[-2]]); o=[]
    for i in range(1,len(Q)-2):
        t=np.linspace(0,1,n,endpoint=False)[:,None]; a,b,c,d=Q[i-1:i+3]
        o.append(.5*((2*b)+(c-a)*t+(2*a-5*b+4*c-d)*t*t+(3*b-a-3*c+d)*t**3))
    return np.vstack(o+[P[-1:]])
def mask(shape,poly,ss=3):
    m=np.zeros((shape[0]*ss,shape[1]*ss),'uint8'); cv2.fillPoly(m,[np.round((np.array(poly)+.5)*ss).astype(np.int32)],255); return cv2.resize(m,(shape[1],shape[0]),interpolation=cv2.INTER_AREA)/255.
def stroke(shape,P,w):
    c=spline(P); t=np.gradient(c,axis=0); t/=np.linalg.norm(t,axis=1)[:,None]+1e-9; n=np.c_[-t[:,1],t[:,0]]; r=np.interp(np.linspace(0,1,len(c)),np.linspace(0,1,len(w)),w)[:,None]/2
    return mask(shape,np.vstack([c+n*r,(c-n*r)[::-1]]))
def over(im,m,col,a=1.):
    m=(m*a)[...,None]; return im*(1-m)+np.array(col,float)*m
blur=lambda m,s:cv2.GaussianBlur(m.astype(np.float32),(0,0),s)
SKIN=(246,214,190); SHADE=(217,165,146); LINE=(112,58,52)
im=cv2.imread(W+'/flat.png')[...,::-1].astype(float); S=im.shape[:2]
R,G=im[...,0],im[...,1]; hair=((R-G)/(R+1)>.36).astype('uint8')
lockbox=np.zeros(S,'uint8'); lockbox[:380,420:1420]=1; lock=hair*lockbox
lock=cv2.morphologyEx(lock,cv2.MORPH_OPEN,np.ones((9,9),'uint8')); n,l,st,_=cv2.connectedComponentsWithStats(lock); lock=(l==1+np.argmax(st[1:,4])).astype(float)
lock=(blur(lock,6)>.5).astype(float); lock=blur(lock,1.2)
face=[(238,215),(300,185),(480,132),(590,102),(700,97),(900,85),(1310,80),(1350,79),(1500,92),(1700,132),(1850,186),(1905,222),(1915,300),(1905,420),(1885,560),(1855,655),(1822,765),(1800,860),(1778,915),(1730,1000),(1648,1118),(1490,1290),(1310,1410),(1178,1482),(1088,1496),(1005,1476),(905,1410),(700,1266),(540,1108),(440,955),(402,815),(357,725),(322,590),(300,500),(284,380),(275,262)]
fm=mask(S,face); skin=fm*(1-lock)
new=im.copy(); base=np.ones_like(im)*SKIN
# shadow cast by headband and fringe
sh=np.zeros(S); top=1-fm; top[200+300:]=0
solid=np.clip(lock+(1-mask(S,face))*(np.arange(S[0])[:,None]<330),0,1)
sh=np.maximum(np.roll(solid,46,0),np.roll(np.roll(solid,30,0),14,1)); sh[:46]=1; sh=blur(sh,3)*(np.arange(S[0])[:,None]<470)
base=base*(1-sh[...,None]*.85)+np.array(SHADE)*sh[...,None]*.85
# cheeks, jaw edge and nose
for cx in(560,1610): 
    yy,xx=np.mgrid[:S[0],:S[1]]; base=over(base,np.exp(-(((xx-cx)/170.)**2+((yy-720)/80.)**2)),(240,176,158),.2)
edge=1-np.clip(cv2.distanceTransform((fm>.5).astype('uint8'),cv2.DIST_L2,5)/46.,0,1); edge[:700]*=.35; base=over(base,blur(edge,5),SHADE,.55)
base=over(base,blur(mask(S,spline([(1048,742),(1090,762),(1138,744),(1158,772),(1098,792),(1040,770),(1048,742)])),2.5),SHADE,.95)
base=over(base,stroke(S,[(1062,752),(1092,763),(1128,752)],[2,9,2]),LINE,.75)
base=over(base,blur(mask(S,[(1052,470),(1072,470),(1070,690),(1040,735)]),7),SHADE,.45)
# mouth: a crooked, unimpressed half smile
base=over(base,stroke(S,[(882,1072),(980,1082),(1090,1080),(1210,1070),(1300,1044),(1332,1022)],[3,10,11,10,12,3]),LINE,.95)
base=over(base,stroke(S,[(1318,1000),(1342,1022),(1346,1050)],[2,7,2]),LINE,.55)
base=over(base,blur(stroke(S,[(1020,1152),(1095,1163),(1170,1150)],[2,14,2]),2),SHADE,.95)
# eyebrow over the good eye: low and level
base=over(base,stroke(S,[(1262,262),(1380,238),(1520,206),(1660,196),(1752,224)],[9,28,29,20,3]),(118,50,32),.96)
new=new*(1-skin[...,None])+base*skin[...,None]
cv2.imwrite(W+'/face.png',np.clip(new,0,255).astype('uint8')[...,::-1])
# --- eye sheet: four lids, 640x440 each, centre (315,235)
def eye(op):
    S=(440,640); c=np.array([315,235.]); f=lambda P:[tuple(np.array(p)+c) for p in P]
    U=np.array([(-218,42),(-165,-28),(-80,-82),(20,-98),(120,-84),(200,-38),(244,8)],float); D=np.array([(-218,42),(-165,66),(-80,90),(20,98),(120,84),(200,46),(244,8)],float)
    up=U*op+(D*[1,.8])*(1-op); up=[tuple(p) for p in up]
    rgb=np.ones((*S,3))*np.array(LINE); a=np.zeros(S); lid=mask(S,np.vstack([spline(f(up)),spline(f(D))[::-1]]))
    if op>.05:
        yy,xx=np.mgrid[:S[0],:S[1]]; X=xx-c[0]; Y=yy-c[1]
        e=np.ones((*S,3))*np.array((247,243,238)); ix,iy=2,-4
        d=((X-ix)/92.)**2+((Y-iy)/104.)**2; ring=np.clip((1-d)*22,0,1); e=over(e,ring,(24,62,44))
        t=np.clip((Y-iy+85)/175,0,1)[...,None]; g=np.array((44,94,60))*(1-t)+np.array((158,204,112))*t
        inn=np.clip((1-((X-ix)/77.)**2-((Y-iy)/89.)**2)*18,0,1)[...,None]; e=e*(1-inn)+g*inn
        rr=np.clip(1-np.abs(np.sqrt(d)-.60)*14,0,1); e=over(e,rr*(inn[...,0]),(26,80,54),.45)
        e=over(e,np.clip((1-((X-ix)/32.)**2-((Y-iy)/42.)**2)*9,0,1),(14,30,26))
        b=np.roll(1-lid,34,0); b[:34]=1; e=e*(1-.36*blur(b,3)[...,None]*np.array((1,.95,.75)))
        e=over(e,np.clip((1-((X+30)/23.)**2-((Y+38)/27.)**2)*6,0,1),(255,255,255)); e=over(e,np.clip((1-((X-36)/11.)**2-((Y-44)/12.)**2)*4,0,1),(236,255,226),.9)
        rgb=e; a=lid.copy()
    def ink(m,col,k=1.):
        nonlocal rgb,a
        m=m*k; na=m+a*(1-m); rgb=(np.array(col,float)*m[...,None]+rgb*(a*(1-m))[...,None])/np.maximum(na,1e-6)[...,None]; a=na
    tx,ty=up[-1]; ink(stroke(S,f(up[:-1]+[(tx-8,ty-4),(tx+34,ty+(-14 if op>.5 else 4))]),[7,17,28,33,35,33,20,2]),(38,20,24))
    if op>.5: k=(1-op)*80; ink(stroke(S,f([(150,-72+k),(205,-52+k*.8),(256,-50+k*.6)]),[8,16,2]),(38,20,24))
    if op>.05: ink(stroke(S,f([(-20,99),(70,97),(150,73),(214,34)]),[2,7,10,8]),(86,42,40),.9)
    q=np.array([(-120,-116),(-20,-134),(90,-126),(180,-92)],float); q[:,1]+=(1-op)*52; ink(stroke(S,f(q),[2,7,7,2]),(150,88,76),.8)
    ink(stroke(S,f([(-90,128),(0,137),(90,127)]),[2,6,2]),(196,138,122),.7)
    rgb=np.where((a>.004)[...,None],rgb,(38,20,24)); return np.dstack([rgb[...,::-1],a*255])
F=[eye(v) for v in(.78,.5,.25,0)]; sheet=np.vstack([np.hstack(F[:2]),np.hstack(F[2:])]); cv2.imwrite(W+'/eye.png',np.clip(sheet,0,255).astype('uint8'))
# quick flat look
p=np.clip(new,0,255); e=F[0]; y0,x0=int((.41-.3915)/5e-5)-235,int(1100+.0207/5e-5)-315; al=e[...,3:]/255; p[y0:y0+440,x0:x0+640]=p[y0:y0+440,x0:x0+640]*(1-al)+e[...,2::-1]*al
sk=np.hstack([np.ones((880,1280,3))*SKIN]); sk=sk*(1-sheet[...,3:]/255)+sheet[...,2::-1]*sheet[...,3:]/255
cv2.imwrite(W+'/look.jpg',np.hstack([cv2.resize(p,(1100,850),interpolation=cv2.INTER_AREA),cv2.resize(sk,(1236,850),interpolation=cv2.INTER_AREA)])[...,::-1])
# skin ramp: left is hair, right is skin; the upper part is skin in shadow
x=np.linspace(0,1,512)[None,:,None]; y=np.linspace(1,0,512)[:,None,None]; st=lambda v,w:np.clip((v-.5)/w+.5,0,1)
sk=np.array((246,214,190.))*(1-st(y,.03))+np.array((222,172,152.))*st(y,.03); ramp=np.array((150,66,52.))*(1-st(x,.05))+sk*st(x,.05); cv2.imwrite(W+'/ramp.png',ramp.round().astype('uint8')[...,::-1])
