"""Yuna's short, wavy hair as solid pointed locks with curled ends, placed from the drawing. Strands are only painted on."""
from shapes import *
COLOUR = '9c9179'; C = np.array((0, -.022, 1.516)); S = np.array((.0850, .1010, .1140)); COUNT = [0]
def on_head(x, z, off, back=0.):      # the place in front of the head seen at (x, z); back pushes it round the side
    q = 1 - ((z - C[2]) / S[2]) ** 2 - (x / S[0]) ** 2; y = -math.sqrt(max(q, 0)) * S[1]; p = np.array((x, C[1] + y + back, z)); d = unit((p - C) / S ** 2); return p + d * off, d
def lock(name, line, out, width, thick=.40, root=.55, full=.35, point=.75, n=26, m=10, twist=0.):
    L = curve(line, n); f = np.linspace(0, 1, n); t = unit(np.gradient(L, axis=0)); O = curve(out, n) if np.ndim(out) == 2 else np.tile(out, (n, 1)); keep = unit(O[0] - (O[0] @ t[0]) * t[0]); turned_ = []
    for i in range(n): keep = unit(keep - (keep @ t[i]) * t[i]); want = unit(O[i] - (O[i] @ t[i]) * t[i]); keep = unit(keep + want * .25); turned_.append(keep)
    O = np.array(turned_); X = np.cross(t, O); a = np.radians(twist) * f[:, None]; X, O = X * np.cos(a) + O * np.sin(a), O * np.cos(a) - X * np.sin(a); w = width / 2 * np.where(f < full, root + (1 - root) * step(0, full, f), np.clip((1 - f) / (1 - full), 0, 1) ** point); w = np.maximum(w, .0004); rings, uv = [], []; COUNT[0] += 1; col = COUNT[0] % 7; way = 1 if COUNT[0] % 2 else -1
    for i in range(n):
        r = []
        for k in range(m): q = 2 * math.pi * k / m; c, s = math.cos(q), math.sin(q); r.append(L[i] + X[i] * c * w[i] + O[i] * math.copysign(abs(s) ** .8, s) * w[i] * thick * (1.2 if s > 0 else .7)); uv.append(((col + .5 + way * c * .46) / 8, .004 + .992 * f[i]))
        rings.append(r)
    v = [p for r in rings for p in r]; o = raw(name, v, [(i * m + k, i * m + (k + 1) % m, (i + 1) * m + (k + 1) % m, (i + 1) * m + k) for i in range(n - 1) for k in range(m)] + [tuple(range(m)), tuple(range((n - 1) * m, n * m))]); me = o.data; vi = np.empty(len(me.loops), np.int32); me.loops.foreach_get('vertex_index', vi); me.uv_layers.new(name='UVMap').data.foreach_set('uv', np.array(uv, np.float32)[vi].ravel())
    o.data.materials.append(bpy.data.materials.get('flat') or bpy.data.materials.new('flat')); return done(o, name, 'Head', COLOUR, 'hair', None, both=False)
# front view: (across, down, how far off the skin, how far round the side), width. Her right is negative
FRINGE = [([(.026, -.088, 1.608), (-.012, -.116, 1.594), (-.054, -.122, 1.560), (-.090, -.112, 1.528), (-.124, -.102, 1.514), (-.148, -.094, 1.526)], .042),
 ([(.018, 1.606, .003), (-.020, 1.584, .012), (-.052, 1.548, .017), (-.066, 1.510, .016), (-.058, 1.482, .010)], .036),
 ([(.018, 1.606, .003), (-.012, 1.584, .015), (-.030, 1.552, .020), (-.040, 1.522, .018), (-.028, 1.500, .010)], .022),
 ([(.020, 1.606, .004), (.004, 1.578, .014), (-.008, 1.548, .018), (-.024, 1.520, .016), (-.040, 1.506, .011)], .032),
 ([(.022, 1.606, .004), (.010, 1.576, .014), (.010, 1.545, .017), (.001, 1.514, .015), (-.018, 1.494, .009)], .036),
 ([(.024, 1.606, .004), (.028, 1.580, .015), (.034, 1.552, .018), (.026, 1.530, .015), (.010, 1.524, .010)], .018),
 ([(.026, 1.606, .004), (.044, 1.582, .012), (.054, 1.552, .015), (.050, 1.526, .013), (.040, 1.512, .009)], .030),
 ([(.026, 1.606, .003), (.054, 1.578, .012), (.072, 1.540, .015), (.076, 1.505, .014), (.064, 1.480, .010)], .034),
 ([(.026, -.088, 1.606), (.056, -.106, 1.588), (.080, -.104, 1.556), (.095, -.096, 1.526), (.112, -.092, 1.518)], .032)]
# beside the face, hanging free: (x, y, z), width, for her right; her left is the same with small changes
SIDES = [([(-.064, -.074, 1.560), (-.080, -.072, 1.520), (-.084, -.076, 1.480), (-.074, -.086, 1.452), (-.056, -.090, 1.446)], .032),
 ([(-.070, -.060, 1.560), (-.088, -.058, 1.515), (-.096, -.064, 1.472), (-.090, -.076, 1.440), (-.070, -.082, 1.424)], .040),
 ([(-.072, -.046, 1.560), (-.094, -.044, 1.510), (-.108, -.052, 1.468), (-.110, -.066, 1.440), (-.126, -.074, 1.436)], .040),
 ([(-.070, -.034, 1.550), (-.092, -.026, 1.500), (-.100, -.034, 1.455), (-.088, -.050, 1.424), (-.066, -.058, 1.416)], .042),
 ([(-.056, -.078, 1.572), (-.080, -.094, 1.540), (-.102, -.092, 1.506), (-.120, -.086, 1.482), (-.140, -.080, 1.490)], .032),
 ([(-.066, -.080, 1.548), (-.076, -.082, 1.512), (-.074, -.088, 1.484), (-.062, -.094, 1.468)], .020),
 ([(-.060, -.018, 1.540), (-.080, -.006, 1.480), (-.082, -.012, 1.430), (-.066, -.026, 1.404)], .044)]
def build():
    # a cap of hair under it all, so no skin shows
    n, m = 14, 32; G = []
    from mathutils.bvhtree import BVHTree
    with bpy.data.libraries.load(W + '/head.blend') as (a, b): b.objects = ['Face']
    f = b.objects[0]; skin = BVHTree.FromPolygons([v.co.copy() for v in f.data.vertices], [tuple(q.vertices) for q in f.data.polygons]); bpy.data.objects.remove(f)
    def over(p):      # just above the skin, wherever that is
        d = V(p - C).normalized(); hit = skin.ray_cast(V(C) + d * .3, -d, .3)[0]; r = max(np.linalg.norm(p - C), (hit - V(C)).length + .0025 if hit else 0); return C + np.array(d) * r
    for i in range(n):
        for j in range(m):
            a = 2 * math.pi * j / m; low = np.interp(abs(math.degrees(math.atan2(math.sin(a), math.cos(a)))), [0, 40, 62, 85, 110, 180], [71, 72, 80, 98, 122, 130]); t = math.radians(low) * (i + .02) / (n - 1); d = np.array((math.sin(t) * math.sin(a), -math.sin(t) * math.cos(a), math.cos(t))); G.append(over(C + d / np.linalg.norm(d / S) * (1.028 if i < n - 1 else 1.0)))
    o = raw('hair_cap', G, [(i * m + j, i * m + (j + 1) % m, (i + 1) * m + (j + 1) % m, (i + 1) * m + j) for i in range(n - 1) for j in range(m)]); me = o.data; vi = np.empty(len(me.loops), np.int32); me.loops.foreach_get('vertex_index', vi); uv = np.array([((7.05 + .9 * abs((j % 8) / 4 - 1)) / 8, .02 + .5 * i / n) for i in range(n) for j in range(m)], np.float32); me.uv_layers.new(name='UVMap').data.foreach_set('uv', uv[vi].ravel()); me.materials.append(bpy.data.materials.get('flat') or bpy.data.materials.new('flat')); done(o, 'hair_cap', 'Head', COLOUR, 'hair', None, both=False)
    for i, (pts, w) in enumerate(FRINGE):
        q = [on_head(*p) if p[2] < 1 else (np.array(p), unit(np.array(p) - C)) for p in pts]; lock(f'fringe{i}', [a for a, _ in q], [b for _, b in q], w, thick=.32, root=.40, full=.45, point=.70)
    for g, s in ((-1, 'r'), (1, 'l')):
        for i, (pts, w) in enumerate(SIDES):
            p = np.array(pts) * (1, 1, 1); p[:, 0] *= -g
            if g > 0: p[1:, 2] += (.006, -.004, .008, 0, -.006, .003, 0)[i]; p[-1, 0] -= .03 * (i == 4)      # not a mirror image
            lock(f'side{i}_{s}', p, unit(p - (0, -.01, 1.50) + np.array((g * .02, -.02, 0))), w, thick=.42, root=.25, full=.50, point=.62, twist=18 * g)
