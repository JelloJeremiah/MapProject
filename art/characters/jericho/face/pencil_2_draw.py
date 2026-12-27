# watercolour and pencil: python pencil.py prefix out
import sys; sys.path.append('D:/ComfyUI-3D/opencv'); import cv2,numpy as np
p,out=sys.argv[1:3]; rd=lambda n:cv2.imread(f'{p}_{n}.png',-1).astype(np.float32)/65535
C,Lm,N,Z=(rd(n) for n in('color','light','normal','depth')); h,w=C.shape[:2]; A=C[...,3:]; rg=np.random.default_rng(1)
col=C[...,:3]; L=Lm[...,1]; z=np.where(A[...,0]>.5,Z[...,0],1.0); n=N[...,:3]*np.where(A>.5,1,0)
def noise(s,sy=None): q=cv2.GaussianBlur(rg.normal(size=(h,w)).astype(np.float32),(0,0),sigmaX=s,sigmaY=sy or s); return q/q.std()
yy,xx=np.mgrid[:h,:w].astype(np.float32); wob=lambda a,b:(noise(b)*a)
def warp(I,dx,dy): return cv2.remap(I.astype(np.float32),xx+dx,yy+dy,cv2.INTER_LINEAR,borderMode=cv2.BORDER_REPLICATE)
lum=lambda c:c@np.array((.114,.587,.299),np.float32)
# muted washes on paper
c=cv2.bilateralFilter(col,9,.07,5); g=lum(c)[...,None]; c=g+(c-g)*.86; paper=np.array((.86,.915,.94),np.float32)
c=c*(1+.022*noise(26)[...,None]+.012*noise(3)[...,None])*.94+paper*.06
# light: one wash edge, slightly ragged
Ls=warp(cv2.GaussianBlur(L,(0,0),2.0),wob(1.6,16),wob(1.6,16)); lit=np.clip((Ls-.40+.010*noise(9))/.05,0,1); deep=1-np.clip((Ls-.03)/.08,0,1)
warm=np.clip((c[...,2:]-c[...,:1]-.12)*6,0,1)*np.clip((g-.62)*8,0,1); shade=(c*np.array((.80,.70,.70),np.float32)+np.array((.035,.012,.012),np.float32))*(1-warm)+c*np.array((.74,.75,.89),np.float32)*warm; c2=shade+(c-shade)*lit[...,None]
# pencil hatching in the shade
def hatch(ang,sp,wd):
    a=np.deg2rad(ang); u=xx*np.cos(a)+yy*np.sin(a)+noise(38)*3.2; v=-xx*np.sin(a)+yy*np.cos(a); q=np.abs((u/sp)%1-.5)*2; k=np.floor(u/sp); jit=np.sin(k*12.9898)*43758.5453; jit-=np.floor(jit)
    seg=np.clip((np.sin(v/ (46+26*jit)+jit*40)+.72)*2.2,0,1); return np.clip((q-(1-wd*(.65+.6*jit)))/.16,0,1)*seg
grain=np.clip(.80+.30*noise(1.1),0,1); sh=(1-lit); S=max(1,h/1400)
hk=hatch(38,7.5*S,.34)*sh*.50+hatch(-22,8.5*S,.30)*sh*deep*.34; ink=np.array((.20,.17,.24),np.float32); dark=c2*.42+ink*.12
c2=c2*(1-(hk*grain)[...,None])+dark*(hk*grain)[...,None]
# loose pencil lines from distance, direction and colour
def lines(sh_):
    dx,dy=wob(1.5,11)+sh_,wob(1.5,11)-sh_; zz=warp(z,dx,dy); nn=warp(n,dx,dy); cc=warp(cv2.GaussianBlur(lum(col)*A[...,0],(0,0),1.6),dx,dy); K=np.ones((3,3),np.uint8)
    rng=lambda I:cv2.dilate(I,K)-cv2.erode(I,K)
    e=np.clip((rng(zz)-.0042)/.006,0,1); nn=cv2.GaussianBlur(nn,(0,0),1.3); e2=np.clip((np.linalg.norm(rng(nn),axis=2)-.30)/.35,0,1)*.65; e3=np.clip((rng(cc)-.075)/.09,0,1)*.45
    return np.maximum(np.maximum(e,e2),e3)
l1=lines(0); l2=lines(1.6)*np.clip(noise(30)*.8,0,1)*.6; sil=cv2.dilate(l1*(l1>.95),np.ones((2,2),np.uint8)); E=cv2.GaussianBlur(np.maximum(np.maximum(l1,l2),sil*.9),(0,0),.75); E=np.clip(E*(.86+.16*noise(18))*grain,0,1)[...,None]
al=np.maximum(A,E); bg=paper*(1+.012*noise(1.2)[...,None]+.014*noise(60)[...,None]); res=bg*(1-A)+c2*A; res=res*(1-E*.86)+ink*E*.86
res=np.clip(res*(1+.012*noise(1.0)[...,None]),0,1); cv2.imwrite(out,(res*255).astype('uint8'))
