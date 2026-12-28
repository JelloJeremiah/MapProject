"""Granvale itself: shops with real rooms, homes piled up over the years, and the railway bridge over the street.
Run: blender -b --factory-startup -P town.py -- shops|homes|bridge [picture.jpg]     Fronts face +Z."""
import sys, os; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from kit import *
ARGS = sys.argv[sys.argv.index("--") + 1:]
def door(at, wide=1.1, tall=2.2, **k): return dict(at=at, wide=wide, tall=tall, kind="door", **k)
def win(at, wide=1.1, tall=1.2, sill=1., kind="clear", **k): return dict(at=at, wide=wide, tall=tall, sill=sill, kind=kind, **k)
def gap(at, wide, tall, sill=0.): return dict(at=at, wide=wide, tall=tall, kind="gap", sill=sill)
def shell(m, w, d, tall, looks, holes, y=0., inner=("plaster", "a89c8c"), **k):
    """Four walls. looks: one (look, color), or one for each side."""
    for q in "FBLR":
        look, c = looks[q] if isinstance(looks, dict) else looks
        with m.at(m.side(q, w, d, y)): m.wall(w if q in "FB" else d - .02, tall, look, c, holes.get(q, []), inner, **k)
def patch(m, w, y0, y1, n, z=.03): # Sheets nailed over the holes of earlier years.
    for _ in range(n): m.box((m.rnd.uniform(-w / 2 + .6, w / 2 - .6), m.rnd.uniform(y0, y1), z), (m.rnd.uniform(.6, 1.7), m.rnd.uniform(.5, 1.4), .035), m.rnd.choice(["corrugated", "plate", "planks", "rust", "corrugated"]), m.rnd.choice(["7f8c86", "a5785a", "8a7a62", "9a9484", "6a7a80"]), turn(z=m.rnd.uniform(-7, 7)))
def shelves(m, c, wide, t=M(), rows=4, goods=("jar", "can", "bottle"), tall=2.):
    with m.at(move(*c) @ t):
        for e in (-1, 1): m.box((e * wide / 2, tall / 2, 0), (.05, tall, .34), "wood", "7a6048", along="y")
        for i in range(rows):
            y = .25 + i * (tall - .3) / (rows - 1); m.box((0, y, 0), (wide, .035, .34), "wood", "8a6e54"); x = -wide / 2 + .15
            while x < wide / 2 - .1:
                if m.rnd.random() < .82: m.prop(m.rnd.choice(goods), (x, y + .02, m.rnd.uniform(-.06, .08)), turn(y=m.rnd.uniform(0, 360)), m.rnd.choice(["8a9a6a", "a86a3a", "6a8a9a", "c8b48a", "9a4a34", "b8a898"]), m.rnd.uniform(.85, 1.25))
                x += m.rnd.uniform(.13, .24)
        m.solid((0, tall / 2, 0), (wide, tall, .36))
def bench(m, c, wide, t=M(), tools=True):
    with m.at(move(*c) @ t):
        m.box((0, .88, 0), (wide, .09, .75), "planks", "9a7a58", along="x"); m.box((0, .3, 0), (wide - .2, .04, .6), "planks", "7a6450"); m.solid((0, .45, 0), (wide, .92, .75))
        for x in (-1, 1):
            for z in (-1, 1): m.box((x * (wide / 2 - .08), .43, z * .3), (.1, .86, .1), "wood", "7a6450")
        if tools:
            m.box((-wide / 2 + .35, 1., .18), (.16, .16, .3), "iron", "6a7a74", bevel=.03); m.cyl((-wide / 2 + .22, 1., .36), (-wide / 2 + .48, 1., .36), .015, "iron", sides=5); m.prop("toolbox", (.2, .93, -.05), turn(y=15)); m.prop("can", (wide / 2 - .3, .93, .1)); m.prop("gear", (wide / 2 - .75, .97, .0), turn(z=90), size=.4)
            m.box((0, 1.75, -.34), (wide, .95, .03), "planks", "8a7258")
            for i in range(int(wide * 3)): x = -wide / 2 + .2 + i * .32; l = m.rnd.uniform(.2, .5); m.beam((x, 2.1, -.31), (x + m.rnd.uniform(-.03, .03), 2.1 - l, -.31), .035, .015, "iron", "b0a898"); m.box((x, 2.1, -.3), (.1, .06, .02), "iron", m.rnd.choice(["a33f2a", "b0a898", "4a5a62"]))
def awning(m, x0, x1, y, out=1.8, drop=.5, color="b98a68", z=0.):
    m.tarp((x0, y, z + .05), (x1, y, z + .05), (x1 - .1, y - drop, z + out), (x0 + .1, y - drop - .1, z + out), .22, color, 2)
    for x in (x0 + .1, x1 - .1): m.beam((x, 0, z + out + .05), (x + .06, y - drop + .12, z + out), .075, color="7a5c40")
def stovepipe(m, c, h, smoke=.8):
    c = V(c); m.tube([c, c + V((0, h, 0))], .12, "rust", "9a8a7a", 9, flange=1.1); m.lathe(c + V((0, h, 0)), (0, 1, 0), [(.24, .06), (.03, .24)], "rust", sides=9); m.note("smoke", move(*(c + V((0, h + .3, 0)))), size=smoke)
def tank(m, c, r=.9, h=1.6, legs=.7, color="7a8a80"):
    c = V(c); [m.beam(c + V((x * r * .65, 0, z * r * .65)), c + V((x * r * .6, legs, z * r * .6)), .09, look="iron") for x in (-1, 1) for z in (-1, 1)]; m.cyl(c + V((0, legs, 0)), c + V((0, legs + h, 0)), r, "corrugated", color, sides=18); m.lathe(c + V((0, legs + h, 0)), (0, 1, 0), [(r * 1.06, 0), (.12, r * .4), (.12, r * .5), (.001, r * .5)], "rust", sides=18); m.tube([c + V((r * .5, legs, 0)), c + V((r * .5, -.8, 0))], .05, "iron", sides=6)
def boiler(m, c, long=3.6, r=.85, t=M()):
    """An old locomotive boiler, put to work heating something else."""
    with m.at(move(*c) @ t):
        m.lathe((0, r + .35, -long / 2), (0, 0, 1), [(.2, -.12), (r * .8, -.06), (r, .1), (r, long * .33), (r * 1.04, long * .34), (r * 1.04, long * .37), (r, long * .38), (r, long * .8), (r * 1.05, long * .81), (r * 1.05, long), (r * .8, long + .1), (.2, long + .14)], "plate", "5f5a56", 22)
        for i in range(18): a = i * TAU / 18; m.cyl((math.cos(a) * r * .92, r + .35 + math.sin(a) * r * .92, long / 2), (math.cos(a) * r * .92, r + .35 + math.sin(a) * r * .92, long / 2 + .1), .03, "iron", sides=5)
        for z in (-long * .3, long * .3): m.box((0, .25, z), (r * 1.7, .5, .3), "brick")
        m.lathe((0, r * 2 + .3, -long * .2), (0, 1, 0), [(.3, 0), (.25, .1), (.25, .5), (.12, .62), (.001, .64)], "iron", "a8823e", 12); m.cyl((0, r + .35, long / 2 + .1), (0, r + .35, long / 2 + .2), r * .42, "iron", sides=14); m.box((0, r + .3, long / 2 + .2), (r * .5, r * .22, .03), "glass", AMBER, glow=1.); m.note("glows", move(0, r + .3, long / 2 + .5), color=AMBER, size=1.5)
        m.tube([(0, r * 2 + .3, long * .3), (0, 4.6, long * .3)], .2, "rust", sides=10, flange=1.2); m.lathe((0, 4.6, long * .3), (0, 1, 0), [(.36, .06), (.05, .34)], "rust", sides=10); m.note("smoke", move(0, 5., long * .3), size=1.1); m.solid((0, r + .3, 0), (r * 2, r * 2 + .6, long + .2))
        m.tube([(-r, r + .4, 0), (-r - .35, r + .4, 0), (-r - .35, .1, 0)], .07, "iron", sides=7); m.lathe((-r - .35, r - .1, 0), (-1, 0, 0), [(.16, .1), (.18, .12), (.16, .14)], "plate", "a33f2a", 12, False)

def garage():
    m = Model("garage", 21); w, d, h = 16., 12., 4.6; brick, tin = ("brick", PLAIN), ("corrugated", "8f8a80")
    shell(m, w, d, h, dict(F=brick, L=brick, R=("concrete", "b0a898"), B=tin), dict(F=[gap(-2.6, 5.4, 3.7), door(5.9), win(3.3, 2.2, 1.6)], L=[win(-3, 1.8, 1.4, 1.4), win(1.5, 1.8, 1.4, 1.4)], R=[win(2.2, 1.8, 1.4, 1.4), door(-3.6)]), inner=("brick", "9a948c"))
    m.floor(-w / 2, -d / 2, w / 2, d / 2, .1, look="concrete", color="8a847a", thick=.3)
    for i in range(3): # A saw-tooth roof, with sooty glass on its steep sides.
        t = w / 3; x0 = -w / 2 + i * t; rise = 2.; l = math.hypot(t, rise); a = math.degrees(math.atan2(rise, t)); m.box((x0 + t / 2, h + rise / 2 + .05, 0), (l + .15, .09, d + .7), "corrugated", ["7f8a84", "9a8270", "8a8a86"][i], turn(z=a) @ turn(), solid=True, vary=.04, along="x")
        for q, e in ((d / 2, 1), (-d / 2, -1)): pts = [V((x0, h, q)), V((x0 + t, h, q)), V((x0 + t, h + rise, q))]; f = (0, 1, 2); u = [(p.x * .5, p.y * .5) for p in pts]; m.put(pts, [f if e > 0 else f[::-1]], [u if e > 0 else u[::-1]], "corrugated", "8a7a6a"); m.put([p - V((0, 0, .05 * e)) for p in pts], [f[::-1] if e > 0 else f], [u[::-1] if e > 0 else u], "corrugated", "6a6058")
        with m.at(move(x0 + t - .04, h, 0) @ turn(y=90)):
            for k in range(6): m.note("windows", move(-d / 2 + 1 + k * 2, rise / 2, 0), size=[1.84, rise - .3], clear=True); m.box((-d / 2 + k * 2, rise / 2, 0), (.12, rise, .1), "iron")
            m.box((d / 2, rise / 2, 0), (.12, rise, .1), "iron"); m.box((0, .05, 0), (d, .16, .14), "iron"); m.box((0, rise - .05, 0), (d, .16, .14), "iron"); m.solid((0, rise / 2, 0), (d, rise, .1))
        if i: m.box((x0, h - .15, 0), (.18, .34, d - .3), "iron", "6a625a"); [m.beam((x0, h - .3, z), (x0, .1, z), .16, look="iron", color="6a625a", solid=True) for z in (-3.,)]
    with m.at(m.side("F", w, d)): # The rolled-up door, and patches of three different years.
        m.cyl((-5.4, 3.95, .12), (.2, 3.95, .12), .3, "corrugated", "8a9088", sides=14); m.box((-2.6, 3.5, .05), (5.3, .5, .05), "corrugated", "8a9088"); patch(m, 6, 3.2, 4.2, 2); awning(m, 2., 7.4, 2.95, 2.1, .4, "7f9a92")
        for x in (-5.6, .4): m.box((x, .5, .25), (.22, 1., .22), "concrete", "b89a3a", solid=True)
        m.lampshade((-2.6, 4.35, .8), .28, power=2.2, reach=11, drop=.2); m.tube([(-2.6, 4.55, .8), (-2.6, 4.55, 0)], .025, "iron", sides=5)
    # The lift, with someone's car on it.
    for x in (-4.1, -1.3): m.box((x, 1.3, .2), (.24, 2.4, .3), "plate", "a8842e", solid=True); m.box((x + (.45 if x < -2.7 else -.45), 1.28, .9), (.9, .1, .14), "iron"); m.box((x + (.45 if x < -2.7 else -.45), 1.28, -.6), (.9, .1, .14), "iron")
    m.note("puts", move(-2.7, 1.02, .2), kind="sedan"); m.box((-2.7, 2.48, .2), (3., .14, .2), "plate", "a8842e")
    # An engine hanging from a chain hoist on a beam across the hall.
    m.box((2.7, 4.2, 0), (.2, .28, d - .5), "iron", "8a5a3a"); m.box((2.7, 3.92, 1.2), (.3, .3, .5), "plate", "a8842e"); m.note("puts", move(2.7, 1.35, 1.2), kind="engine_loose"); [m.cable((2.7, 3.8, 1.2), (2.7 + x, 2.0, 1.2), 0, .02, 1, "8a8478") for x in (-.25, .25)]
    bench(m, (-3.6, .1, -5.35), 5.); bench(m, (-7.3, .1, -.5), 3.4, turn(y=90)); shelves(m, (7.45, .1, .7), 2.2, turn(y=-90), 4, ("can", "toolbox", "jar", "can"), 2.2)
    for x, z, n in ((-7.1, 4.6, 5), (-6.2, 5., 3), (1.2, -5.2, 4)):
        for i in range(n): m.prop("tire", (x + m.rnd.uniform(-.05, .05), .1 + i * .22, z + m.rnd.uniform(-.05, .05)), color=PLAIN)
        m.solid((x, .1 + n * .11, z), (.7, n * .22, .7))
    for p, c in (((-7.4, .1, 2.6), "a33f2a"), ((-7.4, .1, 3.1), "4a6a72")): m.prop("gas_bottle", p, color=c)
    m.prop("drum", (.4, .1, -5.4), color="6a7a72"); m.prop("jack", (.6, .1, 2.6), turn(y=60)); m.prop("bucket", (-4.8, .1, 3.2)); m.prop("toolbox", (-.6, .1, 1.8), turn(y=-20)); m.prop("scrap_small", (4.2, .1, 3.7), size=.8)
    for c in ((-2.4, .108, .4), (3., .108, 1.4), (4.6, .108, -1.)): m.lathe(c, (0, 1, 0), [(.9 + m.rnd.random() * .5, 0), (.001, .002)], "iron", "1c1a18", 14, False)
    # The office, up a steep stair.
    y = 2.75; m.floor(3.2, -d / 2 + .24, w / 2 - .24, -2.6, y, thick=.18); m.floor(5.62, -2.62, w / 2 - .24, -1.55, y, thick=.18); m.rail((5.7, y, -1.55), (7.7, y, -1.55)); m.beam((7.6, .1, -1.65), (7.6, y - .15, -1.65), .14, solid=True); m.rail((3.2, y, -2.65), (5.6, y, -2.65)); m.stairs((3.4 - .9 + .1, .1, -2.15), (1, 0), y - .1, .95, 1.15); m.rail((3.2, y, -5.7), (3.2, y, -2.65)); [m.beam((x, .1, -2.7), (x, y - .15, -2.7), .14, solid=True) for x in (3.3, 7.6)]
    m.box((6.6, y + .74, -5.2), (1.7, .06, .8), "planks", "8a6a4a", solid=True); m.box((6., y + .36, -5.2), (.5, .72, .7), "plate", "6a7a74"); m.box((7.3, y + .36, -5.2), (.1, .72, .7), "wood"); m.prop("chair", (6.6, y, -4.4), turn(y=180)); m.prop("mug", (6.9, y + .77, -5.)); m.box((6.3, y + .82, -5.25), (.5, .1, .35), "canvas", "d0c4a8"); m.prop("mattress", (4.1, y, -4.7)); m.lampshade((6.2, 4.6, -4.4), .18, power=1.1, reach=6, drop=.8)
    m.lampshade((-2.7, 4.3, -2.6), .26, power=1.7, reach=9, drop=.5); m.lampshade((4.8, 3.9, 2.6), .22, "ffd8a0", 0, drop=1.)
    # Outside: vents, pipes, and a tank on the roof.
    with m.at(m.side("L", w, d)): m.tube([(-4.8, .3, .25), (-4.8, 3.9, .25), (4.6, 3.9, .25), (4.6, 5.4, .25)], .13, "rust", sides=9, flange=1.6); patch(m, 10, .8, 3.4, 4)
    with m.at(m.side("R", w, d)): patch(m, 10, .8, 3.6, 5); m.box((.2, 3.2, .35), (.9, .8, .6), "plate", "9a9484", bevel=.03); m.note("turns", move(.2, 3.2, .68) @ turn(y=90), kind="fan", size=1., speed=3.)
    tank(m, (-6.4, 5.2, -3.6), .9, 1.5, 1.4, "8a6a52"); stovepipe(m, (6.9, 5.7, -4.6), 2.6)
    e = Model("engine_loose", 22, False); e.vary = .2; import importlib
    e.box((0, .25, 0), (.5, .42, .95), "iron", "8a8480", bevel=.05); e.box((0, 0, 0), (.42, .16, .8), "iron", "4a4644", bevel=.04); e.cyl((0, .55, .05), (0, .7, .05), .2, "iron", "b0a898", sides=14)
    for k in (-1, 1):
        with e.at(move(k * .3, .5, 0) @ turn(z=-k * 40)): e.box((0, 0, 0), (.3, .3, .92), "iron", "9a948a", bevel=.04); e.box((0, .19, 0), (.24, .1, .88), "plate", "4a6a72", bevel=.04)
        for i in range(4): e.tube([(k * .42, .42, i * .22 - .33), (k * .62, .34, i * .22 - .33), (k * .64, .05, -.4)], .045, "rust", sides=6)
    for r, y in ((.17, .1), (.12, .42)): e.cyl((0, y, .5), (0, y, .58), r, "iron", sides=12)

def workshop():
    m = Model("workshop", 31); w, d, h, h2 = 14., 10., 3.7, 3.; brick = ("brick", "b0a49c")
    shell(m, w, d, h, brick, dict(F=[gap(-1., 2.6, 2.7), win(-4.6, 2.4, 1.7, 1.), win(3.6, 2.4, 1.7, 1.)], B=[win(-3, 1.6, 1.4), door(4.6)], L=[win(0, 1.6, 1.4)], R=[win(2.4, 1.6, 1.4)]), inner=("brick", "a49a90"))
    with m.at(move(.15, h, .1) @ turn(y=.8)): # The upper floor went on later, a little crooked.
        shell(m, w + .5, d + .3, h2, dict(F=("planks", "9a8874"), L=("corrugated", "8a8276"), R=("planks", "8a7a6a"), B=("corrugated", "7a8078")), dict(F=[win(-4.8, 1.7, 1.4), win(-1.6, 1.7, 1.4), win(1.6, 1.7, 1.4), win(4.8, 1.7, 1.4)], B=[win(-2, 1.4, 1.2)], R=[win(1, 1.4, 1.2)]), inner=("planks", "a08c74"))
        with m.at(m.side("F", w + .5, d + .3)): patch(m, 13, .3, .7, 3); m.box((0, -.05, .05), (w + .6, .3, .2), "wood", "5f4a3a")
        m.roof(-w / 2 - .25, -d / 2 - .15, w / 2 + .25, d / 2 + .15, h2, 2.1, "corrugated", "8a7a6c", ends=("planks", "8a7862"), patches=5)
    m.floor(-w / 2, -d / 2, w / 2, d / 2, .1, look="concrete", color="7a746c", thick=.3); hole = (1.92, -4.75, 6.5, -3.55); m.floor(-w / 2 - .1, -d / 2 - .1, w / 2 + .3, d / 2 + .2, h + .1, [hole, (-4.6, -1.6, -1.2, 1.8)], color="8f7c66"); m.stairs((6.3, .1, -4.15), (-1, 0), h, 1.05, 1.18); m.rail((1.92, h + .1, -3.55), (6.5, h + .1, -3.55)); m.rail((6.5, h + .1, -4.7), (6.5, h + .1, -3.55))
    for a, b in (((-4.6, -1.6), (-1.2, -1.6)), ((-1.2, -1.6), (-1.2, 1.8)), ((-1.2, 1.8), (-4.6, 1.8)), ((-4.6, 1.8), (-4.6, -1.6))): m.rail((a[0], h + .1, a[1]), (b[0], h + .1, b[1]))
    for x in (-4.8, -1., 3.4): m.box((x, h - .22, 0), (.2, .26, d - .4), "wood", "6a5240")
    for x in (-4.8, 3.4): m.beam((x, .1, 1.9), (x, h - .3, 1.9), .18, solid=True)
    # Their great work: a turbine standing up through both floors.
    m.lathe((-2.9, .1, .1), (0, 1, 0), [(1.25, 0), (1.25, .35), (.95, .45), (.95, 1.5), (1.15, 1.6), (1.15, 1.85), (.8, 2.), (.72, 3.6), (.95, 3.8), (.95, 4.2), (.5, 4.7), (.34, 5.2), (.4, 5.3), (.001, 5.35)], "plate", "7a7a6a", 24); m.solid((-2.9, 2.3, .1), (1.9, 4.6, 1.9)); m.lathe((-2.9, 2.35, .1), (0, 1, 0), [(.79, 0), (.8, .5)], "glass", TEAL, 20, False, glow=.8)
    for i in range(8): a = i * TAU / 8; m.beam((-2.9 + math.cos(a) * .86, 2.2, .1 + math.sin(a) * .86), (-2.9 + math.cos(a) * .86, 3., .1 + math.sin(a) * .86), .08, look="iron", color="a8823e"); m.tube([(-2.9 + math.cos(a) * .95, 1., .1 + math.sin(a) * .95), (-2.9 + math.cos(a) * 1.3, 1.2, .1 + math.sin(a) * 1.3), (-2.9 + math.cos(a) * 1.3, .2, .1 + math.sin(a) * 1.3)], .06, "iron", "a8823e", 7)
    m.lamp((-2.9, 2.6, 1.5), TEAL, 1.4, 7.); m.note("glows", move(-2.9, 2.6, 1.1), color=TEAL, size=2.6); m.tube([(-2.9, .6, -1.), (-2.9, .6, -4.2), (-2.9, 3.3, -4.2), (-6.4, 3.3, -4.2)], .16, "iron", "9a7a4a", 9, flange=1.4)
    # A shaft under the ceiling drives the machines with belts.
    m.cyl((-6.7, 3.1, -2.7), (6.6, 3.1, -2.7), .05, "iron", "b0a898", sides=8)
    for x, r in ((-5.6, .9), (.6, .7), (2.4, 1.), (5.6, .8)):
        m.note("turns", move(x, 3.1, -2.7), kind="pulley", size=r, speed=2.6); lx = 1. if abs(x) < 7 else 1; [m.box((x, 2.1, -2.7 + e * r * .47), (.1, 1.95, .015), "canvas", "4a3a30") for e in (-1, 1)]; m.box((x, .55, -2.7), (.9, .9, .8), "iron", "5a6a62", bevel=.05, solid=True); m.note("turns", move(x + .02, 1.18, -2.7), kind="pulley", size=r * .9, speed=2.9); m.box((x + .34, 1.1, -2.7), (.3, .3, .5), "iron", "8a8478", bevel=.03)
    m.box((5.4, .5, .4), (.8, .8, 3.), "iron", "5a6a62", bevel=.05, solid=True); m.cyl((5.4, 1.1, -.8), (5.4, 1.1, -.2), .3, "iron", "9a948a", sides=16); m.cyl((5.4, 1.1, -.2), (5.4, 1.1, 1.2), .07, "iron", "d0c8b8", sides=10); m.box((5.4, 1.05, 1.45), (.3, .4, .4), "iron", "9a948a", bevel=.03) # A lathe.
    m.box((3.3, .25, 4.), (.6, .3, .5), "iron", bevel=.04); m.beam((3.3, .3, 3.85), (3.3, 2., 3.85), .14, look="iron"); m.box((3.3, 1.95, 4.05), (.36, .4, .7), "iron", "7a4a34", bevel=.04); m.cyl((3.3, 1.75, 4.25), (3.3, 1.2, 4.25), .03, "iron", sides=6) # A drill.
    bench(m, (-6.4, .1, 2.6), 3.6, turn(y=90)); bench(m, (-3.4, .1, 4.4), 2.6, turn(y=180), False); shelves(m, (.6, .1, -4.6), 1.6, goods=("can", "jar")); m.prop("drum", (-6.4, .1, -4.4), color="8a5a3a"); m.prop("crate", (1.6, .1, 4.3), turn(y=12), "a08868"); [m.prop("gear", (4.5 + i * .3, .6 + i * .05, 4.6), turn(y=60, z=12), size=1. + i * .5) for i in range(3)]
    # Upstairs: drawing tables, models hung from the rafters, a bunk.
    y = h + .1
    for x in (.8, 3.4):
        with m.at(move(x, y, 3.6)): m.box((0, .95, 0), (1.5, .04, 1.), "wood", "a08866", turn(x=24), solid=True); [m.beam((e * .6, 0, -.3 * k), (e * .6, .95, .3 * k), .05) for e in (-1, 1) for k in (-1, 1)]; m.box((.1, 1., .02), (1., .01, .7), "canvas", "7a98b0", turn(x=24)); m.prop("stool", (0, 0, -.9))
    m.prop("mattress", (-6., y, 3.6)); shelves(m, (-6.85, y, -2.4), 2.6, turn(y=90), 4, ("jar", "can", "jar")); m.box((2.6, y + .4, .2), (2.4, .8, 1.2), "planks", "8a7054", solid=True); [m.prop("gear", (2. + i * .5, y + .84, .1 + (i % 2) * .3), turn(z=90), size=.7 - i * .1) for i in range(3)]
    m.lampshade((2.3, h - .3, 1.6), .24, power=1.6, reach=8, drop=.3); m.lampshade((2., y + 2.6, 2.6), .22, power=1.5, reach=8, drop=.7); m.lampshade((-5.8, h - .3, 2.6), .2, power=0, drop=.3)
    with m.at(m.side("F", w, d)): m.lampshade((-1., 3.35, .7), .24, power=1.5, reach=8, drop=.2); awning(m, 2., 5.4, 3., 1.7, .35, "8a5a42"); m.tube([(6.7, .1, .25), (6.7, 3.3, .25), (7.4, 3.3, .25)], .1, "rust", sides=8, flange=1.3)
    with m.at(m.side("L", w, d)): boiler(m, (-2.2, 0, 1.9), 4., .95); boiler(m, (2.3, 0, 1.6), 2.8, .7); m.tube([(-2.2, 2.6, 1.2), (-2.2, 3.4, 1.2), (-2.2, 3.4, 0)], .15, "iron", "9a7a4a", 9); patch(m, 8, 1, 3.2, 3)
    m.box((5.2, h + h2 + 1.4, -1.6), (1.1, 4.2, 1.1), "brick", solid=True); m.box((5.2, h + h2 + 3.5, -1.6), (1.35, .3, 1.35), "concrete"); m.note("smoke", move(5.2, h + h2 + 3.9, -1.6), size=1.5)

def bar():
    m = Model("bar", 41); w, d, h, h2 = 11., 9., 3.4, 3.; stone = ("stone", PLAIN)
    shell(m, w, d, h, stone, dict(F=[door(0, 1.3, 2.5, open=True), win(-3.4, 1.7, 1.3), win(3.4, 1.7, 1.3)], L=[win(2, 1.2, 1.2), win(-2, 1.2, 1.2)], R=[win(2.2, 1.2, 1.2), door(-3.2)], B=[]), inner=("plaster", "b09a7c"), thick=.34)
    shell(m, w, d, h2, dict(F=stone, B=("plaster", "b8a890"), L=("plaster", "c0b096"), R=("planks", "8a7a66")), dict(F=[win(-3.6, 1.1, 1.3, .8), win(3.6, 1.1, 1.3, .8), win(0, 1.5, 1.5, 1.15)], L=[win(0, 1.2, 1.2)], R=[win(1, 1.2, 1.2)], B=[win(2, 1.1, 1.1)]), h, ("planks", "a08a70"), thick=.34)
    with m.at(turn(y=90)): m.roof(-d / 2, -w / 2, d / 2, w / 2, h + h2, 2.6, "corrugated", "9a6a50", ends=stone, patches=5)
    with m.at(m.side("F", w, d, h)): # The great wheel over the door: wood spokes before warm glass.
        m.lathe((0, 1.9, .02), (0, 0, 1), [(1.32, 0), (1.32, .16), (1.08, .16), (1.08, 0)], "wood", "a8784a", 26, False)
        for i in range(6): a = i * TAU / 6 + .26; m.beam((0, 1.9, .12), (math.cos(a) * 1.15, 1.9 + math.sin(a) * 1.15, .12), .12, .09, color="a8784a")
        m.cyl((0, 1.9, .04), (0, 1.9, .24), .2, "iron", "a8823e", sides=12); m.box((0, -.05, .1), (w + .3, .24, .3), "wood", "5f4a3a")
    m.floor(-w / 2, -d / 2, w / 2, d / 2, .1, color="8f7458", thick=.3); y = h + .1; hole = (-w / 2 + .3, -.7, -.2, 1.7); m.floor(-w / 2 + .1, -d / 2 + .1, w / 2 - .1, d / 2 - .1, y, [(-4.32, -4.25, -.1, -3.05), (-1.6, -.9, 2.8, 2.7)], color="8a7058")
    m.stairs((-.35, .1, -3.65), (-1, 0), h, 1.05, 1.16); m.rail((-4.32, y, -3.05), (-.1, y, -3.05)); m.rail((-.1, y, -4.2), (-.1, y, -3.05))
    for a, b in (((-1.6, -.9), (2.8, -.9)), ((2.8, -.9), (2.8, 2.7)), ((2.8, 2.7), (-1.6, 2.7)), ((-1.6, 2.7), (-1.6, -.9))): m.rail((a[0], y, a[1]), (b[0], y, b[1]), "wood", "7a5c40")
    for x in (-1.7, 2.9):
        for z in (-1., 2.8): m.beam((x, .1, z), (x, h - .1, z), .2, solid=True, color="7a5c44")
    # The counter, the bottles behind it, and lamps in a row.
    m.box((3.7, .62, -.9), (.6, 1.04, 5.4), "planks", "7a5236", along="z", solid=True); m.box((3.62, 1.18, -.9), (.86, .08, 5.6), "wood", "9a6a42"); m.tube([(3.32, .3, -3.5), (3.32, .3, 1.7)], .03, "iron", "c09a4a", 7); shelves(m, (4.98, .75, -.9), 5., turn(y=-90), 4, ("bottle", "bottle", "bottle", "jar"), 2.2); m.box((4.95, .42, -.9), (.44, .66, 5.), "planks", "6a4a34", along="z")
    for i in range(6): m.prop("stool", (2.9, .1, -3.1 + i * .88)); m.prop("mug" if i % 2 else "bottle", (3.5, 1.22, -2.9 + i * .86), color="a87a3a")
    for i in range(2): m.lathe((4.4, 1.22, .6 + i * .5), (0, 1, 0), [(.1, 0), (.1, .3), (.04, .4)], "iron", "c09a4a", 10)
    for z in (-2.6, -.4, 1.4): m.lampshade((3.5, h - .15, z), .17, AMBER, 1.5 if z == -.4 else 0, 7, .75, "7a3a2a")
    for x, z in ((-3.6, 2.7), (.6, 1.), (-3.4, -.4), (2.2, 3.4)):
        m.prop("table", (x, .1, z)); [m.prop("chair", (x + math.cos(a) * .82, .1, z + math.sin(a) * .82), turn(y=-math.degrees(a) - 90 + m.rnd.uniform(-20, 20))) for a in ((.4, 2.5, 4.6) if x != 2.2 else (1.6, 4.6))]; m.prop("mug", (x + .2, .87, z)); m.prop("bottle", (x - .1, .87, z + .15), color="6a8a5a"); m.prop("mug", (x - .2, .87, z - .1))
    m.box((-4.75, .75, -1.9), (.7, 1.3, 1.6), "planks", "5a3a2a", along="z", solid=True, bevel=.03); m.box((-4.3, .82, -1.9), (.4, .1, 1.5), "wood", "5a3a2a"); [m.box((-4.24, .88, -2.58 + i * .1), (.26, .03, .085), "canvas", "e0d8c4", vary=.02) for i in range(14)]; m.prop("stool", (-3.6, .1, -1.9), size=.75) # A piano.
    m.box((-1.1, .85, 4.), (.9, 1.5, .5), "plate", "6a3a34", bevel=.06, solid=True) if False else None
    m.box((-5.05, .9, 1.2), (.55, 1.6, .9), "plate", "6a3a34", bevel=.08, solid=True); m.box((-4.76, 1.15, 1.2), (.03, .6, .6), "glass", TEAL, glow=.9); m.box((-4.76, .62, 1.2), (.03, .25, .64), "glass", AMBER, glow=.8); m.note("glows", move(-4.5, 1.1, 1.2), color=TEAL, size=1.6); m.lamp((-4.2, 1.2, 1.2), TEAL, .8, 4.) # A music machine.
    m.lampshade((.6, h + 1.7, 1.), .34, WARM, 2.2, 10., 1.8, "5a5048")
    # Upstairs: beds behind a curtain, tables by the rail, and the wheel window.
    for x, z in ((4.4, .4), (4.4, 3.)): m.prop("table", (x - .3, y, z)); m.prop("chair", (x - .3, y, z - .85)); m.prop("chair", (x - .3, y, z + .85), turn(y=180)); m.prop("bottle", (x - .2, y + .77, z), color="a86a3a")
    m.prop("mattress", (-4.7, y, 3.2)); m.prop("mattress", (-3.4, y, 3.2)); m.sheet(lambda u, v: V((-5.2 + u * 3.2, y + .1 + v * 2.1, 1.9 + math.sin(u * 30) * .06)), 20, 4, "canvas", "7a4a3a", None, (4, 2)); m.lampshade((4.1, y + 2.4, 1.6), .2, power=1.2, reach=6, drop=.4)
    with m.at(m.side("F", w, d)): m.lampshade((1.1, 2.95, .35), .15, power=1.9, reach=9, drop=.08); m.box((0, .06, 1.), (4., .1, 1.6), "planks", "8a7258", solid=False)
    with m.at(m.side("L", w, d)): m.tube([(-3.8, .1, .25), (-3.8, 4.6, .25), (3.4, 4.6, .25), (3.4, 6.9, .25)], .14, "rust", sides=9, flange=1.5); patch(m, 8, 3.8, 5.8, 3); m.prop("barrel", (3.6, 0, .6)); m.prop("barrel", (2.9, 0, .7)); m.prop("barrel", (3.3, .9, .62))
    stovepipe(m, (3.2, h + h2 + 1., -2.6), 3.); m.box((-3.4, h + h2 + 1.6, -2.4), (.9, 2.4, .9), "brick"); m.note("smoke", move(-3.4, h + h2 + 3., -2.4), size=1.3)

def store():
    m = Model("store", 51); w, d, h = 8., 7., 3.2; pl = ("plaster", "b8a488")
    shell(m, w, d, h, dict(F=pl, B=("brick", PLAIN), L=pl, R=("planks", "8f7c68")), dict(F=[door(-2.2, open=True), win(1.3, 3., 1.5, .9)], B=[door(2.4)], L=[win(0, 1.2, 1.1)], R=[]), inner=("plaster", "8aa098")); m.floor(-w / 2, -d / 2, w / 2, d / 2, .1, look="planks", color="8a7a68", thick=.3)
    m.floor(-w / 2 - .2, -d / 2 - .2, w / 2 + .2, d / 2 + .2, h + .18, look="planks", color="7a6a5a", thick=.22)
    with m.at(move(-.6, h + .18, -.5) @ turn(y=-6, z=1.2)): # Someone lives on top, in half a container.
        shell(m, 6., 4.4, 2.4, ("corrugated", "7a5648"), dict(F=[win(-1.4, 1.2, 1., .9, "room"), dict(at=1.5, wide=.9, tall=1.95, kind="shut")], R=[win(0, 1., .9, .9, "room")]), inner=None); m.box((0, 2.45, 0), (6.4, .12, 4.8), "corrugated", "8a8478")
        with m.at(m.side("F", 6., 4.4)): patch(m, 5, .5, 1.9, 2); m.tarp((-2.9, 2.35, .05), (.4, 2.35, .05), (.3, 2., 1.3), (-2.8, 1.9, 1.35), .15, "a89070", 1); [m.beam((x, 0, 1.3), (x, 2., 1.3), .05) for x in (-2.75, .28)]
        tank(m, (1.8, 2.5, -1), .6, 1., .4); stovepipe(m, (-2.2, 2.45, -1.4), 1.3)
    m.rail((-4., h + .18, 3.55), (4., h + .18, 3.55)); shelves(m, (0, .1, -3.05), 3.6, rows=5, tall=2.5); shelves(m, (3.5, .1, 0), 4.4, turn(y=-90), 5, tall=2.5); shelves(m, (-3.5, .1, -1.5), 2.6, turn(y=90), 5, tall=2.5)
    m.box((.9, .58, -1.2), (3.2, .96, .65), "planks", "7a5a40", solid=True); m.box((.9, 1.09, -1.2), (3.4, .06, .8), "wood", "9a7450"); m.box((1.9, 1.24, -1.2), (.4, .26, .36), "iron", "a8823e", bevel=.03); m.lathe((.3, 1.12, -1.2), (0, 1, 0), [(.12, 0), (.03, .1), (.02, .3), (.2, .36), (.21, .38)], "iron", "a8823e", 12); [m.prop("jar", (-.4 + i * .16, 1.12, -1.05), color=["a86a3a", "8a9a6a", "c8b48a"][i % 3], size=1.4) for i in range(3)]
    for i, (x, z) in enumerate(((1., 2.3), (1.9, 2.5), (2.7, 2.2))): m.prop("sack", (x, .1, z), turn(y=i * 50)); 
    m.prop("barrel", (-.6, .1, 2.7)); m.prop("crate", (2.4, .1, 1.1), turn(y=9), "a08868"); m.lampshade((.4, h - .1, .6), .22, power=1.6, reach=7, drop=.5); m.cable((-3.6, 2.9, 1.8), (3.6, 2.9, 1.6), .15)
    for i in range(12): m.lathe((-3.2 + i * .55, 2.3 + .05 * abs(i - 6) * .3, 1.72), (0, 1, 0), [(.02, 0), (.09, .12), (.02, .42)], "canvas", m.rnd.choice(["8a8a4a", "a05a34", "6a5a3a"]), 6) # Herbs, drying.
    with m.at(m.side("F", w, d)): awning(m, -.6, 3.8, 2.95, 2., .45, "a8553a"); m.box((1.5, .45, 1.1), (2.8, .08, 1.), "planks", "9a8468", turn(x=14)); [m.beam((x, 0, .9), (x, .5, .9), .07) for x in (.3, 2.7)]; m.solid((1.5, .3, 1.1), (2.8, .6, 1.)); [m.prop(m.rnd.choice(["jar", "can", "sack"]), (.4 + i * .33, .5, 1.05 + (i % 2) * .25), color=m.rnd.choice(["a86a3a", "8a9a6a", "b8a898"]), size=.8) for i in range(7)]; m.lampshade((-2.2, 2.85, .5), .16, power=0, drop=.1)

def arms():
    m = Model("arms", 61); w, d, h = 9., 6., 2.8; tin = ("corrugated", "6a7a78"); red = ("corrugated", "8a5040")
    shell(m, w, d, h, dict(F=tin, B=red, L=("plate", "7a7a6a"), R=red), dict(F=[door(1.6, open=True), win(-2.2, 2.6, 1.1, 1.1)], L=[win(0, 1.4, .8, 1.4)], R=[]), inner=("plate", "7a8278")); m.floor(-w / 2, -d / 2, w / 2, d / 2, .1, look="plate", color="6a6660", thick=.3); y = h + .22; m.floor(-w / 2 - .15, -d / 2 - .15, w / 2 + .15, d / 2 + .15, y, look="planks", color="8a7862", thick=.24)
    for x in (-w / 2, 0, w / 2): m.box((x, h / 2, d / 2 + .03), (.14, h, .1), "iron", "5a5450")
    with m.at(m.side("F", w, d)):
        for i in range(8): m.cyl((-3.4 + i * .34, 1.12, -.02), (-3.4 + i * .34, 2.2, -.02), .018, "iron", sides=5)
        m.box((-2.2, 2.5, .5), (2.9, .06, 1.1), "corrugated", "7a8078", turn(x=16)); m.lampshade((1.6, 2.72, .5), .15, RED, 1.1, 6, .08); m.box((-2.2, .55, .3), (2.8, .9, .5), "plate", "6a5a4a", solid=True)
    # The roof is a terrace, up an outside stair, with a view toward the city.
    with m.at(m.side("R", w, d)): m.stairs((-2.75, 0, .7), (1, 0), y, 1.05, 1.32) if False else None
    m.stairs((w / 2 + .75, 0, 3.4), (0, -1), y, 1.05, 1.3); m.floor(w / 2 + .1, -2.75, w / 2 + 1.4, -.55, y, thick=.14); [m.beam((w / 2 + 1.3, 0, z), (w / 2 + 1.3, y - .1, z), .1, solid=True) for z in (-2.6, -.7)]
    m.rail((-4.6, y, 3.1), (4.6, y, 3.1)); m.rail((-4.6, y, -3.1), (-4.6, y, 3.1)); m.rail((-4.6, y, -3.1), (4.6, y, -3.1)); m.rail((4.6, y, -.5), (4.6, y, 3.1)); m.rail((w / 2 + 1.4, y, -2.75), (w / 2 + 1.4, y, -.55)); m.rail((4.6, y, -2.75), (w / 2 + 1.4, y, -2.75))
    m.tarp((-4.5, y + 2.7, -3.), (1.2, y + 2.5, -3.), (1., y + 2.1, 2.8), (-4.5, y + 2.3, 3.), .4, "8a5a48", 3); [m.beam((x, y, z), (x * 1.02, y + t, z), .08) for x, z, t in ((-4.5, -3., 2.75), (1.2, -3., 2.55), (1., 2.8, 2.15), (-4.5, 3., 2.35))]
    m.prop("table", (-2.4, y, .4)); m.prop("chair", (-3.3, y, .4), turn(y=90)); m.prop("chair", (-1.5, y, .6), turn(y=-90)); m.prop("bottle", (-2.3, y + .77, .4), color="6a8a5a"); m.prop("crate", (3.6, y, 2.2), turn(y=20), "8a7a5a"); m.prop("drum", (-4., y, -2.4), color="4a6a72"); m.lampshade((-1.8, y + 2.05, 0), .16, power=1.1, reach=6, drop=.2)
    # Racks of salvaged rifles, blades and shells behind a caged counter.
    m.box((-.2, .6, -.6), (5., 1., .6), "plate", "5a5a50", solid=True); m.box((-.2, 1.14, -.6), (5.2, .07, .8), "wood", "7a5a40"); [m.cyl((-2.6 + i * .3, 1.2, -.35), (-2.6 + i * .3, 2.7, -.35), .012, "iron", sides=4) for i in range(9)]; m.box((-1.4, 2.7, -.35), (2.7, .05, .05), "iron")
    m.box((-.4, 1.6, -2.72), (6.6, 1.9, .05), "planks", "6a5442")
    for i in range(9):
        x = -3.3 + i * .72; m.beam((x, .95, -2.62), (x + .04, 1.55, -2.64), .1, .05, "wood", "7a4a30"); m.cyl((x + .04, 1.5, -2.63), (x + .06, 2.25, -2.63), .02, "iron", sides=6); m.box((x + .04, 1.5, -2.62), (.07, .24, .07), "iron", "8a8478")
    m.beam((-3., 2.45, -2.6), (-1.2, 2.5, -2.6), .1, .03, "iron", "d0c8b8"); shelves(m, (4.05, .1, -.2), 3.2, turn(y=-90), 4, ("can", "toolbox", "can"), 2.1); m.prop("crate", (-3.6, .1, 2.), turn(y=8), "6a7a5a"); m.prop("crate", (-3.6, .9, 2.), turn(y=-12), "6a7a5a", .7); m.prop("gas_bottle", (-4.1, .1, .9), color="8a6a3a"); [m.cyl((-1.2 + i * .22, .1, 2.6), (-1.2 + i * .22, .85, 2.6), .08, "iron", "a8823e", .03, 10) for i in range(4)]; m.lampshade((-.4, h - .05, .4), .2, power=2.3, reach=7, drop=.35)

def stall():
    m = Model("stall", 71); m.box((0, .55, .6), (3.6, 1.1, .5), "planks", "8a5a40", solid=True); m.box((0, 1.13, .65), (3.9, .06, .8), "wood", "a07a54"); m.box((0, 1.1, -1.4), (3.6, 2.2, .1), "corrugated", "7a7a6c", solid=True); [m.box((e * 1.8, 1.1, -.5), (.08, 2.2, 1.7), "planks", "8a7460", solid=True, along="y") for e in (-1, 1)]; m.box((0, 2.35, -.2), (4.2, .08, 3.), "corrugated", "9a5a42", turn(x=9))
    m.box((-.8, .5, -.9), (1.2, 1., .7), "brick", solid=True); m.lathe((-.8, 1., -.9), (0, 1, 0), [(.3, 0), (.34, .4), (.36, .42), (.3, .38), (.001, .37)], "iron", "8a8076", 14); m.note("smoke", move(-.8, 1.5, -.9), size=.4); m.box((-.8, .4, -.53), (.6, .3, .04), "glass", AMBER, glow=1.); m.note("glows", move(-.8, .5, -.3), color=AMBER, size=1.4); shelves(m, (.8, .1, -1.2), 1.4, rows=3, tall=1.9)
    for i in range(4): m.prop("stool", (-1.3 + i * .85, 0, 1.35)); m.prop("mug", (-1.2 + i * .8, 1.17, .7))
    m.lampshade((0, 2.1, .5), .18, power=1.7, reach=8, drop=.2); m.tarp((-2.1, 2.2, 1.2), (2.1, 2.2, 1.2), (2.3, 1.95, 2.7), (-2.3, 1.9, 2.8), .18, "a8553a", 1); [m.beam((x, 0, 2.75), (x, 2., 2.72), .06) for x in (-2.28, 2.28)]

STYLES = [("brick", "b0a49c"), ("plaster", "b8a488"), ("corrugated", "7a8a86"), ("planks", "8f7a64"), ("corrugated", "9a6048"), ("plate", "7a8478"), ("planks", "7a6a5c"), ("plaster", "a88a6a"), ("corrugated", "8a8274")]
CLOTH = ["a8553a", "7f9a92", "b98a68", "a89070", "6a7a80", "8a4a38", "c0b090"]
def home(name, seed, w, d, floors, first=None):
    """Each floor went on in a different year, out of whatever was found that year."""
    m = Model(name, seed); r = m.rnd; y = 0.; x = z = 0.; a, b = w, d; m.box((0, -.35, 0), (w + .3, 1., d + .3), "stone" if seed % 2 else "concrete", "9a8e80")
    y = .15
    for k in range(floors):
        h = r.uniform(2.5, 3.); st = first if k == 0 and first else r.choice(STYLES[:2] + STYLES[3:4] if k == 0 else STYLES[2:])
        with m.at(move(x, y, z) @ turn(y=0 if k == 0 else r.uniform(-5, 5), z=0 if k == 0 else r.uniform(-1.4, 1.4))):
            holes = {}
            for q in "FBLR":
                l = a if q in "FB" else b; n = int(l / 2.4); holes[q] = []
                for i in range(n):
                    at = -l / 2 + (i + .5) * l / n
                    if q == "F" and i == (seed + k) % n and (k == 0 or r.random() < .45): holes[q].append(dict(at=at, wide=1., tall=2.05, kind="shut"))
                    elif r.random() < (.72 if q == "F" else .4): holes[q].append(win(at, r.uniform(.8, 1.3), r.uniform(.8, 1.2), r.uniform(.85, 1.05), "room"))
            shell(m, a, b, h, {q: st if r.random() < .75 else r.choice(STYLES) for q in "FBLR"}, holes, inner=None); m.box((0, h + .06, 0), (a + .35, .14, b + .35), "planks", "6a5a4c", solid=True)
            for q in "FLR":
                with m.at(m.side(q, a, b)): patch(m, a if q == "F" else b, .5, h - .5, r.randint(0, 2))
            with m.at(m.side("F", a, b)):
                if k and r.random() < .75: # A balcony, with washing.
                    bw = r.uniform(2.6, a * .75); bx = r.uniform(-1, 1) * (a - bw) * .4; m.box((bx, -.02, .65), (bw, .1, 1.3), "planks", "7a6a5a", solid=True); m.rail((bx - bw / 2, .03, 1.25), (bx + bw / 2, .03, 1.25), r.choice(["iron", "wood"]), "7a6450"); [m.beam((bx + e * bw * .45, -1.1, .02), (bx + e * bw * .45, -.06, 1.15), .07) for e in (-1, 1)]; m.cable((bx - bw / 2, 1.95, 1.2), (bx + bw / 2, 1.9, 1.2), .08)
                    for i in range(int(bw * 1.6)):
                        if r.random() < .75: px = bx - bw / 2 + .3 + i * .6; l, u = r.uniform(.5, .95), r.uniform(.34, .5); m.sheet(lambda s, t: V((px + s * u, 1.86 - t * l, 1.2 + math.sin(s * 5 + t * 3) * .05)), 4, 4, "canvas", r.choice(CLOTH), None, (u, l))
                elif r.random() < .6 or k == 0: s0 = r.uniform(-a / 2 + .2, 0); s1 = s0 + r.uniform(2.4, a * .5); m.tarp((s0, h - .1, .05), (s1, h - .15, .05), (s1 + .2, h - .75, 1.7), (s0 - .1, h - .85, 1.6), .2, r.choice(CLOTH), 2); [m.beam((q, (.0 if k == 0 else h - 1.6), 1.62 if k == 0 else .05), (q, h - .75, 1.62), .06) for q in (s0 - .08, s1 + .18)]
            for _ in range(2): # Boxes, vents and pipes.
                q = r.choice("LRF")
                with m.at(m.side(q, a, b)): l = a if q == "F" else b; u = r.uniform(-l / 2 + .5, l / 2 - .5); m.box((u, h * .8, .25), (.7, .5, .45), "plate", r.choice(["9a9484", "7a8a80", "8a6a54"]), bevel=.02) if r.random() < .5 else m.tube([(u, -.3, .18), (u, h + .2, .18)], r.uniform(.05, .11), "rust", sides=7, flange=1.3)
            if k == floors - 1:
                if seed // 7 % 3 != 1: m.roof(-a / 2, -b / 2, a / 2, b / 2, h + .1, r.uniform(1., 1.8), "corrugated", r.choice(["8a7a6c", "7a8a86", "9a6048"]), ends=("planks", "7a6a5c"))
                else: tank(m, (r.uniform(-.25, .25) * a, h + .1, -b * .15), .8, 1.3, .8, r.choice(["7a8a80", "8a6a52"])); m.rail((-a / 2, h + .12, b / 2), (a / 2, h + .12, b / 2), solid=False); m.tarp((-a / 2, h + 2., -b / 2 + .3), (a * .1, h + 2.2, -b / 2 + .3), (a * .1, h + 1.8, b / 2 - .3), (-a / 2, h + 1.6, b / 2 - .2), .3, r.choice(CLOTH), 3); [m.beam((q, h + .1, u), (q, h + t, u), .06) for q, u, t in ((-a / 2, -b / 2 + .3, 2.), (a * .1, -b / 2 + .3, 2.2), (a * .1, b / 2 - .3, 1.8), (-a / 2, b / 2 - .2, 1.6))]
                stovepipe(m, (a * .32, h, -b * .2), r.uniform(2., 3.4), .9); m.cyl((-a * .4, h, -b * .3), (-a * .4, h + 3.2, -b * .3), .03, "iron", sides=5); [m.cyl((-a * .4 - u, h + 2.3 + i * .25, -b * .3), (-a * .4 + u, h + 2.3 + i * .25, -b * .3), .014, "iron", sides=4) for i, u in enumerate((.6, .45, .3))]
        y += h + .13; x += r.uniform(-.45, .45); z += r.uniform(-.1, .4); a *= r.uniform(.8, 1.04); b *= r.uniform(.8, 1.)
    m.solid((0, y / 2, 0), (w * .96, y, d * .96))

def bridge():
    """The line into Oreskos, over the street on iron, over everything else on brick. It runs along X; its rails lie at 9.4 m."""
    m = Model("bridge", 81); H, half, L = 9., 2.6, 74.; piers = [9., 25., 41., 57., L]
    for e in (-1, 1):
        for i, (a, b) in enumerate(zip(piers, piers[1:])):
            t = 1.6; r = (b - a - t * 2) / 2; c = (a + b) / 2; top = 7.4 - r; o = [(a, 0), (a + t, 0)] + [(c - math.cos(math.pi * k / 12) * r, max(top, 1.) + math.sin(math.pi * k / 12) * r) for k in range(13)] + [(b - t, 0), (b, 0), (b, H), (a, H)]
            with m.at(turn(y=90 if e > 0 else -90)): m.shape([(z, y) for z, y in o], half, "brick", "c0b4a8", .05)
            for q in (a, b): m.solid((e * (q + (t / 2 if q == a else -t / 2)), H / 2, 0), (t, H, half * 2)); 
            m.box((e * a, 4., 0), (1.1, 8.2, half * 2 + .8), "stone", "a89a88"); m.box((e * a, 8.2, 0), (1.5, .5, half * 2 + 1.2), "stone", "b8aa98"); m.solid((e * a, 4, 0), (1.2, 8, half * 2 + .8))
            if i in (0, 1, 2): # Folk have walled up the arches and moved in.
                with m.at(move(e * c, 0, half - .5)): m.wall(r * 2, 3.1, *m.rnd.choice(STYLES[2:5]), [dict(at=-2.2, wide=1., tall=2.05, kind="shut"), win(1.6, 1.3, 1., 1., "room")], None); patch(m, r * 2, .6, 2.6, 2); m.box((0, 3.15, .2), (r * 2, .12, 1.2), "corrugated", "8a7a6a", turn(x=8)); m.tube([(3.6, 2.8, .1), (3.6, 4.4, .3)], .09, "rust", sides=7); m.note("smoke", move(3.6, 4.6, .3), size=.7)
    for e in (-1, 1): # Iron girders over the street, deep and riveted.
        z = e * (half + .1); m.box((0, 8.1, z), (18.4, 2.3, .12), "plate", "6a4a3c", vary=0); [m.box((0, y, z), (18.6, .14, .62), "iron", "7a5a48") for y in (6.95, 9.25)]
        for i in range(13): x = -9 + i * 1.5; m.box((x, 8.1, z + e * .12), (.12, 2.2, .24), "iron", "7a5a48"); [m.cyl((x + q, y, z + e * .06), (x + q, y, z + e * .1), .035, "iron", sides=5) for q in (-.2, .2) for y in (7.2, 8.1, 9.)]
        for q in (-1, 1): m.shape([(0, 0), (2.2, 0), (0, -2.6)], .1, "iron", "7a5a48", .02) if False else m.beam((q * 8.5, 4.8, z), (q * 6.2, 7., z), .2, .3, "iron", "7a5a48")
        for x in range(-70, 71, 2): # A parapet of crossed bars along the whole line.
            m.beam((x, 9.3, z), (x + 2, 10.3, z), .05, look="iron", color="6a5a50"); m.beam((x + 2, 9.3, z), (x, 10.3, z), .05, look="iron", color="6a5a50"); m.box((x, 9.8, z), (.1, 1.1, .1), "iron", "6a5a50")
        m.box((0, 10.35, z), (142, .1, .16), "iron", "6a5a50")
        for x in (-34, -16, 16, 34): m.cyl((x, 9.2, z), (x, 13., z), .07, "iron", sides=7); m.tube([(x, 13., z), (x, 13.3, z), (x, 13.3, z - e * .9)], .04, "iron", sides=6); m.ball((x, 13.1, z - e * .9), .16, "glass", WARM, 10, glow=1.); m.note("glows", move(x, 13.1, z - e * .9), color=WARM, size=2.6)
    m.box((0, 9.1, 0), (L * 2, .24, half * 2 + .2), "iron", "4a4440"); m.solid((0, 9.1, 0), (L * 2, .3, half * 2)); [m.box((0, 9.34, e * .72), (L * 2, .16, .08), "iron", "b0a090") for e in (-1, 1)]; [m.box((-L + i * .9, 9.24, 0), (.24, .1, 2.4), "wood", "5a4a3e") for i in range(int(L * 2 / .9))]
    for i in range(7): m.box((-7.5 + i * 2.5, 8.7, 0), (.3, .6, half * 2), "iron", "5a4a40")
    for e in (-1, 1): # Where the line goes into the rock.
        with m.at(move(e * 58., 0, 0) @ turn(y=-e * 90)):
            for i in range(15): a = math.pi * i / 14; m.box((math.cos(a) * 3.1, 11.6 + math.sin(a) * 3.1, .1), (.72, 1., 1.6), "stone", "a89a88", turn(z=math.degrees(a) - 90))
            for q in (-1, 1): m.box((q * 3.1, 10.2, .1), (1., 3., 1.6), "stone", "a89a88")
            m.box((0, 11.8, -2.6), (5.6, 5.4, .1), "iron", "141210", vary=0)
    for x in (-5.4, 5.8): m.lampshade((x, 6.8, 0), .28, "ffcf90", 1.5, 10., .4)
    m.tube([(-9.7, .1, 3.3), (-9.7, 8.9, 3.3), (-40, 8.6, 3.3)], .2, "rust", sides=9, flange=3.); m.cable((-9, 6.4, 3.), (9, 6.2, 3.), .7, .03); m.cable((-9, 6., 3.1), (9, 6.5, 3.1), 1.1, .025)

which = ARGS[0]
if which == "shops": garage(); workshop(); bar(); store(); arms(); stall()
elif which == "homes":
    for i, (w, d, f, st) in enumerate(((9.4, 7., 3, None), (8.4, 6.6, 4, ("brick", "b0a49c")), (8., 7., 3, ("stone", PLAIN)), (9., 6.4, 2, ("plaster", "b8a488")), (7., 6., 4, None), (10., 7., 3, ("brick", "9a8a84")), (6.4, 5.6, 2, ("planks", "8a7a66")))): home("home_%d" % i, 100 + i * 7, w, d, f, st)
else: bridge()
export(which)
if len(ARGS) > 1: picture(ARGS[1], 3)
