"""Turns the battle form into something the game can run: fine detail (panel lines, screws, slots) becomes pictures, hidden sides go, and what is left is laid out flat.
Saves work/battle_model.blend and the maps game_paint.py paints from. Run live.py first (it keeps yuna_battle.blend), then
blender -b --factory-startup --python-exit-code 1 -P game.py [-- quick]"""
import sys, os; D = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, os.path.join(os.path.dirname(D), 'build'))
from shapes import *; import time
t0 = time.time(); say = lambda *a: print('LOOK', round(time.time() - t0, 1), *a, flush=True); SIZE = 1024 if 'quick' in sys.argv else 4096
bpy.ops.wm.open_mainfile(filepath=D + '/yuna_battle.blend'); s = bpy.data.scenes['YunaBattle']; bpy.context.window.scene = s
for n in ('YunaBase', 'YunaLight'):
    for o in list(bpy.data.collections[n].all_objects) if n in bpy.data.collections else []: bpy.data.objects.remove(o)
P = [o for o in s.objects if o.type == 'MESH' and 'kind' in o]
for o in P: o.modifiers.clear(); o.hide_render = o.hide_viewport = False; o.rotation_euler = (0, 0, 0); o.parent = None
[bpy.data.objects.remove(o) for o in list(s.objects) if o not in P]
FINE = ('b_line', 'x_facet', 'x_rivet', 'x_neck_seam', 'sheath_mark', 'x_dot')
fine = [o for o in P if o['of'].startswith(FINE)]; low = [o for o in P if o not in fine]; glow = [o for o in P if o['kind'] == 'glow' and o not in fine]; low = [o for o in low if o['kind'] != 'glow']; glass = [o for o in low if o['kind'] == 'glass']; low = [o for o in low if o['kind'] != 'glass']
count = lambda L: sum(len(p.vertices) - 2 for o in L for p in o.data.polygons); say('pieces', len(low), len(fine), 'triangles', count(low), count(fine), count(glow), count(glass))
def pick(*obs): bpy.ops.object.select_all(action='DESELECT'); [o.select_set(True) for o in obs]; bpy.context.view_layer.objects.active = obs[0]
# ---- sides nobody can ever see: anything close over them, whichever way they look out
V_, F_ = [], []
for o in low + glass:
    n = len(V_); V_ += [v.co.copy() for v in o.data.vertices]; F_ += [tuple(n + i for i in p.vertices) for p in o.data.polygons]
tree = BVHTree.FromPolygons(V_, F_); way = [V((math.sin(a) * math.cos(b), math.sin(a) * math.sin(b), math.cos(a))) for a, m in ((.05, 1), (.45, 5), (.85, 8), (1.15, 9)) for b in np.arange(m) * 2 * math.pi / m]; gone = 0
for o in low:
    b = bmesh.new(); b.from_mesh(o.data); dead = []; reach = .012 if o['kind'] == 'rubber' else .030
    for f in b.faces:
        n = f.normal; x = n.orthogonal().normalized(); y = n.cross(x); c = f.calc_center_median(); spots = [c] + [c.lerp(v.co, .86) for v in f.verts] if f.calc_area() > 3e-6 else [c]; seen, limit = 0, .05 * len(spots) * len(way)      # a glimpse from the very edge does not count
        for p in spots:
            for d in way: seen += tree.ray_cast(p + n * 2e-4, x * d.x + y * d.y + n * d.z, reach)[0] is None
            if seen > limit: break
        if seen <= limit: dead.append(f)
    gone += len(dead); bmesh.ops.delete(b, geom=dead, context='FACES'); b.to_mesh(o.data); b.free()
[(low.remove(o), bpy.data.objects.remove(o)) for o in list(low) if not len(o.data.polygons)]; say('hidden sides', gone, 'left', count(low))
# ---- flat runs of small faces become one; long bevels keep a single slope
for o in low:
    if o['kind'] in ('rubber',) and count([o]) > 260: use(o, 'DECIMATE', ratio=.62, use_collapse_triangulate=False)
    b = bmesh.new(); b.from_mesh(o.data); bmesh.ops.dissolve_limit(b, angle_limit=math.radians(4.0 if o['kind'] != 'rubber' else 2.5), verts=b.verts, edges=b.edges, delimit={'MATERIAL'}); bmesh.ops.dissolve_degenerate(b, dist=1e-5, edges=b.edges); bmesh.ops.triangulate(b, faces=[f for f in b.faces if len(f.verts) > 4]); b.to_mesh(o.data); b.free()
say('after joining flats', count(low))
# ---- what each spot is, for painting
names, kinds = [], []
for o in low + glass + glow:
    me = o.data; k = o['of']
    if k not in names: names.append(k); kinds.append(o['kind'])
    n = len(me.polygons); e = np.zeros(n, np.int32); 'edge' in me.attributes and me.attributes['edge'].data.foreach_get('value', e); corners = [len(q.loop_indices) for q in me.polygons]; tint = me.attributes.new('tint', 'FLOAT_COLOR', 'CORNER'); tint.data.foreach_set('color', np.tile(np.float32((*hexa(o['colour']), 1)), (len(me.loops), 1)).ravel())
    t = np.repeat(np.stack([np.full(n, names.index(k)), e, np.full(n, float(points(o)[:, 0].mean() < -.001)), np.ones(n)], 1), corners, 0); a = me.attributes.new('tag', 'FLOAT_COLOR', 'CORNER'); a.data.foreach_set('color', t.astype(np.float32).ravel())
    if 'along' not in me.uv_layers: me.uv_layers.new(name='along')
    [me.uv_layers.remove(q) for q in list(me.uv_layers) if q.name != 'along']; me.uv_layers.new(name='UVMap'); me.uv_layers.active = me.uv_layers['UVMap']; me.materials.clear()
    at = me.attributes.new('drawn', 'INT', 'FACE'); at.data.foreach_set('value', np.full(n, int(bool(o.get('drawn'))), np.int32))
json.dump(dict(names=names, kinds=kinds), open(W + '/battle_parts.json', 'w'))
pick(*low); bpy.ops.object.mode_set(mode='EDIT'); bpy.ops.mesh.select_all(action='SELECT'); bpy.ops.uv.smart_project(angle_limit=math.radians(48), island_margin=0., scale_to_bounds=False, correct_aspect=False); bpy.ops.object.mode_set(mode='OBJECT')
for o in low:      # every piece at its true size, soft dark things a little smaller, the chest and head larger
    me = o.data; me.calc_loop_triangles(); u = np.empty(len(me.loops) * 2, np.float32); me.uv_layers['UVMap'].data.foreach_get('uv', u); u = u.reshape(-1, 2); T = np.array([t.loops for t in me.loop_triangles]); d1, d2 = u[T[:, 1]] - u[T[:, 0]], u[T[:, 2]] - u[T[:, 0]]; au = np.abs(d1[:, 0] * d2[:, 1] - d1[:, 1] * d2[:, 0]).sum() / 2; k = math.sqrt(sum(p.area for p in me.polygons) / max(au, 1e-12)); q = o['of']; z = points(o)[:, 2].mean()
    k *= .55 if any(w in q for w in ('_under', 'gasket', 'core', 'torso')) else .8 if o['kind'] == 'rubber' else 1.35 if z > 1.12 and o['kind'] == 'paint' else 1.; me.uv_layers['UVMap'].data.foreach_set('uv', (u * k).ravel())
def together(L, name): pick(*L); bpy.ops.object.join() if len(L) > 1 else None; o = bpy.context.view_layer.objects.active; o.name = o.data.name = name; return o
body = together(low, 'Armor'); bpy.ops.object.mode_set(mode='EDIT'); bpy.ops.mesh.select_all(action='SELECT'); bpy.ops.uv.select_all(action='SELECT'); bpy.ops.uv.pack_islands(rotate=True, rotate_method='AXIS_ALIGNED', scale=True, margin_method='FRACTION', margin=.0005, shape_method='CONVEX'); bpy.ops.object.mode_set(mode='OBJECT'); say('laid flat')
me = body.data; me.calc_loop_triangles(); u = np.empty(len(me.loops) * 2, np.float32); me.uv_layers['UVMap'].data.foreach_get('uv', u); u = u.reshape(-1, 2); T = np.array([t.loops for t in me.loop_triangles]); d1, d2 = u[T[:, 1]] - u[T[:, 0]], u[T[:, 2]] - u[T[:, 0]]; used = np.abs(d1[:, 0] * d2[:, 1] - d1[:, 1] * d2[:, 0]).sum() / 2; area = sum(p.area for p in me.polygons); say('picture used', round(used, 2), 'area', round(area, 2), 'dots a mm', round(math.sqrt(used / area) * 4.096, 2)); json.dump(dict(names=names, kinds=kinds, dots=math.sqrt(used / area)), open(W + '/battle_parts.json', 'w'))
# fine detail speaks in colours: red is cut in, green stands up, blue is painted on, and red with blue is a light in its bed
for o in fine:
    g = o['kind']; c = (0, 1, 0, 1) if o['of'].startswith(('x_rivet', 'x_dot')) else (0, 0, 1, 1) if g == 'mark' else (1, 0, 1, 1) if g == 'glow' else (1, 0, 0, 1); a = o.data.attributes.new('say', 'FLOAT_COLOR', 'CORNER'); a.data.foreach_set('color', np.tile(np.float32(c), (len(o.data.loops), 1)).ravel())
lights = [o for o in fine if o['kind'] == 'glow']; glow += [o.copy() for o in lights]
for o in glow:
    if o.data.users > 1: o.data = o.data.copy()
    o.name not in s.collection.all_objects and s.collection.objects.link(o)
fine = together(fine, 'Fine'); glow = together(glow, 'Glow'); glass = together(glass, 'Glass') if glass else None; fine.hide_render = True
for o, m in ((body, 'Metal'), (glow, 'Glow'), (glass, 'Glass')):
    if o: o.data.materials.clear(); o.data.materials.append(bpy.data.materials.new(m)); [setattr(p, 'material_index', 0) for p in o.data.polygons]
s.render.engine = 'CYCLES'; s.cycles.device = 'CPU'; s.render.bake.margin = 0; s.render.bake.use_clear = True
def bake(name, make, size, samples=1, from_=None):
    src = from_ or body; m = body.data.materials[0]
    def nodes(m, what): m.use_nodes = True; T = m.node_tree; T.nodes.clear(); out = T.nodes.new('ShaderNodeOutputMaterial'); em = T.nodes.new('ShaderNodeEmission'); T.links.new(what(T), em.inputs[0]); T.links.new(em.outputs[0], out.inputs[0]); return T
    if from_: q = bpy.data.materials.new('say'); nodes(q, make); from_.data.materials.clear(); from_.data.materials.append(q); [setattr(p, 'material_index', 0) for p in from_.data.polygons]; T = nodes(m, attr('tint'))
    else: T = nodes(m, make)
    im = bpy.data.images.new(name, size, size, float_buffer=True, alpha=True); im.colorspace_settings.name = 'Non-Color'; im.generated_color = (0, 0, 0, 0); t = T.nodes.new('ShaderNodeTexImage'); t.image = im; T.nodes.active = t; s.cycles.samples = samples
    if from_: from_.hide_render = False; pick(body, from_); bpy.context.view_layer.objects.active = body; bpy.ops.object.bake(type='EMIT', use_selected_to_active=True, cage_extrusion=.0022, max_ray_distance=.0032); from_.hide_render = True
    else: pick(body); bpy.ops.object.bake(type='EMIT')
    a = np.empty(size * size * 4, np.float32); im.pixels.foreach_get(a); np.save(f'{W}/battle_{name}.npy', a.reshape(size, size, 4).astype(np.float16 if name not in ('at', 'tag', 'along') else np.float32)); bpy.data.images.remove(im); say(name)
def attr(n): return lambda T: (lambda q: (setattr(q, 'attribute_name', n), q.outputs['Color'])[1])(T.nodes.new('ShaderNodeAttribute'))
def geo(n): return lambda T: T.nodes.new('ShaderNodeNewGeometry').outputs[n]
def uvm(T): q = T.nodes.new('ShaderNodeUVMap'); q.uv_map = 'along'; return q.outputs[0]
def ao(T): q = T.nodes.new('ShaderNodeAmbientOcclusion'); q.samples = 12; q.inputs['Distance'].default_value = .040; return q.outputs['Color']
for n, f in (('at', geo('Position')), ('facing', geo('Normal')), ('tint', attr('tint')), ('tag', attr('tag')), ('along', uvm)): bake(n, f, SIZE)
bake('fine', attr('say'), SIZE, 4, fine); bake('ao', ao, min(SIZE, 2048), 6)
bpy.data.objects.remove(fine); say('triangles', {o.name: count([o]) for o in (body, glow, glass) if o}); bpy.ops.wm.save_as_mainfile(filepath=W + '/battle_model.blend')
