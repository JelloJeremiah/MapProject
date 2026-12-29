"""Beatrice's hair as solid, pointed locks, each placed by hand from the drawing. It reads her finished body and
writes the finished one to characters/beatrice, with separate clothes (clothes.py). Run after "make.py build beatrice", redraw.py
and gear.py: blender -b --factory-startup --python-exit-code 1 -P solid_hair.py -- <game folder>
Positions are read off the drawing's own views, 760 dots to a view: see at_() below. Figure space: x her left, y backward, z up."""
import sys, os, math, shutil
if 'yes-the-old-one' not in sys.argv: raise SystemExit('This made Beatrice\'s former outfit and would bring it back. Her clothes now come from build/: python tools/character_kit/make.py outfit beatrice')
GAME = sys.argv[sys.argv.index('--') + 1].replace('\\', '/'); HERE_ = GAME + '/art/characters/beatrice'; sys.argv = ['x', '--', HERE_]; sys.path.append(GAME + '/tools/character_kit/blender')
from common import *
from mathutils.kdtree import KDTree
import bmesh
lerp = lambda a, b, t: a + (b - a) * t; unit = lambda a: a / np.maximum(np.linalg.norm(a, axis=-1, keepdims=True), 1e-9)
DOT = .000421      # one dot of the drawing
def at_(front=None, back=None, side=0, z=0): return np.array(((front - 328) * DOT if front is not None else (440 - back) * DOT, -.135 + side * DOT, .4965 - z * DOT))
OUT = GAME + '/characters/beatrice'; os.makedirs(OUT, exist_ok=True)
CENTRE, SIZE = np.array((0, -.018, .360)), np.array((.0565, .0670, .0745))      # the head under the hair
TIE = at_(back=454, side=408, z=196)
# the ponytail is one heavy mass. Its outline at each height: from the side view its front and back, from the back view its left and right
MASS = np.array([(85,490,530,392,425),(100,455,570,350,466),(150,436,592,296,486),(200,440,604,276,478),(250,444,610,268,466),(300,448,602,268,454),(350,458,588,274,446),(400,446,592,266,444),(450,442,606,250,444),(500,450,610,244,438),(550,472,608,246,432),(600,508,600,276,414),(640,540,565,330,370)], float)
# the mass is carved into locks that share their edges: from which side to which (0 back, 90 her left, 180 front), how far down they stay together, then
# the point in the drawing (back view, side view, down) and which way the point looks (outward, up)
CARVED = [(-180,-140,470,(432,482,592),(.1,-1)), (-140,-105,485,(430,512,644),(.35,-1)), (-105,-70,455,(436,548,606),(.3,-1)), (-70,-32,525,(406,570,704),(.0,-1)), (-32,0,505,(352,604,672),(.35,-1)), (0,30,480,(322,668,622),(1,.1)),
 (30,62,490,(228,556,642),(.6,-.8)), (62,95,320,(118,562,490),(1,.45)), (95,135,475,(252,505,634),(.5,-1)), (135,180,465,(332,480,622),(.1,-1))]
# big flicks that grow out of it: side, how far down they start, point, which way it looks, width
FLICKS = [(52,112,(204,632,206),(1,.25),92), (16,112,(296,692,214),(1,.35),92), (58,284,(160,606,434),(1,.45),92), (14,300,(268,696,452),(1,.5),98), (-34,205,(398,626,372),(.8,-.5),78)]
# the flames that stand up from the tie: back view across, side view deep, down
FLAMES = [([(455,412,185),(450,425,130),(420,446,88),(384,472,55),(369,486,12)], 120), ([(458,406,185),(488,392,140),(504,384,98),(474,396,48)], 96), ([(452,415,185),(420,462,112),(372,536,92),(338,582,104),(318,614,86)], 120), ([(458,410,188),(508,436,146),(516,452,108),(470,448,72),(436,452,58)], 100)]
# from the front view across, how far it stands off the forehead, down: wide wedges
FRINGE = [([(258,0,262),(242,0,310),(228,0,355),(218,0,396)], 88), ([(390,0,262),(418,0,310),(440,0,355),(452,0,398)], 88), ([(284,0,262),(274,0,300),(274,0,338),(286,0,378)], 80), ([(362,0,262),(378,0,300),(400,0,336),(428,0,368)], 82), ([(320,0,262),(322,0,310),(338,0,365),(366,0,414)], 100)]
# the hairline at the temple and before the ear: from the side view, lying flat on the skin
TEMPLE = [([(180,272),(187,305),(194,338),(199,366)], 34), ([(192,272),(202,318),(210,366),(214,410)], 44), ([(214,272),(226,318),(236,362),(240,404)], 46), ([(238,275),(256,312),(272,342),(284,372)], 50), ([(204,268),(214,300),(226,330),(240,352)], 40)]
# the wings beside her face, which flare out past the headset: how far from the middle, side view deep, down; width; until where they lie on the skin, and where they are free
SIDES = [([(118,205,264),(126,208,330),(122,210,390),(108,216,440),(94,228,478)], 84, .45, 1.), ([(122,225,262),(138,230,330),(154,246,388),(192,262,428),(243,272,440)], 112, .08, .4), ([(125,235,262),(142,240,318),(162,256,366),(200,274,402),(240,285,396)], 108, .08, .4),
 ([(120,246,270),(148,250,290),(174,258,312),(206,268,346)], 72, .05, .6), ([(125,248,280),(148,280,320),(172,312,348),(184,352,386)], 80, .08, .35), ([(125,232,300),(144,242,380),(164,254,432),(166,264,462)], 62, .08, .4)]

bpy.ops.wm.open_mainfile(filepath=W + '/rigged.blend'); s = bpy.context.scene; arm = bpy.data.objects['Armature']; body = bpy.data.objects['Body']; face = bpy.data.objects['Face']; J = settings()['joints']
at = {b.name: np.array(b.matrix_local.translation) for b in arm.data.bones}; K = (at['Head'][2] - at['foot_l'][2]) / (J['head'][2] - J['ankle'][2]); PV = np.array(J['pelvis'], float)
G = lambda p: at['pelvis'] + (np.asarray(p, float) - PV) * K; F = lambda p: (np.asarray(p, float) - at['pelvis']) / K + PV
# ---- take the sculpted hair off, and everything on it: goggles, headset and collar are modeled new. The sculpt's own colours tell them apart best
with bpy.data.libraries.load(W + '/head.blend') as (a, b): b.objects = ['Sculpt']
raw = b.objects[0]; s.collection.objects.link(raw); rp = points(raw); rc = shade(point_colours(raw, pixels(colour_image(raw)))); tree = KDTree(len(rp)); [tree.insert(p, i) for i, p in enumerate(rp)]; tree.balance()
p = F(points(body)); x, y, z = p.T; near = np.array([tree.find(q)[1] for q in p]); c = rc[near]; names = {g.index: g.name for g in body.vertex_groups}; head, tail = np.zeros(len(p)), np.zeros(len(p))
for v in body.data.vertices:
    for g in v.groups:
        n = names[g.group]
        if n in ('Head', 'neck_01'): head[v.index] += g.weight
        if n.startswith('ponytail'): tail[v.index] += g.weight
lining = np.zeros(len(p), np.int32); body.data.attributes['lining'].data.foreach_get('value', lining); tagged = np.zeros(len(p), np.int32); body.data.attributes['tail'].data.foreach_get('value', tagged)
E_ = edges(body)
gone = (head > .4) & (z > .283) & ~((z < .305) & (y < -.035) & (np.abs(x) < np.where(z > .262, .020, .040)) & (c[:, 0] < .357)) | (c[:, 0] < .357) & (c[:, 3] < .105) & (z > .262) & (z < .31) & (np.abs(x) > .024) & (np.hypot(x, y) < .062) & (y > -.075) | (tagged > 0) | (tail > .05) | (lining == 1) | (lining == 2) & (z > .196) | (head > .4) & (z > .43)
E_ = edges(body); lab = pieces(E_, ~gone); ids, ct = np.unique(lab[~gone], return_counts=True); gone |= np.isin(lab, ids[ct < 90]) & (z > .19) & ((y > -.03) | (z > .30))
# tufts of hair that lie on the collar become fleece
paint = pixels(bpy.data.images.load(W + '/paint.png')); pc = shade(point_colours(body, paint)); old_hair = (c[:, 0] > .357) & (c[:, 0] < .393) & (c[:, 2] > .235) & (z > .16) & (x > .035) & (y > -.035) & (head < .5); gone |= old_hair & (lining == 0); tuft = ~gone & (z > .15) & (z < .30) & (y > -.03) & (np.abs(x) < .088) & (lining == 0) & (np.linalg.norm(pc[:, :3] - shade(np.array((204, 172, 135)) / 255)[:3], axis=1) < .05)
uv = body.data.uv_layers[0].data; wool = np.nonzero(~gone & ~tuft & (z > .20) & (z < .25) & (y > .02) & (x > .05) & (np.linalg.norm(pc[:, :3] - shade(np.array((184, 175, 167)) / 255)[:3], axis=1) < .02))[0]; first = {}
for l in body.data.loops: first.setdefault(l.vertex_index, l.index)
wt = KDTree(len(wool)); [wt.insert(p[i], int(i)) for i in wool]; wt.balance()
for f in body.data.polygons:
    if all(tuft[i] for i in f.vertices): 
        q = tuple(uv[first[wt.find(p[f.vertices[0]])[1]]].uv)
        for l in f.loop_indices: uv[l].uv = q
BC = lambda f, q: np.linalg.lstsq(np.vstack([np.array([p[i] for i in f.vertices]).T, np.ones(len(f.vertices))]), np.r_[q, 1], rcond=None)[0]
old = BVHTree.FromPolygons([tuple(q) for q in p], [tuple(q.vertices) for q in body.data.polygons]); H_, W_ = paint.shape[:2]; wool_like = lambda c_: np.linalg.norm(shade(c_)[:3] - shade(np.array((184, 175, 167)) / 255)[:3]) < .045 and c_.mean() > .4
AN, ZN = np.radians(np.linspace(34, 118, 64)), np.linspace(.17, .30, 80); rr = np.full((64, 80), np.nan); cc = np.zeros((64, 80, 3))
for i, a in enumerate(AN):
    for j, zz in enumerate(ZN):
        d = Vector((-math.sin(a), math.cos(a), 0)); h = old.ray_cast(d * .3 + Vector((0, 0, zz)), -d, .29)
        if h[0]:
            f = body.data.polygons[h[2]]; w = BC(f, np.array(h[0])); t = sum(np.array(uv[l].uv) * k for l, k in zip(f.loop_indices, w)); col = paint[int(t[1] * H_) % H_, int(t[0] * W_) % W_, :3]
            if wool_like(col): rr[i, j] = math.hypot(h[0].x, h[0].y); cc[i, j] = col
have = [i for i in range(64) if np.isfinite(rr[i]).sum() > 8]; ROWS = 24; prof, cols, lo_, hi_ = [], [], [], []
for i in have:
    k = np.nonzero(np.isfinite(rr[i]))[0]; a, b = np.percentile(k, 4), np.percentile(k, 97); q = np.linspace(a, b, ROWS); prof.append(np.interp(q, k, rr[i][k])); cols.append(np.stack([np.interp(np.linspace(a, b, 128), k, cc[i][k, c_]) for c_ in range(3)], -1)); lo_.append(np.interp(a, np.arange(80), ZN)); hi_.append(np.interp(b, np.arange(80), ZN))
def even(a, n):
    a = np.array(a, float)
    for _ in range(n): e = np.concatenate([a[:1], a, a[-1:]]); a = .25 * e[:-2] + .5 * a + .25 * e[2:]
    return a
prof, lo_, hi_, cols, KA = even(even(prof, 16).T, 2).T, even(lo_, 14), even(hi_, 14), np.array(cols), np.degrees(AN[have]); print('LOOK collar', len(have), 'slices, low', lo_[[0, -1]].round(3), 'high', hi_[[0, -1]].round(3), 'out', prof[0, [0, 12, 23]].round(3), 'angles', KA[[0, -1]].round())
turn, reach_ = np.degrees(np.arctan2(x, y)), np.hypot(x, y)
for i in np.nonzero((x > 0) & (y > -.05) & (z > .13) & (z < .31) & ~gone)[0]:      # her other side says how far out the jacket really goes
    a = math.radians(max(turn[i], 34)); d = Vector((-math.sin(a), math.cos(a), 0)); h = old.ray_cast(d * .32 + Vector((0, 0, z[i])), -d, .31)[0]
    if reach_[i] > (math.hypot(h.x, h.y) if h else .04) + .010: gone[i] = True
lab = pieces(E_, ~gone); ids, ct = np.unique(lab[~gone], return_counts=True); gone |= np.isin(lab, ids[ct < 400]) & (z > .14) & ((y > -.03) | (np.abs(x) > .06))
green = pc[:, 1] > pc[:, 0] * 1.03; melted = (np.abs(x) < .044) & (z > -.009) & (z < .060) & (y < -.055) & (y > -.135) | ((np.abs(x) < .038) | green & (np.abs(x) < .060)) & (z >= .056) & (z < .192) & (y < -.045) & (y > -.135) | (np.abs(x) < .049) & (z > .026) & (z < .064) & (y < -.066) & (y > -.099); gone |= melted      # the belt's stars had melted together: a new front and buckle go here
print('LOOK sculpted hair removed', int(gone.sum()), 'tufts', int(tuft.sum())); light = point_colours(body, paint).mean(1); JA = settings()['joints']; el_, wr_ = np.array(JA['elbow']), np.array(JA['wrist']); along = (np.stack([np.abs(x), y, z], 1) - wr_) @ unit(wr_ - el_)
brown = pc[:, 0] - pc[:, 2] > .20; legs_ = (z < -.0600) & (np.abs(x) < .20); gloves = (along > -.016) & (np.abs(x) > .18) & (z > -.12); mask_ = (np.abs(x) < .048) & (z > .186) & (z < .275 - .0135 * smooth_step(.014, .024, np.abs(x))) & (y < -.040) & (light < .40)
mask_[E_[mask_[E_].any(1)].ravel()] = True; stay = legs_ | gloves | mask_; lab = pieces(E_, stay); ids, ct = np.unique(lab[stay], return_counts=True); stay &= np.isin(lab, ids[ct > 150]); sa = body.data.attributes.new('stay', 'INT', 'POINT'); sa.data.foreach_set('value', stay.astype(np.int32)); sa = body.data.attributes.new('tan', 'INT', 'POINT'); sa.data.foreach_set('value', (brown & (z > -.105) & (z < -.05) & (np.abs(x) < .085)).astype(np.int32)); print('LOOK stays', int(legs_.sum()), int(gloves.sum()), int(mask_.sum()))
bm = bmesh.new(); bm.from_mesh(body.data); bm.verts.ensure_lookup_table(); turn = np.degrees(np.arctan2(x, y)); q_ = np.maximum(np.abs(turn), KA[0]); reach_ = np.hypot(x, y); gone |= (turn > -80) & (turn < 93) & (z > np.interp(q_, KA, lo_) + .006) & (z < .31) & (reach_ > .02) & (reach_ < np.interp(q_, KA, prof[:, 0]) + np.where(z > np.interp(q_, KA, lo_) + .014, .028, .014)); gone |= tuft & (z > .15); gone |= (z > .240) & (z < .30) & (np.abs(x) > .058) & (y > -.045); bmesh.ops.delete(bm, geom=[bm.verts[i] for i in np.nonzero(gone)[0]], context='VERTS'); here = lambda v: (lambda q: .13 < q[2] < .31 and q[1] > -.085)(F(v.co)); lay = bm.loops.layers.uv.active
# small holes are closed with the cloth beside them, and torn edges are drawn smooth
rims = [e for e in bm.edges if e.is_boundary and here(e.verts[0])]; old_faces = set(bm.faces); bmesh.ops.holes_fill(bm, edges=rims, sides=0); fresh = [f for f in bm.faces if f not in old_faces]
for f in fresh:
    side_ = next((l for v in f.verts for l in v.link_loops if l.face in old_faces), None); f.smooth = True
    for l in f.loops:
        if side_: l[lay].uv = side_[lay].uv
bmesh.ops.triangulate(bm, faces=fresh)
under = [f for f in bm.faces if f not in old_faces and any((lambda q: q[2] > .222 and q[1] > -.05 and abs(q[0]) > .03)(F(v.co)) for v in f.verts) and max(F(v.co)[1] for v in f.verts) > .012]      # the new collar covers these, and they would poke through the leather
print('LOOK patches under the collar removed', len(under), 'of', sum(f not in old_faces for f in bm.faces)); bmesh.ops.delete(bm, geom=under, context='FACES')
for _ in range(14):
    to = {}
    for v in bm.verts:
        nb = [e.other_vert(v) for e in v.link_edges if e.is_boundary]
        if len(nb) == 2 and here(v): to[v] = v.co * .5 + (nb[0].co + nb[1].co) * .25
    for v, q in to.items(): v.co = q
def horn(v): q = F(v.co); return smooth_step(.066, .080, abs(q[0])) * smooth_step(.196, .210, q[2]) * (1 - smooth_step(.285, .30, q[2])) * smooth_step(-.075, -.055, q[1])
soft = [(v, float(horn(v))) for v in bm.verts]; soft = [(v, w) for v, w in soft if w > .01]
for _ in range(14):
    to = [(v, v.co.lerp(sum((e.other_vert(v).co for e in v.link_edges), Vector()) / len(v.link_edges), .5 * w)) for v, w in soft if v.link_edges]
    for v, q in to: v.co = q
# the old hair had spoiled her left shoulder, so it becomes a mirror image of her right one
dl = bm.verts.layers.deform.active; tag_ = {g.name: g.index for g in body.vertex_groups}; swap = {i: tag_.get(n[:-2] + ('_r' if n.endswith('_l') else '_l'), i) if n[-2:] in ('_l', '_r') else i for n, i in tag_.items()}; mx = 2 * float(at['pelvis'][0])
def within(f, g_, d): return all((lambda q: .038 + d < q[0] * g_ < .130 - d and .155 + d < q[2] < .31 and q[1] > -.060 + d)(F(v.co)) for v in f.verts)
src_ = [f for f in bm.faces if within(f, -1, 0)]; bad = [f for f in bm.faces if within(f, 1, .005)]; bmesh.ops.delete(bm, geom=bad, context='FACES'); src_ = [f for f in src_ if f.is_valid]
twin = bmesh.ops.duplicate(bm, geom=src_ + list({v for f in src_ for v in f.verts}) + list({e for f in src_ for e in f.edges}))['geom']
for q in twin:
    if isinstance(q, bmesh.types.BMVert): q.co.x = mx - q.co.x; w = {swap[k]: a for k, a in q[dl].items()}; q[dl].clear(); [q[dl].__setitem__(k, a) for k, a in w.items()]
bmesh.ops.reverse_faces(bm, faces=[q for q in twin if isinstance(q, bmesh.types.BMFace)]); print('LOOK shoulder mirrored', len(src_), 'faces for', len(bad))
seen = set()      # loose scraps
for v in list(bm.verts):
    if v in seen: continue
    seen.add(v); part, todo = [v], [v]
    while todo:
        for e in todo.pop().link_edges:
            for q in e.verts:
                if q not in seen: seen.add(q); part.append(q); todo.append(q)
    c_ = F(part[0].co)
    if len(part) < 80 and c_[2] > .08 and c_[1] > -.05 and abs(c_[0]) < .13: [bm.verts.remove(q) for q in part]
sl = bm.verts.layers.int['stay']; bmesh.ops.delete(bm, geom=[v for v in bm.verts if not v[sl]], context='VERTS')
o0, up_ = G(np.array([[0, 0, -.0645], [0, 0, .5]], float)); up_ = unit(up_ - o0); low = [f for f in bm.faces if all(abs(v.co.x) < .16 * K and (np.array(v.co) - o0) @ up_ < .05 for v in f.verts)]
bmesh.ops.bisect_plane(bm, geom=list({v for f in low for v in f.verts}) + list({e for f in low for e in f.edges}) + low, plane_co=Vector(o0), plane_no=Vector(up_), clear_outer=True); seen, scraps = set(), []
for v in bm.verts:      # small scraps left lying about go
    if v in seen: continue
    seen.add(v); isle, todo = [v], [v]
    while todo:
        for e in todo.pop().link_edges:
            for q in e.verts:
                if q not in seen: seen.add(q); isle.append(q); todo.append(q)
    if len(isle) < 150: scraps += isle
bmesh.ops.delete(bm, geom=scraps, context='VERTS')
bm.to_mesh(body.data); bm.free(); bpy.data.objects.remove(raw); me = body.data; me.update(); N = np.array([v.normal for v in me.vertices]); E = edges(body); own_n = N.copy()
for _ in range(5): a = N.copy(); np.add.at(a, E[:, 0], N[E[:, 1]]); np.add.at(a, E[:, 1], N[E[:, 0]]); N = a / np.maximum(np.linalg.norm(a, axis=1), 1e-6)[:, None]
me.normals_split_custom_set_from_vertices([tuple(v) for v in np.where((N * own_n).sum(1)[:, None] > .2, N, own_n)])

# ---- solid locks: thick, smooth, rounded outside, and each ends in a point
def curve(pts, n):      # a smooth line through a few points
    q = np.asarray(pts, float); q = np.vstack([2 * q[0] - q[1], q, 2 * q[-1] - q[-2]]); t = np.linspace(0, len(pts) - 1 - 1e-6, n); i = t.astype(int); f = (t - i)[:, None]; a, b, c_, d = q[i], q[i + 1], q[i + 2], q[i + 3]
    return .5 * (2 * b + (c_ - a) * f + (2 * a - 5 * b + 4 * c_ - d) * f ** 2 + (3 * b - a - 3 * c_ + d) * f ** 3)

made = []; clay = bpy.data.materials.new('Hair'); clay.diffuse_color = (.80, .62, .39, 1); R = np.random.default_rng(4); INFO = {}
def add(name, verts, faces, mat=clay, uvs=None):
    me = bpy.data.meshes.new(name); me.from_pydata([tuple(q) for q in verts], [], faces); o = bpy.data.objects.new(name, me); s.collection.objects.link(o); me.materials.append(mat); me.polygons.foreach_set('use_smooth', np.ones(len(me.polygons), bool)); made.append(o)
    if uvs is not None: vi = np.empty(len(me.loops), np.int32); me.loops.foreach_get('vertex_index', vi); me.uv_layers.new(name='UVMap').data.foreach_set('uv', np.array(uvs, np.float32)[vi].ravel())
    b = bmesh.new(); b.from_mesh(me); bmesh.ops.recalc_face_normals(b, faces=b.faces); b.to_mesh(me); b.free(); return o
def lock(name, line, out, width, thick=.42, root=.45, full=.35, point=.8, n=28, m=12, bend=0.):      # bend: the lock wraps round something this far across
    L = curve(line, n); f = np.linspace(0, 1, n); t = unit(np.gradient(L, axis=0)); O = curve(out, n) if np.ndim(out) == 2 else np.tile(out, (n, 1)); keep = unit(O[0] - (O[0] @ t[0]) * t[0]); turned = []
    for i in range(n):      # the face of a lock turns gently along it, and never flips
        keep = unit(keep - (keep @ t[i]) * t[i]); want = O[i] - (O[i] @ t[i]) * t[i]; k_ = np.linalg.norm(want); keep = unit(keep + want * .12) if k_ > .35 else keep; turned.append(keep)
    O = np.array(turned); X = np.cross(t, O); U = []; col_ = len(made) % 7; way = 1 if len(made) % 2 else -1
    w = width / 2 * np.where(f < full, root + (1 - root) * smooth_step(0, full, f), np.clip((1 - f) / (1 - full), 0, 1) ** point); v = []
    for i in range(n - 1):
        for k in range(m): a = 2 * math.pi * k / m; c_, s_ = math.cos(a), math.sin(a); U.append(((col_ + .5 + way * c_ * .47) / 8, .004 + .992 * f[i])); v.append(L[i] + X[i] * c_ * w[i] + O[i] * (abs(s_) ** .85 * np.sign(s_)) * w[i] * thick * (1.25 if s_ > 0 else .75) - O[i] * ((c_ * w[i]) ** 2 / bend if bend else 0))
    v.append(L[-1]); U.append(((col_ + .5) / 8, .996)); e = (n - 1) * m
    return add(name, v, [(i * m + k, i * m + (k + 1) % m, (i + 1) * m + (k + 1) % m, (i + 1) * m + k) for i in range(n - 2) for k in range(m)] + [((n - 2) * m + k, (n - 2) * m + (k + 1) % m, e) for k in range(m)] + [tuple(range(m))], uvs=U)
def skull(d):      # how far out the head is, along each direction
    r = 1 / np.sqrt(((d / SIZE) ** 2).sum(-1)); return r
pole = unit(TIE - CENTRE); ex = unit(np.cross(pole, (0, 0, 1.)) if abs(pole[2]) < .95 else np.cross(pole, (0, 1., 0))); ey = np.cross(pole, ex)
def low(d):      # the hairline: how low hair grows, from the forehead (0) round to the nape (180)
    a = np.degrees(np.arctan2(np.abs(d[0]), -d[1])); return np.interp(a, [0, 25, 50, 75, 95, 120, 150, 180], [.394, .392, .380, .352, .338, .306, .288, .284])
def sweep(a, th): return pole * math.cos(th) + (ex * math.cos(a) + ey * math.sin(a)) * math.sin(th)
def reach(a):
    th = .15
    while th < 2.9:
        d = sweep(a, th); q = CENTRE + d * skull(d)
        if q[2] < low(d): break
        th += .01
    return th
ANG, ROW = 96, 18; base = 0; VV = []; far = np.array([reach(2 * math.pi * i / ANG) for i in range(ANG)]); far = np.array([(far[i - 1] + far[i] * 2 + far[(i + 1) % ANG]) / 4 for i in range(ANG)])
for i in range(ANG + 1):
    a = 2 * math.pi * i / ANG; k = i % 6; k = 6 - k if (i // 6) % 2 else k
    for j in range(ROW):
        f = j / (ROW - 1); d = sweep(a, lerp(far[i % ANG], .04, f)); r = skull(d) * (1 - .02 * (1 - f) ** 6); VV.append(CENTRE + d * r)
add('scalp', VV, [(i * ROW + j, (i + 1) * ROW + j, (i + 1) * ROW + j + 1, i * ROW + j + 1) for i in range(ANG) for j in range(ROW - 1)], uvs=[((7.03 + .94 * abs((i % 24) / 12 - 1)) / 8, .01 + .5 * j / ROW) for i in range(ANG + 1) for j in range(ROW)])
SWEPT = 15
for i in range(SWEPT):      # pulled back to the tie: broad, flat and overlapping
    a = 2 * math.pi * (i + .5) / SWEPT; m_ = np.interp(a, 2 * math.pi * np.arange(ANG + 1) / ANG, np.r_[far, far[0]]); f = np.linspace(0, 1, 9); d = np.array([sweep(a + .10 * math.sin(math.pi * q) * (1 if i % 2 else -1), lerp(m_ * .99, .10, q)) for q in f]); L = CENTRE + d * (skull(d) + .0004)[:, None]
    sp = 2 * math.pi / SWEPT * math.sin(min(m_, math.pi / 2)) * .066; lock(f'swept{i}', L, d, sp * 1.75, thick=.17, root=.80, full=.30, point=.55)
PATH = []
def on_mass(a, z_, out=0.):      # a place on the ponytail's outside, clear of the collar
    s0, s1, b0, b1 = [np.interp(z_, MASS[:, 0], MASS[:, k]) for k in range(1, 5)]; a = math.radians(a); q = lambda t: np.sign(t) * abs(t) ** .85
    return clear(at_(back=(b0 + b1) / 2 - q(math.sin(a)) * ((b1 - b0) / 2 + out), side=(s0 + s1) / 2 + q(math.cos(a)) * ((s1 - s0) / 2 + out), z=z_))
def clear(q): q = np.array(q, float); q[..., 1] = np.maximum(q[..., 1], np.interp(q[..., 2], [.18, .238, .29, .315], [.094, .096, .070, .0])); return q
def axis(z_): return (on_mass(0, z_) + on_mass(180, z_)) / 2
mz, mk = np.linspace(88, 560, 30), 36; add('core', [on_mass(360 * k / mk, z_, -20 - 22 * float(smooth_step(380, 600, z_))) for z_ in mz for k in range(mk)], [(i * mk + k, i * mk + (k + 1) % mk, (i + 1) * mk + (k + 1) % mk, (i + 1) * mk + k) for i in range(29) for k in range(mk)] + [tuple(range(mk)), tuple(range(29 * mk, 30 * mk))], uvs=[((7.03 + .94 * abs((k % 12) / 6 - 1)) / 8, .02 + .96 * i / 29) for i in range(30) for k in range(mk)])
stem_dir = unit(np.array((0, .62, .40))); stem_up = np.cross((1., 0, 0), stem_dir)
def flow(a, down, n=26):      # one hair's way from the tie, up and over, then down the outside of the mass
    c0, s0 = math.cos(math.radians(a)), math.sin(math.radians(a)); zf = lerp(212, 158, (1 + c0) / 2); first = on_mass(a, zf); start = TIE + stem_dir * .008 + (np.array((1., 0, 0)) * s0 + stem_up * c0 * (1 if stem_up[2] > 0 else -1)) * .0135; mid = lerp(start, first, .46) + (0, 0, DOT * 84 * ((1 + c0) / 2) ** 1.1)
    zs = np.linspace(zf, down, 7)[1:]; L = curve([start, mid, first] + [on_mass(a + 14 * math.sin((z_ - 160) / 80), z_) for z_ in zs], 90); d_ = np.r_[0, np.cumsum(np.linalg.norm(np.diff(L, axis=0), axis=1))]; return np.stack([np.interp(np.linspace(0, d_[-1], n), d_, L[:, k]) for k in range(3)], 1)
def bow(p0, d0, p3, d3, n, a=.42, b=.40):      # a smooth bend that leaves one way and arrives another
    ln = np.linalg.norm(p3 - p0); p1, p2 = p0 + d0 * ln * a, p3 - d3 * ln * b; t = np.linspace(0, 1, n)[:, None]; return (1 - t) ** 3 * p0 + 3 * t * (1 - t) ** 2 * p1 + 3 * t * t * (1 - t) * p2 + t ** 3 * p3
def looks(tip, d): h = (tip - axis(min(600, (.4965 - tip[2]) / DOT))) * (1, 1, 0); return unit(unit(h) * d[0] + np.array((0, 0, d[1])))
RINGS = {}
for i, (a0, a1, down, tip, d_) in enumerate(CARVED):
    M_, n0, n1 = 11, 26, 20; us = np.linspace(-1, 1, M_); mid_a = (a0 + a1) / 2; cols_ = np.stack([flow(lerp(a0 - 1.5, a1 + 1.5, (u + 1) / 2), down) for u in us], 1); C_ = cols_[:, M_ // 2]; end = clear(at_(back=tip[0], side=tip[1], z=tip[2])); rows, U = [], []; col_ = i % 7; t_ = unit(np.gradient(C_, axis=0)); X_ = unit(cols_[:, -1] - cols_[:, 0]); X_ = unit(X_ - (X_ * t_).sum(1)[:, None] * t_); O_ = np.cross(X_, t_); O_ *= np.sign((O_ * (C_ - np.array([axis(np.clip((.4965 - k[2]) / DOT, 190, 600)) for k in C_]))).sum(1))[:, None]
    f = np.linspace(0, 1, n0); round_ = 13 * DOT * smooth_step(0, .3, f); inner = ((.6, 0, -.6), 20 * DOT); far_ = bow(C_[-1], t_[-1], end, looks(end, d_), n1 + 1)[1:]; whole = np.r_[C_, far_]; PATH.append(np.stack([np.interp(np.linspace(0, len(whole) - 1, 18), np.arange(len(whole)), whole[:, k]) for k in range(3)], 1))
    sec = lambda k: [cols_[k, q] + O_[k] * round_[k] * ((1 - abs(us[q]) ** 2.4) - .45) for q in range(M_)] + [cols_[k, int((q + 1) / 2 * (M_ - 1))] - O_[k] * (inner[1] * (.4 + .6 * f[k])) for q in inner[0]]
    rows = [sec(k) for k in range(n0)]; last = np.array(rows[-1]) - C_[-1]; lx, lo, lt = last @ X_[-1], last @ O_[-1], last @ t_[-1]; ft = unit(np.gradient(np.r_[C_[-1:], far_], axis=0))[1:]; x_, o_ = X_[-1], O_[-1]
    for k in range(n1):      # it lets go of the others, and narrows to its point
        x_ = unit(x_ - (x_ @ ft[k]) * ft[k]); o2 = np.cross(x_, ft[k]); o2 = o2 if o2 @ o_ > 0 else -o2; o_ = o2; g = (k + 1) / n1; w = max(.012, (1 - g) ** .62 * (1 + .30 * math.sin(math.pi * min(1, g * 1.6)))); rows.append([far_[k] + x_ * lx[q] * w + o_ * lo[q] * w + ft[k] * lt[q] * (1 - g) for q in range(len(lx))])
    n = n0 + n1; Q = M_ + 3; vv = [(j_ / (n - 1)) * .992 + .004 for j_ in range(n)]; U = [((col_ + .5 + u * .47) / 8, v_) for v_ in vv for u in list(us) + list(inner[0])]; RINGS[f'pony{i}'] = Q
    add(f'pony{i}', [q for row in rows for q in row], [(k * Q + q, k * Q + (q + 1) % Q, (k + 1) * Q + (q + 1) % Q, (k + 1) * Q + q) for k in range(n - 1) for q in range(Q)] + [tuple(range(Q)), tuple(range((n - 1) * Q, n * Q))], uvs=U)
for i, (a, z_, tip, d_, w) in enumerate(FLICKS):
    k = i + len(CARVED); end = clear(at_(back=tip[0], side=tip[1], z=tip[2])); p0, p1, p2 = [on_mass(a, z_ + q, out) for q, out in ((0, -26), (45, -12), (88, 1))]; L = np.r_[[p0, lerp(p0, p1, .5), p1], bow(p2, unit(p2 - p1), end, looks(end, d_), 9, .40, .42)]; PATH.append(curve(L, 18)); o = unit(L - np.array([axis(np.clip((.4965 - q[2]) / DOT, 170, 600)) for q in L]) + (0, 0, .02)); lock(f'pony{k}', L, o, w * DOT, thick=.17, root=.75, full=.30, point=1.0, n=36, m=16, bend=.085); RINGS[f'pony{k}'] = 16
for i, (pts, w) in enumerate(FLAMES): L = curve([at_(back=b, side=d, z=z_) for b, d, z_ in pts], 14); lock(f'flame{i}', L, unit(L - at_(back=440, side=440, z=190) + (0, .004, 0)), w * DOT, thick=.30, root=.55, full=.36, point=.80, bend=.09)
fb = BVHTree.FromPolygons([tuple(F(v.co)) for v in face.data.vertices], [tuple(q.vertices) for q in face.data.polygons])
scalp = made[0]; HV_, HF_ = [tuple(F(v.co)) for v in face.data.vertices], [tuple(q.vertices) for q in face.data.polygons]; n0 = len(HV_); HV_ += [tuple(v.co) for v in scalp.data.vertices]; HF_ += [tuple(i + n0 for i in q.vertices) for q in scalp.data.polygons]; skin = BVHTree.FromPolygons(HV_, HF_)
def hug(L, off, hold, least=0., free=1.):      # hair grows from the head: a lock lies against the skin, and only its end lifts away
    L = curve(L, 16); q = np.linspace(0, 1, 16); keep = lerp(1, least, smooth_step(hold, free, q)); out = []
    for p_, k_, k0 in zip(L, keep, .25 + .75 * smooth_step(0, .28, q)):
        way = Vector(CENTRE + (0, .004, 0)) - Vector(p_); way.z *= .25; way.normalize(); h = skin.ray_cast(Vector(p_) - way * .05, way, .12)[0]; near_ = Vector(p_) if not h else h - way * off * k0; out.append(np.array(Vector(p_).lerp(near_, float(k_))))
    out = np.array(out)
    for _ in range(2): out[1:-1] = .25 * out[:-2] + .5 * out[1:-1] + .25 * out[2:]
    return out
for i, (pts, w) in enumerate(FRINGE):
    L = np.array([at_(front=a, side=95, z=z_) for a, off, z_ in pts]); L = hug(L, .0040 + .0009 * (i % 3), .45, .55); L[:, 1] -= .0085 * np.sin(np.linspace(0, 1, 16) * math.pi * .62); o = unit((L - CENTRE) * (1, 1, .2)); lock(f'fringe{i}', L, o, w * DOT, thick=.20, root=.90, full=.30, point=.92, bend=.12)
for g_ in (1, -1):
    for i, (pts, w) in enumerate(TEMPLE):
        L = []
        for b, z_ in pts:
            q = at_(front=328, side=b, z=z_); h = fb.ray_cast(Vector((.2, q[1], q[2])), Vector((-1, 0, 0)))[0]; h2 = skin.ray_cast(Vector((.2, q[1], q[2])), Vector((-1, 0, 0)))[0]; q[0] = max(h.x if h else 0, h2.x if h2 else .045) + .0015; L.append(q)
        L = np.array(L) * (g_, 1, 1); o = np.array((g_, -.35, 0)); lock(f'temple{i}{"l" if g_ > 0 else "r"}', L, o, w * DOT, thick=.17, root=.95, full=.2, point=.75)
    for i, (pts, w, hold, free) in enumerate(SIDES):
        L = np.array([at_(front=328 + a, side=b, z=z_) for a, b, z_ in pts])
        if g_ < 0: L[1:] += np.linspace(0, 1, len(L) - 1)[:, None] * np.array(((-.002, .002, .004), (.003, -.003, .005), (-.003, .002, .004), (.002, .002, -.004), (.0, .003, .004), (.002, .0, .004))[i])
        L = hug(L * (g_, 1, 1), .0050 + .0007 * i, hold, 0. if i else .6, free); o = unit((L - CENTRE) * (1, .55, .1)); lock(f'side{i}{"l" if g_ > 0 else "r"}', L, o, w * DOT, thick=.22, root=.85, full=.36, point=.74, bend=.13)
for i, (pts, w) in enumerate((([(395,205,150),(398,184,132),(404,190,108),(412,236,90)], 58), ([(385,215,150),(380,205,130),(372,212,112),(352,226,102)], 40))):
    L = np.array([at_(front=a, side=b, z=z_) for a, b, z_ in pts]); lock(f'top{i}', L, np.array((0, -1., .3)), w * DOT, thick=.42, root=.85, full=.25, point=.8)
for i, a in enumerate((-32, -8, 18, 40)):      # short hair at the nape, lying flat
    q = math.radians(a); L = []
    for z_, out in ((.330, -.001), (.312, .000), (.297, .003), (.281, .010)): h = (z_ - CENTRE[2]) / SIZE[2]; e = math.sqrt(max(.05, 1 - h * h)); L.append(CENTRE + np.array((math.sin(q) * (SIZE[0] * e + out), math.cos(q) * (SIZE[1] * e + out), h * SIZE[2])))
    lock(f'nape{i}', np.array(L), np.array((math.sin(q), math.cos(q), 0)), .026, thick=.20, root=.9, full=.3)
stem = curve([TIE + np.array((0, -.62, -.40)) * .02, TIE, TIE + np.array((0, .62, .40)) * .022, TIE + np.array((.02, .07, .008))], 10); k_ = 12; st, rd = unit(np.gradient(stem, axis=0)), np.linspace(.0125, .017, 10); add('stem', [stem[i] + (np.array((1, 0, 0)) * math.cos(a) + np.cross((1, 0, 0), st[i]) * math.sin(a)) * rd[i] for i in range(10) for a in np.linspace(0, 2 * math.pi, k_, endpoint=False)], [(i * k_ + j, i * k_ + (j + 1) % k_, (i + 1) * k_ + (j + 1) % k_, (i + 1) * k_ + j) for i in range(9) for j in range(k_)] + [tuple(range(9 * k_, 10 * k_))], uvs=[((7.03 + .94 * abs(j / 6 - 1)) / 8, .2) for i in range(10) for j in range(k_)])
print('LOOK', len(made) - 1, 'locks', sum(len(o.data.polygons) for o in made), 'faces')
# how deep each place lies among the locks, and a light that reads the hair as a few rounded forms
P_, F_, at0 = [], [], []
for o in made: at0.append(len(P_)); F_ += [tuple(i + len(P_) for i in q.vertices) for q in o.data.polygons]; P_ += [tuple(v.co) for v in o.data.vertices]
wood = BVHTree.FromPolygons(P_, F_); rays = R.normal(0, 1, (26, 3)); rays = unit(rays)
for o in made:
    me = o.data; me.update(); N_ = np.array([v.normal for v in me.vertices]); C_ = points(o); dark = np.zeros(len(C_)); tail_ = o.name.startswith(('pony', 'stem', 'core', 'flame'))
    for i in range(len(C_)):
        d = rays * np.sign(rays @ N_[i])[:, None]; w = rays @ N_[i]; w = np.abs(w); q = Vector(C_[i] + N_[i] * .0012); dark[i] = sum(w[k] * (1 - h[3] / .030) for k in range(len(d)) for h in (wood.ray_cast(q, Vector(d[k]), .030),) if h[0]) / w.sum()
    dark = np.clip(dark * 1.75 - .10, 0, 1); zz = np.clip((.4965 - C_[:, 2]) / DOT, 200, 600); mid = np.stack([(440 - np.interp(zz, [200, 400, 600], [440, 360, 350])) * DOT, -.135 + np.interp(zz, [200, 400, 600], [470, 550, 560]) * DOT, C_[:, 2] - .010], 1) if tail_ else np.tile(CENTRE, (len(C_), 1)); form = unit((C_ - mid) * (1, 1, .55 if not tail_ else 1)); me.normals_split_custom_set_from_vertices([tuple(q) for q in unit(form * .55 + N_ * .45)])
    vi = np.empty(len(me.loops), np.int32); me.loops.foreach_get('vertex_index', vi); own_ = R.random(); me.uv_layers.new(name='Shade').data.foreach_set('uv', np.stack([dark, np.full(len(C_), own_)], 1).astype(np.float32)[vi].ravel()); INFO[o.name] = [tuple(l.vector) for l in me.corner_normals]
# the picture: seven painted locks side by side, and a plain sheet. Roots at the bottom, tips at the top
RH, RW = 1024, 192; LIGHT, MID, SHADE, INK = [np.array(c) / 255 for c in ((240, 221, 182), (212, 183, 138), (166, 127, 97), (84, 55, 43))]; v = np.linspace(0, 1, RH)[:, None]; u = np.linspace(0, 1, RW)[None, :]; pic = np.ones((RH, RW * 8, 4), np.float32)
def wob(v, k=3): return sum(np.sin(v * R.uniform(2, 9) * j + R.uniform(0, 6)) / j for j in range(1, k + 1))
for k in range(8):
    sheet = k == 7; c_ = np.broadcast_to(MID, (RH, RW, 3)).copy(); mix = lambda c_, to, a: c_ + (to - c_) * np.clip(a, 0, 1)[..., None]
    c_ = mix(c_, SHADE, np.broadcast_to(.75 * (1 - smooth_step(.0, .24, v + .03 * wob(v))), (RH, RW))); c_ = mix(c_, SHADE, np.broadcast_to(.42 * smooth_step(.72, 1., v), (RH, RW)))      # darker roots, warm tips
    if not sheet: c_ = mix(c_, SHADE, .62 * smooth_step(0, .05, u - (.70 + .05 * wob(v, 2)) + .10 * v))      # one side in shade, with a brushed edge
    for _ in range(7 if sheet else 4):      # broad soft strokes
        x0, w, a0, a1 = R.uniform(.08, .92), R.uniform(.03, .07), R.uniform(.05, .45), R.uniform(.55, .98); line = x0 + (.5 - x0) * .35 * v + .012 * wob(v); on = np.exp(-((u - line) / w) ** 2 * 1.6) * smooth_step(a0, a0 + .12, v) * (1 - smooth_step(a1 - .2, a1, v)); c_ = mix(c_, LIGHT if R.random() < .5 else SHADE, on * .50)
    if not sheet:      # one loose highlight, broken by the strands
        for q in range(6): x0 = .16 + .085 * q + R.uniform(-.02, .02); a, b = .27 + R.uniform(-.05, .03), .43 + R.uniform(-.05, .09); c_ = mix(c_, LIGHT, (np.abs(u - x0 - .01 * wob(v, 2)) < .036 * np.sin(np.pi * np.clip((v - a) / (b - a), 0, 1)) ** .6) * .85)
    for _ in range(6 if sheet else 3):      # a few pencil strands that come and go
        x0, a0, ln = R.uniform(.14, .86), R.uniform(.02, .45), R.uniform(.25, .5); line = x0 + (.5 - x0) * .4 * v + .010 * wob(v); on = (1 - smooth_step(.3, 1, np.abs(u - line) / .009)) * np.sin(np.pi * np.clip((v - a0) / ln, 0, 1)); c_ = mix(c_, INK, on * .50)
    if not sheet: side_ = np.minimum(u, 1 - u); c_ = mix(c_, INK, (1 - smooth_step(.018, .05, side_ + .006 * wob(v))) * .72)      # pencil where one lock lies on the next
    pic[:, k * RW:(k + 1) * RW, :3] = c_
im = bpy.data.images.new('hair', RW * 8, RH); im.pixels.foreach_set(pic.astype(np.float32).ravel()); im.filepath_raw = OUT + '/hair.png'; im.file_format = 'PNG'; im.save()
for o in made: co = np.array([v.co for v in o.data.vertices]); o.data.vertices.foreach_set('co', G(co).ravel()); o.data.update(); o.data.normals_split_custom_set(INFO[o.name])
# ---- collar, goggles strap, tie and headset
gear = []
def sheet(name, rows, uvs):      # a skinned sheet with a picture of its own; rows[i][k] are places
    n, Q = len(rows), len(rows[0]); me = bpy.data.meshes.new(name); me.from_pydata([tuple(q) for q in G(np.array(rows).reshape(-1, 3))], [], [(i * Q + k, i * Q + k + 1, (i + 1) * Q + k + 1, (i + 1) * Q + k) for i in range(n - 1) for k in range(Q - 1)]); o = bpy.data.objects.new(name, me); s.collection.objects.link(o); mat = bpy.data.materials.new('Extra_' + name.lower()); mat.use_nodes = True; me.materials.append(mat); vi = np.empty(len(me.loops), np.int32); me.loops.foreach_get('vertex_index', vi); me.uv_layers.new(name='UVMap').data.foreach_set('uv', np.array(uvs, np.float32).reshape(-1, 2)[vi].ravel()); me.polygons.foreach_set('use_smooth', np.ones(len(me.polygons), bool)); o.vertex_groups.new(name='spine_03').add(list(range(n * Q)), 1, 'REPLACE'); o.parent = arm; m = o.modifiers.new('Armature', 'ARMATURE'); m.object = arm; return o
def picture(name, a): im = bpy.data.images.new(name, a.shape[1], a.shape[0]); im.pixels.foreach_set(np.dstack([np.clip(a, 0, 1), np.ones(a.shape[:2])]).astype(np.float32).ravel()); im.filepath_raw = OUT + f'/{name}.png'; im.file_format = 'PNG'; im.save()
def cloud(h, w, size, seed):      # soft blotches, about 0 on average and 1 strong
    a = np.fft.fft2(np.random.default_rng(seed).normal(0, 1, (h, w))); fy, fx = np.fft.fftfreq(h)[:, None], np.fft.fftfreq(w)[None]; a = np.real(np.fft.ifft2(a * np.exp(-(fx ** 2 + fy ** 2) * (size * math.pi) ** 2 * 2))); return a / a.std()
turned_ = lambda a, d, z_: np.array((d * math.sin(math.radians(a)), d * math.cos(math.radians(a)), z_)); pick = lambda A_, a: np.array([np.interp(a, KA, A_[:, k]) for k in range(A_.shape[1])])
# the fleece collar: it stands at the neck, folds over and lies on the shoulders, and meets the sculpted lapels in front
CA = np.linspace(-120, 120, 121); rows, U_ = [], []; sl = np.linspace(0, 1, 20)
for i, a in enumerate(CA):
    b = abs(a); q = max(b, KA[0]); old_ = float(smooth_step(58, 98, b)); side_ = float(smooth_step(0, 90, b)); pr, l0, h0 = pick(prof, q)[::-1], float(np.interp(q, KA, lo_)), float(np.interp(q, KA, hi_)); pr = np.interp(sl, np.linspace(0, 1, ROWS), pr)
    rB, zB, rT, zT = lerp(.0835, .099, side_), lerp(.236, .221, side_), .0515, lerp(.2915, .283, side_); fold = .0075 * np.sin(np.pi * sl ** .8); R_ = lerp(lerp(rT, rB, sl ** .85) + fold, pr + .0035, old_); Z_ = lerp(lerp(zT, zB, sl ** 1.15), lerp(h0, l0, sl), old_); hem = .0014 * math.sin(a * .55) + .0010 * math.sin(a * 1.27 + 1); Z_ = Z_ + hem * sl ** 3; tuck = .0035 * smooth_step(108, 120, b)
    Z_ = Z_ - .016 * smooth_step(102, 120, b) * (1 - sl); R_ = R_ - tuck; rows.append([turned_(a, R_[0] - .013, Z_[0] - .034), turned_(a, R_[0] - .010, Z_[0] - .012), turned_(a, R_[0] - .006, Z_[0] + .0005), turned_(a, R_[0] - .002, Z_[0] + .0018)] + [turned_(a, R_[k], Z_[k]) for k in range(20)] + [turned_(a, R_[-1] - .002, Z_[-1] - .0045), turned_(a, R_[-1] - .008, Z_[-1] - .0045), turned_(a, R_[-1] - .015, Z_[-1] + .008)]); x_ = i / 120; U_.append([(x_, .99), (x_, .975), (x_, .96), (x_, .95)] + [(x_, .94 - .86 * k) for k in sl] + [(x_, .05), (x_, .02), (x_, .005)])
sheet('Collar', rows, U_); h, w = 256, 1024; v, u = np.linspace(0, 1, h)[:, None], np.linspace(0, 1, w)[None]; wool = lerp(np.array((226, 211, 186)), np.array((196, 176, 152)), np.clip(.30 + .24 * cloud(h, w, 22, 4) + .13 * cloud(h, w, 6, 5), 0, 1)[..., None]) / 255; g_ = np.random.default_rng(8); Y_, X_ = np.mgrid[0:h, 0:w]
for _ in range(210):      # little curls of wool
    x0, y0, q0, a0 = g_.uniform(0, w), g_.uniform(16, h - 12), g_.uniform(3.5, 7), g_.uniform(0, 6.3); x1, y1 = int(x0), int(y0); sl_ = (slice(max(0, y1 - 12), y1 + 12), slice(max(0, x1 - 12), x1 + 12)); dx, dy = X_[sl_] - x0, Y_[sl_] - y0; on = np.exp(-((np.hypot(dx, dy) - q0) / 1.0) ** 2) * (np.cos(np.arctan2(dy, dx) - a0) > .1); wool[sl_] *= (1 - .20 * on)[..., None]
wool = wool * (1 - .42 * (1 - smooth_step(.03, .10, v)) - .25 * smooth_step(.955, .99, v))[..., None]; picture('collar', wool)
exec(compile(open(HERE_ + '/clothes.py', encoding='utf-8').read(), 'clothes.py', 'exec'), globals())      # jacket, trousers and top
def solid(name, verts, faces, colour):
    d = bpy.data.meshes.new(name); d.from_pydata([tuple(q) for q in G(np.array(verts))], [], faces); q = bpy.data.objects.new(name, d); s.collection.objects.link(q); m = bpy.data.materials.new('Gear_' + name); m.use_nodes = True; m.node_tree.nodes['Principled BSDF'].inputs['Base Color'].default_value = (*[(k / 255) ** 2.2 for k in colour], 1); d.materials.append(m); d.polygons.foreach_set('use_smooth', np.ones(len(d.polygons), bool)); gear.append(q)
def tube(name, line, thick, colour, m=8):
    L = np.asarray(line, float); t = unit(np.gradient(L, axis=0)); a = unit(np.cross(t, (0.13, .2, .97))); b = np.cross(t, a); n = len(L); v = [L[i] + (a[i] * math.cos(2 * math.pi * k / m) + b[i] * math.sin(2 * math.pi * k / m)) * (thick if np.isscalar(thick) else thick[i]) for i in range(n) for k in range(m)]
    solid(name, v, [(i * m + k, i * m + (k + 1) % m, (i + 1) * m + (k + 1) % m, (i + 1) * m + k) for i in range(n - 1) for k in range(m)] + [tuple(range(m)), tuple(range((n - 1) * m, n * m))], colour)
T = unit(np.array((0, .62, .40))); X = np.array((1., 0, 0)); Y = np.cross(X, T); v = []; n, m = 24, 8
for i in range(n): q = 2 * math.pi * i / n; e = math.cos(q) * X + math.sin(q) * Y; [v.append(TIE + e * (.0150 + .0045 * math.cos(2 * math.pi * k / m)) + T * .0070 * math.sin(2 * math.pi * k / m)) for k in range(m)]
solid('tie', v, [(i * m + k, ((i + 1) % n) * m + k, ((i + 1) % n) * m + (k + 1) % m, i * m + (k + 1) % m) for i in range(n) for k in range(m)], (70, 48, 38)); v = []; n = 48
for i in range(n + 1):
    a = lerp(math.radians(56), math.radians(304), i / n); mid = lerp(.394, .352, (.5 - .5 * math.cos(i / n * 2 * math.pi)))
    for dz, out in ((-.0078, .003), (-.0070, .0100), (.0070, .0100), (.0078, .003)): h = mid + dz - CENTRE[2]; r_ = math.sqrt(max(0, 1 - (h / SIZE[2]) ** 2)); v.append(CENTRE + np.array((math.sin(a) * (SIZE[0] * r_ + out), -math.cos(a) * (SIZE[1] * r_ + out), h)))
solid('strap', v, [(i * 4 + k, i * 4 + k + 1, i * 4 + k + 5, i * 4 + k + 4) for i in range(n) for k in range(3)], (78, 54, 40))
def ring(name, stations, colour, close=False):      # one shape after another, joined into a wall
    n, m = len(stations), len(stations[0]); solid(name, [q for t in stations for q in t], [(i * m + k, i * m + (k + 1) % m, (i + 1) * m + (k + 1) % m, (i + 1) * m + k) for i in range(n - 1) for k in range(m)] + ([tuple(range((n - 1) * m, n * m))] if close else []), colour)
frames = []
for g_ in (1, -1):      # goggles: leather cups that sit on her hair, a worn metal rim, and glass with a painted gleam
    px_, pz = .0296, .3915; e = math.sqrt(1 - (px_ / SIZE[0]) ** 2 - ((pz - CENTRE[2]) / SIZE[2]) ** 2); mid = np.array((g_ * px_, CENTRE[1] - SIZE[1] * e - .004, pz)); n_ = unit(np.array((g_ * .36, -1, .24))); rt = unit(np.cross((0, 0, 1.), -n_)) ; up = np.cross(-n_, rt) * -1; up = up if up[2] > 0 else -up; rt = rt if rt[0] > 0 else -rt
    def edge(t, size, deep): c_, s_ = np.cos(t), np.sin(t); a = np.sign(c_) * np.abs(c_) ** .36 * .0262; b = np.sign(s_) * np.abs(s_) ** .36 * .0205; q_ = g_ * a / .0262; b = b - q_ * .0034 + (.0085 * max(0., -q_) if b < 0 else 0); a = a * (1 + .06 * b / .0205); return mid + (rt * a + up * b) * size + n_ * deep
    T_ = np.linspace(0, 2 * math.pi, 44, endpoint=False); back = []
    for t in T_: q = edge(t, 1.0, .004); h = skin.ray_cast(Vector(q), Vector(-n_), .040)[0]; back.append(np.array(h) - n_ * .003 if h else q - n_ * .022)
    ring('cupwall', [back, [edge(t, 1.05, .002) for t in T_], [edge(t, 1.06, .007) for t in T_], [edge(t, 1.00, .0100) for t in T_], [edge(t, .93, .0100) for t in T_]], (74, 54, 43)); ring('rim', [[edge(t, .97, .0085) for t in T_], [edge(t, .96, .0122) for t in T_], [edge(t, .88, .0126) for t in T_], [edge(t, .84, .0095) for t in T_]], (86, 76, 69))
    dome = lambda a, b, more=0.: mid + rt * a + up * b + n_ * (.0100 + .0030 * max(0., 1 - (a / .025) ** 2) * max(0., 1 - (b / .021) ** 2) + more); inner = lambda t: ((lambda q: (float(q @ rt), float(q @ up)))(edge(t, .855, 0) - mid)); ring('glass', [[dome(*(np.array(inner(t)) * k)) for t in T_] for k in (1, .75, .5, .25, .04)], (150, 140, 134), True)
    poly = np.array([inner(t) for t in np.linspace(0, 2 * math.pi, 180, endpoint=False)]) * .97; la, ac = unit(np.array((.55, 1.))), unit(np.array((1., -.55)))
    for c0, c1 in ((-.0120, -.0035), (-.0010, .0015)):      # slanting gleams, the same way on both glasses
        v = []
        for i in range(9):
            c_ = lerp(c0, c1, i / 8); d_ = poly @ ac - c_; cross_ = [poly[j] + (poly[(j + 1) % 180] - poly[j]) * d_[j] / (d_[j] - d_[(j + 1) % 180]) for j in range(180) if d_[j] * d_[(j + 1) % 180] < 0]; q0, q1 = sorted(cross_, key=lambda q: q @ la)[0], sorted(cross_, key=lambda q: q @ la)[-1]; v += [dome(*lerp(q0, q1, k / 7), .0005) for k in range(8)]
        solid('gleam', v, [(i * 8 + k, i * 8 + k + 1, i * 8 + k + 9, i * 8 + k + 8) for i in range(8) for k in range(7)], (226, 216, 204))
    frames.append((mid, rt, up, n_))
a, b = [q[0] - q[1] * g_ * .0225 + q[3] * .006 for q, g_ in zip(frames, (1, -1))]; top_ = (a + b) / 2 + (0, -.0015, .003); tube('bridge', curve([a + (0, 0, .002), top_, b + (0, 0, .002)], 9), [.0062, .0058, .0052, .0048, .0046, .0048, .0052, .0058, .0062], (74, 54, 43), 12)
for g_ in (1, -1):
    v = []      # a flat leather end where the strap meets the frame
    for k in range(9):
        a = math.radians(lerp(51, 70, k / 8)); h_ = lerp(.0110, .0082, k / 8)
        for dz, out in ((-h_, .004), (-h_ * .85, .0118), (h_ * .85, .0118), (h_, .004)): h = lerp(.3935, .389, k / 8) + dz - CENTRE[2]; r_ = math.sqrt(max(0, 1 - (h / SIZE[2]) ** 2)); v.append(CENTRE + np.array((g_ * math.sin(a) * (SIZE[0] * r_ + out), -math.cos(a) * (SIZE[1] * r_ + out), h)))
    solid('end', v, [(k * 4 + c_, k * 4 + c_ + 1, k * 4 + c_ + 5, k * 4 + c_ + 4) for k in range(8) for c_ in range(3)] + [(0, 1, 2, 3), (32, 33, 34, 35)], (58, 44, 36))
    e = lambda q: (g_ * q, .000, .322); tube('cushion', [e(k) for k in (.046, .0475, .0565, .058)], [.018, .0215, .0215, .019], (44, 38, 36), 20); tube('cup', [e(k) for k in (.0575, .059, .0675, .071, .072)], [.017, .0195, .0185, .013, .001], (74, 64, 58), 20)
nm = bpy.data.objects['Neck']; q = F(points(nm)); mid_ = q[(q[:, 2] > .262) & (q[:, 2] < .285)]; mid_ = (mid_.min(0) + mid_.max(0)) / 2; k_ = (.34 * (1 - smooth_step(.262, .282, q[:, 2])))[:, None]; q[:, :2] = lerp(q[:, :2], mid_[:2] + (0, .006), k_); nm.data.vertices.foreach_set('co', G(q).ravel()); nm.data.update()
nb = BVHTree.FromPolygons([tuple(k) for k in q], [tuple(k.vertices) for k in nm.data.polygons]); v = []
for i in range(41):
    a = math.radians(lerp(24, 336, i / 40)); d = Vector((math.sin(a), -math.cos(a), 0)); z0 = lerp(.262, .284, (.5 - .5 * math.cos(a)))
    for dz, out in ((-.0058, .001), (-.0050, .0046), (.0050, .0046), (.0058, .001)): c_ = Vector((mid_[0], mid_[1], z0 + dz)); h = nb.ray_cast(c_ + d * .2, -d, .2)[0]; q0 = ((h - c_).length if h else .034) + out; v.append((mid_[0] + d.x * q0, mid_[1] + d.y * q0, z0 + dz))
solid('neckstrap', v, [(i * 4 + k, (i + 1) * 4 + k, (i + 1) * 4 + k + 1, i * 4 + k + 1) for i in range(40) for k in range(3)], (50, 42, 42))
v = []      # a flat band over the head
for q in np.linspace(-.25, math.pi + .25, 40):
    d_ = unit(np.array((math.cos(q), .20, math.sin(q)))); c_ = CENTRE + d_ * skull(d_); v += [c_ + d_ * .002 + (0, -.0060, 0), c_ + d_ * .0080 + (0, -.0050, 0), c_ + d_ * .0080 + (0, .0050, 0), c_ + d_ * .002 + (0, .0060, 0)]
solid('band', v, [(i * 4 + k, i * 4 + k + 1, i * 4 + k + 5, i * 4 + k + 4) for i in range(39) for k in range(3)], (52, 44, 40)); tube('mic', curve([(.066, -.014, .308), (.060, -.055, .290), (.040, -.088, .292)], 14), .0014, (44, 38, 36)); tube('micend', curve([(.043, -.086, .291), (.034, -.091, .293)], 5), .0036, (36, 32, 32))
for o in gear: o.data.materials[0].diffuse_color = o.data.materials[0].node_tree.nodes['Principled BSDF'].inputs['Base Color'].default_value
# ---- the buckle: a big wire star and two small ones, as drawn
gold = (206, 164, 84)
def wire_star(cx, cy, size, turn, lift, thick, crossed):
    tip = [math.radians(turn + 90 + 72 * k) for k in range(5)]; at2 = lambda a, q: np.array((cx + math.cos(a) * q, 0, cy + math.sin(a) * q))
    def on(q, more=0.): q = np.array(q, float); q[1] = front_y(q[0], min(q[2], .026)) - lift - more; return q
    if crossed: runs = [(at2(tip[k], size), at2(tip[(k + 2) % 5], size), .0009 * (k % 2)) for k in range(5)]
    else:
        pts = [q for k in range(5) for q in (at2(tip[k], size), at2(tip[k] + math.radians(36), size * .46))]; runs = [(pts[k], pts[(k + 1) % 10], 0.) for k in range(10)]
    for a, b, up_ in runs: tube('buckle', np.array([on(lerp(a, b, t), up_ + .0006 * math.sin(math.pi * t)) for t in np.linspace(0, 1, 6)]), [thick * k for k in (.75, 1, 1, 1, 1, .75)], gold, 6)
    for a in tip: q = on(at2(a, size)); d_ = at2(a, 1) - at2(a, 0); tube('buckle', np.array([q - d_ * thick * 1.2, q, q + d_ * thick * 1.6]), [thick * .9, thick * .8, thick * .1], gold, 6)
wire_star(.0125, .0075, .0250, 8, .0056, .0021, True); wire_star(-.0185, .0205, .0125, -14, .0066, .0017, False); wire_star(-.0165, -.0035, .0125, 20, .0046, .0017, False)
parts = [q for q in gear if q.name.startswith('buckle')]; gear = [q for q in gear if q not in parts]; bpy.ops.object.select_all(action='DESELECT'); [q.select_set(True) for q in parts]; bpy.context.view_layer.objects.active = parts[0]
for q in parts: q.data.materials[0] = parts[0].data.materials[0]
bpy.ops.object.join(); parts[0].data.materials[0].diffuse_color = (.62, .37, .09, 1); gear.append(parts[0])
while len(parts[0].data.materials) > 1: parts[0].data.materials.pop()
parts[0].data.polygons.foreach_set('material_index', np.zeros(len(parts[0].data.polygons), np.int32))
star_ = []; cx, cz, cy = .0515, -.0735, None      # the lucky star on its chain, over her thigh
h = old.ray_cast(Vector((cx, -.3, cz)), Vector((0, 1, 0)))[0]; cy = min(h.y, on_trousers(cx, -.068)) - .0035
for k in range(10): a = math.radians(90 + 36 * k); q = .0185 if k % 2 == 0 else .0085; star_.append((cx + math.cos(a) * q, cy, cz + math.sin(a) * q))
solid('charm', star_ + [(q[0], q[1] + .004, q[2]) for q in star_] + [(cx, cy - .0050, cz)], [(k, (k + 1) % 10, 20) for k in range(10)] + [(k, (k + 1) % 10, (k + 1) % 10 + 10, k + 10) for k in range(10)], gold)
tube('charm', curve([(cx - .001, on_trousers(cx, -.004) - .004, -.004), (cx, on_trousers(cx, -.030) - .005, -.030), (cx, on_trousers(cx, -.048) - .005, -.048), (cx, cy - .001, cz + .018)], 12), [.0017 + .0009 * (k % 2) for k in range(12)], gold, 6)
for q in gear[-2:]: q.data.materials[0].diffuse_color = (.62, .37, .09, 1)
# ---- bones: the ponytail swings as one mass, and four bundles of locks add a little of their own, and the locks beside her face a little. Everything else sits on her head
GROUPS = 4; loose = list(range(len(PATH))); centre_ = np.mean([PATH[i][5:9].mean(0) for i in loose], 0); order_ = sorted(loose, key=lambda i: math.atan2(*(PATH[i][5:9].mean(0) - centre_)[:2])); group = {i: k * GROUPS // len(loose) for k, i in enumerate(order_)}; BONES = [.10, .32, .54, .77, 1.]; chain_ = []; main_ = curve([TIE, at_(back=430, side=450, z=150)] + [axis(k) for k in (200, 300, 400, 500, 600)] + [at_(back=360, side=570, z=690)], 60)
for g in range(GROUPS): L = [curve(PATH[i], 60) for i in loose if group[i] == g]; ln = [np.linalg.norm(np.diff(q, axis=0), axis=1).sum() for q in L]; L = [q for q, k in zip(L, ln) if k > .7 * max(ln)]; chain_.append(np.mean(L, 0))
chain_.append(main_)
bpy.ops.object.select_all(action='DESELECT'); arm.hide_set(False); bpy.context.view_layer.objects.active = arm; arm.select_set(True); bpy.ops.object.mode_set(mode='EDIT'); eb = arm.data.edit_bones
for b in [b for b in eb if b.name.startswith('ponytail')]: eb.remove(b)
def bone(name, a, b, up): q = eb.new(name); q.head, q.tail = Vector(G(a)), Vector(G(b)); q.parent = eb[up]; q.use_connect = False
for g, L in enumerate(chain_):
    for k in range(4): bone(f'hair_tail{g}_{k + 1}', L[int(BONES[k] * 59)], L[int(BONES[k + 1] * 59)], f'hair_tail{g}_{k}' if k else 'Head')
bone('hair_left_1', (.050, -.040, .352), (.053, -.036, .290), 'Head'); bone('hair_right_1', (-.050, -.040, .352), (-.053, -.036, .290), 'Head')
for i, a in enumerate(FLAPS): k0, k1 = int(np.argmin(np.abs(SZ - WAIST))), 1; c0 = int(round(np.interp(a, np.linspace(-ring_[k0][0], ring_[k0][0], NA), np.arange(NA)))); bone(f'flap{i}', outer[c0, k0], outer[c0, k1], 'spine_01')
bpy.ops.object.mode_set(mode='OBJECT')
for o in made:
    n = len(o.data.vertices); name = o.name; q = F(points(o)); f_ = np.minimum(np.arange(n) // 12, 27) / 27; w = {}; left = np.ones(n)
    if name == 'core' or name.startswith('pony'):
        parts = [(GROUPS, 1.)] if name == 'core' else [(GROUPS, .65), (group[int(name[4:])], .35)]; left = np.zeros(n); size_ = 36 if name == 'core' else RINGS[name]; ring_ = np.minimum(np.arange(n) // size_, (n - 1) // size_); mid = np.array([q[ring_ == k].mean(0) for k in range(ring_.max() + 1)])
        for g, share in parts:
            t = np.maximum.accumulate(np.array([np.linalg.norm(main_ - k, axis=1).argmin() / 59 for k in mid]))[ring_]; rest = np.full(n, share)
            for k in range(4, 0, -1): a = rest * smooth_step(BONES[k - 1] - .09, BONES[k - 1] + .09, t); w[f'hair_tail{g}_{k}'] = a; rest = rest - a
            left = left + rest
    elif name.startswith('side') and name[4] in '1235': a = .8 * smooth_step(.4, 1, f_); w['hair_left_1' if name.endswith('l') else 'hair_right_1'] = a; left = left - a
    w['Head'] = left
    for k, a in w.items():
        vg = o.vertex_groups.new(name=k)
        for i in np.nonzero(a > .01)[0]: vg.add([int(i)], float(a[i]), 'REPLACE')
print('LOOK bundles', [sum(1 for k in group.values() if k == g) for g in range(GROUPS)])
# ---- into the game
new = list(gear); bpy.ops.object.select_all(action='DESELECT'); before = set(s.objects); bpy.ops.import_scene.gltf(filepath=W + '/gear.glb'); old_gear = [q for q in s.objects if q not in before]
for i, q in enumerate(new): q.name = ('neck_01__' if q.name.startswith('neckstrap') else 'pelvis__' if q.name.startswith('buckle') else 'thigh_l__' if q.name.startswith('charm') else 'Head__') + q.name.split('.')[0] + str(i)
for q in old_gear:      # the screwdriver goes through the ponytail, just behind the tie
    if 'driver' in q.name: q.location += Vector(G(TIE + np.array((0, .016, .012)))) - q.matrix_world @ (sum((Vector(k) for k in q.bound_box), Vector()) / 8)
[m.user_remap(bpy.data.materials[m.name.split('.')[0]]) for m in list(bpy.data.materials) if m.name.startswith('Extra_') and '.' in m.name and m.name.split('.')[0] in bpy.data.materials]      # one picture, one name
bpy.ops.object.select_all(action='DESELECT'); [q.select_set(True) for q in new + old_gear]; bpy.ops.export_scene.gltf(filepath=OUT + '/gear.glb', use_selection=True, export_animations=False)
bpy.ops.object.select_all(action='DESELECT'); [q.select_set(True) for q in made]; bpy.context.view_layer.objects.active = made[0]; bpy.ops.object.join(); hair = bpy.context.view_layer.objects.active; hair.name = 'Hair'; hair.parent = arm; m = hair.modifiers.new('Armature', 'ARMATURE'); m.object = arm
bpy.ops.object.select_all(action='DESELECT'); [q.select_set(True) for q in arm.children if q.type == 'MESH']; arm.select_set(True); print('LOOK game', [q.name for q in arm.children])
bpy.ops.export_scene.gltf(filepath=OUT + '/body.glb', use_selection=True, export_rest_position_armature=False, export_materials='EXPORT', export_animations=False, export_morph_normal=False, export_apply=False, export_image_format='NONE', export_all_influences=False)
# ---- pictures
def dress(mat, file):
    mat.use_nodes = True; t = mat.node_tree; n = t.nodes.new('ShaderNodeTexImage'); n.image = bpy.data.images.load(file); t.nodes.active = n; t.links.new(n.outputs[0], t.nodes['Principled BSDF'].inputs['Base Color'])
dress(clay, OUT + '/hair.png'); shutil.copy(W + '/legs_paint.png', OUT + '/paint.png'); dress(bpy.data.materials['Paint'], OUT + '/paint.png'); [dress(m, OUT + '/' + m.name.split('.')[0][6:] + '.png') for m in bpy.data.materials if m.name.startswith('Extra_') and m.users]
for q in arm.children: 
    for m_ in q.modifiers: m_.show_render = m_.show_viewport = False
arm.hide_render = True
import types
for nm, a in (('front', 0), ('side', 90), ('back', 180), ('other', 270), ('quarter', 35)):
    camera_shot('s_' + nm, G((0, .015 if a in (90, 270) else 0, .345)), a, .335 * K, (900, 900)) if False else None
    sc = bpy.context.scene; cam = sc.camera or bpy.data.objects.new('cam', bpy.data.cameras.new('cam'))
    if not sc.camera: sc.collection.objects.link(cam); sc.camera = cam
    cam.data.type = 'ORTHO'; r_ = math.radians(a); v_ = Vector((math.sin(r_), -math.cos(r_), 0)); mid = Vector(G((.0253 if a == 180 else .0219 if a == 0 else .02 if a == 35 else 0, .025 if a in (90, 270) else 0, .3365))); cam.location = mid + v_ * 4; cam.rotation_euler = v_.to_track_quat('Z', 'Y').to_euler(); cam.data.ortho_scale = .32 * K
    sc.render.engine = 'BLENDER_WORKBENCH'; d = sc.display.shading; d.light = 'STUDIO'; d.color_type = 'TEXTURE'; d.show_object_outline = True; d.object_outline_color = (.16, .10, .07); d.show_cavity = True; d.cavity_type = 'WORLD'; d.cavity_ridge_factor = 0; d.cavity_valley_factor = 1.2; d.show_specular_highlight = False; d.background_type = 'VIEWPORT'; d.background_color = (.30, .33, .38); sc.view_settings.view_transform = 'Standard'; sc.view_settings.exposure = .75; sc.render.resolution_x = sc.render.resolution_y = 900; sc.render.filepath = f'{W}/s_{nm}.png'; bpy.ops.render.render(write_still=True)
bpy.ops.wm.save_as_mainfile(filepath=W + '/solid.blend')
