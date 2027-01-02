"""Paints characters/otto/hair.png. Each column is one kind of lock (hair.py: STRIPS), root at the bottom of the picture's v axis, tip at the top: dark root, chestnut, one crisp light,
a shaded side with a thin dark edge, and old gold where the curls end. The last column is the plain hair underneath.   python hair_paint.py"""
import sys, os; sys.path.append(os.environ.get('OPENCV_FOLDER', 'D:/ComfyUI-3D/opencv')); import cv2, numpy as np
OUT = os.path.dirname(os.path.abspath(__file__)) + '/../../../../characters/otto/hair.png'; N, H = 9, 1024; WIDE = 200
ROOT, DEEP, BASE, LIGHT, TIP = (np.array(c, float) for c in ((48, 31, 26), (62, 40, 32), (76, 53, 44), (106, 76, 60), (164, 128, 68)))
ease = lambda a, b, x: (lambda q: q * q * (3 - 2 * q))(np.clip((x - a) / (b - a), 0, 1)); mix = lambda im, c, k: im * (1 - k[..., None]) + c * k[..., None]; cols = []
for n in range(N):
    r = np.random.default_rng(30 + n); f, u = np.meshgrid(np.linspace(0, 1, H), np.linspace(0, 1, WIDE), indexing='ij'); q = (u - .06) / .80; im = np.tile(BASE, (H, WIDE, 1))
    im = mix(im, ROOT, .85 * (1 - ease(.02, .30, f))); sway = .05 * np.sin(f * 11 + n)
    im = mix(im, DEEP * .82, .92 * ease(.56, .62, q + sway) * (1 - ease(.86, .98, f) * .5))      # the shaded side
    for k in range(6): c = r.uniform(.08, .90); w = r.uniform(.008, .018); im = mix(im, DEEP * .86, .75 * (1 - ease(w * .5, w, np.abs(q + sway * 1.5 - c - .1 * (f - .5)))) * ease(.1, .25, f) * (1 - ease(.75, .92, f)))      # a few drawn lines along it
    if n < N - 1:
        mid = r.uniform(.36, .50); edge = .055 + .050 * np.abs(((q * 3.3 + n * .37) % 1) - .5) * 2      # one crisp light with a pointed edge
        im = mix(im, LIGHT, .85 * (1 - ease(edge * .8, edge, np.abs(f - mid))) * ease(.06, .12, q) * (1 - ease(.50, .56, q + sway)))
        im = mix(im, TIP, .80 * ease(.89, .96, f + .10 * np.abs(((q * 2.3 + n * .3) % 1) - .5)) * (1 - ease(.62, .68, q + sway) * .45)); im = mix(im, TIP, .85 * (1 - ease(.030, .045, np.abs(q - .015))) * ease(.30, .55, f))      # gold at the tip and along one side
        im = mix(im, ROOT, .85 * ease(.93, .97, q)); im = np.where((u > .90)[..., None], ROOT * .9, im)
    else: im = mix(np.tile(ROOT * 1.05, (H, WIDE, 1)), DEEP, .5 * (np.sin(u * 60) > .3))      # the dark roots, with fine lines
    cols.append(im)
cv2.imwrite(OUT, np.clip(np.concatenate(cols, 1)[::-1, :, ::-1] * np.array((.86, .86, .90)), 0, 255).astype(np.uint8)); print('LOOK hair painted')
