"""Cuts the clothes of a character who already has a build folder anew for one of the finished bodies, and gives that body their head.
The approved outfit is built as it always is (their own shape.py). Then every piece is moved by what was measured: how far the old figure and the
new body each lie from the middle line, all around a trunk, a leg and an arm. So each garment keeps its design and its own room above the skin.
Skin that shows (throat, belly, hands) is the new body's own. Used by art/characters/jericho/build/shape.py (his first outfit is in first/ beside it) and the others like it.
Metres; x is the character's left, y points backward, z up, soles at 0."""
import sys, os, math
ART = os.path.dirname(os.path.dirname(os.path.abspath(__file__))).replace('\\', '/'); sys.path.insert(0, ART + '/zeke/build')
for k in ('garments', 'shapes'): sys.modules.pop(k, None)
import garments; from garments import Form
import bpy, bmesh, numpy as np
from mathutils import Vector as V, Matrix
from mathutils.kdtree import KDTree
from mathutils.bvhtree import BVHTree
unit = lambda a: a / np.maximum(np.linalg.norm(a, axis=-1, keepdims=True), 1e-9); lerp = lambda a, b, t: a + (b - a) * t
def step(a, b, x): q = np.clip((np.asarray(x, float) - a) / (b - a), 0, 1); return q * q * (3 - 2 * q)
ARM = ('upperarm', 'lowerarm', 'hand', 'index', 'middle', 'ring', 'pinky', 'thumb'); N = 144; TH = np.arange(N) * 2 * math.pi / N

def rays(x, y, cx, cy):      # a closed outline as distances from a point inside it. 0 is front, 90 the left
    a = np.arctan2(x - cx, -(y - cy)) % (2 * math.pi); r = np.hypot(x - cx, y - cy); k = np.argsort(a); a, r = a[k], r[k]; return np.interp(TH, np.r_[a - 2 * math.pi, a, a + 2 * math.pi], np.tile(r, 3))
def blur(R, across, along):
    for _ in range(across): R = R * .5 + (np.roll(R, 1, 1) + np.roll(R, -1, 1)) * .25
    for _ in range(along): e = np.pad(R, ((1, 1), (0, 0)), 'edge'); R = R * .5 + (e[:-2] + e[2:]) * .25
    return R
def hull(R):
    R = R.copy()
    for k in (24, 16, 11, 8, 6, 4, 3, 2, 1, 2, 4, 8, 1): a, b = np.roll(R, k, 1), np.roll(R, -k, 1); R = np.maximum(R, a * b * math.sin(2 * k * TH[1]) / np.maximum((a + b) * math.sin(k * TH[1]), 1e-9))
    return R
def look(R, zs, a, z):      # a table of distances, read at any angle and height
    u = (a / (2 * math.pi) % 1) * N; j = np.floor(u).astype(int) % N; fu = u - np.floor(u); q = np.clip(np.interp(z, zs, np.arange(len(zs))), 0, len(zs) - 1.0001); i = q.astype(int); fv = q - i; k = (j + 1) % N
    return (R[i, j] * (1 - fu) + R[i, k] * fu) * (1 - fv) + (R[i + 1, j] * (1 - fu) + R[i + 1, k] * fu) * fv

class Body:
    """A finished body from bases/work: its skin, skeleton, face and which bones each spot follows."""
    def __init__(s, name):
        with bpy.data.libraries.load(f'{ART}/bases/work/{name}.blend') as (a, b): b.objects = list(a.objects)
        for o in b.objects: bpy.context.scene.collection.objects.link(o)
        s.arm = next(o for o in b.objects if o.type == 'ARMATURE'); s.skin = next(o for o in b.objects if o.type == 'MESH' and o.name.startswith('Skin')); s.face = next(o for o in b.objects if o.type == 'MESH' and o.name.startswith('Face'))
        bpy.context.view_layer.update(); s.at = {q.name: np.array(q.head_local) for q in s.arm.data.bones}; n = len(s.skin.data.vertices); p = np.empty(n * 3); s.skin.data.vertices.foreach_get('co', p); s.P = p.reshape(-1, 3)
        gn = {g.index: g.name for g in s.skin.vertex_groups}; s.names = list(gn.values()); col = {g: k for k, g in enumerate(gn)}; s.W = np.zeros((n, len(gn)))
        for v in s.skin.data.vertices:
            for g in v.groups: s.W[v.index, col[g.group]] = g.weight
        s.W /= np.maximum(s.W.sum(1, keepdims=True), 1e-9); s.F = [tuple(f.vertices) for f in s.skin.data.polygons]; s.armful = s.W[:, [k for k, q in enumerate(s.names) if q.split('_')[0] in ARM]].sum(1)
        s.S0, s.S1, s.S2 = (s.at[q] for q in ('upperarm_l', 'lowerarm_l', 'hand_l')); m = s.P * (1, 1, 1); m[:, 0] = abs(m[:, 0]); s.out = (m - s.S0) @ unit(s.S2 - s.S0); s.on_arm = (s.out > .025) & (s.armful > .3); s.all = s.felt(np.ones(n, bool))
    def felt(s, keep): return BVHTree.FromPolygons([tuple(p) for p in s.P], [f for f in s.F if all(keep[i] for i in f)])
    def asks(s, keep, wide=.018, n=16):      # cloth asks the skin below it which bones to follow
        idx = np.nonzero(keep)[0]; kd = KDTree(len(idx)); [kd.insert(V(s.P[i]), k) for k, i in enumerate(idx)]; kd.balance()
        def w(p):
            out = np.zeros((len(p), len(s.names)))
            for j, q in enumerate(p): f = kd.find_n(V(q), n); d = np.array([h[2] for h in f]); k = np.exp(-((d - d.min()) / wide) ** 2); out[j] = (s.W[idx[[h[1] for h in f]]] * k[:, None]).sum(0) / k.sum()
            return {s.names[i]: out[:, i] for i in np.nonzero(out.max(0) > .004)[0]}
        return w

class Limb:      # an arm: its bones as one line, and two directions across it
    def __init__(s, at): s.S0, s.S1, s.S2 = (at[q] for q in ('upperarm_l', 'lowerarm_l', 'hand_l')); s.U = unit(s.S2 - s.S0); s.L1, s.L2 = float((s.S1 - s.S0) @ s.U), float((s.S2 - s.S0) @ s.U); x = unit(np.cross(s.U, (0, 1., 0))); s.sx = x if x[2] > 0 else -x; y = np.cross(s.U, s.sx); s.sy = y if y[1] < 0 else -y
    def mid(s, t): return np.stack([np.interp(t, [-.3, 0, s.L1, s.L2, s.L2 + .3], [q[c] for q in (s.S0 - s.U * .3, s.S0, s.S1, s.S2, s.S2 + s.U * .3)]) for c in range(3)], -1)

class Refit:
    def __init__(s, old_at, body, fit):
        """fit: what only the character's own tables know. like: (share, size), how far the new figure goes back to the old one's fullness; close: how much of a jacket's air is left. trunk(z) and leg(z): the old outline at a height as x, y; coat(z): the outer garment's; sleeve(t): the old sleeve across (up, forward);
        marks: old heights of crotch, belt, chest (or None), shoulder top, chin; new: the same on the body where they cannot be measured; room: how far sleeves keep off the arm."""
        s.o, s.b, s.fit = old_at, body, fit; A, B = old_at, body.at; s.A0, s.A1 = Limb(A), Limb(B); m, nw = fit['marks'], fit['new']
        top = body.all.ray_cast(V((B['upperarm_l'][0], B['upperarm_l'][1], 2.)), V((0, 0, -1)))[0].z; c = [(0, 0), (.055, .055), (A['foot_l'][2], B['foot_l'][2]), (A['calf_l'][2], B['calf_l'][2]), (m['crotch'], nw['crotch']), (m['belt'], nw['belt'])] + ([(m['chest'], nw['chest'])] if m.get('chest') else []) + [(A['upperarm_l'][2], B['upperarm_l'][2])]
        s.mid_z, s.side_z = np.array(c + [(m['chin'], nw['chin']), (m['chin'] + 1, nw['chin'] + 1)]), np.array(c + [(m['top'], top + .004), (m['top'] + 1, top + 1.004)]); s.mid_o, s.side_o = [np.array([(0, nw['hem'] - m['hem'] * (q := (nw['belt'] - nw['hem']) / (m['belt'] - m['hem'])))] + [(m['hem'], nw['hem'])] + [tuple(k) for k in L if k[0] >= m['belt'] - 1e-6 and k[0] != m.get('chest')]) for L in (s.mid_z, s.side_z)]      # what hangs free takes no notice of crotch, knees and the exact height of the chest
        s.zS, s.zA, s.zC = A['upperarm_l'][2], A['upperarm_l'][2] - .10, m['crotch']; print('LOOK shoulder top', round(top, 3), 'joint', B['upperarm_l'].round(3))
        # the trunk, old and new
        s.Z = np.arange(m['crotch'] - .02, m['neck'] + .03, .005); yo = np.array([(q := fit['trunk'](z))[1].min() for z in s.Z]); mids, Ro, Rc = [], [], []
        for z in s.Z:
            x, y = fit['trunk'](z); a = np.abs(x) < .03; cy = fit['mid'](z); mids.append(cy); Ro.append(rays(x, y, 0, cy)); xc, yc = fit['coat'](z); Rc.append(rays(xc, yc, 0, cy))
        s.mid0 = np.array(mids); Ro, Rc = np.array(Ro), np.array(Rc); nz = s.M(s.Z, 0 * s.Z); trunk = body.felt(~body.on_arm); back = []
        for z, c0, r in zip(nz, s.mid0, Ro): h = trunk.ray_cast(V((0.02, .5, z)), V((0, -1, 0))); back.append((h[0].y if h[0] else np.nan) - r[N // 2])
        back = np.array(back); k = np.isfinite(back); back = np.interp(nz, nz[k], back[k])
        for _ in range(30): e = np.pad(back, 1, 'edge'); back = (e[:-2] + e[1:-1] * 2 + e[2:]) / 4
        s.mid1 = back; line = lambda z: np.stack([0 * z, np.interp(z, nz, back), z], -1); Rn = Form(trunk, line, (0, -1, 0), (1, 0, 0), nz, n=N, hull=0, soft=1).R; no = s.M(s.Z, 0 * s.Z, True); Rw = Form(trunk, line, (0, -1, 0), (1, 0, 0), no, n=N, hull=0, soft=1).R; s.mid2 = np.interp(no, nz, back); like, size = fit.get('like', (0, 1)); far = (like * (1 - step(s.zA - .02, s.zS - .04, s.Z)))[:, None]
        if like: Rn, Rw = [lerp(q, blur(Ro, 2, 2) * size, far) for q in (Rn, Rw)]      # part of the way back to the character's own figure, fuller or slimmer
        a2 = np.sin(TH) ** 2; zz = s.Z[:, None]; up = step(s.zA, s.zS - .01, zz); nk = step(s.zS + .035, m['neck'], zz); shift = (B['upperarm_l'][0] - A['upperarm_l'][0]) * fit.get('follow', 1.)
        raw = Rn + fit['ease'] - Ro; neck = (Rn - Ro)[-1:].mean(); raw = np.where(zz > s.zS - .02, np.minimum(raw, .012), raw); s.inner = blur(raw, *fit.get('soft', (1, 2)))
        if 'cloth' in fit:      # a tight top: it bridges the hollow of the chest where skin does not
            tree, room = fit['cloth']; Rt = Ro + room      # the old top as it really lay, felt from outside
            for i, (z, c) in enumerate(zip(s.Z, mids)):
                for j, a in enumerate(TH):
                    d = np.array((math.sin(a), -math.cos(a), 0)); h = tree.ray_cast(V(np.array((0, c, z)) + d * .4), V(-d), .4)
                    if h[0] and .4 - h[3] > .03: Rt[i, j] = .4 - h[3]
            bust = step(m['chest'] - .09, m['chest'] - .05, zz) * (1 - step(s.zS - .05, s.zS, zz)); s.inner = lerp(s.inner, blur(Rn, 1, 1) + fit['ease'] - Ro, bust)      # two chests of different form: the old one is taken away exactly, or its shape stays as dents
            new = blur(np.maximum(blur(lerp(Rn, hull(Rn), .7), 6, 5), Rn), 3, 2) + fit['ease'] + room; s.cloth = blur(lerp(s.inner, new - Rt, bust), 2, 2)
        s.Ro, s.Rc = Ro, Rc
        wide = blur(hull(Rw), 3, 5) - blur(hull(Ro), 3, 5); least = hull(Rw) + fit['least'] - Rc
        if 'close' in fit: wide = blur(np.maximum(hull(Rw) + np.maximum(Rc - hull(Ro), 0) * fit['close'], hull(Rw) + fit['least']) - Rc, 3, 5)      # a jacket nearer to the body: this share of the air it had
        else: wide = np.where(wide > 0, np.maximum(wide * fit.get('grow', .6), np.minimum(least, wide)), wide * fit.get('shrink', .4))
        side = wide * (1 - a2) + shift * a2; side = np.maximum(side, np.where(zz < s.zS - .03, least, -9)); out = wide * (1 - up) + side * up; out = out * (1 - nk) + neck * nk
        low = int(np.searchsorted(s.Z, fit['hang'])); s.mid2[:low] = s.mid2[low] + s.mid0[:low] - s.mid0[low]; c, high = np.cos(TH)[None], int(np.searchsorted(s.Z, s.zS - .04)); whole = Rc + out - s.mid2[:, None] * c; Bb = whole[low:high].copy()      # from the chest to the hips it hangs over the hollow of the back and the waist instead of following it
        for k in (30, 24, 18, 12, 8, 5, 3, 2, 1, 2, 4, 8, 1):
            if 2 * k < len(Bb): Bb[k:-k] = np.maximum(Bb[k:-k], (Bb[:-2 * k] + Bb[2 * k:]) / 2)
        out[low:high] += (Bb - whole[low:high]) * fit.get('bridge', .7); out[:low] = out[low]
        if 'straight' in fit:      # a man's coat: front and sides keep the line it had from the waist up, plus this much, and are never pushed out. Beside the armpit the rays meet the start of the arm, which is no chest: that made a swelling like breasts
            need = np.where(zz < s.zS - .12, blur(Rw, 2, 3) + .012, -9); cap = np.maximum(Rc + fit['straight'] + shift * a2 * up, need); off_ = np.minimum(TH, 2 * math.pi - TH)[None]; mine = step(.75, 1.25, off_) * (1 - step(1.75, 2.3, off_)) * step(fit['hang'], fit['hang'] + .12, zz) * (1 - step(s.zS - .02, s.zS + .02, zz))
            out = lerp(out, np.minimum(out, cap - Rc), mine); ribs = (s.zA + fit['hang']) / 2 + .02; out = np.maximum(out - .013 * np.exp(-((zz - ribs) / .085) ** 2) * (1 - step(.9, 1.4, off_)), np.minimum(out, Ro + s.inner + .010 - Rc)); s.inner = lerp(s.inner, np.minimum(s.inner, Rc + blur(out, 4, 8) - .010 - Ro), mine)
        s.outer = blur(out, 4, 8)
        if 'close' in fit:      # its hem still has to clear the trousers where it ends up
            worn = hull(blur(Ro + s.inner, 2, 2)); under = np.stack([np.interp(no, nz, worn[:, j]) for j in range(N)], 1) + (s.mid2 - np.interp(no, nz, back))[:, None] * c + fit['hem_room'] - Rc; lack = blur(np.maximum(under - s.outer, 0)[zz[:, 0] < fit['hang']].max(0)[None], 6, 0); s.outer = s.outer + lack * (1 - step(fit['hang'] - .04, fit['hang'] + .26, zz))      # all of the lower jacket goes out a little, so it hangs straight and no corner flicks up
        # a leg
        pl = body.P[(body.P[:, 0] > 0) & (body.armful < .1)]; lz = np.arange(B['foot_l'][2], nw['crotch'] - .01, .01); cen = []
        for z in lz: q = pl[abs(pl[:, 2] - z) < .03]; cen.append(((q[:, 0].min() + q[:, 0].max()) / 2, (q[:, 1].min() + q[:, 1].max()) / 2) if len(q) > 5 else (np.nan, np.nan))
        cen = np.array(cen); k = np.isfinite(cen[:, 0]); cen = np.stack([np.interp(lz, lz[k], cen[k, c]) for c in (0, 1)], 1); f = B['foot_l']; cen = np.where(lz[:, None] < f[2] + .06, f[:2] + (0, -.004), cen)
        for _ in range(25): e = np.pad(cen, ((1, 1), (0, 0)), 'edge'); cen = (e[:-2] + 2 * e[1:-1] + e[2:]) / 4
        s.axis1 = lambda z: np.stack([np.interp(z, lz, cen[:, 0]), np.interp(z, lz, cen[:, 1]), z], -1); s.LZ = np.arange(fit['cuff'], m['crotch'] + .05, .006); ax = np.array([((x.min() + x.max()) / 2, (y.min() + y.max()) / 2) for x, y in map(fit['leg'], s.LZ)]); ft = A['foot_l']
        zo = np.r_[0, ft[2] + .03, s.LZ]; xo = np.r_[ft[0], ft[0], ax[:, 0]]; yo = np.r_[ft[1], ft[1], ax[:, 1]]; s.axis0 = lambda z: np.stack([np.interp(z, zo, xo), np.interp(z, zo, yo), z], -1)
        Lo = np.array([rays(*fit['leg'](z), *c) for z, c in zip(s.LZ, ax)]); half = lambda c, D, reach: np.where(D[:, 0] < -1e-4, np.minimum(reach, (c[0] - .0004) / np.maximum(-D[:, 0], 1e-4)), reach); leg = body.felt((body.P[:, 0] > -.0005) & (body.armful < .1)); nl = s.M(s.LZ, 0 * s.LZ); G = Form(leg, s.axis1, (0, -1, 0), (1, 0, 0), nl, n=N, hull=.5, soft=2, limit=half, reach=.24)
        if like: G.R = np.maximum(G.R, np.minimum(lerp(G.R, Lo * size, fit.get('leg_like', like)), np.where(np.sin(TH) < -1e-4, (s.axis1(nl)[:, :1] - .0004) / np.maximum(-np.sin(TH), 1e-4), 9)))
        s.Dleg = blur(G.R + np.interp(s.LZ, [fit['cuff'], A['calf_l'][2], m['crotch']], fit['leg_ease'])[:, None] - Lo, 2, 3); yaw = lambda q: math.atan2(q['ball_l'][0] - q['foot_l'][0], -(q['ball_l'][1] - q['foot_l'][1])); s.yaw = yaw(B) - yaw(A); ln = lambda q: np.linalg.norm((q['ball_l'] - q['foot_l'])[:2]); s.foot = float(np.clip(ln(B) / ln(A), .97, fit.get('foot', 1.06)))
        # an arm
        s.T = np.arange(.0, s.A0.L2 + .05, .006); So = np.array([(lambda u, w: rays(w, -u, 0, 0))(*fit['sleeve'](t)) for t in s.T]); arm = body.felt((body.P[:, 0] > 0) & (body.armful > .2)); tn = s.along(s.T); E = Form(arm, s.A1.mid, s.A1.sx, s.A1.sy, np.maximum(tn, .05), n=N, hull=1., soft=4, reach=.16); s.Darm = blur(np.maximum(E.R + fit['room'], So * fit['keep']) - So, 4, 6); s.bare_arm = E
        print('LOOK trunk', round(float(s.outer.min()), 3), round(float(s.outer.max()), 3), 'leg', round(float(s.Dleg.min()), 3), round(float(s.Dleg.max()), 3), 'arm', round(float(s.Darm.min()), 3), round(float(s.Darm.max()), 3), 'foot', round(s.foot, 2), 'turned', round(math.degrees(s.yaw)))
        s.g = s.grid(s.arm_part); s.g2 = s.grid(lambda p: s.arm_part(p, .035, .095))      # the second for a loose body of a jacket, whose side keeps clear of the arm
    def M(s, z, x, free=False): k = step(.06, .15, np.abs(x)); a, b = (s.mid_o, s.side_o) if free else (s.mid_z, s.side_z); return np.interp(z, *a.T) * (1 - k) + np.interp(z, *b.T) * k
    def back(s, z): return np.interp(z, s.mid_z[:, 1], s.mid_z[:, 0])      # from a height on the new body to the old one
    def along(s, t): return np.where(t < 0, t, np.interp(t, [0, s.A0.L1, s.A0.L2, s.A0.L2 + 1], [0, s.A1.L1, s.A1.L2, s.A1.L2 + 1]))
    def on_trunk(s, p, D):
        free = D is s.outer; c0, c1 = np.interp(p[:, 2], s.Z, s.mid0), np.interp(p[:, 2], s.Z, s.mid2 if free else s.mid1); dx, dy = p[:, 0], p[:, 1] - c0; r = np.hypot(dx, dy); a = np.arctan2(dx, -dy); d = look(D, s.Z, a, p[:, 2]) * step(0, .05, r); r2 = r + d; return np.stack([np.sin(a) * r2, c1 - np.cos(a) * r2, s.M(p[:, 2], p[:, 0], free) - (s.fit.get('drop', 0) * step(s.zS + .01, s.fit['marks']['neck'], p[:, 2]) if free else 0)], 1)
    def on_arm(s, p):
        A, B = s.A0, s.A1; t = (p - A.S0) @ A.U; q = p - A.mid(t); u, w = q @ A.sx, q @ A.sy; r = np.hypot(u, w); a = np.arctan2(w, u); r2 = r + look(s.Darm, s.T, a, t) * step(0, .03, r); return B.mid(s.along(t)) + B.sx * (np.cos(a) * r2)[:, None] + B.sy * (np.sin(a) * r2)[:, None]
    def on_leg(s, p, boot=False):      # p: the left leg
        z = p[:, 2]; q = p - s.axis0(z); r = np.hypot(q[:, 0], q[:, 1]); a = np.arctan2(q[:, 0], -q[:, 1]); cuff = s.fit['cuff']; d = look(s.Dleg, s.LZ, a, np.maximum(z, s.fit['hold'])) * (step(.08, .20, z) if boot else 1); low = 1 - step(.12, .20, z); r2 = r * (1 + (s.foot - 1) * low) + d * step(0, .03, r); k = 1. if boot else 1 - step(cuff + .05, cuff + .25, z); a2 = a + s.yaw * k; z2 = s.M(z, 0 * z); c = s.axis1(z2); out = np.stack([c[:, 0] + np.sin(a2) * r2, c[:, 1] - np.cos(a2) * r2, z2], 1)
        if not boot: out[:, 0] = np.maximum(out[:, 0], np.minimum(p[:, 0], .0025))
        return out
    def arm_part(s, p, near=.085, far=.128):      # how much a place belongs to the arm
        t = (p - s.A0.S0) @ s.A0.U; off = np.linalg.norm(p - s.A0.mid(np.maximum(t, 0)), axis=1); return step(-.05, .06, t) * (1 - step(near, far, off))
    def grid(s, arm, cell=.01):      # outside the body everything moves by one smooth field, so coat, sleeve, plate and scarf never part
        lo, hi = np.array((0, -.32, .50)), np.array((.72, .40, 1.72)); n = np.ceil((hi - lo) / cell).astype(int) + 1; I = np.stack(np.meshgrid(*[np.arange(k) for k in n], indexing='ij'), -1).reshape(-1, 3); p = lo + I * cell; a = arm(p)[:, None]; d = (s.on_trunk(p, s.outer) * (1 - a) + s.on_arm(p) * a - p).reshape(*n, 3); soft = d.copy()
        for _ in range(14):
            for c in range(3): e = np.pad(soft, [(1, 1) if k == c else (0, 0) for k in range(4)], 'edge'); sl = lambda q: tuple(slice(*q) if k == c else slice(None) for k in range(4)); soft = soft * .5 + (e[sl((0, -2))] + e[sl((2, None))]) * .25
        near = np.exp(-(np.linalg.norm(p - s.A0.S0 - (.0, 0, -.02), axis=1) / .13) ** 4).reshape(*n, 1); d = d * (1 - near) + soft * near; d[0, ..., 0] = 0; return lo, cell, n, d
    def outside(s, p, g):      # p with x above 0
        lo, cell, n, d = g; q = np.clip((p - lo) / cell, 0, np.array(n) - 1.001); i = q.astype(int); f = q - i; out = np.zeros_like(p)
        for a in (0, 1):
            for b in (0, 1):
                for c in (0, 1): out += d[i[:, 0] + a, i[:, 1] + b, i[:, 2] + c] * ((f[:, 0] if a else 1 - f[:, 0]) * (f[:, 1] if b else 1 - f[:, 1]) * (f[:, 2] if c else 1 - f[:, 2]))[:, None]
        return p + out
    def move(s, p, how):
        g = np.where(p[:, 0] < 0, -1., 1.)[:, None] * (1, 0, 0) + (0, 1, 1); q = p * g
        if how in ('outer', 'body'): r = s.outside(q, s.g if how == 'outer' else s.g2)
        elif how in ('inner', 'cloth'): r = s.on_trunk(q, s.inner if how == 'inner' else s.cloth)
        elif how == 'boot': r = s.on_leg(q, True)
        else: b = step(*s.fit['split'], q[:, 2])[:, None]; r = s.on_leg(q) * (1 - b) + s.on_trunk(q, s.inner) * b; r[:, 0] = np.where((q[:, 0] < 6e-4) & (q[:, 2] > s.fit['split'][0]), 0, r[:, 0])
        return r * g
def rigid(a, b, level=False):      # the turn and shift that come nearest to moving a onto b
    ca, cb = a.mean(0), b.mean(0)
    if level: a, b = (ca + (a - ca) * (1, 1, 0), cb + (b - cb) * (1, 1, 0))      # only turned like a door
    u, _, v = np.linalg.svd((a - ca).T @ (b - cb)); d = np.sign(np.linalg.det(v.T @ u.T)); R = v.T @ np.diag((1, 1, d)) @ u.T; R = R if not level else np.array(((R[0, 0], R[0, 1], 0), (R[1, 0], R[1, 1], 0), (0, 0, 1))); return lambda p: (p - ca) @ R.T + cb

# ---- putting the pieces over
def xyz(o): p = np.empty(len(o.data.vertices) * 3); o.data.vertices.foreach_get('co', p); return p.reshape(-1, 3)
def place(o, p): o.data.vertices.foreach_set('co', np.asarray(p, float).ravel()); o.data.update()
def remember(o, p): a = o.data.attributes.get('was') or o.data.attributes.new('was', 'FLOAT_VECTOR', 'POINT'); a.data.foreach_set('vector', np.asarray(p, np.float32).ravel())      # where each point was on the old figure: paint and weights still ask that
def dress(parts, R, how, head, weights=None):
    """Moves every piece. how(name) says the way: inner (skin, shirt), cloth (a tight top), trousers, boot, outer, body (the body of a jacket), head, or (way, group) for stiff things that only turn and shift."""
    stiff = {}; R.stiff = {}; weights = weights or {}
    for k, (o, w) in enumerate(parts):
        n = o['of']; p = xyz(o); h = how(n); q = head(p) if h == 'head' else None if isinstance(h, tuple) else R.move(p, h)
        if q is None: stiff.setdefault((h, h[1][0] != '=' and p[:, 0].mean() > 0), []).append((o, p))
        else: remember(o, p); place(o, q)
        new = weights.get(n)
        if new: parts[k] = (o, (lambda p, w=new: w(p))); o['bone'] = ''; continue
        if w: parts[k] = (o, (lambda q, w=w, p=p: w(p)))
    for (h, _), L in stiff.items():
        a = np.concatenate([p for _, p in L]); f = rigid(a, R.move(a, h[0]), h[0] in ('inner', 'outer')); R.stiff[h[1]] = f
        for o, p in L: remember(o, p); place(o, f(p))
    for o, _ in parts:
        if o.data.has_custom_normals: o.data.attributes.remove(o.data.attributes['custom_normal']); garments.use(o, 'WEIGHTED_NORMAL', keep_sharp=True, weight=80)
def carry_bones(old, body, test, move):      # coat, scarf and hair bones go along. move: points to points
    L = [(b.name, b.parent.name, np.array(b.head_local), np.array(b.tail_local)) for b in old.data.bones if test(b.name)]; arm = body.arm; bpy.context.view_layer.objects.active = arm; arm.hide_set(False); arm.select_set(True); bpy.ops.object.mode_set(mode='EDIT'); eb = arm.data.edit_bones
    for n, _, a, b in L: e = eb.new(n); e.head, e.tail = V(move(n, a[None])[0]), V(move(n, b[None])[0])
    for n, up, _, _ in L: eb[n].parent = eb[up]
    bpy.ops.object.mode_set(mode='OBJECT'); print('LOOK bones moved along', len(L))
def onto(o, arm):      # an old mesh follows the new skeleton
    o.parent = arm; [o.modifiers.remove(m) for m in list(o.modifiers)]; m = o.modifiers.new('Armature', 'ARMATURE'); m.object = arm; m.show_viewport = m.show_render = False; lost = [g.name for g in o.vertex_groups if g.name not in arm.data.bones]
    for n in lost: o.vertex_groups.remove(o.vertex_groups[n])      # the older coat's bones, which nothing on a head follows
def move_mesh(o, f):      # with all its expressions
    k = o.data.shape_keys
    if k:
        for b in k.key_blocks: p = np.empty(len(b.data) * 3); b.data.foreach_get('co', p); b.data.foreach_set('co', np.asarray(f(p.reshape(-1, 3)), float).ravel())
    place(o, f(xyz(o)))
    if o.data.has_custom_normals: pass      # only moved and made larger, so its normals still hold
def bare(body, name, test, colour, done, levels=1, push=0., both=False, wide=.006, n=5):      # a piece of the body's own skin, smoother
    o = body.skin.copy(); o.data = body.skin.data.copy(); bpy.context.scene.collection.objects.link(o); o.modifiers.clear(); o.vertex_groups.clear(); o.parent = None; c = np.array([p.center[:] for p in o.data.polygons]); keep = test(c); b = bmesh.new(); b.from_mesh(o.data); b.faces.ensure_lookup_table(); bmesh.ops.delete(b, geom=[f for f, k in zip(b.faces, keep) if not k], context='FACES')
    for v in b.verts: v.co -= v.normal * push
    b.to_mesh(o.data); b.free(); o.data.materials.clear(); o.data.materials.append(bpy.data.materials.get('flat') or bpy.data.materials.new('flat'))
    if levels: garments.use(o, 'SUBSURF', levels=levels, boundary_smooth='PRESERVE_CORNERS')
    for u in list(o.data.uv_layers): o.data.uv_layers.remove(u)
    for a in ('edge', 'was'):
        if a in o.data.attributes: o.data.attributes.remove(o.data.attributes[a])
    return done(o, name, None, colour, 'skin', None, both=both, weights=body.asks(body.P[:, 0] > -1 if not both else body.P[:, 0] > -.002, wide, n))
def no_body_under(keep):      # everything else of the body is taken away
    for o in keep: o.hide_render = True; o.hide_set(True)
def gloved(body, done, skin, leather, wanted=dict(index=.55, middle=.55, ring=.55, pinky=.55, thumb=.45)):
    """The body's own hands in gloves of thin leather, with bare fingertips. Gives the way the hand points."""
    at, S2, U = body.at, body.S2, unit(body.S2 - body.S1); Wt = body.asks((body.P[:, 0] > 0) & (body.armful > .5), .006, 5); made = []; bare(body, 'hand', lambda c: (c[:, 0] > .2) & ((c - S2) @ U > -.055), skin, lambda o, *a, **k: made.append(o) or o); o = made[0]; glove = o.copy(); glove.data = o.data.copy(); bpy.context.scene.collection.objects.link(glove); P = xyz(glove); w = Wt(P); d = np.full(len(P), -1.)
    for c, cut in wanted.items():      # how far along each finger: below 0 is under the glove
        a, e = at[f'{c}_02_l' if c == 'thumb' else f'{c}_01_l'], at[f'{c}_03_l' if c == 'thumb' else f'{c}_02_l']; mine = sum(w.get(f'{c}_0{i}_l', np.zeros(len(P))) for i in (1, 2, 3)) > .5; d = np.where(mine, ((P - a) @ (e - a)) / ((e - a) @ (e - a)) - cut, d)
    b = bmesh.new(); b.from_mesh(glove.data); b.verts.ensure_lookup_table(); out = {v for v in b.verts if d[v.index] > 0}; move = {}
    for v in out:      # the edge lies exactly where the glove ends, not on the nearest corner
        q = [v.co.lerp(e.other_vert(v).co, d[v.index] / (d[v.index] - d[e.other_vert(v).index])) for e in v.link_edges if e.other_vert(v) not in out]
        if q: move[v] = sum(q, V()) / len(q)
    bmesh.ops.delete(b, geom=[f for f in b.faces if all(v in out for v in f.verts)], context='FACES')
    for v, q in move.items():
        if v.is_valid: v.co = q
    for _ in range(3):
        rim = {v: [e.other_vert(v) for e in v.link_edges if e.is_boundary] for v in b.verts if v.is_boundary}
        for v, q in {v: v.co * .5 + (n[0].co + n[1].co) * .25 for v, n in rim.items() if len(n) == 2}.items(): v.co = q
    b.normal_update(); b.to_mesh(glove.data); b.free(); nor = np.array([v.normal for v in glove.data.vertices]); place(glove, xyz(glove) + nor * .0017); glove.data.materials.clear(); [glove.data.materials.append(bpy.data.materials.get(n) or bpy.data.materials.new(n)) for n in ('flat', 'edge')]; garments.use(glove, 'SOLIDIFY', thickness=.0012, offset=1, use_even_offset=False, material_offset=0, material_offset_rim=1)
    b = bmesh.new(); b.from_mesh(o.data); b.verts.ensure_lookup_table(); bmesh.ops.delete(b, geom=[f for f in b.faces if max(d[v.index] for v in f.verts) < -.75], context='FACES'); b.to_mesh(o.data); b.free(); done(o, 'fingers_l', None, skin, 'skin', None, weights=Wt); done(glove, 'glove_l', None, leather, 'leather', None, weights=Wt); return unit(at['middle_01_l'] - S2)
def hand_frame(at, side): h, m, i, p = (at[q + side] for q in ('hand', 'middle_01', 'index_01', 'pinky_01')); x = unit(m - h); z = unit(np.cross(x, p - i)); return h, np.stack([x, np.cross(z, x), z], 1)
def carry_gear(source, targets, move):      # stiff things in gear.glb. move(name, points) gives their new places
    before = set(bpy.data.objects); bpy.ops.import_scene.gltf(filepath=source); new = [o for o in bpy.data.objects if o not in before]; L = [o for o in new if o.type == 'MESH']
    for o in L: p = xyz(o); m = np.array(o.matrix_world); p = p @ m[:3, :3].T + m[:3, 3]; o.parent = None; o.matrix_world = Matrix(); place(o, move(o.name, p))
    bpy.ops.object.select_all(action='DESELECT'); [o.select_set(True) for o in L]; bpy.context.view_layer.objects.active = L[0]
    for t in targets: os.makedirs(os.path.dirname(t), exist_ok=True); bpy.ops.export_scene.gltf(filepath=t, use_selection=True, export_animations=False, export_image_format='NONE')
    for o in new: bpy.data.objects.remove(o)
