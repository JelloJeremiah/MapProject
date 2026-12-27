"""Builds Jericho, a low sci-fi gunslinger, on the shared Quaternius skeleton.

Run:  blender -b --factory-startup -P make_jericho.py -- <project>/assets/quaternius/Superhero_Male_FullBody.gltf <this folder>
Units are metres, he faces -Y, and his right side is -X.
"""
import bpy, bmesh, json, math, os, random, shutil, sys, tempfile
import numpy as np
from mathutils import Vector, Matrix, Quaternion
from mathutils.bvhtree import BVHTree

BASE, OUT = sys.argv[sys.argv.index("--") + 1:][:2]
random.seed(7)

# ---------------------------------------------------------------- colors
COLORS = {
    "skin": "E8B894", "hair": "A8492A", "hair_dark": "6E2A1A", "brow": "7A3018",
    "white": "F1ECE2", "iris": "4E9A4A", "ink": "2A1A18", "mouth": "8C4A3C",
    "patch": "231F20", "shirt": "2B2C31", "jacket": "4A3B34", "panel": "8D8468",
    "trousers": "6B6655", "boots": "2C2624", "leather": "5A3A26", "metal": "7C828A",
    "dark_metal": "3B4048", "brass": "B98B3E", "glow": "4DF0C0", "scarf": "9E2B34",
}
bpy.ops.wm.read_factory_settings(use_empty=True)
scene = bpy.context.scene


def linear(code):
    rgb = [int(code[i:i + 2], 16) / 255 for i in (0, 2, 4)]
    return [c / 12.92 if c <= .04045 else ((c + .055) / 1.055) ** 2.4 for c in rgb] + [1]


def material(name):
    if name in bpy.data.materials:
        return bpy.data.materials[name]
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    m.use_backface_culling = False
    p = next(n for n in m.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
    p.inputs["Base Color"].default_value = linear(COLORS[name])
    p.inputs["Roughness"].default_value = .35 if "metal" in name or name == "brass" else .85
    if "metal" in name or name == "brass":
        p.inputs["Metallic"].default_value = .6
    if name == "glow":
        p.inputs["Emission Color"].default_value = linear(COLORS[name])
        p.inputs["Emission Strength"].default_value = 3
    m.diffuse_color = linear(COLORS[name])
    return m


# ---------------------------------------------------------------- base body
def readable(path):
    """Godot writes whole numbers as 74.0, which Blender refuses. Makes a corrected copy."""
    def whole(x):
        if isinstance(x, dict):
            return {k: whole(v) for k, v in x.items()}
        if isinstance(x, list):
            return [whole(v) for v in x]
        return int(x) if isinstance(x, float) and x.is_integer() else x
    folder = tempfile.mkdtemp()
    copy = os.path.join(folder, os.path.basename(path))
    with open(path) as source, open(copy, "w") as target:
        json.dump(whole(json.load(source)), target)
    shutil.copy(path.replace(".gltf", ".bin"), folder)
    return copy


bpy.ops.import_scene.gltf(filepath=readable(BASE))
rig = next(o for o in bpy.data.objects if o.type == "ARMATURE")
rig.name = "Jericho"
body = bpy.data.objects["SuperHero_Male"]
for o in list(bpy.data.objects):
    if o not in (rig, body):
        bpy.data.objects.remove(o)
body.data.transform(body.matrix_world)
body.parent = None
body.matrix_world = Matrix()
for modifier in list(body.modifiers):
    body.modifiers.remove(modifier)
bm = bmesh.new()  # the file splits the body along its texture seams: join them, or clothes tear there
bm.from_mesh(body.data)
before = len(bm.verts)
bmesh.ops.remove_doubles(bm, verts=bm.verts[:], dist=1e-5)
print("SEAMS JOINED", before - len(bm.verts))
bm.to_mesh(body.data)
bm.free()
ARM_Y, ARM_Z = .069, 1.456
for v in body.data.vertices:  # leaner than the superhero he is built on
    x, y, z = v.co
    if abs(x) > .2 and z > 1.2:
        k = 1 - .20 * min(1, (abs(x) - .2) / .08) * (1 if abs(x) < .72 else max(0, 1 - (abs(x) - .72) / .05))
        v.co.y, v.co.z = ARM_Y + (y - ARM_Y) * k, ARM_Z + (z - ARM_Z) * k
    elif z > .95:
        v.co.x *= .95
        v.co.y = .02 + (y - .02) * .93
parts = []


def finish(o, mat, group=None, smooth=True):
    if mat:
        o.data.materials.clear()
        o.data.materials.append(material(mat))
    if group:
        o.vertex_groups.clear()
        weights = group if isinstance(group, dict) else {group: 1.0}
        for name, w in weights.items():
            o.vertex_groups.new(name=name).add(range(len(o.data.vertices)), w, "REPLACE")
    o.data.shade_smooth() if smooth else o.data.shade_flat()
    parts.append(o)
    return o


def mesh_object(name, points, faces, mat, group=None, smooth=True):
    me = bpy.data.meshes.new(name)
    me.from_pydata([tuple(p) for p in points], [], faces)
    me.validate()
    o = bpy.data.objects.new(name, me)
    scene.collection.objects.link(o)
    return finish(o, mat, group, smooth)


def apply_modifiers(o):
    graph = bpy.context.evaluated_depsgraph_get()
    me = bpy.data.meshes.new_from_object(o.evaluated_get(graph), preserve_all_data_layers=True, depsgraph=graph)
    o.modifiers.clear()
    o.data = me


def shell(name, mat, offset, cuts=(), drop=None, smooth=6, thick=.006):
    """A garment grown from the body, so it bends exactly as the body does."""
    o = body.copy()
    o.data = body.data.copy()
    o.name = name
    scene.collection.objects.link(o)
    bm = bmesh.new()
    bm.from_mesh(o.data)
    for co, no, clear in cuts:  # clear: remove what lies on the side the normal points to
        bmesh.ops.bisect_plane(bm, geom=bm.verts[:] + bm.edges[:] + bm.faces[:], dist=1e-5,
                               plane_co=co, plane_no=no, clear_outer=clear)
    if drop:
        bmesh.ops.delete(bm, geom=[f for f in bm.faces if drop(f.calc_center_median())], context="FACES")
    for _ in range(smooth):
        inner = [v for v in bm.verts if not v.is_boundary]
        bmesh.ops.smooth_vert(bm, verts=inner, factor=.5, use_axis_x=True, use_axis_y=True, use_axis_z=True)
    bm.normal_update()
    moves = [(v, v.normal * (offset(v.co) if callable(offset) else offset)) for v in bm.verts]
    for v, move in moves:
        v.co += move
    bm.to_mesh(o.data)
    bm.free()
    if thick:
        s = o.modifiers.new("thick", "SOLIDIFY")
        s.thickness, s.offset = thick, 1
        apply_modifiers(o)
    return finish(o, mat)


def tree_of(*objects):
    points, faces = [], []
    for o in objects:
        start = len(points)
        points += [v.co.copy() for v in o.data.vertices]
        faces += [[start + i for i in p.vertices] for p in o.data.polygons]
    return BVHTree.FromPolygons(points, faces)


def band(name, mat, group, tree, center, axis, width, thick=.008, gap=.002, reach=.4, steps=72, soften=3, span=None):
    """A strap that wraps whatever it surrounds. Returns the object and its middle line."""
    center, axis = Vector(center), Vector(axis).normalized()
    side = axis.cross(Vector((0, 1, 0)) if abs(axis.y) < .9 else Vector((1, 0, 0))).normalized()
    ahead = axis.cross(side)
    radii, ways = [], []
    for i in range(steps):
        a = 2 * math.pi * i / steps
        way = side * math.cos(a) + ahead * math.sin(a)
        best = 0
        for lift in (-.45, 0, .45):
            hit = tree.ray_cast(center + axis * width * lift + way * reach, -way, reach)
            if hit[0]:
                best = max(best, reach - hit[3])
        radii.append(best)
        ways.append(way)
    for _ in range(soften):  # never sinks inside, only bridges hollows
        radii = [max(radii[i], (radii[i - 1] + radii[i] + radii[(i + 1) % steps]) / 3) for i in range(steps)]
    points, faces, line = [], [], []
    for i, way in enumerate(ways):
        r = radii[i] + gap
        for lift, out in ((-.5, 0), (-.5, thick * .7), (-.42, thick), (.42, thick), (.5, thick * .7), (.5, 0)):
            points.append(center + axis * width * lift + way * (r + out))
        line.append((center + way * (r + thick), way))
    for i in range(steps):
        for j in range(6):
            a, b = i * 6 + j, i * 6 + (j + 1) % 6
            c, d = ((i + 1) % steps) * 6 + (j + 1) % 6, ((i + 1) % steps) * 6 + j
            faces.append((a, b, c, d))
    return mesh_object(name, points, faces, mat, group), line


def one_side(o, side):
    """The faces of a garment on one side of the body, for wrapping a single leg."""
    points = [v.co.copy() for v in o.data.vertices]
    return points, [list(p.vertices) for p in o.data.polygons if p.center.x * side > .004]


def leg_tree(side):
    points, faces = [], []
    for o in (trousers, boots):
        p, f = one_side(o, side)
        faces += [[len(points) + i for i in q] for q in f]
        points += p
    return BVHTree.FromPolygons(points, faces)


def follow(o, source):
    """Takes its bend from the nearest point of a garment, so it never slides off."""
    from mathutils.kdtree import KDTree
    near = KDTree(len(source.data.vertices))
    for v in source.data.vertices:
        near.insert(v.co, v.index)
    near.balance()
    names = [g.name for g in source.vertex_groups]
    o.vertex_groups.clear()
    groups = {}
    for v in o.data.vertices:
        for g in source.data.vertices[near.find(v.co)[1]].groups:
            name = names[g.group]
            groups.setdefault(name, o.vertex_groups.get(name) or o.vertex_groups.new(name=name)).add([v.index], g.weight, "REPLACE")


def box(name, mat, group, center, size, turn=None, bevel=.004, taper=1.0):
    points = []
    for z in (-1, 1):
        k = taper if z < 0 else 1
        points += [Vector((x * size[0] / 2 * k, y * size[1] / 2 * k, z * size[2] / 2)) for x, y in
                   ((-1, -1), (1, -1), (1, 1), (-1, 1))]
    turn = turn or Matrix.Identity(3)
    o = mesh_object(name, [Vector(center) + turn @ p for p in points],
                    [(3, 2, 1, 0), (4, 5, 6, 7), (0, 1, 5, 4), (1, 2, 6, 5), (2, 3, 7, 6), (3, 0, 4, 7)], mat, group)
    b = o.modifiers.new("b", "BEVEL")
    b.width, b.segments = bevel, 2
    apply_modifiers(o)
    return o


def rod(name, mat, group, start, end, r0, r1=None, sides=14):
    start, end, r1 = Vector(start), Vector(end), r0 if r1 is None else r1
    turn = (end - start).to_track_quat("Z", "Y").to_matrix()
    points = [base + turn @ Vector((r * math.cos(2 * math.pi * i / sides), r * math.sin(2 * math.pi * i / sides), 0))
              for base, r in ((start, r0), (end, r1)) for i in range(sides)]
    faces = [(i, (i + 1) % sides, sides + (i + 1) % sides, sides + i) for i in range(sides)]
    faces += [tuple(reversed(range(sides))), tuple(range(sides, sides * 2))]
    o = mesh_object(name, points, faces, mat, group)
    o.data.set_sharp_from_angle(angle=.7)
    return o


# ---------------------------------------------------------------- head
# height, half width, front, back
HEAD = np.array([
    (1.597, .010, -.086, -.050), (1.603, .021, -.095, -.020), (1.616, .037, -.100, .015), (1.634, .053, -.100, .050),
    (1.655, .0655, -.099, .080), (1.680, .0725, -.097, .100), (1.710, .0775, -.097, .114), (1.740, .0800, -.098, .120),
    (1.768, .0775, -.090, .117), (1.790, .0680, -.073, .103), (1.808, .0480, -.044, .078), (1.818, .0200, -.010, .045)])
MIDDLE = .022


def profile(z):
    return [np.interp(z, HEAD[:, 0], HEAD[:, i]) for i in (1, 2, 3)]


def bumps(x, z):
    """How far the face comes forward here."""
    g = lambda d, s: math.exp(-(d / s) ** 2)
    nose = .0165 * g(x, .0062 + .10 * max(0, 1.672 - z)) * (g(z - 1.660, .024) if z > 1.660 else g(z - 1.660, .006))
    sockets = -.0045 * (g(x - .033, .017) + g(x + .033, .017)) * g(z - 1.700, .013)
    lips = .0025 * g(x, .014) * g(z - 1.633, .006)
    return nose + sockets + lips


def head_point(angle, z, out=0.0):
    w, front, back = profile(z)
    s, c = math.sin(angle), math.cos(angle)
    x = w * math.copysign(abs(s) ** .92, s)
    y = MIDDLE + ((front - MIDDLE) if c > 0 else -(back - MIDDLE)) * math.copysign(abs(c) ** .92, c)
    if c > 0:
        y -= bumps(x, z) * min(1, c * 2)
    p = Vector((x, y, z))
    if out:
        away = Vector((s, -c, max(-.3, (z - 1.72) * 9))).normalized()
        p += away * out
    return p


def on_face(x, z, out=.0006):
    w = profile(z)[0]
    s = math.copysign(min(1, abs(x) / w) ** (1 / .92), x)
    return head_point(math.asin(s), z) + Vector((0, -out, 0))


def smooth_heights(count):
    """Even rows, closer together at the chin and crown."""
    t = (1 - np.cos(np.linspace(0, math.pi, count))) / 2
    return HEAD[0, 0] + t * (HEAD[-1, 0] - HEAD[0, 0])


ROWS, COLS = 60, 96
points = [head_point(2 * math.pi * c / COLS, z) for z in smooth_heights(ROWS) for c in range(COLS)]
faces = [(r * COLS + c, r * COLS + (c + 1) % COLS, (r + 1) * COLS + (c + 1) % COLS, (r + 1) * COLS + c)
         for r in range(ROWS - 1) for c in range(COLS)]
faces += [tuple(reversed(range(COLS))), tuple(range((ROWS - 1) * COLS, ROWS * COLS))]
head = mesh_object("Head", points, faces, "skin", "Head")
s = head.modifiers.new("s", "LAPLACIANSMOOTH")
s.lambda_factor, s.iterations = .15, 2
apply_modifiers(head)


def drawn(name, outline, mat, lift):
    """A filled convex shape drawn on the face."""
    middle = sum((Vector(p) for p in outline), Vector((0, 0))) / len(outline)
    points, faces, n, rings = [on_face(*middle, lift)], [], len(outline), 5
    for ring in range(1, rings + 1):
        points += [on_face(*middle.lerp(Vector(p), ring / rings), lift) for p in outline]
    faces = [(0, 1 + i, 1 + (i + 1) % n) for i in range(n)]
    for ring in range(rings - 1):
        a, b = 1 + ring * n, 1 + (ring + 1) * n
        faces += [(a + i, b + i, b + (i + 1) % n, a + (i + 1) % n) for i in range(n)]
    return mesh_object(name, points, faces, mat, "Head")


def stroke(name, line, widths, mat, lift):
    """A tapered brush line drawn on the face."""
    points, n = [], len(line)
    for i, p in enumerate(line):
        along = (Vector(line[min(i + 1, n - 1)]) - Vector(line[max(i - 1, 0)])).normalized()
        side = Vector((-along.y, along.x)) * widths[i] / 2
        points += [on_face(*(Vector(p) + side * k), lift) for k in (1, 0, -1)]
    faces = [q for i in range(n - 1) for q in
             ((i * 3, i * 3 + 3, i * 3 + 4, i * 3 + 1), (i * 3 + 1, i * 3 + 4, i * 3 + 5, i * 3 + 2))]
    return mesh_object(name, points, faces, mat, "Head")


def clip(shape, window):
    """Cuts one shape to the inside of another, both convex and counter-clockwise."""
    for a, b in zip(window, window[1:] + window[:1]):
        a, b = Vector(a), Vector(b)
        inside = lambda p: (b - a).cross(Vector(p) - a) >= 0
        new = []
        for p, q in zip(shape, shape[1:] + shape[:1]):
            if inside(p):
                new.append(p)
            if inside(p) != inside(q):
                p2, q2 = Vector(p), Vector(q)
                t = (b - a).cross(a - p2) / (b - a).cross(q2 - p2)
                new.append(tuple(p2.lerp(q2, t)))
        shape = new
    return shape


# His left eye: narrow and heavy-lidded, tired of everyone's nonsense
EX, EZ = .0335, 1.6975
lower = [(EX - .0170 + .034 * t, EZ - .0010 + .0030 * t - .0070 * math.sin(math.pi * t) ** .8) for t in np.linspace(0, 1, 13)]
upper = [(EX - .0170 + .034 * t, EZ - .0010 + .0030 * t + .0044 * math.sin(math.pi * t) ** .6) for t in np.linspace(1, 0, 13)][1:-1]
eye = lower + upper
oval = lambda x, z, rx, rz, n=28: [(x + rx * math.cos(2 * math.pi * i / n), z + rz * math.sin(2 * math.pi * i / n)) for i in range(n)]
drawn("Eye_White", eye, "white", .0010)
drawn("Eye_Rim", clip(oval(EX - .0005, EZ + .0006, .0096, .0104), eye), "ink", .0014)
drawn("Eye_Iris", clip(oval(EX - .0005, EZ + .0004, .0084, .0092), eye), "iris", .0018)
drawn("Eye_Pupil", clip(oval(EX - .0005, EZ + .0006, .0036, .0050), eye), "ink", .0022)
drawn("Eye_Shine", oval(EX + .0030, EZ + .0030, .0017, .0019, 12), "white", .0026)
lash = [(EX - .0180 + .0375 * t, EZ - .0008 + .0036 * t + .0052 * math.sin(math.pi * min(1, t * .97)) ** .6) for t in np.linspace(0, 1, 15)]
stroke("Eye_Lash", lash, [.0016 + .0030 * t ** .7 for t in np.linspace(0, 1, 15)], "ink", .0028)
stroke("Eye_Lid", [(x, z + .0042) for x, z in lash[3:-2]], [.0010] * 10, "mouth", .0010)
stroke("Eye_Under", [(x, z - .0004) for x, z in lower[4:-1]], [.0009] * 8, "mouth", .0014)
for side in (1, -1):  # one brow raised: sarcastic by default
    up = .0030 if side > 0 else -.002
    stroke("Brow", [(side * (.0135 + .037 * t), 1.7125 + up + .0075 * math.sin(math.pi * t * .62)) for t in np.linspace(0, 1, 12)],
           [.0066 * (1 - t) ** .5 + .0010 for t in np.linspace(0, 1, 12)], "brow", .0016)
stroke("Mouth", [(-.0165 + .036 * t, 1.6325 - .0012 * math.sin(math.pi * t) + .0058 * t ** 3) for t in np.linspace(0, 1, 14)],
       [.0009 + .0010 * math.sin(math.pi * t) for t in np.linspace(0, 1, 14)], "mouth", .0010)
stroke("Lip_Shade", [(-.006 + .012 * t, 1.6245) for t in np.linspace(0, 1, 6)], [.0004, .001, .0012, .0012, .001, .0004], "mouth", .0008)

stroke("Scar", [(-.047 + .010 * t, 1.676 - .026 * t) for t in np.linspace(0, 1, 9)], [.0003, .0011, .0015, .0016, .0016, .0015, .0013, .0009, .0003], "mouth", .0008)

# Eyepatch over his right eye, with a strap running up and around
patch = [(-.0340 + .0225 * math.copysign(abs(math.cos(a)) ** .8, math.cos(a)),
          1.6985 + (.0165 if math.sin(a) > 0 else .0215) * math.copysign(abs(math.sin(a)) ** .85, math.sin(a)))
         for a in np.linspace(0, 2 * math.pi, 33)[:-1]]
cup = drawn("Eyepatch", patch, "patch", .0030)
for i, v in enumerate(cup.data.vertices):  # domed
    ring = 0 if i == 0 else (i - 1) // 32 + 1
    v.co.y -= .0045 * math.cos(ring / 5 * math.pi / 2)
s = cup.modifiers.new("t", "SOLIDIFY")
s.thickness, s.offset = .0030, -1
apply_modifiers(cup)
rim = [patch[i % 32] for i in range(33)]
stroke("Eyepatch_Stitching", [(-.034 + (x + .034) * .84, 1.6985 + (z - 1.6985) * .84) for x, z in rim], [.0010] * 33, "leather", .0068)
strap = []
for i in range(COLS + 1):
    a = 2 * math.pi * i / COLS
    strap.append((a, 1.722 + .024 * math.sin(a) * (1 if math.cos(a) > -.3 else .5)))
points = [head_point(a, z + dz, o) for a, z in strap for dz, o in ((-.004, .001), (-.004, .0032), (.004, .0032), (.004, .001))]
mesh_object("Eyepatch_Strap", points, [(i * 4 + j, i * 4 + 4 + j, i * 4 + 5 + j, i * 4 + 1 + j) for i in range(COLS) for j in range(3)], "patch", "Head")

for side in (1, -1):  # simple ears
    points, faces, n = [], [], 16
    for ring, (size, out) in enumerate(((1, 0), (1.05, .011), (.86, .015), (.6, .008), (.1, .006))):
        for i in range(n):
            a = 2 * math.pi * i / n
            h, d = math.sin(a) * .029 * size, math.cos(a) * .0165 * size * (1 + .25 * math.sin(a))
            points.append(Vector((side * (.0725 + out + max(0, d) * .35), .024 + d + h * .22, 1.683 + h)))
        if ring:
            faces += [((ring - 1) * n + i, (ring - 1) * n + (i + 1) % n, ring * n + (i + 1) % n, ring * n + i) for i in range(n)]
    faces.append(tuple(range((ring) * n, (ring + 1) * n)))
    mesh_object("Ear", points, faces, "skin", "Head")


# ---------------------------------------------------------------- hair
def hairline(angle):
    """Lowest hair on the scalp, by direction (0 is straight ahead)."""
    a = abs((angle + math.pi) % (2 * math.pi) - math.pi)
    return float(np.interp(a, [0, .7, 1.15, 1.45, 1.8, 2.3, math.pi], [1.762, 1.758, 1.735, 1.700, 1.690, 1.640, 1.630]))


points, faces, rows = [], [], 16
for c in range(COLS):
    a = 2 * math.pi * c / COLS
    for r in range(rows):
        z = hairline(a) + (HEAD[-1, 0] - hairline(a)) * r / (rows - 1)
        points.append(head_point(a, z, .002 + .007 * min(1, r / 3)))
faces = [(c * rows + r, ((c + 1) % COLS) * rows + r, ((c + 1) % COLS) * rows + r + 1, c * rows + r + 1) for c in range(COLS) for r in range(rows - 1)]
faces.append(tuple(c * rows + rows - 1 for c in range(COLS)))
mesh_object("Hair_Base", points, faces, "hair_dark", "Head")

lock_points, lock_faces = [], []


def lock(root, way, bend, length, width, flat=.42):
    """One pointed clump of hair that starts along `way` and curves toward `bend`."""
    global lock_points, lock_faces
    way, bend, steps, sides = way.normalized(), Vector(bend), 8, 6
    p, start = root - way * .006, len(lock_points)
    face_out = (root - Vector((0, MIDDLE, 1.715))).normalized()
    for i in range(steps):
        t = i / (steps - 1)
        d = (way + bend * t * 1.3).normalized()
        if i:
            p = p + d * length / (steps - 1)
        across = d.cross(face_out).normalized()
        out = across.cross(d).normalized()
        w = width * (.75 + 1.0 * t) * (1 - t) ** .9 if t < 1 else .0002
        for k in range(sides):
            a = 2 * math.pi * k / sides
            lock_points.append(p + across * math.cos(a) * w + out * math.sin(a) * w * flat)
    for i in range(steps - 1):
        for k in range(sides):
            a, b = start + i * sides + k, start + i * sides + (k + 1) % sides
            lock_faces.append((a, b, b + sides, a + sides))


jit = lambda k: Vector((random.uniform(-k, k), random.uniform(-k, k), random.uniform(-k, k)))
WHORL = Vector((-.012, .088, 1.808))
CORE = Vector((0, .022, 1.712))


def grown(root, length, width, lift, sweep, flat=.36):
    """A lock that grows away from the crown, lies along the head and lifts at its tip."""
    steps, sides, p, start = 10, 6, root.copy(), len(lock_points)
    for i in range(steps):
        t = i / (steps - 1)
        out = Vector(((p.x - CORE.x) / .080, (p.y - CORE.y) / .108, (p.z - CORE.z) / .105)).normalized()
        away = p - WHORL
        flow = away - out * away.dot(out)
        flow = flow.normalized() if flow.length > .004 else Vector((0, -1, 0))
        d = (flow + sweep + out * (lift * (.55 + 1.1 * t)) + Vector((0, 0, -.35 * t))).normalized()
        if i:
            p = p + d * length / (steps - 1)
        across = d.cross(out).normalized()
        up = across.cross(d).normalized()
        w = width * (.70 + 1.3 * t) * (1 - t) ** .85 if t < 1 else .0002
        for k in range(sides):
            a = 2 * math.pi * k / sides
            lock_points.append(p + across * math.cos(a) * w + up * math.sin(a) * w * flat)
    for i in range(steps - 1):
        for k in range(sides):
            a, b = start + i * sides + k, start + i * sides + (k + 1) % sides
            lock_faces.append((a, b, b + sides, a + sides))


rings = [(1.645, 9), (1.668, 11), (1.692, 13), (1.716, 14), (1.740, 15), (1.762, 15), (1.782, 14), (1.798, 11), (1.810, 8)]
for level, (z, count) in enumerate(rings):
    high = level / (len(rings) - 1)
    for i in range(count):
        a = 2 * math.pi * (i + .5 * (level % 2)) / count + random.uniform(-.14, .14)
        if z < hairline(a) + .010:
            continue
        front = max(0, math.cos(a))
        sweep = Vector((.30 * front + .08, 0, .22 * front * high)) + jit(.20)
        grown(head_point(a, z, .003 + .006 * high), random.uniform(.052, .074) + .026 * high,
              random.uniform(.0125, .0165), random.uniform(.34, .62) + .30 * high, sweep)
for x, y, lean in ((-.030, .030, -.25), (.004, .012, .10), (.034, .030, .40), (-.012, .060, -.10), (.024, .068, .35)):  # unruly tufts on top
    lock(Vector((x, y, 1.822)), Vector((lean + .15, .10, .85)) + jit(.1), Vector((lean + .3, -.55, -.35)), random.uniform(.062, .080), .0150, .36)
# Fringe: long pieces fall across the patch, short ones flick off the good eye
for x, z, wx, length, width in ((-.056, 1.768, -.30, .082, .0125), (-.040, 1.776, -.32, .090, .0135), (-.022, 1.780, -.36, .086, .0140), (-.006, 1.782, -.30, .070, .0130),
                                (.012, 1.782, .22, .056, .0125), (.030, 1.778, .42, .060, .0130), (.048, 1.770, .52, .064, .0125), (.062, 1.756, .42, .062, .0110)):
    root = on_face(x, z, .010)
    lock(root, Vector((wx, -.75, .10)) + jit(.05), Vector((wx * .5, .55, -1.55)) + jit(.08), length, width, .36)
for side in (1, -1):  # sideburns
    lock(head_point(side * 1.28, 1.712, .004), Vector((side * .5, -.2, -.8)), Vector((-side * .2, -.1, -.5)), .052, .010, .4)
mesh_object("Hair", lock_points, lock_faces, "hair", "Head")

# ---------------------------------------------------------------- clothes
X, Y, Z = Vector((1, 0, 0)), Vector((0, 1, 0)), Vector((0, 0, 1))
neck = shell("Neck", "skin", 0, [((0, 0, 1.50), -Z, True), ((0, -.03, 1.580), Vector((0, -.8, 1)), True)], drop=lambda c: abs(c.x) > .1, smooth=0, thick=0)
hands = shell("Hands", "skin", 0, [((0, 0, 1.2), -Z, True)], drop=lambda c: abs(c.x) < .60, smooth=0, thick=0)
shirt = shell("Shirt", "shirt", .006, [((0, 0, 1.00), -Z, True), ((0, .03, 1.555), Z, True), ((.165, 0, 0), X, True), ((-.165, 0, 0), -X, True)],
              drop=lambda c: abs(c.x) > .105 and c.z > 1.175, smooth=4, thick=.003)  # nothing hidden under the jacket


def jacket_room(p):
    arm = min(1, max(0, (abs(p.x) - .20) / .1))
    hem = max(0, 1 - (p.z - 1.12) / .16) if abs(p.x) < .22 else 0
    return .019 + .002 * arm + .012 * hem


jacket = shell("Jacket", "jacket", jacket_room,
               [((0, 0, 1.125), -Z, True), ((0, .03, 1.572), Z, True), ((.615, 0, 0), X, True), ((-.615, 0, 0), -X, True),
                ((.062, 0, 0), X, False), ((-.062, 0, 0), X, False)],
               drop=lambda c: (abs(c.x) < .062 and c.y < .02) or (abs(c.x) < .115 and c.z > 1.530), smooth=7, thick=.007)



def soften_bend(o, rounds, where):
    """Spreads the bend over a wider area, so cloth rolls instead of creasing."""
    names = [g.name for g in o.vertex_groups]
    now = [{names[g.group]: g.weight for g in v.groups} for v in o.data.vertices]
    beside = [[] for _ in now]
    for e in o.data.edges:
        a, b = e.vertices
        beside[a].append(b)
        beside[b].append(a)
    chosen = [v.index for v in o.data.vertices if where(v.co)]
    for _ in range(rounds):
        new = {}
        for i in chosen:
            mix = {}
            for j in beside[i] + [i]:
                for name, w in now[j].items():
                    mix[name] = mix.get(name, 0) + w / (len(beside[i]) + 1)
            new[i] = mix
        for i, mix in new.items():
            now[i] = mix
    for i in chosen:
        best = sorted(now[i].items(), key=lambda q: -q[1])[:4]
        total = sum(w for _, w in best)
        for g in o.vertex_groups:
            g.remove([i])
        for name, w in best:
            o.vertex_groups[name].add([i], w / total, "REPLACE")


soften_bend(jacket, 14, lambda p: .10 < abs(p.x) < .36)


def trouser_room(p):
    knee = max(0, 1 - abs(p.z - .40) / .16)
    return .012 + .018 * knee + .006 * max(0, min(1, (.95 - p.z) / .2))


trousers = shell("Trousers", "trousers", trouser_room, [((0, 0, 1.075), Z, True), ((0, 0, .305), -Z, True)], drop=lambda c: abs(c.x) > .3, smooth=7, thick=.004)
boots = shell("Boots", "boots", lambda p: .015 + .030 * max(0, min(1, (p.z - .16) / .13)) + (.006 if p.z < .06 else 0),
              [((0, 0, .345), Z, True)], smooth=5, thick=.006)
gloves = shell("Gloves", "leather", .0035, [((.835, 0, 0), X, True), ((-.835, 0, 0), -X, True), ((.655, 0, 0), -X, False), ((-.655, 0, 0), X, False)],
               drop=lambda c: abs(c.x) < .655 or c.z < 1.2, smooth=0, thick=.003)

outer = tree_of(shirt, jacket)
whole = tree_of(shirt, jacket, trousers)
legs = tree_of(trousers, boots)
sleeves = tree_of(jacket, gloves, hands)
SPINE = {"spine_03": .55, "spine_02": .45}

for side, tag in ((1, "l"), (-1, "r")):
    band("Cuff", "panel", f"lowerarm_{tag}", sleeves, (side * .600, ARM_Y, ARM_Z), X, .050, .009, reach=.12)
    band("Glove_Strap", "boots", f"hand_{tag}", sleeves, (side * .690, ARM_Y, ARM_Z), X, .022, .005, reach=.1)
    band("Sleeve_Strap", "leather", f"upperarm_{tag}", sleeves, (side * .395, ARM_Y, ARM_Z), X, .024, .006, reach=.14)
    for z in (.318, .235, .150):
        w, line = band("Boot_Strap", "leather", f"calf_{tag}", leg_tree(side), (side * .114, .070, z), Z, .026, .007, reach=.16)
        spot, way = max(line, key=lambda q: q[1].x * side - q[1].y * .4)
        box("Boot_Buckle", "metal", f"calf_{tag}", spot, (.006, .026, .032), Matrix.Rotation(math.atan2(way.y, way.x), 3, "Z"), .002)
    # chunky sole following the foot
    foot = [v.co for v in boots.data.vertices if v.co.z < .05 and v.co.x * side > 0]
    rim = []
    for i in range(28):
        a = 2 * math.pi * i / 28
        way = Vector((math.cos(a), math.sin(a), 0))
        middle = Vector((side * .114, -.02, 0))
        far = max(foot, key=lambda p: (p - middle).dot(way))
        rim.append(middle + way * ((far - middle).dot(way)))
    rim = [(rim[i - 1] + rim[i] * 2 + rim[(i + 1) % 28]) / 4 for i in range(28)]
    points = [Vector((p.x, p.y, z)) for z in (-.030, .012) for p in rim]
    faces = [(i, (i + 1) % 28, 28 + (i + 1) % 28, 28 + i) for i in range(28)] + [tuple(reversed(range(28))), tuple(range(28, 56))]
    sole = mesh_object("Sole", points, faces, "patch", {f"foot_{tag}": .6, f"ball_{tag}": .4})
    sole.data.set_sharp_from_angle(angle=.7)
    # knee plate
    hit = legs.ray_cast(Vector((side * .114, -.4, .545)), Y)
    k = hit[0].y
    box("Knee_Plate", "dark_metal", {f"calf_{tag}": .5, f"thigh_{tag}": .5}, (side * .114, k - .006, .530), (.105, .024, .125), None, .011, .72)
    box("Knee_Ridge", "metal", {f"calf_{tag}": .5, f"thigh_{tag}": .5}, (side * .114, k - .019, .532), (.026, .014, .108), None, .005, .6)
    # cargo pocket
    hit = legs.ray_cast(Vector((side * .5, .045, .74)), -X * side)
    if side > 0:
        box("Cargo_Pocket", "trousers", "thigh_l", (hit[0].x + .010, .045, .735), (.034, .115, .150), None, .010)
        box("Cargo_Flap", "panel", "thigh_l", (hit[0].x + .013, .045, .798), (.036, .121, .040), None, .008)

# Jacket trim: two-tone yoke, lapels, collar
trim = tree_of(jacket)
for side in (1, -1):
    rows, depths = [], []
    for i in range(29):
        z = 1.126 + (1.462 - 1.126) * i / 28
        inner, outer_edge = .058, .084 + .030 * (i / 28) ** 2
        seen = [trim.ray_cast(Vector((side * x, -.5, z)), Y)[0] for x in np.linspace(.064, outer_edge, 6)]
        seen = [p.y for p in seen if p and p.y < .03]
        depths.append(min(seen) if seen else depths[-1] if depths else 9.0)
        rows.append((z, inner, outer_edge))
    depths = [min(depths[max(0, i - 4):i + 5]) for i in range(29)]
    depths = [sum(depths[max(0, i - 3):i + 4]) / len(depths[max(0, i - 3):i + 4]) for i in range(29)]
    points = [Vector((side * x, y - .005, z)) for y, (z, *edges) in zip(depths, rows) for x in edges]
    o = mesh_object("Lapel", points, [(i * 2, i * 2 + 1, i * 2 + 3, i * 2 + 2) for i in range(28)], "panel", SPINE)
    s = o.modifiers.new("t", "SOLIDIFY")
    s.thickness, s.offset = .010, 0
    apply_modifiers(o)
band("Jacket_Hem", "leather", SPINE, tree_of(jacket), (0, .012, 1.140), Z, .034, .006, soften=8)

# Shoulder plates on his left, for the shoulder he leads with
for i, (reach, size, tone) in enumerate(((.312, .104, "metal"), (.272, .112, "dark_metal"), (.232, .118, "metal"))):
    points, faces, rows, cols = [], [], 7, 15
    for r in range(rows):
        t = r / (rows - 1)
        for c in range(cols):
            a = math.radians(-105 + 210 * c / (cols - 1))
            radius = size * (.72 + .28 * math.sin(math.pi * (.25 + .5 * t))) + .004 * i
            points.append(Vector((reach - .048 + .078 * t, ARM_Y - .012 + math.sin(a) * radius * .92, ARM_Z - .012 + math.cos(a) * radius)))
    faces = [(r * cols + c, r * cols + c + 1, (r + 1) * cols + c + 1, (r + 1) * cols + c) for r in range(rows - 1) for c in range(cols - 1)]
    o = mesh_object("Shoulder_Plate", points, faces, tone, {"upperarm_l": .80 - .12 * i, "clavicle_l": .20 + .12 * i})
    s = o.modifiers.new("t", "SOLIDIFY")
    s.thickness = .007
    b = o.modifiers.new("b", "BEVEL")
    b.width, b.segments, b.limit_method = .002, 1, "ANGLE"
    apply_modifiers(o)
    o.data.set_sharp_from_angle(angle=.8)
for a in (-50, 0, 50):
    a = math.radians(a)
    p = Vector((.312, ARM_Y - .012 + math.sin(a) * .104 * .92, ARM_Z - .012 + math.cos(a) * .104))
    way = Vector((0, math.sin(a), math.cos(a)))
    rod("Rivet", "brass", {"upperarm_l": .80, "clavicle_l": .20}, p, p + way * .010, .007, .005, 10)

# Belts: one straight, one slung low toward the gun
_, line = band("Belt", "leather", "pelvis", whole, (0, .015, 1.045), Z, .042, .009, soften=10)
front = min(line, key=lambda q: abs(q[0].x) + (9 if q[0].y > 0 else 0))[0]
box("Buckle", "brass", "pelvis", front + Vector((0, -.003, 0)), (.062, .010, .048), None, .004)
box("Buckle_Inset", "dark_metal", "pelvis", front + Vector((0, -.007, 0)), (.040, .010, .028), None, .003)
belts = tree_of(shirt, jacket, trousers, parts[-3])
_, line = band("Gun_Belt", "boots", "pelvis", belts, (0, .015, .985), Vector((-.24, 0, 1)), .046, .009, soften=14)
for i, (p, way) in enumerate(line):  # spare rounds
    if way.y < .55 and p.x > .02 and i % 2 == 0:
        axis = Vector((-.24, 0, 1)).normalized()
        rod("Round", "brass", "pelvis", p - axis * .024 + way * .003, p + axis * .020 + way * .003, .0062, .0062, 10)
        rod("Round_Tip", "metal", "pelvis", p + axis * .020 + way * .003, p + axis * .031 + way * .003, .0060, .0022, 10)
hip = legs.ray_cast(Vector((.6, .10, .93)), -X)[0].x
box("Pouch", "leather", "pelvis", (hip + .016, .105, .955), (.050, .085, .095), None, .010)
box("Pouch_Flap", "boots", "pelvis", (hip + .019, .105, .985), (.052, .090, .042), None, .008)

# Holster and revolver on his right thigh
side_x = legs.ray_cast(Vector((-.6, .02, .74)), X)[0].x
GUN, gx, gy = "thigh_r", side_x - .020, .015
box("Holster", "leather", GUN, (gx + .003, gy, .735), (.042, .082, .215), None, .010, .74)
box("Holster_Plate", "boots", GUN, (gx + .020, gy, .800), (.016, .110, .150), None, .006)
box("Holster_Trim", "brass", GUN, (gx + .003, gy, .634), (.036, .066, .014), None, .004)
box("Holster_Drop", "leather", {"pelvis": .5, "thigh_r": .5}, (gx + .022, gy, .905), (.010, .052, .110), None, .003)
for z in (.700, .795):
    band("Thigh_Strap", "boots", GUN, leg_tree(-1), (-.114, .036, z), Z, .026, .007, reach=.2)
box("Gun_Frame", "dark_metal", GUN, (gx, gy, .862), (.026, .058, .070), None, .005)
rod("Gun_Cylinder", "metal", GUN, (gx, gy - .004, .836), (gx, gy - .004, .882), .024, .024, 12)
rod("Gun_Cell", "glow", GUN, (gx, gy - .004, .846), (gx, gy - .004, .872), .0252, .0252, 12)
box("Gun_Hammer", "metal", GUN, (gx, gy + .020, .905), (.010, .014, .026), Matrix.Rotation(-.5, 3, "X"), .003)
box("Gun_Grip", "leather", GUN, (gx, gy - .034, .925), (.028, .036, .098), Matrix.Rotation(.75, 3, "X"), .009, .86)
box("Gun_Butt", "brass", GUN, (gx, gy - .067, .960), (.031, .040, .012), Matrix.Rotation(.75, 3, "X"), .004)

# Chest strap for the shoulder plate, from his left shoulder to his right hip
torso = [], []
for o in (shirt, jacket):  # the chest without the arms
    start = len(torso[0])
    torso[0].extend(v.co.copy() for v in o.data.vertices)
    torso[1].extend([start + i for i in p.vertices] for p in o.data.polygons if abs(p.center.x) < .205)
strap, line = band("Chest_Strap", "leather", SPINE, BVHTree.FromPolygons(*torso), (0, .010, 1.310), Vector((.80, 0, 1)), .036, .007, soften=5)
follow(strap, jacket)
spot = min(line, key=lambda q: (q[0] - Vector((0, -.2, 1.31))).length)[0]
box("Strap_Buckle", "metal", SPINE, spot, (.050, .012, .046), Matrix.Rotation(.675, 3, "Y"), .004)


# ---------------------------------------------------------------- scarf
def embroidery():
    """Faded red cloth with a gold border and a stitched pattern running down it."""
    W, H = 512, 1024
    u, v = np.meshgrid((np.arange(W) + .5) / W, (np.arange(H) + .5) / H)
    red, dark, gold, teal = (np.array([int(c[i:i + 2], 16) / 255 for i in (0, 2, 4)]) for c in ("9E2B34", "7C1F2B", "DDB05A", "58A79B"))
    weave = .5 + .5 * np.sin(u * W * .8) * np.sin(v * H * .8)
    image = red * (1 - .10 * weave[..., None])
    edge = np.minimum(u, 1 - u)
    thread = .82 + .18 * np.sin((u * 1.0 + v * 2.0) * 420)
    def sew(mask, color):
        image[mask] = (color * thread[..., None])[mask]
    image[edge < .13] *= .80
    sew(np.abs(edge - .035) < .009, gold)
    sew(np.abs(edge - .130) < .007, gold)
    zig = np.abs(((v * 26) % 1) - .5) * 2
    sew((np.abs(edge - (.055 + .050 * zig)) < .008), gold)
    c, r = (u - .5) * 2, ((v * 5) % 1 - .5) * 2  # medallions
    diamond = np.abs(c) / .52 + np.abs(r) / .80
    sew(np.abs(diamond - 1) < .06, gold)
    sew(np.abs(diamond - .74) < .035, teal)
    radius, angle = np.hypot(c / .8, r * .78), np.arctan2(r * .78, c / .8)
    sew(radius < .20 + .13 * np.cos(angle * 8), gold)
    sew(radius < .085, teal)
    vine = .60 * np.sin(v * 5 * 2 * np.pi)
    sew((np.abs(np.abs(c) - .60 - .07 * np.sin(v * 10 * np.pi * 2)) < .018), gold)
    img = bpy.data.images.new("jericho_scarf", W, H)
    img.pixels = np.concatenate([image, np.ones((H, W, 1))], 2).astype(np.float32).ravel()
    img.filepath_raw, img.file_format = os.path.join(OUT, "jericho_scarf.png"), "PNG"
    img.save()
    return img


cloth = material("scarf")
tree = cloth.node_tree
picture = tree.nodes.new("ShaderNodeTexImage")
picture.image = embroidery()
tree.links.new(picture.outputs["Color"], next(n for n in tree.nodes if n.type == "BSDF_PRINCIPLED").inputs["Base Color"])


def cloth_grid(name, grid, uvs, group, closed=False):
    rows, cols = len(grid), len(grid[0])
    points = [p for row in grid for p in row]
    faces, where = [], []
    for r in range(rows if closed else rows - 1):
        for c in range(cols - 1):
            q = (r + 1) % rows
            faces.append((r * cols + c, r * cols + c + 1, q * cols + c + 1, q * cols + c))
            where += [uvs(r, c), uvs(r, c + 1), uvs(r + 1, c + 1), uvs(r + 1, c)]
    o = mesh_object(name, points, faces, "scarf", group)
    layer = o.data.uv_layers.new(name="UVMap")
    for i, uv in enumerate(where):
        layer.data[i].uv = uv
    return o


for n, (z, rx, ry, tall, fat, tilt, turn) in enumerate(((1.520, .128, .112, .046, .030, .030, .4), (1.556, .106, .098, .040, .028, -.022, 2.2))):
    grid = []
    for i in range(72):
        a = 2 * math.pi * i / 72
        row = []
        for j in range(25):
            b = 2 * math.pi * j / 24
            fold = 1 + .13 * math.sin(3 * b + 2 * a + turn) + .07 * math.sin(5 * b - 3 * a + turn * 2)
            sag = -.020 * max(0, -math.sin(a)) ** 2 * (1 - n)
            r_out = math.cos(b) * fat * fold
            row.append(Vector(((rx + r_out) * math.cos(a), .024 + (ry + r_out) * math.sin(a), z + sag + tilt * math.sin(a + turn) + math.sin(b) * tall * fold)))
        grid.append(row)
    cloth_grid("Scarf_Wrap", grid, lambda r, c: (((c / 24) * 2) % 1.0001, r / 72 * 1.2), {"spine_03": .55, "neck_01": .45}, True)

for name, start, away, length, width, sway in (("Scarf_Tail_Long", Vector((.085, .135, 1.545)), Vector((.10, .20, 0)), .86, .165, 0.0), ("Scarf_Tail_Short", Vector((.020, .140, 1.535)), Vector((-.10, .15, 0)), .56, .150, 1.7)):
    grid, rows = [], 34
    for i in range(rows):
        t = i / (rows - 1)
        middle = start + away * (1 - (1 - t) ** 2.0) + Vector((.018 * math.sin(t * 6 + sway), .030 * math.sin(t * 7 + sway) * t, -length * t))
        w = width * (.42 + .58 * min(1, t * 3.2))
        row = []
        for j in range(13):
            s = j / 12 - .5
            ripple = .016 * math.sin(s * 9 + t * 5 + sway) * (.5 + t)
            row.append(middle + Vector((s * w, ripple + .10 * s * s, 0)))
        grid.append(row)
    o = cloth_grid(name, grid, lambda r, c, L=length: (c / 12, 1 - r / 33 * L * 1.25), {"spine_03": 1.0})
    s = o.modifiers.new("t", "SOLIDIFY")
    s.thickness, s.offset = .005, 0
    apply_modifiers(o)
    for i in range(11):  # tassels
        p = grid[-1][0].lerp(grid[-1][-1], i / 10)
        p.y = grid[-1][round(i * 1.2)].y
        rod("Tassel", "brass", "spine_03", p, p + Vector((random.uniform(-.006, .006), .004, -.046)), .0045, .0022, 6)

# ---------------------------------------------------------------- join by material, bind, save
bpy.data.objects.remove(body)
bones = {b.name for b in rig.data.bones}
for o in parts:  # a slightly bigger head reads better from a distance
    if [g.name for g in o.vertex_groups] == ["Head"]:
        for v in o.data.vertices:
            v.co = Vector((0, .02, 1.600)) + (v.co - Vector((0, .02, 1.600))) * 1.07
for o in parts:
    for g in list(o.vertex_groups):
        if g.name not in bones:
            o.vertex_groups.remove(g)
    bm = bmesh.new()
    bm.from_mesh(o.data)
    if not o.name.startswith(("Eye_", "Brow", "Mouth", "Lip")):
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(o.data)
    bm.free()
    o.parent = rig
    o.modifiers.new("Armature", "ARMATURE").object = rig
print("PARTS", len(parts), "TRIANGLES", sum(len(p.vertices) - 2 for o in parts for p in o.data.polygons))
bpy.ops.wm.save_as_mainfile(filepath=os.path.join(OUT, "jericho.blend"))
