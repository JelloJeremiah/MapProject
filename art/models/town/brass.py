"""The brass quarter: where the money from the works went. Tall brick and pale stone, steep slate, green copper, much glass."""
from forms import *
WALLS = [("brick", "b88a74"), ("brick", "a87c6c"), ("blocks", "cfc2a8"), ("plaster", "c8b694"), ("plaster", "b4bcae")]; COPPER = ["7fa695", "8aae9a", "78998c"]; JOINERY = ["4a5f58", "5a3a34", "37485a", "6a4a34"]; PALE = ("stone", "d0c4ae")
def house(name, seed, w, d, up, front=("r", 1.4), tower=None, bay=True, goods="home", gallery=False):
    m = Model(name, seed); r = m.rnd; p = plan_of(w, d, front, ("", 0)); wall = r.choice(WALLS); wood = ("wood", r.choice(JOINERY)); green = r.choice(COPPER); G = 3.7; T = 3.2; s = Shell(m, p(), .32); at = bays(s, F, 1.95); mid = len(at) // 2 if goods != "home" else r.choice([0, len(at) - 1])
    holes = [H(F, x, 1.3, 2.75, .1, "arch", "door", leaf=2.15, double=True) if i == mid else H(F, x, 1.55 if goods == "home" else 1.8, 2.1 if goods == "home" else 2.45, .75 if goods == "home" else .5, "arch", "clear", bars="sun", more=(.5,), double=True) for i, x in enumerate(at)]
    for q in (R, B, L): holes += [H(q, x, 1.05, 1.8, 1., "arch", "clear", bars="grid") for x in bays(s, q, 2.8)]
    base = ("blocks", "bfb29a") if wall[0] != "blocks" else ("blocks", "b4a68c"); s.wall(0, G, *base, holes, top=False, frame=wood); plinth(s, -1.2, .55, feet(holes)); room_in(m, s, 0, G, goods=goods); ledge(s, G - .3, .3, .42, *PALE); [lantern(m, s, F, at[mid] + e * 1.0, 2.6) for e in (-1, 1)]
    if goods != "home": sign(m, s, F, 0, G - .72, min(4., w * .5), .42, wood[1], "wood")
    t = Shell(m, p(.06), .24); y = G; hs = []; busy = at[len(at) // 2] if bay and len(at) > 1 and not gallery else None
    for k in range(up):
        for q in range(4):
            for x in bays(t, q, 1.75 if q == F else 2.4, edge=.35):
                if q == F and busy is not None and abs(x - busy) < .4: continue
                hs.append(H(q, x, 1.05, 1.95 if k == 0 else 1.7, y + .7, "arch" if k % 2 == 0 else "rect", "room", bars="grid", lit=r.choice([-1., -1., 1., 0.]), more=(.35,) if k % 2 == 0 else (), double=k == 0))
        y += T
    t.wall(G, y, *wall, hs, inner=None, top=False, frame=("wood", "e0d6c2")); t.slab(y + .1, "planks", "7a6450", .14, solid=False); [ledge(t, G + T * k - .22, .14, .26, *PALE) for k in range(1, up)]; ledge(t, y - .35, .5, .6, *PALE); [brackets(m, t, q, y - .2, .9, .4, .5, *PALE) for q in range(4)]
    for q in range(4): # Dressed stone up the ends of each wall.
        for e in (-1, 1):
            for i in range(int((y - G - .5) / .42)):
                with m.at(t.frame(q, e * (long_of(t, q) / 2 - (.2 if i % 2 else .14)), G + .22 + i * .42)): m.box((0, .16, .02), (.4 if i % 2 else .28, .33, .08), *PALE, bevel=.015, vary=.05)
    if busy is not None: oriel(m, t, F, busy, G + .55, 2.2, T - .35, .9, wood, ("copper", green), min(2, up), 1.)
    if gallery: loggia(m, s, F, 0, tall=3.75)
    top = mansard(m, t, y + .24, 2.5, 1., "slate", r.choice(["8a8f98", "7c8490", "98908c"]), ("copper", green)); [dormer(m, t, q, x, y + .62, roof=("copper", green)) for q in range(4) for x in bays(t, q, 2.3, edge=.9)]
    if tower is not None: turret(m, t, tower, G + 1.1, y + 2.2, 1.45, wall, PALE, green)
    with m.at(move(w * .22, 0, -d * .16)): m.box((0, top + .7, 0), (1.5, 1.6, .7), wall[0], wall[1]); m.box((0, top + 1.54, 0), (1.7, .14, .9), *PALE); [m.lathe((x, top + 1.6, 0), (0, 1, 0), [(.17, 0), (.13, .1), (.12, .55), (.16, .58), (.16, .66), (.11, .67)], "brick", "b0705a", 10) for x in (-.45, 0, .45)]; m.note("smoke", move(0, top + 2.5, 0), size=.7)
    q = [V(a[:2]) for a in p(1.15)]; cw, cd = max(a.x for a in q), max(a.y for a in q); [m.lathe((x * cw, top, z * cd), (0, 1, 0), [(.07, 0), (.03, .12), (.03, .5), (.07, .56), (.01, .85)], "brass", BRASS, 8) for x in (-1, 1) for z in (-1, 1)]
    pipes(m, s, L, long_of(s, L) * .42, .1, y - .3, 1, .06, "copper", green); return m
def hall(name, seed, w=13., d=9.):
    """The hall of the quarter: a nave of iron and glass behind a stone front, and a clock tower."""
    m = Model(name, seed); r = m.rnd; green = r.choice(COPPER); wall = ("blocks", "cfc2a8"); s = Shell(m, corners(w, d), .4); T = 5.2; at = bays(s, F, 2.7); mid = len(at) // 2; wood = ("wood", "4a5f58")
    holes = [H(F, x, 1.9, 3.9, .1, "arch", "door", leaf=2.5, double=True) if i == mid else H(F, x, 1.6, 3.1, 1.1, "arch", "clear", bars="sun", double=True) for i, x in enumerate(at)] + [H(q, x, 1.5, 3., 1.2, "arch", "clear", bars="grid") for q in (R, B, L) for x in bays(s, q, 2.7)]
    s.wall(0, T, *wall, holes, top=False, frame=wood); plinth(s, -1.2, .6, feet(holes)); room_in(m, s, 0, T, ("concrete", "b0a898"), "shop"); ledge(s, T - .12, .42, .6, *PALE)
    vault(m, -w / 2 + .3, w / 2 - .3, -d / 2 + .3, d / 2 - .1, T + .4, w * .27, "copper", green, ribs=4); [plate(m, [(x, b) for x, b in arch(w - .5, w * .27, w * .27, 20)], -.12, .12, *wall, t=move(0, T + .38, e * (d / 2 - .25)) @ turn(y=0 if e > 0 else 180), back=True) for e in (-1, 1)]
    with m.at(move(0, T + .9, d / 2 - .1)): m.lathe((0, 1.2, 0), (0, 0, 1), [(1.15, 0), (1.15, .12), (1., .18), (.98, .12)], "brass", BRASS, 28); m.lathe((0, 1.2, .1), (0, 0, 1), [(.98, 0), (.001, .003)], "glass", "f0e0b8", 28, glow=.7); m.beam((0, 1.2, .16), (.35, 1.75, .16), .06, .03, "iron", "2a2624"); m.beam((0, 1.2, .16), (-.62, 1.5, .16), .045, .03, "iron", "2a2624")
    with m.at(move(-w / 2 - .6, 0, d / 2 - 2.2)): 
        q = 1.75; c = Shell(m, corners(q * 2, q * 2, ("c", .5), ("c", .5)), .3); H0 = 12.; c.wall(0, H0, *wall, [H(k, 0, .8, 2., y, "arch", "room", bars="grid", lit=-1.) for k in range(4) for y in (2., 5.8)], inner=None, top=False); plinth(c, -1.2, .8); [ledge(c, y, .2, .4, *PALE) for y in (4.9, 8.6)]; ledge(c, H0 - .1, .5, .7, *PALE)
        for k in range(4):
            with m.at(c.frame(k, 0, 10.3)): m.lathe((0, 0, -.02), (0, 0, 1), [(1.05, 0), (1.05, .1), (.92, .15), (.9, .1)], "brass", BRASS, 24); m.lathe((0, 0, .08), (0, 0, 1), [(.9, 0), (.001, .003)], "glass", "f0e0b8", 24, glow=.8); m.beam((0, 0, .13), (0, .62, .13), .05, .03, "iron", "2a2624"); m.beam((0, 0, .13), (.4, -.2, .13), .06, .03, "iron", "2a2624")
        b = Shell(m, around(8, 1.35), .2); b.wall(H0 + .5, H0 + 2.9, *wall, [H(k, 0, .7, 1.7, H0 + .9, "arch", "room", lit=1.) for k in range(8)], inner=None, top=False); ledge(b, H0 + 2.7, .26, .36, *PALE); dome(m, H0 + 3.05, 1.35, green, 1.3)
    [lantern(m, s, F, at[mid] + e * 1.35, 3.) for e in (-1, 1)]; return m
house("small_0", 61, 6.6, 6., 1, ("c", 1.), None, True); house("small_1", 62, 7., 6.2, 1, ("", 0), 1, False)
house("home_0", 71, 7.6, 6.8, 2, ("r", 1.2), None, True); house("home_1", 72, 8.4, 7., 2, ("", 0), 1, True); house("home_2", 73, 7., 7.2, 3, ("c", 1.2), None, True)
house("shop_0", 81, 9.6, 7.6, 2, ("", 0), 0, True, "shop"); house("shop_1", 82, 9., 7.4, 1, ("c", 1.6), None, False, "shop", True); house("large_0", 91, 12., 8.4, 3, ("", 0), 1, True, "shop"); hall("works_0", 95)
