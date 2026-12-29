"""Redraws the four small views of Beatrice's drawing four times as large, with crisp ink and clean washes, for painting
her clothes from. A plain enlargement is a blur: this lets lines pull themselves together along their own direction
(a coherence-enhancing shock filter), then adds the fine grain of pigment on paper.
Run: python redraw.py <folder of OpenCV> - it writes work/big_<view>.png, and work/big_paint.png for the parts that stay from the sculpt"""
import sys, os
if 'yes-the-old-one' not in sys.argv: raise SystemExit('This made Beatrice\'s former outfit and would bring it back. Her clothes now come from build/: python tools/character_kit/make.py outfit beatrice')
sys.path.append(sys.argv[1])
import cv2, numpy as np
HERE = os.path.dirname(os.path.abspath(__file__)).replace('\\', '/') + '/work/'; N = 4

def redraw(small, N=N):
    a = small[..., 3]; flat = small[..., :3].copy(); hole = (a < 200).astype(np.uint8) * 255
    k = np.ones((3, 3), np.uint8); known = cv2.erode(255 - hole, k, iterations=1); f = flat.astype(np.float32) * (known[..., None] > 0); w = (known > 0).astype(np.float32)
    out, ow = f.copy(), w.copy()      # colours carry on past the outline, so edges never pick up the background
    for s in (3, 7, 15, 31, 63): b, bw = cv2.GaussianBlur(f, (0, 0), s / 2), cv2.GaussianBlur(w, (0, 0), s / 2); m = (ow < .5) & (bw > .02); out[m] = (b / np.maximum(bw, 1e-4)[..., None])[m]; ow[m] = 1
    im = cv2.bilateralFilter(out.astype(np.uint8), 5, 16, 2); big = cv2.resize(im, None, fx=N, fy=N, interpolation=cv2.INTER_CUBIC)
    soft = big.copy()
    for _ in range(7):
        g = cv2.cvtColor(big, cv2.COLOR_BGR2GRAY); e = cv2.cornerEigenValsAndVecs(g, 15, 3).reshape(*g.shape, 3, 2); x, y = e[..., 1, 0], e[..., 1, 1]
        gg = np.float32(g); gxx, gxy, gyy = cv2.Sobel(gg, cv2.CV_32F, 2, 0, ksize=7), cv2.Sobel(gg, cv2.CV_32F, 1, 1, ksize=7), cv2.Sobel(gg, cv2.CV_32F, 0, 2, ksize=7); way = x * x * gxx + 2 * x * y * gxy + y * y * gyy
        lo, hi = cv2.erode(big, k), cv2.dilate(big, k); hi = np.where((way < 0)[..., None], hi, lo); big = np.uint8(big * .45 + hi * .55)
    big = cv2.addWeighted(big, .8, soft, .2, 0).astype(np.float32); r = np.random.default_rng(3); h, w_ = big.shape[:2]
    grain = cv2.GaussianBlur(r.normal(0, 1, (h, w_)).astype(np.float32), (0, 0), .9); grain /= grain.std(); wash = cv2.GaussianBlur(r.normal(0, 1, (h // 8, w_ // 8)).astype(np.float32), (0, 0), 2.2); wash = cv2.resize(wash / wash.std(), (w_, h), interpolation=cv2.INTER_CUBIC)
    big *= (1 + .020 * grain + .022 * wash)[..., None]; alpha = cv2.resize(a, None, fx=N, fy=N, interpolation=cv2.INTER_CUBIC)
    return np.dstack([np.clip(big, 0, 255), alpha]).astype(np.uint8)

if __name__ == '__main__':
    for v in ('front', 'back', 'left', 'right'): cv2.imwrite(HERE + f'big_{v}.png', redraw(cv2.imread(HERE + v + '.png', cv2.IMREAD_UNCHANGED)), [cv2.IMWRITE_PNG_COMPRESSION, 3])
    p = cv2.imread(HERE + 'paint.png'); cv2.imwrite(HERE + 'big_paint.png', redraw(np.dstack([p, np.full(p.shape[:2], 255, np.uint8)]), 1)[..., :3], [cv2.IMWRITE_PNG_COMPRESSION, 6])
