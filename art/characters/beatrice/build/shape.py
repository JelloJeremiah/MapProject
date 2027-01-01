"""Beatrice on one of the finished bodies. Her outfit is built by art/characters/beatrice/first/shape.py, as on her first body; here it is cut anew for the other body (bases/refit.py).
"make.py poses beatrice" for a look, "make.py outfit beatrice" into the game. Design, folds and heights: first/. Fit and proportions: here."""
import sys, os
MY = os.path.dirname(os.path.abspath(__file__)).replace('\\', '/'); ALL = os.path.dirname(os.path.dirname(MY)); WHO = 'woman'; sys.path.insert(0, ALL + '/bases'); sys.modules.pop('refit', None); import refit
_mine = __file__; __file__ = ALL + '/beatrice/first/shape.py'; exec(compile(open(__file__, encoding='utf-8').read(), __file__, 'exec')); __file__ = _mine; W = os.path.dirname(MY) + '/work'
# ---- where things are on this body, in metres: hem of the jacket, belt, where the legs part, the fullest place of the chest; and how her head was enlarged and moved for it (make_base.py)
SIZE_ = dict(woman=dict(hem=.840, belt=.970, crotch=.855, chest=1.228, head=1.02, was=1.074, shift=(0, .060865, -.036438)))[WHO]
HEAD, SHIFT = SIZE_['head'], np.array(SIZE_['shift']); q_ = points(OLD['Face']); q_ = q_[(abs(q_[:, 0]) < .012) & (q_[:, 1] < -.055)]; SHIFT = SHIFT + q_[q_[:, 2].argmin()] * (0, 1, 1) * (SIZE_['was'] - HEAD)      # smaller than on the bare base, with the chin where it was
to_head = lambda p: p * HEAD + SHIFT
f_ = points(OLD['Face']); CHIN_Z = float(f_[(abs(f_[:, 0]) < .012) & (f_[:, 1] < -.055), 2].min()); zs_ = np.linspace(1.08, 1.22, 57); CHEST_Z = float(zs_[int(np.argmin([torso_at(np.radians(np.linspace(0, 50, 30)), np.full(30, z))[1].min() for z in zs_]))]); print('LOOK chin', round(CHIN_Z, 3), 'chest', round(CHEST_Z, 3))
BODY = refit.Body(WHO); a_r = np.linspace(0, 2 * math.pi, 240, endpoint=False); H_2, J_2 = even(HIPS, 60), even(JACKET, 120); mid_ = lambda z: float(np.interp(z, [.72, .9, 1.1, 1.3, 1.4], [-.005, -.03, -.018, .0, -.004]))
def trunk(z): return torso_at(a_r, np.full(240, z), 0., .026) if z > .925 else oval(a_r, *(np.interp(z, H_2[:, 0], H_2[:, k]) for k in (1, 2, 3)), .90)
def coat_line(z): return oval(a_r, *(np.interp(z, J_2[:, 0], J_2[:, k]) for k in (1, 2, 3)), .84)
def leg_line(z): xi, xo, yf, yb = (table(LEG, z, k) for k in (1, 2, 3, 4)); return oval(a_r, (xo - xi) / 2, yf, yb, .90, (xi + xo) / 2)
def sleeve_line(t): r = np.interp(t / KS, [q[0] for q in SLEEVE[:-2]], [q[1] for q in SLEEVE[:-2]]); return np.cos(a_r) * r, np.sin(a_r) * r
R = refit.Refit(at, BODY, dict(trunk=trunk, cloth=(tree_of('top'), .0045), mid=mid_, coat=coat_line, leg=leg_line, sleeve=sleeve_line, marks=dict(hem=.758, crotch=.730, belt=.903, chest=CHEST_Z, shoulder=1.259, top=1.305, neck=1.335, chin=CHIN_Z), new=dict(hem=SIZE_['hem'], crotch=SIZE_['crotch'], belt=SIZE_['belt'], chest=SIZE_['chest'], chin=float(to_head(np.array((0, 0, CHIN_Z)))[2])), ease=.0015, soft=(12, 5), drop=.016, follow=1., least=.016, hang=.87, bridge=.2, like=(.5, 1.05), close=.55, leg_like=.2, hem_room=.012, leg_ease=(.014, .012, .005), cuff=.205, hold=.34, split=(.715, .83), room=.010, keep=.84, foot=1.02))
def how(n):
    if n in ('skin', 'belt'): return 'inner'
    if n == 'top': return 'cloth'
    if n in ('jacket', 'back_belt'): return 'body'
    if n.startswith('loop'): return ('inner', n)
    if n.startswith(('mask', 'rib', 'filter')): return ('outer', '=mask')
    if n.startswith('back_loop'): return ('outer', n)
    if n.startswith(('boot', 'toecap', 'shaft', 'sole', 'heel', 'tread', 'ankle', 'lace', 'bow')): return 'boot'
    if n.startswith('thigh_buckle'): return ('trousers', n.replace('_pin', ''))
    if n.startswith(('pouch', 'cargo')): return ('trousers', n.split('_')[0])
    if n.startswith(('knee', 'rivet')): return ('trousers', 'knee')
    if n.startswith(('trousers', 'thigh')): return 'trousers'
    return 'outer'
old_arm = arm; PARTS[:] = [(o, w) for o, w in PARTS if o['of'] not in ('fingers_l', 'glove_l', 'wrist_l') or bpy.data.objects.remove(o)]; refit.dress(PARTS, R, how, to_head)
refit.carry_bones(old_arm, BODY, lambda n: n.startswith(('coat', 'hair_')), lambda n, p: to_head(p) if n.startswith('hair') else R.move(p, 'outer')); old_arm.name = 'Before'; arm = BODY.arm; arm.name = 'Armature'
# ---- her own head; the neck runs from it into the body
def neck(p): b = step(CHIN_Z - .075, CHIN_Z - .015, p[:, 2])[:, None]; return R.move(p, 'inner') * (1 - b) + to_head(p) * b
for n_, o in OLD.items():
    if n_ in ('Face', 'Hair', 'Neck'): refit.move_mesh(o, neck if n_ == 'Neck' else to_head); refit.onto(o, arm)
# ---- the body's own hands, in gloves that leave the fingertips bare
HF = refit.gloved(BODY, done, SKIN, BLACK); GT = tree_of('glove_l'); band('wrist_l', GT, BODY.S2 + HF * .010, HF, R.A1.sx, .0085, .0032, '33323a', 'leather', fixed('hand_l'), True, n=34, reach=.07, tight=5)
for o, _ in PARTS:
    if o['of'] in ('fingers_l', 'glove_l', 'wrist_l'): p = points(o); g = np.array((1 if p[:, 0].mean() > 0 else -1, 1, 1)); refit.remember(o, (p * g - BODY.S2 + at['hand_l']) * g)
# ---- what she carries
def gear(name, p):
    bone = name.split('__')[0]
    if bone in ('Head', 'neck_01'): return to_head(p)
    if bone.startswith('hand'): (h0, F0), (h1, F1) = (refit.hand_frame(a, bone[-2:]) for a in (at, BODY.at)); return (p - h0) @ (F1 @ F0.T).T + h1
    if name.endswith('pouch_spanner'): return R.stiff['pouch'](p)
    way = 'inner' if bone == 'pelvis' else 'trousers'; return refit.rigid(p, R.move(p, way), way == 'inner')(p)
GAME_ = os.path.dirname(os.path.dirname(ALL)); refit.carry_gear(ALL + '/beatrice/first/gear_unfinished.glb', [os.path.dirname(MY) + '/gear_unfinished.glb', GAME_ + '/characters/' + os.path.basename(os.path.dirname(MY)) + '/gear.glb'], gear)
bpy.data.objects.remove(old_arm); BODY.face.name = 'BaseFace'; refit.no_body_under([BODY.skin, BODY.face]); OLD['Face'].name = 'Face'
for n_, o in OLD.items(): o.hide_render = n_ not in ('Face', 'Hair', 'Neck'); o.hide_set(o.hide_render)
print('LOOK tall', round(float(points(OLD['Hair'])[:, 2].max()), 3), 'pieces', len(PARTS))
