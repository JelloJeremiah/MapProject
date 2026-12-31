"""Draws Zeke's scar into characters/zeke/skin.png and through his left eyebrow in brow.png. The plain pictures are kept beside this file, so it can be run again.
It runs from above the left eyebrow, past the outside of the eye, onto the cheek. SCAR: places in the picture (0 to 1, from the bottom left), WIDE in dots of 1024."""
import sys, os, shutil; sys.path.append('D:/ComfyUI-3D/opencv'); import cv2, numpy as np
A = os.path.dirname(os.path.abspath(__file__)).replace('\\', '/') + '/'; O = A + '../../../characters/zeke/'
TAN = (.945, .885, .835)      # sun and weather on his skin: red, green, blue
SCAR = [(.652, .655), (.668, .600), (.686, .545), (.704, .440), (.716, .385), (.724, .335), (.729, .305)]; WIDE = 10
for n in ('skin', 'brow'):
    if not os.path.exists(f'{A}{n}_plain.png'): shutil.copyfile(f'{O}{n}.png', f'{A}{n}_plain.png')
q = np.array(SCAR); t = np.linspace(0, len(q) - 1, 300); P = np.stack([np.interp(t, range(len(q)), q[:, k]) for k in (0, 1)], 1); P[:, 0] += .0022 * np.sin(t * 2.3); k = 4
im = cv2.imread(A + 'skin_plain.png', -1); im[..., :3] = np.clip(im[..., :3] * np.array(TAN[::-1]), 0, 255); h, w = im.shape[:2]; yy, xx = np.mgrid[0:h, 0:w].astype(np.float32); d = np.full((h, w), 9e9, np.float32); s = np.zeros((h, w), np.float32)
for i, (u, v) in enumerate(P): e = np.hypot(xx - u * w, yy - (1 - v) * h); m = e < d; d[m] = e[m]; s[m] = i / 299
r = WIDE * w / 1024 * np.sin(np.pi * np.clip(s * .94 + .03, 0, 1)) ** .6; soft = lambda a, b, x: np.clip((x - a) / (b - a), 0, 1)
rim = (1 - soft(.8, 1.15, d / r))[..., None] * .85; core = (1 - soft(.30, .55, d / r))[..., None] * .8; c = im[..., :3].astype(np.float32); c = c * (1 - rim) + c * np.array((.44, .40, .70)) * rim; c = c * (1 - core) + np.array((206, 222, 252.)) * core; im[..., :3] = np.clip(c, 0, 255); cv2.imwrite(O + 'skin.png', im)
b = cv2.imread(A + 'brow_plain.png', -1); h, w = b.shape[:2]; yy, xx = np.mgrid[0:h, 0:w]; u, v = xx / w, 1 - yy / h; gap = np.abs(u - (.742 + (.5 - v) * .07)) < .022; b[..., 3] = np.where(gap, 0, b[..., 3]); cv2.imwrite(O + 'brow.png', b); print('brow', b.shape, 'cut', int(gap.sum()))
