"""The chest and belly of Yuna's battle form: one sculpted torso, and swept plates bent round it.
Places are written as (degrees round her, millimetres up): 0 is her breastbone, 90 her side, 180 her spine. Shapes sweep back and down to her waist, like the shoulders and the head."""
from knight import *
import head
ROWS = [(.965, (0, -.002, .965), .080, .056, .060), (1.045, (0, .000, 1.045), .073, .061, .060), (1.130, (0, .005, 1.130), .094, .086, .080), (1.205, (0, .007, 1.205), .112, .104, .094), (1.270, (0, .011, 1.270), .125, .102, .098), (1.320, (0, .016, 1.320), .118, .082, .086), (1.352, (0, .019, 1.352), .086, .062, .066)]      # broader and deeper than she is: padding under plate. Little of it goes to the sides, where her arms swing
CORE = Limb(ROWS, power=2.2)
BUST, HIGH, SIDE = .021, 1.228, .052      # how far the chest stands out, how high its fullest place is, and how far from the middle
def S(a, z):
    """A place on the sculpted torso."""
    p = CORE.at(z, a); c = math.cos(math.radians(a))
    if c > 0: x = abs(p[0]); up = .074 if z > HIGH else .040; p = p + np.array((math.copysign(.18, a), -1, 0)) * BUST * float(step(0, .75, c)) * math.exp(-((x - SIDE) / .044) ** 2 - ((z - HIGH) / up) ** 2)
    else: p = p + np.array((0, 1, 0)) * .010 * math.exp(-((abs(a) - 146) / 20) ** 2 - ((z - 1.265) / .045) ** 2)
    return p
def out(a, z): e = .6, .0012; n = unit(np.cross(S(a + e[0], z) - S(a - e[0], z), S(a, z + e[1]) - S(a, z - e[1]))); p = S(a, z) - (0, .010, z); return n if n @ p > 0 else -n
class Wrap:
    """A plate bent round the torso. P_: its outline; creases: lines along which it is folded outward, (from, to, how high, how wide in mm)."""
    def __init__(s, name, bone, P_, lift=.006, colour=PLATE, thick=.0055, creases=(), both=True, gasket=True, trim=0, kind='paint', weights=None, flare=None):
        s.name, s.bone, s.lift, s.both, s.weights, s.flare = 'x_' + name + ('_l' if both else ''), bone, lift, both, weights, flare; s.creases = [(np.array(a, float) * (2, 1), np.array(b, float) * (2, 1), h, w) for a, b, h, w in creases]; s.P = np.array(P_, float) * (2, 1); form.SURF[s.name] = (lambda g, u, off=0.: s.at(g * 100, u * 100, off), bone, both, weights)
        s.solid(s.name, s.P, 0, thick, colour, kind, .0013)
        if gasket: s.solid('x_' + name + '_gasket' + ('_l' if both else ''), head.edge_out(s.P, 2.2), -.0024, thick, BLACK, 'dark', .0005)
        if trim: q = head.edge_out(s.P, -trim); line(s.name, [tuple(p / 100) for p in q] + [tuple(q[0] / 100)], .0011, BLACK, lift=.0004)
    def at(s, x, z, off=0.):      # x counts two to a degree, so both ways are about a millimetre
        a, h = x / 2, z / 1000; hug = float(step(38, 80, a) * (1 - step(116, 134, a))); up = s.lift * (1 - .6 * hug) + off      # along her side a plate lies close and has no fold, or it stands out as a ridge
        for p, q, hi, w in s.creases: d = q - p; t = np.clip(((x, z) - p) @ d / (d @ d), 0, 1); up += hi * (1 - hug) * max(0, 1 - np.linalg.norm((x, z) - (p + d * t)) / w)
        if s.flare: up += s.flare(a, z)
        return S(a, h) + out(a, h) * up
    def solid(s, name, P_, up, thick, colour, kind, bevel):
        b = bmesh.new(); b.faces.new([b.verts.new((x, y, 0)) for x, y in P_]); lo, hi = P_.min(0), P_.max(0); k = 11
        cutter = lambda c, n: bmesh.ops.bisect_plane(b, geom=b.verts[:] + b.edges[:] + b.faces[:], dist=1e-3, plane_co=(*c, 0), plane_no=(*n, 0))
        for p, q, _, w in s.creases: d = unit(q - p); n = np.array((-d[1], d[0])); [cutter(p + n * w * i, n) for i in (-1, 0, 1)]
        for ax in (0, 1): [cutter((c, 0) if ax == 0 else (0, c), (1, 0) if ax == 0 else (0, 1)) for c in np.arange(lo[ax] + k * .6, hi[ax] - k * .25, k)]
        b.verts.index_update(); Q = [(v.co.x, v.co.y) for v in b.verts]; F_ = [tuple(v.index for v in f.verts) for f in b.faces]; rim = [(l.vert.index, l.link_loop_next.vert.index) for f in b.faces for l in f.loops if len(l.edge.link_faces) == 1]; b.free(); n = len(Q)
        done(raw(name, [s.at(x, y, up) for x, y in Q] + [s.at(x, y, up - thick) for x, y in Q], F_ + [tuple(n + i for i in f[::-1]) for f in F_] + [(j, i, n + i, n + j) for i, j in rim]), name, s.bone, colour, kind, bevel, 2, angle=20, both=s.both, weights=s.weights)
    def groove(s, pts, wide=.0011, colour=BLACK, kind='dark', **k): line(s.name, [(a * 2 / 100, z / 100) for a, z in pts], wide, colour, kind, **{'lift': .0004, **k}); return s
    def slots(s, a, z, n=3, gap=2.6, lean=1.6, tall=10, wide=.0026): [s.groove([(a + i * gap, z), (a + i * gap + lean, z + tall)], wide) for i in range(n)]; return s
    def light(s, p, q, wide=.0024): s.groove([p, q], wide * 2.3); s.groove([p, q], wide, RED, 'glow', lift=.0009, ends=.4); return s
    def rivets(s, *pts): [done(turned([(0, .0021), (.7, .0021), (1, .0014)], s.at(a * 2, z, -.001), s.at(a * 2, z, .0012), 8), tag('rivet', s.both), s.bone, STEEL, 'dark', None, both=s.both, weights=s.weights) for a, z in pts]; return s
def chest(W):
    fixed = lambda z: (lambda p: {k: np.full(len(p), v[0]) for k, v in W(np.array([[0, 0, z]])).items()})
    done(loft([[S(k * 7.5 if k <= 24 else k * 7.5 - 360, z) - out(k * 7.5 if k <= 24 else k * 7.5 - 360, z) * .006 for k in range(48)] for z in np.linspace(1.040, 1.350, 40)]), 'x_torso', None, MUSCLE, 'rubber', 0, both=False, weights=W)
    # chest, back and shoulder are tied to the arm by muscle, so no daylight shows between them
    B = lambda p: {'spine_03': 1 - step(.100, .150, np.abs(p[:, 0])), 'upperarm_l': step(.100, .150, np.abs(p[:, 0]))}
    for P_, r_, f in (([(.060, -.014, 1.300), (.100, .002, 1.312), (.140, .008, 1.314), (.178, .014, 1.276)], .023, (0, -1, .3)), ([(.066, -.014, 1.256), (.103, .002, 1.268), (.144, .010, 1.284), (.186, .018, 1.250)], .023, (.2, -1, -.2)), ([(.074, .012, 1.205), (.098, .020, 1.248), (.140, .026, 1.276), (.182, .032, 1.250)], .026, (1, -.3, -.6)), ([(.072, .050, 1.215), (.102, .050, 1.255), (.142, .046, 1.284), (.184, .040, 1.252)], .024, (.3, 1, -.2)), ([(.056, .050, 1.314), (.100, .046, 1.322), (.140, .040, 1.322), (.178, .034, 1.280)], .024, (0, 1, .3))): muscle(P_, r_, 'bridge', None, weights=B, face=f, fibres=11)
    # the breastplate: one long plate a side that starts at the breastbone, sweeps up under the arm and ends in a point behind it
    A = 'spine_03'; FOLD = [((4, 1238), (58, 1236), .0125, 40), ((58, 1236), (120, 1262), .0125, 36)]; c = Wrap('breast', A, [(5.5, 1294), (22, 1300), (46, 1290), (70, 1268), (88, 1252), (101, 1250), (93, 1230), (78, 1213), (58, 1200), (36, 1194), (17, 1197), (5, 1208)], .0140, thick=.012, creases=FOLD); c.groove([(11, 1288), (11, 1252), (17, 1243), (20, 1226)]); c.groove([(48, 1280), (62, 1264), (92, 1249)]); c.slots(58, 1249, 3, 2.8, 2.2, 9); c.rivets((11, 1212), (18, 1292), (92, 1244), (64, 1273))
    c = Wrap('sweep', A, [(17, 1203), (36, 1200), (57, 1206), (77, 1219), (91, 1230), (97, 1241), (84, 1239), (66, 1230), (44, 1224), (27, 1227), (20, 1219)], .0185, SECOND, thick=.012, creases=FOLD); c.groove([(28, 1213), (46, 1211), (66, 1219), (84, 1230)]); c.rivets((24, 1216), (90, 1235))
    for k in range(2):      # XX, once printed on her shirt
        for g in (0, 1): c.groove([(25 + k * 8 + g * 5.4, 1254), (25 + k * 8 + (1 - g) * 5.4, 1270)], .0024, BLOOD, 'mark', lift=.0006, both=False)
    # below it a crescent that closes the chest, tucked under its edge
    c = Wrap('crescent', A, [(4.6, 1203), (17, 1191), (36, 1187), (59, 1193), (79, 1206), (94, 1217), (87, 1199), (69, 1177), (47, 1162), (26, 1158), (9, 1168)], .0065, SECOND, thick=.009); c.groove([(16, 1177), (36, 1173), (60, 1181), (80, 1196)]); c.rivets((28, 1165), (62, 1177))
    # above it a collar plate that runs from the breastbone out to the shoulder, notched so the layer beneath shows
    c = Wrap('collar', A, [(6.5, 1322), (6, 1300), (22, 1306), (40, 1299), (44, 1290), (60, 1281), (82, 1262), (92, 1268), (80, 1292), (66, 1312), (44, 1326), (22, 1332)], .0190, thick=.014, creases=[((6, 1312), (48, 1308), .004, 14), ((48, 1308), (88, 1270), .004, 16)]); c.groove([(18, 1322), (40, 1317), (60, 1303)]); c.rivets((12, 1308), (52, 1294), (82, 1272)); c.slots(24, 1311, 3, 3.4, 1.4, 7, .0024)
    # the breastbone: a dark blade between the halves, with one line of light in it
    c = Wrap('sternum', A, [(0, 1322), (5, 1312), (4.2, 1262), (7, 1214), (5.5, 1180), (0, 1150), (-5.5, 1180), (-7, 1214), (-4.2, 1262), (-5, 1312)], .0080, EDGE, thick=.010, both=False, gasket=False, kind='dark', creases=[((0, 1325), (0, 1150), .0035, 8)]); c.light((0, 1196), (0, 1262), .0034); [c.groove([(-3.4, z), (0, z - 5), (3.4, z)], .0010) for z in (1300, 1290, 1280, 1178, 1170)]
    # ribs: three blades that rise from the belly to her back, each lapping the next, with the muscle dark between them
    for k in range(3):
        d, q, e = -35 * k, 5 * k, 13 * (k > 0); c = Wrap(f'rib{k}', None, [(32 + q, 1140 + d + e), (56 + q, 1161 + d + e), (84 + q * .7, 1186 + d + e), (106 + q * .4, 1198 + d + e), (126, 1206 + d + e), (112 + q * .4, 1184 + d), (104 + q * .4, 1172 + d), (86 + q * .7, 1160 + d), (62 + q, 1140 + d), (46 + q, 1130 + d)], .0140 - k * .0014, (PLATE, SECOND, SECOND)[k], thick=.010, weights=fixed(1.165 + d / 1000), creases=[((40 + q, 1137 + d), (90 + q * .7, 1174 + d), .0035, 13), ((90 + q * .7, 1174 + d), (122, 1200 + d), .0035, 13)]); c.rivets((102 + q * .4, 1184 + d)); c.slots(66 + q, 1150 + d, 2, 3.2, 2.4, 9, .0022) if k == 0 else c.groove([(60 + q, 1149 + d), (88 + q * .7, 1167 + d)])
    # belly: small V's nested like those of her shoulders, narrowing to the waist
    for k in range(4):
        z = 1137 - k * 25.5; w = 37 - k * 2.5; e = 8 * (k > 0); c = Wrap(f'belly{k}', None, [(.9, z - 16), (.9, z + 7 + e), (w * .55, z + 13 + e), (w, z + 25 + e * .6), (w + 6, z + 13), (w * .62, z - 3)], .0095 - k * .0010, PLATE if k % 2 == 0 else SECOND, weights=fixed(z / 1000), creases=[((0, z - 5), (w + 2, z + 18), .003, 11)]); c.groove([(4, z + 1), (w * .5, z + 7)], .0009)
    # back: shoulder blades swept the same way
    c = Wrap('scapula', A, [(171, 1312), (150, 1326), (124, 1312), (114, 1284), (128, 1268), (136, 1232), (152, 1196), (163, 1178), (170, 1204)], .0145, thick=.012, creases=[((116, 1284), (150, 1274), .005, 26), ((150, 1274), (163, 1182), .005, 26)]); c.groove([(164, 1304), (150, 1312), (132, 1302)]); c.groove([(142, 1236), (150, 1258), (142, 1270), (126, 1276)]); c.light((159, 1222), (158, 1262), .0028); c.slots(134, 1286, 3, 3.4, -1.6, 11); c.rivets((160, 1194), (122, 1288), (166, 1296))
    # what used to be bare muscle: her side under the arm, the back below the shoulder blades, and the slope from neck to shoulder. Gaps are left only where she bends
    c = Wrap('breast_side', A, [(88, 1262), (104, 1270), (122, 1262), (127, 1228), (121, 1206), (104, 1196), (92, 1204), (98, 1236)], .0045, SECOND); c.groove([(108, 1258), (112, 1214)]); c.rivets((118, 1252), (116, 1214))
    c = Wrap('scapula_low', A, [(161, 1204), (142, 1240), (130, 1268), (114, 1266), (118, 1226), (130, 1206), (150, 1186)], .0035, SECOND); c.groove([(124, 1256), (128, 1224), (146, 1202)]); c.rivets((122, 1240))
    for k in range(4):
        d, e = -33 * k, 9 * (k > 0); c = Wrap(f'rib_back{k}', None, [(172, 1166 + d + e), (152, 1186 + d + e), (129, 1205 + d + e), (120 + k, 1192 + d), (131, 1171 + d), (151, 1150 + d), (172, 1132 + d)], .0120 - k * .0014, (PLATE, SECOND, PLATE, SECOND)[k], thick=.009, weights=fixed(1.160 + d / 1000), creases=[((172, 1149 + d), (124, 1194 + d), .0035, 13)]); c.groove([(168, 1144 + d), (150, 1160 + d), (134, 1176 + d)]); c.rivets((166, 1152 + d))
    c = Shell('collar_yoke', A, [[(.050, -.062, 1.318), (.084, -.056, 1.314), (.112, -.044, 1.302)], [(.056, -.030, 1.350), (.090, -.024, 1.345), (.120, -.016, 1.332)], [(.060, .022, 1.368), (.094, .024, 1.360), (.126, .026, 1.346)], [(.058, .074, 1.358), (.092, .076, 1.350), (.121, .072, 1.334)], [(.052, .108, 1.324), (.086, .110, 1.316), (.110, .102, 1.302)]], out=(0, 0, 1), trim=.12, thick=.007); c.slots(.44, .30, 3, .09, .12, 0, .0030)
