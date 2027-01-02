"""Otto's hair: thick chestnut waves from a parting over his left eye. shape.py runs it in Blender, after the clothes; rehair.py runs it alone.
It GROWS OUT OF THE SCALP, in this order (the owner rejected hair that hovered over the head three times):
1. grown(): a solid body of hair on the real skin. It is nothing at the hairline and at the parting and thickens away from them (THICK). This is where the volume comes from, never from air.
2. strand(): every lock is a broad blade with a sharp ridge through a few points. It starts in the parting, rises, and falls in waves.
   The front was traced live in Blender from the owner's front picture: t(x, y, h) is a point of that picture (1200 x 1684) and how many centimetres it stands off the head.
   To move a lock, move its points. fall() makes the locks of the crown, sides and back from places on the head (az, phi): az = way round (0 front, 90 his left), phi = degrees down from the crown.
3. hair_air.py in the character kit measures the finished head and says FLOATS if anybody could see air under the hair, also from below.
Earlier ways (sheets, HairDeck's locks) are in Git, commits 7b8ea8d and 985f948. The color is hair_paint.py: every lock has a strip of that picture to itself."""
import bpy, os, math, numpy as np
from mathutils import Vector as Vec
from mathutils.kdtree import KDTree as Kd
from mathutils.bvhtree import BVHTree
C = np.array((0, .045, 1.738)); S = np.array((.080, .106, .112)); rng = np.random.default_rng(11); unit = lambda a: a / np.maximum(np.linalg.norm(a, axis=-1, keepdims=True), 1e-9); STRIPS = 8
LONG = 1.14      # how far everything below the temples hangs down
THICK = ([0, 45, 75, 110, 180], [.0135, .0120, .0075, .0090, .0115])      # how thick the body of hair is when it is full grown, by the way round the head: front, temples, sides, back. In metres
GROWS = 15.      # within how many degrees from the hairline it gets there
side = lambda az: abs((az + 180) % 360 - 180)
def plain_head():      # the finished head of the base: face, closed skull and neck
    before = set(bpy.data.objects); bpy.ops.import_scene.gltf(filepath=GAME + '/characters/base_man/body.glb'); new = [o for o in bpy.data.objects if o not in before]; P, N, T, F = [], [], [], []
    for o in new:
        if o.type != 'MESH' or not o.name.startswith(('Face', 'Skull', 'Skin')): continue
        v = np.array([p.co for p in o.data.vertices]); n = np.array([p.normal for p in o.data.vertices]); k = v[:, 1] > .02 if o.name.startswith('Skull') else v[:, 2] > 1.53 if o.name.startswith('Skin') else np.ones(len(v), bool); P.append(v[k]); N.append(n[k]); F += [tuple(int(i) + sum(map(len, T)) for i in p.vertices) for p in o.data.polygons]; T.append(v)
    for o in new: bpy.data.objects.remove(o)
    return np.concatenate(P), np.concatenate(N), BVHTree.FromPolygons([tuple(p) for p in np.concatenate(T)], F)
V0, N0, TREE = plain_head(); _kd = Kd(len(V0)); [_kd.insert(Vec(p), i) for i, p in enumerate(V0)]; _kd.balance()
def clear(P, gap):      # never inside the skin
    for _ in range(3):
        h = [_kd.find(Vec(p)) for p in P]; d = np.array([q[2] for q in h]); i = np.array([q[1] for q in h]); s = ((P - V0[i]) * N0[i]).sum(1); k = (d < .03) & (s < gap); P = P + N0[i] * np.where(k, gap - s, 0)[:, None]
    return P
CR = math.radians(3); K_, E1, E2 = np.array((0, math.sin(CR), math.cos(CR))), np.array((1., 0, 0)), np.array((0, -math.cos(CR), math.sin(CR)))
def _radius():      # how much wider or narrower than the egg S the real head is, every 5 degrees; ears and face are smoothed away
    A_, H_ = np.arange(-180, 181, 5), np.arange(0, 96, 5); R = np.ones((len(H_), len(A_)))
    for i, h in enumerate(H_):
        for j, a in enumerate(A_):
            q, b = math.radians(h), math.radians(a); e = (K_ * math.cos(q) + (E1 * math.sin(b) + E2 * math.cos(b)) * math.sin(q)) * S; d = unit(e); hit = TREE.ray_cast(Vec(C + d * .4), Vec(-d))[0]
            if hit is not None: R[i, j] = np.clip(np.linalg.norm(np.array(hit) - C) / np.linalg.norm(e), .93, 1.13)
    for _ in range(3): R[1:-1] = .25 * R[:-2] + .5 * R[1:-1] + .25 * R[2:]; w = R[:, :-1]; w = .25 * np.roll(w, 1, 1) + .5 * w + .25 * np.roll(w, -1, 1); R = np.hstack([w, w[:, :1]])
    return A_, H_, R
_A, _H, RADIUS = _radius()
def wide(az, phi):
    a = ((az + 180) % 360) / 5; h = min(max(phi, 0), 95) / 5; i, j = min(int(h), len(_H) - 2), min(int(a), len(_A) - 2); u, v = h - i, a - j; R = RADIUS; return (R[i, j] * (1 - v) + R[i, j + 1] * v) * (1 - u) + (R[i + 1, j] * (1 - v) + R[i + 1, j + 1] * v) * u
def place(az, phi):      # a place on the head; below its widest line the hair hangs instead of following the skull inward
    a = math.radians(az); q = math.radians(phi); d = lambda q: K_ * math.cos(q) + (E1 * math.sin(a) + E2 * math.cos(a)) * math.sin(q); e = d(q); drop = 0.
    if e[2] < 0 and q > .5:
        lo, hi = 0., q
        for _ in range(24):
            mid = (lo + hi) / 2
            if d(mid)[2] > 0: lo = mid
            else: hi = mid
        s = q - lo; e = d(lo) * math.cos(min(s, 1.1) * float(np.interp(side(az), [0, 60, 100, 140], [.12, .27, .50, .80]))); drop = s * .106
    n = unit(e / S); return C + S * e * wide(az, phi) - np.array((0, 0, drop)), n
hang = lambda phi: phi if phi < 62 else 62 + (phi - 62) * LONG
def curve(q, n):
    q = np.asarray(q, float); L = np.r_[0, np.cumsum(np.linalg.norm(np.diff(q, axis=0), axis=1))]; at = np.interp(np.linspace(0, L[-1], n), L, np.arange(len(q))); i = np.clip(at.astype(int), 0, len(q) - 2); u = (at - i)[:, None]; e = np.vstack([2 * q[0] - q[1], q, 2 * q[-1] - q[-2]]); a, b, c, d = e[i], e[i + 1], e[i + 2], e[i + 3]; return .5 * (2 * b + (c - a) * u + (2 * a - 5 * b + 4 * c - d) * u ** 2 + (3 * b - a - 3 * c + d) * u ** 3)
LOW = ([0, 10, 25, 42, 58, 68, 78, 90, 104, 120, 180], [80, 80, 81, 85, 93, 112, 98, 92, 112, 129, 136]); low = lambda s: float(np.interp(s, *LOW))      # the hairline. In front it is about 4 cm above the brows, 2 lower than the head's own: these heads have tall foreheads, and every game in this style brings the hair down over them
P_ = 9      # the parting, a little to his left
ease = lambda a, b, x: (lambda q: q * q * (3 - 2 * q))(np.clip((np.asarray(x, float) - a) / (b - a), 0, 1))
def grown(az, phi):      # how thick the body of hair is here: nothing at the hairline, little at the parting
    s = low(side(az)) - phi; d = math.radians(side(az - P_)) * math.sin(math.radians(min(phi, 90))) * .10; part = .80 * math.exp(-(d / .0065) ** 2) * float(ease(8, 20, phi)) * (side(az - P_) < 90)
    return float(np.interp(side(az), *THICK)) * float(ease(-1, GROWS, s)) ** .8 * (1 - part)
def skin(p, n, far=.022, turned=.35):      # the real skin nearest to a place, and its way out
    h = TREE.find_nearest(Vec(p), far)
    if h[0] is None: return p, n
    m = np.array(h[1]); m = m if m @ n > 0 else -m; return (np.array(h[0]), unit(m + n)) if m @ n > turned else (p, n)
def past_ears(P):      # over an ear or behind it, never through it
    P = P.copy(); near = (P[:, 1] > .020) & (P[:, 1] < .092) & (P[:, 2] > 1.655) & (P[:, 2] < 1.742) & (np.abs(P[:, 0]) > .060); behind = near & (P[:, 1] > .058); before = near & ~behind
    P[behind, 1] = .094; P[before, 0] = np.sign(P[before, 0]) * np.maximum(np.abs(P[before, 0]), .106); return P
parts, SHADES = [], []
PX = 3807.      # points of the front picture in one metre: its eyes, chin and hairline lie exactly on his
def egg_y(x,z,h):      # the front of the head, h metres larger all round
    zz=max(z-C[2],0)/(S[2]+h); q=1-(x/(S[0]+h))**2-zz**2; return C[1]-(S[1]+h)*math.sqrt(max(q,0))
def traced(px,py,h,back=None):      # a point of the front picture, h centimetres off the head. back: where the picture cannot tell, how far back (metres, + is behind the ear line)
    x,z=(px-598)/PX,1.705-(py-755)/PX; h*=.01; y=egg_y(x,z,h) if back is None else back; return np.array((x,y,z))
def around(az,phi,h): p,n=place(az,phi); return p+n*h*.01
def strand(ctrl,width,deep=.1,ridge=.30,root=.55,full=.40,tip=.75,n=52,m=12,gap=.003,keel=.012,smooth=2,flat=False):
    """A blade with a sharp ridge through these points. width in cm."""
    X=curve(np.array(ctrl,float),n)
    for _ in range(smooth): X[1:-1]=.25*X[:-2]+.5*X[1:-1]+.25*X[2:]
    f=np.linspace(0,1,n); D=clear(X,gap*np.clip(f*7,0,1)+.0002)-X
    for _ in range(8): D[1:-1]=.25*D[:-2]+.5*D[1:-1]+.25*D[2:]
    X=X+D; d=(X-C)*(1,1,1); d[:,2]=np.maximum(d[:,2],0); O=unit(d/S**2); T=unit(np.gradient(X,axis=0)); N_=[unit(O[0]-(O[0]@T[0])*T[0])]
    for i in range(1,n): v=N_[-1]-(N_[-1]@T[i])*T[i]; g=O[i]-(O[i]@T[i])*T[i]; N_.append(unit(unit(v)+.5*g*min(1,2*np.linalg.norm(g))))
    O=np.array(N_); W=np.cross(T,O); w=width*.01*np.where(f<full,root+(1-root)*ease(0,full,f),np.clip((1-f)/(1-full),0,1)**tip)
    bend=np.linalg.norm(np.gradient(T,axis=0),axis=1)/np.maximum(np.linalg.norm(np.gradient(X,axis=0),axis=1),1e-6); w=np.minimum(w,1.7/np.maximum(bend,1)); w=np.maximum(np.convolve(np.pad(w,2,'edge'),np.ones(5)/5,'valid')*np.clip((1-f)*5,0,1)**.8,.0002)
    a=2*np.pi*np.arange(m+1)/m; s=np.sign(np.sin(a))*(1-np.abs(np.cos(a)))**.85; up=np.where(s>0,s,.30*s); dn=np.where(s<0,-s,0); far=np.array([(lambda h:0 if h[0] is None else h[3])(TREE.find_nearest(Vec(p),.06)) for p in X])
    az=np.degrees(np.arctan2(d[:,0],d@E2)); ph=np.degrees(np.arccos(np.clip(unit((X-C)/S)@K_,-1,1))); inn=np.array([low(side(q)) for q in az])-ph; k=np.clip(far-.002,0,keel)*ease(-2,5,inn)*(1-ease(.50,.72,f))
    P=X[:,None]+W[:,None]*(np.cos(a)[None,:,None]*(w/2)[:,None,None])+O[:,None]*(up[None]*np.minimum(w*ridge,.0085)[:,None]-dn[None]*k[:,None]-(np.cos(a)**2)[None]*(w*.10)[:,None])[...,None]; c=m+1
    SHADES.append(np.repeat(np.full(n,deep)+.5*(1-ease(0,.26,f))*(1-deep),c)); u=np.where(np.sin(a)>-1e-6,.06+.80*(1-(np.cos(a)+1)/2),.95); u[-1]=.06
    parts.append((P.reshape(-1,3),np.array([t for i in range(n-1) for j in range(m) for t in ((i*c+j,i*c+j+1,(i+1)*c+j+1),(i*c+j,(i+1)*c+j+1,(i+1)*c+j))]),np.stack([np.tile(((STRIPS if deep>.8 else len(parts)%STRIPS)+u)/(STRIPS+1),n),np.repeat(f,c)],1),0.,X[-1]))
def shell(n=34, m=120):      # the body of hair itself, from the skin outward
    P, N, U, G = [], [], [], []
    for i in range(n):
        for j in range(m + 1):
            az = 360 * j / m - 180; f = i / (n - 1); ph = 1 + (low(side(az)) + 1.5 - 1) * f; p, o = skin(*place(az, ph), *((.045, -.2) if f > .82 and side(az) > 105 else (.022, .35))); P.append(p); N.append(o); G.append(grown(az, ph) - .0006 * ease(.93, 1, f)); U.append(((STRIPS + .1 + .8 * ((j * .125) % 1)) / (STRIPS + 1), f))
    P, N, G = np.array(P).reshape(n, m + 1, 3), np.array(N).reshape(n, m + 1, 3), np.array(G).reshape(n, m + 1)
    for _ in range(3):
        for A in (P, N):
            A[1:-1] = .25 * A[:-2] + .5 * A[1:-1] + .25 * A[2:]; w = A[:-1, :-1]; A[:-1, :-1] = .25 * np.roll(w, 1, 1) + .5 * w + .25 * np.roll(w, -1, 1); A[:, -1] = A[:, 0]
    for j in range(m + 1):      # its edge lies on the skin all the way round, or one sees in under it
        h = TREE.find_nearest(Vec(P[-1, j]), .05); P[-1, j] = np.array(h[0]) if h[0] is not None else P[-1, j]
    P = (P + unit(N) * G[..., None]).reshape(-1, 3); inner = np.repeat(np.arange(n) < n - 2, m + 1); P[inner] = clear(P[inner], .0006)
    SHADES.append(np.full(len(P), .55)); parts.append((P, np.array([t for i in range(n - 1) for j in range(m) for a, b, c, d in ((i * (m + 1) + j, i * (m + 1) + j + 1, (i + 1) * (m + 1) + j + 1, (i + 1) * (m + 1) + j),) for t in ((a, b, c), (a, c, d))]), np.array(U), .55, C))
shell()
def panel(inner,outer,deep=.1,corner=2,n=60,m=12,ridge=.16):
    """A folded piece of hair between two edges, for where hair turns at an angle: curves are drawn on each side of the corner, so the corner of the inner edge stays sharp; the outer edge is round. corner=0: no corner."""
    def line(q):
        q=np.array(q,float); L=np.r_[0,np.cumsum(np.linalg.norm(np.diff(q,axis=0),axis=1))]; a=max(6,int(round(n*L[corner]/L[-1]))) if corner else n//4
        if not corner: return curve(q,n),a
        return np.vstack([curve(q[:corner+1],a),curve(q[corner:],n-a+1)[1:]]),a
    A,a_=line(inner); q=np.array(outer,float); Lz=np.r_[0,np.cumsum(np.linalg.norm(np.diff(q,axis=0),axis=1))]; Z=curve(q,241)[np.rint(np.r_[np.linspace(0,Lz[corner]/Lz[-1],a_),np.linspace(Lz[corner]/Lz[-1],1,n-a_+1)[1:]]*240).astype(int)] if corner else curve(q,n); A,Z=clear(A,.0012),clear(Z,.0012); mid=(A+Z)/2; d=mid-C; d[:,2]=np.maximum(d[:,2],0); O=unit(d/S**2); half=(A-Z)/2; f=np.linspace(0,1,n); wide_=np.linalg.norm(half,axis=1)*2
    a=2*np.pi*np.arange(m+1)/m; s=np.sign(np.sin(a))*(1-np.abs(np.cos(a)))**.85; up=np.where(s>0,s,.35*s); P=mid[:,None]+half[:,None]*np.cos(a)[None,:,None]+O[:,None]*(up[None]*np.minimum(wide_*ridge+.0006,.0065)[:,None])[...,None]; c=m+1
    # Brown down to the point of the V, or it is lost against the dark roots.
    SHADES.append(np.repeat(np.full(n,deep)+max(0,.42-deep)*(1-ease(.01,.09,f)),c)); u=np.where(np.sin(a)>-1e-6,.06+.80*(1-(np.cos(a)+1)/2),.95); u[-1]=.06
    parts.append((P.reshape(-1,3),np.array([t for i in range(n-1) for j in range(m) for t in ((i*c+j,i*c+j+1,(i+1)*c+j+1),(i*c+j,(i+1)*c+j+1,(i+1)*c+j))]),np.stack([np.tile((len(parts)%STRIPS+u)/(STRIPS+1),n),np.repeat(.24+.76*f,c)],1),0.,mid[-1]))      # .24: past the dark roots of the picture
# ======== the front, traced from the front picture, point by point ========
t=traced
# front locks in order from below to above: the outer ones first, the edge of each sheet last. (points of the picture, height in cm), width in cm, how dark
# ---- his right (left in the picture)
strand([t(584,262,.9),t(520,222,1.9),t(425,222,2.1),t(320,300,2.2),t(262,400,2.2,.030),t(246,490,2.0,.040),t(228,560,1.9,.046),t(246,640,1.7,.042),t(228,700,1.7,.046)],3.9,.10,ridge=.20,root=.35)
strand([t(586,295,.9),t(530,262,2.0),t(450,262,2.4),t(355,330,2.4),t(300,420,2.2),t(272,520,1.9,.012),t(286,610,1.6,.008),t(258,675,1.6,.016),t(276,742,1.6,.012)],4.2,.28,ridge=.20,root=.35)
strand([t(587,330,.9),t(545,296,2.1),t(478,300,2.6),t(395,360,2.5),t(345,450,2.1),t(316,550,1.7),t(326,640,1.4),t(340,690,1.2),t(308,726,1.2)],4.2,.05,ridge=.20,root=.35)
strand([t(425,440,1.3),t(398,520,1.3),t(386,590,1.25),t(400,655,1.1),t(360,715,1.0),t(342,770,1.0),t(366,825,.9),t(407,846,.9)],1.9,.20,ridge=.28,root=.05)
# ---- his left (right in the picture)
strand([t(594,262,.9),t(670,214,2.0),t(770,222,2.2),t(868,300,2.3),t(935,410,2.3,.030),t(950,500,2.1,.040),t(972,590,2.0,.044),t(964,665,1.9,.040),t(926,708,1.8,.036)],3.9,.20,ridge=.20,root=.35)
strand([t(594,298,.9),t(660,250,2.1),t(748,262,2.5),t(848,330,2.5),t(905,440,2.3),t(910,540,2.0,.010),t(888,620,1.8,.006),t(914,690,1.7,.010),t(958,744,1.7,.014)],4.3,.05,ridge=.20,root=.35)
strand([t(594,335,.9),t(645,292,2.2),t(722,298,2.7),t(806,375,2.7),t(847,480,2.3),t(834,580,1.9),t(862,650,1.6),t(918,705,1.5),t(968,728,1.5)],4.3,.25,ridge=.20,root=.35)
strand([t(800,430,.5),t(796,530,.6),t(776,640,1.15),t(836,722,1.3),t(882,798,1.2),t(868,862,1.1),t(826,896,1.0),t(838,936,1.0),t(877,942,1.1)],2.7,.10,full=.5,ridge=.24,root=.05)
# ---- the M: the two sides meet in a V just above the hairline, rise at an angle to a corner and fold down from there. (inner edge, outer edge), point against point
panel([t(590,452,1.0),t(560,392,1.9),t(528,352,2.6),t(462,392,2.5),t(410,478,2.0),t(385,565,1.5),t(394,640,1.2),t(404,692,1.0),t(374,728,.9)],[t(588,372,.9),t(545,318,1.9),t(492,290,2.5),t(405,335,2.5),t(345,440,2.1),t(326,550,1.6),t(345,636,1.3),t(366,692,1.1),t(372,729,.9)],.20,corner=0)
panel([t(592,512,.7),t(560,470,1.5),t(522,426,2.5),t(486,484,1.7),t(458,552,1.1),t(452,612,.9),t(456,668,.8),t(410,708,.8)],[t(590,440,1.1),t(556,388,2.0),t(520,346,2.8),t(440,410,2.4),t(400,510,1.7),t(396,602,1.2),t(420,664,1.0),t(408,709,.8)],.0,corner=2)
strand([t(486,455,1.5),t(474,500,1.2),t(461,550,.95),t(464,612,.8),t(492,672,.7),t(482,724,.6)],1.05,.12,tip=1.,root=.05)
panel([t(594,452,1.0),t(624,384,2.0),t(660,338,2.7),t(736,402,2.6),t(762,500,2.0),t(732,590,1.4),t(742,655,1.2),t(800,703,1.1),t(874,690,1.2)],[t(596,372,.9),t(636,310,2.0),t(690,282,2.6),t(794,352,2.6),t(832,470,2.2),t(800,585,1.6),t(798,640,1.4),t(828,684,1.2),t(875,688,1.2)],.05,corner=0)
panel([t(592,512,.7),t(622,462,1.6),t(655,406,2.6),t(684,470,1.9),t(686,545,1.2),t(654,610,.9),t(668,655,.7),t(728,690,.6),t(754,730,.6)],[t(594,440,1.1),t(626,376,2.1),t(664,330,2.9),t(734,420,2.5),t(744,530,1.7),t(706,612,1.1),t(716,650,.9),t(750,682,.7),t(756,729,.6)],.14,corner=2)
# ---- the dark roots between the M and the hairline, with the small point of hair in the middle
for k,x in enumerate((462,484,506,528,549,569,586,600,616,636,656,676,696,712)): strand([t(x,536+4*(k%2)+9*(abs(x-592)<22),.05),t(x+(592-x)*.16,512,.35),t(x+(592-x)*.34,480,.6),t(x+(592-x)*.5,440,.8)],1.25,.92,root=.7,full=.3,ridge=.12,gap=.0006,keel=.02)
# ---- the tufts on the crown, as in the picture
for pts,w,d in (([(588,300,.8),(562,236,1.3),(522,198,1.5),(486,200,1.4),(446,228,1.2)],2.0,.15),([(590,290,.8),(588,226,1.4),(612,186,1.8),(650,182,1.8),(682,202,1.5),(692,232,1.3)],1.7,.0),([(590,300,.8),(575,234,1.4),(560,200,1.7),(535,192,1.6),(500,210,1.3)],1.6,.3),([(592,285,.8),(640,222,1.4),(700,204,1.6),(762,214,1.6),(798,248,1.4)],1.9,.1)): strand([t(*q) for q in pts],w,d,ridge=.26,root=.4)
# ======== crown, sides and back, after the three-quarter picture ========
def fall(way,width,deep,phase,amp=.75,turns=1.9,flick=(.9,1.0,.5),h=1.7,**k):
    """A lock from the crown down, waving from side to side and in and out. way: (az, phi); flick: the tip, sideways, outward and up, in cm"""
    q=curve(np.array([(*v,0) for v in way],float),14); f=np.linspace(0,1,14); P=[]
    for i in range(14):
        p,n=place(q[i,0],hang(q[i,1])); s=np.cross(n,(0,0,1.)); s=unit(s) if np.linalg.norm(s)>.05 else np.array((1.,0,0)); g=min(f[i]/.35,1); z=2*math.pi*(turns*f[i]+phase); e=max(0,(f[i]-.72)/.28)**1.6
        P.append(p+n*.01*(.5+(h-.5)*min(f[i]/.25,1)-.5*f[i]+.28*g*math.cos(z)+flick[1]*e)+s*.01*(amp*g*math.sin(z)+flick[0]*e)+np.array((0,0,.01*flick[2]*e)))
    strand(P,width,deep,root=.4,**k)
r=lambda k:(k*.618)%1
# ---- the neck: short locks, curling out
for k,a in enumerate(range(112,252,13)): fall([(a,86),(a+2,106),(a+1,122),(a+(5 if k%2 else -4),135+9*r(k))],2.4,.35*(k%2),.1+.06*k,amp=.45,turns=1.4,flick=((.8 if k%2 else -.7),.8,.3),h=.8,ridge=.24)
# ---- the middle of the back
for k,a in enumerate(range(104,262,17)): fall([(a,50),(a+4,76),(a+1,100),(a+(6 if k%2 else -5),114+14*r(k))],3.9,.10+.22*(k%2),.3+.05*k,flick=((1.2 if k%2 else -1.1),.8,.6),h=1.2,ridge=.22)
# ---- over and behind the ears
for s in (1,-1):
    for k,(a,e) in enumerate(((84,92),(98,103),(112,117))): fall([(s*(a-22),46),(s*(a-8),66),(s*(a-2),82),(s*a,e)],3.4,.08+.2*(k%2),.2+.1*k+(.5 if s<0 else 0),amp=.6,turns=1.5,flick=(s*(.9 if k%2 else -.8),.5,.5),h=1.15,ridge=.22)
# ---- the crown, in two layers of broad waves
for k,a in enumerate((96,122,148,174,200,226,252)): fall([(a*.8+36,10),(a,34),(a+5,60),(a+(7 if k%2 else -6),82+12*r(k+2))],4.6,.02+.24*(k%2),.05+.07*k,amp=.85,flick=((1.3 if k%2 else -1.2),.9,.8),h=1.6,ridge=.20)
for s in (1,-1):
    for k,(a,e) in enumerate(((66,78),(84,88))): fall([(s*30,16),(s*(a-8),36),(s*a,58),(s*(a+6),e)],4.2,.05+.2*(k%2),.15+.1*k+(.5 if s<0 else 0),amp=.7,turns=1.7,flick=(s*(1.0 if k else -.9),.5,.6),h=1.5,ridge=.20)
for k,(a,b,e) in enumerate(((70,118,56),(-62,-112,52),(178,186,58),(140,150,46),(-120,-140,62))): fall([(a,6),(b*.9+a*.1,24),(b,42),(b+8*(1 if k%2 else -1),e)],2.6,.0,.3*k,amp=.7,flick=((1.5 if k%2 else -1.5),.9,.9),h=1.9,ridge=.26)      # a few loose ones on top, flicking away

# ---- the curls in front of the ears: short on his left, where the long curl of the front hangs; on his right four that wave together down to the cheekbone
for k,(a,e,w,b) in enumerate(((72,104,3.0,0),(63,117,2.5,.12))): fall([(a-14,40),(a-3,62),(a+1,86),(a-1,e)],w,b,.10+.12*k,amp=.62,turns=2.0,flick=((.9 if k%2 else -.8),.25,.4),h=1.35,ridge=.24)
for k,(a,e,w,b) in enumerate(((74,114,3.1,.22),(66,126,3.2,.0),(57,136,3.1,.16),(48,126,2.5,.0))): fall([(-(a-16),40),(-(a-5),60),(-(a+2),84),(-(a+1),110),(-(a-2),e)],w,b,.55+.07*k,amp=.95,turns=2.3,flick=((1.1 if k%2 else -.8),.5,.7),h=1.7,ridge=.26,tip=.52)
print('LOOK hair', len(parts), 'locks')
CHAINS = [112, 146, 180, 214, 248]; SIDE = 100; _step = lambda a, b, x: (lambda q: q * q * (3 - 2 * q))(np.clip((np.asarray(x, float) - a) / (b - a), 0, 1))      # only the hair at the back swings, and a little
def into_blender(arm):
    bpy.context.view_layer.objects.active = arm; arm.hide_set(False); arm.select_set(True); bpy.ops.object.mode_set(mode='EDIT'); eb = arm.data.edit_bones
    for i, a in enumerate(CHAINS):
        r = math.radians(a); d = np.array((math.sin(r) * .096, -math.cos(r) * .112, 0)); last = eb['Head']
        for k, (z0, z1) in enumerate(((1.705, 1.660), (1.660, 1.615))): b = eb.new(f'hair_lock{i}_{k + 1}'); b.head = C * (1, 1, 0) + d + (0, 0, z0); b.tail = C * (1, 1, 0) + d + (0, 0, z1); b.parent = last; last = b
    bpy.ops.object.mode_set(mode='OBJECT'); names = ['Head'] + [f'hair_lock{i}_{k}' for i in range(len(CHAINS)) for k in (1, 2)]; P, F, U, K, Wg = [], [], [], [], []; at_ = 0
    for i, (v, f, u, dark, end) in enumerate(parts):
        a, b, c = v[f[:, 0]], v[f[:, 1]], v[f[:, 2]]; n = np.cross(b - a, c - a); mid = np.repeat(v.reshape(-1, 13, 3).mean(1), 24, 0)[:len(f)] if dark == 0 else C
        if (((a + b + c) / 3 - mid) * n).sum() < 0: f = f[:, ::-1]
        e = end - C; way = math.degrees(math.atan2(e[0], -e[1])) % 360; ch = int(np.argmin([side(way - q) for q in CHAINS])); on = side(way) > SIDE and dark == 0; one = .8 * (1 - _step(1.650, 1.710, v[:, 2])) if on else np.zeros(len(v)); two = 1 - _step(1.610, 1.655, v[:, 2]); w = np.zeros((len(v), len(names))); w[:, 0] = 1 - one; w[:, 1 + ch * 2] = one * (1 - two); w[:, 2 + ch * 2] = one * two
        Wg.append(w); P.append(v); F.append(f + at_); at_ += len(v); U.append(u); K.append(np.stack([1 - SHADES[i] if False else SHADES[i], np.full(len(v), 1 - (i * .618) % 1)], 1))
    P, F, U, K, Wg = map(np.concatenate, (P, F, U, K, Wg)); me = bpy.data.meshes.new('Hair'); me.from_pydata([tuple(p) for p in P], [], [tuple(map(int, q)) for q in F]); o = bpy.data.objects.new('Hair', me); bpy.context.scene.collection.objects.link(o); li = np.empty(len(me.loops), np.int32); me.loops.foreach_get('vertex_index', li)
    for n, u in (('UVMap', U), ('kind', K)): me.uv_layers.new(name=n).data.foreach_set('uv', u[li].astype(np.float32).ravel())
    me.polygons.foreach_set('use_smooth', np.ones(len(me.polygons), bool)); me.materials.append(bpy.data.materials.new('Hair'))
    for k, n in enumerate(names):
        ii = np.nonzero(Wg[:, k] > .004)[0]
        if len(ii): g = o.vertex_groups.new(name=n); [g.add([int(i)], float(Wg[i, k]), 'REPLACE') for i in ii]
    o.parent = arm; m = o.modifiers.new('Armature', 'ARMATURE'); m.object = arm; m.show_viewport = m.show_render = False; np.savez(W_ + '/hairline.npz', lx=LOW[0], ly=LOW[1], C=C, S=S); print('LOOK hair', len(P), 'points, from', P.min(0).round(3), 'to', P.max(0).round(3)); return o
