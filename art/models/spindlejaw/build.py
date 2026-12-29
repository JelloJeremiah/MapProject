"""Spindlejaw, a huge monster of 3 by 3 squares: a hunched body on four stilt legs, an eyeless mask with a needle grin under a wrinkled cowl,
two ringed spikes on stalks, and patches of glowing golden cells. It follows a painting Cinnjamin chose (see ASSETS.md) closely in its
cowl, black mask, grin and claws; the body, the legs and all the details are our own.

Run it inside Blender (5.3), in this order, after PROJECT = r"<project>". Each works in a scene of its own called "Spindlejaw":
    exec(open(r"<project>/art/models/spindlejaw/build.py").read())    shape, skeleton and weights (seconds)
    exec(open(r"<project>/art/models/spindlejaw/moves.py").read())    the moves
    exec(open(r"<project>/art/models/spindlejaw/finish.py").read())   paints paint.png and saves body.glb (about a minute)

Everything here is measured as x right, y forward, z up, in metres, at the size it has in the game.
"""
import math
import os
import random
import numpy as np

exec(compile(open(os.path.join(PROJECT, "art", "models", "creature_kit.py"), encoding="utf8").read(), "creature_kit", "exec"))

# --- Taste ---
# Black, with the gold of its blood: ichor, a thick stuff made from the blood of gods. It swells in the cells, seeps through
# cracks in the hide (finish.py) and hangs in strands from the jaws.
HIDE = (0.030, 0.027, 0.036)
HIDE_DARK = (0.014, 0.012, 0.018)
SHELL = (0.056, 0.051, 0.064)
SHELL_EDGE = (0.17, 0.115, 0.045)
BONE = (0.36, 0.28, 0.15)
TOOTH = (0.70, 0.60, 0.40)
GUM = (0.52, 0.25, 0.035)
CELL = (1.0, 0.56, 0.07)
CELL_DEEP = (0.42, 0.15, 0.012)
CELL_SIZE = 0.064
HEAD_TILT = 20           # How far the head hangs, in degrees.
# Each leg: hip, knee, ankle and tip, for the right side. The first pair is in front.
LEGS = [((0.40, 0.12, 2.28), (1.28, 0.62, 3.10), (1.78, 1.12, 1.02), (1.72, 1.28, 0.0)),
        ((0.42, -0.62, 2.20), (1.30, -1.10, 2.96), (1.86, -1.62, 1.00), (1.80, -1.74, 0.0))]

rng = random.Random(5)
made = Build()


def cells(form, t, a, long, wide, bones, seed=0, lift=0.0):
    """A patch of swollen, glowing cells, packed like fish eggs, big in the middle and small at the rim."""
    stray = random.Random(seed)
    middle, along, around = form.at(t, a), form.long, max(form.size(form.wide, t), form.size(form.tall, t))
    step = CELL_SIZE * 1.62
    rows = int(long / step) + 1
    columns = int(wide / step) + 1
    for row in range(-rows, rows + 1):
        for column in range(-columns, columns + 1):
            x = (column + (row % 2) * 0.5) * step + stray.uniform(-0.012, 0.012)
            y = row * step * 0.87 + stray.uniform(-0.012, 0.012)
            far = math.hypot(y / long, x / wide) + stray.uniform(-0.12, 0.12)
            if far > 1.0:
                continue
            size = CELL_SIZE * lerp(1.12, 0.55, far ** 1.5) * stray.uniform(0.7, 1.2)
            here_t, here_a = t + y / along, a + x / around
            base, out = form.at(here_t, here_a, lift - 0.004), form.out(here_t, here_a)
            side = unit(np.cross(out, V(0.31, 0.77, 0.55)))
            other = np.cross(out, side)
            dome = []
            for i in range(4):
                p = i / 3 * math.pi / 2 * 0.97
                dome.append([base + (side * math.cos(q) + other * math.sin(q)) * size * math.cos(p) + out * math.sin(p) * size * 0.42 for q in np.linspace(0, math.tau, 12)[:-1]])
            pale = stray.uniform(0.6, 1.0) * lerp(1.0, 0.55, far)
            weight = bones(here_t) if callable(bones) else bones
            made.is_glowing = True
            made.grid(dome, lambda v, u: (mix(CELL_DEEP, CELL, smooth(0.05, 0.9, v) * pale), 0.75), weight, caps=(False, True))
            made.is_glowing = False


def spike(control, thick, bones, tip=SHELL_EDGE, base=SHELL, around=9, steps=12, squash=0.8, shine=0.8):
    turn = rng.uniform(0, 6)

    def radius(v, angle):
        return (thick * (1 - v) ** 0.8 + 0.002) * (1 + 0.08 * math.cos(angle * 3 + turn) + 0.05 * math.sin(v * 40) * (1 - v)) * (1 + 0.3 * smooth(0.12, 0, v))
    made.tube(bezier(control, steps), radius, around, lambda v, u: (mix(base, tip, smooth(0.15, 0.95, v)), shine), bones, squash=squash)


def plate(form, t0, t1, spread, lift0, lift1, bones, thick=0.03, keel=0.0, along=9, across=32, ragged=0.02, turn=0.0, flutes=0.0):
    """A shell over a form, from t0 (tucked in) to t1 (standing out)."""
    rows = []
    for j in range(across + 1):
        c = j / across * 2 - 1
        a = c * math.radians(spread) + turn
        end = t1 - (t1 - t0) * 0.30 * abs(c) ** 3 - ragged * abs(math.sin(c * 13 + t0 * 20)) - ragged * 0.6 * math.sin(c * 31)
        outer, inner = [], []
        for i in range(along + 1):
            s = i / along
            t = lerp(t0, end, s)
            lift = lerp(lift0, lift1, s ** 1.5) + 0.03 * math.sin(math.pi * s) + keel * math.exp(-((a - turn) / 0.18) ** 2) * math.sin(math.pi * min(0.25 + s * 0.6, 1))
            lift += 0.008 * math.sin(a * 9 + t * 30)
            lift += flutes * abs(math.sin(a * 3.6)) * smooth(0.15, 0.8, s)  # Folds that fan out, like a cowl.
            thin = 1 - 0.85 * smooth(0.86, 1.0, abs(c))
            outer.append(form.at(t, a, lift * thin + 0.01))
            inner.append(form.at(t, a, (lift - thick) * thin))
        rows.append(outer + inner[::-1])
    count = 2 * (along + 1)

    def paint(v, u):
        spot = u * count
        if spot > along + 0.5:
            return HIDE_DARK, 0.1
        s = spot / along
        edge = max(smooth(0.86, 1.0, s), 0.7 * smooth(0.92, 1.0, abs(v * 2 - 1)))
        return mix(mix(SHELL, HIDE, 0.5 + 0.5 * math.sin(v * 21 + s * 5)), SHELL_EDGE, edge * 0.6), 0.85
    made.grid(rows, paint, bones)


def drip(spot, long, thick, bones):
    """Ichor hanging in a strand: wide where it clings, thin in the middle, with a heavy drop at its end."""
    spot = V(*spot)
    lean = V(rng.uniform(-0.03, 0.03), rng.uniform(-0.03, 0.03), 0) * long * 4
    path = bezier([spot + V(0, 0, 0.02), spot - V(0, 0, long * 0.4), spot - V(0, 0, long) + lean], 16)

    def radius(v, angle):
        drop = math.exp(-((v - 0.90) / 0.075) ** 2)
        return thick * (0.95 * (1 - v) ** 3 + 0.20 + 0.85 * drop) * (1 - smooth(0.95, 1.0, v) * 0.95)
    made.is_glowing = True
    made.tube(path, radius, 9, lambda v, u: (mix(CELL_DEEP, CELL, 0.45 + 0.55 * smooth(0.3, 0.95, v)), 1.0), bones)
    made.is_glowing = False


# --- The body: a tail stump, a belly, a high hunch, and a neck that dips to the head ---
SPINE = bezier([(0, -1.42, 1.98), (0, -1.05, 2.25), (0, -0.45, 2.95), (0, 0.20, 2.75), (0, 0.72, 2.30)], 40)
torso = Form(SPINE, [0.05, 0.30, 0.47, 0.56, 0.54, 0.42, 0.27, 0.22], [0.05, 0.28, 0.46, 0.58, 0.55, 0.40, 0.27, 0.22])


def torso_bones(t):
    neck = smooth(0.70, 0.92, t)
    return {"body": 1 - neck, "neck": neck} if neck > 0 else {"body": 1.0}


def ribs(t, a):
    under = smooth(0.2, -0.6, math.cos(a))
    rib = 0.030 * max(math.sin(t * 58 + 1.4 * math.cos(a)), 0) ** 2 * smooth(0.12, 0.3, t) * smooth(0.98, 0.7, t) * (0.35 + under)
    return rib + 0.010 * math.sin(a * 13 + t * 9) * smooth(0, 0.15, t) - 0.03 * smooth(0.5, 1.0, -math.cos(a)) * smooth(0.2, 0.4, t)


made.grid(torso.rows(64, 56, ribs), lambda v, u: (mix(HIDE_DARK, HIDE, 0.35 + 0.65 * max(math.sin(v * 58 + 1.4 * math.cos(u * math.tau)), 0)), 0.35),
          lambda v, u: torso_bones(v), fiber=0.7)
for t0, t1, spread, lift in ((0.70, 0.86, 74, 0.09), (0.56, 0.75, 82, 0.13), (0.41, 0.61, 86, 0.15), (0.26, 0.46, 88, 0.15), (0.12, 0.31, 90, 0.12), (0.02, 0.16, 92, 0.08)):
    # Each lies over the one behind it, with its free edge toward the tail.
    plate(torso, t1, t0, spread, 0.02, lift, torso_bones((t0 + t1) / 2), keel=0.05)
for k in (-1, 1):
    cells(torso, 0.40, k * 1.72, 0.42, 0.30, torso_bones, 3 + k, 0.02)
    cells(torso, 0.68, k * 1.55, 0.24, 0.20, torso_bones, 13 + k, 0.03)
    cells(torso, 0.50, k * 0.62, 0.17, 0.13, torso_bones, 17 + k, 0.13)
for t in (0.20, 0.33, 0.47, 0.60):  # And from its belly.
    drip(torso.at(t, math.pi + rng.uniform(-0.4, 0.4), 0.0), rng.uniform(0.25, 0.55), 0.028, torso_bones(t))
for index in range(13):  # Short thorns along the back.
    t = lerp(0.04, 0.80, index / 12)
    for k in (-1, 1):
        a = k * (0.30 + 0.12 * (index % 3))
        base, out = torso.at(t, a, 0.08), torso.out(t, a)
        long = rng.uniform(0.16, 0.30)
        spike([base - out * 0.04, base + out * long * 0.6, base + out * long * 0.8 + V(0, -long * 0.9, 0.02)], 0.034, torso_bones(t), steps=7, around=7)

# --- Two ringed spikes on stalks, side by side on the hunch ---
RING = 0.27
ring_bones = []
for number, k in enumerate((-1, 1)):
    foot = torso.at(0.50, k * 0.30, 0.0)
    middle = torso.at(0.46, 0, 0.0) + V(k * 0.40, 0.10, 0.78 + 0.05 * k)
    way = unit(V(k * 0.10, 0.82, 0.42))
    side = unit(np.cross(way, V(0, 0, 1)))
    over = np.cross(side, way)
    name = "ring_%d" % number
    ring_bones.append((name, foot, middle, "body"))

    def swung(v, name=name):
        return {"body": 1 - smooth(0.0, 0.5, v), name: smooth(0.0, 0.5, v) + 0.001}
    for strand in (-1, 1):  # Two strands that cross each other on the way up.
        bow = V(strand * 0.17, 0.05 * strand, 0)
        stalk = bezier([foot + V(strand * 0.09, 0, -0.05), foot * 0.65 + middle * 0.35 + bow, foot * 0.35 + middle * 0.65 - bow * 1.4, middle - over * RING * 0.95 + side * strand * 0.05], 16)
        made.tube(stalk, lambda v, q: 0.056 * lerp(1.35, 0.8, v) * (1 + 0.16 * math.sin(v * 26 + q)), 9, lambda v, u: (mix(HIDE, SHELL, 0.5 + 0.5 * math.sin(v * 30)), 0.7), lambda v, u: swung(v), fiber=0.5)
    whole = {name: 1.0}
    loop = []
    for i in range(41):
        q = i / 40 * math.tau
        out = side * math.sin(q) + over * math.cos(q)
        loop.append([middle + out * RING + (out * math.cos(p) * 0.052 + way * math.sin(p) * 0.070) for p in np.linspace(0, math.tau, 13)[:-1]])
    made.grid(loop, lambda v, u: (mix(SHELL, SHELL_EDGE, 0.5 + 0.5 * math.sin(u * math.tau)), 0.9), whole, caps=(False, False))
    dish = [[middle + (side * math.sin(q) + over * math.cos(q)) * size + way * deep for q in np.linspace(0, math.tau, 33)[:-1]] for size, deep in ((0.25, 0.0), (0.21, -0.035), (0.15, -0.045), (0.10, -0.03))]
    made.grid(dish, lambda v, u: (mix(CELL_DEEP, HIDE_DARK, smooth(0.0, 0.7, v)), 0.6), whole, caps=(False, True))
    made.grid([[p - way * 0.06 for p in row] for row in dish], lambda v, u: (HIDE_DARK, 0.4), whole, caps=(False, True))
    spike([middle - way * 0.04, middle + way * 0.18, middle + way * 0.42 + V(0, 0, 0.03)], 0.115, whole, tip=SHELL_EDGE, around=14, steps=14, squash=1.0)
    knuckle = middle - over * RING * 1.1
    cells(Form([knuckle - way * 0.1, knuckle + way * 0.1], [0.05, 0.07, 0.05], [0.05, 0.07, 0.05]), 0.9, 0, 0.07, 0.07, whole, 40 + k)

# --- The head, sculpted level and then tilted down: a black mask without eyes under a wrinkled cowl ---
NECK_END = V(0, 0.60, 2.40)
tilt = math.radians(HEAD_TILT)


def place(p):
    y, z = p[1], p[2]
    return NECK_END + V(p[0], y * math.cos(tilt) + z * math.sin(tilt), z * math.cos(tilt) - y * math.sin(tilt))


UP = V(0, math.sin(tilt), math.cos(tilt))
MASK = V(0, 0.56, -0.06)       # The middle of the mask, and its half width, depth and height.
MASK_SIZE = V(0.39, 0.47, 0.56)
GRIN = math.radians(78)        # How far around the face the grin reaches.
GAPE = math.radians(25)        # How far it stands open in the middle.
MASK_COLOR = (0.012, 0.010, 0.017)


def mask(q, high, deep=1.0):
    """A place on the mask: q around it from the nose, high above or below, deep under 1 is inside."""
    pinch = 1.0 - 0.16 * smooth(-0.35, -1.2, high)  # Narrower at the chin.
    return MASK + V(math.sin(q) * math.cos(high) * pinch, math.cos(q) * math.cos(high), math.sin(high)) * MASK_SIZE * deep


def grin(q, upper):
    """How high the lips are: a wide smile that climbs to its corners, where they meet."""
    s = min(abs(q) / GRIN, 1.0)
    middle = math.radians(-13 + 19 * s ** 2.4)
    return middle + (GAPE * 0.5 if upper else -GAPE * 0.5) * math.sqrt(max(1 - s ** 2.2, 0.0))


around = np.linspace(-math.pi, math.pi, 73)[:-1]
for upper in (True, False):
    weights = {"head": 1.0} if upper else {"jaw": 1.0}
    rows = [[place(mask(q, grin(q, upper), 0.80)) for q in around], [place(mask(q, grin(q, upper), 0.95)) for q in around]]
    for s in np.linspace(0, 0.97, 22) ** 1.15:
        ring = []
        for q in around:
            high = lerp(grin(q, upper), math.pi / 2 if upper else -math.pi / 2, s)
            crease = 0.020 * math.exp(-((s - 0.07) / 0.05) ** 2) * smooth(GRIN * 1.15, GRIN * 0.8, abs(q))
            muscle = 0.010 * math.sin(q * 9) * smooth(0.02, 0.2, s) * (1 - s) if not upper else 0.006 * math.sin(high * 26) * smooth(0.5, 0.9, s)
            ring.append(place(mask(q, high, 1 + crease + muscle)))
        rows.append(ring)
    made.grid(rows, lambda v, u: (mix(GUM, MASK_COLOR, smooth(0.0, 0.12, v)) if v < 0.12 else mix(MASK_COLOR, HIDE, 0.35 * smooth(0.3, 1.0, v)), 0.98), weights, caps=(False, True))
made.grid([[place(mask(q, high, 0.78)) for q in around] for high in np.linspace(-1.4, 1.4, 14)], lambda v, u: ((0.004, 0.003, 0.005), 0.3), {"head": 1.0})

for upper in (True, False):  # Long needles that cross each other, longest in the middle.
    weights = {"head": 1.0} if upper else {"jaw": 1.0}
    count = 21 if upper else 20
    for index in range(count):
        q = lerp(-0.93, 0.93, index / (count - 1)) * GRIN + rng.uniform(-0.02, 0.02)
        s = abs(q) / GRIN
        long = lerp(0.335, 0.10, s ** 1.5) * rng.uniform(0.82, 1.12) * (1.0 if upper else 0.86)
        lip = grin(q, upper)
        way = -1 if upper else 1
        root = mask(q, lip - way * 0.05, 0.93)
        tip = mask(q * (1 - 0.03 * way), lip + way * long / MASK_SIZE[2] / max(math.cos(lip), 0.4), 1.02 if upper else 1.0)
        bulge = mask(q, lip + way * long * 0.5 / MASK_SIZE[2], 1.035)
        thick = 0.0265 * lerp(1.0, 0.62, s) * rng.uniform(0.9, 1.15)
        made.tube([place(p) for p in bezier([root, bulge, tip], 9)], lambda v, a, thick=thick: thick * (1 - v ** 1.6) ** 0.8 + 0.0015, 8,
                  lambda v, u: (mix(GUM, TOOTH, smooth(0.05, 0.28, v)), 0.55), weights)

for q, high, long in ((0.42, -1.02, 0.21), (-0.42, -1.02, 0.21), (0.95, -0.78, 0.17), (-0.95, -0.78, 0.17), (0.0, -1.25, 0.12)):  # Points on the chin.
    base, out = mask(q, high, 0.95), unit(mask(q, high, 1.2) - mask(q, high, 1.0))
    spike([place(base), place(base + out * long * 0.6 + V(0, 0, -0.02)), place(base + out * long * 0.8 + V(0, 0.05, -long * 0.55))], 0.060, {"jaw": 1.0}, tip=SHELL, base=MASK_COLOR, steps=8)

# The cowl: a thick hide folded over the mask, wrinkled along its rim, with a ridge down the middle.
cowl = Form([place(p) for p in bezier([(0, -0.62, 0.02), (0, -0.20, 0.10), (0, 0.35, 0.06), (0, 0.86, 0.02)], 30)],
            [0.30, 0.38, 0.45, 0.49, 0.49, 0.46], [0.34, 0.45, 0.54, 0.59, 0.57, 0.50], UP)


def folds(t, a):
    wrinkles = 0.5 + 0.5 * math.sin(t * 46 + 2.2 * math.cos(a * 1.5) + 0.6 * math.sin(a * 5))
    return 0.034 * wrinkles ** 1.5 * smooth(0.08, 0.5, t) + 0.060 * math.exp(-(a / 0.24) ** 2) + 0.028 * math.exp(-((abs(a) - 0.72) / 0.10) ** 2)


rows = []
for j in range(91):
    c = j / 90 * 2 - 1
    a = c * math.radians(128)
    rim = 1.0 - 0.44 * abs(c) ** 2.2 + 0.05 * math.exp(-(c / 0.13) ** 2) - 0.012 * math.sin(c * 37)  # A peak over the brow, drawn back at the cheeks.
    outer = [cowl.at(t, a, folds(t, a)) for t in np.linspace(0, rim, 34)]
    lipped = [cowl.at(rim + 0.016, a, folds(rim, a) * 0.75 - 0.012), cowl.at(rim + 0.010, a, folds(rim, a) * 0.3 - 0.045)]
    inner = [cowl.at(t, a, -0.055) for t in np.linspace(rim - 0.02, 0, 10)]
    rows.append(outer + lipped + inner)
rim_count = len(rows[0])


def cowl_paint(v, u):
    spot = u * rim_count
    if spot > 35.5:
        return HIDE_DARK, 0.2
    t, a = spot / 33, (v * 2 - 1) * math.radians(128)
    raised = min(folds(t, a) / 0.06, 1.0)
    return mix(mix(HIDE_DARK, SHELL, 0.25 + 0.75 * raised), SHELL_EDGE, 0.30 * raised * smooth(0.5, 1.0, t)), 0.6


made.grid(rows, cowl_paint, {"head": 1.0}, fiber=0.6)
for k in (-1, 1):
    for t, a, long in ((0.10, 0.9, 0.30), (0.05, 0.35, 0.34), (0.16, 1.45, 0.24)):
        base, out = cowl.at(t, k * a, 0.0), cowl.out(t, k * a)
        spike([base, base + out * long * 0.5, base + out * long * 0.75 + V(0, -long * 0.8, 0.04)], 0.055, {"head": 1.0}, steps=9)
    cells(cowl, 0.34, k * 1.80, 0.20, 0.17, {"head": 1.0}, 25 + k, 0.03)
    cells(cowl, 0.14, k * 1.25, 0.12, 0.12, {"head": 1.0}, 31 + k, 0.03)

# Short pale claws that close over the corners of the grin from swollen, glowing cheeks.
tusks = []
for number, k in enumerate((-1, 1)):
    name = {"tusk_%d" % number: 1.0}
    cheek = mask(k * 1.42, -0.30, 1.04)
    lump = Form([place(cheek + V(0, -0.14, 0.12)), place(cheek + V(k * 0.02, 0, 0)), place(cheek + V(0, 0.06, -0.22))], [0.04, 0.12, 0.13, 0.05], [0.04, 0.11, 0.12, 0.05])
    made.grid(lump.rows(14, 16), lambda v, u: (mix(HIDE, CELL_DEEP, 0.5), 0.6), name)
    for t, a in ((0.45, 0.8), (0.75, 2.4), (0.6, -1.0)):
        cells(lump, t, a, 0.10, 0.09, name, number * 3 + int(t * 10), 0.01)
    for part, (rise, long) in enumerate(((0.09, 0.25), (-0.05, 0.31), (-0.18, 0.24))):
        root = cheek + V(k * 0.03, 0.02, rise)
        spike([place(root), place(root + V(k * 0.10, long * 0.55, 0.02)), place(root + V(-k * 0.02, long * 1.10, -0.01)), place(root + V(-k * long * 0.52, long * 1.22, -0.05))], 0.060 - 0.006 * abs(part - 1), name,
              tip=(0.74, 0.66, 0.48), base=mix(BONE, CELL_DEEP, 0.35), around=12, steps=16, squash=0.9, shine=0.7)
    tusks.append((place(cheek), place(cheek + V(0, 0.4, 0))))

for q, long, thick in ((-0.92, 0.30, 0.020), (-0.55, 0.17, 0.016), (-0.21, 0.42, 0.024), (0.13, 0.20, 0.016), (0.48, 0.33, 0.021), (0.88, 0.22, 0.018)):
    drip(place(mask(q, grin(q, False) - 0.02, 1.0)), long, thick, {"jaw": 1.0})
for q, high in ((0.42, -1.02), (-0.42, -1.02)):
    drip(place(mask(q, high - 0.12, 1.02)), 0.26, 0.018, {"jaw": 1.0})

HINGE = place(MASK + V(0, -0.12, 0.02))
# --- Legs: swollen armored thighs that rise to the knee, long shins, and a stilt tip ---
bones = [("root", (0, 0, 0), (0, 0.3, 0), None), ("body", (0, -0.45, 2.45), (0, 0.1, 2.45), "root"), ("neck", torso.at(0.74, 0) * 0.5 + torso.at(0.74, math.pi) * 0.5, NECK_END, "body"),
         ("head", NECK_END, place((0, 1.0, 0)), "neck"), ("jaw", HINGE, place((0, 0.95, -0.30)), "head")]
bones += [("tusk_%d" % n, a, b, "head") for n, (a, b) in enumerate(tusks)]
bones += ring_bones


def limb(a, b, sizes, bone, paint_edge, around=14, blade=0.0, bow=(0, 0, 0)):
    a, b = V(*a), V(*b)
    path = bezier([a, (a + b) / 2 + V(*bow) * 2, b], 22)

    def radius(v, angle):
        r = np.interp(v, np.linspace(0, 1, len(sizes)), sizes)
        return r * (1 + blade * math.cos(angle * 2) * math.sin(math.pi * v) + 0.05 * math.sin(v * 34) + 0.06 * math.cos(angle * 5 + v * 4))

    def paint(v, u):
        joint = max(smooth(0.12, 0.0, v), smooth(0.9, 1.0, v))
        return mix(mix(HIDE, SHELL, 0.5 + 0.5 * math.cos(u * math.tau * 5)), paint_edge, joint * 0.4), 0.7
    made.tube(path, radius, around, paint, {bone: 1.0}, fiber=0.4)
    return path


def knob(spot, size, bone, color=HIDE):
    rows = [[V(*spot) + V(math.sin(p) * math.cos(q), math.sin(p) * math.sin(q), math.cos(p)) * size for q in np.linspace(0, math.tau, 13)[:-1]] for p in np.linspace(0.05, math.pi - 0.05, 9)]
    made.grid(rows, lambda v, u: (color, 0.6), {bone: 1.0})


number = 0
for pair, joints in enumerate(LEGS):
    for k in (-1, 1):
        hip, knee, ankle, tip = (V(p[0] * k, p[1], p[2]) for p in joints)
        a, b, c = ("leg_%d_%d" % (number, part) for part in (1, 2, 3))
        inner = V(hip[0] * 0.35, hip[1] * 0.9, hip[2] + 0.05)
        limb(inner, hip + (knee - hip) * 0.1, [0.20, 0.21, 0.17], "body", HIDE_DARK)
        limb(hip, knee, [0.15, 0.17, 0.15, 0.10, 0.09], a, SHELL_EDGE)
        knob(hip, 0.19, a, HIDE_DARK)
        outward = unit(np.cross(np.cross(knee - hip, V(0, 0, 1)), knee - hip))  # Up, square to the thigh.
        thigh = Form(bezier([hip, (hip + knee) / 2 + outward * 0.10, knee], 14), [0.15, 0.25, 0.29, 0.25, 0.16, 0.10], [0.14, 0.24, 0.28, 0.23, 0.15, 0.10], (0, 0, 1))
        plate(thigh, 0.98, 0.42, 118, 0.0, 0.07, {a: 1.0}, keel=0.05, across=26)
        plate(thigh, 0.62, 0.02, 126, 0.0, 0.09, {a: 1.0}, keel=0.04, across=26)
        made.grid(thigh.rows(20, 26, lambda t, q: 0.012 * math.sin(q * 11) - 0.01, 0.04, 0.96), lambda v, u: (mix(HIDE_DARK, HIDE, 0.5 + 0.5 * math.sin(u * 69)), 0.4), {a: 1.0}, fiber=1.0)
        for turn in (2.2, -2.2):  # Glowing cells swell out from under the plates.
            drip(thigh.at(0.45, turn * 1.15, 0.0), rng.uniform(0.22, 0.48), 0.026, {a: 1.0})
            cells(thigh, 0.42, turn, 0.36, 0.18, {a: 1.0}, number * 7 + int(turn * 3), 0.01)
        cells(thigh, 0.52, 0.95, 0.27, 0.15, {a: 1.0}, number * 5, 0.06)
        cells(thigh, 0.44, -0.95, 0.23, 0.13, {a: 1.0}, number * 9 + 2, 0.06)
        for index in range(4):
            t = lerp(0.18, 0.92, index / 3)
            base, out = thigh.at(t, 0, 0.09), thigh.out(t, 0)
            along = unit(knee - hip)
            long = lerp(0.16, 0.30, index / 3)
            spike([base - out * 0.03, base + out * long * 0.7, base + out * long + along * long * 0.7], 0.036, {a: 1.0}, steps=8, around=7)
        knob(knee, 0.125, b, SHELL)
        away = unit(V(knee[0], knee[1] * 0.6, 0))
        shin = limb(knee, ankle, [0.095, 0.125, 0.105, 0.078, 0.062, 0.070], b, SHELL_EDGE, blade=0.22, bow=away * 0.10)
        spike([knee - V(0, 0, 0.02), knee + V(0, 0, 0.22) + away * 0.03, knee + V(0, 0, 0.42) - away * 0.12], 0.075, {b: 1.0}, tip=BONE, steps=12, around=10)
        for index in range(6):  # Barbs down the outside of the shin.
            spot = shin[3 + index * 3]
            long = lerp(0.20, 0.09, index / 5)
            spike([spot, spot + away * (long * 0.7 + 0.08), spot + away * (long + 0.06) + V(0, 0, long * 0.8)], 0.032, {b: 1.0}, steps=7, around=7)
        knob(ankle, 0.082, c, SHELL)
        made.tube(bezier([ankle, ankle + V(0, 0, -0.35) + away * 0.07, tip + V(0, 0, 0.4) + away * 0.03, tip], 18), lambda v, q: lerp(0.076, 0.012, v ** 1.3) * (1 + 0.10 * math.cos(q * 4) + 0.04 * math.sin(v * 50)), 12,
                  lambda v, u: (mix(SHELL, BONE, smooth(0.35, 1.0, v) * 0.85), 0.8), {c: 1.0})
        for turn in (-0.9, 0.9, math.pi):  # Dewclaws just above the ground.
            out = V(math.cos(turn) * away[0] - math.sin(turn) * away[1], math.sin(turn) * away[0] + math.cos(turn) * away[1], 0)
            base = lerp(tip, ankle, 0.30)
            spike([base, base + out * 0.13 + V(0, 0, 0.04), base + out * 0.19 + V(0, 0, -0.13)], 0.030, {c: 1.0}, tip=BONE, steps=7, around=7)
        bones += [(a, hip, knee, "body"), (b, knee, ankle, a), (c, ankle, tip, b)]
        number += 1

# --- Two thin arms, folded under the head ---
for number, k in enumerate((-1, 1)):
    shoulder, elbow, wrist, tip = V(k * 0.28, 0.42, 2.10), V(k * 0.62, 0.40, 1.60), V(k * 0.46, 1.02, 1.42), V(k * 0.40, 1.18, 1.05)
    a, b, c = ("arm_%d_%d" % (number, part) for part in (1, 2, 3))
    limb(shoulder - V(k * 0.12, 0.05, -0.12), elbow, [0.10, 0.085, 0.055, 0.05], a, SHELL_EDGE, 10)
    knob(elbow, 0.062, b, SHELL)
    limb(elbow, wrist, [0.05, 0.068, 0.048, 0.04], b, SHELL_EDGE, 10)
    knob(wrist, 0.052, c, SHELL)
    for finger in range(3):
        side = V((finger - 1) * 0.10, 0.03 * abs(finger - 1), 0)
        spike([wrist, wrist + side + V(0, 0.16, -0.02), wrist + side * 1.3 + V(0, 0.24, -0.20), tip + side * 0.8], 0.034, {c: 1.0}, tip=BONE, steps=12, around=8)
    bones += [(a, shoulder, elbow, "body"), (b, elbow, wrist, a), (c, wrist, tip, b)]

into_blender(made, "Spindlejaw", bones, camera_height=2.0)
