"""All of Jericho's own moves: how he walks, stands and runs, and his small habits (habits.py). Run in Blender:
blender -b --factory-startup -P make_moves.py -- <game folder> <moves.json>
<godot> --headless --path . -s res://tools/save_clip.gd -- <moves.json> jericho
Add "pictures <folder> <name> <name> ..." to the first command to draw some of them instead. Taste settings are at the top."""
import bpy, math, json, sys, os
from math import sin, cos, pi, radians as rad
from mathutils import Vector as V, Matrix as M, Quaternion as Q
sys.path.append(os.path.dirname(os.path.abspath(__file__)))
GAME, OUT, *REST = sys.argv[sys.argv.index('--') + 1:]
WALK = dict(speed=1.55, length=1.0, stance=.60, lift=.065, sink=.052, bob=.014, sway=.022, turn=5, drop=4)
RUN = dict(speed=4.8, length=.74, stance=.235, sink=.095, bob=.036, sway=.010, turn=9, drop=3)
STAND = dict(length=6.4)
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

def solve(s):
    """From what he is doing (hips, back, feet, arms, fingers) to how far every bone is turned from rest, and where it is."""
    R = {'root': M.Identity(3)}; W = {'root': V()}
    def put(n, r): W[n] = W[up[n]] + R[up[n]] @ (at[n] - at[up[n]]); R[n] = r
    W['pelvis'] = at['pelvis'] + V(s['hips']); R['pelvis'] = facing(s['pelvis'])
    for n in SPINE: put(n, facing(s[n]))
    for g, n in ((1, '_l'), (-1, '_r')):
        put('thigh' + n, R['pelvis']); ankle, tilt, toes, out = s['foot' + n]; l1, l2 = length('thigh' + n, 'calf' + n), length('calf' + n, 'foot' + n)
        worst[0] = max(worst[0], (ankle - W['thigh' + n]).length / (l1 + l2)); front = AHEAD + X * g * (.16 + out / 60)
        knee, a, bent = two_bones(W['thigh' + n], ankle, l1, l2, front)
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
            d1, d2, d3 = do['swing']; hinge = X - Y * g * .25; b1, b2, b3 = (d.cross(hinge) for d in (d1, d2, d3)); hand = frame(d3, b3) @ old('hand' + n, 'middle_01' + n)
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
                b = f_ + j + n; put(b, R[up[b]] @ (turn(across, c) if f_ != 'thumb' else turn(((at[b] - at['hand' + n]).cross(at['middle_01' + n] - at['hand' + n])).normalized(), c)))
    for n in KEEP:
        if n not in R: put(n, R[up[n]])
    return R, W

def reaching(space, point, along, palm, toward):
    """A hand somewhere on the body. Places and directions are those of the resting figure, and move with that part of him."""
    return lambda R, W: (W[space] + R[space] @ (V(point) - at[space]), R[space] @ V(along), R[space] @ V(palm), R[space] @ V(toward))
IN_POCKET = dict(reach=reaching('pelvis', POCKET, INTO, (-1, .1, -.1), (.75, 1, 0)))
FIST = (62, 66, 70, 74, 10); LOOSE = (14, 17, 20, 23, 6)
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
    s['arm_r'] = dict(swing=(way(-1, f1, 13), way(-1, f2, 9), way(-1, f3, 5))); s['curl_r'] = LOOSE; s['arm_l'] = IN_POCKET; s['curl_l'] = FIST
    return s

def run(p):
    """A long, loose lope: hands low, chin up, as if it were beneath him."""
    k = RUN; beat = cos(4 * pi * (p - .10)); T, D = k['turn'], k['drop']; s = {}
    s['hips'] = (k['sway'] * wave(p, .125), -.02, -k['sink'] - k['bob'] * cos(4 * pi * (p - .125))); s['pelvis'] = (-T * wave(p, .02), D * wave(p, .125), 7)
    for n, bend, share in (('spine_01', 8, .3), ('spine_02', 11, .7), ('spine_03', 15 + 2 * beat, 1.)): s[n] = (T * wave(p, .03) * (2.1 * share - 1), D * wave(p, .125) * (1 - 1.4 * share), bend)
    s['neck_01'] = (0, 0, 10 + beat); s['Head'] = (0, 2 + 1.2 * wave(p, .2), -4 + 1.5 * beat)
    for n, q in (('_l', p), ('_r', (p + .5) % 1)):
        s['foot' + n] = stepping(k, n, q, -.36, 62, -4, [(.30, .40, .34, 88), (.56, -.04, .33, 48), (.80, -.42, .19, 2)])
        g = 1 if n == '_l' else -1; o = p + (.5 if g > 0 else 0); f1 = -17 + 31 * wave(o, .03); f2 = f1 + 45 + 13 * wave(o, .07); f3 = f2 - 4 + 7 * wave(o, .16); fore = wave(o, .05)
        s['arm' + n] = dict(swing=(way(g, f1, 17), way(g, f2, 9 - 17 * fore), way(g, f3, 4 - 15 * fore))); s['curl' + n] = (28, 34, 40, 46, 10)
    return s

def stand(p):
    """All his weight on the right leg, the other foot parked ahead, breathing slowly."""
    b = .5 - .5 * cos(4 * pi * p); w = sin(2 * pi * p); s = {}
    s['hips'] = (-.048 + .005 * w, .004, -.022 - .002 * w); s['pelvis'] = (-5, -5.5 - .5 * w, -5)
    s['spine_01'] = (-3, -2.5, -6); s['spine_02'] = (-1, 1, -1 - .8 * b); s['spine_03'] = (1, 3 + .5 * w, 9 - 1.6 * b); s['neck_01'] = (4, 1.5, 15 - .5 * b); s['Head'] = (9 + 1.2 * w, -4 + .8 * w, -5 + .5 * b)
    s['foot_r'] = planted('_r', (-.004, .012), 0, 4); s['foot_l'] = planted('_l', (.045, -.105), 0, 14)
    s['shrug_l'] = s['shrug_r'] = 1.2 * b; s['arm_l'] = IN_POCKET; s['curl_l'] = FIST
    s['arm_r'] = dict(reach=reaching('spine_03', (-.262, -.022, .968), (.05, -.16, -1), (.95, .3, 0), (-.35, 1, 0))); s['curl_r'] = LOOSE
    return s

def loop(name, pose, k, frames):
    MEMO.clear(); made = [solve(pose(i / frames)) for i in range(frames + 1)]
    big = max((max((apart(made[i][0][n], made[i + 1][0][n]), n) for n in KEEP)) for i in range(frames))
    print('CHECK %s: leg reach %.3f (about 1 at most), fastest turn %.0f degrees a second, %s' % (name, worst[0], math.degrees(big[0]) * frames / k['length'], big[1])); worst[0] = 0
    return dict(name=name, length=k['length'], loop=True, speed=k.get('speed', 0), poses=made)

from habits import HABITS
def habit(name, h):
    """One small habit on top of his stance. Only the parts it uses are saved."""
    T = h['length']; n_frames = round(T * 24); made = []; basis = stand(0); MEMO.clear(); base = solve(basis)
    neutral = dict(L=(('pelvis', POCKET, INTO, (-1, .1, -.1), (.75, 1, 0)), FIST), R=(('spine_03', (-.262, -.022, .968), (.05, -.16, -1), (.95, .3, 0), (-.35, 1, 0)), LOOSE))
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

want = REST[2:] if REST[:1] == ['pictures'] else None
clips = [loop('Walk', walk, WALK, 30), loop('Stand', stand, STAND, 64), loop('Run', run, RUN, 36)] if not want or {'Walk', 'Stand', 'Run'} & set(want) else []
clips = [c for c in clips if not want or c['name'] in want] + [habit(n, h) for n, h in HABITS.items() if not want or n in want]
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
