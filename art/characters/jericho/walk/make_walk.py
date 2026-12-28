"""Jericho's own walk: slow, slouched, aloof, left hand in his coat pocket. Run in Blender:
blender -b --factory-startup -P make_walk.py -- <game folder> <walk.json> [<folder for check pictures>]
Then tools/save_clip.gd turns walk.json into a clip the game plays. Taste settings are at the top."""
import bpy, math, json, sys, os
from math import sin, cos, pi, radians as rad
from mathutils import Vector as V, Matrix as M, Quaternion as Q
GAME, OUT, *PICS = sys.argv[sys.argv.index('--') + 1:]
FPS, FRAMES, SPEED = 30, 34, 1.3         # one cycle (two steps) and the metres per second it walks at
STANCE = .60                             # share of the cycle each foot spends on the ground
LIFT = .065                              # how far the swinging foot clears the ground
SINK, BOB, SWAY = .050, .014, .022       # hips lower than standing, up and down, side to side (metres)
HIP_TURN, HIP_DROP, TUCK = 5, 4, 5       # degrees
LEAN_BACK, HUNCH = 5, 14                 # leaning back from the hips, rounded upper back
CHIN_UP, HEAD_TILT, HEAD_TURN = 5, 5, 7  # looking past everyone
SWING, SWING_AT, ELBOW = 14, 1, 16       # right arm: degrees each way, resting angle forward, bend
POCKET = V((.205, -.030, .985))          # his left wrist when standing, at the mouth of the pocket
INTO = V((-.10, .10, -.95))              # the way the hand points into it
C = GAME.replace('\\', '/').rstrip('/') + '/characters/jericho/'

bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=C + 'body.glb', bone_heuristic='BLENDER')
arm = next(o for o in bpy.data.objects if o.type == 'ARMATURE')
rest = {b.name: b.matrix_local.copy() for b in arm.data.bones}; up = {b.name: b.parent.name if b.parent else None for b in arm.data.bones}
at = {n: m.translation.copy() for n, m in rest.items()}
X, Y, Z = V((1, 0, 0)), V((0, 1, 0)), V((0, 0, 1)); AHEAD = -Y
turn = lambda axis, deg: M.Rotation(rad(deg), 3, axis)
pitch = lambda deg: turn(X, deg)         # positive leans forward
wave = lambda p, peak=0.: cos(2 * pi * (p - peak))
def smooth(a, b, x): x = min(max((x - a) / (b - a), 0), 1); return x * x * x * (x * (6 * x - 15) + 10)
def frame(along, bend):
    a = along.normalized(); b = (bend - a * bend.dot(a)).normalized(); return M((a, b, a.cross(b))).transposed()
def two_bones(root, goal, l1, l2, bend):
    d = goal - root; L = min(d.length, (l1 + l2) * .9985); u = d.normalized(); b = (bend - u * bend.dot(u)).normalized()
    c = (l1 * l1 + L * L - l2 * l2) / (2 * l1 * L); return root + u * l1 * c + b * l1 * math.sqrt(max(1 - c * c, 0)), root + u * L

CYCLE = FRAMES / FPS; STRIDE = SPEED * CYCLE
def foot(p, s):
    """Ankle place, foot pitch and toe pitch. The point on the ground never slides."""
    n = '_l' if s > 0 else '_r'; ankle = at['foot' + n]; ball = at['ball' + n]; heel = V((ankle.x, ankle.y + .045, 0)); toe = V((ball.x, ball.y, 0))
    first = -STRIDE * STANCE / 2 + .045
    def planted(q):
        go = V((0, first + STRIDE * q, 0)); rise = 66 * smooth(.30, .68, q) ; land = -17 * (1 - smooth(0, .11, q))
        a = rise + land; pivot = toe if a > 0 else heel
        return pivot + pitch(a) @ (ankle - pivot) + go, a, max(rise, 0)
    if p <= STANCE: return planted(p)
    f = (p - STANCE) / (1 - STANCE); h = 1e-3
    a0, r0, t0 = planted(STANCE); a1, r1, _ = planted(0); v0 = (a0 - planted(STANCE - h)[0]) / h; v1 = (planted(h)[0] - a1) / h
    k = 1 - STANCE; h00, h10, h01, h11 = 2*f**3 - 3*f*f + 1, f**3 - 2*f*f + f, -2*f**3 + 3*f*f, f**3 - f*f
    a = a0 * h00 + v0 * k * h10 + a1 * h01 + v1 * k * h11; a.z += LIFT * sin(pi * f) ** 2
    s0 = (r0 - planted(STANCE - h)[1]) / h; s1 = (planted(h)[1] - r1) / h
    return a, r0 * h00 + s0 * k * h10 + r1 * h01 + s1 * k * h11, t0 * (1 - smooth(0, .45, f))

def pose(p):
    R = {'root': M.Identity(3)}; W = {'root': V()}          # turned from rest, and place
    def put(n, r): W[n] = W[up[n]] + R[up[n]] @ (at[n] - at[up[n]]); R[n] = r
    # hips: over the standing foot, lowest just after each step lands
    side = wave(p, .31)
    hips = turn(Z, -HIP_TURN * wave(p, .02)) @ turn(Y, HIP_DROP * wave(p, .24)) @ pitch(-TUCK)
    W['pelvis'] = at['pelvis'] + V((SWAY * side, -.012, -SINK - BOB * cos(4 * pi * (p - .07)))); R['pelvis'] = hips
    calm = 1.6 * cos(4 * pi * (p - .12))                    # the weight of each step travels up the back
    for n, bend, share in (('spine_01', -LEAN_BACK, .35), ('spine_02', -LEAN_BACK + HUNCH * .35, .75), ('spine_03', -LEAN_BACK + HUNCH + calm, 1.)):
        put(n, turn(Z, HIP_TURN * wave(p, .05) * (1.9 * share - 1)) @ turn(Y, HIP_DROP * wave(p, .24) * (1 - 1.3 * share)) @ pitch(bend))
    put('neck_01', turn(Z, HEAD_TURN * .4) @ pitch(HUNCH + 1 + calm * .5)); put('Head', turn(Z, HEAD_TURN) @ turn(Y, HEAD_TILT + .8 * wave(p, .35)) @ pitch(-CHIN_UP + calm * .4))
    for s, n in ((1, '_l'), (-1, '_r')):
        q = p if s > 0 else (p + .5) % 1
        put('thigh' + n, R['pelvis']); a, tilt, toes = foot(q, s)
        l1, l2 = (at['calf' + n] - at['thigh' + n]).length, (at['foot' + n] - at['calf' + n]).length
        reach = (a - W['thigh' + n]).length / (l1 + l2); worst[0] = max(worst[0], reach)
        front = AHEAD + X * s * .16; knee, a = two_bones(W['thigh' + n], a, l1, l2, front)
        R['thigh' + n] = frame(knee - W['thigh' + n], front) @ frame(at['calf' + n] - at['thigh' + n], front).transposed()
        put('calf' + n, frame(a - knee, front) @ frame(at['foot' + n] - at['calf' + n], front).transposed())
        put('foot' + n, pitch(tilt)); put('ball' + n, pitch(tilt - toes))
        put('clavicle' + n, R['spine_03'] @ turn(Y, s * (5 if s < 0 else 2)))       # dropped shoulders
        put('upperarm' + n, R['spine_03'])
    # right arm: swings loosely, forearm and hand arriving late
    way = lambda fwd, out: turn(X, -fwd) @ (turn(Y, out) @ -Z)
    f1 = SWING_AT + SWING * wave(p, .04); f2 = f1 + ELBOW + 5 * wave(p, .13); f3 = f2 + 4 + 5 * wave(p, .22)
    d1, d2, d3 = way(f1, 13), way(f2, 9), way(f3, 5); bend = AHEAD + X * .25
    old = lambda a, b: frame(at[b] - at[a], AHEAD).transposed()
    R['upperarm_r'] = frame(d1, bend) @ old('upperarm_r', 'lowerarm_r'); put('lowerarm_r', frame(d2, bend) @ old('lowerarm_r', 'hand_r')); put('hand_r', frame(d3, bend) @ old('hand_r', 'middle_01_r'))
    # left arm: the wrist rides with the hips, elbow back and out
    wrist = W['pelvis'] + R['pelvis'] @ (POCKET - at['pelvis']); l1, l2 = (at['lowerarm_l'] - at['upperarm_l']).length, (at['hand_l'] - at['lowerarm_l']).length
    away = V((.75, 1, 0)); elbow, wrist = two_bones(W['upperarm_l'], wrist, l1, l2, away)
    b1 = -away; R['upperarm_l'] = frame(elbow - W['upperarm_l'], b1) @ old('upperarm_l', 'lowerarm_l')
    put('lowerarm_l', frame(wrist - elbow, b1) @ old('lowerarm_l', 'hand_l')); put('hand_l', R['pelvis'] @ frame(INTO, AHEAD + X * -.5) @ old('hand_l', 'middle_01_l'))
    for n in rest:
        if n not in R and up[n]:
            curl = 0
            if n[:-5] in ('index', 'middle', 'ring', 'pinky') and n[-4:-2] in ('01', '02', '03'): curl = (75 if n.endswith('_l') else 14) + 3 * ('index', 'middle', 'ring', 'pinky').index(n[:-5])
            axis = (at['index_01' + n[-2:]] - at['pinky_01' + n[-2:]]).normalized() * (-1 if n.endswith('_l') else 1) if curl else X
            put(n, R[up[n]] @ turn(axis, curl))
    return R, W
worst = [0]; poses = [pose(i / FRAMES) for i in range(FRAMES + 1)]
print('CHECK leg reach (under 1 is fine): %.3f' % worst[0])
fast = max((poses[i][0][n].to_quaternion().rotation_difference(poses[i + 1][0][n].to_quaternion()).angle, n, i) for n in rest for i in range(FRAMES)); print('CHECK biggest turn in one frame: %.1f degrees, %s at %d' % (math.degrees(fast[0]), *fast[1:]))
keep = [n for n in rest if not n.startswith(('coat', 'scarf'))]
json.dump(dict(name='Walk', length=CYCLE, speed=SPEED, bones={n: [list(R[n].to_quaternion()) for R, _ in poses] for n in keep}, hips=[list(W['pelvis']) for _, W in poses]), open(OUT, 'w'))

if PICS:
    from bpy import context as c
    s = c.scene; s.render.engine = 'BLENDER_WORKBENCH'; s.display.shading.color_type = 'TEXTURE'; s.world = bpy.data.worlds.new('w'); s.world.color = (.5, .5, .5)
    s.render.resolution_x, s.render.resolution_y = 380, 640
    for o in [o for o in bpy.data.objects if o.type == 'MESH']:
        if o.name.startswith('Ico'): o.hide_render = True
        for m in o.data.materials:
            t = m.node_tree.nodes.new('ShaderNodeTexImage'); k = m.name.split('_')[-1]; f = C + (k if m.name.startswith('Face') else 'paint') + '.png'; t.image = bpy.data.images.load(f, check_existing=True); m.node_tree.nodes.active = t
    cam = bpy.data.objects.new('cam', bpy.data.cameras.new('cam')); s.collection.objects.link(cam); s.camera = cam; cam.data.type = 'ORTHO'; cam.data.ortho_scale = 2.05
    for i in range(6):
        R, W = poses[i * FRAMES // 6]
        for b in arm.data.bones: arm.pose.bones[b.name].matrix = M.Translation(W[b.name]) @ (R[b.name] @ rest[b.name].to_3x3()).to_4x4(); c.view_layer.update()
        for k, d in enumerate(((0, -1), (1, 0), (.7, -.75), (-.7, .7))):
            cam.location = V((d[0] * 5, d[1] * 5, .95)); cam.rotation_euler = (V((0, 0, .95)) - cam.location).to_track_quat('-Z', 'Y').to_euler()
            s.render.filepath = f'{PICS[0]}/w_{k}_{i}.png'; bpy.ops.render.render(write_still=True)
