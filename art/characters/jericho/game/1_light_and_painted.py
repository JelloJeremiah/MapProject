# A light copy of Jericho with everything but his face painted into one picture.
# blender -b --factory-startup -P 1_light_and_painted.py -- <jericho_mature.blend> <work folder>
import bpy, sys, bmesh
src, W = sys.argv[-2:]
bpy.ops.wm.open_mainfile(filepath=src); s = bpy.context.scene
SIZE = 4096; KEEP = 44000
face = ('Face', 'Neck')
high = [o for o in s.objects if o.type == 'MESH' and o.name not in face]
for o in list(s.objects):
    if o.type != 'MESH': bpy.data.objects.remove(o)
def only(*obs):
    bpy.ops.object.select_all(action='DESELECT')
    for o in obs: o.select_set(True)
    bpy.context.view_layer.objects.active = obs[-1]
low = []
for o in high:
    c = o.copy(); c.data = o.data.copy(); c.name = 'low_' + o.name; s.collection.objects.link(c); low.append(c)
    for l in list(c.data.uv_layers): c.data.uv_layers.remove(l)
    for a in [a for a in c.data.color_attributes]: c.data.color_attributes.remove(a)
    c.data.materials.clear(); m = bpy.data.materials.new('part_' + o.name); c.data.materials.append(m)
    for p in c.data.polygons: p.material_index = 0
    if o.name == 'Jericho':
        d = c.modifiers.new('d', 'DECIMATE'); d.ratio = KEEP / len(c.data.polygons); only(c); bpy.ops.object.modifier_apply(modifier='d')
    if o.name == 'HairLocks':
        d = c.modifiers.new('d', 'DECIMATE'); d.ratio = .6; only(c); bpy.ops.object.modifier_apply(modifier='d')
only(*low); bpy.ops.object.join(); L = bpy.context.view_layer.objects.active; L.name = 'Body'
L.data.uv_layers.new(name='UVMap')
bpy.ops.object.mode_set(mode='EDIT'); bpy.ops.mesh.select_all(action='SELECT')
bpy.ops.uv.smart_project(angle_limit=1.25, island_margin=.0008, area_weight=.2); bpy.ops.object.mode_set(mode='OBJECT')
bpy.ops.object.shade_smooth()
# plain colours as light, so nothing but paint is copied
for m in {m for o in high for m in o.data.materials}:
    n = m.node_tree.nodes; k = m.node_tree.links; b = n['Principled BSDF']; e = n.new('ShaderNodeEmission'); c = b.inputs['Base Color']
    e.inputs[0].default_value = c.default_value
    if c.links: k.new(c.links[0].from_socket, e.inputs[0])
    out = next(q for q in n if q.type == 'OUTPUT_MATERIAL' and q.is_active_output); k.new(e.outputs[0], out.inputs['Surface'])
img = bpy.data.images.new('paint', SIZE, SIZE)
s.render.engine = 'CYCLES'; s.cycles.samples = 1; s.cycles.device = 'CPU'; bk = s.render.bake
bk.use_selected_to_active = True; bk.margin = 6; bk.max_ray_distance = .0032; bk.cage_extrusion = .0022
parts = {}
only(L); bpy.ops.object.mode_set(mode='EDIT'); bpy.ops.mesh.separate(type='MATERIAL'); bpy.ops.object.mode_set(mode='OBJECT')
pieces = [o for o in s.objects if o.type == 'MESH' and o not in high and o.name not in face]
for i, p in enumerate(pieces):
    m = p.data.materials[0]; m.use_nodes = True; t = m.node_tree.nodes.new('ShaderNodeTexImage'); t.image = img; m.node_tree.nodes.active = t
    h = bpy.data.objects[m.name[5:]]
    for o in high: o.hide_render = o is not h
    only(h, p); bk.use_clear = i == 0; bpy.ops.object.bake(type='EMIT')
    print('PART', m.name, len(p.data.polygons))
img.filepath_raw = W + '/jericho_paint.png'; img.file_format = 'PNG'; img.save()
for o in high: bpy.data.objects.remove(o)
for p in pieces: p.name = p.data.materials[0].name
bpy.ops.wm.save_as_mainfile(filepath=W + '/light.blend')
