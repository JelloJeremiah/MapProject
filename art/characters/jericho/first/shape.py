"""Jericho from the neck down, built from clean pieces over his own skeleton: shirt, trousers, boots, long coat, shoulder plates, collar, scarf and hands.
His face, hair, headband and eyepatch are the approved ones, untouched (prepare.py). Outlines were read off the coat he wore before.
In an open Blender: exec(open(r'<this file>').read(), {'__file__': r'<this file>'})    It empties the open scene first.
Alone: blender -b --factory-startup --python-exit-code 1 -P shape.py        Then bake.py, paint.py and rig.py: "make.py outfit jericho".
Metres; x is his left, y points backward, z up, soles at 0. His measurements are the tables below."""
import sys, os
B_ = os.path.dirname(os.path.abspath(__file__)).replace('\\', '/'); H_ = os.path.dirname(B_); sys.path.insert(0, os.path.dirname(H_) + '/yuna/build')
for k in ('shapes', 'cloth'): sys.modules.pop(k, None)
import shapes; from shapes import *
from mathutils.kdtree import KDTree
W = H_ + '/work'; GAME = os.path.dirname(os.path.dirname(os.path.dirname(H_)))
COAT_C, LINING, PIPING, SHIRT, WHITE, PLATE, SCARF, BLACK, BOOT, SOLE, STRAP, STEEL, SKIN = '55423c', '4c8587', 'd2ccbc', '644a36', 'dcd8cd', 'd6d1c5', 'b8466a', '2b292d', '3d3431', '211d1d', '2f2a2b', 'b4b2ac', 'f3cfb6'

# ---- his figure. height, half width, front, back
TORSO = [(1.010, .136, -.106, .084), (1.035, .137, -.110, .084), (1.06, .139, -.115, .084), (1.11, .138, -.110, .086), (1.16, .140, -.106, .090), (1.21, .145, -.106, .095), (1.26, .151, -.110, .100), (1.31, .156, -.113, .106), (1.36, .158, -.107, .110), (1.41, .148, -.088, .108), (1.45, .115, -.066, .100), (1.48, .082, -.044, .094), (1.505, .068, -.032, .088)]
HIPS = [(.78, .160, -.090, .110), (.82, .163, -.094, .120), (.86, .164, -.098, .120), (.90, .162, -.099, .112), (.94, .157, -.098, .100), (.98, .148, -.100, .090), (1.035, .138, -.103, .080)]
LEG = [(.285, .078, .172, -.018, .094), (.312, .073, .178, -.022, .100), (.330, .062, .187, -.032, .110), (.350, .055, .192, -.040, .115), (.385, .053, .185, -.040, .107), (.44, .054, .174, -.044, .086), (.49, .049, .169, -.058, .083), (.54, .046, .166, -.063, .081), (.60, .041, .164, -.070, .083), (.68, .029, .163, -.081, .085), (.76, .018, .162, -.089, .092), (.82, .010, .162, -.094, .10), (1.04, .008, .150, -.10, .08)]      # inner, outer, front, back
COAT_T = [(.62, .352, -.112, .300), (.70, .333, -.114, .281), (.76, .318, -.115, .262), (.81, .301, -.116, .248), (.86, .282, -.117, .233), (.91, .262, -.118, .217), (.96, .240, -.119, .201), (1.01, .218, -.120, .186), (1.06, .198, -.121, .171), (1.11, .182, -.122, .158), (1.16, .172, -.123, .148), (1.21, .169, -.124, .142), (1.26, .172, -.125, .143), (1.31, .178, -.124, .147), (1.36, .183, -.120, .150), (1.40, .181, -.110, .150), (1.43, .166, -.097, .145), (1.455, .140, -.082, .134), (1.48, .110, -.066, .120), (1.505, .090, -.052, .110)]
EDGE_AT = [(.60, .266), (.633, .257), (.78, .216), (.915, .176), (1.04, .136), (1.162, .096), (1.274, .070), (1.36, .062), (1.43, .062), (1.51, .062)]      # the open front: height, how far from the middle
HEM = [(0, .640), (.10, .656), (.34, .712), (.62, .700), (1, .668)]      # from the front edge round to the middle of the back
SLEEVE = [(-.085, .022, .030, .000), (-.060, .046, .062, .002), (-.030, .060, .074, -.003), (0, .066, .078, -.008), (.05, .063, .076, -.016), (.10, .058, .073, -.021), (.16, .054, .069, -.024), (.22, .053, .068, -.025), (.30, .051, .065, -.022), (.37, .049, .061, -.018), (.42, .048, .058, -.014), (.44, .046, .056, -.013)]      # along the arm: half height, half depth, how far below the bone
table = lambda T, z, k: np.interp(z, [r[0] for r in T], [r[k] for r in T])
def even(T, n):      # the same table without corners between its rows
    T = np.array(T, float); zs = np.linspace(T[0, 0], T[-1, 0], n); q = np.stack([zs] + [np.interp(zs, T[:, 0], T[:, k]) for k in range(1, T.shape[1])], 1); w = max(2, n // 30)
    for _ in range(3): e = np.pad(q[:, 1:], ((w, w), (0, 0)), mode='reflect', reflect_type='odd'); q[:, 1:] = np.stack([np.convolve(e[:, k], np.ones(2 * w + 1) / (2 * w + 1), 'valid') for k in range(e.shape[1])], 1)
    return q
def oval(a, hw, yf, yb, e=.82, cx=0.):      # a rounded-square slice. a: 0 is front, 90 her left
    s, c = np.sin(a), np.cos(a); m, h = (yf + yb) / 2, (yb - yf) / 2; return cx + hw * np.sign(s) * np.abs(s) ** e, m - h * np.sign(c) * np.abs(c) ** e
def folds(a, z, lines, r=.07):      # drawn folds: from (angle, height) to (angle, height), how wide, how high. A crisp ridge with a hollow under it
    out = np.zeros(np.broadcast(a, z).shape)
    for a0, z0, a1, z1, w, h in lines:
        da = (np.degrees(a) - a0 + 180) % 360 - 180; x, y = np.radians(da) * r, z - z0; d = np.array((math.radians(a1 - a0) * r, z1 - z0)); n = d @ d; t = np.clip((x * d[0] + y * d[1]) / n, 0, 1); px, py = x - t * d[0], y - t * d[1]; side = (px * -d[1] + py * d[0]) / math.sqrt(n); far = np.hypot(px, py); k = h * np.clip(np.sin(math.pi * np.clip(t * .9 + .05, 0, 1)), 0, 1) ** .7
        out += k * (np.maximum(0, 1 - far / w) ** 1.4 - .55 * np.exp(-((side + 1.25 * w) / (.7 * w)) ** 2 - (np.maximum(0, far - 1.6 * w) / w) ** 2))
    if out.ndim == 2:
        for _ in range(3): e = np.pad(out, ((1, 1), (0, 0)), 'edge'); out = out * .4 + (e[:-2] + e[2:] + np.roll(out, 1, 1) + np.roll(out, -1, 1)) * .15
    return out * 1.25
def sheet(G, name, colour, weights, closed=False, thick=0., inside=None, both=False, kind='cloth', centre=None, skip=None, hide=None):
    n, m = G.shape[:2]; k = m if closed else m - 1; f = np.array([(i * m + j, i * m + (j + 1) % m, (i + 1) * m + (j + 1) % m, (i + 1) * m + j) for i in range(n - 1) for j in range(k)]); P = G.reshape(-1, 3); c = P[f].mean(1); nor = np.cross(P[f[:, 1]] - P[f[:, 0]], P[f[:, 3]] - P[f[:, 0]]); mid = np.array(centre) if centre is not None else np.repeat(G.mean(1), k, 0)[:len(f)]
    flip = (nor * (c - mid)).sum() < 0; me = bpy.data.meshes.new(name); me.from_pydata([tuple(p) for p in P], [], [tuple(map(int, q[::-1] if flip else q)) for q in f]); o = bpy.data.objects.new(name, me); bpy.context.scene.collection.objects.link(o); uv = np.stack(np.meshgrid(np.linspace(0, 1, m + closed), np.linspace(0, 1, n)), -1); L = me.uv_layers.new(name='along').data
    for p in me.polygons:
        i, j = divmod(p.index, k); q = [(i, j), (i, j + 1), (i + 1, j + 1), (i + 1, j)]
        for l, (a, b) in zip(p.loop_indices, q[::-1] if flip else q): L[l].uv = uv[a, b]
    for q in ('flat', 'edge', 'inside'): me.materials.append(bpy.data.materials.get(q) or bpy.data.materials.new(q))
    b = bmesh.new(); b.from_mesh(me)
    if skip is not None: bmesh.ops.delete(b, geom=[q for q in b.faces if skip(np.array(q.calc_center_median()))], context='FACES')
    bmesh.ops.remove_doubles(b, verts=b.verts, dist=1e-5); b.to_mesh(me); b.free()
    if thick: use(o, 'SOLIDIFY', thickness=thick, offset=-1, use_even_offset=False, material_offset=2, material_offset_rim=1)
    o['inside'] = inside or colour
    if hide is not None:      # surfaces nobody can see
        b = bmesh.new(); b.from_mesh(me); bmesh.ops.delete(b, geom=[q for q in b.faces if hide(np.array(q.calc_center_median()), q.material_index)], context='FACES'); b.to_mesh(me); b.free()
    return done(o, name, None, colour, kind, None, weights=weights, both=both)
def tree_of(*names):      # a kind of piece on both sides, or with _r only the right one
    v, f = [], []
    for o, _ in PARTS:
        if o['of'] in names or o.name in names: k = len(v); v += [tuple(p) for p in points(o)]; f += [tuple(i + k for i in p.vertices) for p in o.data.polygons]
    return BVHTree.FromPolygons(v, f)
def patch(name, tree, outline, at, to, across, up, thick, colour, kind, weights, inset=.0035, both=False, lift=0., rows=(.72, .42, .14), smooth=0):
    """A flat thing laid on cloth: a pocket, pad, buckle or patch. outline: (across, up) in metres round at; to: the way it is pressed on."""
    q = np.array(outline, float); c = q.mean(0); at, to, across, up = (np.array(k, float) for k in (at, unit(np.array(to, float)), unit(np.array(across, float)), unit(np.array(up, float)))); dense = np.vstack([q[i] + (q[(i + 1) % len(q)] - q[i]) * t for i in range(len(q)) for t in np.linspace(0, 1, 5)[:-1]]); size = np.linalg.norm(dense - c, axis=1).mean(); base = {}
    def ground(p):
        w = at + across * p[0] + up * p[1]; h = tree.ray_cast(V(w - to * .25), V(to), .5); return None if h[0] is None else float((np.array(h[0]) - w) @ to)
    pts = [c + (dense - c) * s for s in (1, 1, 1 - inset / size) + tuple(rows)]; G = np.array([[(lambda g: np.nan if g is None else g)(ground(p)) for p in r] for r in pts]); G = np.where(np.isfinite(G), G, np.nanmedian(G)); G = np.minimum(G, np.nanmedian(G) + .035)
    for _ in range(smooth): G = (G + np.roll(G, 1, 1) + np.roll(G, -1, 1)) / 3; G = lerp(G, G.mean(), .12)
    H = [-.006, thick - inset * .6, thick] + [thick] * len(rows); R = [[at + across * p[0] + up * p[1] + to * (g - h - lift) for p, g in zip(r, gr)] for r, gr, h in zip(pts, G, H)]
    return done(loft(R, name), name, None, colour, kind, 0, both=both, weights=weights)
def band(name, tree, centre, axis, front, width, thick, colour, kind, weights, both=False, n=48, tilt=None, reach=.16, tight=6, arc=None):
    """A strap pulled round a limb. arc: only from one angle to another, for open bands."""
    ax = unit(np.array(axis, float)); fr = np.array(front, float); fr = unit(fr - ax * (fr @ ax)); sd = np.cross(ax, fr); A = np.arange(n) * 2 * math.pi / n if arc is None else np.radians(np.linspace(*arc, n)); D = np.cos(A)[:, None] * fr + np.sin(A)[:, None] * sd; C = np.array(centre, float) + ax * (0 if tilt is None else np.array([tilt(a) for a in A]))[..., None] if tilt else np.tile(np.array(centre, float), (n, 1)); r = np.full(n, np.nan)
    for i in range(n):
        for s in (-.8, 0, .8):
            h = tree.ray_cast(V(C[i] + ax * s * width + D[i] * reach), V(-D[i]), reach)
            if h[0]: r[i] = np.nanmax([r[i], reach - h[3]])
    ok = np.isfinite(r); r = np.interp(np.arange(n), np.nonzero(ok)[0], r[ok])
    for _ in range(tight): r = np.maximum(r, (np.roll(r, 1) + np.roll(r, -1)) / 2) if arc is None else np.maximum(r, np.convolve(np.pad(r, 1, 'edge'), [.5, 0, .5], 'valid'))
    prof = [(-1, -.004), (-1, thick - .0012), (-.86, thick), (.86, thick), (1, thick - .0012), (1, -.004)]; R = [[C[i] + D[i] * (r[i] + h) + ax * w * width for w, h in prof] for i in range(n)]
    if arc is None: k = len(prof); o = raw(name, [p for q in R for p in q], [(i * k + j, i * k + (j + 1) % k, ((i + 1) % n) * k + (j + 1) % k, ((i + 1) % n) * k + j) for i in range(n) for j in range(k)])
    else: o = loft(R, name)
    done(o, name, None, colour, kind, 0, both=both, weights=weights); return lambda deg: (C[0] * 0 + (lambda i: C[i] + D[i] * (r[i] + thick))(int(np.argmin(np.abs((np.degrees(A) - deg + 180) % 360 - 180)))), D[int(np.argmin(np.abs((np.degrees(A) - deg + 180) % 360 - 180)))])
def frame_piece(name, at, out, up, w, h, bar, thick, colour, weights, both=False, kind='metal', pin=True):      # a square buckle
    out, up = unit(np.array(out, float)), np.array(up, float); up = unit(up - out * (up @ out)); x = np.cross(up, out); at = np.array(at, float); q = [(-1, -1), (1, -1), (1, 1), (-1, 1)]; ring = lambda a, b, d: [at + x * i * a + up * j * b + out * d for i, j in q]
    v = ring(w, h, 0) + ring(w, h, thick) + ring(w - bar, h - bar, thick) + ring(w - bar, h - bar, 0); f = [(k * 4 + i, k * 4 + (i + 1) % 4, ((k + 1) % 4) * 4 + (i + 1) % 4, ((k + 1) % 4) * 4 + i) for k in range(4) for i in range(4)]; done(raw(name, v, f), name, None, colour, kind, .0006, 1, both=both, weights=weights)
    if pin: done(loft([[at + x * (a * (w - bar * .3)) + up * i * bar * .45 + out * (thick * .5 + j * bar * .5) for i, j in ((-1, -1), (1, -1), (1, 1), (-1, 1))] for a in (-1, 1)]), name + '_pin', None, colour, kind, .0004, 1, both=both, weights=weights)
fixed = lambda bone: (lambda p: {bone: np.ones(len(p))})

# ---- start: his old self, for the skeleton and the head
for o in list(bpy.data.objects): bpy.data.objects.remove(o, do_unlink=True)
for m in list(bpy.data.materials): bpy.data.materials.remove(m)
KEPT = H_ + '/before_outfit.glb'
if not os.path.exists(KEPT): import shutil; shutil.copyfile(H_ + '/body_unfinished.glb', KEPT)
bpy.ops.import_scene.gltf(filepath=KEPT); arm = next(o for o in bpy.data.objects if o.type == 'ARMATURE'); OLD = {o.name: o for o in arm.children if o.type == 'MESH'}
for o in list(bpy.data.objects):
    if o.type == 'MESH' and o.name not in OLD: bpy.data.objects.remove(o)
for o in OLD.values():
    for m in o.modifiers: m.show_viewport = m.show_render = False
at = {b.name: np.array(b.head_local) for b in arm.data.bones}
S0, S1, S2 = at['upperarm_l'], at['lowerarm_l'], at['hand_l']; U = unit(S2 - S0); L1, L2 = float((S1 - S0) @ U), float((S2 - S0) @ U); sx = unit(np.cross(U, (0, 1., 0))); sx = sx if sx[2] > 0 else -sx; sy = np.cross(U, sx); sy = sy if sy[1] < 0 else -sy      # sx: up and out from the arm, sy: forward
def arm_mid(t): return np.stack([np.interp(t, [-.1, 0, L1, L2, L2 + .1], [q[c] for q in (S0 - U * .1, S0, S1, S2, S2 + U * .1)]) for c in range(3)], -1)

# ---- what follows which bone
def spine(p): z = p[:, 2]; a, b, c, n = step(1.00, 1.08, z), step(1.12, 1.22, z), step(1.20, 1.33, z), step(1.475, 1.53, z); return {'pelvis': 1 - a, 'spine_01': a * (1 - b), 'spine_02': b * (1 - c), 'spine_03': c * (1 - n), 'neck_01': n}
def legs(p):
    x, y, z = p.T; up = step(.835, .950, z + .20 * np.maximum(0, y + .02)); left = step(-.024, .024, x); calf = 1 - step(.445, .550, z); foot = 1 - step(.095, .155, z); ball = (1 - step(-.115, -.070, y)) * (z < .15); out = {'pelvis': up}
    for s, k in (('_l', left), ('_r', 1 - left)): d = (1 - up) * k; out['thigh' + s] = d * (1 - calf); out['calf' + s] = d * calf * (1 - foot); out['foot' + s] = d * calf * foot * (1 - ball); out['ball' + s] = d * calf * foot * ball
    return out
def arm_share(p, g=1):      # how much each place follows the arm. Coat, sleeve and shoulder plate all ask this, so they never part
    q = p * (g, 1, 1); t = (q - S0) @ U; below = np.linalg.norm(q - S0 - np.outer(np.clip(t, 0, 1), U), axis=1); return step(-.060, .070, t) * (1 - step(.080, .130, below) * (1 - step(.02, .07, q[:, 0] - S0[0]) * step(1.27, 1.35, q[:, 2]))), t
def torso(p):
    z = p[:, 2]; s1, s2, s3 = step(1.00, 1.07, z), step(1.12, 1.22, z), step(1.20, 1.33, z); w = dict(pelvis=1 - s1, spine_01=s1 * (1 - s2), spine_02=s2 * (1 - s3), spine_03=s3)
    for s, g in (('_l', 1), ('_r', -1)): a, _ = arm_share(p, g); a = a * step(.10, .165, p[:, 0] * g) * step(1.24, 1.33, z); c = step(.06, .15, p[:, 0] * g) * step(1.34, 1.43, z) * .75 * (1 - a); w = {k: v * (1 - a - c) for k, v in w.items()}; w['upperarm' + s] = a; w['clavicle' + s] = c
    return w
def w_sleeve(p):
    w = torso(p); a, t = arm_share(p); on = step(.0, .05, t); el = step(L1 - .050, L1 + .050, t); k = {n: v * (1 - on) if n != 'upperarm_l' else v for n, v in w.items()}; k['upperarm_l'] = k['upperarm_l'] + 1 - sum(k.values()); k['lowerarm_l'] = k['upperarm_l'] * el; k['upperarm_l'] = k['upperarm_l'] * (1 - el); return k
# The coat's own bones, coat0_1, coat0_2 and so on, which the game swings by itself. Angles round (0, .04): 0 front, 90 his left
COAT, COAT_Z, MID = [46, 84, 120, 156, 204, 240, 276, 314], (1.035, .855, .665), np.array((0, .04))
angle_of = lambda x, y: np.degrees(np.arctan2(x, -(y - MID[1]))) % 360
def w_coat(p):
    z = p[:, 2]; out = torso(p); free = step(1.060, .940, z); second = step(.935, .775, z); out = {k: v * (1 - free) for k, v in out.items()}; a = np.clip(angle_of(p[:, 0], p[:, 1]), COAT[0], COAT[-1])
    for i in range(len(COAT)):
        near = np.maximum(0, np.where(a <= COAT[i], 1 - (COAT[i] - a) / (COAT[i] - COAT[i - 1] if i else 99), 1 - (a - COAT[i]) / (COAT[i + 1] - COAT[i] if i < len(COAT) - 1 else 99))); near = near * near * (3 - 2 * near); out[f'coat{i}_1'] = free * near * (1 - second); out[f'coat{i}_2'] = free * near * second
    return out

# ---- the coat's shape, asked by the coat, its piping and its bones: height and how far round (0 the front edge, 1 the middle of the back), and how far off the cloth
CT = even(COAT_T, 140); _cut = {}
def section(z):
    k = round(float(z), 4)
    if k not in _cut:
        hw, yf, yb = (np.interp(k, CT[:, 0], CT[:, c]) for c in (1, 2, 3)); a = np.linspace(0, math.pi, 500); e = np.where(a < math.pi / 2, .62 + .20 * float(step(.90, 1.15, k)), .84); s, c = np.sin(a), np.cos(a); m, h = (yf + yb) / 2, (yb - yf) / 2; x, y = hw * np.maximum(s, 0) ** e, m - h * np.sign(c) * np.abs(c) ** e; xe = np.interp(k, [r[0] for r in EDGE_AT], [r[1] for r in EDGE_AT]); i = int(np.argmax(x > xe)); x, y = np.r_[xe, x[i:]], np.r_[np.interp(xe, x[i - 1:i + 1], y[i - 1:i + 1]), y[i:]]; _cut[k] = (x, y, np.r_[0, np.cumsum(np.hypot(np.diff(x), np.diff(y)))])
    return _cut[k]
COAT_FOLDS = [(62, 1.22, 100, 1.15, .015, .009), (75, 1.135, 118, 1.175, .014, .008), (48, 1.17, 80, 1.10, .015, .007), (150, 1.23, 118, 1.165, .015, .008), (165, 1.125, 128, 1.09, .015, .007), (60, 1.33, 84, 1.25, .014, .008), (132, 1.36, 112, 1.27, .015, .008), (152, 1.37, 146, 1.26, .013, .005), (62, 1.03, 70, .90, .018, .007), (104, 1.06, 112, .90, .020, .008), (138, 1.05, 142, .87, .019, .008), (84, .98, 88, .82, .018, .006)]
def coat_at(Z, S, lift=0., metres=False):      # Z, S: grids. metres: S is a distance from the front edge
    P = np.zeros((*Z.shape, 3)); N = np.zeros_like(P)
    for i in np.ndindex(Z.shape):
        x, y, s = section(Z[i]); d = S[i] if metres else S[i] * s[-1]; q = lambda k: np.array((np.interp(k, s, x), np.interp(k, s, y), 0)); P[i] = q(d) + (0, 0, Z[i]); t = q(min(d + .01, s[-1])) - q(max(d - .01, 0)); N[i] = unit(np.array((-t[1] * -1, -t[0], 0)) * 1.)
    N = np.where(((P - (0, MID[1], 0)) * (1, 1, 0) * N).sum(-1, keepdims=True) < 0, -N, N); a = np.radians(angle_of(P[..., 0], P[..., 1])); z = P[..., 2]; f = folds(a, z, COAT_FOLDS, .19); low = step(.98, .66, z); w = np.degrees(a); ripple = np.cos((w - 100) / 38 * 2 * math.pi) * step(60, 84, w) * step(180, 166, w); f = f + .011 * low * ripple; edge = step(0, .035, P[..., 0] - np.interp(z, [r[0] for r in EDGE_AT], [r[1] for r in EDGE_AT])); back = step(180, 170, w) * .8 + .2; P = P + N * (f * edge * back + lift)[..., None]
    P[..., 0] = np.maximum(P[..., 0], 0); P[..., 0] += .016 * step(.86, .69, z) * step(168, 180, w)      # the vent
    return P
def hem_of(s): return np.interp(s, *np.array(even(HEM, 60)).T)
def level(zs, s): return zs + (hem_of(s) - HEM[0][1]) * (1 - np.clip((zs - HEM[0][1]) / (1.02 - HEM[0][1]), 0, 1)) ** 1.0

bpy.context.view_layer.objects.active = arm; arm.hide_set(False); arm.select_set(True); bpy.ops.object.mode_set(mode='EDIT'); eb = arm.data.edit_bones
for b in [b for b in eb if b.name.startswith('coat')]: eb.remove(b)
for i_, a_ in enumerate(COAT):
    g_, w_ = (1, a_) if a_ <= 180 else (-1, 360 - a_); ring = []
    for z_ in COAT_Z: x_, y_, _s = section(z_); k_ = int(np.argmin(np.abs(angle_of(x_, y_) - w_))); ring.append(V((g_ * float(x_[k_]), float(y_[k_]), z_)))
    last = eb['pelvis']
    for k_ in (0, 1): b = eb.new(f'coat{i_}_{k_ + 1}'); b.head, b.tail, b.parent, last = ring[k_], ring[k_ + 1], last, b
bpy.ops.object.mode_set(mode='OBJECT'); scene = bpy.context.scene

# ---- the approved head: his hair stays the mesh it was; headband, eyepatch and earrings only get a place in the new picture
def old_head():
    b_ = OLD['Body']; z_ = np.load(B_ + '/head.npz'); ob = {}
    mids = np.array([q.center for q in b_.data.polygons]); near = {}
    for k in ('hair', 'trim'):
        t = KDTree(len(z_[k])); [t.insert(V(q), i) for i, q in enumerate(z_[k].astype(float))]; t.balance(); near[k] = np.array([t.find(V(q))[2] for q in mids]) < 2e-5
    for k, name in (('hair', 'Hair'), ('trim', 'headgear')):
        o = b_.copy(); o.data = b_.data.copy(); scene.collection.objects.link(o); o.name = name; o.data.name = name; b = bmesh.new(); b.from_mesh(o.data); b.faces.ensure_lookup_table(); bmesh.ops.delete(b, geom=[b.faces[int(i)] for i in np.nonzero(~near[k])[0]], context='FACES'); b.to_mesh(o.data); b.free(); ob[k] = o
    OLD['Hair'] = ob['hair']; o = ob['trim']; o.parent = None; [o.modifiers.remove(m) for m in list(o.modifiers)]; o.vertex_groups.clear(); uv = np.empty(len(o.data.loops) * 2, np.float32); o.data.uv_layers['UVMap'].data.foreach_get('uv', uv); o.data.uv_layers.new(name='along').data.foreach_set('uv', uv); o.data.polygons.foreach_set('material_index', np.zeros(len(o.data.polygons), np.int32)); done(o, 'headgear', 'Head', '3f7f5f', 'cloth', None, both=False); print('LOOK head kept', near['hair'].sum(), near['trim'].sum())
old_head()

# ---- shirt
def grid_of(fn, As, Zs): return np.array([np.stack([*fn(As, z), np.full(len(As), z)], -1) for z in Zs])
def shirt():
    T = even(TORSO, 100); m = 96; As = np.arange(m) * 2 * math.pi / m; zs = np.linspace(1.012, 1.503, 74)
    def f_(a, z): hw, yf, yb = (np.interp(z, T[:, 0], T[:, k]) for k in (1, 2, 3)); x, y = oval(a, hw, yf, yb, .86); fr = np.cos(a) > 0; return x, y + fr * (.0028 * np.exp(-(x / .016) ** 2) * step(1.16, 1.24, z) * step(1.40, 1.34, z) - .004 * np.exp(-((np.abs(x) - .062) / .05) ** 2 - ((z - 1.305) / .045) ** 2))
    G = grid_of(f_, As, zs); L = [(-58, 1.115, -6, 1.075, .011, .008), (52, 1.13, -4, 1.098, .011, .008), (40, 1.075, 4, 1.052, .009, .006), (-40, 1.17, 6, 1.128, .011, .006), (46, 1.225, 14, 1.16, .012, .006), (-50, 1.27, -22, 1.20, .012, .005), (-20, 1.06, 18, 1.045, .008, .005)]; f = folds(np.broadcast_to(As, G.shape[:2]), G[..., 2], L, .12); G = G + unit((G - G.mean(1, keepdims=True)) * (1, 1, 0)) * f[..., None]
    sheet(G, 'shirt', SHIRT, spine, closed=True, thick=.003, inside='3f2e24', hide=lambda c, k: c[1] > .045 and c[2] < 1.44 or k == 2 or c[2] < 1.44 and abs(c[0]) > np.interp(c[2], [q[0] for q in EDGE_AT], [q[1] for q in EDGE_AT]) + .032)      # the coat always covers the rest
shirt()

# ---- trousers
LEG_FOLDS = [(25, .845, 78, .790, .013, .008), (-38, .850, 24, .815, .013, .008), (12, .800, 60, .760, .011, .006), (200, .835, 150, .795, .014, .008), (165, .770, 118, .745, .012, .006), (140, .545, 215, .522, .012, .010), (205, .508, 135, .482, .013, .011), (145, .462, 220, .445, .012, .009), (240, .565, 300, .545, .010, .006), (60, .590, 108, .555, .011, .007), (58, .440, 122, .405, .013, .009), (-62, .432, -12, .400, .012, .008), (20, .392, 98, .362, .013, .011), (-20, .385, -92, .358, .013, .011), (130, .388, 200, .362, .013, .011), (70, .352, 5, .336, .010, .008), (-100, .350, -170, .338, .010, .008), (30, .665, 72, .610, .012, .005), (-70, .70, -40, .63, .012, .005)]
def trousers():
    m = 72; F_ = np.arange(m) * 2 * math.pi / m; zs = np.r_[np.linspace(1.034, .86, 30), np.linspace(.852, .58, 44), np.linspace(.572, .286, 62)]; L, Hp = even(LEG, 130), even(HIPS, 70); G = np.zeros((len(zs), m, 3))
    for i, z in enumerate(zs):
        xi, xo, yf, yb = (np.interp(z, L[:, 0], L[:, k]) for k in (1, 2, 3, 4)); x, y = oval(F_, (xo - xi) / 2, yf, yb, .90, (xi + xo) / 2); b = float(step(.785, .835, z))
        if b > 0:      # above the crotch both legs share one pair of hips
            hw, hf, hb = (np.interp(z, Hp[:, 0], Hp[:, k]) for k in (1, 2, 3)); d = (np.degrees(F_) + 30) % 360; outer = d <= 240; h = np.radians(np.clip(d / 240 * 180, 0, 180)); hx, hy = oval(h, hw, hf, hb, .88); t = np.clip((d - 240) / 120, 0, 1); hx = np.where(outer, hx, 0); hy = np.where(outer, hy, hb + (hf - hb) * t); seat = .006 * np.exp(-((z - .875) / .045) ** 2) * np.exp(-((hx - .075) / .05) ** 2) * (hy > .03); hy = hy + seat - .008 * (hy > .03) * np.exp(-(hx / .012) ** 2) * step(.95, .89, z); x, y = lerp(x, hx, b), lerp(y, hy, b)
        x = np.maximum(x, .0055 * float(step(.805, .785, z))); G[i] = np.stack([x, y, np.full(m, z)], 1)
    c = G.mean(1, keepdims=True); out = unit((G - c) * (1, 1, 0)); f = folds(np.broadcast_to(F_, G.shape[:2]), G[..., 2], LEG_FOLDS); f = np.where((G[..., 0] < .012) & (G[..., 2] > .76), 0, f); G = G + out * f[..., None]; G[..., 0] = np.where(G[..., 2] > .80, np.maximum(G[..., 0], 0), np.maximum(G[..., 0], .003)); sheet(G, 'trousers_l', WHITE, legs, closed=True, both=True, skip=lambda c_: c_[0] < .0008 and c_[2] > .832)
trousers()
LEGS = tree_of('trousers_l'); leg_mid = lambda z: np.array([(table(LEG, z, 1) + table(LEG, z, 2)) / 2, (table(LEG, z, 3) + table(LEG, z, 4)) / 2, z]); WAIST = tree_of('trousers_l', 'shirt')
belt = band('belt', WAIST, (0, -.01, 1.016), (0, 0, 1), (0, -1, 0), .0200, .0052, BLACK, 'leather', fixed('pelvis'), n=80, reach=.24, tight=14)
for i, a in enumerate((30, -30, 62, -62, 118, -118)):
    p, d = belt(a); t = np.cross((0, 0, 1), d); done(loft([[p + t * i_ * .0065 + d * j_ + np.array((0, 0, z)) for i_, j_ in ((-1, -.004), (1, -.004), (1, .003), (-1, .003))] for z in (-.027, .027)]), f'loop{i}', None, 'c9c4b8', 'cloth', .0012, 1, both=False, weights=fixed('pelvis'))
p, d = belt(0); frame_piece('buckle', p - d * .001, d, (0, 0, 1), .0265, .0245, .0060, .0062, STEEL, fixed('pelvis'))
R_ = tree_of('trousers_r')
for i, z in enumerate((.735, .662)): band(f'thigh_strap{i}', R_, leg_mid(z) * (-1, 1, 1), (0, 0, 1), (0, -1, 0), .0150, .0045, STRAP, 'leather', legs, n=48, tilt=lambda a: .007 * math.sin(a), reach=.14)
def box(name, x0, x1, y0, y1, z0, z1, colour, weights, taper=.0, kind='leather', w=.0035): q = [[(x0, y0 + taper * k, z), (x1, y0 + taper * k + .002, z), (x1, y1 - taper * k - .002, z), (x0, y1 - taper * k, z)] for z, k in ((z0, 1), (z0 + (z1 - z0) * .3, .4), (z1, 0))]; return done(loft(q), name, None, colour, kind, w, 2, both=False, weights=weights)
box('pouch', -.150, -.200, -.040, .042, .628, .770, '383132', fixed('thigh_r'), .006); box('pouch_flap', -.156, -.2045, -.044, .046, .720, .780, '443b3a', fixed('thigh_r'), 0); done(turned([(0, .0068), (.7, .0062), (1, .004)], (-.203, .001, .732), (-.2085, .001, .732), 12), 'pouch_button', 'thigh_r', STEEL, 'metal', None, both=False)

# ---- boots
FOOT = [(.106, .026, .070), (.100, .038, .098), (.086, .045, .118), (.058, .048, .130), (.028, .049, .134), (-.002, .049, .130), (-.031, .050, .112), (-.058, .052, .091), (-.086, .0535, .078), (-.112, .052, .070), (-.133, .046, .062), (-.149, .034, .052), (-.157, .018, .041)]      # from heel to toe: y, half width, how high
foot_x = lambda y: .131 + .30 * (.03 - np.minimum(y, .06)) * step(.075, -.03, y); FT = np.array(FOOT)[::-1]
def foot_ring(y, grow=0., low=.022, n=22): w, t = np.interp(y, FT[:, 0], FT[:, 1]) + grow, np.interp(y, FT[:, 0], FT[:, 2]) + grow; a = np.linspace(0, math.pi, n); e = .72; return [(foot_x(y) + w * np.sign(math.cos(k)) * abs(math.cos(k)) ** e, y, low + (t - low) * abs(math.sin(k)) ** (e * 1.1)) for k in a]
ys = np.r_[np.linspace(.106, .086, 7), np.linspace(.075, -.12, 24), np.linspace(-.128, -.157, 9)]; done(loft([foot_ring(y) for y in ys]), 'boot_l', None, BOOT, 'boot', None, weights=legs)
yc = np.r_[-.092, -.0925, np.linspace(-.096, -.124, 7), np.linspace(-.132, -.1585, 9)]; done(loft([foot_ring(y, .0008 if i == 0 else .0034 - (.001 if y < -.145 else 0)) for i, y in enumerate(yc)]), 'toecap_l', None, '463c38', 'boot', None, weights=legs)
SHAFT = [(.098, .046, .056, .132, .042), (.130, .0435, .054, .132, .040), (.17, .0445, .056, .131, .036), (.22, .048, .061, .129, .036), (.27, .052, .065, .127, .037), (.322, .055, .068, .125, .038)]      # height, half width, half depth, middle x and y
def tube(zs, As, grow=0.): T = np.array(SHAFT); q = [np.interp(zs, T[:, 0], T[:, k]) for k in (1, 2, 3, 4)]; return np.array([np.stack([*oval(As, hw + grow, cy - hd - grow, cy + hd + grow, .92, cx), np.full(len(As), z)], 1) for z, hw, hd, cx, cy in zip(zs, *q)])
def shaft():
    m = 44; As = np.arange(m) * 2 * math.pi / m; G = tube(np.linspace(.098, .322, 36), As); c = G.mean(1, keepdims=True); G = G + unit(G - c) * folds(np.broadcast_to(As, G.shape[:2]), G[..., 2], [(50, .150, 130, .130, .010, .007), (-50, .154, -130, .134, .010, .007), (30, .182, 110, .160, .010, .006), (-35, .186, -120, .164, .010, .006), (150, .170, 210, .166, .009, .005), (140, .215, 200, .200, .011, .005)], .055)[..., None]; sheet(G, 'shaft_l', BOOT, legs, closed=True, thick=.004, inside='2b2422', both=True, kind='boot')
    m = 72; As = np.arange(m) * 2 * math.pi / m; w = np.degrees((As + math.pi) % (2 * math.pi) - math.pi); low = .262 + .034 * np.exp(-(np.abs(w) / 15) ** 1.6) + .004 * np.cos(As * 2); rows = []      # the cuff is folded down, with a notch in front
    for t, g in ((-.10, .003), (0, .0075), (.10, .0105), (.35, .0115), (.7, .013), (1, .0145)): z = .324 - np.maximum(t, 0) * (.324 - low) - (.014 if t < 0 else 0); G = np.stack([tube(np.array([k]), np.array([a, a]), g)[0, 0] for k, a in zip(z, As)]); rows.append(G)
    sheet(np.array(rows), 'boot_cuff_l', '4a3f3b', legs, closed=True, thick=.0045, inside='2b2422', both=True, kind='boot')
shaft(); BT = tree_of('shaft_l', 'boot_l', 'toecap_l')
def sole(name, y0, y1, z0, z1, grow, colour, w=.0015):
    q = np.linspace(y0, y1, 26); o = [(foot_x(y) + np.interp(y, FT[:, 0], FT[:, 1]) + grow, y) for y in q] + [(foot_x(y) - np.interp(y, FT[:, 0], FT[:, 1]) - grow, y) for y in q[::-1]]; return done(slab(o, 'z', z0, z1), name, None, colour, 'sole', w, 1, weights=legs)
sole('sole_edge_l', .109, -.161, .019, .029, .0045, '332c2a'); sole('heel_l', .109, .040, .0, .020, .0035, SOLE); sole('tread_l', .012, -.160, .0, .020, .0030, SOLE)

# ---- the long coat: two halves that meet in the seam down his back, open below it
def coat():
    n, m = 92, 62; zs = np.r_[np.linspace(HEM[0][1], 1.02, 44), np.linspace(1.03, 1.505, n - 44)]; s = np.linspace(0, 1, m); Z = np.stack([level(z, s) for z in zs]); G = coat_at(Z, np.broadcast_to(s, Z.shape)); hide = lambda c, k: k == 2 and c[2] > 1.18 and c[1] > -.06 or k == 1 and c[0] < .006 and c[2] > .84 and c[1] > 0 or c[2] > 1.475
    sheet(G, 'coat_l', COAT_C, w_coat, thick=.0055, inside=LINING, both=True, centre=(0, .04, 1.0), hide=hide)
    zs = np.linspace(HEM[0][1] + .002, 1.49, 100); d = np.array([.0145, .0145, .012, .007, .002, -.0005, -.0005]); lift = np.array([-.001, .0022, .0032, .0034, .0030, .0010, -.0068]); Z = np.repeat(zs[:, None], 7, 1); G = coat_at(Z, np.broadcast_to(np.maximum(d, 0), Z.shape), 0, True); O = coat_at(Z, np.broadcast_to(np.maximum(d, 0), Z.shape), 1., True) - G; G = G + O * lift[:, None] if False else G + unit(O) * lift[None, :, None]; G[:, 5:, 0] -= .0022; sheet(G, 'piping_l', PIPING, w_coat, both=True, centre=(.0, .3, 1.0))      # pale binding along the open front
    s = np.linspace(.012, .994, 60); hz = level(np.full(60, HEM[0][1]), s); G = np.stack([coat_at((hz + dz)[None], s[None], l)[0] for dz, l in ((.016, -.001), (.016, .0020), (.008, .0028), (.0005, .0022), (-.0015, -.002), (-.0005, -.0068))]); sheet(G, 'hem_l', '453530', w_coat, both=True, centre=(0, .04, 2.0))
coat(); JT = tree_of('coat_l')
# half belt on his back, slanted hip pockets, breast pocket with its emblem
g = band('half_belt', JT, (0, .0, 1.150), (0, 0, 1), (0, -1, 0), .0190, .0055, '46362f', 'leather', w_coat, n=40, reach=.30, tight=2, arc=(141, 219))
for i, a in enumerate((149, 211)): p, d = g(a); done(turned([(0, .0100), (.55, .0098), (.8, .0082), (1, .0050)], p - d * .001, p + d * .0045, 16), f'belt_button{i}', None, STEEL, 'metal', None, both=False, weights=w_coat)
HIP = dict(weights=w_coat, rows=(.5,)); hx, hy = [float(v) for v in coat_at(np.array([[1.005]]), np.array([[.24]]))[0, 0, :2]]; hd = unit(np.array((hx, hy - MID[1], 0)) * (1, 1.2, 0)); patch('welt_l', JT, [(-.030, .038), (-.017, .043), (.030, -.036), (.017, -.041)], (hx, hy, 1.005), -hd, np.cross((0, 0, 1), hd), (0, 0, 1), .0050, PIPING, 'cloth', inset=.0015, both=True, **HIP)
PX, PZ = .124, 1.292; patch('breast_pocket', JT, [(-.034, .062), (.034, .055), (.034, -.058), (-.022, -.062), (-.034, -.050)], (PX, -.12, PZ), (-.36, 1, 0), (1, .36, 0), (0, 0, 1), .0055, '5a463f', 'cloth', w_coat, .002, smooth=6)
PT = tree_of('breast_pocket')
def on_pocket(x, z, off=.0): h = PT.ray_cast(V((x, -.4, z)), V((0, 1, 0))); return np.array(h[0]) - (0, off, 0) if h[0] else np.array((x, -.128 - off, z))
def turned_line(L, r, n=6, ring=False): L = np.asarray(L, float); t = unit(np.gradient(L, axis=0)); u = unit(np.cross(t, (.3, 1, .2))); v = np.cross(t, u); r = np.broadcast_to(r, len(L)); return loft([[p + (a * math.cos(k * 2 * math.pi / n) + b * math.sin(k * 2 * math.pi / n)) * q for k in range(n)] for p, a, b, q in zip(L, u, v, r)])
EM = dict(both=False, weights=w_coat); EX, EZ = PX - .002, PZ + .008
done(turned_line([on_pocket(EX, z, .0035) for z in np.linspace(EZ + .046, EZ - .056, 14)], [.0012, .0034, .0024, .0024, .0040, .0024, .0024, .0024, .0024, .0040, .0024, .0024, .0034, .0012]), 'emblem_staff', None, STEEL, 'metal', None, **EM)
done(turned_line([on_pocket(x, EZ + .004, .0032) for x in np.linspace(EX - .025, EX + .025, 9)], [.0034, .0022, .0022, .0022, .0022, .0022, .0022, .0022, .0034]), 'emblem_bar', None, STEEL, 'metal', None, **EM)
for i, (rx, rz, w_) in enumerate(((.0155, .0235, .0024), (.0080, .0135, .0018))): done(turned_line([on_pocket(EX + rx * math.sin(a), EZ + .004 + rz * math.cos(a), .0045) for a in np.linspace(0, 2 * math.pi, 26)], w_), f'emblem_ring{i}', None, STEEL, 'metal', None, **EM)

# ---- sleeves with folded white cuffs
S_FOLDS = [(100, .060, 175, .100, .014, .009), (75, .120, 150, .150, .013, .008), (-100, .085, -170, .115, .014, .009), (60, .190, 140, .205, .013, .010), (170, .180, 240, .200, .012, .011), (150, .222, 95, .245, .013, .011), (200, .235, 268, .255, .013, .010), (20, .255, 85, .285, .013, .009), (-15, .290, -85, .270, .013, .009), (105, .305, 170, .325, .013, .010), (-110, .315, -175, .338, .013, .010), (30, .345, 100, .365, .012, .009), (-30, .360, -100, .372, .012, .008), (110, .372, 200, .380, .010, .007)]
SL = even(SLEEVE, 90); arm_c = lambda t: arm_mid(t) + sx * np.interp(t, SL[:, 0], SL[:, 3])
def tube_arm(ts, As, grow): return np.array([arm_c(t) + sx * (np.cos(As) * (np.interp(t, SL[:, 0], SL[:, 1]) + g))[:, None] + sy * (np.sin(As) * (np.interp(t, SL[:, 0], SL[:, 2]) + g))[:, None] for t, g in zip(ts, grow)])
def sleeves():
    m = 52; As = np.arange(m) * 2 * math.pi / m; ts = np.linspace(-.085, .432, 76); G = tube_arm(ts, As, ts * 0); f = folds(np.broadcast_to(As, G.shape[:2]), np.broadcast_to(ts[:, None], G.shape[:2]), S_FOLDS, .064); G = G + unit(G - G.mean(1, keepdims=True)) * f[..., None]; sheet(G, 'sleeve_l', COAT_C, w_sleeve, closed=True, both=True)
    ts = np.array([.420, .392, .3885, .3865, .388, .394, .43, .466, .4705, .4715, .468, .455, .43]); gr = np.array([.001, .003, .006, .0080, .0100, .0110, .0118, .0126, .0120, .0095, .0070, .0055, .0050]); G = tube_arm(ts, As, gr); sheet(G, 'cuff_l', WHITE, w_sleeve, closed=True, both=True, centre=tuple(arm_c(.43) + 0) if False else None)
sleeves(); ST = tree_of('sleeve_l')
# ---- shoulder plates, laid over coat and sleeve
def plate():
    ts = np.linspace(-.105, .122, 34); half = np.interp(ts, [-.105, -.06, 0, .06, .09, .122], [58, 72, 80, 78, 66, 40]); u = np.linspace(-1, 1, 41); R = np.zeros((34, 41)); C, D = np.zeros((34, 3)), np.zeros((34, 41, 3))
    for i, t in enumerate(ts):
        up = unit(lerp(np.array((.10, 0, 1.)), sx, float(step(-.09, .04, t)))); C[i] = arm_c(t) if t >= 0 else S0 + np.array((1., 0, -.03)) * t + sx * SL[np.argmin(abs(SL[:, 0])), 3] - np.array((0, 0, .02)) * min(1, -t / .06)
        for j, k in enumerate(u):
            a = math.radians(k * half[i]); d = up * math.cos(a) + np.array((0, -1, 0)) * math.sin(a); D[i, j] = d; r = [.24 - h[3] for h in (q.ray_cast(V(C[i] + d * .24), V(-d), .24) for q in (JT, ST)) if h[0]]; R[i, j] = max(r) if r else np.nan
    R = np.where(np.isfinite(R), R, np.nanmedian(R)); low = R.copy()
    for _ in range(30): e = np.pad(R, 1, 'edge'); R = np.maximum(low, (e[:-2, 1:-1] + e[2:, 1:-1] + e[1:-1, :-2] + e[1:-1, 2:]) / 4)
    for _ in range(6): e = np.pad(R, 1, 'edge'); R = R * .4 + (e[:-2, 1:-1] + e[2:, 1:-1] + e[1:-1, :-2] + e[1:-1, 2:]) * .15
    v = np.linspace(0, 1, 34)[:, None]; rim = np.minimum(np.minimum(1 - np.abs(u)[None], .5) * 5, np.minimum(1 - v, .3) * 7); R = R + .0085 + .0045 * step(0, 1, rim) + .0030 * (rim < .42); G = C[:, None] + D * R[..., None]; sheet(G, 'plate_l', PLATE, w_sleeve, thick=.0065, inside='6d655f', both=True, kind='plate', centre=tuple(S0 - np.array((.02, 0, .05))))
plate()

# ---- the high collar, open in front
def collar():
    A_ = np.radians(np.linspace(30, 330, 101)); w = np.degrees(np.minimum(A_, 2 * math.pi - A_)); top = np.interp(w, [30, 60, 110, 180], [1.553, 1.566, 1.583, 1.592]); rows = []
    for t in np.linspace(0, 1, 12): z = 1.452 + (top - 1.452) * t; g = .003 * math.sin(math.pi * t) + .006 * t; rows.append(np.stack([*oval(A_, .097 + g, -.066 - g, .110 + g * .7, .92), z], -1))
    sheet(np.array(rows), 'collar', BLACK, lambda p: (lambda n: {'spine_03': 1 - n, 'neck_01': n})(.40 * step(1.48, 1.57, p[:, 2])), thick=.0058, inside='3b373b', centre=(0, .02, 1.5))
collar(); CO = tree_of('collar')
w_col = lambda p: (lambda n: {'spine_03': 1 - n, 'neck_01': n})(.40 * step(1.48, 1.57, p[:, 2]))
for g_, s_ in ((1, 'l'), (-1, 'r')):
    a = np.array((g_ * .72, -.694, 0)); h = CO.ray_cast(V(np.array((0, .02, 1.537)) + a * .3), V(-a), .3); q = np.array(h[0]); patch(f'collar_tab_{s_}', CO, [(-.010, .017), (.010, .017), (.010, -.017), (-.010, -.017)], q, -a, np.cross((0, 0, 1), a), (0, 0, 1), .0045, STEEL, 'metal', w_col, .0015, rows=(.5,))

# ---- the scarf: wound round, its folds lying over each other like shingles, and two ends hanging down his back
def w_scarf(p): side = step(.07, .16, np.abs(p[:, 0])) * .18; return {'spine_03': 1 - side, 'clavicle_l': side * (p[:, 0] > 0), 'clavicle_r': side * (p[:, 0] <= 0)}
PLT = tree_of('plate_l')
WRAP = [(0, 1.476, 1.500, 1.392), (35, 1.492, 1.516, 1.408), (75, 1.512, 1.540, 1.474), (120, 1.520, 1.550, 1.470), (180, 1.522, 1.552, 1.440)]      # angle, height of its inner foot, crest and lower edge
def scarf():
    m, n = 144, 60; As = np.arange(m) * 2 * math.pi / m; w = np.degrees(np.minimum(As, 2 * math.pi - As)); foot, crest, low = (np.convolve(np.pad(np.interp(w, [r[0] for r in WRAP], [r[k] for r in WRAP]), 6, 'wrap'), np.ones(13) / 13, 'valid') for k in (1, 2, 3)); low = low + .006 * np.sin(As * 2 + .8); inner = np.stack(oval(As, .108, -.080, .121, .95), -1); top = np.stack(oval(As, .122, -.099, .133, .95), -1); belly = np.stack(oval(As, .152, -.146, .160, .95), -1); rim = np.stack(oval(As, .155, -.144, .160, .95), -1); G = np.zeros((n, m, 3)); tt = np.linspace(0, 1, n)
    for i, t in enumerate(tt):
        if t < .12: q = t / .12; xy, z = lerp(inner, top, q ** 1.5), lerp(foot, crest, math.sin(q * math.pi / 2))
        else: q = (t - .12) / .88; b = q * q * 0 + (1 - (1 - q) ** 2); xy = lerp(top, belly, min(1, b * 1.25)) if q < .553 else lerp(belly, rim, (q - .553) / .447); z = lerp(crest, low, q ** 1.12)
        G[i] = np.stack([xy[:, 0], xy[:, 1], z], -1)
    out = unit(G - np.stack([G[..., 0] * .15, G[..., 1] * .15 + .012, G[..., 2] * 0 + 1.44], -1)); T = np.broadcast_to(tt[:, None], (n, m)); turn = np.broadcast_to(As, (n, m)); slant = .46 * np.sin(turn - .5) + .16 * np.sin(2 * turn + 1.1) + .05 * np.sin(5 * turn); q = np.clip((T - .12) / .88, 0, 1); ph = q * 2.3 + slant; fr = ph - np.floor(ph); shingle = .021 * (fr ** 1.25) * (1 - step(.90, 1., fr)) * step(0, .16, q) * (1 - step(.93, 1, q)); fine_ = .0014 * np.sin((q * 5 + slant * 2.6 + .18 * np.sin(3 * turn)) * 2 * math.pi) * step(.0, .2, q); G = G + out * (shingle + fine_)[..., None]
    for _ in range(1): e = np.pad(G, ((1, 1), (0, 0), (0, 0)), 'edge'); G = G * .6 + (e[:-2] + e[2:] + np.roll(G, 1, 1) + np.roll(G, -1, 1)) * .1
    H = np.array((0, .012, 1.24))      # it lies on coat, plates and collar, never through them
    d = G - H; far = np.linalg.norm(d, axis=-1); d /= far[..., None]; need = np.zeros_like(far)
    for i in range(int(n * .14), n):
        for j in range(m):
            for t in (JT, ST, PLT):
                h = t.ray_cast(V(H + d[i, j] * .6), V(-d[i, j]), .5)
                if h[0]: need[i, j] = max(need[i, j], .6 - h[3] + .006)
    lift = np.maximum(need - far, 0)
    for _ in range(8): e = np.pad(lift, ((1, 1), (0, 0)), 'edge'); lift = np.maximum(lift, (e[:-2] + e[2:] + np.roll(lift, 1, 1) + np.roll(lift, -1, 1)) / 4)
    G = H + d * (far + lift)[..., None]; e = G[-1]; inw = unit((H - e) * (1, 1, 0)); G = np.concatenate([G, [e + inw * .006 - (0, 0, .004), e + inw * .022 + (0, 0, .004)]]); sheet(G, 'scarf', SCARF, w_scarf, closed=True, kind='scarf', centre=(0, .012, 1.40))
scarf()
SB = [float(at[f'scarf_{i}'][2]) for i in (1, 2, 3, 4)]
def w_tail(p): z = p[:, 2]; a, b, c, e = step(1.475, 1.43, z), step(SB[1] + .05, SB[1] - .05, z), step(SB[2] + .05, SB[2] - .05, z), step(SB[3] + .05, SB[3] - .05, z); return {'spine_03': 1 - a, 'scarf_1': a * (1 - b), 'scarf_2': a * b * (1 - c), 'scarf_3': a * b * c * (1 - e), 'scarf_4': a * b * c * e}
def tail(name, line, wide, seed, cut):
    n, m = 56, 25; L = curve(line, n); t = np.linspace(0, 1, n)[:, None]; u = np.linspace(-1, 1, m)[None]; wd = np.interp(t, [0, .12, .5, 1], [wide * .55, wide * .8, wide * .95, wide * 1.12]) / 2; side = unit(np.array((1., .22, 0))); back = np.array((-.22, 1., 0)); ph = u * 1.0 + .35 * np.sin(t * 5 + seed) + seed; f_ = ph - np.floor(ph); pleat = .017 * (f_ ** 1.3) * (1 - step(.86, 1, f_)) * (1 - .45 * t); wave = .010 * np.sin(t * 7 + u * .8 + seed) * t; G = L[:, None] + side * (u * wd)[..., None] + back * (pleat + wave)[..., None]; G[..., 2] -= (t ** 6 * cut * u); need = 0
    for i in range(n):
        for j in range(m):
            h = JT.ray_cast(V((G[i, j, 0], .6, G[i, j, 2])), V((0, -1, 0)), .6)
            if h[0]: G[i, j, 1] = max(G[i, j, 1], h[0].y + .008 + (.012 if seed < 1 else 0))
    for _ in range(2): e = np.pad(G[..., 1], 1, 'edge'); G[..., 1] = G[..., 1] * .5 + (e[:-2, 1:-1] + e[2:, 1:-1] + e[1:-1, :-2] + e[1:-1, 2:]) * .125
    sheet(G, name, SCARF, w_tail, thick=.0038, inside='9c3c60', kind='scarf', centre=(0, -.5, 1.2))
tail('tail_long', [(-.088, .128, 1.500), (-.106, .146, 1.455), (-.130, .178, 1.36), (-.160, .186, 1.24), (-.196, .200, 1.12), (-.240, .222, 1.02), (-.280, .240, .945)], .105, .3, .030)
tail('tail_short', [(-.060, .126, 1.495), (-.072, .142, 1.450), (-.084, .160, 1.36), (-.100, .162, 1.26), (-.122, .176, 1.155), (-.140, .190, 1.09)], .092, 1.45, -.026)

# ---- hands: real hands from the kit, bent to his own finger joints
def hands():
    before = set(bpy.data.objects); bpy.ops.import_scene.gltf(filepath=GAME + '/tools/character_kit/base/face.glb'); new = [o for o in bpy.data.objects if o not in before]; arm_ = next(o for o in new if o.type == 'ARMATURE'); body = next(o for o in new if o.type == 'MESH' and o.name.startswith('Body')); of = {b.name: np.array(arm_.matrix_world @ b.head_local) for b in arm_.data.bones}
    g0 = of['J_Bip_L_Hand']; P = np.array([body.matrix_world @ v.co for v in body.data.vertices]); names = {g.index: g.name for g in body.vertex_groups}; skin = {v for p in body.data.polygons if 'Body_00' in body.data.materials[p.material_index].name for v in p.vertices}; keep = np.array([i in skin for i in range(len(P))]) & (P[:, 0] > g0[0] - .045); idx = np.nonzero(keep)[0]; back = {a: i for i, a in enumerate(idx)}
    fr = lambda h, m_, i_, p_: (lambda x, z: np.stack([x, np.cross(z, x), z], 1))(unit(m_ - h), unit(np.cross(unit(m_ - h), p_ - i_))); F0 = fr(g0, of['J_Bip_L_Middle1'], of['J_Bip_L_Index1'], of['J_Bip_L_Little1']); F1 = fr(at['hand_l'], at['middle_01_l'], at['index_01_l'], at['pinky_01_l']); k = np.linalg.norm(at['middle_01_l'] - at['hand_l']) / np.linalg.norm(of['J_Bip_L_Middle1'] - g0); k = min(max(k, .85), 1.12); R0 = F1 @ F0.T; bones = {'J_Bip_L_Hand': ('hand_l', g0, at['hand_l'], R0, k)}; bones['J_Bip_L_LowerArm'] = ('hand_l', g0, at['hand_l'], R0, k)
    turn = lambda a, b: np.array(V(a).rotation_difference(V(b)).to_matrix())
    for a, c in dict(Index='index', Middle='middle', Ring='ring', Little='pinky', Thumb='thumb').items():
        R = R0
        for i in (1, 2, 3):
            s0 = of[f'J_Bip_L_{a}{i}']; e0 = of.get(f'J_Bip_L_{a}{i + 1}', s0 + (s0 - of[f'J_Bip_L_{a}{i - 1}']) * .8 if i == 3 else None); s1, e1 = at[f'{c}_0{i}_l'], at[f'{c}_0{i + 1}_l' if i < 3 else f'{c}_04_leaf_l']; R = turn(unit(R @ (e0 - s0)), unit(e1 - s1)) @ R; bones[f'J_Bip_L_{a}{i}'] = (f'{c}_0{i}_l', s0, s1, R, k)
    Q = np.zeros((len(idx), 3)); share = {}; tot = np.zeros(len(idx))
    for n_, i in enumerate(idx):
        for g in body.data.vertices[int(i)].groups:
            b = bones.get(names[g.group])
            if b and g.weight > 0: Q[n_] += g.weight * (b[3] @ (P[i] - b[1]) * b[4] + b[2]); tot[n_] += g.weight; share.setdefault(b[0], np.zeros(len(idx)))[n_] += g.weight
    bad = tot < .01; Q[~bad] /= tot[~bad][:, None]; Q[bad] = (R0 @ (P[idx][bad] - g0).T).T * k + at['hand_l']; share['hand_l'][bad] = 1; fc = [tuple(back[v] for v in p.vertices) for p in body.data.polygons if all(v in back for v in p.vertices)]; [bpy.data.objects.remove(q) for q in new]
    t = KDTree(len(Q)); [t.insert(V(q), i) for i, q in enumerate(Q)]; t.balance(); Wt = lambda p: (lambda ii: {n: v[ii] for n, v in share.items()})(np.array([t.find(V(q))[1] for q in p]))
    o = raw('hand', Q, fc); b = bmesh.new(); b.from_mesh(o.data); bmesh.ops.remove_doubles(b, verts=b.verts, dist=1e-5); bmesh.ops.recalc_face_normals(b, faces=b.faces); b.to_mesh(o.data); b.free(); glove = o.copy(); glove.data = o.data.copy(); scene.collection.objects.link(glove)
    w_ = lambda p: (p - at['hand_l']) @ unit(at['middle_01_l'] - at['hand_l']); bpy.data.objects.remove(glove); o.data.materials.clear(); o.data.materials.append(bpy.data.materials.get('flat') or bpy.data.materials.new('flat')); use(o, 'SUBSURF', levels=1); done(o, 'hand_l', None, SKIN, 'skin', None, weights=Wt); print('LOOK hand scale', round(k, 3))
hands()
for n_, o in OLD.items(): o.hide_render = n_ not in ('Face', 'Hair', 'Neck', 'Locks'); o.hide_set(o.hide_render)
import collections; tally = collections.Counter()
for o, _ in PARTS: tally[o['of']] += len(o.data.vertices)
print('LOOK heaviest', tally.most_common(14)); print('LOOK pieces', len(PARTS), 'points', sum(len(o.data.vertices) for o, _ in PARTS))
