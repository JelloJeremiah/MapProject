"""Turns the smudgy picture of a sculpted outfit into clean cel-shaded paint: flat colors, crisp borders, thin seams and one tone of folds.
python clean_clothes.py <characters/name/paint.png> <out.png> [colors] [clothes.json body.glb]
clothes.json may say where dark cloth is surely black, or surely not, as boxes on the body in metres: {"black": [[x0, x1, y0, y1, z0, z1]], "not_black": [...]}
Taste settings are just below."""
import sys, os
sys.path += [os.environ.get('OPENCV_FOLDER', 'D:/ComfyUI-3D/opencv')]
import cv2, json, struct, numpy as np
ZONES = [a for a in sys.argv[3:] if a.endswith(('.json', '.glb'))]; sys.argv = [a for a in sys.argv if a not in ZONES]
COLORS = int(sys.argv[3]) if len(sys.argv) > 3 else 36      # how many flat colors the outfit is reduced to
LEATHER = 21.0      # separate dark pieces below this lightness (0 to 100) turn black, such as belts and boots; 0 leaves them alone
SMALLEST = 90      # spots smaller than this many dots (at 2048) join their surroundings, unless their color stands out, such as gold stitching
FOLD, FOLD_AT = .84, .11      # how dark a fold is, and how much darker than its surroundings the sculpt must be there
SEAM, SEAM_AT = .50, .30      # the same for thin seams
DETAIL = 15      # thin things whose color differs this much from the cloth stay as they are, such as gold stitching
RICHER = 1.12      # colors a little purer than the sculpt's

src = cv2.imread(sys.argv[1])[..., :3]; full = src.shape[:2]; N = 2048; im = cv2.resize(src, (N, N), interpolation=cv2.INTER_AREA)
empty = cv2.erode((im.max(2) < 5).astype(np.uint8), np.ones((5, 5))); n, spots, stats, _ = cv2.connectedComponentsWithStats(empty); wide_ = stats[:, 4] > 400; wide_[0] = False; empty = cv2.dilate(wide_[spots].astype(np.uint8), np.ones((9, 9))) > 0      # the black between the pieces is not cloth
im[empty] = cv2.inpaint(cv2.resize(im, (512, 512), interpolation=cv2.INTER_NEAREST), cv2.resize(cv2.dilate(empty.astype(np.uint8), np.ones((9, 9))), (512, 512), interpolation=cv2.INTER_NEAREST), 3, cv2.INPAINT_TELEA).repeat(4, 0).repeat(4, 1)[empty]
soft = np.dstack([cv2.medianBlur(im[..., i], 9) for i in range(3)]); soft = cv2.pyrMeanShiftFiltering(soft, 9, 20, maxLevel=2); soft = cv2.bilateralFilter(cv2.medianBlur(soft, 7), 9, 25, 9); lab = cv2.cvtColor(soft.astype(np.float32) / 255, cv2.COLOR_BGR2LAB)
# colors count more than light and dark, so a shadow is not taken for another cloth
weight = np.array([.48, 1.5, 1.5], np.float32); data = (lab * weight).reshape(-1, 3); rng = np.random.default_rng(3); real = data[~empty.ravel()]; some = real[rng.choice(len(real), 60000, False)]; cv2.setRNGSeed(3)
_, _, centres = cv2.kmeans(some, COLORS, None, (3, 40, .1), 3, cv2.KMEANS_PP_CENTERS)
keep = []      # near-equal colors become one, dark ones sooner, or dark cloth turns out blotchy
for c in centres:
    if all(np.linalg.norm(c - k) > (15.0 if max(c[0], k[0]) < 19 else 9.0) for k in keep): keep.append(c)
centres = np.array(keep); label = np.concatenate([((d[:, None] - centres[None]) ** 2).sum(-1).argmin(1) for d in np.array_split(data, 64)]).reshape(N, N)
# borders: each color's area is rounded off, and the strongest wins
score = np.stack([cv2.GaussianBlur((label == k).astype(np.float32), (0, 0), 2.2) for k in range(len(centres))]); label = score.argmax(0)
for k in range(len(centres)):
    n, spots, stats, _ = cv2.connectedComponentsWithStats((label == k).astype(np.uint8), connectivity=4)
    small = np.nonzero(stats[:, 4] < SMALLEST)[0]; small = small[small > 0]
    if not len(small): continue
    gone = np.isin(spots, small); others = score.copy(); others[k] = -1; near = others.argmax(0); far = np.linalg.norm(centres[near] - centres[k], axis=-1) > 26; label = np.where(gone & ~far, near, label)
# a warmer or lighter patch in the middle of dark cloth is still that cloth
real_lab = centres / weight
for k in np.nonzero(real_lab[:, 0] < 36)[0]:
    n, spots, stats, _ = cv2.connectedComponentsWithStats((label == k).astype(np.uint8), connectivity=4)
    for b in range(1, n):
        x, y, w, h = [int(v) for v in stats[b, :4]]; x0, y0 = max(x - 4, 0), max(y - 4, 0); box = (slice(y0, y + h + 4), slice(x0, x + w + 4)); me = (spots[box] == b).astype(np.uint8); ring = (cv2.dilate(me, np.ones((7, 7))) > 0) & (me == 0); near = np.bincount(label[box][ring], minlength=len(centres)); most = int(near.argmax())
        if near.sum() and near[most] > .8 * near.sum() and np.linalg.norm(real_lab[most] - real_lab[k]) < 17: label[box] = np.where(me > 0, most, label[box])
# belts, straps and boots: separate dark pieces that are darker than the rest become black leather
if LEATHER:
    gap = cv2.dilate((im.max(2) < 6).astype(np.uint8), np.ones((3, 3))) > 0      # the thin black between pieces
    n, spots, stats, _ = cv2.connectedComponentsWithStats((np.isin(label, np.nonzero(real_lab[:, 0] < 36)[0]) & ~empty & ~gap).astype(np.uint8), connectivity=4); black = np.zeros(n, bool)
    for b in range(1, n):
        if stats[b, 4] > 250: x, y, w, h = [int(v) for v in stats[b, :4]]; box = (slice(y, y + h), slice(x, x + w)); black[b] = np.median(lab[box][spots[box] == b][:, 0]) < LEATHER
    grown = cv2.dilate(black[spots].astype(np.uint8), np.ones((7, 7))) > 0; label = np.where(black[spots] | grown & gap, len(centres), label); centres = np.vstack([centres, np.array([[15., .8, -.8]], np.float32) * weight])
if ZONES and LEATHER:
    d = open(ZONES[1], 'rb').read(); q = struct.unpack('<I', d[12:16])[0]; j = json.loads(d[20:20 + q]); B = d[28 + q:]; boxes = json.load(open(ZONES[0]))
    def get(i): a = j['accessors'][i]; v = j['bufferViews'][a['bufferView']]; c = {'SCALAR': 1, 'VEC2': 2, 'VEC3': 3}[a['type']]; return np.frombuffer(B, {5121: 'u1', 5123: '<u2', 5125: '<u4', 5126: '<f4'}[a['componentType']], a['count'] * c, v.get('byteOffset', 0) + a.get('byteOffset', 0)).reshape(-1, c)
    parts = [p for m in j['meshes'] for p in m['primitives'] if j['materials'][p['material']]['name'] == 'Paint']; dark = np.isin(label, np.nonzero(np.append(real_lab[:, 0] < 36, True))[0]); brown = int(np.bincount(label[dark & (label < len(centres) - 1)]).argmax())
    for kind, new in (('not_black', brown), ('black', len(centres) - 1)):
        mask = np.zeros((N, N), np.uint8)
        for p in parts:
            tri = get(p['indices']).reshape(-1, 3).astype(int); mid = get(p['attributes']['POSITION'])[tri].mean(1); uv = get(p['attributes']['TEXCOORD_0'])
            for x0, x1, y0, y1, z0, z1 in boxes.get(kind, []): cv2.fillPoly(mask, list((uv[tri[((mid >= [x0, y0, z0]) & (mid <= [x1, y1, z1])).all(1)]] * N).round().astype(np.int32)), 1)
        mask = cv2.dilate(mask, np.ones((3, 3))) > 0; label = np.where(mask & dark & ((label == len(centres) - 1) if kind == 'not_black' else True), new, label)
flat = np.zeros_like(lab)
for k in range(len(centres)):
    m = (label == k) & ~empty
    if not m.any(): m = label == k
    if m.any(): t = lab[m]; flat[label == k] = np.median(t[t[:, 0] >= np.percentile(t[:, 0], 72)], 0)      # the lit color; shadows come from the game's light
flat[..., 1:] *= RICHER
# folds: where the sculpt is broadly darker than the rest of the same cloth
L = cv2.cvtColor(im.astype(np.float32) / 255, cv2.COLOR_BGR2LAB)[..., 0]; same = lambda a, s: sum(cv2.GaussianBlur(np.where(label == k, a, 0).astype(np.float32), (0, 0), s) * (label == k) / np.maximum(cv2.GaussianBlur((label == k).astype(np.float32), (0, 0), s), 1e-3) for k in range(len(centres)))
near, wide = same(L, 5), same(L, 42); fold = (cv2.GaussianBlur(((wide - near) / np.maximum(wide, 34) > FOLD_AT).astype(np.float32), (0, 0), 5.0) > .5).astype(np.uint8); n, spots, stats, _ = cv2.connectedComponentsWithStats(fold); big = stats[:, 4] > 900; big[0] = False; fold = cv2.GaussianBlur(big[spots].astype(np.float32), (0, 0), 1.6); fold = np.clip((fold - .5) * 3 + .5, 0, 1)
# seams: thin dark lines, measured against the cloth around them so they are found on dark cloth too
thin = cv2.morphologyEx(cv2.GaussianBlur(L, (0, 0), .8), cv2.MORPH_BLACKHAT, cv2.getStructuringElement(cv2.MORPH_ELLIPSE, (13, 13))) / np.maximum(cv2.blur(L, (21, 21)), 14); line = (thin > SEAM_AT * .7).astype(np.uint8); n, spots, stats, _ = cv2.connectedComponentsWithStats(line, connectivity=8); strong = np.zeros(n, bool); strong[np.unique(spots[thin > SEAM_AT])] = True
long = np.maximum(stats[:, 2], stats[:, 3]); good = strong & (long > 40) & (stats[:, 4] < np.maximum(7.5 * long, .30 * stats[:, 2] * stats[:, 3])); good[0] = False; line = cv2.GaussianBlur(good[spots].astype(np.float32), (0, 0), .9); line = np.clip((line - .42) * 3 + .5, 0, 1)
# thin things of another color
lab_im = cv2.cvtColor(im.astype(np.float32) / 255, cv2.COLOR_BGR2LAB); around = np.dstack([cv2.medianBlur(im[..., i], 31) for i in range(3)]); other = np.linalg.norm((lab_im - cv2.cvtColor(around.astype(np.float32) / 255, cv2.COLOR_BGR2LAB))[..., 1:], axis=-1); stitch = cv2.GaussianBlur((other > DETAIL).astype(np.float32), (0, 0), .8); stitch = np.clip((stitch - .4) * 3 + .5, 0, 1)[..., None]
bgr = np.clip(cv2.cvtColor(flat.astype(np.float32), cv2.COLOR_LAB2BGR), 0, 1); tint = np.array([1.05, .97, .98], np.float32)      # folds lean cool, like the game's shadows
bgr = bgr * (1 - fold[..., None] * (1 - FOLD * tint)) * (1 - line[..., None] * (1 - SEAM)); own = np.clip(im.astype(np.float32) / 255 * 1.08, 0, 1); bgr = bgr * (1 - stitch) + own * stitch; bgr = cv2.GaussianBlur(bgr, (0, 0), .6)
cv2.imwrite(sys.argv[2], cv2.resize((np.clip(bgr, 0, 1) * 255).round().astype('uint8'), full[::-1], interpolation=cv2.INTER_CUBIC)); print('LOOK', len(centres), 'colors;', round(float(fold.mean()), 3), 'folds;', round(float(line.mean()), 3), 'seams')
