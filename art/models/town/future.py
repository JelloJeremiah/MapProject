"""The bright quarter: white shells with round corners, floors that glide past one another, bands of glass between them, copper
fins against the sun and gardens on the roofs. Built by people who have machines to do it, in a world that still loves brass."""
from forms import *
SHELL = ["e6e2d8", "dcdcd8", "e8dcc8", "d4dadc"]; ACCENT = ["b0703a", "3f7a7c", "a8894f", "8a4a3a"]; DARK = "77828a"
def lip(s, y, t=.42, out=.5, color="e6e2d8"):
    """The edge of a floor: thick, white and rounded."""
    s.band([(-.1, y - .02), (out * .75, y), (out * .97, y + t * .2), (out, y + t * .5), (out * .97, y + t * .8), (out * .75, y + t), (-.1, y + t + .02)], "shell", color, vary=.01); slab(s.m, s.loop(.0), y + t, "shell", color, t * .9, vary=.01)
import walls
walls.BLACK = "b4b2aa" # Sills and steps, sooty stone in other towns.
def lantern(m, s, side, at, y, color="ffe2b0"):
    with m.at(s.frame(side, at, y)): m.box((0, 0, .05), (.09, .5, .05), "glass", color, glow=1.); m.note("glows", move(0, 0, .16), color=color, size=.7)
def plinth(s, y0, y1, gaps=()): s.band([(-.05, y0), (.1, y0), (.1, y1 - .06), (.04, y1), (-.05, y1)], "shell", "b4b2aa", gaps)
def glazed(m, s, y, tall, color=DARK, skip=(), lit=None, ground=False, holes=()):
    """A storey of glass between slim posts; round corners stay solid."""
    hs = list(holes); r = m.rnd
    for side in range(len(s.plan)):
        l = long_of(s, side)
        if side in skip or l < 1.2: continue
        n = max(1, round(l / 2.)); w = (l - .3) / n
        for i in range(n):
            x = -l / 2 + .15 + w * (i + .5)
            if any(h["side"] == side and abs(h["at"] - x) < (h["w"] + w) / 2 for h in holes): continue
            hs.append(H(side, x, w - .16, tall - .85, .5 + y, "rect", "clear" if ground else "room", ring=.05, lit=r.choice([-1., -1., 1., 0.]) if lit is None else lit))
    s.wall(y, y + tall, "shell", color, hs, inner=("shell", "d8d2c4") if ground else None, top=False, frame=("brass", "5e5c5a"), solid=True); return hs
def fins(m, s, side, y0, y1, step=.55, out=.42, color="b0703a", share=(0., 1.)):
    l = long_of(s, side) - .3; n = int(l / step)
    for i in range(n):
        if share[0] <= (i + .5) / n <= share[1]:
            with m.at(s.frame(side, -l / 2 + l * (i + .5) / n)): m.box((0, (y0 + y1) / 2, out / 2 + .06), (.06, y1 - y0, out), "copper", color, turn(y=24), vary=.05)
def garden(m, s, y, w, d, n=5):
    r = m.rnd
    for x, z, a, b in ((-w * .32, d * .3, w * .3, .7), (w * .3, -d * .26, .8, d * .36)):
        m.box((x, y + .25, z), (a, .5, b), "shell", "cfc8ba", bevel=.05); m.box((x, y + .47, z), (a - .14, .1, b - .14), "stone", "4a4034")
        for _ in range(n): m.ball((x + r.uniform(-.42, .42) * a, y + .66 + r.uniform(0, .18), z + r.uniform(-.38, .38) * b), r.uniform(.26, .5), "leaf", r.choice(["6f8f4a", "5f8a56", "88984a"]), 9, .85)
def mast(m, x, y, z, h=4.):
    m.lathe((x, y, z), (0, 1, 0), [(.16, 0), (.12, .3), (.05, h * .4), (.03, h)], "shell", "d8d4cc", 8); [m.lathe((x, y + h * q, z), (0, 1, 0), [(.001, -.05), (a, 0), (.001, .05)], "brass", BRASS, 14, False) for q, a in ((.55, .5), (.68, .34), (.8, .2))]; m.ball((x, y + h, z), .07, "glass", TEAL, 6, glow=1.); m.note("glows", move(x, y + h, z), color=TEAL, size=.7)
def strip(m, s, side, at, y, w, color="ffe2b0"):
    with m.at(s.frame(side, at, y)): m.box((0, 0, .06), (w, .05, .08), "glass", color, glow=.8)
def villa(name, seed, w, d, up, goods="home", rad=1.8, crown="garden", shift=.9):
    """Floors that slide past one another, each a tray with a glass room on it."""
    m = Model(name, seed); r = m.rnd; shell = r.choice(SHELL); accent = r.choice(ACCENT); G = 3.5; T = 3.05; p = plan_of(w, d, ("r", rad), ("r", rad * .7)); s = Shell(m, p(.35), .3); l = long_of(s, F); door = -l / 2 + 1.
    glazed(m, s, 0, G, r.choice([DARK, "6a5f52"]), skip=(L,), ground=True, holes=[H(F, door if goods == "home" else 0., 1.35, 2.5, .1, "rect", "door", ring=.09)]); plinth(s, -1.2, .34, [(F, door if goods == "home" else 0., 1.8)]); room_in(m, s, 0, G, ("concrete", "c8c2b4"), goods); y = G; strip(m, s, F, door if goods == "home" else 0., 2.86, 1.6)
    dx = dz = 0.; a = r.choice([-1, 1]); last = None
    for k in range(up):
        in_ = [-.25, .25, .7, 1.3][k]; dx, dz = (a * shift * (.6 if k % 2 == 0 else -.5), shift * (.45 if k % 2 == 0 else -.25))
        with m.at(move(dx, 0, dz)):
            e = Shell(m, p(in_), .2); lip(e, y, .44, .34, shell); t = Shell(m, p(in_ + .22), .2); glazed(m, t, y + .44, T - .44, DARK if k % 2 else "7a8a8c", skip=(L,) if a > 0 else (R,))
            blind = L if a > 0 else R
            with m.at(t.frame(blind, 0)): b = long_of(t, blind); plate(m, slant(b + .3, T - .3, .35), -.04, .16, "shell", shell, .05, move(0, y + .36, 0)); m.box((0, y + T * .55, .2), (b * .7, .08, .1), "copper", accent)
            fins(m, t, F, y + .46, y + T - .04, color=accent, share=((.0, .42) if a > 0 else (.58, 1.)) if k % 2 == 0 else ((.6, 1.) if a > 0 else (0., .4)))
            if k == 0: strip(m, e, F, 0, y - .04, long_of(e, F) * .7)
        last = (e, in_, dx, dz); y += T
    e, in_, dx, dz = last
    with m.at(move(dx, 0, dz)):
        top = Shell(m, p(in_), .2); lip(top, y, .4, .5, shell); y += .4; q = [V(c[:2]) for c in p(in_)]; cw, cd = max(c.x for c in q) * 2, max(c.y for c in q) * 2; m.solid((0, y - .2, 0), (cw, .4, cd))
        if crown == "garden": garden(m, top, y, cw, cd); [m.rail((-cw * .42, y, z), (cw * .42, y, z), "brass", "a8946a", False) for z in (cd * .47,)]; mast(m, cw * .3, y, cd * .05, 3.4)
        elif crown == "dome": m.lathe((cw * .12, y, -cd * .06), (0, 1, 0), [(cw * .3, 0), (cw * .31, .12), (cw * .29, .2)], "brass", BRASS, 28); m.lathe((cw * .12, y + .16, -cd * .06), (0, 1, 0), [(cw * .285 * math.cos(i * math.pi / 14), cw * .24 * math.sin(i * math.pi / 14)) for i in range(7)] + [(.01, cw * .24)], "pane", "9fc4c8", 28); [m.tube([(cw * .12 + math.cos(g) * cw * .287 * math.cos(i * math.pi / 14), y + .16 + cw * .242 * math.sin(i * math.pi / 14), -cd * .06 + math.sin(g) * cw * .287 * math.cos(i * math.pi / 14)) for i in range(8)], .035, "brass", BRASS, 5, 0, False) for g in [i * TAU / 10 for i in range(10)]]; garden(m, top, y, cw, cd, 3)
        else: # Sails that drink the sun.
            for i in range(3):
                with m.at(move(-cw * .28 + i * cw * .28, y + .75, -cd * .1) @ turn(x=28)): m.box((0, 0, 0), (cw * .25, .06, cd * .5), "pane", "4a6a8a", bevel=.02); m.box((0, -.05, 0), (cw * .26, .05, cd * .52), "brass", "8f7a58"); m.cyl((0, -.9, 0), (0, -.04, 0), .06, "shell", "d0ccc4", sides=8)
            mast(m, cw * .36, y, -cd * .34, 4.4)
    lantern(m, s, F, (door if goods == "home" else 0.) + 1.15, 2.4, "ffe2b0"); return m
def spire(name, seed, r0=3.2, up=4, goods="home"):
    """A round tower of trays, each a little smaller, around a white stem."""
    m = Model(name, seed); r = m.rnd; shell = r.choice(SHELL); accent = r.choice(ACCENT); s = Shell(m, around(14, r0 * .86), .28); y = 3.6; side = 2 * r0 * .86 * math.tan(math.pi / 14)
    s.wall(0, y, "shell", DARK, [H(0, 0, 1.1, 2.4, .1, "rect", "door", ring=.07)] + [H(k, 0, side - .3, 2.5, .6, "rect", "clear", ring=.05) for k in (2, 3, 4, 10, 11, 12)], inner=("shell", "d8d2c4"), top=False, frame=("brass", "5e5c5a")); plinth(s, -1.2, .34, [(0, 0, 1.3)]); room_in(m, s, 0, 3.6, ("concrete", "c8c2b4"), "none")
    for k in range(up):
        q = r0 * (1.12 - .13 * k); e = Shell(m, around(28, q), .2); lip(e, y, .42, .34, shell); t = Shell(m, around(14, q - .3), .18); w = 2 * (q - .3) * math.tan(math.pi / 14); busy = [i for i in range(14) if (i + k * 3) % 14 < 11]
        t.wall(y + .42, y + 3., "shell", "7a8a8c", [H(i, 0, w - .2, 1.75, y + .85, "rect", "room", ring=.045, lit=r.choice([-1., -1., 1., 0.])) for i in busy], inner=None, top=False, frame=("brass", "5e5c5a"))
        for i in range(14):
            if i not in busy:
                with m.at(t.frame(i, 0)): m.box((0, y + 1.7, .12), (w * .8, 2.4, .1), "copper", accent, bevel=.03)
        y += 3.
    q = r0 * (1.1 - .13 * up); e = Shell(m, around(28, q), .2); lip(e, y, .4, .55, shell); m.solid((0, y / 2 + 1.8, 0), (r0 * 1.7, y - 3.8, r0 * 1.7)); y += .4
    m.lathe((0, y, 0), (0, 1, 0), [(q * .62, 0), (q * .6, .1), (q * .5, .9), (q * .28, 1.5), (q * .1, 2.1), (.06, 3.2)], "shell", shell, 24); m.lathe((0, y + .3, 0), (0, 1, 0), [(q * .59, 0), (q * .64, .05), (q * .59, .1)], "brass", BRASS, 24, False); mast(m, 0, y + 2.6, 0, 4.2); lantern(m, s, 1, 0, 2.4, "ffe2b0"); return m
def station(name, seed, w=13., d=9.):
    """A hall under one great curved roof, open to the street along its whole front."""
    m = Model(name, seed); r = m.rnd; shell = "e8e4da"; s = Shell(m, plan_of(w, d, ("r", 2.4), ("r", 2.))(), .35); T = 4.6
    glazed(m, s, 0, T, "6a6258", ground=True, holes=[H(F, 0, 2.6, 3.3, .1, "rect", "gate", ring=.12)], skip=(B,)); plinth(s, -1.2, .34, [(F, 0, 3.1)]); room_in(m, s, 0, T, ("concrete", "c8c2b4"), "works"); strip(m, s, F, 0, 3.8, 5.)
    n, k = 20, 10; f = lambda u, v, o: V(((u - .5) * (w + 3.2 - 1.6 * abs(v - .5)), T + .1 + o + 2.7 * math.sin(math.pi * u) ** .8 * (.72 + .5 * v) + .9 * (v - .4), (v - .5) * (d + 3.4) + math.sin(math.pi * u) * 1.1 * v))
    m.sheet(lambda u, v: f(u, 1 - v, .26), n, k, "shell", shell, None, (w * 1.2, d * 1.2)); m.sheet(lambda u, v: f(u, v, 0.), n, k, "planks", "b08a5a", None, (w * 1.2, d * 1.2))
    for v, e in ((0., -1), (1., 1)): c = [[f(i / n, v, o) + V((0, 0, e * .0)) for o in (0., .26)] for i in range(n + 1)]; [m.put([a[0], b[0], b[1], a[1]], [(0, 1, 2, 3) if e > 0 else (3, 2, 1, 0)], [[(0, 0), (.3, 0), (.3, .1), (0, .1)]], "shell", shell, vary=0) for a, b in zip(c, c[1:])]
    for u, e in ((0., -1), (1., 1)): c = [[f(u, i / k, o) for o in (0., .26)] for i in range(k + 1)]; [m.put([a[0], b[0], b[1], a[1]], [(0, 1, 2, 3) if e < 0 else (3, 2, 1, 0)], [[(0, 0), (.3, 0), (.3, .1), (0, .1)]], "shell", shell, vary=0) for a, b in zip(c, c[1:])]
    t = Shell(m, plan_of(w - .5, d - .5, ("r", 2.2), ("r", 1.8))(), .15); t.wall(T, T + 1.15, "shell", DARK, [], inner=None, top=False); m.solid((0, T + 1.6, 0), (w, 2.6, d))
    for e in (-1, 1): # Ribs that carry the roof and stand out in front.
        m.tube([(e * (w / 2 + .5), -.2, d / 2 + 1.1), (e * (w / 2 + .3), 2.4, d / 2 + .9), (e * (w * .3), T + 1.5, d / 2 + .7)], .17, "shell", shell, 12, 1.6); m.solid((e * (w / 2 + .4), 1.3, d / 2 + 1.), (.4, 2.8, .4))
    fins(m, s, R, .4, T - .1, .5, .4, "b0703a"); fins(m, s, L, .4, T - .1, .5, .4, "b0703a"); mast(m, -w * .36, T + 1.6, -d * .2, 7.); return m
villa("small_0", 111, 7., 6.2, 1, rad=1.6); villa("small_1", 112, 6.8, 6.4, 1, rad=2.2, crown="sails"); spire("small_2", 113, 2.8, 2)
villa("home_0", 121, 7.8, 6.8, 2, crown="garden"); villa("home_1", 122, 7.4, 7., 2, rad=2.4, crown="sails"); spire("home_2", 123, 3.2, 4); villa("home_3", 124, 7.6, 7.2, 3, rad=1.4, crown="dome")
villa("shop_0", 131, 9.8, 7.6, 2, "shop", 2.2, "dome"); villa("shop_1", 132, 9.2, 7.4, 1, "shop", 2.8, "garden"); villa("large_0", 141, 11.8, 8.4, 4, "shop", 2.4, "garden", 1.2); station("works_0", 151); spire("works_1", 152, 4., 5)
