"""Puts several check pictures side by side. python sheet.py <out.jpg> <columns> <pictures...>"""
import sys, os; sys.path += [os.environ.get('OPENCV_FOLDER', 'D:/ComfyUI-3D/opencv')]
import cv2, numpy as np
# wide pictures lose their sides instead of being squeezed
out, k, f = sys.argv[1], int(sys.argv[2]), sys.argv[3:]; a = [cv2.imread(q) for q in f]; h, w = a[0].shape[:2]; a = [q[:, max(0, (q.shape[1] - q.shape[0] * w // h) // 2):][:, :max(1, q.shape[0] * w // h)] for q in a]; a = [cv2.resize(q, (w, h), interpolation=cv2.INTER_AREA) for q in a]; a += [np.zeros_like(a[0])] * (-len(a) % k); done = cv2.imwrite(out, np.vstack([np.hstack(a[i:i + k]) for i in range(0, len(a), k)]))
if not done: sys.exit('could not save ' + out)
