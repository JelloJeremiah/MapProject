"""Makes what walls and stone floors are built of: plaster, clay, cut blocks, fieldstone, brick and flagstones.
They are the last layers of art/materials/surface.png (height, roughness, tint, openness) and bumps.png, after the ones
from make_materials.gd. Everything repeats seamlessly, and real sizes are used throughout: heights are in metres.

  python make_walls.py <project folder>           writes the game's files (needs only NumPy and OpenCV), then import the project
  python make_walls.py <project folder> small     only the preview, test_output/small/walls_kit.jpg

Joints lie below JOINT of the full height: the shader paints everything down there as mortar."""
import sys, os
import numpy as np
sys.path.append(os.environ.get('OPENCV_FOLDER', 'D:/ComfyUI-3D/opencv'))
import cv2

SIZE = 1024
FIRST = 11      # layers made by make_materials.gd
# Metres each picture covers and how deep it goes. The same numbers as SURFACE_WIDTH and SURFACE_RELIEF in paint_surface.gdshaderinc.
WIDTH = dict(plaster=3.0, clay=2.4, blocks=2.4, fieldstone=2.0, brick=2.0, flags=3.0)
RELIEF = dict(plaster=.006, clay=.012, blocks=.016, fieldstone=.035, brick=.012, flags=.012)
JOINT = .3

Y, X = np.mgrid[0:SIZE, 0:SIZE].astype(np.float32) / SIZE
FY, FX = np.fft.fftfreq(SIZE, 1 / SIZE)[:, None], np.fft.rfftfreq(SIZE, 1 / SIZE)[None]


def step(a, b, x):
    q = np.clip((x - a) / (b - a), 0, 1)
    return q * q * (3 - 2 * q)


def noise(seed, low, high, soft=1.2, across=1., up=1.):
    """Cloudy noise from `low` to `high` lumps across the picture, about -1 to 1. A higher `soft` keeps less of the fine part."""
    f = np.sqrt((FX * across) ** 2 + (FY * up) ** 2)
    keep = np.where(f > 0, np.maximum(f, 1e-6) ** -soft, 0) * np.exp(-(f / high) ** 2) * (1 - np.exp(-(f / low) ** 4))
    out = np.fft.irfft2(np.fft.rfft2(np.random.default_rng(seed).standard_normal((SIZE, SIZE))) * keep, (SIZE, SIZE))
    return np.clip(out / out.std() * .42, -1, 1).astype(np.float32)


def blur(a, wide):
    return np.fft.irfft2(np.fft.rfft2(a) * np.exp(-(FX ** 2 + FY ** 2) * (np.pi * wide / SIZE) ** 2 * 2), (SIZE, SIZE))


def bent(a, seed, far, lumps=6):
    """Moves a picture about by up to `far` of its width."""
    dx, dy = noise(seed, 1, lumps) * far * SIZE, noise(seed + 1, 1, lumps) * far * SIZE
    return cv2.remap(a.astype(np.float32), (X * SIZE + dx).astype(np.float32) % SIZE, (Y * SIZE + dy).astype(np.float32) % SIZE, cv2.INTER_LINEAR, borderMode=cv2.BORDER_WRAP)


def cells(points, weight=None, squash=1.):
    """For each dot: whose stone it is, and how far to that stone's edge (as a share of the picture)."""
    n = len(points)
    weight = np.zeros(n) if weight is None else weight
    all_ = np.concatenate([points + (a, b) for a in (-1, 0, 1) for b in (-1, 0, 1)])
    near = ((all_ > -.3) & (all_ < 1.3)).all(1)
    who = np.tile(np.arange(n), 9)[near]
    all_, w = all_[near] * (1, squash), np.tile(weight, 9)[near]
    half = SIZE // 2
    y, x = np.mgrid[0:half, 0:half].astype(np.float32) / half
    at = np.stack([x.ravel(), y.ravel() * squash], 1)
    mine, edge = np.empty(len(at), int), np.empty(len(at), np.float32)
    for part in np.array_split(np.arange(len(at)), 32):
        d = ((at[part, None] - all_[None]) ** 2).sum(-1) - w
        some = np.argpartition(d, 9, axis=1)[:, :9]
        ds = np.take_along_axis(d, some, 1)
        first = ds.argmin(1)
        i = some[np.arange(len(part)), first]
        apart = np.linalg.norm(all_[some] - all_[i][:, None], axis=2)
        gap = np.where(apart > 0, (ds - ds.min(1)[:, None]) / np.maximum(2 * apart, 1e-6), 9)
        mine[part], edge[part] = who[i], gap.min(1)
    big = cv2.copyMakeBorder(edge.reshape(half, half), 2, 2, 2, 2, cv2.BORDER_WRAP)
    big = cv2.resize(big, None, fx=2, fy=2, interpolation=cv2.INTER_LINEAR)[4:-4, 4:-4]
    return cv2.resize(mine.reshape(half, half).astype(np.float32), (SIZE, SIZE), interpolation=cv2.INTER_NEAREST).astype(int), big


def cracks(seed, count, wide, shown):
    """Hairlines in some places only: 1 in the crack."""
    _, edge = cells(np.random.default_rng(seed).random((count, 2)))
    line = 1 - step(wide * .3, wide, bent(edge, seed + 5, .03, 14))
    return line * step(-.05, .25, noise(seed + 9, 1, 5) + shown)


def laid(rows, cuts, wide, seed, wob, corner):
    """Stones in rows. `rows` are the edges of the rows and `cuts` each row's upright joints, both as shares of the picture.
    Gives whose stone, metres to its edge, and the place within it from -1 to 1."""
    x = (X + noise(seed, 3, 40) * wob / wide) % 1
    y = (Y + noise(seed + 1, 3, 40) * wob / wide) % 1
    row = np.clip(np.searchsorted(rows, y, 'right') - 1, 0, len(rows) - 2)
    who, a, b = np.zeros((SIZE, SIZE), int), np.zeros((SIZE, SIZE)), np.zeros((SIZE, SIZE))
    left, right = np.zeros((SIZE, SIZE)), np.zeros((SIZE, SIZE))
    begin = 0
    for r in range(len(rows) - 1):
        on = row == r
        c = np.sort(cuts[r])
        edges = np.r_[c[-1] - 1, c, c[0] + 1]
        k = np.searchsorted(edges, x[on], 'right') - 1
        left[on], right[on] = x[on] - edges[k], edges[k + 1] - x[on]
        who[on] = begin + (k - 1) % len(c)
        begin += len(c)
    low, high = y - rows[row], rows[row + 1] - y
    dx, dy = np.minimum(left, right) * wide, np.minimum(low, high) * wide
    a, b = (left - right) / (left + right), (low - high) / (low + high)
    round_ = corner - np.hypot(np.maximum(corner - dx, 0), np.maximum(corner - dy, 0))
    return who, np.where((dx < corner) & (dy < corner), round_, np.minimum(dx, dy)), a, b


# --- The materials. Each gives [height in metres, roughness, tint], where a tint of 0 leaves the color as it is ---

def plaster():
    """Thin lime plaster, skimmed on by hand: every pull of the trowel overlaps the last and leaves a crisp edge."""
    rng = np.random.default_rng(1)
    skim, shade = np.zeros((SIZE, SIZE)), np.zeros((SIZE, SIZE))
    ragged = noise(2, 8, 70, .9)
    for _ in range(330):
        long_, wide, turn, bow = rng.uniform(.10, .23) * SIZE, rng.uniform(.028, .055) * SIZE, rng.normal(.35, .75), rng.uniform(-.5, .5)
        far = int(long_ + wide) + 4
        cy, cx = rng.integers(0, SIZE, 2)
        y, x = np.mgrid[-far:far, -far:far].astype(np.float32)
        rows, cols = (np.arange(-far, far) + cy) % SIZE, (np.arange(-far, far) + cx) % SIZE
        u, v = (x * np.cos(turn) + y * np.sin(turn)) / long_, (y * np.cos(turn) - x * np.sin(turn)) / wide
        v = v + bow * u * u * 2 + ragged[np.ix_(rows, cols)] * .22
        # Pressed hard at one edge (crisp), let go at the other three (soft).
        on = step(1, .93, v) * step(-1.1, -.3, v) * step(1, .6, np.abs(u) + ragged[np.ix_(rows, cols)] * .12)
        a = on * rng.uniform(.55, .95)
        skim[np.ix_(rows, cols)] = skim[np.ix_(rows, cols)] * (1 - a) + (rng.normal(0, .5) + v * .75) * a
        shade[np.ix_(rows, cols)] = shade[np.ix_(rows, cols)] * (1 - a) + rng.normal(0, 1) * a
    swell, fine = noise(3, 1, 5, 1.5), noise(6, 60, 300, .4)
    line = np.maximum(cracks(7, 9, .0016, .05), cracks(8, 40, .0010, -.22) * .7)
    high = swell * .0010 + skim * .0016 + fine * .00014 - line * .0030
    return high, .9 - skim * .05, swell * .05 + skim * .045 + shade * .048 + fine * .02 - line * .36


def clay():
    """Mud and straw, patted smooth: thumb-soft lumps, bits of straw, small pits, drying cracks."""
    lumps, hand, fine = noise(11, 2, 9, 1.4), noise(12, 7, 26, 1.0), noise(13, 60, 320, .4)
    rng = np.random.default_rng(14)
    straw = np.zeros((SIZE * 2, SIZE * 2), np.float32)
    for _ in range(620):
        at, turn, long_ = rng.random(2) * SIZE * 2, rng.normal(0, .9), rng.uniform(14, 46)
        for ox in (-SIZE * 2, 0, SIZE * 2):
            for oy in (-SIZE * 2, 0, SIZE * 2):
                a = at + (ox, oy)
                b = a + (np.cos(turn) * long_, np.sin(turn) * long_)
                if max(a.max(), b.max()) > 0 and min(a.min(), b.min()) < SIZE * 2:
                    cv2.line(straw, tuple(int(v) for v in a), tuple(int(v) for v in b), float(rng.uniform(.4, 1)), 3, cv2.LINE_AA)
    straw = cv2.resize(straw, (SIZE, SIZE), interpolation=cv2.INTER_AREA)
    pit = step(.68, .95, noise(15, 24, 90, .5)) * step(.0, .4, noise(16, 2, 6))
    line = cracks(17, 16, .0016, .02)
    high = lumps * .0032 + hand * .0014 + fine * .0003 + straw * .0008 - pit * .0026 - line * .0042
    return high, .96 + straw * -.08, lumps * .09 + hand * .05 + fine * .05 + straw * .20 - pit * .09 - line * .30


def stones(who, edge, joint, soft, seed, spread):
    """What all masonry shares: how far each dot is up out of the joint, and each stone's own shade and height."""
    r = np.random.default_rng(seed)
    count = who.max() + 1
    chip = noise(seed + 1, 14, 120, .8)
    up = step(joint * .5, joint * .5 + soft, edge - np.maximum(chip, 0) * soft * .55)
    return up, (r.normal(0, spread, count))[who], r.random(count)[who], step(joint * .5 + soft * 3, joint * .5, edge)


def blocks():
    """Dressed stone: level rows, blocks of different lengths, faces worked with a chisel."""
    rng = np.random.default_rng(21)
    tall = np.array([.30, .26, .33, .28, .31, .27, .34, .31])
    rows = np.r_[0, np.cumsum(tall / tall.sum())]
    cuts, last = [], np.array([9.])
    for _ in tall:      # joints never stand right above each other
        for _ in range(400):
            w = rng.uniform(.75, 1.5, rng.integers(4, 6))
            c = (np.cumsum(w / w.sum()) + rng.random()) % 1
            if np.abs((c[:, None] - last[None] + .5) % 1 - .5).min() > .035:
                break
        cuts.append(c)
        last = c
    who, edge, a, b = laid(rows, cuts, 2.4, 22, .004, .022)
    up, shade, tall_, rim = stones(who, edge, .012, .010, 23, .10)
    broad, fine, mortar = noise(25, 3, 20, 1.2), noise(26, 40, 300, .5), noise(27, 20, 200, .6)
    chisel = noise(28, 24, 160, .5, .5, 1.6)
    pit = step(.7, .98, noise(29, 18, 70, .6)) * step(-.1, .4, noise(30, 2, 9))
    face = .0105 + tall_ * .0025 + broad * .0014 + chisel * .0006 + fine * .0003 - pit * .0024 - (a ** 4 + b ** 4) * .0008
    high = face * up + (.0016 + mortar * .0010) * (1 - up)
    return high, .86 + fine * .05 - broad * .04, (shade + broad * .10 + chisel * .06 + fine * .04 - pit * .09 + rim * .05) * up + mortar * .10 * (1 - up)


def fieldstone():
    """Rough stones as they came out of the field, big and small, fitted together and bedded in mortar."""
    rng = np.random.default_rng(31)
    points = rng.random((74, 2))
    for _ in range(14):      # spread out, or some would be slivers
        d = (points[:, None] - points[None] + .5) % 1 - .5
        far = np.linalg.norm(d * (1, 1.5), axis=2) + np.eye(len(points))
        points = (points + (d / far[..., None] * np.maximum(.105 - far, 0)[..., None]).sum(1) * .35) % 1
    who, edge = cells(points, rng.uniform(0, .0042, len(points)), 1.45)
    edge = (edge + noise(32, 6, 34, 1.0) * .0032) * 2.0
    up, shade, tall_, rim = stones(who, edge, .020, .022, 33, .15)
    dome = np.sqrt(np.clip(edge / .075, 0, 1))
    lumps, fine, mortar = noise(35, 5, 40, 1.1), noise(36, 40, 300, .5), noise(37, 16, 200, .7)
    high = (.012 + dome * .012 + tall_ * .007 + lumps * .0032 + fine * .0004) * up + (.0045 + mortar * .0022) * (1 - up)
    return high, .88 + fine * .05 - lumps * .05, (shade + lumps * .13 + fine * .05) * up + mortar * .12 * (1 - up)


def brick():
    """Hand-made bricks in running bond, no two alike, some burnt dark."""
    n, m = 24, 8
    rng = np.random.default_rng(41)
    cuts = [(np.arange(m) / m + (r % 2) * .5 / m + rng.normal(0, .0016, m)) % 1 for r in range(n)]
    who, edge, a, b = laid(np.linspace(0, 1, n + 1), cuts, 2.0, 42, .0028, .007)
    up, shade, tall_, rim = stones(who, edge, .010, .0045, 43, .13)
    burnt = (np.random.default_rng(44).random(n * m) < .12)[who]
    broad, fine, mortar = noise(45, 4, 30, 1.1), noise(46, 60, 320, .4), noise(47, 24, 220, .6)
    pit = step(.5, .72, noise(48, 40, 140, .5))
    high = (.0082 + tall_ * .0024 + broad * .0008 + fine * .0003 - pit * .0016) * up + (.0014 + mortar * .0009) * (1 - up)
    return high, .9 + fine * .05, (shade - burnt * .20 + broad * .09 + fine * .05 - pit * .12) * up + mortar * .11 * (1 - up)


def flags():
    """Big floor slabs, worn smooth where people walk, with dirt in the joints."""
    rng = np.random.default_rng(51)
    tall = np.array([.62, .46, .70, .54, .68])
    rows = np.r_[0, np.cumsum(tall / tall.sum())]
    cuts, last = [], np.array([9.])
    for _ in tall:
        for _ in range(400):
            w = rng.uniform(.6, 1.4, rng.integers(4, 6))
            c = (np.cumsum(w / w.sum()) + rng.random()) % 1
            if np.abs((c[:, None] - last[None] + .5) % 1 - .5).min() > .04:
                break
        cuts.append(c)
        last = c
    who, edge, a, b = laid(rows, cuts, 3.0, 52, .010, .035)
    up, shade, tall_, rim = stones(who, edge, .014, .012, 53, .09)
    worn, fine, dirt = noise(55, 2, 14, 1.3), noise(56, 40, 300, .5), noise(57, 20, 200, .6)
    line = cracks(58, 7, .0012, -.10)
    high = (.0085 + tall_ * .0016 + worn * .0012 + fine * .0002 - line * .0035) * up + (.0012 + dirt * .0008) * (1 - up)
    return high, .76 + fine * .05 - worn * .10, (shade + worn * .10 + fine * .04 - line * .28) * up + dirt * .10 * (1 - up)


def finish(name, high, rough, tint):
    low, top = np.quantile(high, .001), np.quantile(high, .999)
    if name not in ('plaster', 'clay'):
        low = 0.      # so mortar stays below JOINT
        assert np.quantile(high / top, .02) < JOINT
    share = np.clip((high - low) / (top - low), 0, 1)
    dot = WIDTH[name] / SIZE
    lean = [(np.roll(high, 1, k) - np.roll(high, -1, k)) / (2 * dot) for k in (1, 0)]
    long_ = np.sqrt(1 + lean[0] ** 2 + lean[1] ** 2)
    hollow = np.maximum(blur(share, 7) - share, 0) * .9 + np.maximum(blur(share, 24) - share, 0) * .5
    if name in ('plaster', 'clay'):
        hollow *= .45      # too shallow to gather much shade
    tint = np.clip(.5 + (tint - tint.mean()), 0, 1)
    surface = np.stack([share, np.clip(rough, 0, 1), tint, np.clip(1 - hollow, 0, 1)], -1)
    bumps = np.stack([lean[0] / long_ * .5 + .5, lean[1] / long_ * .5 + .5, np.ones_like(high), np.ones_like(high)], -1)
    return [np.clip(p * 255 + .5, 0, 255).astype(np.uint8) for p in (surface, bumps)]


def preview(path, made):
    colors = dict(plaster='cfc0a0', clay='c89a6a', blocks='9a9288', fieldstone='9a9288', brick='8e5644', flags='928a80')
    tiles = []
    for name, (surface, bumps) in made.items():
        s, n = surface / 255., bumps[..., :2] / 127.5 - 1
        c = np.array([int(colors[name][i:i + 2], 16) / 255 for i in (4, 2, 0)])
        k = c * (1 + (s[..., 2:3] - .5) * 1.2)
        if name not in ('plaster', 'clay'):
            k = np.where(s[..., :1] < JOINT, np.array([.56, .62, .66]) * (1 + (s[..., 2:3] - .5)), k)
        light = np.clip(.72 - n[..., 0] * .5 - n[..., 1] * .5, 0, 1.6)
        tiles.append(cv2.resize((k * (light * (.5 + .5 * s[..., 3]))[..., None]).astype(np.float32), (600, 600), interpolation=cv2.INTER_AREA))
    cv2.imwrite(path, np.clip(np.vstack([np.hstack(tiles[:3]), np.hstack(tiles[3:])]) * 255, 0, 255).astype(np.uint8))


if __name__ == '__main__':
    project = sys.argv[1]
    made = {name: finish(name, *globals()[name]()) for name in WIDTH}
    os.makedirs(project + '/test_output/small', exist_ok=True)
    preview(project + '/test_output/small/walls_kit.jpg', made)
    if 'small' not in sys.argv:
        for part, title in enumerate(('surface', 'bumps')):
            path = f'{project}/art/materials/{title}.png'
            old = cv2.imread(path, cv2.IMREAD_UNCHANGED)[:FIRST * SIZE]      # the other layers stay exactly as they are
            new = np.concatenate([one[part] for one in made.values()])[..., [2, 1, 0, 3]]
            cv2.imwrite(path, np.concatenate([old, new]))
    print('Made', ', '.join(made), '(preview only)' if 'small' in sys.argv else '')
