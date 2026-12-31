"""Simple parts for props, in the game's own directions: x right, y up, z toward the viewer, and things face -z.
A Model collects parts. `out` turns it into a Blender object whose materials say what each part is made of
(see scripts/prop_kit.gd) and whose corners hold the colors."""
import bpy, bmesh, math, random
from mathutils import Vector as V, Matrix as M, Quaternion

rnd = random.Random(7)


def rgb(code, vary=0.0):
    c = [int(code[i:i + 2], 16) / 255 for i in (0, 2, 4)]
    c = [((x + .055) / 1.055) ** 2.4 if x > .04045 else x / 12.92 for x in c]
    k = 1 + rnd.uniform(-vary, vary)
    return tuple(min(1, x * k) for x in c) + (1.0,)


def turn(x=0, y=0, z=0):
    return M.Rotation(math.radians(y), 4, 'Y') @ M.Rotation(math.radians(x), 4, 'X') @ M.Rotation(math.radians(z), 4, 'Z')


def at(x, y, z, r=None):
    return M.Translation((x, y, z)) @ (r or M.Identity(4))


class Model:
    def __init__(self, name):
        self.name, self.points, self.faces, self.solids = name, [], [], []

    def add(self, points, faces, mat, color, smooth=False, place=None):
        n = len(self.points)
        self.points += [(place @ V(p)) if place else V(p) for p in points]
        self.faces += [([i + n for i in f], mat, color, smooth) for f in faces]

    def box(self, size, place, mat, color, bevel=None, vary=.12):
        """`place` is a matrix or the middle. Edges are cut off a little, so that they catch the light."""
        if not isinstance(place, M):
            place = at(*place)
        bevel = min(size) * .14 if bevel is None else bevel
        b = bmesh.new()
        bmesh.ops.create_cube(b, size=1)
        for v in b.verts:
            v.co = V(v.co[i] * size[i] for i in range(3))
        if bevel:
            bmesh.ops.bevel(b, geom=b.edges[:], offset=bevel, segments=1, affect='EDGES')
        b.verts.index_update()
        self.add([v.co.copy() for v in b.verts], [[v.index for v in f.verts] for f in b.faces], mat, rgb(color, vary), False, place)
        b.free()

    def lathe(self, profile, place, mat, color, sides=12, smooth=True, vary=.1, squash=1.0):
        """Turned around y. The profile is (radius, height) from the bottom up."""
        if not isinstance(place, M):
            place = at(*place)
        points, faces = [], []
        for r, y in profile:
            for s in range(sides):
                a = s / sides * math.tau
                points.append((math.cos(a) * r, y, math.sin(a) * r * squash))
        for k in range(len(profile) - 1):
            for s in range(sides):
                t = (s + 1) % sides
                faces.append([k * sides + s, (k + 1) * sides + s, (k + 1) * sides + t, k * sides + t])
        if profile[0][0] > .001: faces.append(list(range(sides)))
        if profile[-1][0] > .001: faces.append(list(reversed(range((len(profile) - 1) * sides, len(profile) * sides))))
        self.add(points, faces, mat, rgb(color, vary), smooth, place)

    def tube(self, path, radius, mat, color, sides=6, closed=False, vary=.08, flat=1.0):
        path = [V(p) for p in path]
        radii = radius if isinstance(radius, (list, tuple)) else [radius] * len(path)
        points, faces, n = [], [], len(path)
        side = None
        for i, p in enumerate(path):
            way = (path[(i + 1) % n] - path[i - 1]) if closed else (path[min(i + 1, n - 1)] - path[max(i - 1, 0)])
            way.normalize()
            if side is None:
                side = way.cross(V((0, 1, 0)) if abs(way.y) < .9 else V((1, 0, 0))).normalized()
            side = (side - way * side.dot(way)).normalized()
            up = side.cross(way)
            for s in range(sides):
                a = s / sides * math.tau
                points.append(p + (side * math.cos(a) + up * math.sin(a) * flat) * radii[i])
        for i in range(n if closed else n - 1):
            j = (i + 1) % n
            for s in range(sides):
                t = (s + 1) % sides
                faces.append([i * sides + s, i * sides + t, j * sides + t, j * sides + s])
        if not closed:
            faces += [list(reversed(range(sides))), list(range((n - 1) * sides, n * sides))]
        self.add(points, faces, mat, rgb(color, vary), True)

    def sheet(self, f, nu, nv, mat, color, thick=.006, smooth=True, vary=.05, colors=None):
        """A surface f(u, v) with a front and a back."""
        grid = [[V(f(i / nu, j / nv)) for j in range(nv + 1)] for i in range(nu + 1)]
        normal = lambda i, j: ((grid[min(i + 1, nu)][j] - grid[max(i - 1, 0)][j]).cross(grid[i][min(j + 1, nv)] - grid[i][max(j - 1, 0)]) or V((0, 1, 0))).normalized()
        front = [grid[i][j] + normal(i, j) * thick / 2 for i in range(nu + 1) for j in range(nv + 1)]
        back = [grid[i][j] - normal(i, j) * thick / 2 for i in range(nu + 1) for j in range(nv + 1)]
        k, w = len(front), nv + 1
        for i in range(nu):
            for j in range(nv):
                a, b, c, d = i * w + j, (i + 1) * w + j, (i + 1) * w + j + 1, i * w + j + 1
                tint = colors(i / nu, j / nv) if colors else color
                self.add([front[q] for q in (a, b, c, d)], [[0, 1, 2, 3]], mat, rgb(tint, 0), smooth)
                self.add([back[q] for q in (a, b, c, d)], [[3, 2, 1, 0]], mat, rgb(tint, 0), smooth)

    def net(self, f, nu, nv, color, wide=.007):
        """Threads that cross each other over a surface f(u, v)."""
        for i in range(-nv, nu + 1):
            for way in (1, -1):
                a = i if way == 1 else i + nv
                for j in range(nv):
                    p, q = a + way * j, a + way * (j + 1)
                    if 0 <= p <= nu and 0 <= q <= nu:
                        s, e = V(f(p / nu, j / nv)), V(f(q / nu, (j + 1) / nv))
                        side = (e - s).cross(V((0, 0, 1)) if abs((e - s).normalized().z) < .8 else V((0, 1, 0))).normalized() * wide / 2
                        self.add([s - side, s + side, e + side, e - side], [[0, 1, 2, 3], [3, 2, 1, 0]], 'ROPE', rgb(color, .15))

    def solid(self, size, place):
        self.solids.append((size, place if isinstance(place, M) else at(*place)))

    def join(self, other, place):
        self.add(other.points, [], '', None, False, place)
        n = len(self.points) - len(other.points)
        self.faces += [([i + n for i in f], m, c, s) for f, m, c, s in other.faces]

    def out(self):
        me = bpy.data.meshes.new(self.name)
        flip = lambda p: (p[0], -p[2], p[1])
        me.from_pydata([flip(p) for p in self.points], [], [f[0] for f in self.faces])
        names = sorted({f[1] for f in self.faces})
        for n in names:
            me.materials.append(bpy.data.materials.get(n) or bpy.data.materials.new(n))
        paint = me.color_attributes.new('Color', 'BYTE_COLOR', 'CORNER')
        for poly, face in zip(me.polygons, self.faces):
            poly.material_index = names.index(face[1])
            poly.use_smooth = face[3]
            for l in poly.loop_indices:
                paint.data[l].color = face[2]
        b = bmesh.new(); b.from_mesh(me)
        bmesh.ops.remove_doubles(b, verts=[v for v in b.verts if all(f.smooth for f in v.link_faces)], dist=.0004)
        b.to_mesh(me); b.free()
        me.set_sharp_from_angle(angle=math.radians(50))
        ob = bpy.data.objects.new(self.name, me)
        bpy.context.scene.collection.objects.link(ob)
        for i, (size, place) in enumerate(self.solids):
            b = bmesh.new(); bmesh.ops.create_cube(b, size=1)
            for v in b.verts: v.co = V((v.co.x * size[0], v.co.y * size[2], v.co.z * size[1]))
            sm = bpy.data.meshes.new('%s_solid%d' % (self.name, i)); b.to_mesh(sm); b.free()
            so = bpy.data.objects.new(sm.name, sm)
            swap = M(((1, 0, 0, 0), (0, 0, -1, 0), (0, 1, 0, 0), (0, 0, 0, 1)))
            so.matrix_world = swap @ place @ swap.inverted()
            bpy.context.scene.collection.objects.link(so)
        return ob
