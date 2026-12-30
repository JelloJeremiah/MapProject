"""Reads recordings of real people (BVH files made from the Carnegie Mellon motion capture library, mocap.cs.cmu.edu).
Everything comes back in Blender's directions: his left is +x, ahead is -y, up is z, in metres for someone with Jericho's legs."""
import numpy as np
def turn(axis, deg):
    a = np.radians(np.asarray(deg)); c, s, o, l = np.cos(a), np.sin(a), np.zeros_like(a), np.ones_like(a)
    m = dict(X=[l, o, o, o, c, -s, o, s, c], Y=[c, o, s, o, l, o, -s, o, c], Z=[c, -s, o, s, c, o, o, o, l])[axis]; return np.stack(m, -1).reshape(*a.shape, 3, 3)
B = np.array([[1, 0, 0], [0, 0, -1], [0, 1, 0]], float)        # from the file's directions (up is y, ahead is z) to Blender's
class Take:
    def __init__(self, path, leg=.829):
        words = open(path).read(); head, data = words.split('MOTION'); self.names, self.parents, off, chans, stack = [], [], [], [], []; end = False
        for line in head.split('\n'):
            w = line.split()
            if not w: continue
            if w[0] in ('ROOT', 'JOINT'): self.names.append(w[1]); self.parents.append(stack[-1] if stack else -1); now = len(self.names) - 1; off.append(None); chans.append([])
            elif w[0] == 'End': end = True
            elif w[0] == '{': stack.append(-9 if end else now); end = False
            elif w[0] == '}': stack.pop()
            elif w[0] == 'OFFSET' and stack[-1] != -9: off[stack[-1]] = [float(x) for x in w[1:]]
            elif w[0] == 'CHANNELS': chans[stack[-1]] = w[2:]
        lines = data.strip().split('\n'); self.dt = float(lines[1].split()[-1]); V = np.array([l.split() for l in lines[2:]], float); n = len(V); G, P = [], []; k = 0
        for j, c in enumerate(chans):
            R = np.broadcast_to(np.eye(3), (n, 3, 3)); T = np.broadcast_to(np.array(off[j]), (n, 3)).copy()
            for i, ch in enumerate(c):
                if ch.endswith('position'): T[:, 'XYZ'.index(ch[0])] += V[:, k + i] - (off[j]['XYZ'.index(ch[0])] if i < 3 and self.parents[j] < 0 else 0)
                else: R = R @ turn(ch[0], V[:, k + i])
            k += len(c); p = self.parents[j]
            G.append(R if p < 0 else G[p] @ R); P.append(T if p < 0 else P[p] + np.einsum('nij,nj->ni', G[p], T))
        self.i = {n_: j for j, n_ in enumerate(self.names)}; P = np.stack(P, 1); G = np.stack(G, 1)
        size = sum(np.linalg.norm(P[0, self.i[a]] - P[0, self.i[b]]) for a, b in (('LeftUpLeg', 'LeftLeg'), ('LeftLeg', 'LeftFoot'))); s = leg / size
        self.rest = (P[0] @ B.T) * s; self.P = (P[1:] @ B.T) * s; self.G = B @ (G[1:] @ np.swapaxes(G[:1], -1, -2)) @ B.T; self.fps = 1 / self.dt      # G: how far each part is turned from the T-pose
    def at(self, n): return self.P[:, self.i[n]]
    def turned(self, n): return self.G[:, self.i[n]]
