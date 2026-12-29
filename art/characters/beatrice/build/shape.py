"""Beatrice from the neck down, built from clean pieces over her own skeleton: body, top, trousers, boots, jacket, gloves and mask.
In an open Blender: exec(open(r'<this file>').read(), {'__file__': r'<this file>'})    It empties the open scene first.
Alone: blender -b --factory-startup --python-exit-code 1 -P shape.py        Then bake.py, paint.py and rig.py (see bake.py).
Metres; x is her left, y points backward, z up, soles at 0. Her measurements are the tables below: change those to change her figure."""
import sys, os
B_ = os.path.dirname(os.path.abspath(__file__)).replace('\\', '/'); H_ = os.path.dirname(B_); sys.path.insert(0, os.path.dirname(H_) + '/yuna/build')
for k in ('shapes', 'cloth'): sys.modules.pop(k, None)
import shapes; from shapes import *
from mathutils.kdtree import KDTree
W = H_ + '/work'; GAME = os.path.dirname(os.path.dirname(os.path.dirname(H_)))
LEATHER, RIB, FLEECE, LINING, OLIVE, DENIM, BOOT, SOLE, BLACK, PAD, STRAP, STEEL, SKIN = '94582f', '7a4426', 'e6d8bf', 'c9b79b', '66793f', '4b433e', '40352f', '26211f', '25242a', '8a7a60', '2e2725', 'a4a8ae', 'f6d6c0'

# ---- her figure. height, half width, front, back
TORSO = [(.905, .128, -.121, .058), (.95, .113, -.116, .050), (.99, .101, -.108, .044), (1.03, .102, -.106, .046), (1.08, .114, -.104, .056), (1.13, .128, -.106, .068), (1.18, .137, -.104, .076), (1.23, .135, -.088, .080), (1.27, .118, -.066, .078), (1.30, .090, -.052, .068), (1.325, .064, -.050, .052), (1.345, .046, -.038, .034), (1.365, .036, -.028, .022), (1.42, .034, -.026, .020)]      # it goes on inside the neck, or a slit shows under the jaw
HIPS = [(.70, .168, -.104, .080), (.74, .171, -.107, .090), (.78, .170, -.112, .098), (.82, .163, -.118, .098), (.86, .150, -.125, .088), (.90, .134, -.127, .070), (.93, .126, -.125, .060)]
LEG = [(.205, .070, .160, -.040, .072), (.225, .062, .170, -.052, .080), (.250, .053, .180, -.060, .088), (.29, .049, .183, -.066, .090), (.34, .049, .177, -.073, .085), (.40, .049, .165, -.083, .068), (.46, .046, .160, -.092, .056), (.52, .040, .161, -.096, .055), (.60, .030, .165, -.099, .062), (.68, .018, .168, -.103, .074), (.76, .008, .170, -.110, .092), (.94, .008, .150, -.12, .08)]      # inner, outer, front, back
JACKET = [(.758, .182, -.152, .104), (.772, .185, -.155, .108), (.812, .187, -.158, .111), (.822, .198, -.168, .122), (.842, .212, -.177, .138), (.89, .206, -.172, .135), (.95, .188, -.164, .114), (.985, .178, -.162, .105), (1.03, .173, -.167, .101), (1.08, .177, -.186, .106), (1.13, .185, -.194, .114), (1.17, .188, -.178, .119), (1.21, .188, -.146, .121), (1.25, .178, -.114, .118), (1.28, .158, -.078, .113), (1.31, .124, -.048, .104), (1.335, .090, -.026, .090), (1.35, .074, -.014, .078)]
SLEEVE = [(-.075, .040), (-.055, .066), (-.03, .078), (0, .081), (.05, .076), (.11, .068), (.17, .066), (.22, .066), (.28, .067), (.34, .068), (.375, .064), (.395, .054), (.402, .047), (.43, .046), (.448, .045), (.4485, .041), (.430, .039)]      # along the arm, thickness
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

# ---- what follows which bone
def spine(p):
    z = p[:, 2]; f = step(-.070, -.125, p[:, 1]); a, b, c = step(.90, .97, z), step(1.02 - .05 * f, 1.10 - .06 * f, z), step(1.13 - .09 * f, 1.22 - .12 * f, z);      # in front the bend lies below the chest, which must never warp
    n = step(1.315, 1.345, z); return {'pelvis': 1 - a, 'spine_01': a * (1 - b), 'spine_02': b * (1 - c), 'spine_03': c * (1 - n), 'neck_01': n}
def legs(p):
    x, y, z = p.T; up = step(.785, .892, z + .20 * np.maximum(0, y + .035)); left = step(-.024, .024, x); calf = 1 - step(.418, .518, z); foot = 1 - step(.095, .150, z); ball = (1 - step(-.118, -.082, y)) * (z < .15); out = {'pelvis': up}
    for s, k in (('_l', left), ('_r', 1 - left)): d = (1 - up) * k; out['thigh' + s] = d * (1 - calf); out['calf' + s] = d * calf * (1 - foot); out['foot' + s] = d * calf * foot * (1 - ball); out['ball' + s] = d * calf * foot * ball
    return out
def copied(*src):      # from her former clothes, which moved well
    pts, names, share = [], None, []
    for o in src:
        names = names or [g.name for g in o.vertex_groups]; k = {g.index: names.index(g.name) for g in o.vertex_groups}
        for v in o.data.vertices: row = np.zeros(len(names)); [row.__setitem__(k[g.group], g.weight) for g in v.groups]; pts.append(v.co.copy()); share.append(row)
    share = np.array(share); t = KDTree(len(pts)); [t.insert(p, i) for i, p in enumerate(pts)]; t.balance()
    def of(p):
        out = np.zeros((len(p), len(names)))
        for i, q in enumerate(p):
            got = t.find_n(V(q), 8); w = np.array([1 / (g[2] + .004) ** 2 for g in got]); out[i] = (w[:, None] * share[[g[1] for g in got]]).sum(0) / w.sum()
        return {n: out[:, i] for i, n in enumerate(names) if out[:, i].max() > .01}
    return of

# ---- start: her old self, for the skeleton, the head and the way her jacket moved
for o in list(bpy.data.objects): bpy.data.objects.remove(o, do_unlink=True)
for m in list(bpy.data.materials): bpy.data.materials.remove(m)
KEPT = H_ + '/before_outfit.glb'
if not os.path.exists(KEPT): import shutil; shutil.copyfile(H_ + '/body_unfinished.glb', KEPT)
bpy.ops.import_scene.gltf(filepath=KEPT); arm = next(o for o in bpy.data.objects if o.type == 'ARMATURE'); OLD = {o.name: o for o in arm.children if o.type == 'MESH'}
for o in list(bpy.data.objects):
    if o.type == 'MESH' and o.name not in OLD: bpy.data.objects.remove(o)
for o in OLD.values():
    for m in o.modifiers: m.show_viewport = m.show_render = False
at = {b.name: np.array(b.head_local) for b in arm.data.bones}; was = lambda name: OLD.get(name) or OLD['Body']      # somebody new has only the sculpt's body to learn from
def off_legs(w):      # a jacket hangs from the back: whatever would follow a leg follows the lowest bone of the spine
    def of(p):
        out = {}
        for k, v in w(p).items(): k = 'spine_01' if k.startswith(('thigh', 'calf', 'foot', 'ball')) else k; out[k] = out.get(k, 0) + v
        return out
    return of
# The jacket's own bones: coat0_1, coat0_2 and so on, which the game swings by itself. All round her, open in front. Angles: 0 front, 90 her left
COAT, COAT_Z = [24, 58, 92, 136, 180, 224, 268, 302, 336], (1.055, .915, .765)
bpy.context.view_layer.objects.active = arm; arm.hide_set(False); arm.select_set(True); bpy.ops.object.mode_set(mode='EDIT'); eb = arm.data.edit_bones
for b in [b for b in eb if b.name.startswith('flap')]: eb.remove(b)
for i_, a_ in enumerate(COAT):
    ring = [V((*[float(q) for q in oval(math.radians(a_), *[np.interp(z_, [r[0] for r in JACKET], [r[k] for r in JACKET]) for k in (1, 2, 3)])], z_)) for z_ in COAT_Z]; last = eb['spine_02']
    for k_ in (0, 1): b = eb.new(f'coat{i_}_{k_ + 1}'); b.head, b.tail, b.parent, last = ring[k_], ring[k_ + 1], last, b
bpy.ops.object.mode_set(mode='OBJECT')
hang = off_legs(copied(was('Jacket')))
def w_jacket(p):
    z, side = p[:, 2], np.abs(p[:, 0]); out = {}; arms = step(.140, .180, side) * step(1.10, 1.20, z); up_ = step(1.00, 1.15, z); body = {'spine_02': 1 - up_, 'spine_03': up_}      # it hangs from the shoulders, so it bends slowly. Only the armhole knows about the arm, never the front
    for k, v in hang(p).items():
        if k.startswith(('flap', 'coat')): k = 'spine_01'
        out[k] = out.get(k, 0) + v * arms
    for k, v in body.items(): out[k] = out.get(k, 0) + v * (1 - arms)
    free = step(1.075, .940, z); second = step(.965, .860, z); out = {k: v * (1 - free) for k, v in out.items()}; a = np.degrees(np.arctan2(p[:, 0], -(p[:, 1] + .02))) % 360; a = np.clip(a, COAT[0], COAT[-1])
    for i in range(len(COAT)):
        near = np.maximum(0, np.where(a <= COAT[i], 1 - (COAT[i] - a) / (COAT[i] - COAT[i - 1] if i else 99), 1 - (a - COAT[i]) / (COAT[i + 1] - COAT[i] if i < len(COAT) - 1 else 99))); near = near * near * (3 - 2 * near); out[f'coat{i}_1'] = free * near * (1 - second); out[f'coat{i}_2'] = free * near * second
    return out
w_sleeve = copied(was('SleeveL')); w_fleece = copied(was('Collar'))
scene = bpy.context.scene; made_before = set(bpy.data.objects)

# ---- body: chest, waist and belly
# Her chest is the one the owner approved, read off her former top. Never flatten it into a shelf
f_v = points(was('Front')); f_t = BVHTree.FromPolygons([tuple(q) for q in f_v], [tuple(q.vertices) for q in was('Front').data.polygons]); CX, CZ = np.linspace(0, .144, 49), np.linspace(1.03, 1.29, 88); CHEST = np.zeros((len(CZ), len(CX)))
for i_, z_ in enumerate(CZ):
    for k_, x_ in enumerate(CX): got_ = [h[0].y for h in (f_t.ray_cast(V((sg * x_, -.6, z_)), V((0, 1, 0)), .7) for sg in (1, -1)) if h[0]]; CHEST[i_, k_] = np.mean(got_) if got_ else 0
for _ in range(3): e = np.pad(CHEST, 1, 'edge'); CHEST = CHEST * .4 + (e[:-2, 1:-1] + e[2:, 1:-1] + e[1:-1, :-2] + e[1:-1, 2:]) * .15
CHEST_SIZE, CHEST_LOW, CHEST_SHORT = .74, 1.066, 1.35      # how far forward, the height it rests at, and how much shorter from there to its top than in her former top
def bust(x, z, yf, valley):      # how far forward of a flat chest
    x = np.abs(x); z = np.broadcast_to(z, x.shape); low = z; z = 1.070 + (z - CHEST_LOW) * CHEST_SHORT; u, w = np.clip(x / CX[1], 0, 47.999), np.clip((z - CZ[0]) / (CZ[1] - CZ[0]), 0, 86.999); i, k = w.astype(int), u.astype(int); fu, fw = u - k, w - i; y = (CHEST[i, k] * (1 - fu) + CHEST[i, k + 1] * fu) * (1 - fw) + (CHEST[i + 1, k] * (1 - fu) + CHEST[i + 1, k + 1] * fu) * fw
    b = np.maximum(0, yf - y) * step(.136, .112, x) * step(1.052, 1.092, z) * step(1.275, 1.235, z); b = b * CHEST_SIZE * (1 - .22 * step(1.110, 1.180, low)); return b - valley * np.exp(-(x / .017) ** 2) * np.clip(b / .06, 0, 1)
def torso_at(a, z, more=0., valley=.026):
    T = even(TORSO, 90); hw, yf, yb = (np.interp(z, T[:, 0], T[:, k]) for k in (1, 2, 3)); x, y = oval(a, hw + more, yf - more, yb + more, .88); front = np.cos(a) > 0; b = bust(x, z, y + more, valley)
    if np.ndim(b): b = (b + np.roll(b, 1, -1) + np.roll(b, -1, -1)) / 3
    y = y - np.where(front, b, 0); y = y + np.where(front, .0045 * np.exp(-(x / .012) ** 2) * step(1.06, 1.0, z) * (z > .90) + .009 * np.exp(-(x / .0042) ** 2 - ((z - .968) / .0065) ** 2), 0); return x, y      # a soft line down her belly, and the navel
def grid_of(fn, As, Zs): return np.array([np.stack([*fn(As, np.full(len(As), z)), np.full(len(As), z)], -1) for z in Zs])
A = np.radians(np.unique(np.r_[np.arange(0, 360, 5.), np.arange(-20, 21, 1.5) % 360])); sheet(grid_of(torso_at, A, np.r_[np.linspace(.905, .955, 10), np.linspace(.958, .980, 9), np.linspace(.985, 1.415, 68)]), 'skin', SKIN, spine, closed=True, kind='skin', hide=lambda c, k: 1.035 < c[2] < 1.165 or c[2] > 1.0 and c[1] > .012 and c[2] < 1.29)
def top():
    n, m = 52, 96; As = np.arange(m) * 2 * math.pi / m; G = np.zeros((n, m, 3))
    for j, a in enumerate(As):
        x0, _ = torso_at(np.array([a, a]), np.array([1.18, 1.18])); x0 = abs(x0[0]); hi = 1.188 + .10 * min(1, x0 / .115) ** 2.6 if math.cos(a) > 0 else 1.262; lo = 1.012 + .004 * math.sin(a * 3 + 1)
        for i, z in enumerate(np.linspace(lo, hi, n)): G[i, j, 2] = z
    for i in range(n):
        x, y = torso_at(As, G[i, :, 2], .0045, .013); low = 1 - step(1.03, 1.105, G[i, :, 2]); fr = np.cos(As) > .1; G[i, :, 0] = x; G[i, :, 1] = y - fr * (low * .0035 + .0022 * np.sin(x * 60 + G[i, :, 2] * 130) * step(1.09, 1.05, G[i, :, 2]))
    for _ in range(2): G[:, :, 1] = (G[:, :, 1] * 2 + np.roll(G[:, :, 1], 1, 1) + np.roll(G[:, :, 1], -1, 1)) / 4
    f = folds(np.broadcast_to(As, (n, m)), G[..., 2], [(-52, 1.074, -8, 1.050, .008, .0045), (54, 1.070, 14, 1.046, .008, .004), (-34, 1.044, 4, 1.032, .007, .003)], .12); out = unit((G - G.mean(1, keepdims=True)) * (1, 1, 0)); sheet(G + out * f[..., None], 'top', OLIVE, spine, closed=True, thick=.0035, inside='465429', hide=lambda c, k: c[1] > .035 and c[2] > 1.03 or k == 2 and c[2] > 1.03)
top()

# ---- trousers
LEG_FOLDS = [(20, .770, 70, .720, .012, .007), (-35, .775, 20, .738, .012, .007), (15, .725, 55, .690, .010, .005), (200, .765, 150, .725, .013, .007), (165, .700, 120, .675, .011, .005), (140, .505, 215, .485, .011, .009), (205, .470, 135, .447, .012, .010), (145, .428, 220, .412, .011, .008), (240, .52, 300, .50, .009, .005), (60, .545, 105, .515, .010, .006), (65, .405, 125, .375, .012, .008), (-60, .398, -15, .365, .011, .007), (15, .352, 95, .318, .013, .010), (-20, .345, -95, .310, .013, .010), (130, .345, 200, .315, .013, .010), (60, .290, 0, .262, .013, .012), (-15, .300, -80, .268, .012, .011), (95, .292, 170, .258, .013, .012), (190, .285, 260, .262, .012, .011), (40, .245, 110, .232, .010, .009), (-40, .246, 10, .232, .010, .008), (150, .243, 230, .232, .010, .009)]
def trousers():
    m = 96; F_ = np.arange(m) * 2 * math.pi / m; zs = np.r_[np.linspace(.932, .80, 24), np.linspace(.79, .53, 40), np.linspace(.524, .205, 62)]; L, Hp = even(LEG, 110), even(HIPS, 60); G = np.zeros((len(zs), m, 3))
    for i, z in enumerate(zs):
        xi, xo, yf, yb = (np.interp(z, L[:, 0], L[:, k]) for k in (1, 2, 3, 4)); x, y = oval(F_, (xo - xi) / 2, yf, yb, .90, (xi + xo) / 2); b = float(step(.722, .775, z))
        if b > 0:      # above the crotch both legs share one pair of hips
            hw, hf, hb = (np.interp(z, Hp[:, 0], Hp[:, k]) for k in (1, 2, 3)); d = (np.degrees(F_) + 30) % 360; outer = d <= 240; h = np.radians(np.clip(d / 240 * 180, 0, 180)); hx, hy = oval(h, hw, hf, hb, .90); t = np.clip((d - 240) / 120, 0, 1); hx = np.where(outer, hx, 0); hy = np.where(outer, hy, hb + (hf - hb) * t); seat = .010 * np.exp(-((z - .815) / .045) ** 2) * np.exp(-((hx - .075) / .05) ** 2) * (hy > .03); hy = hy + seat - .010 * (hy > .03) * np.exp(-(hx / .012) ** 2) * step(.90, .84, z); x, y = lerp(x, hx, b), lerp(y, hy, b)
        x = np.maximum(x, .0055 * float(step(.742, .722, z))); G[i] = np.stack([x, y, np.full(m, z)], 1)
    c = G.mean(1, keepdims=True); out = unit((G - c) * (1, 1, 0)); f = folds(np.broadcast_to(F_, G.shape[:2]), G[..., 2], LEG_FOLDS); edge = (G[..., 0] < .012) & (G[..., 2] > .70); f = np.where(edge, 0, f); G = G + out * f[..., None]; G[..., 0] = np.where(G[..., 2] > .738, np.maximum(G[..., 0], 0), np.maximum(G[..., 0], .003)); inner = lambda c_: c_[0] < .0008 and c_[2] > .77
    sheet(G, 'trousers_l', DENIM, legs, closed=True, both=True, skip=inner)
trousers()
LEGS = tree_of('trousers_l'); leg_mid = lambda z: np.array([(table(LEG, z, 1) + table(LEG, z, 2)) / 2, (table(LEG, z, 3) + table(LEG, z, 4)) / 2, z])
# belt and its loops
belt = band('belt', LEGS, (0, -.03, .903), (0, 0, 1), (0, -1, 0), .0155, .0045, STRAP, 'leather', fixed('pelvis'), n=72, reach=.22, tight=10)
for i, a in enumerate((32, -32, 78, -78, 140, -140)):
    p, d = belt(a); t = np.cross((0, 0, 1), d); done(loft([[p + t * i_ * .006 + d * j_ + np.array((0, 0, z)) for i_, j_ in ((-1, -.004), (1, -.004), (1, .003), (-1, .003))] for z in (-.024, .024)]), f'loop{i}', None, DENIM, 'cloth', .0012, 1, both=False, weights=fixed('pelvis'))
# knee pads: a rim, a plate and four rivets
oct_ = lambda w, h, c: [(-w + c, h), (w - c, h), (w, h - c), (w * .92, -h + c * 1.4), (w - c * 1.2, -h), (-w + c * 1.2, -h), (-w * .92, -h + c * 1.4), (-w, h - c)]
KP = (.1035, -.10, .468); patch('knee_rim_l', LEGS, oct_(.044, .070, .016), KP, (0, 1, 0), (1, 0, 0), (0, 0, 1), .0075, '5b4f41', 'pad', legs, .003, True, smooth=2); patch('knee_pad_l', LEGS, oct_(.036, .060, .014), KP, (0, 1, 0), (1, 0, 0), (0, 0, 1), .0145, PAD, 'pad', legs, .006, True, smooth=3)
K_ = tree_of('knee_pad_l')
for i, (x, z) in enumerate(((-.023, .040), (.023, .040), (-.019, -.040), (.019, -.040))):
    h = K_.ray_cast(V((KP[0] + x, -.4, KP[2] + z)), V((0, 1, 0))); q, n_ = np.array(h[0]), np.array(h[1]); n_ = n_ if n_[1] < 0 else -n_; done(turned([(0, .0046), (.6, .0044), (1, .0028)], q - n_ * .001, q + n_ * .0026, 10), f'rivet{i}_l', None, '3a3430', 'dark', None, both=True, weights=legs)
# right thigh: two straps with buckles and a tool pouch. Left thigh: a cargo pocket
R_ = tree_of('trousers_r')
for i, z in enumerate((.662, .606)):
    c = leg_mid(z) * (-1, 1, 1); g = band(f'thigh_strap{i}', R_, c, (0, 0, 1), (0, -1, 0), .0125, .0042, STRAP, 'leather', legs, n=48, tilt=lambda a: .008 * math.sin(a), reach=.14); p, d = g(18); frame_piece(f'thigh_buckle{i}', p - d * .001, d, (0, 0, 1), .0150, .0150, .0042, .0050, STEEL, legs)
def box(name, x0, x1, y0, y1, z0, z1, colour, weights, taper=.0, kind='leather', w=.0035): q = [[(x0, y0 + taper * k, z), (x1, y0 + taper * k + .002, z), (x1, y1 - taper * k - .002, z), (x0, y1 - taper * k, z)] for z, k in ((z0, 1), (z0 + (z1 - z0) * .3, .4), (z1, 0))]; return done(loft(q), name, None, colour, kind, w, 2, both=False, weights=weights)
box('pouch', -.150, -.222, -.082, -.004, .575, .728, '4a3a31', fixed('thigh_r'), .006); box('pouch_flap', -.158, -.2265, -.086, 0, .706, .738, '3b2e28', fixed('thigh_r'), 0); box('pouch_tab', -.205, -.2295, -.050, -.034, .668, .712, STRAP, fixed('thigh_r'), 0, w=.002)
box('cargo', .150, .1935, -.060, .044, .578, .712, '544b45', fixed('thigh_l'), .004, 'cloth', .006); box('cargo_flap', .150, .1985, -.064, .048, .694, .732, '4b433e', fixed('thigh_l'), 0, 'cloth', .004); done(turned([(0, .0065), (.7, .006), (1, .004)], (.196, -.008, .706), (.2015, -.008, .706), 12), 'cargo_button', 'thigh_l', STEEL, 'metal', None, both=False)

# ---- boots
FOOT = [(.086, .024, .070), (.080, .036, .098), (.066, .043, .118), (.040, .046, .130), (.010, .046, .134), (-.018, .046, .130), (-.045, .047, .112), (-.070, .050, .090), (-.095, .0525, .0755), (-.120, .052, .069), (-.140, .046, .062), (-.154, .034, .052), (-.161, .018, .041)]      # from heel to toe: y, half width, how high
foot_x = lambda y: .1185 + .012 * step(.03, -.15, y); FT = np.array(FOOT)[::-1]
def foot_ring(y, grow=0., low=.020, n=22): w, t = np.interp(y, FT[:, 0], FT[:, 1]) + grow, np.interp(y, FT[:, 0], FT[:, 2]) + grow; a = np.linspace(0, math.pi, n); e = .72; return [(foot_x(y) + w * np.sign(math.cos(k)) * abs(math.cos(k)) ** e, y, low + (t - low) * abs(math.sin(k)) ** (e * 1.1)) for k in a]
ys = np.r_[np.linspace(.086, .066, 7), np.linspace(.055, -.13, 22), np.linspace(-.138, -.161, 9)]; done(loft([foot_ring(y) for y in ys]), 'boot_l', None, BOOT, 'boot', None, weights=legs)
yc = np.r_[-.098, -.0985, np.linspace(-.102, -.13, 7), np.linspace(-.138, -.1625, 9)]; done(loft([foot_ring(y, .0008 if i == 0 else .0036 - (.001 if y < -.15 else 0)) for i, y in enumerate(yc)]), 'toecap_l', None, '4d3f37', 'boot', None, weights=legs)
def shaft():
    zs = np.linspace(.098, .262, 30); m = 40; As = np.arange(m) * 2 * math.pi / m; G = []
    for z in zs: hw, hd = np.interp(z, [.098, .13, .17, .215, .262], [.044, .0425, .045, .050, .0535]), np.interp(z, [.098, .13, .17, .215, .262], [.053, .050, .053, .058, .062]); cy = np.interp(z, [.098, .15, .262], [.022, .018, .018]); x, y = oval(As, hw, cy - hd, cy + hd, .92, float(np.interp(z, [.098, .262], [.1165, .1135]))); G.append(np.stack([x, y, np.full(m, z)], 1))
    G = np.array(G); c = G.mean(1, keepdims=True); G = G + unit(G - c) * folds(np.broadcast_to(As, G.shape[:2]), G[..., 2], [(60, .140, 130, .124, .009, .005), (-60, .142, -130, .126, .009, .005), (150, .150, 210, .146, .008, .004)], .05)[..., None]; sheet(G, 'shaft_l', BOOT, legs, closed=True, thick=.004, inside='2b2422', both=True, kind='boot')
shaft(); BT = tree_of('shaft_l', 'boot_l', 'toecap_l')
def sole(name, y0, y1, z0, z1, grow, colour, w=.0015):
    q = np.linspace(y0, y1, 26); o = [(foot_x(y) + np.interp(y, FT[:, 0], FT[:, 1]) + grow, y) for y in q] + [(foot_x(y) - np.interp(y, FT[:, 0], FT[:, 1]) - grow, y) for y in q[::-1]]; return done(slab(o, 'z', z0, z1), name, None, colour, 'sole', w, 1, weights=legs)
sole('sole_edge_l', .089, -.165, .017, .027, .0045, '39302b'); sole('heel_l', .089, .026, .0, .018, .0035, SOLE); sole('tread_l', .004, -.164, .0, .018, .0030, SOLE)
g = band('boot_strap_l', BT, (.1135, .018, .222), (0, 0, 1), (0, -1, 0), .0105, .0040, '33291f', 'leather', legs, True, reach=.10); p, d = g(80); frame_piece('boot_buckle_l', p - d * .001, d, (0, 0, 1), .0125, .0135, .0032, .0040, STEEL, legs, True)
g = band('ankle_strap_l', BT, (.1185, .004, .098), unit(np.array((0, .62, .78))), (0, -1, 0), .0095, .0036, '33291f', 'leather', legs, True, reach=.14, tight=3, arc=(-118, 118), n=40); p, d = g(52); frame_piece('ankle_buckle_l', p - d * .001, d, (0, .62, .78), .0120, .0125, .0030, .0036, STEEL, legs, True)
band('boot_cuff_l', BT, (.1135, .018, .250), (0, 0, 1), (0, -1, 0), .0100, .0035, '4d3f37', 'leather', legs, True, reach=.10)
def laces():      # crossed over the tongue, up the instep and the shaft
    c = lambda t: (lambda z, y: (z, y))(*(np.interp(t, [0, .35, .5, 1], [.094, .125, .140, .205]), 0)); rows = np.linspace(0, 1, 8); P = []
    for t in rows:
        z = np.interp(t, [0, .3, 1], [.100, .128, .206]); r = []
        for g_ in (-1, 0, 1):
            x = .1165 + g_ * .0135
            if z < .128: h = BT.ray_cast(V((x, np.interp(z, [.10, .128], [-.060, -.034]), .30)), V((0, 0, -1)))
            else: h = BT.ray_cast(V((x, -.30, z)), V((0, 1, 0)))
            n_ = np.array(h[1]); n_ = n_ if n_ @ (0, -1, .5) > 0 else -n_; r.append(np.array(h[0]) + n_ * .0022)
        P.append(r)
    k = 0
    def cord(a, b, c_, nm): q = curve([a, b, c_], 7); done(turned_line(q, .0021), nm, None, '15110f', 'dark', None, weights=legs)
    for i in range(len(P) - 1): cord(P[i][0], (P[i][1] + P[i + 1][1]) / 2 + (0, -.0015, .0005), P[i + 1][2], f'lace_a{i}_l'); cord(P[i][2], (P[i][1] + P[i + 1][1]) / 2 + (0, -.0005, 0), P[i + 1][0], f'lace_b{i}_l')
    e = P[-1][1]
    for i, w in enumerate(([(0, 0, 0), (.014, -.012, .010), (.024, -.012, 0), (.012, -.006, -.002)], [(0, 0, 0), (-.014, -.012, .010), (-.024, -.012, 0), (-.012, -.006, -.002)], [(0, 0, 0), (.010, -.010, -.012), (.013, -.009, -.032)], [(0, 0, 0), (-.009, -.010, -.014), (-.012, -.010, -.036)])): done(turned_line(curve([e + np.array(q) for q in w], 12), .0017), f'bow{i}_l', None, '15110f', 'dark', None, weights=legs)
def turned_line(L, r, n=6):
    L = np.asarray(L, float); t = unit(np.gradient(L, axis=0)); u = unit(np.cross(t, (.3, 1, .2))); v = np.cross(t, u); return loft([[p + (a * math.cos(k * 2 * math.pi / n) + b * math.sin(k * 2 * math.pi / n)) * r for k in range(n)] for p, a, b in zip(L, u, v)])
laces()

# ---- jacket
z_of = lambda py: 1.3946 - py * .000995; x_of = lambda px: (px - 350) * .000995
PY = np.array([37, 62, 90, 118, 158, 188, 215, 250, 300, 345, 420, 480, 540, 600, 628], float); XI = np.array([424, 430, 434, 435, 435, 437, 440, 440, 439, 438, 441, 446, 457, 469, 475], float)
edge_x = lambda z: np.interp(z, z_of(PY)[::-1], x_of(XI)[::-1]) + .004 + .040 * step(1.10, 1.24, z)      # the jacket's own edge stays hidden behind the fleece
J_FOLDS = [(40, 1.09, 75, 1.02, .016, .008), (52, .985, 95, 1.03, .015, .009), (30, .93, 62, .885, .016, .008), (70, .925, 110, .875, .017, .010), (105, 1.10, 135, 1.03, .015, .008), (112, 1.01, 140, .985, .014, .007), (118, .925, 150, .880, .017, .010), (165, .935, 195, .900, .015, .006), (125, 1.20, 142, 1.12, .014, .007), (28, .872, 60, .846, .013, .008), (82, .865, 112, .842, .013, .009), (130, .862, 160, .842, .013, .008)]; J_FOLDS += [(-a, b, -c + 6, d + .008, w, h * .9) for a, b, c, d, w, h in J_FOLDS]
def jacket():
    m = 109; T = even(JACKET, 120); zs = np.r_[np.linspace(.758, .815, 9), np.linspace(.820, .87, 14), np.linspace(.88, 1.22, 44), np.linspace(1.23, 1.35, 22)]; G = np.zeros((len(zs), m, 3))
    for i, z in enumerate(zs):
        hw, yf, yb = (np.interp(z, T[:, 0], T[:, k]) for k in (1, 2, 3)) if z > .84 else (table(JACKET, z, k) for k in (1, 2, 3)); a = np.linspace(0, math.pi, 400); x, y = oval(a, hw, yf, yb, .84); y = y - np.where(a < 1.2, .0, 0); xe = min(edge_x(z), hw * .8); k = int(np.argmax(x > xe)); x, y, a = np.r_[xe, x[k:]], np.r_[np.interp(xe, x[k - 1:k + 1], y[k - 1:k + 1]), y[k:]], a[max(k - 1, 0):]; s_ = np.r_[0, np.cumsum(np.hypot(np.diff(x), np.diff(y)))]; t = np.linspace(0, s_[-1], m // 2 + 1); h = np.stack([np.interp(t, s_, x), np.interp(t, s_, y), np.full(len(t), z)], 1); h[-1, 0] = 0; G[i] = np.vstack([h[:-1], h[::-1] * (-1, 1, 1)])
    c = np.array((0, -.03, 0)); q = (G - c) * (1, 1, 0); ang = np.arctan2(q[..., 0], -q[..., 1]); f = folds(ang, G[..., 2], J_FOLDS, .19); f = f * step(.818, .845, G[..., 2]) * step(0, .03, np.abs(G[..., 0]) - edge_x(G[..., 2])[..., None][..., 0]); G = G + unit(q) * f[..., None]
    G[..., 2] += -.008 * step(.3, 1, -G[..., 1] / .16) * step(.90, .82, G[..., 2]); sheet(G, 'jacket', LEATHER, w_jacket, thick=.0065, inside=LINING, hide=lambda c, k: c[2] > 1.296 or k == 2 and c[2] > 1.10 and abs(c[0]) > .11); return G
JG = jacket(); JT = tree_of('jacket')
# (the fleece follows after the sleeves, since it lies over both)
# back belt with loops, slanted pockets, shoulder straps
g = band('back_belt', JT, (0, -.02, .978), (0, 0, 1), (0, -1, 0), .0150, .0042, BLACK, 'leather', w_jacket, n=60, reach=.30, tight=2, arc=(86, 274))
for i, a in enumerate((148, 212)):
    p, d = g(a); t = np.cross((0, 0, 1), d); done(loft([[p + t * i_ * .0065 + d * j_ + np.array((0, 0, z)) for i_, j_ in ((-1, -.005), (1, -.005), (1, .003), (-1, .003))] for z in (-.026, .026)]), f'back_loop{i}', None, LEATHER, 'leather', .0012, 1, both=False, weights=w_jacket)
for s_, g_ in (('l', 1), ('r', -1)):
    d = np.array((g_ * .62, -.78, 0)); ac = np.array((g_ * .78, .62, 0)); patch(f'welt_{s_}', JT, [(-.026, .026), (-.019, .031), (.030, -.027), (.023, -.032)], (g_ * .168, -.120, .918), -d, ac * g_ * g_, (0, 0, 1), .0042, '7d4827', 'leather', w_jacket, .0015, rows=(.5,))
# ---- sleeves
S0, S1, S2 = at['upperarm_l'], at['lowerarm_l'], at['hand_l']; U = unit(S2 - S0); L1 = float((S1 - S0) @ U); L2 = float((S2 - S0) @ U); sx = unit(np.cross(U, (0, 1., 0))); sy = np.cross(U, sx)      # sx points up and out from the arm
def arm_mid(t): return np.stack([np.interp(t, [-.1, 0, L1, L2, L2 + .1], [q[c] for q in (S0 - U * .1, S0, S1, S2, S2 + U * .1)]) for c in range(3)], -1)
if sx[2] < 0: sx, sy = -sx, -sy
S_FOLDS = [(20, .075, 95, .105, .014, .009), (-30, .09, -100, .12, .014, .009), (200, .06, 130, .09, .013, .010), (40, .165, 110, .195, .014, .011), (-20, .175, -95, .150, .014, .010), (150, .175, 230, .185, .013, .013), (165, .215, 90, .235, .013, .012), (200, .225, 265, .245, .013, .011), (10, .245, 75, .275, .014, .012), (-15, .285, -80, .262, .014, .011), (100, .300, 170, .318, .014, .012), (-110, .305, -175, .330, .013, .011), (20, .335, 85, .352, .013, .011), (-25, .345, -90, .358, .012, .010)]
END = SLEEVE[-1][0]
def sleeves():
    m = 64; As = np.arange(m) * 2 * math.pi / m; k = L2 / .4 * .985; ts = np.r_[np.linspace(-.075, .39, 72), np.linspace(.394, .404, 5), np.linspace(.41, .448, 6), .4485, .430]; T = np.array(SLEEVE); G = np.zeros((len(ts), m, 3))
    for i, t in enumerate(ts): r = np.interp(t, T[:-2, 0], T[:-2, 1]) if i < len(ts) - 2 else T[i - len(ts), 1]; e = .94; G[i] = arm_mid(t * k) + sx * (np.cos(As) * r)[:, None] + sy * (np.sin(As) * r)[:, None]
    f = folds(np.broadcast_to(As, G.shape[:2]), np.broadcast_to(ts[:, None], G.shape[:2]), S_FOLDS, .066) * step(.392, .372, ts)[:, None]; G = G + unit(G - G.mean(1, keepdims=True)) * f[..., None]; sheet(G, 'sleeve_l', LEATHER, w_sleeve, closed=True, both=True); return k
KS = sleeves(); ST = tree_of('sleeve_l')
# ---- fleece: the collar's back is her old one, which had the drawing's outline. The lapels are laid over jacket and shoulder like heavy cloth: never through them
OUT_Y, OUT_X = np.array([37, 62, 90, 112, 124, 134, 146, 158, 168, 178, 188, 215, 250, 300, 345, 420, 480, 540, 600, 628], float), np.array([424, 466, 512, 548, 553, 540, 512, 492, 486, 500, 519, 503, 485, 465, 460, 453, 457, 469, 482, 489], float)
DRAPE = {}; COLLAR_ARM = .07      # how much of an arm's movement the collar takes
def w_drape(p):      # collar and lapels share one way of moving, so they never slide through each other
    out = {k: np.zeros(len(p)) for k in DRAPE['w']}
    for i, c in enumerate(p):
        g = DRAPE['tree'].find_n(V(c), 4); h = np.array([1 / (k[2] + .001) for k in g]); h /= h.sum(); ids = [k[1] for k in g]
        for k, v in DRAPE['w'].items(): out[k][i] = (v[ids] * h).sum()
    return out
def w_lapel(p):
    high = step(1.09, 1.17, p[:, 2]); a, b = w_jacket(p), w_drape(p); return {k: a.get(k, 0) * (1 - high) + b.get(k, 0) * high for k in set(a) | set(b)}
def lapel():
    zs = np.linspace(1.306, z_of(628) + .002, 88); tt = np.linspace(0, 1, 17); xi, xo = np.interp(zs, z_of(PY)[::-1], x_of(XI)[::-1]) - .001, np.interp(zs, z_of(OUT_Y)[::-1], x_of(OUT_X)[::-1]); xo = np.maximum(xo, xi + .011); xo = np.convolve(np.pad(xo, 1, 'edge'), [.2, .6, .2], 'valid'); X = xi[:, None] + (xo - xi)[:, None] * tt; Z = np.tile(zs[:, None], (1, 17)); Y_ = np.zeros_like(X); T = even(JACKET, 120)
    for i in range(len(zs)):
        hw, yf, yb = (np.interp(zs[i], T[:, 0], T[:, k]) for k in (1, 2, 3))
        for j in range(17):
            q = min(X[i, j] / hw, .93); y = (yf + yb) / 2 - (yb - yf) / 2 * math.sqrt(1 - (q ** (1 / .84)) ** 2) ** .84
            for t in (JT, ST):
                h = t.ray_cast(V((X[i, j], -.5, zs[i])), V((0, 1, 0)), .6)
                if h[0]: y = min(y, h[0].y)
            Y_[i, j] = y
    for _ in range(26): e = np.pad(Y_, 1, 'edge'); Y_ = np.minimum(Y_, (e[:-2, 1:-1] + e[2:, 1:-1] + e[1:-1, :-2] + e[1:-1, 2:]) / 4)
    for _ in range(4): e = np.pad(Y_, 1, 'edge'); Y_ = Y_ * .4 + (e[:-2, 1:-1] + e[2:, 1:-1] + e[1:-1, :-2] + e[1:-1, 2:]) * .15
    wide = np.clip((xo - xi) / .06, .25, 1)[:, None]; Y_ -= .0050 + .0065 * wide * np.sin(math.pi * np.clip(.10 + .88 * tt, 0, 1)) ** .6; G = np.stack([X, Y_, Z], -1); roll = [G[:, 0] + (.016, .030, 0), G[:, 0] + (.005, .017, 0), G[:, 0] + (.0008, .006, 0)]; edge = [G[:, -1] + (.0004, .0035, 0), G[:, -1] + (-.004, .0075, 0)]; G = np.stack(roll + [G[:, j] for j in range(17)] + edge, 1); cap = lambda R: R * (1, 1, 1) + (0, .006, 0); G = np.concatenate([cap(G[:1]), G, cap(G[-1:])]); sheet(G, 'lapel_l', FLEECE, w_lapel, both=True, kind='fleece', centre=(.08, .3, 1.1))
lapel()
def w_on(p):      # the collar rides on the shoulders: there it moves exactly as the outer leather below it does, so an arm on the hip cannot push through
    j = np.concatenate([points(o) for o, _ in PARTS if o['of'] == 'jacket']); q = np.concatenate([points(o) for o, _ in PARTS if o['of'] == 'sleeve_l']); j, q = j[j[:, 0] > -.002], q[(q[:, 0] > 0) & (q[:, 2] > 1.05)]; left = np.abs(p * (1, 0, 0)) + p * (0, 1, 1); found = []
    for c, w in ((j, w_jacket), (q, w_sleeve)):
        t = KDTree(len(c)); [t.insert(V(a), i) for i, a in enumerate(c)]; t.balance(); W_ = w(c); far, mix = np.zeros(len(p)), {k: np.zeros(len(p)) for k in W_}
        for i, a in enumerate(left):
            g = t.find_n(V(a), 10); h = np.array([1 / (k[2] + .004) ** 2 for k in g]); h /= h.sum(); far[i] = g[0][2]; ids = [k[1] for k in g]
            for k in W_: mix[k][i] = (W_[k][ids] * h).sum()
        found.append((far, mix))
    on_arm = step(-.012, .006, found[0][0] - found[1][0]); near = step(.060, .095, left[:, 0]); swap = lambda k: k[:-2] + {'_l': '_r', '_r': '_l'}.get(k[-2:], k[-2:]); out = {k: v * (1 - near) for k, v in w_fleece(p).items()}
    for (far, mix), part in zip(found, (1 - on_arm, on_arm)):
        for k, v in mix.items():
            for k2, side in ((k, p[:, 0] >= 0), (swap(k), p[:, 0] < 0)): out[k2] = out.get(k2, 0) + v * part * near * side
    n2 = (p ** 2).sum(1); soft = np.exp(-np.maximum(n2[:, None] + n2[None] - 2 * p @ p.T, 0) / .030 ** 2); soft /= soft.sum(1, keepdims=True)      # neighbours move alike, so it bends and never tears
    out = {k: soft @ (soft @ v) for k, v in out.items()}
    for s in ('_l', '_r'):      # it hangs from neck and shoulders: a swinging arm turns below it
        arm_ = sum((out.pop(k) for k in ('upperarm' + s, 'lowerarm' + s) if k in out), np.zeros(len(p))); out['upperarm' + s] = arm_ * COLLAR_ARM; out['clavicle' + s] = out.get('clavicle' + s, 0) + arm_ * (1 - COLLAR_ARM)
    return out
def bare_under_collar(rim=.018, reach=.05):      # in front more stays, or a lifting collar shows a hole. Leather well inside the collar's edge is never seen, so it goes
    t = tree_of('collar'); gone = 0
    for o, _ in PARTS:
        if o['of'] not in ('jacket', 'sleeve_l', 'lapel_l'): continue
        b = bmesh.new(); b.from_mesh(o.data); b.normal_update(); dead = []
        for f in b.faces:
            c = f.calc_center_median()
            if c.z > 1.280 and abs(c.x) < .128 and o['of'] != 'lapel_l': dead.append(f); continue      # inside the collar's opening
            if c.z < 1.12 or o['of'] == 'lapel_l': continue
            out = V((c.x * .9, c.y - .0, max(.05, c.z - 1.20))).normalized(); a = out.orthogonal().normalized(); e = out.cross(a)
            if all(t.ray_cast(c + (a * math.cos(u) + e * math.sin(u)) * r, out, reach)[0] is not None for r, us in ((0, (0,)), (.036 if o['of'] == 'jacket' and c.y < 0 else rim, [k * math.pi / 4 for k in range(8)])) for u in us): dead.append(f)
        gone += len(dead); bmesh.ops.delete(b, geom=dead, context='FACES'); low = []
        for v in b.verts:      # and what is left under it sinks a little, for room to move
            out = V((v.co.x * .9, v.co.y, max(.05, v.co.z - 1.20))).normalized()
            if v.co.z > 1.12 and t.ray_cast(v.co, out, reach)[0] is not None: low.append((v, out))
        for v, out in low: v.co -= out * (.005 if o['of'] == 'lapel_l' else .012)
        b.to_mesh(o.data); b.free()
    print('LOOK leather faces removed under the collar', gone)
# The collar: stands round the neck, rolls over and lies on the shoulders. Round her from one lapel (50 degrees) past the back (180) to the other: how far out and how high its foot, its crest and its edge are
COLLAR = [(50, .092, 1.285, .102, 1.305, .185, 1.222), (68, .093, 1.285, .107, 1.312, .206, 1.244), (90, .092, 1.288, .112, 1.326, .212, 1.254), (120, .086, 1.294, .110, 1.345, .197, 1.256), (150, .090, 1.300, .115, 1.355, .186, 1.252), (180, .094, 1.304, .119, 1.359, .181, 1.248)]
def collar():
    A_ = np.linspace(50, 310, 121); a = np.where(A_ > 180, 360 - A_, A_); T = even(COLLAR, 120); q = [np.interp(a, T[:, 0], T[:, k]) for k in range(1, 7)]; dirs = np.stack([np.sin(np.radians(A_)), -np.cos(np.radians(A_)), A_ * 0], -1); base = np.array((0, -.010, 0)); up = np.array((0, 0, 1)); tuck = np.ones(len(a)); LT = tree_of('lapel_l')
    at_ = lambda r, z: base + dirs * r[:, None] + up * np.asarray(z)[:, None]; foot, crest, rim = at_(q[0], q[1]), at_(q[2], q[3]), at_(q[4] + .0035 * np.sin(np.radians(A_) * 9 + 1) + .002 * np.sin(np.radians(A_) * 23), q[5]); fall = []
    for t in np.linspace(0, 1, 15): m = (crest + rim) / 2 + dirs * .012 + up * .016; fall.append(crest * (1 - t) ** 2 + m * 2 * t * (1 - t) + rim * t * t)
    F = np.stack(fall, 1); O = np.array((0, 0, 1.13)); d = F - O; far = np.linalg.norm(d, axis=-1); d /= far[..., None]; need = np.zeros_like(far); off = lerp(.0030, .0105, tuck)[:, None]
    for i in range(F.shape[0]):
        for k in range(F.shape[1]):
            for t, more in ((JT, 0), (ST, 0), (LT, -.004)):      # it lies on the leather, and on the lapels in front
                h = t.ray_cast(V(O + d[i, k] * .6), V(-d[i, k]), .55)
                if h[0]: need[i, k] = max(need[i, k], .6 - h[3] + more)
    lift = np.maximum(need + off - far, 0); lift[:, :2] *= np.array((0, .5))
    for _ in range(10): e = np.pad(lift, 1, 'edge'); lift = np.maximum(lift, (e[:-2, 1:-1] + e[2:, 1:-1] + e[1:-1, :-2] + e[1:-1, 2:]) / 4)
    lift[:, 0] = lift[:, 1] * .5; R_ = far + lift; tail = np.minimum(R_[:, -1], np.where(need[:, -1] > 0, need[:, -1] + off[:, 0] + .004, 9)); R_[:, -1] = tail; F = O + d * R_[..., None]
    stand = [foot * (1 - t) + F[:, 0] * t - dirs * .006 * math.sin(math.pi * t) for t in (0, .3, .6, .85)]; e = F[:, -1]; inw = unit(F[:, -2] - e); down = -d[:, -1]
    under = [e + down * .0045 * tuck[:, None] - inw * .0015, e + down * .0085 * tuck[:, None] + inw * .003, e + down * .0095 * tuck[:, None] + inw * .014]; G = np.stack(stand + [F[:, k] for k in range(15)] + under, 1); lid = lambda R, i: R - np.concatenate([np.repeat(d[i, :1], 4, 0) * .3, d[i], np.repeat(d[i, -1:], 3, 0) * .4]) * .008; G = np.concatenate([lid(G[:1], 0), G, lid(G[-1:], -1)]); sheet(G, 'collar', FLEECE, w_drape, both=False, kind='fleece', centre=(0, 0, 1.15))
collar()
flip_w = lambda w: (lambda p: {k[:-2] + {'_l': '_r', '_r': '_l'}.get(k[-2:], k[-2:]): v for k, v in w(p * (-1, 1, 1)).items()}); w_right = flip_w(w_sleeve); RM = np.array((-1, 1, 1))
g = band('arm_band', ST, arm_mid(.105 * KS) * RM, U * RM, sx * RM, .0125, .0040, BLACK, 'leather', w_right, n=44, reach=.13)
patch('elbow_l', ST, [(-.026, .038), (.026, .038), (.032, .010), (.028, -.022), (.013, -.042), (-.013, -.042), (-.028, -.022), (-.032, .010)], arm_mid(.232 * KS), -unit(sy * (1 if sy[1] > 0 else -1) + sx * .25), sx, -U, .0085, '6f4a35', 'leather', w_sleeve, .003, True, smooth=9)
o_ = unit(sx * .9 - sy * (.35 if sy[1] > 0 else -.35)); a_ = unit(np.cross(U, o_)); patch('arm_pocket', ST, [(-.026, .034), (.026, .034), (.026, -.034), (-.026, -.034)], arm_mid(.095 * KS), -o_, a_, -U, .0095, '8a512b', 'leather', w_sleeve, .003, False, smooth=4); patch('arm_flap', ST, [(-.029, .038), (.029, .038), (.029, .014), (-.029, .014)], arm_mid(.095 * KS), -o_, a_, -U, .0135, '9c6034', 'leather', w_sleeve, .003, False, smooth=4)

# ---- gloves: a real hand from the kit, bent to her own finger joints; the fingertips stay bare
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
    def past(p):      # how far along each finger: below 0 is under the glove
        w = Wt(p); out = np.full(len(p), -1.)
        for c, cutat in dict(index=.55, middle=.55, ring=.55, pinky=.55, thumb=.45).items():
            a, e = at[f'{c}_02_l' if c == 'thumb' else f'{c}_01_l'], at[f'{c}_03_l' if c == 'thumb' else f'{c}_02_l']; d = e - a; mine = sum(w.get(f'{c}_0{i}_l', 0) for i in (1, 2, 3)) > .5; q = ((p - a) @ d) / (d @ d) - cutat; out = np.where(mine, q, out)
        return out
    def trim(ob, test):
        P_ = points(ob); d = past(P_); b = bmesh.new(); b.from_mesh(ob.data); b.verts.ensure_lookup_table(); bmesh.ops.delete(b, geom=[f for f in b.faces if test(np.array([d[v.index] for v in f.verts]))], context='FACES'); b.to_mesh(ob.data); b.free()
    trim(o, lambda d: d.max() < -.75); trim(glove, lambda d: d.min() > .12); N = np.array([v.normal for v in glove.data.vertices]); P_ = points(glove); glove.data.vertices.foreach_set('co', (P_ + N * .0016).ravel()); use(glove, 'SOLIDIFY', thickness=.0012, offset=1, use_even_offset=False)
    for q, n_, c, kd in ((o, 'fingers_l', SKIN, 'skin'), (glove, 'glove_l', BLACK, 'leather')): q.data.materials.clear(); q.data.materials.append(bpy.data.materials.get('flat') or bpy.data.materials.new('flat')); use(q, 'SUBSURF', levels=1); done(q, n_, None, c, kd, None, weights=Wt)
    print('LOOK hand scale', round(k, 3))
hands(); GT = tree_of('glove_l')
band('wrist_l', GT, at['hand_l'] + unit(at['middle_01_l'] - at['hand_l']) * .012, unit(at['middle_01_l'] - at['hand_l']), sx, .0085, .0032, '33323a', 'leather', fixed('hand_l'), True, n=30, reach=.07, tight=4)

# ---- the mask that hangs at her neck
def mask():
    w = fixed('spine_03'); d = dict(weights=w, both=False)
    half = [(0, 1.352), (.030, 1.350), (.055, 1.338), (.068, 1.312), (.064, 1.285), (.044, 1.262), (.020, 1.240), (0, 1.232)]; ring = np.array(half + [(-x, z) for x, z in half[-2:0:-1]]); c = np.array((0, 1.298)); Z = lambda k, y, up=0.: [(c[0] + (x - c[0]) * k, y + .62 * (abs((x) * k)) ** 1.0, c[1] + (z - c[1]) * k + up) for x, z in ring]
    done(loft([Z(.96, -.098), Z(1.0, -.112), Z(.95, -.122), Z(.62, -.140, .002), Z(.30, -.146, .004)]), 'mask', None, '3a3d44', 'metal', .0022, 2, angle=24, **d)
    nose = lambda k, y: [(x * k, y + yy, 1.316 + (z - 1.316) * k) for x, z, yy in ((-.011, 1.350, .004), (.011, 1.350, .004), (.017, 1.330, 0), (.013, 1.292, -.004), (-.013, 1.292, -.004), (-.017, 1.330, 0))]; done(loft([nose(1.06, -.136), nose(1.0, -.153), nose(.72, -.157)]), 'mask_nose', None, '9aa0a8', 'metal', .0015, 2, **d)
    beak = lambda k, y: [(x * k, y, 1.268 + (z - 1.268) * k) for x, z in ((-.016, 1.296), (.016, 1.296), (.026, 1.274), (.014, 1.246), (0, 1.232), (-.014, 1.246), (-.026, 1.274))]; done(loft([beak(1.0, -.128), beak(1.0, -.150), beak(.80, -.161), beak(.45, -.166)]), 'mask_valve', None, '4c5058', 'metal', .0016, 2, **d)
    for g_, s_ in ((1, 'l'), (-1, 'r')):
        a = np.array((g_ * .046, -.104, 1.292)); u = unit(np.array((g_ * .80, -.52, -.28))); done(turned([(0, .0200), (.55, .0215), (.62, .0235), (.86, .0235), (.94, .0215), (.94, .0165), (.86, .0155)], a, a + u * .036, 20), f'filter_{s_}', None, '2c2e34', 'metal', .0009, 1, **d); done(turned([(0, .0155), (1, .0135)], a + u * .028, a + u * .0335, 16), f'filter_core_{s_}', None, 'b3283f', 'metal', .0006, 1, **d)
        for i, (p, q, r) in enumerate((((.016, -.150, 1.334), (.038, -.128, 1.322), .0038), ((.018, -.150, 1.312), (.036, -.132, 1.304), .0032))): done(turned([(0, r), (1, r)], np.array(p) * (g_, 1, 1), np.array(q) * (g_, 1, 1), 8), f'rib{i}_{s_}', None, '868c95', 'metal', .0008, 1, **d)
mask()
for o in OLD.values(): o.hide_render = o.name not in ('Face', 'Hair', 'Neck'); o.hide_set(o.hide_render)
c_ = np.concatenate([points(o) for o, _ in PARTS if o['of'] in ('collar', 'lapel_l')]); c_ = c_[c_[:, 2] > 1.07]; DRAPE['w'] = w_on(c_); DRAPE['tree'] = KDTree(len(c_)); [DRAPE['tree'].insert(V(q), i) for i, q in enumerate(c_)]; DRAPE['tree'].balance()      # before any leather goes
bare_under_collar()
import collections; tally = collections.Counter()
for o, _ in PARTS: tally[o['of']] += len(o.data.vertices)
print('LOOK heaviest', tally.most_common(14)); print('LOOK pieces', len(PARTS), 'points', sum(len(o.data.vertices) for o, _ in PARTS))
