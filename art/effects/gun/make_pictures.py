"""Draws every picture the shots of Jericho's gun are made of, into effects/gun/pictures/. Nothing is downloaded or photographed.
Run: blender -b --factory-startup -P make_pictures.py            (everything, about 20 seconds)
     blender -b --factory-startup -P make_pictures.py -- star arcs   (only those)
Sheets hold 4 x 4 pictures: a puff or flame living its whole life, or 16 different versions of one thing.
Style: a few clear painted tones with crisp edges, never soft gray smoke. Colors from dark to bright are in RAMPS."""
import bpy, os, sys
import numpy as np
HERE = os.path.dirname(os.path.abspath(__file__)); OUT = os.path.join(HERE, '..', '..', '..', 'effects', 'gun', 'pictures'); os.makedirs(OUT, exist_ok=True)
ONLY = sys.argv[sys.argv.index('--') + 1:] if '--' in sys.argv else []

# --- Taste: colors from dark to bright -----------------------------------------------------------------------
RAMPS = {
    'fire':   [(0, (.30, .17, .15)), (.22, (.42, .11, .07)), (.40, (.66, .09, .03)), (.60, (.98, .33, .04)), (.80, (1, .68, .16)), (1, (1, .95, .72))],
    'smoke':  [(0, (.27, .25, .27)), (.5, (.43, .40, .41)), (1, (.66, .61, .58))],
    'stone':  [(0, (.21, .16, .13)), (.5, (.45, .37, .30)), (1, (.76, .67, .55))],
    'dust':   [(0, (.66, .59, .51)), (.5, (.79, .72, .62)), (1, (.93, .88, .78))],
    'frost':  [(0, (.50, .67, .80)), (.5, (.76, .88, .95)), (1, (.98, 1, 1))],
    'crystal': [(0, (.24, .42, .62)), (.5, (.58, .78, .92)), (1, (.95, .99, 1))],
    'wind':   [(0, (.52, .68, .66)), (.5, (.80, .90, .87)), (1, (1, 1, .97))],
    'poison': [(0, (.20, .30, .08)), (.35, (.33, .45, .10)), (.7, (.56, .68, .17)), (1, (.86, .92, .42))],
    'dark':   [(0, (.012, .006, .022)), (.55, (.05, .02, .09)), (.8, (.25, .06, .42)), (1, (.72, .30, .95))],
}

def smooth(a, b, x): t = np.clip((x - a) / (b - a), 0, 1); return t * t * (3 - 2 * t)
def grid(n): c = (np.arange(n) + .5) / n * 2 - 1; return np.meshgrid(c, -c)          # y points up
def ramp(name, v): stops = RAMPS[name]; return np.stack([np.interp(v, [s[0] for s in stops], [s[1][k] for s in stops]) for k in range(3)], -1)
def cells(v, tones=4, soft=.10):
    """Gathers a smooth shade into a few tones with short passages between them, as painted."""
    w = np.clip(v, 0, 1) * tones; f = np.floor(w); return np.clip((f + smooth(.5 - soft * 2, .5 + soft * 2, w - f)) / tones, 0, 1)
def noise(n, scale, seed, octaves=4):
    rng = np.random.default_rng(seed); f = np.fft.fftfreq(n) * n; r = np.hypot(*np.meshgrid(f, f)); out = np.zeros((n, n))
    for k in range(octaves):
        c = scale * 2 ** k; out += np.fft.ifft2(np.fft.fft2(rng.normal(0, 1, (n, n))) * np.exp(-((r - c) / (c * .5)) ** 2)).real * (n / c) * .6 ** k
    out = (out - out.mean()) / out.std(); return .5 + .5 * np.tanh(out * .8)          # about even between 0 and 1, and it tiles
def save(name, rgb, a):
    rgb = np.broadcast_to(np.asarray(rgb, float), a.shape + (3,)); h, w = a.shape
    img = bpy.data.images.new(name, w, h, alpha=True); img.alpha_mode = 'CHANNEL_PACKED'
    img.pixels.foreach_set(np.concatenate([np.clip(rgb, 0, 1), np.clip(a, 0, 1)[..., None]], -1)[::-1].astype(np.float32).ravel())
    img.filepath_raw = os.path.join(OUT, name + '.png'); img.file_format = 'PNG'; img.save(); print('made', name, flush=True)
def sheet(name, draw, n=256, many=4):
    rgb = np.zeros((n * many, n * many, 3)); a = np.zeros((n * many, n * many))
    for i in range(many * many):
        c, q = draw(i, n); r, k = divmod(i, many); s = np.s_[r * n:(r + 1) * n, k * n:(k + 1) * n]; x, y = grid(n)
        q = q * (1 - smooth(.90, .985, np.maximum(np.abs(x), np.abs(y))))             # never cut off by the edge of its square
        rgb[s] = c; a[s] = q
    save(name, rgb, a)
def wanted(name): return not ONLY or name in ONLY

# --- Puffs that live and die --------------------------------------------------------------------------------
def puff(look, hot, seed, wispy=1.):
    """A cloud of round lobes that swells, then is eaten away by holes. `hot` ones glow from within and cool into soot."""
    rng = np.random.default_rng(seed); L = 13; turn = rng.uniform(0, 6.283, L); out_ = rng.uniform(.25, 1, L) ** .7; big = rng.uniform(.62, 1.15, L); out_[0] = 0; big[0] = 1.3
    eat, fine, bend_x, bend_y = noise(512, 4, seed + 1, 3), noise(512, 9, seed + 2, 2), noise(512, 4, seed + 3, 1), noise(512, 4, seed + 4, 1); lean = rng.uniform(-.4, .4)
    def draw(i, n):
        t = i / 15; x, y = grid(n); grow = 1 - (1 - t) ** 2.6; warp = .13
        j = (np.arange(n) + int(t * 60)) % 512; ex, fx = eat[np.ix_(j, np.arange(n))], fine[np.ix_(j, np.arange(n))]
        bx, by = bend_x[np.ix_(j, np.arange(n))], bend_y[np.ix_(j, np.arange(n))]; x = x + (bx - .5) * warp; y = y + (by - .5) * warp; high = np.full((n, n), -1.)
        for k in range(L):
            reach = .10 + .50 * grow; a = turn[k] + lean * t; r = big[k] * (.22 + .20 * grow) * (1 if not hot else 1 - .15 * t)
            d2 = (x - np.cos(a) * out_[k] * reach) ** 2 + (y - np.sin(a) * out_[k] * reach - .05 * t) ** 2; high = np.maximum(high, np.where(d2 < r * r, np.sqrt(np.maximum(r * r - d2, 0)) + .12 * (1 - out_[k]), -1))
        inside = high > 0; h = np.maximum(high, 0); gy, gx = np.gradient(h, 2 / n); gy = -gy; nz = 1 / np.sqrt(1 + gx * gx + gy * gy)
        light = np.clip((.42 * gx - .75 * gy) * nz + .55 * nz, -1, 1); light = np.clip(.5 + .62 * (light - .25), 0, 1)
        gone = .97 * np.clip((t - .12) / .9, 0, 1) ** .85 * wispy; body = (.62 * ex + .38 * fx); torn = .035 if look == 'dark' else .09 if hot else .20 if look == 'dust' else .15; a = smooth(gone - torn, gone + torn, body + .10 * h) if t > .1 else np.ones((n, n))
        a = a * smooth(0, .07 if hot else .26 if look == 'dust' else .13, h) * inside * (1 - .5 * smooth(.5, 1, t) if hot else 1 - .8 * smooth(.25, 1, t))     # smoke thins out, it does not break into crumbs
        if hot:
            heat = 1.18 - 1.25 * t ** .75 + .75 * (h - .22) - .35 * (fx - .5) - .10 * (1 - light); heat += .22 * (body < gone + .09) * (t < .7) * (t > .15)   # the torn edges still glow
            shade = cells(np.clip(heat, 0, 1), 6)
        else: shade = cells(np.clip(.08 + .92 * light, 0, 1), 4)
        if look == 'dark': rim = smooth(.10, .015, h) * .8 + smooth(gone + .10, gone + .02, body) * .8 * (t > .1); shade = np.clip(cells(light, 3) * .55 + rim, 0, 1)
        return ramp(look, shade), a
    return draw
for look, hot, seed in (('fire', 1, 3), ('smoke', 0, 11), ('dust', 0, 22), ('frost', 0, 31), ('wind', 0, 43), ('poison', 0, 52), ('dark', 0, 64)):
    if wanted('puff_' + look): sheet('puff_' + look, puff(look, hot, seed, 1.12 if look in ('frost', 'wind') else 1.))

def flame(look, seed):
    """A lick of flame that leaps up, splits and tears off at the top."""
    A = noise(512, 4, seed); B = noise(512, 8, seed + 1)
    def draw(i, n):
        t = i / 15; x, y = grid(n); up = (y + .85) / 1.7; roll = (np.arange(n) + int(t * 300)) % 512; w1, w2 = A[np.ix_(roll, np.arange(n) + 40)], B[np.ix_((roll * 1 + 90) % 512, np.arange(n))]
        x = x + (w1 - .5) * .75 * np.clip(up, 0, 1) ** 1.1 + .06 * np.sin(t * 6.28); x = x * .72; tall = .72 + .38 * np.sin(np.pi * min(t * 1.6 + .1, 1)) ; v = up / tall
        wide = .42 * np.sqrt(np.clip(v * 5, 0, 1)) * np.clip(1 - v, 0, 1) ** .72 * (1 - .55 * t); body = wide - np.abs(x) + (w2 - .55) * .22 * np.clip(v * 1.6, 0, 1); body = np.where((v < 0) | (v > 1.05), -1, body) - .30 * smooth(.45, 1, t) * (1.35 - w2)
        a = smooth(0, .022, body)
        if look == 'dark': shade = np.clip(.15 + smooth(.09, .015, body) * .85, 0, 1)
        else: shade = cells(np.clip(.44 + body * 2.7 - .22 * v - .22 * t, 0, 1), 6)
        return ramp(look, shade), a
    return draw
for look, seed in (('fire', 5), ('dark', 9)):
    if wanted('flame_' + look): sheet('flame_' + look, flame(look, seed))

# --- Sixteen of a kind -------------------------------------------------------------------------------------
def line(x, y, pts, wide):
    """Nearness to a crooked line whose width changes along it."""
    best = np.full(x.shape, -9.)
    for (ax, ay, aw), (bx, by, bw) in zip(pts[:-1], pts[1:]):
        dx, dy = bx - ax, by - ay; u = np.clip(((x - ax) * dx + (y - ay) * dy) / (dx * dx + dy * dy + 1e-9), 0, 1); w = (aw + (bw - aw) * u) * wide
        best = np.maximum(best, 1 - np.hypot(x - ax - dx * u, y - ay - dy * u) / np.maximum(w, 1e-4))
    return best
def crooked(rng, a, b, rough, depth=5, thick=(1, .3)):
    p = [np.array(a, float), np.array(b, float)]
    for _ in range(depth):
        q = [p[0]]
        for s, e in zip(p[:-1], p[1:]): d = e - s; q += [(s + e) / 2 + np.array([-d[1], d[0]]) * rng.uniform(-rough, rough), e]
        p = q
    return [(*v, thick[0] + (thick[1] - thick[0]) * i / (len(p) - 1)) for i, v in enumerate(p)]
def arc(i, n):
    rng = np.random.default_rng(100 + i); x, y = grid(n); main = crooked(rng, (rng.uniform(-.15, .15), -.86), (rng.uniform(-.35, .35), .84), .30, 5, (1, .25)); near = line(x, y, main, .022); far = line(x, y, main, .15)
    for _ in range(3):
        s = main[rng.integers(5, 26)]; e = (s[0] + rng.uniform(.25, .6) * rng.choice((-1, 1)), s[1] + rng.uniform(.1, .5)); b = crooked(rng, s[:2], e, .32, 4, (.7, .1)); near = np.maximum(near, line(x, y, b, .018)); far = np.maximum(far, line(x, y, b, .08) - .2)
    core = smooth(0, .5, near); halo = np.clip(far, 0, 1) ** 2.4 * .42; return np.stack([.55 + .45 * core, .60 + .40 * core, np.ones_like(core)], -1), np.clip(core + halo, 0, 1)
if wanted('arcs'): sheet('arcs', arc)

def slash(i, n):
    """A cut of wind: a crescent of a few brushed threads, thick in front and torn behind."""
    rng = np.random.default_rng(200 + i); x, y = grid(n); r = np.hypot(x, y + .25); at = np.arctan2(x, y + .25); wide = rng.uniform(.9, 1.35); u = (at / wide + 1) / 2; a = np.zeros((n, n))
    for k in range(6):
        rad = .98 - .065 * k - rng.uniform(0, .02); lo, hi = rng.uniform(0, .22), rng.uniform(.72, 1); v = np.clip((u - lo) / (hi - lo), 0, 1); th = (.060 if k == 0 else rng.uniform(.010, .028)) * np.sin(np.pi * v ** 1.5) ** 1.1
        a = np.maximum(a, smooth(1, .6, np.abs(r - rad + .05 * (v - .5) ** 2) / np.maximum(th, 1e-4)) * (th > .001) * (1 - .11 * k))
    return np.ones((n, n, 3)), a
if wanted('slash'): sheet('slash', slash)

def chip(tones, long):
    def draw(i, n):
        rng = np.random.default_rng(300 + i); x, y = grid(n); k = rng.integers(5, 8); a = np.sort(rng.uniform(0, 6.283, k) * .25 + np.arange(k) / k * 6.283 * .9); p = np.stack([np.cos(a) * rng.uniform(.45, .8, k) / long, np.sin(a) * rng.uniform(.6, .88, k)], 1); c = np.array([rng.uniform(-.12, .12), rng.uniform(-.15, .15)])
        rgb = np.zeros((n, n, 3)); al = np.zeros((n, n))
        for q in range(k):
            A, B, C = c, p[q], p[(q + 1) % k]; den = (B[1] - C[1]) * (A[0] - C[0]) + (C[0] - B[0]) * (A[1] - C[1]); l1 = ((B[1] - C[1]) * (x - C[0]) + (C[0] - B[0]) * (y - C[1])) / den; l2 = ((C[1] - A[1]) * (x - C[0]) + (A[0] - C[0]) * (y - C[1])) / den
            inn = np.minimum(np.minimum(l1, l2) + .012, 1.0 - l1 - l2 + .012 if False else 1 - l1 - l2 + .012); m = inn > 0; mid = (B + C) / 2 - c; v = np.clip(.5 + .5 * (mid[1] * .9 - mid[0] * .45) / np.hypot(*mid) + rng.uniform(-.12, .12), 0, 1); rgb[m] = ramp(tones, v); al = np.maximum(al, smooth(0, .03, l1 + .012) * m)
        return rgb, np.maximum(al, (rgb.sum(-1) > 0) * 1.)
    return draw
if wanted('chips_rock'): sheet('chips_rock', chip('stone', 1.1), 128)
if wanted('chips_ice'): sheet('chips_ice', chip('crystal', 2.4), 128)

def drop(i, n):
    """The first 8 are flying gobs of slime, the rest bubbles from swelling to bursting."""
    rng = np.random.default_rng(400 + i); x, y = grid(n)
    if i < 8:
        h = np.full((n, n), -1.)
        for k in range(5): r = .42 * .72 ** k; cx, cy = rng.uniform(-.1, .1) * k, .35 - k * .27; h = np.maximum(h, np.sqrt(np.maximum(r * r - (x - cx) ** 2 - ((y - cy) * .8) ** 2, 0)) - (k > 0) * .0)
        gy, gx = np.gradient(h, 2 / n); gy = -gy; nz = 1 / np.sqrt(1 + gx ** 2 + gy ** 2); l = np.clip(.5 - .5 * (gx * .5 * nz * -1 + gy * .8 * nz) , 0, 1); l = 1 - l; spot = smooth(.16, .10, np.hypot(x + .13, y - .50)); return ramp('poison', np.clip(cells(l, 4) * .85 + spot, 0, 1)), smooth(.0, .05, h)
    t = (i - 8) / 7; r = .30 + .5 * min(t * 1.4, 1); d = np.hypot(x, y); at = np.arctan2(y, x); film = smooth(r, r - .02, d) * (.42 + .3 * smooth(r - .3, r, d)); rim = smooth(.05, .03, np.abs(d - r + .03)); spot = smooth(.13, .09, np.hypot(x + r * .4, y - r * .45)); a = np.clip(film + rim + spot, 0, 1)
    if t > .7: a = rim * (np.sin(at * 9 + i) > (t - .7) * 4 - .5) * (1 - (t - .7) * 1.5)
    return ramp('poison', np.clip(.35 + .3 * rim + spot + .25 * (y > 0) * rim, 0, 1)), a
if wanted('drops'): sheet('drops', drop, 128)

# --- Single pictures, white, colored by the effect -----------------------------------------------------------
def one(name, n, f):
    if wanted(name): x, y = grid(n); a = f(x, y); save(name, a[0] if isinstance(a, tuple) else (1, 1, 1), a[1] if isinstance(a, tuple) else a)
def star(x, y):
    rng = np.random.default_rng(7); r = np.hypot(x, y); at = np.arctan2(y, x); a = smooth(.30, .10, r)
    for k in range(13): d = np.abs(np.angle(np.exp(1j * (at - k * .4833 - rng.uniform(-.15, .15))))); long = rng.choice([.45, .62, .93]); a = np.maximum(a, smooth(1, .75, d / np.maximum(.17 * (1 - r / long) + 1e-4, 1e-4)) * (r < long))
    return a
one('star', 512, star)
one('glow', 256, lambda x, y: np.clip(1 - np.hypot(x, y), 0, 1) ** 2.4)
one('flare', 512, lambda x, y: np.clip(np.maximum(smooth(1, .2, np.abs(y) / np.maximum(.030 * np.clip(1 - np.abs(x), 0, 1) ** 1.6, 1e-5)), smooth(1, .2, np.abs(x) / np.maximum(.030 * np.clip(1 - np.abs(y), 0, 1) ** 1.6, 1e-5))) + smooth(.16, .04, np.hypot(x, y)) + .35 * np.clip(1 - np.hypot(x, y) * 1.6, 0, 1) ** 2, 0, 1))
def ring_(x, y):
    N = noise(512, 6, 77); r = np.hypot(x, y); at = np.arctan2(y, x); q = N[(np.abs(np.sin(at / 2)) * 255).astype(int), ((r * 40).astype(int)) % 512]; w = .5 + .5 * np.sin(at * 3 + 1) * np.sin(at * 5 + 2)
    th = .035 + .075 * w; a = smooth(.93, .905, r) * smooth(.93 - th * 1.5, .93 - th * .3, r + (q - .5) * .05); thin = smooth(.012, .005, np.abs(r - .70 - .015 * np.sin(at * 4))) * (np.sin(at * 7 + 1) > -.2) * .6; return np.clip(a + thin + .16 * smooth(.45, .9, r) * (r < .91), 0, 1)
one('ring', 512, ring_)
one('streak', 256, lambda x, y: smooth(1, .35, np.abs(x) / np.maximum(.30 * np.clip((y + 1) / 1.8, 0, 1) ** 1.2 * np.sqrt(np.clip((1 - y) * 5, 0, 1)), 1e-4)) * (y > -.98) * (y < .98))
one('trail', 256, lambda x, y: smooth(1, .72, np.abs(y) * 1.05) * np.clip((x + 1) / 2, 0, 1) ** .8)
one('pillar', 512, lambda x, y: np.clip(smooth(.16, .06, np.abs(x) * (1 + .15 * y)) + .45 * np.clip(1 - np.abs(x), 0, 1) ** 3, 0, 1) * smooth(-1, -.93, y) * np.clip((1 - y) / 1.7, 0, 1) ** 1.2)
def rays(x, y):
    rng = np.random.default_rng(5); r = np.hypot(x, y); at = np.arctan2(y, x); a = np.zeros_like(r)
    for k in range(30): d = np.abs(np.angle(np.exp(1j * (at - rng.uniform(0, 6.283))))); lo, hi = rng.uniform(.12, .5), rng.uniform(.6, .98); v = np.clip((r - lo) / (hi - lo), 0, 1); a = np.maximum(a, smooth(1, .5, d * r / np.maximum(.016 * np.sin(np.pi * v ** .7), 1e-4)) * (v > 0) * (v < 1))
    return a
one('rays', 512, rays)
one('mote', 128, lambda x, y: np.clip(smooth(.9, .55, np.abs(x) ** .62 + np.abs(y) ** .62) + .3 * np.clip(1 - np.hypot(x, y), 0, 1) ** 2, 0, 1))
def orb(x, y):
    N = noise(512, 5, 90); r = np.hypot(x, y) + (N - .5) * .10; body = smooth(.66, .62, r); rim = smooth(.52, .635, r) * body; halo = .55 * np.clip(1 - (r - .6) / .36, 0, 1) ** 2 * (r > .6)
    return ramp('dark', np.clip(rim * .95 + (r > .63) * .9, 0, 1)), np.clip(body + halo, 0, 1)
one('orb_dark', 512, orb)

# --- Marks left on whatever was hit --------------------------------------------------------------------------
def mark(name, f):
    if wanted('mark_' + name):
        n = 512; x, y = grid(n); A, B = noise(n, 5, 500 + len(name)), noise(n, 14, 600 + len(name)); rgb, a = f(x, y, np.hypot(x, y), np.arctan2(y, x), A, B); save('mark_' + name, rgb, a * smooth(1, .93, np.hypot(x, y)))
mark('fire', lambda x, y, r, at, A, B: (ramp('smoke', np.clip(.05 + .5 * B * r, 0, 1)) * .8, smooth(.80, .35, r + (A - .5) * .7 + (B - .5) * .22) * .92))
def cracks(x, y, r, at, A, B):
    rng = np.random.default_rng(8); a = smooth(.22, .08, r + (A - .5) * .2) * .7
    for k in range(9):
        g = k * .698 + rng.uniform(-.25, .25); L = rng.uniform(.55, .95); m = crooked(rng, (0, 0), (np.cos(g) * L, np.sin(g) * L), .22, 4, (1, .1)); a = np.maximum(a, smooth(0, .4, line(x, y, m, .034))); s = m[rng.integers(5, 11)]
        a = np.maximum(a, smooth(0, .4, line(x, y, crooked(rng, s[:2], (s[0] + np.cos(g + .8) * .3, s[1] + np.sin(g + .8) * .3), .25, 3, (.7, .1)), .024)))
    return np.broadcast_to(np.array([.07, .05, .04]), a.shape + (3,)), a * .95
mark('earth', cracks)
def rime(x, y, r, at, A, B):
    k = np.abs((at / (np.pi / 8)) % 2 - 1); fern = .5 + .5 * np.sin(r * 38 + k * 6 + (A - .5) * 14 + (B - .5) * 5); edge = r + (A - .5) * .45 - .18 * (1 - k) ; a = smooth(.80, .55, edge) * (.55 + .45 * cells(.5 * fern + .5 * B, 3)); return ramp('frost', cells(.45 + .35 * fern * B + .3 * (1 - k), 4)), a * .9
mark('ice', rime)
def lich(x, y, r, at, A, B):
    rng = np.random.default_rng(21); a = smooth(.20, .06, r + (A - .5) * .2) * .85
    for k in range(11):
        g = k * .571 + rng.uniform(-.2, .2); L = rng.uniform(.6, .95); m = crooked(rng, (0, 0), (np.cos(g) * L, np.sin(g) * L), .16, 5, (1, .15)); a = np.maximum(a, smooth(0, .6, line(x, y, m, .016)))
        for _ in range(4): s = m[rng.integers(8, 30)]; h = g + rng.choice((-1, 1)) * rng.uniform(.4, .9); a = np.maximum(a, smooth(0, .6, line(x, y, crooked(rng, s[:2], (s[0] + np.cos(h) * .25, s[1] + np.sin(h) * .25), .2, 3, (.7, .1)), .011)))
    return np.broadcast_to(np.array([.045, .035, .06]), a.shape + (3,)), a * .92
mark('lightning', lich)
mark('dark', lambda x, y, r, at, A, B: (ramp('dark', np.clip(.1 + .75 * smooth(.62, .74, r + (A - .5) * .4) * (B > .45), 0, 1)), smooth(.82, .70, r + (A - .5) * .4 + .06 * np.sin(at * 9 + r * 7))))
def slime(x, y, r, at, A, B):
    rng = np.random.default_rng(31); h = .42 - r + (A - .5) * .28
    for _ in range(26): g, d, s = rng.uniform(0, 6.283), rng.uniform(.35, .85), rng.uniform(.03, .13); q = s * (1.25 - d * .6); h = np.maximum(h, np.minimum(np.sqrt(np.maximum(q * q - (x - np.cos(g) * d) ** 2 - (y - np.sin(g) * d) ** 2, 0)), .09) - .0)
    a = smooth(0, .02, h); hh = np.sqrt(np.minimum(np.maximum(h, 0), .09)) * .22; spot = smooth(.035, .02, np.hypot(x + .16, y - .20) * .5) * .5; gy, gx = np.gradient(hh, 2 / len(x)); l = .42 - .5 * (gx * .5 + gy * .9) + (B - .5) * .12; return ramp('poison', cells(np.clip(l + spot, 0, 1), 5)), a * .95
mark('poison', slime)
