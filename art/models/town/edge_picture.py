"""Draws art/grunge/edges.png: what years do to the edges of walls, in four layers below each other. Needs only NumPy and OpenCV
(2 seconds):   python art/models/town/edge_picture.py
Each layer is 4 m along an edge and 25 cm away from it, and repeats along. 0 brick and stone, 1 metal, 2 plaster, 3 shell of the future.
Red is how far inside the broken part a spot lies, in metres from -0.125 to 0.125, so the game can break more or less away.
Green is a height (facets of the break, or welds and rivets), blue is fine cracks or scratches, alpha is rust or dirt that runs off."""
import os, sys
import numpy as np
sys.path.append(os.environ.get('OPENCV_FOLDER', 'D:/ComfyUI-3D/opencv'))
import cv2
W, H, LONG, DEEP = 2048, 128, 4.0, 0.25
X, Y = np.meshgrid((np.arange(W) + .5) / W * LONG, (np.arange(H) + .5) / H * DEEP)
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', '..', 'grunge', 'edges.png')


def step(a, b, x):
    q = np.clip((x - a) / (b - a), 0, 1); return q * q * (3 - 2 * q)


def noise(rnd, along, across, soft=1.0):
    """Even noise from -1 to 1 with swells of this size in metres. It repeats along the edge."""
    flat = across > DEEP * 2; n = rnd.normal(size=(1 if flat else H * 3, W)).astype(np.float32); s = (along / LONG * W * .35 * soft, across / DEEP * H * .35 * soft); pad = int(s[0] * 4) + 2
    n = np.pad(n, ((0, 0), (pad, pad)), mode='wrap'); n = cv2.GaussianBlur(n, (0, 0), s[0], sigmaY=.01 if flat else s[1]); n = (np.repeat(n, H, 0) if flat else n[H:H * 2])[:, pad:pad + W]
    return np.clip(n / (n.std() * 2.2), -1, 1)


def facets(rnd, size):
    """Stone breaks in small flat planes: the nearest of many tilted ones."""
    n = int(LONG * DEEP / size ** 2); px, py = rnd.random(n) * LONG, rnd.random(n) * DEEP * 1.2; tx, ty, h = rnd.normal(size=(3, n)); best = np.full(X.shape, 9.); out = np.zeros(X.shape)
    far = int(size * 4 / LONG * W) # Nothing farther than this can be the nearest.
    for i in range(n):
        cols = np.arange(int(px[i] / LONG * W) - far, int(px[i] / LONG * W) + far) % W; rows = slice(max(0, int(py[i] / DEEP * H) - far), max(0, int(py[i] / DEEP * H) + far)); at = np.ix_(np.arange(H)[rows], cols)
        dx = (X[at] - px[i] + LONG / 2) % LONG - LONG / 2; dy = Y[at] - py[i]; d = dx * dx + dy * dy; m = d < best[at]; best[at] = np.where(m, d, best[at]); out[at] = np.where(m, .5 + h[i] * .12 + (dx * tx[i] + dy * ty[i]) / size * .16, out[at])
    return np.clip(out, 0, 1)


def bites(rnd, count, small, large, square=2.0):
    """How far in from the edge pieces have come off, along the edge. Most are small."""
    reach = np.full(W, -.02); x = X[0]
    for _ in range(count):
        r = small + (large - small) * rnd.random() ** 3.5; deep = r * rnd.uniform(.45, .95); d = np.abs((x - rnd.random() * LONG + LONG / 2) % LONG - LONG / 2) / r
        reach = np.maximum(reach, np.where(d < 1, deep * (1 - np.minimum(d, 1) ** square) ** (1 / square), -.02 - np.clip(d - 1, 0, 1) * .03))
    return reach


def cracks(rnd, count, longest):
    """Thin lines that wander in from the edge and fork."""
    k = 4; img = np.zeros((H * k, W * k), np.uint8)
    def run(x, y, a, left, wide):
        while left > 0 and y < DEEP:
            a += rnd.normal() * .35; a = np.clip(a, .25, np.pi - .25); s = .012; x2, y2 = x + np.cos(a) * s, y + np.sin(a) * s
            for o in (-LONG, 0, LONG): cv2.line(img, (int((x + o) / LONG * W * k), int(y / DEEP * H * k)), (int((x2 + o) / LONG * W * k), int(y2 / DEEP * H * k)), 255, wide, cv2.LINE_AA)
            x, y, left = x2, y2, left - s
            if rnd.random() < .09 and wide > 2: run(x, y, a + rnd.choice([-.7, .7]), left * .6, wide - 2)
    for _ in range(count): run(rnd.random() * LONG, -.005, rnd.uniform(.9, 2.2), rnd.uniform(.05, longest), rnd.integers(4, 9))
    return cv2.resize(img, (W, H), interpolation=cv2.INTER_AREA) / 255.


def runs(rnd, much):
    """Streaks that start at the edge and fade away from it."""
    lines = np.clip(noise(rnd, .035, 3.) * .6 + noise(rnd, .22, 3.) * .7, -1, 1); far = .06 + .2 * step(-.3, .9, noise(rnd, .15, 3.))
    return np.clip(step(-.05, .75, lines) * (1 - step(.1, 1., Y / far)) * much + step(.03, 0, Y + noise(rnd, .05, .03) * .012) * .35, 0, 1)


def layer(inside, height, lines, run): return np.stack([np.clip(.5 + inside / .25, 0, 1), np.clip(height, 0, 1), np.clip(lines, 0, 1), np.clip(run, 0, 1)], -1)


def make():
    r = np.random.default_rng(7); all_ = []
    rough = noise(r, .07, .05) * .016 + noise(r, .03, .03) * .010 + noise(r, .010, .010) * .005
    all_.append(layer(bites(r, 95, .02, .17, 1.5)[None] - Y + rough, facets(r, .022) * .8 + noise(r, .008, .008) * .1 + .1, cracks(r, 16, .2), runs(r, .8)))
    bead = np.exp(-((Y - .012) / .006) ** 2) * (.6 + .25 * np.sin(X * np.pi * 2 / LONG * 400 + noise(r, .2, .2) * 2)); x = (X / LONG * 28) % 1 - .5; d = np.hypot(x * LONG / 28, Y - .055) / .012
    rivets = np.sqrt(np.clip(1 - d ** 2, 0, 1)); metal = noise(r, .09, .02) * .010 + noise(r, .02, .008) * .005 + .004 # Welds stay below half, rivets above.
    scratch = np.clip(cracks(r, 50, .09) * .9, 0, 1) * step(.14, .02, Y)
    all_.append(layer(metal + bites(r, 50, .012, .08)[None].clip(0) - Y, np.where(rivets > 0, .5 + rivets * .5, bead * .5), scratch, runs(r, 1.)))
    all_.append(layer(bites(r, 34, .02, .17, 1.4)[None] - Y + rough * 1.1, .5 + noise(r, .02, .02) * .3, cracks(r, 34, .24), runs(r, .7)))
    all_.append(layer(bites(r, 75, .015, .14, 1.4)[None] - Y + rough * .6, facets(r, .03), cracks(r, 22, .22), runs(r, .9)))
    p = (np.concatenate(all_) * 255 + .5).astype(np.uint8); cv2.imwrite(OUT, p[..., [2, 1, 0, 3]])
    seen = np.concatenate([np.concatenate([(l[:, :1024, :1] > .5).astype(float), l[:, :1024, 1:2], l[:, :1024, 2:3], l[:, :1024, 3:4]]) for l in all_]); cv2.imwrite(os.path.join(os.path.dirname(OUT), '..', '..', 'test_output', 'small', 'edges.jpg'), (seen * 255).astype(np.uint8))
make()
