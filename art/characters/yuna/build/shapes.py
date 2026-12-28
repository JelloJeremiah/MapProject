"""Tools for building Yuna from separate pieces. Metres; x is her left, y points backward, z up, soles at 0.
Every piece is a mesh with: a bone or weights it follows, a kind of surface, and a colour. Bevelled edges are tagged, so paint can brighten them."""
import bpy, bmesh, math, os, sys, json
import numpy as np
from mathutils import Vector as V, Matrix as M
from mathutils.bvhtree import BVHTree
HERE = os.path.dirname(os.path.dirname(os.path.abspath(__file__))).replace('\\', '/'); W = HERE + '/work'; GAME = os.path.dirname(os.path.dirname(os.path.dirname(HERE)))
Y = lambda s: -s - .03      # the drawing's side view, across (its front is positive), to y
JOINTS = dict(pelvis=(0, -.005, .930), spine_01=(0, .000, 1.020), spine_02=(0, .006, 1.120), spine_03=(0, .014, 1.220), neck_01=(0, .022, 1.372), Head=(0, .004, 1.428),
    clavicle=(.020, .010, 1.345), upperarm=(.130, .028, 1.330), lowerarm=(.250, .034, 1.160), hand=(.375, .018, 1.002), thigh=(.085, -.012, .885), calf=(.0925, .010, .515), foot=(.100, .025, .115), ball=(.103, -.058, .027))
def J(n, side='l'):
    x, y, z = JOINTS[n]; return np.array((x if side == 'l' else -x, y, z))
lerp = lambda a, b, t: a + (b - a) * t
def step(a, b, x): q = np.clip((np.asarray(x, float) - a) / (b - a), 0, 1); return q * q * (3 - 2 * q)
unit = lambda a: a / np.maximum(np.linalg.norm(a, axis=-1, keepdims=True), 1e-9)
def hexa(h): return tuple(int(h[i:i + 2], 16) / 255 for i in (0, 2, 4))
def points(o): p = np.empty(len(o.data.vertices) * 3); o.data.vertices.foreach_get('co', p); return p.reshape(-1, 3)
def edges(o): e = np.empty(len(o.data.edges) * 2, np.int32); o.data.edges.foreach_get('vertices', e); return e.reshape(-1, 2)
def curve(pts, n):      # a smooth line through a few points
    q = np.asarray(pts, float); q = np.vstack([2 * q[0] - q[1], q, 2 * q[-1] - q[-2]]); t = np.linspace(0, len(pts) - 1 - 1e-6, n); i = t.astype(int); f = (t - i)[:, None]; a, b, c, d = q[i], q[i + 1], q[i + 2], q[i + 3]
    return .5 * (2 * b + (c - a) * f + (2 * a - 5 * b + 4 * c - d) * f ** 2 + (3 * b - a - 3 * c + d) * f ** 3)
PARTS = []
def raw(name, verts, faces):
    me = bpy.data.meshes.new(name); me.from_pydata([tuple(map(float, v)) for v in verts], [], [tuple(f) for f in faces]); o = bpy.data.objects.new(name, me); bpy.context.scene.collection.objects.link(o)
    b = bmesh.new(); b.from_mesh(me); bmesh.ops.recalc_face_normals(b, faces=b.faces); b.to_mesh(me); b.free(); return o
def loft(rings, name='loft', caps=True):      # a solid through rings with equal numbers of points
    n = len(rings[0]); v = [p for r in rings for p in r]; f = [(i * n + k, i * n + (k + 1) % n, (i + 1) * n + (k + 1) % n, (i + 1) * n + k) for i in range(len(rings) - 1) for k in range(n)]
    if caps: f += [tuple(range(n)), tuple(range(len(v) - n, len(v)))]
    return raw(name, v, f)
def box8(z, xi, xo, yf, yb, ci=.012, co=.012, bi=None, bo=None, dy=None):      # one eight-cornered slice of a plate: inner and outer x, front and back y, how much each corner is cut away
    bi, bo = ci if bi is None else bi, co if bo is None else bo; k = dy or 1.
    return [(xi + ci, yf, z), (xo - co, yf, z), (xo, yf + co * k, z), (xo, yb - bo * k, z), (xo - bo, yb, z), (xi + bi, yb, z), (xi, yb - bi * k, z), (xi, yf + ci * k, z)]
def slab(poly, axis, a, b, name='slab', inset=0., shift=(0, 0)):      # a flat outline given thickness. axis x: outline is (y, z); y: (x, z); z: (x, y)
    p = np.array(poly, float); c = p.mean(0); put = {'x': lambda q, t: (t, q[0], q[1]), 'y': lambda q, t: (q[0], t, q[1]), 'z': lambda q, t: (q[0], q[1], t)}[axis]
    top = c + (p - c) * (1 - inset) + shift; return loft([[put(q, a) for q in p], [put(q, b) for q in top]], name)
def turned(profile, a, b, n=20, name='turned'):      # a round thing from a to b: [(how far along, radius), ...]
    a, b = V(a), V(b); z = (b - a).normalized(); x = z.orthogonal().normalized(); y = z.cross(x)
    return loft([[a + (b - a) * t + (x * math.cos(k * 2 * math.pi / n) + y * math.sin(k * 2 * math.pi / n)) * r for k in range(n)] for t, r in profile], name)
def use(o, name, **k):
    m = o.modifiers.new(name, name); [setattr(m, a, b) for a, b in k.items()]; bpy.context.view_layer.objects.active = o; bpy.ops.object.modifier_apply(modifier=m.name); return o
def cut(o, *others, how='DIFFERENCE'):
    for q in others: use(o, 'BOOLEAN', operation=how, object=q, solver='EXACT'); bpy.data.objects.remove(q)
    return o
def wedge(p, n, size=1.):      # a block to cut with: everything on the far side of a plane
    n = V(n).normalized(); x = n.orthogonal().normalized(); y = n.cross(x); p = V(p); c = [p + x * a * size + y * b * size for a, b in ((-1, -1), (1, -1), (1, 1), (-1, 1))]; return loft([c, [q + n * size for q in c]])
def bevel(o, width=.0022, seg=2, angle=28):
    o.data.materials.clear(); o.data.materials.append(bpy.data.materials.get('flat') or bpy.data.materials.new('flat')); o.data.materials.append(bpy.data.materials.get('edge') or bpy.data.materials.new('edge'))
    b = bmesh.new(); b.from_mesh(o.data); bmesh.ops.remove_doubles(b, verts=b.verts, dist=2e-4); bmesh.ops.dissolve_limit(b, angle_limit=math.radians(1.2), verts=b.verts, edges=b.edges); b.to_mesh(o.data); b.free()
    if width: use(o, 'BEVEL', width=width, segments=seg, limit_method='ANGLE', angle_limit=math.radians(angle), material=1, use_clamp_overlap=True, miter_outer='MITER_ARC')
    return o
def done(o, name, bone, colour, kind='metal', width=.0022, seg=2, angle=28, both=True, smooth=True, weights=None):
    """Finishes a piece. bone: what it is fixed to; weights: or a function from points to {bone: share}. both: adds its mirror image."""
    if width is not None: bevel(o, width, seg, angle)
    o.name = name; e = np.array([p.material_index for p in o.data.polygons], np.int32); at = o.data.attributes.new('edge', 'INT', 'FACE'); at.data.foreach_set('value', e)
    for p in o.data.polygons: p.use_smooth = smooth; p.material_index = 0
    if smooth and width is not None:
        b = bmesh.new(); b.from_mesh(o.data)
        for q in b.edges: q.smooth = not (len(q.link_faces) == 2 and q.calc_face_angle(0) > math.radians(50))
        b.to_mesh(o.data); b.free(); use(o, 'WEIGHTED_NORMAL', keep_sharp=True, weight=80)
    o['bone'] = bone or ''; o['colour'] = colour; o['kind'] = kind; o['of'] = name; PARTS.append((o, weights))
    if both:
        q = o.copy(); q.data = o.data.copy(); q.name = name.replace('_l', '_r') if '_l' in name else name + '_r'; bpy.context.scene.collection.objects.link(q); n = [tuple(c.vector) for c in q.data.corner_normals]
        q.data.transform(M.Scale(-1, 4, (1, 0, 0))); q.data.flip_normals(); q['bone'] = (bone or '').replace('_l', '_r'); q['of'] = name
        if smooth and width is not None: use(q, 'WEIGHTED_NORMAL', keep_sharp=True, weight=80)
        PARTS.append((q, None if weights is None else lambda p, w=weights: {k[:-2] + {'_l': '_r', '_r': '_l'}.get(k[-2:], k[-2:]): v for k, v in w(p * (-1, 1, 1)).items()}))
    return o
def shot(path, angle, size=1.75, at=(0, 0, .84), res=(700, 1000), tilt=0, flat=False):
    s = bpy.context.scene; cam = s.camera
    if not cam: cam = bpy.data.objects.new('cam', bpy.data.cameras.new('cam')); s.collection.objects.link(cam); s.camera = cam; cam.data.type = 'ORTHO'
    s.render.engine = 'BLENDER_WORKBENCH'; d = s.display.shading; d.light = 'FLAT' if flat else 'STUDIO'; d.color_type = 'TEXTURE' if flat else 'OBJECT'; d.show_cavity = not flat; d.show_object_outline = True; s.view_settings.view_transform = 'Standard'; d.background_type = 'VIEWPORT'; d.background_color = (.8, .82, .82)
    a, t = math.radians(angle), math.radians(tilt); v = V((math.sin(a) * math.cos(t), -math.cos(a) * math.cos(t), math.sin(t))); cam.location = V(at) + v * 5; cam.rotation_euler = v.to_track_quat('Z', 'Y').to_euler(); cam.data.ortho_scale = size
    s.render.resolution_x, s.render.resolution_y = res; s.render.filepath = path; bpy.ops.render.render(write_still=True)
