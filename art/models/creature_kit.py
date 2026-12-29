"""Shared tools for sculpting monsters from code. art/models/spindlejaw/build.py shows how to use them; the Thornmaw has its own older copies.

Shapes are measured as x right, y forward, z up, in metres, and turned to face Blender's front by into_blender.
"""
import math
import os
import bmesh
import bpy
import numpy as np
from mathutils import Vector, noise


def lerp(a, b, t):
    return a + (b - a) * t


def smooth(a, b, x):
    t = min(max((x - a) / (b - a), 0.0), 1.0)
    return t * t * (3 - 2 * t)


def mix(a, b, t):
    return tuple(lerp(p, q, t) for p, q in zip(a, b))


def V(*p):
    return np.array(p, dtype=float)


def unit(v):
    return v / max(np.linalg.norm(v), 1e-9)


def bezier(control, n):
    out = []
    for i in range(n):
        points = [np.array(p, dtype=float) for p in control]
        t = i / (n - 1)
        while len(points) > 1:
            points = [a * (1 - t) + b * t for a, b in zip(points, points[1:])]
        out.append(points[0])
    return np.array(out)


class Build:
    """Collects every piece into one mesh, with its color, shine, cloth-like place and bones."""

    def __init__(self):
        self.points, self.faces, self.uvs = [], [], []
        self.colors, self.shines, self.bones, self.fibers = [], [], [], []
        self.glows = []  # The numbers of the faces that glow.
        self.is_glowing = False  # Whatever is added while this is on glows.

    def grid(self, rows, paint, bones, shine=0.0, fiber=0.0, wrap=True, caps=(True, True)):
        """`rows` is [along][around] points. paint(v, u) gives a color, or a color and a shine; v and u go from 0 to 1."""
        rows = np.asarray(rows, dtype=float)
        first_face = len(self.faces)
        nv, nu, _ = rows.shape
        start = len(self.points)
        for i in range(nv):
            for j in range(nu):
                v, u = i / (nv - 1), j / (nu if wrap else nu - 1)
                look = paint(v, u)
                color, shiny = look if isinstance(look[0], tuple) else (look, shine)
                self.points.append(tuple(rows[i, j]))
                self.colors.append(color)
                self.shines.append(shiny)
                self.fibers.append(fiber)
                self.bones.append(bones(v, u) if callable(bones) else bones)
        ring = np.linalg.norm(np.roll(rows, -1, axis=1) - rows, axis=2)
        if not wrap:
            ring = ring[:, :-1]
        round_length = ring.sum(axis=1).mean()
        steps = np.linalg.norm(np.diff(rows, axis=0), axis=2).mean(axis=1)
        along = np.concatenate([[0.0], np.cumsum(steps)])
        columns = nu if wrap else nu - 1
        for i in range(nv - 1):
            for j in range(columns):
                k = (j + 1) % nu
                self.faces.append((start + i * nu + j, start + i * nu + k, start + (i + 1) * nu + k, start + (i + 1) * nu + j))
                a, b = j / columns * round_length, (j + 1) / columns * round_length
                self.uvs.append([(a, along[i]), (b, along[i]), (b, along[i + 1]), (a, along[i + 1])])
        for end, wanted in ((0, caps[0]), (nv - 1, caps[1])):
            if wanted and wrap:
                middle = len(self.points)
                first = start + end * nu
                self.points.append(tuple(rows[end].mean(axis=0)))
                for store in (self.colors, self.shines, self.fibers, self.bones):
                    store.append(store[first])
                for j in range(nu):
                    k = (j + 1) % nu
                    self.faces.append((first + j, first + k, middle))
                    a, b = j / nu * round_length, (j + 1) / nu * round_length
                    self.uvs.append([(a, along[end]), (b, along[end]), ((a + b) / 2, along[end] + 0.01)])
        if self.is_glowing:
            self.glows.extend(range(first_face, len(self.faces)))

    def tube(self, path, radius, around, paint, bones, shine=0.0, fiber=0.0, squash=1.0, up=(0, 0, 1)):
        """A round thing along a path. radius(v, angle) in metres."""
        path = np.asarray(path, dtype=float)
        n = len(path)
        ways = np.gradient(path, axis=0)
        side = unit(np.cross(unit(ways[0]), np.array(up) + 1e-4))
        rows = []
        for i in range(n):
            way = unit(ways[i])
            side = unit(side - way * side.dot(way))
            other = np.cross(way, side)
            ring = []
            for j in range(around):
                angle = j / around * math.tau
                r = radius(i / (n - 1), angle)
                ring.append(path[i] + side * math.cos(angle) * r + other * math.sin(angle) * r * squash)
            rows.append(ring)
        self.grid(rows, paint, bones, shine, fiber)


class Form:
    """A round body along a path. Plates, spikes and cells ask it where its surface is."""

    def __init__(self, path, wide, tall, up=(0, 0, 1), under=1.0):
        self.path = np.asarray(path, dtype=float)
        self.shares = np.linspace(0, 1, len(self.path))
        self.wide, self.tall, self.up, self.under = wide, tall, np.array(up, dtype=float), under
        self.long = np.linalg.norm(np.diff(self.path, axis=0), axis=1).sum()

    def frame(self, t):
        def spot(s):
            return np.array([np.interp(s, self.shares, self.path[:, i]) for i in range(3)])
        inside = min(max(t, 0.0), 1.0)
        way = unit(spot(min(inside + 0.03, 1)) - spot(max(inside - 0.03, 0)))
        side = unit(np.cross(way, self.up))
        beyond = min(t, 0) + max(t - 1, 0)
        return spot(min(max(t, 0), 1)) + way * beyond * self.long, side, np.cross(side, way)

    def size(self, knots, t):
        shares = np.linspace(0, 1, len(knots))
        return sum(np.interp(min(max(t + d, 0), 1), shares, knots) for d in (-0.06, -0.03, 0, 0.03, 0.06)) / 5

    def at(self, t, a, out=0.0):
        """t from 0 to 1 along it, a around it from the top. `out` lifts the place off the surface."""
        middle, side, over = self.frame(t)
        wide, tall = self.size(self.wide, t), self.size(self.tall, t)
        if math.cos(a) < 0:
            tall *= self.under
        normal = unit(side * math.sin(a) / max(wide, 0.02) + over * math.cos(a) / max(tall, 0.02))
        return middle + side * math.sin(a) * wide + over * math.cos(a) * tall + normal * out

    def out(self, t, a):
        return unit(self.at(t, a, 1.0) - self.at(t, a, 0.0))

    def rows(self, along, around, lift=lambda t, a: 0.0, start=0.0, end=1.0):
        return [[self.at(t, j / around * math.tau, lift(t, j / around * math.tau)) for j in range(around)] for t in np.linspace(start, end, along)]


def turned(p):
    return (-p[0], -p[1], p[2])  # To face Blender's front.


def into_blender(made, name, bones, rough=0.012, camera_height=1.6):
    """Makes a scene called `name` with the shape, its colors, a skeleton and weights. `bones` lists (name, head, tail, parent)."""
    scene = bpy.data.scenes.get(name) or bpy.data.scenes.new(name)
    for thing in list(scene.objects):
        bpy.data.objects.remove(thing, do_unlink=True)
    bpy.context.window.scene = scene
    scene.render.fps = 30
    mesh = bpy.data.meshes.new(name)
    for index, point in enumerate(made.points):  # Nothing alive is perfectly smooth.
        here = Vector(point)
        stray = noise.noise_vector(here * 6.0) * rough + noise.noise_vector(here * 17.0) * rough * 0.4
        if made.colors[index][0] > 0.4:
            stray *= 0.2  # Teeth.
        made.points[index] = tuple(here + stray)
    mesh.from_pydata([turned(p) for p in made.points], [], made.faces)
    flat = np.array([corner for face in made.uvs for corner in face], dtype=np.float32).ravel()
    for layer in ("Paint", "Metres"):
        mesh.uv_layers.new(name=layer).data.foreach_set("uv", flat)
    tone = mesh.attributes.new("tone", "FLOAT_COLOR", "POINT")
    tone.data.foreach_set("color", np.array([(*c, 1.0) for c in made.colors], dtype=np.float32).ravel())
    for title, values in (("shine", made.shines), ("fiber", made.fibers)):
        mesh.attributes.new(title, "FLOAT", "POINT").data.foreach_set("value", np.array(values, dtype=np.float32))
    for title in (name, name + " Glow"):  # A plain look for judging the shape. finish paints the real one.
        look = bpy.data.materials.new(title)
        nodes, links = look.node_tree.nodes, look.node_tree.links
        shader = next(n for n in nodes if n.type == "BSDF_PRINCIPLED")
        color = nodes.new("ShaderNodeAttribute")
        color.attribute_name = "tone"
        links.new(color.outputs["Color"], shader.inputs["Base Color"])
        shader.inputs["Roughness"].default_value = 0.42
        if title != name:
            links.new(color.outputs["Color"], shader.inputs["Emission Color"])
            shader.inputs["Emission Strength"].default_value = 0.8
        mesh.materials.append(look)
    glowing = np.zeros(len(made.faces), dtype=np.int32)
    glowing[made.glows] = 1
    mesh.polygons.foreach_set("material_index", glowing)
    body = bpy.data.objects.new(name, mesh)
    scene.collection.objects.link(body)
    work = bmesh.new()
    work.from_mesh(mesh)
    bmesh.ops.recalc_face_normals(work, faces=work.faces)
    work.to_mesh(mesh)
    work.free()
    mesh.polygons.foreach_set("use_smooth", [True] * len(mesh.polygons))
    mesh.set_sharp_from_angle(angle=math.radians(50))

    frame = bpy.data.armatures.new(name)
    rig = bpy.data.objects.new(name + " Armature", frame)
    scene.collection.objects.link(rig)
    bpy.context.view_layer.objects.active = rig
    bpy.ops.object.mode_set(mode="EDIT")
    for title, head, tail, parent in bones:
        one = frame.edit_bones.new(title)
        one.head, one.tail = turned(head), turned(tail)
        if parent:
            one.parent = frame.edit_bones[parent]
        else:
            one.use_deform = False
    bpy.ops.object.mode_set(mode="OBJECT")
    groups = {}
    for index, weights in enumerate(made.bones):
        total = sum(weights.values())
        for title, share in weights.items():
            if share / total > 0.001:
                groups.setdefault(title, []).append((index, share / total))
    for title, members in groups.items():
        assert title in frame.bones, title
        group = body.vertex_groups.new(name=title)
        for index, share in members:
            group.add([index], share, "REPLACE")
    body.parent = rig
    body.modifiers.new("Armature", "ARMATURE").object = rig
    for title, place, energy, size in (("key", (-5, -6, 7), 1500, 3), ("rim", (5, 5, 6), 1300, 2), ("fill", (5, -6, 2), 500, 4)):
        light = bpy.data.lights.new(name + " " + title, "AREA")
        light.energy, light.size = energy, size
        lamp = bpy.data.objects.new(name + " " + title, light)
        lamp.location = place
        lamp.rotation_euler = (Vector((0, 0, camera_height)) - Vector(place)).to_track_quat("-Z", "Y").to_euler()
        scene.collection.objects.link(lamp)
    scene.world = bpy.data.worlds.get(name) or bpy.data.worlds.new(name)
    print("points", len(mesh.vertices), "triangles", sum(len(p.vertices) - 2 for p in mesh.polygons), "bones", len(frame.bones))
    return body, rig


def finish(name, folder, size=2048, wander=0.42, wash=(0.50, 0.47, 0.62, 1), deep=(0.48, 0.42, 0.55, 1), worn_edges=0.8,
           pale_edge=(0.36, 0.39, 0.38, 1), cracks=None, crack_scale=2.6):
    """Paints the model and saves what the game uses: body.glb and paint.png, whose alpha says how shiny each spot is.
    Painted like the characters: flat color, shade in washes with clear edges (`wash` and `deep` tint them, `wander` makes them roam) and thin lines.
    `cracks` is the color of something that seeps through fine cracks in dark parts."""
    os.makedirs(folder, exist_ok=True)
    scene = bpy.data.scenes[name]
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

    look, lamp = mesh.materials[0], mesh.materials[1]
    for index, one in enumerate(mesh.materials):  # Both are painted into the same picture.
        mesh.materials[index] = look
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
        for title, number in (("From Min", a), ("From Max", b), ("To Min", low), ("To Max", high)):
            made.inputs[title].default_value = number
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


    def attribute(title, output):
        made = node("Attribute", attribute_name=title)
        return made.outputs[output]


    place = node("TexCoord").outputs["Object"]
    metres = node("UVMap", uv_map="Metres").outputs["UV"]
    tone, shine, fiber = attribute("tone", "Color"), attribute("shine", "Fac"), attribute("fiber", "Fac")
    big, fine = noisy(1.7, 2, place), noisy(9.0, 3, place)
    normal = node("NewGeometry")
    up = node("SeparateXYZ")
    L.new(normal.outputs["Normal"], up.inputs[0])
    point = normal.outputs["Pointiness"]
    hollow = node("AmbientOcclusion", samples=8)
    hollow.inputs["Distance"].default_value = 0.35

    def layer(under, share, color, times=False):
        """Lays a wash over what is there: a color, or one that darkens."""
        made = node("Mix", data_type="RGBA", blend_type="MULTIPLY" if times else "MIX")
        both = [s for s in made.inputs if s.type == "RGBA"]
        L.new(share, made.inputs[0])
        L.new(under, both[0])
        if isinstance(color, tuple):
            both[1].default_value = color
        else:
            L.new(color, both[1])
        return next(o for o in made.outputs if o.type == "RGBA")

    # Flat color in three tones with clear edges, as on the characters: how closed in a spot is, which way it faces, and a brush that wanders.
    lit = calc("ADD", calc("MULTIPLY", up.outputs["Z"], 0.30), calc("MULTIPLY", calc("SUBTRACT", hollow.outputs["AO"], 0.78), 1.0))
    lit = calc("ADD", lit, calc("ADD", calc("MULTIPLY", calc("SUBTRACT", big, 0.5), wander), calc("MULTIPLY", calc("SUBTRACT", fine, 0.5), wander * 0.25)))
    painted = layer(tone, calc("SUBTRACT", 1.0, span(lit, -0.10, -0.03)), wash, True)
    painted = layer(painted, calc("SUBTRACT", 1.0, span(lit, -0.38, -0.30)), deep, True)
    lighter = node("VectorMath", operation="MULTIPLY_ADD")
    L.new(tone, lighter.inputs[0])
    lighter.inputs[1].default_value = (1.45, 1.45, 1.45)
    lighter.inputs[2].default_value = (0.010, 0.010, 0.014)
    painted = layer(painted, calc("MULTIPLY", span(lit, 0.20, 0.26), 0.75), lighter.outputs[0])
    dim = node("SeparateColor")
    L.new(tone, dim.inputs[0])
    dark_part = span(dim.outputs[0], 0.10, 0.20, 1.0, 0.0)  # Not teeth, claws or cells.
    if cracks:
        bent = node("VectorMath", operation="ADD")
        wobble = node("TexNoise")
        wobble.inputs["Scale"].default_value = 1.6
        wobble.inputs["Detail"].default_value = 1.5
        L.new(place, wobble.inputs["Vector"])
        L.new(place, bent.inputs[0])
        L.new(next(o for o in wobble.outputs if o.type == "RGBA"), bent.inputs[1])
        web = node("TexVoronoi", feature="DISTANCE_TO_EDGE")
        web.inputs["Scale"].default_value = crack_scale
        L.new(bent.outputs[0], web.inputs["Vector"])
        wide = calc("ADD", span(noisy(1.3, 1, place), 0.50, 0.70, 0.0, 0.060), 0.0001)  # Strokes that swell and run out, only here and there.
        near = calc("DIVIDE", web.outputs["Distance"], wide)
        smoothest = span(shine, 0.90, 0.95, 1.0, 0.0)  # None on anything as smooth as glass.
        there = calc("MULTIPLY", calc("MULTIPLY", dark_part, smoothest), span(wide, 0.006, 0.012))
        border = calc("MULTIPLY", there, span(near, 0.95, 1.15, 1.0, 0.0))
        middle = calc("MULTIPLY", there, span(near, 0.52, 0.66, 1.0, 0.0))
        heart = calc("MULTIPLY", there, span(near, 0.14, 0.24, 1.0, 0.0))
        painted = layer(painted, border, tuple(c * 0.22 for c in cracks[:3]) + (1.0,))
        painted = layer(painted, middle, cracks)
        painted = layer(painted, heart, tuple(min(c * 1.25 + 0.10, 1.0) for c in cracks[:3]) + (1.0,))
    # Thin lines, as if drawn: pale along edges, dark in creases.
    painted = layer(painted, calc("MULTIPLY", calc("MULTIPLY", span(point, 0.555, 0.575), dark_part), worn_edges), pale_edge)
    painted = layer(painted, calc("MULTIPLY", span(point, 0.425, 0.445, 1.0, 0.0), 0.8), (0.25, 0.20, 0.28, 1), True)
    final = node("VectorMath", operation="SCALE")
    L.new(painted, final.inputs[0])
    final.inputs["Scale"].default_value = 1.0
    polish = calc("MULTIPLY", shine, 0.75)
    glow, out, canvas = node("Emission"), node("OutputMaterial"), node("TexImage")
    L.new(glow.outputs[0], out.inputs["Surface"])
    N.active = canvas

    scene.render.engine = "CYCLES"
    scene.cycles.samples = 24
    scene.render.bake.margin = 6
    scene.render.bake.use_selected_to_active = False


    def bake(source, linear):
        for old in list(glow.inputs["Color"].links):
            L.remove(old)
        L.new(source, glow.inputs["Color"])
        image = bpy.data.images.new(name + " bake", size, size, float_buffer=True)
        canvas.image = image
        bpy.ops.object.bake(type="EMIT")
        pixels = np.empty(size * size * 4, dtype=np.float32)
        image.pixels.foreach_get(pixels)
        bpy.data.images.remove(image)
        return pixels.reshape(-1, 4)[:, :3]


    color = np.clip(bake(final.outputs[0], False), 0, 1)
    shiny = np.clip(bake(polish, True)[:, 0], 0.03, 1.0)  # Never fully see-through, or Godot fills the color in.
    color = np.where(color <= 0.0031308, color * 12.92, 1.055 * np.power(np.maximum(color, 1e-6), 1 / 2.4) - 0.055)
    picture = bpy.data.images.new(name + " paint", size, size, alpha=True)
    picture.alpha_mode = "CHANNEL_PACKED"
    picture.pixels.foreach_set(np.concatenate([color, shiny[:, None]], axis=1).astype(np.float32).ravel())
    picture.filepath_raw = os.path.join(folder, "paint.png")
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

    mesh.materials[1] = lamp
    for old in [m for m in bpy.data.materials if m.name == "Glow" and m != lamp]:
        old.name = "Older glow"  # Or this one would be called Glow.001.
    lamp.name = "Glow"  # The game looks for this name.
    # The game's copy carries only what it needs. The picture stays a file of its own.
    rig.data.pose_position = "POSE"
    rig.select_set(True)
    spare = mesh.copy()
    L.remove(shader.inputs["Base Color"].links[0])
    mesh.uv_layers.remove(mesh.uv_layers["Metres"])
    for title in ("tone", "shine", "fiber"):
        mesh.attributes.remove(mesh.attributes[title])
    bpy.ops.export_scene.gltf(
        filepath=os.path.join(folder, "body.glb"), export_format="GLB", use_selection=True, use_active_scene=True,
        export_animation_mode="NLA_TRACKS", export_force_sampling=True, export_frame_step=1, export_optimize_animation_size=True,
        export_yup=True, export_apply=False, export_skins=True, export_all_influences=False)
    body.data = spare
    L.new(canvas.outputs["Color"], shader.inputs["Base Color"])
    print("saved", os.path.getsize(os.path.join(folder, "body.glb")) // 1024, "KB and", os.path.getsize(os.path.join(folder, "paint.png")) // 1024, "KB")
