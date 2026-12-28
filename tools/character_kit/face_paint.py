"""How eyes and skin of built faces are painted. To repaint a finished character: python face_paint.py <characters/name> [r g b of the iris]"""
import sys, os
sys.path += [os.environ.get('OPENCV_FOLDER', 'D:/ComfyUI-3D/opencv')]
import cv2, numpy as np
ease = lambda a, b, v: (lambda t: t * t * (3 - 2 * t))(np.clip((v - a) / (b - a), 0, 1))

def paint_iris(r, alpha, colour):
    """A clear, bright iris: dark rim, fine rays, a second ring around a small pupil, shade under the lid, light pooled below."""
    r = r.astype(float).copy(); col = np.array(colour, float); grey = col.mean(); col = np.clip(grey + (col - grey) * 1.35, 0, 255); h, w = alpha.shape; yy, xx = np.mgrid[:h, :w]; m = alpha > 128
    dark, light = col * .30, np.clip(col * 1.10 + 62, 0, 255)
    for x0, x1 in ((0, w // 2), (w // 2, w)):
        ys, xs = np.where(m[:, x0:x1])
        if not len(xs): continue
        X = (xx - xs.mean() - x0) / (np.ptp(xs) / 2); Y = (yy - (ys.min() + ys.max()) / 2) / (np.ptp(ys) / 2); d = np.hypot(X, Y); a = np.arctan2(Y, X); here = (xx >= x0) & (xx < x1)
        rays = .5 + .5 * np.sin(a * 23 + 2.2 * np.sin(a * 5)) * np.sin(a * 37 + 1); p = np.ones((h, w, 3)) * np.clip(col * 1.08 + 12, 0, 255)
        def put(k, c): nonlocal p; k = np.clip(k, 0, 1)[..., None]; p = p * (1 - k) + np.array(c, float) * k
        put(ease(.0, .9, Y) * .75, light); put(rays * ease(.35, .60, d) * (1 - ease(.70, .88, d)) * .28, light); put(ease(.25, -.75, Y) * .62, dark)
        put((1 - ease(.025, .055, np.abs(d - .47))) * .55, dark); put(ease(.80, .90, d) * .92, dark * .75); put(1 - ease(.27, .33, d), dark * .35)
        put(1 - ease(.8, 1.1, np.hypot((X + .36) / .23, (Y + .24) / .19)), (255, 254, 250)); put((1 - ease(.7, 1.2, np.hypot((X - .38) / .12, (Y - .42) / .10))) * .8, (255, 254, 250))
        r[here] = p[here]
    return r

def shade_white(r):
    """The shadow of the upper lid on the white of the eye."""
    h = r.shape[0]; y = np.mgrid[:h, :r.shape[1]][0] / h; return r * (1 - (ease(.66, .50, y) * .26)[..., None] * np.array((.75, .95, .85)))

def clear_mouth(r):
    """Takes the old line of the mouth off the skin, down to plain skin."""
    n = r.shape[0]; a, b, c, d = (int(n * v) for v in (.725, .785, .40, .60)); m = np.zeros(r.shape[:2], np.float32); m[a:b, c:d] = 1; m = cv2.GaussianBlur(m, (0, 0), 4)[..., None]; plain = r.copy().astype(float)
    t = np.linspace(0, 1, b - a + 40)[:, None, None]; plain[a - 20:b + 20] = r[a - 20] * (1 - t) + r[b + 20] * t
    return r * (1 - m) + plain * m

if __name__ == '__main__':
    where = sys.argv[1]
    for n in ('iris', 'white', 'skin'):
        p = cv2.imread(f'{where}/{n}.png', -1); r = p[..., 2::-1].astype(float)
        if n == 'iris':
            h, w = p.shape[:2]; r = paint_iris(r, p[..., 3], [float(v) for v in sys.argv[2:5]] if len(sys.argv) > 4 else np.median(r[int(h * .60):int(h * .70)][p[int(h * .60):int(h * .70), :, 3] > 200], 0))
        else: r = dict(white=shade_white, skin=clear_mouth)[n](r)
        out = np.clip(r[..., ::-1], 0, 255); cv2.imwrite(f'{where}/{n}.png', (np.dstack([out, p[..., 3:]]) if p.shape[2] == 4 else out).astype('uint8'))
