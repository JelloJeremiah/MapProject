"""Yuna's robot half: hips, legs, feet, waist, neck and forearm cuffs. Sizes are read off the drawing's rulers. Built for her left side and mirrored."""
from shapes import *
PLATE, SHADE, DARK, MID = '#b3c4cd', '#8797a3', '#33363d', '#565b65'
PLATE, SHADE, DARK, MID = (c[1:] for c in (PLATE, SHADE, DARK, MID))
P = lambda pts: [(Y(s), z) for s, z in pts]      # an outline from the side view

def thigh():
    f = lambda z, xi, xo, sf, sb, ci, co, bi=None, bo=None: box8(z, xi, xo, Y(sf), Y(sb), ci, co, bi, bo)
    o = loft([f(.545, .046, .134, .052, -.058, .014, .017), f(.62, .036, .152, .062, -.072, .017, .021), f(.70, .034, .168, .075, -.085, .020, .026), f(.80, .034, .179, .079, -.092, .022, .029), f(.835, .036, .178, .076, -.090, .022, .030), f(.885, .046, .170, .066, -.080, .022, .030)])
    cut(o, wedge((0, Y(.068), .872), (0, .30, 1)),                                  # the top edge slopes down to the back
        wedge((.02, 0, .800), (-.62, 0, 1)),                                        # and to the inside
        wedge((0, Y(.052), .600), (0, -.78, -1)), wedge((0, Y(-.072), .618), (0, .62, -1)),     # side view: narrows to a point above the knee
        slab(P([(.03, .54), (.12, .54), (.12, .664), (.03, .664)]), 'x', .0765, .1085),          # slot above the kneecap
        slab(P([(-.2, .50), (.12, .50), (.12, .602), (-.2, .602)]), 'x', .061, .124),            # room for the knee between two ears
        slab([(.058, .50), (.127, .50), (.121, .628), (.064, .628)], 'y', Y(-.02), .2),
        slab([(.076, .826), (.128, .843), (.134, .862), (.076, .862)], 'y', -.2, Y(.040)))       # the dark notch at the top
    done(o, 'thigh_plate_l', 'thigh_l', PLATE, width=.0026)
    i = loft([f(.690, .040, .052, .020, -.030, .004, .004), f(.745, .0265, .062, .050, -.062, .010, .006), f(.795, .0205, .070, .058, -.070, .012, .006), f(.812, .026, .074, .054, -.066, .012, .006)]); done(i, 'thigh_inner_l', 'thigh_l', SHADE)
    b = slab(P([(-.075, .823), (-.103, .800), (-.103, .752), (-.096, .728), (-.088, .640), (-.066, .620), (-.060, .70), (-.060, .80)]), 'x', .066, .142, inset=.0); done(b, 'thigh_back_l', 'thigh_l', PLATE)
    done(slab(P([(.054, .604), (.058, .610), (.062, .655), (.055, .660), (.04, .655), (.04, .604)]), 'x', .080, .105), 'thigh_piston_l', 'thigh_l', MID, 'dark', .0016)
    for k in range(3): done(slab(P([(s + .0012 * k, z_ + .611 + k * .013) for s, z_ in ((.0615, 0), (.063, .003), (.0615, .007), (.045, .007), (.045, 0))]), 'x', .083, .102), f'thigh_rib{k}_l', 'thigh_l', DARK, 'dark', .0008, 1)
    core = loft([f(.50, .070, .115, .000, -.072, .010, .010), f(.60, .062, .124, .040, -.060, .012, .012), f(.70, .055, .140, .055, -.065, .02, .02), f(.82, .046, .150, .050, -.075, .02, .02), f(.86, .046, .146, .045, -.072, .02, .02)]); done(core, 'thigh_core_l', 'thigh_l', DARK, 'dark')
    # the round cap over the hip
    ring = lambda x, r, dz=0: [(x, Y(-.010) + r * math.cos(k * math.pi / 9), .880 + dz + r * 1.0 * math.sin(k * math.pi / 9)) for k in range(18)]
    c = loft([ring(.074, .070), ring(.090, .080), ring(.146, .078), ring(.164, .060), ring(.168, .040)]); cut(c, wedge((.128, 0, .945), (-.84, 0, .54)), wedge((0, Y(.0), .8395), (0, .30, -1)))
    done(c, 'hip_cap_l', 'thigh_l', PLATE, width=.003, angle=24)
    rim = lambda x, r: [(x, Y(-.022) + r * math.cos(k * math.pi / 14), .888 + r * math.sin(k * math.pi / 14)) for k in range(28)]
    done(loft([rim(.092, .072), rim(.099, .086), rim(.121, .086), rim(.128, .076)]), 'hip_ring_l', 'thigh_l', DARK, 'dark', .0016)
    # muscles of black rubber at the back of the hip and the groin
    for k, (x, y, z, rx, ry, rz) in enumerate(((.072, .048, .895, .042, .040, .060), (.103, .040, .870, .032, .036, .055), (.060, .010, .858, .030, .055, .042))):
        a, b = np.linspace(0, math.pi, 9), np.arange(16) * math.pi / 8; done(loft([[(x + rx * max(math.sin(t), .02) * math.cos(u), y + ry * max(math.sin(t), .02) * math.sin(u), z + rz * math.cos(t)) for u in b] for t in a]), f'hip_muscle{k}_l', 'thigh_l', DARK, 'rubber', 0)
    for k in range(6):
        t = k / 5; c0 = np.array((lerp(.104, .052, t), Y(lerp(.030, .050, t)), lerp(.956, .848, t))); done(turned([(0, .0125), (.2, .0155), (.8, .0155), (1, .0125)], c0 + (-.0045, .002, .0095), c0 - (-.0045, .002, .0095), 14), f'groin_rib{k}_l', None, (MID, DARK)[k % 2], 'dark', .001, 1, weights=lambda p, t=t: {'pelvis': np.full(len(p), 1 - t * .85), 'thigh_l': np.full(len(p), t * .85)})

def knee():
    y, z, m = Y(-.040), .515, .0925
    for a, b, r, c, n in ((-.053, -.040, .034, MID, 'cap_in'), (-.040, -.020, .0435, DARK, 'drum_in'), (-.018, .018, .038, MID, 'hub'), (.020, .040, .0435, DARK, 'drum_out'), (.040, .053, .034, MID, 'cap_out')):
        done(turned([(0, r - .004), (.12, r), (.88, r), (1, r - .004)], (m + a, y, z), (m + b, y, z), 26), f'knee_{n}_l', 'calf_l' if 'hub' in n else 'thigh_l', c, 'dark', .0014)
    for g in (-1, 1): done(slab([(y - .0025, z - .022), (y + .0025, z - .022), (y + .0025, z + .022), (y - .0025, z + .022)], 'x', m + g * .052, m + g * .0545), f'knee_slot{"io"[g > 0]}_l', 'thigh_l', DARK, 'dark', .0006, 1)
    k = lambda z, h, sf, sb, c: box8(z, m - h, m + h, Y(sf), Y(sb), c, c, .004, .004)
    o = loft([k(.455, .019, .018, .006, .006), k(.478, .029, .037, .000, .012), k(.502, .0335, .051, -.003, .015), k(.548, .030, .055, .010, .013), k(.560, .024, .052, .022, .009)]); done(o, 'kneecap_l', 'calf_l', PLATE, width=.0024)
    done(slab(P([(-.005, .455), (.025, .462), (.034, .50), (.036, .53), (.01, .55), (-.03, .53)]), 'x', m - .024, m + .024), 'knee_mount_l', 'calf_l', DARK, 'dark')

def shin():
    f = lambda z, xi, xo, sf, sb, ci, co, bi=.006, bo=.006: box8(z, xi, xo, Y(sf), Y(sb), ci, co, bi, bo)
    o = loft([f(.140, .064, .122, -.018, -.052, .013, .012), f(.166, .055, .131, -.005, -.066, .018, .018), f(.215, .058, .128, -.012, -.064, .018, .018), f(.300, .053, .137, -.006, -.066, .022, .024), f(.385, .042, .150, .006, -.050, .027, .029), f(.430, .046, .148, .019, -.045, .026, .028), f(.448, .050, .144, .014, -.045, .026, .026), f(.478, .058, .134, -.012, -.050, .014, .014)])
    cut(o, slab([(.066, .52), (.076, .448), (.082, .438), (.108, .438), (.114, .448), (.124, .52)], 'y', -.3, Y(-.030)), wedge((0, Y(-.030), .140), (0, .75, -1)), wedge((0, Y(-.018), .150), (0, -.85, -1)),
        slab([(.081, .10), (.112, .10), (.109, .170), (.084, .170)], 'y', -.3, .3))
    done(o, 'shin_plate_l', 'calf_l', PLATE, width=.0024)
    c = loft([f(.292, .072, .122, -.060, -.084, .006, .006, .010, .010), f(.330, .052, .140, -.040, -.101, .008, .008, .020, .020), f(.386, .0345, .1555, -.026, -.124, .008, .008, .026, .026), f(.440, .043, .150, -.030, -.105, .006, .006, .024, .024), f(.474, .058, .134, -.040, -.080, .006, .006, .016, .016)])
    cut(c, slab([(.066, .52), (.072, .450), (.080, .440), (.112, .440), (.120, .450), (.126, .52)], 'y', .035, .3), slab([(.077, .28), (.115, .28), (.112, .330), (.106, .342), (.086, .342), (.080, .330)], 'y', .058, .3)); done(c, 'calf_plate_l', 'calf_l', PLATE, width=.0024)
    b = loft([f(.158, .068, .118, -.060, -.088, .004, .004, .012, .012), f(.178, .061, .125, -.056, -.096, .004, .004, .014, .014), f(.300, .062, .128, -.050, -.090, .004, .004, .014, .014)]); cut(b, slab([(.078, .12), (.113, .12), (.108, .184), (.103, .192), (.088, .192), (.083, .184)], 'y', .045, .3)); done(b, 'calf_low_l', 'calf_l', SHADE)
    done(loft([f(.130, .080, .118, -.030, -.080, .01, .01, .01, .01), f(.300, .076, .116, -.030, -.080, .01, .01, .01, .01), f(.440, .070, .118, -.018, -.078, .01, .01, .01, .01), f(.490, .072, .113, -.018, -.066, .01, .01, .01, .01)]), 'shin_core_l', 'calf_l', DARK, 'dark')
    done(slab([(.086, .298), (.106, .298), (.104, .332), (.088, .332)], 'y', .040, .066), 'calf_vent_l', 'calf_l', MID, 'dark', .0015)
    for k, (s, z, x) in enumerate(((-.054, .452, .1440), (-.049, .166, .1290))): done(turned([(0, .0052), (1, .0044)], (x - .005, Y(s), z), (x + .0028, Y(s), z), 12), f'shin_bolt{k}_l', 'calf_l', MID, 'dark', .0006, 1)
    done(slab([(.088, .412), (.1035, .412), (.1035, .424), (.088, .424)], 'y', Y(.0172), Y(.005)), 'shin_badge_l', 'calf_l', SHADE, 'metal', .0008, 1)

def foot():
    m = .102; f = lambda z, h, sf, sb, c: box8(z, m - h, m + h, Y(sf), Y(sb), c, c)
    for a, b, r, c, n in ((-.044, -.030, .029, MID, 'in'), (-.029, .029, .024, DARK, 'mid'), (.030, .044, .029, MID, 'out')): done(turned([(0, r - .004), (.15, r), (.85, r), (1, r - .004)], (m + a, .025, .115), (m + b, .025, .115), 22), f'ankle_{n}_l', 'foot_l', c, 'dark', .0014)
    P2 = lambda pts, a, b, **k: slab(P(pts), 'x', m + a, m + b, **k)
    def tapered(pts, wide, narrow, cz):      # a plate across the foot, narrower toward its top
        o = P2(pts, -1, 1); q = o.data
        for v in q.vertices: v.co.x = m + (v.co.x - m) * lerp(wide, narrow, float(step(cz[0], cz[1], v.co.z)))
        return o
    done(tapered([(-.056, .070), (.004, .127), (.012, .127), (.037, .092), (.030, .082), (-.004, .040), (-.022, .037)], .047, .026, (.05, .125)), 'instep_l', 'foot_l', PLATE, width=.0024)
    done(P2([(-.058, .060), (-.02, .035), (.032, .018), (.036, .040), (.02, .082), (-.02, .10), (-.058, .11)], -.026, .026), 'foot_core_l', 'foot_l', DARK, 'dark')
    done(P2([(.004, .06), (.030, .078), (.070, .045), (.060, .030), (.02, .03)], -.030, .030), 'foot_bellows_l', 'foot_l', MID, 'dark')
    done(tapered([(-.104, .125), (-.118, .108), (-.127, .082), (-.120, .066), (-.092, .055), (-.074, .056), (-.068, .066), (-.076, .080), (-.090, .118)], .036, .025, (.06, .12)), 'heel_plate_l', 'foot_l', PLATE)
    for a, b, r, c, n in ((-.029, .029, .035, DARK, 'tyre'), (-.031, .031, .022, MID, 'hub'), (-.033, .033, .008, SHADE, 'pin')): done(turned([(0, r - .004), (.1, r), (.9, r), (1, r - .004)], (m + a, Y(-.093), .036), (m + b, Y(-.093), .036), 26), f'heel_{n}_l', 'foot_l', c, 'dark', .0012)
    for a, b, r, c, n in ((-.049, .049, .018, MID, 'wheel'), (-.051, .051, .009, DARK, 'pin')): done(turned([(0, r - .002), (.04, r), (.96, r), (1, r - .002)], (m + a, Y(.028), .0265), (m + b, Y(.028), .0265), 20), f'toe_{n}_l', 'ball_l', c, 'dark', .001)
    t = loft([[(m + x * k, Y(s), z) for x, z in ((-1, .008), (-1, zt * .55), (-.72, zt), (.72, zt), (1, zt * .55), (1, .008))] for s, k, zt in ((.040, .046, .050), (.072, .050, .049), (.112, .043, .034), (.127, .030, .022))])
    for v in t.data.vertices:
        if v.co.z < .0085: v.co.z = .004
    done(t, 'toe_plate_l', 'ball_l', PLATE, width=.0024)

def hips():
    # the belt of plate round her hips: (lower edge, upper edge) from the front to the back
    low = [(.030, .078, .930), (.066, .070, .946), (.112, .044, .966), (.135, .002, .976), (.133, -.050, .974), (.100, -.090, .966), (.058, -.103, .958)]; up = [(.036, .082, .960), (.058, .070, .994), (.082, .050, 1.030), (.106, .010, 1.036), (.104, -.040, 1.034), (.076, -.074, 1.024), (.046, -.084, .994)]
    v, f = [], []
    for a, b in zip(low, up):
        A, B = np.array((a[0], Y(a[1]), a[2])), np.array((b[0], Y(b[1]), b[2])); c = np.array((0, .005, 0)); inn = lambda q, k: np.array((q[0], q[1], 0)) * 0 + q - unit((q - c) * (1, 1, 0)) * k; v += [A, B, inn(B, .016), inn(A, .016)]
    n = len(low); f = [(i * 4 + k, i * 4 + (k + 1) % 4, i * 4 + 4 + (k + 1) % 4, i * 4 + 4 + k) for i in range(n - 1) for k in range(4)] + [(0, 1, 2, 3), tuple((n - 1) * 4 + k for k in range(4))]
    done(raw('w', v, f), 'hip_wing_l', 'pelvis', PLATE, width=.003, angle=16)
    fr = lambda pts, s0, s1, **k: slab(pts, 'y', Y(s0), Y(s1), **k)
    sym = lambda half: half + [(-x, z) for x, z in half[::-1]]
    done(fr(sym([(.040, .926), (.037, .966)])[::1], .050, .083, inset=.10), 'belt_front', 'pelvis', PLATE, both=False)
    o = loft([[(-w, Y(.02), z), (w, Y(.02), z), (w, Y(s - .010), z), (w * .72, Y(s), z), (-w * .72, Y(s), z), (-w, Y(s - .010), z)] for z, w, s in ((.843, .020, .030), (.880, .026, .058), (.905, .031, .072), (.922, .032, .070))]); done(o, 'crotch_front', 'pelvis', PLATE, both=False)
    b = loft([[(-w, Y(-.03), z), (-w, Y(s + .014), z), (-w * .1, Y(s), z), (w * .1, Y(s), z), (w, Y(s + .014), z), (w, Y(-.03), z)] for z, w, s in ((.845, .020, -.060), (.895, .034, -.103), (.935, .055, -.116), (.962, .066, -.108), (.985, .038, -.094))]); done(b, 'crotch_back', 'pelvis', PLATE, both=False)
    done(slab(sym([(.017, .966), (.020, .990), (.012, 1.004)]), 'y', Y(-.090), Y(-.112), inset=.15), 'back_latch', 'pelvis', SHADE, both=False)
    done(turned([(0, .012), (1, .010)], (.032, Y(-.085), .984), (.032, Y(-.110), .984), 16), 'back_bolt_l', 'pelvis', MID, 'dark', .0012)
    done(loft([box8(z, -w, w, -d, d * .8, .02, .02) for z, w, d in ((.858, .030, .045), (.90, .060, .062), (.95, .086, .075), (1.0, .078, .066))]), 'pelvis_core', 'pelvis', DARK, 'dark', both=False)

def waist():
    soft = lambda p: {'pelvis': 1 - step(.975, 1.030, p[:, 2]), 'spine_01': step(.975, 1.030, p[:, 2]) * (1 - step(1.06, 1.11, p[:, 2])), 'spine_02': step(1.06, 1.11, p[:, 2])}
    n = 28; rings = []
    for i in range(29):
        z = .965 + i * .0055; r = (.0, .0026, .0034, .0026)[i % 4]; w, d = lerp(.074, .071, i / 28) + r, lerp(.060, .062, i / 28) + r; rings.append([(w * math.copysign(abs(math.cos(a)) ** .8, math.cos(a)), .004 + d * math.copysign(abs(math.sin(a)) ** .8, math.sin(a)), z) for a in np.arange(n) * 2 * math.pi / n])
    done(loft(rings), 'waist', None, DARK, 'rubber', 0, both=False, weights=soft)
    o = slab([(-.030, .976), (.030, .976), (.046, 1.030), (.048, 1.066), (-.048, 1.066), (-.046, 1.030)], 'y', -.056, -.078, inset=.12); done(o, 'belly_plate', 'spine_01', SHADE, both=False, width=.003)
    for k in range(5):
        z = 1.000 + k * .0225; o = slab([(-.016, z - .009), (.016, z - .009), (.020, z), (.013, z + .009), (-.013, z + .009), (-.020, z)], 'y', .055, .079, inset=.18); done(o, f'vertebra{k}', None, MID, 'dark', .0014, both=False, weights=lambda p, z=z: {a: np.full(len(p), b[0]) for a, b in soft(np.array([[0, 0, z]])).items()})
        done(turned([(0, .007), (.5, .010), (1, .007)], (.040, .054, z - .008), (.042, .054, z + .008), 12), f'waist_piston{k}_l', None, MID, 'dark', .001, 1, weights=lambda p, z=z: {a: np.full(len(p), b[0]) for a, b in soft(np.array([[0, 0, z]])).items()})
    for k in range(3): z = 1.004 + k * .024; done(turned([(0, .009), (.5, .012), (1, .009)], (.060, -.030, z - .009), (.063, -.030, z + .009), 12), f'waist_side{k}_l', None, MID, 'dark', .001, 1, weights=lambda p, z=z: {a: np.full(len(p), b[0]) for a, b in soft(np.array([[0, 0, z]])).items()})

def neck():
    def ring(z, w, d, y, n=24): return [(w * math.cos(a), y + d * math.sin(a), z) for a in np.arange(n) * 2 * math.pi / n]
    w = lambda p: {'spine_03': 1 - step(1.345, 1.375, p[:, 2]), 'neck_01': step(1.345, 1.375, p[:, 2]) * (1 - step(1.405, 1.440, p[:, 2])), 'Head': step(1.405, 1.440, p[:, 2])}
    rings = [ring(1.29 + i * .0065, *(lerp(np.array((.058, .050, .012)), np.array((.044, .043, .004)), min(1, i / 14)) + ((0, .0022, .0022, 0)[i % 4],) * 2 + (0,))[:3]) if 0 else ring(1.29 + i * .0065, lerp(.054, .0415, min(1, i / 14)) + (0, .002, .002, 0)[i % 4], lerp(.048, .040, min(1, i / 14)) + (0, .002, .002, 0)[i % 4], lerp(.010, .000, min(1, i / 16))) for i in range(24)]
    done(loft(rings), 'neck_core', None, DARK, 'rubber', 0, both=False, weights=w)
    # a high collar plate, open in front, and the rods up to her jaw
    C = []; 
    for a in np.radians(np.linspace(28, 332, 23)):
        s, c = math.sin(a), -math.cos(a); t = abs(math.degrees(a) - 180) / 152; top = 1.402 - .012 * t; C.append([(s * .056, .006 + c * .053, 1.335 - .010 * t), (s * .0525, .003 + c * .050, top), (s * .048, .003 + c * .046, top), (s * .050, .006 + c * .047, 1.335 - .010 * t)])
    done(loft(C), 'neck_collar', 'neck_01', DARK, 'dark', .002, both=False)
    done(turned([(0, .0045), (.72, .0045), (.74, .0030), (1, .0030)], (.016, -.047, 1.322), (.027, -.043, 1.402), 10), 'neck_rod_l', 'neck_01', MID, 'dark', .0008, 1)
    y = slab([(-.012, 1.292), (.012, 1.292), (.020, 1.316), (.064, 1.352), (.074, 1.372), (.062, 1.372), (.034, 1.346), (.014, 1.336), (-.014, 1.336), (-.034, 1.346), (-.062, 1.372), (-.074, 1.372), (-.064, 1.352), (-.020, 1.316)], 'y', -.0, -.018)
    for v in y.data.vertices: v.co.y += -.070 + 7.5 * v.co.x ** 2 + .28 * (v.co.z - 1.30)
    done(y, 'collar_yoke', 'spine_03', SHADE, both=False, width=.0022)
    done(slab([(-.007, 1.300), (.007, 1.300), (.009, 1.322), (-.009, 1.322)], 'y', -.080, -.094, inset=.2), 'yoke_light', 'spine_03', MID, 'dark', .001, both=False)

def cuffs():
    a, b = J('lowerarm'), J('hand'); u = unit(b - a); x = unit(np.cross(u, (0, 1., 0))); y = np.cross(u, x); L = np.linalg.norm(b - a)
    def ring(t, r, flat=1.): return [a + u * L * t + (x * math.cos(k * math.pi / 4 + math.pi / 8) * r + y * math.sin(k * math.pi / 4 + math.pi / 8) * r * flat) for k in range(8)]
    done(loft([ring(.52, .031), ring(.60, .034), ring(.835, .0325)]), 'cuff_l', 'lowerarm_l', 'dfe4e6', width=.002)
    done(loft([ring(.825, .0290), ring(.905, .0290)]), 'cuff_band_l', 'lowerarm_l', '1d1f24', 'dark', .0012)
    done(loft([ring(.895, .0325), ring(.905, .0350), ring(.965, .0350), ring(.980, .0325)]), 'cuff_rim_l', 'lowerarm_l', 'dfe4e6', width=.002)
def build(): thigh(); knee(); shin(); foot(); hips(); waist(); neck(); cuffs()
