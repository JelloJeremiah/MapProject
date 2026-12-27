# pictures for the new parts: hair strokes, headband, iris, lashes, skin
import sys; sys.path.append('D:/ComfyUI-3D/opencv'); import cv2,numpy as np
W=sys.argv[1]; rg=np.random.default_rng(4); sv=lambda n,a:cv2.imwrite(f'{W}/{n}.png',np.clip(a,0,255).astype('uint8')[...,::-1] if a.shape[2]==3 else np.dstack([np.clip(a[...,2::-1],0,255),a[...,3]]).astype('uint8'))
def streaks(h,w,s,L): n=rg.normal(size=(h,w)); n=cv2.GaussianBlur(n,(0,0),sigmaX=s,sigmaY=L); return n/n.std()
# hair: strokes run along the lock (down the picture), dark at the tip
h=np.ones((512,256,3))*np.array((146,69,54.)); a=streaks(512,256,5,90); b=streaks(512,256,1.6,60); h*=(1+.10*a+.05*b)[...,None]; d=np.clip((streaks(512,256,3,50)-1.25)*1.3,0,1); h=h*(1-.55*d[...,None])+np.array((70,30,28.))*.55*d[...,None]
g=np.linspace(0,1,512)[:,None,None]; h*=1.05-.38*np.clip((g-.55)/.45,0,1)**1.5; sv('lock',h)
# headband: u goes round the head (0.5 = front, his left is u>.5), v up
H,Wd=256,2048; e=np.ones((H,Wd,3))*np.array((82,122,96.)); u=np.linspace(0,1,Wd)[None]; v=np.linspace(1,0,H)[:,None]
c=streaks(H,Wd,60,10); c2=streaks(H,Wd,14,5); e*=(1+.07*c+.05*c2)[...,None]
for _ in range(240):   # faint woven marks near the front
    x,y=int(rg.uniform(.36,.53)*Wd),int(rg.uniform(.2,.8)*H); cv2.ellipse(e,(x,y),(12,5),rg.uniform(-25,25),0,360,tuple(float(q) for q in np.array((58,102,76.))*rg.uniform(.95,1.15)),1,cv2.LINE_AA)
w=((u>.548+.012*np.sin(v*3.1))&(u<.80)).astype(float)*np.ones((H,1)); w=cv2.GaussianBlur(w,(0,0),1.2); cl=np.ones((H,Wd,3))*np.array((206,200,188.)); cl*=(1+.03*streaks(H,Wd,40,8)+.02*streaks(H,Wd,9,3))[...,None]
e=e*(1-w[...,None])+cl*w[...,None]
ink=np.zeros((H,Wd),np.float32); 
for x0 in(.549,.556,.574): cv2.polylines(ink,[np.array([[int((x0+.012*np.sin(q*3.1))*Wd),int((1-q)*H)] for q in np.linspace(0,1,40)])],False,1.,3 if x0<.55 else 2,cv2.LINE_AA)
for y0,y1 in((.30,.62),(.66,.40)): cv2.line(ink,(int(.578*Wd),int(y0*H)),(int(.80*Wd),int(y1*H)),.8,2,cv2.LINE_AA)
for q in(9,H-10): cv2.line(ink,(0,q),(Wd,q),.75,3,cv2.LINE_AA)
e=e*(1-.62*ink[...,None])+np.array((44,46,44.))*.62*ink[...,None]; e*=(1-.22*np.clip((np.abs(v-.5)-.36)/.14,0,1))[...,None]; sv('band',e)
# recolour the eye, lash and brow pictures that came with the face
for n in('iris','line','brow','skin','white','high','mouth'):
    p=cv2.imread(f'{W}/src_{n}.png',-1)
    if p is None: print('missing',n); continue
    al=p[...,3:] if p.shape[2]==4 else np.full((*p.shape[:2],1),255); r=p[...,2::-1].astype(float); L=r.mean(2,keepdims=True)/255
    if n=='high': al=np.clip(al.astype(float)*1.5,0,255); r[:]=255
    if n=='iris': r=np.clip(np.array((26,54,40.))*(1-L)**1.2+np.array((168,214,122.))*L**.9*1.05,0,255)
    if n=='iris':
        hh,ww=r.shape[:2]; yy,xx=np.mgrid[:hh,:ww]; m=al[...,0]>128
        for half in(slice(0,ww//2),slice(ww//2,ww)):
            ys,xs=np.where(m[:,half]); cx,cy=xs.mean()+(half.start or 0),(ys.min()+ys.max())/2; rx,ry=np.ptp(xs)/2,np.ptp(ys)/2; X=(xx-cx)/rx; Y=(yy-cy)/ry; sel=np.zeros((hh,ww)); sel[:,half]=1
            def put(k,c): r[:]=r*(1-(k*sel)[...,None])+np.array(c,float)*(k*sel)[...,None]
            put(np.clip((X*X+Y*Y-.80)*9,0,1)*.9,(24,42,34)); put(np.clip(.10-Y*.9,0,.62),(20,40,34)); put(np.clip((1-(X/.36)**2-(Y/.42)**2)*7,0,1),(14,24,22))
            put(np.clip((1-((X+.34)/.20)**2-((Y+.18)/.24)**2)*5,0,1),(252,252,246)); put(np.clip((1-((X-.36)/.09)**2-((Y-.42)/.11)**2)*4,0,1)*.8,(226,240,214))
    if n=='line': r=np.array((62,38,34.))+L*np.array((70,46,40.))
    if n=='brow': r=np.array((104,50,36.))+L*np.array((74,40,30.))
    if n=='skin': r=r*np.array((.968,.915,.865))
    sv(n,np.dstack([r,al.astype(float)]))
