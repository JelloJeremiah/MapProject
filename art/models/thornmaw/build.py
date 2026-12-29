"""Thornmaw, the first monster: an armored hull with swept-back horns, jaws that open like a flower,
four jointed arms, and a crowd of tendrils to walk on. Our own design, in the spirit of a painting Cinnjamin chose.

Run it inside Blender (5.3), in this order, after PROJECT = r"<project>", which finish.py needs. Each works in a scene of its own called "Thornmaw" and touches no other:
    exec(open(r"<project>/art/models/thornmaw/build.py").read())    shape, skeleton and weights (seconds)
    exec(open(r"<project>/art/models/thornmaw/moves.py").read())    the moves
    exec(open(r"<project>/art/models/thornmaw/finish.py").read())   paints paint.png and saves body.glb (about a minute)

Everything here is measured as x right, y forward, z up, in metres, and turned to face Blender's front at the end.
"""
import math
import random
import bmesh
import bpy
import numpy as np
from mathutils import Vector, noise

# --- Taste ---
HULL_HEIGHT = 1.95       # The middle of the body above the ground.
ARMOR = (0.060, 0.072, 0.082)
ARMOR_GREEN = (0.055, 0.085, 0.066)
HORN_TIP = (0.27, 0.285, 0.28)
FLESH = (0.23, 0.012, 0.018)
FLESH_DARK = (0.055, 0.005, 0.010)
GUM = (0.47, 0.17, 0.15)
TOOTH = (0.62, 0.53, 0.38)
TENDRIL = (0.040, 0.062, 0.044)
TENDRIL_TIP = (0.085, 0.060, 0.050)
# Each jaw: angle from the top, length, half width, how far it spreads, and how far its tip hooks back in. Uneven on purpose, or it looks like a starfish.
PETALS = [(4, 0.66, 0.37, 0.16, 0.20), (63, 1.20, 0.24, 0.26, 0.10), (-74, 1.02, 0.27, 0.34, 0.16), (136, 1.10, 0.27, 0.30, 0.02), (-152, 1.24, 0.31, 0.38, 0.12)]
TENDRILS = 22
TENDRIL_BONES = 5

rng = random.Random(11)


def lerp(a, b, t):
    return a + (b - a) * t


def smooth(a, b, x):
    t = min(max((x - a) / (b - a), 0.0), 1.0)
    return t * t * (3 - 2 * t)


def mix(a, b, t):
    return tuple(lerp(p, q, t) for p, q in zip(a, b))


def V(*p):
    return np.array(p, dtype=float)


def unit(v):
    return v / max(np.linalg.norm(v), 1e-9)


def bezier(control, n):
    out = []
    for i in range(n):
        points = [np.array(p, dtype=float) for p in control]
        t = i / (n - 1)
        while len(points) > 1:
            points = [a * (1 - t) + b * t for a, b in zip(points, points[1:])]
        out.append(points[0])
    return np.array(out)


class Build:
    """Collects every piece into one mesh, with its color, shine, cloth-like place and bones."""

    def __init__(self):
        self.points, self.faces, self.uvs = [], [], []
        self.colors, self.shines, self.bones, self.fibers = [], [], [], []

    def grid(self, rows, paint, bones, shine=0.0, fiber=0.0, wrap=True, caps=(True, True)):
        """`rows` is [along][around] points. paint(v, u) gives a color, or a color and a shine; v and u go from 0 to 1."""
        rows = np.asarray(rows, dtype=float)
        nv, nu, _ = rows.shape
        start = len(self.points)
        for i in range(nv):
            for j in range(nu):
                v, u = i / (nv - 1), j / (nu if wrap else nu - 1)
                look = paint(v, u)
                color, shiny = look if isinstance(look[0], tuple) else (look, shine)
                self.points.append(tuple(rows[i, j]))
                self.colors.append(color)
                self.shines.append(shiny)
                self.fibers.append(fiber)
                self.bones.append(bones(v, u) if callable(bones) else bones)
        ring = np.linalg.norm(np.roll(rows, -1, axis=1) - rows, axis=2)
        if not wrap:
            ring = ring[:, :-1]
        round_length = ring.sum(axis=1).mean()
        steps = np.linalg.norm(np.diff(rows, axis=0), axis=2).mean(axis=1)
        along = np.concatenate([[0.0], np.cumsum(steps)])
        columns = nu if wrap else nu - 1
        for i in range(nv - 1):
            for j in range(columns):
                k = (j + 1) % nu
                self.faces.append((start + i * nu + j, start + i * nu + k, start + (i + 1) * nu + k, start + (i + 1) * nu + j))
                a, b = j / columns * round_length, (j + 1) / columns * round_length
                self.uvs.append([(a, along[i]), (b, along[i]), (b, along[i + 1]), (a, along[i + 1])])
        for end, wanted in ((0, caps[0]), (nv - 1, caps[1])):
            if wanted and wrap:
                middle = len(self.points)
                first = start + end * nu
                self.points.append(tuple(rows[end].mean(axis=0)))
                for store in (self.colors, self.shines, self.fibers, self.bones):
                    store.append(store[first])
                for j in range(nu):
                    k = (j + 1) % nu
                    self.faces.append((first + j, first + k, middle))
                    a, b = j / nu * round_length, (j + 1) / nu * round_length
                    self.uvs.append([(a, along[end]), (b, along[end]), ((a + b) / 2, along[end] + 0.01)])

    def tube(self, path, radius, around, paint, bones, shine=0.0, fiber=0.0, squash=1.0, up=(0, 0, 1)):
        """A round thing along a path. radius(v, angle) in metres."""
        path = np.asarray(path, dtype=float)
        n = len(path)
        ways = np.gradient(path, axis=0)
        side = unit(np.cross(unit(ways[0]), np.array(up) + 1e-4))
        rows = []
        for i in range(n):
            way = unit(ways[i])
            side = unit(side - way * side.dot(way))
            other = np.cross(way, side)
            ring = []
            for j in range(around):
                angle = j / around * math.tau
                r = radius(i / (n - 1), angle)
                ring.append(path[i] + side * math.cos(angle) * r + other * math.sin(angle) * r * squash)
            rows.append(ring)
        self.grid(rows, paint, bones, shine, fiber)


made = Build()


# --- The body ---
KNOTS = [0.0, 0.10, 0.30, 0.55, 0.80, 1.0]
WIDE = [0.05, 0.34, 0.60, 0.73, 0.72, 0.50]
TALL = [0.04, 0.29, 0.53, 0.66, 0.67, 0.49]


def body_at(t, a, out=0.0):
    """A place on the body: t from the tail (0) to the mouth (1), a around it from the top. `out` lifts it off the surface."""
    s = min(max(t, 0.0), 1.0)
    wide, tall = np.interp(s, KNOTS, WIDE), np.interp(s, KNOTS, TALL)
    # Rounds off the corners between the knots.
    for d in (0.05, 0.1):
        wide = (wide * 2 + np.interp(s - d, KNOTS, WIDE) + np.interp(s + d, KNOTS, WIDE)) / 4
        tall = (tall * 2 + np.interp(s - d, KNOTS, TALL) + np.interp(s + d, KNOTS, TALL)) / 4
    if math.cos(a) < 0:
        tall *= 0.82
    x, z = wide * math.sin(a), tall * math.cos(a)
    normal = unit(np.array([math.sin(a) / max(wide, 0.05), 0, math.cos(a) / max(tall, 0.05)]))
    middle = HULL_HEIGHT - 0.10 + 0.13 * math.sin(math.pi * s)
    return np.array([x, lerp(-1.30, 0.80, t), middle + z]) + normal * out


def flesh_radius(t, a):
    strands = 0.022 * math.sin(a * 11 + math.sin(t * 9) * 1.5) + 0.012 * math.sin(a * 23 - t * 14)
    return strands * smooth(0.02, 0.2, t)


rows = [[body_at(t, j / 72 * math.tau, flesh_radius(t, j / 72 * math.tau)) for j in range(72)] for t in np.linspace(0, 1, 44)]
throat = body_at(1.0, 0) * 0.5 + body_at(1.0, math.pi) * 0.5
for forward, r in ((0.80, 0.42), (0.74, 0.37), (0.60, 0.31), (0.42, 0.25), (0.20, 0.18), (0.0, 0.09)):
    rows.append([[throat[0] + math.sin(a) * r * (1 + 0.05 * math.sin(a * 9)), forward, throat[2] + math.cos(a) * r] for a in np.linspace(0, math.tau, 73)[:-1]])


def flesh_paint(v, u):
    if v > 0.90:
        return mix(GUM, FLESH_DARK, smooth(0.905, 0.965, v)), 0.35
    strand = 0.5 + 0.5 * math.sin(u * math.tau * 11 + v * 6)
    return mix(FLESH_DARK, FLESH, strand), 0.25


made.grid(rows, flesh_paint, {"body": 1.0}, fiber=1.0)


# --- Overlapping plates of armor, with raw flesh showing between them ---
def plate(t0, t1, spread, lift0, lift1, thick, keel, hood=0.0):
    along, across = 12, 46
    rows = []
    for j in range(across + 1):
        c = j / across * 2 - 1
        a = c * math.radians(spread)
        front = t1 + hood * max(math.cos(a), 0) ** 3 - 0.07 * abs(c) ** 3
        back = t0 + 0.05 * abs(c) ** 2 - 0.020 * abs(math.sin(c * 11)) - 0.010 * math.sin(c * 27)
        outer, inner = [], []
        for i in range(along + 1):
            s = i / along  # From the back edge to the front.
            t = lerp(back, front, s)
            lift = lerp(lift1, lift0, s ** 0.6)
            ridge = keel * math.exp(-(a / 0.16) ** 2) + keel * 0.6 * math.exp(-((abs(a) - 0.95) / 0.13) ** 2)
            dents = 0.012 * math.sin(a * 6 + t * 25) * math.sin(t * 31 + a * 3) - 0.014 * max(math.sin(a * 15 + math.sin(t * 20)), 0) ** 6 * smooth(0.9, 0.3, s)
            swell = 0.045 * math.sin(math.pi * s) + ridge * (0.4 + 0.6 * math.sin(math.pi * min(s * 1.1, 1)))
            ends = 1.0 - 0.75 * smooth(0.90, 1.0, abs(c))
            outer.append(body_at(t, a, (lift + swell + dents) * ends + 0.012))
            inner.append(body_at(t, a, (lift - thick) * ends + (0.01 if abs(c) < 0.98 else 0.0)))
        rows.append(outer + inner[::-1])
    count = 2 * (along + 1)

    def paint(v, u):
        spot = u * count
        s = spot / along if spot <= along else 1 - (spot - along - 1) / along
        if spot > along + 0.5:
            return mix(ARMOR, FLESH_DARK, 0.6), 0.1
        edge = max(smooth(0.12, 0.0, s), smooth(0.93, 1.0, s) * 0.6, smooth(0.93, 1.0, abs(v * 2 - 1)) * 0.6)
        base = mix(ARMOR, ARMOR_GREEN, 0.5 + 0.5 * math.sin(v * 13 + s * 4))
        return mix(base, HORN_TIP, edge * 0.55), 0.85
    made.grid(rows, paint, {"body": 1.0})


plate(0.60, 0.95, 112, 0.05, 0.16, 0.05, 0.045, hood=0.15)
plate(0.405, 0.605, 108, 0.03, 0.17, 0.045, 0.032)
plate(0.245, 0.41, 104, 0.025, 0.16, 0.04, 0.028)
plate(0.115, 0.25, 100, 0.02, 0.14, 0.035, 0.022)
plate(0.005, 0.12, 96, 0.015, 0.11, 0.03, 0.012)


# --- Horns and spikes ---
def horn(control, thick, bones, rings=5, around=16, steps=24):
    path = bezier(control, steps)
    turn = rng.uniform(0, 6)

    def radius(v, angle):
        r = thick * (1 - v) ** 0.72 + 0.003
        r *= 1 + 0.07 * math.cos(angle * 2 + turn) + 0.05 * math.cos(angle * 5 + turn + v * 2)
        r *= 1 + 0.055 * max(math.sin(v * math.tau * rings * 1.6), -0.3) * smooth(0.65, 0.1, v)
        return r * (1 + 0.25 * smooth(0.10, 0.0, v))

    def paint(v, u):
        groove = 0.5 + 0.5 * math.sin(v * math.tau * rings * 1.6)
        color = mix(mix(ARMOR, (0.02, 0.024, 0.028), groove * smooth(0.6, 0.1, v) * 0.7), HORN_TIP, smooth(0.35, 1.0, v) * 0.75)
        return mix(color, FLESH, smooth(0.07, 0.0, v) * 0.7), 0.9
    made.tube(path, radius, around, paint, bones, squash=0.86)


for side in (-1, 1):
    k = side
    horn([(k * 0.50, 0.34, 1.95), (k * 1.00, 0.36, 1.78), (k * 1.22, -0.45, 1.62), (k * 0.98, -1.45, 1.98)], 0.205, {"body": 1.0}, 6)
    horn([(k * 0.44, 0.24, 1.66), (k * 0.86, 0.16, 1.42), (k * 1.02, -0.45, 1.30), (k * 0.80, -1.22, 1.50)], 0.150, {"body": 1.0}, 5)
    horn([(k * 0.36, 0.30, 2.32), (k * 0.78, 0.16, 2.52), (k * 1.10, 0.55, 2.66), (k * 1.02, 1.12, 2.98)], 0.125, {"body": 1.0}, 5)
    horn([(k * 0.40, -0.10, 2.32), (k * 0.80, -0.25, 2.52), (k * 0.95, -0.60, 2.62), (k * 0.92, -1.05, 2.86)], 0.095, {"body": 1.0}, 4, 12, 18)

for t, spread, count, size in ((0.62, 58, 5, 0.40), (0.415, 78, 7, 0.44), (0.255, 80, 7, 0.42), (0.125, 80, 6, 0.36), (0.02, 80, 5, 0.30)):
    for index in range(count):
        a = math.radians(lerp(-spread, spread, index / (count - 1)) + rng.uniform(-3, 3))
        base = body_at(t + 0.035, a, 0.09)
        out = unit(body_at(t + 0.035, a, 1.0) - body_at(t + 0.035, a, 0.0))
        long = size * rng.uniform(0.8, 1.15) * lerp(1.0, 0.8, abs(a) / 1.4)
        back = V(0, -1, 0)
        horn([base - out * 0.05, base + out * long * 0.38 + back * long * 0.25, base + out * long * 0.60 + back * long * 0.95 + V(0, 0, 0.03)], 0.062 * rng.uniform(0.9, 1.15), {"body": 1.0}, 2, 8, 9)


# --- Jaws ---
MOUTH = throat[2]
jaw_paths = []
for number, (degrees, long, half, spread, hook) in enumerate(PETALS):
    angle = math.radians(degrees)
    out = V(math.sin(angle), 0, math.cos(angle))
    side = V(math.cos(angle), 0, -math.sin(angle))
    ahead = V(0, 1, 0)
    root = V(0, 0.70, MOUTH) + out * 0.41
    path = bezier([root, root + ahead * long * 0.35 + out * 0.10, root + ahead * long * 0.72 + out * long * (spread + 0.10), root + ahead * long + out * long * (spread - hook)], 30)
    jaw_paths.append((path, out, side))
    names = ("jaw_%d_1" % number, "jaw_%d_2" % number)

    def bones(v, u, names=names):
        far = smooth(0.32, 0.62, v)
        near = smooth(0.0, 0.10, v)
        return {"body": (1 - near) * 0.5, names[0]: (1 - far) * (0.5 + near * 0.5), names[1]: far}

    def width(s, half=half):
        return half * np.interp(s, [0, 0.12, 0.35, 0.6, 0.82, 0.95, 1.0], [0.92, 1.0, 0.80, 0.55, 0.34, 0.19, 0.02]) * (1 + 0.07 * math.sin(s * 19 + half * 90))

    ways = np.gradient(path, axis=0)
    inner_count, outer_count = 13, 13
    rows, edges = [], []
    for i in range(30):
        s = i / 29
        way = unit(ways[i])
        inward = unit(np.cross(side, way))
        if inward.dot(out) > 0:
            inward = -inward
        w = width(s)
        thick = 0.105 * (1 - 0.72 * s)

        def across(c, lift):
            curl = 0.62 * w * c * c
            return path[i] + side * w * c + inward * (curl + lift)
        ring = []
        for j in range(inner_count):
            c = j / (inner_count - 1) * 2 - 1
            wrinkle = 0.007 * math.sin(s * 60 + abs(c) * 6) * (1 - abs(c))
            ring.append(across(c, wrinkle - 0.02 * (1 - c * c)))
        for j in range(1, outer_count - 1):
            c = 1 - j / (outer_count - 1) * 2
            ridge = 0.03 * math.exp(-(c / 0.22) ** 2) * (1 - s)
            ring.append(across(c, -(thick * math.sqrt(1 - c * c) + ridge)))
        rows.append(ring)
        edges.append((across(-0.94, 0), across(0.94, 0), inward, way))
    around = len(rows[0])

    def paint(v, u, around=around):
        spot = u * around
        if spot <= inner_count - 1:
            c = abs(spot / (inner_count - 1) * 2 - 1)
            wet = mix(FLESH, FLESH_DARK, (1 - c) * 0.55 + 0.25 * math.sin(v * 60) * (1 - c))
            return mix(wet, GUM, smooth(0.50, 0.92, c) * lerp(1.0, 0.45, v)), 0.45
        c = abs(1 - (spot - inner_count + 1) / (outer_count - 1) * 2)
        return mix(mix(FLESH, FLESH_DARK, 0.35 + 0.35 * math.sin(c * 14 + v * 5)), GUM, smooth(0.80, 1.0, c) * 0.6), 0.3
    made.grid(rows, paint, bones, fiber=1.0)

    # Teeth in two uneven rows, longest near the root and the tip.
    for edge in (0, 1):
        s = 0.07
        while s < 0.95:
            i = s * 29
            low = int(i)
            place = edges[low][edge] * (1 - i + low) + edges[min(low + 1, 29)][edge] * (i - low)
            inward, way = edges[low][2], edges[low][3]
            toward = side * (0.30 if edge == 0 else -0.30)
            size = rng.uniform(0.75, 1.25) * lerp(0.165, 0.085, s)
            lean = unit(inward + toward + way * rng.uniform(0.05, 0.4))
            curve = [place - lean * 0.035, place + lean * size * 0.55, place + unit(lean - way * 0.35) * size]

            def tooth_paint(v, u):
                return mix(mix(GUM, TOOTH, smooth(0.10, 0.34, v)), (0.82, 0.76, 0.61), smooth(0.5, 1.0, v)), 0.35
            weights = bones(s, 0)
            made.tube(bezier(curve, 6), lambda v, a, size=size: size * 0.21 * (1 - v) ** 0.8 + 0.002, 7, tooth_paint, weights)
            s += rng.uniform(0.055, 0.085)

for index in range(18):  # A last ring of teeth around the throat.
    a = index / 18 * math.tau
    place = V(math.sin(a) * 0.33, 0.62, MOUTH + math.cos(a) * 0.33)
    inside = V(-math.sin(a), 0.15, -math.cos(a))
    made.tube(bezier([place - inside * 0.03, place + inside * 0.06 + V(0, 0.03, 0), place + inside * 0.13], 5), lambda v, a: 0.022 * (1 - v) + 0.002, 6, lambda v, u: (mix(GUM, TOOTH, smooth(0.1, 0.4, v)), 0.3), {"body": 1.0})


# --- Arms ---
arm_joints = []


def segment(a, b, sizes, bone, armored, around=14):
    a, b = np.array(a), np.array(b)
    n = 18
    way = b - a
    path = [a + way * i / (n - 1) for i in range(n)]
    knots = np.linspace(0, 1, len(sizes))

    def radius(v, angle):
        r = np.interp(v, knots, sizes)
        if armored:
            r *= 1 + 0.16 * max(math.cos(angle * 3), 0) * math.sin(math.pi * v) + 0.05 * math.sin(v * 22)
        return r

    def paint(v, u):
        near_joint = max(smooth(0.13, 0.03, v), smooth(0.90, 0.99, v))
        lined = 0.5 + 0.5 * math.cos(u * math.tau * 3)
        return mix(mix(ARMOR, HORN_TIP, 0.16 * lined), FLESH, near_joint * 0.7), 0.85
    made.tube(path, radius, around, paint, {bone: 1.0})


def ball(place, size, bone, color, shine):
    place = np.array(place)
    rows = []
    for i in range(9):
        p = lerp(0.04, math.pi - 0.04, i / 8)
        rows.append([place + V(math.sin(p) * math.cos(a), math.sin(p) * math.sin(a), math.cos(p)) * size for a in np.linspace(0, math.tau, 13)[:-1]])
    made.grid(rows, lambda v, u: (color, shine), {bone: 1.0})


for number, (k, shoulder, elbow, wrist, tip) in enumerate((
        (-1, (0.40, 0.42, 1.56), (0.98, 0.66, 1.74), (1.10, 0.92, 0.98), (1.02, 1.14, 0.56)),
        (1, (0.40, 0.42, 1.56), (0.98, 0.66, 1.74), (1.10, 0.92, 0.98), (1.02, 1.14, 0.56)),
        (-1, (0.44, -0.42, 1.60), (1.06, -0.62, 1.86), (1.28, -0.62, 1.06), (1.24, -0.46, 0.62)),
        (1, (0.44, -0.42, 1.60), (1.06, -0.62, 1.86), (1.28, -0.62, 1.06), (1.24, -0.46, 0.62)))):
    shoulder, elbow, wrist, tip = (V(p[0] * k, p[1], p[2]) for p in (shoulder, elbow, wrist, tip))
    arm_joints.append((shoulder, elbow, wrist, tip))
    names = ["arm_%d_%d" % (number, part) for part in (1, 2, 3)]
    ball(shoulder, 0.13, names[0], mix(FLESH, ARMOR, 0.4), 0.5)
    segment(shoulder, elbow, [0.085, 0.10, 0.062, 0.052, 0.058, 0.085], names[0], True)
    ball(elbow, 0.098, names[1], mix(ARMOR, HORN_TIP, 0.25), 0.9)
    segment(elbow, wrist, [0.075, 0.105, 0.092, 0.066, 0.052, 0.072], names[1], True)
    horn([elbow, elbow + V(k * 0.10, 0, 0.16), elbow + V(k * 0.12, -0.10, 0.30)], 0.05, {names[1]: 1.0}, 2, 8, 9)
    ball(wrist, 0.082, names[2], mix(FLESH, ARMOR, 0.35), 0.6)
    way = unit(tip - wrist)
    palm = wrist + way * 0.17
    segment(wrist, palm + way * 0.03, [0.06, 0.092, 0.104, 0.085], names[2], True, 12)
    across = unit(np.cross(way, V(0, 1, 0)))
    front = np.cross(across, way)
    for finger in range(4):
        c = (finger - 1) * 0.062 if finger < 3 else 0.0
        bend = 1 if finger < 3 else -1
        root = palm + across * c + front * 0.035 * bend
        horn([root, root + way * 0.17 + front * 0.13 * bend, root + way * 0.33 + front * 0.09 * bend, root + way * 0.36 - front * 0.05 * bend], 0.040, {names[2]: 1.0}, 3, 9, 12)


# --- Tendrils ---
tendril_joints = []
for index in range(TENDRILS):
    k = -1 if index % 2 == 0 else 1
    row = index // 2
    share = row / (TENDRILS // 2 - 1)
    inner = row % 2
    root = body_at(lerp(0.13, 0.88, share), math.radians(180 - k * (28 if inner else 58)), -0.06)
    reach = lerp(0.85, 1.45, rng.random()) * (0.55 if inner else 1.0)
    foot = V(k * reach, lerp(-1.75, 0.80, share) + rng.uniform(-0.18, 0.18), 0.035)
    path = bezier([root, root + V(k * 0.22, rng.uniform(-0.1, 0.1), -0.30), V(k * (reach + 0.45), foot[1] + rng.uniform(-0.1, 0.45), 1.25), V(k * (reach - 0.62), foot[1] + rng.uniform(-0.1, 0.35), 0.10), foot - V(0, 0.18, 0), foot], 41)
    joints = [path[round(i * 40 / TENDRIL_BONES)] for i in range(TENDRIL_BONES + 1)]
    tendril_joints.append(joints)
    size = rng.uniform(0.066, 0.092)
    turn = rng.uniform(0, 6)

    def weights(v, u, index=index):
        spot = v * TENDRIL_BONES - 0.5
        low = math.floor(spot)
        share = smooth(0.0, 1.0, spot - low)
        a, b = (min(max(b, 0), TENDRIL_BONES - 1) + 1 for b in (low, low + 1))
        result = {"tendril_%d_%d" % (index, a): 1 - share}
        name = "tendril_%d_%d" % (index, b)
        result[name] = result.get(name, 0) + share
        return result

    def radius(v, angle, size=size, turn=turn):
        r = size * lerp(1.15, 0.36, v ** 0.8) * (1 + 0.35 * smooth(0.12, 0.0, v))
        r *= 1 + 0.10 * math.cos(angle * 3 + v * 7 + turn) + 0.045 * math.sin(v * 95)
        return r * (1.0 - 0.9 * smooth(0.965, 1.0, v))

    def paint(v, u, turn=turn):
        band = 0.5 + 0.5 * math.sin(v * 95)
        color = mix(mix(TENDRIL, TENDRIL_TIP, smooth(0.45, 1.0, v)), (0.012, 0.018, 0.016), band * 0.45)
        return mix(color, FLESH, smooth(0.10, 0.0, v) * 0.6), 0.42
    made.tube(path, radius, 11, paint, weights, fiber=0.6)


# --- Into Blender ---
def turned(p):
    return (-p[0], -p[1], p[2])  # To face Blender's front.


scene = bpy.data.scenes.get("Thornmaw") or bpy.data.scenes.new("Thornmaw")
for thing in list(scene.objects):
    bpy.data.objects.remove(thing, do_unlink=True)
bpy.context.window.scene = scene
scene.render.fps = 30

mesh = bpy.data.meshes.new("Thornmaw")
# Nothing alive is perfectly smooth.
for index, point in enumerate(made.points):
    here = Vector(point)
    rough = noise.noise_vector(here * 7.0) * 0.013 + noise.noise_vector(here * 19.0) * 0.005
    if made.colors[index][0] > 0.4:
        rough *= 0.25  # Teeth.
    made.points[index] = tuple(here + rough)
mesh.from_pydata([turned(p) for p in made.points], [], made.faces)
layer = mesh.uv_layers.new(name="Paint")
metres = mesh.uv_layers.new(name="Metres")
flat = np.array([corner for face in made.uvs for corner in face], dtype=np.float32)
layer.data.foreach_set("uv", flat.ravel())
metres.data.foreach_set("uv", flat.ravel())
tone = mesh.attributes.new("tone", "FLOAT_COLOR", "POINT")
tone.data.foreach_set("color", np.array([(*c, 1.0) for c in made.colors], dtype=np.float32).ravel())
for name, values in (("shine", made.shines), ("fiber", made.fibers)):
    mesh.attributes.new(name, "FLOAT", "POINT").data.foreach_set("value", np.array(values, dtype=np.float32))
body = bpy.data.objects.new("Thornmaw", mesh)
scene.collection.objects.link(body)
work = bmesh.new()
work.from_mesh(mesh)
bmesh.ops.recalc_face_normals(work, faces=work.faces)
work.to_mesh(mesh)
work.free()
mesh.polygons.foreach_set("use_smooth", [True] * len(mesh.polygons))
mesh.set_sharp_from_angle(angle=math.radians(50))

frame = bpy.data.armatures.new("Armature")
rig = bpy.data.objects.new("Armature", frame)
scene.collection.objects.link(rig)
bpy.context.view_layer.objects.active = rig
bpy.ops.object.mode_set(mode="EDIT")


def bone(name, head, tail, parent=None):
    one = frame.edit_bones.new(name)
    one.head, one.tail = turned(head), turned(tail)
    if parent:
        one.parent = frame.edit_bones[parent]


bone("root", (0, 0, 0), (0, 0.3, 0))
frame.edit_bones["root"].use_deform = False
bone("body", (0, -0.2, HULL_HEIGHT), (0, 0.4, HULL_HEIGHT), "root")
for number, (path, out, side) in enumerate(jaw_paths):
    bone("jaw_%d_1" % number, path[0], path[14], "body")
    bone("jaw_%d_2" % number, path[14], path[29], "jaw_%d_1" % number)
for number, joints in enumerate(arm_joints):
    for part in range(3):
        bone("arm_%d_%d" % (number, part + 1), joints[part], joints[part + 1], "body" if part == 0 else "arm_%d_%d" % (number, part))
for number, joints in enumerate(tendril_joints):
    for part in range(TENDRIL_BONES):
        bone("tendril_%d_%d" % (number, part + 1), joints[part], joints[part + 1], "body" if part == 0 else "tendril_%d_%d" % (number, part))
bpy.ops.object.mode_set(mode="OBJECT")

groups = {}
for index, weights in enumerate(made.bones):
    total = sum(weights.values())
    for name, share in weights.items():
        if share > 0.001:
            groups.setdefault(name, []).append((index, share / total))
for name, members in groups.items():
    group = body.vertex_groups.new(name=name)
    for index, share in members:
        group.add([index], share, "REPLACE")
body.parent = rig
body.modifiers.new("Armature", "ARMATURE").object = rig

# A plain look for judging the shape. finish.py paints the real one.
look = bpy.data.materials.new("Thornmaw")
nodes, links = look.node_tree.nodes, look.node_tree.links
shader = next(n for n in nodes if n.type == "BSDF_PRINCIPLED")
color = nodes.new("ShaderNodeAttribute")
color.attribute_name = "tone"
links.new(color.outputs["Color"], shader.inputs["Base Color"])
shader.inputs["Roughness"].default_value = 0.42
mesh.materials.append(look)

for name, place, energy, size in (("key", (-4, -5, 6), 900, 3), ("rim", (4, 4, 5), 700, 2), ("fill", (4, -5, 2), 250, 4)):
    light = bpy.data.lights.new("Thornmaw " + name, "AREA")
    light.energy, light.size = energy, size
    lamp = bpy.data.objects.new("Thornmaw " + name, light)
    lamp.location = place
    lamp.rotation_euler = (Vector((0, 0, 1.6)) - Vector(place)).to_track_quat("-Z", "Y").to_euler()
    scene.collection.objects.link(lamp)
scene.world = bpy.data.worlds.get("Thornmaw") or bpy.data.worlds.new("Thornmaw")
print("points", len(mesh.vertices), "triangles", sum(len(p.vertices) - 2 for p in mesh.polygons), "bones", len(frame.bones))
