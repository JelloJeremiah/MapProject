# Shared by every Blender step. Lengths are in "figure space": the whole figure is about 1 tall, its middle at 0,
# x is the figure's own left, y points backward, z up.
import bpy, sys, os, json, math, numpy as np
from mathutils import Vector, Matrix
from mathutils.bvhtree import BVHTree
ARGS = sys.argv[sys.argv.index('--') + 1:]
HERE, KIT = ARGS[0], os.path.dirname(os.path.dirname(os.path.abspath(__file__)))      # the character's folder, and the kit's
W = HERE + '/work'
def settings(): return json.load(open(HERE + '/character.json', encoding='utf-8'))
def smooth_step(a, b, x): q = np.clip((np.asarray(x, float) - a) / (b - a), 0, 1); return q * q * (3 - 2 * q)
def points(o): p = np.empty(len(o.data.vertices) * 3); o.data.vertices.foreach_get('co', p); return p.reshape(-1, 3)
def edges(o): e = np.empty(len(o.data.edges) * 2, np.int32); o.data.edges.foreach_get('vertices', e); return e.reshape(-1, 2)
def pieces(E, mask):      # a number for each connected patch of the marked points
    lab = np.arange(len(mask)); e = E[mask[E].all(1)]
    while True:
        l = lab.copy(); np.minimum.at(l, e[:, 0], lab[e[:, 1]]); np.minimum.at(l, e[:, 1], lab[e[:, 0]]); l = l[l]
        if (l == lab).all(): return lab
        lab = l
def pixels(im): w, h = im.size; px = np.empty(w * h * 4, np.float32); im.pixels.foreach_get(px); return px.reshape(h, w, 4)
def colour_image(o):
    n = o.data.materials[0].node_tree.nodes['Principled BSDF'].inputs['Base Color'].links[0].from_node
    while n.type != 'TEX_IMAGE': n = [l.from_node for i in n.inputs for l in i.links][0]
    return n.image
def point_colours(o, px):      # what is painted at each point
    me = o.data; n = len(me.loops); uv = np.empty(n * 2, np.float32); me.uv_layers[0].data.foreach_get('uv', uv); uv = uv.reshape(-1, 2); vi = np.empty(n, np.int32); me.loops.foreach_get('vertex_index', vi)
    h, w = px.shape[:2]; c = np.zeros((len(me.vertices), 3)); k = np.zeros(len(me.vertices)); np.add.at(c, vi, px[(uv[:, 1] * h).astype(int) % h, (uv[:, 0] * w).astype(int) % w, :3]); np.add.at(k, vi, 1); return c / np.maximum(k, 1)[:, None]
def shade(c):      # colour without most of its light and dark, for telling hair from skin
    c = np.asarray(c, float); s = c.sum(-1, keepdims=True) + .06; return np.concatenate([c / s, c.mean(-1, keepdims=True) * .35], -1)
def camera_shot(name, at, angle, size, res=(900, 900), only=None):      # flat picture of the paint, straight on
    s = bpy.context.scene; cam = s.camera
    if not cam: cam = bpy.data.objects.new('cam', bpy.data.cameras.new('cam')); s.collection.objects.link(cam); s.camera = cam; cam.data.type = 'ORTHO'
    s.render.engine = 'BLENDER_WORKBENCH'; d = s.display.shading; d.light = 'FLAT' if only != 'shape' else 'STUDIO'; d.color_type = 'TEXTURE' if only != 'weights' else 'VERTEX'; d.background_type = 'VIEWPORT'; d.background_color = (.42, .46, .5); s.view_settings.view_transform = 'Standard'
    a = math.radians(angle); v = Vector((math.sin(a), -math.cos(a), 0)); cam.location = Vector(at) + v * 4; cam.rotation_euler = v.to_track_quat('Z', 'Y').to_euler(); cam.data.ortho_scale = size
    s.render.resolution_x, s.render.resolution_y = res; s.render.filepath = f'{W}/{name}.png'; bpy.ops.render.render(write_still=True)
