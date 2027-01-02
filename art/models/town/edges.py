"""Finds the edges of a finished building by itself and lays thin strips along them, on which the game draws chips, cracks, welds,
rivets and rust (EDGE_STRIP in shaders/grunge_surface.gdshaderinc, picture art/grunge/edges.png). Nobody places anything by hand.
A strip is a copy of the wall it lies on, a hair in front of it: the same material, picture and shade, so what is not worn does not show.
Its TimberPlace and TimberSize say where on the edge a spot is: metres along, metres away, how wide the strip is, and which edge."""
import bpy, math
from mathutils import Vector as V
from mathutils.bvhtree import BVHTree
WIDE = .25         # Metres a strip reaches from its edge, as the picture does.
LIFT = .005        # In front of the wall. Pieces of a building already lie up to 4 mm apart.
LEAST = .05        # Narrower faces get none.
SHORT, LINE = .1, .5 # Shortest piece of an edge, and shortest edge.
DARK = .22         # Places this closed in are never seen.
WEARS = {"plate", "corrugated", "rust", "iron", "brick", "stone", "concrete", "plaster", "old_plaster", "blocks", "brass", "copper", "shell", "slate"}
WOODEN = {"planks", "wood"} # Only where a piece does not know its own size: beams and boards that do lose splinters by themselves (shaders/timber.gdshaderinc).


def clip(poly, side):
    """What is left of a polygon where `side` is not negative. Corners are (place, the three weights)."""
    out = []
    for i, b in enumerate(poly):
        a = poly[i - 1]; p, q = side(a[0]), side(b[0])
        if (p < 0) != (q < 0): t = p / (p - q); out.append((a[0].lerp(b[0], t), a[1].lerp(b[1], t)))
        if q >= 0: out.append(b)
    return out


def chain(lines):
    """Joins lines that follow each other around a bend, so damage runs on along a round wall. Each then knows its number, which way
    it is counted, how many metres came before it, and how long the whole is."""
    ends = {}; cell = lambda p: tuple(round(c / .06) for c in p)
    for l in lines:
        l["ends"] = [l["off"] + l["way"] * l["lo"], l["off"] + l["way"] * l["hi"]]
        for e in (0, 1): ends.setdefault(cell(l["ends"][e]), []).append((l, e))
    def next_to(l, e):
        p = l["ends"][e]; c = cell(p); out = l["way"] * (1 if e else -1)
        for x in (-1, 0, 1):
            for y in (-1, 0, 1):
                for z in (-1, 0, 1):
                    for m, f in ends.get((c[0] + x, c[1] + y, c[2] + z), ()):
                        if "own" not in m and (m["ends"][f] - p).length < .05 and (m["way"] * (-1 if f else 1)).dot(out) > .76: return m, f
    for number, l in enumerate(lines):
        if "own" in l: continue
        l.update(own=number, sign=1, add=0.); whole = [l]
        for e in (1, 0):
            now, end = l, e
            while True:
                found = next_to(now, end)
                if not found: break
                m, f = found; here = now["sign"] * (now["hi"] if end else now["lo"]) + now["add"]; m["own"] = number; m["sign"] = 1 if (f == 0) == (e == 1) else -1
                m["add"] = here - m["sign"] * (m["hi"] if f else m["lo"]); whole.append(m); now, end = m, 1 - f
        for m in whole: m["long"] = sum(q["hi"] - q["lo"] for q in whole)


def unsized(sizes, p):
    """Nothing is stored as 0, 0, which a turned picture shows as 0, 1."""
    return sizes is None or all(abs(sizes[i].uv[0]) < 1e-6 for i in p.loop_indices)


def lay(o, model, looks, ground=True):
    """Returns an object with the strips of `o`, or None."""
    me = o.data; vs = [v.co.copy() for v in me.vertices]; tree = BVHTree.FromPolygons(vs, [tuple(p.vertices) for p in me.polygons]); me.calc_loop_triangles()
    tris = {}
    for t in me.loop_triangles: tris.setdefault(t.polygon_index, []).append(t)
    col = me.color_attributes["Color"].data; uv, kind = me.uv_layers["UVMap"].data, me.uv_layers["Kind"].data; sizes = me.uv_layers["TimberSize"].data if "TimberSize" in me.uv_layers else None
    wears = [i[1] == 0 and (looks[i[0]] in WEARS or looks[i[0]] in WOODEN and unsized(sizes, p)) for i, p in zip(model.info, me.polygons)]; found = []; lines = {}
    for p in me.polygons:
        if not wears[p.index]: continue
        n = p.normal; ps = [vs[i] for i in p.vertices]
        if p.area < SHORT * LEAST or max(col[i].color[3] for i in p.loop_indices) < DARK: continue
        for a, b in zip(ps, ps[1:] + ps[:1]):
            d = b - a; long = d.length
            if long < SHORT: continue
            d /= long; into = n.cross(d); deep = max((q - a).dot(into) for q in ps)
            if deep < LEAST: continue
            mid = (a + b) / 2
            if ground and mid.z < .02: continue
            on = tree.ray_cast(mid - into * .03 + n * .02, -n, .065)
            if on[3] is not None and (on[3] < .045 or on[1].dot(n) > .55): continue                # The wall goes on, or only bends gently: nothing breaks off there.
            if tree.ray_cast(mid + into * .03 + n * .03, -into, .08)[3] is not None: continue      # Another rises here: an inner corner.
            hit = tree.ray_cast(mid + into * min(.04, deep / 2) + n * .012, n, 30)                 # Under something, or inside it.
            if hit[3] is not None and (hit[3] < .06 or hit[1].dot(n) > .05): continue
            # Both sides of a corner must agree about the line, or the damage does not meet.
            way = d if (round(d.x, 2), round(d.y, 2), round(d.z, 2)) > (0, 0, 0) else -d; key = (round(way.x, 1), round(way.y, 1), round(way.z, 1)); off = a - way * a.dot(way)
            line = next((l for l in lines.setdefault(key, []) if (l["off"] - off).length < .035), None)
            if line is None: line = dict(off=off, way=way, lo=1e9, hi=-1e9); lines[key].append(line)
            for q in (a, b): line["lo"] = min(line["lo"], q.dot(line["way"])); line["hi"] = max(line["hi"], q.dot(line["way"]))
            found.append((p, a, n, into, line, min(deep, WIDE)))
    every = [l for k in lines.values() for l in k]; chain(every); pts, fs, c1, u1, u2, u3, u4, ns = [], [], [], [], [], [], [], []
    for p, a, n, into, line, wide in found:
        if line["long"] < LINE: continue
        way = line["way"]; own = (line["own"] * .618034) % 1 * .98 + .01
        for t in tris[p.index]:
            poly = [(vs[i], V(w)) for i, w in zip(t.vertices, ((1, 0, 0), (0, 1, 0), (0, 0, 1)))]; poly = clip(poly, lambda q: wide - (q - a).dot(into))
            if len(poly) < 3: continue
            l = t.loops; mix = lambda f, w: sum((V(f(i)) * k for i, k in zip(l, w)), V([0.] * len(f(l[0])))); k = len(pts); fs.append(tuple(range(k, k + len(poly))))
            for q, w in poly:
                normal = mix(lambda i: me.corner_normals[i].vector, w).normalized(); pts.append(q + n * LIFT); ns.append(normal); c1.extend(mix(lambda i: col[i].color, w)); u1.extend(mix(lambda i: uv[i].uv, w)); u2.extend(kind[l[0]].uv)
                u3 += (q.dot(way) * line["sign"] + line["add"], 1 - max(0., (q - a).dot(into))); u4 += (wide, 1 - own)
    if not fs: return None
    new = bpy.data.meshes.new(model.name + "_edges"); new.from_pydata(pts, [], fs); c = new.color_attributes.new("Color", "FLOAT_COLOR", "CORNER"); c.data.foreach_set("color", c1); new.color_attributes.active_color = c
    for name, u in (("UVMap", u1), ("Kind", u2), ("TimberPlace", u3), ("TimberSize", u4)): new.uv_layers.new(name=name).data.foreach_set("uv", u)
    new.polygons.foreach_set("use_smooth", [True] * len(fs)); new.normals_split_custom_set([tuple(q) for q in ns]); new.materials.append(me.materials[0]); out = bpy.data.objects.new(model.name + "_edges", new); bpy.context.scene.collection.objects.link(out)
    new.calc_loop_triangles(); print("EDGES", model.name, len(new.loop_triangles), "triangles on", len({l["own"] for l in every if l["long"] >= LINE}), "edges"); return out
