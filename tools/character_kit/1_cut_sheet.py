"""Cuts a four-sided character drawing into front, right, back and left, each on black, all at one scale.
python 1_cut_sheet.py <drawing> <work folder> [order, default front,right,back,left]"""
import sys, os
sys.path += [os.environ.get('OPENCV_FOLDER', 'D:/ComfyUI-3D/opencv')]
import cv2, numpy as np
src, W = sys.argv[1:3]; order = (sys.argv[3] if len(sys.argv) > 3 else 'front,right,back,left').split(',')
im = cv2.imdecode(np.fromfile(src, np.uint8), 1); H, L = im.shape[:2]; lab = cv2.cvtColor(im, cv2.COLOR_BGR2LAB).astype(np.float32)
rim = np.concatenate([lab[:8].reshape(-1, 3), lab[:, :8].reshape(-1, 3), lab[:, -8:].reshape(-1, 3)]); paper = np.median(rim, 0)
far = cv2.GaussianBlur(np.linalg.norm(lab - paper, axis=2), (0, 0), .8); T = max(9, np.percentile(np.linalg.norm(rim - paper, axis=1), 98) * 1.25)
solid = (far > T).astype(np.uint8); solid = cv2.morphologyEx(solid, cv2.MORPH_OPEN, np.ones((4, 1), np.uint8))       # ruled lines across the page are thinner than this
out = cv2.copyMakeBorder(1 - solid, 1, 1, 1, 1, cv2.BORDER_CONSTANT, value=1); n, l, st, _ = cv2.connectedComponentsWithStats(out, connectivity=4); outside = (l == l[0, 0])[1:-1, 1:-1]
for i in range(1, n):       # gaps closed in by an arm or a scarf are paper too
    if i != l[0, 0] and st[i, 4] > 40:
        q = (l == i)[1:-1, 1:-1]
        if np.median(far[q]) < T * .45: outside |= q
m = cv2.morphologyEx((~outside).astype(np.uint8), cv2.MORPH_OPEN, np.ones((3, 3), np.uint8)); n, l, st, _ = cv2.connectedComponentsWithStats(m)
big = sorted((i for i in range(1, n) if st[i, 3] > H * .4), key=lambda i: st[i, 0])
if len(big) != len(order): sys.exit(f'found {len(big)} whole figures, expected {len(order)}: the figures must not touch each other or the edge of the page')
size = max(max(st[i, 2], st[i, 3]) for i in big); k = 990 / size; base = max(st[i, 1] + st[i, 3] for i in big)
for name, i in zip(order, big):
    x, y, w, h = st[i, :4]; q = (l == i).astype(np.uint8); q = cv2.erode(q, np.ones((3, 3), np.uint8)); q = cv2.GaussianBlur(q.astype(np.float32), (0, 0), .6)[..., None]
    M = np.float32([[k, 0, 512 - k * (x + w / 2)], [0, k, 1007 - k * base]]); a = cv2.warpAffine(im.astype(np.float32) * q, M, (1024, 1024), flags=cv2.INTER_CUBIC); b = cv2.warpAffine(q, M, (1024, 1024))
    cv2.imwrite(f'{W}/{name}.png', np.clip(np.dstack([a, b * 255]), 0, 255).astype(np.uint8)); print(name, 'figure', w, 'x', h, 'pixels')
sheet = np.hstack([cv2.imread(f'{W}/{o}.png')[:, 112:912] for o in order]); sheet[(sheet.sum(2) == 0)] = (90, 0, 90); cv2.imwrite(f'{W}/check_cut.jpg', cv2.resize(sheet, None, fx=.6, fy=.6))
