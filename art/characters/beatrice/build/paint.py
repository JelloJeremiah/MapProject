"""Paints Beatrice's clothes: characters/beatrice/paint.png, body.png (her skin) and metal.png (its see-through channel says how shiny). Everything is drawn here, from where
each dot sits on her (bake.py). Clean colour, one crisp tone of shade, thin seams.   python -I paint.py [cloth] [skin] [metal]"""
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

def cloth():
    s = Sheet('Body'); p, x, y, z = s.p, s.x, s.y, s.z; nx, ny, up = s.nor.T; side = np.where(s.right, -1., 1.); big, mid, fine = noise(p, .055, 1), noise(p, .022, 4), noise(p, .0065, 2); front = ny < 0; inside = s.edge == 2
    turn = s.fold(70); lit = .10 * up + 1.15 * (s.ao - .97) + .62 * turn + .05 * (big - .5) + .04 * (mid - .5); ink = np.zeros(len(p), np.float32)
    def seam(d, where, w=.0013, stitch=None, off=.0036):      # a seam, and beside it a row of stitches
        nonlocal ink; ink = np.maximum(ink, line(d, w) * where)
        if stitch is not None: ink = np.maximum(ink, line(np.abs(d) - off, .0008) * where * (np.sin(stitch * 1150) > -.35) * .6)
    # ---- leather: jacket and sleeves
    jk, sl = s.of('jacket') & ~inside, s.of('sleeve_l') & (s.uv[:, 1] < .985); more = s.of('arm_pocket', 'arm_flap', 'welt_*', 'back_loop*'); lea = jk | sl | more; U, L = s.uv[:, 0], s.uv[:, 1]
    s.put('753f26', lea * (1 - step(-.120, -.085, lit)) * .92); s.put('52291e', lea * (1 - step(-.36, -.30, lit)) * .9); s.put('a96a3b', lea * step(.075, .100, lit) * .8); s.put('c58c58', lea * step(.165, .190, lit) * .75)
    band = (jk & (z < .8165)) | (sl & (L > .885)); s.put('6f3d24', band * .85); rib = np.where(jk, U * 74, U * 30); wave = np.abs(rib - np.round(rib)); s.put('4a2719', band * (1 - step(.06, .15, wave)) * .85); s.put('8a5030', band * step(.28, .42, wave) * .6); seam(np.where(jk, z - .8180, (L - .884) * .55), (jk | sl) * 1., .0018)
    body = jk & (z > .820); seam(z - 1.188 - .03 * x, body & ~front & (x < .165), .0014, p[:, 0]); seam(x, body & ~front & (z < 1.188), .0014, z); seam((np.abs(U - .5) - .165) * .86, body & (z < 1.188), .0013, z)
    EDGE = np.interp(z, [.76, .90, 1.0, 1.10, 1.2], [.140, .118, .108, .104, .115]); seam(x - EDGE, body & front & (z < 1.18), .0012, z, .003); seam(z - 1.232 - .3 * (x - .15), body & front & (x > .12), .0012, x)
    back_arm = np.abs(((U - .25 + .5) % 1) - .5) * .42; seam(back_arm, sl & (L > .12) & (L < .88), .0013, L * .55); seam(L - .155 - .02 * np.cos(U * 6.28), sl * 1., .0013, U * .42); s.put('5b4636', s.of('elbow_l') * (1 - step(-.10, -.03, lit)) * .7); s.put('8d6547', s.of('elbow_l') * step(.0, .08, lit + .2 * (big - .5)) * .6)
    s.put('b57a48', lea * (s.edge == 1) * .5); s.times('8c7a72', s.of('jacket') * inside * (1 - step(.45, .85, s.ao)) * .8); s.put('b7a286', s.of('jacket') * inside * step(.5, .6, mid) * .5)
    s.times('c3bdc2', lea)      # browner, as in the drawing
    # grain: fine leather creases, deeper in the folds, and edges rubbed a little paler. Quiet on purpose: loud patches looked like camouflage. LEATHER 0 is smooth, 2 is rough
    LEATHER = 1.; hide = p[lea] + (noise(p[lea], .009, 21) - .5)[:, None] * .003; net = lambda size, seed, w: 1 - step(w * .35, w, np.abs(noise(hide, size, seed) - .5)); pores, creases, wear = np.zeros((3, len(p)), np.float32); pores[lea] = np.maximum(net(.0030, 22, .080), net(.0042, 23, .070)); creases[lea] = np.maximum(net(.0070, 24, .034), net(.0095, 25, .026)); wear[lea] = noise(hide, .0060, 26) * .5 + noise(hide, .0026, 27) * .5
    ribs = band | s.of('back_loop*', 'welt_*'); bend = .35 + .65 * step(.03, .12, np.abs(turn)); s.times('a88a80', pores * lea * ~ribs * .40 * LEATHER); s.times('8f6a5f', creases * lea * ~ribs * bend * .42 * LEATHER); s.put('c98f58', lea * ~ribs * step(.42, .66, wear) * step(.06, .22, turn) * step(-.02, .06, lit) * .34 * LEATHER)
    # ---- fleece: soft curls, not noise
    fl = s.of('lapel_l', 'collar'); lit = lit + .075 * s.of('collar'); curl = noise(p, .0085, 8) * .7 + fine * .3; s.put('cdb797', fl * (1 - step(-.16, -.09, lit + .16 * (curl - .5))) * .75); s.put('a68d74', fl * (1 - step(-.42, -.32, lit)) * .75); s.put('dccbad', fl * (1 - step(.30, .36, curl)) * .55); s.put('f1e7d6', fl * step(.62, .68, curl) * step(-.10, .04, lit) * .6); s.put('b9a184', s.of('lapel_l') * line(np.minimum(np.abs(U - .985), np.abs(U - .13)) * .1, .0016) * .35)
    # ---- top
    tp = s.of('top') & ~inside; form = up * .80 - ny * .60; soft = lit * 0 + np.where(z > 1.063, 0, lit); lit_was = lit      # her chest is shaded by its own round form, never by outlines round it
    chest = tp & front & (z > 1.060); s.put('4c6033', chest * (1 - step(.10, .17, form)) * .9); s.put('33452a', chest * (1 - step(-.22, -.14, form)) * .8); s.put('56693a', chest * (1 - step(.004, .013, x)) * step(1.085, 1.11, z) * (1 - step(1.150, 1.175, z)) * .75); s.put('8a9a58', chest * step(.90, .925, form) * step(.022, .032, x) * .7); lit = np.where(chest, 0., lit)
    s.put('4c6033', tp * (1 - step(-.105, -.075, lit)) * .9); s.put('33452a', tp * (1 - step(-.38, -.30, lit)) * .85); s.put('8a9a58', tp * step(.085, .110, lit) * .7); s.put('53663a', tp * (z < 1.060) * .35); lit = lit_was; seam(np.where(z < 1.05, z - 1.0225 - .004 * np.sin(np.arctan2(p[:, 0], -y) * 3 + 1), 1), tp * 1., .0012); rim = np.where(front, 1.188 + .10 * np.minimum(1, x / .115) ** 2.6, 9); seam(rim - z - .0085, tp * front, .0011)
    # ---- trousers
    tr = s.of('trousers_l'); den = tr | s.of('cargo*', 'loop*'); dust = step(.52, .22, z); s.put('5a4a3f', tr * dust * .55); s.put('342e2d', den * (1 - step(-.105, -.075, lit)) * .92); s.put('231f21', den * (1 - step(-.34, -.28, lit)) * .9); s.put('63584e', den * step(.070, .095, lit) * .8); s.put('7d7061', den * step(.155, .180, lit) * .65)
    cx = np.interp(z, [.22, .46, .75, .93], [.116, .103, .09, .08]); outer = nx * side > .6; yc = np.interp(z, [.22, .30, .46, .6, .75, .93], [.014, .012, -.018, -.018, -.010, -.030]); seam(y - yc, tr & outer, .0013, z); seam(y - yc - .010, tr & outer, .0010); seam(y - yc, tr & (nx * side < -.6) & (z < .72), .0011)
    seam(path(p[:, 0], z, [(.017, .93), (.017, .845), (.010, .825), (.0, .815)]), tr & front & (p[:, 0] > -.004), .0012, z); seam(path(x, z, [(.074, .925), (.092, .895), (.128, .862), (.165, .85)]), tr & front, .0013, x); seam(p[:, 0], tr & (z > .74), .0012)
    pk = path(x, z, [(.040, .868), (.112, .874), (.110, .806), (.075, .786), (.041, .800), (.040, .868)]); seam(pk, tr & ~front, .0013, x + z); seam(z - .888 + .10 * x, tr & ~front, .0012, x)
    for a, b, w in (((.100, .625), (.128, .652), .0032), ((.092, .618), (.118, .640), .0011), ((.106, .612), (.132, .634), .0011)): d = segment(p[:, 0], z, a, b); s.put('d9c3b2' if w > .002 else '231f21', tr & front & (p[:, 0] > 0) & (d < 9)) if 0 else s.put('e2c6b2' if w > .002 else '2a2526', (tr & front & (p[:, 0] > 0)) * line(d, w) * .9)      # the tear on her left thigh
    # ---- boots, straps and pouches
    bt = s.of('boot_l', 'shaft_l', 'toecap_l', 'boot_cuff_l') & ~inside; lb = s.of('belt', 'thigh_strap*', 'pouch*', 'boot_strap_l', 'ankle_strap_l', 'back_belt', 'arm_band', 'wrist_l'); s.put('2a221f', bt * (1 - step(-.13, -.06, lit)) * .9); s.put('5c4a3f', bt * step(.055, .080, lit) * .8); s.put('80695a', bt * step(.150, .175, lit) * .7); s.put('b39c88', s.of('toecap_l') * step(.0, .02, up - .80) * step(-.125, -.120, y) * (1 - step(-.108, -.104, y)) * .7)
    fx = np.interp(y, [-.15, .03], [.1305, .1185]); s.put('1d1817', s.of('shaft_l', 'boot_l') * front * line(np.where((z > .10) & (z < .243) & (y < -.0), x - .1165, 1), .021) * .85); seam(np.abs(x - .1165) - .0205, s.of('shaft_l', 'boot_l') & front & (z > .10) & (z < .235), .0012, z); seam(x - .115, s.of('shaft_l') & ~front, .0012, z, .003); seam(np.hypot((y - .085) / 1.0, z - .02) - .078, s.of('boot_l') & (y > .0), .0012, y + z); seam(z - .034, s.of('boot_l') * 1., .0010); seam(y + .103, s.of('toecap_l') * 1., .0011, x)
    s.put('17161a', lb * (1 - step(-.18, -.10, lit)) * .7); s.put('55504f', lb * step(.07, .10, lit) * .5); s.put('6d625c', lb * (s.edge == 1) * .4); sew = s.of('belt', 'back_belt', 'thigh_strap*'); zc = np.where(s.of('belt'), .903, np.where(s.of('back_belt'), .978, 0)); ink = np.maximum(ink * 1, 0); s.put('6b6260', s.of('belt', 'back_belt') * line(np.abs(z - zc) - .0112, .0009) * (np.sin(np.arctan2(p[:, 0], -y) * 150) > -.3) * .7)
    sole = s.of('sole_edge_l', 'heel_l', 'tread_l'); s.put('4a4039', s.of('sole_edge_l') * (s.edge == 1) * .6); lug = np.abs(y / .0135 - np.round(y / .0135)); s.put('0f0d0d', s.of('heel_l', 'tread_l') * (1 - step(.08, .14, lug)) * (np.abs(up) < .5) * .95); s.put('3a332f', s.of('heel_l', 'tread_l') * step(.2, .3, lug) * (np.abs(up) < .5) * .5)
    # ---- pads, gloves, small dark things
    pd = s.of('knee_pad_l', 'knee_rim_l'); s.put('6a5c49', pd * (1 - step(-.12, -.05, lit)) * .8); s.put('a69579', s.of('knee_pad_l') * step(.0, .015, z - .474 + .03 * (big - .5) + .010 * (mid - .5)) * .75); s.put('c4b596', s.of('knee_pad_l') * step(.60, .63, big + .5 * (z - .468)) * (z > .478) * .7); s.put('b5a588', pd * (s.edge == 1) * .55); kd = path(np.abs(x - .1035), z, [(0, .514), (.021, .514), (.028, .505), (.0255, .432), (.020, .424), (0, .424)]); seam(kd, s.of('knee_pad_l') * 1., .0010)
    gl = s.of('glove_l'); s.put('121116', gl * (1 - step(-.20, -.11, lit)) * .8); s.put('3f3e48', gl * step(.06, .09, lit) * .7); s.put('63626f', gl * step(.17, .20, lit) * .5)
    hand, knuckle = np.array((.423, -.0033, .9036)), np.array((.4637, -.0053, .8527)); d = (knuckle - hand) / np.linalg.norm(knuckle - hand); q = p * np.stack([side, side * 0 + 1, side * 0 + 1], 1) - hand; t = q @ d; back = (nx * side * .75 + up * .66) > .55; s.put('f0cdb5', gl * back * (1 - step(.0085, .0098, np.maximum(np.abs(t - .036) * 1.0, np.abs(q[:, 1] + .004) * .85))) * 1.); seam(np.maximum(np.abs(t - .036), np.abs(q[:, 1] + .004) * .85) - .0105, gl & back, .0011)
    # ---- seams last. Each is a deep tone of its own cloth, never black
    s.c = s.c * (1 - ink[:, None] * .68) + s.c * hx('6a4038') * ink[:, None] * .10; s.save(OUT + '/paint.png')
def skin():      # warm shade in tones of its own, a flush where blood is close, and the lines an artist would draw
    s = Sheet('Skin'); p, x, y, z = s.p, s.x, s.y, s.z; nx, ny, up = s.nor.T; body = s.of('skin'); hand = ~body; front = ny < 0; base, shade, deep, flush, light = 'f6d6c0', 'e6ae95', 'c98270', 'eeae9a', 'fff0e2'; s.c[:] = hx(base)
    waist = np.interp(z, [.905, .95, .99, 1.03, 1.08], [.128, .113, .101, .102, .114]); belly = body & (z < 1.06); side = x / waist
    s.put(flush, belly * step(.45, .95, side) * .40); s.put(shade, belly * step(.70, .735, side + .10 * np.cos((z - .985) * 38)) * .9); s.put(deep, belly * step(.93, .96, side) * .55)
    s.put(shade, belly * front * step(.996, .9985, z + .010 * np.cos(x * 34) - .004) * .95); s.put(deep, belly * front * step(1.007, 1.009, z) * .5)      # what her top casts
    line_x = .0365 + .010 * np.cos((z - .985) * 26); s.put(shade, belly * front * (1 - step(.0010, .0042, np.abs(x - line_x))) * step(.925, .95, z) * (1 - step(.985, 1.0, z)) * .55)      # the sides of her belly
    s.put(shade, belly * front * (1 - step(.0008, .0026, x)) * step(.975, .985, z) * .75); s.put(flush, belly * front * (1 - step(.006, .024, np.hypot(x, (z - .966) * .8))) * .6); s.put(light, belly * front * (1 - step(.45, .60, np.hypot((x - .0195) / .024, (z - .972) / .034))) * .5)
    s.put(shade, belly * front * (1 - step(.0010, .0030, np.abs(z - .915 - .55 * (x - .05)))) * step(.045, .060, x) * .6); s.put('8f4c42', belly * front * (1 - step(.0022, .0040, np.hypot(x * 1.25, (z - .968) * .62))) * .95); s.put(shade, belly * front * (1 - step(.0045, .0062, np.hypot(x * 1.1, (z - .970) * .62))) * step(.968, .970, z) * .55)
    up_ = body & (z >= 1.06); form = up * .80 - ny * .60; s.put(flush, up_ * front * (1 - step(.30, .62, form)) * .5); s.put(shade, up_ * front * (1 - step(.0, .016, x + .25 * np.maximum(0, z - 1.215))) * (1 - step(1.222, 1.240, z)) * .9); s.put(deep, up_ * front * (1 - step(.0012, .0045, x)) * (1 - step(1.205, 1.225, z)) * .75); s.put(light, up_ * front * (1 - step(.010, .017, np.hypot(x - .052, (z - 1.205) * 1.7))) * .7)
    collar_ = 1.278 + .16 * (x - .02); s.put(shade, up_ * front * (1 - step(.0010, .0034, np.abs(z - collar_ + .004))) * step(.014, .024, x) * .7); s.put(light, up_ * front * (1 - step(.0010, .0030, np.abs(z - collar_ - .003))) * step(.018, .030, x) * .6); s.put(shade, up_ * step(1.300, 1.325, z) * .4); s.put(shade, up_ * step(.115, .125, x) * .6)
    s.put(shade, hand * (1 - step(-.35, -.22, up + .25 * nx * np.sign(p[:, 0]))) * .85); s.put(flush, hand * (z < np.quantile(z[hand], .30)) * .45); s.put(deep, hand * (1 - step(.42, .62, s.ao)) * .6); s.save(OUT + '/body.png')
def metal():
    s = Sheet('Metal'); nx, ny, up = s.nor.T; big = noise(s.p, .03, 5); mask = s.of('mask*', 'rib*', 'filter_l', 'filter_r'); core = s.of('filter_core*'); tone = .22 * up - .10 * ny + .16 * (big - .5); s.put('575c66', s.of('mask', 'filter_l', 'filter_r') * step(.06, .13, tone) * .6); s.put('1f2126', mask * (1 - step(-.12, -.05, tone)) * .55); s.put('c9ced4', (s.edge == 1) * ~core * .45); s.times('808088', (1 - step(.40, .78, s.ao)) * mask * .7); s.put('e8566a', core * step(.05, .15, tone) * .6); s.put('6e1628', core * (1 - step(-.14, -.04, tone)) * .7)
    s.save(OUT + '/metal.png', np.where(core, .25, np.where(s.of('mask', 'filter_l', 'filter_r'), .45, .85)).astype(np.float32))
if __name__ == '__main__':
    for n, f in (('cloth', cloth), ('skin', skin), ('metal', metal)):
        if len(sys.argv) < 2 or n in sys.argv[1:]: f()
