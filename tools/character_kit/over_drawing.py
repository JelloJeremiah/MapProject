"""Lays a finished head over a drawing of it and says how far the lines miss, in millimetres.
  python make.py overlay <name> <picture>[@x0,y0,x1,y1] <front|turned|side> <eyes x,y> <chin x,y>
Eyes is the point halfway between the irises (from the side: the iris), chin the tip of the chin, both in pixels of the picture. @ cuts one head out of a sheet, and
the points are then counted from the corner of that cut. A side view must look the way ours does, toward the left; add mirror if it looks right.
Blue lines are only in the drawing, red ones only on our head, dark ones in both. "Blue 3 mm outside red at the jaw" means: widen that by 3 mm.
The idea of measuring by laying over comes from github.com/andrewtdiz/anime-pilot (MIT)."""
import sys, os, json
sys.path += [os.environ.get('OPENCV_FOLDER', 'D:/ComfyUI-3D/opencv')]
import cv2, numpy as np
VIEWS = dict(front=3, turned=4, side=5)
def main():
    work, where, view, eyes, chin = sys.argv[1:6]; mirror = 'mirror' in sys.argv[6:]
    if view not in VIEWS: sys.exit('the view is front, turned or side')
    path, _, box = where.partition('@'); point = lambda t: np.array([float(v) for v in t.split(',')]); eyes, chin = point(eyes), point(chin)
    a = cv2.imdecode(np.fromfile(path, np.uint8), cv2.IMREAD_UNCHANGED) if os.path.exists(path) else None
    if a is None: sys.exit('cannot read ' + path)
    if a.ndim == 2: a = cv2.cvtColor(a, cv2.COLOR_GRAY2BGR)
    if a.shape[2] == 4: k = a[..., 3:] / 255; a = (a[..., :3] * k + 200 * (1 - k)).astype(np.uint8)
    if box: x0, y0, x1, y1 = (int(v) for v in box.split(',')); a = a[y0:y1, x0:x1]
    if mirror: a = a[:, ::-1].copy(); eyes[0], chin[0] = a.shape[1] - 1 - eyes[0], a.shape[1] - 1 - chin[0]
    n = VIEWS[view]; ours = cv2.imread(f'{work}/h_{n}.png'); m = json.load(open(work + '/marks.json'))[str(n)]; e, c = np.array(m['eyes']), np.array(m['chin'])
    big = 2; ours = cv2.resize(ours, None, fx=big, fy=big, interpolation=cv2.INTER_CUBIC); e, c = e * big, c * big; mm = m['metres'] * 1000 / np.linalg.norm(c - e)
    # Same height from eyes to chin, and the eyes in the same place. The drawing is never tilted: a tilted head should be seen as one.
    k = abs(c[1] - e[1]) / max(abs(chin[1] - eyes[1]), 1); h, w = ours.shape[:2]
    laid = cv2.warpAffine(a, np.array([[k, 0, e[0] - eyes[0] * k], [0, k, e[1] - eyes[1] * k]]), (w, h), flags=cv2.INTER_AREA if k < 1 else cv2.INTER_CUBIC, borderMode=cv2.BORDER_REPLICATE)
    lines = lambda q: cv2.Canny(cv2.GaussianBlur(q, (0, 0), 1.6), 40, 100) > 0
    p, q = lines(laid), lines(ours); far = lambda s: cv2.distanceTransform((~s).astype(np.uint8), cv2.DIST_L2, 5); thick = lambda s: cv2.dilate(s.astype(np.uint8), np.ones((3, 3))) > 0
    out = np.full((h, w, 3), 255, np.uint8); out[:] = (cv2.addWeighted(laid, .5, ours, .5, 0) * .25 + 185).astype(np.uint8); near = 1.2 / mm; dp, dq = far(p), far(q)
    out[thick(p & (dq > near))] = (225, 130, 0); out[thick(q & (dp > near))] = (40, 40, 230); out[thick((p & (dq <= near)) | (q & (dp <= near)))] = (40, 40, 40)
    # From the brows to the chin, where the face itself is. Hair and clothes above, beside and below it would only blur the number.
    tall = abs(c[1] - e[1]); x0, x1 = (int(e[0] - tall * .95), int(e[0] + tall * .95)); y0, y1 = int(e[1] - tall * .45), int(c[1] + tall * .08); cut = np.s_[max(y0, 0):y1, max(x0, 0):x1]; cap = 12 / mm
    miss = lambda s, d: float(np.minimum(d[cut][s[cut]], cap).mean() * mm) if s[cut].any() else 12.
    a1, a2 = miss(p, dq), miss(q, dp); cv2.rectangle(out, (x0, y0), (x1, y1), (150, 150, 150), 1)
    print(f'{view}: the drawing\'s lines lie {a1:.1f} mm from ours, ours {a2:.1f} mm from the drawing\'s (inside the gray box; 12 is not there at all). One millimetre is {1 / mm:.1f} pixels')
    f = f'{work}/check_over_{view}.jpg'; cv2.imwrite(f, np.hstack([laid, ours, out])); print('Look at', f)
main()
