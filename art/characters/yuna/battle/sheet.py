"""Joins the pictures from dress.sheet into design.jpg: python sheet.py <folder of pictures> <where to save>"""
import sys; import cv2, numpy as np
D, out = sys.argv[1:]
def load(n):
    p = cv2.imread(f'{D}/{n}.png').astype(np.float32) / 255; m = p.max(2) - p.min(2); lit = np.clip((m - .42) / .3, 0, 1)[..., None] * (p.max(2) > .7)[..., None] * p; k = p.shape[1] / 1000      # light that spreads around the lamps only
    for s, a in ((5, .55), (18, .5), (55, .4)): p = 1 - (1 - p) * (1 - np.clip(cv2.GaussianBlur(lit, (0, 0), s * k) * a * 1.4, 0, 1))
    return p
def fit(p, w, h): k = max(w / p.shape[1], h / p.shape[0]); p = cv2.resize(p, None, fx=k, fy=k, interpolation=cv2.INTER_AREA); y, x = (p.shape[0] - h) // 2, (p.shape[1] - w) // 2; return p[y:y + h, x:x + w]
G = 12; W = 2400; S = np.full((1500 + G + 1040, W, 3), .07, np.float32)
S[:1500, :1788] = fit(load('hero'), 1788, 1500); fw = W - 1788 - G; S[:744, -fw:] = fit(load('face'), fw, 744); S[756:1500, -fw:] = fit(load('face_blue'), fw, 744)
w = (W - 2 * G) // 3
for i, n in enumerate(('front', 'side', 'back')): S[1500 + G:, i * (w + G):i * (w + G) + w] = fit(load(n), w, 1040)
S += np.random.default_rng(1).normal(0, .008, S.shape[:2])[..., None]; cv2.imwrite(out, np.clip(S * 255, 0, 255).astype(np.uint8), [1, 92])
