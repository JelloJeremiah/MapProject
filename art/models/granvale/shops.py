"""The places people can enter. Fronts face +Z; every storey is one unbroken skin (walls.Shell). Run through build.py."""
from rooms import *
ONLY = globals().get("ONLY", ()); SAVE = globals().get("SAVE", True)
def floors(m, s, y=.1, look="concrete", color="8f887e"): s.slab(y, look, color, .3, under=("stone", BLACK))

def garage():
    """The motor hall: brick with rounded corners under a great curved tin roof."""
    m = Model("garage", 21); w, d, h = 16., 12., 4.8; s = Shell(m, corners(w, d, ("r", 2.2), ("c", .8)))
    holes = [H(0, -2.6, 5.6, 3.9, .1, "slant", "gate", more=(.8,)), H(0, 4.35, 1.1, 2.9, .1, "rect", "door", leaf=2.25), H(0, 2.15, 1.3, 1.9, 1.2, "arch", bars="grid")] + [H(1, a, 1.6, 2.1, 1.3, "arch", bars="grid") for a in (-2.4, .6, 3.6)] + [H(3, a, 1.6, 2.1, 1.3, "arch", bars="grid") for a in (-3.6, -.6, 2.4)] + [H(2, a, 2.2, 1.2, 2.6, "slant", bars="grid") for a in (-4.6, 4.6)]
    s.wall(0, h, "brick", "c0b4a8", holes, ("brick", "a89c92"), top=False); plinth(s, -.6, .7, feet(holes)); course(s, 4.2, .16, .06); floors(m, s)
    s.slab(h - .04, "corrugated", "8a8478", .2, [(-5.85, -4.25, 5.85, 4.25)], under=("planks", "8a7862")); coping(s, h, .45, "brick", "c0b4a8")
    c = Shell(m, corners(12.4, 9.2), .3); c.wall(h - .2, h + .55, "corrugated", "8a7c6c", solid=False, inner=("planks", "8a7862")); vault(m, -6.1, 6.1, -4.5, 4.5, h + .5, 2.5)
    for e in (-1, 1): gable(m, -6., 6., h + .5, 2.42, e * 4.3, "planks", "8a7258")
    scrap(m, s, 0, [(-4.4, 4.45, 1.8, .7), (.9, 4.45, 1.5, .6)]); gearwork(m, s, 0, 2.6, 4.45, .36)
    with m.at(s.frame(0, 0)):
        m.cyl((-5.1, 3.72, -.62), (-.1, 3.72, -.62), .24, "corrugated", "8a9088", sides=14)
        for x in (-5.75, .55): m.lathe((x, -.1, .55), (0, 1, 0), [(.2, 0), (.2, 1.0), (.1, 1.08), (.001, 1.09)], "iron", "8a6a3a", 12); m.solid((x, .5, .55), (.4, 1., .4))
        for x in (-2.6,): m.lampshade((x, 4.35, .75), .28, power=2.2, reach=11, drop=.12); m.tube([(x, 4.46, .75), (x, 4.46, -.05)], .03, "brass", BRONZE, sides=6)
        awning(m, 3.35, 5.5, 3.55, 1.7, .4, "7f9a92")
    s.posts(1, (-.9, 2.1), .7, 4.2); s.posts(3, (.9, -2.1), .7, 4.2); s.posts(2, (-2.6, 0, 2.6), .7, 4.2); scrap(m, s, 2, [(-1.3, 1., 1.6, 1.3), (1.4, 1.9, 1.2, 1.5)]); pipes(m, s, 2, 6.4, .2, 4.7)
    # The lift, with somebody's car on it.
    for x in (-4.1, -1.3):
        e = 1 if x < -2.7 else -1; m.box((x, 1.28, .2), (.24, 2.36, .3), "plate", "a8842e", solid=True, bevel=.03); m.lathe((x, .1, .2), (0, 1, 0), [(.34, -.05), (.34, .06), (.22, .1)], "iron", sides=8)
        for z in (.9, -.6): m.box((x + e * .5, 1.28, z), (.8, .1, .14), "iron")
    m.note("puts", move(-2.7, 1.02, .2), kind="sedan"); m.box((-2.7, 2.5, .2), (3.2, .16, .22), "plate", "a8842e", bevel=.03)
    # An engine hanging from a hoist on a beam across the hall.
    m.box((2.7, 4.32, 0), (.2, .28, d - .4), "iron", BRONZE); m.box((2.7, 4.05, 1.2), (.32, .34, .5), "plate", "a8842e", bevel=.03); m.note("puts", move(2.7, 1.35, 1.2), kind="engine_loose"); [m.cable((2.7, 3.9, 1.2), (2.7 + x, 2.0, 1.2), 0, .02, 1, "8a8478") for x in (-.25, .25)]
    bench(m, (-3.4, .1, -5.25), 5.); bench(m, (-7.25, .1, -.6), 3.4, turn(y=90)); shelves(m, (7.4, .1, .7), 2.2, turn(y=-90), 4, ("can", "toolbox", "jar", "can"), 2.2)
    for x, z, n in ((-6.3, 3.6, 5), (-5.5, 4.3, 3), (1.2, -5.1, 4)):
        for i in range(n): m.prop("tire", (x + m.rnd.uniform(-.05, .05), .1 + i * .222, z + m.rnd.uniform(-.05, .05)))
        m.solid((x, .1 + n * .11, z), (.7, n * .22, .7))
    for p, c in (((-7.3, .1, 1.8), "a33f2a"), ((-7.3, .1, 2.2), "4a6a72")): m.prop("gas_bottle", p, color=c)
    m.prop("drum", (.4, .1, -5.2), color="6a7a72"); m.prop("jack", (.6, .1, 2.6), turn(y=60)); m.prop("bucket", (-4.8, .1, 3.2)); m.prop("toolbox", (-.6, .1, 1.8), turn(y=-20)); m.prop("scrap_small", (6.2, .1, 3.2), size=.8)
    for i, c in enumerate(((-2.4, .118, .4), (3., .121, 1.4), (4.6, .124, -.9))): m.lathe(c, (0, 1, 0), [(.9 + m.rnd.random() * .5, 0), (.001, .003)], "iron", "1c1a18", 14, False)
    # The office on its gallery.
    y = 2.6; g = [(3.2, -5.8), (7.8, -5.8), (7.8, -1.55), (5.62, -1.55), (5.62, -2.6), (3.2, -2.6)]; slab(m, g, y, "planks", "8a7a6a", .18); m.solid((5.5, y - .09, -4.2), (4.6, .18, 3.2)); m.solid((6.7, y - .09, -2.08), (2.16, .18, 1.06))
    m.rail((5.7, y, -1.6), (7.65, y, -1.6), "brass", BRONZE); m.rail((3.25, y, -2.65), (5.6, y, -2.65), "brass", BRONZE); m.rail((3.25, y, -5.65), (3.25, y, -2.65), "brass", BRONZE); [m.beam((x, .05, -2.75), (x, y - .1, -2.75), .14, look="iron", solid=True) for x in (3.4, 7.5)]; m.beam((7.5, .05, -1.72), (7.5, y - .1, -1.72), .14, look="iron", solid=True)
    m.stairs((2.75, .1, -2.12), (1, 0), y - .1, .95, 1.13); m.box((6.5, y + .74, -5.1), (1.7, .06, .8), "wood", "8a6a4a", solid=True, along="x"); m.box((5.95, y + .355, -5.1), (.5, .71, .7), "plate", "6a7a74"); m.box((7.2, y + .355, -5.1), (.1, .71, .7), "wood"); m.prop("chair", (6.5, y, -4.3), turn(y=180)); m.prop("mug", (6.9, y + .77, -4.95)); m.prop("mattress", (4.1, y, -4.5)); m.lampshade((6.2, 4.3, -4.3), .18, power=1.1, reach=6, drop=.4)
    m.lampshade((-2.7, 4.7, -2.6), .28, power=1.8, reach=10, drop=2.3); m.lampshade((4.8, 4.7, 2.6), .24, "ffd8a0", 0, drop=2.2); tank(m, (7., h, -4.6), .7, 1.2, .5, GREEN); lean(m, s, 1, -4.3 + .2, 2.6, 2.2); gauges(m, s, 1, 4.9, 1.1); gearwork(m, s, 3, 3.9, 3.9); scrap(m, s, 3, [(-5.0, 1.4, 1., 1.3)]); shack(m, 2.6, 1.3, 1.9, move(6.75, h - .04, 1.2) @ turn(y=90), "corrugated", "9a7a62"); laundry(m, (6.8, h + 1.9, -.4), (6.8, h + 1.9, -3.8)); stovepipe(m, (-6.95, h - .1, -4.4), 2.8)
    e = Model("engine_loose", 22, False); loose(e)
def loose(e, y=0.):
    e.box((0, y + .25, 0), (.5, .42, .95), "iron", "8a8480", bevel=.05); e.box((0, y, 0), (.42, .16, .8), "iron", "4a4644", bevel=.04); e.cyl((0, y + .5, .05), (0, y + .7, .05), .2, "brass", BRASS, sides=14)
    for k in (-1, 1):
        with e.at(move(k * .3, y + .5, 0) @ turn(z=-k * 40)): e.box((0, 0, 0), (.3, .3, .92), "iron", "9a948a", bevel=.04); e.box((0, .19, 0), (.24, .1, .86), "plate", GREEN, bevel=.03)
        for i in range(4): e.tube([(k * .42, y + .42, i * .22 - .33), (k * .62, y + .34, i * .22 - .33), (k * .64, y + .05, i * .1 - .5)], .045, "brass", BRONZE, sides=6)
    for r, q in ((.17, .1), (.12, .42)): e.cyl((0, y + q, .46), (0, y + q, .58), r, "iron", sides=12)

def workshop():
    """The engineering hall: cut corners, brick below, tin and boards above, two floors around a turbine."""
    m = Model("workshop", 31); w, d, h, top = 14., 10., 3.7, 6.9; s = Shell(m, corners(w, d, ("c", 1.5), ("c", .8)))
    holes = [H(0, -1., 2.8, 3., .1, "slant", "gate", more=(.5,))] + [H(0, a, 1.4, 1.9, 1.05, "slant", bars="grid", more=(.35,)) for a in (-4.1, 2.25, 4.45)] + [H(0, a, 1.4, 2.1, 4.5, "arch", bars="grid") for a in (-4.1, 2.25, 4.45)] + [H(0, -1, 2.4, 2.1, 4.5, "arch", bars="grid")]
    holes += [H(q, a, 1.5, 1.9, y, "arch", bars="grid") for q, a, y in ((3, 0, 1.2), (3, -2.4, 4.5), (3, 1.2, 4.5), (1, -1.2, 1.2), (1, 2.4, 4.5), (1, -1.2, 4.5), (2, 3.2, 1.2), (2, 3.2, 4.5), (2, 0.2, 1.2))] + [H(2, 4.9, 1.1, 2.3, .1, "rect", "door")]
    s.wall(0, 3.8, "brick", "c0b4a8", [q for q in holes if q["sill"] < 3], ("brick", "a89c92"), top=False); s.wall(3.8, top, "corrugated", "7f8a80", [q for q in holes if q["sill"] > 3], ("planks", "8a7862"), top=False); plinth(s, -.6, .7, feet(holes)); course(s, 3.72, .3, .12); floors(m, s); y = h + .1; stair = (1.92, -4.69, 6.5, -3.55); hub = V((-2.9, .1))
    s.slab(y, "planks", "8f7c66", .2, [stair], hole_loops=[[(hub.x + math.cos(i * TAU / 20) * 1.75, hub.y + math.sin(i * TAU / 20) * 1.75) for i in range(20)]], solid=False)
    q = [(-6.95, -4.95, -4.62, 4.95), (-1.18, -4.95, 1.92, 4.95), (-4.62, -4.95, -1.18, -1.62), (-4.62, 1.82, -1.18, 4.95), (1.92, -3.55, 6.95, 4.95), (6.5, -4.95, 6.95, -3.55)]; [m.solid(((a + c) / 2, y - .1, (b + e) / 2), (c - a, .2, e - b)) for a, b, c, e in q]
    for r in (1.86,): # A round railing about the turbine.
        for hh in (.55, 1.): p = [V((hub.x + math.cos(i * TAU / 24) * r, y + hh, hub.y + math.sin(i * TAU / 24) * r)) for i in range(25)]; m.tube(p, .028, "brass", BRASS, 6, 0, False)
        for i in range(12): a = i * TAU / 12; c = V((hub.x + math.cos(a) * r, y, hub.y + math.sin(a) * r)); m.cyl(c, c + V((0, 1., 0)), .025, "brass", BRASS, sides=6); m.solid(c + V((0, .5, 0)), (.1, 1.1, 1.02), M.Rotation(-a, 4, "Y"))
    m.stairs((6.25, .1, -4.12), (-1, 0), h, 1.05, 1.18, "6a4a34"); m.rail((1.92, y, -3.5), (6.5, y, -3.5), "brass", BRONZE); m.rail((6.55, y, -4.6), (6.55, y, -3.5), "brass", BRONZE)
    s.slab(top - .04, "corrugated", "8a8478", .2, under=("planks", "8a7862")); coping(s, top, .35, "corrugated", "7f8a80", cap=("iron", IRON))
    s.posts(0, (-5.3, -2.85, .82, 3.36), .7, top - .1, .2, .13); s.posts(1, (.6,), .7, top - .3); s.posts(3, (-1.05,), 4.2, top - .3); s.posts(2, (1.7, -2.6), .7, top - .3)
    with m.at(s.frame(0, -1)): m.lampshade((0, 3.52, .95), .24, power=1.7, reach=9, drop=.1); m.tube([(0, 3.61, .95), (0, 3.61, -.04)], .03, "iron", IRON, sides=6)
    with m.at(move(-2.4, top - .05, -.4)): # Light for the hall comes through a long roof raised above the first.
        k = Shell(m, corners(6.6, 4.6, ("c", .5), ("c", .5)), .12); k.wall(0, 1.5, "planks", "7a6a56", [H(q, a, 1.5, .8, .45, "rect", "room", bars="grid") for q in (0, 2) for a in (-1.9, 0, 1.9)], inner=None, solid=False, top=False)
        with m.at(turn(y=90)): vault(m, -2.4, 2.4, -3.4, 3.4, 1.46, 1.1, color="8a6a54", glazed=False, solid=False); [gable(m, -2.3, 2.3, 1.46, 1.02, e * 3.2, "planks", "7a6a56") for e in (-1, 1)]
        m.solid((0, .9, 0), (6.4, 2.4, 4.4))
    chimney(m, (4.9, top - .1, -2.4), 3.6, .62); shack(m, 3.6, 3., 2.1, move(4.3, top - .04, 2.2), "corrugated", "8a7c6c"); laundry(m, (2.6, top + 2., -.4), (6.2, top + 1.9, -.6)); bare(m, s, 1, [(-3.2, 1.1, 3, 5)]); gauges(m, s, 2, -3.4, 1.); mainpipe(m, s, 1, 3.95); scrap(m, s, 3, [(-.95 - 2.2, 1., 1.4, 1.5), (3., 4.5, 1.2, 1.6)])
    for x in (-4.95, .5, 3.6): m.box((x, h - .22, 0), (.2, .26, d - .4), "wood", "6a5240", along="z")
    for x, z in ((-4.95, 2.4), (3.6, -1.6)): m.lathe((x, .05, z), (0, 1, 0), [(.24, 0), (.24, .2), (.13, .28), (.11, h - .75), (.2, h - .5), (.24, h - .4), (.24, h - .3)], "brass", BRONZE, 8); m.solid((x, 1.8, z), (.26, 3.4, .26))
    # Their great work: a turbine that stands up through both floors.
    m.lathe((hub.x, .08, hub.y), (0, 1, 0), [(1.3, 0), (1.3, .3), (1.05, .42), (.95, .5), (.95, 1.5), (1.15, 1.6), (1.15, 1.85), (.8, 2.), (.76, 2.25)], "plate", GREEN, 24, False); m.lathe((hub.x, 2.3, hub.y), (0, 1, 0), [(.74, 0), (.78, .1), (.78, .6), (.74, .7)], "glass", TEAL, 20, False, glow=.8)
    m.lathe((hub.x, 2.96, hub.y), (0, 1, 0), [(.8, 0), (.76, .1), (.72, .8), (.95, 1.), (.95, 1.35), (.6, 1.75), (.36, 2.2), (.42, 2.3), (.2, 2.5), (.05, 2.8), (.012, 3.4)], "plate", GREEN, 24, False)
    for v, r in ((.42, 1.08), (1.68, 1.2), (4.08, 1.0), (4.2, 1.0)): m.lathe((hub.x, v, hub.y), (0, 1, 0), [(r - .12, 0), (r, .015), (r, .075), (r - .12, .09)], "brass", BRASS, 24, False)
    m.solid((hub.x, 2.6, hub.y), (1.9, 5., 1.9))
    for i in range(8): a = i * TAU / 8; c, z = math.cos(a), math.sin(a); m.beam((hub.x + c * .88, 2.15, hub.y + z * .88), (hub.x + c * .88, 3.1, hub.y + z * .88), .08, look="iron", color=BRONZE); m.tube([(hub.x + c * .9, 1., hub.y + z * .9), (hub.x + c * 1.3, 1.2, hub.y + z * 1.3), (hub.x + c * 1.3, .2, hub.y + z * 1.3)], .06, "brass", BRASS, 7)
    m.lamp((hub.x, 2.6, 1.5), TEAL, 1.4, 7.); m.note("glows", move(hub.x, 2.6, 1.1), color=TEAL, size=2.6); m.tube([(hub.x, .6, -.9), (hub.x, .6, -4.2), (hub.x, 3.2, -4.2), (-6.5, 3.2, -4.2)], .15, "brass", BRONZE, 9, flange=1.4)
    # A shaft under the ceiling drives the machines with belts.
    m.cyl((-6.75, 3.1, -2.7), (3.4, 3.1, -2.7), .05, "iron", "b0a898", sides=8)
    for x, r in ((-5.6, .9), (-.9, .7), (1.1, .9)):
        m.note("turns", move(x, 3.1, -2.7), kind="pulley", size=r, speed=2.6); [m.box((x, 2.1, -2.7 + e * r * .47), (.1, 1.95, .015), "canvas", "4a3a30") for e in (-1, 1)]; m.box((x, .55, -2.7), (.9, .9, .8), "iron", "5a6a62", bevel=.08, solid=True); m.note("turns", move(x + .02, 1.18, -2.7), kind="pulley", size=r * .9, speed=2.9); m.box((x + .34, 1.12, -2.7), (.3, .3, .5), "brass", BRONZE, bevel=.03)
    m.box((5.9, .5, .6), (.75, .8, 3.), "iron", "5a6a62", bevel=.08, solid=True); m.cyl((5.9, 1.1, -.6), (5.9, 1.1, .0), .3, "iron", "9a948a", sides=16); m.cyl((5.9, 1.1, -.05), (5.9, 1.1, 1.4), .07, "brass", BRASS, sides=10); m.box((5.9, 1.05, 1.65), (.3, .4, .4), "iron", "9a948a", bevel=.03) # A lathe.
    # Where Beatrice works: an engine on a stand, and her own bench under the window. Her places are in granvale.gd.
    with m.at(move(2.3, 0, -.25)):
        for e in (-1, 1): m.beam((e * .42, .06, -.5), (e * .3, .72, -.3), .08, look="plate", color=OXBLOOD); m.beam((e * .42, .06, .42), (e * .3, .72, .3), .08, look="plate", color=OXBLOOD); m.box((e * .42, .14, -.04), (.1, .09, 1.1), "plate", OXBLOOD, along="z")
        m.box((0, .7, 0), (.76, .07, .86), "plate", OXBLOOD, bevel=.015); loose(m, .72); m.solid((0, .65, 0), (1., 1.3, 1.)); m.prop("toolbox", (-.95, .1, .2), turn(y=70)); m.prop("bucket", (.85, .1, -.5))
    bench(m, (4.2, .1, 4.28), 2.6, turn(y=180), vise=False); m.lampshade((2.3, 3.45, .35), .24, power=1.7, reach=8, drop=.75); m.lampshade((4.2, 3.45, 3.7), .18, power=0, drop=.7)
    bench(m, (-6.25, .1, 1.6), 3.2, turn(y=90)); shelves(m, (.3, .1, -4.5), 1.6, goods=("can", "jar")); m.prop("drum", (-6.2, .1, -3.6), color="8a5a3a"); m.prop("crate", (-3.6, .1, 4.1), turn(y=12), "a08868"); [m.prop("gear", (-5.2 + i * .28, .6 + i * .05, 4.3), turn(y=60, z=12), size=1. + i * .5) for i in range(2)]
    for x in (.8, 3.4): # Upstairs: drawing tables, a bunk and models.
        with m.at(move(x, y, 3.3)): m.box((0, .95, 0), (1.5, .04, 1.), "wood", "a08866", turn(x=24), solid=True, along="x"); [m.beam((e * .6, 0, -.3 * k), (e * .6, .95, .3 * k), .05) for e in (-1, 1) for k in (-1, 1)]; m.box((.1, 1.012, .02), (1., .01, .7), "canvas", "7a98b0", turn(x=24)); m.prop("stool", (0, 0, -.9))
    m.prop("mattress", (-5.9, y, 2.8)); shelves(m, (-6.45, y, -2.2), 2.4, turn(y=90), 4, ("jar", "can", "jar")); m.box((3.2, y + .4, -.4), (2.4, .8, 1.2), "planks", "8a7054", solid=True, along="x"); [m.prop("gear", (2.6 + i * .5, y + .84, -.5 + (i % 2) * .3), turn(z=90), size=.7 - i * .1) for i in range(3)]; m.lampshade((2.2, y + 2.3, 1.6), .24, power=1.6, reach=8, drop=.65); m.lampshade((-5.8, h - .3, 2.2), .2, power=0, drop=.3)
    with m.at(s.frame(3)): boiler(m, (-2.3, 0, 2.0), 4., .95); boiler(m, (2.2, 0, 1.7), 2.8, .7); m.tube([(-2.3, 2.6, 1.2), (-2.3, 3.4, 1.2), (-2.3, 3.4, -.05)], .15, "brass", BRONZE, 9)
    scrap(m, s, 2, [(-1.6, 1.1, 1.3, 1.6), (1.7 - 3.4, 4.6, 1.2, 1.4)]); pipes(m, s, 1, 3.6, .2, 6.6); pipes(m, s, 2, -5.2, .2, 6.6, 2)

def bar():
    """Two rounded corners of old stone, a storey of boards on top that leans on them, and a cartwheel for a window."""
    m = Model("bar", 41); w, d, h, top = 12., 9., 3.4, 6.7; s = Shell(m, corners(w, d, ("r", 2.9), ("c", .6)), .32); y = h + .1
    holes = [H(0, 0, 1.5, 3., .1, "slant", "door", leaf=2.3, open=True, more=(.35,)), H(0, -2.15, 1.3, 1.6, 1.05, "arch", bars="grid"), H(0, 2.15, 1.3, 1.6, 1.05, "arch", bars="grid"), H(0, 0, 2.4, 2.4, 3.84, "disc", bars="sun"), H(0, -2.3, 1., 1., 4.7, "disc", bars="sun"), H(0, 2.3, 1., 1., 4.7, "disc", bars="sun")] + [H(q, a, 1.3, 1.6, yy, "arch", bars="grid") for q, a, yy in ((1, .1, 1.05), (1, 0.1, 4.5), (1, 3., 4.5), (3, -.1, 1.05), (3, -3., 1.05), (3, -.1, 4.5), (3, -3., 4.5), (2, 1.5, 4.5), (2, -2.5, 4.5))]
    s.wall(0, 3.7, "stone", "a89a8a", [q for q in holes if q["sill"] < 3], ("plaster", "b09a7c"), top=False); s.wall(3.7, top, "planks", "86705a", [q for q in holes if q["sill"] > 3], ("plaster", "a08c70"), top=False); plinth(s, -.6, .7, feet(holes)); floors(m, s)
    course(s, 3.6, .24, .16, "wood", "6a5442"); s.slab(top - .04, "corrugated", "8a8478", .2, under=("planks", "7a6450")); coping(s, top, .3, "planks", "86705a", cap=("wood", "6a5442")); c = V((.7, .7)); a, b = 2.3, 1.9; hole = [(c.x + x * a, c.y + z * b) for x, z in ((-1, -.55), (-.65, -1), (.65, -1), (1, -.55), (1, .55), (.65, 1), (-.65, 1), (-1, .55))]; stair = (-4.4, -4.17, -.1, -3.05)
    s.slab(y, "planks", "8a7058", .2, [stair], hole_loops=[hole], solid=False); q = [(-5.9, -4.4, -4.4, 4.4), (-4.4, -3.05, c.x - a, 4.4), (-.1, -4.4, 5.9, c.y - b), (c.x - a, -3.05, -.1, c.y - b), (c.x + a, c.y - b, 5.9, 4.4), (c.x - a, c.y + b, c.x + a, 4.4)]; [m.solid(((i + k) / 2, y - .1, (j + l) / 2), (k - i, .2, l - j)) for i, j, k, l in q]
    for i in range(8): p, r = V(hole[i]) - c, V(hole[(i + 1) % 8]) - c; p, r = p * 1.04 + c, r * 1.04 + c; e = (r - p).normalized() * .06; p, r = p + e, r - e; m.rail((p.x, y, p.y), (r.x, y, r.y), "brass", BRASS)
    m.stairs((-.4, .1, -3.6), (-1, 0), h, 1.05, 1.16, "6a4a34"); m.rail((-4.4, y, -3.0), (-.1, y, -3.0), "brass", BRASS); m.rail((-.05, y, -4.05), (-.05, y, -3.0), "brass", BRASS)
    for x, z in ((-1.85, -1.45), (3.15, -1.45), (-1.85, 2.85), (3.15, 2.85)): m.beam((x, .05, z), (x, h - .05, z), .2, color="6a5442"); [m.beam((x, h - .75, z), (x + e * .6, h - .12, z), .1, color="6a5442") for e in (-1, 1)]; m.solid((x, 1.7, z), (.28, 3.3, .28))
    with m.at(s.frame(0)): # A tin roof over the door, bulbs along its edge.
        m.box((0, 3.3, .95), (4.6, .05, 2.1), "corrugated", "7a4a3a", turn(x=9)); [m.beam((x, -.1, 1.8), (x, 3.12, 1.8), .1, color="7a6450", solid=True) for x in (-2.15, 2.15)]; [m.beam((x, 2.4, 0), (x, 3.12, 1.2), .07, color="7a6450") for x in (-2.15, 2.15)]
        for i in range(11): m.ball((-2.1 + i * .42, 3., 1.98), .045, "glass", WARM, 6, glow=1.)
        m.cable((-2.2, 3.1, 1.98), (2.2, 3.1, 1.98), .03, .012); m.lamp((0, 2.7, 1.6), WARM, 1.9, 9.); m.note("glows", move(0, 3., 1.8), color=WARM, size=3.4)
    s.posts(0, (-1.62, 1.62), 3.9, top - .05, .16, .12, "wood", "6a5442"); tank(m, (3.2, top - .04, -1.8), 1.15, 1.7, 1., "8a6a54")
    # The bar itself is round at both ends.
    with m.at(move(4., 0, -1.)):
        k = Shell(m, corners(.7, 4.8, ("r", .32), ("r", .32)), .05); k.wall(.08, 1.12, "planks", "7a5a42", inner=None, solid=False, top=False); k.band([(-.03, .08), (.05, .08), (.05, .26), (-.03, .28)], "brass", BRONZE); k.band([(-.03, .92), (.04, .93), (.04, .99), (-.03, 1.)], "brass", BRASS); slab(m, k.loop(.1), 1.19, "stone", BLACK, .08); m.solid((0, .64, 0), (.8, 1.1, 4.9))
        m.tube([(-.62, .32, -2.3), (-.62, .32, 2.3)], .03, "brass", BRASS, 7); [m.beam((-.62, .08, z), (-.62, .32, z), .03, look="brass", color=BRASS) for z in (-2.1, 0, 2.1)]
        for i in range(5): m.prop("stool", (-.95, .1, -1.9 + i * .95)); m.prop("mug" if i % 2 else "bottle", (-.1, 1.2, -1.8 + i * .9), color="a87a3a")
        for i in range(2): m.lathe((.12, 1.18, 1.2 + i * .45), (0, 1, 0), [(.1, 0), (.1, .3), (.04, .4)], "brass", BRASS, 10)
        for z in (-1.7, 0, 1.7): m.lampshade((-.2, h - .15, z), .17, AMBER, 1.5 if z == 0 else 0, 7, .75, "7a3a2a")
    shelves(m, (5.42, .6, -1.3), 4.4, turn(y=-90), 4, ("bottle", "bottle", "bottle", "jar"), 2.2); m.box((5.4, .36, -1.3), (.5, .56, 4.6), "wood", "5a3a2a", along="z")
    for x, z in ((-3.6, 1.9), (.6, .8), (-3.6, -.9), (1.9, 3.1)):
        m.prop("table", (x, .1, z)); [m.prop("chair", (x + math.cos(a) * .82, .1, z + math.sin(a) * .82), turn(y=-math.degrees(a) - 90 + m.rnd.uniform(-20, 20))) for a in ((.4, 2.5, 4.6) if x != 1.9 else (.4, 4.6))]; m.prop("mug", (x + .2, .87, z)); m.prop("bottle", (x - .1, .87, z + .15), color="6a8a5a"); m.prop("mug", (x - .2, .87, z - .1))
    m.box((-5.2, .75, -2.5), (.7, 1.3, 1.6), "wood", "5a3a2a", along="z", solid=True, bevel=.05); m.box((-4.8, .82, -2.5), (.4, .1, 1.5), "wood", "4a3024", along="z"); [m.box((-4.76, .88, -3.18 + i * .1), (.26, .04, .085), "canvas", "e0d8c4", vary=.02) for i in range(14)]; m.prop("stool", (-4.1, .1, -2.4), size=.75) # A piano.
    with m.at(move(-5.38, .1, .9) @ turn(y=90)): # A music machine with a round head.
        plate(m, arch(1., 1.7), -.2, .3, "wood", OXBLOOD, .05, back=True); plate(m, [(x, v + .8) for x, v in arch(.6, .62)], .25, .33, "glass", TEAL, glow=.9); plate(m, [(x, v + .3) for x, v in rect(.6, .25)], .25, .33, "glass", AMBER, glow=.8); m.solid((0, .85, 0), (1., 1.7, .6)); m.note("glows", move(0, 1.05, .6), color=TEAL, size=1.6); m.lamp((0, 1.1, .9), TEAL, .8, 4.)
    m.lampshade((.7, top - 1.5, .7), .34, WARM, 2.2, 10., 1.4, "5a5048")
    for x, z in ((4.4, -1.6), (4.4, 1.2)): m.prop("table", (x, y, z)); m.prop("chair", (x, y, z - .85)); m.prop("chair", (x, y, z + .85), turn(y=180)); m.prop("bottle", (x + .1, y + .77, z), color="a86a3a")
    m.prop("mattress", (-4.9, y, .6)); m.prop("mattress", (-3.6, y, .6)); m.sheet(lambda u, v: V((-5.5 + u * 3.2, y + .1 + v * 2.1, 1.9 + math.sin(u * 30) * .06)), 20, 4, "canvas", "7a4a3a", None, (4, 2)); m.lampshade((4.1, y + 2.5, 0), .2, power=1.2, reach=6, drop=.4)
    pipes(m, s, 3, -1.55, .2, 6.2); scrap(m, s, 2, [(3.6, 1.2, 1.5, 1.7), (-.2, 1.4, 1.7, 1.2)]); s.posts(2, (-4.4, 4.6), .7, top - .2)
    with m.at(s.frame(3)): m.prop("barrel", (.9, 0, .7)); m.prop("barrel", (.2, 0, .75)); m.prop("barrel", (.55, .9, .72))
    chimney(m, (-3.8, top - .1, -2.6), 2.6, .5, 1.3); shack(m, 3.2, 2.7, 2.1, move(-2.9, top - .04, 1.6) @ turn(y=-90), "planks", "8a7258"); gauges(m, s, 2, -2.3, 1.); mainpipe(m, s, 2, 3.95); scrap(m, s, 1, [(-2.4, 1., 1.3, 1.5)]); scrap(m, s, 3, [(1.4, 4.4, 1.4, 1.4)]); laundry(m, (-1.2, top + 1.7, 2.9), (4.6, top + 1.6, 2.2)); lean(m, s, 1, 2.6, 2.6, 1.9)

def store():
    """Six sides of flaking plaster, windows that turn the corner, and an old boiler on the roof where someone lives."""
    m = Model("store", 51); h = 3.4; s = Shell(m, [(-2.4, 3.5, "", 0), (2.4, 3.5, "", 0), (4., 1.9, "", 0), (4., -3.5, "c", .5), (-4., -3.5, "c", .5), (-4., 1.9, "", 0)], .28)
    holes = [H(0, -1.3, 1.2, 2.8, .1, "slant", "door", leaf=2.2, open=True, more=(.3,)), H(0, 1.05, 1.9, 1.7, .85, "slant", bars="grid"), H(1, 0, 1.3, 1.7, .85, "slant", bars="grid"), H(5, 0, 1.3, 1.7, .85, "slant", bars="grid"), H(3, -2.4, 1.1, 2.3, .1, "rect", "door"), H(4, .6, 1.2, 1.2, 1.5, "disc", bars="sun"), H(2, .9, 1.2, 1.2, 1.7, "disc", bars="sun")]
    s.wall(0, h, "plaster", "b8a07c", holes, top=False); plinth(s, -.6, .55, feet(holes)); course(s, 3.08, .12, .05, "wood", TIMBER); floors(m, s); s.slab(h - .04, "corrugated", "8a8478", .2, under=("planks", "8a7862")); coping(s, h, .4, "plaster", "b8a07c", solid=True)
    with m.at(move(-.9, 0, -.7)): # The pod.
        p = Shell(m, around(8, 1.9), .2); q = [H(i, 0, .8, 1.1, h + .95, "slant", "room", bars="grid", double=False) for i in (1, 7, 3)] + [H(0, 0, .85, 1.95, h, "rect", "shut", double=False)]; p.wall(h - .1, h + 2.5, "plate", GREEN, q, inner=None, top=False, solid=False); course(p, h + 2.2, .14, .06); p.band([(-.05, h + 2.48), (.18, h + 2.5), (.18, h + 2.6), (-.05, h + 2.62)], "iron", IRON); m.lathe((0, h + 2.55, 0), (0, 1, 0), [(2.2, 0), (2.2, .05), (.3, 1.05), (.2, 1.1)], "corrugated", "8a6a54", 8); m.solid((0, h + 1.2, 0), (3.6, 2.6, 3.6)); stovepipe(m, (1.1, h + 3.1, -.9), 1.5, .7)
    tank(m, (2.6, h - .04, -2.), .65, 1., .4, BRONZE); m.tarp((-2.2, h + 2.2, 1.), (.6, h + 2.2, 1.), (.7, h + 1.7, 2.9), (-2.3, h + 1.6, 2.9), .2, "a8553a", 1); [m.beam((x, h - .06, 2.9), (x, h + 1.7, 2.9), .05) for x in (-2.28, .68)]
    shelves(m, (0, .1, -3.), 3.0, rows=5, tall=2.5); shelves(m, (3.48, .1, -1.6), 3., turn(y=-90), 5, tall=2.2); shelves(m, (-3.48, .1, -1.6), 2.6, turn(y=90), 5, tall=2.5)
    with m.at(move(.8, 0, -1.2)): k = Shell(m, corners(3.2, .7, ("r", .3), ("c", .15)), .05); k.wall(.08, 1.06, "wood", "6a4a34", inner=None, solid=False, top=False); k.band([(-.03, .85), (.04, .86), (.04, .93), (-.03, .94)], "brass", BRASS); slab(m, k.loop(.09), 1.12, "stone", BLACK, .07); m.solid((0, .6, 0), (3.3, 1., .8)); m.box((1.1, 1.26, 0), (.4, .28, .36), "brass", BRASS, bevel=.05); m.lathe((-.5, 1.1, 0), (0, 1, 0), [(.12, 0), (.03, .1), (.02, .3), (.2, .36), (.21, .38)], "brass", BRASS, 12); [m.prop("jar", (-1.2 + i * .16, 1.12, .15), color=["a86a3a", "8a9a6a", "c8b48a"][i % 3], size=1.4) for i in range(3)]
    for i, (x, z) in enumerate(((.7, 2.5), (1.5, 2.6), (2.5, 1.9))): m.prop("sack", (x, .1, z), turn(y=i * 50))
    m.prop("barrel", (-2.8, .1, 1.7)); m.prop("crate", (2.6, .1, .8), turn(y=9), "a08868"); m.lampshade((.4, h - .25, .6), .22, power=1.7, reach=7, drop=.45); m.cable((-3.65, 2.9, 1.2), (3.65, 2.9, 1.2), .15)
    for i in range(12): m.lathe((-3. + i * .52, 2.3, 1.2), (0, 1, 0), [(.02, 0), (.09, .12), (.02, .42)], "canvas", m.rnd.choice(["8a8a4a", "a05a34", "6a5a3a"]), 6)
    with m.at(s.frame(0)): awning(m, .1, 2.3, 3., 1.7, .4, "a8553a"); m.lampshade((-1.3, 3.2, .5), .16, power=0, drop=.08); m.tube([(-1.3, 3.27, .5), (-1.3, 3.27, -.03)], .025, "brass", BRONZE, sides=5)
    with m.at(s.frame(1)): m.box((0, .5, .75), (1.7, .07, .8), "planks", "9a8468", turn(x=14), along="x"); [m.beam((x, -.05, .7), (x, .5, .7), .07) for x in (-.6, .6)]; m.solid((0, .3, .75), (1.7, .6, .8)); [m.prop(m.rnd.choice(["jar", "can", "sack"]), (-.6 + i * .3, .54, .65 + (i % 2) * .2), color=m.rnd.choice(["a86a3a", "8a9a6a", "b8a898"]), size=.8) for i in range(5)]
    scrap(m, s, 3, [(1.2, .9, 1.5, 1.4)]); bare(m, s, 2, [(-.3, 1.2, 2, 4)]); bare(m, s, 4, [(1.6, .8, 2, 3)]); lean(m, s, 4, -.9, 1.8, 1.5); pipes(m, s, 4, -2.2, .2, 3.); s.posts(2, (-1.2, 2.), .55, 3.)

def arms():
    """A little fortress of concrete and boiler plate, with cut corners and a terrace on the roof."""
    m = Model("arms", 61); w, d, h = 9., 6., 3.1; s = Shell(m, corners(w, d, ("c", 1.1), ("c", 1.1)))
    holes = [H(0, 1.6, 1.2, 2.5, .1, "slant", "door", leaf=2.5, open=True, more=(.2,)), H(0, -1.5, 2.6, 1.1, 1.2, "slant", bars="grid"), H(3, 0, 1., 1., 1.5, "disc", bars="sun"), H(2, 0, 1.8, .7, 2., "slant", bars="grid", more=(.2,))]
    s.wall(0, h, "concrete", "a89e90", holes, ("plate", "7a8278"), top=False); plinth(s, -.6, .7, feet(holes)); floors(m, s, look="plate", color="6a6660"); s.slab(h - .02, "planks", "8a7862", .22, under=("plate", "7a8278")); y = h; coping(s, h, .85, "concrete", "a89e90", solid=True, gaps=[(1, 1.2, 1.1)])
    [s.posts(q, a, .7, h - .1, .34, .12, "plate", GREEN) for q, a in ((0, (-3.05, .5, 2.7)), (3, (-1.1, 1.1)), (1, (-1., .3)), (2, (-2.2, 2.2)))]
    with m.at(s.frame(0)): m.lampshade((1.6, 2.9, .5), .15, RED, 1.1, 6, .08); m.tube([(1.6, 2.97, .5), (1.6, 2.97, -.03)], .025, "brass", BRONZE, sides=5); m.box((-1.5, .5, .42), (2.6, .8, .5), "plate", "6a5a4a", solid=True, bevel=.04)
    m.stairs((w / 2 + .85, 0, 3.4), (0, -1), y, 1.05, 1.3, look="plate", color="7a7268"); slab(m, [(w / 2 - .02, -.62), (w / 2 + 1.45, -.62), (w / 2 + 1.45, -2.), (w / 2 + 1.05, -2.4), (w / 2 - .02, -2.4)], y - .01, "plate", "7a7268", .14); m.solid((w / 2 + .7, y - .08, -1.5), (1.5, .14, 1.8)); [m.beam((w / 2 + 1.25, -.1, z), (w / 2 + 1.25, y - .1, z), .1, look="iron", solid=True) for z in (-1.8, -.8)]
    m.rail((w / 2 + 1.4, y, -2.), (w / 2 + 1.4, y, -.65), "brass", BRONZE); m.rail((w / 2 + .3, y, -2.35), (w / 2 + 1.05, y, -2.35), "brass", BRONZE)
    m.tarp((-3.3, y + 2.7, -2.4), (1.2, y + 2.5, -2.4), (1., y + 2.1, 2.3), (-3.3, y + 2.3, 2.4), .4, "8a5a48", 3); [m.beam((x, y - .05, z), (x * 1.02, y + t, z), .08) for x, z, t in ((-3.3, -2.4, 2.75), (1.2, -2.4, 2.55), (1., 2.3, 2.15), (-3.3, 2.4, 2.35))]
    bare(m, s, 2, [(-1.4, .9, 2, 4)]); scrap(m, s, 2, [(3. - 1.6, .9, 1., 1.2)]); laundry(m, (1.2, y + 2.3, -2.2), (3.2, y + 1.8, -2.2))
    m.prop("table", (-1.8, y, .3)); m.prop("chair", (-2.7, y, .3), turn(y=90)); m.prop("chair", (-.9, y, .5), turn(y=-90)); m.prop("bottle", (-1.7, y + .77, .3), color="6a8a5a"); m.prop("crate", (2.6, y, 1.8), turn(y=20), "8a7a5a"); m.prop("drum", (2.8, y, -2.1), color="4a6a72"); m.lampshade((-1.3, y + 2.0, 0), .16, power=1.1, reach=6, drop=.15)
    m.box((-.4, .58, -.6), (4.6, .98, .6), "plate", GREEN, solid=True, bevel=.03); m.box((-.4, 1.11, -.6), (4.8, .07, .78), "planks", "7a5a42", bevel=.015); [m.cyl((-2.6 + i * .3, 1.12, -.35), (-2.6 + i * .3, 2.7, -.35), .012, "brass", BRASS, sides=5) for i in range(9)]; m.box((-1.4, 2.7, -.35), (2.6, .05, .05), "brass", BRASS); m.box((-2.2, 1.55, -2.67), (1.9, 1.8, .06), "planks", "6a5442", along="x")
    m.box((2.2, 1.55, -2.67), (1.9, 1.8, .06), "planks", "6a5442", along="x")
    for i in range(4):
        for x in (-2.95 + i * .5, 1.45 + i * .5): m.beam((x, .85, -2.6), (x + .04, 1.45, -2.61), .1, .05, "wood", "7a4a30"); m.cyl((x + .04, 1.4, -2.6), (x + .06, 2.15, -2.6), .02, "iron", sides=6); m.box((x + .04, 1.4, -2.58), (.07, .24, .08), "brass", BRONZE)
    shelves(m, (3.9, .1, .1), 2.6, turn(y=-90), 4, ("can", "toolbox", "can"), 2.1); m.prop("crate", (-3.4, .1, 1.3), turn(y=8), "6a7a5a"); m.prop("crate", (-3.4, .9, 1.3), turn(y=-12), "6a7a5a", .7); [m.cyl((-1.2 + i * .22, .08, 2.45), (-1.2 + i * .22, .85, 2.45), .08, "brass", BRASS, .03, 10) for i in range(4)]; m.lampshade((-.4, h - .25, .7), .2, power=2.3, reach=7, drop=.35)

def stall():
    """A round food stand under a tin roof."""
    m = Model("stall", 71); k = [(math.cos(a) * 1.9, math.sin(a) * 1.9) for a in [math.radians(200 - i * 11) for i in range(21)]]; out = [(x, z) for x, z in k]; inn = [(x * .72, z * .72) for x, z in k]
    ringed = out + inn[::-1]; slab(m, ringed, 1.0, "planks", "8a7258", 1.1); top = [(x * 1.07, z * 1.07) for x, z in k] + [(x * .68, z * .68) for x, z in k[::-1]]; slab(m, top, 1.1, "wood", "6a5442", .07)
    for i in range(20): a = math.radians(200 - (i + .5) * 11); m.solid((math.cos(a) * 1.65, .5, math.sin(a) * 1.65), (.5, 1.1, .4), M.Rotation(-a, 4, "Y"))
    m.lathe((0, 2.3, 0), (0, 1, 0), [(2.45, -.02), (2.45, .08), (.3, 1.0), (.2, 1.02)], "corrugated", "8a6a54", 12, False); m.lathe((0, 2.25, 0), (0, 1, 0), [(.3, .92), (2.4, 0)], "planks", "7a6450", 12, False)
    for a in (205, 335, 270, 90): c, z = math.cos(math.radians(a)) * 1.95, math.sin(math.radians(a)) * 1.95; m.cyl((c * (1.08 if a == 90 else 1), -.1, z * (1.12 if a == 90 else 1)), (c * (1.08 if a == 90 else 1), 2.5, z * (1.12 if a == 90 else 1)), .06, "brass", BRASS, sides=8)
    m.lathe((0, -.05, -.6), (0, 1, 0), [(.6, 0), (.6, .9), (.68, .94), (.68, 1.02), (.4, 1.06)], "stone", BLACK, 12); m.solid((0, .5, -.6), (1.1, 1.1, 1.1)); m.lathe((0, 1., -.6), (0, 1, 0), [(.3, 0), (.36, .4), (.38, .42), (.3, .38), (.001, .37)], "iron", "8a8076", 14); m.note("smoke", move(0, 1.5, -.6), size=.4); m.tube([(0, 1.0, -1.1), (0, 3.6, -1.1)], .1, "rust", sides=8); m.note("glows", move(0, .5, .2), color=AMBER, size=1.4)
    for i in range(5): a = math.radians(30 + i * 30); m.prop("stool", (math.cos(a) * 2.45, 0, math.sin(a) * 2.45)); m.prop("mug", (math.cos(a) * 1.65, 1.11, math.sin(a) * 1.65))
    m.lampshade((0, 2.45, .7), .18, power=1.7, reach=8, drop=.3)
for make in (garage, workshop, bar, store, arms, stall):
    if not ONLY or make.__name__ in ONLY: make()
export("shops", SAVE)
