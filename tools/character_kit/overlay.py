"""Draws rulers and joints over the check pictures, so positions can be read off them."""
import sys, os, json
sys.path += [os.environ.get('OPENCV_FOLDER', 'D:/ComfyUI-3D/opencv')]
import cv2, numpy as np
HERE = sys.argv[1]; W = HERE + '/work'; C = json.load(open(HERE + '/character.json', encoding='utf-8')); J = C['joints']; F = C['face']
def ruled(name, mid, size, step, axis, sign):
    a = cv2.imread(f'{W}/{name}.png'); h = a.shape[0]; px = lambda u, z: (int(h / 2 + sign * u * h / size), int(h / 2 - (z - mid) * h / size)); big = 5 * step
    for k in range(-60, 61):
        v = k * step; major = k % 5 == 0; col = (255, 255, 255) if major else (190, 190, 190); t = 1
        for p, q, lab in ((px(v, -9), px(v, 9), f'{v:.3f}'.rstrip('0')), (px(-9, v), px(9, v), f'{v:.3f}'.rstrip('0'))):
            over = a.copy(); cv2.line(over, p, q, col, t); a = cv2.addWeighted(over, .35 if major else .13, a, 1 - (.35 if major else .13), 0)
        if major:
            x, _ = px(v, 0); _, y = px(0, v)
            if 0 < x < h - 30: cv2.putText(a, f'{v:.3f}'.rstrip('0'), (x + 2, h - 6), 0, .42, (0, 0, 0), 3); cv2.putText(a, f'{v:.3f}'.rstrip('0'), (x + 2, h - 6), 0, .42, (255, 255, 255), 1)
            if 12 < y < h: cv2.putText(a, f'{v:.3f}'.rstrip('0'), (3, y - 3), 0, .42, (0, 0, 0), 3); cv2.putText(a, f'{v:.3f}'.rstrip('0'), (3, y - 3), 0, .42, (255, 255, 255), 1)
    return a, px
def dots(a, px, i, both):
    lines = (('pelvis', 'spine_01', 'spine_02', 'spine_03', 'neck', 'head'), ('shoulder', 'elbow', 'wrist', 'fingertip'), ('hip', 'knee', 'ankle', 'ball'))
    for l in lines:
        for g in ((1, -1) if both else (1,)):
            q = [px(J[n][i] * (g if i == 0 else 1), J[n][2]) for n in l]; cv2.polylines(a, [np.array(q, np.int32)], False, (0, 220, 255), 2, cv2.LINE_AA)
            for p in q: cv2.circle(a, p, 5, (0, 0, 255), -1, cv2.LINE_AA)
    for t in C['tails']: cv2.polylines(a, [np.array([px(p[i], p[2]) for p in t['points']], np.int32)], False, (255, 120, 0), 3, cv2.LINE_AA)
    if C['skirt']:
        for z in (C['skirt']['top_z'], C['skirt']['hem_z']): cv2.line(a, px(-.2, z), px(.2, z), (255, 120, 0), 2)
r = []
for n, i, s in (('front', 0, 1), ('left', 1, 1), ('back', 0, -1)): a, px = ruled('m_' + n, 0, 1.05, .02, i, s); dots(a, px, i, i == 0); r.append(a)
cv2.imwrite(W + '/check_body.jpg', np.hstack(r)); r = []
for n, i, s in (('front', 0, 1), ('left', 1, 1), ('back', 0, -1)):
    a, px = ruled('h_' + n, .40, .22, .005, i, s)
    for z, c in ((F['eye_z'], (0, 200, 0)), (F['chin_z'], (0, 0, 255)), (C['neck_from'], (255, 0, 0))): cv2.line(a, px(-1, z), px(1, z), c, 1)
    for u in ((F['half_width'], -F['half_width']) if i == 0 else (F['front_y'],)): cv2.line(a, px(u, F['eye_z'] - .03), px(u, F['eye_z'] + .03), (0, 200, 0), 2)
    r.append(a)
cv2.imwrite(W + '/check_head.jpg', np.hstack(r))
