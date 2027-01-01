"""Turns the downloaded bodies in characters/Base Models into bases that work in the game: our skeleton, a built face with its
expressions, a closed body and plain underclothes. Hair, clothes and gear go on top of them.
blender -b --factory-startup --python-exit-code 1 -P make_base.py -- man       (or woman, lad, lady; 5 seconds each)
Then: <python> tools/character_kit/finish_head.py characters/base_man art/characters/bases/man      (delete body_unfinished.glb there first)
For men also: <python> tools/character_kit/face_maps.py characters/base_man/body.glb man      Then import.
face_zeke.glb beside this file holds the built face and the skeleton for the men; face_beatrice.glb the same for the women (Beatrice herself stands on the woman now, so never take it from her).
It saves work/<name>.blend (the whole body without underclothes, to dress) and characters/base_<name>/body.glb with its pictures."""
import bpy, os, sys, shutil, numpy as np
from mathutils import Matrix, Vector
HERE = os.path.dirname(os.path.abspath(__file__)).replace('\\', '/'); GAME = os.path.dirname(os.path.dirname(os.path.dirname(HERE)))
SOURCE = GAME + '/characters/Base Models/prev.blend'
# ---- taste. rig: whose body it is in the file. head: whose face it wears. size: how large that head is, chosen so that everyone is about 6.5 heads tall, hair included. tall: times the height
# boots: how high they reach, for bodies that come in heels.
# hem and waist: heights of the shorts, as shares of the leg and the trunk. skin: a tint over the face's own tone
# torso: a stronger V than the download has (the owner's wish, 1 January 2027). shoulders: metres further out on each side; lats: metres more at the side of the ribs;
#   chest and back: how much deeper, as a share; arms: how much thicker, fading out to the wrist; neck: how much wider. The waist, hips and hands stay
# build: the downloads have very long legs, short trunks and, the women, tiny shoulders (the owner, 1 January 2027: "squished", "bobble head"). hip: new height of the hip joints in metres, while chin and shoulders stay;
#   hips, waist, ribs, knee: times the width there
# legs: the same for the man, after torso: hip, and how many times wider hips, thighs and so on get, to carry his broad chest (the owner: "a strong body on string bean legs")
BASES = {
    'man':   dict(rig='Art_Male', head='zeke', size=1.05, tall=1.0, hem=.66, waist=.42, torso=dict(shoulders=.028, lats=.011, chest=.09, back=.11, arms=.13, neck=.07), legs=dict(hip=.960, hips=1.15, thighs=1.18, knees=1.15, calves=1.16, feet=1.05, waist=1.07)),
    'man_first': dict(rig='Art_Male', head='zeke', size=1.05, tall=1.0, hem=.66, waist=.42, torso=dict(shoulders=.028, lats=.011, chest=.09, back=.11, arms=.13, neck=.07), to_dress=True),      # the man before he got longer in the trunk and stronger in the legs: Zeke's clothes are cut on him (art/characters/zeke/build)
    'man_slim': dict(rig='Art_Male', head='zeke', size=1.05, tall=1.0, hem=.66, waist=.42, to_dress=True, build=dict(hip=.960), torso=dict(shoulders=.026, lats=-.010, chest=-.004, back=.02, arms=.0, neck=.03)),      # the man with a longer trunk, and wide but not thick. Only work/man_slim.blend is made
    'lad':   dict(rig='Art_Lad', head='zeke', size=.99, tall=1.0, hem=.66, waist=.42),
    'woman': dict(rig='Art_Lady', head='beatrice', size=1.074, tall=1.0, hem=.72, waist=.42, boots=.205, build=dict(hip=.945, hips=1.15, waist=1.16, ribs=1.13, knee=1.07), torso=dict(shoulders=.034, lats=.006, chest=.0, back=.04, arms=.08, neck=.10)),
    'lady':  dict(rig='Art_Maid', head='beatrice', size=1.054, tall=1.0, hem=.72, waist=.42, boots=.17, build=dict(hip=.910, hips=1.13, waist=1.15, ribs=1.13, knee=1.07), torso=dict(shoulders=.030, lats=.006, chest=.0, back=.04, arms=.08, neck=.08))}
TOP, SHORTS, BOOTS = (.16, .17, .20), (.25, .27, .32), (.20, .13, .10)      # colors of the underclothes
THICK = .0035; SINK = .012      # how far cloth stands off the skin; how far the skin reaches under it
NAME = sys.argv[-1]; T = BASES[NAME]; OUT = f'{GAME}/characters/base_{NAME}'; KEEP = f'{HERE}/{NAME}'
for d in ((HERE + '/work',) if T.get('to_dress') else (OUT, KEEP, HERE + '/work')): os.makedirs(d, exist_ok=True)

BONES = {'Root_M': 'pelvis', 'Spine1_M': 'spine_01', 'Spine2_M': 'spine_02', 'Chest_M': 'spine_03', 'Neck_M': 'neck_01', 'Head_M': 'Head', 'Main': 'root'}
for S, s in (('L', 'l'), ('R', 'r')):
    BONES |= {f'Scapula_{S}': f'clavicle_{s}', f'Shoulder_{S}': f'upperarm_{s}', f'Elbow_{S}': f'lowerarm_{s}', f'Wrist_{S}': f'hand_{s}', f'Hip_{S}': f'thigh_{s}', f'Knee_{S}': f'calf_{s}', f'Ankle_{S}': f'foot_{s}', f'Toes_{S}': f'ball_{s}'}
    for a, b in (('Index', 'index'), ('Middle', 'middle'), ('Ring', 'ring'), ('Pinky', 'pinky'), ('Thumb', 'thumb')): BONES |= {f'{a}Finger{k}_{S}': f'{b}_0{k}_{s}' for k in (1, 2, 3)}
MORE = {}      # bones we do not have hand their weights to these
for S, s in (('L', 'l'), ('R', 'r')): MORE |= {f'HipPart1_{S}': f'thigh_{s}', f'ElbowPart1_{S}': f'lowerarm_{s}', f'ShoulderPart1_{S}': f'upperarm_{s}', f'breast_{S}': 'spine_03', f'breastM_{S}': 'spine_03'}

# ---- 1. read the body
bpy.ops.wm.open_mainfile(filepath=SOURCE, use_scripts=False)
rig = bpy.data.objects[T['rig']]; at = Vector((rig.matrix_world.translation.x, 0, 0))
joint = {BONES[b.name]: np.array((rig.matrix_world @ b.head_local - at) * T['tall']) for b in rig.data.bones if b.name in BONES}
tip = {BONES[b.name]: np.array((rig.matrix_world @ b.tail_local - at) * T['tall']) for b in rig.data.bones if b.name in BONES}
body = next(o for o in bpy.data.objects if o.type == 'MESH' and o.parent == rig and o.name.startswith('Body')); old_face = next(o for o in bpy.data.objects if o.type == 'MESH' and o.parent == rig and o.name.startswith('Face'))
place = lambda o: np.array([(o.matrix_world @ v.co - at) * T['tall'] for v in o.data.vertices])
V = place(body); OF = place(old_face); F = [tuple(p.vertices) for p in body.data.polygons]; UV = np.array([d.uv for d in body.data.uv_layers[0].data]).reshape(-1, 3, 2)
names = [g.name for g in body.vertex_groups]; order = sorted(set(BONES.values())); W = np.zeros((len(V), len(order)))
for v in body.data.vertices:
    for g in v.groups: n = names[g.group]; n = BONES.get(n) or MORE.get(n, 'spine_03'); W[v.index, order.index(n)] += g.weight
W /= np.maximum(W.sum(1, keepdims=True), 1e-9); F = np.array(F)
col = {n: i for i, n in enumerate(order)}
if (V[F[:, 0]] * np.cross(V[F[:, 1]], V[F[:, 2]])).sum() < 0: F, UV = F[:, ::-1].copy(), UV[:, ::-1].copy()      # one of them comes inside out
UV = (UV - UV.reshape(-1, 2).min(0)) / np.ptp(UV.reshape(-1, 2), axis=0) * .98 + .01      # all of it on one picture

def broaden(V, shoulders, lats, chest, back, arms, neck):
    """A stronger upper body: skin and joints move together, growing from nothing at the waist."""
    ease = lambda a, b, x: (lambda q: q * q * (3 - 2 * q))(np.clip((x - a) / (b - a), 0, 1)); limb = ('upperarm', 'lowerarm', 'hand', 'index', 'middle', 'ring', 'pinky', 'thumb'); V = V.copy(); z, x0 = V[:, 2].copy(), V[:, 0].copy(); S, lo, hi, nk = joint['upperarm_l'], joint['spine_01'][2], joint['spine_03'][2], joint['neck_01'][2]
    arm = {s: sum(W[:, col[n]] for n in order if n.split('_')[0] in limb and n.endswith('_' + s)) for s in 'lr'}; a = np.clip(arm['l'] + arm['r'], 0, 1); grow = ease(lo + .02, hi + .05, z) * (1 - .6 * ease(nk - .01, nk + .05, z)) * (z < joint['Head'][2] + .1)
    out = np.clip(abs(x0) / S[0], 0, 1); side = shoulders * out * grow + lats * np.exp(-((z - hi - .005) / .065) ** 2) * ease(.07, .14, abs(x0)) + neck * abs(x0) * ease(nk - .03, nk + .02, z) * (z < joint['Head'][2] + .1); side = side * (1 - a) + shoulders * a; mid = .012
    V[:, 1] += np.where(V[:, 1] < mid, chest, back) * (V[:, 1] - mid) * grow * (1 - a) * (1 - ease(nk - .05, nk, z)); g = np.sign(x0)
    for s, k in (('l', 1), ('r', -1)):      # thicker around the arm's own line
        A, B, C = (joint[f'{n}_{s}'] for n in ('upperarm', 'lowerarm', 'hand')); best = np.full(len(V), 9.); shift = np.zeros_like(V)
        for P, Q, t0 in ((A, B, 0.), (B, C, 1.)): d = Q - P; t = ((V - P) @ d) / (d @ d); u = np.clip(t, 0, 1); off = V - P - u[:, None] * d; far = np.linalg.norm(off, axis=1); m = far < best; best[m] = far[m]; shift[m] = (off * (arms * (1 - ease(.9, 1.85, t0 + u)))[:, None])[m]
        V += shift * arm[s][:, None]
    V[:, 0] += g * side
    for p in (joint, tip):
        for n in p:
            if n.split('_')[0] in limb: p[n] = p[n] + np.array((shoulders if n.endswith('_l') else -shoulders, 0, 0))
    return V
def proportion(V, hip, hips=1., waist=1., ribs=1., knee=1.):
    """Longer trunk over shorter legs, and more or less width. Skin and joints move together; arms, shoulders, neck and head stay at their height."""
    limb = ('upperarm', 'lowerarm', 'hand', 'index', 'middle', 'ring', 'pinky', 'thumb'); z_ = lambda n: joint[n][2]; ft, kn, h0, sh = z_('foot_l'), z_('calf_l'), z_('thigh_l'), z_('upperarm_l'); r = (hip - ft) / (h0 - ft); rise = sh - h0
    X = np.array((-1., 0, ft, kn, h0, h0 + rise * .5, sh, 3.)); Y = np.array((-1., 0, ft, ft + (kn - ft) * r, hip, hip + (sh - hip) * .5, sh, 3.)); fine = np.arange(-.2, 2.2, .005); soft = np.interp(fine, X, Y) - fine
    for _ in range(60): soft[1:-1] = (soft[:-2] + 2 * soft[1:-1] + soft[2:]) / 4
    up = lambda z: z + np.interp(z, fine, soft); wz = np.array((0, ft, kn, h0, h0 + rise * .42, h0 + rise * .8, sh - .01, sh + .03)); ws = np.interp(fine, wz, (1, 1, knee, hips, waist, ribs, 1 + (ribs - 1) * .5, 1))
    for _ in range(40): ws[1:-1] = (ws[:-2] + 2 * ws[1:-1] + ws[2:]) / 4
    wide = lambda z: np.interp(z, fine, ws); ls = [joint[n] for n in ('foot_l', 'calf_l', 'thigh_l', 'spine_02', 'spine_03', 'neck_01')]; ls.sort(key=lambda q: q[2]); mid = lambda z: np.interp(z, [q[2] for q in ls], [q[1] for q in ls])
    a = np.clip(sum(W[:, col[n]] for n in order if n.split('_')[0] in limb), 0, 1)
    def go(p): z = p[:, 2]; s = wide(z); return np.stack([p[:, 0] * s, mid(z) + (p[:, 1] - mid(z)) * (1 + (s - 1) * .5 * (z > ft)), up(z)], 1)
    V = V * a[:, None] + go(V) * (1 - a[:, None])
    for p in (joint, tip):
        for n in p:
            if n.split('_')[0] not in limb and 'clavicle' not in n: q = go(np.array([p[n]]))[0]; p[n] = q if n.startswith(('thigh', 'calf', 'foot', 'ball')) else np.array((p[n][0], p[n][1], q[2]))
    print('LOOK heights', {k: round(float(up(k)), 3) for k in (.848, .871, .880, .891, .963, .975, 1.010, 1.098, 1.200, 1.240)}); return V
if 'build' in T: V = proportion(V, **T['build'])
if 'torso' in T: V = broaden(V, **T['torso'])
if 'legs' in T:      # by proportions.py, the same sum that reproportion.py uses on finished characters. Its y is up and its z forward
    sys.path.insert(0, HERE); from proportions import Proportions, LIMB; up_ = lambda p: np.asarray(p)[..., (0, 2, 1)] * (1, 1, -1); back_ = lambda p: p[..., (0, 2, 1)] * (1, -1, 1); P_ = Proportions({n: up_(p) for n, p in joint.items()}, **T['legs']); a_ = np.clip(sum(W[:, col[n]] for n in order if n.split('_')[0] in LIMB), 0, 1)[:, None]; V = V * a_ + back_(P_.go(up_(V))) * (1 - a_)
    for p in (joint, tip):
        for n in p:
            if n.split('_')[0] not in LIMB: p[n] = back_(P_.go(up_(p[n])[None]))[0]

# ---- 2. our skeleton, moved to its joints
bpy.ops.wm.read_factory_settings(use_empty=True); bpy.ops.import_scene.gltf(filepath=next(f for f in (f"{HERE}/face_{T['head']}.glb", f"{GAME}/art/characters/{T['head']}/body_unfinished.glb") if os.path.exists(f)))
arm = next(o for o in bpy.data.objects if o.type == 'ARMATURE'); face = bpy.data.objects['Face']
for o in list(bpy.data.objects):
    if o not in (arm, face): bpy.data.objects.remove(o)
rest = {p.name: np.array(p.matrix)[:3, :3] for p in arm.pose.bones}; was = {p.name: np.array(p.matrix)[:3, 3] for p in arm.pose.bones}; head_was = np.array(arm.data.bones['Head'].head_local); chain = [b.name for b in arm.data.bones]; parent = {b.name: b.parent and b.parent.name for b in arm.data.bones}; long = {b.name: b.length for b in arm.data.bones}
extra = [n for n in chain if not (n in joint or n.endswith(('leaf_l', 'leaf_r')) or n == 'root')]
arc = lambda a, b: np.array(Vector(a).rotation_difference(Vector(b)).to_matrix()); unit = lambda a: a / np.linalg.norm(a)
turn = {n: np.eye(3) for n in chain}
def frame(a, b): a = unit(a); c = unit(np.cross(a, b)); return np.stack([a, np.cross(c, a), c], 1)
for s in 'lr':
    for a, b in ((f'upperarm_{s}', f'lowerarm_{s}'), (f'lowerarm_{s}', f'hand_{s}'), (f'thigh_{s}', f'calf_{s}'), (f'calf_{s}', f'foot_{s}')): turn[a] = arc(rest[a][:, 1], joint[b] - joint[a])
    h, m, i, p = (f'{k}_{s}' for k in ('hand', 'middle_01', 'index_01', 'pinky_01')); turn[h] = frame(joint[m] - joint[h], joint[p] - joint[i]) @ frame(was[m] - was[h], was[p] - was[i]).T
    for f in ('index', 'middle', 'ring', 'pinky', 'thumb'):
        for k in (1, 2, 3):
            n = f'{f}_0{k}_{s}'; end = joint[f'{f}_0{k + 1}_{s}'] - joint[n] if k < 3 else joint[n] - joint[f'{f}_02_{s}']; turn[n] = arc(turn[h] @ rest[n][:, 1], end) @ turn[h]
    d = joint[f'ball_{s}'] - joint[f'foot_{s}']; yaw = arc((0, -1, 0), (d[0], d[1], 0)); turn[f'foot_{s}'] = turn[f'ball_{s}'] = turn[f'ball_leaf_{s}'] = yaw      # soles stay flat on the ground, also in heels
bind = {n: turn[n] @ rest[n] for n in chain}; spot = {'root': np.zeros(3)}
for n in chain:
    if n in joint: spot[n] = joint[n]
for n in chain:
    if n not in spot: q = parent[n]; bind[n] = bind[q] if 'leaf' in n else bind[n]; spot[n] = spot[q] + bind[q][:, 1] * (.022 if 'ball' not in n else .07)
bpy.context.view_layer.objects.active = arm; bpy.ops.object.mode_set(mode='EDIT'); E = arm.data.edit_bones
for n in extra: E.remove(E[n])
chain = [n for n in chain if n not in extra]
for b in E: b.use_connect = False
def solid(r, p): m = np.eye(4); m[:3, :3] = r; m[:3, 3] = p; return Matrix(m.tolist())
for n in chain: E[n].matrix = solid(bind[n], spot[n]); E[n].length = max(long[n], .01)
bpy.ops.object.mode_set(mode='OBJECT'); straight = {'root': was['root']}
for n in chain[1:] if chain[0] == 'root' else chain: q = parent[n]; straight[n] = straight[q] + rest[q] @ bind[q].T @ (spot[n] - spot[q])
for n in chain: bpy.context.view_layer.update(); arm.pose.bones[n].matrix = solid(rest[n], straight[n])
bpy.context.view_layer.update()

# ---- 3. the built face, where the old one was
P = np.array([v.co for v in face.data.vertices]); skin_at = np.unique([i for p in face.data.polygons if face.data.materials[p.material_index].name == 'Face_skin' for i in p.vertices]); s = P[skin_at]
chin_new, chin_old = s[abs(s[:, 0]) < .01][:, 2].min(), OF[abs(OF[:, 0]) < .01][:, 2].min()
size = T['size']; front = lambda q, c: q[(abs(q[:, 0]) < .012) & (q[:, 2] < c + .03)][:, 1].min()
move = np.array((0, front(OF, chin_old) - front(s, chin_new) * size + T.get('back', 0), chin_old - chin_new * size + T.get('lift', 0)))
for block in (face.data.shape_keys.key_blocks if face.data.shape_keys else []):
    for d in block.data: d.co = Vector(np.array(d.co) * size + move)
for v in face.data.vertices: v.co = Vector(np.array(v.co) * size + move)
for g in list(face.vertex_groups): face.vertex_groups.remove(g)
face.vertex_groups.new(name='Head').add(list(range(len(P))), 1., 'REPLACE')

# ---- 4. clothes cut out of the body along clean lines
def normals(V, F): n = np.zeros_like(V); c = np.cross(V[F[:, 1]] - V[F[:, 0]], V[F[:, 2]] - V[F[:, 0]]); [np.add.at(n, F[:, k], c) for k in range(3)]; return n / np.maximum(np.linalg.norm(n, axis=1, keepdims=True), 1e-12)
def even(V, F, x, times, hold=0.):      # softens numbers or places over the surface
    e = np.unique(np.sort(np.concatenate([F[:, [0, 1]], F[:, [1, 2]], F[:, [2, 0]]]), 1), axis=0); c = np.bincount(e.ravel(), minlength=len(V))[:, None]; x = x.reshape(len(V), -1).astype(float); was = x
    for _ in range(times): t = np.zeros_like(x); np.add.at(t, e[:, 0], x[e[:, 1]]); np.add.at(t, e[:, 1], x[e[:, 0]]); x = (.5 * x + .5 * t / np.maximum(c, 1)) * (1 - hold) + was * hold
    return x
def cut(V, F, field, *more):
    """Keeps what has field above 0 and cuts triangles exactly there. more: other numbers per point, cut along."""
    data = [V, *more]; new = [list(a) for a in data]; seen = {}; out = []; src = []
    def between(a, b):
        k = (min(a, b), max(a, b))
        if k not in seen: a, b = k; t = field[a] / (field[a] - field[b]); seen[k] = len(new[0]); [n.append(d[a] * (1 - t) + d[b] * t) for n, d in zip(new, data)]
        return seen[k]
    for fi, f in enumerate(F):
        ring = []
        for k in range(3):
            a, b = f[k], f[(k + 1) % 3]
            if field[a] > 0: ring.append(a)
            if (field[a] > 0) != (field[b] > 0): ring.append(between(a, b))
        for k in range(1, len(ring) - 1): out.append((ring[0], ring[k], ring[k + 1])); src.append(fi)
    used, at = np.unique(np.array(out), return_inverse=True); return [np.array(n)[used] for n in new] + [at.reshape(-1, 3), np.array(src)]
# corners have their own places on the picture, so points are split where those differ
key = np.concatenate([F.reshape(-1, 1), (UV.reshape(-1, 2) * 8192).round()], 1).astype(np.int64); _, first, at_ = np.unique(key, axis=0, return_index=True, return_inverse=True); at_ = at_.reshape(-1, 3); from_ = F.reshape(-1)[first]; U = UV.reshape(-1, 2)[first]
arms = sum(W[:, col[n]] for n in order if n.startswith(('upperarm', 'lowerarm', 'hand')) or n[:-5] in ('index', 'middle', 'ring', 'pinky', 'thumb')); arms = even(V, F, arms, 4)[:, 0]
hip, knee = joint['thigh_l'][2], joint['calf_l'][2]; hem = knee + (hip - knee) * T['hem'] * .8; waist = joint['pelvis'][2] + (joint['spine_03'][2] - joint['pelvis'][2]) * T['waist']; neck = joint['neck_01']
hands = arms > .5; N = normals(V, F)
def fields(q):      # above 0 inside each garment: one field for every clean edge
    z = q[:, 2]; c = even(V, F, q, 25); collar = (neck[2] + T.get('collar', .012)) - c[:, 2] + .45 * (c[:, 1] - neck[1])      # as if the collarbones were not there, or the neckline gets holes
    made = [('shorts', [z - hem, waist - z]), ('top', [z - (waist - .012), (.42 - arms) * .12, collar])]
    return made + ([('boots', [T['boots'] - z])] if 'boots' in T else [])
inside = {n: np.where(hands & (n != 'top'), -1, np.min(f, 0)) for n, f in fields(V)}; covered = np.max(list(inside.values()), 0)
def add(name, V, F, W, uv, material, uv2=None):
    me = bpy.data.meshes.new(name); me.from_pydata(V.tolist(), [], F.tolist()); o = bpy.data.objects.new(name, me); bpy.context.scene.collection.objects.link(o); me.polygons.foreach_set('use_smooth', [True] * len(F))
    for title, u in (('UVMap', uv), ('Weave', uv2)):
        if u is not None: me.uv_layers.new(name=title).data.foreach_set('uv', (u[F.ravel()] if len(u) == len(V) else u).ravel())
    me.materials.append(bpy.data.materials.get(material) or bpy.data.materials.new(material))
    top4 = np.sort(W, 1)[:, -4][:, None]; w = np.where(W >= top4, W, 0); w /= w.sum(1, keepdims=True)
    for n, c in col.items():
        g = o.vertex_groups.new(name=n); [g.add([int(i)], float(w[i, c]), 'REPLACE') for i in np.flatnonzero(w[:, c] > .003)]
    o.parent = arm; o.modifiers.new('Armature', 'ARMATURE').object = arm; return o
full = add('Skin', V[from_], at_, W[from_], U, 'BodySkin'); full.data.validate()
os.makedirs(f'{HERE}/work', exist_ok=True); bpy.data.libraries.write(f'{HERE}/work/{NAME}.blend', {bpy.context.scene}, compress=True)      # a full save would also store this computer's user name
if T.get('to_dress'): print('LOOK', NAME, 'only to dress'); sys.stdout.flush(); os._exit(0)
bpy.data.objects.remove(full)
# the skin that shows, sunk a little where cloth begins
Vs, Ws, Us, Ns, deep, Fs, _ = cut(V[from_], at_, SINK - covered[from_], W[from_], U, N[from_], covered[from_]); Vs -= Ns * (np.clip(deep / SINK, 0, 1) * .006)[:, None]; skin = add('Skin', Vs, Fs, Ws, Us, 'BodySkin'); skin.data.normals_split_custom_set_from_vertices((Ns / np.linalg.norm(Ns, axis=1, keepdims=True)).tolist())
parts = []; base = 0
for k, (name, _) in enumerate(fields(V)):
    off, ease = {'shorts': (THICK, .8), 'top': (THICK * 1.7, .8), 'boots': (.0015, 0.)}[name]
    soft = V + (even(V, F, V, 6) - V) * ease; n = normals(soft, F); soft += n * (np.maximum(((V - soft) * n).sum(1), 0) + off)[:, None]      # a little smoother than the body, never inside it
    f = F if name == 'top' else F[~hands[F].any(1)]; v, w = soft, W; where = (k + .5) / 4; each = [x for x in dict(fields(soft))[name]]
    while each: v, w, *each, f, _ = cut(v, f, each[0], w, *each[1:])      # one edge after the other, so that corners stay clean
    w, n, edge = w, normals(v, f), {}
    for a, b in np.concatenate([f[:, [0, 1]], f[:, [1, 2]], f[:, [2, 0]]]): edge[(a, b)] = 1
    rim = [(a, b) for a, b in edge if (b, a) not in edge]; lip = sorted({i for e in rim for i in e}); to = {i: len(v) + k for k, i in enumerate(lip)}
    v = np.concatenate([v, v[lip] - n[lip] * (off + .002)]); w = np.concatenate([w, w[lip]]); f = np.concatenate([f, [(b, a, to[a]) for a, b in rim], [(b, to[a], to[b]) for a, b in rim]])      # hems are turned in
    around = np.arctan2(v[:, 0], -v[:, 1]) * .15; parts.append((v, f + base, w, np.full((len(v), 2), (where, .5)), np.stack([around, v[:, 2]], 1))); base += len(v)
cv, cf, cw, cu, c2 = (np.concatenate([p[k] for p in parts]) for k in range(5)); add('Body', cv, cf, cw, cu, 'Paint', c2)

# ---- 5. pictures
for f in ('skin', 'mouth', 'white', 'iris', 'brow', 'line', 'face_form', 'face_light'):      # *_plain: without scars and the like
    found = [q for q in (f"{GAME}/art/characters/{T['head']}/{f}_plain.png", f"{GAME}/characters/{T['head']}/{f}.png") if os.path.exists(q)]
    if found: shutil.copyfile(found[0], f'{OUT}/{f}.png')
    elif os.path.exists(f'{OUT}/{f}.png'): os.remove(f'{OUT}/{f}.png')
def save(path, a, alpha=False): h, w = a.shape[:2]; im = bpy.data.images.new('x', w, h, alpha=True); im.pixels.foreach_set(np.concatenate([a, np.ones((h, w, 1))], 2).astype(np.float32).ravel()); im.filepath_raw = path; im.file_format = 'PNG'; im.save(); bpy.data.images.remove(im)
im = bpy.data.images.load(f'{OUT}/skin.png'); px = np.array(im.pixels[:]).reshape(im.size[1], im.size[0], 4); k = im.size[0] / 1024; tone = np.median(px[::-1][int(300 * k):int(420 * k), int(400 * k):int(620 * k), :3].reshape(-1, 3), 0)
# warm where blood is near the skin, darker in hollows, a touch lighter on top of muscles
near = lambda n, r: sum(np.exp(-(np.linalg.norm(V - joint[f'{n}_{s}'], axis=1) / r) ** 2) for s in 'lr')
warm = near('lowerarm', .045) * .8 + near('calf', .06) * .8 + near('foot', .05) * .5 + near('upperarm', .05) * .35 + sum(near(f'{f}_0{k}', .016) * .45 for f in ('index', 'middle', 'ring', 'pinky', 'thumb') for k in (1, 2, 3)) + near('ball', .05) * .6
bend = ((even(V, F, V, 5) - V) * N).sum(1); bend = np.clip(even(V, F, bend, 1)[:, 0] / .004, -1, 1)
C = tone * (1 - np.clip(warm, 0, 1)[:, None] * (.0, .11, .10)) * (1 - np.maximum(bend, 0)[:, None] * (.06, .16, .16)) * (1 + np.maximum(-bend, 0)[:, None] * (.02, .025, .025)); M = 1024; pic = np.full((M, M, 3), np.nan); Cu = C[from_]; Q = U * M
for t in at_:
    p = Q[t]; x0, y0 = np.maximum(p.min(0).astype(int) - 1, 0); x1, y1 = np.minimum(p.max(0).astype(int) + 3, M); a, b, c = p; det = (b[1] - c[1]) * (a[0] - c[0]) + (c[0] - b[0]) * (a[1] - c[1])
    if abs(det) < 1e-9: continue
    yy, xx = np.mgrid[y0:y1, x0:x1] + .5; u = ((b[1] - c[1]) * (xx - c[0]) + (c[0] - b[0]) * (yy - c[1])) / det; v = ((c[1] - a[1]) * (xx - c[0]) + (a[0] - c[0]) * (yy - c[1])) / det; e = 1.5 * np.sqrt(1 / abs(det)); s = (u > -e) & (v > -e) & (u + v < 1 + e); pic[y0:y1, x0:x1][s] = (np.stack([u, v, 1 - u - v], -1) @ Cu[t])[s]
pic = np.where(np.isnan(pic), tone, np.clip(pic, 0, 1)); save(OUT + '/body.png', pic)
cloth = np.zeros((64, 64, 3)); cloth[:, :16] = SHORTS; cloth[:, 16:32] = TOP; cloth[:, 32:] = BOOTS; save(OUT + '/paint.png', cloth); save(OUT + '/fabric.png', np.where(np.arange(64)[None, :, None] < 32, (1., 0, 0), (0., 0, 0)) * np.ones((64, 1, 1)))

# ---- 6. save for the game
bpy.ops.object.select_all(action='DESELECT'); arm.select_set(True); [o.select_set(True) for o in arm.children]; bpy.context.view_layer.objects.active = arm
bpy.ops.export_scene.gltf(filepath=OUT + '/body.glb', use_selection=True, export_rest_position_armature=False, export_materials='EXPORT', export_animations=False, export_morph_normal=False, export_apply=False, export_image_format='NONE', export_all_influences=False)
print('LOOK', NAME, 'skin', len(Fs), 'cloth', len(cf), 'triangles; UV', U.min(0).round(2), U.max(0).round(2), 'left out', extra[:4], 'size', round(size, 3), 'chin', round(chin_old, 3))
