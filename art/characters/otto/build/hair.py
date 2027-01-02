"""Otto's hair: thick chestnut waves from a parting over his left eye. shape.py runs it in Blender, after the clothes; rehair.py runs it alone.
It GROWS OUT OF THE SCALP, in this order (the owner rejected hair that hovered over the head three times):
1. grown(): a solid body of hair on the real skin. It is nothing at the hairline and at the parting and thickens away from them (THICK). This is where the volume comes from, never from air.
2. lock(): every lock starts in the skin, lies on that body and is filled down into it. Only past the hairline does it hang free, a few millimetres from the face.
3. hair_air.py in the character kit measures the finished head and says FLOATS if anybody could see air under the hair, also from below.
Each lock in MASSES and CURLS is a line of places on the head: (az, phi, rank). az = way round the head (0 front, 90 his left), phi = degrees down from the crown,
rank = which locks lie over which (.01 lowest, .04 highest). It is not a height: heights are worked out.
wave = (how far it swings from side to side, how many times, where it starts). The color is hair_paint.py: every lock has a strip of that picture to itself."""
import bpy, os, math, numpy as np
from mathutils import Vector as Vec
from mathutils.kdtree import KDTree as Kd
from mathutils.bvhtree import BVHTree
C = np.array((0, .045, 1.738)); S = np.array((.080, .106, .112)); rng = np.random.default_rng(11); unit = lambda a: a / np.maximum(np.linalg.norm(a, axis=-1, keepdims=True), 1e-9); STRIPS = 8
LONG = 1.14      # how far everything below the temples hangs down
THICK = ([0, 45, 75, 110, 180], [.0135, .0120, .0075, .0090, .0115])      # how thick the body of hair is when it is full grown, by the way round the head: front, temples, sides, back. In metres
GROWS = 15.      # within how many degrees from the hairline it gets there
BANGS = (.0110, .0215)      # how far the locks of the fringe arch out over the forehead: the flattest and the boldest. They are solid at the root, so no gap shows below them
OVER, FREE = .0030, .0045      # how much higher the uppermost locks lie than the lowest, and how far from the skin they hang past the hairline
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
LOW = ([0, 10, 25, 42, 58, 68, 78, 90, 104, 120, 180], [68, 68, 71, 79, 88, 112, 98, 92, 112, 129, 136]); low = lambda s: float(np.interp(s, *LOW))      # the hairline
P_ = 15      # the parting, on his left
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
def lock(way, width, wave=(.006, 1.5, 0.), thick=.30, root=.55, full=.45, point=.72, gap=.004, n=40, m=12, tip=(0, 0, 0), puff=0., deep=0.):
    """One solid lock. tip: the last part moves so far sideways, outward and up, which makes its curl."""
    K = [place(q[0], hang(q[1])) for q in way]; X = curve([k[0] for k in K], n); O = unit(curve([k[1] for k in K], n)); f = np.linspace(0, 1, n); q_ = np.array([k[0] for k in K]); L_ = np.r_[0, np.cumsum(np.linalg.norm(np.diff(q_, axis=0), axis=1))]; L_ /= L_[-1]
    Az, Ph, Rk = (np.interp(f, L_, [v(q) for q in way]) for v in (lambda q: q[0], lambda q: hang(q[1]), lambda q: q[2])); inside = np.array([low(side(a)) - p for a, p in zip(Az, Ph)]); body = np.array([grown(a, p) for a, p in zip(Az, Ph)]); rank = np.clip((Rk - .010) / .016, 0, 1.8) * OVER
    for i in range(n):      # down onto the real skin, wherever there is some below it
        if inside[i] > -22 or Ph[i] < 86: X[i], O[i] = skin(X[i], O[i])
    for _ in range(4): X[1:-1] = .25 * X[:-2] + .5 * X[1:-1] + .25 * X[2:]; O = unit(np.vstack([O[:1], .25 * O[:-2] + .5 * O[1:-1] + .25 * O[2:], O[-1:]]))
    arch = puff * ease(13, -7, inside) * (1 - .62 * ease(-9, -40, inside))      # forward out of the hairline, then back toward the brow
    out = ease(3, -9, inside); high = np.maximum(body + rank, out * (FREE + rank * .8)) * ease(-.02, .11, f) + arch * ease(.0, .16, f) - .0012 * (1 - ease(0, .06, f)); X = X + O * high[:, None]      # out: 1 where it hangs free
    T = unit(np.gradient(X, axis=0)); O = unit(O - (O * T).sum(1)[:, None] * T); W = np.cross(T, O)
    amp, times, at = wave; amp = amp * WAVY; tip = np.array(tip) * HOOK; r = np.clip((f - .12) / .5, 0, 1) ** 1.1; q = 2 * math.pi * (times * f + at); g = np.clip((f - .68) / .32, 0, 1) ** 1.7; bob = amp * r * (.16 + .30 * out) * (1 + np.cos(q)) * .7
    X = X + W * (amp * r * np.sin(q) + tip[0] * g)[:, None] + O * (bob + tip[1] * g)[:, None] + np.array((0, 0, 1.)) * (tip[2] * g ** 1.5)[:, None]
    D = past_ears(clear(X, .0008 + (gap - .0008) * np.clip(f * 6 - .3, 0, 1))) - X
    for _ in range(6): D[1:-1] = .25 * D[:-2] + .5 * D[1:-1] + .25 * D[2:]
    X = X + D; T = unit(np.gradient(X, axis=0)); O = unit(O - (O * T).sum(1)[:, None] * T); W = np.cross(T, O); t = np.clip(f / full, 0, 1); keel = np.maximum((1 - out) * (high - body + bob + .0025), (high + bob - .0005) * ease(-21, -8, inside) * (puff > 0))      # how far down it is filled, into the body of hair
    w = width / 2 * np.where(f < full, root + (1 - root) * t * t * (3 - 2 * t), np.clip((1 - f) / (1 - full), 0, 1) ** point); w = np.maximum(w * (1 + .10 * np.sin(q * 1.0 + 1)), .0002); a = 2 * np.pi * np.arange(m + 1) / m
    up = np.where(np.sin(a) > 0, 1.1 * np.abs(np.sin(a)) ** .8, .35 * np.sin(a)) + .10 * np.cos(3 * a) * (np.sin(a) > 0)      # rounded outside with a soft ridge, flat inside
    down = np.where(np.sin(a) < 0, -np.sin(a), 0)[None] * np.maximum(keel, 0)[:, None]
    P = (X[:, None] - O[:, None] * down[..., None] + W[:, None] * (np.cos(a)[None, :, None] * w[:, None, None]) + O[:, None] * up[None, :, None] * np.minimum(w * thick * 2, .0105 + puff * .30)[:, None, None]).reshape(-1, 3); k = m + 1
    SHADES.append(np.repeat(deep * (1 - ease(.35, .85, f)) + .42 * (1 - ease(.0, .30, f)), m + 1))
    F = [(i * k + j, i * k + j + 1, (i + 1) * k + j + 1, (i + 1) * k + j) for i in range(n - 1) for j in range(m)]; F = [t for a_, b, c, d in F for t in ((a_, b, c), (a_, c, d))]
    u = np.where(np.sin(a) > -1e-6, .06 + .80 * (1 - (np.cos(a) + 1) / 2), .95); u[-1] = .06; strip = len(parts) % STRIPS; parts.append((P, np.array(F), np.stack([np.tile((strip + u) / (STRIPS + 1), n), np.repeat(f, k)], 1), 0., X[-1]))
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
WAVY, HOOK = 1.65, 1.65      # how deep all waves are, and how far the tips curl away
MASSES = [      # way, width, wave, tip
    # ---- behind and below first: the neck, short and close, curling out
    *[([(a, 82, .005), (a + s * 3, 104, .010), (a + s * 2, 121, .010), (a + s * 6, 135 + 4 * (k % 3), .007)], .028, (.0045, 1.3, k * .31), (s * .007, .009, .006)) for k, a in enumerate(range(112, 250, 14)) for s in ((1 if k % 2 else -1),)],
    *[([(a, 56, .012), (a + 5 * s, 82, .021), (a - 3 * s, 103, .020), (a + 5 * s, 119 + 5 * (k % 2), .013)], .042, (.0062, 1.5, k * .37), (s * .010, .013, .008)) for k, a in enumerate(range(110, 260, 20)) for s in ((-1 if k % 2 else 1),)],
    # ---- over the ears
    *[([(s * (a - 16), 44, .012), (s * (a - 5), 70, .022), (s * a, 88, .021), (s * (a + 5), e, .013)], w, (.0060, 1.4, k * .41 + (.2 if s > 0 else 0)), (-s * .006, .012, .008)) for s in (1, -1) for k, (a, e, w) in enumerate(((112, 114, .038), (97, 101, .034), (83, 97, .032)))],
    # ---- the back of the head, from the crown
    *[([(a * .9 + 18, 5 + 5 * (k % 3), .019), (a, 32, .027), (a + 6 * s, 60, .027), (a - 4 * s, 86 + 9 * (k % 2), .019)], .056, (.0075, 1.35, k * .29), (s * .012, .014, .006)) for k, a in enumerate((112, 138, 164, 190, 216, 244)) for s in ((1 if k % 2 else -1),)],
    ([(70, 9, .018), (150, 4, .022), (200, 22, .027), (212, 50, .027), (206, 76, .020)], .046, (.0060, 1.3, .2), (.010, .012, .006)),      # two that lie across the crown, where all the others begin
    ([(-60, 14, .020), (-120, 9, .024), (-172, 24, .029), (-194, 50, .028), (-186, 74, .020)], .044, (.0060, 1.3, .7), (-.010, .012, .006)),
    # ---- his right side: the great wave that rises from the parting and falls back over the temple
    ([(P_ - 20, 6, .017), (-44, 20, .030), (-76, 44, .031), (-95, 74, .024), (-102, 95, .016)], .056, (.0075, 1.4, .10), (-.008, .014, .008)),
    ([(P_ + 1, 19, .017), (-26, 28, .035), (-62, 50, .034), (-80, 80, .027), (-84, 104, .018)], .056, (.0080, 1.5, .55), (.008, .014, .008)),
    ([(P_ - 3, 31, .016), (-18, 37, .039), (-48, 56, .038), (-66, 85, .029), (-70, 116, .021)], .052, (.0080, 1.6, .15), (-.010, .014, .006)),
    ([(P_ + 2, 42, .012), (-6, 43, .040), (-32, 58, .042), (-50, 87, .031), (-55, 118, .024), (-51, 137, .018)], .046, (.0075, 1.9, .65), (.009, .010, .005)),
    # ---- his left side, shorter and falling in front of the temple
    ([(P_ + 30, 8, .017), (58, 22, .028), (83, 47, .029), (98, 76, .023), (103, 97, .016)], .054, (.0075, 1.4, .6), (.008, .014, .008)),
    ([(P_ - 1, 23, .016), (46, 31, .031), (70, 55, .032), (84, 85, .025), (87, 107, .017)], .050, (.0075, 1.5, .1), (-.008, .014, .007)),
    ([(P_ + 3, 36, .015), (34, 40, .036), (55, 62, .037), (67, 91, .029), (67, 120, .022)], .046, (.0078, 1.6, .7), (.010, .012, .005)),
]
CURLS = [
    ([(P_, 50, .008), (-2, 49, .036), (-21, 64, .042), (-35, 89, .032), (-41, 115, .024), (-36, 135, .019)], .032, (.0074, 2.1, .2), (-.008, .008, .006)),      # the curl beside his right eye
    ([(P_ + 1, 44, .008), (6, 50, .036), (-6, 66, .042), (-10, 84, .036), (-3, 100, .028)], .046, (.0070, 1.7, .45), (.012, .008, .006)),      # one that falls over his forehead
    ([(P_, 52, .006), (16, 60, .028), (8, 76, .032), (9, 93, .025)], .022, (.0056, 1.5, .1), (-.010, .007, .006)),
    ([(P_, 46, .008), (-6, 52, .036), (-24, 67, .040), (-27, 88, .033), (-20, 108, .025)], .030, (.0070, 1.7, .9), (.010, .008, .006)),
    ([(P_ - 1, 54, .005), (5, 54, .024), (-9, 65, .034), (-20, 84, .028), (-25, 101, .022)], .018, (.0050, 1.6, .7), (.008, .006, .006)),
    ([(P_ + 1, 48, .008), (26, 49, .034), (40, 69, .038), (48, 96, .030), (47, 120, .024), (41, 140, .019)], .032, (.0074, 2.1, .7), (.008, .008, .006)),      # and the one beside his left
    ([(P_ + 1, 54, .005), (23, 57, .022), (32, 77, .030), (35, 97, .023)], .016, (.0048, 1.5, .1), (-.008, .006, .005)),
    ([(-46, 58, .038), (-65, 85, .037), (-66, 112, .027), (-72, 134, .018)], .019, (.0065, 1.7, .4), (-.007, .012, .007)),
    ([(50, 58, .035), (65, 85, .035), (63, 110, .026), (68, 131, .018)], .018, (.0065, 1.7, .9), (.007, .012, .007)),
    ([(-12, 22, .036), (-52, 34, .044), (-84, 62, .039), (-99, 86, .032)], .022, (.0062, 1.6, .5), (-.006, .012, .007)),      # loose ones along the outline
    ([(36, 22, .032), (66, 36, .041), (91, 62, .037), (104, 86, .031)], .021, (.0062, 1.6, .0), (.006, .012, .007)),
    *[([(a, 24, .030), (a + 8 * s, 50, .038), (a + 3 * s, 76, .033), (a + 11 * s, 100, .024)], .020, (.0065, 1.7, a * .013), (s * .010, .018, .012)) for a, s in ((124, 1), (150, -1), (178, 1), (206, -1), (234, 1))],
    *[([(s * 65, 84, .004), (s * 68, 112, .005), (s * 69, 132, .004)], .012, (.0015, 1., .2), (0, .001, 0)) for s in (1, -1)],      # sideburns
]
FRONT_ROW = [      # rooted in the hairline itself: (where, how far down over the forehead, width, which way, how far to the side). Few and broad, no two alike
    (13, 9, .026, -1, 13), (4, 24, .040, -1, 17), (-8, 34, .046, -1, 20), (-21, 22, .040, -1, 21), (-33, 30, .037, -1, 17), (-47, 22, .032, -1, 16), (19, 12, .028, 1, 13), (29, 28, .042, 1, 15), (43, 19, .033, 1, 16)]
for k, (a, e, w, s, go) in enumerate(FRONT_ROW):
    h = low(abs(a)); lock([(a, h + 1, .010), (a + .15 * go * s, h - 5, .014), (a + .55 * go * s, h + .15 * e, .020), (a + .95 * go * s, h + .62 * e, .020), (a + .90 * go * s, h + e, .014)], w, (.0042, .9, k * .37), tip=(-s * .009, .008, .005), thick=.36, puff=BANGS[0] + (BANGS[1] - BANGS[0]) * .45 * (k * .618 % 1), deep=.66)
def fringe(way):      # the bold locks that fall over the forehead from the parting
    past = [q for q in way if low(side(q[0])) < hang(q[1])]; return bool(past) and side(past[0][0]) < 64 and side(way[0][0] - P_) < 40
for k, (w_, width, wave, tip) in enumerate(MASSES): lock(w_, width, wave, tip=tip, puff=(BANGS[0] + (BANGS[1] - BANGS[0]) * (.35 + .65 * (k * .618 % 1))) * fringe(w_), deep=.12 + .22 * (k % 2))
for k, (w_, width, wave, tip) in enumerate(CURLS): lock(w_, width, wave, tip=tip, thick=.40, point=.62, puff=(BANGS[1] * (.80 + .35 * (k * .618 % 1))) * fringe(w_))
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
