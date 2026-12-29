"""Homes. Each storey was built by somebody else, from whatever there was, and sits a little off the one below it.
Run through build.py."""
from rooms import *
ONLY = globals().get("ONLY", ()); SAVE = globals().get("SAVE", True); FLOOR = 2.9
BRICK, PLASTER, STONE, BOARDS, TIN, PLATE, BLOCK = ("brick", "c0b4a8"), ("plaster", "b8a488"), ("stone", "a89c8c"), ("planks", "86705a"), ("corrugated", "8a7c6c"), ("plate", "7a8278"), ("concrete", "a09688")
def dress(m, s, side, shape, door=None, busy=False):
    """One storey of one wall: evenly spaced places, each with a window, boards, a sheet of tin, dials or bare brick."""
    long = s.long[s.edges[side]]; n = int((long - .2) / 1.8); holes, later = [], []
    for i in range(n):
        at = (i - (n - 1) / 2) * min(2.5, long / n); q = m.rnd.random()
        if door == i: holes.append(H(side, at, 1.05, 2.15, .1, "rect", "shut", wood=m.rnd.choice([OXBLOOD, "5f7a70", TIMBER, "8a7258"]))); continue
        if busy: continue
        if q < .66:
            holes.append(H(side, at, .95, 1.3, .95, shape, "room", bars="grid", more=(.22,) if shape == "slant" else (.25,) if shape == "arch" else (), lit=m.rnd.choice([-1., -1., 1., 0.])))
            if q < .18: later.append((boards, (side, at, .95, .95, 1.2)))
            elif q < .3: later.append((shade, (side, at)))
        elif q < .8: later.append((lambda m, s, *a: scrap(m, s, a[0], [a[1:]]), (side, at, .7, 1.35, 1.5)))
        elif q < .9: later.append((gauges, (side, at, .8)))
        elif s.look == "plaster": later.append((lambda m, s, *a: bare(m, s, a[0], [a[1:]]), (side, at, .8, 5, 6)))
    return holes, later
def shade(m, s, side, at): # A bit of tin over a window.
    with m.at(s.frame(side, at, 2.42)): m.box((0, 0, .3), (1.35, .035, .72), "corrugated", m.rnd.choice(SHEETS), turn(x=22)); [m.beam((e * .5, -.35, -.02), (e * .5, -.08, .45), .045) for e in (-1, 1)]
def home(name, seed, plan, storeys, top, leans=(), fire=(), main=()):
    """plan(k) is the outline k metres further in. storeys: (material, how far in, sideways, forward, turned, shape of its windows)."""
    m = Model(name, seed); y = 0.
    for f, (stuff, inset, dx, dz, a, shape) in enumerate(storeys):
        with m.at(move(dx, y, dz) @ turn(y=a)):
            p = plan(inset); s = Shell(m, p, .24); s.look = stuff[0]; holes, later = [], []
            for side in range(len(p)):
                if s.long[s.edges[side]] < 1.7: continue
                n = int((s.long[s.edges[side]] - .2) / 1.8); h, l = dress(m, s, side, shape, m.rnd.randrange(n) if side == 0 and f == 0 else None, f == 0 and side in leans + fire); holes += h; later += l
            s.wall(-.06 if f else 0, FLOOR, *stuff, holes, inner=None, top=False)
            for g, q in later: g(m, s, *q)
            if f == 0:
                plinth(s, -.9, .45, feet(holes)); [wall_boiler(m, s, side, 0) for side in fire]; [lean(m, s, side, 0, min(3., s.long[s.edges[side]] - .3), 1.6, 2.2) for side in leans]; door = next(h for h in holes if h["kind"] == "shut")
                with m.at(s.frame(0, door["at"])): awning(m, -1., 1., 2.75, 1.3, .35, m.rnd.choice(RAGS)); m.lampshade((0, 2.6, .4), .13, power=0, drop=.06)
                pipes(m, s, 2, s_end(s, 2), .1, len(storeys) * FLOOR - .3, 2, .06, "rust", "9a8a7a")
            else: # The floor of the storey stands out over whatever is below it, on the ends of its beams.
                s.band([(-.1, -.2), (.13, -.2), (.13, .03), (-.05, .03)], "wood", TIMBER); s.slab(-.06, "planks", "7a6450", .12, solid=False)
                for side in range(0, len(p)):
                    l = s.long[s.edges[side]]
                    for i in range(int(l / 1.1)):
                        with m.at(s.frame(side, (i + .5) * l / max(1, int(l / 1.1)) - l / 2)): m.box((0, -.3, -.1), (.13, .18, .7), "wood", TIMBER)
            for side in main:
                if f == len(storeys) - 1 and side < len(p): mainpipe(m, s, side, .4)
            s.slab(FLOOR - .03, "planks", "7a6450", .12, solid=False)
        last = (s, dx, dz, a, y); y += FLOOR
    s, dx, dz, a, y0 = last; q = [V(k[:2]) for k in plan(storeys[-1][1])]; w = max(k.x for k in q) * 2; d = max(k.y for k in q) * 2; stuff = storeys[-1][0]
    with m.at(move(dx, y, dz) @ turn(y=a)):
        kind, tin = top, m.rnd.choice(SHEETS); m.solid((0, -.1, 0), (w - .4, .2, d - .4))
        if kind == "gable": pitched(m, w, d, -.02, min(1.7, d * .27), stuff, color=tin); stovepipe(m, (w * .3, .2, -d * .22), 2.3)
        elif kind == "barrel": vault(m, -w / 2 - .15, w / 2 + .15, -d / 2 - .2, d / 2 + .2, -.02, w * .24, color=tin, glazed=False, solid=False, ribs=3); [gable(m, -w / 2 + .05, w / 2 - .05, -.02, w * .24 - .08, e * (d / 2 - .1), *stuff) for e in (-1, 1)]; m.solid((0, w * .1, 0), (w * .8, w * .2, d)); stovepipe(m, (w * .28, .3, -d * .2), w * .24 + 1.)
        elif kind == "cone": r = w * .56; m.lathe((0, -.08, 0), (0, 1, 0), [(r, 0), (r, .05), (.32, r * .62), (.28, r * .62)], "corrugated", tin, 8); stovepipe(m, (0, r * .5, 0), 1.1, .9); m.solid((0, r * .25, 0), (r, r * .5, r))
        elif kind == "shed":
            rise = 1.1; slope = math.degrees(math.atan2(rise, d)); m.box((0, rise / 2 + .05, 0), (w + .7, .05, math.hypot(d, rise) + .7), "corrugated", tin, turn(x=slope), cell=1.2); plate(m, rect(w - .8, rise), -.06, 0, *stuff, back=True, t=move(0, 0, -d / 2) @ turn(y=180))
            for e in (-1, 1): plate(m, [(-d / 2, 0), (d / 2, 0), (d / 2, rise)] if e > 0 else [(-d / 2, 0), (d / 2, 0), (-d / 2, rise)], -.06, 0, *stuff, back=True, t=move(e * w / 2, 0, 0) @ turn(y=90 * e))
            m.solid((0, rise * .4, 0), (w, rise * .7, d)); stovepipe(m, (-w * .3, .5, -d * .2), 2.)
        else: # A flat roof with somebody on it.
            coping(s, -.03, .4, *stuff); s.slab(.0, "corrugated", tin, .06, solid=False)
            if kind == "shack": shack(m, min(3.6, w - 1.3), min(3., d - 1.2), 2., move(m.rnd.uniform(-.2, .2), 0, -.1) @ turn(y=m.rnd.choice([-4, 4])), m.rnd.choice(["corrugated", "planks"]), m.rnd.choice(SHEETS)); laundry(m, (-w * .42, 1.6, d * .38), (w * .42, 1.5, d * .38)); [m.beam((e * w * .42, 0, d * .38), (e * w * .42, 1.62, d * .38), .06) for e in (-1, 1)]
            else: tank(m, (w * .18, 0, -.2), .95, 1.7, .9, "8a6a54"); stovepipe(m, (-w * .3, 0, -d * .25), 1.9); m.tarp((-w * .4, 1.9, -d * .3), (-.2, 1.9, -d * .3), (-.2, 1.5, d * .3), (-w * .4, 1.4, d * .3), .25, m.rnd.choice(RAGS), 2); [m.beam((x, -.02, z), (x, h, z), .06) for x, z, h in ((-w * .4, -d * .3, 1.93), (-.2, -d * .3, 1.93), (-.2, d * .3, 1.53), (-w * .4, d * .3, 1.43))]
    if len(storeys) > 1: # A balcony of planks.
        stuff, inset, dx, dz, a, _ = storeys[1]
        with m.at(move(dx, FLOOR, dz) @ turn(y=a) @ Shell(m, plan(inset), .2).frame(0, 0, .12)): m.box((0, 0, .75), (2.3, .07, 1.3), "planks", "8a7258", along="x"); m.rail((-1.08, .03, 1.34), (1.08, .03, 1.34), "iron", solid=False); [m.beam((e * 1.0, -.95, .02), (e * 1.0, -.05, 1.2), .07) for e in (-1, 1)]; laundry(m, (-1.05, 1., 1.43), (1.05, 1., 1.43))
def box(w, d, front, back): return lambda k: corners(w - 2 * k, d - 2 * k, (front[0], max(.3, front[1] - k * .3)) if front[0] else front, (back[0], max(.3, back[1] - k * .3)) if back[0] else back)
home("home_0", 101, box(7.4, 6.4, ("r", 1.9), ("c", .5)), [(BRICK, 0, 0, 0, 0, "arch"), (BOARDS, -.25, .15, .25, 2.5, "rect")], "gable", fire=(3,), main=(1,))
home("home_1", 102, box(7.6, 6.4, ("c", 1.2), ("", 0)), [(STONE, 0, 0, 0, 0, "slant"), (PLASTER, -.2, -.2, .3, -2, "slant"), (TIN, .5, .2, -.1, 3, "rect")], "shed", (3,), (1,), (1,))
home("home_2", 103, box(6.6, 6., ("", 0), ("c", .9)), [(PLASTER, 0, 0, 0, 0, "arch"), (BRICK, .1, 0, 0, 0, "arch"), (BOARDS, -.3, .1, .2, -3, "rect")], "barrel", (1,), (3,), (3,))
home("home_3", 104, lambda k: around(8, 3.5 - k), [(BLOCK, 0, 0, 0, 0, "slant"), (TIN, .35, .1, .1, 5, "rect")], "cone", (2,), (6,))
home("home_4", 105, box(9., 6., ("r", 2.4), ("r", 1.2)), [(PLASTER, 0, 0, 0, 0, "arch")], "shack", (3,), (1,))
home("home_5", 106, box(7., 6.6, ("c", 1.5), ("c", 1.)), [(BRICK, 0, 0, 0, 0, "slant"), (PLATE, .3, -.15, -.1, 0, "slant")], "tank", (1,), (3,), (1,))
home("home_6", 107, box(6., 7., ("r", 1.8), ("", 0)), [(BOARDS, 0, 0, 0, 0, "rect"), (PLASTER, -.15, .1, .2, 2, "arch")], "barrel", (1,), (3,), (3,))
export("homes", SAVE)
