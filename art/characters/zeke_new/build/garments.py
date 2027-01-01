"""The tailor's tools for Zeke on the finished body (shape.py). Metres; x is his left, y points backward, z up.
Form is the part that matters: it feels all around a body, a leg or an arm, so that cloth is cut to what is really there."""
import sys, os
sys.path.insert(0, os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__)))).replace('\\', '/') + '/yuna/build'); sys.modules.pop('shapes', None)
import shapes; from shapes import *
from mathutils.kdtree import KDTree
STEEL = 'b4b2ac'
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
class Form:
    """What lies under the cloth. mid: a function from places along a limb to points on its middle line; front, side: directions there; along: the places.
    hull: how far cloth bridges hollows instead of sinking into them (0 to 1). soft: how often the result is smoothed."""
    def __init__(s, tree, mid, front, side, along, n=144, reach=.30, hull=.6, soft=2, limit=None):
        s.mid, s.f, s.s, s.t, s.n = mid, np.array(front, float), np.array(side, float), np.array(along, float), n; A = np.arange(n) * 2 * math.pi / n; D = np.cos(A)[:, None] * s.f + np.sin(A)[:, None] * s.s; R = np.full((len(along), n), np.nan)
        for i, c in enumerate(mid(s.t)):
            far = np.full(n, reach) if limit is None else limit(c, D, reach)
            for j in range(n):
                h = tree.ray_cast(V(c + D[j] * far[j]), V(-D[j]), float(far[j]))
                if h[0]: R[i, j] = far[j] - h[3]
                elif limit is not None and far[j] < reach - 1e-6: R[i, j] = far[j]
            ok = np.isfinite(R[i])
            if ok.sum() > 8: k = np.nonzero(ok)[0]; R[i] = np.interp(np.arange(n), np.r_[k - n, k, k + n], np.tile(R[i, ok], 3))
            else: R[i] = np.nan
        rows = np.nonzero(np.isfinite(R).all(1))[0]
        for i in range(len(R)):
            if i not in rows: R[i] = R[rows[np.argmin(abs(rows - i))]]
        S_ = R.copy()
        for k in (24, 16, 11, 8, 6, 4, 3, 2, 1, 2, 4, 8, 1): a, b = np.roll(S_, k, 1), np.roll(S_, -k, 1); S_ = np.maximum(S_, a * b * math.sin(2 * k * A[1]) / np.maximum((a + b) * math.sin(k * A[1]), 1e-9))
        s.R = R + (S_ - R) * hull; s.smooth(soft)
    def smooth(s, times, up=True):
        for _ in range(times):
            s.R = s.R * .5 + (np.roll(s.R, 1, 1) + np.roll(s.R, -1, 1)) * .25
            if up: e = np.pad(s.R, ((1, 1), (0, 0)), 'edge'); s.R = s.R * .5 + (e[:-2] + e[2:]) * .25
        return s
    def r(s, a, t):
        a, t = np.broadcast_arrays(np.asarray(a, float), np.asarray(t, float)); u = (a / (2 * math.pi) % 1) * s.n; j = np.floor(u).astype(int) % s.n; fu = u - np.floor(u); q = np.clip(np.interp(t, s.t, np.arange(len(s.t))), 0, len(s.t) - 1.0001); i = q.astype(int); fv = q - i; k = (j + 1) % s.n
        return (s.R[i, j] * (1 - fu) + s.R[i, k] * fu) * (1 - fv) + (s.R[i + 1, j] * (1 - fu) + s.R[i + 1, k] * fu) * fv
    def at(s, a, t, out=0.):
        a, t = np.broadcast_arrays(np.asarray(a, float), np.asarray(t, float)); d = np.cos(a)[..., None] * s.f + np.sin(a)[..., None] * s.s; return s.mid(t.ravel()).reshape(*t.shape, 3) + d * (s.r(a, t) + out)[..., None]
    def fall(s, a, top, L, out=0.):      # from a height, so far down along the surface itself: for collars, which lie on sloping shoulders
        zs = np.linspace(0, .13, 131); P = np.stack([s.at(a, top - q, out) for q in zs]); d = np.r_[np.zeros((1, len(a))), np.cumsum(np.linalg.norm(np.diff(P, axis=0), axis=2), 0)]
        return np.array([[np.interp(L[j], d[:, j], P[:, j, k]) for k in range(3)] for j in range(len(a))])
