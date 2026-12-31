"""Makes the broken face of cliffs: art/materials/crag.png (height, tint, openness, cracks), crag_lean.png (which way it leans)
and crag_shape.png (the heights again, small, from which map_cliffs.gd and ledge_rock.gd shape the rock itself).

  <Blender> -b --factory-startup --python-exit-code 1 -P tools/material_kit/make_crags.py -- C:/MapProject          20 seconds, then import the project
  add `small` for only the preview, test_output/small/crags.png

Rock is not modeled here, it breaks: thousands of pieces fall out of a flat face, from room-sized to fist-sized. Each leaves a hollow with flat
sides, and those sides follow the same few directions everywhere, because rock splits along its layers and its joints. That is what makes it look
like rock and not like noise. Two kinds: 0 is hard, jointed mountain rock, 1 is layered sandstone for dry lands.
Everything repeats seamlessly. Sizes are in metres."""
import sys, os, zlib, struct
import numpy as np

ARGS = sys.argv[sys.argv.index('--') + 1:]
OUT = ARGS[0]
SMALL = 'small' in ARGS
WIDE, TALL = 32., 16.                  # metres the picture covers: the same as CRAG_WIDE and CRAG_TALL in rock_form.gd and cliff.gdshaderinc
W, H = (1024, 512) if SMALL else (2048, 1024)
PX = WIDE / W
RANGE = 3.0                            # metres from the deepest hollow to the outermost edge: RANGE in rock_form.gd
STEEPEST = 2.5                         # the steepest lean the picture can hold
FY, FX = np.fft.fftfreq(H, PX)[:, None], np.fft.rfftfreq(W, PX)[None]


def step(a, b, x):
    q = np.clip((x - a) / (b - a), 0, 1)
    return q * q * (3 - 2 * q)


def noise(seed, wide, fine, soft=1.2, flat=1.):
    """Cloudy noise with lumps from `wide` down to `fine` metres, about -1 to 1. `flat` above 1 stretches them along the layers."""
    f = np.sqrt((FX * flat) ** 2 + FY ** 2)
    keep = np.where(f > 0, np.maximum(f, 1e-6) ** -soft, 0) * np.exp(-(f * fine) ** 2) * (1 - np.exp(-(f * wide) ** 4))
    out = np.fft.irfft2(np.fft.rfft2(np.random.default_rng(seed).standard_normal((H, W))) * keep, (H, W))
    return np.clip(out / out.std() * .42, -1, 1)


def blur(a, wide):
    return np.fft.irfft2(np.fft.rfft2(a) * np.exp(-(FX ** 2 + FY ** 2) * (np.pi * wide) ** 2 * .5), (H, W))


def chip(rock, tint, rng, at, size, deep, flat, wob, turn):
    """One piece falls out at `at`. Its hollow has a floor along the layers, a roof above, a long flat side and a short steep one."""
    u0, v0 = at
    reach = int(size * 1.7 / PX) + 2
    cu, cv = int(u0 / PX), int(v0 / PX)
    rows, cols = np.arange(cv - reach, cv + reach + 1), np.arange(cu - reach, cu + reach + 1)
    if len(rows) >= H or len(cols) >= W:
        rows, cols = np.arange(cv - H // 2, cv + H // 2), np.arange(cu - W // 2, cu + W // 2) if len(cols) >= W else cols
    u = ((cols * PX) - u0)[None]
    v = ((rows * PX) - v0)[:, None]
    ix = np.ix_(rows % H, cols % W)
    bend = wob[ix] * size * .10
    u, v = u + bend, v + bend * .5
    turn = rng.normal(0, turn)
    u, v = u * np.cos(turn) + v * np.sin(turn), v * np.cos(turn) - u * np.sin(turn)
    v = v + u * rng.normal(0, .06)                      # layers are never quite level
    u = u + v * rng.choice([-.22, .16]) + v * rng.normal(0, .07)   # joints lean one of two ways
    half = size * flat ** .5, size / flat ** .5         # half its width and half its height
    long_, short = rng.uniform(.10, .34), rng.uniform(1.3, 3.)
    if rng.random() < .35:
        long_, short = short, long_
    floor, roof = rng.uniform(1.2, 3.4), rng.uniform(.35, 2.2)
    if rng.random() < .3:
        roof = rng.uniform(.08, .25)                    # a face that leans back all the way up
    here = rock[ix]
    level = np.partition(here[reach - reach // 3:reach + reach // 3 + 1, :].ravel(), -max(here.size // 60, 1))[-max(here.size // 60, 1)] if here.shape[0] > 6 else here.max()
    base = min(level, here[len(rows) // 2, len(cols) // 2] + deep * .5) - deep
    hollow = base + np.maximum(np.maximum((u - half[0] * .5) * long_, (-u - half[0] * .5) * short),
                               np.maximum((v - half[1] * .5) * roof, (-v - half[1] * .5) * floor))
    lean = rng.normal(0, .07), rng.normal(.03, .07)
    hollow = hollow + u * lean[0] - v * lean[1]
    out = np.maximum(np.abs(u) / (half[0] * 1.6), np.abs(v) / (half[1] * 1.6))
    hollow = hollow + np.maximum(out - 1, 0) * 40
    gone = hollow < here
    rock[ix] = np.where(gone, hollow, here)
    tint[ix] = np.where(gone, rng.normal(0, 1), tint[ix])


def beds(rng, thick):
    """Where one layer ends and the next begins, over the whole height."""
    edges = [0.]
    while edges[-1] < TALL:
        edges.append(edges[-1] + rng.uniform(*thick))
    return np.array(edges) * TALL / edges[-1]


def break_up(seed, thick, sizes, flat, start, calm=0., turn=.03):
    rng = np.random.default_rng(seed)
    edges = beds(rng, thick)
    rock, tint = start(rng, edges), np.zeros((H, W))
    wob = noise(seed + 3, 3., .25)
    whole = noise(seed + 4, 7., 1.)                     # small pieces break off in some places and leave others whole
    for size, count, deep in sizes:
        for _ in range(count):
            here = size * rng.uniform(.7, 1.35)
            v = rng.uniform(0, TALL)
            u = rng.uniform(0, WIDE)
            for _ in range(6):
                if size > 1.5 or whole[int(v / PX) % H, int(u / PX) % W] > rng.normal(calm, .12):
                    break
                u, v = rng.uniform(0, WIDE), rng.uniform(0, TALL)
            else:
                continue
            if rng.random() < .6:                       # most breaks rest on a layer
                v = edges[np.abs(edges - v).argmin()] + here / flat ** .5 * .5
            chip(rock, tint, rng, (u, v % TALL), here, deep * rng.uniform(.6, 1.3), flat * rng.uniform(.7, 1.4), wob, turn)
    return rock, tint, edges


def layered(edges, bend, soft):
    """For every place: which layer it is in, and how far down (0) or up (1) in it."""
    v = (np.arange(H)[:, None] * PX + bend) % TALL
    which = np.clip(np.searchsorted(edges, v, 'right') - 1, 0, len(edges) - 2)
    return which, (v - edges[which]) / (edges[which + 1] - edges[which]), v


def crag():
    few = .5 if SMALL else 1.
    rock, tint, edges = break_up(5, (1.1, 3.0), [(6.5, 9, .7), (3.6, 30, .5), (2.0, 90, .33), (1.05, 300, .19), (.5, 800, .095), (.24, int(1700 * few), .045)],
                                 .85, lambda rng, e: noise(6, 12., 3.) * .35, .16, .24)
    which, up, _ = layered(edges, noise(8, 9., 1.5, flat=2.) * .35, 0)
    tone = np.random.default_rng(9).normal(0, 1, len(edges))[which]
    seam = np.minimum(up, 1 - up) * np.diff(edges)[which]
    open_ = step(-.1, .35, noise(10, 6., .5))           # seams gape here and there only
    crack = np.exp(-(seam / .035) ** 2) * open_
    rock = rock - crack * .10
    return rock, tint * .6 + tone * .35, crack


def strata():
    few = .5 if SMALL else 1.
    rng = np.random.default_rng(31)

    def start(rng, edges):
        which, up, _ = layered(edges, noise(28, 14., 2., flat=3.) * .22, 0)
        proud = rng.uniform(-.55, .45, len(edges))[which]
        # Soft layers wash out below hard ones, whose lower edge then hangs over.
        return proud + step(0, .5, up) * step(1.05, .8, up) * .16 + noise(26, 10., 2.) * .22
    rock, tint, edges = break_up(25, (.35, 1.9), [(3.6, 14, .5), (1.7, 90, .30), (.9, 380, .16), (.45, 1200, .08), (.22, int(3000 * few), .035)], 2.2, start)
    which, up, v = layered(edges, noise(28, 14., 2., flat=3.) * .22, 0)
    tone = np.random.default_rng(29).normal(0, 1, len(edges))[which]
    thin = noise(27, .6, .05, .6, flat=14.)             # fine bands within each layer
    seam = np.minimum(up, 1 - up) * np.diff(edges)[which]
    crack = np.exp(-(seam / .03) ** 2) * step(-.2, .3, noise(24, 6., .5))
    return rock + thin * .018 - crack * .07, tint * .3 + tone * .75 + thin * .3, crack


def finish(made, seed):
    rock, tint, crack = made
    rock = rock + noise(seed, .5, .04, .9) * .014 + noise(seed + 1, 2.2, .3) * .03
    hollows = np.clip(.5 + (rock - blur(rock, .9)) * 1.5, 0, 1) * .6 + np.clip(.5 + (rock - blur(rock, .22)) * 5., 0, 1) * .4
    low, high = np.percentile(rock, .3), np.percentile(rock, 99.8)
    middle = (low + high) / 2
    level = np.clip((rock - middle) / RANGE + .5, 0, 1)
    print('range', round(high - low, 2), 'of', RANGE)
    # What the shaped rock already shows is taken out, or large forms would be lit twice.
    detail = rock - blur(rock, 1.6) * .55
    lean_u = (np.roll(detail, -1, 1) - np.roll(detail, 1, 1)) / (2 * PX)
    lean_v = (np.roll(detail, -1, 0) - np.roll(detail, 1, 0)) / (2 * PX)
    lean = [np.clip(.5 + a / STEEPEST * .5, 0, 1) for a in (lean_u, lean_v)]
    look = np.stack([level, np.clip(.5 + tint * .16, 0, 1), hollows, np.clip(1 - crack, 0, 1)], -1)
    return look, np.stack([*lean, np.zeros((H, W))], -1), level


def save(path, a):
    """A PNG without any library. Row 0 of every picture is the lowest, so that v grows upward."""
    a = (np.clip(a, 0, 1) * 255 + .5).astype(np.uint8)
    kind = {3: 2, 4: 6}[a.shape[2]] if a.ndim == 3 else 0
    raw = np.concatenate([np.zeros((a.shape[0], 1), np.uint8), a.reshape(a.shape[0], -1)], 1).tobytes()
    part = lambda name, data: struct.pack('>I', len(data)) + name + data + struct.pack('>I', zlib.crc32(name + data))
    with open(path, 'wb') as file:
        file.write(b'\x89PNG\r\n\x1a\n' + part(b'IHDR', struct.pack('>IIBBBBB', a.shape[1], a.shape[0], 8, kind, 0, 0, 0)) + part(b'IDAT', zlib.compress(raw, 6)) + part(b'IEND', b''))


made = [finish(crag(), 41), finish(strata(), 51)]
os.makedirs(OUT + '/test_output/small', exist_ok=True)
lit = []
for look, lean, level in made:
    n = np.stack([-(lean[..., 0] - .5) * 2 * STEEPEST, -(lean[..., 1] - .5) * 2 * STEEPEST, np.ones((H, W))], -1)
    n /= np.linalg.norm(n, axis=-1, keepdims=True)
    sun = np.array([-.5, .55, .65]) / np.linalg.norm([-.5, .55, .65])
    lit.append(np.clip((n @ sun)[..., None] * .75 + look[..., 2:3] * .35 + (look[..., 1:2] - .5) * .5 - .1, 0, 1).repeat(3, 2)[::-1])
save(OUT + '/test_output/small/crags.png', np.concatenate(lit)[::W // 1024, ::W // 1024])
if not SMALL:
    art = OUT + '/art/materials/'
    save(art + 'crag.png', np.concatenate([m[0] for m in made]))
    save(art + 'crag_lean.png', np.concatenate([m[1] for m in made]))
    few = 8 # 12.5 cm apart
    small = [blur(m[2], .22)[few // 2::few, few // 2::few] for m in made]
    save(art + 'crag_shape.png', np.concatenate(small))
print('Made')
