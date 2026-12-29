"""Paints the twelve materials that every Granvale model shares.
Run: blender -b --factory-startup -P textures.py -- <folder for the raw pictures>
It writes one raw color picture per material, a little too large and wrapped around, so that Photoshop's filters leave
no seams (see refine.jsx), bumps.png and, straight into the map, grunge_heights.png (1 is the surface, 0 the deepest hollow).
Add the word heights after the folder to make only that one. bumps.png holds bumps in red and green, roughness in blue. One picture covers 2 metres.
Gray places take the tint of whatever wears them; rust and dirt keep their own color.
Taste: things are old, not splattered. Wear starts at edges and seams, stains fade out softly, neighboring colors stay
close together, and the interest lies in fine detail. The game adds soot, dust and shade on top, so nothing here is very dark."""
import numpy as np, zlib, struct, sys, os
RAW = sys.argv[sys.argv.index("--") + 1]; N = 1024; PAD = 128; ONLY_HEIGHTS = sys.argv[-1] == "heights"
MAP = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "..", "maps", "granvale", "textures")
os.makedirs(RAW, exist_ok=True)
ORDER = ["plate", "corrugated", "rust", "iron", "planks", "wood", "brick", "plaster", "stone", "concrete", "canvas", "glass"]
Y, X = np.mgrid[0:N, 0:N].astype(np.float32) / N
fy = np.fft.fftfreq(N)[:, None] * N; fx = np.fft.rfftfreq(N)[None, :] * N

def save(path, a):
    a = (np.clip(a, 0, 1) * 255 + .5).astype(np.uint8); h, w, n = a.shape
    up = a.copy(); up[1:] -= a[:-1]
    raw = np.concatenate([np.full((h, 1), 2, np.uint8), up.reshape(h, -1)], 1).tobytes()
    def part(k, d): return struct.pack(">I", len(d)) + k + d + struct.pack(">I", zlib.crc32(k + d))
    open(path, "wb").write(b"\x89PNG\r\n\x1a\n" + part(b"IHDR", struct.pack(">IIBBBBB", w, h, 8, 0 if n == 1 else 2, 0, 0, 0)) + part(b"IDAT", zlib.compress(raw, 4)) + part(b"IEND", b""))

def noise(seed, soft=1.8, low=2, high=500, sx=1., sy=1.):
    """Clouds that wrap around, 0.5 on average and rarely beyond 0.1 and 0.9. sx and sy stretch them."""
    f = np.sqrt((fx * sx) ** 2 + (fy * sy) ** 2); g = np.where((f >= low) & (f <= high), np.maximum(f, 1e-3) ** -soft, 0)
    r = np.random.default_rng(seed); a = np.fft.irfft2(g * np.exp(2j * np.pi * r.random(g.shape)), (N, N)); return (.5 + .2 * a / a.std()).clip(0, 1).astype(np.float32)
def step(a, b, v): t = np.clip((v - a) / (b - a), 0, 1); return t * t * (3 - 2 * t)
def rgb(h): return np.array([int(h[i:i + 2], 16) for i in (0, 2, 4)], np.float32) / 255
def mix(a, b, t): return a + (b - a) * (t[..., None] if np.ndim(t) == 2 else t)
def ramp(v, *stops):
    """Runs through a row of close colors."""
    v = np.clip(v, 0, .9999) * (len(stops) - 1); i = v.astype(int); c = np.stack([rgb(s) for s in stops]); return c[i] + (c[i + 1] - c[i]) * (v - i)[..., None]
def shade(c, v): return c * v[..., None]
def bend(a, seed, far, soft=1.5, low=3):
    """Pushes a picture about, for lines that wander."""
    dx, dy = ((noise(seed + k, soft, low, 120) - .5) * far * N for k in (0, 1)); iy, ix = np.mgrid[0:N, 0:N]; return a[(iy + dy).round().astype(int) % N, (ix + dx).round().astype(int) % N]
def cracks(n, seed, wide):
    """Hairlines between scattered cells. Many of them peter out."""
    r = np.random.default_rng(seed); p = r.random((n, n, 2)); w = [(noise(seed + k, 1.3, 4) - .5) * 1.1 for k in (1, 2)]; u, v = X * n + w[0], Y * n + w[1]; iu, iv = np.floor(u).astype(int), np.floor(v).astype(int); a = np.full((N, N), 9., np.float32); b = a.copy()
    for dy in (-1, 0, 1):
        for dx in (-1, 0, 1): q = p[(iv + dy) % n, (iu + dx) % n]; d = np.hypot(iu + dx + q[..., 0] - u, iv + dy + q[..., 1] - v); b = np.where(d < a, a, np.minimum(b, d)); a = np.minimum(a, d)
    return step(wide, 0, (b - a) / n) * step(.5, .62, noise(seed + 3, 1.4, 2, 30))
def drips(lines, seed, reach):
    """Faint runs of rusty water below level lines: many thin ones, few long ones."""
    n = noise(seed, .9, 8, 400, 1., 30.); out = np.zeros((N, N), np.float32)
    for y in lines: d = (Y - y) % 1; out = np.maximum(out, np.exp(-d / (reach * (.12 + n ** 2 * 1.6))) * step(.46, .8, n))
    return out
def rusty(seed, fine=.5):
    """Old, dry rust: brown more than orange."""
    v = noise(seed, 1.5, 3) * .45 + noise(seed + 1, 1., 12) * .35 + noise(seed + 2, .5, 60) * .2; return ramp(step(.25, .75, v), "4b3529", "5f4333", "75523b", "8a6446", "9a7552")

def painted(seed, near, seams):
    """Old paint: bleached above, grimy below, bare only where edges have been knocked."""
    a, b, c = noise(seed, 1.7, 2), noise(seed + 1, 1.1, 10), noise(seed + 2, .5, 60); k = ramp(step(.2, .8, a * .7 + b * .3), "a6a49e", "b0aea8", "bab8b1"); k = shade(k, .95 + .1 * c)
    knock = step(.03, 0, near) * .2 + step(.2, 0, near) * .06; v = b * .55 + a * .25 + c * .2; bare = step(.66, .7, v + knock); halo = step(.5, .7, v + knock) * (1 - bare)
    k = mix(k, rgb("a08c74"), halo * .4); k = mix(k, rgb("8c6a50"), drips(seams, seed + 5, .16) * .45); k = mix(k, rusty(seed + 7), bare * .92); lip = np.clip(bare - np.roll(bare, 2, 0), 0, 1); k = mix(k, rgb("d0ccc2"), lip * .35); return k, bare, halo, a, c
def plate():
    row = np.floor(Y * 2 + .5); near = np.minimum(np.abs((Y + .25) % .5 - .25), np.abs((X + .25 + np.floor(Y * 2) * .25) % .5 - .25)); k, bare, halo, a, c = painted(1, near, (0, .5)); seam = step(.0035, .0015, near)
    d = np.hypot((X * 14) % 1 - .5, (((Y + .018) % .5) * 14 - .5)); rivet = step(.2, .13, d) * ((Y + .018) % .5 < 1 / 14); ring = step(.32, .2, d) * ((Y + .018) % .5 < 1 / 14) * (1 - rivet); k = shade(k, 1 - .55 * seam - .14 * ring + .05 * rivet)
    return k, -seam * .8 + rivet * .55 - bare * .12 + c * .06 + a * .5, .5 + .36 * bare + .12 * halo + .08 * c, 1.
def corrugated():
    w = .5 + .5 * np.cos(X * 26 * 2 * np.pi); lap = Y % .5; a, b, c = noise(11, 1.6, 2), noise(12, 1.1, 8, 500, 1, 5), noise(13, .5, 60, 500, 4, 1); v = a * .45 + b * .55 + .16 * np.exp(-lap / .04); r = step(.6, .74, v); soft = step(.46, .7, v) * (1 - r)
    k = ramp(step(.2, .8, a), "a9a9a5", "b3b3ae", "bcbbb5"); k = shade(k, .95 + .1 * c); k = mix(k, rgb("9b8a76"), soft * .5); k = mix(k, rgb("80604a"), drips((0, .5), 15, .2) * .5); k = mix(k, rusty(16), r * .9); k = shade(k, .84 + .2 * w); k = shade(k, .66 + .34 * step(0, .007, lap))
    nail = step(.0055, .0035, np.hypot(((X * 26 / 4) % 1 - .5) * 4 / 26, lap - .03)); k = shade(k, 1 - .35 * nail); return k, w * 1.5 + .25 * step(0, .008, lap) + nail * .3 - r * .05 + c * .04, .46 + .38 * r + .15 * soft, 1.
def rust():
    a, b, c = noise(21, 1.4, 3), noise(22, .8, 24), noise(23, .4, 90); k = rusty(24); k = mix(k, rgb("6a5d54"), step(.55, .8, a) * .35); k = mix(k, rgb("a9805a"), step(.6, .85, b) * .3); k = mix(k, rgb("4a3830"), drips((.1, .55), 26, .3) * .4); pit = step(.68, .8, b); k = shade(k, .93 + .14 * c - .12 * pit)
    return k, a * .6 + b * .3 + c * .12 - pit * .2, .84 + .1 * c, .7
def iron():
    a, b, c = noise(31, 1.6, 2), noise(32, .6, 50), noise(33, .5, 50, 500, 12, 1); k = ramp(step(.2, .8, a), "5a5754", "676360", "736f6a"); k = shade(k, .93 + .14 * b); k = mix(k, rgb("8f8a82"), step(.62, .9, c) * .3); k = mix(k, rgb("6e4f3c"), step(.6, .8, noise(34, 1.2, 5)) * .45); k = mix(k, rgb("3d3936"), step(.58, .85, noise(35, 1.5, 3)) * .4)
    return k, a * .25 + b * .16 + c * .06, .44 + .22 * a + .1 * b, .6
def grain(seed, row=None):
    """Lengthwise grain with knots; row shifts each board so no two look alike."""
    r = np.random.default_rng(seed); y = bend(Y, seed + 3, .006, 1.6, 2); fibre = noise(seed, .75, 14, 500, 26., 1.); broad = noise(seed + 1, 1.3, 4, 200, 14., 1.); wave = .5 + .5 * np.sin((Y * 60 + (noise(seed + 2, 1.7, 2, 60, 5., 1.) - .5) * 16) * 2 * np.pi); return fibre * .45 + broad * .35 + wave * .2, fibre
def timber(g, f): k = ramp(step(.24, .76, g), "6f5e4e", "837160", "948270", "a3927f"); return shade(k, .92 + .16 * f)
def planks():
    n = 12; i = np.floor(Y * n).astype(int); r = np.random.default_rng(41); sh = r.integers(0, N, n); g, f = grain(42); ix = (np.arange(N)[None, :] + sh[i]) % N; iy = np.arange(N)[:, None]; g, f = g[iy, ix], f[iy, ix]; k = timber(g, f)
    own = r.random(n)[i]; k = shade(k, .86 + .24 * own); k = mix(k, shade(k, np.full((N, N), 1.)) * rgb("fff0dc"), .3); y = (Y * n) % 1; ends = np.abs(((X + r.random(n)[i]) % 1) - .5); wob = (noise(43, 1.2, 6, 200, 6, 1) - .5) * .004; gap = np.minimum(np.minimum(y, 1 - y) / n + wob, ends); open_ = step(.0012, .0042, gap); edge = step(.012, .004, gap) * open_
    nail = step(.0042, .0024, np.hypot(ends - .014, (np.abs(y - .5) - .27) / n)); weep = np.exp(-np.abs(ends - .014) / .012) * step(.4, .25, np.abs(np.abs(y - .5) - .27) * 4) ; k = shade(k, .3 + .7 * open_); k = shade(k, 1 - .1 * edge); k = mix(k, rgb("5a4436"), weep * .18); k = mix(k, rgb("3c302a"), nail * .8); k = mix(k, rgb("70655a"), step(.5, .85, noise(44, 1.6, 2)) * .3)
    return k, open_ * 1.1 + g * .5 + own * .25 - edge * .1, .8 + .12 * g, 1.
def wood():
    g, f = grain(51); check = step(.74, .82, noise(52, .7, 16, 300, 26, 1)); k = timber(g, f); k = mix(k, rgb("4e4137"), check * .6); k = mix(k, rgb("a89b8a"), step(.55, .85, noise(53, 1.5, 2)) * .3); return k, g * .6 - check * .35, .8 + .12 * g, .9
def courses(rows, cols, joint, seed, wob, soft):
    w = [(noise(seed + k, 1.5, 4, 120) - .5) * wob for k in (0, 1)]; v = (Y + w[0]) * rows; i = np.floor(v).astype(int) % rows; u = (X + w[1] + (i % 2) * .5 / cols) * cols; j = np.floor(u).astype(int) % cols; a, b = u % 1 / cols, v % 1 / rows; dx, dy = np.minimum(a, 1 / cols - a), np.minimum(b, 1 / rows - b)
    q = soft; d = q - np.hypot(np.maximum(q - dx, 0), np.maximum(q - dy, 0)); d = np.where((dx > q) & (dy > q), np.minimum(dx, dy), d); d = d - joint * .5 - (noise(seed + 2, 1.4, 16, 140) - .5) * joint * .7; return step(0, joint * .45, d), i * cols + j, step(joint * 1.8, 0, d)
def brick():
    face, who, rim = courses(28, 8, .0065, 61, .005, .006); r = np.random.default_rng(62); n = 28 * 8; a, b, c = noise(63, 1.6, 2), noise(64, 1., 16), noise(65, .45, 80); t = r.random(n)
    tones = np.stack([rgb(s) for s in ("8d6554", "96705d", "845f51", "9c7863", "8a6a5c", "a08069", "7a5b50", "937262")])[r.integers(0, 8, n)]; k = tones[who]; k = shade(k, .92 + .12 * b + .08 * c); k = mix(k, rgb("a5968a"), step(.62, .85, noise(66, 1.3, 5)) * .35); k = shade(k, 1 - .1 * rim)
    m = ramp(step(.3, .7, b), "8b8278", "9a9085", "a59b8f"); k = mix(m, k, face); k = mix(k, rgb("5f534b"), step(.5, .9, noise(67, 1.6, 2, 500, 1, 2)) * .35); k = mix(k, rgb("b8ad9c"), step(.76, .82, a * .85 + b * .15) * .6)
    return k, face * (.9 + .25 * t[who]) + b * .12 + c * .08 - rim * .12, .87 + .08 * c, 1.
def plaster():
    a, b, c = noise(71, 1.7, 2), noise(72, 1., 14), noise(73, .5, 70); trowel = noise(74, 1.1, 5, 300, 2.4, 1); k = ramp(step(.2, .8, a * .6 + trowel * .4), "b8ac98", "c3b8a4", "cbc1ae", "d1c8b7"); k = shade(k, .95 + .09 * c); cr = cracks(4, 75, .0022); fine = cracks(9, 85, .0014)
    v = a * .75 + b * .25; off = step(.735, .745, v); thin = step(.69, .735, v) * (1 - off); face, who, rim = courses(28, 8, .0065, 61, .005, .006); br = mix(rgb("93897d"), ramp(np.random.default_rng(76).random(224), "86675a", "967566", "8d7063")[who], face); k = mix(k, rgb("a89a86"), thin * .5); k = mix(k, br, off * .92); lip = np.clip(off - np.roll(off, 5, 0), 0, 1); k = shade(k, 1 - .3 * lip)
    k = mix(k, rgb("9a8870"), drips((.02, .52), 77, .3) * .35); k = mix(k, rgb("a0937f"), step(.52, .85, noise(78, 1.6, 2)) * .4); k = mix(k, rgb("6d6155"), np.maximum(cr * .55, fine * .3)); return k, 1. - cr * .3 - fine * .12 - off * .8 + off * face * .3 + trowel * .25 + b * .12, .88 + .06 * c, 1.
def stone():
    face, who, rim = courses(7, 4, .012, 81, .03, .022); r = np.random.default_rng(82); n = 28; a, b, c = noise(83, 1.5, 3), noise(84, 1., 14), noise(85, .5, 70); tones = np.stack([rgb(s) for s in ("a39884", "ac9f8a", "978c7a", "b3a691", "9f9080", "a89c8c")])[r.integers(0, 6, n)]; k = shade(tones[who], .86 + .16 * a + .1 * b + .06 * c)
    k = shade(k, 1 - .1 * rim); m = ramp(step(.3, .7, b), "7f7466", "8c8172", "988d7d"); k = mix(m, k, face); pit = step(.7, .8, noise(86, .9, 22)); k = shade(k, 1 - .16 * pit * face); k = mix(k, rgb("6b6155"), step(.52, .9, noise(87, 1.6, 2, 500, 1, 2)) * .35); return k, face * (1. + .3 * r.random(n)[who]) + a * .45 + b * .22 + c * .06 - pit * .15, .87 + .08 * c, 1.3
def concrete():
    a, b, c = noise(91, 1.7, 2), noise(92, 1., 14), noise(93, .45, 80); f = np.minimum(Y % .25, .25 - Y % .25); form = step(.0035, .001, f); k = ramp(step(.2, .8, a * .7 + b * .3), "918a7f", "9b9489", "a49d92", "aca59a"); k = shade(k, .95 + .1 * c); hole = step(.62, .72, noise(94, .4, 70, 200)) * step(.55, .7, b); k = shade(k, 1 - .2 * form - .18 * hole)
    cr = cracks(3, 95, .0022); k = mix(k, rgb("655d54"), cr * .55); k = mix(k, rgb("86735f"), drips((0, .5), 96, .16) * .35); k = mix(k, rgb("7a7268"), step(.52, .88, noise(97, 1.6, 2)) * .4); return k, -form * .35 - cr * .3 - hole * .25 + b * .2 + c * .08, .87 + .07 * c, .9
def canvas():
    we = .5 + .25 * np.cos(X * 200 * 2 * np.pi) + .25 * np.cos(Y * 200 * 2 * np.pi); fold = noise(101, 2., 2, 40, 1, 2.5); a, c = noise(102, 1.6, 2), noise(103, .5, 60); k = ramp(step(.2, .8, fold * .6 + a * .4), "aaa598", "b5b0a3", "beb9ac"); k = shade(k, .93 + .06 * we + .08 * c); k = mix(k, rgb("a09078"), step(.52, .85, a) * .4)
    e = (X + .25) % .5 - .25; hem = step(.016, .013, np.abs(e)); stitch = step(.0022, .0012, np.abs(np.abs(e) - .011)) * (np.sin(Y * 110 * 2 * np.pi) > -.2); k = shade(k, 1 + .03 * hem); k = mix(k, rgb("7c705f"), stitch * .55); return k, fold * 1.8 + we * .05 + hem * .12 - stitch * .1, .9 + .06 * c, .8
def glass():
    a, c = noise(111, 1.7, 2), noise(112, .8, 20); d = step(.2, .95, noise(113, 1.9, 2, 60, 1, 4)); k = ramp(step(.1, .9, a), "3f4645", "434a49", "474e4d"); k = mix(k, rgb("8a8172"), d * .22 + step(.6, .9, c) * .08); return k, a * .05, .2 + .5 * d, .3

sheet = np.zeros((N * len(ORDER), N, 3), np.float32); heights = np.zeros((N * len(ORDER), N, 1), np.float32)
for i, name in enumerate(ORDER):
    c, h, rough, depth = globals()[name](); depth *= 2.6; h = h.astype(np.float32); h = (h * 2 + np.roll(h, 1, 0) + np.roll(h, -1, 0) + np.roll(h, 1, 1) + np.roll(h, -1, 1)) / 6
    low, high = np.percentile(h, (1, 97)); heights[i * N:(i + 1) * N, :, 0] = (h - low) / (high - low)
    if ONLY_HEIGHTS: continue
    nx, ny = (np.roll(h, 1, 1) - np.roll(h, -1, 1)) * depth, (np.roll(h, -1, 0) - np.roll(h, 1, 0)) * depth; l = np.sqrt(nx ** 2 + ny ** 2 + 1)
    save(os.path.join(RAW, name + ".png"), np.pad(np.broadcast_to(c, (N, N, 3)), ((PAD, PAD), (PAD, PAD), (0, 0)), "wrap"))
    sheet[i * N:(i + 1) * N] = np.stack([.5 + .5 * nx / l, .5 + .5 * ny / l, np.broadcast_to(rough, (N, N))], 2); print("PAINTED", name)
save(os.path.join(MAP, "grunge_heights.png"), heights)
if not ONLY_HEIGHTS: save(os.path.join(RAW, "bumps.png"), sheet)
