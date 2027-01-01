"""The body of the male base: MakeHuman anatomy, posed and reshaped to long, lean proportions."""
import os, numpy as np
HERE = os.path.dirname(os.path.abspath(__file__))

# where each joint goes (left side; x, y, z) and how thick the part around it is
JOINTS = dict(pelvis=(0, .000, 1.030), spine_01=(0, .024, 1.112), spine_02=(0, .018, 1.168), spine_03=(0, .024, 1.228),
              chest_top=(0, .044, 1.362), neck_01=(0, .000, 1.505), head=(0, -.030, 1.600),
              clavicle=(.023, -.020, 1.452), shoulder=(.203, -.006, 1.426), elbow=(.350, .004, 1.214), wrist=(.487, -.016, 1.012),
              hip=(.090, .006, 1.022), knee=(.094, -.008, .566), ankle=(.100, .010, .078))
CHAINS = {'pelvis': ('pelvis', 'spine_01', .90, .93), 'spine_01': ('spine_01', 'spine_02', .88, .92), 'spine_02': ('spine_02', 'spine_03', .90, .94),
          'spine_03': ('spine_03', 'chest_top', .97, 1.0), 'neck_01': ('neck_01', 'head', .86, .90),
          'clavicle_l': ('clavicle', 'shoulder', 1, 1), 'upperarm_l': ('shoulder', 'elbow', .90, .90), 'lowerarm_l': ('elbow', 'wrist', .88, .88),
          'thigh_l': ('hip', 'knee', .88, .90), 'calf_l': ('knee', 'ankle', .86, .88)}


def turn(a, b):
    a, b = a/np.linalg.norm(a), b/np.linalg.norm(b); v = np.cross(a, b); c = a@b
    K = np.array([[0, -v[2], v[1]], [v[2], 0, -v[0]], [-v[1], v[0], 0]])
    return np.eye(3)+K+K@K/(1+c)


def neighbours(F, n):
    e = np.concatenate([F[:, [0, 1]], F[:, [1, 2]], F[:, [2, 3]], F[:, [3, 0]]])
    e = e[(e >= 0).all(1)]; e = np.unique(np.sort(e, 1), axis=0)
    return e, np.maximum(np.bincount(e.ravel(), minlength=n), 1)


def relax(V, e, cnt, times, k=.5, back=0.0, mask=None):
    for _ in range(times):
        for f in (k, -back) if back else (k,):
            s = np.zeros_like(V); np.add.at(s, e[:, 0], V[e[:, 1]]); np.add.at(s, e[:, 1], V[e[:, 0]])
            dv = s/cnt.reshape((-1,)+(1,)*(V.ndim-1))-V
            V = V+f*dv*(1 if mask is None else mask[:, None])
    return V


def build():
    d = np.load(os.path.join(HERE, 'body_source.npz')); co, F, W = d['co'], d['faces'], d['w'].astype(float)
    names = list(d['names']); H = dict(zip(names, d['heads'])); T = dict(zip(names, d['tails'])); J = {k: np.array(v, float) for k, v in JOINTS.items()}
    e, cnt = neighbours(F, len(co)); W = relax(W, e, cnt, 6); W /= W.sum(1, keepdims=True)
    M = {}
    for b, (p, q, sx, sy) in CHAINS.items():
        a, c = H[b], T[b]; R = turn(c-a, J[q]-J[p]); L = np.linalg.norm(J[q]-J[p])/np.linalg.norm(c-a); u = (c-a)/np.linalg.norm(c-a)
        if b[-2:] == '_l': S = sx*(np.eye(3)-np.outer(u, u))+L*np.outer(u, u)
        else: S = np.diag([sx, sy, L]); R = np.eye(3)
        M[b] = (R@S, a, J[p])
    fore = turn(T['lowerarm_l']-H['lowerarm_l'], J['wrist']-J['elbow'])
    hand = turn(fore@(H['middle_01_l']-H['hand_l']), np.array([.50, -.03, -.86]))@fore
    for n in names:
        if n.endswith('_l') and n.split('_')[0] in ('hand', 'index', 'middle', 'ring', 'pinky', 'thumb'): M[n] = (hand*.97, H['hand_l'], J['wrist'])
    mid = hand@(H['middle_03_l']-H['middle_01_l']); mid /= np.linalg.norm(mid)
    for g in ('index', 'ring', 'pinky'):                 # fingers closer together
        own = hand@(H[g+'_03_l']-H[g+'_01_l']); own /= np.linalg.norm(own); A = turn(own, .12*own+.88*mid)@hand*.97
        at = (hand*.97)@(H[g+'_01_l']-H['hand_l'])+J['wrist']
        for i in '123': M[f'{g}_0{i}_l'] = (A, H[g+'_01_l'], at)
    for n in ('foot_l', 'ball_l'): M[n] = (np.diag([.93, 1.0, 1.0]), H['foot_l'], J['ankle'])
    M['head'] = (M['neck_01'][0], H['neck_01'], J['neck_01']); M['Root'] = M['pelvis']
    flip = np.diag([-1, 1, 1])
    for n in names:
        if n.endswith('_r'):
            A, a, b = M[n[:-2]+'_l']; M[n] = (flip@A@flip, flip@a, flip@b)
    V = sum(W[:, i, None]*((co-M[n][1])@M[n][0].T+M[n][2]) for i, n in enumerate(names))
    V[:, 2] -= V[:, 2].min()
    # a doll has no small folds: calm the surface, hands and feet less
    fine = sum(W[:, i] for i, n in enumerate(names) if n.split('_')[0] in ('hand', 'index', 'middle', 'ring', 'pinky', 'thumb', 'foot', 'ball'))
    V = relax(V, e, cnt, 4, .5, .52, 1-.85*np.clip(fine, 0, 1))
    return V, F, d['ear'], co


def along(P, line):
    """Distance to a drawn line in the front view, and how far along it (0 to 1)."""
    line = np.array(line, float); best = np.full(len(P), 9.0); where = np.zeros(len(P)); n = len(line)-1
    for i in range(n):
        a, b = line[i], line[i+1]; t = np.clip(((P-a)@(b-a))/((b-a)@(b-a)), 0, 1); d = np.linalg.norm(P-a-t[:, None]*(b-a), axis=1)
        m = d < best; best[m] = d[m]; where[m] = (i+t[m])/n
    return best, where


def define(V, N):
    """The few lines that give a lean body its structure. Returns how far each point moves along its normal."""
    P = np.stack([abs(V[:, 0]), V[:, 2]], 1); x, z = P.T; d = np.zeros(len(V)); trunk = x < .21
    front = np.clip((-N[:, 1]-.15)/.5, 0, 1)*trunk; back = np.clip((N[:, 1]-.15)/.5, 0, 1)*trunk
    up = np.clip((-N[:, 1]+N[:, 2]*.9-.15)/.5, 0, 1)*trunk
    def line(pts, wide, high, mask, fade=.18):
        q, t = along(P, pts); return high*np.exp(-(q/wide)**2)*np.clip(np.minimum(t, 1-t)/fade, 0, 1)**.7*mask
    d += line([(.012, 1.447), (.060, 1.453), (.110, 1.467), (.165, 1.474)], .0080, .0085, up)            # collarbone
    d += line([(.040, 1.474), (.080, 1.483), (.120, 1.491)], .0120, -.0055, up)                          # hollow above it
    d += .0050*np.exp(-((x-.085)/.050)**2-((z-1.392)/.030)**2)*front                                     # full, high chest
    d += line([(.004, 1.322), (.040, 1.308), (.085, 1.312), (.125, 1.334), (.150, 1.362)], .0095, -.0050, front, .12)
    d += line([(0, 1.43), (0, 1.36), (0, 1.29)], .0090, -.0040, front, .1)                               # breastbone
    d += line([(0, 1.285), (0, 1.18), (0, 1.06)], .0080, -.0030, front)                                  # middle of the belly
    d += line([(.058, 1.270), (.064, 1.190), (.060, 1.090), (.046, 1.020)], .0110, -.0030, front)
    d += line([(.120, 1.075), (.090, 1.025), (.055, .975), (.030, .945)], .0100, -.0038, front)          # from hip to groin
    d += line([(0, 1.44), (0, 1.25), (0, 1.08)], .0110, -.0034, back)                                    # spine
    d += .0030*np.exp(-((x-.088)/.034)**2)*np.clip(N[:, 2], 0, 1)*np.clip((x-.066)/.022, 0, 1)*(z > 1.46)*np.clip((V[:, 1]+.035)/.03, 0, 1)   # slope from neck to shoulder
    d += line([(.050, 1.400), (.058, 1.340), (.078, 1.285), (.118, 1.268)], .0120, -.0036, back)         # shoulder blade
    return d
