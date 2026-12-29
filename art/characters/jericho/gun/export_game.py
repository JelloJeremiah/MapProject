"""Makes the lighter copy of a gun for the game: one model whose colors and shine are stored in its corners, so it needs no pictures.
Run: blender -b --factory-startup -P export_game.py -- sleek      (or rust, or copper). Writes characters/jericho/guns/<look>.glb.
In a corner's color: red, green and blue are the square root of the color (dark steel keeps its fine steps), alpha is how shiny it is.
For the summoning (scripts/gun.gd, shaders/gun_build.gdshaderinc) every corner knows its part (UV), and the model carries lists in its extras: each part's middle, when it forms (ORDER),
where it hovers and how far it is turned before it locks in place, and the spots where grains of dust land. Lengths there are whole tenths of a millimetre, angles and times thousandths.
The surfaces: Solid, Strip (the scarf's end, which hangs), Phase (the flowing energy), Glow (little lamps), Gem and Glass."""
import bpy, sys, os, math, random, time
from mathutils import Vector
from mathutils.bvhtree import BVHTree
LOOK = sys.argv[sys.argv.index('--') + 1]; HERE = os.path.dirname(os.path.abspath(__file__)); OUT = os.path.join(HERE, '..', '..', '..', '..', 'characters', 'jericho', 'guns'); os.makedirs(OUT, exist_ok=True)
ORDER = [('grip',), ('scarf_strip', 'pommel', 'grip_scale'), ('frame', 'receiver', 'lower_strap'), ('trigger', 'guard', 'hammer'), ('drum',), ('ampoule',), ('yoke', 'pivot', 'top_strap', 'side_plate'), ('barrel', 'lance', 'shoulder'),
    ('spine', 'keel', 'barrel_lower', 'bridge'), ('slide', 'barrel_upper', 'armor', 'shard'), ('shroud', 'muzzle'), ('rib', 'rail', 'band', 'inlay', 'dial', 'sight')] # which parts form after which. The hand holds the grip, so that is first
FIRST, LAST, GRAINS = .10, .56, 2800 # when the first and last parts begin to form, as shares of the whole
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
def rank(name):
    fits = [(len(w), i) for i, g in enumerate(ORDER) for w in g if name.startswith(w)] # the longest name that fits wins
    if not fits: print('NOT IN ORDER', name)
    return max(fits)[1] if fits else 9
def game(v, k=10000): return [round(v[0] * k), round(v[2] * k), round(-v[1] * k)] # Blender's axes to the game's
groups = {}; parts = []; step = (LAST - FIRST) / (len(ORDER) - 1)
for o in ns['PIECES']: groups.setdefault(rank(o.name), []).append(o.name)
for i, o in enumerate(ns['PIECES']):
    g = rank(o.name); mates = groups[g]; when = FIRST + step * (g + .9 * mates.index(o.name) / len(mates)); still = o.name.startswith(('grip', 'scarf_strip', 'pommel')) # these stay in the hand
    if still: when = FIRST + step * g
    away = Vector(o['apart']); away = Vector((0, 0, 0)) if still else away.normalized() * min(max(away.length * 1.2, .08), .16)
    parts += [*game(o.matrix_world.translation), round(when * 1000), *game(away), 0 if still else round(rnd.choice((-1, 1)) * rnd.uniform(.35, .9) * 1000)]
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
bpy.context.view_layer.objects.active = obs[0]; bpy.ops.object.join(); g = bpy.context.object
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
def lowest(f): return min((v.co.z for v in g.data.vertices if abs(v.co.y - f) < .02 and abs(v.co.x) < .03), default=None)
print('RESULT', LOOK, sum(count.values()), count, 'parts', len(parts) // 8, 'grains', len(grains) // 4, 'below', {f: round(lowest(f / 100) or 9, 4) for f in (14, 16, 18, 20, 24)}, 'front', round(max(v.co.y for v in g.data.vertices), 4), 'wide', [round(max(v.co.x for v in g.data.vertices), 3)])
bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, LOOK + '.glb'), export_format='GLB', use_selection=True, export_apply=False, export_animations=False, export_vertex_color='ACTIVE', export_all_vertex_colors=False, export_active_vertex_color_when_no_material=True, export_tangents=False, export_yup=True, export_texcoords=True, export_extras=True)
print('DONE', round(time.time() - t0, 1))
