"""Makes props/crags/crags.glb: flat-sided rock for cliffs, bluffs, spires and boulders, laid by scripts/map_kit/slab_rock.gd.
Run from the project's folder, 3 seconds:  blender -b --factory-startup -P art/models/crags/build.py
Then import. Every piece is cut from a block with a few flat cuts, so it has large calm faces and sharp edges.

slab_N     1 wide, 1 tall, 0.5 deep, standing on z = 0, its face toward the viewer (-y here, +z in the game). For cliff faces.
boulder_N  about 1 across, lying on z = 0.
spire_N    1 tall and about 0.4 across: a cluster of tall blades.
Colors: 1 is plain rock. The narrow faces along the edges are lighter, as if the sun caught them, and the foot is darker."""
import bpy, bmesh, random, os, math
from mathutils import Vector, Matrix

CUTS_IN_SLAB = 5
EDGE = 0.022      # Width of the light edges.
EDGE_LIGHT = 1.0  # Stored color of those edges. Plain rock is 0.7, so that there is room above it.
PLAIN = 0.7


def cut(bm, point, normal):
    """Takes away everything on the side `normal` points to."""
    whole = bm.verts[:] + bm.edges[:] + bm.faces[:]
    done = bmesh.ops.bisect_plane(bm, geom=whole, plane_co=point, plane_no=normal, clear_outer=True)
    edges = [e for e in done['geom_cut'] if isinstance(e, bmesh.types.BMEdge)]
    if edges: bmesh.ops.contextual_create(bm, geom=edges)


def block(size, middle):
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1.0, matrix=Matrix.Translation(middle) @ Matrix.Diagonal((*size, 1.0)))
    return bm


def finish(name, parts):
    """Joins the parts into one flat-shaded thing with light edges."""
    points, faces, tones = [], [], []
    for bm in parts:
        bmesh.ops.dissolve_limit(bm, angle_limit=0.02, verts=bm.verts[:], edges=bm.edges[:])
        for f in bm.faces: f.material_index = 0
        size = max((v.co.z for v in bm.verts)) - min((v.co.z for v in bm.verts))
        bmesh.ops.bevel(bm, geom=bm.edges[:], offset=EDGE * min(size, 1.0), segments=1, affect='EDGES', material=1, clamp_overlap=True)
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
        bmesh.ops.triangulate(bm, faces=[f for f in bm.faces if len(f.verts) > 4])
        for f in bm.faces:
            at = len(points)
            for v in f.verts:
                points.append(v.co.copy())
                low = min(max(v.co.z / 0.35, 0.0), 1.0)
                up = max(f.normal.z, 0.0)
                tone = (EDGE_LIGHT if f.material_index == 1 and f.normal.z > -0.3 else PLAIN) * (0.78 + 0.22 * low) * (1.0 + 0.12 * up)
                tones.append(min(tone, 1.0))
            faces.append(list(range(at, len(points))))
        bm.free()
    me = bpy.data.meshes.new(name)
    me.from_pydata(points, [], faces)
    layer = me.color_attributes.new('Color', 'FLOAT_COLOR', 'CORNER')
    for loop in me.loops:
        t = tones[loop.vertex_index]
        layer.data[loop.index].color = (t, t, t, 1.0)
    me.materials.append(bpy.data.materials.get('ROCK') or bpy.data.materials.new('ROCK'))
    ob = bpy.data.objects.new(name, me)
    bpy.context.scene.collection.objects.link(ob)
    return ob


def slab(n):
    r = random.Random(100 + n)
    bm = block((1.0, 0.5, 1.0), (0.0, 0.0, 0.5))
    # The face is two or three great planes that meet in a slanting ridge.
    ridge = r.uniform(-0.25, 0.25)
    for side in (-1, 1):
        turn = r.uniform(0.12, 0.5) * side
        cut(bm, Vector((ridge, -0.25 + r.uniform(0.0, 0.03), 0.5)), Vector((math.sin(turn), -math.cos(turn), r.uniform(-0.1, 0.16))).normalized())
    # Corners broken off, mostly at the top.
    for k in range(CUTS_IN_SLAB):
        side = r.choice((-1, 1))
        high = 0.9 if k < 3 else r.uniform(0.0, 0.7)
        way = Vector((side * r.uniform(0.5, 1.0), -r.uniform(0.1, 0.8), r.uniform(0.35, 1.0) if k < 3 else r.uniform(-0.3, 0.3))).normalized()
        cut(bm, Vector((side * r.uniform(0.34, 0.47), -r.uniform(0.1, 0.2), high)), way)
    return finish('slab_%d' % n, [bm])


def boulder(n):
    r = random.Random(300 + n)
    bm = block((1.0, 0.9, 0.75), (0.0, 0.0, 0.33))
    for k in range(9):
        a = k * 2.4 + r.uniform(-0.4, 0.4)
        way = Vector((math.cos(a), math.sin(a), r.uniform(-0.1, 1.1))).normalized()
        cut(bm, Vector((0, 0, 0.3)) + way * r.uniform(0.31, 0.42), way)
    return finish('boulder_%d' % n, [bm])


def blade(r, high, wide, at, lean):
    """One tall piece that narrows toward a broken tip."""
    bm = block((wide, wide * r.uniform(0.7, 1.0), high), (0, 0, high * 0.5))
    for k in range(5):
        a = k * math.tau / 5 + r.uniform(-0.35, 0.35)
        way = Vector((math.cos(a), math.sin(a), r.uniform(0.1, 0.24))).normalized()
        cut(bm, Vector((way.x * wide * 0.4, way.y * wide * 0.4, high * r.uniform(0.12, 0.3))), way)
    a = r.uniform(0, math.tau)
    cut(bm, Vector((0, 0, high * r.uniform(0.88, 0.96))), Vector((math.cos(a), math.sin(a), 0.75)).normalized())
    bmesh.ops.transform(bm, matrix=Matrix.Translation((*at, -0.04)) @ Matrix.Rotation(lean[0], 4, 'X') @ Matrix.Rotation(lean[1], 4, 'Y') @ Matrix.Rotation(r.uniform(0, 6), 4, 'Z'), verts=bm.verts[:])
    return bm


def spire(n):
    r = random.Random(500 + n)
    lean = (r.uniform(-0.09, 0.09), r.uniform(-0.09, 0.09))
    parts = [blade(r, 1.0, 0.3, (0, 0), lean)]
    for k in range(r.randint(4, 6)):
        a = k * 1.35 + r.uniform(-0.3, 0.3)
        far = r.uniform(0.09, 0.17)
        parts.append(blade(r, r.uniform(0.28, 0.78) * (1.15 - far * 2), r.uniform(0.14, 0.24), (math.cos(a) * far, math.sin(a) * far), (lean[0] + math.sin(a) * 0.08, lean[1] - math.cos(a) * -0.08)))
    return finish('spire_%d' % n, parts)


for ob in list(bpy.data.objects): bpy.data.objects.remove(ob)
made = [slab(n) for n in range(10)] + [boulder(n) for n in range(5)] + [spire(n) for n in range(5)]
path = os.path.join(os.getcwd(), 'props', 'crags', 'crags.glb')
bpy.ops.export_scene.gltf(filepath=path, export_format='GLB', export_yup=True, export_animations=False, export_vertex_color='ACTIVE', export_all_vertex_colors=False)
print('CRAGS', len(made), 'pieces', sum(len(o.data.polygons) for o in made), 'faces', os.path.getsize(path) // 1024, 'kB')
