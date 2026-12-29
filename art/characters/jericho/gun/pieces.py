# The pieces themselves, from the muzzle back to the grip. shape.py runs this.
# It fires from the bottom chamber: the barrel lies low, in line with the hand, and the weight sits on top of it.
SIDES = ((1, 'R'), (-1, 'L')); RING = 2.72; BORE = AXIS - RING

def words(text, f, u, s, x, tall):
    """Small raised letters on a side of the gun, readable from both sides."""
    c = bpy.data.curves.new('w', 'FONT'); c.body = text; c.size = 1; c.extrude = .04; c.space_character = 1.12; o = bpy.data.objects.new('w', c); COL.objects.link(o); me = bpy.data.meshes.new_from_object(o.evaluated_get(bpy.context.evaluated_depsgraph_get())); bpy.data.objects.remove(o)
    long = max(v.co.x for v in me.vertices); bm = bmesh.new(); bm.from_mesh(me); bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-5)
    for v in bm.verts: v.co = P(f + (v.co.x if s > 0 else long - v.co.x) * tall, u + v.co.y * tall, s * (x + v.co.z))
    return thing(bm, GOLD_EDGE, 0, smooth=False)

LONG = 13. # how much longer the barrel is than the first version

# ---------- the barrel: one plain heavy tube, with the matter showing only through narrow slots ----------
def beam():
    bm = bmesh.new(); R = []
    for i in range(121):
        f = 11 + (32 + LONG) * i / 120; r = .72 + .10 * math.sin(f * 1.3) + .05 * math.sin(f * 3.1 + 1)
        R.append([bm.verts.new(P(f, BORE + math.sin(a) * r, math.cos(a) * r)) for a in [j * PI / 8 for j in range(16)]])
    for a, b in zip(R, R[1:]):
        for j in range(16): bm.faces.new((a[j], a[(j + 1) % 16], b[(j + 1) % 16], b[j]))
    bm.faces.new(R[0]); bm.faces.new(R[-1]); return thing(bm, PHASE, 0)
piece('lance', [beam()], (4, 0, 0))
END = 41.2 + LONG
def slot(f0, f1, h): return [(f1 + h * math.sin(i * PI / 8), BORE + h * math.cos(i * PI / 8)) for i in range(9)] + [(f0 - h * math.sin(i * PI / 8), BORE - h * math.cos(i * PI / 8)) for i in range(9)]
windows = [cutter(slot(f, f + 5.4, .36), -4, 4) for f in (19.6, 27.0, 38.6, 46.0)]
tube_ = lathe([(14.4, 1.25), (14.4, 2.5), (17.4, 2.5), (17.9, 2.2), (END, 2.2), (END, 1.25)], IRON, 56, .07, u=BORE, cut=windows)
piece('barrel', [tube_] + [tube(f, f + .5, 2.15, 2.36, STEEL, .06, 56, u=BORE) for f in (26.0, 45.1)], (12, -2, 0))

# ---------- the tall upper block ----------
TOP = [(14.0, 8.0), (14.0, 14.9), (15.4, 15.7), (40.8 + LONG, 15.7), (40.8 + LONG, 8.0)]
piece('barrel_upper', [slab(TOP, -2.6, 2.6, STEEL, .7, .7, bevel=.07)], (6, 9, 0), (0, 5, 0))
rail = [slab([(16.5, 15.55), (48.2, 15.55), (47.7, 16.0), (17, 16.0)], -1.05, 1.05, STEEL)]
rail += [slab([(17.4 + i * 1.1, 15.9), (18.0 + i * 1.1, 15.9), (17.95 + i * 1.1, 16.5), (17.3 + i * 1.1, 16.5)], -1.0, 1.0, IRON, bevel=.05) for i in range(12)]
piece('rail', rail, (8, 16, 0), (0, 8, 0))
G = LONG; piece('sight_front', [slab([(38.6 + G, 15.5), (42.6 + G, 15.5), (42.4 + G, 17.3), (41.3 + G, 17.3), (39.6 + G, 16.1)], -.3, .3, IRON, .1), slab([(42.3 + G, 16.55), (42.55 + G, 16.55), (42.5 + G, 17.15), (42.3 + G, 17.15)], -.18, .18, ROSE, 0, bevel=.02), slab([(37.4 + G, 15.5), (43.4 + G, 15.5), (43.0 + G, 16.0), (38.2 + G, 16.0)], -1.0, 1.0, STEEL, .15)], (16, 15, 0), (0, -20, 0))

# ---------- the muzzle block: the first thing anyone sees of it ----------
def facing(pts, f0, f1, m, cham=0., inset=None, bevel=.09, cut=()):
    """Like slab, but the outline (x, u) is seen from the front."""
    bm = prism(pts, f0, f1, cham, inset, both=False)
    for v in bm.verts: v.co.x, v.co.y = v.co.y, v.co.x
    return thing(bm, m, bevel, cut=cut)
def twin(half): return half + [(-x, u) for x, u in half[::-1]]
CROWN = twin([(1.9, 16.0), (3.0, 14.9), (3.0, 10.7), (2.5, 9.9), (2.5, 9.0), (3.55, 7.7), (3.55, 2.9), (2.1, 1.2)])
ports = [cutter([(42.0 + G, u), (44.2 + G, u + .5), (44.2 + G, u + 1.25), (42.0 + G, u + .75)], -5, 5) for u in (10.9, 12.3, 13.7)]
crown = facing(CROWN, 41 + G, 46 + G, IRON, .55, .6, cut=[rod(39 + G, 48 + G, 1.75, STEEL, 0, u=BORE), *ports])
piece('muzzle', [crown, tube(44.6 + G, 47.4 + G, 1.55, 2.6, STEEL, .16, 64, u=BORE, cut=[rod(46.6 + G, 49 + G, .42, STEEL, 0, 16, u=BORE + math.sin(a) * 2.62, x=math.cos(a) * 2.62) for a in [i * PI / 4 for i in range(8)]]), tube(47.0 + G, 47.65 + G, 1.62, 2.0, GOLD, .06, 56, u=BORE), tube(41.6 + G, 43.6 + G, 1.35, 1.8, SEAM, 0, 40, u=BORE),
    facing([(-1.75, 11.45), (1.75, 11.45), (1.75, 12.0), (0, 13.2), (-1.75, 12.0)], 45.9 + G, 46.55 + G, BONE, .15), facing([(-1.75, 12.45), (0, 13.65), (1.75, 12.45), (1.75, 14.0), (1.2, 14.6), (-1.2, 14.6), (-1.75, 14.0)], 45.9 + G, 46.55 + G, BONE, .15),
    tube(45.8 + G, 46.35 + G, .42, .8, IRON, .06, 28, u=9.6), rod(45.8 + G, 46.15 + G, .45, SEAM, 0, 20, u=9.6)], (16, 1, 0), (0, 0, 0))
for s, n in SIDES: piece('muzzle_cheek_' + n, [slab([(41.5 + G, 6.9), (45.0 + G, 6.9), (45.0 + G, 5.2), (43.9 + G, 3.6), (41.5 + G, 3.6)], s * 3.4, s * 3.95, STEEL, .2, .25, both=False), bolt(42.4 + G, 5.9, s, 3.9, .4)], (18, -2, s * 12), (0, 0, s * 35))

# ---------- bone armor on the upper block; the last plates have cracked and are breaking loose ----------
CREASE, SWELL = 13.3, .34
def swell(u): return SWELL * (1 - abs(u - CREASE) / 3.9)
def armor(name, pts, s, away, turn, extra=(), x=2.45, thick=.7, cut=(), m=BONE):
    """A plate with a shallow crease along it, so its upper half catches the sky and its lower half stays deep."""
    bm = prism(pts, s * x, s * (x + thick), .24, .30, both=False); bmesh.ops.bisect_plane(bm, geom=bm.verts[:] + bm.edges[:] + bm.faces[:], plane_co=P(0, CREASE), plane_no=(0, 0, 1)); out = max(abs(v.co.x) for v in bm.verts)
    top = [v for v in bm.verts if abs(v.co.x) > out - 1e-6]
    for v in top: v.co.x += s * swell(v.co.z / CM) * CM
    for e in bm.edges:
        if all(v in top and abs(v.co.z - CREASE * CM) < 1e-6 for v in e.verts): e.smooth = False
    return piece(name, [thing(bm, m, .05, cut=cut), *extra], away, turn)
def grown(pts, f=0.): return [(a + f, 9.6 + (b - 11) * 1.35) for a, b in pts]
for s, n in SIDES:
    lines = [[(17.6 + i * 1.15, 11.1), (18.1 + i * 1.15, 11.1), (19.5 + i * 1.15, 13.6), (19.0 + i * 1.15, 13.6)] for i in range(5)]
    armor('armor_back_' + n, grown([(15.1, 11.0), (15.1, 14.3), (16.2, 15.0), (30.0, 15.0), (27.6, 11.0)]), s, (2, 7, s * 9), (0, 0, s * 14), [bolt(16.0, 10.6, s, 3.25), bolt(26.9, 10.6, s, 3.25)], cut=[cutter(l, s * 2.7, s * 4.4) for l in lines])
    branch = leaves([(31.0, 10.8), (34.5, 12.4), (38.8, 12.0), (44.6, 13.4)], lambda a, b, h, s=s: P(a, b, s * (3.15 + swell(b) + h)), 1.7, 12)
    armor('armor_middle_' + n, grown([(28.1, 11.0), (30.5, 15.0), (47.6, 15.0), (45.2, 11.0)]), s, (7, 9, s * 13), (0, 0, s * 9), [branch])
    armor('shard_1_' + n, grown([(32.7, 11.0), (35.1, 15.0), (38.4, 15.0), (36.7, 13.1), (36.3, 11.0)], G), s, (12, 9, s * 11), (30, 0, s * 25))
    armor('shard_2_' + n, grown([(36.65, 11.0), (37.05, 13.0), (38.85, 15.0), (40.5, 15.0), (39.2, 12.5), (39.3, 11.0)], G), s, (17, 11, s * 14), (-35, 25, s * 40), x=2.55)
    armor('shard_3_' + n, grown([(39.75, 11.05), (39.65, 12.45), (40.9, 14.7), (41.7, 13.0), (41.2, 11.3)], G), s, (23, 8, s * 10), (60, -30, s * 50), x=3.05, thick=.5)

# ---------- the cradle under the barrel ----------
KEEL = [(14.0, 3.0), (END, 3.0), (END, 1.2), (51.0, .1), (38, .3), (27, -.3), (21.4, -2.1), (18.0, -2.9), (14.0, -2.9)]
grooves = [cutter([(40.4 + i * 1.6, .95), (41.0 + i * 1.6, .95), (41.8 + i * 1.6, 2.1), (41.2 + i * 1.6, 2.1)], s * 1.75, s * 4) for i in range(6) for s, _ in SIDES]
piece('barrel_lower', [slab(KEEL, -2.2, 2.2, STEEL, .5, .5, cut=grooves, bevel=.07)], (5, -9, 0), (0, -5, 0))
for s, n in SIDES:
    piece('keel_plate_' + n, [slab([(16.4, 2.1), (25.2, 2.1), (26.8, .9), (22.4, -.7), (19.6, -1.8), (16.4, -1.9)], s * 2.05, s * 2.7, IRON, .22, .3, both=False), bolt(17.4, 1.2, s, 2.7), bolt(17.4, -1.0, s, 2.7), bolt(24.6, 1.1, s, 2.7)], (4, -9, s * 10), (0, 0, s * -15))
    piece('bridge_' + n, [slab([(33.4, 2.0), (36.0, 2.0), (38.2, 9.3), (35.6, 9.3)], s * 2.15, s * 2.95, STEEL, .25, .3, both=False), bolt(35.0, 2.9, s, 2.9, .36), bolt(36.6, 8.4, s, 2.9, .36)], (9, 0, s * 14), (0, 0, s * 30))

# ---------- the yoke that carries both halves ----------
well = rod(10, 16, 2.1, STEEL, 0, u=BORE); yoke = slab([(11.6, -1.4), (11.6, 14.4), (12.4, 15.2), (14.2, 15.2), (14.2, 8.8), (15, 8.0), (15, 2.6), (14.2, 1.8), (14.2, -3.0), (12.8, -3.0)], -2.8, 2.8, IRON, .55, .5, cut=[well], bevel=.08)
piece('yoke', [yoke, tube(11.0, 15.3, 1.5, 2.12, GOLD, u=BORE)], (2, 0, 0))
piece('pivot', [lathe([(-3.1, 0), (-3.1, 1.25), (-2.9, 1.75), (2.9, 1.75), (3.1, 1.25), (3.1, 0)], STEEL, 40, .07, f=13.4, u=-.6, along='x')] + [x for s, _ in SIDES for x in (tube(s * 3.0, s * 3.25, .85, 1.2, GOLD, f=13.4, u=-.6, along='x'), bolt(13.4, -.6, s, 3.1, .6))], (0, -14, 0), (0, 90, 0))

# ---------- the drum: six glass ampoules, one for each element ----------
at = [i * PI / 3 - PI / 2 for i in range(6)] # the first one lies at the bottom, behind the barrel
def disc(p0, p1):
    holes = [rod(p0 - 1, p1 + 1, 1.02, STEEL, 0, 28, u=AXIS + math.sin(a) * RING, x=math.cos(a) * RING) for a in at]
    notches = [rod(p0 - 1, p1 + 1, .5, STEEL, 0, 20, u=AXIS + math.sin(a + PI / 6) * 4.35, x=math.cos(a + PI / 6) * 4.35) for a in at]
    return lathe([(p0, .0), (p0, 3.85), (p0 + .3, 4.15), (p1 - .3, 4.15), (p1, 3.85), (p1, .0)], STEEL, 60, .06, cut=holes + notches)
def gem(seed, u, x, m):
    """A long cut crystal and two splinters, all flat facets, with a thread of light inside."""
    rnd = random.Random(seed + 3); out = []
    for f0, f1, r, du, dx in ((3.0, 9.2, .74, 0, 0), (3.1, 5.0, .24, -.6, .32), (7.0, 9.1, .22, .58, -.36)):
        bm = bmesh.new(); R = []; turn = rnd.random() * 6; L = f1 - f0
        for k, (q, w) in enumerate(((.16, .62), (.36, 1.), (.66, .93), (.86, .55))):
            R.append([bm.verts.new(P(f0 + L * (q + rnd.uniform(-.035, .035)), u + du + math.sin(a) * r * w, x + dx + math.cos(a) * r * w)) for a in [turn + (j + k * .5) * PI / 3 + rnd.uniform(-.12, .12) for j in range(6)]])
        a, b = bm.verts.new(P(f0, u + du, x + dx)), bm.verts.new(P(f1, u + du, x + dx))
        for A, B in zip(R, R[1:]):
            for j in range(6): bm.faces.new((A[j], A[(j + 1) % 6], B[j])); bm.faces.new((A[(j + 1) % 6], B[(j + 1) % 6], B[j]))
        for j in range(6): bm.faces.new((a, R[0][(j + 1) % 6], R[0][j])); bm.faces.new((b, R[-1][j], R[-1][(j + 1) % 6]))
        out.append(thing(bm, m, .018, 1, 5, smooth=False))
    return out + [lathe([(4.1, 0), (5.2, .10), (6.6, .13), (8.1, 0)], ELEMENTS[seed], 6, 0, u=u, x=x)]
drum = [disc(1.9, 3.5), disc(8.9, 10.8), rod(1.5, 11.2, .95, GOLD), tube(5.7, 6.5, .9, 1.5, IRON)]
for a in at:
    b = a + PI / 6; o = slab([(3.3, 3.35), (9.1, 3.35), (9.1, 3.85), (7.6, 4.0), (4.8, 4.0), (3.3, 3.85)], -.24, .24, IRON, bevel=.05); o.data.transform(Matrix.Translation(P(0, AXIS)) @ Matrix.Rotation(PI / 2 - b, 4, 'Y')); drum.append(o)
piece('drum', drum, (0, 0, 0), (0, 0, 0))
for i, a in enumerate(at):
    k = dict(u=AXIS + math.sin(a) * RING, x=math.cos(a) * RING); e = ELEMENTS[i]
    matter = gem(i, k['u'], k['x'], GEMS[i])
    piece('ampoule_' + e.name[7:].lower(), [*matter, rod(2.6, 9.7, .97, GLASS, .1, 28, **k), rod(1.7, 2.9, 1.0, GOLD, .08, 28, **k), rod(1.55, 1.8, .55, e, 0, 20, **k), tube(9.3, 10.95, .5, 1.0, GOLD, .08, 28, **k), tube(5.9, 6.3, .95, 1.06, GOLD, .03, 28, **k)],
        (-3 + (i % 2) * 6, math.sin(a) * 11, math.cos(a) * 11), (0, 0, 0))

# ---------- the frame around it ----------
piece('top_strap', [slab([(-3.2, 13.6), (-1.4, 12.55), (11.9, 12.55), (11.9, 14.4), (10.4, 15.2), (1.5, 15.2), (.4, 14.7), (-3.2, 14.7)], -2.4, 2.4, STEEL, .6, .55),
    slab([(2.4, 14.9), (9.6, 14.9), (9.2, 15.5), (2.8, 15.5)], -.7, .7, IRON, .1), *[slab([(-1.8, 14.5), (.8, 14.5), (.4, 16.2), (-1.0, 16.2)], s * .45, s * 1.35, IRON, .15, both=False) for s, _ in SIDES]], (-1, 13, 0), (0, 6, 0))
piece('lower_strap', [slab([(-.6, 1.7), (.4, 3.4), (11.9, 3.4), (11.9, -.2), (9.6, .6), (-.6, .6)], -2.5, 2.5, STEEL, .5, .5), *[words('PROBABLY LOADED', 1.4, 1.45, s, 2.55, .85) for s, _ in SIDES]], (1, -6, 0))
REC = [(1.3, 3.4), (1.3, 12.5), (-1.4, 12.5), (-3.4, 14.5), (-7.9, 14.5), (-10.3, 12.7), (-10.9, 9.0), (-12.6, 7.3), (-11.9, 6.3), (-9.4, 6.0), (-7.6, 4.6), (-7.1, 1.7), (-.8, 1.5), (.1, 3.4)]
piece('receiver', [slab(REC, -3.0, 3.0, IRON, .95, .85, cut=[cutter([(-3.8, 11.6), (-3.8, 16), (-8.6, 16), (-7.4, 11.6)], -.66, .66)], bevel=.09), tube(1.2, 1.65, 2.0, 3.9, STEEL)], (-9, 2, 0), (0, 0, 0))
piece('hammer', [slab([(-4.2, 11.8), (-4.1, 14.4), (-5.0, 15.7), (-6.8, 16.3), (-8.6, 17.1), (-8.3, 15.7), (-7.8, 14.4), (-7.2, 12.9), (-6.8, 11.8)], -.5, .5, GOLD, .16), slab([(-6.7, 16.1), (-8.8, 17.25), (-8.65, 16.1), (-7.9, 15.0)], -.75, .75, STEEL, .15)], (-14, 10, 0), (0, 35, 0))
# The dial: his crest, with a light for each element
for s, n in SIDES:
    F, U = -2.4, 8.3; X = 2.9; k = dict(f=F, u=U, along='x')
    parts = [lathe([(s * X, 0), (s * X, 2.75), (s * (X + .45), 2.75), (s * (X + .7), 2.45), (s * (X + .7), 1.75), (s * (X + .45), 1.6), (s * (X + .45), 0)], STEEL, 56, .05, **k), tube(s * (X + .4), s * (X + .75), 1.42, 1.6, GOLD, .03, 48, **k)]
    for i, a in enumerate(at): parts.append(rod(s * (X + .55), s * (X + .82), .2, ELEMENTS[i], 0, 12, f=F + math.cos(a + PI / 6) * 2.1, u=U + math.sin(a + PI / 6) * 2.1, along='x'))
    parts.append(slab(shift([(0, 1.5), (.26, .9), (.12, .3), (.12, -.75), (0, -1.5), (-.12, -.75), (-.12, .3), (-.26, .9)], F, U), s * (X + .4), s * (X + .72), GOLD, bevel=.03))
    parts.append(slab(shift([(-1.4, .12), (1.4, .12), (1.4, -.12), (-1.4, -.12)], F, U), s * (X + .4), s * (X + .6), GOLD, bevel=.03))
    piece('dial_' + n, parts, (-6, 2, s * 12), (0, 0, s * 20))
    piece('side_plate_' + n, [slab([(-6.3, 4.9), (-1.8, 4.7), (.8, 5.5), (.8, 3.9), (.1, 2.1), (-6.2, 2.3)], s * 2.85, s * 3.35, STEEL, .2, .25, both=False), bolt(-5.2, 3.6, s, 3.3, .4), bolt(-.4, 3.5, s, 3.3, .4)], (-5, -3, s * 11), (0, 0, s * -20))
    # Weight at the back, to answer the long barrel: a heavy shoulder on each side with cooling cuts
    cuts = [cutter([(-9.0 + i * 1.05, 8.4), (-8.55 + i * 1.05, 8.4), (-7.75 + i * 1.05, 11.4), (-8.2 + i * 1.05, 11.4)], s * 3.35, s * 5) for i in range(3)]
    piece('shoulder_' + n, [slab([(-10.2, 9.1), (-9.7, 12.3), (-7.7, 13.8), (-4.2, 13.8), (-3.0, 12.6), (-4.4, 11.5), (-5.4, 9.8), (-5.4, 7.2), (-6.6, 6.4), (-11.1, 7.0), (-11.6, 7.5)], s * 2.75, s * 3.7, STEEL, .32, .4, both=False, cut=cuts), bolt(-5.0, 12.5, s, 3.65, .4)], (-13, 4, s * 13), (0, 0, s * 25))

# ---------- trigger and guard ----------
outer = [(-1.0, .9), (9.9, .9)] + curve([(10.0, -.4), (9.7, -2.4), (8.3, -4.1), (6.0, -4.8), (3.4, -4.5), (1.0, -3.6), (-1.6, -2.4)], 36)
inner = cutter([(.6, .0), (9.0, .0)] + curve([(9.1, -.8), (8.8, -2.2), (7.7, -3.4), (5.9, -3.95), (3.6, -3.7), (1.6, -2.9), (.4, -1.7)], 36), -3, 3)
piece('guard', [slab(outer, -.85, .85, STEEL, .22, .18, cut=[inner])], (3, -11, 0), (0, -10, 0))
piece('trigger', [slab([(2.9, .9), (4.7, .9), (4.3, -.5), (4.4, -1.6), (5.2, -2.9), (4.2, -2.6), (3.3, -1.6), (3.0, -.4)], -.38, .38, ROSE, .12)], (0, -7, 0), (0, -30, 0))

# ---------- the grip ----------
FRONT = [(.2, 1.7), (-.2, .2), (-1.5, -2.6), (-3.0, -5.8), (-4.6, -9.0), (-5.4, -10.8)]; BACK = [(-6.8, 4.6), (-6.7, 2.4), (-8.0, -1.2), (-9.5, -4.8), (-10.6, -8.2), (-11.2, -9.8)]
def skin(t, a, off=0., fingers=1):
    """A place on the grip: t from top to bottom, a round it (0 = front), off how far above it."""
    k = max(0, min(1, t)); F = edge(FRONT, k); B = edge(BACK, k); down = (edge(FRONT, 1) - edge(FRONT, .8)).normalized() * 13
    if t > 1 or t < 0: F = F + down * (t - k); B = B + down * (t - k)
    F = F + (F - B).normalized() * .28 * fingers * math.sin((k - .16) * PI * 2 * 3.6) * (1 if .16 < k < .97 else 0)
    c = (F + B) / 2; h = (F - B) / 2; w = 1.85 + .38 * math.sin(min(k * 1.25, 1) * PI) ** 2 + .15 * k; e = 2 / 2.5; ca, sa = math.cos(a), math.sin(a)
    q = math.copysign(abs(ca) ** e, ca); x = math.copysign(abs(sa) ** e, sa) * (w + off); p = c + h.normalized() * (h.length + off) * q; return P(p.x, p.y, x)
def edge(pts, t):
    q = [Vector(p) for p in pts]; q = [q[0] * 2 - q[1]] + q + [q[-1] * 2 - q[-2]]; t *= len(pts) - 1; k = min(int(t), len(pts) - 2); t -= k; a, b, c, d = q[k:k + 4]
    return .5 * (2 * b + (c - a) * t + (2 * a - 5 * b + 4 * c - d) * t * t + (3 * b - a - 3 * c + d) * t ** 3)
def wrap(t0, t1, off, m, nt=50, na=48, bevel=.05, rough=0., strap=0.):
    bm = bmesh.new(); R = []
    for i in range(nt + 1):
        t = t0 + (t1 - t0) * i / nt; R.append([bm.verts.new(skin(t, j * 2 * PI / na, off + strap * ((t * 8 + j / na) % 1) ** .6 - strap * .6 + rough * noise.noise(Vector((t * 60, math.cos(j * 2 * PI / na) * 1.3, math.sin(j * 2 * PI / na) * 1.3))))) for j in range(na)])
    for a, b in zip(R, R[1:]):
        for j in range(na): bm.faces.new((a[j], a[(j + 1) % na], b[(j + 1) % na], b[j]))
    bm.faces.new(R[0]); bm.faces.new(R[-1]); return thing(bm, m, bevel, angle=50)
piece('grip', [wrap(.0, 1., 0, LEATHER, 150, 64, strap=.16)], (-8, -12, 0), (0, 10, 0))
def scale_panel(s):
    bm = bmesh.new(); nt, na = 40, 16; top, bot = [], []
    for i in range(nt + 1):
        q = i / nt; t = .13 + .70 * q; span = .70 * min(1, (q / .12) ** .6 if q < .12 else 1, ((1 - q) / .25) ** .6 if q > .75 else 1) + .02; mid = PI / 2 + .12
        row = [s * (mid + span * (2 * j / na - 1)) for j in range(na + 1)]; top.append([bm.verts.new(skin(t, a, .24, 0)) for a in row]); bot.append([bm.verts.new(skin(t, a, -.15, 0)) for a in row])
    for i in range(nt):
        for j in range(na): bm.faces.new((top[i][j], top[i][j + 1], top[i + 1][j + 1], top[i + 1][j])); bm.faces.new((bot[i][j], bot[i + 1][j], bot[i + 1][j + 1], bot[i][j + 1]))
        for j in (0, na): bm.faces.new((top[i][j], top[i + 1][j], bot[i + 1][j], bot[i][j]))
    for i in (0, nt):
        for j in range(na): bm.faces.new((top[i][j], top[i][j + 1], bot[i][j + 1], bot[i][j]))
    return thing(bm, WOOD, .07, angle=50)
for s, n in SIDES:
    medal = [lathe([(-.06, 0), (-.06, .72), (.06, .72), (.10, .60), (.05, .52), (.05, 0)], GOLD, 32, .02), slab([(0, .5), (.09, .1), (0, -.5), (-.09, .1)], -.05, .1, GOLD, bevel=.01), slab([(-.42, .05), (.42, .05), (.42, -.05), (-.42, -.05)], -.05, .08, GOLD, bevel=.01)]
    at0, out = skin(.36, s * (PI / 2 + .12), .27, 0), Vector((s, 0, 0))
    medal[0].data.transform(Matrix.Translation(-P(0, AXIS))); medal[0].data.transform(Matrix(((0, s, 0, 0), (1, 0, 0, 0), (0, 0, 1, 0), (0, 0, 0, 1))))
    for q in medal[1:]: q.data.transform(Matrix.Diagonal((s, 1, 1, 1)))
    for q in medal: q.data.transform(Matrix.Translation(at0))
    piece('grip_scale_' + n, [scale_panel(s), *medal], (-11, -13, s * 9), (0, 0, s * 20))
piece('pommel', [wrap(1.0, 1.10, .28, IRON, 6, bevel=.12), slab([(-6.0, -11.0), (-12.2, -9.6), (-13.8, -10.6), (-12.4, -11.9), (-8.6, -13.2), (-6.6, -13.0)], -.8, .8, GOLD, .3, .35), tube(-.22, .22, .5, .85, IRON, .08, 24, f=-13.7, u=-11.1, along='x')], (-14, -18, 0), (0, 25, 0))

# ---------- a strip torn from his scarf ----------
def ribbon(path, wide, seed):
    pts = curve(path, 60); n = 10; long = sum((Vector(a) - Vector(b)).length for a, b in zip(pts, pts[1:]))
    def on(q, v, h=0.):
        i = max(0, min(q * 60, 59.999)); k = int(i); p = Vector(pts[k]).lerp(Vector(pts[k + 1]), i - k); a, b = pts[max(k - 1, 0)], pts[min(k + 2, 60)]; d = Vector((b[0] - a[0], b[1] - a[1])).normalized(); w = wide * (.35 + .65 * min(1, q * 3.5))
        fray = (.5 * noise.noise(Vector((v * 4, seed, 0))) - .35 * abs(v)) if q >= 1 else 0
        return P(p[0] - d.y * v * w + d.x * fray, p[1] + d.x * v * w + d.y * fray, p[2] + h + .38 * math.sin(v * 2.6 + q * 8 + seed) * min(1, q * 4))
    bm = bmesh.new(); rows = [[bm.verts.new(on(i / 60, j / n * 2 - 1)) for j in range(n + 1)] for i in range(61)]
    for a, b in zip(rows, rows[1:]):
        for j in range(n): bm.faces.new((a[j], a[j + 1], b[j + 1], b[j]))
    bmesh.ops.solidify(bm, geom=bm.faces[:], thickness=.09 * CM); out = [thing(bm, CLOTH, 0)]
    for s in (1, -1): out.append(leaves([(long * .42, .15), (long * .6, -.2), (long * .78, .2), (long * .93, 0)], lambda a, b, h: on(a / long, b / wide, s * (.1 + h * .5)), .85, 9, m=GILT, stem=.05))
    return out

knot = bmesh.new(); bmesh.ops.create_icosphere(knot, subdivisions=3, radius=1)
for v in knot.verts: v.co = P(-11.6, -9.2) + Vector((v.co.x * .95, v.co.y * .8, v.co.z * 1.05)) * CM * (1 + .3 * noise.noise(v.co * 1.8))
piece('scarf_strip', [wrap(.90, .985, .26, CLOTH, 14, bevel=0, rough=.35), thing(knot, CLOTH, 0), *ribbon([(-11.6, -9.4, .2), (-14, -12.2, .9), (-14.6, -16.4, .5), (-17.4, -20.2, 1.1), (-17.6, -24.5, .4)], 1.15, 1.), *ribbon([(-11.8, -9.0, -.2), (-15.4, -10.6, -.8), (-18.2, -14.2, -.3), (-21.8, -16.4, -.9)], .95, 4.)], (-20, -14, 0), (0, 15, 0))
result = {'pieces': len(PIECES), 'triangles': sum(sum(len(p.vertices) - 2 for p in o.data.polygons) for o in PIECES)}
