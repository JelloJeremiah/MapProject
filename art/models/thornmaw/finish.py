"""Paints the Thornmaw and saves what the game uses: creatures/thornmaw/body.glb and paint.png. Run after build.py and moves.py.
The picture's alpha says how shiny each spot is, for shaders/ink_metal.gdshader. All taste settings are below."""
import math
import os
import bpy
import numpy as np

# --- Taste ---
SIZE = 2048
BLOTCHES = 0.45       # How uneven the color is, in large patches.
FIBERS = 0.75         # How stringy the flesh looks.
SCRATCHES = 0.55      # Pale scuffs on armor.
WORN_EDGES = 0.9      # Pale edges on armor.
HOLLOWS = 0.85        # How dark corners get.

FOLDER = os.path.join(PROJECT, "creatures", "thornmaw")
os.makedirs(FOLDER, exist_ok=True)
scene = bpy.data.scenes["Thornmaw"]
bpy.context.window.scene = scene
body = next(o for o in scene.objects if o.type == "MESH")
rig = next(o for o in scene.objects if o.type == "ARMATURE")
mesh = body.data

bpy.ops.object.select_all(action="DESELECT")
body.select_set(True)
bpy.context.view_layer.objects.active = body
rig.data.pose_position = "REST"

# Every piece already lies flat, measured in metres. Pack them into one picture.
mesh.uv_layers["Paint"].active = True
bpy.ops.object.mode_set(mode="EDIT")
bpy.ops.mesh.select_all(action="SELECT")
bpy.ops.uv.select_all(action="SELECT")
bpy.ops.uv.pack_islands(rotate=True, scale=True, margin=0.0025)
bpy.ops.object.mode_set(mode="OBJECT")

look = mesh.materials[0]
tree = look.node_tree
tree.nodes.clear()
N, L = tree.nodes, tree.links


def node(kind, **settings):
    made = N.new("ShaderNode" + kind)
    for key, value in settings.items():
        setattr(made, key, value)
    return made


def calc(kind, a, b=None, c=None):
    made = node("Math", operation=kind)
    for index, value in enumerate((a, b, c)):
        if value is None:
            continue
        if isinstance(value, (int, float)):
            made.inputs[index].default_value = value
        else:
            L.new(value, made.inputs[index])
    return made.outputs[0]


def span(value, a, b, low=0.0, high=1.0):
    made = node("MapRange", interpolation_type="SMOOTHSTEP")
    L.new(value, made.inputs["Value"])
    for name, number in (("From Min", a), ("From Max", b), ("To Min", low), ("To Max", high)):
        made.inputs[name].default_value = number
    return made.outputs["Result"]


def noisy(scale, detail=4.0, place=None, stretch=None):
    made = node("TexNoise")
    made.inputs["Scale"].default_value = scale
    made.inputs["Detail"].default_value = detail
    if place is not None:
        if stretch:
            mapping = node("Mapping")
            mapping.inputs["Scale"].default_value = stretch
            L.new(place, mapping.inputs["Vector"])
            place = mapping.outputs["Vector"]
        L.new(place, made.inputs["Vector"])
    return next(o for o in made.outputs if o.type == "VALUE")


def attribute(name, output):
    made = node("Attribute", attribute_name=name)
    return made.outputs[output]


place = node("TexCoord").outputs["Object"]
metres = node("UVMap", uv_map="Metres").outputs["UV"]
tone, shine, fiber = attribute("tone", "Color"), attribute("shine", "Fac"), attribute("fiber", "Fac")
armor = span(shine, 0.6, 0.8)
light = calc("ADD", 1.0 - BLOTCHES, calc("MULTIPLY", noisy(4.5, 5, place), BLOTCHES * 2))
strings = span(noisy(1.0, 5, metres, (46, 5, 1)), 0.34, 0.66, 1 - FIBERS, 1 + FIBERS * 0.75)
light = calc("MULTIPLY", light, calc("ADD", calc("MULTIPLY", strings, fiber), calc("SUBTRACT", 1.0, fiber)))
light = calc("MULTIPLY", light, span(noisy(70, 2, place), 0.3, 0.7, 0.86, 1.12))
point = node("NewGeometry").outputs["Pointiness"]
worn = calc("MULTIPLY", span(point, 0.515, 0.60), span(noisy(16, 5, place), 0.35, 0.6))
scuffs = calc("MULTIPLY", span(noisy(1.0, 6, metres, (60, 7, 1)), 0.60, 0.70), span(noisy(6, 3, place), 0.45, 0.65))
pale = calc("MULTIPLY", armor, calc("MAXIMUM", calc("MULTIPLY", worn, WORN_EDGES), calc("MULTIPLY", scuffs, SCRATCHES)))
hollow = node("AmbientOcclusion", samples=16)
hollow.inputs["Distance"].default_value = 0.30
dark = calc("MULTIPLY", span(hollow.outputs["AO"], 0.15, 0.95, 1 - HOLLOWS, 1.0), span(point, 0.40, 0.50, 0.45, 1.0))
lit = node("VectorMath", operation="SCALE")
L.new(tone, lit.inputs[0])
L.new(light, lit.inputs["Scale"])
mixed = node("Mix", data_type="RGBA")
colors = [s for s in mixed.inputs if s.type == "RGBA"]
L.new(pale, mixed.inputs[0])
L.new(lit.outputs[0], colors[0])
colors[1].default_value = (0.36, 0.39, 0.38, 1)
final = node("VectorMath", operation="SCALE")
L.new(next(o for o in mixed.outputs if o.type == "RGBA"), final.inputs[0])
L.new(dark, final.inputs["Scale"])
polish = calc("MULTIPLY", shine, span(noisy(22, 5, place), 0.3, 0.65, 0.45, 1.0))
glow, out, canvas = node("Emission"), node("OutputMaterial"), node("TexImage")
L.new(glow.outputs[0], out.inputs["Surface"])
N.active = canvas

scene.render.engine = "CYCLES"
scene.cycles.samples = 12
scene.render.bake.margin = 6
scene.render.bake.use_selected_to_active = False


def bake(source, linear):
    for old in list(glow.inputs["Color"].links):
        L.remove(old)
    L.new(source, glow.inputs["Color"])
    image = bpy.data.images.new("Thornmaw bake", SIZE, SIZE, float_buffer=True)
    canvas.image = image
    bpy.ops.object.bake(type="EMIT")
    pixels = np.empty(SIZE * SIZE * 4, dtype=np.float32)
    image.pixels.foreach_get(pixels)
    bpy.data.images.remove(image)
    return pixels.reshape(-1, 4)[:, :3]


color = np.clip(bake(final.outputs[0], False), 0, 1)
shiny = np.clip(bake(polish, True)[:, 0], 0.03, 1.0)  # Never fully see-through, or Godot fills the color in.
color = np.where(color <= 0.0031308, color * 12.92, 1.055 * np.power(np.maximum(color, 1e-6), 1 / 2.4) - 0.055)
picture = bpy.data.images.new("Thornmaw paint", SIZE, SIZE, alpha=True)
picture.alpha_mode = "CHANNEL_PACKED"
picture.pixels.foreach_set(np.concatenate([color, shiny[:, None]], axis=1).astype(np.float32).ravel())
picture.filepath_raw = os.path.join(FOLDER, "paint.png")
picture.file_format = "PNG"
picture.save()

# Show the result in Blender too.
N.clear()
canvas, shader, out = node("TexImage"), node("BsdfPrincipled"), node("OutputMaterial")
canvas.image = picture
L.new(canvas.outputs["Color"], shader.inputs["Base Color"])
shader.inputs["Roughness"].default_value = 0.4
L.new(shader.outputs[0], out.inputs["Surface"])
scene.render.engine = "BLENDER_EEVEE"

# The game's copy carries only what it needs. The picture stays a file of its own.
rig.data.pose_position = "POSE"
rig.select_set(True)
spare = mesh.copy()
L.remove(shader.inputs["Base Color"].links[0])
mesh.uv_layers.remove(mesh.uv_layers["Metres"])
for name in ("tone", "shine", "fiber"):
    mesh.attributes.remove(mesh.attributes[name])
bpy.ops.export_scene.gltf(
    filepath=os.path.join(FOLDER, "body.glb"), export_format="GLB", use_selection=True, use_active_scene=True,
    export_animation_mode="NLA_TRACKS", export_force_sampling=True, export_frame_step=1, export_optimize_animation_size=True,
    export_yup=True, export_apply=False, export_skins=True, export_all_influences=False)
body.data = spare
L.new(canvas.outputs["Color"], shader.inputs["Base Color"])
print("saved", os.path.getsize(os.path.join(FOLDER, "body.glb")) // 1024, "KB and", os.path.getsize(os.path.join(FOLDER, "paint.png")) // 1024, "KB")
