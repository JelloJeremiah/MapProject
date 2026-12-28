# Puts the built face, ears and neck on the figure, under its own sculpted hair.
import sys, os; sys.path.append(os.path.dirname(os.path.abspath(__file__))); from common import *
import bmesh
C = settings(); F_, J = C['face'], C['joints']
bpy.ops.wm.open_mainfile(filepath=W + '/sculpt.blend'); s = bpy.context.scene; o = bpy.data.objects['Sculpt']
if C.get('swell'):      # rounds out shapes the sculptor made flatter than the drawing: [x, y, z, radius, how far x, y, z]
    P = points(o); move = np.zeros_like(P)
    for x, y, z, r, *far in C['swell']: move += np.exp(-(((P - (x, y, z)) / r) ** 2).sum(1))[:, None] * far
    o.data.vertices.foreach_set('co', (P + move).ravel()); o.data.update()
with bpy.data.libraries.load(KIT + '/base/face.blend') as (a, b): b.objects = ['Face', 'Body']
F, N = b.objects; F.name = 'Face'; N.name = 'Neck'
for q in (F, N): s.collection.objects.link(q)
sm = lambda a, b, x: float(smooth_step(a, b, x))
# ---- first in the kit's own head, where the adult proportions and the eyepatch are worked out
TY = -.0865
def T(p, neck=False): k = .485 + (.14 * min((1.545 - p.z) / .05, 1) if neck and p.z < 1.545 else 0); return Vector((p.x * k, (p.y + .0705) * .60 + TY, (p.z - 1.629) * .57 + .3915))
def grown(c):      # smaller eyes, longer and leaner lower face, squarer chin, wider mouth, smaller ears
    x, y, z = c; g = 1 if x >= 0 else -1; x = abs(x)
    if y < -.035:
        w = 1 - sm(.9, 2.6, ((x - .0225) / .0170) ** 2 + ((z - .3915) / .0115) ** 2); x = .0225 + (x - .0225) * (1 - .09 * w); z = .3915 + (z - .3915) * (1 - .17 * w)
        if y < -.05: x *= 1 + .22 * math.exp(-((z - .3562) / .0055) ** 2) * (1 - sm(.014, .030, x))
        y -= .0014 * math.exp(-(x / .0045) ** 2 - ((z - .3835) / .0060) ** 2)
    e = sm(.0410, .0440, x)
    if z < .402: z = .388 + (z - .388) * (1 - .12 * e); y = -.021 + (y + .021) * (1 - .10 * e)
    if z < .3895:
        q = (.3895 - z) / (.3895 - .3352); z = .3895 - (.3895 - z) * 1.11
        if e < 1: x *= 1 - .050 * math.sin(math.pi * min(1, q * 1.05)) * (1 - e); x *= 1 + .20 * sm(.80, .97, q) * (1 - sm(.010, .022, x))
    return Vector((g * x, y, z))
keys = F.data.shape_keys.key_blocks; age = F_['mature']; names = [m.name for m in F.data.materials]; key = dict(EyeIris='iris', Eyeline='line', Eyelash='line', FaceBrow='brow', Face_00='skin', EyeWhite='white', Highlight='high', FaceMouth='mouth'); kind = [next((v for q, v in key.items() if q in n), 'high') for n in names]
brow = {v for q in F.data.polygons if kind[q.material_index] == 'brow' for v in q.vertices}
for kb in keys:
    for i, d in enumerate(kb.data):
        c = T(d.co)
        if abs(c.x) > .0425 and c.z < .402: c.x = math.copysign(.0425 + (abs(c.x) - .0425) * .62, c.x)
        c0 = c.copy()
        g = grown(c); c0.z -= .0112 * (i in brow)
        if i in brow: g.z = .3985 + (g.z - .4097) * 1.22; g.y -= .0006
        d.co = c0.lerp(g, age)
for v, d in zip(F.data.vertices, keys[0].data): v.co = d.co.copy()
for v in N.data.vertices: v.co = T(v.co, True)
skin_i = kind.index('skin'); look = {'Fcl_EYE_Close_L': F_['lids'], 'Fcl_EYE_Close_R': F_['lids'], 'Fcl_MTH_Close': 1., 'Fcl_BRW_Sorrow': .25, **F_.get('look', {})}
for k in keys[1:]: k.value = look.get(k.name, 0)
chin = min(d.co.z for i, d in enumerate(keys[0].data) if abs(d.co.x) < .006 and d.co.y < -.05)
# ---- then stretched to this character's own measurements
AX, KX, KZ = J['head'][1] if 0 else F_['front_y'] + .0560, F_['half_width'] / .0465, (F_['eye_z'] - F_['chin_z']) / (.3915 - chin); KY = (KX + KZ) / 2; CX = F_.get('middle_x', 0)
fit = lambda c: Vector((c.x * KX + CX, F_['front_y'] + (c.y + .0850) * KY, F_['eye_z'] + (c.z - .3915) * KZ)); back = lambda c: Vector(((c.x - CX) / KX, (c.y - F_['front_y']) / KY - .0850, (c.z - F_['eye_z']) / KZ + .3915)); print('LOOK face stretched', round(KX, 3), round(KY, 3), round(KZ, 3))
def mat(name, image=None, colour=None, alpha=False):
    m = bpy.data.materials.new(name); m.use_nodes = True; b = m.node_tree.nodes['Principled BSDF']; m.use_backface_culling = False
    if image:
        n = m.node_tree.nodes.new('ShaderNodeTexImage'); n.image = bpy.data.images.load(f'{W}/face_{image}.png'); n.image.pack(); m.node_tree.links.new(n.outputs[0], b.inputs['Base Color'])
        if alpha: m.node_tree.links.new(n.outputs[1], b.inputs['Alpha']); m.surface_render_method = 'BLENDED'
        m.node_tree.nodes.active = n
    else: c = (*[((v / 255 + .055) / 1.055) ** 2.4 for v in colour], 1); b.inputs['Base Color'].default_value = c; m.diffuse_color = c
    return m
for i, k in enumerate(kind): F.data.materials[i] = mat('Face_' + k, 'white' if k == 'high' else k, alpha=k in ('iris', 'line', 'brow'))
N.data.materials.clear(); N.data.materials.append(mat('NeckSkin', colour=C['colours']['skin']))
for q in N.data.polygons: q.material_index = 0; q.use_smooth = True
patch = {None: 0, 'left': 1, 'right': -1}[F_['eyepatch']]
b = bmesh.new(); b.from_mesh(F.data); b.verts.ensure_lookup_table(); mid = lambda f: sum((keys[0].data[v.index].co for v in f.verts), Vector()) / len(f.verts)
def hidden(f):
    c = mid(f); k = kind[f.material_index]
    return k == 'high' or (k == 'skin' and c.y > .018 and c.z > .35) or (patch * c.x > 0 and k in ('line', 'brow'))
bmesh.ops.delete(b, geom=[f for f in b.faces if hidden(f)], context='FACES'); b.to_mesh(F.data); b.free()
for f in F.data.polygons: f.use_smooth = True
keys = F.data.shape_keys.key_blocks
def surface(ob, only=None): ev = ob.evaluated_get(bpy.context.evaluated_depsgraph_get()).to_mesh(); return BVHTree.FromPolygons([v.co for v in ev.vertices], [tuple(p.vertices) for p in ev.polygons if only is None or p.material_index == only])
def add(name, V, Fc, m):
    q = bpy.data.meshes.new(name); q.from_pydata([tuple(v) for v in V], [], Fc); ob = bpy.data.objects.new(name, q); s.collection.objects.link(ob); q.materials.append(m); x = bmesh.new(); x.from_mesh(q); bmesh.ops.recalc_face_normals(x, faces=x.faces); x.to_mesh(q); x.free()
    for g in q.polygons: g.use_smooth = True
    return ob
extra = []
if patch:
    skin = surface(F, skin_i); c0 = np.array((patch * .0212, .3897)); S = []
    for x in np.linspace(.0050, .0385, 34):
        for z in np.linspace(.372, .404, 32):
            h = skin.ray_cast(Vector((patch * x, -1, z)), Vector((0, 1, 0)))
            if h[0]: S.append(h[0])
    S = np.array(S); G = lambda x, z: np.stack([np.ones_like(x), x, z - .388, x * x, x * (z - .388), (z - .388) ** 2], -1); w = np.ones(len(S))
    for _ in range(15): K_ = np.linalg.lstsq(G(S[:, 0], S[:, 2]) * w[:, None], S[:, 1] * w, rcond=None)[0]; r = S[:, 1] - G(S[:, 0], S[:, 2]) @ K_; w = np.where(r < 0, 2.5, 1 / (1 + (r / .0012) ** 2))
    base = lambda x, z: float(G(np.array(float(x)), np.array(float(z))) @ K_); gap = max(0, -r.min() - .0004); out = np.array([(-60, 34), (-30, 57), (8, 63), (44, 59), (64, 30), (62, -2), (47, -35), (8, -60), (-36, -46), (-62, -6)], float) * .000232 * (-patch, 1); n = len(out); ol = []
    for i in range(n):
        p, q, u, d = (out[(i + j) % n] for j in (-1, 0, 1, 2))
        for t in np.linspace(0, 1, 7, endpoint=False): ol.append(.5 * (2 * q + (u - p) * t + (2 * p - 5 * q + 4 * u - d) * t * t + (3 * q - p - 3 * u + d) * t ** 3))
    M = len(ol); dome = lambda q: .0012 + gap + .0022 * (1 - q * q); RR = [0, .25, .5, .7, .82, .88, .93, 1.0, 1.03, 1.0]; HH = [dome(0), dome(.25), dome(.5), dome(.7), dome(.82), dome(.86) + .0001, dome(.88) + .0006, dome(.95) + .0005, .0005, -.0016]; V = []; Fc = []
    for q, hh in zip(RR, HH):
        for p in ol: x, z = c0 + p * max(q, .001); V.append((x, base(x, z) - hh, z))
    for i in range(len(RR) - 1):
        for j in range(M): Fc.append((i * M + j, i * M + (j + 1) % M, (i + 1) * M + (j + 1) % M, (i + 1) * M + j))
    col = C['colours'].get('eyepatch', [52, 47, 54]); leather = mat('Patch', colour=col); extra.append(add('Eyepatch', V, Fc, leather)); pts = []; nor = []
    for t in np.linspace(0, 1, 26):
        z = .3835 - .0170 * t; th = patch * math.radians(43 + 59 * t); d = Vector((math.sin(th), -math.cos(th), 0)); c = Vector((0, -.030, z)); h = skin.ray_cast(c + d * .2, -d)
        if h[0]: pts.append(h[0] + d * .0009); nor.append(d)
    for _ in range(60): pts = [pts[0]] + [(pts[i - 1] + pts[i] * 2 + pts[i + 1]) / 4 for i in range(1, len(pts) - 1)] + [pts[-1]]
    V = []; Fc = []; k = len(pts)
    for i in range(k):
        t = (pts[min(i + 1, k - 1)] - pts[max(i - 1, 0)]).normalized(); u = t.cross(nor[i]).normalized()
        for a, c in ((-1, -1), (-1, 1), (1, 1), (1, -1)): V.append(pts[i] + u * a * .0013 + nor[i] * c * .0004)
    for i in range(k - 1):
        for j in range(4): Fc.append((i * 4 + j, i * 4 + (j + 1) % 4, i * 4 + 4 + (j + 1) % 4, i * 4 + 4 + j))
    extra.append(add('Strap', V, Fc, leather))
for ob in [F, N] + extra:
    for v in ob.data.vertices: v.co = fit(v.co)
    for kb in (ob.data.shape_keys.key_blocks if ob.data.shape_keys else []):
        for d in kb.data: d.co = fit(d.co)
# a skull taller or wider than the sculpted hood, hat or hair is drawn in until it fits underneath
shell = surface(o); heart = Vector((CX, F_['front_y'] + .055 * KY, F_['eye_z'] + .010 * KZ)); pull = np.ones(len(F.data.vertices))
for i, v in enumerate(F.data.vertices):
    d = v.co - heart; w = sm(F_['eye_z'] + .016 * KZ, F_['eye_z'] + .034 * KZ, v.co.z)
    if w > 0 and d.length > .01 and F_.get('fit_skull', True):
        u = d.normalized(); h = shell.ray_cast(heart + u * .4, -u)
        if h[0]: pull[i] = 1 - w * (1 - min(1, ((h[0] - heart).length - .0035) / d.length))
E_ = edges(F)
for _ in range(12):      # smoothly, and never further out than needed
    a = np.zeros(len(pull)); c = np.zeros(len(pull)); np.add.at(a, E_[:, 0], pull[E_[:, 1]]); np.add.at(a, E_[:, 1], pull[E_[:, 0]]); np.add.at(c, E_.ravel(), 1); pull = np.minimum(pull, a / np.maximum(c, 1))
for data in [F.data.vertices] + [k.data for k in F.data.shape_keys.key_blocks]:
    for i, v in enumerate(data): v.co = heart + (v.co - heart) * pull[i]
print('LOOK skull drawn in to', round(float(pull.min()), 3))
b = bmesh.new(); b.from_mesh(N.data); lim = lambda c: c.y > F_['front_y'] + .075 * KY and c.z > F_['chin_z'] + .006 or c.z < C['neck_from'] or c.z > F_['chin_z'] + .045 * KZ or abs(c.x - CX) > .036 * KX and c.z < F_['chin_z'] + .006
bmesh.ops.delete(b, geom=[f for f in b.faces if lim(f.calc_center_median())], context='FACES'); b.to_mesh(N.data); b.free()
# ---- clear away the sculpted face, ears and neck; hair, hats and collars stay
P = points(o); E = edges(o); col = point_colours(o, pixels(colour_image(o))); hair, skin_c = [shade(np.array(C['colours'][k]) / 255) for k in ('hair', 'skin')]; tone = shade(col); x, y, z = P.T
sculpt_skin = np.array(C.get('sculpt_skin', C['colours']['skin'])) / 255; skin_c = shade(sculpt_skin); dh, ds = np.linalg.norm(tone - hair, axis=1), np.linalg.norm(tone - skin_c, axis=1)
near_z = (z > C['neck_from'] - .01) & (z < F_['eye_z'] + .06 * KZ) & (np.abs(x - CX) < F_['half_width'] * 1.35); f_tree, n_tree = surface(F, skin_i), surface(N); gone = np.zeros(len(P), bool); far = np.full(len(P), 9.); infront = np.zeros(len(P))
for i in np.nonzero(near_z)[0]:
    p = Vector(P[i]); a = f_tree.find_nearest(p); c = n_tree.find_nearest(p); far[i] = min(a[3] if a[0] else 9, c[3] if c[0] else 9); h = f_tree.ray_cast(Vector((p.x, -1, p.z)), Vector((0, 1, 0))); infront[i] = (h[0].y - p.y) if h[0] else -9
oval = near_z & (((x - CX) / (F_['half_width'] * .86)) ** 2 + ((z - F_['eye_z'] + .010 * KZ) / (.052 * KZ)) ** 2 < 1) & (y < F_['front_y'] + .05)
skinny = (ds < dh * F_.get('skin_bias', 1.0)) & ((z < F_['eye_z'] + .012 * KZ) | (np.linalg.norm((tone - skin_c)[:, :3], axis=1) < .050)); gone |= near_z & (far < .014) & skinny & (z > F_['chin_z'] - .035); gone |= oval & (infront < .010) & (infront > -.030) & skinny; band = oval & ~skinny & (z > F_['eye_z'] + .016 * KZ); gone |= oval & ~band & (infront <= .0005) & (infront > -.030)
gone |= oval & (infront < .006) & (infront > -9) & (np.abs(x - CX) < F_['half_width'] * .62) & (z < F_['eye_z'] + .012 * KZ)       # painted eyes, brows and lips, whatever their color
gone |= near_z & (far < .032) & skinny & (ds < .07) & (z > F_['chin_z'] - .010) & (z < F_['eye_z'] + .03 * KZ) & (np.abs(x - CX) < F_['half_width'] * 1.1)      # cheeks deep inside a hood
gone &= y < F_['front_y'] + .072 * KY       # the nape belongs to the hair and collar
# a headband, hat brim or fringe lying on the forehead is moved to sit just in front of the new skin
push = band & ~gone & (infront < .0022) & (infront > -.030); P[push, 1] -= .0022 - infront[push]; o.data.vertices.foreach_set('co', P.ravel()); y = P[:, 1]
for k, v in (('keep', False), ('cut', True)):
    for q in C[k]: gone[(x > q[0]) & (x < q[1]) & (y > q[2]) & (y < q[3]) & (z > q[4]) & (z < q[5])] = v
bm = bmesh.new(); bm.from_mesh(o.data); bm.verts.ensure_lookup_table(); kill = [f for f in bm.faces if sum(gone[v.index] for v in f.verts) >= 2]; print('LOOK cleared', len(kill), 'of', len(bm.faces)); bmesh.ops.delete(bm, geom=kill, context='FACES'); seen = set(); n = 0
for f0 in list(bm.faces):      # scraps left hanging near the face
    if f0 in seen: continue
    q = [f0]; seen.add(f0); g = [f0]
    while q:
        for e in q.pop().edges:
            for k in e.link_faces:
                if k not in seen: seen.add(k); q.append(k); g.append(k)
    c = sum((f.calc_center_median() for f in g), Vector()) / len(g)
    if len(g) < (600 if c.z < F_['eye_z'] + .012 * KZ or c.z > F_['eye_z'] + .05 * KZ else 90): bmesh.ops.delete(bm, geom=g, context='FACES'); n += 1
bmesh.ops.delete(bm, geom=[v for v in bm.verts if not v.link_faces], context='VERTS'); rim = [v for v in bm.verts if any(e.is_boundary for e in v.link_edges) and v.co.z > C['neck_from']]
for _ in range(40):
    new = {}
    for v in rim:
        q = [e.other_vert(v).co for e in v.link_edges if e.is_boundary]
        if len(q) == 2: new[v] = v.co * .5 + (q[0] + q[1]) * .25
    for v, c in new.items(): v.co = c
bm.to_mesh(o.data); bm.free(); print('LOOK scraps dropped', n)
# hair inside the new face would poke through it when he turns, so tuck it back
H = F_['head_scale']
if H != 1:
    y0 = F_['front_y'] + .055; z0 = F_['chin_z'] + .004
    for ob in [o, F, N] + extra:
        def small(c): w = sm(F_['chin_z'] + .016, F_['chin_z'] + .033, c.z) if ob in (o, N) else 1; return c.lerp(Vector((CX + (c.x - CX) * H, y0 + (c.y - y0) * H, z0 + (c.z - z0) * H + .0035)), w)
        for v in ob.data.vertices: v.co = small(v.co)
        for kb in (ob.data.shape_keys.key_blocks if ob.data.shape_keys else []):
            for d in kb.data: d.co = small(d.co)
s['face_middle'] = [CX, F_['front_y'] + .0735 * KY, F_['eye_z'] - .0065 * KZ]
bpy.ops.wm.save_as_mainfile(filepath=W + '/head.blend')
for n, a in (('0', 0), ('1', 40), ('2', -40), ('3', 90), ('4', 180), ('5', -90)): camera_shot('n_' + n, (0, 0, .40), a, .22, (640, 640))
