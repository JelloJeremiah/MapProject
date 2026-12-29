"""Yuna's battle head, traced from a drawing of her player's choice (736 by 736, facing right). Places in it are written as in the drawing: (across, down).
A dome of dark tinted glass is the whole face and crown; matte plates lie over it behind one border, and the jaw closes round the chin."""
from knight import *
from mathutils.bvhtree import BVHTree
K = .000443; TINT = '1a080b'; H = 'Head'; SMALL = .84      # metres to a dot of the drawing; colour of the glass; size of the finished head
Yd, Zd = lambda a: .015 + (330 - a) * K, lambda d: 1.624 - (d - 68) * K
D = lambda a, d, x=0.: np.array((x, Yd(a), Zd(d)))
# the glass, ring by ring from the crown down: front (across, down), height at the side, half width, back (across, down)
RINGS = np.array([(428, 68, 68, .002, 412, 68), (505, 80, 78, .031, 315, 75), (572, 121, 104, .053, 232, 95), (622, 181, 148, .067, 172, 121), (651, 250, 212, .0750, 200, 172), (666, 328, 296, .0775, 178, 250), (664, 337, 368, .0750, 185, 330), (634, 420, 444, .0610, 225, 385), (597, 500, 508, .0420, 300, 425), (556, 556, 548, .022, 400, 480)], float); MID = 420.
def ring(s):
    s = float(np.clip(s, 0, 9)); a, b = (0, 5) if s <= 5 else (5, 6) if s <= 6 else (6, 9); i = min(int(s), b - 1); f = s - i; R_ = RINGS; m = lambda j: (R_[min(j + 1, b)] - R_[max(j - 1, a)]) / (min(j + 1, b) - max(j - 1, a)); return (2 * f**3 - 3 * f**2 + 1) * R_[i] + (f**3 - 2 * f**2 + f) * m(i) + (3 * f**2 - 2 * f**3) * R_[i + 1] + (f**3 - f**2) * m(i + 1)
def G(s, deg, off=0.):      # a place on the glass: which ring, and how far round (0 front, 90 side, 180 back)
    r = ring(s); t = math.radians(deg); c, n = math.cos(t), math.sin(t); e = (r[0], r[1]) if c >= 0 else (r[4], r[5]); p = D(MID + (e[0] - MID) * abs(c), e[1] * c * c + r[2] * n * n, r[3] * n); return p + unit((p - D(MID, 300)) * (1, 1, .6)) * off
def glass():
    S_ = np.concatenate([np.linspace(0, 5, 41), np.linspace(5, 6, 6)[1:], np.linspace(6, 9, 16)[1:]]); m = 72; o = loft([[G(s, k * 360 / m) if k <= m // 2 else G(s, 360 - k * 360 / m) * (-1, 1, 1) for k in range(m)] for s in S_])
    tree = BVHTree.FromPolygons([v.co.copy() for v in o.data.vertices], [tuple(p.vertices) for p in o.data.polygons]); o = done(o, 'x_glass', H, TINT, 'glass', None, both=False) or PARTS[-1][0]
    creases = [i for i, s in enumerate(S_) if abs(s - 5) < 1e-6 or abs(s - 6) < 1e-6]      # the two lines that run together on the nose
    for e in o.data.edges:
        a, b = (v // m for v in e.vertices)
        if a == b and a in creases: e.use_edge_sharp = True
    return tree
def edge_out(P_, d):      # an outline moved outward by d
    P_ = np.array(P_, float); a = np.roll(P_, 1, 0); b = np.roll(P_, -1, 0); area = np.sum(P_[:, 0] * b[:, 1] - b[:, 0] * P_[:, 1]); s = 1 if area > 0 else -1; n = lambda v: unit(np.stack([v[:, 1], -v[:, 0]], 1)) * s; n1, n2 = n(P_ - a), n(b - P_); k = n1 + n2; return P_ + k * (d / np.maximum(1 + np.sum(n1 * n2, 1), .55))[:, None]
class Fit:
    """A matte plate laid on the glass: an outline in the drawing, seen from the side, bent over the dome in flat facets."""
    tree = None
    def __init__(s, name, P_, lift=.0045, colour=PLATE, thick=.006, tilt=0., gasket=True, trim=0, kind='paint', step_=42):
        s.lift, s.tilt, s.name = lift, tilt, 'x_' + name + '_l'; s.P = np.array(P_, float); form.SURF[s.name] = (lambda g, u, off=0.: s.at(g * 100, u * 100, off), H, True, None); s.solid(s.name, s.P, 0, thick, colour, kind, .0012, step_)
        if gasket: s.solid('x_' + name + '_gasket_l', edge_out(s.P, 3.2), -.0022, thick, BLACK, 'dark', .0005, step_)
        if trim: q = edge_out(s.P, -trim); s.groove([tuple(p) for p in q] + [tuple(q[0])])
    def at(s, a, d, off=0.):
        p = D(a, d); hit, n, _, _ = Fit.tree.ray_cast(V((.3, p[1], p[2])), V((-1, 0, 0)))
        if hit is None: hit, n, _, _ = Fit.tree.find_nearest(V((.02, p[1], p[2]))); hit = V((hit.x, p[1], p[2]))
        n = np.array(n); n = n if n[0] > 0 else -n; n = unit(n * (1, .55, .55)); return np.array(hit) + n * (s.lift + off + s.tilt * (330 - a) / 330)
    def solid(s, name, P_, up, thick, colour, kind, bevel, step_):
        b = bmesh.new(); b.faces.new([b.verts.new((x, y, 0)) for x, y in P_]); lo, hi = P_.min(0), P_.max(0)
        for ax in (0, 1):
            for c in np.arange(lo[ax] + step_ * .6, hi[ax] - step_ * .25, step_): bmesh.ops.bisect_plane(b, geom=b.verts[:] + b.edges[:] + b.faces[:], dist=1e-3, plane_co=(c, 0, 0) if ax == 0 else (0, c, 0), plane_no=(1, 0, 0) if ax == 0 else (0, 1, 0))
        b.verts.index_update(); Q = [(v.co.x, v.co.y) for v in b.verts]; F_ = [tuple(v.index for v in f.verts) for f in b.faces]; rim = [tuple(v.index for v in (l.vert, l.link_loop_next.vert)) for f in b.faces for l in f.loops if len(l.edge.link_faces) == 1]; b.free(); n = len(Q)
        v = [s.at(x, y, up) for x, y in Q] + [s.at(x, y, up - thick) for x, y in Q]; done(raw(name, v, F_ + [tuple(n + i for i in f[::-1]) for f in F_] + [(j, i, n + i, n + j) for i, j in rim]), name, H, colour, kind, bevel, 2, angle=24)
    def groove(s, pts, wide=.0011, colour=BLACK, kind='dark', **k): line(s.name, [(a / 100, d / 100) for a, d in pts], wide, colour, kind, **{'lift': .0004, **k}); return s
    def rivets(s, *pts): [done(turned([(0, .0021), (.7, .0021), (1, .0014)], s.at(a, d, -.001), s.at(a, d, .0012), 8), tag('rivet', True), H, STEEL, 'dark', None) for a, d in pts]; return s
def head():
    first = len(PARTS); Fit.tree = glass()
    # behind the border, top: the plate over the temple. Its long notch lets the glass run back into it like a gill
    c = Fit('temple', [(214, 127), (350, 130), (476, 221), (455, 216), (345, 182), (296, 179), (312, 200), (370, 221), (436, 241), (412, 266), (300, 236), (206, 200)], .0050); c.groove([(228, 142), (340, 146), (404, 188)]); c.groove([(228, 142), (228, 190), (286, 212)]); c.rivets((246, 158), (352, 160), (262, 200), (398, 246)); [c.groove([(268 + i * 13, 158), (262 + i * 13, 170)], .0026) for i in range(3)]
    c = Shell('back', H, [[G(s0, a, .0042) for a in (180, 164, 148, 134, 122)] for s0 in (5.3, 4.6, 4.0)] + [[G(s0, a, .0042) for s0, a in zip((3.42, 3.32, 3.14, 2.94, 2.78), (180, 164, 148, 134, 122))]], sym=True, out=(0, 1, 0), trim=0, thick=.006); c.groove([(.30, .12), (.30, .88)]); c.groove([(.30, .34), (.94, .38)]); c.groove([(.30, .66), (.94, .62)]); c.slots(.45, .46, 3, .035, .22, 0, .0030)
    # the arrowhead over the ear, with a vent, running out into the long swept blade
    c = Fit('arrow', [(206, 196), (300, 232), (395, 262), (487, 297), (343, 322), (262, 301), (152, 250), (168, 214)], .0095, thick=.010); c.groove([(250, 262), (300, 276), (340, 300), (436, 298)]); c.groove([(186, 222), (300, 258)]); c.rivets((196, 244), (276, 292), (348, 312), (430, 288))
    v = Fit('vent', [(312, 271), (386, 260), (411, 268), (342, 288)], .0100, BLACK, .004, gasket=False, kind='dark'); [v.groove([(326 + i * 15, 283 - i * 2.6), (338 + i * 15, 268 - i * 2)], .0022, STEEL) for i in range(5)]
    secs = [(330, 250, 276, .0800, .010), (240, 207, 256, .0860, .012), (100, 137, 178, .0925, .0095), (0, 90, 127, .0975, .0075), (-110, 46, 68, .1025, .0050), (-190, 14, 20, .1055, .0014)]
    def fin(a0, a1, name, col, grow=0.):
        rows = [r for r in secs if a0 <= r[0] <= a1]; ends = [tuple(np.interp(a, [r[0] for r in secs[::-1]], [r[i] for r in secs[::-1]]) for i in range(5)) for a in (a1, a0)]; rows = [ends[0]] + [r for r in rows if a0 < r[0] < a1] + [ends[1]]
        done(loft([[D(a, t - grow, x), D(a, t + (b - t) * .30, x + th / 2 + grow * K), D(a, t + (b - t) * .72, x + th / 2 + grow * K), D(a, b + grow, x), D(a, t + (b - t) * .72, x - th / 2 - grow * K), D(a, t + (b - t) * .30, x - th / 2 - grow * K)] for a, t, b, x, th in rows]), name, H, col, 'paint', .0010, 2, angle=20)
    fin(96, 330, 'x_fin_root_l', PLATE); fin(80, 96, 'x_fin_joint_l', EDGE, -3); fin(-190, 80, 'x_fin_l', PLATE); fin(30, 58, 'x_fin_band_l', SECOND, 1.6); fin(8, 18, 'x_fin_band2_l', SECOND, 1.6)
    # cheek: a stepped plate that bites into the glass, and a darker strap behind it
    c = Fit('cheek', [(335, 325), (343, 355), (445, 388), (445, 428), (409, 430), (409, 452), (440, 462), (432, 512), (388, 474), (350, 424)], .0056); c.groove([(352, 372), (426, 398)]); c.groove([(362, 420), (392, 424), (396, 462)]); c.rivets((434, 398), (372, 388), (420, 480)); [c.groove([(378 + i * 11, 402), (375 + i * 11, 413)], .0026) for i in range(3)]
    c = Fit('strap', [(266, 304), (328, 325), (347, 420), (322, 402), (276, 334)], .0040, SECOND, .010); c.groove([(290, 326), (322, 382)]); c.groove([(304, 326), (330, 376)])
    # the back of the skull, hung on a bearing below the ear
    hull('occiput', H, (-.07, .07, Yd(312), Yd(120), 1.44, Zd(243)), [((0, Yd(160), 1.52), (0, 1, 0)), ((0, Yd(177), Zd(362)), (0, .90, -.43)), ((0, Yd(240), Zd(411)), (0, .41, -.91)), ((.0640, 0, 1.52), (1, -.10, -.22)), ((.044, Yd(178), 1.52), (.85, 1, -.1)), ((0, Yd(300), Zd(420)), (0, -.8, -.6))], SECOND, inlays=(((0, 1, 0), .006, .0035, PLATE), ((1, -.1, -.22), .006, .0035, PLATE), ((-1, -.1, -.22), .006, .0035, PLATE), ((.85, 1, -.1), .005, .0025, PLATE), ((-.85, 1, -.1), .005, .0025, PLATE)))
    e = D(306, 412, .050); w_ = np.array((1., 0, 0)); done(turned([(0, .015), (.5, .0165), (.86, .0165), (.94, .0150), (1, .0125), (1, .0105), (.88, .0095), (.88, .006), (1, .0052), (1, .0008)], e, e + w_ * .023, 28), 'x_bearing_l', H, SECOND, 'paint', .0005); done(turned([(0, .0172), (1, .0172)], e + w_ * .009, e + w_ * .0125, 28), 'x_bearing_band_l', H, EDGE, 'dark', None)
    piston(D(236, 384, .0600), D(296, 416, .0600), .0050, H); piston(D(318, 420, .0640), D(384, 470, .0590), .0046, H)
    cable([D(214, 372, .046), D(262, 424, .050), D(330, 452, .052), D(388, 492, .046)], .0042, 'x_hose_l', H, ribs=.22, n=44)
    # jaw: a guard that hugs the glass and turns up round the chin
    col = [(600, 509, 582, 569, 0.), (598, 506, 577, 573, .013), (560, 516, 535, 579, .026), (512, 537, 484, 566, .037), (474, 500, 432, 540, .047), (438, 459, 378, 494, .058), (409, 440, 324, 444, .064)]; probe = Fit('probe', [(400, 200), (410, 200), (410, 210)], 0., gasket=False); [PARTS.remove(q) or bpy.data.objects.remove(q[0]) for q in list(PARTS) if q[0]['of'].startswith('x_probe')]
    def jp(a, d, x, up): q = probe.at(a, d)[0] if x > .02 else 0; return D(a, d, max(x, q + up) if x else 0.)
    low, mid, top = [jp(l0, l1, x * .90, .000) for _, _, l0, l1, x in col], [D(lerp(u0, l0, .55) + (4 if x < .02 else 0), lerp(u1, l1, .55), 0 if x == 0 else max(x + .003, probe.at(lerp(u0, l0, .5), lerp(u1, l1, .5))[0] + .008 if x > .02 else x + .002)) for u0, u1, l0, l1, x in col], [jp(u0, u1, x, .0050) for u0, u1, _, _, x in col]
    c = Shell('jaw', H, [low, mid, top], sym=True, out=(0, -1, 0), trim=0, thick=.007); [c.groove([(.40, .5 + g * .17), (.40, .5 + g * .44)]) for g in (-1, 1)]; [c.groove([(.10, .5 + g * .16), (.92, .5 + g * .16)]) for g in (-1, 1)]; [line(c.name, [(.62, .5 + g * u), (.86, .5 + g * u)], .0028, BLACK, lift=.0004) for g in (-1, 1) for u in (.205, .225, .245)]; [line(c.name, [(.34, .5 + g * .035), (.62, .5 + g * .035)], .0030, BLACK, lift=.0004) for g in (-1, 1)]
    done(loft([[D(a, d, x) for a, d, x in ((570, 560, -w), (570, 560, w), (430, 528, w * 1.7), (330, 440, w * 2.2), (330, 440, -w * 2.2), (430, 528, -w * 1.7))][::1] for w in (.002, .024)]) if False else loft([[D(a, d, x) for x in (-w, w)] + [D(a - 10, d - 30, x) for x in (w, -w)] for a, d, w in ((560, 566, .018), (480, 552, .034), (430, 528, .044), (330, 440, .054), (250, 402, .050))]), 'x_under_jaw', H, BLACK, 'dark', .001, 1, both=False)
    for o, _ in PARTS[first:]: o.data.transform(M.Translation((0, 0, 1.405)) @ M.Scale(SMALL, 4) @ M.Translation((0, 0, -1.405)))
    # neck: a sleek sleeve with a few seams, narrower than the head by a lot
    N = lambda p: {'spine_03': 1 - step(1.345, 1.375, p[:, 2]), 'neck_01': step(1.345, 1.375, p[:, 2]) * (1 - step(1.405, 1.440, p[:, 2])), 'Head': step(1.405, 1.440, p[:, 2])}
    L_ = Limb([(0, (0, .026, 1.300), .056, .056, .052), (.35, (0, .022, 1.350), .047, .049, .047), (.7, (0, .016, 1.405), .042, .044, .044), (1, (0, .014, 1.460), .042, .044, .044)]); L_.core('x_neck_sleeve', None, 0, 1, m=32, both=False, colour=SINEW, weights=N)
    for P_ in ([(.97, 24), (.62, 30), (.50, 46), (.05, 40)], [(.97, 72), (.40, 62), (.05, 70)], [(.97, 118), (.62, 112), (.50, 126), (.05, 120)]): done(loft([[L_.at(t, a - .9, .0004), L_.at(t, a + .9, .0004), L_.at(t, a + .9, -.001), L_.at(t, a - .9, -.001)] for (t0, a0), (t1, a1) in zip(P_, P_[1:]) for t, a in zip(np.linspace(t0, t1, 9), np.linspace(a0, a1, 9))][::1]), tag('neck_seam', True), None, BLACK, 'dark', None, weights=N)
