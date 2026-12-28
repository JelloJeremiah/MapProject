"""Builds the military walker's shape. Stage 1: plain gray, no paint.
Usage: blender -b --factory-startup -P make_walker.py -- <folder for pictures>
1 unit = 1 metre. It faces +Y in Blender, which becomes -Z in Godot. Every part hangs from the joint that moves it."""
import bpy, bmesh, math, os, sys
from mathutils import Vector as V, Matrix

OUT = sys.argv[sys.argv.index("--") + 1]
HERE = os.path.dirname(os.path.abspath(__file__))
bpy.ops.wm.read_factory_settings(use_empty=True)
scene = bpy.context.scene


def mat(name, c):
    m = bpy.data.materials.new(name); m.diffuse_color = (c, c, c, 1); return m
ARMOR, FRAME, DARK, LIGHT = mat("armor", .78), mat("frame", .3), mat("dark", .06), mat("light", 1)
joints = {}
GROW = {"head": 1.22, "gun": 1.25}  # these parts are drawn small and enlarged around their joint


def joint(name, at, parent=None):
    e = bpy.data.objects.new(name, None); scene.collection.objects.link(e)
    e.empty_display_size = .3; e.location = V(at) - (joints[parent][1] if parent else V())
    if parent: e.parent = joints[parent][0]
    joints[name] = (e, V(at)); return name


def add(name, bm, j, m, bevel=.03, smooth=False):
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    me = bpy.data.meshes.new(name); bm.to_mesh(me); bm.free()
    o = bpy.data.objects.new(name, me); scene.collection.objects.link(o)
    o.parent = joints[j][0]; me.transform(Matrix.Scale(GROW.get(j, 1), 4) @ Matrix.Translation(-joints[j][1])); me.materials.append(m)
    for p in me.polygons: p.use_smooth = smooth and len(p.vertices) == 4
    if bevel:
        b = o.modifiers.new("Bevel", "BEVEL"); b.width = bevel * .55; b.segments = 1; b.limit_method = "ANGLE"; b.harden_normals = True
    return o


def loft(name, prof, secs, j, m=ARMOR, bevel=.03):
    """A side outline (y, z) carried across x. secs: (x, scale[, forward shift])."""
    cy, cz = (sum(p[i] for p in prof) / len(prof) for i in (0, 1))
    bm = bmesh.new(); rings = []
    for s in secs:
        x, k, dy = s[0], s[1], s[2] if len(s) > 2 else 0
        rings.append([bm.verts.new((x, cy + (y - cy) * k + dy, cz + (z - cz) * k)) for y, z in prof])
    n = len(prof)
    for a, b in zip(rings, rings[1:]):
        for i in range(n): bm.faces.new((a[i], a[(i + 1) % n], b[(i + 1) % n], b[i]))
    bm.faces.new(rings[0]); bm.faces.new(rings[-1])
    return add(name, bm, j, m, bevel)


def box(name, x, y, z, j, m=ARMOR, bevel=.02):
    return loft(name, [(y[0], z[0]), (y[1], z[0]), (y[1], z[1]), (y[0], z[1])], [(x[0], 1), (x[1], 1)], j, m, bevel)


def slab(x0, x1, edge=.12, k=.84):
    return [(x0, k), (x0 + edge, 1), (x1 - edge, 1), (x1, k)]


def cyl(name, a, b, r, j, m=FRAME, r2=None, seg=20, bevel=.015):
    a, b = V(a), V(b); bm = bmesh.new()
    bmesh.ops.create_cone(bm, cap_ends=True, segments=seg, radius1=r, radius2=r if r2 is None else r2, depth=(b - a).length)
    bm.transform(Matrix.Translation((a + b) / 2) @ (b - a).to_track_quat("Z", "Y").to_matrix().to_4x4())
    return add(name, bm, j, m, bevel, True)


def tube(name, pts, r, j, m=FRAME, closed=False, bent=False):
    c = bpy.data.curves.new(name, "CURVE"); c.dimensions = "3D"; c.bevel_depth = r; c.bevel_resolution = 2; c.resolution_u = 8
    s = c.splines.new("BEZIER"); s.bezier_points.add(len(pts) - 1); s.use_cyclic_u = closed
    for b, p in zip(s.bezier_points, pts):
        b.co = V(p) - joints[j][1]; b.handle_left_type = b.handle_right_type = "VECTOR" if bent else "AUTO"
    c.materials.append(m); o = bpy.data.objects.new(name, c); scene.collection.objects.link(o); o.parent = joints[j][0]
    return o


def along(p0, p1, ts):
    """Outline points given along a limb and out from it."""
    d = (V((p1[0], p1[1])) - V((p0[0], p0[1]))).normalized(); n = V((-d.y, d.x))
    return [tuple(V(p0) + d * t + n * s) for t, s in ts]


HIP, KNEE, ANKLE = (-.1, 3.85), (1.3, 3.15), (-.35, .9)
joint("root", (0, 0, 0)); joint("body", (0, -.1, 4.0), "root"); joint("head", (0, 1.2, 4.6), "body")
joint("gun", (1.3, .1, 5.15), "body")

# --- hull: hunched, heavy at the back
hull = [(-1.45, 4.25), (-1.75, 4.8), (-1.45, 5.5), (-.35, 5.9), (.75, 5.6), (1.45, 5.0), (1.3, 4.5), (.4, 4.15), (-.9, 4.1)]
loft("hull", hull, [(-1.08, .76), (-.78, 1), (.78, 1), (1.08, .76)], "body", bevel=.05)
loft("hull_spine", [(-1.5, 5.45), (-.4, 5.86), (.6, 5.6), (.5, 5.78), (-.4, 6.06), (-1.35, 5.72)], slab(-.42, .42, .1), "body")
cyl("hatch", (-.0, -.35, 6.0), (0, -.35, 6.13), .3, "body", ARMOR)
for s in (-1, 1):
    loft(f"hull_cheek{s}", [(.2, 4.4), (.35, 5.35), (.95, 5.2), (1.55, 4.75), (1.35, 4.35)], [(s * .9, 1), (s * 1.12, .9)], "body")
for s in (-1, 1):
    loft(f"hull_side{s}", [(-1.45, 4.55), (-1.3, 5.3), (-.35, 5.62), (.35, 5.4), (.1, 4.5), (-.8, 4.38)], [(s * .9, 1), (s * 1.17, .93)], "body")
    loft(f"hull_skirt{s}", [(-1.1, 4.5), (.5, 4.5), (.75, 4.2), (.3, 3.85), (-.9, 3.85)], [(s * .85, 1), (s * 1.02, .95)], "body")
box("belly", (-.62, .62), (-.85, .65), (3.55, 4.25), "body", FRAME, .05)
cyl("hip_axle", (-1.6, HIP[0], HIP[1]), (1.6, HIP[0], HIP[1]), .27, "body")
# engine, exhausts, spare fuel
box("engine", (-.7, .7), (-2.0, -1.45), (4.3, 5.2), "body", FRAME, .05)
for i in range(6): box(f"fin{i}", (-.6, .6), (-2.07, -1.98), (4.4 + i * .13, 4.46 + i * .13), "body", DARK, .008)
for x in (-.45, .45):
    cyl(f"exhaust{x}", (x, -1.6, 5.1), (x, -2.0, 6.15), .12, "body"); cyl(f"exhaust_tip{x}", (x, -1.93, 5.95), (x, -2.07, 6.33), .16, "body", ARMOR)
cyl("fuel_drum", (-.75, -1.75, 4.05), (.75, -1.75, 4.05), .27, "body", ARMOR)
for x in (-.4, .4): cyl(f"drum_strap{x}", (x - .04, -1.75, 4.05), (x + .04, -1.75, 4.05), .295, "body")

# --- head: small cockpit slung low, with a slit to see through
box("neck", (-.38, .38), (.9, 1.6), (4.25, 4.95), "head", FRAME, .05)
loft("cockpit", [(1.3, 5.05), (1.95, 4.98), (2.55, 4.5), (2.6, 4.2), (2.35, 3.95), (1.45, 4.0), (1.2, 4.4)], [(-.6, .74), (-.4, 1), (.4, 1), (.6, .74)], "head", bevel=.04)
loft("visor", [(2.18, 4.86), (2.5, 4.6), (2.45, 4.52), (2.1, 4.75)], [(-.43, 1, .03), (.43, 1, .03)], "head", DARK, .005)
loft("brow", [(1.55, 5.03), (2.1, 5.02), (2.42, 4.83), (2.36, 4.77), (2.0, 4.9), (1.5, 4.92)], slab(-.52, .52, .08), "head")
loft("jaw", [(1.6, 4.02), (2.38, 4.0), (2.72, 4.28), (2.78, 4.1), (2.4, 3.78), (1.75, 3.8)], slab(-.36, .36, .1), "head")
cyl("lamp", (-.76, 1.75, 4.35), (-.76, 2.2, 4.35), .16, "head", FRAME, .24); cyl("lamp_glass", (-.76, 2.2, 4.35), (-.76, 2.225, 4.35), .2, "head", LIGHT)
box("lamp_arm", (-.75, -.45), (1.85, 2.0), (4.3, 4.4), "head", FRAME)

# --- right shoulder: one long field gun
cyl("gun_drum", (.95, .1, 5.15), (1.5, .1, 5.15), .45, "body")
loft("gun_body", [(-1.0, 4.95), (-1.0, 5.4), (-.6, 5.6), (.7, 5.55), (1.15, 5.35), (1.15, 4.95), (.7, 4.8), (-.6, 4.8)], slab(1.42, 2.02, .1), "gun")
cyl("gun_sleeve", (1.72, 1.0, 5.15), (1.72, 2.1, 5.15), .2, "gun"); cyl("gun_barrel", (1.72, 2.0, 5.15), (1.72, 4.1, 5.15), .115, "gun", ARMOR, .095)
cyl("gun_recoil", (1.72, 1.0, 5.43), (1.72, 2.3, 5.43), .085, "gun"); box("gun_clamp", (1.6, 1.84), (2.1, 2.28), (5.0, 5.52), "gun")
box("muzzle", (1.54, 1.9), (4.0, 4.5), (5.0, 5.3), "gun", ARMOR, .04)
for y in (4.12, 4.3): box(f"muzzle_slot{y}", (1.53, 1.91), (y, y + .08), (5.07, 5.23), "gun", DARK, 0)
cyl("gun_magazine", (1.45, -.45, 5.75), (2.0, -.45, 5.75), .36, "gun", ARMOR)

# --- left shoulder: the radio set, its loop aerial and whips
box("radio_mount", (-1.25, -.95), (-.6, .4), (4.85, 5.4), "body")
box("radio", (-1.72, -1.2), (-.85, .62), (4.72, 5.62), "body", ARMOR, .035)
box("radio_face", (-1.735, -1.7), (-.75, .52), (4.82, 5.52), "body", FRAME, .01)
cyl("radio_dial", (-1.7, .18, 5.24), (-1.79, .18, 5.24), .2, "body", LIGHT); cyl("radio_dial_hub", (-1.78, .18, 5.24), (-1.84, .18, 5.24), .05, "body", DARK)
for i in range(3): cyl(f"radio_knob{i}", (-1.7, .36 - i * .2, 4.93), (-1.82, .36 - i * .2, 4.93), .06, "body", ARMOR)
for i in range(5): box(f"radio_grille{i}", (-1.76, -1.72), (-.67, -.17), (4.92 + i * .11, 4.97 + i * .11), "body", DARK, 0)
for y in (-.95, .72): tube(f"radio_guard{y}", [(-1.15, y, 4.62), (-1.85, y, 4.66), (-1.87, y, 5.68), (-1.15, y, 5.72)], .035, "body", bent=True)
cyl("loop_mast", (-1.45, .2, 5.6), (-1.45, .2, 6.2), .05, "body"); cyl("loop_base", (-1.45, .2, 5.6), (-1.45, .2, 5.78), .13, "body")
tube("loop", [(-1.45 + .45 * math.cos(a) * .35, .2 + .45 * math.cos(a) * .94, 6.62 + .45 * math.sin(a)) for a in [i * math.pi / 4 for i in range(8)]], .045, "body", ARMOR, True)
cyl("whip_base", (-1.45, -.62, 5.6), (-1.45, -.62, 5.85), .075, "body"); tube("whip", [(-1.45, -.62, 5.8), (-1.48, -.75, 7.1), (-1.52, -1.25, 8.5)], .018, "body")
cyl("whip2_base", (-1.3, -.8, 5.6), (-1.3, -.8, 5.8), .06, "body"); tube("whip2", [(-1.3, -.8, 5.8), (-1.3, -.9, 6.7), (-1.28, -1.15, 7.5)], .015, "body")
for i, z in enumerate((4.5, 4.62)): tube(f"cable{i}", [(-1.3, .4, 4.8), (-1.2, .9, z - .15), (-.8, 1.25, z - .1), (-.4, 1.5, z)], .035, "body", DARK)

# --- legs, the same on both sides
for side, s in (("L", -1), ("R", 1)):
    X = 1.55 * s
    h, k, a = joint(f"hip_{side}", (X, *HIP), "body"), joint(f"knee_{side}", (X, *KNEE), f"hip_{side}"), joint(f"ankle_{side}", (X, *ANKLE), f"knee_{side}")
    def w(x0, x1, e=.1, k=.82): return slab(X + x0, X + x1, e, k)
    n = lambda t: f"{t}_{side}"
    loft(n("thigh"), along(HIP, KNEE, [(-.45, -.1), (-.3, .36), (.2, .55), (1.2, .46), (1.42, .1), (1.15, -.32), (.1, -.45)]), w(-.36, .36), h, bevel=.04)
    cyl(n("hip_cap"), (X - .3, *HIP), (X + .3, *HIP), .25, h)
    cyl(n("knee_axle"), (X - .52, *KNEE), (X + .52, *KNEE), .27, k)
    cyl(n("shin_bone"), (X, *KNEE), (X, *ANKLE), .2, k)
    loft(n("shin"), along(KNEE, ANKLE, [(.1, .3), (.5, .58), (1.9, .86), (2.5, .6), (2.45, -.32), (2.0, -.6), (.8, -.5), (.3, -.25)]), w(-.56, .56, .16, .8), k, bevel=.045)
    loft(n("knee_plate"), along(KNEE, ANKLE, [(-.46, -.02), (-.4, .36), (.25, .72), (1.05, .88), (1.1, .6), (.4, .2)]), w(-.38, .38, .1, .8), k)
    out = s * .56
    loft(n("shin_side"), along(KNEE, ANKLE, [(.55, .3), (1.85, .62), (2.25, .3), (1.9, -.38), (.8, -.3)]), [(X + out * .85, 1), (X + out * 1.17, .92)], k)
    loft(n("shin_guard"), along(KNEE, ANKLE, [(1.3, .7), (1.35, .9), (2.0, 1.02), (2.62, .78), (2.55, .55)]), w(-.4, .4, .12, .8), k)
    loft(n("thigh_plate"), along(HIP, KNEE, [(-.15, .2), (.15, .42), (1.0, .34), (1.05, -.1), (.1, -.25)]), [(X + s * .3, 1), (X + s * .45, .88)], h)
    for d in (-.17, .17):
        p, q = along(KNEE, ANKLE, [(.5, -.85), (2.75, -.5)])
        cyl(n(f"calf_piston{d}"), (X + d, *p), (X + d, *q), .07, k); cyl(n(f"calf_sleeve{d}"), (X + d, *p), (X + d, *((V(p) + V(q)) / 2)), .11, k)
    cyl(n("ankle_axle"), (X - .36, *ANKLE), (X + .36, *ANKLE), .21, a)
    loft(n("foot"), [(-.68, .0), (-.72, .4), (-.42, .82), (.0, .86), (.5, .5), (.58, .0)], w(-.48, .48), a, bevel=.04)
    for i, d in enumerate((-.34, .34)):
        loft(n(f"toe{i}"), [(.42, 0), (.4, .5), (.8, .46), (1.4, .16), (1.45, 0)], [(X + d - .23, .84), (X + d - .15, 1), (X + d + .15, 1), (X + d + .23, .84)], a)
    loft(n("heel"), [(-.55, 0), (-.6, .42), (-.95, .3), (-1.2, 0)], w(-.2, .2, .06), a)
    joints[h][0].rotation_euler.y = -s * math.radians(7); joints[a][0].rotation_euler.y = s * math.radians(7)

# stand it on the ground, whatever the splay did
bpy.context.view_layer.update(); dg = bpy.context.evaluated_depsgraph_get()
low = min((o.matrix_world @ v.co).z for o in scene.objects if o.type == "MESH" for v in o.data.vertices)
joints["root"][0].location.z -= low
bpy.context.view_layer.update(); dg = bpy.context.evaluated_depsgraph_get(); tris = 0
for o in scene.objects:
    if o.type in ("MESH", "CURVE"):
        e = o.evaluated_get(dg); me = e.to_mesh(); me.calc_loop_triangles(); tris += len(me.loop_triangles); e.to_mesh_clear()
print("TRIANGLES", tris, "PARTS", len(scene.objects))
bpy.ops.wm.save_as_mainfile(filepath=os.path.join(HERE, "walker_shape.blend"))

# --- pictures only: a person for scale, the floor and the cameras
joint("extras", (0, 0, 0))
px, py = -2.7, 1.9
cyl("person_legs", (px, py, 0), (px, py, .85), .15, "extras", LIGHT); cyl("person_body", (px, py, .85), (px, py, 1.5), .2, "extras", LIGHT); cyl("person_head", (px, py, 1.54), (px, py, 1.8), .11, "extras", LIGHT)
box("floor", (-40, 40), (-40, 40), (-.05, 0), "extras", mat("floor", .62), 0)
r = scene.render; r.engine = "BLENDER_WORKBENCH"; r.resolution_x, r.resolution_y = 900, 800
sh = scene.display.shading; sh.light = "STUDIO"; sh.color_type = "MATERIAL"; sh.show_shadows = True; sh.shadow_intensity = .35
sh.show_cavity = True; sh.cavity_type = "BOTH"; sh.show_object_outline = True; sh.object_outline_color = (.03, .03, .03)
scene.world = bpy.data.worlds.new("w"); scene.world.color = (.7, .7, .7); scene.view_settings.view_transform = "Standard"
cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam")); scene.collection.objects.link(cam); scene.camera = cam
for name, at, look, lens in [("front34", (-8.5, 11.5, 3.2), (0, .7, 3.7), 42), ("right34", (9.5, 9.5, 2.0), (0, .9, 3.8), 42), ("side", (-17, .6, 3.8), (0, .6, 4.0), 60), ("back34", (9, -11, 6.5), (0, 0, 3.7), 42)]:
    cam.location = at; cam.data.lens = lens; cam.rotation_euler = (V(look) - V(at)).to_track_quat("-Z", "Y").to_euler()
    r.filepath = os.path.join(OUT, name + ".png"); bpy.ops.render.render(write_still=True)
