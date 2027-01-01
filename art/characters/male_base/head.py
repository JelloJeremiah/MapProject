"""The head of the male base, built from measured sections (the way of character-3d by CheshireMew).

Every row is one closed line around the head: where it crosses the face (F), the back (B) and
the side (S). The rows follow the jaw, so the jaw is a real edge. Then a few soft local shapes
(brow, sockets, nose, lips) and real openings for the eyes. Nothing comes from an older face.
Sizes are in metres with the chin at height 0. The face looks toward -Y.
"""
import numpy as np

# F(y,z), B(y,z), half width, S(y,z), flatness of face, of back, how late the front line rises
ROWS = [
    ((.022, .2560), (.022, .2560), .0000, (.022, .2560), 2.0, 2.0, 2.0),
    ((-.012, .2515), (.058, .2510), .0330, (.022, .2513), 2.0, 2.0, 2.0),
    ((-.0455, .2360), (.0930, .2330), .0595, (.023, .2345), 2.1, 2.0, 2.0),
    ((-.0720, .2080), (.1180, .2020), .0770, (.025, .2060), 2.2, 2.0, 2.0),
    ((-.0850, .1740), (.1290, .1640), .0845, (.026, .1700), 2.35, 2.0, 2.0),
    ((-.0895, .1380), (.1280, .1290), .0842, (.023, .1350), 2.5, 2.0, 2.0),
    ((-.0870, .1100), (.1195, .1010), .0828, (.019, .1080), 2.45, 2.0, 2.0),
    ((-.0865, .0740), (.1050, .0760), .0788, (.018, .0780), 2.2, 2.0, 2.0),
    ((-.0850, .0420), (.0935, .0520), .0705, (.022, .0560), 1.95, 2.0, 1.8),
    ((-.0845, .0140), (.0870, .0310), .0648, (.028, .0405), 1.85, 2.0, 1.75),
    ((-.0770, .0000), (.0840, .0160), .0612, (.030, .0315), 1.80, 2.0, 1.75),
    ((-.0660, -.0028), (.0825, .0080), .0568, (.032, .0240), 1.80, 2.0, 1.7),
    ((-.0420, -.0050), (.0815, -.0030), .0495, (.036, .0110), 1.85, 2.0, 1.7),
    ((-.0130, -.0160), (.0825, -.0210), .0465, (.039, -.0080), 2.0, 2.0, 2.0),
    ((-.0040, -.0450), (.0870, -.0470), .0475, (.043, -.0460), 2.0, 2.0, 2.0),
    ((-.0010, -.0800), (.0950, -.0780), .0510, (.048, -.0790), 2.0, 2.0, 2.0),
]
EYE_IN, EYE_OUT = .0185, .0535        # corners, from the middle
EYE_IN_Z, EYE_OUT_Z = .1060, .1118
IRIS = (.0352, .1110, .0092)
MOUTH_Z, MOUTH_W = .0410, .0190
N_FRONT, N_BACK, N_ROWS = 72, 36, 210


def tangents(t, v):
    """Slopes that never overshoot (Fritsch and Carlson), for each column of v."""
    h = np.diff(t)[:, None]; d = np.diff(v, axis=0) / h
    m = np.zeros_like(v); m[0], m[-1] = d[0], d[-1]
    a, b = d[:-1], d[1:]; w1, w2 = 2*h[1:]+h[:-1], h[1:]+2*h[:-1]
    ok = a*b > 0
    m[1:-1] = np.where(ok, (w1+w2)/(w1/np.where(ok, a, 1)+w2/np.where(ok, b, 1)), 0)
    return m


TABLE = np.array([[*r[0], *r[1], r[2], *r[3], r[4], r[5], r[6]] for r in ROWS])
for _c in (1, 3, 6):                    # how high the skull is above the brow
    TABLE[:, _c] = np.where(TABLE[:, _c] > .138, .138+(TABLE[:, _c]-.138)*.925, TABLE[:, _c])
KNOTS = np.r_[0, np.cumsum(np.hypot(np.diff(TABLE[:, 0]), np.diff(TABLE[:, 1]))
                           + .6*np.hypot(np.diff(TABLE[:, 4]), np.diff(TABLE[:, 6])))]
KNOTS /= KNOTS[-1]


def smooth_slopes(t, v, first):
    """Slopes of the smoothest curve through the rows (no bands in the light), round at the crown."""
    n = len(t); h = np.diff(t); d = np.diff(v, axis=0)/h[:, None]
    M = np.eye(n); R = np.zeros_like(v); R[0], R[-1] = first, d[-1]
    for i in range(1, n-1):
        M[i, i-1], M[i, i], M[i, i+1] = h[i], 2*(h[i-1]+h[i]), h[i-1]
        R[i] = 3*(h[i]*d[i-1]+h[i-1]*d[i])
    return np.linalg.solve(M, R)


_rate = np.hypot(*(TABLE[1, :2]-TABLE[0, :2]))*1.06/KNOTS[1]
SLOPES = smooth_slopes(KNOTS, TABLE, np.array([-_rate, 0, _rate, 0, _rate, 0, 0, 0, 0, 0]))


# behind the ears the jaw's edge fades, and the skull runs smoothly into the neck
CALM = TABLE.copy()
for _c in (4, 5, 6):
    for _i in range(9, 13):
        CALM[_i, _c] = np.interp(KNOTS[_i], [KNOTS[8], KNOTS[13]], [TABLE[8, _c], TABLE[13, _c]])
CALM_SLOPES = smooth_slopes(KNOTS, CALM, SLOPES[0])


def rows_at(t, TABLE=TABLE, SLOPES=SLOPES):
    i = np.clip(np.searchsorted(KNOTS, t, 'right')-1, 0, len(KNOTS)-2)
    h = KNOTS[i+1]-KNOTS[i]; s = ((t-KNOTS[i])/h)[..., None]; h = h[..., None]
    return ((1+2*s)*(1-s)**2*TABLE[i] + s*(1-s)**2*h*SLOPES[i]
            + s*s*(3-2*s)*TABLE[i+1] + s*s*(s-1)*h*SLOPES[i+1])


def skin(t, a):
    """A point of the plain head. a runs from 0 (face) over 1 (side) to 2 (back)."""
    r = rows_at(t); q = np.clip(a, 0, 2); front = q <= 1
    n = np.where(front, r[..., 7], r[..., 8]); th = np.where(front, q, 2-q)*np.pi/2
    sx, cx = np.sin(th)**(2/n), np.maximum(np.cos(th), 0)**(2/n)
    ey = np.where(front, r[..., 0], r[..., 2]); ez = np.where(front, r[..., 1], r[..., 3])
    k = step(.95, 1.55, q)[..., None]
    if np.any(k): r = r+(rows_at(t, CALM, CALM_SLOPES)-r)*k
    ey = np.where(front, r[..., 0], r[..., 2]); ez = np.where(front, r[..., 1], r[..., 3])
    x = r[..., 4]*sx; y = r[..., 5]+(ey-r[..., 5])*cx
    p = np.where(front, r[..., 9], 2.0)
    return np.stack([x, y, ez+(r[..., 6]-ez)*((sx*sx+.02)**(p/2)-.02**(p/2))/(1.02**(p/2)-.02**(p/2))], -1)


def find(x, z, t, a):
    """Where on the plain face a spot seen from the front lies."""
    for _ in range(14):
        P = skin(t, a); e = 1e-5
        dt = (skin(t+e, a)-P)/e; da = (skin(t, a+e)-P)/e
        ex, ez = x-P[..., 0], z-P[..., 2]
        det = dt[..., 0]*da[..., 2]-dt[..., 2]*da[..., 0]
        det = np.where(abs(det) < 1e-9, 1e-9, det)
        st = (ex*da[..., 2]-ez*da[..., 0])/det; sa = (dt[..., 0]*ez-dt[..., 2]*ex)/det
        t = np.clip(t+np.clip(st, -.02, .02), 0, 1); a = np.clip(a+np.clip(sa, -.05, .05), 0, 1.2)
    return t, a


def step(a, b, v):
    s = np.clip((v-a)/(b-a), 0, 1); return s*s*(3-2*s)


def bump(v, c, w, p=2):
    return np.exp(-np.abs((v-c)/w)**p)


def table(v, pairs):
    k = np.array([p[0] for p in pairs], float); u = np.array([p[1] for p in pairs], float)[:, None]
    m = tangents(k, u)[:, 0]; u = u[:, 0]
    v = np.clip(v, k[0], k[-1]); i = np.clip(np.searchsorted(k, v, 'right')-1, 0, len(k)-2)
    h = k[i+1]-k[i]; s = (v-k[i])/h
    return (1+2*s)*(1-s)**2*u[i]+s*(1-s)**2*h*m[i]+s*s*(3-2*s)*u[i+1]+s*s*(s-1)*h*m[i+1]


def upper_lid(x):
    s = (x-EYE_IN)/(EYE_OUT-EYE_IN)
    return table(s, [(0, 0), (.08, .0054), (.24, .0094), (.45, .0105), (.70, .0092), (.90, .0049), (1, 0)])


def lower_lid(x):
    s = (x-EYE_IN)/(EYE_OUT-EYE_IN)
    return table(s, [(0, 0), (.12, -.0015), (.36, -.0041), (.64, -.0062), (.85, -.0044), (1, 0)])


def seam(x):
    return EYE_IN_Z+(EYE_OUT_Z-EYE_IN_Z)*np.clip((x-EYE_IN)/(EYE_OUT-EYE_IN), -.2, 1.25)


def brow(x):
    """Height of the edge where the forehead turns into the sockets: low beside the nose."""
    return table(x, [(0, .1262), (.010, .1250), (.024, .1278), (.042, .1318), (.056, .1318), (.072, .1260)])


def relief(x, z):
    """How far the features stand out of the plain face. Few, soft shapes, or it turns into dented clay."""
    # nose: height of the ridge and how wide it is, from root to base
    h = table(z, [(.0480, 0), (.0580, 0), (.0640, .0020), (.0685, .0105), (.0725, .0165), (.0765, .0160),
                  (.0880, .0108), (.1000, .0066), (.1130, .0042), (.1270, .0026), (.1420, .0006), (.1500, 0)])
    w = table(z, [(.0600, .0120), (.0680, .0092), (.0730, .0075), (.0820, .0068), (.1000, .0070),
                  (.1180, .0085), (.1350, .0140), (.1500, .0170)])
    d = h*np.exp(-(np.sqrt((x/w)**2+.16)-.4)**1.7*1.6)
    d += .0011*bump(x, .0088, .0038)*bump(z, .0690, .0045)                     # wings
    # sockets: a clear edge below the brow, then slowly back out onto the cheek
    e = brow(x)
    under = step(.0015, -.0100, z-e)*(1-step(-.016, -.046, z-e))
    d -= .0058*under*step(.0035, .0150, x)*(1-step(.040, .068, x))
    d += .0015*bump(z, e+.0035, .0070)*step(.004, .018, x)*(1-step(.040, .066, x))
    # lips and chin, calm
    mw = np.clip(1-(x/MOUTH_W)**2, 0, 1)
    d += .0026*np.exp(-(x/.026)**2)*bump(z, .0415, .0130)
    d += .0015*mw*bump(z, MOUTH_Z+.0040-.0007*bump(x, 0, .0030), .0034)
    d += .0022*mw**1.8*bump(z, MOUTH_Z-.0050, .0040)
    line = MOUTH_Z+.0005*bump(x, 0, .0045)-.0003*(x/MOUTH_W)**2
    d -= .0017*np.clip(1-(x/(MOUTH_W*1.05))**2, 0, 1)**.6*bump(z, line, .0012)
    d -= .0013*bump(x, 0, .0160)*bump(z, .0270, .0060)
    d += .0016*bump(x, 0, .0150)*bump(z, .0130, .0085)
    return d*step(.0005, .0110, z)


def lids(x, z):
    """The upper lid swells toward its edge, with one fold above it."""
    s = np.clip((x-EYE_IN)/(EYE_OUT-EYE_IN), -.25, 1.25)
    inside = step(0, .22, s)*(1-step(.80, 1.02, s))
    up = seam(x)+upper_lid(x); lo = seam(x)+lower_lid(x)
    fold = up+.0042+.0008*s
    d = .0015*inside*np.where(z > seam(x), step(fold+.0004, up, z), 0)
    d -= .0009*inside*bump(z, fold+.0002, .0010)
    d += .0007*inside*np.where(z <= seam(x), bump(z, lo, .0030), 0)
    return d


def face(x, z, t, a, lid=True):
    t, a = find(x, z, t, a); P = skin(t, a)
    fade = 1-step(.060, .078, x)
    return P[..., 1]-(relief(x, z)+(lids(x, z) if lid else 0))*fade


def build():
    """Half a head as named parts: points and quads, x >= 0."""
    # rows lie closer where the features are
    tt = np.linspace(0, 1, 6001); fz = rows_at(tt)[:, 1]; fy = rows_at(tt)[:, 0]
    dens = .30+1.0*((fz > .028) & (fz < .135))+.5*((fz > .060) & (fz < .076))+1.6*((fz > .036) & (fz < .046))+.7*((fz > .100) & (fz < .126))+.4*(fz <= .028)*(fy < -.03)
    dens = np.convolve(np.pad(dens, 60, 'edge'), np.ones(121)/121, 'valid')
    c = np.r_[0, np.cumsum(.5*(dens[1:]+dens[:-1])*np.diff(tt))]
    t = np.interp(np.linspace(0, c[-1], N_ROWS), c, tt)
    a = np.r_[np.linspace(0, 1, N_FRONT+1), 1+np.linspace(0, 1, N_BACK+1)[1:]]
    T, A = np.meshgrid(t, a, indexing='ij')
    # the head ends under the chin in front and at the nape behind; the neck itself is made in build.py
    backs = rows_at(tt)[:, 3]; nape = tt[np.argmax(backs < .046)]; K = KNOTS[7]
    end = K+(table(a, [(0, KNOTS[13]-.01), (.55, KNOTS[12]), (1, KNOTS[12]-.02), (1.5, (KNOTS[10]+nape)/2), (2, nape)])-K)
    T = np.where(T > K, K+(T-K)*(end[None]-K)/(1-K), T); P = skin(T, A)
    # only what looks forward can carry features
    front = (A < .93) & (P[..., 2] > -.0005) & (P[..., 2] < .200) & (T > .15) & (T < KNOTS[11])
    j0 = np.argmin(abs(P[:, 24, 2]-seam(P[:, 24, 0])))      # the row that opens
    x, z = P[..., 0].copy(), P[..., 2].copy()
    # lead that row along the line between the corners
    pull = (seam(x[j0])-z[j0])*(1-step(.060, .080, x[j0]))*step(.0, .012, x[j0])
    reach = np.clip(1-abs(z-z[j0])/.040, 0, 1)
    z = z+front*pull[None]*reach**2*(3-2*reach)
    ci, co = [int(np.argmin(abs(x[j0, :N_FRONT]-v))) for v in (EYE_IN, EYE_OUT)]
    def warp(x, z, side):
        u = np.where((x > EYE_IN) & (x < EYE_OUT), upper_lid(x) if side else -lower_lid(x), 0)
        d = np.clip((z-seam(x))*(1 if side else -1), 0, None); R = .024
        return z+(1 if side else -1)*u*np.clip(1-d/R, 0, 1)**2
    # corner columns land exactly on the corners
    for cc, v in ((ci, EYE_IN), (co, EYE_OUT)):
        w = np.clip(1-abs(np.arange(x.shape[1])-cc)/8, 0, 1); w = w*w*(3-2*w); w[0] = 0
        b = np.clip(1-abs(np.arange(x.shape[0])-j0)/24, 0, 1); b = b*b*(3-2*b)
        x = x+front*(v-x[j0, cc])*w[None]*b[:, None]
    jj = np.arange(N_ROWS)[:, None]
    zu = warp(x, z, True); zl = warp(x, z, False)
    Z = np.where(front, np.where(jj <= j0, zu, zl), z); X = x
    Y = np.where(front, face(X, Z, T, A), P[..., 1])
    V = np.stack([X, Y, np.where(front, Z, P[..., 2])], -1)
    nr, nc = T.shape; idx = np.arange(nr*nc).reshape(nr, nc)
    verts = [V.reshape(-1, 3)]; n = nr*nc
    # a second copy of the seam, as the edge of the lower lid
    low = idx[j0].copy(); cols = np.arange(ci+1, co); xs = X[j0, cols]
    zlo = seam(xs)+lower_lid(xs); ylo = face(xs, zlo, T[j0, cols], A[j0, cols])
    verts.append(np.stack([xs, ylo, zlo], -1)); low[cols] = np.arange(n, n+len(cols)); n += len(cols)
    quads = []
    for j in range(nr-1):
        up = low if j == j0 else idx[j]
        for i in range(nc-1): quads.append((up[i], idx[j+1][i], idx[j+1][i+1], up[i+1]))
    # lids turn inward
    ring = [idx[j0, i] for i in range(ci, co+1)]+[low[i] for i in range(co-1, ci, -1)]
    R0 = np.concatenate(verts)[ring]; mid = np.array([.0362, 0, .1115])
    prev = ring
    for back, grow in ((.0007, -.00035), (.0024, -.0002), (.0090, .0012)):
        q = R0.copy(); q[:, 1] += back; dz = np.sign(R0[:, 2]-seam(R0[:, 0])); q[:, 2] += dz*grow
        verts.append(q); new = list(range(n, n+len(ring))); n += len(ring)
        for k in range(len(ring)):
            m = (k+1) % len(ring); quads.append((prev[k], prev[m], new[m], new[k]))
        prev = new
    head = (np.concatenate(verts), quads, dict(ring=P[-1].copy(), way=(P[-1]-skin(T[-1]-.004, A[-1])), neck=idx[-1].tolist(), middle=[int(v) for j in range(nr) for v in (idx[j, 0], idx[j, -1])], top=idx[0].tolist()))
    # the eye: a calm curved plate behind the lids with a shallow iris
    u = np.linspace(-.004, 1.06, 130); v = np.linspace(-1, 1, 110); U, W = np.meshgrid(u, v, indexing='ij')
    ex = EYE_IN+(EYE_OUT-EYE_IN)*U; ez = .1095+W*.0150
    t0 = np.full(ex.shape, t[j0]); a0 = np.interp(ex, P[j0, :N_FRONT, 0], a[:N_FRONT])
    # one smooth plate: the socket's surface made into a low dome
    ey = face(ex, np.full(ex.shape, .1095), t0, a0, lid=False)
    dome = ((ez-.1105)/.0135)**2*.0036
    ey = ey+.0024+dome
    r = np.hypot(ex-IRIS[0], ez-IRIS[1])
    ey += .0009*(1-step(IRIS[2]-.0006, IRIS[2]+.0001, r))*(.45+.55*np.clip(r/IRIS[2], 0, 1)**2)+.0012*(1-step(.0031, .0036, r))
    k = np.arange(U.size).reshape(U.shape)
    eye = (np.stack([ex, ey, ez], -1).reshape(-1, 3),
           [(k[i, j], k[i+1, j], k[i+1, j+1], k[i, j+1]) for i in range(U.shape[0]-1) for j in range(U.shape[1]-1)])
    return head, eye


def strip(s, line, width, out, depth, ends, n=5):
    """A thin gray piece on the face along a line: lashes and brows, as plain shapes."""
    x, z = line; t0 = np.full(x.shape, .5); a0 = np.clip(x/.0828, .1, .9)*.7
    V = []
    dx, dz = np.gradient(x), np.gradient(z); L = np.hypot(dx, dz); nx, nz = -dz/L, dx/L
    for k in range(n):
        u = k/(n-1); px, pz = x+nx*width*u, z+nz*width*u
        y = face(np.clip(px, 0, .0765), pz, t0, a0, lid=False)
        V.append(np.stack([px, y+.0012*(1-ends)-out(u)*ends, pz], -1))
    for k in range(n-1, -1, -1):
        q = V[k].copy(); q[:, 1] += depth*ends+.0002; V.append(q)
    V = np.stack(V); m, c = V.shape[:2]; k = np.arange(m*c).reshape(m, c)
    F = [(k[i, j], k[i, j+1], k[(i+1) % m, j+1], k[(i+1) % m, j]) for i in range(m) for j in range(c-1)]
    return V.reshape(-1, 3), F+[tuple(k[:, 0]), tuple(k[::-1, -1])]


def extras():
    """Upper lashes and brows."""
    s = np.linspace(.03, 1.0, 60); x = EYE_IN+(EYE_OUT-EYE_IN)*s
    z = seam(x)+upper_lid(x)
    f = np.linspace(0, 1, 16)[1:]                                   # the wing at the outer corner
    x = np.r_[x, EYE_OUT+f*.0042]; z = np.r_[z, EYE_OUT_Z+f*.0004+f*f*.0010]
    for _ in range(6):
        x[55:-1] = (x[54:-2]+x[55:-1]+x[56:])/3; z[55:-1] = (z[54:-2]+z[55:-1]+z[56:])/3
    q = np.linspace(0, 1, len(x))
    wide = .0026*step(0, .35, q)*(1-step(.84, 1.0, q))+.0003
    lash = strip(q, (x, z-.0006), wide, lambda u: .0022+.0012*(1-u), .0050, step(0, .22, q)*(1-.45*step(.86, 1, q)))
    q = np.linspace(0, 1, 50); x = .0125+q*.0480
    z = brow(x)+.0012-.0022*q**3
    wide = .0056*step(-.35, .12, q)*(1-.90*step(.40, 1.0, q))
    return lash, strip(q, (x, z), wide, lambda u: .0004+.0009*np.sin(np.pi*min(max(u, 0), 1)), .0035, step(-.1, .15, q)*(1-.7*step(.7, 1, q)))
