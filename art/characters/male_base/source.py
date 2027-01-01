"""Once only: takes the plain MakeHuman body (Blender add-on MPFB) as a starting point for the body.

blender -b --python-expr "import runpy; runpy.run_path(r'<folder>/source.py')"   (without --factory-startup)
Writes body_source.npz: points, faces, weights and joints. The MakeHuman head is not used, only its ears.
"""
import bpy, sys, importlib, gzip, os, numpy as np
HERE = os.path.dirname(os.path.abspath(__file__))
M = [k for k in sys.modules if k.endswith('.mpfb')][0]
Human = importlib.import_module(M+'.services.humanservice').HumanService
Target = importlib.import_module(M+'.services.targetservice').TargetService
d = Target.get_default_macro_info_dict()
d.update(gender=1.0, age=.5, muscle=.78, weight=.36, height=.6, proportions=1.0)
d['race'] = {'asian': .5, 'caucasian': .5, 'african': 0.0}
o = Human.create_human(mask_helpers=False, detailed_helpers=True, extra_vertex_groups=True, feet_on_ground=True, scale=.1, macro_detail_dict=d)
rig = Human.add_builtin_rig(o, "game_engine")
for m in list(o.modifiers): o.modifiers.remove(m)
bpy.context.view_layer.update()
me = o.evaluated_get(bpy.context.evaluated_depsgraph_get()).data
co = np.empty(len(me.vertices)*3); me.vertices.foreach_get('co', co); co = co.reshape(-1, 3)
names = [b.name for b in rig.data.bones]; W = np.zeros((len(co), len(names)), np.float32); G = {g.index: g.name for g in o.vertex_groups}
body = np.zeros(len(co), bool)
for v in o.data.vertices:
    for g in v.groups:
        n = G[g.group]
        if n == 'body': body[v.index] = True
        elif n in names: W[v.index, names.index(n)] = g.weight
folder = os.path.join(os.path.dirname(sys.modules[M].__file__), 'data', 'targets', 'ears')
ear = np.zeros(len(co), bool)
for f in ('l-ear-scale-incr', 'l-ear-wing-incr'):
    for l in gzip.open(os.path.join(folder, f+'.target.gz'), 'rt'):
        p = l.split()
        if len(p) == 4 and p[0].isdigit(): ear[int(p[0])] = True
new = np.cumsum(body)-1
F = [[new[i] for i in p.vertices] for p in me.polygons if all(body[i] for i in p.vertices)]
F = np.array([f if len(f) == 4 else f+[-1] for f in F])
np.savez_compressed(os.path.join(HERE, 'body_source.npz'), co=co[body], faces=F, w=W[body], ear=ear[body], names=names,
                    heads=np.array([b.head_local for b in rig.data.bones]), tails=np.array([b.tail_local for b in rig.data.bones]))
print('SOURCE', body.sum(), len(F), ear.sum(), W[body].sum(1).min())
