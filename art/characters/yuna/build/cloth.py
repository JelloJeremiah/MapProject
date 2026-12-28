"""Yuna's garments: jacket, sleeves, hood, shirt, strap and gloves. Each is its own surface with a lining. The folds are measured off the sculpt,
the outlines come from the drawing."""
from shapes import *
WHITE, LINING, BLUE, BLACK, LEATHER = 'e2e6e6', '5b5568', '2474a8', '202127', '3a302e'
TREE = None
def sculpt():
    global TREE
    with bpy.data.libraries.load(W + '/sculpt.blend') as (a, b): b.objects = ['Sculpt']
    o = b.objects[0]; TREE = BVHTree.FromPolygons([tuple(p) for p in points(o)], [tuple(p.vertices) for p in o.data.polygons]); bpy.data.objects.remove(o)
def hit(o, d, far=.4):      # from outside, looking in
    h = TREE.ray_cast(V(o + d * far), V(-d), far); return np.linalg.norm(np.array(h[0]) - o) if h[0] else np.nan
def fill(R, wrap=False, times=900):      # smooth over what could not be measured
    ok = np.isfinite(R); D = np.where(ok, R, np.nanmean(R))
    for _ in range(times): e = np.pad(D, ((1, 1), (1, 1)), 'edge'); e[:, 0], e[:, -1] = (D[:, -1][np.r_[0, :len(D), -1]], D[:, 0][np.r_[0, :len(D), -1]]) if wrap else (e[:, 0], e[:, -1]); D = np.where(ok, D, (e[:-2, 1:-1] + e[2:, 1:-1] + e[1:-1, :-2] + e[1:-1, 2:]) / 4)
    return D
def soften(D, n, wrap=False):
    for _ in range(n): e = np.pad(D, ((1, 1), (1, 1)), 'edge'); e[:, 0], e[:, -1] = (D[:, -1][np.r_[0, :len(D), -1]], D[:, 0][np.r_[0, :len(D), -1]]) if wrap else (e[:, 0], e[:, -1]); D = D * .5 + (e[:-2, 1:-1] + e[2:, 1:-1] + e[1:-1, :-2] + e[1:-1, 2:]) / 8
    return D
def spikes(R, limit):      # what stands out sharply from its neighbours is not cloth
    e = np.pad(R, 3, 'edge'); med = np.nanmedian(np.stack([np.roll(np.roll(e, a, 0), b, 1)[3:-3, 3:-3] for a in range(-3, 4) for b in range(-3, 4)]), 0); return np.where(np.abs(R - med) > limit, np.nan, R)
def sheet(G, name, colour, weights, closed=False, thick=.007, inside=LINING, both=False, flip=False, kind='cloth', keep_uv=None):
    """A garment surface from a grid of points, given thickness inward, with a lining of another colour."""
    n, m = G.shape[:2]; k = m if closed else m - 1; f = [(i * m + j, i * m + (j + 1) % m, (i + 1) * m + (j + 1) % m, (i + 1) * m + j) for i in range(n - 1) for j in range(k)]; me = bpy.data.meshes.new(name); me.from_pydata([tuple(p) for p in G.reshape(-1, 3)], [], f if not flip else [q[::-1] for q in f]); o = bpy.data.objects.new(name, me); bpy.context.scene.collection.objects.link(o)
    uv = np.stack(np.meshgrid(np.linspace(0, 1, m + closed), np.linspace(0, 1, n)), -1); L = me.uv_layers.new(name='along').data      # where on the garment: round it, and down it
    for p in me.polygons:
        i, j = divmod(p.index, k); c = [(i, j), (i, j + 1), (i + 1, j + 1), (i + 1, j)]; c = c if not flip else c[::-1]
        for l, (a, b) in zip(p.loop_indices, c): L[l].uv = uv[a, b]
    for q in ('flat', 'edge', 'inside'): me.materials.append(bpy.data.materials.get(q) or bpy.data.materials.new(q))
    b = bmesh.new(); b.from_mesh(me); bmesh.ops.remove_doubles(b, verts=b.verts, dist=1e-6); b.to_mesh(me); b.free()
    if thick: use(o, 'SOLIDIFY', thickness=thick, offset=-1, use_even_offset=False, material_offset=2, material_offset_rim=1)
    o['inside'] = inside; return done(o, name, None, colour, kind, None, weights=weights, both=both)
A0, A1, A2 = J('upperarm'), J('lowerarm'), J('hand'); U = unit(A2 - A0); L1, L2 = float((A1 - A0) @ U), float((A2 - A0) @ U)
def arm_share(p, g=1):      # how much each place follows the arm. The jacket and the sleeve ask the same question, so they never part
    q = p * (g, 1, 1); t = (q - A0) @ U; below = np.linalg.norm(q - A0 - np.outer(np.clip(t, 0, 1), U), axis=1); w = step(-.055, .060, t) * (1 - step(.060, .105, below) * (1 - step(.02, .07, q[:, 0] - A0[0]) * step(1.19, 1.27, q[:, 2]))); return w, t
def torso(p):
    z = p[:, 2]; s2 = step(1.045, 1.100, z); s3 = step(1.13, 1.25, z); w = dict(spine_01=1 - s2, spine_02=s2 * (1 - s3), spine_03=s2 * s3)
    for s, g in (('_l', 1), ('_r', -1)):
        a, _ = arm_share(p, g); a = a * (p[:, 0] * g > .05); c = step(.05, .125, p[:, 0] * g) * step(1.27, 1.345, z) * .75 * (1 - a); w = {k: v * (1 - a - c) for k, v in w.items()}; w['upperarm' + s] = a; w['clavicle' + s] = c
    return w
def sleeve(p):
    w = torso(p); a, t = arm_share(p); el = step(L1 - .045, L1 + .045, t); on = t > .03; k = {n: np.where(on & (n != 'upperarm_l'), v * (1 - step(.03, .08, t)), v) for n, v in w.items()}; rest = sum(k.values()); k['upperarm_l'] = k['upperarm_l'] + (1 - rest); k['lowerarm_l'] = k['upperarm_l'] * el; k['upperarm_l'] = k['upperarm_l'] * (1 - el); return k
def hood_w(p): h = step(1.375, 1.455, p[:, 2]); return {'Head': h, 'spine_03': 1 - h}

EDGE_Z, EDGE_X = [1.03, 1.075, 1.10, 1.20, 1.30, 1.36, 1.42], [.086, .084, .080, .068, .056, .050, .040]      # the open front of the jacket
C0, ZC = np.array((0, .004, 0)), 1.235
def jacket():
    m, rows = 113, 56; zs = np.linspace(1.076, ZC, 36); tilt = np.radians(np.linspace(0, 76, rows - 36 + 1))[1:]
    def ray(i, a): return (C0 + (0, 0, zs[i]), np.array((math.sin(a), math.cos(a), 0))) if i < 36 else (C0 + (0, 0, ZC), np.array((math.sin(a) * math.cos(tilt[i - 36]), math.cos(a) * math.cos(tilt[i - 36]), math.sin(tilt[i - 36]))))
    AN = np.radians(np.linspace(0, 176, 89)); R = np.full((rows, 89), np.nan)
    for i in range(rows):
        for j, a in enumerate(AN):
            got = []
            for g in (1, -1):
                o, d = ray(i, a); d = d * (g, 1, 1); r = hit(o, d, .32); p = o + d * r
                if np.isfinite(r) and abs(p[0]) < .148 + .010 * step(1.10, 1.20, p[2]) and p[2] < 1.372: got.append(r)
            if got: R[i, j] = min(got)      # the strap lies on one side only, so the lower of the two sides is cloth
    low = int(np.searchsorted(zs, 1.122)); R[:low] = R[low]; R = spikes(R, .012); side = np.degrees(AN); R[(side > 62) & (side < 118) & (np.arange(rows)[:, None] > 20)] = np.nan
    lim = np.array([[(.156 + .004 * (i > 20)) / max(abs(ray(i, a)[1][0]), .05) for a in AN] for i in range(rows)]); D = soften(np.minimum(fill(R), lim), 1); calm = step(50, 66, side) * step(1.17, 1.23, np.array([ray(i, 0)[0][2] + .2 * ray(i, 0)[1][2] for i in range(rows)]))[:, None]; D = lerp(D, soften(D, 40), calm); print('LOOK jacket measured', np.isfinite(R).mean().round(2)); G = np.zeros((rows, m, 3))
    for i in range(rows):
        P_ = np.array([ray(i, a)[0] + ray(i, a)[1] * r for a, r in zip(AN, D[i])]); k = len(AN) - 1
        while k > 45 and P_[k, 0] < np.interp(P_[k, 2], EDGE_Z, EDGE_X): k -= 1
        x0, x1, xe = P_[k, 0], P_[k + 1, 0] if k + 1 < len(AN) else P_[k, 0] - .01, np.interp(P_[k, 2], EDGE_Z, EDGE_X); f = np.clip((x0 - xe) / max(x0 - x1, 1e-5), 0, 1); end = lerp(P_[k], P_[min(k + 1, len(AN) - 1)], f)
        line = np.vstack([P_[:k + 1], end]); s_ = np.r_[0, np.cumsum(np.linalg.norm(np.diff(line, axis=0), axis=1))]; h = np.stack([np.interp(np.linspace(0, s_[-1], m // 2 + 1), s_, line[:, c]) for c in range(3)], 1); G[i] = np.vstack([h[::-1] * (-1, 1, 1), h[1:]])
    for _ in range(3): G[:, 0] = np.vstack([G[:1, 0], (G[:-2, 0] + 2 * G[1:-1, 0] + G[2:, 0]) / 4, G[-1:, 0]]); G[:, -1] = G[:, 0] * (-1, 1, 1)
    out = unit((G - C0) * (1, 1, 0)); z = G[..., 2]; G = G - out * (.007 * (1 - step(1.100, 1.112, z)))[..., None] + out * (.0008 * np.cos(np.arange(m) * math.pi) * (z < 1.104))[..., None]      # the knitted band
    G[..., 2] += .012 * step(.2, 1, (G[..., 1] + 0) / .13) * (1 - step(1.09, 1.16, z)) - .010 * step(.4, 1, -G[..., 1] / .12) * (1 - step(1.09, 1.16, z)); sheet(G, 'jacket', WHITE, torso, flip=True); return G
def sleeves():
    n, m = 50, 42; ts = np.linspace(-.050, .322, n); x = unit(np.cross(U, (0, 1., 0))); y = np.cross(U, x); mid = lambda t: np.array([np.interp(t, [-.06, 0, L1, L2, .4], [q[c] for q in (A0 - U * .06, A0, A1, A2, A2 + U * (.4 - L2))]) for c in range(3)])
    R = np.full((n, m), np.nan); AN = np.arange(m) * 2 * math.pi / m
    for i, t in enumerate(ts):
        for j, a in enumerate(AN):
            d = x * math.cos(a) + y * math.sin(a); r = hit(mid(t), d, .115); p = mid(t) + d * r
            if np.isfinite(r) and r < .098 and r > .030 and not (t < .13 and p[0] < .165 and p[2] < 1.29): R[i, j] = r
    R = spikes(R, .014); R[ts < .012] = np.nan; D = soften(fill(R, True), 1, True); calm = 1 - step(.03, .10, ts)[:, None]; D = lerp(D, soften(D, 30, True), calm); print('LOOK sleeve measured', np.isfinite(R).mean().round(2)); D = np.maximum(D, .040); D *= np.sqrt(np.clip(1 - np.clip((.022 - ts) / .076, 0, 1) ** 2, .02, 1))[:, None]
    e = step(.292, .300, ts)[:, None]; cuffed = .0395 + .0009 * np.cos(np.arange(m) * math.pi)[None]; D = D * (1 - e) + cuffed * e; D[-1] = .037
    G = np.array([[mid(t) + (x * math.cos(a) + y * math.sin(a)) * D[i, j] for j, a in enumerate(AN)] for i, t in enumerate(ts)]); sheet(G, 'sleeve_l', WHITE, sleeve, closed=True, both=True, thick=.005)
HC = np.array((0, -.004, 1.505))
def hood():
    edge = curve([(0, Y(.118), 1.612), (.034, Y(.103), 1.598), (.060, Y(.074), 1.568), (.079, Y(.042), 1.528), (.101, Y(.012), 1.480), (.122, Y(-.006), 1.440), (.112, Y(.002), 1.408), (.086, Y(.022), 1.382), (.064, Y(.042), 1.352), (.054, Y(.056), 1.318)], 44)
    back = curve([(0, Y(.098), 1.632), (0, Y(.040), 1.666), (0, Y(-.030), 1.677), (0, Y(-.105), 1.642), (0, Y(-.142), 1.560), (0, Y(-.160), 1.480), (0, Y(-.140), 1.424), (0, Y(-.118), 1.394), (0, Y(-.112), 1.372), (0, Y(-.108), 1.350)], 44); m = 34; H = np.zeros((44, m, 3)); R = np.full((44, m), np.nan)
    for i in range(44):
        c = HC.copy(); c[2] = min(c[2], max(edge[i][2], 1.36) * .5 + .5 * back[i][2]) if i > 20 else c[2]; a, b = edge[i] - c, back[i] - c; ra, rb = np.linalg.norm(a), np.linalg.norm(b); da, db = a / ra, b / rb; sidew = np.array((1., 0, 0))
        for j, t in enumerate(np.linspace(0, 1, m)):
            d = da * (1 - t) + db * t + sidew * math.sin(math.pi * t) * (.55 if i > 6 else .55 * i / 6 * 1.); d = unit(d); g = [hit(c, d * (s, 1, 1), .34) for s in (1, -1)]; r = np.nanmin(g) if np.isfinite(g).any() else np.nan; guess = lerp(ra, rb, t); H[i, j] = d; R[i, j] = r if np.isfinite(r) and abs(r - guess) < .07 and .08 < t else np.nan
        R[i, 0] = ra; H[i] = H[i]; H[i, :, :] = H[i]; edge[i] = c
    R = spikes(R, .010); R[:, 0] = [np.linalg.norm(q) for q in (E0 - edge)] if 0 else R[:, 0]; D = soften(fill(R), 3); D[:, 0] = R[:, 0]
    for j in (1, 2, 3): D[:, j] = lerp(D[:, 0], D[:, 4], j / 4)
    print('LOOK hood measured', np.isfinite(R).mean().round(2)); G = edge[:, None] + H * D[..., None]; G[:, -1, 0] = 0; G[0, :, 0] = 0
    for _ in range(4): q = G.copy(); q[1:-1, 1:-1] = G[1:-1, 1:-1] * .5 + (G[:-2, 1:-1] + G[2:, 1:-1] + G[1:-1, :-2] + G[1:-1, 2:]) / 8; q[1:-1, 0] = G[1:-1, 0] * .5 + (G[:-2, 0] + G[2:, 0]) / 4; q[0, 1:, 1:] = G[0, 1:, 1:] * .5 + G[1, 1:, 1:] * .5; q[1:-1, -1, 1:] = G[1:-1, -1, 1:] * .5 + G[1:-1, -2, 1:] * .5; G = q
    q = G.copy(); q[0, :6, 1:] = (G[0, :6, 1:] + G[1, :6, 1:] + G[2, :6, 1:]) / 3 + (0, .001); G = q; sink = 1 - step(1.345, 1.392, G[..., 2]); G[..., :2] = C0[:2] + (G - C0)[..., :2] * (1 - .30 * sink)[..., None]
    whole = np.concatenate([G, G[:, :-1][:, ::-1] * (-1, 1, 1)], 1); sheet(whole, 'hood', WHITE, hood_w, thick=.009, flip=True); return whole
SHIRT = np.array([(1.052, .121, .126, -.075), (1.075, .118, .124, -.078), (1.12, .110, .121, -.080), (1.17, .108, .123, -.085), (1.205, .110, .127, -.085), (1.235, .112, .120, -.085), (1.27, .112, .100, -.085), (1.31, .100, .078, -.085), (1.335, .085, .064, -.080)])      # height, half width, front and back from the side view
def shirt():
    n, m = 40, 72; zs = np.linspace(1.052, 1.332, n); w, f, b = (np.interp(zs, SHIRT[:, 0], SHIRT[:, k]) for k in (1, 2, 3)); f, w = (np.convolve(np.pad(q, 2, 'edge'), [.1, .2, .4, .2, .1], 'valid') for q in (f, w)); G = np.zeros((n, m, 3))
    for i, z in enumerate(zs):
        yf, yb = Y(f[i]), Y(b[i])
        for j, a in enumerate(np.arange(m) * 2 * math.pi / m):
            s, c = math.sin(a), -math.cos(a); e = .72; x = w[i] * math.copysign(abs(s) ** e, s); y = (yf + yb) / 2 + (yb - yf) / 2 * math.copysign(abs(c) ** e, c); low = 1 - step(1.055, 1.19, z)
            fold = (.0035 * math.sin(x * 95 + 1 + z * 9) + .0022 * math.sin(x * 171 + 2)) * low * (y < 0) - .004 * math.exp(-(x / .022) ** 2) * math.exp(-((z - 1.205) / .035) ** 2) * (y < 0)
            G[i, j] = (x, y - fold, z + (.004 * math.sin(x * 70 + .6) if i == 0 else 0) - (.020 * (1 - (x / .05) ** 2) * step(1.29, 1.332, z) if y < 0 and abs(x) < .05 else 0))
    v, f = [], []
    for o, _ in PARTS:
        if o['of'] == 'jacket': v += [tuple(p) for p in points(o)]; f += [tuple(p.vertices) for p in o.data.polygons]
    tree = BVHTree.FromPolygons(v, f); C_ = np.array((0, .004, 0)); room = np.full((n, m), np.nan)
    for i in range(n):      # the shirt stays inside the jacket
        for j in range(m):
            d = (G[i, j] - C_) * (1, 1, 0); r = np.linalg.norm(d); d = d / r; h = tree.ray_cast(V(d * .4 + (0, 0, max(G[i, j][2], 1.085))), V(-d), .4); room[i, j] = np.hypot(h[0].x, h[0].y - .004) - .013 if h[0] and np.hypot(h[0].x, h[0].y) > .06 and h[0].y * d[1] > -.001 else 9
    own = np.linalg.norm((G - C_)[..., :2], axis=2); share = np.minimum(room / own, 1)
    for _ in range(6): share = np.minimum(share, (np.roll(share, 1, 1) + np.roll(share, -1, 1) + np.vstack([share[:1], share[:-1]]) + np.vstack([share[1:], share[-1:]])) / 4 + .004)
    G[..., :2] = C_[:2] + (G - C_)[..., :2] * share[..., None]; sheet(G, 'shirt', BLUE, torso, closed=True, thick=.004, inside='174a70')
def ribbon(line, up, width, thick, name, colour, weights, kind='leather', both=False, bone=None):      # a flat band along a line. up: which way is out from the body
    t = unit(np.gradient(line, axis=0)); s_ = unit(np.cross(t, up)); w = np.broadcast_to(np.asarray(width, float), (len(line),))[:, None]; e = .0012
    q = loft([[p + a * k * h + o * d for k, d in ((-1, 0), (-1, thick - e), (-1 + .06, thick), (1 - .06, thick), (1, thick - e), (1, 0))] for p, a, h, o in zip(line, s_, w, up)]); q.data.materials.append(bpy.data.materials.get('flat') or bpy.data.materials.new('flat'))
    s2 = np.r_[0, np.cumsum(np.linalg.norm(np.diff(line, axis=0), axis=1))]; L = q.data.uv_layers.new(name='along').data      # across it, and along it in metres
    for l in q.data.loops: i, k = divmod(l.vertex_index, 6); L[l.index].uv = ((0, 0, .03, .97, 1, 1)[k], s2[i])
    return done(q, name, bone, colour, kind, None, both=both, weights=weights)
def on_top(tree, x, z, front):      # the outermost cloth at a place
    h = tree.ray_cast(V((x, -.5 if front else .5, z)), V((0, 1 if front else -1, 0))); return (np.array(h[0]), np.array(h[1])) if h[0] else None
def strap():
    v, f = [], []
    for o, _ in PARTS:
        if o['of'] in ('jacket', 'shirt', 'flap_l') or o['of'] == 'sleeve_l' and o['bone'] == '' and points(o)[:, 0].mean() > 0: k = len(v); v += [tuple(p) for p in points(o)]; f += [tuple(i + k for i in p.vertices) for p in o.data.polygons]
    tree = BVHTree.FromPolygons(v, f); front = curve([(.108, 1.366), (.085, 1.315), (.050, 1.262), (.005, 1.207), (-.050, 1.165), (-.105, 1.132), (-.142, 1.112)], 40); rear = curve([(-.142, 1.112), (-.105, 1.150), (-.055, 1.205), (0, 1.260), (.050, 1.312), (.090, 1.352), (.108, 1.366)], 40); got = []
    for q, fr in ((front, True), (rear, False)):
        for x, z in q[1:-1]:
            h = on_top(tree, x, z, fr)
            if h: got.append(h[0])
    k = len(got); got = np.array(got); c = np.array((0, .004, 0))
    a = got[37:41]; side = [np.array(h[0]) for h in (tree.ray_cast(V((-.5, y, 1.112)), V((1, 0, 0))) for y in (-.060, -.030, 0, .030, .060)) if h[0]]; over = [np.array(h[0]) for h in (tree.ray_cast(V((.113, y, 1.6)), V((0, 0, -1))) for y in (.085, .065, .045, .025, .005, -.015, -.035, -.055)) if h[0]]; loop = np.vstack([got[:38], side, got[38:], over]); n = len(loop)
    for _ in range(12):      # pulled tight: it bridges hollows, but never sinks into the cloth
        q = (np.roll(loop, 1, 0) + np.roll(loop, -1, 0)) / 2; r = np.linalg.norm((loop - c)[:, :2], axis=1); q_ = np.linalg.norm((q - c)[:, :2], axis=1); loop = lerp(loop, q, .6); r2 = np.linalg.norm((loop - c)[:, :2], axis=1); loop[:, :2] = c[:2] + (loop - c)[:, :2] * (np.where(loop[:, 2] < 1.33, np.maximum(r2, r), r2) / r2)[:, None]
    s_ = np.r_[0, np.cumsum(np.linalg.norm(np.diff(np.vstack([loop, loop[:1]]), axis=0), axis=1))]; L_ = np.vstack([loop, loop[:1]]); line = np.stack([np.interp(np.linspace(0, s_[-1], 150), s_, L_[:, k]) for k in range(3)], 1); up = unit((line - c) * (1, 1, 0) + np.outer(step(1.31, 1.38, line[:, 2]), (0, 0, .35)))
    for again in range(3):      # never under the cloth
        for i in range(len(line)):
            h = tree.ray_cast(V(line[i] + up[i] * .06), V(-up[i]), .12)
            if h[0]: line[i] = line[i] + up[i] * max(0, .06 - h[3] + .0012)
        line = np.vstack([line[:1], (line[:-2] + 2 * line[1:-1] + line[2:]) / 4, line[-1:]])
    line = line + up * .0015; u = np.linspace(0, 1, 150); broad = step(.0, .02, u) * 0 + np.where((u < .17) | (u > .90), .0195, .0125)
    for _ in range(3): broad = np.convolve(np.pad(broad, 1, 'wrap'), [.25, .5, .25], 'valid')
    ribbon(line, up, broad, .0042, 'strap', LEATHER, torso)
    def buckle(i, w, h, name, col, kind='dark'):
        t = unit(line[(i + 1) % 150] - line[i - 1]); s = np.cross(t, up[i]); p = line[i] + up[i] * .003; c8 = [(-1, -.7), (-.8, -1), (.8, -1), (1, -.7), (1, .7), (.8, 1), (-.8, 1), (-1, .7)]; done(loft([[p + s * a * w * k + t * b * h * k + up[i] * d for a, b in c8] for d, k in ((0, 1), (.0045, 1), (.006, .86))]), name, None, col, kind, .0008, 1, both=False, weights=lambda q: {a: np.full(len(q), b[0]) for a, b in torso(p[None]).items()})
    for i, w, h, n, col in ((14, .0215, .006, 'strap_loop', '26242a'), (24, .0185, .013, 'strap_buckle', '3c3f47'), (31, .0150, .0055, 'strap_slide', '26242a'), (138, .0225, .014, 'strap_plate', '3c3f47')): buckle(i, w, h, n, col)
    i = 27; p = line[i] + up[i] * .004; tail = curve([p, p + (.004, -.004, -.03), p + (.006, .004, -.062), p + (.006, .008, -.088)], 14); ribbon(tail, np.tile(unit(np.array((.0, -1, .05))), (14, 1)), .0085, .003, 'strap_tail', BLACK, torso)
def trim():
    # studs, collar flaps with their eyelets, zips
    v, f = [], []
    for o, _ in PARTS:
        if o['of'] in ('jacket',): v += [tuple(p) for p in points(o)]; f += [tuple(p.vertices) for p in o.data.polygons]
    tree = BVHTree.FromPolygons(v, f); w1 = lambda p0: lambda q: {a: np.full(len(q), b[0]) for a, b in torso(np.array(p0)[None]).items()}
    def stud(x, z, name, r=.0042, lift=0.):
        h = on_top(tree, x, z, True)
        if h: p, n = h; n = n if n[1] < 0 else -n; done(turned([(0, r * 1.15), (.45, r * 1.1), (.75, r * .72), (.76, r * .45), (.5, r * .38), (.5, r * .1)], p + n * (lift - .001), p + n * (lift + .0036), 14, name), name, None, '6a4a72', 'dark', .0003, 1, weights=w1(p), both=False)
    for g, s in ((1, 'l'), (-1, 'r')):
        for i, (x, z) in enumerate(((.121, 1.286), (.136, 1.284), (.119, 1.271), (.134, 1.268), (.117, 1.256), (.132, 1.253))): stud(g * x, z, f'stud{i}_{s}')
        for i, (x, z) in enumerate(((.080, 1.358), (.090, 1.326))): stud(g * x, z, f'flap_stud{i}_{s}', .0055, .0085)
        out = np.array([(.052, 1.362), (.064, 1.382), (.090, 1.374), (.106, 1.342), (.091, 1.304), (.060, 1.328)]) * (g, 1); c = out.mean(0); rows = []; hs = [h for h in (on_top(tree, g * x, z, True) for x in np.linspace(.060, .105, 7) for z in np.linspace(1.315, 1.355, 6)) if h]; hs = np.array([h[0] for h in hs]); fit_ = np.linalg.lstsq(np.c_[np.ones(len(hs)), hs[:, 0], hs[:, 2]], hs[:, 1], rcond=None)[0]; fit_[0] += min(0, float((hs[:, 1] - np.c_[np.ones(len(hs)), hs[:, 0], hs[:, 2]] @ fit_).min()))
        for k, d in ((1, .0015), (1, .0055), (.94, .0068)):
            rows.append([(q[0], float(np.array((1, q[0], q[1])) @ fit_) - d - .003, q[1]) for q in c + (out - c) * k])
        done(loft(rows), f'flap_{s}', None, WHITE, 'cloth', .0012, both=False, weights=torso, angle=40)
def gloves():
    before = set(bpy.data.objects); bpy.ops.import_scene.gltf(filepath=GAME + '/tools/character_kit/base/face.glb'); new = [o for o in bpy.data.objects if o not in before]; arm = next(o for o in new if o.type == 'ARMATURE'); body = next(o for o in new if o.type == 'MESH' and o.name.startswith('Body')); at = {b.name: np.array(arm.matrix_world @ b.head_local) for b in arm.data.bones}
    g0 = at['J_Bip_L_Hand']; P = np.array([body.matrix_world @ v.co for v in body.data.vertices]); N = np.array([(body.matrix_world.to_3x3() @ v.normal) for v in body.data.vertices]); names = {g.index: g.name for g in body.vertex_groups}; skin = {v for p in body.data.polygons if 'Body_00' in body.data.materials[p.material_index].name for v in p.vertices}; keep = np.array([i in skin for i in range(len(P))]) & (P[:, 0] > g0[0] - .030); idx = np.nonzero(keep)[0]; back = {a: i for i, a in enumerate(idx)}; tip = P[keep, 0].max(); k = .158 / (tip - g0[0])
    u = unit(J('hand') - J('lowerarm')); x = unit(u); side = np.array((0, 1., 0)); side = unit(side - x * (side @ x)); up = np.cross(x, side); fit = lambda q: J('hand') + ((q - g0) @ np.eye(3))[..., 0:1] * k * x + (q - g0)[..., 1:2] * k * side + (q - g0)[..., 2:3] * k * up
    fc = [tuple(back[v] for v in p.vertices) for p in body.data.polygons if all(v in back for v in p.vertices)]; o = raw('glove', fit(P[keep] + N[keep] * .0011 / k), fc); b = bmesh.new(); b.from_mesh(o.data); dl = b.verts.layers.int.new('src'); b.verts.ensure_lookup_table()
    for i, v in enumerate(b.verts): v[dl] = int(idx[i])
    bmesh.ops.remove_doubles(b, verts=b.verts, dist=1e-5); b.to_mesh(o.data); b.free(); b = np.zeros(len(o.data.vertices), np.int32); o.data.attributes['src'].data.foreach_get('value', b); to = {'J_Bip_L_Hand': 'hand_l', 'J_Bip_L_LowerArm': 'hand_l'}
    for a, c in dict(Index='index', Middle='middle', Ring='ring', Little='pinky', Thumb='thumb').items():
        for i in (1, 2, 3): to[f'J_Bip_L_{a}{i}'] = f'{c}_0{i}_l'; JOINTS[f'{c}_0{i}'] = tuple(fit(at[f'J_Bip_L_{a}{i}'][None])[0])
    Wt = {n: np.zeros(len(b)) for n in set(to.values())}
    for i, s_ in enumerate(b):
        for g in body.data.vertices[int(s_)].groups:
            n = to.get(names[g.group])
            if n: Wt[n][i] += g.weight
    print('LOOK glove', len(b), 'points, scale', round(k, 3)); [bpy.data.objects.remove(q) for q in new]; o.data.materials.clear(); o.data.materials.append(bpy.data.materials.get('flat') or bpy.data.materials.new('flat'))
    use(o, 'SUBSURF', levels=1) if 0 else None; done(o, 'glove_l', None, BLACK, 'leather', None, weights=lambda p: Wt)
def build(): sculpt(); jacket(); sleeves(); hood(); shirt(); trim(); strap(); gloves()
