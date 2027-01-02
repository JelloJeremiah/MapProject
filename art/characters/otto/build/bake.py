"""Lays Otto's pieces out flat and saves the maps paint.py paints from. All steps, from the game folder (<b> is blender -b --factory-startup --python-exit-code 1):
  <b> -P bake.py -- layout            builds shape.py and lays it out: work/outfit.blend
  <b> work/outfit.blend -P bake.py -- maps Body at facing tint     (any of: at facing tint tag along ao; for Body, Metal and Skin; these can run side by side)
  python -I paint.py                  paints characters/otto/paint.png and metal.png
  <b> work/outfit.blend -P rig.py     saves body.glb; then finish_head.py and Godot's import, as in make.py"""
import sys, os
f_ = os.path.dirname(os.path.abspath(__file__)).replace('\\', '/') + '/'; ARG = sys.argv[sys.argv.index('--') + 1:]
if ARG[0] == 'layout':
    exec(compile(open(f_ + 'shape.py', encoding='utf-8').read(), f_ + 'shape.py', 'exec')); names = []; groups = dict(Body=[], Metal=[], Skin=[])
    for o, w in PARTS:
        p = points(o); Wt = {o['bone']: np.ones(len(p))} if o['bone'] else {k: np.broadcast_to(v, len(p)) for k, v in w(p).items()}; keys = list(Wt); S = np.maximum(np.stack([Wt[k] for k in keys], 1), 0); low = np.sort(S, 1)[:, -4][:, None] if len(keys) > 4 else 0; S = np.where(S >= low, S, 0); S /= np.maximum(S.sum(1, keepdims=True), 1e-9); o.vertex_groups.clear()
        for j, k in enumerate(keys):
            ii = np.nonzero(S[:, j] > .004)[0]
            if len(ii): g = o.vertex_groups.new(name=k); [g.add([int(i)], float(S[i, j]), 'REPLACE') for i in ii]
        if o['of'] not in names: names.append(o['of'])
        n = len(o.data.polygons); e = np.zeros(n, np.int32); o.data.attributes['edge'].data.foreach_get('value', e); col = np.tile((*hexa(o['colour']), 1), (n, 1)); per = [len(q.loop_indices) for q in o.data.polygons]
        if o.get('inside'): col[e == 2] = (*hexa(o['inside']), 1)
        c = o.data.attributes.new('tint', 'FLOAT_COLOR', 'CORNER'); c.data.foreach_set('color', np.repeat(col, per, 0).astype(np.float32).ravel()); t = o.data.attributes.new('tag', 'FLOAT_COLOR', 'CORNER'); t.data.foreach_set('color', np.repeat(np.stack([np.full(n, names.index(o['of'])), e, np.full(n, float(p[:, 0].mean() < -.001)), np.ones(n)], 1), per, 0).astype(np.float32).ravel())
        for u in ('along', 'UVMap'):
            if u not in o.data.uv_layers: o.data.uv_layers.new(name=u)
        for u in list(o.data.uv_layers):
            if u.name not in ('along', 'UVMap'): o.data.uv_layers.remove(u)
        groups['Skin' if o['kind'] == 'skin' else 'Metal' if o['kind'] == 'metal' else 'Body'].append(o)
    json.dump(names, open(W + '/outfit_parts.json', 'w'))
    def pick(*obs): bpy.ops.object.select_all(action='DESELECT'); [o.select_set(True) for o in obs]; bpy.context.view_layer.objects.active = obs[0]
    SIZE = dict(jacket=(.98, .74), sleeve_l=(.40, .60), sleeve_end_l=(.34, .04), lapel_l=(.075, .40), lapel_r=(.075, .40), collar=(.56, .12), trousers_l=(.50, 1.03), trousers_r=(.50, 1.03), hem_l=(.44, .02), hem_r=(.44, .02), shirt=(.50, .37), shirt_collar=(.46, .13), shirt_cuff_l=(.28, .06), vest=(.42, .54), vest_under=(.42, .54), tie=(.075, .29), quill=(.045, .045), shaft_l=(.20, .08))
    for n in ('Body', 'Metal', 'Skin'):
        flat = []
        for o in groups[n]:
            o.data.uv_layers.active = o.data.uv_layers['UVMap']
            if o['of'] in SIZE:
                a = np.empty(len(o.data.loops) * 2, np.float32); o.data.uv_layers['along'].data.foreach_get('uv', a); a = a.reshape(-1, 2); lo, hi = a.min(0), a.max(0); q = (a - lo) / (hi - lo) * SIZE[o['of']]; e = np.zeros(len(o.data.polygons), np.int32); o.data.attributes['edge'].data.foreach_get('value', e); e = np.repeat(e, [len(k.loop_indices) for k in o.data.polygons]); q[e == 2] = q[e == 2] * .3 + (3, 0); q[e == 1] = q[e == 1] if False else q[e == 1] * .3 + (6, 0); o.data.uv_layers['UVMap'].data.foreach_set('uv', q.ravel()); flat.append(o)
        other = [o for o in groups[n] if o not in flat]; pick(*other); bpy.ops.object.mode_set(mode='EDIT'); bpy.ops.mesh.select_all(action='SELECT'); bpy.ops.uv.smart_project(angle_limit=math.radians(55), island_margin=0, scale_to_bounds=False, correct_aspect=False); bpy.ops.object.mode_set(mode='OBJECT')
        for o in other:
            me = o.data; me.calc_loop_triangles(); u = np.empty(len(me.loops) * 2, np.float32); me.uv_layers['UVMap'].data.foreach_get('uv', u); u = u.reshape(-1, 2); T = np.array([t.loops for t in me.loop_triangles]); d1, d2 = u[T[:, 1]] - u[T[:, 0]], u[T[:, 2]] - u[T[:, 0]]; au = np.abs(d1[:, 0] * d2[:, 1] - d1[:, 1] * d2[:, 0]).sum() / 2; small = .5 if o['of'].startswith(('lace', 'heel', 'tread', 'shaft', 'eyelet')) else 1.15; me.uv_layers['UVMap'].data.foreach_set('uv', (u * math.sqrt(sum(p.area for p in me.polygons) / max(au, 1e-12)) * small + (9, 0)).ravel())
        pick(*groups[n]); bpy.ops.object.join(); o = bpy.context.view_layer.objects.active; o.name = n + '_new'; o.data.uv_layers.active = o.data.uv_layers['UVMap']; bpy.ops.object.mode_set(mode='EDIT'); bpy.ops.mesh.select_all(action='SELECT'); bpy.ops.uv.select_all(action='SELECT'); bpy.ops.uv.pack_islands(rotate=False, scale=True, margin_method='FRACTION', margin=.0012, shape_method='AABB'); bpy.ops.object.mode_set(mode='OBJECT'); groups[n] = o
    for n, m in (('Body', 'Paint'), ('Metal', 'Metal'), ('Skin', 'BodySkin')):
        o = groups[n]; mat = bpy.data.materials.get(m) or bpy.data.materials.new(m); o.data.materials.clear(); o.data.materials.append(mat); o.data.polygons.foreach_set('material_index', np.zeros(len(o.data.polygons), np.int32)); print('LOOK', n, len(o.data.vertices), 'points', sum(len(p.vertices) - 2 for p in o.data.polygons), 'triangles')
    bpy.ops.wm.save_as_mainfile(filepath=W + '/outfit.blend')
else:
    import bpy, numpy as np
    W = os.path.dirname(os.path.dirname(f_)) + '/work'; s = bpy.context.scene; o = bpy.data.objects[ARG[1] + '_new']; N = dict(Body=4096, Metal=1024, Skin=2048)[ARG[1]]; s.render.engine = 'CYCLES'; s.cycles.device = 'CPU'; s.render.bake.margin = 0; s.render.bake.use_clear = True
    for q in s.objects: q.hide_render = q.name not in ('Body_new', 'Metal_new', 'Skin_new'); q.hide_set(q.hide_render)
    for q in o.data.uv_layers: q.active_render = q.name == 'UVMap'
    o.data.uv_layers.active = o.data.uv_layers['UVMap']; bpy.ops.object.select_all(action='DESELECT'); o.select_set(True); bpy.context.view_layer.objects.active = o
    def attr(n): return lambda T: (lambda q: (setattr(q, 'attribute_name', n), q.outputs['Color'])[1])(T.nodes.new('ShaderNodeAttribute'))
    def geo(n): return lambda T: T.nodes.new('ShaderNodeNewGeometry').outputs[n]
    def uvm(T): q = T.nodes.new('ShaderNodeUVMap'); q.uv_map = 'along'; return q.outputs[0]
    def ao(T): q = T.nodes.new('ShaderNodeAmbientOcclusion'); q.samples = 12; q.inputs['Distance'].default_value = .045; return q.outputs['Color']
    how = dict(at=geo('Position'), facing=geo('Normal'), tint=attr('tint'), tag=attr('tag'), along=uvm, ao=ao)
    for n in ARG[2:]:
        size = N // 4 if n == 'ao' and N > 2048 else N; m = o.data.materials[0]; m.use_nodes = True; T = m.node_tree; T.nodes.clear(); out = T.nodes.new('ShaderNodeOutputMaterial'); im = bpy.data.images.new(n, size, size, float_buffer=True, alpha=True); im.colorspace_settings.name = 'Non-Color'; im.generated_color = (0, 0, 0, 0); em = T.nodes.new('ShaderNodeEmission'); T.links.new(how[n](T), em.inputs[0]); T.links.new(em.outputs[0], out.inputs[0]); t = T.nodes.new('ShaderNodeTexImage'); t.image = im; T.nodes.active = t; s.cycles.samples = 6 if n == 'ao' else 1; bpy.ops.object.bake(type='EMIT'); a = np.empty(size * size * 4, np.float32); im.pixels.foreach_get(a); np.save(f'{W}/map_{ARG[1]}_{n}.npy', a.reshape(size, size, 4)); bpy.data.images.remove(im); print('LOOK map', ARG[1], n)
