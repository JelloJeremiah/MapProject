"""How the Sandveil walks, stands, runs, arrives and attacks: all of it recordings of real people from the free Carnegie Mellon library
(recordings/), fitted to his body with the tools made for Yuna (art/characters/yuna/moves/make_moves.py). From the game folder:
blender -b art/models/sandveil/work/sandveil.blend --python-exit-code 1 -P art/models/sandveil/moves.py
<godot> --headless --path . -s res://tools/save_clip.gd -- art/models/sandveil/work/moves.json sandveil creatures
In an open Blender with the scene "Sandveil": exec(open(r'<this file>').read(), {'__file__': r'<this file>', 'ONLY': ['Walk']})     shows the last one on him and saves nothing
Taste settings are here at the top."""
import bpy, math, json, sys, os
import numpy as np
from math import sin, cos, pi, radians as rad
from mathutils import Vector as V, Matrix as M, Quaternion as Q
HERE = os.path.dirname(os.path.abspath(__file__)).replace('\\', '/'); GAME = os.path.dirname(os.path.dirname(os.path.dirname(HERE))); sys.path.insert(0, HERE); ONLY = globals().get('ONLY')
# cycle: how long two steps may take. chin: how far down his neck and head look, on average; bob: how much of the recorded nodding to keep. sink: how much lower his hips are, for softer knees. lean: added degrees forward
OFF_LEGS = .12      # the same as Skirt Off Legs in person.tscn, for the preview in Blender
WALK = dict(arms_out=8, recording='82_09', cycle=(.9, 1.5), span=(6.5, 9.6), stretch=1.18, sink=.030, lean=1, chin=(6, 0), bob=.5)
RUN = dict(arms_out=6, recording='09_01', cycle=(.55, 1.0), span=None, stretch=1.12, sink=.035, lean=5, chin=(8, -4), bob=.4)
STAND = dict(recording='137_41', start=20.0, length=3.4, chin=(8, 2), bob=.8)
# start and length in seconds; turned: which way he faces in it, in degrees; into, out: seconds to come from standing and go back
ONCE = dict(Flourish=dict(recording='141_14', start=.2, length=3.0, turned=0, into=.25, out=.45, fists=1, sink=.02), Kick=dict(recording='144_05', start=2.12, length=1.75, turned=0, into=.25, out=.45, fists=1, sink=.01))
KNOBS = globals().get('KNOBS', {}); [(WALK if k == 'Walk' else RUN if k == 'Run' else STAND if k == 'Stand' else ONCE.setdefault(k, {})).update(v) for k, v in KNOBS.items()]      # to try something without changing this file

arm = next(o for o in bpy.data.scenes.get('Sandveil', bpy.context.scene).objects if o.type == 'ARMATURE')
rest = {b.name: b.matrix_local.copy() for b in arm.data.bones}; up = {b.name: b.parent.name if b.parent else None for b in arm.data.bones}; at = {n: m.translation.copy() for n, m in rest.items()}
KEEP = [n for n in rest if not n.startswith(('coat', 'scarf', 'hair')) and '_leaf' not in n]
ON_SHEATH = ('pelvis', (0, 0, 1), (0, 0, -1), (-1, 0, 0), (1, 0, 0))      # Yuna's sword hand, unused here
tools = open(GAME + '/art/characters/yuna/moves/make_moves.py', encoding='utf-8').read(); exec(compile(tools[tools.index('X, Y, Z = V('):tools.index("HERE = os.path")], 'yuna/make_moves.py', 'exec'))
TAKES = HERE + '/recordings/'
def joined(k):
    """The stretch of a recorded walk or run that joins up with itself best."""
    path = TAKES + k['recording'] + '.bvh'; t = Take(path); keys = ['LeftFoot', 'RightFoot', 'LeftHand', 'RightHand', 'LeftLeg', 'RightLeg', 'Head']; h = t.at('Hips'); x = np.concatenate([t.at(q) - h for q in keys], 1); q = np.concatenate([x, np.gradient(x, axis=0) * t.fps * .12], 1); best = (9, 0, 0); lo, hi = k['span'] or (0, len(q) / t.fps)
    for n in range(int(k['cycle'][0] * t.fps), int(k['cycle'][1] * t.fps)):
        e = np.linalg.norm(q[:-n] - q[n:], axis=1); a0, a1 = max(3, int(lo * t.fps)), min(len(e) - 3, int(hi * t.fps) - n)
        if a1 > a0: i = a0 + int(np.argmin(e[a0:a1])); best = min(best, (float(e[i]), i, n))
    print('CHECK %s: from %.2f s, %.2f s long, joins within %.2f' % (k['recording'], best[1] / t.fps, best[2] / t.fps, best[0])); return path, best[1] / t.fps, best[2] / t.fps
def tame(r, k):      # his own way of holding head and back
    q = [r(i / 48) for i in range(48)]; r.level = {n: (np.mean([x[n] for x in q], 0), (0, 0, down), k['bob']) for n, down in zip(('neck_01', 'Head'), k['chin'])}; L = k.get('lean', 0); r.taste = {'spine_01': (1, L * .4), 'spine_02': (1, L * .7), 'spine_03': (1, L)}; return r
def lower(s, k):
    s['hips'] = (*s['hips'][:2], s['hips'][2] - k.get('sink', 0))
    if k.get('arms_out'):
        for n, g in (('_l', 1), ('_r', -1)): o = turn(Y, -g * k['arms_out']); s['arm' + n] = {key: tuple(o @ v for v in vs) for key, vs in s['arm' + n].items()}      # hands clear of the wide skirt
    return s
def going(k): r = tame(Recorded(*joined(k), True, k['stretch']), k); k.update(length=r.length, speed=r.speed); return lambda p: lower(r(p), k)

def ball_of(n, f):      # where the ball of a foot is, from (ankle, tilt, toes, out)
    return f[0] + turn(Z, (1 if n == '_l' else -1) * f[3]) @ pitch(f[1]) @ (at['ball' + n] - at['foot' + n])
def plant(r, N, around=False):
    """Feet that stand still in a recording stand perfectly still, on the ground, and nothing goes through it."""
    r.middle = np.zeros(3); r.fix = None; P = [r(min(i / N, .9999)) for i in range(N)]; fix = {}; dt = r.length / N
    for n in ('_l', '_r'):
        b = np.array([ball_of(n, q['foot' + n]) for q in P]); v = np.linalg.norm(np.gradient(b, axis=0), axis=1) / dt; down = (b[:, 2] < b[:, 2].min() + .05) & (v < .55); d = np.full((N, 3), np.nan); i = 0
        if around: down[:] = True
        while i < N:
            if down[i]:
                j = i
                while j < N and down[j]: j += 1
                if j - i >= 4: d[i:j] = np.r_[np.median(b[i:j, :2], 0), at['ball' + n].z] - b[i:j]
                i = j
            else: i += 1
        ok = np.nonzero(~np.isnan(d[:, 0]))[0]; d = np.stack([np.interp(np.arange(N), ok, d[ok, c]) for c in range(3)], 1)
        for i, q in enumerate(P):
            ankle, tilt, toes, out = q['foot' + n]; z = turn(Z, (1 if n == '_l' else -1) * out); heel = (ankle + z @ pitch(tilt) @ V((0, .055, -at['foot' + n].z))).z; tip = ball_of(n, q['foot' + n]).z - at['ball' + n].z; d[i, 2] = max(d[i, 2], -heel, -tip)
        fix[n] = d; print('CHECK foot%s: down for %.0f%%, moved at most %.3f m' % (n, 100 * down.mean(), np.abs(d).max()))
    r.fix = fix; return r
class Still:
    """Standing: feet that never move, and the loop closes."""
    def __init__(self, k): self.r = tame(plant(Recorded(TAKES + k['recording'] + '.bvh', k['start'], k['length'], False), 64, True), k)
    def __call__(self, p):
        s = self.r(min(p % 1, .9999)); q = self.r(0)
        for n in ('_l', '_r'): s['foot' + n] = (*[V(s['foot' + n][0]), 0, 0, q['foot' + n][3]],); s['foot' + n][0].z = at['foot' + n].z; b = ball_of(n, s['foot' + n]); s['foot' + n] = (s['foot' + n][0] + V((*(ball_of(n, (q['foot' + n][0], 0, 0, q['foot' + n][3])) - b).xy, 0)), 0, 0, q['foot' + n][3]); s['curl' + n] = LOOSE; s['knee' + n] = q['knee' + n]
        return s
def mix(a, b, w):
    if isinstance(a, dict): return {k: mix(a.get(k, b.get(k)), b.get(k, a.get(k)), w) for k in {**a, **b}}
    if isinstance(a, (tuple, list)): return tuple(mix(x, y, w) for x, y in zip(a, b))
    return a * (1 - w) + b * w
class Move:
    """Something done once: out of his stance, the recording, and back into it."""
    def __init__(self, k):
        self.k = k; r = Recorded(TAKES + k['recording'] + '.bvh', k['start'], k['length'], False); a, b = int(k['start'] * r.f), int((k['start'] + k['length']) * r.f); yaw = [math.atan2(*(r.G['Hips'][i] @ (0, -1, 0))[[0, 1]] * (1, -1)) for i in (*range(a, a + 20), *range(b - 20, b))]; face = np.array(M.Rotation(-float(np.mean(yaw)) + rad(k['turned']), 3, 'Z'))
        for n in r.t.names: r.P[n] = r.P[n] @ face.T; r.G[n] = face @ r.G[n]; r.drift[n] = np.eye(3)
        r.slip = (r.P['Hips'][a] - r.P['Hips'][b]) * (1, 1, 0); self.r = plant(r, max(30, int(k['length'] * 60)))
    def __call__(self, p):
        k = self.k; t = p * k['length']; s = lower(self.r(min(p, .9999)), k); base = stand(0); w = lambda late: smooth(late, k['into'] + late, t) * (1 - smooth(k['length'] - k['out'] - late, k['length'] - late, t))
        for n in ('_l', '_r'): s['curl' + n] = mix(LOOSE, (78, 84, 88, 90, 30), k['fists'])
        out = mix(base, s, w(0))
        for n, late in (('_l', 0), ('_r', .12)): q = w(late); f = mix(base['foot' + n], s['foot' + n], q); far = min(.05, (base['foot' + n][0] - s['foot' + n][0]).length * .35); out['foot' + n] = (f[0] + V((0, 0, 4 * q * (1 - q) * far)), *f[1:])
        return out
def once(name, k):
    MEMO.clear(); worst[0] = 0; m = Move(k); N = round(k['length'] * 40); made = [solve(m(i / N)) for i in range(N + 1)]; print('CHECK %s: leg reach %.3f' % (name, worst[0])); worst[0] = 0
    return dict(name=name, length=k['length'], loop=False, speed=0, poses=made, whole=[n for n in KEEP if n != 'root'], added=[], hips_too=True, settings=dict(when=['stand'], chance=0, after=0, looks=[]))
stand = Still(STAND); clips = []; asked = lambda n: ONLY is None or n in ONLY
if asked('Walk'): r = going(WALK); clips.append(loop('Walk', r, WALK, 40)); print('CHECK Walk speed %.3f' % WALK['speed'])
if asked('Run'): r = going(RUN); clips.append(loop('Run', r, RUN, 40)); print('CHECK Run speed %.3f' % RUN['speed'])
if asked('Stand'): clips.append(loop('Stand', stand, STAND, 64))
clips += [once(n, k) for n, k in ONCE.items() if asked(n)]
if ONLY is None:
    q = lambda m: [round(c, 5) for c in m.to_quaternion()]
    for c in clips: c['bones'] = {n: [q(R[n]) for R, _ in c['poses']] for n in KEEP}; c['hips'] = [[round(v, 5) for v in W['pelvis']] for _, W in c['poses']]; del c['poses']
    json.dump(clips, open(HERE + '/work/moves.json', 'w')); print('CHECK saved', [c['name'] for c in clips])
def clear(W, place, point, length, out, off):      # the same sum as _clear_of_legs in hair_sway.gd
    for n in ('_l', '_r') * 16:
        over = None
        for top, end in ((W['thigh' + n], W['calf' + n]), (W['calf' + n], W['foot' + n])):
            along = (end - top).normalized(); way = (-Z).rotation_difference(along) @ out
            if over is not None and way.dot(over) < 0: continue
            over = way
            for reach in (.35, .7, 1):
                spot = place + point * length * reach; t = min(max((spot - top).dot(along), 0), (end - top).length); away = spot - top - along * t; beside = (away - way * away.dot(way)).length / (off * 2.5)
                if beside < 1:
                    short = off * math.sqrt(1 - beside ** 4) - away.dot(way); e = min(max((beside - .8) / .2, 0), 1)
                    if short > 0: point = (spot + way * short * (1 - e * e * (3 - 2 * e)) - place).normalized()
    return point
def hung(R, W, world):      # skirt and sash as they hang in the game, without their swinging
    straight = {}
    for b in arm.data.bones:
        if not b.name.startswith(('coat', 'hair_tail')): continue
        p = b.parent; first = b.name.endswith('_1'); base = world[p.name] @ rest[p.name].inverted() @ rest[b.name]
        if first and b.name.startswith('coat'): q = R['pelvis'].to_quaternion().slerp(Q(), .5).to_matrix(); base = M.Translation(base.translation) @ (q @ rest[b.name].to_3x3()).to_4x4()
        if not first: base = M.Translation(base.translation) @ (straight[p.name] @ (rest[p.name].inverted() @ rest[b.name]).to_quaternion()).to_matrix().to_4x4()
        end = b.children[0].head_local if b.children else b.tail_local; way = base.to_3x3() @ (rest[b.name].inverted() @ end).normalized(); o = [c for c in arm.data.bones if c.name.rsplit('_', 1)[0] == b.name.rsplit('_', 1)[0]][-1].head_local; o = V((o.x, o.y, 0)).normalized(); f = (world['pelvis'] @ rest['pelvis'].inverted()).to_3x3() @ V((0, -1, 0)); o = M.Rotation(math.atan2(f.x, -f.y), 3, 'Z') @ o; new = clear(W, base.translation, way, (end - b.head_local).length, o, OFF_LEGS + (.04 if b.name.startswith('hair') else 0))
        straight[b.name] = base.to_quaternion().slerp((way.rotation_difference(new).to_matrix() @ base.to_3x3()).to_quaternion(), .5); world[b.name] = M.Translation(base.translation) @ (way.rotation_difference(new).to_matrix() @ base.to_3x3()).to_4x4()
if ONLY is not None:      # show them on him, one after another, 30 frames a second
    s = bpy.context.scene; s.render.fps = 30; arm.animation_data_clear(); f = 1; arm.data.pose_position = 'POSE'; spots = {}
    for b in arm.pose.bones: b.rotation_mode = 'QUATERNION'
    order = [b for b in arm.data.bones if b.name in KEEP]; loose = [b for b in arm.data.bones if b.name.startswith(('coat', 'hair_tail'))]
    for c in clips:
        n = max(1, round(c['length'] * 30)); spots[c['name']] = (f, f + n)
        for i in range(n + 1):
            R, W = c['poses'][round(i / n * (len(c['poses']) - 1))]; world = {b.name: M.Translation(W[b.name]) @ (R[b.name] @ rest[b.name].to_3x3()).to_4x4() for b in order}; hung(R, W, world)
            for b in order + loose:
                p = b.parent; local = (rest[p.name].inverted() @ rest[b.name]).inverted() @ (world[p.name].inverted() @ world[b.name]) if p else rest[b.name].inverted() @ world[b.name]; pb = arm.pose.bones[b.name]; pb.rotation_quaternion = local.to_quaternion(); pb.keyframe_insert('rotation_quaternion', frame=f + i)
                if b.name == 'pelvis': pb.location = local.translation; pb.keyframe_insert('location', frame=f + i)
        f += n + 1
    s.frame_start, s.frame_end = 1, f - 1; print('CHECK frames', spots)
