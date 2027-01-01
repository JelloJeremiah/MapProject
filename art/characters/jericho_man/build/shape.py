"""Jericho on one of the finished bodies. His outfit is built by art/characters/jericho/build/shape.py, unchanged; here it is cut anew for the other body (bases/refit.py).
"make.py poses jericho_man" for a look, "make.py outfit jericho_man" into the game. jericho_lad uses this same file with its own numbers."""
import sys, os
MY = os.path.dirname(os.path.abspath(__file__)).replace('\\', '/'); ALL = os.path.dirname(os.path.dirname(MY)); WHO = os.path.basename(os.path.dirname(MY)).split('_')[1]; sys.path.insert(0, ALL + '/bases'); sys.modules.pop('refit', None); import refit
_mine = __file__; __file__ = ALL + '/jericho/build/shape.py'; exec(compile(open(__file__, encoding='utf-8').read(), __file__, 'exec')); __file__ = _mine; W = os.path.dirname(MY) + '/work'
# ---- where things are on this body, in metres: his waist, where the legs part, the chin with its front, and how large his head is on it
SIZE_ = dict(man=dict(hem=.685, belt=1.098, crotch=.963, chin=(0, -.0589, 1.5893), head=1.03), lad=dict(hem=.625, belt=.994, crotch=.867, chin=(0, -.0475, 1.4646), head=.96))[WHO]
CHIN0, CHIN1, HEAD = np.array((0, -.0892, 1.5499)), np.array(SIZE_['chin']), SIZE_['head']; to_head = lambda p: (p - CHIN0) * HEAD + CHIN1
BODY = refit.Body(WHO); a_ = np.linspace(0, 2 * math.pi, 240, endpoint=False); T_, H_2 = even(TORSO, 90), even(HIPS, 70)
def trunk(z): T, e = (T_, .86) if z > 1.03 else (H_2, .88); return oval(a_, *(np.interp(z, T[:, 0], T[:, k]) for k in (1, 2, 3)), e)
def coat_line(z): x, y, _ = section(min(max(z, .62), 1.5)); return np.r_[x, -x[::-1]], np.r_[y, y[::-1]]
def leg_line(z): xi, xo, yf, yb = (table(LEG, z, k) for k in (1, 2, 3, 4)); return oval(a_, (xo - xi) / 2, yf, yb, .90, (xi + xo) / 2)
def sleeve_line(t): return np.cos(a_) * np.interp(t, SL[:, 0], SL[:, 1]) + np.interp(t, SL[:, 0], SL[:, 3]), np.sin(a_) * np.interp(t, SL[:, 0], SL[:, 2])
R = refit.Refit(at, BODY, dict(trunk=trunk, mid=lambda z: float(np.interp(z, [.78, 1.0, 1.3, 1.5], [.012, -.008, .0, .028])), coat=coat_line, leg=leg_line, sleeve=sleeve_line, marks=dict(hem=.66, crotch=.800, belt=1.016, shoulder=1.417, top=1.462, neck=1.49, chin=1.5499), new=dict(hem=SIZE_['hem'], crotch=SIZE_['crotch'], belt=SIZE_['belt'], chin=CHIN1[2]), ease=.009, least=.022, hang=.95, leg_ease=(.016, .014, .010), cuff=.285, hold=.385, split=(.795, .86), room=.013, keep=.97, soft=(40, 12)))
INNER, BOOTS = ('shirt', 'belt'), ('boot_l', 'toecap_l', 'sole_edge_l', 'heel_l', 'tread_l', 'shaft_l', 'boot_cuff_l')
def how(n):
    if n == 'headgear': return 'head'
    if n in INNER: return 'inner'
    if n in BOOTS: return 'boot'
    if n.startswith('trousers') or n.startswith('thigh_strap'): return 'trousers'
    if n.startswith('buckle'): return ('inner', 'buckle')
    if n.startswith('loop'): return ('inner', n)
    if n.startswith('pouch'): return ('trousers', 'pouch')
    if n.startswith(('emblem', 'belt_button', 'collar_tab')): return ('outer', 'emblem' if n.startswith('emblem') else n)
    return 'outer'
old_arm = arm; POCKET = {o.name: points(o) for o, _ in PARTS if o['of'].startswith(('emblem', 'breast_pocket'))}; PARTS[:] = [(o, w) for o, w in PARTS if o['of'] != 'hand_l' or bpy.data.objects.remove(o)]; refit.dress(PARTS, R, how, to_head)
# the breast pocket and its emblem stay upright and lie on the new chest as far off it as before
p_ = POCKET['breast_pocket']; c0_ = p_.mean(0); c1_ = R.move(p_, 'outer').mean(0); new_ = tree_of('coat_l'); lay = lambda t, q: np.array([(h[0].y if h[0] else np.nan) for h in (t.ray_cast(V((a, -.5, b)), V((0, 1, 0)), .6) for a, _, b in q)])
for n_, p in POCKET.items(): q = p - c0_ + c1_; d = p[:, 1] - lay(JT, p); y = lay(new_, q); ok = np.isfinite(d + y); q[:, 1] = np.where(ok, d + y, np.nanmedian(d + y)); refit.place(bpy.data.objects[n_], q)
refit.carry_bones(old_arm, BODY, lambda n: n.startswith(('coat', 'scarf_')), lambda n, p: R.move(p, 'outer')); old_arm.name = 'Before'; arm = BODY.arm; arm.name = 'Armature'
# ---- his own head; the neck runs from it into the collar
def neck(p): b = step(1.45, 1.545, p[:, 2])[:, None]; return R.move(p, 'inner') * (1 - b) + to_head(p) * b
for n_, o in OLD.items():
    if n_ in ('Face', 'Hair', 'Locks', 'Neck'): refit.move_mesh(o, neck if n_ == 'Neck' else to_head)
    refit.onto(o, arm)
# ---- the body's own hands, from inside the cuff
S2n, Un = BODY.S2, unit(BODY.S2 - BODY.S1); refit.bare(BODY, 'hand_l', lambda c: (c[:, 0] > .2) & ((c - S2n) @ Un > -.05), SKIN, done, both=True)
for o, _ in PARTS[-2:]: p = points(o); g = 1 if p[:, 0].mean() > 0 else -1; refit.remember(o, (p * (g, 1, 1) - S2n + at['hand_l']) * (g, 1, 1))
bpy.data.objects.remove(old_arm); BODY.face.name = 'BaseFace'; refit.no_body_under([BODY.skin, BODY.face]); OLD['Face'].name = 'Face'
for n_, o in OLD.items(): o.hide_render = n_ not in ('Face', 'Hair', 'Neck', 'Locks'); o.hide_set(o.hide_render)
j_ = json.load(open(ALL + '/jericho/hair.json')); g_ = lambda q: [round(float(v), 4) for v in (lambda r: (r[0], r[2], -r[1]))(to_head(np.array((q[0], -q[2], q[1]))))]; j_['crown'] = g_(j_['crown']); j_['tips'] = [g_(q) for q in j_['tips']]; j_['locks_above'] = round(float(to_head(np.array((0, 0, j_['locks_above'])))[2]), 4); json.dump(j_, open(os.path.dirname(MY) + '/hair.json', 'w'))
print('LOOK tall', round(float(points(OLD['Hair'])[:, 2].max()), 3), 'pieces', len(PARTS))
