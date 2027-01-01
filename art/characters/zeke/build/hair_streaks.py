"""Paints the hair's picture: base color, darker toward the neck, slanted light streaks in a broken band round the crown. Across: the way round the head. Up: height 1.58 to 1.92 m. Saves characters/zeke/hair.png:  python hair_streaks.py"""
import sys, os; sys.path.append('D:/ComfyUI-3D/opencv')
import cv2, numpy as np
OUT=sys.argv[1] if len(sys.argv)>1 else os.path.dirname(os.path.abspath(__file__))+'/../../../../characters/zeke/hair.png'
W,H=4096,2048; r=np.random.default_rng(8); z=1.92-.34*np.arange(H)/H; k=np.clip((z-1.64)/(1.755-1.64),0,1); k=k*k*(3-2*k); base=np.array((92,60,45.)); deep=np.array((62,37,31.)); im=np.repeat((deep+(base-deep)*k[:,None])[:,None],W,1)
def stroke(az,z0,ln,w,col):      # slender, pointed at both ends, leaning away from the parting on the way down
    s=1 if az>0 else -1; t=np.linspace(0,1,24); zz=z0-ln*t; aa=az+s*t*ln*260*np.interp(abs(az),[0,60,120,180],[1.5,.7,.35,0]); x=(aa/360+.5)*W; y=(1.92-zz)/.34*H; h=w/360*W/2*np.sin(np.pi*t**.8)**.8; p=np.concatenate([np.stack([x-h,y],1),np.stack([x+h,y],1)[::-1]]).round().astype(np.int32)
    for o in (-W,0,W): cv2.fillPoly(im,[p+(o,0)],col,cv2.LINE_AA)
light=(150,101,68.); 
for c,span,n in ((-47,24,15),(44,25,15),(-104,24,11),(102,24,11),(160,20,8),(-158,20,8)):
    for q in np.linspace(-1,1,n): a=c+q*span+r.uniform(-1,1); e=1-.65*abs(q)**1.5; stroke(a,1.836-.006*abs(q)+r.uniform(-.006,.006),e*r.uniform(.016,.040),r.uniform(1.0,2.5),light)
for _ in range(190): a=r.uniform(-180,180); stroke(a,r.uniform(1.70,1.86),r.uniform(.03,.06),r.uniform(.5,1.1),tuple(im[int((1.92-1.75)/.34*H),0]*.80))
# the strands use only the middle WIDE of the picture's width, and the game's sun brightens it, so it is kept darker
WIDE=.76; DARK=np.array((.66,.60,.76)); im=im[...,::-1].astype(np.uint8).astype(np.float32); cols=((np.arange(W)+.5)/W-.5)/WIDE+.5; im=im*DARK+(im.mean(2,keepdims=True)-im)*DARK*.12
cv2.imwrite(OUT,np.clip(im,0,255).astype(np.uint8)[:,np.floor((cols%1)*W).astype(int)]); print('LOOK painted')
