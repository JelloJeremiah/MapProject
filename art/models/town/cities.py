"""Cities seen from two kilometres away. They are built like Oreskos in ../granvale/city.py: real towers on rising ground, dense at the
heart and thin at the edge, with something that breaks the skyline. X right, Y up, metres; the side that is looked at is +Z.
Look "brick" gets thousands of windows from the city shader, "plate" is plain."""
from forms import *
def block(m, c, size, color, t=M(), look="brick", g=0.): m.box(c, size, look, color, t, cell=900, glow=g, vary=0 if g else None)
def hill(x, z, h=48., w=230., d=130.): return h * math.exp(-(x / w) ** 2 - ((z + 70) / d) ** 2)
def spots(r, n, w, d, near):
    """Places for towers, close together at the heart. The tallest come first."""
    got = []; tries = 0
    while len(got) < n and tries < n * 60:
        tries += 1; x, z = r.gauss(0, w), r.uniform(-1, .7) * d; q = near * (.75 + abs(x) / w * .4)
        if abs(x) < w * 2.7 and all((x - a) ** 2 + ((z - b) * 1.4) ** 2 > q * q for a, b in got): got.append((x, z))
    return sorted(got, key=lambda p: (p[0] / w) ** 2 + (p[1] / d) ** 2)
def smokestack(m, x, z, h, r, color="a8745e", smoke=0.):
    y = hill(x, z) - 8; m.lathe((x, y, z), (0, 1, 0), [(r, 0), (r * .62, h * .92), (r * .8, h * .94), (r * .8, h), (r * .5, h)], "plate", color, 12); m.lathe((x, y + h * .8, z), (0, 1, 0), [(r * .7, 0), (r * .72, h * .05)], "plate", "e0d0b8", 12, False)
    if smoke: m.note("smoke", move(x, y + h + 6, z), size=smoke)
def works_city():
    m = Model("steam", 5); r = m.rnd; m.vary = .1; SOOT = ["a07a68", "8f7468", "a88a74", "7f7470", "94806c"]; ROOF = ["5f6468", "6a5a52", "56605e"]
    for i, (x, z) in enumerate(spots(r, 210, 190, 170, 17)):
        c = math.exp(-(x / 150) ** 2); w, d = r.uniform(12, 24), r.uniform(12, 20); h = r.uniform(14, 26) + c * r.uniform(4, 40); y = hill(x, z) - 8; a = r.uniform(-9, 9); col = r.choice(SOOT)
        with m.at(move(x, y, z) @ turn(y=a)):
            block(m, (0, h / 2, 0), (w, h, d), col); k = r.random(); roof = r.choice(ROOF)
            if k < .4: m.put([(-w / 2 - 1, h, d / 2 + 1), (w / 2 + 1, h, d / 2 + 1), (w / 2 + 1, h, -d / 2 - 1), (-w / 2 - 1, h, -d / 2 - 1), (-w / 2 - 1, h + d * .4, 0), (w / 2 + 1, h + d * .4, 0)], [(0, 1, 5, 4), (2, 3, 4, 5), (1, 2, 5), (3, 0, 4)], [[(0, 0)] * 4, [(0, 0)] * 4, [(0, 0)] * 3, [(0, 0)] * 3], "plate", roof)
            elif k < .6: [m.put([(-w / 2 + w / 3 * j, h, e * d / 2) for e in (1, -1)] + [(-w / 2 + w / 3 * (j + 1), h, e * d / 2) for e in (1, -1)] + [(-w / 2 + w / 3 * j, h + 5, e * d / 2) for e in (1, -1)], [(0, 2, 4), (3, 1, 5), (2, 3, 5, 4), (1, 0, 4, 5)], [[(0, 0)] * 3, [(0, 0)] * 3, [(0, 0)] * 4, [(0, 0)] * 4], "plate", roof) for j in range(3)]
            else: block(m, (w * r.uniform(-.2, .2), h + 3, 0), (w * .5, 8, d * .6), col); [m.lathe((w * q, h - 1, d * .2), (0, 1, 0), [(1., 0), (.8, r.uniform(8, 14))], "plate", "6a5f58", 7) for q in (-.35, .36)]
            if r.random() < .3: m.lathe((w * .25, h, -d * .1), (0, 1, 0), [(3., 0), (3., 1), (4., 1.4), (4., 7), (.4, 9.5)], "plate", "7a5a46", 10)
    for x, z, h, q in ((-95, -40, 175, 9), (-62, -95, 210, 10), (70, -70, 190, 9.5), (128, -20, 150, 8.5), (-210, -30, 140, 8), (245, -60, 155, 8), (18, 20, 120, 7), (-300, 10, 110, 7), (170, 40, 105, 6.5)): smokestack(m, x, z, h, q, r.choice(SOOT), 9. if h > 150 else 6.)
    for x, z, q, h in ((-150, 60, 27, 40), (-94, 78, 22, 34), (190, 72, 30, 44), (330, 40, 24, 36)): # Gasholders in their iron frames.
        y = hill(x, z) - 8; m.lathe((x, y, z), (0, 1, 0), [(q * .92, 0), (q * .92, h * .66), (q * .6, h * .78), (.5, h * .84)], "plate", "7a8078", 24); [m.box((x + math.cos(a) * q, y + h / 2, z + math.sin(a) * q), (1.4, h, 1.4), "plate", "5a544e", cell=900) for a in [i * TAU / 14 for i in range(14)]]; [m.lathe((x, y + v * h, z), (0, 1, 0), [(q - .7, 0), (q + .7, 0), (q + .7, 1.4), (q - .7, 1.4)], "plate", "5a544e", 24, False) for v in (.5, .97)]
    with m.at(move(-8, hill(-8, -80) - 8, -80)): # The great furnace hall, the crown of the city.
        block(m, (0, 34, 0), (92, 68, 52), "9a7464"); o = [(math.cos(math.pi * i / 16) * 46, 68 + math.sin(math.pi * i / 16) * 30) for i in range(17)]; plate(m, o, -26, 26, "plate", "6a7470", back=True); [plate(m, [(a * 1.03, b + 1.2) for a, b in o], z, z + 2.4, "plate", "4f4a46", back=True) for z in (-26, -9, 8, 24)]
        m.lathe((0, 82, 26), (0, 0, 1), [(11, 0), (11, 1.6), (9.4, 1.9)], "plate", "d8b070", 28, glow=.6); [m.lathe((e * 52, 0, 8), (0, 1, 0), [(9, 0), (9, 96), (11, 98), (11, 104), (7, 106), (6.5, 118), (.6, 142)], "brick" if i else "brick", "94705e", 10) for i, e in enumerate((-1, 1))]
    for x0, x1, y, z in ((-330, -120, 26, 105), (120, 380, 30, 100)): # Viaducts.
        m.box(((x0 + x1) / 2, y, z), (x1 - x0, 4, 9), "plate", "7a6a5e", cell=900); [m.box((x, y / 2 - 8, z), (5, y + 14, 8), "plate", "8a7466", cell=900) for x in range(x0, x1 + 1, 21)]
    return m
def crown_city():
    m = Model("brass", 6); r = m.rnd; m.vary = .07; PALE_ = ["d8c8a8", "cdbb9c", "e0d2b6", "c0a48c", "b88a74"]; GREEN_ = ["6fa48e", "7fae98", "5f9484"]; SLATE = ["5f6a78", "6a7280"]
    for x, z in spots(r, 190, 180, 165, 18):
        c = math.exp(-(x / 140) ** 2); w, d = r.uniform(13, 24), r.uniform(12, 20); h = r.uniform(16, 28) + c * r.uniform(6, 46); col = r.choice(PALE_); roof = r.choice(SLATE + GREEN_[:1])
        with m.at(move(x, hill(x, z) - 8, z) @ turn(y=r.uniform(-8, 8))):
            block(m, (0, h / 2, 0), (w, h, d), col); block(m, (0, h, 0), (w + 1.6, 1.6, d + 1.6), "e8dcc4", look="plate"); g = (w / 2, d / 2); i = 3.5; e = r.uniform(7, 11); m.put([(a * g[0], h, b * g[1]) for a, b in ((-1, 1), (1, 1), (1, -1), (-1, -1))] + [(a * (g[0] - i), h + e, b * (g[1] - i)) for a, b in ((-1, 1), (1, 1), (1, -1), (-1, -1))], [(0, 1, 5, 4), (1, 2, 6, 5), (2, 3, 7, 6), (3, 0, 4, 7), (4, 5, 6, 7)], [[(0, 0)] * 4] * 5, "plate", roof)
            q = r.random()
            if q < .22: m.lathe((w / 2 - 1, 0, d / 2 - 1), (0, 1, 0), [(4.2, 0), (4.2, h + e), (5., h + e + .6), (5., h + e + 2.4)], "brick", col, 10); dome(m, h + e + 2.2, .1, "6fa48e") if 0 else m.lathe((w / 2 - 1, h + e + 2.2, d / 2 - 1), (0, 1, 0), [(4.6 * math.cos(a), 6. * math.sin(a)) for a in [k * math.pi / 14 for k in range(7)]] + [(.5, 6.4), (.1, 13)], "plate", r.choice(GREEN_), 12)
            elif q < .5: [m.box((w * k, h + e + 2, 0), (2, 6, 3), "plate", "a87a68", cell=900) for k in (-.25, .22)]
    for x, z, h, q in ((-120, -50, 118, 8.5), (96, -80, 134, 9), (190, -10, 92, 7), (-230, -20, 88, 7), (40, 10, 84, 6.5)): # Spires and clock towers.
        with m.at(move(x, hill(x, z) - 8, z)): block(m, (0, h / 2, 0), (q * 2, h, q * 2), "dccdae"); [block(m, (0, h * v, 0), (q * 2 + 2.4, 2, q * 2 + 2.4), "efe4cc", look="plate") for v in (.55, .8, 1.)]; m.lathe((0, h, 0), (0, 1, 0), [(q * 1.02, 0), (q * .96, q * 1.1), (q * .5, q * 2.1), (q * .46, q * 3), (q * .1, q * 4), (.2, q * 6)], "plate", r.choice(GREEN_), 8); m.lathe((0, h * .9, q), (0, 0, 1), [(q * .62, 0), (q * .62, .9), (.01, 1.)], "plate", "ffe8b8", 20, glow=.7)
    with m.at(move(-6, hill(-6, -90) - 8, -90)): # The dome everybody steers by.
        block(m, (0, 27, 0), (120, 54, 56), "dccdae"); block(m, (0, 54.5, 0), (123, 3, 59), "efe4cc", look="plate"); [m.box((-57 + i * 6, 30, 28.8), (2, 46, 2), "plate", "efe4cc", cell=900) for i in range(20)]; m.lathe((0, 54, 0), (0, 1, 0), [(33, 0), (33, 26), (36, 27), (36, 31)], "brick", "dccdae", 28); m.lathe((0, 84, 0), (0, 1, 0), [(33.5 * math.cos(a) ** .85, 42 * math.sin(a)) for a in [k * math.pi / 20 for k in range(10)]] + [(6, 42), (6, 52), (7, 53), (4, 60), (.4, 84)], "plate", "6fa48e", 28)
        [m.lathe((e * 52, 54, 12), (0, 1, 0), [(10, 0), (10, 16), (11.4, 17), (10.4, 20), (8.6, 26), (5, 30), (1, 33), (.2, 44)], "plate", "7fae98", 14) for e in (-1, 1)]
    for x0, x1, y, z in ((-380, -110, 24, 104), (110, 380, 24, 104)): # A long bridge on arches.
        m.box(((x0 + x1) / 2, y, z), (x1 - x0, 4, 11), "plate", "d8c8a8", cell=900); [m.box((x, y / 2 - 8, z), (4.4, y + 14, 9), "plate", "cdbb9c", cell=900) for x in range(x0, x1 + 1, 18)]
    return m
def bright_city():
    m = Model("future", 8); r = m.rnd; m.vary = .04; WHITE = ["eceae2", "e2e4e2", "f0e8d8", "d4dee0"]; SIGN = ["c08a4a", "4f9a98", "d8b070"]
    def needle(x, z, h, q, turned=0.):
        """A tower that swells and narrows as it rises, with white floors laid around it."""
        with m.at(move(x, hill(x, z) - 8, z)):
            n = max(5, int(h / 16)); f = lambda t: q * (1.02 - .3 * t - .42 * t ** 3 + .2 * math.sin(t * math.pi)); col = r.choice(WHITE); m.lathe((0, 0, 0), (0, 1, 0), [(f(i / n), h * i / n) for i in range(n + 1)], "brick", col, 18); [m.lathe((0, h * i / n - 1, 0), (0, 1, 0), [(f(i / n) * .98, 0), (f(i / n) + 1.8, .5), (f(i / n) + 1.8, 1.9), (f(i / n) * .98, 2.4)], "plate", "fbf8f0", 18, False) for i in range(1, n + 1)]
            m.lathe((0, h, 0), (0, 1, 0), [(f(1.), 0), (f(1.) * .5, q * .7), (q * .06, q * 1.1), (.2, q * 3.4)], "plate", r.choice(SIGN), 14)
    def slice_(x, z, w, d, h, a):
        """Two blades of different height, leaning on each other."""
        with m.at(move(x, hill(x, z) - 8, z) @ turn(y=a)):
            col = r.choice(WHITE)
            for e, k, o in ((-1, 1., 0), (1, r.uniform(.62, .84), d * .16)):
                g = [(-w / 2, 0), (w / 2, 0), (w / 2 * .9, h * k - w * (.5 if e < 0 else .1)), (w / 2 * .3, h * k), (-w / 2 * .9, h * k - w * (.1 if e < 0 else .5))]; plate(m, g, -d / 2 * (1 if e < 0 else 0) + o * 0, d / 2 * (1 if e > 0 else 0) + .01, "brick", col, back=True, t=move(e * w * .16, 0, 0))
            [m.box((e * w * .16 + e * w * .47, h * .3, 0), (1.4, h * .6, d + 2), "plate", "fbf8f0", cell=900) for e in (-1, 1)]
    for i, (x, z) in enumerate(spots(r, 150, 185, 165, 21)):
        c = math.exp(-(x / 130) ** 2) * math.exp(-((z + 50) / 170) ** 2); h = r.uniform(16, 34) + c * r.uniform(20, 120); k = r.random()
        if k < .4: needle(x, z, h, r.uniform(7.5, 11.5))
        elif k < .7: slice_(x, z, r.uniform(16, 24), r.uniform(11, 16), h * .9, r.uniform(-24, 24))
        else:
            with m.at(move(x, hill(x, z) - 8, z)): q = r.uniform(12, 19); l = max(2, int(h * .55 / 7)); col = r.choice(WHITE); [(m.lathe((0, j * 7, 0), (0, 1, 0), [(q * (1 - j / l * .45) - 1, 0), (q * (1 - j / l * .45) - 1, 5.2)], "brick", col, 20, False), m.lathe((0, j * 7 + 5, 0), (0, 1, 0), [(q * (1 - j / l * .45) + 1, 0), (q * (1 - j / l * .45) + 1.4, 1.), (q * (1 - j / l * .45) + .6, 2.)], "plate", "fbf8f0" if j % 2 else "8aa878", 20)) for j in range(l)]
    needle(-14, -70, 300, 19); needle(34, -96, 236, 16); needle(-72, -88, 214, 15)
    with m.at(move(-14, hill(-14, -70) + 168, -70) @ turn(x=9)): # A ring around the tallest: the station of the airships.
        m.lathe((0, 0, 0), (0, 1, 0), [(58, -3.4), (66, -2), (67, 0), (66, 2), (58, 3.4), (57, 0), (58, -3.4)], "plate", "fbf8f0", 56, False); m.lathe((0, -.5, 0), (0, 1, 0), [(67.2, 0), (67.4, .5), (67.2, 1.)], "plate", "ffe2b0", 56, False, glow=.9); [m.beam((math.cos(a) * 16, -6, math.sin(a) * 16), (math.cos(a) * 58, 0, math.sin(a) * 58), 2., look="plate", color="d8b070") for a in [i * TAU / 6 for i in range(6)]]
    for x0, x1, y, z in ((-400, -40, 34, 96), (60, 420, 40, 90)): # Rails on slim legs.
        m.box(((x0 + x1) / 2, y, z), (x1 - x0, 2.6, 7), "plate", "f2eee4", cell=900); [m.lathe((x, -10, z), (0, 1, 0), [(1.6, 0), (1., y * .7), (3.2, y + 9)], "plate", "f2eee4", 8) for x in range(x0, x1 + 1, 40)]
    return m
works_city(); crown_city(); bright_city()
for m in kit.models: m.ground = False
