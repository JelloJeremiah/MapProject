"""Sculpts the bones of a colossal desert beast and exports them for the game.
Every bone is a solid worked out as a distance field: rounded pieces melt together, then sockets, openings and cracks are carved out.
Run: blender -b --factory-startup -P make_titan.py -- [part ...]     (no part = all, then export)
Forward is +Y, up is +Z, metres."""
import bpy, sys, os, math, time
import numpy as np
import openvdb as vdb
from mathutils import noise as N, Vector as V
HERE = os.path.dirname(os.path.abspath(__file__)); OUT = os.path.join(HERE, "..", "..", "..", "maps", "cinder_wells", "models"); os.makedirs(OUT, exist_ok=True)
for o in list(bpy.data.objects): bpy.data.objects.remove(o)
rng = np.random.default_rng(7)


class Field:
    """A block of space. d is the distance to the surface, negative inside."""
    def __init__(s, lo, hi, step, mirror=False):
        s.step = step; s.lo = np.array(lo, float); n = np.ceil((np.array(hi) - s.lo) / step).astype(int) + 1
        ax = [np.float32(s.lo[i] + np.arange(n[i]) * step) for i in range(3)]
        s.x, s.y, s.z = np.meshgrid(*ax, indexing="ij", sparse=True); s.rx = s.x; s.n = n
        if mirror: s.x = np.abs(s.x)
        s.d = np.full(n, 9., np.float32); s.tag = np.zeros(n, np.float32); s.split = np.zeros(n, np.float32)
    def ball(s, c, r, turn=0):
        """An egg shape. turn leans it sideways about the forward axis."""
        X, Y, Z = s.x - c[0], s.y - c[1], s.z - c[2]
        if turn: C, S = math.cos(turn), math.sin(turn); X, Z = X * C + Z * S, Z * C - X * S
        k = np.sqrt((X / r[0]) ** 2 + (Y / r[1]) ** 2 + (Z / r[2]) ** 2); return (k - 1) * min(r)
    def rod(s, a, b, ra, rb, squash=(1, 1, 1)):
        a, b = np.array(a, float), np.array(b, float); q = 1 / np.array(squash, float); A, B = a * q, b * q; ab = B - A
        X, Y, Z = s.x * q[0] - A[0], s.y * q[1] - A[1], s.z * q[2] - A[2]; t = np.clip((X * ab[0] + Y * ab[1] + Z * ab[2]) / max(ab @ ab, 1e-9), 0, 1)
        return (np.sqrt((X - t * ab[0]) ** 2 + (Y - t * ab[1]) ** 2 + (Z - t * ab[2]) ** 2) - (ra + (rb - ra) * t)) * min(squash)
    def chain(s, pts, radii, squash=(1, 1, 1), melt=.15):
        out = None
        for (a, b), (ra, rb) in zip(zip(pts, pts[1:]), zip(radii, radii[1:])): out = melted(out, s.rod(a, b, ra, rb, squash), melt)
        return out
    def add(s, f, melt=.25): s.d = melted(s.d, f, melt)
    def cut(s, f, melt=.15): s.d = -melted(-s.d, f, melt)
    def rough(s, amount, scale, seed=0, octaves=4):
        """Weathering: broad dents, then finer pitting."""
        s.d = s.d + clouds(s, scale, seed, octaves) * amount
    def grain(s, amount, across=.13, along=1.5, seed=3):
        """Fine grooves that run the length of a bone, as old bone weathers."""
        s.d = s.d + np.abs(clouds(s, across, seed, 2, along / across)) * amount
    def cracks(s, count, depth, wide, seed=0, length=1.6):
        """Thin splits that wander over the surface."""
        r = np.random.default_rng(seed); near = np.argwhere(np.abs(s.d) < s.step)
        for _ in range(count):
            p = s.lo + near[r.integers(len(near))] * s.step; way = r.normal(size=3); way[1] *= 2; way /= np.linalg.norm(way); pts = [p]
            for _ in range(6): way = way + r.normal(size=3) * .35; way /= np.linalg.norm(way); pts.append(pts[-1] + way * length / 6)
            for a, b in zip(pts, pts[1:]):
                lo = np.maximum(((np.minimum(a, b) - s.lo) / s.step - 5).astype(int), 0); hi = np.minimum(((np.maximum(a, b) - s.lo) / s.step + 6).astype(int), s.n)
                if (hi <= lo).any(): continue
                q = tuple(slice(l, h) for l, h in zip(lo, hi)); G = [s.lo[i] + np.arange(lo[i], hi[i]) * s.step for i in range(3)]; X, Y, Z = np.meshgrid(*G, indexing="ij"); ab = b - a
                t = np.clip(((X - a[0]) * ab[0] + (Y - a[1]) * ab[1] + (Z - a[2]) * ab[2]) / (ab @ ab), 0, 1); f = np.sqrt((X - a[0] - t * ab[0]) ** 2 + (Y - a[1] - t * ab[1]) ** 2 + (Z - a[2] - t * ab[2]) ** 2) - wide
                s.d[q] = np.maximum(s.d[q], np.minimum(-f, s.d[q] + depth)); s.split[q] = np.maximum(s.split[q], np.clip(1.3 - (f + wide) / (wide * 1.6), 0, 1))


def melted(a, b, k):
    if a is None: return b
    if k <= 0: return np.minimum(a, b)
    h = np.maximum(k - np.abs(a - b), 0) / k; return np.minimum(a, b) - h * h * k * .25


def clouds(s, scale, seed, octaves, long=1.):
    """Smooth random lumps, about -1 to 1."""
    out = np.zeros(s.n, np.float32); amp, total = 1., 0.
    r = np.random.default_rng(seed)
    for _ in range(octaves):
        G = r.uniform(-1, 1, (24, 24, 24)).astype(np.float32); idx = []
        for i, a in enumerate((s.rx, s.y, s.z)):
            u = a.ravel() / (scale * (long if i == 1 else 1)) + 100.; f = np.floor(u); t = u - f; idx.append((f.astype(int) % 24, (f.astype(int) + 1) % 24, (t * t * (3 - 2 * t)).astype(np.float32)))
        (x0, x1, tx), (y0, y1, ty), (z0, z1, tz) = idx
        P = G[x0] * (1 - tx)[:, None, None] + G[x1] * tx[:, None, None]; P = P[:, y0] * (1 - ty)[None, :, None] + P[:, y1] * ty[None, :, None]; P = P[:, :, z0] * (1 - tz) + P[:, :, z1] * tz
        out += P * amp; total += amp; amp *= .5; scale *= .47
    return out / total * 1.7


def shade(p, n, hollow, tooth=0.):
    """Bone color for a point: bleached on top, stained in hollows and low down."""
    a = N.fractal(V(p) * .7, 1., 2., 4) * .5 + .5; b = N.fractal(V(p) * 3.1 + V((9, 3, 1)), 1., 2., 3) * .5 + .5
    c = np.array((.72, .65, .52)) * (.86 + .26 * a); c = c + (np.array((.84, .80, .70)) - c) * max(n[2], 0) * .55
    c = c + (np.array((.50, .36, .23)) - c) * np.clip((N.fractal(V((p[0] * 2.2, p[1] * .7, p[2] * 2.2)), 1., 2., 4) * .5 + .02) * 2.6, 0, 1) * .6
    c = c + (np.array((.19, .125, .085)) - c) * hollow
    if tooth: c = c * (1 - tooth) + np.array((.80, .70, .50)) * (.75 + .35 * a) * tooth
    return np.clip(c, 0, 1)


def build(name, s, tris, dark=1., teeth=None):
    """Turns the field into a mesh, lightens it to the wanted size and paints it."""
    d = s.d
    if teeth is not None: s.tag = np.clip(.5 - (teeth - d) * 12, 0, 1); d = np.minimum(d, teeth)
    for i in range(3):
        for e in (0, -1): q = [slice(None)] * 3; q[i] = e; d[tuple(q)] = np.maximum(d[tuple(q)], s.step)
    g = vdb.FloatGrid(background=1.); g.copyFromArray(np.clip(d, -1, 1)); pts, quads = g.convertToQuads(isovalue=0.)
    me = bpy.data.meshes.new(name); me.from_pydata((pts * s.step + s.lo).tolist(), [], quads[:, ::-1].tolist()); me.update()
    o = bpy.data.objects.new(name, me); bpy.context.scene.collection.objects.link(o); bpy.context.view_layer.objects.active = o
    vol = sum((V(me.vertices[p.vertices[0]].co).dot(p.normal) * p.area) for p in me.polygons)
    if vol < 0: me.flip_normals()
    sm = o.modifiers.new("s", "SMOOTH"); sm.factor = .5; sm.iterations = 1
    if len(quads) * 2 > tris: dm = o.modifiers.new("d", "DECIMATE"); dm.ratio = tris / (len(quads) * 2)
    dg = bpy.context.evaluated_depsgraph_get(); m2 = bpy.data.meshes.new_from_object(o.evaluated_get(dg)); o.modifiers.clear(); o.data = m2; me = m2; me.shade_smooth()
    # Hollows: how much solid lies just outside the surface.
    wide = max(int(.35 / s.step), 2); solid = np.pad((d < 0).astype(np.float32), 1)[1:-1, 1:-1, 1:-1]
    for ax in range(3):
        c = np.cumsum(np.concatenate([np.zeros_like(np.take(solid, [0], ax)), solid], ax), ax); n = solid.shape[ax]; i = np.arange(n); hi = np.minimum(i + wide + 1, n); lo = np.maximum(i - wide, 0); solid = (np.take(c, hi, ax) - np.take(c, lo, ax)) / (2 * wide + 1)
    col = me.color_attributes.new("Color", "BYTE_COLOR", "POINT"); buf = np.ones((len(me.vertices), 4), np.float32)
    for v in me.vertices:
        i = np.clip(np.round((np.array(v.co) - s.lo) / s.step).astype(int), 0, s.n - 1); hol = np.clip((solid[tuple(i)] - .53) * 4.2, 0, 1) * dark; buf[v.index, :3] = shade(v.co, v.normal, hol, float(s.tag[tuple(i)])) * (1 - .72 * s.split[tuple(i)])
    col.data.foreach_set("color_srgb", buf.ravel()); m = bpy.data.materials.get("bone") or bpy.data.materials.new("bone"); me.materials.clear(); me.materials.append(m)
    me.calc_loop_triangles(); print("BONE", name, len(me.loop_triangles), "size", [round(x, 2) for x in o.dimensions], round(time.time() - T0)); return o


def tooth(s, root, way, size, curve):
    """A curved, pointed fang."""
    way = np.array(way, float); way /= np.linalg.norm(way); c = np.array(curve, float); p = [np.array(root) + way * size * t + c * size * t * t for t in (-.35, 0, .3, .6, .85, 1.)]
    return s.chain(p, [size * r for r in (.13, .19, .165, .115, .055, .012)], melt=.02)


# ---------------------------------------------------------------- the pieces
def skull():
    s = Field((-3.7, -6.6, -.7), (3.7, 6.7, 6.6), .042, True)
    s.add(s.ball((0, -3.3, 2.75), (1.55, 1.9, 1.25)), 0)                                                    # braincase
    s.add(s.chain([(1.0, -1.6, 1.95), (.98, 1.2, 1.75), (.78, 3.6, 1.65), (.40, 5.35, 1.75)], [.62, .62, .56, .52]), .35)      # upper jaw
    s.add(s.chain([(.42, -2.6, 3.55), (.50, -.6, 3.5), (.36, 2.2, 2.95), (.22, 4.6, 2.35), (.12, 5.6, 1.95)], [.58, .46, .40, .36, .34]), .4)   # nose ridge
    s.add(s.ball((0, 1.6, 2.15), (.78, 4.0, .72)), .4); s.add(s.ball((0, 5.45, 1.85), (.60, .68, .54)), .3); s.add(s.chain([(.12, 5.7, 1.75), (.1, 6.05, 1.35), (.05, 6.1, .95)], [.36, .24, .06]), .2)   # snout and its blunt tip
    s.add(s.chain([(.75, -.1, 3.45), (1.45, -1.05, 3.75), (1.95, -2.2, 3.7), (1.85, -3.2, 3.55)], [.34, .42, .46, .42]), .3)       # heavy brow
    s.add(s.chain([(1.15, .6, 1.85), (1.75, -.9, 1.55), (2.15, -2.7, 1.6), (2.1, -4.1, 1.9)], [.36, .33, .34, .42]), .22)        # cheekbone
    s.add(s.chain([(1.9, -2.55, 3.6), (2.15, -2.75, 2.6), (2.15, -2.8, 1.7)], [.34, .24, .3]), .2)                              # bar behind the eye
    s.add(s.chain([(1.75, -3.1, 3.5), (1.95, -4.4, 3.35), (1.75, -5.2, 3.1)], [.36, .3, .36]), .2)                              # temple bar
    s.add(s.chain([(1.75, -5.1, 3.1), (1.9, -4.8, 2.2), (1.95, -4.4, 1.35), (1.95, -4.35, 1.05)], [.36, .33, .36, .34]), .2)       # jaw hinge
    s.add(s.chain([(0, -4.7, 3.35), (.95, -5.25, 3.45), (1.75, -5.2, 3.15)], [.5, .4, .36]), .25); s.add(s.ball((0, -5.1, 2.3), (.5, .5, .45)), .2)   # back of the head, neck joint
    s.add(s.chain([(1.75, -3.0, 3.85), (2.25, -4.1, 4.55), (2.6, -5.1, 5.35), (2.72, -5.75, 6.15)], [.50, .38, .24, .05]), .28)       # great horns, swept back
    s.add(s.chain([(2.05, -2.0, 3.75), (2.45, -2.25, 4.15), (2.65, -2.7, 4.55)], [.32, .20, .04]), .2)                          # brow spike
    s.add(s.chain([(2.2, -3.0, 1.55), (2.6, -3.5, 1.5), (2.85, -4.1, 1.6)], [.3, .19, .04]), .18)                              # cheek spike
    for y, z, r in ((3.9, 2.75, .34), (2.7, 3.1, .3), (1.5, 3.4, .28), (.3, 3.7, .26)): s.add(s.chain([(0, y, z - .25), (0, y - .28, z + .28)], [r, .05]), .22)   # knobs along the nose
    s.rough(.035, 1.5, 1, 2)
    s.cut(s.ball((2.0, -1.5, 2.62), (1.25, .82, .80), -.15), .22); s.cut(s.ball((1.0, -1.75, 2.6), (.75, .6, .55)), .2)            # eye sockets, deep and tapering
    s.cut(s.ball((1.45, .65, 2.68), (.85, .92, .42), .35), .16); s.cut(s.ball((1.05, 2.15, 2.42), (.6, .44, .24), .35), .12)     # openings before the eye
    s.cut(s.ball((.52, 4.55, 2.42), (.42, .62, .27), .3), .12)                                                           # nostrils
    s.cut(s.ball((2.0, -3.75, 2.62), (1.05, .72, .60)), .16); s.cut(s.ball((1.0, -4.0, 3.75), (.52, .72, .75)), .16)               # temple openings
    s.cut(s.ball((0, 1.3, 1.05), (.82, 4.2, .72)), .15); s.cut(s.ball((0, 0, 2.45), (.52, 3.4, .5)), .1); s.cut(s.ball((0, -5.6, 2.75), (.3, 1.4, .27)), .1)   # palate, hollow snout, spinal hole
    s.rough(.016, .3, 2, 3); s.grain(.030); s.cracks(46, .13, .042, 3, 2.3)
    T = None; r = np.random.default_rng(5)
    for side in (-1, 1):
        for i in range(15):
            if (side, i) in ((-1, 3), (1, 6), (1, 11), (-1, 9)): continue                                                    # lost long ago
            t = i / 14; y = 5.55 - t * 6.2; x = np.interp(y, [-.7, 1.2, 3.6, 5.0, 5.6], [1.08, 1.04, .86, .55, .30]) * side; L = (.62 + .55 * math.exp(-((t - .22) / .16) ** 2) + .16 * r.uniform(-1, 1)) * (1 - .35 * t)
            old = s.x; s.x = s.rx; f = tooth(s, (x, y, float(np.interp(y, [-.7, 1.2, 3.6, 5.4], [1.16, 1.08, 1.06, 1.24]))), (.10 * side, .10, -1), L, (0, -.22, .04)); s.x = old; T = melted(T, f, 0)
    return build("Skull", s, 62000, teeth=T)


def jaw():
    s = Field((-2.7, -5.4, -1.2), (2.7, 5.9, 2.7), .05, True)
    s.add(s.chain([(1.9, -4.5, .55), (1.85, -3.0, .35), (1.5, -.6, .12), (1.05, 2.4, .05), (.60, 4.4, .20), (.18, 5.2, .32)], [.44, .56, .54, .50, .50, .46], (.72, 1, 1.25)), 0)
    s.add(s.chain([(1.75, -3.4, .7), (1.78, -3.0, 1.55), (1.72, -3.35, 2.1)], [.5, .34, .16], (.6, 1, 1)), .3); s.add(s.ball((1.9, -4.75, .85), (.42, .32, .34)), .2)
    s.add(s.chain([(1.2, -.4, .42), (.92, 2.4, .42), (.45, 4.6, .55)], [.3, .27, .26]), .2)
    s.rough(.03, 1.3, 11, 2); s.cut(s.ball((2.1, -2.55, .55), (.9, .62, .24)), .12); s.rough(.014, .3, 12, 3); s.grain(.028); s.cracks(26, .12, .042, 13, 1.6); T = None; r = np.random.default_rng(9)
    for side in (-1, 1):
        for i in range(13):
            if (side, i) in ((1, 2), (-1, 7), (1, 9)): continue
            t = i / 12; y = 4.95 - t * 5.3; x = np.interp(y, [-.4, 2.4, 4.6, 5.0], [1.2, .92, .44, .28]) * side; L = (.55 + .42 * math.exp(-((t - .14) / .14) ** 2) + .13 * r.uniform(-1, 1)) * (1 - .3 * t)
            old = s.x; s.x = s.rx; f = tooth(s, (x, y, .72), (.12 * side, .12, 1), L, (0, -.2, -.04)); s.x = old; T = melted(T, f, 0)
    return build("Jaw", s, 26000, teeth=T)


def spine(name, spike, wing, seed, tris=6500):
    """One vertebra: a waisted drum, an arch over the nerve hole, a tall blade and two wings."""
    s = Field((-2.1, -1.35, -1.0), (2.1, 1.25, 1.0 + spike + .5), .045, True)
    s.add(s.rod((0, -.78, 0), (0, .78, 0), .60, .60), 0); s.cut(s.ball((1.05, 0, -.1), (.55, .62, .75)), .2); s.cut(s.ball((0, 0, -1.0), (.5, .55, .5)), .2)
    for y in (-.86, .86): s.cut(s.ball((0, y * 1.12, 0), (.42, .22, .42)), .08)
    s.add(s.rod((.42, -.1, .45), (.36, -.1, 1.05), .24, .24), .15); s.add(s.rod((0, -.45, 1.15), (0, .4, 1.1), .28, .26), .2); s.cut(s.rod((0, -2, .78), (0, 2, .78), .2, .2), .05)
    s.add(s.chain([(0, 0, 1.1), (0, -.22, 1.1 + spike * .55), (0, -.42, 1.1 + spike)], [.30, .23, .27], (.55, 1.5, 1)), .25)
    s.add(s.chain([(.35, 0, .85), (.35 + wing * .6, -.12, 1.0), (.35 + wing, -.25, 1.02)], [.27, .17, .22], (1, 1.2, .75)), .2)
    for y, z in ((.72, 1.12), (-.74, 1.0)): s.add(s.rod((.34, y * .5, 1.0), (.36, y, z), .18, .14), .15)
    s.rough(.03, .7, seed, 2); s.rough(.014, .2, seed + 1, 2); s.grain(.02); s.cracks(8, .1, .04, seed, .8); return build(name, s, tris)


def rib(name, share, seed, tris=5200):
    """A rib for the right side: two heads on the spine, a flat curving blade and a thickened, worn end. share < 1 is snapped off."""
    s = Field((-.6, -1.4, -9.3), (5.3, 1.0, 1.2), .055); pts, rad = [], []
    for i in range(17):
        t = i / 16; a = -.35 + t * 2.75; pts.append((2.15 + 2.55 * math.sin(a - .55) * (1 - .10 * t), -.75 * t * t + .12 * math.sin(t * 5), -3.75 + 4.15 * math.cos(a) * (1.02 if a < 1.57 else 1.22))); rad.append(.30 - .10 * t + .09 * max(0, t - .86) / .14 + .05 * max(0, .12 - t) / .12)
    s.add(s.chain(pts, rad, (.72, 1.5, 1), .1), 0); a = np.array(pts[0]); s.add(s.rod(a, a + (-.35, .05, -.2), .28, .34), .15); s.add(s.rod(pts[1], np.array(pts[1]) + (-.1, .1, .45), .24, .22), .15)
    s.rough(.025, 1.4, seed, 2); s.rough(.012, .2, seed + 1, 2); s.cracks(12, .1, .045, seed, 1.2)
    if share < 1:                                                                                                       # a splintered break
        i = share * 16; p = np.array(pts[int(i)]); w = np.array(pts[int(i) + 1]) - p; w /= np.linalg.norm(w); J = clouds(s, .28, seed + 5, 3); s.d = np.maximum(s.d, (s.x - p[0]) * w[0] + (s.y - p[1]) * w[1] + (s.z - p[2]) * w[2] + J * .42)
    return build(name, s, tris)


def long_bone(name, L, r, seed, tris=5000):
    s = Field((-1.05 * r * 2.6, -r * 3.1, -r * 2.2), (r * 2.8, L + r * 3.1, r * 2.4), r / 7.5)
    s.add(s.chain([(0, 0, 0), (0, L * .28, r * .25), (0, L * .7, r * .2), (0, L, 0)], [r * 1.15, r * .72, r * .68, r * 1.05]), 0)
    for x in (-1, 1): s.add(s.ball((x * r * .72, -.2 * r, -.1 * r), (r * .95, r * 1.15, r * 1.05)), r * .5); s.add(s.ball((x * r * .78, L + .2 * r, 0), (r * .85, r * 1.05, r)), r * .5)
    s.add(s.chain([(r * .9, L * .12, r * .4), (r * .75, L * .32, r * .75)], [r * .5, r * .2]), r * .5); s.cut(s.ball((0, L + r * 1.25, r * .3), (r * .35, r * .8, r * 1.6)), r * .3); s.rough(r * .06, r * 2, seed, 2); s.rough(r * .03, r * .5, seed + 1, 2); s.grain(r * .06, r * .3, L * .4); s.cracks(8, r * .25, r * .11, seed, L * .3); return build(name, s, tris)


def claw():
    s = Field((-.45, -.6, -1.0), (.45, 2.3, 1.0), .04, True); s.add(s.chain([(0, -.1, 0), (0, .5, .28), (0, 1.1, .25), (0, 1.65, -.1), (0, 2.0, -.6)], [.33, .31, .23, .13, .03], (.72, 1, 1), .1), 0); s.add(s.ball((0, -.1, -.22), (.27, .34, .26)), .15); s.rough(.03, .4, 71, 3); s.cracks(4, .06, .03, 72, .7); return build("Claw", s, 2600)


def blade():
    """The shoulder blade, thin and broad."""
    s = Field((-.6, -2.2, -.9), (.75, 4.3, 2.1), .05); s.add(s.chain([(0, -1.4, 0), (0, .2, .45), (0, 2.2, .75), (0, 3.5, .8)], [.55, .55, .85, .95], (.3, 1, 1), .3), 0); s.add(s.chain([(.12, -1.1, .3), (.28, .8, .75), (.12, 2.9, 1.0)], [.22, .2, .1]), .2); s.add(s.ball((0, -1.6, -.05), (.42, .42, .5)), .2); s.cut(s.ball((0, -2.05, -.1), (.32, .3, .36)), .1); s.cut(s.ball((0, 2.6, .55), (.5, .33, .22)), .1)
    s.rough(.045, .8, 81, 3); s.cracks(8, .08, .035, 82, 1.2); return build("Blade", s, 7000)


T0 = time.time(); JOBS = {"skull": skull, "jaw": jaw, "spine1": lambda: spine("Spine1", 2.3, 1.0, 21), "spine2": lambda: spine("Spine2", 1.7, 1.25, 31), "spine3": lambda: spine("Spine3", .7, .75, 41, 4200),
    "rib1": lambda: rib("Rib1", 1, 51), "rib2": lambda: rib("Rib2", 1, 55), "rib3": lambda: rib("Rib3", .52, 61, 3600), "bone": lambda: long_bone("Bone", 4.2, .42, 91), "finger": lambda: long_bone("Finger", 1.1, .2, 95, 1800), "claw": claw, "blade": blade}
want = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
made = [JOBS[k]() for k in (want or JOBS)]
if not want:
    for o in made: o.select_set(True)
    bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, "titan.glb"), use_selection=True, export_format="GLB", export_vertex_color="ACTIVE", export_all_vertex_colors=False, export_materials="PLACEHOLDER", export_animations=False)
# a sheet to look at
x = 0; sc = bpy.context.scene
for o in made:
    o.location.x = x + o.dimensions.x / 2 - (min(c[0] for c in o.bound_box) + max(c[0] for c in o.bound_box)) / 2; x += o.dimensions.x + .8
m = bpy.data.materials["bone"]; m.use_nodes = True; T = m.node_tree; a = T.nodes.new("ShaderNodeVertexColor"); a.layer_name = "Color"; P = next(n for n in T.nodes if n.type == "BSDF_PRINCIPLED"); T.links.new(a.outputs[0], P.inputs["Base Color"]); P.inputs["Roughness"].default_value = .85
def shot(path, target, away, turn, up, w=900, h=640):
    c = bpy.data.objects.new("c", bpy.data.cameras.new("c")); sc.collection.objects.link(c); t = V(target); c.location = t + V((math.sin(turn) * math.cos(up), math.cos(turn) * math.cos(up), math.sin(up))) * away; c.rotation_euler = (t - c.location).to_track_quat("-Z", "Y").to_euler(); c.data.lens = 45; sc.camera = c
    sc.render.resolution_x, sc.render.resolution_y = w, h; sc.render.filepath = path; sc.render.image_settings.file_format = "JPEG"; bpy.ops.render.render(write_still=True)
sun = bpy.data.objects.new("sun", bpy.data.lights.new("sun", "SUN")); sun.data.energy = 3.6; sun.data.angle = .02; sun.rotation_euler = (.75, .35, .6); sc.collection.objects.link(sun); w = bpy.data.worlds.new("w"); sc.world = w; w.use_nodes = True; w.node_tree.nodes["Background"].inputs[0].default_value = (.55, .65, .85, 1); w.node_tree.nodes["Background"].inputs[1].default_value = .55; sc.view_settings.view_transform = "Standard"
sc.render.engine = "CYCLES"; sc.cycles.samples = 20; sc.cycles.use_denoising = True; pr = bpy.context.preferences.addons["cycles"].preferences; pr.compute_device_type = "OPTIX"; pr.get_devices(); sc.cycles.device = "GPU"
pic = os.path.join(HERE, "..", "..", "..", "test_output", "small", "titan_"); tag = "_".join(want) or "all"
if "skull" in (want or JOBS):
    c = made[0].location + V((0, -.3, 2.4)); shot(pic + "skull1.jpg", c, 19, 1.05, .22); shot(pic + "skull2.jpg", c, 19, .15, .12); shot(pic + "skull3.jpg", c, 19, 1.57, .05)
elif want: shot(pic + tag + ".jpg", (x / 2, 0, -1), max(x * 1.6, 9), .5, .25, 1200, 640)
else: shot(pic + "all.jpg", (x / 2, 0, -1), x * 1.45, .25, .3, 1600, 640)
print("DONE", round(time.time() - T0))
