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
GROW = {"gun": 1.45, "radio": 1.25, "engine": 1.45, "lamp": 1.3}  # these are drawn small, then enlarged around their joint


def joint(name, at, parent=None, drawn=None):
    """drawn: where the parts were drawn, if they should be moved to the joint."""
    e = bpy.data.objects.new(name, None); scene.collection.objects.link(e)
    e.empty_display_size = .3; e.location = V(at) - (joints[parent][2] if parent else V())
    if parent: e.parent = joints[parent][0]
    joints[name] = (e, V(drawn or at), V(at)); return name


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
    c = bpy.data.curves.new(name, "CURVE"); c.dimensions = "3D"; c.bevel_depth = r * GROW.get(j, 1); c.bevel_resolution = 2; c.resolution_u = 8
    s = c.splines.new("BEZIER"); s.bezier_points.add(len(pts) - 1); s.use_cyclic_u = closed
    for b, p in zip(s.bezier_points, pts):
        b.co = (V(p) - joints[j][1]) * GROW.get(j, 1); b.handle_left_type = b.handle_right_type = "VECTOR" if bent else "AUTO"
    c.materials.append(m); o = bpy.data.objects.new(name, c); scene.collection.objects.link(o); o.parent = joints[j][0]
    return o


def along(p0, p1, ts):
    """Outline points given along a limb and out from it."""
    d = (V((p1[0], p1[1])) - V((p0[0], p0[1]))).normalized(); n = V((-d.y, d.x))
    return [tuple(V(p0) + d * t + n * s) for t, s in ts]


def ring(st):
    """One slice through a hull: (y, half width at top, middle, bottom, height of top, middle, bottom)."""
    y, wt, wm, wb, zt, zm, zb = st
    return [V(p) for p in ((wt, y, zt), (wm, y, zm), (wb, y, zb), (-wb, y, zb), (-wm, y, zm), (-wt, y, zt))]


def form(name, sts, j, m=ARMOR, bevel=.05):
    bm = bmesh.new(); rs = [[bm.verts.new(p) for p in ring(s)] for s in sts]
    for a, b in zip(rs, rs[1:]):
        for i in range(6): bm.faces.new((a[i], a[(i + 1) % 6], b[(i + 1) % 6], b[i]))
    bm.faces.new(rs[0]); bm.faces.new(rs[-1])
    return add(name, bm, j, m, bevel)


def panel(name, sts, j, side, lower, y0, y1, u0, u1, t=.07, m=ARMOR, lean=0):
    """An armor plate lying on a hull's upper or lower side. u runs from its top edge (0) to its bottom edge (1)."""
    def at(y, u):
        for a, b in zip(sts, sts[1:]):
            if a[0] <= y <= b[0]:
                k = (y - a[0]) / (b[0] - a[0]); s = [p + (q - p) * k for p, q in zip(a, b)]; break
        r = ring(s); p = r[lower].lerp(r[lower + 1], u); return V((p.x * side, p.y, p.z))
    cuts = [y0] + [s[0] for s in sts if y0 + .1 < s[0] < y1 - .1] + [y1]
    mid = (y0 + y1) / 2; n = (at(mid + .1, .5) - at(mid - .1, .5)).cross(at(mid, 1) - at(mid, 0)).normalized()
    if n.x * side < 0: n = -n
    bm = bmesh.new(); rs = []
    for i, y in enumerate(cuts):
        shift = lean * (1 if i == 0 else -1 if i == len(cuts) - 1 else 0)
        a, b = at(y, u0), at(min(max(y + shift, sts[0][0]), sts[-1][0]), u1)
        rs.append([bm.verts.new(p) for p in (a - n * .1, b - n * .1, b + n * t, a + n * t)])
    for a, b in zip(rs, rs[1:]):
        for i in range(4): bm.faces.new((a[i], a[(i + 1) % 4], b[(i + 1) % 4], b[i]))
    bm.faces.new(rs[0]); bm.faces.new(rs[-1])
    return add(name, bm, j, m, .03)


# Digitigrade: the knee sits high under the body, the hock far back, and it stands on its toes
HIP, KNEE, HOCK, BALL = (-.55, 4.0), (1.1, 3.45), (-1.25, 1.85), (.15, .42)
joint("root", (0, 0, 0)); joint("body", (0, -.3, 4.4), "root"); joint("jaw", (0, .75, 4.35), "body")
joint("gun", (1.42, .0, 5.95), "body", (1.3, .1, 5.15)); joint("radio", (-1.3, -.15, 6.12), "body", (-1.2, 0, 5.1))
joint("engine", (0, -1.75, 5.0), "body", (0, -1.45, 4.7)); joint("lamp", (-1.2, 1.75, 5.12), "body", (-.62, 1.85, 4.35))

# --- the hull and snout are one great wedge, with no neck
HULL = [(-2.15, .75, 1.15, .8, 5.75, 5.05, 4.5), (-1.45, 1.0, 1.6, 1.15, 6.35, 5.25, 4.15), (-.2, 1.05, 1.75, 1.25, 6.65, 5.4, 4.05),
        (.95, .92, 1.6, 1.25, 6.4, 5.3, 4.4), (2.1, .66, 1.2, 1.08, 5.8, 5.05, 4.62), (3.3, .4, .78, .74, 5.12, 4.78, 4.5), (3.75, .26, .54, .5, 4.82, 4.62, 4.42)]
form("hull", HULL, "body")
for s in (-1, 1):
    panel(f"plate_rear{s}", HULL, "body", s, 0, -1.4, -.1, .1, .85, .09, lean=.15); panel(f"plate_mid{s}", HULL, "body", s, 0, .05, 1.5, .1, .9, .12, lean=-.2)
    panel(f"plate_snout{s}", HULL, "body", s, 0, 1.65, 3.2, .3, .98, .09, lean=-.15); panel(f"plate_low{s}", HULL, "body", s, 1, -.9, .6, .1, .85, .09)
    panel(f"plate_lip{s}", HULL, "body", s, 1, 1.3, 3.6, .1, 1.12, .08)
    # great shoulder guards over the hips
    loft(f"shoulder{s}", [(-1.75, 4.55), (-1.6, 5.35), (-.7, 5.75), (.35, 5.55), (.95, 4.95), (.75, 4.6), (-.3, 4.75), (-1.3, 4.35)], [(s * 1.3, 1), (s * 2.0, 1), (s * 2.18, .82)], "body", bevel=.05)
loft("spine", [(-1.7, 6.1), (-.3, 6.6), (.9, 6.35), (.8, 6.55), (-.3, 6.83), (-1.55, 6.4)], slab(-.5, .5, .12), "body")
loft("brow", [(.95, 6.35), (1.05, 6.52), (2.2, 5.98), (2.62, 5.68), (2.56, 5.56), (2.1, 5.72)], slab(-.74, .74, .12, .9), "body")
loft("visor", [(2.35, 5.6), (2.62, 5.6), (2.86, 5.42), (2.76, 5.3)], [(-.52, 1), (.52, 1)], "body", DARK, .005)
loft("snout_ridge", [(2.75, 5.36), (3.0, 5.38), (3.72, 4.95), (3.66, 4.78)], slab(-.2, .2, .06), "body")
cyl("hatch", (0, -.75, 6.6), (0, -.75, 6.76), .33, "body", ARMOR)
box("belly", (-.95, .95), (-1.4, .7), (3.6, 4.3), "body", FRAME, .06)
cyl("hip_axle", (-1.75, *HIP), (1.75, *HIP), .34, "body")

# --- the jaw: hinged at the cheeks, hanging open, with a dark intake inside
JAW = [(.45, .95, 1.2, .8, 4.35, 3.95, 3.55), (1.4, .9, 1.22, .85, 4.38, 3.9, 3.3), (2.5, .66, .95, .6, 4.22, 3.8, 3.3), (3.4, .38, .62, .36, 4.02, 3.74, 3.45), (3.7, .28, .45, .3, 4.02, 3.8, 3.6)]
form("jaw", JAW, "jaw")
for s in (-1, 1):
    panel(f"jaw_plate{s}", JAW, "jaw", s, 0, 1.2, 3.5, -.12, .95, .09, lean=.1); panel(f"jaw_under{s}", JAW, "jaw", s, 1, .8, 2.7, .12, .85, .08, lean=.15)
    cyl(f"jaw_hinge{s}", (s * 1.0, .75, 4.35), (s * 1.42, .75, 4.35), .36, "body"); cyl(f"jaw_hinge_cap{s}", (s * 1.4, .75, 4.35), (s * 1.48, .75, 4.35), .22, "body", ARMOR)
    cyl(f"jaw_piston{s}", (s * 1.12, 1.15, 4.75), (s * 1.02, 1.75, 4.0), .075, "jaw")
form("mouth", [(.6, .7, .8, .7, 4.8, 4.4, 4.0), (2.4, .55, .62, .55, 4.75, 4.4, 4.0), (3.2, .3, .36, .3, 4.65, 4.3, 3.95)], "body", DARK, .02)
MOUTH = [(1.3, .82, .82, .82, 4.8, 4.4, 4.0), (2.4, .66, .66, .66, 4.75, 4.4, 4.0), (3.3, .4, .4, .4, 4.65, 4.3, 3.9)]
for s in (-1, 1):
    for i, u in enumerate((.12, .5)): panel(f"mouth_bar{s}{i}", MOUTH, "body", s, 1 if i else 0, 1.4, 3.25, u, u + .3, .03, FRAME)
loft("chin", [(2.75, 3.6), (3.45, 4.0), (3.8, 4.1), (3.92, 3.98), (3.88, 3.68), (3.55, 3.34), (2.85, 3.18)], slab(-.42, .42, .12), "jaw")

# --- engine, exhausts, spare fuel
box("engine", (-.7, .7), (-2.0, -1.45), (4.3, 5.2), "engine", FRAME, .05)
for i in range(6): box(f"fin{i}", (-.6, .6), (-2.07, -1.98), (4.4 + i * .13, 4.46 + i * .13), "engine", DARK, .008)
for x in (-.45, .45):
    cyl(f"exhaust{x}", (x, -1.6, 5.1), (x, -2.0, 5.9), .12, "engine"); cyl(f"exhaust_tip{x}", (x, -1.93, 5.7), (x, -2.07, 6.06), .16, "engine", ARMOR)
cyl("fuel_drum", (-.65, -1.8, 4.1), (.65, -1.8, 4.1), .22, "engine", ARMOR)
for x in (-.38, .38): cyl(f"drum_strap{x}", (x - .04, -1.8, 4.1), (x + .04, -1.8, 4.1), .24, "engine")

# --- right shoulder: one long field gun
cyl("gun_drum", (.9, .1, 5.0), (1.5, .1, 5.1), .42, "gun")
loft("gun_body", [(-1.0, 4.95), (-1.0, 5.4), (-.6, 5.6), (.7, 5.55), (1.15, 5.35), (1.15, 4.95), (.7, 4.8), (-.6, 4.8)], slab(1.42, 2.02, .1), "gun")
cyl("gun_sleeve", (1.72, 1.0, 5.15), (1.72, 2.1, 5.15), .2, "gun"); cyl("gun_barrel", (1.72, 2.0, 5.15), (1.72, 4.1, 5.15), .115, "gun", ARMOR, .095)
cyl("gun_recoil", (1.72, 1.0, 5.43), (1.72, 2.3, 5.43), .085, "gun"); box("gun_clamp", (1.6, 1.84), (2.1, 2.28), (5.0, 5.52), "gun")
box("muzzle", (1.54, 1.9), (4.0, 4.5), (5.0, 5.3), "gun", ARMOR, .04)
for y in (4.12, 4.3): box(f"muzzle_slot{y}", (1.53, 1.91), (y, y + .08), (5.07, 5.23), "gun", DARK, 0)
cyl("gun_magazine", (1.45, -.45, 5.75), (2.0, -.45, 5.75), .36, "gun", ARMOR)

# --- left shoulder: the radio set, its loop aerial and whips
box("radio_mount", (-1.25, -.95), (-.6, .4), (4.85, 5.4), "radio")
box("radio", (-1.72, -1.2), (-.85, .62), (4.72, 5.62), "radio", ARMOR, .035)
box("radio_face", (-1.735, -1.7), (-.75, .52), (4.82, 5.52), "radio", FRAME, .01)
cyl("radio_dial", (-1.7, .18, 5.24), (-1.79, .18, 5.24), .2, "radio", LIGHT); cyl("radio_dial_hub", (-1.78, .18, 5.24), (-1.84, .18, 5.24), .05, "radio", DARK)
for i in range(3): cyl(f"radio_knob{i}", (-1.7, .36 - i * .2, 4.93), (-1.82, .36 - i * .2, 4.93), .06, "radio", ARMOR)
for i in range(5): box(f"radio_grille{i}", (-1.76, -1.72), (-.67, -.17), (4.92 + i * .11, 4.97 + i * .11), "radio", DARK, 0)
for y in (-.95, .72): tube(f"radio_guard{y}", [(-1.15, y, 4.62), (-1.85, y, 4.66), (-1.87, y, 5.68), (-1.15, y, 5.72)], .035, "radio", bent=True)
cyl("loop_mast", (-1.45, .2, 5.6), (-1.45, .2, 6.2), .05, "radio"); cyl("loop_base", (-1.45, .2, 5.6), (-1.45, .2, 5.78), .13, "radio")
tube("loop", [(-1.45 + .45 * math.cos(a) * .35, .2 + .45 * math.cos(a) * .94, 6.62 + .45 * math.sin(a)) for a in [i * math.pi / 4 for i in range(8)]], .045, "radio", ARMOR, True)
cyl("whip_base", (-1.45, -.62, 5.6), (-1.45, -.62, 5.85), .075, "radio"); tube("whip", [(-1.45, -.62, 5.8), (-1.48, -.75, 7.1), (-1.52, -1.25, 8.5)], .018, "radio")
cyl("whip2_base", (-1.3, -.8, 5.6), (-1.3, -.8, 5.8), .06, "radio"); tube("whip2", [(-1.3, -.8, 5.8), (-1.3, -.9, 6.7), (-1.28, -1.15, 7.5)], .015, "radio")
for i in range(3): tube(f"cable{i}", [(-1.75, .75 + i * .08, 5.7), (-1.78, 1.25 + i * .06, 5.05 - i * .07), (-1.45, 1.55, 4.95 - i * .1), (-1.0, 1.7, 4.6)], .045, "body", DARK)
cyl("lamp", (-.76, 1.75, 4.35), (-.76, 2.2, 4.35), .16, "lamp", FRAME, .24); cyl("lamp_glass", (-.76, 2.2, 4.35), (-.76, 2.225, 4.35), .2, "lamp", LIGHT)
box("lamp_arm", (-.75, -.4), (1.85, 2.0), (4.28, 4.42), "lamp", FRAME)

# --- legs, the same on both sides
for side, s in (("L", -1), ("R", 1)):
    X = 1.72 * s; n = lambda t: f"{t}_{side}"
    h, k = joint(n("hip"), (X, *HIP), "body"), joint(n("knee"), (X, *KNEE), n("hip"))
    o, f = joint(n("hock"), (X, *HOCK), k), joint(n("foot"), (X, *BALL), n("hock"))
    def w(r, e=.12, c=.82): return slab(X - r, X + r, e, c)
    def outer(a, b, c=.9): return [(X + s * a, 1), (X + s * b, c)]
    loft(n("thigh"), along(HIP, KNEE, [(-.6, -.1), (-.4, .5), (.35, .68), (1.4, .5), (1.75, .1), (1.4, -.42), (.4, -.68), (-.35, -.55)]), w(.42), h, bevel=.05)
    loft(n("thigh_plate"), along(HIP, KNEE, [(-.3, .3), (.35, .5), (1.2, .36), (1.35, 0), (1.1, -.28), (.2, -.42)]), outer(.36, .54), h)
    cyl(n("knee_axle"), (X - .53, *KNEE), (X + .53, *KNEE), .32, k); cyl(n("knee_cap"), (X + s * .5, *KNEE), (X + s * .58, *KNEE), .2, k, ARMOR)
    loft(n("shank"), along(KNEE, HOCK, [(.05, .35), (.45, .62), (1.3, .6), (2.35, .34), (2.7, .15), (2.6, -.25), (2.0, -.46), (.8, -.58), (.2, -.38)]), w(.46, .14), k, bevel=.05)
    loft(n("knee_plate"), along(KNEE, HOCK, [(-.55, -.12), (-.52, .3), (-.05, .7), (.95, .82), (1.05, .55), (.3, .3)]), w(.4), k)
    loft(n("shank_plate"), along(KNEE, HOCK, [(.55, .35), (1.3, .4), (2.05, .2), (2.0, -.15), (1.2, -.34), (.6, -.25)]), outer(.4, .58), k)
    cyl(n("hock_axle"), (X - .5, *HOCK), (X + .5, *HOCK), .3, o); cyl(n("hock_cap"), (X + s * .48, *HOCK), (X + s * .57, *HOCK), .18, o, ARMOR)
    loft(n("cannon"), along(HOCK, BALL, [(-.1, .3), (.35, .5), (1.3, .5), (1.8, .28), (1.8, -.25), (1.2, -.45), (.3, -.5), (-.1, -.35)]), w(.48, .14), o, bevel=.05)
    loft(n("hock_spur"), along(HOCK, BALL, [(-1.0, -.42), (-.45, -.05), (.0, -.3), (.95, -.42), (.8, -.7), (-.1, -.72)]), w(.27, .08), o)
    loft(n("cannon_guard"), along(HOCK, BALL, [(.25, .4), (.35, .62), (1.25, .68), (1.85, .42), (1.75, .2)]), w(.36, .1), o)
    loft(n("cannon_plate"), along(HOCK, BALL, [(.3, .28), (1.25, .32), (1.55, 0), (1.15, -.28), (.35, -.3)]), outer(.42, .6), o)
    for d in (-.2, .2):   # the tendon behind the shank
        p, q = along(KNEE, HOCK, [(.75, -.72), (2.55, -.62)])
        cyl(n(f"tendon{d}"), (X + d, *p), (X + d, *q), .075, k); cyl(n(f"tendon_sleeve{d}"), (X + d, *p), (X + d, *((V(p) + V(q)) / 2)), .12, k)
    cyl(n("foot_axle"), (X - .56, *BALL), (X + .56, *BALL), .24, f)
    loft(n("foot"), [(-.35, 0), (-.38, .45), (.05, .78), (.55, .62), (.68, 0)], w(.5), f, bevel=.04)
    for i, d in enumerate((-.36, .36)):
        loft(n(f"toe{i}"), [(.45, 0), (.4, .56), (.95, .55), (1.6, .2), (1.75, 0)], [(X + d - .27, .84), (X + d - .17, 1), (X + d + .17, 1), (X + d + .27, .84)], f)
        loft(n(f"claw{i}"), [(1.45, 0), (1.35, .3), (1.75, .2), (2.02, 0)], [(X + d - .13, .9), (X + d + .13, .9)], f, FRAME)
    loft(n("dewclaw"), [(-.25, 0), (-.28, .42), (-.7, .3), (-1.0, 0)], w(.22, .07), f)
    joints[h][0].rotation_euler.y = -s * math.radians(5); joints[f][0].rotation_euler.y = s * math.radians(5)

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
px, py = -3.4, 2.2
cyl("person_legs", (px, py, 0), (px, py, .85), .15, "extras", LIGHT); cyl("person_body", (px, py, .85), (px, py, 1.5), .2, "extras", LIGHT); cyl("person_head", (px, py, 1.54), (px, py, 1.8), .11, "extras", LIGHT)
box("floor", (-40, 40), (-40, 40), (-.05, 0), "extras", mat("floor", .62), 0)
r = scene.render; r.engine = "BLENDER_WORKBENCH"; r.resolution_x, r.resolution_y = 900, 800
sh = scene.display.shading; sh.light = "STUDIO"; sh.color_type = "MATERIAL"; sh.show_shadows = True; sh.shadow_intensity = .35
sh.show_cavity = True; sh.cavity_type = "BOTH"; sh.show_object_outline = True; sh.object_outline_color = (.03, .03, .03)
scene.world = bpy.data.worlds.new("w"); scene.world.color = (.7, .7, .7); scene.view_settings.view_transform = "Standard"
cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam")); scene.collection.objects.link(cam); scene.camera = cam
for name, at, look, lens in [("front34", (-9, 12.5, 2.6), (0, .7, 3.8), 40), ("right34", (7, 13.5, 1.7), (0, .9, 3.9), 40), ("side", (-19, .9, 3.9), (0, .9, 4.2), 60), ("back34", (10, -12, 6.5), (0, 0, 3.8), 42)]:
    cam.location = at; cam.data.lens = lens; cam.rotation_euler = (V(look) - V(at)).to_track_quat("-Z", "Y").to_euler()
    r.filepath = os.path.join(OUT, name + ".png"); bpy.ops.render.render(write_still=True)
