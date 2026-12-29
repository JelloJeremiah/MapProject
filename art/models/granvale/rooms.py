"""Furniture and machines that more than one building uses."""
from walls import *
def shelves(m, c, wide, t=M(), rows=4, goods=("jar", "can", "bottle"), tall=2.):
    with m.at(move(*c) @ t):
        for e in (-1, 1): m.box((e * wide / 2, tall / 2, 0), (.06, tall, .37), "wood", "6a4a34", along="y"); m.box((e * wide / 2, tall + .02, 0), (.12, .07, .42), "brass", BRONZE)
        for i in range(rows):
            y = .25 + i * (tall - .3) / (rows - 1); m.box((0, y, 0), (wide - .02, .035, .33), "wood", "8a6e54", along="x"); x = -wide / 2 + .15
            while x < wide / 2 - .1:
                if m.rnd.random() < .82: m.prop(m.rnd.choice(goods), (x, y + .02, m.rnd.uniform(-.06, .08)), turn(y=m.rnd.uniform(0, 360)), m.rnd.choice(["8a9a6a", "a86a3a", "6a8a9a", "c8b48a", "9a4a34", "b8a898"]), m.rnd.uniform(.85, 1.25))
                x += m.rnd.uniform(.13, .24)
        m.solid((0, tall / 2, 0), (wide, tall, .36))
def bench(m, c, wide, t=M(), tools=True, vise=True):
    with m.at(move(*c) @ t):
        m.box((0, .88, 0), (wide, .09, .75), "planks", "9a7a58", along="x", bevel=.012); m.box((0, .3, 0), (wide - .24, .04, .58), "planks", "7a6450", along="x"); m.solid((0, .45, 0), (wide, .92, .75))
        for x in (-1, 1):
            for z in (-1, 1): m.box((x * (wide / 2 - .1), .425, z * .28), (.1, .85, .1), "wood", "7a6450")
        if tools:
            if vise: m.box((-wide / 2 + .35, 1., .18), (.16, .16, .3), "iron", "6a7a74", bevel=.03); m.cyl((-wide / 2 + .2, 1., .36), (-wide / 2 + .5, 1., .36), .015, "iron", sides=5)
            m.prop("toolbox", (.2, .93, -.12), turn(y=15)); m.prop("can", (wide / 2 - .3, .93, .1)); m.prop("gear", (wide / 2 - .75, .97, .0), turn(z=90), size=.4); m.box((0, 1.75, -.34), (wide, .95, .03), "planks", "8a7258", along="x")
            for i in range(int(wide * 3)):
                x = -wide / 2 + .2 + i * .32
                if x < wide / 2 - .1: l = m.rnd.uniform(.2, .5); m.beam((x, 2.1, -.3), (x + m.rnd.uniform(-.03, .03), 2.1 - l, -.3), .035, .02, "iron", "b0a898"); m.box((x, 2.1, -.29), (.1, .06, .03), "iron", m.rnd.choice(["a33f2a", "b0a898", "4a5a62"]))
def awning(m, x0, x1, y, out=1.8, drop=.5, color="b98a68", z=0.):
    m.tarp((x0, y, z + .05), (x1, y, z + .05), (x1 - .1, y - drop, z + out), (x0 + .1, y - drop - .1, z + out), .22, color, 2)
    for x in (x0 + .1, x1 - .1): m.beam((x, 0, z + out + .05), (x + .06, y - drop + .12, z + out), .075, color="7a5c40")
def stovepipe(m, c, h, smoke=.8):
    c = V(c); m.tube([c, c + V((0, h, 0))], .12, "rust", "9a8a7a", 9, flange=1.1); m.lathe(c + V((0, h, 0)), (0, 1, 0), [(.24, .06), (.03, .24)], "rust", sides=9); m.note("smoke", move(*(c + V((0, h + .3, 0)))), size=smoke)
def chimney(m, c, h, r=.55, smoke=1.4, color="b0a49a"):
    """An eight-sided brick stack, strapped with iron, its head knocked about."""
    c = V(c)
    with m.at(move(*c)): s = Shell(m, around(8, r), .1); s.wall(-.3, h, "brick", color, inner=None, solid=False, top=False); [course(s, h * q, .1, .05) for q in (.35, .7)]; s.band([(-.05, h - .5), (.08, h - .45), (.08, h - .2), (.14, h - .15), (.14, h + .05), (-.1, h + .05), (-.1, h - .5)], "brick", "988a80"); slab(m, s.loop(-.08), h - .1, "iron", "2a2624", .05); m.solid((0, h / 2, 0), (r * 1.8, h, r * 1.8)); m.note("smoke", move(0, h + .4, 0), size=smoke)
def tank(m, c, r=.9, h=1.6, legs=.7, color="7a8a80"):
    c = V(c); [m.beam(c + V((x * r * .65, -.05, z * r * .65)), c + V((x * r * .6, legs + .04, z * r * .6)), .09, look="iron") for x in (-1, 1) for z in (-1, 1)]; m.lathe(c + V((0, legs, 0)), (0, 1, 0), [(r, 0), (r, h * .3), (r + .04, h * .32), (r + .04, h * .38), (r, h * .4), (r, h), (r * 1.08, h + .02), (r * 1.08, h + .08)] + [(r * math.cos(a), h + .08 + r * .6 * math.sin(a)) for a in (.35, .7, 1.05, 1.35)] + [(.07, h + .08 + r * .6), (.05, h + r * 1.2), (.01, h + r * 1.3)], "plate", color, 20); m.tube([c + V((r * .5, legs + .05, 0)), c + V((r * .5, -.1, 0))], .05, "iron", sides=6)
def boiler(m, c, long=3.6, r=.85, t=M()):
    """An old locomotive boiler, put to work heating something else."""
    with m.at(move(*c) @ t):
        m.lathe((0, r + .35, -long / 2), (0, 0, 1), [(.2, -.12), (r * .8, -.06), (r, .1), (r, long * .33), (r * 1.04, long * .34), (r * 1.04, long * .37), (r, long * .38), (r, long * .8), (r * 1.05, long * .81), (r * 1.05, long), (r * .8, long + .1), (.2, long + .14)], "plate", GREEN, 22)
        for z in (.355, .905): m.lathe((0, r + .35, -long / 2 + long * z - .05), (0, 0, 1), [(r * .98, 0), (r * 1.09, .01), (r * 1.09, .09), (r * .98, .1)], "brass", BRASS, 22, False)
        for i in range(18): a = i * TAU / 18; m.cyl((math.cos(a) * r * .92, r + .35 + math.sin(a) * r * .92, long / 2 - .1), (math.cos(a) * r * .92, r + .35 + math.sin(a) * r * .92, long / 2 + .1), .03, "brass", BRASS, sides=5)
        for z in (-long * .3, long * .3): plate(m, [(-r * .95, -.1), (r * .95, -.1), (r * .7, .55), (-r * .7, .55)], z - .16, z + .16, "stone", BLACK, back=True)
        m.lathe((0, r * 2 + .3, -long * .2), (0, 1, 0), [(.3, 0), (.25, .1), (.25, .5), (.12, .62), (.001, .64)], "brass", BRASS, 14); m.lathe((0, r + .35, long / 2 + .05), (0, 0, 1), [(r * .46, 0), (r * .46, .1), (r * .36, .14)], "iron", "5a544c", 16); m.lathe((0, r + .35, long / 2 + .18), (0, 0, 1), [(r * .3, 0), (r * .3, .03)], "glass", AMBER, 14, glow=1.); m.note("glows", move(0, r + .3, long / 2 + .5), color=AMBER, size=1.5)
        m.tube([(0, r * 2 + .1, long * .3), (0, 4.6, long * .3)], .2, "rust", sides=10, flange=1.2); m.lathe((0, 4.6, long * .3), (0, 1, 0), [(.22, -.1), (.36, .06), (.36, .16), (.05, .34)], "brass", BRONZE, sides=10); m.note("smoke", move(0, 5., long * .3), size=1.1); m.solid((0, r + .3, 0), (r * 2, r * 2 + .6, long + .2)); m.tube([(-r + .1, r + .4, 0), (-r - .35, r + .4, 0), (-r - .35, -.1, 0)], .07, "brass", BRONZE, sides=7)
def scrap(m, s, side, spots): # Sheets screwed over the damage of earlier years, square to the wall.
    for i, (at, y, w, h) in enumerate(spots):
        with m.at(s.frame(side, at, y)): plate(m, slant(w, h, .07), -.02, .045 + .02 * (i % 2), m.rnd.choice(["plate", "corrugated", "plate"]), m.rnd.choice([GREEN, "8a7a62", "9a9484", OXBLOOD]), .01); [m.cyl((x, y2, .03), (x, y2, .085), .022, "brass", BRONZE, sides=5) for x in (-w / 2 + .09, w / 2 - .09) for y2 in [.12 + j * (h - .24) / 3 for j in range(4)]]
def pipes(m, s, side, at, y0, y1, n=3, r=.07, look="brass", color=BRONZE): # A bundle that climbs a wall, held by collars.
    with m.at(s.frame(side, at)):
        for i in range(n): m.tube([((i - (n - 1) / 2) * r * 2.6, y0, r * 1.6), ((i - (n - 1) / 2) * r * 2.6, y1 + i * .1, r * 1.6)], r, look, color, 8)
        for y in (y0 + .6, (y0 + y1) / 2, y1 - .4): m.box((0, y, r * 1.6), (n * r * 2.6 + .12, .09, r * 2.8), "iron", "5f564c", bevel=.02)
# --- what people nail to a house ---
RAGS = ["a8553a", "7a8a92", "b8a888", "6a7a5a", "8a5a68", "c8b48a"]
SHEETS = ["8a7c6c", "9a6a4c", "7a8078", "6f7f76", "8f7258"]
def bare(m, s, side, spots):
    """Where the plaster has come off and the brick shows. (at, y, width and height in quarter metres)"""
    for at, y, w, h in spots:
        n = 13; o = [(math.cos(i * TAU / n) * w * .25 * m.rnd.uniform(.75, 1.1), h * .125 + math.sin(i * TAU / n) * h * .125 * m.rnd.uniform(.8, 1.1)) for i in range(n)]
        with m.at(s.frame(side, at, y)): plate(m, o, -.02, .017, "brick", "a89a90")
def laundry(m, a, b, rags=None):
    a, b = V(a), V(b); long = (b - a).length; m.cable(a, b, .14, .012); side = turn(y=math.degrees(math.atan2(-(b - a).z, (b - a).x))); x = .4
    while x < long - .5:
        w, h = m.rnd.uniform(.4, .75), m.rnd.uniform(.5, .95); k = (x + w / 2) / long; p = a.lerp(b, k) - V((0, .14 * 4 * k * (1 - k) + .01, 0)); f = m.rnd.uniform(.02, .05)
        with m.at(move(*p) @ side): m.sheet(lambda u, v: V(((u - .5) * w, -v * h, math.sin(u * 9) * f * v)), 6, 3, "canvas", m.rnd.choice(rags or RAGS), None, (w, h))
        x += w + m.rnd.uniform(.12, .5)
def shack(m, w, d, h, t=M(), look="corrugated", color="8a7c6c", rise=.45, smoke=True, lit=1.):
    """A room somebody nailed together: tin or boards on a frame, one sloping roof, a pipe for the stove."""
    with m.at(t):
        s = Shell(m, corners(w, d), .06); win = w > 2.4; holes = [H(0, -w * .24 if win else 0, .8, 1.75, .04, "rect", "shut", double=False, ring=.07, wood=m.rnd.choice([OXBLOOD, "6a7a72", "7a6450"]))] + ([H(0, w * .24, .7, .7, .95, "rect", "room", bars="grid", double=False, ring=.07, lit=lit)] if win else []); s.wall(-.05, h, look, color, holes, inner=None, solid=False, top=False, frame=("wood", "7a6450"))
        for x in (-1, 1):
            plate(m, [(-d / 2, h), (d / 2, h), (d / 2, h + rise)] if x > 0 else [(-d / 2, h), (d / 2, h), (-d / 2, h + rise)], -.03, 0, look, color, t=s.frame(1 if x > 0 else 3), back=True)
            for z in (-1, 1): m.box((x * (w / 2 + .01), (h - .05) / 2, z * (d / 2 + .01)), (.11, h + .05, .11), "wood", "7a6450", along="y")
        plate(m, rect(w, rise), -.03, 0, look, color, t=s.frame(2, 0, h), back=True)
        slope = math.degrees(math.atan2(rise, d)); m.box((0, h + rise / 2 + .05, 0), (w + .5, .045, math.hypot(d, rise) + .6), "corrugated", m.rnd.choice(SHEETS), turn(x=slope)); m.solid((0, h / 2, 0), (w, h + rise, d))
        for x, z in ((-w * .3, d * .2), (w * .2, -d * .25)): m.prop("tire" if x < 0 else "brick", (x, h + rise / 2 + .09 - z * rise / d, z), turn(x=slope), size=.8) if x < 0 else m.box((x, h + rise / 2 + .13 - z * rise / d, z), (.4, .12, .2), "stone", "8a8076", turn(x=slope))
        if smoke: stovepipe(m, (w * .33, h * .8, -d * .22), rise + 1.3, .6)
def lean(m, s, side, at, wide, deep, high=2.3):
    """A lean-to against a wall: poles, a tin roof, tarps for sides, and whatever people keep there."""
    with m.at(s.frame(side, at)):
        for x in (-1, 1): m.beam((x * (wide / 2 - .1), -.1, deep), (x * (wide / 2 - .1), high - .1, deep), .09, color="7a6450", solid=True)
        m.beam((-wide / 2, high - .1, deep), (wide / 2, high - .1, deep), .08, color="7a6450"); a = math.degrees(math.atan2(.5, deep)); m.box((0, high + .27, deep / 2 + .1), (wide + .3, .04, math.hypot(deep, .5) + .15), "corrugated", m.rnd.choice(SHEETS), turn(x=a), solid=False)
        m.sheet(lambda u, v: V((-wide / 2 + .1 + math.sin(v * 6 + u * 8) * .03, high - .12 - v * (high - .5) + (1 - u) * .42, .2 + u * (deep - .28))), 8, 6, "canvas", m.rnd.choice(RAGS), None, (deep, high)); m.prop("barrel", (wide / 2 - .55, 0, .6)); m.prop("crate", (-.2, 0, .6), turn(y=m.rnd.uniform(-15, 15)), "8a7a5a"); m.prop("sack", (-.2, .8, .6), size=.8)
def boards(m, s, side, at, y, w, h, n=3):
    """Planks nailed across a window, each a little off level, never through one another."""
    with m.at(s.frame(side, at, y)):
        for i in range(n): m.box((m.rnd.uniform(-.05, .05), h * (i + .5) / n, .115), (w + .42, .2, .035), "planks", m.rnd.choice(["8a7258", "7a6450", "9a8468"]), turn(z=m.rnd.uniform(-5, 5)), along="x")
def H(side, at, w, h, sill, shape="rect", kind="clear", **k): return dict(side=side, at=at, w=w, h=h, sill=sill, shape=shape, kind=kind, **k)

# --- steam: what keeps the slums warm, lit and awake at night ---
def valve(m, c, r=.13, t=M(), color="a33f2a"):
    with m.at(move(*c) @ t): m.cyl((0, 0, -.12), (0, 0, .05), .022, "brass", BRASS, sides=6); m.tube([(math.cos(i * TAU / 12) * r, math.sin(i * TAU / 12) * r, .04) for i in range(13)], .018, "iron", color, 5, 0, False); [m.beam((-math.cos(a) * r, -math.sin(a) * r, .04), (math.cos(a) * r, math.sin(a) * r, .04), .02, .02, "iron", color) for a in (.3, 1.87)]
def dial(m, c, r=.14, t=M(), lit=True):
    with m.at(move(*c) @ t):
        m.lathe((0, 0, -.02), (0, 0, 1), [(r, 0), (r, .08), (r * .84, .1), (r * .82, .07)], "brass", BRASS, 14); m.lathe((0, 0, .045), (0, 0, 1), [(r * .83, 0), (.001, .002)], "glass", "f0dcae", 14, glow=.45 if lit else 0.); a = m.rnd.uniform(-2, 2); m.beam((0, 0, .062), (math.sin(a) * r * .66, math.cos(a) * r * .66, .062), .014, .008, "iron", "3a2420")
def gauges(m, s, side, at, y):
    """A riveted board of dials and valves, fed by pipes from the street."""
    with m.at(s.frame(side, at, y)):
        plate(m, slant(1.3, 1.45, .12), -.02, .06, "plate", m.rnd.choice([GREEN, "8a6a52", "6f6a60"]), .015); [m.cyl((x, h, .05), (x, h, .085), .022, "brass", BRASS, sides=5) for x in (-.56, .56) for h in (.1, .42, .74, 1.06)]
        for x, h, r in ((-.3, 1.08, .19), (.18, 1.14, .13), (.42, .84, .1)): dial(m, (x, h, .07), r)
        for x in (-.36, 0, .36): m.tube([(x, -y - .3, .14), (x, .38 + abs(x) * .4, .14), (x, .38 + abs(x) * .4 + .16, .02)], .045, "brass", m.rnd.choice([BRASS, BRONZE, "a0583a"]), 7, .6); m.lathe((x, .1, .14), (0, 1, 0), [(.075, 0), (.075, .08)], "brass", BRASS, 8); valve(m, (x, .14, .3), .1)
        m.tube([(.52, .3, .02), (.52, .3, .16), (.52, -.05, .16), (.75, -.05, .3)], .035, "rust", sides=6); m.note("smoke", move(.8, 0., .4), size=.35)
def gearwork(m, s, side, at, y, r=.42):
    """Clockwork nailed to a wall, still turning."""
    with m.at(s.frame(side, at, y)):
        m.box((0, 0, .02), (r * 3.6, .12, .08), "iron", "5f564c", bevel=.02)
        for x, h, q, v in ((-r * .82, 0, r, 1.), (r * .72, r * .38, r * .62, -1.6), (r * .72 + .02, -r * .72, r * .4, 2.4)): m.cyl((x, h, -.03), (x, h, .2), .035, "brass", BRASS, sides=8); m.box((x * .6, h * .5, .012), (.1, abs(h) + .12, .06), "iron", "5f564c"); m.note("turns", move(x, h, .13) @ turn(y=90), kind="gear", size=q / .5, speed=v * .5)
def mainpipe(m, s, side, y, r=.13):
    """A steam main bolted along a whole wall: collars, a leaking joint, a wheel to shut it."""
    l = s_end(s, side) - .15
    with m.at(s.frame(side, 0, y)):
        m.tube([(-l, 0, -.1), (-l, 0, r + .14), (l, 0, r + .14), (l, 0, -.1)], r, "rust", m.rnd.choice(["b08a6a", "9a8a7a"]), 10, .8, flange=1.6); k = m.rnd.uniform(-.4, .4) * l; m.lathe((k - .16, 0, r + .14), (1, 0, 0), [(r * 1.5, 0), (r * 1.5, .06), (r * 1.15, .08), (r * 1.15, .24), (r * 1.5, .26), (r * 1.5, .32)], "brass", BRASS, 12); valve(m, (k, 0, r * 2 + .3), .16); m.note("smoke", move(k + .3, r, r + .2), size=.4)
def s_end(s, side): return s.long[s.edges[side]] / 2 - .25
def wall_boiler(m, s, side, at):
    """A house's own boiler, strapped to the wall: rivets, a fire door, dials and a stack."""
    with m.at(s.frame(side, at)):
        r = .62; z = r + .22; m.lathe((0, -.05, z), (0, 1, 0), [(r * 1.12, 0), (r * 1.12, .24), (r, .28), (r, 1.05), (r * 1.05, 1.07), (r * 1.05, 1.15), (r, 1.17), (r, 1.95), (r * .92, 2.12), (r * .6, 2.3), (.2, 2.36), (.17, 2.4)], "plate", m.rnd.choice([GREEN, "8a5a44", "6f6a60"]), 18)
        for h in (.98, 1.84): m.lathe((0, h, z), (0, 1, 0), [(r * .98, 0), (r * 1.09, .01), (r * 1.09, .08), (r * .98, .09)], "brass", BRONZE, 18, False); [m.cyl((math.cos(a) * r * 1.05, h + .045, z + math.sin(a) * r * 1.05), (math.cos(a) * r * 1.13, h + .045, z + math.sin(a) * r * 1.13), .02, "brass", BRASS, sides=5) for a in [i * TAU / 14 for i in range(14)]]
        plate(m, arch(.46, .5), -.06, .06, "iron", "5a544c", .02, move(0, .32, z + r)); plate(m, arch(.26, .26), .03, .075, "glass", AMBER, glow=1., t=move(0, .43, z + r)); m.note("glows", move(0, .55, z + r + .3), color=AMBER, size=1.1); dial(m, (0, 1.45, z + r + .01), .15); valve(m, (.3, 1.35, z + r * .97), .09)
        m.tube([(0, 2.2, z), (0, 3.4, z), (0, 3.7, z), (0, 4.6, z)], .13, "rust", "9a8a7a", 9, flange=1.4); m.lathe((0, 4.6, z), (0, 1, 0), [(.15, -.06), (.27, .06), (.27, .12), (.04, .28)], "rust", sides=9); m.note("smoke", move(0, 4.95, z), size=.9); m.tube([(-.5, .9, z), (-.85, .9, z), (-.85, 1.7, z), (-.85, 1.7, -.1)], .06, "brass", BRASS, 7); m.solid((0, 1.1, z), (1.3, 2.3, 1.3)); [m.box((e * .3, 1.9, .1), (.06, .1, .34), "iron", "5f564c") for e in (-1, 1)]
