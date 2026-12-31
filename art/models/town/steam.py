"""The steam quarter: tenements heaped on works, brick below and tin above, everything fed by pipes."""
from forms import *
SOOT = ["b29282", "a88a7c", "bc9a84"]; LIME = ["b8a488", "c4b498", "a89c88"]; TIN = ["8a7c6c", "7a8078", "8f7258", "6f7f76"]
def tenement(name, seed, w, d, up, crown, front=("c", 1.), back=("", 0), goods="home", second=None):
    """Ground floor of brick people can enter; above it storeys by other hands, each deeper or shallower than the last."""
    m = Model(name, seed); r = m.rnd; p = plan_of(w, d, front, back); G = 3.3; T = 2.85; s = Shell(m, p(), .3); brick = ("brick", r.choice(SOOT)); at = bays(s, F, 1.9); door = r.choice(range(len(at))) if goods == "home" else len(at) // 2
    holes = [H(F, x, 1.15, 2.25, .1, "arch" if goods != "home" else "rect", "door") if i == door else H(F, x, 1.25, 1.7, .85, "arch", "clear", bars="grid") for i, x in enumerate(at)]
    for side in (R, B, L): holes += [H(side, x, .95, 1.25, 1.1, "arch", "clear", bars="grid") for x in bays(s, side, 2.6) if r.random() < .55]
    s.wall(0, G, *brick, holes, top=False); plinth(s, -1.2, .5, feet(holes)); room_in(m, s, 0, G, goods=goods); ledge(s, G - .32, .16, .3); lantern(m, s, F, at[door] + .95, 2.5)
    if goods != "home": sign(m, s, F, 0, G - .95 + .42, min(3., w * .5), .5, r.choice(["7c4236", "4f6a62", "8a6a3a"]))
    y = G; last = s; dx = 0
    for k in range(up):
        out = r.uniform(.22, .5) if k == 0 else r.uniform(-.75, .12); stuff = r.choice([("old_plaster", r.choice(LIME)), ("planks", "86705a"), ("corrugated", r.choice(TIN))]) if k else (second or ("old_plaster", r.choice(LIME)))
        inset = -out if k == 0 else inset - out; t = Shell(m, p(inset), .22); hs = []
        for side in range(4):
            for x in bays(t, side, 1.9 if side == F else 2.4, edge=.35):
                q = r.random()
                if q < (.9 if side == F else .66): hs.append(H(side, x, .9, 1.35, y + .85, "slant" if k % 2 else "arch", "room", bars="grid", more=(.2,) if k % 2 else (), lit=r.choice([-1., -1., 1., 0.])))
                elif q < .86: scrap(m, t, side, [(x, y + .5, 1.1, 1.5)])
        t.wall(y - (.04 if k == 0 else 0), y + T, *stuff, hs, inner=None, top=False); t.slab(y, "planks", "7a6450", .16, out=0, solid=False); t.slab(y + T, "planks", "7a6450", .12, solid=False)
        if out > 0: [brackets(m, last, q, y - .02, 1.2, out * .95, .5) for q in range(4)]
        t.band([(-.05, y - .16), (.07, y - .16), (.07, y + .06), (-.05, y + .08)], "wood", TIMBER)
        if stuff[0] == "old_plaster": # The frame of the house shows.
            for side in range(4):
                l = long_of(t, side) / 2 - .08
                for x in (-l, l): 
                    with m.at(t.frame(side, x)): m.box((0, y + T / 2, .02), (.17, T, .1), "wood", TIMBER, along="y")
        if k == 0: # The street side carries what keeps the house alive.
            if w > 7: gauges(m, t, F, long_of(t, F) / 2 - .75, y + .55) if r.random() < .5 else gearwork(m, t, F, long_of(t, F) / 2 - .8, y + 1.5, .36)
            pipes(m, t, F, -long_of(t, F) / 2 + .32, y - G + .1 if out < .2 else y + .1, y + T * up - .3, 2, .07, "rust", "a08a78")
            if up > 1: fire_escape(m, t, R, .2, y, up + 1, T)
        if k and r.random() < .6:
            with m.at(t.frame(F, r.choice(bays(t, F, 1.9, edge=.35)))): m.tarp((-.75, y + 2.45, .05), (.75, y + 2.45, .05), (.7, y + 2., 1.05), (-.7, y + 1.95, 1.05), .1, r.choice(RAGS), 1); [m.beam((e * .68, y + 1.95, 1.05), (e * .7, y + 1.5, 0), .03, look="iron") for e in (-1, 1)]
        y += T; last = t
    q = [V(a[:2]) for a in p(inset)]; cw, cd = max(a.x for a in q) * 2, max(a.y for a in q) * 2; tin = r.choice(TIN)
    if crown == "barrel": vault(m, -cw / 2 - .15, cw / 2 + .15, -cd / 2 - .25, cd / 2 + .25, y - .04, cw * .26, color=tin, glazed=False, ribs=3); [gable(m, -cw / 2 + .05, cw / 2 - .05, y - .04, cw * .26 - .08, e * (cd / 2 - .1), "planks", "8a7258") for e in (-1, 1)]; stovepipe(m, (cw * .3, y + .4, -cd * .3), 2.6)
    elif crown == "gable": pitched(m, cw, cd, y - .02, min(2.4, cd * .36), ("planks", "8a7258"), color=tin); stovepipe(m, (cw * .28, y + .3, -cd * .2), 2.8)
    else: # A flat roof somebody lives on.
        coping(last, y - .03, .45, "brick", brick[1]); last.slab(y + .02, "corrugated", tin, .1); shack(m, min(3.8, cw - 1.6), min(3.2, cd - 1.4), 2.2, move(-cw * .12, y + .02, -cd * .1) @ turn(y=r.uniform(-5, 5)), r.choice(["corrugated", "planks"]), tin); laundry(m, (cw * .1, y + 1.9, cd * .4), (cw * .44, y + 2., -cd * .3))
        if crown == "tank": tank(m, (cw * .29, y, -cd * .2), 1., 1.9, 1.1, "8a6a54")
    mainpipe(m, s, L, 2.75); pipes(m, s, B, long_of(s, B) * .3, .1, y - .4, 3, .07, "rust", "9a8a7a"); [wall_boiler(m, s, q, long_of(s, q) * .18) for q in ((R,) if goods == "works" else ())]; chimney(m, (-w * .34, 0, -d / 2 - .35), y + 3.2, .5, 1.2, brick[1])
    if r.random() < .6: lean(m, s, R if goods != "works" else B, -.4, min(3., d - 2.), 1.6, 2.3)
    return m
def works(name, seed, w, d, n=3, stack=17.):
    """A hall under a sawtooth roof, with its engine house and a stack that can be seen from everywhere."""
    m = Model(name, seed); r = m.rnd; brick = ("brick", r.choice(SOOT)); s = Shell(m, corners(w, d), .4); T = 5.4; at = bays(s, F, 2.9); mid = len(at) // 2
    holes = [H(F, x, 2.5, 3.3, .1, "arch", "gate") if i == mid else H(F, x, 1.9, 3.2, 1.05, "arch", "clear", bars="sun", more=(.7,)) for i, x in enumerate(at)] + [H(q, x, 1.7, 2.8, 1.2, "arch", "clear", bars="grid", more=(.5,)) for q in (R, B, L) for x in bays(s, q, 3.)]
    s.wall(0, T, *brick, holes, top=False); plinth(s, -1.2, .6, feet(holes)); room_in(m, s, 0, T, ("concrete", "8f887e"), "works"); ledge(s, T - .1, .28, .5)
    for q in range(4): # Buttresses between the windows.
        x = bays(s, q, 2.9 if q == F else 3.); g = [(-long_of(s, q) / 2 + .22)] + [(a + b) / 2 for a, b in zip(x, x[1:])] + [long_of(s, q) / 2 - .22];
        for c in g:
            with m.at(s.frame(q, c)): plate(m, rect(.46, T - .1), -.04, .16, brick[0], brick[1], .02); plate(m, rect(.6, .7), -.04, .26, "stone", BLACK, .03)
    sawtooth(m, w - .2, d - .2, T + .36, n, 2., brick); sign(m, s, F, 0, T - 1.15 + .2, 4.4, .75, "4f6a62"); gearwork(m, s, F, at[0], 4.75 - .2, .34); lantern(m, s, F, at[mid] + 1.6, 3.1); lantern(m, s, F, at[mid] - 1.6, 3.1)
    with m.at(move(w / 2 + 1.9, 0, -d * .12)): # The engine house, round, with the stack behind it.
        e = Shell(m, around(12, 2.5), .3); eh = [H(k, 0, .8, 1.9, 1.3, "arch", "room", bars="grid", lit=1.) for k in (0, 1, 2, 3, 10, 11)]; e.wall(0, 4.2, *brick, eh, inner=None, top=False); plinth(e, -1.2, .5); ledge(e, 4.1, .24, .4); dome(m, 4.5, 2.45, "8a7a62", .62, "plate", 12)
    chimney(m, (w / 2 + .4, 0, -d / 2 - 1.3), stack, 1.05, 2.6, brick[1]); m.tube([(w / 2 + 1.9, 5.8, -d * .12), (w / 2 + 1.9, 7.4, -d * .12), (w / 2 + .4, 7.4, -d / 2 - 1.3)], .34, "rust", "9a8a7a", 12, 1., flange=1.4)
    mainpipe(m, s, L, 4.4, .2); [tank(m, (-w / 2 - 1.6, 0, z), 1.15, 3., .8, "7a8a80") for z in (-d * .3, -d * .3 + 2.7)]; return m
def tower_house(name, seed, r0=3.3, up=3):
    """An old water tower somebody moved into: a round brick shaft, a belt of rooms and the tank on top."""
    m = Model(name, seed); r = m.rnd; brick = ("brick", r.choice(SOOT)); s = Shell(m, around(10, r0), .3); holes = [H(0, 0, 1.1, 2.2, .1, "rect", "door")] + [H(k, 0, .9, 1.4, 1., "arch", "clear", bars="grid") for k in (2, 5, 8)]
    s.wall(0, 3.3, *brick, holes, top=False); plinth(s, -1.2, .5, feet(holes)); room_in(m, s, 0, 3.3); y = 3.3
    hs = [H(k, 0, .8, 1.3, y + 1. + 2.8 * j, "arch", "room", bars="grid", lit=r.choice([-1., 1., 0.])) for j in range(up - 1) for k in range(10) if (k + j * 2) % 3 == 0]; t = Shell(m, around(10, r0 - .25), .25); h = 2.8 * (up - 1); t.wall(y, y + h, *brick, hs, inner=None, top=False); ledge(s, y - .3, .14, .3); [course(t, y + 2.8 * j + 1.4 + 1.2, .16, .07) for j in range(up - 1)]; y += h
    u = Shell(m, around(10, r0 + .75), .2); u.slab(y, "planks", "7a6450", .2, out=0); u.wall(y, y + 2.7, "planks", "86705a", [H(k, 0, 1.3, 1.2, y + .9, "slant", "room", bars="grid", more=(.2,), lit=r.choice([-1., 1., 1.])) for k in range(10)], inner=None, top=False); [brackets(m, t, k, y - .02, 1.2, 1.05, 1.1, w=.16) for k in range(10)]; y += 2.7
    m.lathe((0, y, 0), (0, 1, 0), [(r0 + 1.05, -.08), (r0 + 1.05, .04), (r0 * .9, .75), (r0 * .82, .8), (r0 * .82, 2.6), (r0 * .87, 2.62), (r0 * .87, 2.74), (r0 * .8, 2.8), (.5, 3.9), (.42, 4.2), (.05, 4.4)], "rust", "a8927c", 20); [m.lathe((0, y + a, 0), (0, 1, 0), [(r0 * .82, 0), (r0 * .87, .02), (r0 * .87, .12), (r0 * .82, .14)], "iron", IRON, 20, False) for a in (1.2, 1.9)]
    m.solid((0, y + 1.5, 0), (r0 * 1.5, 3, r0 * 1.5)); pipes(m, s, 6, 0, .1, y - .4, 2, .09, "rust", "9a8a7a"); lantern(m, s, 0, .85, 2.5); return m
tenement("small_0", 11, 6.4, 5.8, 1, "barrel", ("c", .9)); tenement("small_1", 12, 6., 6.2, 1, "gable", ("", 0), ("c", .8)); tower_house("small_2", 13, 3., 2)
tenement("home_0", 21, 7.4, 6.6, 2, "tank", ("c", 1.2)); tenement("home_1", 22, 8.2, 6.6, 2, "barrel", ("r", 1.5), second=("corrugated", "7a8078")); tower_house("home_2", 23); tenement("home_3", 24, 6.8, 7., 3, "gable", ("c", 1.))
tenement("shop_0", 31, 9.4, 7.4, 2, "flat", ("r", 1.9), goods="shop"); tenement("shop_1", 32, 8.4, 7., 1, "tank", ("c", 1.6), goods="shop"); tenement("large_0", 41, 11., 8., 3, "tank", ("r", 2.2), goods="shop"); works("works_0", 51, 12., 9.); works("works_1", 52, 9.4, 7.6, 2, 13.)
