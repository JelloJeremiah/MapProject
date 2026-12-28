"""Granvale's vehicles: the busted armored truck and everything else waiting for the mechanic, the stranded tram, and the steam train.
Run: blender -b --factory-startup -P vehicles.py [-- picture.jpg]      Noses point toward +Z."""
import sys, os; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from kit import *

def arch(z, y, r, n=8): return [(z + math.cos(a) * r, y + math.sin(a) * r) for a in [math.pi * i / n for i in range(n + 1)]] # From front to back, over a wheel.
def bolts(m, a, b, n, out, r=.022):
    for i in range(n): p = V(a).lerp(V(b), i / max(n - 1, 1)); m.cyl(p, p + V(out) * .025, r, "iron", "8a8378", sides=5)
def engine(m, c, s=1.):
    """A greasy V8."""
    with m.at(move(*c) @ M.Scale(s, 4)):
        m.box((0, .25, 0), (.5, .42, .95), "iron", "8a8480", bevel=.05); m.box((0, 0, 0), (.42, .16, .8), "iron", "4a4644", bevel=.04)
        for e in (-1, 1):
            with m.at(move(e * .3, .5, 0) @ turn(z=-e * 40)):
                m.box((0, 0, 0), (.3, .3, .92), "iron", "9a948a", bevel=.04); m.box((0, .19, 0), (.24, .1, .88), "plate", "a3472e", bevel=.04)
                for i in range(4): m.cyl((e * .1, .02, i * .22 - .33), (e * .22, .02, i * .22 - .33), .035, "iron", "c8c0b0", sides=6)
            for i in range(4): m.tube([(e * .42, .42, i * .22 - .33), (e * .62, .34, i * .22 - .33), (e * .64, .05, -.4)], .045, "rust", sides=6)
        m.cyl((0, .55, .05), (0, .74, .05), .2, "iron", "b0a898", sides=14); m.cyl((0, .74, .05), (0, .84, .05), .27, "plate", "c2b79a", sides=16)
        for r, y in ((.17, .1), (.12, .42), (.09, .6)): m.cyl((0, y, .5), (0, y, .58), r, "iron", "6a6460", sides=12)
        for i in range(6): m.box((0, .28, .66), (.06, .52, .02), "iron", "a8a298", turn(z=i * 30 + 12), vary=0)
        m.cable((.2, .7, .3), (-.3, .5, -.4), .1, .02); m.cable((-.2, .7, .3), (.35, .5, -.4), .14, .02)
def lamp_on(m, c, r=.13, on=False, z=1):
    m.cyl(c, V(c) + V((0, 0, .1 * z)), r, "plate", "9a948a", sides=12); m.cyl(V(c) + V((0, 0, .1 * z)), V(c) + V((0, 0, .115 * z)), r * .82, "glass", WARM if on else "e8e0c8", sides=12, glow=1. if on else 0)

def armored():
    m = Model("armored_truck", 5); paint, dark = "66705a", "4a5044"
    for e in (-1, 1): m.box((e * .5, .82, 0), (.18, .3, 8.2), "iron", "5a5450")
    for z in (2.7, -1.35, -2.75):
        m.cyl((-1.1, .66, z), (1.1, .66, z), .1, "iron", sides=8); m.ball((0, .66, z), .26, "iron", sides=10)
        for e in (-1, 1):
            for i in range(4): m.box((e * .72, .82 + i * .035, z), (.12, .03, 1.2 - i * .22), "rust")
            if z > 0 and e > 0: # No wheel here: a bare drum resting on blocks.
                m.cyl((.98, .66, z), (1.2, .66, z), .3, "rust", sides=14); m.cyl((1.2, .66, z), (1.3, .66, z), .12, "iron", sides=8)
                for i in range(3): m.box((.8, .1 + i * .17, z + (i - 1) * .04), (.62, .17, .42), "concrete" if i < 2 else "wood", PLAIN, turn(y=i * 9), solid=i == 0)
            else: m.wheel((e * 1.08, .64, z), (e, 0, 0), .64, .42, rim="6f7562", bolts=8)
    # The cab: slabs of armor around a narrow view.
    a = [(4.15, 1.0), (4.2, 1.55), (3.2, 1.72), (2.6, 2.68), (1.35, 2.78), (1.3, .9), *arch(2.7, .66, .86)[::-1]]
    m.shape(a, 1.22, "plate", paint, .06, lambda z, y: 1 - max(0, y - 1.7) * .13)
    for e in (-1, 1):
        k = 1.13 # Door plate, view slit, hinges and steps.
        m.box((e * 1.23, 1.62, 1.82), (.05, 1.3, .86), "plate", dark, turn(z=e * 3), bevel=.015); m.box((e * 1.2, 2.25, 1.95), (.08, .24, .7), "glass", turn(z=e * 7) and "9ab0b0", turn(z=e * 7)); m.box((e * 1.25, 2.42, 1.95), (.04, .34, .84), "plate", paint, turn(z=e * 48), bevel=.01)
        bolts(m, (e * 1.255, 1.1, 1.48), (e * 1.255, 1.9, 1.48), 5, (e, 0, 0)); bolts(m, (e * 1.255, 1.1, 2.18), (e * 1.255, 1.9, 2.18), 5, (e, 0, 0)); m.box((e * 1.3, .8, 1.8), (.3, .05, .7), "iron"); m.tube([(e * 1.2, 1.2, 2.5), (e * 1.42, 1.3, 2.55), (e * 1.42, 2.1, 2.55), (e * 1.2, 2.2, 2.5)], .022, "iron", sides=5)
        lamp_on(m, (e * .9, 1.36, 4.17), .15); m.box((e * .9, 1.36, 4.32), (.4, .025, .025), "iron"); m.box((e * .9, 1.36, 4.32), (.025, .4, .025), "iron")
        with m.at(move(e * .55, 2.24, 2.96) @ turn(x=-32)): m.box((0, 0, 0), (.92, .36, .06), "glass", "9ab0b0"); m.box((0, .22, .05), (1., .07, .1), "plate", dark); m.box((0, -.22, .05), (1., .07, .1), "plate", dark)
    m.box((0, 1.1, 4.32), (2.5, .34, .2), "plate", "b88a35", bevel=.05); m.box((0, .86, 4.4), (2.2, .1, .1), "iron")
    for i in range(7): m.box((i * .16 - .48, 1.42, 4.19), (.08, .3, .05), "iron", "4a4644")
    # Its hood is up, and the engine is showing.
    m.box((0, 1.66, 3.68), (1.5, .1, .9), "iron", "1f1c1b"); engine(m, (0, 1.32, 3.6), .95)
    with m.at(move(0, 1.78, 3.22) @ turn(x=-74)): m.box((0, .05, .5), (1.62, .06, 1.02), "plate", paint, bevel=.02); m.box((0, 0, .5), (1.2, .04, .7), "iron")
    m.beam((.7, 1.68, 3.9), (.7, 2.62, 3.38), .03, look="iron")
    # The armored hold, blown open on one side.
    z0, z1, lo, hi = -4.1, 1.15, 1.02, 3.02; m.box((0, 1.0, (z0 + z1) / 2), (2.4, .12, z1 - z0), "plate", dark); since = len(m.v)
    for e in (-1, 1):
        n = 16, 8
        def skin(u, v, e=e): y = lo + (hi - lo) * v; return V((e * (1.27 - max(0, v - .62) * .75), y, z0 + (z1 - z0) * u)) 
        hole = (lambda u, v: ((u - .42) * 5.2) ** 2 + ((v - .5) * 2.1) ** 2 < (.62 + .2 * math.sin(math.atan2(v - .5, (u - .42) * 2.4) * 7)) ** 2) if e > 0 else None
        m.sheet(skin, n[0] * 2, n[1] * 2, "plate", paint, hole, (z1 - z0, hi - lo))
        for i in range(6): z = z0 + .1 + i * (z1 - z0 - .2) / 5; m.box((e * 1.29, lo + .62, z), (.05, 1.24, .1), "plate", dark); bolts(m, (e * 1.315, lo + .1, z), (e * 1.315, lo + 1.15, z), 5, (e, 0, 0), .018)
        for z in ((-3.2, .4) if e > 0 else (-3.2, -1.5, .4)): m.cyl((e * 1.24, 2.0, z), (e * 1.33, 2.0, z), .12, "iron", sides=10); m.cyl((e * 1.33, 2.0, z), (e * 1.34, 2.0, z), .06, "glass", sides=8)
    for i in range(13): # Peeled steel around the hole.
        a = i * TAU / 13; z, y = -1.9 + math.cos(a) * .7, 2.02 + math.sin(a) * .62; m.put([V((1.27, y - .12 * math.cos(a), z + .12 * math.sin(a))), V((1.27, y + .12 * math.cos(a), z - .12 * math.sin(a))), V((1.5 + m.rnd.random() * .2, y + math.sin(a) * .16, z + math.cos(a) * .16))], [(0, 1, 2)], [[(0, 0), (.1, 0), (.05, .1)]], "rust", "7a6a60")
    m.box((0, hi, (z0 + z1) / 2), (1.98, .08, z1 - z0), "plate", paint, bevel=.02); m.box((0, 2.0, z1), (2.3, 2.0, .08), "plate", dark); m.box((-.9, 1.4, -1.5), (.4, .1, 4.4), "canvas", "7a5a44"); m.box((-.9, 1.2, -1.5), (.36, .32, 4.3), "iron")
    with m.at(move(-1.2, 1.95, z0) @ turn(y=-68)): m.box((.6, 0, 0), (1.16, 1.8, .07), "plate", paint, bevel=.02); m.cyl((1., 0, .04), (1., 0, .1), .1, "iron", sides=8)
    with m.at(move(1.22, 1.78, z0) @ turn(y=24, z=-13)): m.box((-.6, 0, 0), (1.16, 1.8, .07), "plate", paint, bevel=.02)
    # A turret that will never turn again.
    m.lathe((0, hi, -1.6), (0, 1, 0), [(.78, 0), (.78, .1), (.66, .14)], "iron", sides=20)
    with m.at(move(.12, hi + .16, -1.6) @ turn(x=7, y=52, z=6)):
        m.shape([(-.62, 0), (.55, 0), (.72, .2), (.3, .5), (-.5, .46)], .56, "plate", dark, .05); m.cyl((0, .24, .6), (0, .24, 1.5), .06, "iron", sides=8); m.cyl((0, .24, 1.5), (0, .24, 1.72), .085, "iron", sides=8); m.cyl((-.2, .47, -.1), (-.2, .53, -.1), .2, "plate", paint, sides=12)
    for i in range(8): m.cyl((-.95, 1.2 + i * .24, z0 - .04), (-.6, 1.2 + i * .24, z0 - .04), .018, "iron", sides=5)
    for e in (-1, 1): m.tube([(e * 1.02, .8, 1.2), (e * 1.4, .9, 1.22), (e * 1.4, 3.2, 1.22), (e * 1.4, 3.4, 1.05)], .075, "rust", sides=8); m.cyl((e * 1.12, .85, .3), (e * 1.12, .85, -.55), .26, "plate", dark, sides=12)
    m.box((-.2, hi + .2, -3.3), (1.2, .3, .8), "wood", "8a7050", bevel=.02); m.box((-.35, hi + .16, .5), (1.1, .22, .6), "canvas", "6a6a52", bevel=.09); m.box((0, 3.06, -2.9), (.5, .02, 2.2), "plate", "9a3f2a")
    for c, z in (((0, 1.9, -1.5), (2.6, 2.3, 5.4)), ((0, 1.6, 2.6), (2.5, 2.2, 3.2))): m.solid(c, z)
    m.prop("wheel_truck", (2.4, .22, 3.5), turn(z=90)); m.prop("toolbox", (1.75, .0, 2.2), turn(y=30)); m.prop("jack", (1.35, 0, 1.4))

def car(name, seed, body, roof, color, w, wheels, r, top, tumble=.22, extra=None, trim="b8b0a0", warp=0., missing=(), solid=None, glass="a0b4b4"):
    """body: outline without its wheel arches; roof: outline of the cabin on top; both as (z, y)."""
    m = Model(name, seed); low = min(y for _, y in body); out = []
    for z in sorted(wheels, reverse=True): out = arch(z, r, r * 1.22)[::-1] + out
    m.shape(body + out, w, "plate", color, .07, lambda z, y: 1 - max(0, abs(z) - body[0][0] * .6) * .06)
    m.box((0, low + .12, 0), (w * 1.6, .16, body[0][0] * 1.75), "iron", "3a3634")
    if roof:
        base = roof[0][1]; hi = max(y for _, y in roof); m.shape(roof, w * .93, "plate", color, .05, lambda z, y: 1 - (y - base) / (hi - base) * tumble); g = roof
        def inset(q, k): cx = sum(a for a, _ in q) / len(q); cy = sum(b for _, b in q) / len(q); return [(cx + (a - cx) * k, cy + (b - cy) * k) for a, b in q]
        for e in (-1, 1): m.shape(inset(g, .82), w * .93 + .012, "glass", glass, .01, lambda z, y: 1 - (y - base) / (hi - base) * tumble, e); z = sum(a for a, _ in g) / len(g); m.box((e * w * .845, (base + hi) / 2, z), (.09, hi - base, .1), "plate", color, turn(z=e * 14))
        for a, b in ((g[0], g[1]), (g[2], g[3])):
            d = V((b[0] - a[0], b[1] - a[1])); n = V((d.y, -d.x)).normalized(); mid = (a[0] + b[0]) / 2, (a[1] + b[1]) / 2; n = -n if n.x * (mid[0] - sum(q[0] for q in g) / len(g)) < 0 else n; ang = math.degrees(math.atan2(d.x, d.y)) if d.y > 0 else math.degrees(math.atan2(-d.x, -d.y)); m.box((0, mid[1] + n.y * .02, mid[0] + n.x * .02), (w * 1.5, d.length * .78, .03), "glass", glass, turn(x=ang))
    for z in wheels:
        for e in (-1, 1):
            if (z, e) in missing: m.cyl((e * w * .7, r, z), (e * w * .86, r, z), r * .4, "rust", sides=12)
            elif len([q for q in wheels]) == 2 and extra == "trike" and z > 0:
                if e > 0: m.wheel((0, r, z), (1, 0, 0), r, r * .5)
            else: m.wheel((e * (w - r * .22), r, z), (e, 0, 0), r, r * .55, rim=trim, bolts=5)
    f = body[0][0]
    for e in (-1, 1): lamp_on(m, (e * w * .68, low + .48, f - .04), .11); m.box((e * w * .7, low + .5, -f + .02), (.22, .12, .06), "glass", "a02a1c")
    m.box((0, low + .16, f + .05), (w * 1.9, .15, .12), "iron", trim, bevel=.04); m.box((0, low + .16, -f - .03), (w * 1.9, .15, .12), "iron", trim, bevel=.04); m.box((0, low + .46, f - .01), (w * .85, .24, .06), "iron", "3a3634")
    for i in range(5): m.box((i * .12 * w - .24 * w, low + .46, f + .03), (.025, .22, .03), "iron", trim)
    if warp: m.crumple(0, warp, .8, seed)
    m.solid(*(solid or ((0, .75, 0), (w * 2, 1.4, f * 2)))); return m

def tram():
    """A double-decker that ran out of rails and became somebody's shop. Its lower deck is open."""
    m = Model("tram", 9); green, cream = "4a6a60", "c6b48c"; w, l = 1.3, 5.2; m.box((0, .5, 0), (2.4, .3, l * 2), "iron", "4a4440")
    for z in (-3.4, -2.2, 2.2, 3.4):
        m.cyl((-1., .38, z), (1., .38, z), .07, "iron", sides=6)
        for e in (-1, 1): m.lathe((e * .72, .38, z), (e, 0, 0), [(.42, 0), (.42, .04), (.38, .05), (.38, .13), (.1, .14)], "iron", sides=16)
    m.floor(-w, -l, w, l, .75, thick=.12)
    for deck, (lo, h) in enumerate(((.75, 2.35), (3.22, 2.0))):
        for e in (-1, 1):
            with m.at(move(e * w, lo, 0) @ turn(y=e * 90)):
                m.wall(l * 2, .85, "plate", green if deck == 0 else cream, [dict(at=2.6, wide=1.3, tall=.85)] if deck == 0 and e > 0 else [], ("planks", "9a8468"), .08, True, trim=green); m.box((0, .84, .03), (l * 2, .07, .06), "plate", "a88a48", vary=0) if not (deck == 0 and e > 0) else None
                for i in range(9):
                    x = -l + i * l / 4; m.box((x, .85 + (h - .85) / 2, -.03), (.12, h - .85, .1), "wood", "6a4a34")
                    if i < 8 and not (deck == 0 and e > 0 and i in (5, 6)):
                        c = (x + l / 8, .85 + (h - 1.05) / 2, -.03); m.note("windows", move(*c), size=[l / 4 - .14, h - 1.1], clear=deck == 0, lit=.8, bare=True); m.solid(c, (l / 4, h - .85, .06))
                        if deck: m.box((c[0], c[1], -.12), (l / 4, h - .85, .03), "iron", "2a2624")
                m.box((0, h - .1, .01), (l * 2 + .1, .2, .1), "plate", green)
        for e in (-1, 1): # Rounded ends.
            n = 10
            def end(u, v, y0, y1, e=e): a = (u - .5) * math.pi; return V((math.sin(a) * w * e, y0 + (y1 - y0) * v, e * (l + math.cos(a) * .55)))
            for y0, y1, look, c in ((lo, lo + .95, "plate", green if deck == 0 else cream), (lo + .95, lo + h - .25, "glass", "a8b8b0"), (lo + h - .25, lo + h, "plate", green)): m.sheet(lambda u, v: end(u, v, y0, y1), n, 2, look, c, None, (3.6, y1 - y0))
            for i in range(5): a = (i / 4 - .5) * math.pi * .9; m.box((math.sin(a) * w * e, lo + 1.5, e * (l + math.cos(a) * .56)), (.09, h - 1.2, .09), "wood", "6a4a34", turn(y=math.degrees(a) * 1))
            m.solid((0, lo + h / 2, e * (l + .1)), (2.5, h, .3))
    m.floor(-w, -l, w, l, 3.22, thick=.12, solid=True); m.lathe((0, 5.2, 0), (0, 1, 0), [(.01, 0)] * 2, "iron", sides=4, caps=False)
    m.sheet(lambda u, v: V(((u - .5) * 2.8, 5.2 + math.cos((u - .5) * math.pi) * .28, (v - .5) * (l * 2 + 1))), 10, 8, "plate", "7a8078", None, (2.8, 11)); m.box((0, 5.6, -1), (.5, .2, 5), "iron"); m.solid((0, 5.3, 0), (2.7, .3, 11))
    m.beam((0, 5.6, -2), (.9, 7.6, -5.6), .05, look="iron"); m.box((.9, 7.62, -5.6), (1.1, .05, .1), "iron", turn(y=20) and PLAIN)
    for e in (-1, 1): lamp_on(m, (e * .62, 1.3, l + .52), .15, True)
    m.note("glows", move(0, 1.3, l + .8), color=WARM, size=1.6)
    # The door stands open; the inside is a shop, with a counter, shelves and warm light.
    with m.at(move(w + .02, 0, -2.6)): m.box((.35, .3, 0), (.6, .1, 1.3), "planks", along="z", solid=False); m.box((.8, .12, 0), (.5, .1, 1.3), "planks", along="z"); m.solid((.52, .33, 0), (1.5, .1, 1.3), turn(z=-31))
    m.box((-.75, 1.25, .9), (.5, 1., 4.2), "planks", "8a6a4a", along="z", solid=True); m.box((-.72, 1.78, .9), (.7, .07, 4.4), "wood", "6a4a34")
    for i in range(3): m.box((-1.12, 1.95 + i * .3, -3.4), (.24, .04, 2.2), "wood", "6a5240"); [m.prop(m.rnd.choice(["bottle", "jar", "bottle", "can"]), (-1.12, 1.97 + i * .3, -4.3 + k * .24), color=m.rnd.choice(["7a9a6a", "a86a3a", "6a8a9a", "c8b48a"])) for k in range(8)]
    for i in range(7): m.prop(m.rnd.choice(["jar", "can", "bottle"]), (-.78, 1.82, -.9 + i * .5), color=m.rnd.choice(["8a9a6a", "a87a4a", "9aa8a0"]))
    m.lampshade((0, 2.65, 1.6), .16, power=1.5, reach=6, drop=.35); m.lampshade((0, 2.65, -2.4), .16, power=0, drop=.35)
    for z in (3., 3.9): m.prop("crate", (-.7, .75, z), turn(y=z * 9), "a08868", .75)
    # Later additions: a lean-to, a stove pipe, awning, a garden and washing on the roof.
    m.tarp((w, 3.05, -4.8), (w, 3.05, .4), (w + 2.3, 2.5, .6), (w + 2.2, 2.4, -5), .28, "8a4a38", 2)
    for z in (-4.95, .55): m.beam((w + 2.2, 0, z), (w + 2.24, 2.55, z), .07)
    m.tube([(-.6, 5.3, 3), (-.6, 6.5, 3)], .09, "rust", sides=8); m.lathe((-.6, 6.5, 3), (0, 1, 0), [(.2, .05), (.02, .2)], "rust", sides=8); m.note("smoke", move(-.6, 6.7, 3), size=.7)
    for i in range(4): m.box((.6, 5.62, 1 + i * .75), (.6, .24, .6), "wood", "8a6a4a", turn(y=i * 7)); m.prop("weeds", (.6, 5.72, 1 + i * .75), color="7a8a4a", size=.7)
    with m.at(move(-w - .2, 0, -1) @ turn(z=-9)):
        for e in (-.25, .25): m.beam((0, 0, e), (0, 5.6, e), .06)
        for i in range(15): m.cyl((0, .3 + i * .36, -.25), (0, .3 + i * .36, .25), .022, "wood", sides=5)

def bogie(m, z, r=.45):
    m.box((0, r + .1, z), (1.7, .25, 2.4), "iron", "4a4440", bevel=.04)
    for d in (-.8, .8):
        m.cyl((-.95, r, z + d), (.95, r, z + d), .07, "iron", sides=6)
        for e in (-1, 1): m.lathe((e * .72, r, z + d), (e, 0, 0), [(r + .04, 0), (r + .04, .04), (r, .05), (r, .14), (r * .8, .15), (r * .75, .08), (.12, .1), (.1, .2)], "iron", "6a6460", 16)
def loco():
    """The steam engine that crosses over the street."""
    m = Model("loco", 3, False); green = "39463f"; m.box((0, .95, -.3), (2., .32, 9.6), "iron", "4a4440", bevel=.03)
    m.lathe((0, 2.35, -1.2), (0, 0, 1), [(.98, 0), (1., .02), (1., 1.6), (1.03, 1.62), (1.03, 1.74), (1., 1.76), (1., 3.3), (1.03, 3.32), (1.03, 3.44), (1., 3.46), (1., 4.6), (1.08, 4.62), (1.08, 5.6), (.95, 5.72), (.3, 5.84), (.001, 5.86)], "plate", green, 24)
    for i in range(16): a = i * TAU / 16; m.cyl((math.cos(a) * .98, 2.35 + math.sin(a) * .98, 4.4), (math.cos(a) * .98, 2.35 + math.sin(a) * .98, 4.5), .035, "iron", sides=5)
    m.lathe((0, 3.3, 3.9), (0, 1, 0), [(.3, 0), (.26, .2), (.24, .75), (.36, 1.), (.4, 1.12), (.3, 1.13)], "iron", "5a5450", 16); m.note("smoke", move(0, 4.6, 3.9), size=2.4)
    for z, h in ((1.9, .52), (.3, .42)): m.lathe((0, 3.28, z), (0, 1, 0), [(.42, 0), (.36, .1), (.36, h * .7), (.25, h), (.001, h + .06)], "plate", "a8823e", 14)
    m.box((0, 2.5, -2.6), (2.4, 2.4, 2.4), "plate", green, bevel=.05); m.sheet(lambda u, v: V(((u - .5) * 2.8, 3.7 + math.cos((u - .5) * math.pi) * .3, -4.2 + v * 3.2)), 10, 3, "plate", "4a4844", None, (2.8, 3))
    for e in (-1, 1):
        m.box((e * 1.21, 2.95, -2.4), (.04, .8, 1.2), "glass", WARM, glow=.55); m.box((e * 1.05, 1.32, 1.8), (.55, .07, 6.4), "plate", "7a3a2a"); m.tube([(e * 1.06, 2.75, -1.2), (e * 1.06, 2.75, 4.4)], .03, "iron", "b89a5a", 6)
        m.cyl((e * 1.1, .92, 3.1), (e * 1.1, .92, 4.4), .32, "iron", "6a6460", sides=14); m.box((e * 1.12, .7, 1.4), (.07, .14, 3.4), "iron", "b0a898"); m.box((e * 1.16, .92, 2.2), (.06, .1, 2.), "iron", "b0a898")
        for i, z in enumerate((-.7, .75, 2.2)):
            c = V((e * .74, .78, z)); m.lathe(c, (e, 0, 0), [(.8, 0), (.8, .04), (.74, .05), (.74, .15), (.62, .15), (.62, .08)], "iron", "6a6460", 24, False); m.cyl(c, c + V((e * .2, 0, 0)), .16, "iron", sides=10)
            for k in range(10): a = k * TAU / 10; m.beam(c + V((e * .1, math.cos(a) * .12, math.sin(a) * .12)), c + V((e * .1, math.cos(a) * .66, math.sin(a) * .66)), .06, .05, "plate", "7a3a2a")
        lamp_on(m, (e * .72, 1.55, 4.9), .13, True)
    bogie(m, 3.9, .38); m.lathe((0, 3.55, 4.35), (0, 0, 1), [(.24, 0), (.26, .22)], "iron", sides=12); m.cyl((0, 3.55, 4.57), (0, 3.55, 4.59), .2, "glass", WARM, sides=12, glow=1.); m.note("glows", move(0, 3.55, 5), color=WARM, size=4.)
    m.shape([(4.6, .95), (5.6, .2), (5.5, .15), (4.5, .5)], 1.1, "rust", PLAIN, .02)
    # Coal car.
    m.box((0, 1.3, -6.6), (2.4, .2, 4.4), "iron"); bogie(m, -5.6); bogie(m, -7.7); m.box((0, 2.1, -6.6), (2.4, 1.5, 4.4), "plate", green, bevel=.04); m.sheet(lambda u, v: V(((u - .5) * 2.2, 2.85 + math.sin(u * 3.1) * math.sin(v * 3.1) * .5 + N.noise(V((u * 9, v * 14, 0))) * .2, -8.7 + v * 4.2)), 10, 14, "iron", "2a2624", None, (2, 4))
def coach():
    m = Model("coach", 4, False); red, l = "6a3a30", 5.6; bogie(m, -3.9); bogie(m, 3.9); m.box((0, 1.12, 0), (2.4, .24, l * 2), "iron", "3a3634"); m.box((0, 1.75, 0), (2.6, 1.1, l * 2), "plate", red, bevel=.03); m.box((0, 3.05, 0), (2.6, .3, l * 2), "plate", red)
    m.box((0, 2.6, 0), (2.4, .7, l * 2 - .2), "glass", "ffb866", glow=.8, vary=0)
    for e in (-1, 1):
        m.box((e * 1.31, 1.95, 0), (.03, .05, l * 2), "plate", "b8964e", vary=0)
        for i in range(11): m.box((e * 1.24, 2.6, -l + i * l / 5), (.14, .72, .28 if i % 2 else .12), "plate", red)
    m.sheet(lambda u, v: V(((u - .5) * 2.8, 3.2 + math.cos((u - .5) * math.pi) * .4, (v - .5) * (l * 2 + .3))), 10, 6, "plate", "5a5650", None, (2.8, 11))
    for i in range(4): m.lathe((0, 3.58, -4 + i * 2.6), (0, 1, 0), [(.12, 0), (.12, .16), (.2, .2), (.02, .3)], "iron", sides=8)
def tanker():
    m = Model("tank_car", 6, False); bogie(m, -2.9); bogie(m, 2.9); m.box((0, 1.12, 0), (2.2, .24, 8.6), "iron", "4a4440"); m.lathe((0, 2.4, -4.1), (0, 0, 1), [(.3, 0), (.95, .25), (1.15, .6), (1.15, 2.6), (1.19, 2.62), (1.19, 2.8), (1.15, 2.82), (1.15, 5.4), (1.19, 5.42), (1.19, 5.6), (1.15, 5.62), (1.15, 7.6), (.95, 7.95), (.3, 8.2)], "plate", "8a8272", 20); m.cyl((0, 3.4, 0), (0, 3.9, 0), .45, "plate", "8a8272", sides=14)
    m.rail((-.5, 3.5, -1.5), (-.5, 3.5, 1.5), solid=False); m.box((0, 2.4, 0), (2.36, .5, 7.2), "plate", "9a4a2c")
    for i in range(9): m.cyl((1.2, 1.2 + i * .28, .6), (1.2, 1.2 + i * .28, 1.), .02, "iron", sides=5)

def small_things():
    m = Model("wheel_truck", 1); m.wheel((0, 0, 0), (0, 1, 0), .64, .42, rim="6f7562", bolts=8)
    m = Model("tire", 2); m.lathe((0, 0, 0), (0, 1, 0), [(.21, .03), (.3, 0), (.37, .02), (.39, .06), (.39, .16), (.37, .2), (.3, .22), (.21, .19), (.21, .03)], "iron", "4a4644", 18, False)

armored()
hood = [(2.25, .42), (2.3, .82), (2.05, 1.0), (.95, 1.1)]
car("pickup", 11, hood + [(-2.2, 1.1), (-2.25, .42)], [(1.0, 1.05), (.55, 1.72), (-.45, 1.76), (-.62, 1.05)], "a35a3c", .95, (1.45, -1.4), .4, 1.7); p = models[-1]
p.box((0, 1.12, -1.45), (1.6, .04, 1.4), "iron", "1f1c1b"); [p.box((e * .88, 1.18, -1.42), (.1, .2, 1.6), "plate", "a35a3c") for e in (-1, 1)]; p.prop("drum", (.35, 1.1, -1.9), color="6a7a72"); p.prop("tire", (-.35, 1.12, -1.6), turn(x=8)); p.prop("crate", (.3, 1.1, -1.05), turn(y=20), "a89070", .7)
car("sedan", 12, [(2.2, .34), (2.28, .62), (2.0, .84), (1.0, .96), (-1.5, .98), (-2.2, .86), (-2.3, .5), (-2.2, .34)], [(1.05, .92), (.3, 1.44), (-.9, 1.44), (-1.65, .92)], "4a7078", .92, (1.4, -1.4), .35, 1.4, .28)
car("van", 13, [(1.7, .4), (1.78, .9), (1.3, 1.25), (-1.85, 1.3), (-1.85, .4)], [(1.35, 1.2), (.95, 1.95), (-1.8, 2.0), (-1.84, 1.2)], "b98a3a", .82, (1.1, -1.15), .32, 2., .1, "trike"); p = models[-1]; p.box((0, 2.05, -.5), (1.2, .06, 2.), "iron"); p.box((-.1, 2.24, -.5), (1., .34, 1.4), "canvas", "7a6a4a", bevel=.12); p.box((.79, 1.55, -.9), (.05, .62, 1.3), "plate", "9a7434")
car("wreck_car", 14, [(2.2, .34), (2.28, .62), (2.0, .84), (1.0, .96), (-1.5, .98), (-2.2, .86), (-2.3, .5), (-2.2, .34)], [(1.05, .92), (.3, 1.4), (-.9, 1.4), (-1.65, .92)], "6a4a3a", .92, (1.4, -1.4), .35, 1.4, .28, warp=.16, missing=((1.4, 1), (-1.4, -1), (-1.4, 1)), glass="4a4a48")
car("wreck_truck", 15, [(3., .6), (3.05, 1.3), (1.6, 1.4), (-3., 1.35), (-3., .6)], [(1.9, 1.35), (1.5, 2.4), (.2, 2.4), (.1, 1.35)], "7a5a3c", 1.15, (2., -1.9), .5, 2.4, .08, warp=.2, missing=((2., -1), (-1.9, 1)), glass="4a4a48"); p = models[-1]; [p.box((e * 1.05, 1.75, -1.5), (.08, .8, 3.), "rust") for e in (-1, 1)]; p.box((0, 1.4, -1.5), (2., .06, 3.), "rust")
# A buggy stripped to its frame.
b = Model("buggy", 16)
for e in (-1, 1): b.tube([(e * .5, .5, 1.7), (e * .62, .55, .7), (e * .62, 1.3, .2), (e * .55, 1.75, -.2), (e * .55, 1.7, -.9), (e * .5, .7, -1.7), (e * .5, .45, -1.2), (e * .5, .45, .9), (e * .5, .5, 1.7)], .035, "plate", "a8542e", 7)
for q in ((.5, 1.7), (1.3, .2), (1.75, -.2), (1.7, -.9), (.7, -1.7), (.45, 0)): b.cyl((-.55, q[0], q[1]), (.55, q[0], q[1]), .03, "plate", "a8542e", sides=7)
engine(b, (0, .5, -1.25), .75); b.box((0, .5, -.3), (.9, .06, 1.2), "rust"); b.box((-.02, .75, -.5), (.5, .14, .5), "canvas", "5a4438", bevel=.05); b.box((-.02, 1.1, -.76), (.5, .7, .12), "canvas", "5a4438", turn(x=-12), bevel=.05); b.wheel((.86, .42, 1.3), (1, 0, 0), .42, .26); b.wheel((-.86, .42, 1.3), (-1, 0, 0), .42, .26); b.wheel((-.9, .48, -1.1), (-1, 0, 0), .48, .36); b.box((.72, .22, -1.1), (.3, .44, .3), "concrete"); b.solid((0, .8, 0), (1.5, 1.5, 3.4))
tram(); loco(); coach(); tanker(); small_things()
export("vehicles")
if "--" in sys.argv[:-1]: picture(sys.argv[-1])
