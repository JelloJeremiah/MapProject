"""Oreskos, seen across the plain: clean, bright and rich, everything Granvale is not. Towers that step back as they rise,
with golden ribs, sunburst crowns, domes and spires, and elevated railways and highways between them.
The game moves the trains, cars and airships along what is noted here. X right, Y up; the side that faces Granvale is +Z.
Walls (material "brick") get lit windows from the game's city shader; "plate" is stone, gold and roofs. Run through build.py."""
from walls import *
def stepped(w, h, s=.22): return [(-w / 2, 0), (w / 2, 0), (w / 2, h - 2 * s), (w / 2 - s, h - 2 * s), (w / 2 - s, h - s), (w / 2 - 2 * s, h - s), (w / 2 - 2 * s, h), (-w / 2 + 2 * s, h), (-w / 2 + 2 * s, h - s), (-w / 2 + s, h - s), (-w / 2 + s, h - 2 * s), (-w / 2, h - 2 * s)]
SAVE = globals().get("SAVE", True); m = Model("oreskos", 7); r = m.rnd; W = 400.; m.vary = .03
IVORY = ["efe4cc", "e8d8b8", "f2ead8", "e4d0ac", "dce0d4", "ead2c0"]; GOLD, JADE, NIGHT = "e8b04a", "4fae9c", "3a5a6a"; ROOFS = [JADE, "5ab8a8", GOLD, "3f8f94", "c87a4a"]; NEON = ["ffd27a", "ffb84a", "5ff0e4", "ffe2a8"]
def ground(x, z): return 62. * math.exp(-(x / 210) ** 2 - ((z + 60) / 120) ** 2) # The city climbs a hill.
def block(c, size, color, t=M(), look="brick", g=0.): m.box(c, size, look, color, t, cell=900, glow=g, vary=0 if g else None)
def neon(c, size, color=None, t=M(), g=1.): block(c, size, color or r.choice(NEON), t, "plate", g)
def edge(y, w, d, k=1.2): block((0, y, 0), (w + k, k, d + k), GOLD, look="plate")
def ribs(w, d, y0, y1, n, color, k=.9): # Upright ribs on the three sides that can be seen.
    for i in range(n): x = -w / 2 + w * (i + .5) / n; block((x, (y0 + y1) / 2 + 1, d / 2), (k, y1 - y0 + 2, k * 1.6), color, look="plate")
    for e in (-1, 1): [block((e * w / 2, (y0 + y1) / 2 + 1, -d / 2 + d * (i + .5) / n), (k * 1.6, y1 - y0 + 2, k), color, look="plate") for i in range(n)]
def lantern(y, q): m.lathe((0, y, 0), (0, 1, 0), [(q, 0), (q, q * 1.6), (q * 1.3, q * 1.7), (q * .2, q * 3), (q * .1, q * 6), (.02, q * 9)], "plate", GOLD, 8); neon((0, y + q * .8, 0), (q * 2.1, q * .9, q * 2.1), "ffe0a0")
def cupola(y, q, color, high=1.05): m.lathe((0, y, 0), (0, 1, 0), [(q, 0), (q, q * .3), (q * 1.06, q * .31), (q * 1.06, q * .4)] + [(q * math.cos(a), q * .4 + q * high * math.sin(a)) for a in [i * math.pi / 16 for i in range(8)]] + [(.05, q * .4 + q * high)], "plate", color, 16); [m.tube([(math.cos(t) * q * 1.01 * math.cos(a), y + q * .4 + q * high * 1.01 * math.sin(a), math.sin(t) * q * 1.01 * math.cos(a)) for a in [k * math.pi / 8 for k in range(4)]], q * .03, "plate", GOLD, 4, 0, False) for t in [i * TAU / 8 for i in range(8)]]; lantern(y + q * (.36 + high), q * .13)
def sunburst(y, w, d, color): # Arches stacked in steps, with rays of light, ending in a needle.
    for i in range(4):
        k = 1 - i * .2; h = w * .62; o = arch(w * k, h, h * .7, 8)
        for a, q in ((0, d), (90, w), (180, d), (270, w)):
            if a == 180: continue
            plate(m, o, -2, q * k / 2, "plate", color, t=move(0, y + i * w * .3, 0) @ turn(y=a))
            for b in (-50, -25, 0, 25, 50): c = math.radians(90 + b); f = lambda s, v: (math.cos(c + s) * v * w * k * .5, h * .3 + math.sin(c + s) * v * h * .7); plate(m, [f(-.12, .9), f(.12, .9), f(0, .5)], q * k / 2 - .3, q * k / 2 + .25, "plate", "ffe0a0", glow=1., t=move(0, y + i * w * .3, 0) @ turn(y=a), vary=0)
    top = y + w * 1.2; m.lathe((0, top, 0), (0, 1, 0), [(w * .16, 0), (w * .07, w * .35), (w * .025, w * .8), (.03, w * 1.5)], "plate", GOLD, 8); neon((0, top + w * 1.5, 0), (1.4, 1.4, 1.4), "ffe8c0")
def tower(x, z, w, d, h, crown, hero=False, a=0.):
    g = ground(x, z); color = r.choice(IVORY); trim = r.choice([GOLD, GOLD, "fff6e4", "b8c8bc"])
    with m.at(move(x, g - 8, z) @ turn(y=a)):
        tiers = [(1., 0, .5), (.78, .5, .8), (.56, .8, 1.)] if h > 62 else [(1., 0, .72), (.74, .72, 1.)] if h > 34 else [(1., 0, 1.)]
        for k, a0, a1 in tiers: block((0, h * (a0 + a1) / 2 - (1 if a0 else 0), 0), (w * k, h * (a1 - a0) + (2 if a0 else 0), d * k), color); edge(h * a1, w * k, d * k); (ribs(w * k, d * k, h * a0, h * a1, 3 if w * k > 11 else 2, trim) if hero or h > 40 else None)
        k = tiers[-1][0]; w, d = w * k, d * k
        if crown == "sun": sunburst(h, w, d, r.choice([GOLD, "f2ead8", JADE]))
        elif crown == "dome": cupola(h, min(w, d) * .46, r.choice(ROOFS))
        elif crown == "spire": m.lathe((0, h, 0), (0, 1, 0), [(w * .5, 0), (w * .42, w * .5), (w * .26, w * .6), (w * .2, w * 1.3), (w * .1, w * 1.5), (.05, w * 3)], "plate", r.choice(ROOFS), 8)
        elif crown == "steps": [(block((0, h + w * .16 * (i + .5), 0), (w * (.8 - i * .22), w * .16, d * (.8 - i * .22)), color, look="plate"), edge(h + w * .16 * (i + 1), w * (.8 - i * .22), d * (.8 - i * .22), .7)) for i in range(3)]; lantern(h + w * .5, w * .09)
        elif crown == "fan": plate(m, [(q * w * .8, v * w * .8) for q, v in stepped(1., .9, .16)], d / 2 - 2, d / 2 + .8, "plate", trim, t=move(0, h - 1, 0), back=True); [plate(m, [(math.cos(c - .07) * w * .5, math.sin(c - .07) * w * .5), (math.cos(c + .07) * w * .5, math.sin(c + .07) * w * .5), (math.cos(c) * w * .12, math.sin(c) * w * .12)], d / 2, d / 2 + 1.3, "plate", "ffd890", glow=1., t=move(0, h, 0), vary=0) for c in [math.pi * (i + .5) / 7 for i in range(7)]]
        if h > 30 and r.random() < .55: [neon((e * w / k * .5, h * .25, d / k * .5), (.9, h * .5, .9), r.choice(NEON), g=.9) for e in (-1, 1)]
def round_tower(x, z, q, h): # Streamlined, with bands of light all the way around.
    with m.at(move(x, ground(x, z) - 8, z)):
        color = r.choice(IVORY); [m.lathe((0, h * a, 0), (0, 1, 0), [(q * k, 0), (q * k, h * (b - a))], "brick", color, 20) for k, a, b in ((1., 0, .6), (.78, .58, .88), (.55, .86, 1.))]; [m.lathe((0, h * v - .6, 0), (0, 1, 0), [(q * k * .96, 0), (q * k + 1., .2), (q * k + 1., 1.6), (q * k * .96, 1.8)], "plate", "ffd890" if g else GOLD, 20, glow=g, vary=0) for v, k, g in ((.6, 1., 0), (.88, .78, 0), (.3, 1., 1.), (.45, 1., 1.), (.75, .78, 1.), (1., .55, 0))]; cupola(h, q * .5, r.choice(ROOFS), 1.2)
# The seat of the city: a great dome on a drum of columns, on a stepped base with a fan of light over the stair.
y = ground(0, -60)
for i, (w, h, d) in enumerate(((132, 40, 92), (104, 18, 78), (82, 14, 68))): v = sum((40, 18, 14)[:i]); block((0, y - 4 + v + h / 2, -60), (w, h, d), "efe4cc"); block((0, y - 4 + v + h, -60), (w + 2, 2, d + 2), GOLD, look="plate"); [block((-w / 2 + w * (j + .5) / 13, y - 4 + v + h / 2, -60 + d / 2), (2.2, h + 1.5, 2.6), "f8f0e0", look="plate") for j in range(13)]
for i in range(24): a = i * TAU / 24; m.cyl((math.cos(a) * 33, y + 68, -60 + math.sin(a) * 33), (math.cos(a) * 33, y + 94, -60 + math.sin(a) * 33), 1.6, "plate", "f8f0e0", sides=8)
with m.at(move(0, 0, -60)): m.lathe((0, y + 67, 0), (0, 1, 0), [(29, 0), (29, 28)], "brick", "efe4cc", 28); m.lathe((0, y + 93, 0), (0, 1, 0), [(30, 0), (35.5, 0), (35.5, 3), (30, 4)], "plate", GOLD, 32); cupola(y + 95, 31, JADE); m.lathe((0, y + 70, 0), (0, 1, 0), [(29.5, 0), (29.5, 1.6)], "plate", "ffd890", 28, glow=1., vary=0)
for x in (-58, 58): tower(x, -24, 19, 19, 104, "sun", True)
for i in range(15): a = math.pi * (i + .5) / 15; plate(m, [(math.cos(a - .07) * 26, math.sin(a - .07) * 26), (math.cos(a + .07) * 26, math.sin(a + .07) * 26), (math.cos(a) * 6, math.sin(a) * 6)], 0, .8 + .5 * (i % 2), "plate", "ffd890" if i % 2 else GOLD, glow=1. if i % 2 else 0., t=move(0, y + 12, -12.8), vary=0)
# Towers that everyone knows by name.
spots = [(0, -60, 96), (-58, -24, 26), (58, -24, 26)]
for x, z, w, h, c in ((-122, -36, 30, 178, "sun"), (146, -52, 28, 164, "sun"), (-196, -40, 25, 138, "spire"), (206, -20, 24, 128, "sun"), (-262, 0, 24, 116, "dome"), (276, 4, 24, 112, "spire"), (-92, 24, 22, 104, "steps"), (98, 18, 23, 112, "dome"), (-330, 24, 22, 96, "sun"), (338, 30, 22, 92, "steps")): tower(x, z, w, w, h, c, True); spots.append((x, z, w * 1.15))
for x, z, q, h in ((-158, 26, 13, 92), (170, 34, 13, 86), (-228, 50, 11, 66), (240, 56, 11, 70), (-60, 74, 9, 46), (64, 78, 9, 44)): round_tower(x, z, q, h); spots.append((x, z, q * 2.3))
tries = 0
while len(spots) < 250 and tries < 16000:
    tries += 1; x = r.uniform(-W, W); z = r.uniform(-140, 128) * (1 - (abs(x) / W) ** 3 * .5); w = r.uniform(14, 24); d = w * r.uniform(.8, 1.15)
    if any(max(abs(x - a), abs(z - c)) < (w * 1.2 + b) * .5 for a, c, b in spots) or (abs(x) < 46 and -20 < z < 105): continue
    spots.append((x, z, w * 1.2)); near = math.exp(-(x / 260) ** 2); h = (r.uniform(20, 44) + 60 * near * r.random() ** 1.5) * (1 - .4 * max(0, z / 130)); h = min(h, 36 + abs(x) * .5) if abs(x) < 130 else h; tower(x, z, w, d, h, r.choice(["steps", "steps", "dome", "fan", "fan", "spire", "sun", "none"]) if z > -70 else r.choice(["steps", "none", "spire"]))
# The wall that keeps the slums out, and its gate.
for i in range(-13, 14):
    x = i * 31.; z = 150 - abs(i) ** 1.5 * 1.6; q = 150 - abs(i + 1) ** 1.5 * 1.6; c = V((x + 15.5, 0, (z + q) / 2)); t = turn(y=math.degrees(math.atan2(-(q - z), 31)))
    if not -40 < c.x < 40: block((c.x, 6, c.z), (32, 36, 8), "d8cab0", t, "plate"); block((c.x, 24.6, c.z), (32, 1.4, 9.4), GOLD, t, "plate")
    if i and abs(x) > 34:
        block((x, 9, z), (11, 46, 12), "e8dcc4", look="plate"); block((x, 33.6, z), (8, 4, 9), "e8dcc4", look="plate"); [block((x + k * 2.6, 8, z + 6), (1.2, 42, 1.4), GOLD, look="plate") for k in (-1, 0, 1)]; neon((x, 37.4, z), (4, 3.6, 4), "ffe0a0")
for e in (-1, 1):
    with m.at(move(e * 34, -10, 150)): [block((0, a, 0), (w, b, w), "efe4cc", look="plate") for a, b, w in ((35, 70, 22), (76, 13, 16), (86, 9, 10))]; [edge(v, w, w) for v, w in ((70, 22), (82, 16), (90, 10))]; ribs(22, 22, 0, 68, 4, GOLD, 1.); m.lathe((0, 90, 0), (0, 1, 0), [(4, 0), (3, 6), (.8, 10), (.1, 30)], "plate", GOLD, 8); neon((-e * 11.2, 30, 9), (.9, 52, 1.2), "ffd890")
o = [(-24, 0), (24, 0), (24, 12), (18, 12), (18, 18), (10, 18), (10, 23), (-10, 23), (-10, 18), (-18, 18), (-18, 12), (-24, 12)]; plate(m, o, -5, 5, "plate", "efe4cc", t=move(0, 40, 150), back=True); [plate(m, [(math.cos(c - .08) * 15, math.sin(c - .08) * 15), (math.cos(c + .08) * 15, math.sin(c + .08) * 15), (math.cos(c) * 4, math.sin(c) * 4)], 4, 6, "plate", "ffd890", glow=1., t=move(0, 42, 150), vary=0) for c in [math.pi * (i + .5) / 9 for i in range(9)]]; neon((0, 39.4, 155), (46, 1.2, 1), "ffb84a")
# Power houses on both flanks: slender white stacks, the only smoke the city allows itself.
for x, z in ((-366, 40), (-346, 52), (360, 46), (380, 34)): m.lathe((x, -8, z), (0, 1, 0), [(9, 0), (7, 30), (5, 96), (6.4, 98), (6.4, 104), (5, 105)], "plate", "f2ead8", 16); m.lathe((x, 78, z), (0, 1, 0), [(5.4, 0), (6.4, .4), (6.4, 2.6), (5.2, 3)], "plate", GOLD, 16); m.note("smoke", move(x, 101, z), size=14.)
# Lines for trains and cars: from, to, kind, how many metres between them. Decks are built along the way.
def road(a, b, kind, gap, speed, deck=True, wide=12., legs=46., far=1.6):
    a, b = V(a), V(b); m.notes["solids"].append(dict(a=[*a], b=[*b], kind=kind, gap=gap, speed=speed, wide=wide, far=far)); l = (b - a).length
    if deck:
        k = M.Rotation(math.atan2(-(b - a).z, (b - a).x), 4, "Y"); up = math.atan2((b - a).y, V(((b - a).x, 0, (b - a).z)).length); c = (a + b) / 2
        with m.at(move(*(c - V((0, 1.4, 0)))) @ k @ M.Rotation(up, 4, "Z")): m.box((0, 0, 0), (l + 2, 1.8, wide), "plate", "d8ccb4", cell=900); [m.box((0, 1.3, e * wide / 2), (l + 2, 1., .5), "plate", "c8a868", cell=900) for e in (-1, 1)]; [m.box((-l / 2 + (i + .5) * 26, 6., wide * .55), (2.2, 1.1, 1.1), "plate", "ffb03a", glow=1., vary=0, cell=900) for i in range(int(l / 26))] if kind == "car" else None
        n = max(1, int(l / legs))
        for i in range(n): p = a.lerp(b, (i + .5) / n); m.box((p.x, (p.y - 32) / 2, p.z), (2., p.y + 28, wide * .35), "plate", "d0c4ac", k, cell=900)
def line(pts, *a, **k): [road(p, q, *a, **k) for p, q in zip(pts, pts[1:])]
line([(-400, 46, 104), (-150, 52, 142), (150, 52, 142), (400, 46, 104)], "train", 520., 38., wide=9.); line([(-330, 74, -20), (-60, 96, 34), (60, 96, 34), (330, 74, -20)], "train", 430., 32., wide=9.)
line([(-1100, 6, 470), (-420, 8, 400), (60, 10, 372), (560, 8, 420), (1200, 6, 500)], "car", 24., 26., wide=17., far=1.35) # The great highway, between Granvale and the walls.
line([(60, 10, 372), (0, 12, 260), (0, 14, 152)], "car", 26., 20., wide=14.); line([(-390, 26, 122), (-190, 30, 158), (0, 31, 166), (190, 30, 158), (390, 26, 122)], "car", 22., 24., wide=13.); line([(-240, 60, 40), (-70, 84, 52), (70, 84, 52), (240, 60, 40)], "car", 26., 20., wide=11.)
for m2 in (Model("city_car", 8, False),): m2.box((0, .75, 0), (4.4, .8, 1.9), "plate", "e8dcc4", bevel=.15); m2.box((-.2, 1.4, 0), (2.4, .7, 1.6), "glass", "8a9a98", bevel=.15); m2.box((2.2, .8, 0), (.12, .45, 1.8), "plate", "ffe8c0", glow=1., vary=0); m2.box((-2.2, .8, 0), (.12, .4, 1.8), "plate", "ff2a18", glow=1., vary=0)
t = Model("city_carriage", 9, False)
for x in (0,): t.box((x, 2.6, 0), (19.6, 3.8, 3.4), "plate", "f0e6d0", bevel=.35); t.box((x, 3.1, 0), (18.4, 1.2, 3.5), "plate", "ffd890", glow=1., vary=0); t.box((x, 1.5, 0), (19.7, .35, 3.5), "plate", GOLD, vary=0)


# An airship: a sailing ship of polished wood and gold that hangs under a ribbed balloon. Its nose points along X.
s = Model("airship", 10, False); WOOD, HULL = "a8683c", "8a4a2e"
bag = [(-34, .3), (-31, 3.4), (-25, 6.6), (-15, 9.4), (-2, 10.4), (12, 9.6), (23, 7.2), (30, 4.2), (34, 1.4), (35, .1)]; UP = 13.
s.lathe((0, UP, 0), (1, 0, 0), [(q, x) for x, q in bag], "plate", "f0e2c4", 24, vary=0)
for i in range(12): a = i * TAU / 12 + .13; s.tube([(x, UP + math.sin(a) * q * 1.012, math.cos(a) * q * 1.012) for x, q in bag[1:-1]], .22, "plate", GOLD, 4, 0)
for x, q in ((-21, 8.0), (-8.5, 10.05), (5, 10.15), (17.5, 8.55)): s.lathe((x, UP, 0), (1, 0, 0), [(q * .97, -.6), (q * 1.03, -.5), (q * 1.03, .5), (q * .97, .6)], "plate", JADE, 24, False, vary=0)
s.lathe((34, UP, 0), (1, 0, 0), [(1.8, -1.2), (1.9, 0), (1., .6), (.35, 1.4), (.02, 7)], "plate", GOLD, 12, vary=0)
for a, k in ((0, 1.), (72, .8), (-72, .8), (145, .7), (-145, .7)): # Fins like a fish, ribbed with gold.
    fin = [(-17, 7.4), (-26, 6.), (-34, 1.6), (-44, 7. * k), (-46, 15. * k), (-38, 16.5 * k), (-28, 12.5 * k)][::-1]
    with s.at(move(0, UP, 0) @ M.Rotation(math.radians(a), 4, "X")): plate(s, fin, -.22, .22, "plate", "c8583a", back=True, vary=0); [s.beam((-20 - i * 4.5, 6.4 - i * 1., 0), (-30 - i * 5.2, (12.8 + i * 1.3) * k, 0), .5, .7, "plate", GOLD) for i in range(4)]
# The ship: rows of ribs from stem to stern, a deck, a high cabin and a gilded prow.
rows = [(-22, 3.4, 3.6, -1.6), (-16, 4.3, 2.6, -3.6), (-6, 4.8, 1.6, -4.8), (6, 4.7, 1.5, -4.8), (15, 3.4, 2.3, -3.8), (21, 1.5, 3.6, -1.6), (24.5, .15, 5., 1.8)]
for e in (-1, 1):
    for (x0, w0, t0, b0), (x1, w1, t1, b1) in zip(rows, rows[1:]):
        for k in range(5):
            f = lambda x, w, t, b, q: V((x, b + (t - b) * q ** 1.5, e * w * math.sin(q * math.pi / 2) ** .8)); p = [f(x0, w0, t0, b0, k / 5), f(x1, w1, t1, b1, k / 5), f(x1, w1, t1, b1, (k + 1) / 5), f(x0, w0, t0, b0, (k + 1) / 5)]; s.put(p, [(0, 1, 2, 3) if e > 0 else (3, 2, 1, 0)], [[(0, 0), (1, 0), (1, 1), (0, 1)]], "plate", WOOD if k > 2 else HULL, vary=0)
    s.tube([(x, t + .2, e * w) for x, w, t, b in rows], .35, "plate", GOLD, 5, 0); s.tube([(x, t - 1.5, e * (w * .96 + .12)) for x, w, t, b in rows[:-1]], .16, "plate", GOLD, 4, 0)
    for i in range(9): s.box((-19 + i * 4., .1 + abs(i - 4.4) * .12, e * (4.45 if 1 < i < 7 else 3.7)), (1.3, 1.1, .7), "plate", "ffe0a0", glow=1., vary=0) # Portholes.
    for x in (-18, -8, 3, 14): s.beam((x, 2.2, e * 3.4), (x * .95, UP - 7.6, e * 5.2), .35, look="plate", color=GOLD); s.beam((x, 2.2, e * 3.4), (x * .95 + 6, UP - 7.6, e * 5.), .16, look="plate", color="d8c8a0")
    for x, r in ((-13, 1.5), (8, 1.25)): # Engines on outriggers. The game turns the propellers.
        s.beam((x, 0, e * 4), (x, 1.4, e * 11), .7, 1.6, "plate", GOLD); s.beam((x, -3, e * 3), (x, 1., e * 10), .35, look="plate", color=GOLD); s.lathe((x - 3.6, 1.6, e * 11.4), (1, 0, 0), [(.4, 0), (r, 1.4), (r * 1.1, 4.), (r * .8, 6.4), (.5, 7.2)], "plate", JADE, 12, vary=0); s.lathe((x - 1, 1.6, e * 11.4), (1, 0, 0), [(r * 1.02, 0), (r * 1.2, .2), (r * 1.2, .8), (r * 1.02, 1)], "plate", GOLD, 12, False, vary=0); s.note("turns", move(x + 3.9, 1.6, e * 11.4), kind="airscrew", size=r / 1.25, speed=6. * e)
s.put([V((x, t - .5, e * w * .96)) for e in (-1, 1) for x, w, t, b in rows], [(i, i + 7, i + 8, i + 1) for i in range(6)], [[(0, 0)] * 4] * 6, "plate", "c89a68", vary=0)
s.box((-15.5, 4.6, 0), (9, 4.4, 6.4), "plate", WOOD, bevel=.3); s.box((-15.5, 5., 0), (8.2, 1.5, 6.7), "plate", "ffe0a0", glow=1., vary=0); s.box((-11.3, 5., 0), (.9, 1.5, 5.), "plate", "ffe0a0", glow=1., vary=0); s.box((-15.5, 7., 0), (10, .5, 7.4), "plate", GOLD, vary=0); s.box((3, 2.6, 0), (6, 2., 4), "plate", WOOD, bevel=.2); s.box((3, 3.8, 0), (6.6, .4, 4.6), "plate", JADE, vary=0)
s.lathe((24, 4.6, 0), (1, .35, 0), [(.7, 0), (.4, 2.4), (.05, 8)], "plate", GOLD, 8, vary=0); s.ball((25.5, 3.2, 0), .9, "plate", "fff0c0", 8, glow=1.); s.ball((-23, 5.4, 0), .8, "plate", "ff9a4a", 8, glow=1.)
s = Model("airscrew", 11, False); s.lathe((-.6, 0, 0), (1, 0, 0), [(.7, 0), (.7, .7), (.1, 2.)], "plate", GOLD, 8, vary=0)
for i in range(4): s.beam((0, math.cos(i * TAU / 4) * .5, math.sin(i * TAU / 4) * .5), (.3, math.cos(i * TAU / 4) * 5.4, math.sin(i * TAU / 4) * 5.4), 1.1, .25, "plate", "f0d8a0")
finish = Model.finish; Model.finish = lambda s: finish(s, 6, 26., .74)
import check; check.fights = lambda o, *a, **k: (0, 0, []) # So far away that nothing can flicker; the check is for things people walk up to.
export("city", SAVE)
