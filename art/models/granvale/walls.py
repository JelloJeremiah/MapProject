"""The walls of Granvale. A building is one unbroken skin around a plan with round or slanted corners, so its
material runs on around every corner and no two faces ever lie in the same place.
Rules that keep edges clean: a piece either ends inside another one or stands at least 1.5 cm off it; floors end inside
the walls; every joint between two materials is covered by a band or a frame. check.py finds whatever breaks them."""
from kit import *
import bmesh
BLACK, BRASS, BRONZE, GREEN, OXBLOOD = "77706a", "a8894f", "7a6248", "5f7a70", "7c4236"
IRON, TIMBER = "6a6058", "7a6450"

# --- flat outlines ---
def rect(w, h): return [(-w / 2, 0), (w / 2, 0), (w / 2, h), (-w / 2, h)]
def slant(w, h, c=.4): return [(-w / 2, 0), (w / 2, 0), (w / 2, h - c), (w / 2 - c, h), (-w / 2 + c, h), (-w / 2, h - c)]
def arch(w, h, rise=None, n=12):
    rise = w / 2 if rise is None else rise; return [(-w / 2, 0), (w / 2, 0)] + [(math.cos(math.pi * i / n) * w / 2, h - rise + math.sin(math.pi * i / n) * rise) for i in range(n + 1)]
def disc(w, h=None, n=20): h = h or w; return [(math.cos(i * TAU / n - math.pi / 2) * w / 2, h / 2 + math.sin(i * TAU / n - math.pi / 2) * h / 2) for i in range(n)]
SHAPES = dict(rect=rect, slant=slant, arch=arch, disc=disc)
def grow(p, by, closed=True):
    """Moves an outline outward; it runs counterclockwise."""
    n = len(p); out = []
    for i in range(n):
        a, b, c = V(p[i - 1]) if closed or i else None, V(p[i]), V(p[(i + 1) % n]) if closed or i < n - 1 else None
        d = [(q - r).normalized() for q, r in ((b, a), (c, b)) if q is not None and r is not None]; k = [V((q.y, -q.x)) for q in d]
        s = sum(k, V((0, 0))) / (1 + k[0].dot(k[1])) if len(k) == 2 else k[0]; out.append((b + s * by)[:])
    return out
def plate(m, outline, z0, z1, look, color=PLAIN, bevel=0., t=M(), glow=0., back=False, vary=None):
    """A flat shape standing off a wall, from z0 (inside the wall) out to z1."""
    face = grow(outline, -bevel) if bevel else outline; n = len(face); tone = m._tone(color, vary); u0 = m.rnd.random() * 4
    with m.at(t):
        tri = tessellate_polygon([[V((x, y, 0)) for x, y in face]]); fs = []
        for f in tri: a, b, c = (V(face[i]) for i in f); fs.append(tuple(f) if (b - a).cross(c - a) > 0 else tuple(f[::-1]))
        m.put([(x, y, z1) for x, y in face], fs, [[((face[i][0] + u0) * .5, face[i][1] * .5) for i in f] for f in fs], look, tone, glow, 0)
        if back: m.put([(x, y, z0) for x, y in outline], [f[::-1] for f in fs], [[(outline[i][0] * .5, outline[i][1] * .5) for i in f[::-1]] for f in fs], look, tone, glow, 0)
        rows = [(outline, z0), (outline, z1 - bevel)] + ([(face, z1)] if bevel else [])
        for (p, za), (q, zb) in zip(rows, rows[1:]):
            far = 0.
            for i in range(n):
                j = (i + 1) % n; l = (V(p[j]) - V(p[i])).length; m.put([(*p[i], za), (*p[j], za), (*q[j], zb), (*q[i], zb)], [(0, 1, 2, 3)], [[(far * .5, za * .5), ((far + l) * .5, za * .5), ((far + l) * .5, zb * .5), (far * .5, zb * .5)]], look, tone, glow, 0); far += l
def ring(m, path, closed, inner, outer, z0, z1, look="brass", color=BRASS, t=M(), glow=0.):
    """A frame that follows an outline: `inner` and `outer` are how far its edges lie outside it, z1 how far it stands out."""
    a, b = grow(path, inner, closed), grow(path, outer, closed); n = len(path); tone = m._tone(color); far = 0.
    with m.at(t):
        for i in range(n if closed else n - 1):
            j = (i + 1) % n; l = (V(b[j]) - V(b[i])).length; u = (far * .5, (far + l) * .5); far += l; w = (outer - inner) * .5
            for p, q, za, zb in ((b, b, z0, z1), (b, a, z1, z1), (a, a, z1, z0)):
                v = abs(zb - za) * .5 or w; m.put([(*p[i], za), (*p[j], za), (*q[j], zb), (*q[i], zb)], [(0, 1, 2, 3)], [[(u[0], 0), (u[1], 0), (u[1], v), (u[0], v)]], look, tone, glow, 0)
        if not closed:
            for i, e in ((0, 1), (n - 1, -1)): f = [(*b[i], z0), (*a[i], z0), (*a[i], z1), (*b[i], z1)]; m.put(f, [(0, 1, 2, 3) if e > 0 else (3, 2, 1, 0)], [[(0, 0), (.1, 0), (.1, .05), (0, .05)]], look, tone, glow, 0)

# --- a building's skin ---
def corners(w, d, front=("", 0), back=("", 0)):
    """Four corners from the front left around to the right. Kinds: r round, c slanted."""
    return [(-w / 2, d / 2, *front), (w / 2, d / 2, *front), (w / 2, -d / 2, *back), (-w / 2, -d / 2, *back)]
def around(n, r, turn_by=0., kind=("", 0)):
    """A plan with n equal sides, the first facing front."""
    return [(math.cos(math.pi * 1.5 - math.pi / n + i * TAU / n + turn_by) * r / math.cos(math.pi / n), -math.sin(math.pi * 1.5 - math.pi / n + i * TAU / n + turn_by) * r / math.cos(math.pi / n), *kind) for i in range(n)]
class Shell:
    def __init__(s, m, plan, thick=.3):
        s.m, s.thick = m, thick; n = len(plan); s.p = []; s.edges = [None] * n; tags = []
        for i, (x, z, kind, r) in enumerate(plan):
            c = V((x, z)); a = (c - V(plan[i - 1][:2])).normalized(); b = (V(plan[(i + 1) % n][:2]) - c).normalized()
            if kind == "r": k = max(3, round(r * 3)); ang = math.acos(max(-1, min(1, a.dot(b)))); far = r * math.tan(ang / 2); o = c - a * far - V((-a.y, a.x)) * r; q = c - a * far - o; e = [o + q * math.cos(ang * j / k) + a * r * math.sin(ang * j / k) for j in range(k + 1)]
            elif kind == "c": e = [c - a * r, c + b * r]
            else: e = [c]
            s.p += e; tags += [None] * (len(e) - 1) + [i]
        n = len(s.p); s.tag = tags; s.d = [(s.p[(i + 1) % n] - s.p[i]).normalized() for i in range(n)]; s.n = [V((-d.y, d.x)) for d in s.d]; s.long = [(s.p[(i + 1) % n] - s.p[i]).length for i in range(n)]; s.far = [0.]
        for l in s.long: s.far.append(s.far[-1] + l)
        s.total = s.far[-1]; s.fit = max(1, round(s.total / 2)) * 2 / s.total; s.plan = plan; s.gates = []
        for i, e in enumerate(tags):
            if e is not None: s.edges[e] = i
    def loop(s, out):
        n = len(s.p); r = []
        for i in range(n): a, b = s.n[i - 1], s.n[i]; r.append(s.p[i] + (a + b) / (1 + a.dot(b)) * out)
        return r
    def u_of(s, side, at): i = s.edges[side]; a, b = V(s.plan[side][:2]), V(s.plan[(side + 1) % len(s.plan)][:2]); return s.far[i] + ((a + b) / 2 - s.p[i]).dot(s.d[i]) + at
    def frame(s, side, at=0., y=0., out=0.):
        """A spot on a wall: X to the right as seen from outside, Y up, Z outward."""
        i = s.edges[side]; a, b = V(s.plan[side][:2]), V(s.plan[(side + 1) % len(s.plan)][:2]); c = (a + b) / 2 + s.d[i] * at + s.n[i] * out; d, k = s.d[i], s.n[i]; return M(((d.x, 0, k.x, c.x), (0, 1, 0, y), (d.y, 0, k.y, c.y), (0, 0, 0, 1)))
    def _spots(s, cuts):
        """Every place along the skin where faces must meet: (segment, distance along the whole, vertex or none)."""
        r = []
        for i in range(len(s.p)):
            a, b = s.far[i], s.far[i + 1]; r.append((i, a, True)); inner = sorted({round(c, 4) for c in cuts if a + .004 < c < b - .004}); marks = [a] + inner + [b]
            for p, q in zip(marks, marks[1:]):
                if p != a: r.append((i, p, False))
                k = max(1, round((q - p) / 1.3)); r += [(i, p + (q - p) * j / k, False) for j in range(1, k) if (p + (q - p) * j / k) - a > s.thick * 1.05 + .1 and b - (p + (q - p) * j / k) > s.thick * 1.05 + .1]
        return r
    def _at(s, spot, out, loops): i, u, corner = spot; return loops[i] if corner else s.p[i] + s.d[i] * (u - s.far[i]) + s.n[i] * out
    def wall(s, y0, y1, look, color, holes=(), inner=("plaster", "b9aa92"), solid=True, top=True, frame=("wood", TIMBER)):
        """holes: dict(side, at, w, h, sill, shape, kind) with kind door, gate, clear or room."""
        m, k = s.m, s.thick; boxes = []; tone = m._tone(color, .02); inn = m._tone(inner[1], .02) if inner else None
        for h in holes:
            q = SHAPES[h.get("shape", "rect")](h["w"], h["h"], *h.get("more", ())); e = 0. if h.get("shape", "rect") == "rect" else .1; low = h.get("sill", 0.); u = s.u_of(h["side"], h["at"]); door = h["kind"] in ("door", "gate", "shut"); lo = low if door else low - e
            boxes.append((u - h["w"] / 2 - e, u + h["w"] / 2 + e, lo, low + h["h"] + e, [(u + x, low + y) for x, y in q], h))
        spots = s._spots([c for b in boxes for c in b[:2]]); ys = sorted({round(y, 4) for y in [y0, y1] + [c for b in boxes for c in b[2:4] if y0 < c < y1]}); rows = []
        for a, b in zip(ys, ys[1:]): j = max(1, round((b - a) / 1.3)); rows += [a + (b - a) * i / j for i in range(j)]
        rows.append(y1); n = len(spots); at = [q[1] for q in spots] + [s.total]; f = s.fit
        def inside(u, y): return any(b[0] - .001 < u < b[1] + .001 and b[2] - .001 < y < b[3] + .001 for b in boxes)
        for out, look_, tone_, flip in ((0., look, tone, False), (-k, inner and inner[0], inn, True)):
            if not look_: continue
            loops = s.loop(out); flat = [s._at(q, out, loops) for q in spots]; pts = [(p.x, y, p.y) for y in rows for p in flat]; fs = []; tex = []
            for j in range(len(rows) - 1):
                for i in range(n):
                    if inside((at[i] + at[i + 1]) / 2, (rows[j] + rows[j + 1]) / 2): continue
                    g = [(i, j), (i + 1, j), (i + 1, j + 1), (i, j + 1)]; g = g[::-1] if flip else g; fs.append([q[1] * n + q[0] % n for q in g]); tex.append([(at[q[0]] * f * .5, rows[q[1]] * .5) if look_ not in ("planks", "wood") else (rows[q[1]] * .5, at[q[0]] * f * .5) for q in g])
            m.put(pts, fs, tex, look_, tone_, 0, 0)
            for u0, u1, lo, hi, poly, h in boxes: # The corners between a shaped opening and its box.
                if h.get("shape", "rect") == "rect": continue
                xs = [u0] + [q for q in at if u0 + .001 < q < u1 - .001] + [u1]; hs = [lo] + [q for q in rows if lo + .001 < q < hi - .001] + [hi]
                door = h["kind"] in ("door", "gate", "shut"); edge = [(u1, y) for y in hs] + [(x, hi) for x in xs[::-1][1:]] + [(u0, y) for y in hs[::-1][1:]]
                if door: line = [edge + poly[:1] + poly[:1:-1] + poly[1:2]] # Open at the foot, so it is one outline.
                else: line = [edge + [(x, lo) for x in xs[1:-1]], poly[::-1]]
                flat2 = [q for l in line for q in l]; tri = tessellate_polygon([[V((x, y, 0)) for x, y in l] for l in line]); i = s.edges[h["side"]]; pp = [s.p[i] + s.d[i] * (x - s.far[i]) + s.n[i] * out for x, _ in flat2]; fs = []; tex = []
                for t in tri:
                    a, b, c = (V(flat2[q]) for q in t); area = (b - a).cross(c - a)
                    if abs(area) < 1e-7: continue
                    g = tuple(t) if (area > 0) != flip else tuple(t[::-1]); fs.append(g); tex.append([(flat2[q][0] * f * .5, flat2[q][1] * .5) for q in g])
                m.put([(p.x, y, p.y) for p, (_, y) in zip(pp, flat2)], fs, tex, look_, tone_, 0, 0)
        if top:
            a, b = s.loop(0.), s.loop(-k); c = len(a); m.put([(p.x, y1, p.y) for p in a + b], [(i, (i + 1) % c, c + (i + 1) % c, c + i) for i in range(c)], [[(s.far[i] * .5, 0), (s.far[i + 1] * .5, 0), (s.far[i + 1] * .5, k * .5), (s.far[i] * .5, k * .5)] for i in range(c)], look, tone, 0, 0)
        for b in boxes: s._opening(b[4], b[5], look, tone, frame, y0)
        if solid: s._solids(y0, y1, boxes)
    def _solids(s, y0, y1, boxes):
        k = s.thick
        for i in range(len(s.p)):
            a, b = s.far[i], s.far[i + 1]; here = [q for q in boxes if a - .01 < (q[0] + q[1]) / 2 < b]; xs = sorted({a, b, *[q[5]["w"] * e / 2 + (q[0] + q[1]) / 2 for q in here for e in (-1, 1)]})
            for p, q in zip(xs, xs[1:]):
                if q - p < .01: continue
                spans = [(y0, y1)]
                for h in here:
                    if abs((p + q) / 2 - (h[0] + h[1]) / 2) < h[5]["w"] / 2: lo, hi = h[5].get("sill", 0.), h[5].get("sill", 0.) + h[5]["h"]; hi = hi if h[5]["kind"] in ("door", "gate", "shut") else lo; spans = [r for c, d in spans for r in ((c, min(d, lo)), (max(c, hi), d)) if r[1] - r[0] > .01]
                c = s.p[i] + s.d[i] * ((p + q) / 2 - a) - s.n[i] * k / 2
                for lo, hi in spans: s.m.solid((c.x, (lo + hi) / 2, c.y), (q - p, hi - lo, k), M.Rotation(math.atan2(-s.d[i].y, s.d[i].x), 4, "Y"))
    def _opening(s, poly, h, look, tone, frame, y0):
        m, k = s.m, s.thick; kind = h["kind"]; door = kind in ("door", "gate", "shut"); low = h.get("sill", 0.); w, t = h["w"], h["h"]; local = [(x - s.u_of(h["side"], h["at"]), y) for x, y in poly]; path = local[1:] + local[:1] if door else local; deep = k if kind not in ("room", "shut") else .22; n = len(path)
        with m.at(s.frame(h["side"], h["at"])):
            far = 0. # The sides of the hole, through the wall.
            for i in range(n - 1 if door else n): a, b = path[i], path[(i + 1) % n]; l = (V(b) - V(a)).length; m.put([(*a, 0), (*b, 0), (*b, -deep), (*a, -deep)], [(0, 3, 2, 1)], [[(far * .5, 0), (far * .5, deep * .5), ((far + l) * .5, deep * .5), ((far + l) * .5, 0)]], frame[0], frame[1], vary=0); far += l
            g = h.get("ring", .13); ring(m, path, not door, -.025, g, -.03, .07, *frame)
            if h.get("double", False): ring(m, path, not door, g - .02, g + .1, -.03, .035, frame[0], frame[1])
            if kind not in ("room", "shut"): ring(m, path, not door, -.025, .1, -k + .03, -k - .035, frame[0], frame[1])
            if kind == "door": m.note("doors", move(-w / 2 + .05, low + .02, -k / 2), size=[w - .1, h.get("leaf", t) - .05], open=h.get("open", False))
            if kind == "door" and h.get("leaf", t) < t - .1: # Colored glass over the door.
                f = h["leaf"]; m.box((0, f + .04, -k / 2), (w + .04, .1, .16), *frame); m.solid((0, (f + t) / 2, -k / 2), (w, t - f, .12)); m.note("windows", move(0, (f + t) / 2 + .04, -k / 2), size=[w, t - f - .06], clear=True, bare=True)
            if door: m.box((0, low - .05, -k / 2), (w + .04, .124, k + .12), "stone", BLACK, vary=0)
            if door and low - y0 < .5: m.box((0, low - .1, .45), (w + .5, .1, .84), "stone", BLACK, turn(x=9), bevel=.02); m.solid((0, low - .1, .5), (w + .4, .1, 1.), turn(x=10))
            if kind == "shut": # A door nobody opens: boards, a brass plate and a handle.
                plate(m, grow(local, .03), -.2, -.12, "planks", h.get("wood", OXBLOOD)); m.box((0, low + t * .5, -.11), (.05, t * .96, .05), *frame); [m.box((0, low + t * q, -.115), (w * .94, .12, .045), "iron", IRON) for q in (.2, .78)]
                for e in (-1, 1): m.cyl((e * .13, low + 1., -.08), (e * .13, low + 1.3, -.08), .018, "brass", BRASS, sides=6);
                m.solid((0, low + t / 2, -.15), (w, t, .14))
            if kind == "clear": m.note("windows", move(0, low + t / 2, -k / 2), size=[w, t], clear=True, **({"bare": True} if h.get("bars") else {})); m.solid((0, low + t / 2, -k / 2), (w, t, .1))
            if kind == "room": m.box((0, low + t / 2, -deep - .02), (w + .1, t + .1, .03), "iron", "2a2624"); m.note("windows", move(0, low + t / 2, -deep + .07), size=[w, t], clear=False, lit=h.get("lit", -1.), **({"bare": True} if h.get("bars") else {}))
            z = -.03 if kind == "room" else -k / 2 + .05
            if h.get("bars") == "sun": # Bars like rays, before arched and round glass.
                c = (0, low + (t / 2 if h.get("shape") == "disc" else 0)); r = min(w / 2, t if h.get("shape") != "disc" else t / 2)
                for i in range(1, 6) if h.get("shape") != "disc" else range(8): a = math.pi * i / (6 if h.get("shape") != "disc" else 4); far = 1 / max(abs(math.cos(a)) / (w / 2), abs(math.sin(a)) / t) if h.get("shape") != "disc" else r; m.beam((c[0] + math.cos(a) * r * .3, c[1] + math.sin(a) * r * .3, z), (c[0] + math.cos(a) * far, c[1] + math.sin(a) * far, z), .045, .05, *frame)
                p = arch(r * .64, r * .32) if h.get("shape") != "disc" else disc(r * .64); ring(m, p, True, -.025, .025, z - .035, z + .035, *frame, move(0, low + (0 if h.get("shape") != "disc" else t / 2 - r * .32), 0))
            elif h.get("bars") == "grid":
                for i in range(1, max(2, round(w / .55))): x = -w / 2 + w * i / max(2, round(w / .55)); m.box((x, low + t / 2, z), (.04, t, .05), *frame)
                for y in (t * .34, t * .78): m.box((0, low + y, z), (w, .04, .065), *frame)
            if kind in ("clear", "room") and h.get("shape", "rect") != "disc" and low - y0 > .3: plate(m, [(-w / 2 - .3, low - .24), (w / 2 + .3, low - .24), (w / 2 + .3, low - .1), (-w / 2 - .3, low - .1)], -.03, .15, "stone", BLACK, .02)
    def band(s, profile, look, color=PLAIN, gaps=(), glow=0., vary=None):
        """Runs a profile of (out, height) all the way around. gaps: (side, at, width). It starts and ends inside the wall."""
        m = s.m; cut = [(s.u_of(a, b) - c / 2, s.u_of(a, b) + c / 2) for a, b, c in gaps]; spots = s._spots([c for q in cut for c in q]); n = len(spots); at = [q[1] for q in spots] + [s.total]; tone = m._tone(color, vary); f = s.fit; pts = []; v = [0.]
        for (a, b), (c, d) in zip(profile, profile[1:]): v.append(v[-1] + math.hypot(a - c, b - d))
        for out, y in profile: l = s.loop(out); pts += [(p.x, y, p.y) for p in (s._at(q, out, l) for q in spots)]
        fs = []; tex = []; k = len(profile)
        for i in range(n):
            if any(a - .001 < (at[i] + at[i + 1]) / 2 < b + .001 for a, b in cut): continue
            for j in range(k - 1): g = [(i, j), (i + 1, j), (i + 1, j + 1), (i, j + 1)]; fs.append([q[1] * n + q[0] % n for q in g]); tex.append([(at[q[0]] * f * .5, v[q[1]] * .5 + profile[0][1] * .5) for q in g])
        m.put(pts, fs, tex, look, tone, glow, 0)
        for a, b in cut: # Close the cut ends.
            for u, e in ((a, 1), (b, -1)):
                i = min(range(n), key=lambda q: abs(at[q] - u)); c = [pts[j * n + i] for j in range(k)]; g = tuple(range(k)); m.put(c, [g if e > 0 else g[::-1]], [[(profile[q][0] * .5, profile[q][1] * .5) for q in (g if e > 0 else g[::-1])]], look, tone, glow, 0)
    def slab(s, y, look, color=PLAIN, thick=.2, holes=(), out=None, solid=True, under=None, hole_loops=()):
        """A floor or roof that ends inside the walls. holes: (x0, z0, x1, z1)."""
        slab(s.m, s.loop(-s.thick * .5 if out is None else out), y, look, color, thick, [[(a, b), (c, b), (c, d), (a, d)] for a, b, c, d in holes] + list(hole_loops), under)
        if solid:
            q = s.loop(-.05); x0, x1, z0, z1 = min(p.x for p in q), max(p.x for p in q), min(p.y for p in q), max(p.y for p in q); parts = [(x0, z0, x1, z1)]
            for a, b, c, d in holes:
                new = []
                for p in parts:
                    if c <= p[0] or a >= p[2] or d <= p[1] or b >= p[3]: new.append(p); continue
                    m0, m1 = max(b, p[1]), min(d, p[3]); new += [r for r in ((p[0], p[1], p[2], m0), (p[0], m1, p[2], p[3]), (p[0], m0, max(a, p[0]), m1), (min(c, p[2]), m0, p[2], m1)) if r[2] - r[0] > .01 and r[3] - r[1] > .01]
                parts = new
            for a, b, c, d in parts: s.m.solid(((a + c) / 2, y - thick / 2, (b + d) / 2), (c - a, thick, d - b))
    def posts(s, side, spots, y0, y1, w=.2, out=.1, look="iron", color=IRON):
        """Straps and posts bolted up a wall."""
        for x in spots:
            with s.m.at(s.frame(side, x)): plate(s.m, [(-w / 2, y0), (w / 2, y0), (w / 2, y1), (-w / 2, y1)], -.03, out, look, color, .015); [s.m.cyl((0, y0 + .2 + (y1 - y0 - .4) * i / 4, out - .02), (0, y0 + .2 + (y1 - y0 - .4) * i / 4, out + .025), .03, "iron", sides=5) for i in range(5)]
def slab(m, loop, y, look, color=PLAIN, thick=.2, holes=(), under=None, vary=.02, cell=1.4):
    """A flat piece with any outline, cut into cells so shade can settle on it."""
    tone = m._tone(color, vary); low = m._tone(under[1], vary) if under else tone; b = bmesh.new(); u0, v0 = 0., 0.
    outline = [V((p[0], p[1])) for p in loop]; line = [[V((p.x, p.y, 0)) for p in outline]] + [[V((*p, 0)) for p in h] for h in holes]; flat = [q for l in line for q in l]; vs = [b.verts.new(q) for q in flat]
    for t in tessellate_polygon(line):
        try: b.faces.new([vs[i] for i in t])
        except ValueError: pass
    for ax in (0, 1):
        lo, hi = min(q[ax] for q in flat), max(q[ax] for q in flat); k = max(1, round((hi - lo) / cell))
        for i in range(1, k): n = V((0, 0, 0)); n[ax] = 1; c = n * (lo + (hi - lo) * i / k); bmesh.ops.bisect_plane(b, geom=b.verts[:] + b.edges[:] + b.faces[:], plane_co=c, plane_no=n, dist=1e-4)
    b.verts.index_update(); pts = [v.co.copy() for v in b.verts]
    for q, up, lk, tn in ((y, True, look, tone), (y - thick, False, under[0] if under else look, low)):
        fs = []
        for f in b.faces: i = [v.index for v in f.verts]; a = sum(pts[i[k - 1]].x * pts[i[k]].y - pts[i[k]].x * pts[i[k - 1]].y for k in range(len(i))); fs.append(i if (a < 0) == up else i[::-1])
        m.put([(p.x, q, p.y) for p in pts], fs, [[(pts[i].x * .5, pts[i].y * .5) for i in f] for f in fs], lk, tn, 0, 0)
    b.free()
    for l, e in [(line[0], 1)] + [(h, -1) for h in line[1:]]:
        area = sum(l[i - 1].x * l[i].y - l[i].x * l[i - 1].y for i in range(len(l))); l = l[::-1] if (area > 0) == (e > 0) else l; far = 0.
        for i in range(len(l)): a, c = l[i], l[(i + 1) % len(l)]; g = (c - a).length; m.put([(a.x, y - thick, a.y), (c.x, y - thick, c.y), (c.x, y, c.y), (a.x, y, a.y)], [(0, 1, 2, 3)], [[(far * .5, 0), ((far + g) * .5, 0), ((far + g) * .5, thick * .5), (far * .5, thick * .5)]], look, tone, 0, 0); far += g
# --- parts that many houses share ---
def plinth(s, y0, y1, gaps=()): s.band([(-.05, y0), (.12, y0), (.12, y1 - .12), (.06, y1), (-.05, y1)], "stone", BLACK, gaps)
def course(s, y, h=.22, out=.09, look="iron", color=IRON, gaps=()): s.band([(-.05, y), (out * .5, y), (out, y + h * .3), (out, y + h * .7), (out * .5, y + h), (-.05, y + h)], look, color, gaps)
def feet(holes): return [(h["side"], h["at"], h["w"] + .42) for h in holes if h["kind"] in ("door", "gate", "shut") and h.get("sill", 0) < .6]
def coping(s, y, h=.4, look="brick", color=PLAIN, gaps=(), solid=False, cap=("concrete", "9a9084")):
    """A low wall around a flat roof, with a cap. It hides the roof's edge behind it and returns the height of its top."""
    s.band([(-.05, y - .06), (.05, y - .04), (.05, y + .06), (0, y + .1), (0, y + h), (-s.thick - .04, y + h), (-s.thick - .04, y - .06)], look, color, gaps); s.band([(-.02, y + h - .02), (.07, y + h - .02), (.07, y + h + .08), (-s.thick - .1, y + h + .08), (-s.thick - .1, y + h - .02)], *cap, gaps)
    if solid: s._solids(y, y + h, [(s.u_of(a, b) - c / 2, s.u_of(a, b) + c / 2, 0, 9, None, dict(w=c, h=99, sill=y, kind="gate")) for a, b, c in gaps])
    return y + h
def vault(m, x0, x1, z0, z1, y, rise, look="corrugated", color="8f9a92", n=16, thick=.08, ribs=4, solid=True, glazed=True):
    """A round roof whose ridge runs along Z, with a row of skylights down each side. Its hoops close the two ends."""
    w, l = x1 - x0, z1 - z0; cx = (x0 + x1) / 2; bay = l / ribs
    def fn(u, v, k): a = math.pi * u; return V((cx - math.cos(a) * (w / 2 + k), y + math.sin(a) * (rise + k), z0 + v * l))
    light = (lambda u, v: any(abs(u - q) < .0625 for q in (.3125, .6875))) if glazed else None; size = (math.pi * (w / 2 + rise) / 2, l); k = ribs * 2
    m.sheet(lambda u, v: fn(u, 1 - v, thick), n, k, look, color, light, size); m.sheet(lambda u, v: fn(u, v, 0.), n, k, look, "7a7268", light, size)
    for i in range(ribs + 1):
        z = z0 + bay * i; p = [fn(j / n, 0, thick + .05).xy for j in range(n + 1)] + [fn(j / n, 0, -.05).xy for j in range(n, -1, -1)]; plate(m, [q[:] for q in p][::-1], z - .09, z + .09, "iron", "6f6258", back=True)
    if glazed:
        for q in (.25, .375, .625, .75): a, b = fn(q, 0, thick / 2), fn(q, 1, thick / 2); m.box((a + b) / 2, (.16, .16, l - .1), "iron", "6f6258", along="z")
        for q in (.3125, .6875):
            a, b = fn(q - .0625, 0, thick / 2), fn(q + .0625, 0, thick / 2); out = V((-(b - a).y, (b - a).x, 0)).normalized(); side = V((0, 0, 1)); up = (b - a).normalized() * (1 if q < .5 else -1); right = up.cross(out)
            for i in range(ribs): c = (a + b) / 2; c.z = z0 + bay * (i + .5); m.note("windows", M(((right.x, up.x, out.x, c.x), (right.y, up.y, out.y, c.y), (right.z, up.z, out.z, c.z), (0, 0, 0, 1))), size=[bay - .16, (b - a).length], clear=True)
    if solid:
        for j in range(8): a, b = fn(j / 8, .5, 0), fn((j + 1) / 8, .5, 0); m.solid((a + b) / 2, ((b - a).length, .12, l), M.Rotation(math.atan2(b.y - a.y, b.x - a.x), 4, "Z"))
def gable(m, x0, x1, y, rise, z, look="corrugated", color="8f8378", front=1, thick=.16):
    """Closes the end of a vault."""
    w = x1 - x0; cx = (x0 + x1) / 2; p = [(math.cos(math.pi * i / 16) * w / 2, y + math.sin(math.pi * i / 16) * rise) for i in range(17)]; plate(m, [(cx + a, b) for a, b in p], z - thick / 2, z + thick / 2, look, color, back=True); m.solid((cx, y + rise * .4, z), (w * .9, rise * .8, thick))
def pitched(m, w, d, y, rise, wall=("planks", "8a7258"), look="corrugated", color="8f8378", over=.35):
    """A gabled roof along X, closed at both ends."""
    long = math.hypot(d / 2 + over, rise * (1 + over / (d / 2))); a = math.degrees(math.atan2(rise, d / 2)); low = y - rise * over / (d / 2)
    for e in (-1, 1): m.box((0, (low + y + rise) / 2 + .05, e * (d / 2 + over) / 2), (w + over * 2, .05, long), look, color, turn(x=e * a), cell=1.2)
    m.cyl((-w / 2 - over, y + rise + .07, 0), (w / 2 + over, y + rise + .07, 0), .1, "rust", "9a7a62", sides=8)
    for e in (-1, 1): plate(m, [(-d / 2, y), (d / 2, y), (0, y + rise)], -.06, 0, *wall, back=True, t=move(e * w / 2, 0, 0) @ turn(y=90 * e)); m.box((e * (w / 2 + .1), y + .04, 0), (.12, .14, d + .3), "wood", TIMBER, along="z")
    m.solid((0, y + rise * .4, 0), (w, rise * .8, d * .7))
def lamp_post(m, x, z, h=4.4, a=0., color=WARM, power=1.8):
    """A street lamp made of a bent pipe."""
    r = m.rnd
    with m.at(move(x, 0, z) @ turn(y=a)): m.tube([(0, -.1, 0), (r.uniform(-.12, .12), h, r.uniform(-.1, .1)), (.9, h + .2, 0)], .06, "iron", IRON, 7, .4); m.lathe((0, -.05, 0), (0, 1, 0), [(.2, 0), (.15, .3), (.08, .42)], "iron", sides=10); m.solid((0, 1.5, 0), (.2, 3, .2)); m.lampshade((.85, h - .05, 0), .22, color, power, 11., .22)
