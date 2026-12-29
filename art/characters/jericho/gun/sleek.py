"""The slender look: long, thin and flush, after the owner's reference. Run after shape.py, in the same namespace.
What keeps it serious: the barrel is some 9 cm high and 3.5 wide over 50 long, parts lie flush with thin seams, few large planes,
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

# ---------- the slide: one long clean plane over the barrel ----------
W = 1.75
SLIDE = [(12.9, 6.3), (11.9, 8.4), (11.9, 10.05), (12.5, 10.6), (56.6, 10.3), (60.6, 7.0), (60.6, 6.3)]
cuts = [cutter([(49.6, 7.5), (57.3, 7.5), (55.2, 9.25), (50.9, 9.25)], -4, 4)] # open near the muzzle, to look light
for s, _ in SIDES:
    cuts += [seam([(13.2, 7.15), (36.0, 7.15), (37.0, 8.0), (47.6, 8.0), (48.6, 7.0), (59.6, 7.0)], s, W), seam([(34.2, 10.2), (32.4, 7.2)], s, W)]
    cuts += [cutter([(39.6 + i * 1.5, 8.45), (39.95 + i * 1.5, 8.45), (40.85 + i * 1.5, 9.45), (40.5 + i * 1.5, 9.45)], s * (W - .22), s * 4) for i in range(5)]
slide = [fine(SLIDE, -W, W, GUN, .5, .55, cut=cuts)] + [pin(f, u, s, W) for s, _ in SIDES for f, u in ((13.3, 9.4), (31.4, 9.4), (47.9, 9.2))]
piece('slide', slide, (6, 9, 0), (0, 5, 0))
piece('spine', [fine([(13.0, 5.4), (13.0, 6.6), (59.2, 6.6), (59.2, 5.4)], -1.05, 1.05, INK)], (4, 5, 0))
teeth = [cutter([(16.4 + i * .8, 10.72), (16.75 + i * .8, 10.72), (16.75 + i * .8, 12), (16.4 + i * .8, 12)], -2, 2) for i in range(22)]
piece('rib', [fine([(13.6, 10.3), (35.0, 10.2), (34.4, 10.95), (14.2, 11.05)], -.6, .6, INK, .08, .08, cut=teeth), fine([(35.6, 10.1), (54.6, 10.05), (54.6, 10.6), (36.0, 10.75)], -.42, .42, INK, .08, .08)], (8, 15, 0), (0, 8, 0))
piece('sight_front', [fine([(51.6, 10.2), (55.2, 10.2), (55.0, 11.55), (54.5, 11.55), (53.0, 10.85)], -.2, .2, SILVER, .05)], (15, 13, 0), (0, -20, 0))
for s, n in SIDES: piece('inlay_' + n, [leaves([(15.4, 8.0), (19.0, 8.75), (23.0, 8.45), (28.6, 9.2)], lambda a, b, h, s=s: P(a, b, s * (W + h * .35)), .95, 13, stem=.045)], (3, 10, s * 9))

# ---------- the barrel: a long eight-sided bar with one thin line of light ----------
B = 1.62; slits = [cutter(capsule(f, f + 10.6, LOW, .21), -4, 4) for f in (17.6, 29.6, 41.6)]
bar = fine([(13.0, LOW - 1.4), (13.0, LOW + 1.4), (61.6, LOW + 1.4), (61.6, LOW - 1.4)], -B, B, INK, .8, .8, cut=[rod(10, 70, .95, INK, 0, 32, u=LOW), *slits])
piece('barrel', [bar, *[fine([(f, LOW - .38), (f + 10.9, LOW - .38), (f + 11.2, LOW), (f + 10.9, LOW + .38), (f, LOW + .38), (f - .3, LOW)], s * (B - .1), s * (B + .05), SILVER, 0, both=False, cut=[cutter(capsule(f + .15, f + 10.75, LOW, .21), -4, 4)]) for f in (17.45, 29.45, 41.45) for s, _ in SIDES]], (11, -2, 0))
def thread():
    bm = bmesh.new(); R = []
    for i in range(141):
        f = 10.4 + 49.6 * i / 140; r = .78 + .07 * math.sin(f * 1.3) + .04 * math.sin(f * 3.1 + 1); R.append([bm.verts.new(P(f, LOW + math.sin(a) * r, math.cos(a) * r)) for a in [j * PI / 7 for j in range(14)]])
    for a, b in zip(R, R[1:]):
        for j in range(14): bm.faces.new((a[j], a[(j + 1) % 14], b[(j + 1) % 14], b[j]))
    bm.faces.new(R[0]); bm.faces.new(R[-1]); return thing(bm, PHASE, 0)
piece('lance', [thread()], (3, 0, 0))
piece('muzzle', [lathe([(60.4, .97), (60.4, 1.5), (62.9, 1.5), (63.3, 1.32), (63.3, 1.05), (62.9, .97)], GUN, 56, .03, u=LOW, cut=[rod(62.0, 65, .16, INK, 0, 14, u=LOW + math.sin(a) * 1.52, x=math.cos(a) * 1.52) for a in [i * PI / 4 for i in range(8)]]), tube(60.0, 62.2, .80, .96, PHASE, 0, 32, u=LOW)], (14, -1, 0))

# ---------- a thin keel beneath, with fine slanted ribs ----------
KEEL = [(13.0, 3.0), (52.4, 3.0), (49.6, 1.95), (25.0, 1.6), (18.4, .9), (13.0, .9)]
ribs = [cutter([(22.6 + i * .85, 1.95), (23.0 + i * .85, 1.95), (23.55 + i * .85, 2.65), (23.15 + i * .85, 2.65)], s * .98, s * 3) for i in range(29) for s, _ in SIDES]
piece('keel', [fine(KEEL, -1.15, 1.15, INK, .22, .25, cut=ribs)] + [pin(f, u, s, 1.15, .17) for s, _ in SIDES for f, u in ((15.0, 1.9), (20.6, 2.0))], (5, -8, 0), (0, -5, 0))

# ---------- the frame: slim, flush, running down into the grip ----------
F = 1.7
root = [(10.75, 1.0), (10.75, 10.45), (11.8, 10.45), (11.8, 8.4), (12.8, 6.3), (14.9, 5.9), (15.9, 5.0), (15.9, 3.4), (14.6, 2.6), (13.4, .8), (11.2, .8)]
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

# ---------- the drum: a solid cylinder with a long window over each gem ----------
def ring(a, r): return dict(u=HUB + math.sin(a) * r, x=math.cos(a) * r)
def window(a):
    o = cutter(capsule(3.9, 8.5, 0, .70), 1.7, 5); o.data.transform(Matrix.Translation(P(0, HUB)) @ Matrix.Rotation(-a, 4, 'Y')); return o
flutes = [rod(5.4, 12, .42, INK, .0, 20, **ring(a + PI / 6, 3.22)) for a in at]
shell = lathe([(1.75, 0), (1.75, 2.95), (1.95, 3.1), (9.9, 3.1), (10.3, 2.8), (10.3, 0)], GUN, 72, .035, u=HUB, cut=[rod(0, 12, .80, INK, 0, 28, **ring(a, ORBIT)) for a in at] + [window(a) for a in at] + flutes)
piece('drum', [shell, rod(1.5, 10.6, .55, SILVER, .04, 28, u=HUB)], (0, 0, 0))
for i, a in enumerate(at):
    k = ring(a, ORBIT); things = gem(i, 0, 0, GEMS[i])
    for q in things: q.data.transform(Matrix.Translation(P(0, k['u'], k['x'])) @ Matrix.Diagonal((.80, 1, .80, 1)))
    piece('ampoule_' + ELEMENTS[i].name[7:].lower(), [*things, rod(2.6, 9.7, .70, GLASS, .06, 28, **k), rod(1.6, 2.9, .76, GOLD, .05, 28, **k), rod(1.5, 1.68, .34, ELEMENTS[i], 0, 20, **k), tube(9.2, 10.4, .38, .76, GOLD, .05, 28, **k)], (-3 + (i % 2) * 6, math.sin(a) * 10, math.cos(a) * 10))

# ---------- the grip: the same shape and scarf, narrower and without ridges ----------
piece('grip', [wrap(.0, 1., 0, RUBBER)], (-8, -12, 0), (0, 10, 0)); piece('pommel', [wrap(1.0, 1.045, .10, GUN, 6, bevel=.05), fine([(-10.9, -10.7), (-13.2, -10.5), (-13.5, -11.0), (-13.0, -11.6), (-10.9, -11.7)], -.3, .3, GUN, .08), tube(-.14, .14, .42, .66, SILVER, .04, 24, f=-13.7, u=-11.1, along='x')], (-14, -18, 0), (0, 25, 0))
WENGE = mat('Wenge', (.030, .019, .015), 0, .40, .6, 170, bump=.4, grime=.6, streak=(1, .5, .07)); dye('grip_scale', {WOOD: WENGE})
for o in PIECES:
    if o.name.startswith(('grip', 'pommel')): o.data.transform(Matrix.Diagonal((.80, 1, 1, 1))); o.location.x *= .80
result = {'pieces': len(PIECES), 'triangles': sum(sum(len(p.vertices) - 2 for p in o.data.polygons) for o in PIECES)}
