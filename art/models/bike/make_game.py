"""Builds a lighter copy of the motorcycle for the game, paints its wear into pictures, and splits it into moving parts.
Run: blender -b --factory-startup -P make_game.py -- [picture size]"""
import bpy, sys, os, time, math, re
import numpy as np
from mathutils import Vector as V
HERE = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, HERE); OUT = os.path.join(HERE, "..", "..", "..", "vehicles", "motorcycle"); os.makedirs(OUT, exist_ok=True)
SIZE = int(sys.argv[sys.argv.index("--") + 1]) if "--" in sys.argv else 4096
for o in list(bpy.data.objects): bpy.data.objects.remove(o)
import kit
kit.DETAIL = .42
t0 = time.time(); result = {}
for f in ("a_rolling", "b_engine", "c_controls", "d_paint"):
    s = open(os.path.join(HERE, f + ".py"), encoding="utf8").read(); s = re.sub(r"(?m)^bpy\.ops\.wm\.save_as_mainfile.*$", "", s); exec(compile(s, f, "exec"), {"__name__": f, "result": result})
obs = [o for o in kit.coll().objects if o.type == "MESH"]
PARTS = ["Body", "Steer", "FrontWheel", "RearWheel", "Stand", "TailLamp", "Glass", "SteerGlass"]
def part(o):
    n = o.name; m = o.data.materials[0].name; steer = n.startswith("F_")
    if m in ("glass", "clear"): return "SteerGlass" if steer else "Glass"
    if m == "red": return "TailLamp"
    return "FrontWheel" if n.startswith("FW_") else "RearWheel" if n.startswith("RW_") else "Steer" if steer else "Stand" if n.startswith("stand") else "Body"
bpy.context.view_layer.update(); dg = bpy.context.evaluated_depsgraph_get(); heavy = []
for o in obs:
    if max(o.dimensions) < .035: o.modifiers.clear(); dg = bpy.context.evaluated_depsgraph_get()
    me = bpy.data.meshes.new_from_object(o.evaluated_get(dg), preserve_all_data_layers=True, depsgraph=dg); o.modifiers.clear(); o.data = me
    k = PARTS.index(part(o)); a = me.attributes.new("part", "INT", "FACE"); a.data.foreach_set("value", [k] * len(me.polygons)); me.calc_loop_triangles(); heavy.append((len(me.loop_triangles), o.name))
print("TRIS", sum(h[0] for h in heavy), "HEAVY", sorted(heavy)[::-1][:14]); print("LAMP", [(o.name, [round(x, 3) for x in sum((V(c) for c in o.bound_box), V()) / 8]) for o in obs if re.search("lamp|glass|bulb|lens", o.name + o.data.materials[0].name)])
if "count" in sys.argv: sys.exit()
bpy.ops.object.select_all(action="DESELECT")
for o in obs: o.select_set(True)
bpy.context.view_layer.objects.active = obs[0]; bpy.ops.object.join(); big = bpy.context.object
bpy.ops.object.mode_set(mode="EDIT"); bpy.ops.mesh.select_all(action="SELECT"); bpy.ops.uv.smart_project(angle_limit=math.radians(60), island_margin=0, area_weight=0, scale_to_bounds=False)
bpy.ops.uv.average_islands_scale(); bpy.ops.uv.pack_islands(margin=1.5 / SIZE, rotate=True, shape_method="AABB"); bpy.ops.object.mode_set(mode="OBJECT"); print("UV", round(time.time() - t0))
sc = bpy.context.scene; sc.render.engine = "CYCLES"; sc.cycles.samples = 6; sc.cycles.use_denoising = False
pr = bpy.context.preferences.addons["cycles"].preferences; pr.compute_device_type = "OPTIX"; pr.get_devices()
for d in pr.devices: d.use = d.type == "OPTIX"
sc.cycles.device = "GPU"; sc.render.bake.margin = 6
def bake(kind, path):
    img = bpy.data.images.new(kind, SIZE, SIZE, float_buffer=False); img.colorspace_settings.name = "sRGB" if kind == "color" else "Non-Color"
    for m in {s.material for s in big.material_slots}:
        T = m.node_tree; N, L = T.nodes, T.links; P = next(n for n in N if n.type == "BSDF_PRINCIPLED"); out = next(n for n in N if n.type == "OUTPUT_MATERIAL")
        def src(k): i = P.inputs[k]; return (i.links[0].from_socket if i.links else None), i.default_value
        E = N.new("ShaderNodeEmission")
        if kind == "color":
            s, v = src("Base Color"); L.new(s, E.inputs[0]) if s else setattr(E.inputs[0], "default_value", v)
        else:
            C = N.new("ShaderNodeCombineColor"); A = N.new("ShaderNodeAmbientOcclusion"); A.inputs["Distance"].default_value = .16; A.samples = 10; L.new(A.outputs["AO"], C.inputs[0])
            for k, i in (("Roughness", 1), ("Metallic", 2)):
                s, v = src(k); L.new(s, C.inputs[i]) if s else setattr(C.inputs[i], "default_value", v)
            L.new(C.outputs[0], E.inputs[0])
        L.new(E.outputs[0], out.inputs[0]); t = N.new("ShaderNodeTexImage"); t.image = img; N.active = t
    bpy.ops.object.bake(type="EMIT", use_clear=True, margin=6); img.filepath_raw = path; img.file_format = "JPEG"; sc.render.image_settings.quality = 92; img.save(quality=92); print(kind, round(time.time() - t0))
bake("color", os.path.join(OUT, "motorcycle_color.jpg")); bake("orm", os.path.join(OUT, "motorcycle_orm.jpg"))
import bmesh
FW, RW = kit.FA, kit.RA; pivot = {"FrontWheel": FW, "RearWheel": RW, "Steer": V((0, .43, .80)), "SteerGlass": V((0, .43, .80)), "Stand": None}
# the steering turns about its own leaning line, through the point nearest the headstock
AX = kit.FORK0 - kit.FWD * 0.0; done = []
for k, name in enumerate(PARTS):
    bm = bmesh.new(); bm.from_mesh(big.data); lay = bm.faces.layers.int["part"]; bmesh.ops.delete(bm, geom=[f for f in bm.faces if f[lay] != k], context="FACES")
    if not bm.faces: continue
    me = bpy.data.meshes.new(name); bm.to_mesh(me); bm.free(); me.materials.clear(); me.materials.append(bpy.data.materials.new(name)); me.polygons.foreach_set("material_index", [0] * len(me.polygons)); me.attributes.remove(me.attributes["part"])
    co = [v.co for v in me.vertices]; p = pivot.get(name) or V()
    if name == "Stand": p = max(co, key=lambda c: c.z).copy()
    me.transform(__import__("mathutils").Matrix.Translation(-p)); o = bpy.data.objects.new(name, me); sc.collection.objects.link(o); o.location = p; done.append(o); me.calc_loop_triangles(); print("PART", name, len(me.loop_triangles), [round(x, 3) for x in p])
bpy.ops.object.select_all(action="DESELECT")
for o in done: o.select_set(True)
bpy.context.view_layer.objects.active = done[0]
bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, "motorcycle.glb"), use_selection=True, export_format="GLB", export_materials="PLACEHOLDER", export_animations=False)
print("DONE", round(time.time() - t0))
