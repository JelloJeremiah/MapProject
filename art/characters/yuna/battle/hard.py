"""Tools for military hard surfaces: chamfered blocks whose flat sides can be cut, plated, vented, bolted and stencilled.
A block is a stack of eight-cornered slices (box8, z rising). Its sides: f front, fo front-outer chamfer, o outer, bo, b back, bi, i inner, fi."""
from shapes import *
import random
ARMOR, WHITE, FRAME, DARK, BLACK, STEEL, AMBER, RED = '4d555d', 'c6cbc9', '33373d', '24272c', '121316', '6b727a', 'b5701c', 'ff1c0c'
SIDE = dict(f=0, fo=1, o=2, bo=3, b=4, bi=5, i=6, fi=7); COUNT = [0]
def tag(name, both): COUNT[0] += 1; return f'x_{name}{COUNT[0]}' + ('_l' if both else '')
class Quad:
    """One flat side. Places are metres from its lower left corner; h is height above it."""
    def __init__(s, c, block):      # corners: lower left, lower right, upper right, upper left, seen from outside
        s.c = np.array(c, float); s.k = block; s.n = unit(np.cross(s.c[1] - s.c[0] + s.c[2] - s.c[3], s.c[3] - s.c[0] + s.c[2] - s.c[1])); s.W = (np.linalg.norm(s.c[1] - s.c[0]) + np.linalg.norm(s.c[2] - s.c[3])) / 2; s.H = (np.linalg.norm(s.c[3] - s.c[0]) + np.linalg.norm(s.c[2] - s.c[1])) / 2
    def at(s, x, y, h=0.): a, b = x / s.W, y / s.H; c = s.c; return (c[0] * (1 - a) + c[1] * a) * (1 - b) + (c[3] * (1 - a) + c[2] * a) * b + s.n * h
    def prism(s, poly, h0, h1, slope=0.):
        p = np.array(poly, float); m = p.mean(0); d = p - m; q = m + d * np.maximum(0, 1 - slope / np.maximum(np.abs(d), 1e-6) * (np.abs(d) > 1e-6)) if slope else p; return loft([[s.at(x, y, h0) for x, y in p], [s.at(x, y, h1) for x, y in q]])
    def add(s, poly, h, colour, kind='paint', slope=0., width=.0007, h0=-.0015, name='plate', seg=1): return done(s.prism(poly, h0, h, slope), tag(name, s.k.both), s.k.bone, colour, kind, width, seg, both=s.k.both, weights=s.k.weights)
    def cut(s, poly, depth): s.k.cuts.append(s.prism(poly, -depth, .004))
    # recipes
    def seam(s, pts, wide=.0014, deep=.0022):
        p = np.array(pts, float)
        for a, b in zip(p[:-1], p[1:]): d = (b - a) / max(np.linalg.norm(b - a), 1e-9); n = np.array((-d[1], d[0])) * wide / 2; e = d * wide / 2; s.cut([a - e - n, b + e - n, b + e + n, a - e + n], deep)
    def bolt(s, x, y, r=.0028, h=.0014, colour=STEEL, six=True): a = s.at(x, y, -.001); done(turned([(0, r), (.75, r), (1, r * .8)], a, s.at(x, y, h), 6 if six else 12), tag('bolt', s.k.both), s.k.bone, colour, 'dark', None, both=s.k.both, weights=s.k.weights, smooth=False)
    def bolts(s, m=.007, r=.0024, which='abcd', **k): [s.bolt(*dict(a=(m, m), b=(s.W - m, m), c=(s.W - m, s.H - m), d=(m, s.H - m))[w], r, **k) for w in which]
    def vent(s, x0, x1, y0, y1, n=4, deep=.009, colour=BLACK, slat=FRAME, across=False):
        c = min(.003, (x1 - x0) / 5, (y1 - y0) / 5); s.cut(clip(x0, x1, y0, y1, c), deep); s.add(clip(x0 + .0003, x1 - .0003, y0 + .0003, y1 - .0003, c), -deep + .0012, colour, 'dark', h0=-deep - .001, width=None)
        for i in range(n):
            t = (i + .5) / n
            if across: x = lerp(x0, x1, t); w = (x1 - x0) / n * .28; s.add([(x - w, y0), (x + w, y0), (x + w, y1), (x - w, y1)], -.0012, slat, 'dark', h0=-deep, width=.0004)
            else: y = lerp(y0, y1, t); w = (y1 - y0) / n * .28; s.add([(x0, y - w), (x1, y - w), (x1, y + w), (x0, y + w)], -.0012, slat, 'dark', h0=-deep, width=.0004)
    def works(s, x0, x1, y0, y1, seed=1, deep=.011):      # an opening with machinery in it
        c = min(.004, (x1 - x0) / 5, (y1 - y0) / 5); s.cut(clip(x0, x1, y0, y1, c), deep); s.add(clip(x0 + .0003, x1 - .0003, y0 + .0003, y1 - .0003, c), -deep + .0012, BLACK, 'dark', h0=-deep - .001, width=None); r = random.Random(seed); y = y0 + .0015
        while y < y1 - .005:
            h = min(r.choice((.009, .014, .019)), y1 - y - .001); x = x0 + .0015
            while x < x1 - .004:
                w = min(r.choice((.010, .017, .026)), x1 - x - .001); t = r.random(); z = -deep + r.uniform(.003, .0085)
                if t < .16 and min(w, h) > .0045: q = min(w, h, .010) / 2 - .0004; done(turned([(0, q), (.8, q), (1, q * .7)], s.at(x + w / 2, y + h / 2, -deep), s.at(x + w / 2, y + h / 2, z), 10), tag('knob', s.k.both), s.k.bone, r.choice((STEEL, FRAME, AMBER)), 'dark', None, both=s.k.both, weights=s.k.weights)
                elif t < .92: s.add([(x + .0004, y + .0004), (x + w - .0004, y + .0004), (x + w - .0004, y + h - .0004), (x + .0004, y + h - .0004)], z, r.choice((FRAME, STEEL, FRAME, DARK)), 'dark', h0=-deep, width=.0007, slope=.001); w > .015 and h > .008 and s.add([(x + .004, y + .003), (x + w - .004, y + .003), (x + w - .004, y + h - .003), (x + .004, y + h - .003)], z + .0016, r.choice((DARK, STEEL, BLACK)), 'dark', h0=z - .001, width=.0004)
                x += w
            y += h
        for k in range(1 + (y1 - y0 > .05)):      # and a hose or two across it
            yy = lerp(y0, y1, (.32, .72)[k]); P = curve([s.at(x0 - .002, yy, -.006), s.at(lerp(x0, x1, .3), yy + .004, -.0005), s.at(lerp(x0, x1, .7), yy - .005, -.0005), s.at(x1 + .002, yy, -.006)], 14); T = unit(np.gradient(P, axis=0)); X = np.cross(T, s.n); done(loft([[p + (x * math.cos(a) + s.n * math.sin(a)) * .0021 for a in np.arange(8) * math.pi / 4] for p, x in zip(P, X)]), tag('hose', s.k.both), s.k.bone, BLACK, 'rubber', 0, both=s.k.both, weights=s.k.weights)
    def plate(s, x0, x1, y0, y1, h=.004, colour=None, notch='', c=.006, bolts=True, slope=.0012, bare=False):
        """A bolted plate with clipped corners. notch: where a step is taken out of its outline: tl, tr, bl or br."""
        nw, nh = (x1 - x0) * .38, (y1 - y0) * .22; P = []
        for w, (x, y), (sx, sy) in (('bl', (x0, y0), (1, 1)), ('br', (x1, y0), (-1, 1)), ('tr', (x1, y1), (-1, -1)), ('tl', (x0, y1), (1, -1))):
            q = [(x, y + sy * (nh + c)), (x + sx * c * .0, y + sy * (nh + c)), (x + sx * (nw - c), y + sy * (nh + c)) if 0 else (x + sx * (nw - c), y + sy * nh), (x + sx * nw, y + sy * (nh - c)), (x + sx * nw, y)][1:] if w in notch else [(x, y + sy * c), (x + sx * c, y)]
            P += q if w in ('bl', 'tr') else q[::-1]
        o = s.add(P, h, colour or s.k.colour, slope=slope, width=.0008, seg=2)
        w, H_ = x1 - x0, y1 - y0
        if w > .034 and H_ > .034 and h >= .0035 and not bare:      # big plates carry a groove along one side, a slot and a small hatch
            g = '' if 'bl' in notch else 'l'; x = x0 + w * (.16 if g else .84); L = lambda a, b, c_, d_: s.add([(a, b), (c_, b), (c_, d_), (a, d_)], h + .0002, BLACK, 'dark', h0=h - .0015, width=None); L(x - .0006, y0 + H_ * .16, x + .0006, y1 - H_ * .30)
            if H_ > .055: L(x0 + w * .30, y0 + H_ * .50, x0 + w * .70, y0 + H_ * .50 + .0012); s.add(clip(x0 + w * .56, x0 + w * .82, y0 + H_ * .56, y0 + H_ * .56 + min(.014, H_ * .16), .0015), h + .0016, FRAME, 'dark', h0=h - .001, width=.0004); L(x0 + w * .61, y0 + H_ * .56 + .004, x0 + w * .77, y0 + H_ * .56 + .0056)
        if bolts:
            m = .0055
            for w, x, y in (('bl', x0 + m, y0 + m), ('br', x1 - m, y0 + m), ('tr', x1 - m, y1 - m), ('tl', x0 + m, y1 - m)):
                if w not in notch and min(x1 - x0, y1 - y0) > .024: x += (c * .35 if x < (x0 + x1) / 2 else -c * .35); a = s.at(x, y, h - .001); done(turned([(0, .0019), (.7, .0019), (1, .0014)], a, s.at(x, y, h + .0011), 6), tag('bolt', s.k.both), s.k.bone, FRAME, 'dark', None, both=s.k.both, weights=s.k.weights, smooth=False)
        return o
    def dashes(s, x, y, n=3, w=.0032, l=.013, gap=.0065, h=.0002, colour=BLACK, lean=.004): [s.add([(x + i * gap, y), (x + i * gap + w, y), (x + i * gap + w + lean, y + l), (x + i * gap + lean, y + l)], h + .0003, colour, 'mark', width=None, h0=h - .0008) for i in range(n)]
    def lamp(s, x0, x1, y0, y1, h=.0016): s.add(clip(x0 - .003, x1 + .003, y0 - .003, y1 + .003, .002), h + .0012, BLACK, 'dark'); s.add(clip(x0, x1, y0, y1, .001), h + .0020, RED, 'glow', width=None, h0=0)
    def text(s, words, x, y, size, h=.0004, colour=BLACK, sides='lr'):      # stencilled letters, readable on both sides of her
        for g in (sides if s.k.both else 'l'):
            f = bpy.data.curves.new('t', 'FONT'); f.body = words; f.size = size; f.space_character = 1.08; t = bpy.data.objects.new('t', f); me = bpy.data.meshes.new_from_object(t); P = [tuple(v.co) for v in me.vertices]; F = [tuple(p.vertices) for p in me.polygons]; bpy.data.objects.remove(t); bpy.data.curves.remove(f); wide = max(p[0] for p in P)
            v = [s.at(x + (p[0] if g == 'l' else wide - p[0]), y + p[1], h) * ((1, 1, 1) if g == 'l' else (-1, 1, 1)) for p in P]; o = raw(tag('text', False), v, F); bpy.data.meshes.remove(me); done(o, o.name, (s.k.bone or '').replace('_l', '_' + g) if s.k.bone else None, colour, 'mark', None, both=False, weights=s.k.weights if g == 'l' or not s.k.weights else (lambda p, w=s.k.weights: {k[:-2] + {'_l': '_r', '_r': '_l'}.get(k[-2:], k[-2:]): v for k, v in w(p * (-1, 1, 1)).items()}))
def clip(x0, x1, y0, y1, c): return [(x0 + c, y0), (x1 - c, y0), (x1, y0 + c), (x1, y1 - c), (x1 - c, y1), (x0 + c, y1), (x0, y1 - c), (x0, y0 + c)]
class Block:
    def __init__(s, name, bone, secs, colour=ARMOR, T=None, both=True, weights=None, kind='paint', bevel=.0016):
        s.name, s.bone, s.colour, s.both, s.weights, s.kind, s.bevel, s.cuts, s.seen = name, bone, colour, both, weights, kind, bevel, [], set(); T = T or (lambda p: p); s.R = [[np.array(T(np.array(p, float)), float) for p in box8(*x)] for x in secs]
    def q(s, seg, side):
        s.seen.add((seg, side)); k = SIDE[side]; a, b = s.R[seg], s.R[seg + 1]; c = [a[k], a[(k + 1) % 8], b[(k + 1) % 8], b[k]]; q = Quad(c, s); mid = np.mean(s.R[seg] + s.R[seg + 1], 0)
        return q if q.n @ (q.c.mean(0) - mid) > 0 else Quad([c[1], c[0], c[3], c[2]], s)
    def top(s): c = s.R[-1]; q = Quad([(c[0]), (c[1]), (c[4]), (c[5])], s); return q if q.n @ (np.mean(c, 0) - np.mean(s.R[0], 0)) > 0 else Quad([c[1], c[0], c[5], c[4]], s)
    def rest(s):      # every side nobody has touched gets work of its own, always the same for the same block
        r = random.Random(s.name)
        for seg in range(len(s.R) - 1):
            for side in SIDE:
                if (seg, side) in s.seen or not s.both and side in ('i', 'fi', 'bi') and False: continue
                q = s.q(seg, side); w, h = q.W, q.H
                if w < .012 or h < .014: continue
                if w > .036 and h > .040:
                    t = r.choice((0, 1, 2)); y = h * r.uniform(.40, .55)
                    if t == 0: q.plate(.007, w - .007, .008, y, .003, FRAME, r.choice(('tl', 'tr'))); q.vent(.010, w - .010, y + .007, h - .008, 4, .006)
                    elif t == 1: q.plate(.007, w * .58, .008, h - .008, .003, None, 'tr'); q.works(w * .58 + .006, w - .007, .010, h - .010, r.randrange(99), .008)
                    else: q.seam([(0, y), (w * .4, y), (w * .55, y + .010), (w, y + .010)]); q.plate(.010, w - .010, y + .016, h - .006, .003, FRAME, ''); q.dashes(.012, .012, 3); q.bolts(.007, .002, 'ab')
                elif w > .018 and h > .030: r.choice((lambda: (q.vent(.004, w - .004, h * .25, h * .7, 5, .005), q.bolts(.005, .0015)), lambda: (q.plate(.004, w - .004, h * .2, h * .8, .0025, FRAME, '', bolts=False, c=.004), q.bolt(w / 2, h * .1, .0018), q.bolt(w / 2, h * .9, .0018)), lambda: (q.seam([(0, h * .35), (w, h * .5)]), q.bolts(.005, .0016))))()
                elif h > w: q.bolt(w / 2, .007, .0016); q.bolt(w / 2, h - .007, .0016); h > .04 and q.seam([(0, h * .5), (w, h * .5)])
                else: q.bolt(.007, h / 2, .0018); q.bolt(w - .007, h / 2, .0018)
    def end(s):
        s.rest()
        o = loft(s.R)
        if s.cuts:
            for c in s.cuts:
                b = bmesh.new(); b.from_mesh(c.data); bmesh.ops.recalc_face_normals(b, faces=b.faces); b.to_mesh(c.data); b.free()
            k = s.cuts[0]
            with bpy.context.temp_override(active_object=k, selected_editable_objects=s.cuts, selected_objects=s.cuts, object=k): bpy.ops.object.join() if len(s.cuts) > 1 else None
            use(o, 'BOOLEAN', operation='DIFFERENCE', object=k, solver='EXACT', use_self=True); bpy.data.objects.remove(k)
        return done(o, 'x_' + s.name + ('_l' if s.both else ''), s.bone, s.colour, s.kind, s.bevel, 2, both=s.both, weights=s.weights)
def frame_at(a, b, front=(0, -1, 0)):      # a limb's own axes, as if it hung straight down from the origin: x outward, y back, z up
    z = unit(np.array(a) - np.array(b)); y = -np.array(front, float); y = unit(y - (y @ z) * z); x = np.cross(y, z); x = x if x[0] > 0 else -x; return lambda p: np.array(a) + x * p[0] + y * p[1] + z * p[2]
def beam(a, b, w, d, name, bone, colour=FRAME, both=True, kind='dark', weights=None, face=(1, 0, 0)):
    a, b = np.array(a, float), np.array(b, float); t = unit(b - a); n = np.array(face, float); n = unit(n - (n @ t) * t); x = np.cross(t, n); c = .22; P = [(-1, -1 + c * 2), (-1 + c * 2, -1), (1 - c * 2, -1), (1, -1 + c * 2), (1, 1 - c * 2), (1 - c * 2, 1), (-1 + c * 2, 1), (-1, 1 - c * 2)]
    return done(loft([[p + x * u * w / 2 + n * v * d / 2 for u, v in P] for p in (a, b)]), tag(name, both), bone, colour, kind, .0008, 1, both=both, weights=weights)
def piston(a, b, r, bone, bone2=None, both=True, colour=STEEL, weights=None):
    a, b = np.array(a, float), np.array(b, float); m = a + (b - a) * .58; k = dict(both=both, weights=weights)
    done(turned([(0, r * .8), (.04, r), (.12, r), (.13, r * .86), (.82, r * .86), (.84, r * 1.08), (.97, r * 1.08), (1, r * .8)], a, m, 14), tag('piston', both), bone, FRAME, 'dark', .0004, 1, **k); done(turned([(0, r * .5), (1, r * .5)], m, b, 12), tag('rod', both), bone2 or bone, 'a9b0b5', 'steel', None, **k)
    for p in (a, b): done(turned([(0, r * .9), (1, r * .9)], p - unit(np.cross(b - a, (.1, 1, .2))) * r * 1.1, p + unit(np.cross(b - a, (.1, 1, .2))) * r * 1.1, 12), tag('eye', both), bone if p is a else (bone2 or bone), DARK, 'dark', .0004, 1, **k)
def disc(at, way, r, d, bone, both=True, colour=FRAME, lamp=False):      # a joint motor: stepped drum with bolts round its cap
    at, way = np.array(at, float), unit(np.array(way, float)); done(turned([(0, r * .9), (.06, r), (.42, r), (.46, r * .9), (.60, r * .9), (.64, r * .78), (.94, r * .78), (1, r * .72)], at, at + way * d, 32), tag('disc', both), bone, colour, 'dark', .0006, 1, both=both)
    done(turned([(0, r * .42), (.7, r * .42), (1, r * .34)], at + way * d * .9, at + way * (d + .004), 6), tag('hub', both), bone, RED if lamp else STEEL, 'glow' if lamp else 'dark', .0005, 1, both=both); x = unit(np.cross(way, (.12, .3, 1))); y = np.cross(way, x)
    for k in range(8): p = at + (x * math.cos(k * math.pi / 4) + y * math.sin(k * math.pi / 4)) * r * .60; done(turned([(0, .0022), (1, .0018)], p + way * d * .96, p + way * (d + .0016), 6), tag('b', both), bone, STEEL, 'dark', None, both=both, smooth=False)
