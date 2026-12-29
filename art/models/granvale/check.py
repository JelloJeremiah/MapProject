"""Finds faces that lie in the same place and look the same way, which flicker in the game.
fights(object) gives how many pairs there are, the area they share, and where the worst ones are (in Blender's places)."""
from mathutils import Vector as V
def fights(o, near=.006, least=.0015, show=4):
    me = o.data; me.calc_loop_triangles(); vs = [v.co.copy() for v in me.vertices]; bins = {}; found = []
    for t in me.loop_triangles:
        a, b, c = (vs[i] for i in t.vertices); n = (b - a).cross(c - a)
        if n.length < least: continue
        n.normalize(); d = n.dot(a); e = (b - a).normalized(); lo = [min(p[k] for p in (a, b, c)) for k in range(3)]; hi = [max(p[k] for p in (a, b, c)) for k in range(3)]; bins.setdefault((round(n.x, 1), round(n.y, 1), round(n.z, 1), round(d / .05)), []).append((n, d, a, b, c, lo, hi))
    for key, one in bins.items():
        one = sorted(one, key=lambda q: q[5][0]); q0 = len(one); other = one + bins.get((*key[:3], key[3] + 1), [])
        for i, p in enumerate(one):
            for j in range(i + 1, len(other)):
                q = other[j]
                if j < q0 and q[5][0] > p[6][0]: continue
                if abs(p[1] - q[1]) > near or p[0].dot(q[0]) < .9995 or any(p[5][k] > q[6][k] + .001 or q[5][k] > p[6][k] + .001 for k in range(3)): continue
                n = p[0]; e = (p[3] - p[2]).normalized(); g = n.cross(e); flat = lambda t: [((v - p[2]).dot(e), (v - p[2]).dot(g)) for v in t]; A, poly = flat(p[2:5]), flat(q[2:5])
                for r in range(3):
                    a, c = A[r], A[(r + 1) % 3]; side = lambda s: (c[0] - a[0]) * (s[1] - a[1]) - (c[1] - a[1]) * (s[0] - a[0]); out = []
                    for k in range(len(poly)):
                        s, t = poly[k], poly[(k + 1) % len(poly)]; x, y = side(s), side(t)
                        if x >= 0: out.append(s)
                        if x * y < 0: h = x / (x - y); out.append((s[0] + (t[0] - s[0]) * h, s[1] + (t[1] - s[1]) * h))
                    poly = out
                    if len(poly) < 3: break
                if len(poly) < 3: continue
                area = abs(sum(poly[k][0] * poly[k - 1][1] - poly[k - 1][0] * poly[k][1] for k in range(len(poly)))) / 2
                if area > least: found.append((area, tuple(round(k, 2) for k in (p[2] + p[3] + p[4]) / 3), tuple(round(k, 1) for k in n)))
    found.sort(reverse=True); return len(found), round(sum(f[0] for f in found), 2), found[:show]
