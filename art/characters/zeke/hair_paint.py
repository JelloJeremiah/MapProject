"""Paints characters/zeke/hair.png: seven columns, one for each kind of lock, and a dark one for the cap underneath. Root at the bottom."""
import sys, os, numpy as np; sys.path.append('D:/ComfyUI-3D/opencv'); import cv2
OUT = os.path.dirname(os.path.abspath(__file__)) + '/../../../characters/zeke/hair.png'; ROOT, MID, TIP, LIGHT, LINE = '1a110e', '291b17', '33231d', '503a30', '110a09'
hx = lambda h: np.array([int(h[i:i + 2], 16) / 255 for i in (0, 2, 4)], np.float32)
def step(a, b, x): q = np.clip((np.asarray(x, float) - a) / (b - a), 0, 1); return q * q * (3 - 2 * q)
f, u = np.mgrid[0:1024, 0:1024] / 1024.; f = 1 - f; col = np.floor(u * 8); a = (u * 8 - col - .5) / .46; rng = np.random.default_rng(3); im = np.zeros((1024, 1024, 3), np.float32) + hx(ROOT)
for lo, hi, c in ((.02, .40, MID), (.50, .97, TIP)): k = step(lo, hi, f)[..., None]; im = im * (1 - k) + hx(c) * k
for c in range(8):
    on = col == c; band = step(.24, .31, f + .035 * np.sin(a * 5 + c)) * (1 - step(.37, .44, f + .05 * np.sin(a * 7 + c * 2))) * (np.abs(a) < .8) * on; im = im * (1 - .50 * band[..., None]) + hx(LIGHT) * .50 * band[..., None]
    for i in range(5):      # a few broad lines along the lock, never strands
        c0 = rng.uniform(-.8, .8); bend = rng.uniform(-.2, .2); s0 = rng.uniform(.05, .45); s1 = s0 + rng.uniform(.35, .55); d = a - (c0 * (1 - .4 * f) + bend * np.sin(f * 3)); wd = rng.uniform(.03, .06); m = (1 - step(wd * .4, wd, np.abs(d))) * step(s0, s0 + .15, f) * (1 - step(s1 - .15, s1, f)) * on * (.5 if i % 3 else .35); im = im * (1 - m[..., None]) + hx(LINE if i % 3 else LIGHT) * m[..., None]
    ed = on * step(.72, .98, np.abs(a)) * .5; im = im * (1 - ed[..., None]) + hx(LINE) * ed[..., None]
im[col == 7] *= .92; cv2.imwrite(OUT, np.clip(im[..., ::-1] * 255, 0, 255).astype(np.uint8))
