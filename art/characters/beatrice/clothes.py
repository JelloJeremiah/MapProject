"""Beatrice's clothes as real garments over her body: a jacket with a lining, lapels and sleeves, trousers, and her top.
Each hangs from its own bones, so the jacket never bends with her legs. Their shapes are measured off the sculpt, smoothed,
and painted from the redrawn views (redraw.py). Run by solid_hair.py, which shares its names with this file."""
JO = settings()['joints']
def big(name):
    im = bpy.data.images.load(W + f'/big_{name}.png'); a = pixels(im).astype(np.float32); bpy.data.images.remove(im); return a
def look_up(a, u, v):      # a picture at places in dots, blended. Bottom row first
    h, w = a.shape[:2]; u, v = np.clip(u, 0, w - 1.01), np.clip(v, 0, h - 1.01); i, j = u.astype(int), v.astype(int); fu, fv = (u - i)[..., None], (v - j)[..., None]
    return (a[j, i] * (1 - fu) + a[j, i + 1] * fu) * (1 - fv) + (a[j + 1, i] * (1 - fu) + a[j + 1, i + 1] * fu) * fv
FRONT, BACK = big('front'), big('back'); DOTS = FRONT.shape[0]
def row_of(z_): return DOTS / 2 + DOTS * np.asarray(z_)
def col_of(x_): return DOTS / 2 + DOTS * np.asarray(x_)
def wipe(x0, x1, z0, z1):      # what is modeled for real is taken out of the picture, with the colour from beside it
    j0, j1, i0, i1 = int(row_of(z0)), int(row_of(z1)), int(col_of(x0)), int(col_of(x1)); a, b = FRONT[j0:j1, i0 - 14:i0 - 2, :3].mean(1), FRONT[j0:j1, i1 + 2:i1 + 14, :3].mean(1)
    a, b = even(a, 6), even(b, 6); t = np.linspace(0, 1, i1 - i0)[None, :, None]; FRONT[j0:j1, i0:i1, :3] = (a[:, None] * (1 - t) + b[:, None] * t) * (1 + .03 * cloud(j1 - j0, i1 - i0, 5, 9))[..., None]
crop = lambda px, py: ((px - 350) / 1750, .30 - py / 1750)
skin_z = int(row_of(crop(0, 456)[1])); s0, s1 = int(col_of(crop(296, 0)[0])), int(col_of(crop(420, 0)[0]))
for j in range(int(row_of(crop(0, 484)[1])), skin_z): FRONT[j, s0:s1, :3] = FRONT[skin_z + (skin_z - j) % 14, s0:s1, :3]
wipe(crop(294, 0)[0], crop(420, 0)[0], crop(0, 562)[1], crop(0, 484)[1])

def grow(a, h, w):      # a grid of places (across, along) made as fine as a picture
    i, k = np.linspace(0, a.shape[0] - 1.001, w), np.linspace(0, a.shape[1] - 1.001, h); return look_up(a, *np.meshgrid(k, i)).transpose(1, 0, 2)
def cloth_paint(h, w, colour, seed, deep=.10):
    return np.array(colour) / 255 * (1 + deep * cloud(h, w, h / 14, seed) + deep * .4 * cloud(h, w, h / 60, seed + 1) + .018 * cloud(h, w, 1, seed + 2))[..., None]
def swatch(pic, x0, x1, z0, z1):      # a piece of painted cloth, evened out so that it can be repeated
    a = pic[int(row_of(z0)):int(row_of(z1)), int(col_of(x0)):int(col_of(x1)), :3].copy(); return a * .75 + a.reshape(-1, 3).mean(0) * .25
def fold_out(a, u, v):      # repeats a swatch back and forth, so its edges always meet
    h, w = a.shape[:2]; m = lambda q, n: (n - 1.02) * (1 - np.abs((q / n) % 2 - 1)); return look_up(a, m(u, w), m(v, h))
def bake(name, P, h, w, cloth, inside, front_ok, back_ok, seed=1):
    """Paints a garment from the front and back views where those see it well, and from a swatch of the same cloth elsewhere."""
    A = grow(np.asarray(P, float), h, w); du, dv = np.gradient(A, axis=1), np.gradient(A, axis=0); N = unit(np.cross(du, dv)); mid = inside(A); N *= np.sign((N * (A - mid)).sum(-1, keepdims=True).mean() + 1e-9)
    x_, y_, z_ = A[..., 0], A[..., 1], A[..., 2]; across = np.cumsum(np.linalg.norm(du, axis=-1), 1); along_ = np.cumsum(np.linalg.norm(dv, axis=-1), 0); wob_ = cloud(h, w, h / 40, seed); out = fold_out(cloth, across * DOTS + 30 * cloud(h, w, h / 8, seed + 5), along_ * DOTS + 30 * cloud(h, w, h / 8, seed + 6)) * (1 + .05 * cloud(h, w, h / 10, seed + 7))[..., None]
    for pic, u, face_, ok in ((FRONT, col_of(x_), -N[..., 1], front_ok), (BACK, col_of(-x_), N[..., 1], back_ok)):
        got = look_up(pic, u, row_of(z_)); clear_ = np.min([look_up(pic[..., 3:], u + a, row_of(z_) + b)[..., 0] for a, b in ((34, 0), (-34, 0), (0, 34), (0, -34), (24, 24), (-24, -24), (24, -24), (-24, 24))], 0)
        m = smooth_step(.30, .52, face_ + .05 * wob_) * smooth_step(.90, .99, clear_) * ok(x_, z_); out = out * (1 - m[..., None]) + got[..., :3] * m[..., None]
    picture(name, out)
def weigh(o, P, fn):      # fn(place) gives bone: share
    o.vertex_groups.clear(); got = {}
    for i, q in enumerate(np.asarray(P, float).reshape(-1, 3)):
        for n, a in fn(q).items():
            if a > .004: got.setdefault(n, []).append((i, a))
    for n, v in got.items():
        g = o.vertex_groups.new(name=n)
        for i, a in v: g.add([i], float(a), 'REPLACE')
def spine_share(z_):
    out, left = {}, 1.
    for n in ('spine_03', 'spine_02', 'spine_01'): a = left * float(smooth_step(JO[n][2] - .030, JO[n][2] + .022, z_)); out[n] = a; left -= a
    out['pelvis'] = left; return out
FLAPS = np.array([-150., -112, -74, -37, 0, 37, 74, 112, 150]); WAIST, HEM = .050, -.058
def jacket_share(q):      # hangs from her back, and below the waist from flaps of its own. Never from her legs
    sh = spine_share(q[2]); sh['spine_01'] = sh.get('spine_01', 0) + sh.pop('pelvis'); a = math.degrees(math.atan2(q[0], q[1] + .012)); low_ = 1 - float(smooth_step(-.020, .062, q[2])); up_ = float(smooth_step(.18, .225, q[2]) * smooth_step(.035, .085, abs(q[0]))) * .55
    out = {k: v * (1 - low_) * (1 - up_) for k, v in sh.items()}; out['clavicle_l' if q[0] > 0 else 'clavicle_r'] = up_
    a = float(np.clip(a, FLAPS[0], FLAPS[-1])); i = int(np.clip(np.searchsorted(FLAPS, a) - 1, 0, len(FLAPS) - 2)); f = float(smooth_step(0, 1, (a - FLAPS[i]) / (FLAPS[i + 1] - FLAPS[i]))); out[f'flap{i}'] = low_ * (1 - f); out[f'flap{i + 1}'] = low_ * f; return out

# ---- the jacket's body: rings from one front edge round her back to the other
def full(a):      # fills what a ray missed from its neighbours
    a = np.array(a, float); g = np.isfinite(a); return np.interp(np.arange(len(a)), np.nonzero(g)[0], a[g]) if g.any() else a
EDGE_Z = [-.060, -.055, .025, .060, .120, .170, .205, .250]; EDGE_X = [.074, .073, .0580, .0520, .0500, .0490, .0470, .0420]; lump = lambda x_, z_: .021 * math.exp(-((abs(x_) - .056) / .024) ** 2 - ((z_ - .150) / .034) ** 2)
def front_at(x_, z_): h = old.ray_cast(Vector((x_, -.30, z_)), Vector((0, 1, 0)))[0]; return h.y if h and h.y < -.03 else np.nan
SZ = np.r_[np.linspace(HEM - .004, -.030, 7), np.linspace(-.024, .205, 40), np.linspace(.212, .252, 7)]; NA = 97; ring_ = []
for z_ in SZ:
    ex = float(np.interp(z_, EDGE_Z, EDGE_X)); ey = np.nanmedian([front_at(g * (ex + d), min(z_, .20)) for g in (1, -1) for d in (.004, .009, .014)]); ey = -.112 if not np.isfinite(ey) else float(np.clip(ey, -.124, -.095)); reach_a = math.degrees(math.atan2(ex, ey)); cap = float(np.interp(z_, [.02, .08, .12, .16, .19, .215, .235, .252], [.150, .128, .112, .100, .094, .080, .062, .046])); r_ = []
    for a in np.linspace(-reach_a, reach_a, NA):
        d = Vector((math.sin(math.radians(a)), math.cos(math.radians(a)), 0)); side = abs(d.x) ** 3; r0 = lerp(.21, cap + .012, side); h = old.ray_cast(d * r0 + Vector((0, 0, z_)), -d, r0 - .04)[0]; q = math.hypot(h.x, h.y) if h else np.nan; r_.append(q if np.isfinite(q) and q < lerp(.21, cap + .010, side) else np.nan)
    ring_.append((reach_a, full(r_), cap))
RR = np.array([q[1] for q in ring_]); RR = (RR + RR[:, ::-1]) / 2; k5 = np.pad(RR, 3, mode='edge'); RR = np.median([k5[3 + i:k5.shape[0] - 3 + i, 3 + j:k5.shape[1] - 3 + j] for i in range(-3, 4) for j in range(-3, 4)], 0)
for i, z_ in enumerate(SZ):
    if z_ > .19: RR[i] = np.minimum(RR[int(np.argmin(np.abs(SZ - .19)))], RR[i]) * float(np.interp(z_, [.19, .215, .235, .252], [1, .95, .76, .58]))
AQ = np.linspace(-1, 1, NA) * 150; k13 = int(np.argmin(np.abs(SZ - .125)))
for i, z_ in enumerate(SZ):      # her old ponytail hides the upper back, so its slope is drawn from below it up to the neck
    if z_ > .125: m_ = 1 - smooth_step(62, 92, np.abs(AQ)); RR[i] = lerp(RR[i], lerp(RR[k13], .050, float(np.clip((z_ - .125) / .127, 0, 1)) ** 1.9), m_)
for _ in range(3): RR = even(even(RR, 1).T, 2).T
folds = .0016 * np.array([[math.sin(q * 9 + z_ * 34) * math.sin(z_ * 58 + q * 2.3) for q in np.linspace(-2.6, 2.6, NA)] for z_ in SZ]) * smooth_step(-.03, .02, SZ)[:, None] * (1 - smooth_step(.16, .20, SZ))[:, None]; RR += folds
band = 1 - .0045 * np.exp(-((SZ + .036) / .005) ** 2); outer = np.zeros((NA, len(SZ), 3)); inner_ = np.zeros_like(outer)
for k, (z_, (ra, _, cap)) in enumerate(zip(SZ, ring_)):
    for i, a in enumerate(np.linspace(-ra, ra, NA)):
        r_ = RR[k, i] * band[k]; q = turned_(a, r_, z_)
        if q[1] < -.05: q[1] -= lump(q[0], z_)
        outer[i, k] = q; w_ = turned_(a, 1, 0); inner_[i, k] = q - w_ * (.0075 if 2 < i < NA - 3 else .0045)
roll = lambda P, Q: np.stack([(P[0] + Q[0]) / 2 + (P[0] - P[1]) * .4] + list(P) + [(P[-1] + Q[-1]) / 2 + (P[-1] - P[-2]) * .4])      # the edges are rounded over the lining
shell = roll(outer, inner_); under = roll(inner_, outer); under[0], under[-1] = shell[0], shell[-1]; under[:, 0] = np.r_[shell[:1, 0], (outer[:, 0] + inner_[:, 0]) / 2, shell[-1:, 0]]; hem_row = under[:, :1] + (0, 0, -.0025); shell = np.concatenate([hem_row, shell], 1); under = np.concatenate([hem_row, under[:, 1:]], 1)
def grid(name, P, look=None):
    n, q = P.shape[:2]; o = sheet(name, P, [[(i / (n - 1), k / (q - 1)) for k in range(q)] for i in range(n)])
    if look: o.data.materials[0].name = 'Extra_' + look
    return o
TAIL_Y, TAIL_IN, TAIL_OUT = [345, 390, 420, 450, 480, 510, 540, 570, 600, 628], [438, 439, 441, 446, 452, 457, 463, 469, 475, 481], [460, 454, 452, 453, 457, 462, 469, 475, 482, 489]      # the fleece edge, below her front
LEATHER, WOOL_, DENIM = swatch(BACK, .010, .074, .076, .146), (214, 198, 176), swatch(BACK, .036, .066, -.150, -.092); torso_mid = lambda A: np.stack([np.zeros_like(A[..., 0]), np.full_like(A[..., 0], -.012), A[..., 2]], -1)
j0, j1, i0, i1 = int(row_of(crop(0, 700)[1])), int(row_of(crop(0, 530)[1])), int(col_of(crop(404, 0)[0])), int(col_of(crop(482, 0)[0])); gi, gj = np.meshgrid(np.arange(i0, i1), np.arange(j0, j1)); gx_, gy_ = 350 + 1750 * (gi / DOTS - .5), 1750 * (.30 - (gj / DOTS - .5))      # the drawn star and chain, since real ones hang there
m = (smooth_step(405, 412, gx_) * (1 - smooth_step(-9, -4, gx_ - np.interp(gy_, TAIL_Y, TAIL_IN))) * smooth_step(532, 540, gy_))[..., None]; near_by = FRONT[j0:j1, int(col_of(crop(380, 0)[0])):i0, :3]; new_ = fold_out(DENIM, gi - i0 + 1., gj - j0 + 1.); new_ *= near_by.reshape(-1, 3).mean(0) / DENIM.reshape(-1, 3).mean(0); FRONT[j0:j1, i0:i1, :3] = FRONT[j0:j1, i0:i1, :3] * (1 - m) + new_ * m
grid_o = grid('Jacket', shell); weigh(grid_o, shell, jacket_share)
bake('jacket', shell, 1024, 3072, LEATHER, torso_mid, lambda x_, z_: 1 - smooth_step(.080, .098, np.abs(x_)) * smooth_step(.02, .06, z_), lambda x_, z_: (1 - smooth_step(.176, .190, z_)) * (1 - smooth_step(.088, .100, np.abs(x_)) * smooth_step(.04, .08, z_)), 3)
o = grid('Lining', under, 'collar'); weigh(o, under, jacket_share); 
for l in o.data.uv_layers[0].data: l.uv = (l.uv[0], .14 + .70 * l.uv[1])

# ---- lapels: the fleece folded back over the front, down from the collar
PY = np.array([37, 62, 90, 118, 132, 146, 158, 168, 178, 188, 215, 250, 300] + TAIL_Y, float); XI = np.array([424, 430, 434, 435, 435, 435, 435, 436, 436, 437, 440, 440, 439] + TAIL_IN, float); XO = np.array([417, 459, 508, 555, 553, 522, 494, 484, 500, 521, 503, 485, 463] + TAIL_OUT, float)
for g_ in (1, -1):
    zs = np.linspace(.30 - PY[0] / 1750, .30 - PY[-1] / 1750, 76); py = (.30 - zs) * 1750; xi, xo = (np.interp(py, PY, XI) - 350) / 1750 - .0015, (np.interp(py, PY, XO) - 350) / 1750; T_ = np.linspace(0, 1, 13); P = np.zeros((13, 76, 3)); Y_ = np.full((13, 76), np.nan)
    for k in range(76):
        for i, t in enumerate(T_):
            x_ = lerp(xi[k], xo[k], t); Y_[i, k] = front_at(g_ * x_, zs[k])
    Y_ = np.array([full(q) for q in Y_]); pad = np.pad(Y_, 3, mode='edge'); Y_ = np.median([pad[3 + a:pad.shape[0] - 3 + a, 3 + b:pad.shape[1] - 3 + b] for a in range(-3, 4) for b in range(-3, 4)], 0); Y_ = even(even(Y_, 3).T, 4).T
    lie = BVHTree.FromPolygons([tuple(q) for q in shell.reshape(-1, 3)], [(i * shell.shape[1] + k, i * shell.shape[1] + k + 1, (i + 1) * shell.shape[1] + k + 1, (i + 1) * shell.shape[1] + k) for i in range(shell.shape[0] - 1) for k in range(shell.shape[1] - 1)])
    for k in range(76):
        for i, t in enumerate(T_):
            x_ = lerp(xi[k], xo[k], t); y_ = Y_[i, k] - lump(x_, zs[k]); h = lie.ray_cast(Vector((g_ * x_, -.3, zs[k])), Vector((0, 1, 0)))[0]
            if h and h.y < -.02: y_ = min(y_, h.y - .0028)
            P[i, k] = (g_ * x_, y_ - .0042 * math.sin(math.pi * min(1, .12 + .88 * t)) ** .6, zs[k])
    for _ in range(2): P[:, 1:-1, 1] = (P[:, :-2, 1] + 2 * P[:, 1:-1, 1] + P[:, 2:, 1]) / 4
    back_ = P + (0, .0075, 0); whole = np.concatenate([back_[2:3] + (0, .010, 0), back_[:1] + (0, .002, 0), P, back_[-1:], back_[-3:-2] + (0, .004, 0)]); n_ = 'LapelL' if g_ > 0 else 'LapelR'; o = grid(n_, whole); weigh(o, whole, jacket_share); A = grow(whole, 1024, 320); lim_ = np.interp(A[..., 2], zs[::-1], (xi + .0045)[::-1]), np.interp(A[..., 2], zs[::-1], (xo - .0030)[::-1]); A[..., 0] = g_ * np.clip(np.abs(A[..., 0]), lim_[0], np.maximum(*lim_)); got = look_up(FRONT, col_of(A[..., 0]), row_of(A[..., 2]))[..., :3]
    fleece = cloth_paint(1024, 320, WOOL_, 21, .05); lum = got.mean(-1); hid = np.maximum(1 - smooth_step(.16, .30, lum) * smooth_step(.0, .01, np.abs(A[..., 0]) - .0), smooth_step(.268, .275, A[..., 2]))[..., None] * (np.abs(A[..., 0]) < .060)[..., None] * (A[..., 2] > .185)[..., None]; hid = np.maximum(hid, 1 - smooth_step(.060, .095, A[..., 2]))[..., None] if hid.ndim == 2 else np.maximum(hid, (1 - smooth_step(.060, .095, A[..., 2]))[..., None]); picture(n_.lower(), got * (1 - hid) + fleece * hid)

# ---- sleeves: tubes along each arm
for g_ in (1, -1):
    sh, el, wr = [np.array(JO[k]) * (g_, 1, 1) for k in ('shoulder', 'elbow', 'wrist')]; L1, L2 = np.linalg.norm(el - sh), np.linalg.norm(wr - el); ts = np.r_[np.linspace(-.034, .03, 7), np.linspace(.038, L1 + L2 - .010, 40)]; nk = 41; phi = np.linspace(0, 2 * math.pi, nk); Rg, axis_, fr = [], [], []
    for t in ts:
        c_ = sh + (el - sh) * t / L1 if t < L1 else el + (wr - el) * (t - L1) / L2; b = float(smooth_step(L1 - .035, L1 + .035, t)); d = unit(lerp(unit(el - sh), unit(wr - el), b)); f_ = unit(np.cross(d, (0, 1., 0))); y_ = np.cross(f_, d); r_ = []; axis_.append(c_); fr.append((f_, y_, d))
        for q in phi[:-1]:
            w_ = Vector(f_ * math.cos(q) + y_ * math.sin(q)); h = old.ray_cast(Vector(c_) + w_ * .078, -w_, .062)[0]; r_.append((h - Vector(c_)).length if h else np.nan)
        Rg.append(full(np.r_[r_, r_, r_])[nk - 1:2 * (nk - 1)])
    Rg = np.array(Rg); lim = np.interp(ts, [-.034, 0, .04, .10, L1 + .06, L1 + L2 - .035, L1 + L2 - .010], [.030, .044, .056, .058, .056, .046, .032]); lo_r = lim * .62; Rg = np.clip(Rg, lo_r[:, None], lim[:, None]); pad = np.pad(np.concatenate([Rg[:, -2:], Rg, Rg[:, :2]], 1), ((2, 2), (0, 0)), mode='edge'); Rg = np.median([pad[2 + a:pad.shape[0] - 2 + a, 2 + b:pad.shape[1] - 2 + b] for a in range(-2, 3) for b in range(-2, 3)], 0); w3 = np.concatenate([Rg[:, -1:], Rg, Rg[:, :1]], 1); Rg = (w3[:, :-2] + 2 * w3[:, 1:-1] + w3[:, 2:]) / 4; Rg = even(Rg, 1); Rg[ts < .02] = lerp(Rg[ts < .02], lim[ts < .02][:, None] * .98, .7); Rg = np.concatenate([Rg, Rg[:, :1]], 1)
    P = np.array([[axis_[i] + (fr[i][0] * math.cos(q) + fr[i][1] * math.sin(q)) * Rg[i, k] for i in range(len(ts))] for k, q in enumerate(phi)]); end_ = np.array([[lerp(P[k, -1], axis_[-1], .16) - fr[-1][2] * .004] for k in range(nk)]); P = np.concatenate([P, end_], 1); n_ = 'SleeveL' if g_ > 0 else 'SleeveR'; o = grid(n_, P); side = '_l' if g_ > 0 else '_r'
    t_of = np.r_[ts, ts[-1]]; share = []
    for k in range(nk):
        for t in t_of: up_ = float(smooth_step(-.030, .034, t)); lo = float(smooth_step(L1 - .028, L1 + .028, t)); hn = float(smooth_step(L1 + L2 - .016, L1 + L2 + .012, t)); share.append({'clavicle' + side: (1 - up_) * .7, 'spine_03': (1 - up_) * .3, 'upperarm' + side: up_ * (1 - lo), 'lowerarm' + side: up_ * lo * (1 - hn), 'hand' + side: up_ * lo * hn})
    it = iter(share); weigh(o, P, lambda q: next(it)); mid_line = lambda A: np.stack([np.interp((np.linalg.norm((A - sh) * (1, 0, 1), axis=-1)), [0, L1, L1 + L2], [sh[0], el[0], wr[0]]), np.zeros_like(A[..., 0]) + sh[1], np.interp(np.linalg.norm((A - sh) * (1, 0, 1), axis=-1), [0, L1, L1 + L2], [sh[2], el[2], wr[2]])], -1)
    A = grow(P, 1024, 1024); cx = grow(np.array([[a for a in list(axis_) + [axis_[-1]]]] * nk), 1024, 1024); bake(n_.lower(), P, 1024, 1024, LEATHER, lambda A, cx=cx: cx, lambda x_, z_: np.ones_like(x_), lambda x_, z_: np.ones_like(x_), 31 + g_)

# ---- trousers down to where the legs part; below that the sculpt's own legs go on
JOIN = -.0655; TZ = np.r_[np.linspace(.031, .000, 8), np.linspace(-.006, JOIN - .0055, 14)]; nk = 73; P = np.zeros((nk, len(TZ), 3)); low_r = []
for q in np.linspace(-180, 180, nk):
    d = Vector((math.sin(math.radians(q)), math.cos(math.radians(q)), 0)); h = old.ray_cast(d * .22 + Vector((0, -.018, -.0705)), -d, .2)[0]; low_r.append(math.hypot(h.x, h.y + .018) if h else np.nan)
low_r = full(low_r); low_r = even(np.median([np.roll(low_r[:-1], k) for k in (-1, 0, 1)], 0), 1); low_r = np.r_[low_r, low_r[0]]
for i, q in enumerate(np.linspace(-180, 180, nk)):
    s_, c_ = math.sin(math.radians(q)), math.cos(math.radians(q)); waist = 1 / math.sqrt((s_ / .0700) ** 2 + (c_ / (.0745 if c_ < 0 else .060)) ** 2)
    for k, z_ in enumerate(TZ): f_ = float(np.clip((.012 - z_) / (.012 - JOIN), 0, 1)) ** .75; r_ = lerp(waist, low_r[i] + .0018, f_) + (.0016 if z_ > .0015 else 0) + .0040 * math.sin(math.pi * f_) * (1 - max(0, -c_)); P[i, k] = (s_ * r_, -.018 + c_ * r_, z_)
P = P[:, ::-1]; o = grid('Trousers', P); cloth_ = BVHTree.FromPolygons([tuple(q) for q in P.reshape(-1, 3)], [(i * len(TZ) + k, i * len(TZ) + k + 1, (i + 1) * len(TZ) + k + 1, (i + 1) * len(TZ) + k) for i in range(nk - 1) for k in range(len(TZ) - 1)])
def on_trousers(x_, z_): h = cloth_.ray_cast(Vector((x_, -.3, z_)), Vector((0, 1, 0)))[0]; return h.y if h else -.09
def trouser_share(q): legs = 1 - float(smooth_step(-.046, .010, q[2] + .20 * max(0, q[1] + .02))); left = float(smooth_step(-.014, .014, q[0])); return {'pelvis': 1 - legs, 'thigh_l': legs * left, 'thigh_r': legs * (1 - left)}
weigh(o, P, trouser_share); bake('trousers', P, 512, 2048, DENIM, torso_mid, lambda x_, z_: 1 - smooth_step(np.interp(z_, [-.06, -.01, .03], [.066, .052, .047]), np.interp(z_, [-.06, -.01, .03], [.072, .057, .051]), np.abs(x_)), lambda x_, z_: 1 - smooth_step(-.072, -.066, z_), 41)

# ---- her top, from neckline to belt
TOP_, LOW_, HALF = .222, .014, .080; HH, WW = 1024, 896; Zs, Xs = np.linspace(LOW_, TOP_, HH), np.linspace(-HALF, HALF, WW); gx, gz = np.meshgrid(Xs, Zs); pic_ = look_up(FRONT, col_of(gx), row_of(gz))[..., :3]; px, py = 350 + 1750 * gx, 1750 * (.30 - gz)
rowsY = [160, 190, 235, 300, 360, 420, 470, 560]; ok = (px > np.interp(py, rowsY, [294, 283, 273, 272, 275, 272, 266, 264])) & (px < np.interp(py, rowsY, [422, 426, 431, 430, 426, 429, 432, 432])) & (py > 190 - .16 * np.abs(px - 350))
for j in range(HH):
    good = np.nonzero(ok[j])[0]
    if len(good) > 40: pic_[j, ~ok[j]] = np.stack([np.interp(np.nonzero(~ok[j])[0], good, even(pic_[j, good], 3)[:, c_]) for c_ in range(3)], -1)
full_rows = [j for j in range(HH) if ok[j].sum() > .86 * WW * (150 / 280)]; top_row = max(full_rows) - 6; tone = pic_[top_row - 10:top_row, WW // 2 - 160:WW // 2 + 160].reshape(-1, 3).mean(0); pic_[top_row:] = tone; pic_[top_row - 40:top_row] = lerp(pic_[top_row - 40:top_row], tone, np.linspace(0, 1, 40)[:, None, None]); pic_[top_row:] *= (1 + .012 * cloud(HH - top_row, WW, 3, 5))[..., None]; picture('front', pic_)
def front_y(x_, z_):
    a = abs(x_); base = float(np.interp(z_, [-.030, .0, .028, .032, .054, .058, .085, .115, .150, .180, .206, .222], [-.0915, -.0925, -.0925, -.0840, -.0835, -.0885, -.0880, -.0890, -.0930, -.0830, -.0640, -.0560])) + .20 * a * a / .06 + 5 * max(0, a - .048) ** 1.55
    dz = (z_ - .149) / (.036 if z_ < .149 else .056); dx = max(0, a - .0290) / .039; h = max(0., 1 - dx * dx - dz * dz) ** .62; valley = lerp(.84, .55, float(smooth_step(.158, .190, z_))); return base - .040 * h * lerp(valley, 1, float(smooth_step(0, .025, a)))
nz, nx = 96, 61; ZG, XG = np.linspace(LOW_, TOP_, nz), np.linspace(-HALF, HALF, nx); YG = np.array([[front_y(a, b) for b in ZG] for a in XG])
for _ in range(5): e_ = np.pad(YG, 1, mode='edge'); YG = (e_[1:-1, 1:-1] * 4 + e_[:-2, 1:-1] + e_[2:, 1:-1] + e_[1:-1, :-2] + e_[1:-1, 2:]) / 8
P = np.array([[(XG[i], YG[i, k], ZG[k]) for k in range(nz)] for i in range(nx)]); o = grid('Front', P); weigh(o, P, lambda q: spine_share(q[2]))

# ---- the sculpt's legs go on from the trousers: cut level, bending the same way at the join, with the old star and hem painted over
q_ = F(points(body)); tan_ = np.zeros(len(q_), np.int32); body.data.attributes['tan'].data.foreach_get('value', tan_); tan_ = tan_ > 0; Eb = edges(body); tan_[Eb[tan_[Eb].any(1)].ravel()] = True; near_ = tan_.copy()
for _ in range(3): near_[Eb[near_[Eb].any(1)].ravel()] = True
near_ &= q_[:, 2] < -.0645
form = lambda q: np.stack([np.ones(len(q)), q[:, 0], q[:, 2], q[:, 0] ** 2, q[:, 0] * q[:, 2], q[:, 2] ** 2, q[:, 0] ** 3], 1)
for g_ in (1, -1):      # where the star and the hem stood out, her thigh takes the curve of the cloth around them
    side_ = (q_[:, 0] * g_ > .012) & (q_[:, 0] * g_ < .092) & (q_[:, 1] < -.045) & (q_[:, 2] < -.02) & (q_[:, 2] > -.150); ring_v = side_ & ~near_; k_ = np.linalg.lstsq(form(q_[ring_v] * (g_, 1, 1)), q_[ring_v][:, 1], rcond=None)[0]; put = side_ & near_; q_[put, 1] = form(q_[put] * (g_, 1, 1)) @ k_
leg_ = (q_[:, 2] < -.02) & (np.abs(q_[:, 0]) < .16); far_ = np.hypot(q_[:, 0], q_[:, 1] + .018); room = np.interp(np.degrees(np.arctan2(q_[:, 0], q_[:, 1] + .018)), np.linspace(-180, 180, nk), low_r) - .0025 + .08 * smooth_step(-.0735, -.086, q_[:, 2])      # their tops tuck in under the trousers
s_ = np.where(leg_ & (far_ > room), room / np.maximum(far_, 1e-6), 1); q_[:, 0] *= s_; q_[:, 1] = (q_[:, 1] + .018) * s_ - .018; body.data.vertices.foreach_set('co', G(q_).ravel()); body.data.update(); names_ = {g.index: g.name for g in body.vertex_groups}
for v in body.data.vertices:
    q = q_[v.index]
    if q[2] > -.02 or abs(q[0]) > .16: continue
    t = float(smooth_step(-.130, -.078, q[2]))
    if t <= 0: continue
    was = {names_[g.group]: g.weight for g in v.groups}; want = trouser_share(q)
    for n in set(was) | set(want): (body.vertex_groups.get(n) or body.vertex_groups.new(name=n)).add([v.index], lerp(was.get(n, 0), want.get(n, 0), t), 'REPLACE')
im_ = bpy.data.images.load(W + '/big_paint.png'); skin_ = pixels(im_).copy(); bpy.data.images.remove(im_); hp, wp = skin_.shape[:2]; uv_ = body.data.uv_layers[0].data; mark_ = np.zeros((hp, wp), bool); used = np.zeros((hp, wp), bool)
for f_ in body.data.polygons:
    t_ = np.array([uv_[l].uv for l in f_.loop_indices]) * (wp, hp); a0, a1 = np.floor(t_.min(0)).astype(int) - 3, np.ceil(t_.max(0)).astype(int) + 4; used[max(0, a0[1] - 13):a1[1] + 13, max(0, a0[0] - 13):a1[0] + 13] = True
    if not any(tan_[i] for i in f_.vertices): continue
    if (a1 - a0).max() > 600: continue
    gx_, gy_ = np.meshgrid(np.arange(a0[0], a1[0]), np.arange(a0[1], a1[1])); c_ = t_.mean(0); sg = np.sign(sum(t_[k][0] * t_[(k + 1) % len(t_)][1] - t_[k][1] * t_[(k + 1) % len(t_)][0] for k in range(len(t_)))) or 1; in_ = np.ones(gx_.shape, bool)
    for k in range(len(t_)): a, b = t_[k], t_[(k + 1) % len(t_)]; e_ = b - a; in_ &= sg * (e_[0] * (gy_ - a[1]) - e_[1] * (gx_ - a[0])) > -2.5 * np.linalg.norm(e_)
    mark_[gy_[in_] % hp, gx_[in_] % wp] = True
skin_[~used, :3] = (.25, .22, .20); jj, ii = np.nonzero(mark_); skin_[jj, ii, :3] = fold_out(DENIM, ii * .5, jj * .5); print('LOOK painted over', len(jj)); out_ = bpy.data.images.new('legs', wp, hp); out_.pixels.foreach_set(skin_.ravel().astype(np.float32)); out_.filepath_raw = W + '/legs_paint.png'; out_.file_format = 'PNG'; out_.save(); bpy.data.images.remove(out_)
FRONT = BACK = None
