"""Builds all of Yuna's pieces, lays them out flat for painting, works out what follows which bone, and saves the maps paint.py paints from.
blender -b --factory-startup --python-exit-code 1 -P bake.py [-- quick]"""
import sys, os; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from shapes import *; import metal, cloth, hair, katana, time
t0 = time.time(); say = lambda *a: print('LOOK', round(time.time() - t0, 1), *a); SIZE = 1024 if 'quick' in sys.argv else 4096
bpy.ops.wm.read_factory_settings(use_empty=True); s = bpy.context.scene; metal.build(); say('metal'); cloth.build(); hair.build(); katana.build(); say(len(PARTS), 'pieces')
names = []; groups = dict(Body=[], Metal=[], Hair=[], Glow=[])
def unseen(o):      # lining and shirt that nothing ever shows, which would only poke through when she lifts an arm
    if o['of'] not in ('jacket', 'sleeve_l', 'shirt'): return
    b = bmesh.new(); b.from_mesh(o.data); e = b.faces.layers.int.get('edge'); gone = []
    for f in b.faces:
        c = f.calc_center_median(); x = abs(c.x)
        if o['of'] == 'shirt': hide = c.z > 1.12 and (x > .112 or c.y > .02)
        else: hide = f[e] == 2 and (o['of'] == 'sleeve_l' or not (c.z < 1.11 or x < .11 and (c.y < 0 or c.z > 1.33)))
        if hide: gone.append(f)
    bmesh.ops.delete(b, geom=gone, context='FACES'); b.to_mesh(o.data); b.free()
for o, w in PARTS:
    unseen(o)
    p = points(o); Wt = {o['bone']: np.ones(len(p))} if o['bone'] else {k: np.broadcast_to(v, len(p)) for k, v in w(p).items()}; total = np.maximum(sum(np.maximum(v, 0) for v in Wt.values()), 1e-6)
    o.vertex_groups.clear()
    for k, v in Wt.items():
        v = np.maximum(v, 0) / total; g = o.vertex_groups.new(name=k)
        for i in np.nonzero(v > .004)[0]: g.add([int(i)], float(v[i]), 'REPLACE')
    if o['of'] not in names: names.append(o['of'])
    n = len(o.data.polygons); e = np.zeros(n, np.int32); o.data.attributes['edge'].data.foreach_get('value', e); col = np.tile((*hexa(o['colour']), 1), (n, 1))
    if o.get('inside'): col[e == 2] = (*hexa(o['inside']), 1)
    c = o.data.attributes.new('tint', 'FLOAT_COLOR', 'CORNER'); lo = np.repeat(col, [len(q.loop_indices) for q in o.data.polygons], 0); c.data.foreach_set('color', lo.astype(np.float32).ravel())
    tag = o.data.attributes.new('tag', 'FLOAT_COLOR', 'CORNER'); lt = np.repeat(np.stack([np.full(n, names.index(o['of'])), e, np.full(n, float(p[:, 0].mean() < -.001)), np.ones(n)], 1), [len(q.loop_indices) for q in o.data.polygons], 0); tag.data.foreach_set('color', lt.astype(np.float32).ravel())
    if 'along' not in o.data.uv_layers: o.data.uv_layers.new(name='along')
    if 'UVMap' not in o.data.uv_layers: o.data.uv_layers.new(name='UVMap')
    groups['Hair' if o['kind'] == 'hair' else 'Glow' if o['kind'] == 'glow' else 'Metal' if o['kind'] in ('metal', 'dark', 'rubber') else 'Body'].append(o)
json.dump(dict(names=names, joints={k: list(map(float, v)) for k, v in JOINTS.items()}), open(W + '/parts.json', 'w'))
def pick(*obs): bpy.ops.object.select_all(action='DESELECT'); [o.select_set(True) for o in obs]; bpy.context.view_layer.objects.active = obs[0]
def grid_uv(o):      # garments and straps lie flat by themselves, at their true size
    me = o.data; a = np.empty(len(me.loops) * 2, np.float32); me.uv_layers['along'].data.foreach_get('uv', a); a = a.reshape(-1, 2); e = np.zeros(len(me.polygons), np.int32); me.attributes['edge'].data.foreach_get('value', e); e = np.repeat(e, [len(q.loop_indices) for q in me.polygons]); P = points(o); size = np.ptp(P, 0)
    w, h = dict(jacket=(.80, .36), sleeve_l=(.42, .40), hood=(.62, .52), shirt=(.62, .28), strap=(.04, 1), strap_tail=(.02, 1)).get(o['of'], (0, 0))
    if not w: return False
    q = a * (w, h); q[e == 2] = q[e == 2] * .35 + (5, 0); me.uv_layers['UVMap'].data.foreach_set('uv', q.ravel()); return True
for n in ('Body', 'Metal'):
    flat = [o for o in groups[n] if grid_uv(o)]; other = [o for o in groups[n] if o not in flat]
    for o in groups[n]: o.data.uv_layers.active = o.data.uv_layers['UVMap']
    pick(*other); bpy.ops.object.mode_set(mode='EDIT'); bpy.ops.mesh.select_all(action='SELECT'); bpy.ops.uv.smart_project(angle_limit=math.radians(50), island_margin=.0, scale_to_bounds=False, correct_aspect=False); bpy.ops.object.mode_set(mode='OBJECT')
    for o in other:      # every piece in proportion to its true size; inner and hidden things smaller
        me = o.data; me.calc_loop_triangles(); u = np.empty(len(me.loops) * 2, np.float32); me.uv_layers['UVMap'].data.foreach_get('uv', u); u = u.reshape(-1, 2); T = np.array([t.loops for t in me.loop_triangles]); d1, d2 = u[T[:, 1]] - u[T[:, 0]], u[T[:, 2]] - u[T[:, 0]]; au = np.abs(d1[:, 0] * d2[:, 1] - d1[:, 1] * d2[:, 0]).sum() / 2; k = math.sqrt(sum(p.area for p in me.polygons) / max(au, 1e-12)) * (.45 if 'core' in o.name or 'muscle' in o.name or 'groin' in o.name else 1.) * (1.5 if o['of'].startswith(('sheath', 'guard', 'flap', 'pommel')) else 1); u = u * k + (np.random.default_rng(abs(hash(o.name)) % 9999).random(2) * 0 + (9, 0)); me.uv_layers['UVMap'].data.foreach_set('uv', u.ravel())
    pick(*groups[n]); bpy.ops.object.join(); o = bpy.context.view_layer.objects.active; o.name = n; o.data.uv_layers.active = o.data.uv_layers['UVMap']; bpy.ops.object.mode_set(mode='EDIT'); bpy.ops.mesh.select_all(action='SELECT'); bpy.ops.uv.select_all(action='SELECT'); bpy.ops.uv.pack_islands(rotate=False, scale=True, margin_method='FRACTION', margin=.0012, shape_method='AABB'); bpy.ops.object.mode_set(mode='OBJECT'); groups[n] = o; say(n, 'laid flat')
for n in ('Hair', 'Glow'): pick(*groups[n]); bpy.ops.object.join(); groups[n] = bpy.context.view_layer.objects.active; groups[n].name = n
for n, o in groups.items(): o.data.materials.clear(); o.data.materials.append(bpy.data.materials.new(dict(Body='Paint', Hair='Hair', Metal='Metal', Glow='Glow')[n]))
for n in ('Body', 'Metal', 'Hair', 'Glow'):
    for p in groups[n].data.polygons: p.material_index = 0
# ---- maps for painting: where each dot of the picture is on her, which way it faces, whose it is, and how hidden it is
for o in groups.values():
    for q in list(o.data.uv_layers): q.active_render = q.name == 'UVMap'
    o.data.uv_layers.active = o.data.uv_layers['UVMap']
s.render.engine = 'CYCLES'; s.cycles.device = 'CPU'; s.render.bake.margin = 0; s.render.bake.use_clear = True; s.world = bpy.data.worlds.new('w'); s.world.light_settings.distance = .035
def bake(o, name, make, size, samples=1):
    m = o.data.materials[0]; m.use_nodes = True; T = m.node_tree; T.nodes.clear(); out = T.nodes.new('ShaderNodeOutputMaterial'); im = bpy.data.images.new(name, size, size, float_buffer=True, alpha=True); im.colorspace_settings.name = 'Non-Color'; im.generated_color = (0, 0, 0, 0); em = T.nodes.new('ShaderNodeEmission'); T.links.new(make(T), em.inputs[0]); T.links.new(em.outputs[0], out.inputs[0]); t = T.nodes.new('ShaderNodeTexImage'); t.image = im; T.nodes.active = t; s.cycles.samples = samples; pick(o); bpy.ops.object.bake(type='EMIT'); a = np.empty(size * size * 4, np.float32); im.pixels.foreach_get(a); a = a.reshape(size, size, 4); np.save(f'{W}/map_{o.name}_{name}.npy', a[..., :4].astype(np.float32)); bpy.data.images.remove(im)
def attr(n): return lambda T: (lambda q: (setattr(q, 'attribute_name', n), q.outputs['Color'])[1])(T.nodes.new('ShaderNodeAttribute'))
def geo(n): return lambda T: T.nodes.new('ShaderNodeNewGeometry').outputs[n]
def uvm(T): q = T.nodes.new('ShaderNodeUVMap'); q.uv_map = 'along'; return q.outputs[0]
def ao(T): q = T.nodes.new('ShaderNodeAmbientOcclusion'); q.samples = 12; q.inputs['Distance'].default_value = .045; return q.outputs['Color']
for o in (groups['Body'], groups['Metal']):
    for n, f in (('at', geo('Position')), ('facing', geo('Normal')), ('tint', attr('tint')), ('tag', attr('tag')), ('along', uvm)): bake(o, n, f, SIZE)
    bake(o, 'ao', ao, min(SIZE, 2048), 6); say(o.name, 'mapped')
bpy.ops.wm.save_as_mainfile(filepath=W + '/model.blend'); say('triangles', {n: sum(len(p.vertices) - 2 for p in o.data.polygons) for n, o in groups.items()})
