"""The line into Oreskos: brick arches, and an old iron bow over the street.
It runs along X; its rails lie at 9.42 m. Run through build.py."""
from rooms import *
SAVE = globals().get("SAVE", True); m = Model("bridge", 81); H, half, L = 9., 2.6, 74.; piers = [11.6, 26., 41., 57., L]; OLD = "6a5a50"
for e in (-1, 1):
    for i, (a, b) in enumerate(zip(piers, piers[1:])):
        t = 1.5; r = (b - a - t * 2) / 2; c = (a + b) / 2; spring = 7.7 - r
        o = [(b - t, -.6), (b, -.6), (b, H), (a, H), (a, -.6), (a + t, -.6)] + [(c - math.cos(math.pi * k / 16) * r, max(spring, .8) + math.sin(math.pi * k / 16) * min(r, 6.9)) for k in range(17)]; o = [(x * e, y) for x, y in o]; o = o if e > 0 else o[::-1]
        plate(m, o, -half, half, "brick", "c0b4a8", back=True)
        for z in (-1, 1): ring(m, [(c * e * z + math.cos(math.pi * k / 16) * r, max(spring, .8) + math.sin(math.pi * k / 16) * min(r, 6.9)) for k in range(17)], False, 0., .5, -.05, .07, "stone", "a09688", turn(y=0 if z > 0 else 180) @ move(0, 0, half))
        for q in (a + t / 2, b - t / 2): m.solid((e * q, H / 2, 0), (t, H + 1, half * 2))
        if i: # A buttress where two arches meet.
            for z in (-1, 1):
                with m.at(move(e * a, 0, z * half) @ turn(y=0 if z > 0 else 180)): plate(m, [(-.7, -.6), (.7, -.6), (.7, 7.9), (.45, 8.4), (-.45, 8.4), (-.7, 7.9)], -.06, .45, "brick", "a3968c", back=True); m.box((0, .1, .2), (1.7, 1.3, .8), "stone", BLACK, bevel=.05); [m.box((0, y, .2), (1.52, .12, .62), "iron", IRON) for y in (2.6, 5.2, 7.4)]; m.solid((0, 4.2, .2), (1.4, 9, .5))
                if (i + (z > 0)) % 2: m.tube([(e * a, 9.8, z * half), (e * a, 12.8, z * half), (e * a, 13.1, z * (half - .9))], .06, "iron", IRON, 7, .4); m.lampshade((e * a, 12.9, z * (half - .85)), .2, WARM, 0, 7, .2)
        if i in (0, 1): shack(m, 5.4, 3.4, 2.5, move(e * c, 0, 1.0 + i * .3), "planks" if i else "corrugated", "8a7258" if i else "8a7c6c")
        m.solid((e * c, 8.6, 0), (b - a, .8, half * 2))
    # The great pier beside the street, strapped with iron after it cracked.
    with m.at(move(e * 10.6, 0, 0)):
        s = Shell(m, corners(2.5, 6.6, ("c", .6), ("c", .6)), .2); s.wall(-.8, 10.6, "brick", "a89c92", inner=None, top=False, solid=False); s.band([(-.05, -.8), (.22, -.8), (.22, .9), (.1, 1.1), (-.05, 1.1)], "stone", BLACK); [course(s, y, .2, .08) for y in (3.2, 5.6, 8.)]
        s.band([(-.05, 10.4), (.15, 10.45), (.15, 10.7), (.25, 10.75), (.25, 11.), (-.25, 11.), (-.25, 10.4)], "stone", "a09688"); s.slab(10.95, "stone", "a09688", .1, solid=False); m.solid((0, 5, 0), (2.4, 12, 6.6)); m.tube([(0, 10.9, 0), (0, 13.6, 0), (-e * .9, 13.8, 0)], .07, "iron", IRON, 7, .4); m.lampshade((-e * .85, 13.6, 0), .3, WARM, 0, 7, .2)
        gauges(m, s, 0, 0, 1.3)
        with m.at(s.frame(3 if e > 0 else 1, 0, 0)): m.lampshade((0, 4.9, .55), .24, power=1.6, reach=11., drop=.1); m.tube([(0, 4.99, .55), (0, 4.99, -.04)], .03, "iron", IRON, sides=6)
    # The arch itself: two ribs a side, hangers, rivets.
    z = e * (half + .14); n = 20; rib = [(math.cos(math.pi * i / n) * 9.6, 8. + math.sin(math.pi * i / n) * 7.8) for i in range(n + 1)]
    for low, high, wide in ((-.0, .5, .3), (.12, .38, .38)): o = grow(rib, high, False) + grow(rib, low, False)[::-1]; plate(m, o, z - wide / 2, z + wide / 2, "iron", OLD if wide < .35 else "8a6a50", back=True)
    m.box((0, 8.62, z), (18.9, .9, .16), "plate", "7a5a48", vary=0, along="x"); [m.box((0, y, z), (19., .13, .5), "iron", IRON, along="x") for y in (8.16, 9.1)]
    for i in range(1, 13):
        x = -9.75 + i * 1.5; top = 8. + math.sqrt(max(0, 1 - (x / 9.6) ** 2)) * 7.8; m.beam((x, 9.1, z), (x, top + .1, z), .08, look="iron", color=IRON); m.box((x, 8.62, z + e * .1), (.13, .82, .1), "iron", IRON); [m.cyl((x + .75, y, z + e * .05), (x + .75, y, z + e * .11), .035, "brass", BRONZE, sides=5) for y in (8.35, 8.62, 8.9)]
    m.box((0, 10.1, z), (18.6, .07, .1), "iron", OLD)
    for a, b in ((-L, -11.9), (11.9, L)): # A parapet of crossed bars along the whole line.
        n = 30; k = (b - a) / n; m.box(((a + b) / 2, 9.12, z), (b - a, .24, .4), "stone", "a09688", along="x"); m.box(((a + b) / 2, 10.3, z), (b - a, .1, .16), "iron", OLD)
        for i in range(n): m.beam((a + k * i, 9.3, z - .03), (a + k * i + k, 10.25, z - .03), .05, .04, look="iron", color=OLD); m.beam((a + k * i + k, 9.3, z + .03), (a + k * i, 10.25, z + .03), .05, .04, look="iron", color=OLD); m.box((a + k * (i + .5), 9.75, z), (.1, 1.1, .12), "iron", OLD)
for x in (-4.4, 0, 4.4): y = 8. + math.sqrt(1 - (x / 9.6) ** 2) * 7.8 + .25; m.box((x, y, 0), (.28, .28, half * 2 + .1), "iron", IRON, along="z")
m.box((0, 9.1, 0), (L * 2, .24, half * 2 + .06), "iron", "4a4440"); m.solid((0, 9.1, 0), (L * 2, .3, half * 2)); [m.box((0, 9.34, e * .72), (L * 2, .16, .08), "iron", "b0a090") for e in (-1, 1)]; [m.box((-L + i * .9, 9.24, 0), (.24, .1, 2.4), "wood", "5a4a3e") for i in range(int(L * 2 / .9))]
for i in range(7): m.box((-7.5 + i * 2.5, 8.72, 0), (.3, .5, half * 2), "iron", IRON)
for e in (-1, 1): # Where the line goes into the rock.
    with m.at(move(e * 58., 9., 0) @ turn(y=-e * 90)):
        p = [(3., -1.), (3., 3.)] + [(math.cos(math.pi * k / 16) * 3., 3. + math.sin(math.pi * k / 16) * 3.) for k in range(1, 16)] + [(-3., 3.), (-3., -1.)]; ring(m, p, False, 0., 1.1, -3., .5, "stone", "a09688"); ring(m, p, False, 1.05, 1.5, -3., .25, "brick", "a3968c"); m.box((0, 2.6, -2.6), (6.6, 7.4, .1), "iron", "141210", vary=0); [m.beam((e2 * 3.6, 7.2, .2), (e2 * 3.6, -1., 1.6), .3, color=TIMBER) for e2 in (-1, 1)]; m.box((0, 7.1, .3), (8.2, .4, .4), "wood", TIMBER, along="x")
m.tube([(-12.6, .1, 3.7), (-12.6, 7.2, 3.7), (-40, 6.9, 3.7)], .2, "rust", sides=9, flange=3.); m.cable((-9.2, 6.9, 3.3), (9.2, 6.7, 3.3), .7, .03); m.cable((-9.2, 6.5, 3.2), (9.2, 6.9, 3.4), 1.1, .025)
export("bridge", SAVE)
