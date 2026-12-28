"""Recolors the plain face's pictures: skin, eyes, brows, lashes, mouth. python face_pictures.py <character folder>"""
import sys, os, json
sys.path += [os.environ.get('OPENCV_FOLDER', 'D:/ComfyUI-3D/opencv')]
import cv2, numpy as np
HERE = sys.argv[1]; W = HERE + '/work'; K = os.path.dirname(os.path.abspath(__file__)) + '/base'; S = json.load(open(HERE + '/character.json', encoding='utf-8')); C = {k: np.array(v, float) for k, v in S['colours'].items()}
for n in ('iris', 'line', 'brow', 'skin', 'white', 'mouth'):
    p = cv2.imread(f'{K}/src_{n}.png', -1)
    if p is None: sys.exit(f'the plain face has no {n} picture')
    al = p[..., 3:].astype(float) if p.shape[2] == 4 else np.full((*p.shape[:2], 1), 255.); r = p[..., 2::-1].astype(float); L = r.mean(2, keepdims=True) / 255
    if n == 'iris':
        col = C['iris']; dark, light = col * .32, np.clip(col * 1.15 + 45, 0, 255); r = np.clip(dark * (1 - L) ** 1.2 + light * L ** .9 * 1.05, 0, 255)
        hh, ww = r.shape[:2]; yy, xx = np.mgrid[:hh, :ww]; m = al[..., 0] > 128
        for half in (slice(0, ww // 2), slice(ww // 2, ww)):
            ys, xs = np.where(m[:, half])
            if not len(xs): continue
            cx, cy = xs.mean() + (half.start or 0), (ys.min() + ys.max()) / 2; rx, ry = np.ptp(xs) / 2, np.ptp(ys) / 2; X = (xx - cx) / rx; Y = (yy - cy) / ry; sel = np.zeros((hh, ww)); sel[:, half] = 1
            def put(k, c): global r; k = (k * sel)[..., None]; r = r * (1 - k) + np.array(c, float) * k
            put(np.clip((X * X + Y * Y - .80) * 9, 0, 1) * .9, dark * .8); put(np.clip(.10 - Y * .9, 0, .62), dark * .75); put(np.clip((1 - (X / .36) ** 2 - (Y / .42) ** 2) * 7, 0, 1), dark * .45)
            put(np.clip((1 - ((X + .34) / .20) ** 2 - ((Y + .18) / .24) ** 2) * 5, 0, 1), (252, 252, 246)); put(np.clip((1 - ((X - .36) / .09) ** 2 - ((Y - .42) / .11) ** 2) * 4, 0, 1) * .8, light)
    if n == 'line': r = C['brow'] * .55 + L * (C['brow'] * .4 + 25)
    if n == 'brow': r = C['brow'] + L * (C['hair'] * .3 + 15)
    if n in ('skin', 'mouth'):
        if n == 'skin': mean = np.median(r[al[..., 0] > 200].reshape(-1, 3), 0)
        r = r * (C['skin'] / mean)
    if n == 'skin':      # a clearer line where the lips meet, tapering at the corners
        N_ = r.shape[0]; low = r.sum(2) < C['skin'].sum() * .68; box = np.zeros_like(low); box[int(N_ * .70):int(N_ * .82), int(N_ * .36):int(N_ * .64)] = True; ys, xs = np.nonzero(low & box)
        if len(xs) > 20:
            x0, x1 = xs.min(), xs.max(); m = np.zeros(low.shape, np.float32); f = N_ / 1024
            for x in range(x0 - 4, x1 + 5): near = ys[np.abs(xs - x) == np.abs(xs - x).min()].mean(); k = (2 + 4.5 * min(1, 2.5 * (1 - abs((x - (x0 + x1) / 2) / ((x1 - x0) / 2 + 5))))) * f; m[int(round(near - k)):int(round(near + k)) + 1, x] = .92
            m = cv2.GaussianBlur(m, (0, 0), 1.2 * f)[..., None]; r = r * (1 - m) + C['skin'] * (.47, .25, .26) * m
        else: print('no mouth line found on the plain face')
    cv2.imwrite(f'{W}/face_{n}.png', np.dstack([np.clip(r[..., ::-1], 0, 255), al]).astype('uint8'))
