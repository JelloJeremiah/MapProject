"""Tints the skin under his hairline in characters/zeke_new/skin.png, so the hair grows out of scalp and not out of bare skin. Run after "make.py outfit zeke_new".
It starts from skin_no_scalp.png of the first Zeke (his tan and his scar), so it can be run again:   python scalp.py"""
import sys, os, json, struct, math; sys.path.append(os.environ.get('OPENCV_FOLDER', 'D:/ComfyUI-3D/opencv')); import cv2, numpy as np
H = os.path.dirname(os.path.dirname(os.path.abspath(__file__))).replace('\\', '/'); O = H + '/../../../characters/zeke_new/'; TINT = (46, 31, 25)
unit = lambda a: a / np.maximum(np.linalg.norm(a, axis=-1, keepdims=True), 1e-9); step = lambda a, b, x: (lambda q: q * q * (3 - 2 * q))(np.clip((np.asarray(x, float) - a) / (b - a), 0, 1)); hl = np.load(H + '/work/hairline.npz')
d = open(O + 'body.glb', 'rb').read(); k = struct.unpack('<I', d[12:16])[0]; j, blob = json.loads(d[20:20 + k]), d[28 + k:]; p = next(p for m in j['meshes'] for p in m['primitives'] if j['materials'][p['material']]['name'] == 'Face_skin')
def get(i, dt, n): a = j['accessors'][i]; v = j['bufferViews'][a['bufferView']]; return np.frombuffer(blob, dt, a['count'] * n, v.get('byteOffset', 0) + a.get('byteOffset', 0)).reshape(-1, n)
P = get(p['attributes']['POSITION'], '<f4', 3).astype(float); uv = get(p['attributes']['TEXCOORD_0'], '<f4', 2).astype(float); F = get(p['indices'], {5121: 'u1', 5123: '<u2', 5125: '<u4'}[j['accessors'][p['indices']]['componentType']], 1).reshape(-1, 3).astype(int)
q = np.stack([P[:, 0], -P[:, 2], P[:, 1]], 1); e = unit((q - hl['C']) / hl['S']); r = math.radians(3); K = np.array((0, math.sin(r), math.cos(r))); E2 = np.array((0, -math.cos(r), math.sin(r)))
phi = np.degrees(np.arccos(np.clip(e @ K, -1, 1))); side = np.abs(np.degrees(np.arctan2(e[:, 0], e @ E2))); amount = (1 - step(-2, 8, phi - np.interp(side, hl['lx'], hl['ly']))) * (1 - step(64, 76, side))
pic = cv2.imread(H + '/../zeke/skin_no_scalp.png', -1); h, w = pic.shape[:2]; mask = np.zeros((h, w), np.float32)
for t in F:
    if amount[t].max() <= 0: continue
    g = uv[t] * (w, h); x0, y0 = np.maximum(np.floor(g.min(0)).astype(int) - 1, 0); x1, y1 = np.ceil(g.max(0)).astype(int) + 2; yy, xx = np.mgrid[y0:min(y1, h), x0:min(x1, w)] + .5; det = (g[1, 0] - g[0, 0]) * (g[2, 1] - g[0, 1]) - (g[2, 0] - g[0, 0]) * (g[1, 1] - g[0, 1])
    if abs(det) < 1e-9: continue
    b = ((xx - g[0, 0]) * (g[2, 1] - g[0, 1]) - (g[2, 0] - g[0, 0]) * (yy - g[0, 1])) / det; c = ((g[1, 0] - g[0, 0]) * (yy - g[0, 1]) - (xx - g[0, 0]) * (g[1, 1] - g[0, 1])) / det; on = (b > -.05) & (c > -.05) & (b + c < 1.05); box = mask[y0:min(y1, h), x0:min(x1, w)]; box[on] = np.maximum(box[on], np.clip(amount[t[0]] * (1 - b - c) + amount[t[1]] * b + amount[t[2]] * c, 0, 1)[on])
mask = cv2.GaussianBlur(mask, (0, 0), 2)[..., None]; pic[..., :3] = (pic[..., :3] * (1 - mask) + np.array(TINT[::-1]) * mask).astype(np.uint8); cv2.imwrite(O + 'skin.png', pic); print('LOOK scalp covers', round(float(mask.mean()), 3))
