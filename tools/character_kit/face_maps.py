"""Makes the two pictures every built face shares (all plain faces have the same layout):
art/face_form.png   what an artist would paint in: R soft shade, G flush, B ink lines, A highlights
art/face_light.png  when each spot falls into shade as a light moves around the head from the character's left:
                               0 at once, 1 never. Mirrored for the other side, so one picture is enough.
python face_maps.py <body.glb of any character from the kit>, or nothing after it to paint only the features"""
import sys, os, json, struct
from concurrent.futures import ThreadPoolExecutor
sys.path += [os.environ.get('OPENCV_FOLDER', 'D:/ComfyUI-3D/opencv')]
import cv2, numpy as np
OUT = os.path.dirname(os.path.abspath(__file__)) + '/../../art/'; N = 1024
MAN = 'man' in sys.argv      # python face_maps.py <characters/name/body.glb> man: pictures of his own, in his own folder, with bones instead of blushes
if MAN: OUT = os.path.dirname(os.path.abspath(sys.argv[1])) + '/'
# ---- taste
RELIEF = dict(nose=.0050, brow=.0022, cheek=.0020, lips=.0016, chin=.0012)     # metres added to the shape, for its shadows only
if 'man' in sys.argv: RELIEF.update(nose=0, brow=0, cheek=0, lips=0, chin=0)      # a man's face is a few plain slopes; the shape alone does it
LIGHT_HEIGHT = 32      # degrees above the horizon

ease = lambda a, b, v: (lambda t: t * t * (3 - 2 * t))(np.clip((v - a) / (b - a), 0, 1))

def read(path):
    d = open(path, 'rb').read(); n = struct.unpack('<I', d[12:16])[0]; j = json.loads(d[20:20 + n]); blob = d[28 + n:]
    def get(i):
        a = j['accessors'][i]; v = j['bufferViews'][a['bufferView']]; t = {5123: '<u2', 5125: '<u4', 5126: '<f4'}[a['componentType']]; w = {'SCALAR': 1, 'VEC2': 2, 'VEC3': 3}[a['type']]
        return np.frombuffer(blob, t, a['count'] * w, v.get('byteOffset', 0) + a.get('byteOffset', 0)).reshape(-1, w)
    for m in j['meshes']:
        for p in m['primitives']:
            if j['materials'][p['material']]['name'] == 'Face_skin': return get(p['attributes']['POSITION']).astype(float), get(p['attributes']['TEXCOORD_0']).astype(float), get(p['indices']).reshape(-1, 3).astype(int)
    sys.exit('no built face in ' + path)

def fill(shape, at, values, tris, nearest=None):
    """Spreads corner values over triangles. With `nearest`, the triangle with the largest such value wins."""
    out = np.full((*shape, values.shape[1]), np.nan); top = np.full(shape, -9.)
    for t in tris:
        p = at[t]; x0, y0 = np.maximum(np.floor(p.min(0)).astype(int), 0); x1, y1 = np.minimum(np.ceil(p.max(0)).astype(int) + 1, (shape[1], shape[0]))
        a, b, c = p; det = (b[1] - c[1]) * (a[0] - c[0]) + (c[0] - b[0]) * (a[1] - c[1])
        if abs(det) < 1e-9 or x1 <= x0 or y1 <= y0: continue
        yy, xx = np.mgrid[y0:y1, x0:x1]; u = ((b[1] - c[1]) * (xx - c[0]) + (c[0] - b[0]) * (yy - c[1])) / det; v = ((c[1] - a[1]) * (xx - c[0]) + (a[0] - c[0]) * (yy - c[1])) / det
        s = (u > -.02) & (v > -.02) & (u + v < 1.02); w = np.stack([u, v, 1 - u - v], -1) @ values[t]
        if nearest is not None: s &= w[..., nearest] > top[y0:y1, x0:x1]; top[y0:y1, x0:x1][s] = w[..., nearest][s]
        out[y0:y1, x0:x1][s] = w[s]
    return out

def make_light(path):
    P, UV, T = read(path); place = fill((N, N), UV * N, P, T)
    def where(u, v): return place[int(v), int(u)]
    eye, tip, lip = where(278, 555), where(512, 685), where(512, 760); chin_y = P[np.abs(P[:, 0]) < .008][:, 1].min()
    print('eye', eye, 'nose', tip, 'mouth', lip, 'chin', chin_y)
    # ---- the face seen from the front, as heights
    S = 512; span = .19; mid = np.array((0, (eye[1] + chin_y) / 2 + .012)); px = lambda q: np.stack([(q[:, 0] - mid[0]) / span * S + S / 2, S / 2 - (q[:, 1] - mid[1]) / span * S], -1)
    front = P[:, 2] > -.02; tri = T[front[T].all(1)]; H = fill((S, S), px(P), P[:, 2:3], tri, 0)[..., 0]; hole = np.isnan(H)
    y, x = np.mgrid[:S, :S]; x = (x - S / 2) / S * span; y = mid[1] - (y - S / 2) / S * span; ax = np.abs(x)
    H8 = np.where(hole, np.nanmin(H), H); known = (~hole).astype(float)
    for k in (4, 8, 16, 32): b = cv2.GaussianBlur(H8 * known, (0, 0), k) / np.maximum(cv2.GaussianBlur(known, (0, 0), k), 1e-3); near = cv2.GaussianBlur(known, (0, 0), k) > .08; fix = (known == 0) & near & (ax < .075); H8 = np.where(fix, b, H8); known = np.where(fix, 1., known)       # eyes
    H8 = cv2.GaussianBlur(H8, (0, 0), 3.4); g = lambda a, b: np.exp(-(a ** 2) - (b ** 2))
    along = np.clip((eye[1] + .012 - y) / (eye[1] + .012 - tip[1]), 0, 1); bridge = np.exp(-(x / (.0045 + .0035 * along)) ** 2) * ease(eye[1] + .022, eye[1] + .004, y) * ease(tip[1] - .006, tip[1] - .001, y) * (.45 + .55 * along)
    H8 += RELIEF['nose'] * bridge + RELIEF['brow'] * g((ax - .030) / .022, (y - eye[1] - .024) / .008) - RELIEF['brow'] * g((ax - .017) / .007, (y - eye[1] - .006) / .009)
    H8 += RELIEF['cheek'] * g((ax - .043) / .016, (y - (eye[1] * .55 + tip[1] * .45)) / .012) - RELIEF['cheek'] * .8 * g((ax - .040) / .013, (y - lip[1] - .001) / .013)
    H8 += RELIEF['lips'] * (g(x / .012, (y - lip[1] + .0085) / .0035) + .6 * g(x / .012, (y - lip[1] - .001) / .003) - .9 * g(x / .010, (y - lip[1] + .0155) / .0035)) + RELIEF['chin'] * g(x / .012, (y - chin_y - .009) / .007)
    # ---- walk a light around it and count how long each spot stays lit
    step = span / S; dy, dx = np.gradient(H8, step); nrm = np.stack([-dx, dy, np.ones_like(dx)], -1); nrm /= np.linalg.norm(nrm, axis=2, keepdims=True); up = np.radians(LIGHT_HEIGHT); ANGLES = np.arange(2, 180, 4)
    def lit_from(angle):
        a = np.radians(angle); L = np.array((np.sin(a) * np.cos(up), np.sin(up), np.cos(a) * np.cos(up))); lit = np.clip((nrm @ L - .02) / .10, 0, 1)
        flat = np.hypot(L[0], L[1]); clear = np.ones((S, S))
        for far in np.arange(2, 60, 2.):
            M = np.float32([[1, 0, L[0] / flat * far], [0, 1, -L[1] / flat * far]]); there = cv2.warpAffine(H8, M, (S, S), flags=cv2.INTER_LINEAR | cv2.WARP_INVERSE_MAP, borderValue=-1)
            clear = np.minimum(clear, np.clip(1 - (there - H8 - far * step * L[2] / flat) / .0010, 0, 1))
        return lit * clear
    with ThreadPoolExecutor(4) as pool: stay = sum(pool.map(lit_from, ANGLES))
    stay = cv2.GaussianBlur((stay / len(ANGLES)).astype(np.float32), (0, 0), 2.)
    # back onto the face's own layout; ears, crown and jaw sides, which face away from the front, follow a simple round head
    seen = ~np.isnan(place[..., 0]); Q = np.nan_to_num(place); at = px(Q.reshape(-1, 3)).astype(np.float32).reshape(N, N, 2); mapped = cv2.remap(stay, at[..., 0], at[..., 1], cv2.INTER_LINEAR, borderMode=cv2.BORDER_REPLICATE)
    turn = np.arctan2(Q[..., 0], Q[..., 2] - (tip[2] - .085)); ball = np.clip((np.pi / 2 + turn) / np.pi, 0, 1); side = ease(np.radians(48), np.radians(72), np.abs(turn)); light = mapped * (1 - side) + ball * side
    def bleed(im, ok):      # colors run past the edges, so seams never show
        ok = ok.astype(np.float32); im = im.astype(np.float32)
        for _ in range(12): k = cv2.blur(ok, (5, 5)); b = cv2.blur(im * ok, (5, 5)) / np.maximum(k, 1e-6); im = np.where(ok > 0, im, b); ok = np.where((ok > 0) | (k > 0), 1, 0).astype(np.float32)
        return im
    cv2.imwrite(OUT + 'face_light.png', (cv2.GaussianBlur(bleed(light, seen), (0, 0), 4.0) * 255).round().astype('uint8'))

if len(sys.argv) > 1: make_light(sys.argv[1])

# ---- the painted features, in the picture's own pixels, drawn on one half and mirrored
Y, X = np.mgrid[:N, :N].astype(float); X = np.abs(X - 511.5); blob = lambda cx, cy, rx, ry, p=1.: np.exp(-(((X - cx) / rx) ** 2 + ((Y - cy) / ry) ** 2) ** p)
def stroke(points, widths, soft=1.1):
    """A pen line through points (x from the middle, y), swelling and tapering."""
    p = np.array(points, float); w = np.array(widths, float); t = np.linspace(0, 1, len(p)); u = np.linspace(0, 1, 160); deg = min(3, len(p) - 1); cx, cy = np.polyfit(t, p[:, 0], deg), np.polyfit(t, p[:, 1], deg); out = np.zeros((N, N))
    box = (slice(max(int(p[:, 1].min()) - 20, 0), int(p[:, 1].max()) + 20), slice(None)); XX, YY = X[box], Y[box]
    for a, b, c in zip(np.polyval(cx, u), np.polyval(cy, u), np.interp(u, t, w)): out[box] = np.maximum(out[box], np.clip((c - np.hypot(XX - a, YY - b)) / soft + .5, 0, 1) * min(1, c / .8))
    return out
shade = .55 * blob(98, 512, 34, 26) + .42 * blob(62, 575, 20, 62) + .55 * blob(0, 716, 26, 9) + .60 * blob(0, 818, 32, 9) + .22 * blob(18, 690, 9, 14)      # inner sockets, sides of the nose, under it, under the lip
shade += .30 * blob(165, 500, 78, 16) + .34 * ease(330, 480, X + np.maximum(Y - 700, 0) * .35) * ease(300, 420, Y) + .30 * ease(880, 985, Y) + .18 * blob(76, 775, 10, 12)    # lids, side planes, jaw, corners of the mouth
flush = .42 * blob(215, 668, 88, 46) + .50 * blob(0, 690, 34, 20) + .30 * blob(165, 503, 70, 16) + .22 * blob(0, 930, 90, 40)
low = np.clip((1 - (X / 52) ** 2 - ((Y - 777) / 24) ** 2) * 2.2, 0, 1) * (Y >= 775); high = np.clip((1 - (X / 62) ** 2 - ((Y - 777) / (15 - 4 * np.exp(-(X / 9) ** 2))) ** 2) * 2.2, 0, 1) * (Y < 775); flush += .85 * cv2.GaussianBlur(low + high, (0, 0), 3); shade += .30 * cv2.GaussianBlur(high, (0, 0), 2)
ear = (Y < 156) & (X > 270); shade[ear] *= 0; flush[ear] = .35
line = np.maximum.reduce([stroke([(0, 773), (22, 772), (46, 773.5), (68, 773)], [2.2, 2.6, 3.0, 1.8]), .9 * stroke([(64, 773.5), (72, 771)], [3.4, 1.]),       # mouth
    .75 * stroke([(103, 520), (135, 498), (178, 492), (232, 517)], [.8, 2.0, 2.6, .8]),       # fold of the eyelid
    .70 * stroke([(3, 706), (10, 708), (18, 703)], [1.2, 2.8, .8]), .30 * stroke([(0, 706), (4, 706.5)], [.7, .8])])      # nose
shine = .85 * blob(0, 676, 7, 9, 2) + .60 * blob(0, 789, 15, 4.5, 2) + .28 * blob(0, 600, 6, 60) + .30 * blob(196, 628, 34, 9)
# the light parts sit a little to one side, as if a window were there: exact mirror images look lifeless
if MAN:
    flush = .10 * cv2.GaussianBlur(low, (0, 0), 3) + ear * .25
    shade = .22 * blob(92, 516, 30, 20) + .22 * blob(0, 812, 26, 6) + .20 * blob(165, 503, 84, 12)      # hardly anything: the inner corner of the eye, under the lip, under the brow
    line = np.maximum.reduce([stroke([(0, 774), (30, 773.5), (58, 774.5), (80, 776)], [2.8, 2.8, 2.6, 1.2]), .85 * stroke([(103, 518), (138, 500), (185, 494), (240, 514)], [1.0, 2.6, 2.8, .9]), .16 * stroke([(105, 600), (135, 612), (172, 616)], [.7, 1.7, .5]),
        .75 * stroke([(5, 708), (14, 710), (24, 702)], [1.0, 2.8, .8])])
    one = np.mgrid[:N, :N][1] - 511.5; X = np.abs(one - 0); side = stroke([(13, 655), (19, 680), (23, 700)], [.6, 2.0, 1.4]) * (one > 0); line = np.maximum(line, .7 * side)      # one short line down the side of the nose
    shine = .30 * blob(0, 676, 7, 9, 2) + .30 * blob(0, 600, 6, 60)
form = np.dstack([np.clip(v, 0, 1) for v in (line, flush, shade, np.roll(shine, -4, 1))]); cv2.imwrite(OUT + 'face_form.png', (form * 255).round().astype('uint8'))
