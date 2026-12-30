"""Paints Zeke's clothes: characters/zeke/paint.png, body.png (his hands) and metal.png (its see-through channel says how shiny). Everything is drawn here, from where
each dot sits on him (bake.py). Clean colour, one crisp tone of shade, thin seams.   python -I paint.py [cloth] [skin] [metal]"""
import sys, json, os; sys.path.append(os.environ.get('OPENCV_FOLDER', 'D:/ComfyUI-3D/opencv'))
import cv2, numpy as np
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__))); from tears import far
H = os.path.dirname(os.path.dirname(os.path.abspath(__file__))).replace('\\', '/'); W = H + '/work/'; OUT = os.path.dirname(os.path.dirname(os.path.dirname(H))) + '/characters/' + os.path.basename(H); NAMES = json.load(open(W + 'outfit_parts.json'))
hx = lambda h: np.array([int(h[i:i + 2], 16) / 255 for i in (0, 2, 4)], np.float32)
def step(a, b, x): q = np.clip((x - a) / (b - a), 0, 1); return q * q * (3 - 2 * q)
line = lambda d, w: 1 - step(w * .45, w, np.abs(d))      # a drawn line: d is how far away it is
def noise(p, size, seed):
    R = np.random.default_rng(seed).random((32, 32, 32)).astype(np.float32); q = (p / size + 100.5).astype(np.float32); i = np.floor(q).astype(np.int32); f = q - i; f = f * f * (3 - 2 * f); i &= 31; j = (i + 1) & 31; out = 0
    for a in (0, 1):
        for b in (0, 1):
            for c in (0, 1): out = out + R[(j if a else i)[:, 0], (j if b else i)[:, 1], (j if c else i)[:, 2]] * (f[:, 0] if a else 1 - f[:, 0]) * (f[:, 1] if b else 1 - f[:, 1]) * (f[:, 2] if c else 1 - f[:, 2])
    return out
def segment(px, pz, a, b): a, b = np.array(a, float), np.array(b, float); d = b - a; t = np.clip(((px - a[0]) * d[0] + (pz - a[1]) * d[1]) / (d @ d), 0, 1); return np.hypot(px - a[0] - t * d[0], pz - a[1] - t * d[1])
def path(px, pz, P): return np.minimum.reduce([segment(px, pz, P[i], P[i + 1]) for i in range(len(P) - 1)])
class Sheet:
    def __init__(s, name):
        m = {k: np.load(f'{W}map_{name}_{k}.npy') for k in ('at', 'facing', 'tint', 'tag', 'along', 'ao')}; s.n = m['at'].shape[0]; s.on = m['tag'][..., 3] > .5; s.p = m['at'][s.on][:, :3]; s.nor = m['facing'][s.on][:, :3]; s.c = m['tint'][s.on][:, :3].astype(np.float32); t = m['tag'][s.on]; s.part = np.round(t[:, 0]).astype(np.int32); s.edge = np.round(t[:, 1]).astype(np.int32); s.right = t[:, 2] > .5; s.uv = m['along'][s.on][:, :2]
        a = m['ao']; have = (a[..., 3] > .5).astype(np.float32); a = a[..., 0].astype(np.float32) * have
        for _ in range(3): k = np.ones((3, 3), np.float32); w = cv2.filter2D(have, -1, k); a = np.where(have > 0, a, cv2.filter2D(a, -1, k) / np.maximum(w, 1e-6)); have = np.maximum(have, (w > 0).astype(np.float32))
        s.ao = cv2.resize(cv2.GaussianBlur(a, (0, 0), 1.0), (s.n, s.n), interpolation=cv2.INTER_LINEAR)[s.on]; s.x, s.y, s.z = np.abs(s.p[:, 0]), s.p[:, 1], s.p[:, 2]
    def fold(s, wide):      # where cloth turns up to the light (above 0) or under a fold (below 0), compared with its surroundings
        k = 4 if s.n > 2048 else 1; m = s.n // k; im = np.zeros((s.n, s.n, 2), np.float32); im[s.on, 0] = s.nor[:, 2] * .8 - s.nor[:, 1] * .25 * np.sign(-s.nor[:, 1]) ; im[s.on, 1] = 1; small = cv2.resize(im, (m, m), interpolation=cv2.INTER_AREA); b = cv2.GaussianBlur(small, (0, 0), wide / k); f = cv2.GaussianBlur(small, (0, 0), 5 / k); out = f[..., 0] / np.maximum(f[..., 1], 1e-3) - b[..., 0] / np.maximum(b[..., 1], 1e-3); return cv2.resize(out, (s.n, s.n), interpolation=cv2.INTER_LINEAR)[s.on]
    def of(s, *n): return np.isin(s.part, [i for i, q in enumerate(NAMES) if any(q == k or (k.endswith('*') and q.startswith(k[:-1])) for k in n)])
    def put(s, colour, how): how = np.clip(how, 0, 1).astype(np.float32)[:, None]; s.c = s.c * (1 - how) + (hx(colour) if isinstance(colour, str) else colour) * how
    def times(s, colour, how): how = np.clip(how, 0, 1).astype(np.float32)[:, None]; s.c = s.c * (1 - how + hx(colour) * how)
    def save(s, path_, extra=None):
        im = np.zeros((s.n, s.n, 4), np.float32); im[s.on, :3] = s.c[:, ::-1]; im[s.on, 3] = 1 if extra is None else extra; have = im.copy(); mask = s.on.astype(np.float32); k = np.ones((5, 5), np.float32)
        for _ in range(5): b = cv2.filter2D(have * mask[..., None], -1, k); w = cv2.filter2D(mask, -1, k); new = (mask == 0) & (w > 0); have[new] = b[new] / w[new][:, None]; mask[new] = 1      # colours go on past the edges, so no seam shows
        have[mask == 0] = np.r_[im[s.on, :3].mean(0), 1 if extra is None else .5]; have = np.clip(have[::-1] * 255, 0, 255).astype(np.uint8); cv2.imwrite(path_, have if extra is not None else have[..., :3])

def near(where, px, pz, P): out = np.full(len(px), 9., np.float32); out[where] = path(px[where], pz[where], P); return out      # only where it can be seen, which is much faster
def cloth():
    s = Sheet('Body'); p, x, y, z = s.p, s.x, s.y, s.z; X = p[:, 0]; nx, ny, up = s.nor.T; U, L = s.uv.T; side = np.where(s.right, -1., 1.); big, mid = noise(p, .055, 1), noise(p, .022, 4); front = ny < 0; inside = s.edge == 2; ink = np.zeros(len(p), np.float32)
    turn = s.fold(70); lit = .10 * up + 1.15 * (s.ao - .97) + .62 * turn + .04 * (big - .5) + .03 * (mid - .5)
    def tones(m, shade, deep, light, pale, at=(-.12, -.085, -.36, -.30, .075, .100, .165, .190)): s.put(shade, m * (1 - step(at[0], at[1], lit)) * .92); s.put(deep, m * (1 - step(at[2], at[3], lit)) * .9); s.put(light, m * step(at[4], at[5], lit) * .8); s.put(pale, m * step(at[6], at[7], lit) * .7)
    def seam(d, where, w=.0013, stitch=None, off=.0036):      # a seam, and beside it a row of stitches
        nonlocal ink; ink = np.maximum(ink, line(d, w) * where)
        if stitch is not None: ink = np.maximum(ink, line(np.abs(d) - off, .0008) * where * (np.sin(stitch * 1150) > -.35) * .6)
    # ---- the white jacket: warm cream, cool gray in the folds
    ja = s.of('jacket') & ~inside; sl = s.of('sleeve_l'); cu = s.of('cuff_l'); co = s.of('collar'); more = s.of('hem_band', '*_frame_l'); more = np.isin(s.part, [i for i, q in enumerate(NAMES) if q == 'hem_band' or q.endswith('_frame_l')]); all_ = ja | sl | cu | more | (co & ~inside)
    tones(all_, 'b3aaa6', '857d82', 'f1ece1', 'f9f6ee', (-.105, -.075, -.32, -.26, .070, .095, .155, .180)); s.put('d8ccb6', (ja | sl | cu) * step(.54, .64, big) * .30)
    lining = (s.of('jacket') | co) & inside; tones(lining, '6a6468', '4b464d', 'a09a96', 'aca6a1'); back = ja & ~front
    edge = np.interp(z, [1.12, 1.20, 1.35, 1.45, 1.53, 1.60], [.150, .138, .112, .092, .078, .066]); seam(x - edge - .016, ja & front, .0012, z); seam(x - np.interp(z, [1.12, 1.45], [.186, .130]), ja & front & (z < 1.40), .0013, z)      # facing and front panel
    seam(z - 1.462 - .12 * (x - .08), ja & front & (x > .068), .0013, x); seam(z - 1.462 + .10 * x, back & (x < .19), .0015, X); seam(x - np.interp(z, [1.09, 1.45], [.088, .120]), back & (z < 1.452), .0014, z); seam(y - .012, ja & (nx * side > .55) & (z < 1.36), .0013, z)
    a1 = np.abs(U - .5) * .44; seam(a1, sl & (L > .15), .0013, L * .56); seam((L - .055) * .56, sl * 1., .0015, U * .44); seam((U - .22) * .44, sl & (L > .15) & (L < .62), .0010, L * .56); seam((L - .62) * .56, sl & (U < .45), .0011, U * .44); seam((L - .22) * .1, cu * 1., .0010, U * .4); seam(np.minimum(z - np.interp(np.degrees(np.arctan2(x, -y)), [33, 60, 110, 180], [1.592, 1.604, 1.622, 1.630]) + .008, 9), co & ~inside, .0010, X + y); seam(L * .33 - .012, ja * 1., .0010, X + y)
    s.put('c5b9a4', all_ * line(z - 1.112, .0030) * step(.4, .6, mid) * .6); s.put('c0b29b', cu * step(.90, 1., L) * step(.35, .6, mid) * .5)      # a little grime where it rubs
    bl = np.isin(s.part, [i for i, q in enumerate(NAMES) if q in ('chest_l', 'hip_l', 'back_l', 'cuff_strap_l')]); s.put('55535c', bl * step(.06, .09, lit) * .6); s.put('5a5862', bl * (s.edge == 1) * .6); d = np.where(np.isin(s.part, [i for i, q in enumerate(NAMES) if q == 'hip_l']), 9, 9)
    # ---- the shirt: black, with white lines that make a cross on his chest
    sh = s.of('shirt', 'shirt_collar'); lc = s.of('shirt_collar'); tones(sh, '17161b', '0f0e12', '39373f', '4a4852', (-.10, -.07, -.30, -.24, .050, .075, .120, .145)); f_ = s.of('shirt') & front & (s.edge == 0)
    def pale(d, w=.0030): h = line(d, w * 1.5) * f_; s.put('d9d5ca', h * step(.05, .4, h)); s.put('a19c98', h * (1 - step(-.10, -.07, lit)) * .8)
    V1 = np.interp(z, [1.05, 1.30, 1.45, 1.56, 1.64], [.026, .023, .024, .022, .021]); V1 = np.maximum(V1, .008 + .046 * np.clip((z - 1.462) / .098, 0, 1.15) ** .85); hi, lo = 1.418, 1.378; pale(np.where((z < lo) | (z > hi), x - V1, np.minimum(9, 9.)));  arm_ = (x > .0225) & (x < .160); pale(np.where(arm_, np.minimum(np.abs(z - hi - .10 * (x - .023)), np.abs(z - lo - .10 * (x - .023))), 9.)); seam(x - .0125, f_ * (side > 0) * (z < 1.462), .0011); s.put('a19c98', lc * (s.edge == 0) * line(s.uv[:, 1] - .955, .012) * .9); seam(x - .126, f_ * 1., .0010)
    # ---- jeans: worn pale on thighs, knees and seat, dark in the folds, with faded creases
    je = s.of('jeans_l', 'jeans_r'); fine = np.zeros(len(p), np.float32); fine[je] = noise(p[je] * np.array([1, 1, .25]), .0035, 9); worn = np.zeros(len(p), np.float32); mx = np.interp(z, [.05, .51, .75, .95], [.200, .148, .115, .100])
    worn = np.maximum(worn, je & front) * np.exp(-((x - mx) / .046) ** 2) * (step(.40, .55, z) * step(.96, .82, z)); worn = np.maximum(worn, .7 * (je & front) * np.exp(-((x - mx) / .045) ** 2 - ((z - .50) / .07) ** 2)); worn = np.maximum(worn, .7 * (je & ~front) * np.exp(-((x - .095) / .05) ** 2 - ((z - .90) / .055) ** 2)); worn = np.maximum(worn, .55 * je * step(.16, .05, z)); worn = np.clip(worn * (.70 + .7 * (big - .3)), 0, 1)
    s.put('6f8aa3', je * step(.18, .42, worn) * .85); s.put('8fa7ba', je * step(.48, .68, worn) * .75); tones(je, '2f4560', '20304a', '7490a8', '9bb2c3', (-.11, -.075, -.33, -.27, .080, .110, .165, .195)); s.put('a9bccb', je * step(.60, .74, fine) * step(.25, .7, worn) * .40); s.put('2b3f58', je * step(.66, .80, fine) * (1 - worn) * .22)
    for q, z0 in enumerate((.905, .885, .866, .930)): h = np.exp(-((z - z0 - .55 * (x - .10) * (1 if q % 2 else .8) + .012 * np.sin(x * 60 + q)) / .0032) ** 2) * (je & front) * step(.03, .06, x) * step(.19, .15, x); s.put('90a8bb', h * .55)
    outer = nx * side > .6; yc = np.interp(z, [.05, .30, .50, .70, .90, 1.08], [.028, .034, .014, .004, .004, -.010]); gold = np.zeros(len(p), np.float32)
    def stitched(d, where, w=.0013):
        nonlocal gold; seam(d, where, w); gold = np.maximum(gold, line(np.abs(d) - .0040, .0011) * where * (np.sin((X + y * .7 + z) * 1000) > -.45))
    stitched(y - yc, je & outer); seam(y - yc, je & (nx * side < -.6) & (z < .82), .0011); stitched(near(je & front, X, z, [(.021, 1.045), (.021, .945), (.012, .918), (0, .905)]), je & front & (X > -.004)); stitched(near(je & front, x, z, [(.090, 1.045), (.108, 1.006), (.146, .980), (.190, .972)]), je & front); seam(X, je & (z > .845), .0012); stitched(z - 1.022 - .02 * x, je & ~front & (x > .0)); bp = [(.050, .985), (.138, .992), (.134, .905), (.094, .880), (.054, .896), (.050, .985)]; stitched(near(je & ~front, x, z, bp), je & ~front); s.put('c08d55', gold * .75)
    # tears: skin behind them, white threads across, and a frayed pale edge
    d = np.full(len(p), 9., np.float32); Lj, Rj = s.of('jeans_l'), s.of('jeans_r'); d[Lj] = far(X[Lj], y[Lj], z[Lj], 1); d[Rj] = far(X[Rj], y[Rj], z[Rj], -1); face = cv2.imread(OUT + '/skin.png')[300:420, 400:620, 2::-1].reshape(-1, 3); base = np.median(face, 0).astype(np.float32) / 255; tear = je & front & (d < 3)
    s.put('c9d5dd', tear * (1 - step(.10, .42, d)) * .9); s.put('7e98ae', tear * step(.25, .5, d) * (1 - step(.5, .9, d)) * .5); hole = tear * (1 - step(-.02, .03, d)); s.put(base, hole); up_ = np.zeros(len(p), np.float32); n_ = max(int(tear.sum()), 1); up_[tear] = far(X[tear], y[tear], z[tear] + .007, 1) * Lj[tear] + far(X[tear], y[tear], z[tear] + .007, -1) * Rj[tear]; s.put(base * hx('d08a74'), hole * step(-.10, -.02, up_) * .9)
    th = np.abs(((z + .0022 * np.sin(x * 190) + .0010 * np.sin(x * 520 + 2)) / .0062) % 1 - .5) * .0062; keep = np.zeros(len(p), np.float32); keep[tear] = noise(np.stack([x[tear] * .4, y[tear] * 0, np.floor(z[tear] / .0062) * .05], 1), .02, 6); s.put('dfe6ea', hole * (1 - step(.0006, .0012, th)) * (keep > .44))
    hem = np.where(front, .040 + .058 * np.clip(-(y - .026) / .09, 0, 1) ** 1.4, .036); fr = (z - hem) / .016; s.put('b9c8d3', je * (1 - step(.3, 1.2, fr + .8 * (fine - .5))) * .85); seam(z - hem - .021, je * 1., .0011, X + y)
    # ---- belt, strap and gloves: worn leather
    lb = s.of('belt', 'keeper'); tones(lb, '3a261f', '261916', '7a5641', '9a7257', (-.18, -.10, -.4, -.3, .05, .08, .12, .16)); s.put('9a7257', lb * ((s.edge == 1) * .5 + step(.60, .72, mid) * .25)); s.put('a98463', s.of('belt') * line(np.abs(z - 1.062) - .0148, .0009) * (np.sin(np.arctan2(X, -y) * 150) > -.3) * .8)
    st = s.of('strap', 'holder*'); s.put('241a18', st * (1 - step(-.18, -.10, lit)) * .7); s.put('57483f', st * step(.05, .08, lit) * .6); s.put('6c5a4e', st * ((s.edge == 1) * .5 + step(.62, .74, mid) * .25))
    q = np.array((.34, 0, .47)); ax = np.array((.395, 0, -.300)) / .496 * np.array((-1, 1, 1)); across = (p - np.array((.005, .004, 1.365))) @ (np.array((.500, 0, .290)) / .578); s.put('8a7566', s.of('strap') * line(np.abs(across) - .0150, .0009) * (np.sin((X - z) * 850) > -.3) * .8)
    gl = s.of('glove_l', 'wrist_l'); tones(gl, '17161b', '0f0e12', '494750', '6c6a74', (-.13, -.07, -.38, -.30, .040, .065, .110, .135))
    # ---- boots
    bt = s.of('boot_l', 'shaft_l', 'toecap_l') & ~inside; tones(bt, '211c1e', '141114', '57504b', '7d746c', (-.13, -.07, -.38, -.30, .055, .080, .145, .170)); s.put('958a80', s.of('toecap_l') * step(0, .02, up - .78) * step(-.160, -.152, y) * (1 - step(-.142, -.136, y)) * .6); s.put('6b625b', bt * step(.66, .78, mid) * .3); seam(np.hypot(y - .110, z - .02) - .082, s.of('boot_l') & (y > .02), .0012, y + z); seam(z - .038, s.of('boot_l') * 1., .0010); seam(y + .133, s.of('toecap_l') * 1., .0011, x)
    s.put('4a4039', s.of('sole_edge_l') * (s.edge == 1) * .6); lug = np.abs(y / .0135 - np.round(y / .0135)); s.put('0f0d0d', s.of('heel_l', 'tread_l') * (1 - step(.08, .14, lug)) * (np.abs(up) < .5) * .95)
    dark = np.where(sh, .15, 1.) * np.where(gl | bt, .5, 1.); ink = ink * dark; s.c = s.c * (1 - ink[:, None] * .66) + s.c * hx('4a3a44') * ink[:, None] * .10; s.save(OUT + '/paint.png')
def skin():      # his hands: warm shade in tones of its own, redder at knuckles and fingertips
    s = Sheet('Skin'); up = s.nor[:, 2]; nx = s.nor[:, 0] * np.where(s.right, -1, 1); face = cv2.imread(OUT + '/skin.png')[300:420, 400:620, 2::-1].reshape(-1, 3); base = np.median(face, 0).astype(np.float32) / 255; print('skin', (base * 255).round()); s.c[:] = base; t = (s.x - .442) * .474 + (1.067 - s.z) * .88
    s.put(base * hx('f2b09c') ** .55, step(.055, .11, t) * .45); s.put(base * hx('e8a78f') ** .8, (1 - step(-.35, -.20, up + .5 * nx)) * .85); s.put(base * hx('c98270'), (1 - step(.42, .62, s.ao)) * .65); s.save(OUT + '/body.png')
def metal():
    s = Sheet('Metal'); nx, ny, up = s.nor.T; big = noise(s.p, .02, 5); tone = .24 * up - .12 * ny + .16 * (big - .5); s.put('dcdad2', step(.10, .16, tone) * .8); s.put('77747a', (1 - step(-.10, -.03, tone)) * .7); s.put('eceae2', (s.edge == 1) * .5); s.times('75727a', (1 - step(.40, .78, s.ao)) * .7); s.save(OUT + '/metal.png', np.full(len(s.p), .75, np.float32))
if __name__ == '__main__':
    for n, f in (('cloth', cloth), ('skin', skin), ('metal', metal)):
        if len(sys.argv) < 2 or n in sys.argv[1:]: f()
