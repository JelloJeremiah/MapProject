# Puts the figure on the skeleton every animation uses, with bones for each finger and for swinging cloth or hair, and saves it for the game.
import sys, os; sys.path.append(os.path.dirname(os.path.abspath(__file__))); from common import *
from mathutils.kdtree import KDTree
UAL, OUT = ARGS[1:3]; C = settings(); JC = C['joints']
bpy.ops.wm.open_mainfile(filepath=W + '/light.blend'); s = bpy.context.scene; cloth = bpy.data.objects['part_Sculpt']; allz = points(cloth)[:, 2]; Z0 = float(allz.min())
S = C['height'] / float(allz.max() - Z0); YF = -JC['hip'][1]; HK = np.linalg.norm(np.subtract(JC['fingertip'], JC['wrist'])) / .097      # metres per unit, middle of the body, hand size
G = lambda p: Vector((p[0] * S, (p[1] + YF) * S, (p[2] - Z0) * S))      # figure space to metres
# ---- the shared skeleton, exactly as the animations know it
before = set(bpy.data.objects); bpy.ops.import_scene.gltf(filepath=UAL, bone_heuristic='BLENDER')
new = [o for o in bpy.data.objects if o not in before]; src = next(o for o in new if o.type == 'ARMATURE')
rest = {b.name: (src.matrix_world @ b.matrix_local) for b in src.data.bones}; parent = {b.name: b.parent.name if b.parent else None for b in src.data.bones}; order = [b.name for b in src.data.bones]
for o in new: bpy.data.objects.remove(o)
# ---- where his own joints are, in the sculpt
J = {'root': (0, -YF, Z0), **{b: JC[a] for a, b in dict(pelvis='pelvis', spine_01='spine_01', spine_02='spine_02', spine_03='spine_03', neck='neck_01', head='Head').items()}}
for d, g in (('l', 1), ('r', -1)):
    for a, b in dict(shoulder='upperarm', elbow='lowerarm', wrist='hand', hip='thigh', knee='calf', ankle='foot', ball='ball').items(): J[f'{b}_{d}'] = (JC[a][0] * g, *JC[a][1:])
    q = JC['shoulder']; J['clavicle_' + d] = (.012 * g, q[1] - .030, q[2] + .022)
# fingers: find each one in the mesh, and put three joints along it
me = cloth.data; P0 = np.array([v.co for v in me.vertices]); E0 = np.array([e.vertices for e in me.edges])
WR = np.array(JC['wrist'], float); TIP = np.array(JC['fingertip'], float); HU = TIP - WR; HU[1] = 0; HU /= np.linalg.norm(HU); HV = np.array((0, 1., 0)); HW = np.cross(HU, HV)
KNUCKLE = dict(index=.040, middle=.040, ring=.037, pinky=.030); BEND = (0, .42, .72); hands = {}
def in_hand(P, g): q = (P * (g, 1, 1) - WR) / HK; return np.stack([q @ HU, q @ HV, q @ HW], 1)      # hands are compared at one size
def finger_parts(P, E, g):
    # Slice the hand further and further along until four fingers stand apart. Fused or hidden fingers: None, and the hand moves as a mitt.
    q = in_hand(P, g); box = (np.abs(q[:, 1:]) < .055).all(1) & (q[:, 0] > .018) & (q[:, 0] < .125)
    for at in (.055, .060, .050, .065, .045, .070, .075):
        m = box & (q[:, 0] > at); lab = pieces(E, m); ids = sorted((k for k, n in zip(*np.unique(lab[m], return_counts=True)) if n > 5), key=lambda k: q[m & (lab == k), 1].mean())
        if len(ids) == 4: break
    else:      # fingers of different lengths may never stand apart all at once: gather their tips one slice at a time, then share out the points by lane
        lanes = []
        for at in (.080, .075, .070, .065, .060, .055):
            m = box & (q[:, 0] > at); lab = pieces(E, m); size = {k: q[m & (lab == k), 1] for k, n in zip(*np.unique(lab[m], return_counts=True)) if n > 3}
            lanes += [v.mean() for v in size.values() if np.ptp(v) < .024 and all(abs(v.mean() - l) > .009 for l in lanes)]
        if len(lanes) != 4: return q, None
        m = box & (q[:, 0] > .056); lab = np.abs(q[:, 1:2] - np.sort(lanes)).argmin(1); ids = range(4)
    out = {n: m & (lab == k) for n, k in zip(('index', 'middle', 'ring', 'pinky'), ids)}
    for at in (.036, .042, .030, .048):
        m = box & (q[:, 0] > at) & ~np.any(list(out.values()), 0); lab = pieces(E, m); k = [k for k, n in zip(*np.unique(lab[m], return_counts=True)) if n > 5 and (q[m & (lab == k), 2].mean() < -.016 or q[m & (lab == k), 1].mean() < -.024) and q[m & (lab == k), 0].max() < .085]
        if len(k) == 1: out['thumb'] = m & (lab == k[0]); return q, out
    return q, None
for d, g in (('l', 1), ('r', -1)):
    q, parts = finger_parts(P0, E0, g); print('LOOK fingers', d, 'separate' if parts else 'fused: this hand will move as a mitt'); hands[d] = {}
    if not parts: hands[d] = None; continue
    for n, m in parts.items():
        p = q[m]; t = p[:, 0]; tip = p[t > t.max() - min(.006, np.ptp(t) * .4)].mean(0); a = p[t < t.min() + min(.008, np.ptp(t) * .4)].mean(0); a = a if np.ptp(t) > .016 or n == 'thumb' else tip - (.02, 0, 0); u = (tip - a) / np.linalg.norm(tip - a)
        if n == 'thumb': a = np.array((.012, -.014, -.013)); tip = tip + u * .002; u = (tip - a) / np.linalg.norm(tip - a)
        else: a = a - u * (a[0] - KNUCKLE[n]) / u[0]; tip = tip + u * .002
        L = np.linalg.norm(tip - a); hands[d][n] = (a, u, L)
        for i, f in enumerate(BEND): v = (a + u * L * f) * HK; v = WR + v[0] * HU + v[1] * HV + v[2] * HW; J[f'{n}_0{i + 1}_{d}'] = (v[0] * g, v[1], v[2])
fit = {k: G(v) for k, v in J.items()}
aim = {'upperarm': 'lowerarm', 'lowerarm': 'hand', 'thigh': 'calf', 'calf': 'foot', 'foot': 'ball'}
B = {}
for n in order:
    r = rest[n]; b = n[:-2]; side = n[-2:]
    if b in aim:
        have = (rest[aim[b] + side].translation - r.translation).normalized(); want = (fit[aim[b] + side] - fit[n]).normalized(); q = have.rotation_difference(want).to_matrix()
    elif b == 'hand' and 'middle_01' + side in fit:        # match both where the fingers point and which way the palm faces
        def frame(at): x = (at['middle_01' + side] - at['hand' + side]).normalized(); z = x.cross(at['pinky_01' + side] - at['index_01' + side]).normalized(); return Matrix((x, z.cross(x), z)).transposed()
        q = frame(fit) @ frame({k: v.translation for k, v in rest.items()}).inverted()
    elif b.startswith(('index', 'middle', 'pinky', 'ring', 'thumb')) and b[-3:] in ('_01', '_02', '_03') and n in fit:
        q = turned[parent[n]]
        if b[-3:] != '_03': k = b[:-1] + str(int(b[-1]) + 1) + side; q = (q @ (rest[k].translation - r.translation)).rotation_difference(fit[k] - fit[n]).to_matrix() @ q
    elif parent[n] and b.startswith(('hand', 'ball', 'index', 'middle', 'pinky', 'ring', 'thumb')): q = turned[parent[n]]
    else: q = Matrix.Identity(3)
    if n == order[0]: turned = {}
    turned[n] = q
    if n in fit: at = fit[n]
    else:       # fingers and toe tips keep the shared layout, slightly smaller
        p = parent[n]; at = B[p].translation + q @ (r.translation - rest[p].translation) * .92
    B[n] = Matrix.Translation(at) @ (q @ r.to_3x3().normalized()).to_4x4()
# ---- extra bones: scarf tail and coat skirt
extra = {}; par = dict(parent)
def chain(name, pts, first):
    p = first
    for i in range(len(pts) - 1):
        a, b = G(pts[i]), G(pts[i + 1]); y = (b - a).normalized(); x = Vector((1, 0, 0)); z = x.cross(y).normalized(); x = y.cross(z); n = f'{name}_{i + 1}'
        extra[n] = Matrix.Translation(a) @ Matrix((x, y, z)).transposed().to_4x4(); par[n] = p; p = n
for t in C['tails']: chain(t['name'], t['points'], t['bone'])
SK = [18, 52, 100, 152, 208, 260, 308, 342]      # degrees round the waist from the front
skirt = C['skirt']; Pc = points(cloth); hy = JC['hip'][1]; legs_wide, legs_deep = (skirt or {}).get('legs_half_width', [JC['hip'][0] + .056, JC['hip'][0] + .066]), (skirt or {}).get('legs_half_depth', [.066, .070])
def in_legs(x, y, z):      # True for what is inside a coat or skirt
    t = smooth_step(skirt['top_z'], skirt['hem_z'], z); return (np.abs(x) / (legs_wide[0] * (1 - t) + legs_wide[1] * t)) ** 3 + (np.abs(y - hy) / (legs_deep[0] * (1 - t) + legs_deep[1] * t)) ** 3 < 1
if skirt:
    top, hem = skirt['top_z'], skirt['hem_z']; size = []
    for z in (top - .01, hem + .035):
        m = (np.abs(Pc[:, 2] - z) < .012) & (np.abs(Pc[:, 0]) < JC['wrist'][0] * .8) & ~in_legs(*Pc.T)
        for t in C['tails']: m &= np.min([np.linalg.norm(Pc - p, axis=1) for p in np.array(t['points'])], 0) > .04
        q = Pc[m]; size.append((np.percentile(np.abs(q[:, 0]), 96), np.percentile(np.abs(q[:, 1] - hy), 90)) if len(q) > 20 else (legs_wide[0] + .02, legs_deep[0] + .02))
    def ring(a, f): r = np.array(size[0]) * (1 - f) + np.array(size[1]) * f; q = math.radians(a); return (math.sin(q) * r[0], hy - math.cos(q) * r[1], top + (hem + .015 - top) * f)
    for i, a in enumerate(SK): chain(f'coat{i}', [ring(a, 0), ring(a, .46), ring(a, 1)], 'pelvis')
    print('LOOK skirt', np.round(size, 3).tolist())
B.update(extra); order += list(extra)
arm = bpy.data.objects.new('Armature', bpy.data.armatures.new('Armature')); s.collection.objects.link(arm); bpy.context.view_layer.objects.active = arm; bpy.ops.object.mode_set(mode='EDIT')
for n in order:
    e = arm.data.edit_bones.new(n); e.length = .06; e.matrix = B[n]
    if par.get(n): e.parent = arm.data.edit_bones[par[n]]
bpy.ops.object.mode_set(mode='OBJECT')
# ---- who follows which bone
sm = smooth_step
px = pixels(bpy.data.images.load(W + '/paint.png'))
def part_legs(o):
    # Boots and trouser legs that touch come out of the sculptor as one lump: part them down the middle.
    import bmesh
    top_ = JC['hip'][2] - .085; bm = bmesh.new(); bm.from_mesh(o.data); tag = bm.verts.layers.int.new('limb'); side = {}
    for f in bm.faces:
        c = f.calc_center_median()
        if c.z < top_ and abs(c.x) < .05 and (not skirt or in_legs(c.x, c.y, c.z)): side[f] = 1 if c.x > 0 else -1
    seam = [e for e in bm.edges if len({side.get(f, 0) for f in e.link_faces} - {0}) == 2]; bmesh.ops.split_edges(bm, edges=seam)
    for f, g in side.items():
        for v in f.verts: v[tag] = g
    bm.to_mesh(o.data); bm.free(); o.data.update(); print('LOOK legs parted along', len(seam))
def find_tail(o, t, no):
    # A hanging scarf, cape, braid or ponytail: what lies near its line and (if given) has its color, plus trimming of other
    # colors that it surrounds. It is cut free from what it hangs against, so the two can move apart without stretching.
    import bmesh
    me = o.data; P = points(o); E = edges(o); L = np.array(t['points'], float); d = np.full(len(P), 9.)
    for a, b in zip(L[:-1], L[1:]): u = np.clip(((P - a) @ (b - a)) / ((b - a) @ (b - a)), 0, 1); d = np.minimum(d, np.linalg.norm(P - a - u[:, None] * (b - a), axis=1))
    zone = (d < t['radius']) & (P[:, 2] < L[0][2] + .02); m = zone.copy()
    if t.get('colour'): c = shade(point_colours(o, px))[:, :3]; m &= np.linalg.norm(c - shade(np.array(t['colour']) / 255)[:3], axis=1) < t.get('colour_reach', .075)
    core = m.copy()
    def grow(m, times):
        for _ in range(times): h = m[E]; m = m.copy(); m[E[h[:, 0], 1]] = True; m[E[h[:, 1], 0]] = True
        return m
    m = grow(m, 4); m = (~grow(~m, 4) | core) & zone; lab = pieces(E, m); ids, ct = np.unique(lab[m], return_counts=True); m &= lab == ids[ct.argmax()]
    hole = ~m & zone; lab = pieces(E, hole); ids, ct = np.unique(lab[hole], return_counts=True); m |= hole & np.isin(lab, ids[ct < 150]); top = L[0][2]
    if t.get('leave') or t.get('leave_colours'):      # what it hangs against stays behind, even where the two were sculpted as one piece
        c = shade(point_colours(o, px))[:, :3]; off = lambda q: np.linalg.norm(c - shade(np.array(q) / 255)[:3], axis=1); stay = np.zeros(len(P), bool)
        for q in t.get('leave_colours', []): stay |= off(q) < off(t['colour'])
        for q in t.get('leave', []): stay |= (P[:, 0] > q[0]) & (P[:, 0] < q[1]) & (P[:, 1] > q[2]) & (P[:, 1] < q[3]) & (P[:, 2] > q[4]) & (P[:, 2] < q[5])
        m &= ~stay; lab = pieces(E, m); ids, ct = np.unique(lab[m], return_counts=True); m &= np.isin(lab, ids[ct > 60])
    bm = bmesh.new(); bm.from_mesh(me); bm.verts.ensure_lookup_table(); tag = bm.verts.layers.int.get('tail') or bm.verts.layers.int.new('tail')
    mine = {f for f in bm.faces if sum(m[v.index] for v in f.verts) * 2 > len(f.verts)}; seam = [e for e in bm.edges if len({f in mine for f in e.link_faces}) == 2 and (e.verts[0].co.z + e.verts[1].co.z) / 2 < top - .020]
    bmesh.ops.split_edges(bm, edges=seam)
    for f in mine:
        for v in f.verts: v[tag] = no
    bm.to_mesh(me); bm.free(); me.update(); g = np.empty(len(me.vertices), np.int32); me.attributes['tail'].data.foreach_get('value', g); w = g == no; P = points(o); E = edges(o); low = w & (P[:, 2] < L[-1][2] + .10); lab = pieces(E, low)
    for k in np.unique(lab[low]):      # trim long pointed corners, which look torn when it flies
        q = low & (lab == k)
        if q.sum() > 40: hem_ = P[q, 2].min() + .014; c = q & (P[:, 2] < hem_); P[c, 2] = hem_ - (hem_ - P[c, 2]) * .2
    me.vertices.foreach_set('co', P.ravel()); me.update(); print('LOOK', t['name'], int(w.sum()), 'points; cut free along', len(seam))
def close_behind(o, t, no):
    # The sculpt is hollow where long hair or a cape lay against the head and back. Two sheets close it: one the hair follows (the back
    # of the head), one for the clothes. Their shape and paint carry on from what is around the hole.
    import bmesh
    me = o.data; g = np.empty(len(me.vertices), np.int32); me.attributes['tail'].data.foreach_get('value', g); P = points(o); col = point_colours(o, px); F_ = [tuple(p.vertices) for p in me.polygons]; body_ = BVHTree.FromPolygons(P.tolist(), [f for f in F_ if not any(g[i] == no for i in f)]); tail_ = BVHTree.FromPolygons(P.tolist(), [f for f in F_ if all(g[i] == no for i in f)])
    hairy = lambda c: np.linalg.norm(shade(c)[:3] - shade(np.array(t['colour']) / 255)[:3]) < .055; K = t['lining']; step = .004; near_ = KDTree(len(P)); [near_.insert(q, i) for i, q in enumerate(P) if g[i] != no]; near_.balance(); H_, W_, _ = px.shape; new = []
    for which, (x0, x1, z0, z1) in enumerate((K['head'], K['back'])):
        xs, zs = np.arange(x0, x1 + 1e-6, step), np.arange(z0, z1 + 1e-6, step); n, k = len(zs), len(xs); Y = np.full((n, k), np.nan); Cc = np.zeros((n, k, 3)); lid = np.full((n, k), 9.); own = np.zeros((n, k), bool)
        for i, z_ in enumerate(zs):
            for j, x_ in enumerate(xs):
                h = body_.ray_cast(Vector((x_, 1, z_)), Vector((0, -1, 0))); u = tail_.ray_cast(Vector((x_, 1, z_)), Vector((0, -1, 0)))
                if u[0]:      # the innermost layer of the hair here
                    while u[0]: lid[i, j] = u[0].y; u = tail_.ray_cast(u[0] - Vector((0, 1e-4, 0)), Vector((0, -1, 0)))
                if h[0] and h[0].y > K.get('deepest', 0):
                    v = near_.find(h[0])[1]; c = col[v]
                    if hairy(c) == (which == 0): Y[i, j] = h[0].y; Cc[i, j] = c; own[i, j] = True
        if not own.any(): print('LOOK nothing around the hole to carry on from'); continue
        for i in range(n):      # paint: across, from the nearest known places on each side
            kn = np.nonzero(own[i])[0]
            if len(kn):
                for q in range(3): Cc[i, :, q] = np.where(own[i], Cc[i, :, q], np.interp(np.arange(k), kn, Cc[i, kn, q]))
        rows = np.nonzero(own.any(1))[0]
        for i in range(n):
            if i not in rows: Cc[i] = Cc[rows[np.abs(rows - i).argmin()]]
        start = np.nanmean(Y); D = np.where(own, Y, start)
        for _ in range(1500):      # shape: a sheet stretched between the edges, kept under the hair
            e = np.pad(D, 1, 'edge'); D = np.where(own, D, np.minimum((e[:-2, 1:-1] + e[2:, 1:-1] + e[1:-1, :-2] + e[1:-1, 2:]) / 4, lid - .004))
        for _ in range(2): e = np.pad(Cc, ((1, 1), (1, 1), (0, 0)), 'edge'); Cc = .5 * Cc + .125 * (e[:-2, 1:-1] + e[2:, 1:-1] + e[1:-1, :-2] + e[1:-1, 2:])
        D = np.where(own, D - .004, D); need = ~own & (lid < 9)      # only behind the hair, so nothing shows at its sides
        for _ in range(2): e = np.pad(need, 1); need = need | e[:-2, 1:-1] | e[2:, 1:-1] | e[1:-1, :-2] | e[1:-1, 2:]
        # its paint goes into an empty corner of the picture
        u0, v0, size = K['room']; X0, Y0, side = int(u0 * W_), int((v0 + which * size / 2) * H_), int(size * W_); a, b = int(side / 2) - 8, side - 8; ii, jj = np.linspace(0, n - 1, a), np.linspace(0, k - 1, b); i0, j0 = np.minimum(ii.astype(int), n - 2), np.minimum(jj.astype(int), k - 2); fi, fj = (ii - i0)[:, None, None], (jj - j0)[None, :, None]
        pic = (Cc[i0][:, j0] * (1 - fj) + Cc[i0][:, j0 + 1] * fj) * (1 - fi) + (Cc[i0 + 1][:, j0] * (1 - fj) + Cc[i0 + 1][:, j0 + 1] * fj) * fi; grain = np.random.default_rng(5).normal(0, 1, (a, b)); grain = sum(np.roll(grain, (p, q), (0, 1)) for p in range(-5, 6) for q in (-1, 0, 1)) / 6
        full = np.pad(np.clip(pic * (1 + .05 * grain[..., None]), 0, 1), ((4, 4), (4, 4), (0, 0)), 'edge'); px[Y0:Y0 + full.shape[0], X0:X0 + full.shape[1], :3] = full; px[Y0:Y0 + full.shape[0], X0:X0 + full.shape[1], 3] = 1
        new.append((which + 1, xs, zs, D, need, (X0 + 4) / W_, (Y0 + 4) / H_, (b - 1) / W_, (a - 1) / H_))
    bm = bmesh.new(); bm.from_mesh(me); tag = bm.verts.layers.int.get('lining') or bm.verts.layers.int.new('lining'); uv = bm.loops.layers.uv.active
    for which, xs, zs, D, need, u0, v0, du, dv in new:
        n, k = D.shape; V = {}
        for i in range(n - 1):
            for j in range(k - 1):
                q = ((i, j), (i, j + 1), (i + 1, j + 1), (i + 1, j))
                if not all(need[c] for c in q): continue
                for c in q:
                    if c not in V: V[c] = bm.verts.new((xs[c[1]], D[c], zs[c[0]])); V[c][tag] = which
                f = bm.faces.new([V[c] for c in q[::-1]]); f.smooth = True
                for l, c in zip(f.loops, q[::-1]): l[uv].uv = (u0 + du * c[1] / (k - 1), v0 + dv * c[0] / (n - 1))
        print('LOOK closed behind', t['name'], ('head', 'back')[which - 1], len(V), 'points')
    bm.to_mesh(me); bm.free(); me.update(); im = bpy.data.images.load(W + '/paint.png', check_existing=True); im.pixels.foreach_set(px.ravel()); im.filepath_raw = W + '/paint.png'; im.file_format = 'PNG'; im.save()
def spine(z):
    out = {}; seq = [('pelvis', -9)] + [(n, JC[n][2]) for n in ('spine_01', 'spine_02', 'spine_03')]; left = np.ones_like(z)
    for n, at in seq[::-1]:
        a = left * (sm(at - .030, at + .022, z) if at > -9 else 1); out[n] = a; left = left - a
    return out
def body(o):
    part_legs(o)
    for i, t in enumerate(C['tails']): find_tail(o, t, i + 1)
    for i, t in enumerate(C['tails']): close_behind(o, t, i + 1) if t.get('lining') else None
    P = points(o); x, y, z = P.T; n = len(P); tag = np.zeros(n, np.int32)
    if C['tails']: o.data.attributes['tail'].data.foreach_get('value', tag)
    limb = np.zeros(n, np.int32); o.data.attributes['limb'].data.foreach_get('value', limb); loose = tag > 0; Wt = {k: np.zeros(n) for k in order}; base = spine(z); hz, kz, az = JC['hip'][2], JC['knee'][2], JC['ankle'][2]
    for k, v in base.items(): Wt[k] += v
    ax = np.abs(x)
    def move(mask_weight, parts):
        for k in Wt: Wt[k] *= 1 - mask_weight
        for k, v in parts.items(): Wt[k] += mask_weight * v
    arm_side = (ax > JC['shoulder'][0] + .5 * (JC['wrist'][0] - JC['shoulder'][0]) * smooth_step(JC['shoulder'][2], JC['wrist'][2], z)) & (z > JC['fingertip'][2] - .03)      # hands hanging beside the hips
    inside = np.ones(n, bool) if not skirt else np.where(z < hem - .012, True, in_legs(x, y, z))
    leg = inside & (z < hz + .054) & ~loose & ~arm_side
    for d, s_ in (('l', 1), ('r', -1)):
        side = np.where(limb != 0, limb == s_, sm(-.010, .010, x * s_)); hip = 1 - sm(hz - .051, hz + .034, z + .35 * np.clip(.035 - np.abs(x), 0, 1)); knee = 1 - sm(kz - .026, kz + .026, z); ank = 1 - sm(az - .022, az + .012, z); toe = sm(-.028, .007, JC['ball'][1] - y) * ank
        th = hip * (1 - knee); ca = knee * (1 - ank); ft = ank * (1 - toe)
        q = leg * side
        Wt['pelvis'] *= 1 - q * hip
        for k in ('spine_01', 'spine_02', 'spine_03'): Wt[k] *= 1 - q * hip
        Wt['thigh_' + d] += q * th; Wt['calf_' + d] += q * ca; Wt['foot_' + d] += q * ft; Wt['ball_' + d] += q * toe * hip
    # coat skirt
    if skirt:
        coat = ~inside & (z < top + .030) & ~loose & ~arm_side; a = np.degrees(np.arctan2(x, -(y - hy))) % 360; k1 = coat * (1 - sm(top - .030, top + .025, z)); bend = top + (hem + .015 - top) * .46; low = 1 - sm(bend - .037, bend + .037, z)
        A = np.array(SK + [SK[0] + 360]); a2 = np.where(a < SK[0], a + 360, a); i = np.clip(np.searchsorted(A, a2, 'right') - 1, 0, len(SK) - 1); f = (a2 - A[i]) / (A[i + 1] - A[i]); f = f * f * (3 - 2 * f)
        if skirt.get('open_front'): f = np.where((i == len(SK) - 1), np.round(f), f)
        for k in list(Wt): Wt[k] *= 1 - k1
        for j in range(len(SK)):
            h = np.where(i == j, 1 - f, 0) + np.where((i + 1) % len(SK) == j, f, 0); Wt[f'coat{j}_1'] += k1 * h * (1 - low); Wt[f'coat{j}_2'] += k1 * h * low
    # arms and hands
    for d, s_ in (('l', 1), ('r', -1)):
        X = x * s_; sh, el, wr = [np.array((abs(J[q + '_' + d][0]), J[q + '_' + d][2])) for q in ('upperarm', 'lowerarm', 'hand')]; u = (wr - sh) / np.linalg.norm(wr - sh); q = np.stack([X, z], 1) - sh; t = q @ u; perp = q @ np.array((-u[1], u[0])) * -1      # perp > 0 is below the arm
        SX, AR = sh[0], C.get('arm_radius', .062); onarm = (X > SX * .53) & (np.abs(y - JC['elbow'][1]) < .062 + .09 * sm(SX + .03, SX + .09, X)) & (z < sh[1] + .068) & (z > JC['fingertip'][2] - .035) & (np.abs(perp) < np.where(X > SX + .110, .14, np.where(t > .2, .075, AR + .012))) & ~loose & ((X > SX + .110) | (z > sh[1] - .190))
        w = onarm * sm(-.040, .040, t) * (1 - sm(AR - .022, AR, np.abs(perp)) * (X < SX + .056))
        # below the armpit a wide sleeve and the side of a jacket are separate pieces of cloth, however close they lie: find the height where they part
        for pit in np.arange(JC['shoulder'][2] - .06, wr[1] + .03, -.005):
            under = (z < pit) & (z > JC['fingertip'][2] - .035) & (X > 0) & ~loose; lab = pieces(edges(o), under); sleeve = under & np.isin(lab, np.unique(lab[under & (X > (el[0] + wr[0]) / 2)]))
            if sleeve.any() and X[sleeve].min() > SX: w = np.where(under, np.where(sleeve, sm(-.040, .040, t), 0), w); print('LOOK sleeve', d, 'hangs free below', round(float(pit), 3)); break
        clav = (X > .03) * sm(sh[1] - .037, sh[1] + .013, z) * sm(.03, SX - .009, X) * (z < sh[1] + .063) * ~loose * .7
        move(clav * (1 - w), {'clavicle_' + d: 1}); L1 = np.linalg.norm(el - sh); L2 = np.linalg.norm(wr - sh); lo = sm(L1 - .026, L1 + .026, t); ha = sm(L2 - .010, L2 + .012, t); 
        qh, parts = finger_parts(P, edges(o), s_) if hands[d] else (None, None); F = {}; own = {}; near = []
        if parts:
            a_, u_, L_ = hands[d]['thumb']; sT = (qh - a_) @ u_; off = np.linalg.norm(qh - a_ - np.clip(sT, 0, L_)[:, None] * u_, axis=1); anyf = parts['index'] | parts['middle'] | parts['ring'] | parts['pinky']
            own['thumb'] = np.where(parts['thumb'], 1, np.where(anyf | (qh[:, 2] > 0), 0, (1 - sm(.008, .018, off)) * (1 - sm(.030, .042, qh[:, 0]) * (qh[:, 2] > -.014))))
            for n_ in KNUCKLE: a_, u_, L_ = hands[d][n_]; v_ = qh - a_; near.append(np.exp(-(((v_ - (v_ @ u_)[:, None] * u_)[:, 1]) / .0055) ** 2) + 1e-9)
            near = np.array(near) / np.sum(near, 0)
            for n_, k_ in zip(KNUCKLE, near): own[n_] = np.where(anyf, parts[n_], k_ * (1 - own['thumb']))
            F['hand_' + d] = np.ones(n)
            for n_, k_ in own.items():
                a_, u_, L_ = hands[d][n_]; s1 = (qh - a_) @ u_; j1 = sm(-.007, .009, s1); j2 = sm(L_ * BEND[1] - .005, L_ * BEND[1] + .005, s1); j3 = sm(L_ * BEND[2] - .004, L_ * BEND[2] + .004, s1)
                F['hand_' + d] = F['hand_' + d] - k_ * j1; F[f'{n_}_01_{d}'] = k_ * j1 * (1 - j2); F[f'{n_}_02_{d}'] = k_ * j1 * j2 * (1 - j3); F[f'{n_}_03_{d}'] = k_ * j1 * j2 * j3
        else: f1 = sm(L2 + .036 * HK, L2 + .052 * HK, t); f2 = sm(L2 + .060 * HK, L2 + .074 * HK, t); F = {'hand_' + d: 1 - f1, 'middle_01_' + d: f1 * (1 - f2), 'middle_02_' + d: f1 * f2}
        move(w, {'upperarm_' + d: 1 - lo, 'lowerarm_' + d: lo * (1 - ha), **{k_: lo * ha * v_ for k_, v_ in F.items()}})
    # hanging cloth and hair
    for i, t in enumerate(C['tails']):
        zs = [p[2] for p in t['points']]; keep = (tag == i + 1) * (1 - sm(zs[0] - .040, zs[0] - .008, z)); parts = {}; left = np.ones(n); m = len(zs) - 1
        for q in range(m - 1, 0, -1): u = left * (1 - sm(zs[q] - .022, zs[q] + .022, z)); parts[f"{t['name']}_{q + 1}"] = u; left = left - u
        parts[t['name'] + '_1'] = left; move(keep, parts)
    # neck, collar, head
    nz, dz = JC['neck'][2], JC['head'][2]; up = sm(nz - .012, dz - .005, z) * (ax < .10) * ~loose; move(up * .55, {'neck_01': 1}); c = shade(point_colours(o, px)); hair = np.linalg.norm(c[:, :3] - shade(np.array(C['colours'].get('painted_hair', C['colours']['hair'])) / 255)[:3], axis=1) < .06
    move(((hair & (z > nz + .023)) | (z > dz + .0095)) & ~loose, {'Head': 1})
    if 'lining' in o.data.attributes: lining = np.zeros(n, np.int32); o.data.attributes['lining'].data.foreach_get('value', lining); move(lining == 1, {'Head': 1})
    return Wt
def smooth(o, Wt, times):
    me = o.data; ed = np.array([e.vertices for e in me.edges]); M = np.stack([Wt[k] for k in order], 1); M /= M.sum(1, keepdims=True); n = len(M); deg = np.zeros(n); np.add.at(deg, ed.ravel(), 1); lock = (M[:, order.index('Head')] > .99)
    for _ in range(times):
        a = np.zeros_like(M); np.add.at(a, ed[:, 0], M[ed[:, 1]]); np.add.at(a, ed[:, 1], M[ed[:, 0]]); N = M * .5 + a / np.maximum(deg, 1)[:, None] * .5; N[lock] = M[lock]; M = N
    return M
def bind(o, M):
    for j, k in enumerate(order):
        idx = np.nonzero(M[:, j] > .008)[0]
        if len(idx):
            g = o.vertex_groups.new(name=k)
            for i in idx: g.add([int(i)], float(M[i, j]), 'REPLACE')
one = lambda n, k: np.eye(len(order))[[order.index(k)]].repeat(n, 0)
meshes = [o for o in s.objects if o.type == 'MESH']
face = bpy.data.objects['Face']; neck = bpy.data.objects['Neck']
for o in meshes:
    n = len(o.data.vertices)
    if o.name == 'part_Sculpt': M = smooth(o, body(o), 3); JM = M
    elif o is neck:
        z = np.array([v.co.z for v in o.data.vertices]); h = sm(JC['head'][2] - .024, JC['head'][2] + .002, z); c = 1 - sm(JC['neck'][2] - .012, JC['neck'][2] + .010, z); M = one(n, 'Head') * h[:, None] + one(n, 'spine_03') * (c * (1 - h))[:, None] + one(n, 'neck_01') * ((1 - c) * (1 - h))[:, None]
    else: M = one(n, 'Head')
    bind(o, M)
# ---- expressions: his resting look, plus blink, talk, smirk, focus, grit, brows_up, smile, joy, wink and surprise
kb = face.data.shape_keys.key_blocks; get = lambda n: np.array([d.co for d in kb[n].data]); b0 = get(kb[0].name); look = {k.name: k.value for k in kb if k.value > 0 and k != kb[0]}; base = b0 + sum(v * (get(k) - b0) for k, v in look.items()); print('LOOK', look)
dl = lambda n: get(n) - b0; shapes = dict(blink=sum(dl('Fcl_EYE_Close_' + q) * (1 - look.get('Fcl_EYE_Close_' + q, 0)) for q in 'LR'), talk=dl('Fcl_MTH_A') * .6 - dl('Fcl_MTH_Close'), smirk=dl('Fcl_MTH_Fun') * .8 - dl('Fcl_MTH_Close'),
    focus=dl('Fcl_BRW_Angry') * .8 - dl('Fcl_BRW_Sorrow') * look.get('Fcl_BRW_Sorrow', 0) + dl('Fcl_EYE_Angry') * .55, grit=dl('Fcl_MTH_I') * .55 + dl('Fcl_MTH_Angry') * .3 - dl('Fcl_MTH_Close'), brows_up=dl('Fcl_BRW_Surprised') * .7 + dl('Fcl_EYE_Spread') * .3)
shut = lambda q: 1 - look.get('Fcl_EYE_Close_' + q, 0); less = lambda n, k: dl(n) * k - sum(v * dl(m) for m, v in look.items() if m[:7] == n[:7]) * k      # in place of the resting look, not on top of it
shapes.update(smile=less('Fcl_MTH_Fun', 1.), joy=less('Fcl_MTH_Joy', .8) + less('Fcl_EYE_Joy', 1.) + dl('Fcl_BRW_Joy') * .4, wink=less('Fcl_EYE_Close_L', 1.), surprise=less('Fcl_MTH_O', .6) + dl('Fcl_BRW_Surprised') * .8 + dl('Fcl_EYE_Surprised') * .5)
face.shape_key_clear(); face.data.vertices.foreach_set('co', base.ravel()); face.shape_key_add(name='Basis')
for k, v in shapes.items(): new_key = face.shape_key_add(name=k, from_mix=False); new_key.data.foreach_set('co', (base + v).ravel()); new_key.value = 0
# the face is lit as one simple rounded form, so no patches gather round the mouth
def proxy(o, c, flat, mix):
    me = o.data; me.update(); N = []
    for v in me.vertices: p = (v.co - Vector(c)); p.z *= flat; N.append((p.normalized() * (1 - mix) + v.normal * mix).normalized())
    me.normals_split_custom_set_from_vertices(N)
M_ = s['face_middle']; proxy(face, tuple(M_), .22, .22); proxy(neck, (M_[0], M_[1] - .018, M_[2] + .007), 1, .3)
# light reads the clothes as broad folds, or low sun picks out every small facet
cloth = cloth; me = cloth.data; me.update(); N = np.array([v.normal for v in me.vertices]); E = np.array([e.vertices for e in me.edges]); own_n = N.copy()
for _ in range(5): a = N.copy(); np.add.at(a, E[:, 0], N[E[:, 1]]); np.add.at(a, E[:, 1], N[E[:, 0]]); N = a / np.maximum(np.linalg.norm(a, axis=1), 1e-6)[:, None]
N = np.where((N * own_n).sum(1)[:, None] > .2, N, own_n); me.normals_split_custom_set_from_vertices([tuple(v) for v in N])
for o in meshes:
    co = np.array([v.co for v in o.data.vertices]); f = lambda c: (c + np.array((0, YF, -Z0))) * S
    if o.data.shape_keys:
        for k in o.data.shape_keys.key_blocks: q = np.array([d.co for d in k.data]); k.data.foreach_set('co', f(q).ravel())
    nn = [tuple(l.vector) for l in o.data.corner_normals] if o in (face, neck, cloth) else None
    o.data.vertices.foreach_set('co', f(co).ravel())
    if nn: o.data.update(); o.data.normals_split_custom_set(nn)
    o.parent = arm; m = o.modifiers.new('Armature', 'ARMATURE'); m.object = arm
bodies = [o for o in meshes if o.name.startswith('part_')]; small = [o for o in bodies if o is not cloth]
def join(obs, name):
    bpy.ops.object.select_all(action='DESELECT')
    for o in obs: o.select_set(True)
    bpy.context.view_layer.objects.active = obs[0]; bpy.ops.object.join(); o = bpy.context.view_layer.objects.active; o.name = name; m = bpy.data.materials.get('Paint') or bpy.data.materials.new('Paint'); o.data.materials.clear(); o.data.materials.append(m)
    for p in o.data.polygons: p.material_index = 0
join([cloth] + small, 'Body')
# ---- stand him in the shared rest pose; the file remembers both
# straight legs reach further than turned-out ones, so lift the hips to keep his soles on the ground
leg = lambda M: (M['pelvis'].inverted() @ M['thigh_l'].translation, M['thigh_l'].inverted() @ M['calf_l'].translation, M['calf_l'].inverted() @ M['foot_l'].translation); L_ = leg(B); low_ = sum((rest[k].to_3x3().normalized() @ v).z for k, v in zip(('pelvis', 'thigh_l', 'calf_l'), L_)); lift = B['foot_l'].translation.z - (B['pelvis'].translation.z + low_); print('LOOK lift', round(lift, 4))
bpy.context.view_layer.objects.active = arm; bpy.ops.object.mode_set(mode='POSE'); T = {}
for n in order:
    p = par.get(n); rot = (rest[n].to_3x3().normalized() if n in rest else (T[p].to_3x3() @ (B[p].to_3x3().inverted() @ B[n].to_3x3())))
    at = T[p] @ (B[p].inverted() @ B[n].translation) if p else B[n].translation; at = at + Vector((0, 0, lift)) if n == 'pelvis' else at; T[n] = Matrix.Translation(at) @ rot.to_4x4(); arm.pose.bones[n].matrix = T[n]; bpy.context.view_layer.update()
lowest = min(T['foot_l'].translation.z, T['foot_r'].translation.z); print('REST ankle height', round(lowest, 3), 'pelvis', round(T['pelvis'].translation.z, 3), 'head', round(T['Head'].translation.z, 3), 'hand', [round(v, 3) for v in T['hand_l'].translation])
bpy.ops.object.mode_set(mode='OBJECT')
for m in bpy.data.materials: m.name = m.name.split('.')[0]
print('LOOK hips', round(T['pelvis'].translation.z, 4))
bpy.ops.object.select_all(action='DESELECT'); arm.select_set(True)
for o in s.objects:
    if o.type == 'MESH': o.select_set(True); print('MESH', o.name, len(o.data.polygons), [m.name for m in o.data.materials])
bpy.ops.export_scene.gltf(filepath=OUT, use_selection=True, export_rest_position_armature=False, export_materials='EXPORT', export_animations=False, export_morph_normal=False, export_apply=False, export_image_format='NONE', export_all_influences=False)
bpy.ops.wm.save_as_mainfile(filepath=W + '/rigged.blend')
