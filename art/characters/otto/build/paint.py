"""Paints Otto's clothes: characters/otto/paint.png, body.png (throat and hands) and metal.png (its see-through channel says how shiny). Everything is drawn here, from where
each dot sits on him (bake.py). Clean color, one crisp tone of shade, thin seams.   python -I paint.py [cloth] [skin] [metal]"""
import sys, json, os; sys.path.append(os.environ.get('OPENCV_FOLDER', 'D:/ComfyUI-3D/opencv'))
import cv2, numpy as np; from scipy.spatial import cKDTree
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
def near(p, where, edge, most=.03):      # how far those dots of where are from the nearest dot of edge, in metres
    d = np.full(len(p), most, np.float32); d[where] = cKDTree(p[edge][::3]).query(p[where], distance_upper_bound=most, workers=4)[0].clip(0, most); return d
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


TWEED = ('jacket', 'sleeve_l', 'sleeve_end_l', 'lapel_l', 'lapel_r', 'collar', 'flap_l', 'flap_r', 'welt_l')
HERRING, CHECK, ROLL = .45, .50, .9      # how clearly the herringbone and the thin check on the tweed can be seen, and the painted light and shade on lapels and collar
def cloth():
    s = Sheet('Body'); p, x, y, z = s.p, s.x, s.y, s.z; X = p[:, 0]; nx, ny, up = s.nor.T; U, L = s.uv.T; side = np.where(s.right, -1., 1.); big, mid = noise(p, .055, 1), noise(p, .022, 4); front = ny < 0; inside = s.edge == 2; ink = np.zeros(len(p), np.float32)
    turn = s.fold(70); lit = .10 * up + 1.15 * (s.ao - .97) + .62 * turn + .04 * (big - .5) + .03 * (mid - .5)
    def tones(m, shade, deep, light, pale, at=(-.12, -.085, -.36, -.30, .075, .100, .165, .190)): s.put(shade, m * (1 - step(at[0], at[1], lit)) * .92); s.put(deep, m * (1 - step(at[2], at[3], lit)) * .9); s.put(light, m * step(at[4], at[5], lit) * .8); s.put(pale, m * step(at[6], at[7], lit) * .7)
    def seam(d, where, w=.0013, stitch=None, off=.0036):      # a seam, and beside it a row of stitches
        nonlocal ink; ink = np.maximum(ink, line(d, w) * where)
        if stitch is not None: ink = np.maximum(ink, line(np.abs(d) - off, .0008) * where * (np.sin(stitch * 1150) > -.35) * .6)
    # ---- the tweed: threads that run in zigzag, flecks of other wool, and a thin check of rust and straw
    tw = s.of(*TWEED) & ~inside; tones(tw, '50382f', '372421', '715442', '7e634f', (-.11, -.08, -.33, -.27, .065, .090, .150, .175)); w = np.zeros((len(p), 2), np.float32)      # w: where on the cloth, in metres
    for n, a, b in (('jacket', .98, .716), ('sleeve_l', .36, .44), ('sleeve_end_l', .34, .04), ('lapel_l', .060, .40), ('lapel_r', .060, .40), ('collar', .56, .085)): m = s.of(n); w[m] = np.stack([U[m] * a, L[m] * b], 1)
    m = s.of('flap_l', 'flap_r', 'welt_l'); w[m] = np.stack([np.arctan2(X[m], -y[m]) * .17, z[m]], 1); w[s.of('collar')] = w[s.of('collar')][:, ::-1]
    col_ = w[:, 0] / .0115; zig = np.abs((col_ % 2) - 1); d = ((w[:, 1] + zig * .0115) / .0046) % 1; thread = (np.abs(d - .5) * 2 > .52) * 1.; s.put('49332b', tw * thread * HERRING * .8); s.put('87705c', tw * (np.abs(d - .5) * 2 < .22) * HERRING * .55)
    for k, c, o_ in ((0, 'a4532f', 0.), (1, 'a4532f', 0.), (0, '9c8565', .5), (1, '9c8565', .5)): s.put(c, tw * line(((w[:, k] / .058 + o_ + .5) % 1 - .5) * .058, .0016) * CHECK * (.5 + .5 * (thread > 0)))
    fleck = np.zeros(len(p), np.float32); fleck[tw] = noise(p[tw], .0024, 9); s.put('ab967e', tw * step(.86, .91, fleck) * .45); s.put('3c2722', tw * (1 - step(.14, .20, fleck)) * .5)
    lining = s.of(*TWEED) & inside; tones(lining, '40191d', '2c1116', '7a3a3a', '8f4a46'); s.put('7c3c3c', s.of('jacket') & inside & (np.sin((X + z) * 420) > .80)); ja = s.of('jacket') & ~inside; back = ja & (y > .03) & (ny > .1); sl = s.of('sleeve_l') & ~inside; lap = s.of('lapel_l', 'lapel_r') & ~inside
    seam(X, back * 1., .0015); seam(X - .004, back & (z < 1.00), .0030); seam(x - np.interp(z, [.85, 1.10, 1.30, 1.44], [.088, .070, .088, .150]), back & (z < 1.44), .0013); seam(y - .018, ja & (nx * side > .55) & (z < 1.31), .0012); seam(x - np.interp(z, [1.00, 1.14, 1.31], [.140, .128, .134]), ja & front & (z > 1.0) & (z < 1.31), .0012)
    seam((z - .850) - .011, ja * 1., .0010); seam((np.abs(U - .5) - .495) * .98, ja & (z < 1.14), .0011, z); seam((U - .93) * .060, lap * 1., .0010, L * .4); seam((L - .895) * .085, (s.of('collar') & ~inside) * 1., .0010, X + y); seam((np.abs(U - .5) - .20) * .36, sl & (L > .12), .0011); el = s.of('elbow_l')
    s.put('3a2519', tw * (1 - step(.40, .62, s.ao)) * .55)
    # ---- lapels and collar: light along the roll, shade in the hollow behind it, and a clear shadow under every edge, so they stand off his chest in any light
    col = s.of('collar') & ~inside; roll = 1 - step(.055, .085, np.abs(U - .24 - .03 * np.sin(z * 31))); hollow = step(.50, .56, U + .02 * np.sin(z * 43)) * (1 - step(.84, .88, U)); s.put('a98361', lap * roll * ROLL * .8); s.put('4a3128', lap * hollow * ROLL * .6)
    s.put('a98361', col * (1 - step(.07, .10, np.abs(L - .38))) * ROLL * .6); s.put('4a3128', col * step(.62, .67, L) * (1 - step(.88, .92, L)) * ROLL * .5)
    d_ = near(p, ja & (z > 1.08) | lap, (col & (L > .97)) | (lap & (U > .965)), .03); d_[lap] = near(p, lap, col & (L > .97), .03)[lap]; s.put('3b2620', (ja | lap) * (1 - step(.0085, .0105, d_)) * ROLL * .85); s.put('50382f', (ja | lap) * (1 - step(.014, .017, d_)) * ROLL * .45)
    tones(el, '38231a', '281912', '654532', '7a573f'); s.put('7a573f', el * (s.edge == 1) * .5)
    # ---- shirt and quill: white, with cool shade
    wh = s.of('shirt', 'shirt_collar', 'shirt_cuff_l') & ~inside; tones(wh, 'b9c1d0', '8d96ab', 'f6f7f8', 'ffffff', (-.100, -.070, -.30, -.24, .060, .085, .130, .155)); sc = s.of('shirt_collar') & (s.edge == 0); s.put('98a1b5', wh * (1 - step(.35, .68, s.ao)) * .6); seam((L - .955) * .11, sc * 1., .0009, X + y); d_ = near(p, s.of('shirt') & ~inside, sc & (L > .97), .03); s.put('8f99ae', s.of('shirt') * (1 - step(.0065, .0085, d_)) * .9); s.put('ffffff', sc * (1 - step(.05, .09, np.abs(L - .33))) * .8); s.put('cdd4e0', sc * step(.60, .66, L + .03 * np.sin(X * 90)) * (1 - step(.86, .90, L)) * .7); seam((L - .30) * .05, s.of('shirt_cuff_l') * 1., .0009, X + y)
    q = s.of('quill', 'quill_down*'); tones(q, 'c2c6d0', 'a0a5b4', 'fbfaf6', 'ffffff', (-.14, -.09, -.4, -.3, .05, .08, .12, .15)); barb = (L * 11) % 1; qv = s.of('quill'); s.put('a9adba', qv * (barb > .80) * (.35 + .45 * step(.2, .9, U))); s.put('c2c6d0', qv * (1 - step(.02, .22, U)) * .7)
    # ---- the tie: satin, with a slanting shine and thin darker stripes
    ti = s.of('tie', 'tie_knot') & ~inside; tones(ti, '741426', '520c1d', 'bf3236', 'd8504a', (-.13, -.09, -.34, -.28, .050, .075, .120, .150)); a = ((X * .75 + z) / .0165) % 1; s.put('7d1624', ti * (a < .22) * .55); s.put('c98b3a', ti * (np.abs(a - .28) < .035) * .65)
    # ---- the vest: black brocade, hardly to be seen, with a seam on each side
    ve = s.of('vest', 'vest_under', 'vest_pocket_l') & ~inside; a1, a2 = np.sin(X * 210) * np.sin(z * 150), np.sin(X * 105 + np.sin(z * 150) * 1.2); s.put('32313b', ve * step(.45, .60, np.abs(a1) * .6 + np.abs(a2) * .5) * .75); tones(ve, '16151b', '0e0d12', '3b3944', '4f4c58', (-.10, -.07, -.30, -.24, .050, .075, .120, .145)); seam(x - np.interp(z, [.99, 1.20, 1.45], [.058, .064, .090]), (s.of('vest', 'vest_under') & front) * 1., .0012); seam((U * .42) - .0045, s.of('vest') * 1., .0007, z)
    # ---- trousers: dark wool, a pale line of light along the crease
    tr = s.of('trousers_l', 'trousers_r', 'hem_*', 'loop*') & ~s.of('loop'); tr &= ~np.isin(s.part, [i for i, q_ in enumerate(NAMES) if q_ == 'loop']); tones(tr, '292730', '1c1b23', '4c4a54', '5e5c67', (-.11, -.075, -.33, -.27, .070, .095, .150, .180)); cr = np.minimum(np.abs(U % 1), np.abs(1 - U % 1)) * .5; lg = s.of('trousers_l', 'trousers_r'); s.put('62606c', lg * line(cr, .0042) * step(.84, .76, z) * step(.05, .12, z) * .75); seam((np.where(s.right, 1 - U, U) - .25) * .5, lg * 1., .0012); seam(X, lg & (z > .84), .0012)
    # ---- leather: belt, straps, holder
    le = s.of('belt', 'goggle_strap_l', 'thigh_band*', 'holder', 'vial_loop*', 'cup_pad_l', 'cuff_button*'); s.times('6a5a58', le * (1 - step(-.18, -.10, lit)) * .9); s.put('7b5640', le * (step(.05, .08, lit) * .5 + step(.64, .76, mid) * .18)); s.put('8d6548', le * (s.edge == 1) * .6); seam(np.maximum(np.abs(z - .6965) - .044, -9), s.of('holder') * 1., .0010); s.put('a07a55', s.of('belt') * line(np.abs(z - .962) - .0115, .0009) * (np.sin(np.arctan2(X, -y) * 150) > -.3) * .8)
    # ---- boots: polished brown, with the punched pattern of brogues
    bt = s.of('boot_l', 'shaft_l', 'toecap_l', 'counter_l', 'flap?_l', 'shaft_pad_l') & ~inside; bt |= np.isin(s.part, [i for i, q_ in enumerate(NAMES) if q_ in ('flapa_l', 'flapb_l')]) & ~inside; tones(bt, '35211a', '231510', '74503a', '96704f', (-.13, -.07, -.38, -.30, .055, .080, .145, .170)); s.put('b58c66', s.of('toecap_l') * step(0, .02, up - .78) * step(-.144, -.136, y) * (1 - step(-.126, -.120, y)) * .7); seam(z - .038, s.of('boot_l') * 1., .0010); seam(y + .113, s.of('toecap_l') * 1., .0011, x); seam(y - .066, s.of('counter_l') * 1., .0011, z)
    tc = s.of('toecap_l'); dots = np.hypot(((x / .0062) % 1) - .5, (y + .1185) / .0062); s.put('1d110c', tc * (up > .2) * (1 - step(.24, .34, dots)) * .9); a = np.hypot((x - .100) / .020, (y + .150) / .016); s.put('1d110c', tc * (up > .3) * (np.abs(a - 1) < .10) * (np.sin(np.arctan2(y + .150, x - .100) * 14) > 0) * .9)
    s.put('8d6345', s.of('sole_edge_l') * (s.edge == 1) * .6); lug = np.abs(y / .0135 - np.round(y / .0135)); s.put('120c0a', s.of('heel_l', 'tread_l') * (1 - step(.08, .14, lug)) * (np.abs(up) < .5) * .95)
    ink = ink * np.where(ve | tr, .6, np.where(wh, .6, 1.)); s.c = s.c * (1 - ink[:, None] * .66) + s.c * hx('4a3a44') * ink[:, None] * .10; s.save(OUT + '/paint.png')
def skin():      # throat and hands: warm shade in tones of its own, redder at knuckles and fingertips
    s = Sheet('Skin')      # the plain skin of the base: his own has the tint under his hairline
    x, y, z = s.x, s.y, s.z; up = s.nor[:, 2]; nx = s.nor[:, 0] * np.where(s.right, -1, 1); face = cv2.imread(OUT + '/../base_man/skin.png')[300:420, 400:620, 2::-1].reshape(-1, 3); base = np.median(face, 0).astype(np.float32) / 255; print('skin', (base * 255).round()); s.c[:] = base
    hand, th = s.of('hand_l'), s.of('throat'); t = (x - .475) * .5955 + (1.075 - z) * .803; s.put(base * hx('f2b09c') ** .55, hand * step(.055, .13, t) * .45); s.put(base * hx('e8a78f') ** .8, hand * (1 - step(-.35, -.20, up + .5 * nx)) * .85); s.put(base * hx('e8a78f') ** .8, th * (1 - step(-.30, -.14, up)) * .6); s.put(base * hx('c98270'), (1 - step(.42, .62, s.ao)) * np.where(th, .45, .65)); s.save(OUT + '/body.png')
def metal():      # brass, and the glass of the goggles with two slanting reflections
    s = Sheet('Metal'); nx, ny, up = s.nor.T; big = noise(s.p, .02, 5); tone = .30 * up - .14 * ny + .14 * (big - .5); g = ~s.of('lens_l'); s.put('efc665', g * step(.12, .17, tone) * .85); s.put('fbe6a6', g * step(.27, .32, tone) * .7); s.put('8c5a22', g * (1 - step(-.10, -.04, tone)) * .8); s.put('f4d584', g * (s.edge == 1) * .6); s.times('7a5236', g * (1 - step(.40, .78, s.ao)) * .7)
    le = ~g; c = np.array((.0555, 1.363)); a, b = (s.x - c[0]) * np.where(s.right, -1, 1), s.z - c[1]; r = np.hypot(a * 1.04, b); q = b - .62 * a; s.put('93a7ad', le * step(-.004, -.012, q) * .55); s.put('ffffff', le * ((np.abs(q - .009) < .0055) | (np.abs(q + .0035) < .0016)) * .9); s.put('5f7076', le * step(.026, .030, r) * .7); s.save(OUT + '/metal.png', np.where(g, .78, .92).astype(np.float32))
if __name__ == '__main__':
    for n, f in (('cloth', cloth), ('skin', skin), ('metal', metal)):
        if len(sys.argv) < 2 or n in sys.argv[1:]: f()
