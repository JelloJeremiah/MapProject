"""Paints Jericho's clothes: characters/jericho/paint.png, body.png (his hands) and metal.png (its see-through channel says how shiny). Everything is drawn here, from where
each dot sits on him (bake.py). Clean colour, one crisp tone of shade, thin seams.   python -I paint.py [cloth] [skin] [metal]"""
import sys, json, os; sys.path.append(os.environ.get('OPENCV_FOLDER', 'D:/ComfyUI-3D/opencv'))
import cv2, numpy as np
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
def leaves(s, c):      # gold thread: a winding stem with a leaf on either side of it by turns. s: along the border, c: across it, in metres
    stem = line(c - .0032 * np.sin(s * 2 * np.pi / .056), .0011); out = stem * .9; i = np.floor(s / .014); f = (s / .014 - i - .5) * .014; g = np.where(i % 2 == 0, 1., -1.)
    for turn, size in ((.62, 1.), ): u, v = f, c - g * .0052; a, b = u * np.cos(turn) + g * v * np.sin(turn), -g * u * np.sin(turn) + v * np.cos(turn); out = np.maximum(out, 1 - step(.82, 1.08, np.hypot(a / .0064, b / .0025)))
    return np.maximum(out, line(np.abs(c) - .0135, .0011))
def cloth():
    s = Sheet('Body'); p, x, y, z = s.p, s.x, s.y, s.z; X = p[:, 0]; nx, ny, up = s.nor.T; U, L = s.uv.T; side = np.where(s.right, -1., 1.); big, mid, fine = noise(p, .055, 1), noise(p, .022, 4), None; front = ny < 0; inside = s.edge == 2; ink = np.zeros(len(p), np.float32)
    turn = s.fold(70); lit = .10 * up + 1.15 * (s.ao - .97) + .62 * turn + .04 * (big - .5) + .03 * (mid - .5)
    def tones(m, shade, deep, light, pale, at=(-.12, -.085, -.36, -.30, .075, .100, .165, .190)): s.put(shade, m * (1 - step(at[0], at[1], lit)) * .92); s.put(deep, m * (1 - step(at[2], at[3], lit)) * .9); s.put(light, m * step(at[4], at[5], lit) * .8); s.put(pale, m * step(at[6], at[7], lit) * .7)
    def seam(d, where, w=.0013, stitch=None, off=.0036):      # a seam, and beside it a row of stitches
        nonlocal ink; ink = np.maximum(ink, line(d, w) * where)
        if stitch is not None: ink = np.maximum(ink, line(np.abs(d) - off, .0008) * where * (np.sin(stitch * 1150) > -.35) * .6)
    # ---- the coat
    ct = s.of('coat_l') & ~inside; sl = s.of('sleeve_l'); more = s.of('hem_l', 'half_belt', 'breast_pocket'); all_ = ct | sl | more; lining = s.of('coat_l') & inside
    tones(all_, '3f2f30', '2b2027', '6b554a', '846c5d'); s.put('5f4a41', all_ * step(.50, .60, big) * step(-.06, .02, lit) * .35)
    s.put('35656d', lining * (1 - step(-.20, -.10, lit)) * .9); s.put('244852', lining * (1 - step(-.42, -.32, lit)) * .9); s.put('68a3a0', lining * step(.03, .06, lit) * .6)
    seam((U - .045) * .45, ct * 1., .0009, z, .0); back = ct & ~front & (y > .04); seam(z - 1.352 + .10 * x, back & (x < .165), .0015, X); pr = np.interp(z, [.66, .86, 1.15, 1.35], [.150, .108, .078, .086]); seam(x - pr, back & (z < 1.345), .0014, z); seam(x, back & (z > .85), .0014, z)
    seam((U - .50) * .45, ct & (z < 1.30), .0013, z); seam(x - .152 - .75 * (z - 1.19) ** 2, ct & front & (y < .02) & (z > 1.05) & (z < 1.34), .0012, z)
    tri = [(-.156, 1.318), (-.106, 1.232), (-.108, 1.150)]; cr = [(b[0] - a[0]) * (z - a[1]) - (b[1] - a[1]) * (X - a[0]) for a, b in zip(tri, tri[1:] + tri[:1])]; flash = ct & front & s.right & (y < 0) & ((np.minimum.reduce(cr) > 0) | (np.maximum.reduce(cr) < 0)); s.put('dcb340', flash); s.put('b98a2c', flash * (1 - step(-.12, -.085, lit)) * .8); seam(near(ct & front & s.right, X, z, tri + tri[:1]), ct & front & s.right & (y < 0), .0013)      # the yellow flash on his right
    a1 = np.abs(((U - .5 + .5) % 1) - .5) * .42; seam(a1, sl & (L > .15), .0013, L * .52); seam((L - .47) * .52, sl * 1., .0011, U * .42)
    pp = [(.124 + .94 * a, 1.292 + b) for a, b in ((-.034, .062), (.034, .055), (.034, -.058), (-.022, -.062), (-.034, -.050), (-.034, .062))]; bp = s.of('breast_pocket'); s.put('d2ccbc', bp * (near(bp, X, z, pp[2:6]) < .0075)); seam(near(bp, X, z, pp[2:6]) - .0078, bp * 1., .0011)
    hb = s.of('half_belt'); seam(np.abs(z - 1.150) - .0145, hb * 1., .0009, X); seam(np.abs(z - 1.170) - .0, ct * 0., .001)
    # ---- pale binding: yellow inside on his left, red low on his right
    pi = s.of('piping_l'); tones(pi | s.of('welt_l', 'loop*'), 'a7a09a', '7b7475', 'e6e1d4', 'f0ece1'); s.put('d9b13f', pi & ~s.right & (U > .52) & (z < 1.33)); s.put('b23e58', pi & s.right & (U > .52) & (z < .98)); seam((U - .52) * .02, pi * 1., .0011)
    # ---- shoulder plates: a raised rim, two joints and a crest on each
    pl = s.of('plate_l') & ~inside; tones(pl, 'aaa49f', '7f7a7c', 'e9e5da', 'f5f2e9'); s.put('c4beb2', pl * step(.52, .60, mid + .35 * (big - .5)) * .45); e1, e2 = -(y - .035), (x - .193) * .707 + (1.417 - z) * .707 - .052; rim = np.minimum(np.minimum(U, 1 - U) * .235, (1 - L) * .227); seam(rim - .0125, pl & (L > .03), .0015); s.put('f3f0e6', pl * line(rim - .0100, .0016) * .8); seam((L - .40) * .227 + .012 * np.cos((U - .5) * 5), pl & (rim > .013), .0014); seam((L - .365) * .227 + .012 * np.cos((U - .5) * 5), pl & (rim > .013), .0010)
    crest = np.full(len(p), 9.); r_ = np.hypot(e1, e2); crest = np.where(s.right, np.minimum.reduce([np.abs(r_ - .0245) - .0012, np.where(r_ < .0245, np.minimum(np.abs(e1), np.abs(e2)), 9) - .0010]), crest)
    shield = [(0, -.036), (.012, -.030), (.026, -.031), (.024, -.006), (.026, .010), (.016, .026), (0, .038)]; E1 = np.abs(e1); inner = [(q * .76, r * .78) for q, r in shield]; pq = pl & ~s.right; d = np.minimum.reduce([near(pq, E1, e2, shield) - .0011, near(pq, E1, e2, inner) - .0006, near(pq, E1, e2, [(0, -.020), (0, .020)]) - .0012, near(pq, E1, e2, [(0, -.010), (.010, -.014), (.010, -.002), (0, .002)]) - .0008, near(pq, E1, e2, [(0, .012), (.010, .004)]) - .0008]); crest = np.where(s.right, crest, d); s.put('57504f', pl * (1 - step(0, .0011, crest)) * .92)
    nick = np.zeros(len(p), np.float32); nick[pl] = 1 - step(.06, .12, np.abs(noise(p[pl] * np.array([1, 1, .35]), .010, 31) - .5)); s.put('8f8984', pl * nick * (crest > .003) * step(.60, .70, big) * .5)
    # ---- collar
    co = s.of('collar') & ~inside; tones(s.of('collar'), '1d1b21', '141318', '45424a', '5a5660'); s.put('d2ccbc', co * (L > .91)); s.put('a7a09a', co * (L > .91) * (1 - step(-.12, -.06, lit)) * .8); seam((L - .905) * .14, co * 1., .0011); seam((L - .80) * .14, co * 1., .0009, X + y); s.put('d2ccbc', co * (np.minimum(U, 1 - U) < .008))
    # ---- scarf: rich rose, gold leaves along its borders
    tail_ = s.of('tail_*'); sc = s.of('scarf') | tail_; tones(sc, '86294f', '581d42', 'c95c7d', 'd97a92', (-.10, -.07, -.30, -.24, .070, .095, .160, .185)); s.put('96355a', tail_ * inside * .6)
    wide = np.where(tail_, .085, 1); gold = np.where(s.of('scarf'), leaves(U * .98, (L - .845) * .25) * (L > .74) * (L < .955), leaves(L * np.where(s.of('tail_long'), .60, .44), np.abs(U - .5) * wide - .0245) * (np.abs(U - .5) * wide > .008) * (L > .05) * (L < .955)); gold = np.maximum(gold, tail_ * line((L - .968) * .55, .0016)); g_ = gold * sc * ~(tail_ & inside); s.put('e2b45c', g_ * .95); s.put('a8683f', g_ * (1 - step(-.10, -.07, lit)) * .8); s.put('f6d88c', g_ * step(.07, .095, lit) * .7)
    # ---- shirt, with the green one under it at the throat
    sh = s.of('shirt'); tones(sh, '4a332b', '332221', '7a5b45', '8d6d54'); v = (z - 1.312) * .42 - x; th = sh & front & (z > 1.30); s.put('c98d76', th * (v > .0085)); s.put('2f8265', th * (v > 0) * (v < .0085)); s.put('1f5f50', th * (v > 0) * (v < .0085) * (1 - step(-.12, -.06, lit)) * .8); seam(v, th * 1., .0012); seam(v - .0085, th * 1., .0010); seam(v + .005, th * 1., .0008, z, .0)
    seam(z - 1.030, sh * 1., .0011, X)
    # ---- trousers and cuffs
    tr = s.of('trousers_l'); cu = s.of('cuff_l'); tones(tr | cu, 'afaaae', '827d89', 'edeae0', 'f6f4ec', (-.105, -.075, -.32, -.26, .070, .095, .155, .180)); s.put('c9bfa9', tr * step(.52, .30, z) * step(.45, .60, big) * .45)
    outer = nx * side > .6; yc = np.interp(z, [.30, .40, .50, .65, .80, 1.03], [.040, .036, .014, .008, .005, -.010]); seam(y - yc, tr & outer, .0013, z); seam(y - yc - .010, tr & outer, .0010); seam(y - yc, tr & (nx * side < -.6) & (z < .77), .0011); seam(near(tr & front, X, z, [(.019, .995), (.019, .895), (.011, .872), (0, .862)]), tr & front & (X > -.004), .0012, z); seam(near(tr & front, x, z, [(.082, .990), (.100, .958), (.132, .928), (.166, .915)]), tr & front, .0013, x); seam(X, tr & (z > .79), .0012); seam(near(tr & ~front, x, z, [(.044, .935), (.118, .940), (.116, .868), (.080, .848), (.046, .862), (.044, .935)]), tr & ~front, .0013, x + z); seam(np.minimum(np.abs(L - .10), np.abs(L - .52)) * .16, cu & ~inside, .0010, U * .44, .0)
    # ---- boots, belt, straps
    bt = s.of('boot_l', 'shaft_l', 'toecap_l', 'boot_cuff_l') & ~inside; tones(bt, '29222a', '1a161d', '5b4d48', '85756c', (-.13, -.07, -.38, -.30, .055, .080, .145, .170)); s.put('a8988c', s.of('toecap_l') * step(0, .02, up - .78) * step(-.120, -.115, y) * (1 - step(-.102, -.098, y)) * .7); seam(x - .128, s.of('shaft_l') & ~front, .0012, z, .003); seam(np.hypot(y - .105, z - .02) - .078, s.of('boot_l') & (y > .02), .0012, y + z); seam(z - .036, s.of('boot_l') * 1., .0010); seam(y + .097, s.of('toecap_l') * 1., .0011, x); seam((L - .90) * .06, s.of('boot_cuff_l') & ~inside, .0010, U * .4, .0)
    lb = s.of('belt', 'thigh_strap*', 'pouch*'); s.put('19171c', lb * (1 - step(-.18, -.10, lit)) * .7); s.put('514c4f', lb * step(.07, .10, lit) * .5); s.put('726a68', lb * (s.edge == 1) * .4); s.put('6b6264', s.of('belt') * line(np.abs(z - 1.016) - .0155, .0009) * (np.sin(np.arctan2(X, -y) * 150) > -.3) * .7); seam(near(s.of('pouch'), y, z, [(-.030, .705), (-.030, .642), (.032, .642), (.032, .705)]), s.of('pouch') * 1., .0010, y + z)
    s.put('4a4039', s.of('sole_edge_l') * (s.edge == 1) * .6); lug = np.abs(y / .0135 - np.round(y / .0135)); s.put('0f0d0d', s.of('heel_l', 'tread_l') * (1 - step(.08, .14, lug)) * (np.abs(up) < .5) * .95)
    # ---- the approved headband, eyepatch and earrings: their own picture
    s.c = s.c * (1 - ink[:, None] * .68) + s.c * hx('5a3440') * ink[:, None] * .10; hg = s.of('headgear'); old = cv2.imread(os.path.dirname(os.path.abspath(__file__)) + '/trim.png')[..., 2::-1].astype(np.float32) / 255; h, w = old.shape[:2]; q = np.stack([U[hg] * w - .5, (1 - L[hg]) * h - .5], 1).astype(np.float32); s.c[hg] = np.concatenate([cv2.remap(old, k[:, :1], k[:, 1:], cv2.INTER_LINEAR)[:, 0] for k in np.array_split(q, len(q) // 30000 + 1)])
    s.save(OUT + '/paint.png')
def skin():      # his hands: warm shade in tones of its own, redder at knuckles and fingertips
    s = Sheet('Skin'); up = s.nor[:, 2]; nx = s.nor[:, 0] * np.where(s.right, -1, 1); face = cv2.imread(OUT + '/skin.png')[300:420, 400:620, 2::-1].reshape(-1, 3); base = np.median(face, 0).astype(np.float32) / 255; print('skin', (base * 255).round()); s.c[:] = base; t = (s.x - .526) * .707 + (1.084 - s.z) * .707
    s.put(base * hx('f2b09c') ** .55, step(.055, .11, t) * .45); s.put(base * hx('e8a78f') ** .8, (1 - step(-.35, -.20, up + .5 * nx)) * .85); s.put(base * hx('c98270'), (1 - step(.42, .62, s.ao)) * .65); s.save(OUT + '/body.png')
def metal():
    s = Sheet('Metal'); nx, ny, up = s.nor.T; big = noise(s.p, .02, 5); tone = .24 * up - .12 * ny + .16 * (big - .5); s.put('dcdad2', step(.10, .16, tone) * .8); s.put('77747a', (1 - step(-.10, -.03, tone)) * .7); s.put('eceae2', (s.edge == 1) * .5); s.times('75727a', (1 - step(.40, .78, s.ao)) * .7); s.save(OUT + '/metal.png', np.full(len(s.p), .75, np.float32))
if __name__ == '__main__':
    for n, f in (('cloth', cloth), ('skin', skin), ('metal', metal)):
        if len(sys.argv) < 2 or n in sys.argv[1:]: f()
