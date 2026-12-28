import sys;sys.path.append('D:/ComfyUI-3D/opencv')
import cv2,numpy as np
o,*f=sys.argv[1:];cv2.imwrite(o,np.hstack([cv2.imread(x) for x in f]))
