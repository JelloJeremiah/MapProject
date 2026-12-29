"""All of Jericho's own moves: how he walks, stands and runs, his jumps (jumps.py) and his small habits (habits.py). Run in Blender:
blender -b --factory-startup -P make_moves.py -- <game folder> <moves.json>
<godot> --headless --path . -s res://tools/save_clip.gd -- <moves.json> jericho
Add "only Summon" to the first command to make just the summoning reach (the second command then leaves the other moves alone).
Add "pictures <folder> <name> <name> ..." to the first command to draw some of them instead. Taste settings are at the top.
Recordings that are not in recordings/ yet are looked for in the folder MOCAP says."""
import bpy, math, json, sys, os
from math import sin, cos, pi, radians as rad
from mathutils import Vector as V, Matrix as M, Quaternion as Q
sys.path.append(os.path.dirname(os.path.abspath(__file__)))
GAME, OUT, *REST = sys.argv[sys.argv.index('--') + 1:]; BVH = os.environ.get('MOCAP', '')
WALK = dict(speed=1.55, length=1.0, stance=.60, lift=.065, sink=.052, bob=.014, sway=.022, turn=5, drop=4)
RUN = dict(recording='127_07', stretch=1.105, lean=-11, twist=1.25, arms=1.25, bounce=1.25, chin=(4, 0), bob=.4)      # a real run from an action scene. stretch: longer strides, so that it fits his running speed. lean: degrees added to the back (the runner bends far forward). twist, arms, bounce: how much livelier shoulders, arms and hips are than the runner's. chin: how far down his neck and head look, bob: how much of the runner's head movement to keep
STAND = dict(recording='77_02', start=.6, length=6.4, sway=.22, stir=.4)  # his own stance, stirred by a real person standing about: how much of their swaying and turning to keep
SUMMON = dict(recording='144_25', start=.2, length=1.75)    # someone reaching out loosely and letting the arm drop again: how he holds out his hand for the gun (scripts/gun_pose.gd)
LEAN_BACK, HUNCH = 5, 14                 # leaning back from the hips, rounded upper back
CHIN_UP, HEAD_TILT, HEAD_TURN = 5, 5, 7  # looking past everyone
POCKET = V((.205, -.030, .985))          # his left wrist at the mouth of the pocket, when standing straight
INTO = V((-.10, .10, -.95))              # the way the hand points into it

bpy.ops.wm.read_factory_settings(use_empty=True)
C = GAME.replace('\\', '/').rstrip('/') + '/characters/jericho/'
bpy.ops.import_scene.gltf(filepath=C + 'body.glb', bone_heuristic='BLENDER')
arm = next(o for o in bpy.data.objects if o.type == 'ARMATURE')
rest = {b.name: b.matrix_local.copy() for b in arm.data.bones}; up = {b.name: b.parent.name if b.parent else None for b in arm.data.bones}
at = {n: m.translation.copy() for n, m in rest.items()}
KEEP = [n for n in rest if not n.startswith(('coat', 'scarf')) and '_leaf' not in n]
X, Y, Z = V((1, 0, 0)), V((0, 1, 0)), V((0, 0, 1)); AHEAD = -Y
SPINE = ('spine_01', 'spine_02', 'spine_03', 'neck_01', 'Head'); FINGERS = ('index', 'middle', 'ring', 'pinky', 'thumb')
turn = lambda axis, deg: M.Rotation(rad(deg), 3, axis)
pitch = lambda deg: turn(X, deg)                              # positive leans forward
facing = lambda a: turn(Z, a[0]) @ turn(Y, a[1]) @ pitch(a[2])      # turned to his left, tilted to his left, leaning forward
wave = lambda p, peak=0.: cos(2 * pi * (p - peak))
def smooth(a, b, x): x = min(max((x - a) / (b - a), 0), 1); return x * x * x * (x * (6 * x - 15) + 10)
def frame(along, bend):
    a = along.normalized(); b = (bend - a * bend.dot(a)).normalized(); return M((a, b, a.cross(b))).transposed()
def two_bones(root, goal, l1, l2, bend):
    d = goal - root; L = min(d.length, (l1 + l2) * .9985); u = d.normalized(); b = (bend - u * bend.dot(u)).normalized()
    c = (l1 * l1 + L * L - l2 * l2) / (2 * l1 * L); return root + u * l1 * c + b * l1 * math.sqrt(max(1 - c * c, 0)), root + u * L, b
def through(keys, t):
    """A smooth way through [(time, numbers), ...] that slows at each turning point and never overshoots."""
    if t <= keys[0][0]: return list(keys[0][1])
    if t >= keys[-1][0]: return list(keys[-1][1])
    i = max(k for k in range(len(keys) - 1) if keys[k][0] <= t); out = []
    for c in range(len(keys[0][1])):
        x = [k[0] for k in keys]; y = [k[1][c] for k in keys]; d = [(y[k + 1] - y[k]) / (x[k + 1] - x[k]) for k in range(len(x) - 1)]
        def slope(k):
            if k in (0, len(x) - 1) or d[k - 1] * d[k] <= 0: return 0
            a, b = x[k] - x[k - 1], x[k + 1] - x[k]; return 3 * (a + b) / ((2 * b + a) / d[k - 1] + (b + 2 * a) / d[k])
        h = x[i + 1] - x[i]; f = (t - x[i]) / h
        out.append(y[i] * (2*f**3 - 3*f*f + 1) + slope(i) * h * (f**3 - 2*f*f + f) + y[i + 1] * (3*f*f - 2*f**3) + slope(i + 1) * h * (f**3 - f*f))
    return out
length = lambda a, b: (at[b] - at[a]).length
def old(a, b): return frame(at[b] - at[a], AHEAD).transposed()
def turned_about(q, axis):      # how far a turn goes around one axis
    q = q.to_quaternion(); return 2 * math.atan2(V((q.x, q.y, q.z)).dot(axis), q.w)
worst = [0]; MEMO = {}
def apart(a, b): g = a.to_quaternion().rotation_difference(b.to_quaternion()).angle; return min(g, 2 * pi - g)

def beside(f, n, share):
    """Brings a finger in beside the middle one. The body was shaped with its fingers fanned out."""
    if f in ('thumb', 'middle'): return M.Identity(3)
    a, b = (at[k + '_02' + n] - at[k + '_01' + n] for k in (f, 'middle')); across = (at['index_01' + n] - at['pinky_01' + n]).normalized(); flat = across.cross(b).normalized()
    a = a - flat * a.dot(flat); return M.Rotation(a.angle(b) * share * (1 if a.cross(b).dot(flat) > 0 else -1), 3, flat)

def solve(s):
    """From what he is doing (hips, back, feet, arms, fingers) to how far every bone is turned from rest, and where it is."""
    R = {'root': M.Identity(3)}; W = {'root': V()}
    def put(n, r): W[n] = W[up[n]] + R[up[n]] @ (at[n] - at[up[n]]); R[n] = r
    W['pelvis'] = at['pelvis'] + V(s['hips']); R['pelvis'] = facing(s['pelvis'])
    for n in SPINE: put(n, facing(s[n]))
    for g, n in ((1, '_l'), (-1, '_r')):
        put('thigh' + n, R['pelvis']); ankle, tilt, toes, out = s['foot' + n]; l1, l2 = length('thigh' + n, 'calf' + n), length('calf' + n, 'foot' + n)
        worst[0] = max(worst[0], (ankle - W['thigh' + n]).length / (l1 + l2)); front = AHEAD + X * g * (.16 + out / 60)
        knee, a, bent = two_bones(W['thigh' + n], ankle, l1, l2, s.get('knee' + n, front))
        R['thigh' + n] = frame(knee - W['thigh' + n], bent) @ frame(at['calf' + n] - at['thigh' + n], front).transposed()
        put('calf' + n, frame(a - knee, bent) @ frame(at['foot' + n] - at['calf' + n], front).transposed())
        put('foot' + n, turn(Z, g * out) @ pitch(tilt)); put('ball' + n, turn(Z, g * out) @ pitch(tilt - toes))
        do = s['arm' + n]; raised = s.get('shrug' + n, 0)
        for again in range(3):
            put('clavicle' + n, R['spine_03'] @ turn(Y, g * ((2 if g > 0 else 5) - raised))); put('upperarm' + n, R['spine_03'])
            if 'swing' in do: elbow = W['upperarm' + n] + do['swing'][0].normalized() * length('upperarm' + n, 'lowerarm' + n); break
            wrist, along, palm, toward = do['reach'](R, W); elbow, wrist, bent = two_bones(W['upperarm' + n], wrist, length('upperarm' + n, 'lowerarm' + n), length('lowerarm' + n, 'hand' + n), toward)
            rise = math.degrees(math.asin(max(-1, min(1, (elbow - W['upperarm' + n]).normalized().z)))); raised = s.get('shrug' + n, 0) + 24 * smooth(-50, 70, rise)
        if 'swing' in do:
            d1, d2, d3 = do['swing']; hinge = X - Y * g * .25; b1, b2, b3 = do.get('bends') or (d.cross(hinge) for d in (d1, d2, d3)); hand = frame(d3, b3) @ old('hand' + n, 'middle_01' + n)
        else:
            d1, d2 = elbow - W['upperarm' + n], wrist - elbow; b1 = b2 = -bent; thumb = palm.cross(along) * g; hand = frame(along, thumb) @ old('hand' + n, 'middle_01' + n)
        R['upperarm' + n] = frame(d1, b1) @ old('upperarm' + n, 'lowerarm' + n)
        f = frame(d2, b2) @ old('lowerarm' + n, 'hand' + n)
        # the forearm turns part of the way with the hand, so the wrist does not wring
        axis = (at['hand' + n] - at['lowerarm' + n]).normalized(); twist = turned_about(f.transposed() @ hand, axis); last = MEMO.get(n, 0); twist = last + (twist - last + pi) % (2 * pi) - pi; MEMO[n] = twist      # never the long way round between frames
        put('lowerarm' + n, f @ M.Rotation(twist * .6, 3, axis)); put('hand' + n, hand)
        across = (at['index_01' + n] - at['pinky_01' + n]).normalized() * -g
        for f_, c in zip(FINGERS, s['curl' + n]):
            for j in ('_01', '_02', '_03'):
                b = f_ + j + n; put(b, R[up[b]] @ (beside(f_, n, s.get('close' + n, 0)) if j == '_01' else M.Identity(3)) @ (turn(across, c) if f_ != 'thumb' else turn(((at[b] - at['hand' + n]).cross(at['middle_01' + n] - at['hand' + n])).normalized(), c)))
    for n in KEEP:
        if n not in R: put(n, R[up[n]])
    return R, W

def reaching(space, point, along, palm, toward):
    """A hand somewhere on the body. Places and directions are those of the resting figure, and move with that part of him."""
    return lambda R, W: (W[space] + R[space] @ (V(point) - at[space]), R[space] @ V(along), R[space] @ V(palm), R[space] @ V(toward))
IN_POCKET = dict(reach=reaching('pelvis', POCKET, INTO, (-1, .1, -.1), (.75, 1, 0)))
FIST = (62, 66, 70, 74, 10); LOOSE = (24, 34, 42, 48, 8)      # the game opens his hands about half way again (OpenHands), so these are twice what shows
way = lambda g, fwd, out: turn(X, -fwd) @ (turn(Y, -g * out) @ -Z)
def planted(n, where=(0, 0), tilt=0, out=0):
    """A foot on the ground, moved from where it rests: tilted up on its toes, or back on its heel."""
    ankle, ball = at['foot' + n], at['ball' + n]; g = 1 if n == '_l' else -1; go = V((*where, 0))
    pivot = V((ball.x, ball.y, 0)) if tilt > 0 else V((ankle.x, ankle.y + .045, 0)); r = turn(Z, g * out)
    flat = V((ankle.x, ankle.y, 0)); return flat + go + r @ (pivot - flat + pitch(tilt) @ (ankle - pivot)), tilt, max(tilt, 0), out

def stepping(k, n, p, touch, rise, land, swing):
    """A foot in a walk or run. On the ground its point of contact never slides."""
    stride = k['speed'] * k['length']; S = k['stance']
    def down(q):
        a = land * (1 - smooth(0, .11, q)) + rise * smooth(S * .5, S * 1.12, q); f = planted(n, (0, touch + stride * q), a); return f[0], a, max(a, 0)
    if p <= S: return (*down(p), 0)
    f = (p - S) / (1 - S); h = 1e-3; gap = 1 - S
    (a0, r0, t0), (a1, r1, _) = down(S), down(0); v0, v1 = (a0 - down(S - h)[0]) / h * gap, (down(h)[0] - a1) / h * gap; w0, w1 = (r0 - down(S - h)[1]) / h * gap, (down(h)[1] - r1) / h * gap
    pts = [(0, a0, r0)] + [(q, at['foot' + n] + V((0, y, z)), r) for q, y, z, r in swing] + [(1, a1, r1)]
    def slope(i, c):
        if i == 0: return (v0, w0)[c]
        if i == len(pts) - 1: return (v1, w1)[c]
        return (pts[i + 1][c + 1] - pts[i - 1][c + 1]) / (pts[i + 1][0] - pts[i - 1][0])
    i = max(j for j in range(len(pts) - 1) if pts[j][0] <= f); d = pts[i + 1][0] - pts[i][0]; u = (f - pts[i][0]) / d
    a, r = (pts[i][c + 1] * (2*u**3 - 3*u*u + 1) + slope(i, c) * d * (u**3 - 2*u*u + u) + pts[i + 1][c + 1] * (3*u*u - 2*u**3) + slope(i + 1, c) * d * (u**3 - u*u) for c in (0, 1))
    a = a + V((0, 0, k.get('lift', 0) * sin(pi * f) ** 2)); return a, r, t0 * (1 - smooth(0, .45, f)), 0

def walk(p):
    k = WALK; calm = 1.6 * cos(4 * pi * (p - .12)); T, D = k['turn'], k['drop']; s = {}
    s['hips'] = (k['sway'] * wave(p, .31), -.012, -k['sink'] - k['bob'] * cos(4 * pi * (p - .07))); s['pelvis'] = (-T * wave(p, .02), D * wave(p, .24), -5)
    for n, bend, share in (('spine_01', -LEAN_BACK, .35), ('spine_02', -LEAN_BACK + HUNCH * .35, .75), ('spine_03', -LEAN_BACK + HUNCH + calm, 1.)):
        s[n] = (T * wave(p, .05) * (1.9 * share - 1), D * wave(p, .24) * (1 - 1.3 * share), bend)
    s['neck_01'] = (HEAD_TURN * .4, 0, HUNCH + 1 + calm * .5); s['Head'] = (HEAD_TURN, HEAD_TILT + .8 * wave(p, .35), -CHIN_UP + calm * .4)
    for n, q in (('_l', p), ('_r', (p + .5) % 1)): s['foot' + n] = stepping(k, n, q, -k['speed'] * k['length'] * k['stance'] / 2 + .045, 66, -17, [])
    f1 = 1 + 15 * wave(p, .04); f2 = f1 + 16 + 5 * wave(p, .13); f3 = f2 + 4 + 5 * wave(p, .22)
    s['arm_r'] = dict(swing=(way(-1, f1, 13), way(-1, f2, 9), way(-1, f3, 5))); s['curl_r'] = LOOSE; s['close_r'] = 1.4; s['arm_l'] = IN_POCKET; s['curl_l'] = FIST
    return s

def loop(name, pose, k, frames):
    MEMO.clear(); made = [solve(pose(i / frames)) for i in range(frames + 1)]
    big = max((max((apart(made[i][0][n], made[i + 1][0][n]), n) for n in KEEP)) for i in range(frames))
    print('CHECK %s: leg reach %.3f (about 1 at most), fastest turn %.0f degrees a second, %s' % (name, worst[0], math.degrees(big[0]) * frames / k['length'], big[1])); worst[0] = 0
    return dict(name=name, length=k['length'], loop=True, speed=k.get('speed', 0), poses=made)

import numpy as np
from mocap import Take
def power(r, share):       # part of a turn
    q = Q(M(r.tolist()).to_quaternion()); q = -q if q.w < 0 else q; return np.array(Q((1, 0, 0, 0)).slerp(q, share).to_matrix())
class Recorded:
    """A piece of a recording, made to loop, as a pose for solve(). Runs start as the left foot lands, and feet on the ground never slide."""
    def __init__(self, path, start, length, going=True, stretch=1, leap=False):
        t = Take(path); self.stretch = stretch; self.leap = leap; self.t = t; self.length = length; self.start = start; f = t.fps; a, b = int(start * f), int((start + length) * f); h = t.at('Hips')
        if going or leap: d = h[b] - h[a]
        else: d = -np.mean([t.turned('Hips')[i] @ (0, 1, 0) for i in range(a, b, 10)], 0)
        self.speed = float(np.hypot(*d[:2])) / length * stretch if going else 0
        self.face = np.array(M.Rotation(-math.atan2(d[1], d[0]) - pi / 2, 3, 'Z'))      # so that he goes straight ahead
        self.P = {n: (t.at(n) - h[a] * (1, 1, 0)) @ self.face.T for n in t.names}; self.G = {n: self.face @ t.turned(n) for n in t.names}
        self.a, self.f, self.n = a, f, len(h); self.floor = min(np.percentile(self.P[k + 'Foot'][a:b, 2], 4) for k in ('Left', 'Right'))
        self.drift = {n: self.G[n][a] @ self.G[n][b].T for n in t.names}; self.slip = self.P['Hips'][a] - self.P['Hips'][b]; self.phase = 0; self.fix = None; self.taste = {}; self.level = {}; self.usual = {}; self.arms = self.bounce = 1
        if leap: self.drift = {n: np.eye(3) for n in t.names}
        if going: self.hold_feet()
    def pick(self, n, p):
        x = min(self.a + p * self.length * self.f, self.n - 1.001); i = int(x); u = x - i
        g0, g1 = self.G[n][i], self.G[n][i + 1]; g = g0 @ power(g0.T @ g1, u); pos = self.P[n][i] * (1 - u) + self.P[n][i + 1] * u
        return (g if self.leap else power(self.drift[n], p) @ g), pos
    def hold_feet(self, N=96):
        """Works out how far to move each foot so that it stays put while it carries him."""
        poses = [self(i / N) for i in range(N)]; self.middle = np.mean([q['hips'] for q in poses], 0) * (1, 1, 0) + (0, .02, 0); step = self.speed * self.length / N; fix = {}; starts = {}
        for n in ('_l', '_r'):
            def turned(q): _, tilt, toes, out = q['foot' + n]; z = turn(Z, (1 if n == '_l' else -1) * out); return z @ pitch(tilt), z @ pitch(tilt - toes)
            ball = np.array([q['foot' + n][0] + turned(q)[0] @ (at['ball' + n] - at['foot' + n]) for q in poses]); v = (np.roll(ball[:, 1], -2) - np.roll(ball[:, 1], 2)) / 4
            down = (ball[:, 2] < ball[:, 2].min() + .035) & (np.abs(v - step) < step * .45); runs = []
            for i in range(N):
                if down[i] and not down[i - 1]:
                    k = 0
                    while down[(i + k) % N]: k += 1
                    runs.append((k, i))
            k, i0 = max(runs); on = [(i0 + j) % N for j in range(k)]; mid = np.median([ball[i, 1] - step * j for j, i in enumerate(on)]); x = np.median(ball[on, 0]); d = np.zeros((N, 3))
            for j, i in enumerate(on): d[i] = (x - ball[i, 0], mid + step * j - ball[i, 1], at['ball' + n].z - ball[i, 2])
            first, last = d[on[0]].copy(), d[on[-1]].copy()
            for j in range(N - k): u = smooth(0, 1, (j + 1) / (N - k + 1)); d[(on[-1] + 1 + j) % N] = last * (1 - u) + first * u
            for i, q in enumerate(poses):      # heel, sole and toes stay above the ground
                a, b = turned(q); ankle = q['foot' + n][0] + V(d[i]); low = min((ankle + a @ V((0, .055, -at['foot' + n].z))).z, (ankle + a @ (V((at['ball' + n].x, at['ball' + n].y, 0)) - at['foot' + n])).z, (ankle + a @ (at['ball' + n] - at['foot' + n]) + b @ V((0, -.06, -at['ball' + n].z))).z)
                d[i, 2] += max(0, -low)
            soft = np.array([.25, .5, .25]); d[:, 2] = sum(np.roll(d[:, 2], o - 1) * soft[o] for o in range(3)); fix[n] = d; starts[n] = i0 / N; print('CHECK foot%s: down for %.0f%% of the run, moved at most %.3f m' % (n, 100 * k / N, np.abs(d).max()))
        self.fix = fix; self.phase = starts['_l']
    def __call__(self, p):
        p = p if self.leap else (p + self.phase) % 1; s = {}; G = {}; H = self.pick('Hips', p)[1]
        for n in self.t.names: G[n] = M(self.pick(n, p)[0].tolist())
        def angles(m): e = m.to_euler('XYZ'); return (math.degrees(e.z), math.degrees(e.y), math.degrees(e.x))
        for n, src in (('pelvis', 'Hips'), ('spine_01', 'LowerBack'), ('spine_02', 'Spine'), ('spine_03', 'Spine1'), ('neck_01', 'Neck1'), ('Head', 'Head')): s[n] = angles(G[src])
        for n, (yaw, lean) in self.taste.items(): s[n] = (s[n][0] * yaw, s[n][1], s[n][2] + lean)
        for n, (usual, wanted, keep) in self.level.items(): s[n] = tuple(float(w + (x - u) * keep) for x, u, w in zip(s[n], usual, wanted))
        off = H + self.slip * p - (self.middle if self.fix else 0)
        thigh_z = np.mean([self.pick(k + 'UpLeg', p)[1][2] for k in ('Left', 'Right')]) - self.floor - (at['thigh_l'].z - at['foot_l'].z)
        s['hips'] = (off[0], off[1], thigh_z) if not self.leap else (0, 0, 0)
        if 'hips' in self.usual: s['hips'] = (*off[:2], self.usual['hips'][2] + (thigh_z - self.usual['hips'][2]) * self.bounce)
        pel = at['pelvis'] + V(s['hips'])
        for k, n, g in (('Left', '_l', 1), ('Right', '_r', -1)):
            hipj = pel + facing(s['pelvis']) @ (at['thigh' + n] - at['pelvis']); knee, foot_ = G[k + 'UpLeg'], G[k + 'Leg']
            down = lambda a_, b_: at[b_] - at[a_]
            straight = lambda a_, b_: V((0, 0, -down(a_, b_).length))
            ankle = hipj + knee @ straight('thigh' + n, 'calf' + n) + foot_ @ straight('calf' + n, 'foot' + n)
            aside = G[k + 'Foot'] @ X; yaw = math.atan2(aside.y, aside.x); out = math.degrees(yaw) * g; ahead = M.Rotation(-yaw, 3, 'Z') @ G[k + 'Foot'] @ AHEAD; tilt = -math.degrees(math.atan2(ahead.z, -ahead.y))
            ankle.y = hipj.y + (ankle.y - hipj.y) * self.stretch
            if self.fix: t = p * len(self.fix[n]); i = int(t); q = self.fix[n]; ankle = ankle + V(q[i % len(q)] * (1 - t + i) + q[(i + 1) % len(q)] * (t - i))
            low = 1 - smooth(.02, .14, (ankle + turn(Z, g * out) @ pitch(tilt) @ (at['ball' + n] - at['foot' + n])).z - at['ball' + n].z)
            s['foot' + n] = (ankle, tilt, max(tilt, 0) * (.3 + .7 * low), out); s['knee' + n] = knee @ AHEAD * .35 + AHEAD * .65      # knees that swing out look clumsy on him
            u, l, h = G[k + 'Arm'], G[k + 'ForeArm'], G[k + 'Hand']; side = X * g
            swing = [u @ side, l @ side, h @ side]
            if 'arm' + n in self.usual: swing = [(m + (d - m) * self.arms).normalized() for d, m in zip(swing, self.usual['arm' + n])]
            s['arm' + n] = dict(swing=swing, bends=(u @ AHEAD, l @ AHEAD, h @ AHEAD)); s['curl' + n] = LOOSE if not self.speed else (58, 64, 70, 76, 12); s['close' + n] = 1.4
        return s
    def livelier(self, arms, bounce, N=48):
        """Wider swings of the arms and more spring in the hips than the runner had."""
        q = [self(i / N) for i in range(N)]; self.usual = {'arm' + n: [sum((x['arm' + n]['swing'][j] for x in q), V()) / N for j in range(3)] for n in ('_l', '_r')}
        self.usual['hips'] = np.mean([x['hips'] for x in q], 0); self.arms, self.bounce = arms, bounce
def cycle(path, shortest=.55, longest=1.0):
    """The stretch of a recorded run that joins up with itself best."""
    t = Take(path); keys = ['LeftFoot', 'RightFoot', 'LeftHand', 'RightHand', 'LeftLeg', 'RightLeg', 'Head']; h = t.at('Hips'); x = np.concatenate([t.at(k) - h for k in keys], 1); v = np.gradient(x, axis=0) * t.fps * .12; q = np.concatenate([x, v], 1); best = (9, 0, 0)
    for n in range(int(shortest * t.fps), int(longest * t.fps)):
        for a in range(3, len(q) - n - 3, 2):
            e = float(np.linalg.norm(q[a] - q[a + n])); best = min(best, (e, a, n))
    return best[1] / t.fps, best[2] / t.fps, best[0]

HERE = os.path.dirname(os.path.abspath(__file__)) + '/recordings/'
def recorded_run():
    r = Recorded(HERE + RUN['recording'] + '.bvh', *cycle(HERE + RUN['recording'] + '.bvh')[:2], stretch=RUN['stretch']); L = RUN['lean']; r.livelier(RUN['arms'], RUN['bounce'])
    q = [r(i / 48) for i in range(48)]; r.level = {n: (np.mean([x[n] for x in q], 0), (0, 0, down), RUN['bob']) for n, down in zip(('neck_01', 'Head'), RUN['chin'])}
    r.taste = {'spine_01': (1, L * .4), 'spine_02': (1, L * .7), 'spine_03': (RUN['twist'], L)}; return r
class Stand:
    """All his weight on the right leg, the other foot parked ahead, breathing slowly. The small swaying and stirring is a real person's."""
    def __init__(self):
        self.r = Recorded(HERE + STAND['recording'] + '.bvh', STAND['start'], STAND['length'], False); q = [self.r(i / 64) for i in range(64)]; keys = ('hips', 'pelvis') + SPINE
        a = {k: np.array([x[k] for x in q]) for k in keys}; soft = lambda v: np.real(np.fft.ifft(np.fft.fft(v, axis=0) * np.array([1 if min(i, 64 - i) <= 5 else 0 for i in range(64)])[:, None], axis=0)); self.stir = {k: soft(v - v.mean(0)) for k, v in a.items()}
    def __call__(self, p):
        b = .5 - .5 * cos(4 * pi * p); t = (p % 1) * 64; i = int(t); s = {}
        go = {k: (v[i] * (1 - t + i) + v[(i + 1) % 64] * (t - i)) * (STAND['sway'] if k == 'hips' else STAND['stir']) for k, v in self.stir.items()}
        def add(k, *v): s[k] = tuple(float(x + y) for x, y in zip(v, go[k] * ((1, 1, .3) if k == 'hips' else 1)))
        add('hips', -.048, .004, -.024); add('pelvis', -5, -5.5, -5); add('spine_01', -3, -2.5, -6); add('spine_02', -1, 1, -1 - .8 * b); add('spine_03', 1, 3, 9 - 1.6 * b); add('neck_01', 4, 1.5, 15 - .5 * b); add('Head', 9, -4, -5 + .5 * b)
        s['foot_r'] = planted('_r', (-.004, .012), 0, 4); s['foot_l'] = planted('_l', (.045, -.105), 0, 14)
        s['shrug_l'] = s['shrug_r'] = 1.2 * b; s['arm_l'] = IN_POCKET; s['curl_l'] = FIST
        # the right arm simply hangs: elbow under the shoulder, forearm a little ahead, wrist loose, thumb turned in. It trails behind his swaying.
        w, y = go['hips'][0] * 120, go['spine_03'][0] * .8; palm = lambda a: turn(Z, a) @ AHEAD
        s['arm_r'] = dict(swing=(way(-1, 1 + y, 10 - w), way(-1, 13 + y, 5 - w), way(-1, 19 + y, -1)), bends=(palm(8), palm(18), palm(30))); s['curl_r'] = LOOSE; s['close_r'] = 1.4
        return s
stand = Stand(); run = recorded_run(); RUN.update(length=run.length, speed=run.speed)

from jumps import JUMPS, ARMS, KEEP_ARMS
def jump(name, h):
    """A recorded leap, from pushing off to the landing foot touching down. The game moves him through the air, so here his hips stay where they are."""
    T = h['length']; r = Recorded(HERE + h['recording'] + '.bvh' if not BVH or os.path.exists(HERE + h['recording'] + '.bvh') else f"{BVH}/{h['recording']}.bvh", h['start'], h['taken'], False, leap=True); N = 36; MEMO.clear()
    q = [r(i / N) for i in range(N + 1)]; low = [min(s['foot' + n][0].z - at['foot' + n].z for n in ('_l', '_r')) for s in q]; r.taste = {n: (1, h.get('lean', 0) * k) for n, k in zip(SPINE[:3], (.4, .7, 1))}
    mean = {n: np.mean([s[n] for s in q], 0) for n in ('neck_01', 'Head')}; r.level = {n: (mean[n], (0, 0, c), .4) for n, c in zip(('neck_01', 'Head'), h.get('chin', (3, 1)))}
    first = '_l' if q[N // 3]['foot_l'][0].y < q[N // 3]['foot_r'][0].y else '_r'; made = []      # the leading leg
    def led(s, n, t):
        g = 1 if n == '_l' else -1; f1, out, f2, f3 = through(ARMS[h['arms']]['behind' if n == first else 'ahead'], t); was = s['arm' + n]; hinge = X - Y * g * .25
        go = [facing((s['spine_03'][0], 0, s['spine_03'][2] * .5)) @ way(g, f, o) for f, o in ((f1, out), (f2, out * .3), (f3, out * .1))]
        s['arm' + n] = dict(swing=[(d * (1 - KEEP_ARMS) + V(w).normalized() * KEEP_ARMS).normalized() for d, w in zip(go, was['swing'])]); s['curl' + n] = (58, 64, 70, 76, 12)
    for i in range(N + 1):
        t = i / N; s = r(t); drop = -low[0] * (1 - smooth(0, .3, t)) - low[-1] * smooth(.6, 1, t); drop = max(min(drop, .02), -.3); s['hips'] = (0, 0, drop)
        for n in ('_l', '_r'): a, *rest_ = s['foot' + n]; s['foot' + n] = (a + V((0, 0, drop)), *rest_); led(s, n, t)
        made.append(solve(s))
    print('CHECK jump %s: leg reach %.3f, feet at %.2f and %.2f' % (name, worst[0], low[0], low[-1])); worst[0] = 0
    return dict(name=name, length=T, loop=False, jump=True, speed=0, poses=made, whole=KEEP, added=[], hips_too=True, settings=dict(when=h['when']))

from habits import HABITS
def habit(name, h):
    """One small habit on top of his stance. Only the parts it uses are saved."""
    T = h['length']; n_frames = round(T * 24); made = []; basis = stand(0); MEMO.clear(); base = solve(basis)
    R0, W0 = base; turned = R0['spine_03'].transposed(); here = lambda b: tuple(at['spine_03'] + turned @ (W0[b] - W0['spine_03']))
    along = R0['hand_r'] @ (at['middle_01_r'] - at['hand_r']).normalized(); thumb = R0['hand_r'] @ AHEAD; thumb = (thumb - along * thumb.dot(along)).normalized(); line = (W0['hand_r'] - W0['upperarm_r']).normalized(); bend = W0['lowerarm_r'] - W0['upperarm_r']; bend = bend - line * bend.dot(line)
    neutral = dict(L=(('pelvis', POCKET, INTO, (-1, .1, -.1), (.75, 1, 0)), FIST), R=(('spine_03', here('hand_r'), tuple(turned @ along), tuple(turned @ -along.cross(thumb)), tuple(turned @ bend)), LOOSE))
    def track(key, size): return [(0, (0,) * size)] + h[key] + [(T, (0,) * size)]
    MEMO.clear()
    for i in range(n_frames + 1):
        t = T * i / n_frames; s = dict(basis)
        chest, head = (through(track(k, 3), t) if k in h else (0, 0, 0) for k in ('chest', 'head'))
        for n, c, d in zip(SPINE, (.3, .65, 1, 1, 1), (0, 0, 0, .45, 1)): s[n] = tuple(b + c * x + d * y for b, x, y in zip(basis[n], chest, head))
        if 'shrug' in h: a = through(track('shrug', 2), t); s['shrug_l'], s['shrug_r'] = a
        if 'hips' in h: a = through(track('hips', 6), t); s['hips'] = tuple(b + x for b, x in zip(basis['hips'], a[:3])); s['pelvis'] = tuple(b + x for b, x in zip(basis['pelvis'], a[3:]))
        for side, n in (('foot_l', '_l'), ('foot_r', '_r')):
            if side in h:       # ahead or aside, height, tilt, turned out
                x, y, z, tilt, out = through(track(side, 5), t); spot = dict(foot_l=(.045, -.105, 14), foot_r=(-.004, .012, 4))[side]
                a = planted(n, (spot[0] + x, spot[1] + y), tilt, spot[2] + out); s[side] = (a[0] + V((0, 0, z)), a[1], a[2] * (1 if z < .01 else .4), a[3])
        for side, n in (('L', '_l'), ('R', '_r')):
            if side not in h: continue
            keys = [(0, *neutral[side])] + [(k[0], k[1:6], k[6]) for k in h[side]] + [(T, *neutral[side])]
            s['curl' + n] = through([(k[0], k[2]) for k in keys], t)
            def hand(R, W, keys=keys, t=t):
                all_ = [reaching(*k[1])(R, W) for k in keys]; v = through([(k[0], [c for q in a[:3] for c in q.normalized()] if 0 else [*a[0], *a[1].normalized(), *a[2].normalized(), *a[3].normalized()]) for k, a in zip(keys, all_)], t)
                return V(v[:3]), V(v[3:6]), V(v[6:9]), V(v[9:12])
            s['arm' + n] = dict(reach=hand)
        made.append(solve(s))
    hands = lambda n: [b for b in KEEP if b.endswith(n) and b[:-2].split('_')[0] in ('clavicle', 'upperarm', 'lowerarm', 'hand') + FINGERS]
    whole = (hands('_l') if 'L' in h else []) + (hands('_r') if 'R' in h else []); legs = any(k in h for k in ('hips', 'foot_l', 'foot_r'))
    if legs: whole += ['pelvis'] + [b + n for b in ('thigh', 'calf', 'foot', 'ball') for n in ('_l', '_r')]
    added = [n for n in SPINE if 'chest' in h or 'head' in h] + [c for c, k in (('clavicle_l', 'L'), ('clavicle_r', 'R')) if 'shrug' in h and k not in h]
    if legs and 'spine_01' not in added: added.append('spine_01')
    fast = max((max((apart(made[i][0][n], made[i + 1][0][n]), n, round(i * T / n_frames, 2)) for n in whole or added)) for i in range(n_frames)); far = worst[0]; worst[0] = 0
    print('CHECK %s: reach %.3f, fastest turn %.0f degrees a second, %s at %.2f s' % (name, far, math.degrees(fast[0]) * n_frames / T, *fast[1:]))
    return dict(name=name, length=T, loop=False, speed=0, poses=made, whole=whole, added=added, base=base, hips_too=legs, settings={k: h[k] for k in ('when', 'after', 'chance', 'looks') if k in h})

def gesture(name, k):
    """A recorded reach of the right arm, on top of whatever he does. His back and head turn along with it."""
    r = Recorded(HERE + k['recording'] + '.bvh', k['start'], k['length'], False); n = round(k['length'] * 30); MEMO.clear(); made = [solve(r(i / n)) for i in range(n + 1)]
    return dict(name=name, length=k['length'], loop=False, move=True, speed=0, poses=made, whole=[b + '_r' for b in ('clavicle', 'upperarm', 'lowerarm', 'hand')], added=list(SPINE), base=made[0], hips_too=False, settings={})

want = REST[2:] if REST[:1] == ['pictures'] else None; 
TRY = [w for w in want or [] if w.startswith('try:')]      # try:09_01 or try:40_10:5:8 (seconds in, seconds long) draws a recording as it is
clips = [loop('Walk', walk, WALK, 30), loop('Stand', stand, STAND, 64), loop('Run', run, RUN, 40)] if not want or {'Walk', 'Stand', 'Run'} & set(want) else []
clips = [c for c in clips if not want or c['name'] in want] + [habit(n, h) for n, h in HABITS.items() if not want or n in want] + [jump(n, h) for n, h in JUMPS.items() if not want or n in want]
only = REST[1:] if REST[:1] == ['only'] else None
if only: clips = [c for c in clips if c['name'] in only]
if 'Summon' in (only or want or ['Summon']): clips.append(gesture('Summon', SUMMON))
for w in TRY:
    _, n, *span = w.split(':'); f = f'{BVH}/{n}.bvh'
    if span: R_ = Recorded(f, float(span[0]), float(span[1]), False)
    else: c0, c1, e = cycle(f); R_ = Recorded(f, c0, c1); print('CHECK %s: from %.2f s, %.2f s long, joins within %.2f, %.2f m/s' % (n, c0, c1, e, R_.speed))
    clips.append(loop(n, R_, dict(length=R_.length, speed=R_.speed), max(12, int(R_.length * (40 if not span else 6)))))
if not want:
    q = lambda m: [round(c, 5) for c in m.to_quaternion()]
    for c in clips:
        c['bones'] = {n: [q(R[n]) for R, _ in c['poses']] for n in KEEP}; c['hips'] = [[round(v, 5) for v in W['pelvis']] for _, W in c['poses']]; del c['poses']
        if 'base' in c: c['base'] = {n: q(c['base'][0][n]) for n in KEEP}
    json.dump(clips, open(OUT, 'w')); sys.exit()

s = bpy.context.scene; s.render.engine = 'BLENDER_WORKBENCH'; s.display.shading.color_type = 'TEXTURE'; s.world = bpy.data.worlds.new('w'); s.render.resolution_x, s.render.resolution_y = 260, 400
for o in [o for o in bpy.data.objects if o.type == 'MESH']:
    if o.name.startswith('Ico'): o.hide_render = True
    for m in o.data.materials:
        t = m.node_tree.nodes.new('ShaderNodeTexImage'); t.image = bpy.data.images.load(C + (m.name.split('_')[-1] if m.name.startswith('Face') else 'paint') + '.png', check_existing=True); m.node_tree.nodes.active = t
cam = bpy.data.objects.new('cam', bpy.data.cameras.new('cam')); s.collection.objects.link(cam); s.camera = cam; cam.data.type = 'ORTHO'
for c in clips:
    close = 'whole' in c and not c['hips_too']; cam.data.ortho_scale = 1.25 if close else 2.15; mid = V((0, 0, 1.42 if close else .97)); count = 8
    for i in range(count):
        R, W = c['poses'][round((len(c['poses']) - 1) * ((i + .5) / count if 'whole' in c else i / count))]
        for b in arm.data.bones:
            if b.name in R: arm.pose.bones[b.name].matrix = M.Translation(W[b.name]) @ (R[b.name] @ rest[b.name].to_3x3()).to_4x4(); bpy.context.view_layer.update()
        for k, d in enumerate(((0, -1), (1, 0) if 'whole' not in c else (.8, -.6) if 'R' not in c['whole'][0:1] and 'hand_l' in c['whole'] else (-.8, -.6))):
            cam.location = mid + V((d[0] * 5, d[1] * 5, 0)); cam.rotation_euler = (mid - cam.location).to_track_quat('-Z', 'Y').to_euler(); s.render.filepath = f'{REST[1]}/{c["name"]}_{k}_{i}.png'; bpy.ops.render.render(write_still=True)
