"""Once, before the garments: says which parts of the old one-piece sculpt are hair (head.npz) and keeps the picture of headband, eyepatch and earrings (trim.png).
python -I prepare.py        Hair is found by color, as finish_head.py does it, so the approved head stays exactly as it was."""
import sys, os, json, struct; sys.path.append(os.environ.get('OPENCV_FOLDER', 'D:/ComfyUI-3D/opencv'))
import cv2, numpy as np
B = os.path.dirname(os.path.abspath(__file__)).replace('\\', '/'); H = os.path.dirname(B); GAME = os.path.dirname(os.path.dirname(os.path.dirname(H)))
src = H + '/before_outfit.glb' if os.path.exists(H + '/before_outfit.glb') else H + '/body_unfinished.glb'
raw = open(src, 'rb').read(); n = struct.unpack('<I', raw[12:16])[0]; j = json.loads(raw[20:20 + n]); blob = raw[28 + n:]; KIND = {5121: 'u1', 5123: '<u2', 5125: '<u4', 5126: '<f4'}; WIDE = dict(SCALAR=1, VEC2=2, VEC3=3, VEC4=4)
def get(i): a = j['accessors'][i]; w = WIDE[a['type']]; return np.frombuffer(blob, KIND[a['componentType']], a['count'] * w, j['bufferViews'][a['bufferView']].get('byteOffset', 0) + a.get('byteOffset', 0)).reshape(-1, w)
paint = cv2.imread(H + '/paint_unfinished.png')[..., :3]; hsv = cv2.cvtColor(paint, cv2.COLOR_BGR2HSV); h, wd = paint.shape[:2]; lo, hi = 0, 13; is_hair = ((hsv[..., 0] >= lo) & (hsv[..., 0] <= hi) & (hsv[..., 1] > 95)).astype(np.float32)
node = next(q for q in j['nodes'] if q['name'] == 'Body'); joints = [j['nodes'][k]['name'] for k in j['skins'][node['skin']]['joints']]; head = joints.index('Head'); hairs, trims, uvs = [], [], []
for p in j['meshes'][node['mesh']]['primitives']:
    at = p['attributes']; uv, tri = get(at['TEXCOORD_0']).astype(float) * (wd, h), get(p['indices']).reshape(-1, 3).astype(int); own = (get(at['WEIGHTS_0']) * (get(at['JOINTS_0']) == head)).sum(1); pos = get(at['POSITION']); share = np.mean([is_hair[tuple(np.clip(np.einsum('k,ikj->ij', np.array(k), uv[tri])[:, ::-1].astype(int), 0, (h - 1, wd - 1)).T)] for k in ((.34, .33, .33), (.7, .15, .15), (.15, .7, .15), (.15, .15, .7))], 0); on = own[tri].min(1) > .3
    key = np.unique((pos / 2e-5).round().astype(np.int64), axis=0, return_inverse=True)[1].ravel()[tri]; m = key.max() + 1
    for _ in range(6):
        v, c = np.zeros(m), np.zeros(m); [(np.add.at(v, key[:, k], share), np.add.at(c, key[:, k], 1)) for k in range(3)]; share = .4 * share + .6 * (v / np.maximum(c, 1))[key].mean(1)
    mid = pos[tri].mean(1)[:, [0, 2, 1]] * (1, -1, 1); pick = on & (share > .5); rest = on & ~pick; hairs.append(mid[pick]); trims.append(mid[rest]); uvs.append(uv[tri[rest]])
np.savez_compressed(B + '/head.npz', hair=np.concatenate(hairs).astype(np.float32), trim=np.concatenate(trims).astype(np.float32)); t = np.concatenate(trims); print('hair', sum(map(len, hairs)), 'trim', len(t), t.min(0).round(3), t.max(0).round(3))
out = B + '/trim.png'
if not os.path.exists(out):      # from the picture he wore before
    now = cv2.imread(f'{GAME}/characters/jericho/paint.png')[..., :3]; k = now.shape[0] / h; mask = np.zeros(now.shape[:2], np.uint8); [cv2.fillConvexPoly(mask, np.round(q * k).astype(np.int32), 255) for q in np.concatenate(uvs)]; mask = cv2.dilate(mask, np.ones((9, 9))); now[mask == 0] = 0; cv2.imwrite(out, now); print('kept', now.shape)
