"""Paints the battle form for the game from the maps game.py saved: metal.png (colour, and in its alpha how shiny) and bumps.png (panel lines, screws, woven fibres).
python -I game_paint.py <folder for the pictures>. Tastes: the colours and amounts below."""
import sys, os, json, math; sys.path.append(os.environ.get('OPENCV_FOLDER', 'D:/ComfyUI-3D/opencv'))
import cv2, numpy as np
D = os.path.dirname(os.path.dirname(os.path.abspath(__file__))).replace('\\', '/'); W = D + '/work/'; OUT = sys.argv[1]; sys.path.insert(0, D + '/build')
sys.argv = sys.argv[:2]; from paint import hx, step, line, noise, stamp, letters
WHITE, GRAY, DARK = 'c3d0d6', '454b57', '262930'      # plates, second layer, mechanics: normal Yuna's own colours (../build)
AMBER, TEAL, LIGHT = 'c8842c', '14848a', '5fd8f5'      # small fittings, the bright muscles (her top), what the lamps spill on their surroundings
VISOR, WORKS = 'c3161a', '7a1a1c'      # her helmet's visor and the works behind its jaw, the only red on her
WEAR, GRIME, CUT = .8, .5, 1.      # chipped edges, dirt, how deep lines are cut
I = json.load(open(W + 'battle_parts.json')); NAMES, KINDS = I['names'], np.array(I['kinds'])
load = lambda n: np.load(f'{W}battle_{n}.npy'); tag = load('tag'); on = tag[..., 3] > .5; n = on.shape[0]; dots = I['dots'] * n      # dots a metre
part = np.round(tag[on][:, 0]).astype(int); edge = np.round(tag[on][:, 1]) == 1; right = tag[on][:, 2] > .5; p = load('at')[on][:, :3]; nor = load('facing')[on][:, :3].astype(np.float32); tint = load('tint')[on][:, :3].astype(np.float32); along = load('along')[on][:, :2]
kind = KINDS[part]; of = lambda *w: np.isin(part, [i for i, q in enumerate(NAMES) if any(q == k or k.endswith('*') and q.startswith(k[:-1]) for k in w)])
a = load('ao').astype(np.float32); al = (a[..., 3] > .5).astype(np.float32); a = cv2.GaussianBlur(a[..., 0] * al, (0, 0), 1.6) / np.maximum(cv2.GaussianBlur(al, (0, 0), 1.6), 1e-3); ao = cv2.resize(a, (n, n))[on]
fine = load('fine').astype(np.float32)[..., :3]; soft = lambda m, r: cv2.GaussianBlur(m, (0, 0), r)
cut, up, mark = fine[..., 0], fine[..., 1], fine[..., 2] * (1 - fine[..., 0]); lamp = fine[..., 0] * fine[..., 2]
x, y, z = np.abs(p[:, 0]), p[:, 1], p[:, 2]; big, mid, small, hair = noise(p, .11, 1), noise(p, .028, 2), noise(p, .0065, 3), noise(p, .0022, 4); run = noise(p * (1, 1, .10), .006, 5); blot = noise(p, .0135, 6)
light = tint.mean(1); painted, soft_, steel, leather = kind == 'paint', kind == 'rubber', kind == 'steel', kind == 'leather'; metal, dark = kind == 'metal', (kind == 'dark') | (kind == 'mark')
white = (painted | metal) & (light > .55); gray = painted & ~white; red = (tint[:, 0] > tint[:, 1] * 2); visor, works = of('x_helm_visor*'), of('x_helm_red*'); gray &= ~(visor | works); helmet = white & of('x_helm*')
c = tint * 1.; shine = np.full(len(p), .3, np.float32)
def put(col, how):
    global c; h = np.clip(how, 0, 1)[:, None]; c = c * (1 - h) + (hx(col) if isinstance(col, str) else col) * h
def times(col, how):
    global c; h = np.clip(how, 0, 1)[:, None]; c = c * (1 - h + hx(col) * h)
# ---- plain colours, each plate a little different from its neighbour
own = np.random.default_rng(4).random(len(NAMES))[part]
put(WHITE, white); put(GRAY, gray); put(DARK, dark & ~red); put('3c4048', metal & ~white); put('1d1f24', soft_ & ~red); put(TEAL, soft_ & red); put('aab2ba', steel); put('17181c', leather); put('30323b', of('wrap*')); put(WHITE, of('pommel')); put(VISOR, visor); put(WORKS, works); put('ef4a3c', visor & edge); amber = of('x_hoop*', 'shin_bolt*', 'back_bolt_l', 'grip_collar', 'pommel_ring'); white &= ~amber; gray &= ~amber; put(AMBER, amber); put('f0b861', amber & edge)
c *= (1 + (own - .5) * np.where(gray, .16, np.where(white, .06, .20)))[:, None]; tone = .16 * nor[:, 2] + .10 * (big - .5); put('dce8ec', white * step(.04, .16, tone) * .45); times('c9d6e2', white * step(.0, -.14, tone) * .7)
shine[:] = np.where(amber, .8, np.where(visor, 1.0, np.where(helmet, .62, np.where(white, .45, np.where(gray, .42, np.where(steel, 1.15, np.where(soft_, .10, np.where(leather, .06, np.where(metal, .60, .50)))))))))
# ---- dirt: settled where plates meet, run down from edges, dust on the feet, soot by the jets
plate = painted | metal; deep = 1 - step(.30, .82, ao); times('8d8a86', plate * deep * GRIME); times('77736e', plate * deep * step(.42, .7, mid) * .7 * GRIME); times('c4beb4', plate * step(.60, .78, run) * step(.45, .62, big) * .55 * GRIME); times('8b7a66', (z < .30) * step(.30, .02, z) * step(.25, .62, mid * .6 + small * .4) * .85 * GRIME); times('dcd8d0', white * step(.52, .74, mid) * .6); times('55504c', of('x_jet*') * .5)
shine *= 1 - .45 * np.clip(deep + step(.60, .78, run) * .4, 0, 1)
# ---- wear: corners rubbed bright, paint knocked off in chips down to steel, most on the sword side, knuckles, knees and feet
busy = .30 + .35 * (right & (x > .10)) + .30 * (z < .22) + .30 * of('x_handplate*', 'x_finger*', 'kneecap*', 'x_poleyn*', 'x_couter*', 'x_vee*', 'x_vambrace*', 'x_helm_brow'); 
E_ = np.zeros((n, n), np.float32); E_[on] = edge; rim = soft(E_, dots * .0011)[on]; put('eef6f8', white * edge * .6); put('7d8796', gray * edge * .6); put('5e646f', (dark | metal & ~white) * edge * .65)
flake = small * .62 + hair * .20 + mid * .18; worn = rim * (.55 + .6 * busy); chip = step(.60, .64, flake + worn * .20) * step(.06, .22, rim) * plate * WEAR; lip = step(.56, .60, flake + worn * .20) * step(.04, .18, rim) * plate * WEAR; put('5b6068', lip * .55); put('8f979f', chip * .95); shine = np.where(chip > .5, .95, shine)
rng = np.random.default_rng(8); scratch = np.zeros(len(p), np.float32)      # cuts from fights: long thin scores across the outside of plates
for k in range(46):
    o = p[rng.integers(len(p))]; d = rng.normal(size=3); d /= np.linalg.norm(d); w = np.cross(d, rng.normal(size=3)); w /= np.linalg.norm(w); q = p - o; t = q @ d; L = rng.uniform(.012, .045); scratch = np.maximum(scratch, line(q @ w, .0007) * (np.abs(t) < L) * (np.linalg.norm(q, axis=1) < L) * (1 - (np.abs(t) / L) ** 4))
put('4c5159', scratch * plate * .75); shine = np.where((scratch > .5) & plate, .9, shine)
# ---- stencils
s_ = np.where(right, -1., 1.); front = nor[:, 1] < -.35; put('39434f', stamp(letters('YU-07'), (p[:, 0] + .062) / .165, (z - 1.262) / .0354) * of('x_breast*') * right * front * white * .9); put('39434f', stamp(letters('XX', 13, 2.6), (p[:, 0] - .062) / .210, (z - 1.262) / .0450) * of('x_breast*') * ~right * front * white * .92)
# ---- woven muscle: two ways of threads over and under, shining along the top
u, v = along[:, 0], along[:, 1]; woven = soft_ & ~of('waist', 'x_neck_sleeve', 'x_torso', 'groin*', 'x_palm*') & (np.abs(u) + np.abs(v) > 0); aa, bb = (u + v * .55) * .5, (u - v * .55) * .5; fa, fb = np.abs((aa % 1) - .5) * 2, np.abs((bb % 1) - .5) * 2; over = ((np.floor(aa) + np.floor(bb)) % 2) == 0; thread = np.where(over, 1 - fa ** 2.2, 1 - fb ** 2.2); cable = .5 + .5 * np.cos(u * 2 * math.pi / 6)
weave = np.where(woven, thread * .75 + cable * .25, 0); times('4a4a50', woven * (1 - step(.10, .55, weave))); put(np.array(hx('4a4f59')), woven * ~red * step(.62, .95, weave) * .75); put('45c8c6', woven * red * step(.62, .95, weave) * .70); shine = np.where(woven, .06 + .28 * step(.5, .95, weave), shine)
panel = of('x_neck_sleeve', 'x_torso', 'waist'); hexes = np.maximum(np.abs(np.sin(z * 700)), 0); put('30343c', panel * step(.35, .9, nor[:, 2] * .5 + hexes * .35) * .6)
# ---- cut lines and screws: dark inside, a lit lip outside, red light spilling from the lamps
g = lambda m: m[on]; cw = np.clip(soft(cut, .75) * 1.5, 0, 1); times('5c6067', g(np.clip(soft(cut, dots * .0016) * 1.6 - cw, 0, 1)) * .55); put('14161a', g(cw) * .93); lipc = np.clip(np.roll(cw, 2, 0) - cw, 0, 1); put('eef6f8', g(lipc) * white * .5); ring = np.clip(soft(up, 1.6) * 2 - up * 2, 0, 1); times('565a60', g(ring) * .8); put('8a929b', g(np.clip(soft(up, .7) * 1.2, 0, 1)) * .9); put(AMBER, g(np.clip(soft(mark, .7) * 1.4, 0, 1)) * step(.70, .58, small * .7 + mid * .3) * .95)
spill = np.clip(soft(lamp, dots * .0045) * 3.0 + soft(lamp, dots * .012) * 2.6, 0, 1); put(LIGHT, g(spill) * (1 - g(cw)) * .55); shine = np.where(g(cw) > .5, .05, shine); shine = np.where(g(up) > .5, .8, shine)
# ---- heights in millimetres, turned into slopes
H = np.zeros((n, n), np.float32); base = weave * .55 + (hair - .5) * .10 * plate + (small - .5) * .10 * plate - (chip * .10 + scratch * .22) * plate + (hair - .5) * .16 * leather; H[on] = base; M = soft(on.astype(np.float32), .8)
H = H - np.clip(soft(cut, .9) * 1.35, 0, 1) * 1.0 * CUT + np.clip(soft(up, .9) * 1.3, 0, 1) * .8; per = dots / 1000
gx, gy = cv2.Sobel(H, cv2.CV_32F, 1, 0, scale=1 / 8) * per, cv2.Sobel(H, cv2.CV_32F, 0, 1, scale=1 / 8) * per; inner = cv2.erode(on.astype(np.uint8), np.ones((3, 3), np.uint8)) > 0; gx *= inner; gy *= inner      # rows grow with v
N = np.stack([-gx, -gy, np.ones_like(gx)], -1); N /= np.linalg.norm(N, axis=2, keepdims=True)
def spread(im, times_=6):      # carry colours past the edges, so nothing shows at the seams
    have, mask = im.copy(), on.astype(np.float32); k = np.ones((3, 3), np.float32)
    for _ in range(times_): b, w = cv2.filter2D(have * mask[..., None], -1, k), cv2.filter2D(mask, -1, k); new = (mask == 0) & (w > 0); have[new] = b[new] / w[new][:, None]; mask[new] = 1
    have[mask == 0] = im[on].mean(0); return have[::-1]
im = np.zeros((n, n, 4), np.float32); im[on, :3] = np.clip(c, 0, 1)[:, ::-1]; im[on, 3] = np.clip(shine / 1.2, 0, 1); cv2.imwrite(OUT + '/metal.png', (spread(im) * 255).astype(np.uint8)); cv2.imwrite(OUT + '/bumps.png', np.clip(spread(N[..., ::-1] * .5 + .5) * 255 + .5, 0, 255).astype(np.uint8)); print('LOOK painted', n, 'dots a mm', round(per, 2))
