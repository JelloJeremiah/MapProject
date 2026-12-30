"""What a place that works stands on: rails, wagons, a pump, a winch, taps, a barricade. Any map may use these.
Track runs along Z, six metres a piece. Everything else has its front at +Z. Run through build.py."""
from forms import *
RED, CUT = "c4806a", "d09078"; OIL, FRAME, STEEL = "3c3632", "7a5a48", "8a7a6a"
def rails(m, long, gauge=.72, y=.0, sleepers=True):
    for e in (-1, 1): m.box((e * gauge, y + .13, 0), (.07, .1, long), "iron", "b0a090", along="z"); m.box((e * gauge, y + .07, 0), (.16, .03, long), "rust", "8a6a58", along="z")
    if sleepers: [m.box((m.rnd.uniform(-.06, .06), y + .01, -long / 2 + .5 + i * 1.), (2.3, .13, .24), "wood", "7a6a5a", turn(y=m.rnd.uniform(-3, 3)), along="x") for i in range(int(long))]
def track():
    m = Model("track", 1); rails(m, 6.)
    m = Model("track_broken", 2); [m.box((m.rnd.uniform(-.2, .2), .0, -2.5 + i), (2.3, .13, .24), "wood", "6a5c50", turn(y=m.rnd.uniform(-16, 16)), along="x") for i in range(5) if i != 3]
    m.tube([(-.72, .1, -3), (-.72, .12, 0), (-.8, .3, 1.6), (-1.2, .9, 2.7)], .045, "rust", "9a7a68", 5); m.box((.72, .13, -1.4), (.07, .1, 3.2), "iron", "b0a090", along="z"); m.beam((.9, .1, .6), (1.7, .16, 2.6), .07, .1, "rust", "9a7a68")
    m = Model("buffer", 3); [(m.beam((e * .72, 0, -1.2), (e * .72, 1.1, 0), .16, look="iron", color=FRAME), m.beam((e * .72, -.1, .1), (e * .72, 1.3, .1), .18, look="iron", color=FRAME)) for e in (-1, 1)]; m.box((0, 1.05, .22), (2.5, .42, .26), "wood", "8a4a3a", bevel=.03, along="x"); m.solid((0, .6, -.2), (2.4, 1.3, 1.2))
def rock(m, c, size, t=M(), color=CUT, lines=True):
    """A block of cut stone, with the half pipes the drills left."""
    m.box(c, size, "stone", color, t, bevel=.06, cell=3.)
    if lines:
        w, h, d = size
        with m.at(move(*c) @ t):
            for i in range(int(w / .42)): x = -w / 2 + .28 + i * .42; m.box((x, h * .1, d / 2 + .006), (.07, h * .72, .02), "stone", "a86a54", vary=0)
def wagon(m, loaded):
    m.box((0, .82, 0), (2.1, .2, 4.4), "wood", "7a6250", along="z", bevel=.03); [m.box((e * .8, .62, 0), (.16, .24, 4.6), "iron", FRAME, along="z") for e in (-1, 1)]
    for z in (-1.35, 1.35): m.cyl((-1., .52, z), (1., .52, z), .06, "iron", OIL, sides=8); [m.lathe((e * .72 - e * .05, .52, z), (e, 0, 0), [(.42, -.04), (.42, .0), (.36, .02), (.36, .12), (.1, .13)], "rust", "8a7468", 18) for e in (-1, 1)]
    [m.cyl((e * .5, .72, s * 2.2), (e * .5, .72, s * 2.5), .12, "iron", STEEL, sides=10) for e in (-1, 1) for s in (-1, 1)]
    if loaded: rock(m, (0, 1.72, 0), (1.7, 1.55, 3.3)); [m.tube([(-1.05, .9, z), (-.95, 2.5, z), (.95, 2.5, z), (1.05, .9, z)], .035, "iron", OIL, 6) for z in (-.9, .9)]
    m.solid((0, 1.3 if loaded else .7, 0), (2.1, 2.5 if loaded else 1., 4.6))
def wagons():
    m = Model("stone_wagon", 4); wagon(m, True); m = Model("wagon", 5); wagon(m, False)
    m = Model("wagon_tipped", 6)
    with m.at(move(.4, .95, 0) @ turn(z=78)): wagon(m, False)
    rock(m, (2.6, .55, .5), (1.6, 1.4, 2.9), turn(8, 24, 14))
    m.solid((2.6, .6, .5), (1.7, 1.4, 3.), turn(y=24))
def stones():
    m = Model("stones", 7); rock(m, (0, .75, 0), (2.8, 1.5, 1.8)); rock(m, (3., .75, .2), (2.6, 1.5, 1.7), turn(y=5), "c88872"); rock(m, (1.4, 2.26, .05), (2.7, 1.5, 1.7), turn(y=-7), "d49a80"); [m.box((x, .0, 0), (.2, .1, 2.2), "wood", "7a6a5a", along="z") for x in (-1., 1., 2.2, 3.8)]; m.solid((1.5, .75, .1), (5.6, 1.5, 1.9)); m.solid((1.4, 2.26, .05), (2.7, 1.5, 1.7), turn(y=-7))
    m = Model("stone_one", 8); rock(m, (0, .72, 0), (2.7, 1.5, 1.7), turn(3, 0, 4)); m.solid((0, .72, 0), (2.7, 1.5, 1.7))
def winch():
    """The drum that let wagons down the Incline on a cable, under its own roof."""
    m = Model("winch", 9); m.box((0, .1, 0), (8.4, .5, 6.4), "blocks", "b88470", bevel=.06, solid=True)
    for x in (-3.8, 0, 3.8):
        for z in (-2.8, 2.8): m.beam((x, .3, z), (x, 5.2, z), .3, color=TIMBER, solid=True); m.beam((x, 3.9, z), (x, 5.1, z * .62), .16, color=TIMBER)
        m.beam((x, 5.2, -3.1), (x, 5.2, 3.1), .28, color=TIMBER)
    [m.beam((-4.2, 5.45, z), (4.2, 5.45, z), .24, color=TIMBER) for z in (-2.8, 2.8)]; m.roof(-4.2, -3.2, 4.2, 3.2, 5.6, 1.9)
    m.lathe((-1.7, 2.2, 0), (1, 0, 0), [(1.75, 0), (1.75, .16), (1.25, .18), (1.25, 3.22), (1.75, 3.24), (1.75, 3.4)], "iron", STEEL, 30); [m.lathe((-1.45 + i * .17, 2.2, 0), (1, 0, 0), [(1.27, 0), (1.34, .08), (1.27, .16)], "iron", OIL, 26, False) for i in range(12)]
    m.cyl((-3., 2.2, 0), (3.2, 2.2, 0), .2, "iron", STEEL, sides=14); [m.box((x, 1.25, 0), (.4, 1.9, 1.3), "iron", FRAME, bevel=.05) for x in (-2.35, 2.35)]; m.solid((0, 2, 0), (4.8, 3.5, 3.5))
    m.lathe((2.75, 2.2, 0), (1, 0, 0), [(1.15, 0), (1.45, .02), (1.45, .22), (1.15, .24)], "rust", "a08470", 26, False); [m.beam((2.87, 2.2, 0), (2.87, 2.2 + math.cos(a) * 1.25, math.sin(a) * 1.25), .14, look="rust") for a in [i * TAU / 6 for i in range(6)]]
    m.beam((3.3, .4, 1.9), (3.3, 1.9, 2.4), .08, look="iron", color=STEEL); m.ball((3.3, 1.95, 2.42), .09, "plate", "a33f2a"); m.cable((-.4, 1.05, 1.1), (-.4, .5, 5.2), .1, .045, 8); m.cable((-.4, .5, 5.2), (-1.4, .12, 7.6), .05, .045, 5)
    boiler(m, (-3.1, .35, -1.6), 1.9, .42); m.lampshade((0, 5., 2.5), .22, power=1.2, reach=8., drop=.3); m.box((0, 4.4, 3.02), (3.4, .7, .06), "planks", "9a8060", along="x")
def pump():
    """A beam engine: the beam rocks over its post, one end on the steam cylinder, the other on the rods down the shaft."""
    m = Model("pump", 10); m.box((0, .15, 0), (3.4, .7, 7.4), "blocks", "b88470", bevel=.06, solid=True)
    for e in (-1, 1): m.beam((e * 1.1, .4, -.9), (e * .5, 5.2, 0), .3, look="iron", color=FRAME); m.beam((e * 1.1, .4, .9), (e * .5, 5.2, 0), .3, look="iron", color=FRAME); m.beam((e * .95, 1.9, -.62), (e * .95, 1.9, .62), .16, look="iron", color=FRAME)
    m.cyl((-.8, 5.25, 0), (.8, 5.25, 0), .2, "brass", BRONZE, sides=14); m.solid((0, 2.8, 0), (2.4, 5.2, 2.))
    with m.at(move(0, 5.3, 0) @ turn(x=9)):
        plate(m, [(-3.5, -.12), (0, -.42), (3.5, -.12), (3.5, .2), (0, .5), (-3.5, .2)], -.14, .14, "iron", STEEL, .02, turn(y=90), back=True); [m.lathe((0, .04, z), (1, 0, 0), [(.2, -.22), (.2, .22)], "brass", BRONZE, 12) for z in (-3.3, 3.3)]
    m.lathe((0, .4, 2.7), (0, 1, 0), [(.72, 0), (.72, .2), (.6, .24), (.6, 2.2), (.72, 2.24), (.72, 2.42), (.2, 2.5)], "copper", "b08a6a", 22); m.cyl((0, 2.8, 2.7), (0, 4.8, 3.22), .07, "iron", "c0b8a8", sides=10); m.solid((0, 1.6, 2.7), (1.4, 2.6, 1.4))
    m.cyl((0, -3., -3.1), (0, 5.8, -3.26), .09, "iron", "c0b8a8", sides=10); m.lathe((0, -.5, -3.1), (0, 1, 0), [(.5, 0), (.5, 1.7), (.62, 1.74), (.62, 1.9), (.12, 1.96)], "iron", STEEL, 18); m.tube([(.4, 1., -3.1), (1.5, 1., -3.1), (1.5, 1., -.4), (2.4, 1., -.4), (2.4, 2.7, -.4)], .2, "rust", "9a8a7a", 12, .5, flange=1.2)
    boiler(m, (2.9, 0, 2.6), 2.6, .62); m.tube([(2.9, 2.4, 2.6), (2.2, 3., 2.6), (.6, 2.6, 2.7)], .1, "copper", "b08a6a", 9, .4); m.note("smoke", move(2.9, 5.2, 2.6), size=1.2); valve(m, (2.4, 1.7, -.16), .24); dial(m, (1.02, 1.6, .98), .2); m.solid((2.6, 1.2, 1.2), (1.3, 2.6, 4.2))
def taps():
    """Where everybody fetches water, and pays: a cistern on legs, three taps, a trough and a meter."""
    m = Model("taps", 11); m.box((0, .02, .5), (4.6, .24, 3.8), "blocks", "b88470", bevel=.04)
    for x in (-1.3, 1.3):
        for z in (-.9, .7): m.beam((x * 1.1, 0, z * 1.1), (x, 3.3, z), .18, color=TIMBER, solid=True)
    [m.beam((-1.35, .6, z), (1.35, 3., z), .1, color=TIMBER) for z in (-.95,)]; m.box((0, 3.36, -.1), (3.1, .16, 2.3), "planks", "8a7458", along="x"); m.lathe((0, 3.42, -.1), (0, 1, 0), [(1.15, 0), (1.2, 1.9), (1.3, 1.92), (.1, 2.5)], "planks", "94806a", 22); [m.lathe((0, 3.42 + y, -.1), (0, 1, 0), [(1.2, 0), (1.22, .03), (1.22, .1), (1.2, .13)], "iron", FRAME, 22, False) for y in (.25, .95, 1.6)]
    m.tube([(0, 3.4, .5), (0, 1.5, .8), (-1.2, 1.5, .8)], .07, "copper", "b08a6a", 9, .2); m.tube([(0, 1.5, .8), (1.2, 1.5, .8)], .07, "copper", "b08a6a", 9)
    for x in (-1.1, 0, 1.1): m.tube([(x, 1.5, .8), (x, 1.5, 1.12), (x, 1.32, 1.16)], .05, "brass", BRASS, 8, .08); m.box((x, 1.63, .98), (.2, .04, .05), "brass", BRASS)
    m.box((0, .42, 1.3), (3., .1, .8), "stone", RED); [m.box((0, .56, 1.3 + e * .37), (3.1, .4, .1), "stone", RED, bevel=.02) for e in (-1, 1)]; [m.box((e * 1.5, .56, 1.3), (.1, .4, .84), "stone", RED, bevel=.02) for e in (-1, 1)]; m.box((0, .62, 1.3), (2.9, .02, .66), "glass", "7aa0a4"); m.solid((0, .4, 1.3), (3.1, .8, .9))
    m.box((1.85, 1.6, .75), (.5, .8, .24), "plate", "6a7a74", bevel=.03); m.beam((1.85, 0, .75), (1.85, 1.3, .75), .1, look="iron"); dial(m, (1.85, 1.72, .88), .16); m.box((-2., 1.7, .7), (.9, 1.1, .05), "planks", "3a3a38", along="x"); [m.box((-2.32 + (i % 6) * .12, 2.02 - (i // 6) * .26, .73), (.025, .16, .01), "plaster", "f0e8d8", turn(z=-8 if i % 5 else 60), vary=0) for i in range(17)]; m.beam((-2., 0, .66), (-2., 1.2, .66), .09, color=TIMBER)
    m.prop("bucket", (-.9, .14, 2.3)); m.prop("bucket", (.5, .14, 2.45)); m.lampshade((0, 3.2, .9), .2, power=1.3, reach=8., drop=.2)
def memorial():
    """One lamp for everybody who did not come up. They hang on the frame that once held the shift's lamps."""
    m = Model("memorial", 12); m.box((0, .06, .2), (6.6, .3, 1.9), "blocks", "b88470", bevel=.05); [m.beam((x, 0, 0), (x, 3., 0), .2, color=TIMBER, solid=True) for x in (-2.9, 0, 2.9)]; m.box((0, 3.05, 0), (6.4, .2, .3), "wood", TIMBER, along="x"); [m.box((0, y, 0), (5.8, .08, .1), "iron", FRAME, along="x") for y in (1.55, 2.6)]; n = 0
    for y in (2.6, 1.55):
        for i in range(12):
            x = -2.62 + i * .476
            if abs(x) < .16: continue
            n += 1; lit = n % 7 == 3; m.tube([(x, y - .02, .06), (x, y - .14, .12)], .012, "iron", OIL, 4, .02); m.lathe((x, y - .52, .12), (0, 1, 0), [(.085, 0), (.09, .06), (.055, .08)], "brass", BRONZE, 9); m.lathe((x, y - .44, .12), (0, 1, 0), [(.05, 0), (.052, .16)], "glass", WARM if lit else "9aa4a0", 9, glow=1. if lit else 0.); m.lathe((x, y - .28, .12), (0, 1, 0), [(.07, 0), (.05, .08), (.012, .14)], "brass", BRONZE, 9)
            if lit: m.note("glows", move(x, y - .36, .16), color=WARM, size=.6)
    m.box((0, .72, .1), (4.4, .62, .1), "stone", "8a5a4c", bevel=.02); [m.box((-1.9 + (i % 11) * .38, .86 - (i // 11) * .2, .157), (.28, .05, .01), "stone", "e0c0a8", vary=0) for i in range(22)]; [m.lathe((x, .22, .85), (0, 1, 0), [(.17, 0), (.15, .1), (.08, .17), (.01, .19)], "plate", c, 12) for x, c in ((-1.4, "c0983a"), (-.7, "a8a090"), (1.1, "c0983a"))]; [m.prop(k, (x, .22, z)) for k, x, z in (("bottle", .3, .9), ("jar", .55, .8), ("jar", -2.1, .9))]; m.solid((0, .6, .1), (6., 1., .4))
def barricade():
    m = Model("barricade", 13); k = m.rnd # Four metres of whatever could be stood on end.
    for x in (-1.7, 0, 1.7): m.beam((x, -.4, -.35), (x + k.uniform(-.1, .1), 3.9, -.3), .2, look="iron", color=FRAME); m.beam((x, .0, -2.1), (x, 2.7, -.4), .16, look="iron", color=FRAME)
    [m.box((0, y, -.3), (4.2, .16, .12), "iron", FRAME, along="x") for y in (.9, 2.6)]; x = -2.
    while x < 1.9: w = k.uniform(.6, 1.2); h = k.uniform(2.9, 4.1); m.box((x + w / 2, h / 2 - .3, k.uniform(-.16, .02)), (w + .15, h, .05), k.choice(["corrugated", "plate", "rust", "corrugated"]), k.choice(["8a7a68", "6a7a74", "a86a48", "b0a088", "8a4a38"]), turn(z=k.uniform(-5, 5), y=k.uniform(-4, 4))); x += w
    with m.at(move(-.7, .75, .2) @ turn(x=80, y=0, z=0)): m.wheel((0, 0, 0), (0, 1, 0), .5, .25)
    for i in range(5): m.beam((-1.8 + i * .9, .1, .1), (-1.8 + i * .9 + k.uniform(-.2, .2), 1.3 + k.random() * .4, 1.3), .09, look="iron", color="8a5a3e")
    m.solid((0, 1.9, -.2), (4.1, 4.4, .6)); m.solid((0, .5, .6), (4., 1.1, 1.2))
    m = Model("watch_post", 14)
    for x in (-1.2, 1.2):
        for z in (-1.2, 1.2): m.beam((x * 1.25, -.3, z * 1.25), (x, 5.2, z), .2, color=TIMBER, solid=True); m.beam((x, 5.2, z), (x, 7.4, z), .14, color=TIMBER)
    for z in (-1, 1): m.beam((-1.45, .8, z * 1.45), (1.25, 4.4, z * 1.25), .1, color=TIMBER); m.beam((1.45, .8, z * 1.45), (-1.25, 4.4, z * 1.25), .1, color=TIMBER)
    m.box((0, 5.2, 0), (3.2, .16, 3.2), "planks", "8a7458", along="x", solid=True); [m.box((sx * 1.5, 5.8, sz * 1.5) if 0 else ((0, 5.75, z) if a else (z, 5.75, 0)), (3.1, .95, .06) if a else (.06, .95, 3.1), "corrugated", c) for a, z, c in ((1, 1.5, "8a7a68"), (0, 1.5, "6a7a74"), (0, -1.5, "a88468"))]; m.roof(-1.7, -1.7, 1.7, 1.7, 7.4, .7); m.lampshade((0, 7.2, 1.2), .3, power=2., reach=14., drop=.2)
    [m.beam((-.25 if e < 0 else .25, -.2, -2.3), (-.25 if e < 0 else .25, 5.9, -1.6), .07, look="iron", color=STEEL) for e in (-1, 1)]; [m.cyl((-.25, .3 + i * .34, -2.24 + i * .038), (.25, .3 + i * .34, -2.24 + i * .038), .02, "iron", STEEL, sides=5) for i in range(16)]
def sorting():
    """Where scrap becomes something: a long table, and a bin for every metal."""
    m = Model("sorting", 15); k = m.rnd; m.box((0, .86, 0), (6., .1, 1.5), "plate", "8a8478", along="x"); [m.beam((x, 0, z), (x, .84, z), .12, look="iron", color=FRAME) for x in (-2.8, 0, 2.8) for z in (-.6, .6)]; [m.box((0, .98, z), (6., .16, .05), "iron", FRAME, along="x") for z in (-.74, .74)]; m.solid((0, .5, 0), (6., 1., 1.5))
    for i in range(46): m.box((k.uniform(-2.8, 2.8), .95 + k.random() * .12, k.uniform(-.55, .55)), (k.uniform(.08, .34), k.uniform(.03, .12), k.uniform(.08, .3)), k.choice(["iron", "copper", "brass", "plate", "rust"]), k.choice(["b0a090", "c08a5a", "c8a860", "8a8478", "a06a48"]), turn(k.uniform(-30, 30), k.uniform(0, 360), k.uniform(-30, 30)))
    for i, (look, c) in enumerate((("copper", "c88a58"), ("brass", "d0b068"), ("iron", "8a8a88"), ("rust", "a06a48"))):
        x = -2.4 + i * 1.6; [m.box((x + ax, .45, 1.9 + az), s, "planks", "8a7458", along="x" if s[0] > s[2] else "z") for ax, az, s in ((0, .55, (1.3, .9, .06)), (0, -.55, (1.3, .9, .06)), (.62, 0, (.06, .9, 1.1)), (-.62, 0, (.06, .9, 1.1)))]; m.solid((x, .45, 1.9), (1.3, .9, 1.16)); [m.box((x + k.uniform(-.5, .5), .7 + k.random() * .22, 1.9 + k.uniform(-.42, .42)), (k.uniform(.12, .4), k.uniform(.03, .12), k.uniform(.12, .4)), look, c, turn(k.uniform(-50, 50), k.uniform(0, 360), k.uniform(-50, 50))) for _ in range(22)]
    [m.beam((x, 0, -1.), (x, 3.1, -1.), .13, color=TIMBER, solid=True) for x in (-3.1, 0, 3.1)]; [m.beam((x, 0, 2.7), (x, 2.6, 2.7), .13, color=TIMBER, solid=True) for x in (-3.1, 3.1)]; m.tarp((-3.3, 3.2, -1.2), (3.3, 3.2, -1.2), (3.3, 2.65, 2.9), (-3.3, 2.6, 2.9), .45, "b07a4a", 3); m.lampshade((0, 2.9, -.2), .22, power=1.2, reach=8., drop=.35)
def chute():
    """From a line up on a bridge to the ground: wagons tip their load into it. The mouth lies 9 metres up, at z 0."""
    m = Model("chute", 16); a, b = V((0, 9.1, .2)), V((0, 1.9, 10.5)); d = b - a; s = V((1, 0, 0)); up = s.cross(d.normalized()); up = up if up.y > 0 else -up
    q = lambda t, x, y: a + d * t + s * x * (1.5 - t * .4) + up * y
    m.quad(q(0, -1, 0), q(1, -1, 0), q(1, 1, 0), q(0, 1, 0), "plate", "8a7f72"); m.quad(q(0, 1, -.06), q(1, 1, -.06), q(1, -1, -.06), q(0, -1, -.06), "rust", "7a6456")
    for e in (-1, 1): p = [q(0, e, 0), q(1, e, 0), q(1, e, .75), q(0, e, 1.1)]; m.quad(*(p if e < 0 else p[::-1]), "rust", "9a7a62"); m.quad(*(p[::-1] if e < 0 else p), "rust", "8a6a56"); m.beam(q(0, e, 1.1), q(1, e, .75), .12, look="iron", color=FRAME)
    for t, h in ((.12, 0), (.5, 0), (.88, 0)):
        for e in (-1, 1): c = q(t, e, -.08); m.beam((c.x * 1.35, -.3, c.z), tuple(c), .22, look="iron", color=FRAME, solid=True)
        c0, c1 = q(t, -1, -.1), q(t, 1, -.1); m.beam((c0.x * 1.1, c0.y - .1, c0.z), (c1.x * 1.1, c1.y - .1, c1.z), .18, look="iron", color=FRAME)
        if t < .8: m.beam((c0.x * 1.3, .6, c0.z), (c1.x * 1.05, c1.y - .4, c1.z), .1, look="iron", color=FRAME)
def far_line():
    """For lines far away on the plain: a deck forty metres long, and a pier one metre tall that the map stretches."""
    m = Model("line_deck", 17, False); m.box((0, -.9, 0), (6., 1.8, 40.), "brick", "b09c90", vary=0, cell=30.); m.box((0, .1, 0), (7., .35, 40.), "stone", "a89a8c", vary=0, cell=30.); [m.box((e * 3.2, .7, 0), (.3, 1.1, 40.), "iron", FRAME, vary=0, cell=30.) for e in (-1, 1)]
    m.box((0, -2.4, 0), (5., 1.4, 40.), "brick", "a08c82", vary=0, cell=30.)
    m = Model("line_pier", 18, False); m.box((0, -.5, 0), (5.2, 1., 4.2), "brick", "b09c90", vary=0, cell=30.); m.box((0, -.03, 0), (6., .05, 5.2), "stone", "a89a8c", vary=0, cell=30.)
    m = Model("portal", 19, False); o = [(-4.4, -9.), (-4.4, 5.)] + [(-4.4 * math.cos(math.pi * i / 10), 5. + 4.4 * math.sin(math.pi * i / 10)) for i in range(1, 10)] + [(4.4, 5.), (4.4, -9.)]
    ring(m, o, False, -.02, 1.6, -5., .6, "blocks", "b88470"); plate(m, o[::-1], -1.4, -1.3, "iron", "0c0a0a", back=True); m.box((0, 11.6, .1), (9., 1.2, 1.6), "blocks", "c4906c")
track(); wagons(); stones(); winch(); pump(); taps(); memorial(); barricade(); sorting(); chute(); far_line()
