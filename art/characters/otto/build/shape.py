"""Otto, doctor and alchemist, dressed on the slim man (art/characters/bases/work/man_slim.blend). His throat and hands are the body's own skin; everything he wears is cut over it
by Form in garments.py, from the inside out: white shirt, red tie, black vest, charcoal trousers, brown brogue boots, brown tweed jacket. Brass goggles hang on his chest.
In Blender, live:  exec(open(r'<this file>').read(), {'__file__': r'<this file>'})    It empties the open scene first.
Into the game: "make.py poses otto" for a look, "make.py outfit otto" for all of it, then gear.py (potions). Metres; x is his left, y points backward, z up, soles at 0."""
import sys, os
B_ = os.path.dirname(os.path.abspath(__file__)).replace('\\', '/'); H_ = os.path.dirname(B_); sys.path.insert(0, B_)
for k in ('shapes', 'garments'): sys.modules.pop(k, None)
import garments; from garments import *
W = H_ + '/work'; GAME = os.path.dirname(os.path.dirname(os.path.dirname(H_))); os.makedirs(W, exist_ok=True)
TWEED, LINING, SHIRT, TIE, VEST, WOOL, BELT, SUEDE, BOOT, SOLE, GOLD, GLASS, STRAP, SKIN = '7d5b41', '5a2a2c', 'eceef0', 'a3202a', '24232a', '3c3a42', '4a3026', '4b3022', '4f3223', '241b18', 'c9952f', 'c3d3d6', '3b271f', 'f3cfb6'

# ---- taste
BROAD = .006      # how much further out each shoulder lies than on the plain base. Jericho has the same body with 0, but a long coat that is as wide at the knee as at the shoulders; narrower ones (-.016) made him look squeezed
BELT_Z = .962
HEM_Z = .865      # the jacket's lower edge: it just covers the seat
PAD, CORNER = .0045, .0038      # the light padding in the shoulders of a suit jacket
CHEST_ROOM, HIP_ROOM, FLARE = .0170, .0330, .0085      # the jacket: how far it stands off the chest and off the hips, and how much wider it gets toward the hem with every half centimetre
FRONT_HIPS = .68      # how much the front of the jacket follows hips and waist instead of the ribs. Less, and vest and belt come through it in a full stride
LEG_ROOM = .0095      # how much wider the trousers are than close ones
EDGE_AT = [(.85, .135), (.92, .112), (1.00, .098), (1.08, .091), (1.16, .089), (1.35, .090), (1.44, .082), (1.500, .0715), (1.515, .078), (1.57, .090)]      # the open front: height, how far from the middle. Above the seam of the lapels it steps back under the collar
V_LOW, V_TOP, V_WIDE = 1.512, 1.545, .020      # the shirt's collar button
VEST_LOW, VEST_TOP, VEST_WIDE = 1.205, 1.50, .074      # the V of the vest
D_Z = ([0, .099, .608, 1.045, 1.166, 1.262, 1.358, 1.474, 2], [0, .098, .563, .963, 1.106, 1.221, 1.337, 1.474, 2]); DZ = lambda z: np.interp(z, *D_Z); ZD = lambda z: np.interp(z, D_Z[1], D_Z[0])      # from heights on the taller-legged man (Zeke's) to the same place on this one, and back

# ---- start: the finished body, its skeleton and its face
for o in list(bpy.data.objects): bpy.data.objects.remove(o, do_unlink=True)
for k in (bpy.data.meshes, bpy.data.materials, bpy.data.armatures):
    for m in list(k): k.remove(m)
with bpy.data.libraries.load(os.path.dirname(H_) + '/bases/work/man_slim.blend') as (a_, b_): b_.objects = list(a_.objects)
scene = bpy.context.scene
for o in b_.objects: scene.collection.objects.link(o)
arm = next(o for o in b_.objects if o.type == 'ARMATURE'); arm.name = 'Armature'; NAKED = next(o for o in b_.objects if o.type == 'MESH' and 'kin' in o.name and not o.name.startswith('Face')); NAKED.name = 'Naked'; face = next(o for o in b_.objects if o.type == 'MESH' and o.name.startswith('Face')); face.name = 'Face'
for o in (NAKED, face):
    for m in o.modifiers: m.show_viewport = m.show_render = False
gname = {g.index: g.name for g in NAKED.vertex_groups}; BW = {n: np.zeros(len(NAKED.data.vertices)) for n in gname.values()}
for v in NAKED.data.vertices:
    for g in v.groups: BW[gname[g.group]][v.index] = g.weight
ARM = ('upperarm', 'lowerarm', 'hand', 'index', 'middle', 'ring', 'pinky', 'thumb'); share = lambda s, names: sum((w for n, w in BW.items() if n.endswith(s) and n.split('_')[0] in names), np.zeros(len(NAKED.data.vertices)))
BP = points(NAKED)
for s_, g_ in (('_l', 1), ('_r', -1)): BP[:, 0] += g_ * BROAD * np.clip(share(s_, ARM) + .45 * share(s_, ('clavicle',)), 0, 1)
NAKED.data.vertices.foreach_set('co', BP.ravel()); NAKED.data.update()
bpy.context.view_layer.objects.active = arm; arm.hide_set(False); arm.select_set(True); bpy.ops.object.mode_set(mode='EDIT'); eb = arm.data.edit_bones
for b in eb:
    if b.name.split('_')[0] in ARM: b.use_connect = False
for b in eb:
    if b.name.split('_')[0] in ARM: d_ = V((BROAD if b.name.endswith('_l') or '_l_' in b.name or '_leaf_l' in b.name else -BROAD, 0, 0)); b.head = b.head + d_; b.tail = b.tail + d_
bpy.ops.object.mode_set(mode='OBJECT')
at = {b.name: np.array(b.head_local) for b in arm.data.bones}
S0, S1, S2 = at['upperarm_l'], at['lowerarm_l'], at['hand_l']; U = unit(S2 - S0); L1, L2 = float((S1 - S0) @ U), float((S2 - S0) @ U); sx = unit(np.cross(U, (0, 1., 0))); sx = sx if sx[2] > 0 else -sx; sy = np.cross(U, sx); sy = sy if sy[1] < 0 else -sy      # sx: up and out from the arm, sy: forward
def arm_mid(t): return np.stack([np.interp(t, [-.1, 0, L1, L2, L2 + .1], [q[c] for q in (S0 - U * .1, S0, S1, S2, S2 + U * .1)]) for c in range(3)], -1)

# ---- what follows which bone: cloth asks the skin it lies on, averaged over a hand's width so nothing creases
BN = list(BW); BM = np.stack([BW[n] for n in BN], 1); BM = BM / np.maximum(BM.sum(1, keepdims=True), 1e-9)
def asks(keep, wide=.022, n=28):
    idx = np.nonzero(keep)[0]; kd = KDTree(len(idx)); [kd.insert(V(BP[i]), k) for k, i in enumerate(idx)]; kd.balance()
    def w(p):
        out = np.zeros((len(p), len(BN)))
        for j, q in enumerate(p):
            f = kd.find_n(V(q), n); d = np.array([h[2] for h in f]); k = np.exp(-((d - d.min()) / wide) ** 2); out[j] = (BM[idx[[h[1] for h in f]]] * k[:, None]).sum(0) / k.sum()
        use_ = np.nonzero(out.max(0) > .004)[0]; return {BN[i]: out[:, i] for i in use_}
    return w
LEGW = ('thigh', 'calf', 'foot', 'ball'); arm_all = share('_l', ARM) + share('_r', ARM); _t = BP.copy(); _t[:, 0] = abs(_t[:, 0]); _out = (_t - S0) @ U; on_arm = (_out > .025) & (arm_all > .3)
_trunk = asks(~on_arm & (BP[:, 2] > .82) & (BP[:, 2] < 1.60) & (arm_all < .35)); _left, _right = [asks((g * BP[:, 0] > -.004) & (BP[:, 2] < 1.14) & (arm_all < .1), .030) for g in (1, -1)]; _jacket = asks((BP[:, 2] > .97) & (BP[:, 2] < 1.60) & (share('_l', ARM[2:]) + share('_r', ARM[2:]) < .3), .034, 40)
spine = _trunk
def legs(p):
    out = {}; m = p[:, 0] > 0
    for k, f in ((m, _left), (~m, _right)):
        if k.any():
            for n, v in f(p[k]).items(): out.setdefault(n, np.zeros(len(p)))[k] = v
    return out
def boots(p):      # stiff leather: the sole bends only at the ball
    x, y, z = p.T; left = (x > 0) * 1.; ball = (1 - step(-.120, -.070, y)) * (z < .17); shaft = step(.120, .200, z); out = {}
    for s, k in (('_l', left), ('_r', 1 - left)): out['ball' + s] = k * ball; out['foot' + s] = k * (1 - ball) * (1 - shaft); out['calf' + s] = k * (1 - ball) * shaft
    return out
def w_jeans(p):      # like the legs, but the hems lie on the boots and hang from the shins
    out = legs(p); z0 = np.zeros(len(p))
    for s in ('_l', '_r'): f = out.pop('foot' + s, z0) + out.pop('ball' + s, z0); out['calf' + s] = out.get('calf' + s, z0) + f * .75; out['foot' + s] = f * .25
    return out

w_left = lambda p: w_jeans(np.column_stack([np.maximum(p[:, 0], .03), p[:, 1:]]))      # straps of the left thigh: their inner side must not follow the right leg

# ---- the body as cloth feels it
NN = np.empty(len(BP) * 3, np.float32); NAKED.data.vertices.foreach_get('normal', NN); NN = NN.reshape(-1, 3).astype(float); FC = [tuple(p.vertices) for p in NAKED.data.polygons]
def felt(keep, ease=0.): q = BP + NN * (ease(BP) if callable(ease) else np.full(len(BP), ease))[:, None]; return BVHTree.FromPolygons([tuple(p) for p in q], [f for f in FC if all(keep[i] for i in f)])
trunk_mid = lambda z: np.stack([np.zeros(len(z)), np.interp(z, [.88, 1.02, 1.27, 1.44, 1.55, 1.62], [.018, .008, .006, .030, .048, .046]), z], -1)
FRONT, LEFT = (0, -1, 0), (1, 0, 0); no_arm = ~on_arm; Z_ = np.arange(.80, 1.625, .005)
T_SH = Form(felt(no_arm, .0035), trunk_mid, FRONT, LEFT, Z_, hull=.65, soft=3)
T_IN = Form(felt(no_arm, 0), trunk_mid, FRONT, LEFT, Z_, hull=0, soft=0)
T_NK = Form(felt(no_arm, 0), trunk_mid, FRONT, LEFT, Z_, hull=.85, soft=6)      # the neck without its hollows, for collars
def on_chest(a, z, out=0.): q = T_SH.at(a, z, out); return q[..., 0], q[..., 1]      # the shirt's surface, or so far outside it
edge_x = lambda z: np.interp(z, [r[0] for r in EDGE_AT], [r[1] for r in EDGE_AT]); v_edge = lambda z: V_WIDE * np.clip((np.asarray(z, float) - V_LOW) / (V_TOP - V_LOW), 0, 1.15) ** .85; vest_edge = lambda z: VEST_WIDE * np.clip((np.asarray(z, float) - VEST_LOW) / (VEST_TOP - VEST_LOW), 0, 1.2) ** .68
def bare(name, test, levels=1, push=0., weights=None):      # a piece of the body itself, smoother
    o = NAKED.copy(); o.data = NAKED.data.copy(); scene.collection.objects.link(o); o.modifiers.clear(); o.vertex_groups.clear(); c = np.array([p.center[:] for p in o.data.polygons]); keep = test(c); b = bmesh.new(); b.from_mesh(o.data); b.faces.ensure_lookup_table(); bmesh.ops.delete(b, geom=[f for f, k in zip(b.faces, keep) if not k], context='FACES')
    for v in b.verts: v.co -= v.normal * push
    b.to_mesh(o.data); b.free(); o.data.materials.clear(); o.data.materials.append(bpy.data.materials.get('flat') or bpy.data.materials.new('flat'))
    if levels: use(o, 'SUBSURF', levels=levels, boundary_smooth='PRESERVE_CORNERS')
    for u in list(o.data.uv_layers): o.data.uv_layers.remove(u)
    return done(o, name, None, SKIN, 'skin', None, both=False, weights=weights or asks(np.ones(len(BP), bool), .008, 6))
bare('throat', lambda c: (c[:, 2] > 1.475) & (abs(c[:, 0]) < .105), push=.0008)
def round_(zs, edge, form, out=0., m=133):      # rows round the trunk that leave a V open in front
    A = np.zeros((len(zs), m))
    for i, z in enumerate(zs): fine = np.linspace(0, math.pi / 2, 400); a0 = float(np.interp(edge(z), np.maximum.accumulate(form.at(fine, np.full(400, z), out)[..., 0]), fine)); A[i] = np.linspace(a0, 2 * math.pi - a0, m)
    return A, np.broadcast_to(np.asarray(zs)[:, None], A.shape)
def strip(L, r, n=3): L = np.asarray(L, float); t = unit(np.gradient(L, axis=0)); u = unit(np.cross(t, (.3, 1, .2))); v = np.cross(t, u); r = np.broadcast_to(r, len(L)); return loft([[p + (a * math.cos(k * 2 * math.pi / n) + b * math.sin(k * 2 * math.pi / n)) * q for k in range(n)] for p, a, b, q in zip(L, u, v, r)])

# ---- shirt: only its front is ever seen, between the vest and the collar
def shirt():
    A, Z = round_(np.r_[np.linspace(1.18, V_LOW, 50), np.linspace(V_LOW + .004, 1.530, 8)], v_edge, T_SH); G = T_SH.at(A, Z); f = folds(A, Z, [(-30, 1.47, -12, 1.40, .010, .004), (30, 1.46, 13, 1.39, .010, .004), (-26, 1.42, -10, 1.36, .010, .003), (27, 1.41, 11, 1.35, .010, .003)], .12); f[:, 0] = f[:, -1] = 0
    G = G + unit((G - T_SH.mid(Z.ravel()).reshape(G.shape)) * (1, 1, 0)) * f[..., None]; sheet(G, 'shirt', SHIRT, spine, thick=.0016, inside='c9ccd2', centre=(0, .01, 1.33), hide=lambda c, k: k == 2 and c[2] < V_LOW - .02 or abs(c[0]) > .100 or c[2] < 1.50 and (abs(c[0]) > .105 or c[1] > .05))
def smoother(R, times=10):      # along a collar, its ends kept
    for _ in range(times): R[:, 1:-1] = R[:, 1:-1] * .5 + (R[:, :-2] + R[:, 2:]) * .25
    return R
def lifted(P, tree, gap, form=T_SH, times=3):      # cloth that lies on other cloth: no point closer to it than gap
    P = P.copy(); Q = P.reshape(-1, 3); mid = form.mid(Q[:, 2])
    for _ in range(times):
        for i, p in enumerate(Q):
            q, n, _k, far = tree.find_nearest(V(p))
            if q is None or far > .05: continue
            n = np.array(n); n = n if n @ (p - mid[i]) > 0 else -n; d = (p - np.array(q)) @ n
            if d < gap: Q[i] = p + n * (gap - d)
    return P
def pushed(P, form, gap, most=.02):      # the same against a Form, straight outward
    z = P[..., 2].ravel(); q = P.reshape(-1, 3) - form.mid(z); r = np.hypot(q[:, 0], q[:, 1]); need = np.clip(form.r(np.arctan2(q[:, 0], -q[:, 1]) % (2 * math.pi), z) + gap - r, 0, most); return P + (q * (1, 1, 0) / np.maximum(r, 1e-6)[:, None] * need[:, None]).reshape(P.shape)
def on_form(form, x, z, out=0.): a = np.linspace(0, math.pi / 2, 300); q = form.at(a, np.full(300, z), out); return np.array([np.interp(abs(x), np.maximum.accumulate(q[:, 0]), q[:, k]) for k in range(3)]) * (math.copysign(1, x), 1, 1)      # the place on it that is seen from the front at x, z
def all_of(form, z0, z1, out=0., n=181): zs = np.arange(z0, z1, .004); A, Z = np.meshgrid(np.linspace(0, 2 * math.pi, n), zs); P = form.at(A, Z, out); return BVHTree.FromPolygons([tuple(p) for p in P.reshape(-1, 3)], [(i * n + j, i * n + j + 1, (i + 1) * n + j + 1, (i + 1) * n + j) for i in range(len(zs) - 1) for j in range(n - 1)])      # one whole surface to lay things on
SHIRT_TIP, SHIRT_FOLD, SHIRT_DROP, SHIRT_RUN, SHIRT_ROLL = (.050, 1.462), [1.5400, 1.5590, 1.5750, 1.5910, 1.6010, 1.6050], .036, .015, .0085      # the shirt's collar. Its points: how far from the middle, how high. How high it stands round the neck (at 4, 25, 50, 90, 130 and 180 degrees from the front). How far its leaf falls, how far it leans out while falling (much of it, and the collar lies flat on the shoulders), and how round the fold is
def shirt_collar():      # a band that stands up round the neck, and a leaf folded over it that falls steeply. Its two halves meet over the knot and run down into long sharp points
    A_ = np.radians(np.linspace(4, 356, 149)); w = np.degrees(np.minimum(A_, 2 * math.pi - A_)); sg = np.sign(np.sin(A_))[:, None] * (1, 0, 0) + (0, 1, 1); top = np.interp(w, [4, 25, 50, 90, 130, 180], SHIRT_FOLD); top = np.convolve(np.pad(top, 6, 'edge'), np.ones(13) / 13, 'valid'); F = T_NK.at(A_, top, np.interp(w, [4, 50, 180], [.0110, .0075, .0070])); F = smoother(F[None], 6)[0]
    out = unit((F - (0, .046, 0)) * (1, 1, 0)); E = F + out * SHIRT_RUN - (0, 0, SHIRT_DROP); tip = on_form(T_SH, *SHIRT_TIP, .0075); turn = 80; E1 = np.array([np.interp(turn, w[:75], E[:75, k]) for k in range(3)]); s = np.clip((w - 4) / (turn - 4), 0, 1)[:, None]; E = np.where(s < 1, (tip + (E1 - tip) * s + (0, -.010, -.007) * np.sin(math.pi * s)) * sg, E); under = all_of(T_SH, 1.40, 1.60)
    rows = [F * (1, 1, 0) + (0, 0, 1) * (top - .034 * (1 - k))[:, None] - out * .0034 * (1 - k ** 3) for k in np.linspace(0, 1, 6)[:-1]]
    for k in np.linspace(0, 1, 22) ** 1.25: rows.append(lifted(F + (E - F) * k + out * (SHIRT_ROLL * math.sin(math.pi * k ** .62) ** .7 * (.75 + .25 * step(4, 30, w)))[:, None] + (0, 0, .0016 * math.sin(math.pi * min(1, k * 5))), under, .0045 * min(1, k * 4), T_SH) if k else F)
    R = np.array(rows); R[5:] = smoother(R[5:], 4); sheet(R, 'shirt_collar', SHIRT, spine, thick=.0030, inside='c9ccd2', centre=(0, .045, 1.50)); return R[5:]
def tree_over(G): n, m = G.shape[:2]; return BVHTree.FromPolygons([tuple(p) for p in G.reshape(-1, 3)], [(i * m + j, i * m + j + 1, (i + 1) * m + j + 1, (i + 1) * m + j) for i in range(n - 1) for j in range(m - 1)])      # only the outer face of a piece, for what lies on it
shirt(); SCG = shirt_collar(); SH = tree_of('shirt')
def seen(T, x, z, back=False): h = T.ray_cast(V((x, .5 if back else -.5, z)), V((0, -1 if back else 1, 0))); n = np.array(h[1]); return np.array(h[0]), n if n[1] * (1 if back else -1) > 0 else -n

# ---- the red tie: a firm knot, a dent below it, and a blade that goes into the vest
def tie():
    R = []
    for z, w, th in ((1.532, .0135, .010), (1.528, .0170, .0135), (1.515, .0165, .0155), (1.500, .0135, .0145), (1.490, .0112, .0120), (1.486, .0095, .008)):
        y = seen(SH, 0, min(z, 1.508))[0][1] + (min(z, 1.508) - z) * -.55; R.append([(math.cos(a) * w * (1 + .10 * math.sin(a) ** 2), y - .0010 - max(0, math.sin(a)) * th + (.003 if math.sin(a) < -.1 else 0), z + .0016 * math.cos(a)) for a in np.linspace(0, 2 * math.pi, 20, endpoint=False)])
    done(loft(R), 'tie_knot', None, TIE, 'cloth', None, both=False, weights=spine); G = []
    for z in np.linspace(1.491, 1.205, 50):
        w = np.interp(z, [1.205, 1.36, 1.46, 1.491], [.040, .034, .0235, .0125]); x = np.linspace(-1, 1, 21); y = seen(SH, 0, z)[0][1]; dent = .0050 * np.exp(-(x / .30) ** 2) * step(1.40, 1.48, z); G.append(np.stack([x * w + .0022 * math.sin(z * 22), y - np.interp(z, [1.25, 1.32], [.0018, .0046]) - np.interp(z, [1.25, 1.32], [.0016, .0048]) * (1 - x ** 2) + dent + .006 * x ** 2 * (w / .04) ** 2, np.full(21, z)], 1))
    sheet(np.array(G), 'tie', TIE, spine, thick=.0022, inside='6e1620', centre=(0, .05, 1.35))
tie()

# ---- the vest: black, gold along its edges, five buttons, two points below
VEST_LAP, VEST_LIFT = .014, .0036      # his left front lies so far over the right one, and so high above it
vest_x = lambda z: -VEST_LAP + (VEST_WIDE + VEST_LAP) * np.clip((np.asarray(z, float) - VEST_LOW + .016) / (VEST_TOP - VEST_LOW + .016), 0, 1.2) ** .74      # the front edge of each half: straight down past the middle, then the V
def vest():      # two fronts, buttoned one over the other
    zs = np.r_[np.linspace(1.000, VEST_LOW - .020, 56), np.linspace(VEST_LOW - .017, 1.535, 60)]; out = lambda z: .0062 + .0060 * step(1.10, 1.00, z); both_ = []
    for g, name in ((1, 'vest'), (-1, 'vest_under')):
        m = 74; A = np.zeros((len(zs), m)); fine = np.linspace(-math.pi / 2, math.pi / 2, 600)
        for i, z in enumerate(zs): a0 = float(np.interp(vest_x(z), np.maximum.accumulate(T_SH.at((g * fine) % (2 * math.pi), np.full(600, z), out(z))[..., 0] * g), fine)); A[i] = g * np.r_[a0 + np.linspace(0, .16, 14)[:-1], np.linspace(a0 + .16, math.pi, m - 13)]
        A = A % (2 * math.pi); Z = np.broadcast_to(zs[:, None], A.shape); G = T_SH.at(A, Z, out(Z)); G[..., 1] -= .0055 * np.exp(-(G[..., 0] / .050) ** 4) * (G[..., 1] < 0) * step(1.16, 1.22, Z) * step(1.40, 1.33, Z)
        f = folds(A, Z, [(-62, 1.13, -18, 1.10, .010, .0035), (60, 1.14, 18, 1.105, .010, .0035), (-50, 1.18, -14, 1.16, .009, .0028), (50, 1.19, 14, 1.165, .009, .0028)], .12); d = G[..., 0] * g + VEST_LAP; f = f * step(.004, .030, G[..., 0] * g - vest_x(Z)) + (VEST_LIFT * step(.052, .030, d) * step(VEST_LOW + .05, VEST_LOW, Z) if g > 0 else 0)
        G = G + unit((G - T_SH.mid(Z.ravel()).reshape(G.shape)) * (1, 1, 0)) * f[..., None]; G[..., 2] -= step(1.065, 1.000, Z) * (G[..., 1] < .02) * .027 * np.interp(d, [0, .010, .034, .046, .135, .17], [.10, .30, .96, 1, .1, 0])      # each half ends in a point of its own
        sheet(G, name, VEST, spine, thick=.0024, inside='5b2c30', centre=(0, .01, 1.25), hide=lambda c, k: c[2] > 1.10 and (abs(c[0]) > edge_x(c[2]) + .036 or c[1] > .05) or c[2] <= 1.10 and (abs(c[0]) > edge_x(c[2]) + .030 or c[1] > .02) or k == 2 and 1.02 < c[2] < VEST_LOW - .05); both_.append(G)
    return both_
VG, VR = vest(); VT = tree_of('vest', 'vest_under')
def piping(name, E, r=.0017, colour=GOLD): done(strip(E, r, 6), name, None, colour, 'metal', None, both=False, weights=spine)
def hem(G): k_ = np.nonzero(G[0, :, 1] < 0)[0]; return G[0][k_]
piping('vest_line', np.vstack([hem(VG)[::-1], VG[1:, 0]]) + (0, -.0014, 0)); _r = VR[VR[:, 0, 2] > VEST_LOW - .012][:, 0]; piping('vest_line2', _r + (0, -.0014, 0)); piping('vest_hem', hem(VR) + (0, -.0014, 0))      # gold runs along every edge, so one sees which half lies on top
for i, z in enumerate((1.180, 1.130, 1.080, 1.030)):
    p, d = seen(VT, 0, z); done(turned([(0, .0070), (.45, .0082), (.75, .0080), (.80, .0055), (1, .0050)], p - d * .001, p + d * .0038, 16), f'button{i}', None, GOLD, 'metal', None, both=False, weights=spine)
    h = [seen(VT, x, z) for x in np.linspace(-.0115, -.004, 5)]; done(strip([a + b * .0004 for a, b in h], .0008, 6), f'buttonhole{i}', None, '8a6a35', 'cloth', None, both=False, weights=spine)
BOX = lambda a, b: [(-a, b), (a, b), (a, -b), (-a, -b)]; tilted = lambda q, deg: [(a * math.cos(math.radians(deg)) - b * math.sin(math.radians(deg)), a * math.sin(math.radians(deg)) + b * math.cos(math.radians(deg))) for a, b in q]
p, d = seen(VT, .066, 1.092); patch('vest_pocket_l', VT, tilted(BOX(.024, .0055), 8), p, -d, (1, 0, 0), (0, 0, 1), .0030, '2f2e37', 'cloth', spine, .0010, True, rows=(.8, .4), smooth=2)
# the chain of his watch: from the third button to the pocket, in two bows
def ring(c, a, b, l, w, r, name, weights, n=10, k=5):      # one link: long way a, wide way b
    c, a = np.array(c), unit(np.array(a)); b = unit(b - a * (b @ a)); d = np.cross(a, b); R = []
    for i in range(n): q = 2 * math.pi * i / n; o = a * math.cos(q) * l + b * math.sin(q) * w; e = unit(a * math.cos(q) * w + b * math.sin(q) * l); R.append([c + o + (e * math.cos(2 * math.pi * j / k) + d * math.sin(2 * math.pi * j / k)) * r for j in range(k)])
    done(raw(name, [p for x in R for p in x], [(i * k + j, i * k + (j + 1) % k, ((i + 1) % n) * k + (j + 1) % k, ((i + 1) % n) * k + j) for i in range(n) for j in range(k)]), name, None, GOLD, 'metal', None, both=False, weights=weights)
def chain(name, line_, out, l, w, r, weights):      # out: which way is away from the body at each point
    L = curve(line_, 400); s = np.r_[0, np.cumsum(np.linalg.norm(np.diff(L, axis=0), axis=1))]; n = int(s[-1] / (l * 1.55)); t = unit(np.gradient(L, axis=0))
    for i in range(n): q = (i + .5) / n * s[-1]; c = np.array([np.interp(q, s, L[:, k]) for k in range(3)]); d = np.array([np.interp(q, s, t[:, k]) for k in range(3)]); o = np.array(out(c), float); sd = np.cross(d, o); ring(c, d, unit(sd) + unit(o) * (.45 if i % 2 else -.45), l, w, r, name, weights)
def watch():
    a, b = np.array((.004, 0, 1.128)), np.array((.060, 0, 1.095))
    for n_, sag in ((0, .030), (1, .016)):
        L_ = []
        for t in np.linspace(0, 1, 15): q = a + (b - a) * t - (0, 0, sag * 4 * t * (1 - t)); p, d = seen(VT, q[0], q[2]); L_.append(p + d * .0034)
        chain(f'watch{n_}', L_, lambda c: (c[0] * .6, -1, 0), .0044, .0030, .0010, spine)
watch()

# ---- trousers: dark wool with a pressed crease, falling straight onto the boots
M_Z = lambda z: np.interp(z, [0, .119, .526, .86, 1.062, 1.2], [0, .105, .606, .962, 1.098, 1.24])
LEG_FOLDS = [(a, M_Z(b), c, M_Z(d), w * 1.1, h * .55) for a, b, c, d, w, h in [(25, .895, 78, .840, .013, .008), (-38, .900, 24, .865, .013, .008), (12, .850, 60, .805, .011, .006), (200, .885, 150, .845, .014, .008), (165, .815, 118, .785, .012, .006), (140, .575, 215, .550, .012, .008), (205, .535, 135, .508, .013, .009), (145, .487, 220, .468, .012, .008), (240, .600, 300, .575, .010, .006), (58, .425, 122, .395, .013, .007), (30, .705, 72, .650, .012, .005), (-70, .74, -40, .67, .012, .005), (-25, .440, 35, .415, .012, .006), (95, .330, 160, .300, .013, .007), (-20, .250, -95, .215, .014, .009), (15, .215, 100, .175, .014, .010), (130, .225, 205, .190, .014, .010), (-10, .165, -90, .135, .013, .011), (30, .140, 110, .112, .013, .010), (150, .150, 235, .118, .013, .010), (-160, .200, -95, .240, .012, .007)]]
leg_mid = lambda z: np.stack([np.interp(ZD(z), [0, .42, .60, .95, 1.13], [.097, .095, .091, .088, .088]), np.interp(ZD(z), [0, .25, .42, .62, .95, 1.13], [.046, .046, .042, .024, .015, .010]), z], -1)
def half_plane(c, D, reach): d = np.full(len(D), reach); m = D[:, 0] < -1e-4; d[m] = np.minimum(reach, (c[0] - .0004) / -D[m, 0]); return d
LZ = np.arange(.03, 1.066, .006); ease = lambda p: np.interp(ZD(p[:, 2]), [.10, .45, .62, .85, .98, 1.09], [.012, .010, .0095, .0090, .0062, .0035]) + LEG_ROOM * np.interp(ZD(p[:, 2]), [.10, .30, .62, .90, 1.00, 1.06], [.6, .8, 1, 1, .5, 0])
LEGF = Form(felt((BP[:, 0] > -.0005) & (arm_all < .1) & (BP[:, 2] > .085), ease), leg_mid, FRONT, LEFT, LZ, hull=.45, soft=2, limit=half_plane, reach=.26)
LEGF.R[LZ < .135] = LEGF.R[int(np.searchsorted(LZ, .135))]; _i = int(np.searchsorted(LZ, .41)); _A = np.arange(LEGF.n) * 2 * math.pi / LEGF.n; _tube = np.stack([LEGF.R[_i] * np.sin(_A), LEGF.R[_i] * np.cos(_A)], 1)
for i in range(_i): q = 1 - step(.10, .41, LZ[i]); LEGF.R[i] = np.maximum(LEGF.R[i], LEGF.R[_i] * (1 - q) + (.0665 + LEG_ROOM * .6 + .018 * np.cos(_A) ** 2 + .009 * np.clip(-np.cos(_A), 0, 1)) * q)      # below the calf the cloth falls straight
LEGF.smooth(2)
def hem_at(F): f = np.cos(F); return np.where(f > 0, .036 + .050 * np.maximum(f, 0) ** 1.4, .036 - .012 * np.abs(f))      # it rides up over the boot
def join(obs, name):
    v, f = [], []
    for o in obs: k = len(v); v += [tuple(p) for p in points(o)]; f += [tuple(i + k for i in p.vertices) for p in o.data.polygons]; bpy.data.objects.remove(o)
    return raw(name, v, f)
def trousers(g):      # Z: the height on the taller man, for which all of this was drawn
    m = 112; F_ = np.arange(m) * 2 * math.pi / m; zs = np.r_[np.linspace(1.105, .960, 30), np.linspace(.954, .700, 50), np.linspace(.695, .520, 44), np.linspace(.514, .036, 80)]; F2, Z = np.broadcast_to(F_, (len(zs), m)), np.broadcast_to(zs[:, None], (len(zs), m)); low = DZ(Z); G = LEGF.at(F2, low); C = leg_mid(low.ravel()).reshape(G.shape); out = unit((G - C) * (1, 1, 0))
    f = folds(F2, Z, LEG_FOLDS); far_ = (F2 + math.pi) % (2 * math.pi) - math.pi; crease = np.exp(-(np.abs(far_) / .13) ** 1.3) + .8 * np.exp(-(np.abs(np.abs(far_) - math.pi) / .13) ** 1.3); f = f * (1 - .6 * np.clip(crease, 0, 1)) + .0050 * crease * step(.08, .20, Z) * step(.98, .82, Z); f = np.where((G[..., 0] < .014) & (Z > .90), 0, f)
    G = G + out * f[..., None]; G[..., 2] = low + (hem_at(F2) - .036) * (1 - step(.05, .26, Z)); G[..., 0] = np.maximum(G[..., 0], np.where(Z > .975, 0, .0025))
    for i in np.nonzero(zs > .965)[0]:      # both halves meet in the middle, front and back, without a notch
        k = np.nonzero(G[i, :, 0] < .0075)[0]
        if len(k) > 2: G[i, k[0], 1] = 1.5 * G[i, k[0] - 1, 1] - .5 * G[i, k[0] - 2, 1]; G[i, k[-1], 1] = 1.5 * G[i, (k[-1] + 1) % m, 1] - .5 * G[i, (k[-1] + 2) % m, 1]; G[i, k, 0] = 0
    nm = 'l' if g > 0 else 'r'; G = G * (g, 1, 1); sheet(G, 'trousers_' + nm, WOOL, w_jeans, closed=True, skip=lambda c_: abs(c_[0]) < .0010 and c_[2] > DZ(.97)); e = G[-1]; cc = e.mean(0); inn = e + (cc - e) * .10; sheet(np.array([e, inn + (0, 0, .001), inn + (0, 0, .012)]), 'hem_' + nm, '2a2930', w_jeans, closed=True, centre=tuple(cc + (0, 0, .2)))
trousers(1); trousers(-1)
LEGS = tree_of('trousers_l', 'trousers_r')
belt = band('belt', LEGS, (0, .010, BELT_Z), (0, 0, 1), (0, -1, 0), .0150, .0045, BELT, 'leather', fixed('pelvis'), n=88, reach=.26, tight=14)
for i, a in enumerate((34, -34, 80, -80)):
    p, d = belt(a); t = np.cross((0, 0, 1), d); done(loft([[p + t * i_ * .0052 + d * j_ + np.array((0, 0, z)) for i_, j_ in ((-1, -.004), (1, -.004), (1, .0026), (-1, .0026))] for z in (-.021, .020)]), f'loop{i}', None, WOOL, 'cloth', .0012, 1, both=False, weights=fixed('pelvis'))
p, d = belt(0); frame_piece('buckle', p - d * .001, d, (0, 0, 1), .0230, .0185, .0045, .0058, GOLD, fixed('pelvis'))

# ---- laced boots of worn leather
FY = .016; FOOT = [(.104, .026, .074), (.098, .038, .104), (.083, .046, .124), (.054, .049, .136), (.022, .050, .140), (-.012, .050, .132), (-.048, .051, .112), (-.084, .053, .092), (-.116, .055, .080), (-.144, .0535, .073), (-.166, .047, .065), (-.182, .035, .055), (-.190, .019, .043)]      # from heel to toe: y, half width, how high
FT = np.array(FOOT)[::-1].copy(); FT[:, 0] += FY; foot_x = lambda y: .094 + .09 * (.05 - np.minimum(y, .076)) * step(.09, -.015, y)
def foot_ring(y, grow=0., low=.024, n=26): w, t = np.interp(y, FT[:, 0], FT[:, 1]) + grow, np.interp(y, FT[:, 0], FT[:, 2]) + grow; a = np.linspace(0, math.pi, n); e = .74; return [(foot_x(y) + w * np.sign(math.cos(k)) * abs(math.cos(k)) ** e, y, low + (t - low) * abs(math.sin(k)) ** (e * 1.1)) for k in a]
ys = np.r_[np.linspace(.104, .084, 7), np.linspace(.073, -.150, 30), np.linspace(-.158, -.190, 9)] + FY; done(loft([foot_ring(y) for y in ys]), 'boot_l', None, BOOT, 'boot', None, weights=boots)
yc = np.r_[-.124, -.1245, np.linspace(-.128, -.156, 7), np.linspace(-.164, -.1915, 9)] + FY; done(loft([foot_ring(y, .0008 if i == 0 else .0032 - (.001 if y < -.178 + FY else 0)) for i, y in enumerate(yc)]), 'toecap_l', None, SUEDE, 'boot', None, weights=boots)
yh = np.r_[np.linspace(.1055, .084, 7), np.linspace(.076, .046, 6), .0425, .042] + FY; done(loft([[(x_, y_, min(z_, .024 + (z_ - .024) * .74)) for x_, y_, z_ in foot_ring(y, .0030 if i < len(yh) - 1 else .0005)] for i, y in enumerate(yh)]), 'counter_l', None, SUEDE, 'boot', None, weights=boots)      # the stiff heel piece
def shaft():
    m = 44; As = np.arange(m) * 2 * math.pi / m; G = np.array([np.stack([*oval(As, .0455, -.022 + FY, .088 + FY, .92, .0945), np.full(m, z)], 1) for z in np.linspace(.098, .235, 12)]); sheet(G, 'shaft_l', BOOT, boots, closed=True, thick=.004, inside='2b2422', both=True, kind='boot'); band('shaft_pad_l', tree_of('shaft_l'), (.0945, .049, .222), (0, 0, 1), (0, -1, 0), .010, .0040, '3a2519', 'boot', boots, True, n=36, reach=.09)
shaft(); BT = tree_of('boot_l', 'toecap_l')
def sole(name, y0, y1, z0, z1, grow, colour, w=.0015):
    q = np.linspace(y0, y1, 28) + FY; o = [(foot_x(y) + np.interp(y, FT[:, 0], FT[:, 1]) + grow, y) for y in q] + [(foot_x(y) - np.interp(y, FT[:, 0], FT[:, 1]) - grow, y) for y in q[::-1]]; return done(slab(o, 'z', z0, z1), name, None, colour, 'sole', w, 1, weights=boots)
sole('sole_edge_l', .107, -.194, .020, .030, .0048, '6b4a33'); sole('heel_l', .107, .038, .0, .021, .0036, SOLE); sole('tread_l', .010, -.193, .0, .021, .0030, SOLE)
def on_boot(x, y, lift=0.): h = BT.ray_cast(V((x, y, .3)), V((0, 0, -1))); n = np.array(h[1]); n = n if n[2] > 0 else -n; return np.array(h[0]) + n * lift, n
def laces():
    Y = np.linspace(-.102, -.038, 6) + FY
    for g_ in (-1, 1):      # the two leather flaps the laces pull together, with an eyelet at each
        R = []
        for y in np.linspace(-.110, -.022, 14) + FY: R.append([on_boot(foot_x(y) + g_ * x, y, h)[0] for x, h in ((.0095, 0), (.0095, .0030), (.0150, .0034), (.0240, .0030), (.0300, .0024), (.0300, -.001))])
        done(loft(R), f'flap{"a" if g_ < 0 else "b"}_l', None, SUEDE, 'boot', None, weights=boots)
    P = [[on_boot(foot_x(y) + g_ * .0165, y, .0052 if g_ else .0042) for g_ in (-1, 0, 1)] for y in Y]
    for i, r in enumerate(P):
        for g_, k in ((0, 'a'), (2, 'b')): c, n = r[g_]; done(turned([(0, .0034), (.6, .0034), (1, .0024)], c - n * .0026, c - n * .0004, 8), f'eyelet{k}{i}_l', None, GOLD, 'metal', None, weights=boots)
    for i in range(5):
        for a, b, k in ((0, 2, 'a'), (2, 0, 'b')): done(strip(curve([P[i][a][0], (P[i][1][0] + P[i + 1][1][0]) / 2 + (0, 0, .0022 if k == 'a' else .0008), P[i + 1][b][0]], 8), .0019, 6), f'lace_{k}{i}_l', None, '2a1a12', 'dark', None, weights=boots)
laces()

# ---- the tweed jacket, worn open: soft padded shoulders, lightly shaped at the waist, ending below the seat
T_JK = Form(felt(no_arm, lambda p: CHEST_ROOM + (HIP_ROOM - CHEST_ROOM) * step(1.12, .99, p[:, 2])), trunk_mid, FRONT, LEFT, Z_, hull=1., soft=3); _c = int(np.searchsorted(Z_, 1.355))
for i in range(_c - 1, -1, -1): T_JK.R[i] = np.maximum(T_JK.R[i], T_JK.R[i + 1] * float(np.interp(Z_[i], [.85, 1.03, 1.10, 1.34], [1 + FLARE, 1 + FLARE * .5, .9975, .9965])))      # it falls from the chest, is drawn in at the waist and lies over the hips
T_JK.smooth(4)
COAT, COAT_Z = [40, 74, 108, 150, 210, 252, 286, 320], (1.330, 1.090, HEM_Z)      # bones the game swings by itself. Angles: 0 front, 90 his left
def w_jacket(p):
    z = ZD(p[:, 2]); out = _jacket(p); zero = np.zeros(len(p)); low = out.pop('pelvis', zero) + out.pop('spine_01', zero)
    for k in [k for k in out if k.startswith(('thigh', 'lowerarm', 'hand', 'Head'))]: low = low + out.pop(k)
    out['spine_02'] = out.get('spine_02', zero) + low; low_ = step(1.20, 1.08, z) * .45; free = step(1.300, 1.09, z) * .95 * (1 - .5 * low_) * (1 - .55 * step(.05, .11, p[:, 1])) * (1 - sum(out.get(k, zero) for k in ('upperarm_l', 'upperarm_r'))); second = step(1.230, 1.050, z); out['spine_02'] = out['spine_02'] - low * low_; out['pelvis'] = low * low_
    out = {k: v * (1 - free) for k, v in out.items()}; a = np.clip(np.degrees(np.arctan2(p[:, 0], -p[:, 1] + .01)) % 360, COAT[0], COAT[-1])
    for i in range(len(COAT)):
        near = np.maximum(0, np.where(a <= COAT[i], 1 - (COAT[i] - a) / (COAT[i] - COAT[i - 1] if i else 99), 1 - (a - COAT[i]) / (COAT[i + 1] - COAT[i] if i < len(COAT) - 1 else 99))); near = near * near * (3 - 2 * near); out[f'coat{i}_1'] = free * near * (1 - second); out[f'coat{i}_2'] = free * near * second
    back_ = step(.015, .070, p[:, 1]); hips = .75 * step(1.19, 1.06, z) * back_ * (1 - .55 * step(1.02, .93, z)); front = FRONT_HIPS * step(1.31, 1.17, z) * (1 - .7 * step(1.03, .95, z)) * (1 - back_); waist = front * step(1.11, 1.21, z); hips = hips + front; out = {k: v * (1 - hips) for k, v in out.items()}; out['pelvis'] = out.get('pelvis', 0) + hips - waist; out['spine_01'] = waist; return on_shoulder(p, out)
_skin = asks(np.ones(len(BP), bool), .012, 12)
def on_shoulder(p, w):      # on top of the shoulder cloth goes exactly where the muscle below it goes, or it caves in when the arm hangs
    q = np.stack([abs(p[:, 0]), p[:, 1], p[:, 2]], 1); t = (q - S0) @ U; m = step(-.035, .015, (q - S0) @ sx) * step(.095, .135, q[:, 0]) * (1 - step(.11, .19, t)); s = _skin(p); return {k: w.get(k, 0) * (1 - m) + s.get(k, 0) * m for k in {*w, *s}}
def w_sleeve(p):      # near the shoulder like the jacket, then along the arm alone
    w = w_jacket(p); q = p * (1, 1, 1); t = (q - S0) @ U; on_ = step(.01, .09, t); el = step(L1 - .050, L1 + .050, t); k = {n: v * (1 - on_) for n, v in w.items()}; k['upperarm_l'] = k.get('upperarm_l', 0) + on_ * (1 - el); k['lowerarm_l'] = on_ * el; return on_shoulder(p, k)
bpy.context.view_layer.objects.active = arm; arm.hide_set(False); arm.select_set(True); bpy.ops.object.mode_set(mode='EDIT'); eb = arm.data.edit_bones
for i_, a_ in enumerate(COAT):
    ring_ = [V(T_JK.at(math.radians(a_), z_)) for z_ in COAT_Z]; last = eb['spine_02']
    for k_ in (0, 1): b = eb.new(f'coat{i_}_{k_ + 1}'); b.head, b.tail, b.parent, last = ring_[k_], ring_[k_ + 1], last, b
bpy.ops.object.mode_set(mode='OBJECT')
J_FOLDS = [(128, 1.43, 146, 1.32, .012, .005), (112, 1.39, 134, 1.26, .011, .005), (70, 1.42, 58, 1.33, .011, .0045), (86, 1.40, 70, 1.27, .012, .005), (62, 1.16, 100, 1.11, .013, .0045), (70, 1.10, 108, 1.07, .013, .004), (150, 1.13, 196, 1.10, .013, .004)]; J_FOLDS += [(-a, b - .012, -c + 6, d + .010, w, h * .9) for a, b, c, d, w, h in J_FOLDS]
FLUTES = [(58, 9, .004), (92, 9, .006), (122, 9, .006), (160, 11, .004)]      # soft waves below the waist: angle, how wide, how deep at the hem
def jacket():
    m = 201; zs = np.r_[np.linspace(HEM_Z, 1.425, 116), np.linspace(1.430, 1.500, 18), np.linspace(1.503, 1.566, 24)]; G = np.zeros((len(zs), m, 3))
    for i, z in enumerate(zs):
        P = T_JK.at(np.linspace(0, math.pi, 500), np.full(500, z)); x, y = P[:, 0], P[:, 1]; xe = min(float(edge_x(z)), x.max() * .84); k = max(1, int(np.argmax(x > xe))); x, y = np.r_[xe, x[k:]], np.r_[np.interp(xe, x[k - 1:k + 1], y[k - 1:k + 1]), y[k:]]; s_ = np.r_[0, np.cumsum(np.hypot(np.diff(x), np.diff(y)))]; t = np.linspace(0, s_[-1], m // 2 + 1); h = np.stack([np.interp(t, s_, x), np.interp(t, s_, y), np.full(len(t), z)], 1); h[-1, 0] = 0; G[i] = np.vstack([h[:-1], h[::-1] * (-1, 1, 1)])
    q = G * (1, 1, 0) - (0, .012, 0); ang = np.degrees(np.arctan2(q[..., 0], -q[..., 1])); z = G[..., 2]; near_ = np.abs(G[..., 0]) - edge_x(z); f = folds(np.radians(ang), z, J_FOLDS, .15) * step(0, .05, near_); low = step(1.10, .87, z); wave = np.zeros(z.shape)
    for g in (1, -1):
        for a_, w_, h_ in FLUTES: c_ = a_ + (4 if g < 0 else 0) + 3 * np.sin(z * 12 + a_); d_ = ang * g - c_; wave += h_ * (np.exp(-(d_ / w_) ** 2) - .45 * np.exp(-((d_ - 1.5 * w_) / w_) ** 2)) * low
    front_ = G[..., 1] < .01; lap = step(.060, 0, near_) * front_; G = G + unit(q) * (f + wave)[..., None]; G[..., 1] -= .012 * lap * step(1.20, 1.00, z)
    split = np.exp(-np.abs(G[..., 0]) / .012) * (G[..., 1] > .05) * step(1.00, .90, z); G[..., 1] += .006 * split      # the vent behind
    G[..., 2] += (.004 * np.sin(np.radians(ang) * 3.1 + .8) - .25 * wave) * step(HEM_Z + .12, HEM_Z, z); sheet(G, 'jacket', TWEED, w_jacket, thick=.0032, inside=LINING, hide=lambda c, k: k == 2 and c[2] > 1.10 and abs(c[0]) > .118 or c[2] > 1.515 and math.hypot(c[0], c[1] - .046) < .098 and c[2] > 1.515 + .030 * step(.070, .110, c[1])); return G
JG = jacket(); JT = tree_of('jacket')

# sleeves: cut over the real arm, a little room inside, folds at the elbow and pushed up at the wrist
S_FOLDS = [(a, b * .92, c, d * .92, w * 1.1, h * .55) for a, b, c, d, w, h in [(100, 0.07, 175, 0.115, 0.0126, 0.0100), (75, 0.14, 150, 0.172, 0.0117, 0.0100), (-100, 0.1, -170, 0.13, 0.0126, 0.0110), (60, 0.215, 140, 0.232, 0.0117, 0.0120), (170, 0.205, 240, 0.226, 0.0108, 0.0120), (150, 0.25, 95, 0.275, 0.0117, 0.0125), (200, 0.265, 268, 0.288, 0.0117, 0.0115), (20, 0.29, 85, 0.322, 0.0117, 0.0115), (-15, 0.325, -85, 0.302, 0.0117, 0.0115), (105, 0.345, 170, 0.368, 0.0117, 0.0115), (-110, 0.355, -175, 0.38, 0.0117, 0.0115), (30, 0.395, 100, 0.418, 0.0108, 0.0115), (-30, 0.41, -100, 0.425, 0.0108, 0.0105), (110, 0.432, 200, 0.445, 0.009, 0.0090), (-60, 0.15, -140, 0.185, 0.011, 0.009), (160, 0.31, 230, 0.335, 0.011, 0.009), (10, 0.18, 70, 0.205, 0.011, 0.008), (-160, 0.255, -100, 0.28, 0.011, 0.01)]]
S_END = L2 - .020; TS = np.linspace(-.080, S_END + .004, 84); _at = np.arange(.03, L2 + .012, .006)
SLF = Form(felt((BP[:, 0] > 0) & (arm_all > .2) & ((_t - S0) @ U < L2 + .03), .0085), arm_mid, sx, sy, _at, hull=1., soft=5, reach=.16)
SLF.R = np.maximum(SLF.R, 1 / np.sqrt((np.cos(np.arange(SLF.n) * 2 * math.pi / SLF.n)[None] / np.interp(_at, [.05, .25, L2], [.049, .0465, .0410])[:, None]) ** 2 + (np.sin(np.arange(SLF.n) * 2 * math.pi / SLF.n)[None] / np.interp(_at, [.05, .25, L2], [.057, .052, .0450])[:, None]) ** 2)); SLF.smooth(3)
arm_c = lambda t: arm_mid(t)
_ts = np.linspace(.10, -.10, 81); _dir = np.array([unit(lerp(U, unit(np.array((1., -.06, -.34))), float(step(.10, -.015, k)))) for k in _ts]); _mid = arm_mid(np.array(.10)) + np.vstack([np.zeros(3), np.cumsum(-(_dir[1:] + _dir[:-1]) / 2 * .0025, 0)])      # near the shoulder the sleeve turns in toward the chest
def tube_arm(ts, As, grow):
    out = []
    for t, g in zip(ts, grow):
        r = SLF.r(As, max(t, .075)) * np.interp(t, [-.085, -.06, -.03, .01], [.62, .82, .94, 1.]) + g
        if t < .10: m_ = np.array([np.interp(t, _ts[::-1], _mid[::-1, k]) for k in range(3)]); d = np.array([np.interp(t, _ts[::-1], _dir[::-1, k]) for k in range(3)]); u = unit(sx - d * (sx @ d)); w = np.cross(d, u); w = w if w[1] < 0 else -w
        else: m_, u, w = arm_mid(t), sx, sy
        out.append(m_ + u * (np.cos(As) * r)[:, None] + w * (np.sin(As) * r)[:, None])
    return np.array(out)
def sleeves():
    m = 52; As = np.arange(m) * 2 * math.pi / m; G = tube_arm(TS, As, TS * 0); f = folds(np.broadcast_to(As, G.shape[:2]), np.broadcast_to(TS[:, None], G.shape[:2]), S_FOLDS, .060) * step(S_END, S_END - .05, TS)[:, None]; G = G + unit(G - G.mean(1, keepdims=True)) * f[..., None]; sheet(G, 'sleeve_l', TWEED, w_sleeve, closed=True, both=True)
    ts = S_END + np.array([.004, .0052, .0048, .002, -.020]); sheet(tube_arm(ts, As, np.array([0, -.0008, -.0026, -.0036, -.0040])), 'sleeve_end_l', '5f432f', w_sleeve, closed=True, both=True, centre=arm_mid(np.array(S_END - .1)))
    ts = S_END + np.array([-.024, .010, .0165, .0178, .0170, .010, -.010]); gr = np.array([-.0062, -.0060, -.0062, -.0070, -.0086, -.0092, -.0092]); R = np.array([arm_mid(t) + unit(k - arm_mid(t)) * (np.linalg.norm(k - arm_mid(t), axis=1) * .93)[:, None] for t, k in zip(ts, tube_arm(ts, As, gr))]); sheet(R, 'shirt_cuff_l', SHIRT, w_sleeve, closed=True, both=True, centre=arm_mid(np.array(S_END - .1)))
sleeves()
MELT = .070      # how far from the armhole jacket and sleeve flow into each other, so the shoulder has no groove
def melt():      # one closed, softened body made of both; the two are then laid onto it
    def solid(name, G):      # a closed shape from rings
        n, m = G.shape[:2]; f = [(i * m + j, i * m + (j + 1) % m, (i + 1) * m + (j + 1) % m, (i + 1) * m + j) for i in range(n - 1) for j in range(m)] + [tuple(range(m)), tuple((n - 1) * m + k for k in reversed(range(m)))]; me = bpy.data.meshes.new(name); me.from_pydata([tuple(p) for p in G.reshape(-1, 3)], [], f); b = bmesh.new(); b.from_mesh(me); bmesh.ops.recalc_face_normals(b, faces=b.faces); b.to_mesh(me); b.free(); o = bpy.data.objects.new(name, me); bpy.context.scene.collection.objects.link(o); return o
    tree = lambda o: BVHTree.FromPolygons([tuple(v.co) for v in o.data.vertices], [tuple(p.vertices) for p in o.data.polygons])
    def dist(T, p): c, n, _, d = T.find_nearest(V(p)); return d if (V(p) - c).dot(n) > 0 else -d
    so = next(o for o, _ in PARTS if o.name == 'sleeve_l'); q = points(so); top = JG[-1]; m_ = top.mean(0); extra = [m_ + (top - m_) * s_ + (0, 0, h_) for s_, h_ in ((.86, .012), (.55, .020))]; a_ = solid('solid_body', np.concatenate([JG, np.array(extra)])); As = np.arange(52) * 2 * math.pi / 52; ts = TS; G = tube_arm(ts, As, ts * 0); b_ = solid('solid_arm', G); TA, TB = tree(a_), tree(b_)
    bpy.ops.object.select_all(action='DESELECT'); u = a_.copy(); u.data = a_.data.copy(); w = b_.copy(); w.data = b_.data.copy()
    for o in (u, w): bpy.context.scene.collection.objects.link(o); o.select_set(True)
    bpy.context.view_layer.objects.active = u; bpy.ops.object.join(); k = u.modifiers.new('r', 'REMESH'); k.mode = 'VOXEL'; k.voxel_size = .0045; bpy.ops.object.modifier_apply(modifier='r')
    P = points(u).copy(); near_ = np.array([max(0., 1 - abs(dist(TA, p) - dist(TB, p)) / MELT) if p[0] > .08 and p[2] > 1.18 else 0. for p in P]); near_ = np.minimum(1, near_ * 1.6); E = np.array([e.vertices[:] for e in u.data.edges]); cnt = np.bincount(E.ravel(), minlength=len(P))[:, None]
    skin = BVHTree.FromPolygons([tuple(p) for p in BP], FC); corner = S0 + sx * .050 + np.array((.012, 0, 0))
    def zone(p): return step(.084, .115, p[:, 0]) * step(1.34, 1.40, p[:, 2]) * (1 - step(.10, .17, (p - S0) @ U))
    zo = zone(P); near_ = np.maximum(near_, zo); up_ = np.nonzero(zo > .02)[0]
    def push():      # never closer to the shoulder than its padding
        for i in up_:
            c, n, _, _ = skin.find_nearest(V(P[i])); c, n = np.array(c), np.array(n); have = (P[i] - c) @ n; want = PAD + CORNER * math.exp(-((np.linalg.norm(P[i] - corner)) / .052) ** 2)
            if have < want: P[i] += n * (want - have) * zo[i]
    for it in range(118):
        if it % 8 == 0 and it < 112: push()
        s_ = np.zeros_like(P); np.add.at(s_, E[:, 0], P[E[:, 1]]); np.add.at(s_, E[:, 1], P[E[:, 0]]); P += (s_ / np.maximum(cnt, 1) - P) * (near_ * .6)[:, None]
    u.data.vertices.foreach_set('co', P.astype(np.float32).ravel()); u.data.update(); TU = tree(u); nv = np.empty(len(P) * 3, np.float32); u.data.vertices.foreach_get('normal', nv); nv = nv.reshape(-1, 3); kd = KDTree(len(P)); [kd.insert(V(p), i) for i, p in enumerate(P)]; kd.balance()
    for o, _ in PARTS:
        if o['of'] not in ('jacket', 'sleeve_l'): continue
        mine, other = (TA, TB) if o['of'] == 'jacket' else (TB, TA); new = []
        for p in points(o):
            g = 1. if p[0] > 0 else -1.; q = np.array(p) * (g, 1, 1)
            if q[0] < .08 or q[2] < 1.17: new.append(p); continue
            in_, own = -dist(other, q), dist(mine, q); h = max(0., 1 - abs(own + in_) / (MELT * 1.05), float(zone(q[None])[0]))
            if h <= 0 or in_ > .045: new.append(p); continue
            c = TU.find_nearest(V(q))[0]; n = np.mean([nv[i] for _, i, _ in kd.find_n(c, 4)], 0); n = n / max(np.linalg.norm(n), 1e-6); goal = np.array(c) + n * (min(own, 0.) - min(max(in_, 0.) * .6, .012)); s_ = min(1., h * 3); s_ = s_ * s_ * (3 - 2 * s_); new.append((q + (goal - q) * s_) * (g, 1, 1))
        o.data.vertices.foreach_set('co', np.array(new, np.float32).ravel()); o.data.update()
    for o in (a_, b_, u): bpy.data.objects.remove(o)
melt(); ST = tree_of('sleeve_l'); CU = tree_of('shirt_cuff_l'); JT = tree_of('jacket')
for k_ in range(3):      # three small buttons at each sleeve, behind
    c = arm_mid(np.array(S_END - .012 - .0125 * k_)); dr = unit(-sy * .92 + sx * .40); h = ST.ray_cast(V(c + dr * .15), V(-dr), .2); p = np.array(h[0]); done(turned([(0, .0045), (.5, .0052), (.8, .0048), (1, .0030)], p - dr * .001, p + dr * .0026, 10), f'cuff_button{k_}_l', None, '3a2418', 'leather', None, weights=w_sleeve)
c = arm_mid(np.array(S_END + .010)); dr = unit(-sy * .5 + sx * .9); h = CU.ray_cast(V(c + dr * .15), V(-dr), .2); p = np.array(h[0]); done(turned([(0, .0040), (.5, .0052), (1, .0036)], p - dr * .001, p + dr * .0032, 12), 'cufflink_l', None, GOLD, 'metal', None, weights=w_sleeve)
q = arm_mid(np.array(L1 + .004)); back_ = -sy; h = ST.ray_cast(V(q + back_ * .2), V(-back_), .3); patch('elbow_l', ST, [(math.cos(a) * .030, math.sin(a) * .056) for a in np.linspace(0, 2 * math.pi, 22, endpoint=False)], h[0], sy, sx, U, .0026, SUEDE, 'leather', w_sleeve, .0012, True, rows=(.85, .62, .36, .15), smooth=3)

# ---- lapels with a notch, and the collar they meet
NOTCH, LAPEL_TIP, COLLAR_TIP, GORGE = (.109, 1.468), (.148, 1.455), (.136, 1.488), 1.503      # where collar and lapel part, the corners of both, and how high on the rolled edge their seam begins
T_LAP = [(0, .090, 1.120), (.12, .102, 1.172), (.35, .120, 1.270), (.60, .135, 1.362), (.80, .145, 1.432), (.86, *LAPEL_TIP), (.90, *NOTCH), (1, .0735, GORGE - .003)]      # its outer edge, a little full: how far up the roll, x, z
LAPEL_ROLL, LAPEL_LIES = .0190, .0060      # a lapel is not pressed flat: how far its rolled edge stands off the chest, and its outer part
def lapels():
    for g in (1, -1):
        G = []; tt = np.unique(np.r_[np.linspace(0, .86, 48), np.linspace(.86, 1, 10)]); ss = np.linspace(0, 1, 27) ** 1.35
        for t in tt:
            z0 = 1.120 + .385 * t; a = np.array((float(edge_x(z0)) + .0010, z0)); b = np.array([np.interp(t, [r[0] for r in T_LAP], [r[k] for r in T_LAP]) for k in (1, 2)]); row = []
            for s in ss: x, z = a + (b - a) * s; h = JT.ray_cast(V((g * x, -.5, z)), V((0, 1, 0))); row.append((g * x, h[0].y if h[0] else np.nan, z))
            G.append(row)
        G = np.array(G); bad = ~np.isfinite(G[..., 1]); G[..., 1][bad] = np.interp(np.nonzero(bad.ravel())[0], np.nonzero(~bad.ravel())[0], G[..., 1].ravel()[~bad.ravel()]); first = G[..., 1].copy()
        for _ in range(10): e = np.pad(G[..., 1], ((1, 1), (1, 1)), 'edge'); G[..., 1] = G[..., 1] * .4 + (e[:-2, 1:-1] + e[2:, 1:-1] + e[1:-1, :-2] + e[1:-1, 2:]) * .15
        G[..., 1] = np.minimum(G[..., 1], first + .001); up_ = step(0, .30, tt)[:, None]; fall_ = np.clip((ss - .10) / .62, 0, 1)[None]; high = LAPEL_LIES + (LAPEL_ROLL - LAPEL_LIES) * (.30 + .70 * up_) * np.where(ss < .10, 1 - .42 * (1 - ss / .10) ** 2, (1 - fall_) ** 1.7) + .0018 * step(.80, 1, ss)[None] * up_; G[..., 1] -= high * (.12 + .88 * step(0, .12, tt))[:, None]      # round at the fold, hollow behind it, and the edge lifts a little
        deep = (step(0, .14, tt) * (1 - .9 * step(.88, 1, tt)))[:, None]; back = [np.stack([G[:, 0, 0] + g * dx * deep[:, 0], G[:, 0, 1] + dy * deep[:, 0], G[:, 0, 2]], 1)[:, None] for dx, dy in ((.0040, .0150), (.0008, .0090), (-.0006, .0042))]; sheet(np.concatenate([*back, G], 1), 'lapel_' + ('l' if g > 0 else 'r'), TWEED, w_jacket, thick=.0036, inside='5f432f', centre=(g * .10, .10, 1.3))
lapels()
COL = np.radians(np.linspace(38, 322, 121)); COL_W = np.degrees(np.minimum(COL, 2 * math.pi - COL)); w_col = lambda p: (lambda n, w: {**{k: v * (1 - n) for k, v in w.items()}, 'neck_01': w.get('neck_01', 0) * (1 - n) + n})(.30 * step(1.55, 1.60, p[:, 2]), w_jacket(p))
COLLAR_FOLD, COLLAR_LEAF, COLLAR_ROLL = [1.545, 1.5740, 1.5840, 1.5900, 1.5920], [.030, .038, .038], .0110      # the jacket's collar: how high its fold stands (at 38, 82, 110, 140 and 180 degrees from the front; the shirt shows above it), how far it lies over the shoulders (at 82, 130, 180), and how round it is
def collar():      # from the seam with the lapels round the neck, close behind the shirt's collar, and folded over
    n_ = len(COL); turn = 82; s = np.clip((COL_W - 38) / (turn - 38), 0, 1); sg = np.sign(np.sin(COL))[:, None] * (1, 0, 0) + (0, 1, 1); LT, SC = tree_of('jacket', 'lapel_l', 'lapel_r'), tree_over(SCG); top = np.interp(COL_W, [38, turn, 110, 140, 180], COLLAR_FOLD); F = T_NK.at(COL, top, np.interp(COL_W, [38, 90, 180], [.0200, .0215, .0190])); F[:, 2] = top; half = slice(0, n_ // 2 + 1)
    place = lambda x, z, lift: (lambda h: np.array((x, h[0].y - lift, z)) if h[0] else on_form(T_JK, x, z, lift))(LT.ray_cast(V((x, -.5, z)), V((0, 1, 0)))); F1 = np.array([np.interp(turn, COL_W[half], F[half, k]) for k in range(3)]); F2 = np.array([np.interp(turn + 14, COL_W[half], F[half, k]) for k in range(3)])
    R0 = place(float(edge_x(GORGE)) + .0015, GORGE, .0045); R1 = on_form(T_JK, .0665, 1.530, .0060); c_ = curve([R0, R1, F1, F2], 200); stop = int(np.argmin(np.linalg.norm(c_ - F1, axis=1))); run = np.array([[np.interp(q, np.linspace(0, 1, stop + 1), c_[:stop + 1, k]) for k in range(3)] for q in s]); F = np.where(s[:, None] < 1, run * sg, F)
    F = smoother(lifted(F, SC, .0045, T_NK)[None], 12)[0]; F = lifted(F, SC, .0040, T_NK)      # over the shirt's collar, never through it
    hs = np.linspace(1.49, 1.60, 101); far_ = np.linalg.norm((F - T_JK.mid(F[:, 2]))[:, :2], axis=1) + .011; start = np.array([hs[np.nonzero(T_JK.r(np.full(101, a_), hs) >= r_)[0][-1]] if (T_JK.r(np.full(101, a_), hs) >= r_).any() else 1.52 for a_, r_ in zip(COL, far_)]); E = T_JK.fall(COL, start, np.interp(COL_W, [82, 130, 180], COLLAR_LEAF), .0045)
    E1, E2 = (np.array([np.interp(q, COL_W[half], E[half, k]) for k in range(3)]) for q in (turn, turn + 14)); tip = place(*COLLAR_TIP, .0060); c_ = curve([tip, tip + (E1 - tip) * .5 + (.006, -.004, .006), E1, E2], 200); stop = int(np.argmin(np.linalg.norm(c_ - E1, axis=1))); run = np.array([[np.interp(q, np.linspace(0, 1, stop + 1), c_[:stop + 1, k]) for k in range(3)] for q in s]); E = np.where(s[:, None] < 1, run * sg, E)
    notch = place(*NOTCH, .0060); out = unit((F - (0, .046, 0)) * (1, 1, 0)); rows = [F - out * .0016 * (1 - k) - (0, 0, .007 * (1 - k)) for k in np.linspace(0, 1, 5)[:-1]]
    for k in np.linspace(0, 1, 21):
        line_ = F + (E - F) * k; seam_ = R0 + (notch - R0) * (k / .72) if k < .72 else notch + (tip - notch) * (k - .72) / .28; line_ = line_ + (seam_ - (R0 + (tip - R0) * k)) * sg * (1 - step(0, .30, s))[:, None]
        line_ = line_ + unit(out + (0, 0, .5)) * (COLLAR_ROLL * math.sin(math.pi * k ** .7) ** .7 * (.45 + .55 * step(0, .8, s)))[:, None]; near_ = line_.copy(); hit_ = [LT.ray_cast(V((q[0], -.5, q[2])), V((0, 1, 0)))[0] for q in line_]; near_[:, 1] = [min(q[1], h_.y - .0035 * min(1, k * 4)) if h_ else q[1] for q, h_ in zip(line_, hit_)]; behind = pushed(line_, T_JK, .0032 * min(1, k * 4), .012); g_ = step(.70, .95, s)[:, None]; rows.append(lifted(near_ * (1 - g_) + behind * g_, SC, .0040, T_NK) if k else line_)      # in front it lies on the lapels; behind, on the smooth form of his shoulders
    R = np.array(rows); R[4:] = smoother(R[4:], 3); g_ = step(.75, 1, s)[None, :, None]; B_2 = smoother((R + R[:, ::-1] * (-1, 1, 1)) / 2, 90); R = R * (1 - g_) + B_2 * g_
    n_, m_ = JG.shape[:2]; whole = BVHTree.FromPolygons([tuple(p) for p in JG.reshape(-1, 3)], [(i * m_ + j, i * m_ + j + 1, (i + 1) * m_ + j + 1, (i + 1) * m_ + j) for i in range(n_ - 1) for j in range(m_ - 1)])      # the jacket as one surface, without its cut edges
    for _ in range(3):      # laid down on it, smoothed, and laid down again
        for i in range(9, len(R)): a_ = (step(.55, .75, s) * min(1, (i - 8) / 4))[:, None]; R[i] = R[i] * (1 - a_) + lifted(R[i], whole, .0042, T_JK, 2) * a_
        B_2 = smoother(R.copy(), 5); a_ = step(.60, .85, s)[None, :, None]; R = R * (1 - a_) + B_2 * a_
    sheet(R, 'collar', TWEED, w_col, thick=.0030, inside='5f432f', centre=(0, .045, 1.50))
collar()

# ---- pockets: flaps at the hips, and a welt on his chest with a white quill in it
held = lambda p0, w=w_jacket: (lambda p: {k: np.full(len(p), float(v[0])) for k, v in w(np.array([p0], float)).items()})
for g, nm in ((1, 'l'), (-1, 'r')):
    a_ = math.radians(64 * g); d = np.array((math.sin(a_), -math.cos(a_), 0)); h = JT.ray_cast(V(np.array((0, .01, 1.005)) + d * .5), V(-d), .5); ax = np.array((math.cos(a_), math.sin(a_), 0)); patch('flap_' + nm, JT, tilted([(-.056, .022), (.056, .022), (.056, -.018), (.050, -.024), (-.050, -.024), (-.056, -.018)], -6 * g), h[0], -d, ax, (0, 0, 1.), .0075, TWEED, 'cloth', w_jacket, .0016, rows=(.9, .75, .55, .35, .15), smooth=1)
d = unit(np.array((.42, -.90, 0))); WELT = np.array((.143, 0, 1.335)); h = JT.ray_cast(V(WELT * (1, 0, 1) - d * -.5 + (0, .0, 0)), V(-d), .8); WELT = np.array(h[0]); ax = np.array((.90, .42, 0)); patch('welt_l', JT, tilted(BOX(.026, .0078), 8), WELT, -d, ax, (0, 0, 1.), .0066, TWEED, 'cloth', w_jacket, .0012, False, rows=(.8, .4), smooth=0)
def w_quill(p): a_, b_, k = held(WELT)(p), w_jacket(p), .85 * step(WELT[2], WELT[2] + .07, p[:, 2]); return {n: a_.get(n, 0) * (1 - k) + b_.get(n, 0) * k for n in {*a_, *b_}}      # its foot is held by the pocket, the rest lies on the chest and goes with it
def quill():      # a goose quill: a shaft, and on both sides barbs that sweep up and part into tufts
    base = WELT + d * .0062 + np.array((0, 0, -.006)); way = [base, base - ax * .003 + d * .014 + (0, 0, .050), base - ax * .007 + d * .024 + (0, 0, .100), base - ax * .004 + d * .032 + (0, 0, .150), base + ax * .007 + d * .038 + (0, 0, .192)]; L_ = curve(way, 120); t = unit(np.gradient(L_, axis=0)); sd = unit(ax - t * (t @ ax)[:, None]); o_ = np.cross(sd, t); o_ = o_ * np.sign(o_ @ d)[:, None]; f = np.linspace(0, 1, 120); at_ = lambda M_, q: np.array([np.interp(q, f, M_[:, k]) for k in range(3)])
    wide = lambda q: np.clip((q - .07) / .24, 0, 1) ** .65 * np.clip(1 - np.clip((q - .34) / .67, 0, 1) ** 2.4, 0, 1) ** .8
    for g, W_w, cuts in ((-1, .0330, (.085, .40, .69, .985)), (1, .0225, (.085, .53, .985))):      # the broad side lies toward his chest
        for a, b in zip(cuts[:-1], cuts[1:]):
            rows = []
            for k in np.linspace(0, 1, 23):
                q = a + (b - a) * k; part = math.exp(-k / .10) * (a > .1) - math.exp(-(1 - k) / .10) * (b < .98); th = math.radians(36 + 30 * q + 6 * part); l = W_w * float(wide(q)) / math.cos(math.radians(36 + 30 * q)) * (1 - .10 * abs(part)) + .0012; p0, t0, s0, n0 = (at_(M_, q) for M_ in (L_, t, sd, o_)); rows.append([p0 + (s0 * g * math.cos(th + .30 * u * u) + t0 * math.sin(th + .30 * u * u)) * l * u + n0 * (.0012 - .0052 * u * u + .0006 * math.sin(k * 9 + g)) for u in np.linspace(0, 1, 9)])
            sheet(np.array(rows), 'quill', 'f4f3ee', w_quill, thick=.0007, inside='dfe0e2', centre=tuple(WELT - d * .3 + (0, 0, .09)))
    for k, (q, g, l) in enumerate(((.070, -1, .016), (.085, 1, .013), (.100, -1, .019))): p0, t0, s0, n0 = (at_(M_, q) for M_ in (L_, t, sd, o_)); done(strip([p0 + s0 * g * l * u + t0 * l * (.15 * u + .5 * u * u) + n0 * .003 * math.sin(3 * u) for u in np.linspace(0, 1, 7)], np.linspace(.0011, .0003, 7), 5), f'quill_down{k}', None, 'eceae4', 'cloth', None, both=False, weights=w_quill)      # down at its foot
    done(strip(L_[::3] + o_[::3] * .0016, np.interp(f[::3], [0, .3, 1], [.0021, .0017, .0005]), 7), 'quill_stem', None, 'd8cdb4', 'cloth', None, both=False, weights=w_quill)
quill()

# ---- the goggles on his chest: two brass cups with leather behind them, held by a strap around the neck
FRONTS = tree_of('tie', 'vest', 'vest_under', 'shirt', 'tie_knot'); CZ = 1.372; chest_y = min(seen(FRONTS, x, CZ + z)[0][1] for x in (0, .02, .045, .065) for z in (-.02, 0, .02)); on_chest_ = held((0, chest_y, CZ), spine)
def goggles():
    a = unit(np.array((.24, -1, -.20))); c0 = np.array((.0445, chest_y - .002, CZ)); up = unit(np.array((0, 0, 1.)) - a * a[2]); sd = np.cross(up, a); sd = sd if sd[0] > 0 else -sd; D_ = .046; P = [(0, .0305), (.02, .0335), (.16, .0350), (.17, .0372), (.27, .0374), (.28, .0352), (.46, .0345), (.47, .0362), (.56, .0362), (.57, .0340), (.76, .0328), (.77, .0362), (.96, .0362), (1.0, .0348), (1.0, .0305), (.90, .0300)]
    done(turned(P, c0, c0 + a * D_, 36), 'cup_l', None, GOLD, 'metal', None, weights=on_chest_); done(turned([(0, .0295), (.3, .0355), (.7, .0355), (1, .0300)], c0 - a * .004, c0 + a * .006, 30), 'cup_pad_l', None, '231a18', 'leather', None, weights=on_chest_)
    done(turned([(0, .0302), (.35, .0290), (.7, .0200), (.9, .0100), (1, .0015)], c0 + a * D_ * .91, c0 + a * (D_ * .91 + .0050), 32), 'lens_l', None, GLASS, 'metal', None, weights=on_chest_)
    for k_, deg in enumerate((50, 140, 230, 320)): r_ = sd * math.cos(math.radians(deg)) + up * math.sin(math.radians(deg)); p = c0 + a * D_ * .865 + r_ * .0358; done(turned([(0, .0026), (.6, .0026), (1, .0016)], p - r_ * .001, p + r_ * .0020, 8), f'cup_screw{k_}_l', None, 'e0b95a', 'metal', None, weights=on_chest_)
    e = c0 + sd * .0375 + a * .010; done(loft([[e + sd * x + up * y + a * w_ for y, w_ in ((-.010, -.007), (.010, -.007), (.010, .007), (-.010, .007))] for x in (-.005, .006)]), 'cup_hinge_l', None, GOLD, 'metal', .0012, 1, weights=on_chest_)      # where the strap is held
    arm_ = c0 + a * .020 + up * .0335 + sd * .010; done(loft([[arm_ + sd * x + up * y + a * q for x, y in ((-.0035, -.001), (.0035, -.001), (.0035, .0042), (-.0035, .0042))] for q in (-.018, .020)]), 'cup_rail_l', None, 'dba945', 'metal', .0008, 1, weights=on_chest_)
    for z in (.006, -.006): done(loft([[np.array((x, chest_y - .020 - .004 * (1 - (x / .012) ** 2), CZ + z)) + np.array((0, math.cos(q) * .0026, math.sin(q) * .0026)) for q in np.linspace(0, 2 * math.pi, 8, endpoint=False)] for x in np.linspace(-.0125, .0125, 7)]), 'bridge' + ('a' if z > 0 else 'b'), None, GOLD, 'metal', None, both=False, weights=on_chest_)
    done(loft([[np.array((x, chest_y - .018 + y, CZ + z)) for y, z in ((-.006, -.0095), (-.006, .0095), (.004, .0095), (.004, -.0095))] for x in (-.0045, .0045)]), 'bridge_block', None, 'dba945', 'metal', .0015, 1, both=False, weights=on_chest_)
    return e + sd * .004, sd
ST0, _ = goggles()
def strap():      # up over vest and collar bones, then under the jacket's collar
    T = tree_of('vest', 'vest_under', 'shirt'); P = [ST0]
    for x, z in ((.0800, 1.402), (.0815, 1.430), (.0830, 1.458), (.0840, 1.486), (.0840, 1.510)): h = T.ray_cast(V((x, -.5, z)), V((0, 1, 0))); P.append(np.array(h[0]) + (0, -.0040, 0) if h[0] else P[-1] + (-.003, .012, .025))
    L_ = curve(P, 40); t = unit(np.gradient(L_, axis=0)); o_ = np.tile((.25, -.85, .35), (40, 1)); o_ = unit(o_ - (o_ * t).sum(1)[:, None] * t); s_ = np.cross(t, o_); done(loft([[p + b * x * .0078 + n * h for x, h in ((-1, -.001), (-1, .0024), (-.8, .0032), (.8, .0032), (1, .0024), (1, -.001))] for p, n, b in zip(L_, o_, s_)]), 'goggle_strap_l', None, STRAP, 'leather', None, weights=lambda p: (lambda k, a_, b_: {n: a_.get(n, 0) * (1 - k) + b_.get(n, 0) * k for n in {*a_, *b_}})(step(1.39, 1.43, p[:, 2]), on_chest_(p), spine(p)))
strap()

# ---- hands: his own, with gold rings
HAND_W = asks((BP[:, 0] > 0) & (arm_all > .5), .006, 5); hand = bare('hand_l', lambda c: (c[:, 0] > .2) & ((c - S2) @ U > -.050), levels=1, weights=HAND_W); q = hand.copy(); q.data = hand.data.copy(); q.name = 'hand_r'; scene.collection.objects.link(q); q.data.transform(M.Scale(-1, 4, (1, 0, 0))); q.data.flip_normals(); PARTS.append((q, lambda p: {k[:-2] + {'_l': '_r', '_r': '_l'}.get(k[-2:], k[-2:]): v for k, v in HAND_W(p * (-1, 1, 1)).items()}))
def ring_on(finger, t, w, side=1):
    a, b = at[finger + '_01_l'], at[finger + '_02_l']; f = unit(b - a); HT = tree_of('hand_l'); c = a + (b - a) * t
    R_ = []; u = unit(np.cross(f, (0, 1, 0))); v = np.cross(f, u); n = 28
    for k in range(n): d = u * math.cos(2 * math.pi * k / n) + v * math.sin(2 * math.pi * k / n); h = HT.ray_cast(V(c), V(d), .03); R_.append(h[3] if h[0] else np.nan)
    R_ = np.array(R_); r = np.minimum(np.where(np.isfinite(R_), R_, np.nanmedian(R_)), np.nanmedian(R_) * 1.15); r = np.maximum(r, np.median(r)) * .5 + r * .5; prof = [(-1, -.001), (-1, .0012), (-.5, .0022), (.5, .0022), (1, .0012), (1, -.001)]; P = [c * (side, 1, 1) + (u * math.cos(2 * math.pi * k / n) + v * math.sin(2 * math.pi * k / n)) * (r[k] + h) * (side, 1, 1) + f * (side, 1, 1) * x * w for k in range(n) for x, h in prof]; done(raw('ring', P, [(i * 6 + j, i * 6 + (j + 1) % 6, ((i + 1) % n) * 6 + (j + 1) % 6, ((i + 1) % n) * 6 + j) for i in range(n) for j in range(6)]), f'finger_ring_{finger}{int(t * 100)}{"l" if side > 0 else "r"}', None, GOLD, 'metal', None, both=False, weights=fixed(finger + ('_01_l' if side > 0 else '_01_r')))
ring_on('index', .60, .0030); ring_on('middle', .48, .0026); ring_on('middle', .68, .0026); ring_on('ring', .58, .0030); ring_on('ring', .58, .0028, -1)

# ---- a leather holder on his left thigh: gear.py puts the potions in it
RIG = [(.735, -3), (.655, 2)]; TL = tree_of('trousers_l')
for i, (z, t_) in enumerate(RIG):
    b_ = band(f'thigh_band{i}', TL, (.092, .018, z), (0, 0, 1), (.5, -1, 0), .0105, .0038, STRAP, 'leather', w_left, n=40, reach=.12, tight=8); p, d = b_(-28); frame_piece(f'thigh_buckle{i}', p, d, (0, 0, 1), .0120, .0135, .0032, .0042, GOLD, w_left)
dr = unit(np.array((.92, -.39, 0))); ax2 = np.array((.39, .92, 0)); c = np.array((.092, .018, .697)); h = TL.ray_cast(V(c + dr * .2), V(-dr), .2); HOLD = np.array(h[0]); patch('holder', TL, [(-.044, .052), (.044, .052), (.044, -.042), (.034, -.054), (-.034, -.054), (-.044, -.042)], HOLD, -dr, ax2, (0, 0, 1.), .0075, STRAP, 'leather', held(HOLD, w_jeans), .0016, False, rows=(.8, .5, .2), smooth=6)
SLOTS = [HOLD + dr * .0195 + ax2 * s * .0275 for s in (-1, 0, 1)]; np.savez(W + '/slots.npz', slots=np.array(SLOTS), out=dr, across=ax2)
for k_, s_ in enumerate(SLOTS):
    for z in (.022, -.026): done(raw('loop', [s_ + (dr * math.cos(q) + ax2 * math.sin(q)) * r_ + np.array((0, 0, z + y)) for q in np.linspace(0, 2 * math.pi, 16, endpoint=False) for y, r_ in ((-.0055, .0118), (-.0055, .0142), (.0055, .0142), (.0055, .0118))], [(i * 4 + j, i * 4 + (j + 1) % 4, ((i + 1) % 16) * 4 + (j + 1) % 4, ((i + 1) % 16) * 4 + j) for i in range(16) for j in range(4)]), f'vial_loop{k_}{"a" if z > 0 else "b"}', None, '5b3d2c', 'leather', None, both=False, weights=held(HOLD, w_jeans))

_h = {'GAME': GAME, 'W_': W}; exec(compile(open(B_ + '/hair.py', encoding='utf-8').read(), B_ + '/hair.py', 'exec'), _h); HAIR = _h['into_blender'](arm)
for o in (NAKED,): o.hide_render = True; o.hide_set(True)
import collections; tally = collections.Counter()
for o, _ in PARTS: tally[o['of']] += len(o.data.vertices)
print('LOOK heaviest', tally.most_common(14)); print('LOOK pieces', len(PARTS), 'points', sum(len(o.data.vertices) for o, _ in PARTS))
