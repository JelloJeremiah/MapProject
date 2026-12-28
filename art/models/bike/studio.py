"""Pictures of bike.blend: blender -b bike.blend -P studio.py -- <folder> <width> <samples> <views...>"""
import bpy, sys, math
from mathutils import Vector as V
out, W, SAM, *names = sys.argv[sys.argv.index("--") + 1:]; W, SAM = int(W), int(SAM); S = bpy.context.scene
S.render.engine = "CYCLES"; pr = bpy.context.preferences.addons["cycles"].preferences
for kind in ("OPTIX", "CUDA"):
    try: pr.compute_device_type = kind; pr.get_devices(); break
    except TypeError: pass
for d in pr.devices: d.use = d.type != "CPU"
S.cycles.device = "GPU"; S.cycles.samples = SAM; S.cycles.use_denoising = True; S.render.resolution_x, S.render.resolution_y = W, int(W * .69); S.view_settings.view_transform = "AgX"; S.view_settings.look = "AgX - Medium High Contrast"; S.view_settings.exposure = .35
S.world = w = bpy.data.worlds.new("Studio"); w.use_nodes = True; w.node_tree.nodes["Background"].inputs[0].default_value = (.20, .22, .25, 1); w.node_tree.nodes["Background"].inputs[1].default_value = .55
def area(at, size, power, color, look=(0, 0, .5)):
    l = bpy.data.lights.new("a", "AREA"); l.shape = "RECTANGLE"; l.size, l.size_y = size; l.energy = power; l.color = color; o = bpy.data.objects.new("a", l); S.collection.objects.link(o); o.location = at; o.rotation_euler = (V(look) - V(at)).to_track_quat("-Z", "Y").to_euler()
area((2.6, 1.8, 3.0), (1.6, 1.6), 150, (1, .90, .76)); area((-3, 1.2, 2.0), (1.4, 2.6), 75, (.74, .86, 1)); area((0, -3.4, 2.4), (3, .8), 90, (1, .86, .7)); area((0, .2, 3.6), (.7, 3.2), 60, (1, .97, .92))
me = bpy.data.meshes.new("floor"); prof = [(-9, 0), (9, 0)]; ring = [(0.0001, 0), (5, 0)] + [(5 + 2.5 * math.sin(a), 2.5 - 2.5 * math.cos(a)) for a in [i * math.pi / 24 for i in range(1, 13)]] + [(7.5, 9)]; K = 96; me.from_pydata([(r * math.cos(j * math.tau / K), r * math.sin(j * math.tau / K), z) for r, z in ring for j in range(K)], [], [(i * K + j, i * K + (j + 1) % K, (i + 1) * K + (j + 1) % K, (i + 1) * K + j) for i in range(len(ring) - 1) for j in range(K)]); me.shade_smooth(); f = bpy.data.objects.new("floor", me); S.collection.objects.link(f)
m = bpy.data.materials.new("floor"); m.use_nodes = True; b = m.node_tree.nodes["Principled BSDF"]; b.inputs["Roughness"].default_value = .85; t = m.node_tree.nodes.new("ShaderNodeTexNoise"); t.inputs["Scale"].default_value = 40; t.inputs["Detail"].default_value = 8; r = m.node_tree.nodes.new("ShaderNodeValToRGB"); r.color_ramp.elements[0].color = (.10, .088, .075, 1); r.color_ramp.elements[1].color = (.19, .168, .14, 1); m.node_tree.links.new(t.outputs[0], r.inputs[0]); m.node_tree.links.new(r.outputs[0], b.inputs["Base Color"]); me.materials.append(m)
VIEWS = dict(front=((2.75, 2.75, 1.15), (0, .0, .53), 58), side=((5.2, .0, .75), (0, .0, .545), 76), left=((-2.8, 2.35, 1.2), (-.02, 0, .55), 58), back=((-2.3, -2.9, 1.25), (0, -.03, .52), 60), engine=((1.25, .85, .75), (0, .0, .46), 50), tank=((.35, -.55, 1.6), (0, .36, .93), 45), lamp=((.75, 1.55, 1.0), (0, .5, .86), 60), bag=((-1.4, -.95, .95), (-.05, -.35, .55), 45), wheel=((1.15, 1.75, .6), (0, .68, .42), 50))
cam = bpy.data.objects.new("c", bpy.data.cameras.new("c")); S.collection.objects.link(cam); S.camera = cam; cam.data.clip_start = .01
for n in names:
    at, look, lens = VIEWS[n]; cam.location = at; cam.data.lens = lens; cam.rotation_euler = (V(look) - V(at)).to_track_quat("-Z", "Y").to_euler(); S.render.filepath = f"{out}/{n}.png"; bpy.ops.render.render(write_still=True)
