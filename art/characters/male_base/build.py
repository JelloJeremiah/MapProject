"""Puts the male base together: head, eyes, ears, body. Saves male_base.blend.

blender -b --factory-startup --python-expr "import runpy; runpy.run_path(r'<folder>/build.py')"   (about 5 seconds)
"""
import bpy, bmesh, os, sys, numpy as np
HERE = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, HERE)
import head as H, body as B

CHIN = 1.562        # height of the chin
CUT, TILT = 1.512, .42        # where the body's neck is cut, and how much higher at the back


def add(name, V, F, mat, mirror=False):
    me = bpy.data.meshes.new(name); me.from_pydata([tuple(map(float, v)) for v in V], [], [tuple(int(i) for i in f if i >= 0) for f in F]); me.validate()
    o = bpy.data.objects.new(name, me); bpy.context.scene.collection.objects.link(o); me.materials.append(mat)
    me.polygons.foreach_set('use_smooth', [True]*len(me.polygons))
    if mirror:
        bpy.context.view_layer.objects.active = o; m = o.modifiers.new('Mirror', 'MIRROR'); m.use_clip = True; m.merge_threshold = 2e-5; bpy.ops.object.modifier_apply(modifier='Mirror')
    return o


def outward(o):
    bm = bmesh.new(); bm.from_mesh(o.data); bmesh.ops.recalc_face_normals(bm, faces=bm.faces); bm.to_mesh(o.data); bm.free()


def main():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    mat = bpy.data.materials.new('Clay'); mat.use_nodes = True; p = mat.node_tree.nodes['Principled BSDF']
    p.inputs['Base Color'].default_value = (.55, .55, .555, 1); p.inputs['Roughness'].default_value = .62
    V, F, ear, co = B.build()
    (hv, hq, info), eye = H.build(); hv = hv.copy()
    # cut the body at the neck, lower in front
    z = V[:, 2]-TILT*(V[:, 1]+.02); arm = abs(V[:, 0]) < .12
    keep = ~((z > CUT) & arm & (V[:, 2] > 1.40)); f = F[(keep[F] | (F < 0)).all(1)]
    edges = {}
    for q in f:
        q = [i for i in q if i >= 0]
        for a, b in zip(q, q[1:]+q[:1]): edges[(min(a, b), max(a, b))] = edges.get((min(a, b), max(a, b)), 0)+1
    nxt = {}
    for (a, b), c in edges.items():
        if c == 1 and V[a, 2] > 1.38 and V[b, 2] > 1.38: nxt.setdefault(a, []).append(b); nxt.setdefault(b, []).append(a)
    chain = [next(iter(nxt))]                                   # an even edge, without steps
    while len(chain) < len(nxt): chain.append([i for i in nxt[chain[-1]] if i not in chain[-2:] and (i != chain[0])][0])
    for _ in range(9): V[chain] = V[chain]*.5+(V[np.roll(chain, 1)]+V[np.roll(chain, -1)])*.25
    loop = V[list(nxt)]; centre = loop.mean(0)
    print('neck loop', len(loop), centre.round(3), loop.min(0).round(3), loop.max(0).round(3))
    shift = np.array([0, centre[1]-.046, CHIN])
    # the neck: one smooth surface from under the jaw and the nape into the shoulders
    ids = np.array(list(nxt)); below = np.zeros_like(loop); rimset = set(ids.tolist()); near = {i: [] for i in rimset}
    for (i, j) in edges:
        if i in rimset and j not in rimset: near[i].append(j)
        if j in rimset and i not in rimset: near[j].append(i)
    for k, i in enumerate(ids): below[k] = V[near[i]].mean(0)-V[i] if near[i] else (0, 0, -.01)
    below /= np.linalg.norm(below, axis=1)[:, None]
    ang = np.arctan2(abs(loop[:, 0]), loop[:, 1]-centre[1]); o = np.argsort(ang); ang = ang[o]
    loop = loop[o]*[1, 1, 1]; loop[:, 0] = abs(loop[:, 0]); below = below[o]; below[:, 0] *= np.where(V[ids[o], 0] < 0, -1, 1)
    hv += shift; P0 = info['ring']+shift; D0 = info['way']/np.linalg.norm(info['way'], axis=1)[:, None]
    a = np.arctan2(P0[:, 0], P0[:, 1]-centre[1])
    P1 = np.stack([np.interp(a, ang, loop[:, k]) for k in range(3)], 1); D1 = np.stack([np.interp(a, ang, below[:, k]) for k in range(3)], 1)
    for _ in range(90): P1[1:-1] = (P1[:-2]+2*P1[1:-1]+P1[2:])/4
    for _ in range(12): D1[1:-1] = (D1[:-2]+D1[1:-1]+D1[2:])/3
    for Q in (P1, D1, D0): Q[[0, -1], 0] = 0
    for _ in range(40): D1[1:-1] = (D1[:-2]+2*D1[1:-1]+D1[2:])/4; D0[1:-1] = (D0[:-2]+2*D0[1:-1]+D0[2:])/4
    L = np.linalg.norm(P1-P0, axis=1)[:, None]; M = 26; prev = info['neck']; hv = [hv]; hq = list(hq); n = len(hv[0])
    for s in np.linspace(0, .97, M)[1:]:
        h = (2*s**3-3*s*s+1)*P0+(s**3-2*s*s+s)*D0*L+(3*s*s-2*s**3)*P1+(s**3-s*s)*D1*L*.8
        hv.append(h); new = list(range(n, n+len(h))); n += len(h)
        hq += [(prev[c], new[c], new[c+1], prev[c+1]) for c in range(len(h)-1)]; prev = new
    hv = np.concatenate(hv)
    # a finer body, then its few clear lines
    fine = add('Fine', V, f, mat); bm = bmesh.new(); bm.from_mesh(fine.data); bmesh.ops.delete(bm, geom=[v for v in bm.verts if not v.link_faces], context='VERTS'); bm.to_mesh(fine.data); bm.free()
    bpy.context.view_layer.objects.active = fine; m = fine.modifiers.new('S', 'SUBSURF'); m.levels = 1; m.boundary_smooth = 'PRESERVE_CORNERS'; bpy.ops.object.modifier_apply(modifier='S')
    q = len(fine.data.vertices); VV = np.empty(q*3); fine.data.vertices.foreach_get('co', VV); VV = VV.reshape(-1, 3); NN = np.empty(q*3); fine.data.vertices.foreach_get('normal', NN); NN = NN.reshape(-1, 3)
    if NN[np.argmin(VV[:, 1]+9*abs(VV[:, 2]-1.3)), 1] > 0: NN = -NN
    co_body = V; V = VV+NN*B.define(VV, NN)[:, None]; f = np.array([list(p.vertices) for p in fine.data.polygons]); bpy.data.objects.remove(fine)
    used = np.unique(f[f >= 0]); new = -np.ones(len(V)+1, int); new[used] = np.arange(len(used))
    body = add('Body', V[used], np.where(f >= 0, new[f], -1), mat); hd = add('Head', hv, hq, mat, True)
    bpy.ops.object.select_all(action='DESELECT'); hd.select_set(True); body.select_set(True); bpy.context.view_layer.objects.active = body; bpy.ops.object.join()
    bm = bmesh.new(); bm.from_mesh(body.data)
    rim = [x for x in bm.edges if x.is_boundary and 1.38 < x.verts[0].co.z < 1.60 and max(abs(v.co.x) for v in x.verts) < .12]
    # sew both edges together in order, all the way round
    vs = {v for x in rim for v in x.verts}; side = {v: v.index for v in vs}
    groups = []
    while vs:
        todo = [vs.pop()]; g = []
        while todo:
            v = todo.pop(); g.append(v)
            for x in v.link_edges:
                w = x.other_vert(v)
                if x.is_boundary and w in vs: vs.remove(w); todo.append(w)
        groups.append(g)
    print('neck edges', [len(g) for g in groups])
    def around_neck(v): return np.arctan2(v.co.x, v.co.y-centre[1])
    P, Q = [sorted(g, key=around_neck) for g in sorted(groups, key=len)[-2:]]
    i = j = 0; np_, nq = len(P), len(Q)
    while i < np_ or j < nq:
        ai = around_neck(P[(i+1) % np_])+(2*np.pi if i+1 >= np_ else 0); aj = around_neck(Q[(j+1) % nq])+(2*np.pi if j+1 >= nq else 0)
        if j >= nq or (i < np_ and ai <= aj): bm.faces.new((P[i % np_], P[(i+1) % np_], Q[j % nq])); i += 1
        else: bm.faces.new((P[i % np_], Q[(j+1) % nq], Q[j % nq])); j += 1
    bmesh.ops.triangulate(bm, faces=[x for x in bm.faces if len(x.verts) > 4])
    near = lambda v: max(0, 1-abs((v.co.z-TILT*(v.co.y+.02))-CUT)/.020)
    for _ in range(30):
        bm.verts.ensure_lookup_table(); mv = []
        for v in bm.verts:
            w = near(v) if abs(v.co.x) < .13 and v.co.z > 1.40 else 0
            if w > 0: m = sum((e.other_vert(v).co for e in v.link_edges), v.co*0)/len(v.link_edges); mv.append((v, v.co.lerp(m, .6*min(1, w*1.6))))
        for v, c in mv: v.co = c
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    for x in bm.faces: x.smooth = True
    bm.to_mesh(body.data); bm.free()
    eyes = add('Eyes', eye[0]+shift, eye[1], mat, True)
    lash, brow = H.extras()
    for nm, (v, q) in (('Lashes', lash), ('Brows', brow)): outward(add(nm, v+shift, q, mat, True))
    # ears
    is_ear = ear & (co[:, 0] > .0705) & (co[:, 1] > -.068) & (co[:, 1] < -.018) & (co[:, 2] > 1.646) & (co[:, 2] < 1.720) & ~((co[:, 1] > -.031) & (co[:, 2] > 1.688))
    fe = F[(is_ear[F] | (F < 0)).all(1)]; ids = np.unique(fe[fe >= 0]); m = -np.ones(len(co)+1, int); m[ids] = np.arange(len(ids)); E = co[ids]
    c = (E.min(0)+E.max(0))/2; c[0] = .0705; size = E.max(0)-E.min(0); print('ear', size.round(3), len(ids))
    E = (E-c)*(.061/size[2])
    t = np.radians(-8); E = E@np.array([[1, 0, 0], [0, np.cos(t), np.sin(t)], [0, -np.sin(t), np.cos(t)]])
    t = np.radians(-5); E = E@np.array([[np.cos(t), 0, np.sin(t)], [0, 1, 0], [-np.sin(t), 0, np.cos(t)]])
    t = np.radians(9); E = E@np.array([[np.cos(t), np.sin(t), 0], [-np.sin(t), np.cos(t), 0], [0, 0, 1]])
    E += np.array([.0732, .026, .0970])+shift
    eo = add('Ears', E, np.where(fe >= 0, m[fe], -1), mat, True); eo.modifiers.new('Soft', 'SUBSURF').render_levels = 2; eo.modifiers[0].levels = 2
    body.modifiers.new('Soft', 'SUBSURF').render_levels = 1; body.modifiers[0].levels = 0
    top = max(v.co.z for v in body.data.vertices); print('height', round(top, 3), 'heads', round(top/(top-CHIN), 2), 'points', sum(len(x.data.vertices) for x in bpy.data.objects))
    bpy.context.preferences.filepaths.save_version = 0
    bpy.data.libraries.write(os.path.join(HERE, 'male_base.blend'), {bpy.context.scene}, compress=True)      # a full save would also store this computer's user name


main()
