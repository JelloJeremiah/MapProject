"""Otto's hair: thick chestnut waves from a parting over his left eye. shape.py runs it in Blender, after the clothes; rehair.py runs it alone.
It GROWS OUT OF THE SCALP, in this order (the owner rejected hair that hovered over the head three times):
1. grown(): a solid body of hair on the real skin. It is nothing at the hairline and at the parting and thickens away from them (THICK). This is where the volume comes from, never from air.
2. lock(): every lock starts in the skin, lies on that body and is filled down into it. Only past the hairline does it hang free, a few millimetres from the face.
3. hair_air.py in the character kit measures the finished head and says FLOATS if anybody could see air under the hair, also from below.
Each lock is a line of places on the head, and most come in broad sheets (sheet) whose locks wave together: (az, phi, rank). az = way round the head (0 front, 90 his left), phi = degrees down from the crown,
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
BANGS = (.011, .017)      # how far the front stands off the forehead where it is fullest, in metres: the flattest lock and the boldest. At .036 it stuck out like a visor
PROFILE = ([-40, -26, -14, -4, 8, 22, 40, 60], [.05, .28, .66, .95, 1., .62, .25, 0])      # the fringe seen from the side, as in a drawing: degrees from the hairline (below 0 is on the forehead), and how much of BANGS. OUT from the roots, farthest above the brow, then back IN to it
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
SHARP = True      # a ridge along every lock, as on those of the picture
def lock(way, width, wave=(.006, 1.5, 0.), thick=.30, root=.55, full=.45, point=.72, gap=.004, n=40, m=12, tip=(0, 0, 0), puff=0., deep=0.):
    """One solid lock. tip: the last part moves so far sideways, outward and up, which makes its curl."""
    K = [place(q[0], hang(q[1])) for q in way]; X = curve([k[0] for k in K], n); O = unit(curve([k[1] for k in K], n)); f = np.linspace(0, 1, n); q_ = np.array([k[0] for k in K]); L_ = np.r_[0, np.cumsum(np.linalg.norm(np.diff(q_, axis=0), axis=1))]; L_ /= L_[-1]
    Az, Ph, Rk = (np.interp(f, L_, [v(q) for q in way]) for v in (lambda q: q[0], lambda q: hang(q[1]), lambda q: q[2])); inside = np.array([low(side(a)) - p for a, p in zip(Az, Ph)]); body = np.array([grown(a, p) for a, p in zip(Az, Ph)]); rank = np.clip((Rk - .010) / .016, 0, 1.8) * OVER
    for i in range(n):      # down onto the real skin, wherever there is some below it
        if inside[i] > -22 or Ph[i] < 86: X[i], O[i] = skin(X[i], O[i])
    for _ in range(4): X[1:-1] = .25 * X[:-2] + .5 * X[1:-1] + .25 * X[2:]; O = unit(np.vstack([O[:1], .25 * O[:-2] + .5 * O[1:-1] + .25 * O[2:], O[-1:]]))
    arch = puff * np.interp(inside, *PROFILE); arch = np.convolve(np.pad(arch, 3, 'edge'), np.ones(7) / 7, 'valid')
    out = ease(3, -9, inside); high = np.maximum(body + rank, out * (FREE + rank * .8)) * ease(-.02, .11, f) + arch * ease(.0, .24, f) - .0012 * (1 - ease(0, .06, f)); X = X + O * high[:, None]      # out: 1 where it hangs free
    T = unit(np.gradient(X, axis=0)); O = unit(O - (O * T).sum(1)[:, None] * T); W = np.cross(T, O)
    amp, times, at = wave; amp = amp * WAVY; tip = np.array(tip) * HOOK; r = np.clip((f - .10) / .75, 0, 1) ** .9; q = 2 * math.pi * (times * f + at); g = np.clip((f - .68) / .32, 0, 1) ** 1.7; bob = amp * r * (.16 + .30 * out) * (1 + np.cos(q)) * .7
    X = X + W * (amp * r * np.sin(q) + tip[0] * g)[:, None] + O * (bob + tip[1] * g)[:, None] + np.array((0, 0, 1.)) * (tip[2] * g ** 1.5)[:, None]
    D = past_ears(clear(X, .0008 + (gap - .0008) * np.clip(f * 6 - .3, 0, 1))) - X
    for _ in range(6): D[1:-1] = .25 * D[:-2] + .5 * D[1:-1] + .25 * D[2:]
    X = X + D; T = unit(np.gradient(X, axis=0)); O = unit(O - (O * T).sum(1)[:, None] * T); W = np.cross(T, O); t = np.clip(f / full, 0, 1); keel = np.maximum((1 - out) * (high - body + bob + .0025), (high + bob - .0005) * ease(-11, -2, inside) * (puff > 0))      # how far down it is filled, into the body of hair
    w = width / 2 * np.where(f < full, root + (1 - root) * t * t * (3 - 2 * t), np.clip((1 - f) / (1 - full), 0, 1) ** point); w = np.maximum(w * (1 + .10 * np.sin(q * 1.0 + 1)), .0002); a = 2 * np.pi * np.arange(m + 1) / m
    up = np.where(np.sin(a) > 0, 1.15 * (1 - np.abs(np.cos(a))) ** .85, .35 * np.sin(a)) if SHARP else np.where(np.sin(a) > 0, 1.1 * np.abs(np.sin(a)) ** .8, .35 * np.sin(a)) + .10 * np.cos(3 * a) * (np.sin(a) > 0)      # rounded outside with a soft ridge, flat inside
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
WAVY, HOOK = 1.25, 1.2      # how deep all waves are, and how far the tips curl away
def sheet(first, last, count, width, wave, tips, ends=(0,), puff=0., thick=.20, rank=.018, drift=.05):
    """One broad sheet of hair between two lines on the head. Its locks lie side by side, overlap and wave TOGETHER, and part only at their ends: hair with a wave of its own in every lock looks like worms."""
    A, Z = np.array(first, float), np.array(last, float); order = sorted(range(count), key=lambda k: k % 2)
    for k in order:
        u = k / max(count - 1, 1); w = A * (1 - u) + Z * u; w[-1, 1] += ends[k % len(ends)]; w[-2, 1] += ends[k % len(ends)] * .5; amp, times, at = wave
        lock([(a, p, rank + .007 * (k % 2)) for a, p in w], width * (1 + .16 * math.sin(k * 2.4)), (amp, times, at + drift * k), thick=thick, root=.62, full=.40, point=.62, tip=tips[k % len(tips)], puff=puff * (BANGS[0] + (BANGS[1] - BANGS[0]) * (k % 2)), deep=.10 + .26 * (k % 2 == 0))
def by_hand():      # the version of 1 January 2027 drawn from broad sheets; the owner found it too flat and not sharp enough
    # ---- the neck and the back, short and close
    sheet([(112, 82), (114, 104), (114, 119), (117, 133)], [(248, 82), (246, 104), (246, 119), (243, 133)], 10, .032, (.0040, 1.3, .1), ((.008, .007, .003), (-.006, .009, .006), (.004, .005, 0)), (0, 9, 3, 6), rank=.008)
    sheet([(106, 52), (109, 80), (107, 101), (111, 117)], [(254, 52), (251, 80), (253, 101), (249, 117)], 9, .046, (.0075, 1.6, .3), ((.011, .012, .007), (-.007, .006, .002), (-.011, .015, .010)), (0, 10, 3, 7), rank=.013)
    # ---- over the ears
    for s in (1, -1): sheet([(s * 72, 50), (s * 80, 70), (s * 82, 86), (s * 84, 97)], [(s * 102, 50), (s * 108, 72), (s * 110, 92), (s * 114, 111)], 4, .036, (.0060, 1.5, .2), ((-s * .005, .008, .006), (s * .004, .008, .006)), (0, 4), rank=.013)
    # ---- the crown, falling to the back and to both sides
    sheet([(66, 8), (116, 30), (122, 58), (119, 84), (121, 102)], [(292, 8), (244, 30), (238, 58), (241, 84), (239, 102)], 8, .058, (.0085, 1.7, .15), ((.012, .014, .009), (-.008, .007, .002), (-.013, .016, .011)), (0, -12, 4, -6), rank=.020)
    sheet([(P_ - 14, 12), (-50, 24), (-80, 48), (-92, 74), (-95, 94)], [(-50, 7), (-88, 24), (-106, 50), (-113, 78), (-116, 100)], 4, .050, (.0080, 1.7, .10), ((-.006, .009, .006), (.008, .009, .006)), (0, 5), rank=.021)
    sheet([(P_ + 14, 12), (58, 24), (82, 48), (93, 74), (96, 94)], [(60, 7), (90, 24), (106, 50), (113, 78), (116, 100)], 4, .050, (.0080, 1.7, .60), ((.006, .009, .006), (-.008, .009, .006)), (0, 5), rank=.021)
    # ---- the front: two sheets that rise out of the parting and fall away from it, leaving the forehead open between them like a curtain drawn aside
    sheet([(P_ - 1, 74), (-9, 75), (-29, 85), (-41, 102), (-43, 119)], [(P_ - 4, 22), (-36, 32), (-68, 54), (-80, 80), (-83, 103)], 7, .044, (.0082, 1.9, .05), ((.010, .006, .004), (-.006, .008, .006), (.007, .007, .005)), (0, 5, -4), puff=1., rank=.023)
    sheet([(P_ + 1, 74), (P_ + 14, 75), (40, 86), (51, 103), (53, 119)], [(P_ + 4, 22), (48, 32), (74, 54), (83, 80), (86, 103)], 6, .044, (.0082, 1.9, .55), ((-.008, .006, .004), (.007, .008, .006), (-.006, .007, .005)), (0, 5, -4), puff=1., rank=.023)
    lock([(P_ + 1, 66, .020), (P_ + 7, 72, .026), (P_ + 17, 84, .027), (P_ + 17, 95, .022), (P_ + 8, 103, .016), (P_ + 1, 104, .013)], .023, (.0016, 1.2, .2), thick=.34, root=.7, point=.6, tip=(.002, .003, .007), puff=BANGS[1] * .8, deep=.06)      # the small twist that rests on his forehead, over the left brow
    # ---- the gentle curls beside his eyes: three to a side, waving together, close to the cheek
    for s, at in ((-1, .30), (1, .80)):
        for k, (a, e, w) in enumerate(((43, 142, .027), (54, 130, .029), (64, 136, .022))): lock([(s * (a + 2), 70, .024), (s * (a + 4), 88, .026), (s * (a - 1), 108, .020), (s * (a + 2), e, .014)], w, (.0082, 1.6, at + .05 * k), thick=.30, root=.5, full=.5, point=.62, tip=((1 if k % 2 else -1) * s * .009, .005, .006), puff=BANGS[0] * .8, deep=.04 + .14 * k)
    for s in (1, -1): lock([(s * 65, 84, .004), (s * 68, 112, .005), (s * 69, 130, .004)], .012, (.0015, 1., .2), thick=.36, point=.62, tip=(0, .001, 0))      # sideburns
    for a, s in ((132, 1), (226, -1)): lock([(a, 30, .030), (a + 8 * s, 54, .034), (a + 3 * s, 76, .030), (a + 12 * s, 94, .024)], .020, (.005, 1.6, a * .013), thick=.36, tip=(s * .010, .018, .012))      # two loose ones at the back
EYES = .74      # how far the locks in front may fall over the face: less keeps his eyes free
BROAD, RIDGE, LIFT = 1.55, .30, .80      # the locks from the picture: how much broader than HairDeck made them, how high the sharp ridge along each is (share of its width), and how far they stand off the head
def blade(seq, k, n=44, m=12):
    """One lock that HairDeck made from his picture (deck.json: middle line, width, thickness, way across), moved from its egg-shaped head onto his own and rooted in his scalp. Its section is a blade with a sharp ridge, never a tube."""
    q = np.array(seq, float); p = (np.stack([q[:, 0], -q[:, 2], q[:, 1] - .422], 1)) / (.052, .064, .064); w = q[:, 3].copy(); w[0] = max(w[0], w[1:4].max() * .5); q = curve(np.column_stack([p, w]), n); p, w = q[:, :3], np.maximum(q[:, 3], 0) * 1.62 * BROAD
    L = np.linalg.norm(p, axis=1); e = p / L[:, None]; ahead = e @ E2; Ph = np.degrees(np.arccos(np.clip(e @ K_, -1, 1))); Az = np.degrees(np.arctan2(e[:, 0], ahead)); f = np.linspace(0, 1, n); short = max(0., Ph[0] - (low(side(Az[0])) - (1 if side(Az[0]) < 55 else 12))); Ph = Ph - short * (1 - ease(0, .6, f)); Ph = np.where((Ph > 84) & (np.abs(Az) < 60), 84 + (Ph - 84) * EYES, Ph); X, O = (np.array(v) for v in zip(*[place(Az[i], Ph[i]) for i in range(n)])); high = (L - 1) * .105 * LIFT
    inside = np.array([low(side(a)) - b for a, b in zip(Az, Ph)]); body = np.array([grown(a, b) for a, b in zip(Az, Ph)])
    for i in range(n):
        if inside[i] > -14: X[i], O[i] = skin(X[i], O[i])
    for _ in range(4): X[1:-1] = .25 * X[:-2] + .5 * X[1:-1] + .25 * X[2:]; O = unit(np.vstack([O[:1], .25 * O[:-2] + .5 * O[1:-1] + .25 * O[2:], O[-1:]]))
    rooted = ease(0, .22, f); high = np.maximum(high - high[0] * (1 - ease(0, .5, f)), np.where(inside > 0, body + .001 + .0035 * (k * .618 % 1), .003)) * rooted - .0015 * (1 - rooted); high = np.minimum(high, .019 + .03 * np.maximum(1 - ease(-16, 4, inside), .8 * ease(.62, 1, f)))      # close to the head, but the ends may flick away
    high = np.convolve(np.pad(high, 4, 'edge'), np.ones(9) / 9, 'valid'); X = X + O * high[:, None]
    D = past_ears(clear(X, .0025)) - X
    for _ in range(14): D[1:-1] = .25 * D[:-2] + .5 * D[1:-1] + .25 * D[2:]
    D[0] = 0; X = X + D
    for _ in range(3): X[1:-1] = .25 * X[:-2] + .5 * X[1:-1] + .25 * X[2:]
    T = unit(np.gradient(X, axis=0)); N_ = [unit(O[0] - (O[0] @ T[0]) * T[0])]
    for i in range(1, n): v = N_[-1] - (N_[-1] @ T[i]) * T[i]; g = O[i] - (O[i] @ T[i]) * T[i]; N_.append(unit(unit(v) + .35 * g))      # turns along with the lock and never flips over, which broke the tips
    O = np.array(N_); W = np.cross(T, O); bend = np.linalg.norm(np.gradient(T, axis=0), axis=1) / np.maximum(np.linalg.norm(np.gradient(X, axis=0), axis=1), 1e-6); w = np.minimum(w, 1.5 / np.maximum(bend, 1)); w = np.convolve(np.pad(w, 3, 'edge'), np.ones(7) / 7, 'valid'); a = 2 * np.pi * np.arange(m + 1) / m; keel = np.clip(high - body + .002, 0, .016) * ease(-3, 5, inside) * (1 - ease(.72, .90, f))
    w = np.maximum(w / 2, .0002) * np.clip((1 - f) / .30, 0, 1) ** .8 * (.30 + .70 * ease(0, .18, f)); sharp = np.sign(np.sin(a)) * (1 - np.abs(np.cos(a))) ** .85; up = np.where(sharp > 0, sharp, .25 * sharp); down = np.where(sharp < 0, -sharp, 0)
    P = X[:, None] + W[:, None] * (np.cos(a)[None, :, None] * w[:, None, None]) + O[:, None] * (up[None] * np.minimum(w * 2 * RIDGE, .009)[:, None] - down[None] * keel[:, None] - (np.cos(a) ** 2)[None] * (w * .22)[:, None])[..., None]; c = m + 1
    SHADES.append(np.repeat(.10 + .22 * (k % 2) + .45 * (1 - ease(0, .30, f)), c)); F = [t for i in range(n - 1) for j in range(m) for t in ((i * c + j, i * c + j + 1, (i + 1) * c + j + 1), (i * c + j, (i + 1) * c + j + 1, (i + 1) * c + j))]
    u = np.where(np.sin(a) > -1e-6, .06 + .80 * (1 - (np.cos(a) + 1) / 2), .95); u[-1] = .06; parts.append((P.reshape(-1, 3), np.array(F), np.stack([np.tile((len(parts) % STRIPS + u) / (STRIPS + 1), n), np.repeat(f, c)], 1), 0., X[-1]))
import json
DECK = json.load(open(os.environ.get('DECK', os.path.join(GAME, 'art/characters/otto/build/deck.json'))))      # the locks from HairDeck (D:/HairDeck/otto), made from his picture
for k, seq in enumerate(DECK[int(os.environ['SEED'])] if 'SEED' in os.environ else DECK): blade(seq, k)
# ---- what HairDeck leaves thin: the neck, and the curls of the picture that reach down beside his eyes
sheet([(112, 84), (114, 104), (113, 120), (118, 137)], [(248, 84), (246, 104), (247, 120), (242, 137)], 11, .034, (.0040, 1.3, .1), ((.009, .008, .004), (-.007, .011, .007), (.004, .006, 0)), (0, 9, 3, 6), rank=.006)
for s, at in ((-1, .30), (1, .80)):
    for k, (a, e, w) in enumerate(((46, 141, .024), (56, 127, .027), (66, 134, .021))): lock([(s * (a + 3), 66, .016), (s * (a + 5), 88, .018), (s * (a - 1), 108, .016), (s * (a + 3), e, .012)], w, (.0086, 1.6, at + .05 * k), thick=.34, root=.5, full=.45, point=.8, tip=((1 if k % 2 else -1) * s * .011, .007, .007), deep=.10 + .12 * k)
for s in (1, -1): lock([(s * 65, 84, .004), (s * 68, 112, .005), (s * 69, 130, .004)], .012, (.0015, 1., .2), thick=.36, point=.62, tip=(0, .001, 0))      # sideburns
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
