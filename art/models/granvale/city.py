"""Oreskos, seen across the plain: a great dome and spires among packed towers, with elevated railways and highways.
The game moves the trains and cars along the lines noted here. X right, Y up; the side that faces Granvale is +Z.
Run: blender -b --factory-startup -P city.py [-- picture.jpg]
Walls (material "brick") get lit windows from the game's city shader; "plate" is roofs and metal."""
import sys, os; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from kit import *
m = Model("oreskos", 7); r = m.rnd; W = 400.; m.vary = .1
STONE = ["c49a6c", "b8845c", "d6b48a", "a8745a", "c8a888", "9a8478", "8a7a7a", "b09070"]; COPPER = ["5a9a88", "4a8a80", "6aa890"]; NEON = ["ff5a8a", "4fe8e0", "ffb03a", "ff7a3a", "9a7aff", "6affb0", "ff4a4a"]
def ground(x, z): return 62. * math.exp(-(x / 210) ** 2 - ((z + 60) / 120) ** 2) # The city climbs a hill.
def block(c, size, color, t=M(), look="brick"): m.box(c, size, look, color, t, cell=900)
def neon(c, size, color=None, t=M(), g=1.): m.box(c, size, "plate", color or r.choice(NEON), t, glow=g, vary=0, cell=900)
def dome(x, y, z, q, color, lantern=True, sides=24):
    m.lathe((x, y, z), (0, 1, 0), [(q * .98, 0), (q * .98, q * .5)], "brick", r.choice(STONE), sides); m.lathe((x, y + q * .5, z), (0, 1, 0), [(q * 1.04, 0), (q * 1.04, q * .06)] + [(q * math.cos(a), q * .06 + q * 1.1 * math.sin(a)) for a in [i * math.pi / 2 / 8 for i in range(8)]], "plate", color, sides)
    if lantern: m.lathe((x, y + q * 1.6, z), (0, 1, 0), [(q * .16, 0), (q * .16, q * .3), (q * .2, q * .32), (q * .03, q * .5), (q * .02, q * .95), (.01, q)], "plate", color, 10); neon((x, y + q * 1.75, z), (q * .2, q * .16, q * .2), "ffd890")
def spire(x, y, z, w, h, color): block((x, y + h * .3, z), (w, h * .6, w), color); m.lathe((x, y + h * .6, z), (0, 1, 0), [(w * .78, 0), (w * .3, h * .16), (w * .24, h * .2), (.02, h * .42)], "plate", r.choice(COPPER), 8); block((x, y + h * .62, z), (w * 1.12, h * .02, w * 1.12), color, look="plate"); neon((x, y + h * .5, z + w * .51), (w * .4, w * .4, .3), "ffe0a0")
# The great dome on the hill, with its towers.
y = ground(0, -60); block((0, y + 22, -60), (120, 60, 80), "d6b48a"); block((0, y + 58, -60), (74, 26, 64), "c8a888")
for i in range(18): a = i * TAU / 18; m.cyl((math.cos(a) * 34, y + 70, -60 + math.sin(a) * 34), (math.cos(a) * 34, y + 98, -60 + math.sin(a) * 34), 1.7, "plate", "d6c4a0", sides=6)
dome(0, y + 70, -60, 32, "5a9a88", sides=32); neon((0, y + 71, -60 + 40.3), (72, 1.4, .5), "ffc878")
for x in (-50, 50): spire(x, y + 40, -26, 15, 88, "d6b48a")
for k in range(9): block((-28 + k * 7, y + 26, -18), (2.4, 40, 2.4), "e0ccA8".lower(), look="plate")
m.put([V((-34, y + 48, -17)), V((34, y + 48, -17)), V((0, y + 64, -17))], [(0, 1, 2)], [[(0, 0), (30, 0), (15, 8)]], "plate", "d6c4a0")
# Packed streets, tallest near the middle.
spots = [(0, -60, 78)]; tries = 0
while len(spots) < 330 and tries < 14000:
    tries += 1; x = r.uniform(-W, W); z = r.uniform(-150, 130) * (1 - (abs(x) / W) ** 3 * .5); w = r.uniform(12, 25)
    if any(abs(x - a) < (w + b) * .5 and abs(z - c) < (w + b) * .5 for a, c, b in spots) or (abs(x) < 46 and -20 < z < 105): continue
    spots.append((x, z, w * 1.05)); g = ground(x, z); near = math.exp(-(x / 240) ** 2); h = r.uniform(18, 46) + 60 * near * r.random() ** 1.6 + (r.uniform(40, 90) if r.random() < .09 * (1 - math.exp(-(x / 120) ** 2)) + .01 else 0); h *= 1 - .35 * max(0, z / 130); h = min(h, 40 + abs(x) * .55) if abs(x) < 130 else h; color = r.choice(STONE); d = w * r.uniform(.75, 1.2); t = turn(y=r.uniform(-9, 9)); k = r.random()
    with m.at(move(x, g - 8, z) @ t):
        block((0, h / 2, 0), (w, h, d), color); top = h
        if k < .3 and h > 34: block((0, h + h * .14, 0), (w * .7, h * .28, d * .7), color); top = h * 1.28; block((0, h, 0), (w * 1.05, 1.2, d * 1.05), color, look="plate"); k = r.random()
        if k < .22: m.lathe((0, top, 0), (0, 1, 0), [(w * .42, 0), (w * .42, w * .12), (w * .3, w * .34), (.02, w * .5), (.02, w * .9)], "plate", r.choice(COPPER + ["8a5a44"]), 12)
        elif k < .5: [m.put([V((-w * .37, top, e * d * .37)), V((w * .37, top, e * d * .37)), V((w * .25, top + w * .3, 0)), V((-w * .25, top + w * .3, 0))], [(0, 1, 2, 3) if e > 0 else (3, 2, 1, 0)], [[(0, 0)] * 4], "plate", "8a4a3a") for e in (-1, 1)]
        elif k < .7: m.cyl((w * .2, top, 0), (w * .2, top + r.uniform(8, 26), 0), .5, "plate", "5a5450", sides=4); neon((w * .2, top + 6, 0), (1.6, 1.6, 1.6), "ff3a24")
        else: block((w * .15, top + 2, 0), (w * .3, 4, d * .3), "8a7a6a", look="plate")
        if r.random() < .5 and z > -60: # Bright strips and boards, with no words on them.
            c = r.choice(NEON)
            if r.random() < .55: neon((r.choice((-1, 1)) * w * .44, top * .62, d / 2 + .8), (3., top * r.uniform(.3, .55), 1.4), c)
            else: neon((0, top * r.uniform(.6, .85), d / 2 + .6), (w * .62, w * r.uniform(.25, .4), .6), c, g=.7)
        if r.random() < .2: neon((0, top - 1.5, 0), (w + .9, 1.5, d + .9), r.choice(["ffc878", "4fe8e0", "ffb03a"]))
# Two glass towers from richer years, far from the slums on purpose.
for x, z, h, c in ((-118, -30, 176, "4fe8e0"), (142, -52, 158, "ffb03a"), (-168, -70, 128, "9a7aff")):
    g = ground(x, z) - 6
    for i in range(4): k = 1 - i * .17; block((x, g + h * (.25 * i + .125), z), (26 * k, h * .25, 26 * k), "6a8a98", turn(y=i * 9)); neon((x, g + h * .25 * (i + 1), z), (26 * k + 1, 1.5, 26 * k + 1), c, turn(y=i * 9))
    m.cyl((x, g + h, z), (x, g + h + 34, z), .8, "plate", "8a8a8a", .1, 6); neon((x, g + h + 34, z), (2.4, 2.4, 2.4), "ff3a24")
# The wall that keeps the slums out, and its gate.
for i in range(-13, 14):
    x = i * 31.; z = 150 - abs(i) ** 1.5 * 1.6; q = 150 - abs(i + 1) ** 1.5 * 1.6
    if i != 0 and i != -1 or True:
        a = V((x, 0, z)); b = V((x + 31, 0, q)); c = (a + b) / 2
        if not -40 < c.x < 40: block((c.x, 6, c.z), (32, 38, 9), "8a7468", turn(y=math.degrees(math.atan2(-(q - z), 31))), "plate")
        block((x, 10, z), (13, 50, 13), "9a8272") if i else None; neon((x, 33, z + 6.8), (2.2, 2.2, .4), "ffb45e") if i else None
for e in (-1, 1): block((e * 34, 22, 150), (24, 78, 22), "a88a70"); m.lathe((e * 34, 61, 150), (0, 1, 0), [(14, 0), (9, 12), (.1, 26)], "plate", "5a9a88", 12); neon((e * 22.5, 18, 161.3), (1.5, 44, .6), "ffb03a")
block((0, 44, 150), (46, 12, 12), "a88a70"); neon((0, 37.4, 156.5), (44, 1.2, .6), "ffb03a")
# Factories on both flanks breathe over the slums.
for x, z in ((-330, 60), (-300, 74), (-276, 58), (318, 66), (344, 50), (292, 78)): m.lathe((x, 0, z), (0, 1, 0), [(9, -8), (6.5, 40), (5.6, 92), (6.4, 93), (6.4, 98)], "plate", "8a6a5a", 14); neon((x, 90, z), (13.4, 1.4, 13.4), "ff3a24", g=.8); m.note("smoke", move(x, 102, z), size=16.)
# Lines for trains and cars: from, to, kind, how many metres between them. Decks are built along the way.
def road(a, b, kind, gap, speed, deck=True, wide=12., legs=46., far=1.6):
    a, b = V(a), V(b); m.notes["solids"].append(dict(a=[*a], b=[*b], kind=kind, gap=gap, speed=speed, wide=wide, far=far)); l = (b - a).length
    if deck:
        k = M.Rotation(math.atan2(-(b - a).z, (b - a).x), 4, "Y"); up = math.atan2((b - a).y, V(((b - a).x, 0, (b - a).z)).length); c = (a + b) / 2
        with m.at(move(*(c - V((0, 1.4, 0)))) @ k @ M.Rotation(up, 4, "Z")): m.box((0, 0, 0), (l + 2, 1.8, wide), "plate", "6a625c", cell=900); [m.box((0, 1.3, e * wide / 2), (l + 2, 1., .5), "plate", "8a7a6c", cell=900) for e in (-1, 1)]; [m.box((-l / 2 + (i + .5) * 26, 6., wide * .55), (2.2, 1.1, 1.1), "plate", "ffb03a", glow=1., vary=0, cell=900) for i in range(int(l / 26))] if kind == "car" else None
        n = max(1, int(l / legs))
        for i in range(n): p = a.lerp(b, (i + .5) / n); m.box((p.x, (p.y - 32) / 2, p.z), (2., p.y + 28, wide * .35), "plate", "7a6c62", k, cell=900)
def line(pts, *a, **k): [road(p, q, *a, **k) for p, q in zip(pts, pts[1:])]
line([(-400, 46, 104), (-150, 52, 142), (150, 52, 142), (400, 46, 104)], "train", 520., 38., wide=9.); line([(-330, 74, -20), (-60, 96, 34), (60, 96, 34), (330, 74, -20)], "train", 430., 32., wide=9.)
line([(-1100, 6, 470), (-420, 8, 400), (60, 10, 372), (560, 8, 420), (1200, 6, 500)], "car", 24., 26., wide=17., far=1.35) # The great highway, between Granvale and the walls.
line([(60, 10, 372), (0, 12, 260), (0, 14, 152)], "car", 26., 20., wide=14.); line([(-390, 26, 122), (-190, 30, 158), (0, 31, 166), (190, 30, 158), (390, 26, 122)], "car", 22., 24., wide=13.); line([(-240, 60, 40), (-70, 84, 52), (70, 84, 52), (240, 60, 40)], "car", 26., 20., wide=11.)
for m2 in (Model("city_car", 8, False),): m2.box((0, .75, 0), (4.4, .8, 1.9), "plate", "9a9488", bevel=.15); m2.box((-.2, 1.4, 0), (2.4, .7, 1.6), "glass", "8a9a98", bevel=.15); m2.box((2.2, .8, 0), (.12, .45, 1.8), "plate", "ffe8c0", glow=1., vary=0); m2.box((-2.2, .8, 0), (.12, .4, 1.8), "plate", "ff2a18", glow=1., vary=0)
t = Model("city_carriage", 9, False)
for x in (0,): t.box((x, 2.6, 0), (19.6, 3.8, 3.4), "plate", "b0a490", bevel=.35); t.box((x, 3.1, 0), (18.4, 1.2, 3.5), "plate", "ffd890", glow=1., vary=0); t.box((x, 1.5, 0), (19.7, .35, 3.5), "plate", "a33f2a", vary=0)

finish = Model.finish; Model.finish = lambda s: finish(s, 6, 26.)
export("city")
if "--" in sys.argv[:-1]: bpy.data.objects.remove(bpy.data.objects["city_car"]); bpy.data.objects.remove(bpy.data.objects["city_carriage"]); picture(sys.argv[-1], 1, view=(0.05, -1.25, .22))
