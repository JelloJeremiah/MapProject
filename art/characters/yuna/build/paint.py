"""Paints Yuna: cloth into paint.png, metal into metal.png (its see-through channel says how shiny), hair into hair.png. Everything is drawn here,
from where each dot sits on her (bake.py). Clean colour, soft edged shade, thin seams. python -I paint.py <folder for the pictures>"""
import sys, json, math, os; sys.path.append(os.environ.get('OPENCV_FOLDER', 'D:/ComfyUI-3D/opencv'))
import cv2, numpy as np
W = os.path.dirname(os.path.dirname(os.path.abspath(__file__))).replace('\\', '/') + '/work/'; OUT = sys.argv[1]; NAMES = json.load(open(W + 'parts.json'))['names']
hx = lambda h: np.array([int(h[i:i + 2], 16) / 255 for i in (0, 2, 4)], np.float32)
def step(a, b, x): q = np.clip((x - a) / (b - a), 0, 1); return q * q * (3 - 2 * q)
line = lambda d, w: 1 - step(w * .45, w, np.abs(d))      # a drawn line: d is how far away it is
def noise(p, size, seed):      # soft blotches in space, the same across every seam
    R = np.random.default_rng(seed).random((32, 32, 32)).astype(np.float32); q = p / size + 100.5; i = np.floor(q).astype(int); f = q - i; f = f * f * (3 - 2 * f); out = 0
    for a in (0, 1):
        for b in (0, 1):
            for c in (0, 1): out = out + R[(i[:, 0] + a) % 32, (i[:, 1] + b) % 32, (i[:, 2] + c) % 32] * (f[:, 0] if a else 1 - f[:, 0]) * (f[:, 1] if b else 1 - f[:, 1]) * (f[:, 2] if c else 1 - f[:, 2])
    return out
class Sheet:
    def __init__(s, name):
        m = {k: np.load(f'{W}map_{name}_{k}.npy') for k in ('at', 'facing', 'tint', 'tag', 'along', 'ao')}; s.n = m['at'].shape[0]; s.on = m['tag'][..., 3] > .5; s.p = m['at'][s.on][:, :3]; s.nor = m['facing'][s.on][:, :3]; s.c = m['tint'][s.on][:, :3].astype(np.float32); t = m['tag'][s.on]; s.part = np.round(t[:, 0]).astype(int); s.edge = np.round(t[:, 1]).astype(int); s.right = t[:, 2] > .5; s.uv = m['along'][s.on][:, :2]
        a = m['ao'][..., 0]; al = (m['ao'][..., 3] > .5).astype(np.float32); a = cv2.GaussianBlur(a * al, (0, 0), 1.6) / np.maximum(cv2.GaussianBlur(al, (0, 0), 1.6), 1e-3); s.ao = cv2.resize(a, (s.n, s.n), interpolation=cv2.INTER_LINEAR)[s.on]; s.x = np.abs(s.p[:, 0]); s.z = s.p[:, 2]; s.y = s.p[:, 1]
    def of(s, *n): return np.isin(s.part, [i for i, q in enumerate(NAMES) if any(q == k or (k.endswith('*') and q.startswith(k[:-1])) for k in n)])
    def put(s, colour, how):  how = np.clip(how, 0, 1)[:, None]; s.c = s.c * (1 - how) + (hx(colour) if isinstance(colour, str) else colour) * how
    def times(s, colour, how): how = np.clip(how, 0, 1)[:, None]; s.c = s.c * (1 - how + hx(colour) * how)
    def save(s, path, extra=None):
        im = np.zeros((s.n, s.n, 4), np.float32); im[s.on, :3] = s.c[:, ::-1]; im[s.on, 3] = 1 if extra is None else extra; on = s.on.astype(np.uint8); have = im.copy(); mask = on.astype(np.float32)
        for _ in range(5):      # carry colours past the edges, so nothing shows at the seams
            k = np.ones((5, 5), np.float32); b = cv2.filter2D(have * mask[..., None], -1, k, borderType=cv2.BORDER_REPLICATE); w = cv2.filter2D(mask, -1, k, borderType=cv2.BORDER_REPLICATE); new = (mask == 0) & (w > 0); have[new] = b[new] / w[new][:, None]; mask[new] = 1
        have[mask == 0] = np.r_[im[s.on, :3].mean(0), 1 if extra is None else .5]; have = have[::-1]; cv2.imwrite(path, np.clip(have * 255, 0, 255).astype(np.uint8) if extra is not None else np.clip(have[..., :3] * 255, 0, 255).astype(np.uint8))
def segment(px, pz, a, b): a, b = np.array(a, float), np.array(b, float); d = b - a; t = np.clip(((px - a[0]) * d[0] + (pz - a[1]) * d[1]) / (d @ d), 0, 1); return np.hypot(px - a[0] - t * d[0], pz - a[1] - t * d[1])
def drawn(lines, size=1400, thick=5, fill=False):      # curves on a square from -1 to 1
    im = np.zeros((size, size), np.uint8)
    for L in lines: q = ((np.asarray(L) * (1, -1) + 1) * size / 2 * 16).astype(np.int32); (cv2.fillPoly(im, [q], 255, cv2.LINE_AA, 4) if fill else cv2.polylines(im, [q], False, 255, thick, cv2.LINE_AA, 4))
    return im.astype(np.float32) / 255
def stamp(im, u, v):      # a picture laid over places from -1 to 1, blended between its dots; nothing outside it
    h, w = im.shape; x, y = (u + 1) * w / 2 - .5, (1 - v) * h / 2 - .5; ok = (x > 0) & (x < w - 1.01) & (y > 0) & (y < h - 1.01); out = np.zeros(len(u), np.float32); x, y = x[ok], y[ok]; i, j = x.astype(int), y.astype(int); f, g = x - i, y - j
    out[ok] = (im[j, i] * (1 - f) + im[j, i + 1] * f) * (1 - g) + (im[j + 1, i] * (1 - f) + im[j + 1, i + 1] * f) * g; return out
def smooth_line(P, n=40):
    q = np.array(P, float); q = np.vstack([2 * q[0] - q[1], q, 2 * q[-1] - q[-2]]); t = np.linspace(0, len(P) - 1 - 1e-6, n); i = t.astype(int); f = (t - i)[:, None]; a, b, c, d = q[i], q[i + 1], q[i + 2], q[i + 3]; return .5 * (2 * b + (c - a) * f + (2 * a - 5 * b + 4 * c - d) * f ** 2 + (3 * b - a - 3 * c + d) * f ** 3)
def crest():      # an embroidered crest for the sides of the hood: scrolls, a knot and four spear points
    half = []; spiral = lambda cx, cz, r, a0, turns, way: [(cx + r * (1 - .72 * t) * math.cos(a0 + way * turns * 2 * math.pi * t), cz + r * (1 - .72 * t) * math.sin(a0 + way * turns * 2 * math.pi * t)) for t in np.linspace(0, 1, 50)]
    def ribbon(L, w):      # a scroll drawn as two edges
        L = np.array(L); t = np.gradient(L, axis=0); t /= np.linalg.norm(t, axis=1, keepdims=True); n = np.stack([-t[:, 1], t[:, 0]], 1); k = (w * np.sin(np.linspace(.25, math.pi - .1, len(L))) ** .7)[:, None]; return [L + n * k, L - n * k]
    half += ribbon(smooth_line([(0, .16), (.16, .30), (.34, .26), (.40, .08), (.26, -.02), (.18, .08)]), .035) + ribbon(smooth_line([(.05, .42), (.22, .52), (.42, .48), (.56, .32), (.50, .20), (.42, .26)]), .035)
    half += ribbon(smooth_line([(.44, 0), (.62, .10), (.74, -.04), (.64, -.18), (.52, -.10)]), .032) + ribbon(smooth_line([(0, -.14), (.14, -.30), (.34, -.30), (.44, -.16), (.32, -.08)]), .035) + ribbon(smooth_line([(.06, -.44), (.24, -.54), (.44, -.46), (.52, -.30), (.42, -.24)]), .032)
    half += [[(0, .98), (.07, .74), (.05, .62), (.17, .60), (.07, .54), (0, .44)], [(0, -.96), (.06, -.76), (.04, -.64), (.14, -.60), (.06, -.55), (0, -.46)], [(.98, 0), (.80, .055), (.76, .16), (.72, .05)], [(.98, 0), (.80, -.055), (.76, -.14), (.72, -.05)], [(0, .14), (.12, 0), (0, -.14)], [(0, .07), (.055, 0), (0, -.07)], smooth_line([(.12, .70), (.36, .66), (.60, .50), (.74, .24)]), smooth_line([(.12, -.70), (.38, -.64), (.60, -.48), (.74, -.26)])]
    im = drawn(half + [np.array(L) * (-1, 1) for L in half]); body = drawn([[(0, .98), (.10, .66), (.40, .66), (.66, .44), (.74, .16), (.98, 0), (.74, -.16), (.62, -.46), (.38, -.62), (.10, -.64), (0, -.96), (-.10, -.64), (-.38, -.62), (-.62, -.46), (-.74, -.16), (-.98, 0), (-.74, .16), (-.66, .44), (-.40, .66), (-.10, .66)]], fill=True); return im, body
def letters(text, thick=9, scale=2.2, font=cv2.FONT_HERSHEY_DUPLEX): im = np.zeros((300, 1400), np.uint8); (w, h), _ = cv2.getTextSize(text, font, scale, thick); cv2.putText(im, text, ((1400 - w) // 2, 150 + h // 2), font, scale, 255, thick, cv2.LINE_AA); return im.astype(np.float32) / 255

def cloth():
    s = Sheet('Body'); p, x, y, z, up = s.p, s.x, s.y, s.z, s.nor[:, 2]; big, fine = noise(p, .05, 1), noise(p, .009, 2); inside = (s.edge == 2) & s.of('jacket', 'sleeve_l', 'hood', 'shirt'); white = s.of('jacket', 'sleeve_l', 'hood', 'flap_*') & ~inside; front = y < .0
    # shade: soft washes with a clear edge, cooler and darker where cloth folds away from the light
    lit = .30 * up + .10 * (s.nor[:, 1] < 0) + 1.15 * (s.ao - .78) + .22 * (big - .5) + .08 * (fine - .5); wash = step(-.05, -.16, lit) if 0 else 1 - step(-.18, -.07, lit); deep = 1 - step(-.46, -.34, lit)
    s.times('cfd8de', white * wash * .85); s.times('b9c4cf', white * deep * .8); s.put('f6f7f4', white * step(.20, .34, lit) * .55); s.times('eef0ea', white * (big > .62) * .25)
    ink = np.zeros(len(p), np.float32); soft = np.zeros(len(p), np.float32); jk, sl, hd = s.of('jacket') & ~inside, s.of('sleeve_l') & ~inside, s.of('hood') & ~inside
    # jacket: yoke, side panels, pockets, quilted shoulders, knitted band
    def seam(d, w, where, stitch=None):
        nonlocal ink, soft
        ink = np.maximum(ink, line(d, w) * where); soft = np.maximum(soft, (1 - step(0, .006, np.abs(d))) * where * .5)
        if stitch is not None: ink = np.maximum(ink, line(np.abs(d) - .0042, .0009) * where * (np.sin(stitch * 1050) > -.2) * .55)
    yoke = 1.262 + np.where(front, -.10 * np.maximum(x - .06, 0), .05 * x); body_ = z > 1.112; seam(z - yoke, .0016, jk * (x < .150) * 1., x); seam(x - (.080 + .06 * (1.262 - z)), .0014, jk * ~front * body_ * (z < yoke), z); seam(x - .074, .0014, jk * ~front * (z > yoke) * (z < 1.40), z); seam(x - (.132 - .10 * (1.262 - z)), .0014, jk * front * body_ * (z < yoke), z)
    slit = np.minimum.reduce([segment(x, z, a, b) for a, b in (((.094, 1.232), (.098, 1.232)), ((.098, 1.232), (.104, 1.150)), ((.104, 1.150), (.099, 1.146)), ((.099, 1.146), (.094, 1.232)))]); seam(slit, .0015, jk * front * 1.); s.times('8d98a6', jk * front * line(segment(x, z, (.0965, 1.228), (.1015, 1.152)), .004) * .8)
    q = (jk & (z > yoke + .004) & (x > .080) & ~(front & (x < .100) & (z > 1.30))) | (sl & (s.uv[:, 1] < .52)); a, b = (x + z * 1.12) / .0480, (x - z * 1.12) / .0480; da, db = np.abs(a - np.round(a)) * .0330, np.abs(b - np.round(b)) * .0330; ink = np.maximum(ink, np.maximum(line(da, .0011), line(db, .0011)) * q * .55); soft = np.maximum(soft, (1 - step(0, .007, np.minimum(da, db))) * q * .5); ink = np.maximum(ink, line(np.hypot(da, db), .0028) * q); s.put('ffffff', q * step(.006, .010, np.minimum(da, db)) * .28)
    seam(s.uv[:, 1] - .53, .0050, sl * 1.); L = s.uv[:, 1]; seam((np.abs(s.uv[:, 0] - .5) - .25) * .42, .0014, sl * (L > .53) * (L < .93), L * .37)
    band = (jk & (z < 1.108)) | (sl & (L > .935)); rib = np.where(jk, s.uv[:, 0] * 150, s.uv[:, 0] * 66); s.times('b4bfca', band * step(.1, .8, np.sin(rib * 2 * math.pi)) * .75); seam(np.where(jk, z - 1.109, (L - .932) * .37), .0016, (jk | sl) * 1.)
    seam(np.where(jk, np.minimum(s.uv[:, 0], 1 - s.uv[:, 0]) * .80 - .010, 1), .0012, jk * (z > 1.05), z)
    # hood: panels, hem and crest
    e = np.minimum(s.uv[:, 0], 1 - s.uv[:, 0]) * .62; seam(e - .016, .0013, hd * 1., z + y); seam(x - .046, .0014, hd * (y > -.06) * (z > 1.40), z + y); u, v = (-(y) + .008 + .006) / .080, (z - 1.545 - .10 * (-y - .0)) / .098; lines, body = crest(); side = hd * step(.35, .6, np.abs(s.nor[:, 0])); s.times('d6dce2', stamp(body, u, v) * side * .75); m = stamp(lines, u, v) * side; ink = np.maximum(ink, m * .85); s.put('ffffff', stamp(lines, u + .012, v - .012) * side * (m < .1) * .8)
    s.times('8f9aa6', soft * white * .55); s.put('6f7a88', ink * white * .85)
    s.put('7f8a97', (s.edge == 1) * white * (hd | jk) * .25); s.times('a9b2be', inside * s.of('jacket', 'sleeve_l', 'hood') * (1 - step(.35, .8, s.ao)) * .8); s.times('c8c2d4', inside * s.of('hood', 'jacket') * (big > .55) * .5); s.put('8f88a4', inside * hd * 0 + inside * s.of('hood') * line(e - .022, .0016) * .8)
    # shirt
    sh = s.of('shirt') & ~inside; lit2 = lit + .22 * np.sin(p[:, 0] * 95 + 1 + z * 9) * (z < 1.19) * step(1.19, 1.10, z) * 0; s.put('1b5a8a', sh * (1 - step(-.12, -.03, lit2)) * .8); s.put('143f66', sh * (1 - step(-.42, -.30, lit2)) * .8); s.put('3b93c6', sh * step(.10, .20, lit2 + .1 * (big - .5)) * .65); s.put('123a5e', sh * line(z - 1.0625, .0012) * .7); s.put('123a5e', sh * line(z - 1.312 + .02 * (1 - (x / .05) ** 2), .0014) * front * .7)
    marks = []
    for c in (-.40, .40): marks += [[(c - .34, .40), (c - .12, .40), (c, .20), (c + .12, .40), (c + .34, .40), (c + .13, .08), (c + .34, -.26), (c + .12, -.26), (c, -.04), (c - .12, -.26), (c - .34, -.26), (c - .13, .08)]]
    im = drawn(marks, fill=True); bones = drawn([[(-.22, -.40), (.22, -.60)], [(-.22, -.60), (.22, -.40)]], thick=34); [cv2.circle(bones, (int((1 + a * .24) * 700 + d), int((1 + .50 + b * .11) * 700 + g)), 20, 1, -1, cv2.LINE_AA) for a in (-1, 1) for b in (-1, 1) for d, g in ((0, -14), (0, 14))]; k = stamp(np.maximum(im, bones), p[:, 0] / .052, (z - 1.243) / .052) * sh * (s.nor[:, 1] < 0); s.put('eaf4f4', k * (.94 - .22 * wash))
    # strap: dark leather, quilted where it is broad, with orange piping
    st = s.of('strap'); a, b = s.uv[:, 0], s.uv[:, 1]; broad = np.maximum(1 - step(.20, .215, b / max(b[st].max(), .1)), step(.885, .90, b / max(b[st].max(), .1))); w = .025 + .014 * broad; ed = np.minimum(a, 1 - a) * w; q1, q2 = (a * w + b) / .0085, (a * w - b) / .0085; s.put('1f1c20', st * np.maximum(line(q1 - np.round(q1), .11), line(q2 - np.round(q2), .11)) * broad * (ed > .006) * .9); s.put('4b403c', st * (ed > .006) * (np.maximum(np.abs(q1 - np.round(q1)), np.abs(q2 - np.round(q2))) > .33) * broad * .7); s.put('d08a3a', st * line(ed - .0040, .0011) * broad); s.put('17161a', st * (1 - broad) * .75); s.put('3c3b42', st * (1 - broad) * line(ed - .003, .0010) * .9)
    # gloves and grip: black leather with soft light on top and seams
    g = s.of('glove_l', 'strap_tail', 'grip', 'wrap*'); s.put('3d3f49', g * step(.02, .16, lit) * .75); s.put('656a78', g * step(.30, .40, lit + .15 * (fine - .5)) * .5); s.put('101116', g * (1 - step(-.26, -.14, lit)) * .7); wr = s.of('wrap*'); s.put('c8842c', wr * (s.edge == 1) * .0); s.put('4a4d59', wr * (s.edge == 1) * .8); s.times('d8d8dc', s.of('strap*') * (s.ao < .55) * .8)
    s.save(OUT + '/paint.png')

def metal():
    s = Sheet('Metal'); p, x, y, z, nx, ny, up = s.p, s.x, s.y, s.z, *s.nor.T; dark = s.c.mean(1) < .42; pale = ~dark; amber = (s.c[:, 0] - s.c[:, 2] > .3); arm = pale & ~amber; big, fine = noise(p, .07, 5), noise(p * (1, 1, .22), .010, 6); rubber = s.of('waist', 'neck_core', 'hip_muscle*'); sw = s.of('sheath*', 'guard', 'pommel*', 'grip*'); leg = s.of('thigh_plate_l', 'thigh_back_l', 'shin_plate_l', 'calf_plate_l', 'hip_cap_l')
    # each facet its own clean tone, brighter toward the top, as a brush would lay it
    tone = .16 * up + .07 * np.where(ny < 0, 1, -1) * np.abs(ny) - .05 * np.abs(nx) + .10 * (big - .5) + .03 * (fine - .5); s.put('dce8ec', arm * step(.02, .16, tone) * .60); s.times('c9d6e2', arm * (1 - step(-.10, -.01, tone)) * .8); s.times('94a3b6', arm * (1 - step(.45, .85, s.ao)) * .75)
    ink = np.zeros(len(p), np.float32); cx = np.where(s.of('thigh_plate_l'), .1, .096)
    def panel(d, where, w=.0016): nonlocal ink; ink = np.maximum(ink, line(d, w) * where)
    th, shn, cap = s.of('thigh_plate_l'), s.of('shin_plate_l'), s.of('hip_cap_l'); side = nx * np.where(s.right, -1, 1) > .5; sy = -y - .03
    panel(sy - (.047 - .30 * np.maximum(.70 - z, 0)), th * side); panel(sy + .062 - .10 * (.80 - z), th * side * (z < .80)); panel(z - .676 - .12 * (x - .1), th * (ny < -.5) * ((x < .072) | (x > .113))); panel(z - .700, th * (ny > .5)); panel(z - (.780 - .18 * (sy + .02)), th * side * (sy > -.05) * (sy < .046) * 0)
    panel(z - .20, shn * 1.); panel(np.abs(x - .095) - .017, shn * (ny < -.5) * (z > .20) * (z < .40), .0012); panel(z - .400, shn * (ny < -.5) * (np.abs(x - .095) < .017), .0012); panel(z - .386 - .0, s.of('calf_plate_l') * 0.); panel(sy - .012, cap * side * 0.); r = np.hypot(sy + .010, z - .880); panel(r - .046, cap * side, .0014); panel(x, s.of('crotch_back') * (z < .955), .0018); panel(z - .895, s.of('crotch_front') * 1., .0014); panel(z - .053, s.of('instep_l') * (np.abs(nx) > .5)); panel(np.abs(x - .102) - .030, s.of('toe_plate_l') * (up > .3), .0013)
    s.put('46505e', ink * arm * .85); s.put('eef6f8', (s.edge == 1) * arm * step(-.55, .1, up) * .75)
    # small honest marks: a few scuffs, bolts and stencils
    rng = np.random.default_rng(11)
    for zc, sc, ang, ln in ((.735, .030, .9, .030), (.722, .024, .9, .016), (.640, -.030, 1.1, .018), (.340, -.020, 1.2, .022), (.250, -.040, .8, .014), (.905, .030, .7, .014)): d = segment(sy, z, (sc, zc), (sc + math.cos(ang) * ln, zc + math.sin(ang) * ln)); s.put('6d7a89', line(d, .0011) * leg * side * .7); s.put('f2f8fa', line(d - .0011, .0007) * leg * side * .6)
    way = np.where(s.right, -1., 1.); t = letters('YU-07'); s.put('3c4756', stamp(t, way * -(-sy - .008) / .046 * 1., (z - .815) / .0100) * th * side * .85) if 0 else s.put('3c4756', stamp(t, -way * (sy - .002) / .050, (z - .800) / .0107) * th * side * .85); s.put('3c4756', stamp(letters('NO STEP', 6, 1.8), -way * (sy + .030) / .034, (z - .232) / .0073) * shn * side * .8)
    tri = drawn([[(0, .9), (.95, -.75), (-.95, -.75)]], fill=True, size=400); s.put('d98a2b', stamp(tri, (sy + .028) / .0095, (z - .705) / .0095) * th * side); s.put('2a2d33', (line((sy + .028), .0016) * (np.abs(z - .7055) < .0032) + (np.hypot(sy + .028, z - .7000) < .0011)) * th * side); s.put('2e7fae', th * side * (sy > .010) * (sy < .040) * line(z - .784, .0034) * .9)
    for c in ((-.045, .775), (.030, .640), (-.030, .590)): r = np.hypot(sy - c[0], z - c[1]); s.put('5b6776', line(r - .0032, .0012) * th * side); s.put('8b98a6', (r < .0024) * th * side)
    # dark mechanics
    s.put('6a7180', dark * (s.edge == 1) * ~rubber * .75); s.put('4b505c', dark * ~rubber * step(.05, .16, tone) * .55); s.times('8a8a96', dark * (1 - step(.4, .8, s.ao)) * .7); s.put('444853', rubber * step(.25, .8, up) * .8); s.put('17181d', rubber * (1 - step(-.3, .2, up)) * .5)
    r = np.hypot(sy + .040, z - .515); s.put('8a919e', s.of('knee_cap_out_l', 'knee_cap_in_l') * line(r - .025, .0014) * .8); r = np.hypot(y - .025, z - .115); s.put('8a919e', s.of('ankle_out_l', 'ankle_in_l') * line(r - .017, .0014) * .8)
    s.put('f0b861', amber * (s.edge == 1) * .8); s.put('8a5216', amber * (1 - step(-.1, .05, tone)) * .5)
    # the sheath: brushed along its length, with its own mark
    D = np.array((.075, .83, -.50)); D /= np.linalg.norm(D); a = (p - np.array((.178, -.165, 1.035))) @ D; s.times('dfe5ea', sw * arm * (fine > .55) * .5); pl = s.of('sheath_plate0', 'sheath_plate1'); s.put('46505e', pl * np.maximum(line(a - .500, .0016) * 0, line(a - .700, .0014) * 0) * .8)
    out = np.cross(D, np.cross((1., 0, 0), D)); out /= np.linalg.norm(out); U = np.cross(D, out); U = U if U[2] > 0 else -U; u = (p - np.array((.178, -.165, 1.035))) @ U + .08 * a * a; face = s.nor @ out > .7; s.put('39434f', stamp(letters('YUNA', 12, 3.0), (a - .762) / .11, (u - .0125) / .0236) * s.of('sheath_plate1') * face); s.put('c8842c', s.of('sheath_plate1') * face * line(u + .0165, .0018) * (a > .53) * (a < .81)); s.put('c8842c', s.of('sheath_tip') * line(a - .872, .0045) * .9); s.put('39434f', s.of('sheath_mouth') * line(a - .046, .0022))
    shine = np.where(rubber, .12, np.where(dark, .45, 1.)); shine = np.where(ink * arm > .3, .3, shine); s.save(OUT + '/metal.png', shine)

def hair():
    h, w = 1024, 1024; f, u = np.mgrid[0:h, 0:w] / 1024.; f = 1 - f; col = np.floor(u * 8); a = (u * 8 - col - .5) / .46; rng = np.random.default_rng(3); im = np.zeros((h, w, 3), np.float32)
    root, mid, tip, light = hx('6e654f'), hx('a09477'), hx('c3b699'), hx('ddd2b4'); mauve = hx('b39a9c'); im[:] = root; k = step(.02, .42, f)[..., None]; im = im * (1 - k) + mid * k; k = step(.45, .95, f)[..., None]; im = im * (1 - k) + tip * k; k = (step(.72, 1., f) * .55)[..., None]; im = im * (1 - k) + mauve * k
    for c in range(8):
        on = col == c; g = f * 1.; band = step(.26, .33, g + .035 * np.sin(a * 5 + c)) * (1 - step(.40, .47, g + .05 * np.sin(a * 7 + c * 2))) * (np.abs(a) < .8); im = np.where((on & (band > 0))[..., None], im * (1 - .55 * band[..., None]) + light * .55 * band[..., None], im)
        for i in range(13):
            c0 = rng.uniform(-.95, .95); bend = rng.uniform(-.25, .25); s0, s1 = sorted(rng.uniform(0, 1.05, 2)); s1 = max(s1, s0 + .35); d = a - (c0 * (1 - .35 * f) + bend * np.sin(f * 3)); wd = rng.uniform(.018, .045); m = (1 - step(wd * .4, wd, np.abs(d))) * step(s0, s0 + .12, f) * (1 - step(s1 - .12, s1, f)) * on; dk = i % 3 != 0; im = im * (1 - (m * (.62 if dk else .45))[..., None]) + (hx('5d5340') if dk else light) * (m * (.62 if dk else .45))[..., None]
        ed = on * step(.70, .98, np.abs(a)); im = im * (1 - .45 * ed[..., None]) + hx('5a503e') * .45 * ed[..., None]
    im[col == 7] = im[col == 7] * .62; cv2.imwrite(OUT + '/hair.png', np.clip(im[..., ::-1] * 255, 0, 255).astype(np.uint8))
if __name__ == '__main__':
    os.makedirs(OUT, exist_ok=True)
    for n, f in (('cloth', cloth), ('metal', metal), ('hair', hair)):
        if len(sys.argv) < 3 or n in sys.argv[2:]: f()
