"""Grows the land around a map: plains, lakes, rivers, foothills, mountains and where forest stands.

Nothing here is drawn by hand. The land rises, rain gathers and cuts it, loose rock slides, and forest grows where the
soil is damp, sheltered and not too steep or high. Every STYLE is only a climate and a shape, so a new one needs no new rules.

Run from the project folder (about a minute for each; needs only numpy, which Blender brings along):
  blender -b --python-exit-code 1 --python tools/far_land/make_land.py -- alps
Another land of the same style, with its own peaks, gaps and lakes, is alps=23: any number gives a new one, called alps_23.
It writes art/far_land/<name>.far and .json, which scripts/map_kit/far_land.gd reads, and a picture from above for checking.
"""
import json
import os
import sys
import time
import zlib

import numpy as np

SIZE = 1024  # Points along each side.
REACH = 5000.0  # Metres from the middle to each side.

STYLES = {
    # peaks: degrees to the right of the front, metres away, how wide, how strongly it rises. They are the landmarks.
    # gaps: degrees, how wide, how much lower: where the eye can travel on.
    # lakes: degrees, metres away, how wide.
    # sites (optional): degrees, metres away, how wide: level ground, for a city or a road.
    # shore (optional): metres from the middle kept free of lakes, 330 unless a map brings a lake of its own and wants this one to go on from it.
    # ragged (optional): how broken the shores of lakes are, 1 unless said.
    # layers (optional): metres between hard beds of rock. The land then weathers into mesas, with walls and flat tops.
    # dry (optional): rivers are beds of sand.
    "alps": dict(seed=7, tall=1500.0, from_=1750.0, to=3300.0, steep=1.1, hills=0.075, treeline=470.0, snowline=640.0, wooded=0.66,
                 peaks=[(-24, 3000, 520, 2.3), (33, 3500, 600, 1.9), (80, 2900, 480, 1.5), (128, 3200, 560, 1.9), (-85, 3300, 560, 1.7), (-140, 3000, 520, 1.6)],
                 gaps=[(4, 13, 0.6), (105, 12, 0.4), (-115, 14, 0.4)],
                 lakes=[(5, 780, 560), (-48, 1150, 360), (150, 1050, 380)]),
    # One long lake between mountains, with the map on its southern shore.
    "lakeland": dict(seed=11, tall=1450.0, from_=1250.0, to=2900.0, steep=1.0, hills=0.12, treeline=480.0, snowline=620.0, wooded=0.7,
                     peaks=[(-34, 2500, 520, 2.2), (30, 2900, 560, 2.1), (-13, 4300, 640, 2.0), (12, 4500, 600, 1.7), (72, 2500, 520, 1.6), (-80, 2700, 520, 1.6), (140, 2700, 560, 1.5), (-145, 2600, 520, 1.6)],
                     gaps=[(0, 15, 0.85), (105, 13, 0.4), (-112, 13, 0.4)],
                     lakes=[(0, 640, 760), (-42, 760, 480), (44, 760, 460), (-9, 1400, 620), (5, 2000, 560), (-2, 2600, 520), (5, 3200, 460)], shore=0.0, ragged=0.5),
    "highland": dict(seed=19, tall=560.0, from_=900.0, to=3400.0, steep=0.55, hills=0.3, treeline=240.0, snowline=900.0, wooded=0.34,
                     peaks=[(-38, 2700, 800, 1.3), (22, 3400, 900, 1.6), (95, 3000, 800, 1.2), (170, 3100, 900, 1.3), (-110, 2900, 800, 1.2)],
                     gaps=[(-8, 16, 0.5)], lakes=[(-12, 900, 420), (60, 1500, 300), (-140, 1200, 340)]),
    "badlands": dict(seed=31, tall=640.0, from_=1500.0, to=3600.0, steep=0.7, hills=0.16, treeline=300.0, snowline=5000.0, wooded=0.0,
                     peaks=[(-40, 2500, 420, 1.5), (-52, 1500, 230, 0.75), (38, 2300, 380, 1.4), (50, 1350, 210, 0.7), (18, 4300, 700, 1.7), (-17, 4400, 760, 1.9), (90, 2600, 600, 1.3), (-100, 2400, 560, 1.4), (150, 2700, 600, 1.4), (-155, 2300, 520, 1.3)],
                     gaps=[(0, 24, 0.75)], lakes=[], sites=[(0, 2050, 1150), (0, 900, 800)], layers=95.0, dry=True),
}


def another(name, seed):
    """The same climate, but a new land: peaks all around, a few gaps between them, and lakes on the plain."""
    random = np.random.default_rng(seed)
    style = dict(STYLES[name], seed=seed)
    spread = lambda count: (np.arange(count) + random.uniform(-0.3, 0.3, count)) * 360 / count + random.uniform(0, 360)
    peaks = STYLES[name]["peaks"]
    style["peaks"] = [(float(a), *peaks[random.integers(len(peaks))][1:]) for a in spread(len(peaks))]
    style["gaps"] = [(float(a), float(random.uniform(11, 16)), float(random.uniform(0.4, 0.6))) for a in spread(3)]
    style["lakes"] = [(float(a), float(random.uniform(800, 1500)), float(random.uniform(300, 560))) for a in spread(3)]
    return style


def noise(random, size, cells, layers=1):
    """Smooth random hills from 0 to 1, `cells` across, with finer ones on top."""
    total, weight, sum_ = np.zeros((size, size), np.float32), 1.0, 0.0
    for _ in range(layers):
        grid = random.random((cells + 3, cells + 3)).astype(np.float32)
        at = np.linspace(0, cells, size, dtype=np.float32)
        i = at.astype(int)
        f = at - i
        f = f * f * f * (f * (f * 6 - 15) + 10)
        rows = grid[i] * (1 - f)[:, None] + grid[i + 1] * f[:, None]
        total += (rows[:, i] * (1 - f)[None] + rows[:, i + 1] * f[None]) * weight
        sum_ += weight
        weight *= 0.5
        cells *= 2
    return total / sum_


def blur(field, metres, size=SIZE):
    """Three box blurs, which together are as good as a round one."""
    half = max(int(round(metres / (2 * REACH / size))), 1)
    for axis in (0, 1):
        for _ in range(3):
            padded = np.pad(field, [(half + 1, half) if a == axis else (0, 0) for a in (0, 1)], mode="edge").astype(np.float64)
            summed = np.cumsum(padded, axis=axis)
            wide = 2 * half + 1
            field = (np.take(summed, range(wide, summed.shape[axis]), axis) - np.take(summed, range(0, summed.shape[axis] - wide), axis)) / wide
    return field.astype(np.float32)


def larger(field, size):
    at = np.linspace(0, field.shape[0] - 1, size)
    i = np.minimum(at.astype(int), field.shape[0] - 2)
    f = (at - i).astype(np.float32)
    rows = field[i] * (1 - f)[:, None] + field[i + 1] * f[:, None]
    return rows[:, i] * (1 - f)[None] + rows[:, i + 1] * f[None]


def smoothstep(a, b, x):
    x = np.clip((x - a) / (b - a), 0.0, 1.0)
    return x * x * (3 - 2 * x)


def places(size):
    at = np.linspace(-REACH, REACH, size, dtype=np.float32)
    x, z = np.meshgrid(at, at)
    return x, z, np.hypot(x, z), np.degrees(np.arctan2(x, -z))  # The front is -z, and degrees grow to the right.


def turned(angle, middle):
    return (angle - middle + 180) % 360 - 180


def rising(style, size):
    """How fast each place rises, and where water leaves the land."""
    random = np.random.default_rng(style["seed"])
    x, z, away, angle = places(size)
    wander = (noise(random, size, 5, 3) - 0.5) * 1300
    ring = smoothstep(style["from_"], style["to"], away + wander)
    ridge = 1 - np.abs(noise(random, size, 9, 3) * 2 - 1) * 1.6
    up = 0.022 + style["hills"] * smoothstep(500, 1900, away + wander) * noise(random, size, 14, 2) + ring * (0.22 + 0.75 * np.clip(ridge, 0, 1) ** 2)
    for middle, wide, less in style["gaps"]:
        up *= 1 - less * np.exp(-(turned(angle, middle) / wide) ** 2) * smoothstep(1200, 2200, away)
    for middle, far, wide, strong in style["peaks"]:
        px, pz = np.sin(np.radians(middle)) * far, -np.cos(np.radians(middle)) * far
        # Long and crooked, never round: a peak is the highest place of a ridge.
        dx, dz = x - px + (noise(random, size, 12, 2) - 0.5) * wide * 1.6, z - pz + (noise(random, size, 12, 2) - 0.5) * wide * 1.6
        lie = random.random() * np.pi
        long, short = dx * np.cos(lie) + dz * np.sin(lie), -dx * np.sin(lie) + dz * np.cos(lie)
        up += strong * np.exp(-(long / wide / 1.25) ** 2 - (short / wide / 0.7) ** 2)
    shore = (noise(random, size, 18, 4) - 0.5) * 3.4 * style.get("ragged", 1.0)
    lake = np.zeros((size, size), bool)
    for middle, far, wide in style["lakes"]:
        px, pz = np.sin(np.radians(middle)) * far, -np.cos(np.radians(middle)) * far
        lake |= 1 - np.hypot(x - px, z - pz) / wide + shore > 0.12
    lake &= away > style.get("shore", 330)
    hard = 0.75 + noise(random, size, 40, 3) * 0.55  # Hard rock stands steeper than soft.
    # Foothills lie gentler than the walls of high mountains.
    return up.astype(np.float32), lake, (hard * (0.42 + 0.58 * smoothstep(0.1, 0.75, up))).astype(np.float32)


def bent(field, seed, metres):
    """Pushes the land around a little, so nothing keeps the straight lines of the grid."""
    size = field.shape[0]
    random = np.random.default_rng(seed)
    row, column = np.mgrid[0:size, 0:size].astype(np.float32)
    far = metres * size / (2 * REACH)
    row = np.clip(row + (noise(random, size, 16, 3) - 0.5) * 2 * far, 0, size - 1.001)
    column = np.clip(column + (noise(random, size, 16, 3) - 0.5) * 2 * far, 0, size - 1.001)
    r, c = row.astype(int), column.astype(int)
    fr, fc = row - r, column - c
    return (field[r, c] * (1 - fc) + field[r, c + 1] * fc) * (1 - fr) + (field[r + 1, c] * (1 - fc) + field[r + 1, c + 1] * fc) * fr


def rain(height, up, out, hard, style, rounds, random):
    """Water gathers downhill, cuts the deeper the more there is of it, and no slope stands steeper than its rock allows."""
    size = height.shape[0]
    step = 2 * REACH / (size - 1)
    index = np.arange(size * size).reshape(size, size)
    ways = [(a, b) for a in (-1, 0, 1) for b in (-1, 0, 1) if a or b]
    lift = 45.0
    cut = lift / (style["tall"] * 0.17)
    water = None
    for _ in range(rounds):
        best = np.zeros((size, size), np.float32)
        into, far = index.copy(), np.full((size, size), step, np.float32)
        for a, b in ways:
            long = step * (a * a + b * b) ** 0.5
            # A little chance in the choice, or valleys would only run in eight directions.
            fall = (height - np.roll(height, (-a, -b), (0, 1))) / long * (0.8 + 0.4 * random.random((size, size), dtype=np.float32))
            better = (fall > best) & ~out
            best = np.where(better, fall, best)
            into = np.where(better, np.roll(index, (-a, -b), (0, 1)), into)
            far = np.where(better, long, far)
        to, far = into.ravel(), far.ravel()
        # How many steps each place lies from where its water ends.
        steps = (to != index.ravel()).astype(np.int32)
        jump = to.copy()
        while True:
            more = steps[jump]
            if not more.any():
                break
            steps += more
            jump = jump[jump]
        order = np.argsort(steps, kind="stable")
        ends = np.cumsum(np.bincount(steps))
        water = np.full(size * size, step * step, np.float64)
        for level in range(len(ends) - 1, 0, -1):
            these = order[ends[level - 1]:ends[level]]
            np.add.at(water, to[these], water[these])
        flat = (height + up * lift).ravel().astype(np.float64)
        flat[out.ravel()] = 0.0
        share = cut * np.sqrt(water) / far
        most = (style["steep"] * hard).ravel() * far
        for level in range(1, len(ends)):
            these = order[ends[level - 1]:ends[level]]
            below = flat[to[these]]
            flat[these] = np.minimum((flat[these] + share[these] * below) / (1 + share[these]), below + most[these])
        height = flat.reshape(size, size).astype(np.float32)
    return height, water.reshape(size, size)


def settled(height, most, rounds=60):
    """Rain cuts one valley at a time, which can leave a wall between two of them. Here it crumbles into a slope."""
    step = 2 * REACH / (height.shape[0] - 1)
    for _ in range(rounds):
        for a, b in ((0, 1), (1, 0), (0, -1), (-1, 0), (1, 1), (-1, -1), (1, -1), (-1, 1)):
            height = np.minimum(height, np.roll(height, (a, b), (0, 1)) + most * step * (a * a + b * b) ** 0.5)
    return height


def seen_from_middle(height):
    """1 where someone in the middle, up to about 40 metres above the plain, can see the tops of trees."""
    spokes, rings = 3072, 1400
    angle = np.linspace(0, 2 * np.pi, spokes, endpoint=False)
    away = np.linspace(200, REACH * 1.40, rings)
    column = np.clip(((np.outer(away, np.cos(angle)) + REACH) / (2 * REACH) * (SIZE - 1)).round().astype(int), 0, SIZE - 1)
    row = np.clip(((np.outer(away, np.sin(angle)) + REACH) / (2 * REACH) * (SIZE - 1)).round().astype(int), 0, SIZE - 1)
    seen = np.zeros((SIZE, SIZE), np.float32)
    for eye in (75.0, 110.0):
        rise = (height[row, column] - eye) / away[:, None]
        highest = np.maximum.accumulate(rise, axis=0)
        free = (height[row, column] + 22 - eye) / away[:, None] >= highest
        seen[row[free], column[free]] = 1.0
    return (blur(seen, 15) > 0.08).astype(np.float32)


def grow(name):
    began = time.time()
    kind, _, seed = name.partition("=")
    style = another(kind, int(seed)) if seed else STYLES[kind]
    name = name.replace("=", "_")
    random = np.random.default_rng(style["seed"] + 100)
    height = None
    for size, rounds in ((256, 60), (512, 28), (SIZE, 14)):
        up, lake, hard = rising(style, size)
        out = lake.copy()
        out[0], out[-1], out[:, 0], out[:, -1] = True, True, True, True
        start = random.random((size, size)).astype(np.float32)
        height = start * 5 if height is None else larger(bent(height, style["seed"] + size, 420 if size < SIZE else 170), size) + start * 1.5
        height, water = rain(height, up, out, hard, style, rounds, random)
        print("LAND", name, size, "highest", round(float(height.max())), "after", round(time.time() - began, 1), "s")
    x, z, away, _ = places(SIZE)
    cell = 2 * REACH / (SIZE - 1)
    height *= style["tall"] / np.quantile(height, 0.9995)
    height = settled(height, hard * style["steep"] * 1.45)
    if "layers" in style:
        # Soft rock between hard beds wears back, so slopes turn into walls and benches. Beds dip a little across the land.
        thick = style["layers"]
        dip = (noise(random, SIZE, 4, 2) - 0.5) * thick * 1.2
        bed = np.maximum(height + dip, 0) / thick
        part = bed - np.floor(bed)
        benches = (np.floor(bed) + part * 0.2 + smoothstep(0.45, 0.86, part) * 0.8) * thick - dip
        # Not every bed is equally hard everywhere: some walls crumble into slopes, so no step runs on without end.
        firm = 0.25 + 0.75 * smoothstep(0.38, 0.6, noise(random, SIZE, 22, 3))
        height = height + (np.maximum(benches, 0) - height) * smoothstep(thick * 0.35, thick * 0.7, height) * firm
    for middle, far, wide in style.get("sites", []):
        px, pz = np.sin(np.radians(middle)) * far, -np.cos(np.radians(middle)) * far
        level = 1 - smoothstep(wide * 0.75, wide * 1.25, np.hypot(x - px, z - pz) + (noise(random, SIZE, 14, 3) - 0.5) * wide * 0.5)
        height = height + (6 - height) * level
    # Rivers fill the bottom of their valleys with gravel and soil, wider the more water they carry.
    stream = smoothstep(11.5, 15.0, np.log(water))
    floor = np.clip(blur(stream.astype(np.float32), 45) * 2.2, 0, 1)
    height = height * (1 - floor * 0.75) + np.minimum(blur(height, 45), height + 6) * floor * 0.75
    swell = noise(random, SIZE, 26, 3) * 9 * smoothstep(0, 220, blur((~lake).astype(np.float32), 90) * 220)
    height += swell * (1 - floor) + 1.2
    deep = blur(lake.astype(np.float32), 18)
    height = np.where(deep > 0.5, -8 * (deep - 0.5) * 2, height * np.clip((0.5 - deep) * 2.4, 0.02, 1))

    slope_z, slope_x = np.gradient(blur(height, 6), cell)
    upness = 1 / np.sqrt(1 + slope_x ** 2 + slope_z ** 2)
    hollow = np.zeros_like(height)
    for metres, deepness in ((35, 9), (110, 32), (330, 100)):
        hollow += np.clip((blur(height, metres) - height) / deepness, -1, 1) / 3
    river = smoothstep(0.16, 0.42, blur((water > 0.7e6).astype(np.float32), 10)) * (height < 300) * (deep < 0.5)

    # Forest: damp and sheltered soil, below the treeline, off steep rock. Wide clearings keep it from being one carpet.
    slope = np.hypot(*np.gradient(blur(height, 30), cell))
    damp = blur(smoothstep(8, 14, np.log(water)).astype(np.float32), 55)
    likes = damp * 1.0 + hollow * 0.55 + noise(random, SIZE, 15, 2) * 1.7 + noise(random, SIZE, 60, 2) * 0.45
    line = style["treeline"] * (0.78 + 0.44 * noise(random, SIZE, 50, 3)) + hollow * 90
    may = (height > 2.5) & (deep < 0.35) & (height < line) & (slope < 1.05) & (river < 0.3)
    cover = (likes > np.quantile(likes[may & (away < 4000)], 1 - style["wooded"])) & may & (style["wooded"] > 0)
    cover = smoothstep(0.35, 0.65, blur(cover.astype(np.float32), 16)) * (height > 1.5) * (river < 0.4)  # No specks, no pinholes.

    def byte(field):
        return np.clip(np.nan_to_num(field) * 255, 0, 255).round().astype(np.uint8)

    first = np.stack([byte(-slope_x * upness * 0.5 + 0.5), byte(-slope_z * upness * 0.5 + 0.5), byte(hollow * 0.5 + 0.5), byte(river)], -1)
    second = np.stack([byte(cover), byte(damp), byte(blur(cover, 60)), byte(seen_from_middle(height))], -1)
    folder = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..")
    with open(os.path.join(folder, "art", "far_land", name + ".far"), "wb") as file:
        file.write(zlib.compress(height.astype("<f2").tobytes() + first.tobytes() + second.tobytes(), 9))
    with open(os.path.join(folder, "art", "far_land", name + ".json"), "w", newline="\n") as file:
        json.dump({"size": SIZE, "reach": REACH, "treeline": style["treeline"], "snowline": style["snowline"], "dry": style.get("dry", False)}, file)
    look(name, height, slope_x * upness, slope_z * upness, upness, cover, river, deep, os.path.join(folder, "test_output"))
    print("LAND", name, "done in", round(time.time() - began, 1), "s; forest", round(float(cover[away < 3000].mean()), 2), "lake", round(float((deep > 0.5)[away < 1500].mean()), 2))


def look(name, height, nx, nz, ny, cover, river, deep, folder):
    try:
        import bpy
    except ImportError:
        return
    light = np.clip((-nx * -0.5 - nz * 0.5 + ny * 0.7), 0, 1)[..., None] ** 1.3
    color = np.where((ny < 0.78)[..., None], [0.5, 0.45, 0.45], [0.5, 0.65, 0.3])
    color = np.where((height > 640)[..., None] & (ny > 0.6)[..., None], [0.95, 0.95, 1.0], color)
    color = color * (1 - cover[..., None]) + np.array([0.13, 0.3, 0.2]) * cover[..., None]
    color = color * light * 1.2
    color = np.where(((river > 0.4) | (deep > 0.5))[..., None], [0.25, 0.45, 0.65], color)
    picture = bpy.data.images.new("land", SIZE, SIZE)
    picture.pixels.foreach_set(np.dstack([np.clip(color, 0, 1), np.ones((SIZE, SIZE))])[::-1].astype(np.float32).ravel())
    os.makedirs(folder, exist_ok=True)
    picture.filepath_raw = os.path.join(folder, "far_land_%s.png" % name)
    picture.file_format = "PNG"
    picture.save()


if __name__ == "__main__":
    wanted = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else [a for a in sys.argv[1:] if a in STYLES]
    for one in wanted or STYLES:
        grow(one)
