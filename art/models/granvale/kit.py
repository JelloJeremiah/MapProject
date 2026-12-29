"""Tools for modeling Granvale in Blender. Everything is written the way the game sees it: metres, X right, Y up, and a model's
front toward +Z. A Model gathers faces, and notes for the game: solid blocks, doors, windows, lamps, props and smoke.
Colors tint the painted materials; "bcbcbc" leaves a material as it is. See textures.py for the materials."""
import bpy, math, json, os, random, zlib
from mathutils import Vector as V, Matrix as M, noise as N
from mathutils.bvhtree import BVHTree
from mathutils.geometry import tessellate_polygon
HERE = os.path.dirname(os.path.abspath(__file__)); OUT = os.path.join(HERE, "..", "..", "..", "maps", "granvale", "models"); os.makedirs(OUT, exist_ok=True)
LOOKS = ["plate", "corrugated", "rust", "iron", "planks", "wood", "brick", "plaster", "stone", "concrete", "canvas", "glass"]
PLAIN = "bcbcbc"; TAU = math.tau
WOODS = ["d8b68a", "c09c72", "b27a58", "b6b0a4", "96765c", "cc9a60"] # Pine, oak, chestnut, silvered, walnut, larch: as tints.
WARM, AMBER, TEAL, RED = "ffb45e", "ff8a2e", "4fe8c0", "ff3a24"
for _o in list(bpy.data.objects): bpy.data.objects.remove(_o)
models = []

def lin(h):
    c = [int(h[i:i + 2], 16) / 255 for i in (0, 2, 4)]; return V([x / 12.92 if x <= .04045 else ((x + .055) / 1.055) ** 2.4 for x in c])
def turn(x=0, y=0, z=0): return M.Rotation(math.radians(y), 4, "Y") @ M.Rotation(math.radians(x), 4, "X") @ M.Rotation(math.radians(z), 4, "Z")
def move(x=0, y=0, z=0): return M.Translation((x, y, z))
def aim(d):
    """Turns +Y toward a direction."""
    return V((0, 1, 0)).rotation_difference(V(d).normalized()).to_matrix().to_4x4()

class Model:
    def __init__(s, name, seed=1, ground=True):
        s.name = name; s.v = []; s.f = []; s.uv = []; s.tim = []; s.info = []; s.m = [M()]; s.rnd = random.Random(seed); s.ground = ground; s.vary = .13
        s.notes = {k: [] for k in ("solids", "doors", "windows", "lamps", "props", "smoke", "climbs", "glows", "puts", "turns")}; s.origin = V(); models.append(s)
    # --- where things go ---
    def at(s, m):
        class Here:
            def __enter__(_): s.m.append(s.m[-1] @ m)
            def __exit__(_, *a): s.m.pop()
        return Here()
    def place(s, m): q = s.m[-1] @ m; return [round(q[r][c], 4) for c in range(4) for r in range(3)] # Three axes, then the spot.
    def note(s, group, m=M(), **what): s.notes[group].append(dict(at=s.place(m), **what))
    def solid(s, c, size, t=M()): s.note("solids", move(*c) @ t, size=[round(x, 3) for x in size])
    def prop(s, kind, c, t=M(), color=PLAIN, size=1.): s.note("props", move(*c) @ t @ M.Scale(size, 4), kind=kind, color=color)
    def lamp(s, c, color=WARM, power=1.6, reach=8., flicker=.03): s.note("lamps", move(*c), color=color, power=power, reach=reach, flicker=flicker)
    # --- raw faces ---
    def _wood(s, look, color, vary=None, n=0):
        """Each model is built from its own kinds of wood, and no two pieces are quite alike. Uses no random numbers, so nothing else moves."""
        if look not in ("wood", "planks") or not isinstance(color, str): return color
        h = lambda t: zlib.crc32(t.encode()) / 2 ** 32
        k = .78 + .5 * h("%s %d %d" % (s.name, len(s.v), n)) if vary is None or vary > .02 else 1.; c, d = lin(color), lin(WOODS[int(h(s.name + color + look) * 6)]); return c.lerp(d, .7) * k
    def _tone(s, color, vary=None):
        k = 1 + (s.rnd.random() - .5) * 2 * (s.vary if vary is None else vary); w = (s.rnd.random() - .5) * .08; c = lin(color) if isinstance(color, str) else color; return V((c.x * k * (1 + w), c.y * k, c.z * k * (1 - w)))
    def put(s, pts, faces, uvs, look, color=PLAIN, glow=0., vary=None, tim=None, tims=None):
        """Shared points make smooth edges where the angle is slight."""
        b = len(s.v); q = s.m[-1]; s.v += [q @ V(p) for p in pts]; tone = s._tone(s._wood(look, color, vary), vary); l = LOOKS.index(look); flip = q.to_3x3().determinant() < 0
        for f, u, w in zip(faces, uvs, tims or [None] * len(faces)):
            if w is None and tim: w = [tim[i] for i in f]
            if flip: f, u, w = f[::-1], u[::-1], w and w[::-1]
            s.f.append([b + i for i in f]); s.uv.append(u); s.tim.append(w); s.info.append((l, glow, tone))
    def quad(s, a, b, c, d, look, color=PLAIN, uv=None, cell=1.5, glow=0., vary=None):
        """a, b, c, d run counterclockwise as seen from outside; a to b is along the picture."""
        a, b, c, d = map(V, (a, b, c, d)); w, h = (b - a).length, (d - a).length; n, k = max(1, round(w / cell)), max(1, round(h / cell)); u0, v0 = uv or (s.rnd.random() * 9, s.rnd.random() * 9); pts = []; tex = []
        for j in range(k + 1):
            for i in range(n + 1): x, y = i / n, j / k; pts.append(a.lerp(b, x).lerp(d.lerp(c, x), y)); tex.append(((u0 + x * w) * .5, (v0 + y * h) * .5))
        fs = [(j * (n + 1) + i, j * (n + 1) + i + 1, (j + 1) * (n + 1) + i + 1, (j + 1) * (n + 1) + i) for j in range(k) for i in range(n)]; s.put(pts, fs, [[tex[i] for i in f] for f in fs], look, color, glow, vary)
    # --- blocks ---
    def box(s, c, size, look, color=PLAIN, t=M(), solid=False, bevel=0., along=None, glow=0., vary=None, cell=1.5):
        """`along` is the way wood grain runs; the longest side if left out."""
        if solid: s.solid(c, size, t)
        x, y, z = (k / 2 for k in size); along = along or "xyz"[max(range(3), key=lambda i: size[i])]; grain = look in ("planks", "wood"); tone = s._tone(s._wood(look, color, vary), vary); u0, v0 = s.rnd.random() * 9, s.rnd.random() * 9
        with s.at(move(*c) @ t):
            if bevel:
                b = min(bevel, x * .9, y * .9, z * .9); h = (x, y, z); pts = []; idx = {}
                for sx in (-1, 1):
                    for sy in (-1, 1):
                        for sz in (-1, 1):
                            for ax in range(3): p = [sg * (h[i] - (0 if i == ax else b)) for i, sg in enumerate((sx, sy, sz))]; idx[sx, sy, sz, ax] = len(pts); pts.append(V(p))
                fs = []
                for ax in range(3):
                    o, q = (ax + 1) % 3, (ax + 2) % 3
                    for sg in (-1, 1):
                        def k(so, sq, a=ax): e = [0, 0, 0]; e[ax] = sg; e[o] = so; e[q] = sq; return idx[(*e, a)]
                        f = [k(-1, -1), k(1, -1), k(1, 1), k(-1, 1)]; fs.append(f if sg > 0 else f[::-1])
                    for so in (-1, 1): # Slanted edges that run along ax.
                        for sq in (-1, 1):
                            def e(sa, face): c3 = [0, 0, 0]; c3[ax] = sa; c3[o] = so; c3[q] = sq; return idx[(*c3, face)]
                            fs.append([e(-1, o), e(1, o), e(1, q), e(-1, q)])
                for sx in (-1, 1):
                    for sy in (-1, 1):
                        for sz in (-1, 1): fs.append([idx[sx, sy, sz, a] for a in range(3)])
                good = []; tex = []
                for f in fs:
                    n = (pts[f[1]] - pts[f[0]]).cross(pts[f[2]] - pts[f[0]]); mid = sum((pts[i] for i in f), V()) / len(f)
                    if n.dot(mid) < 0: f = f[::-1]; n = -n
                    ax = max(range(3), key=lambda i: abs(n[i])); good.append(f); tex.append([s._flat(pts[i], ax, along, grain, u0, v0) for i in f])
                s.put([p for p in pts], good, tex, look, tone, glow, 0); return
            for ax, a, b_, c_, d in ((2, (-x, -y, z), (x, -y, z), (x, y, z), (-x, y, z)), (2, (x, -y, -z), (-x, -y, -z), (-x, y, -z), (x, y, -z)), (0, (x, -y, z), (x, -y, -z), (x, y, -z), (x, y, z)),
                                     (0, (-x, -y, -z), (-x, -y, z), (-x, y, z), (-x, y, -z)), (1, (-x, y, z), (x, y, z), (x, y, -z), (-x, y, -z)), (1, (-x, -y, -z), (x, -y, -z), (x, -y, z), (-x, -y, z))):
                q = [V(p) for p in (a, b_, c_, d)]; w, h = (q[1] - q[0]).length, (q[3] - q[0]).length; n, k = max(1, round(w / cell)), max(1, round(h / cell)); pts = [q[0].lerp(q[1], i / n).lerp(q[3].lerp(q[2], i / n), j / k) for j in range(k + 1) for i in range(n + 1)]
                fs = [(j * (n + 1) + i, j * (n + 1) + i + 1, (j + 1) * (n + 1) + i + 1, (j + 1) * (n + 1) + i) for j in range(k) for i in range(n)]; s.put(pts, fs, [[s._flat(pts[i], ax, along, grain, u0, v0) for i in f] for f in fs], look, tone, glow, 0, s._sawn(pts, q, ax, size, look, along, u0))
    def _sawn(s, pts, q, ax, size, look, along, u0):
        """Tells the game how big each side of a beam or single board is (see shaders/timber.gdshaderinc). None for sheets of many boards."""
        if look != "wood" and not (look == "planks" and sorted(size)[1] <= 1.3 and max(size) <= 6): return None
        g = "xyz".index(along); one = g if ax != g else (ax + 1) % 3; two = 3 - ax - one; own = (u0 * 7.31 + ax * .31 + (.13 if q[0][ax] > 0 else 0)) % 1 * .98 + .01
        return [(p[one], p[two], size[one] * (-.5 if ax == g else .5), min(math.floor(size[two] * 500), 3999) + own) for p in pts]
    def _flat(s, p, ax, along, grain, u0, v0):
        u, v = {0: (p.z, p.y), 1: (p.x, p.z), 2: (p.x, p.y)}[ax]
        if grain and {0: "zy", 1: "xz", 2: "xy"}[ax][1] == along: u, v = v, u
        return (u + u0) * .5, (v + v0) * .5
    def beam(s, a, b, w, h=None, look="wood", color=PLAIN, solid=False, bevel=0.):
        a, b = V(a), V(b); s.box((a + b) / 2, (w, (b - a).length, h or w), look, color, aim(b - a), solid, bevel, "y")
    # --- round things ---
    def rings(s, circles, look, color=PLAIN, caps=True, upright=True, glow=0., vary=None):
        """Joins circles of points into a skin."""
        n = len(circles[0]); pts = [p for c in circles for p in c]; fs = []; tex = []; r = sum((V(circles[0][i]) - V(circles[0][i - 1])).length for i in range(n)) or sum((V(circles[-1][i]) - V(circles[-1][i - 1])).length for i in range(n)); far = [0.]
        round_ = r; r = max(.25, round(max(r, .2) * 2) / 4); tone = s._tone(s._wood(look, color, vary), vary); u0 = s.rnd.random() * 4; pole = look == "wood" and .02 < round_ < 4.4; own = (u0 * 7.31) % 1 * .98 + .01; tims = [] if pole else None
        for a, b in zip(circles, circles[1:]): far.append(far[-1] + (V(a[0]) - V(b[0])).length)
        for j in range(len(circles) - 1):
            for i in range(n):
                k = (i + 1) % n; fs.append((j * n + i, j * n + k, (j + 1) * n + k, (j + 1) * n + i)); g = ((i / n * r, far[j]), ((i + 1) / n * r, far[j]), ((i + 1) / n * r, far[j + 1]), (i / n * r, far[j + 1])); tex.append([(a + u0, b * .5) if upright else (b * .5 + u0, a) for a, b in g])
        if pole: # Round wood, with the grain along it (see shaders/timber.gdshaderinc).
            for j in range(len(circles) - 1):
                for i in range(n): tims.append([(far[j + e] - far[-1] / 2, ((i + d) / n - .5) * round_, far[-1] / 2, 4000 + math.floor(round_ * 500) + own) for d, e in ((0, 0), (1, 0), (1, 1), (0, 1))])
        s.put(pts, fs, tex, look, tone, glow, 0, None, tims)
        if caps:
            for c, rev in ((circles[0], True), (circles[-1], False)):
                mid = sum((V(p) for p in c), V()) / n
                if (V(c[0]) - mid).length < .004: continue
                e = (V(c[0]) - mid).normalized(); g = (V(c[n // 4]) - mid).normalized(); f = list(range(n)); f = f[::-1] if rev else f; s.put(c, [f], [[((V(c[i]) - mid).dot(e) * .5, (V(c[i]) - mid).dot(g) * .5) for i in f]], look, tone, glow, 0, [((V(p) - mid).dot(e), (V(p) - mid).dot(g), -(V(c[0]) - mid).length, 4000 + math.floor((V(c[0]) - mid).length * 1000) + own) for p in c] if pole else None)
    def lathe(s, a, axis, prof, look, color=PLAIN, sides=16, caps=True, glow=0., vary=None):
        """prof lists (radius, distance along the axis)."""
        q = move(*a) @ aim(axis); up = abs(V(axis).normalized().y) > .6
        s.rings([[q @ V((math.cos(i / sides * TAU) * r, t, -math.sin(i / sides * TAU) * r)) for i in range(sides)] for r, t in prof], look, color, caps, up, glow, vary)
    def cyl(s, a, b, r, look, color=PLAIN, r2=None, sides=12, caps=True, solid=False, glow=0., vary=None):
        a, b = V(a), V(b); h = (b - a).length; r2 = r if r2 is None else r2; n = max(1, round(h / 2.2)); s.lathe(a, b - a, [(r + (r2 - r) * i / n, h * i / n) for i in range(n + 1)], look, color, sides, caps, glow, vary)
        if solid: s.solid((a + b) / 2, (max(r, r2) * 1.75, h, max(r, r2) * 1.75), aim(b - a))
    def ball(s, c, r, look, color=PLAIN, sides=12, squash=1., half=False, glow=0.):
        n = max(3, sides // 2); lo = n // 2 if half else 0; s.lathe(c, (0, 1, 0), [(r * math.sin(math.pi * i / n) if 0 < i < n else .001, -r * squash * math.cos(math.pi * i / n)) for i in range(lo, n + 1)], look, color, sides, half, glow)
    def tube(s, pts, r, look="iron", color=PLAIN, sides=8, bend=None, caps=True, flange=0., solid=False, glow=0.):
        """A pipe with round bends. `flange` puts bolted joints this many metres apart."""
        pts = [V(p) for p in pts]; bend = r * 2.2 if bend is None else bend; path = [pts[0]]
        for a, b, c in zip(pts, pts[1:], pts[2:]):
            d = min(bend, (a - b).length * .48, (c - b).length * .48); p, q = b + (a - b).normalized() * d, b + (c - b).normalized() * d
            for i in range(5): t = i / 4; path.append((p * (1 - t) + b * t) * (1 - t) + (b * (1 - t) + q * t) * t)
        path.append(pts[-1]); d = (path[1] - path[0]).normalized(); e = d.orthogonal().normalized(); circles = []
        for i, p in enumerate(path):
            g = (path[min(i + 1, len(path) - 1)] - path[max(i - 1, 0)]).normalized(); e = (e - g * e.dot(g)).normalized(); h = g.cross(e); circles.append([p + (e * math.cos(k / sides * TAU) + h * math.sin(k / sides * TAU)) * r for k in range(sides)])
        s.rings(circles, look, color, caps, False, glow)
        for a, b in zip(pts, pts[1:]):
            l = (b - a).length
            if solid: s.solid((a + b) / 2, (r * 1.8, l, r * 1.8), aim(b - a))
            if flange and l > .8:
                n = max(1, round(l / flange)); g = (b - a) / l
                for i in range(n): p = a + (b - a) * ((i + .5) / n); s.cyl(p - g * r * .22, p + g * r * .22, r * 1.28, look, color, sides=sides)
    def cable(s, a, b, sag=.6, r=.018, n=10, color="55504a"):
        a, b = V(a), V(b); s.tube([a.lerp(b, i / n) - V((0, sag * 4 * (i / n) * (1 - i / n), 0)) for i in range(n + 1)], r, "iron", color, 4, 0, False)
    def wheel(s, c, axis, r, wide, tire=True, rim="8a8378", bolts=6):
        c, axis = V(c), V(axis).normalized(); a = c - axis * wide / 2; k = r * .6
        if tire:
            s.lathe(a, axis, [(k, .02), (r * .8, 0), (r * .95, wide * .08), (r, wide * .22), (r, wide * .78), (r * .95, wide * .92), (r * .8, wide), (k, wide - .02)], "iron", "4a4644", 22, False, vary=.05); q = move(*c) @ aim(axis)
            for i in range(20):
                for e in (-1, 1): s.box(q @ V((math.cos((i + e * .25) * TAU / 20) * r, e * wide * .24, math.sin((i + e * .25) * TAU / 20) * r)), (r * .05, wide * .4, r * .17), "iron", "3c3836", q.to_3x3().to_4x4() @ turn(y=-(i + e * .25) * 18), vary=.02, cell=9)
        s.lathe(a, axis, [(k * .25, wide * .2), (k * .8, wide * .3), (k, wide * .05), (k, wide * .95), (k * .8, wide * .62), (k * .34, wide * .72), (k * .3, wide * .95), (.001, wide * .97)], "plate", rim, 18, False); q = move(*c) @ aim(axis)
        for i in range(bolts): p = q @ V((math.cos(i * TAU / bolts) * k * .5, wide * .16, math.sin(i * TAU / bolts) * k * .5)); s.cyl(p, p + axis * wide * .12, r * .045, "iron", sides=5)
    # --- flat shapes with thickness ---
    def shape(s, outline, w, look, color=PLAIN, bevel=.04, narrow=None, side=0, glow=0., holes=()):
        """A side view (z, y), counterclockwise as seen from +X with Z to the left... any order works, spread over a width of 2w along X.
        `narrow(z, y)` scales the width there. side 1 or -1 makes only that skin."""
        p = [V((a, b)) for a, b in outline]; n = len(p); area = sum(p[i - 1].x * p[i].y - p[i].x * p[i - 1].y for i in range(n))
        if area < 0: p.reverse()
        near = []
        for i in range(n):
            d1, d2 = (p[i] - p[i - 1]).normalized(), (p[(i + 1) % n] - p[i]).normalized(); m = V((-(d1.y + d2.y), d1.x + d2.x)); m = m.normalized() if m.length > 1e-4 else V((-d1.y, d1.x)); near.append(p[i] + m * bevel / max(.5, m.dot(V((-d1.y, d1.x)))))
        k = narrow or (lambda z, y: 1.); tone = s._tone(color); tri = tessellate_polygon([[V((q.x, q.y, 0)) for q in near]])
        for sx in (-1, 1):
            if side and sx != side: continue
            pts = [V((sx * w * k(q.x, q.y), q.y, q.x)) for q in near]; fs = []
            for t in tri: nn = (pts[t[1]] - pts[t[0]]).cross(pts[t[2]] - pts[t[0]]); fs.append(tuple(t) if nn.x * sx > 0 else tuple(t[::-1]))
            s.put(pts, fs, [[(pts[i].z * .5, pts[i].y * .5) for i in f] for f in fs], look, tone, glow, 0)
            rim = [V((sx * (w - bevel) * k(q.x, q.y), q.y, q.x)) for q in p]; fs = [(i, (i + 1) % n, n + (i + 1) % n, n + i) for i in range(n)]; fs = [f if sx < 0 else f[::-1] for f in fs]; s.put(pts + rim, fs, [[((pts + rim)[i].z * .5, (pts + rim)[i].y * .5) for i in f] for f in fs], look, tone, glow, 0)
        if not side:
            for i in range(n):
                j = (i + 1) % n; a, b = p[i], p[j]; wa, wb = (w - bevel) * k(a.x, a.y), (w - bevel) * k(b.x, b.y); s.quad((-wa, a.y, a.x), (-wb, b.y, b.x), (wb, b.y, b.x), (wa, a.y, a.x), look, tone, (a.x + a.y, 0), glow=glow, vary=0)
    def sheet(s, fn, nu, nv, look, color=PLAIN, skip=None, size=(2, 2)):
        pts = [V(fn(i / nu, j / nv)) for j in range(nv + 1) for i in range(nu + 1)]; fs = [(j * (nu + 1) + i, j * (nu + 1) + i + 1, (j + 1) * (nu + 1) + i + 1, (j + 1) * (nu + 1) + i) for j in range(nv) for i in range(nu) if not (skip and skip((i + .5) / nu, (j + .5) / nv))]
        u0 = s.rnd.random() * 5; s.put(pts, fs, [[(u0 + (i % (nu + 1)) / nu * size[0] * .5, i // (nu + 1) / nv * size[1] * .5) for i in f] for f in fs], look, color)
    def tarp(s, a, b, c, d, sag=.6, color="b98a68", rips=3, fringe=True, n=12):
        """Cloth tied at four corners: it sags, its edges pull inward, and time has torn it."""
        a, b, c, d = map(V, (a, b, c, d)); w, h = max((b - a).length, (c - d).length), max((d - a).length, (c - b).length); seed = V((s.rnd.random() * 90, s.rnd.random() * 90, 0)); pull = .09
        def fn(u, v):
            x, y = u + (.5 - u) * pull * 4 * v * (1 - v) * abs(2 * u - 1), v + (.5 - v) * pull * 4 * u * (1 - u) * abs(2 * v - 1); p = a.lerp(b, x).lerp(d.lerp(c, x), y); e = 4 * u * (1 - u), 4 * v * (1 - v)
            p.y -= sag * (.55 * e[0] * e[1] + .32 * max(e)) + N.noise(V((u * 5, v * 5, 0)) + seed) * .1 * max(e) + .035 * math.sin(u * 23 + v * 9) * max(e); return p
        torn = [(s.rnd.random(), s.rnd.choice((s.rnd.random() * .15, .85 + s.rnd.random() * .15, s.rnd.random())), .05 + s.rnd.random() * .07) for _ in range(rips)]
        def skip(u, v): return any(((u - x) / 1.7) ** 2 + (v - y) ** 2 < (r + N.noise(V((u * 14, v * 14, 0)) + seed) * .05) ** 2 for x, y, r in torn) and min(u, 1 - u) + min(v, 1 - v) > .12
        m = max(n, int(w * 3)), max(n, int(h * 3)); s.sheet(fn, m[0], m[1], "canvas", color, skip, (w, h))
        if fringe:
            for i in range(int(w * 1.3)):
                u = s.rnd.uniform(.06, .9); l, k = s.rnd.uniform(.15, .6), s.rnd.uniform(.05, .14); p, q = fn(u, 1.), fn(min(u + k / w * 2, 1), 1.); s.sheet(lambda x, y: p.lerp(q, x) + V((math.sin(y * 4 + u * 9) * .04, -y * l, math.cos(y * 3 + u * 9) * .04)), 1, 3, "canvas", color, None, (k * 2, l))
    def warp(s, since, fn):
        """Bends everything made since then: wrecks, dents."""
        for i in range(since, len(s.v)): s.v[i] = fn(s.v[i])
    def crumple(s, since, amount, scale=.6, seed=0): s.warp(since, lambda p: p + N.noise_vector(p * scale + V((seed, seed, 0))) * amount + N.noise_vector(p * scale * 3 + V((seed, 9, 0))) * amount * .3)
    # --- building ---
    def side(s, which, w, d, y=0.):
        """The middle of an outer wall's foot, with X to the right as seen from outside and Z outward."""
        return {"F": move(0, y, d / 2), "R": move(w / 2, y, 0) @ turn(y=90), "B": move(0, y, -d / 2) @ turn(y=180), "L": move(-w / 2, y, 0) @ turn(y=-90)}[which]
    def wall(s, long, tall, look, color=PLAIN, holes=(), inner=("planks", PLAIN), thick=.24, solid=True, top=None, trim="6a5240"):
        """Stands on the X axis around 0, its outside at Z 0. holes: dict(at, wide, tall, sill, kind) with kind door, clear, room, gap or shut."""
        xs = sorted({-long / 2, long / 2, *[h["at"] + e * h["wide"] / 2 for h in holes for e in (-1, 1)]}); up = look == "planks"
        for a, b in zip(xs, xs[1:]):
            if b - a < .004: continue
            mid = (a + b) / 2; spans = [(0., tall)]
            for h in holes:
                if abs(mid - h["at"]) < h["wide"] / 2: lo, hi = h.get("sill", 0.), h.get("sill", 0.) + h["tall"]; spans = [q for p, r in spans for q in ((p, min(r, lo)), (max(p, hi), r)) if q[1] - q[0] > .004]
            for lo, hi in spans:
                s.quad((a, lo, 0), (b, lo, 0), (b, hi, 0), (a, hi, 0), look, color, (a + 50, lo), vary=.02) if not up else s._upright(a, b, lo, hi, 0, look, color, 1)
                if inner: s.quad((b, lo, -thick), (a, lo, -thick), (a, hi, -thick), (b, hi, -thick), inner[0], inner[1], (50 - b, lo), vary=.02) if inner[0] != "planks" else s._upright(a, b, lo, hi, -thick, "planks", inner[1], -1)
                if inner and lo == 0 and hi > .4: s.box((mid, .12, -thick - .03), (b - a, .32, .1), "wood", trim, along="x", vary=.03) # A skirting board, which also keeps daylight out.
                if solid: s.solid((mid, (lo + hi) / 2, -thick / 2), (b - a, hi - lo, thick))
        for a in (-long / 2, long / 2): e = 1 if a > 0 else -1; s.quad((a, 0, 0 if e > 0 else -thick), (a, 0, -thick if e > 0 else 0), (a, tall, -thick if e > 0 else 0), (a, tall, 0 if e > 0 else -thick), look, color)
        s.quad((-long / 2, tall, 0), (long / 2, tall, 0), (long / 2, tall, -thick), (-long / 2, tall, -thick), look, color)
        for h in holes:
            x, w, t, lo = h["at"], h["wide"], h["tall"], h.get("sill", 0.); kind = h.get("kind", "gap"); g = .09
            for e in (-1, 1): s.box((x + e * (w / 2 - .02), lo + t / 2, -thick / 2), (g, t, thick + .06), "wood", trim)
            s.box((x, lo + t - .02, -thick / 2), (w + g * 2.4, g * 1.4, thick + .1), "wood", trim)
            if kind == "door": s.note("doors", move(x - w / 2 + .05, lo + .01, -thick / 2), size=[w - .1, t - .07], open=h.get("open", False)); s._sill(x, w)
            elif kind == "gap": s._sill(x, w) if lo < .3 else None
            elif kind == "clear": s.note("windows", move(x, lo + t / 2, -.08), size=[w - .1, t - .08], clear=True); s.solid((x, lo + t / 2, -thick / 2), (w, t, .1))
            elif kind == "room": s.box((x, lo + t / 2, -.16), (w, t, .04), "iron", "2a2624"); s.note("windows", move(x, lo + t / 2, -.09), size=[w - .1, t - .08], clear=False, lit=h.get("lit", -1.)); s.solid((x, lo + t / 2, -thick / 2), (w, t, .1))
            elif kind == "shut":
                s.solid((x, lo + t / 2, -thick / 2), (w, t, .16)); s.box((x, lo + t / 2, -.1), (w, t, .07), "planks" if s.rnd.random() < .5 else "corrugated", s.rnd.choice(["8a7866", "7f8c86", "9a6a50"]), along="y")
            if kind in ("clear", "room") and lo > .3: s.box((x, lo - .03, .06), (w + .24, .07, .2), "wood", trim)
    def _upright(s, a, b, lo, hi, z, look, color, e): # Boards standing up.
        w, h = b - a, hi - lo; n, k = max(1, round(w / 1.5)), max(1, round(h / 1.5)); pts = [V((a + w * i / n, lo + h * j / k, z)) for j in range(k + 1) for i in range(n + 1)]; fs = [(j * (n + 1) + i, j * (n + 1) + i + 1, (j + 1) * (n + 1) + i + 1, (j + 1) * (n + 1) + i) for j in range(k) for i in range(n)]
        fs = fs if e > 0 else [f[::-1] for f in fs]; s.put(pts, fs, [[(pts[i].y * .5 + .37, pts[i].x * .5) for i in f] for f in fs], look, color, 0, .02)
    def _sill(s, x, w): # A slope up to the floor, so nobody trips.
        s.box((x, .04, .22), (w + .2, .1, .5), "planks", "8a7a68", turn(x=9), along="x"); s.solid((x, .0, .32), (w + .2, .1, .75), turn(x=11))
    def floor(s, x0, z0, x1, z1, y, holes=(), look="planks", color="8a7a6a", thick=.2, under="5f5248", solid=True):
        """Its top is at y. holes are (x0, z0, x1, z1)."""
        parts = [(x0, z0, x1, z1)]
        for a, b, c, d in holes:
            new = []
            for p in parts:
                if c <= p[0] or a >= p[2] or d <= p[1] or b >= p[3]: new.append(p); continue
                m0, m1 = max(b, p[1]), min(d, p[3]); new += [q for q in ((p[0], p[1], p[2], m0), (p[0], m1, p[2], p[3]), (p[0], m0, max(a, p[0]), m1), (min(c, p[2]), m0, p[2], m1)) if q[2] - q[0] > .01 and q[3] - q[1] > .01]
            parts = new
        for a, b, c, d in parts: s.box(((a + c) / 2, y - thick / 2, (b + d) / 2), (c - a, thick, d - b), look, color, solid=solid, along="x", vary=.04)
    def stairs(s, foot, way, rise, wide=1., slope=1.3, color="7a6450", rail=True, look="planks"):
        """Up from foot (x, y, z) toward way (x, z). It needs a hole above of its whole length."""
        n = round(rise / .19); run = rise * slope; a = math.degrees(math.atan2(-way[0], -way[1])); f = V(foot); w = V((way[0], 0, way[1])); s.note("climbs", start=[*(s.m[-1] @ (f - w * .45))], end=[*(s.m[-1] @ (f + w * (run + .5) + V((0, rise, 0))))])
        with s.at(move(*foot) @ turn(y=a)): # Climbs toward -Z.
            for i in range(n): s.box((0, rise * (i + 1) / n - .03, -run * (i + .5) / n), (wide, .06, run / n + .05), look, color, along="x")
            l = math.hypot(run, rise); t = turn(x=math.degrees(math.atan2(rise, run))); s.solid((0, rise / 2 - .05 * run / l, .13 - run / 2 - .05 * rise / l), (wide, .1, l), t)
            for e in (-1, 1):
                s.box((e * (wide / 2 - .03), rise / 2 - .1, -run / 2), (.07, .26, l), "wood", color, t, along="z")
                if rail:
                    s.beam((e * wide / 2, .95, 0), (e * wide / 2, rise + .95, -run), .05, color="5e5046")
                    for i in range(4): z = -run * (i + .1) / 3.4; s.cyl((e * wide / 2, -z / run * rise, z), (e * wide / 2, -z / run * rise + .95, z), .022, "iron", sides=5)
    def rail(s, a, b, look="iron", color="7a6e62", solid=True):
        a, b = V(a), V(b); l = (b - a).length; n = max(1, round(l / 1.2))
        for h in (.55, 1.): s.tube([a + V((0, h, 0)), b + V((0, h, 0))], .025, look, color, 5)
        for i in range(n + 1): p = a.lerp(b, i / n); s.cyl(p, p + V((0, 1., 0)), .025, look, color, sides=5)
        if solid: d = (b - a).normalized(); s.solid((a + b) / 2 + V((0, .55, 0)), (l, 1.1, .1), M.Rotation(math.atan2(-d.z, d.x), 4, "Y"))
    def roof(s, x0, z0, x1, z1, y, high, look="corrugated", color="8f8378", over=.35, patches=3, ends=None):
        """A pitched roof with its ridge along X. ends: (look, color) of the gable walls."""
        mid = (z0 + z1) / 2; half = (z1 - z0) / 2 + over; l = math.hypot(half, high + high * over / ((z1 - z0) / 2)); drop = high * half / ((z1 - z0) / 2); a = math.degrees(math.atan2(drop, half)); w = x1 - x0 + over * 2; cx = (x0 + x1) / 2
        for e in (-1, 1):
            with s.at(move(cx, y + high - drop / 2 + .06, mid + e * half / 2) @ turn(x=e * a)):
                s.box((0, 0, 0), (w, .07, l + .1), look, color, vary=.05); s.solid((0, 0, 0), (w, .14, l))
                for _ in range(patches): s.box((s.rnd.uniform(-w * .4, w * .4), .05, s.rnd.uniform(-l * .35, l * .35)), (s.rnd.uniform(.7, 1.6), .04, s.rnd.uniform(.6, 1.3)), s.rnd.choice(["corrugated", "plate", "rust", "planks"]), s.rnd.choice(["9a7a60", "6f7f7a", "a89a80", PLAIN]), turn(y=s.rnd.uniform(-12, 12)))
        s.box((cx, y + high + .1, mid), (w, .08, .34), "rust")
        if ends:
            for x, e in ((x0, -1), (x1, 1)):
                pts = [V((x, y, z0)), V((x, y, z1)), V((x, y + high, mid))]; f = (0, 1, 2) if e < 0 else (2, 1, 0); s.put(pts, [f], [[(pts[i].z * .5, pts[i].y * .5) for i in f]], *ends); s.put(pts, [f[::-1]], [[(pts[i].z * .5, pts[i].y * .5) for i in f[::-1]]], *ends); s.solid((x, y + high * .4, mid), (.2, high * .8, (z1 - z0) * .55))
    def lampshade(s, c, r=.22, color=WARM, power=1.5, reach=7., drop=.5, shade="5a6a62"):
        c = V(c); s.cyl(c, c + V((0, drop, 0)), .012, "iron", sides=4); s.lathe(c - V((0, .02, 0)), (0, 1, 0), [(r, 0), (r * .8, r * .35), (r * .25, r * .6), (.03, r * .8)], "plate", shade, 12, False); s.ball(c + V((0, -.01, 0)), r * .34, "glass", color, 8, glow=1.); s.note("glows", move(*(c - V((0, .08, 0)))), color=color, size=r * 5)
        if power: s.lamp(c - V((0, .25, 0)), color, power, reach)
    # --- shade and saving ---
    def finish(s, rays=14, reach=2.2):
        me = bpy.data.meshes.new(s.name); flip = lambda p: (p.x - s.origin.x, -(p.z - s.origin.z), p.y - s.origin.y); pts = [flip(p) for p in s.v]; me.from_pydata(pts, [], s.f); me.polygons.foreach_set("use_smooth", [True] * len(me.polygons)); me.update(); me.set_sharp_from_angle(angle=math.radians(36))
        one, two, three, four = (me.uv_layers.new(name=k) for k in ("UVMap", "Kind", "TimberPlace", "TimberSize")); col = me.color_attributes.new("Color", "FLOAT_COLOR", "CORNER"); me.color_attributes.active_color = col; vs = [V(p) for p in pts]; fs = list(s.f)
        if s.ground: k = len(vs); r = 60; vs += [V((-r, -r, 0)), V((r, -r, 0)), V((r, r, 0)), V((-r, r, 0))]; fs = fs + [[k, k + 1, k + 2, k + 3]]
        tree = BVHTree.FromPolygons(vs, fs); rnd = random.Random(3); ways = []
        for i in range(rays): z = math.sqrt((i + .5) / rays); a = i * 2.39996; q = math.sqrt(1 - z * z); ways.append(V((math.cos(a) * q, math.sin(a) * q, z)))
        seen = {}; normals = [tuple(c.vector) for c in me.corner_normals]; u1, u2, u3, u4, cc = [], [], [], [], []; li = 0
        for p, uv, tim, (l, glow, tone) in zip(me.polygons, s.uv, s.tim, s.info):
            for i, t, sawn in zip(p.vertices, uv, tim or [(0, 0, 0, 0)] * len(uv)):
                n = normals[li]; li += 1; key = (i, round(n[0], 1), round(n[1], 1), round(n[2], 1)); ao = seen.get(key)
                if ao is None:
                    n = V(n); mid = p.center; o = vs[i].lerp(mid, .3) + n * .02; e = n.orthogonal().normalized(); g = n.cross(e); hit = 0.
                    for w in ways:
                        d = tree.ray_cast(o, e * w.x + g * w.y + n * w.z, reach)[3]
                        if d is not None: hit += 1 - (d / reach) ** .7 * .8
                    ao = seen[key] = max(0., 1 - hit / rays)
                u1 += t; u2 += (l, 1 - glow); u3 += (sawn[0], 1 - sawn[1]); u4 += (sawn[2], 1 - sawn[3]); cc += (*tone, ao)
        one.data.foreach_set("uv", u1); two.data.foreach_set("uv", u2); three.data.foreach_set("uv", u3); four.data.foreach_set("uv", u4); col.data.foreach_set("color", cc); me.materials.append(bpy.data.materials.get("grunge") or bpy.data.materials.new("grunge")); o = bpy.data.objects.new(s.name, me); bpy.context.scene.collection.objects.link(o); me.calc_loop_triangles(); s.tris = len(me.loop_triangles); return o

def export(name):
    done = [m.finish() for m in models]; bpy.ops.object.select_all(action="DESELECT")
    for o in done: o.select_set(True)
    bpy.context.view_layer.objects.active = done[0]
    bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, name + ".glb"), use_selection=True, export_format="GLB", export_materials="PLACEHOLDER", export_vertex_color="ACTIVE", export_all_vertex_colors=False, export_animations=False)
    notes = {m.name: {k: v for k, v in m.notes.items() if v} for m in models}; json.dump(notes, open(os.path.join(OUT, name + ".json"), "w"), separators=(",", ":"), default=lambda v: round(v, 4))
    print("MODELS", name, [(m.name, m.tris) for m in models], sum(m.tris for m in models))

def picture(path, cols=4, size=(1800, 1100), view=(1, -1.25, .62)):
    """One quick sheet of everything made so far, to check shapes."""
    obs = [o for o in bpy.data.objects if o.type == "MESH"]; big = [max(o.dimensions) * 1.02 for o in obs]; rows = [obs[i:i + cols] for i in range(0, len(obs), cols)]; y = 0; right = V((1.25, 1, 0)).normalized(); into = V((-1, 1.25, 0)).normalized(); up = V(view).normalized().cross(right) * -1
    d = -V(view).normalized(); rgt = d.cross(V((0, 0, 1))).normalized(); upp = rgt.cross(d); cell = 1.
    for i, o in enumerate(obs):
        c = sum((V(b) for b in o.bound_box), V()) / 8; k = 1 / (max(o.dimensions) or 1); spot = rgt * (i % cols) * 1.12 - upp * (i // cols) * .86; o.scale = (k,) * 3; o.location = spot - c * k
    sc = bpy.context.scene; cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam")); sc.collection.objects.link(cam); sc.camera = cam; cam.data.type = "ORTHO"; n = len(rows); cam.location = rgt * (min(cols, len(obs)) - 1) * .56 - upp * (n - 1) * .43 - d * 30; cam.rotation_euler = d.to_track_quat("-Z", "Y").to_euler(); cam.data.ortho_scale = max(min(cols, len(obs)) * 1.14, n * .88 * size[0] / size[1])
    sc.render.engine = "BLENDER_WORKBENCH"; sh = sc.display.shading; sh.color_type = "VERTEX"; sh.light = "STUDIO"; sh.show_cavity = True; sh.show_shadows = True; sh.show_backface_culling = False; sc.render.resolution_x, sc.render.resolution_y = size; sc.render.image_settings.file_format = "JPEG"; sc.view_settings.view_transform = "Standard"; sc.render.filepath = path; bpy.ops.render.render(write_still=True)
