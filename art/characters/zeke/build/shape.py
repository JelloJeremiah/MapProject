"""Zeke from the neck down, built from clean pieces over his own skeleton: a black shirt with an open collar, a short white jacket worn open, ripped jeans, boots,
fingerless gloves, chains and the strap his bat hangs on. His face and hair stay as they are (hair_strands.py and hair_game.py). The bat itself is gear.py.
In an open Blender: exec(open(r'<this file>').read(), {'__file__': r'<this file>'})    It empties the open scene first.
Alone: blender -b --factory-startup --python-exit-code 1 -P shape.py        Then bake.py, paint.py and rig.py: "make.py outfit zeke".
Metres; x is his left, y points backward, z up, soles at 0. His measurements are the tables below."""
import sys, os
B_ = os.path.dirname(os.path.abspath(__file__)).replace('\\', '/'); H_ = os.path.dirname(B_); sys.path.insert(0, os.path.dirname(H_) + '/yuna/build'); sys.path.insert(0, B_)
for k in ('shapes', 'cloth', 'tears'): sys.modules.pop(k, None)
import shapes; from shapes import *
from tears import hole
from mathutils.kdtree import KDTree
W = H_ + '/work'; GAME = os.path.dirname(os.path.dirname(os.path.dirname(H_)))
CREAM, LINING, SHIRT, JEANS, BELT, BLACK, BOOT, SOLE, STRAP, STEEL, SKIN = 'e6e0d3', '8f8a88', '26252a', '45607c', '5a3d2f', '2a292e', '37322f', '1f1c1c', '3a2f2b', 'b4b2ac', 'f3cfb6'

# ---- his figure. height, half width, front, back
TORSO = [(1.045, .150, -.112, .086), (1.09, .144, -.107, .085), (1.14, .141, -.104, .088), (1.20, .146, -.107, .095), (1.27, .163, -.118, .105), (1.34, .184, -.132, .116), (1.395, .194, -.139, .124), (1.45, .191, -.130, .129), (1.50, .165, -.104, .127), (1.54, .117, -.068, .116), (1.57, .084, -.047, .100), (1.60, .0695, -.045, .086), (1.632, .0665, -.044, .081)]
HIPS = [(0.82, 0.1988, -0.102, 0.116), (0.87, 0.1978, -0.108, 0.127), (0.91, 0.192, -0.112, 0.127), (0.95, 0.1833, -0.114, 0.118), (0.99, 0.1727, -0.114, 0.104), (1.03, 0.1612, -0.115, 0.095), (1.09, 0.1534, -0.116, 0.088)]
LEG = [(0.04, 0.131, 0.27, -0.066, 0.118), (0.1, 0.13, 0.264, -0.058, 0.116), (0.16, 0.122, 0.257, -0.048, 0.114), (0.25, 0.106, 0.249, -0.046, 0.114), (0.35, 0.089, 0.238, -0.05, 0.114), (0.45, 0.075, 0.228, -0.06, 0.104), (0.51, 0.067, 0.221, -0.068, 0.094), (0.56, 0.06, 0.217, -0.074, 0.089), (0.63, 0.048, 0.213, -0.082, 0.09), (0.71, 0.028, 0.209, -0.093, 0.098), (0.79, 0.012, 0.205, -0.103, 0.107), (0.86, 0.008, 0.199, -0.109, 0.112), (1.1, 0.006, 0.162, -0.112, 0.09)]      # inner, outer, front, back
JACKET = [(1.120, .190, -.146, .136), (1.17, .191, -.148, .138), (1.23, .195, -.150, .141), (1.30, .201, -.153, .143), (1.37, .207, -.153, .144), (1.43, .213, -.146, .146), (1.48, .211, -.129, .145), (1.52, .197, -.108, .141), (1.55, .168, -.084, .132), (1.575, .120, -.061, .117), (1.597, .090, -.052, .108)]
EDGE_AT = [(1.08, .150), (1.12, .146), (1.20, .134), (1.35, .110), (1.45, .092), (1.53, .078), (1.60, .066)]      # the open front: height, how far from the middle
SLEEVE = [(-0.085, 0.0357, 0.0446, -0.03), (-0.06, 0.05, 0.0625, -0.028), (-0.03, 0.0571, 0.0714, -0.026), (0, 0.0607, 0.075, -0.024), (0.06, 0.0607, 0.0723, -0.021), (0.12, 0.0599, 0.071, -0.019), (0.2, 0.0562, 0.0663, -0.019), (0.27, 0.0553, 0.0645, -0.017), (0.35, 0.0534, 0.0608, -0.013), (0.43, 0.0507, 0.0562, -0.009), (0.5, 0.0479, 0.0525, -0.005), (0.54, 0.047, 0.0516, -0.004)]      # along the arm: half height, half depth, how far below the bone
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
BROAD = .032      # how much further out each shoulder lies than in the measured drawing
bpy.context.view_layer.objects.active = arm; arm.hide_set(False); arm.select_set(True); bpy.ops.object.mode_set(mode='EDIT')
for b in arm.data.edit_bones:
    if b.name.split('_')[0] in ('upperarm', 'lowerarm', 'hand', 'index', 'middle', 'ring', 'pinky', 'thumb'): b.use_connect = False
for b in arm.data.edit_bones:
    if b.name.split('_')[0] in ('upperarm', 'lowerarm', 'hand', 'index', 'middle', 'ring', 'pinky', 'thumb'): d_ = V((BROAD if '_l' in b.name else -BROAD, 0, .012)); b.head = b.head + d_; b.tail = b.tail + d_
bpy.ops.object.mode_set(mode='OBJECT')
at = {b.name: np.array(b.head_local) for b in arm.data.bones}
S0, S1, S2 = at['upperarm_l'], at['lowerarm_l'], at['hand_l']; U = unit(S2 - S0); L1, L2 = float((S1 - S0) @ U), float((S2 - S0) @ U); sx = unit(np.cross(U, (0, 1., 0))); sx = sx if sx[2] > 0 else -sx; sy = np.cross(U, sx); sy = sy if sy[1] < 0 else -sy      # sx: up and out from the arm, sy: forward
def arm_mid(t): return np.stack([np.interp(t, [-.1, 0, L1, L2, L2 + .1], [q[c] for q in (S0 - U * .1, S0, S1, S2, S2 + U * .1)]) for c in range(3)], -1)

# ---- what follows which bone
def spine(p): z = p[:, 2]; a, b, c, n = step(1.055, 1.135, z), step(1.18, 1.28, z), step(1.26, 1.40, z), step(1.555, 1.615, z); return {'pelvis': 1 - a, 'spine_01': a * (1 - b), 'spine_02': b * (1 - c), 'spine_03': c * (1 - n), 'neck_01': n}
def legs(p):
    x, y, z = p.T; up = step(.880, .995, z + .20 * np.maximum(0, y + .02)); left = step(-.024, .024, x); calf = 1 - step(.470, .580, z); foot = 1 - step(.100, .165, z); ball = (1 - step(-.148, -.100, y)) * (z < .16); out = {'pelvis': up}
    for s, k in (('_l', left), ('_r', 1 - left)): d = (1 - up) * k; out['thigh' + s] = d * (1 - calf); out['calf' + s] = d * calf * (1 - foot); out['foot' + s] = d * calf * foot * (1 - ball); out['ball' + s] = d * calf * foot * ball
    return out
def w_jeans(p):      # like the legs, but the hems lie on the boots and hang from the shins
    out = legs(p)
    for s in ('_l', '_r'): f = out['foot' + s] + out['ball' + s]; out['calf' + s] = out['calf' + s] + f * .72; out['foot' + s] = f * .28; out['ball' + s] = f * 0
    return out
def arm_share(p, g=1):      # how much each place follows the arm. Jacket and sleeve both ask this, so they never part
    q = p * (g, 1, 1); t = (q - S0) @ U; below = np.linalg.norm(q - S0 - np.outer(np.clip(t, 0, 1), U), axis=1); return step(-.060, .070, t) * (1 - step(.085, .135, below) * (1 - step(.02, .07, q[:, 0] - S0[0]) * step(1.39, 1.47, q[:, 2]))), t
def torso(p):
    z = p[:, 2]; s1, s2, s3 = step(1.055, 1.125, z), step(1.18, 1.28, z), step(1.26, 1.40, z); w = dict(pelvis=1 - s1, spine_01=s1 * (1 - s2), spine_02=s2 * (1 - s3), spine_03=s3)
    for s, g in (('_l', 1), ('_r', -1)): a, _ = arm_share(p, g); a = a * step(.135, .203, p[:, 0] * g) * step(1.35, 1.45, z); c = step(.07, .17, p[:, 0] * g) * step(1.45, 1.54, z) * .75 * (1 - a); w = {k: v * (1 - a - c) for k, v in w.items()}; w['upperarm' + s] = a; w['clavicle' + s] = c
    return w
def w_sleeve(p):
    w = torso(p); a, t = arm_share(p); on = step(.0, .05, t); el = step(L1 - .050, L1 + .050, t); k = {n: v * (1 - on) if n != 'upperarm_l' else v for n, v in w.items()}; k['upperarm_l'] = k['upperarm_l'] + 1 - sum(k.values()); k['lowerarm_l'] = k['upperarm_l'] * el; k['upperarm_l'] = k['upperarm_l'] * (1 - el); return k
# The jacket's own bones, coat0_1, coat0_2 and so on, which the game swings by itself. Angles: 0 front, 90 his left
COAT, COAT_Z = [46, 76, 108, 150, 210, 252, 284, 314], (1.380, 1.250, 1.120)
def w_jacket(p):
    z = p[:, 2]; out = torso(p); low = out.pop('pelvis') + out.pop('spine_01'); out['spine_02'] = out['spine_02'] + low; free = step(1.420, 1.220, z) * .95 * (1 - .60 * step(.03, .10, p[:, 1])); second = step(1.290, 1.150, z)      # the back is held down by strap and bat, the fronts hang free
    out = {k: v * (1 - free) for k, v in out.items()}; a = np.clip(np.degrees(np.arctan2(p[:, 0], -p[:, 1])) % 360, COAT[0], COAT[-1])
    for i in range(len(COAT)):
        near = np.maximum(0, np.where(a <= COAT[i], 1 - (COAT[i] - a) / (COAT[i] - COAT[i - 1] if i else 99), 1 - (a - COAT[i]) / (COAT[i + 1] - COAT[i] if i < len(COAT) - 1 else 99))); near = near * near * (3 - 2 * near); out[f'coat{i}_1'] = free * near * (1 - second); out[f'coat{i}_2'] = free * near * second
    return out
bpy.context.view_layer.objects.active = arm; arm.hide_set(False); arm.select_set(True); bpy.ops.object.mode_set(mode='EDIT'); eb = arm.data.edit_bones
for b in [b for b in eb if b.name.startswith('coat')]: eb.remove(b)
for i_, a_ in enumerate(COAT):
    ring = [V((*[float(q) for q in oval(math.radians(a_), *[table(JACKET, z_, k) for k in (1, 2, 3)])], z_)) for z_ in COAT_Z]; last = eb['spine_02']
    for k_ in (0, 1): b = eb.new(f'coat{i_}_{k_ + 1}'); b.head, b.tail, b.parent, last = ring[k_], ring[k_ + 1], last, b
bpy.ops.object.mode_set(mode='OBJECT'); scene = bpy.context.scene
def grid_of(fn, As, Zs): return np.array([np.stack([*fn(As, z), np.full(len(As), z)], -1) for z in Zs])
edge_x = lambda z: np.interp(z, [r[0] for r in EDGE_AT], [r[1] for r in EDGE_AT])

# ---- shirt: fitted and buttoned, its collar folded over and open to the upper chest. A strong chest and belly show through it
V_LOW, V_TOP, V_WIDE = 1.462, 1.560, .046      # where the opening begins, and how far from the middle its edge is at the collar
v_edge = lambda z: V_WIDE * np.clip((np.asarray(z, float) - V_LOW) / (V_TOP - V_LOW), 0, 1.15) ** .85
T_SH = even(TORSO, 110)
def on_chest(a, z, out=0.):      # the shirt's surface at an angle and height, or so far outside it
    hw, yf, yb = (np.interp(z, T_SH[:, 0], T_SH[:, k]) for k in (1, 2, 3)); x, y = oval(a, hw + out, yf - out, yb + out, .86); fr = np.cos(a) > 0; ax = np.abs(x); d = .0045 * np.exp(-(x / .015) ** 2) * step(1.10, 1.16, z) * step(1.52, 1.45, z) - .0085 * np.exp(-((ax - .074) / .052) ** 2 - ((z - 1.412) / .045) ** 2) + .0058 * np.exp(-((z - 1.352 - .10 * ax) / .013) ** 2) * step(.135, .09, ax)
    for h in (1.300, 1.246, 1.190): d = d + .0022 * np.exp(-((z - h) / .007) ** 2) * step(.066, .045, ax)
    return x, y + fr * d
def shirt():
    m = 121; zs = np.r_[np.linspace(1.046, V_LOW, 62), np.linspace(V_LOW + .004, 1.572, 24)]; G = np.zeros((len(zs), m, 3)); A = np.zeros((len(zs), m))
    for i, z in enumerate(zs):
        fine = np.linspace(0, math.pi / 2, 400); a0 = float(np.interp(v_edge(z), on_chest(fine, np.full(400, z))[0], fine)); A[i] = np.linspace(a0, 2 * math.pi - a0, m); G[i] = np.stack([*on_chest(A[i], np.full(m, z)), np.full(m, z)], -1)
    L = [(-58, 1.155, -14, 1.108, .011, .007), (56, 1.165, 12, 1.122, .011, .007), (40, 1.100, 4, 1.076, .009, .006), (-40, 1.092, -4, 1.070, .009, .005), (100, 1.20, 62, 1.15, .012, .006), (-100, 1.21, -60, 1.16, .012, .006)]; f = folds(A, G[..., 2], L, .12); f[:, 0] = f[:, -1] = (f[:, 0] + f[:, -1]) / 2; G = G + unit((G - G.mean(1, keepdims=True)) * (1, 1, 0)) * f[..., None]
    sheet(G, 'shirt', SHIRT, spine, thick=.0016, inside='1b1a1f', centre=(0, 0, 1.35), hide=lambda c, k: k == 2 and c[2] < 1.45 or 1.32 < c[2] < 1.54 and (c[1] > .05 or abs(c[0]) > edge_x(c[2]) + .055))
def shirt_collar():      # it stands around the neck, folds over and lies on the shirt, with two points in front
    A_ = np.radians(np.linspace(25, 335, 109)); w = np.degrees(np.minimum(A_, 2 * math.pi - A_)); n = len(A_)
    top = np.interp(w, [25, 45, 90, 180], [1.566, 1.578, 1.594, 1.606]); long_ = np.interp(w, [25, 34, 60, 100, 180], [.070, .058, .044, .040, .040]); rows = []
    low = np.stack([*on_chest(A_, np.full(n, 1.558), -.001), np.full(n, 1.558)], -1); roll = np.stack([*oval(A_, .0745, -.054, .088, .90), top], -1)
    for t in np.linspace(0, 1, 6): rows.append(low + (roll - low) * t + (0, 0, .002 * math.sin(math.pi * t)))
    for t in np.linspace(0, 1, 15)[1:]:
        z = top - long_ * t; lie = np.stack([*on_chest(A_, z, .0095), z], -1); k = float(step(0, .42, np.array(t))); out = roll + unit(roll * (1, 1, 0) - (0, .017, 0)) * .0075 * min(1, t * 5); out[:, 2] = z + .0025 * math.sin(math.pi * min(1, t * 5)); rows.append(out + (lie - out) * k)
    sheet(np.array(rows), 'shirt_collar', SHIRT, spine, thick=.0022, inside='1b1a1f', centre=(0, .02, 1.5))
def chest_skin():      # throat and upper chest in the opening, diving behind the neck in one clean curve, with collarbones
    A_ = np.radians(np.linspace(-68, 68, 69)); rows = []
    for z in np.linspace(1.440, 1.606, 48):
        x, y = on_chest(A_, np.full(69, z), -.0052); nx_, ny_ = oval(A_, .0480, -.0230, .060, .95); k = float(step(1.520, 1.600, np.array(z))); x, y = x + (nx_ - x) * k, y + (ny_ - y) * k; ax = np.abs(x)
        y = y - .0034 * np.exp(-((z - 1.523 - .16 * ax) / .0065) ** 2) * step(.010, .020, ax) + .0040 * np.exp(-(x / .011) ** 2 - ((z - 1.532) / .011) ** 2); rows.append(np.stack([x, y, np.full(69, z)], -1))
    sheet(np.array(rows), 'chest_skin', SKIN, spine, kind='skin', centre=(0, .03, 1.5))
shirt(); shirt_collar(); chest_skin(); _t = tree_of('shirt')
for i, z in enumerate((1.446, 1.376, 1.306, 1.236, 1.166, 1.100)):
    h = _t.ray_cast(V((0, -.5, z)), V((0, 1, 0))); c_ = np.array(h[0]); done(turned([(0, .0046), (.6, .0052), (1, .0040)], c_ + (0, .001, 0), c_ - (0, .0026, 0), 12), f'button{i}', None, STEEL, 'metal', None, both=False, weights=spine)

# ---- jeans, with holes torn in them (tears.py): the cloth lies deeper there, and paint.py paints knee and threads
LEG_FOLDS = [(25, .895, 78, .840, .013, .008), (-38, .900, 24, .865, .013, .008), (12, .850, 60, .805, .011, .006), (200, .885, 150, .845, .014, .008), (165, .815, 118, .785, .012, .006), (140, .575, 215, .550, .012, .009), (205, .535, 135, .508, .013, .010), (145, .487, 220, .468, .012, .008), (240, .600, 300, .575, .010, .006), (58, .440, 122, .410, .013, .007), (30, .705, 72, .650, .012, .005), (-70, .74, -40, .67, .012, .005), (95, .330, 160, .300, .013, .007), (-20, .250, -95, .215, .014, .009), (15, .215, 100, .175, .014, .010), (130, .225, 205, .190, .014, .010), (-10, .165, -90, .135, .013, .011), (30, .140, 110, .112, .013, .010), (150, .150, 235, .118, .013, .010), (-160, .200, -95, .240, .012, .007)]
def hem_at(F): f = np.cos(F); return np.where(f > 0, .040 + .058 * np.maximum(f, 0) ** 1.4, .040 - .012 * np.abs(f))      # it rides up over the boot
def jeans(g):
    m = 96; F_ = np.arange(m) * 2 * math.pi / m; zs = np.r_[np.linspace(1.085, .900, 30), np.linspace(.892, .620, 48), np.linspace(.614, .440, 40), np.linspace(.433, .040, 66)]; L, Hp = even(LEG, 150), even(HIPS, 70); G = np.zeros((len(zs), m, 3)); rng = np.random.default_rng(4 + g)
    for i, z in enumerate(zs):
        xi, xo, yf, yb = (np.interp(z, L[:, 0], L[:, k]) for k in (1, 2, 3, 4)); x, y = oval(F_, (xo - xi) / 2, yf, yb, .92, (xi + xo) / 2); b = float(step(.828, .880, z))
        if b > 0:
            hw, hf, hb = (np.interp(z, Hp[:, 0], Hp[:, k]) for k in (1, 2, 3)); d = (np.degrees(F_) + 30) % 360; outer = d <= 240; h = np.radians(np.clip(d / 240 * 180, 0, 180)); hx, hy = oval(h, hw, hf, hb, .88); t = np.clip((d - 240) / 120, 0, 1); hx = np.where(outer, hx, 0); hy = np.where(outer, hy, hb + (hf - hb) * t); seat = .008 * np.exp(-((z - .915) / .048) ** 2) * np.exp(-((hx - .09) / .055) ** 2) * (hy > .03); hy = hy + seat - .009 * (hy > .03) * np.exp(-(hx / .013) ** 2) * step(1.00, .93, z); x, y = lerp(x, hx, b), lerp(y, hy, b)
        x = np.maximum(x, .0055 * float(step(.850, .828, z))); low = np.full(m, z) + (hem_at(F_) - .040) * (1 - step(.05, .24, z)); G[i] = np.stack([x, y, low], 1)
    G[-1, :, 2] += rng.uniform(-.004, .005, m); c = G.mean(1, keepdims=True); out = unit((G - c) * (1, 1, 0)); f = folds(np.broadcast_to(F_, G.shape[:2]), G[..., 2], LEG_FOLDS); f = np.where((G[..., 0] < .012) & (G[..., 2] > .80), 0, f); q = G.reshape(-1, 3); f = f - .0085 * hole(q[:, 0], q[:, 1], q[:, 2], g).reshape(f.shape); G = G + out * f[..., None]; G[..., 0] = np.where(G[..., 2] > .845, np.maximum(G[..., 0], 0), np.maximum(G[..., 0], .003)); G = G * (g, 1, 1)
    sheet(G, 'jeans_l' if g > 0 else 'jeans_r', JEANS, w_jeans, closed=True, skip=lambda c_: abs(c_[0]) < .0008 and c_[2] > .877)
    e = G[-1]; cc = e.mean(0); inn = e + (cc - e) * .10; sheet(np.array([e, inn + (0, 0, .001), inn + (0, 0, .010)]), 'hem_l' if g > 0 else 'hem_r', '8fa0ae', w_jeans, closed=True, centre=tuple(cc + (0, 0, .2)))
jeans(1); jeans(-1)
LEGS = tree_of('jeans_l', 'jeans_r'); WAIST = tree_of('jeans_l', 'jeans_r', 'shirt')
belt = band('belt', WAIST, (0, -.01, 1.062), (0, 0, 1), (0, -1, 0), .0190, .0052, BELT, 'leather', fixed('pelvis'), n=80, reach=.26, tight=14)
for i, a in enumerate((30, -30, 72, -72, 180)):
    p, d = belt(a); t = np.cross((0, 0, 1), d); done(loft([[p + t * i_ * .0065 + d * j_ + np.array((0, 0, z)) for i_, j_ in ((-1, -.004), (1, -.004), (1, .003), (-1, .003))] for z in (-.027, .026)]), f'loop{i}', None, '3f5872', 'cloth', .0012, 1, both=False, weights=fixed('pelvis'))
p, d = belt(0); frame_piece('buckle', p - d * .001, d, (0, 0, 1), .0290, .0245, .0062, .0066, STEEL, fixed('pelvis'))
p, d = belt(14); done(loft([[p + np.cross((0, 0, 1), d) * i_ * .0045 + d * j_ + np.array((0, 0, z)) for i_, j_ in ((-1, -.003), (1, -.003), (1, .003), (-1, .003))] for z in (-.022, .022)]), 'keeper', None, BELT, 'leather', .001, 1, both=False, weights=fixed('pelvis'))

# ---- laced boots, mostly under the jeans
FOOT = [(.104, .027, .074), (.098, .040, .104), (.083, .048, .124), (.054, .051, .136), (.022, .052, .140), (-.012, .052, .134), (-.048, .053, .114), (-.084, .055, .094), (-.116, .057, .082), (-.144, .0555, .075), (-.168, .049, .066), (-.186, .036, .055), (-.195, .019, .043)]      # from heel to toe: y, half width, how high
foot_x = lambda y: .204 + .15 * (.034 - np.minimum(y, .06)) * step(.075, -.03, y); FT = np.array(FOOT)[::-1]
def foot_ring(y, grow=0., low=.024, n=22): w, t = np.interp(y, FT[:, 0], FT[:, 1]) + grow, np.interp(y, FT[:, 0], FT[:, 2]) + grow; a = np.linspace(0, math.pi, n); e = .72; return [(foot_x(y) + w * np.sign(math.cos(k)) * abs(math.cos(k)) ** e, y, low + (t - low) * abs(math.sin(k)) ** (e * 1.1)) for k in a]
ys = np.r_[np.linspace(.104, .084, 7), np.linspace(.073, -.155, 28), np.linspace(-.163, -.195, 9)]; done(loft([foot_ring(y) for y in ys]), 'boot_l', None, BOOT, 'boot', None, weights=legs)
yc = np.r_[-.128, -.1285, np.linspace(-.132, -.160, 7), np.linspace(-.168, -.1965, 9)]; done(loft([foot_ring(y, .0008 if i == 0 else .0034 - (.001 if y < -.183 else 0)) for i, y in enumerate(yc)]), 'toecap_l', None, '3d3734', 'boot', None, weights=legs)
def shaft():
    m = 40; As = np.arange(m) * 2 * math.pi / m; G = np.array([np.stack([*oval(As, .046, -.020, .092, .92, .200), np.full(m, z)], 1) for z in np.linspace(.098, .215, 10)]); sheet(G, 'shaft_l', BOOT, legs, closed=True, thick=.004, inside='2b2422', both=True, kind='boot')
shaft(); BT = tree_of('boot_l', 'toecap_l')
def sole(name, y0, y1, z0, z1, grow, colour, w=.0015):
    q = np.linspace(y0, y1, 26); o = [(foot_x(y) + np.interp(y, FT[:, 0], FT[:, 1]) + grow, y) for y in q] + [(foot_x(y) - np.interp(y, FT[:, 0], FT[:, 1]) - grow, y) for y in q[::-1]]; return done(slab(o, 'z', z0, z1), name, None, colour, 'sole', w, 1, weights=legs)
sole('sole_edge_l', .107, -.199, .020, .031, .0045, '332c2a'); sole('heel_l', .107, .036, .0, .021, .0035, SOLE); sole('tread_l', .008, -.198, .0, .021, .0030, SOLE)
def turned_line(L, r, n=6): L = np.asarray(L, float); t = unit(np.gradient(L, axis=0)); u = unit(np.cross(t, (.3, 1, .2))); v = np.cross(t, u); r = np.broadcast_to(r, len(L)); return loft([[p + (a * math.cos(k * 2 * math.pi / n) + b * math.sin(k * 2 * math.pi / n)) * q for k in range(n)] for p, a, b, q in zip(L, u, v, r)])
def laces():
    P = []
    for y in np.linspace(-.108, -.050, 5):
        r = []
        for g_ in (-1, 0, 1): h = BT.ray_cast(V((foot_x(y) + g_ * .0165, y, .3)), V((0, 0, -1))); r.append(np.array(h[0]) + np.array(h[1]) * (.0020 if h[1].z > 0 else -.0020))
        P.append(r)
    for i in range(4):
        for a, b, k in ((0, 2, 'a'), (2, 0, 'b')): done(turned_line(curve([P[i][a], (P[i][1] + P[i + 1][1]) / 2 + (0, 0, .0010), P[i + 1][b]], 7), .0021), f'lace_{k}{i}_l', None, '15110f', 'dark', None, weights=legs)
laces()

# ---- the short white jacket, worn open
J_FOLDS = [(128, 1.44, 146, 1.33, .013, .007), (112, 1.40, 134, 1.27, .012, .007), (150, 1.30, 176, 1.24, .013, .005), (70, 1.43, 56, 1.33, .011, .006), (84, 1.41, 66, 1.27, .012, .007), (40, 1.44, 58, 1.49, .012, .005), (100, 1.36, 88, 1.22, .012, .006)]; J_FOLDS += [(-a, b - .012, -c + 6, d + .010, w, h * .9) for a, b, c, d, w, h in J_FOLDS]
FLUTES = [(47, 6, .006), (74, 7, .009), (92, 6, .012), (109, 8, .010), (131, 7, .008), (158, 10, .006)]      # soft folds that thin cloth hangs in: angle, how wide, how deep at the hem
def jacket():      # thin cloth: it hangs from chest and shoulder blades, not from the waist, and its fronts stand open
    m = 181; T = even(JACKET, 130); zs = np.r_[np.linspace(1.120, 1.45, 62), np.linspace(1.457, 1.597, 24)]; G = np.zeros((len(zs), m, 3))
    for i, z in enumerate(zs):
        hw, yf, yb = (np.interp(z, T[:, 0], T[:, k]) for k in (1, 2, 3)); a = np.linspace(0, math.pi, 400); x, y = oval(a, hw, yf, yb, .84); xe = min(float(edge_x(z)), hw * .8); k = int(np.argmax(x > xe)); x, y = np.r_[xe, x[k:]], np.r_[np.interp(xe, x[k - 1:k + 1], y[k - 1:k + 1]), y[k:]]; s_ = np.r_[0, np.cumsum(np.hypot(np.diff(x), np.diff(y)))]; t = np.linspace(0, s_[-1], m // 2 + 1); h = np.stack([np.interp(t, s_, x), np.interp(t, s_, y), np.full(len(t), z)], 1); h[-1, 0] = 0; G[i] = np.vstack([h[:-1], h[::-1] * (-1, 1, 1)])
    q = G * (1, 1, 0); ang = np.degrees(np.arctan2(q[..., 0], -q[..., 1])); z = G[..., 2]; near_ = np.abs(G[..., 0]) - edge_x(z); f = folds(np.radians(ang), z, J_FOLDS, .17) * step(0, .035, near_); low = step(1.40, 1.13, z); wave = np.zeros(z.shape)
    for g in (1, -1):
        for a_, w_, h_ in FLUTES: c_ = a_ + (3 if g < 0 else 0) + 4 * np.sin(z * 14 + a_); d_ = ang * g - c_; wave += h_ * (np.exp(-(d_ / w_) ** 2) - .45 * np.exp(-((d_ - 1.5 * w_) / w_) ** 2)) * low
    front_ = G[..., 1] < 0; lap = step(.055, 0, near_) * front_; G = G + unit(q) * (f + wave)[..., None]; G[..., 1] -= .026 * lap * step(1.46, 1.16, z); G[..., 0] += np.sign(G[..., 0]) * .012 * step(.022, 0, near_) * front_ * step(1.50, 1.25, z)      # the open edges swing forward and turn out
    G[..., 2] += (-.016 * lap - .30 * wave + .004 * np.sin(np.radians(ang) * 3.1 + .8)) * step(1.24, 1.12, z); sheet(G, 'jacket', CREAM, w_jacket, thick=.0028, inside=LINING, hide=lambda c, k: k == 2 and c[2] > 1.36 and abs(c[0]) > .15); return G
JG = jacket(); JT = tree_of('jacket')
def on(name_tree, x, z, back=False): h = name_tree.ray_cast(V((x, .5 if back else -.5, z)), V((0, -1 if back else 1, 0))); return np.array(h[0]), (lambda n: n if n[1] * (1 if back else -1) > 0 else -n)(np.array(h[1]))
# chest and hip pockets: a black strip in a sewn frame, with a small zip pull
def pocket(name, x, z, w, h, turn, frame_, back=False, both=True):
    q, n = on(JT, x, z, back); c, s = math.cos(math.radians(turn)), math.sin(math.radians(turn)); R = lambda L: [(a * c - b * s, a * s + b * c) for a, b in L]; box_ = lambda a, b: [(-a, b), (a, b), (a, -b), (-a, -b)]; n = unit(n * (1, 1, .3)); ax = unit(np.cross((0, 0, 1), n)); ax = ax if ax[0] > 0 else -ax; up = np.cross(n, ax); up = up if up[2] > 0 else -up
    patch(name + '_frame_l', JT, R(box_(w + frame_, h + frame_)), q, -n, ax, up, .0028, 'd9d2c4', 'cloth', w_jacket, .0012, both, rows=(.5,), smooth=1); patch(name + '_l', JT, R(box_(w, h)), q, -n, ax, up, .0046, BLACK, 'leather', w_jacket, .0010, both, rows=(.5,), smooth=1)
    if not back: e = np.array(R([(w * .88, 0)])[0]); p = q + ax * e[0] + up * e[1] + n * .005; done(loft([[p + ax * i * .0032 + n * j * .0012 + np.array((0, 0, dz)) for i, j in ((-1, -1), (1, -1), (1, 1), (-1, 1))] for dz in (.002, -.020)]), name + '_pull_l', None, STEEL, 'metal', .0006, 1, both=both, weights=w_jacket)
S_FOLDS = [(100, 0.07, 175, 0.115, 0.0126, 0.0121), (75, 0.14, 150, 0.172, 0.0117, 0.0108), (-100, 0.1, -170, 0.13, 0.0126, 0.0121), (60, 0.215, 140, 0.232, 0.0117, 0.0135), (170, 0.205, 240, 0.226, 0.0108, 0.0135), (150, 0.25, 95, 0.275, 0.0117, 0.0135), (200, 0.265, 268, 0.288, 0.0117, 0.0121), (20, 0.29, 85, 0.322, 0.0117, 0.0121), (-15, 0.325, -85, 0.302, 0.0117, 0.0121), (105, 0.345, 170, 0.368, 0.0117, 0.0121), (-110, 0.355, -175, 0.38, 0.0117, 0.0121), (30, 0.395, 100, 0.418, 0.0108, 0.0121), (-30, 0.41, -100, 0.425, 0.0108, 0.0108), (110, 0.432, 200, 0.445, 0.009, 0.0095), (-60, 0.15, -140, 0.185, 0.011, 0.009), (160, 0.31, 230, 0.335, 0.011, 0.009), (10, 0.18, 70, 0.205, 0.011, 0.008), (-160, 0.255, -100, 0.28, 0.011, 0.01)]
SL = even(SLEEVE, 90); arm_c = lambda t: arm_mid(t) + sx * np.interp(t, SL[:, 0], SL[:, 3])
_ts = np.linspace(.10, -.10, 81); _dir = np.array([unit(lerp(U, unit(np.array((1., -.10, -.30))), float(step(.10, -.015, k)))) for k in _ts]); _mid = arm_mid(np.array(.10)) + np.vstack([np.zeros(3), np.cumsum(-(_dir[1:] + _dir[:-1]) / 2 * .0025, 0)])      # near the shoulder the sleeve turns in toward the chest
def tube_arm(ts, As, grow):
    out = []
    for t, g in zip(ts, grow):
        a, b, c = (np.interp(t, SL[:, 0], SL[:, k]) for k in (1, 2, 3))
        if t < .10: m_ = np.array([np.interp(t, _ts[::-1], _mid[::-1, k]) for k in range(3)]); d = np.array([np.interp(t, _ts[::-1], _dir[::-1, k]) for k in range(3)]); u = unit(sx - d * (sx @ d)); w = np.cross(d, u); w = w if w[1] < 0 else -w; m_ = m_ + u * c - (0, .022 * float(step(.10, 0, t)), 0)
        else: m_, u, w = arm_mid(t) + sx * c, sx, sy
        out.append(m_ + u * (np.cos(As) * (a + g))[:, None] + w * (np.sin(As) * (b + g))[:, None])
    return np.array(out)
def sleeves():
    m = 52; As = np.arange(m) * 2 * math.pi / m; ts = np.linspace(-.085, .474, 84); G = tube_arm(ts, As, ts * 0); f = folds(np.broadcast_to(As, G.shape[:2]), np.broadcast_to(ts[:, None], G.shape[:2]), S_FOLDS, .068); G = G + unit(G - G.mean(1, keepdims=True)) * f[..., None]; sheet(G, 'sleeve_l', CREAM, w_sleeve, closed=True, both=True)
    ts = np.array([.468, .462, .4605, .463, .470, .495, .520, .5245, .5255, .522, .505, .470]); gr = np.array([.001, .003, .0060, .0080, .0088, .0095, .0100, .0092, .0070, .0045, .0030, .0020]); sheet(tube_arm(ts, As, gr), 'cuff_l', CREAM, w_sleeve, closed=True, both=True)
sleeves()
MELT = .070      # how far from the armhole jacket and sleeve flow into each other, so the shoulder has no groove
def melt():      # one closed, softened body made of both; the two are then laid onto it
    def solid(name, G):      # a closed shape from rings
        n, m = G.shape[:2]; f = [(i * m + j, i * m + (j + 1) % m, (i + 1) * m + (j + 1) % m, (i + 1) * m + j) for i in range(n - 1) for j in range(m)] + [tuple(range(m)), tuple((n - 1) * m + k for k in reversed(range(m)))]; me = bpy.data.meshes.new(name); me.from_pydata([tuple(p) for p in G.reshape(-1, 3)], [], f); b = bmesh.new(); b.from_mesh(me); bmesh.ops.recalc_face_normals(b, faces=b.faces); b.to_mesh(me); b.free(); o = bpy.data.objects.new(name, me); bpy.context.scene.collection.objects.link(o); return o
    tree = lambda o: BVHTree.FromPolygons([tuple(v.co) for v in o.data.vertices], [tuple(p.vertices) for p in o.data.polygons])
    def dist(T, p): c, n, _, d = T.find_nearest(V(p)); return d if (V(p) - c).dot(n) > 0 else -d
    so = next(o for o, _ in PARTS if o.name == 'sleeve_l'); q = points(so); top = JG[-1]; m_ = top.mean(0); extra = [m_ + (top - m_) * s_ + (0, 0, h_) for s_, h_ in ((.86, .012), (.55, .020))]; a_ = solid('solid_body', np.concatenate([JG, np.array(extra)])); As = np.arange(52) * 2 * math.pi / 52; ts = np.linspace(-.085, .474, 84); G = tube_arm(ts, As, ts * 0); b_ = solid('solid_arm', G); TA, TB = tree(a_), tree(b_)
    bpy.ops.object.select_all(action='DESELECT'); u = a_.copy(); u.data = a_.data.copy(); w = b_.copy(); w.data = b_.data.copy()
    for o in (u, w): bpy.context.scene.collection.objects.link(o); o.select_set(True)
    bpy.context.view_layer.objects.active = u; bpy.ops.object.join(); k = u.modifiers.new('r', 'REMESH'); k.mode = 'VOXEL'; k.voxel_size = .0045; bpy.ops.object.modifier_apply(modifier='r')
    P = points(u).copy(); near_ = np.array([max(0., 1 - abs(dist(TA, p) - dist(TB, p)) / MELT) if p[0] > .08 and p[2] > 1.22 else 0. for p in P]); near_ = np.minimum(1, near_ * 1.6); E = np.array([e.vertices[:] for e in u.data.edges]); cnt = np.bincount(E.ravel(), minlength=len(P))[:, None]
    for _ in range(70): s_ = np.zeros_like(P); np.add.at(s_, E[:, 0], P[E[:, 1]]); np.add.at(s_, E[:, 1], P[E[:, 0]]); P = P + (s_ / np.maximum(cnt, 1) - P) * (near_ * .6)[:, None]
    u.data.vertices.foreach_set('co', P.astype(np.float32).ravel()); u.data.update(); TU = tree(u); nv = np.empty(len(P) * 3, np.float32); u.data.vertices.foreach_get('normal', nv); nv = nv.reshape(-1, 3); kd = KDTree(len(P)); [kd.insert(V(p), i) for i, p in enumerate(P)]; kd.balance()
    for o, _ in PARTS:
        if o['of'] not in ('jacket', 'sleeve_l'): continue
        mine, other = (TA, TB) if o['of'] == 'jacket' else (TB, TA); new = []
        for p in points(o):
            g = 1. if p[0] > 0 else -1.; q = np.array(p) * (g, 1, 1)
            if q[0] < .08 or q[2] < 1.20: new.append(p); continue
            in_, own = -dist(other, q), dist(mine, q); h = max(0., 1 - abs(own + in_) / (MELT * 1.05))
            if h <= 0 or in_ > .045: new.append(p); continue
            c = TU.find_nearest(V(q))[0]; n = np.mean([nv[i] for _, i, _ in kd.find_n(c, 4)], 0); n = n / max(np.linalg.norm(n), 1e-6); goal = np.array(c) + n * (min(own, 0.) - min(max(in_, 0.) * .6, .012)); s_ = min(1., h * 3); s_ = s_ * s_ * (3 - 2 * s_); new.append((q + (goal - q) * s_) * (g, 1, 1))
        o.data.vertices.foreach_set('co', np.array(new, np.float32).ravel()); o.data.update()
    for o in (a_, b_, u): bpy.data.objects.remove(o)
melt(); ST = tree_of('sleeve_l'); CU = tree_of('cuff_l'); JT = tree_of('jacket')
pocket('chest', .150, 1.410, .032, .0062, 6, .0045); pocket('hip', .172, 1.232, .034, .0090, 52, .0045); pocket('back', .078, 1.425, .060, .0075, 0, .0035, True)
g = band('cuff_strap_l', CU, arm_c(.495), U, sx, .0100, .0030, BLACK, 'leather', w_sleeve, True, n=40, reach=.12, tight=2, arc=(-150, 95))
def collar():      # it stands, and falls open in front
    A_ = np.radians(np.linspace(43, 317, 101)); w = np.degrees(np.minimum(A_, 2 * math.pi - A_)); top = np.interp(w, [33, 60, 110, 180], [1.592, 1.604, 1.622, 1.630]); flare = np.interp(w, [43, 80, 180], [.016, .020, .012]); rows = []
    for t in np.linspace(0, 1, 12): z = 1.556 + (top - 1.556) * t; g = flare * t + .003 * math.sin(math.pi * t); rows.append(np.stack([*oval(A_, .106 + g, -.080 - g, .118 + g * .8, .92), z], -1))
    sheet(np.array(rows), 'collar', CREAM, w_col, thick=.0032, inside=LINING, centre=(0, .02, 1.6))
w_col = lambda p: (lambda n: {'spine_03': 1 - n, 'neck_01': n})(.35 * step(1.59, 1.66, p[:, 2]))
collar()

# ---- chains
def ring(c, a, b, l, w, r, name, weights, n=10, k=5):      # one link: long way a, wide way b
    c, a = np.array(c), unit(np.array(a)); b = unit(b - a * (b @ a)); d = np.cross(a, b); R = []
    for i in range(n): q = 2 * math.pi * i / n; o = a * math.cos(q) * l + b * math.sin(q) * w; e = unit(a * math.cos(q) * w + b * math.sin(q) * l); R.append([c + o + (e * math.cos(2 * math.pi * j / k) + d * math.sin(2 * math.pi * j / k)) * r for j in range(k)])
    done(raw(name, [p for x in R for p in x], [(i * k + j, i * k + (j + 1) % k, ((i + 1) % n) * k + (j + 1) % k, ((i + 1) % n) * k + j) for i in range(n) for j in range(k)]), name, None, STEEL, 'metal', None, both=False, weights=weights)
def chain(name, line_, out, l, w, r, weights):      # out: which way is away from the body at each point
    L = curve(line_, 400); s = np.r_[0, np.cumsum(np.linalg.norm(np.diff(L, axis=0), axis=1))]; n = int(s[-1] / (l * 1.55)); t = unit(np.gradient(L, axis=0))
    for i in range(n): q = (i + .5) / n * s[-1]; c = np.array([np.interp(q, s, L[:, k]) for k in range(3)]); d = np.array([np.interp(q, s, t[:, k]) for k in range(3)]); o = np.array(out(c), float); sd = np.cross(d, o); ring(c, d, unit(sd) + unit(o) * (.45 if i % 2 else -.45), l, w, r, name, weights)
SH = tree_of('shirt', 'chest_skin'); neck = []
for a in np.radians(np.linspace(-62, 62, 17)):      # its ends lie under the collar
    z = 1.576 - .094 * (np.cos(a / 2) ** 2) ** 3; dr = np.array((math.sin(a), -math.cos(a), 0)); h = SH.ray_cast(V(np.array((0, .02, z)) + dr * .4), V(-dr), .5); neck.append(np.array(h[0]) + dr * .0050 + (0, 0, .001))
chain('necklace', neck, lambda c: (c[0], c[1] - .02, .2), .0072, .0044, .0014, spine)
pf, df = belt(38); pb, db = belt(128); q0, q1 = pf + df * .007 - (0, 0, .024), pb + db * .007 - (0, 0, .024); hang_ = [q0]
for t, dz in ((.18, .070), (.38, .118), (.58, .132), (.78, .098), (.90, .050)):
    a = math.radians(38 + 90 * t); z = 1.038 - dz; dr = np.array((math.sin(a), -math.cos(a), 0)); h = LEGS.ray_cast(V(np.array((0, 0, z)) + dr * .5), V(-dr), .5); hang_.append(np.array(h[0]) + dr * .008)
chain('pants_chain', hang_ + [q1], lambda c: (c[0], c[1], 0), .0090, .0056, .0018, legs)
for i, (p, d) in enumerate(((q0, df), (q1, db))): done(turned([(0, .0045), (.3, .0060), (.7, .0060), (1, .0035)], p + (0, 0, .016), p - (0, 0, .008), 8), f'clasp{i}', None, STEEL, 'metal', None, both=False, weights=fixed('pelvis'))

# ---- the strap for his bat: over the right shoulder, across chest and back, under the left arm
def loop_of(name, P, n, k):      # a closed band, n steps round and k points across, that knows where on it each spot lies
    o = raw(name, P, [(i * k + j, i * k + (j + 1) % k, ((i + 1) % n) * k + (j + 1) % k, ((i + 1) % n) * k + j) for i in range(n) for j in range(k)]); L_ = o.data.uv_layers.new(name='along').data
    for p in o.data.polygons:
        q = [divmod(v, k) for v in p.vertices]; far_i, far_j = max(a for a, _ in q) - min(a for a, _ in q) > 1, max(b for _, b in q) - min(b for _, b in q) > 1
        for l, (a, b) in zip(p.loop_indices, q): L_[l].uv = ((b + k * (far_j and b == 0)) / k, (a + n * (far_i and a == 0)) / n)
    return o
def strap():
    trees = (JT, ST, SH, LEGS); c0 = np.array((.005, .004, 1.365)); dn = unit(np.array((.290, 0, -.500))); ax = unit(np.cross(dn, (0, 1, 0))); n = 110; A = np.arange(n) * 2 * math.pi / n; D = np.cos(A)[:, None] * np.array((0, -1., 0)) + np.sin(A)[:, None] * dn; r = np.full(n, np.nan)
    for i in range(n):
        for s in (-.8, 0, .8):
            o = c0 + ax * s * .019
            for k, t in enumerate(trees):
                if k == 1 and D[i][0] > .3: continue      # not around the left arm
                if k == 0 and D[i] @ dn > .02 and D[i][1] < .06: continue      # under the left front
                h = t.ray_cast(V(o + D[i] * .5), V(-D[i]), .5)
                if h[0]: r[i] = np.nanmax([r[i], .5 - h[3]])
    ok = np.isfinite(r); r = np.interp(np.arange(n), np.nonzero(ok)[0], r[ok]); xy = np.stack([np.cos(A), np.sin(A)], 1)
    for _ in range(60):      # pulled tight, like a rope: it bridges every hollow
        a, b = np.roll(np.arange(n), 1), np.roll(np.arange(n), -1); s = math.sin(A[1]) * 1; chord = r[a] * r[b] * math.sin(2 * A[1]) / np.maximum((r[a] + r[b]) * math.sin(A[1]), 1e-6); r = np.maximum(r, chord)
    r = r + .0030; prof = [(-1, -.003), (-1, .0034), (-.86, .0046), (.86, .0046), (1, .0034), (1, -.003)]; k = 6; P = [c0 + D[i] * (r[i] + h) + ax * w * .0190 for i in range(n) for w, h in prof]; done(loop_of('strap', P, n, k), 'strap', None, STRAP, 'leather', None, both=False, weights=w_strap); return c0, dn, ax, D, r, A
def w_strap(p): out = torso(p); arm_ = sum(out.pop(k) for k in ('upperarm_l', 'upperarm_r')); out['spine_03'] = out['spine_03'] + arm_; return out
c0, dn, ax, SD, SR, SA = strap(); i_ = int(np.argmin(abs(np.degrees(SA) - 14))); q = c0 + SD[i_] * (SR[i_] + .0045); frame_piece('strap_buckle', q, SD[i_] * (1, 1, .2), ax, .0165, .0245, .0050, .0056, STEEL, w_strap)
# the two leather holders the bat rests in, and where it lies: from its knob above the right shoulder to its end at the left hip
BAT0, BAT1 = np.array((-.203, .198, 1.700)), np.array((.196, .178, 1.025)); BU = unit(BAT1 - BAT0)
for nm, t, rr in (('holder_top', .30, .0205), ('holder_low', .585, .0335)):
    c = BAT0 + BU * t; o = unit(np.array((0, 1., 0)) - BU * BU[1]); sd = np.cross(BU, o); R = []
    for i in range(24): a = 2 * math.pi * i / 24; d = o * math.cos(a) + sd * math.sin(a); R.append([c + d * (rr + h) + BU * w for w, h in ((-.014, 0), (-.014, .0036), (.014, .0036), (.014, 0))])
    done(loop_of(nm, [p for x in R for p in x], 24, 4), nm, 'spine_03', STRAP, 'leather', None, both=False)
    b = c - o * rr; h = JT.ray_cast(V(b), V((0, -1, 0)), .2); e = np.array(h[0]) if h[0] else b - (0, .03, 0); done(loft([[e * (1 - t_) + (b + o * .002) * t_ + sd * i * .013 + BU * j * .012 for i, j in ((-1, -1), (1, -1), (1, 1), (-1, 1))] for t_ in (-.15, 1)]), nm + '_foot', 'spine_03', STRAP, 'leather', .0015, 1, both=False)

# ---- hands and fingerless gloves, open at the back of the hand
def bare_hand():
    """His left hand as it is in the plain face model: joints, points, faces and weights. Kept in hands.npz, because that model is not shared."""
    if os.path.exists(H_ + '/hands.npz'):
        z = np.load(H_ + '/hands.npz'); g = [[] for _ in z['points']]; [g[int(p)].append((str(z['bones'][int(b)]), float(w))) for p, b, w in z['weights']]; return dict(zip(z['joints'].tolist(), z['places'])), z['points'], [tuple(int(v) for v in q if v >= 0) for q in z['faces']], g
    before = set(bpy.data.objects); bpy.ops.import_scene.gltf(filepath=GAME + '/tools/character_kit/base/face.glb'); new = [o for o in bpy.data.objects if o not in before]; arm_ = next(o for o in new if o.type == 'ARMATURE'); body = next(o for o in new if o.type == 'MESH' and o.name.startswith('Body')); of = {b.name: np.array(arm_.matrix_world @ b.head_local) for b in arm_.data.bones}
    g0 = of['J_Bip_L_Hand']; P = np.array([body.matrix_world @ v.co for v in body.data.vertices]); names = {g.index: g.name for g in body.vertex_groups}; skin = {v for p in body.data.polygons if 'Body_00' in body.data.materials[p.material_index].name for v in p.vertices}; keep = np.array([i in skin for i in range(len(P))]) & (P[:, 0] > g0[0] - .045); idx = np.nonzero(keep)[0]; back = {a: i for i, a in enumerate(idx)}
    fc = [tuple(back[v] for v in p.vertices) for p in body.data.polygons if all(v in back for v in p.vertices)]; g = [[(names[q.group], q.weight) for q in body.data.vertices[int(i)].groups] for i in idx]; P = P[idx]; [bpy.data.objects.remove(q) for q in new]; of = {n: p for n, p in of.items() if n.startswith('J_Bip_L_')}; used = sorted({n for q in g for n, _ in q})
    np.savez_compressed(H_ + '/hands.npz', joints=np.array(list(of)), places=np.array(list(of.values())), points=P, faces=np.array([q + (-1,) * (4 - len(q)) for q in fc]), bones=np.array(used), weights=np.array([(n, used.index(b), w) for n, q in enumerate(g) for b, w in q])); return of, P, fc, g
def hands():
    of, P, fc, held = bare_hand(); g0 = of['J_Bip_L_Hand']
    fr = lambda h, m_, i_, p_: (lambda x, z: np.stack([x, np.cross(z, x), z], 1))(unit(m_ - h), unit(np.cross(unit(m_ - h), p_ - i_))); F0 = fr(g0, of['J_Bip_L_Middle1'], of['J_Bip_L_Index1'], of['J_Bip_L_Little1']); F1 = fr(at['hand_l'], at['middle_01_l'], at['index_01_l'], at['pinky_01_l']); k = np.linalg.norm(at['middle_01_l'] - at['hand_l']) / np.linalg.norm(of['J_Bip_L_Middle1'] - g0); k = min(max(k, .85), 1.12) ; R0 = F1 @ F0.T; bones = {'J_Bip_L_Hand': ('hand_l', g0, at['hand_l'], R0, k)}; bones['J_Bip_L_LowerArm'] = ('hand_l', g0, at['hand_l'], R0, k)
    turn = lambda a, b: np.array(V(a).rotation_difference(V(b)).to_matrix())
    for a, c in dict(Index='index', Middle='middle', Ring='ring', Little='pinky', Thumb='thumb').items():
        R = R0
        for i in (1, 2, 3):
            s0 = of[f'J_Bip_L_{a}{i}']; e0 = of.get(f'J_Bip_L_{a}{i + 1}', s0 + (s0 - of[f'J_Bip_L_{a}{i - 1}']) * .8 if i == 3 else None); s1, e1 = at[f'{c}_0{i}_l'], at[f'{c}_0{i + 1}_l' if i < 3 else f'{c}_04_leaf_l']; R = turn(unit(R @ (e0 - s0)), unit(e1 - s1)) @ R; bones[f'J_Bip_L_{a}{i}'] = (f'{c}_0{i}_l', s0, s1, R, k)
    Q = np.zeros((len(P), 3)); share = {}; tot = np.zeros(len(P))
    for n_, q_ in enumerate(held):
        for bone, weight in q_:
            b = bones.get(bone)
            if b and weight > 0: Q[n_] += weight * (b[3] @ (P[n_] - b[1]) * b[4] + b[2]); tot[n_] += weight; share.setdefault(b[0], np.zeros(len(P)))[n_] += weight
    bad = tot < .01; Q[~bad] /= tot[~bad][:, None]; Q[bad] = (R0 @ (P[bad] - g0).T).T * k + at['hand_l']; share['hand_l'][bad] = 1
    t = KDTree(len(Q)); [t.insert(V(q), i) for i, q in enumerate(Q)]; t.balance(); Wt = lambda p: (lambda ii: {n: v[ii] for n, v in share.items()})(np.array([t.find(V(q))[1] for q in p]))
    o = raw('hand', Q, fc); b = bmesh.new(); b.from_mesh(o.data); bmesh.ops.remove_doubles(b, verts=b.verts, dist=1e-5); bmesh.ops.recalc_face_normals(b, faces=b.faces); b.to_mesh(o.data); b.free(); glove = o.copy(); glove.data = o.data.copy(); scene.collection.objects.link(glove)
    def past(p):      # how far along each finger: below 0 is under the glove
        w = Wt(p); out = np.full(len(p), -1.)
        for c, cutat in dict(index=.55, middle=.55, ring=.55, pinky=.55, thumb=.45).items():
            a, e = at[f'{c}_02_l' if c == 'thumb' else f'{c}_01_l'], at[f'{c}_03_l' if c == 'thumb' else f'{c}_02_l']; d = e - a; mine = sum(w.get(f'{c}_0{i}_l', 0) for i in (1, 2, 3)) > .5; q = ((p - a) @ d) / (d @ d) - cutat; out = np.where(mine, q, out)
        return out
    def trim(ob, test):
        P_ = points(ob); d = past(P_); b = bmesh.new(); b.from_mesh(ob.data); b.verts.ensure_lookup_table(); bmesh.ops.delete(b, geom=[f for f in b.faces if test(np.array([d[v.index] for v in f.verts]))], context='FACES'); b.to_mesh(ob.data); b.free()
    F_ = unit(at['middle_01_l'] - at['hand_l']); K_ = (at['index_01_l'] + at['middle_01_l'] + at['ring_01_l'] + at['pinky_01_l']) / 4; T_ = unit(at['index_01_l'] - at['pinky_01_l']); O_ = np.cross(F_, T_); O_ = O_ if O_[0] > 0 else -O_
    def open_back(ob):      # a window over the back of the hand, where the skin shows
        c_ = at['hand_l'] + (K_ - at['hand_l']) * .56; b = bmesh.new(); b.from_mesh(ob.data); b.normal_update(); bmesh.ops.delete(b, geom=[f for f in b.faces if f.normal.dot(V(O_)) > .35 and abs(np.dot(np.array(f.calc_center_median()) - c_, F_)) < .017 and abs(np.dot(np.array(f.calc_center_median()) - c_, T_)) < .024], context='FACES'); b.to_mesh(ob.data); b.free()
    trim(glove, lambda d: d.min() > .12); open_back(glove)
    N = np.array([v.normal for v in glove.data.vertices]); P_ = points(glove); glove.data.vertices.foreach_set('co', (P_ + N * .0022).ravel()); trimmed = 0; use(glove, 'SOLIDIFY', thickness=.0012, offset=1, use_even_offset=False)
    for q, n_, c, kd in ((o, 'fingers_l', SKIN, 'skin'), (glove, 'glove_l', BLACK, 'leather')): q.data.materials.clear(); q.data.materials.append(bpy.data.materials.get('flat') or bpy.data.materials.new('flat')); use(q, 'SUBSURF', levels=1); done(q, n_, None, c, kd, None, weights=Wt)
    print('LOOK hand scale', round(k, 3))
hands(); GT = tree_of('glove_l')
g = band('wrist_l', GT, at['hand_l'] + unit(at['middle_01_l'] - at['hand_l']) * .010, unit(at['middle_01_l'] - at['hand_l']), sx, .0095, .0034, '35343b', 'leather', fixed('hand_l'), True, n=30, reach=.07, tight=4)
nk = OLD['Neck']; back_ = nk.matrix_world.inverted()      # a thick neck, whose foot stays inside the shirt's collar
for v in nk.data.vertices:
    q_ = nk.matrix_world @ v.co; low_ = float(1 - step(1.655, 1.700, q_.z)); q_.x *= 1 + .30 * low_; q_.y = .012 + (q_.y - .012) * (1 + .10 * low_)
    if q_.z < 1.632: q_.x = max(-.058, min(.058, q_.x)); q_.y = max(-.036, min(.070, q_.y))
    q_.z -= .022 * float(1 - step(1.572, 1.600, q_.z))      # its hem hides behind the chest
    v.co = back_ @ q_
for n_, o in OLD.items(): o.hide_render = n_ not in ('Face', 'Hair', 'Neck'); o.hide_set(o.hide_render)
import collections; tally = collections.Counter()
for o, _ in PARTS: tally[o['of']] += len(o.data.vertices)
print('LOOK heaviest', tally.most_common(12)); print('LOOK pieces', len(PARTS), 'points', sum(len(o.data.vertices) for o, _ in PARTS))
