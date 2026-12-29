"""Yuna's battle form, built from separate pieces around her own skeleton. Metres; x is her left, y points backward, z up.
Everything is a pointed shell laid over a limb, or a blade. Run inside the open Blender with live.py (its first lines say how).
Tastes are the colours below and the tables of plates in each part."""
import sys, os; HERE_ = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, os.path.join(os.path.dirname(HERE_), 'build'))
from shapes import *
import shapes, metal, katana
GRAPHITE, STEEL, BONE, UNDER, JOINT, RED = '3a3c42', '74787f', 'd2d4cf', '17181d', '454a55', 'ff1c0c'

class Limb:
    """A soft form round a line. rows: (how far along, centre, half width, front, back). Angles: 0 front, 90 outward, 180 back, 270 inward."""
    def __init__(s, rows, front=(0, -1, 0), power=2.):
        s.t = np.array([r[0] for r in rows], float); s.v = np.array([(*r[1], *r[2:]) for r in rows], float); s.p = power; s.f0 = np.array(front, float)
    def row(s, t):      # a smooth reading of the table, also a little beyond its ends
        T = np.clip(t, s.t[0], s.t[-1]); i = int(np.clip(np.searchsorted(s.t, T) - 1, 0, len(s.t) - 2)); a, b = s.t[i], s.t[i + 1]; h = b - a; k = (T - a) / h
        def slope(j): return (s.v[min(j + 1, len(s.t) - 1)] - s.v[max(j - 1, 0)]) / (s.t[min(j + 1, len(s.t) - 1)] - s.t[max(j - 1, 0)])
        m0, m1 = slope(i) * h, slope(i + 1) * h; v = (2 * k**3 - 3 * k**2 + 1) * s.v[i] + (k**3 - 2 * k**2 + k) * m0 + (3 * k**2 - 2 * k**3) * s.v[i + 1] + (k**3 - k**2) * m1
        if t != T: e = slope(0 if t < T else len(s.t) - 1); v = v.copy(); v[:3] += e[:3] * (t - T)
        return v
    def at(s, t, a, off=0.):
        r = s.row(t); d = unit(s.row(t + .01)[:3] - s.row(t - .01)[:3]); d = d if d[2] < 0 else -d; F = unit(s.f0 - (s.f0 @ d) * d); S = np.cross(d, F); S = S if S[0] > 0 else -S
        q = math.radians(a); c, n = math.cos(q), math.sin(q); w, f = r[3], r[4] if c > 0 else r[5]; e = 2 / s.p
        p = r[:3] + S * math.copysign(abs(n) ** e, n) * w + F * math.copysign(abs(c) ** e, c) * f; N = unit(S * n / w + F * c / f); return p + N * off
    def core(s, name, bone, a=None, b=None, n=22, m=24, colour=UNDER, kind='rubber', off=0., both=True, weights=None):
        a = s.t[0] if a is None else a; b = s.t[-1] if b is None else b
        return done(loft([[s.at(t, k * 360 / m, off) for k in range(m)] for t in np.linspace(a, b, n)]), name, bone, colour, kind, 0, both=both, weights=weights)

def mix(rows, k):      # straight reading between rows, so corners stay sharp
    r = np.array(rows, float); return [np.interp(k, r[:, 0], r[:, i]) for i in range(1, r.shape[1])]
SURF = {}
def plate(limb, rows, name, bone, colour=GRAPHITE, lift=.006, crown=.010, ridge=.5, thick=.004, flare=(0, 0), across=False, n=16, m=8, kind='metal', width=.0010, both=True, weights=None, sharp=1., smooth=True):
    """A pointed shell over a limb. rows: (along, from angle, to angle), or with across=True (angle, from along, to along).
    crown: how high its crease stands, ridge: where the crease runs (0 to 1), flare: extra lift at both ends."""
    r = np.array(sorted(rows), float); ks = np.unique(np.concatenate([np.linspace(r[0, 0], r[-1, 0], n), r[:, 0]])); us = np.unique(np.concatenate([np.linspace(0, 1, m + 1), [ridge]])); top, low = [], []
    full = np.max(np.abs(r[:, 2] - r[:, 1]))
    def spot(g, u, off=0.):
        k = lerp(r[0, 0], r[-1, 0], g); a, b = mix(r, k); up = lift + flare[0] * max(0, 1 - g * 2.5) ** 1.6 + flare[1] * max(0, g * 2.5 - 1.5) ** 1.6; w = min(1, abs(b - a) / full * 1.6)
        h = min(u / max(ridge, 1e-6), (1 - u) / max(1 - ridge, 1e-6)) if 0 < ridge < 1 else 1 - abs(u - ridge); q = a + (b - a) * u; return limb.at(*((q, k) if across else (k, q)), up + crown * w * max(h, 0) ** sharp + off)
    SURF[name] = (spot, bone, both, weights)
    for k in ks:
        g = (k - r[0, 0]) / (r[-1, 0] - r[0, 0])
        for u in us: top.append(spot(g, u)); low.append(spot(g, u, -thick * (.35 + .65 * min(1, 4 * min(u, 1 - u) + .2))))
    N, W_ = len(ks), len(us); v = top + low; o = N * W_; ix = lambda i, j: i * W_ + j; f = []
    for i in range(N - 1):
        for j in range(W_ - 1): q = (ix(i, j), ix(i, j + 1), ix(i + 1, j + 1), ix(i + 1, j)); f += [q, tuple(o + x for x in q[::-1])]
    rim = [ix(0, j) for j in range(W_)] + [ix(i, W_ - 1) for i in range(1, N)] + [ix(N - 1, j) for j in range(W_ - 2, -1, -1)] + [ix(i, 0) for i in range(N - 2, 0, -1)]
    f += [(rim[k], rim[(k + 1) % len(rim)], o + rim[(k + 1) % len(rim)], o + rim[k]) for k in range(len(rim))]
    return done(raw(name, v, f), name, bone, colour, kind, width, 1, angle=34, both=both, weights=weights, smooth=smooth)
COUNT = [0]
def line(on, pts, wide=.0014, colour=UNDER, kind='dark', lift=.0003, ends=1., both=None):
    """A thin strip lying on a plate: a seam, a vent, an inlay or a light. pts: (along the plate, across it), both 0 to 1. ends: how wide its ends are."""
    spot, bone, two, weights = SURF[on]; P = []
    for (g0, u0), (g1, u1) in zip(pts, pts[1:]): P += [(lerp(g0, g1, t), lerp(u0, u1, t)) for t in np.linspace(0, 1, 7)[:-1]]
    P.append(pts[-1]); Q = np.array([spot(*p) for p in P]); t = unit(np.gradient(Q, axis=0)); R = []; n = len(P)
    for i, (g, u) in enumerate(P):
        e = 2e-3; N_ = unit(np.cross(spot(g + e, u) - spot(g - e, u), spot(g, min(u + e, 1)) - spot(g, max(u - e, 0)))); N_ = N_ if N_ @ (spot(g, u, .01) - spot(g, u)) > 0 else -N_
        x = np.cross(t[i], N_) * wide / 2 * lerp(ends, 1, min(1, 4 * min(i, n - 1 - i) / (n - 1))); R.append([Q[i] - x - N_ * .001, Q[i] - x + N_ * lift, Q[i] + x + N_ * lift, Q[i] + x - N_ * .001])
    COUNT[0] += 1; return done(loft(R), f'b_line{COUNT[0]}' + ('_l' if (two if both is None else both) else ''), bone, colour, kind, None, both=two if both is None else both, weights=weights, smooth=False)
def vents(on, g0, g1, u0, u1, count, slant=.0, wide=.0035, **k):
    for i in range(count): u = lerp(u0, u1, i / max(1, count - 1)); line(on, [(g0, u), (g1, u + slant)], wide, ends=.3, **k)
def blade(line, wide, thick, face, name, bone, colour=GRAPHITE, kind='metal', n=22, both=True, width=.0006, back=.5, weights=None):
    """A long blade along a line: wide and thick are tables (0 to 1, size), face is the way its flat side looks, back is where the thickest line lies."""
    L = curve(line, n); f = np.linspace(0, 1, n); t = unit(np.gradient(L, axis=0)); R = []
    for i in range(n): O = np.array(face, float); O = unit(O - (O @ t[i]) * t[i]); X = np.cross(t[i], O); w = np.interp(f[i], *zip(*wide)); h = np.interp(f[i], *zip(*thick)); c = L[i] + X * w * (back - .5); R.append([L[i] - X * w / 2, c + O * h / 2, L[i] + X * w / 2, c - O * h / 2])
    return done(loft(R), name, bone, colour, kind, width, 1, angle=20, both=both, weights=weights)
def cable(line, r, name, bone, colour=UNDER, kind='rubber', n=26, m=10, both=True, weights=None, ribs=0):
    L = curve(line, n); t = unit(np.gradient(L, axis=0)); x = unit(np.cross(t[0], (.3, .5, .8))); R = []
    for i in range(n): x = unit(x - (x @ t[i]) * t[i]); y = np.cross(t[i], x); q = r * (1 + ribs * (i % 2)); R.append([L[i] + (x * math.cos(k * 2 * math.pi / m) + y * math.sin(k * 2 * math.pi / m)) * q for k in range(m)])
    return done(loft(R), name, bone, colour, kind, 0, both=both, weights=weights)

THIGH = Limb([(0, (.092, -.004, .925), .066, .070, .078), (.15, (.096, -.004, .865), .069, .076, .082), (.45, (.097, -.002, .750), .060, .070, .068), (.8, (.094, .002, .610), .043, .050, .048), (1, (.0925, .006, .530), .038, .042, .042)])
SHIN = Limb([(0, (.0925, .008, .520), .037, .042, .042), (.22, (.096, .014, .430), .043, .042, .060), (.5, (.0985, .018, .320), .036, .036, .048), (.8, (.100, .024, .190), .026, .028, .030), (1, (.100, .026, .110), .023, .026, .026)])
TORSO = Limb([(0, (0, -.002, .965), .083, .060, .064), (.17, (0, .000, 1.050), .070, .056, .058), (.36, (0, .006, 1.130), .082, .070, .066), (.55, (0, .008, 1.205), .098, .094, .076), (.75, (0, .014, 1.285), .108, .078, .078), (.9, (0, .018, 1.340), .092, .050, .060), (1, (0, .020, 1.375), .050, .040, .046)], power=2.25)
_a, _b, _c = J('upperarm'), J('lowerarm'), J('hand'); ALONG = lambda a, b, t: tuple(a + (b - a) * t)
UPPER = Limb([(0, ALONG(_a, _b, 0), .043, .043, .043), (.3, ALONG(_a, _b, .3), .038, .040, .040), (.65, ALONG(_a, _b, .65), .031, .033, .034), (1, ALONG(_a, _b, 1), .027, .028, .029)])
FORE = Limb([(0, ALONG(_b, _c, 0), .028, .029, .030), (.25, ALONG(_b, _c, .25), .033, .034, .034), (.6, ALONG(_b, _c, .6), .027, .027, .028), (1, ALONG(_b, _c, 1), .019, .022, .022)])
HEAD = Limb([(0, (0, -.040, 1.388), .020, .058, .040), (.12, (0, -.030, 1.420), .044, .080, .066), (.32, (0, -.022, 1.474), .062, .092, .092), (.52, (0, -.014, 1.528), .070, .094, .116), (.70, (0, -.004, 1.574), .066, .084, .122), (.86, (0, .008, 1.608), .050, .064, .104), (.96, (0, .020, 1.628), .028, .038, .066), (1, (0, .026, 1.634), .008, .012, .020)], power=1.72)

def legs():
    THIGH.core('b_thigh_l', 'thigh_l', .05, 1.0); SHIN.core('b_shin_l', 'calf_l', .02, 1.0)
    # thigh: one long plate that ends in a point over the knee, one behind it, and a thin inner one
    plate(THIGH, [(-.16, 74, 100), (.02, 24, 118), (.20, -14, 108), (.50, -24, 104), (.78, -20, 72), (1.0, 2, 14)], 'b_thigh_front_l', 'thigh_l', ridge=.42, crown=.014, lift=.006, flare=(-.002, .010), n=22)
    T = 'b_thigh_front_l'; line(T, [(.30, .02), (.36, .30), (.62, .34), (.70, .10)]); line(T, [(.22, .99), (.30, .66), (.66, .60), (.76, .80), (.78, .99)]); line(T, [(.44, .52), (.62, .50)], .004); vents(T, .40, .50, .74, .86, 3, .03)
    plate(THIGH, [(.16, 118, 150), (.26, 112, 186), (.55, 110, 180), (.86, 128, 142)], 'b_thigh_back_l', 'thigh_l', STEEL, ridge=.35, crown=.008, lift=.004)
    plate(THIGH, [(.34, 296, 318), (.42, 276, 326), (.66, 280, 326), (.88, 312, 324)], 'b_thigh_inner_l', 'thigh_l', STEEL, ridge=.5, crown=.005, lift=.003)
    plate(THIGH, [(.30, 107.4, 109), (.36, 106.4, 110), (.62, 105.0, 109), (.68, 106, 107.6)], 'b_thigh_light_l', 'thigh_l', RED, ridge=.5, crown=.0, lift=.0042, thick=.002, kind='glow', m=2, width=None)
    a, b = np.linspace(0, math.pi, 11), np.arange(18) * math.pi / 9; done(loft([[np.array((.090, -.006, .895)) + (.058 * max(math.sin(t), .02) * math.cos(u), .064 * max(math.sin(t), .02) * math.sin(u), .062 * math.cos(t)) for u in b] for t in a]), 'b_hipball_l', 'thigh_l', UNDER, 'rubber', 0)
    for a, b, r, c, n in ((-.047, -.034, .026, JOINT, 'in'), (-.036, .036, .032, UNDER, 'drum'), (.034, .047, .026, JOINT, 'out')): done(turned([(0, r - .004), (.15, r), (.85, r), (1, r - .004)], (.0925 + a, .008, .515), (.0925 + b, .008, .515), 26), f'b_knee_{n}_l', 'calf_l', c, 'dark', .001)
    # greave: a knife edge down the shin that rises over the knee as a spike
    plate(SHIN, [(-.17, -3, 3), (-.02, -34, 34), (.12, -66, 66), (.34, -78, 78), (.62, -64, 64), (.88, -46, 46), (1.02, -8, 8)], 'b_greave_l', 'calf_l', ridge=.5, crown=.019, lift=.007, flare=(.016, .004), n=22, sharp=1.15)
    G_ = 'b_greave_l'; [line(G_, [(.26, h(.02)), (.33, h(.26)), (.62, h(.36)), (.72, h(.18)), (.74, h(.02))]) for h in (lambda u: u, lambda u: 1 - u)]; line(G_, [(.36, .80), (.56, .74)], .003, RED, 'glow', .0006, .2)
    for g, n in ((1, 'out'), (-1, 'in')): plate(SHIN, [(.03, 180 - g * 62, 180 - g * 40), (.16, 180 - g * 88, 180 - g * 8), (.42, 180 - g * 82, 180 - g * 6), (.74, 180 - g * 60, 180 - g * 34)], f'b_calf_{n}_l', 'calf_l', STEEL, ridge=.55, crown=.007, lift=.004); vents(f'b_calf_{n}_l', .42, .54, .30, .46, 2, .02)
    blade([(.099, .060, .455), (.103, .092, .400), (.106, .106, .330), (.107, .150, .268)][::1], [(0, .004), (.25, .036), (.6, .026), (1, .001)], [(0, .004), (.3, .010), (1, .001)], (1, 0, 0), 'b_heelfin_l', 'calf_l', BONE)
    # foot: talons in front and a blade for a heel, as if always about to spring
    for a, b, r, c, n in ((-.034, -.024, .021, JOINT, 'in'), (-.025, .025, .024, UNDER, 'mid'), (.024, .034, .021, JOINT, 'out')): done(turned([(0, r - .003), (.15, r), (.85, r), (1, r - .003)], (.101 + a, .025, .115), (.101 + b, .025, .115), 22), f'b_ankle_{n}_l', 'foot_l', c, 'dark', .001)
    m = .102; sec = lambda y, h, lo, hi, w2: [(m - h, y, lo), (m - h, y, lo + (hi - lo) * .45), (m - h * w2, y, hi), (m, y, hi + .004), (m + h * w2, y, hi), (m + h, y, lo + (hi - lo) * .45), (m + h, y, lo)]
    done(loft([sec(.042, .020, .072, .100, .6), sec(.010, .029, .050, .118, .5), sec(-.025, .034, .022, .092, .45), sec(-.058, .037, .008, .056, .5), sec(-.074, .036, .008, .044, .5)]), 'b_instep_l', 'foot_l', GRAPHITE, width=.0012)
    for k, (x0, x1, y1, w) in enumerate(((.081, .072, -.150, .023), (.104, .106, -.176, .025), (.126, .138, -.146, .023))):
        s_ = lambda y, x, h, z: [(x - h, y, .002), (x - h * .9, y, z * .5), (x, y, z), (x + h * .9, y, z * .5), (x + h, y, .002)]; e = -.066; done(loft([s_(e, x0, w * .5, .040), s_(lerp(e, y1, .35), lerp(x0, x1, .35), w * .52, .036), s_(lerp(e, y1, .7), lerp(x0, x1, .7), w * .36, .022), s_(y1, x1, .0012, .003)]), f'b_talon{k}_l', 'ball_l', BONE if k == 1 else STEEL, width=.0008)
    blade([(.101, .040, .108), (.101, .066, .070), (.101, .076, .034), (.101, .092, .001)], [(0, .030), (.4, .026), (1, .003)], [(0, .020), (.5, .012), (1, .002)], (1, 0, 0), 'b_heel_l', 'foot_l', GRAPHITE)
def hips():
    metal.waist()
    soft = Limb([(0, (0, -.004, 1.035), .080, .062, .062), (.35, (0, -.002, .985), .104, .076, .080), (.7, (0, 0, .925), .118, .078, .092), (1, (0, 0, .860), .060, .056, .060)], power=2.2); soft.core('b_pelvis', 'pelvis', .1, .98, both=False)
    plate(soft, [(.02, 40, 60), (.18, 18, 104), (.44, 24, 108), (.70, 62, 92)], 'b_hip_belt_l', 'pelvis', GRAPHITE, ridge=.45, crown=.010, lift=.010, flare=(.006, 0))
    plate(soft, [(.05, 128, 150), (.2, 108, 174), (.55, 116, 174), (.86, 164, 174)], 'b_hip_rear_l', 'pelvis', GRAPHITE, ridge=.4, crown=.010, lift=.008)
    plate(soft, [(.12, -15, 15), (.30, -20, 20), (.62, -15, 15), (1.0, -5, 5)], 'b_fauld', 'pelvis', BONE, ridge=.5, crown=.012, lift=.010, both=False)
    # long blades from the hips: what is left of a jacket's swing
    blade([(.112, -.018, 1.002), (.158, .010, .930), (.176, .058, .800), (.178, .128, .620)], [(0, .030), (.22, .072), (.6, .052), (1, .001)], [(0, .006), (.3, .012), (1, .001)], (1, -.25, .25), 'b_tasset_l', 'pelvis', BONE, back=.38)
    blade([(.092, .052, 1.000), (.126, .092, .915), (.136, .140, .775), (.130, .222, .560)], [(0, .024), (.22, .056), (.6, .042), (1, .001)], [(0, .006), (.3, .010), (1, .001)], (1, .55, .25), 'b_tail_l', 'pelvis', GRAPHITE, back=.38)
def torso():
    w = lambda p: {'spine_02': 1 - step(1.10, 1.17, p[:, 2]), 'spine_03': step(1.10, 1.17, p[:, 2])}
    TORSO.core('b_torso', None, .30, 1.0, both=False, weights=w)
    plate(TORSO, [(3, .60, .90), (20, .47, .925), (46, .42, .93), (72, .50, .90), (92, .64, .80)], 'b_breast_l', 'spine_03', GRAPHITE, across=True, ridge=.36, crown=.016, lift=.008, n=22, m=10, sharp=.85)
    B_ = 'b_breast_l'; line(B_, [(.20, .02), (.26, .30), (.62, .36), (.80, .16), (.99, .22)]); line(B_, [(.26, .30), (.20, .62), (.24, .98)]); vents(B_, .70, .82, .56, .74, 3, -.02)
    plate(TORSO, [(.70, -1.6, 1.6), (.78, -4, 4), (.86, -3, 3), (.93, -.8, .8)], 'b_heart', 'spine_03', RED, lift=.011, crown=.004, kind='glow', both=False, m=4, width=None)
    for k in range(3): z = .435 - k * .075; plate(TORSO, [(8 + k * 5, z - .030, z - .022), (34, z - .034, z + .016), (78, z + .004, z + .058), (116 - k * 4, z + .052, z + .072)], f'b_rib{k}_l', 'spine_03' if k == 0 else 'spine_02', (STEEL, GRAPHITE, STEEL)[k], across=True, ridge=.4, crown=.006, lift=.006 - k * .0005)
    plate(TORSO, [(.42, 118, 128), (.55, 104, 170), (.80, 102, 172), (.93, 128, 168)], 'b_shoulderblade_l', 'spine_03', GRAPHITE, ridge=.55, crown=.014, lift=.007); S_ = 'b_shoulderblade_l'; line(S_, [(.30, .98), (.42, .62), (.74, .56), (.86, .30), (.88, .02)]); line(S_, [(.40, .30), (.70, .24)], .0035, RED, 'glow', .0006, .2)
    for k in range(6): t = .92 - k * .082; plate(TORSO, [(t + .034, 176, 184), (t - .004, 169, 191), (t - .050, 178.6, 181.4)], f'b_spine{k}', 'spine_03' if t > .5 else 'spine_02', BONE if k == 0 else STEEL, lift=.010, crown=.012, flare=(0, .010), n=8, m=4, both=False)
    # XX, once printed on her shirt, now cut into the plate over her heart
    for x0 in (.36, .50):
        for q in ((.60, .82), (.82, .60)): line(B_, [(x0, q[0]), (x0 + .10, q[1])], .0034, BONE, 'metal', .0004, .5, both=False)
    # collar: the base of the hood, standing up behind her neck
    C_ = Limb([(0, (0, .018, 1.318), .096, .070, .066), (.5, (0, .022, 1.372), .070, .062, .058), (1, (0, .030, 1.430), .078, .070, .072)]); plate(C_, [(52, .12, .30), (84, .02, .62), (128, 0, .98), (168, .02, .74), (180, .04, .60)], 'b_collar_l', 'spine_03', BONE, across=True, ridge=.35, crown=.007, lift=.006, n=20)
    metal.neck()
def arms():
    UPPER.core('b_upper_l', 'upperarm_l', -.05, 1.); FORE.core('b_fore_l', 'lowerarm_l', 0, 1.); o = turned([(0, .020), (.12, .025), (.88, .025), (1, .020)], _b - (0, .034, 0), _b + (0, .034, 0), 22); done(o, 'b_elbow_l', 'lowerarm_l', JOINT, 'dark', .001)
    a, b = np.linspace(0, math.pi, 11), np.arange(18) * math.pi / 9; done(loft([[_a + np.array((-.004, 0, -.002)) + .047 * np.array((max(math.sin(t), .02) * math.cos(u), max(math.sin(t), .02) * math.sin(u), math.cos(t))) for u in b] for t in a]), 'b_shoulder_l', 'upperarm_l', UNDER, 'rubber', 0)
    # shoulder: three scales, the upper one white like her jacket, each drawn out to a point behind
    for k, (c, t0, t1, l, f) in enumerate(((BONE, -.42, .62, .020, .030), (GRAPHITE, .02, .66, .012, .014), (STEEL, .30, .84, .006, .008))): plate(UPPER, [(t0, 70, 112), (lerp(t0, t1, .16), 28, 158), (lerp(t0, t1, .45), 14, 172), (lerp(t0, t1, .72), 78, 168), (t1, 140, 146)], f'b_pauldron{k}_l', 'upperarm_l', c, ridge=.52, crown=.016 - k * .003, lift=l, flare=(-.014 if k == 0 else -.004, f), n=20, m=10)
    P_ = 'b_pauldron0_l'; line(P_, [(.20, .02), (.28, .28), (.52, .36), (.66, .20)]); line(P_, [(.22, .98), (.34, .74), (.80, .70)]); vents(P_, .34, .46, .58, .66, 2, .0, .004)
    plate(UPPER, [(.40, 262, 286), (.55, 236, 312), (.86, 262, 290)], 'b_upper_inner_l', 'upperarm_l', GRAPHITE, lift=.003, crown=.004)
    # gauntlet: long, closed, and running past the elbow as a blade
    plate(FORE, [(.06, 66, 96), (.18, 22, 150), (.50, 14, 160), (.86, 30, 146), (1.02, 78, 100)], 'b_gauntlet_l', 'lowerarm_l', GRAPHITE, ridge=.55, crown=.014, lift=.007, n=20); A_ = 'b_gauntlet_l'; line(A_, [(.24, .02), (.34, .30), (.66, .36), (.80, .10)]); line(A_, [(.30, .98), (.40, .76), (.74, .72), (.84, .92)]); line(A_, [(.36, .46), (.70, .46)], .0032, RED, 'glow', .0006, .2)
    plate(FORE, [(.14, 250, 280), (.26, 206, 330), (.60, 210, 326), (.90, 256, 282)], 'b_gauntlet_in_l', 'lowerarm_l', STEEL, crown=.005, lift=.004)
    u = unit(_c - _b); out = unit(np.array((.0, 1., 0)) + np.array((.7, 0, .5)) * .8); p = lambda t, o: _b + (_c - _b) * t + out * o; blade([p(.86, .030), p(.45, .046), p(.02, .058), p(-.55, .088)], [(0, .003), (.35, .026), (.65, .024), (1, .001)], [(0, .003), (.5, .009), (1, .001)], np.cross(u, out), 'b_elbow_blade_l', 'lowerarm_l', BONE)
    # hands: bare machine, ending in claws
    H = json.load(open(HERE_ + '/fingers.json')); g = lambda n: np.array(H[n]); u = unit(g('middle_01') - _c); side = unit(g('index_01') - g('pinky_01')); up = unit(np.cross(u, side)); up = up if up[0] > 0 else -up
    def slab_(rows): return loft([[c + side * w + up * h * .5, c + side * w * .7 + up * h, c - side * w * .7 + up * h, c - side * w + up * h * .5, c - side * w - up * h * .6, c + side * w - up * h * .6] for c, w, h in rows])
    mid = (g('index_01') + g('pinky_01')) / 2; done(slab_([(_c - u * .006, .017, .015), (_c + u * .020, .025, .016), (mid - u * .010, .034, .014), (mid + u * .004, .033, .011)]), 'b_palm_l', 'hand_l', UNDER, 'dark', .0012)
    done(slab_([(_c + u * .004 + up * .012, .012, .005), (_c + u * .026 + up * .013, .023, .007), (mid - u * .012 + up * .011, .030, .006), (mid + u * .010 + up * .009, .014, .003)]), 'b_handplate_l', 'hand_l', GRAPHITE, width=.0008)
    for f, r in (('thumb', .0098), ('index', .0088), ('middle', .0092), ('ring', .0088), ('pinky', .0080)):
        q = [g(f'{f}_0{i}') for i in (1, 2, 3)] + [g(f'{f}_04_leaf')]
        for i in range(3):
            a, b = q[i], q[i + 1]; d = unit(b - a); bone = f'{f}_0{i + 1}_l'; done(turned([(0, r * .75), (.10, r * .95), (.80, r * .82), (1, r * .6)], a, b, 10), f'b_{f}{i}_l', bone, UNDER, 'dark', .0005, 1); k = r * (1.0 - i * .08); o = up if f != 'thumb' else unit(up - side * .3); o = unit(o - (o @ d) * d)
            if i < 2: blade([a - d * .002 + o * k * .62, (a + b) / 2 + o * k * .78, b + d * .003 + o * k * .45], [(0, k * .9), (.35, k * 1.9), (1, k * .5)], [(0, .003), (.5, .0065), (1, .002)], o, f'b_{f}plate{i}_l', bone, STEEL, n=7, width=.0004)
            else: L_ = .034 if f != 'thumb' else .026; blade([a + o * k * .45, b + o * k * .40, b + d * L_ * .55 + o * k * .05, b + d * L_ - o * k * 1.0], [(0, k * 1.5), (.45, k * 1.75), (1, .0008)], [(0, .006), (.45, .0085), (1, .0008)], o, f'b_{f}claw_l', bone, BONE, n=12, width=.0004)
def head():
    first = len(PARTS)
    HEAD.core('b_skull', 'Head', 0, 1, n=26, m=36, colour=UNDER, kind='dark', both=False)
    # mask: a smooth wedge without a mouth. Its upper edge and the hood's lower edge leave a slit that climbs outward: her eyes
    plate(HEAD, [(0, -.03, .390), (12, -.01, .412), (30, .02, .450), (52, .10, .492), (66, .20, .500), (78, .32, .44)], 'b_mask_l', 'Head', GRAPHITE, across=True, ridge=.80, crown=.006, lift=.009, thick=.007, n=20, m=10)
    M_ = 'b_mask_l'; line(M_, [(.02, .56), (.22, .44), (.46, .50), (.70, .30)]); [line(M_, [(.30 + k * .085, .62 + k * .01), (.27 + k * .085, .40 + k * .03)], .0034, UNDER, 'dark', .0004, .2) for k in range(3)]
    plate(HEAD, [(4, .405, .415), (12, .422, .440), (30, .460, .488), (54, .506, .538), (68, .530, .540)], 'b_eye_l', 'Head', RED, across=True, ridge=.5, crown=0, lift=.0045, thick=.003, kind='glow', m=2, n=16, width=None)
    # the hood, turned to armour: a peak between the eyes, sweeping back into a long point behind
    plate(HEAD, [(0, .405, .90), (12, .448, .93), (30, .498, .95), (54, .552, .97), (72, .545, .985), (88, .47, .99), (106, .40, .995), (134, .42, .995), (180, .44, .995)], 'b_cowl_l', 'Head', BONE, across=True, ridge=.34, crown=.013, lift=.013, thick=.006, n=30, m=12, sharp=.75)
    K_ = 'b_cowl_l'; line(K_, [(.02, .30), (.10, .42), (.30, .52), (.52, .56), (.62, .50)]); line(K_, [(.30, .52), (.36, .16), (.42, .02)]); vents(K_, .56, .66, .22, .40, 3, .02, .0036)
    # the crest that was sewn on her hood, now engraved: drawn out into a four-pointed star
    c0, c1, du = .27, .74, .125; dg = .062
    for q in range(4):
        a = q * math.pi / 2; way = lambda r, w: (c0 + dg * r * math.cos(a + w), c1 + du * r * math.sin(a + w)); line(K_, [way(r, w) for r, w in ((.40, 0), (.72, .42), (2.0 if q % 2 == 0 else 1.5, 0), (.72, -.42), (.40, 0))], .0015, '5a5d62'); line(K_, [way(.62, .785), way(1.25, .785)], .0024, '5a5d62', ends=.1)
    # cheek blades: the sides of the hood, coming forward along the jaw
    blade([(.074, .062, 1.530), (.084, .010, 1.490), (.074, -.050, 1.440), (.044, -.118, 1.398)], [(0, .030), (.3, .046), (.65, .030), (1, .001)], [(0, .006), (.3, .010), (1, .001)], (1, -.25, 0), 'b_cheek_l', 'Head', BONE, back=.45)
    blade([(.070, .090, 1.500), (.078, .050, 1.458), (.070, .006, 1.424), (.054, -.040, 1.398)], [(0, .010), (.3, .030), (1, .001)], [(0, .004), (.3, .009), (1, .001)], (1, -.1, 0), 'b_cheek_low_l', 'Head', STEEL, back=.45)
    # a keel over the top, and long blades swept back where the hood had its point
    blade([(0, -.122, 1.520), (0, -.104, 1.586), (0, -.040, 1.634), (0, .070, 1.652), (0, .240, 1.640)], [(0, .004), (.3, .030), (.6, .036), (1, .001)], [(0, .006), (.4, .016), (1, .001)], (1, 0, 0), 'b_keel', 'Head', GRAPHITE, both=False, back=.7)
    blade([(.070, -.036, 1.556), (.094, .030, 1.600), (.112, .120, 1.660), (.122, .250, 1.752)], [(0, .012), (.18, .040), (.55, .028), (1, .001)], [(0, .008), (.3, .011), (1, .001)], (1, -.25, .1), 'b_horn_l', 'Head', GRAPHITE, back=.4)
    blade([(.076, .010, 1.536), (.096, .070, 1.554), (.106, .140, 1.576), (.108, .235, 1.622)], [(0, .010), (.25, .028), (1, .001)], [(0, .006), (.3, .009), (1, .001)], (1, -.2, .1), 'b_horn_low_l', 'Head', STEEL, back=.4)
    w = lambda p: {'Head': step(1.36, 1.47, p[:, 2]), 'spine_03': 1 - step(1.36, 1.47, p[:, 2])}
    for o, _ in PARTS[first:]: o.data.transform(M.Translation((0, 0, 1.40)) @ M.Scale(.93, 4) @ M.Translation((0, 0, -1.40)))      # a smaller head reads as taller and older
    for k, (x, o) in enumerate(((.016, .165), (.042, .150), (.062, .125))): cable([(x, .070, 1.50), (x * 1.15, o, 1.468), (x * 1.3, o + .008, 1.400), (x * 1.2, .080, 1.325)], .0065, f'b_mane{k}_l', None, UNDER, weights=w, ribs=.18, n=40)
def sword():
    """Her own katana, drawn. The sheath stays on her left hip; the rest is moved into her right hand."""
    K = katana; K.GUN, K.PALE, K.AMBER, K.GLOW, K.BLACK = '24262c', '3a3e47', 'c9cdcb', RED, '15161a'; first = len(PARTS); K.build()
    S = np.linspace(-.016, .86, 26); prof = lambda s: 1. if s < .78 else max(.02, 1 - ((s - .78) / .08) ** 1.5); R, E = [], []
    for s in S: k = prof(s); R.append([K.at(s, .0250 - .047 * (1 - k)), K.at(s, .0090 - .031 * (1 - k), .0042 * k), K.at(s, -.0200, .0050 * k), K.at(s, -.0220), K.at(s, -.0200, -.0050 * k), K.at(s, .0090 - .031 * (1 - k), -.0042 * k)])
    for s in S[1:-3]: E.append([K.at(s, -.0060, .0053), K.at(s, -.0085, .0053), K.at(s, -.0085, -.0053), K.at(s, -.0060, -.0053)])
    done(loft(R), 'b_blade', None, '9aa3ad', 'steel', None, both=False, smooth=False); done(loft(E), 'b_blade_light', None, RED, 'glow', None, both=False)
    H = json.load(open(HERE_ + '/fingers.json')); g = lambda n: np.array(H[n]) * (-1, 1, 1); u = unit(g('middle_01') - g('hand')); side = g('index_01') - g('pinky_01'); side = unit(side - (side @ u) * u); palm = np.cross(u, side); palm = palm if palm[0] > 0 else -palm
    at = (g('index_01') + g('pinky_01')) / 2 - u * .012 + palm * .030; O = np.array(K.OUT); old = M((K.D, K.UP, O)).transposed(); D_ = unit(side + u * .22); U_ = unit(u - (u @ D_) * D_); X_ = np.cross(D_, U_) * (1 if np.cross(K.D, K.UP) @ O > 0 else -1); q = (M((D_, U_, X_)).transposed() @ old.inverted()).to_4x4(); move = M.Translation(at) @ q @ M.Translation(-V(K.at(-.095)))
    global SWORD; SWORD = (V(D_), V(U_))
    for o, _ in PARTS[first:]:
        if not o['of'].startswith('sheath'): o.data.transform(move); o['bone'] = 'hand_r'; o['drawn'] = 1
def build(): legs(); hips(); torso(); arms(); head(); sword()
