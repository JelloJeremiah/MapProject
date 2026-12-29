"""Yuna's battle form: an athletic body of artificial muscle in fitted plate, layered like a knight's harness.
Muscles are spindles along the limbs; plates are coarse grids of points, so each one is a few flat facets. Built in the open Blender by live.py.
The V shape comes from ribs, back and a tight waist, never from large shoulders."""
import sys, os; HERE_ = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, os.path.join(os.path.dirname(HERE_), 'build'))
from hard import *
import metal, katana, form
from form import Limb, blade, cable, line
PLATE, SECOND, EDGE, MUSCLE, SINEW, BLOOD = 'a3a9ab', '555b61', '24272c', '1b1d21', '32363c', '5e1512'; CORD = '8a1a14'
_a, _b, _c = form._a, form._b, form._c; U = frame_at(_a, _b); F = frame_at(_b, _c)

def muscle(pts, r, name, bone, colour=MUSCLE, flat=.62, face=(0, -1, 0), both=True, weights=None, fibres=9, n=20, full=.5):
    """A bundle of fibres that swells between two sinews. pts: its line; r: its half width at the fullest; face: where its flat side looks."""
    L = curve(pts, n); t = unit(np.gradient(L, axis=0)); m = fibres * 2; R = []
    for i in range(n):
        f = i / (n - 1); O = np.array(face, float); O = unit(O - (O @ t[i]) * t[i]); X = np.cross(t[i], O); g = f / full * .5 if f < full else .5 + (f - full) / (1 - full) * .5; w = r * (.20 + .80 * math.sin(math.pi * g) ** .85)
        R.append([L[i] + (X * math.cos(k * 2 * math.pi / m) + O * math.sin(k * 2 * math.pi / m) * flat) * w * (1 if k % 2 else .90) for k in range(m)])
    return done(loft(R), tag(name, both), bone, colour, 'rubber', 0, both=both, weights=weights)
class Shell:
    """A plate from a coarse grid of points: rows from its lower edge up, columns from front to back (or from the middle outward with sym)."""
    def __init__(s, name, bone, G, colour=PLATE, thick=.0045, under=EDGE, sym=False, both=True, weights=None, out=None, trim=.13, bevel=.0013, kind='paint', lip=.0055):
        G = np.array(G, float)
        if sym: G = np.concatenate([G[:, :0:-1] * (-1, 1, 1), G], 1); both = False
        s.G, s.both, s.bone, s.weights, s.colour, s.cuts = G, both, bone, weights, colour, []; N = np.cross(np.gradient(G, axis=0), np.gradient(G, axis=1)); N = N / np.maximum(np.linalg.norm(N, axis=2, keepdims=True), 1e-9); mid = G[G.shape[0] // 2, G.shape[1] // 2]; o = np.array(out, float) if out is not None else mid - (G[0, 0] + G[0, -1] + G[-1, 0] + G[-1, -1]) / 4
        s.N = N if (N[N.shape[0] // 2, N.shape[1] // 2] @ o) > 0 else -N; s.name = 'x_' + name + ('_l' if both else ''); s.solid(s.name, G, thick, colour, kind, bevel); form.SURF[s.name] = (s.spot, bone, both, weights)
        if under:      # the darker layer it sits on, showing as a fine edge all round
            E = G - s.N * thick * .8; H = E.copy(); push = lambda a, b: a + unit(a - b) * lip; H[0] = push(E[0], E[1]); H[-1] = push(E[-1], E[-2]); K = H.copy(); 
            if not (sym and np.allclose(G[:, 0], G[:, -1], atol=.004)): K[:, 0] = push(H[:, 0], H[:, 1]); K[:, -1] = push(H[:, -1], H[:, -2])
            s.solid('x_' + name + '_under' + ('_l' if both else ''), K, .003, under, 'dark', .0007)
        if trim:      # a groove that follows the outline, as on a knight's plate
            t = trim; line(s.name, [(t, t), (t, 1 - t), (1 - t, 1 - t), (1 - t, t), (t, t)], .0011, BLACK, lift=.0004)
    def solid(s, name, G, thick, colour, kind, bevel):
        R_, C_ = G.shape[:2]; v = np.concatenate([G.reshape(-1, 3), (G - s.N * thick).reshape(-1, 3)]); o = R_ * C_; ix = lambda i, j: i * C_ + j; f = []
        for i in range(R_ - 1):
            for j in range(C_ - 1): q = (ix(i, j), ix(i, j + 1), ix(i + 1, j + 1), ix(i + 1, j)); f += [q, tuple(o + x for x in q[::-1])]
        rim = [ix(0, j) for j in range(C_)] + [ix(i, C_ - 1) for i in range(1, R_)] + [ix(R_ - 1, j) for j in range(C_ - 2, -1, -1)] + [ix(i, 0) for i in range(R_ - 2, 0, -1)]; f += [(rim[k], rim[(k + 1) % len(rim)], o + rim[(k + 1) % len(rim)], o + rim[k]) for k in range(len(rim))]
        return done(raw(name, v, f), name, s.bone, colour, kind, bevel, 2, angle=11, both=s.both, weights=s.weights)
    def spot(s, g, u, off=0.):
        R_, C_ = s.G.shape[:2]; y, x = np.clip(g, 0, 1) * (R_ - 1), np.clip(u, 0, 1) * (C_ - 1); i, j = min(int(y), R_ - 2), min(int(x), C_ - 2); a, b = y - i, x - j; w = ((1 - a) * (1 - b), (1 - a) * b, a * (1 - b), a * b); k = ((i, j), (i, j + 1), (i + 1, j), (i + 1, j + 1)); return sum(c * (s.G[q] + s.N[q] * off) for c, q in zip(w, k))
    def q(s, i, j):
        G = s.G; c = [G[i, j], G[i, j + 1], G[i + 1, j + 1], G[i + 1, j]]; q = Quad(c, s); return q if q.n @ s.N[i, j] > 0 else Quad([c[1], c[0], c[3], c[2]], s)
    def groove(s, pts, wide=.0012, colour=BLACK, **k): line(s.name, pts, wide, colour, **{"lift": .0004, **k}); return s
    def slots(s, g, u, n=3, step=.05, long=.12, lean=.03, wide=.0034, colour=BLACK, **k): [line(s.name, [(g, u + i * step), (g + long, u + i * step + lean)], wide, colour, lift=.0004, ends=.8, **k) for i in range(n)]; return s
    def light(s, pts, wide=.003): line(s.name, pts, wide * 2.1, BLACK, lift=.0004, ends=.6); line(s.name, pts, wide, RED, 'glow', lift=.0009, ends=.3); return s
def yaw(o, turn, pitch=0):      # a place to lay a plate: 0 faces forward, 90 outward, 180 back; pitch tips it upward
    a, p = math.radians(turn), math.radians(pitch); n = np.array((math.sin(a) * math.cos(p), -math.cos(a) * math.cos(p), math.sin(p))); u = np.array((math.cos(a), math.sin(a), 0)); return np.array(o, float), u, np.cross(n, u), n
def limb_at(T, p, n=(1, 0, 0), up=(0, 0, 1)): z = T(np.zeros(3)); n, v = unit(T(np.array(n, float)) - z), unit(T(np.array(up, float)) - z); v = unit(v - (v @ n) * n); return T(np.array(p, float)), np.cross(v, n), v, n
def mirror(half): return half + [(-u, v) for u, v in half[::-1] if abs(u) > 1e-6]
class Carve:
    """A plate cut from a solid: an outline seen from straight on, and a roof of a few flat planes. Each plane is (height, slope across, slope up, where across, where up);
    the lowest one wins, so creases are always straight and hard."""
    def __init__(s, name, bone, at, outline, planes, colour=PLATE, both=True, weights=None, depth=.030, under=True, trim=.80, layer=None, kind='paint', bevel=.0012):
        s.at, s.planes, s.both, s.bone, s.weights, s.colour, s.name, s.line = at, planes, both, bone, weights, colour, 'x_' + name + ('_l' if both else ''), np.array(outline, float); s.mid = s.line.mean(0); form.SURF[s.name] = (s.spot, bone, both, weights); s.solid(s.name, s.line, 0, depth, colour, kind, bevel)
        if under: d = s.line - s.mid; s.solid(s.name.replace('x_' + name, 'x_' + name + '_under'), s.line + d / np.linalg.norm(d, axis=1, keepdims=True) * .0042, -.0042, depth, EDGE, 'dark', .0008)
        if trim: s.groove([tuple(p) for p in s.small(trim)] + [tuple(s.small(trim)[0])])
        if layer: s.layer(*layer)
    def roof(s, u, v): return min(h + a * (u - u0) + b * (v - v0) for h, a, b, u0, v0 in s.planes)
    def small(s, k, to=(0, 0)): return s.mid + (s.line - s.mid) * k + to
    def spot(s, u, v, off=0.): o, U_, V_, N = s.at; return o + U_ * u + V_ * v + N * (s.roof(u, v) + off)
    def solid(s, name, line_, lift, depth, colour, kind, bevel):
        b = bmesh.new(); n = len(line_); lo = [b.verts.new((u, v, -depth)) for u, v in line_]; hi = [b.verts.new((u, v, .3)) for u, v in line_]; b.faces.new(lo[::-1]); b.faces.new(hi); [b.faces.new((lo[k], lo[(k + 1) % n], hi[(k + 1) % n], hi[k])) for k in range(n)]
        for h, a, c, u0, v0 in s.planes:
            g = bmesh.ops.bisect_plane(b, geom=b.verts[:] + b.edges[:] + b.faces[:], dist=1e-6, plane_co=(u0, v0, h + lift), plane_no=V((-a, -c, 1)).normalized(), clear_outer=True); e = [x for x in b.edges if len(x.link_faces) == 1]
            if e: bmesh.ops.holes_fill(b, edges=e, sides=0)
        o, U_, V_, N = s.at; bmesh.ops.remove_doubles(b, verts=b.verts, dist=1e-5); bmesh.ops.recalc_face_normals(b, faces=b.faces); me = bpy.data.meshes.new(name); b.to_mesh(me); b.free(); me.transform(M(((U_[0], V_[0], N[0], o[0]), (U_[1], V_[1], N[1], o[1]), (U_[2], V_[2], N[2], o[2]), (0, 0, 0, 1)))); q = bpy.data.objects.new(name, me); bpy.context.scene.collection.objects.link(q); return done(q, name, s.bone, colour, kind, bevel, 2, angle=9, both=s.both, weights=s.weights)
    def layer(s, outline, h=.0045, colour=None, kind='paint', depth=.004): s.solid(tag('layer', s.both), np.array(outline, float), h, depth - 0, colour or s.colour, kind, .0009); return s
    def groove(s, pts, wide=.0011, colour=BLACK, **k): line(s.name, pts, wide, colour, **{"lift": .0004, **k}); return s
    def slots(s, u, v, n=3, gap=.008, long=.016, lean=.004, wide=.0036, colour=BLACK, h=.0004, **k): [line(s.name, [(u + i * gap, v), (u + i * gap + lean, v + long)], wide, colour, lift=h, **k) for i in range(n)]; return s
    def light(s, a, b, wide=.0026): line(s.name, [a, b], wide * 2.4, BLACK, lift=.0004); line(s.name, [a, b], wide, RED, 'glow', lift=.0009, ends=.4); return s
    def rivets(s, *pts, h=0.): [done(turned([(0, .0021), (.7, .0021), (1, .0014)], s.spot(u, v, h - .001), s.spot(u, v, h + .0011), 8), tag('rivet', s.both), s.bone, STEEL, 'dark', None, both=s.both, weights=s.weights) for u, v in pts]; return s
def hull(name, bone, box, planes, colour=PLATE, both=False, twin=True, kind='paint', bevel=.0013, weights=None, inlays=()):
    """A solid cut out of a box (x0, x1, y0, y1, z0, z1) by planes: (point, way out). twin: every plane also on her other side. inlays: (way, how far in, height, colour) raises a panel on the flat that looks that way."""
    x0, x1, y0, y1, z0, z1 = box; b = bmesh.new(); bmesh.ops.create_cube(b, size=1); [setattr(q, 'co', V((lerp(x0, x1, q.co.x + .5), lerp(y0, y1, q.co.y + .5), lerp(z0, z1, q.co.z + .5)))) for q in b.verts]
    for p, n in [q for p, n in planes for q in (((p, n), ((-p[0], p[1], p[2]), (-n[0], n[1], n[2]))) if twin and n[0] else ((p, n),))]:
        bmesh.ops.bisect_plane(b, geom=b.verts[:] + b.edges[:] + b.faces[:], dist=1e-6, plane_co=p, plane_no=V(n).normalized(), clear_outer=True); bmesh.ops.holes_fill(b, edges=[x for x in b.edges if len(x.link_faces) == 1], sides=0)
    bmesh.ops.remove_doubles(b, verts=b.verts, dist=1e-5); bmesh.ops.recalc_face_normals(b, faces=b.faces); more = []
    for way, inset, h, c in inlays:
        w = V(way).normalized(); f = max(b.faces, key=lambda f: max(f.normal.dot(w), 0) ** 6 * f.calc_area()); m = f.calc_center_median(); P = [q.co.copy() for q in f.verts]; k = len(P); I = []
        for i in range(k):      # every side moved inward by the same distance
            a, q, d = P[i - 1], P[i], P[(i + 1) % k]; e1, e2 = (q - a).normalized(), (d - q).normalized(); n1, n2 = f.normal.cross(e1), f.normal.cross(e2); t = (n1 + n2); I.append(q + t * inset / max(1 + n1.dot(n2), .25))
        more.append(([[p - f.normal * .002 for p in I], [p + f.normal * h for p in I]], c))
    me = bpy.data.meshes.new(name); b.to_mesh(me); b.free(); o = bpy.data.objects.new(name, me); bpy.context.scene.collection.objects.link(o); o = done(o, 'x_' + name + ('_l' if both else ''), bone, colour, kind, bevel, 2, angle=9, both=both, weights=weights)
    for R_, c in more: done(loft(R_), tag('inlay', both), bone, c, 'dark' if c in (BLACK, EDGE) else 'paint', .0007, 1, both=both, weights=weights)
    return o
def lace(a, b, out, bone, both=True, wide=.0036, weights=None): return beam(a, b, wide, .0018, 'lace', bone, CORD, kind='cloth' if False else 'mark', face=out, both=both, weights=weights)      # one flat silk cord
def on(limb, rows, cols=None):      # a grid laid over a limb: rows of (along, [(angle, lift), ...])
    return [[limb.at(t + (p[2] if len(p) > 2 else 0), p[0], p[1]) for p in r] for t, r in rows]
def local(T, G): return [[T(np.array(p, float)) for p in r] for r in G]

THIGH = Limb([(0, (.092, -.004, .925), .058, .064, .072), (.15, (.095, -.004, .865), .062, .068, .078), (.45, (.096, -.002, .750), .053, .062, .062), (.8, (.094, .002, .610), .038, .044, .044), (1, (.0925, .006, .530), .034, .037, .038)])
SHIN = Limb([(0, (.0925, .008, .520), .032, .036, .036), (.22, (.096, .014, .430), .038, .036, .056), (.5, (.0985, .018, .320), .031, .031, .043), (.8, (.100, .024, .190), .021, .023, .025), (1, (.100, .026, .110), .018, .021, .021)])
TORSO = Limb([(0, (0, -.002, .965), .080, .056, .060), (.18, (0, .000, 1.045), .060, .050, .052), (.38, (0, .006, 1.130), .078, .064, .064), (.56, (0, .008, 1.205), .102, .084, .076), (.75, (0, .014, 1.285), .118, .074, .082), (.9, (0, .018, 1.340), .094, .046, .062), (1, (0, .020, 1.375), .044, .038, .044)], power=2.2)

def legs():
    """Thin battle plates that slide out over her own legs. Nothing here changes their outline by more than a centimetre."""
    m = .0925; side = lambda x, q, z, pitch=0, turn=90: yaw((x, Y(q), z), turn, pitch)
    # thigh: a plate over the front above the seam, one on the outside, one behind
    c = Carve('cuisse', 'thigh_l', yaw((.106, Y(.0770), .790), 4, -1), [(-.050, -.058), (-.026, -.074), (.010, -.074), (.050, -.050), (.056, .010), (.040, .050), (-.036, .036), (-.054, .010)], [(.0065, 0, 0, 0, 0), (.0065, .30, 0, -.038, 0), (.0065, -.35, 0, .040, 0)], depth=.008, trim=0); c.layer([(-.034, -.046), (-.018, -.056), (.006, -.056), (.034, -.038), (.038, .008), (.026, .030), (-.024, .020), (-.036, .002)], .0035); c.slots(.010, -.024, 3, .0075, .022, .0, .0032, h=.0040); c.rivets((-.042, -.040), (.044, -.038), (-.044, .012), (.044, .030)); c.groove([(-.020, .006), (-.020, -.030), (-.008, -.042)], lift=.0040)
    c = Carve('cuisse_low', 'thigh_l', yaw((.104, Y(.0700), .652), 3, -7), [(-.040, .036), (-.034, .0), (-.018, .010), (-.018, .022), (.014, .022), (.014, .010), (.032, .002), (.048, .046), (.006, .032)], [(.0055, 0, 0, 0, 0)], SECOND, depth=.008, trim=0); c.rivets((-.030, .018), (.032, .024))
    c = Carve('cuisse_side', 'thigh_l', side(.1735, .034, .785, 2, 84), [(-.030, -.042), (.010, -.042), (.030, -.022), (.030, .056), (.012, .068), (-.026, .060)], [(.0060, 0, 0, 0, 0), (.0060, .3, 0, -.020, 0), (.0060, -.3, 0, .020, 0)], depth=.010, trim=.80); c.slots(-.012, .022, 3, .0085, .020, .003, .0036); c.rivets((-.020, -.032), (.018, -.024))
    c = Carve('cuisse_side_low', 'thigh_l', side(.1640, .024, .665, -12, 84), [(-.030, .044), (-.034, .0), (-.010, -.036), (.012, -.030), (.024, .014), (.0, .044)], [(.0060, 0, 0, 0, 0)], SECOND, depth=.012, trim=.76); c.light((-.004, -.014), (-.004, .020), .003)
    c = Carve('cuisse_back', 'thigh_l', yaw((.104, Y(-.1035), .775), 180), [(-.026, .020), (-.030, -.018), (-.012, -.034), (.012, -.034), (.030, -.018), (.026, .020)], [(.0060, 0, 0, 0, 0), (.0060, .4, 0, -.016, 0), (.0060, -.4, 0, .016, 0)], SECOND, depth=.006, trim=.74)
    c = Carve('hip_plate', 'thigh_l', side(.1645, -.006, .884, 8), [(-.044, -.010), (-.030, -.034), (.034, -.030), (.046, -.004), (.030, .032), (-.024, .034)], [(.0075, 0, 0, 0, 0), (.0075, 0, .4, 0, -.018), (.0075, 0, -.4, 0, .014)], depth=.012, trim=.80); c.slots(-.004, -.010, 2, .010, .022, .0, .0044); c.rivets((-.028, -.006), (.030, .002))
    # knee: a pointed cop over her own kneecap, caps on the drums, red sinews stretched behind the joint
    c = Carve('poleyn', 'calf_l', yaw((m, Y(.0450), .518), 0), mirror([(0, -.070), (.016, -.050), (.032, -.010), (.027, .030), (.011, .056), (0, .050)]), [(.016, .70, 0, -.003, 0), (.016, -.70, 0, .003, 0), (.016, 0, -.45, 0, .010), (.016, 0, .42, 0, .0)], depth=.026, trim=0); c.groove([(-.020, .004), (0, -.016), (.020, .004)]); c.groove([(-.014, .028), (0, .014), (.014, .028)])
    c = Carve('knee_cap', 'thigh_l', side(m + .053, -.040, .515, 0), [(-.012, -.026), (.012, -.026), (.026, -.010), (.026, .010), (.012, .026), (-.012, .026), (-.026, .010), (-.026, -.010)], [(.0050, 0, 0, 0, 0)], depth=.004, trim=.72); c.rivets((0, 0))
    w = lambda p: {'thigh_l': step(.480, .550, p[:, 2]), 'calf_l': 1 - step(.480, .550, p[:, 2])}; b = Y(-.040)
    for x in (-.0125, 0, .0125): muscle([(m + x, b + .024, .600), (m + x, b + .044, .550), (m + x, b + .046, .500), (m + x, b + .030, .440)], .0085, 'sinew', None, BLOOD, flat=.8, face=(0, 1, 0), weights=w, fibres=6)
    # shin: a cutting edge down the front in two lengths, set over the seams; a jet behind each calf
    c = Carve('greave', 'calf_l', yaw((.096, Y(.0125), .372), 0, -4), mirror([(0, -.062), (.022, -.050), (.033, .010), (.030, .040), (.014, .034), (0, .046)]), [(.0135, .42, 0, -.002, 0), (.0135, -.42, 0, .002, 0), (.0135, 0, -.30, 0, .030)], depth=.012, trim=0); c.groove([(-.024, .012), (0, -.004), (.024, .012)]); c.rivets((-.022, .026), (.022, .026)); c.slots(-.004, -.034, 1, 1, .014, 0, .0028)
    c = Carve('greave_low', 'calf_l', yaw((.095, Y(-.0060), .254), 0, -1), mirror([(0, -.044), (.018, -.036), (.026, .034), (0, .020)]), [(.0105, .40, 0, -.002, 0), (.0105, -.40, 0, .002, 0)], SECOND, depth=.012, trim=0); c.groove([(-.016, -.012), (0, -.024), (.016, -.012)])
    for g, n in ((1, 'out'), (-1, 'in')):
        c = Carve(f'calf_{n}', 'calf_l', side(m + .003 + g * (.0590 if g > 0 else .0600), -.070, .392, -6, g * 90), [(-g * .024, .040), (-g * .034, .004), (-g * .016, -.052), (g * .012, -.052), (g * .032, -.010), (g * .020, .036)][::g], [(.0055, 0, 0, 0, 0)], PLATE if g > 0 else SECOND, depth=.012, trim=.78)
        if g > 0: c.light((.0, -.026), (.0, .018), .003)
    done(turned([(0, .012), (.5, .015), (1, .0165), (1, .0130), (.45, .010), (.45, .001)], (.096, Y(-.080), .336), (.096, Y(-.106), .296), 20), 'x_jet_l', 'calf_l', STEEL, 'dark', .0006); done(turned([(0, .009), (1, .009)], (.096, Y(-.090), .3205), (.096, Y(-.0925), .3165), 16), 'x_jet_glow_l', 'calf_l', RED, 'glow', None)
    # foot: her own wheels and heel stay; only thin lames over the instep and heel
    c = Carve('instep_plate', 'foot_l', yaw((.102, Y(.0265), .1115), 0, 36), mirror([(0, -.024), (.024, -.018), (.022, .012), (.014, .022), (0, .018)]), [(.0070, .3, 0, -.006, 0), (.0070, -.3, 0, .006, 0)], depth=.010, trim=0); c.groove([(-.015, -.004), (0, -.012), (.015, -.004)])
    c = Carve('heel_guard', 'foot_l', yaw((.102, Y(-.1130), .103), 180, 12), mirror([(0, -.022), (.018, -.016), (.022, .008), (.012, .024), (0, .020)]), [(.0120, .4, 0, -.004, 0), (.0120, -.4, 0, .004, 0)], SECOND, depth=.012, trim=0)
    for g in (-1, 1): done(turned([(0, .017), (.6, .017), (1, .013)], (.102 + g * .044, .025, .115), (.102 + g * .049, .025, .115), 6), 'x_ankle' + ('o' if g > 0 else 'i') + '_l', 'foot_l', STEEL, 'dark', .0006)
def hips():
    c = Carve('belt_plate', 'pelvis', yaw((.088, -.044, .996), 46, 24), [(-.036, .010), (-.026, -.022), (.020, -.020), (.034, .006), (.026, .024), (-.024, .026)], [(.0060, 0, 0, 0, 0)], depth=.012, trim=.80); c.rivets((-.022, .0), (.022, .004))
    # two slim blades behind, for balance in the air
    blade([(.086, .082, .985), (.116, .124, .915), (.128, .164, .820), (.130, .206, .715)], [(0, .020), (.25, .048), (.65, .034), (1, .002)], [(0, .006), (.3, .010), (1, .002)], (1, .5, .2), 'x_tail_l', 'pelvis', PLATE, back=.36, n=7, width=.0010); blade([(.050, .088, .985), (.066, .128, .920), (.074, .165, .835), (.070, .205, .745)], [(0, .018), (.25, .040), (.65, .028), (1, .002)], [(0, .006), (.3, .009), (1, .002)], (1, .7, .2), 'x_tail_low_l', 'pelvis', SECOND, back=.36, n=7, width=.0010)
def half(a, b, k=.5): return lambda p: {a: np.full(len(p), 1 - k), b: np.full(len(p), k)}
def torso():
    W = lambda p: {'pelvis': 1 - step(.975, 1.030, p[:, 2]), 'spine_01': step(.975, 1.030, p[:, 2]) * (1 - step(1.06, 1.11, p[:, 2])), 'spine_02': step(1.06, 1.11, p[:, 2]) * (1 - step(1.13, 1.18, p[:, 2])), 'spine_03': step(1.13, 1.18, p[:, 2])}
    TORSO.core('x_torso', None, .32, 1.0, both=False, weights=W, off=-.010); X = lambda z, a, o=0.: tuple(TORSO.at((z - .965) / .41 if False else np.interp(z, [.965, 1.045, 1.130, 1.205, 1.285, 1.340, 1.375], TORSO.t), a, o)); D = lambda z, a: np.array(X(z, a, .1)) - np.array(X(z, a))
    for k, (z, w0, w1) in enumerate(((1.146, .034, .044), (1.110, .027, .035), (1.076, .023, .029), (1.044, .020, .024))):      # abdomen: a stack of small plates that slide over each other
        y = X(z, 0)[1]; c = Carve(f'abs{k}', None, yaw((0, y, z), 0, 6), mirror([(0, -.026), (w0 * .6, -.020), (w0, -.006), (w1, .012), (w1 * .6, .017), (0, .012)]), [(.010, .5, 0, -.004, 0), (.010, -.5, 0, .004, 0), (.010, 0, -.35, 0, .0)], (SECOND, SECOND, SECOND, SECOND)[k], both=False, weights=lambda p, z=z: {a: np.full(len(p), b[0]) for a, b in W(np.array([[0, 0, z]])).items()}, depth=.016, trim=0); c.groove([(-w0 * .55, -.012), (0, -.018), (w0 * .55, -.012)])
        a = 40 + k * 1.5; Carve(f'flank{k}', None, yaw(X(z + .004, a, .002), a, 4), [(-.014, -.014), (.012, -.008), (.026, .004), (.022, .013), (-.010, .008), (-.018, -.002)], [(.007, 0, -.4, 0, 0), (.007, -.35, 0, .004, 0)], EDGE, weights=lambda p, z=z: {a: np.full(len(p), b[0]) for a, b in W(np.array([[0, 0, z]])).items()}, depth=.010, trim=0, under=False, kind='dark')
    for a0, a1, a2, r in ((40, 50, 34, .021), (60, 72, 54, .021), (82, 92, 78, .020), (104, 110, 104, .020)): muscle([X(1.190, a0, -.004), X(1.120, a1, .001), X(1.050, a1, .004), X(.985, a2, .004)], r, 'oblique', None, weights=W, face=D(1.10, a1), fibres=9, full=.42)
    for a0, a1, a2, r in ((112, 126, 146, .036), (138, 146, 160, .030), (90, 104, 126, .026)): muscle([X(1.300, a0, .0), X(1.225, a0 + 4, .004), X(1.130, a1, .004), X(1.030, a2, .006)], r, 'lat', None, weights=W, face=D(1.2, a1), fibres=13, full=.36)
    # breastplate: chest, collarbone and side are separate plates that overlap, with machinery left open between them
    c = Carve('breast', 'spine_03', yaw((.062, -.108, 1.222), 20, 4), [(-.056, .058), (-.060, .0), (-.052, -.044), (-.030, -.060), (.006, -.050), (.046, -.022), (.070, .012), (.066, .046), (.030, .064)], [(.026, 0, -.34, 0, .000), (.026, 0, .62, 0, -.010), (.026, .30, 0, -.034, 0), (.026, -.55, 0, .022, 0), (.026, -.40, .55, .020, -.012)], depth=.050, trim=0)
    c.groove([(-.050, -.022), (-.012, -.030), (.040, -.004), (.062, .020)]); c.groove([(-.030, -.034), (-.030, -.052)]); c.groove([(-.044, .044), (-.044, -.006), (-.034, -.016)]); c.rivets((-.044, -.034), (.052, .002)); c.slots(.026, .020, 3, .0075, .020, .004, .0034)
    for k in range(2):
        for a0, a1 in ((0, 1), (1, 0)): line('x_breast_l', [(-.022 + k * .017 + a0 * .012, .010), (-.022 + k * .017 + a1 * .012, .030)], .0028, BLOOD, 'mark', lift=.0006, both=False)
    c = Carve('collarbone', 'spine_03', yaw((.066, -.074, 1.306), 16, 44), [(-.050, -.030), (-.006, -.042), (.044, -.034), (.062, -.004), (.050, .024), (.0, .036), (-.040, .020)], [(.012, 0, -.32, 0, -.006), (.012, 0, .60, 0, -.018), (.012, .5, 0, -.026, 0), (.012, -.40, 0, .020, 0)], depth=.036, trim=0); c.groove([(-.036, -.014), (.004, -.022), (.048, -.012)]); c.rivets((-.038, .004))
    c = Carve('chest_side', 'spine_03', yaw((.112, -.034, 1.206), 74), [(-.032, .038), (-.040, -.012), (-.022, -.046), (.018, -.050), (.040, -.018), (.036, .030)], [(.014, .5, 0, -.010, 0), (.014, -.5, 0, .010, 0), (.014, 0, .55, 0, -.020)], SECOND, depth=.030, trim=.74); c.slots(-.010, -.010, 3, .008, .020, .0)
    for k in range(4):      # the open breastbone: ribs of dark metal round one line of light
        z = 1.168 + k * .034; Carve(f'sternum{k}', 'spine_03', yaw((0, -.098 - .012 * math.sin(k * 1.05), z), 0), mirror([(0, -.020), (.010, -.012), (.014, .008), (0, .014)]), [(.010, .7, 0, -.004, 0), (.010, -.7, 0, .004, 0), (.010, 0, -.3, 0, 0)], EDGE, both=False, depth=.024, trim=0, under=False, kind='dark')
    done(loft([[(x, y, z) for x, y in ((-w_, -.1135 - e), (w_, -.1135 - e), (w_, -.10), (-w_, -.10))] for z, w_, e in ((1.186, .0012, .000), (1.206, .0030, .010), (1.236, .0030, .010), (1.256, .0012, .000))]), 'x_heart', 'spine_03', RED, 'glow', None, both=False)
    for k in range(3): z = 1.152 - k * .032; a = 84 + k * 2; Carve(f'rib{k}', 'spine_03' if k == 0 else 'spine_02', yaw(X(z, a, .004), a), [(-.044, -.018), (-.004, -.006), (.036, .012), (.046, .026), (.006, .014), (-.040, -.002)], [(.007, 0, -.5, 0, .0), (.007, -.25, 0, .0, 0), (.007, .25, 0, 0, 0)], SECOND if k == 0 else EDGE, depth=.012, trim=0, under=False)
    # back: shoulder blades, a spine of small plates, and the jets that throw her across a field
    c = Carve('scapula', 'spine_03', yaw((.066, .088, 1.252), 158, 0), [(-.054, .054), (-.060, .010), (-.034, -.044), (.004, -.086), (.030, -.074), (.040, -.010), (.040, .060), (.0, .078)], [(.022, 0, -.42, 0, .022), (.022, 0, .34, 0, .0), (.022, -.45, 0, .014, 0), (.022, .50, 0, -.016, 0)], depth=.034, trim=0); c.layer([(-.036, .040), (-.042, .008), (-.020, -.028), (.018, -.044), (.026, -.004), (.026, .046), (.0, .056)], .0045); c.light((.008, -.026), (.008, .026), .003); c.slots(-.028, .010, 3, .008, .020, .004, h=.005); c.groove([(-.014, -.040), (.024, -.056)]); c.rivets((.012, -.072), (.030, .052))
    for k in range(8): z = 1.330 - k * .0355; y = X(z, 180, .0)[1]; h = .015; Shell(f'spine{k}', 'spine_03' if z > 1.15 else 'spine_02' if z > 1.08 else 'spine_01', [[(0, y + .024, z - h * 1.5), (.006, y + .012, z - h)], [(0, y + .022, z), (.015, y + .008, z + .002)], [(0, y + .010, z + h), (.009, y + .004, z + h)]], SECOND if k else PLATE, sym=True, out=(0, 1, 0), trim=0, under=None, bevel=.0008)
    blade([(.060, .112, 1.300), (.074, .140, 1.240), (.086, .156, 1.165), (.096, .170, 1.080)], [(0, .014), (.2, .038), (.75, .034), (1, .010)], [(0, .010), (.3, .020), (.8, .014), (1, .003)], (1, -.6, 0), 'x_wing_l', 'spine_03', PLATE, back=.4, n=7, width=.0012); blade([(.076, .104, 1.280), (.092, .124, 1.225), (.104, .136, 1.160), (.114, .146, 1.100)], [(0, .012), (.3, .034), (.7, .028), (1, .003)], [(0, .008), (.3, .014), (1, .002)], (1, -.5, 0), 'x_wing_low_l', 'spine_03', EDGE, 'dark', back=.4, n=7, width=.0010)
    # gorget: a standing collar, open in front, over a neck of cables
    C = Limb([(0, (0, .016, 1.318), .092, .072, .070), (.5, (0, .020, 1.362), .068, .062, .060), (1, (0, .026, 1.408), .066, .064, .064)]); c = Shell('gorget', 'spine_03', on(C, [(.12, [(22, .004), (58, .008), (100, .010), (142, .010), (172, .008)]), (.48, [(26, .004), (60, .009), (100, .010), (142, .010), (172, .008)]), (.76, [(44, .003), (66, .007), (100, .008), (142, .009), (172, .008), ])]) if False else on(C, [(.12, [(22, .004), (58, .008), (100, .010), (142, .010), (172, .008)]), (.48, [(28, .004), (60, .009), (100, .010), (142, .010), (172, .008)]), (.82, [(46, .003), (68, .007), (102, .008), (142, .009), (172, .008)])]), SECOND, trim=.16, out=(1, 0, 0))
    N = lambda p: {'spine_03': 1 - step(1.345, 1.375, p[:, 2]), 'neck_01': step(1.345, 1.375, p[:, 2]) * (1 - step(1.405, 1.440, p[:, 2])), 'Head': step(1.405, 1.440, p[:, 2])}
    for x0, y0, x1, y1, r in ((.012, -.034, .026, -.050, .0085), (.028, -.024, .044, -.030, .0095), (.038, -.002, .062, .008, .0105), (.036, .024, .060, .040, .0105), (.018, .042, .034, .062, .0105)): muscle([(x0 * 1.1, y0 - .008, 1.448), (x0, y0, 1.410), (lerp(x0, x1, .5), lerp(y0, y1, .5) + .006, 1.370), (x1, y1, 1.325)], r, 'neck', None, flat=.9, weights=N, face=(x0, y0, 0), fibres=6)
def arms():
    form.UPPER.core('x_upper_l', 'upperarm_l', .0, 1., off=-.010); form.FORE.core('x_fore_l', 'lowerarm_l', 0, 1., off=-.009); u, f = (lambda x, y, z: tuple(U(np.array((x, y, z)))) ), (lambda x, y, z: tuple(F(np.array((x, y, z)))))
    way = lambda T, x, y: T(np.array((x, y, 0.))) - T(np.zeros(3))
    for P, r, d in ((((-.004, -.020, .036), (.018, -.030, -.020), (.010, -.026, -.090)), .024, (.4, -1)), (((.004, .0, .046), (.036, .0, -.020), (.018, .0, -.100)), .026, (1, 0)), (((-.004, .022, .036), (.018, .032, -.020), (.012, .026, -.090)), .024, (.4, 1)), (((-.012, -.020, -.030), (-.004, -.028, -.110), (-.004, -.014, -.200)), .023, (-.2, -1)), (((-.012, .022, -.030), (-.002, .032, -.105), (.004, .018, -.200)), .025, (0, 1)), (((-.026, -.002, -.030), (-.026, .002, -.110), (-.016, .0, -.196)), .019, (-1, 0))): muscle([u(*p) for p in P], r, 'arm', 'upperarm_l', face=way(U, *d), fibres=9, full=.45)
    for P, r, d, c in ((((.016, -.012, .010), (.024, -.018, -.055), (.008, -.012, -.185)), .018, (.6, -1), MUSCLE), (((.018, .012, .010), (.024, .018, -.055), (.008, .012, -.185)), .018, (.6, 1), MUSCLE), (((-.010, -.018, .006), (-.020, -.022, -.055), (-.008, -.012, -.185)), .0125, (-.6, -1), BLOOD), (((-.018, .0, .006), (-.028, .0, -.055), (-.012, .0, -.185)), .0125, (-1, 0), BLOOD), (((-.010, .018, .006), (-.020, .022, -.055), (-.008, .012, -.185)), .0125, (-.6, 1), BLOOD)): muscle([f(*p) for p in P], r, 'fore', 'lowerarm_l', c, face=way(F, *d), fibres=8, full=.32)
    for g in (-1, 1): done(turned([(0, .017), (.3, .019), (.75, .019), (1, .013)], _b + (0, g * .020, 0), _b + (0, g * .034, 0), 20), 'x_elbow' + ('b' if g > 0 else 'f') + '_l', 'lowerarm_l', SINEW, 'dark', .0006)
    # pauldrons: an eave that runs out to a point, a cap under it and two sliding lames. Close to the arm, so the V is hers and not the armour's
    A = lambda p, n=(1, 0, 0), up=(0, 0, 1): limb_at(U, p, n, up); B = lambda p, n=(1, 0, 0), up=(0, 0, 1): limb_at(F, p, n, up)
    c = Carve('pauldron', 'upperarm_l', A((0, 0, -.010)), [(-.046, .044), (-.054, .010), (-.040, -.034), (.0, -.054), (.040, -.034), (.054, .010), (.046, .044)], [(.058, .60, 0, -.010, 0), (.058, -.60, 0, .012, 0), (.058, 0, -.40, 0, .012), (.058, 0, .30, 0, -.006)], SECOND, depth=-.010, trim=0)
    c = Carve('eave', 'upperarm_l', A((.004, 0, .044), (.42, 0, 1), (1, 0, 0)), [(.040, -.040), (.054, -.004), (.040, .032), (-.044, .032), (-.054, -.004), (-.040, -.040)][::-1], [(.034, .42, 0, -.008, 0), (.034, -.42, 0, .008, 0), (.034, 0, -.30, 0, .010), (.034, 0, .34, 0, -.006)], depth=.006, trim=0); c.groove([(-.034, .004), (.0, .020), (.034, .004)]); c.rivets((-.036, -.018), (.036, -.018))
    # shoulders: three V's stacked down the arm. Each is a front and a back plate that meet at a low point on the outside of the arm and rise away from it; each V laps the next
    tall, lean, front = .043, .24, math.radians(-14)      # front: how far the points are turned toward her front
    for k in range(3):
        for g in (-1, 1):
            rise = 1.20 if g < 0 else .84; a = front + math.radians(g * 20); o = np.array((math.cos(a), math.sin(a), 0)); n_, v_ = o * math.cos(lean) + np.array((0, 0, math.sin(lean))), -o * math.sin(lean) + np.array((0, 0, math.cos(lean))); L = (.074 if g > 0 else .060) * (1 - .06 * k); e = L - tall * rise / (1 + rise * rise)
            P_ = [(.0012, -tall / 2), (L - .005, (L - .005) * rise - tall / 2), (L, L * rise - tall / 2 + .006), (e, e * rise + tall / 2), (.0012, tall / 2)]; q = lambda x, z: (g * x, x * rise + z)      # along the arm of the V, and across it
            c = Carve(f'vee{k}' + 'fb'[g > 0], 'upperarm_l', limb_at(U, ((.0705 + k * .0015) * math.cos(front), (.0705 + k * .0015) * math.sin(front), .000 - k * .0445), n_, v_), [(g * x, z) for x, z in P_][::g], [(.0125, 0, 0, 0, 0), (.0125, -g * rise * .9, .9, 0, -tall / 2 + .0045), (.0125, g * rise * .9, -.9, 0, tall / 2 - .0035), (.0125, -g * .8, 0, g * (L - .008), 0)], depth=.004, trim=0)
            c.groove([q(.006, .009), q(e - .006, .009)]); c.groove([q(.014, -.009), q(L * .52, -.009), q(L * .60, -.003), q(L - .012, -.003)], .0009); c.groove([q(L * .30, .009), q(L * .30, -.009)], .0009)
            done(turned([(0, .0030), (.7, .0030), (1, .0020)], c.spot(*q(.0085, .0), -.001), c.spot(*q(.0085, .0), .0018), 10), tag('dot', True), 'upperarm_l', CORD, 'mark', None)
            if k != 1: [c.groove([q(L * .72 + d, .0020), q(L * .72 + d, .0075)], .0026) for d in (0, .006)]
            c.rivets(q(L * .42, -.0135))
    q = lambda x, z: U(np.array((x * math.cos(front), x * math.sin(front), z))); beam(q(.058, .022), q(.062, -.116), .016, .012, 'rail', 'upperarm_l', EDGE, face=way(U, math.cos(front), math.sin(front)))      # the dark rail behind the points, along which the V's can slide apart
    for z in (.020, -.040): cable([U(np.array((.030, -.052, z))), U(np.array((.052, -.026, z + .004))), U(np.array((.056, .010, z + .010))), U(np.array((.034, .050, z + .018)))], .0042, tag('hoop', True), 'upperarm_l', SINEW, 'dark', n=16, m=8)
    c = Carve('rerebrace', 'upperarm_l', A((.0, -.004, -.150), (1, -.25, 0)), [(-.020, .030), (-.026, .0), (-.012, -.030), (.012, -.030), (.026, .0), (.020, .030)], [(.038, .6, 0, -.006, 0), (.038, -.6, 0, .006, 0)], SECOND, depth=-.018, trim=0)
    # couter over the elbow, and a vambrace in two layers
    c = Carve('couter', 'lowerarm_l', B((0, .004, -.002), (1, .30, 0)), [(-.022, .022), (-.030, -.004), (-.010, -.034), (.012, -.034), (.030, -.004), (.024, .026), (.0, .040)], [(.046, .6, 0, -.005, 0), (.046, -.6, 0, .005, 0), (.046, 0, -.5, 0, .004), (.046, 0, .4, 0, -.006)], depth=-.016, trim=0); c.layer([(-.012, .010), (-.016, -.004), (.0, -.020), (.016, -.004), (.012, .012), (.0, .020)], .004, SECOND)
    c = Carve('vambrace', 'lowerarm_l', B((0, 0, -.110)), [(-.020, -.082), (.0, -.090), (.020, -.082), (.030, -.030), (.043, .036), (.030, .066), (-.028, .066), (-.041, .036), (-.030, -.030)], [(.046, .72, 0, -.006, 0), (.046, -.72, 0, .006, 0), (.046, 0, .14, 0, .010)], depth=-.004, trim=0); c.layer([(-.012, -.034), (.012, -.034), (.026, .006), (.032, .038), (.020, .054), (-.020, .054), (-.031, .038), (-.024, .006)], .0046); c.slots(.010, .010, 3, .0075, .020, .003, .0032, h=.0052); c.groove([(-.020, .020), (-.016, -.018), (.0, -.024)]); c.groove([(-.018, -.052), (.0, -.060), (.018, -.052)]); c.rivets((-.012, -.070), (.012, -.070))
    c = Carve('vambrace_front', 'lowerarm_l', B((0, 0, -.100), (.12, -1, 0)), [(-.020, .040), (-.024, .0), (-.012, -.062), (.008, -.066), (.018, -.010), (.016, .040)], [(.040, .55, 0, -.004, 0), (.040, -.55, 0, .004, 0), (.040, 0, .13, 0, 0)], SECOND, depth=-.018, trim=.72)
    blade([f(.050, .006, -.150), f(.062, .010, -.100), f(.072, .016, -.040), f(.080, .028, .022)], [(0, .006), (.3, .020), (.75, .022), (1, .004)], [(0, .004), (.5, .008), (1, .003)], way(F, 0, 1), 'x_catcher_l', 'lowerarm_l', SECOND, n=4, width=.0010, back=.4)
    H = json.load(open(HERE_ + '/fingers.json')); g = lambda n: np.array(H[n]); c = _c; w = unit(g('middle_01') - c); side = unit(g('index_01') - g('pinky_01')); up = unit(np.cross(w, side)); up = up if up[0] > 0 else -up; mid = (g('index_01') + g('pinky_01')) / 2; L_ = np.linalg.norm(mid - c)
    pt = lambda x, y, z: tuple(c + side * -y + up * x + w * -z); done(loft([[np.array(pt(x * k, y * k, z)) for x, y in ((.011, -.020), (.011, .020), (.004, .028), (-.010, .024), (-.012, -.022), (.002, -.028))] for z, k in ((.004, .72), (-.022, .95), (-L_ * .8, 1.14), (-L_ - .003, 1.08))]), 'x_palm_l', 'hand_l', MUSCLE, 'rubber', .002)
    Shell('handplate', 'hand_l', [[pt(.008, -.030, -L_ + .004), pt(.017, -.012, -L_ - .006), pt(.017, .012, -L_ - .006), pt(.008, .030, -L_ + .004)], [pt(.008, -.030, -L_ * .6), pt(.020, -.012, -L_ * .6), pt(.020, .012, -L_ * .6), pt(.008, .030, -L_ * .6)], [pt(.008, -.018, -.004), pt(.016, -.008, .002), pt(.016, .008, .002), pt(.008, .018, -.004)]], out=up, trim=0, thick=.0035, lip=.0025, bevel=.0009)
    for n, r in (('thumb', .0092), ('index', .0080), ('middle', .0084), ('ring', .0080), ('pinky', .0072)):
        q = [g(f'{n}_0{i}') for i in (1, 2, 3)] + [g(f'{n}_04_leaf')]
        for i in range(3):
            p0, p1 = q[i], q[i + 1]; d = unit(p1 - p0); o = up if n != 'thumb' else unit(up - side * .3); o = unit(o - (o @ d) * d); x = np.cross(d, o); k = r * (1 - i * .08); b = f'{n}_0{i + 1}_l'; e = d * .007 if i == 2 else 0; done(turned([(0, k * .8), (.12, k), (.85, k * .9), (1, k * .62)], p0, p1 + e, 10), tag('finger', True), b, MUSCLE, 'rubber', None)
            row = lambda p, s: [p - x * k * .86 * s + o * k * .25, p - x * k * .45 * s + o * k * 1.10 * s, p + x * k * .45 * s + o * k * 1.10 * s, p + x * k * .86 * s + o * k * .25]; Shell(f'{n}{i}', b, [row(p1 - d * .002 + e * 1.2, .82 if i < 2 else .45), row(p0 + d * .003, 1.08)], PLATE if i % 2 == 0 else SECOND, thick=.0022, under=None, trim=0, bevel=.0005, out=o)
def head():
    first = len(PARTS); D3 = lambda z: 0
    form.HEAD.core('x_skull', 'Head', 0, .80, n=12, m=24, colour=BLACK, kind='dark', both=False, off=-.020)
    G_ = SECOND; H = 'Head'; side = lambda x, y, z, pitch=9, turn=90: yaw((x, y, z), turn, pitch)
    # crown: her white hood, cut from flat planes. Everything else is bolted over or hung under it
    hull('crown', H, (-.09, .09, -.082, .17, 1.500, 1.66), [((0, -.074, 1.598), (0, -.62, 1)), ((0, .010, 1.622), (0, -.06, 1)), ((0, .096, 1.598), (0, .50, 1)), ((0, .158, 1.550), (0, 1, .30)), ((0, .150, 1.524), (0, .8, -1)), ((.076, 0, 1.530), (1, 0, .16)), ((.062, 0, 1.584), (1, 0, .85)), ((.032, 0, 1.612), (.5, 0, 1)), ((.054, .118, 1.540), (.85, 1, .25)), ((0, .0, 1.522), (0, -.05, -1))])
    hull('rim', H, (-.08, .08, -.070, .150, 1.500, 1.526), [((.071, 0, 1.51), (1, 0, 0)), ((.050, .112, 1.51), (.85, 1, 0)), ((0, .138, 1.51), (0, 1, 0)), ((0, .10, 1.504), (0, .4, -1))], EDGE, kind='dark')
    # visor: one heavy slab over the brow, hinged at the temples, with a dark gap behind it
    hull('visor', H, (-.09, .09, -.175, -.040, 1.496, 1.64), [((.069, -.10, 1.53), (1, -.20, .12)), ((.047, -.140, 1.53), (.9, -1, .12)), ((0, -.134, 1.566), (0, -1, .66)), ((0, -.155, 1.530), (0, -1, -.34)), ((0, -.088, 1.616), (0, -.40, 1)), ((.046, 0, 1.598), (.8, 0, 1)), ((0, -.088, 1.570), (0, 1, .30)), ((0, -.076, 1.512), (0, 1, -.9)), ((0, -.140, 1.507), (0, -.10, -1))], bevel=.0022)
    c = Carve('visor_top', H, yaw((0, -.134, 1.567), 0, 33), mirror([(0, -.020), (.022, -.020), (.034, -.006), (.030, .034), (.012, .046), (0, .046)]), [(.0042, 0, 0, 0, 0)], both=False, depth=.004, trim=0, under=False); [c.groove([(g * .013, -.019), (g * .013, .012), (g * .025, .028)]) for g in (-1, 1)]; c.rivets((-.028, -.004), (.028, -.004))
    c = Carve('visor_ridge', H, yaw((0, -.134, 1.567), 0, 33), mirror([(0, -.026), (.0055, -.019), (.0075, .044), (0, .047)]), [(.0085, .3, 0, -.004, 0), (.0085, -.3, 0, .004, 0)], G_, both=False, depth=.002, trim=0, under=False)
    c = Carve('visor_low', H, yaw((0, -.1545, 1.530), 0, -18.8), mirror([(0, -.010), (.012, -.018), (.034, -.018), (.040, -.004), (.032, .008), (0, .008)]), [(.0036, 0, 0, 0, 0)], G_, both=False, depth=.004, trim=0, under=False); [line('x_visor_low', [(g * .017, -.009), (g * .031, -.009)], .0062, BLACK, lift=.0004) for g in (-1, 1)]; [line('x_visor_low', [(g * .018, -.009), (g * .022, -.009)], .0026, RED, 'glow', lift=.0009) for g in (1,)]
    c = Carve('visor_side', H, side(.0705, -.104, 1.548, 7, 79), [(-.026, -.026), (.008, -.030), (.018, -.010), (.010, .014), (-.006, .028), (-.024, .012)], [(.0040, 0, 0, 0, 0)], depth=.005, trim=0, under=False); c.groove([(-.018, -.016), (.004, -.018), (.010, -.006)]); c.rivets((-.016, .006), (-.004, .016)); c.slots(-.012, -.008, 3, .0062, .012, .003, .0026)
    # the crown in layers: a long temple plate, slimmer plates above it, clasps over the seams
    c = Carve('temple', H, side(.0765, .030, 1.545), [(-.088, .014), (-.080, -.012), (-.044, -.020), (.030, -.020), (.080, -.012), (.108, .000), (.104, .016), (.060, .016), (.050, .024), (-.060, .024)], [(.0058, 0, 0, 0, 0), (.0058, 0, .35, 0, -.010)], depth=.006, trim=0); c.groove([(-.040, -.019), (-.034, .004), (-.050, .023)]); c.groove([(.056, .015), (.066, .002), (.062, -.014)]); c.slots(.074, -.004, 3, .0072, .012, .003, .003); c.rivets((-.072, .000), (-.056, -.010), (.046, .016), (.098, .008))
    for q in ([(.016, -.013), (.016, .003), (.026, .003), (.026, -.013), (.016, -.013)], [(.033, -.001), (.038, .003), (.038, -.013)]): line('x_temple_l', q, .0026, BLACK, 'mark', lift=.0006, both=False)
    c = Carve('crown_side', H, side(.0615, .024, 1.585, 40.4), [(-.086, .008), (-.074, -.014), (-.020, -.018), (-.010, -.010), (.050, -.010), (.066, -.002), (.062, .014), (.010, .018), (.0, .012), (-.060, .014)], [(.0050, 0, 0, 0, 0)], G_, depth=.006, trim=0); c.groove([(-.066, -.003), (-.014, -.006), (.0, .003), (.054, .003)]); c.rivets((-.074, .002), (.056, .008))
    c = Carve('crown_top', H, side(.030, .006, 1.6135, 63.4), [(-.066, -.010), (-.050, -.016), (.018, -.016), (.034, -.006), (.062, -.004), (.060, .012), (-.058, .012)], [(.0056, 0, 0, 0, 0)], depth=.006, trim=0); c.groove([(-.050, .0), (.014, .0), (.030, .008)]); c.slots(.036, .0, 3, .0062, .008, .002, .0024)
    for k, (y, z, p, l, col) in enumerate(((-.048, 1.6165, 78, .034, G_), (-.010, 1.6215, 86, .036, PLATE), (.030, 1.6195, 92, .036, G_), (.070, 1.6085, 112, .036, PLATE), (.108, 1.5885, 117, .032, G_))):      # a comb of short plates down the middle, each lapping the next
        c = Carve(f'comb{k}', H, yaw((0, y, z), 0, p), mirror([(0, -l * .62), (.008, -l * .5), (.012, l * .3), (.009, l * .62), (0, l * .62)]), [(.010, .55, 0, -.003, 0), (.010, -.55, 0, .003, 0), (.010, 0, -.14, 0, 0)], col, both=False, depth=.012, trim=0); c.rivets((0, l * .22))
    for y, z, x, p in ((-.040, 1.5655, .0735, 24), (.012, 1.5655, .0735, 24), (.062, 1.5655, .0735, 24), (-.030, 1.523, .077, 0), (.020, 1.523, .077, 0), (.086, 1.523, .076, 0)):
        c = Carve(tag('clasp', False)[2:], H, side(x, y, z, p), [(-.0052, -.008), (.0052, -.008), (.0052, .005), (.003, .009), (-.003, .009), (-.0052, .005)], [(.0076, 0, 0, 0, 0), (.0076, 0, -.6, 0, .002)], EDGE, depth=.008, trim=0, under=False, kind='dark'); c.groove([(-.003, -.003), (.003, -.003)], .0014)
    c = Carve('tail', H, yaw((0, .1535, 1.548), 180, 16), mirror([(0, -.020), (.030, -.016), (.042, .002), (.030, .020), (0, .024)]), [(.0052, 0, 0, 0, 0)], G_, both=False, depth=.008, trim=.74); [line('x_tail', [(g * .010, -.002), (g * .022, -.002)], .0046, BLACK, lift=.0004) for g in (-1, 1)]
    # ear: a turbine in an open yoke
    e0 = np.array((.066, .034, 1.486)); done(turned([(0, .024), (.12, .029), (.30, .029), (.34, .0325), (.84, .0325), (.96, .030), (1, .027), (.98, .0245), (.52, .0225), (.50, .012), (.80, .011), (.86, .009), (.86, .001)], e0, e0 + (.032, 0, 0), 32), 'x_ear_l', H, STEEL, 'dark', .0007)
    done(turned([(0, .0335), (1, .0335)], e0 + (.013, 0, 0), e0 + (.018, 0, 0), 32), 'x_ear_band_l', H, EDGE, 'dark', None); done(turned([(0, .0042), (1, .0034)], e0 + (.026, 0, 0), e0 + (.0305, 0, 0), 6), 'x_ear_hub_l', H, RED, 'glow', None)
    for k in range(6): a = k * math.pi / 3 + .26; v = np.array((0, math.cos(a), math.sin(a))); beam(e0 + v * .011 + (.0185, 0, 0), e0 + v * .024 + (.0215, 0, 0), .0044, .005, 'ear_spoke', H, EDGE, face=(1, 0, 0))
    c = Carve('yoke', H, side(.078, .0, 1.490, 0), [(-.030, .014), (-.036, -.008), (-.016, -.036), (.018, -.056), (.040, -.052), (.038, -.040), (.018, -.036), (.0, -.018), (-.004, .006), (.004, .024), (-.010, .026)], [(.0072, 0, 0, 0, 0), (.0072, .4, 0, -.020, 0)], depth=.014, trim=0); c.groove([(-.022, .010), (-.024, -.006), (-.008, -.026), (.018, -.044)]); c.rivets((-.016, .018), (-.018, -.020), (.030, -.046))
    # under the visor: a dark sensor face. The light is broken into pieces, never two eyes
    c = Shell('mask', H, [[(0, -.092, 1.402), (.018, -.086, 1.404), (.036, -.056, 1.414), (.048, -.012, 1.432)], [(0, -.112, 1.424), (.020, -.104, 1.426), (.042, -.070, 1.436), (.055, -.016, 1.452)], [(0, -.116, 1.456), (.026, -.104, 1.460), (.051, -.070, 1.466), (.062, -.014, 1.474)], [(0, -.110, 1.490), (.028, -.100, 1.490), (.054, -.068, 1.490), (.064, -.012, 1.488)]], EDGE, sym=True, trim=0, under=None, out=(0, -1, 0), kind='dark')
    Shell('eyes_bed', H, [[(0, -.120, 1.486), (.030, -.111, 1.486), (.060, -.068, 1.488)], [(0, -.121, 1.520), (.031, -.112, 1.520), (.062, -.068, 1.522)]], BLACK, sym=True, trim=0, under=None, out=(0, -1, 0), kind='dark', bevel=.0005)
    F_ = lambda x: -.122 + .009 * x / .030 if x < .030 else -.113 + (x - .030) * 1.43
    for x0, x1, h in ((-.050, -.014, .0021), (-.009, -.004, .0030), (.002, .007, .0030), (.013, .018, .0030), (.024, .052, .0021)):
        xs = [x0, x1] if x0 * x1 > 0 and not (abs(x0) < .03 < abs(x1) or abs(x1) < .03 < abs(x0)) else [x0, math.copysign(.03, x0), x1]; done(loft([[(x, F_(abs(x)) - .0025, 1.4985 - h), (x, F_(abs(x)) - .0025, 1.4985 + h), (x, F_(abs(x)) + .004, 1.4985 + h), (x, F_(abs(x)) + .004, 1.4985 - h)] for x in xs]), tag('eye', False), H, RED, 'glow', None, both=False)
    c = Carve('cheek', H, side(.0555, -.064, 1.474, 0, 62), [(-.052, .013), (-.046, -.004), (-.020, -.010), (.0, -.024), (.030, -.026), (.046, -.008), (.044, .012), (.012, .010), (-.004, .014)], [(.0120, 0, -.35, 0, .002), (.0120, 0, .25, 0, -.010), (.0120, .5, 0, -.040, 0)], depth=.014, trim=0); c.rivets((.032, .002), (.030, -.018)); c.groove([(.022, .010), (.018, -.008), (.022, -.025)])
    for q in ([(-.038, .004), (-.014, .001)], [(-.014, .001), (.004, -.014)]): line(c.name, q, .0062, BLACK, lift=.0004); line(c.name, q, .0026, RED, 'glow', lift=.0009, ends=.6)
    # jaw: a chin block carried on two struts and a long arm from the ear
    hull('snout', H, (-.018, .018, -.144, -.096, 1.462, 1.489), [((0, -.142, 1.480), (0, -1, .15)), ((.014, -.138, 1.476), (1, -.8, 0)), ((0, -.138, 1.466), (0, -.5, -1))], G_); c = Carve('snout_plate', H, yaw((0, -.141, 1.477), 0, 8), mirror([(0, -.008), (.007, -.008), (.010, .0), (.007, .008), (0, .008)]), [(.0042, 0, 0, 0, 0)], EDGE, both=False, depth=.004, trim=0, under=False, kind='dark'); c.groove([(-.005, .002), (.005, .002)], .0018); c.groove([(-.005, -.003), (.005, -.003)], .0018)
    for x in (.0125,): piston((x, -.134, 1.440), (x, -.130, 1.476), .0050, H)
    for z in (1.446, 1.453, 1.460): done(loft([[(-.007, -.128, z - .0022), (.007, -.128, z - .0022), (.007, -.128, z + .0022), (-.007, -.128, z + .0022)], [(-.007, -.106, z - .0022), (.007, -.106, z - .0022), (.007, -.106, z + .0022), (-.007, -.106, z + .0022)]]), tag('tooth', False), H, STEEL, 'dark', .0006, 1, both=False)
    hull('chin', H, (-.030, .030, -.158, -.086, 1.396, 1.443), [((0, -.146, 1.428), (0, -1, .10)), ((0, -.138, 1.406), (0, -1, -.8)), ((.021, -.138, 1.42), (1, -.75, 0)), ((.027, -.10, 1.41), (1, 0, -.5)), ((0, -.120, 1.441), (0, .22, 1))]); c = Carve('chin_plate', H, yaw((0, -.1462, 1.427), 0, 6), mirror([(0, -.014), (.008, -.012), (.014, .0), (.011, .011), (0, .009)]), [(.0045, 0, 0, 0, 0), (.0045, 0, -.5, 0, .004)], G_, both=False, depth=.005, trim=0, under=False); [line(c.name, [(g * .005, -.008), (g * .005, .004)], .0028, BLACK, lift=.0004) for g in (-1, 1)]
    c = Carve('jaw', H, side(.0470, -.068, 1.436, -6, 62), [(-.050, -.014), (-.044, .006), (-.012, .008), (.030, .024), (.074, .030), (.078, .016), (.040, .004), (.004, -.018), (-.026, -.024)], [(.0110, 0, -.45, 0, .002), (.0110, .5, 0, -.036, 0)], depth=.012, trim=0); c.groove([(-.034, -.004), (-.004, -.004), (.034, .014), (.064, .021)]); c.rivets((-.030, -.014), (.060, .016)); c.slots(.010, -.004, 2, .008, .010, .004, .003)
    j = np.array((.036, -.092, 1.420)); w_ = unit(np.array((.80, -.55, -.05))); done(turned([(0, .013), (.5, .0145), (.86, .0145), (1, .0125), (1, .0095), (.82, .0085), (.82, .004), (.95, .0035), (.95, .0004)], j, j + w_ * .021, 24), 'x_jaw_can_l', H, STEEL, 'dark', .0006)
    piston((.050, -.074, 1.452), (.074, -.020, 1.468), .0042, H); cable([(.050, -.078, 1.412), (.062, -.040, 1.404), (.066, .006, 1.420), (.062, .044, 1.452)], .0050, 'x_hose_l', H, ribs=.22, n=44); cable([(.046, -.070, 1.404), (.056, -.030, 1.396), (.060, .014, 1.410), (.058, .052, 1.440)], .0036, 'x_hose_low_l', H, BLOOD)
    # neck guard: three laced lames, as behind a samurai's helmet
    for k in range(3):
        g, z = 1 + k * .055, 1.506 - k * .024; P_ = [(.080, .062), (.066, .106), (.036, .136), (0, .144)]; R0, R1 = [(x * (g + .06), y * (g + .05), z - .029) for x, y in P_], [(x * g, y * g, z) for x, y in P_]
        c = Shell(f'nape{k}', H, [R0, [tuple((np.array(a) * .55 + np.array(b) * .45)) for a, b in zip(R0, R1)], R1], (PLATE, G_, G_)[k], thick=.0035, trim=0, both=True, out=(.5, 1, 0), lip=.003)
        line(c.name, [(.45, .12), (.45, .88)], .0014, BLACK, lift=.0004)
    # vanes, laid back along the head
    for a, b_, wd in (((.086, .006, 1.566), (.104, .176, 1.632), .013), ((.087, .012, 1.553), (.103, .142, 1.588), .009)): beam(a, b_, wd, .0042, 'vane', H, G_, kind='paint')
    hull('vane_root', H, (.074, .092, -.012, .022, 1.553, 1.574), [((.090, 0, 1.56), (1, -.3, .2)), ((.08, .024, 1.56), (0, 1, .4))], EDGE, both=True, twin=False, kind='dark')
    for o, _ in PARTS[first:]: o.data.transform(M.Translation((0, 0, 1.405)) @ M.Scale(.82, 4) @ M.Translation((0, 0, -1.405)))
Y = metal.Y
def opened():      # where her own plates part along seams when she changes: cuts made in the untouched base pieces
    fr = lambda pts, s_, back=-.3: slab(pts, 'y', back, Y(s_)); si = lambda pts, a, b: slab([(Y(q), z) for q, z in pts], 'x', a, b); rear = lambda pts, s_: slab(pts, 'y', Y(s_), .3)
    return {'thigh_plate_l': lambda: (fr([(.02, .712), (.070, .690), (.112, .690), (.19, .728), (.19, .736), (.110, .698), (.072, .698), (.02, .720)], .050), si([(.10, .7245), (.022, .7245), (-.012, .690), (-.012, .60), (-.019, .60), (-.019, .693), (.019, .7325), (.10, .7325)], .151, .3), si([(-.012, .905), (-.012, .770), (-.050, .735), (-.12, .735), (-.12, .728), (-.047, .728), (-.005, .767), (-.005, .905)], .151, .3)),
        'shin_plate_l': lambda: (fr([(.02, .318), (.097, .286), (.17, .322), (.17, .329), (.097, .293), (.02, .325)], -.012), fr([(.02, .218), (.097, .190), (.17, .222), (.17, .228), (.097, .196), (.02, .224)], -.018)),
        'calf_plate_l': lambda: (rear([(.0925, .30), (.0985, .30), (.0985, .50), (.0925, .50)], -.080),),
        'toe_plate_l': lambda: (slab([(-.3, .012), (Y(.074), .012), (Y(.074), .2), (-.3, .2)], 'x', .1000, .1040),),
        'hip_cap_l': lambda: (si([(.10, .894), (-.10, .894), (-.10, .901), (.10, .901)], .152, .3),)}
def own_frame():
    """Her own legs, hips, waist and neck from build/metal.py at their exact size and place, so that each battle piece has a base piece to turn back into. Only paint and seams differ."""
    seams, real = opened(), metal.done; paint = {metal.PLATE: PLATE, metal.SHADE: SECOND, metal.DARK: BLACK, metal.MID: SINEW}
    def done_(o, name, bone, colour, kind='metal', *a, **k):
        if name in seams: metal.cut(o, *seams[name]())
        return real(o, name, bone, paint.get(colour, colour), kind if kind in ('rubber', 'dark') else 'paint', *a, **k)
    metal.done = done_
    try: metal.thigh(); metal.knee(); metal.shin(); metal.foot(); metal.hips(); metal.waist(); first = len(PARTS); metal.neck()
    finally: metal.done = real
    for o, w in list(PARTS[first:]):      # of her neck only the core and the vertebrae: the armour's own collar takes the place of the rest
        if not o['of'].startswith(('neck_core', 'vertebra')): PARTS.remove((o, w)); bpy.data.objects.remove(o)
def build(): own_frame(); legs(); hips(); torso(); arms(); head(); form.sword()
