"""Tools for building a detailed machine in Blender. 1 unit = 1 metre, forward is +Y, right is +X."""
import bpy, bmesh, math
from mathutils import Vector as V, Matrix
pi, tau = math.pi, math.tau


def mat(name):
    m = bpy.data.materials.get(name)
    if not m: m = bpy.data.materials.new(name)
    return m


DETAIL = 1.0   # make_game.py lowers this for the copy used in the game
def few(n, least=8): return n if DETAIL >= 1 or n <= least else max(least, 2 * round(n * DETAIL / 2))


LOW = .05   # how far the tank, seat and side panels sit below where they are first drawn


def shift(names, dz, skip=()):
    for o in coll().objects:
        if o.name.startswith(names) and not o.name.startswith(skip or ("~",)): o.data.transform(Matrix.Translation((0, 0, dz)))


def coll(name="Bike"):
    c = bpy.data.collections.get(name)
    if not c: c = bpy.data.collections.new(name); bpy.context.scene.collection.children.link(c)
    return c


def clear(prefixes):
    for o in list(coll().objects):
        if any(o.name.startswith(p) for p in prefixes): bpy.data.objects.remove(o)


def put(name, bm, m, bevel=0, seg=2, angle=40, smooth=True):
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    me = bpy.data.meshes.new(name); bm.to_mesh(me); bm.free(); me.materials.append(mat(m))
    o = bpy.data.objects.new(name, me); coll().objects.link(o)
    if smooth: me.shade_smooth(); me.set_sharp_from_angle(angle=math.radians(angle))
    if bevel:
        b = o.modifiers.new("Bevel", "BEVEL"); b.width = bevel; b.segments = seg if DETAIL >= 1 else 1; b.limit_method = "ANGLE"; b.angle_limit = math.radians(angle); b.harden_normals = True
    return o


def skin(bm, rings, loop=False, caps=True):
    rs = [[bm.verts.new(p) for p in r] for r in rings]; n = len(rs[0])
    for a, b in list(zip(rs, rs[1:])) + ([(rs[-1], rs[0])] if loop else []):
        for i in range(n): bm.faces.new((a[i], a[(i + 1) % n], b[(i + 1) % n], b[i]))
    if caps and not loop: bm.faces.new(rs[0]); bm.faces.new(rs[-1])


def basis(axis):
    return V(axis).normalized().to_track_quat("Z", "Y").to_matrix()


def lathe(name, prof, at, axis, m, sides=64, bevel=0, loop=False, angle=40, caps=True):
    """Spins an outline (radius, distance along the axis)."""
    sides = few(sides); bm = bmesh.new(); q = basis(axis)
    skin(bm, [[V(at) + q @ V((r * math.cos(i * tau / sides), r * math.sin(i * tau / sides), h)) for i in range(sides)] for r, h in prof], loop, caps)
    return put(name, bm, m, bevel, 2, angle)


def cyl(name, a, b, r, m, r2=None, sides=32, bevel=.0012):
    a, b = V(a), V(b); L = (b - a).length
    return lathe(name, [(r, 0), (r if r2 is None else r2, L)], a, b - a, m, sides, bevel)


def box(name, c, size, m, bevel=.002, turn=None, seg=3):
    bm = bmesh.new(); bmesh.ops.create_cube(bm, size=1); bm.transform(Matrix.Diagonal((*size, 1)))
    if turn: bm.transform(turn.to_4x4())
    bm.transform(Matrix.Translation(c)); return put(name, bm, m, bevel, seg)


def smooth_path(pts, fillet, steps=10):
    """Bent pipe: straight runs joined by round bends."""
    steps = few(steps, 4); pts = [V(p) for p in pts]; out = [pts[0]]
    for a, b, c in zip(pts, pts[1:], pts[2:]):
        u, w = (a - b), (c - b); k = min(fillet, u.length * .49, w.length * .49); p, q = b + u.normalized() * k, b + w.normalized() * k
        out += [(p * (1 - t) ** 2 + b * 2 * t * (1 - t) + q * t * t) for t in [i / steps for i in range(steps + 1)]]
    return out + [pts[-1]]


def curve_path(pts, steps=10):
    """Loose cable through every point."""
    steps = few(steps, 4); p = [V(x) for x in pts]; p = [p[0] * 2 - p[1]] + p + [p[-1] * 2 - p[-2]]; out = []
    for a, b, c, d in zip(p, p[1:], p[2:], p[3:]):
        for i in range(steps):
            t = i / steps; out.append(.5 * ((2 * b) + (c - a) * t + (2 * a - 5 * b + 4 * c - d) * t * t + (3 * b - a - 3 * c + d) * t ** 3))
    return out + [p[-2]]


def sweep(name, path, r, m, sides=20, flat=1.0, caps=True, bevel=0):
    """Carries a circle along a path without twisting. r may be a function of 0..1."""
    sides = few(sides, 6); path = [V(p) for p in path]; path = [p for i, p in enumerate(path) if i == 0 or (p - path[i - 1]).length > 1e-5]; n = len(path); rings = []; up = None
    for i, p in enumerate(path):
        t = (path[min(i + 1, n - 1)] - path[max(i - 1, 0)]).normalized()
        if up is None: up = V((1, 0, 0)) if abs(t.x) < .9 else V((0, 0, 1))
        up = (up - t * up.dot(t)).normalized(); s = t.cross(up); k = r(i / (n - 1)) if callable(r) else r
        rings.append([p + (up * math.cos(a) * flat + s * math.sin(a)) * k for a in [j * tau / sides for j in range(sides)]])
    bm = bmesh.new(); skin(bm, rings, caps=caps); return put(name, bm, m, bevel)


def pipe(name, pts, r, m, fillet=.05, sides=24): return sweep(name, smooth_path(pts, fillet), r, m, sides)
def cable(name, pts, r=.0032, m="rubber", sides=10): return sweep(name, curve_path(pts), r, m, sides)


def spline(st, n):
    """Even, smooth slices between hand-placed ones."""
    p = [st[0]] + list(st) + [st[-1]]; out = []; seg = len(st) - 1
    for k in range(n + 1):
        f = min(k / n * seg, seg - 1e-6); i = int(f); t = f - i; a, b, c, d = p[i:i + 4]
        out.append([.5 * (2 * B + (C - A) * t + (2 * A - 5 * B + 4 * C - D) * t * t + (3 * B - A - 3 * C + D) * t ** 3) for A, B, C, D in zip(a, b, c, d)])
    return out


def body(name, st, m, n=80, sides=72, square=2.6, pinch=.12, x0=0, ripple=None):
    """A soft closed form along Y. Slices are (y, half width, top, bottom)."""
    n, sides = few(n), few(sides); rings = []
    for y, w, zt, zb in spline(st, n):
        c, h = (zt + zb) / 2, (zt - zb) / 2; ring = []
        for i in range(sides):
            a = i * tau / sides; C, S = math.cos(a), math.sin(a)
            x = w * math.copysign(abs(C) ** (2 / square), C) * (1 - pinch * max(0, S)); z = c + h * math.copysign(abs(S) ** (2 / square), S)
            if ripple: z += ripple(x / max(w, .001), y) * max(0, S)
            ring.append((x0 + x, y, z))
        rings.append(ring)
    bm = bmesh.new(); skin(bm, rings); return put(name, bm, m, angle=60)


def outline(name, pts, x0, x1, m, bevel=.003, seg=3, fillet=.01):
    """A flat plate or cover: a side outline (y, z) with rounded corners, given thickness across X."""
    P = [V((0, y, z)) for y, z in pts]; n = len(P); path = []
    for i in range(n):
        a, b, c = P[i - 1], P[i], P[(i + 1) % n]; u, w = a - b, c - b; k = min(fillet, u.length * .45, w.length * .45); p, q = b + u.normalized() * k, b + w.normalized() * k
        path += [p * (1 - t) ** 2 + b * 2 * t * (1 - t) + q * t * t for t in (0, .2, .4, .6, .8, 1)]
    bm = bmesh.new(); skin(bm, [[(x, p.y, p.z) for p in path] for x in sorted((x0, x1))]); return put(name, bm, m, bevel, seg, 35)


def bolt(name, at, axis, r=.006, m="steel", h=.006):
    a = V(axis).normalized(); lathe(name + "w", [(r * 1.5, 0), (r * 1.5, .0014)], at, a, m, 24, .0004)
    return lathe(name, [(r, 0), (r, h * .8), (r * .8, h)], V(at) + a * .0014, a, m, 6, .0005)


# --- the bones everything is measured from
RA, FA = V((0, -.70, .33)), V((0, .735, .335))          # axles
RAKE = math.radians(27.5); UP = V((0, -math.sin(RAKE), math.cos(RAKE))); FWD = V((0, math.cos(RAKE), math.sin(RAKE)))
FORK0 = FA - FWD * .025
def fork(t, x=0, f=0): return FORK0 + UP * t + FWD * f + V((x, 0, 0))


def hull(circles, n=96):
    """The outline of a belt pulled around some circles (y, z, radius)."""
    pts = [(y + r * math.cos(i * tau / 64), z + r * math.sin(i * tau / 64)) for y, z, r in circles for i in range(64)]; pts = sorted(set((round(a, 6), round(b, 6)) for a, b in pts))
    def half(ps):
        h = []
        for p in ps:
            while len(h) > 1 and (h[-1][0] - h[-2][0]) * (p[1] - h[-2][1]) - (h[-1][1] - h[-2][1]) * (p[0] - h[-2][0]) <= 0: h.pop()
            h.append(p)
        return h[:-1]
    P = half(pts) + half(pts[::-1]); return even(P, n)


def even(P, n):
    """The same closed outline with evenly spaced points."""
    P = [V((0, a, b)) for a, b in P]; P.append(P[0]); L = [0]
    for a, b in zip(P, P[1:]): L.append(L[-1] + (b - a).length)
    out = []; j = 0
    for i in range(n):
        d = L[-1] * i / n
        while L[j + 1] < d: j += 1
        out.append(P[j].lerp(P[j + 1], (d - L[j]) / max(L[j + 1] - L[j], 1e-9)))
    return [(p.y, p.z) for p in out]


def rounded(pts, fillet):
    P = [V((0, a, b)) for a, b in pts]; n = len(P); out = []
    for i in range(n):
        a, b, c = P[i - 1], P[i], P[(i + 1) % n]; u, w = a - b, c - b; k = min(fillet, u.length * .48, w.length * .48); p, q = b + u.normalized() * k, b + w.normalized() * k
        out += [p * (1 - t) ** 2 + b * 2 * t * (1 - t) + q * t * t for t in [j / 8 for j in range(9)]]
    return [(p.y, p.z) for p in out]


def cover(name, line, x0, steps, m, side=1, angle=35):
    """A cast cover: an outline pulled inward as it rises. steps are (rise, inset in metres)."""
    n = len(line); cy, cz = sum(p[0] for p in line) / n, sum(p[1] for p in line) / n; R = sum(math.hypot(p[0] - cy, p[1] - cz) for p in line) / n; rings = []
    for h, inset in steps:
        ring = []
        for i, (y, z) in enumerate(line):
            a, b = line[i - 1], line[(i + 1) % n]; t = V((0, b[0] - a[0], b[1] - a[1])).normalized(); N = V((0, t.z, -t.y)); N = N if N.y * (y - cy) + N.z * (z - cz) > 0 else -N
            ring.append((x0 + side * h, y - N.y * inset, z - N.z * inset))
        rings.append(ring)
    bm = bmesh.new(); skin(bm, rings); return put(name, bm, m, angle=angle)


def fin(name, c, sx, sy, r, z0, z1, m, bevel=.0008):
    p = rounded([(-sx, -sy), (sx, -sy), (sx, sy), (-sx, sy)], r); bm = bmesh.new(); skin(bm, [[(c[0] + a, c[1] + b, z) for a, b in p] for z in (z0, z1)]); return put(name, bm, m, bevel, 2)


def patch(name, on, side, shape, off, m, nu=70, nv=26, ribs=None, thick=.003):
    """A skin lying on another object. shape(u, v) gives (y, z) for u, v in -1..1."""
    nu, nv = few(nu), few(nv); from mathutils.bvhtree import BVHTree
    dg = bpy.context.evaluated_depsgraph_get(); tree = BVHTree.FromObject(on, dg); bm = bmesh.new(); top = []; low = []
    for i in range(nu + 1):
        a, b = [], []
        for j in range(nv + 1):
            u, v = i / nu * 2 - 1, j / nv * 2 - 1; U, W = u * math.sqrt(1 - v * v / 2.0 * .55), v * math.sqrt(1 - u * u / 2.0 * .55); y, z = shape(U, W)
            h, N, _, _ = tree.ray_cast(V((side, y, z)), V((-side, 0, 0))); 
            if h is None: h, N, _, _ = tree.find_nearest(V((side * .1, y, z)))
            if N.x * side < 0: N = -N
            e = min(1, min(1 - abs(u), 1 - abs(v)) * 9); k = off * (1 - (1 - e) ** 2) + (ribs(u, v) if ribs else 0) * e
            a.append(bm.verts.new(h + N * k)); b.append(bm.verts.new(h - N * thick))
        top.append(a); low.append(b)
    for g in (top, low):
        for i in range(nu):
            for j in range(nv): bm.faces.new((g[i][j], g[i + 1][j], g[i + 1][j + 1], g[i][j + 1]))
    o = put(name, bm, m, angle=50); return o
