"""Otto's hair: thick chestnut waves from a parting over his left eye. shape.py runs it in Blender, after the clothes.
Big masses first (MASSES), then the curls that leave them (CURLS). Each is a line of places on the head: (az, phi, off).
az = way round the head (0 front, 90 his left), phi = degrees down from the crown, off = how far off the skull, next to the other locks (HUG makes metres of it).
The skull is the measured one (RADIUS), not an egg around it: hair that floats off it looks like a helmet and stretches the hairline. Metres, z up, front is -y.
wave = (how far it swings from side to side, how many times, where it starts). The color is hair_paint.py: every lock has a strip of that picture to itself."""
import bpy, os, math, numpy as np
from mathutils import Vector as Vec
from mathutils.kdtree import KDTree as Kd
from mathutils.bvhtree import BVHTree
C = np.array((0, .045, 1.738)); S = np.array((.080, .106, .112)); rng = np.random.default_rng(11); unit = lambda a: a / np.maximum(np.linalg.norm(a, axis=-1, keepdims=True), 1e-9); STRIPS = 8
HUG, LONG = ([0, 40, 75, 110], [.86, .82, .66, .58]), 1.14      # how full the hair is, by degrees down from the crown (lifted on top, closer at the sides), and how far everything below the temples hangs down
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
def over(az, phi, off):      # a place on the head; below its widest line the hair hangs instead of following the skull inward
    phi = phi if phi < 62 else 62 + (phi - 62) * LONG; off = off * float(np.interp(phi, *HUG)); a = math.radians(az); q = math.radians(phi); d = lambda q: K_ * math.cos(q) + (E1 * math.sin(a) + E2 * math.cos(a)) * math.sin(q); e = d(q); drop = 0.
    if e[2] < 0 and q > .5:
        lo, hi = 0., q
        for _ in range(24):
            mid = (lo + hi) / 2
            if d(mid)[2] > 0: lo = mid
            else: hi = mid
        s = q - lo; e = d(lo) * math.cos(min(s, 1.1) * float(np.interp(side(az), [0, 60, 100, 140], [.12, .27, .50, .80]))); drop = s * .106
    n = unit(e / S); return C + S * e * wide(az, phi) + n * off - np.array((0, 0, drop)), n
def curve(q, n):
    q = np.asarray(q, float); L = np.r_[0, np.cumsum(np.linalg.norm(np.diff(q, axis=0), axis=1))]; at = np.interp(np.linspace(0, L[-1], n), L, np.arange(len(q))); i = np.clip(at.astype(int), 0, len(q) - 2); u = (at - i)[:, None]; e = np.vstack([2 * q[0] - q[1], q, 2 * q[-1] - q[-2]]); a, b, c, d = e[i], e[i + 1], e[i + 2], e[i + 3]; return .5 * (2 * b + (c - a) * u + (2 * a - 5 * b + 4 * c - d) * u ** 2 + (3 * b - a - 3 * c + d) * u ** 3)
parts = []
def lock(way, width, wave=(.006, 1.5, 0.), thick=.30, root=.55, full=.45, point=.72, gap=.004, n=40, m=12, tip=(0, 0, 0)):
    """One solid lock. tip: the last part moves so far sideways, outward and up, which makes its curl."""
    K = [over(*q) for q in way]; X = curve([k[0] for k in K], n); O = unit(curve([k[1] for k in K], n)); T = unit(np.gradient(X, axis=0)); O = unit(O - (O * T).sum(1)[:, None] * T); W = np.cross(T, O); f = np.linspace(0, 1, n)
    amp, times, at = wave; amp = amp * WAVY; tip = np.array(tip) * HOOK; r = np.clip((f - .18) / .6, 0, 1) ** 1.2; q = 2 * math.pi * (times * f + at); g = np.clip((f - .68) / .32, 0, 1) ** 1.7
    X = X + W * (amp * r * np.sin(q) + tip[0] * g)[:, None] + O * (amp * .55 * r * np.cos(q) + tip[1] * g)[:, None] + np.array((0, 0, 1.)) * (tip[2] * g ** 1.5)[:, None]
    D = clear(X, .0008 + (gap - .0008) * np.clip(f * 6 - .3, 0, 1)) - X
    for _ in range(6): D[1:-1] = .25 * D[:-2] + .5 * D[1:-1] + .25 * D[2:]
    X = X + D; T = unit(np.gradient(X, axis=0)); O = unit(O - (O * T).sum(1)[:, None] * T); W = np.cross(T, O); t = np.clip(f / full, 0, 1)
    w = width / 2 * np.where(f < full, root + (1 - root) * t * t * (3 - 2 * t), np.clip((1 - f) / (1 - full), 0, 1) ** point); w = np.maximum(w * (1 + .10 * np.sin(q * 1.0 + 1)), .0002); a = 2 * np.pi * np.arange(m + 1) / m
    up = np.where(np.sin(a) > 0, 1.1 * np.abs(np.sin(a)) ** .8, .35 * np.sin(a)) + .10 * np.cos(3 * a) * (np.sin(a) > 0)      # rounded outside with a soft ridge, flat inside
    P = (X[:, None] + W[:, None] * (np.cos(a)[None, :, None] * w[:, None, None]) + O[:, None] * up[None, :, None] * np.minimum(w * thick * 2, .0115)[:, None, None]).reshape(-1, 3); k = m + 1
    F = [(i * k + j, i * k + j + 1, (i + 1) * k + j + 1, (i + 1) * k + j) for i in range(n - 1) for j in range(m)]; F = [t for a_, b, c, d in F for t in ((a_, b, c), (a_, c, d))]
    u = np.where(np.sin(a) > -1e-6, .06 + .80 * (1 - (np.cos(a) + 1) / 2), .95); u[-1] = .06; strip = len(parts) % STRIPS; parts.append((P, np.array(F), np.stack([np.tile((strip + u) / (STRIPS + 1), n), np.repeat(f, k)], 1), 0., X[-1]))
LOW = ([0, 10, 25, 42, 58, 68, 78, 90, 104, 120, 180], [68, 68, 71, 79, 88, 112, 98, 92, 112, 129, 136]); low = lambda s: float(np.interp(s, *LOW))      # the hairline
def shell(n=26, m=96):      # a skin of hair under the locks, so no scalp shows between them
    P, U = [], []
    for i in range(n):
        for j in range(m + 1): az = 360 * j / m - 180; f = i / (n - 1); ph = 1 + (low(side(az)) - 1) * f; ph = ph if ph < 62 else 62 + (ph - 62) / LONG; P.append(over(az, ph, .009 * (1 - f ** 4) + .008 * math.exp(-(ph / 40) ** 2))[0]); U.append(((STRIPS + .1 + .8 * ((j * .125) % 1)) / (STRIPS + 1), f))
    P = clear(np.array(P), np.repeat(.0050 * (1 - (np.arange(n) / (n - 1)) ** 8) + .0004, m + 1)); parts.append((P, np.array([t for i in range(n - 1) for j in range(m) for a, b, c, d in ((i * (m + 1) + j, i * (m + 1) + j + 1, (i + 1) * (m + 1) + j + 1, (i + 1) * (m + 1) + j),) for t in ((a, b, c), (a, c, d))]), np.array(U), .55, C))
shell(); P_ = 15      # the parting, on his left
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
    # ---- the hairline: short roots all along it, under the curtains, so these grow out of the forehead and not out of one point
    *[([(a, p - 7, .006), (a + 5 * s, p + 2, .020), (a + 13 * s, p + 17, .022), (a + 17 * s, p + e, .014)], w, (.0040, 1.3, k * .37), (s * .006, .008, .004)) for k, (a, p, e, w, s) in enumerate(((4, 65, 20, .024, -1), (-9, 65, 26, .030, -1), (-22, 67, 31, .032, -1), (-36, 72, 34, .032, -1), (-50, 79, 36, .030, -1), (24, 66, 22, .026, 1), (35, 71, 30, .030, 1), (48, 79, 34, .030, 1)))],
]
CURLS = [
    ([(P_, 50, .008), (-2, 49, .036), (-21, 64, .042), (-35, 89, .032), (-41, 115, .024), (-36, 135, .019)], .032, (.0074, 2.1, .2), (-.008, .008, .006)),      # the curl beside his right eye
    ([(P_ + 1, 44, .008), (6, 50, .036), (-6, 66, .042), (-10, 85, .036), (-3, 103, .028)], .036, (.0070, 1.7, .45), (.012, .008, .006)),      # one that falls over his forehead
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
for w_, width, wave, tip in MASSES: lock(w_, width, wave, tip=tip)
for w_, width, wave, tip in CURLS: lock(w_, width, wave, tip=tip, thick=.36, point=.62)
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
        Wg.append(w); P.append(v); F.append(f + at_); at_ += len(v); U.append(u); K.append(np.tile([dark, 1 - (i * .618) % 1], (len(v), 1)))
    P, F, U, K, Wg = map(np.concatenate, (P, F, U, K, Wg)); me = bpy.data.meshes.new('Hair'); me.from_pydata([tuple(p) for p in P], [], [tuple(map(int, q)) for q in F]); o = bpy.data.objects.new('Hair', me); bpy.context.scene.collection.objects.link(o); li = np.empty(len(me.loops), np.int32); me.loops.foreach_get('vertex_index', li)
    for n, u in (('UVMap', U), ('kind', K)): me.uv_layers.new(name=n).data.foreach_set('uv', u[li].astype(np.float32).ravel())
    me.polygons.foreach_set('use_smooth', np.ones(len(me.polygons), bool)); me.materials.append(bpy.data.materials.new('Hair'))
    for k, n in enumerate(names):
        ii = np.nonzero(Wg[:, k] > .004)[0]
        if len(ii): g = o.vertex_groups.new(name=n); [g.add([int(i)], float(Wg[i, k]), 'REPLACE') for i in ii]
    o.parent = arm; m = o.modifiers.new('Armature', 'ARMATURE'); m.object = arm; m.show_viewport = m.show_render = False; np.savez(W_ + '/hairline.npz', lx=LOW[0], ly=LOW[1], C=C, S=S); print('LOOK hair', len(P), 'points, from', P.min(0).round(3), 'to', P.max(0).round(3)); return o
