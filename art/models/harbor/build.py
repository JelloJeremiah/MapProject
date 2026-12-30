"""Makes props/harbor/harbor.glb: boats, fishing gear and village furniture for any map (see scripts/prop_kit.gd).
Run from the project's folder, 10 seconds:  blender -b --factory-startup -P art/models/harbor/build.py
Then import. The word `picture` after `--` also draws them all to test_output/small/harbor.jpg.
A new prop is a function below that returns a Model; its name is the name it has in the game."""
import sys, os, math
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import bpy
from shapes import *
from math import sin, cos, pi, tau

HERE = os.getcwd()
OAK, PINE, GRAY, DARK, LARCH = '8f6c48', 'b08a5c', '9a8c78', '5c4330', 'a5733f'
IRON, BRASS, ROPE, OLDROPE = '4a4c50', 'b08a45', 'b99b68', '8d7a5a'
mix = lambda a, b, t: a + (b - a) * t
smooth = lambda t: max(0, min(1, t)) ** 2 * (3 - 2 * max(0, min(1, t)))
MODELS = []


def prop(f):
    MODELS.append(f)
    return f


# --- Boats. The water lies at y = 0 and the bow points to -z ---

class Hull:
    """Overlapping planks over ribs, with a flat stern. t runs from the stern (0) to the bow (1), h from the keel to the rim."""
    def __init__(s, half, wide, keel, rim, bow_rim, stern_rim, stern=.62):
        s.half, s.wide, s.keel, s.rim, s.bow, s.stern_rim, s.stern = half, wide, keel, rim, bow_rim, stern_rim, stern

    def width(s, t):
        return s.wide * (mix(s.stern, 1, sin(min(t / .45, 1) * pi / 2)) if t < .45 else max(0, 1 - ((t - .45) / .55) ** 2.3))

    def top(s, t):
        return s.rim + (s.bow - s.rim) * max(0, (t - .4) / .6) ** 2 + (s.stern_rim - s.rim) * max(0, (.4 - t) / .4) ** 2

    def low(s, t):
        return s.keel + (s.top(1) - s.keel) * .62 * max(0, (t - .72) / .28) ** 2.4 + .07 * max(0, (.3 - t) / .3)

    def at(s, t, h, out=0.0, side=1):
        full = 1 - (1 - h) ** 2.4
        x = s.width(t) * mix(.05, 1, full) + (out if t < .995 else out * .3)
        rake = .16 * h * max(0, (t - .6) / .4)
        return V((side * x, mix(s.low(t), s.top(t), h), s.half - 2 * s.half * (t * .965) - rake * 2 * s.half * .12))


def planked(m, hull, strakes, stations=16, paint_from=1, rim_color=OAK):
    for side in (-1, 1):
        for k in range(strakes):
            h0, h1 = k / strakes, min((k + 1) / strakes + .035, 1)
            wood = k == strakes - 1 and paint_from == 1
            tint = rgb('ffffff', .07) if not wood else rgb(OAK, .05)
            for i in range(stations):
                t0, t1 = i / stations, (i + 1) / stations
                low, high = .020, .002
                o = [hull.at(t0, h0, low, side), hull.at(t1, h0, low, side), hull.at(t1, h1, high, side), hull.at(t0, h1, high, side)]
                n = [hull.at(t0, h0, low - .018, side), hull.at(t1, h0, low - .018, side), hull.at(t1, h1, high - .018, side), hull.at(t0, h1, high - .018, side)]
                order = [0, 1, 2, 3] if side == 1 else [3, 2, 1, 0]
                m.add(o, [order], 'WOOD_Z' if wood else 'PAINT_Z', tint, True)
                m.add(n, [order[::-1]], 'WOOD_Z', rgb(PINE, .08), True)
                m.add([o[0], o[1], n[1], n[0]], [order[::-1]], 'WOOD_Z', rgb(DARK))
        rim = [hull.at(i / 20, 1, .012, side) + V((0, .012, 0)) for i in range(21)]
        m.tube(rim, .027, 'WOOD_Z', rim_color, 6)
        for i in range(1, 9): # Ribs.
            t = i / 9.6
            m.tube([hull.at(t, h / 6, -.028, side) for h in range(7)], .014, 'WOOD_Y', PINE, 4)
    stern = [hull.at(0, h / 6, .012) for h in range(7)]
    ring = [p + V((0, 0, .012)) for p in stern] + [V((-p.x, p.y, p.z + .012)) for p in reversed(stern)]
    n = len(ring)
    m.add(ring + [p - V((0, 0, .04)) for p in ring], [list(range(n)), list(range(2 * n - 1, n - 1, -1))] + [[i, i + n, (i + 1) % n + n, (i + 1) % n] for i in range(n)], 'PAINT_X', rgb('ffffff', .03))
    m.tube([hull.at(i / 16, 0) * 1 + V((-hull.at(i / 16, 0).x, -.03, 0)) for i in range(17)], .03, 'WOOD_Z', DARK, 5)
    stem = [hull.at(1, h / 6) + V((-hull.at(1, h / 6).x, 0, -.02)) for h in range(7)]
    m.tube(stem + [stem[-1] + V((0, .1, -.02))], .034, 'WOOD_Y', OAK, 6)


def floor(m, hull, y, z0, z1, boards=5):
    span = lambda z: max(0, min(hull.width((hull.half - z) / (2 * hull.half * .965)), hull.wide)) * .93
    for b in range(boards):
        a, c = b / boards * 2 - 1, (b + 1) / boards * 2 - 1
        for i in range(8):
            p, q = mix(z0, z1, i / 8), mix(z0, z1, (i + 1) / 8)
            g = .006
            pts = [(span(p) * a + g, y, p), (span(q) * a + g, y, q), (span(q) * c - g, y, q), (span(p) * c - g, y, p)]
            m.add(pts, [[0, 3, 2, 1] if q > p else [0, 1, 2, 3]], 'WOOD_Z', rgb(GRAY, .04 + .02 * (b % 3)))


def coil(m, x, y, z, r=.17, turns=4, color=ROPE, thick=.018):
    pts = []
    for i in range(turns * 16):
        a = i / 16 * tau
        k = i // 16
        pts.append((x + cos(a) * (r - .012 * (k % 2)), y + thick + i / 16 * thick * 1.7, z + sin(a) * (r - .012 * (k % 2))))
    pts += [(x + r * 1.3, y + thick, z + .1), (x + r * 1.9, y + thick, z - .02)]
    m.tube(pts, thick, 'ROPE', color, 5)


@prop
def rowboat():
    m, h = Model('rowboat'), Hull(2.0, .70, -.26, .44, .68, .52)
    planked(m, h, 6)
    floor(m, h, .04, 1.55, -1.25)
    for z, y in ((.1, .22), (1.45, .26), (-1.0, .28)):
        w = h.width((2.0 - z) / 3.86) * 1.86
        m.box((w, .035, .26), (0, y, z), 'WOOD_X', PINE)
        for s in (-1, 1): m.box((.03, .1, .2), (s * w * .46, y - .06, z), 'WOOD_Y', OAK)
    m.box((.75, .03, .09), at(0, .1, .82, turn(x=-30)), 'WOOD_X', OAK) # Where the feet push.
    for s in (-1, 1):
        m.box((.06, .07, .3), (s * .68, .46, .42), 'WOOD_Z', OAK)
        for z in (.38, .46): m.lathe([(.011, 0), (.011, .1)], (s * .68, .47, z), 'IRON', IRON, 6)
    coil(m, 0, .3, -1.02, .1, 3)
    m.tube([(0, .62, -1.95), (.05, .5, -1.7), (.02, .32, -1.2)], .012, 'ROPE', ROPE, 5)
    m.lathe([(.09, 0), (.12, .17), (.125, .17), (.115, .16), (.09, .02)], (.28, .05, 1.0), 'WOOD_Y', LARCH, 10)
    return m


@prop
def sailboat():
    m, h = Model('sailboat'), Hull(2.9, .95, -.42, .62, .98, .72, .66)
    planked(m, h, 7, 20)
    floor(m, h, .15, 2.4, -1.4, 7)
    for s in (-1, 1): # Benches along the sides, in the stern.
        for k in range(3): m.box((.12, .035, 1.7), (s * (.38 + k * .125), .5, 1.6), 'WOOD_Z', PINE)
        for z in (.85, 2.3): m.box((.36, .32, .04), (s * .5, .32, z), 'WOOD_Y', OAK)
    m.box((1.72, .05, .3), (0, .5, -.75), 'WOOD_X', OAK) # Holds the mast.
    m.box((1.5, .04, .28), (0, .46, .45), 'WOOD_X', PINE)
    m.sheet(lambda u, v: (lambda p: (p.x * (v * 2 - 1) * .97, h.top(.76 + u * .23) - .02 + .05 * (1 - (v * 2 - 1) ** 2), p.z))(h.at(.76 + u * .23, 1)), 6, 6, 'WOOD_Z', LARCH, .03)
    coil(m, .05, .82, -1.95, .16, 4)
    m.lathe([(.05, 0), (.05, .2), (.075, .22), (.075, .27), (0, .28)], (0, .86, -2.35), 'WOOD_Y', OAK, 8)
    for s in (-1, 1): # Stays go up to the mast's top.
        m.tube([(s * .93, .66, -.45), (0, 5.0, -.75)], .009, 'ROPE', DARK, 4)
        m.box((.04, .16, .06), (s * .93, .7, -.45), 'IRON', IRON)
    m.tube([(0, 1.0, -2.85), (0, 5.05, -.78)], .009, 'ROPE', DARK, 4)
    b = basket_of(.2, .24, False)
    m.join(b, at(.0, .15, .0))
    c = Model('c'); crate_into(c, .5, .3, .36, True)
    m.join(c, at(-.38, .16, .02, turn(y=12)))
    return m


@prop
def oar():
    m = Model('oar')
    m.tube([(-.68, 0, 0), (-.56, 0, 0), (-.45, 0, 0), (1.35, 0, 0)], [.017, .017, .026, .022], 'WOOD_X', PINE, 8)
    def blade(u, v):
        w = mix(.05, .085, smooth(u * 2)) * (1 - .25 * smooth((u - .85) / .15))
        return (mix(1.3, 1.95, u), (v * 2 - 1) * w, .015 * sin(u * pi))
    m.sheet(blade, 6, 3, 'WOOD_X', LARCH, .022)
    m.lathe([(.031, 0), (.031, .12)], at(-.06, 0, 0, turn(z=-90)), 'IRON', DARK, 8)
    return m


@prop
def sail():
    m = Model('sail')
    m.lathe([(.062, .1), (.058, 3), (.038, 5.3), (.05, 5.33), (0, 5.4)], (0, 0, 0), 'WOOD_Y', PINE, 10)
    m.tube([(0, 1.22, .08), (0, 1.27, 1.2), (0, 1.33, 2.55)], [.035, .04, .026], 'WOOD_Z', PINE, 8)
    m.tube([(0, 3.9, .06), (0, 5.45, 1.35)], [.03, .02], 'WOOD_Z', PINE, 8) # The gaff.
    def cloth(u, v): # u runs aft, v up.
        front, low, back, high = V((0, 1.36, .1)), 0, V((0, 1.42, 2.48)), 0
        top_front, top_back = V((0, 3.86, .1)), V((0, 5.3, 1.32))
        p = front.lerp(back, u).lerp(top_front.lerp(top_back, u), v)
        p.y -= .05 * sin(u * pi) * v
        p.x = .34 * sin(pi * u ** .8) * sin(pi * (v * .8 + .12)) + .015 * sin(v * 26) * u ** 3
        return p
    m.sheet(cloth, 14, 18, 'CANVAS', 'ffffff', .008, colors=lambda u, v: 'ffffff' if int(v * 6) % 2 else 'f0ebdf')
    for k in range(7):
        m.tube([(.07 * cos(a * tau / 8), mix(1.4, 3.8, k / 6), .03 + .08 * sin(a * tau / 8)) for a in range(8)], .009, 'ROPE', ROPE, 4, True)
    for k in range(9): # Short lines to tie the sail smaller.
        p = V(cloth(.08 + k / 9.5, .3))
        m.tube([p + V((.012, 0, 0)), p + V((.03, -.12, .01)), p + V((.025, -.2, 0))], .006, 'ROPE', ROPE, 4)
    m.sheet(lambda u, v: (.03 * sin(u * 7), 5.62 + (v - .5) * .22 * (1 - u * .8), .02 + u * .6), 10, 2, 'WOOL', 'b5442f', .006) # A pennant.
    m.lathe([(.008, 5.35), (.008, 5.78)], (0, 0, 0), 'IRON', IRON, 5)
    return m


@prop
def rudder():
    m = Model('rudder')
    m.box((.045, 1.35, .3), (0, -.52, .34), 'WOOD_Y', OAK)
    m.box((.04, .42, .42), (0, -1.0, .4), 'WOOD_Y', OAK)
    m.tube([(0, .08, .4), (0, .12, 0), (0, .1, -.55), (0, .1, -.95)], [.03, .03, .024, .021], 'WOOD_Z', LARCH, 8)
    for y in (-.1, -.7): m.box((.06, .05, .34), (0, y, .3), 'IRON', IRON)
    return m


# --- Barrels, crates and fishing gear ---

@prop
def barrel():
    m = Model('barrel')
    n = 14
    for s in range(n):
        a0, a1 = s / n * tau + .015, (s + 1) / n * tau - .015
        r = lambda v: .27 + .055 * sin(v * pi)
        rows = 6
        pts = [(cos(a) * r(k / rows), .9 * k / rows, sin(a) * r(k / rows)) for k in range(rows + 1) for a in (a0, a1)]
        m.add(pts, [[2 * k, 2 * k + 2, 2 * k + 3, 2 * k + 1] for k in range(rows)], 'WOOD_Y', rgb(OAK, .16), True)
    for y in (.1, .3, .6, .8):
        r = .27 + .055 * sin(y / .9 * pi) + .006
        m.lathe([(r - .012, y - .025), (r, y - .025), (r, y + .025), (r - .012, y + .025)], (0, 0, 0), 'IRON', IRON, 20)
    m.lathe([(.262, .84), (.262, .855)], (0, 0, 0), 'WOOD_X', PINE, 14, False)
    m.solid((.58, .9, .58), (0, .45, 0))
    return m


def fish_at(m, place, long=.34, color=None, mat='SCALE'):
    c = color or rnd.choice(['8fa3a6', '7e9292', 'a39a7c', '99a8a0'])
    rings = [(0, .012), (.1, .045), (.28, .062), (.5, .055), (.72, .032), (.86, .016)]
    pts, faces, n = [], [], 7
    for t, r in rings:
        for s in range(n):
            a = s / n * tau
            pts.append((t * long, sin(a) * r * long / .34, cos(a) * r * .5 * long / .34))
    for i in range(len(rings) - 1):
        for s in range(n):
            faces.append([i * n + s, i * n + (s + 1) % n, (i + 1) * n + (s + 1) % n, (i + 1) * n + s])
    m.add(pts, faces[:n * 5 // 1], mat, rgb(c, .1), True, place)
    k = long
    for tri in ([(.84 * k, 0, 0), (1.02 * k, .17 * k, 0), (.95 * k, 0, 0)], [(.84 * k, 0, 0), (.95 * k, 0, 0), (1.02 * k, -.17 * k, 0)], [(.3 * k, .17 * k, 0), (.42 * k, .27 * k, 0), (.6 * k, .13 * k, 0)]):
        m.add(tri, [[0, 1, 2], [2, 1, 0]], mat, rgb('6d7f80', .1), False, place)


def crate_into(m, w, h, d, fish):
    for s in (-1, 1):
        for k in range(3):
            y = h * (k + .5) / 3
            m.box((w, h / 3 - .012, .016), (0, y, s * d / 2), 'WOOD_X', PINE, .003, .16)
            m.box((.016, h / 3 - .012, d), (s * w / 2, y, 0), 'WOOD_Z', PINE, .003, .16)
        for t in (-1, 1): m.box((.04, h + .01, .04), (s * (w / 2 - .025), h / 2, t * (d / 2 - .025)), 'WOOD_Y', OAK, .004)
    m.box((w, .015, d), (0, .012, 0), 'WOOD_X', PINE, 0)
    if fish:
        for i in range(int(w * d * 90)):
            fish_at(m, at(rnd.uniform(-w * .38, w * .1), h * .72 + rnd.uniform(0, .05), rnd.uniform(-d * .38, d * .38), turn(rnd.uniform(60, 110), rnd.uniform(-25, 25))), min(.34, w * .6))


@prop
def crate():
    m = Model('crate'); crate_into(m, .72, .56, .56, False)
    for k in range(4): m.box((.72, .02, .13), (0, .57, -.21 + k * .14), 'WOOD_X', PINE, .003, .16)
    m.solid((.72, .58, .56), (0, .29, 0))
    return m


@prop
def fish_crate():
    m = Model('fish_crate'); crate_into(m, .74, .26, .5, True)
    m.solid((.74, .28, .5), (0, .14, 0))
    return m


def basket_of(r, h, fish=True):
    m = Model('basket')
    for k in range(int(h / .025)):
        y = k * .025 + .012
        w = r * mix(.78, 1, smooth(y / h))
        m.tube([(cos(a / 18 * tau) * (w + .008 * (-1) ** (a + k)), y, sin(a / 18 * tau) * (w + .008 * (-1) ** (a + k))) for a in range(18)], .013, 'WOOD_X', 'a98a55', 4, True, .14)
    m.lathe([(r * .75, .01), (r * .75, .02)], (0, 0, 0), 'WOOD_X', '8a6f45', 12)
    m.tube([(cos(a / 18 * tau) * (r + .01), h, sin(a / 18 * tau) * (r + .01)) for a in range(18)], .02, 'WOOD_X', '94754a', 6, True)
    for s in (-1, 1): m.tube([(s * r, h, -.07), (s * (r + .03), h + .09, 0), (s * r, h, .07)], .013, 'ROPE', ROPE, 5)
    if fish:
        for i in range(9): fish_at(m, at(rnd.uniform(-r, -r * .1), h * .8 + rnd.uniform(0, .05), rnd.uniform(-r * .5, r * .5), turn(rnd.uniform(60, 110), rnd.uniform(-30, 30))), r * 1.35)
    return m


@prop
def basket():
    m = basket_of(.3, .34); m.solid((.55, .4, .55), (0, .2, 0)); return m


@prop
def crab_pot():
    m = Model('crab_pot')
    for z in (-.36, -.12, .12, .36):
        m.tube([(-.28, .02, z)] + [(cos(a) * .28, .12 + sin(a) * .32, z) for a in [pi - k * pi / 8 for k in range(9)]] + [(.28, .02, z)], .014, 'WOOD_Y', 'a5814f', 5)
    for x, y in ((-.28, .03), (.28, .03), (0, .03), (-.2, .35), (.2, .35), (0, .445)): m.tube([(x, y, -.4), (x, y, .4)], .013, 'WOOD_Z', 'a5814f', 5)
    m.net(lambda u, v: (cos(pi * (1 - u)) * .285, .1 + sin(pi * u) * .33, mix(-.36, .36, v)), 14, 10, '6a7a5c', .008)
    for s in (-1, 1): m.net(lambda u, v: ((u * 2 - 1) * .27, .03 + v * .4 * sin(pi * (.15 + u * .7)), s * .36), 8, 6, '6a7a5c', .008)
    m.solid((.56, .46, .8), (0, .23, 0))
    return m


@prop
def rope_coil():
    m = Model('rope_coil'); coil(m, 0, 0, 0, .3, 6, ROPE, .026); coil(m, 0, 0, 0, .19, 4, OLDROPE, .024); return m


@prop
def net_pile():
    m = Model('net_pile')
    bump = lambda u, v: ((u - .5) * 1.7, max(0, .34 * (1 - (2 * u - 1) ** 2) * (1 - (2 * v - 1) ** 2) * (1 + .5 * sin(u * 11 + v * 7) * sin(v * 9))) + .01, (v - .5) * 1.3)
    m.sheet(bump, 16, 12, 'ROPE', '4c5a4c', .004, colors=lambda u, v: rnd.choice(['47564a', '4f5d4a', '435046']))
    m.net(lambda u, v: V(bump(u, v)) + V((0, .015, 0)), 26, 20, '7d8a6a', .012)
    for i in range(11):
        u, v = rnd.uniform(.15, .85), rnd.uniform(.15, .85)
        p = bump(u, v)
        m.lathe([(0, -.045), (.04, -.03), (.055, 0), (.04, .03), (0, .045)], at(p[0], p[1] + .03, p[2], turn(rnd.uniform(0, 90), rnd.uniform(0, 180))), 'WOOD_Y', rnd.choice(['c07a3a', 'b5442f', 'c9a86a']), 8)
    return m


@prop
def net_rack():
    """A fishing net hung up to dry between posts, 3.6 metres wide."""
    m = Model('net_rack')
    for s in (-1, 0, 1):
        m.lathe([(.06, -.4), (.05, 2.15), (.03, 2.2)], (s * 1.75, 0, 0), 'BARK_Y', GRAY, 8)
        m.solid((.14, 2.2, .14), (s * 1.75, 1.1, 0))
    m.tube([(-1.95, 2.05, 0), (0, 2.02, .02), (1.95, 2.05, 0)], .035, 'WOOD_X', GRAY, 7)
    hang = lambda u, v: ((u - .5) * 3.5, 2.03 - v * (1.5 + .22 * sin(u * 9)) - .16 * abs(sin(u * pi * 4)) * (1 - v) * .4, .05 + .13 * sin(u * 17) * v + .1 * v)
    m.net(hang, 40, 17, '74806a', .009)
    for i in range(15):
        p = hang((i + .5) / 15, 0)
        m.lathe([(0, -.05), (.035, -.03), (.045, 0), (.035, .03), (0, .05)], at(p[0], p[1] - .02, p[2] + .02, turn(z=90)), 'WOOD_Y', ['c07a3a', 'b5442f', 'd9c9a0'][i % 3], 8)
    m.tube([hang(i / 30, 1) for i in range(31)], .012, 'ROPE', OLDROPE, 5)
    return m


@prop
def fish_rack():
    """Fish drying in the wind, on poles over two trestles, 3 metres wide."""
    m = Model('fish_rack')
    for s in (-1, 1):
        for t in (-1, 1): m.tube([(s * 1.45, -.3, t * .75), (s * 1.42, 2.25, -t * .06)], .038, 'BARK_Y', GRAY, 7)
        m.tube([(s * 1.46, .95, -.52), (s * 1.46, .95, .52)], .028, 'WOOD_Z', GRAY, 6)
        m.solid((.14, 2.1, 1.3), (s * 1.45, 1.05, 0))
    for y, z in ((2.1, 0), (1.55, -.26), (1.55, .26), (1.02, -.46), (1.02, .46)):
        m.tube([(-1.65, y, z), (1.65, y, z)], .025, 'WOOD_X', GRAY, 6)
        for i in range(12):
            if rnd.random() < .9:
                x = -1.25 + i * .227 + rnd.uniform(-.03, .03)
                fish_at(m, at(x, y - .42, z + rnd.choice((-.03, .03)), turn(y=rnd.uniform(-35, 35) + 90, z=90)), .4, rnd.choice(['a8916a', '9a8c70', 'b09a78']))
    m.solid((3.2, 2.0, .4), (0, 1.1, 0))
    return m


@prop
def anchor():
    m = Model('anchor') # Leans against something behind it.
    m.tube([(0, .08, 0), (0, 1.15, 0)], .035, 'IRON', IRON, 8)
    m.tube([(-.42, .42, 0), (-.34, .2, 0), (-.16, .08, 0), (0, .05, 0), (.16, .08, 0), (.34, .2, 0), (.42, .42, 0)], [.02, .032, .04, .045, .04, .032, .02], 'IRON', IRON, 8)
    for s in (-1, 1): m.box((.16, .14, .02), at(s * .39, .38, 0, turn(z=s * 30)), 'IRON', IRON, .004)
    m.tube([(-.36, .98, 0), (.36, .98, 0)], .026, 'WOOD_X', DARK, 7)
    m.tube([(cos(a / 10 * tau) * .08, 1.23 + sin(a / 10 * tau) * .08, 0) for a in range(10)], .014, 'IRON', IRON, 6, True)
    return m


@prop
def float_buoy():
    m = Model('float_buoy') # Lies on the water.
    m.lathe([(0, -.12), (.12, -.07), (.16, .02), (.12, .11), (.04, .16), (.03, .22), (0, .23)], (0, 0, 0), 'PAINT_Y', 'c05a34', 12)
    m.lathe([(.158, -.02), (.163, .02), (.155, .06)], (0, 0, 0), 'PAINT_Y', 'e8dfc8', 12)
    return m


@prop
def marker_buoy():
    m = Model('marker_buoy')
    m.lathe([(.2, -.5), (.62, -.25), (.66, .12), (.5, .32), (.2, .4)], (0, 0, 0), 'IRON', 'a8402c', 14)
    m.lathe([(.663, .0), (.67, .06), (.65, .12)], (0, 0, 0), 'IRON', 'e4dac2', 14)
    for k in range(3):
        a = k * tau / 3
        m.tube([(cos(a) * .4, .3, sin(a) * .4), (cos(a) * .1, 1.9, sin(a) * .1)], .025, 'IRON', IRON, 6)
    for y in (.8, 1.35): m.tube([(cos(a / 12 * tau) * mix(.33, .1, (y - .5) / 1.5), y, sin(a / 12 * tau) * mix(.33, .1, (y - .5) / 1.5)) for a in range(12)], .016, 'IRON', IRON, 5, True)
    m.lathe([(.13, 1.88), (.16, 1.95), (.15, 2.2), (.02, 2.32), (0, 2.34)], (0, 0, 0), 'IRON', 'a8402c', 10)
    m.lathe([(.05, .95), (.11, 1.0), (.09, 1.1), (.03, 1.2)], (0, 0, 0), 'BRASS', BRASS, 10)
    return m


@prop
def ladder():
    m = Model('ladder') # Hangs down from y = 0, against something at +z.
    for s in (-1, 1): m.box((.05, 2.6, .07), (s * .23, -1.0, 0), 'WOOD_Y', GRAY)
    for k in range(8): m.tube([(-.25, .18 - k * .3, 0), (.25, .18 - k * .3, 0)], .02, 'WOOD_X', PINE, 6)
    return m


# --- For the village ---

@prop
def well():
    m = Model('well')
    for row in range(4):
        n = 13
        for k in range(n):
            a = (k + .5 * (row % 2)) / n * tau
            m.box((.44 + rnd.uniform(-.03, .03), .215, .27), at(cos(a) * .88, .1 + row * .215, sin(a) * .88, turn(y=90 - math.degrees(a))), 'STONE', rnd.choice(['9a948a', '8c877f', 'a69f92']), .03)
    m.lathe([(.76, .3), (.0, .31)], (0, 0, 0), 'STONE', '101820', 16)
    for k in range(12):
        a = k / 12 * tau
        m.box((.5, .08, .36), at(cos(a) * .88, .9, sin(a) * .88, turn(y=90 - math.degrees(a))), 'STONE', 'aaa498', .02)
    for s in (-1, 1):
        m.box((.14, 2.2, .14), (s * .98, 1.3, 0), 'WOOD_Y', DARK)
        for t in (-1, 1): m.tube([(s * .98, 1.7, 0), (s * .98, 2.28, t * .45)], .035, 'WOOD_Y', DARK, 5)
    m.tube([(-1.12, 1.65, 0), (1.12, 1.65, 0)], .07, 'WOOD_X', OAK, 9)
    m.tube([(1.12, 1.65, 0), (1.24, 1.65, 0), (1.24, 1.4, .1), (1.4, 1.4, .1)], .018, 'IRON', IRON, 6)
    for i in range(7): m.tube([(-.16 + i * .05 + cos(a / 9 * tau) * .0, 1.65 + sin(a / 9 * tau) * .085, cos(a / 9 * tau) * .085) for a in range(9)], .016, 'ROPE', ROPE, 4, True)
    m.tube([(0, 1.58, .08), (0, 1.22, .08)], .014, 'ROPE', ROPE, 5)
    m.lathe([(.1, .92), (.13, 1.16), (.137, 1.16), (.12, 1.15), (.09, .95)], (0, 0, .08), 'WOOD_Y', LARCH, 11)
    m.tube([(-.13, 1.15, .08), (-.08, 1.25, .08), (.08, 1.25, .08), (.13, 1.15, .08)], .008, 'IRON', IRON, 5)
    for s in (-1, 1):
        for row in range(5):
            x = -1.35
            while x < 1.3:
                w = min(rnd.uniform(.2, .34), 1.35 - x)
                d = .1 + row * .19
                m.box((w - .01, .03, .26), at(x + w / 2, 2.95 - d * .72 + .02, s * d * .9, turn(x=s * 39)), 'WOOD_Z', rnd.choice(['6d5a48', '7b6852', '5f5044']), .004)
                x += w
    m.box((2.75, .07, .12), (0, 2.97, 0), 'WOOD_X', DARK)
    m.solid((2.1, .95, 2.1), (0, .47, 0))
    for s in (-1, 1): m.solid((.16, 2.2, .16), (s * .98, 1.3, 0))
    return m


@prop
def handcart():
    m = Model('handcart')
    for k in range(5): m.box((.17, .03, 1.5), (-.36 + k * .18, .62, 0), 'WOOD_Z', PINE, .004, .15)
    for s in (-1, 1):
        for k in range(2): m.box((.03, .14, 1.5), (s * .46, .72 + k * .16, 0), 'WOOD_Z', PINE, .004, .15)
        for z in (-.7, 0, .7): m.box((.04, .42, .05), (s * .485, .78, z), 'WOOD_Y', OAK)
        m.tube([(s * .4, .57, .75), (s * .38, .56, -.7), (s * .3, .74, -1.6)], .03, 'WOOD_Z', OAK, 7)
        rim = [(s * .6, .42 + cos(a / 20 * tau) * .4, .12 + sin(a / 20 * tau) * .4) for a in range(20)]
        m.tube(rim, .035, 'WOOD_Z', OAK, 6, True)
        m.tube([(p[0], .42 + (p[1] - .42) * 1.09, .12 + (p[2] - .12) * 1.09) for p in rim], .014, 'IRON', IRON, 4, True, flat=2.2)
        for a in range(8): m.tube([(s * .6, .42, .12), (s * .6, .42 + cos(a / 8 * tau) * .38, .12 + sin(a / 8 * tau) * .38)], .018, 'WOOD_Y', OAK, 5)
        m.lathe([(.07, -.07), (.08, 0), (.06, .09)], at(s * .6, .42, .12, turn(z=-90 * s)), 'WOOD_Y', DARK, 9)
    m.tube([(-.66, .42, .12), (.66, .42, .12)], .025, 'IRON', IRON, 6)
    m.box((.94, .3, .03), (0, .78, .75), 'WOOD_X', PINE)
    for s in (-1, 1): m.box((.05, .56, .05), (s * .38, .28, -.62), 'WOOD_Y', OAK)
    m.solid((1.25, .95, 1.6), (0, .47, 0))
    return m


@prop
def stall():
    """A market table under a striped awning, 2.4 metres wide, with today's catch."""
    m = Model('stall')
    m.box((2.4, .06, .95), (0, .86, 0), 'PLANKS_X', PINE)
    for s in (-1, 1):
        m.box((.08, 2.35, .08), (s * 1.18, 1.17, .5), 'WOOD_Y', OAK)
        m.box((.08, 2.0, .08), (s * 1.18, 1.0, -.5), 'WOOD_Y', OAK)
        m.box((.06, .06, 1.0), (s * 1.18, .8, 0), 'WOOD_Z', OAK)
    for k in range(5): m.box((2.3, .14, .02), (0, .14 + k * .15, .47), 'WOOD_X', PINE, .004, .18)
    cloth = lambda u, v: ((u - .5) * 2.75, mix(1.98, 2.42, v) - .09 * sin(v * pi) - .03 * sin(u * 25) * (1 - v), mix(-.78, .62, v))
    m.sheet(cloth, 24, 8, 'CANVAS', 'ffffff', .01, colors=lambda u, v: 'e6dcc4' if int(u * 11.99) % 2 else '4f7078')
    m.sheet(lambda u, v: (lambda p: (p[0], p[1] - v * (.2 - .06 * abs(cos(u * 12 * pi))), p[2] - .01))(cloth(u, 0)), 48, 2, 'CANVAS', 'ffffff', .008, colors=lambda u, v: 'e6dcc4' if int(u * 11.99) % 2 else '4f7078')
    for x in (-.78, 0, .78):
        c = Model('c'); crate_into(c, .68, .12, .6, True); m.join(c, at(x, .89, -.05, turn(x=6)))
    for i in range(5):
        fish_at(m, at(-.9 + i * .42, 1.5, .47, turn(y=90, z=90)), .42)
        m.tube([(-.9 + i * .42, 1.9, .47), (-.9 + i * .42, 2.27, .5)], .005, 'ROPE', ROPE, 4)
    m.solid((2.4, .9, .95), (0, .45, 0))
    return m


@prop
def stove():
    m = Model('stove')
    m.box((.75, .62, .55), (0, .47, 0), 'IRON', '34353a', .03)
    m.box((.85, .05, .65), (0, .8, 0), 'IRON', '3c3d42')
    for s in (-1, 1):
        for t in (-1, 1): m.lathe([(.03, 0), (.045, .17)], (s * .3, 0, t * .2), 'IRON', '34353a', 7)
    m.box((.36, .3, .03), (-.12, .5, .285), 'IRON', '46474c', .01)
    m.box((.24, .1, .012), (-.12, .47, .302), 'GLOW', 'ff9a3c', 0)
    m.lathe([(.075, .82), (.075, 2.95)], (.2, 0, -.12), 'IRON', '34353a', 12)
    for y in (1.2, 2.0, 2.8): m.lathe([(.083, y - .02), (.083, y + .02)], (.2, 0, -.12), 'IRON', '46474c', 12)
    m.lathe([(.1, .82), (.15, .86), (.16, .95), (.11, 1.03), (.04, 1.05), (.02, 1.09), (0, 1.1)], (-.18, 0, .02), 'BRASS', '9a5a38', 14)
    m.tube([(-.32, .9, .02), (-.4, .98, .02), (-.43, 1.02, .02)], [.03, .018, .014], 'BRASS', '9a5a38', 7)
    m.tube([(-.3, 1.0, .02), (-.27, 1.17, .02), (-.09, 1.17, .02), (-.06, 1.0, .02)], .01, 'IRON', IRON, 5)
    m.solid((.85, .84, .65), (0, .42, 0))
    return m


@prop
def stool():
    m = Model('stool')
    m.lathe([(.15, .42), (.17, .44), (.17, .47), (.15, .48)], (0, 0, 0), 'WOOD_X', PINE, 12, False)
    for k in range(3):
        a = k * tau / 3
        m.tube([(cos(a) * .19, 0, sin(a) * .19), (cos(a) * .1, .44, sin(a) * .1)], [.02, .026], 'WOOD_Y', OAK, 7)
    m.solid((.3, .46, .3), (0, .23, 0))
    return m


@prop
def bench():
    m = Model('bench')
    for z in (-.12, .06, .24): m.box((1.7, .04, .16), (0, .46, z - .03), 'WOOD_X', GRAY)
    for y in (.68, .88): m.box((1.7, .13, .035), at(0, y, .3 + (y - .5) * .2, turn(x=10)), 'WOOD_X', GRAY)
    for s in (-1, 1):
        m.box((.07, .44, .07), (s * .7, .22, -.12), 'WOOD_Y', OAK)
        m.box((.07, .98, .06), at(s * .7, .48, .3, turn(x=9)), 'WOOD_Y', OAK)
        m.box((.06, .05, .5), (s * .7, .42, .08), 'WOOD_Z', OAK)
    m.solid((1.7, .5, .5), (0, .25, .05))
    return m


@prop
def cauldron():
    m = Model('cauldron')
    m.lathe([(0, .2), (.18, .22), (.3, .34), (.33, .48), (.28, .62), (.31, .66), (.28, .66), (.25, .6), (.28, .5)], (0, 0, 0), 'IRON', '3a3b3f', 16)
    m.lathe([(.27, .56), (0, .565)], (0, 0, 0), 'PLAIN', '9a7a48', 14)
    for k in range(3):
        a = k * tau / 3 + .3
        m.tube([(cos(a) * .72, -.05, sin(a) * .72), (0, 1.75, 0)], .025, 'BARK_Y', GRAY, 6)
    m.tube([(0, 1.7, 0), (0, .98, 0)], .01, 'IRON', IRON, 5)
    m.tube([(-.31, .62, 0), (-.18, .92, 0), (0, .99, 0), (.18, .92, 0), (.31, .62, 0)], .011, 'IRON', IRON, 5)
    return m


@prop
def fish_sign():
    """Hangs out from a wall behind it, at +z."""
    m = Model('fish_sign')
    m.tube([(0, .52, .02), (0, .52, -.95)], .018, 'IRON', IRON, 6)
    m.tube([(0, .1, .02), (0, .3, -.18), (0, .5, -.5)], .013, 'IRON', IRON, 6)
    for z in (-.25, -.75): m.tube([(0, .51, z), (0, .32, z)], .008, 'IRON', IRON, 5)
    outline = [(-.95, .0), (-.8, .14), (-.55, .2), (-.3, .14), (-.17, .06), (0, .2), (-.03, 0), (0, -.2), (-.17, -.06), (-.3, -.14), (-.55, -.2), (-.8, -.12)]
    pts = [(x, .13 + y, z) for x in (.022, -.022) for z, y in outline]
    n = len(outline)
    m.add(pts, [list(range(n)), list(range(2 * n - 1, n - 1, -1))] + [[i, i + n, (i + 1) % n + n, (i + 1) % n] for i in range(n)], 'PLANKS_Z', rgb('6f8f94'))
    for s in (-1, 1): m.lathe([(.02, 0), (.0, .012)], at(s * .022, .17, -.8, turn(z=-90 * s)), 'PLAIN', 'e6dcc0', 8)
    return m


@prop
def flower_box():
    m = Model('flower_box')
    m.box((1.0, .17, .2), (0, .085, 0), 'PLANKS_X', '7a6a55')
    m.box((.94, .02, .15), (0, .165, 0), 'EARTH', '4a3a2c', 0)
    for i in range(26):
        x, z = rnd.uniform(-.44, .44), rnd.uniform(-.09, .07)
        h = rnd.uniform(.1, .24)
        c = rnd.choice(['5f8f4a', '4f7f45', '6d9a4c'])
        for k in range(3):
            a = rnd.uniform(0, tau)
            tip = (x + cos(a) * .09, .17 + h * rnd.uniform(.4, .8), z + sin(a) * .09)
            m.add([(x - .015, .17, z), (x + .015, .17, z + .01), tip], [[0, 1, 2], [2, 1, 0]], 'PLAIN', rgb(c, .1))
        m.lathe([(0, -.02), (.034, 0), (.026, .018), (0, .025)], (x, .17 + h, z), 'PLAIN', rnd.choice(['d8584a', 'e8b848', 'e9e2d0', 'c0588a']), 6)
    return m


@prop
def weathervane():
    m = Model('weathervane')
    m.tube([(0, -.2, 0), (0, 1.0, 0)], .016, 'IRON', IRON, 6)
    m.tube([(0, .72, -.5), (0, .72, .5)], .012, 'IRON', IRON, 5)
    m.add([(0, .72, -.62), (0, .79, -.47), (0, .65, -.47)], [[0, 1, 2], [2, 1, 0]], 'IRON', rgb(IRON))
    fish_at(m, at(0, .98, -.36, turn(y=-90)), .75, 'b08a45', 'BRASS')
    for a in (0, 90): m.box((.5, .015, .015), at(0, .4, 0, turn(y=a)), 'IRON', IRON, 0)
    return m


@prop
def lamp_house():
    """The top of a lighthouse: 2.6 metres wide, standing on a flat roof. The light itself is added by the map."""
    m = Model('lamp_house')
    m.lathe([(1.35, 0), (1.35, .18), (1.2, .2), (1.2, .7), (1.28, .72), (1.28, .8)], (0, 0, 0), 'STONE', 'd8d2c4', 8, False)
    for k in range(8):
        a = k / 8 * tau
        m.tube([(cos(a) * 1.18, .8, sin(a) * 1.18), (cos(a) * 1.18, 2.5, sin(a) * 1.18)], .035, 'IRON', '3f4a4c', 5)
        b = (k + 1) / 8 * tau
        for y in (1.35, 1.9): m.tube([(cos(a) * 1.18, y, sin(a) * 1.18), (cos(b) * 1.18, y, sin(b) * 1.18)], .015, 'IRON', '3f4a4c', 4)
    m.lathe([(1.5, 2.48), (1.45, 2.56), (.95, 3.0), (.35, 3.35), (.14, 3.45), (.16, 3.6), (.0, 3.75)], (0, 0, 0), 'IRON', '9a3f30', 8, False)
    m.lathe([(1.2, 2.47), (0, 2.5)], (0, 0, 0), 'IRON', '3f4a4c', 8, False)
    m.lathe([(.25, .8), (.18, .95), (.12, 1.15), (.3, 1.2), (.3, 1.25)], (0, 0, 0), 'BRASS', BRASS, 12)
    m.lathe([(.0, 1.25), (.2, 1.3), (.27, 1.6), (.2, 1.9), (0, 1.95)], (0, 0, 0), 'GLOW', 'ffe2a8', 14)
    m.lathe([(.05, 3.7), (.05, 3.75)], (0, 0, 0), 'BRASS', BRASS, 6)
    m.solid((2.5, 3.0, 2.5), (0, 1.5, 0))
    return m


# --- Gulls ---

def gull_body(m, legs):
    rings = [(-.23, .012, .01), (-.2, .03, .012), (-.15, .042, .02), (-.1, .038, .012), (-.04, .062, -.012), (.05, .075, -.02), (.14, .055, -.008), (.22, .025, .008), (.32, .018, .012)]
    pts, n = [], 10
    for z, r, y in rings:
        for s in range(n):
            a = s / n * tau
            pts.append((cos(a) * r, y + sin(a) * r * (1 if z < .2 else .3), z))
    faces = [[i * n + s, (i + 1) * n + s, (i + 1) * n + (s + 1) % n, i * n + (s + 1) % n] for i in range(len(rings) - 1) for s in range(n)]
    m.add(pts, faces + [list(range(n))], 'PLAIN', rgb('eeeae0', 0), True)
    m.lathe([(.013, 0), (.011, .035), (0, .055)], at(0, .008, -.225, turn(x=-95)), 'PLAIN', 'd8a13a', 6)
    for s in (-1, 1): m.lathe([(0, -.008), (.008, 0), (0, .008)], (s * .031, .025, -.18), 'PLAIN', '1c1c1c', 6)
    if legs:
        for s in (-1, 1): m.tube([(s * .025, -.08, .04), (s * .025, -.19, .03), (s * .025, -.195, -.02)], .006, 'PLAIN', 'd89a5a', 4)


@prop
def gull():
    m = Model('gull'); gull_body(m, True) # Standing, feet at y = -0.195.
    for s in (-1, 1):
        m.sheet(lambda u, v: (s * (.066 + .012 * sin(u * pi)) * (1 - .8 * u ** 3), .045 - v * .075 * sin(pi * (.15 + u * .85)), mix(-.07, .36, u)), 8, 3, 'PLAIN', '9aa3a8', .012, colors=lambda u, v: '9aa3a8' if u < .72 else '2e3032')
    return m


@prop
def gull_flying():
    m = Model('gull_flying'); gull_body(m, False); return m


@prop
def gull_wing():
    m = Model('gull_wing') # The right one, from the shoulder outward along x.
    m.sheet(lambda u, v: (u * .62, .05 * sin(u * pi * .9) , mix(-.06, .1, v) * (1 - .75 * u ** 2) + .13 * max(0, u - .4) ** 1.2 * 1.6 - .03 * sin(u * pi)), 9, 3, 'PLAIN', '9aa3a8', .008, colors=lambda u, v: '2e3032' if u > .85 else ('e8e6de' if v > .6 else '9aa3a8'))
    return m


def main():
    for ob in list(bpy.data.objects): bpy.data.objects.remove(ob)
    obs = [f().out() for f in MODELS]
    path = os.path.join(HERE, 'props', 'harbor', 'harbor.glb')
    bpy.ops.export_scene.gltf(filepath=path, export_format='GLB', export_yup=True, export_apply=True, export_animations=False, export_vertex_color='ACTIVE', export_all_vertex_colors=False)
    print('HARBOR', len(obs), 'models', sum(len(o.data.polygons) for o in obs), 'faces', os.path.getsize(path) // 1024, 'kB')
    if 'picture' in sys.argv: picture(obs)


def picture(obs):
    for ob in list(bpy.data.objects):
        if '_solid' in ob.name: bpy.data.objects.remove(ob)
    for mat in bpy.data.materials:
        mat.use_nodes = True
        nodes, links = mat.node_tree.nodes, mat.node_tree.links
        a = nodes.new('ShaderNodeVertexColor'); a.layer_name = 'Color'
        b = next(n for n in nodes if n.type == 'BSDF_PRINCIPLED'); b.inputs['Roughness'].default_value = .8
        links.new(a.outputs[0], b.inputs['Base Color'])
    x = z = row = 0
    for ob in obs:
        d = ob.dimensions; low = min(c[2] for c in ob.bound_box)
        w = max(d.x, .5) + .5
        if x + w > 17: x, z = 0, z - row - .7; row = 0
        ob.rotation_euler.z = .5; ob.location = (x + w / 2, z, -low); x += w; row = max(row, d.y * .8 + d.z * .4, .6)
    sun = bpy.data.objects.new('s', bpy.data.lights.new('s', 'SUN')); sun.data.energy = 4; sun.rotation_euler = (.7, .2, .6)
    cam = bpy.data.objects.new('c', bpy.data.cameras.new('c')); cam.data.type = 'ORTHO'; cam.data.ortho_scale = 18.5
    cam.location = (8.5, z / 2 - 30, 24); cam.rotation_euler = (math.radians(52), 0, 0)
    s = bpy.context.scene
    for o in (sun, cam): s.collection.objects.link(o)
    s.camera = cam; s.render.engine = 'BLENDER_EEVEE'; s.render.resolution_x, s.render.resolution_y = 1600, 1200
    s.world = bpy.data.worlds.new('w'); s.world.use_nodes = True; s.world.node_tree.nodes['Background'].inputs[0].default_value = (.5, .6, .7, 1)
    s.render.image_settings.file_format = 'JPEG'; s.render.filepath = os.path.join(HERE, 'test_output', 'small', 'harbor.jpg')
    bpy.ops.render.render(write_still=True)


main()
