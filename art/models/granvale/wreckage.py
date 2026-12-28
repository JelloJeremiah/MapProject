"""What lies outside the town: giant pipes, tanks, a dead digging machine, a crane and heaps of scrap.
Run: blender -b --factory-startup -P wreckage.py [-- picture.jpg]"""
import sys, os; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from kit import *
def lattice(m, a, b, w, h=None, bars=6, r=.07, color="8a5a3e", taper=1.):
    """A girder of four rails and crossed bars."""
    a, b = V(a), V(b); h = h or w; d = (b - a).normalized(); s = d.cross(V((0, 1, 0))); s = s.normalized() if s.length > .1 else V((1, 0, 0)); u = s.cross(d)
    def c(t, x, y): k = 1 + (taper - 1) * t; return a.lerp(b, t) + s * x * w / 2 * k + u * y * h / 2 * k
    for x in (-1, 1):
        for y in (-1, 1): m.beam(c(0, x, y), c(1, x, y), r * 1.7, look="iron", color=color)
    for i in range(bars):
        t, q = i / bars, (i + 1) / bars
        for f in (-1, 1): m.beam(c(t, f, -1 if i % 2 else 1), c(q, f, 1 if i % 2 else -1), r, look="iron", color=color); m.beam(c(t, -1 if i % 2 else 1, f), c(q, 1 if i % 2 else -1, f), r, look="iron", color=color)
def big_pipe(name, long, r, seed, broken=False):
    """Wide enough to walk through."""
    m = Model(name, seed); n = 22; k = max(4, int(long)); rnd = m.rnd; bite = [rnd.random() for _ in range(n)]
    def skin(u, v, q): a = -u * TAU - math.pi / 2; z = -long / 2 + v * long; z -= (bite[int(u * n) % n] * 2.4 * v if broken else 0); return V((math.cos(a) * q, r + math.sin(a) * q - .12, z))
    m.sheet(lambda u, v: skin(u, v, r), n, k, "rust", "a89a8c", None, (r * TAU, long)); m.sheet(lambda u, v: skin(1 - u, v, r - .14), n, k, "rust", "6a5c52", None, (r * TAU, long))
    for z in ([-long / 2] if broken else [-long / 2, long / 2]):
        e = 1 if z < 0 else -1; m.lathe((0, r - .12, z), (0, 0, e), [(r - .14, 0), (r + .22, 0), (r + .22, .22), (r, .22)], "iron", "8a7a6a", n, False); [m.cyl((math.cos(a) * (r + .11), r - .12 + math.sin(a) * (r + .11), z - e * .06), (math.cos(a) * (r + .11), r - .12 + math.sin(a) * (r + .11), z + e * .28), .05, "iron", sides=6) for a in [i * TAU / 16 for i in range(16)]]
    m.lathe((0, r - .12, -.12), (0, 0, 1), [(r, 0), (r + .1, .02), (r + .1, .22), (r, .24)], "iron", "8a7a6a", n, False)
    for i in range(12):
        a = i * TAU / 12
        if math.sin(a) < -.8: continue
        m.solid((math.cos(a) * r, r - .12 + math.sin(a) * r, -.6 if broken else 0), (.2, r * .56, long - (1.6 if broken else 0)), turn(z=math.degrees(a)))
    m.solid((0, -.02, 0), (r * .9, .1, long)); m.sheet(lambda u, v: V(((u - .5) * r * 1.15, .16 + .05 * math.sin(v * 9) - .12 * (2 * u - 1) ** 2, (v - .5) * long * .9)), 6, 8, "concrete", "b08a60", None, (2, long))
def tank():
    m = Model("tank", 3); r, h = 5., 7.5; m.lathe((0, 0, 0), (0, 1, 0), [(r + .3, 0), (r + .3, .4), (r, .4), (r, 2.4), (r + .06, 2.42), (r + .06, 2.52), (r, 2.54), (r, 4.8), (r + .06, 4.82), (r + .06, 4.92), (r, 4.94), (r, h), (r + .15, h), (r + .15, h + .15), (r * .5, h + .75), (.001, h + 1.)], "plate", "8f8a7a", 32); m.solid((0, h / 2, 0), (r * 1.72, h, r * 1.72)); m.solid((0, h / 2, 0), (r * 1.72, h, r * 1.72), turn(y=45))
    for i in range(26): # A stair winding around it.
        a = -i * .085; m.box((math.cos(a) * (r + .5), .4 + i * .28, math.sin(a) * (r + .5)), (.9, .05, .36), "iron", "7a6a5c", turn(y=-math.degrees(a))); m.cyl((math.cos(a) * (r + .92), .4 + i * .28, math.sin(a) * (r + .92)), (math.cos(a) * (r + .92), 1.4 + i * .28, math.sin(a) * (r + .92)), .02, "iron", sides=4) if i % 2 else None
    m.tube([(r - .2, 1., 2), (r + 1.6, 1., 2), (r + 1.6, 1., 5.5)], .32, "iron", "9a7a5a", 12, flange=1.4); m.lathe((r + 1.6, 1.4, 3.4), (0, 1, 0), [(.42, 0), (.46, .03), (.42, .07)], "plate", "a33f2a", 14, False); m.cyl((r + 1.6, 1, 3.4), (r + 1.6, 1.45, 3.4), .07, "iron", sides=6); m.rail((-1.2, h + .7, 1.2), (1.2, h + .7, 1.2), solid=False)
    m.box((-r * .7, 3.6, r * .72), (1.6, 1.3, .06), "rust", t=turn(y=-44)); m.note("glows", move(0, h + 1.4, 0), color=RED, size=2.4); m.ball((0, h + 1.2, 0), .14, "glass", RED, 8, glow=1.)
def rack():
    """Twelve metres of pipes on a trestle; pieces join end to end along X."""
    m = Model("rack", 4); y = 4.6
    for x in (-5.4, .6):
        for e in (-1, 1): m.beam((x, 0, e * 1.9), (x, y + 1.4, e * 1.25), .2, look="iron", color="7a5a48", solid=True); m.box((x, .15, e * 1.9), (.6, .4, .6), "concrete")
        for q in (y - .2, y + 1.1): m.box((x, q, 0), (.18, .2, 3.4), "iron", "7a5a48")
        m.beam((x, .6, -1.8), (x, y - .4, 1.4), .08, look="iron", color="7a5a48"); m.beam((x, .6, 1.8), (x, y - .4, -1.4), .08, look="iron", color="7a5a48")
    for z, r, q, look, c in ((-.95, .34, y, "rust", PLAIN), (-.1, .26, y, "iron", "9a8a72"), (.6, .2, y, "rust", "9a9088"), (1.08, .12, y, "iron", "b08a4a"), (-.6, .42, y + 1.3, "plate", "9a9484"), (.55, .28, y + 1.3, "rust", "b0a090")): m.tube([(-6, q + r, z), (6, q + r, z)], r, look, c, 12, flange=4., caps=False)
    m.tube([(3.4, y + .5, -.1), (3.4, y + .5, 1.9), (3.4, .2, 1.9)], .16, "iron", "9a8a72", 9, flange=1.6); m.lathe((3.4, 1.4, 2.1), (0, 0, 1), [(.3, 0), (.34, .03), (.3, .06)], "plate", "a33f2a", 14, False); m.cyl((3.4, 1.4, 1.9), (3.4, 1.4, 2.16), .05, "iron", sides=6)
def digger():
    """A bucket-wheel machine that dug the quarry Granvale hides in. Nobody could move it afterward."""
    m = Model("digger", 5); yellow, frame = "a8823e", "8a5a3e"
    for e in (-1, 1): # Tracks.
        m.shape([(-4.6, .6), (-3.8, 0), (3.8, 0), (4.6, .6), (4.4, 1.5), (3.6, 1.9), (-3.6, 1.9), (-4.4, 1.5)], .75, "iron", "5a4a42", .08) if False else None
        with m.at(move(e * 3.1, 0, 0)):
            m.shape([(-4.6, .7), (-3.8, .05), (3.8, .05), (4.6, .7), (4.4, 1.5), (3.6, 1.85), (-3.6, 1.85), (-4.4, 1.5)], .7, "rust", "8a7a70", .1); m.solid((0, .95, 0), (1.5, 1.9, 9)); [m.wheel((q * .72, .75, -3.2 + i * 1.6), (q, 0, 0), .55, .16, False, "7a6a5c") for i in range(5) for q in (-1, 1)]
            for i in range(24): z = -3.8 + i * .33; m.box((0, 1.9, z), (1.7, .1, .24), "iron", "5a4a42"); m.box((0, .06, z), (1.7, .1, .24), "iron", "5a4a42")
    m.box((0, 1.9, 0), (5., .8, 3.6), "plate", yellow, bevel=.08, solid=True); m.cyl((0, 2.2, 0), (0, 3., 0), 1.9, "iron", "7a6a5c", sides=26, solid=True)
    m.box((0, 3.3, -.8), (4.6, .5, 7.), "plate", yellow, bevel=.06, solid=True); m.box((-.3, 5., -2.), (3.6, 3., 3.8), "corrugated", yellow, solid=True); m.box((-.3, 6.6, -2.), (4., .2, 4.2), "rust"); m.box((-2.12, 5., -2.6), (.05, 1.4, 1.6), "iron", "2a2624"); m.box((1.52, 5.2, -1.2), (.05, 1.2, 1.4), "iron", "2a2624")
    with m.at(move(1.5, 4.7, 2.)): m.box((0, 0, 0), (1.5, 2.2, 1.7), "plate", yellow, bevel=.06); m.box((0, .3, .86), (1.2, 1.1, .04), "glass", "8a9a98"); m.box((.76, .3, 0), (.04, 1.1, 1.2), "glass", "8a9a98"); m.box((0, 1.25, .1), (1.7, .12, 2.), "rust")
    # The long arm, fallen with its wheel in the sand, and the counterweight in the air.
    tip = V((.2, 3.1, 16.5)); lattice(m, (-.4, 4.4, 2.4), tip, 2., 2., 9, .1, yellow, .75); lattice(m, (-.4, 5.6, -3.4), (-.4, 8.6, -12.5), 2., 1.8, 6, .1, yellow); m.box((-.4, 8.2, -13.2), (3.4, 2.4, 2.4), "concrete", "8a7e70", bevel=.12); lattice(m, (-.4, 6.6, -.6), (-.4, 13.6, -1.4), 1.6, 1.6, 5, .1, yellow, .5)
    for e in (-.6, .6): m.cable((e - .4, 13.6, -1.4), (e, 4., 14.6), .25, .05, 6); m.cable((e - .4, 13.6, -1.4), (e - .4, 9.4, -12.6), .2, .05, 6)
    with m.at(move(tip.x + .9, 3.1, 17.2) @ turn(y=6, z=-5)):
        R = 3.3; m.lathe((-.3, 0, 0), (1, 0, 0), [(R - .5, 0), (R, .02), (R, .58), (R - .5, .6), (R - .5, 0)], "rust", "a89a8c", 28, False); m.lathe((-.45, 0, 0), (1, 0, 0), [(.6, 0), (.6, .9)], "iron", sides=16)
        for i in range(8): a = i * TAU / 8; m.beam((0, math.cos(a) * .5, math.sin(a) * .5), (0, math.cos(a) * (R - .3), math.sin(a) * (R - .3)), .34, .16, "rust")
        for i in range(10):
            with m.at(M.Rotation(i * TAU / 10, 4, "X") @ move(0, R + .3, 0)): m.box((0, 0, -.4), (1.2, .9, .07), "rust"); m.box((0, -.42, .1), (1.2, .07, 1.), "rust"); [m.box((q * .6, 0, .1), (.07, .9, 1.), "rust") for q in (-1, 1)]; [m.box((q * .3, .58, -.42), (.12, .34, .1), "iron", "b0a898", turn(x=-14)) for q in (-1.6, -.5, .5, 1.6)]
        m.solid((0, 0, 0), (1.2, R * 1.9, R * 1.9))
    for i in range(6): p = V((-.4, 4.4, 2.4)).lerp(tip, i / 5.5); m.solid(p + V((0, 0, .8)), (1.8, 1.8, 2.8))
    m.lampshade((1.5, 3.6, 3.3), .2, power=0, drop=.1)
def crane():
    m = Model("crane", 6); c = "a86a3a"
    for x in (-5, 5): lattice(m, (x, 0, 0), (x, 10., 0), 1.1, 1.1, 8, .08, c); m.solid((x, 5, 0), (1.2, 10, 1.2)); m.box((x, .2, 0), (1.8, .5, 1.8), "concrete")
    lattice(m, (-7.5, 10.6, 0), (7.5, 10.6, 0), 1.2, 1.2, 12, .08, c); m.box((1.4, 9.9, 0), (1.4, .8, 1.5), "plate", "6a7a74", bevel=.04); [m.cable((1.4 + q, 9.6, 0), (1.4, 5.2, 0), 0, .03, 1) for q in (-.4, .4)]; m.box((1.4, 5., 0), (.4, .5, .3), "iron", "a8823e", bevel=.05); m.tube([(1.4, 4.8, 0), (1.4, 4.3, 0), (1.65, 4.1, 0), (1.75, 4.4, 0)], .06, "iron", sides=7)
    with m.at(move(1.4, 3.2, 0) @ turn(x=8, y=24, z=-6)): m.shape([(-1.7, 0), (1.7, 0), (1.5, .5), (.6, .62), (.2, 1.05), (-.9, 1.05), (-1.4, .6)], .8, "rust", "9a7a68", .06)
    [m.cable((1.4, 4.4, 0), (1.4 + x, 4.1, z), 0, .025, 1) for x in (-.6, .6) for z in (-1, 1)]; m.solid((1.4, 3.7, 0), (2, 1.4, 3))
def flare():
    m = Model("flare", 7); lattice(m, (0, 0, 0), (0, 15., 0), 2.6, 2.6, 9, .08, "7a5a48", .35); m.tube([(0, 0, 0), (0, 17., 0)], .26, "rust", sides=10, flange=3.); m.lathe((0, 17., 0), (0, 1, 0), [(.26, 0), (.5, .3), (.5, .9), (.44, .9), (.44, .3)], "iron", sides=12); m.solid((0, 4, 0), (2.4, 8, 2.4)); m.note("smoke", move(0, 19., 0), size=2.6)
def tower():
    """A water tower, down on its side."""
    m = Model("fallen_tower", 8); m.lathe((0, 1.9, -2.2), (.04, .06, 1), [(.3, -1.), (1.9, 0), (1.95, 3.6), (1.5, 4.1), (.001, 4.2)], "planks", "8f7a62", 20); [m.lathe((0, 1.92 + z * .05, -2.2 + z), (.04, .06, 1), [(1.99, 0), (1.99, .1)], "iron", sides=20, caps=False) for z in (.5, 1.7, 3.)]; m.solid((0, 1.8, -.3), (3.4, 3.5, 4.4)); since = len(m.v); lattice(m, (0, 1.6, -3.), (.8, .7, -11.), 2.6, 2., 5, .1, "7a5a48", 1.2); m.crumple(since, .3, .3, 4); m.solid((.4, .9, -7), (2.6, 1.8, 7.5))
def pylon():
    m = Model("pylon", 9); lattice(m, (0, 0, 0), (0, 14, 0), 2.4, 2.4, 8, .07, "6a625a", .3)
    for y, w in ((10.5, 3.2), (12.4, 2.4)): m.beam((-w, y, 0), (w, y, 0), .14, look="iron", color="6a625a"); [m.beam((e * w, y, 0), (0, y + .9, 0), .06, look="iron") for e in (-1, 1)]; [m.lathe((x * w, y, 0), (0, -1, 0), [(.05, 0), (.1, .08), (.05, .16), (.1, .24), (.05, .32), (.08, .42)], "glass", "8a6a4a", 8) for x in (-.95, -.5, .5, .95)]
    m.solid((0, 4, 0), (2.2, 8, 2.2))
def heap(name, seed, r, n):
    m = Model(name, seed); k = m.rnd; m.sheet(lambda u, v: V((math.cos(u * TAU) * v * r, max(-.4, r * .52 * (1 - v ** 1.4) + N.noise(V((math.cos(u * TAU) * v * 3, math.sin(u * TAU) * v * 3, seed))) * .5 * (1 - v)) - .05 - .35 * (v > .98), -math.sin(u * TAU) * v * r)), 26, 9, "rust", "6a5a50", None, (r * 5, r)); m.solid((0, r * .14, 0), (r * 1.3, r * .4, r * 1.3)); m.solid((0, r * .3, 0), (r * .7, r * .5, r * .7))
    for i in range(n):
        q = k.random() ** .6; a = k.random() * TAU; p = V((math.cos(a) * q * r, r * .52 * (1 - q ** 1.4) + k.uniform(-.05, .15), math.sin(a) * q * r)); t = turn(k.uniform(-45, 45), k.uniform(0, 360), k.uniform(-45, 45)); z = k.random()
        if z < .38: m.box(p, (k.uniform(.6, 2.), .03, k.uniform(.5, 1.4)), k.choice(["corrugated", "plate", "rust", "plate"]), k.choice(["8a7a68", "6a7a74", "a86a48", "b0a088", "5a6a78"]), t)
        elif z < .62: d = V((k.uniform(-1, 1), k.uniform(.1, .9), k.uniform(-1, 1))).normalized() * k.uniform(.8, 2.4); m.cyl(p - d * .4, p + d * .6, k.uniform(.04, .16), k.choice(["rust", "iron"]), sides=8)
        elif z < .75: m.lathe(p, V((k.uniform(-1, 1), k.uniform(.2, 1), k.uniform(-1, 1))), [(.21, .03), (.3, 0), (.38, .04), (.38, .18), (.3, .22), (.21, .19)], "iron", "4a4644", 14, False)
        elif z < .9: m.box(p, (k.uniform(.4, .9), k.uniform(.4, .8), k.uniform(.4, .8)), "plate", k.choice(["9a9484", "7a8a80", "8a4a38"]), t, bevel=.04)
        else: d = V((k.uniform(-1, 1), k.uniform(.6, 1), k.uniform(-1, 1))).normalized(); m.beam(p - d * .3, p + d * k.uniform(1.4, 3.), .16, .1, "iron", "8a5a3e")
big_pipe("big_pipe", 7., 1.7, 1); big_pipe("big_pipe_broken", 6., 1.7, 2, True); tank(); rack(); digger(); crane(); flare(); tower(); pylon(); heap("heap_big", 11, 4., 90); heap("heap_small", 12, 2.2, 42)
export("wreckage")
if "--" in sys.argv[:-1]: picture(sys.argv[-1])
