"""Puts the strands of hair_strands.py on Zeke: python hair_strands.py work/hair.glb work/hair.npz, then python hair_game.py, then make.py face zeke.
It swaps the mesh Hair in body_unfinished.glb and before_outfit.glb (skeleton and swinging bones stay as they are), paints characters/zeke/hair.png
from hair_streaks.py's hair_paint.png, and tints the skin at the hairline in skin.png (run scar.py first if that is ever made anew)."""
import sys, os, json, struct, math, shutil; sys.path.append('D:/ComfyUI-3D/opencv'); import cv2, numpy as np
A = os.path.dirname(os.path.abspath(__file__)).replace('\\', '/') + '/'; O = A + '../../../characters/zeke/'
CHAINS = [68, 112, 150, 180, 210, 248, 292]; SIDE = 97      # hair further round the head than SIDE swings
WIDE = .76; TINT = (46, 31, 25); DARK = np.array((.66, .60, .76))      # the game's sun brightens the picture, so it is kept darker. how much of the picture's width one trip round the head takes; the scalp's color
unit = lambda a: a / np.maximum(np.linalg.norm(a, axis=-1, keepdims=True), 1e-9); step = lambda a, b, x: (lambda q: q * q * (3 - 2 * q))(np.clip((np.asarray(x, float) - a) / (b - a), 0, 1))
z = np.load(A + 'work/hair.npz'); V, N, T, U, U2, W, J = [], [], [], [], [], [], []; at = 0; C = np.array((0, .0125, 1.765)); flips = 0
for i in range(int(z['n'])):
    v, f, u = z[f'V{i}'].astype(float), z[f'F{i}'].astype(int), z[f'U{i}'].astype(float); shell = len(v) > 1000; a, b, c = v[f[:, 0]], v[f[:, 1]], v[f[:, 2]]; n = np.cross(b - a, c - a)
    if (((a + b + c) / 3 - (C if shell else v.mean(0))) * n).sum() < 0: f = f[:, ::-1]; n = -n; flips += 1
    m = np.zeros_like(v); [np.add.at(m, f[:, k], n) for k in range(3)]
    if shell: m = m.reshape(-1, 97, 3); m[:, 0] += m[:, -1]; m[:, -1] = m[:, 0]; m = m.reshape(-1, 3)
    e = v[-10:].mean(0) - C; way = math.degrees(math.atan2(e[0], -e[1])) % 360; side = abs((way + 180) % 360 - 180); ch = int(np.argmin([abs((way - q + 180) % 360 - 180) for q in CHAINS])); on = side > SIDE and not shell
    one = 1 - step(1.690, 1.750, v[:, 2]) if on else np.zeros(len(v)); two = 1 - step(1.640, 1.690, v[:, 2])
    W.append(np.stack([1 - one, one * (1 - two), one * two, 0 * one], 1)); J.append(np.tile([-1, ch * 2, ch * 2 + 1, -1], (len(v), 1)))
    V.append(v); N.append(unit(m)); T.append(f + at); at += len(v); U.append(np.stack([(u[:, 0] - .5) * WIDE + .5, 1 - u[:, 1]], 1)); U2.append(np.tile([.45 if shell else 0, (i * .618) % 1], (len(v), 1)))
V, N, T, U, U2, W, J = map(np.concatenate, (V, N, T, U, U2, W, J)); turn = lambda a: np.stack([a[:, 0], a[:, 2], -a[:, 1]], 1); print('hair', len(V), 'points', len(T), 'triangles, turned round', flips, 'u', U[:, 0].min().round(3), U[:, 0].max().round(3), 'lowest', V[:, 2].min().round(3))
for name in ('body_unfinished.glb', 'before_outfit.glb'):
    d = open(A + name, 'rb').read(); k = struct.unpack('<I', d[12:16])[0]; j, blob = json.loads(d[20:20 + k]), bytearray(d[28 + k:]); m = next(m for m in j['meshes'] for p in m['primitives'] if j['materials'][p['material']]['name'] == 'Hair'); p = next(p for p in m['primitives'] if j['materials'][p['material']]['name'] == 'Hair')
    names = [j['nodes'][q]['name'] for q in j['skins'][0]['joints']]; bones = [names.index(f'hair_lock{i}_{q}') for i in range(len(CHAINS)) for q in (1, 2)]; head = names.index('Head'); Jn = np.where(J < 0, head, np.array(bones)[np.maximum(J, 0)]); Jn[:, 3] = 0
    def put(v, kind, shape, dt, target=34962):
        v = np.ascontiguousarray(v, dt); blob.extend(b'\0' * (-len(blob) % 4)); j['bufferViews'].append(dict(buffer=0, byteOffset=len(blob), byteLength=v.nbytes, target=target)); blob.extend(v.tobytes()); a = dict(bufferView=len(j['bufferViews']) - 1, componentType=kind, count=len(v), type=shape)
        if shape == 'VEC3': a.update(min=v.min(0).tolist(), max=v.max(0).tolist())
        j['accessors'].append(a); return len(j['accessors']) - 1
    p.pop('targets', None); p['attributes'] = dict(POSITION=put(turn(V), 5126, 'VEC3', '<f4'), NORMAL=put(turn(N), 5126, 'VEC3', '<f4'), TEXCOORD_0=put(U, 5126, 'VEC2', '<f4'), TEXCOORD_1=put(U2, 5126, 'VEC2', '<f4'), JOINTS_0=put(Jn, 5121, 'VEC4', 'u1'), WEIGHTS_0=put(W, 5126, 'VEC4', '<f4')); p['indices'] = put(T.reshape(-1, 1), 5125, 'SCALAR', '<u4', 34963)
    blob.extend(b'\0' * (-len(blob) % 4)); j['buffers'][0]['byteLength'] = len(blob); t = json.dumps(j, separators=(',', ':')).encode(); t += b' ' * (-len(t) % 4)
    open(A + name, 'wb').write(struct.pack('<4sII', b'glTF', 2, 28 + len(t) + len(blob)) + struct.pack('<I4s', len(t), b'JSON') + t + struct.pack('<I4s', len(blob), b'BIN\0') + blob); print('LOOK put in', name)
# the picture: once round the head in the middle, the rest repeated at both sides, so nothing breaks at the back
im = cv2.imread(A + 'hair_paint.png')[..., :3]; h, w = im.shape[:2]; cols = ((np.arange(w) + .5) / w - .5) / WIDE + .5; im = im.astype(np.float32); im = im * DARK + (im.mean(2, keepdims=True) - im) * DARK * .12; cv2.imwrite(O + 'hair.png', np.clip(im, 0, 255).astype(np.uint8)[:, (np.floor((cols % 1) * w)).astype(int)])
# the skin turns to scalp under the hairline
d = open(A + 'body_before_strands.glb', 'rb').read(); k = struct.unpack('<I', d[12:16])[0]; j, blob = json.loads(d[20:20 + k]), d[28 + k:]; p = next(p for m in j['meshes'] for p in m['primitives'] if j['materials'][p['material']]['name'] == 'Face_skin')
def get(i, dt, n): a = j['accessors'][i]; v = j['bufferViews'][a['bufferView']]; return np.frombuffer(blob, dt, a['count'] * n, v.get('byteOffset', 0) + a.get('byteOffset', 0)).reshape(-1, n)
P = get(p['attributes']['POSITION'], '<f4', 3).astype(float); uv = get(p['attributes']['TEXCOORD_0'], '<f4', 2).astype(float); F = get(p['indices'], {5121: 'u1', 5123: '<u2', 5125: '<u4'}[j['accessors'][p['indices']]['componentType']], 1).reshape(-1, 3).astype(int)
q = np.stack([P[:, 0], -P[:, 2], P[:, 1]], 1); q[:, 2] = np.where(q[:, 2] > 1.765, 1.765 + (q[:, 2] - 1.765) * .77, q[:, 2]); e = unit((q - C) / (.081, .104, .086)); r = math.radians(3); K = np.array((0, math.sin(r), math.cos(r))); E2 = np.array((0, -math.cos(r), math.sin(r)))
phi = np.degrees(np.arccos(np.clip(e @ K, -1, 1))); side = np.abs(np.degrees(np.arctan2(e[:, 0], e @ E2))); low = np.interp(side, z['lx'], z['ly']); amount = (1 - step(-2, 8, phi - low)) * (1 - step(64, 76, side))
pic = cv2.imread(O + 'skin.png', -1)
if os.path.exists(A + 'skin_no_scalp.png'): pic = cv2.imread(A + 'skin_no_scalp.png', -1)
else: cv2.imwrite(A + 'skin_no_scalp.png', pic)
h, w = pic.shape[:2]; mask = np.zeros((h, w), np.float32)
for t in F:
    if amount[t].max() <= 0: continue
    g = uv[t] * (w, h); x0, y0 = np.floor(g.min(0)).astype(int) - 1; x1, y1 = np.ceil(g.max(0)).astype(int) + 2; x0, y0 = max(x0, 0), max(y0, 0); yy, xx = np.mgrid[y0:min(y1, h), x0:min(x1, w)] + .5; det = (g[1, 0] - g[0, 0]) * (g[2, 1] - g[0, 1]) - (g[2, 0] - g[0, 0]) * (g[1, 1] - g[0, 1])
    if abs(det) < 1e-9: continue
    b = ((xx - g[0, 0]) * (g[2, 1] - g[0, 1]) - (g[2, 0] - g[0, 0]) * (yy - g[0, 1])) / det; c = ((g[1, 0] - g[0, 0]) * (yy - g[0, 1]) - (xx - g[0, 0]) * (g[1, 1] - g[0, 1])) / det; on = (b > -.05) & (c > -.05) & (b + c < 1.05); box = mask[y0:min(y1, h), x0:min(x1, w)]; box[on] = np.maximum(box[on], np.clip(amount[t[0]] * (1 - b - c) + amount[t[1]] * b + amount[t[2]] * c, 0, 1)[on])
mask = cv2.GaussianBlur(mask, (0, 0), 2)[..., None]; pic[..., :3] = (pic[..., :3] * (1 - mask) + np.array(TINT[::-1]) * mask).astype(np.uint8); cv2.imwrite(O + 'skin.png', pic); print('LOOK scalp covers', round(float(mask.mean()), 3), 'of the skin picture')
