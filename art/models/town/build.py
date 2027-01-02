"""Builds the towns of the game, without a window, in about 20 seconds each:
    <blender> -b --factory-startup -P art/models/town/build.py -- steam brass
The names are the scripts here. Each becomes props/towns/<name>.glb with a .json of what belongs to it (doors, windows, lamps,
smoke, solid blocks). Add `picture` to draw them all into test_output/small/town_<name>.jpg, `only=home_0,works_0` for some."""
import sys, os, runpy, time, json, math, io, contextlib
HERE = os.path.dirname(os.path.abspath(__file__)); ROOT = os.path.abspath(os.path.join(HERE, "..", "..", "..")); OUT = os.path.join(ROOT, "props", "towns"); os.makedirs(OUT, exist_ok=True); sys.path[:0] = [HERE, os.path.join(HERE, "..", "granvale")]
import bpy
from mathutils import Vector as V, Matrix as M
SEEN = {"plate": "8a8a84", "corrugated": "b0aca4", "rust": "7a5440", "iron": "5a5650", "planks": "9a8468", "wood": "9a8468", "brick": "b0705a", "plaster": "e0d4bc", "stone": "b0a898", "concrete": "bcb8b0", "canvas": "c8c0b0", "glass": "ffe8c0", "brass": "c8a860", "blocks": "c8bca8", "old_plaster": "d8c8a8", "slate": "6a7078", "copper": "bcd0c4", "shell": "ffffff", "pane": "ffffff", "leaf": "ffffff"}
WORN = ("steam", "brass", "future") # Sets whose edges are worn: see edges.py.
def picture(name, done, models, lin, looks):
    """Plain shaded shapes, for judging form before the game sees them."""
    sc = bpy.context.scene; x = 0.; row = 0.; far = 0.; deep = 0.; tops = []
    for m, o in zip(models, done):
        me = o.data; c = me.color_attributes["Color"].data; k = me.uv_layers["Kind"].data
        for i in range(len(c)): q = c[i].color; b = lin(SEEN[looks[int(round(k[i].uv[0]))]]); a = .35 + .65 * q[3]; g = 1 - k[i].uv[1]; g = g if g > .05 else 0; e = 1 + g * 2; c[i].color = (q[0] * 2 * b.x * a * e, q[1] * 2 * b.y * a * e, q[2] * 2 * b.z * a * e, 1)
        if name == "cities": o.scale = (.05,) * 3
        lo = min(p[0] for p in o.bound_box) * o.scale[0]; hi = max(p[0] for p in o.bound_box) * o.scale[0]
        if x > 46: x = 0; row += 1
        o.location = (x - lo, row * 26, row * 0); q = []
        for w in m.notes["windows"]: a = w["at"]; t = M(((a[0], a[3], a[6], a[9]), (a[1], a[4], a[7], a[10]), (a[2], a[5], a[8], a[11]), (0, 0, 0, 1))); s, h = w["size"][0] / 2, w["size"][1] / 2; q += [[t @ V(p) for p in ((-s, -h, 0), (s, -h, 0), (s, h, 0), (-s, h, 0))]]
        if q: g = bpy.data.meshes.new("w"); g.from_pydata([(p.x, -p.z, p.y) for f in q for p in f], [], [tuple(range(i * 4, i * 4 + 4)) for i in range(len(q))]); wo = bpy.data.objects.new("w", g); wo.location = o.location; sc.collection.objects.link(wo); g.materials.append(glass())
        x += hi - lo + 2.5; far = max(far, x)
    mat = bpy.data.materials.new("seen"); mat.use_nodes = True; n = mat.node_tree; at = n.nodes.new("ShaderNodeVertexColor"); at.layer_name = "Color"; b = n.nodes["Principled BSDF"]; n.links.new(at.outputs[0], b.inputs["Base Color"]); b.inputs["Roughness"].default_value = .8
    for o in done: o.data.materials.clear(); o.data.materials.append(mat)
    bpy.ops.mesh.primitive_plane_add(size=600, location=(20, 0, -.02)); g = bpy.data.materials.new("g"); g.use_nodes = True; g.node_tree.nodes["Principled BSDF"].inputs["Base Color"].default_value = (.35, .29, .22, 1); bpy.context.object.data.materials.append(g)
    sun = bpy.data.objects.new("sun", bpy.data.lights.new("sun", "SUN")); sun.data.energy = 3.5; sun.data.angle = .02; sun.data.color = (1, .92, .8); sun.rotation_euler = (math.radians(50), 0, math.radians(-38)); sc.collection.objects.link(sun)
    wd = bpy.data.worlds.new("w"); sc.world = wd; wd.use_nodes = True; wd.node_tree.nodes["Background"].inputs[0].default_value = (.5, .62, .8, 1); wd.node_tree.nodes["Background"].inputs[1].default_value = .75
    cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam")); sc.collection.objects.link(cam); sc.camera = cam; rows = int(row) + 1; cam.data.type = "ORTHO"; cam.data.ortho_scale = far + 2; cam.rotation_euler = (math.radians(68), 0, 0); mid = V((far / 2 - 1, (rows - 1) * 13, 7)); cam.location = mid + V((0, -math.sin(math.radians(68)), math.cos(math.radians(68)))) * 120; cam.data.clip_end = 400
    sc.render.engine = "BLENDER_EEVEE_NEXT" if "BLENDER_EEVEE_NEXT" in [e.identifier for e in type(sc.render).bl_rna.properties["engine"].enum_items] else "BLENDER_EEVEE"; sc.view_settings.view_transform = "Standard"; sc.render.resolution_x = 1800; sc.render.resolution_y = int(1800 * (rows * 26 * math.cos(math.radians(68)) + 20) / (far + 2)); sc.render.image_settings.file_format = "JPEG"; sc.render.filepath = os.path.join(ROOT, "test_output", "small", "town_" + name + ".jpg"); bpy.ops.render.render(write_still=True)
def glass():
    m = bpy.data.materials.get("pane")
    if not m: m = bpy.data.materials.new("pane"); m.use_nodes = True; b = m.node_tree.nodes["Principled BSDF"]; b.inputs["Base Color"].default_value = (.05, .08, .1, 1); b.inputs["Roughness"].default_value = .15; b.inputs["Emission Color"].default_value = (.9, .6, .3, 1); b.inputs["Emission Strength"].default_value = .12
    return m
def part_them(kit, much):
    """Pieces that touch often end in the same place, and such faces flicker. So each piece grows by a hair, every one by another."""
    put = kit.Model.put
    def apart(s, pts, *a, **k):
        first = len(s.v); out = put(s, pts, *a, **k); new = s.v[first:]
        if new:
            lo = [min(p[i] for p in new) for i in range(3)]; hi = [max(p[i] for p in new) for i in range(3)]; s.piece = getattr(s, "piece", 0) + 1; e = [much * (.05 + (s.piece * g % 1.)) for g in (.618034, .754878, .569840)]
            for i in range(first, len(s.v)):
                p = s.v[i]; s.v[i] = V([p[c] + (e[c] if hi[c] - lo[c] < 1e-5 else e[c] * (2 * (p[c] - lo[c]) / (hi[c] - lo[c]) - 1)) for c in range(3)])
        return out
    kit.Model.put = apart
def ground_plan(m):
    """What the ground floor covers, as x and z from and to, and how tall it all is."""
    low = [p for p in m.v if .25 < p[1] < 2.4] or m.v
    return dict(box=[min(p[0] for p in low), min(p[2] for p in low), max(p[0] for p in low), max(p[2] for p in low)], tall=max(p[1] for p in m.v))
def make(name, only=(), shown=False):
    for old in ("kit", "walls", "check", "rooms", "forms"): sys.modules.pop(old, None)
    began = time.time(); import kit as k0; part_them(k0, .15 if name == "cities" else .004); runpy.run_path(os.path.join(HERE, name + ".py")); kit = sys.modules["kit"]; models = [m for m in kit.models if not only or m.name in only]; done = []
    for m in models: o = m.finish(); o.name = m.name; done.append(o)
    from check import fights
    bad = [(m.name, *f) for m, o in zip(models, done) for f in [fights(o, near=.0002)] if f[0]]
    from edges import lay
    worn = [e for e in (lay(o, m, kit.LOOKS) for m, o in zip(models, done)) if e] if name in WORN else []
    if not only:
        bpy.ops.object.select_all(action="DESELECT"); [o.select_set(True) for o in done + worn]
        with contextlib.redirect_stdout(io.StringIO()): bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, name + ".glb"), use_selection=True, export_format="GLB", export_materials="PLACEHOLDER", export_vertex_color="ACTIVE", export_all_vertex_colors=False, export_animations=False)
        json.dump({m.name: {**{k: v for k, v in m.notes.items() if v}, **ground_plan(m)} for m in models}, open(os.path.join(OUT, name + ".json"), "w"), separators=(",", ":"), default=lambda v: round(v, 4))
    print("TOWN", name, [(m.name, m.tris, len(m.notes["windows"])) for m in models], "took", round(time.time() - began, 1)); print("FACES IN THE SAME PLACE:", str(bad)[:700] or "none")
    for e in worn: bpy.data.objects.remove(e)
    if shown: picture(name, done, models, kit.lin, kit.LOOKS)
if __name__ == "__main__":
    words = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []; only = [w[5:].split(",") for w in words if w.startswith("only=")]
    for w in words:
        if w != "picture" and not w.startswith("only="): bpy.ops.wm.read_factory_settings(use_empty=True); make(w, only[0] if only else (), "picture" in words)
