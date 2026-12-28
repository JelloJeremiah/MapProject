# Puts Jericho on the skeleton the ranger's animations use, plus extra bones for coat and scarf.
# blender -b --factory-startup -P 2_skeleton.py -- <work folder> <UAL1_Standard.glb> <out.glb>
import bpy, sys, math, numpy as np
from mathutils import Vector, Matrix
W, UAL, OUT = sys.argv[-3:]
bpy.ops.wm.open_mainfile(filepath=W + '/light.blend'); s = bpy.context.scene
S = 1.86; YF = .035
def G(p): return Vector((p[0] * S, (p[1] + YF) * S, (p[2] + .5) * S))      # sculpt space to metres
# ---- the shared skeleton, exactly as the animations know it
before = set(bpy.data.objects); bpy.ops.import_scene.gltf(filepath=UAL, bone_heuristic='BLENDER')
new = [o for o in bpy.data.objects if o not in before]; src = next(o for o in new if o.type == 'ARMATURE')
rest = {b.name: (src.matrix_world @ b.matrix_local) for b in src.data.bones}; parent = {b.name: b.parent.name if b.parent else None for b in src.data.bones}; order = [b.name for b in src.data.bones]
for o in new: bpy.data.objects.remove(o)
# ---- where his own joints are, in the sculpt
J = {'root': (0, -YF, -.5), 'pelvis': (0, -.010, -.004), 'spine_01': (0, -.028, .068), 'spine_02': (0, -.032, .134), 'spine_03': (0, -.030, .207), 'neck_01': (0, -.024, .312), 'Head': (0, -.030, .350)}
for d, g in (('l', 1), ('r', -1)):
    J.update({'clavicle_' + d: (.012 * g, -.050, .284), 'upperarm_' + d: (.104 * g, -.016, .262), 'lowerarm_' + d: (.192 * g, -.016, .176), 'hand_' + d: (.283 * g, -.020, .083),
        'thigh_' + d: (.046 * g, -.036, .006), 'calf_' + d: (.060 * g, -.030, -.232), 'foot_' + d: (.069 * g, -.014, -.440), 'ball_' + d: (.090 * g, -.078, -.486)})
# fingers: find each one in the mesh, and put three joints along it
def pieces(E, mask):
    lab = np.arange(len(mask)); e = E[mask[E].all(1)]
    while True:
        l = lab.copy(); np.minimum.at(l, e[:, 0], lab[e[:, 1]]); np.minimum.at(l, e[:, 1], lab[e[:, 0]]); l = l[l]
        if (l == lab).all(): return lab
        lab = l
me = bpy.data.objects['part_Jericho'].data; P0 = np.array([v.co for v in me.vertices]); E0 = np.array([e.vertices for e in me.edges])
WR = np.array((.283, -.020, .083)); HU = np.array((.091, 0, -.093)) / np.linalg.norm((.091, 0, -.093)); HV = np.array((0, 1., 0)); HW = np.cross(HU, HV)
KNUCKLE = dict(index=.040, middle=.040, ring=.037, pinky=.030); BEND = (0, .42, .72); hands = {}
def in_hand(P, g): q = P * (g, 1, 1) - WR; return np.stack([q @ HU, q @ HV, q @ HW], 1)
def finger_parts(P, E, g):
    q = in_hand(P, g); box = (np.abs(q[:, 1:]) < .05).all(1) & (q[:, 0] > .02) & (P[:, 0] * g > .27); out = {}
    lab = pieces(E, box & (q[:, 0] > .055)); m = box & (q[:, 0] > .055); ids = sorted((k for k in np.unique(lab[m]) if (lab[m] == k).sum() > 9), key=lambda k: q[m & (lab == k), 1].mean()); assert len(ids) == 4, ids
    for n, k in zip(('index', 'middle', 'ring', 'pinky'), ids): out[n] = m & (lab == k)
    m = box & (q[:, 0] > .036); lab = pieces(E, m); k = [k for k in np.unique(lab[m]) if q[m & (lab == k), 2].mean() < -.02 and (lab[m] == k).sum() > 9]; assert len(k) == 1, k
    out['thumb'] = m & (lab == k[0]); return q, out
for d, g in (('l', 1), ('r', -1)):
    q, parts = finger_parts(P0, E0, g); hands[d] = {}
    for n, m in parts.items():
        p = q[m]; t = p[:, 0]; tip = p[t > t.max() - .006].mean(0); a = p[t < t.min() + .008].mean(0); u = (tip - a) / np.linalg.norm(tip - a)
        if n == 'thumb': a = np.array((.012, -.014, -.013)); tip = tip + u * .002; u = (tip - a) / np.linalg.norm(tip - a)
        else: a = a - u * (a[0] - KNUCKLE[n]) / u[0]; tip = tip + u * .002
        L = np.linalg.norm(tip - a); hands[d][n] = (a, u, L)
        for i, f in enumerate(BEND): v = a + u * L * f; v = WR + v[0] * HU + v[1] * HV + v[2] * HW; J[f'{n}_0{i + 1}_{d}'] = (v[0] * g, v[1], v[2])
fit = {k: G(v) for k, v in J.items()}
aim = {'upperarm': 'lowerarm', 'lowerarm': 'hand', 'thigh': 'calf', 'calf': 'foot', 'foot': 'ball'}
B = {}
for n in order:
    r = rest[n]; b = n[:-2]; side = n[-2:]
    if b in aim:
        have = (rest[aim[b] + side].translation - r.translation).normalized(); want = (fit[aim[b] + side] - fit[n]).normalized(); q = have.rotation_difference(want).to_matrix()
    elif b == 'hand':        # match both where the fingers point and which way the palm faces
        def frame(at): x = (at['middle_01' + side] - at['hand' + side]).normalized(); z = x.cross(at['pinky_01' + side] - at['index_01' + side]).normalized(); return Matrix((x, z.cross(x), z)).transposed()
        q = frame(fit) @ frame({k: v.translation for k, v in rest.items()}).inverted()
    elif b.startswith(('index', 'middle', 'pinky', 'ring', 'thumb')) and b[-3:] in ('_01', '_02', '_03'):
        q = turned[parent[n]]
        if b[-3:] != '_03': k = b[:-1] + str(int(b[-1]) + 1) + side; q = (q @ (rest[k].translation - r.translation)).rotation_difference(fit[k] - fit[n]).to_matrix() @ q
    elif parent[n] and b.startswith(('ball', 'index', 'middle', 'pinky', 'ring', 'thumb')): q = turned[parent[n]]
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
TAIL = [(-.070, .045, .285), (-.072, .047, .215), (-.108, .058, .150), (-.143, .055, .085), (-.158, .070, .025)]
chain('scarf', TAIL, 'spine_03')
SK = [18, 52, 100, 152, 208, 260, 308, 342]      # degrees round the waist from the front
def skirt(a, z):
    t = (.05 - z) / .2; r = np.array((.118, .085)) * (1 - t) + np.array((.178, .125)) * t; q = math.radians(a); return (math.sin(q) * r[0], -.018 - math.cos(q) * r[1] * (.80 if math.cos(q) > 0 else 1.10), z)
for i, a in enumerate(SK): chain(f'coat{i}', [skirt(a, .045), skirt(a, -.045), skirt(a, -.150)], 'pelvis')
B.update(extra); order += list(extra)
arm = bpy.data.objects.new('Armature', bpy.data.armatures.new('Armature')); s.collection.objects.link(arm); bpy.context.view_layer.objects.active = arm; bpy.ops.object.mode_set(mode='EDIT')
for n in order:
    e = arm.data.edit_bones.new(n); e.length = .06; e.matrix = B[n]
    if par.get(n): e.parent = arm.data.edit_bones[par[n]]
bpy.ops.object.mode_set(mode='OBJECT')
# ---- who follows which bone
sm = lambda a, b, x: (lambda q: q * q * (3 - 2 * q))(np.clip((x - a) / (b - a), 0, 1))
im = bpy.data.images.load(W + '/jericho_paint.png'); w_, h_ = im.size; px = np.empty(w_ * h_ * 4, np.float32); im.pixels.foreach_get(px); px = px.reshape(h_, w_, 4)
def colours(o):
    me = o.data; uv = np.empty(len(me.loops) * 2, np.float32); me.uv_layers[0].data.foreach_get('uv', uv); uv = uv.reshape(-1, 2); vi = np.empty(len(me.loops), np.int32); me.loops.foreach_get('vertex_index', vi)
    c = np.zeros((len(me.vertices), 3)); n = np.zeros(len(me.vertices)); k = px[(uv[:, 1] * h_).astype(int) % h_, (uv[:, 0] * w_).astype(int) % w_, :3]; np.add.at(c, vi, k); np.add.at(n, vi, 1); return c / n[:, None]
def find_tail(o):
    # The hanging scarf: its red cloth, plus the gold stitching and dark hems that the red surrounds. It is then cut free
    # from the coat, so the two can move apart without stretching anything between them.
    import bmesh
    me = o.data; P = np.array([v.co for v in me.vertices]); x, y, z = P.T; r, g, b = colours(o).T; E = np.array([e.vertices for e in me.edges])
    red = (r - g > .20 * r) & (b - g > -.01) & (r > .28) & (y > .024) & (x < -.02) & (z < .300)
    def grow(m, times):
        for _ in range(times): h = m[E]; m = m.copy(); m[E[h[:, 0], 1]] = True; m[E[h[:, 1], 0]] = True
        return m
    m = grow(red, 4); m = ~grow(~m, 4) | red; lab = pieces(E, m); ids, ct = np.unique(lab[m], return_counts=True); m = m & (lab == ids[ct.argmax()])
    hole = ~m & (z < .300); lab = pieces(E, hole); ids, ct = np.unique(lab[hole], return_counts=True); m = m | (hole & np.isin(lab, ids[ct < 150]) & (y > .024) & (x < -.02))
    bm = bmesh.new(); bm.from_mesh(me); bm.verts.ensure_lookup_table(); tag = bm.verts.layers.int.new('tail')
    mine = {f for f in bm.faces if sum(m[v.index] for v in f.verts) * 2 > len(f.verts) and f.calc_center_median().z < .285}
    seam = [e for e in bm.edges if len({f in mine for f in e.link_faces}) == 2 and e.calc_length() and (e.verts[0].co.z + e.verts[1].co.z) / 2 < .262]
    bmesh.ops.split_edges(bm, edges=seam)
    for f in mine:
        for v in f.verts: v[tag] = 1
    bm.to_mesh(me); bm.free(); me.update(); t = np.empty(len(me.vertices), np.int32); me.attributes['tail'].data.foreach_get('value', t); t = t > 0
    # trim the long pointed corners at both ends, which look like torn spikes when the scarf flies
    P = np.array([v.co for v in me.vertices]); E = np.array([e.vertices for e in me.edges]); low = t & (P[:, 2] < .145); lab = pieces(E, low)
    for k in np.unique(lab[low]):
        q = low & (lab == k)
        if q.sum() > 40: hem = P[q, 2].min() + .014; c = q & (P[:, 2] < hem); P[c, 2] = hem - (hem - P[c, 2]) * .2; print('LOOK hem', q.sum(), round(hem, 3), c.sum())
    me.vertices.foreach_set('co', P.ravel()); me.update(); print('LOOK tail', int(t.sum()), 'of', int(red.sum()), 'red; seam', len(seam)); return t
def spine(z):
    out = {}; seq = [('pelvis', -9), ('spine_01', .068), ('spine_02', .134), ('spine_03', .207)]; left = np.ones_like(z)
    for n, at in seq[::-1]:
        a = left * (sm(at - .030, at + .022, z) if at > -9 else 1); out[n] = a; left = left - a
    return out
def body(o):
    loose = find_tail(o); P = np.array([v.co for v in o.data.vertices]); x, y, z = P.T; n = len(P); c = colours(o); r, g, b = c.T; Wt = {k: np.zeros(n) for k in order}
    pink = (r - g > .20 * r) & (b - g > -.01) & (r > .28); hair = ((r - g) / (r + .01) > .30) & ~pink
    base = spine(z)
    for k, v in base.items(): Wt[k] += v
    ax = np.abs(x)
    def move(mask_weight, parts):
        for k in Wt: Wt[k] *= 1 - mask_weight
        for k, v in parts.items(): Wt[k] += mask_weight * v
    # legs, inside the coat
    e = (ax / .102) ** 3 + (np.abs(y + .036) / .066) ** 3
    inside = np.where(z > .06, (ax / .090) ** 3 + (np.abs(y + .038) / .062) ** 3 < 1, np.where(z > -.045, e < 1, np.where(z > -.168, (ax < .1165) & (y < .022) & ~((y < -.0905) & (ax > .10)), ~((z > -.18) & (ax > .118)))))
    leg = inside & (z < .06)
    for d, s_ in (('l', 1), ('r', -1)):
        side = sm(-.010, .010, x * s_) if True else 0; hip = 1 - sm(-.045, .040, z + .35 * np.clip(.035 - np.abs(x), 0, 1)); knee = 1 - sm(-.258, -.206, z); ank = 1 - sm(-.462, -.428, z); toe = sm(.050, .085, -y) * ank
        th = hip * (1 - knee); ca = knee * (1 - ank); ft = ank * (1 - toe)
        q = leg * side
        Wt['pelvis'] *= 1 - q * hip
        for k in ('spine_01', 'spine_02', 'spine_03'): Wt[k] *= 1 - q * hip
        Wt['thigh_' + d] += q * th; Wt['calf_' + d] += q * ca; Wt['foot_' + d] += q * ft; Wt['ball_' + d] += q * toe * hip
    # coat skirt
    coat = ~inside & (z < .075) & (ax < .215) & (z > -.19) & ~loose; a = np.degrees(np.arctan2(x, -(y + .018))) % 360; k1 = coat * (1 - sm(.015, .070, z)); low = 1 - sm(-.085, -.010, z)
    A = np.array(SK + [SK[0] + 360]); a2 = np.where(a < SK[0], a + 360, a); i = np.clip(np.searchsorted(A, a2, 'right') - 1, 0, len(SK) - 1); f = (a2 - A[i]) / (A[i + 1] - A[i]); f = f * f * (3 - 2 * f)
    f = np.where((i == len(SK) - 1), np.round(f), f)          # the coat is open at the front
    for k in list(Wt): Wt[k] *= 1 - k1
    for j in range(len(SK)):
        h = np.where(i == j, 1 - f, 0) + np.where((i + 1) % len(SK) == j, f, 0); Wt[f'coat{j}_1'] += k1 * h * (1 - low); Wt[f'coat{j}_2'] += k1 * h * low
    # arms and hands
    for d, s_ in (('l', 1), ('r', -1)):
        X = x * s_; sh, el, wr = [np.array((abs(J[q + '_' + d][0]), J[q + '_' + d][2])) for q in ('upperarm', 'lowerarm', 'hand')]; u = (wr - sh) / np.linalg.norm(wr - sh); q = np.stack([X, z], 1) - sh; t = q @ u; perp = q @ np.array((-u[1], u[0])) * -1      # perp > 0 is below the arm
        onarm = (X > .055) & (y < .034) & (z < .33) & (z > -.02) & ~((X < .215) & (z < .07))
        w = onarm * sm(-.040, .040, t) * (1 - sm(.040, .062, np.abs(perp)) * (X < .16)); clav = (X > .03) * (y < .05) * sm(.225, .275, z) * sm(.03, .095, X) * (z < .325) * .7
        move(clav * (1 - w), {'clavicle_' + d: 1}); L1 = np.linalg.norm(el - sh); L2 = np.linalg.norm(wr - sh); lo = sm(L1 - .026, L1 + .026, t); ha = sm(L2 - .010, L2 + .012, t); 
        qh, parts = finger_parts(P, np.array([e.vertices for e in o.data.edges]), s_); F = {}; own = {}; near = []
        a_, u_, L_ = hands[d]['thumb']; sT = (qh - a_) @ u_; off = np.linalg.norm(qh - a_ - np.clip(sT, 0, L_)[:, None] * u_, axis=1); anyf = parts['index'] | parts['middle'] | parts['ring'] | parts['pinky']
        own['thumb'] = np.where(parts['thumb'], 1, np.where(anyf | (qh[:, 2] > 0), 0, (1 - sm(.008, .018, off)) * (1 - sm(.030, .042, qh[:, 0]) * (qh[:, 2] > -.014))))
        for n_ in KNUCKLE: a_, u_, L_ = hands[d][n_]; v_ = qh - a_; near.append(np.exp(-(((v_ - (v_ @ u_)[:, None] * u_)[:, 1]) / .0055) ** 2) + 1e-9)
        near = np.array(near) / np.sum(near, 0)
        for n_, k_ in zip(KNUCKLE, near): own[n_] = np.where(anyf, parts[n_], k_ * (1 - own['thumb']))
        F['hand_' + d] = np.ones(n)
        for n_, k_ in own.items():
            a_, u_, L_ = hands[d][n_]; s1 = (qh - a_) @ u_; j1 = sm(-.007, .009, s1); j2 = sm(L_ * BEND[1] - .005, L_ * BEND[1] + .005, s1); j3 = sm(L_ * BEND[2] - .004, L_ * BEND[2] + .004, s1)
            F['hand_' + d] = F['hand_' + d] - k_ * j1; F[f'{n_}_01_{d}'] = k_ * j1 * (1 - j2); F[f'{n_}_02_{d}'] = k_ * j1 * j2 * (1 - j3); F[f'{n_}_03_{d}'] = k_ * j1 * j2 * j3
        move(w, {'upperarm_' + d: 1 - lo, 'lowerarm_' + d: lo * (1 - ha), **{k_: lo * ha * v_ for k_, v_ in F.items()}})
    # scarf tail
    tail = loose; zs = [t[2] for t in TAIL]; keep = tail.astype(float) * (1 - sm(.245, .275, z)); parts = {}; left = np.ones(n)
    for i in range(3, 0, -1): q = left * (1 - sm(zs[i] - .022, zs[i] + .022, z)); parts[f'scarf_{i + 1}'] = q; left = left - q
    parts['scarf_1'] = left; move(keep, parts)
    # neck, collar, hair
    up = sm(.300, .345, z) * (ax < .10); move(up * .55, {'neck_01': 1}); move((hair & (z > .335)) | (z > .3595), {'Head': 1})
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
    if o.name == 'part_Jericho': M = smooth(o, body(o), 3); JM = M
    elif o is neck:
        z = np.array([v.co.z for v in o.data.vertices]); h = sm(.326, .352, z); c = 1 - sm(.300, .322, z); M = one(n, 'Head') * h[:, None] + one(n, 'spine_03') * (c * (1 - h))[:, None] + one(n, 'neck_01') * ((1 - c) * (1 - h))[:, None]
    else: M = one(n, 'Head')
    bind(o, M)
# ---- expressions: his resting look, plus blink, talk and smirk
kb = face.data.shape_keys.key_blocks; get = lambda n: np.array([d.co for d in kb[n].data]); b0 = get(kb[0].name); look = {k.name: k.value for k in kb if k.value > 0 and k != kb[0]}; base = b0 + sum(v * (get(k) - b0) for k, v in look.items()); print('LOOK', look)
dl = lambda n: get(n) - b0; shapes = dict(blink=dl('Fcl_EYE_Close_L') * (1 - look.get('Fcl_EYE_Close_L', 0)), talk=dl('Fcl_MTH_A') * .6 - dl('Fcl_MTH_Close'), smirk=dl('Fcl_MTH_Fun') * .8 - dl('Fcl_MTH_Close'))
face.shape_key_clear(); face.data.vertices.foreach_set('co', base.ravel()); face.shape_key_add(name='Basis')
for k, v in shapes.items(): new_key = face.shape_key_add(name=k, from_mix=False); new_key.data.foreach_set('co', (base + v).ravel()); new_key.value = 0
# the face is lit as one simple rounded form, so no patches gather round the mouth
def proxy(o, c, flat, mix):
    me = o.data; me.update(); N = []
    for v in me.vertices: p = (v.co - Vector(c)); p.z *= flat; N.append((p.normalized() * (1 - mix) + v.normal * mix).normalized())
    me.normals_split_custom_set_from_vertices(N)
proxy(face, (0, -.012, .385), .22, .22); proxy(neck, (0, -.030, .392), 1, .3)
# light reads the clothes as broad folds, or low sun picks out every small facet
cloth = bpy.data.objects['part_Jericho']; me = cloth.data; me.update(); N = np.array([v.normal for v in me.vertices]); E = np.array([e.vertices for e in me.edges]); own_n = N.copy()
for _ in range(5): a = N.copy(); np.add.at(a, E[:, 0], N[E[:, 1]]); np.add.at(a, E[:, 1], N[E[:, 0]]); N = a / np.maximum(np.linalg.norm(a, axis=1), 1e-6)[:, None]
N = np.where((N * own_n).sum(1)[:, None] > .2, N, own_n); me.normals_split_custom_set_from_vertices([tuple(v) for v in N])
for o in meshes:
    co = np.array([v.co for v in o.data.vertices]); f = lambda c: (c + np.array((0, YF, .5))) * S
    if o.data.shape_keys:
        for k in o.data.shape_keys.key_blocks: q = np.array([d.co for d in k.data]); k.data.foreach_set('co', f(q).ravel())
    nn = [tuple(l.vector) for l in o.data.corner_normals] if o in (face, neck, cloth) else None
    o.data.vertices.foreach_set('co', f(co).ravel())
    if nn: o.data.update(); o.data.normals_split_custom_set(nn)
    o.parent = arm; m = o.modifiers.new('Armature', 'ARMATURE'); m.object = arm
bodies = [o for o in meshes if o.name.startswith('part_')]; hair = [o for o in bodies if o.name.startswith(('part_HairLocks', 'part_Scalp'))]
def join(obs, name):
    bpy.ops.object.select_all(action='DESELECT')
    for o in obs: o.select_set(True)
    bpy.context.view_layer.objects.active = obs[0]; bpy.ops.object.join(); o = bpy.context.view_layer.objects.active; o.name = name; m = bpy.data.materials.get('Paint') or bpy.data.materials.new('Paint'); o.data.materials.clear(); o.data.materials.append(m)
    for p in o.data.polygons: p.material_index = 0
join([o for o in bodies if o not in hair], 'Body'); join(hair, 'Locks')
# ---- stand him in the shared rest pose; the file remembers both
# straight legs reach further than turned-out ones, so lift the hips to keep his soles on the ground
leg = lambda M: (M['pelvis'].inverted() @ M['thigh_l'].translation, M['thigh_l'].inverted() @ M['calf_l'].translation, M['calf_l'].inverted() @ M['foot_l'].translation); L_ = leg(B); low_ = sum((rest[k].to_3x3().normalized() @ v).z for k, v in zip(('pelvis', 'thigh_l', 'calf_l'), L_)); lift = B['foot_l'].translation.z - (B['pelvis'].translation.z + low_); print('LOOK lift', round(lift, 4))
bpy.context.view_layer.objects.active = arm; bpy.ops.object.mode_set(mode='POSE'); T = {}
for n in order:
    p = par.get(n); rot = (rest[n].to_3x3().normalized() if n in rest else (T[p].to_3x3() @ (B[p].to_3x3().inverted() @ B[n].to_3x3())))
    at = T[p] @ (B[p].inverted() @ B[n].translation) if p else B[n].translation; at = at + Vector((0, 0, lift)) if n == 'pelvis' else at; T[n] = Matrix.Translation(at) @ rot.to_4x4(); arm.pose.bones[n].matrix = T[n]; bpy.context.view_layer.update()
lowest = min(T['foot_l'].translation.z, T['foot_r'].translation.z); print('REST ankle height', round(lowest, 3), 'pelvis', round(T['pelvis'].translation.z, 3), 'head', round(T['Head'].translation.z, 3), 'hand', [round(v, 3) for v in T['hand_l'].translation])
bpy.ops.object.mode_set(mode='OBJECT')
import os
for k, n in dict(skin='Face_skin', mouth='Face_mouth', iris='Face_iris', white='Face_white', brow='Face_brow', line='Face_line').items():
    m = next(m for m in bpy.data.materials if m.name.startswith(n)); i = next(q.image for q in m.node_tree.nodes if q.type == 'TEX_IMAGE'); m.name = n; i.filepath_raw = f'{W}/face_{k}.png'; i.file_format = 'PNG'; i.save()
bpy.ops.object.select_all(action='DESELECT'); arm.select_set(True)
for o in s.objects:
    if o.type == 'MESH': o.select_set(True); print('MESH', o.name, len(o.data.polygons), [m.name for m in o.data.materials])
bpy.ops.export_scene.gltf(filepath=OUT, use_selection=True, export_rest_position_armature=False, export_materials='EXPORT', export_animations=False, export_morph_normal=False, export_apply=False, export_image_format='NONE', export_all_influences=False)
bpy.ops.wm.save_as_mainfile(filepath=W + '/rigged.blend')
