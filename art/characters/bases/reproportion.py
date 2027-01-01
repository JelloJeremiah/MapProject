"""Gives a finished character a longer trunk over shorter legs (or the other way round) without building anybody again. Skin, clothes and skeleton move
together; arms, shoulders, neck and head stay. Paint, face and hair stay as they are, and small stiff things (belt, buckles, laces) only shift.
<python> -I art/characters/bases/reproportion.py zeke zeke_test .960 hips=1.15 thighs=1.18 knees=1.15 calves=1.16 feet=1.05 waist=1.07      (from, to, new height of the hip joints in metres, then how much wider each part gets; then Godot's import)
Makes characters/<to>/ with its own body, gear and pictures; moves and sheet stay those of <from>. A test to compare: the original is only read."""
import sys, os, json, struct, shutil, re, numpy as np
GAME = os.path.dirname(os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))).replace('\\', '/'); FROM, TO, HIP = sys.argv[1], sys.argv[2], float(sys.argv[3]); A, B = f'{GAME}/characters/{FROM}', f'{GAME}/characters/{TO}'; assert FROM != TO; WIDER = {**dict(hips=1., thighs=1., knees=1., calves=1., feet=1., waist=1.), **{k: float(v) for k, v in (q.split('=') for q in sys.argv[4:])}}
LIMB = ('upperarm', 'lowerarm', 'hand', 'index', 'middle', 'ring', 'pinky', 'thumb', 'clavicle'); STIFF = .05      # pieces lower than this keep their form
KIND = {5126: '<f4', 5121: 'u1', 5123: '<u2', 5125: '<u4'}; WIDE = dict(SCALAR=1, VEC2=2, VEC3=3, VEC4=4, MAT4=16)
class Glb:
    def __init__(s, path):
        raw = open(path, 'rb').read(); n = struct.unpack('<I', raw[12:16])[0]; s.j = json.loads(raw[20:20 + n]); s.b = bytearray(raw[28 + n:])
    def view(s, i):
        a = s.j['accessors'][i]; v = s.j['bufferViews'][a['bufferView']]; t = np.dtype(KIND[a['componentType']]); w = WIDE[a['type']]; return np.ndarray((a['count'], w), t, s.b, v.get('byteOffset', 0) + a.get('byteOffset', 0), (v.get('byteStride') or t.itemsize * w, t.itemsize))
    def save(s, path):
        t = json.dumps(s.j, separators=(',', ':')).encode(); t += b' ' * (-len(t) % 4); b = bytes(s.b) + b'\0' * (-len(s.b) % 4); open(path, 'wb').write(struct.pack('<4sII', b'glTF', 2, 28 + len(t) + len(b)) + struct.pack('<I4s', len(t), b'JSON') + t + struct.pack('<I4s', len(b), b'BIN\0') + b)
def turn(q): x, y, z, w = q; return np.array(((1 - 2 * (y * y + z * z), 2 * (x * y - z * w), 2 * (x * z + y * w)), (2 * (x * y + z * w), 1 - 2 * (x * x + z * z), 2 * (y * z - x * w)), (2 * (x * z - y * w), 2 * (y * z + x * w), 1 - 2 * (x * x + y * y))))
g = Glb(A + '/body.glb'); N = g.j['nodes']; up_of = {c: i for i, n in enumerate(N) for c in n.get('children', [])}; G = {}
def whole(i):
    if i not in G:
        n = N[i]; assert 'matrix' not in n; M = np.eye(4); M[:3, :3] = turn(n.get('rotation', (0, 0, 0, 1))) * np.array(n.get('scale', (1, 1, 1))); M[:3, 3] = n.get('translation', (0, 0, 0)); G[i] = (whole(up_of[i]) @ M) if i in up_of else M
    return G[i]
joints = g.j['skins'][0]['joints']; name = lambda i: N[i]['name']; limb = lambda n: n.split('_')[0] in LIMB; sk0 = g.j['skins'][0]; bind = {i: np.linalg.inv(m.reshape(4, 4).T.astype(float)) for i, m in zip(joints, g.view(sk0['inverseBindMatrices']))}; h = {name(i): bind[i][1, 3] for i in joints}      # the pose the skin was shaped in. The nodes themselves stand in the game's rest pose, arms straight out
ft, kn, h0, sh = (h[n] for n in ('foot_l', 'calf_l', 'thigh_l', 'upperarm_l')); r = (HIP - ft) / (h0 - ft); rise = sh - h0      # the same sum as proportion() in make_base.py
X = (-1., 0, ft, kn, h0, h0 + rise * .5, sh, 3.); Y = (-1., 0, ft, ft + (kn - ft) * r, HIP, HIP + (sh - HIP) * .5, sh, 3.); fine = np.arange(-.2, 2.2, .005); soft = np.interp(fine, X, Y) - fine
for _ in range(60): soft[1:-1] = (soft[:-2] + 2 * soft[1:-1] + soft[2:]) / 4
slope = 1 + np.gradient(soft, fine); rises = lambda y: np.interp(y, fine, soft); S = lambda y: np.interp(y, fine, slope)
# width: everything spreads from the middle, so the legs grow thicker and stand apart by the same amount. Nothing changes from the ribs up. Front to back grows a little more than half as much, feet not at all
w_ = WIDER; broad = np.interp(fine, (0, ft, ft + (kn - ft) * .62, kn, kn + (h0 - kn) * .68, h0, h0 + rise * .17, h0 + rise * .55), (w_['feet'], w_['feet'], w_['calves'], w_['knees'], w_['thighs'], w_['hips'], w_['waist'], 1))
for _ in range(60): broad[1:-1] = (broad[:-2] + 2 * broad[1:-1] + broad[2:]) / 4
wide = lambda y: np.interp(y, fine, broad); deep = lambda y: 1 + (wide(y) - 1) * .6 * np.clip((y - ft) / .08, 0, 1); deepest = sorted((bind[i][1, 3], bind[i][2, 3]) for i in joints if name(i) in ('foot_l', 'calf_l', 'thigh_l', 'spine_02', 'spine_03')); middle = lambda y: np.interp(y, *zip(*deepest))
def go(p, at=None):      # where points end up; at: the place whose shift each takes, for things that keep their form
    c = p if at is None else at; y = c[:, 1]; m = middle(y); return p + np.stack([c[:, 0] * (wide(y) - 1), rises(y), (c[:, 2] - m) * (deep(y) - 1)], 1)
print('hips', round(h0, 3), '->', HIP, 'knees', round(kn, 3), '->', round(kn + float(rises(kn)), 3), 'stretch', slope.min().round(2), 'to', slope.max().round(2))
def pieces(p, tri):      # which points hang together, also over the cuts in the paint's layout
    _, k = np.unique(np.round(p * 2e4).astype(np.int64), axis=0, return_inverse=True); k = k.ravel(); own = np.arange(k.max() + 1); e = np.concatenate([tri[:, (0, 1)], tri[:, (1, 2)]]); e = k[e]
    while True:
        m = np.minimum(own[e[:, 0]], own[e[:, 1]]); new = own.copy(); np.minimum.at(new, e[:, 0], m); np.minimum.at(new, e[:, 1], m); new = new[new]
        if (new == own).all(): return np.unique(own[k], return_inverse=True)[1].ravel()
        own = new
for i, n in enumerate(N):
    if 'mesh' not in n or 'skin' not in n: continue
    js = g.j['skins'][n['skin']]['joints']; isarm = np.array([limb(name(k)) for k in js], float)
    for q in g.j['meshes'][n['mesh']]['primitives']:
        a = q['attributes']; P = g.view(a['POSITION']); p = P.astype(float); w = np.zeros(len(p)); tot = np.zeros(len(p))
        for k in range(4):
            if f'JOINTS_{k}' in a: W = g.view(a[f'WEIGHTS_{k}']).astype(float); w += (W * isarm[g.view(a[f'JOINTS_{k}']).astype(int)]).sum(1); tot += W.sum(1)
        free = 1 - np.clip(w / np.maximum(tot, 1e-9), 0, 1); y = p[:, 1]; c = pieces(p, g.view(q['indices']).reshape(-1, 3).astype(int)); m = c.max() + 1; lo, hi = np.full((m, 3), 9.), np.full((m, 3), -9.); np.minimum.at(lo, c, p); np.maximum.at(hi, c, p); ext = hi - lo; level = (ext[:, 1] < STIFF)[c]; small = (ext.max(1) < STIFF)[c]; mid_ = ((lo + hi) / 2)[c]
        seat = np.where(small[:, None], mid_, np.where(level[:, None], np.stack([p[:, 0], mid_[:, 1], p[:, 2]], 1), p)); d = go(p, seat) - p; P[:] = p + d * free[:, None]; s3 = np.stack([np.where(small, 1, wide(y)), np.where(level, 1, S(y)), np.where(small, 1, deep(y))], 1); s3 = 1 + (s3 - 1) * free[:, None]      # a belt keeps its height but follows the waist
        acc = g.j['accessors'][a['POSITION']]; acc['min'], acc['max'] = P.min(0).tolist(), P.max(0).tolist()
        for k in ('NORMAL', 'TANGENT'):      # TANGENT holds the normals light uses
            if k in a: v = g.view(a[k]); u = v[:, :3].astype(float); ln = np.linalg.norm(u, axis=1); u /= s3; v[:, :3] = u * (ln / np.maximum(np.linalg.norm(u, axis=1), 1e-9))[:, None]
        print(n['name'], 'pieces', m, 'stiff', int((ext.max(1) < STIFF).sum()))
new = {}
for i in joints: M = bind[i].copy(); M[:3, 3] = M[:3, 3] if limb(name(i)) else go(M[None, :3, 3])[0]; new[i] = M
for i in joints:
    if i in up_of: u_ = up_of[i]; old = np.array(N[i].get('translation', (0, 0, 0)), float); step_ = (np.linalg.inv(new.get(u_, whole(u_))) @ new[i])[:3, 3] - (np.linalg.inv(bind.get(u_, whole(u_))) @ bind[i])[:3, 3]; N[i]['translation'] = (old + step_).tolist()
for sk in g.j['skins']:
    I = g.view(sk['inverseBindMatrices'])
    for k, i in enumerate(sk['joints']): I[k] = np.linalg.inv(new[i]).T.ravel()
os.makedirs(B, exist_ok=True); g.save(B + '/body.glb')
if os.path.exists(A + '/gear.glb'):      # stiff things worn on the trunk turn and shift with it, never stretch
    t = Glb(A + '/gear.glb')
    for n in t.j['nodes']:
        if 'mesh' not in n or limb(n['name'].split('__')[0]): continue
        T = np.array(n.get('translation', (0, 0, 0)), float); assert 'rotation' not in n and 'scale' not in n and 'matrix' not in n; pr = t.j['meshes'][n['mesh']]['primitives']; Ps = [t.view(q['attributes']['POSITION']) for q in pr]; p = np.concatenate(Ps).astype(float) + T; f = go(p); ca, cb = p.mean(0), f.mean(0); u, _, v = np.linalg.svd((p - ca).T @ (f - cb)); R = v.T @ np.diag((1, 1, np.sign(np.linalg.det(v.T @ u.T)))) @ u.T
        for q, P in zip(pr, Ps):
            P[:] = (P + T - ca) @ R.T + cb - T; acc = t.j['accessors'][q['attributes']['POSITION']]; acc['min'], acc['max'] = P.min(0).tolist(), P.max(0).tolist()
            for k in ('NORMAL', 'TANGENT'):
                if k in q['attributes']: Q = t.view(q['attributes'][k]); Q[:, :3] = Q[:, :3] @ R.T
        print(n['name'], 'shifted', (cb - ca).round(3))
    t.save(B + '/gear.glb')
for f in os.listdir(A):
    if f.endswith('.png'): shutil.copy(f'{A}/{f}', B)
    if f.endswith('.import') and not os.path.exists(f'{B}/{f}'):      # the same settings, an identity of its own
        x = open(f'{A}/{f}', encoding='utf-8').read(); open(f'{B}/{f}', 'w', encoding='utf-8', newline='\n').write(re.sub(r'(?m)^(uid|path[\w.]*|dest_files)=.*\n|^metadata=\{[^}]*\}\n', '', x).replace(f'characters/{FROM}/', f'characters/{TO}/'))
if not os.path.exists(f'{B}/{TO}.tscn'): shutil.copy(f'{A}/{FROM}.tscn', f'{B}/{TO}.tscn')
