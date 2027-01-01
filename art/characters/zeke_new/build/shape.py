"""Zeke on the finished body (art/characters/bases, Base Man), built beside the first Zeke for comparison. The body is kept: his chest, hands and knees are its
skin. Everything he wears is cut over it: garments.Form feels where the body is, and each garment adds its own room, weight and folds.
In Blender, live:  exec(open(r'<this file>').read(), {'__file__': r'<this file>'})    It empties the open scene first. STOP='legs' before it ends early.
Alone: blender -b --factory-startup --python-exit-code 1 -P shape.py        Then bake.py, paint.py and rig.py: "make.py outfit zeke_new".
Needs art/characters/bases/work/man.blend (make_base.py -- man). Metres; x is his left, y points backward, z up, soles at 0."""
import sys, os
B_ = os.path.dirname(os.path.abspath(__file__)).replace('\\', '/'); H_ = os.path.dirname(B_); sys.path.insert(0, B_)
for k in ('shapes', 'garments', 'tears', 'hair'): sys.modules.pop(k, None)
import garments; from garments import *
from tears import far as torn
W = H_ + '/work'; GAME = os.path.dirname(os.path.dirname(os.path.dirname(H_))); os.makedirs(W, exist_ok=True)
CREAM, LINING, SHIRT, JEANS, BELT, BLACK, BOOT, SOLE, STRAP, SKIN = 'e6e0d3', '8f8a88', '26252a', '45607c', '5a3d2f', '2a292e', '37322f', '1f1c1c', '3a2f2b', 'f3cfb6'

# ---- taste
BROAD = .012      # how much further out each shoulder lies than on the plain base
BELT_Z = 1.098
HEM_Z = 1.020      # the jacket's lower edge: at his hips, over the belt (the owner's wish, 1 January 2027)
PAD, CORNER, FILL = .010, .009, .013      # how far the jacket lies off his shoulder muscles, and how much more a light pad adds at the shoulder's corner, so it stays square. FILL: cloth bridging the dip between neck and shoulder
EDGE_AT = [(1.10, .128), (1.16, .124), (1.24, .114), (1.35, .098), (1.44, .084), (1.52, .068), (1.57, .060)]      # the open front: height, how far from the middle
V_LOW, V_TOP, V_WIDE = 1.392, 1.525, .050      # where the shirt's opening begins, and how far from the middle its edge is at the collar

# ---- start: the finished body, its skeleton and its face
for o in list(bpy.data.objects): bpy.data.objects.remove(o, do_unlink=True)
for k in (bpy.data.meshes, bpy.data.materials, bpy.data.armatures):
    for m in list(k): k.remove(m)
with bpy.data.libraries.load(os.path.dirname(H_) + '/bases/work/man.blend') as (a_, b_): b_.objects = list(a_.objects)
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
_trunk = asks(~on_arm & (BP[:, 2] > .90) & (BP[:, 2] < 1.60) & (arm_all < .35)); _left, _right = [asks((g * BP[:, 0] > -.004) & (BP[:, 2] < 1.20) & (arm_all < .1), .030) for g in (1, -1)]; _jacket = asks((BP[:, 2] > 1.05) & (BP[:, 2] < 1.60) & (share('_l', ARM[2:]) + share('_r', ARM[2:]) < .3), .034, 40)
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

# ---- the body as cloth feels it
NN = np.empty(len(BP) * 3, np.float32); NAKED.data.vertices.foreach_get('normal', NN); NN = NN.reshape(-1, 3).astype(float); FC = [tuple(p.vertices) for p in NAKED.data.polygons]
def felt(keep, ease=0.): q = BP + NN * (ease(BP) if callable(ease) else np.full(len(BP), ease))[:, None]; return BVHTree.FromPolygons([tuple(p) for p in q], [f for f in FC if all(keep[i] for i in f)])
trunk_mid = lambda z: np.stack([np.zeros(len(z)), np.interp(z, [.95, 1.10, 1.30, 1.45, 1.55, 1.62], [.018, .008, .006, .030, .048, .046]), z], -1)
FRONT, LEFT = (0, -1, 0), (1, 0, 0); no_arm = ~on_arm; Z_ = np.arange(.96, 1.625, .005)
T_SH = Form(felt(no_arm, .0035), trunk_mid, FRONT, LEFT, Z_, hull=.55, soft=3)
T_IN = Form(felt(no_arm, 0), trunk_mid, FRONT, LEFT, Z_, hull=0, soft=0)
def on_chest(a, z, out=0.): q = T_SH.at(a, z, out); return q[..., 0], q[..., 1]      # the shirt's surface, or so far outside it
edge_x = lambda z: np.interp(z, [r[0] for r in EDGE_AT], [r[1] for r in EDGE_AT]); v_edge = lambda z: V_WIDE * np.clip((np.asarray(z, float) - V_LOW) / (V_TOP - V_LOW), 0, 1.15) ** .85
def bare(name, test, levels=1, push=0., weights=None):      # a piece of the body itself, smoother
    o = NAKED.copy(); o.data = NAKED.data.copy(); scene.collection.objects.link(o); o.modifiers.clear(); o.vertex_groups.clear(); c = np.array([p.center[:] for p in o.data.polygons]); keep = test(c); b = bmesh.new(); b.from_mesh(o.data); b.faces.ensure_lookup_table(); bmesh.ops.delete(b, geom=[f for f, k in zip(b.faces, keep) if not k], context='FACES')
    for v in b.verts: v.co -= v.normal * push
    b.to_mesh(o.data); b.free(); o.data.materials.clear(); o.data.materials.append(bpy.data.materials.get('flat') or bpy.data.materials.new('flat'))
    if levels: use(o, 'SUBSURF', levels=levels, boundary_smooth='PRESERVE_CORNERS')
    for u in list(o.data.uv_layers): o.data.uv_layers.remove(u)
    return done(o, name, None, SKIN, 'skin', None, both=False, weights=weights or asks(np.ones(len(BP), bool), .008, 6))
bare('throat', lambda c: (c[:, 2] > 1.335) & (abs(c[:, 0]) < .105) & (c[:, 1] < .075) | (c[:, 2] > 1.50) & (abs(c[:, 0]) < .105), push=.0008)
bare('knees', lambda c: (c[:, 2] > .53) & (c[:, 2] < .86) & (c[:, 1] < .035), push=.002)

# ---- shirt: fitted and buttoned, open to the chest
def shirt():
    m = 133; zs = np.r_[np.linspace(1.085, V_LOW, 64), np.linspace(V_LOW + .004, 1.545, 34)]; A = np.zeros((len(zs), m))
    for i, z in enumerate(zs):
        fine = np.linspace(0, math.pi / 2, 400); a0 = float(np.interp(v_edge(z), np.maximum.accumulate(on_chest(fine, np.full(400, z))[0]), fine)); A[i] = np.linspace(a0, 2 * math.pi - a0, m)
    Z = np.broadcast_to(zs[:, None], A.shape); G = T_SH.at(A, Z); L = [(-58, 1.215, -14, 1.168, .011, .006), (56, 1.222, 12, 1.180, .011, .006), (42, 1.160, 4, 1.132, .010, .006), (-42, 1.150, -4, 1.126, .010, .006), (100, 1.26, 62, 1.20, .012, .005), (-100, 1.27, -60, 1.21, .012, .005), (30, 1.285, 62, 1.315, .010, .004), (-30, 1.282, -62, 1.312, .010, .004)]
    f = folds(A, Z, L, .12); f[:, 0] = f[:, -1] = (f[:, 0] + f[:, -1]) / 2; w = np.degrees(np.minimum(A, 2 * math.pi - A)); G = G + unit((G - T_SH.mid(Z.ravel()).reshape(G.shape)) * (1, 1, 0)) * (f + .0026 * np.exp(-(G[..., 0] / .016) ** 2) * (w < 40) * step(V_LOW, V_LOW - .01, Z))[..., None]
    sheet(G, 'shirt', SHIRT, spine, thick=.0016, inside='1b1a1f', centre=(0, .01, 1.33), hide=lambda c, k: k == 2 and c[2] < V_LOW - .02 or c[2] > 1.30 and abs(c[0]) > .118 or 1.30 < c[2] < 1.50 and (c[1] > .06 or abs(c[0]) > edge_x(c[2]) + .050))
def shirt_collar():      # it stands around the neck, folds over and lies on the shirt, with two points in front
    A_ = np.radians(np.linspace(27, 333, 121)); w = np.degrees(np.minimum(A_, 2 * math.pi - A_)); n = len(A_); top = np.interp(w, [27, 45, 75, 120, 180], [1.533, 1.546, 1.566, 1.584, 1.590]); long_ = np.interp(w, [27, 36, 60, 100, 180], [.072, .060, .044, .038, .038]); rows = []; root = top - .030
    low = np.stack([*on_chest(A_, root, .0015), root], -1); neck = T_IN.at(A_, top, .0075); roll = np.stack([neck[:, 0], neck[:, 1], top], -1)
    for t in np.linspace(0, 1, 6): rows.append(low + (roll - low) * t + (0, 0, .002 * math.sin(math.pi * t)))
    for t in np.linspace(0, 1, 16)[1:]:
        lie = T_SH.fall(A_, root + .016, long_ * t, .0085); k = float(step(0, .5, np.array(t))); out = roll + unit(roll * (1, 1, 0) - (0, .046, 0)) * .0070 * min(1, t * 5); out[:, 2] = top - long_ * t * .9 + .0025 * math.sin(math.pi * min(1, t * 5)); rows.append(out + (lie - out) * k)
    sheet(np.array(rows), 'shirt_collar', SHIRT, spine, thick=.0022, inside='1b1a1f', centre=(0, .045, 1.50))
shirt(); shirt_collar(); _sh = tree_of('shirt')
for i, z in enumerate((1.380, 1.318, 1.256, 1.194, 1.136)):
    h = _sh.ray_cast(V((0, -.5, z)), V((0, 1, 0))); c_ = np.array(h[0]); d_ = unit(np.array(h[1]) * (0, 1, 1)); d_ = d_ if d_[1] < 0 else -d_; done(turned([(0, .0046), (.55, .0054), (.8, .0052), (.82, .0034), (1, .0034)], c_ - d_ * .001, c_ + d_ * .0024, 14), f'button{i}', None, STEEL, 'metal', None, both=False, weights=spine)

# ---- jeans: cut over hip, seat and thigh, then hanging straight from the calf, with real holes torn in them
M_Z = lambda z: np.interp(z, [0, .119, .526, .86, 1.062, 1.2], [0, .105, .606, .962, BELT_Z, 1.24])      # heights on the first Zeke, to the same place on this body
LEG_FOLDS = [(a, M_Z(b), c, M_Z(d), w, h) for a, b, c, d, w, h in [(25, .895, 78, .840, .013, .008), (-38, .900, 24, .865, .013, .008), (12, .850, 60, .805, .011, .006), (200, .885, 150, .845, .014, .008), (165, .815, 118, .785, .012, .006), (140, .575, 215, .550, .012, .008), (205, .535, 135, .508, .013, .009), (145, .487, 220, .468, .012, .008), (240, .600, 300, .575, .010, .006), (58, .425, 122, .395, .013, .007), (30, .705, 72, .650, .012, .005), (-70, .74, -40, .67, .012, .005), (-25, .440, 35, .415, .012, .006), (95, .330, 160, .300, .013, .007), (-20, .250, -95, .215, .014, .009), (15, .215, 100, .175, .014, .010), (130, .225, 205, .190, .014, .010), (-10, .165, -90, .135, .013, .011), (30, .140, 110, .112, .013, .010), (150, .150, 235, .118, .013, .010), (-160, .200, -95, .240, .012, .007)]]
leg_mid = lambda z: np.stack([np.interp(z, [0, .42, .60, .95, 1.13], [.097, .095, .091, .088, .088]), np.interp(z, [0, .25, .42, .62, .95, 1.13], [.046, .046, .042, .024, .015, .010]), z], -1)
def half_plane(c, D, reach): d = np.full(len(D), reach); m = D[:, 0] < -1e-4; d[m] = np.minimum(reach, (c[0] - .0004) / -D[m, 0]); return d
LZ = np.arange(.03, 1.136, .006); ease = lambda p: np.interp(p[:, 2], [.10, .45, .62, .85, .98, 1.09], [.012, .009, .0085, .0080, .0055, .0040])
LEGF = Form(felt((BP[:, 0] > -.0005) & (arm_all < .1) & (BP[:, 2] > .085), ease), leg_mid, FRONT, LEFT, LZ, hull=.45, soft=2, limit=half_plane, reach=.26)
LEGF.R[LZ < .135] = LEGF.R[int(np.searchsorted(LZ, .135))]; _i = int(np.searchsorted(LZ, .44)); _A = np.arange(LEGF.n) * 2 * math.pi / LEGF.n; _tube = np.stack([LEGF.R[_i] * np.sin(_A), LEGF.R[_i] * np.cos(_A)], 1)
for i in range(_i): q = 1 - step(.10, .44, LZ[i]); LEGF.R[i] = np.maximum(LEGF.R[i], LEGF.R[_i] * (1 - q) + (.0715 + .008 * np.cos(_A) ** 2) * q)      # below the calf the cloth falls straight
LEGF.smooth(2)
def hem_at(F): f = np.cos(F); return np.where(f > 0, .036 + .050 * np.maximum(f, 0) ** 1.4, .036 - .012 * np.abs(f))      # it rides up over the boot
def rip(o, g):      # real holes: finer cloth there, points pulled onto the ragged line, the inside cut away, and a pale lip around
    b = bmesh.new(); b.from_mesh(o.data); b.verts.ensure_lookup_table(); d_of = lambda: (lambda q: torn(q[:, 0], q[:, 1], q[:, 2], g))(np.array([v.co for v in b.verts]))
    for first, cuts in ((True, 2), (False, 1)): b.verts.index_update(); d = d_of(); lim = .9 if first else .35; E_ = {e for f in b.faces if min(d[v.index] for v in f.verts) < lim and max(d[v.index] for v in f.verts) > (-.5 if first else -.2) for e in f.edges}; bmesh.ops.subdivide_edges(b, edges=list(E_), cuts=cuts, use_grid_fill=True)
    b.verts.index_update(); b.verts.ensure_lookup_table(); d = d_of(); inside = d < 0; new = {}
    for v in b.verts:
        if not inside[v.index]: continue
        q = [v.co.lerp(e.other_vert(v).co, d[v.index] / (d[v.index] - d[e.other_vert(v).index])) for e in v.link_edges if not inside[e.other_vert(v).index]]
        if q: new[v] = sum(q, V()) / len(q)
    gone = [f for f in b.faces if all(inside[v.index] for v in f.verts)]; bmesh.ops.delete(b, geom=gone, context='FACES')
    for v, q in new.items():
        if v.is_valid: v.co = q
    rim = [e for e in b.edges if e.is_boundary and all(abs(d_) < .9 for d_ in torn(*np.array([v.co for v in e.verts]).T, g))]; b.normal_update()
    got = bmesh.ops.extrude_edge_only(b, edges=rim); up = [q for q in got['geom'] if isinstance(q, bmesh.types.BMVert)]; fc = [q for q in got['geom'] if isinstance(q, bmesh.types.BMFace)]; rng = np.random.default_rng(3); mid_ = {}
    from tears import TEARS
    for v in up:
        cx, cz, w_, h_ = min(TEARS[g], key=lambda t: math.hypot((abs(v.co.x) - t[0]) / t[2], (v.co.z - t[1]) / t[3])); to = V((g * cx, v.co.y, cz)) - v.co; v.co += to.normalized() * rng.uniform(.0009, .0017) + V((0, .0016, 0))
    for f in fc: f.material_index = 1
    b.to_mesh(o.data); b.free()
def strip(L, r, n=3): L = np.asarray(L, float); t = unit(np.gradient(L, axis=0)); u = unit(np.cross(t, (.3, 1, .2))); v = np.cross(t, u); r = np.broadcast_to(r, len(L)); return loft([[p + (a * math.cos(k * 2 * math.pi / n) + b * math.sin(k * 2 * math.pi / n)) * q for k in range(n)] for p, a, b, q in zip(L, u, v, r)])
def join(obs, name):
    v, f = [], []
    for o in obs: k = len(v); v += [tuple(p) for p in points(o)]; f += [tuple(i + k for i in p.vertices) for p in o.data.polygons]; bpy.data.objects.remove(o)
    return raw(name, v, f)
def jeans(g):
    from tears import TEARS
    m = 112; F_ = np.arange(m) * 2 * math.pi / m; zs = np.r_[np.linspace(1.125, .960, 34), np.linspace(.954, .700, 50), np.linspace(.695, .520, 44), np.linspace(.514, .036, 80)]; F2, Z = np.broadcast_to(F_, (len(zs), m)), np.broadcast_to(zs[:, None], (len(zs), m)); rng = np.random.default_rng(4 + g); G = LEGF.at(F2, Z); C = leg_mid(Z.ravel()).reshape(G.shape); out = unit((G - C) * (1, 1, 0))
    f = folds(F2, Z, LEG_FOLDS); f = np.where((G[..., 0] < .014) & (Z > .90), 0, f); d = torn(*(G.reshape(-1, 3) * (g, 1, 1)).T, g).reshape(f.shape); f = f * step(.2, .9, d); G = G + out * f[..., None]; G[..., 2] = Z + (hem_at(F2) - .036) * (1 - step(.05, .26, Z)); G[-1, :, 2] += rng.uniform(-.004, .005, m); G[..., 0] = np.maximum(G[..., 0], np.where(Z > .975, 0, .0025))
    for i in np.nonzero(zs > .965)[0]:      # both halves meet in the middle, front and back, without a notch
        k = np.nonzero(G[i, :, 0] < .0075)[0]
        if len(k) > 2: G[i, k[0], 1] = 1.5 * G[i, k[0] - 1, 1] - .5 * G[i, k[0] - 2, 1]; G[i, k[-1], 1] = 1.5 * G[i, (k[-1] + 1) % m, 1] - .5 * G[i, (k[-1] + 2) % m, 1]; G[i, k, 0] = 0
    nm = 'l' if g > 0 else 'r'; G = G * (g, 1, 1)
    o = sheet(G, 'jeans_' + nm, JEANS, w_jeans, closed=True, skip=lambda c_: abs(c_[0]) < .0010 and c_[2] > .97); before = len(o.data.polygons); rip(o, g); e = np.array([p.material_index for p in o.data.polygons], np.int32); o.data.attributes['edge'].data.foreach_set('value', e)
    for p in o.data.polygons: p.material_index = 0; p.use_smooth = True
    e = G[-1]; cc = e.mean(0); inn = e + (cc - e) * .10; sheet(np.array([e, inn + (0, 0, .001), inn + (0, 0, .012)]), 'hem_' + nm, '8fa0ae', w_jeans, closed=True, centre=tuple(cc + (0, 0, .2)))
    # frayed: loose threads at the hem, and white ones left across each hole
    T_ = BVHTree.FromPolygons([tuple(p) for p in G.reshape(-1, 3)], [(i * m + j, i * m + (j + 1) % m, (i + 1) * m + (j + 1) % m, (i + 1) * m + j) for i in range(len(zs) - 1) for j in range(m)]); H = []
    for j in rng.choice(m, 46, replace=False): p = e[j] + (0, 0, .002); s_ = rng.uniform(.006, .017); d_ = unit((p - cc) * (1, 1, 0)); H.append(strip([p, p + d_ * .0010 + (rng.uniform(-.002, .002), 0, -s_ * .5), p + d_ * rng.uniform(-.001, .003) + (rng.uniform(-.004, .004), 0, -s_)], [.0010, .0009, .0004]))
    done(join(H, 'fray_' + nm), 'fray_' + nm, None, 'b9c8d3', 'cloth', None, both=False, weights=w_jeans); H = []
    for cx, cz, w_, h_ in TEARS[g]:
        n_ = max(1, int(h_ / .0042))
        for k in range(n_):
            z = cz + (-1 + (2 * k + 1) / n_ + rng.uniform(-.10, .10)) * h_ * .86; half = w_ * math.sqrt(max(.05, 1 - ((z - cz) / h_) ** 2)) * 1.02; sag = rng.uniform(.0005, .0040); tilt_ = rng.uniform(-.0025, .0025); L = []
            whole = rng.random() > .25; stop_ = 1 if whole else rng.uniform(-.5, .3)
            for t in np.linspace(-1, stop_, 9): x = g * cx + t * half; zz = z - 1.6 * (t * half) ** 2 - sag * (1 - t * t) + tilt_ * t - (0 if whole else .006 * max(0, t - stop_ + .5) ** 2); h = T_.ray_cast(V((x, -.4, zz)), V((0, 1, 0))); L.append((x, (h[0].y if h[0] else -.03) + .0010 * (1 - t * t), zz))
            H.append(strip(L, [.0007] + [.00085] * 7 + [.0007 if whole else .0003]))
    done(join(H, 'threads_' + nm), 'threads_' + nm, None, 'dfe6ea', 'cloth', None, both=False, weights=w_jeans)
jeans(1); jeans(-1)
LEGS = tree_of('jeans_l', 'jeans_r'); WAIST = tree_of('jeans_l', 'jeans_r', 'shirt')
belt = band('belt', WAIST, (0, .005, BELT_Z), (0, 0, 1), (0, -1, 0), .0185, .0050, BELT, 'leather', fixed('pelvis'), n=88, reach=.26, tight=14)
for i, a in enumerate((32, -32, 78, -78, 180)):
    p, d = belt(a); t = np.cross((0, 0, 1), d); done(loft([[p + t * i_ * .0062 + d * j_ + np.array((0, 0, z)) for i_, j_ in ((-1, -.004), (1, -.004), (1, .0028), (-1, .0028))] for z in (-.026, .025)]), f'loop{i}', None, '3f5872', 'cloth', .0012, 1, both=False, weights=fixed('pelvis'))
p, d = belt(0); frame_piece('buckle', p - d * .001, d, (0, 0, 1), .0280, .0240, .0058, .0064, STEEL, fixed('pelvis'))
p, d = belt(16); done(loft([[p + np.cross((0, 0, 1), d) * i_ * .0045 + d * j_ + np.array((0, 0, z)) for i_, j_ in ((-1, -.003), (1, -.003), (1, .003), (-1, .003))] for z in (-.0215, .0215)]), 'keeper', None, BELT, 'leather', .001, 1, both=False, weights=fixed('pelvis'))
def seen(T, x, z, back=False): h = T.ray_cast(V((x, .5 if back else -.5, z)), V((0, -1 if back else 1, 0))); n = np.array(h[1]); return np.array(h[0]), n if n[1] * (1 if back else -1) > 0 else -n
SEAT = [(-.041, .052), (.041, .052), (.038, -.034), (0, -.056), (-.038, -.034)]; q, n_ = seen(LEGS, .083, 1.000, True); ax_ = unit(np.cross((0, 0, 1), n_)); ax_ = ax_ if ax_[0] > 0 else -ax_; patch('seat_l', LEGS, SEAT, q, -n_, ax_, np.array((0, 0, 1.)), .0036, JEANS, 'cloth', w_jeans, .0010, True, rows=(.93, .82, .68, .52, .36, .18))      # back pockets, sewn on
for k_, (x, z) in enumerate(((.070, 1.070), (.128, 1.030))): q, n_ = seen(LEGS, x, z); done(turned([(0, .0036), (.5, .0038), (1, .0018)], q - n_ * .0006, q + n_ * .0016, 10), f'rivet{k_}_l', None, 'a07a52', 'metal', None, weights=fixed('pelvis'))

# ---- laced boots of worn leather
FY = .016; FOOT = [(.104, .026, .074), (.098, .038, .104), (.083, .046, .124), (.054, .049, .136), (.022, .050, .140), (-.012, .050, .132), (-.048, .051, .112), (-.084, .053, .092), (-.116, .055, .080), (-.144, .0535, .073), (-.166, .047, .065), (-.182, .035, .055), (-.190, .019, .043)]      # from heel to toe: y, half width, how high
FT = np.array(FOOT)[::-1].copy(); FT[:, 0] += FY; foot_x = lambda y: .094 + .09 * (.05 - np.minimum(y, .076)) * step(.09, -.015, y)
def foot_ring(y, grow=0., low=.024, n=26): w, t = np.interp(y, FT[:, 0], FT[:, 1]) + grow, np.interp(y, FT[:, 0], FT[:, 2]) + grow; a = np.linspace(0, math.pi, n); e = .74; return [(foot_x(y) + w * np.sign(math.cos(k)) * abs(math.cos(k)) ** e, y, low + (t - low) * abs(math.sin(k)) ** (e * 1.1)) for k in a]
ys = np.r_[np.linspace(.104, .084, 7), np.linspace(.073, -.150, 30), np.linspace(-.158, -.190, 9)] + FY; done(loft([foot_ring(y) for y in ys]), 'boot_l', None, BOOT, 'boot', None, weights=boots)
yc = np.r_[-.124, -.1245, np.linspace(-.128, -.156, 7), np.linspace(-.164, -.1915, 9)] + FY; done(loft([foot_ring(y, .0008 if i == 0 else .0032 - (.001 if y < -.178 + FY else 0)) for i, y in enumerate(yc)]), 'toecap_l', None, '3d3734', 'boot', None, weights=boots)
yh = np.r_[np.linspace(.1055, .084, 7), np.linspace(.076, .046, 6), .0425, .042] + FY; done(loft([[(x_, y_, min(z_, .024 + (z_ - .024) * .74)) for x_, y_, z_ in foot_ring(y, .0030 if i < len(yh) - 1 else .0005)] for i, y in enumerate(yh)]), 'counter_l', None, '3d3734', 'boot', None, weights=boots)      # the stiff heel piece
def shaft():
    m = 44; As = np.arange(m) * 2 * math.pi / m; G = np.array([np.stack([*oval(As, .0455, -.022 + FY, .088 + FY, .92, .0945), np.full(m, z)], 1) for z in np.linspace(.098, .235, 12)]); sheet(G, 'shaft_l', BOOT, boots, closed=True, thick=.004, inside='2b2422', both=True, kind='boot'); band('shaft_pad_l', tree_of('shaft_l'), (.0945, .049, .222), (0, 0, 1), (0, -1, 0), .010, .0040, '2e2927', 'boot', boots, True, n=36, reach=.09)
shaft(); BT = tree_of('boot_l', 'toecap_l')
def sole(name, y0, y1, z0, z1, grow, colour, w=.0015):
    q = np.linspace(y0, y1, 28) + FY; o = [(foot_x(y) + np.interp(y, FT[:, 0], FT[:, 1]) + grow, y) for y in q] + [(foot_x(y) - np.interp(y, FT[:, 0], FT[:, 1]) - grow, y) for y in q[::-1]]; return done(slab(o, 'z', z0, z1), name, None, colour, 'sole', w, 1, weights=boots)
sole('sole_edge_l', .107, -.194, .020, .030, .0048, '332c2a'); sole('heel_l', .107, .038, .0, .021, .0036, SOLE); sole('tread_l', .010, -.193, .0, .021, .0030, SOLE)
def on_boot(x, y, lift=0.): h = BT.ray_cast(V((x, y, .3)), V((0, 0, -1))); n = np.array(h[1]); n = n if n[2] > 0 else -n; return np.array(h[0]) + n * lift, n
def laces():
    Y = np.linspace(-.102, -.038, 6) + FY
    for g_ in (-1, 1):      # the two leather flaps the laces pull together, with an eyelet at each
        R = []
        for y in np.linspace(-.110, -.022, 14) + FY: R.append([on_boot(foot_x(y) + g_ * x, y, h)[0] for x, h in ((.0095, 0), (.0095, .0030), (.0150, .0034), (.0240, .0030), (.0300, .0024), (.0300, -.001))])
        done(loft(R), f'flap{"a" if g_ < 0 else "b"}_l', None, '3d3734', 'boot', None, weights=boots)
    P = [[on_boot(foot_x(y) + g_ * .0165, y, .0052 if g_ else .0042) for g_ in (-1, 0, 1)] for y in Y]
    for i, r in enumerate(P):
        for g_, k in ((0, 'a'), (2, 'b')): c, n = r[g_]; done(turned([(0, .0034), (.6, .0034), (1, .0024)], c - n * .0026, c - n * .0004, 8), f'eyelet{k}{i}_l', None, '8a8580', 'metal', None, weights=boots)
    for i in range(5):
        for a, b, k in ((0, 2, 'a'), (2, 0, 'b')): done(strip(curve([P[i][a][0], (P[i][1][0] + P[i + 1][1][0]) / 2 + (0, 0, .0022 if k == 'a' else .0008), P[i + 1][b][0]], 8), .0019, 6), f'lace_{k}{i}_l', None, '15110f', 'dark', None, weights=boots)
laces()
if globals().get('STOP') == 'legs': raise SystemExit

# ---- the white jacket, worn open: it hangs from chest and shoulder blades and ends at the hips, with room for belt and jeans
T_JK = Form(felt(no_arm, lambda p: .013 + .021 * step(1.20, 1.11, p[:, 2])), trunk_mid, FRONT, LEFT, Z_, hull=1., soft=3); _c = int(np.searchsorted(Z_, 1.375))
for i in range(_c - 1, -1, -1): T_JK.R[i] = np.maximum(T_JK.R[i], T_JK.R[i + 1] * .9958)
T_JK.smooth(4)
# its own bones, coat0_1, coat0_2 and so on, which the game swings by itself. Angles: 0 front, 90 his left
COAT, COAT_Z = [46, 76, 108, 150, 210, 252, 284, 314], (1.375, 1.210, HEM_Z)
def w_strap(p):
    out = _trunk(p); zero = np.zeros(len(p))
    for k in [k for k in out if k.startswith(('upperarm', 'clavicle', 'neck'))]: out['spine_03'] = out.get('spine_03', zero) + out.pop(k)
    hips = .92 * step(1.215, 1.105, p[:, 2]) * step(.015, .070, p[:, 1]); out = {k: v * (1 - hips) for k, v in out.items()}; out['pelvis'] = out.get('pelvis', zero) + hips; return out
def w_jacket(p):
    z = p[:, 2]; out = _jacket(p); zero = np.zeros(len(p)); low = out.pop('pelvis', zero) + out.pop('spine_01', zero)
    for k in [k for k in out if k.startswith(('thigh', 'lowerarm', 'hand', 'Head'))]: low = low + out.pop(k)
    out['spine_02'] = out.get('spine_02', zero) + low; low_ = step(1.15, 1.05, z) * .55; held = np.exp(-(((p - (0, .012, 1.381)) @ np.array((.855, 0, .519))) / .050) ** 2) * (p[:, 0] > 0); above = (p[:, 0] > 0) * (((p - (0, .012, 1.381)) @ np.array((.855, 0, .519))) > 0); free = step(1.410, 1.235, z) * .95 * (1 - .5 * low_) * (1 - .92 * held) * (1 - .55 * above) * (1 - .60 * step(.05, .11, p[:, 1])) * (1 - sum(out.get(k, zero) for k in ('upperarm_l', 'upperarm_r'))); second = step(1.270, 1.110, z); out['spine_02'] = out['spine_02'] - low * low_; out['pelvis'] = low * low_      # the back is held down by strap and bat, the fronts hang free
    out = {k: v * (1 - free) for k, v in out.items()}; a = np.clip(np.degrees(np.arctan2(p[:, 0], -p[:, 1] + .01)) % 360, COAT[0], COAT[-1])
    for i in range(len(COAT)):
        near = np.maximum(0, np.where(a <= COAT[i], 1 - (COAT[i] - a) / (COAT[i] - COAT[i - 1] if i else 99), 1 - (a - COAT[i]) / (COAT[i + 1] - COAT[i] if i < len(COAT) - 1 else 99))); near = near * near * (3 - 2 * near); out[f'coat{i}_1'] = free * near * (1 - second); out[f'coat{i}_2'] = free * near * second
    tight = 1 - step(.030, .085, abs((p - (0, .012, 1.381)) @ np.array((.855, 0, .519)))); under = w_strap(p)      # the strap holds it down: there both move as one
    out = {k: out.get(k, 0) * (1 - tight) + under.get(k, 0) * tight for k in {*out, *under}}; hips = .92 * step(1.215, 1.105, z) * step(.015, .070, p[:, 1])      # behind, its lower edge rides on the belt, or belt and seat come through when he leaps
    out = {k: v * (1 - hips) for k, v in out.items()}; out['pelvis'] = out.get('pelvis', 0) + hips; return on_shoulder(p, out)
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
J_Z = lambda z: np.interp(z, [1.12, 1.33, 1.45, 1.57], [HEM_Z + .03, 1.285, 1.410, 1.53])      # heights drawn for the first Zeke's jacket
J_FOLDS = [(a, J_Z(b), c, J_Z(d), w, h) for a, b, c, d, w, h in [(128, 1.44, 146, 1.33, .012, .006), (112, 1.40, 134, 1.27, .011, .006), (150, 1.30, 176, 1.24, .012, .005), (70, 1.43, 56, 1.33, .011, .006), (84, 1.41, 66, 1.27, .012, .007), (40, 1.44, 58, 1.49, .012, .004), (100, 1.36, 88, 1.22, .012, .006)]]; J_FOLDS += [(-a, b - .012, -c + 6, d + .010, w, h * .9) for a, b, c, d, w, h in J_FOLDS]
FLUTES = [(47, 6, .005), (74, 7, .008), (92, 6, .010), (109, 8, .009), (131, 7, .007), (158, 10, .005)]      # soft folds that thin cloth hangs in: angle, how wide, how deep at the hem
def jacket():
    m = 201; zs = np.r_[np.linspace(HEM_Z, 1.425, 88), np.linspace(1.430, 1.500, 18), np.linspace(1.503, 1.566, 24)]; G = np.zeros((len(zs), m, 3))
    for i, z in enumerate(zs):
        P = T_JK.at(np.linspace(0, math.pi, 500), np.full(500, z)); x, y = P[:, 0], P[:, 1]; xe = min(float(edge_x(z)), x.max() * .84); k = max(1, int(np.argmax(x > xe))); x, y = np.r_[xe, x[k:]], np.r_[np.interp(xe, x[k - 1:k + 1], y[k - 1:k + 1]), y[k:]]; s_ = np.r_[0, np.cumsum(np.hypot(np.diff(x), np.diff(y)))]; t = np.linspace(0, s_[-1], m // 2 + 1); h = np.stack([np.interp(t, s_, x), np.interp(t, s_, y), np.full(len(t), z)], 1); h[-1, 0] = 0; G[i] = np.vstack([h[:-1], h[::-1] * (-1, 1, 1)])
    q = G * (1, 1, 0) - (0, .012, 0); ang = np.degrees(np.arctan2(q[..., 0], -q[..., 1])); z = G[..., 2]; near_ = np.abs(G[..., 0]) - edge_x(z); f = folds(np.radians(ang), z, J_FOLDS, .15) * step(0, .035, near_); low = step(1.36, 1.07, z); wave = np.zeros(z.shape)
    for g in (1, -1):
        for a_, w_, h_ in FLUTES: c_ = a_ + (3 if g < 0 else 0) + 4 * np.sin(z * 14 + a_); d_ = ang * g - c_; wave += h_ * (np.exp(-(d_ / w_) ** 2) - .45 * np.exp(-((d_ - 1.5 * w_) / w_) ** 2)) * low
    front_ = G[..., 1] < .01; lap = step(.055, 0, near_) * front_; G = G + unit(q) * (f + wave)[..., None]; G[..., 1] -= .020 * lap * step(1.43, 1.18, z); G[..., 0] += np.sign(G[..., 0]) * .010 * step(.022, 0, near_) * front_ * step(1.48, 1.27, z)      # the open edges swing forward and turn out
    G[..., 2] += (-.014 * lap - .30 * wave + .004 * np.sin(np.radians(ang) * 3.1 + .8)) * step(HEM_Z + .12, HEM_Z, z); sheet(G, 'jacket', CREAM, w_jacket, thick=.0028, inside=LINING, hide=lambda c, k: k == 2 and c[2] > 1.34 and abs(c[0]) > .125); return G
JG = jacket(); JT = tree_of('jacket')
def on(name_tree, x, z, back=False): h = name_tree.ray_cast(V((x, .5 if back else -.5, z)), V((0, -1 if back else 1, 0))); return np.array(h[0]), (lambda n: n if n[1] * (1 if back else -1) > 0 else -n)(np.array(h[1]))
# chest and hip pockets: a black strip in a sewn frame, with a small zip pull
def pocket(name, x, z, w, h, turn, frame_, back=False, both=True):
    q, n = on(JT, x, z, back); c, s = math.cos(math.radians(turn)), math.sin(math.radians(turn)); R = lambda L: [(a * c - b * s, a * s + b * c) for a, b in L]; box_ = lambda a, b: [(-a, b), (a, b), (a, -b), (-a, -b)]; n = unit(n * (1, 1, .3)); ax = unit(np.cross((0, 0, 1), n)); ax = ax if ax[0] > 0 else -ax; up = np.cross(n, ax); up = up if up[2] > 0 else -up
    patch(name + '_frame_l', JT, R(box_(w + frame_, h + frame_)), q, -n, ax, up, .0028, 'd9d2c4', 'cloth', w_jacket, .0012, both, rows=(.8, .5, .2), smooth=2); patch(name + '_l', JT, R(box_(w, h)), q, -n, ax, up, .0046, BLACK, 'leather', w_jacket, .0010, both, rows=(.8, .5, .2), smooth=2)
    if not back: e = np.array(R([(w * .88, 0)])[0]); p = q + ax * e[0] + up * e[1] + n * .005; done(loft([[p + ax * i * .0032 + n * j * .0012 + np.array((0, 0, dz)) for i, j in ((-1, -1), (1, -1), (1, 1), (-1, 1))] for dz in (.002, -.020)]), name + '_pull_l', None, STEEL, 'metal', .0006, 1, both=both, weights=w_jacket)

# sleeves: cut over the real arm, a little room inside, folds at the elbow and pushed up at the wrist
S_FOLDS = [(a, b * .92, c, d * .92, w, h * .9) for a, b, c, d, w, h in [(100, 0.07, 175, 0.115, 0.0126, 0.0100), (75, 0.14, 150, 0.172, 0.0117, 0.0100), (-100, 0.1, -170, 0.13, 0.0126, 0.0110), (60, 0.215, 140, 0.232, 0.0117, 0.0120), (170, 0.205, 240, 0.226, 0.0108, 0.0120), (150, 0.25, 95, 0.275, 0.0117, 0.0125), (200, 0.265, 268, 0.288, 0.0117, 0.0115), (20, 0.29, 85, 0.322, 0.0117, 0.0115), (-15, 0.325, -85, 0.302, 0.0117, 0.0115), (105, 0.345, 170, 0.368, 0.0117, 0.0115), (-110, 0.355, -175, 0.38, 0.0117, 0.0115), (30, 0.395, 100, 0.418, 0.0108, 0.0115), (-30, 0.41, -100, 0.425, 0.0108, 0.0105), (110, 0.432, 200, 0.445, 0.009, 0.0090), (-60, 0.15, -140, 0.185, 0.011, 0.009), (160, 0.31, 230, 0.335, 0.011, 0.009), (10, 0.18, 70, 0.205, 0.011, 0.008), (-160, 0.255, -100, 0.28, 0.011, 0.01)]]
S_END = L2 - .052; TS = np.linspace(-.080, S_END + .004, 84); _at = np.arange(.03, L2 + .012, .006)
SLF = Form(felt((BP[:, 0] > 0) & (arm_all > .2) & ((_t - S0) @ U < L2 + .03), .0095), arm_mid, sx, sy, _at, hull=1., soft=5, reach=.16)
SLF.R = np.maximum(SLF.R, 1 / np.sqrt((np.cos(np.arange(SLF.n) * 2 * math.pi / SLF.n)[None] / np.interp(_at, [.05, .25, L2], [.050, .047, .0415])[:, None]) ** 2 + (np.sin(np.arange(SLF.n) * 2 * math.pi / SLF.n)[None] / np.interp(_at, [.05, .25, L2], [.058, .053, .0455])[:, None]) ** 2)); SLF.smooth(3)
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
    m = 52; As = np.arange(m) * 2 * math.pi / m; G = tube_arm(TS, As, TS * 0); f = folds(np.broadcast_to(As, G.shape[:2]), np.broadcast_to(TS[:, None], G.shape[:2]), S_FOLDS, .060); G = G + unit(G - G.mean(1, keepdims=True)) * f[..., None]; sheet(G, 'sleeve_l', CREAM, w_sleeve, closed=True, both=True)
    ts = S_END + np.array([-.002, -.008, -.0095, -.007, 0, .025, .046, .0495, .0505, .047, .030, .000]); gr = np.array([.001, .003, .0055, .0072, .0078, .0084, .0088, .0080, .0060, .0038, .0025, .0015]); sheet(tube_arm(ts, As, gr), 'cuff_l', CREAM, w_sleeve, closed=True, both=True)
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
    u.data.vertices.foreach_set('co', P.astype(np.float32).ravel()); u.data.update(); nv = np.empty(len(P) * 3, np.float32); u.data.vertices.foreach_get('normal', nv); nv = nv.reshape(-1, 3); P += nv * (FILL * np.exp(-((P[:, 0] - .130) / .036) ** 2) * step(.25, .85, nv[:, 2]) * zo)[:, None]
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
melt(); ST = tree_of('sleeve_l'); CU = tree_of('cuff_l'); JT = tree_of('jacket')
pocket('chest', .137, 1.385, .029, .0056, 6, .0042); pocket('hip', .150, 1.215, .030, .0078, 64, .0042); pocket('back', .068, 1.415, .050, .0066, 0, .0032, True)
cuff_ = band('cuff_strap_l', CU, arm_c(np.array(S_END + .024)), U, sx, .0088, .0028, BLACK, 'leather', w_sleeve, True, n=40, reach=.12, tight=2, arc=(-150, 95))
for k_, a_ in enumerate((88, -142)): p, d = cuff_(a_); done(turned([(0, .0042), (.5, .0044), (1, .0026)], p - d * .001, p + d * .0017, 10), f'snap{k_}_l', None, STEEL, 'metal', None, weights=w_sleeve)
COL = np.radians(np.linspace(44, 316, 113)); COL_W = np.degrees(np.minimum(COL, 2 * math.pi - COL)); w_col = lambda p: (lambda n: {'spine_03': 1 - n, 'neck_01': n})(.35 * step(1.55, 1.61, p[:, 2]))
def collar():      # it stands, and falls open in front
    foot = np.interp(COL_W, [44, 90, 180], [1.524, 1.553, 1.560]); tall = np.interp(COL_W, [44, 60, 110, 180], [.042, .046, .050, .052]); flare = np.interp(COL_W, [44, 80, 180], [.015, .016, .009]); low = T_JK.at(COL, foot, .0006); neck = T_IN.at(COL, np.full(len(COL), 1.560), .0255); rows = []
    for t in np.linspace(0, 1, 13): k = float(step(0, .45, np.array(t))); o_ = unit((neck - (0, .046, 0)) * (1, 1, 0)); q = neck + o_ * (flare * t)[:, None]; r = low + (q - low) * k; r[:, 2] = foot + tall * t; rows.append(r)
    R = np.array(rows); sheet(R, 'collar', CREAM, w_col, thick=.0030, inside=LINING, centre=(0, .045, 1.56)); return R
CG = collar(); CT = tree_of('collar')
def zips():      # the zip along both open edges: dark tape and small steel teeth
    k_ = np.nonzero((JG[:, 0, 2] > HEM_Z - .03) & (JG[:, 0, 2] < 1.520))[0]; e = JG[k_][:, 0]; i2 = JG[k_][:, 4]; t_ = unit(i2 - e); d = unit(np.gradient(e, axis=0)); n = unit(np.cross(d, t_)); n = np.where(n[:, 1:2] < 0, n, -n); R = [[a + t * .0005 + m_ * .0006, a + t * .0005 + m_ * .0018, a + t * .0068 + m_ * .0018, a + t * .0068 - m_ * .0004] for a, t, m_ in zip(e, t_, n)]
    done(loft(R), 'zip_l', None, BLACK, 'leather', None, weights=w_jacket); s = np.r_[0, np.cumsum(np.linalg.norm(np.diff(e, axis=0), axis=1))]; H = []
    for q in np.arange(.004, s[-1] - .003, .0052):
        a, t, m_, u = [np.array([np.interp(q, s, X[:, c]) for c in range(3)]) for X in (e, t_, n, d)]; c = a + t * .0010 + m_ * .0016; H.append(loft([[c + t * x * .0026 + u * y * .0013 + m_ * h for x, y in ((-1, -1), (1, -1), (1, 1), (-1, 1))] for h in (-.0008, .0013)]))
    done(join(H, 'teeth_l'), 'teeth_l', None, STEEL, 'metal', None, weights=w_jacket); a = e[2] + t_[2] * .002 + n[2] * .003; done(loft([[a + t_[2] * x * .0042 * k + n[2] * y * .0016 + np.array((0, 0, dz)) for x, y in ((-1, -1), (1, -1), (1, 1), (-1, 1))] for dz, k in ((.010, .8), (-.002, 1), (-.004, .45), (-.026, .6))]), 'slider_l', None, STEEL, 'metal', .0006, 1, both=False, weights=w_jacket)
zips()
def hem_band():      # the jacket's lower edge, sewn on as a band of its own
    R = []; e = JG[:9]; mid = JG[0].mean(0)
    for j in range(JG.shape[1]):
        q = e[:, j]; o_ = unit((q[0] - mid) * (1, 1, 0)); R.append([q[0] + o_ * .0002 - (0, 0, .0008), q[0] + o_ * .0020 - (0, 0, .0004), q[3] + o_ * .0022, q[6] + o_ * .0020, q[6] - o_ * .0006])
    done(loft(R), 'hem_band', None, CREAM, 'cloth', None, both=False, weights=w_jacket)
hem_band()
q = CG[7, 3]; q2 = CG[7, 9]; d_ = unit(np.cross(unit(q2 - q), (0, 0, 1.))); d_ = d_ if d_[1] < 0 else -d_      # a small tab with a snap on the left end of the collar
done(loft([[q + (q2 - q) * s_ + d_ * h + np.array((0, 0, z)) for h, z in ((.0005, -.008), (.0038, -.0074), (.0038, .0074), (.0005, .008))] for s_ in np.linspace(-.35, 1, 5)]), 'tab', None, 'd9d2c4', 'cloth', .0008, 1, both=False, weights=w_col); done(turned([(0, .0040), (.5, .0042), (1, .0024)], q + d_ * .0034, q + d_ * .0060, 10), 'tab_snap', None, STEEL, 'metal', None, both=False, weights=w_col)

# ---- chains
def ring(c, a, b, l, w, r, name, weights, n=10, k=5):      # one link: long way a, wide way b
    c, a = np.array(c), unit(np.array(a)); b = unit(b - a * (b @ a)); d = np.cross(a, b); R = []
    for i in range(n): q = 2 * math.pi * i / n; o = a * math.cos(q) * l + b * math.sin(q) * w; e = unit(a * math.cos(q) * w + b * math.sin(q) * l); R.append([c + o + (e * math.cos(2 * math.pi * j / k) + d * math.sin(2 * math.pi * j / k)) * r for j in range(k)])
    done(raw(name, [p for x in R for p in x], [(i * k + j, i * k + (j + 1) % k, ((i + 1) % n) * k + (j + 1) % k, ((i + 1) % n) * k + j) for i in range(n) for j in range(k)]), name, None, STEEL, 'metal', None, both=False, weights=weights)
def chain(name, line_, out, l, w, r, weights):      # out: which way is away from the body at each point
    L = curve(line_, 400); s = np.r_[0, np.cumsum(np.linalg.norm(np.diff(L, axis=0), axis=1))]; n = int(s[-1] / (l * 1.55)); t = unit(np.gradient(L, axis=0))
    for i in range(n): q = (i + .5) / n * s[-1]; c = np.array([np.interp(q, s, L[:, k]) for k in range(3)]); d = np.array([np.interp(q, s, t[:, k]) for k in range(3)]); o = np.array(out(c), float); sd = np.cross(d, o); ring(c, d, unit(sd) + unit(o) * (.45 if i % 2 else -.45), l, w, r, name, weights)
SH = tree_of('shirt', 'throat'); neck = []
for a in np.radians(np.linspace(-72, 72, 19)):      # its ends lie under the collar
    z = 1.542 - .098 * (np.cos(a / 2) ** 2) ** 3.4; dr = np.array((math.sin(a), -math.cos(a), 0)); h = SH.ray_cast(V(np.array((0, .035, z)) + dr * .35), V(-dr), .5); neck.append(np.array(h[0]) + dr * .0046 + (0, 0, .001))
chain('necklace', neck, lambda c: (c[0], c[1] - .03, .2), .0066, .0040, .0013, spine)
pf, df = belt(38); pb, db = belt(128); q0, q1 = pf + df * .007 - (0, 0, .024), pb + db * .007 - (0, 0, .024); hang_ = [q0]
for t, dz in ((.18, .066), (.38, .112), (.58, .126), (.78, .092), (.90, .048)):
    a = math.radians(38 + 90 * t); z = BELT_Z - .024 - dz; dr = np.array((math.sin(a), -math.cos(a), 0)); h = LEGS.ray_cast(V(np.array((0, .01, z)) + dr * .5), V(-dr), .5); hang_.append(np.array(h[0]) + dr * .008)
chain('pants_chain', hang_ + [q1], lambda c: (c[0], c[1], 0), .0084, .0052, .0017, legs)
for i, (p, d) in enumerate(((q0, df), (q1, db))): done(turned([(0, .0045), (.3, .0060), (.7, .0060), (1, .0035)], p + (0, 0, .016), p - (0, 0, .008), 8), f'clasp{i}', None, STEEL, 'metal', None, both=False, weights=fixed('pelvis'))

# ---- the strap for his bat: over the right shoulder, across chest and back, under the left arm
def loop_of(name, P, n, k):      # a closed band, n steps round and k points across, that knows where on it each spot lies
    o = raw(name, P, [(i * k + j, i * k + (j + 1) % k, ((i + 1) % n) * k + (j + 1) % k, ((i + 1) % n) * k + j) for i in range(n) for j in range(k)]); L_ = o.data.uv_layers.new(name='along').data
    for p in o.data.polygons:
        q = [divmod(v, k) for v in p.vertices]; far_i, far_j = max(a for a, _ in q) - min(a for a, _ in q) > 1, max(b for _, b in q) - min(b for _, b in q) > 1
        for l, (a, b) in zip(p.loop_indices, q): L_[l].uv = ((b + k * (far_j and b == 0)) / k, (a + n * (far_i and a == 0)) / n)
    return o
def strap():
    trees = (JT, ST, SH, LEGS); c0 = np.array((.0, .012, 1.381)); dn = unit(np.array((.262, 0, -.432))); ax = unit(np.cross(dn, (0, 1, 0))); n = 110; A = np.arange(n) * 2 * math.pi / n; D = np.cos(A)[:, None] * np.array((0, -1., 0)) + np.sin(A)[:, None] * dn; r = np.full(n, np.nan); edge_ = np.full((n, 3), np.nan)
    for i in range(n):
        for j_, s in enumerate((-.8, 0, .8)):
            o = c0 + ax * s * .019
            for k, t in enumerate(trees):
                if k == 1 and D[i][0] > .3: continue      # not around the left arm
                h = t.ray_cast(V(o + D[i] * .5), V(-D[i]), .5)
                if h[0]: edge_[i, j_] = np.nanmax([edge_[i, j_], .5 - h[3]])
    lean = np.clip(np.nan_to_num((edge_[:, 2] - edge_[:, 0]) / (1.6 * .019)), -2.2, 2.2)      # how the surface below slants across the strap: it lies flat on a flank too
    for _ in range(20): lean = lean * .5 + (np.roll(lean, 1) + np.roll(lean, -1)) * .25
    flat_ = 1 / np.sqrt(1 + lean ** 2); r = np.nanmax(edge_ - lean[:, None] * np.array((-.8, 0, .8)) * .019, 1)
    ok = np.isfinite(r); r = np.interp(np.arange(n), np.nonzero(ok)[0], r[ok]); xy = np.stack([np.cos(A), np.sin(A)], 1)
    for _ in range(60):      # pulled tight, like a rope: it bridges every hollow
        a, b = np.roll(np.arange(n), 1), np.roll(np.arange(n), -1); s = math.sin(A[1]) * 1; chord = r[a] * r[b] * math.sin(2 * A[1]) / np.maximum((r[a] + r[b]) * math.sin(A[1]), 1e-6); r = np.maximum(r, chord)
    r = np.maximum(r, np.convolve(np.r_[r[-3:], r, r[:3]], np.ones(7) / 7, 'valid')) + .0058; prof = [(-1, -.003), (-1, .0034), (-.86, .0046), (.86, .0046), (1, .0034), (1, -.003)]; k = 6; P = [c0 + D[i] * r[i] + ((D[i] - ax * lean[i]) * h + (ax + D[i] * lean[i]) * w * .0190) * flat_[i] for i in range(n) for w, h in prof]; done(loop_of('strap', P, n, k), 'strap', None, STRAP, 'leather', None, both=False, weights=w_strap); return c0, dn, ax, D, r, A
c0, dn, ax, SD, SR, SA = strap(); i_ = int(np.argmin(abs(np.degrees(SA) - 14))); q = c0 + SD[i_] * (SR[i_] + .0045); frame_piece('strap_buckle', q, SD[i_] * (1, 1, .2), ax, .0165, .0245, .0050, .0056, STEEL, w_strap)
# the two leather holders the bat rests in, and where it lies: from its knob above the right shoulder to its end at the left hip
BAT0, BAT1 = np.array((-.165, .206, 1.670)), np.array((.170, .190, .985)); BU = unit(BAT1 - BAT0)
for nm, t, rr in (('holder_top', .30, .0205), ('holder_low', .495, .0290)):
    c = BAT0 + BU * t; o = unit(np.array((0, 1., 0)) - BU * BU[1]); sd = np.cross(BU, o); R = []
    for i in range(24): a = 2 * math.pi * i / 24; d = o * math.cos(a) + sd * math.sin(a); R.append([c + d * (rr + h) + BU * w for w, h in ((-.014, 0), (-.014, .0036), (.014, .0036), (.014, 0))])
    done(loop_of(nm, [p for x in R for p in x], 24, 4), nm, 'spine_03', STRAP, 'leather', None, both=False)
    b = c - o * rr; h = JT.ray_cast(V(b), V((0, -1, 0)), .2); e = np.array(h[0]) if h[0] else b - (0, .03, 0); done(loft([[e * (1 - t_) + (b + o * .002) * t_ + sd * i * .013 + BU * j * .012 for i, j in ((-1, -1), (1, -1), (1, 1), (-1, 1))] for t_ in (-.15, 1)]), nm + '_foot', 'spine_03', STRAP, 'leather', .0015, 1, both=False)


# ---- hands: his own. Gloves of thin leather lie on them, open at the fingers and over the back of the hand
def hands():
    Wt = asks((BP[:, 0] > 0) & (arm_all > .5), .006, 5); hw = share('_l', ('hand', 'index', 'middle', 'ring', 'pinky', 'thumb')); mine = lambda c: (c - S2) @ U > -.055
    o = bare('hand', lambda c: (c[:, 0] > .2) & ((c - S2) @ U > -.055), levels=1, weights=Wt); PARTS.pop(); glove = o.copy(); glove.data = o.data.copy(); scene.collection.objects.link(glove)
    def past(p):      # how far along each finger: below 0 is under the glove
        w = Wt(p); out = np.full(len(p), -1.)
        for c, cutat in dict(index=.62, middle=.62, ring=.62, pinky=.62, thumb=.50).items():
            a, e = at[f'{c}_02_l' if c == 'thumb' else f'{c}_01_l'], at[f'{c}_03_l' if c == 'thumb' else f'{c}_02_l']; d = e - a; on_ = sum(w.get(f'{c}_0{i}_l', np.zeros(len(p))) for i in (1, 2, 3)) > .5; q = ((p - a) @ d) / (d @ d) - cutat; out = np.where(on_, q, out)
        return out
    P_ = points(glove); d = past(P_); F_ = unit(at['middle_01_l'] - S2); K_ = (at['index_01_l'] + at['middle_01_l'] + at['ring_01_l'] + at['pinky_01_l']) / 4; T_ = unit(at['index_01_l'] - at['pinky_01_l']); O_ = np.cross(F_, T_); O_ = O_ if O_[0] > 0 else -O_; c_ = S2 + (K_ - S2) * .60
    b = bmesh.new(); b.from_mesh(glove.data); b.normal_update(); lay = b.verts.layers.float.new('d'); 
    for v in b.verts:
        q = np.array(v.co) - c_; win = math.hypot(q @ F_ / .0150, q @ T_ / .0215) - 1 if v.normal.dot(V(O_)) > .25 else 9.; v[lay] = max(d[v.index] * .6, -win * .5) if win < 1 else d[v.index] * .6
    inside = {v for v in b.verts if v[lay] > 0}; move = {}
    for v in inside:
        q = [v.co.lerp(e.other_vert(v).co, v[lay] / (v[lay] - e.other_vert(v)[lay])) for e in v.link_edges if e.other_vert(v) not in inside]
        if q: move[v] = sum(q, V()) / len(q)
    bmesh.ops.delete(b, geom=[f for f in b.faces if all(v in inside for v in f.verts)], context='FACES')
    for v, q in move.items():
        if v.is_valid: v.co = q
    for _ in range(3):      # clean edges all around
        rim = {v: [e.other_vert(v) for e in v.link_edges if e.is_boundary] for v in b.verts if v.is_valid and v.is_boundary}; new = {v: v.co * .5 + (n[0].co + n[1].co) * .25 for v, n in rim.items() if len(n) == 2}
        for v, q in new.items(): v.co = q
    b.normal_update(); b.verts.layers.float.remove(lay); b.to_mesh(glove.data); b.free(); N = np.array([v.normal for v in glove.data.vertices]); P_ = points(glove); knuckle = sum(np.exp(-(np.linalg.norm(P_ - at[f'{c}_01_l'] - O_ * .010, axis=1) / .0085) ** 2) for c in ('index', 'middle', 'ring', 'pinky')); glove.data.vertices.foreach_set('co', (P_ + N * (.0017 + .0016 * knuckle)[:, None]).ravel()); use(glove, 'SOLIDIFY', thickness=.0011, offset=1, use_even_offset=False, material_offset=0, material_offset_rim=1)
    o['of'] = 'fingers_l'; glove.data.materials.clear(); [glove.data.materials.append(bpy.data.materials.get(n) or bpy.data.materials.new(n)) for n in ('flat', 'edge')]
    for q, n_, c, kd in ((o, 'fingers_l', SKIN, 'skin'), (glove, 'glove_l', BLACK, 'leather')):
        if 'edge' in q.data.attributes: q.data.attributes.remove(q.data.attributes['edge'])
        done(q, n_, None, c, kd, None, weights=Wt)
    return F_, O_
HF, HO = hands(); GT = tree_of('glove_l')
wrist_ = band('wrist_l', GT, S2 + HF * .004, HF, sx, .0095, .0030, '35343b', 'leather', fixed('hand_l'), True, n=34, reach=.06, tight=5); p, d = wrist_(20); done(turned([(0, .0040), (.5, .0042), (1, .0024)], p - d * .001, p + d * .0017, 10), 'wrist_snap_l', None, STEEL, 'metal', None, weights=fixed('hand_l'))
_h = {'GAME': GAME, 'W_': W}; exec(compile(open(B_ + '/hair.py', encoding='utf-8').read(), B_ + '/hair.py', 'exec'), _h); HAIR = _h['into_blender'](arm)
for o in (NAKED,): o.hide_render = True; o.hide_set(True)
import collections; tally = collections.Counter()
for o, _ in PARTS: tally[o['of']] += len(o.data.vertices)
print('LOOK heaviest', tally.most_common(14)); print('LOOK pieces', len(PARTS), 'points', sum(len(o.data.vertices) for o, _ in PARTS))
