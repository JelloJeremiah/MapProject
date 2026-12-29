"""Jericho's gun, built from separate pieces that can fly apart and come together.
Run inside Blender:  exec(open('C:/MapProject/art/characters/jericho/gun/shape.py').read())
Sizes are in centimetres: f = forward to the muzzle, u = up, x = to the gun's right. The hand holds it near 0, 0.
In Blender the muzzle points along +Y, so in Godot it points along -Z like the characters.
The empty JerichoGun has a slider, "apart" (0 = whole, 1 = taken apart)."""
import bpy, bmesh, math, random
from mathutils import Vector, Matrix, noise
CM = 0.01; AXIS = 8.0 # height of the drum and the lance
PI = math.pi

# ---------- start clean ----------
for c in [c for c in bpy.data.collections if c.name.startswith('Gun')]:
    for o in list(c.objects): bpy.data.objects.remove(o)
    bpy.data.collections.remove(c)
for m in [m for m in bpy.data.meshes if not m.users]: bpy.data.meshes.remove(m)
for n in ('Cube', 'Light'):
    if n in bpy.data.objects: bpy.data.objects.remove(bpy.data.objects[n])
COL = bpy.data.collections.new('Gun'); bpy.context.scene.collection.children.link(COL)
ROOT = bpy.data.objects.new('JerichoGun', None); COL.objects.link(ROOT); ROOT.empty_display_size = .03
ROOT['apart'] = 0.0; ROOT.id_properties_ui('apart').update(min=0, max=1.5, soft_max=1, description='0 = whole, 1 = taken apart')
PIECES = []

# ---------- materials ----------
def mat(name, color, metal=0., rough=.5, vary=.25, scale=60, worn=None, worn_at=.5, bump=0., grime=.55, streak=(1, 1, 1), heat=None):
    """A painted or metal surface: uneven tone and polish, dirt in the corners, and where asked, chips that show another color."""
    m = bpy.data.materials.get(name) or bpy.data.materials.new(name); m.use_nodes = True; t = m.node_tree; t.nodes.clear(); L = t.links.new
    def N(kind, **k):
        n = t.nodes.new('ShaderNode' + kind)
        for a, b in k.items(): setattr(n, a, b)
        return n
    out, b = N('OutputMaterial'), N('BsdfPrincipled'); L(b.outputs[0], out.inputs[0])
    at = N('TexCoord'); mp = N('Mapping'); mp.inputs['Scale'].default_value = streak; L(at.outputs['Object'], mp.inputs[0])
    n1 = N('TexNoise'); n1.inputs['Scale'].default_value = scale; n1.inputs['Detail'].default_value = 6; n1.inputs['Roughness'].default_value = .62; L(mp.outputs[0], n1.inputs['Vector'])
    tone = N('MapRange'); tone.inputs['From Min'].default_value = .3; tone.inputs['From Max'].default_value = .7; tone.inputs['To Min'].default_value = 1 - vary; tone.inputs['To Max'].default_value = 1 + vary; L(n1.outputs[0], tone.inputs[0])
    def mix(kind, a, c, f=1.):
        x = N('Mix', data_type='RGBA', blend_type=kind); s = x.inputs
        for i, v in ((0, f), (6, a), (7, c)):
            if hasattr(v, 'links'): L(v, s[i])
            elif i: s[i].default_value = (*v, 1)
            else: s[i].default_value = v
        return x.outputs[2]
    if heat: # colors along the barrel, as heat stains bare steel; the wavering comes from the noise
        w = N('Attribute', attribute_name='along'); add = N('Math', operation='MULTIPLY_ADD'); add.inputs[1].default_value = 9; L(n1.outputs[0], add.inputs[0]); L(w.outputs['Fac'], add.inputs[2]); q = N('MapRange'); q.inputs['From Min'].default_value = 19; q.inputs['From Max'].default_value = 65; L(add.outputs[0], q.inputs[0])
        r0 = N('ValToRGB'); e = r0.color_ramp.elements; e[0].position, e[1].position = heat[0][0], heat[-1][0]; e[0].color, e[1].color = (*heat[0][1], 1), (*heat[-1][1], 1)
        for p, c in heat[1:-1]: e.new(p).color = (*c, 1)
        L(q.outputs[0], r0.inputs[0]); color_in = r0.outputs[0]
    col = mix('MULTIPLY', color_in if heat else color, tone.outputs[0])
    if worn:
        n2 = N('TexNoise'); n2.inputs['Scale'].default_value = 130; n2.inputs['Detail'].default_value = 5; L(at.outputs['Object'], n2.inputs['Vector'])
        chip = N('MapRange'); chip.inputs['From Min'].default_value = worn_at; chip.inputs['From Max'].default_value = worn_at + .05; L(n2.outputs[0], chip.inputs[0]); col = mix('MIX', col, worn, chip.outputs[0])
    ao = N('AmbientOcclusion'); ao.inputs['Distance'].default_value = .012; dirt = N('MapRange'); dirt.inputs['From Min'].default_value = .25; dirt.inputs['From Max'].default_value = .85; dirt.inputs['To Min'].default_value = 1 - grime; L(ao.outputs['AO'], dirt.inputs[0])
    L(mix('MULTIPLY', col, dirt.outputs[0]), b.inputs['Base Color'])
    r = N('MapRange'); r.inputs['From Min'].default_value = .3; r.inputs['From Max'].default_value = .7; r.inputs['To Min'].default_value = max(rough - .1, .05); r.inputs['To Max'].default_value = min(rough + .12, 1); L(n1.outputs[0], r.inputs[0]); L(r.outputs[0], b.inputs['Roughness'])
    b.inputs['Metallic'].default_value = metal
    if bump:
        q = N('Bump'); q.inputs['Strength'].default_value = bump; q.inputs['Distance'].default_value = .0006; L(n1.outputs[0], q.inputs['Height']); L(q.outputs[0], b.inputs['Normal'])
    m.diffuse_color = (*color, 1); return m
def glow(name, a, b=None, power=4., scale=45):
    """Unstable matter: two colors that drift through each other."""
    m = bpy.data.materials.get(name) or bpy.data.materials.new(name); m.use_nodes = True; t = m.node_tree; t.nodes.clear(); L = t.links.new
    o, e, n, r, c = [t.nodes.new('ShaderNode' + k) for k in ('OutputMaterial', 'Emission', 'TexNoise', 'ValToRGB', 'TexCoord')]
    n.inputs['Scale'].default_value = scale; n.inputs['Detail'].default_value = 3; n.inputs['Distortion'].default_value = 1.6
    r.color_ramp.elements[0].position = .4; r.color_ramp.elements[0].color = (*a, 1); r.color_ramp.elements[1].position = .62; r.color_ramp.elements[1].color = (*(b or [min(1, v * 1.6 + .25) for v in a]), 1)
    L(c.outputs['Object'], n.inputs['Vector']); L(n.outputs[0], r.inputs[0]); L(r.outputs[0], e.inputs[0]); e.inputs[1].default_value = power; L(e.outputs[0], o.inputs[0]); m.diffuse_color = (*a, 1); return m
def glass(name):
    m = bpy.data.materials.get(name) or bpy.data.materials.new(name); m.use_nodes = True; b = m.node_tree.nodes['Principled BSDF']; b.inputs['Base Color'].default_value = (.75, .9, .95, 1); b.inputs['Roughness'].default_value = .06; b.inputs['Alpha'].default_value = .16; m.surface_render_method = 'BLENDED'; return m
STEEL = mat('Gunmetal', (.040, .046, .060), .85, .40, .14, 160, bump=.15)
STEEL_EDGE = mat('GunmetalEdge', (.24, .25, .27), 1, .34, .35, 90, worn=(.06, .065, .075), worn_at=.50, grime=.3)
IRON = mat('Iron', (.115, .118, .125), .95, .38, .10, 40, bump=.1, streak=(1, .08, 1))
IRON_EDGE = mat('IronEdge', (.40, .40, .41), 1, .28, .2, 90, grime=.3)
BONE = mat('Bone', (.43, .385, .30), 0, .5, .16, 40, worn=(.15, .12, .085), worn_at=.67, bump=.2, grime=.8)
BONE_EDGE = mat('BoneEdge', (.55, .50, .40), 0, .45, .1, 60, worn=(.07, .06, .055), worn_at=.53, grime=.3)
GILT = mat('Gilt', (.80, .43, .11), 1, .28, .2, 60, grime=.6) # the bright gold on the scarf
GOLD = mat('Gold', (.40, .235, .085), 1, .36, .2, 60, grime=.6)
GOLD_EDGE = mat('GoldEdge', (.72, .47, .22), 1, .28, .1, 60, grime=.2)
ROSE = mat('Rose', (.17, .012, .022), .8, .32, .2, 60)
ROSE_EDGE = mat('RoseEdge', (.45, .10, .12), .9, .28, .1, 60, grime=.2)
WOOD = mat('Walnut', (.085, .032, .016), 0, .36, .75, 170, bump=.5, grime=.6, streak=(1, .5, .07))
LEATHER = mat('Leather', (.032, .017, .013), 0, .55, .18, 260, bump=.9, grime=.7)
CLOTH = mat('Scarf', (.62, .085, .19), 0, .85, .15, 300, bump=.5)
PHASE = glow('Phase', (.0, .16, .17), (.0, .55, .5), 1.4)
SEAM = glow('PhaseSeam', (.0, .16, .16), (.0, .34, .31), 1.2)
GLASS = glass('Glass')
ELEMENTS = [glow('Element' + n, a, b, 1.25, 110) for n, a, b in (
    ('Fire', (1, .06, .0), (1, .35, .02)), ('Ice', (.01, .22, 1), (.12, .65, 1)), ('Storm', (.2, .02, 1), (.55, .2, 1)),
    ('Wind', (.0, .5, .08), (.2, 1, .15)), ('Earth', (.8, .3, .0), (1, .7, .05)), ('Void', (.7, .0, .2), (1, .08, .5)))]
def crystal(name, a, b):
    """A clear cut gem: light bends through it, and it holds a little of its own."""
    m = bpy.data.materials.get(name) or bpy.data.materials.new(name); m.use_nodes = True; t = m.node_tree; t.nodes.clear(); L = t.links.new
    o, p, w, r = [t.nodes.new('ShaderNode' + k) for k in ('OutputMaterial', 'BsdfPrincipled', 'LayerWeight', 'ValToRGB')]; s = p.inputs
    s['Base Color'].default_value = (*[min(1, .25 * x + .75 * y + .06) for x, y in zip(a, b)], 1); s['Roughness'].default_value = .03; s['IOR'].default_value = 1.45; s['Transmission Weight'].default_value = 1; s['Emission Strength'].default_value = .55
    w.inputs[0].default_value = .45; r.color_ramp.elements[0].color = (*[x * .10 for x in a], 1); r.color_ramp.elements[0].position = .15; r.color_ramp.elements[1].color = (*b, 1)
    L(w.outputs['Facing'], r.inputs[0]); L(r.outputs[0], s['Emission Color']); L(p.outputs[0], o.inputs[0]); m.use_raytrace_refraction = True; m.thickness_mode = 'SLAB'; m.diffuse_color = (*a, 1); return m
def shades(m): return [tuple(e.color[:3]) for n in m.node_tree.nodes if n.type == 'VALTORGB' for e in n.color_ramp.elements]
GEMS = [crystal('Gem' + m.name[7:], *shades(m)) for m in ELEMENTS]
EDGE = {STEEL: STEEL_EDGE, IRON: IRON_EDGE, BONE: BONE_EDGE, GOLD: GOLD_EDGE, ROSE: ROSE_EDGE}

# ---------- shapes ----------
def P(f, u, x=0.): return Vector((x, f, u)) * CM
def thing(bm, m, bevel=.07, seg=2, angle=32, cut=(), smooth=True):
    """Turns a shape into a finished solid: cuts first, then edges that catch the light."""
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces); me = bpy.data.meshes.new('t'); bm.to_mesh(me); bm.free()
    o = bpy.data.objects.new('t', me); COL.objects.link(o); me.materials.append(m)
    for c in cut:
        q = o.modifiers.new('cut', 'BOOLEAN'); q.object = c; q.operation = 'DIFFERENCE'; q.solver = 'EXACT'
    if smooth: me.polygons.foreach_set('use_smooth', [True] * len(me.polygons))
    if bevel:
        q = o.modifiers.new('edge', 'BEVEL'); q.width = bevel * CM; q.segments = seg; q.limit_method = 'ANGLE'; q.angle_limit = math.radians(angle); q.harden_normals = True; q.use_clamp_overlap = True
        if m in EDGE: me.materials.append(EDGE[m]); q.material = 1
    solid = bpy.data.meshes.new_from_object(o.evaluated_get(bpy.context.evaluated_depsgraph_get())); o.modifiers.clear(); o.data = solid
    for c in cut:
        if c.name in bpy.data.objects and not c.get('keep'): bpy.data.objects.remove(c)
    return o
def prism(pts, x0, x1, cham=0., inset=None, both=True):
    """An outline in side view made solid from x0 to x1. cham slopes its outer faces in, by inset."""
    bm = bmesh.new(); lo, hi = min(x0, x1), max(x0, x1); a = lo + (cham if both or x1 < x0 else 0); b = hi - (cham if both or x1 > x0 else 0)
    A = [bm.verts.new(P(f, u, a)) for f, u in pts]; B = [bm.verts.new(P(f, u, b)) for f, u in pts]; n = len(pts)
    ca, cb = bm.faces.new(A), bm.faces.new(B[::-1])
    for i in range(n): bm.faces.new((A[i], B[i], B[(i + 1) % n], A[(i + 1) % n]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    if cham:
        for face, on in ((ca, both or x1 < x0), (cb, both or x1 > x0)):
            if on: bmesh.ops.inset_region(bm, faces=[face], thickness=(inset or cham) * CM, depth=cham * CM, use_even_offset=True)
    return bm
def slab(pts, x0, x1, m, cham=0., inset=None, both=True, bevel=.07, cut=()): return thing(prism(pts, x0, x1, cham, inset, both), m, bevel, cut=cut)
def cutter(pts, x0, x1): o = thing(prism(pts, x0, x1), STEEL, 0); o.hide_render = True; return o
def lathe(rings, m, seg=48, bevel=.05, u=AXIS, x=0., f=0., a0=0., a1=2 * PI, along='f', cut=(), angle=32):
    """Spins an outline of (place along, radius) round an axis: 'f' runs with the barrel, 'x' sideways. The outline must be closed."""
    bm = bmesh.new(); full = a1 - a0 > 2 * PI - .001; k = seg if full else seg + 1; R = []
    for i in range(k):
        a = a0 + (a1 - a0) * i / seg; c, s = math.cos(a), math.sin(a)
        R.append([bm.verts.new(P(f + p, u + s * r, x + c * r) if along == 'f' else P(f + c * r, u + s * r, x + p)) for p, r in rings])
    n = len(rings)
    for i in range(seg):
        for j in range(n): bm.faces.new((R[i][j], R[i][(j + 1) % n], R[(i + 1) % k][(j + 1) % n], R[(i + 1) % k][j]))
    if not full: bm.faces.new(R[0]); bm.faces.new(R[-1][::-1])
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-7); bmesh.ops.dissolve_degenerate(bm, edges=bm.edges, dist=1e-7); return thing(bm, m, bevel, cut=cut, angle=angle)
def rod(p0, p1, r, m, bevel=.05, seg=48, **k): return lathe([(p0, .0), (p0, r), (p1, r), (p1, .0)], m, seg, bevel, **k)
def tube(p0, p1, r0, r1, m, bevel=.05, seg=48, **k): return lathe([(p0, r0), (p0, r1), (p1, r1), (p1, r0)], m, seg, bevel, **k)
def bolt(f, u, side, x, r=.42, m=None):
    """A screw with a six-sided hole, sunk a little into its place."""
    hole = lathe([(side * (x + .02), 0), (side * (x + .02), r * .5), (side * (x + .4), r * .5), (side * (x + .4), 0)], STEEL, 6, 0, f=f, u=u, along='x')
    return lathe([(side * (x - .15), 0), (side * (x - .15), r), (side * (x + .16), r), (side * (x + .16), 0)], m or IRON, 20, .05, f=f, u=u, along='x', cut=[hole])
def pipe(path, r, m, seg=12):
    """A tube along points (f, u, x), rounded at the turns."""
    c = bpy.data.curves.new('p', 'CURVE'); c.dimensions = '3D'; c.bevel_depth = r * CM; c.bevel_resolution = seg // 4; c.resolution_u = 10; s = c.splines.new('BEZIER'); s.bezier_points.add(len(path) - 1)
    for b, p in zip(s.bezier_points, path): b.co = P(*p); b.handle_left_type = b.handle_right_type = 'AUTO'
    c.use_fill_caps = True; o = bpy.data.objects.new('p', c); COL.objects.link(o); me = bpy.data.meshes.new_from_object(o.evaluated_get(bpy.context.evaluated_depsgraph_get())); bpy.data.objects.remove(o)
    me.materials.clear(); me.materials.append(m); me.polygons.foreach_set('use_smooth', [True] * len(me.polygons)); o = bpy.data.objects.new('t', me); COL.objects.link(o); return o
def leaves(path, place, size=1., count=7, m=None, thick=.07, stem=.09):
    """The gold branch from his scarf: a stem with leaves on both sides. place(a, b, h) puts it on any surface."""
    bm = bmesh.new(); pts = curve(path, 40)
    def sheet(outline):
        lo = [bm.verts.new(place(a, b, -.04)) for a, b in outline]; hi = [bm.verts.new(place(a, b, thick)) for a, b in outline]; n = len(outline)
        bm.faces.new(hi); [bm.faces.new((lo[i], lo[(i + 1) % n], hi[(i + 1) % n], hi[i])) for i in range(n)]
    def way(i): a, b = pts[max(i - 1, 0)], pts[min(i + 1, len(pts) - 1)]; d = Vector((b[0] - a[0], b[1] - a[1])); return d.normalized()
    for i in range(0, len(pts) - 1): # the stem in short straight bits, so it bends with the surface
        a, b = pts[i], pts[i + 1]; n0, n1 = [Vector((-w.y, w.x)) * stem * (1 - .6 * k / len(pts)) for w, k in ((way(i), i), (way(i + 1), i + 1))]
        sheet([(a[0] + n0.x, a[1] + n0.y), (a[0] - n0.x, a[1] - n0.y), (b[0] - n1.x, b[1] - n1.y), (b[0] + n1.x, b[1] + n1.y)])
    for k in range(count + 1):
        i = int((k + .6) / (count + .6) * (len(pts) - 1)); d = way(i); s = 0 if k == count else (1 if k % 2 else -1); ang = s * .75; e = Vector((d.x * math.cos(ang) - d.y * math.sin(ang), d.x * math.sin(ang) + d.y * math.cos(ang))); n = Vector((-e.y, e.x)); l = size * (1.15 - .45 * k / count); p = Vector(pts[i])
        shape = [(0, 0), (.22, .16), (.45, .21), (.72, .13), (1, 0), (.72, -.13), (.45, -.21), (.22, -.16)]
        sheet([tuple(p + e * (.08 + q * l) + n * w * l) for q, w in shape])
    return thing(bm, m or GOLD, 0, smooth=False)
def curve(pts, n):
    """A smooth line through points."""
    out = []; q = [Vector(p) for p in pts]; q = [q[0] * 2 - q[1]] + q + [q[-1] * 2 - q[-2]]
    for i in range(n + 1):
        t = i / n * (len(pts) - 1); k = min(int(t), len(pts) - 2); t -= k; a, b, c, d = q[k:k + 4]
        out.append(tuple(.5 * (2 * b + (c - a) * t + (2 * a - 5 * b + 4 * c - d) * t * t + (3 * b - a - 3 * c + d) * t ** 3)))
    return out
def piece(name, things, apart=(0, 0, 0), turn=(0, 0, 0)):
    """Joins things into one piece that moves on its own. apart is where it drifts (f, u, x) in cm, turn its spin in degrees."""
    things = [t for t in things if t]; ob = things[0]
    if len(things) > 1:
        with bpy.context.temp_override(active_object=ob, object=ob, selected_objects=things, selected_editable_objects=things): bpy.ops.object.join()
    ob.data.attributes.new('along', 'FLOAT', 'POINT').data.foreach_set('value', [v.co.y / CM for v in ob.data.vertices])
    lo = [min(v.co[i] for v in ob.data.vertices) for i in range(3)]; hi = [max(v.co[i] for v in ob.data.vertices) for i in range(3)]; mid = Vector([(a + b) / 2 for a, b in zip(lo, hi)])
    ob.data.transform(Matrix.Translation(-mid)); ob.location = mid; ob.parent = ROOT; ob.name = ob.data.name = name
    ob['apart'] = list(P(*apart)); ob['turn'] = [math.radians(a) for a in (turn[2], turn[0], turn[1])]
    for prop, val in (('delta_location', ob['apart']), ('delta_rotation_euler', ob['turn'])):
        for i in range(3):
            if abs(val[i]) < 1e-6: continue
            d = ob.driver_add(prop, i).driver; d.type = 'SCRIPTED'; v = d.variables.new(); v.name = 'a'; v.targets[0].id = ROOT; v.targets[0].data_path = '["apart"]'; d.expression = f'a*{val[i]:.6f}'
    PIECES.append(ob); return ob
def shift(pts, f=0., u=0.): return [(a + f, b + u) for a, b in pts]
exec(open('C:/MapProject/art/characters/jericho/gun/pieces.py', encoding='utf-8').read())
