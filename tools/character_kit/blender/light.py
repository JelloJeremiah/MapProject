# Paints the back from the drawing (the sculptor only saw the front), then makes a light copy with one picture for all of it.
import sys, os; sys.path.append(os.path.dirname(os.path.abspath(__file__))); from common import *
SIZE, KEEP = 4096, 46000
C = settings(); J = C['joints']; bpy.ops.wm.open_mainfile(filepath=W + '/head.blend'); s = bpy.context.scene; o = bpy.data.objects['Sculpt']; face = ('Face', 'Neck')
for q in list(s.objects):
    if q.type != 'MESH': bpy.data.objects.remove(q)
# ---- the drawing laid onto what faces front or back and nothing covers
me = o.data; me.update(); P = points(o); nr = np.empty(len(P) * 3); me.vertices.foreach_get('normal', nr); nr = nr.reshape(-1, 3); tree = BVHTree.FromPolygons([v.co for v in me.vertices], [tuple(p.vertices) for p in me.polygons]); sculpted = point_colours(o, pixels(colour_image(o)))
if C.get('recolour'):      # the sculptor's colours come out dull: each entry turns one of them into what the drawing has, light and shade kept
    gain = np.ones((len(P), 4)); left = np.ones(len(P)); lin = lambda c: ((np.asarray(c, float) / 255 + .055) / 1.055) ** 2.4
    for r in C['recolour']:
        x0, x1, y0, y1, z0, z1 = r.get('box', [-9, 9] * 3); near = np.linalg.norm(shade(sculpted)[:, :3] - shade(np.array(r['from']) / 255)[:3], axis=1); w = left * (1 - smooth_step(r.get('reach', .05) * .7, r.get('reach', .05) * 1.3, near)) * (sculpted.mean(1) < r.get('below', 9)) * (sculpted.mean(1) > r.get('above', -1)) * ((P > (x0, y0, z0)) & (P < (x1, y1, z1))).all(1)
        gain[:, :3] += w[:, None] * (lin(r['to']) / lin(r['from']) - 1); left -= w
    E = edges(o); deg = np.maximum(np.bincount(E.ravel(), minlength=len(P)), 1)[:, None]
    for _ in range(3): a_ = np.zeros_like(gain); np.add.at(a_, E[:, 0], gain[E[:, 1]]); np.add.at(a_, E[:, 1], gain[E[:, 0]]); gain = .5 * gain + .5 * a_ / deg
    gain[:, 3] = 1; me.color_attributes.new('Gain', 'FLOAT_COLOR', 'POINT').data.foreach_set('color', gain.ravel()); print('LOOK recoloured', round(float((left < .5).mean()), 3))
def box(a): ys, xs = np.nonzero(a > .5); f = a[max(0, ys.min()):ys.min() + int(np.ptp(ys) * .08)] > .5; fx = np.nonzero(f)[1]; return ys.min(), ys.max(), (fx.min() + fx.max()) / 2
front = pixels(bpy.data.images.load(W + '/front.png'))[..., 3]; f0, f1, _ = box(front); per = (P[:, 2].max() - P[:, 2].min()) / (f1 - f0); low = P[:, 2].min(); JX = J['elbow'][0] - .03      # drawing rows count upward here
at = me.color_attributes.new('Drawn', 'FLOAT_COLOR', 'POINT'); G = np.zeros((len(P), 4)); G[:, 3] = 1; maps = []
for i, (name, sx, sy) in enumerate((('back', -1, 1), ('front', 1, -1))):
    amount = C['paint'].get(name, 0); path = f'{W}/{name}.png'
    if not amount or not os.path.exists(path): continue
    if name == 'back' and C['paint'].get('mirror_back'): sx = 1       # some drawings show the back as if in a mirror
    im = bpy.data.images.load(path, check_existing=True); a = pixels(im)[..., 3]; y0, y1, cx = box(a); dx, dz = C['paint'].get('shift_' + name, (0, 0)); foot = P[P[:, 2] < low + .08][:, 0]; mid = (foot.min() + foot.max()) / 2
    if name == 'front':      # the sculptor copied the front, so slide each height of the drawing to where the sculpt has the same colors
        dr = pixels(im)[..., :3]; seen = (nr[:, 1] < -.45) & (np.abs(P[:, 0]) < JX); hs = np.linspace(low + .04, P[:, 2].max() - .03, 22); best = []
        for h in hs:
            ids = np.nonzero(seen & (np.abs(P[:, 2] - h) < .035))[0]; ids = ids[::max(1, len(ids) // 1500)]; tone = sculpted[ids]; cost = {}
            for ddx in np.arange(-.012, .0121, .003):
                for ddz in np.arange(-.030, .0301, .003):
                    d = dr[np.clip(y0 + (P[ids, 2] - low + ddz) / per, 0, 1023).astype(int), np.clip(cx + (P[ids, 0] - mid + ddx) / per, 0, 1023).astype(int)]; a_, b_ = d - d.mean(0), tone - tone.mean(0); cost[(ddx, ddz)] = np.minimum(np.abs(a_ - b_).sum(1), .5).mean() + .3 * (abs(ddx) + abs(ddz))
            best.append(min(cost, key=cost.get))
        best = np.array(best); soft = lambda v: np.convolve(np.pad([np.median(v[max(0, i - 1):i + 2]) for i in range(len(v))], 2, 'edge'), [.1, .2, .4, .2, .1], 'valid'); dx = dx + np.interp(P[:, 2], hs, soft(best[:, 0])); dz = dz + np.interp(P[:, 2], hs, soft(best[:, 1])); print('LOOK front drawing slid by', np.round(soft(best[:, 1])[::4], 3).tolist())
    U = (cx + sx * (P[:, 0] - mid + dx) / per) / 1024; V = (y0 + (P[:, 2] - low + dz) / per) / 1024; solid = np.ones_like(a)
    for r in range(1, 9, 2):      # stay clear of the outline
        for q in ((r, 0), (-r, 0), (0, r), (0, -r)): solid = np.minimum(solid, np.roll(a, q, (0, 1)))
    inside = solid[np.clip((V * 1024).astype(int), 0, 1023), np.clip((U * 1024).astype(int), 0, 1023)]; w = smooth_step(.15, .45, nr[:, 1] * sy) * inside * amount; w *= 1 - smooth_step(J['elbow'][0] - .03, J['elbow'][0], np.abs(P[:, 0])) * (not C['paint'].get('arms', False)) * (P[:, 2] > J['fingertip'][2] - .03)
    for x0, x1, z0, z1 in C['paint'].get('skip_' + name, []): w[(P[:, 0] > x0) & (P[:, 0] < x1) & (P[:, 2] > z0) & (P[:, 2] < z1)] = 0
    for k in np.nonzero(w > 0)[0]:
        if tree.ray_cast(Vector(P[k]) + Vector((0, sy * .0035, 0)), Vector((0, sy, 0)))[0]: w[k] = 0
    E = edges(o); deg = np.bincount(E.ravel(), minlength=len(w)); keep = w > 0
    for _ in range(3): z = np.zeros(len(w)); np.add.at(z, E[:, 0], w[E[:, 1]]); np.add.at(z, E[:, 1], w[E[:, 0]]); w = np.where(keep, .5 * w + .5 * z / np.maximum(deg, 1), 0)
    G[:, i] = w; vi = np.empty(len(me.loops), np.int32); me.loops.foreach_get('vertex_index', vi); l = me.uv_layers.new(name='uv_' + name, do_init=False); l.data.foreach_set('uv', np.stack([U, V], 1)[vi].ravel()); maps.append((i, name, im)); print('LOOK painted from the', name, round(float((w > .5).mean()), 3))
at.data.foreach_set('color', G.ravel()); M = me.materials[0]; n, k = M.node_tree.nodes, M.node_tree.links; B = n['Principled BSDF'].inputs['Base Color']; cur = B.links[0].from_socket
if C.get('recolour'):
    v = n.new('ShaderNodeVertexColor'); v.layer_name = 'Gain'; mu = n.new('ShaderNodeVectorMath'); mu.operation = 'MULTIPLY'; k.new(cur, mu.inputs[0]); k.new(v.outputs[0], mu.inputs[1]); cur = mu.outputs[0]; k.new(cur, B)
if maps:
    v = n.new('ShaderNodeVertexColor'); v.layer_name = 'Drawn'; sp = n.new('ShaderNodeSeparateColor'); k.new(v.outputs[0], sp.inputs[0])
    for i, name, im in maps:
        t = n.new('ShaderNodeTexImage'); t.image = im; u = n.new('ShaderNodeUVMap'); u.uv_map = 'uv_' + name; k.new(u.outputs[0], t.inputs[0]); mi = n.new('ShaderNodeMix'); mi.data_type = 'RGBA'; c = [q for q in mi.inputs if q.type == 'RGBA']; k.new(sp.outputs[i], mi.inputs[0]); k.new(cur, c[0]); k.new(t.outputs[0], c[1]); cur = [q for q in mi.outputs if q.type == 'RGBA'][0]
    k.new(cur, B)
# ---- the light copy
high = [q for q in s.objects if q.type == 'MESH' and q.name not in face]; low_ = []
def only(*obs):
    bpy.ops.object.select_all(action='DESELECT')
    for q in obs: q.select_set(True)
    bpy.context.view_layer.objects.active = obs[-1]
def strip_lining(c):
    # The inner wall of thin cloth that lies against the body is never seen, but would cut through the outer wall once simplified.
    import bmesh
    b = bmesh.new(); b.from_mesh(c.data); near = BVHTree.FromBMesh(b); lines = [np.array(q['points']) for q in C['tails']]; gone = []
    for f in b.faces:
        p = f.calc_center_median(); u = f.normal
        if any(np.linalg.norm(l - p, axis=1).min() < .08 for l in lines) or p.z > J['neck'][2] or abs(p.x) > J['wrist'][0] - .02: continue
        h = near.ray_cast(p + u * .0004, u, .012)
        if not h[0] or h[1].dot(u) > 0: continue
        h = near.ray_cast(p - u * .0004, -u, .007)
        if h[0] and h[1].dot(u) < -.5: gone.append(f)
    bmesh.ops.delete(b, geom=gone, context='FACES'); b.to_mesh(c.data); b.free(); print('LOOK hidden lining removed', len(gone))
for q in high:
    c = q.copy(); c.data = q.data.copy(); s.collection.objects.link(c); low_.append(c)
    for l in list(c.data.uv_layers): c.data.uv_layers.remove(l)
    for l in list(c.data.color_attributes): c.data.color_attributes.remove(l)
    c.data.materials.clear(); c.data.materials.append(bpy.data.materials.new('part_' + q.name))
    for p in c.data.polygons: p.material_index = 0
    if q is o: strip_lining(c)
    if q is o: d = c.modifiers.new('d', 'DECIMATE'); d.ratio = min(1, KEEP / len(c.data.polygons)); only(c); bpy.ops.object.modifier_apply(modifier='d')
only(*low_); bpy.ops.object.join() if len(low_) > 1 else None; L = bpy.context.view_layer.objects.active; L.data.uv_layers.new(name='UVMap'); bpy.ops.object.mode_set(mode='EDIT'); bpy.ops.mesh.select_all(action='SELECT'); bpy.ops.uv.smart_project(angle_limit=1.25, island_margin=.0008, area_weight=.2); bpy.ops.object.mode_set(mode='OBJECT'); bpy.ops.object.shade_smooth()
for m in {m for q in high for m in q.data.materials}:
    n = m.node_tree.nodes; k = m.node_tree.links; b = n['Principled BSDF']; e = n.new('ShaderNodeEmission'); c = b.inputs['Base Color']; e.inputs[0].default_value = c.default_value
    if c.links: k.new(c.links[0].from_socket, e.inputs[0])
    k.new(e.outputs[0], next(q for q in n if q.type == 'OUTPUT_MATERIAL' and q.is_active_output).inputs['Surface'])
img = bpy.data.images.new('paint', SIZE, SIZE); s.render.engine = 'CYCLES'; s.cycles.samples = 1; s.cycles.device = 'CPU'; bk = s.render.bake; bk.use_selected_to_active = True; bk.margin = 6; bk.max_ray_distance = .0070; bk.cage_extrusion = .0045
only(L)
if len(low_) > 1: bpy.ops.object.mode_set(mode='EDIT'); bpy.ops.mesh.separate(type='MATERIAL'); bpy.ops.object.mode_set(mode='OBJECT')
parts = [q for q in s.objects if q.type == 'MESH' and q not in high and q.name not in face]
for i, p in enumerate(parts):
    m = p.data.materials[0]; m.use_nodes = True; t = m.node_tree.nodes.new('ShaderNodeTexImage'); t.image = img; m.node_tree.nodes.active = t; h = bpy.data.objects[m.name[5:]]
    for q in high: q.hide_render = q is not h
    only(h, p); bk.use_clear = i == 0; bpy.ops.object.bake(type='EMIT')
img.filepath_raw = W + '/paint.png'; img.file_format = 'PNG'; img.save()
for q in high: bpy.data.objects.remove(q)
for p in parts: p.name = p.data.materials[0].name
bpy.ops.wm.save_as_mainfile(filepath=W + '/light.blend'); camera_shot('p_back', (0, 0, 0), 180, 1.05); camera_shot('p_front', (0, 0, 0), 0, 1.05); camera_shot('p_side', (0, 0, 0), 90, 1.05)
