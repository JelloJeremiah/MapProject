"""Yuna's battle helmet: a white samurai helmet, traced from a side view her player chose (400 by 400 dots, facing left). Places in it are written as in the picture: (across, down), and x to her left, all in dots.
A long shell sweeps back from the brow to an overhanging crest, a narrow red visor sits under it, a pointed jaw closes the face, three plates guard the neck, and the open sides show red works, cables and a breather.
The player's words: as in the picture, but without its red stripes. The tables below are the taste."""
from knight import *
K = .00095; H = 'Head'; FRONT, CHIN = -.118, 1.394      # metres to a dot; how far forward the brow is; how high the chin is
D = lambda a, d, x=0.: np.array((x * K, FRONT + (a - 33) * K, CHIN + (262 - d) * K))
VISOR, WORKS, CLOTH = 'c01810', '6e1512', '1d1f25'
MIDDLE, WIDE = (142, 150), 85      # the ear, from which the shell is drawn like a fan; how far out it stands
SKULL = curve([(p[0], p[1], 0) for p in ((49, 176), (37, 154), (33, 126), (40, 97), (55, 75), (72, 58), (92, 42), (118, 28), (152, 20), (196, 17), (236, 28), (264, 46), (262, 66), (248, 92), (242, 120), (230, 150))], 400)[:, :2]
def P(g, t, off=0.):      # a place on the shell: how far from the brow's edge over the crown to the nape, and how far round to the side (-1 to 1)
    i = np.clip(g, 0, 1) * 399; s = np.array([np.interp(i, np.arange(400), SKULL[:, k]) for k in (0, 1)]); m = np.array(MIDDLE, float); q = math.radians(90 * min(abs(t), 1)); c = math.cos(q); r = m + (s - m) * (c ** .84, c ** lerp(1.9, .84, float(step(0, .16, g)))); p = D(*r, math.copysign(WIDE * math.sin(q) ** .90, t) if t else 0.)
    return p + unit((p - D(*m)) * (1.15, 1, 1)) * off
def edge_out(P_, d):      # an outline moved outward by d
    P_ = np.array(P_, float); a = np.roll(P_, 1, 0); b = np.roll(P_, -1, 0); area = np.sum(P_[:, 0] * b[:, 1] - b[:, 0] * P_[:, 1]); s = 1 if area > 0 else -1; n = lambda v: unit(np.stack([v[:, 1], -v[:, 0]], 1)) * s; n1, n2 = n(P_ - a), n(b - P_); k = n1 + n2; return P_ + k * (d / np.maximum(1 + np.sum(n1 * n2, 1), .55))[:, None]
class Skin(Shell):
    """A smooth plate from a fine grid, with a hard, clean rim."""
    def __init__(s, name, G, colour=PLATE, thick=.0055, both=False, out=None, kind='paint', rim=True, bone=H, weights=None):
        s.rim = rim; super().__init__(name, bone, G, colour, thick, None, False, both, weights, out, 0, .0014, kind)
        if rim: E = s.G - s.N * thick * .9; [E.__setitem__(k, E[k] + unit(E[k] - E[j]) * .0028) for k, j in ((0, 1), (-1, -2))]; s.solid('x_' + name + '_under' + ('_l' if both else ''), E, .003, EDGE, 'dark', None)
    def solid(s, name, G, thick, colour, kind, bevel):
        R_, C_ = G.shape[:2]; v = np.concatenate([G.reshape(-1, 3), (G - s.N * thick).reshape(-1, 3)]); o = R_ * C_; ix = lambda i, j: i * C_ + j; f = []
        for i in range(R_ - 1):
            for j in range(C_ - 1): q = (ix(i, j), ix(i, j + 1), ix(i + 1, j + 1), ix(i + 1, j)); f += [q, tuple(o + x for x in q[::-1])]
        rim = [ix(0, j) for j in range(C_)] + [ix(i, C_ - 1) for i in range(1, R_)] + [ix(R_ - 1, j) for j in range(C_ - 2, -1, -1)] + [ix(i, 0) for i in range(R_ - 2, 0, -1)]; f += [(rim[k], rim[(k + 1) % len(rim)], o + rim[(k + 1) % len(rim)], o + rim[k]) for k in range(len(rim))]
        return done(raw(name, v, f), name, s.bone, colour, kind, bevel, 2, angle=48, both=s.both, weights=s.weights)
def shell():
    T_ = np.sin(np.linspace(-1, 1, 33) * math.pi / 2 * .93) / math.sin(math.pi / 2 * .93) * .985; g_ = np.linspace(0, 1, 40); c = Skin('helm_shell', [[P(g, t) for t in T_] for g in g_], thick=.007)
    form.SURF[c.name] = (lambda g, u, off=0.: P(g, u * 2 - 1, off), H, False, None); both = lambda pts, *a, **k: [line(c.name, [(g, .5 + s * t / 2) for g, t in pts], *a, **{'lift': .0005, **k}) for s in (-1, 1)]
    # thin lines where its parts meet: the smooth face plate, the temple, and the long side
    both([(.012, .60), (.10, .575), (.22, .50), (.33, .38), (.40, .26), (.44, .14)], .0015, BLACK); both([(.13, .555), (.16, .80), (.22, .885)], .0013, BLACK); both([(.44, .30), (.56, .56), (.66, .72), (.80, .78), (.985, .76)], .0014, BLACK); both([(.56, .56), (.50, .74), (.42, .84), (.30, .88)], .0012, BLACK)
    [done(turned([(0, .0021), (.7, .0021), (1, .0014)], P(g, s * t, -.001), P(g, s * t, .0012), 8), tag('rivet', False), H, STEEL, 'dark', None, both=False) for s in (-1, 1) for g, t in ((.08, .63), (.36, .47), (.60, .72), (.94, .70))]
    # the brow: a second plate over the eyes that rises to a point under the crest
    c = Skin('helm_brow', [[P(v * (.055 + .165 * max(0, 1 - abs(t) / .60) ** 1.2) - .0, t, .0050 - .002 * abs(t)) for t in np.linspace(-.66, .66, 31)] for v in np.linspace(0, 1, 8)], thick=.006, out=(0, -1, 0)); [c.groove([(.14, .5 + s * .46), (.14, .5 + s * .05), (.80, .5 + s * .05)], .0013) for s in (-1, 1)]; [c.groove([(.36, .5 + s * u), (.62, .5 + s * u)], .0026) for s in (-1, 1) for u in (.20, .225, .25)]
    # the crest: a raised ridge from the brow over the crown, drawn out into a point behind
    M_ = curve([(p[0], p[1], p[2]) for p in ((44, 86, 5), (62, 62, 11), (94, 34, 17), (128, 19, 22), (164, 11, 26), (204, 10, 28), (240, 19, 25), (268, 36, 16), (290, 56, 3))], 30); t = unit(np.gradient(M_[:, :2], axis=0)); n = np.stack([t[:, 1], -t[:, 0]], 1); at = lambda i, x, down: D(*(M_[i, :2] - n[i] * down), x * M_[i, 2])
    c = Skin('helm_crest', [[at(i, x, dn) for x, dn in ((-1, 12), (-.94, 4), (-.62, 1.6), (-.30, 1.0), (0, 0), (.30, 1.0), (.62, 1.6), (.94, 4), (1, 12))] for i in range(30)], thick=.0095, out=(0, 0, 1), rim=False); [c.groove([(.06, .5 + s * .19), (.88, .5 + s * .19)], .0013) for s in (-1, 1)]; [c.groove([(.42, .5 + s * .19), (.45, .5 + s * .34)], .0012) for s in (-1, 1)]
def arc(side, back, n=15):      # half a hoop from one side round the back to the other, flatter behind than a circle
    q = np.linspace(-90, 90, n * 2 - 1); return [D(side[0] + (back[0] - side[0]) * math.cos(math.radians(a)) ** .86, side[1] + (back[1] - side[1]) * math.cos(math.radians(a)) ** 1.2, side[2] * math.copysign(abs(math.sin(math.radians(a))) ** .92, a)) for a in q]
def guard():
    """The neck guard: three great plates that lap one over the next, down and outward."""
    for k, (s0, b0, s1, b1) in enumerate((((206, 80, 79), (244, 54), (230, 124, 99), (300, 110)), ((224, 112, 88), (268, 92), (244, 178, 115), (326, 156)), ((237, 162, 102), (298, 140), (252, 236, 127), (346, 210)))):
        A, B = np.array(arc(s0, b0)), np.array(arc(s1, b1)); mid = lambda t: A + (B - A) * t; swell = lambda t: unit((mid(t) - D(170, 150)) * (1, 1, 0)) * .0055 * math.sin(math.pi * t)
        c = Skin(f'helm_guard{k}', [mid(t) + swell(t) for t in (1, .94, .72, .48, .24, 0)], thick=.0062, out=(0, 1, 0)); c.groove([(.13, .03), (.13, .97)], .0013); [c.groove([(.13, u), (.98, .5 + (u - .5) * .97)], .0012) for u in (.16, .36, .64, .84)]; [c.slots(.30, u, 3, .016, .16, 0, .0026) for u in ((.23, .72) if k == 1 else ())]
        for u in (.06, .26, .5, .74, .94): done(turned([(0, .0028), (.7, .0028), (1, .0018)], c.spot(.22, u, -.001), c.spot(.22, u, .0014), 10), tag('rivet', False), H, STEEL, 'dark', None, both=False)
def hoop(front, back, x, d, deg, tilt=0.): q = math.radians(deg); c = math.cos(q); return D(170 + ((front if c > 0 else back) - 170) * abs(c) ** .9, d + tilt * abs(math.sin(q)), x * math.sin(q))
def face():
    # what lies under the shell: a dark hood, narrower than the shell, down to the neck
    rows = [(96, 60, 232, 72, 0), (130, 48, 232, 78, 0), (158, 53, 228, 75, -6), (176, 64, 224, 66, -8), (205, 70, 219, 59, -8), (232, 84, 212, 51, -6), (248, 108, 200, 42, 0)]
    done(loft([[hoop(f, b, x, d, k * 10, t) for k in range(36)] for d, f, b, x, t in rows]), 'x_helm_core', H, BLACK, 'dark', None, both=False)
    # the visor: a slit under the brow, and below it a grille of upright panes
    top = lambda q: D(142 + (56 - 142) * math.cos(q) ** .84, 150 + 23 * math.cos(q) ** 1.9, 79 * math.sin(q)); low = lambda q: D(130 + (64 - 130) * math.cos(q), 184 + 30 * math.cos(q), 61 * math.sin(q))
    def pane(name, a0, a1, s0, s1, off, lean=0.):
        G = []
        for s in np.linspace(s0, s1, 4): G.append([(lambda p: p + unit((p - D(150, 190)) * (1, 1, .2)) * off)(top(q) * (1 - s) + low(q) * s) for q in np.radians(np.linspace(a0 + lean * s, a1 + lean * s, 6))])
        return Skin(name, G, VISOR, .004, True, (0, -1, 0), rim=False)
    for k, (a0, a1) in enumerate(((.8, 27), (28.5, 55))): pane(f'helm_visor_slit{k}', a0, a1, .06, .34, .0010)
    for k, (a0, a1) in enumerate(((.9, 14), (16, 30), (32, 46), (48, 60))): pane(f'helm_visor_grille{k}', a0, a1, .43, .90, .0024 - k * .0002)
    # the jaw: one white band a side, from under the shell above the ear down to a pointed chin
    T_ = [(57, 211, 0), (60, 209, 18), (76, 204, 42), (96, 192, 58), (112, 174, 67), (124, 156, 72), (132, 146, 74)]; B_ = [(66, 266, 0), (75, 261, 12), (97, 247, 33), (116, 226, 51), (131, 198, 63), (144, 172, 70), (152, 148, 73)]; row = lambda t, push: [D(lerp(a[0], b[0], t) - push * (1 - i / 9), lerp(a[1], b[1], t), lerp(a[2], b[2], t) + (push * .75 if i else 0)) for i, (a, b) in enumerate(zip(T_, B_))]
    c = Shell('helm_jaw', H, [row(1, 0), row(.80, 5), row(.34, 6.5), row(0, 2)], sym=True, out=(0, -1, 0), trim=0, thick=.007, bevel=.0018, lip=.003)
    for g in (-1, 1): c.groove([(.92, .5 + g * .10), (.52, .5 + g * .15), (.50, .5 + g * .40)], .0014); c.groove([(.06, .5 + g * .055), (.92, .5 + g * .075)], .0013); [line(c.name, [(.42, .5 + g * u), (.62, .5 + g * u)], .0026, BLACK, lift=.0004) for u in (.095, .115)] and None
    # behind the jaw: a dark frame, red works in the opening, cables, and the breather
    fr = lambda pts, x0, x1, name, colour, kind='paint', w=.0014: done(loft([[D(a, d, x) for a, d in pts] for x in (x0, x1)]), name, H, colour, kind, w, 2)
    fr([(196, 146), (226, 146), (229, 176), (222, 214), (204, 232), (192, 214), (200, 180)], 44, 77, 'x_helm_frame_l', EDGE); fr([(138, 160), (150, 150), (156, 158), (134, 206), (112, 238), (100, 246), (118, 218)], 34, 66, 'x_helm_strut_l', EDGE)
    fr([(158, 152), (194, 152), (196, 178), (188, 200), (166, 196), (152, 178)], 44, 71, 'x_helm_red0_l', WORKS); fr([(150, 184), (164, 200), (186, 206), (188, 222), (160, 236), (130, 232), (134, 212)], 34, 64, 'x_helm_red1_l', WORKS); fr([(166, 160), (186, 160), (187, 176), (180, 188), (168, 186), (162, 174)], 60, 75, 'x_helm_red2_l', WORKS)
    [done(turned([(0, r), (.7, r), (1, r * .7)], D(a, d, x - 4), D(a, d, x + 2.5), 12), tag('helm_stud', True), H, STEEL, 'dark', None) for a, d, x, r in ((176, 168, 75, .0042), (190, 196, 70, .0030), (142, 222, 64, .0032), (206, 160, 77, .0030), (212, 208, 77, .0030))]
    for k, (pts, r) in enumerate(((((146, 156, 74), (162, 164, 80), (176, 188, 78), (166, 214, 70), (134, 236, 56)), .0030), (((152, 152, 76), (174, 156, 82), (190, 180, 80), (188, 208, 74), (176, 230, 62)), .0026), (((140, 174, 70), (152, 188, 74), (150, 208, 70), (124, 238, 50)), .0024), (((198, 156, 76), (200, 184, 80), (192, 216, 72), (170, 240, 54)), .0030))): cable([D(*p) for p in pts], r, f'x_helm_cable{k}_l', H, CLOTH, n=22, m=8)
    a, b = D(172, 200, 68), D(150, 244, 54); done(turned([(0, .0060), (.06, .0088), (.20, .0088), (.22, .0074), (.30, .0074), (.32, .0092), (.42, .0092), (.44, .0074), (.52, .0074), (.54, .0092), (.64, .0092), (.66, .0076), (.80, .0076), (.84, .0098), (.96, .0098), (1, .0070)], a, b, 20), 'x_helm_breather_l', H, STEEL, 'dark', .0004, 1); cable([a, D(180, 184, 72), D(196, 174, 74), D(212, 178, 66)], .0062, 'x_helm_hose_l', H, SINEW, ribs=.20, n=34); cable([b, D(136, 256, 44), D(112, 254, 32), D(98, 246, 20)], .0056, 'x_helm_hose_low_l', H, SINEW, ribs=.20, n=30)
def neck():
    """Dark padded cloth in close ribs, narrower than the helmet by a lot."""
    N = lambda p: {'spine_03': 1 - step(1.345, 1.375, p[:, 2]), 'neck_01': step(1.345, 1.375, p[:, 2]) * (1 - step(1.405, 1.440, p[:, 2])), 'Head': step(1.405, 1.440, p[:, 2])}
    L_ = Limb([(0, (0, .026, 1.300), .062, .060, .058), (.35, (0, .022, 1.350), .054, .054, .054), (.7, (0, .016, 1.405), .049, .049, .050), (1, (0, .014, 1.460), .048, .048, .050)]); done(loft([[L_.at(t, k * 10, .0024 * (1 - (i % 4 == 0) * 1.5)) for k in range(36)] for i, t in enumerate(np.linspace(0, 1, 49))]), 'x_neck_sleeve', None, SINEW, 'rubber', 0, both=False, weights=N)
def head(): shell(); guard(); face(); neck()
