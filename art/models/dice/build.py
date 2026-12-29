"""The dice: D2, D4, D6, D8, D10, D12, D20 and the tens of a D100 (00 to 90, thrown together with a D10), black with gold numbers. Saves dice/dice.glb and dice/dice.json.
Run it inside Blender (5.3) after PROJECT = r"<project>". It works in a scene of its own called "Dice" and touches no other:
    exec(open(r"<project>/art/models/dice/build.py").read())    (seconds)
dice.json holds each die's corners, for bumping into things, and which way each number faces. A die shows the number that faces up.
Every die is one unit from its middle to its farthest corner."""
import json
import math
import os
import random
import bmesh
import bpy
from mathutils import Matrix, Vector

# --- Taste ---
BLACK = (0.008, 0.008, 0.010)
GOLD = (0.83, 0.55, 0.16)
ROUND = 0.055         # How far edges and corners are rounded off.
RAISED = 0.010        # How far the numbers stand out.
BOLD = 0.034          # How much thicker than the font the numbers are.
# Height of the numbers on each die, and how far toward the top of a face they sit.
NUMBERS = {2: (0.95, 0.0), 4: (0.36, 0.0), 6: (0.72, 0.0), 8: (0.56, -0.05), 10: (0.42, -0.10), 12: (0.46, 0.0), 20: (0.33, -0.01), 100: (0.34, -0.12)}
COIN = 0.13           # Half the thickness of the D2.

# Inter, a free font that comes with Blender. Its 1 cannot be mistaken for a dash.
font = bpy.data.fonts.load(os.path.join(bpy.utils.resource_path("LOCAL"), "datafiles", "fonts", "Inter.woff2"), check_existing=True)
GOLDEN = (1 + math.sqrt(5)) / 2
old = bpy.data.scenes.get("Dice")
if old:
    for thing in list(old.objects):
        bpy.data.meshes.remove(thing.data)
    scene = old
else:
    scene = bpy.data.scenes.new("Dice")
window_scene = bpy.context.window.scene
bpy.context.window.scene = scene


def material(name, color, metal, rough):
    made = bpy.data.materials.get(name) or bpy.data.materials.new(name)
    made.use_nodes = True
    shader = next(n for n in made.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
    shader.inputs["Base Color"].default_value = (*color, 1)
    shader.inputs["Metallic"].default_value = metal
    shader.inputs["Roughness"].default_value = rough
    made.diffuse_color = (*color, 1)
    return made


black, gold = material("Black", BLACK, 0.0, 0.22), material("Gold", GOLD, 1.0, 0.32)


def corners(sides):
    if sides == 2:
        return [Vector((math.cos(k * math.tau / 40), math.sin(k * math.tau / 40), z)) for k in range(40) for z in (-COIN, COIN)]
    if sides == 4:
        found = [(1, 1, 1), (1, -1, -1), (-1, 1, -1), (-1, -1, 1)]
    elif sides == 6:
        found = [(x, y, z) for x in (-1, 1) for y in (-1, 1) for z in (-1, 1)]
    elif sides == 8:
        found = [(1, 0, 0), (-1, 0, 0), (0, 1, 0), (0, -1, 0), (0, 0, 1), (0, 0, -1)]
    elif sides in (10, 100):
        flat = (1 - math.cos(math.pi / 5)) / (1 + math.cos(math.pi / 5))  # Keeps the kites flat.
        tall = 1.02
        found = [(math.cos(k * math.pi / 5), math.sin(k * math.pi / 5), flat * tall * (1 if k % 2 else -1)) for k in range(10)] + [(0, 0, tall), (0, 0, -tall)]
    elif sides == 12:
        found = [(x, y, z) for x in (-1, 1) for y in (-1, 1) for z in (-1, 1)]
        for a in (-1 / GOLDEN, 1 / GOLDEN):
            for b in (-GOLDEN, GOLDEN):
                found += [(0, a, b), (a, b, 0), (b, 0, a)]
    else:
        found = []
        for a in (-1, 1):
            for b in (-GOLDEN, GOLDEN):
                found += [(0, a, b), (a, b, 0), (b, 0, a)]
    longest = max(Vector(p).length for p in found)
    return [Vector(p) / longest for p in found]


def solid(points):
    """The shape around the corners, with whole faces."""
    shape = bmesh.new()
    for point in points:
        shape.verts.new(point)
    bmesh.ops.convex_hull(shape, input=shape.verts)
    bmesh.ops.dissolve_limit(shape, angle_limit=math.radians(1), verts=shape.verts, edges=shape.edges)
    bmesh.ops.recalc_face_normals(shape, faces=shape.faces)
    return shape


def values(normals, sides):
    """Numbers for the faces. Opposite faces add up to one more than the highest, and neighbors differ as much as they can."""
    rng = random.Random(sides)
    pairs, used = [], set()
    for i, a in enumerate(normals):
        if i not in used:
            j = min((k for k in range(len(normals)) if k != i and k not in used), key=lambda k: a.dot(normals[k]))
            used |= {i, j}
            pairs.append((i, j))
    best, least = None, 1e9
    for _ in range(3000):
        low = list(range(1, sides // 2 + 1))
        rng.shuffle(low)
        given = [0] * sides
        for (i, j), value in zip(pairs, low):
            i, j = (i, j) if rng.random() < 0.5 else (j, i)
            given[i], given[j] = value, sides + 1 - value
        lean = Vector()
        for normal, value in zip(normals, given):
            lean += normal * value
        near = sum(1 / (1 + abs(given[i] - given[j])) for i in range(sides) for j in range(i) if normals[i].dot(normals[j]) > 0.5)
        if lean.length + near < least:
            best, least = given, lean.length + near
    return best


def number(words, height, place, normal, up, underlined):
    curve = bpy.data.curves.new("number", "FONT")
    curve.body = words
    curve.font = font
    curve.align_x, curve.align_y = "CENTER", "CENTER"
    curve.size = 1.0
    curve.offset = BOLD
    curve.extrude = 0.5
    curve.resolution_u = 4
    made = bpy.data.objects.new("number", curve)
    scene.collection.objects.link(made)
    bpy.context.view_layer.update()
    mesh = bpy.data.meshes.new_from_object(made.evaluated_get(bpy.context.evaluated_depsgraph_get()))
    bpy.data.objects.remove(made)
    bpy.data.curves.remove(curve)
    low = Vector([min(v.co[i] for v in mesh.vertices) for i in range(3)])
    high = Vector([max(v.co[i] for v in mesh.vertices) for i in range(3)])
    shape = bmesh.new()
    shape.from_mesh(mesh)
    bpy.data.meshes.remove(mesh)
    if underlined:  # So 6 and 9 cannot be mistaken for each other.
        bar = bmesh.ops.create_cube(shape, size=1.0)["verts"]
        for v in bar:
            v.co = Vector((v.co.x * (high.x - low.x) * 0.92, v.co.y * 0.085 + low.y - 0.13, v.co.z * (high.z - low.z)))
    middle = (low + high) * 0.5
    scale = height / 0.72  # The font's figures are about 0.72 tall.
    normal, up = normal.normalized(), (up - normal * up.dot(normal)).normalized()
    right = up.cross(normal)
    turn = Matrix((right, up, normal)).transposed()
    for v in shape.verts:
        flat = Vector(((v.co.x - middle.x) * scale, (v.co.y - middle.y) * scale, RAISED if v.co.z > middle.z else -0.03))
        v.co = place + turn @ flat
    return shape


def to_game(v):
    return [round(v.x, 5), round(v.z, 5), round(-v.y, 5)]


about, made_dice = {}, []
for index, sides in enumerate((2, 4, 6, 8, 10, 12, 20, 100)):
    points = corners(sides)
    shape = solid(points)
    faces = [(f.normal.copy(), f.calc_center_median(), [v.co.copy() for v in f.verts]) for f in shape.faces]
    if sides == 2:
        faces = [f for f in faces if abs(f[0].z) > 0.9]
    faces.sort(key=lambda f: (round(f[0].z, 3), round(math.atan2(f[0].y, f[0].x), 3)))
    height, rise = NUMBERS[sides]
    figures, shown = [], []
    if sides == 4:  # The number at the top corner counts, so each face carries three.
        for value, corner in enumerate(points, 1):
            shown.append((corner.normalized(), value))
        for normal, middle, ring in faces:
            for corner in ring:
                value = next(i for i, p in enumerate(points, 1) if (p - corner).length < 1e-4)
                figures.append(number(str(value), height, middle + (corner - middle) * 0.44, normal, corner - middle, False))
    else:
        given = [1, 2] if sides == 2 else values([f[0] for f in faces], min(sides, 20) if sides != 100 else 10)
        if sides == 100:
            given = [(value - 1) * 10 for value in given]
        for (normal, middle, ring), value in zip(faces, given):
            shown.append((normal, value))
            if sides == 2:
                up = Vector((0, 1, 0))
            elif sides == 6:
                up = (ring[0] + ring[1]) / 2 - middle
            elif sides in (10, 100):
                up = max(ring, key=lambda p: abs(p.z)) - middle
            else:
                up = max(ring, key=lambda p: (round((p - middle).length, 3), p.z, p.x)) - middle
            figures.append(number("%02d" % value if sides == 100 else str(value), height, middle + up.normalized() * rise, normal, up, value in (6, 9) and 8 < sides < 100))
    bmesh.ops.bevel(shape, geom=list(shape.edges) + list(shape.verts), offset=ROUND if sides > 2 else 0.035, segments=3, profile=0.5, affect="EDGES")
    for face in shape.faces:
        face.smooth = True
        face.material_index = 0
    body = bpy.data.meshes.new("d%d" % sides)
    shape.to_mesh(body)
    shape.free()
    joined = bmesh.new()
    joined.from_mesh(body)
    for figure in figures:
        spare = bpy.data.meshes.new("spare")
        figure.to_mesh(spare)
        figure.free()
        before = len(joined.faces)
        joined.from_mesh(spare)
        joined.faces.ensure_lookup_table()
        for face in joined.faces[before:]:
            face.material_index = 1
            face.smooth = False
        bpy.data.meshes.remove(spare)
    bmesh.ops.triangulate(joined, faces=joined.faces)
    joined.to_mesh(body)
    joined.free()
    body.materials.append(black)
    body.materials.append(gold)
    die = bpy.data.objects.new("d%d" % sides, body)
    scene.collection.objects.link(die)
    weighted = die.modifiers.new("normals", "WEIGHTED_NORMAL")  # Big faces stay flat, and only the rounded edges curve.
    weighted.keep_sharp = True
    made_dice.append(die)
    about["d%d" % sides] = {"corners": [to_game(p) for p in points], "numbers": [{"way": to_game(way), "value": value} for way, value in shown]}

bpy.ops.object.select_all(action="DESELECT")
for die in made_dice:
    die.select_set(True)
folder = os.path.join(PROJECT, "dice")
os.makedirs(folder, exist_ok=True)
bpy.ops.export_scene.gltf(filepath=os.path.join(folder, "dice.glb"), export_format="GLB", use_selection=True, use_active_scene=True,
    export_apply=True, export_yup=True, export_texcoords=False, export_animations=False)
with open(os.path.join(folder, "dice.json"), "w", newline="\n") as file:
    json.dump(about, file, indent="\t")
for index, die in enumerate(made_dice):  # Side by side, only for looking at them here.
    die.location.x = index * 2.3
print("dice:", {d.name: len(d.data.polygons) for d in made_dice}, os.path.getsize(os.path.join(folder, "dice.glb")) // 1024, "KB")
