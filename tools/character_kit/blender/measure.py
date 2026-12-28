# Opens the raw sculpt, sets it to figure space, guesses where the joints are, and pictures it for checking.
import sys, os; sys.path.append(os.path.dirname(os.path.abspath(__file__))); from common import *
import bmesh
if ARGS[1] == 'open':
    bpy.ops.wm.read_factory_settings(use_empty=True); bpy.ops.import_scene.gltf(filepath=HERE + '/sculpt.glb')
    o = max((x for x in bpy.data.objects if x.type == 'MESH'), key=lambda x: len(x.data.polygons)); bpy.context.view_layer.objects.active = o; o.select_set(True)
    bpy.ops.object.parent_clear(type='CLEAR_KEEP_TRANSFORM'); bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    for x in list(bpy.data.objects):
        if x is not o: bpy.data.objects.remove(x)
    o.name = 'Sculpt'; bm = bmesh.new(); bm.from_mesh(o.data); bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-6); seen = set(); drop = []; total = len(bm.faces)
    for f0 in bm.faces:      # crumbs floating around the figure
        if f0 in seen: continue
        q = [f0]; seen.add(f0); g = [f0]
        while q:
            for e in q.pop().edges:
                for k in e.link_faces:
                    if k not in seen: seen.add(k); q.append(k); g.append(k)
        if len(g) < total * .0008: drop += g
    bmesh.ops.delete(bm, geom=drop, context='FACES'); bmesh.ops.delete(bm, geom=[v for v in bm.verts if not v.link_faces], context='VERTS'); bm.to_mesh(o.data); bm.free()
    P = points(o); lo, hi = P.min(0), P.max(0); feet = P[P[:, 2] < lo[2] + .05 * (hi[2] - lo[2])]; k = .993 / (hi[2] - lo[2]); P = (P - (feet[:, 0].mean(), (np.percentile(P[:, 1], 5) + np.percentile(P[:, 1], 95)) / 2, (lo[2] + hi[2]) / 2)) * k; P[:, 2] -= .0045; o.data.vertices.foreach_set('co', P.ravel()); o.data.update()
    for p in o.data.polygons: p.use_smooth = True
    im = colour_image(o); im.pack(); C = point_colours(o, pixels(im)); x, y, z = P.T; ax = np.abs(x); J = {}
    # arms: follow their middle inward from the fingertips
    tipx = np.percentile(ax, 99.98); mid = []
    for X in np.linspace(tipx * .97, tipx * .45, 24):
        m = np.abs(ax - X) < .004
        if m.sum() < 8: continue
        q = np.sort(z[m])[::-1]; gap = np.nonzero(-np.diff(q) > .012)[0]; q = q[:gap[0] + 1] if len(gap) else q; n = m & (z >= q[-1]); mid.append((X, y[n].mean(), (q[0] + q[-1]) / 2, q[0] - q[-1]))
    mid = np.array(mid); line = np.polyfit(mid[:, 0], mid[:, 2], 1); yy = np.polyfit(mid[:, 0], mid[:, 1], 1); sh = tipx * .30; at = lambda X: [round(float(X), 4), round(float(np.polyval(yy, X)), 4), round(float(np.polyval(line, X)), 4)]
    for n, f in (('shoulder', 0), ('elbow', .353), ('wrist', .722), ('fingertip', 1)): J[n] = at(sh + (tipx - sh) * f)
    slab = lambda Z, X=.5: (np.abs(z - Z) < .006) & (ax < X)
    foot = P[z < -.48]; ankle = slab(-.44, .16); knee = slab(-.232, .11); ax_ = float(ax[ankle].mean()); body_y = lambda Z: float((np.percentile(y[slab(Z, .08)], 4) + np.percentile(y[slab(Z, .08)], 96)) / 2)
    J['ankle'] = [round(ax_, 4), round(float(np.median(y[ankle])), 4), -.44]; J['ball'] = [round(float(np.abs(foot[:, 0]).mean()), 4), round(float(np.percentile(foot[:, 1], 2) + .032), 4), -.486]
    J['knee'] = [round(ax_ * .87, 4), round(body_y(-.232), 4), -.232]; J['hip'] = [round(ax_ * .67, 4), round(body_y(.0), 4), .006]
    for n, Z in (('pelvis', -.004), ('spine_01', .068), ('spine_02', .134), ('spine_03', .207), ('neck', .312), ('head', .350)): J[n] = [0, round(body_y(Z), 4), Z]
    hair = np.median(C[z > .470], 0); head = (z > .36) & (z < .42) & (y < J['head'][1] - .02) & (ax < .02); skin = np.median(C[head], 0); b255 = lambda c: [int(round(v * 255)) for v in c]
    S = dict(title=ARGS[2], height=1.80, joints=J,
        face=dict(eye_z=.3915, chin_z=.333, half_width=.049, front_y=round(float(np.percentile(y[head], 5)) + .004, 4), mature=1.0, lids=.2, head_scale=1.0, eyepatch=None),
        colours=dict(hair=b255(hair), skin=b255(skin), iris=[90, 130, 90], brow=[int(v * 150) for v in hair]),
        neck_from=.300, keep=[], cut=[], paint=dict(back=1.0, front=1.0, mirror_back=False, skip_back=[], skip_front=[]), skirt=None, tails=[])
    if not os.path.exists(HERE + '/character.json'):
        t = json.dumps(S, indent=1); import re; t = re.sub(r'\[\s+([^\[\]{}]*?)\s+\]', lambda m: '[' + re.sub(r'\s+', ' ', m[1]) + ']', t); open(HERE + '/character.json', 'w', encoding='utf-8').write(t); print('LOOK wrote a first guess to character.json')
    bpy.ops.wm.save_as_mainfile(filepath=W + '/sculpt.blend')
else: bpy.ops.wm.open_mainfile(filepath=W + '/sculpt.blend'); o = bpy.data.objects['Sculpt']
for n, a in (('front', 0), ('left', 90), ('back', 180)): camera_shot('m_' + n, (0, 0, 0), a, 1.05)
for n, a in (('front', 0), ('left', 90), ('back', 180)): camera_shot('h_' + n, (0, 0, .40), a, .22)
camera_shot('d_shape', (0, 0, .40), 0, .22, only='shape')
