"""Recolors the plain face's pictures: skin, eyes, brows, lashes, mouth. python face_pictures.py <character folder>"""
import sys, os, json
sys.path += [os.path.dirname(os.path.abspath(__file__)), os.environ.get('OPENCV_FOLDER', 'D:/ComfyUI-3D/opencv')]
import cv2, numpy as np
from face_paint import paint_iris, shade_white, clear_mouth
HERE = sys.argv[1]; W = HERE + '/work'; K = os.path.dirname(os.path.abspath(__file__)) + '/base'; S = json.load(open(HERE + '/character.json', encoding='utf-8')); C = {k: np.array(v, float) for k, v in S['colours'].items()}
for n in ('iris', 'line', 'brow', 'skin', 'white', 'mouth'):
    p = cv2.imread(f'{K}/src_{n}.png', -1)
    if p is None: sys.exit(f'the plain face has no {n} picture')
    al = p[..., 3:].astype(float) if p.shape[2] == 4 else np.full((*p.shape[:2], 1), 255.); r = p[..., 2::-1].astype(float); L = r.mean(2, keepdims=True) / 255
    if n == 'iris': r = paint_iris(r, al[..., 0], C['iris'])
    if n == 'white': r = shade_white(r)
    if n == 'line': r = C['brow'] * .55 + L * (C['brow'] * .4 + 25)
    if n == 'brow': r = C['brow'] + L * (C['hair'] * .3 + 15)
    if n in ('skin', 'mouth'):
        if n == 'skin': mean = np.median(r[al[..., 0] > 200].reshape(-1, 3), 0)
        r = r * (C['skin'] / mean)
    if n == 'skin': r = clear_mouth(r)      # the game draws the lips and their line, from face_form.png
    cv2.imwrite(f'{W}/face_{n}.png', np.dstack([np.clip(r[..., ::-1], 0, 255), al]).astype('uint8'))
