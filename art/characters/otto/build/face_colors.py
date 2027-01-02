"""Otto's eyes (green, with a glow of gold in the middle) and his dark brows, from the base's own pictures, so it can be run again.   python face_colors.py"""
import sys, os; sys.path.append(os.environ.get('OPENCV_FOLDER', 'D:/ComfyUI-3D/opencv')); import cv2, numpy as np
H = os.path.dirname(os.path.dirname(os.path.abspath(__file__))).replace('\\', '/'); G = H + '/../../..'; sys.path.insert(0, G + '/tools/character_kit'); from face_paint import paint_iris
IRIS, GOLD, BROW = (62, 138, 100), (226, 196, 96), (62, 40, 30); ease = lambda a, b, v: (lambda t: t * t * (3 - 2 * t))(np.clip((v - a) / (b - a), 0, 1))
p = cv2.imread(G + '/characters/base_man/iris.png', -1); r = paint_iris(p[..., 2::-1].astype(float), p[..., 3], IRIS); h, w = p.shape[:2]; yy, xx = np.mgrid[:h, :w]; m = p[..., 3] > 128
for x0, x1 in ((0, w // 2), (w // 2, w)):
    ys, xs = np.where(m[:, x0:x1]); X = (xx - xs.mean() - x0) / (np.ptp(xs) / 2); Y = (yy - (ys.min() + ys.max()) / 2) / (np.ptp(ys) / 2); d = np.hypot(X, Y); here = ((xx >= x0) & (xx < x1))[..., None]
    k = (1 - ease(.34, .62, d))[..., None] * .55 * here; r = r * (1 - k) + np.array((138, 170, 84.)) * k; k = (1 - ease(.17, .22, d))[..., None] * here; r = r * (1 - k) + np.array(GOLD, float) * k
cv2.imwrite(G + '/characters/otto/iris.png', np.dstack([np.clip(r[..., ::-1], 0, 255), p[..., 3:]]).astype(np.uint8))
b = cv2.imread(G + '/characters/base_man/brow.png', -1); on = b[..., 3] > 200; b[..., :3] = np.clip(b[..., :3] * (np.array(BROW[::-1], float) / np.maximum(np.median(b[on][:, :3], 0), 1)), 0, 255); cv2.imwrite(G + '/characters/otto/brow.png', b); print('LOOK eyes and brows')
