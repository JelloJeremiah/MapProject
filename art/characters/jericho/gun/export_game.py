"""Makes the lighter copy of a gun for the game: one model whose colors and shine are stored in its corners, so it needs no pictures.
Run: blender -b --factory-startup -P export_game.py -- sleek      (or rust, or copper). Writes characters/jericho/guns/<look>.glb.
In a corner's color: red, green and blue are the square root of the color (dark steel keeps its fine steps), alpha is how shiny it is.
For the summoning (scripts/gun.gd, shaders/gun_build.gdshaderinc) every corner knows its part (UV), and the model carries lists in its extras: each part's middle, when it starts to form (BACK and LAYERS),
where it floats and how far it is turned, how long it forms and how long it floats, and the spots where grains of dust land. Lengths there are whole tenths of a millimetre, angles and times thousandths.
The surfaces: Solid, Strip (the scarf's end, which hangs), Phase (the flowing energy), Glow (little lamps), Gem and Glass."""
import bpy, bmesh, sys, os, math, random, time
from mathutils import Vector
from mathutils.bvhtree import BVHTree
LOOK = sys.argv[sys.argv.index('--') + 1]; HERE = os.path.dirname(os.path.abspath(__file__)); OUT = os.path.join(HERE, '..', '..', '..', '..', 'characters', 'jericho', 'guns'); os.makedirs(OUT, exist_ok=True)
# When parts start to form, as shares of the whole. The back of the gun comes first and at once, in the hand that just shot out. Then the drum, and the front from the drum to the muzzle, layer over layer.
BACK = dict(grip=.09, frame=.10, receiver=.10, grip_scale=.11, pommel=.11, scarf_strip=.12, lower_strap=.12, guard=.13, hammer=.13, side_plate=.14, trigger=.14, top_strap=.15, dial=.16)
MIDDLE = dict(drum=.17, ampoule=.20, yoke=.21, pivot=.21)
LAYERS = [('barrel', 'lance', 'barrel_lower', 'bridge'), ('spine', 'keel', 'shoulder'), ('slide', 'barrel_upper', 'armor', 'shard', 'shroud', 'muzzle'), ('band', 'rib', 'rail', 'inlay', 'sight')]
FRONT, SPREAD, LAYER = .24, .24, .032 # when the front begins, how much later the muzzle is than the drum, and each layer than the one below
LONG, CUT = .20, .10 # parts longer than LONG metres are cut into lengths of about CUT
GRAINS = 4600
# What moves when it fires (scripts/gun.gd turns, drops and pushes these): the drum with its crystals, the hammer, the trigger and what slides back.
ROLES = {1: ('drum', 'ampoule'), 2: 'hammer', 3: 'trigger', 4: ('slide', 'sight', 'muzzle', 'shroud')}
SMALL = .0004 # square metres: only faces below this get dirt and shade in their corners, or it would smear over whole plates
ns = {'DETAIL': .5}; t0 = time.time()
for f in ('shape.py', *{'rust': ['finish.py'], 'copper': ['sleek.py', 'copper.py']}.get(LOOK, [LOOK + '.py']), 'energy.py'): exec(open(os.path.join(HERE, f), encoding='utf-8').read(), ns)
bpy.context.view_layer.update()
def kind(name): return 'Phase' if name.startswith('Phase') else 'Glow' if name.startswith('Element') else 'Gem' if name.startswith('Gem') else 'Glass' if name == 'Glass' else 'Solid'
def look_of(m):
    k = kind(m.name); c = list(m.diffuse_color[:3]); shine = 0.
    if k == 'Solid':
        b = next(n for n in m.node_tree.nodes if n.type == 'BSDF_PRINCIPLED'); r = b.inputs['Roughness']; rough = r.default_value
        if r.links: q = r.links[0].from_node; rough = (q.inputs['To Min'].default_value + q.inputs['To Max'].default_value) / 2
        shine = b.inputs['Metallic'].default_value * min(1, 1.2 - rough)
    if shine and max(c) - min(c) < .25 * max(c): c = [v * w for v, w in zip(c, (1.16, 1., .80))] # gray steel mirrors a blue sky in the game, so it starts a little warm
    if k in ('Glow', 'Gem'): c = [min(1, v * .75 + w * .35) for v, w in zip(c, ns['shades'](m)[-1])] if k == 'Glow' else c
    return k, [math.sqrt(max(v, 0)) for v in c], shine
KINDS = ['Solid', 'Strip', 'Phase', 'Glow', 'Gem', 'Glass']; made = {k: bpy.data.materials.new('Game' + k) for k in KINDS}
# ---------- long parts are cut into lengths, each closed at its ends ----------
def cut_up(o, planes):
    me = o.data; me.attributes.new('N', 'FLOAT_VECTOR', 'CORNER').data.foreach_set('vector', [c for n in me.corner_normals for c in n.vector]); made_ = []
    for k in range(len(planes) + 1):
        bm = bmesh.new(); bm.from_mesh(me); keep = bm.loops.layers.float_vector['N']
        for at, no in ([(planes[k - 1][0], -planes[k - 1][1])] if k else []) + ([planes[k]] if k < len(planes) else []):
            edge = [e for e in bmesh.ops.bisect_plane(bm, geom=bm.verts[:] + bm.edges[:] + bm.faces[:], plane_co=at - o.matrix_world.translation, plane_no=no, clear_outer=True)['geom_cut'] if isinstance(e, bmesh.types.BMEdge)]
            shell = {}; # every closed body is closed again by itself
            for v in {v for e in edge for v in e.verts}:
                if v in shell: continue
                todo = [v]; shell[v] = v
                while todo:
                    for e in todo.pop().link_edges:
                        for w in e.verts:
                            if w not in shell: shell[w] = v; todo.append(w)
            loops = {}
            for e in edge: loops.setdefault(shell[e.verts[0]], []).append(e)
            for es in loops.values():
                for face in [q for q in bmesh.ops.triangle_fill(bm, use_beauty=True, use_dissolve=False, edges=es, normal=no)['geom'] if isinstance(q, bmesh.types.BMFace)]:
                    if face.normal.dot(no) < 0: face.normal_flip()
                    face.material_index = es[0].link_faces[0].material_index; face.smooth = True
                    for l in face.loops: l[keep] = no
        if not bm.faces: bm.free(); continue
        new = bpy.data.meshes.new(o.name); 
        for m in me.materials: new.materials.append(m)
        bm.to_mesh(new); bm.free()
        if 'custom_normal' in new.attributes: new.attributes.remove(new.attributes['custom_normal'])
        new.normals_split_custom_set([d.vector.normalized() if d.vector.length > 0 else Vector((0, 0, 1)) for d in new.attributes['N'].data]); new.attributes.remove(new.attributes['N'])
        q = bpy.data.objects.new(f'{o.name}.{k}', new); ns['COL'].objects.link(q); q.matrix_world = o.matrix_world.copy(); q['apart'] = list(o['apart']); q['length'] = k + 1; made_.append(q)
    return made_
def ends(o): ys = [(o.matrix_world @ v.co).y for v in o.data.vertices]; return min(ys), max(ys)
whole_ones, ns['PIECES'][:] = list(ns['PIECES']), []
for o in whole_ones:
    lo, hi = ends(o); n = min(round((hi - lo) / CUT), 3 if o.name in ('spine', 'lance') else 9)
    if hi - lo < LONG or n < 2 or o.name.startswith(('scarf', 'grip')): ns['PIECES'].append(o); continue
    pick = random.Random(o.name.rsplit('_', 1)[0] if o.name.endswith(('_l', '_r', '_left', '_right')) else o.name); lean = pick.choice((-1, 1)) * pick.uniform(.25, .5) # slanted cuts, the same on both sides
    ns['PIECES'] += cut_up(o, [(Vector((0, lo + (hi - lo) * (i + pick.uniform(-.22, .22)) / n, .06)), Vector((0, 1, lean)).normalized()) for i in range(1, n)]); bpy.data.objects.remove(o)
bpy.context.view_layer.update()
# ---------- what is near each small face ----------
P0, F0 = [], []
for o in ns['PIECES']:
    if o.name.startswith('ampoule'): continue
    n = len(P0); P0 += [o.matrix_world @ v.co for v in o.data.vertices]; F0 += [[n + i for i in p.vertices] for p in o.data.polygons]
tree = BVHTree.FromPolygons(P0, F0); rnd = random.Random(1); rays = []
while len(rays) < 20:
    v = Vector((rnd.uniform(-1, 1), rnd.uniform(-1, 1), rnd.uniform(-1, 1)))
    if .1 < v.length < 1: rays.append(v.normalized())
def open_at(at, n):
    hits = 0
    for r in rays:
        d = (n * 1.05 + r).normalized()
        if tree.ray_cast(at + n * .0002, d, .012)[0]: hits += 1
    return 1 - hits / len(rays)
# ---------- how it comes together ----------
def among(name, words): return max((w for w in words if name.startswith(w)), key=len, default=None) # the longest name that fits wins
def game(v, k=10000): return [round(v[0] * k), round(v[2] * k), round(-v[1] * k)] # Blender's axes to the game's
parts = []; crystals = 0; sides = 1; roles, middles = [], {}
for i, o in enumerate(ns['PIECES']):
    box = [o.matrix_world @ Vector(c) for c in o.bound_box]; mid = sum(box, Vector()) / 8; ahead = min(max((mid.y - .12) / .5, 0), 1)
    name = among(o.name, [*BACK, *MIDDLE, *(w for l in LAYERS for w in l)]); away = Vector(o['apart']).normalized(); still = o.name.startswith(('grip', 'scarf_strip', 'pommel')) # these stay in the hand
    if name in BACK: when, form, floats, far = BACK[name], .05, .3, .06
    elif name in MIDDLE: when, form, floats, far = MIDDLE[name] + .012 * crystals * (name == 'ampoule'), .07, .5, .10; crystals += name == 'ampoule'
    else:
        layer = next((k for k, l in enumerate(LAYERS) if name in l), 2); when = FRONT + SPREAD * ahead + LAYER * layer + rnd.uniform(-.018, .018); form, floats, far = .09, rnd.uniform(.8, 1.25), rnd.uniform(.10, .16)
        if name is None: print('NOT IN ORDER', o.name)
    if o.get('length'): sides = -sides; away = away * .7 + Vector((sides * rnd.uniform(.3, .8), .15 + .4 * ahead, rnd.uniform(-.25, .3))) # lengths of one strip scatter to both sides
    away = Vector((0, 0, 0)) if still else away.normalized() * far
    roles.append(next((k for k, w in ROLES.items() if o.name.startswith(w)), 0)); middles.setdefault(o.name.split('.')[0], mid)
    parts += [*game(mid), round(when * 1000), *game(away), 0 if still else round(rnd.choice((-1, 1)) * rnd.uniform(.35, .9) * 1000), round(form * 1000), round(floats * 1000)]
    while o.data.uv_layers: o.data.uv_layers.remove(o.data.uv_layers[0])
    o.data.uv_layers.new(name='Part').data.foreach_set('uv', [i, 0.] * len(o.data.loops))
# ---------- colors ----------
cache = {}
for o in ns['PIECES']:
    me = o.data; mats = [s.material for s in o.material_slots]
    for m in mats:
        if m.name not in cache: cache[m.name] = look_of(m)
    a = me.color_attributes.new('Color', 'FLOAT_COLOR', 'CORNER'); data = [0.] * (4 * len(me.loops)); index = []
    for p in me.polygons:
        k, c, shine = cache[mats[p.material_index].name]
        if k == 'Solid' and o.name == 'scarf_strip': k = 'Strip'
        dim = 1.
        if k == 'Solid' and p.area < SMALL: dim = .42 + .58 * open_at(o.matrix_world @ p.center, p.normal)
        for l in p.loop_indices: data[l * 4:l * 4 + 4] = [v * math.sqrt(dim) for v in c] + [shine * dim]
        index.append(KINDS.index(k))
    a.data.foreach_set('color', data); me.color_attributes.active_color = a
    me.materials.clear()
    for k in KINDS: me.materials.append(made[k])
    me.polygons.foreach_set('material_index', index)
    o.animation_data_clear(); o.delta_location = (0, 0, 0); o.delta_rotation_euler = (0, 0, 0)
obs = ns['PIECES']; bpy.context.view_layer.update()
for o in bpy.data.objects: o.select_set(o in obs)
bpy.context.view_layer.objects.active = obs[0]; CRYSTALS = {o.name.split('.')[0]: i for i, o in enumerate(obs) if o.name.startswith('ampoule')}; print('NAMES', sorted({o.name.split('.')[0] for o in obs}))
ham = [o.matrix_world @ Vector(c) for o in obs if o.name.startswith('hammer') for c in o.bound_box]; HINGE = game(Vector((0, sum(v.y for v in ham) / len(ham), min(v.z for v in ham)))) if ham else [0, 0, 0]
bpy.ops.object.join(); g = bpy.context.object
g.parent = None; bpy.ops.object.transform_apply(location=True, rotation=True, scale=True); g.name = g.data.name = 'Gun'
g.data.calc_loop_triangles(); count = {}
for t in g.data.loop_triangles: k = KINDS[t.material_index]; count[k] = count.get(k, 0) + 1
# grains of dust, more on big parts but some on each
area, tris, by = {}, {}, g.data.uv_layers['Part'].data
for t in g.data.loop_triangles:
    i = round(by[t.loops[0]].uv[0]); tris.setdefault(i, []).append(t); area[i] = area.get(i, 0) + t.area
whole = sum(a ** .6 for a in area.values()); grains = []
for i in tris:
    n = max(12, round(GRAINS * area[i] ** .6 / whole))
    for t in rnd.choices(tris[i], [t.area for t in tris[i]], k=n):
        a, b = sorted((rnd.random(), rnd.random())); p = [g.data.vertices[v].co for v in t.vertices]; grains += [*game(p[0] * a + p[1] * (b - a) + p[2] * (1 - b)), i]
g['parts'] = parts; g['grains'] = grains
# The part each crystal is, in the order fire, ice, storm, wind, earth, void; the drum's middle; the hinge of the hammer; and the mouth of the barrel.
order = [o_name for o_name in ('ampoule_' + e.name[7:].lower() for e in ns['ELEMENTS'])]; names = list(middles)
g['roles'] = roles; g['crystals'] = [CRYSTALS[n] for n in order]; g['hub'] = game(middles['drum']); g['hinge'] = HINGE
low = min(middles[n].z for n in order); g['mouth'] = game(Vector((0, max(v.co.y for v in g.data.vertices), low)))
def lowest(f): return min((v.co.z for v in g.data.vertices if abs(v.co.y - f) < .02 and abs(v.co.x) < .03), default=None)
print('RESULT', LOOK, sum(count.values()), count, 'parts', len(parts) // 10, 'grains', len(grains) // 4, 'below', {f: round(lowest(f / 100) or 9, 4) for f in (14, 16, 18, 20, 24)}, 'front', round(max(v.co.y for v in g.data.vertices), 4), 'wide', [round(max(v.co.x for v in g.data.vertices), 3)])
bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, LOOK + '.glb'), export_format='GLB', use_selection=True, export_apply=False, export_animations=False, export_vertex_color='ACTIVE', export_all_vertex_colors=False, export_active_vertex_color_when_no_material=True, export_tangents=False, export_yup=True, export_texcoords=True, export_extras=True)
print('DONE', round(time.time() - t0, 1))
