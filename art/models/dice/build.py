"""The dice: D2, D4, D6, D8, D10, D12 and D20, black with gold edges and no numbers. Saves dice/dice.glb and dice/dice.json.
Run it with Blender, without a window (seconds), from the project's folder:
    blender -b --factory-startup --python-exit-code 1 --python art/models/dice/build.py
dice.json holds each die's corners, for bumping into things. The game's results come from a random number generator (scripts/dice/dice_table.gd).
Every die is one unit from its middle to its farthest corner."""
import json
import math
import os
import bmesh
import bpy
from mathutils import Vector

PROJECT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__)))))

# --- Taste ---
BLACK = (0.008, 0.008, 0.010)
GOLD = (0.83, 0.55, 0.16)
ROUND = 0.055         # How far edges and corners are rounded off, which is also how wide the gold is.
COIN = 0.13           # Half the thickness of the D2.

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
    elif sides == 10:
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


def to_game(v):
    return [round(v.x, 5), round(v.z, 5), round(-v.y, 5)]


about, made_dice = {}, []
for sides in (2, 4, 6, 8, 10, 12, 20):
    points = corners(sides)
    shape = solid(points)
    # A coin only has its two rims, not a line at every corner of its edge.
    edges = [e for e in shape.edges if sides > 2 or abs(e.verts[0].co.z - e.verts[1].co.z) < 0.01]
    for face in shape.faces:
        face.material_index = 0
    bmesh.ops.bevel(shape, geom=edges + list(shape.verts) if sides > 2 else edges, offset=ROUND if sides > 2 else 0.035, segments=3, profile=0.5, affect="EDGES", material=1)
    for face in shape.faces:
        face.smooth = True
    bmesh.ops.triangulate(shape, faces=shape.faces)
    body = bpy.data.meshes.new("d%d" % sides)
    shape.to_mesh(body)
    shape.free()
    body.materials.append(black)
    body.materials.append(gold)
    die = bpy.data.objects.new("d%d" % sides, body)
    scene.collection.objects.link(die)
    weighted = die.modifiers.new("normals", "WEIGHTED_NORMAL")  # Big faces stay flat, and only the rounded edges curve.
    weighted.keep_sharp = True
    made_dice.append(die)
    about["d%d" % sides] = [to_game(p) for p in points]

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
