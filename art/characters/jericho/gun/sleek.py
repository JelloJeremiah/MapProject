"""The slender look: long, thin and flush, after the owner's reference. Run after shape.py, in the same namespace.
What keeps it serious: the barrel is some 10 cm high, cut off flat, the steel above leading and the black below slim, some 4 wide over 50 long, parts lie flush with thin seams, few large planes,
one quiet dark metal, tiny screws, and edges only a little lighter than their surface (bright outlines look like a cartoon)."""
SOLVER = 'MANIFOLD'
def quiet(name, c, rough, edge, **k): return mat(name, c, 1, rough, .06, 60, grime=.25, polish=.2, **k), mat(name + 'Edge', edge, 1, max(rough - .08, .15), .1, 90, grime=.2)
GUN = quiet('SleekGun', (.120, .124, .134), .34, (.26, .265, .28)); INK = quiet('SleekInk', (.034, .036, .042), .38, (.105, .11, .12)); SILVER = quiet('SleekSilver', (.30, .30, .31), .26, (.55, .55, .56))
for m in (GUN, INK, SILVER): EDGE[m[0]] = m[1]
GUN, INK, SILVER = GUN[0], INK[0], SILVER[0]
RUBBER = mat('SleekGrip', (.016, .016, .018), 0, .55, .15, 260, bump=.5, grime=.6)
for o in [o for o in PIECES if not o.name.startswith(('scarf_strip', 'grip_scale'))]: PIECES.remove(o); bpy.data.objects.remove(o)
def fine(pts, x0, x1, m, cham=0., inset=None, both=True, cut=()): return slab(pts, x0, x1, m, cham, inset, both, .035, cut)
def pin(f, u, s, x, r=.2, m=None): return lathe([(s * (x - .1), 0), (s * (x - .1), r), (s * (x + .03), r), (s * (x + .03), r * .45), (s * (x - .04), r * .4), (s * (x - .04), 0)], m or SILVER, 20, .015, f=f, u=u, along='x')
def seam(pts, s, x, wide=.085, deep=.32):
    """A thin panel line cut into a side."""
    q = [Vector(p) for p in pts]; up, down = [], []
    for i, p in enumerate(q):
        a = (p - q[i - 1]).normalized() if i else (q[1] - p).normalized(); b = (q[i + 1] - p).normalized() if i < len(q) - 1 else a; n = Vector((-(a + b).y, (a + b).x)).normalized() * wide / max(.4, math.sqrt((1 + a.dot(b)) / 2)); up.append(tuple(p + n)); down.append(tuple(p - n))
    return cutter(up + down[::-1], s * (x - deep), s * (x + 1))
def capsule(f0, f1, u, h): return [(f1 + h * math.sin(i * PI / 8), u + h * math.cos(i * PI / 8)) for i in range(9)] + [(f0 - h * math.sin(i * PI / 8), u - h * math.cos(i * PI / 8)) for i in range(9)]
HUB, ORBIT = 6.2, 1.95; LOW = HUB - ORBIT # the drum's middle, its ring of chambers, and the barrel in line with the lowest

# ---------- the slide: one long level plane over the barrel, cut off flat with it ----------
W, END, TOP, SUNK = 2.15, 63.0, 10.55, 1.6 # END is the one flat face that slide, barrel and keel share
SLIDE = [(16.2, 5.15), (15.1, 6.05), (12.95, 6.45), (11.9, 8.5), (11.9, 10.05), (12.4, TOP), (END, TOP), (END, 6.15), (60.15, 6.15), (59.15, 5.15)] # reaches down to just above the light
cuts = [cutter([(51.0, 7.1), (58.4, 7.1), (59.8, 9.2), (52.4, 9.2)], -4, 4)] # open near the muzzle, to look light
cuts += [cutter([(END - .9, 6.85), (END + 1, 6.85), (END + 1, 9.85), (END - .9, 9.85)], -1.45, 1.45)] # the vent in its face, filled with louvres below
for s, _ in SIDES:
    cuts += [seam([(15.6, 6.45), (36.0, 6.45), (37.0, 7.3), (48.6, 7.3), (49.6, 6.45), (58.6, 6.45), (59.4, 7.2), (62.45, 7.2)], s, W), seam([(62.45, 6.4), (62.45, 10.3)], s, W), seam([(34.2, 10.2), (31.95, 6.5)], s, W)]
    cuts += [cutter([(40.6 + i * 1.5, 8.2), (40.95 + i * 1.5, 8.2), (41.85 + i * 1.5, 9.2), (41.5 + i * 1.5, 9.2)], s * (W - .5), s * 4) for i in range(5)]
slide = [fine(SLIDE, -W, W, GUN, .4, .4, cut=cuts)] + [pin(f, u, s, W) for s, _ in SIDES for f, u in ((13.3, 9.5), (31.4, 9.5), (49.6, 9.5), (61.5, 9.5), (61.5, 6.7))]
slide += [fine([(END - .85, u), (END - .1, u + .3), (END - .1, u + .52), (END - .85, u + .22)], -1.5, 1.5, INK) for u in (6.95, 7.62, 8.29, 8.96)]
slide += [rod(50.4, 60.6, .42, SILVER, .03, 28, u=8.1), *[tube(f, f + .3, .4, .56, INK, .03, 28, u=8.1) for f in (53.0, 53.7, 54.4, 55.1, 55.8, 56.5, 57.2)]] # a guide rod, seen through the window
piece('slide', slide, (6, 9, 0), (0, 5, 0))
piece('spine', [fine([(13.0, 5.4), (13.0, 6.6), (END - .4, 6.6), (END - .4, 5.4)], -1.25, 1.25, INK)], (4, 5, 0))
teeth = [cutter([(16.4 + i * .8, 10.85), (16.75 + i * .8, 10.85), (16.75 + i * .8, 12), (16.4 + i * .8, 12)], -2, 2) for i in range(22)]
piece('rib', [fine([(13.6, 10.45), (35.0, 10.45), (34.4, 11.15), (14.2, 11.15)], -.6, .6, INK, .08, .08, cut=teeth), fine([(35.6, 10.45), (61.6, 10.45), (61.6, 10.85), (36.0, 10.85)], -.42, .42, INK, .08, .08)], (8, 15, 0), (0, 8, 0))
piece('sight_front', [fine([(57.8, 10.5), (61.4, 10.5), (61.2, 11.8), (60.7, 11.8), (59.2, 11.1)], -.2, .2, SILVER, .05)], (15, 13, 0), (0, -20, 0))
for s, n in SIDES: piece('inlay_' + n, [leaves([(15.4, 7.7), (19.0, 8.5), (23.0, 8.2), (28.6, 9.0)], lambda a, b, h, s=s: P(a, b, s * (W + h * .35)), .95, 13, stem=.045)], (3, 10, s * 9))

# ---------- the barrel: a long eight-sided bar with one thin line of light ----------
B, SPAN = 1.62, 12.6; slits = [cutter(capsule(f, f + SPAN, LOW, .21), -4, 4) for f in (17.6, 31.6, 45.6)]
bar = fine([(13.0, LOW - 1.4), (13.0, LOW + 1.4), (61.0, LOW + 1.4), (61.0, LOW - 1.4)], -B, B, INK, .6, .6, cut=[rod(10, 70, .95, INK, 0, 32, u=LOW), *slits])
piece('barrel', [bar, *[fine([(f, LOW - .38), (f + SPAN + .3, LOW - .38), (f + SPAN + .6, LOW), (f + SPAN + .3, LOW + .38), (f, LOW + .38), (f - .3, LOW)], s * (B - .1), s * (B + .05), SILVER, 0, both=False, cut=[cutter(capsule(f + .15, f + SPAN + .15, LOW, .21), -4, 4)]) for f in (17.45, 31.45, 45.45) for s, _ in SIDES]], (11, -2, 0))
def thread():
    bm = bmesh.new(); R = []
    for i in range(141):
        f = 10.4 + 49.6 * i / 140; r = .78 + .07 * math.sin(f * 1.3) + .04 * math.sin(f * 3.1 + 1); r *= min(1, .22 + (60 - f) / 5); R.append([bm.verts.new(P(f, LOW + math.sin(a) * r, math.cos(a) * r)) for a in [j * PI / 7 for j in range(14)]])
    for a, b in zip(R, R[1:]):
        for j in range(14): bm.faces.new((a[j], a[(j + 1) % 14], b[(j + 1) % 14], b[j]))
    bm.faces.new(R[0]); bm.faces.new(R[-1]); return thing(bm, PHASE, 0)
piece('lance', [thread()], (3, 0, 0))
# ---------- the end: steel wraps down round the barrel, whose mouth lies deep inside ----------
MOUTH = 1.5 # how wide the opening is; the barrel itself ends SUNK behind the flat face
hood = [cutter(capsule(60.9, 61.9, LOW, .17), -5, 5), rod(50, 70, .96, INK, 0, 40, u=LOW), rod(END - SUNK, 70, MOUTH, INK, 0, 64, u=LOW)] # a port on each side, the bore, the opening
for s, _ in SIDES: hood += [seam([(62.45, 1.4), (62.45, 5.9)], s, W), seam([(60.55, 2.9), (61.05, 1.95), (62.45, 1.95)], s, W)]
piece('shroud', [fine([(59.25, 5.08), (60.2, 6.07), (END, 6.07), (END, 1.0), (60.5, 1.0)], -W, W, GUN, .4, .4, cut=hood), tube(END - .12, END + .04, MOUTH, MOUTH + .13, SILVER, .02, 64, u=LOW),
    *[rod(END - .1, END + .03, .15, SILVER, .03, 16, u=u, x=s * 1.45) for u in (1.5,) for s, _ in SIDES]] + [pin(f, u, s, W) for s, _ in SIDES for f, u in ((60.45, 5.4), (61.75, 1.5))], (20, -4, 0))
notches = [rod(END - SUNK + .25, 70, .15, INK, 0, 12, u=LOW + math.sin(a) * 1.28, x=math.cos(a) * 1.28) for a in [i * PI / 5 for i in range(10)]]
piece('muzzle', [tube(END - SUNK - .3, END - SUNK + .55, .95, MOUTH - .01, INK, .05, 64, u=LOW, cut=notches), tube(END - SUNK, END - SUNK + .75, .90, 1.06, SILVER, .04, 48, u=LOW), tube(60.7, END - SUNK + .1, .84, .93, PHASE, 0, 32, u=LOW)], (14, -1, 0))

# ---------- the keel: slimmer than the slide above, so that one leads, with fine slanted ribs ----------
K = 1.3; KEEL = [(13.0, 3.0), (61.0, 3.0), (61.0, 1.25), (13.0, 1.25)]
ribs = [cutter([(22.6 + i * .85, 1.75), (23.0 + i * .85, 1.75), (23.6 + i * .85, 2.5), (23.2 + i * .85, 2.5)], s * (K - .18), s * 3) for i in range(42) for s, _ in SIDES]
piece('keel', [fine(KEEL, -K, K, INK, .25, .25, cut=ribs)] + [pin(f, u, s, K, .17) for s, _ in SIDES for f, u in ((20.9, 2.1), (59.4, 2.1))], (5, -8, 0), (0, -5, 0))

# ---------- the frame: slim, flush, running down into the grip ----------
F = 1.7
root = [(10.75, 10.45), (11.8, 10.45), (11.8, 8.4), (12.8, 6.3), (14.9, 5.9), (15.9, 5.0), (15.9, 3.4), (14.6, 2.6), (14.0, 1.15), (13.6, .85), (11.2, .85), (10.75, 1.0)]
piece('yoke', [fine(root, -1.95, 1.95, GUN, .35, .4, cut=[rod(9, 18, 1.0, INK, 0, 32, u=LOW)]), tube(10.35, 11.2, .75, 1.0, GOLD, .03, 32, u=LOW)] + [pin(f, u, s, 1.95) for s, _ in SIDES for f, u in ((11.5, 7.6), (12.5, 1.8))], (1, 0, 0))
piece('top_strap', [fine([(1.0, 9.6), (10.8, 9.6), (10.8, 10.5), (1.0, 10.5)], -1.35, 1.35, GUN, .2, .2), fine([(1.4, 10.3), (3.0, 10.4), (2.7, 11.35), (1.9, 11.35)], -.75, .75, INK, .1, cut=[cutter([(0, 10.95), (5, 10.95), (5, 12), (0, 12)], -.2, .2)])], (0, 10, 0), (0, 6, 0))
piece('lower_strap', [fine([(.6, 1.0), (10.8, 1.0), (10.8, 2.65), (.6, 2.65)], -1.5, 1.5, GUN, .22, .25), *[words('PROBABLY LOADED', 2.1, 1.55, s, 1.48, .56) for s, _ in SIDES]], (1, -6, 0))
REAR = [(1.25, 1.0), (1.25, 10.45), (-1.5, 10.45), (-5.6, 8.6), (-8.9, 6.75), (-9.1, 6.1), (-7.7, 5.7), (-7.1, 4.4), (-6.95, 1.5), (-.4, 1.0)]
lines = [seam([(-6.6, 5.2), (-4.9, 5.2), (-3.9, 3.2), (.9, 3.2)], s, F) for s, _ in SIDES] + [cutter([(-6.9 + i * .62, 5.95), (-6.62 + i * .62, 5.95), (-6.0 + i * .62, 6.95), (-6.28 + i * .62, 6.95)], s * (F - .15), s * 3) for i in range(4) for s, _ in SIDES]
piece('frame', [fine(REAR, -F, F, GUN, .5, .5, cut=[cutter([(-2.0, 8.6), (-2.0, 12), (-7, 12), (-4.6, 8.6)], -.42, .42), *lines]), tube(1.0, 1.65, .5, 3.0, INK, .05, 56, u=HUB)] + [pin(f, u, s, F) for s, _ in SIDES for f, u in ((-5.6, 3.4), (.3, 2.2), (.4, 9.6))], (-8, 2, 0))
piece('hammer', [fine([(-2.4, 8.7), (-2.2, 10.5), (-3.1, 11.3), (-5.6, 12.0), (-5.9, 11.75), (-4.5, 10.9), (-4.1, 9.9), (-3.9, 8.7)], -.34, .34, SILVER, .08)], (-13, 8, 0), (0, 35, 0))
for s, n in SIDES: # his crest, small, with a light for each element
    k = dict(f=-1.9, u=6.6, along='x'); parts = [lathe([(s * (F - .1), 0), (s * (F - .1), 1.5), (s * (F + .10), 1.5), (s * (F + .16), 1.42), (s * (F + .16), .98), (s * (F + .08), .92), (s * (F + .08), 0)], INK, 48, .02, **k), tube(s * (F + .05), s * (F + .15), .78, .87, GOLD, .015, 40, **k)]
    parts += [rod(s * (F + .1), s * (F + .19), .085, ELEMENTS[i], 0, 12, f=-1.9 + math.cos(a + PI / 6) * 1.2, u=6.6 + math.sin(a + PI / 6) * 1.2, along='x') for i, a in enumerate(at)]
    parts += [slab(shift([(0, .82), (.13, .48), (.06, .15), (.06, -.4), (0, -.82), (-.06, -.4), (-.06, .15), (-.13, .48)], -1.9, 6.6), s * (F + .04), s * (F + .15), GOLD, bevel=.012), slab(shift([(-.78, .055), (.78, .055), (.78, -.055), (-.78, -.055)], -1.9, 6.6), s * (F + .04), s * (F + .12), GOLD, bevel=.012)]
    piece('dial_' + n, parts, (-6, 2, s * 10), (0, 0, s * 20))
outer = [(-.9, 1.2), (10.2, 1.2)] + curve([(10.2, .4), (9.7, -1.4), (8.0, -2.8), (5.6, -3.35), (3.0, -3.1), (.8, -2.5), (-1.5, -1.7)], 36)
inner = cutter([(.35, .45), (9.5, .45)] + curve([(9.45, .1), (9.0, -1.1), (7.6, -2.2), (5.5, -2.75), (3.2, -2.55), (1.5, -2.1), (.2, -1.3)], 36), -3, 3)
piece('guard', [fine(outer, -.6, .6, GUN, .14, .12, cut=[inner])], (3, -10, 0), (0, -10, 0))
piece('trigger', [fine([(3.4, 1.2), (4.7, 1.2), (4.45, -.2), (4.6, -1.1), (5.2, -2.1), (4.4, -1.8), (3.7, -1.0), (3.45, 0)], -.28, .28, SILVER, .08)], (0, -7, 0), (0, -30, 0))

# ---------- the drum: two end rings and six slim bars, so the crystals lie open ----------
def ring(a, r): return dict(u=HUB + math.sin(a) * r, x=math.cos(a) * r)
holes = lambda: [rod(0, 12, .90, INK, 0, 28, **ring(a, ORBIT)) for a in at]
rear = lathe([(1.75, 0), (1.75, 2.95), (1.9, 3.1), (3.0, 3.1), (3.15, 2.95), (3.15, 0)], GUN, 72, .035, u=HUB, cut=holes())
fore = lathe([(8.7, 0), (8.7, 2.95), (8.85, 3.1), (9.9, 3.1), (10.3, 2.8), (10.3, 0)], GUN, 72, .035, u=HUB, cut=holes() + [rod(8, 12, .3, INK, 0, 20, **ring(a + PI / 6, 3.22)) for a in at])
piece('drum', [rear, fore, *[rod(3.0, 8.9, .17, SILVER, .02, 16, **ring(a + PI / 6, 2.72)) for a in at], rod(1.5, 10.6, .55, SILVER, .04, 28, u=HUB)], (0, 0, 0))
for i, a in enumerate(at):
    k = ring(a, ORBIT); things = gem(i, 0, 0, GEMS[i])
    for q in things: q.data.transform(Matrix.Translation(P(0, k['u'], k['x'])) @ Matrix.Diagonal((.94, 1, .94, 1)))
    piece('ampoule_' + ELEMENTS[i].name[7:].lower(), [*things, rod(2.6, 9.4, .82, GLASS, .06, 28, **k), rod(1.6, 3.35, .87, GOLD, .05, 28, **k), rod(1.5, 1.68, .34, ELEMENTS[i], 0, 20, **k), tube(8.5, 10.4, .40, .87, GOLD, .05, 28, **k)], (-3 + (i % 2) * 6, math.sin(a) * 10, math.cos(a) * 10))

# ---------- the grip: the same shape and scarf, narrower and without ridges ----------
piece('grip', [wrap(.0, 1., 0, RUBBER)], (-8, -12, 0), (0, 10, 0)); piece('pommel', [wrap(1.0, 1.045, .10, GUN, 6, bevel=.05), fine([(-10.9, -10.7), (-13.2, -10.5), (-13.5, -11.0), (-13.0, -11.6), (-10.9, -11.7)], -.3, .3, GUN, .08), tube(-.14, .14, .42, .66, SILVER, .04, 24, f=-13.7, u=-11.1, along='x')], (-14, -18, 0), (0, 25, 0))
WENGE = mat('Wenge', (.030, .019, .015), 0, .40, .6, 170, bump=.4, grime=.6, streak=(1, .5, .07)); dye('grip_scale', {WOOD: WENGE})
for o in PIECES:
    if o.name.startswith(('grip', 'pommel')): o.data.transform(Matrix.Diagonal((.80, 1, 1, 1))); o.location.x *= .80
result = {'pieces': len(PIECES), 'triangles': sum(sum(len(p.vertices) - 2 for p in o.data.polygons) for o in PIECES)}
