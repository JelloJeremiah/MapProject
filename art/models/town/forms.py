"""Whole buildings for towns, grown from rules. The vocabulary (skins with round corners, true openings, pipes, floors people
walk on) is Granvale's own kit in ../granvale; this adds the bigger forms and the rules that put them together.
A building is never one box: it is a plan with cut or round corners, storeys that differ in depth, and a crown.
Run through build.py."""
import sys, os
HERE = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, os.path.join(HERE, "..", "granvale"))
from rooms import *
import kit
F, R, B, L = 0, 1, 2, 3 # Sides of a four-cornered plan.

def plan_of(w, d, front=("", 0), back=("", 0)):
    """The same outline, k metres further in."""
    def shrink(c, k): return (c[0], max(.25, c[1] - k * .35)) if c[0] else c
    return lambda k=0.: corners(w - 2 * k, d - 2 * k, shrink(front, k), shrink(back, k))
def long_of(s, side): return s.long[s.edges[side]]
def bays(s, side, wide, n=None, edge=.5):
    """Middles of evenly spaced places along a wall."""
    l = long_of(s, side) - 2 * edge; n = n or max(1, int(l / wide)); return [(-l / 2 + l * (i + .5) / n) for i in range(n)]
def ledge(s, y, out=.22, h=.34, look="stone", color="b4a894", gaps=()):
    """A cornice in steps, thrown forward."""
    s.band([(-.05, y), (out * .3, y), (out * .3, y + h * .3), (out * .65, y + h * .42), (out * .65, y + h * .62), (out, y + h * .72), (out, y + h), (-.05, y + h + .05)], look, color, gaps)
def brackets(m, s, side, y, step=1.1, out=.3, h=.45, look="wood", color=TIMBER, w=.13):
    for x in bays(s, side, step, edge=.15):
        with m.at(s.frame(side, x, y)): m.put([(-w / 2, 0, -.05), (w / 2, 0, -.05), (w / 2, 0, out), (-w / 2, 0, out), (-w / 2, -h, -.05), (w / 2, -h, -.05), (w / 2, -h * .55, out * .35), (-w / 2, -h * .55, out * .35)],
            [(3, 2, 1, 0), (0, 4, 7, 3), (1, 2, 6, 5), (7, 6, 2, 3), (4, 5, 6, 7)], [[(0, 0), (.1, 0), (.1, .2), (0, .2)]] * 5, look, color)
def mansard(m, s, y, h=2.2, inn=.95, look="slate", color="8a8f98", ridge=("copper", "7fa695")):
    """A steep roof that is a storey itself, flat on top, with a metal ridge around it. Returns the height of its flat top."""
    pts = [(.26, y), (.26, y + .1), (.05, y + .3), (-inn * .45, y + h * .55), (-inn, y + h)]
    s.band(pts, look, color, vary=.02); s.band([(-inn - .12, y + h - .06), (-inn + .1, y + h - .1), (-inn + .14, y + h + .1), (-inn - .12, y + h + .14)], *ridge)
    slab(m, s.loop(-inn - .02), y + h + .04, ridge[0], ridge[1], .1); q = [V(p[:2]) for p in s.plan]; w, d = max(p.x for p in q) * 2, max(p.y for p in q) * 2
    m.solid((0, y + h * .5, 0), (w - inn, h, d - inn)); return y + h + .06
def dormer(m, s, side, at, y, w=1.15, h=1.65, deep=1.5, inn=.35, wall=("plaster", "cfc2a8"), roof=("copper", "7fa695"), lit=-1.):
    """A window in a steep roof, under a little round roof of its own."""
    with m.at(s.frame(side, at, y, -inn)):
        o = arch(w, h, w * .5, 10); hole = arch(w - .34, h - .3, (w - .34) * .5, 10); m.box((0, h * .36, -deep / 2 - .02), (w - .02, h * .72, deep), *wall)
        ring(m, [(x, a + .1) for x, a in hole], True, -.02, .2, -.1, .07, *wall); m.note("windows", move(0, .1 + (h - .3) / 2, -.03), size=[w - .34, h - .3], clear=False, lit=lit, bare=True)
        m.box((0, .1 + (h - .3) / 2, -.12), (w - .3, h - .3, .04), "iron", "2a2624"); m.box((0, .1 + (h - .3) / 2, .0), (.045, h - .3, .05), "wood", "e0d6c2"); m.box((0, h * .45, .0), (w - .34, .045, .05), "wood", "e0d6c2")
        m.box((0, .05, .06), (w + .22, .1, .26), "stone", "c0b4a0")
        n = 10; r = w / 2 + .12; c = h - w / 2 + .02
        m.sheet(lambda u, v: V((-math.cos(math.pi * u) * r, c + math.sin(math.pi * u) * r, .14 - v * (deep + .3))), n, 2, *roof); plate(m, [(math.cos(math.pi * i / n) * r, c + math.sin(math.pi * i / n) * r) for i in range(n + 1)] + [(math.cos(math.pi * i / n) * (r - .13), c + math.sin(math.pi * i / n) * (r - .13)) for i in range(n, -1, -1)], -.02, .15, *roof)
def oriel(m, s, side, at, y, w=2.1, h=2.5, out=.85, wall=("wood", "6a4a3a"), foot=("copper", "7fa695"), storeys=1, lit=-1.):
    """A bay that hangs on a wall, glazed on three sides, on a foot that tapers away."""
    with m.at(s.frame(side, at, y, out / 2 - .2)):
        p = [(-w / 2, out / 2, "c", .5), (w / 2, out / 2, "c", .5), (w / 2, -out / 2 - .15, "", 0), (-w / 2, -out / 2 - .15, "", 0)]; o = Shell(m, p, .12)
        for k in range(storeys):
            a = k * h; n = [H(0, x, .62 if w > 1.9 else .9, h - 1., a + .62, "rect", "room", ring=.07, lit=lit, bars="grid") for x in ((-.36, .36) if w > 1.9 else (0,))]; o.wall(a, a + h, *wall, n, inner=None, top=False, solid=False, frame=wall)
            o.band([(-.03, a + h - .16), (.07, a + h - .13), (.13, a + h), (-.03, a + h + .04)], *foot); o.band([(-.03, a + .08), (.04, a + .1), (.04, a + .46), (-.03, a + .48)], wall[0], wall[1], vary=.02)
            for e in (-1, 1): # Slanted panes at the corners.
                q = V((e * (w / 2 - .25), 0, out / 2 - .25)); m.note("windows", move(q.x + e * .03, a + .62 + (h - 1.) / 2, q.z + .03) @ turn(y=45 * e), size=[.44, h - 1.], clear=False, lit=lit, bare=True)
        t = storeys * h; o.band([(.12, t), (.12, t + .05), (-.3, t + .42), (-.42, t + .46)], *foot); slab(m, o.loop(-.4), t + .47, *foot, .06)
        o.band([(-.45, -.62), (-.32, -.6), (-.12, -.3), (.05, -.12), (.05, .06), (-.03, .08)], *foot); slab(m, o.loop(-.03), .02, *foot, .05); m.solid((0, t / 2, 0), (w, t, out))
def dome(m, y, r, color="7fa695", high=1.05, look="copper", ribs=8):
    n = 9; prof = [(r * 1.1, 0), (r * 1.14, r * .1), (r * 1.02, r * .16), (r, r * .34)] + [(r * math.cos(a) ** .8, r * .34 + r * high * math.sin(a)) for a in [i * math.pi / 2 / n for i in range(1, n)]] + [(r * .13, r * (.36 + high)), (r * .13, r * (.58 + high)), (r * .2, r * (.6 + high)), (r * .05, r * (.74 + high)), (.02, r * (1.35 + high))]
    m.lathe((0, y, 0), (0, 1, 0), prof, look, color, 24)
    for i in range(ribs):
        a = i * TAU / ribs; pts = [(math.cos(a) * q * 1.01, y + h, math.sin(a) * q * 1.01) for q, h in prof[3:3 + n]]; m.tube(pts, r * .035, look, color, 5, 0, False)
def turret(m, s, corner, y0, y1, r=1.35, wall=("brick", "b08a78"), trim=("stone", "c0b4a0"), roof="7fa695", lit=-1., foot=True):
    """A round tower grown out of a corner, under a dome."""
    x, z = s.plan[corner][:2]; k = .8; x -= math.copysign(r * .28, x); z -= math.copysign(r * .28, z)
    with m.at(move(x, 0, z) @ turn(y=math.degrees(math.atan2(x, z)))):
        t = Shell(m, around(8, r), .2); h = y1 - y0; n = max(1, round(h / 3.1)); holes = [H(q, 0, .72, 1.6, y0 + h * i / n + .85, "arch", "room", ring=.09, bars="grid", lit=lit) for i in range(n) for q in (0, 1, 7)]
        t.wall(y0, y1, *wall, holes, inner=None, top=False, frame=trim)
        if foot: t.band([(-r * .8, y0 - r * 1.1), (-r * .5, y0 - r * .8), (-r * .12, y0 - .25), (.08, y0 - .1), (.08, y0 + .1), (-.04, y0 + .14)], *trim)
        for i in range(1, n + 1): ledge(t, y0 + h * i / n - .3, .16 if i < n else .3, .3, *trim)
        dome(m, y1, r * .98, roof)
def loggia(m, s, side, y, n=None, tall=2.9, look=("iron", "5a5650"), deep=1.4):
    """An iron gallery along a front: thin columns, a floor and a rail."""
    l = long_of(s, side)
    with m.at(s.frame(side, 0, y)):
        m.box((0, tall, deep / 2), (l, .12, deep), "planks", "86705a", along="x", solid=True); m.box((0, tall - .12, deep - .06), (l, .16, .1), *look)
        n = n or max(2, round(l / 2.3))
        for i in range(n + 1):
            x = -l / 2 + .1 + (l - .2) * i / n; m.lathe((x, -.1, deep - .1), (0, 1, 0), [(.13, 0), (.13, .16), (.065, .24), (.055, tall - .4), (.1, tall - .3), (.12, tall - .14)], *look, 8); m.solid((x, tall / 2, deep - .1), (.16, tall, .16))
            for e in ((-1, 1) if 0 < i < n else ((1,) if i == 0 else (-1,))): m.tube([(x, tall - .7, deep - .1), (x + e * .16, tall - .42, deep - .1), (x + e * .5, tall - .2, deep - .1)], .025, *look, 5, .2)
        m.rail((-l / 2 + .05, tall + .06, deep - .06), (l / 2 - .05, tall + .06, deep - .06), "iron", "5a5650"); [m.rail((e * (l / 2 - .05), tall + .06, .1), (e * (l / 2 - .05), tall + .06, deep - .06), "iron", "5a5650") for e in (-1, 1)]
def sawtooth(m, w, d, y, n=3, rise=1.7, wall=("brick", "b08a78"), roof="8a7c6c"):
    """The roof of a works: steep glass to one side, a long slope of tin to the other."""
    p = w / n
    for i in range(n):
        x0 = -w / 2 + p * i; a = math.degrees(math.atan2(rise, p)); l = math.hypot(p, rise)
        m.box((x0 + p / 2 + .06, y + rise / 2 + .05, 0), (l + .12, .06, d + .4), "corrugated", roof, turn(z=-a), cell=1.2)
        for e in (-1, 1): m.put([(x0, y - .05, e * d / 2), (x0 + p, y - .05, e * d / 2), (x0, y + rise, e * d / 2)], [(0, 1, 2) if e > 0 else (2, 1, 0)], [[(0, 0), (p * .5, 0), (0, rise * .5)] if e > 0 else [(0, rise * .5), (p * .5, 0), (0, 0)]], *wall)
        k = max(2, round(d / 1.5)); m.box((x0 + .03, y + rise / 2, 0), (.05, rise, d), "iron", "3a3632")
        for j in range(k): c = -d / 2 + d * (j + .5) / k; m.note("windows", move(x0 - .02, y + rise * .5, c) @ turn(y=-90), size=[d / k - .12, rise - .3], clear=False, lit=.5, bare=True); m.box((x0 - .03, y + rise / 2, -d / 2 + d * j / k), (.09, rise, .08), "iron", IRON)
        m.box((x0 - .02, y + rise + .06, 0), (.22, .1, d + .4), "iron", IRON); m.solid((x0 + p / 2, y + rise * .35, 0), (p, rise * .7, d))
def room_in(m, s, y, tall, floor=("planks", "8a7a6a"), goods="home"):
    """What is on a ground floor people can enter. Things stand along the back wall, out of the way of the door."""
    s.slab(y + .1, *floor, .3, under=("stone", BLACK)); q = [V(p[:2]) for p in s.plan]; w, d = max(p.x for p in q), max(p.y for p in q); k = s.thick + .3
    if goods == "shop": shelves(m, (-w * .45, y + .1, -d + k + .05), min(2.2, w * .8)); bench(m, (w * .35, y + .1, -d * .25), min(2., w * .7), tools=False)
    elif goods == "works": bench(m, (0, y + .1, -d + k + .2), min(3.4, w * 1.2)); m.prop("barrel", (w - k - .4, y + .1, -d + k + .4)); m.prop("crate", (-w + k + .6, y + .1, -d + k + .5), turn(y=12), "8a7a5a")
    else: bench(m, (w * .4, y + .1, -d + k + .25), 1.6, tools=False); shelves(m, (-w * .45, y + .1, -d + k + .05), min(1.6, w * .7), rows=3)
    m.lampshade((0, y + tall - .75, 0), .2, power=1.1, reach=7.)
def sign(m, s, side, at, y, w=2.6, h=.55, color="7c4236", look="plate"):
    with m.at(s.frame(side, at, y)): plate(m, slant(w, h, .1), -.02, .12, look, color, .02); ring(m, slant(w - .16, h - .16, .07), True, -.02, .03, .1, .14); [m.beam((e * w * .38, h + .02, .05), (e * w * .38, h + .4, -.02), .03, look="iron") for e in (-1, 1)]
def lantern(m, s, side, at, y, color=WARM, power=1.1):
    """A lamp on a curled arm beside a door."""
    with m.at(s.frame(side, at, y)): m.tube([(0, 0, 0), (0, .12, .34), (0, -.02, .5)], .022, "brass", BRASS, 6, .15); m.lathe((0, -.36, .5), (0, 1, 0), [(.05, 0), (.11, .04), (.13, .26), (.16, .28), (.05, .38)], "brass", BRONZE, 6); m.lathe((0, -.31, .5), (0, 1, 0), [(.1, 0), (.118, .2)], "glass", color, 6, True, glow=1.); m.note("glows", move(0, -.2, .5), color=color, size=.8); m.lamp((0, -.3, .75), color, power, 6.5)
def ladder(m, s, side, at, y0, y1):
    with m.at(s.frame(side, at)): [m.box((e * .24, (y0 + y1) / 2, .22), (.05, y1 - y0, .05), "iron", IRON) for e in (-1, 1)]; [m.cyl((-.24, y0 + .3 * i, .22), (.24, y0 + .3 * i, .22), .016, "iron", IRON, sides=5) for i in range(1, int((y1 - y0) / .3))]
def fire_escape(m, s, side, at, y, storeys, tall):
    """Iron landings zigzagging up a wall."""
    with m.at(s.frame(side, at)):
        for k in range(1, storeys): 
            h = y + k * tall; m.box((0, h, .62), (3., .06, 1.1), "iron", "4f4a44"); m.rail((-1.48, h, 1.15), (1.48, h, 1.15), "iron", "5a5650", False); [m.beam((e * 1.3, h - .9, .02), (e * 1.3, h - .04, 1.05), .05, look="iron") for e in (-1, 1)]
            if k > 1: m.box((0, h - tall / 2, .85), (.5, .06, math.hypot(tall, 2.2)), "iron", "4f4a44", turn(y=90 if k % 2 else -90) @ turn(x=-math.degrees(math.atan2(tall, 2.2))))
